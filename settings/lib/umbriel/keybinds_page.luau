--!strict
-- Pagina de atajos de Umbriel (B4): pestañas Keybinds / Global shortcuts,
-- lista agrupada, formulario de texto y guardado explicito.
--
-- Modulo sin host: `ui`, `theme`, `tokens`, `layout`, el traductor y el modulo
-- puro `keybinds` llegan en `C`. No escribe nada: cada accion delega en los
-- callbacks de `C`, y el service es el unico que habla con el backend.
--
-- B4 usa inputs de texto a proposito: la captura fisica de teclas y el picker
-- de acciones con busqueda son B4b/B4c.

local M = {}

local function label(C: any, key: string, fallback: string): string
	local text = C.tr(key)
	if text == nil or text == "" or text == key then return fallback end
	return text
end

local function chip(C: any, text: string, tone: string?, maxWidth: number?): any
	local tokens = C.tokens
	local theme = C.theme
	local color = theme.muted()
	if tone == "warn" then color = theme.warn()
	elseif tone == "danger" then color = theme.danger()
	elseif tone == "accent" then color = theme.accent() end
	local width = maxWidth or tokens.keybinds.labelW
	return ui.row({
		height = tokens.keybinds.chipH,
		paddingH = tokens.space.sm,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.6),
		radius = tokens.radius.pill,
		tooltip = text,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = color, maxWidth = width, maxLines = 1 }),
	})
end

local function stateView(C: any, title: string, desc: string?, retry: boolean?): any
	local tokens = C.tokens
	local theme = C.theme
	local width = C.layout.innerW()
	local children: { any } = {
		ui.glyph({ name = "alert-circle", size = tokens.layout.iconSize, color = theme.muted() }),
		ui.label({ text = title, fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxWidth = width, maxLines = 2, textAlign = "center" }),
	}
	if desc ~= nil and desc ~= "" then
		table.insert(children, ui.label({
			text = desc,
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = width,
			maxLines = 3,
			textAlign = "center",
		}))
	end
	if retry then
		table.insert(children, ui.button({
			key = "kb:retry",
			text = C.tr("umbriel.keybinds.retry"),
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onRetry() end,
		}))
	end
	return ui.column({
		width = width,
		height = C.layout.bodyH(),
		gap = tokens.space.sm,
		align = "center",
		justify = "center",
	}, children)
end

-- Cabecera: volver a Umbriel, titulo, contador, avisos y guardar. El guardado
-- es explicito: no hay escritura por tecla ni al cambiar de campo.
function M.header(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local children: { any } = {
		ui.button({
			key = "kb:back",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("umbriel.keybinds.back"),
			onClick = function() C.onBack() end,
		}),
		ui.label({ text = C.tr("umbriel.keybinds.title"), fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	local count = 0
	local countKey = "umbriel.keybinds.countOne"
	if C.mode == "global" then
		count = C.keybinds.globalCount(C.gdoc)
		countKey = "umbriel.keybinds.countOne"
		if count ~= 1 then countKey = "umbriel.keybinds.count" end
	else
		count = C.keybinds.count(C.doc)
		countKey = "umbriel.keybinds.countOne"
		if count ~= 1 then countKey = "umbriel.keybinds.count" end
	end
	table.insert(children, chip(C, C.tr(countKey, { count = tostring(count) }), "accent"))
	table.insert(children, ui.spacer({ flexGrow = 1 }))
	if C.state.dirty then
		table.insert(children, chip(C, C.tr("umbriel.keybinds.dirty"), "warn"))
	end
	if type(C.errorText) == "string" and C.errorText ~= "" then
		table.insert(children, chip(C, C.errorText, "danger", tokens.umbriel.searchW))
	end
	table.insert(children, ui.button({
		key = "kb:save",
		text = C.tr("umbriel.keybinds.save"),
		controlSize = "sm",
		variant = "secondary",
		enabled = C.state.dirty == true and C.draft ~= nil,
		onClick = function() C.onSave() end,
	}))
	for _, action in ipairs(C.trailing or {}) do table.insert(children, action) end
	return ui.row({ height = C.layout.headerH, gap = tokens.space.sm, align = "center" }, children)
end

-- Pestañas: Keybinds y Global shortcuts. La activa lleva fill y borde.
local function tabsView(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local K = tokens.keybinds
	local function tab(key: string, text: string): any
		local active = C.mode == key
		return ui.row({
			key = "kb:tab:" .. key,
			width = K.labelW,
			height = K.tabsH,
			align = "center",
			justify = "center",
			fill = if active then theme.alpha("primary", 0.14) else nil,
			radius = tokens.radius.sm,
			border = if active then theme.alpha("primary", 0.35) else nil,
			borderWidth = if active then 1 else nil,
			onClick = function() C.onTab(key) end,
		}, {
			ui.label({
				text = text,
				fontSize = tokens.font.small,
				color = if active then theme.accent() else theme.muted(),
				maxWidth = K.labelW,
				maxLines = 1,
				textAlign = "center",
			}),
		})
	end
	return ui.row({ key = "kb:tabs", height = K.tabsH, gap = tokens.space.sm, align = "center" }, {
		tab("keybinds", C.tr("umbriel.keybinds.tab.keybinds")),
		tab("global", C.tr("umbriel.keybinds.tab.global")),
	})
end

-- ── lista ──────────────────────────────────────────────────────────────────

local function listRow(C: any, key: string, title: string, detail: string, selected: boolean): any
	local tokens = C.tokens
	local theme = C.theme
	local K = tokens.keybinds
	local textW = K.listW - K.padH * 2
	-- Dos columnas: chord/par a la izquierda, accion/chord a la derecha. El
	-- ancho se calcula: el host no reparte anchos entre hijos de un scroll.
	local titleW = math.floor(textW * 0.44)
	local detailW = textW - titleW - tokens.space.sm
	return ui.row({
		key = key,
		width = K.listW,
		height = K.rowH,
		paddingH = K.padH,
		gap = tokens.space.sm,
		align = "center",
		fill = if selected then theme.alpha("surface_container_high", 0.7) else theme.alpha("surface_container", 0.25),
		radius = tokens.radius.sm,
		tooltip = title .. " · " .. detail,
		onClick = function() C.onSelect(key) end,
	}, {
		ui.label({
			text = title,
			fontSize = tokens.font.small,
			color = if selected then theme.text() else theme.muted(),
			maxWidth = titleW,
			maxLines = 1,
		}),
		ui.label({
			text = detail,
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = detailW,
			maxLines = 1,
		}),
	})
end

local function groupHead(C: any, text: string): any
	local tokens = C.tokens
	local theme = C.theme
	local K = tokens.keybinds
	return ui.row({ key = "kb:group:" .. text, width = K.listW, height = K.groupH, paddingH = K.padH, align = "center" }, {
		ui.label({
			text = text,
			fontSize = tokens.font.micro,
			fontWeight = "bold",
			color = theme.dim(),
			width = K.listW - K.padH * 2,
			maxWidth = K.listW - K.padH * 2,
			maxLines = 1,
		}),
	})
end

local function keybindRows(C: any): { any }
	local rows: { any } = {}
	for _, group in ipairs(C.groups) do
		local name = group.name
		local text = name
		if C.keybinds.isDefaultSubmap(name) then text = C.tr("umbriel.keybinds.submapDefault") end
		table.insert(rows, groupHead(C, text))
		for _, entry in ipairs(group.entries) do
			table.insert(rows, listRow(C, "kb:row:" .. entry.chord, entry.chord, entry.action, C.state.selected == entry.chord))
		end
	end
	return rows
end

local function globalRows(C: any): { any }
	local rows: { any } = {}
	for _, group in ipairs(C.globalGroups) do
		table.insert(rows, groupHead(C, group.app))
		for _, entry in ipairs(group.entries) do
			local key = entry.app .. "." .. entry.id
			table.insert(rows, listRow(C, "kb:grow:" .. key, key, entry.chord, C.state.globalKey == key))
		end
	end
	return rows
end

local function listView(C: any): any
	local tokens = C.tokens
	local K = tokens.keybinds
	local rows = keybindRows(C)
	if C.mode == "global" then rows = globalRows(C) end
	local confirm = C.state.confirm == true
	local deleteText = C.tr("umbriel.keybinds.delete")
	if confirm then deleteText = C.tr("umbriel.keybinds.deleteConfirm") end
	local empty: any = nil
	if #rows == 0 then
		empty = ui.label({
			text = C.tr("umbriel.keybinds.empty"),
			fontSize = tokens.font.small,
			color = C.theme.muted(),
			maxWidth = K.listW - K.padH * 2,
			maxLines = 3,
		})
	end
	local scrollChildren = rows
	if empty ~= nil then scrollChildren = { empty } end
	return ui.column({ width = K.listW, height = C.layout.bodyH() - K.tabsH - K.gap, gap = K.gap, align = "start" }, {
		ui.label({
			text = C.tr("umbriel.keybinds.list"),
			fontSize = tokens.font.micro,
			fontWeight = "bold",
			color = C.theme.muted(),
			height = K.headH,
			maxLines = 1,
		}),
		ui.scroll({ key = "kb:list", width = K.listW, height = C.layout.keybindsListH(), gap = tokens.space.xxs }, scrollChildren),
		ui.button({
			key = "kb:add",
			text = C.tr("umbriel.keybinds.add"),
			width = K.listW,
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onAdd() end,
		}),
		ui.button({
			key = "kb:delete",
			text = deleteText,
			width = K.listW,
			controlSize = "sm",
			variant = "ghost",
			enabled = C.state.selected ~= nil or C.state.globalKey ~= nil,
			onClick = function()
				if confirm then
					C.onDelete()
				else
					C.onDeleteOnce()
				end
			end,
		}),
	})
end

-- ── formulario ─────────────────────────────────────────────────────────────

local function fieldRow(C: any, key: string, text: string, control: any): any
	local tokens = C.tokens
	local theme = C.theme
	local K = tokens.keybinds
	return ui.row({
		key = "kb:field:" .. key,
		width = C.layout.keybindsFormW(),
		height = K.formRowH,
		paddingH = K.padH,
		gap = K.gap,
		align = "center",
	}, {
		ui.label({
			text = text,
			fontSize = tokens.font.small,
			color = theme.text(),
			maxWidth = K.labelW,
			maxLines = 1,
		}),
		ui.spacer({ flexGrow = 1 }),
		ui.row({ width = K.controlW, justify = "end", align = "center" }, { control }),
	})
end

local function input(C: any, key: string, value: string, onChange: (any) -> (), submitOnEnter: boolean?): any
	local tokens = C.tokens
	local K = tokens.keybinds
	return ui.input({
		key = "kb:input:" .. key,
		width = K.controlW,
		controlSize = "sm",
		fontSize = tokens.font.small,
		value = value,
		submitOnEnter = submitOnEnter == true,
		onChange = function(text: any) onChange(tostring(text or "")) end,
		onSubmit = function(text: any) onChange(tostring(text or "")) end,
	})
end

-- ── captura fisica del chord (B4b) ─────────────────────────────────────────
-- El boton Capturar arma la espera y el boton Cancelar la desarma: el host
-- entrega la pulsacion por `onKey` (screen.onKey) y ahi se normaliza. Escape
-- NO llega por `capture_keys` (el host lo reserva para cerrar el panel), asi
-- que el boton sigue siendo la salida visible; el camino de Escape en el
-- shell queda para cuando el host lo entregue.
--
-- Mientras se captura, el input se deshabilita y muestra el texto del estado:
-- el chord que se va a guardar es el que llego del teclado, no lo que quede
-- tipeado en el campo.

local function capturing(C: any, target: string): boolean
	return C.capturing == true and C.captureTarget == target
end

-- Estado de la captura: debajo del campo, para que se lea aunque el input
-- deshabilitado recorte su placeholder.
local function captureHint(C: any): any
	local tokens = C.tokens
	local K = tokens.keybinds
	return ui.row({ key = "kb:capture-state", width = K.controlW, paddingH = K.padH, align = "center" }, {
		ui.label({
			text = C.tr("umbriel.keybinds.capturing"),
			fontSize = tokens.font.micro,
			color = C.theme.accent(),
			maxWidth = K.controlW - K.padH * 2,
			maxLines = 1,
		}),
	})
end

-- Fila del chord: input + boton Capturar/Cancelar. El ancho del input sale
-- del control y del boton, nunca de un literal.
local function chordRow(C: any, fieldKey: string, fieldLabel: string, target: string, value: string, onChange: (string) -> ()): any
	local tokens = C.tokens
	local K = tokens.keybinds
	local active = capturing(C, target)
	local inputW = K.controlW - K.captureW - tokens.space.sm
	if inputW < 0 then inputW = 0 end
	local field = ui.input({
		key = "kb:input:" .. fieldKey,
		width = inputW,
		controlSize = "sm",
		fontSize = tokens.font.small,
		value = if active then "" else value,
		placeholder = if active then C.tr("umbriel.keybinds.capturing") else nil,
		enabled = not active,
		submitOnEnter = false,
		onChange = function(text: any)
			if active then return end
			onChange(tostring(text or ""))
		end,
		onSubmit = function(text: any)
			if active then return end
			onChange(tostring(text or ""))
		end,
	})
	local button = ui.button({
		key = "kb:capture:" .. target,
		text = C.tr(if active then "umbriel.keybinds.captureCancel" else "umbriel.keybinds.capture"),
		width = K.captureW,
		controlSize = "sm",
		variant = if active then "primary" else "secondary",
		selected = active,
		onClick = function() C.onCapture(target) end,
	})
	return fieldRow(C, fieldKey, fieldLabel, ui.row({
		width = K.controlW,
		gap = tokens.space.sm,
		align = "center",
		justify = "end",
	}, { field, button }))
end

-- Conflictos: el chord ya esta tomado en el mismo submapa. Se ve arriba del
-- formulario y Guardar no escribe (lo decide el panel antes de publicar).
local function bannerView(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local K = tokens.keybinds
	local width = C.layout.keybindsFormW()
	local inner = width - K.padH * 2 - tokens.font.label - tokens.space.sm * 3
	if inner < 0 then inner = 0 end
	return ui.row({
		key = "kb:conflict",
		width = width,
		height = K.bannerH,
		paddingH = K.padH,
		gap = tokens.space.sm,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.7),
		radius = tokens.radius.sm,
		border = theme.alpha("error", 0.4),
		borderWidth = 1,
	}, {
		ui.glyph({ name = "alert-triangle", size = tokens.font.label, color = theme.danger() }),
		ui.label({
			text = tostring(C.conflict),
			fontSize = tokens.font.small,
			color = theme.text(),
			maxWidth = inner,
			maxLines = 1,
		}),
	})
end

-- Chips de submapa: los que ya existen en el mapa, en orden. Uno nuevo se
-- escribe en el input; el chip solo cambia el submapa del borrador.
local function submapChips(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local K = tokens.keybinds
	local chips: { any } = {}
	for _, name in ipairs(C.submaps) do
		local active = C.keybinds.submapKey(C.draft.submap) == name
		local text = name
		if C.keybinds.isDefaultSubmap(name) then text = C.tr("umbriel.keybinds.submapDefault") end
		table.insert(chips, ui.row({
			key = "kb:submap:" .. name,
			height = K.chipH,
			paddingH = tokens.space.sm,
			align = "center",
			fill = if active then theme.alpha("primary", 0.2) else theme.alpha("surface_container_high", 0.5),
			radius = tokens.radius.pill,
			onClick = function() C.onSubmap(name) end,
		}, {
			ui.label({ text = text, fontSize = tokens.font.micro, color = if active then theme.accent() else theme.muted(), maxWidth = K.labelW, maxLines = 1 }),
		}))
	end
	return ui.row({ key = "kb:submaps", width = C.layout.keybindsFormW(), height = K.chipH, paddingH = K.padH, gap = tokens.space.xs, align = "center" }, chips)
end

local function flagRows(C: any): { any }
	local tokens = C.tokens
	local rows: { any } = {}
	for _, flag in ipairs(C.keybinds.FLAGS) do
		local value = (C.draft.flags or {})[flag.key]
		local control: any
		if flag.kind == "bool" then
			control = ui.toggle({
				key = "kb:toggle:" .. flag.key,
				checked = value == true,
				onChange = function(raw: any)
					local wanted = raw
					if type(raw) == "string" then wanted = raw == "true" end
					C.onFlag(flag.key, wanted == true)
				end,
			})
		elseif flag.kind == "int" then
			local text = ""
			if type(value) == "number" and value > 0 then text = string.format("%.0f", value) end
			control = input(C, "flag:" .. flag.key, text, function(raw: string)
				local number = tonumber(raw)
				C.onFlag(flag.key, number or 0)
			end)
		else
			local text = type(value) == "string" and value or ""
			control = input(C, "flag:" .. flag.key, text, function(raw: string) C.onFlag(flag.key, raw) end)
		end
		table.insert(rows, fieldRow(C, flag.key, label(C, "umbriel.keybinds.flag." .. flag.key, flag.key), control))
	end
	return rows
end

local function keybindForm(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local K = tokens.keybinds
	local width = C.layout.keybindsFormW()
	local children: { any } = {}
	if C.conflict ~= nil then table.insert(children, bannerView(C)) end
	table.insert(children, chordRow(C, "chord", label(C, "umbriel.keybinds.field.chord", "Chord"), "chord", C.draft.chord, function(text: string) C.onChord(text) end))
if capturing(C, "chord") then table.insert(children, captureHint(C)) end
	table.insert(children, fieldRow(C, "action", label(C, "umbriel.keybinds.field.action", "Action"), input(C, "action", C.draft.action, function(text: string) C.onAction(text) end)))
	table.insert(children, fieldRow(C, "submap", label(C, "umbriel.keybinds.field.submap", "Submap"), input(C, "submap", C.draft.submap, function(text: string) C.onSubmap(text) end)))
	table.insert(children, submapChips(C))
	for _, row in ipairs(flagRows(C)) do table.insert(children, row) end
	table.insert(children, ui.column({ width = width, gap = tokens.space.xxs, paddingH = K.padH, align = "start" }, {
		ui.label({
			text = C.tr("umbriel.keybinds.hint"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = width - K.padH * 2,
			maxLines = 2,
		}),
	}))
	return ui.column({
		key = "kb:form",
		width = width,
		height = C.layout.keybindsFormH(C.conflict ~= nil),
		gap = tokens.space.xxs,
		align = "start",
	}, children)
end

local function globalForm(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local K = tokens.keybinds
	local width = C.layout.keybindsFormW()
	local children: { any } = {}
	if C.conflict ~= nil then table.insert(children, bannerView(C)) end
	table.insert(children, fieldRow(C, "app", label(C, "umbriel.keybinds.field.app", "App"), input(C, "app", C.draft.app, function(text: string) C.onGlobalField("app", text) end)))
	table.insert(children, fieldRow(C, "id", label(C, "umbriel.keybinds.field.id", "ID"), input(C, "gid", C.draft.id, function(text: string) C.onGlobalField("id", text) end)))
	table.insert(children, chordRow(C, "gchord", label(C, "umbriel.keybinds.field.chord", "Chord"), "gchord", C.draft.chord, function(text: string) C.onGlobalField("chord", text) end))
if capturing(C, "gchord") then table.insert(children, captureHint(C)) end
	table.insert(children, ui.column({ width = width, gap = tokens.space.xxs, paddingH = K.padH, align = "start" }, {
		ui.label({
			text = C.tr("umbriel.keybinds.globalHint"),
			fontSize = tokens.font.micro,
			color = theme.dim(),
			maxWidth = width - K.padH * 2,
			maxLines = 2,
		}),
	}))
	return ui.column({
		key = "kb:form:global",
		width = width,
		height = C.layout.keybindsFormH(C.conflict ~= nil),
		gap = tokens.space.xxs,
		align = "start",
	}, children)
end

-- Cuerpo: pestañas + lista + formulario, o el estado (cargando/error).
function M.body(C: any): any
	local tokens = C.tokens
	local data = C.data
	if type(data) ~= "table" or data.status == "loading" then
		return stateView(C, C.tr("umbriel.keybinds.loading"), C.tr("umbriel.keybinds.loadingDesc"))
	end
	if data.status == "error" then
		return stateView(C, C.tr("umbriel.keybinds.error.title"), tostring(data.message or ""), true)
	end
	local form = keybindForm(C)
	if C.mode == "global" then form = globalForm(C) end
	return ui.column({ width = C.layout.innerW(), height = C.layout.bodyH(), gap = tokens.keybinds.gap, align = "start" }, {
		tabsView(C),
		ui.row({ width = C.layout.innerW(), height = C.layout.bodyH() - tokens.keybinds.tabsH - tokens.keybinds.gap, gap = tokens.keybinds.gap, align = "start", justify = "start" }, {
			listView(C),
			form,
		}),
	})
end

return M
