--!strict
-- Pagina de Tailscale (P7): estado del backend, IPs propias y lista de nodos.
--
-- Modulo sin host: `ui`, `theme`, `tokens`, `layout`, el traductor y el
-- modelo puro llegan en `C`. NO habla con el host ni lanza procesos: cada
-- control publica un pedido (`tailscale`, `tailscale-up`, `tailscale-down`) y
-- el service es el unico que llama a `tailscale`.
--
-- Reglas de la pagina:
--   * el estado y los nodos salen de `tailscale status --json` (lectura que
--     funciona como usuario);
--   * conectar/desconectar publica `tailscale-up`/`tailscale-down`; si el
--     service informa que pide root (`rootRequired`) o hay login pendiente
--     (`AuthURL`), la accion segura es "Abrir en terminal" con el comando;
--   * el panel NUNCA corre `sudo` ni un shell.

local M = {}

local function chip(C: any, text: string, tone: string?, width: number?): any
	local tokens = C.tokens
	local theme = C.theme
	local color = theme.muted()
	if tone == "ok" then color = theme.ok()
	elseif tone == "warn" then color = theme.warn()
	elseif tone == "danger" then color = theme.danger()
	elseif tone == "accent" then color = theme.accent() end
	local maxWidth = width or tokens.tailscale.chipW
	return ui.row({
		height = tokens.tailscale.chipH,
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
			key = "ts:back",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("tailscale.back"),
			onClick = function() C.onBack() end,
		}),
		ui.label({ text = C.tr("tailscale.title"), fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
		ui.spacer({ flexGrow = 1 }),
	}
	if type(C.state.error) == "string" and C.state.error ~= "" then
		table.insert(children, chip(C, C.state.error, "danger"))
	end
	if type(C.state.result) == "string" and C.state.result ~= "" then
		table.insert(children, chip(C, C.state.result, "ok"))
	end
	table.insert(children, ui.button({
		key = "ts:refresh",
		glyph = "refresh",
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("tailscale.refresh"),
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
			key = "ts:retry",
			text = C.tr("tailscale.retry"),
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

-- ── filas de informacion ───────────────────────────────────────────────────

local function infoRow(C: any, label: string, value: string, extra: any?): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.tailscale
	local children: { any } = {
		ui.label({
			text = label,
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = T.labelW,
			maxLines = 1,
		}),
		ui.label({
			text = value,
			fontSize = tokens.font.small,
			color = theme.text(),
			maxWidth = T.valueW,
			maxLines = 1,
			tooltip = value,
		}),
	}
	if extra ~= nil then table.insert(children, extra) end
	return ui.row({
		width = C.layout.innerW(),
		height = T.rowH,
		paddingH = T.padH,
		gap = tokens.gap.row,
		align = "center",
	}, children)
end

-- ── estado propio ──────────────────────────────────────────────────────────

local function stateSection(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.tailscale
	local data = C.data
	local model = C.model
	local state = tostring(data.backendState or "")
	local connected = model.connected(data)
	local authPending = model.authPending(data)
	local rootRequired = C.state.rootRequired == true or data.rootRequired == true
	local children: { any } = {
		ui.row({ width = C.layout.innerW(), height = T.actionH, gap = tokens.gap.row, align = "center" }, {
			ui.label({
				text = C.tr("tailscale.state.backend"),
				fontSize = tokens.font.small,
				color = theme.muted(),
				maxWidth = T.labelW,
				maxLines = 1,
			}),
			ui.spacer({ flexGrow = 1 }),
			chip(C, C.tr("tailscale.state." .. model.stateKey(state)), model.stateTone(state)),
		}),
	}
	if type(data.version) == "string" and data.version ~= "" then
		table.insert(children, infoRow(C, C.tr("tailscale.state.version"), data.version))
	end
	local own = if type(data.self) == "table" then data.self else {}
	if type(own.name) == "string" and own.name ~= "" then
		table.insert(children, infoRow(C, C.tr("tailscale.state.hostname"), own.name))
	end
	local ips = model.ipSummary(data.ips)
	if ips ~= "" then
		table.insert(children, infoRow(C, C.tr("tailscale.state.ip"), ips))
	end
	if type(data.tailnet) == "string" and data.tailnet ~= "" then
		table.insert(children, infoRow(C, C.tr("tailscale.state.tailnet"), data.tailnet))
	end
	if authPending then
		table.insert(children, ui.label({
			text = C.tr("tailscale.authPending"),
			fontSize = tokens.font.micro,
			color = theme.warn(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}))
	end
	if rootRequired then
		table.insert(children, ui.label({
			text = C.tr("tailscale.rootNote"),
			fontSize = tokens.font.micro,
			color = theme.warn(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}))
	end
	local actions: { any } = {}
	if authPending then
		table.insert(actions, ui.button({
			key = "ts:login",
			text = C.tr("tailscale.action.login"),
			controlSize = "sm",
			variant = "secondary",
			tooltip = C.tr("tailscale.action.loginHint"),
			onClick = function() C.onTerminal("up") end,
		}))
	elseif connected then
		table.insert(actions, ui.button({
			key = "ts:down",
			text = C.tr("tailscale.action.disconnect"),
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onDown() end,
		}))
	else
		table.insert(actions, ui.button({
			key = "ts:up",
			text = C.tr("tailscale.action.connect"),
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onUp() end,
		}))
	end
	table.insert(actions, ui.button({
		key = "ts:terminal",
		text = C.tr("tailscale.action.terminal"),
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("tailscale.action.terminalHint"),
		onClick = function()
			if connected then C.onTerminal("down") else C.onTerminal("up") end
		end,
	}))
	table.insert(children, ui.row({
		width = C.layout.innerW(),
		height = T.actionH,
		gap = tokens.gap.row,
		align = "center",
	}, actions))
	if #(data.health or {}) > 0 then
		for _, line in ipairs(data.health) do
			table.insert(children, ui.label({
				text = tostring(line),
				fontSize = tokens.font.micro,
				color = theme.warn(),
				maxWidth = C.layout.innerW(),
				maxLines = 2,
			}))
		end
	end
	return C.kit.section(C.tr("tailscale.state.title"), children, { width = C.layout.innerW() })
end

-- ── nodos ──────────────────────────────────────────────────────────────────

local function nodeRow(C: any, peer: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.tailscale
	local online = peer.online == true
	local lastSeen = C.model.formatLastSeen(peer.lastSeen)
	local children: { any } = {
		ui.label({
			text = tostring(peer.name or ""),
			fontSize = tokens.font.small,
			fontWeight = if online then "bold" else "normal",
			color = if online then theme.text() else theme.muted(),
			maxWidth = T.nameW,
			maxLines = 1,
			tooltip = tostring(peer.dnsName or peer.name or ""),
		}),
		ui.label({
			text = tostring(peer.ip or ""),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = T.ipW,
			maxLines = 1,
		}),
	}
	if type(peer.os) == "string" and peer.os ~= "" then
		table.insert(children, chip(C, peer.os, "muted", T.osW))
	end
	table.insert(children, chip(C, C.tr(if online then "tailscale.nodes.online" else "tailscale.nodes.offline"), if online then "ok" else "muted"))
	table.insert(children, ui.spacer({ flexGrow = 1 }))
	if lastSeen ~= "" then
		table.insert(children, ui.label({
			text = C.tr("tailscale.nodes.lastSeen", { time = lastSeen }),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = T.seenW,
			maxLines = 1,
			textAlign = "end",
		}))
	end
	return ui.row({
		key = "ts:node:" .. tostring(peer.id or peer.name or ""),
		width = C.layout.innerW(),
		height = T.rowH,
		paddingH = T.padH,
		gap = tokens.gap.row,
		align = "center",
		fill = if online then theme.alpha("surface_container_high", 0.5) else theme.alpha("surface_container", 0.25),
		radius = tokens.radius.sm,
	}, children)
end

local function nodesSection(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.tailscale
	local peers = if type(C.data.peers) == "table" then C.data.peers else {}
	local children: { any } = {
		ui.row({ width = C.layout.innerW(), height = T.headH, gap = tokens.gap.row, align = "center" }, {
			ui.spacer({ flexGrow = 1 }),
			ui.label({
				text = C.tr("tailscale.nodes.count", {
					online = tostring(C.data.onlineCount or 0),
					total = tostring(#peers),
				}),
				fontSize = tokens.font.micro,
				color = theme.dim(),
				maxWidth = T.countW,
				maxLines = 1,
			}),
		}),
	}
	if #peers == 0 then
		table.insert(children, ui.label({
			text = C.tr("tailscale.nodes.empty"),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = C.layout.innerW(),
			maxLines = 2,
		}))
	else
		for _, peer in ipairs(peers) do table.insert(children, nodeRow(C, peer)) end
	end
	return C.kit.section(C.tr("tailscale.nodes.title"), children, { width = C.layout.innerW() })
end

-- ── cuerpo ─────────────────────────────────────────────────────────────────

function M.body(C: any): any
	local tokens = C.tokens
	local data = C.data
	if type(data) ~= "table" or (data.status == "loading" and not C.state.hasData) then
		return stateView(C, C.tr("tailscale.loading"), C.tr("tailscale.loadingDesc"))
	end
	if data.status == "error" then
		return stateView(C, C.tr("tailscale.error.title"), tostring(data.message or C.state.error or ""), true)
	end
	local payload = if type(data.data) == "table" then data.data else data
	-- Se copia el contexto del panel (callbacks incluidos) y se reemplaza solo
	-- el estado/dato que ve la vista.
	local ctx: any = {}
	for key, value in pairs(C) do ctx[key] = value end
	ctx.data = payload
	ctx.payload = payload
	local children: { any } = {
		stateSection(ctx),
		nodesSection(ctx),
	}
	return ui.scroll({
		key = "ts:body",
		width = C.layout.innerW(),
		height = C.layout.bodyH(),
		gap = tokens.gap.section,
		align = "start",
	}, children)
end

return M
