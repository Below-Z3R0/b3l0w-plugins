--!nocheck
-- Spec de la geometría pura. El runner inlina keys + panel_size.

local checks = 0

local function eq(actual: any, expected: any, label: string)
	checks += 1
	if actual ~= expected then
		error(label .. ": esperaba " .. tostring(expected) .. ", obtuve " .. tostring(actual), 2)
	end
end

local function ok(condition: boolean, label: string)
	checks += 1
	if not condition then
		error(label, 2)
	end
end

-- ── escalera ───────────────────────────────────────────────────────────

local tiers = size.tiers()
eq(#tiers, 12, "escalera: 12 escalones entre 800 y 1900")
eq(tiers[1], 800, "escalera: primer escalón")
eq(tiers[#tiers], 1900, "escalera: último escalón")
eq(tiers[2] - tiers[1], 100, "escalera: paso de 100 px")
eq(size.MIN_W, 800, "escalera: MIN_W")
eq(size.MAX_W, 1900, "escalera: MAX_W")
eq(size.STEP, 100, "escalera: STEP")
eq(size.BASE_W, 1500, "escalera: escalón base")

-- La copia no expone la tabla interna.
local copia = size.tiers()
copia[1] = 0
eq(size.tiers()[1], 800, "escalera: tiers() devuelve copia")

-- Todo escalón es punto fijo de tierFor.
local alineados = true
for _, width in ipairs(tiers) do
	if size.tierFor(width) ~= width then
		alineados = false
	end
end
ok(alineados, "escalera: cada escalón es punto fijo de tierFor")

-- ── tierFor ────────────────────────────────────────────────────────────

eq(size.tierFor(799), 800, "tierFor: recorte inferior")
eq(size.tierFor(800), 800, "tierFor: borde inferior")
eq(size.tierFor(801), 900, "tierFor: redondeo hacia arriba")
eq(size.tierFor(1001), 1100, "tierFor: segundo escalón superior")
eq(size.tierFor(1500), 1500, "tierFor: escalón base")
eq(size.tierFor(1501), 1600, "tierFor: apenas encima del base")
eq(size.tierFor(2500), 1900, "tierFor: recorte superior")

-- ── entryFor ───────────────────────────────────────────────────────────

eq(size.entryFor(1500), "b3l0w/wallpaper:panel", "entryFor: el base es la entrada histórica")
eq(size.entryFor(800), "b3l0w/wallpaper:panel_w800", "entryFor: escalón oculto")
eq(size.entryFor(1900), "b3l0w/wallpaper:panel_w1900", "entryFor: último escalón")

local unicos: { [string]: boolean } = {}
local distintos = true
for _, width in ipairs(tiers) do
	local entry = size.entryFor(width)
	if unicos[entry] then
		distintos = false
	end
	unicos[entry] = true
end
ok(distintos, "entryFor: una entrada distinta por escalón")
ok(unicos["b3l0w/wallpaper:panel"] == true, "entryFor: el base usa base_panel")

-- ── celdas ─────────────────────────────────────────────────────────────

eq(size.maxCellIn(1500, 5, 8), 274, "maxCellIn: 5 celdas en el panel base")
eq(size.maxCellIn(1500, 3, 8), 462, "maxCellIn: 3 celdas entran más anchas")
eq(size.maxCellIn(1500, 5, 4), 277, "maxCellIn: menos gap, más celda")
eq(size.maxCellIn(800, 5, 100), 80, "maxCellIn: piso de 80 px")
eq(size.maxCard(5, 8), 354, "maxCard: tope con 5 celdas")
eq(size.maxCard(3, 8), 596, "maxCard: tope con 3 celdas")

-- ── carrusel ───────────────────────────────────────────────────────────

local w5, c5 = size.carousel(5, 8, 0, 0)
eq(w5, 1500, "carousel: 5 celdas de 268 entran en 1500")
eq(c5, 268, "carousel: celda automática")

local w3, c3 = size.carousel(3, 8, 0, 0)
eq(w3, 1000, "carousel: 3 celdas piden un panel más chico")
eq(c3, 268, "carousel: la celda automática no cambia al pasar a 3")

local wide_w, wide_c = size.carousel(5, 8, 300, 0)
eq(wide_w, 1700, "carousel: tarjeta ancha estira el panel")
eq(wide_c, 300, "carousel: la tarjeta pedida se respeta")

local huge_w, huge_c = size.carousel(5, 8, 9999, 0)
eq(huge_w, 1900, "carousel: el panel no pasa del máximo")
eq(huge_c, 354, "carousel: la tarjeta se recorta al tope del panel más ancho")

local fixed_w, fixed_c = size.carousel(5, 8, 0, 1200)
eq(fixed_w, 1200, "carousel: panel_w fijado manda")
eq(fixed_c, 214, "carousel: las celdas se reparten en el ancho fijado")

local odd_w, odd_c = size.carousel(5, 8, 0, 1350)
eq(odd_w, 1400, "carousel: panel_w no alineado sube al escalón")
ok(odd_c > 0, "carousel: celda positiva con panel no alineado")

-- ── grilla ─────────────────────────────────────────────────────────────

eq(size.grid(0), 1500, "grid: automático usa el escalón base")
eq(size.grid(1000), 1000, "grid: respeta su propio ancho")
eq(size.grid(799), 1500, "grid: por debajo del mínimo usa el base")
eq(size.grid(2000), 1900, "grid: por encima del máximo recorta")

-- Invariante: cualquier ancho de grilla sale en la escalera.
local en_escalera = true
for _, panel_w in ipairs({ 0, 850, 1000, 1250, 1500, 1777, 1900 }) do
	local width = size.grid(panel_w)
	if size.tierFor(width) ~= width then
		en_escalera = false
	end
end
ok(en_escalera, "grid: el ancho calculado siempre existe en la escalera")

print("   " .. tostring(checks) .. "/" .. tostring(checks) .. " checks OK")
print("  OK")
