--!nonstrict
-- Vista grilla: columnas fijas calculadas desde el ancho real del panel, scroll
-- vertical con alto numérico dentro de un panel `height="content"` y ventana de
-- tarjetas para no dibujar miles de golpe.

local M = {}

local PAD_H = 16
local GRID_PAD_H = 8
local TILE_GAP = 4
local PANEL_MAX_H = 920
local COLUMNS_MIN = 2
local COLUMNS_MAX = 8

-- Columnas y ancho de celda salen de la MISMA cuenta: si el ancho fijo
-- recalculaba columnas y el dibujo usaba otras, la fila dejaba huecos.
function M.geometry(ctx: any): (number, number)
	local content = ctx.width - 2 * PAD_H
	local fixed = tonumber(ctx.layoutFor("grid").w) or 0
	if fixed >= 60 then
		local columns = math.max(1, math.floor((content - 2 * GRID_PAD_H + TILE_GAP) / (fixed + TILE_GAP)))
		local maximum = math.floor((content - 2 * GRID_PAD_H - (columns - 1) * TILE_GAP) / columns)
		return columns, math.min(fixed, maximum)
	end
	local columns = ctx.columns()
	columns = math.max(COLUMNS_MIN, math.min(COLUMNS_MAX, math.floor(columns)))
	local maximum = math.floor((content - 2 * GRID_PAD_H - (columns - 1) * TILE_GAP) / columns)
	return columns, maximum
end

function M.cardHeight(ctx: any, width: number): number
	local fixed = tonumber(ctx.layoutFor("grid").h) or 0
	if fixed >= 40 then
		return fixed
	end
	return math.floor(width * 9 / 16)
end

local function frame(ctx: any, item: any, width: number, height: number): any
	local applied = ctx.current == item.id
	local selected = ctx.isSelected(tostring(item.id))
	local border = ctx.theme.border()
	local borderWidth = 1
	if selected then
		border, borderWidth = ctx.theme.accent(), 2
	elseif applied then
		border, borderWidth = ctx.theme.ok(), 2
	end
	if item.purity == "nsfw" then
		border, borderWidth = ctx.theme.danger(), 3
	elseif item.purity == "sketchy" then
		border, borderWidth = ctx.theme.warn(), 2
	end
	local blocked = ctx.blocked(tostring(item.id))
	local tooltip: string? = nil
	if blocked then
		tooltip = ctx.tr("panel.gpu_badge", { pct = tostring(math.floor(tonumber(blocked.busy_pct) or 0)) })
	end
	local inset = 2 * 3 + 2 * borderWidth
	local img_w = math.max(24, width - inset)
	local img_h = math.max(16, height - inset)
	local path = item.thumb or item.preview
	local preview = if type(path) == "string" and path ~= ""
		then ui.image({ path = path, width = img_w, height = img_h, radius = ctx.tokens.radius.sm, fit = "cover" })
		else ui.column({ width = img_w, height = img_h, radius = ctx.tokens.radius.sm, align = "center", justify = "center" }, {
			ui.glyph({ name = "photo", size = 18, color = ctx.theme.dim() }),
		})
	return ui.column({
		key = tostring(item.id) .. "/f",
		padding = 3,
		radius = ctx.tokens.radius.lg,
		align = "center",
		justify = "center",
		border = border,
		borderWidth = borderWidth,
		fill = if applied then ctx.theme.alpha("primary", 0.12) else ctx.theme.alpha("surface", 0),
		tooltip = tooltip,
	}, { preview })
end

local function marks(ctx: any, item: any, applied: boolean, width: number): any
	local row: { any } = {}
	if ctx.isFavorite(tostring(item.id)) then
		row[#row + 1] = ui.glyph({ name = "star-filled", size = ctx.tokens.icon.xs, color = ctx.theme.accent() })
	end
	if ctx.blocked(tostring(item.id)) then
		row[#row + 1] = ui.glyph({ name = "alert-triangle", size = ctx.tokens.icon.xs, color = ctx.theme.danger() })
	elseif ctx.isSelected(tostring(item.id)) then
		row[#row + 1] = ui.glyph({ name = "check", size = ctx.tokens.icon.sm, color = ctx.theme.accent() })
	end
	local chars = math.min(22, math.max(8, math.floor((width - 16) / 6.2)))
	local title = ctx.itemTitle(item)
	if utf8.len(title) and utf8.len(title) > chars then
		local cut = utf8.offset(title, chars)
		if cut then
			title = string.sub(title, 1, cut - 1) .. "…"
		end
	end
	row[#row + 1] = ui.label({
		text = title,
		fontSize = ctx.tokens.font.small,
		color = if applied then ctx.theme.accent() else ctx.theme.text(),
		maxWidth = math.max(20, width - 16),
		maxLines = 1,
		flexGrow = 1,
	})
	return ui.row({ gap = ctx.tokens.space.xs, align = "center" }, row)
end

local function cell(ctx: any, item: any, width: number, height: number): any
	local applied = ctx.current == item.id
	local children: { any } = { frame(ctx, item, width, height) }
	if not ctx.minimal() then
		children[#children + 1] = marks(ctx, item, applied, width)
	end
	return ui.column({
		key = tostring(item.id),
		width = width,
		align = "center",
		gap = ctx.tokens.space.xs,
		onClick = function()
			ctx.activate(item)
		end,
	}, children)
end

-- Alto que ocupa el chrome sobre la grilla dentro del max_height del panel.
-- Alto estimado de la ventana del flotante (alto fijo 820 menos chrome). En
-- compacto manda `max_height`; en flotante el scroll reparte por flexGrow y
-- este número sólo dimensiona cuántas filas se dibujan.
local FLOAT_VIEW_H = 560
local MAX_WINDOW = 300

local function chrome(ctx: any): number
	local total = 56
	if ctx.activeSource() == "wallhaven" then
		total += 92
	end
	local cycle = ctx.status.cycle
	if ctx.S.selecting or (type(cycle) == "table" and cycle.active == true) then
		total += 48
	end
	if not ctx.minimal() then
		total += 44
	end
	return total
end

function M.body(ctx: any): any
	local items = ctx.items
	local total = #items
	local columns, width = M.geometry(ctx)
	local height = M.cardHeight(ctx, width)
	local row_h = height + (if ctx.minimal() then 10 else 60)
	local total_rows = math.ceil(total / columns)

	-- Filas que entran en la ventana del panel, más dos de buffer. El tope de
	-- 300 celdas por render se respeta bajando filas, no dejando de dibujar.
	local view_h = if ctx.mode == "float" then FLOAT_VIEW_H else math.max(row_h, PANEL_MAX_H - chrome(ctx))
	local visible_rows = math.ceil(view_h / row_h) + 2
	local max_rows = math.max(1, math.floor(MAX_WINDOW / columns))
	visible_rows = math.max(1, math.min(visible_rows, max_rows))

	-- La ventana sale del offset de scroll. `revealPending` (teclado/nav) manda
	-- sobre el offset para que el foco quede a la vista.
	local focus_index = ctx.focused()
	local reveal = ctx.S.revealPending == true
	ctx.S.revealPending = false
	local start_row = math.floor((tonumber(ctx.S.gridOffset) or 0) / row_h)
	if reveal then
		start_row = math.floor(focus_index / columns) - 1
	end
	start_row = math.max(0, math.min(start_row, math.max(0, total_rows - visible_rows)))
	local end_row = math.min(total_rows, start_row + visible_rows)
	ctx.S.gridStart = start_row
	ctx.S.gridWindow = (end_row - start_row) * columns

	local rows: { any } = {}
	-- Huecos arriba y abajo: sin ellos el contenido mide sólo la ventana y el
	-- host no tiene rango real de scroll.
	if start_row > 0 then
		rows[#rows + 1] = ui.box({ height = start_row * row_h })
	end
	local row: { any } = {}
	for index = start_row * columns + 1, math.min(total, end_row * columns) do
		row[#row + 1] = cell(ctx, items[index], width, height)
		if #row == columns then
			rows[#rows + 1] = ui.row({ gap = TILE_GAP, align = "start" }, row)
			row = {}
		end
	end
	if #row > 0 then
		rows[#rows + 1] = ui.row({ gap = TILE_GAP, align = "start" }, row)
	end
	if end_row < total_rows then
		rows[#rows + 1] = ui.box({ height = (total_rows - end_row) * row_h })
	end

	local props: any = {
		key = "grid-scroll",
		gap = TILE_GAP,
		paddingH = GRID_PAD_H,
		align = "stretch",
	}
	if ctx.mode == "float" then
		props.flexGrow = 1
	else
		props.height = math.min(PANEL_MAX_H - chrome(ctx), total_rows * row_h)
	end
	local focus_item = items[focus_index + 1]
	if reveal and focus_item then
		props.revealKey = tostring(focus_item.id)
	end
	props.onScroll = function(offset: any, max_offset: any)
		local pos = math.max(0, tonumber(offset) or 0)
		local limit = math.max(0, tonumber(max_offset) or 0)
		ctx.S.gridOffset = math.min(pos, limit)
		local next_start = math.floor(ctx.S.gridOffset / row_h)
		next_start = math.max(0, math.min(next_start, math.max(0, total_rows - visible_rows)))
		if next_start ~= ctx.S.gridStart then
			ctx.S.gridStart = next_start
			ctx.render()
		end
	end
	return ui.scroll(props, rows)
end

return M
