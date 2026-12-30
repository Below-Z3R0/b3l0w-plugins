--!nocheck
-- Spec del catalogo de ayuda de la pagina de Editor (P12d-2).
--
-- Modulo PURO: se comprueba contra el modelo real de neovim (las doce
-- opciones editables y su schema). Las descripciones salen de la ayuda
-- oficial instalada en la maquina (`/usr/share/nvim/runtime/doc/options.txt`).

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

local DESC_ES = neovimHelp.DESC_ES
local DESC_EN = neovimHelp.DESC_EN

-- ── 1. cobertura de las doce opciones ──────────────────────────────────────

check("el modelo tiene las doce opciones", #neovimModel.KEYS == 12, #neovimModel.KEYS)
for _, key in ipairs(neovimModel.KEYS) do
	local es = DESC_ES[key]
	local en = DESC_EN[key]
	check("la opcion " .. key .. " tiene descripcion es", type(es) == "string" and es ~= "", es)
	check("la opcion " .. key .. " tiene descripcion en", type(en) == "string" and en ~= "", en)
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

for key in pairs(DESC_ES) do
	local known = false
	for _, name in ipairs(neovimModel.KEYS) do
		if name == key then known = true end
	end
	check("la clave " .. key .. " del catalogo es editable", known)
end

-- ── 2. la funcion `description` ─────────────────────────────────────────────

check("description devuelve texto", type(neovimHelp.description("signcolumn", "es")) == "string")
check("description con clave invalida devuelve nil", neovimHelp.description("no_existe", "es") == nil)
check("description con clave vacia devuelve nil", neovimHelp.description("", "es") == nil)
check("description en español devuelve el texto en español", neovimHelp.description("signcolumn", "es") == DESC_ES["signcolumn"])
check("description en ingles devuelve el texto en ingles", neovimHelp.description("signcolumn", "en") == DESC_EN["signcolumn"])

-- ── 3. la etiqueta legible de `signcolumn` ─────────────────────────────────

local schema = neovimModel.SCHEMA["signcolumn"]
check("signcolumn es un enum del schema", schema.kind == "enum", schema.kind)
for _, choice in ipairs(schema.choices or {}) do
	local es = neovimHelp.label("signcolumn", choice, "es")
	local en = neovimHelp.label("signcolumn", choice, "en")
	check("signcolumn etiqueta " .. choice .. " en español", type(es) == "string" and es ~= "", es)
	check("signcolumn etiqueta " .. choice .. " en ingles", type(en) == "string" and en ~= "", en)
	-- "No" es igual en los dos idiomas: no se exige distinto.
	if choice ~= "no" then
		check("signcolumn etiqueta " .. choice .. " esta traducida", es ~= en, es .. " / " .. en)
	end
end
check("label de un enum desconocido cae al prettify", neovimHelp.label("no_existe", "yes", "es") == "Yes")
check("label de un valor vacio devuelve vacio", neovimHelp.label("signcolumn", "", "es") == "")
check("prettify separa el guion bajo", neovimHelp.prettify("relativenumber") == "Relativenumber")

-- ── 4. el tooltip de la fila ───────────────────────────────────────────────

local tip = neovimHelp.tooltip("signcolumn", "es", schema)
check("el tooltip empieza con la clave cruda", string.sub(tip, 1, #"signcolumn") == "signcolumn", tip)
check("el tooltip trae la descripcion", string.find(tip, DESC_ES["signcolumn"], 1, true) ~= nil)
check("el tooltip trae las opciones", string.find(tip, "auto", 1, true) ~= nil)

local tipRange = neovimHelp.tooltip("scrolloff", "es", neovimModel.SCHEMA["scrolloff"])
check("el tooltip de un rango trae el minimo y el maximo",
	string.find(tipRange, "0", 1, true) ~= nil and string.find(tipRange, "20", 1, true) ~= nil, tipRange)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
