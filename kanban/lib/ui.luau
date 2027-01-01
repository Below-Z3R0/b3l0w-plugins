--!nonstrict
-- Primitivas visuales compartidas por las vistas. Reciben el estado por
-- parámetro; no leen `S`.
--
-- Son las primitivas de la familia (`references/design-system.md`): una
-- vista no repite un árbol de `ui.*`, pide la primitiva y sólo pasa sus
-- datos. `props` gana sobre la geometría (ancho, alto, key, padding, fill
-- o borde), pero no sobre el gap interno.

local tokens = require("./tokens.luau")
local theme = require("./theme.luau")
local format = require("./format.luau")
local prefs = require("./prefs.luau")

local T = noctalia.tr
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

-- ── piezas de superficie ─────────────────────────────────────────────

function M.dot(color: string, size: number?): any
	local px = size or tokens.labelChip.dot
	return ui.box({ width = px, height = px, radius = math.ceil(px / 2), fill = color })
end

-- Chip neutro: una superficie elevada, nunca un bloque opaco.
function M.chip(text: string, color: string?, fill: string?): any
	return ui.row({
		fill = fill or theme.alpha("surface_container_high", 0.45),
		radius = tokens.radius.md,
		paddingH = tokens.chip.padH,
		paddingV = tokens.chip.padV,
		align = "center",
	}, {
		ui.label({
			text = format.ellipsis(text, tokens.chip.maxChars),
			fontSize = tokens.font.small,
			color = color or theme.muted(),
			maxLines = 1,
		}),
	})
end

-- Chip con glifo: el dato (stars, forks) con su icono Tabler. Nunca un
-- carácter de texto en lugar de un glifo.
function M.chipWithGlyph(glyph: string, text: string, color: string?): any
	return ui.row({
		fill = theme.alpha("surface_container_high", 0.45),
		radius = tokens.radius.md,
		paddingH = tokens.chip.padH,
		paddingV = tokens.chip.padV,
		gap = tokens.space.xs,
		align = "center",
	}, {
		ui.glyph({ name = glyph, size = tokens.icon.sm, color = color or theme.muted() }),
		ui.label({
			text = format.ellipsis(text, tokens.chip.maxChars),
			fontSize = tokens.font.small,
			color = color or theme.muted(),
			maxLines = 1,
		}),
	})
end

-- Chip de estado: el tono decide el color (ok = primario, warn = terciario).
function M.statusChip(text: string, tone: string?): any
	local color = theme.muted()
	if tone == "ok" then
		color = theme.ok()
	elseif tone == "warn" then
		color = theme.warn()
	end
	return M.chip(text, color)
end

-- Los chips de label usan el color que trae el dato (GitHub): si el dato no
-- trae un color usable, cae al rol `dim`.
function M.labelChips(labels: { any }, maxChips: number): any
	local children = {}
	for index, label in ipairs(labels) do
		if index > maxChips then
			break
		end
		local color = "#" .. tostring(label.color or "")
		if string.len(tostring(label.color or "")) ~= 6 then
			color = theme.dim()
		end
		children[#children + 1] = ui.row({
			fill = theme.alpha("surface_container_high", 0.45),
			radius = tokens.radius.sm,
			paddingH = tokens.labelChip.padH,
			paddingV = tokens.labelChip.padV,
			gap = tokens.labelChip.gap,
			align = "center",
		}, {
			M.dot(color, tokens.labelChip.dot),
			ui.label({ text = tostring(label.name or ""), fontSize = tokens.labelChip.font, color = theme.muted(), maxLines = 1 }),
		})
	end
	if #labels > maxChips then
		children[#children + 1] = ui.label({ text = "+" .. tostring(#labels - maxChips), fontSize = tokens.labelChip.font, color = theme.muted() })
	end
	return ui.row({ gap = tokens.labelChip.gap, align = "center" }, children)
end

-- ── estados: loading, vacío y error ─────────────────────────────────
-- Una sola función, el mismo alto que el cuerpo (el pie no se mueve),
-- glifo + título + descripción y una acción `sm`.

function M.stateBlock(opts: any): any
	local kind = tostring(opts.kind or "empty")
	local title = tostring(opts.title or "")
	local description = opts.description
	local height = tonumber(opts.height) or 0
	local glyph = tostring(opts.glyph or "inbox")
	local color = theme.muted()
	if kind == "loading" then
		glyph = "loader"
	elseif kind == "error" then
		glyph = "alert-triangle"
		color = theme.danger()
	elseif kind == "empty" then
		glyph = "inbox"
		color = theme.dim()
	end
	local children = {
		ui.glyph({ name = glyph, size = tokens.icon.hero, color = color }),
		ui.label({
			text = title,
			fontSize = tokens.font.label,
			color = theme.text(),
			textAlign = "center",
			maxLines = 3,
		}),
	}
	if description ~= nil and description ~= "" then
		children[#children + 1] = ui.label({
			text = tostring(description),
			fontSize = tokens.font.small,
			color = theme.muted(),
			textAlign = "center",
			maxLines = 2,
		})
	end
	local actions = opts.actions
	if actions ~= nil and #actions > 0 then
		children[#children + 1] = ui.row({ gap = tokens.gap.inline, align = "center" }, actions)
	end
	return ui.column({
		height = height,
		gap = tokens.space.lg,
		align = "center",
		justify = "center",
		padding = tokens.space.xxl,
	}, children)
end

-- Estado vacío: el mismo bloque que loading/error (mismo alto, mismo
-- ritmo), con la ilustración como glifo atenuado.
function M.emptyState(illustration: boolean, height: number?): any
	if not illustration or not tokens.bool("appearance_show_empty_illustration", true) then
		return M.stateBlock({ kind = "empty", title = T("panel.empty"), height = height })
	end
	return ui.column({ height = height, gap = tokens.space.lg, align = "center", justify = "center", padding = tokens.space.xxl }, {
		ui.glyph({ name = "inbox", size = tokens.icon.hero, color = theme.dim(), opacity = 0.7 }),
		ui.label({ text = T("panel.empty"), fontSize = tokens.font.label, color = theme.muted() }),
	})
end

-- ── filas y tarjetas ─────────────────────────────────────────────────

-- Fila de lista: el padding, el gap y la superficie son de la familia.
function M.listRow(children: { any }, props: any?): any
	return ui.row(merge({
		gap = tokens.gap.row,
		padding = tokens.space.md,
		align = "center",
		radius = tokens.radius.md,
	}, props), children)
end

-- Tarjeta: superficie con alpha + hairline, nunca un bloque opaco.
function M.card(children: { any }, props: any?): any
	return ui.column(merge({
		gap = tokens.gap.field,
		padding = tokens.space.md,
		align = "stretch",
		fill = tokens.cardFill(),
		border = theme.alpha("outline_variant", 0.55),
		borderWidth = 1,
		radius = tokens.radius.lg,
	}, props), children)
end

-- Fila de trabajo: los controles de filtro y búsqueda.
function M.toolbar(children: { any }, props: any?): any
	return ui.row(merge({ gap = tokens.gap.section, align = "center" }, props), children)
end

-- Fila de botones hermanos (apply/save/cancel).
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
		table.insert(nodes, ui.label({ text = title, fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxLines = 1 }))
	end
	for _, child in ipairs(children) do
		table.insert(nodes, child)
	end
	return ui.column(merge({ gap = tokens.gap.section, align = "stretch" }, props), nodes)
end

-- El close del host se muestra sólo si el shell no lo oculta. Devuelve nil y
-- el llamador lo inserta con `if x ~= nil` (nunca en una lista literal).
function M.closeAction(tooltip: string?, onClose: (() -> ())?, key: string?): any
	local ok, value = pcall(function()
		return noctalia.getSetting("shell.show_close_buttons")
	end)
	if ok and value == false then
		return nil
	end
	return ui.button({
		key = key,
		glyph = "x",
		variant = "ghost",
		controlSize = tokens.control.sm,
		tooltip = tooltip or "",
		onClick = onClose or function() panel.close() end,
	})
end

-- Handler de hover para una fila: el estado y el render llegan del núcleo.
function M.cardHover(key: string, S: any, render: any): any
	return function(value: any)
		if not prefs.animations() then
			return
		end
		S.hovered = if value == "true" then key else nil
		render()
	end
end

-- Un solo scroll de cuerpo por vista, con alto numérico (panel de alto fijo).
function M.scrollList(rows: { any }, width: number, height: number, gap: number?): any
	if #rows == 0 then
		return M.emptyState(true, height)
	end
	return ui.scroll({
		width = width,
		key = "dash-scroll",
		height = height,
		gap = gap or tokens.spacing(),
		align = "stretch",
	}, rows)
end

-- El host no recorta un scroll con más filas que su `height`: la lista empuja
-- el pie fuera del panel. Por eso las listas se paginan al viewport.
function M.pageBounds(total: number, perPage: number, S: any): (number, number, number, number)
	local size = math.max(1, perPage)
	local pages = math.max(1, math.ceil(total / size))
	local page = math.clamp(tonumber(S.page) or 1, 1, pages)
	S.page = page
	return (page - 1) * size + 1, math.min(total, page * size), pages, page
end

function M.pager(from: number, to: number, total: number, pages: number, page: number, S: any, render: any): any
	if pages <= 1 then
		return nil
	end
	return ui.row({ height = tokens.panel.PAGER_H, gap = tokens.gap.inline, align = "center" }, {
		ui.button({
			key = "list-prev",
			glyph = "chevron-left",
			controlSize = tokens.control.sm,
			variant = "ghost",
			enabled = page > 1,
			tooltip = T("board.pager_prev"),
			onClick = function()
				S.page = math.max(1, page - 1)
				render()
			end,
		}),
		ui.label({
			text = T("board.pager", { from = tostring(from), to = tostring(to), total = tostring(total) }),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxLines = 1,
		}),
		ui.button({
			key = "list-next",
			glyph = "chevron-right",
			controlSize = tokens.control.sm,
			variant = "ghost",
			enabled = page < pages,
			tooltip = T("board.pager_next"),
			onClick = function()
				S.page = math.min(pages, page + 1)
				render()
			end,
		}),
	})
end

-- Error visible en la UI: banner con alpha del rol `error` y borde.
-- Devuelve nil cuando no hay error: el llamador lo inserta condicionalmente.
function M.errorBanner(message: any, props: any?): any
	local text = tostring(message or "")
	if text == "" then
		return nil
	end
	local extra = props or {}
	local children = {
		ui.glyph({ name = "alert-triangle", size = tokens.icon.sm, color = theme.danger() }),
		ui.label({
			text = format.ellipsis(text, tonumber(extra.maxChars) or tokens.chip.maxChars),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxLines = 2,
		}),
	}
	if extra.action ~= nil then
		children[#children + 1] = extra.action
	end
	return ui.row(merge({
		gap = tokens.gap.row,
		align = "center",
		paddingH = tokens.space.md,
		paddingV = tokens.space.xs,
		radius = tokens.radius.sm,
		fill = theme.alpha("error", 0.16),
		border = theme.alpha("error", 0.35),
		borderWidth = 1,
		height = extra.height,
	}, extra.props), children)
end

function M.metric(label: string, value: any, glyph: string, width: number, compact: boolean?): any
	local valueSize = if compact then tokens.fontScale(tokens.font.label) else tokens.fontScale(tokens.font.metric)
	local pad = if compact then tokens.space.xs else tokens.pad()
	local glyphSize = if compact then tokens.fontScale(tokens.icon.sm) else tokens.fontScale(tokens.icon.md)
	return ui.column({
		key = "metric-" .. label,
		width = width,
		gap = if compact then tokens.space.none else tokens.space.xxs,
		padding = pad,
		radius = tokens.radiusFor(),
		fill = tokens.cardFill(),
		align = "center",
	}, {
		ui.glyph({ name = glyph, size = glyphSize, color = tokens.iconColor(false) }),
		ui.label({ text = tostring(value or 0), fontSize = valueSize, fontWeight = "bold" }),
		ui.label({ text = label, fontSize = tokens.fontScale(tokens.font.micro), color = theme.muted(), maxLines = 1 }),
	})
end

return M
