--!strict
-- Pagina de Sunshine (P7 + P8d-1): servicio con iniciar/detener/reiniciar
-- (unidad de usuario), edicion de `sunshine.conf` con controles validados,
-- acceso al manager web https, y apps en solo lectura.
--
-- Modulo sin host: `ui`, `theme`, `tokens`, `layout`, el traductor y el
-- modelo puro llegan en `C`. NO habla con el host ni lanza procesos: publica
-- `sunshine` (leer/iniciar/detener/reiniciar), `sunshine-conf-set` (editar
-- una clave del conf) y `sunshine-open` (manager web); el service es el unico
-- que llama a `systemctl --user`, `sunshine`, `xdg-open` y escribe archivos.
--
-- Reglas de la pagina:
--   * `sunshine.conf` se edita linea a linea en el service con backup +
--     restart + rollback; la pagina solo publica el nuevo valor de una clave;
--   * las credenciales de Sunshine NO se leen ni se muestran (la pagina ni
--     conoce su ruta);
--   * las claves prohibidas (`credentials_file`, `pkey`, `cert`, `file_state`,
--     `log_path`) no estan en CONF_SCHEMA: no se dibujan.

local pager = require("./umbriel/pager.luau")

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
	local confirmOp = C.state.confirmOp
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
			onClick = function() C.onAskStop() end,
		}))
		table.insert(actions, ui.button({
			key = "sun:restart",
			text = C.tr("sunshine.service.restart"),
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("sunshine.service.restartHint"),
			onClick = function() C.onAskRestart() end,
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
	table.insert(children, ui.row({
		width = C.layout.innerW(),
		height = T.actionH,
		gap = tokens.gap.row,
		align = "center",
	}, actions))
	if confirmOp == "stop" or confirmOp == "restart" then
		local text = if confirmOp == "stop" then C.tr("sunshine.confirm.stop") else C.tr("sunshine.confirm.restart")
		table.insert(children, ui.row({
			key = "sun:confirm-row",
			width = C.layout.innerW(),
			height = T.actionH,
			paddingH = T.padH,
			gap = tokens.gap.row,
			align = "center",
		}, {
			ui.label({
				text = text,
				fontSize = tokens.font.micro,
				color = theme.warn(),
				maxWidth = T.valueW,
				maxLines = 2,
			}),
			ui.spacer({ flexGrow = 1 }),
			ui.button({
				key = "sun:confirm-yes",
				text = C.tr("sunshine.confirm.yes"),
				controlSize = "sm",
				variant = "secondary",
				onClick = function()
					if confirmOp == "stop" then C.onStop() else C.onRestart() end
				end,
			}),
			ui.button({
				key = "sun:confirm-no",
				text = C.tr("sunshine.confirm.no"),
				controlSize = "sm",
				variant = "ghost",
				onClick = function() C.onCancelConfirm() end,
			}),
		}))
	end
	if state == "inactive" or state == "unknown" then
		table.insert(children, ui.label({
			text = C.tr("sunshine.service.failedHint"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}))
	end
	table.insert(children, ui.label({
		text = C.tr("sunshine.service.note"),
		fontSize = tokens.font.micro,
		color = theme.dim(),
		maxWidth = C.layout.innerW(),
		maxLines = 2,
	}))
	return C.kit.section(C.tr("sunshine.service.title"), children, { width = C.layout.innerW() })
end

-- ── config editable ────────────────────────────────────────────────────────

local function controlFor(C: any, descriptor: any, current: string): any
	local tokens = C.tokens
	local T = tokens.sunshine
	if descriptor.kind == "select" then
		local options: { string } = {}
		local selectedIndex = 1
		local selected = if current ~= "" then current else tostring(descriptor.default or "")
		for _, choice in ipairs(descriptor.choices or {}) do table.insert(options, choice) end
		for index, choice in ipairs(options) do
			if choice == selected then selectedIndex = index end
		end
		if selected ~= "" and options[selectedIndex] ~= selected then
			table.insert(options, selected)
			selectedIndex = #options
		end
		return ui.select({
			key = "sun:conf-select:" .. descriptor.key,
			width = T.valueW,
			controlSize = "sm",
			options = options,
			selectedIndex = selectedIndex - 1,
			onChange = function(index: any, text: any)
				local wanted = tostring(text or "")
				if wanted == "" then
					local position = tonumber(index)
					if position ~= nil then wanted = options[position + 1] or "" end
				end
				if wanted ~= "" then C.onConfSet(descriptor.key, wanted) end
			end,
		})
	end
	if descriptor.kind == "toggle" then
		return ui.toggle({
			key = "sun:conf-toggle:" .. descriptor.key,
			checked = current == "enabled",
			onChange = function(raw: any)
				local on = raw == true or raw == "true"
				C.onConfSet(descriptor.key, if on then "enabled" else "disabled")
			end,
		})
	end
	return ui.input({
		key = "sun:conf-input:" .. descriptor.key,
		width = T.valueW,
		controlSize = "sm",
		fontSize = tokens.font.small,
		value = current,
		placeholder = descriptor.hintKey and C.tr(descriptor.hintKey) or descriptor.key,
		submitOnEnter = true,
		onSubmit = function(text: any)
			local wanted = tostring(text or "")
			local ok = C.model.validateConf(descriptor.key, wanted)
			if not ok then return end
			C.onConfSet(descriptor.key, wanted)
		end,
	})
end

local function configSection(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.sunshine
	local conf = if type(C.payload.conf) == "table" then C.payload.conf else {}
	local children: { any } = {
		ui.label({
			text = C.tr("sunshine.config.editable"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}),
		ui.label({
			text = C.tr("sunshine.config.restartNote"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}),
	}
	if type(C.payload.lastBackup) == "string" and C.payload.lastBackup ~= "" then
		table.insert(children, ui.label({
			key = "sun:conf-backup",
			text = C.tr("sunshine.config.backup", { path = C.payload.lastBackup }),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = C.layout.innerW(),
			maxLines = 1,
			tooltip = C.payload.lastBackup,
		}))
	end
	for _, descriptor in ipairs(C.model.CONF_SCHEMA) do
		local current = C.model.confValue(conf, descriptor.key)
		local hint = if descriptor.hintKey ~= nil then C.tr(descriptor.hintKey) else nil
		local labelChildren: { any } = {
			ui.label({
				text = C.tr(descriptor.titleKey),
				fontSize = tokens.font.small,
				color = theme.muted(),
				maxWidth = T.labelW,
				maxLines = 1,
				tooltip = hint,
			}),
		}
		local row: { any } = {
			ui.column({
				width = T.labelW,
				gap = tokens.gap.row,
				align = "start",
			}, labelChildren),
			ui.spacer({ flexGrow = 1 }),
			controlFor(C, descriptor, current),
		}
		table.insert(children, ui.row({
			key = "sun:conf:" .. descriptor.key,
			width = C.layout.innerW(),
			height = T.rowH,
			paddingH = T.padH,
			gap = tokens.gap.row,
			align = "center",
		}, row))
		if hint ~= nil then
			table.insert(children, ui.label({
				text = hint,
				fontSize = tokens.font.micro,
				color = theme.dim(),
				maxWidth = C.layout.innerW(),
				maxLines = 1,
			}))
		end
	end
	return C.kit.section(C.tr("sunshine.config.title"), children, { width = C.layout.innerW() })
end

-- ── acceso y pairing ───────────────────────────────────────────────────────

local function accessSection(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.sunshine
	local children: { any } = {
		ui.row({ width = C.layout.innerW(), height = T.actionH, gap = tokens.gap.row, align = "center" }, {
			ui.button({
				key = "sun:open",
				text = C.tr("sunshine.manager.open"),
				controlSize = "sm",
				variant = "secondary",
				tooltip = C.tr("sunshine.manager.openHint"),
				onClick = function() C.onOpen() end,
			}),
			ui.label({
				text = C.tr("sunshine.manager.url"),
				fontSize = tokens.font.micro,
				color = theme.dim(),
				maxWidth = T.valueW,
				maxLines = 1,
			}),
		}),
		ui.label({
			key = "sun:self-signed",
			text = C.tr("sunshine.access.selfSigned"),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}),
		ui.label({
			key = "sun:pairing",
			text = C.tr("sunshine.access.pairing"),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = C.layout.innerW(),
			maxLines = 3,
		}),
	}
	return C.kit.section(C.tr("sunshine.access.title"), children, { width = C.layout.innerW() })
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
		local pagerH = tokens.umbriel.pagerH
		local rowGap = tokens.space.xxs
		local available = C.layout.bodyH() - pagerH - tokens.gap.section
		local perPage = math.floor((available + rowGap) / (T.rowH + rowGap)) - 3
		if perPage < 1 then perPage = 1 end
		local pages = math.max(1, math.ceil(#apps / perPage))
		local pageNumber = pager.clamp(C.state.appsPage or 1, pages)
		local first = (pageNumber - 1) * perPage + 1
		local last = math.min(#apps, first + perPage - 1)
		for index = first, last do
			local app = apps[index]
			if app ~= nil then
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
		table.insert(children, pager.row({
			tokens = tokens,
			theme = theme,
			tr = C.tr,
			width = C.layout.innerW(),
			height = pagerH,
			page = pageNumber,
			pages = pages,
			keyPrefix = "sun:apps",
			onPage = C.onAppsPage,
		}))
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
		accessSection(ctx),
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
