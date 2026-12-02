--!nonstrict
-- Pantalla de selección de repositorio y proyecto.

local M = {}

function M.build(C: any): any
	local theme, tokens, layout, selectors = C.theme, C.tokens, C.layout, C.selectors
	local size, format, anim = C.panelSize, C.format, C.anim
	local T, S, render, send = C.tr, C.S, C.render, C.send

	local function repoRow(repo: any, index: number): any
		local key = "repo-" .. tostring(repo.nameWithOwner or index)
		local full = tostring(repo.nameWithOwner or "")
		local current = full == tostring(C.status().repo or "")
		local alpha = if S.anim.t < 1 then 0.85 + 0.15 * anim.stagger(index, anim.ease_out(S.anim.t), 0.03) else 1
		return ui.row({
			key = key,
			gap = tokens.space.lg,
			padding = 9,
			radius = tokens.radiusFor(),
			fill = if current then "primary/0.14" else tokens.hoverFill(S.hovered == key, false),
			border = if current then "primary" else "outline_variant/0.6",
			borderWidth = 1,
			align = "center",
			opacity = alpha,
			onClick = function()
				send({ action = "set_repo", repo = full })
				S.screen = "board"
				S.anim.t = if C.prefs.animations() then 0 else 1
				render()
			end,
			onHover = C.ui.cardHover(key, S, render),
		}, {
			ui.glyph({ name = "folder-code", size = tokens.fontScale(tokens.icon.md), color = tokens.iconColor(false) }),
			ui.column({ align = "stretch", flexGrow = 1, gap = 1 }, {
				ui.label({ text = full, fontSize = tokens.font.label, fontWeight = "semibold", maxLines = 1 }),
				ui.label({ text = format.display_time(tostring(repo.updatedAt or ""), tokens.timeFormat()), fontSize = tokens.font.tiny, color = "on_surface_variant" }),
			}),
			ui.label({ text = T("panel.private"), fontSize = tokens.font.tiny, color = "on_surface_variant", visible = repo.isPrivate == true }),
			ui.glyph({ name = if current then "check" else "chevron-right", size = tokens.icon.sm, color = "on_surface_variant" }),
		})
	end

	local function projectRow(project: any, index: number): any
		local key = "project-" .. tostring(project.number or index)
		local number = tonumber(project.number) or 0
		local current = number == tonumber(C.status().project or 0)
		local alpha = if S.anim.t < 1 then 0.85 + 0.15 * anim.stagger(index, anim.ease_out(S.anim.t), 0.03) else 1
		return ui.row({
			key = key,
			gap = tokens.space.lg,
			padding = 9,
			radius = tokens.radiusFor(),
			fill = if current then "primary/0.14" else tokens.hoverFill(S.hovered == key, false),
			border = if current then "primary" else "outline_variant/0.6",
			borderWidth = 1,
			align = "center",
			opacity = alpha,
			onClick = function()
				send({ action = "set_project", project = number, owner = tostring(project.owner or C.status().owner or "") })
				S.screen = "board"
				S.tab = "board"
				S.anim.t = if C.prefs.animations() then 0 else 1
				render()
			end,
			onHover = C.ui.cardHover(key, S, render),
		}, {
			ui.glyph({ name = "layout-kanban", size = tokens.fontScale(tokens.icon.md), color = tokens.iconColor(false) }),
			ui.column({ align = "stretch", flexGrow = 1, gap = 1 }, {
				ui.label({ text = tostring(project.title or ""), fontSize = tokens.font.label, fontWeight = "semibold", maxLines = 1 }),
				ui.label({
					text = T("panel.project_meta", { number = tostring(number), items = tostring(project.items or 0) }),
					fontSize = tokens.font.tiny,
					color = "on_surface_variant",
				}),
			}),
			ui.glyph({ name = if current then "check" else "chevron-right", size = tokens.icon.sm, color = "on_surface_variant" }),
		})
	end

	local function renderRepoPicker(): any
		local data = C.meta()
		local repos = selectors.list(data.repos)
		local projects = selectors.list(data.projects)
		local rows = {}
		for index, repo in ipairs(repos) do
			rows[#rows + 1] = repoRow(repo, index)
		end
		local st = C.status()
		local children = {
			ui.row({ gap = tokens.space.lg, align = "center" }, {
				ui.button({
					glyph = "arrow-left",
					controlSize = tokens.control.sm,
					variant = "ghost",
					onClick = function()
						S.screen = "board"
						render()
					end,
				}),
				ui.label({ text = T("panel.pick_repo"), fontSize = tokens.font.title, fontWeight = "semibold" }),
				ui.spacer({ flexGrow = 1 }),
				ui.button({
					glyph = "refresh",
					controlSize = tokens.control.sm,
					variant = "ghost",
					tooltip = T("panel.refresh"),
					onClick = function()
						send({ action = "discover" })
					end,
				}),
			}),
			ui.separator({ color = "outline_variant/0.5" }),
			ui.row({ gap = tokens.space.md, align = "center" }, {
				ui.label({ text = T("panel.source"), fontSize = tokens.font.small, fontWeight = "semibold", color = "on_surface_variant" }),
				ui.button({
					text = T("panel.source_issues"),
					controlSize = tokens.control.sm,
					variant = if st.source == "issues" then "primary" else "ghost",
					selected = st.source == "issues",
					onClick = function()
						send({ action = "set_source", source = "issues" })
						S.screen = "board"
						render()
					end,
				}),
				ui.button({
					text = T("panel.source_project"),
					controlSize = tokens.control.sm,
					variant = if st.source == "project" then "primary" else "ghost",
					selected = st.source == "project",
					onClick = function()
						send({ action = "set_source", source = "project" })
						S.screen = "board"
						render()
					end,
				}),
			}),
		}
		if #projects > 0 then
			local prows = {}
			for index, project in ipairs(projects) do
				prows[#prows + 1] = projectRow(project, index)
			end
			children[#children + 1] = ui.label({ text = T("panel.projects"), fontSize = tokens.font.small, fontWeight = "semibold", color = "on_surface_variant" })
			children[#children + 1] = ui.column({ align = "stretch", gap = tokens.space.sm }, prows)
		end
		if tostring(data.projectsError or "") ~= "" then
			children[#children + 1] = ui.row({ gap = tokens.space.md, align = "center", padding = tokens.space.md, radius = tokens.radius.md, fill = "warning/0.15" }, {
				ui.glyph({ name = "alert-triangle", size = tokens.icon.xs, color = theme.warn() }),
				ui.label({
					text = T("status.projects_scope", { error = tostring(data.projectsError) }),
					fontSize = tokens.font.tiny,
					color = "on_surface_variant",
					maxLines = 2,
				}),
			})
		end
		children[#children + 1] = ui.label({ text = T("panel.repos"), fontSize = tokens.font.small, fontWeight = "semibold", color = "on_surface_variant" })
		local reposError = C.ui.errorBanner(data.reposError)
		if reposError ~= nil then
			children[#children + 1] = reposError
		end
		children[#children + 1] = ui.scroll({
			width = layout.row(size.innerWidth(S.mode)),
			key = "repo-scroll",
			height = size.reposViewportHeight(size.bodyHeight(S.mode), repos, projects),
			gap = tokens.space.sm,
			align = "stretch",
		}, rows)
		return ui.column({ gap = tokens.space.lg, align = "stretch" }, children)
	end

	return { render = renderRepoPicker }
end

return M
