--!strict
-- Pagina de Terminal (P9b): las dieciocho claves de `kitty.conf`.
--
-- Modulo sin host: `ui`, `theme`, `tokens`, `layout`, el traductor y el modelo
-- puro llegan en `C`. NO habla con el host ni lanza procesos: cada control
-- publica un pedido (`kitty-set`, `kitty-undo`, `kitty-open`) y el service
-- es el unico que lee y escribe `kitty.conf` y llama a `fc-list`.
--
-- Reglas de la pagina:
--   * las FUENTES son las que estan instaladas (`fc-list`), no lo que dice
--     el archivo: el service manda la lista y esta pagina filtra;
--   * si la `font_family` del archivo no esta instalada, se avisa con la
--     resolucion de `fc-match` (kitty dibuja con otra y el usuario no lo
--     sabe);
--   * una clave duplicada en el archivo se marca con su conteo ("2
--     ocurrencias"): la pagina escribe en todas sus apariciones;
--   * las listas largas (las familias instaladas) se paginan con el pager
--     de P8f: el host no recorta `ui.scroll`;
--   * el boton "Abrir Kitty" es el unico que lanza el proceso.

local pager = require("./umbriel/pager.luau")
local kittyHelp = require("./kitty_help.luau")

local M = {}

-- ── helpers ─────────────────────────────────────────────────────────────────

-- El idioma sale del servicio de traduccion del host: `umbriel.lang` vale
-- "es" o "en" segun el archivo de traduccion que esta cargado.
local function langOf(C: any): string
	if C.lang == "es" then return "es" end
	if type(C.tr) == "function" and C.tr("umbriel.lang") == "es" then return "es" end
	return "en"
end

local function chip(C: any, text: string, tone: string?, width: number?): any
	local tokens = C.tokens
	local theme = C.theme
	local color = theme.muted()
	if tone == "ok" then color = theme.ok()
	elseif tone == "warn" then color = theme.warn()
	elseif tone == "danger" then color = theme.danger()
	elseif tone == "accent" then color = theme.accent() end
	local maxWidth = width or tokens.kitty.chipW
	return ui.row({
		height = tokens.kitty.chipH,
		paddingH = tokens.space.sm,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.6),
		radius = tokens.radius.pill,
		tooltip = text,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = color, maxWidth = maxWidth, maxLines = 1 }),
	})
end

-- Una fila de la pagina: nombre + descripcion (micro) a la izquierda, control
-- a la derecha. La descripcion sale de `kitty_help` (fuente oficial) y el
-- tooltip lleva la clave cruda con el default, el rango y las opciones.
local function fieldRow(C: any, key: string, label: string, control: any, saved: boolean?, occurrences: number?): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.kitty
	local lang = langOf(C)
	local desc = kittyHelp.description(key, lang) or ""
	local tooltip = kittyHelp.tooltip(key, lang, C.model.SCHEMA[key])
	local children: { any } = {
		ui.column({ width = T.descW, gap = tokens.space.hairline, align = "start" }, {
			ui.label({
				text = label,
				fontSize = tokens.font.small,
				color = theme.text(),
				maxWidth = T.descW,
				maxLines = 1,
			}),
			ui.label({
				key = "kt:field-desc:" .. key,
				text = desc,
				fontSize = tokens.font.micro,
				color = theme.dim(),
				maxWidth = T.descW,
				maxLines = 1,
			}),
		}),
	}
	if occurrences ~= nil and occurrences > 1 then
		table.insert(children, chip(C, C.tr("kitty.occurrences", { count = tostring(occurrences) }), "warn", T.occChipW))
	end
	if saved then
		table.insert(children, chip(C, C.tr("kitty.saved"), "ok", T.savedChipW))
	end
	table.insert(children, ui.spacer({ flexGrow = 1 }))
	table.insert(children, control)
	return ui.row({
		width = C.layout.innerW(),
		height = T.fieldRowH,
		gap = tokens.gap.row,
		align = "center",
		tooltip = tooltip,
	}, children)
end

-- El valor de una clave como texto corto: el numero, el booleano o el enum.
local function valueText(C: any, key: string): string
	local model = C.model
	local value = model.valueOf(C.values, key)
	if value == "" then return C.tr("kitty.value.none") end
	if key == "dynamic_background_opacity" then
		if value == "yes" then return C.tr("kitty.value.on") end
		return C.tr("kitty.value.off")
	end
	return value
end

-- ── cabecera ────────────────────────────────────────────────────────────────

function M.header(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local children: { any } = {
		ui.button({
			key = "kt:back",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("kitty.back"),
			onClick = function() C.onBack() end,
		}),
		ui.label({ text = C.tr("kitty.title"), fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	table.insert(children, ui.spacer({ flexGrow = 1 }))
	if type(C.state.error) == "string" and C.state.error ~= "" then
		table.insert(children, chip(C, C.state.error, "danger", tokens.kitty.errorChipW))
	end
	if type(C.state.result) == "string" and C.state.result ~= "" then
		table.insert(children, chip(C, C.state.result, "ok"))
	end
	table.insert(children, ui.button({
		key = "kt:open",
		text = C.tr("kitty.open"),
		controlSize = "sm",
		variant = "secondary",
		tooltip = C.tr("kitty.openHint"),
		onClick = function() C.onOpen() end,
	}))
	table.insert(children, ui.button({
		key = "kt:refresh",
		glyph = "refresh",
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("kitty.refresh"),
		onClick = function() C.onRefresh() end,
	}))
	table.insert(children, ui.button({
		key = "kt:close",
		glyph = "x",
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("panel.close"),
		onClick = function() C.onClose() end,
	}))
	return ui.row({ height = C.layout.headerH, gap = tokens.space.sm, align = "center" }, children)
end

-- ── controles ───────────────────────────────────────────────────────────────

-- Un control de seleccion con un valor concreto.
--
-- `options` son los valores CRUDOS del schema. Si `enumKey` viene, el control
-- MUESTRA la etiqueta legible (`kitty_help.label`) y sigue ESCRIBIENDO el
-- valor crudo: el host manda el indice 0-based, asi que se resuelve por la
-- posicion y, si no viene, por la etiqueta visible.
local function selectControl(
	C: any,
	key: string,
	options: { string },
	selected: string,
	onPick: (string) -> (),
	enumKey: string?
): any
	local tokens = C.tokens
	local T = tokens.kitty
	local lang = langOf(C)
	local values: { string } = {}
	local labels: { string } = {}
	for _, option in ipairs(options) do
		table.insert(values, option)
		if enumKey ~= nil then
			table.insert(labels, kittyHelp.label(enumKey, option, lang))
		else
			table.insert(labels, option)
		end
	end
	local selectedIndex = 1
	for index, value in ipairs(values) do
		if value == selected then selectedIndex = index end
	end
	-- `selectedIndex` del host es 0-based (indice Lua - 1) y `onChange`
	-- entrega ese mismo indice: se resuelve por la posicion + 1.
	return ui.select({
		key = "kt:select:" .. key,
		width = T.controlW,
		controlSize = "sm",
		options = labels,
		selectedIndex = selectedIndex - 1,
		onChange = function(index: any, text: any)
			local position = tonumber(index)
			local value: string? = nil
			if position ~= nil then value = values[position + 1] end
			if value == nil then
				-- El host puede no mandar indice: se busca por la etiqueta
				-- visible para no escribir jamas la etiqueta legible.
				local shown = tostring(text or "")
				for at, label in ipairs(labels) do
					if label == shown then value = values[at] break end
				end
				-- Si el host manda el valor crudo, se escribe tal cual.
				if value == nil then
					for _, raw in ipairs(values) do
						if raw == shown then value = raw break end
					end
				end
			end
			if value ~= nil and value ~= "" then onPick(value) end
		end,
	})
end

-- El slider de un numero: el valor se captura mientras se arrastra y se
-- escribe al soltar (mismo patron que los controles de Umbriel).
local function sliderControl(C: any, key: string, min: number, max: number, step: number, current: number): any
	local tokens = C.tokens
	local T = tokens.kitty
	local draft: number? = nil
	local value = tonumber(current) or min
	return ui.row({ width = T.controlW, gap = tokens.space.sm, align = "center" }, {
		ui.slider({
			key = "kt:slider:" .. key,
			width = T.controlW - T.valueW,
			min = min,
			max = max,
			step = step,
			value = value,
			onChange = function(raw: any)
				draft = tonumber(raw)
			end,
			onDragEnd = function()
				if draft ~= nil then C.onSet(key, draft) end
			end,
		}),
		ui.label({
			text = tostring(value),
			fontSize = tokens.font.small,
			color = C.theme.muted(),
			width = T.valueW,
			maxLines = 1,
			textAlign = "end",
		}),
	})
end

-- Un boton que abre el picker de fuentes.
local function pickButton(C: any, key: string, text: string): any
	local tokens = C.tokens
	local T = tokens.kitty
	return ui.button({
		key = "kt:pick-open:" .. key,
		text = text,
		width = T.controlW,
		controlSize = "sm",
		variant = "secondary",
		onClick = function() C.onPickOpen(key) end,
	})
end

-- ── picker de fuentes ───────────────────────────────────────────────────────

-- El picker de una lista larga: buscador, filas paginadas y paginador.
function M.picker(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.kitty
	local picker = C.state.picker
	local width = C.layout.innerW()
	local listH = C.layout.bodyH()
	local searchH = T.pickSearchH
	local headH = T.pickHeadH
	local pagerH = tokens.umbriel.pagerH
	local hintH = T.pickHintH
	local contentH = listH - headH - searchH - hintH - pagerH - tokens.space.sm * 4
	if contentH < T.pickRowH then contentH = T.pickRowH end
	local head: { any } = {
		ui.button({
			key = "kt:pick:close",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("kitty.picker.back"),
			onClick = function() C.onPickClose() end,
		}),
		ui.label({
			text = C.tr("kitty.picker.title"),
			fontSize = tokens.font.label,
			fontWeight = "bold",
			color = theme.text(),
			maxWidth = width * 0.4,
			maxLines = 1,
		}),
		ui.label({
			text = C.tr("kitty.picker.count", { count = tostring(picker.total or 0) }),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = tokens.umbriel.badgeW,
			maxLines = 1,
		}),
		ui.spacer({ flexGrow = 1 }),
	}
	-- El toggle de monoespaciadas: la lista llega entera y el filtro es local.
	table.insert(head, ui.toggle({
		key = "kt:pick:mono",
		checked = picker.mono == true,
		onChange = function(value: any)
			local wanted = value
			if type(value) == "string" then wanted = value == "true" end
			C.onPickMono(wanted == true)
		end,
	}))
	table.insert(head, ui.label({
		text = C.tr("kitty.picker.mono"),
		fontSize = tokens.font.micro,
		color = theme.muted(),
		maxWidth = T.monoLabelW,
		maxLines = 1,
	}))
	local body: { any } = {
		ui.row({ key = "kt:pick:head", width = width, height = headH, gap = tokens.space.sm, align = "center" }, head),
		ui.row({ key = "kt:pick:search-row", width = width, height = searchH, align = "center" }, {
			ui.input({
				key = "kt:pick:input",
				width = width,
				controlSize = "sm",
				fontSize = tokens.font.small,
				value = tostring(picker.query or ""),
				placeholder = C.tr("kitty.picker.search"),
				submitOnEnter = true,
				onChange = function(text: any) C.onPickQuery(tostring(text or "")) end,
			}),
		}),
	}
	local listChildren: { any } = {}
	local pagerRow: any = nil
	local entries = picker.entries or {}
	if #entries == 0 then
		table.insert(listChildren, ui.label({
			text = C.tr("kitty.picker.empty"),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = width,
			maxLines = 2,
		}))
	else
		local rows: { any } = {}
		for index, family in ipairs(entries) do
			table.insert(rows, { kind = "row", family = family, index = index })
		end
		local pages = pager.paginateRows(rows, contentH, T.pickRowH, T.pickRowH, tokens.space.xxs)
		local selectedPage = 1
		for pageIndex, page in ipairs(pages) do
			for _, row in ipairs(page) do
				if row.index == picker.index then selectedPage = pageIndex end
			end
		end
		for _, row in ipairs(pages[selectedPage] or {}) do
			local family = row.family
			local isCurrent = family == C.values.font_family
			table.insert(listChildren, ui.row({
				key = "kt:pick:row:" .. family,
				width = width,
				height = T.pickRowH,
				gap = tokens.gap.row,
				align = "center",
			}, {
				ui.label({
					text = family,
					fontSize = tokens.font.small,
					color = if isCurrent then theme.accent() else theme.text(),
					maxWidth = width - T.pickButtonW - tokens.gap.row * 2,
					maxLines = 1,
				}),
				ui.spacer({ flexGrow = 1 }),
				ui.button({
					key = "kt:pick:choose:" .. family,
					text = if isCurrent then C.tr("kitty.picker.current") else C.tr("kitty.picker.choose"),
					controlSize = "sm",
					variant = if isCurrent then "ghost" else "secondary",
					onClick = function() C.onPickChoose(family) end,
				}),
			}))
		end
		local function firstRowIndex(pageNumber: number): number?
			for _, row in ipairs(pages[pageNumber] or {}) do
				if row.index ~= nil then return row.index end
			end
			return nil
		end
		pagerRow = pager.row({
			tokens = tokens,
			theme = theme,
			tr = C.tr,
			width = width,
			height = pagerH,
			page = selectedPage,
			pages = #pages,
			keyPrefix = "kt:pick",
			prevKey = "kt:pick:prev",
			nextKey = "kt:pick:next",
			labelNodeKey = "kt:pick:page",
			pagerKey = "kt:pick:pager",
			onPage = function(pageNumber: number)
				local target = firstRowIndex(pageNumber)
				if target ~= nil then C.onPickStep(target - picker.index) end
			end,
		})
	end
	table.insert(body, ui.column({ key = "kt:pick:list", width = width, height = contentH, gap = tokens.space.xxs, align = "start" }, listChildren))
	if pagerRow ~= nil then table.insert(body, pagerRow) end
	table.insert(body, ui.row({ key = "kt:pick:hint", width = width, height = hintH, align = "center" }, {
		ui.label({
			text = C.tr("kitty.picker.hint"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = width,
			maxLines = 1,
		}),
	}))
	return ui.column({ key = "kt:pick", width = width, height = listH, gap = tokens.space.sm, align = "start" }, body)
end

-- ── cuerpo ──────────────────────────────────────────────────────────────────

-- El cuerpo de la pagina: aviso de fuente, filas y seccion avanzada.
function M.body(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.kitty
	local model = C.model
	local width = C.layout.innerW()

	-- Aviso de fuente faltante: kitty dibuja con otra y el usuario no lo
	-- sabe. Se muestra como banner con glifo (P12d), fijo arriba de la lista.
	local warn: any = nil
	if C.state.fontMissing == true then
		local wanted = tostring(C.state.fontRequested or "")
		local resolved = tostring(C.state.fontResolved or "")
		local text = C.tr("kitty.fonts.missing", { font = wanted })
		if resolved ~= "" then text = C.tr("kitty.fonts.missingResolved", { font = wanted, resolved = resolved }) end
		local labelW = width - tokens.space.md * 2 - tokens.font.label - tokens.space.sm
		if labelW < 0 then labelW = 0 end
		warn = ui.row({
			key = "kt:banner",
			width = width,
			height = tokens.layout.bannerH,
			paddingH = tokens.space.md,
			gap = tokens.space.sm,
			align = "center",
			fill = theme.alpha(C.theme.warnRole(), 0.15),
			radius = tokens.radius.sm,
			border = theme.alpha(C.theme.warnRole(), 0.4),
			borderWidth = 1,
			tooltip = text,
		}, {
			ui.glyph({ name = "alert-triangle", size = tokens.font.label, color = theme.warn() }),
			ui.label({
				key = "kt:banner-label",
				text = text,
				fontSize = tokens.font.micro,
				color = theme.text(),
				maxWidth = labelW,
				maxLines = 2,
			}),
		})
	end

	-- Las fuentes instaladas: la lista llega del service (`fc-list`). Las
	-- monoespaciadas son las EXACTAS de `fc-list :spacing=100 family`.
	local monoFonts: { string } = C.state.monoFonts or {}

	local saved = C.state.saved
	local occurrences = C.state.occurrences or {}

	-- Fuentes: la principal con picker, la negrita y la cursiva con select.
	local familyValue = model.valueOf(C.values, "font_family")
	local boldValue = model.valueOf(C.values, "bold_font")
	local italicValue = model.valueOf(C.values, "italic_font")
	local fontRows: { any } = {
		fieldRow(C, "font_family", C.tr("kitty.field.fontFamily"), pickButton(C, "font_family", familyValue), saved == "font_family", occurrences.font_family),
	}
	-- `bold_font` e `italic_font`: `auto` mas las familias instaladas. La
	-- lista es larga: se ofrece solo la parte monoespaciada mas el valor
	-- actual (que se muestra aunque no este en la lista).
	local fontOptions: { string } = { "auto" }
	local added: { [string]: boolean } = { auto = true }
	-- El valor ACTUAL va primero si no esta en la lista: asi el select
	-- muestra lo que dice el archivo (aunque no este instalada).
	for _, family in ipairs({ boldValue, italicValue }) do
		if family ~= "" and family ~= "auto" and added[family] == nil then
			added[family] = true
			table.insert(fontOptions, family)
		end
	end
	for _, family in ipairs(monoFonts) do
		if added[family] == nil then
			added[family] = true
			table.insert(fontOptions, family)
		end
	end
	table.insert(fontRows, fieldRow(C, "bold_font", C.tr("kitty.field.boldFont"), selectControl(C, "bold_font", fontOptions, boldValue, function(value: string)
		C.onSet("bold_font", value)
	end), saved == "bold_font", occurrences.bold_font))
	table.insert(fontRows, fieldRow(C, "italic_font", C.tr("kitty.field.italicFont"), selectControl(C, "italic_font", fontOptions, italicValue, function(value: string)
		C.onSet("italic_font", value)
	end), saved == "italic_font", occurrences.italic_font))
	table.insert(fontRows, fieldRow(C, "font_size", C.tr("kitty.field.fontSize"), sliderControl(C, "font_size", 6.0, 24.0, 0.5, tonumber(model.valueOf(C.values, "font_size")) or 11.0), saved == "font_size"))

	-- Cursor y ligaduras.
	local cursorRows: { any } = {
		fieldRow(C, "cursor_shape", C.tr("kitty.field.cursorShape"), selectControl(C, "cursor_shape", model.SCHEMA.cursor_shape.choices, model.valueOf(C.values, "cursor_shape"), function(value: string)
			C.onSet("cursor_shape", value)
		end, "cursor_shape"), saved == "cursor_shape", occurrences.cursor_shape),
		fieldRow(C, "cursor_blink_interval", C.tr("kitty.field.cursorBlink"), sliderControl(C, "cursor_blink_interval", 0.0, 1.0, 0.05, tonumber(model.valueOf(C.values, "cursor_blink_interval")) or 0.0), saved == "cursor_blink_interval", occurrences.cursor_blink_interval),
		fieldRow(C, "disable_ligatures", C.tr("kitty.field.ligatures"), selectControl(C, "disable_ligatures", model.SCHEMA.disable_ligatures.choices, model.valueOf(C.values, "disable_ligatures"), function(value: string)
			C.onSet("disable_ligatures", value)
		end, "disable_ligatures"), saved == "disable_ligatures", occurrences.disable_ligatures),
	}

	-- Ventana: opacidad, relleno y decoraciones.
	local windowRows: { any } = {
		fieldRow(C, "background_opacity", C.tr("kitty.field.opacity"), sliderControl(C, "background_opacity", 0.0, 1.0, 0.05, tonumber(model.valueOf(C.values, "background_opacity")) or 1.0), saved == "background_opacity", occurrences.background_opacity),
		fieldRow(C, "dynamic_background_opacity", C.tr("kitty.field.dynamicOpacity"), ui.toggle({
			key = "kt:toggle:dynamic_background_opacity",
			checked = model.valueOf(C.values, "dynamic_background_opacity") == "yes",
			onChange = function(value: any)
				local wanted = value
				if type(value) == "string" then wanted = value == "true" end
				C.onSet("dynamic_background_opacity", wanted == true and "yes" or "no")
			end,
		}), saved == "dynamic_background_opacity", occurrences.dynamic_background_opacity),
		fieldRow(C, "window_padding_width", C.tr("kitty.field.padding"), sliderControl(C, "window_padding_width", 0, 24, 1, tonumber(model.valueOf(C.values, "window_padding_width")) or 0), saved == "window_padding_width", occurrences.window_padding_width),
		fieldRow(C, "hide_window_decorations", C.tr("kitty.field.decorations"), selectControl(C, "hide_window_decorations", model.SCHEMA.hide_window_decorations.choices, model.valueOf(C.values, "hide_window_decorations"), function(value: string)
			C.onSet("hide_window_decorations", value)
		end, "hide_window_decorations"), saved == "hide_window_decorations", occurrences.hide_window_decorations),
	}

	-- Barra de scroll, historial y pestañas.
	local tabsRows: { any } = {
		fieldRow(C, "scrollbar", C.tr("kitty.field.scrollbar"), selectControl(C, "scrollbar", model.SCHEMA.scrollbar.choices, model.valueOf(C.values, "scrollbar"), function(value: string)
			C.onSet("scrollbar", value)
		end, "scrollbar"), saved == "scrollbar", occurrences.scrollbar),
		fieldRow(C, "scrollback_lines", C.tr("kitty.field.scrollback"), sliderControl(C, "scrollback_lines", 0, 200000, 100, tonumber(model.valueOf(C.values, "scrollback_lines")) or 2000), saved == "scrollback_lines", occurrences.scrollback_lines),
		fieldRow(C, "tab_bar_style", C.tr("kitty.field.tabStyle"), selectControl(C, "tab_bar_style", model.SCHEMA.tab_bar_style.choices, model.valueOf(C.values, "tab_bar_style"), function(value: string)
			C.onSet("tab_bar_style", value)
		end, "tab_bar_style"), saved == "tab_bar_style", occurrences.tab_bar_style),
		fieldRow(C, "tab_bar_edge", C.tr("kitty.field.tabEdge"), selectControl(C, "tab_bar_edge", model.SCHEMA.tab_bar_edge.choices, model.valueOf(C.values, "tab_bar_edge"), function(value: string)
			C.onSet("tab_bar_edge", value)
		end, "tab_bar_edge"), saved == "tab_bar_edge", occurrences.tab_bar_edge),
	}

	-- Confirmacion de cierre: `-1` (nunca), `0` (siempre), `1` (con una
	-- ventana). Se muestra como texto porque es un entero con tres estados.
	local confirmValue = model.valueOf(C.values, "confirm_os_window_close")
	local confirmLabels: { [string]: string } = {
		["-1"] = C.tr("kitty.confirm.never"),
		["0"] = C.tr("kitty.confirm.always"),
		["1"] = C.tr("kitty.confirm.oneWindow"),
	}
	local confirmOptions: { string } = { "-1", "0", "1" }
	local confirmLabelsList: { string } = {}
	for _, option in ipairs(confirmOptions) do
		table.insert(confirmLabelsList, confirmLabels[option] or option)
	end
	local confirmIndex = 1
	for index, option in ipairs(confirmOptions) do
		if option == confirmValue then confirmIndex = index end
	end
	local confirmControl = ui.select({
		key = "kt:select:confirm_os_window_close",
		width = T.controlW,
		controlSize = "sm",
		options = confirmLabelsList,
		selectedIndex = confirmIndex - 1,
		onChange = function(index: any, _text: any)
			local position = tonumber(index)
			if position ~= nil and confirmOptions[position + 1] ~= nil then C.onSet("confirm_os_window_close", confirmOptions[position + 1]) end
		end,
	})

	-- Avanzado: el resto de las claves.
	local advancedRows: { any } = {
		fieldRow(C, "confirm_os_window_close", C.tr("kitty.field.confirmClose"), confirmControl, saved == "confirm_os_window_close", occurrences.confirm_os_window_close),
		fieldRow(C, "url_style", C.tr("kitty.field.urlStyle"), selectControl(C, "url_style", model.SCHEMA.url_style.choices, model.valueOf(C.values, "url_style"), function(value: string)
			C.onSet("url_style", value)
		end, "url_style"), saved == "url_style", occurrences.url_style),
		fieldRow(C, "open_url_with", C.tr("kitty.field.openUrl"), ui.input({
			key = "kt:input:open_url_with",
			width = T.controlW,
			controlSize = "sm",
			fontSize = tokens.font.small,
			value = model.valueOf(C.values, "open_url_with"),
			placeholder = C.tr("kitty.field.openUrlPlaceholder"),
			submitOnEnter = true,
			onSubmit = function(text: any) C.onSet("open_url_with", tostring(text or "")) end,
		}), saved == "open_url_with", occurrences.open_url_with),
	}

	-- Deshacer: visible solo si hay un backup (el service lo publica).
	local undo: any = nil
	if tostring(C.state.lastBackup or "") ~= "" then
		undo = ui.row({ width = width, height = T.rowH, gap = tokens.gap.row, align = "center" }, {
			ui.button({
				key = "kt:undo",
				text = C.tr("kitty.undo"),
				controlSize = "sm",
				variant = "secondary",
				tooltip = C.tr("kitty.undoHint"),
				onClick = function() C.onUndo() end,
			}),
			ui.label({
				text = C.tr("kitty.undoBackup"),
				fontSize = tokens.font.micro,
				color = theme.dim(),
				maxWidth = width - T.undoW - tokens.gap.row * 2,
				maxLines = 1,
			}),
		})
	end

	-- El aviso de fuente y el deshacer van PRIMERO: son lo que el usuario
	-- tiene que ver sin scrollear. Las secciones se paginan por alto medido:
	-- una seccion entera no se corta y nada pasa de `bodyH()` (P12d).
	local pagerH = tokens.umbriel.pagerH
	local blocks: { any } = {}
	if undo ~= nil then table.insert(blocks, undo) end
	table.insert(blocks, C.kit.section(C.tr("kitty.fonts.title"), fontRows, { width = width }))
	table.insert(blocks, C.kit.section(C.tr("kitty.cursor.title"), cursorRows, { width = width }))
	table.insert(blocks, C.kit.section(C.tr("kitty.window.title"), windowRows, { width = width }))
	table.insert(blocks, C.kit.section(C.tr("kitty.tabs.title"), tabsRows, { width = width }))
	table.insert(blocks, C.kit.section(C.tr("kitty.advanced.title"), advancedRows, { width = width }))
	local contentH = C.layout.bodyH() - pagerH - tokens.gap.section
	if warn ~= nil then contentH = contentH - tokens.layout.bannerH - tokens.gap.section end
	if contentH < T.rowH then contentH = T.rowH end
	local pages = pager.splitBlocks(blocks, contentH, tokens.gap.section, function(node: any)
		return pager.nodeHeight(node, tokens)
	end)
	local pageNumber = pager.clamp(C.state.page or 1, #pages)
	local nodes: { any } = pages[pageNumber] or {}
	local children: { any } = {}
	if warn ~= nil then table.insert(children, warn) end
	table.insert(children, ui.column({ key = "kt:list", width = width, height = contentH, gap = tokens.gap.section, align = "start" }, nodes))
	table.insert(children, pager.row({
		tokens = tokens,
		theme = theme,
		tr = C.tr,
		width = width,
		height = pagerH,
		page = pageNumber,
		pages = #pages,
		keyPrefix = "kt",
		prevKey = "kt:prev",
		nextKey = "kt:next",
		labelNodeKey = "kt:page-label",
		pagerKey = "kt:pager",
		onPage = C.onPage,
	}))
	return ui.column({ key = "kt:body", width = width, height = C.layout.bodyH(), gap = tokens.gap.section, align = "start" }, children)
end

return M
