--!strict
-- Nucleo del panel: home de 10 tarjetas + placeholder de Umbriel.
-- No define callbacks globales del host: `float.luau` es el wrapper fino.
-- El panel NO lanza procesos: publica un pedido y el service valida el target.

local layout = require("./layout.luau")
local theme = require("./theme.luau")
local kit = require("./ui.luau")
local tokens = require("./tokens.luau")
local keys = require("./keys.luau")
local home = require("./home.luau")
local prefs = require("./prefs.luau")

local T = noctalia.tr
local KEY = keys.snapshot
local REQUEST_KEY = keys.request
local L = tokens.layout

local S = { page = "home", req = 0, open = false, data = nil :: any }
local M = {}

-- `render` se llama desde las vistas (volver de Umbriel) y todavia no existe
-- cuando se declaran: la local va ANTES de la primera vista y se asigna despues.
local render: () -> () = function() end

local function data(): { [string]: any }?
	local value = S.data
	return type(value) == "table" and value or nil
end

local function backend(): { [string]: any }
	local d = data()
	if d == nil or type(d.backend) ~= "table" then return {} end
	return d.backend
end

-- Un pedido por click: nonce unico para que el service no lo ejecute dos veces.
local function publish(action: string, target: string?): ()
	S.req = S.req + 1
	noctalia.state.set(REQUEST_KEY, {
		action = action,
		target = target,
		nonce = tostring(noctalia.nowMs()) .. ":" .. tostring(S.req),
	})
end

local function statusChip(): any?
	if not prefs.showStatus() then return nil end
	local b = backend()
	if b.available == true then
		local text = T("home.status.ready")
		local version = b.version
		if type(version) == "string" and version ~= "" then
			text = T("home.status.version", { version = version })
		end
		return kit.statusChip(text, "ok")
	end
	if b.available == false then
		local reason = b.reason
		if reason == "checking" then return kit.statusChip(T("home.status.checking"), "muted") end
		return kit.statusChip(T("home.status.missing"), "warn")
	end
	return kit.statusChip(T("home.status.checking"), "muted")
end

local function activate(card: any): ()
	-- La pagina de Umbriel es local: no hay proceso que lanzar.
	if card.target == "umbriel" then
		S.page = "umbriel"
		render()
		return
	end
	publish("open", card.target)
end

-- 2 columnas x 5 filas. Los anchos salen de `layout`, no de la vista.
local function cardsView(): any
	local cards = home.build({ tr = T })
	local cardW = layout.cardW()
	local cardH = layout.cardH()
	local rows: { any } = {}
	local index = 1
	while index <= #cards do
		local cells: { any } = {}
		for offset = 0, L.columns - 1 do
			local card = cards[index + offset]
			if card ~= nil then
				table.insert(cells, kit.homeCard(card, cardW, cardH, function() activate(card) end))
			end
		end
		table.insert(rows, ui.row({ gap = L.gap, align = "start" }, cells))
		index = index + L.columns
	end
	return ui.column({ height = layout.bodyH(), gap = L.gap, align = "stretch" }, rows)
end

-- Placeholder de Umbriel: B1 solo navega; las paginas del schema son B2.
local function umbrielView(): any
	local inner = layout.innerW() - tokens.space.xl * 2
	local children: { any } = {
		ui.row({ gap = tokens.space.sm, align = "center" }, {
			ui.button({
				glyph = "arrow-left",
				controlSize = "sm",
				variant = "ghost",
				tooltip = T("umbriel.back"),
				onClick = function()
					S.page = "home"
					render()
				end,
			}),
			ui.label({ text = T("umbriel.title"), fontSize = tokens.font.hero, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
			kit.statusChip(T("umbriel.badge"), "muted"),
		}),
		ui.label({ text = T("umbriel.desc"), fontSize = tokens.font.body, color = theme.muted(), maxWidth = inner, maxLines = 3 }),
		ui.separator({ spacing = tokens.space.sm }),
		ui.label({ text = T("umbriel.planned.title"), fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	for _, key in ipairs({ "appearance", "windows", "input", "rules", "keybinds", "outputs", "presets" }) do
		table.insert(children, ui.label({
			text = "· " .. T("umbriel.plan." .. key),
			fontSize = tokens.font.body,
			color = theme.muted(),
			maxWidth = inner,
			maxLines = 1,
		}))
	end
	return ui.column({
		height = layout.bodyH(),
		gap = tokens.space.md,
		padding = tokens.space.xl,
		align = "stretch",
		fill = theme.alpha("surface_container", 0.35),
		radius = tokens.radius.lg,
	}, children)
end

local function body(): any
	if S.page == "umbriel" then return umbrielView() end
	return cardsView()
end

local function footerText(): string
	return T("panel.footer", { version = keys.version, backend = keys.backend })
end

render = function(): ()
	-- La VM del entry sigue viva tras onClose: sin esta compuerta, el watcher
	-- seguiria pintando sobre una superficie cerrada.
	if not S.open then return end
	local actions: { any } = {
		ui.button({ glyph = "refresh", controlSize = "sm", variant = "ghost", tooltip = T("panel.refresh"), onClick = function() publish("refresh", nil) end }),
		ui.button({ glyph = "settings", controlSize = "sm", variant = "ghost", tooltip = T("panel.settings"), onClick = function() noctalia.openSettings() end }),
	}
	local close = kit.closeAction(T("panel.close"))
	if close ~= nil then table.insert(actions, close) end
	local chip = statusChip()
	if chip ~= nil then table.insert(actions, 1, chip) end
	panel.render(layout.page({}, {
		kit.header(T("panel.title"), T("panel.subtitle"), actions),
		body(),
		kit.footer(footerText()),
	}))
end

function M.open(_context: any, _mode: string?): ()
	S.open = true
	S.page = "home"
	S.data = noctalia.state.get(KEY)
	render()
end

function M.close(): ()
	S.open = false
	S.data = nil
	S.page = "home"
end

-- `show_status` cambio: repintar sin esperar el proximo publish.
function M.configChanged(): ()
	if S.open then render() end
end

-- El service publica aunque el panel este cerrado; renderizar solo si abierto.
noctalia.state.watch(KEY, function(value: any)
	if type(value) ~= "table" then return end
	S.data = value
	if S.open then render() end
end)

return M
