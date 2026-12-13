--!nocheck
-- Spec del service (B2): mapeo de los pedidos del panel al backend, sin host.
-- El stub de host registra cada `runAsync` en `commands` y devuelve la
-- respuesta sembrada con `reply_run` / `reply_decode`.

local ok = 0
local fallas = 0

local function check(nombre, cond, detalle)
	if cond then
		ok += 1
		return
	end
	fallas += 1
	print("FALLA: " .. nombre .. (detalle ~= nil and (" — " .. tostring(detalle)) or ""))
end

local fixture = {
	revision = "fixture-1",
	count = 8,
	values = {
		["alpha.accent"] = { value = "#aabbcc", type = "color", default = "#000000", source = "config.toml" },
		["alpha.class"] = { value = "floating", type = "string", default = "floating", source = "default" },
		["alpha.mode"] = { value = "auto", type = "enum", source = "default" },
		["beta.blur.enabled"] = { value = true, type = "bool", default = true, source = "default" },
		["beta.blur.opacity"] = { value = 0.5, type = "float", default = 0.5, source = "noctalia.toml" },
		["beta.blur.radius"] = { value = 3, type = "int", default = 2, source = "config.toml" },
		["delta.legacy"] = { value = 7, type = "int", source = "config.toml", orphan = true },
		["gamma[]"] = { value = nil, type = "bool", source = "default" },
	},
}

local schemaDoc = {
	version = "1",
	revision = "fixture-1",
	options = {
		{ path = "beta.blur.opacity", type = "float", min = 0, max = 1, default = 0.5 },
		{ path = "beta.blur.radius", type = "int", min = 0, max = 10, default = 2 },
	},
}

local function cmdsWith(...)
	local args = { ... }
	local out = {}
	for _, cmd in ipairs(commands) do
		local hit = #cmd.argv >= #args
		for index = 1, #args do
			if cmd.argv[index] ~= args[index] then hit = false end
		end
		if hit then table.insert(out, cmd) end
	end
	return out
end

local function lastPublished()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.umbriel then out = item.value end
	end
	return out
end

local function request(payload)
	fire(keys.request, payload)
end

-- El stub no ejecuta procesos: cada `runAsync` consume una respuesta sembrada
-- (`reply_run`) y cada `json.decode` un valor (`reply_decode`). El service
-- encadena schema -> snapshot, así que se siembran de a pares.
local function arm(r1, d1, r2, d2)
	reply_run(r1)
	reply_decode(d1)
	if r2 ~= nil then
		reply_run(r2)
		reply_decode(d2)
	end
end

local OK = { exitCode = 0, stdout = '{"ok":true}' }

-- ── 1. contrato de acciones espejado ────────────────────────────────────────

local acciones = 0
for name in pairs(ACTIONS) do acciones += 1 end
check("el service declara tantas acciones como keys.actions", acciones == #keys.actions, acciones)
for _, name in ipairs(keys.actions) do
	check("la accion esta implementada: " .. name, ACTIONS[name] ~= nil)
end

-- ── 2. ningún proceso pasa por un shell ────────────────────────────────────

for _, cmd in ipairs(commands) do
	check("argv no usa sh", cmd.argv[1] ~= "sh" and cmd.argv[1] ~= "bash", cmd.argv[1])
	check("argv va como tabla", type(cmd.argv) == "table")
end
check("el arranque sondea el doctor", #cmdsWith("b3l0w", "settings", "doctor") == 1)

-- ── 3. schema + snapshot: dos comandos y un índice por dominio ─────────────

local antes = #commands
arm(OK, schemaDoc, OK, fixture)
request({ action = "schema", nonce = "a1" })
check("schema pide el schema y el snapshot", #commands == antes + 2, #commands - antes)
check("el comando de schema es el del contrato", #cmdsWith("b3l0w", "settings", "umbriel", "schema") == 1)
check("el comando de snapshot es el del contrato", #cmdsWith("b3l0w", "settings", "umbriel", "snapshot") == 1)
local publicado = lastPublished()
check("publica el indice listo", publicado ~= nil and publicado.status == "ready", publicado and publicado.status)
check("publica el total del snapshot", publicado ~= nil and publicado.total == 8, publicado and publicado.total)
check("publica los dominios agrupados", publicado ~= nil and publicado.domains ~= nil and publicado.domains["beta"].count == 3)
check("publica el orden de dominios", publicado ~= nil and publicado.order[1] == "alpha")

-- ── 4. cache de la VM ──────────────────────────────────────────────────────

antes = #commands
request({ action = "schema", nonce = "a2" })
check("el schema cacheado no relanza procesos", #commands == antes, #commands - antes)
check("el segundo schema igual publica el indice", lastPublished() ~= nil and lastPublished().status == "ready")

-- ── 5. set: clave y JSON como argv separado, después re-snapshot ───────────

arm(OK, { ok = true }, OK, fixture)
antes = #commands
request({ action = "set", key = "alpha.class", value = "tiling", nonce = "s1" })
check("set lanza el binario y después el snapshot", #commands == antes + 2, #commands - antes)
local setCmd = cmdsWith("b3l0w", "settings", "umbriel", "set")[#cmdsWith("b3l0w", "settings", "umbriel", "set")]
check("set pasa la clave como argumento", setCmd ~= nil and setCmd.argv[5] == "alpha.class", setCmd and setCmd.argv[5])
check("set pasa el valor codificado como JSON", setCmd ~= nil and setCmd.argv[6] == '"tiling"', setCmd and setCmd.argv[6])

-- ── 6. set rechazado: clave desconocida y plantilla ────────────────────────

antes = #commands
request({ action = "set", key = "nope.nope", value = 1, nonce = "s2" })
check("una clave fuera del snapshot no escribe", #commands == antes, #commands - antes)
check("la clave desconocida se publica como error", lastPublished().error ~= nil and lastPublished().error.key == "nope.nope")
check("el error no rompe la lista", lastPublished().status == "ready")

antes = #commands
request({ action = "set", key = "gamma[]", value = true, nonce = "s3" })
check("una plantilla de array no se escribe", #commands == antes, #commands - antes)
check("la plantilla se rechaza con su mensaje", lastPublished().error ~= nil and lastPublished().error.key == "gamma[]")

-- ── 7. reset: el default lo pone el service ────────────────────────────────

arm(OK, { ok = true }, OK, fixture)
antes = #commands
request({ action = "reset", key = "beta.blur.radius", nonce = "r1" })
local resetCmd = cmdsWith("b3l0w", "settings", "umbriel", "set")[#cmdsWith("b3l0w", "settings", "umbriel", "set")]
check("reset escribe con el valor del schema", resetCmd ~= nil and resetCmd.argv[5] == "beta.blur.radius" and resetCmd.argv[6] == "2", resetCmd and resetCmd.argv[6])
check("reset después re-lee el snapshot", #commands == antes + 2, #commands - antes)

antes = #commands
request({ action = "reset", key = "alpha.mode", nonce = "r2" })
check("una clave sin default no se resetea", #commands == antes, #commands - antes)

-- ── 8. set que falla en el backend: mensaje y lista intacta ────────────────

arm({ exitCode = 2, stdout = '{"ok":false,"error":"bad value"}' }, { ok = false, error = "bad value" })
antes = #commands
request({ action = "set", key = "alpha.class", value = "x", nonce = "s4" })
check("un set rechazado no re-lee el snapshot", #commands == antes + 1, #commands - antes)
check("el mensaje del backend viaja a la UI", lastPublished().error ~= nil and lastPublished().error.message == "bad value", lastPublished().error and lastPublished().error.message)
check("el valor anterior sigue publicado", lastPublished().status == "ready" and lastPublished().total == 8)

-- ── 9. nonce repetido y acciones ───────────────────────────────────────────

antes = #commands
request({ action = "set", key = "alpha.class", value = "y", nonce = "s4" })
check("un nonce repetido no se ejecuta dos veces", #commands == antes, #commands - antes)

-- navegación por IPC: valida el destino y publica, sin procesos
local function lastNav()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.nav then out = item.value end
	end
	return out
end

antes = #commands
request({ action = "nav", page = "umbriel", query = "blur", filter = "modified", domain = "beta", nonce = "n1" })
check("nav no lanza procesos", #commands == antes, #commands - antes)
local nav = lastNav()
check("nav publica la pagina", nav ~= nil and nav.page == "umbriel", nav and nav.page)
check("nav publica la busqueda y el filtro", nav ~= nil and nav.query == "blur" and nav.filter == "modified" and nav.domain == "beta")
request({ action = "nav", page = "nope", nonce = "n2" })
check("nav a una pagina desconocida se descarta", lastNav().page == "umbriel")
request({ action = "nav", page = "umbriel", query = string.rep("x", 90), nonce = "n3" })
check("nav descarta una busqueda demasiado larga", lastNav().query == nil)

-- la tarjeta de Umbriel navega sin lanzar nada
antes = #commands
request({ action = "open", target = "umbriel", nonce = "o3" })
check("open umbriel no lanza procesos", #commands == antes, #commands - antes)
check("open umbriel publica la navegacion", lastNav().page == "umbriel")

antes = #commands
request({ action = "nope", nonce = "x1" })
check("una accion desconocida se descarta", #commands == antes, #commands - antes)

antes = #commands
request({ action = "open", target = "kitty", nonce = "o1" })
check("open sigue lanzando la app de la allowlist", #commands == antes + 1)
check("open usa el argv de la allowlist", #cmdsWith("kitty")[1] ~= nil)

antes = #commands
request({ action = "open", target = "rm -rf /", nonce = "o2" })
check("un target fuera de la allowlist no ejecuta nada", #commands == antes, #commands - antes)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
