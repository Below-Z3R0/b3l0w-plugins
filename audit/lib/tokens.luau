--!strict
-- Escala única de la UI de b3l0w/audit. Si un número no está acá, no va en un
-- panel: la vista usa `tokens.space.*`/`tokens.gap.*` o una primitiva de
-- `lib/ui.luau`.
--
-- La escala es la de la familia (ver `references/design-system.md`): los
-- pasos que faltaban (`hairline`, `xxs`) están para que un stack ajustado
-- (título + subtítulo de una fila) no escriba `gap = 1` a mano.

local M = {}

M.space = { none = 0, hairline = 1, xxs = 2, xs = 4, sm = 6, md = 8, lg = 12, xl = 16, xxl = 24 }
M.radius = { sm = 6, md = 8, lg = 12, xl = 16, pill = 999 }
M.font = { micro = 10, small = 11, body = 12, label = 13, title = 16, hero = 20 }

-- Los glifos de la familia: de 16 a 22 px, con nombre real de Tabler.
M.icon = { sm = 16, md = 18, lg = 20, xl = 22 }

-- Atajos semánticos: una vista usa `tokens.gap.*` o `tokens.space.*`, nunca un
-- número. Los consume `lib/ui.luau`.
M.gap = {
	inline = M.space.xs,   -- botones hermanos en una fila de acciones
	field = M.space.xs,    -- label + control
	row = M.space.sm,      -- hijos de una fila de lista / toolbar
	section = M.space.md,  -- bloques de una columna
	page = M.space.lg,     -- separación entre secciones de página
}

-- El manifest declara los dos paneles: 560x640 (compacto) y 1200x860
-- (flotante). La geometría del panel vive acá; `lib/layout.luau` la deriva.
M.panel = {
	compact = { w = 560, h = 640 },
	float = { w = 1200, h = 860 },
}

-- El cromo del panel: las filas FIJAS que rodean al cuerpo. Se descuenta
-- del alto del panel para saber cuánto le queda al cuerpo.
--
--   header  cabecera (título + resumen + acciones)
--   tabs    la fila de pestañas
--   action  la barra de acción ("Actualizar todo")
--   pager   el paginador (sólo en la vista de vulnerabilidades)
--   footer  el pie (estado del último chequeo)
M.chrome = { header = 54, tabs = 36, action = 40, pager = 32, footer = 34 }

-- El hueco que el panel deja entre filas: el gap de la columna raíz y su
-- padding (6 px arriba y abajo). Las cuentas de alto los necesitan.

-- Alturas de fila por densidad (el ajuste del usuario).
M.row = { compact = 96, cozy = 104, comfortable = 114 }
M.updRow = { compact = 44, cozy = 50, comfortable = 56 }

-- Medidas de layout que no son espaciado.
M.layout = {
	-- La barra de severidad al costado del título de una fila.
	dotW = 6,
	dotH = 14,
	dotR = 3,
	-- El padding de la tarjeta de vulnerabilidad (fila de cuatro líneas) y
	-- el de la fila de actualización (nombre + versión + acciones).
	cardPaddingH = 10,
	cardPaddingV = 8,
	rowPaddingH = 10,
	rowPaddingV = 6,
	-- El panel recorta el ancho pedido: lo usable es 16 px menos.
	innerInset = 16,
	-- La fila vive dentro de un column con padding: 12 px menos.
	rowInset = 12,
	-- El gap de la columna raíz del panel y su padding (6 px arriba y
	-- abajo): las cuentas de alto del cuerpo los necesitan.
	rootGap = 4,
	rootPadding = 12,
	-- El alto mínimo de la lista.
	listMin = 200,
	-- Lo que ocupa la fila de filtro sobre el alto útil de la lista.
	filterReserve = 46,
	-- Gap entre filas de la lista de vulnerabilidades.
	listGap = 6,
	-- Reservas del view de actualizaciones: cabecera de secciones, bloque
	-- del CLI y pie.
	updHeadReserve = 120,
	updCliReserve = 30,
	updFootReserve = 24,
	updGap = 4,
	-- El bloque del CLI es una fila de actualización con dos líneas más.
	cliRowExtra = 6,
}

return M
