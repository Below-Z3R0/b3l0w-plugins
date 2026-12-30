--!strict
-- Pagina de Editor (P9d): los extras de LazyVim y las doce opciones de
-- `options.lua`.
--
-- Modulo sin host: `ui`, `theme`, `tokens`, `layout`, el traductor y el modelo
-- puro llegan en `C`. NO habla con el host ni lanza procesos: cada control
-- publica un pedido (`nvim-set-option`, `nvim-toggle-extra`, `nvim-open`,
-- `nvim-open-dir`, `nvim-open-file`) y el service es el unico que lee y
-- escribe `lazyvim.json` y `options.lua` y llama a `find`, `luac`, `nvim` y
-- `kitty`.
--
-- Dos vistas:
--   * el CUERPO: el estado real (version de nvim, commit de LazyVim, plugins
--     bloqueados y extras activos) y las doce opciones editables;
--   * la LISTA de extras: 115 filas con toggle, buscador y paginador (el
--     host no recorta `ui.scroll`, asi que la lista se pagina).
--
-- Reglas de la pagina:
--   * los EXTRAS son los que existen en el directorio real de LazyVim (los
--     manda el service): la pagina nunca inventa un id;
--   * cada extra es una fila con toggle, el id sin el prefijo
--     `lazyvim.plugins.extras.` y el chip del grupo (`lang`, `editor`...);
--   * las OPCIONES muestran el valor que dice el archivo o "(no fijado)" si
--     la clave no esta escrita: el default NO se hardcodea;
--   * el boton "Abrir Neovim" y el de "Abrir carpeta" son los unicos que
--     lanzan procesos (a traves del service).

local pager = require("./umbriel/pager.luau")
local neovimHelp = require("./neovim_help.luau")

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
	local maxWidth = width or tokens.nvim.chipW
	return ui.row({
		height = tokens.nvim.chipH,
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
-- a la derecha. La descripcion sale de `neovim_help` (ayuda oficial de Neovim)
-- y el tooltip lleva la clave cruda con el rango y las opciones.
local function fieldRow(C: any, key: string, label: string, control: any, saved: boolean?): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.nvim
	local lang = langOf(C)
	local desc = neovimHelp.description(key, lang) or ""
	local tooltip = neovimHelp.tooltip(key, lang, C.model.SCHEMA[key])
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
				key = "nv:field-desc:" .. key,
				text = desc,
				fontSize = tokens.font.micro,
				color = theme.dim(),
				maxWidth = T.descW,
				maxLines = 1,
			}),
		}),
	}
	if saved then
		table.insert(children, chip(C, C.tr("nvim.saved"), "ok", T.savedChipW))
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

-- ── controles ───────────────────────────────────────────────────────────────

-- Un control de seleccion con un valor concreto.
--
-- `options` son los valores CRUDOS del schema. Si `enumKey` viene, el control
-- MUESTRA la etiqueta legible (`neovim_help.label`) y sigue ESCRIBIENDO el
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
	local T = tokens.nvim
	local lang = langOf(C)
	local values: { string } = {}
	local labels: { string } = {}
	for _, option in ipairs(options) do
		table.insert(values, option)
		if enumKey ~= nil then
			table.insert(labels, neovimHelp.label(enumKey, option, lang))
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
		key = "nv:select:" .. key,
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
-- escribe al soltar (mismo patron que los controles de Umbriel y de kitty).
local function sliderControl(C: any, key: string, min: number, max: number, step: number, current: number): any
	local tokens = C.tokens
	local T = tokens.nvim
	local draft: number? = nil
	local value = tonumber(current) or min
	return ui.row({ width = T.controlW, gap = tokens.space.sm, align = "center" }, {
		ui.slider({
			key = "nv:slider:" .. key,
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

-- El toggle de una opcion booleana.
local function toggleControl(C: any, key: string, current: boolean): any
	return ui.toggle({
		key = "nv:toggle:" .. key,
		checked = current == true,
		onChange = function(value: any)
			local wanted = value
			if type(value) == "string" then wanted = value == "true" end
			C.onSet(key, wanted == true)
		end,
	})
end

-- ── cabecera ────────────────────────────────────────────────────────────────

function M.header(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local children: { any } = {
		ui.button({
			key = "nv:back",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("nvim.back"),
			onClick = function() C.onBack() end,
		}),
		ui.label({ text = C.tr("nvim.title"), fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	table.insert(children, ui.spacer({ flexGrow = 1 }))
	if type(C.state.error) == "string" and C.state.error ~= "" then
		table.insert(children, chip(C, C.state.error, "danger", tokens.nvim.errorChipW))
	end
	if type(C.state.result) == "string" and C.state.result ~= "" then
		table.insert(children, chip(C, C.state.result, "ok"))
	end
	table.insert(children, ui.button({
		key = "nv:open",
		text = C.tr("nvim.open"),
		controlSize = "sm",
		variant = "secondary",
		tooltip = C.tr("nvim.openHint"),
		onClick = function() C.onOpen() end,
	}))
	table.insert(children, ui.button({
		key = "nv:open-dir",
		text = C.tr("nvim.openDir"),
		controlSize = "sm",
		variant = "secondary",
		tooltip = C.tr("nvim.openDirHint"),
		onClick = function() C.onOpenDir() end,
	}))
	table.insert(children, ui.button({
		key = "nv:refresh",
		glyph = "refresh",
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("nvim.refresh"),
		onClick = function() C.onRefresh() end,
	}))
	table.insert(children, ui.button({
		key = "nv:close",
		glyph = "x",
		controlSize = "sm",
		variant = "ghost",
		tooltip = C.tr("panel.close"),
		onClick = function() C.onClose() end,
	}))
	return ui.row({ height = C.layout.headerH, gap = tokens.space.sm, align = "center" }, children)
end

-- ── cuerpo ──────────────────────────────────────────────────────────────────

-- El cuerpo de la pagina: el estado real y las doce opciones editables.
function M.body(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.nvim
	local model = C.model
	local width = C.layout.innerW()
	local saved = C.state.saved

	-- El estado real: la version de nvim, el commit de LazyVim, cuantos
	-- plugins bloquea el lock y cuantos extras hay.
	local statusRow: { any } = {
		chip(C, C.tr("nvim.status.nvim") .. " " .. tostring(C.state.nvimVersion or C.tr("nvim.value.none")), "accent", T.statusChipW),
		chip(C, C.tr("nvim.status.lazyvim") .. " " .. tostring(C.state.lazyvimSha or C.tr("nvim.value.none")), nil, T.statusChipW),
		chip(C, C.tr("nvim.status.pluginsCount", { count = tostring(C.state.plugins or 0) })),
		chip(C, C.tr("nvim.status.extrasCount", {
			active = tostring(C.state.activeCount or 0),
			total = tostring(C.state.totalCount or 0),
		}), "ok", T.statusChipW),
	}

	-- Las doce opciones editables. El valor sale del archivo: si la clave no
	-- esta escrita, la pagina muestra "(no fijado)" (no un default inventado).
	local optionRows: { any } = {}
	for _, key in ipairs(model.KEYS) do
		local schema = model.SCHEMA[key]
		-- El valor sale del ARCHIVO: el service publica la entrada parseada
		-- (`{ value, raw, line }`) y el modelo le saca el valor.
		local current = model.valueOf(C.options, key)
		local control: any = nil
		if schema.kind == "bool" then
			control = toggleControl(C, key, current == true)
		elseif schema.kind == "enum" then
			local options: { string } = {}
			for _, choice in ipairs(schema.choices or {}) do table.insert(options, choice) end
			control = selectControl(C, key, options, tostring(current or ""), function(value: string)
				C.onSet(key, value)
			end, key)
		else
			control = sliderControl(C, key, schema.min or 0, schema.max or 100, 1, tonumber(current) or (schema.min or 0))
		end
		table.insert(optionRows, fieldRow(C, key, C.tr("nvim.field." .. key), control, saved == key))
	end

	-- La lista de extras es larga (115): se abre en su propia vista, con
	-- buscador y paginador.
	local extrasButton = ui.row({ width = width, height = T.rowH, gap = tokens.gap.row, align = "center" }, {
		ui.button({
			key = "nv:extras-open",
			text = C.tr("nvim.extras.open", {
				active = tostring(C.state.activeCount or 0),
				total = tostring(C.state.totalCount or 0),
			}),
			controlSize = "sm",
			variant = "secondary",
			tooltip = C.tr("nvim.extras.hint"),
			onClick = function() C.onExtrasOpen() end,
		}),
		ui.button({
			key = "nv:open-file:lazyvim",
			text = C.tr("nvim.extras.openFile"),
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("nvim.extras.openFileHint"),
			onClick = function() C.onOpenFile("lazyvim.json") end,
		}),
		ui.spacer({ flexGrow = 1 }),
	})

	-- P12d: las doce opciones se paginan por alto medido; el estado, las dos
	-- notas (2 lineas) y el boton de Extras quedan siempre dentro del cuerpo.
	local pagerH = tokens.umbriel.pagerH
	local gapS = tokens.gap.section
	local fixedH = T.statusH + T.rowH + T.note2H * 2 + gapS * 4
	local optionsH = C.layout.bodyH() - fixedH
	local titleH = tokens.font.label + tokens.space.xs
	local listH = optionsH - titleH - pagerH - gapS * 2
	if listH < T.rowH then listH = T.rowH end
	local pages = pager.paginateRows(optionRows, listH, T.fieldRowH, T.fieldRowH, gapS)
	local pageNumber = pager.clamp(C.state.page or 1, #pages)
	local pageRows: { any } = pages[pageNumber] or {}
	local optionsChildren: { any } = {
		ui.row({ width = width, height = titleH, align = "center" }, {
			ui.label({ text = C.tr("nvim.options.title"), fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
		}),
		ui.column({ key = "nv:options", width = width, height = listH, gap = gapS, align = "start" }, pageRows),
		pager.row({
			tokens = tokens,
			theme = theme,
			tr = C.tr,
			width = width,
			height = pagerH,
			page = pageNumber,
			pages = #pages,
			keyPrefix = "nv",
			prevKey = "nv:prev",
			nextKey = "nv:next",
			labelNodeKey = "nv:page-label",
			pagerKey = "nv:pager",
			onPage = C.onPage,
		}),
	}

	local children: { any } = {}
	table.insert(children, ui.row({ key = "nv:status", width = width, height = T.statusH, gap = tokens.gap.row, align = "center" }, statusRow))
	table.insert(children, ui.column({ key = "nv:options-area", width = width, height = optionsH, gap = gapS, align = "start" }, optionsChildren))
	table.insert(children, ui.row({ width = width, height = T.note2H, gap = tokens.gap.row, align = "start" }, {
		ui.label({
			key = "nv:options-hint",
			text = C.tr("nvim.options.hint"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = width,
			maxLines = 2,
			tooltip = C.tr("nvim.options.hint"),
		}),
	}))
	table.insert(children, extrasButton)
	table.insert(children, ui.row({ width = width, height = T.note2H, gap = tokens.gap.row, align = "start" }, {
		ui.label({
			key = "nv:theme-note",
			text = C.tr("nvim.theme.note"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = width,
			maxLines = 2,
			tooltip = C.tr("nvim.theme.note"),
		}),
	}))
	return ui.column({ key = "nv:body", width = width, height = C.layout.bodyH(), gap = gapS, align = "start" }, children)
end

-- ── lista de extras ─────────────────────────────────────────────────────────

-- La vista de los extras: buscador, filas paginadas y paginador.
function M.extras(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local T = tokens.nvim
	local model = C.model
	local width = C.layout.innerW()
	local listH = C.layout.bodyH()
	local headH = T.statusH
	local searchH = T.searchH
	local hintH = T.noteH
	local pagerH = tokens.umbriel.pagerH
	local contentH = listH - headH - searchH - hintH - pagerH - tokens.space.sm * 4
	if contentH < T.extraRowH then contentH = T.extraRowH end

	local picker = C.state.picker
	local active: { [string]: boolean } = C.state.activeMap or {}
	local entries: { string } = picker.entries or {}

	local head: { any } = {
		ui.button({
			key = "nv:extras:close",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("nvim.extras.back"),
			onClick = function() C.onExtrasClose() end,
		}),
		ui.label({
			text = C.tr("nvim.extras.title"),
			fontSize = tokens.font.label,
			fontWeight = "bold",
			color = theme.text(),
			maxWidth = width * 0.4,
			maxLines = 1,
		}),
		ui.label({
			text = C.tr("nvim.extras.count", {
				count = tostring(#entries),
				active = tostring(C.state.activeCount or 0),
			}),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxWidth = tokens.umbriel.badgeW,
			maxLines = 1,
		}),
		ui.spacer({ flexGrow = 1 }),
	}

	local body: { any } = {
		ui.row({ key = "nv:extras:head", width = width, height = headH, gap = tokens.space.sm, align = "center" }, head),
		ui.row({ key = "nv:extras:search-row", width = width, height = searchH, align = "center" }, {
			ui.input({
				key = "nv:extras:input",
				width = width,
				controlSize = "sm",
				fontSize = tokens.font.small,
				value = tostring(picker.query or ""),
				placeholder = C.tr("nvim.extras.search"),
				submitOnEnter = true,
				onChange = function(text: any) C.onQuery(tostring(text or "")) end,
			}),
		}),
	}

	local listChildren: { any } = {}
	local pagerRow: any = nil
	if #entries == 0 then
		table.insert(listChildren, ui.label({
			text = C.tr("nvim.extras.empty"),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = width,
			maxLines = 1,
		}))
	else
		local rows: { any } = {}
		for index, id in ipairs(entries) do
			table.insert(rows, { kind = "row", id = id, index = index })
		end
		local pages = pager.paginateRows(rows, contentH, T.extraRowH, T.extraRowH, tokens.space.xxs)
		local selectedPage = 1
		for pageIndex, page in ipairs(pages) do
			for _, row in ipairs(page) do
				if row.index == (picker.index or 1) then selectedPage = pageIndex end
			end
		end
		for _, row in ipairs(pages[selectedPage] or {}) do
			local id = row.id
			local short = model.shortId(id)
			local group = model.groupOf(id)
			local isActive = active[id] == true
			table.insert(listChildren, ui.row({
				key = "nv:extra:" .. short,
				width = width,
				height = T.extraRowH,
				gap = tokens.gap.row,
				align = "center",
			}, {
				ui.toggle({
					key = "nv:extra-toggle:" .. short,
					checked = isActive,
					onChange = function(value: any)
						local wanted = value
						if type(value) == "string" then wanted = value == "true" end
						C.onToggleExtra(id, wanted == true)
					end,
				}),
				ui.label({
					text = short,
					fontSize = tokens.font.small,
					color = if isActive then theme.accent() else theme.text(),
					maxWidth = T.extraIdW,
					maxLines = 1,
				}),
				ui.spacer({ flexGrow = 1 }),
				chip(C, group, if isActive then "accent" else nil, T.groupChipW),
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
			keyPrefix = "nv:extras",
			prevKey = "nv:extras:prev",
			nextKey = "nv:extras:next",
			labelNodeKey = "nv:extras:page",
			pagerKey = "nv:extras:pager",
			onPage = function(pageNumber: number)
				local target = firstRowIndex(pageNumber)
				if target ~= nil then C.onStep(target - (picker.index or 1)) end
			end,
		})
	end

	table.insert(body, ui.column({ key = "nv:extras-list", width = width, height = contentH, gap = tokens.space.xxs, align = "start" }, listChildren))
	if pagerRow ~= nil then table.insert(body, pagerRow) end
	table.insert(body, ui.row({ key = "nv:extras:hint", width = width, height = hintH, align = "center" }, {
		ui.label({
			text = C.tr("nvim.extras.hint"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = width,
			maxLines = 1,
		}),
	}))
	return ui.column({ key = "nv:extras", width = width, height = listH, gap = tokens.space.sm, align = "start" }, body)
end

return M
