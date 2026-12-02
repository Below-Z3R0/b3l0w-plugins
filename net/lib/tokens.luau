--!strict
-- Escala única de la UI: espacios, radios, tipografías y alturas de fila.
--
-- Si un número no está acá, no va en un panel: una vista no repite literales.

local M = {}

M.space = { none = 0, xs = 4, sm = 6, md = 8, lg = 12, xl = 16, xxl = 24 }
M.radius = { sm = 6, md = 8, lg = 10, xl = 12, pill = 999 }
M.font = { micro = 10, small = 11, body = 12, label = 13, title = 16, hero = 20 }
M.icon = { xs = 12, sm = 14, md = 16, lg = 20, xl = 24 }
M.row = { compact = 48, cozy = 56, comfortable = 64 }

-- Geometría del panel: el padding de la raíz, el cromo y los cortes de alto.
M.layout = {
	panelPadding = 6,
	gap = 4,
	cardGap = 6,
	cardPaddingH = 10,
	cardPaddingV = 8,
	headerH = 46,
	tabsH = 34,
	footerH = 34,
	actionsH = 34,
	peersHeadH = 26,
	pagerH = 30,
	-- El host recorta 12 px del ancho pedido: es el margen real del contenido.
	hostInset = 12,
}

-- Espacio por nombre con fallback a `md`: un token inexistente no rompe el árbol.
function M.gap(key: string?): number
	return M.space[key or "md"] or M.space.md
end

return M
