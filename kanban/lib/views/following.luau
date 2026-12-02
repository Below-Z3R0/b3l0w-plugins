--!nonstrict
-- Dashboard: following (eventos públicos del viewer y releases).

local M = {}

local EVENT_KIND = {
	WatchEvent = "stars",
	PushEvent = "pushes",
	IssuesEvent = "issues",
	PullRequestEvent = "pull_requests",
	ReleaseEvent = "releases",
	ForkEvent = "forks",
}

function M.build(C: any): any
	local tokens, selectors = C.tokens, C.selectors
	local anim, format = C.anim, C.format
	local T, S, render, send = C.tr, C.S, C.render, C.send

	local function rowShell(key: string, children: { any }, alpha: number?, onClick: any): any
		local border, borderWidth = tokens.cardBorder(S.hovered == key, false)
		return ui.row({
			key = key,
			gap = tokens.space.lg,
			padding = tokens.pad(),
			radius = tokens.radiusFor(),
			fill = tokens.hoverFill(S.hovered == key, false),
			border = border,
			borderWidth = borderWidth,
			opacity = alpha,
			align = "center",
			onClick = onClick,
			onHover = C.ui.cardHover(key, S, render),
		}, children)
	end

	local function renderFollowing(): any
		local data = C.feed()
		local strip = {}
		for _, filter in ipairs({
			{ id = "all", label = T("filter.all") },
			{ id = "users", label = T("filter.users") },
			{ id = "repositories", label = T("filter.repositories") },
		}) do
			local id = filter.id
			strip[#strip + 1] = ui.button({
				text = filter.label,
				controlSize = tokens.control.sm,
				variant = if S.feedFilter == id then "primary" else "ghost",
				selected = S.feedFilter == id,
				onClick = function()
					S.feedFilter = id
					S.followLimit = 0
					render()
				end,
			})
		end
		strip[#strip + 1] = ui.spacer({ flexGrow = 1 })
		strip[#strip + 1] = ui.label({ text = T("panel.feed_limited"), fontSize = tokens.font.tiny, color = "on_surface_variant" })
		local ignoredUsers = tokens.cfg("following_ignored_users", {})
		local ignoredRepos = tokens.cfg("following_ignored_repositories", {})
		local hideBots = tokens.bool("following_hide_bots", false)
		local includePre = tokens.bool("following_include_prereleases", true)
		local rows = {}
		local maxHeight = tokens.int("following_card_max_height", 260, tokens.follow.MAX_H_MIN, tokens.follow.MAX_H_MAX)
		local rowHeight = tokens.pad() * 2 + tokens.fontScale(tokens.font.label) + tokens.fontScale(tokens.font.tiny) + tokens.int("following_event_spacing", 5, 2, 12)
		local capacity = math.max(tokens.follow.ROW_MIN, math.floor(maxHeight / math.max(1, rowHeight)))
		local limit = math.max(capacity, S.followLimit)
		for index, item in ipairs(selectors.list(data.events)) do
			local kind = EVENT_KIND[tostring(item.type or "")] or "other"
			local keep = tokens.bool("following_show_" .. kind, true) and S.feedFilter ~= "repositories"
			if tokens.bool("following_show_other", true) then
				keep = keep or kind == "other"
			end
			if hideBots and tostring(item.actorType or "") == "Bot" then
				keep = false
			end
			if selectors.ignored(ignoredUsers, tostring(item.actor or "")) or selectors.ignored(ignoredRepos, tostring(item.repo or "")) then
				keep = false
			end
			if keep and #rows < limit then
				local key = "event-" .. tostring(item.id or index)
				local alpha = if S.anim.t < 1 then 0.85 + 0.15 * anim.stagger(index, anim.ease_out(S.anim.t), 0.03) else 1
				local row = rowShell(key, {
					ui.column({ align = "stretch", width = tokens.width.actor, gap = 1 }, {
						ui.label({ text = tostring(item.actor or ""), fontSize = tokens.fontScale(tokens.font.body), fontWeight = "semibold", maxLines = 1 }),
						ui.label({ text = tostring(item.type or ""), fontSize = tokens.fontScale(tokens.font.tiny), color = "on_surface_variant", maxLines = 1 }),
					}),
					ui.label({
						text = selectors.event_text(item, T),
						fontSize = tokens.fontScale(tokens.font.body),
						maxLines = tokens.int("following_content_lines", 2, 1, 5),
						visible = tokens.showSecondary(),
					}),
					ui.label({ text = format.display_time(tostring(item.createdAt or ""), tokens.timeFormat()), fontSize = tokens.fontScale(tokens.font.tiny), color = "on_surface_variant" }),
				}, alpha, function()
					send({ action = "open", url = "https://github.com/" .. tostring(item.repo or "") })
				end)
				rows[#rows + 1] = row
			end
		end
		for _, release in ipairs(selectors.list(data.releases)) do
			if S.feedFilter ~= "users" and (includePre or not release.prerelease) and #rows < limit + 4 then
				local key = "release-" .. tostring(release.url or release.name)
				local row = rowShell(key, {
					ui.glyph({ name = "tag", size = tokens.fontScale(tokens.icon.sm), color = tokens.iconColor(false) }),
					ui.column({ align = "stretch", gap = 1, flexGrow = 1 }, {
						ui.label({ text = tostring(release.repo or ""), fontSize = tokens.fontScale(tokens.font.body), fontWeight = "semibold", maxLines = 1 }),
						ui.label({ text = tostring(release.name or ""), fontSize = tokens.fontScale(tokens.font.tiny), color = "on_surface_variant", maxLines = 1, visible = tokens.showSecondary() }),
					}),
					ui.label({ text = format.display_time(tostring(release.publishedAt or ""), tokens.timeFormat()), fontSize = tokens.fontScale(tokens.font.tiny), color = "on_surface_variant" }),
				}, nil, function()
					send({ action = "open", url = tostring(release.url or "") })
				end)
				rows[#rows + 1] = row
			end
		end
		local children = { ui.row({ gap = tokens.space.sm, align = "center" }, strip) }
		local feedError = C.ui.errorBanner(data.followingError)
		if feedError ~= nil then
			children[#children + 1] = feedError
		end
		if #rows >= limit then
			children[#children + 1] = ui.button({
				text = T("panel.show_more"),
				controlSize = tokens.control.sm,
				variant = "ghost",
				onClick = function()
					S.followLimit = limit + 5
					render()
				end,
			})
		end
		children[#children + 1] = C.ui.scrollList(rows, C.panelSize.innerWidth(S.mode))
		return ui.column({ align = "stretch", flexGrow = 1, gap = 6 }, children)
	end

	return { render = renderFollowing }
end

return M
