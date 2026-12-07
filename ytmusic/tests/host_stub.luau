-- Stub mínimo del host: lo que los módulos puros tocan.
-- Se concatena antes de los módulos inlineados; `ui` existe por si un módulo
-- lo consulta al cargar, pero los specs puros no dibujan nada.
--
-- `state.set` graba el valor y `state.get` lo lee: el spec del service afirma
-- sobre la clave que el service acaba de publicar. El resto de las globals
-- que el service necesita (log, runAsync, json) viven acá porque son parte
-- del mismo host.

VALUES = {}
WATCHERS = {}
LOGS = {}
ERRORS = {}
ASYNC = nil
RENDERS = { tree = nil, n = 0 }

local function ctor(nombre)
	return function(props, children)
		return { __name = nombre, props = props or {}, children = children or {} }
	end
end

ui = setmetatable({}, { __index = function(_, nombre) return ctor(nombre) end })

panel = {
	close = function() end,
	render = function(tree)
		RENDERS.tree = tree
		RENDERS.n += 1
	end,
	setNeedsFrameTick = function() end,
}

OPENED = nil

noctalia = {
	outputs = function()
		return { { name = "stub", width = 1920, height = 1080, focused = true } }
	end,
	tr = function(clave) return tostring(clave) end,
	getConfig = function() return nil end,
	getSetting = function() return nil end,
	openSettings = function() end,
	getColor = function() return "#808080" end,
	isDarkMode = function() return true end,
	nowMs = function() return 1000 end,
	openPanel = function(id) OPENED = id end,
	togglePanel = function(id) OPENED = id end,
	pluginDataDir = function() return "/tmp/noctalia-host-stub" end,
	log = function(mensaje) table.insert(LOGS, tostring(mensaje)) end,
	notifyError = function(titulo, mensaje)
		table.insert(ERRORS, tostring(titulo) .. ": " .. tostring(mensaje))
	end,
	setUpdateInterval = function() end,
	runAsync = function(comando) ASYNC = comando end,
	string = {
		trim = function(texto)
			return string.match(tostring(texto), "^%s*(.-)%s*$")
		end,
	},
	json = {
		-- Decodificador mínimo: objetos planos con valores string o número.
		decode = function(texto)
			if type(texto) ~= "string" then
				return nil
			end
			local out = {}
			for clave, valor in string.gmatch(texto, '"([^"]+)"%s*:%s*"([^"]*)"') do
				out[clave] = valor
			end
			for clave, valor in string.gmatch(texto, '"([^"]+)"%s*:%s*(%-?%d+%.?%d*)') do
				out[clave] = tonumber(valor)
			end
			if next(out) == nil then
				return nil
			end
			return out
		end,
	},
	state = {
		get = function(clave)
			if type(clave) ~= "string" then
				error("state.get: clave no-string")
			end
			return VALUES[clave]
		end,
		set = function(clave, valor) VALUES[clave] = valor end,
		watch = function(clave, callback) WATCHERS[clave] = callback end,
	},
}
