--!strict
-- Engine de la pantalla de b3l0w/ytmusic: Home, Charts, Search, Queue/Now playing.
--
-- Acá vive el estado que la pantalla comparte con el service (`noctalia.state`)
-- y el ciclo de vida del panel (open/close/key/frameTick). El engine arma el
-- árbol y llama a `panel.render`: es el ÚNICO módulo que lo hace.
--
-- El cromo (`chrome.luau`) y el contenido (`content.luau`) reciben el
-- contexto `C` con lo que necesitan; las vistas (`views/*.luau`) no conocen
-- este módulo (eso sería un ciclo).
--
-- Todo lo que se ve viene del service por `noctalia.state`; el panel NUNCA
-- lanza procesos. Las portadas son rutas locales que bajó el CLI (`--thumbs`),
-- porque ui.image no acepta URLs.

local anim = require("../anim.luau")
local chrome = require("./chrome.luau")
local columns = require("../columns.luau")
local content = require("./content.luau")
local format = require("../format.luau")
local keys = require("../keys.luau")
local layout = require("../layout.luau")
local playerbar = require("../playerbar.luau")
local prefs = require("../prefs.luau")
local sidebar = require("../sidebar.luau")
local theme = require("../theme.luau")
-- Una celda de ancho fijo. El `width` de un label lo descarta el host, así
-- que la columna va dentro de un flex con `width` (el host lo traduce a
-- minWidth = maxWidth): con labels sueltos cada fila arrancaba en una x
-- distinta.
local function celda(texto: any, ancho: number, props: any): any
	return ui.column(columns.colProps(ancho), { ui.label(columns.celdaProps(texto, props)) })
end


local T = noctalia.tr

local HOME_KEY = keys.state.home
local CHARTS_KEY = keys.state.charts
local SEARCH_KEY = keys.state.search
local QUEUE_KEY = keys.state.queue
local PLAYER_KEY = keys.state.player
local STATUS_KEY = keys.state.status
local REQUEST_KEY = keys.state.request
local SCREEN_KEY = keys.state.screen

local FEED_KEY: { [string]: string } = { home = HOME_KEY, charts = CHARTS_KEY, search = SEARCH_KEY }

local function cfg(key: string, fallback: any): any
	local value = noctalia.getConfig(key)
	if value == nil then
		return fallback
	end
	return value
end

-- El modo del panel lo declara el entry al abrir: "full" usa el layout del
-- cliente real (sidebar + playerbar), "float" el compacto con el ancho del
-- panel flotante, "compact" el de siempre.
--
-- No se resuelve por un módulo compartido: `require` cachea el módulo, así
-- que con dos entries el último en cargarse pisa el modo del otro.
-- UNA sola declaración de MODO. Había dos (una antes de `panelMode` y otra
-- después): la segunda creaba un nuevo local que shadowaba al primero, así que
-- `MODO = ...` asignaba a una variable que nadie leía y los tres modos
-- devolvían "compact" con su ancho.
local MODO = "compact"

-- El modo lo declara el ENTRY al abrir (`panel_compact.luau`, `float_panel.luau`
-- o `full.luau`), no el setting: el setting `panel_mode` elige qué entry
-- abre el widget, pero si el usuario abre otro entry desde el launcher, el
-- código calculaba los anchos sobre el panel equivocado.
local function panelMode(): string
	return MODO
end

local function panelModeFull(): boolean
	return MODO == "full"
end

-- El panel flotante es más ancho: la superficie la fija el manifest, así que
-- el contenido tiene que acompañar o quedan 400 px muertos a la derecha.
local PANEL_W_BY_MODE: { [string]: number } = { compact = 720, float = 1120 }
local PANEL_H_BY_MODE: { [string]: number } = { compact = 660, float = 820 }

local function panelWidth(): number
	return PANEL_W_BY_MODE[panelMode()] or 720
end

local function panelHeight(): number
	return PANEL_H_BY_MODE[panelMode()] or 660
end

local THUMB = 42
local ROW_H_BY_DENSITY: { [string]: number } = { compact = 54, cozy = 62, comfortable = 70 }

local function rowHeight(): number
	return ROW_H_BY_DENSITY[prefs.density()] or 62
end

-- Alto exacto de la lista: el panel tiene alto fijo, así que la lista entra
-- justa y la última fila no queda amputada. La rueda no llega a los paneles:
-- la navegación es por botones y por Prior/Next.
-- El cromo (cabecera + playerbar + pie) se calcula POR PARTES: cambia con
-- el modo (el full tiene sidebar) y con la vista. Si la estimación se queda
-- corta, la última fila queda tapada contra el pie.
local function chromeH(): number
	return layout.chrome({
		64, -- cabecera: título + barra de búsqueda
		74, -- playerbar
		40, -- pie de paginación
	})
end

local function listHeight(): number
	return math.max(180, panelHeight() - chromeH())
end

local function pageSize(): number
	return math.max(3, math.floor((listHeight() + 6) / (rowHeight() + 6)))
end

local function exactListHeight(): number
	return pageSize() * (rowHeight() + 6) - 6
end

local function rowW(): number
	return panelWidth() - 12
end

local function titleWidth(): number
	return rowW() - 16 - THUMB - 60
end

-- ── snapshots ────────────────────────────────────────────────────────
-- Se guarda lo que entrega el watcher: `state.get` puede venir un frame atrás.

local SNAP = {
	home = nil :: any,
	charts = nil :: any,
	search = nil :: any,
	queue = nil :: any,
	player = nil :: any,
	status = nil :: any,
}

local S = {
	screen = "home" :: string,
	-- "compact" = el panel de siempre; "full" = el layout del original con
	-- sidebar a la izquierda y playerbar abajo.
	mode = "compact" :: string,
	kind = "home" :: string,
	pages = {} :: { [string]: number },
	query = "" :: string,
	requestCount = 0,
	anim = { t = 1, from = 0, to = 0, ms = 220 },
	seekDraft = nil :: number?,
}

-- Las vistas del sidebar. El `screen` es la clave que usa el service; las
-- vistas de biblioteca y ajustes son locales (el service no tiene todavía
-- esos comandos) y se muestran con su propio estado vacío.
local TABS = {
	{ id = "home", label = T("panel.tab.home") },
	{ id = "charts", label = T("panel.tab.charts") },
	{ id = "search", label = T("panel.tab.search") },
	{ id = "queue", label = T("panel.tab.queue") },
	{ id = "discover", label = T("panel.tab.discover") },
	{ id = "offline", label = T("panel.tab.offline") },
	{ id = "library", label = T("panel.tab.library") },
	{ id = "settings", label = T("panel.tab.settings") },
}

local function nowMs(): number
	return math.floor(os.clock() * 1000)
end

local function send(payload: any): ()
	S.requestCount += 1
	payload.nonce = tostring(nowMs()) .. ":" .. tostring(S.requestCount)
	noctalia.state.set(REQUEST_KEY, payload)
end

local function snapshot(field: string, key: string): { [string]: any }
	local cached = SNAP[field]
	if type(cached) == "table" then
		return cached
	end
	local value = noctalia.state.get(key)
	return type(value) == "table" and value or {}
end

local function feedTable(kind: string): { [string]: any }
	local data = snapshot(kind, FEED_KEY[kind])
	if type(data.items) ~= "table" then
		data.items = {}
	end
	return data
end

local function feedItems(kind: string): { any }
	return feedTable(kind).items
end

local function queueTable(): { [string]: any }
	local data = snapshot("queue", QUEUE_KEY)
	if type(data.items) ~= "table" then
		data.items = {}
	end
	return data
end

local function playerTable(): { [string]: any }
	return snapshot("player", PLAYER_KEY)
end

local function statusTable(): { [string]: any }
	return snapshot("status", STATUS_KEY)
end

-- ── helpers de presentación ──────────────────────────────────────────

local function thumbnail(item: any, size: number): any
	local path = item.thumb
	if type(path) == "string" and path ~= "" then
		return ui.image({ path = path, width = size, height = size, radius = 6, fit = "cover" })
	end
	-- Placeholder sin fill negro: se ve intencional, no como un hueco.
	return ui.box({ width = size, height = size, radius = 6, fill = theme.chip() })
end

local function isPlayingItem(item: any): boolean
	local player = playerTable()
	return tostring(player.videoId or "") ~= "" and tostring(player.videoId) == tostring(item.videoId)
end

local function glyphName(): string
	local value = cfg("glyph", "brand-youtube")
	if type(value) == "string" and value ~= "" then
		return value
	end
	return "brand-youtube"
end

-- ── render (forward declaration: los callbacks lo usan) ──────────────

local render: () -> ()

-- El contexto que el engine le pasa al cromo y a las vistas: todo lo que
-- necesitan para dibujar, sin que tengan que conocer el engine.
local C: any = {}

-- Cambiar de vista desde el sidebar: pide los datos si la vista está vacía y
-- redibuja. Las vistas que el service todavía no implementa (biblioteca,
-- ajustes) se muestran con su estado vacío local.
local function selectView(id: string): ()
	S.screen = id
	S.page = 1
	S.anim.t = if prefs.animations() then 0 else 1
	local known = false
	for _, tab in ipairs(TABS) do
		if tab.id == id then
			known = true
			break
		end
	end
	if known and id ~= "queue" and id ~= "settings" and id ~= "library"
		and id ~= "offline" and #feedItems(id) == 0 then
		send({ action = if id == "discover" then "search" else id, query = S.query })
	end
	render()
end

-- ── render ───────────────────────────────────────────────────────────

local lastTrace = ""

render = function(): ()
	local kind = if S.screen == "queue" then "queue" else S.screen
	local items = if kind == "queue" then queueTable().items else feedItems(kind)
	local player = playerTable()
	local first = if type(items) == "table" and type(items[1]) == "table" then tostring(items[1].title or "") else ""
	local trace = string.format(
		"%s|%d|%s|playing=%s|%d/%d|p%d|modo=%s|w=%s",
		tostring(kind),
		#(items or {}),
		string.sub(first, 1, 26),
		tostring(player.playing == true),
		tonumber(player.position) or 0,
		tonumber(player.duration) or 0,
		tonumber(S.pages[kind] or 1) or 1,
		-- El modo y el ancho: la forma de VERIFICAR que el entry pasó el modo
		-- correcto. El float usaba el entry compacto, así que un panel de
		-- 1160 px se renderizaba con la lógica del de 740.
		MODO,
		-- El layout "full" usa flexGrow (sidebar + columna): su ancho lo
		-- pone el manifest (pantalla completa), no el del modo.
		if MODO == "full" then "screen" else tostring(panelWidth())
	)
	if trace ~= lastTrace then
		lastTrace = trace
		noctalia.log("[b3l0w-ytmusic] pantalla=" .. trace)
	end

	-- El cuerpo lo elige el router: `S.screen` → vista.
	local body: any = content.build(C)

	-- Estructura del panel completo, como el original:
	--   fila principal (sidebar + columna derecha) + playerbar abajo.
	-- La playerbar es HERMANA del scroll, nunca hija: dentro del scroll
	-- quedaría fuera de la vista.
	local full = panelModeFull()

	if full then
		local sidebarNode = sidebar.build(S.screen, function(id: string)
			selectView(id)
		end)
		panel.render(ui.column({
			-- En modo full el manifest declara `width = "fill"`: la raíz NO lleva
			-- ancho fijo, o el panel mide 740 px y el contenido queda en un rincón.
			width = if full then nil else layout.width(740),
			align = "stretch",
			key = "ytmusic-root",
			gap = 0,
			padding = 0,
			flexGrow = 1,
		}, {
			ui.row({ key = "main-row", align = "stretch", flexGrow = 1, gap = 12, padding = 12 }, {
				sidebarNode,
				ui.column({ key = "right-col", flexGrow = 1, minWidth = 0, gap = 8, align = "stretch" }, {
					chrome.header(C),
					ui.scroll({
						-- En full el scroll toma el ancho que le deja la columna
						-- (flexGrow); con un width fijo el contenido queda angosto.
						width = if full then nil else layout.width(rowW()), key = "content-scroll", flexGrow = 1, gap = 8 }, { body }),
				}),
			}),
			playerbar.build(player, function(action: string, extra: any)
				local payload: any = { action = action }
				if type(extra) == "table" then
					for key, value in pairs(extra) do
						payload[key] = value
					end
				end
				send(payload)
			end),
		}))
		return
	end

	panel.render(ui.column({ gap = 4, padding = 6, width = panelWidth(), align = "stretch" }, {
		chrome.header(C),
		chrome.tabs(C),
		body,
		chrome.controls(C),
	}))
end

-- El contexto que comparten el cromo y las vistas. Se arma UNA vez: las
-- vistas mutan `C.S` (páginas, animación, query) y el engine ve los cambios.
C.t = T
C.cfg = cfg
C.mode = panelMode
C.anims = anim
C.S = S
C.SNAP = SNAP
C.send = send
C.render = render
C.selectView = selectView
C.feedItems = feedItems
C.feedTable = feedTable
C.queueTable = queueTable
C.playerTable = playerTable
C.statusTable = statusTable
C.pageSize = pageSize
C.rowW = rowW
C.titleWidth = titleWidth
C.exactListHeight = exactListHeight
C.thumbnail = thumbnail
C.isPlayingItem = isPlayingItem
C.glyphName = glyphName
C.clock = format.clock
C.subtitleOf = format.subtitle
C.celda = celda
C.TABS = TABS
C.theme = theme
C.layout = layout
C.columns = columns
C.prefs = prefs
C.sidebar = sidebar
C.playerbar = playerbar
-- Helpers de tamaño que también usan las vistas y el cromo.
C.panelWidth = panelWidth
C.panelModeFull = panelModeFull
C.panelHeight = panelHeight
C.rowHeight = rowHeight
C.listHeight = listHeight
C.thumbSize = THUMB

-- ── animación ────────────────────────────────────────────────────────

function onFrameTick(delta: any): ()
	if S.anim.t >= 1 or not prefs.animations() then
		return
	end
	local ms = tonumber(delta) or 16
	S.anim.t = math.min(1, S.anim.t + ms / (S.anim.ms or 220))
	render()
end

-- ── ciclo de vida ────────────────────────────────────────────────────

local function open(_context: any, modo: string): ()
	-- "compact" = 740 px, "float" = 1160 px (el mismo layout, más ancho),
	-- "full" = el layout del cliente real con sidebar y playerbar.
	MODO = if modo == "full" then "full" elseif modo == "float" then "float" else "compact"
	lastTrace = ""
	SNAP.home = noctalia.state.get(HOME_KEY)
	SNAP.charts = noctalia.state.get(CHARTS_KEY)
	SNAP.search = noctalia.state.get(SEARCH_KEY)
	SNAP.queue = noctalia.state.get(QUEUE_KEY)
	SNAP.player = noctalia.state.get(PLAYER_KEY)
	SNAP.status = noctalia.state.get(STATUS_KEY)

	-- Una orden de pantalla pedida por IPC con el panel cerrado no llega por el
	-- watcher (el entry se instancia recién al abrir): se siembra acá.
	local order = noctalia.state.get(SCREEN_KEY)
	if type(order) == "table" and type(order.screen) == "string" and order.screen ~= "" then
		S.screen = order.screen
	end
	S.anim.t = if prefs.animations() then 0 else 1
	panel.setNeedsFrameTick(true)

	if S.screen ~= "queue" and #feedItems(S.screen) == 0 then
		send({ action = S.screen })
	end
	render()
end

local function close(): ()
	S.seekDraft = nil
end

local function onKeyHandler(chord: string, pressed: boolean): ()
	if not pressed then
		return
	end
	if chord == "g" then
		S.screen = if S.screen == "queue" then "home" else "queue"
		S.anim.t = if prefs.animations() then 0 else 1
		render()
	elseif chord == "Prior" or chord == "Next" then
		local kind = if S.screen == "queue" then "queue" else S.screen
		local items = if kind == "queue" then queueTable().items else feedItems(kind)
		local pages = math.max(1, math.ceil(#(items or {}) / pageSize()))
		local page = tonumber(S.pages[kind]) or 1
		if chord == "Next" then
			S.pages[kind] = math.min(pages, page + 1)
		else
			S.pages[kind] = math.max(1, page - 1)
		end
		S.anim.t = if prefs.animations() then 0 else 1
		render()
	elseif chord == "Home" then
		S.screen = "home"
		S.pages.home = 1
		S.anim.t = if prefs.animations() then 0 else 1
		render()
	end
end

noctalia.state.watch(HOME_KEY, function(value: any)
	SNAP.home = value
	if S.screen == "home" then
		render()
	end
end)

noctalia.state.watch(CHARTS_KEY, function(value: any)
	SNAP.charts = value
	if S.screen == "charts" then
		render()
	end
end)

noctalia.state.watch(SEARCH_KEY, function(value: any)
	SNAP.search = value
	if S.screen == "search" then
		if type(value) == "table" and type(value.title) == "string" and value.title ~= "" then
			S.query = value.title
		end
		render()
	end
end)

noctalia.state.watch(QUEUE_KEY, function(value: any)
	SNAP.queue = value
	if S.screen == "queue" then
		render()
	end
end)

noctalia.state.watch(PLAYER_KEY, function(value: any)
	SNAP.player = value
	render()
end)

noctalia.state.watch(STATUS_KEY, function(value: any)
	SNAP.status = value
	render()
end)

noctalia.state.watch(SCREEN_KEY, function(value: any)
	local order = if type(value) == "table" then value else {}
	local screen = tostring(order.screen or "")
	if screen ~= "" then
		S.screen = screen
	end
	S.anim.t = if prefs.animations() then 0 else 1
	render()
end)

-- El entry devuelve un valor no-nil: `full.luau` lo carga con `require` para
-- reutilizar toda la lógica del panel. (El sandbox exige exactamente un
-- valor no-nil.)
return {
	open = open,
	close = close,
	key = onKeyHandler,
	-- `onFrameTick` es global y `require` no lo exporta: el entry lo llama
	-- a través de esta referencia. Sin esto la animación nunca avanzaba
	-- (S.anim.t quedaba en 0) y las filas se quedaban con la opacidad del
	-- primer frame: INVISIBLES.
	frameTick = onFrameTick,
}
