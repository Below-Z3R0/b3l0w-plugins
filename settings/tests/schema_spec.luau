--!nocheck
-- Spec del indice del schema (P8b) con el fixture REAL de `umbriel 1.0.0`:
-- campos nuevos (format/values/default/type/group), agrupacion estable por
-- subgrupo y busqueda por etiqueta descriptiva es/en ademas del path.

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
local animation = index.domains["animation"]
local rowsByKey = {}
for _, domain in ipairs(index.order) do
	for _, row in ipairs(index.domains[domain].rows) do rowsByKey[row.key] = row end
end

check("el fixture real cuenta 21 escalares", index.total == 21, index.total)
-- P11: el orden es el de la taxonomia (categorias), no el alfabetico.
check("los dominios salen en orden de taxonomia", table.concat(index.order, ",") == "appearance,colors,effects,animation,input,layout,hot_corners,window_rule[],scratchpad[]", table.concat(index.order, ","))
check("animation tiene 7 filas", animation.count == 7, animation.count)

-- Campos copiados del schema a la fila.
local curve = rowsByKey["animation.border.curve"]
check("format curve viaja a la fila", curve.format == "curve", curve.format)
check("group se calcula para la fila", curve.group == "animation.border", curve.group)
check("type sale del schema/snapshot", curve.type == "string", curve.type)
check("fila sin default del schema queda nil", curve.default == nil)
local style = rowsByKey["animation.windows_in.style"]
check("enum copia values del schema", type(style.values) == "table" and #style.values == 5, style.values and #style.values)
check("values en el orden del schema", style.values[1] == "popin" and style.values[5] == "none", table.concat(style.values or {}, ","))
check("default del schema/ snapshot viaja", style.default == "popin", style.default)
check("enum conserva type enum", style.type == "enum", style.type)
local effect = rowsByKey["animation.border.effect"]
check("effect copia format y default", effect.format == "effect" and effect.default == "", tostring(effect.format))
local radius = rowsByKey["animation.border.duration_ms"]
check("min/max siguen del schema", radius.min == 1 and radius.max == 10000, tostring(radius.min) .. ".." .. tostring(radius.max))
local color = rowsByKey["colors.accent_primary"]
check("color conserva default y source", color.type == "color" and color.default == "#7aa3ffff" and color.source == "noctalia.toml", tostring(color.default))
check("plantilla marcada", rowsByKey["window_rule[].blur"].template == true)
local accel = rowsByKey["input.device[].accel_profile"]
check("accel_profile copia values", type(accel.values) == "table" and #accel.values == 2 and accel.values[2] == "adaptive")
check("format accel_profile viaja", accel.format == "accel_profile", accel.format)
check("action copia format", rowsByKey["hot_corners.bottom_left.action"].format == "action")
check("groupOf de clave con subgrupo", umbSchema.groupOf("animation.border.curve") == "animation.border")
check("groupOf de clave sin subgrupo", umbSchema.groupOf("colors.accent_primary") == "")
check("groupOf profundo", umbSchema.groupOf("scratchpad[].layout.dwindle.preserve_split") == "scratchpad[].layout.dwindle")

-- Agrupacion por subgrupo: orden curado de la taxonomia (P11) y, dentro del
-- grupo, clave alfabetica. En animation el curado es windows_in primero,
-- despues border y dialogs (el alfabetico los ponia border, dialogs, windows_in).
check("animation.groups en orden curado", table.concat(animation.groups, ",") == "animation.windows_in,animation.border,animation.dialogs", table.concat(animation.groups or {}, ","))
local expectKeys = {
	"animation.windows_in.style",
	"animation.border.curve", "animation.border.duration_ms", "animation.border.effect", "animation.border.enabled",
	"animation.dialogs.dim", "animation.dialogs.duration_ms",
}
local sameOrder = #animation.rows == #expectKeys
if sameOrder then
	for i, key in ipairs(expectKeys) do
		if animation.rows[i].key ~= key then sameOrder = false end
	end
end
check("las filas siguen el orden curado y por clave dentro del grupo", sameOrder)
check("las filas de un grupo son contiguas", animation.rows[1].group == "animation.windows_in" and animation.rows[2].group == "animation.border" and animation.rows[5].group == "animation.border" and animation.rows[6].group == "animation.dialogs")
check("view conserva group y order", umbSchema.view(index, nil, "all").domains["animation"].rows[1].group == "animation.windows_in")

-- Busqueda por etiqueta descriptiva (es/en), grupo y clave; varios terminos.
local byEs = umbSchema.view(index, "acento primario", "all")
check("busqueda por etiqueta es encuentra el color", byEs.total == 1 and byEs.domains["colors"].rows[1].key == "colors.accent_primary", byEs.total)
local byEn = umbSchema.view(index, "primary accent", "all")
check("busqueda por etiqueta en encuentra el color", byEn.total == 1 and byEn.domains["colors"].rows[1].key == "colors.accent_primary", byEn.total)
local byGroup = umbSchema.view(index, "ventanas de entrada", "all")
check("busqueda por grupo es", byGroup.total == 1 and byGroup.domains["animation"].rows[1].key == "animation.windows_in.style", byGroup.total)
local byTerms = umbSchema.view(index, "curva easing borde", "all")
check("busqueda multi-termino", byTerms.total == 1 and byTerms.domains["animation"].rows[1].key == "animation.border.curve", byTerms.total)
local byKey = umbSchema.view(index, "accel_profile", "all")
check("la clave cruda sigue buscando", byKey.total == 2, byKey.total)
local byDesc = umbSchema.view(index, "preset de efecto", "all")
check("la descripcion tambien busca", byDesc.total >= 1 and byDesc.domains["animation"] ~= nil, byDesc.total)
-- P12b: la busqueda tambien mira la descripcion de ayuda (es/en).
local byHelp = umbSchema.view(index, "velo", "all")
check("busqueda por descripcion es (velo encuentra dialogs)", byHelp.total >= 1 and byHelp.domains["animation"] ~= nil, byHelp.total)
local byHelpDim = umbSchema.view(index, "modal adjunto", "all")
check("busqueda por descripcion es precisa (modal adjunto -> dim)", byHelpDim.total == 1 and byHelpDim.domains["animation"].rows[1].key == "animation.dialogs.dim", byHelpDim.total)
local byHelpEn = umbSchema.view(index, "easing curve", "all")
check("busqueda por descripcion en (easing curve)", byHelpEn.total >= 1 and byHelpEn.domains["animation"] ~= nil, byHelpEn.total)
local noHit = umbSchema.view(index, "zzzz", "all")
check("sin coincidencias queda vacio", noHit.total == 0)
check("filtro modified sigue andando", umbSchema.view(index, nil, "modified").total == 4, umbSchema.view(index, nil, "modified").total)
check("filtro orphan sigue andando", umbSchema.view(index, nil, "orphan").total == 0)

-- ── H-04 (P13b): filas de lista (string_array/float_array) ──────────────────
-- El backend publica estas claves con el valor como array JSON: la fila las
-- guarda como tabla Lua y la comparacion es por contenido, no por identidad.

local buttons = rowsByKey["appearance.title_bar.buttons"]
check("la fila de lista conserva el tipo", buttons.type == "string_array", buttons.type)
check("la fila de lista trae el valor como tabla", type(buttons.value) == "table" and buttons.value[1] == "minimize", type(buttons.value))
check("la fila de lista trae el default como tabla", type(buttons.default) == "table" and #buttons.default == 3, type(buttons.default))
local presets = rowsByKey["layout.extent_presets"]
check("la fila de lista de numeros conserva el tipo", presets.type == "float_array", presets.type)
check("la fila de lista de numeros trae el valor como tabla", type(presets.value) == "table" and presets.value[2] == 0.5, type(presets.value))
check("isArrayRow reconoce la lista", umbSchema.isArrayRow(buttons) == true and umbSchema.isArrayRow(presets) == true)
check("una fila normal no es lista", umbSchema.isArrayRow(rowsByKey["animation.border.enabled"]) == false)
check("arrayEquals compara por contenido", umbSchema.arrayEquals({ "a", "b" }, { "a", "b" }) == true)
check("arrayEquals distingue el orden", umbSchema.arrayEquals({ "a", "b" }, { "b", "a" }) == false)
check("arrayEquals ve la diferencia de largo", umbSchema.arrayEquals({ "a" }, { "a", "b" }) == false)
check("arrayEquals con una lista vacia", umbSchema.arrayEquals({}, {}) == true)
check("format de una lista es su JSON", umbSchema.format({ "a", "b" }) == '["a","b"]', umbSchema.format({ "a", "b" }))
check("format de una lista de numeros es su JSON", umbSchema.format({ 0.5, 1.5 }) == "[0.5,1.5]", umbSchema.format({ 0.5, 1.5 }))

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
