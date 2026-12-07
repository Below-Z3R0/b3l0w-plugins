--!strict
-- Geometría del ancho del panel. Pura a propósito: no lee el store ni toca la UI.
--
-- La comparten el panel (para dibujar), el service (para publicar qué entrada
-- hay que abrir) y el widget (para abrir la misma), así que los tres calculan
-- lo mismo y no hay dos fuentes de verdad.
--
-- Por qué existe: el host es dueño del tamaño del panel y NO se puede cambiar
-- en runtime (el API de `panel` no tiene `setWidth` y el manifiesto sólo acepta
-- un entero o "fill"). Por eso el ancho es una ESCALERA de entries, una por
-- escalón de 100 px entre 800 y 1900, y hay que elegir la entrada ANTES de
-- abrir: cerrar y reabrir desde la CLI pierde la barra de origen.

local keys = require("./keys.luau")

local M = {}

-- Escalera.
M.MIN_W = 800
M.MAX_W = 1900
M.STEP = 100
-- Escalón base: el único entry visible en el launcher (ver plugin.toml).
M.BASE_W = 1500
-- Cromo del panel: padding vertical, lo que el host recorta del ancho y las
-- zonas de scroll a cada lado de la tira.
M.PAD_H = 16
M.CROP = 12
M.EDGE_W = 26
-- Ancho de celda cuando el usuario no fija uno: el que entra con 5 celdas en el
-- panel base. Fijo a propósito: al pasar de 5 a 3 wallpapers las tarjetas
-- conservan su tamaño y lo que cambia es el panel.
M.CELL_AUTO = 268

local TIERS: { number } = {}
for width = M.MIN_W, M.MAX_W, M.STEP do
	TIERS[#TIERS + 1] = width
end

-- La escalera completa, para el manifiesto y la UI.
function M.tiers(): { number }
	local copy: { number } = {}
	for index, width in ipairs(TIERS) do
		copy[index] = width
	end
	return copy
end

-- El escalón más chico que contiene un ancho pedido.
function M.tierFor(width: number): number
	if width <= M.MIN_W then
		return M.MIN_W
	end
	if width >= M.MAX_W then
		return M.MAX_W
	end
	local steps = math.ceil((width - M.MIN_W) / M.STEP)
	return math.min(M.MAX_W, M.MIN_W + steps * M.STEP)
end

-- El id de la entrada de panel que sirve ese ancho. El escalón base es
-- `base_panel` (la entrada histórica); el resto, `panel_w<N>`.
function M.entryFor(width: number): string
	if width == M.BASE_W then
		return keys.base_panel
	end
	return keys.id .. ":panel_w" .. tostring(width)
end

-- Celda mínima: por debajo de esto la miniatura no se lee.
M.CELL_MIN = 80

-- Un conteo de celdas usable: entero positivo y finito. `slots` llega de la UI
-- (`carouselSlots()`), así que puede venir 0, negativo o NaN; con esos valores
-- la división de `maxCellIn` daría infinito o NaN.
local function cellCount(slots: number): number?
	if slots ~= slots or slots == math.huge or slots == -math.huge or slots < 1 then
		return nil
	end
	return slots
end

-- La celda más ancha que entra en un panel de `width` px con `slots` celdas.
function M.maxCellIn(width: number, slots: number, gap: number): number
	local count = cellCount(slots)
	if count == nil then
		-- Sin celdas no hay reparto: un ancho infinito no es un ancho.
		return M.CELL_MIN
	end
	-- Un gap NaN contaminaría toda la cuenta; se trata como 0.
	local step = if gap ~= gap then 0 else gap
	local inner = width - 2 * M.PAD_H - M.CROP
	local available = inner - 2 * M.EDGE_W - (count - 1) * step
	return math.max(M.CELL_MIN, math.floor(available / count))
end

-- Ancho de la tira completa: celdas más gaps. Es la cuenta que el host usa
-- para recortar, así que es LA que tiene que entrar.
function M.strip(slots: number, gap: number, cell: number): number
	local count = cellCount(slots) or 0
	local step = if gap ~= gap then 0 else math.max(0, gap)
	local width = if cell ~= cell or cell < 0 then 0 else cell
	return count * width + math.max(0, count - 1) * step
end

-- Presupuesto real de la tira: lo que queda del panel después del padding, el
-- recorte del host y las zonas de hover a cada lado.
function M.stripBudget(width: number): number
	return math.max(0, width - 2 * M.PAD_H - M.CROP - 2 * M.EDGE_W)
end

-- ¿Entra la tira entera en el panel?
function M.fits(width: number, slots: number, gap: number, cell: number): boolean
	return M.strip(slots, gap, cell) <= M.stripBudget(width)
end

-- Ancho de celda que garantiza `slots` tarjetas completas: recorta el pedido
-- al presupuesto en vez de dejar que el host corte la última.
function M.fitStrip(width: number, slots: number, gap: number, want: number, minimum: number?): number
	local count = cellCount(slots) or 1
	local step = if gap ~= gap then 0 else math.max(0, gap)
	local floorW = math.max(1, math.floor(minimum or M.CELL_MIN))
	local budget = M.stripBudget(width) - (count - 1) * step
	local ceiling = math.floor(budget / count)
	local cell = math.min(want, ceiling)
	if cell ~= cell then
		cell = floorW
	end
	return math.max(floorW, cell)
end

-- Tope del control de ancho de tarjeta: lo que entra en el panel más ancho.
function M.maxCard(slots: number, gap: number): number
	return M.maxCellIn(M.MAX_W, slots, gap)
end

-- Celda más ancha que la grilla puede dibujar en un panel de `width`: el mismo
-- reparto de `grid.cellWidths` con el piso de columnas, contando su relleno
-- propio (`GRID_PAD_H`) y el gap entre celdas. Es el tope honesto de su slider:
-- elegirlo da exactamente esa celda, no una 4 px más ancha.
function M.gridCellIn(width: number, gap: number, grid_pad: number): number
	-- Ancho no finito: no hay panel que repartir. Un tope chico y finito es lo
	-- único que el slider puede usar sin convertirse en `inf` ni en `NaN`.
	if width ~= width or width == math.huge or width == -math.huge then
		return M.CARD_MIN_H
	end
	local step = if gap ~= gap then M.GRID_GAP else math.max(0, gap)
	local pad = if grid_pad ~= grid_pad then 0 else math.max(0, grid_pad)
	local inner = width - 2 * M.PAD_H - 2 * pad
	local usable = math.max(1, inner - (M.COLUMNS_MIN - 1) * step)
	-- Mismo reparto del resto que la grilla: la primera celda se lleva el +1 px.
	local base = math.max(1, math.floor(usable / M.COLUMNS_MIN))
	local extra = math.max(0, usable - base * M.COLUMNS_MIN)
	return base + (if extra > 0 then 1 else 0)
end

-- Alto de tarjeta. `fixed` (h configurado por el usuario) manda SIEMPRE que sea
-- un alto usable, acotado al rango del control (`CARD_MIN_H`..`CARD_MAX_H`: el
-- store acepta h hasta 900, pero una tarjeta más alta que 420 no entra en el
-- panel). El auto (9:16 del ancho) tiene el mismo rango: piso `CARD_MIN_H` y
-- tope `CARD_MAX_H` (en minimal, además, el tope del auto `MINIMAL_AUTO_H`),
-- así el alto que dibuja la vista siempre es representable por su slider.
M.CARD_MIN_H = 40
M.CARD_MAX_H = 420
M.CARD_RATIO = 9 / 16
M.MINIMAL_AUTO_H = 140
-- Alias histórico: lo leen copias fuera del árbol (plugin instalado, otros
-- worktrees); el nombre nuevo es el que manda.
M.MINIMAL_CARD_MAX = M.MINIMAL_AUTO_H
-- Piso de columnas de la grilla: lo usan la vista y el tope de su slider.
M.COLUMNS_MIN = 2
-- Gap entre celdas de la grilla: la vista lo toma de acá (`grid.TILE_GAP`) y es
-- el fallback de `gridCellIn` con un gap inválido, para que las dos cuentas den
-- el mismo tope.
M.GRID_GAP = 4

function M.cardHeight(width: number, fixed: number, minimal: boolean): number
	if fixed >= M.CARD_MIN_H then
		return math.min(fixed, M.CARD_MAX_H)
	end
	-- Ancho no finito: NaN y -inf no describen una celda, así que se tratan
	-- como 1 px y el piso CARD_MIN_H se encarga; +inf lo acota el tope del
	-- control (420/140), que corre después.
	local span = if width == width and width ~= -math.huge then width else 1
	local auto = math.max(M.CARD_MIN_H, math.floor(math.max(1, span) * M.CARD_RATIO))
	if minimal then
		return math.min(auto, math.min(M.MINIMAL_AUTO_H, M.CARD_MAX_H))
	end
	return math.min(auto, M.CARD_MAX_H)
end

-- (ancho del panel, ancho de celda) para el carrusel:
--
--   panel = celdas * celda + gaps + zonas de scroll + padding
--
-- El conteo fija el tamaño base (3 pide un panel más chico que 5) y el ancho de
-- tarjeta lo alarga o lo achica. Con `panel_w` fijado manda ése y las tarjetas
-- se reparten.
function M.carousel(slots: number, gap: number, card_w: number, panel_w: number): (number, number)
	if panel_w >= M.MIN_W then
		local width = M.tierFor(panel_w)
		local ceiling = M.maxCellIn(width, slots, gap)
		if card_w >= 80 then
			return width, math.min(card_w, ceiling)
		end
		return width, ceiling
	end
	local ceiling = M.maxCellIn(M.MAX_W, slots, gap)
	local cell = if card_w >= 80 then math.min(card_w, ceiling) else math.min(M.CELL_AUTO, ceiling)
	local needed = slots * cell + (slots - 1) * gap + 2 * M.EDGE_W + 2 * M.PAD_H + M.CROP
	return M.tierFor(needed), cell
end

-- Ancho del panel de la grilla: la grilla no usa la tira, así que su ancho sale
-- de su propio control (0 = escalón base).
function M.grid(panel_w: number): number
	return if panel_w >= M.MIN_W then M.tierFor(panel_w) else M.BASE_W
end

return M
