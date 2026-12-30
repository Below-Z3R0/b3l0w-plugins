--!strict
-- Catalogo de ayuda de la pagina de Editor (P12d-2): que hace cada opcion de
-- `options.lua` y como se lee el valor de `signcolumn`, en es/en.
--
-- Modulo PURO: sin `ui`, `host` ni `noctalia`. Las descripciones NO se
-- inventan: salen de la ayuda oficial de Neovim que esta instalada en la
-- maquina (`/usr/share/nvim/runtime/doc/options.txt`, la seccion de cada
-- opcion: tipo, default y texto).
--
-- El texto es una linea y no pasa de 120 caracteres: la pagina la muestra
-- en la segunda linea de la fila (micro, una sola linea).

local M = {}

local DESC_ES: { [string]: string } = {
	["number"] = "Muestra el número de línea delante de cada línea.",
	["relativenumber"] = "Muestra el número relativo a la línea del cursor.",
	["cursorline"] = "Resalta la línea donde está el cursor.",
	["ignorecase"] = "Ignora mayúsculas y minúsculas en las búsquedas.",
	["smartcase"] = "Si el patrón tiene mayúsculas, ignora el ajuste ignorecase.",
	["undofile"] = "Guarda el historial de deshacer en un archivo y lo restaura al abrir.",
	["splitright"] = "La ventana dividida se abre a la derecha de la actual.",
	["splitbelow"] = "La ventana dividida se abre debajo de la actual.",
	["signcolumn"] = "Cuándo y cómo se dibuja la columna de signos.",
	["scrolloff"] = "Líneas de contexto que se mantienen arriba y abajo del cursor.",
	["sidescrolloff"] = "Columnas de contexto que se mantienen a los lados del cursor.",
	["updatetime"] = "Milisegundos sin escribir antes de guardar el swap y disparar CursorHold.",
}

local DESC_EN: { [string]: string } = {
	["number"] = "Print the line number in front of each line.",
	["relativenumber"] = "Show the line number relative to the cursor line.",
	["cursorline"] = "Highlight the line the cursor is on.",
	["ignorecase"] = "Ignore case in search patterns.",
	["smartcase"] = "Override ignorecase when the pattern contains upper case.",
	["undofile"] = "Save the undo history to a file and restore it on read.",
	["splitright"] = "A split window opens to the right of the current one.",
	["splitbelow"] = "A split window opens below the current one.",
	["signcolumn"] = "When and how to draw the sign column.",
	["scrolloff"] = "Screen lines kept above and below the cursor.",
	["sidescrolloff"] = "Screen columns kept to the left and right of the cursor.",
	["updatetime"] = "Milliseconds of idle time before the swap file is written.",
}

-- Etiquetas legibles del enum `signcolumn` (options.txt: "auto", "no", "yes"),
-- POR ENUM (igual que `kitty_help`): la pagina MUESTRA la etiqueta y
-- ESCRIBE el valor crudo.
local VALUE_ES: { [string]: { [string]: string } } = {
	signcolumn = {
		["yes"] = "Sí",
		["no"] = "No",
		["auto"] = "Automático",
	},
}

local VALUE_EN: { [string]: { [string]: string } } = {
	signcolumn = {
		["yes"] = "Yes",
		["no"] = "No",
		["auto"] = "Automatic",
	},
}

-- Lineas del tooltip de la fila: clave cruda, descripcion, rango y opciones.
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

-- Descripcion de una opcion (nil si no hay texto para ella).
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
-- la inicial. Nunca nil.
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

-- Etiqueta legible de un valor de enum de un enum concreto. La pagina la
-- MUESTRA; el archivo sigue recibiendo el valor crudo.
function M.label(enumKey: any, value: any, lang: any): string
	local text = tostring(value or "")
	if text == "" then return "" end
	local table_ = if langOf(lang) == "es" then VALUE_ES else VALUE_EN
	local perEnum = table_[tostring(enumKey or "")]
	if perEnum ~= nil then
		local label = perEnum[text]
		if label ~= nil then return label end
	end
	return M.prettify(text)
end

-- Tooltip de la fila: clave cruda + descripcion + rango / opciones.
-- `schema` es la entrada de `neovim_model.M.SCHEMA` (nil si no la hay).
function M.tooltip(key: any, lang: any, schema: any): string
	local es = langOf(lang) == "es"
	local lines: { string } = { tostring(key or "") }
	local desc = M.description(key, lang)
	if desc ~= nil then table.insert(lines, desc) end
	if type(schema) == "table" then
		if schema.min ~= nil and schema.max ~= nil then
			local template = if es then RANGE_ES else RANGE_EN
			local text = string.gsub(template, "{min}", tostring(schema.min))
			text = string.gsub(text, "{max}", tostring(schema.max))
			table.insert(lines, text)
		end
		if type(schema.choices) == "table" and #schema.choices > 0 then
			local template = if es then OPTIONS_ES else OPTIONS_EN
			local parts: { string } = {}
			for _, choice in ipairs(schema.choices) do table.insert(parts, tostring(choice)) end
			-- El parentesis corta el segundo valor de `gsub` (el conteo).
			table.insert(lines, (string.gsub(template, "{list}", table.concat(parts, ", "))))
		end
	end
	return table.concat(lines, "\n")
end

return M
