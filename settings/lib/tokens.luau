--!strict
-- Escala unica de la UI. Si un numero no esta aca, no va en un panel.

local M = {}

-- `hairline`/`xxs` existen para los stacks ajustados (titulo + subtitulo, filas
-- de un scroll de lista): sin ellos la pagina escribe `gap = 2` a mano y el
-- espaciado deja de ser un sistema (check_spacing.py lo marca como FAIL).
M.space = { none = 0, hairline = 1, xxs = 2, xs = 4, sm = 6, md = 8, lg = 12, xl = 16, xxl = 24 }
M.radius = { sm = 6, md = 8, lg = 12, xl = 16, pill = 999 }
M.font = { micro = 10, small = 11, body = 12, label = 13, title = 16, hero = 20 }

-- Atajos semanticos: una pagina usa `tokens.gap.row`, nunca un numero. Los
-- consume `lib/ui.luau` (toolbar/actions/field/section/listRow/card); una vista
-- que necesita un gap suelto usa `tokens.gap.*` o `tokens.space.*`.
M.gap = {
	inline = M.space.xs,    -- botones hermanos en una fila de acciones
	field = M.space.xs,     -- label + control
	row = M.space.sm,       -- hijos de una fila de lista / toolbar
	section = M.space.md,   -- bloques de una columna
	page = M.space.lg,      -- separacion entre secciones de pagina
}

-- El manifest declara 1100x700; `pad` es el inset que el host ya aplica a la
-- superficie (Style::panelPadding). La raiz declara el area interna y no
-- vuelve a sumar padding (ui-and-layout.md regla 8).
M.layout = {
	panelW = 1100,
	panelH = 700,
	pad = 12,
	gap = 12,
	headerH = 44,
	footerH = 18,
	-- Banner global del trial (B6): lo dibuja el shell entre la cabecera y el
	-- cuerpo. Su alto lo descuenta `layout.bodyH()`.
	bannerH = 32,
	columns = 2,
	-- 13 tarjetas (B1 + tienda 016 + Red P2 + Audio P3): la grilla pasa a 7
	-- filas de 2 para que la tarjeta de Audio entre sin achicar el resto.
	rows = 7,
	-- 7 filas (13 tarjetas): la tarjeta achica y el padding baja para que el
	-- icono de 44 px entre sin recortarse.
	cardPad = 12,
	cardGap = 12,
	iconBox = 44,
	iconSize = 22,
	chevron = 16,
	chipH = 24,
	chipPadH = 8,
}

-- Pagina de Umbriel (B2): barra lateral, fila de un escalar y columna del
-- control. La vista no repite ninguna de estas medidas.
M.umbriel = {
	sidebarW = 200,
	sidebarRowH = 24,
	sidebarHeadH = 20,
	filterH = 30,
	rowH = 40,
	controlW = 200,
	valueW = 44,
	badgeW = 96,
	resetW = 28,
	colGap = 10,
	rowPadH = 10,
	searchW = 220,
	errorH = 26,
	pagerH = 28,
	-- P8b: encabezado de subgrupo dentro de la lista y picker de acciones.
	groupH = 22,
	-- P11: caption de categoria en la barra lateral, descripcion del dominio
	-- bajo el crumb y bajada de la categoria de plantillas.
	sidebarCatH = 14,
	domainDescH = 18,
	categoryHintH = 18,
	pickRowH = 26,
	pickSearchH = 30,
	pickHeadH = 28,
	pickHintH = 20,
	-- P12a: fila compacta de color (muestra + hex) y overlay con UN solo
	-- `ui.colorPicker` grande. El picker inline (P8b) medía ~170 px dentro de
	-- una fila de 40 y tapaba las filas siguientes.
	colorRowH = 30,
	colorSwatch = 18,
	colorPickerW = 420,
}

-- Editor de estructuras (B3a): tres columnas (raices, items, formulario). El
-- formulario pagina por scroll con alto fijo; las filas de campo llevan ancho
-- explicito para que el host no reparta nada.
M.structure = {
	rootsW = 168,
	itemW = 208,
	itemRowH = 28,
	addH = 26,
	deleteH = 28,
	nameH = 30,
	groupH = 22,
	fieldH = 28,
	-- P12d-1: la fila de campo lleva el nombre (11 px) y abajo la descripcion
	-- (10 px): con 28 px la descripcion se solapaba con el nombre del campo
	-- siguiente (medido en `wayland-1`). 17 + 15 + 4 de aire = 36.
	fieldRowH = 36,
	controlW = 200,
	valueW = 40,
	padH = 10,
	gap = 8,
	listPad = 4,
	-- Picker de `match` (B3d): boton "Elegir..." al lado del input del campo,
	-- buscador, fila de coincidencia y alto del encabezado con las acciones.
	-- Las mismas medidas que el picker de acciones (B4c): es el mismo patron,
	-- pero el token es propio para que las dos paginas no se aten entre si.
	pickW = 96,
	pickRowH = 26,
	pickSearchH = 30,
	pickHeadH = 28,
	pickGroupH = 22,
}

-- Editor de keybinds y global shortcuts (B4): dos pestañas, lista agrupada,
-- formulario de texto y banner de conflicto. Mismas medidas explicitas que el
-- editor de estructuras: el host no reparte anchos entre hijos de un scroll.
M.keybinds = {
	listW = 340,
	tabsH = 28,
	rowH = 26,
	groupH = 22,
	headH = 20,
	-- P8c: la fila del formulario tiene el alto real del control (el input del
	-- host mide ~44); con 30 las cajas se solapaban entre filas.
	formRowH = 44,
	labelW = 190,
	controlW = 300,
	padH = 10,
	gap = 10,
	bannerH = 28,
	buttonH = 28,
	-- Chips de submapa: alto y ancho maximo de la fila que los contiene.
	chipH = 24,
	-- P12d-2: el campo del formulario lleva el nombre y abajo la descripcion
	-- (micro). La columna de texto es mas ancha que `labelW` (que sigue
	-- siendo el ancho de las pestañas y de los chips).
	descW = 340,
	-- Boton Capturar del chord (B4b): ancho fijo al lado del input; entra
	-- "Capturar" y "Cancelar" en el mismo boton sin recortar el texto.
	captureW = 96,
	-- Picker de acciones (B4c): boton "Elegir..." al lado del input de accion,
	-- buscador y alto de la fila de accion dentro de la lista.
	pickW = 96,
	pickRowH = 26,
	pickSearchH = 30,
	-- Paginador de la lista de atajos (P8c): reemplaza el scroll que el host
	-- no recorta/dibuja barra; la pagina muestra filas que caben en el alto.
	pagerH = 22,
	-- P12d: la ayuda inferior del formulario va en 2 lineas con alto propio.
	hintH = 30,
}

-- Pagina de presets (B5): lista a la izquierda, detalle y diff a la derecha.
-- Mismas medidas explicitas que los otros editores: el host no reparte anchos
-- entre los hijos de un scroll.
M.backups = {
	listW = 300,
	rowH = 44,
	headH = 20,
	padH = 10,
	gap = 10,
	buttonH = 28,
	rowGap = 4,
	metaH = 22,
	confirmH = 32,
	resultH = 64,
	fileRowH = 22,
	chipH = 24,
	dateW = 120,
	pathW = 300,
}

-- Tienda b3l0w (016): lista a la izquierda (pestanas + buscador + catalogo) y
-- detalle a la derecha. Medidas explicitas como las otras paginas: el host no
-- reparte anchos entre los hijos de un scroll.
M.store = {
	listW = 340,
	tabsH = 32,
	searchH = 30,
	searchW = 280,
	rowH = 36,
	headH = 22,
	padH = 10,
	gap = 10,
	rowGap = 4,
	chipH = 24,
	buttonH = 28,
	confirmH = 32,
	metaH = 24,
	descH = 96,
	pathW = 300,
}

-- Ventana de actualizaciones (016): tarjeta centrada con las cuatro vistas
-- (check/status/doctor/channel) y sus acciones.
M.updates = {
	cardW = 640,
	rowH = 30,
	headH = 24,
	padH = 12,
	gap = 10,
	rowGap = 4,
	chipH = 24,
	buttonH = 28,
	confirmH = 32,
	labelW = 180,
	valueW = 300,
}

-- Paginas de los huecos de Noctalia (P1): una columna con scroll, filas de
-- clave + control y tarjetas por plantilla de usuario.
M.noctalia = {
	rowH = 34,
	headH = 24,
	padH = 10,
	gap = 10,
	chipH = 24,
	buttonH = 28,
	confirmH = 34,
	labelW = 260,
	controlW = 320,
	-- P12d: altura de la descripcion de pestana (2 lineas de micro).
	descH = 30,
}

-- Pagina de Red (P2): una columna con scroll; la lista de redes o de
-- dispositivos con su fila y el bloque de la contrasena. Medidas explicitas
-- como las otras paginas: el host no reparte anchos entre los hijos de un
-- `ui.scroll`.
M.network = {
	rowH = 40,
	headH = 22,
	actionH = 30,
	padH = 10,
	gap = 10,
	chipH = 24,
	chipW = 120,
	buttonH = 28,
	ssidW = 200,
	signalW = 34,
	securityW = 110,
	nameW = 220,
	labelW = 240,
	passwordW = 260,
	-- Alto del bloque de la contrasena (label + hint + fila de control).
	passwordCardH = 104,
}

-- Pagina de Audio (P3): una columna con scroll; filas de dispositivo, de
-- codec y de preset de EasyEffects. Medidas explicitas como las otras
-- paginas: el host no reparte anchos entre los hijos de un `ui.scroll`.
M.audio = {
	rowH = 40,
	headH = 22,
	actionH = 30,
	padH = 10,
	gap = 10,
	chipH = 24,
	chipW = 120,
	buttonH = 28,
	nameW = 220,
	volW = 80,
	labelW = 200,
}

-- Pagina de Tailscale (P7): una columna con scroll; estado propio (filas
-- etiqueta/valor) y nodos (nombre, IP, SO, online, ultima vez).
M.tailscale = {
	rowH = 34,
	headH = 22,
	actionH = 30,
	padH = 10,
	gap = 10,
	chipH = 24,
	chipW = 110,
	buttonH = 28,
	labelW = 200,
	valueW = 420,
	nameW = 220,
	ipW = 150,
	osW = 90,
	seenW = 150,
	countW = 110,
}

-- Pagina de Sunshine (P7): servicio (estado, version, acciones), config en
-- solo lectura y apps (nombre + comando).
M.sunshine = {
	rowH = 34,
	headH = 22,
	actionH = 30,
	padH = 10,
	gap = 10,
	chipH = 24,
	chipW = 120,
	buttonH = 28,
	labelW = 220,
	valueW = 420,
	keyW = 200,
	nameW = 220,
	cmdW = 460,
	-- P8d-2: formulario de apps y filas de log.
	formRowH = 44,
	logRowH = 16,
}

-- Pagina de Teclado (P9a): una columna con filas de clave + control, y el
-- picker de listas largas (99 layouts, 247 opciones) con buscador.
M.keyboard = {
	rowH = 34,
	headH = 22,
	actionH = 30,
	padH = 10,
	gap = 10,
	chipH = 24,
	chipW = 140,
	activeChipW = 200,
	savedChipW = 90,
	errorChipW = 320,
	optionsChipW = 160,
	buttonH = 28,
	labelW = 190,
	controlW = 220,
	valueW = 44,
	noteH = 20,
	trackHintW = 220,
	-- P12d: la ayuda de Track layout va en 2 lineas con alto propio.
	trackRowH = 44,
	-- Picker de layouts y de opciones: buscador, fila de entrada y paginador.
	pickIdW = 140,
	pickDescW = 420,
	pickRowH = 26,
	pickSearchH = 30,
	pickHeadH = 28,
	pickHintH = 20,
}

-- Pagina de Terminal (P9b): las dieciocho claves de `kitty.conf` con filas
-- de clave + control y el picker de fuentes (las familias instaladas de
-- `fc-list`, que son cientos: van paginadas).
M.kitty = {
	rowH = 34,
	headH = 22,
	actionH = 30,
	padH = 10,
	gap = 10,
	chipH = 24,
	chipW = 140,
	savedChipW = 90,
	occChipW = 130,
	errorChipW = 320,
	buttonH = 28,
	labelW = 190,
	controlW = 220,
	valueW = 44,
	noteH = 20,
	monoLabelW = 140,
	undoW = 180,
	-- P12d-2: fila con nombre + descripcion (micro) a la izquierda y control
	-- a la derecha. 17 (nombre) + 1 (gap) + 15 (descripcion) + 3 de aire = 36.
	fieldRowH = 36,
	-- Ancho de la columna de texto (nombre y descripcion) de la fila.
	descW = 520,
	-- Picker de fuentes: buscador, fila de familia y paginador.
	pickRowH = 26,
	pickSearchH = 30,
	pickHeadH = 28,
	pickHintH = 20,
	pickButtonW = 90,
}

-- Pagina de Editor (P9d): las doce opciones de `options.lua` y la lista
-- paginada de los extras de LazyVim.
M.nvim = {
	rowH = 34,
	noteH = 20,
	chipH = 24,
	chipW = 140,
	savedChipW = 90,
	errorChipW = 320,
	labelW = 190,
	controlW = 220,
	valueW = 44,
	-- P12d-2: notas de la pagina en 2 lineas con alto propio.
	note2H = 34,
	-- P12d-2: fila con nombre + descripcion (micro) a la izquierda y control
	-- a la derecha. 17 (nombre) + 1 (gap) + 15 (descripcion) + 3 de aire = 36.
	fieldRowH = 36,
	-- Ancho de la columna de texto (nombre y descripcion) de la fila.
	descW = 520,
	-- Estado: version de nvim, commit de LazyVim, plugins y extras.
	statusH = 26,
	statusChipW = 230,
	searchH = 30,
	-- Extras: una fila por extra (toggle + id + grupo) y el paginador.
	extraRowH = 26,
	extraIdW = 320,
	groupChipW = 90,
}

M.presets = {
	listW = 300,
	rowH = 34,
	headH = 20,
	padH = 10,
	gap = 10,
	buttonH = 28,
	rowGap = 4,
	-- Fila del diff: path a la izquierda, valor nuevo a la derecha.
	diffRowH = 24,
	pathW = 300,
	valueW = 300,
	-- Caja de nombre para "guardar actual".
	fieldH = 30,
	-- P12d: etiqueta del input de nombre (Nombre / Name).
	nameLabelW = 54,
	-- Fila de confirmacion (aplicar/borrar): dos botones y el aviso.
	confirmH = 32,
	chipH = 24,
	metaH = 22,
}

return M
