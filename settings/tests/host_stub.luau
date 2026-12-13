-- Stub de host para renderizar el panel Noctalia sin sesion grafica.
-- Se concatena al principio del archivo de test, seguido de los modulos
-- inlineados (sin sus require) y del spec. Ver references/verification.md.
--
-- Lo que el spec ve (todos `local` del mismo chunk):
--   captured.tree   arbol del ultimo panel.render
--   renders.n       cantidad de renders
--   values          estado simulado: values[clave] = valor antes de abrir
--   config          ajustes del plugin para probar los defaults
--   sent            pedidos publicados por el panel ({ key, value })
--   fire(clave, v)  dispara los watchers de esa clave, sin host

local captured = { tree = nil }
local renders = { n = 0 }
local values = {}
local config = {}
local watchers = {}
local sent = {}

-- Cualquier ui.* devuelve el mismo nodo generico: el spec mira props y
-- children, no la implementacion del control.
local function ctor(name)
	return function(props, children)
		return { __name = name, props = props or {}, children = children or {} }
	end
end

ui = setmetatable({}, { __index = function(_, name) return ctor(name) end })

local function noop() end

panel = setmetatable({
	render = function(tree)
		captured.tree = tree
		renders.n += 1
	end,
}, { __index = function() return noop end })

barWidget = setmetatable({}, { __index = function() return noop end })

noctalia = setmetatable({
	tr = function(k) return tostring(k) end,
	trp = function(k) return tostring(k) end,
	getColor = function() return nil end,
	isDarkMode = function() return true end,
	nowMs = function(override) return override or 0 end,
	formatTime = function() return "00:00" end,
	-- Explicito: sin el, el metatable devuelve una funcion y
	-- `if noctalia.getConfig(clave)` queda verdadero para toda clave.
	getConfig = function(key) return config[key] end,
	getSetting = function() return nil end,
	pluginDataDir = function() return "/tmp/noctalia-host-stub" end,
	readFile = function() return nil end,
	writeFile = function() return true end,
	json = { encode = function() return "{}" end, decode = function() return {} end },
	string = { trim = function(s) return s end },
	runAsync = function() return true end,
	loadFont = function() return nil, nil end,
	osd = { show = noop },
	sound = {
		load = function(_, _, onLoaded)
			if type(onLoaded) == "function" then onLoaded(true) end
			return true
		end,
		play = noop,
	},
	outputs = function()
		return { { name = "HEADLESS-1", description = "stub", width = 1920, height = 1080, x = 0, y = 0, scale = 1, pixelWidth = 1920, pixelHeight = 1080, scaleFactor = 1, focused = true } }
	end,
	state = {
		get = function(key) return values[key] end,
		set = function(key, value) table.insert(sent, { key = key, value = value }) end,
		watch = function(key, cb)
			watchers[key] = watchers[key] or {}
			table.insert(watchers[key], cb)
		end,
	},
}, { __index = function() return noop end })

-- El spec dispara los watchers a mano: prueba el camino de datos nuevo y el
-- caso "render con el panel cerrado" sin host.
local function fire(key, value)
	for _, cb in ipairs(watchers[key] or {}) do
		cb(value)
	end
end
