--!strict
-- Primitivas visuales de b3l0w/anilist.
--
-- Reciben el estado por parámetro; no leen `S`. Son las primitivas de la
-- familia (`references/design-system.md`): una vista no repite un árbol de
-- `ui.*`, pide la primitiva y sólo pasa sus datos.
--
-- `props` gana sobre la geometría (ancho, alto, key, fill, borde), no sobre
-- el ritmo interno: el gap y el padding de cada pieza salen de `tokens`.
--
-- Ningún color literal: todo sale de `theme` (roles y alpha).

local tokens = require("./tokens.luau")
local theme = require("./theme.luau")
local columns = require("./columns.luau")
local layout = require("./layout.luau")

local M = {}

local function merge(base: any, extra: any?): any
	local out = {}
	for key, value in pairs(base) do
		out[key] = value
	end
	for key, value in pairs(extra or {}) do
		out[key] = value
	end
	return out
end

-- ── cabecera ─────────────────────────────────────────────────────────

-- Cabecera del panel: glifo, título, viewer a la izquierda; estado y
-- acciones a la derecha. `status` es un nodo ya construido (el llamador
-- decide el color y el texto) y `actions` una lista de botones.
function M.header(opts: any): any
	local left: { any } = {
		ui.glyph({ name = tostring(opts.glyph or "book-2"), size = tokens.icon.md }),
		ui.label({ text = tostring(opts.title or ""), fontSize = tokens.font.title, fontWeight = "semibold", maxLines = 1 }),
	}
	local subtitle = opts.subtitle
	if subtitle ~= nil and tostring(subtitle) ~= "" then
		table.insert(left, ui.label({
			text = tostring(subtitle),
			fontSize = tokens.font.body,
			color = theme.muted(),
			maxWidth = layout.metrics.viewerW,
			maxLines = 1,
		}))
	end
	local right: { any } = {}
	if opts.status ~= nil then
		table.insert(right, opts.status)
	end
	for _, action in ipairs(opts.actions or {}) do
		table.insert(right, action)
	end
	return ui.row({
		gap = tokens.gap.section,
		padding = tokens.space.md,
		align = "center",
	}, {
		ui.row({ gap = tokens.gap.section, align = "center" }, left),
		ui.spacer({ flexGrow = 1 }),
		ui.row({ gap = tokens.gap.inline, align = "center" }, right),
	})
end

-- ── píldoras ─────────────────────────────────────────────────────────

-- Chip neutro: superficie elevada con alpha, nunca un bloque opaco.
function M.chip(text: string, color: string?): any
	return ui.row({
		fill = theme.chipFill(),
		radius = tokens.chip.radius,
		paddingH = tokens.chip.padH,
		paddingV = tokens.chip.padV,
		align = "center",
	}, {
		ui.label({ text = tostring(text or ""), fontSize = tokens.font.small, color = color or theme.muted(), maxLines = 1 }),
	})
end

-- Chip de estado: el tono decide el color (ok = primario, warn = terciario).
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

-- ── estados ──────────────────────────────────────────────────────────
-- Una sola función para carga / vacío / error: glifo + título + descripción
-- + acción opcional, y el MISMO alto que el cuerpo (el pie no se mueve).

function M.state(opts: any): any
	local kind = tostring(opts.kind or "empty")
	local glyph = tostring(opts.glyph or "inbox")
	local color = theme.dim()
	if kind == "loading" then
		glyph = "loader"
		color = theme.muted()
	elseif kind == "error" then
		glyph = "alert-triangle"
		color = theme.danger()
	end
	local children: { any } = {
		ui.glyph({ name = glyph, size = tokens.icon.hero, color = color }),
		ui.label({
			text = tostring(opts.title or ""),
			fontSize = tokens.font.label,
			color = theme.text(),
			textAlign = "center",
			maxLines = 2,
		}),
	}
	local description = opts.description
	if description ~= nil and tostring(description) ~= "" then
		table.insert(children, ui.label({
			text = tostring(description),
			fontSize = tokens.font.small,
			color = theme.muted(),
			textAlign = "center",
			maxLines = 3,
		}))
	end
	if opts.action ~= nil then
		table.insert(children, opts.action)
	end
	return ui.column({
		height = opts.height,
		gap = tokens.gap.section,
		align = "center",
		justify = "center",
		padding = tokens.space.xxl,
	}, children)
end

-- Error visible en la UI: banner con alpha del rol `error` y borde.
-- Devuelve nil cuando no hay error: el llamador lo inserta condicionalmente.
function M.errorBanner(message: any, opts: any?): any
	local text = tostring(message or "")
	if text == "" then
		return nil
	end
	local extra = opts or {}
	local children: { any } = {
		ui.glyph({ name = "alert-triangle", size = tokens.icon.sm, color = theme.danger() }),
		ui.label({
			text = text,
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = extra.maxWidth,
			maxLines = 2,
		}),
	}
	if extra.action ~= nil then
		table.insert(children, extra.action)
	end
	return ui.row(merge({
		gap = tokens.gap.row,
		align = "center",
		paddingH = tokens.space.md,
		paddingV = tokens.space.xs,
		radius = tokens.radius.sm,
		fill = theme.errorFill(),
		border = theme.errorBorder(),
		borderWidth = 1,
	}, extra.props), children)
end

-- ── filas y tarjetas ─────────────────────────────────────────────────

-- Fila de medio (biblioteca, descubridor, agenda): carátula + columna de
-- texto + acciones. La superficie es una card con alpha y borde hairline.
--
-- `title`, `subtitle` y `extra` son las líneas de texto (de 1 a 3); `cover`
-- es el nodo de la carátula; `actions` son los botones de la fila.
function M.mediaRow(opts: any): any
	local titleWidth = opts.titleWidth
	local text: { any } = {
		ui.label({
			text = tostring(opts.title or ""),
			fontSize = tokens.font.label,
			fontWeight = "semibold",
			maxLines = 1,
			maxWidth = titleWidth,
		}),
	}
	local subtitle = tostring(opts.subtitle or "")
	if subtitle ~= "" then
		table.insert(text, ui.label({
			text = subtitle,
			fontSize = tokens.font.body,
			color = theme.muted(),
			maxLines = 1,
			maxWidth = titleWidth,
		}))
	end
	local extra = tostring(opts.extra or "")
	if extra ~= "" then
		table.insert(text, ui.label({
			text = extra,
			fontSize = tokens.font.small,
			color = theme.dim(),
			maxLines = 1,
			maxWidth = titleWidth,
		}))
	end
	local children: { any } = {
		opts.cover,
		ui.column({ gap = tokens.space.xxs, flexGrow = 1, minWidth = 0, align = "start" }, text),
	}
	for _, action in ipairs(opts.actions or {}) do
		table.insert(children, action)
	end
	return ui.row(merge({
		key = opts.key,
		width = opts.width,
		height = opts.height,
		gap = tokens.gap.row,
		padding = tokens.space.md,
		align = "center",
		fill = theme.cardFill(),
		border = theme.hairline(),
		borderWidth = 1,
		radius = tokens.radius.lg,
		opacity = opts.opacity,
		onClick = opts.onClick,
	}, opts.props), children)
end

-- Barra de estadística (géneros y notas): etiqueta, progreso y valor.
function M.statBar(opts: any): any
	local total = tonumber(opts.total) or 0
	local value = tonumber(opts.value) or 0
	local pct = if total > 0 then value / total else 0
	return ui.row({
		gap = tokens.gap.section,
		align = "center",
		width = opts.width,
	}, {
		ui.column(columns.colProps(layout.metrics.stat.labelW), {
			ui.label({ text = tostring(opts.label or ""), fontSize = tokens.font.small, color = theme.text(), maxLines = 1 }),
		}),
		ui.progress({
			progress = math.min(1, pct),
			height = tokens.space.md,
			radius = tokens.radius.pill,
			fill = opts.color,
		}),
		ui.column(columns.colProps(layout.metrics.stat.valueW), {
			ui.label({ text = tostring(opts.value or ""), fontSize = tokens.font.small, color = theme.dim(), maxLines = 1 }),
		}),
	})
end

-- ── primitivas de composición ────────────────────────────────────────

-- Fila de trabajo (filtros, toolbar): controles alineados al centro.
function M.toolbar(children: { any }, props: any?): any
	return ui.row(merge({ gap = tokens.gap.row, align = "center" }, props), children)
end

-- Fila de botones hermanos: el gap más ajustado del sistema.
function M.actions(children: { any }, props: any?): any
	return ui.row(merge({ gap = tokens.gap.inline, align = "center" }, props), children)
end

-- Campo de formulario: etiqueta arriba, control abajo.
function M.field(label: any, control: any, props: any?): any
	return ui.column(merge({ gap = tokens.gap.field, align = "stretch" }, props), { label, control })
end

-- Bloque de página: título opcional + hijos.
function M.section(title: string?, children: { any }, props: any?): any
	local nodes: { any } = {}
	if title ~= nil and title ~= "" then
		table.insert(nodes, ui.label({
			text = title,
			fontSize = tokens.font.label,
			fontWeight = "bold",
			color = theme.text(),
			maxLines = 1,
		}))
	end
	for _, child in ipairs(children) do
		table.insert(nodes, child)
	end
	return ui.column(merge({ gap = tokens.gap.section, align = "stretch" }, props), nodes)
end

-- Fila de lista: mismo padding y gap en todas las listas del plugin.
function M.listRow(children: { any }, props: any?): any
	return ui.row(merge({
		gap = tokens.gap.row,
		padding = tokens.space.md,
		align = "center",
		radius = tokens.radius.md,
	}, props), children)
end

-- Tarjeta: superficie con alpha + borde hairline, nunca un bloque opaco.
function M.card(children: { any }, props: any?): any
	return ui.column(merge({
		gap = tokens.gap.field,
		padding = tokens.space.md,
		align = "stretch",
		fill = theme.cardFill(),
		border = theme.hairline(),
		borderWidth = 1,
		radius = tokens.radius.lg,
	}, props), children)
end

-- Botón de icono: glifo Tabler, control chico, variante ghost por defecto.
function M.iconButton(glyph: string, tooltip: string, onClick: () -> (), props: any?): any
	return ui.button(merge({
		glyph = glyph,
		controlSize = tokens.control.sm,
		variant = "ghost",
		tooltip = tooltip,
		onClick = onClick,
	}, props))
end

-- Paginador: anterior / rótulo / siguiente. La rueda no llega a los
-- paneles, así que el avance de página vive acá.
function M.pager(opts: any): any
	return ui.row({
		gap = tokens.gap.section,
		padding = tokens.space.xs,
		align = "center",
		justify = "center",
	}, {
		ui.button({
			glyph = "chevron-left",
			controlSize = tokens.control.sm,
			variant = "ghost",
			enabled = opts.prevEnabled == true,
			onClick = opts.onPrev,
		}),
		ui.label({
			text = tostring(opts.label or ""),
			fontSize = tokens.font.body,
			color = theme.muted(),
			maxWidth = layout.metrics.pagerLabelW,
			maxLines = 1,
		}),
		ui.button({
			glyph = "chevron-right",
			controlSize = tokens.control.sm,
			variant = "ghost",
			enabled = opts.nextEnabled == true,
			onClick = opts.onNext,
		}),
	})
end

return M
