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
		-- raices de estructura (B3a): el service deriva raices y campos de aca
		{ path = "window_rule", type = "array_of_tables" },
		{ path = "window_rule[].match.app_id", type = "string_or_string_array" },
		{ path = "window_rule[].blur", type = "bool", default = true },
		{ path = "output", type = "map" },
		{ path = "output.<name>.scale", type = "float", min = 0.25, max = 4.0 },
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

-- ── 10. estructuras (B3a): get/set de bloques completos ────────────────────

local function lastState(key)
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == key then out = item.value end
	end
	return out
end

local STRUCT = keys.structures
local valuesGet = { { match = { app_id = "kitty" } }, { name = "web" } }

-- get de una raiz: argv separado y valor publicado
arm(OK, { ok = true, value = valuesGet, type = "array_of_tables" })
antes = #commands
request({ action = "structure", root = "window_rule", nonce = "e1" })
check("structure lanza un get de la raiz", #commands == antes + 1, #commands - antes)
local getCmd = cmdsWith("b3l0w", "settings", "umbriel", "get")[#cmdsWith("b3l0w", "settings", "umbriel", "get")]
check("el get lleva la raiz como argumento", getCmd ~= nil and getCmd.argv[5] == "window_rule", getCmd and getCmd.argv[5])
local structureState = lastState(STRUCT)
check("publica la raiz lista", structureState ~= nil and structureState.status == "ready", structureState and structureState.status)
check("publica el valor completo", structureState ~= nil and structureState.value[1].match.app_id == "kitty")
check("publica raices y campos del schema", structureState ~= nil and #structureState.roots == 2 and #structureState.fields == 2, structureState and #structureState.fields)
check("publica la forma de la raiz", structureState ~= nil and structureState.kind == "array", structureState and structureState.kind)

-- una raiz sin escribir: el backend responde "clave desconocida" y el editor
-- arranca con la lista vacia, no con error
arm({ exitCode = 1, stdout = '{"ok":false,"error":"clave desconocida o sin valor: output"}' },
	{ ok = false, error = "clave desconocida o sin valor: output" })
antes = #commands
request({ action = "structure", root = "output", nonce = "e2" })
structureState = lastState(STRUCT)
check("una raiz sin valor no es error", structureState ~= nil and structureState.status == "ready", structureState and structureState.status)
check("una raiz sin valor arranca vacia", structureState ~= nil and type(structureState.value) == "table" and next(structureState.value) == nil)
check("la raiz vacia conserva su forma", structureState ~= nil and structureState.kind == "map", structureState and structureState.kind)

-- raiz desconocida: no lanza ningun proceso
antes = #commands
request({ action = "structure", root = "nope.nope", nonce = "e3" })
check("una raiz desconocida no lanza procesos", #commands == antes, #commands - antes)

-- guardar: set del bloque completo y relectura
arm(OK, { ok = true }, OK, { ok = true, value = valuesGet })
antes = #commands
request({ action = "save-structure", root = "window_rule", value = valuesGet, nonce = "e4" })
check("guardar lanza set y despues get", #commands == antes + 2, #commands - antes)
local setCmd = cmdsWith("b3l0w", "settings", "umbriel", "set")[#cmdsWith("b3l0w", "settings", "umbriel", "set")]
check("el set lleva la raiz como argumento", setCmd ~= nil and setCmd.argv[5] == "window_rule", setCmd and setCmd.argv[5])
check("el set lleva el JSON como argumento separado", setCmd ~= nil and type(setCmd.argv[6]) == "string" and setCmd.argv[6] ~= "", setCmd and setCmd.argv[6])
structureState = lastState(STRUCT)
check("tras guardar publica el valor releido", structureState ~= nil and structureState.status == "ready")

-- borrar un item: mismo set con el bloque sin el item
arm(OK, { ok = true }, OK, { ok = true, value = { valuesGet[1] } })
antes = #commands
request({ action = "delete-item", root = "window_rule", key = "2", value = { valuesGet[1] }, nonce = "e5" })
check("delete-item escribe el bloque sin el item", #commands == antes + 2, #commands - antes)

-- un set rechazado no re-lee y publica el error conservando el valor
arm({ exitCode = 2, stdout = '{"ok":false,"error":"bad block"}' }, { ok = false, error = "bad block" })
antes = #commands
request({ action = "save-structure", root = "window_rule", value = valuesGet, nonce = "e6" })
check("un guardado rechazado no re-lee", #commands == antes + 1, #commands - antes)
check("el error de estructura viaja a la UI", lastState(STRUCT) ~= nil and lastState(STRUCT).error == "bad block", lastState(STRUCT) and lastState(STRUCT).error)

-- ── 11. array vacio: `[]` y mapa vacio `{}` (fix B3b) ─────────────────────

local function lastSet()
	local list = cmdsWith("b3l0w", "settings", "umbriel", "set")
	return list[#list]
end

-- Luau no distingue un array vacio: `encode({})` da `{}` y el backend
-- responde `window_rule espera array, llegó map`. Se manda `[]`.
local encodedBefore = #encodedValues
arm(OK, { ok = true }, OK, { ok = true, value = {} })
request({ action = "delete-item", root = "window_rule", key = "1", value = {}, nonce = "f1" })
check("un array vacio se escribe como []", lastSet().argv[6] == "[]", lastSet().argv[6])
check("el array vacio no pasa por json.encode", #encodedValues == encodedBefore, #encodedValues - encodedBefore)

-- Un mapa vacio SI es `{}` (la raiz `output` es mapa).
arm(OK, { ok = true }, OK, { ok = true, value = {} })
request({ action = "delete-item", root = "output", key = "eDP-1", value = {}, nonce = "f2" })
check("un mapa vacio se escribe como {}", lastSet().argv[6] == "{}", lastSet().argv[6])

-- ── 12. trial de outputs (B3b): 15 s, Keep / Go back ─────────────────────

local before = { ["eDP-1"] = { scale = 1.5 } }
local after = { ["eDP-1"] = { scale = 2.0 } }

-- las reglas se guardan directo: no hay ventana de arrepentimiento
arm(OK, { ok = true }, OK, { ok = true, value = valuesGet })
request({ action = "save-structure", root = "window_rule", value = valuesGet, nonce = "t3" })
check("guardar reglas no abre trial", lastState(STRUCT).trial == nil)
check("sin trial el tick sigue en el intervalo largo", intervals[#intervals] == 120000, intervals[#intervals])

-- cargar output para tener el valor anterior
arm(OK, { ok = true, value = before })
request({ action = "structure", root = "output", nonce = "t0" })
check("el editor carga el output antes del trial", lastState(STRUCT).value["eDP-1"].scale == 1.5)

clock.now = 1000
arm(OK, { ok = true }, OK, { ok = true, value = after })
request({ action = "save-structure", root = "output", value = after, nonce = "t1" })
local trialState = lastState(STRUCT)
check("guardar output abre el trial", trialState.trial ~= nil and trialState.trial.root == "output", trialState.trial and trialState.trial.root)
check("el trial dura 15 s", trialState.trial ~= nil and trialState.trial.seconds == 15, trialState.trial and trialState.trial.seconds)
check("el trial pide tick de 1 s", intervals[#intervals] == 1000, intervals[#intervals])

-- el tick republica el restante y no gasta procesos
antes = #commands
clock.now = 7000
update()
check("el tick del trial no lanza procesos", #commands == antes, #commands - antes)
check("el tick republica el restante", lastState(STRUCT).trial ~= nil and lastState(STRUCT).trial.seconds == 9, lastState(STRUCT).trial and lastState(STRUCT).trial.seconds)

-- Keep: se queda el valor nuevo y vuelve el intervalo largo
antes = #commands
request({ action = "trial-keep", nonce = "k1" })
check("Keep no escribe nada", #commands == antes, #commands - antes)
check("Keep cierra el trial", lastState(STRUCT).trial == nil)
check("Keep restaura el tick largo", intervals[#intervals] == 120000, intervals[#intervals])

-- Go back: se reescribe el bloque anterior (mismo camino que un guardado)
local third = { ["eDP-1"] = { scale = 2.5 } }
clock.now = 9000
arm(OK, { ok = true }, OK, { ok = true, value = third })
request({ action = "save-structure", root = "output", value = third, nonce = "t4" })
check("un segundo guardado vuelve a abrir el trial", lastState(STRUCT).trial ~= nil)
antes = #commands
arm(OK, { ok = true }, OK, { ok = true, value = after })
request({ action = "trial-revert", nonce = "k2" })
check("Go back escribe el bloque anterior y re-lee", #commands == antes + 2, #commands - antes)
check("Go back usa la raiz del trial", lastSet().argv[5] == "output", lastSet().argv[5])
local restored = encodedValues[#encodedValues]
check("Go back restaura el valor anterior", type(restored) == "table" and restored["eDP-1"] ~= nil and restored["eDP-1"].scale == 2.0, restored and restored["eDP-1"] and restored["eDP-1"].scale)
check("Go back cierra el trial", lastState(STRUCT).trial == nil)
check("Go back vuelve al intervalo largo", intervals[#intervals] == 120000, intervals[#intervals])

-- vencimiento: `update()` restaura solo y el banner desaparece
local expiresAt = 30000
clock.now = expiresAt - 15000
arm(OK, { ok = true }, OK, { ok = true, value = third })
request({ action = "save-structure", root = "output", value = third, nonce = "t5" })
check("el tercer guardado abre trial", lastState(STRUCT).trial ~= nil and lastState(STRUCT).trial.seconds == 15)
antes = #commands
arm(OK, { ok = true }, OK, { ok = true, value = after })
clock.now = expiresAt
update()
check("al vencer se restaura solo", #commands == antes + 2, #commands - antes)
check("al vencer el trial desaparece", lastState(STRUCT).trial == nil)
check("al vencer se relee el valor restaurado", lastState(STRUCT).status == "ready" and lastState(STRUCT).value["eDP-1"].scale == 2.0)

-- un set fallido no abre trial
clock.now = 40000
arm({ exitCode = 2, stdout = '{"ok":false,"error":"bad output"}' }, { ok = false, error = "bad output" })
request({ action = "save-structure", root = "output", value = after, nonce = "t6" })
check("un guardado fallido no abre trial", lastState(STRUCT).trial == nil)
check("el error del guardado viaja a la UI", lastState(STRUCT).error == "bad output", lastState(STRUCT).error)

-- IPC sin payload (`noctalia msg plugin … trial-keep`): la accion corre igual
clock.now = 50000
arm(OK, { ok = true }, OK, { ok = true, value = after })
request({ action = "save-structure", root = "output", value = after, nonce = "t7" })
check("el guardado por IPC abre trial", lastState(STRUCT).trial ~= nil)
onIpc("trial-keep", "")
check("Keep por IPC sin payload funciona", lastState(STRUCT).trial == nil)
onIpc("trial-keep", "{}")
check("Keep por IPC con payload vacio no falla", lastState(STRUCT).trial == nil)

-- ── 13. bordes del trial (tester): borrar, encadenar guardados y reinicio ──

local function setCount()
	return #cmdsWith("b3l0w", "settings", "umbriel", "set")
end

-- borrar el ultimo item de `output` es un guardado: tambien abre la ventana y
-- `Go back` devuelve el item borrado.
clock.now = 60000
arm(OK, { ok = true }, OK, { ok = true, value = {} })
request({ action = "delete-item", root = "output", key = "eDP-1", value = {}, nonce = "t8" })
check("borrar un item de output abre el trial", lastState(STRUCT).trial ~= nil and lastState(STRUCT).trial.root == "output")
check("el borrado sigue escribiendo el mapa vacio", lastSet().argv[6] == "{}", lastSet().argv[6])
arm(OK, { ok = true }, OK, { ok = true, value = after })
request({ action = "trial-revert", nonce = "k3" })
check("Go back de un borrado reescribe el item", (function()
	local written = encodedValues[#encodedValues]
	return type(written) == "table" and written["eDP-1"] ~= nil and written["eDP-1"].scale == 2.0
end)())

-- dos guardados seguidos: la ventana vuelve al valor inmediatamente anterior
local v1 = { ["eDP-1"] = { scale = 3.0 } }
local v2 = { ["eDP-1"] = { scale = 3.5 } }
clock.now = 70000
arm(OK, { ok = true }, OK, { ok = true, value = v1 })
request({ action = "save-structure", root = "output", value = v1, nonce = "t9" })
check("el primer guardado de la cadena abre trial", lastState(STRUCT).trial ~= nil)
clock.now = 71000
arm(OK, { ok = true }, OK, { ok = true, value = v2 })
request({ action = "save-structure", root = "output", value = v2, nonce = "t10" })
check("el segundo guardado reabre el trial con 15 s", lastState(STRUCT).trial ~= nil and lastState(STRUCT).trial.seconds == 15)
arm(OK, { ok = true }, OK, { ok = true, value = v1 })
request({ action = "trial-revert", nonce = "k4" })
check("Go back vuelve al guardado inmediatamente anterior", (function()
	local written = encodedValues[#encodedValues]
	return type(written) == "table" and written["eDP-1"].scale == 3.0
end)())

-- mientras el trial corre, el editor puede mirar otra raiz: el trial viaja con
-- SU raiz (el panel filtra por `trial.root`) y no se pierde.
clock.now = 80000
arm(OK, { ok = true }, OK, { ok = true, value = v2 })
request({ action = "save-structure", root = "output", value = v2, nonce = "t11" })
check("el trial queda armado sobre output", lastState(STRUCT).trial ~= nil)
arm(OK, { ok = true, value = valuesGet })
request({ action = "structure", root = "window_rule", nonce = "t12" })
check("el editor de otra raiz conserva el trial de output", lastState(STRUCT).trial ~= nil and lastState(STRUCT).trial.root == "output")

-- reinicio del service durante la ventana: el trial vive en memoria y NO queda
-- una restauracion pendiente (documentado en README/bugs).
onExit(0, "test")
local setsBefore = setCount()
clock.now = 400000
update()
check("tras reiniciar el service no hay restauracion pendiente", setCount() == setsBefore, setCount() - setsBefore)
check("tras reiniciar el service no se republica un trial", lastState(STRUCT).trial ~= nil and lastState(STRUCT).trial.root == "output")

-- ── 14. contrato de las acciones nuevas ───────────────────────────────────

for _, name in ipairs({ "trial-keep", "trial-revert" }) do
	check("la accion del trial esta en keys.actions: " .. name, (function()
		for _, action in ipairs(keys.actions) do
			if action == name then return true end
		end
		return false
	end)())
end

-- ningun comando nuevo paso por un shell
for _, cmd in ipairs(commands) do
	if type(cmd.argv) == "table" then
		check("estructuras no usa shell", cmd.argv[1] ~= "sh" and cmd.argv[1] ~= "bash", cmd.argv[1])
	end
end

-- ── 15. atajos (B4): get de los dos mapas, set del mapa completo ──────────

local KBD = keys.keybinds
local function lastKb()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == KBD then out = item.value end
	end
	return out
end
local function lastGet()
	local list = cmdsWith("b3l0w", "settings", "umbriel", "get")
	return list[#list]
end

-- Nada escrito en el TOML: el backend responde `clave desconocida o sin valor`
-- y el editor arranca con los dos mapas vacios (`{}` es valido, no es error).
reply_run({ exitCode = 1, stdout = '{"ok":false,"error":"clave desconocida o sin valor: keybinds"}' })
reply_decode({ ok = false, error = "clave desconocida o sin valor: keybinds" })
reply_run(OK)
reply_decode({ ok = true, value = {} })
antes = #commands
request({ action = "keybinds", nonce = "b1" })
check("keybinds lee los dos mapas en serie", #commands == antes + 2, #commands - antes)
local kbCmd = cmdsWith("b3l0w", "settings", "umbriel", "get")[#cmdsWith("b3l0w", "settings", "umbriel", "get") - 1]
check("la primera lectura es keybinds", kbCmd ~= nil and kbCmd.argv[5] == "keybinds", kbCmd and kbCmd.argv[5])
check("la segunda lectura es global_shortcuts", lastGet().argv[5] == "global_shortcuts", lastGet().argv[5])
local kbState = lastKb()
check("la lectura de atajos queda lista", kbState ~= nil and kbState.status == "ready", kbState and kbState.status)
check("un mapa sin valor arranca vacio", kbState ~= nil and next(kbState.keybinds) == nil and next(kbState.global) == nil)
check("la lectura no deja error", kbState ~= nil and kbState.error == nil)

-- guardar: set del mapa completo y relectura de los dos mapas
local kbMap = { ["Mod+T"] = { action = "spawn kitty" }, ["Mod+Q"] = "spawn kitty -e yazi" }
local gMap = { kitty = { terminal = "Mod+Shift+Return" } }
reply_run(OK)
reply_decode({ ok = true })
reply_run(OK)
reply_decode({ ok = true, value = kbMap })
reply_run(OK)
reply_decode({ ok = true, value = gMap })
antes = #commands
request({ action = "save-keybinds", value = kbMap, nonce = "b2" })
check("guardar atajos escribe y re-lee", #commands == antes + 3, #commands - antes)
local setCmd2 = cmdsWith("b3l0w", "settings", "umbriel", "set")[#cmdsWith("b3l0w", "settings", "umbriel", "set")]
check("el set lleva el nombre del mapa", setCmd2 ~= nil and setCmd2.argv[5] == "keybinds", setCmd2 and setCmd2.argv[5])
check("el set lleva el JSON como argumento separado", setCmd2 ~= nil and type(setCmd2.argv[6]) == "string" and setCmd2.argv[6] ~= "")
check("el set codifica el mapa completo", encodedValues[#encodedValues] == kbMap)
kbState = lastKb()
check("tras guardar publica el mapa releido", kbState ~= nil and kbState.keybinds["Mod+T"] ~= nil)
check("tras guardar publica los global shortcuts", kbState ~= nil and kbState.global.kitty.terminal == "Mod+Shift+Return")

-- mapa vacio: `{}` sin pasar por json.encode de una tabla con claves
reply_run(OK)
reply_decode({ ok = true })
reply_run(OK)
reply_decode({ ok = true, value = {} })
reply_run(OK)
reply_decode({ ok = true, value = {} })
antes = #commands
request({ action = "save-keybinds", value = {}, nonce = "b3" })
check("un mapa de atajos vacio escribe {}", cmdsWith("b3l0w", "settings", "umbriel", "set")[#cmdsWith("b3l0w", "settings", "umbriel", "set")].argv[6] == "{}")
check("el mapa vacio se codifica sin entradas", type(encodedValues[#encodedValues]) == "table" and next(encodedValues[#encodedValues]) == nil)

-- mapa con forma invalida: no se manda nada
antes = #commands
request({ action = "save-keybinds", value = { "no-es-una-tabla-de-chords" }, nonce = "b4" })
check("un mapa invalido no lanza procesos", #commands == antes, #commands - antes)
check("el mapa invalido se publica como error", lastKb() ~= nil and lastKb().error ~= nil)

-- global shortcuts: mismo camino con su nombre de raiz
reply_run(OK)
reply_decode({ ok = true })
reply_run(OK)
reply_decode({ ok = true, value = kbMap })
reply_run(OK)
reply_decode({ ok = true, value = { kitty = { terminal = "Mod+Alt+T" } } })
antes = #commands
request({ action = "save-global-shortcuts", value = { kitty = { terminal = "Mod+Alt+T" } }, nonce = "b5" })
check("guardar global escribe y re-lee", #commands == antes + 3, #commands - antes)
local gCmd = cmdsWith("b3l0w", "settings", "umbriel", "set")[#cmdsWith("b3l0w", "settings", "umbriel", "set")]
check("el set global usa su raiz", gCmd ~= nil and gCmd.argv[5] == "global_shortcuts", gCmd and gCmd.argv[5])
check("el global releido se publica", lastKb().global.kitty.terminal == "Mod+Alt+T", lastKb().global.kitty and lastKb().global.kitty.terminal)

-- un global con valor no-string no se manda
antes = #commands
request({ action = "save-global-shortcuts", value = { kitty = { terminal = 7 } }, nonce = "b6" })
check("un global invalido no lanza procesos", #commands == antes, #commands - antes)

-- set rechazado por el backend: no re-lee y conserva el mapa publicado
reply_run({ exitCode = 2, stdout = '{"ok":false,"error":"bad keybinds"}' })
reply_decode({ ok = false, error = "bad keybinds" })
antes = #commands
request({ action = "save-keybinds", value = kbMap, nonce = "b7" })
check("un guardado rechazado no re-lee", #commands == antes + 1, #commands - antes)
check("el error del guardado viaja a la UI", lastKb().error == "bad keybinds", lastKb().error)
check("el error conserva el mapa leido", lastKb().status == "ready" and lastKb().keybinds["Mod+T"] ~= nil)

-- nav a la pagina de atajos: valida el destino y no lanza procesos
antes = #commands
request({ action = "nav", page = "keybinds", nonce = "b8" })
check("nav a keybinds no lanza procesos", #commands == antes, #commands - antes)
check("nav a keybinds publica la pagina", lastNav().page == "keybinds", lastNav().page)

-- ningun comando de atajos paso por un shell
for _, cmd in ipairs(commands) do
	if type(cmd.argv) == "table" then
		check("atajos no usan shell", cmd.argv[1] ~= "sh" and cmd.argv[1] ~= "bash", cmd.argv[1])
	end
end

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
