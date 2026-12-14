--!nocheck
-- Spec de los modelos puros de tienda y actualizaciones (016).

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

local S = storeModel
local U = updatesModel

-- ── tienda: categorias y nombres ───────────────────────────────────────────

check("cuatro categorias", #S.CATEGORIES == 4, #S.CATEGORIES)
for _, cat in ipairs({ "apps", "plugins", "services", "system" }) do
	check("categoria valida: " .. cat, S.validCategory(cat))
	check("clave i18n de pestana: " .. cat, S.tabKey(cat) == "store.tab." .. cat, S.tabKey(cat))
end
check("categoria desconocida rechazada", not S.validCategory("juegos"))
check("tabKey cae en apps", S.tabKey("juegos") == "store.tab.apps")

check("nombre simple valido", S.validName("btop"))
check("nombre con guion y punto valido", S.validName("b3l0w-cli.extra"))
check("nombre con espacio rechazado", not S.validName("bt op"))
check("nombre con barra rechazado", not S.validName("../etc"))
check("nombre vacio rechazado", not S.validName(""))
check("nombre con shell rechazado", not S.validName("x;rm"))
check("nombre largo rechazado", not S.validName(string.rep("a", 90)))

-- ── tienda: normalizacion ──────────────────────────────────────────────────

local payload = {
	ok = true,
	items = {
		{ name = "kitty", version = "0.40", installed = true, description = "Terminal" },
		{ name = "btop", description = "Monitor" },
		{ id = "waybar", version = "1.12", source = "pacman" },
		{ name = "kitty", version = "0.41" }, -- duplicado: se conserva el primero
		{ name = "" },
		"basura",
	},
}
local list = S.items(payload)
check("items descarta invalidos y duplicados", #list == 3, #list)
check("orden alfabetico por nombre", list[1].name == "btop" and list[2].name == "kitty" and list[3].name == "waybar")
check("kitty instalado", list[2].installed == true and list[2].state == "installed")
check("btop disponible", list[1].installed == false and list[1].state == "available")
check("source pacman pide sudo", list[3].needsSudo == true)
check("canInstall/canUninstall", S.canInstall(list[1]) and not S.canUninstall(list[1]) and S.canUninstall(list[2]))
check("stateKey instalado", S.stateKey(list[2]) == "store.state.installed")
check("stateKey disponible", S.stateKey(list[1]) == "store.state.available")
check("items con ok:false da vacio", #S.items({ ok = false, items = { { name = "x" } } }) == 0)
check("items sin payload da vacio", #S.items(nil) == 0)

-- ── tienda: busqueda en memoria ────────────────────────────────────────────

check("filter vacio devuelve todo", #S.filter(list, "") == 3)
check("filter por nombre", #S.filter(list, "KIT") == 1 and S.filter(list, "KIT")[1].name == "kitty")
check("filter por descripcion", #S.filter(list, "monitor") == 1 and S.filter(list, "monitor")[1].name == "btop")
check("filter por version", #S.filter(list, "1.12") == 1 and S.filter(list, "1.12")[1].name == "waybar")
check("filter sin coincidencias da vacio", #S.filter(list, "zzz") == 0)
check("find por nombre", S.find(list, "waybar") ~= nil and S.find(list, "nope") == nil)
check("count", S.count(list) == 3)
check("canal valido", S.validChannel("stable") and S.validChannel("edge") and not S.validChannel("beta"))

-- ── actualizaciones: check ─────────────────────────────────────────────────

local checkPayload = {
	ok = true,
	available = {
		{ name = "kitty", current = "0.40", version = "0.41" },
		"btop 1.4",
		{ name = "nope", version = "2" },
	},
}
local parsed = U.check(checkPayload)
check("check ordena y normaliza", parsed.count == 3, parsed.count)
check("check primer item btop", parsed.items[1].name == "btop" and parsed.items[1].current == "" and parsed.items[1].target == "1.4")
check("check kitty current/target", parsed.items[2].name == "kitty" and parsed.items[2].current == "0.40" and parsed.items[2].target == "0.41")
check("availableCount sobre payload", U.availableCount({ check = checkPayload }) == 3)
check("availableCount vacio", U.availableCount(nil) == 0)
check("check con ok:false da vacio", U.check({ ok = false, available = { "x" } }).count == 0)
check("seccion valida", U.validSection("check") and U.validSection("channel") and not U.validSection("upgrade"))

-- ── actualizaciones: doctor y canal ────────────────────────────────────────

local doc = U.doctor({ ok = true, checks = {
	{ name = "backend", ok = true, detail = "listo" },
	{ name = "sudo", ok = false, detail = "sin tty" },
	{ name = "red", pass = true },
	{ check = "sin ok" },
} })
check("doctor cuenta ok y fallas", doc.okCount == 2 and doc.failCount == 2, tostring(doc.okCount) .. "/" .. tostring(doc.failCount))
check("doctor allOk falso si hay fallas", doc.allOk == false)
check("doctor detalle", doc.checks[1].detail == "listo" and doc.checks[2].ok == false)
check("doctor sin checks no es allOk", U.doctor({ ok = true }).allOk == false)
check("doctor todo ok", U.doctor({ ok = true, checks = { { name = "a", ok = true } } }).allOk == true)

check("channel de payload", U.channelOf({ ok = true, channel = "edge" }) == "edge")
check("channel con tabla", U.channelOf({ channel = { name = "stable" } }) == "stable")
check("channel desconocido da vacio", U.channelOf({ channel = "nightly" }) == "")

local rows = U.statusRows({ ok = true, channel = "stable", version = 2, nested = { a = 1 }, flag = true })
local labels = {}
for _, entry in ipairs(rows) do
	labels[#labels + 1] = entry.label .. "=" .. entry.value
end
check("statusRows ordena escalares sin ok ni anidados", table.concat(labels, ",") == "channel=stable,flag=true,version=2", table.concat(labels, ","))

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
