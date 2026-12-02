--!nonstrict
-- Pestaña Tailscale: identidad del nodo, preferencias, netcheck, banner de
-- relay y pares con ping.
--
-- Sin `require`: todo llega por el contexto `C` que arma `lib/screen.luau`
-- (T, trp, theme, tokens, kit, layout, prefs, G, fmt, tail, state, keys, S,
-- send, anim, copy). La composición es la del panel viejo: una columna.

local M = {}

local function tbl(value)
	return if type(value) == "table" then value else {}
end

local function ts(C)
	return tbl(C.state.get(C.keys.state).ts)
end

local function counts(C)
	return tbl(ts(C).counts)
end

-- El ancho de una card: el útil del modo, numérico (el host no hereda anchos
-- en una column con padding).
local function width(C)
	return C.G.contentWidth(C.S.mode)
end

local function age(C, stamp)
	return C.fmt.age_text(stamp, C.T, C.trp)
end

local function netcheck(C)
	return C.state.get(C.keys.netcheck)
end

-- running | error | report | none: el mismo valor que presupuesta el alto.
local function netcheckKind(C)
	local nc = netcheck(C)
	if nc.running == true then
		return "running"
	end
	if nc.err ~= nil then
		return "error"
	end
	if nc.udp ~= nil then
		return "report"
	end
	return "none"
end

local function relayed(C)
	return tonumber(counts(C).relayed) or 0
end

-- Stagger de entrada: sólo mientras `S.anim.t` no llegó a 1.
local function alpha(C, index)
	local t = C.S.anim.t
	if t >= 1 then
		return 1
	end
	return 0.85 + 0.15 * C.anim.stagger(index, C.anim.ease_out(t), 0.04)
end

local function chip(C, text, color)
	return C.kit.chip(C.layout.ellipsis(text, 50), color)
end

-- ── self ─────────────────────────────────────────────────────────────────

-- La salud del nodo local: sólo aparece si hay algo que informar.
local function healthLabel(C)
	local self_node = tbl(ts(C).self)
	local health = tbl(self_node.health)
	if #health == 0 then
		return nil
	end
	local parts = {}
	for _, entry in ipairs(health) do
		table.insert(parts, tostring(entry))
	end
	return ui.label({
		text = C.T("panel.ts.health") .. ": " .. table.concat(parts, ", "),
		fontSize = 10,
		color = C.theme.warn(),
		maxLines = 2,
	})
end

local function selfCard(C)
	local data = ts(C)
	local self_node = tbl(data.self)
	local online = data.ok == true and self_node.online == true
	local ip4 = tostring(self_node.ip4 or "")
	local dns = tostring(self_node.dns or "")
	local direct = self_node.direct == true
	local relay = tostring(self_node.relay or "")
	local connText = C.T("panel.ts.conn_unknown")
	if direct then
		connText = C.T("panel.ts.conn_direct")
	elseif relay ~= "" then
		connText = C.T("panel.ts.conn_relay", { relay = relay })
	end

	local children = {
		ui.row({ gap = 8, align = "center" }, {
			ui.glyph({ name = if online then "wifi" else "wifi-off", size = 14, color = if online then C.theme.ok() else C.theme.danger() }),
			ui.label({
				text = tostring(self_node.hostname or "—"),
				fontSize = 13,
				fontWeight = "semibold",
				maxLines = 1,
				flexGrow = 1,
			}),
			chip(C, tostring(data.backend or "—"), if data.running == true then C.theme.ok() else C.theme.warn()),
			chip(C, if online then C.T("panel.ts.online") else C.T("panel.ts.offline"), if online then C.theme.ok() else C.theme.danger()),
			ui.button({
				glyph = "copy",
				controlSize = "sm",
				variant = "ghost",
				tooltip = C.T("panel.ts.copy_ip"),
				enabled = ip4 ~= "",
				onClick = function()
					C.copy(ip4)
				end,
			}),
			ui.button({
				glyph = "copy",
				controlSize = "sm",
				variant = "ghost",
				tooltip = C.T("panel.ts.copy_dns"),
				enabled = dns ~= "",
				onClick = function()
					C.copy(dns)
				end,
			}),
		}),
		ui.label({
			text = C.T("panel.ts.magic") .. ": " .. (if dns ~= "" then dns else "—"),
			fontSize = 10,
			color = C.theme.muted(),
			maxLines = 1,
		}),
		ui.label({
			text = C.T("panel.ts.ip") .. ": " .. (if ip4 ~= "" then ip4 else "—")
				.. "   ·   " .. C.T("panel.ts.ipv6") .. ": " .. tostring(self_node.ip6 or "—"),
			fontSize = 10,
			color = C.theme.dim(),
			maxLines = 1,
		}),
		ui.label({
			text = connText,
			fontSize = 10,
			color = if direct then C.theme.ok() else C.theme.warn(),
			maxLines = 1,
		}),
	}
	local health = healthLabel(C)
	if health ~= nil then
		table.insert(children, health)
	end

	return C.kit.card(children, {
		key = "self-card",
		width = width(C),
		height = C.G.selfHeight(),
		gap = 4,
		fill = C.theme.surface(),
		opacity = alpha(C, 1),
	})
end

-- ── preferencias ─────────────────────────────────────────────────────────

-- Selector de exit node: los peers online de la tailnet. `tailscale set
-- --exit-node` necesita el ID del nodo, no su nombre.
local function exitNodePicker(C)
	if C.S.exitPicker ~= true then
		return nil
	end
	local peers = tbl(ts(C).peers)
	local items = {}
	for _, peer in ipairs(peers) do
		if peer.online == true and peer.id ~= nil and peer.id ~= "" then
			table.insert(items, ui.button({
				label = peer.name,
				controlSize = "sm",
				variant = "outline",
				onClick = function()
					C.S.exitPicker = false
					C.send({ action = "toggle_exit_node", node = peer.id })
					C.render()
				end,
			}))
		end
	end
	if #items == 0 then
		table.insert(items, ui.label({ text = C.T("panel.ts.exit_none"), fontSize = 11, color = C.theme.dim() }))
	end
	return ui.column({ gap = 4, align = "stretch" }, items)
end

-- Las preferencias que se cambian desde la interfaz de tailscale y quedaban
-- invisibles: MagicDNS, rutas, shields-up, exit node y rutas anunciadas.
local function prefsCard(C)
	local data = ts(C)
	local prefsData = tbl(C.state.get(C.keys.state).prefs)
	if next(prefsData) == nil then
		return nil
	end

	local busy = C.state.get(C.keys.status).busy == true
	local dnsOn = prefsData["accept-dns"] == true
	local routesOn = prefsData["accept-routes"] == true
	local shields = prefsData["shields-up"] == true
	local exitNode = tostring(prefsData["exit-node"] or "")

	local function toggle(key, value)
		return ui.button({
			glyph = if value then "check" else "minus",
			controlSize = "sm",
			variant = if value then "primary" else "outline",
			enabled = not busy,
			onClick = function()
				C.send({ action = "set_pref", key = key, value = (if value then "false" else "true") })
			end,
		})
	end

	local function prefRow(label, value, control)
		return ui.row({ gap = 8, align = "center" }, {
			ui.label({ text = label, fontSize = 11, color = C.theme.muted(), maxLines = 1 }),
			ui.spacer({ flexGrow = 1 }),
			ui.label({ text = value, fontSize = 10, color = C.theme.dim(), maxLines = 1 }),
			control,
		})
	end

	local children = {
		ui.row({ gap = 8, align = "center" }, {
			ui.glyph({ name = "settings", size = 14, color = C.theme.dim() }),
			ui.label({ text = C.T("panel.ts.prefs"), fontSize = 12, fontWeight = "semibold" }),
		}),
		prefRow(C.T("panel.ts.pref_dns"), (if dnsOn then C.T("panel.ts.pref_on") else C.T("panel.ts.pref_off")),
			toggle("accept-dns", dnsOn)),
		prefRow(C.T("panel.ts.pref_routes"), (if routesOn then C.T("panel.ts.pref_on") else C.T("panel.ts.pref_off")),
			toggle("accept-routes", routesOn)),
		prefRow(C.T("panel.ts.pref_shields"), (if shields then C.T("panel.ts.pref_on") else C.T("panel.ts.pref_off")),
			toggle("shields-up", shields)),
		prefRow(C.T("panel.ts.pref_exit"), (if exitNode ~= "" then exitNode else C.T("panel.ts.pref_none")),
			ui.button({
				glyph = if exitNode ~= "" then "x" else "world",
				controlSize = "sm",
				variant = "outline",
				enabled = not busy,
				tooltip = C.T("panel.ts.pref_exit_tip"),
				onClick = function()
					if exitNode ~= "" then
						C.send({ action = "toggle_exit_node" })
					else
						-- Sin exit node: se ofrecen los peers online; `tailscale
						-- set --exit-node` necesita el ID, no el nombre.
						C.send({ action = "list_exit_nodes" })
						C.S.exitPicker = not C.S.exitPicker
						C.render()
					end
				end,
			})),
	}

	local advertised = C.tail.advertised_routes(prefsData)
	if advertised ~= "" then
		table.insert(children, ui.row({ gap = 8, align = "center" }, {
			ui.label({ text = C.T("panel.ts.pref_advertise"), fontSize = 11, color = C.theme.muted(), maxLines = 1 }),
			ui.spacer({ flexGrow = 1 }),
			ui.label({ text = advertised, fontSize = 10, color = C.theme.dim(), maxLines = 1 }),
		}))
	end

	local picker = exitNodePicker(C)
	if picker ~= nil then
		table.insert(children, picker)
	end

	return C.kit.card(children, {
		key = "ts-prefs",
		width = width(C),
		gap = 6,
		fill = C.theme.surface(),
		border = C.theme.chip(),
		borderWidth = 1,
	})
end

-- ── netcheck y relay ─────────────────────────────────────────────────────

local function netcheckCard(C)
	local nc = netcheck(C)
	local kind = netcheckKind(C)
	if kind == "running" then
		return C.kit.card({
			ui.row({ gap = 8, align = "center" }, {
				ui.glyph({ name = "activity", size = 14, color = C.theme.warn() }),
				ui.label({ text = C.T("panel.ts.netcheck_running"), fontSize = 11, color = C.theme.warn(), flexGrow = 1 }),
			}),
		}, { key = "nc-card", width = width(C), height = C.G.netcheckHeight(kind), paddingH = 10 })
	end
	if kind == "error" then
		return C.kit.card({
			ui.row({ gap = 8, align = "center" }, {
				ui.glyph({ name = "alert-triangle", size = 14, color = C.theme.danger() }),
				ui.label({ text = tostring(nc.err), fontSize = 10, color = C.theme.danger(), flexGrow = 1, maxLines = 2 }),
			}),
		}, { key = "nc-card", width = width(C), height = C.G.netcheckHeight(kind), paddingH = 10, fill = C.theme.chip() })
	end

	local udpOk = tostring(nc.udp) == "true"
	local mappingFlat = tostring(nc.mapping) == "false"
	local derps = {}
	for index = 1, math.min(#(nc.derps or {}), 3) do
		local entry = nc.derps[index]
		table.insert(derps, tostring(entry.code) .. " " .. tostring(math.floor(tonumber(entry.ms) or 0)) .. "ms")
	end

	return C.kit.card({
		ui.row({ gap = 8, align = "center" }, {
			ui.label({ text = C.T("panel.ts.netcheck_title"), fontSize = 12, fontWeight = "semibold" }),
			ui.label({ text = age(C, nc.at), fontSize = 10, color = C.theme.dim(), flexGrow = 1 }),
			chip(C, tostring(nc.nearest or "—"), C.theme.muted()),
		}),
		ui.row({ gap = 6, align = "center" }, {
			chip(C, "UDP " .. tostring(nc.udp or "—"), if udpOk then C.theme.ok() else C.theme.danger()),
			chip(C, "IPv4 " .. tostring(nc.ipv4 or "—"), if tostring(nc.ipv4):sub(1, 3) == "yes" then C.theme.ok() else C.theme.warn()),
			chip(C, "IPv6 " .. tostring(nc.ipv6 or "—"), if tostring(nc.ipv6):sub(1, 3) == "yes" then C.theme.ok() else C.theme.muted()),
		}),
		ui.row({ gap = 6, align = "center" }, {
			chip(C, "Mapping " .. tostring(nc.mapping or "—"), if mappingFlat then C.theme.ok() else C.theme.warn()),
			chip(C, "PortMapping " .. tostring(nc.portmap or "—"), if tostring(nc.portmap) ~= "" then C.theme.ok() else C.theme.warn()),
		}),
		ui.label({
			text = "DERP: " .. (if #derps > 0 then table.concat(derps, "  ·  ") else "—"),
			fontSize = 10,
			color = C.theme.dim(),
			maxLines = 1,
		}),
	}, { key = "nc-card", width = width(C), height = C.G.netcheckHeight(kind), gap = 4, fill = C.theme.surface() })
end

local function relayBanner(C)
	local total = relayed(C)
	if total == 0 then
		return nil
	end
	return C.kit.card({
		ui.row({ gap = 8, align = "center" }, {
			ui.glyph({ name = "world", size = 16, color = C.theme.warn() }),
			ui.column({ gap = 1, flexGrow = 1, minWidth = 0, align = "start" }, {
				ui.label({
					text = C.T("panel.ts.relay_banner_title", { count = tostring(total) }),
					fontSize = 11,
					fontWeight = "semibold",
					color = C.theme.warn(),
					maxLines = 1,
				}),
				ui.label({
					text = C.T("panel.ts.relay_banner_body"),
					fontSize = 10,
					color = C.theme.warn(),
					maxLines = 2,
				}),
			}),
		}),
	}, { key = "relay-banner", width = width(C), height = C.G.bannerHeight(true), gap = 8, paddingV = 6, fill = C.theme.chip() })
end

-- ── pares ────────────────────────────────────────────────────────────────

local function peerRow(C, peer, index)
	local online = peer.online == true
	local isRelayed = peer.relayed == true
	local lastPing = C.state.get(C.keys.ping)
	local pingMine = type(lastPing) == "table" and tostring(lastPing.ip) == tostring(peer.ip4)

	local sub = tostring(peer.os or "")
	if sub == "" then
		sub = "—"
	end
	sub = sub .. "  ·  " .. tostring(peer.ip4)
	if peer.last_seen ~= nil then
		sub = sub .. "  ·  " .. C.T("panel.ts.last_seen", { age = age(C, peer.last_seen) })
	end

	local pingColor = C.theme.muted()
	if pingMine and lastPing.state == "ok" then
		pingColor = if lastPing.relay ~= "" and lastPing.relay ~= nil then C.theme.warn() else C.theme.ok()
		sub = C.T("panel.ts.ping_ok", {
			ms = tostring(tonumber(lastPing.latency) or 0),
			via = tostring(lastPing.via or "—"),
		})
	elseif pingMine and lastPing.state == "running" then
		pingColor = C.theme.warn()
		sub = C.T("panel.ts.pinging")
	elseif pingMine and lastPing.state == "fail" then
		pingColor = C.theme.danger()
		sub = C.T("panel.ts.ping_fail", { detail = tostring(lastPing.detail or "—") })
	end

	-- Sin CurAddr no hay camino directo; si además hay Relay, el peer sale por
	-- DERP y se nombra siempre, aunque esté offline.
	local cur = tostring(peer.cur or "")
	local relayName = tostring(peer.relay or "")
	local detail = cur
	if detail == "" then
		if relayName ~= "" then
			detail = "DERP " .. relayName .. " · " .. C.T("panel.ts.cur_none")
		else
			detail = C.T("panel.ts.cur_none")
		end
	end
	local transport = C.T("panel.ts.no_path")
	if isRelayed then
		transport = C.T("panel.ts.relay_chip", { relay = relayName })
	elseif cur ~= "" then
		transport = C.T("panel.ts.direct_chip")
	end
	local transportColor = if isRelayed then C.theme.warn() elseif cur ~= "" then C.theme.ok() else C.theme.dim()

	return C.kit.card({
		ui.row({ gap = 8, align = "center" }, {
			ui.box({ width = 6, height = 14, radius = 3, fill = if online then C.theme.ok() else C.theme.dim() }),
			ui.label({
				text = tostring(peer.name or "—"),
				fontSize = 13,
				fontWeight = "semibold",
				maxLines = 1,
				flexGrow = 1,
			}),
			chip(C, transport, transportColor),
			chip(C, if online then C.T("panel.ts.online") else C.T("panel.ts.offline"), if online then C.theme.ok() else C.theme.dim()),
			ui.button({
				text = C.T("panel.ts.ping"),
				glyph = "activity",
				controlSize = "sm",
				variant = "ghost",
				tooltip = C.T("panel.ts.ping_tip"),
				enabled = tostring(peer.ip4 or "") ~= "" and C.state.get(C.keys.status).busy ~= true,
				onClick = function()
					C.send({ action = "ping", ip = tostring(peer.ip4 or "") })
				end,
			}),
			ui.button({
				glyph = "copy",
				controlSize = "sm",
				variant = "ghost",
				tooltip = C.T("panel.ts.copy_ip"),
				enabled = tostring(peer.ip4 or "") ~= "",
				onClick = function()
					C.copy(peer.ip4)
				end,
			}),
		}),
		ui.label({ text = sub, fontSize = 10, color = pingColor, maxLines = 1 }),
		ui.label({
			text = C.T("panel.ts.transport") .. ": " .. detail,
			fontSize = 10,
			color = C.theme.dim(),
			maxLines = 1,
		}),
	}, {
		key = "peer-" .. tostring(peer.key),
		width = width(C),
		height = C.G.peerHeight(C.prefs.density()),
		gap = 3,
		-- El peer relayed se distingue por el fondo: es la causa de la latencia.
		fill = if isRelayed then C.theme.raised() else C.theme.surface(),
		opacity = alpha(C, index),
	})
end

local function peersSection(C)
	local data = ts(C)
	local peers = tbl(data.peers)
	local kind = netcheckKind(C)
	local ncVisible = kind ~= "none"
	local hasBanner = relayed(C) > 0
	local children = {
		ui.row({ gap = 8, paddingH = 6, align = "center", height = C.G.PEERS_HEAD_H }, {
			ui.label({ text = C.T("panel.ts.peers"), fontSize = 12, fontWeight = "semibold" }),
			ui.label({ text = C.trp("count.peers", #peers), fontSize = 10, color = C.theme.dim(), flexGrow = 1 }),
			ui.label({ text = C.T("panel.ts.from_json"), fontSize = 9, color = C.theme.dim(), maxLines = 1 }),
		}),
	}

	if #peers == 0 then
		table.insert(children, ui.column({ height = 110, align = "center", justify = "center", gap = 6 }, {
			ui.glyph({ name = if data.err ~= nil then "alert-triangle" else "device-mobile", size = 26, color = C.theme.dim() }),
			ui.label({
				text = if data.err ~= nil then tostring(data.err) else C.T("panel.ts.no_peers"),
				fontSize = 11,
				color = C.theme.muted(),
				textAlign = "center",
				maxLines = 2,
			}),
		}))
		return children
	end

	local rows = {}
	for position, peer in ipairs(peers) do
		table.insert(rows, peerRow(C, peer, position))
	end
	local viewport = C.G.peersViewport(C.S.mode, #peers, C.G.netcheckHeight(kind), hasBanner, C.prefs.density())
	local props = {
		key = "peers-scroll",
		width = C.layout.row(width(C)),
		align = "stretch",
		gap = C.G.GAP,
		paddingH = 2,
		height = viewport,
	}
	-- Sin paginación: la rueda y `revealKey` alcanzan el resto de la lista.
	local focus = tonumber(C.S.focus) or 0
	if focus >= 1 and focus <= #peers then
		props.revealKey = "peer-" .. tostring(peers[focus].key)
	end
	table.insert(children, ui.scroll(props, rows))
	return children
end

-- ── cuerpo ───────────────────────────────────────────────────────────────

function M.build(C)
	return {
		body = function()
			local data = ts(C)
			local children = { selfCard(C) }
			local prefsNode = prefsCard(C)
			if prefsNode ~= nil then
				table.insert(children, prefsNode)
			end

			local kind = netcheckKind(C)
			table.insert(children, ui.row({ gap = 8, paddingH = 6, align = "center", height = C.G.ACTIONS_H }, {
				ui.button({
					text = C.T("panel.ts.netcheck"),
					glyph = "radar",
					controlSize = "sm",
					variant = "outline",
					tooltip = C.T("panel.ts.netcheck_tip"),
					enabled = C.state.get(C.keys.status).busy ~= true,
					onClick = function()
						C.send({ action = "netcheck" })
					end,
				}),
				ui.label({
					text = if kind ~= "none" then C.T("panel.ts.netcheck_hint") else C.T("panel.ts.netcheck_idle"),
					fontSize = 10,
					color = C.theme.dim(),
					maxLines = 1,
				}),
				ui.spacer({ flexGrow = 1 }),
				ui.label({
					text = C.trp("count.relayed", relayed(C)),
					fontSize = 10,
					color = C.theme.dim(),
				}),
			}))

			if kind ~= "none" then
				table.insert(children, netcheckCard(C))
			end
			local banner = relayBanner(C)
			if banner ~= nil then
				table.insert(children, banner)
			end

			for _, node in ipairs(peersSection(C)) do
				table.insert(children, node)
			end
			return ui.column({ gap = C.G.GAP, align = "stretch", flexGrow = 1 }, children)
		end,
	}
end

return M
