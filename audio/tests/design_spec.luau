-- Specs puros de la SUPERFICIE de b3l0w/audio: theme, layout, ui y prefs.
--
-- Es la segunda mitad del design system: `pure_spec.luau` prueba la
-- geometría, las claves y el estado; este prueba los roles, los helpers de
-- layout, los primitives y las preferencias.
--
-- El runner (`tests/run.sh pure`) genera las copias de `lib/` con un stub de
-- host y concatena este archivo con un preámbulo que deja las librerías en
-- globals (igual que `panel_spec.luau` con `PANEL_APP` y `TEST`).
--
--   ./tests/run.sh pure

local theme = THEME
local layout = LAYOUT
local ui = UI
local prefs = PREFS
local manifest = MANIFEST
local stub = STUB

local passed, failed = 0, 0

-- (ok, label, detail): el condicional primero, como en el resto de los specs.
local function check(ok, label, detail)
	if ok then
		passed += 1
		print("ok   " .. label)
	else
		failed += 1
		local extra = ""
		if detail ~= nil then
			extra = "  -> " .. tostring(detail)
		end
		print("FAIL " .. label .. extra)
	end
end

-- Comparación de igualdad: el valor real va en el detalle si falla.
local function eq(real, esperado, label)
	check(real == esperado, label, real)
end

-- ── 1. theme: sólo roles ─────────────────────────────────────────────
--
-- El theme es ROLES-ONLY: si el host no resuelve un rol, el fallback es el
-- NOMBRE del rol (el host lo resuelve en el render), nunca un hex. El stub
-- sólo resuelve `outline_variant`, así que el resto devuelve el nombre.
--
-- El rol `outline` se retiró en la API 43: `dim()` usa `outline_variant`.
eq(theme.role("outline"), nil, "el rol retirado outline no existe")
eq(theme.role("outline_variant"), "#123456", "el rol outline_variant existe")
eq(theme.dim(), "#123456", "dim usa el rol outline_variant")

-- Un rol que el host no define cae al NOMBRE del rol, no a un hex.
eq(theme.text(), "on_surface", "texto: sin rol resuelto, el fallback es el nombre del rol")
eq(theme.muted(), "on_surface_variant", "muted: sin rol resuelto, el fallback es el nombre del rol")
eq(theme.accent(), "primary", "acento: sin rol resuelto, el fallback es el nombre del rol")
eq(theme.ok(), "primary", "ok: sin rol resuelto, el fallback es el nombre del rol")
eq(theme.warn(), "tertiary", "warn: sin rol resuelto, el fallback es el nombre del rol")
eq(theme.warnRole(), "tertiary", "warnRole devuelve el rol del tono warn")
eq(theme.danger(), "error", "danger: sin rol resuelto, el fallback es el nombre del rol")
eq(theme.info(), "secondary", "info: sin rol resuelto, el fallback es el nombre del rol")
eq(theme.background(), "surface", "background: sin rol resuelto, el fallback es el nombre del rol")
eq(theme.surface(), "surface_container", "surface: sin rol resuelto, el fallback es el nombre del rol")
eq(theme.elevated(), "surface_container_high", "elevated: sin rol resuelto, el nombre del rol")
eq(theme.chip(), "surface_container_high", "chip: sin rol resuelto, el nombre del rol")
eq(theme.raised(), "surface_container_highest", "raised: sin rol resuelto, el nombre del rol")
eq(theme.selected(), "primary_container", "selected: sin rol resuelto, el nombre del rol")
eq(theme.errorContainer(), "error_container", "errorContainer: sin rol resuelto, el nombre del rol")

-- El alpha viaja como SUFIJO del nombre del rol: nunca un color resuelto.
eq(theme.alpha("primary", 0.25), "primary/0.25", "alpha arma el rol con alpha")
eq(theme.alpha("primary", 5), "primary/1.00", "alpha limita el valor")
eq(theme.alpha("primary", -1), "primary/0.00", "alpha no baja de cero")
eq(theme.alpha("primary", 0), "primary/0.00", "alpha con cero")
eq(theme.alpha("surface_container", 0.35), "surface_container/0.35", "alpha con dos decimales")

-- El theme NO tiene hex en el FUENTE: el fallback de un rol que el host no
-- resuelve es el nombre del rol. (El valor que devuelve `dim()` sí es un
-- color: lo resolvió el host para `outline_variant`.) El gate de "sin hex"
-- vive en `tests/run.sh`, que puede leer el árbol.
for _, nombre in ipairs({ "text", "muted", "accent", "ok", "warn", "danger", "info",
	"background", "surface", "elevated", "chip", "raised", "selected", "errorContainer" }) do
	local valor = theme[nombre]()
	local esRol = string.sub(valor, 1, 1) ~= "#"
	check(esRol, nombre .. ": sin rol resuelto devuelve el nombre del rol", valor)
end

check(type(theme.isDark()) == "boolean", "theme tiene isDark")

-- ── 2. layout: la API vieja sigue viva ───────────────────────────────

for _, nombre in ipairs({ "mode", "is_auto", "chrome", "width", "ellipsis", "text", "colProps",
	"celdaProps", "scrollExtra", "merge", "page", "fixed", "scroll", "spacer" }) do
	check(type(layout[nombre]) == "function", "layout tiene " .. nombre)
end

eq(layout.chrome({ 40, 36, 28 }), 104, "chrome suma las partes")
eq(layout.width(560), 560, "width devuelve el ancho declarado")
eq(layout.ellipsis("hola", 10), "hola", "ellipsis no toca un texto corto")
eq(layout.ellipsis("hola mundo", 5), "hola…", "ellipsis recorta")
eq(layout.text("hola", {}).maxLines, 1, "text pone maxLines")
eq(layout.celdaProps("hola", {}).maxLines, 1, "celdaProps pone maxLines")
eq(layout.colProps(120).width, 120, "colProps lleva el ancho")
check(layout.merge({ a = 1 }, { b = 2 }).a == 1, "merge junta dos tablas")
check(layout.merge({ a = 1 }, { b = 2 }).b == 2, "merge junta dos tablas (segunda)")
check(layout.scrollExtra(100).height == 100, "scrollExtra en automático lleva height")
check(layout.scrollExtra(100, true).flexGrow == 1, "scrollExtra con alto fijo lleva flexGrow")

-- El modo sale de la config del usuario.
eq(layout.mode(), "auto", "por defecto el modo es auto")
check(layout.is_auto(), "is_auto con el modo auto")

-- ── 3. ui: los primitives existen ────────────────────────────────────

for _, nombre in ipairs({ "header", "closeAction", "section", "settingRow", "card", "chip", "metric",
	"listRow", "banner", "emptyState", "errorState", "loadingState", "footer", "spacer", "tabs", "pager",
	"toolbar", "actions", "field", "statusChip", "state", "listEmpty", "paged", "retryAction" }) do
	check(type(ui[nombre]) == "function", "ui tiene " .. nombre)
end

-- ── 3b. ui: el ÁRBOL que dibuja cada primitive ───────────────────────
--
-- Que la función exista no dice nada del árbol que devuelve. Un `label` con
-- `width` fijo vuelve a cortar el texto (el host descarta el ancho del label:
-- el ancho lo reserva un flex padre) y un `row`/`column` con `minWidth` o
-- `maxWidth` le saca al padre la libertad de repartir. El stub del runner
-- captura cada nodo en `STUB.uiNodes`; acá se recorren los árboles REALES de
-- los primitives, no una copia escrita a mano.

local function walk(nodo, fn)
	fn(nodo)
	for _, hijo in ipairs(nodo.children) do
		walk(hijo, fn)
	end
end

-- Las props que NUNCA pueden aparecer en el nodo, por tipo.
local prohibidas = {
	label = { "width", "tooltip", "padding", "paddingH", "paddingV" },
	row = { "minWidth", "maxWidth" },
	column = { "minWidth", "maxWidth" },
}

local arboles = {
	header = function()
		return ui.header("Audio", "Salidas y dispositivos")
	end,
	section = function()
		return ui.section("Salidas", { ui.chip("analog") })
	end,
	settingRow = function()
		return ui.settingRow("Paso del volumen", "En porcentaje", ui.chip("5%"))
	end,
	card = function()
		return ui.card({ ui.chip("Salida") })
	end,
	chip = function()
		return ui.chip("48 kHz")
	end,
	statusChip = function()
		return ui.statusChip("listo", "ok")
	end,
	banner = function()
		return ui.banner("Sin salida", "error")
	end,
	footer = function()
		return ui.footer("hace 5 s")
	end,
	tabs = function()
		return ui.tabs({ { value = "out", label = "Salidas" }, { value = "in", label = "Entradas" } }, "out", function() end)
	end,
	toolbar = function()
		return ui.toolbar({ ui.chip("Salida") })
	end,
	actions = function()
		return ui.actions({ ui.chip("Salida") })
	end,
	field = function()
		-- La etiqueta es una primitiva del HOST (`ui.label`), no del módulo:
		-- `UI.label` no existe. El stub del runner la provee.
		return ui.field(stub.ui.label({ text = "Volumen" }), ui.chip("80%"))
	end,
	state = function()
		return ui.state("empty", "Sin salidas", "Conectá un dispositivo")
	end,
}

for nombre, construir in pairs(arboles) do
	local raiz = construir()
	local malas = {}
	local nodos = 0
	walk(raiz, function(nodo)
		nodos += 1
		for _, prop in ipairs(prohibidas[nodo.name] or {}) do
			if nodo.props[prop] ~= nil then
				table.insert(malas, nodo.name .. "." .. prop .. "=" .. tostring(nodo.props[prop]))
			end
		end
	end)
	check(#malas == 0, nombre .. ": ningún nodo lleva props prohibidas", table.concat(malas, ", "))
	-- Anti-vacuidad: el walker tiene que estar mirando un árbol con hijos.
	check(nodos > 1, nombre .. " dibuja un árbol con hijos", nodos)
end

-- El botón de cerrar lo pone la shell: si el usuario apagó los botones, el
-- primitive devuelve nil y el llamador no inserta un hueco en la lista.
stub.settings["shell.show_close_buttons"] = false
eq(ui.closeAction("Cerrar"), nil, "closeAction no dibuja el botón con la shell sin botones")
stub.settings["shell.show_close_buttons"] = true
check(ui.closeAction("Cerrar") ~= nil, "closeAction dibuja el botón con la shell que lo muestra")
stub.settings["shell.show_close_buttons"] = nil

-- ── 4. prefs: los defaults son los del manifest ─────────────────────

local pref_esperadas = {
	showLabel = false,
	showPercentage = true,
	panelMode = "compact",
	animations = true,
	density = "cozy",
	refreshSeconds = 5,
	volumeStep = 5,
	notifyOnSwitch = true,
	showBattery = true,
	defaultProfile = "music",
	showAdvanced = false,
}
for nombre, valor in pairs(pref_esperadas) do
	local getter = prefs[nombre]
	check(type(getter) == "function", "prefs tiene " .. nombre)
	if type(getter) == "function" then
		eq(getter(), valor, nombre .. " tiene el default del manifest")
		eq(manifest[nombre], valor, "el manifest declara " .. nombre .. " = " .. tostring(valor))
	end
end

-- Sin config (`getConfig` devuelve nil) el getter TIENE que caer al default
-- del manifest: es el caso de un ajuste que el usuario nunca tocó. Con los
-- defaults del stub prendidos el nil no se ejercita y un fallback equivocado
-- pasa sin que nadie lo vea.
stub.missing = true
eq(stub.getConfig("show_label"), nil, "sin config getConfig devuelve nil")
for nombre, valor in pairs(pref_esperadas) do
	eq(prefs[nombre](), valor, "sin config " .. nombre .. " cae al default del manifest")
end
stub.missing = false

-- Toda clave que lee prefs existe en el manifest.
local claves_inventadas = {}
for _, key in ipairs(prefs.configKeys) do
	if manifest[key] == nil then
		table.insert(claves_inventadas, key)
	end
end
check(#claves_inventadas == 0, "toda clave de prefs existe en plugin.toml", table.concat(claves_inventadas, ","))

-- La API vieja sigue viva: el panel y el widget la usan.
check(type(prefs.show_label) == "function", "la API vieja show_label sigue")
check(type(prefs.panel_mode) == "function", "la API vieja panel_mode sigue")
check(type(prefs.panel_id) == "function", "la API vieja panel_id sigue")
eq(prefs.panel_mode(), "compact", "panel_mode por defecto es compacto")
eq(prefs.panel_id("b3l0w/audio"), "b3l0w/audio:panel", "panel_id con el modo compacto")
eq(prefs.density(), "cozy", "density por defecto es cozy")

-- ── resumen ──────────────────────────────────────────────────────────

print("")
print(string.format("%d checks, %d fallos", passed + failed, failed))
if failed > 0 then
	error("fallaron " .. failed .. " checks")
end
