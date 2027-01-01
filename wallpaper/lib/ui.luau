--!strict
-- Primitivas visuales. Las vistas de F3 componen; acá no se repiten árboles.
--
-- Reglas: colores sólo por `theme.*` (ningún hex de superficie, texto o borde),
-- medidas sólo por `tokens.*`, y la raíz del panel nunca lleva `fill` porque el
-- host dibuja la superficie y respeta la transparencia del usuario.
--
-- P10 (contrato de la familia, `references/design-system.md`):
--   - card = superficie con alpha + radio + borde hairline (nunca un bloque
--     opaco);
--   - banner de error = `error/0.16` con borde (el error se VE);
--   - loading / vacío / error salen de UNA sola función (`state`) con el mismo
--     alto, así el pie del panel no se mueve entre estados;
--   - los pares repetidos (título + subtítulo, fila de campo, fila con toggle)
--     viven acá y no se repiten en cada vista.

local tokens = require("./tokens.luau")
local theme = require("./theme.luau")
local prefs = require("./prefs.luau")

local M = {}

-- Padding vertical de una fila según la densidad elegida en Ajustes.
local function densityPadding(): number
	local density = prefs.density()
	if density == "compact" then
		return tokens.space.sm
	elseif density == "comfortable" then
		return tokens.space.lg
	end
	return tokens.space.md
end

-- Lista densa de acciones: descarta `nil` y huecos conservando el orden.
-- `#tabla` no es confiable con huecos, así que se recorren las claves numéricas.
-- Es lo que evita que un `ui.closeAction()` nil (shell sin botón de cierre)
-- se coma los botones que vienen detrás.
local function compact(actions: { any }?): { any }
	local out: { any } = {}
	if type(actions) ~= "table" then
		return out
	end
	local indexes: { number } = {}
	for key in pairs(actions) do
		if type(key) == "number" then
			indexes[#indexes + 1] = key
		end
	end
	table.sort(indexes)
	for _, index in ipairs(indexes) do
		if actions[index] ~= nil then
			out[#out + 1] = actions[index]
		end
	end
	return out
end

-- Título (y subtítulo opcional) a la izquierda, acciones a la derecha. Las
-- acciones pasan por `compact`: una lista con huecos no pierde elementos.
function M.header(title: string, subtitle: string?, actions: { any }?): any
	local leftChildren: { any } = {
		ui.label({ text = title, fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), flexGrow = 1 }),
	}
	if subtitle and subtitle ~= "" then
		table.insert(leftChildren, ui.label({ text = subtitle, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }))
	end
	local left = ui.column({ gap = tokens.space.hairline, flexGrow = 1 }, leftChildren)
	return ui.row({ gap = tokens.space.sm, align = "center", justify = "space_between" }, {
		left,
		ui.row({ gap = tokens.space.xs, align = "center" }, compact(actions)),
	})
end

-- Botón de cierre: respeta el ajuste del shell que oculta los botones de cierre,
-- así que el resultado puede ser `nil`.
--
-- CONTRATO: `nil` significa "no hay botón", y por eso NUNCA va en una lista
-- literal — `{ ui.closeAction(), otro }` deja un hueco en la posición 1 y
-- `ipairs` corta ahí, perdiendo silenciosamente todo lo que sigue. Se inserta
-- con `if x then table.insert(acciones, x) end`, o se pasa la lista tal cual a
-- `ui.header`/`ui.banner`, que compactan los huecos antes de dibujar.
function M.closeAction(tooltip: string?): any
	-- El host puede no exponer `getSetting` (API vieja) o romper dentro: un
	-- ajuste ausente vale como el default (botón visible), nunca tumba el render.
	local ok, value = pcall(function()
		return noctalia.getSetting("shell.show_close_buttons")
	end)
	if ok and value == false then
		return nil
	end
	return ui.button({
		glyph = "x",
		variant = "ghost",
		controlSize = "sm",
		tooltip = tooltip or "",
		onClick = function()
			panel.close()
		end,
	})
end

-- Bloque con título y sus hijos apilados.
function M.section(title: string, children: { any }): any
	local nodes: { any } = {
		ui.label({ text = title, fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	for _, child in ipairs(children) do
		table.insert(nodes, child)
	end
	return ui.column({ gap = tokens.gap.section, align = "stretch" }, nodes)
end

-- Título + subtítulo apilados: el par que repiten las filas de Opciones
-- (campo, opción, diagnóstico) vive una sola vez acá.
function M.textStack(title: string, description: string?): any
	local texts: { any } = {
		ui.label({ text = title, fontSize = tokens.font.body, fontWeight = "medium", color = theme.text(), maxLines = 2 }),
	}
	if description and description ~= "" then
		table.insert(texts, ui.label({ text = description, fontSize = tokens.font.small, color = theme.muted(), maxLines = 2 }))
	end
	return ui.column({ gap = tokens.space.xxs, flexGrow = 1 }, texts)
end

-- Fila Ajustes: etiqueta + descripción a la izquierda, control a la derecha.
function M.settingRow(label: string, description: string?, control: any): any
	return ui.row({ gap = tokens.space.lg, align = "center", paddingV = densityPadding() }, {
		M.textStack(label, description),
		control,
	})
end

-- Fila de formulario con el punto de "modificado" a la izquierda.
function M.formRow(label: string, control: any, modified: boolean?): any
	return ui.row({ align = "center", gap = tokens.space.md }, {
		ui.glyph({ name = if modified then "circle-filled" else "circle", size = tokens.icon.dot, color = if modified then theme.accent() else theme.dim() }),
		ui.label({ text = label, fontSize = tokens.font.body, color = theme.text(), flexGrow = 1, maxLines = 2 }),
		control,
	})
end

-- Fila con un interruptor: texto a la izquierda, toggle a la derecha.
function M.switchRow(label: string, description: string?, value: boolean, onToggle: () -> ()): any
	return ui.row({ align = "center", gap = tokens.space.md }, {
		M.textStack(label, description),
		ui.toggle({
			checked = value,
			onChange = function()
				onToggle()
			end,
		}),
	})
end

-- Tarjeta: superficie translúcida derivada del rol, nunca un bloque sólido.
-- El borde es el hairline del contrato: la profundidad la hace la línea de
-- 1 px, no una sombra ni un relleno opaco.
function M.card(children: { any }, opts: any?): any
	local p = opts or {}
	return ui.column({
		gap = p.gap or tokens.gap.field,
		padding = p.padding or densityPadding(),
		align = "stretch",
		width = p.width,
		onClick = p.onClick,
		fill = p.fill or theme.alpha("surface_container", 0.5),
		radius = p.radius or tokens.radius.md,
		border = p.border or theme.alpha("outline_variant", 0.55),
		borderWidth = p.borderWidth or 1,
		flexGrow = p.flexGrow,
	}, children)
end

-- Etiqueta corta tipo pill (resolución, purity, "en uso").
function M.chip(text: string, color: string?): any
	return ui.row({
		paddingH = tokens.space.sm,
		paddingV = tokens.space.xxs,
		gap = tokens.space.xs,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.6),
		radius = tokens.radius.pill,
		border = theme.alpha("outline_variant", 0.55),
		borderWidth = 1,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = color or theme.muted(), maxLines = 1 }),
	})
end

-- Dato grande: etiqueta, valor y detalle.
function M.metric(label: string, value: string, detail: string?): any
	return M.card({
		ui.label({ text = label, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
		ui.label({ text = value, fontSize = tokens.font.hero, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
		ui.label({ text = detail or "", fontSize = tokens.font.micro, color = theme.dim(), maxLines = 1 }),
	}, { padding = tokens.space.md })
end

-- Fila de lista: título, subtítulo y un texto a la derecha.
function M.listRow(title: string, subtitle: string, trailing: string?): any
	return ui.row({ gap = tokens.space.sm, align = "center", padding = densityPadding(), radius = tokens.radius.sm }, {
		M.textStack(title, subtitle),
		ui.label({ text = trailing or "", fontSize = tokens.font.small, color = theme.muted(), maxLines = 1 }),
	})
end

-- Aviso con tono: sin tono es neutro; error/warning/info toman el rol semántico.
-- El aviso de error es un banner `error/0.16` con borde: el error se VE, no
-- queda sólo en el log.
function M.banner(text: string, tone: string?, actions: { any }?): any
	local color = theme.border()
	local labelColor = theme.muted()
	local fill = theme.alpha("surface_container", 0.35)
	if tone == "error" then
		color, labelColor = theme.danger(), theme.danger()
		fill = theme.alpha("error", 0.16)
	elseif tone == "warning" then
		color, labelColor = theme.warn(), theme.warn()
		fill = theme.alpha(theme.warnRole(), 0.16)
	elseif tone == "info" then
		color, labelColor = theme.info(), theme.info()
		fill = theme.alpha("secondary", 0.16)
	end
	local nodes: { any } = {
		ui.label({ text = text, fontSize = tokens.font.small, color = labelColor, maxLines = 3, flexGrow = 1 }),
	}
	if actions then
		for _, action in ipairs(compact(actions)) do
			table.insert(nodes, action)
		end
	end
	return ui.row({ gap = tokens.space.sm, align = "center", padding = tokens.space.md, radius = tokens.radius.sm, fill = fill, border = color, borderWidth = 1 }, nodes)
end

-- Estado del cuerpo: UNA función para carga, vacío y error. Los tres tienen el
-- mismo alto (el del token `empty`), así el pie del panel no se mueve cuando el
-- catálogo pasa de "cargando" a "vacío" o a "error".
--
-- `kind`: "loading" | "empty" | "error".
-- `opts`: { glyph = "photo", description = "…", action = <botón de reintento> }.
function M.state(kind: string, message: string, opts: any?): any
	local o = opts or {}
	local glyph = o.glyph
	local color = theme.muted()
	local fill: string? = nil
	local border: string? = nil
	if kind == "loading" then
		glyph = glyph or "loader"
		color = theme.dim()
	elseif kind == "error" then
		glyph = glyph or "alert-circle"
		color = theme.danger()
		-- El error se VE: superficie `error/0.16` con borde, no sólo texto.
		fill = theme.alpha("error", 0.16)
		border = theme.danger()
	else
		glyph = glyph or "inbox"
	end
	local nodes: { any } = {
		ui.glyph({ name = glyph, size = tokens.icon.xl, color = color }),
	}
	if message and message ~= "" then
		table.insert(nodes, ui.label({ text = message, fontSize = tokens.font.label, color = color, maxLines = 3, textAlign = "center" }))
	end
	if o.description and o.description ~= "" then
		table.insert(nodes, ui.label({ text = o.description, fontSize = tokens.font.small, color = theme.muted(), maxLines = 3, textAlign = "center" }))
	end
	if o.action ~= nil then
		table.insert(nodes, o.action)
	end
	return ui.column({
		gap = tokens.space.xs,
		height = tokens.layout.empty,
		align = "center",
		justify = "center",
		fill = fill,
		border = border,
		borderWidth = if border ~= nil then 1 else nil,
	}, nodes)
end

-- Pie de panel: atajos o conteo de items.
function M.footer(text: string): any
	return ui.row({ gap = tokens.space.sm, align = "center", paddingV = tokens.space.xs }, {
		ui.label({ text = text, fontSize = tokens.font.small, color = theme.muted(), maxLines = 1, flexGrow = 1 }),
	})
end

function M.spacer(): any
	return ui.spacer({ flexGrow = 1 })
end

-- Selector de vista: la pestaña activa se marca con `selected`, no con una
-- píldora de color primario (una fila de 5–7 tabs pesa como un botón de acción).
function M.tabs(items: { { value: string, label: string } }, active: string, onSelect: (string) -> ()): any
	local buttons: { any } = {}
	for _, item in ipairs(items) do
		table.insert(buttons, ui.button({
			text = item.label,
			variant = "ghost",
			selected = item.value == active,
			controlSize = "sm",
			onClick = function()
				onSelect(item.value)
			end,
		}))
	end
	return ui.row({ gap = tokens.space.xs, align = "center" }, buttons)
end

-- Miniatura + pie: la celda del carrusel, la tarjeta de la grilla y el
-- resultado de Wallhaven. Sin ruta dibuja el hueco del mismo tamaño para que la
-- tira no salte cuando la miniatura todavía no está decodificada. El hueco es
-- una superficie translúcida del tema, no un bloque opaco.
function M.imageCard(path: string?, width: number, height: number, label: string): any
	local preview = path and ui.image({ path = path, width = width, height = height, radius = tokens.radius.sm, fit = "cover" })
		or ui.box({ width = width, height = height, radius = tokens.radius.sm, fill = theme.alpha("surface_container", 0.35) })
	return ui.column({ gap = tokens.space.xs, align = "center", flexGrow = 1 }, {
		preview,
		ui.label({ text = label, fontSize = tokens.font.small, color = theme.muted(), maxWidth = width, maxLines = 1, textAlign = "center" }),
	})
end

-- Paginador de Wallhaven: `page`/`total`, deshabilitado en los extremos.
function M.pager(page: number, total: number, onPrev: () -> (), onNext: () -> ()): any
	return ui.row({ gap = tokens.space.sm, align = "center", justify = "center" }, {
		ui.button({ glyph = "chevron-left", variant = "ghost", controlSize = "sm", enabled = page > 1, onClick = onPrev }),
		ui.label({ text = tostring(page) .. " / " .. tostring(total), fontSize = tokens.font.small, color = theme.muted() }),
		ui.button({ glyph = "chevron-right", variant = "ghost", controlSize = "sm", enabled = page < total, onClick = onNext }),
	})
end

return M
