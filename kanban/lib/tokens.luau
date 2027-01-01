--!nonstrict
-- Tokens de b3l0w/kanban: cada número de la UI tiene nombre y unidad.
-- Los lectores de `appearance_*` viven acá para que ninguna vista llame
-- `getConfig` ni escriba un literal de geometría.
--
-- Los lectores pasan por `prefs`: un override del panel gana sobre el
-- ajuste del host, y el ajuste del host sobre el default.
--
-- El COLOR no vive acá: `theme` es el dueño de los roles y de los alpha.
-- Acá se decide cuál corresponde según la apariencia (superficie, borde,
-- acento) y el valor lo compone `theme.alpha`.

local prefs = require("./prefs.luau")
local theme = require("./theme.luau")

local M = {}

-- ── escala estática ──────────────────────────────────────────────────
-- Escala de la familia: `space` none 0, hairline 1, xxs 2, xs 4, sm 6,
-- md 8, lg 12, xl 16, xxl 24. `gap` apunta a los pasos de `space`.

M.space = { none = 0, hairline = 1, xxs = 2, xs = 4, sm = 6, md = 8, lg = 12, xl = 16, xxl = 24 }
M.gap = {
	inline = M.space.xs,
	field = M.space.xs,
	row = M.space.sm,
	section = M.space.md,
	page = M.space.lg,
}
M.radius = { sm = 6, md = 8, lg = 12, xl = 16, pill = 999 }
M.font = { micro = 10, small = 11, body = 12, label = 13, title = 16, hero = 20, metric = 20 }
-- Iconos: Tabler, 16–22 px (la banda de la familia). `hero` es el glifo
-- grande del estado vacío/ilustración, fuera de la banda de control.
M.icon = { sm = 16, md = 18, lg = 20, xl = 22, hero = 32 }
M.control = { sm = "sm", md = "md" }
M.chip = { padH = 6, padV = 2, maxChars = 50 }
M.labelChip = { padH = 5, padV = 2, gap = 4, dot = 6, font = 10 }
-- El badge de no leídas del header: un chip chico con su propio padding.
M.badge = { padH = 5, padV = 1 }
M.avatar = { base = 54, dot = 8, radius = 4 }
M.card = {
	META_H = 16,
	TITLE_LINE_H = 16,
	ACTIONS_H = 28,
	LABELS_H = 16,
	ASSIGNEE_H = 14,
	GAP = 6,
	TEXT_INSET = 20,
}
M.board = {
	GAP = 8,
	SCROLL_GAP = 8,
	COLUMN_HEADER_H = 36,
	COLUMN_FOOTER_H = 16,
	COL_MIN = 240,
	COL_MIN_FLOAT = 260,
	COL_MAX = 4,
	EMPTY_H = 52,
	MORE_LINE_H = 16,
	MIN_VIEWPORT_H = 160,
	SELECT_MIN = 96,
	CARD_RESERVED = 48,
}
M.width = { search_min = 140, filter = 120, stale = 110, counter = 84, actor = 120, time = 64, profile = 220 }
M.form = { INSET = 0, BODY_H = 180 }
M.panel = {
	HEADER_H = 44,
	TABS_H = 32,
	TOOLBAR_H = 40,
	PAGER_H = 26,
	FOOTER_H = 26,
	BANNER_H = 44,
	ROOT_GAP = 8,
	ROOT_PAD = 0,
	CHROME = { 44, 32, 26 },
}
M.heat = {
	PAD = 40,
	CELL_MIN = 8,
	LEGEND_CELL = 10,
	MIN_FIT = 8,
}
-- Rampa del heatmap con los roles del tema: nunca un color opaco.
M.heat.noctalia = {
	theme.alpha("surface_container", 0.55),
	theme.alpha("primary", 0.25),
	theme.alpha("primary", 0.45),
	theme.alpha("primary", 0.70),
	"primary",
}
M.follow = { ACTOR_W = 120, MAX_H_MIN = 140, MAX_H_MAX = 500, ROW_MIN = 3 }
-- Geometría de las listas. `CARD_H` es el alto MEDIDO de la tarjeta de fila
-- a densidad cozy (58 px) y `PAD` el padding con el que se midió; el pitch
-- real de una fila es la tarjeta + el gap del scroll (`tokens.spacing()`):
-- 66 px medidos en la captura del flotante. `REPO_CARD_H` es el alto de la
-- tarjeta de repo (otra geometría: 114 px estimados contra ~105 medidos;
-- más alto que la real deja menos filas, nunca superpone).
M.list = { CARD_H = 58, PAD = 10, REPO_CARD_H = 114 }

-- ── la paleta "GitHub" del heatmap es DATO, no color de la UI ────────
-- La rampa de contribuciones de GitHub vive en `data/github_palette.json`
-- (no en el código: el código de UI no lleva hex) y se lee una sola vez.
-- Si el archivo no está (instalación vieja, plugin sin datos) el heatmap
-- cae a la rampa de roles: nunca se rompe, cambia el tinte.

local githubCache: { string }? = nil
local githubTried = false

local function readGithubPalette(): { string }?
	if githubTried then
		return githubCache
	end
	githubTried = true
	if type(noctalia.readFile) ~= "function" then
		return nil
	end
	-- Las rutas del host son relativas al plugin: primero se intenta el
	-- path relativo y, si no, el absoluto con `pluginDir`.
	local rutas = { "data/github_palette.json" }
	if type(noctalia.pluginDir) == "function" then
		local okDir, dir = pcall(noctalia.pluginDir)
		if okDir and type(dir) == "string" and dir ~= "" then
			table.insert(rutas, 1, dir .. "/data/github_palette.json")
		end
	end
	local raw = nil
	for _, ruta in ipairs(rutas) do
		local okRead, value = pcall(noctalia.readFile, ruta)
		if okRead and type(value) == "string" and value ~= "" then
			raw = value
			break
		end
	end
	if raw == nil then
		return nil
	end
	local json = noctalia.json
	if type(json) ~= "table" or type(json.decode) ~= "function" then
		return nil
	end
	local okJson, value = pcall(json.decode, raw)
	if not okJson or type(value) ~= "table" then
		return nil
	end
	local out: { string } = {}
	for _, entry in ipairs(value) do
		if type(entry) == "string" and #entry > 0 then
			out[#out + 1] = entry
		end
	end
	if #out < 5 then
		return nil
	end
	githubCache = out
	return out
end

-- La rampa que usa el heatmap cuando el modo es "github": la del dato si
-- está, si no la de roles.
function M.githubHeatPalette(): { string }
	return readGithubPalette() or M.heat.noctalia
end

-- ── lectores de configuración ────────────────────────────────────────

function M.cfg(key: string, fallback: any): any
	local value = prefs.get(key, nil)
	if value == nil or value == "" then
		return fallback
	end
	return value
end

function M.int(key: string, fallback: number, low: number, high: number): number
	return prefs.int(key, fallback, low, high)
end

function M.bool(key: string, fallback: boolean): boolean
	local value = prefs.get(key, nil)
	if type(value) == "boolean" then
		return value
	end
	return fallback
end

-- Escala tipográfica del dashboard (el tablero usa tamaños por densidad).
function M.fontScale(size: number): number
	return math.floor(size * M.int("appearance_font_scale", 100, 80, 130) / 100 + 0.5)
end

-- Una sola densidad: `density` manda; `appearance_density` queda de fallback.
function M.density(): string
	local value = M.cfg("density", "")
	if value == "" then
		value = M.cfg("appearance_density", "cozy")
	end
	if value == "standard" then
		value = "cozy"
	end
	if value == "compact" or value == "comfortable" then
		return value
	end
	return "cozy"
end

function M.pad(): number
	local density = M.density()
	if density == "compact" then
		return 8
	elseif density == "comfortable" then
		return 12
	end
	return 10
end

function M.rowHeight(): number
	local density = M.density()
	if density == "compact" then
		return 48
	elseif density == "comfortable" then
		return 64
	end
	return 56
end

-- Pitch real de una fila de lista: lo que el host dibuja, medido en la
-- captura (66 px a densidad cozy). El alto de la tarjeta sigue al padding
-- (2 px por lado) y el gap al `card_spacing`; si cambia la fuente o el host,
-- hay que volver a medirlo.
function M.listPitch(): number
	return M.list.CARD_H + (M.pad() - M.list.PAD) * 2 + M.spacing()
end

-- Filas que entran en un viewport de `alto` px con el pitch medido.
function M.listPerPage(alto: number): number
	return math.max(1, math.floor(alto / M.listPitch()))
end

function M.radiusFor(): number
	return M.int("appearance_card_radius", 9, 0, 24)
end

function M.spacing(): number
	return M.int("appearance_card_spacing", 8, 4, 20)
end

-- La misma fuente que el núcleo: `animations` manda y `appearance_animations`
-- queda como fallback (el ajuste viejo sigue funcionando).
function M.animations(): boolean
	local value = prefs.get("animations", nil)
	if value == nil then
		value = prefs.get("appearance_animations", nil)
	end
	return value ~= false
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
	local value = prefs.get("glyph", nil)
	if type(value) == "string" and value ~= "" then
		return value
	end
	return "brand-github"
end

-- ── colores derivados de la apariencia ───────────────────────────────
-- Superficies con alpha (nunca un bloque opaco) y bordes hairline.

function M.cardFill(): string
	local mode = M.cfg("appearance_card_background", "tinted")
	if mode == "transparent" then
		return theme.alpha("surface_container", 0)
	elseif mode == "solid" then
		return theme.alpha("surface_container_high", 0.75)
	end
	return theme.alpha("surface_container", 0.45)
end

function M.cardBorder(active: boolean, unread: boolean): (string, number)
	local mode = M.cfg("appearance_card_border", "subtle")
	local hover = M.cfg("appearance_hover_effect", "background")
	if unread and M.bool("notification_unread_border", true) then
		return theme.alpha("primary", 0.35), 2
	end
	if active and hover == "border" then
		return theme.alpha("primary", 0.35), 2
	end
	if mode == "none" then
		return theme.alpha("outline_variant", 0), 0
	elseif mode == "accent" then
		return theme.alpha("primary", 0.35), 1
	end
	return theme.alpha("outline_variant", 0.55), 1
end

function M.hoverFill(active: boolean, unread: boolean): string
	local hover = M.cfg("appearance_hover_effect", "background")
	if active and hover == "background" then
		return theme.alpha("surface_container_high", 0.75)
	end
	if unread then
		return theme.alpha("primary", 0.14)
	end
	return M.cardFill()
end

function M.primaryText(_active: boolean): string
	return "on_surface"
end

function M.secondaryText(_active: boolean): string
	return "on_surface_variant"
end

function M.iconColor(active: boolean): string
	local style = M.cfg("appearance_icon_style", "theme")
	if active then
		return "primary"
	elseif style == "muted" then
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
	if M.cfg("appearance_secondary_text", "truncate") == "full" then
		return 4
	end
	return 1
end

function M.showSecondary(): boolean
	return M.cfg("appearance_secondary_text", "truncate") ~= "hidden"
end

return M
