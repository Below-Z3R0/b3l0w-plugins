--!nocheck
-- Spec del service para Tailscale (P7): contrato de acciones, allowlist,
-- argv separado, timeouts, lectura de `status --json`, up/down directos y
-- fallback a terminal cuando pide root.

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

local function cmdsWith(...)
	local args = { ... }
	local out = {}
	for _, cmd in ipairs(commands) do
		local hit = #cmd.argv >= #args
		for index = 1, #args do
			if cmd.argv[index] ~= args[index] then hit = false end
		end
		if hit then table.insert(out, cmd) end
	end
	return out
end

local function request(payload)
	fire(keys.request, payload)
end

local function lastTs()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.tailscale then out = item.value end
	end
	return out
end

local STATUS = {
	Version = "1.106.5",
	BackendState = "Running",
	AuthURL = "",
	TailscaleIPs = { "100.120.59.1", "fd7a:115c:a1e0::9301:3bd7" },
	Self = {
		HostName = "parallel-cachyos",
		DNSName = "parallel-cachyos.tail19b928.ts.net.",
		OS = "linux",
		Online = true,
		TailscaleIPs = { "100.120.59.1", "fd7a:115c:a1e0::9301:3bd7" },
		Relay = "mia",
	},
	Health = {},
	CurrentTailnet = { Name = "below-z3r0.github", MagicDNSSuffix = "tail19b928.ts.net" },
	MagicDNSSuffix = "tail19b928.ts.net",
	Peer = {
		["nodekey:a"] = {
			ID = "nHDph",
			HostName = "A17 de Aleeza",
			DNSName = "a17-de-aleeza.tail19b928.ts.net.",
			OS = "android",
			Online = false,
			LastSeen = "2026-11-12T07:02:52.1Z",
			TailscaleIPs = { "100.79.103.57", "fd7a:115c:a1e0::bc32:673a" },
		},
	},
}

-- ── 1. contrato de acciones y targets ──────────────────────────────────────

for _, name in ipairs({ "tailscale", "tailscale-up", "tailscale-down" }) do
	local found = false
	for _, action in ipairs(keys.actions) do
		if action == name then found = true end
	end
	check("keys.actions declara " .. name, found)
	check("el service implementa " .. name, ACTIONS[name] ~= nil)
end
check("tailscale es una pagina", TARGETS.tailscale ~= nil and TARGETS.tailscale.kind == "page" and TARGETS.tailscale.page == "tailscale")
check("sunshine es una pagina", TARGETS.sunshine ~= nil and TARGETS.sunshine.kind == "page" and TARGETS.sunshine.page == "sunshine")

-- ── 2. lectura: tailscale status --json, 5 s ───────────────────────────────

reset_replies()
reply_run({ exitCode = 0, stdout = "{}" })
reply_decode(STATUS)
local antes = #commands
request({ action = "tailscale", nonce = "t1" })
check("la lectura lanza un comando", #commands == antes + 1, #commands - antes)
local reads = cmdsWith("tailscale", "status", "--json")
check("lee tailscale status --json", #reads == 1, #reads)
check("la lectura usa un timeout de 5 s", reads[1] ~= nil and reads[1].timeout == 5000, reads[1] and reads[1].timeout)
local ts = lastTs()
check("el estado queda listo", ts ~= nil and ts.status == "ready", ts and ts.status)
check("publica el backendState", ts ~= nil and ts.data ~= nil and ts.data.backendState == "Running", ts and ts.data and ts.data.backendState)
check("publica la version", ts ~= nil and ts.data.version == "1.106.5", ts and ts.data and ts.data.version)
check("publica las IPs", ts ~= nil and #ts.data.ips == 2, ts and ts.data and #ts.data.ips)
check("publica el self", ts ~= nil and ts.data.self.name == "parallel-cachyos", ts and ts.data.self and ts.data.self.name)
check("publica los peers", ts ~= nil and #ts.data.peers == 1, ts and ts.data.peers and #ts.data.peers)
check("rootRequired arranca false", ts ~= nil and ts.rootRequired == false)
check("la lectura no pide terminal", #cmdsWith("kitty", "--hold", "-e", "tailscale") == 0)

-- Un JSON invalido (decode vacio) publica error, no un estado inventado.
reset_replies()
reply_run({ exitCode = 1, stdout = "boom" })
reply_decode({})
request({ action = "tailscale", nonce = "t2" })
local err = lastTs()
check("un status invalido publica error", err ~= nil and err.status == "error", err and err.status)
check("el error trae mensaje", err ~= nil and type(err.message) == "string" and err.message ~= "")

-- ── 3. up directo: 15 s, y relee el estado ─────────────────────────────────

reset_replies()
reply_run({ exitCode = 0 })
reply_run({ exitCode = 0, stdout = "{}" })
reply_decode(STATUS)
antes = #commands
request({ action = "tailscale-up", nonce = "t3" })
check("up lanza el comando y relee", #commands == antes + 2, #commands - antes)
local ups = cmdsWith("tailscale", "up")
check("corre tailscale up", #ups == 1, #ups)
check("up usa un timeout de 15 s", ups[1] ~= nil and ups[1].timeout == 15000, ups[1] and ups[1].timeout)
check("up no abre terminal", #cmdsWith("kitty", "--hold", "-e", "tailscale", "up") == 0)
check("up directo queda listo", lastTs() ~= nil and lastTs().status == "ready", lastTs() and lastTs().status)

-- ── 4. up pide root: publica rootRequired y la pagina ofrece terminal ──────

reset_replies()
reply_run({ exitCode = 1, stdout = "", stderr = "access denied: tailscale up requires root or operator" })
request({ action = "tailscale-up", nonce = "t4" })
local root = lastTs()
check("rootRequired se publica", root ~= nil and root.rootRequired == true, root and root.rootRequired)
check("el error de root se publica", root ~= nil and root.error ~= nil)
check("el error de root menciona terminal", root ~= nil and string.find(tostring(root.error), "tailscale.error.root", 1, true) ~= nil)
check("con root no se abrio kitty solo", #cmdsWith("kitty", "--hold", "-e", "tailscale", "up") == 0)

-- ── 5. terminal: kitty --hold -e tailscale up/down con argv separado ──────
--
-- `--hold` deja la ventana abierta cuando el comando termina: sin eso kitty
-- se cierra al instante y no se lee la salida.

reset_replies()
reply_run({ exitCode = 0 })
request({ action = "tailscale-up", terminal = true, nonce = "t5" })
local termUps = cmdsWith("kitty", "--hold", "-e", "tailscale", "up")
check("terminal up abre kitty --hold -e tailscale up", #termUps == 1, #termUps)
check("terminal up usa argv separado", termUps[1] ~= nil and #termUps[1].argv == 5, termUps[1] and #termUps[1].argv)
check("terminal up publica resultado", lastTs() ~= nil and lastTs().result ~= nil)

reset_replies()
reply_run({ exitCode = 0 })
request({ action = "tailscale-down", terminal = true, nonce = "t6" })
check("terminal down abre kitty --hold -e tailscale down", #cmdsWith("kitty", "--hold", "-e", "tailscale", "down") == 1)

-- ── 6. down directo ────────────────────────────────────────────────────────

reset_replies()
reply_run({ exitCode = 0 })
reply_run({ exitCode = 0, stdout = "{}" })
reply_decode(STATUS)
antes = #commands
request({ action = "tailscale-down", nonce = "t7" })
local downs = cmdsWith("tailscale", "down")
check("corre tailscale down", #downs == 1, #downs)
check("down usa un timeout de 15 s", downs[1] ~= nil and downs[1].timeout == 15000, downs[1] and downs[1].timeout)
check("down relee el estado", #commands == antes + 2, #commands - antes)

-- ── 7. ningun comando usa shell, sudo ni binarios fuera de la allowlist ────

for _, cmd in ipairs(commands) do
	local bin = tostring(cmd.argv[1])
	check("binario de Tailscale en allowlist: " .. bin, bin == "tailscale" or bin == "kitty" or bin == "b3l0w")
	check("ningun comando de Tailscale usa shell", bin ~= "sh" and bin ~= "bash")
	for _, arg in ipairs(cmd.argv) do
		local text = tostring(arg)
		check("ningun argumento de Tailscale trae sudo", text ~= "sudo")
		check("ningun argumento de Tailscale trae sh -c", text ~= "-c")
		check("ningun argumento de Tailscale trae separador", string.find(text, ";", 1, true) == nil, text)
	end
end

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
