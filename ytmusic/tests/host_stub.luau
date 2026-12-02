-- Stub mínimo del host: lo que los módulos puros tocan.
-- Se concatena antes de los módulos inlineados; `ui` existe por si un módulo
-- lo consulta al cargar, pero los specs puros no dibujan nada.

local function ctor(nombre)
	return function(props, children)
		return { __name = nombre, props = props or {}, children = children or {} }
	end
end

ui = setmetatable({}, { __index = function(_, nombre) return ctor(nombre) end })

panel = {
	close = function() end,
	render = function() end,
}

noctalia = {
	outputs = function()
		return { { name = "stub", width = 1920, height = 1080, focused = true } }
	end,
	tr = function(clave) return tostring(clave) end,
	getConfig = function() return nil end,
	getSetting = function() return nil end,
	getColor = function() return "#808080" end,
	isDarkMode = function() return true end,
	state = {
		get = function() return nil end,
		set = function() end,
		watch = function() end,
	},
}
