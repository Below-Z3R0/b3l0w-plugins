--!nocheck
-- Spec de la geometría pura del panel. El runner inlina keys, tokens y
-- panel_size antes de este archivo.

local checks = 0
local failures = 0

local function fail(label, detail)
	failures += 1
	print("FALLA: " .. label .. (detail and (": " .. detail) or ""))
end

local function eq(actual, expected, label)
	checks += 1
	if actual ~= expected then
		fail(label, "esperaba " .. tostring(expected) .. ", obtuve " .. tostring(actual))
	end
end

local function ok(condition, label)
	checks += 1
	if not condition then
		fail(label, nil)
	end
end

-- ── la caja por modo ────────────────────────────────────────────────────

eq(size.COMPACT_W, 560, "panel_size: ancho compacto")
eq(size.FLOAT_W, 1180, "panel_size: ancho flotante")
eq(size.COMPACT_H, 720, "panel_size: alto compacto")
eq(size.FLOAT_H, 880, "panel_size: alto flotante")

eq(size.width("compact"), 560, "panel_size: width compacto")
eq(size.width("float"), 1180, "panel_size: width flotante")
eq(size.width("cualquier"), 560, "panel_size: width de un modo desconocido es el compacto")
eq(size.height("compact"), 720, "panel_size: height compacto")
eq(size.height("float"), 880, "panel_size: height flotante")

-- ── el ancho útil y el contenido ─────────────────────────────────────────

eq(size.inner("compact"), 560 - 24, "panel_size: inner descuenta el recorte del host")
eq(size.inner("float"), 1180 - 24, "panel_size: inner del flotante")
eq(size.contentWidth("compact"), 560 - 24 - 12, "panel_size: contentWidth descuenta el padding")
eq(size.contentWidth("float"), 1180 - 24 - 12, "panel_size: contentWidth del flotante")
eq(size.bodyHeight("compact"), 720 - 114 - 12 - 12, "panel_size: bodyHeight descuenta cromo, padding y gaps")
eq(size.bodyHeight("float"), 880 - 114 - 12 - 12, "panel_size: bodyHeight del flotante")

-- ── los altos de las piezas ─────────────────────────────────────────────

eq(size.SELF_H, 96, "panel_size: alto del nodo local")
eq(size.ACTIONS_H, 34, "panel_size: alto de las acciones")
eq(size.NC_H, 124, "panel_size: alto del netcheck con reporte")
eq(size.NC_RUN_H, 46, "panel_size: alto del netcheck corriendo")
eq(size.NC_ERR_H, 56, "panel_size: alto del netcheck con error")
eq(size.BANNER_H, 52, "panel_size: alto del banner")
eq(size.PEERS_HEAD_H, 26, "panel_size: alto de la cabecera de pares")
eq(size.PAGER_H, 30, "panel_size: alto del paginador")
eq(size.PREFS_CARD_H, 190, "panel_size: alto de la card de preferencias")
eq(size.GAP, 6, "panel_size: gap")

eq(size.selfHeight(), 96, "panel_size: selfHeight")
eq(size.prefsHeight(), 190, "panel_size: prefsHeight")
eq(size.bannerHeight(false), 0, "panel_size: sin banner no hay alto")
eq(size.bannerHeight(true), 52, "panel_size: con banner, el alto del banner")
eq(size.netcheckHeight("none"), 0, "panel_size: sin netcheck no hay alto")
eq(size.netcheckHeight("running"), 46, "panel_size: netcheck corriendo")
eq(size.netcheckHeight("error"), 56, "panel_size: netcheck con error")
eq(size.netcheckHeight("report"), 124, "panel_size: netcheck con reporte")

-- ── la fila de par ──────────────────────────────────────────────────────

eq(size.peerHeight("compact"), 82, "panel_size: alto del par compacto")
eq(size.peerHeight("cozy"), 90, "panel_size: alto del par cómodo")
eq(size.peerHeight("comfortable"), 100, "panel_size: alto del par cómodo+")
eq(size.peerHeight("desconocida"), 100, "panel_size: densidad desconocida cae a la cómoda+")
eq(size.peerHeight(nil), 90, "panel_size: sin densidad, la cómoda")

-- ── el viewport de la lista ─────────────────────────────────────────────

-- body compacto = 582; arriba = 96+34+26+190+6*6 = 382; libre = 200.
eq(size.peersViewport("compact", 0, 0, false, "cozy"), 120, "panel_size: viewport mínimo")
eq(size.peersViewport("compact", 2, 0, false, "cozy"), 186, "panel_size: viewport con pocas filas")
eq(size.peersViewport("compact", 5, 0, false, "cozy"), 200, "panel_size: viewport con muchas filas")
eq(size.peersViewport("compact", 2, 124, false, "cozy"), 120, "panel_size: el netcheck se come el viewport")
eq(size.peersViewport("compact", 2, 0, true, "cozy"), 142, "panel_size: el banner se come el viewport")
eq(size.peersViewport("compact", 2, 124, true, "cozy"), 120, "panel_size: netcheck y banner juntos")
eq(size.peersViewport("float", 5, 0, false, "cozy"), 360, "panel_size: el flotante tiene más cuerpo")

-- ── el paginado ─────────────────────────────────────────────────────────

-- body compacto = 582; 582-96-34-26-30-4*6 = 372; /96 = 3 filas.
eq(size.peerPageSize("compact", 0, false, "cozy"), 3, "panel_size: página sin netcheck ni banner")
eq(size.peerPageSize("compact", 124, false, "cozy"), 2, "panel_size: el netcheck saca filas de la página")
eq(size.peerPageSize("compact", 0, true, "cozy"), 3, "panel_size: el banner saca filas de la página")
eq(size.peerPageSize("compact", 124, true, "cozy"), 1, "panel_size: netcheck y banner juntos")
eq(size.peerPageSize("float", 0, false, "cozy"), 5, "panel_size: el flotante pagina más filas")
eq(size.peerPageSize("compact", 0, false, "comfortable"), 3, "panel_size: la densidad cambia la página")

-- Siempre al menos una fila, aunque no entre nada.
ok(size.peerPageSize("compact", 0, false, "cozy") >= 1, "panel_size: la página tiene al menos una fila")

-- ── el saneo de números ─────────────────────────────────────────────────

eq(size.clampNumber(5, 1, 10), 5, "panel_size: clamp deja el valor dentro")
eq(size.clampNumber(50, 1, 10), 10, "panel_size: clamp recorta por arriba")
eq(size.clampNumber(-5, 1, 10), 1, "panel_size: clamp recorta por abajo")
eq(size.clampNumber(0 / 0, 1, 10), 1, "panel_size: clamp de un NaN cae al mínimo")
eq(size.clampNumber(math.huge, 1, 10), 1, "panel_size: clamp de un infinito cae al mínimo")
eq(size.clampNumber(-math.huge, 1, 10), 1, "panel_size: clamp de un infinito negativo cae al mínimo")
eq(size.clampNumber(7, 1), 7, "panel_size: clamp sin máximo")

print("checks: " .. tostring(checks))
print("fallas: " .. tostring(failures))
