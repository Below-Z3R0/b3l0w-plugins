-- Geometría del panel desktop, una sola fuente para todas las vistas.
--
-- El host no reparte el ALTO con `flexGrow`: con una fila `flexGrow = 1` el
-- árbol se quedó en su alto de contenido y clipeó las filas. Cada vista
-- declara su alto y cada scroll su viewport numérico.
--
-- Las medidas salen del monitor REAL (`noctalia.outputs()`, API 56): antes
-- eran 1080/1400 fijos y en un monitor de 720 el panel se cortaba abajo.
local M = {
	TOPBAR_H = 56,
	SIDEBAR_W = 208,
	TOOLBAR_H = 40,
	FOOTER_H = 32,
	ROW_H = 56,
	CONTENT_PAD = 16,
	CARD_GAP = 10,
	CARD_H = 96,
	BODY_PAD = 8,
	MARGEN = 24,
	PANEL_H = 1080,
	PANEL_W = 1920,
	CARD_W = 200,
	CONTENT_H = 1080 - 56 - 8 * 2,
}

-- Recalcula las medidas con la salida enfocada (o la primera). Si la API no
-- responde, quedan los valores de fallback.
function M.measure()
	local ok, salidas = pcall(function()
		return noctalia.outputs()
	end)
	if not ok or type(salidas) ~= "table" then
		return
	end
	local elegida: any = nil
	for _, salida in ipairs(salidas) do
		if type(salida) == "table" and salida.focused == true then
			elegida = salida
			break
		end
	end
	if elegida == nil then
		elegida = salidas[1]
	end
	if type(elegida) ~= "table" then
		return
	end
	local ancho = tonumber(elegida.width)
	local alto = tonumber(elegida.height)
	local escala = tonumber(elegida.scale) or 1
	if ancho == nil or alto == nil or ancho < 320 or alto < 240 then
		return
	end
	if escala > 0 and escala ~= 1 then
		ancho = math.floor(ancho / escala)
		alto = math.floor(alto / escala)
	end
	-- El panel `fill` no cubre el monitor entero: el shell deja un margen
	-- (~12 px por lado). Se descuenta para que las tarjetas no toquen el borde.
	M.PANEL_W = math.max(320, ancho - M.MARGEN)
	M.PANEL_H = math.max(240, alto - M.MARGEN)
	M.CONTENT_H = math.max(240, M.PANEL_H - M.TOPBAR_H - M.BODY_PAD * 2)
	M.CARD_W = math.max(150, math.floor((M.PANEL_W - M.SIDEBAR_W - M.BODY_PAD * 2 - 8 - M.CONTENT_PAD * 2 - M.CARD_GAP * 4) / 5))
end

-- Alto útil del área de contenido, descontado el padding y lo que ocupe el
-- encabezado de la vista.
function M.viewport(extra: number): number
	return math.max(160, M.CONTENT_H - M.CONTENT_PAD * 2 - extra)
end

return M
