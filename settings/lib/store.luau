--!strict
-- Tienda b3l0w (016): modulo PURO del catalogo. Ordena y normaliza lo que
-- publica el backend (`b3l0w settings catalog <categoria>` ->
-- `{"ok":true,"items":[...]}`), valida nombres antes de pasarlos como argv y
-- filtra en memoria por nombre/descripcion/version.
--
-- No conoce el host: ni `ui`, ni `noctalia`, ni procesos. El service lo usa
-- para validar lo que llega del panel y la pagina para dibujar. Si el backend
-- 015 todavia no esta mergeado, el shape fijo es este y el falso del arnes lo
-- alimenta igual.

local M = {}

M.CATEGORIES = { "apps", "plugins", "services", "system" }

M.TAB_KEY = {
	apps = "store.tab.apps",
	plugins = "store.tab.plugins",
	services = "store.tab.services",
	system = "store.tab.system",
}

local function trim(value: string): string
	local first = string.sub(value, 1, 1)
	local last = string.sub(value, -1)
	if first ~= " " and first ~= "\t" and last ~= " " and last ~= "\t" then return value end
	return (string.gsub(value, "^%s*(.-)%s*$", "%1"))
end

function M.validCategory(category: any): boolean
	if type(category) ~= "string" then return false end
	for _, name in ipairs(M.CATEGORIES) do
		if name == category then return true end
	end
	return false
end

-- Un nombre viaja como argv separado (`b3l0w settings catalog install <name>`):
-- nada de espacios, shell ni separadores de path. El backend vuelve a validar.
function M.validName(name: any): boolean
	if type(name) ~= "string" then return false end
	if #name == 0 or #name > 80 then return false end
	return string.match(name, "^[%w][%w%._%+%-]*$") ~= nil
end

local function textOf(value: any): string
	if type(value) == "string" then return value end
	if type(value) == "number" then return tostring(value) end
	return ""
end

-- Normaliza un item del catalogo. Se aceptan las variantes razonables del
-- contrato 015 (`name`/`id`, `installed`/`enabled`/`state`) para que un
-- cambio menor de shape no deje la tienda vacia; el resto se descarta.
function M.normalize(raw: any): any?
	if type(raw) ~= "table" then return nil end
	local name = textOf(raw.name)
	if name == "" then name = textOf(raw.id) end
	if name == "" then return nil end
	local installed = raw.installed == true or raw.enabled == true or raw.state == "installed" or raw.state == "enabled"
	local needsSudo = raw.needs_sudo == true or raw.needsSudo == true or raw.requires_root == true or raw.sudo == true
	local source = textOf(raw.source)
	if source == "pacman" or source == "system" then needsSudo = true end
	local state = if installed then "installed" else "available"
	return {
		name = name,
		version = textOf(raw.version),
		description = textOf(raw.description ~= nil and raw.description or raw.summary),
		installed = installed,
		needsSudo = needsSudo,
		source = source,
		state = state,
	}
end

-- Lista ordenada por nombre y sin duplicados. Un payload sin `items` (o con
-- `ok:false`) da lista vacia, nunca error: la pagina muestra el estado vacio.
function M.items(payload: any): { any }
	local out: { any } = {}
	if type(payload) ~= "table" or payload.ok == false then return out end
	if type(payload.items) ~= "table" then return out end
	local seen: { [string]: boolean } = {}
	for _, raw in ipairs(payload.items) do
		local item = M.normalize(raw)
		if item ~= nil and seen[item.name] ~= true then
			seen[item.name] = true
			table.insert(out, item)
		end
	end
	table.sort(out, function(a: any, b: any): boolean
		return string.lower(a.name) < string.lower(b.name)
	end)
	return out
end

-- Busqueda en memoria: subcadena sin distinguir mayusculas sobre nombre,
-- descripcion y version. Query vacia devuelve la lista tal cual.
function M.filter(list: { any }, query: any): { any }
	if type(query) ~= "string" or trim(query) == "" then return list end
	local needle = string.lower(trim(query))
	local out: { any } = {}
	for _, item in ipairs(list) do
		local haystack = string.lower(item.name .. " " .. item.description .. " " .. item.version)
		if string.find(haystack, needle, 1, true) ~= nil then
			table.insert(out, item)
		end
	end
	return out
end

function M.find(list: { any }, name: any): any?
	if type(name) ~= "string" or name == "" then return nil end
	for _, item in ipairs(list) do
		if item.name == name then return item end
	end
	return nil
end

function M.count(list: { any }): number
	return #list
end

function M.canInstall(item: any): boolean
	return type(item) == "table" and item.installed ~= true
end

function M.canUninstall(item: any): boolean
	return type(item) == "table" and item.installed == true
end

function M.stateKey(item: any): string
	if type(item) == "table" and item.installed == true then return "store.state.installed" end
	return "store.state.available"
end

-- Clave i18n de la pestana; una categoria desconocida cae en apps.
function M.tabKey(category: any): string
	if type(category) == "string" and M.TAB_KEY[category] ~= nil then return M.TAB_KEY[category] end
	return M.TAB_KEY.apps
end

-- Scopes de la ventana de actualizaciones. `channel` cambia el canal solo
-- despues de la confirmacion del usuario.
function M.validChannel(channel: any): boolean
	return channel == "stable" or channel == "edge"
end

return M
