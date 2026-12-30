--!nocheck
-- Spec del service de Teclado (P9a): el contrato de acciones, la lectura del
-- catalogo de XKB y de los valores efectivos, la escritura por el backend y
-- el ciclo de layout.
--
-- El stub de host registra cada `runAsync` en `commands` y devuelve la
-- respuesta sembrada con `reply_run`.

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

local function request(payload)
	fire(keys.request, payload)
end

local function lastKb()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.keyboard then out = item.value end
	end
	return out
end

local function lastArg(cmd, index)
	if cmd == nil then return nil end
	return cmd.argv[index]
end

-- ── 1. el contrato de acciones ──────────────────────────────────────────────

for _, name in ipairs({ "keyboard", "keyboard-set", "keyboard-next" }) do
	local found = false
	for _, action in ipairs(keys.actions) do
		if action == name then found = true end
	end
	check("keys.actions declara " .. name, found)
	check("el service implementa " .. name, ACTIONS[name] ~= nil)
end

check("el teclado es una pagina local", TARGETS.keyboard ~= nil and TARGETS.keyboard.kind == "page" and TARGETS.keyboard.page == "keyboard")
check("el teclado tiene su propia clave de estado", keys.keyboard == "b3l0w_settings_keyboard", keys.keyboard)

-- ── 2. la lectura del catalogo de XKB ───────────────────────────────────────
--
-- El service lee `/usr/share/X11/xkb/rules/evdev.lst` con `noctalia.readFile`
-- (el host) y lo parsea por tramos (el callback del host tiene ~1 ms de CPU).

local EVDEV = [[
! model
pc86            Generic 86-key PC
  pc105         Generic 105-key PC
! layout
latam           Spanish (Latin American)
  us            English (US)
! variant
nodeadkeys      latam: Spanish (Latin American, no dead keys)
! option
grp             Switching to another layout
  grp:alt_shift_toggle    Alt+Shift toggles the layout
]]

files["/usr/share/X11/xkb/rules/evdev.lst"] = EVDEV

-- Las ocho claves se leen con `umbriel config get <clave>` (NO existe
-- `umbriel msg config get`).
local function replyCurrent()
	reply_run({ exitCode = 0, stdout = "latam\n" })
	reply_run({ exitCode = 0, stdout = "\n" })
	reply_run({ exitCode = 0, stdout = "grp\n" })
	reply_run({ exitCode = 0, stdout = "pc105\n" })
	reply_run({ exitCode = 0, stdout = "25\n" })
	reply_run({ exitCode = 0, stdout = "600\n" })
	reply_run({ exitCode = 0, stdout = "true\n" })
	reply_run({ exitCode = 0, stdout = "global\n" })
end

reset_replies()
-- Las ocho claves y los layouts activos se leen cuando el catalogo termina
-- de parsearse (en el primer `update()`), asi que las respuestas van antes.
replyCurrent()
reply_run({ exitCode = 0, stdout = "* Spanish (Latin American)\n" })
-- H-08 (P13b): el valor GUARDADO del layout se lee del backend (puede ser un
-- CSV de una config vieja). El decode devuelve el valor crudo.
reply_run({ exitCode = 0, stdout = '{"key":"input.keyboard.layout","value":"latam,gb"}' })
reply_decode({ key = "input.keyboard.layout", value = "latam,gb", type = "string" })

local antes = #commands
request({ action = "keyboard", nonce = "kb1" })
check("la lectura pide el catalogo por el host", #commands == antes, #commands - antes)
check("el catalogo se pide una vez", #cmdsWith("umbriel", "config", "get", "input.keyboard.layout") == 0)

-- El parseo del catalogo va por tramos: cada `update()` avanza un tramo.
local kb = lastKb()
check("la pagina avisa que esta cargando", kb ~= nil and kb.status == "loading", kb and kb.status)
check("el catalogo todavia no esta", kb ~= nil and #kb.catalog.layouts == 0, kb and #kb.catalog.layouts)

-- El parseo del catalogo va por tramos: el primer `update()` lo termina y
-- recien ahi se leen las ocho claves y los layouts activos.
update()
kb = lastKb()
check("el primer tramo ya leyo el catalogo", kb ~= nil and #kb.catalog.layouts == 2, kb and #kb.catalog.layouts)
check("el layout se lee con su descripcion", kb ~= nil and kb.catalog.layouts[1].id == "latam" and kb.catalog.layouts[1].desc == "Spanish (Latin American)",
	kb and kb.catalog.layouts[1] and kb.catalog.layouts[1].id)
check("las variantes se leen", kb ~= nil and #kb.catalog.variants == 1, kb and #kb.catalog.variants)
check("las opciones se leen", kb ~= nil and #kb.catalog.options == 2, kb and #kb.catalog.options)
check("los modelos se leen", kb ~= nil and #kb.catalog.models == 2, kb and #kb.catalog.models)

-- Las ocho claves se leen con `umbriel config get` (una por clave).
check("las ocho claves se leen", #cmdsWith("umbriel", "config", "get") == 8, #cmdsWith("umbriel", "config", "get"))
check("la clave se pide con el prefijo de Umbriel", #cmdsWith("umbriel", "config", "get", "input.keyboard.repeat_rate") == 1)
check("no se usa `umbriel msg config get`", #cmdsWith("umbriel", "msg", "config", "get") == 0)
check("los layouts activos se leen", #cmdsWith("umbriel", "keyboard-layouts") == 1)
check("el estado queda listo", kb ~= nil and kb.status == "ready", kb and kb.status)
check("el layout efectivo se publica", kb ~= nil and kb.current.layout == "latam", kb and kb.current and kb.current.layout)
check("la velocidad efectiva se publica", kb ~= nil and kb.current.repeat_rate == "25", kb and kb.current and kb.current.repeat_rate)
check("el track efectivo se publica", kb ~= nil and kb.current.track_layout == "global", kb and kb.current and kb.current.track_layout)
check("el layout activo se publica", kb ~= nil and kb.active ~= nil and kb.active.active == 1, kb and kb.active and kb.active.active)
check("la lectura no publica error", kb ~= nil and kb.error == nil, kb and kb.error)
-- H-08: el valor guardado se lee del backend (no del compositor) para saber
-- si la config vieja tiene un CSV.
check("el layout guardado se lee del backend", #cmdsWith("b3l0w", "settings", "umbriel", "get", "input.keyboard.layout") == 1,
	#cmdsWith("b3l0w", "settings", "umbriel", "get", "input.keyboard.layout"))
check("los sobrantes del CSV guardado se publican", kb ~= nil and kb.layoutExtra ~= nil and #kb.layoutExtra == 1
	and kb.layoutExtra[1] == "gb", kb and kb.layoutExtra)

-- El timeout de lectura es de 10 s.
local getCmd = cmdsWith("umbriel", "config", "get")[1]
check("la lectura usa un timeout de 10 s", getCmd ~= nil and getCmd.timeout == 10000, getCmd and getCmd.timeout)

-- ── 3. la escritura por el backend ──────────────────────────────────────────

-- Un layout del catalogo: el backend escribe `input.keyboard.layout`.
reset_replies()
reply_run({ exitCode = 0, stdout = '{"ok":true}' })
reply_run({ exitCode = 0, stdout = "" })
replyCurrent()
reply_run({ exitCode = 0, stdout = "* Spanish (Latin American)\n" })

request({ action = "keyboard-set", nonce = "kb2", key = "layout", value = "us" })
local sets = cmdsWith("b3l0w", "settings", "umbriel", "set")
check("la escritura va por el backend", #sets == 1, #sets)
check("la clave lleva el prefijo de Umbriel", lastArg(sets[1], 5) == "input.keyboard.layout", lastArg(sets[1], 5))
check("el valor va como JSON", lastArg(sets[1], 6) == '"us"', lastArg(sets[1], 6))
check("el backend es el que escribe", sets[1].argv[1] == "b3l0w" and sets[1].argv[2] == "settings")
check("despues de escribir se recarga la config", #cmdsWith("umbriel", "msg", "config-reload") == 1)
check("no se usa `umbriel config set` (es runtime)", #cmdsWith("umbriel", "config", "set") == 0)
check("no se llama a localectl", #cmdsWith("localectl") == 0)
check("no se expone keyboard-layout-set", #cmdsWith("umbriel", "msg", "keyboard-layout-set") == 0)

kb = lastKb()
check("la escritura se confirma", kb ~= nil and kb.saved == "layout", kb and kb.saved)

-- Un valor invalido NO llega al backend.
local antesSet = #cmdsWith("b3l0w", "settings", "umbriel", "set")
request({ action = "keyboard-set", nonce = "kb3", key = "layout", value = "zzz" })
check("un layout inexistente no se escribe", #cmdsWith("b3l0w", "settings", "umbriel", "set") == antesSet,
	#cmdsWith("b3l0w", "settings", "umbriel", "set") - antesSet)
kb = lastKb()
-- El stub traduce con la clave: el mensaje exacto es el que se usa.
check("el layout inexistente se avisa", kb ~= nil and kb.error == "keyboard.error.invalid", kb and kb.error)

-- Una clave que no es de la pagina NO llega al backend.
request({ action = "keyboard-set", nonce = "kb4", key = "brightness", value = 10 })
check("una clave desconocida no se escribe", #cmdsWith("b3l0w", "settings", "umbriel", "set") == antesSet,
	#cmdsWith("b3l0w", "settings", "umbriel", "set") - antesSet)
kb = lastKb()
check("la clave desconocida se avisa", kb ~= nil and kb.error == "keyboard.error.key", kb and kb.error)

-- Los sliders validan el rango del schema.
request({ action = "keyboard-set", nonce = "kb5", key = "repeat_rate", value = 2000 })
check("una velocidad fuera de rango no se escribe", #cmdsWith("b3l0w", "settings", "umbriel", "set") == antesSet,
	#cmdsWith("b3l0w", "settings", "umbriel", "set") - antesSet)

-- El track layout solo acepta el enum del schema.
request({ action = "keyboard-set", nonce = "kb6", key = "track_layout", value = "bogus" })
check("un track invalido no se escribe", #cmdsWith("b3l0w", "settings", "umbriel", "set") == antesSet,
	#cmdsWith("b3l0w", "settings", "umbriel", "set") - antesSet)

-- Un valor valido si se escribe.
reset_replies()
reply_run({ exitCode = 0, stdout = '{"ok":true}' })
reply_run({ exitCode = 0, stdout = "" })
replyCurrent()
reply_run({ exitCode = 0, stdout = "* Spanish (Latin American)\n" })
request({ action = "keyboard-set", nonce = "kb7", key = "repeat_rate", value = 40 })
local sets2 = cmdsWith("b3l0w", "settings", "umbriel", "set")
check("el slider se escribe", #sets2 == antesSet + 1, #sets2 - antesSet)
check("la clave del slider es la correcta", lastArg(sets2[#sets2], 5) == "input.keyboard.repeat_rate", lastArg(sets2[#sets2], 5))
check("el valor del slider es un numero", lastArg(sets2[#sets2], 6) == "40", lastArg(sets2[#sets2], 6))

-- El numlock se escribe como booleano.
reset_replies()
reply_run({ exitCode = 0, stdout = '{"ok":true}' })
reply_run({ exitCode = 0, stdout = "" })
replyCurrent()
reply_run({ exitCode = 0, stdout = "* Spanish (Latin American)\n" })
request({ action = "keyboard-set", nonce = "kb8", key = "numlock_toggle", value = false })
local sets3 = cmdsWith("b3l0w", "settings", "umbriel", "set")
check("el numlock se escribe", #sets3 == antesSet + 2, #sets3 - antesSet)
check("el numlock va como booleano", lastArg(sets3[#sets3], 6) == "false", lastArg(sets3[#sets3], 6))

-- ── 4. ciclar el layout ─────────────────────────────────────────────────────

reset_replies()
reply_run({ exitCode = 0, stdout = "" })
reply_run({ exitCode = 0, stdout = "* English (US)\n" })
request({ action = "keyboard-next", nonce = "kb9" })
check("ciclar llama a la accion del compositor", #cmdsWith("umbriel", "msg", "keyboard-layout-next") == 1)
check("ciclar no escribe en el backend", #cmdsWith("b3l0w", "settings", "umbriel", "set") == antesSet + 2,
	#cmdsWith("b3l0w", "settings", "umbriel", "set") - (antesSet + 2))
kb = lastKb()
check("ciclar avisa que se ciclo", kb ~= nil and kb.result ~= nil, kb and kb.result)
check("el layout activo se vuelve a leer", kb ~= nil and kb.active ~= nil and kb.active.names[1] == "English (US)",
	kb and kb.active and kb.active.names and kb.active.names[1])

-- ── 5. la allowlist de binarios ─────────────────────────────────────────────

-- Ningun comando de teclado pasa por un shell ni trae sudo/pacman.
for _, cmd in ipairs(commands) do
	local bin = tostring(cmd.argv[1])
	check("el binario esta en la allowlist: " .. bin,
		bin == "umbriel" or bin == "b3l0w")
	check("ningun comando pasa por un shell", bin ~= "sh" and bin ~= "bash")
	for _, arg in ipairs(cmd.argv) do
		local text = tostring(arg)
		check("ningun argumento trae sudo", text ~= "sudo")
		check("ningun argumento trae pacman", text ~= "pacman")
		check("ningun argumento trae localectl", text ~= "localectl")
		check("ningun argumento trae docker", text ~= "docker")
	end
end

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
