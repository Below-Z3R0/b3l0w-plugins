--!strict
-- Catalogo de ayuda de la pagina de Terminal (P12d-2): que hace cada clave
-- de `kitty.conf` y como se lee cada valor de enum, en es/en.
--
-- Modulo PURO: sin `ui`, `host` ni `noctalia`. Las descripciones NO se
-- inventan: salen de las fuentes oficiales medidas en la maquina:
--   * /usr/share/doc/kitty/kitty.conf (los comentarios `#:` de cada clave);
--   * `man 5 kitty.conf` (/usr/share/man/man5/kitty.conf.5.gz), kitty 0.51.1.
--
-- Cada clave de `kitty_model.M.KEYS` (las dieciocho editables) tiene su
-- entrada en DESC_ES/DESC_EN. Los enums de `kitty_model.M.SCHEMA` tienen su
-- etiqueta legible en VALUE_ES/VALUE_EN: la pagina MUESTRA la etiqueta y
-- ESCRIBE el valor crudo (`beam`, no "Barra").
--
-- Las etiquetas van POR ENUM y no en una tabla plana: `never`/`always`
-- significan cosas opuestas en `disable_ligatures` (nunca/siempre se
-- DESACTIVAN) y en `scrollbar` (nunca/siempre se MUESTRA).
--
-- Los defaults y los rangos NO se repiten aca: son los del schema del modelo
-- (`kitty_model.M.SCHEMA`), que es la unica fuente de verdad. El tooltip de
-- la fila se arma con `M.tooltip`, que recibe ese schema.

local M = {}

local DESC_ES: { [string]: string } = {
	-- Fuentes (kitty.conf:9-25)
	["font_family"] = "Familia de la fuente principal de la terminal.",
	["bold_font"] = "Fuente de la variante negrita; auto = la de font_family.",
	["italic_font"] = "Fuente de la variante cursiva; auto = la de font_family.",
	["font_size"] = "Tamaño de la fuente en puntos.",
	-- Cursor y ligaduras (kitty.conf:73, 295, 322)
	["cursor_shape"] = "Forma del cursor: block, beam o underline.",
	["cursor_blink_interval"] = "Intervalo de parpadeo del cursor en segundos; 0 lo desactiva.",
	["disable_ligatures"] = "Cuándo se desactivan las ligaduras de más de un caracter.",
	-- Ventana (kitty.conf:1369, 1442, 1884, 1949)
	["background_opacity"] = "Opacidad del fondo del terminal, de 0 a 1.",
	["dynamic_background_opacity"] = "Permite cambiar la opacidad del fondo en caliente.",
	["window_padding_width"] = "Relleno en blanco entre el texto y el borde, en puntos.",
	["hide_window_decorations"] = "Oculta las decoraciones de la ventana (barra de título y bordes).",
	-- Historial, scroll y pestañas (kitty.conf:408, 419, 1620, 1637)
	["scrollback_lines"] = "Líneas de historial que se guardan para volver atrás.",
	["scrollbar"] = "Cuándo se muestra la barra de scroll.",
	["tab_bar_style"] = "Estilo de la barra de pestañas: fade, slant, separator o powerline.",
	["tab_bar_edge"] = "Borde de la ventana donde se dibuja la barra de pestañas.",
	-- Avanzado (kitty.conf:661, 666, 1524)
	["url_style"] = "Color y estilo con el que se resaltan las URLs al pasar el mouse.",
	["open_url_with"] = "Programa con el que se abren las URLs al hacer clic.",
	["confirm_os_window_close"] = "Pide confirmación al cerrar una ventana con al menos N ventanas de kitty.",
}

local DESC_EN: { [string]: string } = {
	-- Fonts (kitty.conf:9-25)
	["font_family"] = "Main font family of the terminal.",
	["bold_font"] = "Font of the bold variant; auto follows font_family.",
	["italic_font"] = "Font of the italic variant; auto follows font_family.",
	["font_size"] = "Font size in points.",
	-- Cursor and ligatures (kitty.conf:73, 295, 322)
	["cursor_shape"] = "Cursor shape: block, beam or underline.",
	["cursor_blink_interval"] = "Cursor blink interval in seconds; 0 disables it.",
	["disable_ligatures"] = "When multi-character ligatures get disabled.",
	-- Window (kitty.conf:1369, 1442, 1884, 1949)
	["background_opacity"] = "Opacity of the terminal background, from 0 to 1.",
	["dynamic_background_opacity"] = "Allow changing the background opacity at runtime.",
	["window_padding_width"] = "Blank padding between the text and the border, in points.",
	["hide_window_decorations"] = "Hide the window decorations (title bar and borders).",
	-- History, scroll and tabs (kitty.conf:408, 419, 1620, 1637)
	["scrollback_lines"] = "History lines kept in memory to scroll back.",
	["scrollbar"] = "When the scrollbar is shown.",
	["tab_bar_style"] = "Tab bar style: fade, slant, separator or powerline.",
	["tab_bar_edge"] = "Window edge where the tab bar is drawn.",
	-- Advanced (kitty.conf:661, 666, 1524)
	["url_style"] = "Color and style used to highlight URLs on mouse-over.",
	["open_url_with"] = "Program used to open the URLs on click.",
	["confirm_os_window_close"] = "Ask for confirmation when closing a window with at least N kitty windows.",
}

-- Etiquetas legibles de los enums de `kitty_model.M.SCHEMA`, por enum.
local VALUE_ES: { [string]: { [string]: string } } = {
	-- cursor_shape (kitty.conf:297)
	cursor_shape = {
		block = "Bloque",
		beam = "Barra",
		underline = "Subrayado",
	},
	-- disable_ligatures (kitty.conf:75): el valor dice cuándo se DESACTIVAN.
	disable_ligatures = {
		never = "Nunca se desactivan",
		always = "Siempre se desactivan",
		cursor = "Solo bajo el cursor",
	},
	-- scrollbar (kitty.conf:421-434): el valor dice cuándo se MUESTRA.
	scrollbar = {
		scrolled = "Con scroll",
		always = "Siempre",
		never = "Nunca",
		hovered = "Al pasar el mouse",
		["scrolled-and-hovered"] = "Scroll y mouse",
		["scrolled-or-hovered"] = "Scroll o mouse",
	},
	-- tab_bar_style (kitty.conf:1637-1650)
	tab_bar_style = {
		fade = "Degradado",
		slant = "Inclinada",
		separator = "Separador",
		powerline = "Powerline",
	},
	-- tab_bar_edge (kitty.conf:1620)
	tab_bar_edge = {
		top = "Arriba",
		bottom = "Abajo",
		left = "Izquierda",
		right = "Derecha",
	},
	-- hide_window_decorations (kitty.conf:1442)
	hide_window_decorations = {
		no = "No",
		yes = "Sí",
		["titlebar-only"] = "Solo barra de título",
		["titlebar-and-corners"] = "Barra de título y esquinas",
	},
	-- url_style (kitty.conf:663)
	url_style = {
		none = "Ninguno",
		straight = "Recto",
		double = "Doble",
		curly = "Rizado",
		dotted = "Punteado",
		dashed = "Discontinuado",
	},
}

local VALUE_EN: { [string]: { [string]: string } } = {
	-- cursor_shape (kitty.conf:297)
	cursor_shape = {
		block = "Block",
		beam = "Beam",
		underline = "Underline",
	},
	-- disable_ligatures (kitty.conf:75): the value says when they get DISABLED.
	disable_ligatures = {
		never = "Never disabled",
		always = "Always disabled",
		cursor = "Only under the cursor",
	},
	-- scrollbar (kitty.conf:421-434): the value says when it is SHOWN.
	scrollbar = {
		scrolled = "When scrolled",
		always = "Always",
		never = "Never",
		hovered = "On hover",
		["scrolled-and-hovered"] = "Scrolled and hovered",
		["scrolled-or-hovered"] = "Scrolled or hovered",
	},
	-- tab_bar_style (kitty.conf:1637-1650)
	tab_bar_style = {
		fade = "Fade",
		slant = "Slant",
		separator = "Separator",
		powerline = "Powerline",
	},
	-- tab_bar_edge (kitty.conf:1620)
	tab_bar_edge = {
		top = "Top",
		bottom = "Bottom",
		left = "Left",
		right = "Right",
	},
	-- hide_window_decorations (kitty.conf:1442)
	hide_window_decorations = {
		no = "No",
		yes = "Yes",
		["titlebar-only"] = "Title bar only",
		["titlebar-and-corners"] = "Title bar and corners",
	},
	-- url_style (kitty.conf:663)
	url_style = {
		none = "None",
		straight = "Straight",
		double = "Double",
		curly = "Curly",
		dotted = "Dotted",
		dashed = "Dashed",
	},
}

-- Lineas del tooltip de la fila: clave cruda, descripcion, default, rango y
-- opciones. Los textos van en el modulo (no en i18n) para que la pagina no
-- dependa del idioma del host: el modulo elige con `lang`.
local DEFAULT_ES = "Por defecto: {value}"
local DEFAULT_EN = "Default: {value}"
local RANGE_ES = "Rango: {min}–{max}"
local RANGE_EN = "Range: {min}–{max}"
local OPTIONS_ES = "Opciones: {list}"
local OPTIONS_EN = "Options: {list}"

M.DESC_ES = DESC_ES
M.DESC_EN = DESC_EN
M.VALUE_ES = VALUE_ES
M.VALUE_EN = VALUE_EN

local function langOf(lang: any): string
	if lang == "es" then return "es" end
	return "en"
end

-- Descripcion de una clave (nil si no hay texto para ella).
function M.description(key: any, lang: any): string?
	if type(key) ~= "string" or key == "" then return nil end
	local es = langOf(lang) == "es"
	local primary = if es then DESC_ES else DESC_EN
	local fallback = if es then DESC_EN else DESC_ES
	local hit = primary[key]
	if type(hit) == "string" and hit ~= "" then return hit end
	hit = fallback[key]
	if type(hit) == "string" and hit ~= "" then return hit end
	return nil
end

-- Fallback generico: separa snake_case/kebab-case en palabras y capitaliza
-- la inicial (`titlebar-only` -> "Titlebar only"). Nunca nil.
function M.prettify(value: any): string
	local text = tostring(value or "")
	text = string.gsub(text, "^%s*(.-)%s*$", "%1")
	if text == "" then return "" end
	text = string.gsub(text, "([a-z0-9])([A-Z])", "%1 %2")
	text = string.gsub(text, "[_%-]+", " ")
	local words: { string } = {}
	for word in string.gmatch(text, "%S+") do table.insert(words, word) end
	if #words == 0 then return "" end
	local out: { string } = {}
	for index, word in ipairs(words) do
		local lower = string.lower(word)
		if index == 1 then
			table.insert(out, string.upper(string.sub(lower, 1, 1)) .. string.sub(lower, 2))
		else
			table.insert(out, lower)
		end
	end
	return table.concat(out, " ")
end

-- Etiqueta legible de un valor de un enum concreto. La pagina la MUESTRA;
-- el archivo sigue recibiendo el valor crudo.
function M.label(enumKey: any, value: any, lang: any): string
	local text = tostring(value or "")
	if text == "" then return "" end
	local es = langOf(lang) == "es"
	local table_ = if es then VALUE_ES else VALUE_EN
	local perEnum = table_[tostring(enumKey or "")]
	if perEnum ~= nil then
		local label = perEnum[text]
		if label ~= nil then return label end
	end
	return M.prettify(text)
end

-- Un valor numerico como texto: los enteros sin decimales.
local function numberText(value: any): string
	if type(value) == "number" then return tostring(value) end
	return tostring(value or "")
end

-- Tooltip de la fila: clave cruda + descripcion + default / rango / opciones.
-- `schema` es la entrada de `kitty_model.M.SCHEMA` (nil si no la hay).
function M.tooltip(key: any, lang: any, schema: any): string
	local es = langOf(lang) == "es"
	local lines: { string } = { tostring(key or "") }
	local desc = M.description(key, lang)
	if desc ~= nil then table.insert(lines, desc) end
	if type(schema) == "table" then
		if schema.default ~= nil then
			local template = if es then DEFAULT_ES else DEFAULT_EN
			-- El parentesis corta el segundo valor de `gsub` (el conteo): si
			-- se pasa directo, `table.insert` recibe tres argumentos y el
			-- segundo se toma como posicion.
			table.insert(lines, (string.gsub(template, "{value}", numberText(schema.default))))
		end
		if schema.min ~= nil and schema.max ~= nil then
			local template = if es then RANGE_ES else RANGE_EN
			local text = string.gsub(template, "{min}", numberText(schema.min))
			text = string.gsub(text, "{max}", numberText(schema.max))
			table.insert(lines, text)
		end
		if type(schema.choices) == "table" and #schema.choices > 0 then
			local template = if es then OPTIONS_ES else OPTIONS_EN
			local parts: { string } = {}
			for _, choice in ipairs(schema.choices) do table.insert(parts, tostring(choice)) end
			table.insert(lines, (string.gsub(template, "{list}", table.concat(parts, ", "))))
		end
	end
	return table.concat(lines, "\n")
end

return M
