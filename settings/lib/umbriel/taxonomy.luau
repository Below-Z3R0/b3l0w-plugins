--!strict
-- Taxonomia de la pagina de Umbriel (P11): categorias, orden de dominios,
-- orden curado de subgrupos y filas de solo lectura.
--
-- Modulo PURO: no toca `ui`, `noctalia` ni el host. Es la tabla de diseno
-- (`docs/plans/p11-umbriel-settings-ia.md`) en codigo: 6 categorias, 16
-- dominios y el orden de los subgrupos de cada dominio.
--
-- Los nombres de los dominios y de las categorias viven en la i18n
-- (`umbriel.domain.*`, `umbriel.category.*`); los de los subgrupos, en
-- `labels.luau`. Aca vive SOLO el orden y la pertenencia.
--
-- Decisiones:
--   * La barra lateral agrupa por categoria; el orden de los dominios no es
--     alfabetico (mixeaba `input` entre las plantillas).
--   * Los subgrupos de un dominio siguen un orden curado (raiz, luego los
--     grupos con nombre); lo que no esta en la tabla va alfabetico al final.
--   * `input.keyboard.*` se ve pero no se escribe: el editor unico es la
--     pagina Teclado (P9a). Dos editores para la misma clave derivan.

local M = {}

-- Categorias de la barra lateral, en orden. `domains` van en el orden de la
-- tabla de diseno; la 6ta agrupa las plantillas de array y lleva bajada.
-- La 6ta lleva su nombre bajo `.label` porque comparte rama con su bajada
-- (`.hint`): en la i18n un nodo no puede ser hoja y tener hijas.
local CATEGORIES: { any } = {
	{
		id = "general",
		labelKey = "umbriel.category.general",
		domains = { "general", "workspaces", "events", "screencast" },
	},
	{
		id = "appearance",
		labelKey = "umbriel.category.appearance",
		domains = { "appearance", "colors", "effects" },
	},
	{
		id = "animation",
		labelKey = "umbriel.category.animation",
		domains = { "animation" },
	},
	{
		id = "input",
		labelKey = "umbriel.category.input",
		domains = { "input" },
	},
	{
		id = "layout",
		labelKey = "umbriel.category.layout",
		domains = { "layout", "overview", "hot_corners" },
	},
	{
		id = "rules",
		labelKey = "umbriel.category.rules.label",
		hintKey = "umbriel.category.rules.hint",
		template = true,
		domains = { "window_rule[]", "scratchpad[]", "workspace[]", "layer_rule[]" },
	},
}

M.CATEGORIES = CATEGORIES

-- Orden curado de subgrupos por dominio. Cada entrada es el camino del
-- subgrupo RELATIVO al dominio ("" = raiz). El subgrupo de una fila es el
-- camino de su padre; por eso `mouse` y `mouse.scroll_factor` son dos
-- grupos distintos.
local GROUP_ORDER: { [string]: { string } } = {
	general = { "" },
	workspaces = { "" },
	events = { "" },
	screencast = { "" },
	appearance = { "", "blur", "shadow", "tab_bar", "title_bar" },
	colors = { "", "border", "tab_bar", "title_bar", "overview" },
	effects = { "" },
	animation = {
		"", "windows_in", "windows_out", "windows_minimize", "windows_move",
		"windows_resize", "windows_drag", "windows_opacity", "workspaces",
		"overview", "border", "layers", "dialogs", "dim_unfocused", "scratchpad",
	},
	input = {
		"", "focus", "cursor", "mouse", "mouse.scroll_factor", "touchpad",
		"touchpad.gestures.three_finger", "touchpad.gestures.four_finger",
		"touchpad.scroll_factor", "touch", "tablet", "drag_edge_scroll",
		"keyboard", "device[]",
	},
	layout = {
		"", "master", "dwindle", "scrolling", "stacking",
		"stacking.drop_zone_actions", "tabs", "struts",
	},
	overview = { "", "spread" },
	hot_corners = { "top_left", "top_right", "bottom_left", "bottom_right" },
	["window_rule[]"] = {
		"", "match", "default_floating_size", "default_floating_size_px",
		"default_position",
	},
	["scratchpad[]"] = {
		"", "layout", "layout.master", "layout.dwindle", "layout.scrolling",
		"layout.stacking", "layout.stacking.drop_zone_actions", "layout.tabs",
		"layout.struts",
	},
	["workspace[]"] = {
		"", "layout", "layout.master", "layout.dwindle", "layout.scrolling",
		"layout.stacking", "layout.stacking.drop_zone_actions", "layout.tabs",
		"layout.struts",
	},
	["layer_rule[]"] = { "", "match" },
}

-- Prefijo de las claves que solo se leen desde esta pagina.
local READ_ONLY_PREFIX = "input.keyboard."

-- ── categorias ───────────────────────────────────────────────────────────────

-- Las categorias, en orden (copia superficial: el llamador no la puede mutar).
function M.categories(): { any }
	local out: { any } = {}
	for _, category in ipairs(M.CATEGORIES) do
		table.insert(out, category)
	end
	return out
end

function M.categoryLabelKey(id: any): string
	for _, category in ipairs(M.CATEGORIES) do
		if category.id == tostring(id or "") then return category.labelKey end
	end
	return "umbriel.category." .. tostring(id or "")
end

-- Clave i18n de la bajada de una categoria (la 6ta la tiene); nil si no.
function M.categoryHintKey(id: any): string?
	for _, category in ipairs(M.CATEGORIES) do
		if category.id == tostring(id or "") then return category.hintKey end
	end
	return nil
end

-- Clave i18n del nombre de un dominio: el id sin el sufijo `[]` de plantilla.
function M.domainLabelKey(id: any): string
	local domain = tostring(id or "")
	domain = string.gsub(domain, "%[%]%s*$", "")
	return "umbriel.domain." .. domain
end

-- Clave i18n de la descripcion de un dominio (una linea).
function M.domainIntroKey(id: any): string
	local domain = tostring(id or "")
	domain = string.gsub(domain, "%[%]%s*$", "")
	return "umbriel.domain.intro." .. domain
end

-- Los 16 dominios en el orden de la taxonomia.
function M.domainOrder(): { string }
	local out: { string } = {}
	for _, category in ipairs(M.CATEGORIES) do
		for _, domain in ipairs(category.domains) do
			table.insert(out, domain)
		end
	end
	return out
end

-- Categoria de un dominio; nil si el dominio no esta en la tabla.
function M.categoryOf(domain: any): string?
	local id = tostring(domain or "")
	for _, category in ipairs(M.CATEGORIES) do
		for _, candidate in ipairs(category.domains) do
			if candidate == id then return category.id end
		end
	end
	return nil
end

-- Dominio de plantilla: los que son plantillas de array (`window_rule[]`).
function M.isTemplateDomain(id: any): boolean
	local domain = tostring(id or "")
	return string.find(domain, "%[%]%s*$") ~= nil
end

-- ── subgrupos ────────────────────────────────────────────────────────────────

-- Camino de un grupo RELATIVO al dominio: el grupo `input.mouse` en el
-- dominio `input` deja `mouse`; la raiz deja "".
function M.relativeGroup(domain: any, group: any): string
	local dom = tostring(domain or "")
	local path = tostring(group or "")
	if path == "" or path == dom then return "" end
	local prefix = dom .. "."
	if string.sub(path, 1, #prefix) == prefix then
		return string.sub(path, #prefix + 1)
	end
	return path
end

-- Orden de subgrupos de un dominio. `extra` son los grupos que aparecen en
-- los datos y no estan en la tabla: van alfabeticos al final.
function M.groupOrder(domain: any, extra: { string }?): { string }
	local list = GROUP_ORDER[tostring(domain or "")]
	local out: { string } = {}
	if list ~= nil then
		for _, path in ipairs(list) do
			table.insert(out, path)
		end
	else
		table.insert(out, "")
	end
	local known: { [string]: boolean } = {}
	for _, path in ipairs(out) do
		known[path] = true
	end
	local rest: { string } = {}
	for _, path in ipairs(extra or {}) do
		if not known[path] then
			known[path] = true
			table.insert(rest, path)
		end
	end
	table.sort(rest)
	for _, path in ipairs(rest) do
		table.insert(out, path)
	end
	return out
end

-- Subgrupos de un dominio presentes en las filas (relativos al dominio).
function M.groupsOf(domain: any, rows: { any }): { string }
	local seen: { [string]: boolean } = {}
	local out: { string } = {}
	for _, row in ipairs(rows or {}) do
		local path = M.relativeGroup(domain, row.group)
		if not seen[path] then
			seen[path] = true
			table.insert(out, path)
		end
	end
	return out
end

-- Ordena las filas de un dominio: primero el subgrupo (curado y luego
-- alfabetico para lo que no esta en la tabla) y despues la clave.
function M.sortRows(domain: any, rows: { any }): { any }
	local dom = tostring(domain or "")
	local order = M.groupOrder(dom, M.groupsOf(dom, rows))
	local ranks: { [string]: number } = {}
	for index, path in ipairs(order) do
		ranks[path] = index
	end
	local decorated: { any } = {}
	for _, row in ipairs(rows or {}) do
		local path = M.relativeGroup(dom, row.group)
		table.insert(decorated, { row = row, path = path, rank = ranks[path] })
	end
	table.sort(decorated, function(a: any, b: any): boolean
		local rankA = a.rank or 1000000
		local rankB = b.rank or 1000000
		if rankA ~= rankB then return rankA < rankB end
		if a.path ~= b.path then return a.path < b.path end
		return tostring(a.row.key or "") < tostring(b.row.key or "")
	end)
	local out: { any } = {}
	for _, item in ipairs(decorated) do
		table.insert(out, item.row)
	end
	return out
end

-- ── solo lectura ─────────────────────────────────────────────────────────────

-- Las claves del teclado se muestran pero no se escriben desde Umbriel: el
-- editor unico es la pagina Teclado (P9a).
function M.readOnlyKey(key: any): boolean
	local path = tostring(key or "")
	return string.sub(path, 1, #READ_ONLY_PREFIX) == READ_ONLY_PREFIX
end

return M
