--!nocheck
-- Spec de la pagina de Teclado (P9a): la 14.ª tarjeta de la home, las ocho
-- claves de `input.keyboard`, el picker con buscador y los pedidos que
-- publica.
--
-- El panel NO lanza procesos: cada control publica un pedido por
-- `keys.request` y el service es el que los ejecuta.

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
	for _, child in ipairs(node.children or {}) do
		walk(child, visit)
	end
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

local function byKey(key)
	return nodesWhere(function(node) return node.props and node.props.key == key end)
end

local function cards()
	return nodesWhere(function(node)
		local key = node.props and node.props.key
		return type(key) == "string" and string.sub(key, 1, 5) == "card:"
	end)
end

local function lastRequest()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.request then out = item.value end
	end
	return out
end

local function requestsOf(action)
	local out = {}
	for _, item in ipairs(sent) do
		if item.key == keys.request and item.value.action == action then
			table.insert(out, item.value)
		end
	end
	return out
end

-- ── 1. el estado sembrado ───────────────────────────────────────────────────

values[keys.snapshot] = {
	backend = { available = true, version = "0.1.0", noctalia = { available = true }, umbriel = { available = true } },
	updatedAt = 0,
}

values[keys.keyboard] = {
	status = "ready",
	catalog = {
		layouts = {
			{ id = "latam", desc = "Spanish (Latin American)" },
			{ id = "us", desc = "English (US)" },
			{ id = "de", desc = "German" },
		},
		variants = {
			{ id = "nodeadkeys", layout = "latam", desc = "Spanish (Latin American, no dead keys)" },
		},
		options = {
			{ id = "grp", desc = "Switching to another layout" },
			{ id = "nodeadkeys", desc = "No dead keys" },
		},
		models = {
			{ id = "pc105", desc = "Generic 105-key PC" },
		},
		variantsByLayout = {
			latam = { { id = "nodeadkeys", desc = "Spanish (Latin American, no dead keys)" } },
		},
	},
	current = {
		layout = "latam",
		variant = "",
		options = "grp",
		model = "pc105",
		repeat_rate = "25",
		repeat_delay = "600",
		numlock_toggle = "true",
		track_layout = "global",
	},
	active = { names = { "Spanish (Latin American)" }, active = 1, count = 1 },
	-- H-08: una config vieja con CSV deja sobrantes que se avisan.
	layoutExtra = { "gb" },
	updatedAt = 0,
}

-- ── 2. la 14.ª tarjeta ──────────────────────────────────────────────────────

screen.open({}, "float")
check("la home dibuja 14 tarjetas", #cards() == 14, #cards())

local kbCard
for _, node in ipairs(cards()) do
	if node.props.key == "card:keyboard" then kbCard = node end
end
check("la home tiene la tarjeta de Teclado", kbCard ~= nil)
local function glyphsIn(node, out, name)
	if type(node) ~= "table" then return end
	if node.__name == "glyph" and node.props and node.props.name == name then
		table.insert(out, node)
	end
	for _, child in ipairs(node.children or {}) do glyphsIn(child, out, name) end
end
local iconos = {}
if kbCard ~= nil then glyphsIn(kbCard, iconos, "keyboard") end
check("la tarjeta de Teclado tiene su icono", #iconos == 1, #iconos)

-- El click abre la pagina local: publica un pedido, no lanza procesos.
local antes = #sent
kbCard.props.onClick()
check("el click de Teclado publica un pedido", #sent == antes + 1, #sent - antes)
local pedido = lastRequest()
check("el pedido de Teclado es keyboard", pedido ~= nil and pedido.action == "keyboard", pedido and pedido.action)
check("el pedido lleva nonce", pedido ~= nil and type(pedido.nonce) == "string" and pedido.nonce ~= "")

-- ── 3. la pagina: las ocho claves ───────────────────────────────────────────

check("la pagina muestra su titulo", hasText("keyboard.title"))
check("la pagina tiene volver", #byKey("kb:back") == 1)
check("la pagina tiene refrescar", #byKey("kb:refresh") == 1)

-- H-08 (P13b): UN layout (el compositor aplica solo el primero de una lista)
-- y su variante. No hay un slot de layout alterno.
check("el layout se muestra", hasText("latam — Spanish (Latin American)"))
check("la etiqueta del layout esta", hasText("keyboard.field.layout"))
check("no hay un slot de layout alterno", not hasText("keyboard.field.layoutAlt"))
check("la pista de un solo layout esta", hasText("keyboard.hint.singleLayout"))
check("la etiqueta de la variante esta", hasText("keyboard.field.variant"))
check("la etiqueta del modelo esta", hasText("keyboard.field.model"))
check("la etiqueta de la velocidad esta", hasText("keyboard.field.rate"))
check("la etiqueta de la demora esta", hasText("keyboard.field.delay"))
check("la etiqueta de numlock esta", hasText("keyboard.field.numlock"))
check("la etiqueta de track esta", hasText("keyboard.field.track"))
check("el estado del layout activo esta", hasText("keyboard.state.active"))
check("el layout activo se muestra", hasText("Spanish (Latin American)"))
check("el boton de ciclar esta", #byKey("kb:next") == 1)
check("la seccion de opciones esta", hasText("keyboard.options.title"))
check("la seccion de repeticion esta", hasText("keyboard.repeat.title"))
check("la seccion de comportamiento esta", hasText("keyboard.behavior.title"))
check("la opcion elegida se muestra como chip", hasText("grp"))
check("el track layout muestra su explicacion", hasText("keyboard.track.hint"))
check("P12d la ayuda de track va en 2 lineas con tooltip", (function()
	local node = byKey("kb:track-hint")[1]
	return node ~= nil and node.props.maxLines == 2 and type(node.props.tooltip) == "string"
		and node.props.tooltip == "keyboard.track.hint"
end)(), byKey("kb:track-hint")[1] and tostring(byKey("kb:track-hint")[1].props.maxLines))

-- Con layout configurado NO aparece el texto de herencia del keymap.
check("con layout no se avisa del keymap del sistema", not hasText("keyboard.inherit"))

-- H-08: se avisa de los layouts que sobran de una config vieja en CSV.
check("se avisa del layout que sobra", hasText("keyboard.warn.layoutExtra"))

-- ── 4. los controles publican pedidos ──────────────────────────────────────

-- El toggle de numlock publica `keyboard-set` con la clave y el valor.
local toggle = byKey("kb:toggle:numlock_toggle")[1]
check("el toggle de numlock existe", toggle ~= nil)
if toggle ~= nil then
	local antesSet = #sent
	toggle.props.onChange(false)
	local setReq = requestsOf("keyboard-set")
	check("el toggle publica keyboard-set", #setReq == antesSet, #setReq)
	local last = setReq[#setReq]
	check("el pedido lleva la clave", last ~= nil and last.key == "numlock_toggle", last and last.key)
	check("el pedido lleva el valor", last ~= nil and last.value == false, last and tostring(last.value))
end

-- El slider de la velocidad publica el numero.
local slider = byKey("kb:slider:repeat_rate")[1]
check("el slider de la velocidad existe", slider ~= nil)
if slider ~= nil then
	slider.props.onChange(40)
	slider.props.onDragEnd()
	local setReq = requestsOf("keyboard-set")
	local last = setReq[#setReq]
	check("el slider publica keyboard-set", last ~= nil and last.key == "repeat_rate", last and last.key)
	check("el slider publica el numero", last ~= nil and last.value == 40, last and tostring(last.value))
end

-- El select de track layout publica el enum.
local track = byKey("kb:select:track_layout")[1]
check("el select de track existe", track ~= nil)
if track ~= nil then
	track.props.onChange(2, "window")
	local setReq = requestsOf("keyboard-set")
	local last = setReq[#setReq]
	check("el select de track publica keyboard-set", last ~= nil and last.key == "track_layout", last and last.key)
	check("el select de track publica el valor", last ~= nil and last.value == "window", last and tostring(last.value))
end

-- El boton de ciclar publica `keyboard-next`.
local antesNext = #sent
byKey("kb:next")[1].props.onClick()
local nextReq = requestsOf("keyboard-next")
check("el boton de ciclar publica keyboard-next", #nextReq == 1, #nextReq)

-- ── 5. el picker de layouts ─────────────────────────────────────────────────

local antesPick = #sent
byKey("kb:pick-open:layout")[1].props.onClick()
check("abrir el picker publica un pedido", #sent == antesPick, #sent - antesPick)
check("el picker se abre", hasText("keyboard.picker.layout"))
check("el picker tiene buscador", #byKey("kb:pick:input") == 1)
check("el picker tiene contador", hasText("keyboard.picker.count"))

-- El buscador filtra la lista del catalogo.
local input = byKey("kb:pick:input")[1]
input.props.onChange("germ")
check("el buscador filtra", hasText("keyboard.picker.count"))
check("la entrada que matchea se ve", hasText("German"))
check("la que no matchea no se ve", not hasText("English (US)"))

-- Volver a la lista completa y elegir un layout.
input.props.onChange("")
check("la lista completa vuelve", hasText("English (US)"))
local choose = byKey("kb:pick:pick:us")[1]
check("el boton de elegir existe", choose ~= nil)
if choose ~= nil then
	local antesSet = #sent
	choose.props.onClick()
	local setReq = requestsOf("keyboard-set")
	local last = setReq[#setReq]
	check("elegir un layout publica keyboard-set", last ~= nil and last.key == "layout", last and last.key)
	check("elegir un layout publica el id", last ~= nil and last.value == "us", last and tostring(last.value))
	check("elegir un layout no publica un CSV",
		last ~= nil and not string.find(tostring(last.value), ",", 1, true), last and tostring(last.value))
end


-- H-08: la variante se publica como un id solo (no CSV).
local selectVariant = byKey("kb:select:variant")[1]
check("el select de variante existe", selectVariant ~= nil)
if selectVariant ~= nil then
	selectVariant.props.onChange(2, "nodeadkeys")
	local setReq = requestsOf("keyboard-set")
	local last = setReq[#setReq]
	check("la variante publica keyboard-set", last ~= nil and last.key == "variant", last and last.key)
	check("la variante publica un id solo", last ~= nil and last.value == "nodeadkeys", last and tostring(last.value))
	check("la variante no publica un CSV",
		last ~= nil and not string.find(tostring(last.value), ",", 1, true), last and tostring(last.value))
end

-- ── 6. el multiselect de opciones ───────────────────────────────────────────

byKey("kb:options-open")[1].props.onClick()
check("el picker de opciones se abre", hasText("keyboard.picker.options"))
check("el picker de opciones tiene aplicar", #byKey("kb:pick:apply") == 1)
-- La opcion ya escrita arranca marcada.
check("la opcion ya elegida esta marcada", #byKey("kb:pick:toggle:grp") == 1)
-- Marcar otra y aplicar escribe el CSV.
byKey("kb:pick:toggle:nodeadkeys")[1].props.onClick()
local antesSet = #sent
byKey("kb:pick:apply")[1].props.onClick()
local setReq = requestsOf("keyboard-set")
local last = setReq[#setReq]
check("aplicar las opciones publica keyboard-set", last ~= nil and last.key == "options", last and last.key)
check("las opciones se escriben como CSV", last ~= nil and last.value == "grp,nodeadkeys", last and tostring(last.value))

-- ── 7. el estado de error ───────────────────────────────────────────────────

fire(keys.keyboard, {
	status = "ready",
	catalog = values[keys.keyboard].catalog,
	current = values[keys.keyboard].current,
	active = values[keys.keyboard].active,
	error = "keyboard.error.backend",
	updatedAt = 1,
})
check("el error se muestra", hasText("keyboard.error.backend"))

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
