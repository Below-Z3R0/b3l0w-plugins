--!strict
-- Catálogo de campos del engine: nombres, tipos y rangos.
--
-- El argv lo arma el backend Go (`b3l0w we apply --opts ...`), así que este
-- módulo ya no construye líneas de comandos: es la única fuente de verdad
-- sobre qué opciones existen y qué valores aceptan. El panel dibuja sus
-- controles desde FIELDS y el store valida contra is_valid, de modo que no hay
-- dos listas de opciones que se desincronicen.

local M = {}

export type FieldKind = "int" | "number" | "enum" | "bool"
export type Value = number | string | boolean
export type Opts = { [string]: Value }
export type Field = {
	key: string,
	kind: FieldKind,
	values: { string }?,
	min: number?,
	max: number?,
}

-- Orden estable: el panel numera los controles con esta lista.
local FIELDS: { Field } = {
	{ key = "fps", kind = "int", min = 1, max = 240 },
	{ key = "scaling", kind = "enum", values = { "default", "fill", "fit", "stretch" } },
	{ key = "clamp", kind = "enum", values = { "clamp", "border", "repeat" } },
	{ key = "layer", kind = "enum", values = { "default", "background", "bottom", "top", "overlay" } },
	{ key = "volume", kind = "number", min = 0, max = 100 },
	{ key = "silent", kind = "bool" },
	{ key = "disable_mouse", kind = "bool" },
	{ key = "disable_parallax", kind = "bool" },
	{ key = "disable_particles", kind = "bool" },
	{ key = "no_audio_processing", kind = "bool" },
	{ key = "no_fullscreen_pause", kind = "bool" },
	{ key = "fullscreen_pause_only_active", kind = "bool" },
	{ key = "noautomute", kind = "bool" },
}

-- Nombres heredados: el plugin viejo llamaba `below` a la capa que el engine
-- llama `bottom`. Se acepta al leer (state.json o requests viejos) pero al
-- backend viaja siempre el token canónico.
local ARG_ALIAS: { [string]: string } = { below = "bottom" }

-- `default` significa "no mandes el campo": es el sentinel del formulario, no
-- un valor del binario (`--clamp` y `--volume` no lo aceptan como texto).
local SKIP_VALUES: { [string]: boolean } = { default = true }

local BY_KEY: { [string]: Field } = {}
for _, field in ipairs(FIELDS) do
	BY_KEY[field.key] = field
end

M.FIELDS = FIELDS
M.ARG_ALIAS = ARG_ALIAS

local function isFinite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

-- Rango cerrado declarado en FIELDS; `min`/`max` ausentes significan sin tope.
local function inRange(field: Field, n: number): boolean
	local lo, hi = field.min, field.max
	if lo ~= nil and n < lo then
		return false
	end
	if hi ~= nil and n > hi then
		return false
	end
	return true
end

function M.is_valid(fieldKey: string, value: any): boolean
	local field = BY_KEY[fieldKey]
	if field == nil then
		return false
	end

	local kind = field.kind
	if kind == "bool" then
		return type(value) == "boolean"
	end

	if kind == "int" or kind == "number" then
		if type(value) ~= "number" then
			return false
		end
		local n = value :: number
		if not isFinite(n) then
			return false
		end
		if kind == "int" and n % 1 ~= 0 then
			return false
		end
		return inRange(field, n)
	end

	if type(value) ~= "string" then
		return false
	end
	for _, allowed in ipairs(field.values or {}) do
		if allowed == value or ARG_ALIAS[value :: string] == allowed then
			return true
		end
	end
	return false
end

-- Valor canónico para el backend: enums con alias resuelto, enteros sin
-- decimales. `nil` cuando el campo no viaja (inválido o sentinel `default`).
function M.canonical(fieldKey: string, value: any): Value?
	if not M.is_valid(fieldKey, value) then
		return nil
	end
	local field = BY_KEY[fieldKey]
	if field.kind == "enum" then
		local text = value :: string
		if SKIP_VALUES[text] == true then
			return nil
		end
		return ARG_ALIAS[text] or text
	end
	if field.kind == "int" then
		return math.floor(value :: number)
	end
	return value
end

local function pick(source: Opts?, key: string): Value?
	if type(source) ~= "table" then
		return nil
	end
	return source[key]
end

-- Merge campo por campo: el override gana cuando trae el campo, si no manda el
-- default global, y lo que no pase validación se descarta en vez de llegar al
-- backend. El resultado ya viene canónico y sin sentinels.
function M.resolve(defaults: Opts?, override: Opts?): Opts
	local merged: Opts = {}
	for _, field in ipairs(FIELDS) do
		local value = pick(override, field.key)
		if value == nil then
			value = pick(defaults, field.key)
		end
		if value ~= nil then
			local canonical = M.canonical(field.key, value)
			if canonical ~= nil then
				merged[field.key] = canonical
			end
		end
	end
	return merged
end

return M
