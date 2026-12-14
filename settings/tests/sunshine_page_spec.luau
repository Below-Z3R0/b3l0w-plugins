--!nocheck
-- Spec de la pagina de Sunshine (P7): la tarjeta abre la pagina, render de
-- servicio/version/config/apps en solo lectura, manager web, iniciar/detener
-- y terminal, estados de carga/error, Escape y ausencia de credenciales.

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

local ACTIVE = {
	status = "ready",
	data = {
		serviceState = "active",
		version = "2026.1127.15710",
		conf = {
			capture = "wlr",
			encoder = "vaapi",
			output_name = "eDP-1",
			sunshine_name = "parrallel-cachyos",
		},
		apps = {
			env = { { name = "PATH", value = "$(PATH):$(HOME)/.local/bin" } },
			apps = {
				{ name = "Desktop", command = "", image = "desktop.png" },
				{ name = "Steam Big Picture", command = "setsid steam steam://open/bigpicture", image = "steam.png" },
			},
			envCount = 1,
			appCount = 2,
		},
	},
	updatedAt = 0,
}

values[keys.snapshot] = { backend = { available = true, version = "0.1.0" }, updatedAt = 0 }
values[keys.sunshine] = ACTIVE
screen.open({}, "float")
check("la home dibuja la grilla", hasText("home.card.kitty.title"))

-- ── 1. la tarjeta abre la pagina y pide el estado ──────────────────────────

local card = nodeByKey("card:sunshine")
check("la home tiene la tarjeta de Sunshine", card ~= nil)
local antes = #sent
if card ~= nil then
	card.props.onClick()
	check("la tarjeta abre la pagina", hasText("sunshine.title"))
	check("abrir Sunshine pide el estado al service", #sent == antes + 1, #sent - antes)
	local pedido = lastRequest()
	check("el pedido es sunshine", pedido ~= nil and pedido.action == "sunshine", pedido and pedido.action)
	check("el pedido de lectura no lleva op", pedido ~= nil and pedido.op == nil)
	check("el pedido de lectura no pide terminal", pedido ~= nil and pedido.terminal == nil)
end

-- Servicio, version.
check("el servicio activo se ve", hasText("sunshine.service.active"))
check("la version se ve", hasText("2026.1127.15710"))

-- Config en solo lectura.
check("el aviso de solo lectura se ve", hasText("sunshine.config.readOnly"))
check("capture se ve", hasText("wlr"))
check("encoder se ve", hasText("vaapi"))
check("output_name se ve", hasText("eDP-1"))
check("sunshine_name se ve", hasText("parrallel-cachyos"))

-- Apps.
check("la app Desktop se ve", hasText("Desktop"))
check("la app Steam se ve", hasText("Steam Big Picture"))
check("el comando de la app se ve", hasTextContaining("steam://open/bigpicture"))
check("la app sin comando dice sin comando", hasText("sunshine.apps.noCommand"))

-- Manager web.
local openBtn = nodeByKey("sun:open")
check("hay boton de manager web", openBtn ~= nil)
if openBtn ~= nil then
	antes = #sent
	openBtn.props.onClick()
	check("abrir manager publica un pedido", #sent == antes + 1, #sent - antes)
	local pedido = lastRequest()
	check("el pedido es sunshine-open", pedido ~= nil and pedido.action == "sunshine-open", pedido and pedido.action)
	check("el pedido de manager no lleva url", pedido ~= nil and pedido.url == nil)
end
check("la URL del manager se muestra", hasText("sunshine.manager.url"))

-- ── 2. activo: Detener y terminal ──────────────────────────────────────────

local stopBtn = nodeByKey("sun:stop")
check("activo ofrece detener", stopBtn ~= nil)
if stopBtn ~= nil then
	stopBtn.props.onClick()
	local pedido = lastRequest()
	check("detener publica sunshine op=stop", pedido ~= nil and pedido.action == "sunshine" and pedido.op == "stop", pedido and pedido.op)
end
local termBtn = nodeByKey("sun:terminal")
check("hay boton de terminal", termBtn ~= nil)
if termBtn ~= nil then
	termBtn.props.onClick()
	local pedido = lastRequest()
	check("terminal publica sunshine terminal op=start", pedido ~= nil and pedido.action == "sunshine" and pedido.terminal == true and pedido.op == "start", pedido and pedido.action)
end

-- ── 3. inactivo: Iniciar ───────────────────────────────────────────────────

local INACTIVE = {
	status = "ready",
	data = {
		serviceState = "inactive",
		version = "2026.1127.15710",
		conf = ACTIVE.data.conf,
		apps = ACTIVE.data.apps,
	},
	updatedAt = 1,
}
fire(keys.sunshine, INACTIVE)
check("el servicio inactivo se ve", hasText("sunshine.service.inactive"))
local startBtn = nodeByKey("sun:start")
check("inactivo ofrece iniciar", startBtn ~= nil)
if startBtn ~= nil then
	startBtn.props.onClick()
	local pedido = lastRequest()
	check("iniciar publica sunshine op=start", pedido ~= nil and pedido.action == "sunshine" and pedido.op == "start", pedido and pedido.op)
end
check("inactivo ya no ofrece detener", nodeByKey("sun:stop") == nil)

-- ── 4. navegacion: Escape vuelve a la home ─────────────────────────────────

screen.onKey("Escape", true)
check("Escape vuelve a la home", hasText("home.card.kitty.title"))

-- ── 5. estados de carga y error ────────────────────────────────────────────

screen.close()
values[keys.sunshine] = { status = "loading" }
screen.open({}, "float")
local card2 = nodeByKey("card:sunshine")
if card2 ~= nil then card2.props.onClick() end
check("sin estado la pagina dice que carga", hasText("sunshine.loading"))

values[keys.sunshine] = { status = "error", message = "boom" }
fire(keys.sunshine, values[keys.sunshine])
check("un error se ve en la pagina", hasText("sunshine.error.title"))
check("el error trae detalle", hasText("boom"))

-- ── 6. sin credenciales y sin comandos en los pedidos ──────────────────────

check("la pagina no muestra credenciales", not hasTextContaining("credential") and not hasTextContaining("password"))
for _, item in ipairs(sent) do
	if item.key == keys.request then
		local value = item.value
		check("el pedido de Sunshine no lleva argv", value.argv == nil)
		check("el pedido de Sunshine no lleva comando", value.command == nil and value.cmd == nil)
		check("el pedido de Sunshine no lleva sudo", value.sudo == nil)
	end
end

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
