--!strict
-- Primitivas visuales del panel: header, cards, filas, banners, estados, tabs.
--
-- Las pantallas componen con estos helpers; no repiten árboles de `ui.*`.
-- Los números salen de `tokens`, los colores de `theme` y las preferencias
-- de `prefs`: una vista nueva no lleva literales de padding ni de color.
--
-- Superficies: la raíz del panel NO lleva `fill` (el host pinta la
-- superficie); las cards son alpha + radio + borde de 1 px; la selección usa
-- `primary` con alpha; la sidebar va sin fill, con borde y radio.

local tokens = require("./tokens.luau")
local theme = require("./theme.luau")
local prefs = require("./prefs.luau")

local M = {}

-- El padding vertical de una fila, según la densidad elegida.
local function pad(): number
	return tokens.densityFor(prefs.density()).pad
end

-- ── cabecera ─────────────────────────────────────────────────────────

-- La cabecera de una vista: título, subtítulo opcional y acciones a la derecha.
function M.header(title: string, subtitle: string?, actions: { any }?): any
	local left: { any } = {
		ui.label({ text = title, fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), flexGrow = 1 }),
	}
	if subtitle ~= nil and subtitle ~= "" then
		table.insert(left, ui.label({ text = subtitle, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }))
	end
	return ui.row({ gap = tokens.gap.row, align = "center", justify = "space_between" }, {
		ui.column({ gap = tokens.space.xxs, flexGrow = 1 }, left),
		ui.row({ gap = tokens.gap.inline, align = "center" }, actions or {}),
	})
end

-- El botón de cerrar: nil si el usuario apagó los botones de la shell.
-- El llamador lo inserta con `if` (una lista literal con nil deja un hueco).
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

-- ── bloques ──────────────────────────────────────────────────────────

-- Un bloque con título.
function M.section(title: string, children: { any }): any
	local nodes: { any } = {
		ui.label({ text = title, fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	for _, child in ipairs(children) do
		table.insert(nodes, child)
	end
	return ui.column({ gap = tokens.gap.section, align = "stretch" }, nodes)
end

-- Una fila de opción: texto a la izquierda, control a la derecha.
function M.settingRow(label: string, description: string?, control: any): any
	local text: { any } = {
		ui.label({ text = label, fontSize = tokens.font.body, fontWeight = "medium", color = theme.text(), maxLines = 1 }),
	}
	if description ~= nil and description ~= "" then
		table.insert(text, ui.label({ text = description, fontSize = tokens.font.small, color = theme.muted(), maxLines = 2 }))
	end
	return ui.row({ gap = tokens.gap.row, align = "center", paddingV = pad() }, {
		ui.column({ gap = tokens.space.xxs, flexGrow = 1 }, text),
		control,
	})
end

-- Una fila de trabajo: input + botones a la derecha. El gap interno lo fija
-- la primitiva; una vista no lo repite.
function M.toolbar(children: { any }, props: any?): any
	local out: any = { gap = tokens.gap.row, align = "center" }
	for key, value in pairs(props or {}) do
		out[key] = value
	end
	return ui.row(out, children)
end

-- Una fila de botones hermanos (apply/save/cancel): el gap más ajustado.
function M.actions(children: { any }, props: any?): any
	local out: any = { gap = tokens.gap.inline, align = "center" }
	for key, value in pairs(props or {}) do
		out[key] = value
	end
	return ui.row(out, children)
end

-- Un campo: etiqueta arriba, control abajo.
function M.field(label: any, control: any, props: any?): any
	local out: any = { gap = tokens.gap.field, align = "stretch" }
	for key, value in pairs(props or {}) do
		out[key] = value
	end
	return ui.column(out, { label, control })
end

-- Una card: fondo con alpha y radio, nunca un bloque opaco. El borde es un
-- hairline de `outline_variant` con alpha.
function M.card(children: { any }, opts: any?): any
	local p = if type(opts) == "table" then opts else {}
	return ui.column({
		gap = p.gap or tokens.gap.field,
		padding = p.padding or tokens.space.md,
		align = "stretch",
		fill = p.fill or theme.alpha("surface_container", 0.5),
		radius = p.radius or tokens.radius.md,
		border = p.border or theme.alpha("outline_variant", 0.55),
		borderWidth = p.borderWidth or 1,
	}, children)
end

-- Un chip: una etiqueta corta con fondo tenue.
function M.chip(text: string, color: string?): any
	return ui.row({
		paddingH = tokens.space.sm,
		paddingV = tokens.space.xxs,
		gap = tokens.gap.inline,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.6),
		radius = tokens.radius.pill,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = color or theme.muted(), maxLines = 1 }),
	})
end

-- Un chip de estado: `ok` (backend listo), `warn` (fallback), `error`.
function M.statusChip(text: string, tone: string?): any
	local color = theme.muted()
	if tone == "ok" then
		color = theme.ok()
	elseif tone == "warn" then
		color = theme.warn()
	elseif tone == "error" then
		color = theme.danger()
	end
	return ui.row({
		paddingH = tokens.space.sm,
		paddingV = tokens.space.xxs,
		gap = tokens.gap.inline,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.6),
		radius = tokens.radius.pill,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = color, maxLines = 1 }),
	})
end

-- Una métrica: etiqueta, valor grande y detalle.
function M.metric(label: string, value: string, detail: string?): any
	return M.card({
		ui.label({ text = label, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
		ui.label({ text = value, fontSize = tokens.font.hero, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
		ui.label({ text = detail or "", fontSize = tokens.font.micro, color = theme.dim(), maxLines = 1 }),
	}, { padding = tokens.space.md })
end

-- Una fila de lista: título, subtítulo y texto final.
function M.listRow(title: string, subtitle: string, trailing: string?): any
	return ui.row({ gap = tokens.gap.row, align = "center", padding = pad(), radius = tokens.radius.sm }, {
		ui.column({ gap = tokens.space.xxs, flexGrow = 1 }, {
			ui.label({ text = title, fontSize = tokens.font.body, fontWeight = "medium", color = theme.text(), maxLines = 1 }),
			ui.label({ text = subtitle, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
		}),
		ui.label({ text = trailing or "", fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
	})
end

-- Un aviso con borde: error, warning o info. El fondo es el tono con alpha
-- bajo y el borde del mismo tono: el error se ve en la UI, no sólo en el log.
function M.banner(text: string, tone: string?, actions: { any }?): any
	local role = "outline_variant"
	local labelColor = theme.muted()
	if tone == "error" then
		role = "error"
		labelColor = theme.danger()
	elseif tone == "warning" then
		role = theme.warnRole()
		labelColor = theme.warn()
	elseif tone == "info" then
		role = "secondary"
		labelColor = theme.info()
	end
	local nodes: { any } = {
		ui.label({ text = text, fontSize = tokens.font.small, color = labelColor, maxLines = 3, flexGrow = 1 }),
	}
	for _, action in ipairs(actions or {}) do
		table.insert(nodes, action)
	end
	return ui.row({
		gap = tokens.gap.row,
		align = "center",
		padding = tokens.space.md,
		radius = tokens.radius.sm,
		fill = theme.alpha(role, 0.16),
		border = theme.alpha(role, 0.55),
		borderWidth = 1,
	}, nodes)
end

-- ── estados ─────────────────────────────────────────────────────────
--
-- Una sola función para carga, vacío y error: el bloque tiene SIEMPRE el
-- mismo alto que el cuerpo (el pie no se mueve), glifo + título + descripción
-- y, si hay acción, un botón `sm`.
--
-- `height` es el alto del cuerpo: lo pasa la vista (el contexto lo tiene),
-- así el estado vacío ocupa la misma caja que la lista y el pie no salta.

function M.state(kind: string, title: string, description: string?, action: any?, height: number?): any
	local glyph = "inbox"
	local glyphColor = theme.dim()
	local titleColor = theme.text()
	if kind == "loading" then
		glyph = "loader"
	elseif kind == "error" then
		glyph = "alert-circle"
		glyphColor = theme.danger()
		titleColor = theme.danger()
	end
	local nodes: { any } = {
		ui.glyph({ name = glyph, size = tokens.icon.xl, color = glyphColor }),
		ui.label({ text = title, fontSize = tokens.font.label, fontWeight = "medium", color = titleColor, textAlign = "center", maxLines = 2 }),
	}
	if description ~= nil and description ~= "" then
		table.insert(nodes, ui.label({
			text = description,
			fontSize = tokens.font.small,
			color = theme.muted(),
			textAlign = "center",
			maxLines = 3,
		}))
	end
	if action ~= nil then
		table.insert(nodes, action)
	end
	return ui.column({
		height = height,
		gap = tokens.space.xs,
		padding = tokens.space.lg,
		align = "center",
		justify = "center",
	}, nodes)
end

-- Una lista larga se PAGINA por alto medido: el host no recorta el contenido
-- de un `ui.scroll`, así que una lista que excede el viewport se pinta
-- completa sobre el pie y el scroll deja de servir.
--
-- `entries` son `{ node, height }` en el orden en que se dibujan; `reserved`
-- es el alto que ya ocupan los bloques fijos de la vista (la barra de
-- perfiles, un aviso).
--
-- Devuelve DOS valores: los nodos de la página actual y el nodo del
-- paginador (`nil` si la lista entra en una página). El paginador se
-- devuelve aparte para que una vista lo dibuje al FINAL de todo su
-- contenido (los filtros, por ejemplo, siguen con los nodos vivos).
function M.paged(ctx: any, entries: { { node: any, height: number } }, reserved: number): ({ any }, any?)
	local pager = ctx.pager
	local available = (tonumber(ctx.viewport) or 0) - (tonumber(reserved) or 0)
	if available < tokens.space.xl then
		available = tokens.space.xl
	end
	local pages = pager.pack(entries, available, ctx.gap)
	-- Si hay más de una página, el paginador ocupa su fila: se repaga con
	-- ese alto reservado para que la última fila no caiga sobre el pie.
	if #pages > 1 then
		local pagerH = tokens.layout.pagerH + ctx.gap
		pages = pager.pack(entries, available - pagerH, ctx.gap)
	end
	local total = #pages
	local page = pager.clamp(ctx.page, total)
	local nodes = pages[page] or {}
	if total <= 1 then
		return nodes, nil
	end
	local control = M.pager(page, total, function()
		ctx.setPage(page - 1)
	end, function()
		ctx.setPage(page + 1)
	end)
	return nodes, control
end

-- El estado de una lista vacía: carga si el backend todavía no publicó,
-- vacío si ya respondió y no hay nada que mostrar.
function M.listEmpty(ctx: any, message: string, description: string?): any
	if ctx.data.phase == "loading" then
		return M.loadingState(ctx.stateHeight)
	end
	return M.emptyState(message, description, ctx.stateHeight)
end

-- El botón de reintentar: `sm`, `secondary`.
function M.retryAction(label: string, onRetry: () -> ()): any
	return ui.button({
		text = label,
		controlSize = "sm",
		variant = "secondary",
		onClick = onRetry,
	})
end

function M.emptyState(message: string, description: string?, height: number?): any
	return M.state("empty", message, description, nil, height)
end

function M.errorState(message: string, description: string?, height: number?): any
	return M.state("error", message, description, nil, height)
end

function M.loadingState(height: number?): any
	return M.state("loading", "…", nil, nil, height)
end

-- ── pie y navegación ─────────────────────────────────────────────────

function M.footer(text: string): any
	return ui.row({ gap = tokens.gap.row, align = "center", paddingV = tokens.space.xs }, {
		ui.label({ text = text, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1, flexGrow = 1 }),
	})
end

function M.spacer(): any
	return ui.spacer({ flexGrow = 1 })
end

-- Una fila de pestañas: siempre `ghost` + `selected`. Un `primary` en una
-- fila de tabs compite con el acento de la vista.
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

-- Un paginador: página actual sobre el total. Sin él no hay forma de llegar
-- al final de una lista larga.
function M.pager(page: number, total: number, onPrev: () -> (), onNext: () -> ()): any
	return ui.row({ gap = tokens.gap.row, align = "center", justify = "center" }, {
		ui.button({ key = "pager-prev", glyph = "chevron-left", variant = "ghost", controlSize = "sm", enabled = page > 1, onClick = onPrev }),
		ui.label({ text = tostring(page) .. " / " .. tostring(total), fontSize = tokens.font.small, color = theme.muted() }),
		ui.button({ key = "pager-next", glyph = "chevron-right", variant = "ghost", controlSize = "sm", enabled = page < total, onClick = onNext }),
	})
end

return M
