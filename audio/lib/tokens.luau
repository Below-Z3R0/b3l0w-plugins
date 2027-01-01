--!strict
-- Escala única de la UI de b3l0w/audio. Si un número no está acá, no va en un
-- panel: una vista que repite un literal de padding o gap ya tiene dos
-- fuentes de verdad.
--
-- `densityFor` es el único camino para el espaciado: la densidad viene de las
-- preferencias del usuario y traduce a números con nombre.
--
-- La escala es la de la familia (ver `references/design-system.md`): `space`
-- none 0, hairline 1, xxs 2, xs 4, sm 6, md 8, lg 12, xl 16, xxl 24.

local M = {}

-- Espaciado: la escala corta de pasos. `hairline`/`xxs` existen para los
-- stacks ajustados (título + subtítulo, etiqueta + detalle).
M.space = { none = 0, hairline = 1, xxs = 2, xs = 4, sm = 6, md = 8, lg = 12, xl = 16, xxl = 24 }

-- Atajos semánticos del espaciado: una vista usa `tokens.gap.*` o
-- `tokens.space.*`, nunca un número suelto.
M.gap = {
	inline = M.space.xs,    -- botones hermanos en una fila de acciones
	field = M.space.xs,     -- etiqueta + control
	row = M.space.sm,       -- hijos de una fila de lista / toolbar
	section = M.space.md,   -- bloques de una columna
	page = M.space.lg,      -- separación entre secciones de página
}

-- Radios de esquina.
M.radius = { sm = 6, md = 8, lg = 12, xl = 16, pill = 999 }

-- Tamaños de texto.
M.font = { micro = 10, small = 11, body = 12, label = 13, title = 16, hero = 20 }

-- Tamaños de control del host ("sm" | "md" | "lg").
M.control = { sm = "sm", md = "md", lg = "lg" }

-- Alturas de fila por densidad.
M.row = { compact = 48, cozy = 56, comfortable = 64 }

-- Tamaños de ícono.
M.icon = { xs = 12, sm = 14, md = 18, lg = 20, xl = 24 }

-- Anchos de slider por densidad.
M.slider = { compact = 140, cozy = 180, comfortable = 220 }

-- Geometría del LAYOUT (la de la ventana vive en `panel_size`).
-- `panelPadding` no está acá: el padding de la ventana es geometría.
M.layout = {
	gap = M.space.lg,
	sectionGap = M.space.md,
	-- El alto del paginador: una fila de botones `sm` con su gap.
	pagerH = 24,
	-- El alto del banner de error (una línea + padding): cuando está, el
	-- cuerpo tiene menos alto para las filas.
	bannerH = 44,
}

-- La densidad, como tabla: `pad`, `gap`, `row` y `slider`.
local DENSITY: { [string]: { pad: number, gap: number, row: number, slider: number } } = {
	compact = { pad = M.space.sm, gap = M.space.sm, row = M.row.compact, slider = M.slider.compact },
	cozy = { pad = M.space.md, gap = M.space.md, row = M.row.cozy, slider = M.slider.cozy },
	comfortable = { pad = M.space.lg, gap = M.space.lg, row = M.row.comfortable, slider = M.slider.comfortable },
}

-- Los tokens de una densidad. `cozy` es el default: es lo que siembra el
-- manifest y lo que cae un valor desconocido o ausente.
function M.densityFor(density: string?): { pad: number, gap: number, row: number, slider: number }
	local found = DENSITY[density or ""]
	if found == nil then
		found = DENSITY.cozy
	end
	return {
		pad = found.pad,
		gap = found.gap,
		row = found.row,
		slider = found.slider,
	}
end

-- Un espacio por nombre; `md` si el nombre no existe.
function M.spaceOf(key: string?): number
	return M.space[key or "md"] or M.space.md
end

-- Un radio por nombre; `md` si el nombre no existe.
function M.corner(key: string?): number
	return M.radius[key or "md"] or M.radius.md
end

-- Un tamaño de fuente por nombre; `body` si el nombre no existe.
function M.text(key: string?): number
	return M.font[key or "body"] or M.font.body
end

-- Un tamaño de ícono por nombre; `md` si el nombre no existe.
function M.glyph(key: string?): number
	return M.icon[key or "md"] or M.icon.md
end

-- El alto de una línea de texto: el host mide ~1.55× el font size (medido
-- en el host: 13→20, 11→17, 10→15 px).
function M.lineH(fontSize: number): number
	return math.floor(fontSize * 1.55)
end

-- El alto de una fila de lista de DOS líneas (título + detalle) con el
-- padding de la densidad: es lo que ocupa una fila de módulo o de equipo.
function M.rowH(density: string?): number
	local d = M.densityFor(density)
	return d.pad * 2 + M.lineH(M.font.body) + M.lineH(M.font.micro) + M.space.xxs
end

-- El alto de una card con un slider debajo de la cabecera (un stream): la
-- cabecera de dos líneas, el slider `sm` (32 px) y el padding.
function M.sliderCardH(density: string?): number
	local d = M.densityFor(density)
	return d.pad * 2 + M.lineH(M.font.label) + M.space.xs + 32
end

return M
