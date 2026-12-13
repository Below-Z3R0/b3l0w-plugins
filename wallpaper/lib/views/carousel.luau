--!nonstrict
-- Vista carrusel (coverflow horizontal). No tiene estado propio: lee el foco y
-- la disposición de `ctx.S`, y dibuja la tira completa con el wallpaper enfocado
-- al centro. Los vecinos encogen con la distancia; la animación la maneja
-- `screen.frameTick` con `M.signature`.

local M = {}

-- El cromo (padding, recorte, zonas de hover) y el alto salen de `ctx.size`
-- (panel_size): la misma cuenta que la grilla y el service.
local compat = require("../compat.luau")
-- El viejo cortaba a 22 codepoints: el Workshop tiene títulos largos y el host
-- no recorta solo.
local TITLE_MAX = 22

local function clamp(value: number, lo: number, hi: number): number
	return math.max(lo, math.min(hi, value))
end

-- Corte por codepoints: nunca parte un carácter multibyte.
local function truncate(text: string, max: number): string
	local length = utf8.len(text)
	if not length or length <= max then
		return text
	end
	local cut = utf8.offset(text, max)
	if not cut then
		return text
	end
	return string.sub(text, 1, cut - 1) .. "…"
end

-- Cuántos wallpapers se ven (3 o 5, siempre impar: el enfocado al centro).
function M.slots(ctx: any): number
	local value = tonumber(ctx.layoutFor("carousel").slots) or 5
	if value % 2 == 0 then
		value += 1
	end
	return math.max(3, math.min(5, value))
end

function M.gap(ctx: any): number
	return clamp(ctx.spacing(), 0, 100)
end

function M.radius(ctx: any): number
	return math.floor(M.slots(ctx) / 2)
end

-- (ancho del panel, ancho de celda) según la configuración vigente. La cuenta
-- vive en `lib/panel_size` porque el service la necesita igual.
function M.geometry(ctx: any): (number, number)
	local conf = ctx.layoutFor("carousel")
	return ctx.size.carousel(M.slots(ctx), M.gap(ctx), tonumber(conf.w) or 0, math.floor(tonumber(conf.panel_w) or 0))
end

function M.slotWidth(ctx: any): number
	local _, cell = M.geometry(ctx)
	-- La tira COMPLETA tiene que entrar en el ancho real: si la entrada abierta
	-- no es la que pide la configuración, se achica la celda antes que dejar
	-- que el host recorte la última tarjeta.
	return ctx.size.fitStrip(ctx.width, M.slots(ctx), M.gap(ctx), cell, 48)
end

function M.slotHeight(ctx: any, width: number): number
	local fixed = tonumber(ctx.layoutFor("carousel").h) or 0
	return ctx.size.cardHeight(width, fixed, ctx.minimal())
end

-- Coverflow: caída de tamaño por distancia. `spacing` 0 = todas parecidas,
-- 100 = muy separadas.
function M.focusScale(ctx: any, distance: number): number
	local k = 0.08 + (M.gap(ctx) / 100) * 0.47
	return math.max(0.50, 1 / (1 + k * distance))
end

-- Firma de anchos: el frameTick sólo repinta cuando cambia al menos 1 px.
function M.signature(ctx: any, focus: number): string
	local slot_w = M.slotWidth(ctx)
	local base = math.floor(focus)
	local out: { string } = {}
	local radius = M.radius(ctx)
	for slot = 1, M.slots(ctx) do
		local index = base + 1 - radius + (slot - 1)
		local distance = math.abs((index - 1) - focus)
		out[#out + 1] = tostring(math.floor(slot_w * M.focusScale(ctx, distance)))
	end
	return table.concat(out, ",")
end

local function still(ctx: any, item: any, width: number, height: number): any
	local path = item.thumb or item.preview
	if type(path) == "string" and path ~= "" then
		return ui.image({ path = path, width = width, height = height, radius = ctx.tokens.radius.sm, fit = "cover" })
	end
	return ui.column({
		width = width,
		height = height,
		radius = ctx.tokens.radius.sm,
		align = "center",
		justify = "center",
		gap = ctx.tokens.space.xs,
	}, {
		ui.glyph({ name = "photo", size = 18, color = ctx.theme.dim() }),
		ui.label({ text = ctx.tr("panel.no_thumb"), fontSize = ctx.tokens.font.micro, color = ctx.theme.muted(), maxLines = 2, textAlign = "center" }),
	})
end

-- Marco: el borde es el estado (foco, selección, aplicado, pureza, GPU). Va
-- DENTRO del tamaño pedido: la imagen descuenta padding y borde, así la celda
-- mide exacto y la tira no se sale del panel.
local function frame(ctx: any, item: any, width: number, height: number, focused: boolean, alpha: number?, onClick: () -> ()): any
	local selected = ctx.isSelected(tostring(item.id))
	local applied = ctx.current == item.id
	local border = ctx.theme.border()
	local borderWidth = 1
	if focused or selected then
		border = ctx.theme.accent()
	end
	if applied then
		border = ctx.theme.ok()
	end
	local compat_warn = compat.warns_item(item, ctx.status, ctx.store.show_compat_warning)
	if item.purity == "nsfw" then
		border, borderWidth = ctx.theme.danger(), 3
	elseif item.purity == "sketchy" then
		border, borderWidth = ctx.theme.warn(), 2
	elseif compat_warn then
		-- Escena convertida a MP4: se reproduce el video, sin interactividad.
		border, borderWidth = ctx.theme.warn(), 2
	elseif focused or selected then
		borderWidth = 2
	elseif applied then
		borderWidth = 2
	end
	local blocked = ctx.blocked(tostring(item.id))
	local tooltip: string? = nil
	if blocked then
		tooltip = ctx.tr("panel.gpu_badge", { pct = tostring(math.floor(tonumber(blocked.busy_pct) or 0)) })
	elseif compat_warn then
		tooltip = ctx.tr("panel.compat_badge")
	end
	local inset = 2 * 3 + 2 * borderWidth
	local img_w = math.max(24, width - inset)
	local img_h = math.max(16, height - inset)
	return ui.column({
		key = tostring(item.id) .. "/f",
		padding = 3,
		radius = ctx.tokens.radius.lg,
		align = "center",
		justify = "center",
		border = border,
		borderWidth = borderWidth,
		fill = if applied then ctx.theme.alpha("primary", 0.12) else ctx.theme.alpha("surface", 0),
		tooltip = tooltip,
		opacity = alpha or 1,
		onClick = onClick,
	}, { still(ctx, item, img_w, img_h) })
end

local function caption(ctx: any, item: any, applied: boolean, width: number): any
	local marks: { any } = {}
	if ctx.isFavorite(tostring(item.id)) then
		marks[#marks + 1] = ui.glyph({ name = "star-filled", size = ctx.tokens.icon.xs, color = ctx.theme.accent() })
	end
	if ctx.blocked(tostring(item.id)) then
		marks[#marks + 1] = ui.glyph({ name = "alert-triangle", size = ctx.tokens.icon.xs, color = ctx.theme.danger() })
	elseif ctx.isSelected(tostring(item.id)) then
		marks[#marks + 1] = ui.glyph({ name = "check", size = ctx.tokens.icon.sm, color = ctx.theme.accent() })
	end
	marks[#marks + 1] = ui.label({
		text = truncate(ctx.itemTitle(item), TITLE_MAX),
		fontSize = ctx.tokens.font.body,
		color = if applied then ctx.theme.accent() else ctx.theme.text(),
		maxLines = 1,
		maxWidth = math.max(80, width),
		flexGrow = 1,
	})
	return ui.row({ gap = ctx.tokens.space.xs, align = "center" }, marks)
end

-- Una celda de la tira. `slot_w`/`slot_h` miden el hueco; el marco de adentro
-- escala con el foco y la celda no cambia de tamaño (si no, la tira se mueve).
local function cell(ctx: any, item: any, width: number, height: number, alpha: number?, focused: boolean?, index: number?, node_key: string?): any
	local on_click = function()
		if focused == true or index == nil then
			ctx.activate(item)
		else
			ctx.focusTo(index)
		end
	end
	return ui.column({
		key = node_key or tostring(item.id),
		width = width,
		height = height,
		align = "center",
		justify = "center",
		onHover = function(state: any)
			local id = tostring(item.id)
			ctx.S.hoverId = if state == "true" then id elseif ctx.S.hoverId == id then nil else ctx.S.hoverId
		end,
	}, { frame(ctx, item, width, height, focused == true, alpha, on_click) })
end

-- Placeholder del borde del catálogo: repite el wallpaper extremo con alfa
-- bajo para que la tira se vea completa y el foco quede centrado. Lleva una
-- key propia: repetir la del wallpaper real rompía `revealKey` y los tests.
local function edge_placeholder(ctx: any, item: any, slot_w: number, slot_h: number, slot: number): any
	if item == nil then
		return ui.column({ key = "ph-" .. tostring(slot), width = slot_w, height = slot_h }, {})
	end
	return cell(ctx, item, slot_w, slot_h, 0.35, false, -1, "ph-" .. tostring(slot))
end

function M.body(ctx: any): any
	local items = ctx.items
	local total = #items
	if total == 0 then
		return ui.column({ align = "center", justify = "center", padding = ctx.tokens.space.xl }, {
			ui.label({ text = ctx.tr("panel.no_wallpapers"), fontSize = ctx.tokens.font.label, color = ctx.theme.muted(), maxLines = 2 }),
		})
	end

	-- Clamp en float: redondear acá pisaba el spring (S.focus volvía a 0 en
	-- cada render y el foco nunca cruzaba 0.5).
	local center = math.max(0, math.min(ctx.S.focus, total - 1))
	ctx.S.focus = center
	local slots = M.slots(ctx)
	local radius = M.radius(ctx)
	local slot_w = M.slotWidth(ctx)
	local slot_h = M.slotHeight(ctx, slot_w)
	local gap = M.gap(ctx)
	local minimal = ctx.minimal()

	local tiles: { any } = {}
	local center_index = math.floor(center) + 1
	for slot = 1, slots do
		local index = center_index - radius + (slot - 1)
		local item = items[index]
		local distance = if item then math.abs((index - 1) - center) else math.abs(slot - (radius + 1))
		local scale = M.focusScale(ctx, distance)
		local width = math.max(48, math.floor(slot_w * scale))
		local height = math.max(24, math.floor(slot_h * scale))
		local alpha = 1
		if ctx.S.warm then
			-- Frame invisible a tamaño máximo: el host decodifica la imagen al
			-- crear el nodo y después achicar no vuelve a decodificar.
			width, height, alpha = slot_w, slot_h, 0
		end
		if item then
			tiles[#tiles + 1] = cell(ctx, item, width, height, alpha, distance < 0.5, index - 1)
		else
			local borde = if index < 1 then items[1] else items[#items]
			tiles[#tiles + 1] = edge_placeholder(ctx, borde, slot_w, slot_h, slot)
		end
	end

	local strip = ui.row({ align = "center", justify = "center", gap = gap, height = slot_h, flexGrow = 1 }, tiles)
	local function zone(direction: number, width: number): any
		return ui.column({
			key = "wh-edge-" .. tostring(direction),
			width = width,
			height = slot_h,
			align = "center",
			justify = "center",
			onHover = function(state: any)
				if state == "true" then
					ctx.S.hoverDir = direction
				elseif ctx.S.hoverDir == direction then
					ctx.S.hoverDir = 0
				end
			end,
		}, {})
	end
	local row = ui.row({ align = "center", justify = "space_between", gap = 0 }, {
		zone(-1, ctx.size.EDGE_W),
		strip,
		zone(1, ctx.size.EDGE_W),
	})

	local focused = math.max(0, math.min(math.floor(ctx.S.focusTo + 0.5), total - 1))
	local progress_on = ctx.layoutFor("carousel").progress ~= false
	-- La barra sólo en el flotante; en compacto queda el contador N/total.
	local show_bar = progress_on and ctx.mode ~= "compact"
	local kids: { any } = { row }
	local footer: { any } = {}
	-- El contador/barra sólo en full: en minimal la imagen manda y el pie
	-- le roba alto a la tarjeta.
	if progress_on and not minimal then
		if show_bar then
			footer[#footer + 1] = ui.progress({
				progress = if total <= 1 then 0 else focused / math.max(1, total - 1),
				height = 2,
				radius = 1,
				width = ctx.width - 2 * ctx.size.PAD_H - ctx.size.CROP,
			})
		end
		footer[#footer + 1] = ui.label({
			text = tostring(focused + 1) .. "/" .. tostring(total),
			fontSize = ctx.tokens.font.micro,
			color = ctx.theme.muted(),
			maxLines = 1,
		})
	end
	if progress_on and not minimal then
		kids[#kids + 1] = ui.row({ align = "center", gap = ctx.tokens.space.md }, footer)
	end
	if not minimal then
		local item = items[focused + 1]
		if item then
			kids[#kids + 1] = caption(ctx, item, ctx.current == item.id, slot_w)
		end
	end
	return ui.column({ gap = ctx.tokens.space.lg, align = "stretch" }, kids)
end

return M
