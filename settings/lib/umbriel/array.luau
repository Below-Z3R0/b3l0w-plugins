--!strict
-- Listas de Umbriel (H-04): el backend publica las claves `string_array` y
-- `float_array` con el valor como array JSON (`["minimize","maximize","close"]`).
-- El panel las edita en un input de texto con ese JSON.
--
-- Modulo PURO: no toca `ui`, `noctalia` ni el host. Parsea el texto que el
-- usuario escribe, lo canonicaliza y lo compara con el valor del snapshot.
-- El parser acepta SOLO arrays planos de escalares (lo que el schema de
-- Umbriel usa para estas dos claves): una lista anidada, un objeto o un
-- `null` son un error, no un array valido.

local M = {}

local ARRAY_TYPES = { string_array = true, float_array = true }

-- El tipo de la fila es `string_array` o `float_array`?
function M.isArrayType(kind: any): boolean
	return ARRAY_TYPES[tostring(kind or "")] == true
end

local function isFiniteNumber(value: any): boolean
	if type(value) ~= "number" then return false end
	if value ~= value then return false end
	if value == math.huge or value == -math.huge then return false end
	return true
end

-- Texto JSON de un escalar. Los numeros van con la misma precision que el
-- backend (`%.0f` para los enteros, `%.16g` para el resto: 1/3 se escribe
-- 0.3333333333333333 y no 0.33333333333333).
local function encodeScalar(value: any): string
	local kind = type(value)
	if kind == "string" then
		local escaped = value:gsub('[%c"\\]', function(ch: string): string
			if ch == '"' then return '\\"' end
			if ch == "\\" then return "\\\\" end
			if ch == "\n" then return "\\n" end
			if ch == "\r" then return "\\r" end
			if ch == "\t" then return "\\t" end
			return string.format("\\u%04x", string.byte(ch))
		end)
		return '"' .. escaped .. '"'
	end
	if kind == "number" and isFiniteNumber(value) then
		if value % 1 == 0 and math.abs(value) < 1e15 then return string.format("%.0f", value) end
		return string.format("%.16g", value)
	end
	if kind == "boolean" then return tostring(value) end
	return "null"
end

-- Texto canonico de un array: `["a","b"]`. Una tabla que no es un array (o
-- nil) se escribe como lista vacia.
function M.encode(values: any): string
	if type(values) ~= "table" then return "[]" end
	local parts: { string } = {}
	for _, item in ipairs(values) do table.insert(parts, encodeScalar(item)) end
	return "[" .. table.concat(parts, ",") .. "]"
end

local function skipSpaces(text: string, index: number): number
	while index <= #text do
		local ch = string.sub(text, index, index)
		if ch == " " or ch == "\t" or ch == "\n" or ch == "\r" then
			index += 1
		else
			break
		end
	end
	return index
end

-- Parsea un escalar JSON. Devuelve el valor, el indice siguiente y el motivo
-- del error (nil si todo bien). `null` no se acepta: no es un valor de lista.
local function parseScalar(text: string, index: number): (any, number, string?)
	local ch = string.sub(text, index, index)
	if ch == '"' then
		local out = ""
		local cursor = index + 1
		while cursor <= #text do
			local current = string.sub(text, cursor, cursor)
			if current == "\\" then
				local next1 = string.sub(text, cursor + 1, cursor + 1)
				if next1 == "n" then
					out ..= "\n"
				elseif next1 == "t" then
					out ..= "\t"
				elseif next1 == "r" then
					out ..= "\r"
				elseif next1 == "b" then
					out ..= " "
				elseif next1 == "u" then
					local hex = string.sub(text, cursor + 2, cursor + 5)
					local code = tonumber(hex, 16)
					if code == nil then return nil, cursor, "escape unicode invalido" end
					out ..= string.char(code)
					cursor += 4
				elseif next1 == "" then
					return nil, cursor, "escape incompleto"
				else
					out ..= next1
				end
				cursor += 2
			elseif current == '"' then
				return out, cursor + 1, nil
			else
				out ..= current
				cursor += 1
			end
		end
		return nil, index, "la cadena no esta cerrada"
	end
	if string.sub(text, index, index + 3) == "true" then return true, index + 4, nil end
	if string.sub(text, index, index + 4) == "false" then return false, index + 5, nil end
	if string.sub(text, index, index + 3) == "null" then return nil, index, "null no es un valor de lista" end
	local raw = string.match(text, "^%-?%d+%.?%d*[eE]?[%+%-]?%d*", index)
	if raw == nil or raw == "" then return nil, index, "el valor no es un escalar JSON" end
	local number = tonumber(raw)
	if number == nil or not isFiniteNumber(number) then return nil, index, "numero invalido" end
	return number, index + #raw, nil
end

-- Parsea el texto de un array JSON plano. Devuelve la tabla de elementos o
-- nil con el motivo del error.
function M.parse(text: any): ({ any }, string?)
	local source = tostring(text or "")
	local index = skipSpaces(source, 1)
	if string.sub(source, index, index) ~= "[" then return nil, "no es una lista JSON" end
	index = skipSpaces(source, index + 1)
	local values: { any } = {}
	if string.sub(source, index, index) == "]" then return values, nil end
	while true do
		local value, next1, why = parseScalar(source, index)
		if why ~= nil then return nil, why end
		table.insert(values, value)
		index = skipSpaces(source, next1)
		local ch = string.sub(source, index, index)
		if ch == "," then
			index = skipSpaces(source, index + 1)
		elseif ch == "]" then
			return values, nil
		else
			return nil, "la lista no esta bien formada"
		end
	end
end

-- El array tiene el tipo que pide la fila? `string_array` acepta solo
-- textos; `float_array`, solo numeros. La lista vacia sirve para las dos.
function M.matchesKind(values: any, kind: any): boolean
	if type(values) ~= "table" then return false end
	local wanted = tostring(kind or "")
	if wanted ~= "string_array" and wanted ~= "float_array" then return false end
	for _, item in ipairs(values) do
		if wanted == "string_array" then
			if type(item) ~= "string" then return false end
		else
			if not isFiniteNumber(item) then return false end
		end
	end
	return true
end

-- Dos arrays son el mismo valor si tienen los mismos elementos en el mismo
-- orden: la comparacion es por CONTENIDO, no por identidad de la tabla.
function M.equals(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	if #a ~= #b then return false end
	for index, item in ipairs(a) do
		if item ~= b[index] then return false end
	end
	return true
end

return M
