--!nocheck
-- Spec del modelo puro de Sunshine (P7): parseo de `sunshine.conf`,
-- `apps.json` y `sunshine --version` con las salidas reales medidas, estado
-- del servicio y validacion de ops.

local M = sunshineModel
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

-- ── 1. sunshine.conf real (medido) ─────────────────────────────────────────

local CONF = "capture = wlr\nencoder = vaapi\noutput_name = eDP-1\nsunshine_name = parrallel-cachyos\n"
local conf = M.parseConf(CONF)
check("parsea capture", conf.capture == "wlr", conf.capture)
check("parsea encoder", conf.encoder == "vaapi", conf.encoder)
check("parsea output_name", conf.output_name == "eDP-1", conf.output_name)
check("parsea sunshine_name", conf.sunshine_name == "parrallel-cachyos", conf.sunshine_name)
check("hasConf true", M.hasConf(conf) == true)
check("confValue presente", M.confValue(conf, "encoder") == "vaapi")
check("confValue ausente => vacio", M.confValue(conf, "nope") == "")
check("confValue sin tabla", M.confValue(nil, "capture") == "")
check("hasConf sin tabla", M.hasConf(nil) == false)
check("hasConf vacia", M.hasConf({}) == false)

-- Comentarios, espacios, comillas y valores con '='.
local conf2 = M.parseConf("# comentario\n; otro\n\n  capture =   wlr  \nname = \"mi salon\"\ncmd = a=b\n")
check("ignora comentarios", conf2.captura == nil)
check("trim de clave y valor", conf2.capture == "wlr", conf2.capture)
check("quita comillas envolventes", conf2.name == "mi salon", conf2.name)
check("conserva '=' interno", conf2.cmd == "a=b", conf2.cmd)
check("parseConf sin texto", next(M.parseConf(nil)) == nil)

-- ── 2. apps.json real (medido) ─────────────────────────────────────────────

local APPS = {
	env = { PATH = "$(PATH):$(HOME)/.local/bin" },
	apps = {
		{ name = "Desktop", ["image-path"] = "desktop.png" },
		{
			name = "Steam Big Picture",
			detached = { "setsid steam steam://open/bigpicture" },
			["prep-cmd"] = { { ["do"] = "", undo = "setsid steam steam://close/bigpicture" } },
			["image-path"] = "steam.png",
		},
	},
}
local apps = M.parseApps(APPS)
check("dos apps", apps.appCount == 2, apps.appCount)
check("app Desktop", apps.apps[1].name == "Desktop", apps.apps[1] and apps.apps[1].name)
check("Desktop sin comando", apps.apps[1].command == "", apps.apps[1].command)
check("Steam Big Picture", apps.apps[2].name == "Steam Big Picture", apps.apps[2].name)
check("Steam comando detached", apps.apps[2].command == "setsid steam steam://open/bigpicture", apps.apps[2].command)
check("env count 1", apps.envCount == 1, apps.envCount)
check("env PATH", apps.env[1].name == "PATH" and apps.env[1].value == "$(PATH):$(HOME)/.local/bin")

check("parseApps nil => vacio", M.parseApps(nil).appCount == 0)
check("parseApp cmd string", M.appCommand({ name = "x", cmd = "firefox" }) == "firefox")
check("parseApp prep do", M.appCommand({ ["prep-cmd"] = { { ["do"] = "prep" } } }) == "prep")
check("parseApp sin nada", M.appCommand({ name = "Desktop" }) == "")
check("parseApp detached vacio", M.appCommand({ detached = {} }) == "")
check("parseApp no tabla", M.appCommand(nil) == "")

-- ── 3. sunshine --version real (mezcla logs) ───────────────────────────────

local VERSION_OUT = table.concat({
	"[2026-12-14 14:56:49.607019] [0x00007f403f59a000] [info]    config: 'sunshine_name' = parrallel-cachyos",
	"[2026-12-14 14:56:49.608]: Info: Sunshine version: 2026.1127.15710 commit: 019b1ba661d829e334706557a3e2bdc3d2374591",
	"[2026-12-14 14:56:49.645]: Info: Package Publisher: LizardByte",
}, "\n")
check("parsea Sunshine version", M.parseVersion(VERSION_OUT) == "2026.1127.15710", M.parseVersion(VERSION_OUT))
check("version sin linea => vacio", M.parseVersion("solo ruido\n") == "")
check("version sin texto", M.parseVersion(nil) == "")

-- ── 4. systemctl --user is-active sunshine ─────────────────────────────────

check("active => active", M.serviceState("active\n") == "active")
check("inactive => inactive", M.serviceState("inactive\n") == "inactive")
check("failed => inactive", M.serviceState("failed\n") == "inactive")
check("activating => active", M.serviceState("activating\n") == "active")
check("deactivating => inactive", M.serviceState("deactivating\n") == "inactive")
check("vacio => unknown", M.serviceState("") == "unknown")
check("otro => unknown", M.serviceState("maintenance") == "unknown")
check("no string => unknown", M.serviceState(nil) == "unknown")
check("serviceActive active", M.serviceActive("active\n") == true)
check("serviceActive inactive", M.serviceActive("inactive\n") == false)
check("tono active ok", M.serviceTone("active") == "ok")
check("tono inactive warn", M.serviceTone("inactive") == "warn")
check("tono unknown muted", M.serviceTone("unknown") == "muted")

-- ── 5. ops de unidad de usuario ────────────────────────────────────────────

check("validUnitOp start", M.validUnitOp("start") == true)
check("validUnitOp stop", M.validUnitOp("stop") == true)
check("validUnitOp restart invalido", M.validUnitOp("restart") == false)
check("validUnitOp is-active invalido para op", M.validUnitOp("is-active") == false)
check("validUnitOp nil", M.validUnitOp(nil) == false)

-- ── 6. sin credenciales en el modulo ───────────────────────────────────────

-- El modelo no conoce el archivo de credenciales: es solo config + apps.
check("parseApps no inventa campo de credenciales", M.parseApps(APPS).credentials == nil)
check("parseConf no inventa campo de credenciales", M.parseConf(CONF).credentials == nil)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
