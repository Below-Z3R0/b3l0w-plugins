--!strict
-- Modelo puro de la pagina de Tailscale (P7).
--
-- Modulo sin host: no llama al sistema ni publica nada. El service decodifica
-- el JSON de `tailscale status --json` y este modulo lo normaliza para la
-- vista y valida lo que se publica.
--
-- Formato medido (tailscale 1.106.5, wayland-1, 2026-12-14):
--
--   BackendState: "Running" | "Stopped" | "NeedsLogin" | "Starting" | "NoState"
--   Version: "1.106.5"
--   TailscaleIPs: ["100.120.59.1", "fd7a:..."]
--   Self: { HostName, DNSName, OS, Online, TailscaleIPs, Relay }
--   Peer: { "<nodekey>": { HostName, DNSName, OS, Online, LastSeen,
--                          TailscaleIPs, Relay, ExitNode } }
--   CurrentTailnet: { Name, MagicDNSSuffix, MagicDNSEnabled }
--   AuthURL: "" (cuando hay login pendiente trae la URL)
--   Health: []
--
-- `Peer` es un MAPA por nodekey, no una lista: el modelo lo aplana y lo ordena
-- (online primero, despues por nombre) para que la vista sea determinista.
--
-- `tailscale up`/`tailscale down` escriben en la API local: como usuario sin
-- `OperatorUser` (medido: `tailscale debug prefs` no lo trae) tailscaled los
-- rechaza pidiendo root. El service detecta ese error con `rootRequired` y la
-- pagina ofrece "Abrir en terminal"; esta funcion vive aca para probarla sin
-- tocar la red real.

local M = {}

local function str(value: any): string
	if type(value) == "string" then return value end
	return ""
end

local function stripDot(value: string): string
	if value ~= "" and string.sub(value, -1) == "." then return string.sub(value, 1, -2) end
	return value
end

-- Las claves de traduccion de los estados conocidos del backend.
M.STATE_KEYS = {
	Running = "running",
	Stopped = "stopped",
	NeedsLogin = "needsLogin",
	NeedsMachineAuth = "needsMachineAuth",
	Starting = "starting",
	NoState = "noState",
}

function M.stateKey(state: any): string
	if type(state) ~= "string" then return "other" end
	return M.STATE_KEYS[state] or "other"
end

-- Tono del chip de estado: verde solo cuando el backend esta Running.
function M.stateTone(state: any): string
	if state == "Running" then return "ok" end
	if state == "Stopped" or state == "NoState" then return "muted" end
	if state == "Starting" then return "accent" end
	return "warn"
end

-- Una lista de IPs de un nodo (el backend puede traer IPv4 e IPv6).
local function ipList(value: any): { string }
	local out: { string } = {}
	if type(value) ~= "table" then return out end
	for _, ip in ipairs(value) do
		if type(ip) == "string" and ip ~= "" then table.insert(out, ip) end
	end
	return out
end

-- Normaliza el JSON ya decodificado de `tailscale status --json`.
-- Devuelve nil si no es una tabla: el service publica error en ese caso.
function M.parseStatus(data: any): any?
	if type(data) ~= "table" then return nil end
	-- Un JSON valido de `tailscale status --json` siempre trae BackendState.
	-- Una tabla vaciada (decode fallido, `{}`) se rechaza: el service publica
	-- error en vez de un estado inventado.
	if type(data.BackendState) ~= "string" or data.BackendState == "" then return nil end
	local own = if type(data.Self) == "table" then data.Self else {}
	local ips = ipList(if type(data.TailscaleIPs) == "table" then data.TailscaleIPs else own.TailscaleIPs)
	local selfIps = ipList(own.TailscaleIPs)
	if #selfIps == 0 then selfIps = ips end
	local peers: { any } = {}
	local rawPeers = if type(data.Peer) == "table" then data.Peer else {}
	for key, peer in pairs(rawPeers) do
		if type(peer) == "table" then
			local peerIps = ipList(peer.TailscaleIPs)
			table.insert(peers, {
				id = str(peer.ID or key),
				name = str(peer.HostName),
				dnsName = stripDot(str(peer.DNSName)),
				os = str(peer.OS),
				online = peer.Online == true,
				lastSeen = str(peer.LastSeen),
				ips = peerIps,
				ip = peerIps[1] or "",
				relay = str(peer.Relay),
				exitNode = peer.ExitNode == true,
			})
		end
	end
	table.sort(peers, function(a: any, b: any)
		if a.online ~= b.online then return a.online == true end
		local an = string.lower(str(a.name))
		local bn = string.lower(str(b.name))
		if an ~= bn then return an < bn end
		return str(a.id) < str(b.id)
	end)
	local online = 0
	for _, peer in ipairs(peers) do
		if peer.online then online += 1 end
	end
	local health: { string } = {}
	if type(data.Health) == "table" then
		for _, item in ipairs(data.Health) do
			if type(item) == "string" and item ~= "" then table.insert(health, item) end
		end
	end
	local tailnet = if type(data.CurrentTailnet) == "table" then data.CurrentTailnet else {}
	local magic = str(data.MagicDNSSuffix or tailnet.MagicDNSSuffix)
	return {
		backendState = str(data.BackendState),
		version = str(data.Version or data.ClientVersion),
		authUrl = str(data.AuthURL),
		tailnet = str(tailnet.Name),
		magicDns = magic,
		ips = ips,
		self = {
			name = str(own.HostName),
			dnsName = stripDot(str(own.DNSName)),
			os = str(own.OS),
			online = own.Online == true,
			ips = selfIps,
			ip = selfIps[1] or ips[1] or "",
			relay = str(own.Relay),
			exitNode = own.ExitNode == true,
		},
		peers = peers,
		peerCount = #peers,
		onlineCount = online,
		health = health,
	}
end

-- La version de `tailscale version` (primera linea: "1.106.5").
function M.parseVersion(text: any): string
	if type(text) ~= "string" then return "" end
	for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
		local version = string.match(line, "^%s*([%d]+%.[%d]+%.[%d]+[%w%.%-]*)%s*$")
		if version ~= nil then return version end
	end
	return ""
end

-- `LastSeen` viene en ISO-8601 ("2026-11-12T07:02:52Z" o con offset). La
-- vista muestra "YYYY-MM-DD HH:MM"; la fecha cero de Go ("0001-...") es un
-- nodo que nunca se vio: se muestra vacio.
function M.formatLastSeen(value: any): string
	if type(value) ~= "string" or value == "" then return "" end
	local year, month, day, hour, minute = string.match(value, "^(%d%d%d%d)%-(%d%d)%-(%d%d)T(%d%d):(%d%d)")
	if year == nil then return "" end
	if year == "0001" then return "" end
	return year .. "-" .. month .. "-" .. day .. " " .. hour .. ":" .. minute
end

-- El primer nombre DNS sin el punto final, listo para mostrar.
function M.shortName(value: any): string
	return stripDot(str(value))
end

-- El login esta pendiente cuando el backend publica una AuthURL.
function M.authPending(model: any): boolean
	if type(model) ~= "table" then return false end
	return str(model.authUrl) ~= ""
end

-- El backend esta conectado (Running y sin login pendiente).
function M.connected(model: any): boolean
	if type(model) ~= "table" then return false end
	return model.backendState == "Running" and not M.authPending(model)
end

-- Un fallo de `tailscale up/down` pide root cuando el mensaje lo dice. Medido
-- en el fuente de tailscale: la API local exige root u `OperatorUser` para
-- las escrituras; el socket es root:root y este usuario no es operador.
function M.rootRequired(_code: any, stdout: any, stderr: any): boolean
	local text = string.lower(str(stdout) .. "\n" .. str(stderr))
	if text == "" then return false end
	local needles = {
		"requires root",
		"must be run as root",
		"access denied",
		"permission denied",
		"operator",
		"not root",
		"needs root",
	}
	for _, needle in ipairs(needles) do
		if string.find(text, needle, 1, true) ~= nil then return true end
	end
	return false
end

-- Las acciones de escritura que la pagina puede pedir (siempre en allowlist).
M.VERBS = { up = true, down = true }

function M.validVerb(verb: any): boolean
	return type(verb) == "string" and M.VERBS[verb] == true
end

-- Texto corto de las IPs para la fila propia ("100.120.59.1 · fd7a:…").
function M.ipSummary(ips: any, max: number?): string
	if type(ips) ~= "table" then return "" end
	local limit = max or 2
	local parts: { string } = {}
	for index, ip in ipairs(ips) do
		if index > limit then break end
		table.insert(parts, tostring(ip))
	end
	return table.concat(parts, " · ")
end

return M
