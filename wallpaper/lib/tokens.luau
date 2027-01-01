--!strict
-- Escala única de la UI. Si un número no está acá, no va en un panel.
--
-- Un solo lugar para espacios, radios, tipografías y alturas de fila: las vistas
-- de F3 componen con estos tokens y así el panel no mezcla 6/8/10 px al azar.
--
-- P10: escala de la familia (`none 0, hairline 1, xxs 2, xs 4, sm 6, md 8,
-- lg 12, xl 16, xxl 24`). `hairline` y `xxs` existen para los stacks ajustados
-- (título + subtítulo, chips pegados): sin ellos la vista escribe `gap = 2` a
-- mano y el espaciado deja de ser un sistema (check_spacing.py lo marca FAIL).

local M = {}

M.space = { none = 0, hairline = 1, xxs = 2, xs = 4, sm = 6, md = 8, lg = 12, xl = 16, xxl = 24 }
M.radius = { sm = 6, md = 8, lg = 12, xl = 16, pill = 999 }
M.font = { micro = 10, small = 11, body = 12, label = 13, title = 16, hero = 20, display = 24 }
M.control = { sm = "sm", md = "md", lg = "lg" }
M.row = { compact = 48, cozy = 56, comfortable = 64 }
M.icon = { dot = 7, xs = 12, sm = 14, md = 18, lg = 20, xl = 24 }
M.layout = {
	-- Coincide con panel_size.PAD_H: el cromo del panel y el relleno de la raíz
	-- tienen que ser el mismo número o la geometría del ancho no cierra.
	panelPadding = 16,
	gap = 12,
	sectionGap = 10,
	sidebar = 190,
	sidebarItem = 176,
	floatScroll = 560,
	-- Anchos de los controles de Opciones: slider de una fila, slider corto y
	-- select compacto. Si un control pide otro ancho, va acá.
	slider = 240,
	slider_sm = 200,
	select = 96,
	-- Alto del estado vacío: no reserva el alto de una grilla llena.
	empty = 180,
	-- Relleno entre el borde del marco y la miniatura (3 px). Vive acá porque
	-- el marco y el cálculo del inset tienen que usar EL MISMO número: si
	-- divergen, la imagen se sale de la celda.
	cardPad = 3,
	-- Miniatura 16:9 del carrusel y la grilla. Sin consumidores hoy: la relación
	-- que manda es panel_size.CARD_RATIO (9/16); estos dos sólo la documentan.
	tile = 144,
	tileHeight = 81,
}

-- Atajos semánticos del espaciado: una vista usa `tokens.gap.row`, no un
-- número suelto. `tokens.gap("xl")` sigue funcionando (nombre de espacio o
-- atajo) porque es la API que ya usaban las vistas y los specs: la tabla
-- lleva metatable `__call`, así que es tabla Y función.
local atajos: { [string]: number } = {
	inline = M.space.xs,    -- botones hermanos en una fila de acciones
	field = M.space.xs,     -- label + control
	row = M.space.sm,       -- hijos de una fila de lista / toolbar
	section = M.space.md,   -- bloques de una columna
	page = M.space.lg,      -- separacion entre secciones de pagina
}

M.gap = setmetatable(atajos :: any, {
	__call = function(_, key: string?): number
		local name = key or "md"
		return M.space[name] or atajos[name] or M.space.md
	end,
})

return M
