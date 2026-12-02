-- Pantalla completa contra un host stub: raíz sin medidas, 6 tabs, modo y labels.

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

local function columns()
	local out = {}
	walk(captured.tree, function(node)
		if type(node.props.key) == "string" and string.sub(node.props.key, 1, 7) == "column-" then
			out[#out + 1] = node
		end
	end)
	return out
end

values["b3l0w_kanban_status"] = { repo = "Below-Z3R0/b3l0w", login = "Below-Z3R0", source = "issues", unread = 0, cards = 3 }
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
check("raíz: padding 6 y gap 4", captured.tree.props.padding == 6 and captured.tree.props.gap == 4)
check("raíz: sin width", captured.tree.props.width == nil, captured.tree.props.width)
check("raíz: sin height", captured.tree.props.height == nil, captured.tree.props.height)
check("raíz: sin fill", captured.tree.props.fill == nil, captured.tree.props.fill)

local textos = collect_texts(captured.tree)
check("tablero: cabecera", string.find(textos, "panel.title", 1, true) ~= nil and find_key(captured.tree, "kanban-search") ~= nil)
check("tablero: tarjeta y columna", string.find(textos, "uno", 1, true) ~= nil and string.find(textos, "board.open", 1, true) ~= nil)
check("tablero: 2 columnas", #columns() == 2, #columns())
check("tablero: columnas de compacto", columns()[1].props.width == 426, columns()[1].props.width)

screen.open(nil, "float")
check("flotante: columnas de 1300", columns()[1].props.width == 636, columns()[1].props.width)
screen.open(nil, nil)
check("open sin modo conserva el flotante", columns()[1].props.width == 636, columns()[1].props.width)
screen.open(nil, "compact")
check("compacto vuelve a 880", columns()[1].props.width == 426, columns()[1].props.width)

local function click(text: string): boolean
	local node = find_text(captured.tree, text)
	if node == nil or node.props.onClick == nil then
		return false
	end
	node.props.onClick()
	return true
end

check("overview: se abre", click("panel.overview") and string.find(collect_texts(captured.tree), "panel.contributions", 1, true) ~= nil)
check("overview: heatmap sin datos avisa", string.find(collect_texts(captured.tree), "status.preparing_calendar", 1, true) ~= nil)
check("notificaciones: se abre", click("panel.notifications") and string.find(collect_texts(captured.tree), "panel.mark_all_read", 1, true) ~= nil)
check("notificaciones: fila visible", string.find(collect_texts(captured.tree), "hola", 1, true) ~= nil)
check("actividad: se abre", click("panel.activity") and string.find(collect_texts(captured.tree), "panel.pull_requests", 1, true) ~= nil)
check("following: se abre", click("panel.feed") and string.find(collect_texts(captured.tree), "panel.feed_limited", 1, true) ~= nil)
check("repositorios: se abre", click("panel.repositories") and string.find(collect_texts(captured.tree), "panel.repos_hint", 1, true) ~= nil)
check("tablero: vuelve", click("panel.board") and find_key(captured.tree, "kanban-search") ~= nil)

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

check("traza: el panel loguea el conteo de datasets", #LOG > 0 and string.find(LOG[#LOG], "| notif=", 1, true) ~= nil, LOG[#LOG])
check("núcleo sin render global", render == nil)
check("núcleo sin onFrameTick global", onFrameTick == nil)

local antes = renders.n
screen.close()
fire("b3l0w_kanban_status", { repo = "x" })
check("panel cerrado: los watchers no renderizan", renders.n == antes, renders.n - antes)

print("")
print(tostring(passed) .. " ok, " .. tostring(failed) .. " fallidos")
if failed > 0 then
	error(tostring(failed) .. " checks fallidos")
end
