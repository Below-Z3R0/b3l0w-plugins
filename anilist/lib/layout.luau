-- Layout del panel de b3l0w/anilist.
--
-- Dos cosas distintas viven acá:
--
-- 1) El modo de layout del host ("auto" mide el árbol, "fixed" pide un
--    ancho). El ajuste del usuario SÓLO sobrescribe esto: nunca aparecen
--    números calculados a mano en el render.
--
-- 2) La GEOMETRÍA del plugin (medidas de la superficie, de la fila, de la
--    carátula, de los selects). Es el dueño de esos números: la vista pide
--    `layout.rowWidth(MODO)` y no escribe un 46 ni un 740.
--
-- El API de plugins de Noctalia NO expone medición: no hay `measure()` ni
-- `getSize()`. Un script no puede preguntar "¿cuánto mide esta card?".
-- Por eso el layout automático se PIDE al host, no se calcula:
--
--   - `align = "stretch"` encadenado: los hijos heredan el ancho del padre.
--   - `height = "content"` + `max_height` en el manifest: el host mide el
--     árbol renderizado y ajusta la superficie (sin hueco muerto abajo).
--   - los `ui.scroll` llevan un `height` numérico (el viewport): con
--     `flexGrow = 1` el viewport crece con el contenido y la rueda nunca
--     scrollea.

local tokens = require("./tokens.luau")
local prefs = require("./prefs.luau")

local M: any = {}

-- ── modo ─────────────────────────────────────────────────────────────

-- "auto" (por defecto): el host mide. "fixed": el script pide el ancho.
-- El ajuste del usuario (layout_mode) SÓLO sobrescribe esto: nunca
-- aparecen números calculados a mano en el render.
function M.mode(): string
	local value = tostring(noctalia.getConfig("layout_mode") or "auto")
	if value == "fixed" then
		return "fixed"
	end
	return "auto"
end

function M.is_auto(): boolean
	return M.mode() == "auto"
end

-- ── geometría del plugin ─────────────────────────────────────────────
-- Medidas propias del plugin. El manifest declara el ancho y el alto de
-- cada superficie (740 el compacto, 1180 el flotante) y el host es su
-- dueño: el panel pide el ancho que tiene.

M.metrics = {
	-- Carátula de la lista.
	coverW = 46,
	coverH = { small = 56, medium = 64, large = 76 },
	-- Carátula grande de la ficha.
	detailCoverW = 196,
	detailCoverH = 280,
	-- Superficie y filas por modo.
	panelW = { compact = 740, float = 1180 },
	panelH = { compact = 720, float = 820 },
	cols = { compact = 1, float = 2 },
	rowH = { compact = 60, cozy = 68, comfortable = 76 },
	-- Alto del cromo (cabecera + pestañas + filtros + pie): se descuenta del
	-- alto útil de la lista.
	chromeH = 168,
	minListH = 240,
	-- Reserva de ancho: cada botón de acción y el margen de seguridad del
	-- título dentro de la fila.
	actionW = 28,
	slack = 40,
	-- Anchos de los selects de la barra de filtros.
	select = { status = 132, genre = 148, sort = 138, kind = 176 },
	-- Barras de estadística: etiqueta y valor.
	stat = { labelW = 110, valueW = 42 },
	-- Anchos de texto: viewer en la cabecera, rótulo del paginador y la
	-- lista de géneros del pie.
	viewerW = 160,
	pagerLabelW = 320,
	genresW = 220,
	-- Barra de progreso: 6 px de alto con extremos redondeados.
	progressH = 6,
	progressR = 3,
}

-- El ancho de la SUPERFICIE (la raíz del render): SIEMPRE explícito.
-- Sin él la raíz mide por contenido y toda la cadena de anchos se rompe:
-- las columnas miden por lo que miden sus hijos, el `flexGrow` no reparte
-- (el host sólo reparte con ancho conocido) y cada fila queda de un ancho
-- distinto.
function M.width(declarado: number): number
	return declarado
end

-- El ancho útil del contenido: la superficie menos el padding horizontal.
function M.panelInner(mode: string): number
	return M.panelWidth(mode) - tokens.space.lg
end

function M.panelWidth(mode: string): number
	return M.metrics.panelW[mode] or M.metrics.panelW.compact
end

function M.panelHeight(mode: string): number
	return M.metrics.panelH[mode] or M.metrics.panelH.compact
end

-- La rejilla: el compacto (740 px) muestra una sola columna; el flotante
-- (1180 px) va en dos. Con una fila de 1156 px quedaban ~900 px muertos
-- entre el título y los botones de progreso, y la lista mostraba la mitad
-- de los títulos por página.
function M.cols(mode: string): number
	return M.metrics.cols[mode] or M.metrics.cols.compact
end

-- Ancho EXPLÍCITO de la fila. Sin esto el `ui.row` se mide por contenido: el
-- título largo empuja y la tarjeta se sale del panel.
-- En la rejilla es el ancho de UNA celda, no el del panel entero.
function M.rowWidth(mode: string): number
	local available = M.panelInner(mode) - tokens.space.lg
	local cols = M.cols(mode)
	if cols <= 1 then
		return available
	end
	return math.floor((available - tokens.gap.section * (cols - 1)) / cols)
end

-- Ancho de una línea completa de la rejilla (las celdas + los huecos).
function M.gridWidth(mode: string): number
	return M.panelInner(mode) - tokens.space.lg
end

-- El alto de la carátula lo elige el ajuste `cover_size`.
function M.coverHeight(): number
	local size = tostring(noctalia.getConfig("cover_size") or "medium")
	return M.metrics.coverH[size] or M.metrics.coverH.medium
end

-- El alto de la fila lo elige la densidad (ajuste `density`).
function M.rowHeight(): number
	local base = M.metrics.rowH[prefs.density()] or M.metrics.rowH.cozy
	-- La fila nunca puede ser más baja que la carátula + padding.
	return math.max(base, M.coverHeight() + tokens.space.xl)
end

-- Ancho disponible para el título: fila − padding − portada − botones −
-- margen de seguridad.
function M.titleWidth(mode: string): number
	return M.rowWidth(mode)
		- tokens.space.md * 2
		- M.metrics.coverW
		- M.metrics.actionW * 2
		- M.metrics.slack
end

-- El cromo (cabecera + pestañas + pie) es el único alto estimado que
-- queda: hay que descontarlo del viewport del scroll.
--
-- Se calcula POR PARTES y de sobra: si la estimación se queda corta, la
-- última fila queda tapada y no hay forma de llegar a ella; si sobra, hay
-- un hueco vacío abajo, que es un fallo mucho menos grave.
function M.chrome(parts: { number }): number
	local total = 0
	for _, alto in ipairs(parts) do
		total = total + alto
	end
	return total
end

-- Alto útil de la lista dentro del panel.
function M.listHeight(mode: string): number
	return math.max(M.metrics.minListH, M.panelHeight(mode) - M.metrics.chromeH)
end

-- Filas por página. Sin rueda en los paneles, la navegación tiene que ser
-- por botones: las filas de la página entran justas; si sobra contenido, el
-- panel recorta y no hay forma de llegar (la rueda no se entrega a los
-- paneles).
function M.pageSize(mode: string): number
	local gap = tokens.gap.row
	return math.max(3, math.floor((M.listHeight(mode) + gap) / (M.rowHeight() + gap)))
end

-- Cuántas tarjetas entran en una página (una por celda de la rejilla).
function M.pageCount(mode: string): number
	return M.pageSize(mode) * M.cols(mode)
end

-- Alto exacto para las filas que se dibujan: si el scroll queda más alto que
-- n*pitch-gap, la última fila entra a medias y se ve amputada.
function M.exactListHeight(mode: string): number
	local gap = tokens.gap.row
	return M.pageSize(mode) * (M.rowHeight() + gap) - gap
end

-- Un texto que se recorta con elipsis en vez de empujar el ancho.
function M.ellipsis(texto: any, maximo: number): string
	local t = tostring(texto or "")
	if #t <= maximo then
		return t
	end
	return t:sub(1, math.max(1, maximo - 1)) .. "…"
end

-- Un label con elipsis y sin ancho fijo: el host recorta y el padre
-- puede encojerlo (minWidth = 0 en el padre flexible).
function M.text(texto: any, props: any): any
	local p = type(props) == "table" and props or {}
	p.text = tostring(texto or "")
	p.maxLines = p.maxLines or 1
	return p
end

-- ── columnas de ancho fijo ───────────────────────────────────────────
--
-- `ui.label` NO tiene ancho fijo: el host descarta el `width` de un label
-- (`label.h`: "Flex ignores preset setSize()") y el reconciler ni siquiera
-- le aplica `minWidth` (sólo `maxWidth`). Por eso las filas con varias
-- columnas quedaban escalonadas: cada label mide su texto y la columna
-- arrancaba en una x distinta en cada fila.
--
-- La forma que SÍ funciona: un FLEX con `width`. El reconciler traduce
-- `width` de un row/column a `minWidth = maxWidth = width`
-- (`ui_tree_reconciler.cpp:1553`), así que el flex mide EXACTO ese ancho.
function M.colProps(ancho: number): any
	return { width = ancho, align = "stretch", gap = tokens.space.none }
end

-- Las props de un label dentro de una celda.
function M.celdaProps(texto: any, props: any): any
	local p = type(props) == "table" and props or {}
	p.text = tostring(texto or "")
	p.maxLines = 1
	return p
end

-- ── el scroll: viewport automático vs. declarado ──────────────────────
--
-- El síntoma "la lista no se ve completa y scrollea aunque haya espacio":
-- el scroll llevaba un `height` calculado a mano, más chico que el espacio
-- real. En automático el scroll NO lleva alto: toma el espacio sobrante
-- del padre (`flexGrow`), así que si la lista entra no hay scroll y si no
-- entra scrollea de verdad.
--
-- OJO: `flexGrow` reparte en el eje principal del padre. El padre del
-- scroll tiene que ser una `column` con alto conocido; dentro de un `row`
-- crecería en ancho.
function M.scrollExtra(base: number, alturaFija: boolean?): any
	-- El viewport del scroll, en dos modos:
	--
	-- - Panel "content" (alto automático): el scroll lleva SÓLO `height`, que
	--   ES el viewport. El "automático" del panel no lo da el scroll: lo da el
	--   manifest (`height = "content"` + `max_height`), que hace que la
	--   superficie siga al árbol renderizado.
	-- - Panel de alto FIJO (el flotante): el scroll crece con su columna
	--   (`flexGrow` y SIN `height`) para llenar el espacio. Con un alto
	--   declarado a mano quedaría un bloque vacío abajo del contenido.
	--
	-- NO combinar `height` con `flexGrow`: el host reparte el eje principal
	-- del padre y el scroll termina con un viewport más chico que su
	-- `height` → el contenido se recorta (la última fila del contenedor
	-- salía cortada por la mitad, con los botones de acción mutilados).
	--
	-- `alturaFija` lo decide el panel, no el layout: `lib/layout.luau` es puro.
	if alturaFija == true then
		return { flexGrow = 1 }
	end
	return { height = base }
end

-- Merge de dos tablas de props (Luau no lo trae).
function M.merge(a: any, b: any): any
	local salida: any = {}
	for _, tabla in ipairs({ a, b }) do
		if type(tabla) == "table" then
			for clave, valor in pairs(tabla) do
				salida[clave] = valor
			end
		end
	end
	return salida
end

-- El ancho de un control DENTRO del panel (una fila, una card, un scroll):
-- en auto lo hereda del padre y el host lo estira; en fixed se pide
-- explícito. Devuelve nil en auto: la prop `width = nil` la ignora el host.
function M.row(declarado: number): number?
	if M.is_auto() then
		return nil
	end
	return declarado
end

return M
