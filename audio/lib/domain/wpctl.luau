--!strict
-- `wpctl`: status (sinks, sources, devices) y el detalle de settings/filtros de WirePlumber.

local textlib = require("./text")

local M = {}

-- ── wpctl status ─────────────────────────────────────────────────────

-- Sólo interesa el bloque "Audio": el "Video" repite los encabezados Sinks y
-- Sources y mezclaría la cámara con el parlante.
function M.parse_wpctl(text: any): any
	local out = { sinks = {}, sources = {}, devices = {}, defaultSink = nil, defaultSource = nil }
	local section: string? = nil
	local inAudio = false

	for line in string.gmatch(tostring(text or ""), "[^\r\n]+") do
		local heading = textlib.trim(line)
		if heading == "Audio" then
			inAudio = true
		elseif heading == "Video" and inAudio then
			break
		elseif line:find("Sinks:", 1, true) then
			section = "sink"
		elseif line:find("Sources:", 1, true) then
			section = "source"
		elseif line:find("Devices:", 1, true) then
			section = "device"
		elseif line:find("Streams:", 1, true) or line:find("Filters:", 1, true) then
			section = nil
		elseif section ~= nil then
			local idText, rest = string.match(line, "(%d+)%.%s+(.+)$")
			if idText ~= nil and rest ~= nil then
				local id = tonumber(idText) or -1
				local active = line:find("*", 1, true) ~= nil
				local name = textlib.trim(string.match(rest, "^(.-)%s*%[") or rest)
				-- El sufijo de wpctl es `[vol: 1.15 MUTED]`. Se lee en dos pasos:
				-- un grupo opcional con captura dentro de `%[` no matchea en Lua.
				-- wpctl imprime el volumen como fracción (`[vol: 1.15 MUTED]` es
				-- 115%). Se normaliza a porcentaje acá para que el respaldo sin pactl
				-- no muestre 1% donde hay 115%.
				local rawVolume = tonumber(string.match(rest, "%[vol:%s*([%d%.]+)"))
				local entry = {
					id = id,
					name = name,
					active = active,
					volume = if rawVolume ~= nil then math.floor(rawVolume * 100 + 0.5) else nil,
					muted = string.find(rest, "MUTED", 1, true) ~= nil,
				}
				if section == "sink" then
					table.insert(out.sinks, entry)
					if active and out.defaultSink == nil then
						out.defaultSink = id
					end
				elseif section == "source" then
					table.insert(out.sources, entry)
					if active and out.defaultSource == nil then
						out.defaultSource = id
					end
				elseif section == "device" then
					table.insert(out.devices, entry)
				end
			end
		end
	end

	return out
end

-- ── WirePlumber: settings y filtros ─────────────────────────────────

-- `wpctl settings` lista los settings del daemon con su tipo y su valor:
--   - Id: node.features.audio.no-dsp
--     Name: No DSP
--     Desc: Disable all DSP processing
--     Type: Boolean
--     Default: false
--     Value: false
function M.parse_wp_settings(text: any): { any }
	local out: { any } = {}
	local current: any = nil
	for line in string.gmatch(tostring(text or ""), "[^\r\n]+") do
		local id = string.match(line, "^%s*%-%s+Id:%s+(%S+)")
		if id ~= nil then
			current = { id = id, name = "", desc = "", type = "", value = "", default = "" }
			table.insert(out, current)
		elseif current ~= nil then
			local key, value = string.match(line, "^%s+([%a]+):%s*(.*)$")
			if key ~= nil then
				local texto = textlib.trim(value)
				if key == "Name" then
					current.name = texto
				elseif key == "Desc" then
					current.desc = texto
				elseif key == "Type" then
					current.type = texto
				elseif key == "Value" then
					current.value = texto
				elseif key == "Default" then
					current.default = texto
				end
			end
		end
	end
	return out
end

-- La sección "Filters:" de `wpctl status` lista los nodos de filtro vivos:
--   │      62. filter-chain            [vol: 1.00]
function M.parse_wp_filters(text: any): { any }
	local out: { any } = {}
	local inFilters = false
	for line in string.gmatch(tostring(text or ""), "[^\r\n]+") do
		if string.find(line, "Filters:", 1, true) ~= nil then
			inFilters = true
		elseif inFilters then
			if string.find(line, "Streams:", 1, true) ~= nil then
				break
			end
			local limpia = string.gsub(line, "^[%s│├└─]*", "")
			local id, name = string.match(limpia, "^(%d+)%.%s+(.+)$")
			if id ~= nil then
				local label = textlib.trim(string.match(name, "^(.-)%s*%[") or name)
				table.insert(out, { id = tonumber(id) or -1, name = label })
			end
		end
	end
	return out
end

return M
