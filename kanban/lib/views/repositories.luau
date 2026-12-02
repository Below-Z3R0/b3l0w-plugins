--!nonstrict
-- Dashboard: repositorios en lista o grilla.

local M = {}

function M.build(C: any): any
	local tokens, selectors = C.tokens, C.selectors
	local size, format = C.panelSize, C.format
	local T, S, render, send = C.tr, C.S, C.render, C.send

	local function renderRepositories(): any
		local repos = selectors.list(C.meta().repos)
		local rows = {}
		local grid = tokens.cfg("repositories_layout", "list") == "grid"
		local reposError = C.ui.errorBanner(C.meta().reposError)
		local perRow = if grid then 2 else 1
		local width = math.floor((size.innerWidth(S.mode) - tokens.board.GAP * (perRow - 1)) / perRow)
		local index = 1
		while index <= #repos do
			local chunk = {}
			for offset = 0, perRow - 1 do
				local repo = repos[index + offset]
				if repo ~= nil then
					local key = "repo-card-" .. tostring(repo.nameWithOwner or index + offset)
					local border, borderWidth = tokens.cardBorder(S.hovered == key, false)
					chunk[#chunk + 1] = ui.column({
						align = "stretch",
						key = key,
						width = width - tokens.space.lg,
						gap = 2,
						padding = tokens.pad(),
						radius = tokens.radiusFor(),
						fill = tokens.hoverFill(S.hovered == key, false),
						border = border,
						borderWidth = borderWidth,
						onClick = function()
							send({ action = "open", url = "https://github.com/" .. tostring(repo.nameWithOwner or "") })
						end,
						onHover = C.ui.cardHover(key, S, render),
					}, {
						ui.row({ gap = tokens.space.md, align = "center" }, {
							ui.glyph({ name = "folder-code", size = tokens.fontScale(tokens.icon.md), color = tokens.iconColor(false) }),
							ui.label({ text = tostring(repo.nameWithOwner or ""), fontSize = tokens.fontScale(tokens.font.label), fontWeight = "semibold", maxLines = 1 }),
							ui.spacer({ flexGrow = 1 }),
							ui.label({ text = T("panel.private"), fontSize = tokens.fontScale(tokens.font.tiny), color = "on_surface_variant", visible = repo.isPrivate == true }),
						}),
						ui.label({
							text = T("panel.updated", { when = format.display_time(tostring(repo.updatedAt or ""), tokens.timeFormat()) }),
							fontSize = tokens.fontScale(tokens.font.tiny),
							color = "on_surface_variant",
						}),
						ui.row({ gap = tokens.space.sm, align = "center" }, {
							ui.button({
								text = T("panel.select"),
								controlSize = tokens.control.sm,
								variant = if tostring(repo.nameWithOwner or "") == tostring(C.status().repo or "") then "secondary" else "outline",
								onClick = function()
									send({ action = "set_repo", repo = tostring(repo.nameWithOwner or "") })
									S.tab = "board"
									render()
								end,
							}),
						}),
					})
				else
					chunk[#chunk + 1] = ui.box({ width = width - tokens.space.lg, opacity = 0 })
				end
			end
			rows[#rows + 1] = ui.row({ key = "repo-row-" .. tostring(index), gap = tokens.board.GAP, align = "stretch" }, chunk)
			index += perRow
		end
		local children = { ui.label({ text = T("panel.repos_hint"), fontSize = tokens.fontScale(tokens.font.tiny), color = "on_surface_variant" }) }
		if reposError ~= nil then
			children[#children + 1] = reposError
		end
		children[#children + 1] = C.ui.scrollList(rows, size.innerWidth(S.mode))
		return ui.column({ align = "stretch", flexGrow = 1, gap = 6 }, children)
	end

	return { render = renderRepositories }
end

return M
