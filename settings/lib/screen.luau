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
local structures = require("./umbriel/structures.luau")
local structPage = require("./umbriel/structure_page.luau")

local T = noctalia.tr
local KEY = keys.snapshot
local REQUEST_KEY = keys.request
local UMB_KEY = keys.umbriel
local STRUCT_KEY = keys.structures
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
	-- editor de estructuras (B3a): raiz activa, item seleccionado, borrador
	-- local y su estado. `dirty` es la unica fuente del aviso sin guardar.
	structData = nil :: any,
	struct = {
		root = "",
		key = nil :: any,
		name = "",
		value = nil :: any,
		draft = nil :: any,
		dirty = false,
		confirm = nil :: any,
		-- Cambio de raiz/item pedido con cambios sin guardar: { kind, id|key }.
		-- Mientras exista, el cuerpo muestra el pedido de descarte.
		pending = nil :: any,
		error = nil :: any,
		fieldPage = 1,
	},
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

-- ── Estructuras (B3a) ───────────────────────────────────────────────────────

local function structRoots(): { any }
	if type(S.structData) == "table" and type(S.structData.roots) == "table" then return S.structData.roots end
	return {}
end

local function structRootInfo(): any?
	return structures.rootById(structRoots(), S.struct.root)
end

local function structFields(): { any }
	if type(S.structData) == "table" and type(S.structData.fields) == "table" then return S.structData.fields end
	return {}
end

-- Trial de outputs publicado por el service: { root, seconds, expiresAt }.
local function structTrial(): any?
	if type(S.structData) == "table" and type(S.structData.trial) == "table" then return S.structData.trial end
	return nil
end

-- Selecciona un item y copia su valor al borrador: editar el borrador nunca
-- toca el ultimo valor publicado (unknown preservation y descarte seguros).
local function selectItem(key: string?): ()
	local info = structRootInfo()
	local value = S.struct.value
	if info == nil or type(value) ~= "table" then
		S.struct.key = nil
		S.struct.name = ""
		S.struct.draft = nil
		return
	end
	local items = structures.items(value, info)
	local entry = nil
	if key ~= nil then
		for _, candidate in ipairs(items) do
			if candidate.key == key then entry = candidate end
		end
	end
	if entry == nil then entry = items[1] end
	if entry == nil then
		S.struct.key = nil
		S.struct.name = ""
		S.struct.draft = nil
		return
	end
	S.struct.key = entry.key
	S.struct.name = entry.key
	S.struct.draft = structures.clone(entry.item)
end

local function openStructure(rootId: string?): ()
	S.page = "structure"
	S.struct.root = rootId or ""
	S.struct.key = nil
	S.struct.name = ""
	S.struct.value = nil
	S.struct.draft = nil
	S.struct.dirty = false
	S.struct.confirm = nil
	S.struct.pending = nil
	S.struct.error = nil
	S.struct.fieldPage = 1
	local roots = structRoots()
	if S.struct.root == "" and roots[1] ~= nil then S.struct.root = roots[1].id end
	-- Sin el estado anterior la pagina dibuja "cargando" hasta que el service
	-- responda: nunca se muestra el valor de otra raiz.
	S.structData = nil
	-- El service cachea el schema; la raiz viaja en el pedido y el valor se
	-- publica por estado. El panel nunca pide nada por su cuenta al backend.
	publish("structure", { root = S.struct.root })
	render()
end

local function addItem(): ()
	local info = structRootInfo()
	if info == nil or type(S.struct.value) ~= "table" then return end
	local value, item, key = structures.add(S.struct.value, info, structFields())
	S.struct.value = value
	S.struct.key = key
	S.struct.name = key
	S.struct.draft = structures.clone(item)
	S.struct.dirty = true
	S.struct.confirm = nil
	S.struct.pending = nil
	S.struct.error = nil
	render()
end

local function saveDraft(): ()
	local info = structRootInfo()
	local root = S.struct.root
	local value = S.struct.value
	if info == nil or type(value) ~= "table" or S.struct.draft == nil then
		S.struct.error = T("umbriel.structure.error.empty")
		render()
		return
	end
	local key = S.struct.key
	if info.kind == "map" then
		local wanted = S.struct.name
		if type(wanted) ~= "string" or wanted == "" then
			S.struct.error = T("umbriel.structure.error.name")
			render()
			return
		end
		local renamed, ok = structures.rename(value, info, key, wanted)
		if not ok then
			S.struct.error = T("umbriel.structure.error.duplicate", { key = wanted })
			render()
			return
		end
		value = renamed
		key = wanted
	end
	value = structures.put(value, info, key, S.struct.draft)
	S.struct.value = value
	S.struct.key = key
	S.struct.dirty = false
	S.struct.pending = nil
	S.struct.error = nil
	publish("save-structure", { root = root, value = value })
	render()
end

local function deleteItem(): ()
	local info = structRootInfo()
	if info == nil or S.struct.key == nil then return end
	local value = structures.remove(S.struct.value, info, S.struct.key)
	S.struct.value = value
	S.struct.confirm = nil
	S.struct.dirty = false
	S.struct.pending = nil
	S.struct.error = nil
	selectItem(nil)
	publish("delete-item", { root = S.struct.root, value = value })
	render()
end

-- Volver a Umbriel desde el editor: una sola salida, con o sin cambios.
local function goUmbriel(): ()
	S.page = "umbriel"
	S.struct.pending = nil
	S.struct.error = nil
	-- El indice de B2 ya esta cacheado en el service: esto es barato.
	publish("schema")
	render()
end

-- Salir del editor (`back` a Umbriel, `close` del panel, `home`) descarta el
-- borrador: con cambios sin guardar se pide confirmacion y no se navega hasta
-- que el usuario decida. El destino viaja en `pending.kind`.
local function leaveStructure(kind: string): ()
	if S.struct.dirty then
		S.struct.pending = { kind = kind }
		render()
		return
	end
	S.struct.pending = nil
	if kind == "close" then
		panel.close()
		return
	end
	if kind == "home" then
		S.page = "home"
		S.struct.error = nil
		render()
		return
	end
	goUmbriel()
end

local function structureContext(): any
	local info = structRootInfo()
	local fields = structFields()
	local fieldMap = structures.fieldMap(fields)
	local trailing: { any } = {}
	local close = kit.closeAction(T("panel.close"), function() leaveStructure("close") end, "st:close")
	if close ~= nil then table.insert(trailing, close) end
	local ctx: any = {
		tr = T,
		theme = theme,
		tokens = tokens,
		layout = layout,
		kit = kit,
		structures = structures,
		format = structures.format,
		data = S.structData,
		value = S.struct.value,
		roots = structRoots(),
		rootInfo = info,
		fields = fields,
		draft = S.struct.draft,
		state = S.struct,
		trial = structTrial(),
		errorText = S.struct.error,
		trailing = trailing,
		onBack = function()
			S.struct.confirm = nil
			leaveStructure("back")
		end,
		onRoot = function(id: string)
			-- Cambiar de raiz descarta el borrador: con cambios sin guardar se
			-- pide confirmacion y no se navega hasta que el usuario decida.
			if id == S.struct.root then return end
			if not S.struct.dirty then
				openStructure(id)
				return
			end
			S.struct.pending = { kind = "root", id = id }
			render()
		end,
		onSelect = function(key: string)
			if key == S.struct.key then return end
			S.struct.confirm = nil
			if not S.struct.dirty then
				S.struct.fieldPage = 1
				selectItem(key)
				render()
				return
			end
			S.struct.confirm = nil
			S.struct.pending = { kind = "item", key = key }
			render()
		end,
		onDiscard = function()
			local pending = S.struct.pending
			S.struct.pending = nil
			S.struct.dirty = false
			S.struct.confirm = nil
			S.struct.error = nil
			if type(pending) ~= "table" then
				render()
				return
			end
			if pending.kind == "close" then
				panel.close()
				return
			end
			if pending.kind == "back" then
				goUmbriel()
				return
			end
			if pending.kind == "home" then
				S.page = "home"
				S.struct.error = nil
				render()
				return
			end
			if pending.kind == "root" then
				openStructure(tostring(pending.id or ""))
				return
			end
			S.struct.fieldPage = 1
			selectItem(pending.key)
			render()
		end,
		onCancelDiscard = function()
			S.struct.pending = nil
			render()
		end,
		onTrialKeep = function() publish("trial-keep") end,
		onTrialRevert = function() publish("trial-revert") end,
		onFieldPage = function(delta: number)
			S.struct.fieldPage = math.max(1, (tonumber(S.struct.fieldPage) or 1) + delta)
			render()
		end,
		onAdd = function() addItem() end,
		onDeleteOnce = function()
			S.struct.confirm = S.struct.key
			render()
		end,
		onDelete = function() deleteItem() end,
		onSave = function() saveDraft() end,
		onName = function(text: string)
			S.struct.name = text
			S.struct.dirty = true
			render()
		end,
		onRetry = function()
			S.struct.error = nil
			publish("structure", { root = S.struct.root })
			render()
		end,
		onInvalid = function(row: any)
			S.struct.error = T("umbriel.structure.error.invalid", { field = tostring(row.path or row.key or "") })
			render()
		end,
		-- El control de B2 entrega bool/number ya tipados y texto para el
		-- input; aca se coercionan los textos y se edita SOLO el borrador.
		onSet = function(row: any, value: any)
			local field = fieldMap[row.key]
			if field == nil or S.struct.draft == nil then return end
			local coerced, ok = structures.coerce(field, value)
			if not ok then
				S.struct.error = T("umbriel.structure.error.invalid", { field = field.path })
				render()
				return
			end
			structures.setPath(S.struct.draft, field.path, coerced)
			S.struct.dirty = true
			S.struct.error = nil
			render()
		end,
	}
	ctx.control = function(row: any) return umbControls.build(ctx, row) end
	return ctx
end

-- Contexto de la pagina: modulos, estado de vista y callbacks. `page.luau` y
-- `controls.luau` no requieren nada, asi que el arnes los inlina tal cual.
local function umbrielContext(): any
	local index = umbrielIndex()
	local view = nil
	if index ~= nil then view = umbSchema.view(index, S.umb.query, S.umb.filter) end
	local trailing: { any } = {
		ui.button({
			key = "umb:structures",
			text = T("umbriel.structure.title"),
			controlSize = "sm",
			variant = "ghost",
			tooltip = T("umbriel.structure.openHint"),
			onClick = function() openStructure(nil) end,
		}),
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
		-- Una plantilla de B2 (`window_rule[]`, `output.<name>.scale`) abre el
		-- editor de su raiz. El panel traduce la clave a raiz y nada mas.
		onStructure = function(key: string)
			openStructure(structures.rootOfKey(key))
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
	if S.page == "structure" then
		local ctx = structureContext()
		panel.render(layout.page({}, {
			structPage.header(ctx),
			structPage.body(ctx),
			kit.footer(footerText()),
		}))
		return
	end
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
	S.structData = noctalia.state.get(STRUCT_KEY)
	S.umb.query = ""
	S.umb.filter = "all"
	S.umb.domain = nil
	S.umb.page = 1
	S.umb.error = nil
	S.struct.root = ""
	S.struct.key = nil
	S.struct.value = nil
	S.struct.draft = nil
	S.struct.dirty = false
	S.struct.confirm = nil
	S.struct.pending = nil
	S.struct.error = nil
	S.struct.fieldPage = 1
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

-- Estructuras: la carga, el valor guardado y los errores del backend llegan
-- por aca. El borrador solo se reemplaza si no hay cambios sin guardar.
noctalia.state.watch(STRUCT_KEY, function(value: any)
	if type(value) ~= "table" then return end
	S.structData = value
	if type(value.root) == "string" and value.root ~= "" then S.struct.root = value.root end
	if value.status == "ready" then
		S.struct.value = value.value
		S.struct.error = value.error
		if not S.struct.dirty then selectItem(S.struct.key) end
	elseif value.status == "loading" then
		S.struct.value = nil
		S.struct.draft = nil
		S.struct.key = nil
	elseif value.status == "error" then
		S.struct.value = nil
		S.struct.draft = nil
		S.struct.key = nil
		S.struct.error = tostring(value.error or value.message or "")
	end
	if S.open and S.page == "structure" then render() end
end)

-- Navegacion pedida por IPC: `open {"target":"umbriel"}` o `nav {...}`. Abre la
-- pagina y aplica búsqueda/filtro/dominio si vinieron en el pedido.
noctalia.state.watch(NAV_KEY, function(value: any)
	if type(value) ~= "table" then return end
	local page = tostring(value.page or "")
	if page ~= "umbriel" and page ~= "home" and page ~= "structure" then return end
	if page == "home" then
		-- Salir del editor con cambios sin guardar pregunta igual que el boton.
		if S.page == "structure" and S.struct.dirty then
			S.struct.pending = { kind = "home" }
			if S.open then render() end
			return
		end
		S.page = "home"
		S.umb.error = nil
		if S.open then render() end
		return
	end
	if page == "structure" then
		local root = nil
		if type(value.root) == "string" then root = value.root elseif type(value.domain) == "string" then root = value.domain end
		openStructure(root)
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
