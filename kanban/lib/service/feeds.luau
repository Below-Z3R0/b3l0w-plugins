--!nonstrict
-- Feeds: notificaciones, actividad, following y overview.
--
-- Cada dataset publica por su cuenta: la UI muestra notificaciones mientras
-- el calendario todavía está en vuelo.

local gh = require("../github.luau")

local M = {}

-- ── normalizadores ────────────────────────────────────────────────────

-- Deduplica por repositorio+número: las búsquedas de `gh` se solapan (una
-- PR puede salir en "created" y en "review") y sin esto la misma tarjeta
-- aparecía dos veces. La fila conserva todos los scopes por los que entró.
function M.merge_search(target: { any }, seen: { [string]: any }, rows: any, scope: string, kind: string)
	for _, row in ipairs(gh.asList(rows)) do
		if type(row) == "table" then
			local repo = type(row.repository) == "table" and tostring(row.repository.nameWithOwner or "") or ""
			local key = kind .. ":" .. repo .. "#" .. tostring(row.number or "")
			local existing = seen[key]
			if type(existing) == "table" then
				if type(existing.scopes) ~= "table" then
					existing.scopes = {}
				end
				existing.scopes[scope] = true
			else
				local entry = {
					number = tonumber(row.number) or 0,
					title = tostring(row.title or ""),
					state = string.lower(tostring(row.state or "")),
					updatedAt = tostring(row.updatedAt or ""),
					url = tostring(row.url or ""),
					repository = repo,
					kind = kind,
					scope = scope,
					scopes = { [scope] = true },
				}
				seen[key] = entry
				target[#target + 1] = entry
			end
		end
	end
end

-- ── instancia ─────────────────────────────────────────────────────────

local function refresh_notifications(deps, seq): ()
	local state = deps.state
	local S = state.S
	local feed = state.feedT()
	-- Marca de intento al empezar: un error persistente no debe reintentar cada tick.
	S.lastNotifAt = state.now()
	deps.cli.jsonBin("gh", gh.notifications(25), function(rows: any, err: string?)
		if seq ~= S.feedSeq then
			return
		end
		if err then
			feed.notificationsError = err
			state.publishFeed()
			return
		end
		local unread = 0
		local items = {}
		for _, row in ipairs(gh.asList(rows)) do
			if type(row) == "table" then
				if row.unread == true then
					unread += 1
				end
				items[#items + 1] = {
					id = tostring(row.id or ""),
					unread = row.unread == true,
					reason = tostring(row.reason or ""),
					updatedAt = tostring(row.updated_at or ""),
					title = tostring(row.title or ""),
					kind = tostring(row.kind or ""),
					url = tostring(row.url or ""),
					repository = tostring(row.repository or ""),
				}
			end
		end
		feed.notifications = items
		feed.unread = unread
		feed.notificationsError = ""
		S.lastNotifAt = state.now()
		state.publishFeed()
		state.publishStatus()
	end)
end

local function refresh_activity(deps, seq): ()
	local state = deps.state
	local S = state.S
	local feed = state.feedT()
	-- El panel muestra este error: si no se limpia al empezar, un fallo
	-- transitorio deja la pestaña con el cartel para siempre.
	feed.activityError = ""
	local prs = {}
	local seenPr = {}
	local issues = {}
	local seenIssue = {}
	deps.cli.jsonBin("gh", gh.searchPrs("created", 20), function(rows: any, err: string?)
		if seq ~= S.feedSeq then
			return
		end
		if err then
			feed.activityError = err
			state.publishFeed()
			return
		end
		M.merge_search(prs, seenPr, rows, "created", "pr")
		feed.prs = prs
		state.publishFeed()
	end)
	deps.cli.jsonBin("gh", gh.searchPrs("review", 20), function(rows: any, err: string?)
		if seq ~= S.feedSeq then
			return
		end
		if err then
			return
		end
		M.merge_search(prs, seenPr, rows, "review", "pr")
		feed.prs = prs
		state.publishFeed()
	end)
	deps.cli.jsonBin("gh", gh.searchIssues("created", 20), function(rows: any, err: string?)
		if seq ~= S.feedSeq then
			return
		end
		if err then
			feed.activityError = err
			state.publishFeed()
			return
		end
		M.merge_search(issues, seenIssue, rows, "created", "issue")
		feed.issues = issues
		state.publishFeed()
	end)
	deps.cli.jsonBin("gh", gh.searchIssues("assigned", 20), function(rows: any, err: string?)
		if seq ~= S.feedSeq then
			return
		end
		if err then
			return
		end
		M.merge_search(issues, seenIssue, rows, "assigned", "issue")
		feed.issues = issues
		state.publishFeed()
	end)
	if S.view.repo ~= "" then
		deps.cli.jsonBin("gh", gh.runs(S.view.repo, 5), function(rows: any, err: string?)
			if seq ~= S.feedSeq then
				return
			end
			if err then
				return
			end
			local runs = {}
			for _, row in ipairs(gh.asList(rows)) do
				if type(row) == "table" then
					runs[#runs + 1] = {
						id = tostring(row.databaseId or ""),
						name = tostring(row.workflowName or row.name or ""),
						status = tostring(row.status or ""),
						conclusion = tostring(row.conclusion or ""),
						branch = tostring(row.headBranch or ""),
						url = tostring(row.url or ""),
						createdAt = tostring(row.createdAt or ""),
					}
				end
			end
			feed.runs = runs
			state.publishFeed()
		end)
	end
end

local function refresh_following(deps, seq): ()
	local state = deps.state
	local feed = state.feedT()
	local S = state.S
	feed.followingError = ""
	local login = tostring((state.metaT().viewer or {}).login or "")
	if login == "" then
		return
	end
	local limit = state.cfgInt("following_events_per_user", 15, 1, 30)
	deps.cli.jsonBin("gh", gh.events(login, limit), function(rows: any, err: string?)
		if seq ~= S.feedSeq then
			return
		end
		if err then
			feed.followingError = err
			state.publishFeed()
			return
		end
		local events = {}
		for _, row in ipairs(gh.asList(rows)) do
			if type(row) == "table" then
				events[#events + 1] = {
					id = tostring(row.id or ""),
					type = tostring(row.type or ""),
					createdAt = tostring(row.created_at or ""),
					repo = tostring(row.repo or ""),
					actor = tostring(row.actor or ""),
					actorType = tostring(row.actor_type or ""),
					action = tostring(row.action or ""),
					ref = tostring(row.ref or ""),
					refType = tostring(row.ref_type or ""),
					prTitle = tostring(row.pr_title or ""),
					prUrl = tostring(row.pr_url or ""),
					issueTitle = tostring(row.issue_title or ""),
					issueUrl = tostring(row.issue_url or ""),
					releaseName = tostring(row.release_name or row.release_tag or ""),
					releaseUrl = tostring(row.release_url or ""),
					releasePre = row.release_pre == true,
					forkee = tostring(row.forkee or ""),
					forkeeUrl = tostring(row.forkee_url or ""),
					commit = tostring(row.commit or ""),
				}
			end
		end
		feed.events = events
		state.publishFeed()
	end)
	local starLimit = state.cfgInt("starred_repository_limit", 30, 10, 100)
	deps.cli.jsonBin("gh", gh.starredReleases(starLimit), function(payload: any, err: string?)
		if seq ~= S.feedSeq then
			return
		end
		if err then
			return
		end
		local nodes = type(payload) == "table" and type(payload.data) == "table"
			and type(payload.data.viewer) == "table"
			and type(payload.data.viewer.starredRepositories) == "table"
			and payload.data.viewer.starredRepositories.nodes or {}
		local releases = {}
		for _, node in ipairs(gh.asList(nodes)) do
			local list = type(node) == "table" and type(node.releases) == "table" and node.releases.nodes or {}
			for _, rel in ipairs(gh.asList(list)) do
				if type(rel) == "table" then
					releases[#releases + 1] = {
						repo = tostring(node.nameWithOwner or ""),
						name = tostring(rel.name or rel.tagName or ""),
						url = tostring(rel.url or ""),
						publishedAt = tostring(rel.publishedAt or ""),
						prerelease = rel.isPrerelease == true,
					}
				end
			end
		end
		feed.releases = releases
		state.publishFeed()
	end)
end

local function refresh_overview(deps, seq): ()
	local state = deps.state
	local feed = state.feedT()
	local S = state.S
	deps.cli.jsonBin("gh", gh.contributions(), function(payload: any, err: string?)
		if seq ~= S.feedSeq then
			return
		end
		if err then
			return
		end
		local cal = type(payload) == "table" and type(payload.data) == "table"
			and type(payload.data.viewer) == "table"
			and type(payload.data.viewer.contributionsCollection) == "table"
			and type(payload.data.viewer.contributionsCollection.contributionCalendar) == "table"
			and payload.data.viewer.contributionsCollection.contributionCalendar or nil
		if cal == nil then
			return
		end
		local weeks = {}
		for _, week in ipairs(gh.asList(cal.weeks)) do
			local days = {}
			for _, day in ipairs(gh.asList(type(week) == "table" and week.contributionDays or {})) do
				if type(day) == "table" then
					days[#days + 1] = { date = tostring(day.date or ""), count = tonumber(day.contributionCount) or 0 }
				end
			end
			weeks[#weeks + 1] = days
		end
		feed.calendar = { total = tonumber(cal.totalContributions) or 0, weeks = weeks }
		state.publishFeed()
	end)
end

local function refresh_feeds(deps): ()
	local state = deps.state
	local S = state.S
	S.feedSeq += 1
	local seq = S.feedSeq
	S.lastFeedAt = state.now()
	state.publishFeed()
	-- Cada dataset publica por su cuenta: la UI muestra notificaciones mientras
	-- el calendario todavía está en vuelo.
	refresh_notifications(deps, seq)
	refresh_activity(deps, seq)
	refresh_following(deps, seq)
	refresh_overview(deps, seq)
end

function M.make(deps): any
	local S = deps.state.S
	return {
		refreshAll = function(): ()
			refresh_feeds(deps)
		end,
		refreshNotifications = function(): ()
			refresh_notifications(deps, S.feedSeq)
		end,
	}
end

return M
