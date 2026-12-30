--!nocheck
-- Spec del catalogo de ayuda de la pagina de atajos (P12d-2).
--
-- Modulo PURO: las descripciones de los campos del formulario salen de la
-- documentacion oficial de Umbriel (docs.noctalia.dev/umbriel/keybinds/).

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

local DESC_ES = keybindsHelp.DESC_ES
local DESC_EN = keybindsHelp.DESC_EN

-- Los campos del formulario de atajos y los de atajos globales.
local CAMPOS = {
	"chord", "action", "submap", "repeat", "release", "cooldown_ms",
	"allow_when_inhibited", "allow_when_locked", "app", "id",
}

check("el catalogo tiene los diez campos", #CAMPOS == 10, #CAMPOS)
for _, field in ipairs(CAMPOS) do
	local es = DESC_ES[field]
	local en = DESC_EN[field]
	check("el campo " .. field .. " tiene descripcion es", type(es) == "string" and es ~= "", es)
	check("el campo " .. field .. " tiene descripcion en", type(en) == "string" and en ~= "", en)
	if type(es) == "string" then
		check("la descripcion es de " .. field .. " es de una linea", string.find(es, "\n", 1, true) == nil)
		check("la descripcion es de " .. field .. " no pasa de 120 caracteres", #es <= 120, #es)
	end
	if type(en) == "string" then
		check("la descripcion en de " .. field .. " es de una linea", string.find(en, "\n", 1, true) == nil)
		check("la descripcion en de " .. field .. " no pasa de 120 caracteres", #en <= 120, #en)
	end
	check("la descripcion en de " .. field .. " esta traducida", type(es) == "string" and type(en) == "string" and es ~= en)
end

for key in pairs(DESC_ES) do
	local known = false
	for _, field in ipairs(CAMPOS) do
		if field == key then known = true end
	end
	check("la clave " .. key .. " del catalogo es un campo del formulario", known)
end

check("description devuelve texto", type(keybindsHelp.description("chord", "es")) == "string")
check("description con clave invalida devuelve nil", keybindsHelp.description("no_existe", "es") == nil)
check("description con clave vacia devuelve nil", keybindsHelp.description("", "es") == nil)
check("description en español devuelve el texto en español", keybindsHelp.description("chord", "es") == DESC_ES["chord"])
check("description en ingles devuelve el texto en ingles", keybindsHelp.description("chord", "en") == DESC_EN["chord"])

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
