--!nocheck
-- Spec del modelo puro de Neovim (P9d).
--
-- Cubre: el parseo de `lazyvim.json` (con las claves reales del usuario),
-- la ida y vuelta byte a byte, el toggle de un extra preservando el resto
-- del documento, el parseo de `options.lua` (doce editables y el resto
-- intacto), la edicion linea a linea, el schema de las doce claves y los
-- ids de extra (incluido el `init.lua`, que sigue la regla de LazyVim).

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

-- El `lazyvim.json` REAL del usuario (medido): 11 extras, `install_version`
-- 8, `version` 8 y `news.NEWS.md` en "11866". Sin salto de linea final.
local LAZY = [==[
{
  "extras": [
    "lazyvim.plugins.extras.lang.go",
    "lazyvim.plugins.extras.lang.typescript",
    "lazyvim.plugins.extras.lang.python",
    "lazyvim.plugins.extras.lang.json",
    "lazyvim.plugins.extras.lang.yaml",
    "lazyvim.plugins.extras.lang.toml",
    "lazyvim.plugins.extras.lang.docker",
    "lazyvim.plugins.extras.lang.markdown",
    "lazyvim.plugins.extras.dap.core",
    "lazyvim.plugins.extras.test.core",
    "lazyvim.plugins.extras.util.octo"
  ],
  "install_version": 8,
  "news": {
    "NEWS.md": "11866"
  },
  "version": 8
}]==]

-- El `options.lua` REAL del usuario (medido, 35 lineas): el alias `opt.` y
-- una asignacion por linea.
local OPTS = [==[
local opt = vim.opt

-- Numeros: absoluto en la linea actual, relativo en el resto.
opt.clipboard = "unnamedplus"
opt.number = true
opt.relativenumber = true
opt.scrolloff = 8
opt.sidescrolloff = 8
opt.ignorecase = true
opt.smartcase = true
opt.undofile = true
opt.swapfile = false
opt.cursorline = true
opt.signcolumn = "yes"
opt.splitright = true
opt.splitbelow = true
opt.updatetime = 250
opt.timeoutlen = 300
]==]

-- ── 1. lazyvim.json ─────────────────────────────────────────────────────────

local parsed = neovimModel.parseLazyvim(LAZY)
check("el archivo real parsea", parsed.ok == true, parsed.err)
check("los once extras estan", #parsed.extras == 11, #parsed.extras)
check("el primer extra es lang.go", parsed.extras[1] == "lazyvim.plugins.extras.lang.go", parsed.extras[1])
check("el ultimo extra es util.octo", parsed.extras[11] == "lazyvim.plugins.extras.util.octo", parsed.extras[11])

-- La ida y vuelta tiene que ser byte a byte: se preservan el orden de las
-- claves, el indent de dos espacios y la ausencia de salto final.
local roundtrip = neovimModel.serializeLazyvim(parsed.doc)
check("la ida y vuelta es identica", roundtrip == LAZY)
check("el indent es de dos espacios", string.find(roundtrip, '\n  "extras": [', 1, true) ~= nil)
check("no hay salto de linea final", string.sub(roundtrip, -1) ~= "\n")

check("install_version se lee", neovimModel.docNumber(parsed.doc, "install_version") == 8)
check("version se lee", neovimModel.docNumber(parsed.doc, "version") == 8)
check("news se conserva", neovimModel.docField(parsed.doc, "news") ~= nil)

-- Un JSON roto se rechaza con un error (no se inventa nada).
local roto = neovimModel.parseLazyvim("{ \"extras\": [ ")
check("un json roto se rechaza", roto.ok == false)
check("el json roto dice el error", type(roto.err) == "string" and #roto.err > 0)
check("un archivo vacio se rechaza", neovimModel.parseLazyvim("").ok == false)

-- ── 2. activar y desactivar un extra ────────────────────────────────────────

local doc, changed = neovimModel.setExtraEnabled(parsed.doc, "lazyvim.plugins.extras.lang.rust", true)
check("activar un extra cambia el documento", changed == true)
local extras = neovimModel.docExtras(doc)
check("el extra nuevo queda al final", extras[#extras] == "lazyvim.plugins.extras.lang.rust", extras[#extras])
check("los once extras siguen", #extras == 12, #extras)
check("install_version se preserva", neovimModel.docNumber(doc, "install_version") == 8)
check("version se preserva", neovimModel.docNumber(doc, "version") == 8)
check("news se preserva", neovimModel.docField(doc, "news") ~= nil)

local doc2, changed2 = neovimModel.setExtraEnabled(doc, "lazyvim.plugins.extras.lang.rust", false)
check("desactivar un extra cambia el documento", changed2 == true)
check("vuelven a ser once", #neovimModel.docExtras(doc2) == 11)
check("el orden de los que quedan es el original", neovimModel.docExtras(doc2)[1] == "lazyvim.plugins.extras.lang.go")

-- Desactivar uno que no esta NO cambia nada.
local doc3, changed3 = neovimModel.setExtraEnabled(parsed.doc, "lazyvim.plugins.extras.lang.rust", false)
check("desactivar un extra ausente no cambia nada", changed3 == false)
check("el documento intacto es identico", neovimModel.serializeLazyvim(doc3) == LAZY)

-- Activar uno que ya esta NO cambia nada.
local doc4, changed4 = neovimModel.setExtraEnabled(parsed.doc, "lazyvim.plugins.extras.lang.go", true)
check("activar un extra activo no cambia nada", changed4 == false)

-- El interruptor: toggle.
local doc5, changed5 = neovimModel.toggleExtra(parsed.doc, "lazyvim.plugins.extras.lang.go")
check("toggle desactiva el que estaba activo", changed5 == true)
check("toggle saca el id", neovimModel.docExtras(doc5)[1] == "lazyvim.plugins.extras.lang.typescript")

-- ── 3. los ids de extra ─────────────────────────────────────────────────────

check("el prefijo es el de LazyVim", neovimModel.EXTRA_PREFIX == "lazyvim.plugins.extras.")
check("el id corto es el relative sin prefijo", neovimModel.shortId("lazyvim.plugins.extras.lang.go") == "lang.go")
check("el grupo es el primer segmento", neovimModel.groupOf("lazyvim.plugins.extras.lang.go") == "lang")
check("el grupo de editor", neovimModel.groupOf("lazyvim.plugins.extras.editor.cursorline") == "editor")
check("un id sin prefijo no tiene grupo", neovimModel.groupOf("lang.go") == "")

-- La regla de LazyVim (`util/extras.lua:68`): el `init.lua` de un
-- directorio es el id del DIRECTORIO.
check("el init.lua es el id del directorio",
	neovimModel.extraIdFromPath("/root", "/root/lang/typescript/init.lua") == "lazyvim.plugins.extras.lang.typescript")
check("un archivo normal es su id",
	neovimModel.extraIdFromPath("/root", "/root/lang/typescript/tsc.lua") == "lazyvim.plugins.extras.lang.typescript.tsc")
check("un archivo fuera del root no da id",
	neovimModel.extraIdFromPath("/root", "/otro/lang.lua") == nil)
check("un archivo sin .lua no da id",
	neovimModel.extraIdFromPath("/root", "/root/lang/README.md") == nil)

-- La lista de disponibles: ordenada y sin repetidos.
local disponibles = neovimModel.listExtras("/root", {
	"/root/lang/typescript/tsc.lua",
	"/root/ai/copilot.lua",
	"/root/lang/typescript/init.lua",
	"/root/ai/copilot.lua",
})
check("la lista de extras sale ordenada", disponibles[1] == "lazyvim.plugins.extras.ai.copilot", disponibles[1])
check("la lista de extras no repite", #disponibles == 3, #disponibles)
check("la lista de extras trae el init", disponibles[2] == "lazyvim.plugins.extras.lang.typescript", disponibles[2])

-- Un id solo es valido si esta en la lista de disponibles.
check("un id disponible es valido", neovimModel.validExtraId("lazyvim.plugins.extras.ai.copilot", disponibles) == true)
check("un id inventado no es valido", neovimModel.validExtraId("lazyvim.plugins.extras.ai.inventado", disponibles) == false)
check("un id sin prefijo no es valido", neovimModel.validExtraId("lang.go", disponibles) == false)
check("un id vacio no es valido", neovimModel.validExtraId("", disponibles) == false)

-- ── 4. options.lua ──────────────────────────────────────────────────────────

local opts = neovimModel.parseOptions(OPTS)
check("el options.lua real parsea", type(opts.values) == "table")
check("hay doce claves editables", #neovimModel.KEYS == 12, #neovimModel.KEYS)
local count = 0
for _ in pairs(opts.values) do count += 1 end
check("las doce estan escritas en el archivo", count == 12, count)
check("las que no se edican quedan aparte", #opts.unknownLines == 3, #opts.unknownLines)

check("number es true", neovimModel.valueOf(opts.values, "number") == true)
check("relativenumber es true", neovimModel.valueOf(opts.values, "relativenumber") == true)
check("scrolloff es 8", neovimModel.valueOf(opts.values, "scrolloff") == 8)
check("sidescrolloff es 8", neovimModel.valueOf(opts.values, "sidescrolloff") == 8)
check("signcolumn es yes", neovimModel.valueOf(opts.values, "signcolumn") == "yes")
check("updatetime es 250", neovimModel.valueOf(opts.values, "updatetime") == 250)
check("undofile es true", neovimModel.valueOf(opts.values, "undofile") == true)
check("una clave que no esta no tiene valor", neovimModel.valueOf(opts.values, "timeoutlen") == nil)

-- ── 5. editar linea a linea ─────────────────────────────────────────────────

local editado = neovimModel.editOption(OPTS, "scrolloff", 12)
check("el valor cambia", string.find(editado, "opt.scrolloff = 12", 1, true) ~= nil)
check("el resto del archivo queda", string.find(editado, "opt.number = true", 1, true) ~= nil)
check("el comentario se preserva", string.find(editado, "-- Numeros: absoluto", 1, true) ~= nil)
check("las claves que no se editan quedan", string.find(editado, "opt.swapfile = false", 1, true) ~= nil)
local function countLines(s)
	local n = 0
	for _ in string.gmatch(s, "\n") do n += 1 end
	return n
end
check("el archivo no crece de largo", countLines(editado) == countLines(OPTS), countLines(editado))

-- El booleano se escribe como booleano, no como string.
local editadoBool = neovimModel.editOption(OPTS, "number", false)
check("un booleano se escribe sin comillas", string.find(editadoBool, "opt.number = false", 1, true) ~= nil)
check("el string se escribe entre comillas", string.find(neovimModel.editOption(OPTS, "signcolumn", "no"), 'opt.signcolumn = "no"', 1, true) ~= nil)

-- Una clave que NO esta en el archivo se agrega al final, con el prefijo
-- que usa el archivo (el alias `opt.`). Se parte de un archivo al que le
-- falta `cursorline`.
local parcial = "local opt = vim.opt\n\nopt.number = true\n"
local agrega = neovimModel.editOption(parcial, "cursorline", true)
check("la clave nueva se agrega", string.find(agrega, "opt.cursorline = true", 1, true) ~= nil)
check("la clave nueva queda al final", string.find(agrega, "opt.cursorline = true\n", 1, true) ~= nil)
check("la clave nueva no rompe lo de atras", string.find(agrega, "opt.number = true", 1, true) ~= nil)
-- Una clave que NO es editable (las doce son la allowlist) no se escribe.
check("una clave no editable no se agrega",
	neovimModel.editOption(parcial, "timeoutlen", 500) == parcial)

-- Un archivo SIN el alias usa `vim.opt.`.
local sinAlias = "vim.opt.number = true\n"
local agrega2 = neovimModel.editOption(sinAlias, "cursorline", true)
check("sin alias se usa vim.opt.", string.find(agrega2, "vim.opt.cursorline = true", 1, true) ~= nil)

-- Un valor invalido NO se escribe: el texto vuelve intacto.
check("un bool invalido no se escribe", neovimModel.editOption(OPTS, "number", "tal vez") == OPTS)
check("un int fuera de rango no se escribe", neovimModel.editOption(OPTS, "scrolloff", 99) == OPTS)
check("un enum invalido no se escribe", neovimModel.editOption(OPTS, "signcolumn", "quiza") == OPTS)
check("una clave no editable no se escribe", neovimModel.editOption(OPTS, "swapfile", true) == OPTS)

-- ── 6. el schema de las doce claves ─────────────────────────────────────────

check("el schema tiene doce claves", (function()
	local n = 0
	for _ in pairs(neovimModel.SCHEMA) do n += 1 end
	return n
end)() == 12)
check("number es bool", neovimModel.SCHEMA.number.kind == "bool")
check("signcolumn es enum", neovimModel.SCHEMA.signcolumn.kind == "enum")
check("signcolumn tiene tres opciones", #neovimModel.SCHEMA.signcolumn.choices == 3)
check("scrolloff es int", neovimModel.SCHEMA.scrolloff.kind == "int")
check("scrolloff va de 0 a 20", neovimModel.SCHEMA.scrolloff.min == 0 and neovimModel.SCHEMA.scrolloff.max == 20)
check("updatetime va de 50 a 1000", neovimModel.SCHEMA.updatetime.min == 50 and neovimModel.SCHEMA.updatetime.max == 1000)

local okv, errk, norm = neovimModel.validateOption("number", true)
check("un bool valido pasa", okv == true and norm == true)
okv, errk, norm = neovimModel.validateOption("number", "false")
check("un bool en texto pasa", okv == true and norm == false)
okv, errk, norm = neovimModel.validateOption("number", 1)
check("un numero no es bool", okv == false and errk == "bool", errk)
okv, errk, norm = neovimModel.validateOption("signcolumn", "auto")
check("un enum valido pasa", okv == true and norm == "auto")
okv, errk, norm = neovimModel.validateOption("signcolumn", "quiza")
check("un enum invalido se rechaza", okv == false and errk == "choice", errk)
okv, errk, norm = neovimModel.validateOption("scrolloff", 12)
check("un int valido pasa", okv == true and norm == 12)
okv, errk, norm = neovimModel.validateOption("scrolloff", 21)
check("un int fuera de rango se rechaza", okv == false and errk == "range", errk)
okv, errk, norm = neovimModel.validateOption("scrolloff", 4.5)
check("un int decimal se rechaza", okv == false and errk == "int", errk)
okv, errk, norm = neovimModel.validateOption("swapfile", true)
check("una clave no editable se rechaza", okv == false and errk == "key", errk)
okv, errk, norm = neovimModel.validateOption("number", "a\nb")
check("un valor con salto de linea se rechaza", okv == false and errk == "value", errk)

check("isEditable acepta las doce", neovimModel.isEditable("updatetime") == true)
check("isEditable rechaza las demas", neovimModel.isEditable("swapfile") == false)
check("isEditable rechaza lo vacio", neovimModel.isEditable("") == false)

-- ── 7. el lock y la version ──────────────────────────────────────────────────

local lock = neovimModel.parseLock('{"LazyVim": {"commit": "855de2264b7522ee0946c75127acc2ddca674e1b"}, "plenary.nvim": {"commit": "abc"}}')
check("el lock cuenta los plugins", lock.total == 2, lock.total)
check("el lock saca el commit de LazyVim", lock.lazyvimSha == "855de2264b7522ee0946c75127acc2ddca674e1b")
check("el sha corto son ocho", neovimModel.shortSha(lock.lazyvimSha) == "855de226")
check("un sha corto queda igual", neovimModel.shortSha("abc") == "abc")
check("un lock roto no rompe", neovimModel.parseLock("nada").total == 0)

check("la version sale de la primera linea", neovimModel.parseNvimVersion("NVIM v0.13.0\nBuild type: x\n") == "v0.13.0")
check("una salida sin version no inventa", neovimModel.parseNvimVersion("Build type: x\n") == "")

print("TOTAL: " .. ok .. " ok, " .. fallas .. " fallas")
if fallas > 0 then error("fallas en neovim_model_spec") end
