--!nocheck
-- Spec del modelo puro de Tailscale (P7): parseo de `tailscale status --json`
-- con la forma real medida (1.106.5), estados, tonos, ultima vez, deteccion
-- de root y validaciones.

local M = tailscaleModel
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

-- Forma real medida en wayland-1 (2026-12-14): 2 peers android offline,
-- Self Running, dos IPs, tailnet y MagicDNS.
local REAL = {
	Version = "1.106.5",
	BackendState = "Running",
	AuthURL = "",
	TailscaleIPs = { "100.120.59.1", "fd7a:115c:a1e0::9301:3bd7" },
	Self = {
		ID = "nMACAru53111CNTRL",
		HostName = "parallel-cachyos",
		DNSName = "parallel-cachyos.tail19b928.ts.net.",
		OS = "linux",
		Online = true,
		TailscaleIPs = { "100.120.59.1", "fd7a:115c:a1e0::9301:3bd7" },
		Relay = "mia",
		ExitNode = false,
	},
	Health = {},
	CurrentTailnet = { Name = "below-z3r0.github", MagicDNSSuffix = "tail19b928.ts.net", MagicDNSEnabled = true },
	MagicDNSSuffix = "tail19b928.ts.net",
	Peer = {
		["nodekey:3225"] = {
			ID = "nsQeB4wxHj11CNTRL",
			HostName = "Redmi Note 13 Pro 5G",
			DNSName = "redmi-note-13-pro-5g.tail19b928.ts.net.",
			OS = "android",
			Online = false,
			LastSeen = "2026-12-14T12:51:52.1Z",
			TailscaleIPs = { "100.101.43.56", "fd7a:115c:a1e0::ee32:2b39" },
			Relay = "mia",
			ExitNode = false,
		},
		["nodekey:4ccf"] = {
			ID = "nHDphEYaQn11CNTRL",
			HostName = "A17 de Aleeza",
			DNSName = "a17-de-aleeza.tail19b928.ts.net.",
			OS = "android",
			Online = false,
			LastSeen = "2026-11-12T07:02:52.1Z",
			TailscaleIPs = { "100.79.103.57", "fd7a:115c:a1e0::bc32:673a" },
			Relay = "mia",
			ExitNode = false,
		},
	},
}

local parsed = M.parseStatus(REAL)
check("parsea la tabla real", parsed ~= nil)
check("backendState Running", parsed.backendState == "Running", parsed.backendState)
check("version 1.106.5", parsed.version == "1.106.5", parsed.version)
check("sin AuthURL", parsed.authUrl == "")
check("dos IPs propias", #parsed.ips == 2, #parsed.ips)
check("IP propia IPv4", parsed.ips[1] == "100.120.59.1", parsed.ips[1])
check("Self hostname", parsed.self.name == "parallel-cachyos", parsed.self.name)
check("Self OS", parsed.self.os == "linux", parsed.self.os)
check("Self DNS sin punto final", parsed.self.dnsName == "parallel-cachyos.tail19b928.ts.net", parsed.self.dnsName)
check("Self ip", parsed.self.ip == "100.120.59.1", parsed.self.ip)
check("tailnet", parsed.tailnet == "below-z3r0.github", parsed.tailnet)
check("MagicDNS", parsed.magicDns == "tail19b928.ts.net", parsed.magicDns)
check("dos peers", #parsed.peers == 2, #parsed.peers)
check("peers ordenados por nombre (A17 primero)", parsed.peers[1].name == "A17 de Aleeza", parsed.peers[1] and parsed.peers[1].name)
check("peer ip", parsed.peers[1].ip == "100.79.103.57", parsed.peers[1].ip)
check("peer dns sin punto", parsed.peers[1].dnsName == "a17-de-aleeza.tail19b928.ts.net", parsed.peers[1].dnsName)
check("peer OS", parsed.peers[1].os == "android", parsed.peers[1].os)
check("peer offline", parsed.peers[1].online == false)
check("onlineCount 0", parsed.onlineCount == 0, parsed.onlineCount)
check("peerCount 2", parsed.peerCount == 2, parsed.peerCount)
check("connected true en Running", M.connected(parsed) == true)
check("authPending false", M.authPending(parsed) == false)

-- Un peer online se ordena primero aunque el nombre vaya despues.
REAL.Peer["nodekey:3225"].Online = true
local conOnline = M.parseStatus(REAL)
check("el peer online va primero", conOnline.peers[1].name == "Redmi Note 13 Pro 5G", conOnline.peers[1] and conOnline.peers[1].name)
check("onlineCount 1", conOnline.onlineCount == 1, conOnline.onlineCount)

-- Login pendiente: AuthURL no vacia.
local needLogin = M.parseStatus({
	BackendState = "NeedsLogin",
	AuthURL = "https://login.tailscale.com/a/abc123",
	Self = { HostName = "parallel-cachyos", OS = "linux" },
	Peer = {},
})
check("NeedsLogin parsea", needLogin ~= nil and needLogin.backendState == "NeedsLogin")
check("authPending true con AuthURL", M.authPending(needLogin) == true)
check("NeedsLogin no cuenta como conectado", M.connected(needLogin) == false)
check("authPending false si no hay tabla", M.authPending(nil) == false)

-- Una tabla vacia o sin BackendState no es un status valido.
check("tabla vacia => nil", M.parseStatus({}) == nil)
check("sin BackendState => nil", M.parseStatus({ Self = { HostName = "x" } }) == nil)
check("no tabla => nil", M.parseStatus("texto") == nil)

-- Estados y tonos.
check("stateKey Running", M.stateKey("Running") == "running")
check("stateKey Stopped", M.stateKey("Stopped") == "stopped")
check("stateKey NeedsLogin", M.stateKey("NeedsLogin") == "needsLogin")
check("stateKey NeedsMachineAuth", M.stateKey("NeedsMachineAuth") == "needsMachineAuth")
check("stateKey Starting", M.stateKey("Starting") == "starting")
check("stateKey NoState", M.stateKey("NoState") == "noState")
check("stateKey desconocido => other", M.stateKey("Raro") == "other")
check("tono Running ok", M.stateTone("Running") == "ok")
check("tono Stopped muted", M.stateTone("Stopped") == "muted")
check("tono Starting accent", M.stateTone("Starting") == "accent")
check("tono NeedsLogin warn", M.stateTone("NeedsLogin") == "warn")

-- Ultima vez: ISO con Z / offset / fecha cero / vacio.
check("formatLastSeen ISO Z", M.formatLastSeen("2026-11-12T07:02:52.1Z") == "2026-11-12 07:02", M.formatLastSeen("2026-11-12T07:02:52.1Z"))
check("formatLastSeen fecha cero => vacio", M.formatLastSeen("0001-01-01T00:00:00Z") == "")
check("formatLastSeen vacio", M.formatLastSeen("") == "")
check("formatLastSeen basura", M.formatLastSeen("ayer") == "")

-- Version del CLI (fallback) y nombre corto.
check("parseVersion primera linea", M.parseVersion("1.106.5\n  tailscale commit: abc\n") == "1.106.5")
check("parseVersion sin version", M.parseVersion("ruido") == "")
check("shortName quita punto final", M.shortName("x.ts.net.") == "x.ts.net")

-- IPs resumidas.
check("ipSummary con dos IPs", M.ipSummary({ "100.120.59.1", "fd7a::1" }) == "100.120.59.1 · fd7a::1")
check("ipSummary limitado a max", M.ipSummary({ "a", "b", "c" }, 1) == "a")
check("ipSummary vacio", M.ipSummary({}) == "")

-- rootRequired: mensajes reales de tailscaled cuando el usuario no es operador.
check("rootRequired access denied", M.rootRequired(1, "", "access denied: tailscale up requires root or operator") == true)
check("rootRequired must be run as root", M.rootRequired(1, "", "must be run as root") == true)
check("rootRequired permission denied", M.rootRequired(1, "", "permission denied") == true)
check("rootRequired falso para otro error", M.rootRequired(1, "", "network is unreachable") == false)
check("rootRequired vacio", M.rootRequired(1, "", "") == false)

check("validVerb up", M.validVerb("up") == true)
check("validVerb down", M.validVerb("down") == true)
check("validVerb invalido", M.validVerb("login") == false)
check("validVerb no string", M.validVerb(nil) == false)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
