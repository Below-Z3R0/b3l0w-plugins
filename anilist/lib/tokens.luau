--!strict
-- Escala única de la UI de b3l0w/anilist. Si un número no está acá, no va en
-- una vista (`check_spacing.py` falla la página que escribe un literal).
--
-- Acá vive la ESCALA (espaciado, radio, tipografía). La GEOMETRÍA del plugin
-- (medidas de la superficie, de la fila, de la carátula) es de
-- `lib/layout.luau`: las vistas no inventan medidas.
--
-- El COLOR no vive acá: `theme` es el dueño de los roles y de los alpha.

local M = {}

-- ── escala de la familia ─────────────────────────────────────────────
-- space: none 0, hairline 1, xxs 2, xs 4, sm 6, md 8, lg 12, xl 16, xxl 24.
-- `gap` apunta a los pasos de `space` con su significado.
M.space = { none = 0, hairline = 1, xxs = 2, xs = 4, sm = 6, md = 8, lg = 12, xl = 16, xxl = 24 }
M.gap = {
	inline = M.space.xs,   -- botones hermanos en una fila de acciones
	field = M.space.xs,    -- label + control
	row = M.space.sm,      -- hijos de una fila de lista / toolbar
	section = M.space.md,  -- bloques de una columna
	page = M.space.lg,     -- separacion entre secciones de pagina
}
M.radius = { sm = 6, md = 8, lg = 12, xl = 16, pill = 999 }
M.font = { micro = 10, small = 11, body = 12, label = 13, title = 16, hero = 20 }
-- Iconos: Tabler, banda de la familia (16–22 px). `hero` es el glifo grande
-- del estado vacío/login, fuera de la banda de control.
M.icon = { xs = 12, sm = 16, md = 18, lg = 20, xl = 22, hero = 32 }
M.control = { sm = "sm", md = "md" }
-- Píldoras (género, estado): padding propio, radio de la familia.
M.chip = { padH = 6, padV = 2, maxChars = 40, radius = M.radius.md }

-- La raíz del panel: el host ya aplica su propio padding de superficie, así
-- que acá va sólo el ritmo interno de la columna.
M.panel = {
	rootGap = M.space.xs,
	rootPad = M.space.sm,
}

return M
