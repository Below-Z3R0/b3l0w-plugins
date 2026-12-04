--!strict
-- Vista de biblioteca: playlists, canciones, álbumes, artistas, perfiles y
-- podcasts.
--
-- Es una vista pura: recibe el contexto `C` y devuelve el nodo.

local M: any = {}

-- El estado vacío real: el backend todavía no expone estas vistas.
local function emptyView(C: any, icon: string, title: string, hint: string): any
	return ui.column({
		gap = 10,
		align = "center",
		justify = "center",
		padding = 28,
		width = "fill",
	}, {
		ui.glyph({ name = icon, size = 34, color = C.theme.dim() }),
		ui.label({ text = C.layout.ellipsis(title, 40), fontSize = 15, fontWeight = "bold", color = C.theme.text() }),
		ui.label({
			text = C.layout.ellipsis(hint, 50),
			fontSize = 12,
			color = C.theme.muted(),
			wrap = true,
		}),
	})
end

function M.build(C: any, props: any): any
	-- Los tipos de biblioteca, como en el cliente real. Cada uno abre su
	-- lista cuando el backend la sirva.
	local children: { any } = {}
	local data = C.feedTable("library")
	local items = data.items or {}

	if #items == 0 then
		table.insert(children, emptyView(
			C,
			"library",
			C.t("panel.library.title"),
			C.t("panel.library.hint")
		))
		return ui.column({ gap = 6, align = "stretch" }, children)
	end

	for index, item in ipairs(items) do
		table.insert(children, ui.row({
			key = "lib-item-" .. tostring(index),
			gap = 10,
			align = "center",
			padding = 8,
			radius = 8,
			width = "fill",
			onClick = function()
				C.send({ action = "play_item", item = item })
			end,
		}, {
			ui.glyph({ name = "music", size = 18, color = C.theme.accent() }),
			ui.label({
				text = tostring(item.title or item.name or ""),
				fontSize = 13,
				color = C.theme.text(),
				maxLines = 1,
				flexGrow = 1,
			}),
		}))
	end
	return ui.column({ gap = 4, align = "stretch" }, children)
end

return M
