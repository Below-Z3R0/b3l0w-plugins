--!strict
-- Primitivas visuales de b3l0w/audit. Las pantallas componen con estas; no
-- repiten árboles de `ui.*`.
--
-- El color sale de `theme` (roles M3, nunca hex) y el espaciado de
-- `tokens`. Si falta una primitiva, se agrega acá: una vista no arma su
-- propio header, su propio banner ni su propio estado.
--
-- Ver `references/design-system.md` de la skill `noctalia-plugin-development`.

local theme = require("./theme.luau")
local tokens = require("./tokens.luau")

local M = {}

-- `props` gana sobre la geometría de la primitiva; el gap interno NO.
local function merge(base: any, extra: any?): any
	local out: any = {}
	for key, value in pairs(base) do
		out[key] = value
	end
	for key, value in pairs(extra or {}) do
		out[key] = value
	end
	return out
end

-- ── cabecera y cromo ────────────────────────────────────────────────────

-- La cabecera del panel: glifo + título + subtítulo a la izquierda, acciones
-- a la derecha. `opts.glyph`/`opts.glyphColor` son opcionales.
function M.header(title: string, subtitle: string?, actions: { any }?, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	local left: { any } = {}
	if p.glyph ~= nil then
		table.insert(left, ui.glyph({
			name = p.glyph,
			size = p.glyphSize or tokens.icon.md,
			color = p.glyphColor or theme.text(),
		}))
	end
	table.insert(left, ui.label({
		text = title,
		fontSize = tokens.font.title,
		fontWeight = "semibold",
		color = theme.text(),
		maxLines = 1,
	}))
	if subtitle ~= nil and subtitle ~= "" then
		table.insert(left, ui.label({
			text = subtitle,
			fontSize = tokens.font.small,
			color = p.subtitleColor or theme.muted(),
			maxLines = 1,
		}))
	end
	return ui.row({
		gap = tokens.space.md,
		padding = tokens.space.sm,
		align = "center",
	}, {
		ui.row({ gap = tokens.space.sm, align = "center" }, left),
		ui.spacer({ flexGrow = 1 }),
		ui.row({ gap = tokens.space.xs, align = "center" }, actions or {}),
	})
end

-- El botón de cierre del host. Devuelve nil si `shell.show_close_buttons`
-- está apagado: un nil en una lista literal corta `ipairs`.
--
-- El glifo es "x": "close" NO existe en la fuente del host (gate de glyphs).
function M.closeAction(tooltip: string?, onClose: (() -> ())?): any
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
		onClick = onClose or function()
			panel.close()
		end,
	})
end

-- Un botón de sólo ícono (acciones de cabecera y de fila).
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

-- ── chips y banners ─────────────────────────────────────────────────────

-- Una pastilla: superficie con alpha, nunca opaca.
function M.chip(text: string, color: string?, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	return ui.row({
		paddingH = tokens.space.sm,
		paddingV = tokens.space.xxs,
		align = "center",
		fill = p.fill or theme.chipFill(),
		radius = tokens.radius.pill,
	}, {
		ui.label({
			text = text,
			fontSize = tokens.font.micro,
			color = color or theme.muted(),
			maxLines = 1,
		}),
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

-- Un banner de tono: superficie con alpha + borde de 1 px (hairline).
-- `tone` = "error" | "warn". La acción opcional va a la derecha.
function M.banner(tone: string, message: string, action: any?, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	local isError = tone == "error"
	local color = if isError then theme.danger() else theme.warn()
	local fill = if isError then theme.errorFill() else theme.warnFill()
	local border = if isError then theme.errorBorder() else theme.warnBorder()
	local nodes: { any } = {
		ui.glyph({ name = "alert-triangle", size = tokens.icon.sm, color = color }),
		ui.label({
			text = message,
			fontSize = tokens.font.small,
			color = color,
			maxLines = 2,
			flexGrow = 1,
		}),
	}
	if action ~= nil then
		table.insert(nodes, action)
	end
	return ui.row({
		gap = tokens.space.md,
		padding = tokens.space.md,
		align = "center",
		fill = fill,
		border = border,
		borderWidth = 1,
		radius = tokens.radius.md,
		width = p.width,
	}, nodes)
end

-- ── composición ─────────────────────────────────────────────────────────

-- Fila de trabajo: controles a la derecha, `spacer` en el medio.
function M.toolbar(children: { any }, props: any?): any
	return ui.row(merge({ gap = tokens.gap.row, align = "center" }, props), children)
end

-- Fila de botones hermanos: el gap más ajustado del sistema.
function M.actions(children: { any }, props: any?): any
	return ui.row(merge({ gap = tokens.gap.inline, align = "center" }, props), children)
end

-- Campo de formulario: label arriba, control abajo.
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
			fontWeight = "semibold",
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
		paddingH = tokens.layout.rowPaddingH,
		paddingV = tokens.layout.rowPaddingV,
		align = "center",
		radius = tokens.radius.md,
	}, props), children)
end

-- Tarjeta: superficie con alpha + radio + borde de 1 px. Nunca un bloque
-- opaco.
function M.card(children: { any }, props: any?): any
	local p = type(props) == "table" and props or {}
	return ui.column(merge({
		gap = p.gap or tokens.gap.field,
		paddingH = p.paddingH or tokens.layout.cardPaddingH,
		paddingV = p.paddingV or tokens.layout.cardPaddingV,
		align = "stretch",
		fill = p.fill or theme.cardFill(),
		border = p.border or theme.hairline(),
		borderWidth = 1,
		radius = tokens.radius.md,
	}, props), children)
end

-- ── estados ─────────────────────────────────────────────────────────────

-- UN solo estado para loading / vacío / error: mismo alto que el cuerpo (el
-- pie no se mueve), glifo + título + descripción y, si hace falta, `Retry`
-- en `sm`.
--
-- `kind`: "loading" | "empty" | "error". `opts.tone` = "warn" pinta el bloque
-- de error con el tono de aviso en vez del de error.
function M.state(kind: string, message: string, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	local isError = kind == "error"
	local tone = p.tone or (if isError then "error" else "none")
	local color = theme.dim()
	local glyph = p.glyph or "inbox"
	if isError then
		color = theme.danger()
		glyph = p.glyph or "alert-circle"
	elseif kind == "loading" then
		glyph = p.glyph or "loader"
	elseif kind == "empty" then
		glyph = p.glyph or "shield-check"
	end

	local block: any
	if isError then
		local warn = tone == "warn"
		block = ui.row({
			gap = tokens.gap.row,
			align = "center",
			padding = tokens.space.md,
			radius = tokens.radius.md,
			fill = if warn then theme.warnFill() else theme.errorFill(),
			border = if warn then theme.warnBorder() else theme.errorBorder(),
			borderWidth = 1,
			width = p.width,
		}, {
			ui.glyph({ name = glyph, size = tokens.icon.sm, color = if warn then theme.warn() else color }),
			ui.label({
				text = message,
				fontSize = tokens.font.small,
				color = if warn then theme.warn() else color,
				maxLines = 3,
				flexGrow = 1,
			}),
		})
	else
		block = ui.column({ gap = tokens.gap.field, align = "center" }, {
			ui.glyph({ name = glyph, size = tokens.icon.xl, color = color }),
			ui.label({
				text = message,
				fontSize = tokens.font.body,
				color = color,
				textAlign = "center",
				maxLines = 2,
			}),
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
	-- El botón de reintento sólo aparece si el llamador pasa la acción Y el
	-- texto (el i18n es del panel, no de la primitiva).
	if p.onRetry ~= nil and p.retryText ~= nil then
		table.insert(nodes, ui.button({
			text = tostring(p.retryText),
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

-- ── paginador ───────────────────────────────────────────────────────────

-- El paginador de una lista larga: `‹ 2/5 ›`. El host no recorta un scroll
-- sin tope, así que la lista se pagina por el alto medido.
function M.pager(page: number, pages: number, onPrev: (() -> ())?, onNext: (() -> ())?, opts: any?): any
	local p = type(opts) == "table" and opts or {}
	local label = p.label
	if label == nil then
		label = tostring(page) .. "/" .. tostring(pages)
	end
	return ui.row({
		gap = tokens.gap.inline,
		align = "center",
		justify = "center",
		paddingH = tokens.space.sm,
	}, {
		ui.button({
			glyph = "chevron-left",
			controlSize = "sm",
			variant = "ghost",
			enabled = page > 1,
			onClick = function()
				if onPrev ~= nil then
					onPrev()
				end
			end,
		}),
		ui.label({
			text = tostring(label),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxLines = 1,
		}),
		ui.button({
			glyph = "chevron-right",
			controlSize = "sm",
			variant = "ghost",
			enabled = page < pages,
			onClick = function()
				if onNext ~= nil then
					onNext()
				end
			end,
		}),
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

-- El pie del panel: los textos de estado a la izquierda.
function M.footer(children: { any }, props: any?): any
	return ui.row(merge({ gap = tokens.gap.row, align = "center" }, props), children)
end

return M
