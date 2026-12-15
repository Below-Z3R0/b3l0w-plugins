--!nocheck
-- Spec de la tienda b3l0w, la ventana de actualizaciones, la 11.ª tarjeta de
-- la home, el ruteo de Escape y el IPC del panel (016). Sin sesion grafica:
-- usa el host stub y el service falso (publica por keys.store / keys.updates).

local ok = 0
local fallas = 0

local function check(nombre, cond, detalle)
	if cond then
		ok += 1
		return
	end
	fallas += 1
	print("FALLA: " .. nombre .. (detalle ~= nil and (" — " .. tostring(detalle)) or ""))
end

local function walk(node, visit)
	if type(node) ~= "table" then return end
	visit(node)
	for _, child in ipairs(node.children or {}) do walk(child, visit) end
end

local function nodesWhere(pred)
	local out = {}
	walk(captured.tree, function(node)
		if pred(node) then table.insert(out, node) end
	end)
	return out
end

local function hasText(text)
	return #nodesWhere(function(node) return node.props and node.props.text == text end) > 0
end

local function hasTextContaining(fragment)
	return #nodesWhere(function(node)
		local text = node.props and node.props.text
		return type(text) == "string" and string.find(text, fragment, 1, true) ~= nil
	end) > 0
end

local function nodeByKey(key)
	return nodesWhere(function(node) return node.props and node.props.key == key end)[1]
end

local function countByKey(key)
	return #nodesWhere(function(node) return node.props and node.props.key == key end)
end

local function cards()
	return nodesWhere(function(node)
		local key = node.props and node.props.key
		return type(key) == "string" and string.sub(key, 1, 5) == "card:"
	end)
end

local function lastRequest(action)
	local out = nil
	for _, item in ipairs(sent) do
		local value = item.value
		if type(value) == "table" and value.action == action then out = value end
	end
	return out
end

local function requests(action)
	local out = {}
	for _, item in ipairs(sent) do
		local value = item.value
		if type(value) == "table" and value.action == action then table.insert(out, value) end
	end
	return out
end

-- ── 1. home con 13 tarjetas y boton de actualizaciones ─────────────────────

values[keys.snapshot] = {
	backend = { available = true, version = "0.1.0", noctalia = { available = true }, umbriel = { available = true } },
	updatedAt = 0,
}
screen.open({}, "float")
check("la home dibuja 13 tarjetas", #cards() == 13, #cards())
check("la 11.ª tarjeta es la tienda", nodeByKey("card:store") ~= nil)
check("la home tiene el boton de actualizaciones", nodeByKey("home:updates") ~= nil)
check("sin novedades no hay chip de updates", not hasText("updates.availableCount"))

-- El click de la tarjeta abre la tienda local y pide el catalogo al service.
local antes = #sent
nodeByKey("card:store").props.onClick()
check("abrir la tienda pide el catalogo", #sent == antes + 1, #sent - antes)
local pedido = lastRequest("store")
check("el pedido de tienda lleva la pestana apps", pedido ~= nil and pedido.category == "apps", pedido and pedido.category)
check("la tienda dibuja su titulo", hasText("store.title"))
check("sin datos la tienda muestra que carga", hasText("store.loading"))
-- ── 2. catalogo cargado: lista, detalle y busqueda en memoria ──────────────

fire(keys.store, {
	status = "ready",
	category = "apps",
	items = {
		apps = {
			{ name = "btop", version = "1.4", description = "Monitor", installed = false, needsSudo = false },
			{ name = "kitty", version = "0.40", description = "Terminal", installed = true, needsSudo = false },
		},
		plugins = {},
	},
})
check("la lista dibuja los dos items", nodeByKey("st:row:kitty") ~= nil and nodeByKey("st:row:btop") ~= nil)
check("la tienda tiene las cuatro pestanas", nodeByKey("st:tab:apps") ~= nil and nodeByKey("st:tab:plugins") ~= nil and nodeByKey("st:tab:services") ~= nil and nodeByKey("st:tab:system") ~= nil)
check("la lista muestra la version", hasTextContaining("0.40"))
-- El primero alfabetico (btop) queda seleccionado: ofrece Instalar, no Desinstalar.
check("item disponible ofrece Instalar", nodeByKey("st:install") ~= nil)
check("item disponible no ofrece Desinstalar", nodeByKey("st:uninstall") == nil)

local search = nodeByKey("st:search")
check("la tienda tiene buscador", search ~= nil and type(search.props.onChange) == "function")
search.props.onChange("kit")
check("el buscador filtra por nombre", nodeByKey("st:row:kitty") ~= nil and nodeByKey("st:row:btop") == nil)
nodeByKey("st:search").props.onChange("monitor")
check("el buscador filtra por descripcion", nodeByKey("st:row:btop") ~= nil and nodeByKey("st:row:kitty") == nil)
nodeByKey("st:search").props.onChange("sin-coincidencias")
check("sin coincidencias avisa", hasText("store.noResults"))
nodeByKey("st:search").props.onChange("")
check("limpiar la busqueda restaura la lista", nodeByKey("st:row:kitty") ~= nil and nodeByKey("st:row:btop") ~= nil)

-- Seleccionar kitty (instalado) ofrece Desinstalar.
nodeByKey("st:row:kitty").props.onClick()
check("item instalado ofrece Desinstalar", nodeByKey("st:uninstall") ~= nil)
check("item instalado no ofrece Instalar", nodeByKey("st:install") == nil)

-- Confirmacion: primer click no manda nada, Escape cancela la confirmacion.
local antesConfirm = #sent
nodeByKey("st:uninstall").props.onClick()
check("Desinstalar pide confirmacion sin lanzar pedido", #sent == antesConfirm and nodeByKey("st:confirm") ~= nil)
screen.onKey("Escape", true)
check("Escape cancela la confirmacion y queda en la tienda", nodeByKey("st:confirm") == nil and hasText("store.title"))
nodeByKey("st:uninstall").props.onClick()
nodeByKey("st:cancel").props.onClick()
check("Cancelar cierra la confirmacion", nodeByKey("st:confirm") == nil)

nodeByKey("st:uninstall").props.onClick()
nodeByKey("st:confirm-action").props.onClick()
local uninstall = lastRequest("store-uninstall")
check("confirmar publica store-uninstall", uninstall ~= nil and uninstall.name == "kitty", uninstall and uninstall.name)
check("confirmar limpia la confirmacion", nodeByKey("st:confirm") == nil)

-- Item que necesita sudo: ofrece "Abrir en terminal" y manda terminal = true.
fire(keys.store, {
	status = "ready",
	category = "apps",
	items = {
		apps = {
			{ name = "kitty", version = "0.40", installed = true, needsSudo = false },
			{ name = "linux-tool", version = "2", installed = false, needsSudo = true },
		},
	},
})
nodeByKey("st:row:linux-tool").props.onClick()
check("item con sudo muestra chip y boton de terminal", hasText("store.needsSudo") and nodeByKey("st:terminal") ~= nil)
nodeByKey("st:terminal").props.onClick()
local terminalReq = lastRequest("store-install")
check("Abrir en terminal pide terminal=true", terminalReq ~= nil and terminalReq.name == "linux-tool" and terminalReq.terminal == true)
check("el panel nunca pide sudo en la terminal", terminalReq ~= nil and terminalReq.sudo == nil)

-- Instalar con confirmacion.
nodeByKey("st:row:linux-tool").props.onClick()
nodeByKey("st:install").props.onClick()
check("Instalar pide confirmacion", nodeByKey("st:confirm") ~= nil)
nodeByKey("st:confirm-action").props.onClick()
local installReq = lastRequest("store-install")
check("confirmar publica store-install", installReq ~= nil and installReq.name == "linux-tool" and installReq.terminal == nil)

-- Un plugin tiene id propio (`b3l0w/anilist`) y nombre visible: la lista y
-- los pedidos usan el id, el detalle muestra los dos.
fire(keys.store, {
	status = "ready",
	category = "plugins",
	items = {
		apps = {},
		plugins = {
			{ id = "b3l0w/anilist", name = "b3l0w AniList", version = "1.0.0", installed = true, enabled = true, kind = "plugins" },
		},
	},
})
nodeByKey("st:tab:plugins").props.onClick()
fire(keys.store, {
	status = "ready",
	category = "plugins",
	items = {
		apps = {},
		plugins = {
			{ id = "b3l0w/anilist", name = "b3l0w AniList", version = "1.0.0", installed = true, enabled = true, kind = "plugins" },
		},
	},
})
check("el plugin se dibuja con su id", nodeByKey("st:row:b3l0w/anilist") ~= nil)
check("el plugin muestra su nombre", hasText("b3l0w AniList"))
check("el plugin habilitado muestra su estado", hasText("store.state.enabled"))
nodeByKey("st:row:b3l0w/anilist").props.onClick()
nodeByKey("st:uninstall").props.onClick()
nodeByKey("st:confirm-action").props.onClick()
local pluginReq = lastRequest("store-uninstall")
check("el plugin se pide por su id", pluginReq ~= nil and pluginReq.id == "b3l0w/anilist",
	pluginReq and pluginReq.id)
check("el plugin lleva el nombre visible", pluginReq ~= nil and pluginReq.name == "b3l0w AniList",
	pluginReq and pluginReq.name)
check("el plugin lleva su tipo", pluginReq ~= nil and pluginReq.kind == "plugins",
	pluginReq and pluginReq.kind)

-- Pestanas: cambiar a plugins pide el catalogo de esa categoria.
nodeByKey("st:tab:plugins").props.onClick()
local pluginsReq = lastRequest("store")
check("cambiar a plugins pide su catalogo", pluginsReq.category == "plugins")
fire(keys.store, { status = "ready", category = "plugins", items = { apps = {}, plugins = {} } })
check("categoria vacia muestra el vacio", hasText("store.empty"))
nodeByKey("st:refresh").props.onClick()
check("recargar pide la categoria activa", lastRequest("store").category == "plugins")

-- Backend ausente / error: fallback que no rompe y boton reintentar.
fire(keys.store, { status = "error", message = "store.error.list", error = "store.error.list", items = {} })
check("el error de la tienda se dibuja", hasText("store.error.title") and nodeByKey("st:retry") ~= nil)
local antesRetry = #sent
nodeByKey("st:retry").props.onClick()
check("reintentar vuelve a pedir el catalogo", #sent == antesRetry + 1 and lastRequest("store").category == "plugins")

-- Volver a la home.
nodeByKey("st:back").props.onClick()
check("volver de la tienda repinta la home", hasText("home.card.kitty.title"))

-- ── 3. ventana de actualizaciones ──────────────────────────────────────────

nodeByKey("home:updates").props.onClick()
check("abrir actualizaciones pide update-check", lastRequest("update-check") ~= nil)
check("la ventana dibuja su titulo", hasText("updates.title"))
check("sin datos la ventana muestra que carga", hasText("updates.loading"))
fire(keys.updates, {
	status = "ready",
	section = "check",
	check = { ok = true, available = { { name = "kitty", current = "0.40", version = "0.41" }, "btop 1.5" } },
})
check("la ventana tiene las cuatro secciones", nodeByKey("up:tab:check") ~= nil and nodeByKey("up:tab:status") ~= nil and nodeByKey("up:tab:doctor") ~= nil and nodeByKey("up:tab:channel") ~= nil)
check("check lista las novedades", nodeByKey("up:row:kitty") ~= nil and nodeByKey("up:row:btop") ~= nil)
check("check muestra versiones", hasTextContaining("0.41") and hasTextContaining("1.5"))
nodeByKey("up:upgrade").props.onClick()
local upgrade = lastRequest("update-check")
check("Actualizar pide abrir la terminal (no ejecuta sudo)", upgrade ~= nil and upgrade.upgrade == true)

nodeByKey("up:tab:status").props.onClick()
check("pestana estado pide update-status", lastRequest("update-status") ~= nil)
fire(keys.updates, { status = "ready", section = "status", statusInfo = { ok = true, channel = "stable", version = "0.2.0" } })
check("estado dibuja las filas", nodeByKey("up:status:channel") ~= nil and hasTextContaining("stable"))

nodeByKey("up:tab:doctor").props.onClick()
check("pestana doctor pide update-doctor", lastRequest("update-doctor") ~= nil)
fire(keys.updates, { status = "ready", section = "doctor", doctor = { ok = true, checks = {
	{ name = "backend", ok = true, detail = "ok" },
	{ name = "sudo", ok = false, detail = "sin tty" },
} } })
check("doctor dibuja checks ok y fail", nodeByKey("up:doctor:backend") ~= nil and nodeByKey("up:doctor:sudo") ~= nil)
check("doctor muestra el resumen", hasText("updates.doctor.summary"))

nodeByKey("up:tab:channel").props.onClick()
check("pestana canal lee update-channel", lastRequest("update-channel") ~= nil)
fire(keys.updates, { status = "ready", section = "channel", channel = "stable" })
check("canal dibuja el actual", nodeByKey("up:channel:current") ~= nil)
nodeByKey("up:channel:edge").props.onClick()
check("cambiar de canal pide confirmacion", nodeByKey("up:confirm") ~= nil and lastRequest("update-channel").channel == nil)
screen.onKey("Escape", true)
check("Escape cancela la confirmacion de canal sin cerrar la ventana", nodeByKey("up:confirm") == nil and hasText("updates.title"))
nodeByKey("up:channel:edge").props.onClick()
nodeByKey("up:channel-confirm").props.onClick()
local channelReq = lastRequest("update-channel")
check("confirmar canal publica update-channel con el canal", channelReq ~= nil and channelReq.channel == "edge")
fire(keys.updates, { status = "ready", section = "channel", channelResult = { ok = true, channel = "edge" }, channel = "edge" })
check("respuesta de canal actualiza la ventana", nodeByKey("up:confirm") == nil)
nodeByKey("up:refresh").props.onClick()
check("recargar actualizaciones repite la seccion activa", lastRequest("update-channel") ~= nil)

-- ── 4. ruteo de Escape: ventana -> pagina -> panel ─────────────────────────

nodeByKey("up:back").props.onClick()
check("cerrar la ventana vuelve a la home", hasText("home.card.kitty.title"))
-- Abrir la tienda y desde ella la ventana: Escape devuelve a la tienda.
nodeByKey("card:store").props.onClick()
check("la tienda tiene boton de actualizaciones", nodeByKey("st:updates") ~= nil)
nodeByKey("st:updates").props.onClick()
check("actualizaciones se abre sobre la tienda", hasText("updates.title"))
screen.onKey("Escape", true)
check("Escape de la ventana vuelve a la tienda", hasText("store.title"))
screen.onKey("Escape", true)
check("Escape de la tienda vuelve a la home", hasText("home.card.kitty.title"))

-- Escape en la home cierra el panel (ultimo eslabon del orden).
local cerrado = false
panel.close = function() cerrado = true end
screen.onKey("Escape", true)
check("Escape en la home cierra el panel", cerrado == true)

-- ── 5. chip de novedades en la home ────────────────────────────────────────

fire(keys.updates, { status = "ready", section = "check", check = { ok = true, available = { "a", "b" } } })
check("con novedades la home muestra el chip", hasText("updates.availableCount"))

-- ── 6. deep link por nav: store con pestana y updates con seccion ──────────

fire(keys.nav, { page = "store", tab = "services", query = "foo" })
check("nav store abre la tienda", hasText("store.title"))
check("nav store pide el catalogo de services", lastRequest("store").category == "services")
fire(keys.store, { status = "ready", category = "services", items = { services = {} } })
check("nav store deja la pestana services", nodeByKey("st:tab:services") ~= nil)
fire(keys.nav, { page = "updates", section = "doctor" })
check("nav updates abre la ventana en la seccion pedida", hasText("updates.title") and lastRequest("update-doctor") ~= nil)

-- ── 7. compuerta de panel cerrado: los watchers no repintan ────────────────

screen.close()
local rendersAntes = renders.n
fire(keys.store, { status = "ready", items = { apps = { { name = "x" } } } })
fire(keys.updates, { status = "ready", section = "check", check = { ok = true, available = {} } })
check("cerrado, la tienda y las updates no repintan", renders.n == rendersAntes, renders.n - rendersAntes)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
