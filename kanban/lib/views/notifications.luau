--!nonstrict
-- Dashboard: notificaciones con filtro leídas/no leídas y marcado.

local M = {}

function M.build(C: any): any
	local tokens, selectors = C.tokens, C.selectors
	local anim, format = C.anim, C.format
	local T, S, render, send = C.tr, C.S, C.render, C.send

	local function renderNotifications(): any
		local data = C.feed()
		local items = selectors.list(data.notifications)
		local readFilter = S.notifFilter ~= "" and S.notifFilter or tostring(tokens.cfg("notification_default_filter", "unread"))
		local rows = {}
		local unreadVisible = {}
		for index, item in ipairs(items) do
			local unread = item.unread == true
			local matches = readFilter == "all" or (readFilter == "unread" and unread) or (readFilter == "read" and not unread)
			if matches then
				local key = "notif-" .. tostring(item.id)
				local alpha = if S.anim.t < 1 then 0.85 + 0.15 * anim.stagger(index, anim.ease_out(S.anim.t), 0.03) else 1
				local opacity = if unread then 1 else tokens.int("notification_read_opacity", 100, 40, 100) / 100
				local border = tokens.cardBorder(S.hovered == key, unread)
				rows[#rows + 1] = ui.row({
					key = key,
					gap = tokens.space.lg,
					padding = tokens.pad(),
					radius = tokens.radiusFor(),
					fill = tokens.hoverFill(S.hovered == key, unread),
					border = border,
					borderWidth = if unread and tokens.bool("notification_unread_border", true) then 2 else 1,
					opacity = alpha * opacity,
					align = "center",
					onClick = function()
						send({ action = "open", url = tostring(item.url or "") })
					end,
					onHover = C.ui.cardHover(key, S, render),
				}, {
					ui.box({
						width = tokens.avatar.dot,
						height = tokens.avatar.dot,
						radius = tokens.avatar.radius,
						fill = "primary",
						visible = unread and tokens.bool("notification_unread_dot", true),
					}),
					ui.glyph({ name = "bell", size = tokens.fontScale(tokens.icon.md), color = tokens.iconColor(false) }),
					ui.column({ align = "stretch", flexGrow = 1, gap = 1 }, {
						ui.label({ text = format.ellipsis(item.title, 52), fontSize = tokens.fontScale(tokens.font.label), fontWeight = "semibold", maxLines = 2 }),
						ui.label({
							text = tostring(item.repository or "") .. "  ·  " .. T("notification.reason." .. selectors.reason_group(tostring(item.reason or ""))),
							fontSize = tokens.fontScale(tokens.font.tiny),
							color = "on_surface_variant",
							maxLines = 1,
							visible = tokens.showSecondary(),
						}),
					}),
					ui.label({ text = format.display_time(tostring(item.updatedAt or ""), tokens.timeFormat()), fontSize = tokens.fontScale(tokens.font.tiny), color = "on_surface_variant" }),
					ui.button({
						glyph = if unread then "check" else "chevron-right",
						controlSize = tokens.control.sm,
						variant = "ghost",
						enabled = unread,
						tooltip = T("panel.mark_read"),
						onClick = function()
							send({ action = "mark_read", id = tostring(item.id or "") })
						end,
					}),
				})
				if unread then
					unreadVisible[#unreadVisible + 1] = item
				end
			end
		end
		local strip = {}
		for _, filter in ipairs({
			{ id = "all", label = T("filter.all") },
			{ id = "unread", label = T("filter.unread") },
			{ id = "read", label = T("filter.read") },
		}) do
			local id = filter.id
			strip[#strip + 1] = ui.button({
				text = filter.label,
				controlSize = tokens.control.sm,
				variant = if readFilter == id then "primary" else "ghost",
				selected = readFilter == id,
				onClick = function()
					S.notifFilter = id
					S.page = 1
					render()
				end,
			})
		end
		strip[#strip + 1] = ui.spacer({ flexGrow = 1 })
		strip[#strip + 1] = ui.button({
			text = T("panel.mark_all_read"),
			controlSize = tokens.control.sm,
			variant = "outline",
			enabled = #unreadVisible > 0,
			onClick = function()
				send({ action = "mark_all_read" })
			end,
		})
		local children = { ui.row({ gap = tokens.space.sm, align = "center" }, strip) }
		local error = tostring(data.notificationsError or "")
		if error ~= "" then
			children[#children + 1] = ui.label({ text = error, fontSize = tokens.font.tiny, color = C.theme.warn(), maxLines = 2 })
		end
		children[#children + 1] = C.ui.scrollList(rows, C.panelSize.innerWidth(S.mode))
		return ui.column({ align = "stretch", flexGrow = 1, gap = 6 }, children)
	end

	return { render = renderNotifications }
end

return M
