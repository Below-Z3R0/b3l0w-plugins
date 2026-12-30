--!strict
-- Teclado de Umbriel (P9a): modelo PURO de las ocho claves de
-- `input.keyboard` y del catalogo real de XKB.
--
-- H-08 (P13b): `input.keyboard.layout` es un string SIMPLE y el compositor
-- aplica SOLO el primero de una lista: un CSV ("latam,gb") se pierde en
-- silencio. Por eso el layout se escribe con UN id y la variante (de ese
-- layout) va a `input.keyboard.variant`. `splitCsv` queda para LEER una
-- config vieja en CSV: se normaliza al primero y se avisa que habia mas de
-- uno.
--
-- Modulo puro: no habla con el host, no ejecuta nada. Recibe el texto de
-- `/usr/share/X11/xkb/rules/evdev.lst` y devuelve el catalogo; recibe el
-- valor de una clave y decide si se puede escribir.
--
-- Formato real medido de `evdev.lst` (Xorg 1.2.1, 4 secciones):
--
--     ! model
--     pc86            Generic 86-key PC
--       pc101         Generic 101-key PC
--     ! layout
--     al              Albanian
--       et            Amharic
--     ! variant
--     plisi           al: Albanian (Plisi)
--     ! option
--     grp                  Switching to another layout
--       grp:switch           Right Alt (while pressed)
--
-- Reglas del parseo:
--   * una linea `! <seccion>` abre la seccion;
--   * dentro de una seccion la PRIMERA entrada va en la columna 0 y las
--     siguientes van indentadas con dos espacios: no hace falta contar
--     sangrias, alcanza con que la linea empiece con un espacio;
--   * `layout`, `option` y `model` son `<id>  <descripcion>`;
--   * `variant` es `<id>  <layout>: <descripcion>` (una variante por layout).
--
-- El catalogo NO se inventa: sale del archivo del sistema. Si el archivo no
-- esta, el modelo devuelve un catalogo vacio y la pagina avisa.
--
-- El parseo es POR TRAMOS (`M.parseChunk`): el callback de `runAsync` del
-- host tiene ~1 ms de CPU (medido) y el archivo tiene ~1030 lineas, asi que
-- el service reparte el trabajo entre ticks (mismo patron que el picker de
-- acciones de B4c).

local M = {}

-- Las ocho claves de `input.keyboard` que edita la pagina, en el orden en que
-- aparecen en la UI.
M.KEYS = {
	"layout",
	"variant",
	"options",
	"model",
	"repeat_rate",
	"repeat_delay",
	"numlock_toggle",
	"track_layout",
}

-- Rango de los dos sliders (medido en el schema de Umbriel 1.1.0).
M.RANGES = {
	repeat_rate = { min = 0, max = 1000 },
	repeat_delay = { min = 0, max = 10000 },
}

-- Valores de `track_layout` (enum del schema).
M.TRACK = { global = true, window = true }

-- Valor que significa "sin valor" segun la clave: vacio para las de texto y
-- el valor por defecto del schema para las demas.
M.EMPTY = {
	layout = "",
	variant = "",
	options = "",
	model = "",
	repeat_rate = 25,
	repeat_delay = 600,
	numlock_toggle = false,
	track_layout = "global",
}

local function trim(text: any): string
	if type(text) ~= "string" then return "" end
	local out = string.match(text, "^%s*(.-)%s*$")
	return out or ""
end

-- ── texto ───────────────────────────────────────────────────────────────────

-- Parte una lista separada por coma (el formato de `layout`, `variant` y
-- `options` de Umbriel). Los espacios sobrantes se van; las entradas vacias
-- se descartan.
function M.splitCsv(text: any): { string }
	local out: { string } = {}
	if type(text) ~= "string" then return out end
	for piece in string.gmatch(text, "[^,]+") do
		local value = trim(piece)
		if value ~= "" then table.insert(out, value) end
	end
	return out
end

-- Junta una lista en el formato de Umbriel (coma, sin espacios).
function M.joinCsv(list: any): string
	local out: { string } = {}
	if type(list) ~= "table" then return "" end
	for _, value in ipairs(list) do
		local text = trim(value)
		if text ~= "" then table.insert(out, text) end
	end
	return table.concat(out, ",")
end

-- El PRIMER id de un texto: normaliza una config vieja en CSV al valor que
-- el compositor aplica de verdad (H-08).
function M.singleId(text: any): string
	local list = M.splitCsv(text)
	return list[1] or ""
end

-- Los ids que sobran de un texto en CSV: lo que se descarta al guardar
-- (H-08). Vacio cuando el valor ya es uno solo.
function M.extraIds(text: any): { string }
	local out: { string } = {}
	local list = M.splitCsv(text)
	for index = 2, #list do
		table.insert(out, list[index])
	end
	return out
end

-- Separa el texto en lineas (para los tests y para el parseo sin tramos).
function M.lines(text: any): { string }
	local out: { string } = {}
	if type(text) ~= "string" then return out end
	local body = string.gsub(text, "\r\n", "\n")
	body = string.gsub(body, "\n+$", "")
	if body == "" then return out end
	for line in string.gmatch(body .. "\n", "([^\n]*)\n") do
		table.insert(out, line)
	end
	return out
end

-- ── catalogo de XKB ─────────────────────────────────────────────────────────

-- Estado del parseo: la seccion abierta y las cuatro listas.
function M.newState(): any
	return {
		section = "",
		models = {},
		layouts = {},
		variants = {},
		options = {},
		variantsByLayout = {},
	}
end

-- Una entrada `<id>  <cola>`: el id es el primer token sin espacios.
local function entryOf(line: string): any
	local body = trim(line)
	if body == "" then return nil end
	local id, tail = string.match(body, "^(%S+)%s+(.*)$")
	if id == nil or id == "" then return nil end
	return id, trim(tail)
end

-- Parsea como maximo `budget` lineas del texto a partir de la posicion
-- `pos` y devuelve el estado con la posicion nueva y el flag `done`.
-- El estado se muta: el service lo conserva entre ticks.
function M.parseChunk(text: any, pos: number, budget: number, state: any): any
	if type(state) ~= "table" then state = M.newState() end
	if type(text) ~= "string" then
		return { pos = 1, done = true, state = state }
	end
	local at = math.max(1, tonumber(pos) or 1)
	local count = 0
	local limit = math.max(1, tonumber(budget) or 1)
	while count < limit do
		local newline = string.find(text, "\n", at, true)
		local line: string
		local nextPos: number
		if newline == nil then
			line = string.sub(text, at)
			nextPos = #text + 1
		else
			line = string.sub(text, at, newline - 1)
			nextPos = newline + 1
		end
		at = nextPos
		count += 1
		if string.sub(line, 1, 1) == "!" then
			state.section = trim(string.sub(line, 2))
		elseif state.section ~= "" then
			local id, tail = entryOf(line)
			if id ~= nil then
				local section = state.section
				if section == "model" then
					table.insert(state.models, { id = id, desc = tail })
				elseif section == "layout" then
					table.insert(state.layouts, { id = id, desc = tail })
				elseif section == "option" then
					table.insert(state.options, { id = id, desc = tail })
				elseif section == "variant" then
					-- `<layout>: <descripcion>`: el prefijo del layout nunca
					-- lleva dos puntos, asi que el primero es el corte.
					local layout, desc = string.match(tail, "^([^:]+):%s*(.*)$")
					if layout == nil then
						layout = ""
						desc = tail
					end
					layout = trim(layout)
					table.insert(state.variants, { id = id, layout = layout, desc = trim(desc) })
					local bucket = state.variantsByLayout[layout]
					if bucket == nil then
						bucket = {}
						state.variantsByLayout[layout] = bucket
					end
					table.insert(bucket, { id = id, desc = trim(desc) })
				end
			end
		end
		if newline == nil then
			return { pos = at, done = true, state = state }
		end
	end
	return { pos = at, done = false, state = state }
end

-- Parsea el archivo entero (comodo para los tests; el service usa el
-- parseo por tramos).
function M.parseEvdevLst(text: any): any
	local state = M.newState()
	local pos = 1
	local done = false
	while not done do
		local chunk = M.parseChunk(text, pos, 400, state)
		state = chunk.state
		pos = chunk.pos
		done = chunk.done
	end
	return {
		models = state.models,
		layouts = state.layouts,
		variants = state.variants,
		options = state.options,
		variantsByLayout = state.variantsByLayout,
	}
end

-- Un item del catalogo: el primero que coincide con el id.
function M.find(list: any, id: string): any?
	if type(list) ~= "table" then return nil end
	for _, item in ipairs(list) do
		if item.id == id then return item end
	end
	return nil
end

-- Descripcion legible de un id de layout (o el id si no esta en el catalogo).
function M.describeLayout(id: any, catalog: any): string
	local text = trim(id)
	if text == "" then return "" end
	local item = M.find(catalog and catalog.layouts or {}, text)
	if item == nil then return text end
	if item.desc == "" then return text end
	return text .. " — " .. item.desc
end

-- Id del layout cuya descripcion coincide con `name`: el compositor devuelve
-- NOMBRES (`umbriel keyboard-layouts`), no ids.
function M.idByDescription(name: any, catalog: any): string
	local text = trim(name)
	if text == "" then return "" end
	for _, item in ipairs(catalog and catalog.layouts or {}) do
		if item.desc == text then return item.id end
	end
	return ""
end

-- Las variantes de un layout: la pagina las ofrece en un select.
function M.variantsFor(catalog: any, layout: any): { any }
	local out: { any } = {}
	local id = trim(layout)
	if id == "" then return out end
	local bucket = catalog and catalog.variantsByLayout or {}
	for _, item in ipairs(bucket[id] or {}) do
		table.insert(out, item)
	end
	return out
end

-- ── layouts activos ─────────────────────────────────────────────────────────

-- Parsea la salida de `umbriel keyboard-layouts` (medida):
--
--     * Spanish (Latin American)
--
-- El `*` marca el layout activo. El compositor devuelve NOMBRES, no ids: el
-- id se conoce aparte (`umbriel config get input.keyboard.layout`).
-- Devuelve { names = { ... }, active = <indice 1-based o nil>, count = n }.
function M.parseLayouts(text: any): any
	local out: any = { names = {}, active = nil, count = 0 }
	if type(text) ~= "string" then return out end
	for _, line in ipairs(M.lines(text)) do
		local body = trim(line)
		if body ~= "" then
			local active = false
			if string.sub(body, 1, 1) == "*" then
				active = true
				body = trim(string.sub(body, 2))
			end
			if body ~= "" then
				table.insert(out.names, body)
				out.count = #out.names
				if active and out.active == nil then out.active = #out.names end
			end
		end
	end
	return out
end

-- ── validacion ─────────────────────────────────────────────────────────────

-- Convierte el texto de un control al valor que se escribe (tipos del
-- schema: int, bool, string).
function M.parseValue(key: string, raw: any): any
	if key == "repeat_rate" or key == "repeat_delay" then
		-- No se redondea: la validacion tiene que poder rechazar un valor
		-- que no es entero (el schema pide `int`).
		return tonumber(raw)
	end
	if key == "numlock_toggle" then
		if type(raw) == "boolean" then return raw end
		return raw == "true"
	end
	return trim(raw)
end

-- Valida un valor contra el catalogo y el rango de la clave.
-- `context` puede traer el layout configurado (`layout`): las variantes se
-- validan por POSICION (una variante por layout, en el mismo orden).
-- Devuelve `{ ok = true }` o `{ ok = false, reason = "<motivo>" }`.
function M.validateField(key: string, raw: any, catalog: any, context: any?): any
	local value = M.parseValue(key, raw)
	if value == nil then
		return { ok = false, reason = "value" }
	end
	local ctx = context or {}
	if key == "layout" then
		local list = M.splitCsv(value)
		-- H-08: el compositor aplica solo el primero de una lista: un CSV
		-- se pierde en silencio, asi que no se acepta.
		if #list > 1 then return { ok = false, reason = "layout-csv" } end
		if #list == 0 then return { ok = true } end
		local id = list[1]
		if M.find(catalog and catalog.layouts or {}, id) == nil then
			return { ok = false, reason = "layout:" .. id }
		end
		return { ok = true }
	end
	if key == "variant" then
		local list = M.splitCsv(value)
		-- H-08: la variante va con el layout (que es uno solo): un CSV
		-- tambien se perderia en silencio.
		if #list > 1 then return { ok = false, reason = "variant-csv" } end
		if #list == 0 then return { ok = true } end
		local id = list[1]
		if id == "" then return { ok = true } end
		-- El layout de contexto puede venir de una config vieja en CSV: se
		-- normaliza al primero (el que aplica el compositor).
		local layout = M.singleId(ctx.layout or "")
		if layout == "" then
			return { ok = false, reason = "variant-extra:" .. id }
		end
		local bucket = catalog and catalog.variantsByLayout or {}
		local known = false
		for _, item in ipairs(bucket[layout] or {}) do
			if item.id == id then known = true break end
		end
		if not known then
			return { ok = false, reason = "variant:" .. layout .. ":" .. id }
		end
		return { ok = true }
	end
	if key == "options" then
		local list = M.splitCsv(value)
		for _, id in ipairs(list) do
			if M.find(catalog and catalog.options or {}, id) == nil then
				return { ok = false, reason = "option:" .. id }
			end
		end
		return { ok = true }
	end
	if key == "model" then
		if value == "" then return { ok = true } end
		if M.find(catalog and catalog.models or {}, value) == nil then
			return { ok = false, reason = "model:" .. value }
		end
		return { ok = true }
	end
	if key == "repeat_rate" or key == "repeat_delay" then
		local range = M.RANGES[key]
		if value % 1 ~= 0 then
			return { ok = false, reason = "int" }
		end
		if value < range.min or value > range.max then
			return { ok = false, reason = "range" }
		end
		return { ok = true }
	end
	if key == "numlock_toggle" then
		-- El schema pide `bool`: un texto que no sea "true"/"false" no es un
		-- booleano y se rechaza (no se lo inventa).
		if type(raw) == "string" and raw ~= "true" and raw ~= "false" then
			return { ok = false, reason = "bool" }
		end
		if type(value) ~= "boolean" then
			return { ok = false, reason = "bool" }
		end
		return { ok = true }
	end
	if key == "track_layout" then
		if not M.TRACK[value] then
			return { ok = false, reason = "track:" .. tostring(value) }
		end
		return { ok = true }
	end
	return { ok = false, reason = "unknown:" .. key }
end

-- ── busqueda del picker ────────────────────────────────────────────────────

-- Filtra una lista del catalogo por id o descripcion (case-insensitive).
-- Varios terminos se piden todos.
function M.filter(list: any, query: any): { any }
	local out: { any } = {}
	if type(list) ~= "table" then return out end
	local needle = string.lower(trim(query))
	local terms: { string } = {}
	for term in string.gmatch(needle, "%S+") do
		table.insert(terms, term)
	end
	if #terms == 0 then
		for _, item in ipairs(list) do table.insert(out, item) end
		return out
	end
	for _, item in ipairs(list) do
		local haystack = string.lower(tostring(item.id or "") .. " " .. tostring(item.desc or ""))
		local hit = true
		for _, term in ipairs(terms) do
			if string.find(haystack, term, 1, true) == nil then
				hit = false
				break
			end
		end
		if hit then table.insert(out, item) end
	end
	return out
end

-- Siguiente indice dentro de `[1, total]` con vuelta (el picker de la
-- pagina de Teclado lo usa para las flechas).
function M.step(index: any, total: number, delta: number): number
	if total <= 0 then return 0 end
	local current = tonumber(index)
	if current == nil or current < 1 or current > total then current = 1 end
	local next = current + delta
	if next < 1 then next = total end
	if next > total then next = 1 end
	return next
end

-- Agrega o quita un id de una lista de opciones (multiselect).
function M.toggleOption(list: any, id: string): { string }
	local out: { string } = {}
	local found = false
	for _, value in ipairs(type(list) == "table" and list or {}) do
		if value == id then
			found = true
		else
			table.insert(out, value)
		end
	end
	if not found then table.insert(out, id) end
	return out
end

-- ── layout y variante: UN id cada uno (H-08) ───────────────────────────────
--
-- `input.keyboard.layout` es un string SIMPLE y el compositor aplica SOLO el
-- primero de una lista: un CSV ("latam,gb") se pierde en silencio (medido:
-- `umbriel config get input.keyboard.layout` -> `latam`). Por eso el layout
-- se escribe con UN id y la variante (de ese layout) va a
-- `input.keyboard.variant`. `options` SI es una lista: sus ids se siguen
-- escribiendo en CSV.

-- La variante que corresponde a un layout: vacia si no existe en el catalogo
-- (una variante de `latam` no aplica a un layout `us`).
function M.variantFor(layout: any, variant: any, catalog: any): string
	local lay = M.singleId(layout)
	local id = M.singleId(variant)
	if lay == "" or id == "" then return "" end
	local bucket = catalog and catalog.variantsByLayout or {}
	for _, item in ipairs(bucket[lay] or {}) do
		if item.id == id then return id end
	end
	return ""
end

return M
