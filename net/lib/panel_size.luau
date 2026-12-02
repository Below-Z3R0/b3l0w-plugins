--!strict
-- La geometría del panel: ancho, alto y las cuentas que dependen de ellos.
--
-- PURA a propósito: no lee `noctalia`, no usa `ui` y no renderiza. La
-- comparten el panel (para dibujar), el widget (para abrir la entrada
-- correcta) y el service, así los tres calculan lo mismo.

local tokens = require("./tokens.luau")

local M = {}

-- Ancho y alto por modo: el host es dueño del tamaño, así que el modo (la
-- entry abierta) define la caja.
M.COMPACT_W = 560
M.FLOAT_W = 1180
M.COMPACT_H = 720
M.FLOAT_H = 880

-- Los altos de las piezas del cuerpo del panel.
M.SELF_H = 96
M.ACTIONS_H = tokens.layout.actionsH
M.NC_H = 124
M.NC_RUN_H = 46
M.NC_ERR_H = 56
M.BANNER_H = 52
M.PEERS_HEAD_H = tokens.layout.peersHeadH
M.PAGER_H = tokens.layout.pagerH
M.PREFS_CARD_H = 190
M.GAP = tokens.layout.cardGap

-- El alto de la fila de un par, según la densidad.
M.PEER_H = { compact = 82, cozy = 90, comfortable = 100 }

-- El ancho del panel según el modo.
function M.width(mode: string): number
	return if mode == "float" then M.FLOAT_W else M.COMPACT_W
end

-- El alto del panel según el modo.
function M.height(mode: string): number
	return if mode == "float" then M.FLOAT_H else M.COMPACT_H
end

-- El ancho útil: el host recorta 12 px por lado de lo que se le pide.
function M.inner(mode: string): number
	return M.width(mode) - 2 * tokens.layout.hostInset
end

-- El ancho del contenido: la raíz del panel tiene 6 px de padding por lado.
function M.contentWidth(mode: string): number
	return M.inner(mode) - 2 * tokens.layout.panelPadding
end

-- El alto del cuerpo: el panel menos el cromo, el padding de la raíz y los
-- tres gaps de la página (header/tabs/cuerpo/footer).
function M.bodyHeight(mode: string): number
	local cromo = tokens.layout.headerH + tokens.layout.tabsH + tokens.layout.footerH
	return M.height(mode) - cromo - 2 * tokens.layout.panelPadding - 3 * tokens.layout.gap
end

-- El alto de la card de netcheck: 0 si no se dibuja.
function M.netcheckHeight(kind: string): number
	if kind == "running" then
		return M.NC_RUN_H
	elseif kind == "error" then
		return M.NC_ERR_H
	elseif kind == "report" then
		return M.NC_H
	end
	return 0
end

-- El alto del banner de relay: 0 si no hay banner.
function M.bannerHeight(visible: boolean): number
	return if visible then M.BANNER_H else 0
end

-- El alto de la card del nodo local.
function M.selfHeight(): number
	return M.SELF_H
end

-- El alto estimado de la card de preferencias.
function M.prefsHeight(): number
	return M.PREFS_CARD_H
end

-- El alto de la fila de un par: la densidad desconocida cae a la cómoda.
function M.peerHeight(density: string?): number
	return M.PEER_H[density or "cozy"] or M.PEER_H.comfortable
end

-- El alto del viewport de la lista de pares: el menor entre el contenido y
-- el espacio libre, con un piso de 120 px.
function M.peersViewport(mode: string, count: number, ncHeight: number, hasBanner: boolean, density: string?): number
	local peerH = M.peerHeight(density)
	local rows = if count ~= count or count < 0 then 0 else math.floor(count)
	local contenido = 0
	if rows > 0 then
		contenido = rows * peerH + (rows - 1) * M.GAP
	end
	local arriba = M.SELF_H + M.ACTIONS_H + M.PEERS_HEAD_H + M.PREFS_CARD_H + 6 * M.GAP
	if ncHeight > 0 then
		arriba = arriba + ncHeight + M.GAP
	end
	if hasBanner then
		arriba = arriba + M.BANNER_H + M.GAP
	end
	local libre = M.bodyHeight(mode) - arriba
	return math.max(120, math.min(contenido, libre))
end

-- Cuántas filas de par entran en la página: el alto libre menos lo que
-- ocupa el resto del cuerpo, dividido por el alto de una fila.
function M.peerPageSize(mode: string, ncHeight: number, hasBanner: boolean, density: string?): number
	local peerH = M.peerHeight(density)
	local available = M.bodyHeight(mode)
		- M.SELF_H - M.ACTIONS_H - M.PEERS_HEAD_H - M.PAGER_H - 4 * M.GAP
	if ncHeight > 0 then
		available = available - ncHeight - M.GAP
	end
	if hasBanner then
		available = available - M.BANNER_H - M.GAP
	end
	return math.max(1, math.floor(available / (peerH + M.GAP)))
end

-- Un número que viene de la UI o del estado: NaN e infinitos caen al
-- mínimo, y el resto queda acotado.
function M.clampNumber(value: number, min: number, max: number?): number
	if value ~= value or value == math.huge or value == -math.huge then
		return min
	end
	if max ~= nil and value > max then
		return max
	end
	if value < min then
		return min
	end
	return value
end

return M
