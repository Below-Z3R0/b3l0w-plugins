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

-- Trabajos de relanzamiento: cada salida con su propio id, tomados de los
-- procesos vivos (`{ [output] = { id = ... } }`). Sin procesos se cae a un
-- trabajo por salida real con el id del status. Ordenado por salida para que
-- dos corridas iguales hagan lo mismo (F3a-07).
function M.jobs(procs: any, status: any, list: any): { { id: string, output: string } }
	local out: { { id: string, output: string } } = {}
	if type(procs) == "table" then
		for output, proc in pairs(procs) do
			local id = type(proc) == "table" and proc.id or nil
			if M.is_real(output) and type(id) == "string" and id ~= "" then
				out[#out + 1] = { id = id, output = output }
			end
		end
	end
	if #out == 0 and type(status) == "table" and type(status.id) == "string" and status.id ~= "" then
		for _, name in ipairs(M.targets(list, status.output)) do
			out[#out + 1] = { id = status.id, output = name }
		end
	end
	table.sort(out, function(a, b)
		return a.output < b.output
	end)
	return out
end

-- Poda de procesos: deja sólo las salidas que siguen vivas según `we status`.
-- Un pidfile/estado fantasma no puede reaparecer en `probe_finish` como si
-- estuviera en pantalla (F3a-08).
function M.prune(procs: any, alive: any): { [string]: any }
	local out: { [string]: any } = {}
	if type(procs) ~= "table" or type(alive) ~= "table" then
		return out
	end
	for output, proc in pairs(procs) do
		if alive[output] == true then
			out[output] = proc
		end
	end
	return out
end

return M
