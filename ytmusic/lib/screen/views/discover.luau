--!strict
-- Vista de discover: las categorías para elegir el punto de partida.
--
-- Es una vista pura: recibe el contexto `C` y devuelve el nodo.

local M: any = {}

function M.build(C: any, props: any): any
	-- La búsqueda real vive en la vista Search; Discover muestra las
	-- categorías para elegir el punto de partida.
	local chips: { any } = {}
	local categories = {
		{ id = "charts", label = C.t("panel.tab.charts") },
		{ id = "trending", label = "Trending" },
		{ id = "mood", label = "Mood" },
		{ id = "genres", label = "Genres" },
		{ id = "new", label = "New releases" },
	}
	for _, category in ipairs(categories) do
		table.insert(chips, ui.button({
			key = "cat-" .. category.id,
			text = category.label,
			controlSize = "sm",
			variant = "secondary",
			onClick = function()
				C.selectView(category.id)
			end,
		}))
	end
	return ui.column({ gap = 10, padding = 12, align = "stretch" }, {
		ui.label({
			text = C.t("panel.discover.hint"),
			fontSize = 12,
			color = C.theme.muted(),
		}),
		ui.row({ gap = 8, wrap = true }, chips),
	})
end

return M
