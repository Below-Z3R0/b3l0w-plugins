--!strict
-- Modelo puro de la pagina de Sunshine (P7).
--
-- Modulo sin host: no lee archivos ni lanza procesos. El service lee
-- `~/.config/sunshine/sunshine.conf` y `~/.config/sunshine/apps.json`, y este
-- modulo normaliza lo que se muestra. **Las credenciales de Sunshine NO se
-- leen nunca**: el service solo abre esos dos archivos, y la pagina ni
-- siquiera conoce la ruta del archivo de credenciales.
--
-- Formato medido (wayland-1, 2026-12-14):
--
--   sunshine.conf:
--     capture = wlr
--     encoder = vaapi
--     output_name = eDP-1
--     sunshine_name = parrallel-cachyos
--
--   apps.json:
--     { "env": { "PATH": "..." },
--       "apps": [ { "name": "Desktop", "image-path": "desktop.png" },
--                 { "name": "Steam Big Picture",
--                   "detached": ["setsid steam steam://open/bigpicture"], ... } ] }
--
--   `sunshine --version` mezcla logs y la version viene en una linea:
--     [...]: Info: Sunshine version: 2026.1127.15710 commit: 019b1ba...
--
--   `systemctl --user is-active sunshine` -> "active" | "inactive" | "failed"

local M = {}

local function str(value: any): string
	if type(value) == "string" then return value end
	return ""
end

local function trim(value: string): string
	return (string.gsub(value, "^%s*(.-)%s*$", "%1"))
end

-- Las claves de `sunshine.conf` que muestra la pagina (solo lectura).
M.CONF_KEYS = {
	{ id = "capture", titleKey = "sunshine.config.capture" },
	{ id = "encoder", titleKey = "sunshine.config.encoder" },
	{ id = "output_name", titleKey = "sunshine.config.outputName" },
	{ id = "sunshine_name", titleKey = "sunshine.config.sunshineName" },
}

M.CONF_KEY_SET = {}
for _, item in ipairs(M.CONF_KEYS) do M.CONF_KEY_SET[item.id] = true end

-- `clave = valor` por linea; ignora comentarios (# o ;) y lineas vacias.
-- El valor puede venir entre comillas: se quitan las que envuelven todo.
function M.parseConf(text: any): { [string]: string }
	local out: { [string]: string } = {}
	if type(text) ~= "string" then return out end
	for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
		local clean = trim(line)
		if clean ~= "" and string.sub(clean, 1, 1) ~= "#" and string.sub(clean, 1, 1) ~= ";" then
			local key, value = string.match(clean, "^([^=]+)=(.*)$")
			if key ~= nil then
				key = trim(key)
				value = trim(value)
				local quoted = string.match(value, '^"(.*)"$') or string.match(value, "^'(.*)'$")
				if quoted ~= nil then value = quoted end
				if key ~= "" then out[key] = value end
			end
		end
	end
	return out
end

-- El valor de una clave de la config ("" si no esta).
function M.confValue(conf: any, key: string): string
	if type(conf) ~= "table" then return "" end
	return str(conf[key])
end

-- La config tiene algo para mostrar (al menos una de las cuatro claves).
function M.hasConf(conf: any): boolean
	if type(conf) ~= "table" then return false end
	for _, item in ipairs(M.CONF_KEYS) do
		if str(conf[item.id]) ~= "" then return true end
	end
	return false
end

-- El comando visible de una app de `apps.json`: `cmd` (string), `detached`
-- (lista que Sunshine lanza) o el `do` de `prep-cmd`. Desktop no trae
-- ninguno: se muestra vacio (la pagina dice "sin comando").
function M.appCommand(app: any): string
	if type(app) ~= "table" then return "" end
	local cmd = trim(str(app.cmd))
	if cmd ~= "" then return cmd end
	local detached = app.detached or app["detached"]
	if type(detached) == "table" then
		local parts: { string } = {}
		for _, item in ipairs(detached) do
			if type(item) == "string" and trim(item) ~= "" then table.insert(parts, trim(item)) end
		end
		if #parts > 0 then return table.concat(parts, " ") end
	end
	local prep = app["prep-cmd"]
	if type(prep) == "table" then
		for _, item in ipairs(prep) do
			if type(item) == "table" then
				local doCmd = trim(str(item["do"]))
				if doCmd ~= "" then return doCmd end
			end
		end
	end
	return ""
end

-- Normaliza el JSON ya decodificado de `apps.json`: env como lista de pares
-- ordenada y apps como lista con nombre/comando.
function M.parseApps(data: any): any
	local out = { env = {}, apps = {}, envCount = 0, appCount = 0 }
	if type(data) ~= "table" then return out end
	if type(data.env) == "table" then
		local keys: { string } = {}
		for key, value in pairs(data.env) do
			if type(key) == "string" then table.insert(keys, key) end
		end
		table.sort(keys)
		for _, key in ipairs(keys) do
			local value = data.env[key]
			if type(value) == "string" then
				table.insert(out.env, { name = key, value = value })
			end
		end
		out.envCount = #out.env
	end
	if type(data.apps) == "table" then
		for _, app in ipairs(data.apps) do
			if type(app) == "table" then
				table.insert(out.apps, {
					name = str(app.name),
					command = M.appCommand(app),
					image = str(app["image-path"]),
				})
			end
		end
		out.appCount = #out.apps
	end
	return out
end

-- La version de `sunshine --version`. La salida mezcla logs; la linea real
-- medida es `[...]: Info: Sunshine version: 2026.1127.15710 commit: ...`.
function M.parseVersion(text: any): string
	if type(text) ~= "string" then return "" end
	local version = string.match(text, "Sunshine version:%s*([%w%.%-]+)")
	if version ~= nil then return version end
	return ""
end

-- `systemctl --user is-active sunshine` -> "active" | "inactive" | "unknown".
function M.serviceState(text: any): string
	if type(text) ~= "string" then return "unknown" end
	local raw = string.lower(string.match(text, "%S+") or "")
	if raw == "active" or raw == "activating" or raw == "reloading" then return "active" end
	if raw == "inactive" or raw == "failed" or raw == "deactivating" then return "inactive" end
	return "unknown"
end

function M.serviceActive(text: any): boolean
	return M.serviceState(text) == "active"
end

function M.serviceTone(state: any): string
	if state == "active" then return "ok" end
	if state == "inactive" then return "warn" end
	return "muted"
end

-- El servicio expone start/stop de la unidad de USUARIO (`systemctl --user`):
-- no piden root y son reversibles. El service valida que el argv sea
-- exactamente `systemctl --user <verbo> sunshine` con verbo fijo.
M.UNIT_OPS = { start = true, stop = true }

function M.validUnitOp(op: any): boolean
	return type(op) == "string" and M.UNIT_OPS[op] == true
end

return M
