--!nonstrict
-- Estados de carga/error/auth del panel: mensaje, causa y acción.

local M = {}

function M.build(C: any): any
	local tokens = C.tokens
	local T, S, send = C.tr, C.S, C.send

	-- Un solo bloque para loading, error y auth: mismo alto que el cuerpo
	-- (el pie no se mueve), glifo + título + descripción y un `Retry` sm.
	local function renderState(fallback: string?): any
		local st = C.status()
		local message = fallback or T("status.loading")
		local kind = "loading"
		local description = ""
		if st.auth == "auth_error" then
			message = T("status.auth_error")
			kind = "error"
			description = tostring(st.error or "")
		elseif tostring(st.error or "") ~= "" then
			message = tostring(st.error)
			kind = "error"
		end
		local actions = {
			ui.button({
				key = "state-refresh",
				text = T("panel.refresh"),
				controlSize = tokens.control.sm,
				variant = "secondary",
				onClick = function() send({ action = "refresh" }) end,
			}),
			ui.button({
				key = "state-settings",
				text = T("panel.settings"),
				controlSize = tokens.control.sm,
				variant = "ghost",
				onClick = function()
					-- El botón del estado vacío abre el panel de ajustes del
					-- plugin (no el del host: los overrides viven acá).
					S.screen = "settings"
					C.render()
				end,
			}),
			ui.button({
				key = "state-pick-repo",
				text = T("panel.pick_repo"),
				controlSize = tokens.control.sm,
				variant = "ghost",
				onClick = function()
					S.screen = "repos"
					C.render()
				end,
			}),
		}
		return C.ui.stateBlock({
			kind = kind,
			title = message,
			description = description,
			height = C.bodyH(),
			actions = actions,
		})
	end

	return { render = renderState }
end

return M
