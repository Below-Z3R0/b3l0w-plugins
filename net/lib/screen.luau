--!nonstrict
-- Pantalla compartida de b3l0w/net: modo, pestañas, cromo, cuerpo por vista,
-- teclas, reloj de animación y watchers.
--
-- No define callbacks globales: `panel.luau` y `float.luau` son wrappers que
-- pasan el modo al montar. El service es la única fuente de datos: acá sólo se
-- leen snapshots y se publican requests por `lib/state`.

local keys = require("./keys.luau")
local tokens = require("./tokens.luau")
local theme = require("./theme.luau")
local kit = require("./ui.luau")
local layout = require("./layout.luau")
local prefs = require("./prefs.luau")
local G = require("./panel_size.luau")
local fmt = require("./fmt.luau")
local tail = require("./tail.luau")
local anim = require("./anim.luau")
local state = require("./state.luau")
local tailscale = require("./views/tailscale.luau")
local sunshine = require("./views/sunshine.luau")

local T = noctalia.tr
local M = {}
local WEB_PORT = 47990

local TABS = {
	{ value = "tailscale", key = "panel.tab.tailscale" },
	{ value = "sunshine", key = "panel.tab.sunshine" },
}

-- Estado de la pantalla: un solo módulo de lib, sin globals del host.
local S = {
	open = false,
	mode = "compact",
	width = G.COMPACT_W,
	entry = keys.panel,
	tab = "tailscale",
	confirm = nil,
	flash = nil,
	flashAt = 0,
	exitPicker = false,
	focus = 0, -- fila de par revelada por Prior/Next dentro del scroll
	anim = { t = 1, ms = 220 },
}

local render = function() end

local function tbl(value)
	return if type(value) == "table" then value else {}
end

local function snap()
	return state.get(keys.state)
end

local function tsTable()
	return tbl(snap().ts)
end

local function sunTable()
	return tbl(snap().sun)
end

local function ageOf(stamp)
	return fmt.age_text(stamp, T, noctalia.trp)
end

local function send(payload)
	state.send(keys.request, tostring(tbl(payload).action or ""), payload)
end

local function copied(text)
	local value = tostring(text or "")
	if value == "" then
		return
	end
	noctalia.copyToClipboard(value, "text/plain")
	S.flash = T("panel.copied")
	S.flashAt = os.time()
	render()
end

-- La URL del panel web de Sunshine, con la IP local del snapshot.
local function webUrl()
	local ip = tostring(snap().local_ip or "")
	return "https://" .. (if ip ~= "" then ip else "127.0.0.1") .. ":" .. tostring(WEB_PORT)
end

-- Un bloque listo para pegar en un issue: hoy hay que juntar tres comandos a
-- mano en una terminal.
local function diagnostic()
	local ts, sun = tsTable(), sunTable()
	local nc = state.get(keys.netcheck)
	local self_node, counts, conf = tbl(ts.self), tbl(ts.counts), tbl(sun.conf)
	local out = {
		"== b3l0w-net diagnostic ==",
		"== Tailscale ==",
		"backend: " .. tostring(ts.backend or "?") .. " · host: " .. tostring(self_node.hostname or "?"),
		"ip4: " .. tostring(self_node.ip4 or "?") .. " · exit_node: " .. tostring(self_node.exit_node == true),
		"connection: " .. (if self_node.direct == true then "direct" else "relay:" .. tostring(self_node.relay or "?")),
		"peers: " .. tostring(tonumber(counts.total) or 0) .. " (online " .. tostring(tonumber(counts.online) or 0)
			.. ", relayed " .. tostring(tonumber(counts.relayed) or 0) .. ")",
		"== Netcheck ==",
		"udp: " .. tostring(nc.udp or "?") .. " · derp: " .. tostring(nc.nearest or "?")
			.. " · mapping: " .. tostring(nc.mapping or "?") .. " · captive: " .. tostring(nc.captive or "?"),
		"== Sunshine ==",
		"state: " .. tostring(sun.state or "?") .. " · substate: " .. tostring(sun.substate or "?")
			.. " · nrestarts: " .. tostring(tonumber(sun.nrestarts) or 0),
		"ports: " .. tostring(tonumber(tbl(sun.ports).count) or 0) .. " · http: " .. tostring(sun.http or "?"),
		"encoder: " .. tostring(conf.encoder or "?") .. " (detectado: " .. tostring(tbl(sun.encoder).kind or "?") .. ")",
		"established: " .. tostring(tonumber(sun.established) or 0)
			.. " · session: " .. (if tonumber(tbl(sun.session).at) ~= nil then tostring(sun.session.stamp or "?") else "ninguna"),
	}
	for _, peer in ipairs(tbl(ts.peers)) do
		table.insert(out, string.format("  peer %s: online=%s relay=%s addr=%s",
			tostring(peer.name or peer.hostname or "?"), tostring(peer.online == true),
			tostring(peer.relay or ""), tostring(peer.addr or "")))
	end
	return table.concat(out, "\n")
end

-- Un subtítulo por estado; Sunshine en failed gana sobre Tailscale.
local function subtitle()
	local ts, sun = tsTable(), sunTable()
	local text, color = T("panel.loading"), theme.muted()
	if type(ts.counts) == "table" and ts.ok == true then
		text = T("panel.subtitle", {
			online = tostring(tonumber(ts.counts.online) or 0),
			total = tostring(tonumber(ts.counts.total) or 0),
		})
	elseif ts.err ~= nil then
		text, color = tostring(ts.err), theme.danger()
	end
	if sun.failed == true then
		text, color = T("panel.sun_failed_sub"), theme.danger()
	end
	return text, color
end

local function header()
	local text, color = subtitle()
	local actions = {
		kit.iconButton("refresh", T("panel.refresh"), function() send({ action = "refresh" }) end),
		-- "document" no existe en el set de glyphs del host (el log avisa
		-- "missing glyph: document") y el botón salía vacío.
		kit.iconButton("info", T("panel.copy_diagnostic"), function() copied(diagnostic()) end),
		kit.iconButton("settings", T("panel.settings"), function() noctalia.openSettings() end),
	}
	-- El cierre se inserta condicionalmente: en una lista literal un nil
	-- corta el recorrido y se pierden los botones siguientes.
	local close = kit.closeAction(T("panel.close"))
	if close ~= nil then
		table.insert(actions, close)
	end
	return kit.header(T("panel.title"), text, actions, color)
end

local function switchTab(value)
	if S.tab == value then
		return
	end
	S.tab = value
	S.confirm = nil
	S.focus = 0
	S.anim.t = if prefs.animations() then 0 else 1
	render()
end

local function tabsRow()
	local items = {}
	for _, tab in ipairs(TABS) do
		table.insert(items, { value = tab.value, label = T(tab.key) })
	end
	local ts, sun = tsTable(), sunTable()
	local sunColor = if sun.failed == true then theme.danger() elseif sun.state ~= "active" then theme.warn() else theme.ok()
	return ui.row({ gap = 8, paddingH = 6, align = "center" }, {
		kit.tabs(items, S.tab, switchTab),
		ui.spacer({ flexGrow = 1 }),
		kit.chip(T("panel.ts.self_title") .. ": " .. tostring(ts.backend or "—"), theme.muted()),
		kit.chip(noctalia.trp("count.peers", tonumber(tbl(ts.counts).online) or 0), theme.muted()),
		kit.chip(T("panel.tab.sunshine") .. ": " .. tostring(sun.state or "—"), sunColor),
	})
end

local function footer()
	local data = snap()
	local extras = {}
	if S.flash ~= nil then
		table.insert(extras, ui.label({ text = S.flash, fontSize = 10, color = theme.ok() }))
	end
	if state.get(keys.status).busy == true then
		table.insert(extras, ui.label({ text = T("panel.working"), fontSize = 10, color = theme.warn() }))
	end
	table.insert(extras, ui.label({ text = T("panel.readonly"), fontSize = 10, color = theme.dim() }))
	local updated = if tonumber(data.at) ~= nil and tonumber(data.at) > 0 then ageOf(data.at) else T("time.never")
	return kit.footer(T("panel.updated", { age = updated }), extras)
end

-- Una sola tabla por render: las vistas no hacen `require` de hermanos.
local function context()
	return {
		T = T, trp = noctalia.trp, theme = theme, tokens = tokens, kit = kit, layout = layout,
		prefs = prefs, G = G, fmt = fmt, tail = tail, state = state, keys = keys, S = S, send = send,
		anim = anim, copy = copied, url = webUrl, render = function() render() end,
	}
end
local lastTrace = ""

render = function()
	if not S.open then
		return
	end
	local data, ts, sun = snap(), tsTable(), sunTable()
	local nc = state.get(keys.netcheck)
	local counts = tbl(ts.counts)
	local trace = tostring(S.tab) .. "/phase=" .. tostring(data.phase)
		.. "/backend=" .. tostring(ts.backend) .. "/ip=" .. tostring(tbl(ts.self).ip4)
		.. "/peers=" .. tostring(tonumber(counts.total) or 0) .. "/online=" .. tostring(tonumber(counts.online) or 0)
		.. "/relayed=" .. tostring(tonumber(counts.relayed) or 0) .. "/sun=" .. tostring(sun.state)
		.. "/ports=" .. tostring(tonumber(tbl(sun.ports).count) or 0) .. "/http=" .. tostring(sun.http)
		.. "/enc=" .. tostring(tbl(sun.encoder).kind) .. "/nc=" .. tostring(nc.udp)
		.. "/focus=" .. tostring(S.focus) .. "/mode=" .. S.mode .. "/density=" .. prefs.density()
		-- el texto traducido va en la traza: delata una clave de i18n que no
		-- resuelve (se vería el key crudo) sin mirar la pantalla
		.. "/label=" .. noctalia.trp("count.peers", tonumber(counts.online) or 0)
	if trace ~= lastTrace then
		lastTrace = trace
		noctalia.log("[b3l0w-net] " .. trace)
	end
	local C = context()
	local body = if S.tab == "sunshine" then sunshine.build(C).body() else tailscale.build(C).body()
	panel.render(layout.page({
		-- La raíz pide el ancho útil del surface: sin él mide por contenido y
		-- la fila de chips recorta el panel contra el borde de la pantalla.
		width = G.inner(S.mode),
		height = G.height(S.mode),
		flexGrow = 1,
	}, { header(), tabsRow(), body, footer() }))
end
local function tabFrom(value)
	if type(value) ~= "string" then
		return nil
	end
	for _, tab in ipairs(TABS) do
		if tab.value == value then
			return value
		end
	end
	return nil
end

-- La pestaña que pide una orden de pantalla (`b3l0w_net_screen`).
local function pendingTab()
	local screen = state.get(keys.screen)
	return tabFrom(screen.tab) or tabFrom(screen.screen) or tabFrom(screen.name)
end

function M.open(context_, mode)
	S.open = true
	S.mode = if mode == "float" then "float" else "compact"
	S.width = G.width(S.mode)
	S.entry = if S.mode == "float" then keys.float else keys.panel
	S.confirm, S.flash, S.focus = nil, nil, 0
	-- Una orden de una sola vez (IPC) se siembra además del watcher: el entry
	-- se instancia al abrir, así que un cambio previo no existe para nadie.
	state.seed({ keys.state, keys.status, keys.netcheck, keys.ping, keys.screen })
	S.tab = pendingTab() or tabFrom(context_) or "tailscale"
	S.anim.t = if prefs.animations() then 0 else 1
	lastTrace = ""
	panel.setNeedsFrameTick(true)
	render()
end

function M.close()
	S.open = false
	S.tab = "tailscale"
	S.confirm, S.flash, S.focus, S.exitPicker = nil, nil, 0, false
end

function M.key(chord, pressed)
	if pressed ~= true or type(chord) ~= "string" then
		return
	end
	local key = string.lower(chord)
	if key == "left" or key == "right" then
		local index = 1
		for position, tab in ipairs(TABS) do
			if tab.value == S.tab then
				index = position
			end
		end
		switchTab(TABS[((index - 1 + (if key == "right" then 1 else -1)) % #TABS) + 1].value)
	elseif key == "prior" or key == "next" then
		-- Sin paginación: Prior/Next mueven la fila enfocada y el scroll la
		-- revela (`revealKey` en la vista).
		local peers = tbl(tsTable().peers)
		if #peers == 0 then
			return
		end
		S.focus = math.max(1, math.min(#peers, (tonumber(S.focus) or 0) + (if key == "next" then 1 else -1)))
		S.anim.t = if prefs.animations() then 0 else 1
		render()
	end
end

function M.frameTick(delta)
	if S.flash ~= nil and os.time() - S.flashAt >= 3 then
		S.flash = nil
		render()
	end
	if S.anim.t >= 1 or not prefs.animations() then
		return
	end
	local advance = tonumber(delta) or 16
	-- El host entrega ms; algunas versiones dan segundos (0.016).
	if advance > 0 and advance < 1 then
		advance = advance * 1000
	end
	S.anim.t = math.min(1, S.anim.t + advance / (S.anim.ms or 220))
	render()
end

function M.configChanged() render() end

-- Sólo para tests y diagnóstico: qué pantalla está montada.
function M.geometry()
	return { open = S.open, mode = S.mode, width = S.width, entry = S.entry, tab = S.tab, focus = S.focus }
end

state.watch(keys.state, render)
state.watch(keys.status, render)
state.watch(keys.netcheck, render)
state.watch(keys.ping, render)

state.watch(keys.screen, function(value)
	local tab = if type(value) == "table" then tabFrom(value.tab) or tabFrom(value.screen) or tabFrom(value.name) else nil
	if tab ~= nil and tab ~= S.tab then
		S.tab = tab
		S.confirm, S.focus = nil, 0
		S.anim.t = if prefs.animations() then 0 else 1
	end
	render()
end)

return M
