--!nocheck
-- Spec de borde del tema: getColor que devuelve nil, vacío, un no-string o
-- lanza; isDarkMode que falta o miente; alfa fuera de rango; y la garantía de
-- que text()/surface()/dim() siempre salen con un color usable.

local checks = 0
local fallas: { string } = {}

local function check(condition: boolean, label: string)
	checks += 1
	if not condition then
		fallas[#fallas + 1] = label
	end
end

local function eq(actual: any, expected: any, label: string)
	checks += 1
	if actual ~= expected then
		fallas[#fallas + 1] = label .. " (esperaba " .. tostring(expected) .. ", obtuve " .. tostring(actual) .. ")"
	end
end

local function es_hex(value: any): boolean
	return type(value) == "string" and string.match(value, "^#%x%x%x%x%x%x$") ~= nil
end

-- ── stub del host ──────────────────────────────────────────────────────

local palette: { [string]: any } = {}
local dark_mode: any = false
local explode_color = false
local explode_dark = false

noctalia = {
	getColor = function(name)
		if explode_color then
			error("host roto")
		end
		return palette[name]
	end,
	isDarkMode = function()
		if explode_dark then
			error("host roto")
		end
		return dark_mode
	end,
}

local function load(colors: { [string]: any }, dark: any)
	palette = colors
	dark_mode = dark
	explode_color = false
	explode_dark = false
end

local function acceso_ok(label: string)
	for _, nombre in ipairs({ "text", "muted", "dim", "surface", "background", "elevated", "chip", "raised", "border", "accent", "selected", "ok", "warn", "danger", "info", "errorContainer" }) do
		local value = theme[nombre]()
		check(type(value) == "string" and value ~= "", label .. ": theme." .. nombre .. "() devuelve una cadena no vacía")
	end
end

-- ── tema completo ──────────────────────────────────────────────────────

load({
	surface = "#FAF4EE",
	surface_variant = "#E6DDD6",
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
}, false)

eq(theme.text(), "#575279", "tema completo: text usa on_surface")
eq(theme.surface(), "#F2E9E1", "tema completo: surface usa surface_container")
eq(theme.dim(), "#D5CAD6", "tema completo: dim usa outline_variant, no outline")
eq(theme.muted(), "#6E6A86", "tema completo: muted usa on_surface_variant")
eq(theme.role(""), nil, "tema completo: rol vacío es nil")
eq(theme.role("no_existe"), nil, "tema completo: rol inexistente es nil")

-- ── getColor devuelve nil / vacío / basura ─────────────────────────────

load({}, false)
acceso_ok("sin roles en claro")
eq(theme.text(), "on_surface", "sin roles en claro: el texto cae al nombre del rol")
eq(theme.surface(), "surface_container", "sin roles en claro: la superficie cae al nombre del rol")
check(theme.muted() ~= theme.text(), "sin roles en claro: muted se distingue del texto")
check(theme.dim() ~= theme.text(), "sin roles en claro: dim se distingue del texto")

load({ on_surface = "", on_surface_variant = "", surface = "", surface_container = "", outline_variant = "" }, false)
acceso_ok("roles vacíos")
check(theme.text() ~= "", "roles vacíos: text no devuelve la cadena vacía")
eq(theme.text(), "on_surface", "roles vacíos: text sale como el nombre del rol")
eq(theme.muted(), "on_surface_variant", "roles vacíos: muted sale como el nombre del rol")
eq(theme.dim(), "outline_variant", "roles vacíos: dim sale como el nombre del rol")

load({ on_surface = 123, on_surface_variant = {}, surface = true, surface_container = 0, outline_variant = 0 / 0 }, false)
acceso_ok("roles no-string")
eq(theme.text(), "on_surface", "roles no-string: text no usa el número")
eq(theme.surface(), "surface_container", "roles no-string: surface no usa el booleano")
eq(theme.role("surface"), nil, "roles no-string: role descarta lo que no es cadena")

explode_color = true
palette = {}
acceso_ok("getColor que lanza")
eq(theme.text(), "on_surface", "getColor que lanza: text cae al nombre del rol")
eq(theme.surface(), "surface_container", "getColor que lanza: surface cae al nombre del rol")
eq(theme.isDark(), false, "getColor que lanza no afecta a isDark")

-- ── isDarkMode ausente o mentiroso ─────────────────────────────────────

load({}, nil)
eq(theme.isDark(), false, "isDarkMode nil: asume claro")
eq(theme.text(), "on_surface", "isDarkMode nil: el texto sigue siendo el nombre del rol")

load({}, "true")
eq(theme.isDark(), false, "isDarkMode string: no enciende el modo oscuro")
eq(theme.text(), "on_surface", "isDarkMode string: el texto sigue siendo el nombre del rol")

load({}, 1)
eq(theme.isDark(), false, "isDarkMode número: no enciende el modo oscuro")

load({}, true)
eq(theme.isDark(), true, "isDarkMode true: modo oscuro")
eq(theme.text(), "on_surface", "modo oscuro sin roles: el texto sigue siendo el mismo rol")
eq(theme.surface(), "surface_container", "modo oscuro sin roles: la superficie sigue siendo la misma")
check(theme.text() ~= theme.surface(), "modo oscuro sin roles: hay contraste")

explode_dark = true
eq(theme.isDark(), false, "isDarkMode que lanza: asume claro")

-- ── alfa ───────────────────────────────────────────────────────────────

local function alfa_valida(value: string): boolean
	local numero = string.match(value, "^primary/(%d+%.%d%d)$")
	if numero == nil then
		return false
	end
	local n = tonumber(numero)
	return n ~= nil and n >= 0 and n <= 1
end

eq(theme.alpha("surface_container", 0.5), "surface_container/0.50", "alpha: dos decimales")
eq(theme.alpha("primary", 0), "primary/0.00", "alpha: 0 es el mínimo")
eq(theme.alpha("primary", 1), "primary/1.00", "alpha: 1 es el tope")
eq(theme.alpha("primary", -1), "primary/0.00", "alpha: negativo se recorta a 0")
eq(theme.alpha("primary", 2), "primary/1.00", "alpha: >1 se recorta a 1")
eq(theme.alpha("primary", 0.333), "primary/0.33", "alpha: redondea a dos decimales")
eq(theme.alpha("primary", 0.005), "primary/0.01", "alpha: redondea el medio centésimo hacia arriba")
eq(theme.alpha("", 0.5), "/0.50", "alpha: nombre vacío no rompe")

for _, valor in ipairs({ 0 / 0, 1 / 0, -1 / 0, 0.999, 1.001 }) do
	local salida = theme.alpha("primary", valor)
	check(alfa_valida(salida), "alpha: valor " .. tostring(valor) .. " queda dentro de 0..1 (" .. tostring(salida) .. ")")
end

-- ── paleta parcial ─────────────────────────────────────────────────────

load({ surface_container = "#F2E9E1", on_surface = "#575279" }, false)
eq(theme.surface(), "#F2E9E1", "paleta parcial: surface sale del rol")
eq(theme.text(), "#575279", "paleta parcial: text sale del rol")
eq(theme.muted(), "on_surface_variant", "paleta parcial: muted cae al nombre de su rol")
eq(theme.dim(), "outline_variant", "paleta parcial: dim cae al nombre de su rol")
check(theme.muted() ~= theme.text(), "paleta parcial: muted no repite el texto")

load({ surface = "#101010", on_surface = "#EEEEEE" }, true)
eq(theme.background(), "#101010", "paleta parcial oscura: background usa surface")
eq(theme.elevated(), "surface_container_high", "paleta parcial oscura: elevated cae al nombre de su rol")

-- Sin roles, cada función devuelve el NOMBRE de su rol: nunca un hex
-- inventado (un color fijo rompe el modo claro/oscuro del host).
load({}, false)
local esperados = {
	text = "on_surface",
	muted = "on_surface_variant",
	dim = "outline_variant",
	surface = "surface_container",
	background = "surface",
	border = "outline_variant",
	elevated = "surface_container_high",
	chip = "surface_container_high",
	raised = "surface_container_highest",
	accent = "primary",
	selected = "primary_container",
	ok = "primary",
	warn = "tertiary",
	danger = "error",
	info = "secondary",
	errorContainer = "error_container",
}
for nombre, rol in pairs(esperados) do
	local value = theme[nombre]()
	eq(value, rol, "sin roles: theme." .. nombre .. "() devuelve el nombre del rol")
	check(string.match(value, "^#") == nil, "sin roles: theme." .. nombre .. "() no inventa un hex")
end

if #fallas > 0 then
	for _, falla in ipairs(fallas) do
		print("   FALLA " .. falla)
	end
	error(tostring(#fallas) .. " de " .. tostring(checks) .. " checks fallaron", 0)
end
print("   " .. tostring(checks) .. "/" .. tostring(checks) .. " checks OK")
print("  OK")
