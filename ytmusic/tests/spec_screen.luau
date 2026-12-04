--!nocheck
-- Paridad de pantalla: el panel viejo (fixture de 630f56c) y el engine nuevo
-- se renderizan con el mismo estado y el árbol resultante tiene que ser igual.
--
-- El stub de `ui` devuelve nodos planos; las funciones (onClick, etc.) se
-- ignoran en la comparación porque no son parte del árbol visual.

local function same(a, b, ruta)
	if type(a) ~= type(b) then
		return false, ruta .. ": tipo " .. type(a) .. " vs " .. type(b)
	end
	if type(a) ~= "table" then
		if a ~= b then
			return false, ruta .. ": " .. tostring(a) .. " vs " .. tostring(b)
		end
		return true
	end
	local na, nb = #a, #b
	if na ~= nb then
		return false, ruta .. ": " .. na .. " hijos vs " .. nb
	end
	for i = 1, na do
		local ok, error = same(a[i], b[i], ruta .. "[" .. i .. "]")
		if not ok then
			return false, error
		end
	end
	for clave, valor in pairs(a) do
		if type(clave) ~= "number" and type(valor) ~= "function" then
			if b[clave] == nil then
				return false, ruta .. "." .. tostring(clave) .. ": falta en el nuevo"
			end
			local ok, error = same(valor, b[clave], ruta .. "." .. tostring(clave))
			if not ok then
				return false, error
			end
		end
	end
	for clave, valor in pairs(b) do
		if type(clave) ~= "number" and type(valor) ~= "function" and a[clave] == nil then
			return false, ruta .. "." .. tostring(clave) .. ": sobra en el nuevo"
		end
	end
	return true
end

-- Un estado mínimo pero realista: feed con dos filas, player sonando y cola.
local filas = {
	{ videoId = "v1", title = "Uno", artist = "Artista", duration = "3:00", rank = 1, thumb = "" },
	{ videoId = "v2", title = "Dos", artist = "Otro", duration = "4:00", thumb = "" },
}
VALUES[keys.state.home] = { kind = "home", title = "Home", items = filas, continuation = "c1" }
VALUES[keys.state.charts] = { kind = "charts", title = "Charts", items = filas }
VALUES[keys.state.search] = { kind = "search", title = "Buscar", items = filas, query = "uno" }
VALUES[keys.state.queue] = { session = "s1", seed = "v1", items = filas, cursor = 0 }
VALUES[keys.state.player] = {
	playing = true,
	paused = false,
	videoId = "v1",
	title = "Uno",
	artist = "Artista",
	position = 10,
	duration = 180,
}
VALUES[keys.state.status] = { busy = false, phase = "idle", playing = true }

local checks = 0
local function render(caso, app, modo)
	RENDERS.tree = nil
	app.open({}, modo)
	if RENDERS.tree == nil then
		error(caso .. ": no renderizó")
	end
	return RENDERS.tree
end

for _, pantalla in ipairs({ "home", "charts", "search", "queue", "settings", "library", "discover", "offline" }) do
	VALUES[keys.state.screen] = { screen = pantalla }
	for _, modo in ipairs({ "compact", "float", "full" }) do
		local viejo = render("viejo/" .. pantalla .. "/" .. modo, old, modo)
		local nuevo = render("nuevo/" .. pantalla .. "/" .. modo, engine, modo)
		local ok, error = same(viejo, nuevo, pantalla .. "/" .. modo)
		if not ok then
			error("paridad " .. pantalla .. "/" .. modo .. ": " .. tostring(error))
		end
		checks += 1
	end
end

print("   " .. tostring(checks) .. "/" .. tostring(checks) .. " pantallas×modos con paridad")
print("  paridad OK")
