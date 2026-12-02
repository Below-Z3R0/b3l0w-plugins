--!strict
-- Primitivas visuales del panel: las pantallas componen con estas; el color sale de theme.* y las medidas de tokens.*.

local prefs = require("./prefs.luau")
local theme = require("./theme.luau")
local tokens = require("./tokens.luau")

local M = {}

-- El padding vertical de una fila, según la densidad elegida en Ajustes.
local function densityPadding(): number
	local density = prefs.density()
	if density == "compact" then
		return tokens.space.sm
	elseif density == "comfortable" then
		return tokens.space.lg
	end
	return tokens.space.md
end

-- Una lista sin huecos: un nil en el medio rompe ipairs y se pierde lo que viene detrás (un closeAction puede ser nil).
local function compact(items: { any }?): { any }
	local out: { any } = {}
	if type(items) ~= "table" then
		return out
	end
	local indexes: { number } = {}
	for key in pairs(items) do
		if type(key) == "number" then
			indexes[#indexes + 1] = key
		end
	end
	table.sort(indexes)
	for _, index in ipairs(indexes) do
		if items[index] ~= nil then
			out[#out + 1] = items[index]
		end
	end
	return out
end

-- La cabecera: título (y subtítulo opcional) a la izquierda, acciones a la derecha.
function M.header(title: string, subtitle: string?, actions: { any }?, subtitleColor: string?): any
	local left: { any } = {
		ui.label({ text = title, fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), flexGrow = 1 }),
	}
	if subtitle and subtitle ~= "" then
		table.insert(left, ui.label({
			text = subtitle,
			fontSize = tokens.font.small,
			color = subtitleColor or theme.muted(),
			maxLines = 1,
		}))
	end
	return ui.row({ gap = tokens.space.sm, align = "center", justify = "space_between" }, {
		ui.column({ gap = 1, flexGrow = 1 }, left),
		ui.row({ gap = tokens.space.xs, align = "center" }, compact(actions)),
	})
end

-- El botón de cierre: nil si shell.show_close_buttons está apagado, porque en una lista literal un nil corta ipairs.
function M.closeAction(tooltip: string?): any
	local ok, value = pcall(function()
		return noctalia.getSetting("shell.show_close_buttons")
	end)
	if ok and value == false then
		return nil
	end
	return ui.button({
		glyph = "close",
		variant = "ghost",
		tooltip = tooltip or "",
		onClick = function()
			panel.close()
		end,
	})
end

-- Un botón de ícono con tooltip.
function M.iconButton(glyph: string, tooltip: string, onClick: () -> (), opts: any?): any
	local p = type(opts) == "table" and opts or {}
	p.glyph = glyph
	p.tooltip = tooltip
	p.onClick = onClick
	if p.variant == nil then
		p.variant = "ghost"
	end
	return ui.button(p)
end

-- Una etiqueta corta tipo pastilla.
function M.chip(text: string, color: string?): any
	return ui.row({
		paddingH = tokens.space.sm,
		paddingV = 2,
		gap = tokens.space.xs,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.6),
		radius = tokens.radius.pill,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = color or theme.muted(), maxLines = 1 }),
	})
end

-- Una tarjeta: superficie translúcida derivada del rol, nunca un bloque sólido.
-- Acepta `padding` (los cuatro lados) sin `paddingH/V`, y `height`/`key`/`opacity`
-- porque las cards de esta pantalla llevan alto presupuestado y clave de scroll.
function M.card(children: { any }, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	local flat = p.padding ~= nil
	return ui.column({
		key = p.key,
		gap = p.gap or tokens.layout.cardGap,
		padding = p.padding,
		paddingH = p.paddingH or (if flat then nil else tokens.layout.cardPaddingH),
		paddingV = p.paddingV or (if flat then nil else tokens.layout.cardPaddingV),
		align = "stretch",
		width = p.width,
		height = p.height,
		opacity = p.opacity,
		fill = p.fill or theme.alpha("surface_container", 0.5),
		radius = p.radius or tokens.radius.lg,
		border = p.border,
		borderWidth = p.borderWidth or 0,
		flexGrow = p.flexGrow,
		onClick = p.onClick,
	}, children)
end

-- Un bloque con título y sus hijos apilados.
function M.section(title: string, children: { any }): any
	local nodes: { any } = {
		ui.label({ text = title, fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	for _, child in ipairs(children) do
		table.insert(nodes, child)
	end
	return ui.column({ gap = tokens.space.md, align = "stretch" }, nodes)
end

-- Una fila de Ajustes: etiqueta y descripción a la izquierda, control a la derecha.
function M.settingRow(label: string, description: string?, control: any): any
	local text: { any } = {
		ui.label({ text = label, fontSize = tokens.font.body, fontWeight = "medium", color = theme.text(), maxLines = 1 }),
	}
	if description and description ~= "" then
		table.insert(text, ui.label({ text = description, fontSize = tokens.font.small, color = theme.muted(), maxLines = 2 }))
	end
	return ui.row({ gap = tokens.space.lg, align = "center", paddingV = densityPadding() }, {
		ui.column({ gap = 1, flexGrow = 1 }, text),
		control,
	})
end

-- Un aviso con tono: sin tono es neutro; error/warning/info toman el rol semántico.
function M.banner(text: string, tone: string?, actions: { any }?): any
	local color = theme.border()
	local labelColor = theme.muted()
	if tone == "error" then
		color = theme.danger()
		labelColor = theme.danger()
	elseif tone == "warning" then
		color = theme.warn()
		labelColor = theme.warn()
	elseif tone == "info" then
		color = theme.info()
		labelColor = theme.info()
	end
	local nodes: { any } = {
		ui.label({ text = text, fontSize = tokens.font.small, color = labelColor, maxLines = 3, flexGrow = 1 }),
	}
	for _, action in ipairs(compact(actions)) do
		table.insert(nodes, action)
	end
	return ui.row({
		gap = tokens.space.sm,
		align = "center",
		padding = tokens.space.md,
		radius = tokens.radius.sm,
		border = color,
		borderWidth = 1,
	}, nodes)
end

-- El estado vacío de una lista.
function M.emptyState(message: string): any
	return ui.column({ gap = tokens.space.xs, padding = tokens.space.xl, align = "center", justify = "center", flexGrow = 1 }, {
		ui.glyph({ name = "inbox", size = tokens.icon.xl, color = theme.dim() }),
		ui.label({ text = message, fontSize = tokens.font.body, color = theme.muted(), textAlign = "center", maxLines = 2 }),
	})
end

-- El fallo de una lectura o de un comando.
function M.errorState(message: string): any
	return ui.column({ gap = tokens.space.xs, padding = tokens.space.lg, align = "center", justify = "center", flexGrow = 1 }, {
		ui.glyph({ name = "alert-circle", size = tokens.icon.xl, color = theme.danger() }),
		ui.label({ text = message, fontSize = tokens.font.body, color = theme.danger(), textAlign = "center", maxLines = 3 }),
	})
end

-- La espera de un comando en curso.
function M.loadingState(): any
	return ui.column({ gap = tokens.space.xs, padding = tokens.space.lg, align = "center", justify = "center", flexGrow = 1 }, {
		ui.glyph({ name = "loader", size = tokens.icon.lg, color = theme.dim() }),
		ui.label({ text = "…", fontSize = tokens.font.body, color = theme.muted() }),
	})
end

-- Un dato grande: etiqueta, valor y detalle.
function M.metric(label: string, value: string, detail: string?): any
	return M.card({
		ui.label({ text = label, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
		ui.label({ text = value, fontSize = tokens.font.hero, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
		ui.label({ text = detail or "", fontSize = tokens.font.micro, color = theme.dim(), maxLines = 1 }),
	}, { paddingH = tokens.space.md, paddingV = tokens.space.md })
end

-- Una fila de lista: título, subtítulo y un texto a la derecha.
function M.listRow(title: string, subtitle: string, trailing: string?): any
	return ui.row({ gap = tokens.space.sm, align = "center", padding = densityPadding(), radius = tokens.radius.sm }, {
		ui.column({ gap = 1, flexGrow = 1 }, {
			ui.label({ text = title, fontSize = tokens.font.body, fontWeight = "medium", color = theme.text(), maxLines = 1 }),
			ui.label({ text = subtitle, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
		}),
		ui.label({ text = trailing or "", fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
	})
end

-- El pie del panel: un texto y, si hace falta, extras a la derecha.
function M.footer(text: string, extras: { any }?): any
	local nodes: { any } = {
		ui.label({ text = text, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1, flexGrow = 1 }),
	}
	for _, extra in ipairs(compact(extras)) do
		table.insert(nodes, extra)
	end
	return ui.row({ gap = tokens.space.sm, align = "center", paddingV = tokens.space.xs }, nodes)
end

-- Un separador que empuja lo que viene después.
function M.spacer(): any
	return ui.spacer({ flexGrow = 1 })
end

-- Las pestañas: todas fantasma, y la activa marcada con `selected`.
function M.tabs(items: { { value: string, label: string } }, active: string, onSelect: (string) -> ()): any
	local buttons: { any } = {}
	for _, item in ipairs(items) do
		table.insert(buttons, ui.button({
			text = item.label,
			variant = "ghost",
			selected = item.value == active,
			controlSize = "sm",
			onClick = function()
				onSelect(item.value)
			end,
		}))
	end
	return ui.row({ gap = tokens.space.xs, align = "center" }, buttons)
end

-- El paginador de la lista de pares: deshabilitado en los extremos.
function M.pager(page: number, total: number, onPrev: () -> (), onNext: () -> ()): any
	return ui.row({ gap = tokens.space.sm, align = "center", justify = "center" }, {
		ui.button({ glyph = "chevron-left", variant = "ghost", enabled = page > 1, onClick = onPrev }),
		ui.label({ text = tostring(page) .. " / " .. tostring(total), fontSize = tokens.font.small, color = theme.muted() }),
		ui.button({ glyph = "chevron-right", variant = "ghost", enabled = page < total, onClick = onNext }),
	})
end

return M
