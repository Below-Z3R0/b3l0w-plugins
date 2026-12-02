-- Spec de lib/service/feeds.luau: deduplicación de búsquedas.
-- El runner lo inlinea después de feeds.luau y github.luau.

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

local function row(number: number, repo: string, state: string?)
	return {
		number = number,
		title = "t" .. tostring(number),
		state = state or "OPEN",
		updatedAt = "2026-01-0" .. tostring(number),
		url = "https://gh/" .. repo .. "/" .. tostring(number),
		repository = { nameWithOwner = repo },
	}
end

-- ── PRs: created y review se solapan ─────────────────────────────────

local prs = {}
local seen_pr = {}
feeds.merge_search(prs, seen_pr, { row(10, "o/r"), row(11, "o/r") }, "created", "pr")
feeds.merge_search(prs, seen_pr, { row(10, "o/r"), row(12, "o/x") }, "review", "pr")

check("merge_search: deduplica por kind+repo+número", #prs == 3, #prs)
check("merge_search: el PR repetido conserva el primer scope", prs[1].number == 10 and prs[1].scope == "created", prs[1].scope)
check("merge_search: el repo distinto sí entra", prs[3].number == 12 and prs[3].repository == "o/x", prs[3].repository)
check("merge_search: guarda el scope de cada fila", prs[2].scope == "created" and prs[3].scope == "review")
check("merge_search: normaliza el estado a minúsculas", prs[1].state == "open", prs[1].state)
check("merge_search: copia título, url y updatedAt",
	prs[2].title == "t11" and prs[2].url == "https://gh/o/r/11" and prs[2].updatedAt == "2026-01-011")

-- ── issues: mismo número que un PR, otro kind ────────────────────────

local issues = {}
local seen_issue = {}
feeds.merge_search(issues, seen_issue, { row(10, "o/r", "CLOSED") }, "created", "issue")
feeds.merge_search(issues, seen_issue, { row(10, "o/r") }, "assigned", "issue")

check("merge_search: issue con el número de un PR es otra fila", #issues == 1, #issues)
check("merge_search: kind issue no comparte el seen de pr",
	issues[1].kind == "issue" and issues[1].scope == "created")

-- ── bordes ───────────────────────────────────────────────────────────

local vacio = {}
local seen = {}
feeds.merge_search(vacio, seen, nil, "created", "pr")
check("merge_search: nil no agrega nada ni rompe", #vacio == 0)

local existente = { { number = 99, scope = "assigned" } }
feeds.merge_search(existente, {}, { row(1, "o/r") }, "created", "pr")
check("merge_search: respeta lo ya acumulado", #existente == 2 and existente[1].number == 99, #existente)

local sin_repo = {}
feeds.merge_search(sin_repo, {}, { { number = 5, title = "x" } }, "created", "pr")
check("merge_search: fila sin repository usa repo vacío", sin_repo[1].repository == "", sin_repo[1].repository)

print("")
print(tostring(passed) .. " ok, " .. tostring(failed) .. " fallidos")
if failed > 0 then
	error(tostring(failed) .. " checks fallidos")
end
