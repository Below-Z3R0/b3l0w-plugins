--!strict
-- Indice del schema de Umbriel: agrupa, filtra, formatea y resuelve defaults.
--
-- Modulo PURO: no toca `ui`, `noctalia` ni el host. Recibe el snapshot que
-- publica el backend (`b3l0w settings umbriel snapshot`) y el schema
-- (`b3l0w settings umbriel schema`) y devuelve todo lo que la pagina necesita.
--
-- Sin claves de Umbriel hardcodeadas: los dominios, las filas y los rangos
-- salen del snapshot/schema. `window_rule[]` es un dominio propio porque el
-- sufijo `[]` marca una plantilla de array (un escalar que no se puede escribir
-- suelto), no la clave de un elemento concreto.

local arrays = require("./array.luau")
local help = require("./help.luau")
local labels = require("./labels.luau")
local taxonomy = require("./taxonomy.luau")

local M = {}

local MODES = { all = true, modified = true, orphan = true }

function M.modes(): { string }
	return { "all", "modified", "orphan" }
end

function M.clampMode(mode: string?): string
	if type(mode) == "string" and MODES[mode] then return mode end
	return "all"
end

-- Primer segmento de la clave: `appearance.blur.enabled` -> `appearance`.
function M.domainOf(key: string): string
	local dot = string.find(key, ".", 1, true)
	if dot == nil then return key end
	return string.sub(key, 1, dot - 1)
end

-- Clave de i18n del dominio: `window_rule[]` -> `umbriel.domain.window_rule`.
-- El id se usa tal cual cuando la traduccion no existe (fallback del label).
function M.domainLabelKey(domain: string): string
	return labels.domainKey(domain)
end

-- Subgrupo padre de la clave (sin dominio): `animation.border.curve` ->
-- `animation.border`; `colors.accent_primary` -> ""; la usan la pagina para
-- agrupar y la busqueda para el nombre legible.
function M.groupOf(key: string): string
	local dot = string.match(key, "^(.*)%.[^%.]+$")
	if dot == nil then return "" end
	if string.find(dot, ".", 1, true) == nil then return "" end
	return dot
end

-- Una clave con `[` es una plantilla de array: se muestra, no se escribe.
function M.isTemplate(key: string): boolean
	return string.find(key, "[", 1, true) ~= nil
end

function M.isModified(row: any): boolean
	return row.source ~= nil and row.source ~= "default"
end

-- H-04: una fila de lista (`string_array`/`float_array`) se compara por
-- CONTENIDO: dos tablas con los mismos elementos son el mismo valor, aunque
-- sean tablas distintas. La identidad de la tabla no cuenta.
function M.arrayEquals(a: any, b: any): boolean
	return arrays.equals(a, b)
end

-- La fila es de tipo lista? Lo unico que el backend publica como lista
-- simple son `string_array` y `float_array`.
function M.isArrayRow(row: any): boolean
	return arrays.isArrayType(row.type)
end

-- `schema.options` -> mapa por path. Un schema ausente o roto no rompe la
-- pagina: se pierden los rangos y los controles caen a input numerico.
function M.schemaMap(schema: any): { [string]: any }
	local out: { [string]: any } = {}
	if type(schema) ~= "table" or type(schema.options) ~= "table" then return out end
	for _, option in ipairs(schema.options) do
		if type(option) == "table" and type(option.path) == "string" then
			out[option.path] = option
		end
	end
	return out
end

local function formatNumber(value: number): string
	-- Luau no tiene `math.type`: un valor sin decimales se imprime como entero
	-- y el resto con 4 cifras significativas (0.30000001 -> 0.3).
	if value % 1 == 0 and math.abs(value) < 1e15 then
		return string.format("%.0f", value)
	end
	return string.format("%.4g", value)
end

-- Texto de un valor para el label del control. `nil` es una clave valida sin
-- valor en disco (el backend omite `default` en ese caso). Una lista se
-- muestra como su JSON (`["a","b"]`).
function M.format(value: any): string
	local kind = type(value)
	if kind == "boolean" then
		if value then return "true" end
		return "false"
	end
	if kind == "number" then return formatNumber(value) end
	if kind == "string" then return value end
	if kind == "table" then return arrays.encode(value) end
	return "—"
end

-- Agrupa el snapshot en dominios ordenados. Cada fila lleva el rango del
-- schema cuando existe (min/max alimentan el slider).
function M.build(snapshot: any, schemaDoc: any?): any
	local empty = { order = {}, domains = {}, total = 0, revision = "" }
	if type(snapshot) ~= "table" or type(snapshot.values) ~= "table" then return empty end
	local options = M.schemaMap(schemaDoc)
	local keyset: { string } = {}
	for key in pairs(snapshot.values) do table.insert(keyset, key) end
	-- Orden estable por clave: la lista no depende del orden de `pairs`.
	table.sort(keyset)
	local domains: { [string]: any } = {}
	local order: { string } = {}
	local total = 0
	for _, key in ipairs(keyset) do
		local raw = snapshot.values[key]
		if type(raw) == "table" then
			local option = options[key] or {}
			local domain = M.domainOf(key)
			local values: { string }? = nil
			if type(option.values) == "table" then
				values = {}
				for _, entry in ipairs(option.values) do table.insert(values, tostring(entry)) end
			end
			local row = {
				key = key,
				type = tostring(option.type or raw.type or "string"),
				value = raw.value,
				default = if raw.default ~= nil then raw.default else option.default,
				source = tostring(raw.source or "default"),
				orphan = raw.orphan == true,
				template = M.isTemplate(key),
				min = option.min,
				max = option.max,
				format = option.format,
				values = values,
				group = M.groupOf(key),
			}
			local bucket = domains[domain]
			if bucket == nil then
				bucket = { id = domain, rows = {}, count = 0, groups = {} }
				domains[domain] = bucket
			end
			table.insert(bucket.rows, row)
			bucket.count += 1
			total += 1
		end
	end
	-- Orden de dominios: el de la taxonomia primero; los que no esten en la
	-- tabla (Umbriel nuevo o el fixture de los tests) van al final, por id.
	local known: { [string]: boolean } = {}
	for _, domain in ipairs(taxonomy.domainOrder()) do
		if domains[domain] ~= nil then
			table.insert(order, domain)
			known[domain] = true
		end
	end
	local extra: { string } = {}
	for domain in pairs(domains) do
		if not known[domain] then
			table.insert(extra, domain)
		end
	end
	table.sort(extra)
	for _, domain in ipairs(extra) do
		table.insert(order, domain)
	end
	-- Filas: subgrupo curado y, dentro del subgrupo, clave.
	for _, domain in ipairs(order) do
		local bucket = domains[domain]
		bucket.rows = taxonomy.sortRows(domain, bucket.rows)
		local groups: { string } = {}
		for _, row in ipairs(bucket.rows) do
			if row.group ~= "" and groups[#groups] ~= row.group then
				table.insert(groups, row.group)
			end
		end
		bucket.groups = groups
	end
	return {
		order = order,
		domains = domains,
		total = total,
		revision = tostring(snapshot.revision or ""),
	}
end

-- Set de claves validas: el service valida todo `req.key` contra esto antes de
-- escribir. Nunca se escribe una clave que el snapshot no publico.
function M.keySet(snapshot: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(snapshot) ~= "table" or type(snapshot.values) ~= "table" then return out end
	for key in pairs(snapshot.values) do out[key] = true end
	return out
end

-- Defaults por clave: el reset del panel se resuelve en el service con esto,
-- no con un valor que mande el panel.
function M.defaults(snapshot: any): { [string]: any }
	local out: { [string]: any } = {}
	if type(snapshot) ~= "table" or type(snapshot.values) ~= "table" then return out end
	for key, raw in pairs(snapshot.values) do
		if type(raw) == "table" and raw.default ~= nil then out[key] = raw.default end
	end
	return out
end

-- Texto buscable de una fila: la clave cruda, la etiqueta y el subgrupo en los
-- dos idiomas, y la descripcion. Se arma una vez por fila en el indice.
local function haystack(row: any): string
	if type(row.search) == "string" then return row.search end
	local key = tostring(row.key or "")
	local bits: { string } = {
		key,
		labels.label(key, "es"),
		labels.label(key, "en"),
		labels.group(key, "es") or "",
		labels.group(key, "en") or "",
		help.describe(key, "es") or "",
		help.describe(key, "en") or "",
	}
	row.search = string.lower(table.concat(bits, " "))
	return row.search
end

-- Búsqueda case-insensitive sobre la clave y la etiqueta descriptiva (es/en)
-- y filtro por estado. Varios terminos se piden todos. Una plantilla nunca es
-- "modificada": su valor no se escribe desde el panel.
function M.matches(row: any, query: string?, mode: string?): boolean
	if mode == "modified" and not M.isModified(row) then return false end
	if mode == "orphan" and not row.orphan then return false end
	if type(query) == "string" and query ~= "" then
		local text = haystack(row)
		local terms = 0
		for term in string.gmatch(string.lower(query), "%S+") do
			terms += 1
			if string.find(text, term, 1, true) == nil then return false end
		end
		if terms == 0 then return false end
	end
	return true
end

-- Indice filtrado: dominios con al menos una fila y counts ya calculados para
-- la barra lateral. El llamador elige el dominio activo de `order`.
function M.view(index: any, query: string?, mode: string?): any
	local out = { order = {}, domains = {}, total = 0 }
	if type(index) ~= "table" or type(index.order) ~= "table" then return out end
	for _, domain in ipairs(index.order) do
		local bucket = index.domains[domain]
		if type(bucket) == "table" then
			local rows: { any } = {}
			for _, row in ipairs(bucket.rows) do
				if M.matches(row, query, mode) then table.insert(rows, row) end
			end
			if #rows > 0 then
				table.insert(out.order, domain)
				out.domains[domain] = { id = domain, rows = rows, count = #rows }
				out.total += #rows
			end
		end
	end
	return out
end

return M
