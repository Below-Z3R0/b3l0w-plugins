--!nonstrict
-- Cabecera, pestañas y barra de filtros del tablero.
-- `build(C)` recibe el contexto de la pantalla y devuelve las funciones.

local M = {}

local TABS = {
	{ id = "board", key = "panel.board", glyph = "layout-kanban", setting = "show_board" },
	{ id = "overview", key = "panel.overview", glyph = "layout-dashboard", setting = "show_overview" },
	{ id = "notifications", key = "panel.notifications", glyph = "bell", setting = "show_notifications" },
	{ id = "activity", key = "panel.activity", glyph = "git-pull-request", setting = "show_activity" },
	{ id = "following", key = "panel.feed", glyph = "rss", setting = "show_following" },
	{ id = "repositories", key = "panel.repositories", glyph = "folder-code", setting = "show_repositories" },
}

local ASSIGNEE_OPTIONS = { "all", "mine", "unassigned" }

function M.build(C: any): any
	local theme, tokens, selectors = C.theme, C.tokens, C.selectors
	local T, S, render, send = C.tr, C.S, C.render, C.send

	local function enabledTabs(): { any }
		local out = {}
		for _, tab in ipairs(TABS) do
			if tokens.bool(tab.setting, true) then
				out[#out + 1] = tab
			end
		end
		return out
	end

	local function header(): any
		local st = C.status()
		local busy = st.busy == true
		local repoName = tostring(st.repo or "")
		if repoName == "" then
			repoName = T("panel.pick_repo")
		end
		return ui.row({ gap = 7, align = "center", paddingH = tokens.space.sm }, {
			ui.glyph({ name = tokens.glyphName(), size = tokens.icon.lg, color = "primary" }),
			ui.label({ text = T("panel.title"), fontSize = tokens.font.title, fontWeight = "bold", maxLines = 1 }),
			ui.button({
				text = repoName,
				glyph = "folder-code",
				controlSize = tokens.control.sm,
				variant = "ghost",
				tooltip = T("panel.pick_repo"),
				onClick = function()
					S.screen = "repos"
					S.anim.t = if C.prefs.animations() then 0 else 1
					render()
				end,
			}),
			C.ui.chip(
				if tostring(st.source or "issues") == "project" then T("panel.source_project") else T("panel.source_issues"),
				"on_surface_variant",
				"surface_container/0.55"
			),
			ui.spacer({ flexGrow = 1 }),
			ui.label({
				text = T("panel.refreshing"),
				fontSize = tokens.font.tiny,
				color = theme.warn(),
				visible = busy,
			}),
			ui.row({
				gap = tokens.space.xs,
				align = "center",
				paddingH = 5,
				paddingV = 1,
				radius = tokens.radius.sm,
				fill = "primary/0.16",
				visible = (tonumber(st.unread) or 0) > 0,
				tooltip = T("panel.unread"),
			}, {
				C.ui.dot("primary", tokens.labelChip.dot),
				ui.label({ text = tostring(tonumber(st.unread) or 0), fontSize = tokens.font.tiny, color = "primary" }),
			}),
			ui.button({
				glyph = "plus",
				controlSize = tokens.control.sm,
				variant = "ghost",
				tooltip = T("panel.create_title"),
				onClick = function()
					S.screen = "create"
					S.form = { title = "", body = "", labels = tostring(tokens.cfg("create_default_labels", "")) }
					render()
				end,
			}),
			ui.button({
				glyph = "refresh",
				controlSize = tokens.control.sm,
				variant = "ghost",
				tooltip = T("panel.refresh"),
				onClick = function()
					send({ action = "refresh" })
				end,
			}),
			ui.button({
				glyph = "settings",
				controlSize = tokens.control.sm,
				variant = "ghost",
				tooltip = T("panel.settings"),
				onClick = function()
					noctalia.openSettings()
				end,
			}),
			ui.button({
				glyph = "close",
				controlSize = tokens.control.sm,
				variant = "ghost",
				tooltip = T("panel.close"),
				onClick = function()
					panel.close()
				end,
			}),
		})
	end

	local function tabBar(): any
		local buttons = {}
		for _, tab in ipairs(enabledTabs()) do
			local id = tab.id
			local active = S.tab == id and S.screen == "board"
			buttons[#buttons + 1] = ui.button({
				text = T(tab.key),
				glyph = tab.glyph,
				controlSize = tokens.control.sm,
				variant = if active then "secondary" else "ghost",
				selected = active,
				onClick = function()
					if S.tab == id and S.screen == "board" then
						return
					end
					S.tab = id
					S.screen = "board"
					S.page = 1
					S.anim.t = if C.prefs.animations() then 0 else 1
					render()
				end,
			})
		end
		return ui.row({ gap = tokens.space.xs, align = "center", paddingH = tokens.space.sm }, buttons)
	end

	local function assigneeIndex(): number
		for index, value in ipairs(ASSIGNEE_OPTIONS) do
			if value == S.assignee then
				return index - 1
			end
		end
		return 0
	end

	local function filterBar(): any
		local board = C.board()
		local labelOptions = selectors.label_options(board, T)
		local labelIndex = 0
		for index, name in ipairs(labelOptions) do
			if name == S.label then
				labelIndex = index - 1
			end
		end
		-- Cambiar de repo cambia el set de labels: el filtro viejo deja la columna vacía.
		if labelIndex == 0 and S.label ~= "all" then
			S.label = "all"
		end
		return ui.row({ gap = tokens.space.md, align = "center", paddingH = tokens.space.sm }, {
			ui.input({
				key = "kanban-search",
				value = S.search,
				placeholder = T("panel.search"),
				controlSize = tokens.control.sm,
				width = tokens.width.search,
				onChange = function(value: any)
					S.search = tostring(value or "")
					S.page = 1
					render()
				end,
			}),
			ui.select({
				key = "kanban-assignee",
				options = { T("filter.all"), T("filter.assigned_to_me"), T("filter.unassigned") },
				selectedIndex = assigneeIndex(),
				controlSize = tokens.control.sm,
				width = tokens.width.filter,
				onChange = function(index: any)
					S.assignee = ASSIGNEE_OPTIONS[(tonumber(index) or 0) + 1] or "all"
					render()
				end,
			}),
			ui.select({
				key = "kanban-label",
				options = labelOptions,
				selectedIndex = labelIndex,
				controlSize = tokens.control.sm,
				width = tokens.width.filter,
				onChange = function(index: any)
					S.label = labelOptions[(tonumber(index) or 0) + 1] or T("filter.all")
					if S.label == T("filter.all") then
						S.label = "all"
					end
					render()
				end,
			}),
			ui.button({
				text = T("filter.stale"),
				controlSize = tokens.control.sm,
				variant = if S.staleOnly then "secondary" else "ghost",
				selected = S.staleOnly,
				onClick = function()
					S.staleOnly = not S.staleOnly
					render()
				end,
			}),
			ui.spacer({ flexGrow = 1 }),
			ui.label({
				text = T("panel.visible", {
					shown = tostring(#selectors.filtered_cards(selectors.all_cards(board), C.ctx())),
					total = tostring(tonumber(board.total) or 0),
				}),
				fontSize = tokens.font.tiny,
				color = "on_surface_variant",
			}),
		})
	end

	return { tabs = TABS, enabledTabs = enabledTabs, header = header, tabBar = tabBar, filterBar = filterBar }
end

return M
