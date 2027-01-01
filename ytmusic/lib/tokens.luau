--!strict
-- Escala única de la UI. Si un número no está acá, no va en un panel.
--
-- La escala de espaciado, radio y tipografía es la de la familia
-- (references/design-system.md): `tokens.luau`, `layout.luau` y `ui.luau` son
-- los dueños de los números; en las vistas no aparece ninguno.
--
-- `M.layout` es la geometría del PANEL (anchos y altos que salen del
-- manifest): no es espaciado de vista y por eso vive con números propios.

local M = {}

-- Espaciado: la escala de la familia.
M.space = { none = 0, hairline = 1, xxs = 2, xs = 4, sm = 6, md = 8, lg = 12, xl = 16, xxl = 24 }

-- Radios de esquina.
M.radius = { sm = 6, md = 8, lg = 12, xl = 16, pill = 999 }

-- Jerarquía de tipos: cuerpo `body`, detalle `small`, etiqueta `label`,
-- título `title`.
M.font = { micro = 10, small = 11, body = 12, label = 13, title = 16, hero = 20 }

-- Tamaños de control del host ("sm" | "md" | "lg").
M.control = { sm = "sm", md = "md", lg = "lg" }

-- Atajos semánticos de espaciado: una vista usa `tokens.gap.row`, nunca un
-- número. Los consume `lib/ui.luau` (toolbar/actions/listRow/card/state).
M.gap = {
	inline = M.space.xs,    -- botones hermanos en una fila de acciones
	field = M.space.xs,     -- label + control
	row = M.space.sm,       -- hijos de una fila de lista / toolbar
	section = M.space.md,   -- bloques de una columna
	page = M.space.lg,      -- separación entre secciones de página
}

-- Un gap por nombre, con fallback al de fila. La vista escribe
-- `tokens.gapValue("row")` cuando el nombre viene de datos.
function M.gapValue(key: string?): number
	return M.gap[key or "row"] or M.gap.row
end

-- Alturas de fila por densidad.
M.row = { compact = 54, cozy = 62, comfortable = 70 }

-- Tamaños de icono (glifos de 16 a 22 px en el resto de la UI).
M.icon = { xs = 12, sm = 14, md = 18, lg = 20, xl = 24 }

-- Geometría del PANEL: sale del manifest (anchos/max_height) y del cromo.
-- `gap` es el paso entre bloques del panel: equivale a `gap.section`.
M.layout = {
	panelPadding = 12,
	gap = M.gap.section,
	sectionGap = M.gap.section,
	thumb = 42,
	header = 56,
	tabs = 40,
	controls = 96,
	sidebar = 200,
	playerbar = 96,
	miniCover = 160,
}

-- Movimiento: quieto por defecto (sin frameTick en reposo). Si anima, es
-- ease_out cubico a 200 ms; con la animación del shell apagada, duracion 0 y
-- el mismo estado final (lo decide `lib/prefs.luau`).
M.motion = { quick = 120, normal = 200, slow = 320, stagger = 0.04 }

return M
