--!nocheck
-- Spec de la home y del shell (B1), sin sesion grafica.
-- Cubre: 14 tarjetas, ids unicos, targets en la allowlist del service, render
-- con doctor sembrado (listo y ausente), compuerta de panel cerrado, navegacion
-- del placeholder de Umbriel y el pedido IPC de un click.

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

local function cards()
	return nodesWhere(function(node)
		local key = node.props and node.props.key
		return type(key) == "string" and string.sub(key, 1, 5) == "card:"
	end)
end

-- ── 1. catalogo de la home ───────────────────────────────────────────────────

local lista = home.build({ tr = function(key) return key end })
check("home.build devuelve 14 tarjetas", #lista == 14, #lista)
check("la allowlist del service tiene 14 targets", #TARGETS == 14, #TARGETS)

local permitido = {}
for _, id in ipairs(TARGETS) do
	check("target duplicado en la allowlist: " .. id, permitido[id] == nil)
	permitido[id] = true
end

local vistos = {}
for _, card in ipairs(lista) do
	check("id duplicado en la home: " .. tostring(card.id), vistos[card.id] == nil)
	vistos[card.id] = true
	check("target fuera de la allowlist: " .. tostring(card.target), permitido[card.target] == true)
	check("tarjeta sin icono: " .. tostring(card.id), type(card.icon) == "string" and card.icon ~= "")
	check("tarjeta sin titulo traducido: " .. tostring(card.id), type(card.title) == "string" and card.title ~= card.id)
	check("tarjeta sin subtitulo traducido: " .. tostring(card.id), type(card.subtitle) == "string" and card.subtitle ~= "")
end

-- ── 2. render con el backend listo ──────────────────────────────────────────

values[keys.snapshot] = {
	backend = { available = true, version = "0.1.0", noctalia = { available = true }, umbriel = { available = true } },
	updatedAt = 0,
}
screen.open({}, "float")

check("el panel renderiza una vez al abrir", renders.n == 1, renders.n)
check("el panel dibuja el arbol", captured.tree ~= nil)

local root = captured.tree
check("la raiz declara el ancho interno (1076)", root ~= nil and root.props.width == 1076, root and root.props.width)
check("la raiz declara el alto interno (676)", root ~= nil and root.props.height == 676, root and root.props.height)
check("la raiz no lleva fill", root ~= nil and root.props.fill == nil)

check("la home dibuja 14 tarjetas", #cards() == 14, #cards())
check("la cabecera muestra el titulo", hasText("panel.title"))
check("el chip muestra la version del backend", hasText("home.status.version"))
check("el pie muestra la version del plugin", hasText("panel.footer"))

-- P9b: la tarjeta de kitty abre la PAGINA de Terminal (no lanza kitty).
local kittyCard = cards()[1]
check("la primera tarjeta es la de kitty", kittyCard ~= nil and kittyCard.props.key == "card:kitty",
	kittyCard and kittyCard.props.key)
local antes = #sent
kittyCard.props.onClick()
check("el click de la tarjeta de kitty publica un pedido", #sent == antes + 1, #sent - antes)
local pedido = sent[#sent]
check("el pedido va por la clave request", pedido ~= nil and pedido.key == keys.request)
check("el pedido es kitty (la pagina de Terminal)", pedido ~= nil and pedido.value.action == "kitty",
	pedido and pedido.value.action)
check("el pedido lleva nonce", pedido ~= nil and type(pedido.value.nonce) == "string" and pedido.value.nonce ~= "")
check("la tarjeta de kitty abre la pagina", hasText("kitty.title"))

-- Volver a la home desde la pagina de Terminal.
local back = nodesWhere(function(node) return node.props and node.props.key == "kt:back" end)[1]
check("la pagina de Terminal tiene volver", back ~= nil)
if back ~= nil then
	back.props.onClick()
	check("volver de la pagina de Terminal repinta la home", hasText("home.card.kitty.title"))
end

-- Las demas tarjetas siguen publicando `open` con su target.
local yaziCard
for _, node in ipairs(cards()) do
	if node.props.key == "card:yazi" then yaziCard = node end
end
check("la home tiene la tarjeta de yazi", yaziCard ~= nil)
if yaziCard ~= nil then
	antes = #sent
	yaziCard.props.onClick()
	check("el click de una tarjeta publica un pedido", #sent == antes + 1, #sent - antes)
	pedido = sent[#sent]
	check("el pedido va por la clave request", pedido ~= nil and pedido.key == keys.request)
	check("el pedido es open", pedido ~= nil and pedido.value.action == "open", pedido and pedido.value.action)
	check("el pedido lleva el target de la tarjeta", pedido ~= nil and pedido.value.target == "yazi", pedido and pedido.value.target)
	check("el pedido lleva nonce", pedido ~= nil and type(pedido.value.nonce) == "string" and pedido.value.nonce ~= "")
end


-- ── 3. Umbriel: pagina del schema (B2) ──────────────────────────────────────

local sentAntes = #sent
local umbrielCard
for _, node in ipairs(cards()) do
	if node.props.key == "card:umbriel" then umbrielCard = node end
end
check("la home tiene la tarjeta de Umbriel", umbrielCard ~= nil)
if umbrielCard ~= nil then
	umbrielCard.props.onClick()
	check("Umbriel abre la pagina del schema", hasText("umbriel.title"))
	check("abrir Umbriel pide el schema al service", #sent == sentAntes + 1, #sent - sentAntes)
	local schemaPedido = sent[#sent]
	check("el pedido de Umbriel es schema", schemaPedido ~= nil and schemaPedido.value.action == "schema", schemaPedido and schemaPedido.value.action)
	check("sin snapshot la pagina muestra que carga", hasText("umbriel.loading.title"))
	local back = nodesWhere(function(node) return node.props and node.props.glyph == "arrow-left" end)[1]
	check("la pagina de Umbriel tiene volver", back ~= nil)
	if back ~= nil then
		back.props.onClick()
		check("volver repinta la home", hasText("home.card.kitty.title"))
	end
end

-- ── 4. show_status = false apaga el chip ────────────────────────────────────

config.show_status = false
screen.open({}, "float")
check("sin show_status no hay chip de estado", not hasText("home.status.version"))
check("sin chip la home sigue dibujando 14 tarjetas", #cards() == 14, #cards())
config.show_status = nil

-- ── 5. backend ausente: fallback sin romper ─────────────────────────────────

values[keys.snapshot] = { backend = { available = false, reason = "not-installed" }, updatedAt = 0 }
screen.open({}, "float")
check("el aviso de backend ausente se dibuja", hasText("home.status.missing"))
check("con backend ausente la home igual tiene 14 tarjetas", #cards() == 14, #cards())

-- ── 6. compuerta de panel cerrado ───────────────────────────────────────────

screen.close()
local cerrados = renders.n
fire(keys.snapshot, { backend = { available = true, version = "9.9.9" }, updatedAt = 1 })
check("cerrado, el watcher no repinta", renders.n == cerrados, renders.n - cerrados)

screen.open({}, "float")
check("al reabrir vuelve a la home", hasText("home.card.kitty.title"))

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
