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

local T = noctalia.tr
local KEY = keys.snapshot
local UMB_KEY = keys.umbriel
local NAV_KEY = keys.nav
local REQUEST_KEY = keys.request
local BIN = "b3l0w"
local DOCTOR_TIMEOUT_MS = 15000
local OPEN_TIMEOUT_MS = 20000
local SCHEMA_TIMEOUT_MS = 30000
local WRITE_TIMEOUT_MS = 20000
local REFRESH_MS = 120000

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
}

local probe: () -> ()
local openRequest: (any) -> ()
local loadSchema: (any) -> ()
local writeValue: (any, any) -> ()
local publishNav: (any) -> ()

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
		if page ~= "umbriel" and page ~= "home" then
			noctalia.log("settings: nav a pagina desconocida " .. page)
			return
		end
		publishNav({
			page = page,
			query = cleanText(request.query, 64),
			filter = cleanText(request.filter, 16),
			domain = cleanText(request.domain, 64),
		})
	end,
	set = function(request: any) writeValue(request, request.value) end,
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
	end, SCHEMA_TIMEOUT_MS)
end

loadSchema = function(_request: any): ()
	if S.snapshot ~= nil then
		-- Cache de la VM: abrir la pagina dos veces no vuelve a lanzar procesos.
		publishReady(nil)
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
	probe()
end

function onIpc(event: string, payload: string?): ()
	if event ~= "refresh" and event ~= "open" and event ~= "schema" and event ~= "nav" then
		noctalia.log("settings: evento desconocido " .. tostring(event))
		return
	end
	local ok, args = pcall(noctalia.json.decode, payload or "{}")
	if not ok or type(args) ~= "table" then
		noctalia.log("settings: payload invalido en " .. tostring(event))
		return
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
	noctalia.log("settings: exit " .. tostring(reason))
end

noctalia.state.watch(REQUEST_KEY, handle)

noctalia.setUpdateInterval(REFRESH_MS)
publish({ available = false, reason = "checking" })
probe()
