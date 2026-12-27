--!strict
-- Neovim/LazyVim (P9d): modelo PURO de `lazyvim.json` y de `options.lua`.
--
-- Modulo puro: no habla con el host, no ejecuta nada, no toca el disco.
-- Recibe el texto de los archivos y devuelve valores; edita linea a linea;
-- valida rangos y enums.
--
-- FORMATO REAL de `~/.config/nvim/lazyvim.json` (medido en la maquina):
--
--     {
--       "extras": [
--         "lazyvim.plugins.extras.lang.go",
--         "lazyvim.plugins.extras.lang.typescript"
--       ],
--       "install_version": 8,
--       "news": {
--         "NEWS.md": "11866"
--       },
--       "version": 8
--     }
--
-- O sea: JSON con indent de DOS espacios, el array `extras` con un id por
-- linea, el resto de las claves (incluido `news`) con su formato y SIN
-- salto de linea final.
--
-- Reglas de la edicion:
--   * se cambia SOLO el array `extras`: `version`, `install_version`, `news`
--     y cualquier clave desconocida se conservan tal cual y en su orden;
--   * el JSON se reescribe con el mismo formato (indent 2, un id por linea);
--   * un id que no existe en el directorio de extras de LazyVim NO se escribe
--     (lo valida el service contra el directorio real).
--
-- FORMATO REAL de `~/.config/nvim/lua/config/options.lua` (medido, 35 lineas):
--
--     local opt = vim.opt
--
--     -- Numeros: absoluto en la linea actual, relativo en el resto.
--     opt.number = true
--     opt.relativenumber = true
--     opt.scrolloff = 8
--     opt.signcolumn = "yes"
--
-- O sea: `vim.opt` con alias local (`opt.`), una asignacion por linea y
-- valores `true`/`false`, enteros o strings entre comillas dobles. Los
-- comentarios van en su propia linea (se preservan igual) y puede haber un
-- comentario al final de la linea (tambien se preserva).
--
-- Lo que NO se hace: tocar `lazy-lock.json` (los plugins se instalan con
-- `:Lazy sync`), los plugins, el LSP, los keymaps, los formatters ni el
-- tema (ese lo hace Noctalia).

local M = {}

-- ── las doce opciones editables ─────────────────────────────────────────────
--
-- Son las unicas claves que esta pagina escribe: cualquier otra se ignora
-- (y el service la rechaza).
--
-- El criterio (medido): son las doce claves que el `options.lua` del usuario
-- escribe Y que LazyVim define con un default CONSTANTE en
-- `~/.local/share/nvim/lazy/LazyVim/lua/lazyvim/config/options.lua`
-- (lineas 61, 78, 85, 88, 90, 96, 97, 98, 102, 104, 109 y 111).
--
-- Quedan FUERA tres claves que el usuario tambien escribe, y no por capricho:
--   * `clipboard` (linea 57): el default de LazyVim es
--     `vim.env.SSH_CONNECTION and "" or "unnamedplus"`, o sea depende del
--     entorno: escribirlo fijo desde el panel rompe el caso SSH;
--   * `timeoutlen` (linea 108): `vim.g.vscode and 1000 or 300`, depende del
--     modo VSCode;
--   * `swapfile`: LazyVim NO lo define (esta en el archivo solo porque el
--     usuario lo puso a false).
--
-- El default NO se hardcodea aca: la pagina muestra el valor del archivo o
-- "(no fijado)" si la clave no esta escrita.
--
--   "bool"   true/false
--   "enum"   uno de `choices`
--   "int"    entero en el rango cerrado [min, max]

M.KEYS = {
	"number",
	"relativenumber",
	"cursorline",
	"ignorecase",
	"smartcase",
	"undofile",
	"splitright",
	"splitbelow",
	"signcolumn",
	"scrolloff",
	"sidescrolloff",
	"updatetime",
}

M.SCHEMA = {
	number = { kind = "bool" },
	relativenumber = { kind = "bool" },
	cursorline = { kind = "bool" },
	ignorecase = { kind = "bool" },
	smartcase = { kind = "bool" },
	undofile = { kind = "bool" },
	splitright = { kind = "bool" },
	splitbelow = { kind = "bool" },
	signcolumn = { kind = "enum", choices = { "yes", "no", "auto" } },
	scrolloff = { kind = "int", min = 0, max = 20 },
	sidescrolloff = { kind = "int", min = 0, max = 20 },
	updatetime = { kind = "int", min = 50, max = 1000 },
}

-- El prefijo de los extras de LazyVim.
M.EXTRA_PREFIX = "lazyvim.plugins.extras."

-- ── helpers ─────────────────────────────────────────────────────────────────

local function trim(text: any): string
	if type(text) ~= "string" then return "" end
	local out = string.match(text, "^%s*(.-)%s*$")
	return out or ""
end

local function str(value: any): string
	if type(value) == "string" then return value end
	if type(value) == "number" or type(value) == "boolean" then return tostring(value) end
	return ""
end

-- El schema de una clave (nil si no es editable).
function M.schemaFor(key: any): any?
	if type(key) ~= "string" then return nil end
	return M.SCHEMA[key]
end

-- Una clave es editable si esta en la allowlist de las doce.
function M.isEditable(key: any): boolean
	if type(key) ~= "string" then return false end
	for _, name in ipairs(M.KEYS) do
		if name == key then return true end
	end
	return false
end

-- ── JSON minimo (con orden) ─────────────────────────────────────────────────
--
-- El modelo NO puede usar `noctalia.json` (el host): es puro. Ademas hace
-- falta conservar el ORDEN de las claves y el formato del archivo, asi que
-- hace falta un parser propio que devuelva las claves en orden.
--
-- Un valor JSON es una tabla con `kind`:
--   { kind = "object", entries = { { key = "extras", value = <valor> }, ... } }
--   { kind = "array",  items = { <valor>, ... } }
--   { kind = "string", value = "texto" }
--   { kind = "number", value = 8 }
--   { kind = "boolean", value = true }
--   { kind = "null" }

local function isSpace(c: string): boolean
	return c == " " or c == "\t" or c == "\n" or c == "\r"
end

local function skipSpace(text: string, i: number): number
	while i <= #text and isSpace(string.sub(text, i, i)) do
		i += 1
	end
	return i
end

local function parseString(text: string, i: number): (any?, number?, string?)
	if string.sub(text, i, i) ~= '"' then return nil, nil, "no es una cadena" end
	local out: { string } = {}
	local j = i + 1
	while j <= #text do
		local c = string.sub(text, j, j)
		if c == '"' then
			return { kind = "string", value = table.concat(out) }, j + 1, nil
		elseif c == "\\" then
			local n = string.sub(text, j + 1, j + 1)
			if n == "n" then
				table.insert(out, "\n")
			elseif n == "t" then
				table.insert(out, "\t")
			elseif n == "r" then
				table.insert(out, "\r")
			elseif n == "b" then
				table.insert(out, "\b")
			elseif n == "f" then
				table.insert(out, "\f")
			elseif n == "u" then
				local hex = string.sub(text, j + 2, j + 5)
				local code = tonumber(hex, 16) or 63
				table.insert(out, utf8.char(code))
				j += 4
			else
				table.insert(out, n)
			end
			j += 2
		else
			table.insert(out, c)
			j += 1
		end
	end
	return nil, nil, "cadena sin cerrar"
end

local function parseValue(text: string, i: number): (any?, number?, string?)
	i = skipSpace(text, i)
	if i > #text then return nil, nil, "archivo truncado" end
	local c = string.sub(text, i, i)
	if c == "{" then return M.parseObject(text, i) end
	if c == "[" then return M.parseArray(text, i) end
	if c == '"' then return parseString(text, i) end
	if string.sub(text, i, i + 3) == "true" then
		return { kind = "boolean", value = true }, i + 4, nil
	end
	if string.sub(text, i, i + 4) == "false" then
		return { kind = "boolean", value = false }, i + 5, nil
	end
	if string.sub(text, i, i + 3) == "null" then
		return { kind = "null" }, i + 4, nil
	end
	local rest = string.sub(text, i)
	local numText = string.match(rest, "^%-?%d+%.?%d*")
	if numText ~= nil and numText ~= "" then
		local number = tonumber(numText)
		if number ~= nil then
			return { kind = "number", value = number }, i + #numText, nil
		end
	end
	return nil, nil, "valor invalido"
end

function M.parseObject(text: string, i: number): (any?, number?, string?)
	local entries: { any } = {}
	local j = skipSpace(text, i + 1)
	if string.sub(text, j, j) == "}" then
		return { kind = "object", entries = entries }, j + 1, nil
	end
	while true do
		j = skipSpace(text, j)
		if string.sub(text, j, j) ~= '"' then return nil, nil, "clave sin comillas" end
		local key, nextKey, errKey = parseString(text, j)
		if key == nil then return nil, nil, errKey end
		j = skipSpace(text, nextKey)
		if string.sub(text, j, j) ~= ":" then return nil, nil, "falta el dos puntos" end
		j = skipSpace(text, j + 1)
		local value, nextValue, errValue = parseValue(text, j)
		if value == nil then return nil, nil, errValue end
		table.insert(entries, { key = key.value, value = value })
		j = skipSpace(text, nextValue)
		local c = string.sub(text, j, j)
		if c == "," then
			j += 1
		elseif c == "}" then
			return { kind = "object", entries = entries }, j + 1, nil
		else
			return nil, nil, "falta la coma o el cierre"
		end
	end
end

function M.parseArray(text: string, i: number): (any?, number?, string?)
	local items: { any } = {}
	local j = skipSpace(text, i + 1)
	if string.sub(text, j, j) == "]" then
		return { kind = "array", items = items }, j + 1, nil
	end
	while true do
		local value, nextValue, errValue = parseValue(text, j)
		if value == nil then return nil, nil, errValue end
		table.insert(items, value)
		j = skipSpace(text, nextValue)
		local c = string.sub(text, j, j)
		if c == "," then
			j += 1
		elseif c == "]" then
			return { kind = "array", items = items }, j + 1, nil
		else
			return nil, nil, "falta la coma o el cierre"
		end
	end
end

-- Parsea un JSON completo. Devuelve `(valor, err)`.
function M.parseJson(text: any): (any?, string?)
	if type(text) ~= "string" or trim(text) == "" then return nil, "archivo vacio" end
	local value, nextIndex, err = parseValue(text, 1)
	if value == nil then return nil, err or "json invalido" end
	local rest = skipSpace(text, nextIndex)
	if rest <= #text then return nil, "sobro contenido al final" end
	return value, nil
end

local function jsonString(text: string): string
	local out = '"'
	for i = 1, #text do
		local c = string.sub(text, i, i)
		if c == '"' then
			out = out .. '\\"'
		elseif c == "\\" then
			out = out .. "\\\\"
		elseif c == "\n" then
			out = out .. "\\n"
		elseif c == "\t" then
			out = out .. "\\t"
		elseif c == "\r" then
			out = out .. "\\r"
		else
			out = out .. c
		end
	end
	return out .. '"'
end

local function serializeValue(value: any, depth: number): string
	local kind = tostring(value.kind or "")
	if kind == "object" then
		local entries = value.entries or {}
		if #entries == 0 then return "{}" end
		local parts: { string } = {}
		for _, entry in ipairs(entries) do
			table.insert(parts, string.rep("  ", depth + 1) .. jsonString(str(entry.key)) .. ": " .. serializeValue(entry.value, depth + 1))
		end
		return "{\n" .. table.concat(parts, ",\n") .. "\n" .. string.rep("  ", depth) .. "}"
	end
	if kind == "array" then
		local items = value.items or {}
		if #items == 0 then return "[]" end
		local parts: { string } = {}
		for _, item in ipairs(items) do
			table.insert(parts, string.rep("  ", depth + 1) .. serializeValue(item, depth + 1))
		end
		return "[\n" .. table.concat(parts, ",\n") .. "\n" .. string.rep("  ", depth) .. "]"
	end
	if kind == "string" then return jsonString(str(value.value)) end
	if kind == "number" then
		local number = tonumber(value.value) or 0
		if number == math.floor(number) then return string.format("%d", number) end
		return tostring(number)
	end
	if kind == "boolean" then
		if value.value == true then return "true" end
		return "false"
	end
	return "null"
end

-- Serializa un valor JSON con el formato del archivo (indent de 2).
function M.serializeJson(value: any): string
	if type(value) ~= "table" then return "{}" end
	return serializeValue(value, 0)
end

-- ── lazyvim.json ───────────────────────────────────────────────────────────

-- El valor de una clave del objeto (nil si no esta).
function M.docField(doc: any, key: string): any?
	if type(doc) ~= "table" or doc.kind ~= "object" then return nil end
	for _, entry in ipairs(doc.entries or {}) do
		if entry.key == key then return entry.value end
	end
	return nil
end

-- El valor de una clave del objeto como numero (nil si no esta o no es).
function M.docNumber(doc: any, key: string): number?
	local field = M.docField(doc, key)
	if type(field) ~= "table" or field.kind ~= "number" then return nil end
	return tonumber(field.value)
end

-- El array `extras` como lista de strings (vacia si no esta).
function M.docExtras(doc: any): { string }
	local out: { string } = {}
	local field = M.docField(doc, "extras")
	if type(field) ~= "table" or field.kind ~= "array" then return out end
	for _, item in ipairs(field.items or {}) do
		if type(item) == "table" and item.kind == "string" then
			table.insert(out, str(item.value))
		end
	end
	return out
end

-- Parsea `lazyvim.json`.
--
-- Devuelve `{ ok, extras, doc, err }`:
--   extras  los ids del array `extras` (en el orden del archivo)
--   doc     el documento JSON completo (con el orden de las claves)
function M.parseLazyvim(text: any): { ok: boolean, extras: { string }, doc: any, err: string? }
	local doc, err = M.parseJson(text)
	if doc == nil then
		return { ok = false, extras = {}, doc = nil, err = err }
	end
	if doc.kind ~= "object" then
		return { ok = false, extras = {}, doc = nil, err = "no es un objeto json" }
	end
	return { ok = true, extras = M.docExtras(doc), doc = doc, err = nil }
end

-- Reemplaza el array `extras` del documento, preservando el resto.
function M.setExtras(doc: any, ids: { string }): any
	if type(doc) ~= "table" or doc.kind ~= "object" then return doc end
	local items: { any } = {}
	for _, id in ipairs(ids) do
		table.insert(items, { kind = "string", value = str(id) })
	end
	local found = false
	for _, entry in ipairs(doc.entries or {}) do
		if entry.key == "extras" then
			entry.value = { kind = "array", items = items }
			found = true
		end
	end
	if not found then
		table.insert(doc.entries, { key = "extras", value = { kind = "array", items = items } })
	end
	return doc
end

-- Activa o desactiva un extra. Devuelve `(doc, changed)`.
--
-- Un id que ya esta activo se quita; uno que no esta se agrega AL FINAL
-- (LazyVim respeta el orden de activacion).
function M.setExtraEnabled(doc: any, id: string, enabled: boolean): (any, boolean)
	if type(doc) ~= "table" or doc.kind ~= "object" then return doc, false end
	local extras = M.docExtras(doc)
	local out: { string } = {}
	local found = false
	for _, current in ipairs(extras) do
		if current == id then
			found = true
		else
			table.insert(out, current)
		end
	end
	if enabled and not found then
		table.insert(out, id)
		M.setExtras(doc, out)
		return doc, true
	end
	if (not enabled) and found then
		M.setExtras(doc, out)
		return doc, true
	end
	return doc, false
end

-- El interruptor de un extra: si esta activo, se desactiva y viceversa.
function M.toggleExtra(doc: any, id: string): (any, boolean)
	local enabled = false
	for _, current in ipairs(M.docExtras(doc)) do
		if current == id then enabled = true end
	end
	return M.setExtraEnabled(doc, id, not enabled)
end

-- Serializa el documento al formato del archivo (sin salto final).
function M.serializeLazyvim(doc: any): string
	return M.serializeJson(doc)
end

-- Un id de extra es valido si esta en la lista de disponibles.
function M.validExtraId(id: any, available: any): boolean
	if type(id) ~= "string" or id == "" then return false end
	if string.sub(id, 1, #M.EXTRA_PREFIX) ~= M.EXTRA_PREFIX then return false end
	if type(available) ~= "table" then return false end
	for _, name in ipairs(available) do
		if str(name) == id then return true end
	end
	return false
end

-- El id de un extra a partir de la ruta del archivo.
--
-- `lang/typescript/tsc.lua` -> `lazyvim.plugins.extras.lang.typescript.tsc`.
--
-- Los `init.lua` siguen la REGLA DE LAZYVIM (medida en
-- `~/.local/share/nvim/lazy/LazyVim/lua/lazyvim/util/extras.lua:68`):
-- `name:sub(#root + 2, -5):gsub("/", "."):gsub("%.init$", "")`, o sea
-- `lang/typescript/init.lua` es el extra `lang.typescript` (y NO
-- `lang.typescript.init`): es el mismo id que el usuario tiene activo en
-- `lazyvim.json`. Por eso los `init.lua` NO se descartan.
function M.extraIdFromPath(root: string, path: string): string?
	if type(root) ~= "string" or type(path) ~= "string" then return nil end
	local prefix = root
	if string.sub(prefix, -1) ~= "/" then prefix = prefix .. "/" end
	if string.sub(path, 1, #prefix) ~= prefix then return nil end
	local rest = string.sub(path, #prefix + 1)
	if string.sub(rest, -4) ~= ".lua" then return nil end
	rest = string.sub(rest, 1, #rest - 4)
	if rest == "" then return nil end
	rest = string.gsub(rest, "/", ".")
	rest = string.gsub(rest, "%.init$", "")
	if rest == "" then return nil end
	return M.EXTRA_PREFIX .. rest
end

-- Los ids de los extras disponibles, a partir de las rutas del directorio.
--
-- Devuelve una lista ORDENADA (por id) y sin repetidos, con el MISMO
-- criterio de nombres que usa LazyVim (`init.lua` -> id del directorio).
function M.listExtras(root: string, paths: any): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	if type(paths) ~= "table" then return out end
	for _, raw in ipairs(paths) do
		local id = M.extraIdFromPath(root, str(raw))
		if id ~= nil and seen[id] == nil then
			seen[id] = true
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- El grupo de un extra ("lang", "editor", "util"...).
function M.groupOf(id: any): string
	local text = str(id)
	if string.sub(text, 1, #M.EXTRA_PREFIX) ~= M.EXTRA_PREFIX then return "" end
	local rest = string.sub(text, #M.EXTRA_PREFIX + 1)
	local group = string.match(rest, "^([^%.]+)") or ""
	return group
end

-- El id corto, sin el prefijo de LazyVim ("lang.go").
function M.shortId(id: any): string
	local text = str(id)
	if string.sub(text, 1, #M.EXTRA_PREFIX) ~= M.EXTRA_PREFIX then return text end
	return string.sub(text, #M.EXTRA_PREFIX + 1)
end

-- ── options.lua ─────────────────────────────────────────────────────────────

-- Separa el valor del comentario final de una linea (`-- texto`).
local function splitComment(text: string): (string, string?)
	local at = string.find(text, "%-%-")
	if at == nil then return text, nil end
	local head = trim(string.sub(text, 1, at - 1))
	local tail = string.sub(text, at + 2)
	return head, tail
end

-- Parsea una linea de `options.lua`.
--
-- Devuelve `(key, rawValue, prefix)` o nil si la linea no es una asignacion
-- de `vim.opt`. Se aceptan las dos formas: `vim.opt.<clave> = valor` y el
-- alias `opt.<clave> = valor` (que es el que usa el archivo real).
local function parseOptionLine(line: string): (string?, string?, string?)
	local clean = trim(line)
	if clean == "" then return nil, nil, nil end
	if string.sub(clean, 1, 1) == "-" then return nil, nil, nil end
	local key, raw = string.match(clean, "^vim%.opt%.([%w_]+)%s*=%s*(.+)$")
	if key ~= nil then return key, raw, "vim.opt." end
	key, raw = string.match(clean, "^opt%.([%w_]+)%s*=%s*(.+)$")
	if key ~= nil then return key, raw, "opt." end
	return nil, nil, nil
end

-- El valor de una linea como tipo de Lua (bool, number o string).
local function literalValue(raw: string): (any, string?)
	local clean = trim(raw)
	if clean == "true" then return true, "true" end
	if clean == "false" then return false, "false" end
	if string.sub(clean, 1, 1) == '"' and string.sub(clean, -1) == '"' and #clean >= 2 then
		return string.sub(clean, 2, #clean - 1), clean
	end
	if string.match(clean, "^%-?%d+$") ~= nil then
		local number = tonumber(clean)
		if number ~= nil then return number, clean end
	end
	return nil, clean
end

-- Parsea el `options.lua` completo.
--
-- Devuelve `{ values = { clave = { value, raw, line, prefix } }, unknownLines = { ... } }`.
-- `values` trae SOLO las claves editables; `unknownLines` trae el resto de las
-- asignaciones (las que la pagina no toca, como `clipboard` o `swapfile`).
function M.parseOptions(text: any): { values: { [string]: any }, unknownLines: { any } }
	local out: { values: { [string]: any }, unknownLines: { any } } = { values = {}, unknownLines = {} }
	if type(text) ~= "string" then return out end
	local number = 0
	for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
		number += 1
		local key, raw, prefix = parseOptionLine(line)
		if key ~= nil then
			local valueText = raw or ""
			local comment: string? = nil
			valueText, comment = splitComment(valueText)
			local value, literal = literalValue(valueText)
			local entry = {
				value = value,
				raw = literal or trim(valueText),
				line = number,
				prefix = prefix or "opt.",
				comment = comment,
			}
			if M.isEditable(key) then
				out.values[key] = entry
			else
				table.insert(out.unknownLines, entry)
			end
		end
	end
	return out
end

-- El valor actual de una clave (nil si el archivo no la tiene).
function M.valueOf(values: any, key: string): any
	if type(values) ~= "table" then return nil end
	local entry = values[key]
	if type(entry) ~= "table" then return nil end
	return entry.value
end

-- El literal de un valor para escribirlo en Lua.
function M.luaLiteral(value: any): string
	if type(value) == "boolean" then
		if value then return "true" end
		return "false"
	end
	if type(value) == "number" then
		if value == math.floor(value) then return string.format("%d", value) end
		return tostring(value)
	end
	local text = str(value)
	return '"' .. string.gsub(text, '"', '\\"') .. '"'
end

-- Valida `key`/`value` contra el schema. Devuelve `(ok, errKey, normalized)`.
--
-- `errKey` es una palabra corta ("key", "value", "range", "choice", "int",
-- "bool") que la pagina traduce.
function M.validateOption(key: any, value: any): (boolean, string?, any?)
	if type(key) ~= "string" or key == "" then return false, "key", nil end
	local schema = M.SCHEMA[key]
	if schema == nil then return false, "key", nil end
	if type(value) == "string" then
		if string.find(value, "\n", 1, true) ~= nil or string.find(value, "\r", 1, true) ~= nil then
			return false, "value", nil
		end
	end
	if schema.kind == "bool" then
		if type(value) == "boolean" then return true, nil, value end
		if value == "true" then return true, nil, true end
		if value == "false" then return true, nil, false end
		return false, "bool", nil
	end
	if schema.kind == "enum" then
		if type(value) ~= "string" then return false, "choice", nil end
		for _, choice in ipairs(schema.choices or {}) do
			if value == choice then return true, nil, value end
		end
		return false, "choice", nil
	end
	if schema.kind == "int" then
		local number = tonumber(value)
		if number == nil then return false, "int", nil end
		if number ~= math.floor(number) then return false, "int", nil end
		if schema.min ~= nil and number < schema.min then return false, "range", nil end
		if schema.max ~= nil and number > schema.max then return false, "range", nil end
		return true, nil, math.floor(number)
	end
	return false, "value", nil
end

-- Edita una clave del `options.lua` linea a linea.
--
-- * si la clave existe, se reemplaza SOLO su valor: se conservan la
--   indentacion, el prefijo (`opt.` o `vim.opt.`), el comentario final y el
--   resto del archivo;
-- * si la clave no existe, se agrega AL FINAL con el prefijo que usa el
--   archivo (el alias `opt.` si hace `local opt = vim.opt`);
-- * si la clave no es editable o el valor no valida, el texto vuelve intacto.
function M.editOption(text: any, key: any, value: any): string
	local source = if type(text) == "string" then text else ""
	if not M.isEditable(key) then return source end
	local ok, _err, normalized = M.validateOption(key, value)
	if not ok then return source end
	local literal = M.luaLiteral(normalized)
	local alias = M.defaultPrefix(source)
	local out: { string } = {}
	local replaced = false
	local hadTrailingNewline = string.sub(source, -1) == "\n"
	for line in string.gmatch(source .. "\n", "([^\n]*)\n") do
		local lineKey, raw, prefix = parseOptionLine(line)
		if lineKey == key and raw ~= nil then
			local indent = string.match(line, "^(%s*)") or ""
			local valueText, comment = splitComment(raw)
			local replacement = indent .. (prefix or alias) .. tostring(key) .. " = " .. literal
			if comment ~= nil then replacement = replacement .. " --" .. comment end
			table.insert(out, replacement)
			replaced = true
		else
			table.insert(out, line)
		end
	end
	if #out > 0 and out[#out] == "" then table.remove(out) end
	if not replaced then
		if #out > 0 then table.insert(out, "") end
		table.insert(out, alias .. tostring(key) .. " = " .. literal)
	end
	local joined = table.concat(out, "\n")
	if hadTrailingNewline and string.sub(joined, -1) ~= "\n" then joined = joined .. "\n" end
	return joined
end

-- El prefijo que se usa al AGREGAR una clave nueva: el alias `opt.` si el
-- archivo hace `local opt = vim.opt`, `vim.opt.` si no.
function M.defaultPrefix(text: any): string
	if type(text) ~= "string" then return "opt." end
	if string.find(text, "local%s+opt%s*=%s*vim%.opt") ~= nil then return "opt." end
	return "vim.opt."
end

-- ── lazy-lock.json y la version de nvim ─────────────────────────────────────

-- Parsea `lazy-lock.json`: devuelve `{ total, lazyvimSha }`.
function M.parseLock(text: any): { total: number, lazyvimSha: string }
	local out: { total: number, lazyvimSha: string } = { total = 0, lazyvimSha = "" }
	local doc, _err = M.parseJson(text)
	if doc == nil or doc.kind ~= "object" then
		return out
	end
	out.total = #(doc.entries or {})
	local field = M.docField(doc, "LazyVim")
	if type(field) == "table" and field.kind == "object" then
		local commit = M.docField(field, "commit")
		if type(commit) == "table" and commit.kind == "string" then
			out.lazyvimSha = str(commit.value)
		end
	end
	return out
end

-- El sha corto de LazyVim (o de cualquier sha).
function M.shortSha(sha: any): string
	local text = str(sha)
	if #text <= 8 then return text end
	return string.sub(text, 1, 8)
end

-- La version de nvim de la salida de `nvim --version`.
--
-- La primera linea es `NVIM v0.13.0`: se devuelve `v0.13.0`.
function M.parseNvimVersion(text: any): string
	if type(text) ~= "string" then return "" end
	for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
		local clean = trim(line)
		if clean ~= "" then
			local version = string.match(clean, "^NVIM%s+(%S+)")
			if version ~= nil then return version end
			return ""
		end
	end
	return ""
end

return M
