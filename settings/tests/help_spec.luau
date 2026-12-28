--!nocheck
-- Spec del catalogo de ayuda de Umbriel (P12b): las 494 claves reales del
-- snapshot estan en el fixture; cada clave escalar tiene descripcion en es y
-- en; las plantillas se resuelven por alias o sufijo; paridad es/en.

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

check("el fixture de claves reales tiene 494", #umbKeys == 494, #umbKeys)
check("hay 301 claves escalares (sin plantilla)", (function()
	local n = 0
	for _, key in ipairs(umbKeys) do
		if string.find(key, "[]", 1, true) == nil then n += 1 end
	end
	return n == 301
end)())

-- La clave completa esta en el catalogo (escalares).
local descEs = help.DESC_ES
local descEn = help.DESC_EN
local function has(table_, key): boolean
	local value = table_[key]
	return type(value) == "string" and value ~= ""
end

-- Paridad es/en: mismas claves en los dos idiomas.
local countEs, countEn, missingEn = 0, 0, 0
for key in pairs(descEs) do
	countEs += 1
	if not has(descEn, key) then missingEn += 1 end
end
for _ in pairs(descEn) do countEn += 1 end
check("paridad es/en de DESC: mismas claves", countEs == countEn and missingEn == 0, tostring(countEs) .. "/" .. tostring(countEn))
check("el catalogo cubre 301 escalares", countEs == 301, countEs)

-- Descripciones no vacias y acotadas (<=140 chars en el catalogo).
local longEs, longEn, empty = 0, 0, 0
for key, text in pairs(descEs) do
	if text == "" then empty += 1 end
	if #text > 120 then longEs += 1 end
	if #(descEn[key] or "") > 120 then longEn += 1 end
end
check("ninguna descripcion es vacia", empty == 0, empty)
check("las descripciones es entran en 120 chars", longEs == 0, longEs)
check("las descripciones en entran en 120 chars", longEn == 0, longEn)

-- Cobertura de las 494 claves: todas resuelven por describe() en es y en.
local unresolved, noDescription, noSuffix = 0, 0, 0
local scalarSinDesc = {}
for _, key in ipairs(umbKeys) do
	if help.describe(key, "es") == nil or help.describe(key, "en") == nil then
		unresolved += 1
		table.insert(scalarSinDesc, key)
	end
end
check("las 494 claves tienen describe() en es y en", unresolved == 0, unresolved)
if unresolved > 0 then
	for i = 1, math.min(#scalarSinDesc, 10) do print("  sin texto: " .. scalarSinDesc[i]) end
end

-- Toda clave escalar tiene descripcion en DESC_ES/DESC_EN (no por sufijo).
for _, key in ipairs(umbKeys) do
	if string.find(key, "[]", 1, true) == nil then
		if not has(descEs, key) then noDescription += 1 end
		if not has(descEn, key) then noDescription += 1 end
	end
end
check("toda clave escalar esta en DESC_ES y DESC_EN", noDescription == 0, noDescription)

-- Plantillas: alias (sin `dominio[].`) o sufijo.
local tplAlias, tplSuffix = 0, 0
for _, key in ipairs(umbKeys) do
	if string.find(key, "[]", 1, true) ~= nil then
		local bare = string.sub(key, string.find(key, "].", 1, true) + 2)
		if not has(descEs, key) then
			if has(descEs, bare) then
				tplAlias += 1
			else
				tplSuffix += 1
			end
		end
	end
end
check("las plantillas se resuelven por alias o sufijo", tplAlias + tplSuffix > 0, tplAlias + tplSuffix)
check("alias de plantilla resuelve (workspace[].layout.gap)", help.description("workspace[].layout.gap", "es") == help.DESC_ES["layout.gap"])
check("sufijo de plantilla resuelve (window_rule[].blur)", help.bySuffix("window_rule[].blur", "es") ~= nil)
check("sufijo compuesto resuelve (window_rule[].match.is_dialog)", help.bySuffix("window_rule[].match.is_dialog", "en") ~= nil)

-- description() con fallback de idioma y nil para claves desconocidas.
check("description exacta es", help.description("appearance.blur.enabled", "es") == descEs["appearance.blur.enabled"])
check("description exacta en", help.description("appearance.blur.enabled", "en") == descEn["appearance.blur.enabled"])
check("description usa en si no hay es", help.description("appearance.blur.enabled", "fr") == descEn["appearance.blur.enabled"])
check("description inexistente es nil", help.description("no.existe.esta_clave", "es") == nil)
check("description vacia es nil", help.description("", "es") == nil)
check("describe cae a suffix", help.describe("window_rule[].blur", "es") ~= nil)
check("describe devuelve nil en clave rara sin sufijo", help.describe("dominio.misterio_zzz", "es") == nil)

-- bySuffix: ultimo segmento y dos ultimos.
check("bySuffix enabled es", help.bySuffix("input.device[].enabled", "es") == help.SUF_ES["enabled"])
check("bySuffix enabled en", help.bySuffix("input.device[].enabled", "en") == help.SUF_EN["enabled"])
check("bySuffix devuelve nil sin sufijo conocido", help.bySuffix("x.misterio_zzz", "es") == nil)

-- Contale comportamiento que importa al usuario: busqueda por descripcion.
check("la descripcion de blur.enabled habla de desenfoque", string.find(string.lower(help.describe("appearance.blur.enabled", "es") or ""), "desenfoque", 1, true) ~= nil)
check("la descripcion de corner_radius habla de esquinas", string.find(string.lower(help.describe("appearance.corner_radius", "es") or ""), "esquina", 1, true) ~= nil)
check("la descripcion de duration_ms habla de ms", string.find(string.lower(help.describe("animation.border.duration_ms", "es") or ""), "ms", 1, true) ~= nil)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
