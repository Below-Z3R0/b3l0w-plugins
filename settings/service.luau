--!strict
-- Service: dueno del estado y de los procesos. El panel solo publica pedidos
-- por `noctalia.state`; el service valida el target contra la allowlist y es
-- el unico que ejecuta algo.
--
-- El backend B0 (`b3l0w settings doctor`) puede no estar instalado: en ese
-- caso se publica `{ available = false }` y la UI sigue funcionando.
--
-- B2: el schema y el snapshot de Umbriel se piden UNA vez por VM y se cachean;
-- el panel recibe el indice agrupado por dominio y no el schema completo.

local keys = require("./lib/keys.luau")
local umbSchema = require("./lib/umbriel/schema.luau")
local umbStructures = require("./lib/umbriel/structures.luau")
local presets = require("./lib/umbriel/presets.luau")

local T = noctalia.tr
local KEY = keys.snapshot
local UMB_KEY = keys.umbriel
local STRUCT_KEY = keys.structures
local KBD_KEY = keys.keybinds
local PR_KEY = keys.presets
local NAV_KEY = keys.nav
local REQUEST_KEY = keys.request
local BIN = "b3l0w"
local DOCTOR_TIMEOUT_MS = 15000
local OPEN_TIMEOUT_MS = 20000
local SCHEMA_TIMEOUT_MS = 30000
local WRITE_TIMEOUT_MS = 20000
local PRESET_TIMEOUT_MS = 30000
local REFRESH_MS = 120000
-- Trial de outputs (B3b): ventana de arrepentimiento con Keep / Go back.
-- No hay `setTimeout`: el host llama `update()` y el intervalo lo cambia
-- `noctalia.setUpdateInterval`.
local TRIAL_MS = 15000
local TRIAL_TICK_MS = 1000
local TRIAL_ROOT = "output"

-- Allowlist de la home. Un target que no esta aca se descarta en silencio con
-- log: nada de lo que manda el panel llega a un comando armado dinamicamente.
-- `argv` va como tabla (API 24): el host ejecuta el binario sin pasar por sh.
local TARGETS = {
	kitty = { kind = "exec", argv = { "kitty" } },
	yazi = { kind = "exec", argv = { "kitty", "-e", "yazi" } },
	nvim = { kind = "exec", argv = { "kitty", "-e", "nvim" } },
	easyeffects = { kind = "exec", argv = { "easyeffects" } },
	shelly = { kind = "exec", argv = { "shelly" } },
	sunshine = { kind = "url", url = "http://localhost:47990" },
	tailscale = { kind = "exec", argv = { "kitty", "-e", "tailscale", "status" } },
	btop = { kind = "exec", argv = { "kitty", "-e", "btop" } },
	noctalia = { kind = "exec", argv = { "noctalia", "msg", "settings-open" } },
	umbriel = { kind = "page", page = "umbriel" },
}

local S = {
	lastNonce = "",
	paused = false,
	-- cache del backend: schema, snapshot y sus derivados
	schema = nil :: any,
	snapshot = nil :: any,
	keyset = nil :: any,
	defaults = nil :: any,
	loading = false,
	-- editor de estructuras: raiz activa, forma y ultimo valor publicado
	structRoot = "",
	structKind = "array",
	structValue = nil :: any,
	-- raiz pedida antes de tener el schema: se abre al terminar `schema`
	pendingRoot = nil :: any,
	-- trial de outputs: { root, previous, expiresAt } mientras dura la ventana
	trial = nil :: any,
	-- atajos (B4): ultimo mapa publicado y si hay una lectura en vuelo
	kbLoading = false,
	kbKeybinds = nil :: any,
	kbGlobal = nil :: any,
	-- presets (B5): lista publicada, preset en detalle y su diff contra el
	-- state actual. `stateDir` lo publica el doctor y es donde el backend lee
	-- los shipped (Paths.ShippedPresets).
	stateDir = "",
	prLoading = false,
	prList = nil :: any,
	prID = nil :: any,
	prShow = nil :: any,
	prDiff = nil :: any,
	prDiffError = nil :: any,
	prApplied = nil :: any,
	prError = nil :: any,
	prWanted = nil :: any,
	shippedError = nil :: any,
	-- diff pendiente: { id, toml, config } que resuelve el proximo `update()`.
	prPending = nil :: any,
}

local probe: () -> ()
local openRequest: (any) -> ()
local loadSchema: (any) -> ()
local writeValue: (any, any) -> ()
local publishNav: (any) -> ()
local loadStructure: (string) -> ()
local writeStructure: (any) -> ()
local loadKeybinds: () -> ()
local writeKeybindMap: (string, any) -> ()
local keepTrial: () -> ()
local revertTrial: (boolean) -> ()
-- Presets (B5): la lista se carga sola al abrir la pagina; el detalle trae el
-- diff. Las cinco acciones del contrato van aca para que ACTIONS las vea.
local loadPresets: () -> ()
local showPreset: (string) -> ()
local applyPreset: (any) -> ()
local savePreset: (any) -> ()
local deletePreset: (any) -> ()

local function cleanText(value: any, limit: number): string?
	if type(value) ~= "string" or value == "" then return nil end
	if string.len(value) > limit then return nil end
	return value
end

local ACTIONS = {
	open = function(request: any) openRequest(request) end,
	refresh = function(_request: any) probe() end,
	schema = function(request: any) loadSchema(request) end,
	-- Navegacion pedida por IPC (otro modulo o un script): el panel es el que
	-- dibuja; el service solo valida el destino y publica el pedido.
	nav = function(request: any)
		local page = tostring(request.page or "")
		if page ~= "umbriel" and page ~= "home" and page ~= "structure" and page ~= "keybinds" and page ~= "presets" then
			noctalia.log("settings: nav a pagina desconocida " .. page)
			return
		end
		publishNav({
			page = page,
			query = cleanText(request.query, 64),
			filter = cleanText(request.filter, 16),
			domain = cleanText(request.domain, 64),
			root = cleanText(request.root or request.domain, 64),
		})
	end,
	set = function(request: any) writeValue(request, request.value) end,
	-- Editor de estructuras: carga la raiz, guarda el bloque completo o el
	-- bloque sin un item. El panel nunca escribe: publica la intencion.
	structure = function(request: any)
		local root = tostring(request.root or "")
		if S.schema == nil then
			-- Sin schema no hay raices: se carga primero y la raiz pedida se
			-- abre cuando termina (una sola vez, sin procesos duplicados).
			S.pendingRoot = root
			loadSchema(request)
			return
		end
		loadStructure(root)
	end,
	["save-structure"] = function(request: any) writeStructure(request) end,
	["delete-item"] = function(request: any) writeStructure(request) end,
	-- Atajos (B4): leer los dos mapas y escribir el mapa completo.
	keybinds = function(_request: any) loadKeybinds() end,
	["save-keybinds"] = function(request: any) writeKeybindMap("keybinds", request.value) end,
	["save-global-shortcuts"] = function(request: any) writeKeybindMap("global_shortcuts", request.value) end,
	-- Presets (B5): lista, detalle con diff, aplicar (replace o con
	-- `--keep-overrides`), guardar la config actual y borrar uno del usuario.
	presets = function(_request: any) loadPresets() end,
	["preset-show"] = function(request: any) showPreset(tostring(request.id or "")) end,
	["preset-apply"] = function(request: any) applyPreset(request) end,
	["preset-save"] = function(request: any) savePreset(request) end,
	["preset-delete"] = function(request: any) deletePreset(request) end,
	-- Trial de outputs: Keep deja el valor nuevo; Go back restaura el anterior.
	["trial-keep"] = function(_request: any) keepTrial() end,
	["trial-revert"] = function(_request: any) revertTrial(false) end,
	reset = function(request: any)
		-- El default lo resuelve el service con su snapshot: el panel no puede
		-- inventar el valor al que se vuelve.
		local key = tostring(request.key or "")
		local defaults = S.defaults
		local value = nil
		if type(defaults) == "table" then value = defaults[key] end
		if value == nil then
			noctalia.log("settings: sin default para " .. key)
			return
		end
		writeValue(request, value)
	end,
}

local function publish(b: any): ()
	noctalia.state.set(KEY, {
		backend = b,
		updatedAt = noctalia.nowMs(),
	})
end

-- `/^https?:\/\/localhost|127\.0\.0\.1/`: una unica URL fija, pero se
-- valida igual antes de pasar por xdg-open.
local function allowedUrl(url: string): boolean
	local scheme, host = string.match(url, "^(https?)://([%w%.%-]+)")
	if scheme == nil or host == nil then return false end
	return host == "localhost" or host == "127.0.0.1"
end

probe = function(): ()
	if S.paused then return end
	if not noctalia.commandExists(BIN) then
		-- Ni siquiera esta el CLI: fallback explicito para la UI.
		publish({ available = false, reason = "not-installed" })
		return
	end
	local started = noctalia.runAsync({ BIN, "settings", "doctor" }, function(result: any)
		local code = result and result.exitCode or -1
		if code ~= 0 then
			-- El CLI existe pero la extension no esta publicada (B0 en PR).
			publish({ available = false, reason = "extension-missing" })
			return
		end
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		if not ok or type(decoded) ~= "table" then
			publish({ available = false, reason = "bad-response" })
			return
		end
		local noctaliaComponent = type(decoded.noctalia) == "table" and decoded.noctalia or {}
		-- `state_dir` es donde el backend guarda presets/backups: los shipped
		-- se materializan ahi (installShipped), asi que se cachea.
		S.stateDir = tostring(decoded.state_dir or "")
		publish({
			available = decoded.ok ~= false,
			version = tostring(decoded.version or noctaliaComponent.version or ""),
			noctalia = decoded.noctalia,
			umbriel = decoded.umbriel,
			stateDir = decoded.state_dir,
		})
	end, DOCTOR_TIMEOUT_MS)
	if started == false then
		publish({ available = false, reason = "spawn-failed" })
	end
end

openRequest = function(request: any): ()
	local target = TARGETS[request.target]
	if target == nil then
		noctalia.log("settings: target desconocido " .. tostring(request.target))
		return
	end
	if target.kind == "page" then
		-- Destino dentro del panel: se publica la navegacion, no se lanza nada.
		publishNav({ page = target.page })
		return
	end
	if target.kind == "url" then
		if not allowedUrl(target.url) then
			noctalia.log("settings: url fuera de allowlist " .. tostring(target.url))
			return
		end
		noctalia.runAsync({ "xdg-open", target.url })
		return
	end
	noctalia.runAsync(target.argv, function(result: any)
		local code = result and result.exitCode or -1
		if code ~= 0 then
			noctalia.log("settings: " .. tostring(request.target) .. " salio con " .. tostring(code))
		end
	end, OPEN_TIMEOUT_MS)
end

-- ── Umbriel ─────────────────────────────────────────────────────────────────

local function publishUmbriel(payload: any): ()
	noctalia.state.set(UMB_KEY, payload)
end

publishNav = function(nav: any): ()
	local payload: any = { updatedAt = noctalia.nowMs() }
	for name, value in pairs(nav) do payload[name] = value end
	noctalia.state.set(NAV_KEY, payload)
end

-- Republica el indice completo. `err` viaja aparte para no perder la lista
-- cuando una escritura falla: la fila tiene que mostrar el valor anterior.
local function publishReady(err: any): ()
	local index = umbSchema.build(S.snapshot, S.schema)
	publishUmbriel({
		status = "ready",
		revision = index.revision,
		total = index.total,
		order = index.order,
		domains = index.domains,
		error = err,
		updatedAt = noctalia.nowMs(),
	})
end

local function publishError(message: string): ()
	publishUmbriel({
		status = "error",
		message = message,
		updatedAt = noctalia.nowMs(),
	})
end

local function loadSnapshot(err: any): ()
	noctalia.runAsync({ BIN, "settings", "umbriel", "snapshot" }, function(result: any)
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		if not ok or type(decoded) ~= "table" or type(decoded.values) ~= "table" then
			publishError(T("umbriel.error.snapshot"))
			return
		end
		S.snapshot = decoded
		S.keyset = umbSchema.keySet(decoded)
		S.defaults = umbSchema.defaults(decoded)
		publishReady(err)
		local pending = S.pendingRoot
		if pending ~= nil then
			S.pendingRoot = nil
			loadStructure(pending)
		end
	end, SCHEMA_TIMEOUT_MS)
end

loadSchema = function(_request: any): ()
	if S.snapshot ~= nil then
		-- Cache de la VM: abrir la pagina dos veces no vuelve a lanzar procesos.
		publishReady(nil)
		local pending = S.pendingRoot
		if pending ~= nil then
			S.pendingRoot = nil
			loadStructure(pending)
		end
		return
	end
	if S.loading then return end
	if not noctalia.commandExists(BIN) then
		publishError(T("umbriel.error.backend"))
		return
	end
	S.loading = true
	publishUmbriel({ status = "loading", updatedAt = noctalia.nowMs() })
	noctalia.runAsync({ BIN, "settings", "umbriel", "schema" }, function(result: any)
		local code = result and result.exitCode or -1
		if code == 0 then
			local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
			if ok and type(decoded) == "table" then S.schema = decoded end
		else
			-- Sin schema se pierden rangos y enums: el snapshot sigue sirviendo
			-- y los controles caen a input de texto.
			noctalia.log("settings: schema fallo con " .. tostring(code))
			S.schema = nil
		end
		S.loading = false
		loadSnapshot(nil)
	end, SCHEMA_TIMEOUT_MS)
end

local function fail(key: string, message: string): ()
	publishReady({ key = key, message = message })
end

local function encode(value: any): string?
	local ok, text = pcall(noctalia.json.encode, value)
	if ok and type(text) == "string" and text ~= "" then return text end
	return nil
end

writeValue = function(request: any, value: any): ()
	local key = tostring(request.key or "")
	if key == "" or value == nil then
		noctalia.log("settings: set sin key o sin valor")
		return
	end
	-- Allowlist contra el snapshot: el panel no puede escribir una clave que el
	-- backend no publico (ni una plantilla de array).
	if type(S.keyset) ~= "table" or S.keyset[key] ~= true then
		fail(key, T("umbriel.error.unknown", { key = key }))
		return
	end
	if umbSchema.isTemplate(key) then
		fail(key, T("umbriel.error.template", { key = key }))
		return
	end
	local text = encode(value)
	if text == nil then
		fail(key, T("umbriel.error.encode"))
		return
	end
	-- argv separado: la clave y el JSON van como argumentos, nunca por sh.
	noctalia.runAsync({ BIN, "settings", "umbriel", "set", key, text }, function(result: any)
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		local message = ""
		if ok and type(decoded) == "table" then
			if decoded.ok == false then message = tostring(decoded.error or "") end
		end
		if code ~= 0 or message ~= "" then
			if message == "" then message = "exit " .. tostring(code) end
			noctalia.log("settings: set " .. key .. " fallo: " .. message)
			fail(key, message)
			return
		end
		-- Después de escribir se re-lee el snapshot: el panel muestra el valor
		-- efectivo y el `source` nuevo, no el que mandó.
		loadSnapshot(nil)
	end, WRITE_TIMEOUT_MS)
end

-- ── Estructuras (B3a) ───────────────────────────────────────────────────────

-- Vista del trial para la UI: raiz y segundos restantes. El valor anterior no
-- viaja al panel: `Go back` lo resuelve el service.
local function trialView(): any
	local trial = S.trial
	if trial == nil then return nil end
	local left = trial.expiresAt - noctalia.nowMs()
	if left < 0 then left = 0 end
	return {
		root = trial.root,
		seconds = math.ceil(left / 1000),
		remainingMs = left,
		expiresAt = trial.expiresAt,
	}
end

-- Publica raiz activa + campos del schema + valor completo. Los campos viajan
-- ya derivados para que el panel no necesite el schema entero.
local function publishStructure(root: string?, status: string, value: any, err: any): ()
	local roots = umbStructures.roots(S.schema)
	local info = umbStructures.rootById(roots, root)
	if info == nil then info = umbStructures.rootById(roots, S.structRoot) end
	local fields: { any } = {}
	if info ~= nil then fields = umbStructures.fields(S.schema, info) end
	noctalia.state.set(STRUCT_KEY, {
		status = status,
		root = info and info.id or (root or ""),
		kind = info and info.kind or S.structKind,
		roots = roots,
		fields = fields,
		value = value,
		trial = trialView(),
		error = err,
		updatedAt = noctalia.nowMs(),
	})
end

loadStructure = function(root: string): ()
	local roots = umbStructures.roots(S.schema)
	local info = umbStructures.rootById(roots, root)
	-- Sin raiz explicita (boton "Estructuras" sin estado previo) se abre la
	-- primera; una raiz desconocida NO cae a otra: se descarta con log.
	if info == nil and root == "" and #roots > 0 then info = roots[1] end
	if info == nil then
		if #roots == 0 then publishStructure(root, "error", nil, T("umbriel.structure.error.schema")) end
		noctalia.log("settings: raiz de estructura desconocida " .. root)
		return
	end
	local id = info.id
	S.structRoot = id
	S.structKind = info.kind
	publishStructure(id, "loading", nil, nil)
	noctalia.runAsync({ BIN, "settings", "umbriel", "get", id }, function(result: any)
		-- Si el usuario cambio de raiz mientras volaba el `get`, se descarta.
		if S.structRoot ~= id then return end
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		local value: any = nil
		local err: string? = nil
		if ok and type(decoded) == "table" then
			if decoded.value ~= nil then
				value = decoded.value
			else
				local message = tostring(decoded.error or "")
				-- `clave desconocida o sin valor` no es un error para el
				-- editor: la raiz no esta escrita y arranca vacia.
				if string.find(message, "clave desconocida", 1, true) ~= nil or string.find(message, "sin valor", 1, true) ~= nil then
					value = {}
				elseif decoded.ok == false then
					err = message ~= "" and message or ("exit " .. tostring(code))
				end
			end
		elseif code ~= 0 then
			err = "exit " .. tostring(code)
		end
		if value == nil and err == nil then value = {} end
		if err ~= nil then
			publishStructure(id, "error", nil, err)
			return
		end
		if type(value) ~= "table" then
			publishStructure(id, "error", nil, T("umbriel.structure.error.badValue"))
			return
		end
		S.structValue = value
		publishStructure(id, "ready", value, nil)
	end, WRITE_TIMEOUT_MS)
end

-- ── Trial de outputs (B3b) ─────────────────────────────────────────────────

-- JSON del bloque con la forma de la raiz. Luau no distingue un array vacio de
-- una tabla vacia: `encode({})` da `{}` y el backend responde
-- `window_rule espera array, llegó map`. `[]` es el unico texto que devuelve
-- la forma correcta (verificado: `set window_rule '[]'` y `get` -> `[]`). Un
-- mapa vacio SI es `{}`.
local function encodeStructure(info: any, value: any): string?
	if type(value) ~= "table" then return nil end
	if info ~= nil and info.kind == "array" and #value == 0 then return "[]" end
	return encode(value)
end

local function clearTrial(): ()
	if S.trial == nil then return end
	S.trial = nil
	-- Vuelve el intervalo normal del doctor.
	noctalia.setUpdateInterval(REFRESH_MS)
end

-- Arranca la ventana de arrepentimiento solo para la raiz `output`: las reglas
-- y los efectos se guardan directo. El trial es EN MEMORIA: si el service se
-- reinicia durante los 15 s, el valor escrito queda como se guardo.
local function startTrial(root: string, previous: any): ()
	if root ~= TRIAL_ROOT then return end
	if type(previous) ~= "table" then return end
	S.trial = {
		root = root,
		previous = umbStructures.clone(previous),
		expiresAt = noctalia.nowMs() + TRIAL_MS,
	}
	-- Sin `setTimeout`: `update()` corre cada segundo mientras dura el trial.
	noctalia.setUpdateInterval(TRIAL_TICK_MS)
end

keepTrial = function(): ()
	-- `Keep`: el valor nuevo se queda; solo se apaga el contador.
	if S.trial == nil then return end
	clearTrial()
	if S.structValue ~= nil then publishStructure(S.structRoot, "ready", S.structValue, nil) end
end

-- `Go back` (o vencimiento): se reescribe el bloque anterior con el mismo
-- camino que un guardado y se re-lee. Un fallo del backend se publica como
-- error conservando lo que hay en pantalla.
revertTrial = function(expired: boolean): ()
	local trial = S.trial
	if trial == nil then return end
	local root = trial.root
	local previous = trial.previous
	clearTrial()
	local info = umbStructures.rootById(umbStructures.roots(S.schema), root)
	local text = encodeStructure(info, previous)
	if text == nil then
		publishStructure(root, "ready", S.structValue, T("umbriel.error.encode"))
		return
	end
	if expired then noctalia.log("settings: trial de " .. root .. " vencido, se restaura") end
	publishStructure(root, "loading", nil, nil)
	noctalia.runAsync({ BIN, "settings", "umbriel", "set", root, text }, function(result: any)
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		local message = ""
		if ok and type(decoded) == "table" and decoded.ok == false then
			message = tostring(decoded.error or "")
		end
		if code ~= 0 or message ~= "" then
			if message == "" then message = "exit " .. tostring(code) end
			noctalia.log("settings: no se pudo restaurar " .. root .. ": " .. message)
			publishStructure(root, "ready", S.structValue, message)
			return
		end
		loadStructure(root)
	end, WRITE_TIMEOUT_MS)
end

-- Escritura del bloque completo (guardar o borrar un item). Valida la raiz
-- contra el schema, encodea el valor y usa argv separado; despues re-lee.
writeStructure = function(request: any): ()
	local root = tostring(request.root or "")
	local info = umbStructures.rootById(umbStructures.roots(S.schema), root)
	if info == nil then
		noctalia.log("settings: raiz de estructura desconocida " .. root)
		return
	end
	local value = request.value
	if type(value) ~= "table" then
		publishStructure(root, "ready", S.structValue, T("umbriel.structure.error.badValue"))
		return
	end
	-- `previous` es el ultimo valor publicado ANTES de esta escritura: es a lo
	-- que vuelve `Go back`. Se toma aca porque `loadStructure` lo reemplaza, y
	-- solo vale si el valor publicado es de ESTA raiz.
	local previous = nil
	if S.structRoot == root then previous = S.structValue end
	local text = encodeStructure(info, value)
	if text == nil then
		publishStructure(root, "ready", S.structValue, T("umbriel.error.encode"))
		return
	end
	noctalia.runAsync({ BIN, "settings", "umbriel", "set", root, text }, function(result: any)
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		local message = ""
		if ok and type(decoded) == "table" and decoded.ok == false then
			message = tostring(decoded.error or "")
		end
		if code ~= 0 or message ~= "" then
			if message == "" then message = "exit " .. tostring(code) end
			noctalia.log("settings: estructura " .. root .. " fallo: " .. message)
			publishStructure(root, "ready", S.structValue, message)
			return
		end
		-- Escritura confirmada: en `output` abre la ventana de 15 s. Si el set
		-- fallo no hay trial (el contrato ya volvio con error).
		startTrial(root, previous)
		loadStructure(root)
	end, WRITE_TIMEOUT_MS)
end

-- ── Atajos de Umbriel (B4) ─────────────────────────────────────────────────

local function publishKeybinds(status: string, kb: any, gs: any, err: any): ()
	noctalia.state.set(KBD_KEY, {
		status = status,
		keybinds = kb,
		global = gs,
		error = err,
		updatedAt = noctalia.nowMs(),
	})
end

-- `get <mapa>` con la regla del editor: una clave no escrita NO es un error
-- (el backend responde `clave desconocida o sin valor` y el mapa arranca en
-- `{}`); cualquier otro fallo si se publica.
local function readMap(name: string, onDone: (any?, string?) -> ()): ()
	noctalia.runAsync({ BIN, "settings", "umbriel", "get", name }, function(result: any)
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		if not ok or type(decoded) ~= "table" then
			onDone(nil, T("umbriel.keybinds.error.backend"))
			return
		end
		if type(decoded.value) == "table" then
			onDone(decoded.value, nil)
			return
		end
		local message = tostring(decoded.error or "")
		local missing = string.find(message, "clave desconocida", 1, true) ~= nil
			or string.find(message, "sin valor", 1, true) ~= nil
		if missing then
			-- Sin valor en el TOML: mapa vacio, no error (mapa `{}` es valido).
			onDone({}, nil)
			return
		end
		if code ~= 0 or decoded.ok == false then
			onDone(nil, message ~= "" and message or ("exit " .. tostring(code)))
			return
		end
		onDone({}, nil)
	end, WRITE_TIMEOUT_MS)
end

-- Lee los dos mapas en serie (dos `get`, nunca un shell) y publica el estado
-- listo. `kbLoading` evita dos lecturas encimadas por clicks seguidos.
loadKeybinds = function(): ()
	if S.kbLoading then return end
	if not noctalia.commandExists(BIN) then
		publishKeybinds("error", nil, nil, T("umbriel.error.backend"))
		return
	end
	S.kbLoading = true
	publishKeybinds("loading", nil, nil, nil)
	readMap("keybinds", function(kb: any?, err: string?)
		if err ~= nil then
			S.kbLoading = false
			publishKeybinds("error", nil, nil, err)
			return
		end
		readMap("global_shortcuts", function(gs: any?, err2: string?)
			S.kbLoading = false
			if err2 ~= nil then
				publishKeybinds("error", nil, nil, err2)
				return
			end
			S.kbKeybinds = kb or {}
			S.kbGlobal = gs or {}
			publishKeybinds("ready", S.kbKeybinds, S.kbGlobal, nil)
		end)
	end)
end

-- Un mapa con forma invalida no se manda: el panel solo puede publicar
-- `keybinds -> string|table` y `global_shortcuts -> app -> id -> string`.
local function validKeybindMap(value: any): boolean
	if type(value) ~= "table" then return false end
	for chord, entry in pairs(value) do
		if type(chord) ~= "string" or chord == "" then return false end
		local kind = type(entry)
		if kind ~= "string" and kind ~= "table" then return false end
	end
	return true
end

local function validGlobalMap(value: any): boolean
	if type(value) ~= "table" then return false end
	for app, bucket in pairs(value) do
		if type(app) ~= "string" or app == "" then return false end
		if type(bucket) ~= "table" then return false end
		for id, chord in pairs(bucket) do
			if type(id) ~= "string" or id == "" then return false end
			if type(chord) ~= "string" or chord == "" then return false end
		end
	end
	return true
end

-- Escritura del mapa COMPLETO (`set keybinds <json>`), con la clave como
-- argumento y el JSON como argumento separado; despues se re-lee. Un mapa
-- vacio viaja como `{}` (lo acepta el backend).
writeKeybindMap = function(name: string, value: any): ()
	local valid = false
	if name == "global_shortcuts" then
		valid = validGlobalMap(value)
	else
		valid = validKeybindMap(value)
	end
	if not valid then
		noctalia.log("settings: mapa de atajos invalido para " .. name)
		publishKeybinds("ready", S.kbKeybinds or {}, S.kbGlobal or {}, T("umbriel.keybinds.error.badMap"))
		return
	end
	local text = encode(value)
	if text == nil then
		publishKeybinds("ready", S.kbKeybinds or {}, S.kbGlobal or {}, T("umbriel.error.encode"))
		return
	end
	noctalia.runAsync({ BIN, "settings", "umbriel", "set", name, text }, function(result: any)
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		local message = ""
		if ok and type(decoded) == "table" and decoded.ok == false then
			message = tostring(decoded.error or "")
		end
		if code ~= 0 or message ~= "" then
			if message == "" then message = "exit " .. tostring(code) end
			noctalia.log("settings: atajos " .. name .. " fallo: " .. message)
			publishKeybinds("ready", S.kbKeybinds or {}, S.kbGlobal or {}, message)
			return
		end
		loadKeybinds()
	end, WRITE_TIMEOUT_MS)
end

-- ── Presets de Noctalia (B5) ───────────────────────────────────────────────
--
-- `b3l0w settings preset` ya existe (B0): el service solo lo llama con argv
-- separado y consume JSON. Dos particularidades del backend:
--   1. los shipped se leen de `<state_dir>/presets` (Paths.ShippedPresets en
--      b3l0w-cli), que NO es el directorio del plugin: el preset que viaja en
--      `presets/noctalia/b3l0w.toml` se materializa ahi, comparando el texto
--      para no reescribirlo en cada apertura;
--   2. `preset apply` reescribe `settings.toml` y hace `config-reload`: el
--      estado que devuelve el backend es la unica confirmacion, y el diff se
--      recalcula despues porque el state cambio.

local SHIPPED_ID = "b3l0w"
local INSTALL_TIMEOUT_MS = 5000
-- Un tick corto alcanza para el diff pendiente: `update()` lo calcula en un
-- callback propio y vuelve al intervalo normal del doctor.
local PR_DIFF_TICK_MS = 250

local function publishPresets(status: string, extra: any?): ()
	local out: any = {
		status = status,
		list = S.prList or {},
		id = S.prID,
		show = S.prShow,
		diff = S.prDiff,
		diffError = S.prDiffError,
		error = S.prError,
		applied = S.prApplied,
		updatedAt = noctalia.nowMs(),
	}
	if type(extra) == "table" then
		for name, value in pairs(extra) do out[name] = value end
	end
	noctalia.state.set(PR_KEY, out)
end

-- Un error del backend viaja como `{"ok":false,"error":"..."}` en stdout y el
-- texto en stderr; el panel tiene que ver ese mensaje y no un exit pelado. El
-- valor YA decodificado se pasa como argumento: decodificar otra vez consumiria
-- una respuesta mas del host y el mensaje se perderia.
local function backendMessage(decoded: any, result: any, code: number): string
	if type(decoded) == "table" then
		local message = decoded.error
		if type(message) == "string" and message ~= "" then return message end
	end
	local stderr = result and result.stderr or ""
	if type(stderr) == "string" and stderr ~= "" then
		local line = string.match(stderr, "([^\n]+)")
		if line ~= nil then return line end
	end
	return "exit " .. tostring(code)
end

-- Copia el preset shipped del plugin al directorio que lee el backend si falta
-- o cambio. `onDone` corre siempre: un fallo se publica como aviso y la lista
-- sigue funcionando (puede tener presets del usuario).
local function installShipped(onDone: () -> ()): ()
	local dir = S.stateDir
	local pluginDir = noctalia.pluginDir()
	if type(dir) ~= "string" or dir == "" or type(pluginDir) ~= "string" or pluginDir == "" then
		S.shippedError = T("presets.error.shipped")
		onDone()
		return
	end
	local source = pluginDir .. "/presets/noctalia/" .. SHIPPED_ID .. ".toml"
	local raw = noctalia.readFile(source)
	if type(raw) ~= "string" or raw == "" then
		S.shippedError = T("presets.error.shipped")
		noctalia.log("settings: no pude leer el preset shipped en " .. source)
		onDone()
		return
	end
	local targetDir = dir .. "/presets"
	local target = targetDir .. "/" .. SHIPPED_ID .. ".toml"
	local current = noctalia.readFile(target)
	if type(current) == "string" and current == raw then
		S.shippedError = nil
		onDone()
		return
	end
	-- El directorio puede no existir todavia: `mkdir -p` es un argv separado
	-- (nada de shell) y despues se escribe el archivo.
	noctalia.runAsync({ "mkdir", "-p", targetDir }, function(_result: any)
		local ok, err = noctalia.writeFile(target, raw)
		if ok then
			S.shippedError = nil
		else
			S.shippedError = T("presets.error.shipped")
			noctalia.log("settings: no pude materializar el preset shipped: " .. tostring(err))
		end
		onDone()
	end, INSTALL_TIMEOUT_MS)
end

loadPresets = function(): ()
	if S.prLoading then return end
	if S.paused then return end
	S.prLoading = true
	publishPresets("loading")
	installShipped(function()
		if not noctalia.commandExists(BIN) then
			S.prLoading = false
			S.prError = T("umbriel.error.backend")
			publishPresets("error", { message = S.prError })
			return
		end
		noctalia.runAsync({ BIN, "settings", "preset", "list" }, function(result: any)
			S.prLoading = false
			local code = result and result.exitCode or -1
			local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
			if code ~= 0 or not ok or type(decoded) ~= "table" then
				local message = backendMessage(ok and decoded or nil, result, code)
				S.prError = message
				publishPresets("error", { message = message })
				return
			end
			S.prList = presets.list(decoded)
			-- La seleccion sobrevive un refresh solo si el preset sigue
			-- existiendo: uno borrado no puede quedar en el detalle.
			if presets.find(S.prList, S.prID) == nil then
				S.prID = nil
				S.prShow = nil
				S.prDiff = nil
				S.prDiffError = nil
			end
			S.prError = S.shippedError
			publishPresets("ready", { shippedError = S.shippedError })
			if S.prWanted ~= nil then
				local wanted = S.prWanted
				S.prWanted = nil
				showPreset(wanted)
			elseif S.prID ~= nil then
				showPreset(S.prID)
			elseif #(S.prList or {}) > 0 then
				showPreset(S.prList[1].id)
			end
		end, PRESET_TIMEOUT_MS)
	end)
end

-- `show` y el diff son DOS lecturas: el TOML del preset y el state efectivo.
-- El diff se calcula aca y no en el panel para que el service siga siendo el
-- unico que conoce el contrato del backend.
showPreset = function(id: string): ()
	if not presets.validID(id) then
		S.prError = T("presets.error.id")
		publishPresets(S.prShow ~= nil and "ready" or "error", { message = S.prError })
		return
	end
	S.prID = id
	S.prShow = nil
	S.prDiff = nil
	S.prDiffError = nil
	S.prPending = nil
	publishPresets("loading")
	noctalia.runAsync({ BIN, "settings", "preset", "show", id }, function(result: any)
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		local show = nil
		if code == 0 and ok and type(decoded) == "table" then show = presets.show(decoded) end
		if show == nil then
			local message = backendMessage(ok and decoded or nil, result, code)
			S.prError = message
			publishPresets("error", { id = id, message = message })
			return
		end
		S.prShow = show
		S.prError = nil
		publishPresets("ready")
		noctalia.runAsync({ BIN, "settings", "noctalia", "export", "--json", "--sanitized" }, function(export: any)
			local ecode = export and export.exitCode or -1
			local eok, edoc = pcall(noctalia.json.decode, export and export.stdout or "")
			if ecode ~= 0 or not eok or type(edoc) ~= "table" or type(edoc.config) ~= "table" then
				S.prPending = nil
				S.prDiff = nil
				S.prDiffError = T("presets.error.export")
				publishPresets("ready")
				return
			end
			-- El diff se calcula en el proximo tick de `update()` y no aca: el
			-- callback de un comando tiene un presupuesto de CPU chico y, con
			-- cientos de claves, parsear el TOML del preset y aplanar el state
			-- en el mismo callback lo revienta (medido: el host corta el
			-- callback; no hay excepcion, la UI se queda sin diff).
			S.prPending = { id = show.id, toml = show.toml, config = edoc.config }
			S.prDiff = nil
			S.prDiffError = nil
			noctalia.setUpdateInterval(PR_DIFF_TICK_MS)
			publishPresets("ready")
		end, PRESET_TIMEOUT_MS)
	end, PRESET_TIMEOUT_MS)
end

applyPreset = function(request: any): ()
	local id = tostring(request.id or "")
	if not presets.validID(id) then
		S.prError = T("presets.error.id")
		publishPresets(S.prShow ~= nil and "ready" or "error", { message = S.prError })
		return
	end
	local keep = request.keep == true
	local argv: { string } = { BIN, "settings", "preset", "apply", id }
	if keep then table.insert(argv, "--keep-overrides") end
	S.prApplied = nil
	S.prError = nil
	publishPresets("applying", { id = id })
	noctalia.runAsync(argv, function(result: any)
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		if code ~= 0 or not ok or type(decoded) ~= "table" or decoded.ok == false then
			local message = backendMessage(ok and decoded or nil, result, code)
			noctalia.log("settings: preset " .. id .. " fallo: " .. message)
			S.prError = message
			publishPresets(S.prShow ~= nil and "ready" or "error", { message = message })
			return
		end
		S.prError = nil
		S.prApplied = {
			id = id,
			backup = tostring(decoded.backup or ""),
			overridesKept = decoded.overrides_kept == true,
		}
		S.prID = id
		S.prWanted = id
		loadPresets()
	end, PRESET_TIMEOUT_MS)
end

savePreset = function(request: any): ()
	local slug, errKey = presets.validName(request.name)
	if slug == nil then
		S.prError = T(errKey or "presets.error.nameInvalid")
		publishPresets(S.prShow ~= nil and "ready" or "error", { message = S.prError })
		return
	end
	S.prError = nil
	publishPresets("saving")
	noctalia.runAsync({ BIN, "settings", "preset", "save", slug }, function(result: any)
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		if code ~= 0 or not ok or type(decoded) ~= "table" or decoded.ok == false then
			local message = backendMessage(ok and decoded or nil, result, code)
			noctalia.log("settings: no pude guardar el preset " .. slug .. ": " .. message)
			S.prError = message
			publishPresets(S.prShow ~= nil and "ready" or "error", { message = message })
			return
		end
		S.prError = nil
		S.prApplied = nil
		local saved = tostring(decoded.id or slug)
		S.prID = saved
		S.prWanted = saved
		loadPresets()
	end, WRITE_TIMEOUT_MS)
end

deletePreset = function(request: any): ()
	local id = tostring(request.id or "")
	if not presets.validID(id) then
		S.prError = T("presets.error.id")
		publishPresets(S.prShow ~= nil and "ready" or "error", { message = S.prError })
		return
	end
	-- El shipped es inmutable: se corta aca y no se gasta un proceso, aunque
	-- el backend tambien lo rechace.
	if not presets.deletable(presets.find(S.prList or {}, id)) then
		S.prError = T("presets.error.shippedDelete")
		publishPresets("ready", { message = S.prError })
		return
	end
	S.prError = nil
	publishPresets("deleting", { id = id })
	noctalia.runAsync({ BIN, "settings", "preset", "delete", id }, function(result: any)
		local code = result and result.exitCode or -1
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		if code ~= 0 or not ok or type(decoded) ~= "table" or decoded.ok == false then
			local message = backendMessage(ok and decoded or nil, result, code)
			noctalia.log("settings: no pude borrar el preset " .. id .. ": " .. message)
			S.prError = message
			publishPresets("ready", { message = message })
			return
		end
		S.prError = nil
		S.prApplied = nil
		if S.prID == id then
			S.prID = nil
			S.prShow = nil
			S.prDiff = nil
			S.prDiffError = nil
		end
		loadPresets()
	end, WRITE_TIMEOUT_MS)
end

local function handle(request: any): ()
	if type(request) ~= "table" then return end
	local nonce = tostring(request.nonce or "")
	if nonce ~= "" and nonce == S.lastNonce then return end
	if nonce ~= "" then S.lastNonce = nonce end
	local action = ACTIONS[tostring(request.action or "")]
	if action == nil then
		noctalia.log("settings: accion desconocida " .. tostring(request.action))
		return
	end
	action(request)
end

function update(): ()
	-- Diff pendiente de un preset: se calcula aca, con el presupuesto de este
	-- callback, y se vuelve al intervalo normal.
	if S.prPending ~= nil then
		local pending = S.prPending
		S.prPending = nil
		noctalia.setUpdateInterval(REFRESH_MS)
		if S.prID == pending.id then
			S.prDiff = presets.diff(pending.toml, pending.config)
			S.prDiffError = nil
			publishPresets(S.prShow ~= nil and "ready" or "error")
		end
		return
	end
	-- Durante el trial el intervalo es de 1 s: se republica el restante sin
	-- gastar un proceso por segundo, y al vencer se restaura el valor previo.
	if S.trial ~= nil then
		if noctalia.nowMs() >= S.trial.expiresAt then
			revertTrial(true)
		elseif S.structValue ~= nil then
			publishStructure(S.structRoot, "ready", S.structValue, nil)
		end
		return
	end
	probe()
end

function onIpc(event: string, payload: string?): ()
	-- Cualquier accion del contrato se puede pedir por IPC; las desconocidas
	-- se descartan con log (no hay tabla de eventos aparte).
	if ACTIONS[event] == nil then
		noctalia.log("settings: evento desconocido " .. tostring(event))
		return
	end
	local ok, args = pcall(noctalia.json.decode, payload or "{}")
	-- `noctalia msg plugin … <event>` sin payload llega como cadena vacia:
	-- se trata como `{}` y la accion corre igual (Keep / Go back por IPC).
	if not ok or type(args) ~= "table" then
		ok, args = pcall(noctalia.json.decode, "{}")
	end
	args.action = event
	handle(args)
end

function onConfigChanged(): ()
	-- `show_status` no cambia el doctor, pero si un setting futuro lo hace, el
	-- repintado sale del proximo probe sin reiniciar el service.
	probe()
end

function onEnable(): ()
	probe()
end

function onSuspend(): ()
	S.paused = true
end

function onResume(): ()
	S.paused = false
	probe()
end

function onOutputsChanged(): ()
	-- El estado del backend no depende de los monitores; no se re-sondea para
	-- no gastar un proceso por hotplug.
end

function onExit(_signal: number, reason: string?): ()
	S.paused = true
	-- El trial vive en memoria: sin VM no hay quien restaure. Un reinicio
	-- durante la ventana deja el valor escrito (documentado en el README).
	S.trial = nil
	S.prPending = nil
	noctalia.log("settings: exit " .. tostring(reason))
end

noctalia.state.watch(REQUEST_KEY, handle)

noctalia.setUpdateInterval(REFRESH_MS)
publish({ available = false, reason = "checking" })
probe()