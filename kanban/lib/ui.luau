--!nonstrict
-- Primitivas visuales compartidas por las vistas. Reciben tokens/theme por
-- require de hermanos y el estado por parámetro; no leen `S`.

local tokens = require("./tokens.luau")
local theme = require("./theme.luau")
local format = require("./format.luau")
local layout = require("./layout.luau")

local T = noctalia.tr
local M = {}

function M.chip(text: string, color: string, fill: string?): any
	return ui.row({
		fill = fill or "surface_container/0.70",
		radius = tokens.radius.sm,
		paddingH = tokens.chip.padH,
		paddingV = tokens.chip.padV,
		align = "center",
	}, {
		ui.label({ text = format.ellipsis(text, tokens.chip.maxChars), fontSize = tokens.font.small, color = color, maxLines = 1 }),
	})
end

function M.dot(color: string, size: number?): any
	local px = size or tokens.labelChip.dot
	return ui.box({ width = px, height = px, radius = math.ceil(px / 2), fill = color })
end

function M.labelChips(labels: { any }, maxChips: number): any
	local children = {}
	for index, label in ipairs(labels) do
		if index > maxChips then
			break
		end
		local color = "#" .. tostring(label.color or "")
		if string.len(tostring(label.color or "")) ~= 6 then
			color = theme.dim()
		end
		children[#children + 1] = ui.row({
			fill = "surface_container/0.70",
			radius = tokens.radius.xs,
			paddingH = tokens.labelChip.padH,
			paddingV = tokens.labelChip.padV,
			gap = tokens.labelChip.gap,
			align = "center",
		}, {
			M.dot(color, tokens.labelChip.dot),
			ui.label({ text = tostring(label.name or ""), fontSize = tokens.labelChip.font, color = "on_surface_variant", maxLines = 1 }),
		})
	end
	if #labels > maxChips then
		children[#children + 1] = ui.label({ text = "+" .. tostring(#labels - maxChips), fontSize = tokens.labelChip.font, color = "on_surface_variant" })
	end
	return ui.row({ gap = tokens.labelChip.gap, align = "center" }, children)
end

function M.emptyState(illustration: boolean): any
	local children = {}
	if illustration and tokens.bool("appearance_show_empty_illustration", true) then
		children[#children + 1] = ui.glyph({ name = "inbox", size = tokens.icon.hero, color = "on_surface_variant", opacity = 0.7 })
	end
	children[#children + 1] = ui.label({ text = T("panel.empty"), fontSize = tokens.font.label, color = "on_surface_variant" })
	return ui.column({ flexGrow = 1, gap = tokens.space.lg, align = "center", justify = "center", padding = tokens.space.xxxl }, children)
end

function M.rowCard(children: { any }, active: boolean, unread: boolean, onClick: any, onHover: any): any
	local border, borderWidth = tokens.cardBorder(active, unread)
	return ui.row({
		gap = tokens.pad(),
		padding = tokens.pad(),
		radius = tokens.radiusFor(),
		fill = tokens.hoverFill(active, unread),
		border = border,
		borderWidth = borderWidth,
		align = "center",
		onClick = onClick,
		onHover = onHover,
	}, children)
end

-- Handler de hover para una fila: el estado y el render llegan del núcleo.
function M.cardHover(key: string, S: any, render: any): any
	return function(value: any)
		if not tokens.animations() then
			return
		end
		S.hovered = if value == "true" then key else nil
		render()
	end
end

function M.scrollList(rows: { any }, width: number): any
	if #rows == 0 then
		return M.emptyState(true)
	end
	return ui.scroll({
		width = layout.row(width),
		key = "dash-scroll",
		flexGrow = 1,
		gap = tokens.spacing(),
		align = "stretch",
	}, rows)
end

-- Devuelve nil cuando no hay error: el llamador lo inserta condicionalmente.
function M.errorBanner(message: any): any
	local text = tostring(message or "")
	if text == "" then
		return nil
	end
	return ui.label({
		text = format.ellipsis(text, tokens.chip.maxChars),
		fontSize = tokens.font.tiny,
		color = theme.warn(),
		maxLines = 2,
	})
end

function M.metric(label: string, value: any, glyph: string): any
	return ui.column({
		flexGrow = 1,
		gap = 2,
		padding = tokens.pad(),
		radius = tokens.radiusFor(),
		fill = tokens.cardFill(),
		align = "center",
	}, {
		ui.glyph({ name = glyph, size = tokens.fontScale(17), color = tokens.iconColor(false) }),
		ui.label({ text = tostring(value or 0), fontSize = tokens.fontScale(tokens.font.metric), fontWeight = "bold" }),
		ui.label({ text = label, fontSize = tokens.fontScale(tokens.font.tiny), color = "on_surface_variant" }),
	})
end

function M.statsRow(items: { any }): any
	local mode = tokens.cfg("overview_stats_layout", "columns4")
	if mode == "grid" then
		return ui.column({ align = "stretch", gap = tokens.spacing() }, {
			ui.row({ gap = tokens.spacing() }, { items[1], items[2] }),
			ui.row({ gap = tokens.spacing() }, { items[3], items[4] }),
		})
	end
	return ui.row({ gap = if mode == "compact" then 3 else tokens.spacing() }, items)
end

return M
