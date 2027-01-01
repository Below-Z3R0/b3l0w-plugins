--!nonstrict
-- La vista de FILTROS: los módulos de filtro de WirePlumber (settings
-- Boolean) y los nodos de filtro vivos en el grafo.
--
-- No hay streams de grabación: el service no los publica.

local M = {}

-- Un módulo de filtro: se habilita o se deshabilita con
-- `wpctl settings <id> true|false`.
local function moduleRow(ctx: any, module: any, index: number): any
	local tokens = ctx.tokens
	local theme = ctx.theme
	local enabled = string.lower(tostring(module.value or "")) == "true"
	return ui.row({
		gap = tokens.gap.row,
		padding = ctx.densityPad,
		align = "center",
		fill = theme.alpha("surface_container", 0.35),
		radius = tokens.radius.md,
		border = theme.alpha("outline_variant", 0.55),
		borderWidth = 1,
		opacity = ctx.fade(index),
	}, {
		ui.column({ gap = tokens.space.xxs, flexGrow = 1 }, {
			ui.label({
				text = tostring(module.name or module.id or ""),
				fontSize = tokens.font.body,
				color = theme.text(),
				maxLines = 1,
				flexGrow = 1,
			}),
			ui.label({
				text = tostring(module.id or ""),
				fontSize = tokens.font.micro,
				color = theme.dim(),
				maxLines = 1,
				flexGrow = 1,
			}),
		}),
		ui.button({
			key = "mod-" .. tostring(module.id or ""),
			text = if enabled then ctx.tr("panel.module_on") else ctx.tr("panel.module_off"),
			controlSize = "sm",
			variant = if enabled then "secondary" else "outline",
			enabled = tostring(module.type or "") == "Boolean",
			tooltip = tostring(module.desc or ""),
			onClick = function()
				ctx.send("set_module", { id = module.id, value = not enabled })
			end,
		}),
	})
end

-- La vista: los módulos y, debajo, los filtros vivos.
function M.build(ctx: any): { nodes: { any }, height: number }
	local modules = ctx.data.modules or {}
	local filters = ctx.data.filters or {}
	local tokens = ctx.tokens
	local theme = ctx.theme

	local nodes: { any } = {
		ui.row({ gap = tokens.gap.row, align = "center" }, {
			ui.glyph({ name = "filter", size = tokens.icon.sm, color = theme.dim() }),
			ui.label({ text = ctx.tr("panel.filters_hint"), fontSize = tokens.font.micro, color = theme.dim(), maxLines = 1 }),
		}),
	}

	if #modules == 0 then
		table.insert(nodes, ctx.ui.listEmpty(ctx, ctx.tr("panel.filters_empty")))
		return { nodes = nodes, height = ctx.stateHeight }
	end

	-- Los módulos se PAGINAN por alto medido: son decenas (WirePlumber
	-- expone muchos) y el host no recorta el contenido de un scroll.
	local entries: { { node: any, height: number } } = {}
	local alto = ctx.tokens.rowH(ctx.density)
	for index, module in ipairs(modules) do
		table.insert(entries, {
			node = moduleRow(ctx, module, index),
			height = alto,
		})
	end
	local filas, pager = ctx.ui.paged(ctx, entries, tokens.row[ctx.density] + ctx.gap)
	for _, node in ipairs(filas) do
		table.insert(nodes, node)
	end

	-- Los filtros VIVOS en el grafo: son los nodos de filtro que WirePlumber
	-- tiene cargados ahora mismo.
	table.insert(nodes, ui.label({
		text = ctx.tr("panel.filters_live"),
		fontSize = tokens.font.micro,
		color = theme.dim(),
		maxLines = 1,
	}))
	if #filters == 0 then
		table.insert(nodes, ui.label({
			text = ctx.tr("panel.filters_live_empty"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxLines = 1,
		}))
	else
		for _, filter in ipairs(filters) do
			table.insert(nodes, ui.row({ gap = tokens.gap.row, align = "center" }, {
				ui.glyph({ name = "filter", size = tokens.icon.xs, color = theme.dim() }),
				ui.label({ text = tostring(filter.name or ""), fontSize = tokens.font.small, color = theme.text(), maxLines = 1, flexGrow = 1 }),
				ui.label({ text = tostring(filter.id or ""), fontSize = tokens.font.micro, color = theme.dim(), maxLines = 1 }),
			}))
		end
	end

	-- El paginador va al FINAL de la vista: primero los módulos, después
	-- los nodos vivos, y al final el control de página.
	if pager ~= nil then
		table.insert(nodes, pager)
	end

	return { nodes = nodes, height = 0 }
end

return M
