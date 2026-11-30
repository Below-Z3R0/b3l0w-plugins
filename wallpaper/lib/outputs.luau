--!strict
-- Salidas de video sobre las que actúa el service.
--
-- `"*"` es una acción del panel ("todas"), no un nombre de salida: mandarlo al
-- CLI arma `--output '*'` y el motor no arranca en ningún monitor. Este módulo
-- resuelve la lista real una sola vez, sin tocar el host, para que el service
-- nunca lo propague (F3a-02).

local M = {}

function M.is_real(name: any): boolean
	return type(name) == "string" and name ~= "" and name ~= "*"
end

-- Nombres reales de una lista del host (`{ { name = "eDP-1" }, ... }` o
-- `{ "eDP-1", ... }`), sin vacíos, sin `"*"` y sin repetir.
function M.real(list: any): { string }
	local out: { string } = {}
	if type(list) ~= "table" then
		return out
	end
	local seen: { [string]: boolean } = {}
	for _, entry in ipairs(list) do
		local name = type(entry) == "table" and entry.name or entry
		if M.is_real(name) and not seen[name] then
			seen[name] = true
			out[#out + 1] = name
		end
	end
	return out
end

-- Salidas donde relanzar: la actual si es real; si no (`nil` o `"*"`), todas
-- las que reporta el host.
function M.targets(list: any, current: any): { string }
	if M.is_real(current) then
		return { current :: string }
	end
	return M.real(list)
end

return M
