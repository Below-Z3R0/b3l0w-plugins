--!strict
-- Primitivas visuales del shell. Las vistas componen; no repiten arboles.
-- Ningun color literal: todo sale de `theme` (roles).

local tokens = require("./tokens.luau")
local theme = require("./theme.luau")

local M = {}

local L = tokens.layout

-- Cabecera del panel: titulo + subtitulo a la izquierda, acciones a la derecha.
function M.header(title: string, subtitle: string?, actions: { any }?): any
	local left: { any } = {
		ui.label({ text = title, fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	if subtitle and subtitle ~= "" then
		table.insert(left, ui.label({ text = subtitle, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }))
	end
	return ui.row({ height = L.headerH, gap = tokens.space.md, align = "center", justify = "space_between" }, {
		ui.row({ gap = tokens.space.md, align = "center" }, left),
		ui.row({ gap = tokens.space.xs, align = "center" }, actions or {}),
	})
end

-- El close del host se muestra solo si el shell no lo oculta. Devuelve nil y el
-- llamador lo inserta con `if x ~= nil` (nunca en una lista literal).
function M.closeAction(tooltip: string?, onClose: (() -> ())?, key: string?): any
	if noctalia.getSetting("shell.show_close_buttons") == false then return nil end
	return ui.button({ key = key, glyph = "close", variant = "ghost", controlSize = "sm", tooltip = tooltip or "", onClick = onClose or function() panel.close() end })
end

-- Chip de estado: `ok` para backend listo, `warn` para el fallback.
function M.statusChip(text: string, tone: string?): any
	local color = theme.muted()
	if tone == "ok" then color = theme.ok()
	elseif tone == "warn" then color = theme.warn()
	end
	return ui.row({
		height = L.chipH,
		paddingH = L.chipPadH,
		gap = tokens.space.xs,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.65),
		radius = tokens.radius.pill,
	}, {
		ui.label({ text = text, fontSize = tokens.font.small, color = color, maxLines = 1 }),
	})
end

-- Tarjeta de la home: icono, titulo, subtitulo y chevron. El ancho/alto vienen
-- de `layout` (grilla 2 x 5), nunca de un literal de la vista.
function M.homeCard(card: { id: string, icon: string, title: string, subtitle: string }, width: number, height: number, onClick: () -> ()): any
	local textW = width - L.cardPad * 2 - L.iconBox - L.chevron - tokens.space.lg * 2
	return ui.row({
		key = "card:" .. card.id,
		width = width,
		height = height,
		padding = L.cardPad,
		gap = tokens.space.lg,
		align = "center",
		fill = theme.alpha("surface_container", 0.45),
		radius = tokens.radius.lg,
		border = theme.alpha("outline_variant", 0.55),
		borderWidth = 1,
		onClick = onClick,
		tooltip = card.title,
	}, {
		ui.row({
			width = L.iconBox,
			height = L.iconBox,
			align = "center",
			justify = "center",
			fill = theme.alpha("surface_container_high", 0.75),
			radius = tokens.radius.md,
		}, {
			ui.glyph({ name = card.icon, size = L.iconSize, color = theme.accent() }),
		}),
		ui.column({ width = textW, gap = 2, align = "start" }, {
			ui.label({ text = card.title, fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxWidth = textW, maxLines = 1 }),
			ui.label({ text = card.subtitle, fontSize = tokens.font.small, color = theme.muted(), maxWidth = textW, maxLines = 1 }),
		}),
		ui.glyph({ name = "chevron-right", size = L.chevron, color = theme.dim() }),
	})
end

-- Pie del panel: version del plugin y ruta del backend.
function M.footer(text: string): any
	return ui.row({ height = L.footerH, gap = tokens.space.sm, align = "center" }, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = theme.dim(), maxLines = 1 }),
	})
end

return M
