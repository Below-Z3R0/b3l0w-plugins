--!strict
-- Nucleo del panel: router `home` / `umbriel`. No define callbacks globales del
-- host: `float.luau` es el wrapper fino. El panel NO lanza procesos ni escribe
-- TOML: publica un pedido y el service es el unico que habla con el backend.

local layout = require("./layout.luau")
local theme = require("./theme.luau")
local kit = require("./ui.luau")
local tokens = require("./tokens.luau")
local keys = require("./keys.luau")
local home = require("./home.luau")
local prefs = require("./prefs.luau")
local umbSchema = require("./umbriel/schema.luau")
local umbControls = require("./umbriel/controls.luau")
local umbPage = require("./umbriel/page.luau")

local T = noctalia.tr
local KEY = keys.snapshot
local REQUEST_KEY = keys.request
local UMB_KEY = keys.umbriel
local NAV_KEY = keys.nav
local L = tokens.layout

-- `umb` es estado de vista (busqueda, filtro, dominio activo): no viaja al
-- service, que solo recibe escrituras. `error` guarda el mensaje local o el
-- que devolvio el backend en el ultimo `set`.
local S = {
	page = "home",
	req = 0,
	open = false,
	data = nil :: any,
	umbData = nil :: any,
	umb = { query = "", filter = "all", domain = nil :: any, page = 1, error = nil :: any },
}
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
local function publish(action: string, extra: any?): ()
	S.req += 1
	local payload: any = {
		action = action,
		nonce = tostring(noctalia.nowMs()) .. ":" .. tostring(S.req),
	}
	if type(extra) == "table" then
		for name, value in pairs(extra) do payload[name] = value end
	end
	noctalia.state.set(REQUEST_KEY, payload)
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

-- ── Umbriel ─────────────────────────────────────────────────────────────────

local function umbrielIndex(): any?
	local d = S.umbData
	if type(d) == "table" and type(d.order) == "table" and type(d.domains) == "table" then
		return { order = d.order, domains = d.domains, total = d.total, revision = d.revision }
	end
	return nil
end

local function openUmbriel(): ()
	S.page = "umbriel"
	S.umb.error = nil
	-- El service cachea: si ya tiene el snapshot responde al toque.
	publish("schema")
	render()
end

local function umbrielError(): string?
	if type(S.umb.error) == "string" then return S.umb.error end
	local d = S.umbData
	if type(d) == "table" and type(d.error) == "table" then return tostring(d.error.message or "") end
	return nil
end

-- Contexto de la pagina: modulos, estado de vista y callbacks. `page.luau` y
-- `controls.luau` no requieren nada, asi que el arnes los inlina tal cual.
local function umbrielContext(): any
	local index = umbrielIndex()
	local view = nil
	if index ~= nil then view = umbSchema.view(index, S.umb.query, S.umb.filter) end
	local trailing: { any } = {
		ui.button({
			key = "umb:refresh",
			glyph = "refresh",
			controlSize = "sm",
			variant = "ghost",
			tooltip = T("panel.refresh"),
			onClick = function()
				S.umb.error = nil
				publish("schema")
			end,
		}),
	}
	local close = kit.closeAction(T("panel.close"))
	if close ~= nil then table.insert(trailing, close) end
	local ctx: any = {
		tr = T,
		theme = theme,
		tokens = tokens,
		layout = layout,
		kit = kit,
		format = umbSchema.format,
		modes = umbSchema.modes(),
		labelKey = umbSchema.domainLabelKey,
		data = S.umbData,
		index = index,
		view = view,
		state = S.umb,
		errorText = umbrielError(),
		trailing = trailing,
		onBack = function()
			S.page = "home"
			S.umb.error = nil
			render()
		end,
		onSearch = function(query: string, submit: boolean?)
			S.umb.query = query
			if submit then S.umb.domain = nil end
			S.umb.page = 1
			render()
		end,
		onFilter = function(mode: string)
			S.umb.filter = umbSchema.clampMode(mode)
			S.umb.domain = nil
			S.umb.page = 1
			render()
		end,
		onDomain = function(id: string)
			S.umb.domain = id
			S.umb.page = 1
			render()
		end,
		onPage = function(delta: number)
			S.umb.page = math.max(1, (tonumber(S.umb.page) or 1) + delta)
			render()
		end,
		onSet = function(row: any, value: any)
			if row.template then return end
			S.umb.error = nil
			publish("set", { key = row.key, value = value })
		end,
		onReset = function(row: any)
			S.umb.error = nil
			publish("reset", { key = row.key })
		end,
		onRetry = function()
			S.umb.error = nil
			S.umbData = nil
			publish("schema")
			render()
		end,
		onInvalid = function(row: any)
			S.umb.error = T("umbriel.error.invalid", { key = row.key })
			render()
		end,
	}
	-- El control se arma con el mismo contexto: recibe tokens/theme y los
	-- callbacks por `C`, sin requires propios.
	ctx.control = function(row: any) return umbControls.build(ctx, row) end
	return ctx
end

-- ── Home ────────────────────────────────────────────────────────────────────

local function activate(card: any): ()
	-- La pagina de Umbriel es local: no hay proceso que lanzar.
	if card.target == "umbriel" then
		openUmbriel()
		return
	end
	publish("open", { target = card.target })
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
		index += L.columns
	end
	return ui.column({ height = layout.bodyH(), gap = L.gap, align = "stretch" }, rows)
end

local function footerText(): string
	return T("panel.footer", { version = keys.version, backend = keys.backend })
end

render = function(): ()
	-- La VM del entry sigue viva tras onClose: sin esta compuerta, el watcher
	-- seguiria pintando sobre una superficie cerrada.
	if not S.open then return end
	if S.page == "umbriel" then
		local ctx = umbrielContext()
		panel.render(layout.page({}, {
			umbPage.header(ctx),
			umbPage.body(ctx),
			kit.footer(footerText()),
		}))
		return
	end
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
		cardsView(),
		kit.footer(footerText()),
	}))
end

function M.open(_context: any, _mode: string?): ()
	S.open = true
	S.page = "home"
	S.data = noctalia.state.get(KEY)
	S.umbData = noctalia.state.get(UMB_KEY)
	S.umb.query = ""
	S.umb.filter = "all"
	S.umb.domain = nil
	S.umb.page = 1
	S.umb.error = nil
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

noctalia.state.watch(UMB_KEY, function(value: any)
	if type(value) ~= "table" then return end
	S.umbData = value
	if S.open and S.page == "umbriel" then render() end
end)

-- Navegacion pedida por IPC: `open {"target":"umbriel"}` o `nav {...}`. Abre la
-- pagina y aplica búsqueda/filtro/dominio si vinieron en el pedido.
noctalia.state.watch(NAV_KEY, function(value: any)
	if type(value) ~= "table" then return end
	local page = tostring(value.page or "")
	if page ~= "umbriel" and page ~= "home" then return end
	if page == "home" then
		S.page = "home"
		S.umb.error = nil
		if S.open then render() end
		return
	end
	S.page = "umbriel"
	S.umb.error = nil
	if type(value.query) == "string" then S.umb.query = value.query end
	if type(value.filter) == "string" then S.umb.filter = umbSchema.clampMode(value.filter) end
	if type(value.domain) == "string" then S.umb.domain = value.domain end
	S.umb.page = 1
	-- El service cachea: el pedido no cuesta un proceso por apertura.
	publish("schema")
	render()
end)

return M
