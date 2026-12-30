--!nocheck
-- Spec de la pagina de Editor (P9d) y de la tarjeta de la home.
--
-- El panel no lanza procesos: cada control publica un pedido. La pagina
-- dibuja lo que el service publica en `keys.nvim`: la version de nvim, el
-- commit de LazyVim, los plugins del lock, los extras reales y las doce
-- opciones de `options.lua`.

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

local function countKey(prefix)
	return #nodesWithKey(prefix)
end

local function nodeWithKey(key)
	return nodesWhere(function(node) return node.props and node.props.key == key end)[1]
end

-- P12d: las doce opciones se paginan por alto. Navegacion con el paginador.
local function resetPages(prevKey)
	local guard = 0
	while guard < 30 do
		local prev = nodeWithKey(prevKey)
		if prev == nil or prev.props.enabled ~= true then break end
		prev.props.onClick()
		guard += 1
	end
end

local function findOnPage(key, prevKey, nextKey)
	local node = nodeWithKey(key)
	if node ~= nil then return node end
	resetPages(prevKey)
	local guard = 0
	while guard < 30 do
		node = nodeWithKey(key)
		if node ~= nil then return node end
		local nxt = nodeWithKey(nextKey)
		if nxt == nil or nxt.props.enabled ~= true then break end
		nxt.props.onClick()
		guard += 1
	end
	return nodeWithKey(key)
end

-- Un control del host dispara `onClick` (botones) o `onChange` (toggles,
-- selects, sliders y el buscador): el spec llama el que corresponda.
local function clickKey(key, valor)
	local node = nodeWithKey(key)
	if node == nil then return false end
	if type(node.props.onClick) == "function" then
		node.props.onClick()
		return true
	end
	if type(node.props.onChange) == "function" then
		if valor ~= nil then
			node.props.onChange(valor)
		else
			node.props.onChange(true)
		end
		return true
	end
	return false
end

-- ── 1. el estado que el service publica ─────────────────────────────────────

values[keys.snapshot] = {
	backend = { available = true, version = "0.1.0", noctalia = { available = true }, umbriel = { available = true } },
	updatedAt = 0,
}

-- El estado REAL de la maquina del usuario: LazyVim 16.0.3 en
-- `855de226`, 48 plugins, 11 extras activos de 115 disponibles.
values[keys.nvim] = {
	status = "ready",
	nvimVersion = "v0.13.0",
	lazyvimSha = "855de226",
	plugins = 48,
	active = {
		"lazyvim.plugins.extras.lang.go",
		"lazyvim.plugins.extras.lang.typescript",
	},
	available = {
		"lazyvim.plugins.extras.lang.go",
		"lazyvim.plugins.extras.lang.typescript",
		"lazyvim.plugins.extras.ai.copilot",
		"lazyvim.plugins.extras.editor.cursorline",
	},
	options = {
		number = { value = true, raw = "true", line = 4 },
		relativenumber = { value = true, raw = "true", line = 5 },
		scrolloff = { value = 8, raw = "8", line = 6 },
		signcolumn = { value = "yes", raw = "\"yes\"", line = 12 },
	},
	updatedAt = 1,
}

screen.open({}, "float")

-- ── 2. la tarjeta de la home abre la pagina ─────────────────────────────────

local nvimCard
for _, node in ipairs(nodesWhere(function(node)
	local key = node.props and node.props.key
	return type(key) == "string" and string.sub(key, 1, 5) == "card:"
end)) do
	if node.props.key == "card:nvim" then nvimCard = node end
end
check("la home tiene la tarjeta de nvim", nvimCard ~= nil)

local antes = #sent
if nvimCard ~= nil then nvimCard.props.onClick() end
check("el click de la tarjeta de nvim abre la pagina", hasText("nvim.title"))
local pedido = sent[#sent]
check("la tarjeta pide la lectura de nvim", pedido ~= nil and pedido.value.action == "nvim-load", pedido and pedido.value.action)
check("el pedido lleva el nonce", pedido ~= nil and type(pedido.value.nonce) == "string" and pedido.value.nonce ~= "")
check("la pagina no lanza procesos", #sent == antes + 1, #sent - antes)

-- ── 3. la cabecera ──────────────────────────────────────────────────────────

check("la pagina tiene el boton de abrir nvim", nodeWithKey("nv:open") ~= nil)
check("la pagina tiene el boton de abrir carpeta", nodeWithKey("nv:open-dir") ~= nil)
check("la pagina tiene el boton de refrescar", nodeWithKey("nv:refresh") ~= nil)
check("la pagina tiene el boton de volver", nodeWithKey("nv:back") ~= nil)
check("la pagina tiene el boton de cerrar", nodeWithKey("nv:close") ~= nil)

-- ── 4. el estado real ───────────────────────────────────────────────────────

check("la pagina muestra la version de nvim", hasTextContaining("v0.13.0"))
check("la pagina muestra el commit de LazyVim", hasTextContaining("855de226"))
check("la pagina muestra los plugins", hasText("nvim.status.pluginsCount"))
check("la pagina muestra los extras activos sobre los disponibles", hasText("nvim.status.extrasCount"))
check("la pagina avisa que el tema lo maneja Noctalia", hasText("nvim.theme.note"))
check("la pagina avisa que hay que reabrir nvim", hasText("nvim.options.hint"))

-- ── 5. las doce opciones (paginadas por alto) ───────────────────────────────

-- Recorre las paginas juntando los controles y verifica que cada pagina entra
-- en el alto del contenedor.
local seen = {}
local visited = 0
local fits = true
local fitDetail = ""
resetPages("nv:prev")
local guard = 0
while true do
	guard += 1
	if guard > 20 then break end
	visited += 1
	for _, node in ipairs(nodesWhere(function(n)
		local key = n.props and n.props.key
		if type(key) ~= "string" then return false end
		return string.find(key, "nv:toggle:", 1, true) == 1
			or string.find(key, "nv:select:", 1, true) == 1
			or string.find(key, "nv:slider:", 1, true) == 1
	end)) do
		seen[node.props.key] = true
	end
	local listNode = nodeWithKey("nv:options")
	if listNode ~= nil then
		local used = 0
		local children = listNode.children or {}
		for index, child in ipairs(children) do
			used += tonumber(child.props and child.props.height) or 0
			if index > 1 then used += tokens.gap.section end
		end
		if used > listNode.props.height then
			fits = false
			fitDetail = tostring(used) .. ">" .. tostring(listNode.props.height)
		end
	end
	local nxt = nodeWithKey("nv:next")
	if nxt == nil or nxt.props.enabled ~= true then break end
	nxt.props.onClick()
end
resetPages("nv:prev")
local totalControls = 0
for _ in pairs(seen) do totalControls += 1 end
check("la pagina tiene paginador", nodeWithKey("nv:pager") ~= nil)
check("las opciones se reparten en mas de una pagina", visited >= 2, visited)
check("la pagina dibuja las doce opciones en las paginas", totalControls == 12, totalControls)
check("cada pagina de opciones entra en su alto", fits, fitDetail)
local togglesTotal = 0
for key in pairs(seen) do
	if string.find(key, "nv:toggle:", 1, true) == 1 then togglesTotal += 1 end
end
check("la pagina dibuja los ocho toggles", togglesTotal == 8, togglesTotal)
check("el select queda alcanzable", findOnPage("nv:select:signcolumn", "nv:prev", "nv:next") ~= nil)
local slidersTotal = 0
for key in pairs(seen) do
	if string.find(key, "nv:slider:", 1, true) == 1 then slidersTotal += 1 end
end
check("la pagina dibuja los tres sliders", slidersTotal == 3, slidersTotal)

-- Los ocho booleanos: se buscan recorriendo las paginas (P12d); el
-- control tiene que estar en ALGUNA pagina, no solo en la primera.
for _, option in ipairs({ "number", "relativenumber", "cursorline", "ignorecase",
	"smartcase", "undofile", "splitright", "splitbelow" }) do
	check("la pagina tiene el control de " .. option, findOnPage("nv:toggle:" .. option, "nv:prev", "nv:next") ~= nil)
end
check("la pagina tiene el control de signcolumn", findOnPage("nv:select:signcolumn", "nv:prev", "nv:next") ~= nil)
check("la pagina tiene el control de scrolloff", findOnPage("nv:slider:scrolloff", "nv:prev", "nv:next") ~= nil)
check("la pagina tiene el control de sidescrolloff", findOnPage("nv:slider:sidescrolloff", "nv:prev", "nv:next") ~= nil)
check("la pagina tiene el control de updatetime", findOnPage("nv:slider:updatetime", "nv:prev", "nv:next") ~= nil)
-- Las notas van en 2 lineas con alto propio y tooltip (P12d).
check("la nota de opciones esta con maxLines 2", (function()
	local node = nodeWithKey("nv:options-hint")
	return node ~= nil and node.props.maxLines == 2 and type(node.props.tooltip) == "string"
end)())
check("la nota del tema esta con maxLines 2", (function()
	local node = nodeWithKey("nv:theme-note")
	return node ~= nil and node.props.maxLines == 2 and type(node.props.tooltip) == "string"
end)())
resetPages("nv:prev")

-- ── 5b. la descripcion de cada opcion (P12d-2) ─────────────────────────────

-- Cada fila lleva el nombre arriba y la descripcion debajo (micro, una linea).
-- Las filas se paginan: se buscan en todas las paginas.
local descTexts = {}
local descCount = 0
local guardDesc = 0
resetPages("nv:prev")
while true do
	guardDesc += 1
	if guardDesc > 30 then break end
	for _, node in ipairs(nodesWhere(function(n)
		local key = n.props and n.props.key
		return type(key) == "string" and string.sub(key, 1, #"nv:field-desc:") == "nv:field-desc:"
	end)) do
		descTexts[tostring(node.props.key)] = tostring(node.props.text)
		descCount += 1
	end
	local nextBtn = nodeWithKey("nv:next")
	if nextBtn == nil or nextBtn.props.enabled ~= true then break end
	nextBtn.props.onClick()
end
resetPages("nv:prev")
check("las filas muestran la descripcion", descCount > 0, descCount)
check("la descripcion de signcolumn no esta vacia",
	descTexts["nv:field-desc:signcolumn"] ~= nil and descTexts["nv:field-desc:signcolumn"] ~= "",
	descTexts["nv:field-desc:signcolumn"])
check("la descripcion de signcolumn viene del catalogo",
	descTexts["nv:field-desc:signcolumn"] == neovimHelp.description("signcolumn", "en"),
	descTexts["nv:field-desc:signcolumn"])
check("la descripcion de scrolloff no esta vacia",
	descTexts["nv:field-desc:scrolloff"] ~= nil and descTexts["nv:field-desc:scrolloff"] ~= "",
	descTexts["nv:field-desc:scrolloff"])
check("la descripcion es de una sola linea", (function()
	local text = descTexts["nv:field-desc:signcolumn"]
	if text == nil then return false end
	return string.find(text, "\n", 1, true) == nil
end)())

-- El select de signcolumn muestra la etiqueta legible y escribe el crudo.
local signSelect = findOnPage("nv:select:signcolumn", "nv:prev", "nv:next")
check("el select de signcolumn existe", signSelect ~= nil)
if signSelect ~= nil then
	local opts = signSelect.props.options or {}
	check("el select de signcolumn tiene tres opciones", #opts == 3, #opts)
	-- El arnes resuelve el idioma a "en": las etiquetas son las inglesas.
	check("el select muestra la etiqueta legible", opts[1] == "Yes", opts[1])
	check("el select no muestra el valor crudo", opts[1] ~= "yes", opts[1])
	-- El valor que se escribe sigue siendo el crudo. El indice del host es
	-- 0-based: 0 = "yes", 1 = "no", 2 = "auto".
	antes = #sent
	signSelect.props.onChange(1, "No")
	pedido = sent[#sent]
	check("el select de signcolumn escribe el valor crudo",
		pedido.value.value == "no", tostring(pedido.value and pedido.value.value))
	check("el select de signcolumn publica un pedido", #sent > antes)
	-- Sin indice, la etiqueta visible se resuelve al valor crudo.
	signSelect.props.onChange(nil, "Automatic")
	pedido = sent[#sent]
	check("el select por etiqueta escribe el valor crudo",
		pedido.value.value == "auto", tostring(pedido.value and pedido.value.value))
end
-- Se vuelve a la primera pagina: las comprobaciones siguientes miran la
-- pagina uno.
resetPages("nv:prev")

-- El valor del toggle sale del ARCHIVO (no de un default inventado).
local toggleNumber = nodeWithKey("nv:toggle:number")
check("el toggle de number sale encendido (el archivo dice true)",
	toggleNumber ~= nil and toggleNumber.props.checked == true, toggleNumber and tostring(toggleNumber.props.checked))

-- Un toggle publica el pedido con la clave y el valor.
antes = #sent
-- El toggle esta ENCENDIDO (el archivo dice `number = true`): al pulsarlo
-- el host entrega el valor nuevo, `false`.
clickKey("nv:toggle:number", false)
pedido = sent[#sent]
check("el toggle publica un pedido", #sent > antes)
check("el pedido va al canal del service", pedido.key == keys.request, pedido.key)
check("el pedido es nvim-set-option", pedido.value.action == "nvim-set-option", pedido.value.action)
check("el pedido lleva la clave", pedido.value.key == "number", tostring(pedido.value.key))
check("el pedido lleva el valor", pedido.value.value == false, tostring(pedido.value.value))

-- ── 6. la vista de extras ───────────────────────────────────────────────────

check("la pagina tiene el boton de extras", nodeWithKey("nv:extras-open") ~= nil)
clickKey("nv:extras-open")
check("la vista de extras se abre", nodeWithKey("nv:extras:input") ~= nil)
check("la vista de extras tiene el buscador", nodeWithKey("nv:extras:input") ~= nil)
check("la vista de extras tiene el boton de volver", nodeWithKey("nv:extras:close") ~= nil)
check("la vista de extras lista los extras", countKey("nv:extra-toggle:") == 4, countKey("nv:extra-toggle:"))
check("la vista de extras muestra el id sin el prefijo", hasText("lang.go"))
check("la vista de extras muestra el id corto del otro", hasText("ai.copilot"))
check("la vista de extras muestra el grupo", hasText("lang"))
check("la vista de extras tiene el paginador", nodeWithKey("nv:extras:pager") ~= nil)
check("la vista de extras cuenta los mostrados y los activos", hasText("nvim.extras.count"))

-- Un toggle de extra publica el pedido con el id COMPLETO y el estado.
antes = #sent
clickKey("nv:extra-toggle:ai.copilot", true)
pedido = sent[#sent]
check("el extra publica un pedido", #sent > antes)
check("el pedido es nvim-toggle-extra", pedido.value.action == "nvim-toggle-extra", pedido.value.action)
check("el pedido lleva el id completo", pedido.value.id == "lazyvim.plugins.extras.ai.copilot", tostring(pedido.value.id))
check("el pedido lleva el estado", pedido.value.enabled == true, tostring(pedido.value.enabled))

-- Un extra que ya esta activo se ve encendido.
local toggleGo = nodeWithKey("nv:extra-toggle:lang.go")
check("el extra activo se ve encendido", toggleGo ~= nil and toggleGo.props.checked == true, toggleGo and tostring(toggleGo.props.checked))

-- El buscador filtra la lista (es local: no pide nada al service).
antes = #sent
local input = nodeWithKey("nv:extras:input")
if input ~= nil and type(input.props.onChange) == "function" then
	input.props.onChange("editor")
end
check("el buscador no pide nada al service", #sent == antes)
check("el buscador filtra la lista", countKey("nv:extra-toggle:") == 1, countKey("nv:extra-toggle:"))

-- Volver a la pagina de las opciones.
clickKey("nv:extras:close")
check("se vuelve a la pagina de las opciones", nodeWithKey("nv:extras-open") ~= nil)

-- ── 7. los errores del service ──────────────────────────────────────────────

values[keys.nvim] = {
	status = "ready",
	nvimVersion = "v0.13.0",
	lazyvimSha = "855de226",
	plugins = 48,
	active = {},
	available = {},
	options = {},
	error = "nvim.error.syntax",
	updatedAt = 2,
}
fire(keys.nvim, values[keys.nvim])
check("la pagina muestra el error del service", hasText("nvim.error.syntax"))

print("TOTAL: " .. ok .. " ok, " .. fallas .. " fallas")
if fallas > 0 then error("fallas en neovim_page_spec") end
