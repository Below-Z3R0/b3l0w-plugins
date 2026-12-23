--!nocheck
-- Spec del modelo puro de Kitty (P9b).
--
-- Usa el `kitty.conf` REAL recortado como fixture: los duplicados
-- (`cursor` y `cursor_text_color`), el `include`, los `map`, los separadores
-- ASCII y los comentarios finales de los colores.
--
-- Cubre: parseo (valores + ocurrencias), edicion linea a linea (reemplaza
-- las DOS apariciones, agrega claves ausentes al final y preserva el resto),
-- validaciones de rango y enum, y el parseo de `fc-list`/`fc-match`.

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

-- El `kitty.conf` real (188 lineas) recortado a las partes que importan.
local CONF = [[
# b3l0w kitty.conf
# ------------------------------------------------------
#  General
# ------------------------------------------------------

font_family      JetBrainsMono Nerd Font
bold_font        JetBrainsMono Nerd Font Bold
italic_font      JetBrainsMono Nerd Font Italic
bold_italic_font JetBrainsMono Nerd Font Bold Italic
font_size 11.0

# Ligatures
disable_ligatures never

cursor #f4b8e4
cursor_text_color #303446
selection_background #51576d
selection_foreground #c6d0f5

color0  #51576d   # Black
color1  #e78284   # Red

# Repetitions
cursor_shape beam
cursor_blink_interval 0

cursor #f4b8e4
cursor_text_color #303446

scrollbar_width 0.5
scrollbar_hover_width 1

scrollbar scrolled

window_padding_width 12

tab_bar_edge top
tab_bar_margin_width 0
tab_bar_style powerline

map ctrl+shift+t launch --type=tab --cwd=current
map ctrl+shift+w close_tab

repaint_delay 5

open_url_with zen

hide_window_decorations titlebar-only

confirm_os_window_close 0
include themes/noctalia.conf
allow_remote_control yes

background_opacity 0.1
dynamic_background_opacity yes
]]

-- ── 1. el schema ────────────────────────────────────────────────────────────

check("el modelo expone 18 claves", #kittyModel.KEYS == 18, #kittyModel.KEYS)

local unicos = {}
for _, key in ipairs(kittyModel.KEYS) do
	check("clave duplicada en el schema: " .. key, unicos[key] == nil)
	unicos[key] = true
	check("la clave esta en el schema: " .. key, kittyModel.schemaFor(key) ~= nil)
end

check("font_family es texto", kittyModel.schemaFor("font_family").kind == "text")
check("font_size es float", kittyModel.schemaFor("font_size").kind == "float")
check("font_size va de 6 a 24", kittyModel.schemaFor("font_size").min == 6.0 and kittyModel.schemaFor("font_size").max == 24.0)
check("cursor_shape es enum", kittyModel.schemaFor("cursor_shape").kind == "enum")
check("scrollback_lines va de 0 a 200000", kittyModel.schemaFor("scrollback_lines").max == 200000)
check("confirm_os_window_close va de -1 a 1", kittyModel.schemaFor("confirm_os_window_close").min == -1)
check("background_opacity va de 0 a 1", kittyModel.schemaFor("background_opacity").max == 1.0)
check("window_padding_width va de 0 a 24", kittyModel.schemaFor("window_padding_width").max == 24)
check("scrollbar tiene 6 valores", #kittyModel.schemaFor("scrollbar").choices == 6)
check("url_style tiene 6 valores", #kittyModel.schemaFor("url_style").choices == 6)
check("hide_window_decorations tiene 4 valores", #kittyModel.schemaFor("hide_window_decorations").choices == 4)
check("tab_bar_style NO ofrece custom", kittyModel.schemaFor("tab_bar_style").choices[5] == nil)
check("dynamic_background_opacity es bool", kittyModel.schemaFor("dynamic_background_opacity").kind == "bool")

-- Una clave que no es de la pagina no es editable.
check("map no es editable", kittyModel.isEditable("map") == false)
check("color0 no es editable", kittyModel.isEditable("color0") == false)
check("include no es editable", kittyModel.isEditable("include") == false)
check("allow_remote_control no es editable", kittyModel.isEditable("allow_remote_control") == false)
check("font_family es editable", kittyModel.isEditable("font_family") == true)

-- ── 2. el parseo ────────────────────────────────────────────────────────────

local conf = kittyModel.parseConf(CONF)

check("parsea la fuente", conf.values.font_family == "JetBrainsMono Nerd Font", conf.values.font_family)
check("parsea el tamano", conf.values.font_size == "11.0", conf.values.font_size)
check("parsea el cursor", conf.values.cursor == "#f4b8e4", conf.values.cursor)
check("parsea el color con comentario final", conf.values.color0 == "#51576d", conf.values.color0)
check("parsea el scrollbar", conf.values.scrollbar == "scrolled", conf.values.scrollbar)
check("parsea el tab_bar_style", conf.values.tab_bar_style == "powerline", conf.values.tab_bar_style)
check("parsea el include", conf.values.include == "themes/noctalia.conf", conf.values.include)
check("parsea la opacidad", conf.values.background_opacity == "0.1", conf.values.background_opacity)
check("parsea el open_url_with", conf.values.open_url_with == "zen", conf.values.open_url_with)
check("no inventa claves ausentes", conf.values.url_style == nil, conf.values.url_style)
check("no inventa scrollback_lines", conf.values.scrollback_lines == nil, conf.values.scrollback_lines)

check("el cursor aparece dos veces", conf.occurrences.cursor == 2, conf.occurrences.cursor)
check("cursor_text_color aparece dos veces", conf.occurrences.cursor_text_color == 2, conf.occurrences.cursor_text_color)
check("font_family aparece una vez", conf.occurrences.font_family == 1, conf.occurrences.font_family)
check("las claves de color no cuentan como duplicadas", conf.occurrences.color0 == 1, conf.occurrences.color0)

-- El valor efectivo: lo del archivo o el default oficial de kitty.
check("el valor efectivo es el del archivo", kittyModel.valueOf(conf.values, "font_family") == "JetBrainsMono Nerd Font")
check("el valor efectivo cae al default", kittyModel.valueOf(conf.values, "url_style") == "curly", kittyModel.valueOf(conf.values, "url_style"))
check("el valor efectivo de scrollback_lines es 2000", kittyModel.valueOf(conf.values, "scrollback_lines") == "2000")
check("el valor efectivo de tab_bar_edge es el del archivo", kittyModel.valueOf(conf.values, "tab_bar_edge") == "top")
check("confValue de una clave ausente es vacio", kittyModel.rawValue(conf.values, "url_style") == "")

-- `parseLine` con las reglas medidas de kitty.
local k1, v1 = kittyModel.parseLine("font_size 11.0")
check("parseLine saca la clave y el valor", k1 == "font_size" and v1 == "11.0", tostring(k1) .. "=" .. tostring(v1))
local k2 = kittyModel.parseLine("# comentario")
check("parseLine ignora los comentarios", k2 == nil, k2)
local k3 = kittyModel.parseLine("   ")
check("parseLine ignora las lineas vacias", k3 == nil, k3)
local k4, v4 = kittyModel.parseLine("map ctrl+shift+t launch --type=tab")
check("parseLine deja el valor entero de un map", k4 == "map" and v4 == "ctrl+shift+t launch --type=tab", tostring(v4))
local k5, v5 = kittyModel.parseLine("color0  #51576d   # Black")
check("parseLine saca el comentario final de un color", k5 == "color0" and v5 == "#51576d", tostring(v5))

-- ── 3. la edicion linea a linea ─────────────────────────────────────────────

-- Reemplazar una clave que aparece DOS veces: las dos se actualizan.
local nuevo = kittyModel.editConf(CONF, "cursor_shape", "underline")
check("la edicion cambia el archivo", nuevo ~= CONF)
local conf2 = kittyModel.parseConf(nuevo)
check("la clave se actualiza", conf2.values.cursor_shape == "underline", conf2.values.cursor_shape)
check("las dos apariciones se actualizan", conf2.occurrences.cursor == 2, conf2.occurrences.cursor)
check("las apariciones repetidas quedan iguales", conf2.values.cursor == "#f4b8e4", conf2.values.cursor)

-- El resto del archivo se preserva linea a linea.
local antes = kittyModel.parseConf(CONF)
local despues = kittyModel.parseConf(nuevo)
for _, key in ipairs({ "font_family", "font_size", "scrollbar", "tab_bar_style", "open_url_with", "background_opacity", "include", "allow_remote_control", "color0", "color1" }) do
	check("el valor de " .. key .. " no cambia", antes.values[key] == despues.values[key], tostring(despues.values[key]))
end
check("los map no cambian", antes.values.map == despues.values.map)
check("el numero de directivas no cambia", (function()
	local n = 0
	for _ in string.gmatch(nuevo, "\n") do n += 1 end
	return n == (function()
		local m = 0
		for _ in string.gmatch(CONF, "\n") do m += 1 end
		return m
	end)()
end)())

-- Una clave ausente se agrega AL FINAL, sin tocar el resto.
local agregar = kittyModel.editConf(CONF, "url_style", "dotted")
local conf3 = kittyModel.parseConf(agregar)
check("la clave ausente se agrega", conf3.values.url_style == "dotted", conf3.values.url_style)
check("la clave ausente aparece una vez", conf3.occurrences.url_style == 1, conf3.occurrences.url_style)
check("agregar no rompe las demas", conf3.values.font_family == "JetBrainsMono Nerd Font", conf3.values.font_family)
check("agregar no rompe el include", conf3.values.include == "themes/noctalia.conf", conf3.values.include)
check("agregar conserva el final con salto", string.sub(agregar, -1) == "\n", string.sub(agregar, -6))

-- El separador alineado del archivo se conserva.
check("el separador de columnas se conserva", string.find(agregar, "font_family      JetBrainsMono Nerd Font", 1, true) ~= nil)

-- Una clave que NO es editable no se escribe nunca.
local intacto = kittyModel.editConf(CONF, "color0", "#ffffff")
check("una clave no editable no se escribe", intacto == CONF)
local intacto2 = kittyModel.editConf(CONF, "map", "x")
check("un map no se escribe", intacto2 == CONF)
local intacto3 = kittyModel.editConf(CONF, "allow_remote_control", "no")
check("allow_remote_control no se escribe", intacto3 == CONF)

-- Un valor invalido no cambia el archivo.
check("un valor invalido no se escribe", kittyModel.editConf(CONF, "font_size", "abc") == CONF)
check("un enum invalido no se escribe", kittyModel.editConf(CONF, "cursor_shape", "zap") == CONF)

-- El archivo vacio se maneja sin romper.
check("un archivo vacio recibe la clave", kittyModel.editConf("", "font_size", "12") == "font_size 12\n", kittyModel.editConf("", "font_size", "12"))

-- ── 4. las validaciones ─────────────────────────────────────────────────────

local function valido(key, value)
	local good, err, normalized = kittyModel.validate(key, value)
	return good, err, normalized
end

check("un float valido pasa", (select(1, valido("font_size", "12.5"))))
check("un float se normaliza", (select(3, valido("font_size", " 12.5 ")) == "12.5"))
check("un float fuera de rango falla", (select(2, valido("font_size", "30"))) == "range")
check("un float bajo falla", (select(2, valido("font_size", "2"))) == "range")
check("un float no numerico falla", (select(2, valido("font_size", "abc"))) == "float")
check("un enum valido pasa", (select(1, valido("cursor_shape", "beam"))))
check("un enum invalido falla", (select(2, valido("cursor_shape", "zap"))) == "choice")
check("un entero valido pasa", (select(1, valido("window_padding_width", "12"))))
check("un entero con decimales falla", (select(2, valido("window_padding_width", "12.5"))) == "int")
check("un entero fuera de rango falla", (select(2, valido("window_padding_width", "40"))) == "range")
check("confirm_os_window_close acepta -1", (select(1, valido("confirm_os_window_close", "-1"))))
check("confirm_os_window_close rechaza -2", (select(2, valido("confirm_os_window_close", "-2"))) == "range")
check("confirm_os_window_close acepta 1", (select(1, valido("confirm_os_window_close", "1"))))
check("un booleano yes pasa", (select(1, valido("dynamic_background_opacity", "yes"))))
check("un booleano no pasa", (select(1, valido("dynamic_background_opacity", "no"))))
check("un booleano raro falla", (select(2, valido("dynamic_background_opacity", "maybe"))) == "choice")
check("una clave desconocida falla", (select(2, valido("no_existe", "x"))) == "key")
check("un valor vacio falla", (select(2, valido("font_family", ""))) == "empty")
check("un salto de linea falla", (select(2, valido("font_family", "a\nb"))) == "value")
check("un numero se acepta como texto", (select(1, valido("font_size", 12))))
check("un texto largo falla", (select(2, valido("font_family", string.rep("x", 200)))) == "length")

-- ── 5. las fuentes ──────────────────────────────────────────────────────────

-- Lineas reales de `fc-list : family` (medidas en la maquina).
local FC = [[
Noto Sans Gurmukhi
Noto Sans Arabic
Noto Serif Bengali
Noto Sans Bengali
Noto Sans Malayalam,Noto Sans Malayalam Light
Noto Serif Makasar
Noto Sans CJK TC,Noto Sans CJK TC Medium
MesloLGS Nerd Font
MesloLGS Nerd Font Mono
Adwaita Mono
]]

local fuentes = kittyModel.parseFonts(FC)
-- Doce familias unicas: las que vienen con coma se PARTEN en dos.
check("parsea las familias", #fuentes == 12, #fuentes)
check("parte las familias con coma", (function()
	local found = false
	for _, name in ipairs(fuentes) do
		if name == "Noto Sans CJK TC Medium" then found = true end
	end
	return found
end)())
check("no duplica las familias", (function()
	local seen = {}
	for _, name in ipairs(fuentes) do
		if seen[name] then return false end
		seen[name] = true
	end
	return true
end)())
check("la lista queda ordenada", fuentes[1] == "Adwaita Mono", fuentes[1])

-- `fc-match` sobre una fuente que NO esta instalada.
check("fc-match parsea la familia resuelta", kittyModel.parseFcMatch("Noto Sans Mono\n") == "Noto Sans Mono")
check("fc-match con salida vacia", kittyModel.parseFcMatch("") == "")
check("fc-match ignora la primera linea vacia", kittyModel.parseFcMatch("\n  Noto Sans Mono\n") == "Noto Sans Mono")

-- El aviso de fuente faltante.
check("una fuente instalada NO se marca", kittyModel.fontMissing("Noto Sans Mono", "Noto Sans Mono") == false)
check("una fuente ausente SE marca", kittyModel.fontMissing("JetBrainsMono Nerd Font", "Noto Sans Mono") == true)
check("auto no se marca", kittyModel.fontMissing("auto", "Noto Sans Mono") == false)
check("monospace no se marca", kittyModel.fontMissing("monospace", "Noto Sans Mono") == false)
check("sin resolucion se marca", kittyModel.fontMissing("Foo", "") == true)
check("un valor vacio no se marca", kittyModel.fontMissing("", "") == false)

-- El parseo por tramos da la misma lista que el parseo de una vez.
local state = kittyModel.newFontState()
local chunk = kittyModel.parseFontsChunk(FC, 1, 3, state)
check("el primer tramo avanza", chunk.pos > 1 and not chunk.done)
local guard = 0
while not chunk.done and guard < 50 do
	chunk = kittyModel.parseFontsChunk(FC, chunk.pos, 3, chunk.state)
	guard += 1
end
check("el parseo por tramos termina", chunk.done)
local porTramos = kittyModel.finishFonts(chunk.state)
check("el parseo por tramos da la misma lista", #porTramos == #fuentes, #porTramos)
check("el parseo por tramos ordena igual", porTramos[1] == fuentes[1], porTramos[1])

-- La heuristica de monoespaciada.

-- `valueOf`: el valor efectivo sobre el mapa CRUDO (el que viaja por el
-- estado del service). Sin la clave, el default oficial de kitty.
check("valueOf lee el mapa crudo", kittyModel.valueOf({ font_family = "Fira Code" }, "font_family") == "Fira Code")
-- El default de `font_size` es 11.0 y `str` lo deja como "11" (kitty lo
-- parsea igual: `font_size 11` es lo mismo que `font_size 11.0`).
check("valueOf cae al default oficial", kittyModel.valueOf({}, "font_size") == "11")
check("valueOf con un valor vacio cae al default", kittyModel.valueOf({ font_size = "" }, "font_size") == "11")
check("valueOf de una clave desconocida", kittyModel.valueOf({}, "no_existe") == "")
check("valueOf con un mapa que no es tabla", kittyModel.valueOf("x", "font_size") == "11")

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
