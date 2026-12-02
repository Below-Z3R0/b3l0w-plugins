--!nonstrict
-- Tokens de b3l0w/kanban: cada número de la UI tiene nombre y unidad.
-- Los lectores de `appearance_*` viven acá para que ninguna vista llame
-- `getConfig` ni escriba un literal de geometría.

local M = {}

-- ── escala estática ──────────────────────────────────────────────────

M.space = { none = 0, xs = 3, sm = 4, md = 6, lg = 8, xl = 12, xxl = 18, xxxl = 24 }
M.radius = { xs = 5, sm = 6, md = 8, lg = 10, xl = 12, hero = 17 }
M.font = { micro = 8, tiny = 9, small = 10, body = 11, label = 12, title = 15, metric = 16 }
M.icon = { xs = 13, sm = 14, md = 15, lg = 20, xl = 26, hero = 34 }
M.control = { sm = "sm", md = "md" }
M.row = { event = 42, repo = 42, card = 44 }
M.chip = { padH = 6, padV = 2, maxChars = 50 }
M.labelChip = { padH = 4, padV = 1, gap = 3, dot = 5, font = 9 }
M.avatar = { base = 54, dot = 7, radius = 4 }
M.card = {
	PAD_H = 16,
	META_H = 18,
	TITLE_LINE_H = 17,
	ACTIONS_H = 26,
	LABELS_H = 15,
	ASSIGNEE_H = 13,
	GAP = 5,
	TEXT_INSET = 22,
}
M.board = {
	GAP = 8,
	SCROLL_GAP = 6,
	COLUMN_HEADER_H = 34,
	COL_MIN = 150,
	EMPTY_H = 39,
	MORE_LINE_H = 15,
	MIN_VIEWPORT_H = 120,
	SELECT_MIN = 96,
	CARD_RESERVED = 52,
	CARD_INSET = 6,
}
M.width = { search = 210, filter = 150, actor = 120, profile = 220 }
M.form = { INSET = 40, BODY_H = 150 }
M.panel = { CHROME = { 52, 36, 34 }, ROOT_GAP = 4, ROOT_PAD = 6 }
M.heat = { PAD = 40, CELL_MIN = 8, LEGEND_CELL = 9, MIN_FIT = 8 }
M.follow = { ACTOR_W = 120, MAX_H_MIN = 140, MAX_H_MAX = 500, ROW_MIN = 3 }

-- ── lectores de configuración ────────────────────────────────────────

function M.cfg(key: string, fallback: any): any
	local value = noctalia.getConfig(key)
	if value == nil or value == "" then
		return fallback
	end
	return value
end

function M.int(key: string, fallback: number, low: number, high: number): number
	return math.clamp(tonumber(noctalia.getConfig(key)) or fallback, low, high)
end

function M.bool(key: string, fallback: boolean): boolean
	local value = noctalia.getConfig(key)
	if type(value) == "boolean" then
		return value
	end
	return fallback
end

-- Escala tipográfica del dashboard (el tablero usa tamaños por densidad).
function M.fontScale(size: number): number
	return math.floor(size * M.int("appearance_font_scale", 100, 80, 130) / 100 + 0.5)
end

function M.density(): string
	local value = M.cfg("appearance_density", "standard")
	if value == "compact" or value == "comfortable" then
		return value
	end
	return "standard"
end

function M.pad(): number
	local density = M.density()
	if density == "compact" then
		return 7
	elseif density == "comfortable" then
		return 13
	end
	return 10
end

function M.radiusFor(): number
	return M.int("appearance_card_radius", 9, 0, 24)
end

function M.spacing(): number
	return M.int("appearance_card_spacing", 8, 4, 20)
end

function M.animations(): boolean
	return M.bool("appearance_animations", true)
end

function M.timeFormat(): string
	return tostring(M.cfg("appearance_time_format", "relative"))
end

function M.staleDays(): number
	return M.int("board_stale_days", 7, 1, 90)
end

function M.cardLimit(): number
	return M.int("board_cards_per_column", 25, 5, 100)
end

function M.showCounts(): boolean
	return M.bool("board_show_counts", true)
end

function M.showLabels(): boolean
	return M.bool("board_show_labels", true)
end

function M.showAssignees(): boolean
	return M.bool("board_show_assignees", true)
end

function M.glyphName(): string
	local value = noctalia.getConfig("glyph")
	if type(value) == "string" and value ~= "" then
		return value
	end
	return "brand-github"
end

-- ── colores derivados de la apariencia ───────────────────────────────

function M.cardFill(): string
	local mode = M.cfg("appearance_card_background", "tinted")
	if mode == "transparent" then
		-- "transparent" no es color válido: el host lo rechaza.
		return "surface_container/0"
	elseif mode == "solid" then
		return "surface/0.72"
	end
	return "surface_container/0.45"
end

function M.cardBorder(active: boolean, unread: boolean): (string, number)
	local mode = M.cfg("appearance_card_border", "subtle")
	local hover = M.cfg("appearance_hover_effect", "background")
	if unread and M.bool("notification_unread_border", true) then
		return "primary", 2
	end
	if active and hover == "border" then
		return "primary", 2
	end
	if mode == "none" then
		return "outline_variant/0", 0
	elseif mode == "accent" then
		return "primary", 1
	end
	return "outline_variant", 1
end

function M.hoverFill(active: boolean, unread: boolean): string
	if active and M.cfg("appearance_hover_effect", "background") == "background" then
		return "tertiary/0.72"
	end
	if unread then
		return "primary/0.10"
	end
	return M.cardFill()
end

function M.primaryText(active: boolean): string
	if active and M.cfg("appearance_hover_effect", "background") == "background" then
		return "on_tertiary"
	end
	return "on_surface"
end

function M.secondaryText(active: boolean): string
	if active and M.cfg("appearance_hover_effect", "background") == "background" then
		return "on_tertiary"
	end
	return "on_surface_variant"
end

function M.iconColor(active: boolean): string
	if active and M.cfg("appearance_hover_effect", "background") == "background" then
		return "on_tertiary"
	end
	local style = M.cfg("appearance_icon_style", "theme")
	if style == "muted" then
		return "on_surface_variant"
	elseif style == "color" then
		return "tertiary"
	end
	return "primary"
end

function M.avatarGeometry(base: number): (number, number)
	local mode = M.cfg("appearance_avatar_size", "medium")
	local size = base
	if mode == "small" then
		size = math.floor(base * 0.78)
	elseif mode == "large" then
		size = math.floor(base * 1.25)
	end
	local radius = if M.cfg("appearance_avatar_shape", "circle") == "circle" then math.ceil(size / 2) else math.max(4, math.floor(size / 4))
	return size, radius
end

-- Líneas de texto secundario: "full" = 4, cualquier otro = 1.
function M.secondaryLines(): number
	local mode = M.cfg("appearance_secondary_text", "truncate")
	if mode == "full" then
		return 4
	end
	return 1
end

function M.showSecondary(): boolean
	return M.cfg("appearance_secondary_text", "truncate") ~= "hidden"
end

return M
