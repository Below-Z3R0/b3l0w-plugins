--!nonstrict
-- Pestaña Sunshine: unit, fix de dos pasos, encoder, última sesión y config.
--
-- Sin `require`: todo llega por el contexto `C` que arma `lib/screen.luau`.
-- Regla dura: ninguna de estas cards escribe sobre el unit; el único botón que
-- escribe corre reset-failed + start y sólo aparece con el unit en failed.

local M = {}

-- Código de aviso del service -> clave de traducción. Explícito a propósito:
-- una clave armada por concatenación se rompe sin que el auditor la vea.
local WARN_KEY = {
	capture = "panel.sun.warn_capture",
	output = "panel.sun.warn_output",
	encoder = "panel.sun.warn_encoder",
	ports = "panel.sun.warn_ports",
	http = "panel.sun.warn_http",
	state = "panel.sun.warn_state",
}

local function tbl(value)
	return if type(value) == "table" then value else {}
end

local function sun(C)
	return tbl(C.state.get(C.keys.state).sun)
end

local function width(C)
	return C.G.contentWidth(C.S.mode)
end

local function busy(C)
	return C.state.get(C.keys.status).busy == true
end

local function age(C, stamp)
	return C.fmt.age_text(stamp, C.T, C.trp)
end

local function sunStateColor(C, state)
	if state == "active" then
		return C.theme.ok()
	end
	if state == "failed" then
		return C.theme.danger()
	end
	return C.theme.warn()
end

local function chip(C, text, color)
	return C.kit.chip(C.layout.ellipsis(text, 50), color)
end

-- ── unit ─────────────────────────────────────────────────────────────────

local function unitCard(C)
	local data = sun(C)
	local state = tostring(data.state or "—")
	local ports = tbl(data.ports)
	local alpha = if C.S.anim.t < 1 then 0.85 + 0.15 * C.anim.stagger(1, C.anim.ease_out(C.S.anim.t), 0.04) else 1

	local portColor = C.theme.ok()
	if (tonumber(ports.count) or 0) < (tonumber(ports.expected) or 4) then
		portColor = C.theme.warn()
	end
	local httpColor = if data.http_ok == true then C.theme.ok() else C.theme.danger()

	return C.kit.card({
		ui.row({ gap = 8, align = "center" }, {
			ui.glyph({ name = "screen-share", size = 14, color = sunStateColor(C, state) }),
			ui.label({ text = C.T("panel.sun.unit_title"), fontSize = 13, fontWeight = "semibold" }),
			chip(C, state, sunStateColor(C, state)),
			chip(C, C.T("panel.sun.ports") .. " " .. tostring(tonumber(ports.count) or 0) .. "/" .. tostring(tonumber(ports.expected) or 4), portColor),
			chip(C, C.T("panel.sun.web") .. " " .. (if tostring(data.http or "") ~= "" then tostring(data.http) else "—"), httpColor),
			ui.spacer({ flexGrow = 1 }),
			ui.label({ text = tostring(data.substate or ""), fontSize = 10, color = C.theme.dim(), maxLines = 1 }),
		}),
		-- Reinicios del unit: Sunshine se cae y vuelve solo; con NRestarts > 0
		-- el problema es del servicio, no de la config.
		ui.label({
			text = C.T("panel.sun.nrestarts", { n = tostring(tonumber(data.nrestarts) or 0) })
				.. (if tonumber(data.nrestarts) and tonumber(data.nrestarts) > 0 then "  " .. C.T("panel.sun.nrestarts_warn") else ""),
			fontSize = 10,
			color = (if tonumber(data.nrestarts) and tonumber(data.nrestarts) > 0 then C.theme.warn() else C.theme.dim()),
			maxLines = 1,
		}),
		ui.label({ text = C.T("panel.sun.no_touch"), fontSize = 10, color = C.theme.dim(), maxLines = 2 }),
		ui.row({ gap = 8, align = "center" }, {
			ui.label({
				text = C.T("panel.sun.ports_list", { list = table.concat(ports.list or {}, ", ") }),
				fontSize = 10,
				color = C.theme.muted(),
				maxLines = 1,
			}),
			ui.spacer({ flexGrow = 1 }),
			ui.button({
				text = C.T("panel.sun.open_web"),
				glyph = "external-link",
				controlSize = "sm",
				variant = "primary",
				tooltip = C.T("panel.sun.open_web_tip") .. " " .. C.url(),
				enabled = not busy(C),
				onClick = function()
					C.S.flash = C.T("panel.sun.opening")
					C.S.flashAt = os.time()
					C.send({ action = "open_web" })
					C.render()
				end,
			}),
			ui.button({
				glyph = "copy",
				controlSize = "sm",
				variant = "ghost",
				tooltip = C.T("panel.sun.copy_url"),
				onClick = function()
					C.copy(C.url())
				end,
			}),
		}),
	}, {
		key = "sun-card",
		width = width(C),
		height = 104,
		gap = 4,
		fill = C.theme.surface(),
		opacity = alpha,
	})
end

-- reset-failed + start: el único write sobre el unit, en dos pasos.
local function fixRow(C)
	local data = sun(C)
	if data.failed ~= true then
		return nil
	end
	local confirming = C.S.confirm == "sun-fix"
	return C.kit.card({
		ui.row({ gap = 8, align = "center" }, {
			ui.glyph({ name = "alert-triangle", size = 16, color = C.theme.danger() }),
			ui.column({ gap = 2, flexGrow = 1, minWidth = 0, align = "start" }, {
				ui.label({ text = C.T("panel.sun.fix_hint"), fontSize = 10, color = C.theme.danger(), maxLines = 2 }),
				ui.label({
					text = if confirming then C.T("panel.sun.fix_confirm_text") else C.T("panel.sun.fix_cmd"),
					fontSize = 9,
					color = C.theme.danger(),
					maxLines = 1,
				}),
			}),
			ui.button({
				text = if confirming then C.T("panel.sun.fix_do") else C.T("panel.sun.fix"),
				glyph = "arrow-back-up",
				controlSize = "sm",
				variant = if confirming then "primary" else "outline",
				tooltip = C.T("panel.sun.fix_tip"),
				enabled = not busy(C),
				onClick = function()
					if C.S.confirm ~= "sun-fix" then
						C.S.confirm = "sun-fix"
						C.render()
						return
					end
					C.S.confirm = nil
					C.send({ action = "reset_failed" })
					C.render()
				end,
			}),
		}),
	}, { key = "sun-fix", width = width(C), height = 72, gap = 8, fill = C.theme.chip() })
end

-- ── encoder ──────────────────────────────────────────────────────────────

local function encoderCard(C)
	local data = sun(C)
	local encoder = tbl(data.encoder)
	local kind = tostring(encoder.kind or "")
	local good = kind == "vaapi"
	local bad = tostring(encoder.bad or "")

	return C.kit.card({
		ui.row({ gap = 8, align = "center" }, {
			ui.label({ text = C.T("panel.sun.encoder_title"), fontSize = 12, fontWeight = "semibold" }),
			chip(C, if kind ~= "" then kind else "—", if good then C.theme.ok() else C.theme.warn()),
			ui.spacer({ flexGrow = 1 }),
			ui.label({
				text = C.T("panel.sun.encoder_conf", { value = tostring(tbl(data.conf).encoder or "—") }),
				fontSize = 10,
				color = C.theme.dim(),
			}),
		}),
		ui.label({
			text = "H.264: " .. (if tostring(encoder.h264 or "") ~= "" then tostring(encoder.h264) else C.T("panel.sun.encoder_none")),
			fontSize = 10,
			color = if good then C.theme.muted() else C.theme.dim(),
			maxLines = 1,
		}),
		ui.label({
			text = "HEVC: " .. (if tostring(encoder.hevc or "") ~= "" then tostring(encoder.hevc) else C.T("panel.sun.encoder_none")),
			fontSize = 10,
			color = if good then C.theme.muted() else C.theme.dim(),
			maxLines = 1,
		}),
		ui.label({
			text = if bad ~= "" then C.T("panel.sun.encoder_bad", { value = bad }) else C.T("panel.sun.encoder_ok"),
			fontSize = 10,
			color = if bad ~= "" then C.theme.danger() else C.theme.ok(),
			maxLines = 1,
		}),
	}, { key = "sun-encoder", width = width(C), height = 96, gap = 4, fill = C.theme.surface() })
end

-- ── sesión ───────────────────────────────────────────────────────────────

local function sessionCard(C)
	local data = sun(C)
	local session = tbl(data.session)
	local has = tonumber(session.at) ~= nil
	-- La verdad de campo: conexiones ESTABLISHED a los puertos de Sunshine.
	-- El log no registra el cierre abrupto.
	local established = tonumber(data.established) or 0
	local live = established > 0
	local text = C.T("panel.sun.session_none")
	local color = C.theme.dim()
	if has then
		if session.ended == true then
			text = C.T("panel.sun.session_ended", {
				stamp = tostring(session.stamp or "—"),
				age = age(C, session.at),
				by = tostring(session.ended_by or ""),
			})
			color = C.theme.muted()
		elseif live then
			text = C.T("panel.sun.session_active", {
				stamp = tostring(session.stamp or "—"),
				age = age(C, session.at),
			})
			color = C.theme.ok()
		else
			-- El log dice que conectó pero no hay conexión establecida: el
			-- cliente se fue sin cerrar la sesión.
			text = C.T("panel.sun.session_ended", {
				stamp = tostring(session.stamp or "—"),
				age = age(C, session.at),
				by = "sin conexión",
			})
			color = C.theme.muted()
		end
	end

	return C.kit.card({
		ui.row({ gap = 8, align = "center" }, {
			ui.label({ text = C.T("panel.sun.session_title"), fontSize = 12, fontWeight = "semibold" }),
			chip(C, if live then C.T("panel.sun.session_live") else C.T("panel.sun.session_idle"), if live then C.theme.ok() else C.theme.dim()),
		}),
		ui.label({ text = C.layout.ellipsis(text, 50), fontSize = 10, color = color, maxLines = 2 }),
	}, { key = "sun-session", width = width(C), height = 74, gap = 3, fill = C.theme.surface() })
end

-- ── config ───────────────────────────────────────────────────────────────

local function configCard(C)
	local data = sun(C)
	local conf = tbl(data.conf)
	local capture = tostring(conf.capture or "")
	local output = tostring(conf.output or "")
	local outputs = tbl(data.outputs)
	local outputOk = data.output_ok ~= false

	local warnings = {}
	for _, entry in ipairs(data.warnings or {}) do
		local key = WARN_KEY[tostring(tbl(entry).code or "")]
		if key ~= nil then
			table.insert(warnings, ui.label({
				text = C.T(key, { value = tostring(entry.value or "") }),
				fontSize = 10,
				color = C.theme.warn(),
				maxLines = 2,
			}))
		end
	end

	local children = {
		ui.row({ gap = 8, align = "center" }, {
			ui.label({ text = C.T("panel.sun.config_title"), fontSize = 12, fontWeight = "semibold" }),
			chip(C, "capture " .. (if capture ~= "" then capture else "—"), if capture == "wlr" then C.theme.ok() else C.theme.warn()),
			chip(C, "output " .. (if output ~= "" then output else "—"), if outputOk then C.theme.ok() else C.theme.warn()),
			ui.spacer({ flexGrow = 1 }),
			ui.label({
				text = C.T("panel.sun.outputs", { list = if #outputs > 0 then table.concat(outputs, ", ") else "—" }),
				fontSize = 10,
				color = C.theme.dim(),
				maxLines = 1,
			}),
		}),
	}
	for _, warning in ipairs(warnings) do
		table.insert(children, warning)
	end
	if #warnings == 0 then
		table.insert(children, ui.label({
			text = C.T("panel.sun.config_ok"),
			fontSize = 10,
			color = C.theme.ok(),
			maxLines = 1,
		}))
	end

	return C.kit.card(children, {
		key = "sun-config",
		width = width(C),
		height = math.max(80, 40 + #children * 18),
		gap = 4,
		fill = C.theme.surface(),
	})
end

-- ── cuerpo ───────────────────────────────────────────────────────────────

function M.build(C)
	return {
		body = function()
			local children = { unitCard(C) }
			local fix = fixRow(C)
			if fix ~= nil then
				table.insert(children, fix)
			end
			table.insert(children, encoderCard(C))
			table.insert(children, sessionCard(C))
			table.insert(children, configCard(C))
			return ui.column({ gap = C.G.GAP, align = "stretch", flexGrow = 1 }, children)
		end,
	}
end

return M
