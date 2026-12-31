--!nocheck
-- Spec de la pagina de Umbriel (P8b) con el snapshot/schema REAL de fixture:
-- labels descriptivos, agrupacion por subgrupo, breadcrumb, controles por
-- tipo, busqueda por etiqueta (es/en) y picker de acciones.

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

local function walk(node, visit)
	if type(node) ~= "table" then return end
	visit(node)
	for _, child in ipairs(node.children or {}) do walk(child, visit) end
end

local function nodesWhere(pred)
	local out = {}
	walk(captured.tree, function(node)
		if pred(node) then table.insert(out, node) end
	end)
	return out
end

local function hasText(text)
	return #nodesWhere(function(node) return node.props and node.props.text == text end) > 0
end

-- Texto que CONTIENE una parte (los errores agregan la clave).
local function hasTextWith(part)
	return #nodesWhere(function(node)
		return node.props and type(node.props.text) == "string"
			and string.find(node.props.text, part, 1, true) ~= nil
	end) > 0
end

local function nodeByKey(key)
	return nodesWhere(function(node) return node.props and node.props.key == key end)[1]
end

local function byName(name)
	return nodesWhere(function(node) return node.__name == name end)
end

local function rows()
	return nodesWhere(function(node)
		local key = node.props and node.props.key
		return type(key) == "string" and string.sub(key, 1, 8) == "umb:row:"
	end)
end

local index = umbSchema.build(umbFixture.snapshot, umbFixture.schema)
local ready = {
	status = "ready",
	total = index.total,
	revision = index.revision,
	order = index.order,
	domains = index.domains,
	updatedAt = 0,
}

values[keys.snapshot] = { backend = { available = true, version = "0.1.0" }, updatedAt = 0 }
values[keys.umbriel] = ready
screen.open({}, "float")

local card = nodeByKey("card:umbriel")
check("la home tiene la tarjeta de Umbriel", card ~= nil)
if card ~= nil then card.props.onClick() end

-- P11: la barra lateral agrupa por categoria y el primer dominio es appearance
-- (categoria Apariencia), no animation como con el orden alfabetico viejo.
check("la pagina se dibuja con el fixture real", captured.tree ~= nil)
-- P12c: textos de buscador y contador (el stub devuelve la clave).
check("el buscador usa umbriel.search", nodeByKey("umb:search") ~= nil and nodeByKey("umb:search").props.placeholder == "umbriel.search", nodeByKey("umb:search") and tostring(nodeByKey("umb:search").props.placeholder))
check("el contador usa umbriel.count", hasText("umbriel.count"))
check("hay caption de categoria Apariencia en la sidebar", nodeByKey("umb:category:appearance") ~= nil)
check("hay caption de categoria Reglas en la sidebar", nodeByKey("umb:category:rules") ~= nil)
check("los dominios estan en orden de taxonomia en la sidebar", (function()
	local order = {}
	for _, domain in ipairs(index.order) do table.insert(order, domain) end
	return table.concat(order, ",") == "appearance,colors,effects,animation,input,layout,hot_corners,window_rule[],scratchpad[]"
	end)())
check("el dominio activo es appearance (primero de la taxonomia)", #rows() == 2, #rows())
check("el breadcrumb muestra el dominio", nodeByKey("umb:crumb") ~= nil and string.find(nodeByKey("umb:crumb").props.text, "appearance", 1, true) ~= nil, nodeByKey("umb:crumb") and nodeByKey("umb:crumb").props.text)
check("la descripcion del dominio se dibuja", nodeByKey("umb:desc:appearance") ~= nil)
check("el toast de plantillas no aparece en un dominio editable", nodeByKey("umb:hint:appearance") == nil)

-- H-04 (P13b): la fila de lista se dibuja con su input JSON y publica el
-- array parseado (no el texto).
-- La key del input lleva el valor sembrado al final: se busca por prefijo.
local arrayInput = nodesWhere(function(node)
	local key = node.props and node.props.key
	return type(key) == "string" and string.sub(key, 1, 38) == "umb:array:appearance.title_bar.buttons"
end)[1]
check("la fila de lista dibuja su input", arrayInput ~= nil)
if arrayInput ~= nil then
	check("el input de lista se siembra con el JSON", arrayInput.props.value == '["minimize","maximize","close"]', tostring(arrayInput.props.value))
	local beforeArray = #sent
	arrayInput.props.onSubmit('["close"]')
	local pedidoArray = sent[#sent]
	check("la lista publica set", #sent == beforeArray + 1 and pedidoArray.value.action == "set", tostring(pedidoArray.value.action))
	check("la lista publica el array parseado", pedidoArray.value.key == "appearance.title_bar.buttons" and type(pedidoArray.value.value) == "table" and pedidoArray.value.value[1] == "close", tostring(pedidoArray.value.value))
end

-- Dominio animation (categoria Animacion): labels en ingles + grupos curados.
local animDomain = nodeByKey("umb:domain:animation")
check("el dominio animation esta en la sidebar", animDomain ~= nil)
if animDomain ~= nil then animDomain.props.onClick() end
check("el dominio activo es animation", #rows() == 7, #rows())
animDomain = nil
check("el breadcrumb muestra el dominio animation", nodeByKey("umb:crumb") ~= nil and string.find(nodeByKey("umb:crumb").props.text, "animation", 1, true) ~= nil, nodeByKey("umb:crumb") and nodeByKey("umb:crumb").props.text)
check("el breadcrumb muestra el subgrupo de la primera fila (Windows in)", string.find(nodeByKey("umb:crumb").props.text, "Windows in", 1, true) ~= nil, nodeByKey("umb:crumb") and nodeByKey("umb:crumb").props.text)
check("hay encabezado de grupo Border", nodeByKey("umb:group:animation.border") ~= nil)
check("hay encabezado de grupo Dialogs", nodeByKey("umb:group:animation.dialogs") ~= nil)
check("hay encabezado de grupo Windows in", nodeByKey("umb:group:animation.windows_in") ~= nil)
check("el grupo muestra su label legible", hasText("Windows in"))

-- La fila muestra el nombre descriptivo como principal y la descripcion de la
-- opcion como detalle (la clave cruda pasa al tooltip).
local curveRowNode = nodeByKey("umb:row:animation.border.curve")
check("la fila de curve existe", curveRowNode ~= nil)
if curveRowNode ~= nil then
	local column = curveRowNode.children[1]
	local main = column.children[1]
	local detail = column.children[2]
	check("la etiqueta principal es descriptiva", main.props.text == "Curve", main.props.text)
	check("el detalle es la descripcion (P12b)", detail.props.text == help.describe("animation.border.curve", "en"), detail.props.text)
	check("el detalle no dibuja la clave cruda", detail.props.text ~= "animation.border.curve", detail.props.text)
	check("la etiqueta principal no tiene puntos", string.find(main.props.text, ".", 1, true) == nil)
	check("el tooltip trae la clave y la pista", type(curveRowNode.props.tooltip) == "string" and string.find(curveRowNode.props.tooltip, "animation.border.curve", 1, true) ~= nil)
	check("el tooltip de curve explica la curva", string.find(curveRowNode.props.tooltip, "curve", 1, true) ~= nil or string.find(curveRowNode.props.tooltip, "Curva", 1, true) ~= nil)
	check("el tooltip trae la descripcion en una linea aparte", string.find(curveRowNode.props.tooltip, help.describe("animation.border.curve", "en") or "-", 1, true) ~= nil)
end
-- Tooltip con Default / Rango / Opciones cuando la fila los trae del schema.
local dimRowNode = nodeByKey("umb:row:animation.dialogs.dim")
check("la fila con rango existe", dimRowNode ~= nil)
if dimRowNode ~= nil then
	local tip = tostring(dimRowNode.props.tooltip or "")
	check("el tooltip trae el default", string.find(tip, "umbriel.help.default", 1, true) ~= nil, tip)
	check("el tooltip trae el rango", string.find(tip, "umbriel.help.range", 1, true) ~= nil, tip)
end
local styleTipNode = nodeByKey("umb:row:animation.windows_in.style")
check("la fila enum existe", styleTipNode ~= nil)
if styleTipNode ~= nil then
	local tip = tostring(styleTipNode.props.tooltip or "")
	check("el tooltip del enum trae las opciones", string.find(tip, "umbriel.help.options", 1, true) ~= nil, tip)
end
local styleRowNode = nodeByKey("umb:row:animation.windows_in.style")
check("style muestra Style", styleRowNode ~= nil and styleRowNode.children[1].children[1].props.text == "Style", styleRowNode and styleRowNode.children[1].children[1].props.text)

-- Controles por tipo en la pagina.
check("la fila curve dibuja select", nodeByKey("umb:select:animation.border.curve") ~= nil)
check("la fila effect dibuja select", nodeByKey("umb:select:animation.border.effect") ~= nil)
check("la fila enum dibuja select", nodeByKey("umb:select:animation.windows_in.style") ~= nil)
local styleSelectNode = nodeByKey("umb:select:animation.windows_in.style")
check("el select enum muestra etiquetas legibles", styleSelectNode ~= nil and styleSelectNode.props.options[1] == "Pop in", styleSelectNode and tostring(styleSelectNode.props.options and styleSelectNode.props.options[1]))
local pageCurveSelect = nodeByKey("umb:select:animation.border.curve")
check("el select de curva muestra etiquetas legibles", pageCurveSelect ~= nil and pageCurveSelect.props.options[1] == "Linear" and pageCurveSelect.props.options[2] == "Ease in · sine", pageCurveSelect and tostring(pageCurveSelect.props.options and pageCurveSelect.props.options[2]))
check("la fila bool dibuja toggle", nodeByKey("umb:toggle:animation.border.enabled") ~= nil)
local sliders = byName("slider")
check("las filas con rango dibujan slider", #sliders == 3, #sliders)

-- curve select publica set
local curveSelect = nodeByKey("umb:select:animation.border.curve")
if curveSelect ~= nil then
	local before = #sent
	curveSelect.props.onChange(3, "easeoutsine")
	local pedido = sent[#sent]
	check("curve select publica set", #sent == before + 1 and pedido.value.action == "set")
	check("curve select manda la curva", pedido.value.key == "animation.border.curve" and pedido.value.value == "easeoutsine", tostring(pedido.value.value))
end

-- Dominio colors: fila compacta (P12a) + overlay con UN picker.
local colorsDomain = nodeByKey("umb:domain:colors")
check("el dominio colors esta en la sidebar", colorsDomain ~= nil)
if colorsDomain ~= nil then colorsDomain.props.onClick() end
check("colors pinta sus 3 filas", #rows() == 3, #rows())
check("colors no dibuja ningun colorPicker inline", #byName("colorPicker") == 0, #byName("colorPicker"))
check("cada fila de color es compacta", nodeByKey("umb:color:colors.accent_primary") ~= nil
	and nodeByKey("umb:color:colors.background") ~= nil
	and nodeByKey("umb:color:colors.border.focused") ~= nil)
check("color muestra Primary accent", hasText("Primary accent"))
local colorRowNode = nodeByKey("umb:row:colors.background")
check("color muestra la descripcion como detalle", colorRowNode ~= nil and colorRowNode.children[1].children[2].props.text == help.describe("colors.background", "en"), colorRowNode and colorRowNode.children[1].children[2].props.text)
check("la fila de color muestra el hex", hasText("#26233AFF"))
-- P12c: badge de origen con nombre corto y tooltip que conserva el archivo.
local colorBadge = colorRowNode ~= nil and colorRowNode.children[2] or nil
check("el badge de origen muestra el nombre corto", colorBadge ~= nil and colorBadge.children[1].props.text == "noctalia", colorBadge and tostring(colorBadge.children[1].props.text))
check("el badge de origen explica la fuente en el tooltip", colorBadge ~= nil and colorBadge.props.tooltip == "umbriel.badge.source", colorBadge and tostring(colorBadge.props.tooltip))
local colorReset = colorRowNode ~= nil and colorRowNode.children[4] or nil
check("el reset explica el default en el tooltip", colorReset ~= nil and colorReset.props.tooltip == "umbriel.resetDefault", colorReset and tostring(colorReset.props.tooltip))

-- El overlay: un solo ui.colorPicker grande con swatches y Actual/Por defecto.
local beforeColor = #sent
local colorEntry = nodeByKey("umb:color:colors.background")
check("la fila de color es clickeable", colorEntry ~= nil and type(colorEntry.props.onClick) == "function")
if colorEntry ~= nil then colorEntry.props.onClick() end
local pickerNode = nodeByKey("umb:color:picker:colors.background")
check("el overlay de color se abre", pickerNode ~= nil)
check("el overlay tiene un solo colorPicker", #byName("colorPicker") == 1, #byName("colorPicker"))
check("el picker del overlay es grande", pickerNode ~= nil and pickerNode.props.width == 420, pickerNode and tostring(pickerNode.props.width))
check("el picker del overlay tiene alpha", pickerNode ~= nil and pickerNode.props.alpha == true)
check("el picker del overlay tiene inputs full", pickerNode ~= nil and pickerNode.props.inputs == "full")
check("el picker del overlay siembra el valor vigente", pickerNode ~= nil and pickerNode.props.value == "#26233AFF", pickerNode and tostring(pickerNode.props.value))
check("el overlay tiene boton Aplicar", nodeByKey("umb:color:apply") ~= nil)
check("el overlay tiene boton Cancelar", nodeByKey("umb:color:cancel") ~= nil)
check("el overlay muestra Actual y Por defecto", hasText("umbriel.color.current: #26233AFF") and hasText("umbriel.color.default: #141419FF"))
check("el overlay tiene la pista de uso", hasText("umbriel.color.hint"))
check("abrir el overlay no escribe", #sent == beforeColor)

-- onChange mueve el borrador; no escribe nada.
pickerNode.props.onChange("#11223344")
local afterDraft = nodeByKey("umb:color:picker:colors.background")
check("el borrador del color se actualiza", afterDraft ~= nil and afterDraft.props.value == "#11223344", afterDraft and tostring(afterDraft.props.value))
check("mover el color no publica", #sent == beforeColor)

-- Aplicar publica el hex normalizado y cierra el overlay.
local applyButton = nodeByKey("umb:color:apply")
if applyButton ~= nil then applyButton.props.onClick() end
local colorPedido = sent[#sent]
check("aplicar el color publica set", #sent == beforeColor + 1 and colorPedido.value.action == "set")
check("aplicar manda la clave del color", colorPedido.value.key == "colors.background", tostring(colorPedido.value.key))
check("aplicar manda el color normalizado", colorPedido.value.value == "#11223344", tostring(colorPedido.value.value))
check("aplicar cierra el overlay", nodeByKey("umb:color:picker:colors.background") == nil)

-- Un color invalido deja error y no cierra el overlay.
local entryAgain = nodeByKey("umb:color:colors.background")
if entryAgain ~= nil then entryAgain.props.onClick() end
local pickerAgain = nodeByKey("umb:color:picker:colors.background")
if pickerAgain ~= nil then pickerAgain.props.onChange("#zzzzzz") end
local beforeInvalid = #sent
local applyInvalid = nodeByKey("umb:color:apply")
if applyInvalid ~= nil then applyInvalid.props.onClick() end
check("un color invalido no publica", #sent == beforeInvalid)
check("un color invalido deja el overlay abierto", nodeByKey("umb:color:picker:colors.background") ~= nil)
check("un color invalido muestra el error", hasTextWith("umbriel.error.invalid"))

-- Cancelar no publica y cierra.
local cancelButton = nodeByKey("umb:color:cancel")
if cancelButton ~= nil then cancelButton.props.onClick() end
check("cancelar no publica", #sent == beforeInvalid)
check("cancelar cierra el overlay", nodeByKey("umb:color:picker:colors.background") == nil)

-- Cambiar de dominio cierra el overlay.
local entryThird = nodeByKey("umb:color:colors.border.focused")
if entryThird ~= nil then entryThird.props.onClick() end
check("el overlay se vuelve a abrir", nodeByKey("umb:color:picker:colors.border.focused") ~= nil)
local otherDomain = nodeByKey("umb:domain:animation")
if otherDomain ~= nil then otherDomain.props.onClick() end
check("cambiar de dominio cierra el overlay", nodeByKey("umb:color:picker:colors.border.focused") == nil)

-- P11: las plantillas van en la categoria Reglas y llevan la bajada.
local ruleDomain = nodeByKey("umb:domain:window_rule[]")
check("el dominio plantilla esta en la sidebar", ruleDomain ~= nil)
if ruleDomain ~= nil then ruleDomain.props.onClick() end
check("la categoria de plantillas muestra su bajada", nodeByKey("umb:hint:window_rule[]") ~= nil)

-- P11: input.keyboard.* se ve pero no se escribe (editor unico: pagina Teclado).
local inputDomain = nodeByKey("umb:domain:input")
check("el dominio input esta en la sidebar", inputDomain ~= nil)
if inputDomain ~= nil then inputDomain.props.onClick() end
check("el teclado aparece en Umbriel", nodeByKey("umb:row:input.keyboard.layout") ~= nil)
check("el teclado no dibuja control en Umbriel", nodeByKey("umb:select:input.keyboard.layout") == nil and nodeByKey("umb:toggle:input.keyboard.layout") == nil)
check("el teclado lleva badge de solo lectura", hasText("umbriel.badge.readonly"))
local kbBadge = nodeByKey("umb:row:input.keyboard.layout") ~= nil and nodeByKey("umb:row:input.keyboard.layout").children[2] or nil
check("el badge de solo lectura conserva su tooltip por defecto", kbBadge ~= nil and kbBadge.props.tooltip == "umbriel.badge.readonly", kbBadge and tostring(kbBadge.props.tooltip))
check("el teclado lleva boton Abrir Teclado", nodeByKey("umb:keyboard:input.keyboard.layout") ~= nil and hasText("umbriel.keyboard.open"))
local kbButton = nodeByKey("umb:keyboard:input.keyboard.layout")
if kbButton ~= nil then kbButton.props.onClick() end
check("Abrir Teclado navega a la pagina Teclado", hasText("keyboard.title"))
local kbBack = nodeByKey("kb:back")
if kbBack ~= nil then kbBack.props.onClick() end
local umbCardBack = nodeByKey("card:umbriel")
if umbCardBack ~= nil then umbCardBack.props.onClick() end

-- Busqueda por etiqueta (en y es) ademas de la clave.
local search = nodeByKey("umb:search")
if search ~= nil then
	search.props.onSubmit("primary accent")
	check("buscar por etiqueta en deja solo el color", #rows() == 1 and hasText("Primary accent"), #rows())
	-- P8g: si el dominio activo queda sin filas pero la vista tiene resultados,
	-- se muestra "sin resultados" en vez de una tabla vacia.
	local otherDomain = nodeByKey("umb:domain:animation")
	if otherDomain ~= nil then
		otherDomain.props.onClick()
		check("busqueda sin filas en el dominio muestra sin resultados", nodeByKey("umb:no-results") ~= nil and hasText("umbriel.noResults"))
		local backColors = nodeByKey("umb:domain:colors")
		if backColors ~= nil then backColors.props.onClick() end
	end
	local again = nodeByKey("umb:search")
	again.props.onSubmit("acento primario")
	check("buscar por etiqueta es deja solo el color", #rows() == 1 and hasText("Primary accent"), #rows())
	again = nodeByKey("umb:search")
	again.props.onSubmit("border")
	-- Con la taxonomia, el primer dominio con resultados es colors (1 fila: border.focused).
	check("buscar por subgrupo trae las filas de borde", #rows() == 1 and nodeByKey("umb:row:colors.border.focused") ~= nil, #rows())
	again = nodeByKey("umb:search")
	again.props.onChange("")
	check("limpiar la busqueda vuelve al primer dominio", #rows() == 2, #rows())
end

-- Picker de acciones (format action) en hot_corners.
local actionsPayload = {
	status = "ready",
	actions = {
		{ name = "window-close", group = "Windows", args = "", desc = "Close the focused window" },
		{ name = "window-fullscreen", group = "Windows", args = "", desc = "Toggle fullscreen" },
		{ name = "spawn", group = "Apps", args = "<cmd...>", desc = "Run a command" },
	},
}
values[keys.actionPicker] = actionsPayload
fire(keys.actionPicker, actionsPayload)
local hotDomain = nodeByKey("umb:domain:hot_corners")
check("el dominio hot_corners esta en la sidebar", hotDomain ~= nil)
if hotDomain ~= nil then hotDomain.props.onClick() end
check("la fila de accion existe con boton Elegir", nodeByKey("umb:action:hot_corners.bottom_left.action") ~= nil and hasText("Elegir…"))
local actionButton = nodeByKey("umb:action:hot_corners.bottom_left.action")
if actionButton ~= nil then actionButton.props.onClick() end
check("el picker de acciones se abre", nodeByKey("umb:pick") ~= nil)
check("el picker lista las acciones", nodeByKey("umb:pick:row:window-close") ~= nil and nodeByKey("umb:pick:row:spawn") ~= nil)
local pickInput = nodeByKey("umb:pick:input")
if pickInput ~= nil then pickInput.props.onChange("fullscreen") end
check("el picker filtra por busqueda", nodeByKey("umb:pick:row:window-fullscreen") ~= nil and nodeByKey("umb:pick:row:window-close") == nil)
local pickRow = nodeByKey("umb:pick:row:window-fullscreen")
if pickRow ~= nil then pickRow.props.onClick() end
local afterPick = sent[#sent]
check("elegir accion publica set", afterPick.value.action == "set" and afterPick.value.key == "hot_corners.bottom_left.action", tostring(afterPick.value.action))
check("elegir accion manda su nombre", afterPick.value.value == "window-fullscreen", tostring(afterPick.value.value))
check("elegir cierra el picker", nodeByKey("umb:pick") == nil)

-- Picker: volver a abrir, modo manual y escribir a mano.
actionButton = nodeByKey("umb:action:hot_corners.bottom_left.action")
if actionButton ~= nil then actionButton.props.onClick() end
local manualToggle = nodeByKey("umb:pick:manual-toggle")
if manualToggle ~= nil then manualToggle.props.onClick() end
local manualInput = nodeByKey("umb:pick:manual")
check("modo manual muestra el input de texto", manualInput ~= nil)
if manualInput ~= nil then
	manualInput.props.onSubmit("custom-action --flag")
	local manualPedido = sent[#sent]
	check("modo manual publica el texto tal cual", manualPedido.value.action == "set" and manualPedido.value.value == "custom-action --flag", tostring(manualPedido.value.value))
end
check("modo manual cierra el picker", nodeByKey("umb:pick") == nil)

-- Volver a la home sigue andando.
local back = nodeByKey("umb:back")
if back ~= nil then back.props.onClick() end
check("volver repinta la home", hasText("home.card.kitty.title"))

-- ── P12b: fallback generico de la fila cuando la clave no tiene texto ───────
-- Se inyecta una fila con una clave inventada (sin texto en help.luau ni por
-- sufijo): la segunda linea usa `umbriel.help.bool` (T devuelve la clave en
-- este arnes) y nunca queda vacia.
local fallbackRow = {
	key = "appearance.misterio_zzz", type = "bool", value = true, default = nil,
	source = "default", orphan = false, template = false, group = "",
}
table.insert(index.domains["appearance"].rows, fallbackRow)
index.domains["appearance"].count += 1
ready.total += 1
fire(keys.umbriel, ready)
local umbCardBack = nodeByKey("card:umbriel")
if umbCardBack ~= nil then umbCardBack.props.onClick() end
fire(keys.nav, { page = "umbriel", domain = "appearance", query = "", filter = "all" })
local fallbackNode = nodeByKey("umb:row:appearance.misterio_zzz")
check("la fila sin texto se dibuja igual", fallbackNode ~= nil)
if fallbackNode ~= nil then
	local detail = fallbackNode.children[1].children[2]
	check("la fila sin texto usa el fallback bool de i18n", detail.props.text == "umbriel.help.bool", detail.props.text)
	check("el fallback no esta vacio", type(detail.props.text) == "string" and detail.props.text ~= "")
end


-- ── P8f: picker de acciones de Umbriel paginado (H-04, 194 acciones) ───────

local MANY_UMB = {}
for i = 1, 194 do
	MANY_UMB[i] = { name = string.format("uact%03d", i), group = "General", args = "", desc = "U " .. tostring(i) }
end
fire(keys.actionPicker, { status = "ready", actions = MANY_UMB, updatedAt = 0 })
local umbCardMany = nodeByKey("card:umbriel")
if umbCardMany ~= nil then umbCardMany.props.onClick() end
local hotMany = nodeByKey("umb:domain:hot_corners")
if hotMany ~= nil then hotMany.props.onClick() end
local actionMany = nodeByKey("umb:action:hot_corners.bottom_left.action")
if actionMany ~= nil then actionMany.props.onClick() end
check("H-04 umbriel: picker paginado visible", nodeByKey("umb:pick:pager") ~= nil and nodeByKey("umb:pick:page") ~= nil)
check("H-04 umbriel: la primera pagina no dibuja las 194", (function()
	local count = 0
	for _, node in ipairs(nodesWhere(function(n)
		local key = n.props and n.props.key
		return type(key) == "string" and string.sub(key, 1, 13) == "umb:pick:row:"
	end)) do count += 1 end
	return count > 0 and count < 194
end)())
local seenUmb = {}
local visitedUmb = 0
local umbFits = true
local umbGuard = 0
while true do
	umbGuard += 1
	if umbGuard > 40 then break end
	for _, node in ipairs(nodesWhere(function(n)
		local key = n.props and n.props.key
		return type(key) == "string" and string.sub(key, 1, 13) == "umb:pick:row:"
	end)) do
		local key = tostring(node.props.key)
		if not seenUmb[key] then seenUmb[key] = true; visitedUmb += 1 end
	end
	local listNode = nodeByKey("umb:pick:list")
	if listNode ~= nil then
		local used = 0
		local children = listNode.children or {}
		for index, child in ipairs(children) do
			used += tonumber(child.props and child.props.height) or 0
			if index > 1 then used += tonumber(tokens.space.xxs) end
		end
		if used > listNode.props.height then umbFits = false end
	end
	local nextUmb = nodeByKey("umb:pick:next")
	if nextUmb == nil or nextUmb.props.enabled ~= true then break end
	nextUmb.props.onClick()
end
check("H-04 umbriel: las 194 acciones son alcanzables", visitedUmb == 194, visitedUmb)
check("H-04 umbriel: alto por pagina entra en el contenedor", umbFits)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
