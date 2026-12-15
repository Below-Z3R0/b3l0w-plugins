--!nocheck
-- Spec del service para Sunshine (P7): accion, allowlist de systemctl
-- (--user is-active/start/stop con argv fijo), timeouts, lectura de conf/apps
-- sin credenciales, start/stop y terminal, manager web.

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

local function lastSun()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.sunshine then out = item.value end
	end
	return out
end

-- Home simulado con la config y apps reales medidas.
env.HOME = "/home/tester"
files["/home/tester/.config/sunshine/sunshine.conf"] =
	"capture = wlr\nencoder = vaapi\noutput_name = eDP-1\nsunshine_name = parrallel-cachyos\n"
files["/home/tester/.config/sunshine/apps.json"] = '{"ignored":"porque decode es del stub"}'
-- El archivo que NUNCA se debe leer ni publicar: se siembra para probar que
-- el estado no lo expone.
files["/home/tester/.config/sunshine/credentials"] = "SECRETO-QUE-NO-DEBE-SALIR"
local APPS = {
	env = { PATH = "$(PATH):$(HOME)/.local/bin" },
	apps = {
		{ name = "Desktop", ["image-path"] = "desktop.png" },
		{
			name = "Steam Big Picture",
			detached = { "setsid steam steam://open/bigpicture" },
			["image-path"] = "steam.png",
		},
	},
}
local VERSION_LINE = "[2026-12-14 14:56:49.608]: Info: Sunshine version: 2026.1127.15710 commit: 019b1ba661d829e334706557a3e2bdc3d2374591\n"

-- ── 1. contrato de acciones ────────────────────────────────────────────────

for _, name in ipairs({ "sunshine", "sunshine-open" }) do
	local found = false
	for _, action in ipairs(keys.actions) do
		if action == name then found = true end
	end
	check("keys.actions declara " .. name, found)
	check("el service implementa " .. name, ACTIONS[name] ~= nil)
end

-- ── 2. allowlist de systemctl --user ───────────────────────────────────────

check("systemctl --user is-active sunshine valido", validSystemctlUser({ "systemctl", "--user", "is-active", "sunshine" }) == true)
check("systemctl --user start sunshine valido", validSystemctlUser({ "systemctl", "--user", "start", "sunshine" }) == true)
check("systemctl --user stop tailscaled valido", validSystemctlUser({ "systemctl", "--user", "stop", "tailscaled" }) == true)
check("systemctl sin --user invalido", validSystemctlUser({ "systemctl", "is-active", "sunshine" }) == false)
check("systemctl --user restart sunshine valido", validSystemctlUser({ "systemctl", "--user", "restart", "sunshine" }) == true)
check("systemctl --user restart tailscaled invalido", validSystemctlUser({ "systemctl", "--user", "restart", "tailscaled" }) == false)
check("systemctl verbo enable invalido", validSystemctlUser({ "systemctl", "--user", "enable", "sunshine" }) == false)
check("systemctl unidad ajena invalida", validSystemctlUser({ "systemctl", "--user", "start", "nginx" }) == false)
check("systemctl con argumento extra invalido", validSystemctlUser({ "systemctl", "--user", "start", "sunshine", "--now" }) == false)
check("systemctl argv corto invalido", validSystemctlUser({ "systemctl", "--user", "start" }) == false)
check("systemctl no tabla invalido", validSystemctlUser(nil) == false)

-- ── 3. lectura: sistema activo, version, conf y apps ───────────────────────

reset_replies()
reply_run({ exitCode = 0, stdout = "active\n" })
reply_run({ exitCode = 0, stdout = VERSION_LINE })
reply_decode(APPS)
local antes = #commands
request({ action = "sunshine", nonce = "s1" })
check("la lectura lanza dos comandos", #commands == antes + 2, #commands - antes)
local isActive = cmdsWith("systemctl", "--user", "is-active", "sunshine")
check("lee is-active sunshine", #isActive == 1, #isActive)
check("is-active usa un timeout de 5 s", isActive[1] ~= nil and isActive[1].timeout == 5000, isActive[1] and isActive[1].timeout)
local vers = cmdsWith("sunshine", "--version")
check("lee sunshine --version", #vers == 1, #vers)
check("version usa un timeout de 5 s", vers[1] ~= nil and vers[1].timeout == 5000, vers[1] and vers[1].timeout)
local sun = lastSun()
check("el estado queda listo", sun ~= nil and sun.status == "ready", sun and sun.status)
check("publica servicio activo", sun ~= nil and sun.data.serviceState == "active", sun and sun.data and sun.data.serviceState)
check("publica la version parseada", sun ~= nil and sun.data.version == "2026.1127.15710", sun and sun.data and sun.data.version)
check("publica capture", sun ~= nil and sun.data.conf.capture == "wlr", sun and sun.data.conf and sun.data.conf.capture)
check("publica encoder", sun ~= nil and sun.data.conf.encoder == "vaapi")
check("publica output_name", sun ~= nil and sun.data.conf.output_name == "eDP-1")
check("publica sunshine_name", sun ~= nil and sun.data.conf.sunshine_name == "parrallel-cachyos")
check("publica dos apps", sun ~= nil and sun.data.apps.appCount == 2, sun and sun.data.apps and sun.data.apps.appCount)
check("la app Desktop no tiene comando", sun ~= nil and sun.data.apps.apps[1].command == "", sun and sun.data.apps and sun.data.apps.apps[1] and sun.data.apps.apps[1].command)
check("la app Steam trae su comando", sun ~= nil and sun.data.apps.apps[2].command == "setsid steam steam://open/bigpicture", sun and sun.data.apps and sun.data.apps.apps[2] and sun.data.apps.apps[2].command)
check("el estado no trae credenciales", sun ~= nil and sun.data.credentials == nil)
check("el estado no trae el secreto", sun ~= nil and sun.data.secret == nil and sun.data.credentials == nil)

-- Servicio inactivo: systemctl sale 3 con "inactive" y se parsea igual.
reset_replies()
reply_run({ exitCode = 3, stdout = "inactive\n" })
reply_run({ exitCode = 0, stdout = VERSION_LINE })
reply_decode(APPS)
request({ action = "sunshine", nonce = "s2" })
check("inactive se parsea con exit 3", lastSun() ~= nil and lastSun().data.serviceState == "inactive", lastSun() and lastSun().data and lastSun().data.serviceState)

-- ── 4. iniciar / detener: systemctl --user <op> sunshine, 15 s ─────────────

reset_replies()
reply_run({ exitCode = 0 })
reply_run({ exitCode = 0, stdout = "active\n" })
reply_run({ exitCode = 0, stdout = VERSION_LINE })
reply_decode(APPS)
antes = #commands
request({ action = "sunshine", op = "start", nonce = "s3" })
local starts = cmdsWith("systemctl", "--user", "start", "sunshine")
check("iniciar corre systemctl --user start sunshine", #starts == 1, #starts)
check("iniciar usa un timeout de 15 s", starts[1] ~= nil and starts[1].timeout == 15000, starts[1] and starts[1].timeout)
check("iniciar relee el estado", #commands == antes + 3, #commands - antes)
check("iniciar publica resultado", lastSun() ~= nil and lastSun().result ~= nil)

reset_replies()
reply_run({ exitCode = 0 })
reply_run({ exitCode = 0, stdout = "inactive\n" })
reply_run({ exitCode = 0, stdout = VERSION_LINE })
reply_decode(APPS)
request({ action = "sunshine", op = "stop", nonce = "s4" })
local stops = cmdsWith("systemctl", "--user", "stop", "sunshine")
check("detener corre systemctl --user stop sunshine", #stops == 1, #stops)
check("detener usa un timeout de 15 s", stops[1] ~= nil and stops[1].timeout == 15000, stops[1] and stops[1].timeout)

-- Reiniciar (P8d-1): systemctl --user restart sunshine, 15 s.
reset_replies()
reply_run({ exitCode = 0 })
reply_run({ exitCode = 0, stdout = "active\n" })
reply_run({ exitCode = 0, stdout = VERSION_LINE })
reply_decode(APPS)
request({ action = "sunshine", op = "restart", nonce = "s5r" })
local restarts = cmdsWith("systemctl", "--user", "restart", "sunshine")
check("reiniciar corre systemctl --user restart sunshine", #restarts == 1, #restarts)
check("reiniciar usa un timeout de 15 s", restarts[1] ~= nil and restarts[1].timeout == 15000, restarts[1] and restarts[1].timeout)
check("reiniciar publica resultado", lastSun() ~= nil and lastSun().result ~= nil)

-- Una op fuera de la allowlist no lanza nada.
reset_replies()
antes = #commands
request({ action = "sunshine", op = "reload", nonce = "s5" })
check("op invalida no lanza procesos", #commands == antes, #commands - antes)
check("op invalida publica error", lastSun() ~= nil and lastSun().error ~= nil)

-- ── 5. terminal: kitty --hold -e systemctl --user start sunshine ──────────
--
-- `--hold` deja la ventana abierta cuando el comando termina.

reset_replies()
reply_run({ exitCode = 0 })
antes = #commands
request({ action = "sunshine", terminal = true, op = "start", nonce = "s6" })
local term = cmdsWith("kitty", "--hold", "-e", "systemctl", "--user", "start", "sunshine")
check("terminal abre kitty con systemctl de usuario", #term == 1, #term)
check("terminal usa argv separado", term[1] ~= nil and #term[1].argv == 7, term[1] and #term[1].argv)
check("terminal publica resultado", lastSun() ~= nil and lastSun().result ~= nil)

-- Terminal con op invalida no abre nada.
reset_replies()
antes = #commands
request({ action = "sunshine", terminal = true, op = "reload", nonce = "s7" })
check("terminal con op invalida no abre kitty", #commands == antes, #commands - antes)

-- ── 6. manager web: xdg-open https://localhost:47990 ───────────────────────

reset_replies()
reply_run({ exitCode = 0 })
antes = #commands
request({ action = "sunshine-open", nonce = "s8" })
local opens = cmdsWith("xdg-open", "https://localhost:47990")
check("abre el manager web https con xdg-open", #opens == 1, #opens)
check("xdg-open usa un timeout de 5 s", opens[1] ~= nil and opens[1].timeout == 5000, opens[1] and opens[1].timeout)
check("el manager publica resultado", lastSun() ~= nil and lastSun().result ~= nil)

-- ── 6b. P8d-1: editar sunshine.conf con backup, restart y rollback ─────────

check("keys.actions declara sunshine-conf-set", (function()
	for _, action in ipairs(keys.actions) do if action == "sunshine-conf-set" then return true end end
	return false
end)())
check("el service implementa sunshine-conf-set", ACTIONS["sunshine-conf-set"] ~= nil)

-- Se siembra un conf con comentarios y claves desconocidas.
local CONF_PATH = "/home/tester/.config/sunshine/sunshine.conf"
local CONF_ORIGINAL = "# cabecera\ncapture = wlr\nencoder = vaapi\ncustom_key = keep-me\noutput_name = eDP-1\nsunshine_name = parrallel-cachyos\n"
files[CONF_PATH] = CONF_ORIGINAL

-- Clave prohibida / invalida: no escribe ni lanza.
reset_replies()
antes = #commands
local writesAntes = #writes
request({ action = "sunshine-conf-set", key = "credentials_file", value = "x", nonce = "c1" })
check("conf-set rechaza credentials_file", #commands == antes and #writes == writesAntes, #commands - antes)
check("conf-set rechaza credentials_file con error", lastSun() ~= nil and lastSun().error ~= nil)
reset_replies()
antes = #commands
request({ action = "sunshine-conf-set", key = "capture", value = "magic", nonce = "c2" })
check("conf-set rechaza valor invalido", #commands == antes and #writes == writesAntes)
reset_replies()
antes = #commands
request({ action = "sunshine-conf-set", key = "port", value = "99999", nonce = "c3" })
check("conf-set rechaza puerto fuera de rango", #commands == antes and #writes == writesAntes)

-- Cambio valido: backup + escritura atomica + restart + relectura.
reset_replies()
reply_run({ exitCode = 0 })
reply_run({ exitCode = 0, stdout = "active\n" })
reply_run({ exitCode = 0, stdout = VERSION_LINE })
reply_decode(APPS)
writesAntes = #writes
request({ action = "sunshine-conf-set", key = "encoder", value = "software", nonce = "c4" })
local backupWrites = {}
for _, write in ipairs(writes) do
	if string.find(write.path, "/.local/state/b3l0w/settings/backups/sunshine.conf.", 1, true) ~= nil then
		table.insert(backupWrites, write)
	end
end
check("conf-set guarda backup con timestamp", #backupWrites >= 1, #backupWrites)
check("el backup tiene el contenido original", backupWrites[1] ~= nil and backupWrites[1].text == CONF_ORIGINAL)
check("conf-set escribe tmp y renombra", files[CONF_PATH .. ".tmp"] == nil)
local afterText = files[CONF_PATH]
check("conf-set actualiza encoder", string.find(tostring(afterText), "encoder = software", 1, true) ~= nil, afterText)
check("conf-set preserva comentario", string.find(tostring(afterText), "# cabecera", 1, true) ~= nil)
check("conf-set preserva clave desconocida", string.find(tostring(afterText), "custom_key = keep-me", 1, true) ~= nil)
check("conf-set preserva capture", string.find(tostring(afterText), "capture = wlr", 1, true) ~= nil)
check("conf-set reinicia sunshine", #cmdsWith("systemctl", "--user", "restart", "sunshine") >= 1)
check("conf-set relee estado y conf", #cmdsWith("systemctl", "--user", "is-active", "sunshine") >= 1)
check("conf-set publica resultado", lastSun() ~= nil and lastSun().result ~= nil)
check("conf-set publica lastBackup", lastSun() ~= nil and lastSun().data.lastBackup ~= nil and string.find(tostring(lastSun().data.lastBackup), "sunshine.conf.", 1, true) ~= nil)
check("conf-set refleja el valor nuevo", lastSun() ~= nil and lastSun().data.conf.encoder == "software", lastSun() and lastSun().data.conf.encoder)

-- Rollback: si el restart falla, vuelve el contenido previo y reporta.
local CONF_BEFORE = files[CONF_PATH]
reset_replies()
reply_run({ exitCode = 1, stdout = "", stderr = "failed" })
reply_run({ exitCode = 0 })
reply_run({ exitCode = 0, stdout = "active\n" })
reply_run({ exitCode = 0, stdout = VERSION_LINE })
reply_decode(APPS)
request({ action = "sunshine-conf-set", key = "encoder", value = "nvenc", nonce = "c5" })
check("rollback vuelve al contenido previo", files[CONF_PATH] == CONF_BEFORE, files[CONF_PATH])
check("rollback publica error de restart", lastSun() ~= nil and lastSun().error ~= nil and string.find(tostring(lastSun().error), "sunshine.error.restart", 1, true) ~= nil, lastSun() and lastSun().error)
check("rollback reintenta restart", #cmdsWith("systemctl", "--user", "restart", "sunshine") >= 2)

-- Escritura fallida: no reinicia y no deja basura.
local CONF_SAME = files[CONF_PATH]
failWrites[CONF_PATH .. ".tmp"] = true
reset_replies()
antes = #commands
request({ action = "sunshine-conf-set", key = "capture", value = "x11", nonce = "c6" })
failWrites[CONF_PATH .. ".tmp"] = nil
check("write fallido no reinicia", #commands == antes, #commands - antes)
check("write fallido no cambia el conf", files[CONF_PATH] == CONF_SAME)
check("write fallido publica error", lastSun() ~= nil and lastSun().error ~= nil)

-- ── 7. ningun comando fuera de la allowlist ni con shell/sudo ──────────────

for _, cmd in ipairs(commands) do
	local bin = tostring(cmd.argv[1])
	check("binario de Sunshine en allowlist: " .. bin,
		bin == "sunshine" or bin == "systemctl" or bin == "kitty" or bin == "xdg-open" or bin == "b3l0w")
	check("ningun comando de Sunshine usa shell", bin ~= "sh" and bin ~= "bash")
	if bin == "systemctl" then
		check("systemctl solo en argv fijo validado", validSystemctlUser(cmd.argv) == true)
	end
	for _, arg in ipairs(cmd.argv) do
		local text = tostring(arg)
		check("ningun argumento de Sunshine trae sudo", text ~= "sudo")
		check("ningun argumento de Sunshine trae separador", string.find(text, ";", 1, true) == nil, text)
		check("ningun argumento de Sunshine trae credenciales", string.find(text, "credentials", 1, true) == nil, text)
	end
end

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
