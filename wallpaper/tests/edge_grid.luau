--!nocheck
-- Spec de borde de la geometría de la grilla: anchos degenerados, NaN y
-- columnas fuera de rango. Las fallas se acumulan y se reportan juntas.

local checks = 0
local fallos: { string } = {}

local function check(condition: boolean, label: string)
	checks += 1
	if not condition then
		fallos[#fallos + 1] = label
	end
end

local function sano(value: any): boolean
	return type(value) == "number"
		and value == value
		and value ~= math.huge
		and value ~= -math.huge
		and math.floor(value) == value
		and value >= 1
end

for _, width in ipairs({ -1000, 0, 1, 79, 80, 300, 800, 1000, 1500, 1900, 100000 }) do
	local columns = grid.columnsFor(width, 0, grid.GAP)
	check(sano(columns) and columns >= 2 and columns <= 8, "columnsFor(" .. width .. "): entero en 2..8")
	local widths = grid.cellWidths(columns, width, grid.GAP)
	check(#widths == columns, "cellWidths(" .. width .. "): una por columna")
	local todas = true
	for _, w in ipairs(widths) do
		if not sano(w) then
			todas = false
		end
	end
	check(todas, "cellWidths(" .. width .. "): anchos sanos")
end

-- NaN e infinito no producen NaN ni infinito.
for _, target in ipairs({ 0 / 0, 1 / 0, -1 / 0 }) do
	check(sano(grid.columnsFor(1500, target, grid.GAP)), "target " .. tostring(target) .. ": columnas sanas")
end
for _, gap in ipairs({ 0 / 0, 1 / 0, -1 / 0 }) do
	check(sano(grid.columnsFor(1500, 0, gap)), "gap " .. tostring(gap) .. ": columnas sanas")
	local widths = grid.cellWidths(4, 1000, gap)
	check(sano(widths[1]), "gap " .. tostring(gap) .. ": ancho de celda sano")
end

-- Un ancho mínimo siempre deja al menos 1 px por celda: nada de 0 ni negativo.
local minimo = grid.cellWidths(8, 1, grid.GAP)
check(sano(minimo[1]), "ancho 1 con 8 columnas: celdas de al menos 1 px")

if #fallos > 0 then
	print("   " .. tostring(checks - #fallos) .. "/" .. tostring(checks) .. " checks OK")
	error("fallos:\n  " .. table.concat(fallos, "\n  "), 0)
end
print("   " .. tostring(checks) .. "/" .. tostring(checks) .. " checks OK")
print("  OK")
