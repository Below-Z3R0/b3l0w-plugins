--!strict
-- Etiquetas legibles es/en para los valores de enum y las curvas de Umbriel.
--
-- Modulo PURO: sin `ui`, `host` ni `noctalia`. Solo cambia lo que se LEE: el
-- valor que se escribe sigue siendo el crudo del schema (`easeinsine`,
-- `forced`, `on_overflow`, …). Los diccionarios cubren las 51 curvas de
-- `controls.luau` (`M.CURVES`) y los 103 valores enum medidos con
-- `umbriel config schema --json`; lo que no este en los diccionarios cae a
-- `M.prettify` (snake_case/camelCase -> palabras con inicial mayuscula).

local M = {}

local CURVE_ES: { [string]: string } = {
	["linear"] = "Lineal",
	["easeinsine"] = "Entrada · seno",
	["easeoutsine"] = "Salida · seno",
	["easeinoutsine"] = "Entrada-salida · seno",
	["easeinquad"] = "Entrada · cuadrática",
	["easeoutquad"] = "Salida · cuadrática",
	["easeinoutquad"] = "Entrada-salida · cuadrática",
	["quad"] = "Cuadrática",
	["easeincubic"] = "Entrada · cúbica",
	["easeoutcubic"] = "Salida · cúbica",
	["easeinoutcubic"] = "Entrada-salida · cúbica",
	["cubic"] = "Cúbica",
	["ease"] = "Suave",
	["easein"] = "Entrada",
	["easeout"] = "Salida",
	["easeinout"] = "Entrada-salida",
	["easeinquart"] = "Entrada · cuártica",
	["easeoutquart"] = "Salida · cuártica",
	["easeinoutquart"] = "Entrada-salida · cuártica",
	["quart"] = "Cuártica",
	["easeinquint"] = "Entrada · quinta",
	["easeoutquint"] = "Salida · quinta",
	["easeinoutquint"] = "Entrada-salida · quinta",
	["quint"] = "Quinta",
	["easeinexpo"] = "Entrada · exponencial",
	["easeoutexpo"] = "Salida · exponencial",
	["easeinoutexpo"] = "Entrada-salida · exponencial",
	["expo"] = "Exponencial",
	["easeincirc"] = "Entrada · circular",
	["easeoutcirc"] = "Salida · circular",
	["easeinoutcirc"] = "Entrada-salida · circular",
	["circ"] = "Circular",
	["easeinback"] = "Entrada · retroceso",
	["easeoutback"] = "Salida · retroceso",
	["easeinoutback"] = "Entrada-salida · retroceso",
	["back"] = "Retroceso",
	["overshoot"] = "Sobreimpulso",
	["easeinelastic"] = "Entrada · elástica",
	["easeoutelastic"] = "Salida · elástica",
	["easeinoutelastic"] = "Entrada-salida · elástica",
	["elastic"] = "Elástica",
	["easeinbounce"] = "Entrada · rebote",
	["easeoutbounce"] = "Salida · rebote",
	["easeinoutbounce"] = "Entrada-salida · rebote",
	["bounce"] = "Rebote",
	["snappy"] = "Ágil",
	["default"] = "Por defecto",
	["defaultspring"] = "Resorte por defecto",
	["bouncy"] = "Rebotona",
	["smooth"] = "Suave",
	["stiff"] = "Rígida",
}

local CURVE_EN: { [string]: string } = {
	["linear"] = "Linear",
	["easeinsine"] = "Ease in · sine",
	["easeoutsine"] = "Out · sine",
	["easeinoutsine"] = "In-out · sine",
	["easeinquad"] = "Ease in · quadratic",
	["easeoutquad"] = "Out · quadratic",
	["easeinoutquad"] = "In-out · quadratic",
	["quad"] = "Quadratic",
	["easeincubic"] = "Ease in · cubic",
	["easeoutcubic"] = "Out · cubic",
	["easeinoutcubic"] = "In-out · cubic",
	["cubic"] = "Cubic",
	["ease"] = "Ease",
	["easein"] = "Ease in",
	["easeout"] = "Ease out",
	["easeinout"] = "Ease in-out",
	["easeinquart"] = "Ease in · quartic",
	["easeoutquart"] = "Out · quartic",
	["easeinoutquart"] = "In-out · quartic",
	["quart"] = "Quartic",
	["easeinquint"] = "Ease in · quintic",
	["easeoutquint"] = "Out · quintic",
	["easeinoutquint"] = "In-out · quintic",
	["quint"] = "Quintic",
	["easeinexpo"] = "Ease in · exponential",
	["easeoutexpo"] = "Out · exponential",
	["easeinoutexpo"] = "In-out · exponential",
	["expo"] = "Exponential",
	["easeincirc"] = "Ease in · circular",
	["easeoutcirc"] = "Out · circular",
	["easeinoutcirc"] = "In-out · circular",
	["circ"] = "Circular",
	["easeinback"] = "Ease in · back",
	["easeoutback"] = "Out · back",
	["easeinoutback"] = "In-out · back",
	["back"] = "Back",
	["overshoot"] = "Overshoot",
	["easeinelastic"] = "Ease in · elastic",
	["easeoutelastic"] = "Out · elastic",
	["easeinoutelastic"] = "In-out · elastic",
	["elastic"] = "Elastic",
	["easeinbounce"] = "Ease in · bounce",
	["easeoutbounce"] = "Out · bounce",
	["easeinoutbounce"] = "In-out · bounce",
	["bounce"] = "Bounce",
	["snappy"] = "Snappy",
	["default"] = "Default",
	["defaultspring"] = "Default spring",
	["bouncy"] = "Bouncy",
	["smooth"] = "Smooth",
	["stiff"] = "Stiff",
}

local VALUE_ES: { [string]: string } = {
	["90"] = "90°",
	["180"] = "180°",
	["270"] = "270°",
	["Alt"] = "Alt",
	["Ctrl"] = "Ctrl",
	["Shift"] = "Shift",
	["Super"] = "Super",
	["MouseBack"] = "Atrás",
	["MouseForward"] = "Adelante",
	["MouseLeft"] = "Clic izquierdo",
	["MouseMiddle"] = "Clic medio",
	["MouseRight"] = "Clic derecho",
	["adaptive"] = "Adaptativa",
	["after_active"] = "Tras la activa",
	["all"] = "Todas",
	["always"] = "Siempre",
	["animation"] = "Animación",
	["auto"] = "Automático",
	["backdrop"] = "Fondo",
	["background"] = "Fondo",
	["border"] = "Borde",
	["bottom"] = "Abajo",
	["bottom_left"] = "Abajo izquierda",
	["bottom_right"] = "Abajo derecha",
	["button_areas"] = "Áreas de botones",
	["center"] = "Centro",
	["clickfinger"] = "Por dedos",
	["close"] = "Cerrar",
	["column"] = "Columna",
	["cursor"] = "Cursor",
	["disabled"] = "Desactivado",
	["dwindle"] = "Dwindle",
	["dynamic"] = "Dinámico",
	["edge"] = "Borde",
	["edges"] = "Bordes",
	["edid"] = "EDID",
	["end"] = "Al final",
	["fade"] = "Fundido",
	["flat"] = "Plana",
	["flipped"] = "Volteada",
	["flipped-180"] = "Volteada 180°",
	["flipped-270"] = "Volteada 270°",
	["flipped-90"] = "Volteada 90°",
	["floating"] = "Flotante",
	["focus"] = "Foco",
	["forced"] = "Forzado",
	["fullscreen"] = "Pantalla completa",
	["fullscreen_any"] = "Pantalla completa (cualquiera)",
	["game"] = "Juego",
	["gamma22"] = "Gamma 2.2",
	["global"] = "Global",
	["horizontal"] = "Horizontal",
	["hover"] = "Al pasar",
	["indicator"] = "Indicador",
	["left"] = "Izquierda",
	["left_middle_right"] = "Izq-Medio-Der",
	["left_right_middle"] = "Izq-Der-Medio",
	["master"] = "Maestro",
	["maximize"] = "Maximizar",
	["minimize"] = "Minimizar",
	["native"] = "Nativo",
	["negotiated"] = "Negociado",
	["never"] = "Nunca",
	["none"] = "Ninguno",
	["normal"] = "Normal",
	["off"] = "Apagado",
	["on"] = "Encendido",
	["on_overflow"] = "Al desbordar",
	["overlay"] = "Encima",
	["overview"] = "Vista general",
	["overview_spread"] = "Vista general repartida",
	["photo"] = "Foto",
	["pinned"] = "Fijado",
	["popin"] = "Aparecer (pop-in)",
	["pull"] = "Tirar",
	["random"] = "Aleatorio",
	["region"] = "Región",
	["reveal"] = "Revelar",
	["right"] = "Derecha",
	["round_robin"] = "Por turnos",
	["screen"] = "Pantalla",
	["scroll"] = "Desplazar",
	["scrolling"] = "Desplazamiento",
	["shrink"] = "Encoger",
	["slide"] = "Deslizar",
	["sloppy"] = "Laxo",
	["srgb"] = "sRGB",
	["stacking"] = "Apilado",
	["sticky"] = "Pegajoso",
	["tabbed"] = "En pestañas",
	["tiled"] = "Mosaico",
	["timeout"] = "Con espera",
	["titles"] = "Títulos",
	["top"] = "Arriba",
	["top_left"] = "Arriba izquierda",
	["top_right"] = "Arriba derecha",
	["two_finger"] = "Dos dedos",
	["unused_first"] = "Primero libre",
	["vertical"] = "Vertical",
	["video"] = "Video",
	["window"] = "Por ventana",
	["workspaces"] = "Workspaces",
	["zoom"] = "Zoom",
}

local VALUE_EN: { [string]: string } = {
	["90"] = "90°",
	["180"] = "180°",
	["270"] = "270°",
	["Alt"] = "Alt",
	["Ctrl"] = "Ctrl",
	["Shift"] = "Shift",
	["Super"] = "Super",
	["MouseBack"] = "Back button",
	["MouseForward"] = "Forward button",
	["MouseLeft"] = "Left click",
	["MouseMiddle"] = "Middle click",
	["MouseRight"] = "Right click",
	["adaptive"] = "Adaptive",
	["after_active"] = "After active",
	["all"] = "All",
	["always"] = "Always",
	["animation"] = "Animation",
	["auto"] = "Auto",
	["backdrop"] = "Backdrop",
	["background"] = "Background",
	["border"] = "Border",
	["bottom"] = "Bottom",
	["bottom_left"] = "Bottom left",
	["bottom_right"] = "Bottom right",
	["button_areas"] = "Button areas",
	["center"] = "Center",
	["clickfinger"] = "Clickfinger",
	["close"] = "Close",
	["column"] = "Column",
	["cursor"] = "Cursor",
	["disabled"] = "Disabled",
	["dwindle"] = "Dwindle",
	["dynamic"] = "Dynamic",
	["edge"] = "Edge",
	["edges"] = "Edges",
	["edid"] = "EDID",
	["end"] = "End",
	["fade"] = "Fade",
	["flat"] = "Flat",
	["flipped"] = "Flipped",
	["flipped-180"] = "Flipped 180°",
	["flipped-270"] = "Flipped 270°",
	["flipped-90"] = "Flipped 90°",
	["floating"] = "Floating",
	["focus"] = "Focus",
	["forced"] = "Forced",
	["fullscreen"] = "Fullscreen",
	["fullscreen_any"] = "Fullscreen (any)",
	["game"] = "Game",
	["gamma22"] = "Gamma 2.2",
	["global"] = "Global",
	["horizontal"] = "Horizontal",
	["hover"] = "On hover",
	["indicator"] = "Indicator",
	["left"] = "Left",
	["left_middle_right"] = "Left-Middle-Right",
	["left_right_middle"] = "Left-Right-Middle",
	["master"] = "Master",
	["maximize"] = "Maximize",
	["minimize"] = "Minimize",
	["native"] = "Native",
	["negotiated"] = "Negotiated",
	["never"] = "Never",
	["none"] = "None",
	["normal"] = "Normal",
	["off"] = "Off",
	["on"] = "On",
	["on_overflow"] = "On overflow",
	["overlay"] = "Overlay",
	["overview"] = "Overview",
	["overview_spread"] = "Overview spread",
	["photo"] = "Photo",
	["pinned"] = "Pinned",
	["popin"] = "Pop in",
	["pull"] = "Pull",
	["random"] = "Random",
	["region"] = "Region",
	["reveal"] = "Reveal",
	["right"] = "Right",
	["round_robin"] = "Round robin",
	["screen"] = "Screen",
	["scroll"] = "Scroll",
	["scrolling"] = "Scrolling",
	["shrink"] = "Shrink",
	["slide"] = "Slide",
	["sloppy"] = "Sloppy",
	["srgb"] = "sRGB",
	["stacking"] = "Stacking",
	["sticky"] = "Sticky",
	["tabbed"] = "Tabbed",
	["tiled"] = "Tiled",
	["timeout"] = "With timeout",
	["titles"] = "Titles",
	["top"] = "Top",
	["top_left"] = "Top left",
	["top_right"] = "Top right",
	["two_finger"] = "Two finger",
	["unused_first"] = "Unused first",
	["vertical"] = "Vertical",
	["video"] = "Video",
	["window"] = "By window",
	["workspaces"] = "Workspaces",
	["zoom"] = "Zoom",
}

M.CURVE_ES = CURVE_ES
M.CURVE_EN = CURVE_EN
M.VALUE_ES = VALUE_ES
M.VALUE_EN = VALUE_EN

-- Fallback generico: separa snake_case/kebab-case/camelCase en palabras y
-- capitaliza solo la inicial (`on_overflow` -> "On overflow"). Nunca nil.
function M.prettify(value: any): string
	local text = tostring(value or "")
	text = string.gsub(text, "^%s*(.-)%s*$", "%1")
	if text == "" then return "" end
	text = string.gsub(text, "([a-z0-9])([A-Z])", "%1 %2")
	text = string.gsub(text, "[_%-]+", " ")
	local words: { string } = {}
	for word in string.gmatch(text, "%S+") do
		table.insert(words, word)
	end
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

local function isSpanish(lang: any): boolean
	return lang == "es"
end

-- Etiqueta legible de un valor de enum o de una curva. Busca en VALUE, despues
-- en CURVE y, si no esta, cae a `prettify`. Acepta cualquier string.
function M.label(value: any, lang: any): string
	local text = tostring(value or "")
	local table_ = if isSpanish(lang) then VALUE_ES else VALUE_EN
	local curveTable = if isSpanish(lang) then CURVE_ES else CURVE_EN
	local label = table_[text]
	if label ~= nil then return label end
	label = curveTable[text]
	if label ~= nil then return label end
	return M.prettify(text)
end

-- Etiqueta legible de una curva (CURVE_* o fallback generico).
function M.curve(value: any, lang: any): string
	local text = tostring(value or "")
	local curveTable = if isSpanish(lang) then CURVE_ES else CURVE_EN
	local label = curveTable[text]
	if label ~= nil then return label end
	return M.prettify(text)
end

-- Badge corto de la fuente y fuente completa para el tooltip:
-- `noctalia.toml` -> `{ short = "noctalia", full = "noctalia.toml" }`;
-- `b3l0w/input.toml` -> `{ short = "input", full = "b3l0w/input.toml" }`.
function M.sourceBadge(source: any): any
	if type(source) ~= "string" or source == "" then
		return { short = "", full = "" }
	end
	local base = source
	local slash = string.match(source, ".*[/\\]([^/\\]+)$")
	if slash ~= nil then base = slash end
	local short = string.gsub(base, "%.toml$", "")
	if short == "" then short = base end
	return { short = short, full = source }
end

return M
