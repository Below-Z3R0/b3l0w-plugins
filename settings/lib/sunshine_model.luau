--!strict
-- Modelo puro de la pagina de Sunshine (P7 + P8d-1).
--
-- Modulo sin host: no lee archivos ni lanza procesos. El service lee
-- `~/.config/sunshine/sunshine.conf` y `~/.config/sunshine/apps.json`, y este
-- modulo normaliza lo que se muestra, valida los cambios y edita el conf
-- linea a linea (preservando comentarios, orden y claves desconocidas).
-- **Las credenciales de Sunshine NO se leen nunca**: el service solo abre
-- esos dos archivos, y la pagina ni siquiera conoce la ruta del archivo de
-- credenciales.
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

-- Las claves de `sunshine.conf` que muestra la pagina en la fila resumen.
M.CONF_KEYS = {
	{ id = "capture", titleKey = "sunshine.config.capture" },
	{ id = "encoder", titleKey = "sunshine.config.encoder" },
	{ id = "output_name", titleKey = "sunshine.config.outputName" },
	{ id = "sunshine_name", titleKey = "sunshine.config.sunshineName" },
}

M.CONF_KEY_SET = {}
for _, item in ipairs(M.CONF_KEYS) do M.CONF_KEY_SET[item.id] = true end

-- Claves que NUNCA se exponen ni se editan desde el panel (rutas internas,
-- certificados y estado con credenciales).
M.PROHIBITED = {
	credentials_file = true,
	pkey = true,
	cert = true,
	file_state = true,
	log_path = true,
}

-- Esquema editable de `sunshine.conf` (P8d-1). Fuente de valores: doc oficial
-- de configuracion de LizardByte (medida en la investigacion P8d, §2 y §6.1).
M.CONF_SCHEMA = {
	{ key = "capture", kind = "select", titleKey = "sunshine.config.capture", choices = { "wlr", "kwin", "kms", "x11", "nvfbc" }, hintKey = "sunshine.config.hintCapture" },
	{ key = "encoder", kind = "select", titleKey = "sunshine.config.encoder", choices = { "vaapi", "nvenc", "quicksync", "amdvce", "vulkan", "software" } },
	{ key = "output_name", kind = "text", titleKey = "sunshine.config.outputName", pattern = "^[A-Za-z0-9._-]+$", hintKey = "sunshine.config.hintOutputName" },
	{ key = "sunshine_name", kind = "text", titleKey = "sunshine.config.sunshineName", minLen = 1, maxLen = 63 },
	{ key = "port", kind = "int", titleKey = "sunshine.config.port", min = 1029, max = 65514, hintKey = "sunshine.config.hintPort" },
	{ key = "origin_web_ui_allowed", kind = "select", titleKey = "sunshine.config.originWebUi", choices = { "pc", "lan", "wan" }, default = "lan", hintKey = "sunshine.config.hintOrigin" },
	{ key = "address_family", kind = "select", titleKey = "sunshine.config.addressFamily", choices = { "ipv4", "both" }, default = "ipv4" },
	{ key = "min_log_level", kind = "select", titleKey = "sunshine.config.minLogLevel", choices = { "verbose", "debug", "info", "warning", "error", "fatal", "none" }, default = "info" },
	{ key = "locale", kind = "text", titleKey = "sunshine.config.locale", pattern = "^[A-Za-z][A-Za-z0-9_%-]*$", optional = true },
	{ key = "stream_audio", kind = "toggle", titleKey = "sunshine.config.streamAudio", choices = { "enabled", "disabled" } },
	{ key = "controller", kind = "toggle", titleKey = "sunshine.config.controller", choices = { "enabled", "disabled" } },
	{ key = "keyboard", kind = "toggle", titleKey = "sunshine.config.keyboard", choices = { "enabled", "disabled" } },
	{ key = "mouse", kind = "toggle", titleKey = "sunshine.config.mouse", choices = { "enabled", "disabled" } },
	{ key = "upnp", kind = "toggle", titleKey = "sunshine.config.upnp", choices = { "enabled", "disabled" }, hintKey = "sunshine.config.hintUpnp" },
	{ key = "system_tray", kind = "toggle", titleKey = "sunshine.config.systemTray", choices = { "enabled", "disabled" } },
}

M.CONF_SCHEMA_MAP = {}
for _, item in ipairs(M.CONF_SCHEMA) do M.CONF_SCHEMA_MAP[item.key] = item end

function M.confSchema(key: any): any?
	if type(key) ~= "string" then return nil end
	return M.CONF_SCHEMA_MAP[key]
end

function M.isProhibited(key: any): boolean
	return type(key) == "string" and M.PROHIBITED[key] == true
end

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

-- La config tiene algo para mostrar (al menos una de las claves).
function M.hasConf(conf: any): boolean
	if type(conf) ~= "table" then return false end
	for _, item in ipairs(M.CONF_KEYS) do
		if str(conf[item.id]) ~= "" then return true end
	end
	for _, item in ipairs(M.CONF_SCHEMA) do
		if str(conf[item.key]) ~= "" then return true end
	end
	return false
end

-- Valida `key`/`value` contra CONF_SCHEMA. Devuelve `(ok, errKey, normalized)`.
-- Rechaza claves prohibidas, fuera del schema y valores fuera de rango/enum.
function M.validateConf(key: any, value: any): (boolean, string?, string?)
	if type(key) ~= "string" or key == "" then return false, "key" end
	if M.PROHIBITED[key] then return false, "prohibited" end
	local schema = M.CONF_SCHEMA_MAP[key]
	if schema == nil then return false, "key" end
	if type(value) == "number" then value = tostring(value) end
	if type(value) ~= "string" then return false, "value" end
	if string.find(value, "\n", 1, true) ~= nil or string.find(value, "\r", 1, true) ~= nil then return false, "value" end
	local clean = trim(value)
	if clean ~= value then return false, "value" end
	if schema.optional == true and clean == "" then return true, nil, "" end
	if schema.kind == "select" or schema.kind == "toggle" then
		for _, choice in ipairs(schema.choices or {}) do
			if clean == choice then return true, nil, clean end
		end
		return false, "choice"
	end
	if schema.kind == "int" then
		local number = tonumber(clean)
		if number == nil then return false, "int" end
		if number ~= math.floor(number) then return false, "int" end
		if schema.min ~= nil and number < schema.min then return false, "range" end
		if schema.max ~= nil and number > schema.max then return false, "range" end
		return true, nil, tostring(math.floor(number))
	end
	-- text
	if clean == "" and schema.optional ~= true then return false, "empty" end
	if schema.minLen ~= nil and #clean < schema.minLen then return false, "length" end
	if schema.maxLen ~= nil and #clean > schema.maxLen then return false, "length" end
	if schema.pattern ~= nil and string.match(clean, schema.pattern) == nil then return false, "pattern" end
	return true, nil, clean
end

-- Formato de un valor para el conf: sin espacios/riesgos va desnudo; si
-- tiene espacios o caracteres que confundirian el parser, va entre comillas.
function M.formatConfValue(value: any): string
	local text = str(value)
	if text ~= "" and string.match(text, "^[%w%._%-:/@+,%%]+$") ~= nil then return text end
	return '"' .. (string.gsub(text, '"', '\\"')) .. '"'
end

-- Edicion linea a linea de `sunshine.conf` (puro):
--   * reemplaza la linea `key = ...` si existe (preserva indentacion y el
--     resto de la linea como comentario final);
--   * agrega `key = value` al final si no existe (con salto de linea previo);
--   * preserva comentarios, lineas vacias, orden y claves desconocidas;
--   * nunca toca lineas de claves prohibidas ni claves fuera del schema.
-- Devuelve el texto nuevo (si la clave no es editable, el original intacto).
function M.editConf(text: any, key: any, value: any): string
	local source = if type(text) == "string" then text else ""
	if type(key) ~= "string" or key == "" then return source end
	if M.PROHIBITED[key] or M.CONF_SCHEMA_MAP[key] == nil then return source end
	local ok, _err, normalized = M.validateConf(key, value)
	if not ok then return source end
	local rendered = key .. " = " .. M.formatConfValue(normalized)
	if source == "" then return rendered .. "\n" end
	local out: { string } = {}
	local replaced = false
	local hadTrailingNewline = string.sub(source, -1) == "\n"
	for line in string.gmatch(source .. "\n", "([^\n]*)\n") do
		local clean = trim(line)
		local indent = string.match(line, "^(%s*)") or ""
		local matchedKey = nil
		if clean ~= "" and string.sub(clean, 1, 1) ~= "#" and string.sub(clean, 1, 1) ~= ";" then
			local rawKey, rest = string.match(clean, "^([^=]+)=(.*)$")
			if rawKey ~= nil and trim(rawKey) == key then
				matchedKey = key
				-- Conserva un comentario al final de la linea si lo hay.
				local trailing = string.match(rest or "", "%s+#(.*)$")
				local replacement = indent .. rendered
				if trailing ~= nil then replacement = replacement .. " #" .. trailing end
				table.insert(out, replacement)
				replaced = true
			end
		end
		if matchedKey == nil then table.insert(out, line) end
	end
	-- El gmatch con "\n" final agrega una ultima linea vacia: se descarta
	-- para no duplicar el salto al unir.
	if #out > 0 and out[#out] == "" and hadTrailingNewline then table.remove(out) end
	if not replaced then table.insert(out, rendered) end
	local joined = table.concat(out, "\n")
	if joined ~= "" and (not hadTrailingNewline or not replaced) then joined = joined .. "\n" end
	return joined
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

-- El servicio expone start/stop/restart de la unidad de USUARIO
-- (`systemctl --user`): no piden root y son reversibles. El service valida
-- que el argv sea exactamente `systemctl --user <verbo> sunshine`.
M.UNIT_OPS = { start = true, stop = true, restart = true }

function M.validUnitOp(op: any): boolean
	return type(op) == "string" and M.UNIT_OPS[op] == true
end

-- Comando `systemctl --user <op> sunshine` (solo para mostrar/copiar).
function M.systemctlCommand(op: any): string
	if not M.validUnitOp(op) then return "" end
	return "systemctl --user " .. tostring(op) .. " sunshine"
end

return M
