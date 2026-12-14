--!nocheck
-- Spec de la pagina de Tailscale (P7): la tarjeta de la home abre la pagina,
-- render de estado/nodos, acciones de usuario y fallback a terminal para
-- root/login, estados de carga/error, Escape y reglas del panel.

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

local function nodeByKey(key)
	return nodesWhere(function(node) return node.props and node.props.key == key end)[1]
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

local function lastRequest()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.request then out = item.value end
	end
	return out
end

local RUNNING = {
	status = "ready",
	rootRequired = false,
	data = {
		backendState = "Running",
		version = "1.106.5",
		authUrl = "",
		tailnet = "below-z3r0.github",
		magicDns = "tail19b928.ts.net",
		ips = { "100.120.59.1", "fd7a:115c:a1e0::9301:3bd7" },
		self = { name = "parallel-cachyos", dnsName = "parallel-cachyos.tail19b928.ts.net", os = "linux", ip = "100.120.59.1" },
		peers = {
			{ id = "nHDph", name = "A17 de Aleeza", dnsName = "a17-de-aleeza.tail19b928.ts.net", os = "android", online = false, lastSeen = "2026-11-12T07:02:52.1Z", ip = "100.79.103.57" },
			{ id = "nsQe", name = "Redmi Note 13 Pro 5G", dnsName = "redmi-note-13-pro-5g.tail19b928.ts.net", os = "android", online = true, lastSeen = "2026-12-14T12:51:52.1Z", ip = "100.101.43.56" },
		},
		onlineCount = 1,
		peerCount = 2,
		health = {},
	},
	updatedAt = 0,
}

values[keys.snapshot] = { backend = { available = true, version = "0.1.0" }, updatedAt = 0 }
values[keys.tailscale] = RUNNING
screen.open({}, "float")
check("la home dibuja la grilla", hasText("home.card.kitty.title"))
check("la home conserva 13 tarjetas", #nodesWhere(function(n) local k = n.props and n.props.key; return type(k) == "string" and string.sub(k, 1, 5) == "card:" end) == 13)

-- ── 1. la tarjeta abre la pagina y pide el estado ──────────────────────────

local card = nodeByKey("card:tailscale")
check("la home tiene la tarjeta de Tailscale", card ~= nil)
local antes = #sent
if card ~= nil then
	card.props.onClick()
	check("la tarjeta abre la pagina", hasText("tailscale.title"))
	check("abrir Tailscale pide el estado al service", #sent == antes + 1, #sent - antes)
	local pedido = lastRequest()
	check("el pedido es tailscale", pedido ~= nil and pedido.action == "tailscale", pedido and pedido.action)
	check("el pedido no lleva target", pedido ~= nil and pedido.target == nil)
end

-- Estado propio y nodos.
check("el estado Running se ve", hasText("tailscale.state.running"))
check("la version se ve", hasText("1.106.5"))
check("el hostname se ve", hasText("parallel-cachyos"))
check("la IP propia se ve", hasTextContaining("100.120.59.1"))
check("el tailnet se ve", hasText("below-z3r0.github"))
check("el nodo A17 se ve", hasText("A17 de Aleeza"))
check("la IP del nodo se ve", hasText("100.79.103.57"))
check("el SO del nodo se ve", hasText("android"))
check("el chip online se ve", hasText("tailscale.nodes.online"))
check("el chip offline se ve", hasText("tailscale.nodes.offline"))
check("la ultima vez del nodo se ve", hasText("tailscale.nodes.lastSeen"))
check("el contador de nodos se ve", hasTextContaining("tailscale.nodes.count"))

-- Conectado: Desconectar y terminal.
local down = nodeByKey("ts:down")
check("conectado ofrece desconectar", down ~= nil)
if down ~= nil then
	antes = #sent
	down.props.onClick()
	local pedido = lastRequest()
	check("desconectar publica tailscale-down", pedido ~= nil and pedido.action == "tailscale-down", pedido and pedido.action)
	check("desconectar no pide terminal", pedido ~= nil and pedido.terminal == nil)
end
local terminal = nodeByKey("ts:terminal")
check("hay boton de terminal", terminal ~= nil)
if terminal ~= nil then
	antes = #sent
	terminal.props.onClick()
	local pedido = lastRequest()
	check("terminal de conectado publica tailscale-down con terminal", pedido ~= nil and pedido.action == "tailscale-down" and pedido.terminal == true, pedido and pedido.action)
end

-- ── 2. desconectado: Conectar publica tailscale-up ─────────────────────────

local STOPPED = {
	status = "ready",
	rootRequired = false,
	data = { backendState = "Stopped", version = "1.106.5", authUrl = "", ips = {}, self = {}, peers = {}, onlineCount = 0, health = {} },
	updatedAt = 1,
}
fire(keys.tailscale, STOPPED)
check("Stopped se ve", hasText("tailscale.state.stopped"))
check("sin peers se ve el vacio", hasText("tailscale.nodes.empty"))
local up = nodeByKey("ts:up")
check("desconectado ofrece conectar", up ~= nil)
if up ~= nil then
	up.props.onClick()
	local pedido = lastRequest()
	check("conectar publica tailscale-up", pedido ~= nil and pedido.action == "tailscale-up", pedido and pedido.action)
	check("conectar no pide terminal", pedido ~= nil and pedido.terminal == nil)
end

-- ── 3. pide root: aviso y terminal ─────────────────────────────────────────

local ROOT = {
	status = "ready",
	rootRequired = true,
	error = "tailscale.error.root",
	data = { backendState = "Stopped", version = "1.106.5", authUrl = "", ips = {}, self = {}, peers = {}, onlineCount = 0, health = {} },
	updatedAt = 2,
}
fire(keys.tailscale, ROOT)
check("el aviso de root se ve", hasText("tailscale.rootNote"))
check("el error de root se ve en la cabecera", hasText("tailscale.error.root"))
local rootTerm = nodeByKey("ts:terminal")
check("con root hay boton de terminal", rootTerm ~= nil)
if rootTerm ~= nil then
	rootTerm.props.onClick()
	local pedido = lastRequest()
	check("terminal con root publica tailscale-up terminal", pedido ~= nil and pedido.action == "tailscale-up" and pedido.terminal == true, pedido and pedido.action)
end

-- ── 4. login pendiente: AuthURL y terminal ─────────────────────────────────

local LOGIN = {
	status = "ready",
	rootRequired = false,
	data = { backendState = "NeedsLogin", version = "1.106.5", authUrl = "https://login.tailscale.com/a/x", ips = {}, self = {}, peers = {}, onlineCount = 0, health = {} },
	updatedAt = 3,
}
fire(keys.tailscale, LOGIN)
check("NeedsLogin se ve", hasText("tailscale.state.needsLogin"))
check("el aviso de login se ve", hasText("tailscale.authPending"))
check("no ofrece conectar directo con login pendiente", nodeByKey("ts:up") == nil)
local login = nodeByKey("ts:login")
check("ofrece login en terminal", login ~= nil)
if login ~= nil then
	login.props.onClick()
	local pedido = lastRequest()
	check("login publica tailscale-up terminal", pedido ~= nil and pedido.action == "tailscale-up" and pedido.terminal == true, pedido and pedido.action)
end

-- ── 5. navegacion: Escape vuelve a la home ─────────────────────────────────

screen.onKey("Escape", true)
check("Escape vuelve a la home", hasText("home.card.kitty.title"))

-- ── 6. estados de carga y error ────────────────────────────────────────────

screen.close()
values[keys.tailscale] = { status = "loading" }
screen.open({}, "float")
local card2 = nodeByKey("card:tailscale")
if card2 ~= nil then card2.props.onClick() end
check("sin estado la pagina dice que carga", hasText("tailscale.loading"))

values[keys.tailscale] = { status = "error", message = "boom" }
fire(keys.tailscale, values[keys.tailscale])
check("un error se ve en la pagina", hasText("tailscale.error.title"))
check("el error trae detalle", hasText("boom"))

-- ── 7. ningun pedido lleva comando ni argv ─────────────────────────────────

for _, item in ipairs(sent) do
	if item.key == keys.request then
		local value = item.value
		check("el pedido de Tailscale no lleva argv", value.argv == nil)
		check("el pedido de Tailscale no lleva comando", value.command == nil and value.cmd == nil)
		check("el pedido de Tailscale no lleva sudo", value.sudo == nil)
	end
end

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
