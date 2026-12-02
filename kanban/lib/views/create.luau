--!nonstrict
-- Pantalla de creación de issue.

local M = {}

function M.build(C: any): any
	local tokens = C.tokens
	local size = C.panelSize
	local T, S, render, send = C.tr, C.S, C.render, C.send

	local function renderCreate(): any
		local form = S.form
		return ui.column({ align = "stretch", gap = tokens.space.xl, padding = tokens.space.sm }, {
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
				ui.label({ text = T("panel.create_title"), fontSize = tokens.font.title, fontWeight = "semibold" }),
				ui.spacer({ flexGrow = 1 }),
				ui.label({
					text = T("panel.create_repo", { repo = tostring(C.status().repo or "") }),
					fontSize = tokens.font.tiny,
					color = "on_surface_variant",
				}),
			}),
			ui.input({
				key = "create-title",
				value = form.title,
				placeholder = T("panel.create_issue_title"),
				controlSize = tokens.control.sm,
				width = size.innerWidth(S.mode) - tokens.form.INSET,
				onChange = function(value: any)
					form.title = tostring(value or "")
				end,
			}),
			ui.input({
				key = "create-body",
				value = form.body,
				placeholder = T("panel.create_issue_body"),
				multiline = true,
				height = tokens.form.BODY_H,
				width = size.innerWidth(S.mode) - tokens.form.INSET,
				onChange = function(value: any)
					form.body = tostring(value or "")
				end,
			}),
			ui.input({
				key = "create-labels",
				value = form.labels or tokens.cfg("create_default_labels", ""),
				placeholder = T("panel.create_labels_hint"),
				controlSize = tokens.control.sm,
				width = size.innerWidth(S.mode) - tokens.form.INSET,
				onChange = function(value: any)
					form.labels = tostring(value or "")
				end,
			}),
			ui.row({ gap = tokens.space.lg, align = "center" }, {
				ui.button({
					text = T("panel.create_submit"),
					variant = "primary",
					controlSize = tokens.control.sm,
					enabled = tostring(form.title or "") ~= "",
					onClick = function()
						send({
							action = "create",
							title = tostring(form.title or ""),
							body = tostring(form.body or ""),
							labels = tostring(form.labels or ""),
						})
						S.form = { title = "", body = "", labels = "" }
						S.screen = "board"
						render()
					end,
				}),
				ui.label({ text = T("panel.create_hint"), fontSize = tokens.font.tiny, color = "on_surface_variant", maxLines = 2 }),
			}),
		})
	end

	return { render = renderCreate }
end

return M
