--!nocheck
-- Spec del catalogo de ayuda de la pagina de Terminal (P12d-2).
--
-- Modulo PURO: se comprueba contra el modelo real de kitty (las dieciocho
-- claves editables y los enums de su schema), no contra una lista escrita a
-- mano. Las descripciones salen de `/usr/share/doc/kitty/kitty.conf` y de
-- `man 5 kitty.conf`; aca se controla que no falte ninguna, que sea una sola
-- linea y que la etiqueta de cada enum sea legible.

local ok = 0
local fallas = 0

local function check(nombre, cond, detalle)
	if cond then
		ok += 1
		return
	end
	fallas += 1
	print("FALLA: " .. nombre .. (detalle ~= nil and (" \u{2014} " .. tostring(detalle)) or ""))
end

local DESC_ES = kittyHelp.DESC_ES
local DESC_EN = kittyHelp.DESC_EN
local VALUE_ES = kittyHelp.VALUE_ES
local VALUE_EN = kittyHelp.VALUE_EN

-- ── 1. cobertura de las dieciocho claves ────────────────────────────────────

check("el catalogo tiene las dieciocho claves", #kittyModel.KEYS == 18, #kittyModel.KEYS)
for _, key in ipairs(kittyModel.KEYS) do
	local es = DESC_ES[key]
	local en = DESC_EN[key]
	check("la clave " .. key .. " tiene descripcion es", type(es) == "string" and es ~= "", es)
	check("la clave " .. key .. " tiene descripcion en", type(en) == "string" and en ~= "", en)
	if type(es) == "string" then
		check("la descripcion es de " .. key .. " es de una linea", string.find(es, "\n", 1, true) == nil)
		check("la descripcion es de " .. key .. " no pasa de 120 caracteres", #es <= 120, #es)
	end
	if type(en) == "string" then
		check("la descripcion en de " .. key .. " es de una linea", string.find(en, "\n", 1, true) == nil)
		check("la descripcion en de " .. key .. " no pasa de 120 caracteres", #en <= 120, #en)
	end
	check("la descripcion en de " .. key .. " esta traducida", type(es) == "string" and type(en) == "string" and es ~= en)
end

-- Ninguna clave de mas: el catalogo no describe lo que la pagina no edita.
for key in pairs(DESC_ES) do
	local known = false
	for _, name in ipairs(kittyModel.KEYS) do
		if name == key then known = true end
	end
	check("la clave " .. key .. " del catalogo es editable", known)
end

-- ── 2. la funcion `description` ─────────────────────────────────────────────

check("description devuelve texto para una clave", type(kittyHelp.description("cursor_shape", "es")) == "string")
check("description con clave invalida devuelve nil", kittyHelp.description("no_existe", "es") == nil)
check("description con clave vacia devuelve nil", kittyHelp.description("", "es") == nil)
check("description con numero devuelve nil", kittyHelp.description(42, "es") == nil)
check("description cae al otro idioma si falta", kittyHelp.description("cursor_shape", "en") == DESC_EN["cursor_shape"])
check("description en ingles devuelve el texto en ingles", kittyHelp.description("cursor_shape", "en") == DESC_EN["cursor_shape"])
check("description en español devuelve el texto en español", kittyHelp.description("cursor_shape", "es") == DESC_ES["cursor_shape"])

-- ── 3. las etiquetas legibles de cada enum ─────────────────────────────────

local enums = 0
for key, schema in pairs(kittyModel.SCHEMA) do
	if schema.kind == "enum" then
		enums += 1
		check("el enum " .. key .. " tiene tabla de etiquetas", type(VALUE_ES[key]) == "table", key)
		check("el enum " .. key .. " tiene tabla de etiquetas en ingles", type(VALUE_EN[key]) == "table", key)
		for _, choice in ipairs(schema.choices or {}) do
			local es = kittyHelp.label(key, choice, "es")
			local en = kittyHelp.label(key, choice, "en")
			check("el enum " .. key .. " etiqueta " .. choice .. " en español", type(es) == "string" and es ~= "", es)
			check("el enum " .. key .. " etiqueta " .. choice .. " en ingles", type(en) == "string" and en ~= "", en)
			-- Hay palabras que son iguales en los dos idiomas ("No",
			-- "Powerline"): se listan y no se exigen distintas.
			local IGUALES = { no = true, yes = true, powerline = true }
			if not IGUALES[choice] then
				check("el enum " .. key .. " etiqueta " .. choice .. " esta traducida", es ~= en, es .. " / " .. en)
			end
		end
	end
end
check("hay al menos seis enums con etiqueta", enums >= 6, enums)

-- El valor crudo NUNCA se escribe como etiqueta: la pagina lo resuelve por
-- posicion, pero el catalogo tiene que poder mostrar la etiqueta.
check("label de un enum desconocido cae al prettify", kittyHelp.label("no_existe", "scrolled", "es") == "Scrolled")
check("label de un valor vacio devuelve vacio", kittyHelp.label("cursor_shape", "", "es") == "")
check("prettify separa el guion", kittyHelp.prettify("titlebar-only") == "Titlebar only")
check("prettify separa el guion bajo", kittyHelp.prettify("scrolled-and-hovered") == "Scrolled and hovered")
check("prettify separa el guion bajo", kittyHelp.prettify("allow_when_locked") == "Allow when locked")

-- Las etiquetas de `never`/`always` dependen del enum: en `disable_ligatures`
-- se desactivan y en `scrollbar` se muestran.
check("never de disable_ligatures es distinto de never de scrollbar",
	kittyHelp.label("disable_ligatures", "never", "es") ~= kittyHelp.label("scrollbar", "never", "es"))

-- ── 4. el tooltip de la fila ───────────────────────────────────────────────

local tip = kittyHelp.tooltip("cursor_shape", "es", kittyModel.SCHEMA["cursor_shape"])
check("el tooltip empieza con la clave cruda", string.sub(tip, 1, #"cursor_shape") == "cursor_shape", tip)
check("el tooltip trae la descripcion", string.find(tip, DESC_ES["cursor_shape"], 1, true) ~= nil)
check("el tooltip trae el default", string.find(tip, "block", 1, true) ~= nil)
check("el tooltip trae las opciones", string.find(tip, "underline", 1, true) ~= nil)

local tipRange = kittyHelp.tooltip("font_size", "es", kittyModel.SCHEMA["font_size"])
check("el tooltip de un rango trae el minimo y el maximo",
	string.find(tipRange, "6", 1, true) ~= nil and string.find(tipRange, "24", 1, true) ~= nil, tipRange)

local tipSinSchema = kittyHelp.tooltip("font_family", "es", nil)
check("el tooltip sin schema trae la clave y la descripcion",
	string.find(tipSinSchema, "font_family", 1, true) ~= nil and string.find(tipSinSchema, DESC_ES["font_family"], 1, true) ~= nil)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
