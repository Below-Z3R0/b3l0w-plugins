--!nocheck
-- Spec del editor de estructuras (B3a) sin sesion grafica: integracion desde
-- la pagina de Umbriel, selector de raices, lista de items, formulario con
-- defaults del schema, guardar explicito, agregar/borrar, mapa con renombre y
-- avisos de error. Los pedidos salen por estado; no hay procesos.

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

local function nodeByKey(key)
	return nodesWhere(function(node) return node.props and node.props.key == key end)[1]
end

local function byName(name)
	return nodesWhere(function(node) return node.__name == name end)
end

local function requests(action)
	local out = {}
	for _, item in ipairs(sent) do
		if type(item.value) == "table" and item.value.action == action then table.insert(out, item.value) end
	end
	return out
end

local function lastRequest(action)
	local list = requests(action)
	return list[#list]
end

-- ── fixture de schema: siete raices, campos reales de dos de ellas ──────────

local schema = {
	options = {
		{ path = "window_rule", type = "array_of_tables" },
		{ path = "window_rule[].match", type = "table" },
		{ path = "window_rule[].match.app_id", type = "string_or_string_array", format = "regex" },
		{ path = "window_rule[].match.is_floating", type = "bool" },
		{ path = "window_rule[].blur", type = "bool", default = true },
		{ path = "window_rule[].opacity", type = "float", min = 0.0, max = 1.0 },
		{ path = "window_rule[].border_width", type = "int", min = 0, max = 100 },
		{ path = "window_rule[].default_scrolling_column_order", type = "int" },
		{ path = "window_rule[].title_bar_buttons", type = "string_array" },
		{ path = "window_rule[].default_position.anchor", type = "enum", values = { "center", "top_left" }, default = "center" },
		{ path = "layer_rule", type = "array_of_tables" },
		{ path = "layer_rule[].blur", type = "bool" },
		{ path = "scratchpad", type = "array_of_tables" },
		{ path = "scratchpad[].name", type = "string" },
		{ path = "workspace", type = "array_of_tables" },
		{ path = "workspace[].index", type = "int", min = 1, max = 64 },
		{ path = "output", type = "map" },
		{ path = "output.<name>", type = "table" },
		{ path = "output.<name>.scale", type = "float", min = 0.25, max = 4.0 },
		{ path = "output.<name>.enabled", type = "bool", default = true },
		{ path = "output.<name>.layout", type = "table" },
		{ path = "output.<name>.layout.mode", type = "enum", values = { "scrolling", "dwindle", "master", "stacking" } },
		{ path = "effects.pool", type = "map" },
		{ path = "effects.pool.<name>.kind", type = "enum", values = { "border", "window", "screen" } },
		{ path = "effects.preset", type = "map" },
		{ path = "effects.preset.<name>.radius", type = "int", min = 0, max = 4096 },
	},
}

local roots = umbStructures.roots(schema)
local windowInfo = umbStructures.rootById(roots, "window_rule")
local outputInfo = umbStructures.rootById(roots, "output")
local windowFields = umbStructures.fields(schema, windowInfo)
local outputFields = umbStructures.fields(schema, outputInfo)

local windowValue = {
	{ name = "terminal", match = { app_id = "kitty" }, b3l0w_unknown = 7 },
	{ match = { app_id = "firefox" } },
}
local outputValue = { ["HDMI-A-1"] = { scale = 2.0 }, ["eDP-1"] = { scale = 1.5 } }

local function payload(root, kind, fields, value, errorText)
	return {
		status = "ready",
		root = root,
		kind = kind,
		roots = roots,
		fields = fields,
		value = value,
		error = errorText,
	}
end

-- snapshot B2 con un escalar y la plantilla de window_rule (entrada al editor)
local snapshot = {
	revision = "fixture-2",
	values = {
		["alpha.x"] = { value = "1", type = "string", source = "default" },
		["window_rule[].match.app_id"] = { value = nil, type = "string_or_string_array", source = "default" },
	},
}
local index = umbSchema.build(snapshot, schema)
values[keys.snapshot] = { backend = { available = true, version = "0.1.0" }, updatedAt = 0 }
values[keys.umbriel] = {
	status = "ready", total = index.total, revision = index.revision,
	order = index.order, domains = index.domains, updatedAt = 0,
}
values[keys.structures] = payload("window_rule", "array", windowFields, windowValue)
values[keys.nav] = nil

screen.open({}, "float")

-- ── 1. entrada desde la pagina de Umbriel ──────────────────────────────────

local card = nodeByKey("card:umbriel")
check("la home tiene la tarjeta de Umbriel", card ~= nil)
if card ~= nil then card.props.onClick() end
check("Umbriel se dibuja", hasText("umbriel.title"))

local templateDomain = nodeByKey("umb:domain:window_rule[]")
check("la plantilla tiene su dominio en la sidebar", templateDomain ~= nil)
if templateDomain ~= nil then templateDomain.props.onClick() end
local openTemplate = nodeByKey("umb:open:window_rule[].match.app_id")
check("la fila plantilla ofrece abrir el editor", openTemplate ~= nil)
if openTemplate ~= nil then openTemplate.props.onClick() end
check("abrir la plantilla publica el pedido de estructura", #requests("structure") == 1, #requests("structure"))
check("el pedido lleva la raiz de la plantilla", lastRequest("structure").root == "window_rule", lastRequest("structure").root)
check("mientras carga se ve el estado", hasText("umbriel.structure.loading"))

-- el service responde con la raiz
fire(keys.structures, payload("window_rule", "array", windowFields, windowValue))

-- ── 2. cabecera, selector, lista y formulario ─────────────────────────────

check("la cabecera muestra el titulo", hasText("umbriel.structure.title"))
check("la cabecera muestra el contador de items", hasText("umbriel.structure.count"))
local rootRows = nodesWhere(function(node)
	local key = node.props and node.props.key
	return type(key) == "string" and string.sub(key, 1, 8) == "st:root:"
end)
check("el selector lista las siete raices", #rootRows == 7, #rootRows)
check("el selector marca la raiz activa", nodeByKey("st:root:window_rule") ~= nil and nodeByKey("st:root:output") ~= nil)
check("la lista de items muestra el name", hasText("terminal"))
check("la lista de items cae a match.app_id", hasText("firefox"))
local itemRows = nodesWhere(function(node)
	local key = node.props and node.props.key
	return type(key) == "string" and string.sub(key, 1, 8) == "st:item:"
end)
check("la lista tiene los dos items", #itemRows == 2, #itemRows)
check("el formulario muestra la clave del campo", hasText("match.app_id"))
check("el formulario agrupa por tabla", hasText("match"))
check("el formulario muestra el grupo general", hasText("general"))
check("el input siembra el valor del item", (function()
	local inputs = nodesWhere(function(node)
		local key = node.props and node.props.key
		return node.__name == "input" and type(key) == "string" and string.sub(key, 1, 10) == "umb:input:"
	end)
	for _, input in ipairs(inputs) do
		if input.props.value == "kitty" then return true end
	end
	return false
end)())
check("un campo con default se dibuja marcado", (function()
	local toggles = byName("toggle")
	for _, toggle in ipairs(toggles) do
		if toggle.props.checked == true then return true end
	end
	return false
end)())
check("el campo de enum ausente muestra su default", (function()
	local inputs = nodesWhere(function(node)
		local key = node.props and node.props.key
		return node.__name == "input" and type(key) == "string" and string.find(key, "default_position.anchor", 1, true) ~= nil
	end)
	return #inputs == 1 and inputs[1].props.value == "center"
end)())
check("un array se edita como texto separado por comas", (function()
	local inputs = nodesWhere(function(node)
		local key = node.props and node.props.key
		return node.__name == "input" and type(key) == "string" and string.find(key, "title_bar_buttons", 1, true) ~= nil
	end)
	return #inputs == 1
end)())
check("sin cambios no hay aviso", not hasText("umbriel.structure.dirty"))

-- ── 3. editar no escribe: solo marca el borrador ───────────────────────────

local function inputFor(suffix)
	local inputs = nodesWhere(function(node)
		local key = node.props and node.props.key
		return node.__name == "input" and type(key) == "string" and string.find(key, suffix, 1, true) ~= nil
	end)
	return inputs[1]
end

local appInput = inputFor("match.app_id")
check("el input de match.app_id existe", appInput ~= nil)
local writesBefore = #requests("save-structure") + #requests("delete-item")
if appInput ~= nil then appInput.props.onSubmit("firefox") end
check("editar no escribe en el backend", #requests("save-structure") + #requests("delete-item") == writesBefore)
check("editar muestra el aviso de cambios sin guardar", hasText("umbriel.structure.dirty"))
local save = nodeByKey("st:save")
check("guardar se habilita con cambios", save ~= nil and save.props.enabled == true)

-- un valor invalido no rompe: avisa en la cabecera
local orderInput = inputFor("default_scrolling_column_order")
check("el campo int sin rango es input", orderInput ~= nil)
if orderInput ~= nil then orderInput.props.onSubmit("no-es-numero") end
check("un numero invalido se avisa", hasText("umbriel.structure.error.invalid"))
if orderInput ~= nil then orderInput.props.onSubmit("12") end

-- ── 4. guardar manda el bloque completo y preserva unknown ─────────────────

save = nodeByKey("st:save")
if save ~= nil then save.props.onClick() end
local saved = lastRequest("save-structure")
check("guardar publica save-structure", saved ~= nil)
check("el pedido lleva la raiz", saved ~= nil and saved.root == "window_rule", saved and saved.root)
check("el valor es una tabla completa", saved ~= nil and type(saved.value) == "table" and #saved.value == 2, saved and #saved.value)
check("guardar aplica el campo editado", saved ~= nil and saved.value[1].match.app_id == "firefox")
check("guardar aplica el numero valido", saved ~= nil and saved.value[1].default_scrolling_column_order == 12, saved and saved.value[1].default_scrolling_column_order)
check("guardar preserva la clave desconocida", saved ~= nil and saved.value[1].b3l0w_unknown == 7)
check("guardar no toca el otro item", saved ~= nil and saved.value[2].match.app_id == "firefox")
check("tras guardar no hay aviso", not hasText("umbriel.structure.dirty"))

-- ── 5. agregar y borrar ────────────────────────────────────────────────────

local add = nodeByKey("st:add")
check("la lista tiene agregar", add ~= nil)
if add ~= nil then add.props.onClick() end
check("agregar suma un item local", (function()
	local rows = nodesWhere(function(node)
		local key = node.props and node.props.key
		return type(key) == "string" and string.sub(key, 1, 8) == "st:item:"
	end)
	return #rows == 3
end)(), "items: " .. tostring(#nodesWhere(function(node)
	local key = node.props and node.props.key
	return type(key) == "string" and string.sub(key, 1, 8) == "st:item:"
end)))
check("agregar marca cambios sin guardar", hasText("umbriel.structure.dirty"))
check("agregar no escribe todavia", #requests("save-structure") == 1)
check("el item nuevo trae defaults del schema", (function()
	local toggles = byName("toggle")
	local checked = 0
	for _, toggle in ipairs(toggles) do
		if toggle.props.checked == true then checked += 1 end
	end
	return checked >= 1
end)())

local delete = nodeByKey("st:delete")
check("la lista tiene borrar", delete ~= nil)
if delete ~= nil then delete.props.onClick() end
check("borrar pide confirmacion", hasText("umbriel.structure.deleteConfirm"))
check("el primer click no escribe", #requests("delete-item") == 0)
delete = nodeByKey("st:delete")
if delete ~= nil then delete.props.onClick() end
local deleted = lastRequest("delete-item")
check("confirmar publica delete-item", deleted ~= nil)
check("delete-item manda el bloque sin el item", deleted ~= nil and type(deleted.value) == "table" and #deleted.value == 2, deleted and #deleted.value)
check("delete-item lleva la raiz", deleted ~= nil and deleted.root == "window_rule")

-- el service re-lee despues del borrado
fire(keys.structures, payload("window_rule", "array", windowFields, { windowValue[1], windowValue[2] }))
check("tras borrar la lista queda con dos items", (function()
	local rows = nodesWhere(function(node)
		local key = node.props and node.props.key
		return type(key) == "string" and string.sub(key, 1, 8) == "st:item:"
	end)
	return #rows == 2
end)())

-- ── 6. raiz de mapa: lista por clave y renombre ────────────────────────────

local outputRoot = nodeByKey("st:root:output")
check("el selector tiene la raiz de mapas", outputRoot ~= nil)
if outputRoot ~= nil then outputRoot.props.onClick() end
check("cambiar de raiz pide la estructura", lastRequest("structure") ~= nil and lastRequest("structure").root == "output", lastRequest("structure") and lastRequest("structure").root)
fire(keys.structures, payload("output", "map", outputFields, outputValue))
check("el mapa lista sus claves ordenadas", hasText("HDMI-A-1") and hasText("eDP-1"))
check("el mapa edita la clave como nombre", (function()
	local name = nodeByKey("st:name")
	return name ~= nil and name.props.value == "HDMI-A-1"
end)())
check("el mapa muestra el campo del item", hasText("scale"))
local nameInput = nodeByKey("st:name")
if nameInput ~= nil then nameInput.props.onChange("DP-2") end
check("renombrar marca cambios", hasText("umbriel.structure.dirty"))
local saveMap = nodeByKey("st:save")
if saveMap ~= nil then saveMap.props.onClick() end
local renamed = lastRequest("save-structure")
check("el guardado del mapa usa la clave nueva", renamed ~= nil and renamed.root == "output" and renamed.value["DP-2"] ~= nil, renamed and renamed.root)
check("la clave vieja desaparece", renamed ~= nil and renamed.value["HDMI-A-1"] == nil)
check("el otro item del mapa sigue", renamed ~= nil and renamed.value["eDP-1"] ~= nil)

-- ── 7. error del backend y reintento ──────────────────────────────────────

fire(keys.structures, payload("output", "map", outputFields, outputValue, "no se pudo validar"))
check("el error del backend se muestra", hasText("no se pudo validar"))
fire(keys.structures, { status = "error", root = "output", message = "boom" })
check("el error de carga se dibuja", hasText("boom") and hasText("umbriel.structure.error.title"))
local retry = nodeByKey("st:retry")
check("el error ofrece reintentar", retry ~= nil)
if retry ~= nil then retry.props.onClick() end
check("reintentar pide la estructura otra vez", lastRequest("structure") ~= nil and lastRequest("structure").root == "output")

-- ── 8. volver y boton de estructuras en la cabecera ───────────────────────

fire(keys.structures, payload("output", "map", outputFields, outputValue))
local back = nodeByKey("st:back")
check("el editor tiene volver", back ~= nil)
if back ~= nil then back.props.onClick() end
check("volver repinta Umbriel", hasText("umbriel.title"))
local structuresButton = nodeByKey("umb:structures")
check("la cabecera de Umbriel tiene Estructuras", structuresButton ~= nil)
if structuresButton ~= nil then structuresButton.props.onClick() end
check("el boton abre el editor", lastRequest("structure") ~= nil and lastRequest("structure").root == "window_rule", lastRequest("structure") and lastRequest("structure").root)

-- ── 9. navegacion por IPC y compuerta de panel cerrado ────────────────────

fire(keys.structures, payload("window_rule", "array", windowFields, windowValue))
fire(keys.nav, { page = "structure", root = "output" })
check("nav abre el editor de una raiz", lastRequest("structure").root == "output")
fire(keys.nav, { page = "umbriel" })
check("nav a Umbriel repinta la pagina", hasText("umbriel.title"))

-- ── 10. trial de outputs (B3b): banner, Keep y Go back ────────────────────

local function trialPayload(root, kind, fields, value, seconds)
	local base = payload(root, kind, fields, value)
	base.trial = { root = root, seconds = seconds or 15, remainingMs = (seconds or 15) * 1000, expiresAt = 15000 }
	return base
end

fire(keys.nav, { page = "structure", root = "output" })
fire(keys.structures, trialPayload("output", "map", outputFields, outputValue, 15))
check("el banner del trial se ve en la raiz output", nodeByKey("st:trial") ~= nil)
check("el banner tiene su texto", hasText("umbriel.structure.trial.label"))
check("el banner ofrece Keep", nodeByKey("st:trial-keep") ~= nil)
check("el banner ofrece Go back", nodeByKey("st:trial-revert") ~= nil)
check("el banner no tapa Guardar", nodeByKey("st:save") ~= nil)
check("el banner no tapa Borrar", nodeByKey("st:delete") ~= nil)
check("el borde del banner usa un rol, no el tono warn", (function()
	local banner = nodeByKey("st:trial")
	if banner == nil then return false end
	-- `warn` es un tono: el host descarta `warn/0.40` como color de borde.
	return banner.props.border == theme.alpha(theme.warnRole(), 0.4) and theme.warnRole() == "tertiary"
end)())

-- el banner se lleva su alto: el formulario se pagina sobre lo que queda
local formWithTrial = nodeByKey("st:form:output")
local heightWith = formWithTrial ~= nil and formWithTrial.props.height or nil
fire(keys.structures, payload("output", "map", outputFields, outputValue))
local formWithoutTrial = nodeByKey("st:form:output")
check("sin trial el banner desaparece", nodeByKey("st:trial") == nil)
check("el banner descuenta su alto del formulario", heightWith ~= nil and formWithoutTrial ~= nil
	and formWithoutTrial.props.height - heightWith == tokens.structure.trialH + tokens.structure.gap,
	heightWith and formWithoutTrial and (formWithoutTrial.props.height - heightWith))

-- un trial de otra raiz no se dibuja aca
local foreignTrial = payload("window_rule", "array", windowFields, windowValue)
foreignTrial.trial = { root = "output", seconds = 15, remainingMs = 15000, expiresAt = 15000 }
fire(keys.structures, foreignTrial)
check("el trial de output no se dibuja en window_rule", nodeByKey("st:trial") == nil)

-- Keep y Go back publican la accion; el service hace el resto
fire(keys.structures, trialPayload("output", "map", outputFields, outputValue, 12))
local keepButton = nodeByKey("st:trial-keep")
check("Keep esta visible con el trial", keepButton ~= nil)
if keepButton ~= nil then keepButton.props.onClick() end
check("Keep publica trial-keep", lastRequest("trial-keep") ~= nil)
local revertButton = nodeByKey("st:trial-revert")
if revertButton ~= nil then revertButton.props.onClick() end
check("Go back publica trial-revert", lastRequest("trial-revert") ~= nil)
check("el banner no escribe estructuras", lastRequest("save-structure").root == "output")

-- ── 11. confirmacion de descarte y singular del contador ──────────────────

fire(keys.structures, payload("window_rule", "array", windowFields, windowValue))
fire(keys.structures, payload("window_rule", "array", windowFields, { windowValue[1] }))
check("un solo item usa el singular", hasText("umbriel.structure.countOne"))
fire(keys.structures, payload("window_rule", "array", windowFields, windowValue))
check("dos items usan el plural", hasText("umbriel.structure.count") and not hasText("umbriel.structure.countOne"))

local edited = inputFor("match.app_id")
if edited ~= nil then edited.props.onSubmit("alacritty") end
check("el borrador quedo con cambios", hasText("umbriel.structure.dirty"))
local structureRequests = #requests("structure")
local pickOutput = nodeByKey("st:root:output")
if pickOutput ~= nil then pickOutput.props.onClick() end
check("cambiar de raiz con cambios pide confirmacion", nodeByKey("st:discard-view") ~= nil)
check("no navega antes de confirmar", #requests("structure") == structureRequests)
local cancelDiscard = nodeByKey("st:discard-cancel")
check("el pedido ofrece Cancelar", cancelDiscard ~= nil)
if cancelDiscard ~= nil then cancelDiscard.props.onClick() end
check("Cancelar cierra el pedido", nodeByKey("st:discard-view") == nil)
check("Cancelar no navega", #requests("structure") == structureRequests)
check("Cancelar conserva el borrador", hasText("umbriel.structure.dirty"))
local keptInput = inputFor("match.app_id")
check("Cancelar conserva el valor editado", keptInput ~= nil and keptInput.props.value == "alacritty", keptInput and keptInput.props.value)

pickOutput = nodeByKey("st:root:output")
if pickOutput ~= nil then pickOutput.props.onClick() end
local discardButton = nodeByKey("st:discard")
check("el pedido ofrece Descartar", discardButton ~= nil)
if discardButton ~= nil then discardButton.props.onClick() end
check("Descartar cambia de raiz", lastRequest("structure").root == "output", lastRequest("structure").root)
check("Descartar limpia el aviso", not hasText("umbriel.structure.dirty"))

-- lo mismo al cambiar de item
fire(keys.structures, payload("window_rule", "array", windowFields, windowValue))
edited = inputFor("match.app_id")
if edited ~= nil then edited.props.onSubmit("wezterm") end
local secondItem = nodeByKey("st:item:2")
check("la lista tiene el segundo item", secondItem ~= nil)
if secondItem ~= nil then secondItem.props.onClick() end
check("cambiar de item con cambios pide confirmacion", nodeByKey("st:discard-view") ~= nil)
discardButton = nodeByKey("st:discard")
if discardButton ~= nil then discardButton.props.onClick() end
local secondDraft = inputFor("match.app_id")
check("Descartar cambia de item", secondDraft ~= nil and secondDraft.props.value == "firefox", secondDraft and secondDraft.props.value)

-- ── 12. salir del editor con un borrador sucio (B3c) ──────────────────────

fire(keys.structures, payload("window_rule", "array", windowFields, windowValue))
edited = inputFor("match.app_id")
if edited ~= nil then edited.props.onSubmit("alacritty") end
check("el borrador sucio se marca en la cabecera", hasText("umbriel.structure.dirty"))
back = nodeByKey("st:back")
if back ~= nil then back.props.onClick() end
check("volver con cambios pide confirmacion", nodeByKey("st:discard-view") ~= nil)
check("volver no repinta Umbriel antes de confirmar", not hasText("umbriel.title"))
local cancelLeave = nodeByKey("st:discard-cancel")
if cancelLeave ~= nil then cancelLeave.props.onClick() end
check("Cancelar sigue en el editor", nodeByKey("st:discard-view") == nil and not hasText("umbriel.title"))
check("Cancelar conserva el borrador sucio", hasText("umbriel.structure.dirty"))
local keptOnLeave = inputFor("match.app_id")
check("Cancelar conserva el valor editado al volver", keptOnLeave ~= nil and keptOnLeave.props.value == "alacritty", keptOnLeave and keptOnLeave.props.value)
back = nodeByKey("st:back")
if back ~= nil then back.props.onClick() end
local discardLeave = nodeByKey("st:discard")
if discardLeave ~= nil then discardLeave.props.onClick() end
check("Descartar vuelve a Umbriel", hasText("umbriel.title"))
check("volver reusa el indice cacheado de Umbriel", lastRequest("schema") ~= nil)

-- el close del panel pregunta igual que volver
fire(keys.nav, { page = "structure", root = "window_rule" })
fire(keys.structures, payload("window_rule", "array", windowFields, windowValue))
edited = inputFor("match.app_id")
if edited ~= nil then edited.props.onSubmit("kitty") end
local closeButton = nodeByKey("st:close")
check("el editor tiene su close", closeButton ~= nil)
if closeButton ~= nil then closeButton.props.onClick() end
check("cerrar con cambios pide confirmacion", nodeByKey("st:discard-view") ~= nil)
local closeCancel = nodeByKey("st:discard-cancel")
if closeCancel ~= nil then closeCancel.props.onClick() end
check("Cancelar no cierra el editor", hasText("umbriel.structure.dirty"))

screen.close()
local rendersBefore = renders.n
fire(keys.structures, payload("window_rule", "array", windowFields, windowValue))
check("cerrado, el watcher de estructuras no repinta", renders.n == rendersBefore, renders.n - rendersBefore)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
