--!nonstrict
-- Pantalla del plugin: el modo (compact/float), el ancho real de la entrada, las
-- pestañas, el header/footer, el ciclo, las teclas y el reloj de animación.
--
-- No define callbacks globales: `panel.luau`, `float.luau` y los
-- `panel_e<N>.luau` son wrappers que pasan el modo y el ancho al montar. El
-- service es la única fuente de datos: acá sólo se leen snapshots y se publican
-- requests por `wes_request`.
--
-- Las vistas viven en `lib/views/*` y reciben un `ctx` (abajo): un contrato
-- chico para no repetir accesores en cinco archivos.

local keys = require("./keys.luau")
local tokens = require("./tokens.luau")
local theme = require("./theme.luau")
local kit = require("./ui.luau")
local page = require("./layout.luau")
local size = require("./panel_size.luau")
local engine = require("./engine.luau")
local carousel = require("./views/carousel.luau")
local grid = require("./views/grid.luau")
local wallhaven = require("./views/wallhaven.luau")
local options = require("./views/options.luau")

local T = noctalia.tr

-- Densidad de fila: la usan las vistas que no pasan por `kit`.
local M = {}

-- Ventana de la grilla: tope duro de celdas por render y offset de scroll
-- (la ventana se calcula desde el offset, no crece para siempre).
local MAX_WINDOW = 300
-- Estado de apertura que publica esta pantalla para que el widget sepa si el
-- panel ya está abierto (derecho = Opciones sin cerrarlo).
local PANEL_OPEN_KEY = "wes_panel_open"

-- ── estado de la pantalla ──────────────────────────────────────────────

local S: any = {
	open = false,
	mode = "compact",
	-- Ancho real de la entrada que abrió este panel. El host es dueño del
	-- tamaño y no se puede cambiar en runtime: el valor llega del wrapper.
	width = size.BASE_W,
	entry = keys.base_panel,
	-- browse | options
	tab = "browse",
	-- Sección de Opciones que se muestra al entrar (nil = todas).
	optionsId = nil,
	optFocus = nil,
	focus = 0,
	focusFrom = 0,
	focusTo = 0,
	focusT = 1,
	-- Selección múltiple para el ciclo. Vive entre renders; se siembra del
	-- store sólo si hay un ciclo corriendo (ver seedFromStore).
	selected = {},
	selecting = false,
	minutes = 15,
	order = "sequential",
	-- Bloques colapsables de Opciones. Cerrados por defecto; el primero
	-- (Playback) y el diagnóstico de GPU arrancan abiertos. Un grupo ausente
	-- se dibuja cerrado.
	sections = { playback = true, gpu = true },
	draft = {},
	cleared = {},
	-- Valores que el usuario acaba de elegir y el store todavía no confirma.
	pendingView = nil,
	pendingLayout = nil,
	pendingFlags = nil,
	localColumns = nil,
	localSpacing = nil,
	-- Búsqueda local del catálogo (sólo grilla) y de Wallhaven (API).
	search = "",
	searchDirty = false,
	whQuery = "",
	onlyFav = false,
	-- Salida elegida en "Aplicar en": "*" = todas.
	output = "*",
	pageEdit = false,
	gridWindow = nil,
	gridOffset = 0,
	gridStart = 0,
	lastScreenNonce = nil,
	optPage = 1,
	optRows = 0,
	-- Diagnóstico de GPU.
	probeTotal = 0,
	-- Animación.
	anim = 1,
	warm = false,
	hoverDir = 0,
	hoverId = nil,
	lastFirm = nil,
	-- Filtros de Wallhaven tal como los publica el service.
	wh = { purity = "100", categories = "all", sorting = "toplist", order = "desc", ratios = "any", page = 1, lastPage = 1, resmode = "atleast", width = "", height = "", hasMore = false },
}

-- Snapshots del service. Vivien fuera de S porque el watcher reemplaza la
-- tabla entera y `state.get` puede devolver el valor anterior.
local SNAP: any = { store = nil, catalog = nil, status = nil }

local requestCount = 0
local render: () -> () = function() end

-- ── accesores ──────────────────────────────────────────────────────────

local function tbl(value: any): any
	return if type(value) == "table" then value else {}
end

local function tr(key: string, subst: any?): string
	if subst then
		return noctalia.tr(key, subst)
	end
	return noctalia.tr(key)
end

local function storeTable(): any
	if type(SNAP.store) == "table" then
		return SNAP.store
	end
	return tbl(noctalia.state.get(keys.store))
end

local function statusTable(): any
	if type(SNAP.status) == "table" then
		return SNAP.status
	end
	return tbl(noctalia.state.get(keys.status))
end

local function catalogTable(): any
	if type(SNAP.catalog) == "table" then
		return SNAP.catalog
	end
	return tbl(noctalia.state.get(keys.catalog))
end

local function config(key: string): any
	local ok, value = pcall(function()
		return noctalia.getConfig(key)
	end)
	if ok then
		return value
	end
	return nil
end

local function send(payload: any): ()
	requestCount += 1
	payload.nonce = tostring(noctalia.nowMs()) .. ":" .. tostring(requestCount)
	if tbl(storeTable()).debug == true then
		local parts: { string } = { "[dbg:panel] send" }
		for key, value in pairs(payload) do
			parts[#parts + 1] = tostring(key) .. "=" .. tostring(value)
		end
		noctalia.log(table.concat(parts, " "))
	end
	noctalia.state.set(keys.request, payload)
end

-- ── catálogo visible ───────────────────────────────────────────────────

local function activeSource(): string
	local source = tbl(storeTable()).source
	if S.pendingSource and S.pendingSource ~= source then
		return S.pendingSource
	end
	if source == "images" or source == "videos" or source == "wallhaven" then
		return source
	end
	return "engine"
end

local function viewMode(): string
	local mode = tbl(tbl(storeTable()).view).mode
	if S.pendingView and S.pendingView ~= mode then
		return S.pendingView
	end
	if mode == "grid" or mode == "carousel" then
		return mode
	end
	return if config("default_view") == "grid" then "grid" else "carousel"
end

local function isFavorite(id: string): boolean
	return tbl(tbl(storeTable()).favorites)[id] == true
end

local function catalogItems(): { any }
	local catalog = catalogTable()
	local items = if type(catalog.items) == "table" then catalog.items else {}
	if S.onlyFav then
		local picked: { any } = {}
		for _, item in ipairs(items) do
			if type(item) == "table" and isFavorite(tostring(item.id)) then
				picked[#picked + 1] = item
			end
		end
		items = picked
	end
	-- El buscador local filtra la grilla de fuentes locales; en Wallhaven la
	-- consulta va a la API y no se filtra acá.
	if activeSource() == "wallhaven" or viewMode() ~= "grid" then
		return items
	end
	local needle = string.lower(string.gsub(tostring(S.search or ""), "^%s*(.-)%s*$", "%1"))
	if needle == "" then
		return items
	end
	local out: { any } = {}
	for _, item in ipairs(items) do
		local title = string.lower(tostring(item.title or item.id or ""))
		if string.find(title, needle, 1, true) then
			out[#out + 1] = item
		end
	end
	return out
end

local function itemTitle(item: any): string
	if type(item.title) == "string" and item.title ~= "" then
		return item.title
	end
	return tostring(item.id or "")
end

local function findItem(items: { any }, id: any): any?
	if type(id) ~= "string" then
		return nil
	end
	for _, item in ipairs(items) do
		if item.id == id then
			return item
		end
	end
	return nil
end

local function blockEntry(id: string): any?
	local entry = tbl(tbl(storeTable()).blocklist)[id]
	return if type(entry) == "table" then entry else nil
end

local function currentId(): string?
	local status = statusTable()
	return if type(status.id) == "string" and status.id ~= "" then status.id else nil
end

-- ── disposición por modo ───────────────────────────────────────────────

local function storedLayout(mode: string): any
	return tbl(tbl(tbl(storeTable()).view)[mode])
end

local function layoutFor(mode: string): any
	local merged: any = {}
	for key, value in pairs(storedLayout(mode)) do
		merged[key] = value
	end
	local pending = S.pendingLayout
	if type(pending) == "table" then
		local prefix = mode .. "."
		for key, value in pairs(pending) do
			if string.sub(tostring(key), 1, #prefix) == prefix then
				merged[string.sub(tostring(key), #prefix + 1)] = value
			end
		end
	end
	return merged
end

local function setPendingLayout(mode: string, key: string, value: any): ()
	S.pendingLayout = S.pendingLayout or {}
	S.pendingLayout[mode .. "." .. key] = value
end

local function confirmPending(): ()
	if type(S.pendingLayout) == "table" then
		local done: { string } = {}
		for clavel in pairs(S.pendingLayout) do
			local mode, key = string.match(tostring(clavel), "^(%a+)%.(%a+)$")
			if mode and key and storedLayout(mode)[key] == S.pendingLayout[clavel] then
				done[#done + 1] = clavel
			end
		end
		for _, clavel in ipairs(done) do
			S.pendingLayout[clavel] = nil
		end
	end
	if type(S.pendingFlags) == "table" then
		local view = tbl(tbl(storeTable()).view)
		for key, value in pairs(S.pendingFlags) do
			if view[key] == value then
				S.pendingFlags[key] = nil
			end
		end
	end
end

local function viewFlag(key: string): boolean
	if type(S.pendingFlags) == "table" and S.pendingFlags[key] ~= nil then
		return S.pendingFlags[key] == true
	end
	return tbl(tbl(storeTable()).view)[key] ~= false
end

-- ── selección ──────────────────────────────────────────────────────────

local function selectionIndex(id: string): number?
	for index, value in ipairs(S.selected) do
		if value == id then
			return index
		end
	end
	return nil
end

local function isSelected(id: string): boolean
	return selectionIndex(id) ~= nil
end

local function toggleSelection(id: string): ()
	local index = selectionIndex(id)
	if index then
		table.remove(S.selected, index)
	else
		S.selected[#S.selected + 1] = id
	end
end

local function seedFromStore(): ()
	local cycle = tbl(tbl(storeTable()).cycle)
	if cycle.active == true and type(cycle.ids) == "table" then
		local list: { string } = {}
		for _, value in ipairs(cycle.ids) do
			if type(value) == "string" then
				list[#list + 1] = value
			end
		end
		S.selected = list
	else
		S.selected = {}
	end
	local minutes = tonumber(cycle.minutes) or 15
	S.minutes = math.max(1, math.min(120, math.floor(minutes)))
	S.order = if cycle.order == "random" then "random" else "sequential"
	S.selecting = false
end

-- ── navegación del catálogo ────────────────────────────────────────────

local function focusedIndex(): number
	local total = #catalogItems()
	if total == 0 then
		return 0
	end
	return math.max(0, math.min(math.floor(S.focusTo + 0.5), total - 1))
end

local function animationsOn(): boolean
	return config("animations") ~= false
end

local function focusTo(index: number): ()
	local items = catalogItems()
	if #items == 0 then
		return
	end
	local target = math.max(0, math.min(math.floor(index + 0.5), #items - 1))
	if target == S.focusTo and S.focusT >= 1 then
		return
	end
	S.focusFrom = S.focus
	S.focusTo = target
	S.focusT = if animationsOn() then 0 else 1
	S.focus = if S.focusT >= 1 then target else S.focus
	-- El scroll de la grilla sigue al foco sólo cuando el foco lo pidió: si
	-- `revealKey` viaja en cada render, la rueda vuelve a saltar al enfocado.
	S.revealPending = true
	S.searchDirty = false
	render()
end

-- ── requests de la pantalla ────────────────────────────────────────────

-- La ventana dibujada depende de la lista visible: cambiar de fuente, de
-- búsqueda, de favoritos o de columnas invalida offset y ventana. Sin esto,
-- `gridWindow` crecía para siempre y cada repintado dibujaba miles de celdas.
local function resetGrid(): ()
	S.gridWindow = nil
	S.gridOffset = 0
	S.gridStart = 0
end

local function setSource(next_source: string): ()
	S.pendingSource = next_source
	S.focus, S.focusFrom, S.focusTo, S.focusT = 0, 0, 0, 1
	resetGrid()
	send({ action = "set_source", source = next_source })
	render()
end

local function setView(mode: string): ()
	S.pendingView = mode
	resetGrid()
	send({ action = "set_view", mode = mode, spacing = S.localSpacing or tonumber(tbl(tbl(tbl(storeTable()).view)).spacing) })
	render()
end

local function activate(item: any): ()
	if S.selecting then
		toggleSelection(tostring(item.id))
		render()
		return
	end
	S.searchDirty = false
	local req: any = { action = "apply", id = item.id }
	if type(S.output) == "string" and S.output ~= "" and S.output ~= "*" then
		req.output = S.output
	end
	send(req)
	noctalia.notify(tr("panel.title"), tr("panel.apply", { name = itemTitle(item) }))
end

local function openOptions(id: string?): ()
	S.tab = "options"
	S.optionsId = id
	S.draft = {}
	S.cleared = {}
	S.optPage = 1
	render()
end

local function closeOptions(): ()
	S.tab = "browse"
	S.optionsId = nil
	render()
end

local function refresh(): ()
	S.focus, S.focusFrom, S.focusTo, S.focusT = 0, 0, 0, 1
	resetGrid()
	send({ action = "refresh" })
	render()
end

-- ── filtros de Wallhaven ───────────────────────────────────────────────

-- La API acepta "all" o el código de tres dígitos. El store guarda la palabra;
-- los chips trabajan con el código.
local function categorias_a_codigo(value: any): string
	if type(value) ~= "string" then
		return "111"
	end
	if value == "general" then
		return "100"
	end
	if value == "anime" then
		return "010"
	end
	if value == "people" then
		return "001"
	end
	if #value == 3 then
		return value
	end
	return "111"
end

local function syncWh(): ()
	local filters = tbl(tbl(storeTable()).wallhaven_filters)
	local status_wh = tbl(tbl(statusTable()).wallhaven)
	if tonumber(status_wh.page) then
		S.wh.page = tonumber(status_wh.page)
	end
	if tonumber(status_wh.lastPage) then
		S.wh.lastPage = tonumber(status_wh.lastPage)
	end
	S.wh.hasMore = status_wh.has_more == true
	if next(filters) ~= nil then
		if type(filters.purity) == "string" then
			S.wh.purity = filters.purity
		end
		if type(filters.categories) == "string" then
			S.wh.categories = filters.categories
			S.wh.categoriesCode = categorias_a_codigo(filters.categories)
		end
		if type(filters.sorting) == "string" then
			S.wh.sorting = filters.sorting
		end
		if type(filters.order) == "string" then
			S.wh.order = filters.order
		end
		if type(filters.ratios) == "string" then
			S.wh.ratios = filters.ratios
		end
		if type(filters.resmode) == "string" then
			S.wh.resmode = filters.resmode
		end
		if tonumber(filters.page) then
			S.wh.page = tonumber(filters.page)
		end
		if tonumber(filters.last_page) then
			S.wh.lastPage = tonumber(filters.last_page)
		end
	else
		S.wh.categoriesCode = categorias_a_codigo(S.wh.categories)
	end
	S.wh.categoriesCode = S.wh.categoriesCode or categorias_a_codigo(S.wh.categories)
end

local function sendWallhaven(patch: any): ()
	local req: any = { action = "set_wallhaven" }
	for key, value in pairs(patch) do
		S.wh[key] = value
		req[(key == "categoriesCode") and "categories" or key] = value
	end
	send(req)
	render()
end

-- ── chrome compartido ──────────────────────────────────────────────────

-- Selector de salida: "*" aplica en cada monitor; el resto, sólo en uno.
local function outputRow(): any
	local names: { string } = { "*" }
	for _, entry in ipairs(noctalia.outputs() or {}) do
		names[#names + 1] = tostring(entry.name)
	end
	local index = 0
	for position, name in ipairs(names) do
		if name == (S.output or "*") then
			index = position - 1
		end
	end
	return ui.row({ align = "center", gap = tokens.space.sm }, {
		ui.label({ text = tr("panel.apply_on"), fontSize = tokens.font.body, color = theme.muted(), maxLines = 1 }),
		ui.select({
			options = names,
			selectedIndex = math.max(0, index),
			controlSize = "sm",
			width = 170,
			onChange = function(value: any)
				local picked = names[(tonumber(value) or 0) + 1]
				if picked then
					S.output = picked
					render()
				end
			end,
		}),
	})
end

-- Barra "reproduciendo ahora": sólo con ciclo activo, para no duplicar el Stop
-- del header cuando hay un wallpaper fijo.
local function nowPlaying(ctx: any): any?
	local status = ctx.status
	local cycle = tbl(status.cycle)
	if status.running ~= true or cycle.active ~= true then
		return nil
	end
	local id = ctx.current
	local item = findItem(ctx.items, id)
	local title = if item then itemTitle(item) elseif type(status.title) == "string" then status.title else nil
	if title == nil then
		return nil
	end
	local row: { any } = {
		ui.glyph({ name = "movie", size = tokens.icon.md, color = theme.accent() }),
		ui.label({ text = title, fontSize = tokens.font.body, color = theme.text(), flexGrow = 1, maxLines = 1 }),
		ui.label({ text = tostring(status.output or ""), fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
	}
	if item then
		row[#row + 1] = ui.button({
			glyph = "settings",
			variant = "ghost",
			controlSize = "sm",
			tooltip = tr("panel.configure"),
			onClick = function()
				openOptions(item.id)
			end,
		})
	end
	return ui.row({
		gap = tokens.space.sm,
		align = "center",
		padding = tokens.space.md,
		radius = tokens.radius.md,
		fill = theme.alpha("surface_container", 0.35),
		border = theme.alpha("outline_variant", 0.30),
		borderWidth = 1,
	}, row)
end

-- ── contexto para las vistas ───────────────────────────────────────────

-- Separación del carrusel (0..100) con el override local del slider.
local function spacingValue(): number
	local value = tonumber(S.localSpacing) or tonumber(tbl(tbl(storeTable()).view).spacing)
	if value == nil then
		return 15
	end
	return math.max(0, math.min(100, value))
end

-- Sólo lo que una vista necesita. Las vistas no tocan `noctalia` ni el store
-- directamente: piden por acá y así el spec puede mover el mundo desde TEST.
local function context(): any
	return {
		S = S,
		mode = S.mode,
		width = S.width,
		entry = S.entry,
		items = catalogItems(),
		current = currentId(),
		status = statusTable(),
		store = storeTable(),
		catalog = catalogTable(),
		wh = S.wh,
		tr = tr,
		send = send,
		render = render,
		kit = kit,
		theme = theme,
		tokens = tokens,
		layout = page,
		size = size,
		engine = engine,
		-- Disposición
		layoutFor = layoutFor,
		viewFlag = viewFlag,
		viewMode = viewMode,
		minimal = function()
			return layoutFor(viewMode()).layout == "minimal"
		end,
		setLayout = function(mode: string, key: string, value: any)
			setPendingLayout(mode, key, value)
			send({ action = "set_view", [mode] = { [key] = value } })
			render()
		end,
		setViewField = function(key: string, value: any)
			resetGrid()
			if key == "columns" then
				S.localColumns = value
			elseif key == "spacing" then
				S.localSpacing = value
			end
			render()
		end,
		commitViewField = function(key: string, value: any)
			send({ action = "set_view", [key] = value })
			render()
		end,
		columns = function(): number
			-- 0 = automático (el ancho real manda en `grid.geometry`); 2..8 es
			-- un override explícito del usuario.
			return math.max(0, math.min(8, math.floor(tonumber(S.localColumns) or tonumber(tbl(tbl(storeTable()).view).columns) or 0)))
		end,
		spacing = spacingValue,
		-- `show_header` sólo importa en minimal: en full el header va siempre.
		showHeader = function(): boolean
			return config("show_header") == true
		end,
		-- Selección y foco
		focused = focusedIndex,
		focusTo = focusTo,
		isSelected = isSelected,
		toggleSelection = toggleSelection,
		isFavorite = isFavorite,
		activate = activate,
		blocked = blockEntry,
		itemTitle = itemTitle,
		findItem = findItem,
		openOptions = openOptions,
		closeOptions = closeOptions,
		refresh = refresh,
		-- Cabecera
		setView = setView,
		setSource = setSource,
		activeSource = activeSource,
		outputRow = function(): any
			return outputRow()
		end,
		-- Wallhaven
		syncWh = syncWh,
		sendWallhaven = sendWallhaven,
		-- ¿Queda más de la fuente activa? El grid lo consulta al llegar al
		-- final; el botón "Más" de la barra usa lo mismo.
		hasMore = function(): boolean
			return activeSource() == "wallhaven" and S.wh.hasMore == true
		end,
		-- Una request por lista: el scroll dispara muchas veces con el mismo
		-- conteo y el service ya ignora los pedidos concurrentes.
		loadMore = function(): (boolean)
			if activeSource() ~= "wallhaven" or S.wh.hasMore ~= true then
				return false
			end
			local total = #catalogItems()
			if S.moreFor == total then
				return false
			end
			S.moreFor = total
			send({ action = "wallhaven_more" })
			return true
		end,
	}
end

-- ── header / footer ────────────────────────────────────────────────────

local function iconButton(glyph: string, tooltip: string, onClick: () -> (), selected: boolean?): any
	return ui.button({
		glyph = glyph,
		variant = "ghost",
		controlSize = "sm",
		tooltip = tooltip,
		selected = selected == true,
		onClick = onClick,
	})
end

local SOURCES = { "engine", "images", "videos", "wallhaven" }
local SOURCE_KEYS = { "panel.source_engine", "panel.source_images", "panel.source_videos", "panel.source_wallhaven" }

local function sourceSelect(ctx: any): any
	local labels: { string } = {}
	local selected = 0
	local current = activeSource()
	for index, value in ipairs(SOURCES) do
		labels[index] = tr(SOURCE_KEYS[index])
		if value == current then
			selected = index - 1
		end
	end
	return ui.select({
		options = labels,
		selectedIndex = selected,
		controlSize = "sm",
		width = 168,
		onChange = function(value: any)
			local index = tonumber(value)
			local target = index and SOURCES[index + 1]
			if target and target ~= activeSource() then
				ctx.setSource(target)
			end
		end,
	})
end

local function searchInput(ctx: any): any?
	local source = activeSource()
	if source == "wallhaven" then
		return ui.input({
			key = "search-input",
			value = S.whQuery ~= "" and S.whQuery or S.wh.query,
			placeholder = tr("panel.search"),
			controlSize = "sm",
			width = 320,
			onChange = function(value: any)
				S.whQuery = tostring(value or "")
				S.searchDirty = true
			end,
			onSubmit = function(value: any)
				S.whQuery = tostring(value or "")
				S.searchDirty = false
				ctx.sendWallhaven({ query = S.whQuery })
			end,
		})
	end
	if viewMode() == "grid" then
		return ui.input({
			key = "search-input",
			value = S.search,
			placeholder = tr("panel.search"),
			controlSize = "sm",
			width = 320,
			onChange = function(value: any)
				S.search = tostring(value or "")
				S.searchDirty = true
				S.focus, S.focusFrom, S.focusTo, S.focusT = 0, 0, 0, 1
				resetGrid()
				ctx.render()
			end,
			onSubmit = function(value: any)
				S.search = tostring(value or "")
				ctx.focusTo(0)
			end,
		})
	end
	return nil
end

local function toolbar(ctx: any): any
	local left: { any } = { sourceSelect(ctx) }
	local text = tr("panel.toggle_view")
	local mode = viewMode()
	left[#left + 1] = ui.button({
		glyph = if mode == "carousel" then "layout-grid" else "layout-list",
		text = if viewFlag("view_label") then tr(if mode == "carousel" then "panel.view_carousel" else "panel.view_grid") else nil,
		variant = "ghost",
		controlSize = "sm",
		tooltip = text,
		onClick = function()
			setView(if mode == "carousel" then "grid" else "carousel")
		end,
	})
	local input = searchInput(ctx)
	if input then
		table.insert(left, input)
	end
	if activeSource() == "wallhaven" then
		left[#left + 1] = iconButton("search", tr("panel.search_go"), function()
			ctx.sendWallhaven({ query = S.whQuery ~= "" and S.whQuery or S.wh.query })
		end)
	end
	if viewFlag("apply_on") and not (layoutFor(mode).layout == "minimal") then
		left[#left + 1] = ctx.outputRow()
	end
	return ui.row({ gap = tokens.space.sm, align = "center" }, left)
end

local function headerActions(ctx: any): { any }
	local list: { any } = {
		iconButton("refresh", tr("panel.refresh"), refresh),
		iconButton("star", tr("panel.only_favorites"), function()
			S.onlyFav = not S.onlyFav
			S.focus, S.focusFrom, S.focusTo, S.focusT = 0, 0, 0, 1
			resetGrid()
			render()
		end, S.onlyFav),
		iconButton("checks", tr("panel.select_multiple_tooltip"), function()
			S.selecting = not S.selecting
			render()
		end, S.selecting),
	}
	if activeSource() == "engine" then
		list[#list + 1] = iconButton("gauge", tr("panel.diagnostics"), function()
			openOptions("gpu")
		end)
	end
	local applied_id = currentId()
	if applied_id then
		list[#list + 1] = iconButton(if isFavorite(applied_id) then "star-filled" else "star", tr("panel.favorite"), function()
			send({ action = "favorite", id = applied_id })
		end, isFavorite(applied_id))
	end
	list[#list + 1] = iconButton("settings", tr("panel.settings"), function()
		openOptions(nil)
	end)
	local status = statusTable()
	local running = status.running == true
	local paused = status.paused == true
	if running then
		list[#list + 1] = ui.button({
			glyph = if paused then "player-play" else "player-pause",
			text = tr(if paused then "panel.resume" else "panel.pause"),
			variant = "ghost",
			controlSize = "sm",
			onClick = function()
				send({ action = if paused then "resume" else "pause" })
			end,
		})
		list[#list + 1] = ui.button({
			glyph = "player-stop",
			text = tr("panel.stop"),
			variant = "ghost",
			controlSize = "sm",
			tooltip = tr("panel.stop_tooltip"),
			onClick = function()
				send({ action = "stop" })
			end,
		})
	end
	return list
end

-- Minimal sin `show_header`: una sola fila con la fuente, el toolbar y los
-- iconos. Sin título ni subtítulo — eso es lo que hace que el panel sea chico.
local function compactHeader(ctx: any): any
	return ui.row({ gap = tokens.space.sm, align = "center", justify = "space_between" }, {
		toolbar(ctx),
		ui.row({ gap = tokens.space.xs, align = "center" }, headerActions(ctx)),
	})
end

local function headerOptions(ctx: any): any
	local item = findItem(catalogItems(), S.optionsId)
	local title = if S.optionsId == "gpu" then tr("gpu.title") elseif item then tr("panel.configure") else tr("panel.defaults")
	local list: { any } = {
		ui.button({
			glyph = "arrow-left",
			variant = "ghost",
			controlSize = "sm",
			tooltip = tr("panel.back"),
			onClick = closeOptions,
		}),
	}
	list[#list + 1] = ui.label({
		text = title,
		fontSize = tokens.font.title,
		fontWeight = "bold",
		color = theme.text(),
		flexGrow = 1,
		maxLines = 1,
	})
	list[#list + 1] = ui.button({
		glyph = "check",
		text = tr("engine.apply"),
		variant = "primary",
		controlSize = "sm",
		onClick = function()
			options.apply(ctx)
		end,
	})
	list[#list + 1] = ui.button({
		glyph = "restore",
		text = tr("engine.reset"),
		variant = "ghost",
		controlSize = "sm",
		onClick = function()
			S.draft = {}
			S.cleared = {}
			render()
		end,
	})
	if type(S.optionsId) == "string" and S.optionsId ~= "gpu" then
		list[#list + 1] = ui.button({
			glyph = "trash",
			text = tr("engine.clear_overrides"),
			variant = "ghost",
			controlSize = "sm",
			onClick = function()
				S.draft = {}
				S.cleared = {}
				local payload: any = { action = "set_options", engine = {}, clear_overrides = true, id = S.optionsId }
				send(payload)
				render()
			end,
		})
	end
	local close = kit.closeAction(tr("screen.close"))
	if close ~= nil then
		list[#list + 1] = close
	end
	return ui.row({ gap = tokens.space.xs, align = "center" }, list)
end

-- ── ciclo ──────────────────────────────────────────────────────────────

local function minutesControl(): any
	return ui.row({ align = "center", gap = tokens.space.sm }, {
		ui.slider({
			min = 1,
			max = 120,
			step = 1,
			value = S.minutes,
			width = 200,
			onChange = function(value: any)
				local picked = tonumber(value)
				if picked then
					S.minutes = math.max(1, math.min(120, math.floor(picked + 0.5)))
				end
			end,
			onDragEnd = function()
				render()
			end,
		}),
		ui.label({ text = tostring(S.minutes) .. " " .. tr("panel.minutes"), fontSize = tokens.font.small, color = theme.muted(), maxWidth = 60 }),
	})
end

local function orderControl(): any
	return ui.select({
		options = { tr("panel.order_sequential"), tr("panel.order_random") },
		selectedIndex = if S.order == "random" then 1 else 0,
		controlSize = "sm",
		onChange = function(index: any)
			S.order = if (math.floor(tonumber(index) or 0) == 1) then "random" else "sequential"
			render()
		end,
	})
end

local function cycleBar(ctx: any): any
	local cycle = tbl(statusTable().cycle)
	local running = cycle.active == true
	local count = tonumber(cycle.count) or #S.selected
	local summary = if running
		then tr("panel.cycle_running", { count = tostring(count), minutes = tostring(S.minutes) })
		else tr("panel.selected_count", { count = tostring(#S.selected) })
	local body: { any } = {
		ui.label({ text = summary, fontSize = tokens.font.body, color = theme.text(), flexGrow = 1, maxLines = 1 }),
		ui.label({ text = tr("panel.every"), fontSize = tokens.font.body, color = theme.muted() }),
		minutesControl(),
		orderControl(),
	}
	body[#body + 1] = ui.button({
		text = if running then tr("panel.cycle_stop") else tr("panel.cycle_start"),
		glyph = if running then "player-stop" else "player-play",
		variant = if running then "ghost" else "primary",
		controlSize = "sm",
		onClick = function()
			if running then
				send({ action = "cycle_stop" })
				return
			end
			if #S.selected == 0 then
				noctalia.notifyError(tr("panel.cycle_needs_selection"))
				return
			end
			send({ action = "cycle_start", ids = S.selected, minutes = S.minutes, order = S.order })
		end,
	})
	return ui.row({
		gap = tokens.space.md,
		align = "center",
		padding = tokens.space.md,
		radius = tokens.radius.md,
		fill = theme.alpha("surface_container", 0.45),
		border = if running then theme.alpha("primary", 0.55) else theme.alpha("outline_variant", 0.35),
		borderWidth = 1,
	}, body)
end

-- Copia del vacío por fuente: "no hay fondos del workshop" no dice nada con
-- Wallhaven abierto, y "no hay resultados" no aplica a una carpeta local.
local EMPTY_KEYS: { [string]: string } = {
	engine = "panel.no_wallpapers",
	wallhaven = "panel.no_wallhaven",
	images = "panel.no_images",
	videos = "panel.no_videos",
}

local function emptyState(): any
	-- Sin catálogo legible (items no es tabla) el mensaje es de fallo, no de
	-- "no hay nada". `loading`/`error` se resuelven ANTES de llegar acá.
	local sin_catalogo = type(catalogTable().items) ~= "table"
	local message = if sin_catalogo
		then tr("panel.list_failed")
		else tr(EMPTY_KEYS[activeSource()] or "panel.no_wallpapers")
	-- 180 y no 420: el vacío no tiene por qué reservar el alto de una grilla
	-- llena; el panel ya no crece al máximo cuando no hay nada que mostrar.
	return ui.column({ align = "center", justify = "center", gap = tokens.space.md, height = tokens.layout.empty }, {
		ui.glyph({ name = "photo", size = 28, color = theme.muted() }),
		ui.label({ text = message, fontSize = tokens.font.label, color = theme.muted(), maxLines = 2, textAlign = "center" }),
		ui.button({
			glyph = "refresh",
			text = tr("panel.refresh"),
			variant = "outline",
			controlSize = "sm",
			onClick = refresh,
		}),
	})
end

-- ── render ─────────────────────────────────────────────────────────────

render = function(): ()
	if not S.open then
		return
	end
	local ctx = context()
	local children: { any } = {}

	if S.tab == "options" then
		children[#children + 1] = headerOptions(ctx)
		children[#children + 1] = options.body(ctx)
	else
		local minimal = layoutFor(viewMode()).layout == "minimal"
		-- En minimal el header completo es opcional (`show_header`, default
		-- false); en full va siempre.
		if not minimal or ctx.showHeader() then
			children[#children + 1] = kit.header(tr("panel.title"), tr("panel.subtitle", { count = tostring(#ctx.items), width = tostring(S.width) }), headerActions(ctx))
			children[#children + 1] = toolbar(ctx)
		else
			children[#children + 1] = compactHeader(ctx)
		end
		if activeSource() == "wallhaven" then
			children[#children + 1] = wallhaven.bar(ctx)
		end
		local cycle = tbl(statusTable().cycle)
		if S.selecting or cycle.active == true then
			children[#children + 1] = cycleBar(ctx)
		end
		if #ctx.items == 0 then
			-- Cargando o con error, el mensaje de "no hay wallpapers" miente:
			-- primero el estado real, después el vacío. El error es el de la
			-- fuente activa: el del workshop no aplica a Wallhaven.
			local wh_status = tbl(ctx.status.wallhaven)
			local source_error = if activeSource() == "wallhaven"
				then (type(wh_status.error) == "string" and wh_status.error or "")
				else (type(ctx.catalog.error) == "string" and ctx.catalog.error or "")
			if ctx.catalog.loading == true or (activeSource() == "wallhaven" and wh_status.loading == true) then
				children[#children + 1] = kit.loadingState()
			elseif source_error ~= "" then
				children[#children + 1] = kit.errorState(source_error)
			else
				children[#children + 1] = emptyState()
			end
		elseif viewMode() == "grid" then
			children[#children + 1] = grid.body(ctx)
		else
			children[#children + 1] = carousel.body(ctx)
		end
		if not minimal then
			children[#children + 1] = nowPlaying(ctx)
		end
	end

	-- Footer: en minimal una sola línea con contador y entrada (sin ancho, que
	-- en una tarjeta angosta no aporta y empuja el texto).
	local minimal_footer = S.tab ~= "options" and layoutFor(viewMode()).layout == "minimal"
	local footer_text = if minimal_footer
		then tr("screen.footer_minimal", { count = tostring(#ctx.items), entry = tostring(S.entry) })
		else tr("screen.footer", {
			count = tostring(#ctx.items),
			width = tostring(S.width),
			entry = tostring(S.entry),
		})
	children[#children + 1] = kit.footer(footer_text)
	panel.render(page.page({ flexGrow = 1 }, children))
end

-- ── teclas ─────────────────────────────────────────────────────────────

local function keyOptions(chord: string): boolean
	if chord == "next" or chord == "pagedown" or chord == "down" then
		S.optPage = math.min(math.max(1, S.optRows or 1), (S.optPage or 1) + 4)
	elseif chord == "prior" or chord == "pageup" or chord == "up" then
		S.optPage = math.max(1, (S.optPage or 1) - 4)
	elseif chord == "home" then
		S.optPage = 1
	elseif chord == "end" then
		S.optPage = math.max(1, (S.optRows or 1) - 6)
	else
		return false
	end
	render()
	return true
end

function M.key(chord: any, pressed: any): ()
	if pressed ~= true or type(chord) ~= "string" then
		return
	end
	local key = string.lower(chord)
	if S.tab == "options" then
		keyOptions(key)
		return
	end

	local items = catalogItems()
	local focused = focusedIndex()
	local total = #items
	if total == 0 then
		return
	end
	if viewMode() == "grid" then
		-- Las columnas del dibujo salen del ancho real, no del store: subir y
		-- bajar tienen que recorrer la misma fila que se ve.
		local columns = grid.columnsFor(S.width, tonumber(layoutFor("grid").w) or 0, grid.GAP)
		if key == "up" or key == "k" then
			focusTo(math.max(0, focused - columns))
			return
		elseif key == "down" or key == "j" then
			focusTo(math.min(total - 1, focused + columns))
			return
		end
	end
	if key == "left" or key == "h" or key == "up" or key == "k" then
		focusTo(focused - 1)
	elseif key == "right" or key == "l" or key == "down" or key == "j" then
		focusTo(focused + 1)
	elseif key == "prior" then
		focusTo(focused - 3)
	elseif key == "next" then
		focusTo(focused + 3)
	elseif key == "home" then
		focusTo(0)
	elseif key == "end" then
		focusTo(total - 1)
	elseif key == "f" then
		if not S.searchDirty then
			local item = items[focused + 1]
			if item then
				send({ action = "favorite", id = item.id })
			end
		end
	elseif key == "p" then
		if not S.searchDirty then
			local paused = statusTable().paused == true
			send({ action = if paused then "resume" else "pause" })
		end
	elseif key == "return" or key == "enter" then
		if S.searchDirty and activeSource() == "wallhaven" then
			S.searchDirty = false
			sendWallhaven({ query = S.whQuery ~= "" and S.whQuery or S.wh.query })
		else
			local item = items[focused + 1]
			if item then
				activate(item)
			end
		end
	elseif key == "g" then
		if not S.searchDirty then
			setView(if viewMode() == "carousel" then "grid" else "carousel")
		end
	end
end

-- ── ciclo de vida ──────────────────────────────────────────────────────

-- Petición de pantalla pendiente (`wes_screen`): el service publica
-- `screen`/`name`, el widget publica `tab`. El nonce evita reabrir Opciones por
-- un pedido ya consumido.
local function pendingScreen(): (string?, any)
	local value = noctalia.state.get(keys.screen)
	if type(value) ~= "table" then
		return nil, nil
	end
	if value.nonce ~= nil and value.nonce == S.lastScreenNonce then
		return nil, nil
	end
	if value.nonce ~= nil then
		S.lastScreenNonce = value.nonce
	end
	local destino = value.tab or value.screen or value.name
	return if type(destino) == "string" then destino else nil, value.id
end

function M.open(context: any, mode: string?, width: number?, entry: string?): ()
	S.open = true
	S.mode = if mode == "float" then "float" else "compact"
	if type(width) == "number" and width >= 320 then
		S.width = math.floor(width)
	else
		S.width = size.BASE_W
	end
	S.entry = if type(entry) == "string" and entry ~= "" then entry else keys.base_panel
	-- La pestaña inicial no se pisa: si el widget (o la CLI) pidió Opciones
	-- antes de abrir, `wes_screen` manda. El `context` string sigue valiendo.
	local destino, screen_id = pendingScreen()
	if type(context) == "string" and context == "options" then
		destino, screen_id = "options", nil
	end
	S.tab = if destino == "options" then "options" else "browse"
	S.optionsId = if destino == "options" then screen_id else nil
	S.focus, S.focusFrom, S.focusTo, S.focusT = 0, 0, 0, 1
	S.pendingView = nil
	S.pendingLayout = nil
	S.pendingFlags = nil
	S.localColumns = nil
	S.localSpacing = nil
	S.gridWindow = nil
	S.optPage = 1
	S.probeTotal = 0
	S.whQuery = ""
	SNAP.store = noctalia.state.get(keys.store)
	SNAP.catalog = noctalia.state.get(keys.catalog)
	SNAP.status = noctalia.state.get(keys.status)
	seedFromStore()
	syncWh()
	resetGrid()
	S.lastFirm = nil
	-- Frame invisible a tamaño máximo: el host decodifica las miniaturas una
	-- vez y el cambio de foco ya no las vuelve a decodificar más grandes.
	S.warm = true
	noctalia.state.set(PANEL_OPEN_KEY, true)

	local items = catalogItems()
	local status = statusTable()
	local applied = type(status.id) == "string" and status.id or nil
	if applied then
		for index, item in ipairs(items) do
			if item.id == applied then
				S.focus, S.focusFrom, S.focusTo, S.focusT = index - 1, index - 1, index - 1, 1
				break
			end
		end
	end
	if S.tab == "options" then
		S.draft = {}
		S.cleared = {}
		S.optPage = 1
	end
	panel.setNeedsFrameTick(true)
	render()
end

function M.close(): ()
	S.open = false
	S.hoverDir = 0
	S.hoverId = nil
	noctalia.state.set(PANEL_OPEN_KEY, false)
end

local HOVER_STEP_MS = 260
local FOCUS_MS = 260
local hoverAccum = 0

local function hoverTick(): ()
	if not S.open or S.tab ~= "browse" or viewMode() ~= "carousel" then
		return
	end
	if (S.hoverDir or 0) ~= 0 then
		if S.focusT >= 1 then
			focusTo(focusedIndex() + S.hoverDir)
		end
		return
	end
	if S.hoverId == nil then
		return
	end
	local items = catalogItems()
	local focused = focusedIndex()
	local right = items[focused + 2]
	if right and right.id == S.hoverId then
		focusTo(focused + 1)
		return
	end
	local left = items[focused]
	if left and left.id == S.hoverId then
		focusTo(focused - 1)
	end
end

function M.frameTick(delta: any): ()
	local step = tonumber(delta) or 0
	-- El host entrega ms, pero algunas versiones dan segundos (0.016).
	if step > 0 and step < 1 then
		step = step * 1000
	end
	if S.warm then
		S.warm = false
		render()
		return
	end
	if S.focusT < 1 then
		S.focusT = math.min(1, S.focusT + step / FOCUS_MS)
		local eased = 1 - (1 - S.focusT) ^ 3
		S.focus = S.focusFrom + (S.focusTo - S.focusFrom) * eased
		-- Contexto liviano para la firma: no filtra el catálogo ni arma helpers
		-- por frame. Con 1200 resultados de Wallhaven, `context()` a 60 fps se
		-- notaba en el render.
		local light = { S = S, width = S.width, size = size, layoutFor = layoutFor, spacing = spacingValue }
		local firm = carousel.signature(light, S.focus)
		if S.focusT >= 1 or firm ~= S.lastFirm then
			S.lastFirm = firm
			render()
		end
	end
	hoverAccum += step
	if hoverAccum < HOVER_STEP_MS then
		return
	end
	hoverAccum = 0
	hoverTick()
end

-- ── resolución de la entrada ───────────────────────────────────────────

-- Qué entrada de la escalera pide la configuración vigente. La usa el spec y
-- el widget (este último por su cuenta, con el mismo `panel_size`).
local function desiredPanel(): (string, number)
	local view = tbl(tbl(storeTable()).view)
	local mode = viewMode()
	local ancho: number
	if mode == "carousel" then
		local conf = tbl(view.carousel)
		ancho = size.carousel(
			math.floor(tonumber(conf.slots) or 5),
			math.max(0, math.min(100, tonumber(tbl(view).spacing) or 0)),
			tonumber(conf.w) or 0,
			math.floor(tonumber(conf.panel_w) or 0)
		)
	else
		ancho = size.grid(math.floor(tonumber(tbl(view.grid).panel_w) or 0))
	end
	return size.entryFor(ancho), ancho
end

function M.desired(): (string, number)
	return desiredPanel()
end

function M.geometry(): any
	return {
		mode = S.mode,
		width = S.width,
		entry = S.entry,
		tab = S.tab,
		focus = S.focus,
		focus_to = S.focusTo,
		reveal = S.revealPending,
		warm = S.warm == true,
		selected = #S.selected,
		desired_entry = (desiredPanel()),
	}
end

-- ── watchers ───────────────────────────────────────────────────────────

noctalia.state.watch(keys.catalog, function(value: any)
	SNAP.catalog = value
	render()
end)

noctalia.state.watch(keys.status, function(value: any)
	SNAP.status = value
	render()
end)

noctalia.state.watch(keys.store, function(value: any)
	SNAP.store = value
	confirmPending()
	render()
end)

noctalia.state.watch(keys.nav, function(value: any)
	if type(value) ~= "table" then
		return
	end
	local delta = tonumber(value.delta) or 0
	if delta == 0 or not S.open then
		return
	end
	local items = catalogItems()
	if #items == 0 then
		return
	end
	if viewMode() == "carousel" then
		focusTo(focusedIndex() + delta)
		return
	end
	local total = #items
	if total == 0 then
		return
	end
	focusTo(focusedIndex() + delta * math.max(1, tonumber(tbl(tbl(storeTable()).view).columns) or 4))
end)

noctalia.state.watch(keys.screen, function(value: any)
	if type(value) ~= "table" then
		return
	end
	local destino = value.tab or value.screen or value.name
	if type(destino) ~= "string" then
		return
	end
	S.lastScreenNonce = value.nonce or S.lastScreenNonce
	S.tab = if destino == "options" then "options" else "browse"
	S.optionsId = value.id
	if S.tab == "options" then
		S.draft = {}
		S.cleared = {}
		S.optPage = 1
	end
	S.focus, S.focusFrom, S.focusTo, S.focusT = 0, 0, 0, 1
	render()
end)

return M
