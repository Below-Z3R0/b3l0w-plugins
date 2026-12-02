--!nonstrict
-- Tablero: columnas por estado, tarjetas con labels/assignees y move por select.

local M = {}

function M.build(C: any): any
	local theme, tokens, layout, selectors = C.theme, C.tokens, C.layout, C.selectors
	local size, format, anim = C.panelSize, C.format, C.anim
	local T, S, render, send = C.tr, C.S, C.render, C.send

	local function card(cardData: any, column: any, names: { string }, width: number, index: number): any
		local key = "card-" .. tostring(cardData.id)
		local active = S.hovered == key
		local days = format.days_since(tostring(cardData.updatedAt or ""))
		local stale = days >= tokens.staleDays()
		local border, borderWidth = tokens.cardBorder(active, false)
		local alpha = if S.anim.t < 1 then 0.85 + 0.15 * anim.stagger(index, anim.ease_out(S.anim.t), 0.05) else 1
		local assignees = selectors.card_assignees(cardData)
		local assigneeText = ""
		if tokens.bool("board_show_assignees", true) and #assignees > 0 then
			assigneeText = "@" .. table.concat(assignees, " @")
		end
		local current = selectors.column_index(C.board(), column, T)
		local metaRow = {
			ui.label({ text = "#" .. tostring(cardData.number or 0), fontSize = tokens.font.tiny, color = "on_surface_variant", maxLines = 1 }),
			ui.spacer({ flexGrow = 1 }),
		}
		-- El chip de estancamiento sólo existe cuando la tarjeta lo está.
		if stale then
			metaRow[#metaRow + 1] = C.ui.chip(T("board.stale", { count = tostring(days) }), "#e0b070", "warning/0.18")
		else
			metaRow[#metaRow + 1] = ui.label({ text = format.display_time(tostring(cardData.updatedAt or ""), tokens.timeFormat()), fontSize = tokens.font.tiny, color = "on_surface_variant", maxLines = 1 })
		end
		local children = {
			ui.row({ gap = 5, align = "center" }, metaRow),
			ui.label({
				text = tostring(cardData.title or ""),
				fontSize = if C.prefs.density() == "compact" then tokens.font.body else tokens.font.label,
				fontWeight = "semibold",
				maxLines = 2,
				color = tokens.primaryText(active),
			}),
		}
		if #selectors.card_labels(cardData) > 0 and tokens.bool("board_show_labels", true) then
			children[#children + 1] = C.ui.labelChips(selectors.card_labels(cardData), 3)
		end
		if assigneeText ~= "" then
			children[#children + 1] = ui.label({
				text = assigneeText,
				fontSize = tokens.font.tiny,
				color = "primary",
				maxLines = 1,
			})
		end
		children[#children + 1] = ui.row({ gap = 5, align = "center" }, {
			ui.select({
				key = "move-" .. tostring(cardData.id),
				options = names,
				selectedIndex = current,
				controlSize = tokens.control.sm,
				width = math.max(tokens.board.SELECT_MIN, width - tokens.board.CARD_RESERVED),
				onChange = function(index: any)
					local target = names[(tonumber(index) or 0) + 1]
					if target == nil or target == selectors.column_name(column, T) then
						return
					end
					send({ action = "move", id = tostring(cardData.id), target = target })
				end,
			}),
			ui.button({
				glyph = "external-link",
				controlSize = tokens.control.sm,
				variant = "ghost",
				tooltip = T("panel.open_browser"),
				onClick = function()
					send({ action = "open", url = tostring(cardData.url or "") })
				end,
			}),
		})
		return ui.column({
			align = "stretch",
			key = key,
			width = width,
			gap = 5,
			padding = 8,
			radius = if C.prefs.density() == "compact" then tokens.radius.md else tokens.radius.lg,
			fill = tokens.hoverFill(active, false),
			border = border,
			borderWidth = borderWidth,
			opacity = alpha,
			onHover = C.ui.cardHover(key, S, render),
		}, children)
	end

	local function column(columnData: any, names: { string }, width: number): any
		local cards = selectors.filtered_cards(columnData.cards, C.ctx())
		local limit = tokens.cardLimit()
		local children = {
			ui.row({ gap = 6, align = "center", paddingH = 6, paddingV = 5, radius = tokens.radius.md, fill = "surface_container/0.55" }, {
				C.ui.dot(columnData.state == "closed" and theme.ok() or theme.info(), 7),
				ui.label({
					text = selectors.column_name(columnData, T),
					fontSize = tokens.font.small,
					fontWeight = "semibold",
					maxLines = 1,
				}),
				ui.spacer({ flexGrow = 1 }),
				ui.label({
					text = tostring(#cards),
					fontSize = tokens.font.tiny,
					color = "on_surface_variant",
					visible = tokens.showCounts(),
				}),
			}),
		}
		local rows = {}
		for index, cardData in ipairs(cards) do
			if index > limit then
				break
			end
			rows[#rows + 1] = card(cardData, columnData, names, width - tokens.board.CARD_INSET, index)
		end
		if #rows == 0 then
			rows[1] = ui.column({ padding = tokens.space.xl, align = "center" }, {
				ui.label({ text = T("board.column_empty"), fontSize = tokens.font.small, color = "on_surface_variant" }),
			})
		end
		if #cards > limit then
			rows[#rows + 1] = ui.label({
				text = T("board.more", { count = tostring(#cards - limit) }),
				fontSize = tokens.font.tiny,
				color = "on_surface_variant",
			})
		end
		local density = C.prefs.density()
		local show = { labels = tokens.bool("board_show_labels", true), assignees = tokens.bool("board_show_assignees", true) }
		local contentH = size.columnContentHeight(cards, limit, width - tokens.card.TEXT_INSET, density, show)
		local bodyH = size.bodyHeight(S.mode)
		local viewport = size.boardViewport(bodyH, tokens.board.COLUMN_HEADER_H, tokens.board.SCROLL_GAP)
		children[#children + 1] = ui.scroll(layout.merge({
			key = "col-" .. tostring(columnData.id),
			width = width,
			gap = 6,
			paddingH = 1,
		}, layout.scrollExtra(math.min(contentH, viewport))), rows)
		return ui.column({ align = "stretch", key = "column-" .. tostring(columnData.id), width = width, gap = 6 }, children)
	end

	local function renderBoard(): any
		local board = C.board()
		local columns = selectors.list(board.columns)
		if #columns == 0 then
			return C.ui.emptyState(true)
		end
		local names = selectors.column_names(board, T)
		local width = size.columnWidth(size.innerWidth(S.mode), #columns, tokens.board.GAP)
		local nodes = {}
		for _, columnData in ipairs(columns) do
			nodes[#nodes + 1] = column(columnData, names, width)
		end
		-- Sin height: la fila toma el alto de la columna más alta.
		return ui.row({ gap = tokens.board.GAP, align = "start" }, nodes)
	end

	return { render = renderBoard }
end

return M
