--!nocheck
-- Spec de la pantalla: modos, escalera de entradas, teclas, vistas, estados
-- vacío/error y resolución de la entrada. Se ejecuta con tests/run.sh.
--
-- Regla: un check por comportamiento observable (nodo presente, request
-- publicado, ancho calculado). No se testea "que no explote".

local fallos: { string } = {}
local pasos = 0
local arbol: any = nil

panel.render = function(tree: any)
	arbol = tree
end

local function check(cond: any, nombre: string): ()
	pasos += 1
	if not cond then
		fallos[#fallos + 1] = nombre
	end
end

local function walk(node: any, fn: (any) -> ()): ()
	if type(node) ~= "table" then
		return
	end
	fn(node)
	for _, child in ipairs(node.children or {}) do
		walk(child, fn)
	end
end

local function buscar(nombre: string, predicado: ((any) -> boolean)?): any
	local found: any = nil
	walk(arbol, function(node)
		if found == nil and node.__name == nombre then
			if predicado == nil or predicado(node) then
				found = node
			end
		end
	end)
	return found
end

local function contar(nombre: string, predicado: ((any) -> boolean)?): number
	local total = 0
	walk(arbol, function(node)
		if node.__name == nombre and (predicado == nil or predicado(node)) then
			total += 1
		end
	end)
	return total
end

local function hayTexto(fragmento: string): boolean
	return buscar("label", function(node)
		return type(node.props.text) == "string" and string.find(node.props.text, fragmento, 1, true) ~= nil
	end) ~= nil
end

local function boton(predicado: (any) -> boolean): any
	return buscar("button", predicado)
end

local function abrir(mode: any?, width: any?, entry: any?): ()
	arbol = nil
	open_as(mode or "compact", width or 1500, entry or "panel")
end

local function carousel(patch: any): ()
	for key, value in pairs(patch) do
		TEST.store.view.carousel[key] = value
	end
end

local function ultimo(): any
	return TEST.requests[#TEST.requests]
end

-- ── Escalera de entradas ───────────────────────────────────────────────

TEST.reset()
local tiers = size.tiers()
check(#tiers == 12, "escalera: 12 escalones")
check(tiers[1] == 800 and tiers[12] == 1900, "escalera: 800..1900")
check(size.entryFor(1500) == "b3l0w/wallpaper:panel", "escalón base = entrada panel")
check(size.entryFor(800) == "b3l0w/wallpaper:panel_w800", "escalón 800 = panel_w800")
check(size.tierFor(1234) == 1300 and size.entryFor(1300) == "b3l0w/wallpaper:panel_w1300", "tierFor redondea al escalón superior")

local entry, ancho = desired()
check(entry == "b3l0w/wallpaper:panel" and ancho == 1500, "car 5 slots auto pide el panel base 1500")

carousel({ slots = 3, spacing = 0 })
TEST.store.view.spacing = 0
entry, ancho = desired()
check(ancho == 900 and entry == "b3l0w/wallpaper:panel_w900", "car 3 slots pide 900")

carousel({ slots = 3, panel_w = 1000 })
entry, ancho = desired()
check(ancho == 1000 and entry == "b3l0w/wallpaper:panel_w1000", "panel_w fija el escalón")

TEST.store.view.mode = "grid"
TEST.store.view.grid.panel_w = 1200
entry, ancho = desired()
check(ancho == 1200 and entry == "b3l0w/wallpaper:panel_w1200", "grid panel_w fija el escalón")
TEST.reset()

-- ── Compacto base ──────────────────────────────────────────────────────

abrir("compact", 1500, "panel")
check(arbol ~= nil, "compacto: renderiza")
check(arbol.__name == "column", "raíz column")
check(arbol.props.fill == nil, "raíz sin fill (la superficie la dibuja el host)")
check(arbol.props.flexGrow == 1, "raíz flexGrow")
check(hayTexto("panel.title"), "header: título")
check(hayTexto("screen.footer"), "footer")
check(hayTexto("Wallpaper 1"), "caption del foco")

local fuente = buscar("select", function(node)
	return type(node.props.options) == "table" and #node.props.options == 4
end)
check(fuente ~= nil, "toolbar: selector de 4 fuentes")
check(buscar("progress") ~= nil, "carrusel: barra de progreso")

local tira = buscar("row", function(node)
	return node.props.justify == "space_between"
end)
check(tira ~= nil, "carrusel: tira con zonas a los lados")
check(contar("column", function(node)
	return type(node.props.key) == "string" and string.match(node.props.key, "^wh%-edge%-") ~= nil
end) == 2, "carrusel: dos zonas de hover")
check(contar("column", function(node)
	return node.props.border ~= nil and node.props.borderWidth ~= nil
end) == 5, "carrusel: 5 celdas (slots)")

-- Minimal y "aplicar en"
carousel({ layout = "minimal" })
abrir("compact", 1500, "panel")
check(not hayTexto("Wallpaper 1"), "minimal: sin caption")
check(not hayTexto("panel.apply_on"), "minimal: sin selector de salida")
check(buscar("progress") ~= nil, "minimal respeta la barra de progreso")

TEST.reset()
TEST.store.view.apply_on = false
abrir("compact", 1500, "panel")
check(not hayTexto("panel.apply_on"), "apply_on=false esconde el selector")
TEST.reset()

-- ── Teclas del carrusel ────────────────────────────────────────────────

abrir("compact", 1500, "panel")
onKey("Right", true)
check(hayTexto("2/20"), "Right mueve el foco")
onKey("Left", true)
check(hayTexto("1/20"), "Left vuelve el foco")
onKey("End", true)
check(hayTexto("20/20"), "End va al final")
onKey("Home", true)

onKey("g", true)
check(ultimo() and ultimo().action == "set_view" and ultimo().mode == "grid", "g cambia a grilla")

abrir("compact", 1500, "panel")
onKey("f", true)
check(ultimo() and ultimo().action == "favorite" and ultimo().id == "w1", "f marca favorito")
onKey("p", true)
check(ultimo() and ultimo().action == "pause", "p pausa")
onKey("Return", true)
check(ultimo() and ultimo().action == "apply" and ultimo().id == "w1", "Enter aplica el foco")
TEST.reset()

-- ── Grid ───────────────────────────────────────────────────────────────

TEST.store.view.mode = "grid"
abrir("compact", 1500, "panel")
local scroll = buscar("scroll")
check(scroll ~= nil, "grid: scroll")
check(type(scroll.props.height) == "number" and scroll.props.height > 0, "grid: scroll con alto numérico")
check(scroll.props.flexGrow == nil, "grid: scroll sin flexGrow en compacto")
check(contar("column", function(node)
	return type(node.props.key) == "string" and string.match(node.props.key, "^w%d+$") ~= nil
end) == 20, "grid: 20 celdas")
check(contar("column", function(node)
	return node.props.key == "w1"
end) == 1, "grid: key por item (reveal)")

onKey("Down", true)
scroll = buscar("scroll")

check(scroll.props.revealKey == "w5", "grid: Down baja una fila y revela")
onKey("Right", true)
check(buscar("scroll").props.revealKey == "w6", "grid: Right mueve el foco y revela")

local celda = buscar("column", function(node)
	return node.props.key == "w3"
end)
check(celda ~= nil and celda.props.onClick ~= nil, "grid: celda clickeable")
celda.props.onClick()
check(ultimo() and ultimo().action == "apply" and ultimo().id == "w3", "click aplica")

-- Flotante: mismo grid, scroll por flexGrow
abrir("float", 1500, "float")
scroll = buscar("scroll")
check(scroll.props.flexGrow == 1 and scroll.props.height == nil, "flotante: scroll con flexGrow, sin height")
check(geometry().mode == "float", "geometry: modo float")
TEST.reset()

-- ── Selección y ciclo ──────────────────────────────────────────────────

abrir("compact", 1500, "panel")
local checks = boton(function(node)
	return node.props.glyph == "checks"
end)
check(checks ~= nil, "botón de selección múltiple")
checks.props.onClick()
check(hayTexto("panel.selected_count"), "barra de ciclo al entrar en selección")
local primera = buscar("column", function(node)
	return node.props.key == "w1"
end)
primera.children[1].props.onClick()
local start = boton(function(node)
	return node.props.text == "panel.cycle_start"
end)
check(start ~= nil, "botón iniciar ciclo")
start.props.onClick()
local req = ultimo()
check(req.action == "cycle_start" and type(req.ids) == "table" and req.ids[1] == "w1", "ciclo: ids seleccionados")
check(req.minutes == 15 and req.order == "sequential", "ciclo: minutos y orden")

TEST.reset()
TEST.store.cycle = { active = true, minutes = 5, order = "random", ids = { "w1", "w2" } }
TEST.status.cycle = { active = true, count = 2, minutes = 5 }
abrir("compact", 1500, "panel")
check(hayTexto("panel.cycle_running"), "ciclo activo: barra con resumen")
check(boton(function(node)
	return node.props.text == "panel.cycle_stop"
end) ~= nil, "ciclo activo: botón detener")
TEST.reset()

-- ── Wallhaven ──────────────────────────────────────────────────────────

TEST.store.source = "wallhaven"
TEST.status.wallhaven = { page = 2, lastPage = 7, loading = false, error = nil }
abrir("compact", 1500, "panel")
check(boton(function(node)
	return node.props.text == "SFW"
end) ~= nil, "wallhaven: chip SFW")
check(boton(function(node)
	return node.props.text == "General"
end) ~= nil, "wallhaven: chip General")
check(boton(function(node)
	return node.props.text == "2/7"
end) ~= nil, "wallhaven: paginador")
local nsfw = boton(function(node)
	return node.props.text == "NSFW"
end)
nsfw.props.onClick()
check(ultimo().action == "set_wallhaven" and ultimo().purity == "101", "wallhaven: chip cambia la pureza")
local next_page = boton(function(node)
	return node.props.glyph == "chevron-right"
end)
next_page.props.onClick()
check(ultimo().action == "set_wallhaven" and ultimo().page == 3, "wallhaven: página siguiente")
check(buscar("select", function(node)
	return type(node.props.options) == "table" and #node.props.options == 7
end) ~= nil, "wallhaven: selector de orden con 7 opciones")

TEST.status.wallhaven.error = "boom"
abrir("compact", 1500, "panel")
check(hayTexto("boom"), "wallhaven: error visible")
TEST.status.wallhaven = { page = 1, lastPage = 1, loading = true }
abrir("compact", 1500, "panel")
check(hayTexto("panel.wh_loading"), "wallhaven: estado de carga")
TEST.reset()

-- ── Vacío y error de catálogo ──────────────────────────────────────────

TEST.catalog = { items = {} }
abrir("compact", 1500, "panel")
check(hayTexto("panel.no_wallpapers"), "vacío: mensaje")
check(boton(function(node)
	return node.props.text == "panel.refresh"
end) ~= nil, "vacío: acción de reintento")

TEST.catalog = {}
abrir("compact", 1500, "panel")
check(hayTexto("panel.list_failed"), "error de catálogo: mensaje")
TEST.reset()

-- ── Opciones ───────────────────────────────────────────────────────────

open_options(nil)
check(hayTexto("panel.defaults"), "opciones: título de valores globales")
check(hayTexto("engine.fps"), "opciones: campo fps")
check(hayTexto("engine.volume"), "opciones: campo volume")
check(hayTexto("engine.scaling"), "opciones: enum scaling")
check(not hayTexto("engine.disable_mouse"), "opciones: grupo input colapsado por defecto")
check(hayTexto("panel.options_layout"), "opciones: sección disposición")
check(hayTexto("panel.settings"), "opciones: sección ajustes")
check(hayTexto("panel.options_wallhaven"), "opciones: sección wallhaven")

local sliders = {}
walk(arbol, function(node)
	if node.__name == "slider" then
		sliders[#sliders + 1] = node
	end
end)
check(#sliders > 2, "opciones: sliders de engine")
local fps_slider = nil
walk(arbol, function(node)
	if node.__name == "row" and fps_slider == nil then
		for _, child in ipairs(node.children or {}) do
			if child.__name == "label" and child.props.text == "engine.fps" then
				for _, sibling in ipairs(node.children) do
					if sibling.__name == "row" then
						for _, ctrl in ipairs(sibling.children or {}) do
							if ctrl.__name == "slider" then
								fps_slider = ctrl
							end
						end
					end
				end
			end
		end
	end
end)
check(fps_slider ~= nil, "opciones: slider de fps localizable")
fps_slider.props.onChange(60)
local aplicar = boton(function(node)
	return node.props.text == "engine.apply"
end)
check(aplicar ~= nil, "opciones: botón aplicar")
aplicar.props.onClick()
req = ultimo()
check(req.action == "set_options" and type(req.engine) == "table" and req.engine.fps == 60, "opciones: aplicar manda engine.fps")

local toggles = {}
walk(arbol, function(node)
	if node.__name == "toggle" then
		toggles[#toggles + 1] = node
	end
end)
check(#toggles >= 2, "opciones: toggles")
toggles[#toggles].props.onChange(false)
check(ultimo().action == "set_debug", "opciones: toggle de debug")

-- Teclas de opciones
local before = buscar("scroll", function(node)
	return node.props.revealKey ~= nil
end).props.revealKey
onKey("Next", true)
local after = buscar("scroll", function(node)
	return node.props.revealKey ~= nil
end).props.revealKey
check(before ~= after and after == "opt-r5", "opciones: PgDn pagina el scroll")

-- Propiedades por wallpaper
TEST.catalog.items[1].props = {
	Author = { value = "Someone", text = "ui_browse_properties_Author" },
	Speed = { value = 1 },
}
open_options("w1")
check(hayTexto("Author"), "propiedades: etiqueta legible")
check(buscar("input", function(node)
	return node.props.key == "prop-Author"
end) ~= nil, "propiedades: input por nombre")
local prop = buscar("input", function(node)
	return node.props.key == "prop-Author"
end)
prop.props.onSubmit("Me")
req = ultimo()
check(req.action == "set_property" and req.id == "w1" and req.name == "Author" and req.value == "Me", "propiedades: submit")
check(not hayTexto("panel.options_layout"), "opciones por wallpaper: sin disposición global")
TEST.reset()

-- ── GPU ────────────────────────────────────────────────────────────────

TEST.store.blocklist = { w2 = { busy_pct = 92, reason = "gpu" } }
open_options("gpu")
check(hayTexto("gpu.title"), "gpu: título")
check(buscar("progress") ~= nil, "gpu: progreso de medición")
check(hayTexto("gpu.busy"), "gpu: carga del bloqueado")
local dump = boton(function(node)
	return node.props.text == "gpu.dump_button"
end)
check(dump ~= nil, "gpu: botón de reporte")
dump.props.onClick()
check(ultimo().action == "report", "gpu: reporte")
local allow = boton(function(node)
	return node.props.text == "gpu.allow"
end)
check(allow ~= nil, "gpu: botón permitir")
allow.props.onClick()
check(ultimo().action == "unblock" and ultimo().id == "w2", "gpu: desbloquear")
TEST.reset()

-- ── Watchers y navegación externa ──────────────────────────────────────

abrir("compact", 1500, "panel")
TEST.store.view.mode = "grid"
TEST.watchers["wes_store"](TEST.store)
check(buscar("scroll") ~= nil, "watcher de store repinta")

TEST.store.view.mode = "carousel"
TEST.watchers["wes_store"](TEST.store)
TEST.watchers["wes_nav"]({ delta = 1 })
check(hayTexto("2/20"), "wes_nav mueve el foco")

TEST.watchers["wes_screen"]({ screen = "options" })
check(hayTexto("engine.fps"), "wes_screen abre opciones")
abrir("compact", 1500, "panel")

-- ── Props inválidas ────────────────────────────────────────────────────

local invalidas = 0
walk(arbol, function(node)
	if node.__name == "label" and node.props.width ~= nil then
		invalidas += 1
	end
	if node.props.wrap ~= nil then
		invalidas += 1
	end
end)
check(invalidas == 0, "árbol: sin width en label ni wrap")

local sin_color = 0
walk(arbol, function(node)
	if node.__name == "label" and node.props.color == nil then
		sin_color += 1
	end
end)
check(sin_color == 0, "árbol: todo label tiene color por rol")

check(geometry().desired_entry ~= nil, "geometry: expone la entrada deseada")

-- ── Resultado ──────────────────────────────────────────────────────────

print(string.format("checks: %d, fallos: %d", pasos, #fallos))
for _, nombre in ipairs(fallos) do
	print("  FALLA: " .. nombre)
end
if #fallos > 0 then
	error("spec del panel en rojo")
end
