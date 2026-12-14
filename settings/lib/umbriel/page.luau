--!strict
-- Pagina de Umbriel: cabecera (volver, título, contador, búsqueda, filtro),
-- barra lateral por dominio y lista de escalares con su control, badge de
-- origen y reset.
--
-- Módulo sin host: `ui`, `theme`, `tokens`, `layout` y el traductor llegan en
-- `C` (lo arma `lib/screen.luau`). No escribe ni lanza nada: cada control
-- delega en `C.onSet`/`C.onReset`, que publican un pedido al service.

local M = {}

local function domainLabel(C: any, id: string): string
	local label = C.tr(C.labelKey(id))
	-- `tr` devuelve la clave cuando no hay traducción: en ese caso se muestra
	-- el id del dominio, que es dato del schema y no un literal del código.
	if label == nil or label == "" or label == C.labelKey(id) then return id end
	return label
end

local function badge(C: any, text: string, tone: string?): any
	local tokens = C.tokens
	local theme = C.theme
	local color = theme.muted()
	if tone == "danger" then color = theme.danger()
	elseif tone == "accent" then color = theme.accent() end
	local width = tokens.umbriel.badgeW
	return ui.row({
		width = width,
		height = tokens.umbriel.rowH - tokens.space.lg,
		paddingH = tokens.space.sm,
		align = "center",
		justify = "center",
		fill = theme.alpha("surface_container_high", 0.55),
		radius = tokens.radius.pill,
		tooltip = text,
	}, {
		ui.label({ text = text, fontSize = tokens.font.micro, color = color, maxWidth = width - tokens.space.sm * 2, maxLines = 1 }),
	})
end

-- Cabecera de la página. Reemplaza a la cabecera de la home: el host no tiene
-- dos barras, así que la búsqueda y el filtro viven acá.
function M.header(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local state = C.state
	local total = 0
	if type(C.data) == "table" and type(C.data.total) == "number" then total = C.data.total end
	local filters: { any } = {}
	for _, mode in ipairs(C.modes) do
		table.insert(filters, ui.button({
			key = "umb:filter:" .. mode,
			text = C.tr("umbriel.filter." .. mode),
			controlSize = "sm",
			variant = "ghost",
			selected = state.filter == mode,
			onClick = function() C.onFilter(mode) end,
		}))
	end
	local children: { any } = {
		ui.button({
			key = "umb:back",
			glyph = "arrow-left",
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("umbriel.back"),
			onClick = function() C.onBack() end,
		}),
		ui.label({ text = C.tr("umbriel.title"), fontSize = tokens.font.title, fontWeight = "bold", color = theme.text(), maxLines = 1 }),
		badge(C, C.tr("umbriel.count", { count = tostring(total) }), "muted"),
		ui.spacer({ flexGrow = 1 }),
		ui.input({
			key = "umb:search",
			width = tokens.umbriel.searchW,
			controlSize = "sm",
			fontSize = tokens.font.small,
			value = state.query,
			placeholder = C.tr("umbriel.search"),
			onChange = function(text: any) C.onSearch(tostring(text or ""), false) end,
			onSubmit = function(text: any) C.onSearch(tostring(text or ""), true) end,
		}),
		ui.row({ gap = tokens.space.xs, align = "center" }, filters),
	}
	for _, action in ipairs(C.trailing or {}) do table.insert(children, action) end
	return ui.row({ height = C.layout.headerH, gap = tokens.space.sm, align = "center" }, children)
end

-- Estado vacío / cargando / error. Comparte alto con el cuerpo para que el pie
-- no se mueva entre estados.
local function stateView(C: any, title: string, desc: string?, retry: boolean?): any
	local tokens = C.tokens
	local theme = C.theme
	local children: { any } = {
		ui.glyph({ name = "alert-circle", size = tokens.layout.iconSize, color = theme.muted() }),
		ui.label({ text = title, fontSize = tokens.font.label, fontWeight = "bold", color = theme.text(), maxWidth = C.layout.umbrielContentW(), maxLines = 2, textAlign = "center" }),
	}
	if desc ~= nil and desc ~= "" then
		table.insert(children, ui.label({
			text = desc,
			fontSize = tokens.font.small,
			color = theme.muted(),
			maxWidth = C.layout.umbrielContentW(),
			maxLines = 3,
			textAlign = "center",
		}))
	end
	if retry then
		table.insert(children, ui.button({
			key = "umb:retry",
			text = C.tr("umbriel.error.retry"),
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onRetry() end,
		}))
	end
	return ui.column({
		width = C.layout.umbrielContentW(),
		height = C.layout.bodyH(),
		gap = tokens.space.sm,
		align = "center",
		justify = "center",
	}, children)
end

local function sidebar(C: any, view: any, active: string?): any
	local tokens = C.tokens
	local theme = C.theme
	local U = tokens.umbriel
	local rows: { any } = {}
	for _, domain in ipairs(view.order) do
		local bucket = view.domains[domain]
		local selected = domain == active
		table.insert(rows, ui.row({
			key = "umb:domain:" .. domain,
			width = U.sidebarW,
			height = U.sidebarRowH,
			paddingH = tokens.space.sm,
			gap = tokens.space.xs,
			align = "center",
			fill = if selected then theme.alpha("primary", 0.14) else nil,
			radius = tokens.radius.sm,
			border = if selected then theme.alpha("primary", 0.35) else nil,
			borderWidth = if selected then 1 else nil,
			tooltip = domain,
			onClick = function() C.onDomain(domain) end,
		}, {
			ui.label({
				text = domainLabel(C, domain),
				fontSize = tokens.font.small,
				color = if selected then theme.accent() else theme.text(),
				maxWidth = U.sidebarW - tokens.space.sm * 2 - tokens.space.xxl,
				maxLines = 1,
			}),
			ui.spacer({ flexGrow = 1 }),
			ui.label({
				text = tostring(bucket.count),
				fontSize = tokens.font.micro,
				color = theme.muted(),
				maxLines = 1,
				textAlign = "end",
			}),
		}))
	end
	local listH = C.layout.bodyH() - U.sidebarHeadH - tokens.space.sm
	return ui.column({ width = U.sidebarW, height = C.layout.bodyH(), gap = tokens.space.sm, align = "start" }, {
		ui.label({
			text = C.tr("umbriel.domains.title"),
			fontSize = tokens.font.micro,
			fontWeight = "bold",
			color = theme.muted(),
			height = U.sidebarHeadH,
			maxLines = 1,
		}),
		ui.scroll({ key = "umb:domains", width = U.sidebarW, height = listH, gap = tokens.space.xxs }, rows),
	})
end

-- Fila de un escalar: clave, badge de origen, control y reset. Todas las
-- columnas llevan ancho explícito: en una fila con `width` fija el host no
-- reparte con `flexGrow` y un spacer empuja lo de atrás fuera del clip.
local function scalarRow(C: any, row: any): any
	local tokens = C.tokens
	local theme = C.theme
	local U = tokens.umbriel
	local badgeSlot: any
	if row.orphan then
		badgeSlot = badge(C, C.tr("umbriel.badge.orphan"), "danger")
	elseif row.template then
		badgeSlot = badge(C, C.tr("umbriel.badge.template"), "muted")
	elseif row.source ~= "default" then
		badgeSlot = badge(C, row.source, "accent")
	else
		badgeSlot = ui.row({ width = U.badgeW }, {})
	end
	local resetSlot: any = ui.row({ width = U.resetW }, {})
	if row.default ~= nil and not row.template then
		resetSlot = ui.button({
			key = "umb:reset:" .. row.key,
			glyph = "refresh",
			width = U.resetW,
			controlSize = "sm",
			variant = "ghost",
			tooltip = C.tr("umbriel.reset"),
			onClick = function() C.onReset(row) end,
		})
	end
	-- Una plantilla de estructura se abre en el editor de B3a; el resto de las
	-- filas sigue con su control escalar de B2.
	local controlSlot: any = C.control(row)
	if row.template and type(C.onStructure) == "function" then
		controlSlot = ui.button({
			key = "umb:open:" .. row.key,
			text = C.tr("umbriel.structure.open"),
			controlSize = "sm",
			variant = "secondary",
			onClick = function() C.onStructure(row.key) end,
		})
	end
	return ui.row({
		key = "umb:row:" .. row.key,
		width = C.layout.umbrielContentW(),
		height = U.rowH,
		paddingH = U.rowPadH,
		gap = U.colGap,
		align = "center",
		radius = tokens.radius.sm,
		fill = if row.template then theme.alpha("surface_container", 0.25) else nil,
	}, {
		-- Columna de ancho fijo para la clave (mismo patrón que la tarjeta de la
		-- home): `ui.label` solo no reserva ancho.
		ui.column({ width = C.layout.umbrielKeyW(), gap = tokens.space.hairline, align = "start" }, {
			ui.label({
				text = row.key,
				fontSize = tokens.font.small,
				color = if row.template then theme.muted() else theme.text(),
				maxWidth = C.layout.umbrielKeyW(),
				maxLines = 1,
			}),
		}),
		badgeSlot,
		ui.row({ width = U.controlW, justify = "end", align = "center" }, { controlSlot }),
		resetSlot,
	})
end

local function filtersRow(C: any, view: any): any
	local tokens = C.tokens
	local theme = C.theme
	return ui.row({ width = C.layout.umbrielContentW(), height = tokens.umbriel.filterH, gap = tokens.space.sm, align = "center" }, {
		ui.label({
			text = C.tr("umbriel.rows", { shown = tostring(view.total), total = tostring(C.data and C.data.total or view.total) }),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxLines = 1,
		}),
	})
end

-- Cuerpo: barra lateral + lista, o el estado (cargando/error/vacío).
function M.body(C: any): any
	local tokens = C.tokens
	local theme = C.theme
	local data = C.data
	local status = "loading"
	if type(data) == "table" and type(data.status) == "string" then status = data.status end
	if status == "loading" then
		return stateView(C, C.tr("umbriel.loading.title"), C.tr("umbriel.loading.desc"))
	end
	if status == "error" then
		local message = tostring(data and data.message or "")
		return stateView(C, C.tr("umbriel.error.title"), message, true)
	end
	local view = C.view
	if type(view) ~= "table" or view.total == 0 then
		return stateView(C, C.tr("umbriel.empty.title"), C.tr("umbriel.empty.desc"))
	end
	local active = C.state.domain
	if active == nil or view.domains[active] == nil then active = view.order[1] end
	local bucket = view.domains[active]
	local errorText = C.errorText
	local errorH = 0
	if type(errorText) == "string" and errorText ~= "" then errorH = tokens.umbriel.errorH end
	local total = 0
	if bucket ~= nil then total = #bucket.rows end
	local perPage = C.layout.umbrielRowsPerPage(errorH)
	local pages = math.max(1, math.ceil(total / perPage))
	local pageNumber = tonumber(C.state.page) or 1
	if pageNumber < 1 then pageNumber = 1 end
	if pageNumber > pages then pageNumber = pages end
	local first = (pageNumber - 1) * perPage + 1
	local last = math.min(total, first + perPage - 1)
	local rows: { any } = {}
	if bucket ~= nil then
		for index = first, last do
			local row = bucket.rows[index]
			if row ~= nil then table.insert(rows, scalarRow(C, row)) end
		end
	end
	local contentChildren: { any } = { filtersRow(C, view) }
	if errorH > 0 then
		table.insert(contentChildren, ui.row({
			width = C.layout.umbrielContentW(),
			height = errorH,
			paddingH = tokens.space.sm,
			gap = tokens.space.sm,
			align = "center",
			fill = theme.alpha("error", 0.16),
			radius = tokens.radius.sm,
		}, {
			ui.glyph({ name = "alert-triangle", size = tokens.font.label, color = theme.danger() }),
			ui.label({
				text = errorText,
				fontSize = tokens.font.small,
				color = theme.danger(),
				maxWidth = C.layout.umbrielContentW() - tokens.space.xxl,
				maxLines = 1,
			}),
		}))
	end
	-- Lista paginada: las filas van en una columna (no en un scroll) para que
	-- las columnas de cada fila queden alineadas.
	table.insert(contentChildren, ui.column({
		key = "umb:list:" .. active,
		width = C.layout.umbrielContentW(),
		height = C.layout.umbrielListH(errorH),
		gap = tokens.umbriel.colGap,
		align = "stretch",
	}, rows))
	table.insert(contentChildren, ui.row({
		width = C.layout.umbrielContentW(),
		height = tokens.umbriel.pagerH,
		align = "center",
		justify = "space_between",
	}, {
		ui.button({
			key = "umb:prev",
			glyph = "chevron-left",
			controlSize = "sm",
			variant = "ghost",
			enabled = pageNumber > 1,
			tooltip = C.tr("umbriel.page.prev"),
			onClick = function() C.onPage(-1) end,
		}),
		ui.label({
			text = C.tr("umbriel.page.label", { page = tostring(pageNumber), pages = tostring(pages) }),
			fontSize = tokens.font.micro,
			color = theme.muted(),
			maxLines = 1,
		}),
		ui.button({
			key = "umb:next",
			glyph = "chevron-right",
			controlSize = "sm",
			variant = "ghost",
			enabled = pageNumber < pages,
			tooltip = C.tr("umbriel.page.next"),
			onClick = function() C.onPage(1) end,
		}),
	}))
	local content = ui.column({
		width = C.layout.umbrielContentW(),
		height = C.layout.bodyH(),
		gap = tokens.space.sm,
		align = "start",
	}, contentChildren)
	return ui.row({ width = C.layout.innerW(), height = C.layout.bodyH(), gap = tokens.layout.gap, align = "start", justify = "start" }, {
		sidebar(C, view, active),
		content,
	})
end

return M
