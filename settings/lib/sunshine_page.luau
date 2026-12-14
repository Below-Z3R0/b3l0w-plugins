--!strict
-- Pagina de Sunshine (P7): estado del servicio, version, config y apps en
-- SOLO LECTURA, y acceso al manager web.
--
-- Modulo sin host: `ui`, `theme`, `tokens`, `layout`, el traductor y el
-- modelo puro llegan en `C`. NO habla con el host ni lanza procesos: publica
-- `sunshine` (leer/iniciar/detener) y `sunshine-open` (manager web); el
-- service es el unico que llama a `systemctl --user`, `sunshine`, `xdg-open`.
--
-- Reglas de la pagina:
--   * `sunshine.conf` y `apps.json` se muestran, nunca se editan;
--   * las credenciales de Sunshine NO se leen ni se muestran (la pagina ni
--     conoce su ruta);
--   * iniciar/detener usan la unidad de USUARIO (`systemctl --user`), que no
--     pide root; si el servicio no se puede tocar, queda "Abrir en terminal".

local M = {}

local function chip(C: any, text: string, tone: string?, width: number?): any
	local tokens = C.tokens
	local theme = C.theme
	local color = theme.muted()
	if tone == "ok" then color = theme.ok()
	elseif tone == "warn" then color = theme.warn()
	elseif tone == "danger" then color = theme.danger()
	elseif tone == "accent" then color = theme.accent() end
	local maxWidth = width or tokens.sunshine.chipW
	return ui.row({
		height = tokens.sunshine.chipH,
		paddingH = tokens.space.sm,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.6),
		radius = tokens.radius.pill,
		tooltip = text,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = color, maxWidth = maxWidth, maxLines = 1 }),
	})
end

-- ── cabecera ───────────────────────────────────────────────────────────────

function M.header(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local children: { any } = {
		ui.button({
			key = "sun:back",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("sunshine.back"),
			onClick = function() C.onBack() end,
		}),
		ui.label({ text = C.tr("sunshine.title"), fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
		ui.spacer({ flexGrow = 1 }),
	}
	if type(C.state.error) == "string" and C.state.error ~= "" then
		table.insert(children, chip(C, C.state.error, "danger"))
	end
	if type(C.state.result) == "string" and C.state.result ~= "" then
		table.insert(children, chip(C, C.state.result, "ok"))
	end
	table.insert(children, ui.button({
		key = "sun:refresh",
		glyph = "refresh",
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("sunshine.refresh"),
		onClick = function() C.onRefresh() end,
	}))
	for _, action in ipairs(C.trailing or {}) do table.insert(children, action) end
	return ui.row({ height = C.layout.headerH, gap = tokens.space.sm, align = "center" }, children)
end

-- ── estados ────────────────────────────────────────────────────────────────

local function stateView(C: any, title: string, desc: string?, retry: boolean?): any
	local tokens = C.tokens
	local theme = C.theme
	local width = C.layout.innerW()
	local children: { any } = {
		ui.glyph({ name = "alert-circle", size = tokens.layout.iconSize, color = theme.muted() }),
		ui.label({ text = title, fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxWidth = width, maxLines = 2, textAlign = "center" }),
	}
	if desc ~= nil and desc ~= "" then
		table.insert(children, ui.label({
			text = desc,
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = width,
			maxLines = 4,
			textAlign = "center",
		}))
	end
	if retry then
		table.insert(children, ui.button({
			key = "sun:retry",
			text = C.tr("sunshine.retry"),
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onRetry() end,
		}))
	end
	return ui.column({
		width = width,
		height = C.layout.bodyH(),
		gap = tokens.space.sm,
		align = "center",
		justify = "center",
	}, children)
end

-- ── servicio ───────────────────────────────────────────────────────────────

local function serviceSection(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.sunshine
	local payload = C.payload
	local state = tostring(payload.serviceState or "unknown")
	local active = state == "active"
	local children: { any } = {
		ui.row({ width = C.layout.innerW(), height = T.actionH, gap = tokens.gap.row, align = "center" }, {
			ui.spacer({ flexGrow = 1 }),
			chip(C, C.tr("sunshine.service." .. state), C.model.serviceTone(state)),
		}),
	}
	if type(payload.version) == "string" and payload.version ~= "" then
		table.insert(children, ui.row({
			width = C.layout.innerW(),
			height = T.rowH,
			paddingH = T.padH,
			gap = tokens.gap.row,
			align = "center",
		}, {
			ui.label({ text = C.tr("sunshine.service.version"), fontSize = tokens.font.small, color = theme.muted(), maxWidth = T.labelW, maxLines = 1 }),
			ui.label({ text = payload.version, fontSize = tokens.font.small, color = theme.text(), maxWidth = T.valueW, maxLines = 1, tooltip = payload.version }),
		}))
	end
	local actions: { any } = {}
	if active then
		table.insert(actions, ui.button({
			key = "sun:stop",
			text = C.tr("sunshine.service.stop"),
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("sunshine.service.stopHint"),
			onClick = function() C.onStop() end,
		}))
	else
		table.insert(actions, ui.button({
			key = "sun:start",
			text = C.tr("sunshine.service.start"),
			controlSize = "sm",
			variant = "secondary",
			tooltip = C.tr("sunshine.service.startHint"),
			onClick = function() C.onStart() end,
		}))
	end
	table.insert(actions, ui.button({
		key = "sun:terminal",
		text = C.tr("sunshine.action.terminal"),
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("sunshine.action.terminalHint"),
		onClick = function() C.onTerminal() end,
	}))
	table.insert(actions, ui.button({
		key = "sun:open",
		text = C.tr("sunshine.manager.open"),
		controlSize = "sm",
		variant = "secondary",
		tooltip = C.tr("sunshine.manager.openHint"),
		onClick = function() C.onOpen() end,
	}))
	table.insert(children, ui.row({
		width = C.layout.innerW(),
		height = T.actionH,
		gap = tokens.gap.row,
		align = "center",
	}, actions))
	table.insert(children, ui.label({
		text = C.tr("sunshine.manager.url"),
		fontSize = tokens.font.micro,
		color = theme.dim(),
		maxWidth = C.layout.innerW(),
		maxLines = 1,
	}))
	table.insert(children, ui.label({
		text = C.tr("sunshine.service.note"),
		fontSize = tokens.font.micro,
		color = theme.dim(),
		maxWidth = C.layout.innerW(),
		maxLines = 2,
	}))
	return C.kit.section(C.tr("sunshine.service.title"), children, { width = C.layout.innerW() })
end

-- ── config (solo lectura) ──────────────────────────────────────────────────

local function configSection(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.sunshine
	local conf = if type(C.payload.conf) == "table" then C.payload.conf else {}
	local children: { any } = {
		ui.label({
			text = C.tr("sunshine.config.readOnly"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}),
	}
	if not C.model.hasConf(conf) then
		table.insert(children, ui.label({
			text = C.tr("sunshine.config.empty"),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}))
		return C.kit.section(C.tr("sunshine.config.title"), children, { width = C.layout.innerW() })
	end
	for _, item in ipairs(C.model.CONF_KEYS) do
		local value = C.model.confValue(conf, item.id)
		table.insert(children, ui.row({
			key = "sun:conf:" .. item.id,
			width = C.layout.innerW(),
			height = T.rowH,
			paddingH = T.padH,
			gap = tokens.gap.row,
			align = "center",
		}, {
			ui.label({
				text = C.tr(item.titleKey),
				fontSize = tokens.font.small,
				color = theme.muted(),
				maxWidth = T.keyW,
				maxLines = 1,
			}),
			ui.label({
				text = if value ~= "" then value else "—",
				fontSize = tokens.font.small,
				color = theme.text(),
				maxWidth = T.valueW,
				maxLines = 1,
				tooltip = value,
			}),
		}))
	end
	return C.kit.section(C.tr("sunshine.config.title"), children, { width = C.layout.innerW() })
end

-- ── apps (solo lectura) ────────────────────────────────────────────────────

local function appsSection(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.sunshine
	local apps = if type(C.payload.apps) == "table" and type(C.payload.apps.apps) == "table" then C.payload.apps.apps else {}
	local children: { any } = {}
	if #apps == 0 then
		table.insert(children, ui.label({
			text = C.tr("sunshine.apps.empty"),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}))
	else
		for index, app in ipairs(apps) do
			local command = tostring(app.command or "")
			table.insert(children, ui.row({
				key = "sun:app:" .. tostring(index),
				width = C.layout.innerW(),
				height = T.rowH,
				paddingH = T.padH,
				gap = tokens.gap.row,
				align = "center",
				fill = theme.alpha("surface_container", 0.25),
				radius = tokens.radius.sm,
			}, {
				ui.label({
					text = tostring(app.name or ""),
					fontSize = tokens.font.small,
					color = theme.text(),
					maxWidth = T.nameW,
					maxLines = 1,
					tooltip = tostring(app.name or ""),
				}),
				ui.label({
					text = if command ~= "" then command else C.tr("sunshine.apps.noCommand"),
					fontSize = tokens.font.micro,
					color = if command ~= "" then theme.muted() else theme.dim(),
					maxWidth = T.cmdW,
					maxLines = 1,
					tooltip = command,
				}),
			}))
		end
	end
	return C.kit.section(C.tr("sunshine.apps.title"), children, { width = C.layout.innerW() })
end

-- ── cuerpo ─────────────────────────────────────────────────────────────────

function M.body(C: any): any
	local tokens = C.tokens
	local data = C.data
	if type(data) ~= "table" or (data.status == "loading" and not C.state.hasData) then
		return stateView(C, C.tr("sunshine.loading"), C.tr("sunshine.loadingDesc"))
	end
	if data.status == "error" then
		return stateView(C, C.tr("sunshine.error.title"), tostring(data.message or C.state.error or ""), true)
	end
	local payload = if type(data.data) == "table" then data.data else data
	local ctx: any = {}
	for key, value in pairs(C) do ctx[key] = value end
	ctx.data = payload
	ctx.payload = payload
	local children: { any } = {
		serviceSection(ctx),
		configSection(ctx),
		appsSection(ctx),
	}
	return ui.scroll({
		key = "sun:body",
		width = C.layout.innerW(),
		height = C.layout.bodyH(),
		gap = tokens.gap.section,
		align = "start",
	}, children)
end

return M
