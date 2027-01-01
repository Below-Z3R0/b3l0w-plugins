--!strict
-- Primitivas visuales del panel: estados, filas y composicion.
--
-- Ninguna funcion lee estado global: todo entra por props explicitas. El
-- color sale de theme (roles), el espaciado de tokens: ninguna vista escribe
-- un número de gap/padding ni un color.
--
-- Los estados (carga/vacio/error) son UNA sola funcion (`state`): así el pie
-- no se mueve entre estados y el alto es el mismo que el del cuerpo.

local theme = require("./theme.luau")
local tokens = require("./tokens.luau")

local M = {}

-- `props` gana sobre la geometría de la primitiva; el gap interno no.
local function merge(base: any, extra: any?): any
	local out: any = {}
	for key, value in pairs(base) do
		out[key] = value
	end
	for key, value in pairs(extra or {}) do
		out[key] = value
	end
	return out
end

-- El boton de cerrar: si el shell lo apago, no se dibuja.
--
-- `getSetting` puede no existir (API vieja) o romper dentro: un ajuste
-- ausente vale como el default (boton visible), nunca tumba el render.
function M.closeAction(tooltip: string?): any
	local visible = true
	local ok, value = pcall(function()
		return noctalia.getSetting("shell.show_close_buttons")
	end)
	if ok and value == false then
		visible = false
	end
	if not visible then
		return nil
	end
	return ui.button({
		glyph = "x",
		variant = "ghost",
		controlSize = "sm",
		tooltip = tooltip or "",
		onClick = function()
			if panel and panel.close then
				panel.close()
			end
		end,
	})
end

-- ── estados ──────────────────────────────────────────────────────────
--
-- Una sola funcion para carga, vacio y error: mismo alto que el cuerpo (el
-- pie no se mueve), glifo + título + descripcion y `Retry` en `sm`.
-- El error se ve en la UI (banner error/0.16 con borde), no solo en el log.
--
-- `props.kind`: "loading" | "empty" | "error"
-- `props.title` / `props.description`: el copy (ya traducido).
-- `props.retryText` + `props.onRetry`: el boton de reintento.
-- `props.height`: el alto del cuerpo (para que el pie no salte).
function M.state(props: any): any
	local p = props or {}
	local kind = p.kind or "empty"

	local glyph = p.glyph
	if glyph == nil then
		if kind == "loading" then
			glyph = "loader"
		elseif kind == "error" then
			glyph = "alert-circle"
		else
			glyph = "music"
		end
	end

	local tone = theme.muted()
	if kind == "error" then
		tone = theme.danger()
	elseif kind == "loading" then
		tone = theme.dim()
	end

	local nodes: { any } = {
		ui.glyph({ name = glyph, size = p.size or tokens.icon.lg, color = tone }),
	}
	if p.title ~= nil and p.title ~= "" then
		table.insert(nodes, ui.label({
			text = p.title,
			fontSize = tokens.font.label,
			fontWeight = "bold",
			color = if kind == "error" then theme.danger() else theme.text(),
			textAlign = "center",
			maxLines = 2,
		}))
	end
	if p.description ~= nil and p.description ~= "" then
		table.insert(nodes, ui.label({
			text = p.description,
			fontSize = tokens.font.body,
			color = theme.muted(),
			textAlign = "center",
			maxLines = 3,
		}))
	end
	if p.onRetry ~= nil then
		table.insert(nodes, ui.button({
			text = p.retryText or noctalia.tr("panel.retry"),
			controlSize = "sm",
			variant = "secondary",
			onClick = p.onRetry,
		}))
	end

	local body: any = ui.column({
		gap = tokens.gap.field,
		align = "center",
		justify = "center",
		padding = tokens.space.lg,
	}, nodes)

	if kind == "error" then
		-- Banner de error: superficie del error con borde, no un bloque opaco.
		body = ui.column({
			gap = tokens.gap.field,
			align = "stretch",
			padding = tokens.space.md,
			fill = theme.errorFill(),
			radius = tokens.radius.md,
			border = theme.errorBorder(),
			borderWidth = 1,
		}, { body })
	end

	return ui.column({
		gap = tokens.gap.section,
		align = "center",
		justify = "center",
		height = p.height,
		padding = tokens.space.lg,
	}, { body })
end

-- ── primitivas de composicion ────────────────────────────────────────
--
-- Una vista no arma una fila con `gap` numerico: pide la primitiva y esta
-- fija el espaciado una sola vez.

-- Fila de trabajo: input + botones a la derecha.
function M.toolbar(children: { any }, props: any?): any
	return ui.row(merge({ gap = tokens.gap.row, align = "center" }, props), children)
end

-- Fila de botones hermanos (apply/save/cancel): el gap más ajustado.
function M.actions(children: { any }, props: any?): any
	return ui.row(merge({ gap = tokens.gap.inline, align = "center" }, props), children)
end

-- Fila de lista: mismo padding y gap en todas las listas del plugin.
function M.listRow(children: { any }, props: any?): any
	return ui.row(merge({
		gap = tokens.gap.row,
		paddingH = tokens.space.md,
		paddingV = tokens.space.sm,
		align = "center",
		radius = tokens.radius.sm,
	}, props), children)
end

-- Tarjeta: superficie del host con alpha, nunca un bloque opaco.
function M.card(children: { any }, props: any?): any
	return ui.column(merge({
		gap = tokens.gap.field,
		padding = tokens.space.md,
		align = "stretch",
		fill = theme.cardFill(),
		radius = tokens.radius.md,
		border = theme.hairline(),
		borderWidth = 1,
	}, props), children)
end

return M
