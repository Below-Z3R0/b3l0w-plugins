--!nocheck
-- Spec de los controles por tipo/formato del schema (P8b): select enum/values,
-- colorPicker, curve, effect, slider, input numerico/texto, toggle, action y
-- chord, con el fixture REAL de Umbriel.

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

local index = umbSchema.build(umbFixture.snapshot, umbFixture.schema)
local rows = {}
for _, domain in ipairs(index.order) do
	for _, row in ipairs(index.domains[domain].rows) do rows[row.key] = row end
end

local sets = {}
local invalids = {}
-- H-04 (P13b): el control puede traer su propio mensaje de error.
local invalidMessages = {}
local picks = {}
local colorOpens = {}
local C = {
	tokens = tokens,
	theme = theme,
	tr = function(k) return k end,
	format = umbSchema.format,
	schemaControls = true,
	onSet = function(row, value) table.insert(sets, { key = row.key, value = value }) end,
	onInvalid = function(row, message)
		table.insert(invalids, row.key)
		invalidMessages[row.key] = message
	end,
	onPickOpen = function(row) table.insert(picks, row.key) end,
	onColorOpen = function(row) table.insert(colorOpens, row.key) end,
}

-- enum/values -> ui.select
local styleRow = rows["animation.windows_in.style"]
local styleSelect = umbControls.build(C, styleRow)
check("enum con values -> select", styleSelect.__name == "select", styleSelect.__name)
-- P12c: el select muestra etiquetas legibles en vez del valor crudo.
check("select trae las opciones del schema", #styleSelect.props.options == 5 and styleSelect.props.options[2] == "Zoom", table.concat(styleSelect.props.options or {}, ","))
check("el enum muestra etiqueta legible", styleSelect.props.options[1] == "Pop in" and styleSelect.props.options[5] == "None", table.concat(styleSelect.props.options or {}, ","))
check("selectedIndex indexa el valor actual", styleSelect.props.selectedIndex == 1, styleSelect.props.selectedIndex)
styleSelect.props.onChange(2, "Zoom")
check("select escribe el valor crudo de la opcion", sets[#sets].key == "animation.windows_in.style" and sets[#sets].value == "zoom", tostring(sets[#sets] and sets[#sets].value))
-- Sin indice, el host manda la etiqueta visible: se busca y se escribe el crudo.
styleSelect.props.onChange(nil, "Slide")
check("sin indice escribe el crudo de la etiqueta", sets[#sets].value == "slide", tostring(sets[#sets] and sets[#sets].value))

local customEnum = umbControls.build(C, { key = "x.enum", type = "enum", values = { "a", "b" }, value = "c", schemaControls = true })
check("valor fuera de la lista se agrega", #customEnum.props.options == 3 and customEnum.props.options[3] == "C", table.concat(customEnum.props.options or {}, ","))
check("selectedIndex apunta al valor agregado", customEnum.props.selectedIndex == 3, customEnum.props.selectedIndex)

local accelRow = { key = "input.device[].accel_profile", type = "string", format = "accel_profile", values = { "flat", "adaptive" }, value = "flat", schemaControls = true }
local accelSelect = umbControls.build(C, accelRow)
check("accel_profile con values -> select", accelSelect.__name == "select" and accelSelect.props.selectedIndex == 1)
check("accel_profile options", #accelSelect.props.options == 2 and accelSelect.props.options[2] == "Adaptive", table.concat(accelSelect.props.options or {}, ","))

-- P12a: color -> fila compacta (muestra + hex) que abre el overlay.
local colorRow = rows["colors.accent_primary"]
local colorControl = umbControls.build(C, colorRow)
check("color -> fila compacta (no colorPicker inline)", colorControl.__name == "row", colorControl.__name)
check("la fila de color tiene su key", colorControl.props.key == "umb:color:colors.accent_primary", tostring(colorControl.props.key))
check("la fila de color es clickeable", type(colorControl.props.onClick) == "function")
check("la fila de color mide 30 de alto", colorControl.props.height == tokens.umbriel.colorRowH, tostring(colorControl.props.height))
local beforeColor = #sets
check("la fila de color no escribe sola", #sets == beforeColor)
colorControl.props.onClick()
check("la fila de color abre el overlay", #colorOpens == 1 and colorOpens[1] == "colors.accent_primary", colorOpens[1] and colorOpens[1])
check("abrir el overlay no escribe", #sets == beforeColor)
-- La muestra usa el valor del dato (hex), no un rol.
local swatch = colorControl.children[1].children[1]
check("la muestra del color es 18x18", swatch.__name == "box" and swatch.props.width == tokens.umbriel.colorSwatch, swatch.__name)
check("la muestra usa el hex del valor", swatch.props.fill == "#EBBCBAFF", tostring(swatch.props.fill))
local hexLabel = colorControl.children[1].children[2]
check("la fila muestra el hex", hexLabel.props.text == "#EBBCBAFF", tostring(hexLabel.props.text))
-- P12b: el tooltip del color usa el catalogo de ayuda (es/en) y no la clave sola.
check("el tooltip del color trae la clave", string.find(tostring(colorControl.props.tooltip or ""), "colors.accent_primary", 1, true) ~= nil, tostring(colorControl.props.tooltip))
check("el tooltip del color trae la descripcion de ayuda", string.find(tostring(colorControl.props.tooltip or ""), help.describe("colors.accent_primary", "en") or "-", 1, true) ~= nil, tostring(colorControl.props.tooltip))
-- Un color sin valor no rompe: muestra el rol y guion.
local noColor = umbControls.build(C, { key = "x.color", type = "color", value = nil, schemaControls = true })
check("un color sin valor usa el rol de fondo", noColor.children[1].children[1].props.fill == "surface_container_high", tostring(noColor.children[1].children[1].props.fill))
check("un color sin valor muestra el guion", noColor.children[1].children[2].props.text == "—", tostring(noColor.children[1].children[2].props.text))
-- Un color sin texto en el catalogo cae al fallback generico de color.
check("un color desconocido usa el fallback de color", string.find(tostring(noColor.props.tooltip or ""), "umbriel.help.color", 1, true) ~= nil, tostring(noColor.props.tooltip))
check("normalizeColor expande #abc", umbControls.normalizeColor("#abc") == "#AABBCC", tostring(umbControls.normalizeColor("#abc")))
check("normalizeColor expande #abcd", umbControls.normalizeColor("#abcd") == "#AABBCCDD", tostring(umbControls.normalizeColor("#abcd")))
check("normalizeColor acepta 6 y 8", umbControls.normalizeColor("112233") == "#112233" and umbControls.normalizeColor("#11223344") == "#11223344")
check("normalizeColor rechaza basura", umbControls.normalizeColor("nope") == nil and umbControls.normalizeColor(nil) == nil)

-- format curve -> select con la lista built-in (sin duplicados) + actual
local curveRow = rows["animation.border.curve"]
local curveSelect = umbControls.build(C, curveRow)
check("format curve -> select", curveSelect.__name == "select", curveSelect.__name)
check("las curvas built-in no se repiten", #umbControls.CURVES == #curveSelect.props.options, #curveSelect.props.options .. "/" .. #umbControls.CURVES)
local seenCurve = {}
local duplicate = false
for _, name in ipairs(curveSelect.props.options) do
	if seenCurve[name] then duplicate = true end
	seenCurve[name] = true
end
check("opciones de curva unicas", duplicate == false and #curveSelect.props.options == #umbControls.CURVES)
check("curvas muestran etiquetas legibles", seenCurve["Linear"] == true and seenCurve["Ease in · sine"] == true, table.concat(curveSelect.props.options or {}, ","))
check("curva sin valor arranca en la primera", curveSelect.props.selectedIndex == 1, curveSelect.props.selectedIndex)
local easeIndex = 1
for i, label in ipairs(curveSelect.props.options) do if label == "Out · sine" then easeIndex = i end end
curveSelect.props.onChange(easeIndex, "Out · sine")
check("curve select escribe la curva cruda", sets[#sets].key == "animation.border.curve" and sets[#sets].value == "easeoutsine", tostring(sets[#sets] and sets[#sets].value))
curveSelect.props.onChange(nil, "Ease in · sine")
check("curva sin indice escribe el crudo de la etiqueta", sets[#sets].value == "easeinsine", tostring(sets[#sets] and sets[#sets].value))
local customCurve = umbControls.build(C, { key = "animation.border.curve", type = "string", format = "curve", value = "my_custom_curve", schemaControls = true })
check("curva actual custom se agrega con prettify", customCurve.props.options[#customCurve.props.options] == "My custom curve", tostring(customCurve.props.options[#customCurve.props.options]))
check("selectedIndex de curva custom", customCurve.props.selectedIndex == #customCurve.props.options)
customCurve.props.onChange(nil, "My custom curve")
check("curva custom escribe el valor crudo", sets[#sets].value == "my_custom_curve", tostring(sets[#sets] and sets[#sets].value))

-- format effect -> select con (ninguno) + actual
local effectRow = rows["animation.border.effect"]
local effectSelect = umbControls.build(C, effectRow)
check("format effect -> select", effectSelect.__name == "select", effectSelect.__name)
check("effect tiene (ninguno) primero", effectSelect.props.options[1] == "(none)", tostring(effectSelect.props.options[1]))
check("effect vacio arranca en ninguno", effectSelect.props.selectedIndex == 1, effectSelect.props.selectedIndex)
effectSelect.props.onChange(1, "(none)")
check("elegir ninguno escribe string vacio", sets[#sets].key == "animation.border.effect" and sets[#sets].value == "", tostring(sets[#sets] and sets[#sets].value))
local customEffect = umbControls.build(C, { key = "effects.border", type = "string", format = "effect", value = "glow", schemaControls = true })
check("efecto actual se agrega a la lista", customEffect.props.options[2] == "glow" and customEffect.props.selectedIndex == 2, table.concat(customEffect.props.options or {}, ","))
customEffect.props.onChange(2, "glow")
check("efecto escribe el preset", sets[#sets].key == "effects.border" and sets[#sets].value == "glow")

-- slider / input numerico / input texto / toggle
local dimRow = rows["animation.dialogs.dim"]
local slider = umbControls.build(C, dimRow)
check("float con rango -> slider", slider.children[1].__name == "slider", slider.children[1].__name)
check("slider toma min/max", slider.children[1].props.min == 0 and slider.children[1].props.max == 1)
check("el row del slider explica el rango", slider.props.tooltip == "umbriel.control.range", tostring(slider.props.tooltip))
check("step float del rango", umbControls.step(dimRow) == 0.01, umbControls.step(dimRow))
local beforeSlider = #sets
slider.children[1].props.onChange("0.8")
slider.children[1].props.onDragEnd()
check("slider escribe al soltar", #sets == beforeSlider + 1 and sets[#sets].value == 0.8)

local intRow = { key = "x.int", type = "int", value = 5, schemaControls = true }
local intInput = umbControls.build(C, intRow)
check("int sin rango -> input", intInput.__name == "input", intInput.__name)
local beforeInt = #invalids
intInput.props.onSubmit("no-es-numero")
check("input numerico invalido avisa", #invalids == beforeInt + 1)
intInput.props.onSubmit("12")
check("input numerico escribe entero", sets[#sets].key == "x.int" and sets[#sets].value == 12, tostring(sets[#sets] and sets[#sets].value))

local fontInput = umbControls.build(C, rows["appearance.tab_bar.font"])
check("string -> input", fontInput.__name == "input" and fontInput.props.value == "sans 10")
fontInput.props.onSubmit("mono 11")
check("input de texto escribe", sets[#sets].value == "mono 11")

local pathInput = umbControls.build(C, { key = "x.path", type = "string", format = "path", value = "/tmp/x", schemaControls = true })
check("path -> input", pathInput.__name == "input")
local regexInput = umbControls.build(C, { key = "x.regex", type = "string", format = "regex", value = ".*", schemaControls = true })
check("regex -> input", regexInput.__name == "input")
local pciInput = umbControls.build(C, { key = "x.pci", type = "string", format = "pci_address", value = "0000:00:02.0", schemaControls = true })
check("pci_address -> input", pciInput.__name == "input")
local outInput = umbControls.build(C, { key = "x.out", type = "string", format = "output_mode", value = "mirror", schemaControls = true })
check("output_mode sin values -> input", outInput.__name == "input")

local toggle = umbControls.build(C, rows["animation.border.enabled"])
check("bool -> toggle", toggle.__name == "toggle" and toggle.props.checked == true)
toggle.props.onChange("false")
check("toggle escribe booleano", sets[#sets].key == "animation.border.enabled" and sets[#sets].value == false)

-- format action y chord
local actionRow = rows["hot_corners.bottom_left.action"]
local actionButton = umbControls.build(C, actionRow)
check("format action -> boton Elegir", actionButton.__name == "button", actionButton.__name)
check("boton de accion usa i18n", actionButton.props.text == "Elegir…", actionButton.props.text)
actionButton.props.onClick()
check("boton de accion abre picker", #picks == 1 and picks[1] == "hot_corners.bottom_left.action")

check("isModifierOnly no confunde Ctrl+t", chordMod.isModifierOnly("Ctrl+t") == false)
check("isModifierOnly detecta solo modificadores", chordMod.isModifierOnly("Ctrl+Alt") == true)
local chordInput = umbControls.build(C, { key = "global_shortcuts.term.name", type = "string", format = "chord", value = "ctrl+shift+t", schemaControls = true })
check("format chord -> input", chordInput.__name == "input", chordInput.__name)
check("chord siembra normalizado", chordInput.props.value == "Ctrl+Shift+t", chordInput.props.value)
chordInput.props.onSubmit("alt+enter")
check("chord normaliza al escribir", sets[#sets].key == "global_shortcuts.term.name" and sets[#sets].value == "Alt+Return", tostring(sets[#sets] and sets[#sets].value))
local beforeChordInvalid = #invalids
chordInput.props.onSubmit("Ctrl")
check("chord solo modificadores avisa", #invalids == beforeChordInvalid + 1)

-- estructuras: un enum con `values` tambien es select (P8c); los formatos de
-- Umbriel (action/chord/curve/effect) siguen gateados por schemaControls.
local structC = {}
for key, value in pairs(C) do structC[key] = value end
structC.schemaControls = false
structC.onPickOpen = nil
local structEnum = umbControls.build(structC, styleRow)
check("schemaControls false usa select para enum con values", structEnum.__name == "select", structEnum.__name)
check("el select de struct respeta las opciones", #(structEnum.props.options or {}) == #styleRow.values)
local structString = umbControls.build(structC, { key = "x.string", type = "string", value = "abc" })
check("schemaControls false conserva input para string", structString.__name == "input", structString.__name)
local structAction = umbControls.build(structC, actionRow)
check("sin onPickOpen action cae a input", structAction.__name == "input", structAction.__name)

-- plantilla no dibuja control editable
local templateRow = rows["window_rule[].blur"]
local templateControl = umbControls.build(C, templateRow)
check("plantilla sigue mostrando el valor", templateControl.__name == "row" and #templateControl.children == 1)

-- ── H-04 (P13b): control de lista (string_array / float_array) ─────────────
-- El backend publica estas claves con el valor como array JSON: el control
-- es un input con ese JSON, se parsea al confirmar y no se escribe nada si
-- la lista no es del tipo que pide la fila.

local buttonsRow = rows["appearance.title_bar.buttons"]
check("la fila de lista esta en el indice", buttonsRow ~= nil)
local buttonsControl = umbControls.build(C, buttonsRow)
check("string_array -> input", buttonsControl.__name == "input", buttonsControl.__name)
check("la lista se siembra como JSON", buttonsControl.props.value == '["minimize","maximize","close"]', tostring(buttonsControl.props.value))
check("la lista trae placeholder de ejemplo", buttonsControl.props.placeholder == "umbriel.control.array", tostring(buttonsControl.props.placeholder))
check("la lista trae tooltip de ayuda", buttonsControl.props.tooltip == "umbriel.help.string_array", tostring(buttonsControl.props.tooltip))
local beforeArray = #sets
buttonsControl.props.onSubmit('["minimize","close"]')
check("la lista se escribe como tabla", #sets == beforeArray + 1 and type(sets[#sets].value) == "table", type(sets[#sets] and sets[#sets].value))
check("la lista escrita trae sus elementos", sets[#sets].value[1] == "minimize" and sets[#sets].value[2] == "close", tostring(sets[#sets].value and sets[#sets].value[2]))
check("la lista escrita va con su clave", sets[#sets].key == "appearance.title_bar.buttons", tostring(sets[#sets].key))

-- Una lista que no es un array JSON avisa y no escribe.
local beforeBad = #sets
local beforeInvalid = #invalids
buttonsControl.props.onSubmit('"minimize"')
check("una lista sin corchetes avisa", #invalids == beforeInvalid + 1)
check("una lista sin corchetes no escribe", #sets == beforeBad)
check("el error de lista trae su mensaje de i18n", invalidMessages["appearance.title_bar.buttons"] == "umbriel.error.badArray", tostring(invalidMessages["appearance.title_bar.buttons"]))
buttonsControl.props.onSubmit('["a",1]')
check("un numero en una lista de textos no escribe", #sets == beforeBad)
check("un numero en una lista de textos avisa", #invalids == beforeInvalid + 2)
buttonsControl.props.onSubmit('["a",')
check("una lista truncada no escribe", #sets == beforeBad)

-- La lista igual (comparacion por contenido) no genera escritura.
buttonsControl.props.onSubmit('["minimize","maximize","close"]')
check("una lista igual no se escribe", #sets == beforeBad)

-- Lista de numeros: el valor con decimales se mantiene.
local presetsRow = rows["layout.extent_presets"]
local presetsControl = umbControls.build(C, presetsRow)
check("float_array -> input", presetsControl.__name == "input", presetsControl.__name)
check("la lista de numeros se siembra como JSON", presetsControl.props.value == "[0.3333333333333333,0.5,0.6666666666666666]", tostring(presetsControl.props.value))
check("la lista de numeros trae placeholder propio", presetsControl.props.placeholder == "umbriel.control.floatArray", tostring(presetsControl.props.placeholder))
check("la lista de numeros trae tooltip propio", presetsControl.props.tooltip == "umbriel.help.float_array", tostring(presetsControl.props.tooltip))
presetsControl.props.onSubmit("[0.5,1.5]")
check("la lista de numeros se escribe", #sets == beforeBad + 1 and type(sets[#sets].value) == "table" and sets[#sets].value[2] == 1.5, tostring(sets[#sets] and sets[#sets].value and sets[#sets].value[2]))
local beforeFloatBad = #sets
local beforeFloatInvalid = #invalids
presetsControl.props.onSubmit('["a"]')
check("una lista de textos no vale para una lista de numeros", #sets == beforeFloatBad and #invalids == beforeFloatInvalid + 1)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
