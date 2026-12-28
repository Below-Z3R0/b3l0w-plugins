--!nocheck
-- Spec de la taxonomia de la pagina de Umbriel (P11): categorias, orden de
-- dominios, orden curado de subgrupos, solo lectura del teclado y plantillas.
-- Modulo puro: no toca ui, noctalia ni el host.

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

local t = taxonomy

-- ── categorias ──────────────────────────────────────────────────────────────
local cats = t.categories()
check("hay 6 categorias", #cats == 6, #cats)
local ids = {}
for _, c in ipairs(cats) do table.insert(ids, c.id) end
check("categorias en orden", table.concat(ids, ",") == "general,appearance,animation,input,layout,rules", table.concat(ids, ","))
check("la ultima es la de plantillas", cats[6].template == true and cats[6].hintKey == "umbriel.category.rules.hint")
check("solo la de plantillas tiene bajada", (function()
	for i = 1, 5 do
		if cats[i].hintKey ~= nil then return false end
	end
	return true
end)())
check("categories() devuelve copia", (function()
	local copy = t.categories()
	table.remove(copy)
	return #t.categories() == 6 and #copy == 5
end)())

-- ── orden de dominios ───────────────────────────────────────────────────────
local order = t.domainOrder()
check("16 dominios en la taxonomia", #order == 16, #order)
local expect = "general,workspaces,events,screencast,appearance,colors,effects,animation,input,layout,overview,hot_corners,window_rule[],scratchpad[],workspace[],layer_rule[]"
check("domainOrder en el orden de la tabla", table.concat(order, ",") == expect, table.concat(order, ","))
local seen = {}
local dup = false
for _, d in ipairs(order) do
	if seen[d] then dup = true end
	seen[d] = true
end
check("sin dominios repetidos", not dup)
-- Todos los dominios del fixture (medidos) estan en la taxonomia.
for domain in pairs(umbFixture.snapshot.values) do
	local first = string.match(tostring(domain), "^[^%.]+")
	if seen[first] == nil then dup = true end
end
-- Los dominios del snapshot son todos conocidos (el bucle anterior los revisa).
check("los dominios del fixture estan en la taxonomia", not dup)

check("categoryOf(colors) = appearance", t.categoryOf("colors") == "appearance")
check("categoryOf(hot_corners) = layout", t.categoryOf("hot_corners") == "layout")
check("categoryOf(window_rule[]) = rules", t.categoryOf("window_rule[]") == "rules")
check("categoryOf de desconocido = nil", t.categoryOf("inventado") == nil)

-- ── claves i18n ─────────────────────────────────────────────────────────────
check("domainLabelKey quita []", t.domainLabelKey("window_rule[]") == "umbriel.domain.window_rule", t.domainLabelKey("window_rule[]"))
check("domainLabelKey de un dominio comun", t.domainLabelKey("colors") == "umbriel.domain.colors")
check("domainIntroKey quita []", t.domainIntroKey("scratchpad[]") == "umbriel.domain.intro.scratchpad", t.domainIntroKey("scratchpad[]"))
check("domainIntroKey de general", t.domainIntroKey("general") == "umbriel.domain.intro.general")
check("categoryLabelKey", t.categoryLabelKey("rules") == "umbriel.category.rules.label", t.categoryLabelKey("rules"))
check("categoryLabelKey desconocida", t.categoryLabelKey("x") == "umbriel.category.x")
check("categoryHintKey de rules", t.categoryHintKey("rules") == "umbriel.category.rules.hint")
check("categoryHintKey de appearance = nil", t.categoryHintKey("appearance") == nil)

-- ── plantillas ──────────────────────────────────────────────────────────────
check("window_rule[] es plantilla", t.isTemplateDomain("window_rule[]") == true)
check("input no es plantilla", t.isTemplateDomain("input") == false)

-- ── subgrupos ───────────────────────────────────────────────────────────────
check("relativeGroup(input, input.mouse) = mouse", t.relativeGroup("input", "input.mouse") == "mouse")
check("relativeGroup(input, input) = raiz", t.relativeGroup("input", "input") == "")
check("relativeGroup(input, '') = raiz", t.relativeGroup("input", "") == "")

local anim = t.groupOrder("animation")
check("groupOrder(animation) arranca en la raiz", anim[1] == "", anim[1])
local function pos(list, value)
	for i, v in ipairs(list) do
		if v == value then return i end
	end
	return nil
end
check("animation: windows_in antes que border", (pos(anim, "windows_in") or 99) < (pos(anim, "border") or 0))
check("animation: la raiz primero", (pos(anim, "") or 99) == 1)
local inputOrder = t.groupOrder("input")
check("input: focus antes que cursor", (pos(inputOrder, "focus") or 99) < (pos(inputOrder, "cursor") or 0))
check("input: touchpad antes que tablet", (pos(inputOrder, "touchpad") or 99) < (pos(inputOrder, "tablet") or 0))
check("input: keyboard antes que device[]", (pos(inputOrder, "keyboard") or 99) < (pos(inputOrder, "device[]") or 0))
local layoutOrder = t.groupOrder("layout")
check("layout: master antes que dwindle", (pos(layoutOrder, "master") or 99) < (pos(layoutOrder, "dwindle") or 0))
-- Extra desconocido va al final, alfabetico y sin duplicar.
local withExtra = t.groupOrder("animation", { "zzz", "aaa", "border" })
check("extra desconocido al final", withExtra[#withExtra] == "zzz" and withExtra[#withExtra - 1] == "aaa", table.concat(withExtra, ","))
check("extra ya conocido no se duplica", (function()
	local count = 0
	for _, v in ipairs(withExtra) do
		if v == "border" then count += 1 end
	end
	return count == 1
end)())
check("dominio sin tabla arranca en raiz", t.groupOrder("events")[1] == "")

-- groupsOf: subgrupos presentes, relativos y sin repetir.
local rows = {
	{ key = "animation.border.curve", group = "animation.border" },
	{ key = "animation.border.enabled", group = "animation.border" },
	{ key = "animation.windows_in.style", group = "animation.windows_in" },
	{ key = "animation.curve", group = "animation" },
}
local groups = t.groupsOf("animation", rows)
check("groupsOf devuelve 3 subgrupos", #groups == 3, #groups)
check("groupsOf relativiza la raiz", pos(groups, "") ~= nil)

-- sortRows: curado + clave alfabetica dentro del grupo.
local sorted = t.sortRows("animation", rows)
local function keyAt(i) return sorted[i] and sorted[i].key or "" end
check("sortRows: raiz primero", keyAt(1) == "animation.curve", keyAt(1))
check("sortRows: windows_in antes que border", keyAt(2) == "animation.windows_in.style", keyAt(2))
check("sortRows: dentro del grupo ordena por clave", keyAt(3) == "animation.border.curve" and keyAt(4) == "animation.border.enabled", keyAt(3) .. "," .. keyAt(4))
-- Un subgrupo que la tabla no conoce va al final.
local extraRows = {
	{ key = "animation.zzz.a", group = "animation.zzz" },
	{ key = "animation.border.curve", group = "animation.border" },
}
local sortedExtra = t.sortRows("animation", extraRows)
check("sortRows: subgrupo desconocido al final", sortedExtra[1].key == "animation.border.curve" and sortedExtra[2].key == "animation.zzz.a")
check("sortRows no muta la entrada", #rows == 4 and rows[1].key == "animation.border.curve")

-- ── solo lectura ────────────────────────────────────────────────────────────
check("readOnlyKey(input.keyboard.layout) = true", t.readOnlyKey("input.keyboard.layout") == true)
check("readOnlyKey(input.keyboard.track_layout) = true", t.readOnlyKey("input.keyboard.track_layout") == true)
check("readOnlyKey(input.keyboardX) = false", t.readOnlyKey("input.keyboardX") == false)
check("readOnlyKey(input.keyboard) = false", t.readOnlyKey("input.keyboard") == false)
check("readOnlyKey(input.cursor.size) = false", t.readOnlyKey("input.cursor.size") == false)
check("readOnlyKey(animation.windows_in.style) = false", t.readOnlyKey("animation.windows_in.style") == false)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
