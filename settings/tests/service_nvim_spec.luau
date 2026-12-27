--!nocheck
-- Spec del service de Neovim (P9d): el contrato de acciones, la lectura de
-- `lazyvim.json`, `options.lua` y `lazy-lock.json`, el listado de los extras
-- REALES del directorio de LazyVim, la activacion de un extra, la escritura
-- de una opcion con `luac -p` antes de renombrar, y los botones de abrir.
--
-- El stub de host registra cada `runAsync` en `commands` y devuelve la
-- respuesta sembrada con `reply_run`. Los archivos se siembran en `files`:
-- los archivos REALES de nvim NUNCA se escriben en las pruebas.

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

local function lastNvim()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.nvim then out = item.value end
	end
	return out
end

local function wrotePath(path)
	for _, item in ipairs(writes) do
		if item.path == path then return true end
	end
	return false
end

local function wroteWith(fragment)
	for _, item in ipairs(writes) do
		if string.find(item.path, fragment, 1, true) ~= nil then return true end
	end
	return false
end

-- ── 1. el contrato de acciones ──────────────────────────────────────────────

for _, name in ipairs({ "nvim-load", "nvim-toggle-extra", "nvim-set-option", "nvim-open", "nvim-open-dir", "nvim-open-file" }) do
	local found = false
	for _, action in ipairs(keys.actions) do
		if action == name then found = true end
	end
	check("keys.actions declara " .. name, found)
	check("el service implementa " .. name, ACTIONS[name] ~= nil)
end

check("nvim es una pagina local", TARGETS.nvim ~= nil and TARGETS.nvim.kind == "page" and TARGETS.nvim.page == "nvim")
check("nvim tiene su propia clave de estado", keys.nvim == "b3l0w_settings_nvim", keys.nvim)

-- ── 2. la lectura completa ──────────────────────────────────────────────────

-- El HOME del host simulado: el service resuelve los paths con el.
env.HOME = "/home/usuario"

local DIR = "/home/usuario/.config/nvim/"
local LAZY_PATH = DIR .. "lazyvim.json"
local OPTS_PATH = DIR .. "lua/config/options.lua"
local LOCK_PATH = DIR .. "lazy-lock.json"
local EXTRAS_DIR = "/home/usuario/.local/share/nvim/lazy/LazyVim/lua/lazyvim/plugins/extras"

-- Los archivos REALES del usuario (medidos).
local LAZY_TEXT = '{\n  "extras": [\n    "lazyvim.plugins.extras.lang.go"\n  ],\n  "install_version": 8,\n  "news": {\n    "NEWS.md": "11866"\n  },\n  "version": 8\n}'
local OPTS_TEXT = "local opt = vim.opt\n\nopt.number = true\nopt.scrolloff = 8\nopt.signcolumn = \"yes\"\n"
local LOCK_TEXT = '{"LazyVim": {"commit": "855de2264b7522ee0946c75127acc2ddca674e1b"}, "plenary.nvim": {"commit": "abc"}}'

files[LAZY_PATH] = LAZY_TEXT
files[OPTS_PATH] = OPTS_TEXT
files[LOCK_PATH] = LOCK_TEXT

reset_replies()
-- Las respuestas se consumen en FIFO: primero el `find` de los extras y
-- despues el `nvim --version`.
reply_run({ exitCode = 0, stdout = EXTRAS_DIR .. "/lang/go.lua\n" .. EXTRAS_DIR .. "/ai/copilot.lua\n" })
reply_run({ exitCode = 0, stdout = "NVIM v0.13.0\nBuild type: x\n" })

request({ action = "nvim-load", nonce = "nv1" })

local nv = lastNvim()
check("el service publica el estado de nvim", nv ~= nil)
check("los extras se piden con find", #cmdsWith("find", EXTRAS_DIR, "-name", "*.lua") == 1,
	#cmdsWith("find", EXTRAS_DIR, "-name", "*.lua"))
check("la version se pide con nvim --version", #cmdsWith("nvim", "--version") == 1,
	#cmdsWith("nvim", "--version"))
check("el timeout de los procesos es de 10 s", (function()
	local cmd = cmdsWith("find", EXTRAS_DIR, "-name", "*.lua")[1]
	return cmd ~= nil and cmd.timeout == 10000
end)())
-- El service publica "loading" primero y "ready" al final: el stub
-- resuelve los callbacks en el acto, asi que se mira la SECUENCIA.
local estados = {}
for _, item in ipairs(sent) do
	if item.key == keys.nvim and type(item.value) == "table" then
		table.insert(estados, item.value.status)
	end
end
check("la pagina avisa que esta cargando", estados[1] == "loading", estados[1])
check("la pagina avisa que esta lista", estados[#estados] == "ready", estados[#estados])

nv = lastNvim()
check("el estado queda listo", nv ~= nil and nv.status == "ready", nv and nv.status)
check("el estado trae la version", nv ~= nil and nv.nvimVersion == "v0.13.0", nv and nv.nvimVersion)
check("el estado trae el commit corto de LazyVim", nv ~= nil and nv.lazyvimSha == "855de226", nv and nv.lazyvimSha)
check("el estado cuenta los plugins del lock", nv ~= nil and nv.plugins == 2, nv and nv.plugins)
check("el estado trae los extras activos", nv ~= nil and #nv.active == 1, nv and #nv.active)
check("el estado trae los extras disponibles", nv ~= nil and #nv.available == 2, nv and #nv.available)
check("el extra disponible trae el prefijo de LazyVim",
	nv ~= nil and nv.available[1] == "lazyvim.plugins.extras.ai.copilot", nv and nv.available[1])
check("el estado trae las opciones", nv ~= nil and type(nv.options) == "table")
check("el estado trae el valor de scrolloff", nv ~= nil and nv.options.scrolloff.value == 8, nv and nv.options.scrolloff.value)
check("el estado trae el valor de signcolumn", nv ~= nil and nv.options.signcolumn.value == "yes", nv and nv.options.signcolumn.value)
check("la lectura no publica error", nv ~= nil and nv.error == nil, nv and nv.error)

-- ── 3. escribir una opcion ──────────────────────────────────────────────────

local function sembrarEscritura()
	reset_replies()
	-- La escritura: el `luac -p` del temporal, la relectura (`find`) y la
	-- version (`nvim --version`).
	reply_run({ exitCode = 0, stdout = "" })
	reply_run({ exitCode = 0, stdout = EXTRAS_DIR .. "/lang/go.lua\n" })
	reply_run({ exitCode = 0, stdout = "NVIM v0.13.0\n" })
end

sembrarEscritura()
request({ action = "nvim-set-option", nonce = "nv2", key = "scrolloff", value = 12 })

check("la opcion deja un backup", wroteWith("/home/usuario/.config/nvim/options.lua.bak-"))
check("la opcion se escribe a un temporal", wrotePath(OPTS_PATH .. ".tmp"))
check("la opcion NO se escribe directo al archivo", not wrotePath(OPTS_PATH))
check("el temporal se renombra al archivo", files[OPTS_PATH] ~= nil and string.find(files[OPTS_PATH], "opt.scrolloff = 12", 1, true) ~= nil)
check("el temporal ya no existe", files[OPTS_PATH .. ".tmp"] == nil)
check("el resto del archivo queda", files[OPTS_PATH] ~= nil and string.find(files[OPTS_PATH], "opt.number = true", 1, true) ~= nil)
check("la sintaxis se valida con luac -p", #cmdsWith("luac", "-p", OPTS_PATH .. ".tmp") == 1,
	#cmdsWith("luac", "-p", OPTS_PATH .. ".tmp"))
check("el estado publica la opcion guardada", (function()
	local state = lastNvim()
	return state ~= nil and state.saved == "scrolloff"
end)())

-- Si `luac` falla, el archivo NO se toca y el temporal se borra.
files[OPTS_PATH] = OPTS_TEXT
reset_replies()
reply_run({ exitCode = 1, stdout = "luac: syntax error\n" })
request({ action = "nvim-set-option", nonce = "nv3", key = "scrolloff", value = 20 })
check("si luac falla el archivo queda como estaba", files[OPTS_PATH] == OPTS_TEXT)
check("si luac falla el temporal se borra", files[OPTS_PATH .. ".tmp"] == nil)
check("si luac falla el estado avisa del error", (function()
	local state = lastNvim()
	return state ~= nil and state.error ~= nil
end)())

-- Un valor invalido no se escribe.
files[OPTS_PATH] = OPTS_TEXT
reset_replies()
request({ action = "nvim-set-option", nonce = "nv4", key = "scrolloff", value = 999 })
check("un valor fuera de rango no se escribe", files[OPTS_PATH] == OPTS_TEXT)

-- Una clave que no es editable no se escribe.
reset_replies()
request({ action = "nvim-set-option", nonce = "nv5", key = "swapfile", value = true })
check("una clave no editable no se escribe", files[OPTS_PATH] == OPTS_TEXT)

-- ── 4. activar y desactivar un extra ────────────────────────────────────────

-- Un id que no existe en el directorio real NO se escribe.
files[LAZY_PATH] = LAZY_TEXT
reset_replies()
request({ action = "nvim-toggle-extra", nonce = "nv6", id = "lazyvim.plugins.extras.lang.inventado", enabled = true })
check("un extra inventado no se escribe", files[LAZY_PATH] == LAZY_TEXT)
check("un extra inventado avisa el error", (function()
	local state = lastNvim()
	return state ~= nil and state.error ~= nil
end)())

-- Un extra real se escribe: el `lazyvim.json` conserva el resto. Primero
-- se lee la lista REAL de extras (la que valida el toggle).
files[LAZY_PATH] = LAZY_TEXT
reset_replies()
reply_run({ exitCode = 0, stdout = EXTRAS_DIR .. "/lang/go.lua\n" .. EXTRAS_DIR .. "/lang/rust.lua\n" })
reply_run({ exitCode = 0, stdout = "NVIM v0.13.0\n" })
request({ action = "nvim-load", nonce = "nv7a" })
local disponibles = lastNvim()
check("la lista de disponibles trae el extra real",
	disponibles ~= nil and disponibles.available[2] == "lazyvim.plugins.extras.lang.rust",
	disponibles and disponibles.available[2])
reset_replies()
request({ action = "nvim-toggle-extra", nonce = "nv7", id = "lazyvim.plugins.extras.lang.rust", enabled = true })
check("el extra se escribe", files[LAZY_PATH] ~= nil and string.find(files[LAZY_PATH], "lazyvim.plugins.extras.lang.rust", 1, true) ~= nil)
check("el extra se escribe al final del array",
	files[LAZY_PATH] ~= nil and string.find(files[LAZY_PATH], "lazyvim.plugins.extras.lang.rust\"\n", 1, true) ~= nil)
check("install_version se preserva", files[LAZY_PATH] ~= nil and string.find(files[LAZY_PATH], '"install_version": 8', 1, true) ~= nil)
check("news se preserva", files[LAZY_PATH] ~= nil and string.find(files[LAZY_PATH], '"NEWS.md": "11866"', 1, true) ~= nil)
check("version se preserva", files[LAZY_PATH] ~= nil and string.find(files[LAZY_PATH], '"version": 8', 1, true) ~= nil)
check("el extra deja un backup", wroteWith("/home/usuario/.config/nvim/lazyvim.json.bak-"))
check("el extra se escribe a un temporal", wrotePath(LAZY_PATH .. ".tmp"))
check("el temporal del extra se renombra", files[LAZY_PATH .. ".tmp"] == nil)

-- Desactivar un extra que esta activo lo saca.
files[LAZY_PATH] = LAZY_TEXT
reset_replies()
reply_run({ exitCode = 0, stdout = EXTRAS_DIR .. "/lang/go.lua\n" })
reply_run({ exitCode = 0, stdout = "NVIM v0.13.0\n" })
request({ action = "nvim-toggle-extra", nonce = "nv8", id = "lazyvim.plugins.extras.lang.go", enabled = false })
check("desactivar un extra activo lo saca",
	files[LAZY_PATH] == nil or string.find(files[LAZY_PATH], "lazyvim.plugins.extras.lang.go", 1, true) == nil)

-- ── 5. abrir nvim, la carpeta y un archivo ──────────────────────────────────

reset_replies()
request({ action = "nvim-open", nonce = "nv9" })
check("abrir nvim usa kitty -e nvim", #cmdsWith("kitty", "-e", "nvim") == 1, #cmdsWith("kitty", "-e", "nvim"))

reset_replies()
request({ action = "nvim-open-dir", nonce = "nv10" })
check("abrir la carpeta usa kitty -e yazi <dir>", #cmdsWith("kitty", "-e", "yazi", DIR) == 1,
	#cmdsWith("kitty", "-e", "yazi", DIR))

reset_replies()
request({ action = "nvim-open-file", nonce = "nv11", file = "options.lua" })
check("abrir un archivo usa kitty -e nvim <archivo>", #cmdsWith("kitty", "-e", "nvim", OPTS_PATH) == 1,
	#cmdsWith("kitty", "-e", "nvim", OPTS_PATH))

-- Un archivo fuera de la allowlist NO se abre.
reset_replies()
local antesDeFuera = #commands
request({ action = "nvim-open-file", nonce = "nv12", file = "init.lua" })
check("un archivo fuera de la allowlist no se abre", #commands == antesDeFuera, #commands - antesDeFuera)

-- ── 6. ningun proceso pasa por un shell ─────────────────────────────────────

for _, cmd in ipairs(commands) do
	check("el argv no usa shell", cmd.argv[1] ~= "sh" and cmd.argv[1] ~= "bash", cmd.argv[1])
	check("el argv va como tabla", type(cmd.argv) == "table")
end

print("TOTAL: " .. ok .. " ok, " .. fallas .. " fallas")
if fallas > 0 then error("fallas en service_nvim_spec") end
