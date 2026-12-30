--!strict
-- Pagina de Teclado (P9a): las ocho claves de `input.keyboard` de Umbriel.
--
-- Modulo sin host: `ui`, `theme`, `tokens`, `layout`, el traductor y el modelo
-- puro llegan en `C`. NO habla con el host ni lanza procesos: cada control
-- publica un pedido (`keyboard-set`, `keyboard-next`) y el service es el
-- unico que llama a `umbriel` y al backend.
--
-- Reglas de la pagina:
--   * H-08 (P13b): `layout` y `variant` son UN id cada uno: Umbriel aplica
--     solo el primero de una lista, asi que la pagina NUNCA escribe un CSV
--     de layouts (la variante de ESE layout va a `input.keyboard.variant`);
--   * el catalogo de XKB es real (viene del `evdev.lst` del sistema): los
--     pickers de layout y de opciones muestran el id y la descripcion;
--   * las listas largas (99 layouts, 247 opciones) se paginan con el pager
--     de P8f: el host no recorta `ui.scroll`;
--   * el layout activo lo muestra Noctalia: aca se define el del compositor.

local pager = require("./umbriel/pager.luau")

local M = {}

-- ── helpers ─────────────────────────────────────────────────────────────────

local function chip(C: any, text: string, tone: string?, width: number?): any
	local tokens = C.tokens
	local theme = C.theme
	local color = theme.muted()
	if tone == "ok" then color = theme.ok()
	elseif tone == "warn" then color = theme.warn()
	elseif tone == "danger" then color = theme.danger()
	elseif tone == "accent" then color = theme.accent() end
	local maxWidth = width or tokens.keyboard.chipW
	return ui.row({
		height = tokens.keyboard.chipH,
		paddingH = tokens.space.sm,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.6),
		radius = tokens.radius.pill,
		tooltip = text,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = color, maxWidth = maxWidth, maxLines = 1 }),
	})
end

-- Una fila de la pagina: etiqueta a la izquierda, control a la derecha.
local function fieldRow(C: any, label: string, control: any, saved: boolean?): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.keyboard
	local children: { any } = {
		ui.label({
			text = label,
			fontSize = tokens.font.small,
			color = theme.text(),
			maxWidth = T.labelW,
			maxLines = 1,
		}),
	}
	if saved then
		table.insert(children, chip(C, C.tr("keyboard.saved"), "ok", T.savedChipW))
	end
	table.insert(children, ui.spacer({ flexGrow = 1 }))
	table.insert(children, control)
	return ui.row({
		width = C.layout.innerW(),
		height = T.rowH,
		gap = tokens.gap.row,
		align = "center",
	}, children)
end

-- El valor de una clave como texto corto: el id del layout con su
-- descripcion, el numero, el booleano o el enum.
local function valueText(C: any, key: string, raw: any): string
	local model = C.model
	local value = model.parseValue(key, raw)
	if value == nil then return C.tr("keyboard.value.none") end
	if type(value) == "boolean" then
		if value then return C.tr("keyboard.value.on") end
		return C.tr("keyboard.value.off")
	end
	if type(value) == "number" then return tostring(value) end
	if value == "" then return C.tr("keyboard.value.none") end
	if key == "layout" then
		-- H-08 (P13b): un solo layout (el compositor aplica solo el primero).
		local id = model.singleId(value)
		if id == "" then return C.tr("keyboard.value.none") end
		return model.describeLayout(id, C.catalog)
	end
	return tostring(value)
end

-- ── cabecera ────────────────────────────────────────────────────────────────

function M.header(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local children: { any } = {
		ui.button({
			key = "kb:back",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("keyboard.back"),
			onClick = function() C.onBack() end,
		}),
		ui.label({ text = C.tr("keyboard.title"), fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	table.insert(children, ui.spacer({ flexGrow = 1 }))
	if type(C.state.error) == "string" and C.state.error ~= "" then
		table.insert(children, chip(C, C.state.error, "danger", tokens.keyboard.errorChipW))
	end
	if type(C.state.result) == "string" and C.state.result ~= "" then
		table.insert(children, chip(C, C.state.result, "ok"))
	end
	table.insert(children, ui.button({
		key = "kb:refresh",
		glyph = "refresh",
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("keyboard.refresh"),
		onClick = function() C.onRefresh() end,
	}))
	table.insert(children, ui.button({
		key = "kb:close",
		glyph = "x",
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("panel.close"),
		onClick = function() C.onClose() end,
	}))
	return ui.row({ height = C.layout.headerH, gap = tokens.space.sm, align = "center" }, children)
end

-- ── picker (layout / opciones) ──────────────────────────────────────────────

-- Filas del picker: una por entrada del catalogo, con la descripcion y el
-- boton de elegir (o de marcar, en el multiselect de opciones).
local function pickerRow(C: any, item: any, selected: boolean?): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.keyboard
	local desc = tostring(item.desc or "")
	local id = tostring(item.id or "")
	local children: { any } = {
		ui.label({
			text = id,
			fontSize = tokens.font.micro,
			color = theme.accent(),
			maxWidth = T.pickIdW,
			maxLines = 1,
		}),
		ui.label({
			text = desc,
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = T.pickDescW,
			maxLines = 1,
		}),
	}
	table.insert(children, ui.spacer({ flexGrow = 1 }))
	if selected ~= nil then
		table.insert(children, ui.button({
			key = "kb:pick:toggle:" .. id,
			glyph = if selected then "check" else "plus",
			controlSize = "sm",
			variant = if selected then "secondary" else "ghost",
			tooltip = C.tr("keyboard.picker.mark"),
			onClick = function() C.onPickToggle(id) end,
		}))
	else
		table.insert(children, ui.button({
			key = "kb:pick:pick:" .. id,
			text = C.tr("keyboard.picker.choose"),
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onPickChoose(id) end,
		}))
	end
	return ui.row({
		width = C.layout.innerW(),
		height = T.pickRowH,
		gap = tokens.gap.row,
		align = "center",
	}, children)
end

-- El picker de una lista larga: buscador, filas paginadas y paginador.
function M.picker(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.keyboard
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
			key = "kb:pick:close",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("keyboard.picker.back"),
			onClick = function() C.onPickClose() end,
		}),
		ui.label({
			text = C.tr(picker.titleKey),
			fontSize = tokens.font.label,
			fontWeight = "bold",
			color = theme.text(),
			maxWidth = width * 0.4,
			maxLines = 1,
		}),
		ui.label({
			text = C.tr("keyboard.picker.count", { count = tostring(picker.total or 0) }),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = tokens.umbriel.badgeW,
			maxLines = 1,
		}),
		ui.spacer({ flexGrow = 1 }),
	}
	if picker.multi then
		table.insert(head, ui.button({
			key = "kb:pick:apply",
			text = C.tr("keyboard.picker.apply"),
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onPickApply() end,
		}))
	end
	local body: { any } = {
		ui.row({ key = "kb:pick:head", width = width, height = headH, gap = tokens.space.sm, align = "center" }, head),
		ui.row({ key = "kb:pick:search-row", width = width, height = searchH, align = "center" }, {
			ui.input({
				key = "kb:pick:input",
				width = width,
				controlSize = "sm",
				fontSize = tokens.font.small,
				value = tostring(picker.query or ""),
				placeholder = C.tr("keyboard.picker.search"),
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
			text = C.tr("keyboard.picker.empty"),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = width,
			maxLines = 2,
		}))
	else
		local rows: { any } = {}
		for index, item in ipairs(entries) do
			table.insert(rows, { kind = "row", item = item, index = index })
		end
		local pages = pager.paginateRows(rows, contentH, T.pickRowH, T.pickRowH, tokens.space.xxs)
		local selectedPage = 1
		for pageIndex, page in ipairs(pages) do
			for _, row in ipairs(page) do
				if row.index == picker.index then selectedPage = pageIndex end
			end
		end
		for _, row in ipairs(pages[selectedPage] or {}) do
			local item = row.item
			if picker.multi then
				-- En el multiselect TODAS las filas son toggle: marcadas o no.
				table.insert(listChildren, pickerRow(C, item, picker.selected[tostring(item.id or "")] == true))
			else
				table.insert(listChildren, pickerRow(C, item))
			end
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
			keyPrefix = "kb:pick",
			prevKey = "kb:pick:prev",
			nextKey = "kb:pick:next",
			labelNodeKey = "kb:pick:page",
			pagerKey = "kb:pick:pager",
			onPage = function(pageNumber: number)
				local target = firstRowIndex(pageNumber)
				if target ~= nil then C.onPickStep(target - picker.index) end
			end,
		})
	end
	table.insert(body, ui.column({ key = "kb:pick:list", width = width, height = contentH, gap = tokens.space.xxs, align = "start" }, listChildren))
	if pagerRow ~= nil then table.insert(body, pagerRow) end
	table.insert(body, ui.row({ key = "kb:pick:hint", width = width, height = hintH, align = "center" }, {
		ui.label({
			text = C.tr("keyboard.picker.hint"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = width,
			maxLines = 1,
		}),
	}))
	return ui.column({ key = "kb:pick", width = width, height = listH, gap = tokens.space.sm, align = "start" }, body)
end

-- ── cuerpo ──────────────────────────────────────────────────────────────────

-- Un control de seleccion con un valor concreto (`(ninguno)` al principio).
local function selectControl(C: any, key: string, options: { string }, selected: string, onPick: (string) -> ()): any
	local tokens = C.tokens
	local T = tokens.keyboard
	local labels: { string } = {}
	local values: { string } = {}
	for _, option in ipairs(options) do
		table.insert(values, option)
		table.insert(labels, option)
	end
	local selectedIndex = 1
	for index, value in ipairs(values) do
		if value == selected then selectedIndex = index end
	end
	return ui.select({
		key = "kb:select:" .. key,
		width = T.controlW,
		controlSize = "sm",
		options = labels,
		selectedIndex = selectedIndex,
		onChange = function(index: any, text: any)
			local position = tonumber(index)
			local value = tostring(text or "")
			if position ~= nil and values[position] ~= nil then value = values[position] end
			if value ~= "" then onPick(value) end
		end,
	})
end

-- Un boton que abre el picker de una lista larga.
local function pickButton(C: any, key: string, text: string, onOpen: () -> ()): any
	local tokens = C.tokens
	local T = tokens.keyboard
	return ui.button({
		key = "kb:pick-open:" .. key,
		text = text,
		width = T.controlW,
		controlSize = "sm",
		variant = "secondary",
		onClick = function() onOpen() end,
	})
end

-- El slider de un entero: el valor se captura mientras se arrastra y se
-- escribe al soltar (mismo patron que los controles de Umbriel).
local function sliderControl(C: any, key: string, min: number, max: number, current: number): any
	local tokens = C.tokens
	local T = tokens.keyboard
	local draft: number? = nil
	local value = tonumber(current) or min
	return ui.row({ width = T.controlW, gap = tokens.space.sm, align = "center" }, {
		ui.slider({
			key = "kb:slider:" .. key,
			width = T.controlW - T.valueW,
			min = min,
			max = max,
			step = 1,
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

-- El cuerpo de la pagina: estado, campos y el boton de ciclar.
function M.body(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.keyboard
	local model = C.model
	local current = C.current
	local width = C.layout.innerW()

	-- Estado: el layout activo lo muestra Noctalia; aca se informa el del
	-- compositor y se puede ciclar.
	local stateChildren: { any } = {
		ui.label({
			text = C.tr("keyboard.state.active"),
			fontSize = tokens.font.small,
			color = theme.text(),
			maxWidth = T.labelW,
			maxLines = 1,
		}),
	}
	local activeName = C.activeName
	if activeName == nil or activeName == "" then
		table.insert(stateChildren, chip(C, C.tr("keyboard.state.none"), "muted"))
	else
		table.insert(stateChildren, chip(C, activeName, "accent", T.activeChipW))
	end
	table.insert(stateChildren, ui.spacer({ flexGrow = 1 }))
	table.insert(stateChildren, ui.button({
		key = "kb:next",
		text = C.tr("keyboard.state.next"),
		controlSize = "sm",
		variant = "secondary",
		tooltip = C.tr("keyboard.state.nextHint"),
		onClick = function() C.onNext() end,
	}))
	local stateBlock = ui.row({
		width = width,
		height = T.rowH,
		gap = tokens.gap.row,
		align = "center",
	}, stateChildren)

	-- H-08 (P13b): el layout es UN id (el compositor aplica solo el primero
	-- de una lista) y su variante va a `input.keyboard.variant`. No hay un
	-- segundo slot: Umbriel no tiene una clave de layout alterno.
	local mainLayout = model.singleId(current.layout or "")
	local layoutRows: { any } = {
		fieldRow(C, C.tr("keyboard.field.layout"), pickButton(C, "layout", valueText(C, "layout", mainLayout), function()
			C.onPickOpen("layout", 1)
		end), C.state.saved == "layout"),
	}

	-- Variante: la del layout configurado (una sola).
	local mainVariant = model.singleId(current.variant or "")
	local variantOptions: { string } = { "" }
	for _, item in ipairs(model.variantsFor(C.catalog, mainLayout)) do
		table.insert(variantOptions, item.id)
	end
	table.insert(layoutRows, fieldRow(C, C.tr("keyboard.field.variant"), selectControl(C, "variant", variantOptions, mainVariant, function(value: string)
		C.onVariant(value)
	end), C.state.saved == "variant"))

	-- Pista: como se agrega un segundo layout (opciones XKB de grupo).
	table.insert(layoutRows, ui.row({ width = width, height = T.noteH, align = "center" }, {
		ui.label({
			text = C.tr("keyboard.hint.singleLayout"),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = width,
			maxLines = 1,
		}),
	}))

	-- H-08: la config guardada traia una lista de layouts. Se avisa que solo
	-- aplica el primero y que al guardar queda uno solo.
	local extra = C.layoutExtra or {}
	if #extra > 0 then
		table.insert(layoutRows, ui.row({ width = width, height = T.noteH, align = "center" }, {
			ui.label({
				text = C.tr("keyboard.warn.layoutExtra", { list = table.concat(extra, ", ") }),
				fontSize = tokens.font.micro,
				color = theme.warn(),
				maxWidth = width,
				maxLines = 1,
			}),
		}))
	end

	-- Opciones XKB: chips de las elegidas + picker con buscador.
	local optionList = model.splitCsv(current.options or "")
	local optionChildren: { any } = {}
	if #optionList == 0 then
		table.insert(optionChildren, chip(C, C.tr("keyboard.options.none"), "muted", T.optionsChipW))
	else
		for _, id in ipairs(optionList) do
			table.insert(optionChildren, chip(C, id, "accent", T.optionsChipW))
		end
	end
	table.insert(optionChildren, ui.spacer({ flexGrow = 1 }))
	table.insert(optionChildren, ui.button({
		key = "kb:options-open",
		text = C.tr("keyboard.options.edit"),
		controlSize = "sm",
		variant = "secondary",
		onClick = function() C.onPickOpen("options", 0) end,
	}))
	local optionsRow = ui.row({
		width = width,
		height = T.rowH,
		gap = tokens.gap.row,
		align = "center",
	}, optionChildren)

	-- Modelo de teclado: "(auto)" mas el catalogo real.
	local modelOptions: { string } = { "" }
	for _, item in ipairs(C.catalog.models or {}) do
		table.insert(modelOptions, item.id)
	end
	local modelRow = fieldRow(C, C.tr("keyboard.field.model"), selectControl(C, "model", modelOptions, current.model or "", function(value: string)
		C.onSet("model", value)
	end), C.state.saved == "model")

	-- Repeticion: dos sliders (rate 0-1000, delay 0-10000 ms).
	local rateRow = fieldRow(C, C.tr("keyboard.field.rate"), sliderControl(C, "repeat_rate", 0, 1000, tonumber(current.repeat_rate) or 25), C.state.saved == "repeat_rate")
	local delayRow = fieldRow(C, C.tr("keyboard.field.delay"), sliderControl(C, "repeat_delay", 0, 10000, tonumber(current.repeat_delay) or 600), C.state.saved == "repeat_delay")

	-- NumLock al inicio: toggle.
	local numlockRow = fieldRow(C, C.tr("keyboard.field.numlock"), ui.toggle({
		key = "kb:toggle:numlock_toggle",
		checked = model.parseValue("numlock_toggle", current.numlock_toggle) == true,
		onChange = function(value: any)
			local wanted = value
			if type(value) == "string" then wanted = value == "true" end
			C.onSet("numlock_toggle", wanted == true)
		end,
	}), C.state.saved == "numlock_toggle")

	-- Track layout: `global` o `window` (con la explicacion al lado, en 2
	-- lineas con alto propio y tooltip; P12d).
	local trackHint = C.tr("keyboard.track.hint")
	local trackChildren: { any } = {
		ui.label({
			text = C.tr("keyboard.field.track"),
			fontSize = tokens.font.small,
			color = theme.text(),
			maxWidth = T.labelW,
			maxLines = 1,
		}),
		ui.spacer({ flexGrow = 1 }),
		ui.label({
			key = "kb:track-hint",
			text = trackHint,
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = T.trackHintW,
			maxLines = 2,
			tooltip = trackHint,
		}),
		selectControl(C, "track_layout", { "global", "window" }, current.track_layout or "global", function(value: string)
			C.onSet("track_layout", value)
		end),
	}
	local trackRow = ui.row({
		width = width,
		height = T.trackRowH,
		gap = tokens.gap.row,
		align = "center",
	}, trackChildren)

	-- Si no hay layout configurado, el compositor usa el keymap del sistema.
	local note: any = nil
	if mainLayout == "" then
		note = ui.row({ width = width, height = T.noteH, align = "center" }, {
			ui.label({
				text = C.tr("keyboard.inherit"),
				fontSize = tokens.font.micro,
				color = theme.muted(),
				maxWidth = width,
				maxLines = 1,
			}),
		})
	end

	local children: { any } = {
		C.kit.section(C.tr("keyboard.state.title"), { stateBlock }, { width = width }),
		C.kit.section(C.tr("keyboard.layouts.title"), layoutRows, { width = width }),
		C.kit.section(C.tr("keyboard.options.title"), { optionsRow, modelRow }, { width = width }),
		C.kit.section(C.tr("keyboard.repeat.title"), { rateRow, delayRow }, { width = width }),
		C.kit.section(C.tr("keyboard.behavior.title"), { numlockRow, trackRow }, { width = width }),
	}
	if note ~= nil then table.insert(children, note) end
	return ui.column({ key = "kb:body", width = width, height = C.layout.bodyH(), gap = tokens.gap.section, align = "start" }, children)
end

return M
