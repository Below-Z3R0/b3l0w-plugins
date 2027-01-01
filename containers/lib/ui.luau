--!strict
-- Primitivas visuales compartidas por el panel compacto y el desktop.
--
-- Sólo describe árboles `ui.*` con roles de `theme.*`: no conoce el estado
-- del plugin, no lanza procesos y no decide secciones. Las dos pantallas
-- dibujan igual porque salen del mismo lugar.
--
-- `ui.box` es hoja (no reconcilia hijos) y el `width` de un label lo
-- descarta el host: por eso las columnas van en un flex con `width` y los
-- chips son `row`, no `box`.
--
-- La escala (espacio, radio, tipografía) vive en `lib/tokens.luau`: acá no
-- se escribe un número de espaciado suelto.

local layout = require("./layout.luau")
local theme = require("./theme.luau")
local tokens = require("./tokens.luau")

local T = noctalia.tr

local M: any = {}

-- ── estado ─────────────────────────────────────────────────────────────

function M.stateColor(estado: string): string
	if estado == "running" then
		return theme.ok()
	elseif estado == "paused" then
		return theme.warn()
	end
	return theme.dim()
end

-- Color del TEXTO de un estado (chip, etiqueta): `dim` (`outline_variant`)
-- es color de borde, no de texto: en tema claro se lava sobre el chip. El
-- texto usa los roles de texto: `ok`, `warn` y `muted`.
function M.stateText(estado: string): string
	if estado == "running" then
		return theme.ok()
	elseif estado == "paused" then
		return theme.warn()
	end
	return theme.muted()
end

-- ── superficies ───────────────────────────────────────────────────────
--
-- El panel NO lleva `fill`: el host pinta la superficie y respeta la
-- transparencia del usuario. Las superficies internas son SIEMPRE alfa +
-- hairline (nunca un bloque opaco).

-- Relleno de una fila o tarjeta: superficie del host con alfa.
function M.rowFill(): string
	return theme.alpha("surface_container", 0.35)
end

-- Relleno de una tarjeta: un paso de tono más elevado.
function M.cardFill(): string
	return theme.alpha("surface_container", 0.45)
end

-- Borde de 1 px de una superficie.
function M.hairline(): string
	return theme.alpha("outline_variant", 0.55)
end

-- Relleno de la fila seleccionada: acento del tema con alfa.
function M.selectedFill(): string
	return theme.alpha("primary", 0.18)
end

-- Borde de la fila seleccionada.
function M.selectedBorder(): string
	return theme.alpha("primary", 0.35)
end

-- ── chip ───────────────────────────────────────────────────────────────

-- Chip de texto. `onClick` lo vuelve clickeable (puertos, filtros).
function M.chip(texto: string, color: string, onClick: any?): any
	return ui.row({
		fill = theme.alpha("surface_container_high", 0.6),
		radius = tokens.radius.sm,
		paddingH = tokens.space.sm,
		paddingV = tokens.space.xxs,
		align = "center",
		onClick = onClick,
		tooltip = if onClick ~= nil then texto else nil,
	}, {
		ui.label({ text = layout.ellipsis(texto, 50), fontSize = tokens.font.small, color = color }),
	})
end

-- Chip de motor: sólo aparece cuando hay más de un motor disponible; con
-- un solo binario sería ruido en cada fila. Devuelve un nodo siempre (un
-- `ui.box` invisible cuando no corresponde) para poder usarlo en literales.
function M.engineChip(engine: string, engines: { any }?): any
	local disponibles = 0
	for _, item in ipairs(engines or {}) do
		if item.available ~= false then
			disponibles += 1
		end
	end
	if disponibles < 2 or engine == nil or engine == "" then
		return ui.box({ width = 0, height = 0, opacity = 0 })
	end
	return M.chip(engine, theme.muted())
end

-- ── controles ──────────────────────────────────────────────────────────

function M.iconButton(glyph: string, tooltip: string, enabled: boolean, onClick: () -> ()): any
	return ui.button({
		glyph = glyph,
		controlSize = "sm",
		variant = "ghost",
		tooltip = tooltip,
		enabled = enabled,
		onClick = onClick,
	})
end

-- ── columnas ───────────────────────────────────────────────────────────

-- Una celda de ancho fijo: el `width` va en el flex, no en el label.
function M.celda(texto: any, ancho: number, props: any): any
	return ui.column(layout.colProps(ancho), { ui.label(layout.celdaProps(texto, props)) })
end

-- ── bloques ────────────────────────────────────────────────────────────

-- Barra con porcentaje (CPU, memoria, uso de disco).
function M.usageBar(etiqueta: string, valor: number, detalle: string, color: string): any
	return ui.column({ gap = tokens.space.xxs, flexGrow = 1 }, {
		ui.row({ gap = tokens.space.sm, align = "center", justify = "space_between" }, {
			ui.label(layout.text(etiqueta, { fontSize = tokens.font.small, color = theme.muted() })),
			ui.label(layout.text(detalle, { fontSize = tokens.font.small, color = color })),
		}),
		ui.progress({ progress = math.min(1, math.max(0, valor)), height = tokens.panel.barH, radius = tokens.panel.barRadius, fill = color }),
	})
end

-- Alto de una tarjeta de métrica: 12 de padding arriba y abajo, la línea del
-- valor (20 pt bold ≈ 28), la etiqueta (11 pt ≈ 16), una línea por detalle
-- (10 pt ≈ 15) y los gaps. Medido en la sesión real a 1920 con tema claro:
-- con 13 px por detalle la tarjeta de disco dejaba la última línea afuera.
function M.cardHeight(lineas: number): number
	return 24 + 28 + 16 + math.max(0, lineas) * 15 + 10
end

function M.metricCard(etiqueta: string, valor: string, detalle: any, color: string, ancho: number?, alto: number?): any
	local hijos: { any } = {
		ui.label(layout.text(valor, { fontSize = tokens.font.hero, fontWeight = "bold", color = color })),
		ui.label(layout.text(etiqueta, { fontSize = tokens.font.small, color = theme.muted() })),
	}
	for _, parte in ipairs(if type(detalle) == "table" then detalle else { detalle }) do
		table.insert(hijos, ui.label(layout.text(tostring(parte), { fontSize = tokens.font.micro, color = theme.muted() })))
	end
	local lineas = if type(detalle) == "table" then #detalle else 1
	return ui.column({
		width = ancho,
		height = alto or M.cardHeight(lineas),
		gap = tokens.space.hairline,
		padding = tokens.space.lg,
		radius = tokens.radius.md,
		fill = M.cardFill(),
		border = M.hairline(),
		borderWidth = 1,
	}, hijos)
end

-- Fila de títulos de columna: `celdas` es una lista de `{ texto, ancho? }`.
-- Sin ancho, la celda toma el espacio restante.
function M.tableHeader(celdas: { any }, ancho: number?): any
	-- Cabecera determinista: las celdas flexibles reciben el resto exacto del
	-- ancho de la fila. Un `ui.label`/`ui.column` con flexGrow no reparte en
	-- este host (mide el contenido), así que la cabecera se desalineaba.
	local fijos, flexibles = 0, 0
	for _, celda in ipairs(celdas) do
		if celda.ancho ~= nil then
			fijos = fijos + celda.ancho
		else
			flexibles = flexibles + 1
		end
	end
	local resto = if ancho ~= nil then math.max(40, ancho - fijos - 10 * (#celdas - 1) - 8) else nil
	local anchoFlex = if resto ~= nil and flexibles > 0 then math.floor(resto / flexibles) else nil
	local hijos: { any } = {}
	for _, celda in ipairs(celdas) do
		local texto = tostring(celda.text or celda.texto or "")
		local props = { fontSize = tokens.font.micro, color = theme.muted(), fontWeight = "semibold" }
		local w = celda.ancho or anchoFlex
		if w ~= nil then
			table.insert(hijos, M.celda(texto, w, props))
		else
			props.flexGrow = 1
			table.insert(hijos, ui.column({ flexGrow = 1, align = "stretch", gap = tokens.space.none }, {
				ui.label(layout.text(texto, props)),
			}))
		end
	end
	return ui.row({ gap = tokens.gap.row, padding = tokens.space.xs, align = "stretch" }, hijos)
end

-- ── estados ────────────────────────────────────────────────────────────
--
-- Loading, vacío y error son UNA sola función: mismo alto que el cuerpo
-- (así el pie no se mueve), glifo + título + descripción y `Retry` `sm`.

local STATE_GLYPH = { loading = "loader", empty = "box", error = "alert-triangle" }

-- `alto` es opcional: la vista que lo conoce (el cuerpo del panel) pasa su
-- propio alto para que el pie no se mueva; en una lista el bloque se ajusta
-- a su contenido.
function M.state(kind: string, titulo: string, descripcion: string?, onRetry: any?, alto: number?): any
	local hijos: { any } = {
		ui.glyph({ name = STATE_GLYPH[kind] or "box", size = tokens.panel.glyphLg, color = if kind == "error" then theme.danger() else theme.dim() }),
		ui.label({ text = titulo, fontSize = tokens.font.label, fontWeight = "semibold", color = theme.text(), maxLines = 1 }),
	}
	if descripcion ~= nil and descripcion ~= "" then
		table.insert(hijos, ui.label({ text = descripcion, fontSize = tokens.font.small, color = theme.muted(), maxLines = 2 }))
	end
	if onRetry ~= nil then
		table.insert(hijos, ui.row({ gap = tokens.gap.inline, align = "center" }, {
			ui.button({
				text = T("panel.retry"),
				controlSize = "sm",
				variant = "secondary",
				onClick = onRetry,
			}),
		}))
	end
	local base: any = {
		gap = tokens.gap.field,
		padding = tokens.space.xl,
		align = "center",
		justify = "center",
	}
	if alto ~= nil then
		base.height = alto
	end
	return ui.column(base, hijos)
end

-- El error visible en la UI: banner con alfa y borde, no sólo un log.
-- `onRetry` es opcional: con callback muestra el botón `Retry` `sm`.
function M.errorBanner(texto: string, onRetry: any?): any
	local hijos: { any } = {
		ui.glyph({ name = "alert-triangle", size = tokens.panel.glyphMd, color = theme.danger() }),
		ui.label({ text = texto, fontSize = tokens.font.body, color = theme.danger(), maxLines = 2 }),
	}
	if onRetry ~= nil then
		table.insert(hijos, ui.button({
			text = T("panel.retry"),
			controlSize = "sm",
			variant = "secondary",
			onClick = onRetry,
		}))
	end
	return ui.row({
		gap = tokens.gap.inline,
		paddingH = tokens.space.md,
		paddingV = tokens.space.sm,
		align = "center",
		radius = tokens.radius.md,
		fill = theme.alpha("error", 0.16),
		border = theme.alpha("error", 0.55),
		borderWidth = 1,
	}, hijos)
end

function M.sectionTitle(titulo: string): any
	return ui.row({ gap = tokens.gap.row, align = "stretch" }, {
		ui.label({ text = titulo, fontSize = tokens.font.title, fontWeight = "semibold" }),
	})
end

-- ── paginación ─────────────────────────────────────────────────────────

-- El pie no conoce el estado de la pantalla: recibe la página y devuelve la
-- elegida por callback. `key` es la clave i18n ("panel.page_of" o
-- "desktop.page_of"), así cada panel conserva su texto.
function M.pageFooter(key: string, page: number, pages: number, total: number, onPage: (number) -> (), ancho: number?): any
	local actual = math.max(1, math.min(page, pages))
	return ui.row({ gap = tokens.gap.row, padding = tokens.space.xxs, align = "center", width = ancho }, {
		ui.label({
			text = T(key, { page = tostring(actual), pages = tostring(pages), total = tostring(total) }),
			flexGrow = 1,
			fontSize = tokens.font.small,
			color = theme.dim(),
		}),
		ui.row({ gap = tokens.gap.row, align = "stretch" }, {
			ui.button({
				glyph = "chevron-left",
				controlSize = "sm",
				variant = "ghost",
				enabled = actual > 1,
				onClick = function()
					onPage(math.max(1, actual - 1))
				end,
			}),
			ui.button({
				glyph = "chevron-right",
				controlSize = "sm",
				variant = "ghost",
				enabled = actual < pages,
				onClick = function()
					onPage(math.min(pages, actual + 1))
				end,
			}),
		}),
	})
end

-- ── primitivas de composición ──────────────────────────────────────────
--
-- Una vista no arma una fila con `gap` numérico: pide la primitiva y ésta
-- fija el spacing una sola vez (references/design-system.md §Escala de
-- espacio). `props` personaliza geometría y estado (width, height, key,
-- fill, border, onClick) pero no el espaciado interno.

-- Fila de trabajo: input + botones a la derecha, con `ui.spacer` en el medio.
function M.toolbar(children: { any }, props: any?): any
	local base: any = { gap = tokens.gap.row, align = "center" }
	for clave, valor in pairs(props or {}) do
		base[clave] = valor
	end
	return ui.row(base, children)
end

-- Fila de botones hermanos (apply/save/cancel): el gap más ajustado.
function M.actions(children: { any }, props: any?): any
	local base: any = { gap = tokens.gap.inline, align = "center" }
	for clave, valor in pairs(props or {}) do
		base[clave] = valor
	end
	return ui.row(base, children)
end

-- Campo de formulario: label arriba, control abajo.
function M.field(label: any, control: any, props: any?): any
	local base: any = { gap = tokens.gap.field, align = "stretch" }
	for clave, valor in pairs(props or {}) do
		base[clave] = valor
	end
	return ui.column(base, { label, control })
end

-- Bloque de página: título opcional + hijos, separados por gap.section.
function M.section(title: string?, children: { any }, props: any?): any
	local nodes: { any } = {}
	if title ~= nil and title ~= "" then
		table.insert(nodes, ui.label({ text = title, fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxLines = 1 }))
	end
	for _, child in ipairs(children) do
		table.insert(nodes, child)
	end
	local base: any = { gap = tokens.gap.section, align = "stretch" }
	for clave, valor in pairs(props or {}) do
		base[clave] = valor
	end
	return ui.column(base, nodes)
end

-- Fila de lista: mismo padding y gap en todas las listas del plugin.
function M.listRow(children: { any }, props: any?): any
	local base: any = {
		gap = tokens.gap.row,
		paddingH = tokens.space.md,
		paddingV = tokens.space.sm,
		align = "center",
		radius = tokens.radius.sm,
		fill = M.rowFill(),
		border = M.hairline(),
		borderWidth = 1,
	}
	for clave, valor in pairs(props or {}) do
		base[clave] = valor
	end
	return ui.row(base, children)
end

-- Tarjeta: superficie del host con alfa, nunca un bloque sólido.
function M.card(children: { any }, props: any?): any
	local base: any = {
		gap = tokens.gap.field,
		padding = tokens.space.md,
		align = "stretch",
		fill = M.cardFill(),
		radius = tokens.radius.md,
		border = M.hairline(),
		borderWidth = 1,
	}
	for clave, valor in pairs(props or {}) do
		base[clave] = valor
	end
	return ui.column(base, children)
end

return M
