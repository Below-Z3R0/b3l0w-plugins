-- Spec de lib/service/board.luau: normalizadores puros del tablero.
-- El runner lo inlinea después de board.luau y github.luau.

local passed, failed = 0, 0

local function check(label: string, ok: boolean, detail: any)
	if ok then
		passed += 1
		print("ok   " .. label)
	else
		failed += 1
		print("FAIL " .. label .. (detail ~= nil and (" -> " .. tostring(detail)) or ""))
	end
end

-- ── issues_board ─────────────────────────────────────────────────────

local items = {
	{
		number = 3, title = "vieja", state = "open", url = "https://x/3",
		updatedAt = "2026-01-01T00:00:00Z",
		author = { login = "ana" },
		labels = { { name = "bug", color = "ff0000" }, { name = "ui", color = "00ff00" } },
		assignees = { { login = "bob" }, "carol" },
	},
	{ number = 1, title = "nueva", state = "open", updatedAt = "2026-03-01T00:00:00Z" },
	{ number = 2, title = "cerrada", state = "CLOSED", updatedAt = "2026-02-01T00:00:00Z" },
}

local ib = board.issues_board(items, "o/r", 1000)

check("issues_board: total cuenta todas", ib.total == 3, ib.total)
check("issues_board: repo y at salen por parámetro", ib.repo == "o/r" and ib.at == 1000, tostring(ib.repo))
check("issues_board: source issues", ib.source == "issues", ib.source)
check("issues_board: columnas open y closed",
	#ib.columns == 2 and ib.columns[1].id == "open" and ib.columns[2].id == "closed")
check("issues_board: separa abiertas de cerradas",
	#ib.columns[1].cards == 2 and #ib.columns[2].cards == 1,
	tostring(#ib.columns[1].cards) .. "/" .. tostring(#ib.columns[2].cards))
check("issues_board: ordena por updatedAt descendente",
	ib.columns[1].cards[1].number == 1 and ib.columns[1].cards[2].number == 3,
	tostring(ib.columns[1].cards[1].number) .. "," .. tostring(ib.columns[1].cards[2].number))
check("issues_board: state en minúsculas", ib.columns[2].cards[1].state == "closed", ib.columns[2].cards[1].state)
check("issues_board: labels con name y color",
	#ib.columns[1].cards[2].labels == 2 and ib.columns[1].cards[2].labels[1].color == "ff0000")
check("issues_board: assignees acepta tabla y string",
	ib.columns[1].cards[2].assignees[1] == "bob" and ib.columns[1].cards[2].assignees[2] == "carol")
check("issues_board: author.login", ib.columns[1].cards[2].author == "ana", ib.columns[1].cards[2].author)
check("issues_board: itemId vacío en issues", ib.columns[1].cards[1].itemId == "")
check("issues_board: nil no rompe", board.issues_board(nil, "o/r", 0).total == 0)

-- ── project_board ────────────────────────────────────────────────────

local fields = {
	fields = {
		{ name = "Título", id = "F_title" },
		{
			name = "Status", id = "F_status",
			options = {
				{ name = "Backlog", id = "opt1" },
				{ name = "Doing", id = "opt2" },
				{ name = "Done", id = "opt3" },
			},
		},
	},
}

local project_items = {
	items = {
		{
			id = "PVTI_1", status = "Doing", updatedAt = "2026-01-02",
			content = {
				number = 10, title = "a", url = "u10", state = "OPEN", type = "Issue",
				labels = { { name = "x", color = "1" } },
				assignees = { { login = "bob" } },
			},
		},
		{ id = "PVTI_2", updatedAt = "2026-01-03", content = { number = 11, title = "b" } },
	},
}

local pb = board.project_board(fields, project_items, {
	repo = "o/r", project = 7, owner = "o", at = 5, statusField = "Status",
})

check("project_board: source project", pb.source == "project", pb.source)
check("project_board: fieldId del campo Status", pb.fieldId == "F_status", pb.fieldId)
check("project_board: options nombre -> id", pb.options.Doing == "opt2" and pb.options.Done == "opt3")
check("project_board: una columna por opción más No status",
	#pb.columns == 4, #pb.columns)
check("project_board: columnas en orden de opciones",
	pb.columns[1].name == "Backlog" and pb.columns[2].name == "Doing" and pb.columns[3].name == "Done")
check("project_board: total de items", pb.total == 2, pb.total)
check("project_board: item con status va a su columna",
	#pb.columns[2].cards == 1 and pb.columns[2].cards[1].number == 10)
check("project_board: item sin status va a No status",
	pb.columns[4].name == "No status" and pb.columns[4].cards[1].number == 11, pb.columns[4].name)
check("project_board: normaliza el item",
	pb.columns[2].cards[1].kind == "Issue"
		and pb.columns[2].cards[1].state == "open"
		and pb.columns[2].cards[1].itemId == "PVTI_1"
		and pb.columns[2].cards[1].assignees[1] == "bob")
check("project_board: projectId lo llena el service", pb.projectId == "", tostring(pb.projectId))
check("project_board: project/owner/at por opts",
	pb.project == 7 and pb.owner == "o" and pb.at == 5)

local sin_status = board.project_board(
	{ fields = { { name = "Tipo", id = "F_tipo", options = { { name = "Bug", id = "b1" } } } } },
	{ items = {} },
	{ repo = "o/r", project = 1, owner = "o", at = 0, statusField = "Status" }
)
check("project_board: cae al primer campo con opciones", sin_status.fieldId == "F_tipo", sin_status.fieldId)
check("project_board: proyecto sin items publica la columna del campo",
	sin_status.total == 0 and #sin_status.columns == 1 and sin_status.columns[1].name == "Bug")

local estado = board.project_board(
	{
		fields = {
			{ name = "Status", id = "F_status" },
			{
				name = "Estado", id = "F_estado",
				options = {
					{ name = "Backlog", id = "e1" },
					{ name = "In progress", id = "e2" },
					{ name = "Done", id = "e3" },
				},
			},
		},
	},
	{
		items = {
			{ id = "PVTI_9", estado = "In progress", updatedAt = "2026-01-01", content = { number = 20, title = "x" } },
		},
	},
	{ repo = "o/r", project = 1, owner = "o", at = 0, statusField = "Estado" }
)
check("project_board: respeta board_status_field", estado.fieldId == "F_estado", estado.fieldId)
check("project_board: la tarjeta del campo custom cae en su columna",
	estado.columns[2].name == "In progress" and #estado.columns[2].cards == 1
		and estado.columns[2].cards[1].number == 20,
	estado.columns[2].name)
check("project_board: el campo custom no manda todo a No status",
	#estado.columns[#estado.columns].cards == 0, estado.columns[#estado.columns].name)

local sin_clave = board.project_board(
	{ fields = { { name = "Estado", id = "F_estado", options = { { name = "Hecho", id = "h1" } } } } },
	{ items = { { id = "PVTI_10", content = { number = 21, title = "y" } } } },
	{ repo = "o/r", project = 1, owner = "o", at = 0, statusField = "Estado" }
)
check("project_board: sin la clave camelCase cae en los fallbacks",
	#sin_clave.columns[#sin_clave.columns].cards == 1 and sin_clave.columns[#sin_clave.columns].name == "No status",
	sin_clave.columns[#sin_clave.columns].name)

-- ── sort_cards / listas ──────────────────────────────────────────────

local cards = { { updatedAt = "1" }, { updatedAt = "3" }, { updatedAt = "2" } }
check("sort_cards: más reciente primero",
	board.sort_cards(cards)[1].updatedAt == "3" and board.sort_cards(cards)[3].updatedAt == "1")

local labels = board.labelList({ { name = "a", color = "1" }, "suelta", { color = "2" } })
check("labelList: descarta lo que no es tabla",
	#labels == 2 and labels[1].name == "a" and labels[2].name == "", #labels)
check("loginList: acepta strings y tablas",
	#board.loginList({ { login = "a" }, "b" }) == 2 and board.loginList(nil)[1] == nil)
check("labelList: nil devuelve vacío", #board.labelList(nil) == 0)

print("")
print(tostring(passed) .. " ok, " .. tostring(failed) .. " fallidos")
if failed > 0 then
	error(tostring(failed) .. " checks fallidos")
end
