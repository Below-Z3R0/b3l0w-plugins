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
check("merge_search: el PR que entra por dos búsquedas acumula ambos scopes",
	prs[1].scopes.created == true and prs[1].scopes.review == true, prs[1].scopes and prs[1].scopes.created)
check("merge_search: la fila nueva arranca con un solo scope",
	prs[2].scopes.created == true and prs[2].scopes.review == nil)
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
check("merge_search: el issue repetido acumula el scope nuevo",
	issues[1].scopes.created == true and issues[1].scopes.assigned == true)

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

-- ── servicio: secuencia e intento (B2 / B5) ──────────────────────────

local NOW = 1000

-- Estado mínimo: el módulo sólo usa S, feedT, metaT, now, cfg* y publish*.
local function nuevo_svc()
	local calls = {}
	local feed = {}
	local S = { feedSeq = 0, lastNotifAt = 0, lastFeedAt = 0, view = { repo = "" } }
	local st = {
		S = S,
		now = function() return NOW end,
		feedT = function() return feed end,
		metaT = function() return { viewer = { login = "" } } end,
		cfgInt = function(_key: string, def: number) return def end,
		cfgString = function(_key: string, def: string) return def end,
		publishFeed = function() end,
		publishStatus = function() end,
	}
	local cli = {
		jsonBin = function(_bin: string, _args: any, cb: any)
			calls[#calls + 1] = cb
		end,
	}
	return feeds.make({ state = st, cli = cli }), S, feed, calls
end

-- B5: una respuesta vieja no pisa el dataset nuevo.
local svc5, S5, feed5, calls5 = nuevo_svc()
svc5.refreshAll()
local corte1 = #calls5
svc5.refreshAll()
check("B5: dos refreshAll avanzan la secuencia", S5.feedSeq == 2, S5.feedSeq)
check("B5: cada refreshAll encola sus callbacks", corte1 > 0 and #calls5 > corte1,
	tostring(corte1) .. "/" .. tostring(#calls5))

calls5[1](nil, "error viejo")
check("B5: el error viejo no se publica", feed5.notificationsError == nil, feed5.notificationsError)

calls5[1]({ { id = "viejo", unread = true } }, nil)
check("B5: la respuesta vieja no pisa el dataset", feed5.notifications == nil, feed5.notifications)

calls5[corte1 + 1]({ { id = "nuevo", unread = true } }, nil)
check("B5: la respuesta nueva sí publica",
	feed5.notifications ~= nil and feed5.notifications[1].id == "nuevo"
		and feed5.unread == 1,
	feed5.notifications and feed5.notifications[1].id)

-- B2: el intento se marca al empezar, también cuando falla.
local svc2, S2, feed2, calls2 = nuevo_svc()
svc2.refreshNotifications()
check("B2: refresh_notifications marca el intento al empezar", S2.lastNotifAt == NOW, S2.lastNotifAt)
calls2[1](nil, "sin scope notifications")
check("B2: el error se publica", feed2.notificationsError == "sin scope notifications")
check("B2: el error no retrocede la marca de intento", S2.lastNotifAt == NOW, S2.lastNotifAt)

-- ── callbacks fuera de orden: nueva primero, vieja después ───────────

local svc_ord, _S_ord, feed_ord, calls_ord = nuevo_svc()
svc_ord.refreshAll()
local corte_ord = #calls_ord
svc_ord.refreshAll()
calls_ord[corte_ord + 1]({ { id = "nueva", unread = true } }, nil)
calls_ord[1]({ { id = "vieja", unread = true } }, nil)
check("B5 inverso: la respuesta vieja no pisa a la nueva",
	feed_ord.notifications ~= nil and #feed_ord.notifications == 1
		and feed_ord.notifications[1].id == "nueva" and feed_ord.unread == 1,
	feed_ord.notifications and feed_ord.notifications[1].id)

-- ── calendario: sin weeks no rompe ───────────────────────────────────

local svc_cal, _S_cal, feed_cal, calls_cal = nuevo_svc()
svc_cal.refreshAll()
-- orden de refreshAll: notifications, prs created, prs review, issues created,
-- issues assigned, contributions (runs y events se saltean sin repo/login).
calls_cal[6]({
	data = { viewer = { contributionsCollection = {
		contributionCalendar = { totalContributions = 42 },
	} } },
}, nil)
check("calendario: sin weeks publica total y weeks vacío",
	feed_cal.calendar ~= nil and feed_cal.calendar.total == 42
		and type(feed_cal.calendar.weeks) == "table" and #feed_cal.calendar.weeks == 0,
	feed_cal.calendar and #feed_cal.calendar.weeks)

calls_cal[6]({ data = { viewer = {} } }, nil)
check("calendario: sin contributionCalendar no publica",
	feed_cal.calendar ~= nil and feed_cal.calendar.total == 42)

-- ── el PR que entra por dos búsquedas ocupa una sola fila ────────────

local prs2, seen2 = {}, {}
feeds.merge_search(prs2, seen2, { row(10, "o/r") }, "created", "pr")
feeds.merge_search(prs2, seen2, { row(10, "o/r") }, "review", "pr")
local filas_10 = 0
for _, pr in ipairs(prs2) do
	if pr.number == 10 then filas_10 += 1 end
end
check("merge_search: mismo PR en created+review deja una fila con ambos scopes",
	#prs2 == 1 and filas_10 == 1 and prs2[1].scopes.created == true
		and prs2[1].scopes.review == true, #prs2)

print("")
print(tostring(passed) .. " ok, " .. tostring(failed) .. " fallidos")
if failed > 0 then
	error(tostring(failed) .. " checks fallidos")
end
