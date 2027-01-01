--!strict
-- Menú lateral del panel full: las ocho vistas del plugin.
--
-- El sidebar NO scrollea: el full tiene altura fija y las ocho filas entran.
-- No lleva un fondo propio: el host ya pinta la superficie; sólo el ítem
-- activo se resalta con el primary tenue del contrato y su borde.

local theme = require("./theme.luau")
local tokens = require("./tokens.luau")

local M = {}

M.WIDTH = tokens.layout.sidebar

local ITEM_W = M.WIDTH - (tokens.space.xl * 2)

local GLYPH: { [string]: string } = {
	home = "home",
	charts = "chart-bar",
	search = "search",
	queue = "music",
	discover = "compass",
	offline = "download",
	library = "library",
	settings = "settings",
}

local function item(C: any, tab: any, active: boolean, onSelect: (string) -> ()): any
	return ui.row({
		key = "sb-" .. tab.id,
		gap = tokens.gap.row,
		align = "center",
		paddingH = tokens.space.md,
		paddingV = tokens.space.sm,
		width = ITEM_W,
		radius = tokens.radius.md,
		-- Selección: primary tenue + borde primary (contrato de superficies).
		fill = if active then theme.selectionFill() else nil,
		border = if active then theme.selectionBorder() else nil,
		borderWidth = 1,
		onClick = function()
			onSelect(tab.id)
		end,
	}, {
		ui.glyph({
			name = GLYPH[tab.id] or "music",
			size = tokens.icon.md,
			color = if active then theme.accent() else theme.muted(),
		}),
		ui.label({
			text = tab.label,
			fontSize = tokens.font.label,
			fontWeight = if active then "bold" else "medium",
			color = if active then theme.accent() else theme.text(),
			maxLines = 1,
			flexGrow = 1,
		}),
	})
end

-- `onSelect` recibe el id de la vista.
function M.build(C: any, onSelect: (string) -> ()): any
	local items: { any } = {}
	for _, tab in ipairs(C.TABS) do
		table.insert(items, item(C, tab, C.S.screen == tab.id, onSelect))
	end
	return ui.column({
		key = "sidebar",
		width = M.WIDTH,
		gap = tokens.space.xxs,
		padding = tokens.space.md,
		align = "stretch",
		radius = tokens.radius.lg,
		-- Sidebar sin fill (fondo del host), con borde y radio.
		border = theme.hairline(),
		borderWidth = 1,
	}, items)
end

return M
