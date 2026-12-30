--!nocheck
-- Spec de la pagina de Terminal (P9b) y de la tarjeta de la home.
--
-- El panel no lanza procesos: cada control publica un pedido. La pagina
-- dibuja lo que el service publica en `keys.kitty`.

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

local function hasTextContaining(fragment)
	return #nodesWhere(function(node)
		local text = node.props and node.props.text
		return type(text) == "string" and string.find(text, fragment, 1, true) ~= nil
	end) > 0
end

local function nodesWithKey(prefix)
	return nodesWhere(function(node)
		local key = node.props and node.props.key
		return type(key) == "string" and string.sub(key, 1, #prefix) == prefix
	end)
end

local function controlsOf(prefix)
	return nodesWhere(function(node)
		local key = node.props and node.props.key
		return type(key) == "string" and string.find(key, prefix, 1, true) == 1
	end)
end

local function byKey(key)
	return nodesWhere(function(node) return node.props and node.props.key == key end)[1]
end

-- P12d: la pagina paginada por alto. Vuelve a la primera pagina y navega con
-- los botones del paginador (como el usuario).
local function resetPages(prevKey)
	local guard = 0
	while guard < 30 do
		local prev = byKey(prevKey)
		if prev == nil or prev.props.enabled ~= true then break end
		prev.props.onClick()
		guard += 1
	end
end

local function findOnPage(key, prevKey, nextKey)
	local node = byKey(key)
	if node ~= nil then return node end
	resetPages(prevKey)
	local guard = 0
	while guard < 30 do
		node = byKey(key)
		if node ~= nil then return node end
		local nxt = byKey(nextKey)
		if nxt == nil or nxt.props.enabled ~= true then break end
		nxt.props.onClick()
		guard += 1
	end
	return byKey(key)
end

-- ── 1. el estado que el service publica ─────────────────────────────────────

values[keys.snapshot] = {
	backend = { available = true, version = "0.1.0", noctalia = { available = true }, umbriel = { available = true } },
	updatedAt = 0,
}

-- El estado de kitty: los valores del archivo, las ocurrencias, las fuentes
-- instaladas y el aviso de fuente faltante.
values[keys.kitty] = {
	status = "ready",
	values = {
		font_family = "JetBrainsMono Nerd Font",
		bold_font = "auto",
		italic_font = "auto",
		font_size = "11.0",
		cursor_shape = "beam",
		cursor_blink_interval = "0",
		disable_ligatures = "never",
		background_opacity = "0.1",
		dynamic_background_opacity = "yes",
		window_padding_width = "12",
		scrollbar = "scrolled",
		tab_bar_style = "powerline",
		tab_bar_edge = "top",
		confirm_os_window_close = "0",
		hide_window_decorations = "titlebar-only",
		open_url_with = "zen",
	},
	occurrences = { cursor = 2, cursor_text_color = 2, font_family = 1 },
	fonts = { "Adwaita Mono", "MesloLGS Nerd Font", "Noto Sans Mono" },
	monoFonts = { "Adwaita Mono", "Noto Sans Mono" },
	fontMissing = true,
	fontRequested = "JetBrainsMono Nerd Font",
	fontResolved = "Noto Sans Mono",
	lastBackup = "",
	updatedAt = 1,
}

screen.open({}, "float")

-- ── 2. la tarjeta de la home abre la pagina ─────────────────────────────────

local kittyCard
for _, node in ipairs(nodesWhere(function(node)
	local key = node.props and node.props.key
	return type(key) == "string" and string.sub(key, 1, 5) == "card:"
end)) do
	if node.props.key == "card:kitty" then kittyCard = node end
end
check("la home tiene la tarjeta de kitty", kittyCard ~= nil)

local antes = #sent
if kittyCard ~= nil then kittyCard.props.onClick() end
check("el click de la tarjeta de kitty abre la pagina", hasText("kitty.title"))
local pedido = sent[#sent]
check("la tarjeta pide la lectura de kitty", pedido ~= nil and pedido.value.action == "kitty", pedido and pedido.value.action)
check("el pedido lleva el nonce", pedido ~= nil and type(pedido.value.nonce) == "string" and pedido.value.nonce ~= "")
check("la pagina no lanza procesos", #sent == antes + 1, #sent - antes)

-- La pagina dibuja las dieciocho claves, repartidas en paginas por alto.
local seenControls = {}
local visitedPages = 0
local pagesFit = true
local fitDetail = ""
local guard = 0
resetPages("kt:prev")
while true do
	guard += 1
	if guard > 30 then break end
	visitedPages += 1
	for _, node in ipairs(nodesWhere(function(n)
		local key = n.props and n.props.key
		if type(key) ~= "string" then return false end
		return string.find(key, "kt:select:", 1, true) == 1
			or string.find(key, "kt:slider:", 1, true) == 1
			or string.find(key, "kt:toggle:", 1, true) == 1
			or string.find(key, "kt:input:", 1, true) == 1
			or string.find(key, "kt:pick-open:", 1, true) == 1
	end)) do
		seenControls[node.props.key] = true
	end
	local listNode = byKey("kt:list")
	if listNode ~= nil then
		local used = 0
		local children = listNode.children or {}
		for index, child in ipairs(children) do
			local h = pager.nodeHeight(child, tokens)
			used += h
			if index > 1 then used += tokens.gap.section end
		end
		if used > listNode.props.height then
			pagesFit = false
			fitDetail = tostring(used) .. ">" .. tostring(listNode.props.height)
		end
	end
	local nextBtn = byKey("kt:next")
	if nextBtn == nil or nextBtn.props.enabled ~= true then break end
	nextBtn.props.onClick()
end
resetPages("kt:prev")
local totalControls = 0
for _ in pairs(seenControls) do totalControls += 1 end
check("la pagina tiene paginador", byKey("kt:pager") ~= nil)
check("hay mas de una pagina (antes todo se apilaba sobre el pie)", visitedPages >= 2, visitedPages)
check("las 18 claves son alcanzables en las paginas", totalControls == 18, totalControls)
check("cada pagina entra en el alto del contenedor", pagesFit, fitDetail)
local selects = controlsOf("kt:select:")
local sliders = controlsOf("kt:slider:")
local toggles = controlsOf("kt:toggle:")
check("la pagina dibuja selects", #selects >= 4, #selects)
check("la pagina dibuja sliders", #sliders >= 1, #sliders)
local toggleNode = findOnPage("kt:toggle:dynamic_background_opacity", "kt:prev", "kt:next")
check("la pagina dibuja el toggle", toggleNode ~= nil)
-- El banner de fuente faltante es un banner con glifo, no texto plano.
local banner = byKey("kt:banner")
check("el aviso de fuente es un banner con glifo", banner ~= nil and byKey("kt:banner-label") ~= nil)
resetPages("kt:prev")

-- El boton de abrir kitty y el de volver.
local openButton = byKey("kt:open")
check("la pagina tiene el boton de abrir kitty", openButton ~= nil)
local back = byKey("kt:back")
check("la pagina tiene volver", back ~= nil)

-- ── 3. el aviso de fuente faltante ──────────────────────────────────────────

check("la pagina avisa que la fuente no esta instalada", hasText("kitty.fonts.missingResolved"))
check("el aviso con la resolucion esta", hasText("kitty.fonts.missingResolved"))

-- ── 4. las ocurrencias ───────────────────────────────────────────────────────

-- `cursor` aparece dos veces en el archivo real, pero NO es una clave
-- editable de esta pagina: el aviso de ocurrencias sale solo para las que
-- si lo son. Se comprueba con una clave duplicada editable.
values[keys.kitty] = {
	status = "ready",
	values = { font_family = "Adwaita Mono", font_size = "11.0" },
	occurrences = { font_family = 2 },
	fonts = { "Adwaita Mono" },
	monoFonts = { "Adwaita Mono" },
	fontMissing = false,
	fontRequested = "Adwaita Mono",
	fontResolved = "Adwaita Mono",
	lastBackup = "",
	updatedAt = 2,
}
fire(keys.kitty, values[keys.kitty])
check("una clave duplicada muestra el conteo", hasText("kitty.occurrences"))

-- Sin aviso cuando la fuente esta instalada.
values[keys.kitty].fontMissing = false
values[keys.kitty].fontResolved = "Adwaita Mono"
fire(keys.kitty, values[keys.kitty])
check("sin fuente faltante no hay aviso", not hasText("kitty.fonts.missingResolved"))

-- ── 5. el picker de fuentes ─────────────────────────────────────────────────

values[keys.kitty].fontMissing = true
values[keys.kitty].fontResolved = "Noto Sans Mono"
values[keys.kitty].fonts = { "Adwaita Mono", "MesloLGS Nerd Font", "Noto Sans Mono", "Noto Serif Bengali" }
values[keys.kitty].monoFonts = { "Adwaita Mono", "Noto Sans Mono", "Noto Serif Bengali" }
fire(keys.kitty, values[keys.kitty])

-- El boton de la fuente principal abre el picker.
local pickButton = findOnPage("kt:pick-open:font_family", "kt:prev", "kt:next")
check("la fuente principal tiene boton de picker", pickButton ~= nil)
if pickButton ~= nil then
	pickButton.props.onClick()
	check("el picker se abre", hasText("kitty.picker.title"))
	check("el picker tiene buscador", #nodesWithKey("kt:pick:input") > 0)
	-- El toggle de monoespaciadas.
	local mono = nodesWhere(function(node) return node.props and node.props.key == "kt:pick:mono" end)[1]
	check("el picker tiene el toggle de monoespaciadas", mono ~= nil)
	-- El buscador filtra la lista (local, sin pedir nada al service).
	local antesPicker = #sent
	local input = nodesWhere(function(node) return node.props and node.props.key == "kt:pick:input" end)[1]
	if input ~= nil then
		input.props.onChange("Serif")
		check("el buscador filtra", hasText("Noto Serif Bengali"))
		check("el buscador saca las que no matchean", not hasText("Adwaita Mono"))
		check("el buscador no pide nada al service", #sent == antesPicker, #sent - antesPicker)
		-- Limpiar el buscador.
		input.props.onChange("")
		-- El toggle de monoespaciadas cambia la lista de ORIGEN: apagado
		-- aparecen tambien las que no son monoespaciadas.
		local mono = nodesWhere(function(node) return node.props and node.props.key == "kt:pick:mono" end)[1]
		if mono ~= nil then
			check("con mono solo se ven las monoespaciadas", not hasText("MesloLGS Nerd Font"))
			mono.props.onChange("false")
			check("el toggle muestra la lista completa", hasText("MesloLGS Nerd Font"))
			mono.props.onChange("true")
		end
	end
	-- Volver del picker.
	local pickBack = nodesWhere(function(node) return node.props and node.props.key == "kt:pick:close" end)[1]
	check("el picker tiene volver", pickBack ~= nil)
	if pickBack ~= nil then
		pickBack.props.onClick()
		check("el picker se cierra", not hasText("kitty.picker.title"))
	end
end

-- ── 6. los pedidos de la pagina ─────────────────────────────────────────────

local function ultimoPedido()
	local last = nil
	for _, item in ipairs(sent) do
		if item.key == keys.request then last = item.value end
	end
	return last
end

-- Un select publica el pedido con la clave y el valor.
local cursorSelect = findOnPage("kt:select:cursor_shape", "kt:prev", "kt:next")
check("el cursor tiene select", cursorSelect ~= nil)
if cursorSelect ~= nil then
	cursorSelect.props.onChange(3, "underline")
	local p = ultimoPedido()
	check("el select publica kitty-set", p ~= nil and p.action == "kitty-set", p and p.action)
	check("el select manda la clave", p ~= nil and p.key == "cursor_shape", p and p.key)
	check("el select manda el valor", p ~= nil and p.value == "underline", p and p.value)
end

-- El host toma `selectedIndex` 0-based: el indice Lua - 1. Y `onChange`
-- entrega ese mismo indice: se resuelve por la posicion + 1.
local selectNodes = nodesWhere(function(node)
	local key = node.props and node.props.key
	return type(key) == "string" and string.find(key, "kt:select:", 1, true) == 1
end)
check("la pagina tiene selects", #selectNodes > 0, #selectNodes)
local shapeSelect
for _, node in ipairs(selectNodes) do
	if node.props.key == "kt:select:cursor_shape" then shapeSelect = node end
end
shapeSelect = findOnPage("kt:select:cursor_shape", "kt:prev", "kt:next")
check("el select de cursor_shape existe", shapeSelect ~= nil)
if shapeSelect ~= nil then
	-- P12d-2: el select MUESTRA la etiqueta legible (`kitty_help.label`) y
	-- sigue ESCRIBIENDO el valor crudo. Se fija el valor vigente en
	-- "underline" (indice Lua 3) -> el host tiene que recibir 2 (0-based).
	values[keys.kitty].values = values[keys.kitty].values or {}
	values[keys.kitty].values.cursor_shape = "underline"
	fire(keys.kitty, values[keys.kitty])
	shapeSelect = byKey("kt:select:cursor_shape")
	local options = shapeSelect.props.options or {}
	-- Las opciones visibles son las etiquetas legibles del catalogo.
	check("las opciones del select son las de kitty", #options == 3, #options)
	-- El arnes resuelve el idioma a "en" (el stub devuelve la clave), asi que
	-- las etiquetas visibles son las inglesas del catalogo.
	check("el select muestra la etiqueta legible", options[1] == "Block", options[1])
	check("el select muestra la etiqueta del valor vigente", options[3] == "Underline", options[3])
	check("el select no muestra el valor crudo", options[3] ~= "underline", options[3])
	-- El indice sigue siendo el del valor CRUDO: "underline" es el 3ro.
	check("el selectedIndex es 0-based", shapeSelect.props.selectedIndex == 2,
		shapeSelect.props.selectedIndex)
	-- El onChange con la posicion 0-based 0 tiene que resolver la PRIMERA
	-- opcion ("block"), no la ultima.
	shapeSelect.props.onChange(0, "")
	local p6b = ultimoPedido()
	check("el onChange resuelve la posicion 0-based", p6b ~= nil and p6b.value == "block",
		p6b and p6b.value)
	-- Si el host no manda indice, se resuelve por la etiqueta visible: el
	-- valor escrito sigue siendo el crudo.
	shapeSelect.props.onChange(nil, "Beam")
	local p6c = ultimoPedido()
	check("el onChange por etiqueta escribe el valor crudo", p6c ~= nil and p6c.value == "beam",
		p6c and p6c.value)
end

-- El toggle publica "yes"/"no".
local dynamicToggle = findOnPage("kt:toggle:dynamic_background_opacity", "kt:prev", "kt:next")
check("la opacidad dinamica tiene toggle", dynamicToggle ~= nil)
if dynamicToggle ~= nil then
	dynamicToggle.props.onChange("false")
	local p = ultimoPedido()
	check("el toggle manda no", p ~= nil and p.value == "no", p and p.value)
end

-- El slider publica al soltar (onDragEnd), no en cada movimiento.
local sizeSlider = findOnPage("kt:slider:font_size", "kt:prev", "kt:next")
check("el tamano tiene slider", sizeSlider ~= nil)
if sizeSlider ~= nil then
	local antesSlider = #sent
	sizeSlider.props.onChange(13)
	check("el slider no escribe mientras se arrastra", #sent == antesSlider, #sent - antesSlider)
	sizeSlider.props.onDragEnd()
	local p = ultimoPedido()
	check("el slider escribe al soltar", p ~= nil and p.key == "font_size", p and p.key)
	check("el slider manda el numero", p ~= nil and p.value == 13, p and p.value)
end

-- ── 6b. la descripcion de cada fila (P12d-2) ─────────────────────────────────

-- Cada fila lleva el nombre arriba y la descripcion debajo (micro, una linea)
-- y el tooltip conserva la clave cruda con el default y las opciones. Las
-- filas se paginan por alto: se buscan en todas las paginas.
local descTexts = {}
local descCount = 0
local guardDesc = 0
resetPages("kt:prev")
while true do
	guardDesc += 1
	if guardDesc > 30 then break end
	for _, node in ipairs(nodesWhere(function(n)
		local key = n.props and n.props.key
		return type(key) == "string" and string.sub(key, 1, #"kt:field-desc:") == "kt:field-desc:"
	end)) do
		descTexts[tostring(node.props.key)] = tostring(node.props.text)
		descCount += 1
	end
	local nextBtn = byKey("kt:next")
	if nextBtn == nil or nextBtn.props.enabled ~= true then break end
	nextBtn.props.onClick()
end
resetPages("kt:prev")
check("las filas muestran la descripcion", descCount > 0, descCount)
check("la descripcion del cursor no esta vacia",
	descTexts["kt:field-desc:cursor_shape"] ~= nil and descTexts["kt:field-desc:cursor_shape"] ~= "",
	descTexts["kt:field-desc:cursor_shape"])
check("la descripcion del cursor viene del catalogo",
	descTexts["kt:field-desc:cursor_shape"] == kittyHelp.description("cursor_shape", "en"),
	descTexts["kt:field-desc:cursor_shape"])
check("la descripcion de la fuente no esta vacia",
	descTexts["kt:field-desc:font_family"] ~= nil and descTexts["kt:field-desc:font_family"] ~= "",
	descTexts["kt:field-desc:font_family"])
check("la descripcion es de una sola linea", (function()
	local text = descTexts["kt:field-desc:cursor_shape"]
	if text == nil then return false end
	return string.find(text, "\n", 1, true) == nil
end)())

-- El boton de abrir kitty.
local openKitty = byKey("kt:open")
if openKitty ~= nil then
	openKitty.props.onClick()
	local p = ultimoPedido()
	check("el boton pide abrir kitty", p ~= nil and p.action == "kitty-open", p and p.action)
end

-- Volver a la home.
local backHome = byKey("kt:back")
if backHome ~= nil then
	backHome.props.onClick()
	check("volver repinta la home", hasText("home.card.kitty.title"))
end

-- ── 7. el boton de deshacer ─────────────────────────────────────────────────

-- Se vuelve a abrir la pagina de Terminal (el watcher solo repinta si esta
-- abierta).
local kittyCardAgain
for _, node in ipairs(nodesWhere(function(node)
	local key = node.props and node.props.key
	return type(key) == "string" and string.sub(key, 1, 5) == "card:"
end)) do
	if node.props.key == "card:kitty" then kittyCardAgain = node end
end
check("la home vuelve a tener la tarjeta de kitty", kittyCardAgain ~= nil)
if kittyCardAgain ~= nil then kittyCardAgain.props.onClick() end

-- Sin backup no hay boton de deshacer.
values[keys.kitty] = {
	status = "ready",
	values = { font_family = "Adwaita Mono" },
	occurrences = {},
	fonts = { "Adwaita Mono" },
	monoFonts = { "Adwaita Mono" },
	fontMissing = false,
	fontRequested = "Adwaita Mono",
	fontResolved = "Adwaita Mono",
	lastBackup = "",
	updatedAt = 3,
}
fire(keys.kitty, values[keys.kitty])
check("sin backup no hay boton de deshacer", #nodesWhere(function(node) return node.props and node.props.key == "kt:undo" end) == 0)

-- Con backup aparece (puede quedar en la primera o segunda pagina).
values[keys.kitty].lastBackup = "/home/usuario/.config/kitty/kitty.conf.bak-123"
fire(keys.kitty, values[keys.kitty])
local undo = findOnPage("kt:undo", "kt:prev", "kt:next")
check("con backup hay boton de deshacer", undo ~= nil)
if undo ~= nil then
	undo.props.onClick()
	local p = ultimoPedido()
	check("deshacer pide kitty-undo", p ~= nil and p.action == "kitty-undo", p and p.action)
end

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
