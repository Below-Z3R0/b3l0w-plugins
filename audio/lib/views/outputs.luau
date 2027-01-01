--!nonstrict
-- La vista de SALIDAS: las cards de los sinks.
--
-- No lanza procesos ni lee archivos: sólo manda `send(action, payload)` con el
-- estado que publica el service. La barra de perfiles de audio vive en el
-- chrome de la pantalla (`lib/screen.luau`): es un control global, no de la
-- lista.

local device = require("./device.luau")

local M = {}

-- ¿Hay algún bluetooth entre las salidas? Sin él no hay códecs que ofrecer.
local function hasBluetooth(rows: any): boolean
	for _, row in ipairs(rows) do
		if row.bluetooth == true then
			return true
		end
	end
	return false
end

-- El aviso de bluetooth: se dice, en vez de dejar la sección vacía como si
-- fuera un bug.
local function btNotice(ctx: any): any
	local tokens = ctx.tokens
	local theme = ctx.theme
	local hint = if ctx.data.btConnected == true
		then ctx.tr("panel.bt_no_codec")
		else ctx.tr("panel.bt_none_hint")
	return ui.row({
		gap = tokens.gap.row,
		padding = ctx.densityPad,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.35),
		radius = tokens.radius.sm,
		border = theme.alpha("outline_variant", 0.55),
		borderWidth = 1,
	}, {
		ui.glyph({ name = "bluetooth-off", size = tokens.icon.sm, color = theme.dim() }),
		ui.column({ gap = tokens.space.xxs, flexGrow = 1 }, {
			ui.label({ text = ctx.tr("panel.bt_none"), fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
			ui.label({ text = hint, fontSize = tokens.font.micro, color = theme.dim(), maxLines = 1 }),
		}),
	})
end

-- La vista: las cards de las salidas.
function M.build(ctx: any): { nodes: { any }, height: number }
	local rows = ctx.data.sinks or {}
	if #rows == 0 then
		return {
			nodes = { ctx.ui.listEmpty(ctx, ctx.tr("panel.no_outputs"), ctx.tr("panel.bt_none_hint")) },
			height = ctx.stateHeight,
		}
	end

	-- La barra de perfiles (música/telefonía/Hi-Res) es global, pero vive en
	-- Salidas porque es donde están los sinks que la aplican.
	local nodes: { any } = {}
	local reserved = 0
	local bar = device.profileBar(ctx)
	if bar ~= nil then
		table.insert(nodes, bar)
		reserved = reserved + ctx.size.cardHeight({ density = ctx.density }) + ctx.gap
	end
	if not hasBluetooth(rows) then
		table.insert(nodes, btNotice(ctx))
		reserved = reserved + ctx.size.cardHeight({ density = ctx.density }) + ctx.gap
	end

	-- Las cards se PAGINAN por alto medido: el host no recorta el contenido
	-- de un scroll, así que una lista larga se dibujaría sobre el pie.
	local entries: { { node: any, height: number } } = {}
	for index, row in ipairs(rows) do
		table.insert(entries, { node = device.card(ctx, row, index), height = device.cardHeight(ctx, row) })
	end
	local filas, pager = ctx.ui.paged(ctx, entries, reserved)
	for _, node in ipairs(filas) do
		table.insert(nodes, node)
	end
	if pager ~= nil then
		table.insert(nodes, pager)
	end

	return { nodes = nodes, height = reserved }
end

return M
