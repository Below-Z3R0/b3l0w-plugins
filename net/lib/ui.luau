--!strict
-- Primitivas visuales del panel: las pantallas componen con estas; el color
-- sale de theme.* (roles, nunca hex) y las medidas de tokens.*.
--
-- Las primitivas son las de la familia: header, closeAction, statusChip,
-- footer, toolbar, actions, field, section, listRow, card y state. Una vista
-- no repite árboles de `ui.*`: si falta una primitiva, se agrega acá.

local theme = require("./theme.luau")
local tokens = require("./tokens.luau")

local M = {}

-- Una lista sin huecos: un nil en el medio rompe ipairs y se pierde lo que
-- viene detrás (un closeAction puede ser nil).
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

-- ── composición ─────────────────────────────────────────────────────────

-- Una fila de trabajo: label + controles a la derecha, `spacer` en el medio.
-- `props` gana sobre la geometría, el gap interno NO.
function M.toolbar(children: { any }, props: any?): any
	local p = type(props) == "table" and props or {}
	return ui.row({
		gap = tokens.gap.row,
		align = "center",
		width = p.width,
		height = p.height,
		key = p.key,
		paddingH = p.paddingH,
		paddingV = p.paddingV,
	}, children)
end

-- Fila de botones hermanos: el gap más ajustado del sistema.
function M.actions(children: { any }, props: any?): any
	local p = type(props) == "table" and props or {}
	return ui.row({
		gap = tokens.gap.inline,
		align = "center",
		width = p.width,
		height = p.height,
	}, children)
end

-- ── cabecera y cromo ────────────────────────────────────────────────────

-- La cabecera: UNA línea con el título, el estado al lado y las acciones a la
-- derecha. En 560 px, título y subtítulo apilados dejaban los íconos pegados
-- al borde: ahora comparten la fila y el estado se acota con `maxWidth`.
function M.header(title: string, subtitle: string?, actions: { any }?, subtitleColor: string?, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	local left: { any } = {
		ui.label({
			text = title,
			fontSize = tokens.font.title,
			fontWeight = "bold",
			color = theme.text(),
			maxLines = 1,
			maxWidth = p.titleWidth,
		}),
	}
	if subtitle and subtitle ~= "" then
		table.insert(left, ui.label({
			text = subtitle,
			fontSize = tokens.font.small,
			color = subtitleColor or theme.muted(),
			maxLines = 1,
			maxWidth = p.statusWidth,
		}))
	end
	return ui.row({ gap = tokens.space.md, align = "center", height = p.height }, {
		ui.row({ gap = tokens.space.sm, align = "center" }, left),
		ui.spacer({ flexGrow = 1 }),
		ui.row({ gap = tokens.space.xs, align = "center" }, compact(actions)),
	})
end

-- El botón de cierre: nil si shell.show_close_buttons está apagado, porque en
-- una lista literal un nil corta ipairs.
--
-- El glifo es "x": "close" no existe en la fuente del host (gate de glyphs).
function M.closeAction(tooltip: string?): any
	local ok, value = pcall(function()
		return noctalia.getSetting("shell.show_close_buttons")
	end)
	if ok and value == false then
		return nil
	end
	return ui.button({
		glyph = "x",
		variant = "ghost",
		controlSize = "sm",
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
	if p.controlSize == nil then
		p.controlSize = "sm"
	end
	return ui.button(p)
end

-- Una etiqueta corta tipo pastilla: superficie con alpha, nunca opaca.
function M.chip(text: string, color: string?, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	-- El alto es el de la fila que lo hospeda (`chipsH`), no el que sale de
	-- sumar padding a mano: una pastilla de 16 px con letra de 10 se leía
	-- como una etiqueta suelta y no como un chip.
	return ui.row({
		paddingH = tokens.space.sm,
		paddingV = 0,
		height = tokens.layout.chipsH,
		gap = tokens.space.xs,
		align = "center",
		fill = p.fill or theme.chipFill(),
		radius = tokens.radius.pill,
	}, {
		ui.label({ text = text, fontSize = tokens.font.small, color = color or theme.muted(), maxLines = 1 }),
	})
end

-- El chip de estado: el mismo primitive con el color de un tono.
function M.statusChip(text: string, tone: string?): any
	local color = theme.muted()
	if tone == "ok" then
		color = theme.ok()
	elseif tone == "warn" then
		color = theme.warn()
	elseif tone == "danger" then
		color = theme.danger()
	end
	return M.chip(text, color)
end

-- El pie del panel: un texto y, si hace falta, extras a la derecha.
function M.footer(text: string, extras: { any }?, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	local nodes: { any } = {
		ui.label({ text = text, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1, flexGrow = 1 }),
	}
	for _, extra in ipairs(compact(extras)) do
		table.insert(nodes, extra)
	end
	return ui.row({ gap = tokens.space.sm, align = "center", paddingV = tokens.space.xs, height = p.height }, nodes)
end

-- ── superficies ─────────────────────────────────────────────────────────

-- Una tarjeta: superficie con alpha + radio + borde de 1 px (hairline).
-- Nunca un bloque opaco.
--
-- Acepta `padding` (los cuatro lados) sin `paddingH/V`, y `height`/`key`/
-- `opacity` porque las cards de esta pantalla llevan alto presupuestado y
-- clave de scroll.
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
		fill = p.fill or theme.surfaceFill(),
		radius = p.radius or tokens.radius.md,
		border = p.border or theme.hairline(),
		borderWidth = p.borderWidth or 1,
		flexGrow = p.flexGrow,
		onClick = p.onClick,
	}, children)
end

-- El título de una columna (flotante): una línea de alto fijo.
function M.columnTitle(text: string, height: number): any
	return ui.label({
		text = text,
		fontSize = tokens.font.label,
		fontWeight = "bold",
		color = theme.text(),
		maxLines = 1,
		height = height,
	})
end

-- ── estados ─────────────────────────────────────────────────────────────

-- UN solo estado para loading / vacío / error: mismo alto que el cuerpo (el
-- pie no se mueve), glifo + título + descripción y, si hace falta, `Retry`
-- en `sm`.
--
-- `kind`: "loading" | "empty" | "error". El error se ve como un bloque con
-- el fondo `error/0.16` y su borde: no sólo un texto suelto.
function M.state(kind: string, message: string, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	local glyph = p.glyph or "inbox"
	local color = theme.dim()
	if kind == "error" then
		glyph = p.glyph or "alert-circle"
		color = theme.danger()
	elseif kind == "loading" then
		glyph = p.glyph or "loader"
	end

	-- El error se ve como un bloque del tono (fondo `error/0.16` y borde):
	-- no sólo un texto suelto que se confunde con una etiqueta.
	local block: any
	if kind == "error" then
		block = ui.row({
			gap = tokens.gap.row,
			align = "center",
			padding = tokens.space.md,
			radius = tokens.radius.sm,
			fill = theme.errorFill(),
			border = theme.danger(),
			borderWidth = 1,
		}, {
			ui.glyph({ name = glyph, size = tokens.icon.sm, color = color }),
			ui.label({ text = message, fontSize = tokens.font.small, color = color, maxLines = 3, flexGrow = 1 }),
		})
	else
		block = ui.column({ gap = tokens.gap.field, align = "center" }, {
			ui.glyph({ name = glyph, size = tokens.icon.xl, color = color }),
			ui.label({ text = message, fontSize = tokens.font.body, color = color, textAlign = "center", maxLines = 2 }),
		})
	end

	local nodes: { any } = { block }
	if p.description ~= nil and p.description ~= "" then
		table.insert(nodes, ui.label({
			text = tostring(p.description),
			fontSize = tokens.font.small,
			color = theme.muted(),
			textAlign = "center",
			maxLines = 2,
		}))
	end
	if p.onRetry ~= nil then
		table.insert(nodes, ui.button({
			text = tostring(p.retryText or "Retry"),
			glyph = "refresh",
			controlSize = "sm",
			variant = "secondary",
			onClick = p.onRetry,
		}))
	end
	return ui.column({
		gap = tokens.gap.field,
		padding = tokens.space.xl,
		align = "center",
		justify = "center",
		height = p.height,
		flexGrow = p.flexGrow,
	}, nodes)
end


-- El paginador de una lista larga: `‹ 2/5 ›`. El host no recorta un scroll
-- sin tope, así que la lista se pagina por el alto medido.
function M.pager(page: number, pages: number, onPrev: (() -> ())?, onNext: (() -> ())?, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	local nodes: { any } = {
		ui.button({
			glyph = "chevron-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = "prev",
			enabled = page > 1,
			onClick = function()
				if onPrev ~= nil then onPrev() end
			end,
		}),
		ui.label({
			text = tostring(page) .. "/" .. tostring(pages),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxLines = 1,
		}),
		ui.button({
			glyph = "chevron-right",
			controlSize = "sm",
			variant = "ghost",
			tooltip = "next",
			enabled = page < pages,
			onClick = function()
				if onNext ~= nil then onNext() end
			end,
		}),
	}
	return ui.row({ key = p.key, gap = tokens.gap.inline, align = "center" }, nodes)
end

-- El esqueleto de carga: barras de placeholder con el ancho del contenido.
-- El ancho se CALCULA (la fracción del ancho real): `flexGrow` no reparte
-- el ancho de forma confiable y las barras quedaban de 60 px.
function M.skeleton(rows: number, width: number): any
	local ratios = { 4, 2, 3, 1 }
	local total = 0
	for index = 1, rows do
		total += ratios[index] or 2
	end
	local nodes: { any } = {}
	for index = 1, rows do
		local ratio = ratios[index] or 2
		local tall = index == 1
		local bar = math.floor((width * ratio) / total)
		table.insert(nodes, ui.row({ gap = tokens.space.sm, align = "center" }, {
			ui.box({
				height = if tall then tokens.layout.skeletonTall else tokens.layout.skeletonShort,
				width = bar,
				radius = tokens.radius.sm,
				fill = theme.skeletonFill(),
			}),
		}))
	end
	return ui.column({ gap = tokens.space.sm, align = "stretch" }, nodes)
end

-- ── filas ───────────────────────────────────────────────────────────────

-- Una métrica: el valor manda y la etiqueta va debajo. El ancho lo calcula
-- el llamador (`panel_size.metricWidth`): nunca `flexGrow`, que no reparte.
function M.metric(label: string, value: string, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	return M.card({
		ui.label({ text = value, fontSize = tokens.font.title, fontWeight = "bold", color = p.color or theme.text(), maxLines = 1 }),
		ui.label({ text = label, fontSize = tokens.font.micro, color = theme.muted(), maxLines = 1 }),
	}, {
		paddingH = tokens.space.md,
		paddingV = tokens.space.sm,
		gap = tokens.space.xxs,
		width = p.width,
		height = p.height,
	})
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
	return ui.row({ gap = tokens.gap.inline, align = "center" }, buttons)
end

return M
