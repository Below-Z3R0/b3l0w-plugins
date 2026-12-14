--!strict
-- Editor de estructuras de Umbriel (B3a): cabecera con volver, raiz activa,
-- contador y guardar; tres columnas: raices, items y formulario del item.
--
-- Modulo sin host: `ui`, `theme`, `tokens`, `layout`, el traductor y el modulo
-- puro de estructuras llegan en `C`. No escribe nada: cada accion delega en
-- `C.onSave`/`C.onDelete`/`C.onField`, y el service es el unico que llama al
-- backend. Los campos del formulario salen del schema, no de una lista fija.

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
	local width = maxWidth or (tokens.umbriel.badgeW + tokens.space.xxl)
	return ui.row({
		height = tokens.layout.chipH,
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
			key = "st:retry",
			text = C.tr("umbriel.structure.retry"),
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

-- Trial de outputs: solo cuenta si la ventana es de ESTA raiz (`output`).
local function trialOf(C: any): any?
	local trial = C.trial
	if type(trial) ~= "table" then return nil end
	local root = C.rootInfo
	if type(root) ~= "table" or trial.root ~= root.id then return nil end
	return trial
end

-- Banner del trial: contador de segundos, Keep y Go back. Vive arriba de la
-- columna del formulario y su alto se descuenta del formulario, asi no tapa
-- Guardar ni Borrar (que estan en la cabecera y en la lista).
local function trialBanner(C: any, trial: any): any
	local tokens = C.tokens
	local theme = C.theme
	local S = tokens.structure
	local width = C.layout.structureFormW()
	local labelW = width - S.padH * 2 - tokens.space.xxl - tokens.font.label - S.gap * 3
	if labelW < 0 then labelW = 0 end
	return ui.row({
		key = "st:trial",
		width = width,
		height = S.trialH,
		paddingH = S.padH,
		gap = S.gap,
		align = "center",
		fill = theme.alpha("surface_container_high", 0.7),
		radius = tokens.radius.sm,
		border = theme.alpha(theme.warnRole(), 0.4),
		borderWidth = 1,
	}, {
		ui.glyph({ name = "alert-triangle", size = tokens.font.label, color = theme.warn() }),
		ui.label({
			text = C.tr("umbriel.structure.trial.label", { seconds = tostring(tonumber(trial.seconds) or 0) }),
			fontSize = tokens.font.small,
			color = theme.text(),
			maxWidth = labelW,
			maxLines = 1,
		}),
		ui.spacer({ flexGrow = 1 }),
		ui.button({
			key = "st:trial-keep",
			text = C.tr("umbriel.structure.trial.keep"),
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onTrialKeep() end,
		}),
		ui.button({
			key = "st:trial-revert",
			text = C.tr("umbriel.structure.trial.revert"),
			controlSize = "sm",
			variant = "ghost",
			onClick = function() C.onTrialRevert() end,
		}),
	})
end

-- Pedido de descarte: cambiar de raiz o de item tira el borrador, asi que se
-- confirma antes. `Cancelar` no toca nada y el borrador sigue en pantalla.
local function discardView(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local width = C.layout.innerW()
	return ui.column({
		key = "st:discard-view",
		width = width,
		height = C.layout.bodyH(),
		gap = tokens.space.sm,
		align = "center",
		justify = "center",
	}, {
		ui.glyph({ name = "alert-triangle", size = tokens.layout.iconSize, color = theme.warn() }),
		ui.label({
			text = C.tr("umbriel.structure.discard.title"),
			fontSize = tokens.font.label,
			fontWeight = "bold",
			color = theme.text(),
			maxWidth = width,
			maxLines = 2,
			textAlign = "center",
		}),
		ui.label({
			text = C.tr("umbriel.structure.discard.desc"),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = width,
			maxLines = 3,
			textAlign = "center",
		}),
		ui.row({ gap = tokens.space.sm, align = "center" }, {
			ui.button({
				key = "st:discard-cancel",
				text = C.tr("umbriel.structure.discard.cancel"),
				controlSize = "sm",
				variant = "secondary",
				onClick = function() C.onCancelDiscard() end,
			}),
			ui.button({
				key = "st:discard",
				text = C.tr("umbriel.structure.discard.confirm"),
				controlSize = "sm",
				variant = "ghost",
				onClick = function() C.onDiscard() end,
			}),
		}),
	})
end

-- Cabecera: volver a Umbriel, titulo, raiz activa, contador y guardar. El
-- guardado es explicito: no hay escritura por tecla ni al cambiar de campo.
function M.header(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local count = 0
	local active = C.rootInfo
	local value = C.value
	if type(value) ~= "table" and type(C.data) == "table" then value = C.data.value end
	if type(value) == "table" and active ~= nil then
		count = C.structures.count(value, active)
	end
	local children: { any } = {
		ui.button({
			key = "st:back",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("umbriel.structure.back"),
			onClick = function() C.onBack() end,
		}),
		ui.label({ text = C.tr("umbriel.structure.title"), fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
	}
	if active ~= nil then
		table.insert(children, ui.label({
			text = label(C, active.labelKey, active.id),
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxLines = 1,
		}))
		-- 1 item / N items: el plural no se arma con un sufijo en el codigo.
		local countKey = if count == 1 then "umbriel.structure.countOne" else "umbriel.structure.count"
		table.insert(children, chip(C, C.tr(countKey, { count = tostring(count) }), "accent"))
	end
	table.insert(children, ui.spacer({ flexGrow = 1 }))
	if C.state.dirty then
		table.insert(children, chip(C, C.tr("umbriel.structure.dirty"), "warn"))
	end
	if type(C.errorText) == "string" and C.errorText ~= "" then
		table.insert(children, chip(C, C.errorText, "danger", tokens.umbriel.searchW))
	end
	table.insert(children, ui.button({
		key = "st:save",
		text = C.tr("umbriel.structure.save"),
		controlSize = "sm",
		variant = "secondary",
		enabled = C.state.dirty == true and C.draft ~= nil,
		onClick = function() C.onSave() end,
	}))
	for _, action in ipairs(C.trailing or {}) do table.insert(children, action) end
	return ui.row({ height = C.layout.headerH, gap = tokens.space.sm, align = "center" }, children)
end

local function rootsView(C: any, roots: any): any
	local tokens = C.tokens
	local theme = C.theme
	local S = tokens.structure
	local rows: { any } = {}
	for _, root in ipairs(roots) do
		local selected = C.rootInfo ~= nil and C.rootInfo.id == root.id
		table.insert(rows, ui.row({
			key = "st:root:" .. root.id,
			width = S.rootsW,
			height = S.itemRowH,
			paddingH = tokens.space.sm,
			align = "center",
			fill = if selected then theme.alpha("primary", 0.14) else nil,
			radius = tokens.radius.sm,
			border = if selected then theme.alpha("primary", 0.35) else nil,
			borderWidth = if selected then 1 else nil,
			tooltip = root.id,
			onClick = function() C.onRoot(root.id) end,
		}, {
			ui.label({
				text = label(C, root.labelKey, root.id),
				fontSize = tokens.font.small,
				color = if selected then theme.accent() else theme.text(),
				maxWidth = S.rootsW - tokens.space.sm * 2,
				maxLines = 1,
			}),
		}))
	end
	return ui.column({ width = S.rootsW, height = C.layout.bodyH(), gap = tokens.space.xs, align = "start" }, {
		ui.label({
			text = C.tr("umbriel.structure.roots"),
			fontSize = tokens.font.micro,
			fontWeight = "bold",
			color = theme.muted(),
			height = tokens.umbriel.sidebarHeadH,
			maxLines = 1,
		}),
		rows[1] ~= nil and ui.column({ width = S.rootsW, gap = tokens.space.xxs, align = "start" }, rows) or ui.column({ width = S.rootsW }, {}),
	})
end
local function itemsView(C: any, items: any): any
	local tokens = C.tokens
	local theme = C.theme
	local S = tokens.structure
	local rows: { any } = {}
	for _, entry in ipairs(items) do
		local selected = C.state.key == entry.key
		table.insert(rows, ui.row({
			key = "st:item:" .. entry.key,
			width = S.itemW,
			height = S.itemRowH,
			paddingH = tokens.space.sm,
			align = "center",
			fill = if selected then theme.alpha("surface_container_high", 0.7) else theme.alpha("surface_container", 0.25),
			radius = tokens.radius.sm,
			onClick = function() C.onSelect(entry.key) end,
		}, {
			ui.label({
				text = C.structures.label(C.rootInfo or {}, entry.item, entry.key),
				fontSize = tokens.font.small,
				color = if selected then theme.text() else theme.muted(),
				maxWidth = S.itemW - tokens.space.sm * 2,
				maxLines = 1,
			}),
		}))
	end
	local confirm = C.state.confirm ~= nil and C.state.confirm == C.state.key
	local deleteText = C.tr("umbriel.structure.delete")
	if confirm then deleteText = C.tr("umbriel.structure.deleteConfirm") end
	return ui.column({ width = S.itemW, height = C.layout.bodyH(), gap = S.gap, align = "start" }, {
		ui.button({
			key = "st:add",
			text = C.tr("umbriel.structure.add"),
			width = S.itemW,
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onAdd() end,
		}),
		ui.scroll({ key = "st:items", width = S.itemW, height = C.layout.structureListH(), gap = tokens.space.xxs }, rows),
		ui.button({
			key = "st:delete",
			text = deleteText,
			width = S.itemW,
			controlSize = "sm",
			variant = "ghost",
			enabled = C.state.key ~= nil,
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

local function fieldRow(C: any, field: any, draft: any): any
	local tokens = C.tokens
	local theme = C.theme
	local S = tokens.structure
	local value = C.structures.effective(draft, field)
	local row = {
		key = field.key,
		path = field.path,
		group = field.group,
		type = field.type,
		values = field.values,
		min = field.min,
		max = field.max,
		value = value,
	}
	return ui.row({
		key = "st:field:" .. field.key,
		width = C.layout.structureFormW(),
		height = S.fieldH,
		paddingH = S.padH,
		gap = S.gap,
		align = "center",
	}, {
		ui.column({ width = C.layout.structureFieldLabelW(), align = "start" }, {
			ui.label({
				text = field.path,
				fontSize = tokens.font.small,
				color = theme.text(),
				maxWidth = C.layout.structureFieldLabelW(),
				maxLines = 1,
			}),
		}),
		ui.row({ width = S.controlW, justify = "end", align = "center" }, { C.control(row) }),
	})
end

-- Agrupa los campos por tabla en el orden del schema: `match`, `layout`, etc.
local function groupsOf(fields: any): (any, any)
	local order: { string } = {}
	local buckets: { [string]: { any } } = {}
	for _, field in ipairs(fields) do
		local group = tostring(field.group or "general")
		if buckets[group] == nil then
			buckets[group] = {}
			table.insert(order, group)
		end
		table.insert(buckets[group], field)
	end
	return order, buckets
end

local function formView(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local S = tokens.structure
	local width = C.layout.structureFormW()
	local isMap = C.rootInfo ~= nil and C.rootInfo.kind == "map"
	-- El banner del trial se lleva su alto: el formulario se pagina sobre lo
	-- que queda, asi nada se sale del panel.
	local trial = trialOf(C)
	local formH = C.layout.structureFormH(isMap, trial ~= nil)
	local children: { any } = {}
	if trial ~= nil then table.insert(children, trialBanner(C, trial)) end
	if isMap then
		table.insert(children, ui.row({
			width = width,
			height = S.nameH,
			paddingH = S.padH,
			gap = S.gap,
			align = "center",
		}, {
			ui.label({ text = C.tr("umbriel.structure.name"), fontSize = tokens.font.small, color = theme.muted(), maxWidth = C.layout.structureFieldLabelW(), maxLines = 1 }),
			ui.row({ width = S.controlW, justify = "end", align = "center" }, {
				ui.input({
					key = "st:name",
					width = S.controlW,
					controlSize = "sm",
					fontSize = tokens.font.small,
					value = C.state.name,
					submitOnEnter = false,
					onChange = function(text: any) C.onName(tostring(text or "")) end,
				}),
			}),
		}))
	end
	if C.draft == nil then
		table.insert(children, ui.column({ width = width, height = formH, gap = tokens.space.sm, align = "center", justify = "center" }, {
			ui.label({ text = C.tr("umbriel.structure.empty"), fontSize = tokens.font.small, color = theme.muted(), maxWidth = width, maxLines = 2, textAlign = "center" }),
		}))
		return ui.column({ width = width, height = C.layout.bodyH(), gap = S.gap, align = "start" }, children)
	end
	-- Filas aplanadas (grupo/campo) y paginadas por alto: dentro de un
	-- `ui.scroll` el host no reparte anchos y recorta la columna del control.
	local entries: { any } = {}
	local order, buckets = groupsOf(C.fields or {})
	for _, group in ipairs(order) do
		table.insert(entries, { kind = "group", name = group })
		for _, field in ipairs(buckets[group]) do
			table.insert(entries, { kind = "field", field = field })
		end
	end
	local pagerH = tokens.umbriel.pagerH
	local stride = S.fieldH + 2
	local perPage = math.floor((formH - pagerH) / stride)
	if perPage < 1 then perPage = 1 end
	local pages = math.max(1, math.ceil(#entries / perPage))
	local pageNumber = tonumber(C.state.fieldPage) or 1
	if pageNumber < 1 then pageNumber = 1 end
	if pageNumber > pages then pageNumber = pages end
	local first = (pageNumber - 1) * perPage + 1
	local last = math.min(#entries, first + perPage - 1)
	local rows: { any } = {}
	for index = first, last do
		local entry = entries[index]
		if entry.kind == "group" then
			table.insert(rows, ui.row({
				key = "st:group:" .. entry.name,
				width = width,
				height = S.groupH,
				paddingH = S.padH,
				align = "center",
			}, {
				ui.label({
					text = label(C, C.structures.groupLabelKey(entry.name), entry.name),
					fontSize = tokens.font.micro,
					fontWeight = "bold",
					color = theme.muted(),
					width = width - S.padH * 2,
					maxWidth = width - S.padH * 2,
					maxLines = 1,
				}),
			}))
		else
			table.insert(rows, fieldRow(C, entry.field, C.draft))
		end
	end
	table.insert(children, ui.column({ key = "st:form:" .. tostring(C.rootInfo and C.rootInfo.id or ""), width = width, height = formH - pagerH, gap = tokens.space.xxs, align = "start" }, rows))
	table.insert(children, ui.row({
		width = width,
		height = pagerH,
		align = "center",
		justify = "space_between",
	}, {
		ui.button({
			key = "st:field-prev",
			glyph = "chevron-left",
			controlSize = "sm",
			variant = "ghost",
			enabled = pageNumber > 1,
			tooltip = C.tr("umbriel.structure.page.prev"),
			onClick = function() C.onFieldPage(-1) end,
		}),
		ui.label({
			text = C.tr("umbriel.structure.page.label", { page = tostring(pageNumber), pages = tostring(pages) }),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxLines = 1,
		}),
		ui.button({
			key = "st:field-next",
			glyph = "chevron-right",
			controlSize = "sm",
			variant = "ghost",
			enabled = pageNumber < pages,
			tooltip = C.tr("umbriel.structure.page.next"),
			onClick = function() C.onFieldPage(1) end,
		}),
	}))
	return ui.column({ width = width, height = C.layout.bodyH(), gap = S.gap, align = "start" }, children)
end

-- Cuerpo: raices + items + formulario, o el estado (cargando/error).
function M.body(C: any): any
	local tokens = C.tokens
	local data = C.data
	-- Pedido de descarte pendiente: reemplaza el cuerpo hasta que el usuario
	-- elija (Cancelar conserva el borrador).
	if type(C.state) == "table" and type(C.state.pending) == "table" then
		return discardView(C)
	end
	if type(data) ~= "table" or data.status == "loading" then
		return stateView(C, C.tr("umbriel.structure.loading"), C.tr("umbriel.structure.loadingDesc"))
	end
	if data.status == "error" then
		return stateView(C, C.tr("umbriel.structure.error.title"), tostring(data.message or ""), true)
	end
	local roots = C.roots or {}
	if #roots == 0 then
		return stateView(C, C.tr("umbriel.structure.error.schema"), C.tr("umbriel.structure.error.schemaDesc"))
	end
	local items: { any } = {}
	local value = C.value
	if type(value) ~= "table" then value = data.value end
	if type(value) == "table" and C.rootInfo ~= nil then
		items = C.structures.items(value, C.rootInfo)
	end
	return ui.row({ width = C.layout.innerW(), height = C.layout.bodyH(), gap = tokens.structure.gap, align = "start", justify = "start" }, {
		rootsView(C, roots),
		itemsView(C, items),
		formView(C),
	})
end

return M
