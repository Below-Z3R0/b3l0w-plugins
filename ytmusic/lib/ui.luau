--!strict
-- Kit de piezas visuales. Las pantallas componen; no repiten árboles.
--
-- Ninguna función lee estado global: todo entra por props explícitas. El
-- color sale de theme, que es la paleta del shell, no el estado del plugin.

local theme = require("./theme.luau")
local tokens = require("./tokens.luau")

local M = {}

-- La cabecera: título, subtítulo opcional y acciones a la derecha.
function M.header(title: string, subtitle: string?, actions: { any }?, props: any?): any
	local p = props or {}
	local left: { any } = {
		ui.label({ text = title, fontSize = p.titleSize or tokens.font.title, fontWeight = "bold", color = theme.text(), flexGrow = 1 }),
	}
	if subtitle ~= nil and subtitle ~= "" then
		table.insert(left, ui.label({ text = subtitle, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }))
	end
	return ui.row({ gap = tokens.space.sm, align = "center", justify = "space_between" }, {
		ui.column({ gap = 1, flexGrow = 1 }, left),
		ui.row({ gap = tokens.space.xs, align = "center" }, actions or {}),
	})
end

-- El botón de cerrar: si el shell lo apagó, no se dibuja.
--
-- `getSetting` puede no existir (API vieja) o romper dentro: un ajuste
-- ausente vale como el default (botón visible), nunca tumba el render.
function M.closeAction(tooltip: string?): any
	local visible = true
	local ok, value = pcall(function()
		return noctalia.getSetting("shell.show_close_buttons")
	end)
	if ok and value == false then
		visible = false
	end
	if not visible then
		return nil
	end
	return ui.button({
		glyph = "close",
		variant = "ghost",
		tooltip = tooltip or "",
		onClick = function()
			if panel and panel.close then
				panel.close()
			end
		end,
	})
end

-- Una caja con relleno, radio y borde opcional.
function M.card(children: { any }, props: any?): any
	local p = props or {}
	return ui.column({
		gap = p.gap or tokens.space.sm,
		padding = p.padding or tokens.space.md,
		align = "stretch",
		fill = p.fill or theme.surface(),
		radius = p.radius or tokens.radius.md,
		border = p.border,
		borderWidth = p.borderWidth or 0,
	}, children)
end

-- Una etiqueta corta (estado, género, calidad).
function M.chip(text: string, props: any?): any
	local p = props or {}
	return ui.row({
		paddingH = p.paddingH or tokens.space.sm,
		paddingV = p.paddingV or 2,
		gap = p.gap or tokens.space.xs,
		align = "center",
		fill = p.fill or theme.chip(),
		radius = p.radius or tokens.radius.pill,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = p.color or theme.muted(), maxLines = 1 }),
	})
end

-- Una fila de lista: título, subtítulo opcional y un valor a la derecha.
function M.listRow(title: string, subtitle: string?, trailing: string?, props: any?): any
	local p = props or {}
	local text: { any } = {
		ui.label({ text = title, fontSize = p.titleSize or tokens.font.body, fontWeight = "medium", color = theme.text(), maxLines = 1 }),
	}
	if subtitle ~= nil and subtitle ~= "" then
		table.insert(text, ui.label({ text = subtitle, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }))
	end
	return ui.row({ gap = tokens.space.sm, align = "center", padding = p.padding or tokens.space.md, radius = p.radius or tokens.radius.sm }, {
		ui.column({ gap = 1, flexGrow = 1, minWidth = 0 }, text),
		ui.label({ text = trailing or "", fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
	})
end

-- El vacío: glifo y mensaje.
function M.emptyState(message: string, props: any?): any
	local p = props or {}
	return ui.column({ gap = tokens.space.xs, padding = p.padding or tokens.space.xl, align = "center", justify = "center", flexGrow = 1 }, {
		ui.glyph({ name = p.glyph or "music", size = p.size or 28, color = theme.dim() }),
		ui.label({ text = message, fontSize = tokens.font.body, color = theme.muted(), textAlign = "center", maxLines = 3 }),
	})
end

-- El error: como el vacío, pero con el color de error.
function M.errorState(message: string, props: any?): any
	local p = props or {}
	return ui.column({ gap = tokens.space.xs, padding = p.padding or tokens.space.lg, align = "center", justify = "center", flexGrow = 1 }, {
		ui.glyph({ name = p.glyph or "alert-circle", size = p.size or 28, color = theme.danger() }),
		ui.label({ text = message, fontSize = tokens.font.body, color = theme.danger(), textAlign = "center", maxLines = 3 }),
	})
end

-- La carga: glifo de loader.
function M.loadingState(props: any?): any
	local p = props or {}
	return ui.column({ gap = tokens.space.xs, padding = p.padding or tokens.space.lg, align = "center", justify = "center", flexGrow = 1 }, {
		ui.glyph({ name = "loader", size = p.size or 24, color = theme.dim() }),
		ui.label({ text = p.text or "…", fontSize = tokens.font.body, color = theme.muted() }),
	})
end

-- El pie: una línea de texto.
function M.footer(text: string, props: any?): any
	local p = props or {}
	return ui.row({ gap = tokens.space.sm, align = "center", paddingV = p.paddingV or tokens.space.xs }, {
		ui.label({ text = text, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1, flexGrow = 1 }),
	})
end

-- Una sección: un título y sus hijos.
function M.section(title: string, children: { any }, props: any?): any
	local p = props or {}
	local nodes: { any } = {
		ui.label({ text = title, fontSize = p.titleSize or tokens.font.label, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	for _, child in ipairs(children) do
		table.insert(nodes, child)
	end
	return ui.column({ gap = p.gap or tokens.space.md, align = "stretch" }, nodes)
end

-- Una métrica: etiqueta, valor y detalle.
function M.metric(label: string, value: string, detail: string?, props: any?): any
	local p = props or {}
	return M.card({
		ui.label({ text = label, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
		ui.label({ text = value, fontSize = tokens.font.hero, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
		ui.label({ text = detail or "", fontSize = tokens.font.micro, color = theme.dim(), maxLines = 1 }),
	}, { padding = p.padding or tokens.space.md })
end

-- Las pestañas: una fila de botones; el activo va marcado.
function M.tabs(items: { { value: string, label: string } }, active: string, onSelect: (string) -> ()): any
	local buttons: { any } = {}
	for _, item in ipairs(items) do
		table.insert(buttons, ui.button({
			text = item.label,
			variant = if item.value == active then "primary" else "ghost",
			controlSize = "sm",
			onClick = function()
				onSelect(item.value)
			end,
		}))
	end
	return ui.row({ gap = tokens.space.xs, align = "center" }, buttons)
end

-- El paginador: anterior, "1 / 3", siguiente.
function M.pager(page: number, total: number, onPrev: () -> (), onNext: () -> ()): any
	return ui.row({ gap = tokens.space.sm, align = "center", justify = "center" }, {
		ui.button({ glyph = "chevron-left", variant = "ghost", enabled = page > 1, onClick = onPrev }),
		ui.label({ text = tostring(page) .. " / " .. tostring(total), fontSize = tokens.font.small, color = theme.muted() }),
		ui.button({ glyph = "chevron-right", variant = "ghost", enabled = page < total, onClick = onNext }),
	})
end

return M
