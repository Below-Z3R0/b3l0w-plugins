-- Pantalla completa contra un host stub: raíz sin medidas, 6 tabs, modo,
-- labels, pantallas repos/create, teclado, wrappers y una sola animación.

local screen = mod_screen

local passed, failed = 0, 0

local function check(label: string, ok: boolean, detail: any)
	if ok then
		passed += 1
		print("ok   " .. label)
	else
		failed += 1
		print("FAIL " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or ""))
	end
end

local function zones()
	local out = {}
	walk(captured.tree, function(node)
		if type(node.props.key) == "string" and string.sub(node.props.key, 1, 5) == "zone-" then
			out[#out + 1] = node
		end
	end)
	return out
end

local function clickKey(key: string): boolean
	local node = find_key(captured.tree, key)
	if node == nil or node.props.onClick == nil then
		return false
	end
	node.props.onClick()
	return true
end

local function countKeys(prefix: string): number
	local total = 0
	walk(captured.tree, function(node)
		if type(node.props.key) == "string" and string.sub(node.props.key, 1, #prefix) == prefix then
			total += 1
		end
	end)
	return total
end

values["b3l0w_kanban_status"] = { repo = "Below-Z3R0/b3l0w", login = "Below-Z3R0", source = "issues", unread = 2, cards = 1, auth = "ok" }
values["b3l0w_kanban_board"] = {
	columns = {
		{
			id = "open", name = "Open", state = "open",
			cards = { { id = 1, number = 1, title = "uno", labels = { { name = "feat", color = "00ff00" } } } },
		},
		{ id = "closed", name = "Closed", state = "closed", cards = {} },
	},
	total = 1,
}
values["b3l0w_kanban_meta"] = { viewer = { login = "Below-Z3R0", name = "Below" }, repos = {}, projects = {} }
values["b3l0w_kanban_feed"] = {
	notifications = { { id = "1", title = "hola", unread = true, reason = "mention" } },
	prs = {}, issues = {}, runs = {}, events = {}, releases = {},
}

screen.open(nil, "compact")

check("raíz: es una column", captured.tree.__name == "column", captured.tree.__name)
check("raíz: sin padding y gap 8", captured.tree.props.padding == nil and captured.tree.props.gap == 8, captured.tree.props.gap)
check("raíz: sin width", captured.tree.props.width == nil, captured.tree.props.width)
check("raíz: sin height", captured.tree.props.height == nil, captured.tree.props.height)
check("raíz: sin fill", captured.tree.props.fill == nil, captured.tree.props.fill)

local textos = collect_texts(captured.tree)
check("tablero: cabecera", string.find(textos, "panel.title", 1, true) ~= nil and find_key(captured.tree, "kanban-search") ~= nil)
check("tablero: tarjeta y columna", string.find(textos, "uno", 1, true) ~= nil and string.find(textos, "board.open", 1, true) ~= nil)
check("tablero: 2 columnas", #zones() == 2, #zones())
check("tablero: columnas de compacto", zones()[1].props.width == 426, zones()[1].props.width)
check("tablero: alto fijo del cuerpo", zones()[1].props.height ~= nil and zones()[1].props.height < 640, zones()[1].props.height)
check("tablero: scroll por columna", find_key(captured.tree, "col-open").props.height ~= nil)
check("tablero: dropZone acepta card", zones()[1].props.accepts[1] == "card")
check("tablero: la tarjeta arrastra", find_key(captured.tree, "drag-1").props.dragType == "card" and find_key(captured.tree, "drag-1").props.payload == "1")
check("tablero: select de respaldo", find_key(captured.tree, "move-1") ~= nil)
check("footer: conteo y estado gh", string.find(collect_texts(captured.tree), "footer.cards", 1, true) ~= nil and string.find(collect_texts(captured.tree), "footer.gh_ok", 1, true) ~= nil)

screen.open(nil, "float")
check("flotante: columnas de 1300", zones()[1].props.width == 636, zones()[1].props.width)
check("flotante: tabs con texto", find_text(captured.tree, "panel.board") ~= nil)
screen.open(nil, nil)
check("open sin modo conserva el flotante", zones()[1].props.width == 636, zones()[1].props.width)
screen.open(nil, "compact")
check("compacto vuelve a 880", zones()[1].props.width == 426, zones()[1].props.width)
check("compacto: tabs sólo glifo", find_text(captured.tree, "panel.board") == nil)

check("overview: se abre", clickKey("tab-overview") and string.find(collect_texts(captured.tree), "panel.contributions", 1, true) ~= nil)
check("overview: heatmap sin datos avisa", string.find(collect_texts(captured.tree), "status.preparing_calendar", 1, true) ~= nil)
check("notificaciones: se abre", clickKey("tab-notifications") and find_key(captured.tree, "mark-all") ~= nil)
check("notificaciones: fila visible", string.find(collect_texts(captured.tree), "hola", 1, true) ~= nil)
check("notificaciones: segmented ghost, no primary", find_key(captured.tree, "notif-filter-unread").props.variant == "ghost" and find_key(captured.tree, "notif-filter-unread").props.selected == true)
check("actividad: se abre", clickKey("tab-activity") and string.find(collect_texts(captured.tree), "panel.pull_requests", 1, true) ~= nil)
check("feed: se abre", clickKey("tab-following") and find_key(captured.tree, "feed-filter-all") ~= nil)
check("repositorios: se abre", clickKey("tab-repositories") and string.find(collect_texts(captured.tree), "panel.repos_hint", 1, true) ~= nil)
check("tablero: vuelve", clickKey("tab-board") and find_key(captured.tree, "kanban-search") ~= nil)

local labelSelect = find_key(captured.tree, "kanban-label")
check("filtros: select de label presente", labelSelect ~= nil)
labelSelect.props.onChange(1)
check("tablero: un label que sí existe se conserva", find_key(captured.tree, "kanban-label").props.selectedIndex == 1, find_key(captured.tree, "kanban-label").props.selectedIndex)
values["b3l0w_kanban_board"] = {
	columns = {
		{ id = "open", name = "Open", state = "open", cards = { { id = 2, number = 2, title = "dos", labels = { { name = "bug", color = "ff0000" } } } } },
	},
	total = 1,
}
fire("b3l0w_kanban_board", values["b3l0w_kanban_board"])
check("tablero: un label que ya no existe se resetea a 'all'", find_key(captured.tree, "kanban-label").props.selectedIndex == 0, find_key(captured.tree, "kanban-label").props.selectedIndex)

-- ── F1: listas largas paginadas, sin empujar el pie ─────────────────
local many = {}
for index = 1, 30 do
	many[index] = { id = tostring(index), title = "n" .. index, unread = true, reason = "mention" }
end
values["b3l0w_kanban_feed"].notifications = many
fire("b3l0w_kanban_feed", values["b3l0w_kanban_feed"])
clickKey("tab-notifications")
check("F1: 30 notificaciones se paginan", find_key(captured.tree, "list-next") ~= nil and countKeys("notif-") < 30, countKeys("notif-"))
clickKey("tab-board")
local manyCards = {}
for index = 1, 30 do
	manyCards[index] = { id = 100 + index, number = index, title = "card " .. index }
end
values["b3l0w_kanban_board"] = {
	columns = { { id = "open", name = "Open", state = "open", cards = manyCards } },
	total = 30,
}
fire("b3l0w_kanban_board", values["b3l0w_kanban_board"])
check("F1: la columna corta por alto y avisa", string.find(collect_texts(captured.tree), "board.more", 1, true) ~= nil and countKeys("card-") < 30, countKeys("card-"))

-- ── pantallas repos y create (F5) ───────────────────────────────────
check("repos: el botón de repo abre el picker", clickKey("header-repo") and find_key(captured.tree, "repo-scroll") ~= nil)
check("repos: búsqueda y fuentes", find_key(captured.tree, "repo-search") ~= nil and string.find(collect_texts(captured.tree), "panel.source_issues", 1, true) ~= nil)
check("repos: estado vacío visible", string.find(collect_texts(captured.tree), "status.no_repo", 1, true) ~= nil)
check("repos: volver al tablero", clickKey("tab-board") and find_key(captured.tree, "kanban-search") ~= nil)
check("create: el toolbar abre el formulario", clickKey("kanban-create") and find_key(captured.tree, "create-title") ~= nil)
check("create: submit deshabilitado sin título", find_key(captured.tree, "create-submit").props.enabled == false)
find_key(captured.tree, "create-title").props.onChange("nuevo")
check("create: submit habilitado con título", find_key(captured.tree, "create-submit").props.enabled == true)
clickKey("create-submit")
check("create: publica la acción", type(values["b3l0w_kanban_request"]) == "table" and values["b3l0w_kanban_request"].action == "create")
clickKey("tab-board")

-- ── teclado y paginación de columnas ────────────────────────────────
screen.key("Right", true)
check("teclado: Right cambia de tab", string.find(collect_texts(captured.tree), "panel.contributions", 1, true) ~= nil)
screen.key("Left", true)
check("teclado: Left vuelve al tablero", find_key(captured.tree, "kanban-search") ~= nil)

local columns5 = {}
for index = 1, 5 do
	columns5[index] = { id = "c" .. index, name = "Col" .. index, state = "open", cards = {} }
end
values["b3l0w_kanban_board"] = { columns = columns5, total = 0 }
fire("b3l0w_kanban_board", values["b3l0w_kanban_board"])
check("paginación: entran 3 de 5", #zones() == 3, #zones())
check("paginación: pager visible", find_key(captured.tree, "pager-next") ~= nil)
clickKey("pager-next")
check("paginación: página 2 muestra las últimas", zones()[1].props.key == "zone-c4" and #zones() == 2, zones()[1].props.key)
screen.key("Prior", true)
check("paginación: Prior vuelve a la página 1", zones()[1].props.key == "zone-c1", zones()[1].props.key)

-- ── F7: el pitch medido decide cuántas filas entran ─────────────────
-- El host dibuja 66 px por fila (tarjeta 58 + gap 8). Con la estimación
-- anterior (63 px) el flotante metía una fila de más y la última se
-- superponía con el pie.
local function countNotifRows(): number
	local total = 0
	walk(captured.tree, function(node)
		local key = node.props.key
		if type(key) == "string" and string.sub(key, 1, 6) == "notif-" and string.sub(key, 1, 13) ~= "notif-filter-" then
			total += 1
		end
	end)
	return total
end

local diez = {}
for index = 1, 10 do
	diez[index] = { id = tostring(index), title = "n" .. index, unread = true, reason = "mention" }
end
values["b3l0w_kanban_feed"].notifications = diez
fire("b3l0w_kanban_feed", values["b3l0w_kanban_feed"])
screen.open(nil, "float")
clickKey("tab-notifications")
check("F7: el pitch medido de la fila son 66 px", mod_tokens.listPitch() == 66, mod_tokens.listPitch())
check("F7: el flotante renderiza 9 de 10 filas", countNotifRows() == 9, countNotifRows())
check("F7: la fila 10 no está en la página 1", find_key(captured.tree, "notif-10") == nil)
check("F7: el pager ofrece la página 2", find_key(captured.tree, "list-next") ~= nil)
clickKey("list-next")
check("F7: la página 2 trae la fila 10", find_key(captured.tree, "notif-10") ~= nil and countNotifRows() == 1, countNotifRows())
screen.open(nil, "compact")
clickKey("tab-notifications")
check("F7: el compacto sigue con 6 filas", countNotifRows() == 6, countNotifRows())
check("F7: el compacto también pagina", find_key(captured.tree, "notif-10") == nil and find_key(captured.tree, "list-next") ~= nil)

-- ── animaciones: una sola fuente (F2) ──────────────────────────────
-- F4: `animations` es el canónico; `appearance_animations` (borrado del
-- manifiesto) queda como fallback para las configs viejas.
CONFIG.appearance_animations = false
CONFIG.animations = true
check("F4: animations (canónico) manda", mod_prefs.animations() == true)
CONFIG.animations = nil
CONFIG.appearance_animations = false
check("F4: sin el canónico cae al ajuste viejo", mod_prefs.animations() == false)
CONFIG.appearance_animations = true
CONFIG.animations = false
check("F4: animations=false gana sobre el ajuste viejo", mod_prefs.animations() == false)

CONFIG.appearance_animations = false
CONFIG.animations = false
values["b3l0w_kanban_feed"].prs = {
	{ number = 9, title = "pr", state = "open", scope = "created", url = "https://x" },
}
fire("b3l0w_kanban_feed", values["b3l0w_kanban_feed"])
screen.open(nil, "compact")
clickKey("tab-activity")
clickKey("activity-tab-prs")
local activityRow = nil
walk(captured.tree, function(node)
	if type(node.props.key) == "string" and string.sub(node.props.key, 1, 9) == "activity-" and string.sub(node.props.key, 1, 13) ~= "activity-tab-" and string.sub(node.props.key, 1, 16) ~= "activity-filter-" then
		activityRow = node
	end
end)
check("F2: con animations=false la fila no queda translúcida", activityRow ~= nil and activityRow.props.opacity == 1, activityRow ~= nil and activityRow.props.opacity or "sin fila")

-- ── F4: refresh de notificaciones al abrir ──────────────────────────
-- `notification_refresh_on_open` publica la acción nueva al abrir el panel.
screen.open(nil, "compact")
check("F4: al abrir se pide el refresh de notificaciones",
	values["b3l0w_kanban_request"] ~= nil
		and values["b3l0w_kanban_request"].action == "refresh_notifications",
	values["b3l0w_kanban_request"] and values["b3l0w_kanban_request"].action)
CONFIG.notification_refresh_on_open = false
screen.open(nil, "compact")
check("F4: con el setting apagado no se pide el refresh",
	values["b3l0w_kanban_request"] == nil
		or values["b3l0w_kanban_request"].action ~= "refresh_notifications",
	values["b3l0w_kanban_request"] and values["b3l0w_kanban_request"].action)
CONFIG.notification_refresh_on_open = nil

-- ── F4: chips de repos gated por los settings ───────────────────────
-- El JSON de repos ahora trae lenguaje y stats: la vista los dibuja
-- sólo si el setting lo pide.
values["b3l0w_kanban_meta"] = {
	viewer = { login = "Below-Z3R0", name = "Below" },
	repos = {
		{
			nameWithOwner = "Below-Z3R0/kanban",
			primaryLanguage = { name = "Luau" },
			stargazerCount = 12,
			forkCount = 3,
			updatedAt = "2026-01-01T00:00:00Z",
		},
	},
	projects = {},
}
fire("b3l0w_kanban_meta", values["b3l0w_kanban_meta"])
clickKey("tab-repositories")
local textos_repo = collect_texts(captured.tree)
check("F4: el chip de lenguaje se dibuja con el dato",
	string.find(textos_repo, "Luau", 1, true) ~= nil, textos_repo)
check("F4: el chip de stars se dibuja con el dato",
	string.find(textos_repo, "★ 12", 1, true) ~= nil, textos_repo)
check("F4: el chip de forks se dibuja con el dato",
	string.find(textos_repo, "⑂ 3", 1, true) ~= nil, textos_repo)

CONFIG.repositories_show_language = false
fire("b3l0w_kanban_meta", values["b3l0w_kanban_meta"])
clickKey("tab-repositories")
textos_repo = collect_texts(captured.tree)
check("F4: sin language no se dibuja el chip de lenguaje",
	string.find(textos_repo, "Luau", 1, true) == nil, textos_repo)
check("F4: sin language los stats siguen",
	string.find(textos_repo, "★ 12", 1, true) ~= nil, textos_repo)

CONFIG.repositories_show_stats = false
fire("b3l0w_kanban_meta", values["b3l0w_kanban_meta"])
clickKey("tab-repositories")
textos_repo = collect_texts(captured.tree)
check("F4: sin stats no se dibujan los chips de stats",
	string.find(textos_repo, "★ 12", 1, true) == nil
		and string.find(textos_repo, "⑂ 3", 1, true) == nil, textos_repo)
CONFIG.repositories_show_language = nil
CONFIG.repositories_show_stats = nil

-- ── wrappers (F5) ───────────────────────────────────────────────────
check("wrappers: onOpen", type(onOpen) == "function")
check("wrappers: onClose", type(onClose) == "function")
check("wrappers: onConfigChanged", type(onConfigChanged) == "function")
check("wrappers: onFrameTick", type(onFrameTick) == "function")
check("wrappers: onKey", type(onKey) == "function")
onOpen(nil)
check("wrappers: el flotante monta 4 columnas", #zones() == 4, #zones())
onKey("Right", true)
check("wrappers: onKey llega al núcleo", string.find(collect_texts(captured.tree), "panel.contributions", 1, true) ~= nil)
local antesClose = renders.n
onClose()
fire("b3l0w_kanban_status", { repo = "x" })
check("wrappers: onClose frena los watchers", renders.n == antesClose, renders.n - antesClose)

check("traza: el panel loguea el conteo de datasets", #LOG > 0 and string.find(LOG[#LOG], "| notif=", 1, true) ~= nil, LOG[#LOG])
check("núcleo sin callbacks globales", mod_screen.onOpen == nil and mod_screen.onClose == nil and mod_screen.render == nil)

print("")
print(tostring(passed) .. " ok, " .. tostring(failed) .. " fallidos")
if failed > 0 then
	error(tostring(failed) .. " checks fallidos")
end
