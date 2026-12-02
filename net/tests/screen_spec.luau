--!nocheck
-- Spec de la pantalla: compacta y flotante, dos pestañas, textos clave, raíz
-- con el ancho/alto del modo, compuerta de cierre, contexto de pestaña, teclas y wrappers.
--
-- El runner inlina el stub del host y los módulos (state, screen, vistas y los
-- dos wrappers) antes de este archivo: `captured`, `renders` y `fire` son los
-- del stub, y `state`/`screen`/`net_panel`/`net_float` los alias del bundle.

local checks = 0
local failures = 0

local function fail(label, detail)
	failures += 1
	print("FALLA: " .. label .. (detail and (": " .. detail) or ""))
end

local function eq(actual, expected, label)
	checks += 1
	if actual ~= expected then
		fail(label, "esperaba " .. tostring(expected) .. ", obtuve " .. tostring(actual))
	end
end

local function ok(condition, label)
	checks += 1
	if not condition then
		fail(label, nil)
	end
end

local function walk(node, visit)
	if type(node) ~= "table" or type(node.__name) ~= "string" then
		return
	end
	visit(node)
	for _, child in ipairs(node.children or {}) do
		walk(child, visit)
	end
end

local function find(node, name)
	local found = nil
	walk(node, function(child)
		if found == nil and child.__name == name then
			found = child
		end
	end)
	return found
end

local function hasText(node, needle)
	local found = false
	walk(node, function(child)
		if type(child.props) == "table" and child.props.text == needle then
			found = true
		end
	end)
	return found
end

local function labelWithWidth(node)
	local bad = false
	walk(node, function(child)
		if child.__name == "label" and type(child.props) == "table" and child.props.width ~= nil then
			bad = true
		end
	end)
	return bad
end

-- Snapshot realista: dos pares (uno por relay), Sunshine activo con 4 puertos.
local DATA = {
	at = os.time(),
	phase = "ready",
	local_ip = "100.64.0.1",
	ts = {
		ok = true,
		running = true,
		backend = "Running",
		counts = { total = 2, online = 1, relayed = 1 },
		self = {
			hostname = "b3low",
			ip4 = "100.64.0.1",
			ip6 = "fd7a::1",
			dns = "b3low.tail.ts.net",
			online = true,
			direct = false,
			relay = "ams",
			health = {},
		},
		peers = {
			{ key = "p1", id = "n1", name = "nuc", ip4 = "100.64.0.2", os = "linux", online = true, relayed = true, relay = "ams", cur = "" },
			{ key = "p2", id = "n2", name = "phone", ip4 = "100.64.0.3", os = "android", online = false, relayed = false, cur = "1.2.3.4:41641" },
		},
	},
	prefs = { ["accept-dns"] = true },
	sun = {
		state = "active",
		substate = "running",
		failed = false,
		ports = { count = 4, expected = 4, list = { "47984", "47989", "47990", "48010" } },
		http = "401",
		http_ok = true,
		nrestarts = 0,
		established = 0,
		encoder = { kind = "vaapi", h264 = "vaapi", hevc = "vaapi" },
		conf = { encoder = "vaapi", capture = "wlr", output = "eDP-1" },
		outputs = { "eDP-1" },
		output_ok = true,
		warnings = {},
		session = { at = os.time(), stamp = "hoy 10:00" },
	},
}

local NETCHECK = {
	at = os.time(),
	udp = "true",
	ipv4 = "yes",
	ipv6 = "yes",
	mapping = "false",
	portmap = "yes",
	nearest = "ams",
	derps = { { code = "ams", ms = 12 } },
}

-- `open` siembra del host (vacío en el stub): el spec empuja el snapshot por
-- el watcher después de montar, que es el camino real de datos.
local function mount(mode, context)
	screen.open(context, mode)
	fire(keys.state, DATA)
	fire(keys.netcheck, NETCHECK)
end

-- ── compacto: raíz, textos y scroll de pares ─────────────────────────────

mount("compact", nil)
ok(captured.tree ~= nil, "compacto: renderizó")
eq(captured.tree.__name, "column", "compacto: la raíz es una column")
eq(captured.tree.props.flexGrow, 1, "compacto: la raíz crece")
eq(captured.tree.props.width, 536, "compacto: la raíz pide el ancho útil (536)")
eq(captured.tree.props.height, 720, "compacto: la raíz pide el alto del modo (720)")
eq(captured.tree.props.fill, nil, "compacto: la raíz no lleva fill")
ok(not labelWithWidth(captured.tree), "compacto: ningún label lleva width")
eq(#captured.tree.children, 4, "compacto: header, tabs, cuerpo y footer")

eq(find(captured.tree, "scroll").props.key, "peers-scroll", "compacto: los pares van en un scroll")
ok(type(find(captured.tree, "scroll").props.height) == "number", "compacto: el scroll lleva viewport numérico")
eq(find(captured.tree, "scroll").props.revealKey, nil, "compacto: sin fila revelada al abrir")
ok(not hasText(captured.tree, "panel.ts.page_of"), "compacto: sin paginador")

ok(hasText(captured.tree, "panel.title"), "compacto: título")
ok(hasText(captured.tree, "panel.tab.tailscale"), "compacto: pestaña Tailscale")
ok(hasText(captured.tree, "panel.tab.sunshine"), "compacto: pestaña Sunshine")
ok(hasText(captured.tree, "panel.ts.netcheck"), "compacto: acción de netcheck")
ok(hasText(captured.tree, "panel.ts.peers"), "compacto: cabecera de pares")
ok(hasText(captured.tree, "panel.ts.conn_relay"), "compacto: camino del nodo local")
ok(hasText(captured.tree, "panel.readonly"), "compacto: nota de sólo lectura")

-- Prior/Next mueven la fila enfocada; el scroll la revela.
screen.key("Next", true)
eq(screen.geometry().focus, 1, "teclas: Next enfoca el primer par")
eq(find(captured.tree, "scroll").props.revealKey, "peer-p1", "teclas: Next revela el par")
screen.key("Prior", true)
eq(screen.geometry().focus, 1, "teclas: Prior no baja de la primera fila")

-- ── pestañas ─────────────────────────────────────────────────────────────

screen.key("Right", true)
eq(screen.geometry().tab, "sunshine", "teclas: Right cambia a Sunshine")
ok(hasText(captured.tree, "panel.sun.unit_title"), "sunshine: unit")
ok(hasText(captured.tree, "panel.sun.encoder_title"), "sunshine: encoder")
ok(hasText(captured.tree, "panel.sun.session_title"), "sunshine: sesión")
ok(hasText(captured.tree, "panel.sun.config_title"), "sunshine: config")
ok(hasText(captured.tree, "panel.sun.no_touch"), "sunshine: nota de no-touch")
eq(find(captured.tree, "scroll"), nil, "sunshine: sin scroll de pares")

screen.key("Left", true)
eq(screen.geometry().tab, "tailscale", "teclas: Left vuelve a Tailscale")

-- El contexto de apertura elige la pestaña.
screen.open("sunshine", "compact")
eq(screen.geometry().tab, "sunshine", "open: el contexto sunshine abre esa pestaña")
screen.open(nil, "compact")
eq(screen.geometry().tab, "tailscale", "open: sin contexto abre Tailscale")

-- ── compuerta de cierre ──────────────────────────────────────────────────

screen.close()
eq(screen.geometry().open, false, "close: la pantalla queda cerrada")
local before = renders.n
fire(keys.state, DATA)
eq(renders.n, before, "close: un fire posterior no renderiza")

-- ── flotante y wrappers ──────────────────────────────────────────────────

local float_entry = net_float()
local panel_entry = net_panel()

float_entry.onOpen(nil)
eq(screen.geometry().mode, "float", "wrapper float: modo flotante")
eq(screen.geometry().width, 1180, "wrapper float: ancho 1180")
eq(screen.geometry().entry, "b3l0w/net:float", "wrapper float: entry de float")
ok(captured.tree ~= nil, "wrapper float: renderizó")
eq(captured.tree.props.width, 1156, "flotante: la raíz pide el ancho útil (1156)")
eq(captured.tree.props.height, 880, "flotante: la raíz pide el alto del modo (880)")

panel_entry.onOpen(nil)
eq(screen.geometry().mode, "compact", "wrapper panel: modo compacto")
eq(screen.geometry().width, 560, "wrapper panel: ancho 560")
eq(screen.geometry().entry, "b3l0w/net:panel", "wrapper panel: entry de panel")

print("checks: " .. tostring(checks))
print("fallas: " .. tostring(failures))
