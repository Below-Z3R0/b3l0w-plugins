-- Spec de lib/cli.luau: cola de reintento y descarte (B8).
-- El runner lo inlinea; el host se reemplaza por el global `noctalia`.

local passed, failed = 0, 0

local function check(label: string, ok: boolean, detail: any)
	if ok then
		passed += 1
		print("ok   " .. label)
	else
		failed += 1
		print("FAIL " .. label .. (detail ~= nil and (" -> " .. tostring(detail)) or ""))
	end
end

-- Host que rechaza todo: simula el pool de runAsync sin worker libre.
local logs = {}
noctalia = {
	runAsync = function(_cmd: string, _cb: any): boolean
		return false
	end,
	log = function(line: string): ()
		logs[#logs + 1] = line
	end,
	json = { decode = function() return {} end },
}

-- ── cola llena: no deja la orden muda ────────────────────────────────

local silencios = 0
for _ = 1, cli.MAX_PENDING do
	cli.json("kanban", { "x" }, function() silencios += 1 end)
end
check("launch: llena la cola hasta MAX_PENDING",
	cli.pendingCount() == cli.MAX_PENDING, cli.pendingCount())
check("launch: lo encolado no llama al callback todavía", silencios == 0, silencios)

local aviso = nil
cli.json("kanban", { "x" }, function(_value: any, err: string?) aviso = err end)
check("launch: cola llena llama al callback", aviso == "cola de procesos llena", aviso)
check("launch: cola llena no crece", cli.pendingCount() == cli.MAX_PENDING, cli.pendingCount())

-- ── descarte por MAX_ATTEMPTS: el llamador se entera ─────────────────

cli.pending = {}
local descartados = {}
cli.text("kanban", { "y" }, function(_value: any, err: string?)
	descartados[#descartados + 1] = err
end)
check("pump: la orden entra en la cola", cli.pendingCount() == 1, cli.pendingCount())

for _ = 1, cli.MAX_ATTEMPTS - 1 do
	cli.pump()
end
check("pump: reintenta hasta el límite sin descartar",
	cli.pendingCount() == 1 and #descartados == 0, cli.pendingCount())

cli.pump()
check("pump: al llegar a MAX_ATTEMPTS descarta", cli.pendingCount() == 0, cli.pendingCount())
check("pump: el descarte llama al callback", #descartados == 1, #descartados)
check("pump: el descarte llega con motivo",
	descartados[1] ~= nil and string.find(tostring(descartados[1]), "descartado", 1, true) ~= nil,
	descartados[1])
check("pump: deja rastro en el log",
	logs[#logs] ~= nil and string.find(logs[#logs], "descartado", 1, true) ~= nil, logs[#logs])

-- ── pump vacío ───────────────────────────────────────────────────────

check("pump: cola vacía no arranca nada", cli.pump() == 0)

print("")
print(tostring(passed) .. " ok, " .. tostring(failed) .. " fallidos")
if failed > 0 then
	error(tostring(failed) .. " checks fallidos")
end
