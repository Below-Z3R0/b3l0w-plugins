--!strict
-- Ventana de actualizaciones (016): modulo PURO. Normaliza lo que publica el
-- contrato 015 (`b3l0w settings update check|status|doctor|channel` ->
-- `{"ok":true,...}`) sin conocer el host.
--
-- Shapes fijos (si 015 todavia no esta mergeado, el falso del arnes los
-- reproduce tal cual):
--   check   -> {"ok":true,"available":[{name,current,version}|"name"]}
--   status  -> {"ok":true,"channel":"stable|edge","version":"...", ...}
--   doctor  -> {"ok":true,"checks":[{name,ok,detail}]}
--   channel -> {"ok":true,"channel":"stable|edge"}

local M = {}

M.CHANNELS = { "stable", "edge" }
M.SECTIONS = { "check", "status", "doctor", "channel" }

local function textOf(value: any): string
	if type(value) == "string" then return value end
	if type(value) == "number" then return tostring(value) end
	return ""
end

function M.validChannel(channel: any): boolean
	return channel == "stable" or channel == "edge"
end

function M.validSection(section: any): boolean
	for _, name in ipairs(M.SECTIONS) do
		if name == section then return true end
	end
	return false
end

-- Un item de `check` puede venir como string ("kitty 0.40") o como tabla
-- {name, current, available|version}. Se normaliza a {name, current, target}.
function M.availableItem(raw: any): any?
	if type(raw) == "string" then
		if raw == "" then return nil end
		-- "btop 1.4": nombre y version destino separados por el ultimo espacio.
		local name, target = string.match(raw, "^(.-)%s+(%S+)$")
		if name ~= nil and name ~= "" then
			return { name = name, current = "", target = target }
		end
		return { name = raw, current = "", target = "" }
	end
	if type(raw) ~= "table" then return nil end
	local name = textOf(raw.name)
	if name == "" then name = textOf(raw.id) end
	if name == "" then name = textOf(raw.program) end
	if name == "" then return nil end
	local target = textOf(raw.available)
	if target == "" then target = textOf(raw.version) end
	if target == "" then target = textOf(raw.latest) end
	return {
		name = name,
		current = textOf(raw.current),
		target = target,
	}
end

function M.check(payload: any): any
	local out: any = { items = {}, count = 0 }
	if type(payload) ~= "table" or payload.ok == false then return out end
	local raw = payload.available
	if type(raw) ~= "table" then raw = payload.updates end
	if type(raw) ~= "table" then return out end
	for _, entry in ipairs(raw) do
		local item = M.availableItem(entry)
		if item ~= nil then table.insert(out.items, item) end
	end
	table.sort(out.items, function(a: any, b: any): boolean
		return string.lower(a.name) < string.lower(b.name)
	end)
	out.count = #out.items
	return out
end

-- Cuantas novedades hay en el ultimo `check` publicado. La home lo usa para
-- el chip/banner sin abrir la ventana.
function M.availableCount(payload: any): number
	if type(payload) ~= "table" then return 0 end
	local check = payload.check
	if type(check) ~= "table" then return 0 end
	return M.check(check).count
end

-- `doctor` devuelve `checks`; un check sin `ok` explicito cuenta como falla.
function M.doctor(payload: any): any
	local out: any = { checks = {}, okCount = 0, failCount = 0, allOk = true }
	if type(payload) ~= "table" then
		out.allOk = false
		return out
	end
	local raw = payload.checks
	if type(raw) ~= "table" then
		out.allOk = false
		return out
	end
	for _, entry in ipairs(raw) do
		if type(entry) == "table" then
			local name = textOf(entry.name)
			if name == "" then name = textOf(entry.id) end
			if name == "" then name = textOf(entry.check) end
			if name ~= "" then
				local passed = entry.ok == true or entry.pass == true
				table.insert(out.checks, { name = name, ok = passed, detail = textOf(entry.detail) })
				if passed then out.okCount += 1 else out.failCount += 1 end
			end
		end
	end
	if #out.checks == 0 or out.failCount > 0 then out.allOk = false end
	return out
end

function M.channelOf(payload: any): string
	if type(payload) ~= "table" then return "" end
	local channel = payload.channel
	if M.validChannel(channel) then return channel end
	if type(payload.channel) == "table" and M.validChannel(payload.channel.name) then
		return payload.channel.name
	end
	return ""
end

-- Filas clave/valor para `status`: se muestran los campos escalares que
-- publique el backend, en orden estable y sin volcar tablas anidadas.
function M.statusRows(payload: any): { any }
	local out: { any } = {}
	if type(payload) ~= "table" then return out end
	local keys: { string } = {}
	for key, value in pairs(payload) do
		if key ~= "ok" and (type(value) == "string" or type(value) == "number" or type(value) == "boolean") then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		table.insert(out, { label = key, value = tostring(payload[key]) })
	end
	return out
end

return M
