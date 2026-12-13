--!strict
-- Escala unica de la UI. Si un numero no esta aca, no va en un panel.

local M = {}

M.space = { none = 0, xs = 4, sm = 6, md = 8, lg = 12, xl = 16, xxl = 24 }
M.radius = { sm = 6, md = 8, lg = 12, xl = 16, pill = 999 }
M.font = { micro = 10, small = 11, body = 12, label = 13, title = 16, hero = 20 }

-- El manifest declara 1100x760; `pad` es el inset que el host ya aplica a la
-- superficie (Style::panelPadding). La raiz declara el area interna y no
-- vuelve a sumar padding (ui-and-layout.md regla 8).
M.layout = {
	panelW = 1100,
	panelH = 760,
	pad = 12,
	gap = 12,
	headerH = 44,
	footerH = 18,
	columns = 2,
	rows = 5,
	cardPad = 16,
	cardGap = 12,
	iconBox = 44,
	iconSize = 22,
	chevron = 16,
	chipH = 24,
	chipPadH = 8,
}

return M
