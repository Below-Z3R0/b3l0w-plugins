--!strict
-- Núcleo del panel desktop: la vista grande con barra lateral.
--
-- No define callbacks globales del host: `desktop.luau` es un wrapper fino
-- que delega en D.open / D.close / D.key / D.frameTick / D.update / D.ipc.
-- Cada entry corre en su propia VM y habla con el service por las claves de
-- estado de `lib/state.luau`.
--
-- El host es dueño del tamaño: el manifest declara `width = "fill"` /
-- `height = "fill"`. El ALTO no se reparte con `flexGrow` (probado: la fila
-- quedaba en su contenido y el panel dejaba media pantalla muerta), así que
-- las medidas del desktop son explícitas: `CONTENT_H` para las vistas y un
-- viewport numérico por scroll.

local anim = require("./anim.luau")
local kit = require("./ui.luau")
local layout = require("./layout.luau")
local prefs = require("./prefs.luau")
local state = require("./state.luau")
local theme = require("./theme.luau")

-- Primitivas compartidas con el compacto: una sola definición en lib/ui.
local stateColor = kit.stateColor
local chip = kit.chip
local iconButton = kit.iconButton
local usageBar = kit.usageBar
local metricCard = kit.metricCard
local emptyState = kit.emptyState
local sectionTitle = kit.sectionTitle
local celda = kit.celda

local T = noctalia.tr

-- Claves del service: el estado es global al plugin, así que este panel ve
-- exactamente lo mismo que el compacto.
local SNAP_KEY = "b3l0w_containers_snapshot"
local STATUS_KEY = "b3l0w_containers_status"
local REQUEST_KEY = "b3l0w_containers_request"
local LOGS_KEY = "b3l0w_containers_logs"
local DETAIL_KEY = "b3l0w_containers_detail"
local DISK_KEY = "b3l0w_containers_disk"
local INFO_KEY = "b3l0w_containers_info"
local STATS_KEY = "b3l0w_containers_stats"
local EVENTS_KEY = "b3l0w_containers_events"
local EXEC_KEY = "b3l0w_containers_exec"
local TOP_KEY = "b3l0w_containers_top"
local HISTORY_KEY = "b3l0w_containers_history"
local DIFF_KEY = "b3l0w_containers_diff"
-- Datos de acciones puntuales (no del refresco).
local PORTS_KEY = "b3l0w_containers_ports"
local HUB_KEY = "b3l0w_containers_hub"
local VOLINFO_KEY = "b3l0w_containers_volinfo"
local NETINFO_KEY = "b3l0w_containers_netinfo"
-- Lo publica el service con la acción `view`: permite que el panel compacto
-- (u otro entry) abra el desktop directo en una sección.
local SCREEN_KEY = "b3l0w_containers_screen"
local LOGSTREAM_KEY = "b3l0w_containers_logstream"
local COMPOSEFILE_KEY = "b3l0w_containers_composefile"

-- El host no reparte el ALTO con `flexGrow`: con una fila `flexGrow = 1` el
-- árbol se quedó en su alto de contenido y clipeó las filas. Cada vista
-- declara su alto y cada scroll su viewport numérico.
--
-- Las medidas salen del monitor REAL (`noctalia.outputs()`, API 56): antes
-- eran 1080/1400 fijos y en un monitor de 720 el panel se cortaba abajo.
local TOPBAR_H = 56
local SIDEBAR_W = 208
local TOOLBAR_H = 40
local FOOTER_H = 32
local ROW_H = 56
local CONTENT_PAD = 16
local CARD_GAP = 10
local CARD_H = 96
local BODY_PAD = 8
local MARGEN = 24
local PANEL_H = 1080
local PANEL_W = 1920
local CONTENT_H = PANEL_H - TOPBAR_H - BODY_PAD * 2
local CARD_W = 200

local function medir()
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
	PANEL_W = math.max(320, ancho - MARGEN)
	PANEL_H = math.max(240, alto - MARGEN)
	CONTENT_H = math.max(240, PANEL_H - TOPBAR_H - BODY_PAD * 2)
	CARD_W = math.max(150, math.floor((PANEL_W - SIDEBAR_W - BODY_PAD * 2 - 8 - CONTENT_PAD * 2 - CARD_GAP * 4) / 5))
end

local function viewport(extra: number): number
	return math.max(160, CONTENT_H - CONTENT_PAD * 2 - extra)
end

-- `docker inspect` devuelve ISO con nanosegundos ("2026-11-30T03:37:18.476873906Z"):
-- se muestra hasta el segundo.
local function fechaLegible(iso: string): string
	local anio, mes, dia, hora, minuto, segundo = string.match(iso, "^(%d%d%d%d)%-(%d%d)%-(%d%d)[T ](%d%d):(%d%d):(%d%d)")
	if anio == nil then
		return if iso ~= "" then iso else "-"
	end
	return string.format("%s-%s-%s %s:%s:%s", anio, mes, dia, hora, minuto, segundo)
end

local S = {
	-- Una sola compuerta para el render: los watchers siguen vivos después
	-- de cerrar el panel y no deben pintar sobre una superficie cerrada.
	open = false,
	section = "dashboard" :: string,
	page = 1,
	filter = "all" :: string,
	-- Motor por el que se filtra cuando hay docker y podman a la vez.
	engineFilter = "all" :: string,
	query = "",
	target = nil :: string?,
	detailTab = "summary" :: string,
	confirm = nil :: string?,
	-- Qué recurso se está inspeccionando (volumen o red) y cuál.
	inspectKind = "volumes" :: string,
	inspectName = "",
	composeName = "" :: string,
	execId = "",
	execCommand = "ls -la",
	execHistory = {} :: { string },
	requests = 0,
	lastStats = 0,
	lastEvents = 0,
	anim = { t = 1, from = 0, to = 0, ms = 220 },
	form = {
		rename = "",
		commitRepo = "",
		commitTag = "latest",
		commitMessage = "",
		copySource = "",
		copyTarget = "",
		tagRepo = "",
		tagTag = "latest",
		runImage = "",
		runName = "",
		runPorts = "",
		runEnv = "",
		buildTag = "",
		buildContext = ".",
		buildDockerfile = "Dockerfile",
		volBackupName = "",
		volBackupPath = "",
		limitCpus = "",
		limitMemory = "",
		volRestorePath = "",
		hubQuery = "",
		createKind = "volume",
		createName = "",
	} :: { [string]: string },
}

-- Declaración adelantada: las vistas de arriba la capturan como upvalue.
local render: () -> ()
local D: any = {}

local SECTIONS = {
	{ value = "dashboard", key = "desktop.section.dashboard", glyph = "layout-dashboard" },
	{ value = "containers", key = "desktop.section.containers", glyph = "box" },
	{ value = "images", key = "desktop.section.images", glyph = "photo" },
	{ value = "volumes", key = "desktop.section.volumes", glyph = "database" },
	{ value = "networks", key = "desktop.section.networks", glyph = "network" },
	{ value = "compose", key = "desktop.section.compose", glyph = "stack-2" },
	{ value = "terminal", key = "desktop.section.terminal", glyph = "terminal-2" },
	{ value = "build", key = "desktop.section.build", glyph = "hammer" },
	{ value = "disk", key = "desktop.section.disk", glyph = "trash" },
	{ value = "events", key = "desktop.section.events", glyph = "activity" },
}

-- ── acceso a los datos ─────────────────────────────────────────────────

local function send(payload: any): ()
	S.requests += 1
	payload.nonce = tostring(noctalia.nowMs()) .. ":" .. tostring(S.requests)
	noctalia.state.set(REQUEST_KEY, payload)
end

local function snap(): { [string]: any }
	return state.table(SNAP_KEY)
end

local function status(): { [string]: any }
	return state.table(STATUS_KEY)
end

local function list(tab: string): { any }
	local items = snap()[tab]
	return type(items) == "table" and items or {}
end

local function statsRows(): { any }
	-- El estado directo es la fuente de verdad: la caché del módulo puede
	-- seguir con el valor viejo si el service publicó antes de que el panel
	-- abriera (el watch sólo actualiza a partir de ese momento).
	local datos = noctalia.state.get(STATS_KEY)
	if type(datos) ~= "table" or type(datos.rows) ~= "table" or #datos.rows == 0 then
		datos = state.table(STATS_KEY)
	end
	return type(datos.rows) == "table" and datos.rows or {}
end

local function statsByName(): { [string]: any }
	local salida: { [string]: any } = {}
	for _, fila in ipairs(statsRows()) do
		salida[tostring(fila.name or "")] = fila
	end
	return salida
end

local function eventRows(): { any }
	-- El estado directo es la fuente de verdad: la caché del módulo puede
	-- seguir con el valor viejo si el service publicó antes de que el panel
	-- abriera (el watch sólo actualiza a partir de ese momento).
	local datos = noctalia.state.get(EVENTS_KEY)
	if type(datos) ~= "table" or type(datos.rows) ~= "table" or #datos.rows == 0 then
		datos = state.table(EVENTS_KEY)
	end
	return type(datos.rows) == "table" and datos.rows or {}
end

local function diskRows(): { any }
	-- El estado directo es la fuente de verdad: la caché del módulo puede
	-- seguir con el valor viejo si el service publicó antes de que el panel
	-- abriera (el watch sólo actualiza a partir de ese momento).
	local datos = noctalia.state.get(DISK_KEY)
	if type(datos) ~= "table" or type(datos.rows) ~= "table" or #datos.rows == 0 then
		datos = state.table(DISK_KEY)
	end
	return type(datos.rows) == "table" and datos.rows or {}
end

-- Busca por id O por nombre: el panel recibe el id corto por clic, pero el
-- service también puede abrir el detalle por nombre (`{"tab":"detail",
-- "id":"prueba"}`). Buscar sólo por id dejaba el detalle sin puertos ni
-- stats cuando llegaba el nombre.
local function findContainer(id: string): any
	for _, container in ipairs(list("containers")) do
		if tostring(container.id) == id or tostring(container.name) == id then
			return container
		end
	end
	return nil
end

local function runningContainers(): { any }
	local salida: { any } = {}
	for _, container in ipairs(list("containers")) do
		if container.state == "running" then
			table.insert(salida, container)
		end
	end
	return salida
end

-- ── piezas ────────────────────────────────────────────────────────────

-- Cuántas filas de `rowH` entran en el panel. Descuenta el topbar, el
-- padding del contenido y el pie de página. Cada vista tiene su alto de
-- fila: una entrada de Events mide ~24 px, la de un contenedor 64.
local function pageSizeFor(rowH: number): number
	-- Se descuenta el topbar, el padding del contenido (12 arriba y abajo),
	-- el gap del column y el pie. El -2 es un margen: el alto real de las
	-- filas varía con el texto y sin él el pie quedaba cortado abajo
	-- (medido: 35 filas de evento dejaban el pie 50 px fuera del panel).
	local disponible = CONTENT_H - CONTENT_PAD * 2 - FOOTER_H - 8
	return math.max(3, math.floor(disponible / (rowH + 2)) - 5)
end

local function pageSize(): number
	return pageSizeFor(ROW_H)
end

local function pageFooter(total: number, pages: number): any
	return kit.pageFooter("desktop.page_of", S.page, pages, total, function(pagina: number)
		S.page = pagina
		render()
	end)
end

-- El filtro de texto: sólo el panel filtra, el service no sabe de esto.
local function matches(texto: string): boolean
	local q = string.lower(noctalia.string.trim(S.query or ""))
	if q == "" then
		return true
	end
	return string.find(string.lower(texto), q, 1, true) ~= nil
end

local function filtered(tab: string): { any }
	local salida: { any } = {}
	for _, item in ipairs(list(tab)) do
		local texto = tostring(item.name or item.repository or "")
		local estado = item.state
		-- El motor lo etiqueta el backend en cada recurso; los snapshots de
		-- un solo motor no traen `engine` y el filtro no los esconde.
		local motor = tostring(item.engine or "")
		local pasaMotor = S.engineFilter == "all" or motor == "" or motor == S.engineFilter
		-- El backend manda "exited" (no "stopped"): comparar contra la
		-- etiqueta de la UI dejaba el filtro "Parados" siempre vacío.
		local pasaFiltro
		if S.filter == "all" then
			pasaFiltro = true
		elseif S.filter == "stopped" then
			pasaFiltro = estado ~= nil and estado ~= "running"
		else
			pasaFiltro = estado == S.filter
		end
		if not pasaFiltro then
			pasaFiltro = estado == nil
		end
		if pasaFiltro and pasaMotor and matches(texto) then
			table.insert(salida, item)
		end
	end
	return salida
end

-- ── barra lateral ──────────────────────────────────────────────────────

local function sidebar(): any
	local hijos: { any } = {}
	for _, seccion in ipairs(SECTIONS) do
		local activa = S.section == seccion.value
		table.insert(hijos, ui.row({
			key = "nav-" .. seccion.value,
			height = 34,
			gap = 10,
			align = "stretch",
			paddingH = 8,
			radius = 8,
			fill = if activa then theme.alpha("primary_container", 0.35) else nil,
			onClick = function()
				if S.section == seccion.value then
					return
				end
				S.section = seccion.value
				S.page = 1
				S.confirm = nil
				S.anim.t = if prefs.animations() then 0 else 1
				render()
			end,
		}, {
			ui.glyph({ name = seccion.glyph, size = 16, color = if activa then theme.accent() else theme.dim() }),
			ui.label({
				text = T(seccion.key),
				fontSize = 12,
				fontWeight = if activa then "semibold" else "normal",
				color = if activa then theme.text() else theme.muted(),
			}),
		}))
	end
	-- OJO: NO poner `height = "fill"` acá. Igual que `width = "fill"` en la
	-- raíz, toma el alto de la SUPERFICIE (con el bleed de la sombra del
	-- marco) y la sidebar sobresale ~20 px por debajo del panel. Con
	-- `align = "stretch"` el row padre ya la estira al alto correcto.
	return ui.column({
		width = SIDEBAR_W,
		align = "stretch",
		gap = 2,
		padding = 8,
		radius = 10,
		border = theme.border(),
		borderWidth = 1,
	}, hijos)
end

-- ── cabecera ───────────────────────────────────────────────────────────

-- Motores que reporta el snapshot (el backend los detecta en paralelo).
local function enginesList(): { any }
	local engines = snap().engines
	return type(engines) == "table" and engines or {}
end

local function enginesDisponibles(): number
	local total = 0
	for _, item in ipairs(enginesList()) do
		if item.available ~= false then
			total += 1
		end
	end
	return total
end

-- Un chip por motor con su versión; tenue si el binario no está.
local function engineChips(): any
	local hijos: { any } = {}
	for _, item in ipairs(enginesList()) do
		local nombre = tostring(item.name or "?")
		local version = tostring(item.version or "")
		local texto = if version ~= "" then nombre .. " " .. version else nombre
		table.insert(hijos, kit.chip(texto, if item.available ~= false then theme.ok() else theme.dim()))
	end
	if #hijos == 0 then
		return ui.box({ width = 0, height = 0, opacity = 0 })
	end
	return ui.row({ gap = 6, align = "center" }, hijos)
end

local function topbar(): any
	local st = status()
	local acciones: { any } = {
		ui.button({
			glyph = "refresh",
			controlSize = "sm",
			variant = "ghost",
			tooltip = T("panel.refresh"),
			onClick = function()
				send({ action = "refresh" })
				send({ action = "stats" })
				send({ action = "disk" })
				send({ action = "events" })
			end,
		}),
		ui.button({
			glyph = "settings",
			controlSize = "sm",
			variant = "ghost",
			tooltip = T("panel.settings"),
			onClick = function()
				noctalia.openSettings()
			end,
		}),
	}
	-- El close lo pone el host y puede devolver nil si el shell lo oculta.
	if ui.closeAction ~= nil then
		local cerrar = ui.closeAction()
		if cerrar ~= nil then
			table.insert(acciones, cerrar)
		end
	end
	return ui.row({
		height = TOPBAR_H,
		gap = 10,
		paddingH = 16,
		align = "stretch",
	}, {
		ui.glyph({ name = "brand-docker", size = 20, color = theme.accent() }),
		ui.label({ text = T("desktop.title"), fontSize = 15, fontWeight = "bold" }),
		engineChips(),
		ui.label({
			text = if st.busy == true then T("panel.refreshing") else "",
			fontSize = 11,
			color = theme.warn(),
		}),
		ui.spacer({ flexGrow = 1 }),
		ui.row({ gap = 2, align = "center" }, acciones),
	})
end

-- ── dashboard ──────────────────────────────────────────────────────────

local function topContainerRow(fila: any): any
	local cpu = tonumber(fila.cpuPct) or 0
	local mem = tonumber(fila.memPct) or 0
	return ui.row({
		height = 44,
		gap = 12,
		align = "center",
		paddingH = 10,
		radius = 8,
		fill = theme.raised(),
	}, {
		ui.label(layout.text(tostring(fila.name or ""), { fontSize = 12, fontWeight = "semibold", flexGrow = 1 })),
		ui.column({ width = 140, align = "stretch" }, {
			kit.usageBar(T("panel.detail.cpu"), cpu / 100, string.format("%.1f%%", cpu), theme.info()),
		}),
		ui.column({ width = 170, align = "stretch" }, {
			kit.usageBar(T("panel.detail.memory"), mem / 100, layout.ellipsis(tostring(fila.memUsage or ""), 22), theme.warn()),
		}),
	})
end

local function daemonInfo(): any
	-- El estado directo: la caché de `state` puede tener un valor viejo (o
	-- vacío) si el service Todavía no publicó la info del daemon.
	-- Primero el snapshot (viaja con el daemon); INFO_KEY es el respaldo.
	local datos = state.table(SNAP_KEY)
	local info = datos.daemon
	if type(info) ~= "table" or next(info) == nil then
		info = noctalia.state.get(INFO_KEY)
	end
	if type(info) ~= "table" then
		info = {}
	end
	local filas: { any } = {}
	local function par(etiqueta: string, valor: string)
		-- El label de la etiqueta lleva `flexGrow` y el valor va pegado a la
		-- derecha: sin el flex, el row medía su contenido y el valor se
		-- salía de la columna.
		table.insert(filas, ui.row({ gap = 8, align = "center" }, {
			ui.label(layout.text(etiqueta, { fontSize = 11, color = theme.muted(), flexGrow = 1 })),
			ui.label(layout.text(valor, { fontSize = 11, color = theme.text() })),
		}))
	end
	-- Motores detectados: nombre + versión, o el aviso de que falta.
	local motores: { string } = {}
	for _, motor in ipairs(enginesList()) do
		local nombre = tostring(motor.name or "?")
		table.insert(motores, if motor.available ~= false then nombre .. " " .. tostring(motor.version or "") else nombre .. " (—)")
	end
	if #motores > 0 then
		par(T("desktop.daemon.engines"), table.concat(motores, " · "))
	end
	par(T("desktop.daemon.version"), tostring(info.serverVersion or "-"))
	par(T("desktop.daemon.driver"), tostring(info.driver or "-"))
	par(T("desktop.daemon.cpu"), tostring(info.ncpu or 0) .. " vCPU")
	par(T("desktop.daemon.memory"), string.format("%.1f GB", (tonumber(info.memTotal) or 0) / 1073741824))
	par(T("desktop.daemon.os"), tostring(info.os or "-") .. " · " .. tostring(info.arch or "-"))
	return ui.column({ gap = 6, padding = 10, radius = 10, fill = theme.surface(), align = "stretch" }, filas)
end

local function eventRow(evento: any): any
	-- `docker events` manda "exec_start:/bin/sh -c …": la columna muestra el
	-- verbo y el resto va al tooltip.
	local accion = tostring(evento.action or "")
	local detalle = ""
	local verbo, resto = string.match(accion, "^([^:]+):(.*)$")
	if verbo ~= nil then
		accion = verbo
		detalle = resto
	end
	-- La hora se recorta a HH:MM:SS: `docker events --json` trae el
	-- timestamp ISO completo (largo y de ancho variable) y, como el `width`
	-- de un label no se aplica, cada fila quedaba desplazada distinto: los
	-- eventos salían escalonados.
	local hora = string.match(tostring(evento.time or ""), "(%d%d:%d%d:%d%d)")
	if hora == nil then
		hora = tostring(evento.time or "")
	end
	local color = if accion == "die" or accion == "destroy" then theme.danger() elseif accion == "start" then theme.ok() else theme.dim()
	-- Las columnas van dentro de un flex con `width`: el host descarta el
	-- `width` de un label, así que con labels sueltos cada fila arrancaba
	-- en una x distinta.
	return ui.row({ gap = 10, align = "stretch", padding = 4 }, {
		celda(hora, 70, { fontSize = 11, color = theme.dim() }),
		celda(accion, 90, { fontSize = 11, color = color, tooltip = (if detalle ~= "" then detalle else nil) }),
		ui.label(layout.text(tostring(evento.name or evento.image or ""), { fontSize = 12, color = theme.text(), flexGrow = 1 })),
	})
end

local function dashboardView(): any
	local st = status()
	-- El estado directo: la caché del módulo puede tener el valor viejo.
	local disco = noctalia.state.get(DISK_KEY)
	if type(disco) ~= "table" or type(disco.rows) ~= "table" or #disco.rows == 0 then
		disco = state.table(DISK_KEY)
	end
	local stats = statsRows()
	local eventos = eventRows()

	local tarjetas: { any } = {}
	table.insert(tarjetas, metricCard(
		T("desktop.metric.containers"),
		tostring(tonumber(st.running) or 0) .. "/" .. tostring(tonumber(st.containers) or 0),
		T("desktop.metric.running"),
		theme.ok(),
		CARD_W
	))
	table.insert(tarjetas, metricCard(
		T("desktop.metric.images"),
		tostring(#list("images")),
		T("desktop.metric.stored"),
		theme.info(),
		CARD_W
	))
	table.insert(tarjetas, metricCard(
		T("desktop.metric.volumes"),
		tostring(#list("volumes")),
		T("desktop.metric.stored"),
		theme.info(),
		CARD_W
	))
	table.insert(tarjetas, metricCard(
		T("desktop.metric.networks"),
		tostring(#list("networks")),
		T("desktop.metric.stored"),
		theme.info(),
		CARD_W
	))
	-- El `total` del df es la salida de texto multilínea: en una tarjeta se ve
	-- vacío. Va el reclaimable (una línea) y el desglose debajo.
	-- Una línea por tipo: antes iban concatenadas con " · " y la tarjeta
	-- mostraba "Images 1.017MB · Co…" cortado.
	local detalle: { string } = {}
	local totalReclaim = 0
	for _, fila in ipairs(disco.rows or {}) do
		local valor = tostring(fila.reclaimable or "0B")
		totalReclaim = totalReclaim + layout.parseBytes(valor)
		table.insert(detalle, tostring(fila.type or "?") .. ": " .. valor)
	end
	table.insert(tarjetas, metricCard(
		T("desktop.metric.disk"),
		if totalReclaim > 0 then layout.humanBytes(totalReclaim) else "-",
		(if #detalle > 0 then detalle else T("desktop.metric.used")),
		theme.warn(),
		CARD_W
	))

	local top: { any } = {}
	for _, fila in ipairs(stats) do
		table.insert(top, topContainerRow(fila))
	end
	if #top == 0 then
		table.insert(top, emptyState(T("desktop.no_stats")))
	end

	local listaEventos: { any } = {}
	for _, evento in ipairs(eventos) do
		table.insert(listaEventos, eventRow(evento))
	end
	if #listaEventos == 0 then
		table.insert(listaEventos, emptyState(T("desktop.no_events")))
	end

	-- El dashboard reparte alto y ancho con números: el host no reparte el
	-- alto con `flexGrow` y las cinco tarjetas no entran con ancho elástico.
	local filaH = CONTENT_H - CONTENT_PAD * 2 - CARD_H - 10
	local izquierdaH = filaH - 20 - 22 - 16
	local derechaH = filaH - 20 - 24 - 152 - 20 - 22 - 24
	return ui.column({ height = CONTENT_H, gap = 10, padding = CONTENT_PAD, align = "stretch" }, {
		ui.row({ gap = CARD_GAP, align = "stretch" }, tarjetas),
		ui.row({ height = filaH, gap = 12, align = "stretch" }, {
			ui.column({ gap = 8, flexGrow = 3, align = "stretch" }, {
				sectionTitle(T("desktop.top_containers")),
				kit.tableHeader({
					{ text = T("desktop.col.name") },
					{ text = T("panel.detail.cpu"), ancho = 140 },
					{ text = T("panel.detail.memory"), ancho = 170 },
				}),
				ui.scroll(layout.merge({ key = "dash-stats", align = "stretch", gap = 4 }, layout.scrollExtra(izquierdaH, false)), top),
			}),
			ui.column({ gap = 8, flexGrow = 2, align = "stretch" }, {
				sectionTitle(T("desktop.daemon.title")),
				daemonInfo(),
				sectionTitle(T("desktop.recent_events")),
				kit.tableHeader({
					{ text = T("desktop.col.time"), ancho = 70 },
					{ text = T("desktop.col.action"), ancho = 90 },
					{ text = T("desktop.col.container") },
				}),
				ui.scroll(layout.merge({ key = "dash-events", align = "stretch", gap = 2 }, layout.scrollExtra(derechaH, false)), listaEventos),
			}),
		}),
	})
end

-- ── contenedores ───────────────────────────────────────────────────────

local function containerRow(container: any, indice: number, stats: { [string]: any }): any
	local estado = tostring(container.state or "")
	local corriendo = estado == "running"
	local pausado = estado == "paused"
	local fila = stats[tostring(container.name or "")]
	local cpu = tonumber(fila and fila.cpuPct or 0) or 0
	local mem = tonumber(fila and fila.memPct or 0) or 0
	local alpha = if S.anim.t < 1 then anim.stagger(indice, anim.ease_out(S.anim.t), 0.03) else 1
	local id = tostring(container.id or "")
	local nombre = tostring(container.name or "")
	local confirming = S.confirm == "remove:" .. id

	local puertos: { any } = {}
	for _, puerto in ipairs(type(container.ports) == "table" and container.ports or {}) do
		table.insert(puertos, chip(tostring(puerto.hostPort or 0) .. "→" .. tostring(puerto.containerPort or 0), theme.dim()))
		if #puertos >= 2 then
			break
		end
	end
	if #puertos == 0 then
		table.insert(puertos, ui.label(layout.text("-", { fontSize = 11, color = theme.dim() })))
	end

	-- El menú guarda las acciones secundarias: diez íconos en la fila no
	-- entran y se comen la columna del nombre. El host pone el menú nativo.
	local menu = {
		{ kind = "header", label = nombre },
		{ id = "restart", label = T("desktop.action.restart") },
		{ id = if pausado then "unpause" else "pause", label = if pausado then T("desktop.action.unpause") else T("desktop.action.pause") },
		{ id = "top", label = T("desktop.action.top") },
		{ id = "diff", label = T("desktop.action.diff") },
		{ id = "exec", label = T("desktop.action.exec") },
		{ id = "commit", label = T("desktop.action.commit") },
		{ id = "rename", label = T("desktop.action.rename") },
		{ id = "copy", label = T("desktop.action.copy") },
		{ id = "remove", label = if confirming then T("desktop.action.confirm") else T("desktop.action.remove") },
	}

	return ui.row({
		key = "cont-" .. id,
		height = ROW_H,
		gap = 10,
		paddingH = 10,
		align = "center",
		radius = 8,
		fill = theme.raised(),
		opacity = alpha,
	}, {
		ui.box({ width = 3, height = 28, radius = 2, fill = stateColor(estado) }),
		ui.column({ gap = 1, flexGrow = 1, align = "start" }, {
			ui.row({ gap = 6, align = "center" }, {
				ui.label(layout.text(nombre, { fontSize = 13, fontWeight = "semibold" })),
				chip(estado, stateColor(estado)),
				kit.engineChip(tostring(container.engine or ""), enginesList()),
			}),
			ui.label(layout.text(layout.ellipsis(tostring(container.image or ""), 48), { fontSize = 11, color = theme.muted() })),
		}),
		ui.row({ width = 190, gap = 4, align = "center" }, puertos),
		kit.celda(string.format("cpu %.1f%% · mem %.1f%%", cpu, mem), 140, { fontSize = 11, color = theme.muted() }),
		ui.row({ gap = 2, align = "center" }, {
			iconButton(
				if corriendo then "player-stop" else "player-play",
				if corriendo then T("desktop.action.stop") else T("desktop.action.start"),
				true,
				function()
					send({ action = if corriendo then "stop" else "start", id = id })
				end
			),
			iconButton("file-text", T("desktop.action.logs"), true, function()
				S.target = id
				S.detailTab = "logs"
				S.section = "detail"
				send({ action = "detail", id = id })
				send({ action = "logs", id = id })
				render()
			end),
			iconButton("eye", T("desktop.action.inspect"), true, function()
				S.target = id
				S.detailTab = "summary"
				S.section = "detail"
				send({ action = "detail", id = id })
				render()
			end),
			ui.button({
				glyph = "dots",
				controlSize = "sm",
				variant = "ghost",
				tooltip = T("desktop.action.more"),
				onClick = function()
					if panel.openContextMenu == nil then
						return
					end
					panel.openContextMenu({
						items = menu,
						onActivate = function(accion: string)
							if accion == "remove" then
								if not confirming then
									S.confirm = "remove:" .. id
									render()
									return
								end
								S.confirm = nil
								send({ action = "remove", id = id })
								render()
							elseif accion == "restart" or accion == "pause" or accion == "unpause" then
								send({ action = accion, id = id })
							elseif accion == "top" or accion == "diff" then
								S.target = id
								S.detailTab = accion
								S.section = "detail"
								send({ action = accion, id = id })
								render()
							elseif accion == "exec" then
								S.execId = id
								S.section = "terminal"
								S.page = 1
								send({ action = "detail", id = id })
								render()
							elseif accion == "commit" then
								S.target = id
								S.form.commitRepo = ""
								S.form.commitTag = "latest"
								S.form.commitMessage = ""
								S.section = "commit"
								render()
							elseif accion == "rename" then
								S.target = id
								S.form.rename = nombre
								S.section = "rename"
								render()
							elseif accion == "copy" then
								S.target = id
								S.form.copySource = ""
								S.form.copyTarget = ""
								S.section = "copy"
								render()
							end
						end,
					})
				end,
			}),
		}),
	})
end

local function containersToolbar(): any
	local botones: { any } = {
		ui.input({
			key = "desk-search",
			value = S.query,
			placeholder = T("desktop.search"),
			controlSize = "sm",
			width = 240,
			onChange = function(texto: any)
				S.query = tostring(texto or "")
				S.page = 1
				render()
			end,
		}),
	}
	local filtros = {
		{ value = "all", key = "desktop.filter.all" },
		{ value = "running", key = "desktop.filter.running" },
		{ value = "stopped", key = "desktop.filter.stopped" },
	}
	for _, filtro in ipairs(filtros) do
		local activo = S.filter == filtro.value
		table.insert(botones, ui.button({
			text = T(filtro.key),
			controlSize = "sm",
			variant = if activo then "secondary" else "ghost",
			selected = activo,
			onClick = function()
				if S.filter == filtro.value then
					return
				end
				S.filter = filtro.value
				S.page = 1
				render()
			end,
		}))
	end
	-- Filtro por motor: sólo cuando docker y podman conviven.
	if enginesDisponibles() > 1 then
		for _, motor in ipairs({ "all", "docker", "podman" }) do
			local activo = S.engineFilter == motor
			table.insert(botones, ui.button({
				text = if motor == "all" then T("desktop.filter.all") else motor,
				controlSize = "sm",
				variant = if activo then "secondary" else "ghost",
				selected = activo,
				onClick = function()
					if S.engineFilter == motor then
						return
					end
					S.engineFilter = motor
					S.page = 1
					render()
				end,
			}))
		end
	end
	table.insert(botones, ui.spacer({ flexGrow = 1 }))
	table.insert(botones, ui.button({
		glyph = "plus",
		controlSize = "sm",
		variant = "outline",
		tooltip = T("panel.run"),
		onClick = function()
			S.form.runImage = ""
			S.form.runName = ""
			S.form.runPorts = ""
			S.form.runEnv = ""
			S.section = "run"
			render()
		end,
	}))
	return ui.row({ height = TOOLBAR_H, gap = 8, align = "center" }, botones)
end

local function containersView(): any
	local items = filtered("containers")
	local stats = statsByName()
	local perPage = pageSize()
	local pages = math.max(1, math.ceil(#items / perPage))
	local page = math.max(1, math.min(S.page, pages))
	local first = (page - 1) * perPage + 1
	local last = math.min(#items, first + perPage - 1)
	local filas: { any } = {}
	for indice = first, last do
		table.insert(filas, containerRow(items[indice], indice - first + 1, stats))
	end
	if #items == 0 then
		table.insert(filas, emptyState(T("desktop.empty")))
	end
	-- Alto por partes: toolbar + cabecera de tabla + scroll + pie.
	local altoScroll = CONTENT_H - CONTENT_PAD * 2 - TOOLBAR_H - 22 - FOOTER_H - 24
	return ui.column({ height = CONTENT_H, gap = 8, padding = CONTENT_PAD, align = "stretch" }, {
		containersToolbar(),
		kit.tableHeader({
			{ text = T("desktop.col.name") },
			{ text = T("desktop.col.ports"), ancho = 190 },
			{ text = T("desktop.col.usage"), ancho = 140 },
			{ text = "", ancho = 132 },
		}),
		ui.column({ height = altoScroll, align = "stretch" }, {
			ui.scroll(layout.merge({ key = "cont-scroll", align = "stretch", gap = 4 }, layout.scrollExtra(altoScroll, false)), filas),
		}),
		pageFooter(#items, pages),
	})
end

-- ── imágenes ───────────────────────────────────────────────────────────

local function imageRow(imagen: any, indice: number): any
	local titulo = tostring(imagen.repository or "") .. ":" .. tostring(imagen.tag or "")
	if imagen.dangling == true then
		titulo = T("panel.dangling")
	end
	local id = tostring(imagen.id or "")
	local alpha = if S.anim.t < 1 then anim.stagger(indice, anim.ease_out(S.anim.t), 0.03) else 1
	local confirming = S.confirm == "rmi:" .. id
	-- Mismo criterio que en contenedores: dos acciones visibles y el resto
	-- en el menú nativo del host.
	local menu = {
		{ kind = "header", label = titulo },
		{ id = "tag", label = T("desktop.action.tag") },
		{ id = "pull", label = T("desktop.action.pull") },
		{ id = "push", label = T("desktop.action.push") },
		{ id = "remove", label = if confirming then T("desktop.action.confirm") else T("desktop.action.remove") },
	}
	return ui.row({
		key = "img-" .. id,
		height = ROW_H,
		gap = 10,
		paddingH = 10,
		align = "center",
		radius = 8,
		fill = theme.raised(),
		opacity = alpha,
	}, {
		ui.column({ gap = 1, flexGrow = 1, align = "start" }, {
			ui.label(layout.text(layout.ellipsis(titulo, 56), { fontSize = 13, fontWeight = "semibold" })),
			ui.label(layout.text(string.sub(id, 1, 12) .. " · " .. tostring(imagen.size or ""), { fontSize = 11, color = theme.muted() })),
		}),
		kit.celda(tostring(imagen.createdAt or ""), 170, { fontSize = 11, color = theme.muted() }),
		ui.row({ gap = 2, align = "center" }, {
			iconButton("player-play", T("desktop.action.run"), true, function()
				S.form.runImage = titulo
				S.form.runName = ""
				S.form.runPorts = ""
				S.form.runEnv = ""
				S.section = "run"
				render()
			end),
			iconButton("history", T("desktop.action.history"), true, function()
				S.target = id
				send({ action = "history", id = id })
				render()
			end),
			ui.button({
				glyph = "dots",
				controlSize = "sm",
				variant = "ghost",
				tooltip = T("desktop.action.more"),
				onClick = function()
					if panel.openContextMenu == nil then
						return
					end
					panel.openContextMenu({
						items = menu,
						onActivate = function(accion: string)
							if accion == "tag" then
								S.target = id
								S.form.tagRepo = tostring(imagen.repository or "")
								S.form.tagTag = "latest"
								S.section = "tag"
								render()
							elseif accion == "pull" then
								send({ action = "registry", verb = "pull", image = titulo })
							elseif accion == "push" then
								send({ action = "registry", verb = "push", image = titulo })
							elseif accion == "remove" then
								if not confirming then
									S.confirm = "rmi:" .. id
									render()
									return
								end
								S.confirm = nil
								send({ action = "rmi", id = id })
								render()
							end
						end,
					})
				end,
			}),
		}),
	})
end

local function imagesView(): any
	local items = filtered("images")
	local perPage = pageSize()
	local pages = math.max(1, math.ceil(#items / perPage))
	local page = math.max(1, math.min(S.page, pages))
	local first = (page - 1) * perPage + 1
	local last = math.min(#items, first + perPage - 1)
	local filas: { any } = {}
	for indice = first, last do
		table.insert(filas, imageRow(items[indice], indice - first + 1))
	end
	if #items == 0 then
		table.insert(filas, emptyState(T("desktop.empty")))
	end
	local altoScroll = CONTENT_H - CONTENT_PAD * 2 - TOOLBAR_H - 22 - FOOTER_H - 24
	return ui.column({ height = CONTENT_H, gap = 8, padding = CONTENT_PAD, align = "stretch" }, {
		ui.row({ height = TOOLBAR_H, gap = 8, align = "center" }, {
			ui.input({
				key = "desk-search-img",
				value = S.query,
				placeholder = T("desktop.search"),
				controlSize = "sm",
				width = 240,
				onChange = function(texto: any)
					S.query = tostring(texto or "")
					S.page = 1
					render()
				end,
			}),
			ui.spacer({ flexGrow = 1 }),
			ui.button({
				glyph = "cloud-search",
				controlSize = "sm",
				variant = "outline",
				tooltip = T("desktop.hub_title"),
				onClick = function()
					S.section = "hub"
					render()
				end,
			}),
			ui.button({
				glyph = "hammer",
				controlSize = "sm",
				variant = "outline",
				tooltip = T("desktop.action.build"),
				onClick = function()
					S.section = "build"
					render()
				end,
			}),
		}),
		kit.tableHeader({
			{ text = T("desktop.col.name") },
			{ text = T("desktop.col.created"), ancho = 170 },
			{ text = "", ancho = 96 },
		}),
		ui.column({ height = altoScroll, align = "stretch" }, {
			ui.scroll(layout.merge({ key = "img-scroll", align = "stretch", gap = 4 }, layout.scrollExtra(altoScroll, false)), filas),
		}),
		pageFooter(#items, pages),
	})
end

-- ── volúmenes y redes ──────────────────────────────────────────────────

local function resourceRow(tab: string, titulo: string, detalle: string, id: string, indice: number): any
	local alpha = if S.anim.t < 1 then anim.stagger(indice, anim.ease_out(S.anim.t), 0.03) else 1
	local accion = if tab == "volumes" then "volume-rm" else "network-rm"
	local confirming = S.confirm == accion .. ":" .. id

	-- Los hijos se arman en una tabla y se agregan con `table.insert`: un
	-- `if ... else nil end` adentro de un literal de tabla no es válido en
	-- Luau (rompe el conteo de posicionales).
	-- Dos líneas: nombre y detalle debajo. Con una sola línea el detalle del
	-- volumen (64 hex + mountpoint) empujaba las acciones fuera de la fila.
	local hijos: { any } = {
		ui.column({ gap = 1, flexGrow = 1, align = "start" }, {
			ui.label(layout.text(layout.ellipsis(titulo, 44), { fontSize = 13, fontWeight = "semibold" })),
			ui.label(layout.text(layout.ellipsis(detalle, 86), { fontSize = 11, color = theme.muted(), tooltip = detalle })),
		}),
	}
	-- Detalle: `docker volume inspect` / `network inspect`. El resultado se
	-- publica en su propia clave y se muestra en una vista aparte.
	table.insert(hijos, iconButton("eye", T("desktop.action.inspect"), true, function()
		S.inspectKind = tab
		S.inspectName = id
		S.section = "inspect"
		send({ action = if tab == "volumes" then "volume_inspect" else "network_inspect", name = id })
		render()
	end))
	-- Respaldo: sólo los volúmenes tienen datos que valga la pena guardar.
	if tab == "volumes" then
		table.insert(hijos, iconButton("download", T("desktop.action.backup"), true, function()
			S.section = "volbackup"
			S.form.volBackupName = id
			S.form.volBackupPath = "~/Documents/backups/" .. id .. ".tar.gz"
			render()
		end))
	end
	table.insert(hijos, ui.button({
		text = if confirming then T("panel.confirm") else "",
		glyph = if confirming then nil else "trash",
		controlSize = "sm",
		variant = if confirming then "destructive" else "ghost",
		onClick = function()
			if not confirming then
				S.confirm = accion .. ":" .. id
				render()
				return
			end
			S.confirm = nil
			send({ action = accion, id = id })
			render()
		end,
	}))
	return ui.row({
		key = tab .. "-" .. id,
		height = ROW_H,
		gap = 10,
		paddingH = 10,
		align = "center",
		radius = 8,
		fill = theme.raised(),
		opacity = alpha,
	}, hijos)
end

local function resourcesView(tab: string): any
	local items = filtered(tab)
	local filas: { any } = {}
	for indice, item in ipairs(items) do
		if tab == "volumes" then
			table.insert(filas, resourceRow(tab, tostring(item.name or ""), tostring(item.driver or "") .. " · " .. tostring(item.mountpoint or ""), tostring(item.name or ""), indice))
		else
			table.insert(filas, resourceRow(tab, tostring(item.name or ""), tostring(item.driver or "") .. " · " .. tostring(item.scope or ""), tostring(item.name or ""), indice))
		end
	end
	if #items == 0 then
		table.insert(filas, emptyState(T("desktop.empty")))
	end
	local altoScroll = CONTENT_H - CONTENT_PAD * 2 - TOOLBAR_H - 22 - 24
	return ui.column({ height = CONTENT_H, gap = 8, padding = CONTENT_PAD, align = "stretch" }, {
		ui.row({ height = TOOLBAR_H, gap = 8, align = "center" }, {
			kit.chip(tostring(#items), theme.dim()),
			ui.spacer({ flexGrow = 1 }),
			ui.button({
				glyph = "plus",
				controlSize = "sm",
				variant = "outline",
				tooltip = T("desktop.create.title"),
				onClick = function()
					S.form.createKind = if tab == "volumes" then "volume" else "network"
					S.form.createName = ""
					S.section = "create"
					render()
				end,
			}),
		}),
		kit.tableHeader({
			{ text = T("desktop.col.name") },
			{ text = T("desktop.col.detail") },
			{ text = "", ancho = 96 },
		}),
		ui.column({ height = altoScroll, align = "stretch" }, {
			ui.scroll(layout.merge({ key = tab .. "-scroll", align = "stretch", gap = 4 }, layout.scrollExtra(altoScroll, false)), filas),
		}),
	})
end

-- ── compose ────────────────────────────────────────────────────────────

local function projectRow(project: any, indice: number): any
	local nombre = tostring(project.name or "")
	local estado = tostring(project.state or "stopped")
	local color = if estado == "running" then theme.ok() elseif estado == "partial" then theme.warn() else theme.dim()
	local servicios: { string } = {}
	for _, servicio in ipairs(type(project.services) == "table" and project.services or {}) do
		table.insert(servicios, tostring(servicio))
	end
	local corriendo = tonumber(project.running) or 0
	local total = tonumber(project.containers) or 0
	local alpha = if S.anim.t < 1 then anim.stagger(indice, anim.ease_out(S.anim.t), 0.03) else 1
	-- Igual que en contenedores: tres acciones visibles y el resto al menú.
	local menu = {
		{ kind = "header", label = nombre },
		{ id = "restart", label = T("desktop.action.restart") },
		{ id = "pull", label = T("desktop.action.pull") },
		{ id = "yaml", label = T("desktop.action.yaml") },
	}
	local hijos: { any } = {
		ui.row({ gap = 10, align = "center" }, {
			ui.label(layout.text(nombre, { fontSize = 13, fontWeight = "semibold" })),
			chip(estado, color),
			ui.label(layout.text(tostring(corriendo) .. "/" .. tostring(total) .. " " .. T("panel.detail.running"), { fontSize = 11, color = theme.muted() })),
			ui.label(layout.text(layout.ellipsis(table.concat(servicios, ", "), 52), { fontSize = 11, color = theme.dim(), flexGrow = 1 })),
			iconButton("player-play", T("desktop.action.up"), corriendo < total, function()
				send({ action = "compose", project = nombre, verb = "up" })
			end),
			iconButton("player-stop", T("desktop.action.down"), true, function()
				send({ action = "compose", project = nombre, verb = "down" })
			end),
			ui.button({
				glyph = "dots",
				controlSize = "sm",
				variant = "ghost",
				tooltip = T("desktop.action.more"),
				onClick = function()
					if panel.openContextMenu == nil then
						return
					end
					panel.openContextMenu({
						items = menu,
						onActivate = function(accion: string)
							if accion == "yaml" then
								S.composeName = nombre
								S.section = "composefile"
								send({ action = "compose_file", name = nombre })
								render()
							elseif accion == "restart" or accion == "pull" then
								send({ action = "compose", project = nombre, verb = accion })
							end
						end,
					})
				end,
			}),
		}),
	}
	local contenedores: { any } = {}
	for _, container in ipairs(list("containers")) do
		if tostring(container.project or "") == nombre then
			local cid = tostring(container.id or "")
			local cestado = tostring(container.state or "")
			table.insert(contenedores, ui.row({ gap = 8, align = "center" }, {
				ui.box({ width = 3, height = 18, radius = 2, fill = stateColor(cestado) }),
				celda(tostring(container.name or ""), 190, { fontSize = 12 }),
				celda(tostring(container.service or ""), 120, { fontSize = 11, color = theme.muted() }),
				ui.label(layout.text(layout.ellipsis(tostring(container.image or ""), 44), { fontSize = 11, color = theme.muted(), flexGrow = 1 })),
				chip(cestado, stateColor(cestado)),
				iconButton(
					if cestado == "running" then "player-stop" else "player-play",
					if cestado == "running" then T("desktop.action.stop") else T("desktop.action.start"),
					true,
					function()
						send({ action = if cestado == "running" then "stop" else "start", id = cid })
					end
				),
				iconButton("file-text", T("desktop.action.logs"), true, function()
					S.target = cid
					S.detailTab = "logs"
					S.section = "detail"
					send({ action = "detail", id = cid })
					send({ action = "logs", id = cid })
					render()
				end),
			}))
		end
	end
	if #contenedores > 0 then
		table.insert(hijos, kit.tableHeader({
			{ text = T("desktop.col.name"), ancho = 190 },
			{ text = T("desktop.col.detail"), ancho = 120 },
			{ text = T("desktop.col.image") },
			{ text = T("desktop.col.state"), ancho = 96 },
		}))
		for _, fila in ipairs(contenedores) do
			table.insert(hijos, fila)
		end
	end
	return ui.column({
		key = "stack-" .. nombre,
		gap = 4,
		padding = 10,
		radius = 10,
		fill = theme.raised(),
		opacity = alpha,
		align = "stretch",
	}, hijos)
end

-- Crear un volumen o una red nueva. El formulario va inline (y no con
-- `formView`) porque `formView` se declara más abajo en el archivo y Luau
-- no resuelve la referencia adelantada.
local function createView(): any
	local clase = tostring(S.form.createKind or "volume")
	local nombre = tostring(S.form.createName or "")
	return ui.column({ gap = 10, padding = 12, align = "stretch" }, {
		ui.row({ gap = 10, align = "center" }, {
			ui.button({
				glyph = "arrow-left",
				controlSize = "sm",
				variant = "ghost",
				onClick = function()
					S.section = if clase == "volume" then "volumes" else "networks"
					render()
				end,
			}),
			ui.label({
				text = T("desktop.create.title") .. " · " .. T("desktop.section." .. clase),
				fontSize = 16,
				fontWeight = "semibold",
			}),
		}),
		ui.row({ gap = 10, align = "stretch" }, {
			celda(T("desktop.create.name"), 170, { fontSize = 12, color = theme.muted() }),
			ui.input({
				key = "form-createName",
				value = nombre,
				placeholder = if clase == "volume" then "datos" else "bridge",
				controlSize = "sm",
				width = 320,
				onChange = function(texto: any)
					S.form.createName = tostring(texto or "")
				end,
			}),
		}),
		ui.row({ gap = 10, align = "stretch" }, {
			ui.button({
				text = T("desktop.form_send"),
				controlSize = "sm",
				variant = "primary",
				onClick = function()
					if nombre == "" then
						return
					end
					send({ action = "create", kind = clase, name = nombre })
					S.section = if clase == "volume" then "volumes" else "networks"
					S.form.createName = ""
					render()
				end,
			}),
		}),
	})
end

local function composeView(): any
	local proyectos = list("projects")
	local filas: { any } = {}
	for indice, project in ipairs(proyectos) do
		table.insert(filas, projectRow(project, indice))
	end
	if #proyectos == 0 then
		table.insert(filas, emptyState(T("desktop.no_stacks")))
	end
	local altoScroll = CONTENT_H - CONTENT_PAD * 2 - TOOLBAR_H - 24
	return ui.column({ height = CONTENT_H, gap = 8, padding = CONTENT_PAD, align = "stretch" }, {
		ui.row({ height = TOOLBAR_H, gap = 8, align = "center" }, {
			kit.chip(tostring(#proyectos), theme.dim()),
			ui.spacer({ flexGrow = 1 }),
		}),
		ui.column({ height = altoScroll, align = "stretch" }, {
			ui.scroll(layout.merge({ key = "compose-scroll", align = "stretch", gap = 8 }, layout.scrollExtra(altoScroll, false)), filas),
		}),
	})
end

-- ── el YAML del stack ──────────────────────────────────────────────────

-- `docker compose` no tiene un verbo que imprima el archivo, así que el CLI
-- (`b3l0w-docker compose-file`) resuelve la ruta con `compose ls` y lo lee.
local function composefileView(): any
	local datos = state.table(COMPOSEFILE_KEY)
	local nombre = tostring(S.composeName or datos.name or "")
	local texto = tostring(datos.text or "")
	local filas: { any } = {}
	if texto == "" then
		table.insert(filas, emptyState(if datos.error then tostring(datos.error) else T("desktop.compose_loading")))
	else
		for linea in string.gmatch(texto, "[^\n]+") do
			-- El comentario con la ruta que agrega el CLI va destacado.
			local esRuta = linea:sub(1, 2) == "# "
			table.insert(filas, ui.label({
				text = layout.ellipsis(linea, 130),
				fontSize = 11,
				fontFamily = "mono",
				color = if esRuta then theme.dim() else theme.text(),
			}))
		end
	end
	return ui.column({ height = CONTENT_H, gap = 8, padding = 12, align = "stretch" }, {
		ui.row({ gap = 10, align = "center" }, {
			ui.button({
				glyph = "arrow-left",
				controlSize = "sm",
				variant = "ghost",
				onClick = function()
					S.section = "compose"
					render()
				end,
			}),
			ui.label({ text = T("desktop.compose_title") .. " · " .. nombre, fontSize = 16, fontWeight = "semibold" }),
			ui.spacer({ flexGrow = 1 }),
			ui.label({ text = tostring(#texto) .. " " .. T("desktop.chars"), fontSize = 10, color = theme.dim() }),
		}),
		ui.scroll(layout.merge({ key = "composefile-scroll", align = "stretch", gap = 1 }, layout.scrollExtra(viewport(36), false)), filas),
	})
end

-- ── terminal ───────────────────────────────────────────────────────────

-- La terminal ejecuta el comando del campo: la declara antes de la vista
-- (un `local function` usado antes de declararse es un global nil).
local function ejecutarExec(): ()
	if S.execId == "" or S.execCommand == "" then
		return
	end
	table.insert(S.execHistory, S.execCommand)
	if #S.execHistory > 8 then
		table.remove(S.execHistory, 1)
	end
	send({ action = "exec", id = S.execId, command = S.execCommand })
	render()
end

local function terminalView(): any
	local exec = state.table(EXEC_KEY)
	local contenedores = runningContainers()
	local opciones: { string } = {}
	local indice = 0
	for i, container in ipairs(contenedores) do
		table.insert(opciones, tostring(container.name or ""))
		if tostring(container.id or "") == S.execId then
			indice = i - 1
		end
	end

	local salida = ""
	-- El exec puede venir con el id o con el nombre del contenedor (docker
	-- acepta las dos formas): se comparan los dos.
	local elegido = findContainer(S.execId)
	local nombreElegido = tostring(elegido and elegido.name or "")
	if S.execId ~= "" then
		local idExec = tostring(exec.id or "")
		if idExec == S.execId or (nombreElegido ~= "" and idExec == nombreElegido) then
			salida = tostring(exec.output or "")
		end
	end

	local rapidos: { any } = {}
	for _, comando in ipairs({ "ls -la", "ps aux", "cat /etc/os-release", "env" }) do
		table.insert(rapidos, ui.button({
			text = comando,
			controlSize = "sm",
			variant = "ghost",
			onClick = function()
				S.execCommand = comando
				render()
			end,
		}))
	end

	local altoSalida = CONTENT_H - CONTENT_PAD * 2 - 40 - 20 - 20 - 24
	return ui.column({ height = CONTENT_H, gap = 8, padding = CONTENT_PAD, align = "stretch" }, {
		ui.row({ height = 40, gap = 10, align = "center" }, {
			ui.label({ text = T("desktop.terminal_container"), fontSize = 12, color = theme.muted() }),
			ui.select({
				key = "exec-select",
				options = opciones,
				selectedIndex = indice,
				controlSize = "sm",
				width = 220,
				onChange = function(nuevo: any)
					local i = (tonumber(nuevo) or 0) + 1
					local container = contenedores[i]
					if container ~= nil then
						S.execId = tostring(container.id or "")
					end
					render()
				end,
			}),
			ui.input({
				key = "exec-cmd",
				value = S.execCommand,
				placeholder = T("desktop.terminal_command"),
				controlSize = "sm",
				flexGrow = 1,
				onChange = function(texto: any)
					S.execCommand = tostring(texto or "")
				end,
				onSubmit = function(texto: any)
					S.execCommand = tostring(texto or "")
					ejecutarExec()
				end,
			}),
			ui.button({
				text = T("desktop.terminal_run"),
				controlSize = "sm",
				variant = "primary",
				enabled = S.execId ~= "" and S.execCommand ~= "",
				onClick = function()
					ejecutarExec()
				end,
			}),
			ui.button({
				glyph = "terminal",
				controlSize = "sm",
				variant = "outline",
				tooltip = T("desktop.terminal_open"),
				enabled = S.execId ~= "",
				onClick = function()
					local container = findContainer(S.execId)
					send({ action = "shell", id = tostring(container and container.name or S.execId) })
				end,
			}),
		}),
		ui.row({ gap = 6, align = "stretch" }, {
			ui.label({ text = T("desktop.terminal_quick"), fontSize = 11, color = theme.dim() }),
			ui.spacer({ flexGrow = 1 }),
		}),
		ui.row({ gap = 6, align = "center" }, rapidos),
		ui.scroll(layout.merge({ key = "exec-out", align = "stretch", padding = 10, radius = 8, fill = theme.surface() }, layout.scrollExtra(altoSalida, false)), {
			ui.label({
				text = if salida == "" then T("desktop.terminal_empty") else salida,
				fontSize = 12,
				fontFamily = "mono",
				color = if salida == "" then theme.dim() else theme.text(),
			}),
		}),
	})
end

-- ── build ──────────────────────────────────────────────────────────────

local function buildView(): any
	return ui.column({ height = CONTENT_H, gap = 12, padding = CONTENT_PAD, align = "stretch" }, {
		sectionTitle(T("desktop.build_title")),
		ui.column({ gap = 8, padding = 12, radius = 10, fill = theme.raised(), align = "stretch" }, {
			ui.row({ gap = 10, align = "center" }, {
				celda(T("desktop.build_tag"), 150, { fontSize = 12, color = theme.muted() }),
				ui.input({
					key = "build-tag",
					value = S.form.buildTag,
					placeholder = "mi-imagen:latest",
					controlSize = "sm",
					width = 280,
					onChange = function(texto: any)
						S.form.buildTag = tostring(texto or "")
					end,
				}),
			}),
			ui.row({ gap = 10, align = "center" }, {
				celda(T("desktop.build_context"), 150, { fontSize = 12, color = theme.muted() }),
				ui.input({
					key = "build-context",
					value = S.form.buildContext,
					placeholder = ".",
					controlSize = "sm",
					width = 280,
					onChange = function(texto: any)
						S.form.buildContext = tostring(texto or "")
					end,
				}),
			}),
			ui.row({ gap = 10, align = "center" }, {
				celda(T("desktop.build_dockerfile"), 150, { fontSize = 12, color = theme.muted() }),
				ui.input({
					key = "build-dockerfile",
					value = S.form.buildDockerfile,
					placeholder = "Dockerfile",
					controlSize = "sm",
					width = 280,
					onChange = function(texto: any)
						S.form.buildDockerfile = tostring(texto or "")
					end,
				}),
				ui.spacer({ flexGrow = 1 }),
				ui.button({
					text = T("desktop.build_run"),
					controlSize = "sm",
					variant = "primary",
					enabled = S.form.buildTag ~= "",
					onClick = function()
						send({
							action = "build",
							tag = S.form.buildTag,
							context = S.form.buildContext,
							dockerfile = S.form.buildDockerfile,
						})
						render()
					end,
				}),
			}),
		}),
		ui.label(layout.text(T("desktop.build_hint"), { fontSize = 11, color = theme.muted() })),
	})
end

-- ── disco ──────────────────────────────────────────────────────────────

local function diskView(): any
	local filas: { any } = {}
	local totalReclaim = 0
	for _, fila in ipairs(diskRows()) do
		local recuperable = tostring(fila.reclaimable or "0B")
		totalReclaim = totalReclaim + layout.parseBytes(recuperable)
		table.insert(filas, ui.row({ gap = 10, align = "center", paddingH = 10, height = 44, radius = 8, fill = theme.raised() }, {
			celda(tostring(fila.type or ""), 150, { fontSize = 13, fontWeight = "semibold" }),
			celda(tostring(fila.total or 0) .. " (" .. tostring(fila.active or 0) .. ")", 120, { fontSize = 11, color = theme.muted() }),
			ui.label(layout.text(tostring(fila.size or ""), { fontSize = 12, color = theme.text(), flexGrow = 1 })),
			celda(recuperable, 150, { fontSize = 11, color = theme.warn() }),
		}))
	end
	if #filas == 0 then
		table.insert(filas, emptyState(T("desktop.empty")))
	end

	local targets: { any } = {}
	local destinos = { "containers", "images", "volumes", "builder", "system" }
	for _, destino in ipairs(destinos) do
		local confirmando = S.confirm == "prune:" .. destino
		table.insert(targets, ui.button({
			text = if confirmando then T("panel.confirm") else T("desktop.prune_" .. destino),
			controlSize = "sm",
			variant = if confirmando then "destructive" else "outline",
			onClick = function()
				if not confirmando then
					S.confirm = "prune:" .. destino
					render()
					return
				end
				S.confirm = nil
				send({ action = "prune", what = destino })
				render()
			end,
		}))
	end

	-- Alto por partes: título + header + scroll + fila de prune.
	local altoScroll = CONTENT_H - CONTENT_PAD * 2 - 22 - 22 - 24 - 44 - 24
	return ui.column({ height = CONTENT_H, gap = 8, padding = CONTENT_PAD, align = "stretch" }, {
		sectionTitle(T("desktop.disk_title")),
		kit.tableHeader({
			{ text = T("desktop.disk_type"), ancho = 150 },
			{ text = T("desktop.disk_active"), ancho = 120 },
			{ text = T("desktop.col.size") },
			{ text = T("desktop.disk_reclaimable"), ancho = 150 },
		}),
		ui.column({ height = altoScroll, align = "stretch" }, {
			ui.scroll(layout.merge({ key = "disk-scroll", align = "stretch", gap = 4 }, layout.scrollExtra(altoScroll, false)), filas),
		}),
		ui.row({ gap = 8, align = "center" }, {
			ui.label(layout.text(
				T("desktop.disk_reclaimable") .. ": " .. layout.humanBytes(totalReclaim),
				{ fontSize = 11, color = theme.muted(), flexGrow = 1 }
			)),
			ui.row({ gap = 6, align = "center" }, targets),
		}),
	})
end

-- ── eventos ────────────────────────────────────────────────────────────

-- Los paneles de Noctalia NO scrollean con la rueda de forma confiable
-- (el árbol crece y el host recorta, ignorando el `height` del scroll), así
-- que las listas largas se paginan: es la única forma de llegar al final.
local function eventsView(): any
	local eventos = eventRows()
	-- Una fila de evento mide ~24 px; con el alto de contenedor sólo
	-- entraban 10 y quedaba media pantalla sin usar.
	local perPage = pageSizeFor(24)
	local pages = math.max(1, math.ceil(#eventos / perPage))
	local page = math.max(1, math.min(S.page, pages))
	local first = (page - 1) * perPage + 1
	local last = math.min(#eventos, first + perPage - 1)
	local filas: { any } = {}
	for indice = first, last do
		table.insert(filas, eventRow(eventos[indice]))
	end
	if #filas == 0 then
		table.insert(filas, emptyState(T("desktop.no_events")))
	end
	local altoScroll = CONTENT_H - CONTENT_PAD * 2 - 22 - FOOTER_H - 24
	return ui.column({ height = CONTENT_H, gap = 8, padding = CONTENT_PAD, align = "stretch" }, {
		kit.tableHeader({
			{ text = T("desktop.col.time"), ancho = 70 },
			{ text = T("desktop.col.action"), ancho = 90 },
			{ text = T("desktop.col.container") },
		}),
		ui.column({ height = altoScroll, align = "stretch" }, {
			ui.scroll(layout.merge({ key = "events-scroll", align = "stretch", gap = 2 }, layout.scrollExtra(altoScroll, false)), filas),
		}),
		pageFooter(#eventos, pages),
	})
end

-- ── detalle (inspect) ──────────────────────────────────────────────────

local DETAIL_TABS = { "summary", "ports", "mounts", "env", "logs", "top", "diff" }

local function detailView(): any
	local id = S.target or ""
	local container = findContainer(id)
	local datos = state.table(DETAIL_KEY)
	local info = type(datos.inspect) == "table" and datos.inspect or {}
	local nombre = tostring((container and container.name) or info.name or id)
	local mapa = type(datos.stats) == "table" and datos.stats or {}
	local stats = mapa[id] or mapa[nombre]
	local tabs: { any } = {}
	for _, tab in ipairs(DETAIL_TABS) do
		local activa = S.detailTab == tab
		table.insert(tabs, ui.button({
			text = T("desktop.detail." .. tab),
			controlSize = "sm",
			variant = "ghost",
			selected = activa,
			onClick = function()
				S.detailTab = tab
				render()
			end,
		}))
	end

	local cuerpo: { any } = {}
	if S.detailTab == "summary" then
		-- Cada dato en una fila etiqueta + valor: antes eran labels sueltos
		-- con el ISO crudo, sin alinear y sin jerarquía.
		local datos: { any } = {}
		local function dato(etiqueta: string, valor: string, color: string?)
			table.insert(datos, ui.row({ gap = 8, align = "center" }, {
				celda(etiqueta, 120, { fontSize = 11, color = theme.muted() }),
				ui.label(layout.text(valor, { fontSize = 12, color = color or theme.text(), flexGrow = 1 })),
			}))
		end
		dato(T("desktop.col.image"), tostring(info.image or (container and container.image) or "-"))
		dato(T("panel.detail.started"), fechaLegible(tostring(info.startedAt or "")))
		dato(T("panel.detail.restarts"), tostring(info.restartCount or 0))
		dato(T("panel.detail.policy"), tostring(info.restartPolicy or "-"))
		if type(info.networks) == "table" and #info.networks > 0 then
			dato(T("panel.detail.networks"), table.concat(info.networks, ", "), theme.info())
		end
		dato(T("desktop.col.id"), string.sub(id, 1, 12))
		table.insert(cuerpo, ui.column({ gap = 6, padding = 12, radius = 10, fill = theme.raised(), align = "stretch" }, datos))

		-- Métricas en tarjetas: el texto plano "net · io · pids" no se leía.
		local metricas: { any } = {}
		if stats ~= nil then
			local cpuPct = tonumber(stats.cpuPct) or 0
			local memPct = tonumber(stats.memPct) or 0
			table.insert(metricas, metricCard(T("panel.detail.cpu"), string.format("%.1f%%", cpuPct), T("panel.detail.cpu"), theme.info(), 170))
			table.insert(metricas, metricCard(T("panel.detail.memory"), string.format("%.0f%%", memPct), tostring(stats.memUsage or "-"), theme.warn(), 210))
			table.insert(metricas, metricCard(T("desktop.detail.pids"), tostring(stats.pids or 0), T("desktop.detail.pids"), theme.dim(), 130))
		else
			table.insert(metricas, ui.label({ text = T("panel.detail.no_stats"), fontSize = 11, color = theme.dim() }))
		end
		table.insert(cuerpo, ui.row({ gap = 10, align = "stretch" }, metricas))
		if stats ~= nil then
			table.insert(cuerpo, ui.label(layout.text(
				T("desktop.detail.netio") .. " · " .. tostring(stats.netIo or "-") .. "     " ..
				T("desktop.detail.blockio") .. " · " .. tostring(stats.blockIo or "-"),
				{ fontSize = 11, color = theme.muted() }
			)))
		end
		-- Límites de CPU y memoria: `docker update` los aplica en caliente,
		-- sin recrear el contenedor.
		table.insert(cuerpo, ui.column({ gap = 8, padding = 12, radius = 10, fill = theme.raised(), align = "stretch" }, {
			ui.label({ text = T("desktop.limits_title"), fontSize = 12, fontWeight = "semibold" }),
			ui.row({ gap = 8, align = "center" }, {
			celda(T("desktop.limits_cpus"), 90, { fontSize = 11, color = theme.muted() }),
			ui.input({
				key = "form-limitCpus",
				value = tostring(S.form.limitCpus or ""),
				placeholder = "0.5",
				controlSize = "sm",
				width = 90,
				onChange = function(texto: any)
					S.form.limitCpus = tostring(texto or "")
				end,
			}),
			celda(T("desktop.limits_memory"), 80, { fontSize = 11, color = theme.muted() }),
			ui.input({
				key = "form-limitMemory",
				value = tostring(S.form.limitMemory or ""),
				placeholder = "512m",
				controlSize = "sm",
				width = 90,
				onChange = function(texto: any)
					S.form.limitMemory = tostring(texto or "")
				end,
			}),
			ui.button({
				text = T("desktop.limits_apply"),
				controlSize = "sm",
				variant = "primary",
				enabled = (tostring(S.form.limitCpus or "") ~= "" or tostring(S.form.limitMemory or "") ~= ""),
				onClick = function()
					if tostring(S.form.limitCpus or "") == "" and tostring(S.form.limitMemory or "") == "" then
						return
					end
					send({
						action = "update_limits",
						id = id,
						cpus = S.form.limitCpus or "",
						memory = S.form.limitMemory or "",
					})
				end,
			}),
			}),
		}))
	elseif S.detailTab == "ports" then
		-- Cada puerto publicado se abre en el navegador con un clic: es lo
		-- que hace Docker Desktop y ahorra copiar el puerto a mano.
		for _, puerto in ipairs((container and container.ports) or {}) do
			local hostPort = tostring(puerto.hostPort or 0)
			-- El CLI ya calcula la URL; si no viene, se arma con el puerto.
			local url = tostring(puerto.url or ("http://localhost:" .. hostPort))
			table.insert(cuerpo, ui.row({ gap = 8, align = "stretch" }, {
				ui.label({
					text = tostring(puerto.hostIp or "") .. ":" .. hostPort .. " → " .. tostring(puerto.containerPort or "") .. "/" .. tostring(puerto.protocol or "tcp"),
					fontSize = 12,
					color = theme.info(),
					flexGrow = 1,
				}),
				iconButton("external-link", T("desktop.open_port"), true, function()
					-- El panel no lanza procesos: el service abre la URL.
					send({ action = "open_url", url = url })
				end),
			}))
		end
		if #cuerpo == 0 then
			table.insert(cuerpo, ui.label({ text = T("panel.no_ports"), fontSize = 12, color = theme.dim() }))
		end
	elseif S.detailTab == "mounts" then
		for _, mount in ipairs(type(info.mounts) == "table" and info.mounts or {}) do
			table.insert(cuerpo, ui.label({ text = tostring(mount.destination or "") .. "  ←  " .. tostring(mount.source or ""), fontSize = 12, color = theme.text() }))
		end
		if #cuerpo == 0 then
			table.insert(cuerpo, ui.label({ text = T("panel.detail.no_mounts"), fontSize = 12, color = theme.dim() }))
		end
	elseif S.detailTab == "env" then
		for _, variable in ipairs(type(info.env) == "table" and info.env or {}) do
			table.insert(cuerpo, ui.label({ text = tostring(variable), fontSize = 11, color = theme.text() }))
		end
		if #cuerpo == 0 then
			table.insert(cuerpo, ui.label({ text = T("panel.detail.no_env"), fontSize = 12, color = theme.dim() }))
		end
	elseif S.detailTab == "top" then
		-- Los procesos que corren dentro del contenedor (docker top).
		local top = state.table(TOP_KEY)
		local filas = type(top.rows) == "table" and top.rows or {}
		if #filas == 0 then
			table.insert(cuerpo, emptyState(T("desktop.detail.no_top")))
		else
			for _, fila in ipairs(filas) do
				local texto = tostring(fila)
				table.insert(cuerpo, ui.label({ text = layout.ellipsis(texto, 90), fontSize = 11, color = theme.muted() }))
			end
		end
	elseif S.detailTab == "diff" then
		-- Los cambios del sistema de archivos del contenedor (docker diff).
		local diff = state.table(DIFF_KEY)
		local filas = type(diff.rows) == "table" and diff.rows or {}
		if #filas == 0 then
			table.insert(cuerpo, emptyState(T("desktop.detail.no_diff")))
		else
			for _, fila in ipairs(filas) do
				local texto = tostring(fila)
				local color = if texto:sub(1, 2) == "A " then theme.ok()
					elseif texto:sub(1, 2) == "D " then theme.danger()
					else theme.warn()
				table.insert(cuerpo, ui.label({ text = layout.ellipsis(texto, 90), fontSize = 11, color = color }))
			end
		end
	else
		-- Logs. Dos fuentes: el snapshot (`--tail 80`, una pasada) y el
		-- seguimiento en vivo. Noctalia no tiene timers, así que el "en vivo"
		-- lo mantiene un proceso externo (`b3l0w-docker logs-stream`) que
		-- escribe a un archivo; acá se lee con `readFile` al refrescar.
		local stream = state.table(LOGSTREAM_KEY)
		local activo = tostring(stream.id or "") == id and stream.active == true
		local vivo = ""
		if activo and tostring(stream.path or "") ~= "" then
			local ok, datos = pcall(noctalia.readFile, tostring(stream.path))
			if ok and type(datos) == "string" then
				vivo = datos
			end
		end
		local logs = state.table(LOGS_KEY)
		local texto = if #vivo > 0 then vivo
			elseif tostring(logs.id or "") == id then tostring(logs.text or "")
			else T("panel.logs_loading")
		-- Sólo las últimas 200 líneas: el archivo del seguimiento crece sin
		-- tope y publicarlo entero quemaría el render.
		-- El contenedor emite logs con colores ANSI: sin limpiarlos se lee
		-- `[0m[90mTRC[0m` en vez del nivel. Se quitan los escapes CSI.
		texto = texto:gsub("\27%[[%d;]*m", "")
		texto = texto:gsub("\27%[[%d;]*[A-Za-z]", "")
		local lineas: { string } = {}
		for linea in string.gmatch(texto, "[^\n]+") do
			table.insert(lineas, linea)
		end
		local desde = math.max(1, #lineas - 199)
		local visibles: { any } = {}
		for indice = desde, #lineas do
			table.insert(visibles, ui.label({
				text = layout.ellipsis(tostring(lineas[indice]), 120),
				fontSize = 10,
				color = theme.muted(),
				fontFamily = "mono",
			}))
		end
		if #visibles == 0 then
			table.insert(visibles, emptyState(T("desktop.detail.no_logs")))
		end
		table.insert(cuerpo, ui.row({ gap = 6, align = "center" }, {
			ui.button({
				text = if activo then T("desktop.logs_stop") else T("desktop.logs_follow"),
				glyph = if activo then "player-stop" else "player-play",
				controlSize = "sm",
				variant = if activo then "destructive" else "outline",
				onClick = function()
					if activo then
						send({ action = "logs_stop", id = id })
					else
						send({ action = "logs_stream", id = id })
					end
				end,
			}),
			ui.button({
				text = T("desktop.logs_refresh"),
				glyph = "refresh",
				controlSize = "sm",
				variant = "ghost",
				onClick = function() render() end,
			}),
			ui.spacer({ flexGrow = 1 }),
			ui.label({
				text = if activo then T("desktop.logs_live_on") else T("desktop.logs_live_off"),
				fontSize = 10,
				color = if activo then theme.ok() else theme.dim(),
			}),
			ui.label({ text = tostring(#lineas) .. " " .. T("desktop.logs_lines"), fontSize = 10, color = theme.dim() }),
		}))
		table.insert(cuerpo, ui.scroll({ key = "logs-scroll", align = "stretch", gap = 1, flexGrow = 1 }, visibles))
	end

	-- `height = CONTENT_H`: el scroll del cuerpo recibe su viewport numérico
	-- y el header/tabs quedan fijos arriba.
	return ui.column({ height = CONTENT_H, gap = 10, padding = 12, align = "stretch" }, {
		ui.row({ gap = 10, align = "stretch" }, {
			ui.button({
				glyph = "arrow-left",
				controlSize = "sm",
				variant = "ghost",
				tooltip = T("desktop.detail.back"),
				onClick = function()
					S.target = nil
					S.section = "containers"
					render()
				end,
			}),
			ui.label({ text = nombre, fontSize = 16, fontWeight = "semibold" }),
			chip(tostring(info.state or (container and container.state) or ""), stateColor(tostring(info.state or ""))),
			kit.engineChip(tostring((container and container.engine) or ""), enginesList()),
			ui.label(layout.text(string.sub(id, 1, 12), { fontSize = 11, color = theme.dim() })),
			ui.spacer({ flexGrow = 1 }),
		}),
		-- `height` + `align = "center"`: con `stretch` el botón seleccionado
		-- se estiraba al alto del row y la pestaña "Summary" salía como un
		-- bloque enorme.
		ui.row({ gap = 6, align = "center", height = 34 }, tabs),
		ui.scroll(layout.merge({ key = "detail-scroll", align = "stretch", gap = 4 }, layout.scrollExtra(viewport(82), false)), cuerpo),
	})
end

-- ── formularios ────────────────────────────────────────────────────────

-- Los campos escriben en `S.form[clave]`: el valor vive en el estado del
-- panel, no en la tabla de campos (que se reconstruye en cada render).
local function formView(titulo: string, campos: { any }, alEnviar: () -> ()): any
	local hijos: { any } = {
		ui.row({ gap = 10, align = "stretch" }, {
			ui.button({
				glyph = "arrow-left",
				controlSize = "sm",
				variant = "ghost",
				onClick = function()
					S.section = "containers"
					S.target = nil
					render()
				end,
			}),
			ui.label({ text = titulo, fontSize = 16, fontWeight = "semibold" }),
		}),
	}
	for _, campo in ipairs(campos) do
		local clave = tostring(campo.clave)
		table.insert(hijos, ui.row({ gap = 10, align = "stretch" }, {
			celda(campo.etiqueta, 170, { fontSize = 12, color = theme.muted() }),
			ui.input({
				key = "form-" .. clave,
				value = S.form[clave] or "",
				placeholder = campo.placeholder or "",
				controlSize = "sm",
				width = 320,
				onChange = function(texto: any)
					S.form[clave] = tostring(texto or "")
				end,
			}),
		}))
	end
	table.insert(hijos, ui.row({ gap = 10, align = "stretch" }, {
		ui.button({
			text = T("desktop.form_send"),
			controlSize = "sm",
			variant = "primary",
			onClick = function()
				alEnviar()
				render()
			end,
		}),
	}))
	return ui.column({ gap = 10, padding = 12, align = "stretch" }, hijos)
end

local function renameView(): any
	local id = S.target or ""
	return formView(T("desktop.rename_title"), {
		{ etiqueta = T("desktop.rename_name"), clave = "rename", placeholder = "mi-contenedor" },
	}, function()
		send({ action = "rename", id = id, name = S.form.rename })
		S.section = "containers"
		S.target = nil
	end)
end

local function commitView(): any
	local id = S.target or ""
	return formView(T("desktop.commit_title"), {
		{ etiqueta = T("desktop.commit_repo"), clave = "commitRepo", placeholder = "mi-imagen" },
		{ etiqueta = T("desktop.commit_tag"), clave = "commitTag", placeholder = "latest" },
		{ etiqueta = T("desktop.commit_message"), clave = "commitMessage", placeholder = "..." },
	}, function()
		send({
			action = "commit",
			id = id,
			repo = S.form.commitRepo,
			tag = S.form.commitTag,
			message = S.form.commitMessage,
		})
		S.section = "containers"
		S.target = nil
	end)
end

local function copyView(): any
	local id = S.target or ""
	return formView(T("desktop.copy_title"), {
		{ etiqueta = T("desktop.copy_source"), clave = "copySource", placeholder = "/app/log.txt" },
		{ etiqueta = T("desktop.copy_target"), clave = "copyTarget", placeholder = "~/log.txt" },
	}, function()
		send({ action = "cp", id = id, source = S.form.copySource, target = S.form.copyTarget })
		S.section = "containers"
		S.target = nil
	end)
end

local function tagView(): any
	local id = S.target or ""
	return formView(T("desktop.tag_title"), {
		{ etiqueta = T("desktop.tag_repo"), clave = "tagRepo", placeholder = "mi-imagen" },
		{ etiqueta = T("desktop.tag_tag"), clave = "tagTag", placeholder = "latest" },
	}, function()
		send({ action = "tag", id = id, repo = S.form.tagRepo, tag = S.form.tagTag })
		S.section = "images"
		S.target = nil
	end)
end

local function runView(): any
	return formView(T("panel.run_title"), {
		{ etiqueta = T("panel.form.image"), clave = "runImage", placeholder = "nginx:latest" },
		{ etiqueta = T("panel.form.name"), clave = "runName", placeholder = "mi-nginx" },
		{ etiqueta = T("panel.form.ports"), clave = "runPorts", placeholder = "8080:80" },
		{ etiqueta = T("panel.form.env"), clave = "runEnv", placeholder = "KEY=valor" },
	}, function()
		local puertos: { string } = {}
		for puerto in string.gmatch(S.form.runPorts or "", "[^,\n]+") do
			local limpio = string.gsub(puerto, "%s", "")
			if limpio ~= "" then
				table.insert(puertos, limpio)
			end
		end
		local env: { string } = {}
		if S.form.runEnv ~= nil and S.form.runEnv ~= "" then
			table.insert(env, S.form.runEnv)
		end
		send({
			action = "run",
			image = S.form.runImage,
			name = S.form.runName,
			ports = puertos,
			env = env,
		})
		S.section = "containers"
	end)
end

-- ── render ─────────────────────────────────────────────────────────────

-- ── respaldo de volumen y detalle de recurso ───────────────────────────

-- Respaldo de un volumen: el nombre viene de la fila y la ruta la elige el
-- usuario (por defecto ~/Documents/backups/<volumen>.tar.gz).
local function volBackupView(): any
	local nombre = tostring(S.form.volBackupName or "")
	local ruta = tostring(S.form.volBackupPath or "")
	local puede = nombre ~= "" and ruta ~= ""
	return ui.column({ gap = 10, padding = 12, align = "stretch" }, {
		ui.row({ gap = 10, align = "stretch" }, {
			ui.button({
				glyph = "arrow-left",
				controlSize = "sm",
				variant = "ghost",
				onClick = function()
					S.section = "volumes"
					render()
				end,
			}),
			ui.label({ text = T("desktop.backup_title"), fontSize = 16, fontWeight = "semibold" }),
		}),
		ui.row({ gap = 10, align = "stretch" }, {
			celda(T("desktop.backup_volume"), 170, { fontSize = 12, color = theme.muted() }),
			ui.label({ text = nombre, fontSize = 13 }),
		}),
		ui.row({ gap = 10, align = "stretch" }, {
			celda(T("desktop.backup_path"), 170, { fontSize = 12, color = theme.muted() }),
			ui.input({
				key = "form-volBackupPath",
				value = ruta,
				placeholder = "~/Documents/backups/volumen.tar.gz",
				controlSize = "sm",
				width = 480,
				onChange = function(texto: any)
					S.form.volBackupPath = tostring(texto or "")
				end,
			}),
		}),
		ui.row({ gap = 8, align = "stretch" }, {
			ui.button({
				text = T("desktop.backup_run"),
				controlSize = "sm",
				variant = "primary",
				enabled = puede,
				onClick = function()
					if not puede then
						return
					end
					send({ action = "volume_export", name = nombre, out = S.form.volBackupPath })
					S.section = "volumes"
					render()
				end,
			}),
			ui.label({ text = T("desktop.backup_hint"), fontSize = 11, color = theme.dim() }),
		}),
		-- Restaurar: el camino inverso. Crea el volumen si no existe y
		-- descomprime el tar.gz adentro.
		ui.row({ gap = 10, align = "stretch" }, {
			celda(T("desktop.restore_title"), 170, { fontSize = 12, color = theme.warn() }),
			ui.input({
				key = "form-volRestorePath",
				value = tostring(S.form.volRestorePath or ""),
				placeholder = "~/Documents/backups/volumen.tar.gz",
				controlSize = "sm",
				width = 480,
				onChange = function(texto: any)
					S.form.volRestorePath = tostring(texto or "")
				end,
			}),
		}),
		ui.row({ gap = 8, align = "stretch" }, {
			ui.button({
				text = T("desktop.restore_run"),
				controlSize = "sm",
				variant = "outline",
				enabled = nombre ~= "" and tostring(S.form.volRestorePath or "") ~= "",
				onClick = function()
					if nombre == "" or tostring(S.form.volRestorePath or "") == "" then
						return
					end
					send({ action = "volume_import", name = nombre, inPath = S.form.volRestorePath })
					S.section = "volumes"
					render()
				end,
			}),
			ui.label({ text = T("desktop.restore_hint"), fontSize = 11, color = theme.dim() }),
		}),
	})
end

-- ── búsqueda en Docker Hub ──────────────────────────────────────────────

-- Los resultados de `docker search` vienen como tabla de texto alineada
-- (NAME / DESCRIPTION / STARS / OFFICIAL). Se parte por columnas fijas:
-- parsear por espacios rompe con las descripciones.
local function hubRows(): { any }
	local datos = state.table(HUB_KEY)
	local filas: { any } = {}
	for _, item in ipairs(datos.rows or {}) do
		local nombre = tostring(item.name or "")
		if nombre ~= "" then
			local hijos: { any } = {
				ui.column({ gap = 1, flexGrow = 1, align = "stretch" }, {
					ui.label(layout.text(nombre, { fontSize = 13, fontWeight = "semibold" })),
					ui.label(layout.text(tostring(item.description or ""), { fontSize = 11, color = theme.muted() })),
				}),
			}
			if item.official == true then
				table.insert(hijos, chip("official", theme.ok()))
			end
			table.insert(hijos, ui.label({ text = "★ " .. tostring(item.stars or 0), fontSize = 11, color = theme.warn() }))
			table.insert(hijos, iconButton("download", T("desktop.action.pull"), true, function()
				send({ action = "registry", verb = "pull", image = nombre })
			end))
			table.insert(filas, ui.row({
				key = "hub-" .. nombre,
				height = 48,
				gap = 10,
				padding = 8,
				align = "stretch",
				radius = 10,
				fill = theme.raised(),
			}, hijos))
		end
	end
	return filas
end

local function hubView(): any
	local datos = state.table(HUB_KEY)
	local todos = hubRows()
	local perPage = pageSizeFor(50)
	local pages = math.max(1, math.ceil(#todos / perPage))
	local page = math.max(1, math.min(S.page, pages))
	local first = (page - 1) * perPage + 1
	local last = math.min(#todos, first + perPage - 1)
	local filas: { any } = {}
	for indice = first, last do
		table.insert(filas, todos[indice])
	end
	if #filas == 0 then
		table.insert(filas, emptyState(T("desktop.hub_empty")))
	end
	local altoScroll = CONTENT_H - CONTENT_PAD * 2 - TOOLBAR_H - FOOTER_H - 24
	return ui.column({ height = CONTENT_H, gap = 8, padding = CONTENT_PAD, align = "stretch" }, {
		ui.row({ height = TOOLBAR_H, gap = 8, align = "center" }, {
			ui.button({
				glyph = "arrow-left",
				controlSize = "sm",
				variant = "ghost",
				onClick = function()
					S.section = "images"
					render()
				end,
			}),
			ui.label({ text = T("desktop.hub_title"), fontSize = 15, fontWeight = "semibold" }),
			ui.input({
				key = "form-hubQuery",
				value = tostring(S.form.hubQuery or ""),
				placeholder = T("desktop.hub_placeholder"),
				controlSize = "sm",
				width = 300,
				onChange = function(texto: any)
					S.form.hubQuery = tostring(texto or "")
				end,
			}),
			ui.button({
				text = T("desktop.hub_search"),
				controlSize = "sm",
				variant = "primary",
				enabled = tostring(S.form.hubQuery or "") ~= "",
				onClick = function()
					local termino = tostring(S.form.hubQuery or "")
					if termino == "" then
						return
					end
					send({ action = "hub_search", query = termino })
				end,
			}),
			ui.spacer({ flexGrow = 1 }),
			ui.label({
				text = if datos.query ~= nil then T("desktop.hub_for") .. " " .. tostring(datos.query) else "",
				fontSize = 11,
				color = theme.dim(),
			}),
			ui.button({
				glyph = "arrow-left",
				controlSize = "sm",
				variant = "ghost",
				tooltip = T("desktop.page_prev"),
				enabled = page > 1,
				onClick = function()
					S.page = math.max(1, page - 1)
					render()
				end,
			}),
			ui.button({
				glyph = "arrow-right",
				controlSize = "sm",
				variant = "ghost",
				tooltip = T("desktop.page_next"),
				enabled = page < pages,
				onClick = function()
					S.page = math.min(pages, page + 1)
					render()
				end,
			}),
		}),
		ui.column({ height = altoScroll, align = "stretch" }, {
			ui.scroll(layout.merge({ key = "hub-scroll", align = "stretch", gap = 6 }, layout.scrollExtra(altoScroll, false)), filas),
		}),
		pageFooter(#todos, pages),
	})
end

-- Detalle de un volumen o una red: las líneas que devuelve docker. El JSON
-- crudo es ilegible en un panel, así que el service publica líneas.
local function inspectView(): any
	local esVolumen = S.inspectKind == "volumes"
	local datos = state.table(if esVolumen then VOLINFO_KEY else NETINFO_KEY)
	local filas: { any } = {}
	-- El service aplana el JSON en pares clave/valor: una línea por dato, con
	-- el valor truncado a una línea. Así entra todo y nada se sale del ancho.
	for _, item in ipairs(datos.rows or {}) do
		local clave = tostring(item.key or "")
		local valor = tostring(item.value or "")
		table.insert(filas, ui.row({ gap = 8, align = "stretch", height = 18 }, {
			celda(clave, 260, { fontSize = 11, color = theme.muted() }),
			ui.label({
				text = layout.ellipsis(valor, 90),
				fontSize = 11,
				color = theme.text(),
				maxLines = 1,
				flexGrow = 1,
				tooltip = valor,
			}),
		}))
	end
	if #filas == 0 then
		table.insert(filas, emptyState(T("desktop.inspect_empty")))
	end
	return ui.column({ height = CONTENT_H, gap = 8, padding = 12, align = "stretch" }, {
		ui.row({ gap = 10, align = "stretch" }, {
			ui.button({
				glyph = "arrow-left",
				controlSize = "sm",
				variant = "ghost",
				onClick = function()
					S.section = if esVolumen then "volumes" else "networks"
					render()
				end,
			}),
			ui.label({
				text = T("desktop.inspect_title") .. " · " .. tostring(S.inspectName or ""),
				fontSize = 16,
				fontWeight = "semibold",
			}),
			ui.spacer({ flexGrow = 1 }),
			ui.label({
				text = tostring(#filas) .. " " .. T("desktop.inspect_fields"),
				fontSize = 11,
				color = theme.dim(),
			}),
		}),
		ui.scroll(layout.merge({ key = "inspect-scroll", align = "stretch", gap = 1 }, layout.scrollExtra(viewport(36), false)), filas),
	})
end

local function contentView(): any
	if S.section == "containers" then
		return containersView()
	elseif S.section == "images" then
		return imagesView()
	elseif S.section == "volumes" then
		return resourcesView("volumes")
	elseif S.section == "networks" then
		return resourcesView("networks")
	elseif S.section == "compose" then
		return composeView()
	elseif S.section == "terminal" then
		return terminalView()
	elseif S.section == "build" then
		return buildView()
	elseif S.section == "composefile" then
		return composefileView()
	elseif S.section == "disk" then
		return diskView()
	elseif S.section == "events" then
		return eventsView()
	elseif S.section == "rename" then
		return renameView()
	elseif S.section == "commit" then
		return commitView()
	elseif S.section == "copy" then
		return copyView()
	elseif S.section == "tag" then
		return tagView()
	elseif S.section == "run" then
		return runView()
	elseif S.section == "create" then
		return createView()
	elseif S.section == "volbackup" then
		return volBackupView()
	elseif S.section == "inspect" then
		return inspectView()
	elseif S.section == "hub" then
		return hubView()
	elseif S.section == "detail" then
		-- `detailView` existía pero NADIE la llamaba: los botones del
		-- contenedor seteaban S.target y S.detailTab, pero no cambiaban de
		-- sección, así que el detalle no se abría nunca.
		return detailView()
	end
	return dashboardView()
end

render = function(): ()
	if S.open ~= true then
		return
	end
	-- El monitor real manda: alto/ancho salen de `noctalia.outputs()` en
	-- cada render (puede cambiar de pantalla o de resolución en runtime).
	medir()
	local st = status()
	local cuerpo: any
	if st.error ~= nil and st.error ~= "" then
		cuerpo = ui.column({ height = CONTENT_H, gap = 10, padding = CONTENT_PAD, align = "stretch" }, {
			kit.errorState(tostring(st.error), function()
				send({ action = "refresh" })
			end),
			contentView(),
		})
	elseif type(snap().containers) ~= "table" then
		-- El service todavía no publicó el snapshot: sin esto el panel
		-- mostraba ceros como si no hubiera contenedores.
		cuerpo = ui.column({ height = CONTENT_H, padding = CONTENT_PAD, align = "stretch" }, {
			kit.loadingState(T("panel.loading")),
		})
	else
		cuerpo = contentView()
	end
	-- El alto lo pone el host (`height = "fill"` en el manifest) y los scrolls
	-- de adentro crecen con `flexGrow`. El ANCHO no se declara: `width = "fill"`
	-- toma el ancho de la SUPERFICIE (que incluye el bleed de la sombra del
	-- panel flotante, ~27 px), así que el topbar y las cards se salían del
	-- fondo. Heredando el ancho del panel quedan adentro.
	-- El fondo lo pone la config del usuario: acá NO se pinta uno propio.
	panel.render(ui.column({
		height = PANEL_H,
		gap = 0,
		align = "stretch",
	}, {
		topbar(),
		-- El alto va explícito: con `flexGrow` la fila se quedaba en su
		-- contenido y el panel dejaba media pantalla muerta abajo.
		ui.row({ height = CONTENT_H + BODY_PAD * 2, align = "stretch", gap = 8, padding = BODY_PAD }, {
			sidebar(),
			-- La columna de contenido también lleva alto: el root de cada
			-- vista lo declara y el scroll recibe su viewport numérico.
			ui.column({ height = CONTENT_H, flexGrow = 1, align = "stretch" }, { cuerpo }),
		}),
	}))
end

-- ── hooks ──────────────────────────────────────────────────────────────

function D.open(_context: any): ()
	S.open = true
	state.store(SNAP_KEY, noctalia.state.get(SNAP_KEY))
	state.store(STATUS_KEY, noctalia.state.get(STATUS_KEY))
	state.store(LOGS_KEY, noctalia.state.get(LOGS_KEY))
	state.store(DETAIL_KEY, noctalia.state.get(DETAIL_KEY))
	state.store(DISK_KEY, noctalia.state.get(DISK_KEY))
	state.store(INFO_KEY, noctalia.state.get(INFO_KEY))
	state.store(STATS_KEY, noctalia.state.get(STATS_KEY))
	state.store(EVENTS_KEY, noctalia.state.get(EVENTS_KEY))
	state.store(EXEC_KEY, noctalia.state.get(EXEC_KEY))
	S.anim.t = if prefs.animations() then 0 else 1
	panel.setNeedsFrameTick(true)
	panel.setWantsSecondTicks(true)
	send({ action = "stats" })
	send({ action = "events" })
	send({ action = "disk" })
	-- La info del daemon (bloque Engine): se pide al abrir porque la caché
	-- de state puede arrancar vacía y el service no la carga solo.
	send({ action = "info" })
	render()
end

function D.close(): ()
	S.open = false
	S.target = nil
	S.confirm = nil
end

function D.frameTick(delta: any): ()
	if S.anim.t >= 1 or not prefs.animations() then
		return
	end
	S.anim.t = math.min(1, S.anim.t + (tonumber(delta) or 16) / 220)
	render()
end

-- El service refresca el snapshot solo; las métricas y los eventos los pide
-- este panel (tardan: stats ~1 s, events ~2 s).
function D.update(): ()
	local ahora = noctalia.nowMs()
	if ahora - S.lastStats > 8000 then
		S.lastStats = ahora
		send({ action = "stats" })
	end
	if ahora - S.lastEvents > 60000 then
		S.lastEvents = ahora
		send({ action = "events" })
	end
end

-- El panel se puede abrir en una sección concreta: el IPC permite mandar
-- `{"section":"containers","id":"<id>"}` (lo usa el panel compacto).
function D.ipc(event: string, payload: any): ()
	if event ~= "section" then
		return
	end
	-- El payload llega como texto (así lo manda el host): se decodifica.
	local data: any = payload
	if type(payload) == "string" and payload ~= "" then
		data = noctalia.json.decode(payload)
	end
	if type(data) ~= "table" then
		return
	end
	local seccion = tostring(data.section or "")
	for _, item in ipairs(SECTIONS) do
		if item.value == seccion then
			S.section = seccion
		end
	end
	-- "detail" no está en la barra lateral, pero el compacto lo abre por IPC.
	if seccion == "detail" then
		S.section = seccion
	end
	if type(data.id) == "string" and data.id ~= "" then
		S.target = data.id
		send({ action = "detail", id = data.id })
	end
	S.page = 1
	render()
end

function D.key(chord: string, pressed: boolean): ()
	if not pressed then
		return
	end
	local indice = 1
	for i, seccion in ipairs(SECTIONS) do
		if seccion.value == S.section then
			indice = i
		end
	end
	if chord == "Right" then
		S.section = SECTIONS[(indice % #SECTIONS) + 1].value
		S.page = 1
		S.anim.t = if prefs.animations() then 0 else 1
		render()
	elseif chord == "Left" then
		S.section = SECTIONS[((indice - 2) % #SECTIONS) + 1].value
		S.page = 1
		S.anim.t = if prefs.animations() then 0 else 1
		render()
	elseif chord == "Prior" or chord == "Next" then
		local total = #filtered(S.section)
		-- Cada vista tiene su alto de fila: Events mide 24 px y Build 50.
		-- Paginar con el alto de contenedor salteaba páginas enteras.
		local altoFila = if S.section == "events" then 24 elseif S.section == "build" then 50 else ROW_H
		local pages = math.max(1, math.ceil(total / pageSizeFor(altoFila)))
		if chord == "Next" then
			S.page = math.min(pages, S.page + 1)
		else
			S.page = math.max(1, S.page - 1)
		end
		render()
	end
end

state.watch(SNAP_KEY, function(_value: any)
	render()
end)

state.watch(STATUS_KEY, function(_value: any)
	render()
end)

state.watch(DETAIL_KEY, function(_value: any)
	render()
end)

state.watch(LOGS_KEY, function(_value: any)
	render()
end)

state.watch(DISK_KEY, function(_value: any)
	render()
end)

state.watch(INFO_KEY, function(_value: any)
	render()
end)

state.watch(STATS_KEY, function(_value: any)
	render()
end)

state.watch(EVENTS_KEY, function(_value: any)
	render()
end)

state.watch(EXEC_KEY, function(_value: any)
	render()
end)

state.watch(PORTS_KEY, function(_value: any)
	render()
end)

state.watch(HUB_KEY, function(_value: any)
	render()
end)

state.watch(VOLINFO_KEY, function(_value: any)
	render()
end)

state.watch(NETINFO_KEY, function(_value: any)
	render()
end)

-- Navegación desde el servicio: `{"action":"view","tab":"volumes"}` abre el
-- desktop en esa sección. Sin esto el panel sólo se movía con clics.
state.watch(SCREEN_KEY, function(value: any)
	if type(value) ~= "table" or value.tab == nil then
		return
	end
	local tab = tostring(value.tab)
	S.section = tab
	if value.id ~= nil then
		S.target = tostring(value.id)
	end
	if value.detTab ~= nil then
		S.detailTab = tostring(value.detTab)
	end
	-- Vistas que necesitan contexto: el detalle de un volumen/red y el
	-- formulario de respaldo. Así el service (o el panel compacto) puede
	-- abrirlas ya cargadas en vez de obligar a un clic.
	if tab == "inspect" and value.name ~= nil then
		S.inspectKind = if value.kind ~= nil then tostring(value.kind) else "volumes"
		S.inspectName = tostring(value.name)
	end
	if tab == "volbackup" and value.name ~= nil then
		S.form.volBackupName = tostring(value.name)
		S.form.volBackupPath = "~/Documents/backups/" .. tostring(value.name) .. ".tar.gz"
	end
	render()
end)

return D
