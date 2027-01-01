--!nocheck
-- Spec del design system: tokens, theme, prefs, layout y ui.
--
-- El runner inlina los módulos y el stub del host antes de este archivo, así
-- que acá los módulos son locales (tokens, keys, theme, prefs, layout, size,
-- store, kit) y `ui`/`noctalia` son los globales del stub.

local checks = 0
local failures = 0

local function fail(label, detail)
	failures += 1
	print("FALLA: " .. label .. (detail and (": " .. detail) or ""))
end

local function eq(actual, expected, label)
	checks += 1
	if actual ~= expected then
		fail(label, "esperaba " .. tostring(expected) .. ", obtuve " .. tostring(actual))
	end
end

local function ok(condition, label)
	checks += 1
	if not condition then
		fail(label, nil)
	end
end

-- ── tokens: la escala única ──────────────────────────────────────────────

eq(tokens.space.none, 0, "tokens: space.none")
eq(tokens.space.hairline, 1, "tokens: space.hairline")
eq(tokens.space.xxs, 2, "tokens: space.xxs")
eq(tokens.space.xs, 4, "tokens: space.xs")
eq(tokens.space.sm, 6, "tokens: space.sm")
eq(tokens.space.md, 8, "tokens: space.md")
eq(tokens.space.lg, 12, "tokens: space.lg")
eq(tokens.space.xl, 16, "tokens: space.xl")
eq(tokens.space.xxl, 24, "tokens: space.xxl")
eq(tokens.radius.sm, 6, "tokens: radius.sm")
eq(tokens.radius.md, 8, "tokens: radius.md")
eq(tokens.radius.lg, 12, "tokens: radius.lg")
eq(tokens.radius.xl, 16, "tokens: radius.xl")
eq(tokens.radius.pill, 999, "tokens: radius.pill")
eq(tokens.font.micro, 10, "tokens: font.micro")
eq(tokens.font.small, 11, "tokens: font.small")
eq(tokens.font.body, 12, "tokens: font.body")
eq(tokens.font.label, 13, "tokens: font.label")
eq(tokens.font.title, 16, "tokens: font.title")
eq(tokens.font.hero, 20, "tokens: font.hero")
eq(tokens.icon.sm, 16, "tokens: icon.sm")
eq(tokens.icon.md, 18, "tokens: icon.md")
eq(tokens.icon.lg, 20, "tokens: icon.lg")
eq(tokens.icon.xl, 22, "tokens: icon.xl")
eq(tokens.gap.inline, tokens.space.xs, "tokens: gap.inline")
eq(tokens.gap.field, tokens.space.xs, "tokens: gap.field")
eq(tokens.gap.row, tokens.space.sm, "tokens: gap.row")
eq(tokens.gap.section, tokens.space.md, "tokens: gap.section")
eq(tokens.gap.page, tokens.space.lg, "tokens: gap.page")
eq(tokens.row.compact, 48, "tokens: row.compact")
eq(tokens.row.cozy, 56, "tokens: row.cozy")
eq(tokens.row.comfortable, 64, "tokens: row.comfortable")
eq(tokens.layout.panelPadding, 6, "tokens: layout.panelPadding")
eq(tokens.layout.gap, 4, "tokens: layout.gap")
eq(tokens.layout.cardGap, 6, "tokens: layout.cardGap")
eq(tokens.layout.cardPaddingH, 10, "tokens: layout.cardPaddingH")
eq(tokens.layout.cardPaddingV, 8, "tokens: layout.cardPaddingV")
eq(tokens.layout.headerH, 32, "tokens: layout.headerH")
eq(tokens.layout.tabsH, 30, "tokens: layout.tabsH")
eq(tokens.layout.chipsH, 24, "tokens: layout.chipsH")
eq(tokens.layout.footerH, 24, "tokens: layout.footerH")
eq(tokens.layout.peersHeadH, 32, "tokens: layout.peersHeadH")
eq(tokens.layout.columnGap, 12, "tokens: layout.columnGap")
eq(tokens.layout.columnHeadH, 22, "tokens: layout.columnHeadH")
eq(tokens.layout.hostInset, 12, "tokens: layout.hostInset")
eq(tokens.layout.prefsLabelW, 150, "tokens: layout.prefsLabelW")
eq(tokens.layout.prefsValueW, 96, "tokens: layout.prefsValueW")
eq(tokens.layout.headerTitleW, 96, "tokens: layout.headerTitleW")
eq(tokens.layout.headerActionsW, 132, "tokens: layout.headerActionsW")

-- ── keys: la identidad y las claves de estado ───────────────────────────

eq(keys.id, "b3l0w/net", "keys: id")
eq(keys.panel, "b3l0w/net:panel", "keys: panel")
eq(keys.float, "b3l0w/net:float", "keys: float")
eq(keys.state, "b3l0w_net_state", "keys: state")
eq(keys.status, "b3l0w_net_status", "keys: status")
eq(keys.request, "b3l0w_net_request", "keys: request")
eq(keys.screen, "b3l0w_net_screen", "keys: screen")
eq(keys.netcheck, "b3l0w_net_netcheck", "keys: netcheck")
eq(keys.ping, "b3l0w_net_ping", "keys: ping")
eq(keys.exit_nodes, "b3l0w_net_exit_nodes", "keys: exit_nodes")
eq(keys.snapshot_file, "snapshot.json", "keys: snapshot_file")
eq(keys.snapshot_version, 1, "keys: snapshot_version")

-- ── theme: roles M3, sin hex ───────────────────────────────────────────
--
-- El contrato del design system: el theme NO inventa colores. Cada rol
-- vuelve al nombre del rol (lo resuelve el host en el render) y las
-- superficies se piden con alpha ("rol/0.00"), nunca con un color opaco.
local palette = {}
local dark = false

noctalia.getColor = function(name)
	return palette[name]
end
noctalia.isDarkMode = function()
	return dark
end

-- Sin paleta: cada rol cae al NOMBRE del rol. Nunca a un hex.
palette = {}
dark = false

eq(theme.text(), "on_surface", "theme: text cae al nombre del rol")
eq(theme.muted(), "on_surface_variant", "theme: muted cae al nombre del rol")
eq(theme.dim(), "outline_variant", "theme: dim cae al nombre del rol")
eq(theme.border(), "outline_variant", "theme: border cae al nombre del rol")
eq(theme.accent(), "primary", "theme: accent cae al nombre del rol")
eq(theme.ok(), "primary", "theme: ok cae al nombre del rol")
eq(theme.warn(), "tertiary", "theme: warn cae al nombre del rol")
eq(theme.danger(), "error", "theme: danger cae al nombre del rol")
eq(theme.info(), "secondary", "theme: info cae al nombre del rol")
eq(theme.warnRole(), "tertiary", "theme: warnRole es el nombre del rol del tono")
eq(theme.isDark(), false, "theme: isDark respeta al host")

-- `alpha` devuelve el sufijo del rol: nunca un color ya resuelto.
eq(theme.alpha("surface_container", 0.5), "surface_container/0.50", "theme: alpha con dos decimales")
eq(theme.alpha("primary", 2), "primary/1.00", "theme: alpha recortado por arriba")
eq(theme.alpha("primary", -1), "primary/0.00", "theme: alpha recortado por abajo")
eq(theme.alpha("primary", 0.333), "primary/0.33", "theme: alpha redondea")

-- Las superficies: un paso de tono con alpha, nunca un bloque opaco.
eq(theme.surfaceFill(), "surface_container/0.45", "theme: la card usa surface_container con alpha")
eq(theme.surfaceHighFill(), "surface_container_high/0.55", "theme: la superficie elevada usa _high con alpha")
eq(theme.chipFill(), "surface_container_high/0.65", "theme: el chip usa _high con alpha")
eq(theme.selectedFill(), "primary/0.20", "theme: la selección usa primary con alpha")
eq(theme.hairline(), "outline_variant/0.55", "theme: el borde es un hairline de outline_variant")
eq(theme.errorFill(), "error/0.16", "theme: el error se ve con su fondo")
eq(theme.warnFill(), "tertiary/0.16", "theme: el aviso se ve con su fondo")
eq(theme.skeletonFill(), "surface_container_high/0.40", "theme: el esqueleto usa una superficie tenue")

-- Con paleta: el color que el host resuelve para ese rol.
palette = {
	surface = "#FAF4EE",
	surface_container = "#F2E9E1",
	surface_container_high = "#EDE1D9",
	surface_container_highest = "#E7D9D0",
	on_surface = "#575279",
	on_surface_variant = "#6E6A86",
	outline = "#9893A5",
	outline_variant = "#D5CAD6",
	primary = "#D7827E",
	primary_container = "#F3D9D7",
	secondary = "#56949F",
	tertiary = "#286983",
	error = "#B4637A",
	error_container = "#F5D9DE",
}
dark = true

eq(theme.isDark(), true, "theme: isDark sigue al host en oscuro")
eq(theme.text(), palette.on_surface, "theme: text usa el color del host")
eq(theme.muted(), palette.on_surface_variant, "theme: muted usa el color del host")
eq(theme.dim(), palette.outline_variant, "theme: dim usa el color del host")
eq(theme.border(), palette.outline_variant, "theme: border usa el color del host")
eq(theme.accent(), palette.primary, "theme: accent usa el color del host")
eq(theme.ok(), palette.primary, "theme: ok usa el color del host")
eq(theme.warn(), palette.tertiary, "theme: warn usa el color del host")
eq(theme.danger(), palette.error, "theme: danger usa el color del host")
eq(theme.info(), palette.secondary, "theme: info usa el color del host")

-- El alpha NUNCA se aplica sobre un color resuelto: sigue siendo el rol.
eq(theme.alpha("surface_container", 0.45), "surface_container/0.45", "theme: alpha no resuelve el color")

-- ── prefs: los lectores ─────────────────────────────────────────────────

local config = {}

noctalia.getConfig = function(key)
	return config[key]
end

config = {}
eq(prefs.showLabel(), false, "prefs: showLabel apagado por defecto")
eq(prefs.panelMode(), "compact", "prefs: panelMode compacto por defecto")
eq(prefs.panelId(), "b3l0w/net:panel", "prefs: panelId compacto por defecto")
eq(prefs.density(), "cozy", "prefs: density cómoda por defecto")
eq(prefs.animations(), true, "prefs: animations prendido por defecto")
eq(prefs.glyph(), "wifi", "prefs: glyph wifi por defecto")
eq(prefs.refreshSeconds(), 20, "prefs: refreshSeconds 20 por defecto")
eq(prefs.hideWhenOffline(), false, "prefs: hideWhenOffline apagado por defecto")

-- La API vieja (snake_case) sigue igual: no la rompe el superconjunto.
eq(prefs.show_label(), true, "prefs: show_label conserva su default viejo")
eq(prefs.panel_mode(), "compact", "prefs: panel_mode conserva su default viejo")
eq(prefs.panel_id("b3l0w/net"), "b3l0w/net:panel", "prefs: panel_id conserva su firma")

config = {
	show_label = true,
	panel_mode = "float",
	density = "comfortable",
	animations = false,
	glyph = "ethernet",
	refresh_seconds = 45,
	hide_when_offline = true,
}
eq(prefs.showLabel(), true, "prefs: showLabel lee el ajuste")
eq(prefs.panelMode(), "float", "prefs: panelMode lee el ajuste")
eq(prefs.panelId(), "b3l0w/net:float", "prefs: panelId sigue el modo")
eq(prefs.panelId("otro/plugin"), "otro/plugin:float", "prefs: panelId acepta otro plugin")
eq(prefs.density(), "comfortable", "prefs: density lee el ajuste")
eq(prefs.animations(), false, "prefs: animations lee el ajuste")
eq(prefs.glyph(), "ethernet", "prefs: glyph lee el ajuste")
eq(prefs.refreshSeconds(), 45, "prefs: refreshSeconds lee el ajuste")
eq(prefs.hideWhenOffline(), true, "prefs: hideWhenOffline lee el ajuste")

config = { refresh_seconds = 1000 }
eq(prefs.refreshSeconds(), 300, "prefs: refreshSeconds recortado al máximo")
config = { refresh_seconds = 1 }
eq(prefs.refreshSeconds(), 5, "prefs: refreshSeconds recortado al mínimo")
config = { refresh_seconds = "60" }
eq(prefs.refreshSeconds(), 60, "prefs: refreshSeconds acepta un string")

-- ── layout: la API vieja y los helpers nuevos ──────────────────────────

config = {}
eq(layout.mode(), "auto", "layout: mode auto por defecto")
eq(layout.is_auto(), true, "layout: is_auto en auto")
eq(layout.row(320), nil, "layout: row no declara ancho en auto")
eq(layout.width(320), 320, "layout: width devuelve lo declarado")
eq(layout.chrome({ 32, 30, 24 }), 86, "layout: chrome suma las partes")
eq(layout.ellipsis("hola", 10), "hola", "layout: ellipsis no toca lo que entra")
eq(layout.ellipsis("hola mundo", 8), "hola mu…", "layout: ellipsis recorta")
eq(layout.text("hola", { color = "#fff" }).text, "hola", "layout: text arma las props")
eq(layout.text("hola", {}).maxLines, 1, "layout: text pone maxLines")
eq(layout.colProps(120).width, 120, "layout: colProps declara el ancho")
eq(layout.celdaProps("x", {}).maxLines, 1, "layout: celdaProps pone maxLines")
eq(layout.merge({ a = 1 }, { a = 2, b = 3 }).a, 2, "layout: merge pisa")
eq(layout.merge({ a = 1 }, { b = 3 }).b, 3, "layout: merge agrega")
eq(layout.scrollExtra(400, false).height, 400, "layout: scrollExtra con alto declarado")
eq(layout.scrollExtra(400, true).flexGrow, 1, "layout: scrollExtra con alto flexible")

config = { layout_mode = "fixed" }
eq(layout.mode(), "fixed", "layout: mode fixed cuando el ajuste lo pide")
eq(layout.is_auto(), false, "layout: is_auto en fixed")
eq(layout.row(320), 320, "layout: row declara el ancho en fixed")

config = {}
local page = layout.page({}, {})
eq(page.__name, "column", "layout: page es una column")
eq(page.props.gap, tokens.layout.gap, "layout: page usa el gap de los tokens")
eq(page.props.padding, tokens.layout.panelPadding, "layout: page usa el padding de los tokens")
eq(page.props.flexGrow, 1, "layout: page crece")

local fixedCol = layout.fixed(320, {}, {})
eq(fixedCol.__name, "column", "layout: fixed es una column")
eq(fixedCol.props.width, 320, "layout: fixed declara el ancho")

local hrow = layout.hrow({ gap = 9 }, {})
eq(hrow.__name, "row", "layout: hrow es una row")
eq(hrow.props.gap, 9, "layout: hrow acepta props")
eq(hrow.props.align, "center", "layout: hrow centra por defecto")

local scroll = layout.scroll({}, { height = 120 })
eq(scroll.__name, "scroll", "layout: scroll es un scroll")
eq(scroll.props.height, 120, "layout: scroll acepta opts")
eq(scroll.props.align, "stretch", "layout: scroll estira")

local spacer = layout.spacer()
eq(spacer.__name, "spacer", "layout: spacer es un spacer")
eq(spacer.props.flexGrow, 1, "layout: spacer empuja")

-- ── ui: las primitivas visuales ─────────────────────────────────────────

local card = kit.card({})
eq(card.__name, "column", "ui: card es una column")
eq(card.props.fill, theme.surfaceFill(), "ui: card usa el fill por defecto")
eq(card.props.radius, tokens.radius.md, "ui: card usa el radio de los tokens")
eq(card.props.border, theme.hairline(), "ui: card lleva el borde hairline")
eq(card.props.borderWidth, 1, "ui: card lleva el borde de 1 px")
eq(card.props.paddingH, tokens.layout.cardPaddingH, "ui: card usa el padding horizontal")
eq(card.props.paddingV, tokens.layout.cardPaddingV, "ui: card usa el padding vertical")
eq(card.props.gap, tokens.layout.cardGap, "ui: card usa el gap de los tokens")

local tabs = kit.tabs({ { value = "a", label = "A" }, { value = "b", label = "B" } }, "a", function() end)
eq(tabs.__name, "row", "ui: tabs es una row")
eq(#tabs.children, 2, "ui: tabs dibuja un botón por item")
eq(tabs.children[1].props.variant, "ghost", "ui: la pestaña activa es ghost")
eq(tabs.children[1].props.selected, true, "ui: la pestaña activa va marcada")
eq(tabs.children[2].props.variant, "ghost", "ui: la pestaña inactiva también es ghost")
eq(tabs.children[2].props.selected, false, "ui: la pestaña inactiva no va marcada")

local close = kit.closeAction("cerrar")
ok(close ~= nil, "ui: hay botón de cierre por defecto")
noctalia.getSetting = function()
	return false
end
eq(kit.closeAction("cerrar"), nil, "ui: sin botón si la shell oculta el cierre")
noctalia.getSetting = function()
	return nil
end

local header = kit.header("Título", "subtítulo", {})
eq(header.__name, "row", "ui: header es una row")
eq(header.children[1].children[1].props.text, "Título", "ui: header lleva el título")
eq(header.children[1].children[2].props.text, "subtítulo", "ui: header lleva el subtítulo")
eq(header.children[1].children[2].props.color, theme.muted(), "ui: el subtítulo usa el color muted")
eq(header.props.height, nil, "ui: el header no lleva alto si no se lo piden")
local headerH = kit.header("Título", "subtítulo", {}, nil, { height = 32 })
eq(headerH.props.height, 32, "ui: el header acepta el alto del presupuesto")
local headerW = kit.header("Título", "subtítulo", {}, nil, { statusWidth = 280 })
eq(headerW.children[1].children[2].props.maxWidth, 280, "ui: el subtítulo se acota con maxWidth")

local skel = kit.skeleton(3, 300)
eq(skel.__name, "column", "ui: skeleton es una column")
eq(skel.children[1].children[1].props.width, math.floor((300 * 4) / 9), "ui: skeleton calcula el ancho de la barra")
eq(kit.columnTitle("Columna", 22).props.height, 22, "ui: columnTitle lleva el alto pedido")

-- Un SOLO estado para loading / vacío / error: glifo + mensaje y, si hace
-- falta, el reintento en `sm`.
local empty = kit.state("empty", "nada", { height = 120 })
eq(empty.__name, "column", "ui: state es una column")
eq(empty.props.height, 120, "ui: state toma el alto del cuerpo")
eq(empty.children[1].children[1].props.name, "inbox", "ui: el estado vacío usa su glifo")
eq(empty.children[1].children[2].props.text, "nada", "ui: state muestra el mensaje")
eq(kit.state("loading", "leyendo").children[1].children[1].props.name, "loader", "ui: el estado de espera usa su glifo")
local failed = kit.state("error", "boom", { onRetry = function() end, retryText = "Reintentar" })
eq(failed.children[1].children[1].props.name, "alert-circle", "ui: el estado de error usa su glifo")
eq(failed.children[2].props.text, "Reintentar", "ui: el error ofrece reintentar")
eq(failed.children[2].props.controlSize, "sm", "ui: el reintento es sm")
eq(failed.children[2].props.variant, "secondary", "ui: el reintento es secondary")
-- El error visible: el bloque del tono, con su fondo y su borde.
local errBlock = failed.children[1]
eq(errBlock.props.fill, theme.errorFill(), "ui: el error tiene el fondo del tono")
eq(errBlock.props.border, theme.danger(), "ui: el error tiene el borde del rol")
eq(errBlock.children[2].props.color, theme.danger(), "ui: el texto del error usa el rol de peligro")

-- El paginador: prev/next ghost y el contador de página.
local pager = kit.pager(2, 5, function() end, function() end)
eq(pager.__name, "row", "ui: pager es una row")
eq(pager.children[2].props.text, "2/5", "ui: pager muestra la página y el total")
eq(pager.children[1].props.variant, "ghost", "ui: el botón anterior es ghost")
eq(pager.children[3].props.variant, "ghost", "ui: el botón siguiente es ghost")
eq(pager.children[1].props.enabled, true, "ui: el botón anterior está habilitado en la página 2")
eq(kit.pager(1, 5, function() end, function() end).children[1].props.enabled, false, "ui: el botón anterior se deshabilita en la primera página")
eq(kit.pager(5, 5, function() end, function() end).children[3].props.enabled, false, "ui: el botón siguiente se deshabilita en la última página")

-- Las primitivas de composición de la familia.
eq(kit.toolbar({}, {}).__name, "row", "ui: toolbar es una row")
eq(kit.toolbar({}, {}).props.gap, tokens.gap.row, "ui: toolbar usa el gap de la familia")
eq(kit.actions({}, {}).props.gap, tokens.gap.inline, "ui: actions usa el gap inline")
eq(kit.statusChip("ok", "ok").props.radius, tokens.radius.pill, "ui: statusChip es una pastilla")
eq(kit.chip("x").props.fill, theme.chipFill(), "ui: el chip usa una superficie con alpha")
eq(kit.metric("etiqueta", "valor", {}).__name, "column", "ui: metric es una card")
eq(kit.metric("etiqueta", "valor", { width = 100 }).props.width, 100, "ui: metric acepta el ancho calculado")
eq(kit.footer("pie").children[1].props.text, "pie", "ui: footer lleva el texto")
eq(kit.chip("x").props.radius, tokens.radius.pill, "ui: chip es una pastilla")

local iconButton = kit.iconButton("wifi", "tooltip", function() end)
eq(iconButton.__name, "button", "ui: iconButton es un botón")
eq(iconButton.props.glyph, "wifi", "ui: iconButton lleva el glyph")
eq(iconButton.props.tooltip, "tooltip", "ui: iconButton lleva el tooltip")
eq(iconButton.props.variant, "ghost", "ui: iconButton es ghost por defecto")

print("checks: " .. tostring(checks))
print("fallas: " .. tostring(failures))
