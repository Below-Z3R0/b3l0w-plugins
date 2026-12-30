--!nocheck
-- Spec de la pagina de presets (B5) sin sesion grafica: lista shipped/usuario,
-- detalle, diff, aplicar (reemplazar o mantener overrides), guardar la config
-- actual y borrar con confirmacion. La pagina no escribe ni lanza nada: cada
-- accion tiene que salir por su callback.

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

-- Texto que aparece DENTRO de un nodo: sirve para separar la lista del
-- detalle (el id crudo viaja en el detalle, no en la fila).
local function textIn(node)
	local out = {}
	walk(node, function(child)
		if child.props and type(child.props.text) == "string" then table.insert(out, child.props.text) end
	end)
	return out
end

local function hasTextIn(node, text)
	for _, item in ipairs(textIn(node)) do
		if item == text then return true end
	end
	return false
end

local page = presetsPage

-- ── fixture y contexto ─────────────────────────────────────────────────────

local calls = {}

local function recorder(name)
	return function(...)
		table.insert(calls, { name = name, args = { ... } })
	end
end

local function lastCall(name)
	for index = #calls, 1, -1 do
		if calls[index].name == name then return calls[index] end
	end
	return nil
end

local SHIPPED = { id = "b3l0w", kind = "shipped", updated = 1765000000 }
local USER = { id = "mi-rice", kind = "user", updated = 1765000100 }

local function readyData(list)
	return { status = "ready", list = list or { SHIPPED, USER } }
end

-- El stub del host devuelve la clave cuando no hay traduccion. Las
-- descripciones de los shipped (P9c) SI estan en en/es: para poder
-- comprobar que se dibujan, el stub las resuelve con un texto propio.
local function trResuelto(key, args)
	if type(key) == "string" and string.find(key, "presets.desc.", 1, true) == 1 then
		return "desc:" .. key
	end
	return noctalia.tr(key, args)
end

local function fixture(overrides)
	overrides = overrides or {}
	local state = { id = "b3l0w", name = "", confirm = nil, busy = false, error = nil, hasList = true }
	for key, value in pairs(overrides.state or {}) do state[key] = value end
	local list = overrides.list
	if list == nil then list = { SHIPPED, USER } end
	return {
		tr = trResuelto,
		theme = theme,
		tokens = tokens,
		layout = layout,
		kit = kit,
		presets = presets,
		data = overrides.data,
		list = list,
		entry = overrides.entry,
		show = overrides.show,
		diff = overrides.diff,
		diffError = overrides.diffError,
		state = state,
		trailing = {},
		onBack = recorder("back"),
		onSelect = recorder("select"),
		onRefresh = recorder("refresh"),
		onRetry = recorder("retry"),
		onConfirm = recorder("confirm"),
		onCancel = recorder("cancel"),
		onApply = recorder("apply"),
		onSave = recorder("save"),
		onDelete = recorder("delete"),
		onName = recorder("name"),
	}
end

local function render(C)
	captured.tree = { children = { page.header(C), page.body(C) } }
end

-- ── 1. estados: cargando, error y lista vacia ─────────────────────────────

calls = {}
local loadingC = fixture({ data = { status = "loading" }, list = {}, state = { hasList = false } })
render(loadingC)
check("cargando muestra su titulo", hasText("presets.loading"))
check("cargando no dibuja filas", nodeByKey("pr:row:b3l0w") == nil)
check("cargando no ofrece aplicar", nodeByKey("pr:apply") == nil)

local errorC = fixture({ data = { status = "error", message = "boom" } })
render(errorC)
check("el error muestra su titulo", hasText("presets.error.title"))
check("el error muestra el mensaje del backend", hasText("boom"))
check("el error ofrece reintentar", nodeByKey("pr:retry") ~= nil)
nodeByKey("pr:retry").props.onClick()
check("reintentar sale por su callback", lastCall("retry") ~= nil)

local emptyC = fixture({ data = readyData({}), list = {} })
render(emptyC)
check("una lista vacia avisa", hasText("presets.empty"))
check("sin seleccion pide elegir un preset", hasText("presets.pick"))
check("sin seleccion no hay acciones", nodeByKey("pr:apply") == nil and nodeByKey("pr:delete") == nil)

-- ── 2. cabecera ───────────────────────────────────────────────────────────

calls = {}
local headerC = fixture({ data = readyData() })
render(headerC)
check("la cabecera tiene su titulo", hasText("presets.title"))
check("el contador usa singular/plural", hasText("presets.count"))
check("volver sale por su callback", (function()
	nodeByKey("pr:back").props.onClick()
	return lastCall("back") ~= nil
end)())

local appliedC = fixture({ data = readyData(), state = { applied = { id = "b3l0w", overridesKept = false } } })
render(appliedC)
check("aplicar deja un aviso con el id", hasText("presets.applied"))

local keptC = fixture({ data = readyData(), state = { applied = { id = "b3l0w", overridesKept = true } } })
render(keptC)
check("con overrides el aviso lo dice", hasText("presets.appliedOverrides"))

local oneC = fixture({ data = readyData({ SHIPPED }), list = { SHIPPED } })
render(oneC)
check("un solo preset usa el singular", hasText("presets.countOne"))

-- ── 3. lista y detalle ────────────────────────────────────────────────────

calls = {}
local listC = fixture({
	data = readyData(),
	entry = SHIPPED,
	show = { id = "b3l0w", kind = "shipped", keys = 428, toml = "[bar]\n" },
})
render(listC)
check("dibuja la fila del shipped", nodeByKey("pr:row:b3l0w") ~= nil)
check("dibuja la fila del usuario", nodeByKey("pr:row:mi-rice") ~= nil)
check("el shipped se marca inmutable", hasText("presets.immutable"))
check("el detalle muestra las hojas", hasText("presets.keys"))
check("elegir una fila sale por su callback", (function()
	nodeByKey("pr:row:mi-rice").props.onClick()
	local call = lastCall("select")
	return call ~= nil and call.args[1] == "mi-rice"
end)())
check("un shipped no ofrece borrar", nodeByKey("pr:delete") == nil)

local userC = fixture({ data = readyData(), entry = USER, state = { id = "mi-rice" } })
render(userC)
check("un preset del usuario si ofrece borrar", nodeByKey("pr:delete") ~= nil)

-- ── 3a. P9c: el shipped se muestra con su nombre legible ─────────────────
-- El id es tecnico: `macos` se dibuja como "macOS" y con su descripcion
-- corta. El id sigue a la vista (es el que viaja al backend al aplicar).

local MACOS = { id = "macos", kind = "shipped", updated = 1765000000 }
local WIN11 = { id = "windows-11", kind = "shipped", updated = 1765000000 }

local shippedC = fixture({
	data = readyData({ SHIPPED, MACOS, WIN11, USER }),
	list = { SHIPPED, MACOS, WIN11, USER },
	entry = MACOS,
	show = { id = "macos", kind = "shipped", keys = 429, toml = "[bar]\n" },
})
render(shippedC)
check("el shipped macOS se dibuja con su nombre", hasText("macOS"))
check("el shipped windows-11 se dibuja con su nombre", hasText("Windows 11"))
check("la fila de macOS no muestra el id crudo",
	not hasTextIn(nodeByKey("pr:row:macos"), "macos"))
check("la fila de windows-11 no muestra el id crudo",
	not hasTextIn(nodeByKey("pr:row:windows-11"), "windows-11"))
check("el shipped trae su descripcion", hasText("desc:presets.desc.macos"))
check("la fila del shipped conserva el id en la key", nodeByKey("pr:row:macos") ~= nil)
check("el detalle muestra el id del shipped", hasText("macos"))

local userNamed = fixture({ data = readyData({ USER }), list = { USER }, entry = USER })
render(userNamed)
check("un preset del usuario se dibuja con su id", hasText("mi-rice"))
check("un preset del usuario no trae descripcion", not hasText("presets.desc.b3l0w"))

-- ── 3b. la fila de acciones es la primitiva, no un row a mano ────────────
-- Es el bug que ve el usuario: Presets armaba su fila con un gap propio y
-- quedaba distinta de las otras paginas. La fila tiene que ser
-- toolbar (gap.row) + spacer + actions (gap.inline).

check("las acciones usan la toolbar", (function()
	local bar = nodeByKey("pr:actions")
	if bar == nil then return false end
	return bar.props.gap == tokens.gap.row and bar.props.align == "center"
end)())
check("la toolbar lleva spacer y bloque de botones", (function()
	local bar = nodeByKey("pr:actions")
	if bar == nil then return false end
	local spacer, block = false, nil
	for _, child in ipairs(bar.children) do
		if child.__name == "spacer" then spacer = true end
		if child.__name == "row" then block = child end
	end
	return spacer and block ~= nil and block.props.gap == tokens.gap.inline
end)())
check("el bloque de botones conserva guardar y borrar", (function()
	local found = 0
	for _, child in ipairs(nodeByKey("pr:actions").children) do
		if child.__name == "row" then
			for _, inner in ipairs(child.children) do
				if inner.props.key == "pr:save" or inner.props.key == "pr:delete" then found += 1 end
			end
		end
	end
	return found == 2
end)())
check("aplicar queda a la izquierda del spacer", (function()
	local bar = nodeByKey("pr:actions")
	return bar ~= nil and bar.children[1].props.key == "pr:apply"
end)())

-- ── 4. aplicar: reemplazar o mantener overrides ──────────────────────────

calls = {}
local applyC = fixture({ data = readyData(), entry = SHIPPED })
render(applyC)
check("el detalle ofrece aplicar", nodeByKey("pr:apply") ~= nil)
nodeByKey("pr:apply").props.onClick()
local confirmCall = lastCall("confirm")
check("aplicar abre la confirmacion", confirmCall ~= nil and confirmCall.args[1] == "apply" and confirmCall.args[2] == "b3l0w")
check("antes de confirmar no se aplica nada", lastCall("apply") == nil)

local askingC = fixture({ data = readyData(), entry = SHIPPED, state = { confirm = { kind = "apply", id = "b3l0w" } } })
render(askingC)
check("la confirmacion pregunta como aplicar", hasText("presets.applyAsk"))
check("ofrece reemplazar", nodeByKey("pr:apply-replace") ~= nil)
check("ofrece mantener overrides", nodeByKey("pr:apply-keep") ~= nil)
check("ofrece cancelar", nodeByKey("pr:cancel") ~= nil)
check("la confirmacion usa la misma toolbar", (function()
	local bar = nodeByKey("pr:confirm")
	if bar == nil then return false end
	return bar.props.gap == tokens.gap.row and bar.props.align == "center"
end)())
nodeByKey("pr:apply-replace").props.onClick()
local replaceCall = lastCall("apply")
check("reemplazar no manda overrides", replaceCall ~= nil and replaceCall.args[1] == "b3l0w" and replaceCall.args[2] == false)
nodeByKey("pr:apply-keep").props.onClick()
local keepCall = lastCall("apply")
check("mantener overrides pide keep", keepCall ~= nil and keepCall.args[2] == true)
nodeByKey("pr:cancel").props.onClick()
check("cancelar cierra la confirmacion", lastCall("cancel") ~= nil)

local busyC = fixture({ data = readyData(), entry = SHIPPED, state = { busy = true } })
render(busyC)
check("un proceso en vuelo deshabilita aplicar", nodeByKey("pr:apply").props.enabled == false)
check("un proceso en vuelo deshabilita guardar", nodeByKey("pr:save").props.enabled == false)

-- ── 5. borrar: segundo click y solo el usuario ───────────────────────────

calls = {}
local delC = fixture({ data = readyData(), entry = USER, state = { id = "mi-rice", confirm = { kind = "delete", id = "mi-rice" } } })
render(delC)
check("borrar pregunta antes", hasText("presets.deleteAsk"))
check("borrar pide confirmacion", nodeByKey("pr:confirm-delete") ~= nil)
nodeByKey("pr:confirm-delete").props.onClick()
local deleteCall = lastCall("delete")
check("confirmar borra el preset elegido", deleteCall ~= nil and deleteCall.args[1] == "mi-rice")

-- ── 6. guardar la config actual ──────────────────────────────────────────

calls = {}
local saveC = fixture({ data = readyData(), entry = SHIPPED, state = { name = "mi rice" } })
render(saveC)
check("hay una caja de nombre", nodeByKey("pr:name") ~= nil)
check("el input de nombre tiene label", nodeByKey("pr:name-label") ~= nil)
check("el input de nombre tiene placeholder y tooltip", (function()
	local node = nodeByKey("pr:name")
	return node ~= nil and node.props.placeholder == "presets.savePlaceholder"
		and node.props.tooltip == "presets.saveHint"
end)())
nodeByKey("pr:name").props.onChange("otro")
check("tipear el nombre sale por su callback", (function()
	local call = lastCall("name")
	return call ~= nil and call.args[1] == "otro"
end)())
nodeByKey("pr:save").props.onClick()
check("guardar manda el nombre del estado", (function()
	local call = lastCall("save")
	return call ~= nil and call.args[1] == "mi rice"
end)())

-- ── 7. diff: solo claves, secretos enmascarados ─────────────────────────

local diff = {
	rows = {
		{ path = "bar.thickness", kind = "changed", before = "60", after = "56" },
		{ path = "calendar.client_secret", kind = "changed", before = presets.MASK, after = presets.MASK },
		{ path = "shell.extra", kind = "removed", before = "x", after = nil },
	},
	added = 0,
	removed = 1,
	changed = 2,
	same = 10,
	total = 3,
}
local diffC = fixture({ data = readyData(), entry = SHIPPED, diff = diff })
render(diffC)
check("el resumen del diff cuenta las claves", hasText("presets.diffSummary"))
check("una fila por clave cambiada", nodeByKey("pr:diff:bar.thickness:changed") ~= nil)
check("la fila muestra el valor que quedaria", (function()
	local found = 0
	walk(nodeByKey("pr:diff:bar.thickness:changed"), function(node)
		if node.props and node.props.text == "56" then found += 1 end
	end)
	return found == 1
end)())
check("el valor anterior viaja en el tooltip", (function()
	local node = nodeByKey("pr:diff:bar.thickness:changed")
	return type(node.props.tooltip) == "string" and string.find(node.props.tooltip, "60", 1, true) ~= nil
end)())
check("el secreto va enmascarado", (function()
	local masked = 0
	walk(nodeByKey("pr:diff:calendar.client_secret:changed"), function(node)
		if node.props and node.props.text == presets.MASK then masked += 1 end
		if node.props and type(node.props.tooltip) == "string" and string.find(node.props.tooltip, "nuevo", 1, true) ~= nil then
			masked = -100
		end
	end)
	return masked == 1
end)())
check("una clave perdida se marca", nodeByKey("pr:diff:shell.extra:removed") ~= nil)

local sameC = fixture({ data = readyData(), entry = SHIPPED,
	diff = { rows = {}, added = 0, removed = 0, changed = 0, same = 428, total = 0 } })
render(sameC)
check("sin cambios lo dice", hasText("presets.diffNone"))

local cutDiff = fixture({ data = readyData(), entry = SHIPPED,
	diff = { rows = {}, added = 250, removed = 0, changed = 0, same = 0, total = 250, shown = 0, truncated = 50 } })
render(cutDiff)
check("las filas que no entran se avisan", hasText("presets.diffMore"))

local noDiffC = fixture({ data = readyData(), entry = SHIPPED, diffError = "sin export" })
render(noDiffC)
check("un export fallido se ve en el diff", hasText("presets.diffError"))
check("el error del diff ofrece reintentar", nodeByKey("pr:diff-retry") ~= nil)
check("el tooltip del error lleva el detalle", (function()
	local chip = nodeByKey("pr:diff-retry")
	return chip ~= nil and type(chip.props.tooltip) == "string"
end)())

-- P12d: aplicar tiene tooltip y el boton de reintentar del diff sale por retry.
check("aplicar tiene tooltip", (function()
	local apply = nodeByKey("pr:apply")
	return apply ~= nil and type(apply.props.tooltip) == "string" and apply.props.tooltip ~= ""
end)())
check("reintentar el diff sale por su callback", (function()
	calls = {}
	render(noDiffC)
	nodeByKey("pr:diff-retry").props.onClick()
	return lastCall("retry") ~= nil
end)())
check("la descripcion de la lista trae tooltip", (function()
	local row = nodeByKey("pr:row:macos") or nodeByKey("pr:row:b3l0w")
	return row ~= nil and type(row.props.tooltip) == "string" and #row.props.tooltip > 0
end)())

local pageSource = nil

-- P8g: `presetsDiffH` con la fila de nombre descuenta su alto (antes se pasaba
-- un global inexistente y el diff invadia el pie).
check("presetsDiffH con la fila de nombre descuenta su alto", layout.presetsDiffH(true, true) < layout.presetsDiffH(true, false),
	layout.presetsDiffH(true, true))
check("la lista de presets tiene paginador", nodeByKey("pr:list:pager") ~= nil)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then error("presets_page_spec con fallas") end