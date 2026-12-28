--!nocheck
-- Spec del modulo puro de etiquetas legibles (P12c): paridad es/en de curvas y
-- valores enum medidos con `umbriel config schema --json`, fallback prettify,
-- label/curve y badge corto de la fuente.

local ok = 0
local fallas = 0

local function check(nombre, cond, detalle)
	if cond then
		ok += 1
		return
	end
	fallas += 1
	print("FALLA: " .. nombre .. (detalle ~= nil and (" — " .. tostring(detalle)) or ""))
end

local V = umbValueLabels

local CURVES = {
	"linear", "easeinsine", "easeoutsine", "easeinoutsine",
	"easeinquad", "easeoutquad", "easeinoutquad", "quad",
	"easeincubic", "easeoutcubic", "easeinoutcubic", "cubic",
	"ease", "easein", "easeout", "easeinout",
	"easeinquart", "easeoutquart", "easeinoutquart", "quart",
	"easeinquint", "easeoutquint", "easeinoutquint", "quint",
	"easeinexpo", "easeoutexpo", "easeinoutexpo", "expo",
	"easeincirc", "easeoutcirc", "easeinoutcirc", "circ",
	"easeinback", "easeoutback", "easeinoutback", "back", "overshoot",
	"easeinelastic", "easeoutelastic", "easeinoutelastic", "elastic",
	"easeinbounce", "easeoutbounce", "easeinoutbounce", "bounce",
	"snappy", "default", "defaultspring", "bouncy", "smooth", "stiff",
}

-- Los 103 valores enum medidos con `umbriel config schema --json`.
local VALUES = {
	"180", "270", "90", "Alt", "Ctrl", "MouseBack", "MouseForward",
	"MouseLeft", "MouseMiddle", "MouseRight", "Shift", "Super", "adaptive",
	"after_active", "all", "always", "animation", "auto", "backdrop",
	"background", "border", "bottom", "bottom_left", "bottom_right",
	"button_areas", "center", "clickfinger", "close", "column", "cursor",
	"disabled", "dwindle", "dynamic", "edge", "edges", "edid", "end", "fade",
	"flat", "flipped", "flipped-180", "flipped-270", "flipped-90", "floating",
	"focus", "forced", "fullscreen", "fullscreen_any", "game", "gamma22",
	"global", "horizontal", "hover", "indicator", "left", "left_middle_right",
	"left_right_middle", "master", "maximize", "minimize", "native",
	"negotiated", "never", "none", "normal", "off", "on", "on_overflow",
	"overlay", "overview", "overview_spread", "photo", "pinned", "popin",
	"pull", "random", "region", "reveal", "right", "round_robin", "screen",
	"scroll", "scrolling", "shrink", "slide", "sloppy", "srgb", "stacking",
	"sticky", "tabbed", "tiled", "timeout", "titles", "top", "top_left",
	"top_right", "two_finger", "unused_first", "vertical", "video", "window",
	"workspaces", "zoom",
}

-- Paridad y cobertura de curvas (51 nombres de M.CURVES).
local curveEs, curveEn = 0, 0
for _ in pairs(V.CURVE_ES) do curveEs += 1 end
for _ in pairs(V.CURVE_EN) do curveEn += 1 end
check("CURVE_ES tiene las 51 curvas", curveEs == #CURVES and curveEs == 51, tostring(curveEs))
check("CURVE_EN tiene las 51 curvas", curveEn == #CURVES and curveEn == 51, tostring(curveEn))
local missingCurve = nil
for _, name in ipairs(CURVES) do
	if V.CURVE_ES[name] == nil or V.CURVE_ES[name] == "" or V.CURVE_EN[name] == nil or V.CURVE_EN[name] == "" then
		missingCurve = name
		break
	end
end
check("toda curva tiene etiqueta es/en no vacia", missingCurve == nil, missingCurve)
check("easeinsine se lee Entrada · seno", V.CURVE_ES["easeinsine"] == "Entrada · seno", V.CURVE_ES["easeinsine"])
check("easeinsine en ingles es Ease in · sine", V.CURVE_EN["easeinsine"] == "Ease in · sine", V.CURVE_EN["easeinsine"])

-- Paridad y cobertura de valores enum (103 medidos).
local valueEs, valueEn = 0, 0
for _ in pairs(V.VALUE_ES) do valueEs += 1 end
for _ in pairs(V.VALUE_EN) do valueEn += 1 end
check("VALUE_ES tiene los 103 valores", valueEs == #VALUES and valueEs == 103, tostring(valueEs))
check("VALUE_EN tiene los 103 valores", valueEn == #VALUES and valueEn == 103, tostring(valueEn))
local missingValue = nil
for _, name in ipairs(VALUES) do
	if V.VALUE_ES[name] == nil or V.VALUE_ES[name] == "" or V.VALUE_EN[name] == nil or V.VALUE_EN[name] == "" then
		missingValue = name
		break
	end
end
check("todo valor enum medido tiene etiqueta es/en", missingValue == nil, missingValue)
check("mismas claves en VALUE_ES y VALUE_EN", valueEs == valueEn and valueEs == #VALUES)

-- label: diccionario -> etiqueta; fuera de diccionario -> prettify.
check("label forced es Forzado", V.label("forced", "es") == "Forzado", V.label("forced", "es"))
check("label forced en Forced", V.label("forced", "en") == "Forced", V.label("forced", "en"))
check("label popin es Aparecer (pop-in)", V.label("popin", "es") == "Aparecer (pop-in)", V.label("popin", "es"))
check("label cae a prettify para valores nuevos", V.label("on_overflow", "es") == "On overflow" or V.label("brand_new_value", "en") == "Brand new value", V.label("brand_new_value", "en"))
check("prettify snake_case", V.prettify("on_overflow") == "On overflow", V.prettify("on_overflow"))
check("prettify camelCase", V.prettify("someCamelCase") == "Some camel case", V.prettify("someCamelCase"))
check("prettify vacio", V.prettify("") == "" and V.prettify(nil) == "")

-- curve: CURVE_* -> prettify.
check("curve easeinsine es", V.curve("easeinsine", "es") == "Entrada · seno", V.curve("easeinsine", "es"))
check("curve easeoutsine en", V.curve("easeoutsine", "en") == "Out · sine", V.curve("easeoutsine", "en"))
check("curve desconocida cae a prettify", V.curve("my_custom_curve", "es") == "My custom curve", V.curve("my_custom_curve", "es"))

-- sourceBadge: nombre corto sin .toml y fuente completa.
local b1 = V.sourceBadge("noctalia.toml")
check("sourceBadge noctalia corto", b1.short == "noctalia" and b1.full == "noctalia.toml", b1.short .. "/" .. b1.full)
local b2 = V.sourceBadge("b3l0w/input.toml")
check("sourceBadge ruta corta al basename", b2.short == "input" and b2.full == "b3l0w/input.toml", b2.short .. "/" .. b2.full)
local b3 = V.sourceBadge("noctalia-shaders.toml")
check("sourceBadge conserva guion", b3.short == "noctalia-shaders" and b3.full == "noctalia-shaders.toml", b3.short)
local b4 = V.sourceBadge("config.toml")
check("sourceBadge config", b4.short == "config" and b4.full == "config.toml", b4.short)
local b5 = V.sourceBadge("")
check("sourceBadge vacio no rompe", b5.short == "" and b5.full == "")

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
