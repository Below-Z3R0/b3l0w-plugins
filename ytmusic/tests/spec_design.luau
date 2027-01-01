--!nocheck
-- Contract del design system (P10) para b3l0w/ytmusic.
--
-- Afirma lo que NO se ve en un screenshot pero define el acabado:
--   - el theme es roles-only: sin hex, sin mezcla de colores y con el nombre
--     del rol como fallback (lo resuelve el host);
--   - `theme.alpha(rol, a)` devuelve "rol/0.00", nunca un color resuelto;
--   - la escala de tokens es la de la familia;
--   - carga/vacío/error son UNA sola función con el mismo alto.

local checks = 0

local function eq(actual, esperado, etiqueta)
	checks += 1
	if actual ~= esperado then
		error(etiqueta .. ": esperaba " .. tostring(esperado) .. ", obtuve " .. tostring(actual))
	end
end

local function ok(condicion, etiqueta)
	checks += 1
	if not condicion then
		error(etiqueta .. ": no se cumple")
	end
end

-- ── 1. el theme es roles-only ─────────────────────────────────────────
--
-- El host stub resuelve cualquier rol a un color: se apaga para medir el
-- FALLBACK, que según el contrato es el nombre del rol (no un hex fijo).
local getColorOriginal = noctalia.getColor
noctalia.getColor = function() return nil end

eq(theme.text(), "on_surface", "theme: el texto cae al rol on_surface")
eq(theme.muted(), "on_surface_variant", "theme: el muted cae al rol on_surface_variant")
eq(theme.dim(), "outline_variant", "theme: el dim cae al rol outline_variant")
eq(theme.border(), "outline_variant", "theme: el borde cae al rol outline_variant")
eq(theme.surface(), "surface_container", "theme: la superficie cae al rol surface_container")
eq(theme.chip(), "surface_container_high", "theme: el chip cae al rol surface_container_high")
eq(theme.raised(), "surface_container_highest", "theme: la elevada cae al rol surface_container_highest")
eq(theme.accent(), "primary", "theme: el acento cae al rol primary")
eq(theme.selected(), "primary_container", "theme: la seleccion cae al rol primary_container")
eq(theme.ok(), "primary", "theme: el ok cae al rol primary")
eq(theme.warn(), "tertiary", "theme: el warn cae al rol tertiary")
eq(theme.danger(), "error", "theme: el danger cae al rol error")
eq(theme.info(), "secondary", "theme: el info cae al rol secondary")
eq(theme.warnRole(), "tertiary", "theme: el tono warn tiene nombre de rol")

-- El alpha viaja como sufijo del rol, nunca sobre un color resuelto.
eq(theme.alpha("primary", 0.2), "primary/0.20", "alpha: sufijo con dos decimales")
eq(theme.alpha("surface_container", 0.35), "surface_container/0.35", "alpha: superficie")
eq(theme.alpha("primary", 5), "primary/1.00", "alpha: el techo es 1")
eq(theme.alpha("primary", -1), "primary/0.00", "alpha: el piso es 0")
eq(theme.alpha("outline_variant", 0.55), "outline_variant/0.55", "alpha: el borde")

-- Las superficies del contrato: alpha + hairline, nunca un color opaco.
eq(theme.cardFill(), "surface_container/0.35", "card: superficie_container alpha")
eq(theme.raisedFill(), "surface_container_high/0.45", "barra: surface_container_high alpha")
eq(theme.placeholderFill(), "surface_container/0.45", "placeholder: alpha")
eq(theme.selectionFill(), "primary/0.20", "seleccion: primary 0.20")
eq(theme.selectionBorder(), "primary/0.35", "seleccion: borde primary 0.35")
eq(theme.hairline(), "outline_variant/0.55", "hairline: outline_variant 0.55")
eq(theme.errorFill(), "error/0.16", "error: banner error/0.16")
eq(theme.errorBorder(), "error/0.45", "error: borde del banner")

noctalia.getColor = getColorOriginal

-- Con el host resuelto, el tema devuelve el color del rol (no un hex fijo
-- escrito en el codigo): el valor sale del host.
local colorResuelto = theme.text()
ok(colorResuelto == "#808080", "theme: con el host resuelto devuelve el color del rol")

-- ── 2. la escala de tokens es la de la familia ───────────────────────
eq(tokens.space.none, 0, "space: none")
eq(tokens.space.hairline, 1, "space: hairline")
eq(tokens.space.xxs, 2, "space: xxs")
eq(tokens.space.xs, 4, "space: xs")
eq(tokens.space.sm, 6, "space: sm")
eq(tokens.space.md, 8, "space: md")
eq(tokens.space.lg, 12, "space: lg")
eq(tokens.space.xl, 16, "space: xl")
eq(tokens.space.xxl, 24, "space: xxl")
eq(tokens.radius.sm, 6, "radius: sm")
eq(tokens.radius.md, 8, "radius: md")
eq(tokens.radius.lg, 12, "radius: lg")
eq(tokens.radius.xl, 16, "radius: xl")
eq(tokens.radius.pill, 999, "radius: pill")
eq(tokens.font.micro, 10, "font: micro")
eq(tokens.font.small, 11, "font: small")
eq(tokens.font.body, 12, "font: body")
eq(tokens.font.label, 13, "font: label")
eq(tokens.font.title, 16, "font: title")
eq(tokens.font.hero, 20, "font: hero")
eq(tokens.gap.inline, tokens.space.xs, "gap: inline")
eq(tokens.gap.field, tokens.space.xs, "gap: field")
eq(tokens.gap.row, tokens.space.sm, "gap: row")
eq(tokens.gap.section, tokens.space.md, "gap: section")
eq(tokens.gap.page, tokens.space.lg, "gap: page")
eq(tokens.gapValue("no-existe"), tokens.gap.row, "gap: fallback a row")

-- ── 3. estados: una sola función, mismo alto ─────────────────────────
local alto = 452
local cargando = kit.state({ kind = "loading", title = "Cargando", height = alto })
local vacio = kit.state({ kind = "empty", title = "Nada", height = alto })
local errorEstado = kit.state({ kind = "error", title = "Falla", height = alto })

eq(cargando.props.height, alto, "estado: la carga tiene el alto del cuerpo")
eq(vacio.props.height, alto, "estado: el vacio tiene el alto del cuerpo")
eq(errorEstado.props.height, alto, "estado: el error tiene el alto del cuerpo")

-- El error se ve en la UI: superficie del error con borde, no un bloque opaco.
local banner = errorEstado.children[1]
eq(banner.props.fill, "error/0.16", "estado: el error es un banner error/0.16")
eq(banner.props.border, "error/0.45", "estado: el banner de error lleva borde")
eq(banner.props.borderWidth, 1, "estado: el borde del banner es de 1 px")

-- La primitiva de lista: la geometría vive en ui.luau, no en las vistas.
local fila = kit.listRow({})
eq(fila.props.gap, tokens.gap.row, "listRow: el gap es el de la familia")
eq(fila.props.paddingH, tokens.space.md, "listRow: el padding horizontal")
eq(fila.props.paddingV, tokens.space.sm, "listRow: el padding vertical")
eq(fila.props.radius, tokens.radius.sm, "listRow: el radio")

-- La tarjeta: superficie con alpha y borde, nunca un bloque opaco.
local tarjeta = kit.card({})
eq(tarjeta.props.fill, "surface_container/0.35", "card: superficie con alpha")
eq(tarjeta.props.border, "outline_variant/0.55", "card: borde hairline")
eq(tarjeta.props.borderWidth, 1, "card: borde de 1 px")

print("   " .. tostring(checks) .. "/" .. tostring(checks) .. " checks OK")
print("  design OK")
