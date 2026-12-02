--!nonstrict
-- Estados de carga/error/auth del panel.

local M = {}

function M.build(C: any): any
	local tokens = C.tokens
	local T, send = C.tr, C.send

	local function renderState(fallback: string?): any
		local st = C.status()
		local message = fallback or T("status.loading")
		local glyph = "loader"
		if st.auth == "auth_error" then
			message = T("status.auth_error")
			glyph = "alert-triangle"
		elseif tostring(st.error or "") ~= "" then
			message = tostring(st.error)
			glyph = "alert-triangle"
		end
		return ui.column({ flexGrow = 1, gap = tokens.space.xl, align = "center", justify = "center", padding = tokens.space.xxl }, {
			ui.glyph({ name = glyph, size = tokens.icon.hero, color = "on_surface_variant" }),
			ui.label({ text = message, fontSize = tokens.font.label, color = "on_surface_variant", textAlign = "center", maxLines = 4 }),
			ui.row({ gap = tokens.space.md }, {
				ui.button({
					text = T("panel.refresh"),
					controlSize = tokens.control.sm,
					variant = "outline",
					onClick = function()
						send({ action = "refresh" })
					end,
				}),
				ui.button({
					text = T("panel.settings"),
					controlSize = tokens.control.sm,
					variant = "ghost",
					onClick = function()
						noctalia.openSettings()
					end,
				}),
			}),
		})
	end

	return { render = renderState }
end

return M
