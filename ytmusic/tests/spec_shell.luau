--!nocheck
-- Shell: geometría del UI CONTRACT. Renderiza el engine y afirma los números
-- del contrato (root, body, header, tabs, controls) y la ausencia de `wrap`.

local checks = 0
local function eq(actual, esperado, etiqueta)
	checks += 1
	if actual ~= esperado then
		error(etiqueta .. ": esperaba " .. tostring(esperado) .. ", obtuve " .. tostring(actual))
	end
end

local function find(nodo, clave)
	if type(nodo) ~= "table" then
		return nil
	end
	if type(nodo.props) == "table" and nodo.props.key == clave then
		return nodo
	end
	for _, hijo in ipairs(nodo.children or {}) do
		local hit = find(hijo, clave)
		if hit ~= nil then
			return hit
		end
	end
	return nil
end

local function contar_botones(nodo)
	local total = 0
	if type(nodo) ~= "table" then
		return total
	end
	if nodo.__name == "button" then
		total += 1
	end
	for _, hijo in ipairs(nodo.children or {}) do
		total += contar_botones(hijo)
	end
	return total
end

local function tiene_wrap(nodo)
	if type(nodo) ~= "table" then
		return false
	end
	if type(nodo.props) == "table" and nodo.props.wrap == true then
		return true
	end
	for _, hijo in ipairs(nodo.children or {}) do
		if tiene_wrap(hijo) then
			return true
		end
	end
	return false
end

local function tiene_glyph(nodo, glyph)
	if type(nodo) ~= "table" then
		return false
	end
	if type(nodo.props) == "table" and nodo.props.glyph == glyph then
		return true
	end
	for _, hijo in ipairs(nodo.children or {}) do
		if tiene_glyph(hijo, glyph) then
			return true
		end
	end
	return false
end

local filas = {
	{ videoId = "v1", title = "Uno", artist = "Artista", duration = "3:00", rank = 1 },
	{ videoId = "v2", title = "Dos", artist = "Otro", duration = "4:00" },
}
VALUES[keys.state.home] = { kind = "home", title = "Home", items = filas, continuation = "c1" }
VALUES[keys.state.player] = { playing = true, videoId = "v1", title = "Uno", position = 10, duration = 180 }
VALUES[keys.state.queue] = { session = "s1", items = filas, cursor = 0 }
VALUES[keys.state.status] = { busy = false, playing = true }

local function render(modo)
	RENDERS.tree = nil
	engine.open({}, modo)
	if RENDERS.tree == nil then
		error("shell/" .. modo .. ": no renderizó")
	end
	return RENDERS.tree
end

local compact = render("compact")
local root = find(compact, "ytmusic-root")
eq(root ~= nil, true, "root compact existe")
eq(root.props.width, 716, "root compact 716")
eq(find(compact, "body").props.height, 452, "body compact 452")
eq(find(compact, "header").props.height, 56, "header 56")
eq(find(compact, "tabs").props.height, 40, "tabs 40")
eq(find(compact, "controls").props.height, 96, "controls 96")
eq(contar_botones(find(compact, "tabs")), 4, "cuatro tabs")
eq(tiene_glyph(compact, "close"), true, "close visible")
eq(tiene_wrap(compact), false, "sin wrap")

local float = render("float")
eq(find(float, "ytmusic-root").props.width, 1136, "root float 1136")
eq(find(float, "body").props.height, 612, "body float 612")

local full = render("full")
eq(find(full, "ytmusic-root").props.width, nil, "root full sin width")
eq(find(full, "content-scroll").props.height, 896, "scroll full 896")
eq(find(full, "content-scroll").props.width, 1688, "scroll full 1688")

print("   " .. tostring(checks) .. "/" .. tostring(checks) .. " checks OK")
print("  shell OK")
