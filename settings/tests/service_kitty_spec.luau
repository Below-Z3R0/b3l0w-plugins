--!nocheck
-- Spec del service de Terminal (P9b): el contrato de acciones, la lectura de
-- `kitty.conf` y de las fuentes reales, la escritura con backup y recarga,
-- el undo y el boton de abrir kitty.
--
-- El stub de host registra cada `runAsync` en `commands` y devuelve la
-- respuesta sembrada con `reply_run`. Los archivos se siembran en `files`:
-- el `kitty.conf` REAL NUNCA se escribe en las pruebas.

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

local function lastKitty()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.kitty then out = item.value end
	end
	return out
end

local function lastArg(cmd, index)
	if cmd == nil then return nil end
	return cmd.argv[index]
end

-- ── 1. el contrato de acciones ──────────────────────────────────────────────

for _, name in ipairs({ "kitty", "kitty-set", "kitty-undo", "kitty-open" }) do
	local found = false
	for _, action in ipairs(keys.actions) do
		if action == name then found = true end
	end
	check("keys.actions declara " .. name, found)
	check("el service implementa " .. name, ACTIONS[name] ~= nil)
end

check("kitty es una pagina local", TARGETS.kitty ~= nil and TARGETS.kitty.kind == "page" and TARGETS.kitty.page == "kitty")
check("kitty tiene su propia clave de estado", keys.kitty == "b3l0w_settings_kitty", keys.kitty)

-- ── 2. la lectura de kitty.conf y de las fuentes ─────────────────────────────

-- El HOME del host simulado: el service resuelve el path con el.
env.HOME = "/home/usuario"

local CONF = [[
font_family      JetBrainsMono Nerd Font
font_size 11.0
cursor #f4b8e4
cursor #f4b8e4
scrollbar scrolled
tab_bar_style powerline
include themes/noctalia.conf
]]

local CONF_PATH = "/home/usuario/.config/kitty/kitty.conf"
files[CONF_PATH] = CONF

-- `fc-list : family` devuelve las familias instaladas y `fc-match` resuelve
-- la fuente pedida (que NO esta instalada).
local MONO = "Adwaita Mono\nNoto Sans Mono\n"
local FAMILIES = "Adwaita Mono\nMesloLGS Nerd Font\nNoto Sans Mono\n"

reset_replies()
-- Las respuestas se consumen en FIFO y en el orden de las llamadas: las
-- monoespaciadas, todas las familias y despues el `fc-match` del aviso de
-- fuente faltante (que el service pide cuando ya publico las fuentes).
reply_run({ exitCode = 0, stdout = MONO })
reply_run({ exitCode = 0, stdout = FAMILIES })
reply_run({ exitCode = 0, stdout = "Noto Sans Mono\n" })

request({ action = "kitty", nonce = "kt1" })

local kt = lastKitty()
check("la pagina avisa que esta cargando", kt ~= nil and kt.status == "loading", kt and kt.status)
check("las fuentes mono se piden con fc-list", #cmdsWith("fc-list", ":spacing=100", "family") == 1,
	#cmdsWith("fc-list", ":spacing=100", "family"))
check("las fuentes todas se piden con fc-list", #cmdsWith("fc-list", ":", "family") == 1, #cmdsWith("fc-list", ":", "family"))
check("el timeout de fc-list es de 10 s", (function()
	local cmd = cmdsWith("fc-list", ":", "family")[1]
	return cmd ~= nil and cmd.timeout == 10000
end)())

-- El parseo de las fuentes va por tramos: cada `update()` avanza un tramo.
update()
kt = lastKitty()
check("las fuentes ya se publicaron", kt ~= nil and #kt.fonts == 3, kt and #kt.fonts)
check("las fuentes mono se publicaron", kt ~= nil and #kt.monoFonts == 2, kt and #kt.monoFonts)
check("la fuente del archivo se publica", kt ~= nil and kt.values.font_family == "JetBrainsMono Nerd Font", kt and kt.values and kt.values.font_family)
check("las ocurrencias se publican", kt ~= nil and kt.occurrences.cursor == 2, kt and kt.occurrences and kt.occurrences.cursor)
check("la fuente pedida se publica", kt ~= nil and kt.fontRequested == "JetBrainsMono Nerd Font", kt and kt.fontRequested)
check("el estado queda listo", kt ~= nil and kt.status == "ready", kt and kt.status)

-- La fuente no esta instalada: `fc-match` resuelve otra y la pagina avisa.
check("se pide fc-match", #cmdsWith("fc-match", "-f", "%{family}\\n", "JetBrainsMono Nerd Font") == 1,
	#cmdsWith("fc-match", "-f", "%{family}\\n", "JetBrainsMono Nerd Font"))
check("la fuente ausente se avisa", kt ~= nil and kt.fontMissing == true, kt and kt.fontMissing)
check("la familia resuelta se publica", kt ~= nil and kt.fontResolved == "Noto Sans Mono", kt and kt.fontResolved)
-- La familia pedida sale del ARCHIVO (no de un default): con la fuente del
-- archivo ausente, el aviso tiene que nombrarla.
check("la fuente pedida sale del archivo", kt ~= nil and kt.fontRequested == "JetBrainsMono Nerd Font",
	kt and kt.fontRequested)
check("la lectura no publica error", kt ~= nil and kt.error == nil, kt and kt.error)

-- ── 3. la escritura con backup y recarga ────────────────────────────────────

local function sembrarEscritura()
	reset_replies()
	-- La escritura: la recarga (`kitten @ load-config`), la relectura
	-- (`fc-list`) y el `fc-match` del aviso de fuente.
	reply_run({ exitCode = 0, stdout = "" })
	reply_run({ exitCode = 0, stdout = FAMILIES })
	reply_run({ exitCode = 0, stdout = "Noto Sans Mono\n" })
end

sembrarEscritura()
request({ action = "kitty-set", nonce = "kt2", key = "cursor_shape", value = "underline" })

-- El archivo se escribe con backup + tmp + rename.
check("se escribe un backup", #writes >= 2, #writes)
check("el backup vive al lado del archivo", (function()
	for _, w in ipairs(writes) do
		if string.find(w.path, "/home/usuario/.config/kitty/kitty.conf.bak-", 1, true) == 1 then return true end
	end
	return false
end)())
check("se escribe a un tmp", (function()
	for _, w in ipairs(writes) do
		if w.path == CONF_PATH .. ".tmp" then return true end
	end
	return false
end)())
check("el tmp se renombra al archivo", (function()
	for _, name in ipairs(removed) do
		if name == CONF_PATH .. ".tmp" then return false end
	end
	return files[CONF_PATH] ~= nil
end)())
check("el archivo final tiene el valor nuevo", (function()
	local conf = kittyModel.parseConf(files[CONF_PATH] or "")
	return conf.values.cursor_shape == "underline"
end)())
check("el archivo final conserva el resto", (function()
	local conf = kittyModel.parseConf(files[CONF_PATH] or "")
	return conf.values.include == "themes/noctalia.conf" and conf.values.font_family == "JetBrainsMono Nerd Font"
end)())
check("el backup tiene el valor viejo", (function()
	for _, w in ipairs(writes) do
		if string.find(w.path, "/home/usuario/.config/kitty/kitty.conf.bak-", 1, true) == 1 then
			local conf = kittyModel.parseConf(w.text)
			return conf.values.cursor_shape == nil
		end
	end
	return false
end)())

-- La recarga de los kitty vivos.
check("se recarga la config", #cmdsWith("kitten", "@", "load-config") == 1, #cmdsWith("kitten", "@", "load-config"))
kt = lastKitty()
check("la escritura se confirma", kt ~= nil and kt.saved == "cursor_shape", kt and kt.saved)
check("el backup queda publicado", kt ~= nil and tostring(kt.lastBackup) ~= "", kt and kt.lastBackup)

-- Una clave que no es de la pagina NO se escribe.
local antesWrites = #writes
request({ action = "kitty-set", nonce = "kt3", key = "map", value = "x" })
check("una clave desconocida no se escribe", #writes == antesWrites, #writes - antesWrites)
kt = lastKitty()
check("la clave desconocida se avisa", kt ~= nil and kt.error == "kitty.error.key", kt and kt.error)

-- Un valor fuera de rango NO se escribe.
request({ action = "kitty-set", nonce = "kt4", key = "font_size", value = "99" })
check("un valor fuera de rango no se escribe", #writes == antesWrites, #writes - antesWrites)
kt = lastKitty()
check("el valor invalido se avisa", kt ~= nil and kt.error == "kitty.error.value", kt and kt.error)

-- Una fuente que NO esta instalada NO se escribe.
sembrarEscritura()
request({ action = "kitty-set", nonce = "kt5", key = "font_family", value = "Fuente Inventada" })
check("una fuente no instalada no se escribe", #writes == antesWrites, #writes - antesWrites)
kt = lastKitty()
check("la fuente no instalada se avisa", kt ~= nil and kt.error == "kitty.error.font", kt and kt.error)

-- Una fuente instalada SI se escribe.
sembrarEscritura()
request({ action = "kitty-set", nonce = "kt6", key = "font_family", value = "Adwaita Mono" })
check("una fuente instalada se escribe", #writes > antesWrites, #writes - antesWrites)
check("la fuente queda en el archivo", (function()
	local conf = kittyModel.parseConf(files[CONF_PATH] or "")
	return conf.values.font_family == "Adwaita Mono"
end)())

-- ── 4. el undo ──────────────────────────────────────────────────────────────

-- Se busca el backup que el service publico en la escritura anterior.
local backupPath = ""
for _, item in ipairs(sent) do
	if item.key == keys.kitty and type(item.value) == "table" and tostring(item.value.lastBackup or "") ~= "" then
		backupPath = tostring(item.value.lastBackup)
	end
end
check("hay un backup para deshacer", backupPath ~= "", backupPath)

-- Sin backup no hay nada que deshacer.
local originalBackup = files[backupPath]
files[backupPath] = nil
kittyOps.data.lastBackup = ""
reset_replies()
request({ action = "kitty-undo", nonce = "kt7" })
kt = lastKitty()
check("sin backup se avisa", kt ~= nil and kt.error == "kitty.error.noBackup", kt and kt.error)
files[backupPath] = originalBackup

-- Con backup se restaura el contenido anterior.
kittyOps.data.lastBackup = backupPath
local antesUndo = #writes
sembrarEscritura()
request({ action = "kitty-undo", nonce = "kt8" })
check("deshacer escribe el archivo", #writes > antesUndo, #writes - antesUndo)
check("deshacer recarga la config", #cmdsWith("kitten", "@", "load-config") >= 1)
kt = lastKitty()
check("deshacer se confirma", kt ~= nil and kt.result == "kitty.result.undone", kt and kt.result)

-- ── 5. abrir kitty ──────────────────────────────────────────────────────────

reset_replies()
request({ action = "kitty-open", nonce = "kt9" })
check("se lanza kitty", #cmdsWith("kitty") == 1, #cmdsWith("kitty"))
check("kitty se lanza sin flags", (function()
	local cmd = cmdsWith("kitty")[1]
	return cmd ~= nil and #cmd.argv == 1
end)())
kt = lastKitty()
check("abrir kitty se confirma", kt ~= nil and kt.result == "kitty.result.opened", kt and kt.result)

-- ── 6. la allowlist de binarios ─────────────────────────────────────────────

-- Ningun comando de kitty pasa por un shell ni trae sudo/pacman.
for _, cmd in ipairs(commands) do
	local bin = tostring(cmd.argv[1])
	check("el binario esta en la allowlist: " .. bin,
		bin == "fc-list" or bin == "fc-match" or bin == "kitten" or bin == "kitty" or bin == "b3l0w")
	check("ningun comando pasa por un shell", bin ~= "sh" and bin ~= "bash")
	for _, arg in ipairs(cmd.argv) do
		local text = tostring(arg)
		check("ningun argumento trae sudo", text ~= "sudo")
		check("ningun argumento trae pacman", text ~= "pacman")
		check("ningun argumento trae docker", text ~= "docker")
		check("ningun argumento trae un shell", text ~= "sh" and text ~= "bash")
	end
end

-- `fc-match` solo acepta la familia como argumento variable.
check("fc-match no acepta flags arbitrarios", kittyOps.allowedArgv({ "fc-match", "-f", "%{family}\\n", "Noto Sans Mono" }) == true)
check("fc-match rechaza un flag raro", kittyOps.allowedArgv({ "fc-match", "--bogus", "x" }) == false)
check("fc-match rechaza una familia con salto", kittyOps.allowedArgv({ "fc-match", "-f", "%{family}\\n", "a\nb" }) == false)
check("fc-match rechaza una familia vacia", kittyOps.allowedArgv({ "fc-match", "-f", "%{family}\\n", "" }) == false)
check("fc-match rechaza una familia que parece un flag", kittyOps.allowedArgv({ "fc-match", "-f", "%{family}\\n", "-x" }) == false)
check("fc-list solo acepta el filtro de espaciado", kittyOps.allowedArgv({ "fc-list", ":", "family" }) == true)
check("fc-list acepta el filtro de espaciado", kittyOps.allowedArgv({ "fc-list", ":spacing=100", "family" }) == true)
check("fc-list rechaza otro filtro", kittyOps.allowedArgv({ "fc-list", "--bogus", "family" }) == false)
check("kitten solo acepta load-config", kittyOps.allowedArgv({ "kitten", "@", "load-config" }) == true)
check("kitten rechaza otro comando", kittyOps.allowedArgv({ "kitten", "@", "set-font-size" }) == false)
check("kitty solo se lanza a secas", kittyOps.allowedArgv({ "kitty" }) == true)
check("kitty rechaza flags", kittyOps.allowedArgv({ "kitty", "--hold" }) == false)
check("un binario desconocido se rechaza", kittyOps.allowedArgv({ "rm", "-rf", "/" }) == false)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
