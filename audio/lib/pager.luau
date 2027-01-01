--!strict
-- Paginación pura: empaqueta filas en páginas POR ALTO MEDIDO.
--
-- El host no recorta los hijos de un `ui.scroll`: una lista que excede el
-- viewport se pinta completa sobre el pie y el scroll deja de servir. Por eso
-- las listas del panel se paginan: se reparte el alto disponible en bloques
-- y se dibuja una sola página.
--
-- Es un módulo puro (sin host): se testea en `tests/pure_spec.luau`.

local M = {}

-- Empaqueta entradas `{ node, height }` en páginas que entren en `limit`.
--
-- `limit` es el alto disponible (px). `gap` es el espacio entre filas: se
-- cuenta una vez por entrada, menos la primera de la página. Una entrada que
-- sola no entra igual abre la página: partirla en dos dejaría media card.
--
-- Devuelve una lista de páginas; cada página es la lista de NODES.
function M.pack(entries: { { node: any, height: number } }, limit: number, gap: number): { { any } }
	local pages: { { any } } = {}
	local current: { any } = {}
	local used = 0
	local maxH = limit
	if not (maxH > 0) then
		maxH = 1
	end
	local step = gap
	if not (step >= 0) then
		step = 0
	end
	for _, entry in ipairs(entries) do
		local height = tonumber(entry.height) or 0
		if not (height >= 0) then
			height = 0
		end
		local cost = height
		if #current > 0 then
			cost = cost + step
		end
		if #current > 0 and used + cost > maxH then
			table.insert(pages, current)
			current = {}
			used = height
			table.insert(current, entry.node)
		else
			used = used + cost
			table.insert(current, entry.node)
		end
	end
	if #current > 0 then
		table.insert(pages, current)
	end
	if #pages == 0 then
		table.insert(pages, {})
	end
	return pages
end

-- La página válida: `page` cae al rango [1, total].
function M.clamp(page: number, total: number): number
	if total < 1 then
		return 1
	end
	local value = tonumber(page) or 1
	if value ~= value then
		value = 1
	end
	value = math.floor(value)
	if value < 1 then
		return 1
	end
	if value > total then
		return total
	end
	return value
end

-- Cuántas páginas tiene una lista de `count` entradas a `perPage` por página.
function M.pages(count: number, perPage: number): number
	if perPage < 1 then
		perPage = 1
	end
	local total = math.ceil(count / perPage)
	if total < 1 then
		return 1
	end
	return total
end

return M
