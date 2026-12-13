--!strict
-- Service: dueno del estado y de los procesos. El panel solo publica pedidos
-- por `noctalia.state`; el service valida el target contra la allowlist y es
-- el unico que ejecuta algo.
--
-- El backend B0 (`b3l0w settings doctor`) puede no estar instalado: en ese
-- caso se publica `{ available = false }` y la UI sigue funcionando.

local keys = require("./lib/keys.luau")

local T = noctalia.tr
local KEY = keys.snapshot
local REQUEST_KEY = keys.request
local BIN = "b3l0w"
local DOCTOR_TIMEOUT_MS = 15000
local OPEN_TIMEOUT_MS = 20000
local REFRESH_MS = 120000

-- Allowlist de la home. Un target que no esta aca se descarta en silencio con
-- log: nada de lo que manda el panel llega a un comando armado dinamicamente.
-- `argv` va como tabla (API 24): el host ejecuta el binario sin pasar por sh.
local TARGETS = {
	kitty = { kind = "exec", argv = { "kitty" } },
	yazi = { kind = "exec", argv = { "kitty", "-e", "yazi" } },
	nvim = { kind = "exec", argv = { "kitty", "-e", "nvim" } },
	easyeffects = { kind = "exec", argv = { "easyeffects" } },
	shelly = { kind = "exec", argv = { "shelly" } },
	sunshine = { kind = "url", url = "http://localhost:47990" },
	tailscale = { kind = "exec", argv = { "kitty", "-e", "tailscale", "status" } },
	btop = { kind = "exec", argv = { "kitty", "-e", "btop" } },
	noctalia = { kind = "exec", argv = { "noctalia", "msg", "settings-open" } },
	umbriel = { kind = "page", page = "umbriel" },
}

local S = { lastNonce = "", paused = false }

local probe: () -> ()
local openRequest: (any) -> ()

local ACTIONS = {
	open = function(request: any) openRequest(request) end,
	refresh = function(_request: any) probe() end,
}

local function publish(b: any): ()
	noctalia.state.set(KEY, {
		backend = b,
		updatedAt = noctalia.nowMs(),
	})
end

-- `/^https?:\/\/localhost|127\.0\.0\.1/`: una unica URL fija, pero se
-- valida igual antes de pasar por xdg-open.
local function allowedUrl(url: string): boolean
	local scheme, host = string.match(url, "^(https?)://([%w%.%-]+)")
	if scheme == nil or host == nil then return false end
	return host == "localhost" or host == "127.0.0.1"
end

probe = function(): ()
	if S.paused then return end
	if not noctalia.commandExists(BIN) then
		-- Ni siquiera esta el CLI: fallback explicito para la UI.
		publish({ available = false, reason = "not-installed" })
		return
	end
	local started = noctalia.runAsync({ BIN, "settings", "doctor" }, function(result: any)
		local code = result and result.exitCode or -1
		if code ~= 0 then
			-- El CLI existe pero la extension no esta publicada (B0 en PR).
			publish({ available = false, reason = "extension-missing" })
			return
		end
		local ok, decoded = pcall(noctalia.json.decode, result and result.stdout or "")
		if not ok or type(decoded) ~= "table" then
			publish({ available = false, reason = "bad-response" })
			return
		end
		local noctaliaComponent = type(decoded.noctalia) == "table" and decoded.noctalia or {}
		publish({
			available = decoded.ok ~= false,
			version = tostring(decoded.version or noctaliaComponent.version or ""),
			noctalia = decoded.noctalia,
			umbriel = decoded.umbriel,
			stateDir = decoded.state_dir,
		})
	end, DOCTOR_TIMEOUT_MS)
	if started == false then
		publish({ available = false, reason = "spawn-failed" })
	end
end

openRequest = function(request: any): ()
	local target = TARGETS[request.target]
	if target == nil then
		noctalia.log("settings: target desconocido " .. tostring(request.target))
		return
	end
	if target.kind == "page" then return end
	if target.kind == "url" then
		if not allowedUrl(target.url) then
			noctalia.log("settings: url fuera de allowlist " .. tostring(target.url))
			return
		end
		noctalia.runAsync({ "xdg-open", target.url })
		return
	end
	noctalia.runAsync(target.argv, function(result: any)
		local code = result and result.exitCode or -1
		if code ~= 0 then
			noctalia.log("settings: " .. tostring(request.target) .. " salio con " .. tostring(code))
		end
	end, OPEN_TIMEOUT_MS)
end

local function handle(request: any): ()
	if type(request) ~= "table" then return end
	local nonce = tostring(request.nonce or "")
	if nonce ~= "" and nonce == S.lastNonce then return end
	if nonce ~= "" then S.lastNonce = nonce end
	local action = ACTIONS[tostring(request.action or "")]
	if action == nil then
		noctalia.log("settings: accion desconocida " .. tostring(request.action))
		return
	end
	action(request)
end

function update(): ()
	probe()
end

function onIpc(event: string, payload: string?): ()
	if event ~= "refresh" and event ~= "open" then
		noctalia.log("settings: evento desconocido " .. tostring(event))
		return
	end
	local ok, args = pcall(noctalia.json.decode, payload or "{}")
	if not ok or type(args) ~= "table" then
		noctalia.log("settings: payload invalido en " .. tostring(event))
		return
	end
	args.action = event
	handle(args)
end

function onConfigChanged(): ()
	-- `show_status` no cambia el doctor, pero si un setting futuro lo hace, el
	-- repintado sale del proximo probe sin reiniciar el service.
	probe()
end

function onEnable(): ()
	probe()
end

function onSuspend(): ()
	S.paused = true
end

function onResume(): ()
	S.paused = false
	probe()
end

function onOutputsChanged(): ()
	-- El estado del backend no depende de los monitores; no se re-sondea para
	-- no gastar un proceso por hotplug.
end

function onExit(_signal: number, reason: string?): ()
	S.paused = true
	noctalia.log("settings: exit " .. tostring(reason))
end

noctalia.state.watch(REQUEST_KEY, handle)

noctalia.setUpdateInterval(REFRESH_MS)
publish({ available = false, reason = "checking" })
probe()
