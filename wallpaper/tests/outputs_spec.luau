-- Spec de la resolución de salidas: "*" nunca llega al CLI.
local total = 0
local fallos = 0

local function ok(cond, nombre, detalle)
	total = total + 1
	if cond then
		return
	end
	fallos = fallos + 1
	print(string.format("  FALLO %s %s", nombre, detalle or ""))
end

local function join(list)
	local out = {}
	for _, value in ipairs(list or {}) do
		out[#out + 1] = tostring(value)
	end
	return table.concat(out, ",")
end

local function eq(a, b, nombre)
	ok(a == b, nombre, "esperado=" .. tostring(b) .. " obtenido=" .. tostring(a))
end

local host = { { name = "eDP-1" }, { name = "HDMI-A-1" } }

ok(outputs.is_real("eDP-1"), "is_real acepta un nombre")
ok(not outputs.is_real("*"), "is_real rechaza el comodín")
ok(not outputs.is_real(""), "is_real rechaza vacío")
ok(not outputs.is_real(nil), "is_real rechaza nil")

eq(join(outputs.real(host)), "eDP-1,HDMI-A-1", "real toma los nombres del host")
eq(join(outputs.real({ "eDP-1", "*", "", "eDP-1" })), "eDP-1", "real filtra comodín, vacío y repetidos")
eq(#outputs.real(nil), 0, "real sin host")
eq(#outputs.real("eDP-1"), 0, "real con no-tabla")

eq(join(outputs.targets(host, "eDP-1")), "eDP-1", "targets usa la salida actual")
eq(join(outputs.targets(host, "*")), "eDP-1,HDMI-A-1", "targets expande el comodín")
eq(join(outputs.targets(host, nil)), "eDP-1,HDMI-A-1", "targets sin salida actual usa todas")
eq(join(outputs.targets({}, "*")), "", "targets sin salidas no inventa ninguna")

-- F3a-07: cada salida relanza su propio id.
-- La clave "*" no es una salida: si status no trae id no hay trabajo.
local jobs = outputs.jobs({ ["*"] = { id = "111" } }, { id = "" }, host)
eq(#jobs, 0, "jobs ignora la clave comodin")

local jobs2 = outputs.jobs({ ["eDP-1"] = { id = "111" }, ["HDMI-A-1"] = { id = "222" } }, { id = "111", output = "*" }, host)
eq(#jobs2, 2, "jobs arma un trabajo por salida")
eq(jobs2[1].output, "HDMI-A-1", "jobs ordena por salida")
eq(jobs2[1].id, "222", "jobs usa el id de esa salida")
eq(jobs2[2].id, "111", "jobs no repite el id del status")

local jobs3 = outputs.jobs({}, { id = "999", output = "*" }, host)
eq(#jobs3, 2, "jobs sin procesos expande el comodin")
eq(jobs3[1].id, "999", "jobs usa el id del status como fallback")
eq(#outputs.jobs({}, { id = "" }, host), 0, "jobs sin id no hace nada")
eq(#outputs.jobs({ ["eDP-1"] = { id = "1" } }, { id = "1", output = "eDP-1" }, host), 1, "jobs prefiere los procesos vivos")

-- F3a-08: poda de procesos que ya no están.
local podado = outputs.prune({ ["eDP-1"] = { id = "1" }, ["HDMI-A-1"] = { id = "2" } }, { ["eDP-1"] = true })
eq(podado["eDP-1"] ~= nil, true, "prune deja la salida viva")
eq(podado["HDMI-A-1"], nil, "prune borra la salida muerta")
eq(next(outputs.prune({ ["eDP-1"] = { id = "1" } }, {})), nil, "prune sin vivos vacia la tabla")
eq(next(outputs.prune(nil, { ["eDP-1"] = true })), nil, "prune sin procesos")

print(string.format("  %d/%d checks OK", total - fallos, total))
if fallos > 0 then
	error(string.format("%d fallos", fallos))
end
