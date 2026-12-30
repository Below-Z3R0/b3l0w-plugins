--!nocheck
-- Spec del modelo puro de Teclado (P9a): parseo del `evdev.lst` real, el CSV
-- de Umbriel, la salida de `umbriel keyboard-layouts` y las validaciones de
-- las ocho claves de `input.keyboard`.
--
-- Formato real medido de `/usr/share/X11/xkb/rules/evdev.lst` (recortado):
--   ! model
--   pc86            Generic 86-key PC
--     pc101         Generic 101-key PC
--   ! layout
--   latam           Spanish (Latin American)
--     us            English (US)
--   ! variant
--   nodeadkeys      latam: Spanish (Latin American, no dead keys)
--     dvorak        latam: Spanish (Latin American, Dvorak)
--   ! option
--   grp             Switching to another layout
--     grp:alt_shift_toggle    Alt+Shift toggles the layout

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

local M = kbModel

-- ── 1. el catalogo de XKB ───────────────────────────────────────────────────

local EVDEV = [[
! model
pc86            Generic 86-key PC
  pc101         Generic 101-key PC
  pc105         Generic 105-key PC
! layout
latam           Spanish (Latin American)
  us            English (US)
  de            German
! variant
nodeadkeys      latam: Spanish (Latin American, no dead keys)
  dvorak        latam: Spanish (Latin American, Dvorak)
  nodeadkeys    us: English (US, no dead keys)
! option
grp             Switching to another layout
  grp:alt_shift_toggle    Alt+Shift toggles the layout
  nodeadkeys    No dead keys
]]

local catalogo = M.parseEvdevLst(EVDEV)
check("los modelos se listan", #catalogo.models == 3, #catalogo.models)
check("el modelo tiene su descripcion", catalogo.models[1].id == "pc86" and catalogo.models[1].desc == "Generic 86-key PC")
check("los layouts se listan", #catalogo.layouts == 3, #catalogo.layouts)
check("el layout tiene su descripcion", catalogo.layouts[1].id == "latam" and catalogo.layouts[1].desc == "Spanish (Latin American)")
check("las variantes se listan", #catalogo.variants == 3, #catalogo.variants)
check("la variante trae su layout", catalogo.variants[1].layout == "latam", catalogo.variants[1].layout)
check("la variante trae su descripcion", catalogo.variants[1].desc == "Spanish (Latin American, no dead keys)", catalogo.variants[1].desc)
check("las opciones se listan", #catalogo.options == 3, #catalogo.options)
check("la opcion con dos puntos no se parte", catalogo.options[2].id == "grp:alt_shift_toggle", catalogo.options[2].id)
check("las variantes se agrupan por layout", #catalogo.variantsByLayout.latam == 2, catalogo.variantsByLayout.latam and #catalogo.variantsByLayout.latam)
check("las variantes de us son suyas", #catalogo.variantsByLayout.us == 1, catalogo.variantsByLayout.us and #catalogo.variantsByLayout.us)
check("un layout sin variantes tiene lista vacia", #(catalogo.variantsByLayout.de or {}) == 0)

local vacio = M.parseEvdevLst("")
check("un archivo vacio no rompe", type(vacio) == "table" and #vacio.layouts == 0)
local nada = M.parseEvdevLst(nil)
check("un archivo que no es texto no rompe", type(nada) == "table" and #nada.layouts == 0)

-- El parseo por tramos da el mismo catalogo que el de una sola vez.
local state = M.newState()
local pos = 1
local done = false
local tramos = 0
while not done do
	local chunk = M.parseChunk(EVDEV, pos, 3, state)
	state = chunk.state
	pos = chunk.pos
	done = chunk.done
	tramos += 1
end
check("el parseo por tramos termina", done)
check("el parseo por tramos hace varios tramos", tramos > 3, tramos)
check("el parseo por tramos da los mismos layouts", #state.layouts == #catalogo.layouts, #state.layouts)
check("el parseo por tramos da las mismas variantes", #state.variants == #catalogo.variants, #state.variants)
check("el parseo por tramos da las mismas opciones", #state.options == #catalogo.options, #state.options)

-- La descripcion de un layout y el id por descripcion (el compositor
-- devuelve nombres, no ids).
check("la descripcion incluye el id", M.describeLayout("latam", catalogo) == "latam — Spanish (Latin American)", M.describeLayout("latam", catalogo))
check("un id desconocido se muestra solo", M.describeLayout("zzz", catalogo) == "zzz")
check("un layout vacio no tiene descripcion", M.describeLayout("", catalogo) == "")
check("el id por descripcion funciona", M.idByDescription("English (US)", catalogo) == "us", M.idByDescription("English (US)", catalogo))
check("una descripcion desconocida no inventa un id", M.idByDescription("Klingon", catalogo) == "")
check("las variantes de un layout se listan", #M.variantsFor(catalogo, "latam") == 2, #M.variantsFor(catalogo, "latam"))
check("un layout sin variantes no da nada", #M.variantsFor(catalogo, "de") == 0)
check("un layout vacio no da variantes", #M.variantsFor(catalogo, "") == 0)

-- ── 2. el CSV de Umbriel ────────────────────────────────────────────────────

check("el CSV se parte", #M.splitCsv("us,de") == 2, #M.splitCsv("us,de"))
check("el CSV ignora los espacios", M.splitCsv(" us , de ")[1] == "us", M.splitCsv(" us , de ")[1])
check("el CSV vacio no da entradas", #M.splitCsv("") == 0)
check("el CSV con comas sueltas se limpia", #M.splitCsv("us,,de,") == 2, #M.splitCsv("us,,de,"))
check("el CSV se arma", M.joinCsv({ "us", "de" }) == "us,de", M.joinCsv({ "us", "de" }))
check("el CSV arma una sola entrada", M.joinCsv({ "us" }) == "us")
check("el CSV de nada es vacio", M.joinCsv({}) == "")
check("el CSV descarta las entradas vacias", M.joinCsv({ "us", "", "de" }) == "us,de")
check("el CSV ida y vuelta", M.joinCsv(M.splitCsv("us,de")) == "us,de")

-- ── 3. los layouts activos ──────────────────────────────────────────────────

local activos = M.parseLayouts("* Spanish (Latin American)\n  English (US)\n")
check("los layouts activos se listan", #activos.names == 2, #activos.names)
check("el activo es el primero con asterisco", activos.active == 1, activos.active)
check("el nombre del activo se lee", activos.names[1] == "Spanish (Latin American)", activos.names[1])
check("el conteo se lee", activos.count == 2, activos.count)

local segundo = M.parseLayouts("Spanish (Latin American)\n* English (US)\n")
check("el activo puede ser el segundo", segundo.active == 2, segundo.active)

local uno = M.parseLayouts("* Spanish (Latin American)\n")
check("un solo layout activo", uno.active == 1 and uno.count == 1, uno.count)
local sinActivo = M.parseLayouts("Spanish (Latin American)\n")
check("sin asterisco no hay activo", sinActivo.active == nil, sinActivo.active)
check("una salida vacia no rompe", M.parseLayouts("").count == 0)

-- ── 4. las validaciones de las ocho claves ──────────────────────────────────

-- Layout: UN id del catalogo. Un CSV NO se acepta (H-08).
check("un layout del catalogo es valido", M.validateField("layout", "latam", catalogo).ok == true)
check("un layout con dos ids se rechaza", M.validateField("layout", "latam,us", catalogo).ok == false)
check("el motivo del layout CSV es layout-csv", M.validateField("layout", "latam,us", catalogo).reason == "layout-csv",
	M.validateField("layout", "latam,us", catalogo).reason)
check("un layout inexistente se rechaza", M.validateField("layout", "zzz", catalogo).ok == false)
check("el motivo del layout dice el id", M.validateField("layout", "zzz", catalogo).reason == "layout:zzz", M.validateField("layout", "zzz", catalogo).reason)
check("un layout vacio es valido", M.validateField("layout", "", catalogo).ok == true)

-- Variante: UN id, del layout configurado.
check("la variante del layout es valida", M.validateField("variant", "nodeadkeys", catalogo, { layout = "latam" }).ok == true)
check("la variante de otro layout se rechaza", M.validateField("variant", "dvorak", catalogo, { layout = "us" }).ok == false)
check("el motivo de la variante dice el layout", M.validateField("variant", "dvorak", catalogo, { layout = "us" }).reason == "variant:us:dvorak", M.validateField("variant", "dvorak", catalogo, { layout = "us" }).reason)
check("una variante CSV se rechaza", M.validateField("variant", "nodeadkeys,nodeadkeys", catalogo, { layout = "latam" }).ok == false)
check("el motivo de la variante CSV es variant-csv", M.validateField("variant", "nodeadkeys,dvorak", catalogo, { layout = "latam" }).reason == "variant-csv",
	M.validateField("variant", "nodeadkeys,dvorak", catalogo, { layout = "latam" }).reason)
check("una variante vacia es valida", M.validateField("variant", "", catalogo, { layout = "latam" }).ok == true)
check("el layout de contexto en CSV se normaliza al primero",
	M.validateField("variant", "nodeadkeys", catalogo, { layout = "latam,us" }).ok == true,
	M.validateField("variant", "nodeadkeys", catalogo, { layout = "latam,us" }).reason)
check("el layout de contexto en CSV no toma el segundo",
	M.validateField("variant", "dvorak", catalogo, { layout = "us,latam" }).ok == false,
	M.validateField("variant", "dvorak", catalogo, { layout = "us,latam" }).reason)

-- Opciones: cada id tiene que existir en el catalogo.
check("una opcion del catalogo es valida", M.validateField("options", "grp:alt_shift_toggle", catalogo).ok == true)
check("varias opciones son validas", M.validateField("options", "grp,nodeadkeys", catalogo).ok == true)
check("una opcion inexistente se rechaza", M.validateField("options", "zzz", catalogo).ok == false)
check("el motivo de la opcion dice el id", M.validateField("options", "zzz", catalogo).reason == "option:zzz", M.validateField("options", "zzz", catalogo).reason)

-- Modelo: del catalogo o vacio (auto).
check("un modelo del catalogo es valido", M.validateField("model", "pc105", catalogo).ok == true)
check("un modelo inexistente se rechaza", M.validateField("model", "zzz", catalogo).ok == false)
check("un modelo vacio es valido (auto)", M.validateField("model", "", catalogo).ok == true)

-- Repeticion: los rangos del schema (0-1000 y 0-10000).
check("una velocidad de 25 es valida", M.validateField("repeat_rate", 25, catalogo).ok == true)
check("una velocidad de 0 es valida", M.validateField("repeat_rate", 0, catalogo).ok == true)
check("una velocidad de 1000 es valida", M.validateField("repeat_rate", 1000, catalogo).ok == true)
check("una velocidad de 1001 se rechaza", M.validateField("repeat_rate", 1001, catalogo).ok == false)
check("una velocidad negativa se rechaza", M.validateField("repeat_rate", -1, catalogo).ok == false)
check("el motivo del rango es 'range'", M.validateField("repeat_rate", 1001, catalogo).reason == "range")
check("una demora de 600 es valida", M.validateField("repeat_delay", 600, catalogo).ok == true)
check("una demora de 10000 es valida", M.validateField("repeat_delay", 10000, catalogo).ok == true)
check("una demora de 10001 se rechaza", M.validateField("repeat_delay", 10001, catalogo).ok == false)
check("una demora negativa se rechaza", M.validateField("repeat_delay", -1, catalogo).ok == false)
check("un numero no entero se rechaza", M.validateField("repeat_rate", 12.5, catalogo).ok == false)
check("el motivo del entero es 'int'", M.validateField("repeat_rate", 12.5, catalogo).reason == "int")

-- NumLock: booleano.
check("numlock en true es valido", M.validateField("numlock_toggle", true, catalogo).ok == true)
check("numlock en false es valido", M.validateField("numlock_toggle", false, catalogo).ok == true)
check("numlock con texto se rechaza", M.validateField("numlock_toggle", "yes", catalogo).ok == false)

-- Track layout: el enum del schema.
check("track global es valido", M.validateField("track_layout", "global", catalogo).ok == true)
check("track window es valido", M.validateField("track_layout", "window", catalogo).ok == true)
check("track inválido se rechaza", M.validateField("track_layout", "bogus", catalogo).ok == false)
check("el motivo del track dice el valor", M.validateField("track_layout", "bogus", catalogo).reason == "track:bogus", M.validateField("track_layout", "bogus", catalogo).reason)

-- Una clave que no existe en la pagina se rechaza.
check("una clave desconocida se rechaza", M.validateField("brightness", 10, catalogo).ok == false)
check("el motivo de la clave desconocida la nombra", M.validateField("brightness", 10, catalogo).reason == "unknown:brightness")

-- El valor escrito es del tipo del schema.
check("el texto de un int se vuelve numero", M.parseValue("repeat_rate", "25") == 25, M.parseValue("repeat_rate", "25"))
check("el texto de un bool se vuelve booleano", M.parseValue("numlock_toggle", "true") == true, M.parseValue("numlock_toggle", "true"))
check("el texto de un string se recorta", M.parseValue("layout", " latam ") == "latam", M.parseValue("layout", " latam "))
check("un numero no entero se conserva (la validacion lo rechaza)", M.parseValue("repeat_rate", "25.9") == 25.9, M.parseValue("repeat_rate", "25.9"))
check("un texto que no es numero no se inventa", M.parseValue("repeat_rate", "abc") == nil)

-- ── 5. H-08: layout y variante son UN id cada uno ──────────────────────────
--
-- `input.keyboard.layout` es un string SIMPLE en el schema de Umbriel y el
-- compositor aplica SOLO el primero de una lista: un CSV ("latam,gb") pierde
-- el segundo en silencio. El modelo lee un CSV viejo (para avisar) pero
-- NUNCA escribe uno.

check("el primer id de un CSV es el que aplica", M.singleId("latam,gb") == "latam", M.singleId("latam,gb"))
check("un id solo queda igual", M.singleId("latam") == "latam", M.singleId("latam"))
check("un valor vacio no da id", M.singleId("") == "", M.singleId(""))
check("un valor que no es texto no da id", M.singleId(nil) == "", M.singleId(nil))
check("el CSV se normaliza con espacios", M.singleId(" latam , gb ") == "latam", M.singleId(" latam , gb "))

check("un CSV de layouts no deja sobrantes", #M.extraIds("latam") == 0, #M.extraIds("latam"))
check("un CSV de layouts deja el que sobra", #M.extraIds("latam,gb") == 1, #M.extraIds("latam,gb"))
check("el sobrante es el segundo id", M.extraIds("latam,gb")[1] == "gb", M.extraIds("latam,gb")[1])
check("los sobrantes son todos menos el primero", #M.extraIds("latam,gb,de") == 2, #M.extraIds("latam,gb,de"))
check("un valor vacio no deja sobrantes", #M.extraIds("") == 0, #M.extraIds(""))

-- La variante que corresponde a un layout (o vacia si no corresponde).
check("la variante del layout se conserva", M.variantFor("latam", "nodeadkeys", catalogo) == "nodeadkeys",
	M.variantFor("latam", "nodeadkeys", catalogo))
check("la variante de otro layout se vacia", M.variantFor("us", "dvorak", catalogo) == "",
	M.variantFor("us", "dvorak", catalogo))
check("sin layout la variante se vacia", M.variantFor("", "nodeadkeys", catalogo) == "",
	M.variantFor("", "nodeadkeys", catalogo))
check("sin variante queda vacia", M.variantFor("latam", "", catalogo) == "",
	M.variantFor("latam", "", catalogo))

-- ── 6. el filtro del picker ────────────────────────────────────────────────

local filtrado = M.filter(catalogo.layouts, "eng")
check("el filtro busca por descripcion", #filtrado == 1, #filtrado)
check("el filtro devuelve la entrada", filtrado[1].id == "us", filtrado[1] and filtrado[1].id)
check("el filtro por id funciona", #M.filter(catalogo.layouts, "lat") == 1)
check("el filtro sin terms devuelve todo", #M.filter(catalogo.layouts, "") == #catalogo.layouts)
check("el filtro que no matchea devuelve nada", #M.filter(catalogo.layouts, "zzz") == 0)
check("el filtro pide todos los terms", #M.filter(catalogo.layouts, "spanish latin") == 1, #M.filter(catalogo.layouts, "spanish latin"))
check("el filtro es case-insensitive", #M.filter(catalogo.layouts, "SPANISH") == 1)

-- ── 7. el multiselect de opciones y el indice del picker ────────────────────

check("marcar agrega la opcion", M.joinCsv(M.toggleOption({}, "grp")) == "grp")
check("desmarcar saca la opcion", M.joinCsv(M.toggleOption({ "grp", "nodeadkeys" }, "grp")) == "nodeadkeys")
check("marcar una que ya esta no la duplica", M.joinCsv(M.toggleOption({ "grp" }, "grp")) == "")

check("el indice avanza", M.step(1, 5, 1) == 2, M.step(1, 5, 1))
check("el indice da la vuelta", M.step(5, 5, 1) == 1, M.step(5, 5, 1))
check("el indice atras da la vuelta", M.step(1, 5, -1) == 5, M.step(1, 5, -1))
check("el indice fuera de rango se ajusta", M.step(9, 5, 1) == 2, M.step(9, 5, 1))
check("sin entradas no hay indice", M.step(1, 0, 1) == 0, M.step(1, 0, 1))

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
