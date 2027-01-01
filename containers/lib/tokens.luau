--!strict
-- Escala unica de espaciado, radio y tipografia del plugin.
--
-- Si un numero de espaciado no esta aca, no va en una vista: `gap`,
-- `padding` y `margin` numericos los marca `scripts/check_spacing.py`.
-- La escala es la de la familia (ver `references/design-system.md`): los
-- pasos propios del plugin se mapean al valor de familia mas cercano, de
-- modo que un cambio de densidad se aplica en un solo lugar.
--
-- Mapeo aplicado (plugin -> familia):
--   1 -> hairline, 2 -> xxs, 4 -> xs, 6 -> sm, 8 -> md, 10 -> md,
--   12 -> lg, 14 -> lg, 16 -> xl, 24 -> xxl.
--
-- `tokens.luau`, `layout.luau` y `ui.luau` son los duenos de la escala:
-- ahi si se escriben numeros, en las vistas no.

local M = {}

M.space = {
	none = 0,
	hairline = 1,
	xxs = 2,
	xs = 4,
	sm = 6,
	md = 8,
	lg = 12,
	xl = 16,
	xxl = 24,
}

M.radius = {
	sm = 6,
	md = 8,
	lg = 12,
	xl = 16,
	pill = 999,
}

M.font = {
	micro = 10,
	small = 11,
	body = 12,
	label = 13,
	title = 16,
	hero = 20,
}

-- Atajos semanticos: una vista usa `tokens.gap.row`, nunca un numero. Los
-- consume `lib/ui.luau` (toolbar/actions/field/section/listRow/card); una
-- vista que necesita un gap suelto usa `tokens.gap.*` o `tokens.space.*`.
M.gap = {
	inline = M.space.xs,    -- botones hermanos en una fila de acciones
	field = M.space.xs,     -- label + control
	row = M.space.sm,       -- hijos de una fila de lista / toolbar
	section = M.space.md,   -- bloques de una columna
	page = M.space.lg,      -- separacion entre secciones de pagina
}

-- Medidas propias del plugin. El host no expone medicion: estos numeros son
-- el unico lugar donde se decide el ancho y el alto de una fila o de un
-- panel. Los toma `lib/layout.luau` y `lib/ui.luau`.
M.panel = {
	-- Ancho utile por modo (el host es dueno del tamaño final).
	compactW = 748,
	floatW = 1228,
	compactH = 720,
	floatH = 860,
	-- Padding de la raiz del panel.
	pad = 8,
	-- Cromo del compacto: header + tabs + pager.
	headerH = 52,
	tabsH = 40,
	pagerH = 40,
	chromeSlack = 58,
	-- Alto minimo del cuerpo de la lista.
	listMinH = 240,
	-- Fila de lista: la barra de estado del lado izquierdo.
	stateBarW = 4,
	-- Radio de esa barra delgada (4 px de ancho).
	stateBarRadius = 2,
	-- Alto de las barras de uso (CPU, memoria, disco).
	barH = 6,
	barRadius = 3,
	-- Glifos de la familia: 16-22 px.
	glyphSm = 13,
	glyphMd = 18,
	glyphLg = 22,
	-- Ancho de las columnas de texto mas largas.
	textW = 420,
}

-- La escala del tema (roles M3 con alpha) vive en `lib/theme.luau`: el
-- color nunca se escribe en una vista.

return M
