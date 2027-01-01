--!nonstrict
-- La vista de ENTRADAS: las cards de los sources.
--
-- No lanza procesos ni lee archivos: sólo manda `send(action, payload)` con el
-- estado que publica el service.

local device = require("./device.luau")

local M = {}

-- La vista: las cards de las entradas.
function M.build(ctx: any): { nodes: { any }, height: number }
	local rows = ctx.data.sources or {}
	if #rows == 0 then
		return {
			nodes = { ctx.ui.listEmpty(ctx, ctx.tr("panel.no_inputs"), ctx.tr("panel.bt_none_hint")) },
			height = ctx.stateHeight,
		}
	end

	-- Las cards se PAGINAN por alto medido (el host no recorta un scroll).
	local entries: { { node: any, height: number } } = {}
	for index, row in ipairs(rows) do
		table.insert(entries, { node = device.card(ctx, row, index), height = device.cardHeight(ctx, row) })
	end
	local filas, pager = ctx.ui.paged(ctx, entries, 0)
	if pager ~= nil then
		table.insert(filas, pager)
	end

	return { nodes = filas, height = 0 }
end

return M
