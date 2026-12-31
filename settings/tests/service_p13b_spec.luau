--!nocheck
-- Spec del bloque P13b-plugin en el service: el reset borra el override con
-- `b3l0w settings umbriel unset <clave>` (H-05) y una lista se escribe como
-- array, no como texto (H-04).
--
-- Va en su propio chunk (y no dentro de `service_spec.luau`) porque el chunk
-- del service ya esta al limite de 200 registros de Luau: sumar locales al
-- spec rompe el compile del chunk.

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

local fixture = {
	revision = "fixture-p13b",
	count = 3,
	values = {
		["alpha.mode"] = { value = "auto", type = "enum", source = "default" },
		["alpha.radius"] = { value = 3, type = "int", default = 2, source = "config.toml" },
		-- H-04: el backend publica las listas con el valor como array JSON.
		["alpha.buttons"] = { value = { "close" }, type = "string_array", source = "default" },
	},
}

local schemaDoc = {
	version = "1",
	revision = "fixture-p13b",
	options = {
		{ path = "alpha.radius", type = "int", min = 0, max = 10, default = 2 },
		{ path = "alpha.buttons", type = "string_array" },
	},
}

local function cmdsWith(...)
	local args = { ... }
	local out = {}
	for _, cmd in ipairs(commands) do
		local hit = #cmd.argv >= #args
		for index = 1, #args do
			if cmd.argv[index] ~= args[index] then hit = false end
		end
		if hit then table.insert(out, cmd) end
	end
	return out
end

local function lastPublished()
	local out = nil
	for _, item in ipairs(sent) do
		if item.key == keys.umbriel then out = item.value end
	end
	return out
end

local function request(payload)
	fire(keys.request, payload)
end

-- El stub no ejecuta procesos: cada `runAsync` consume una respuesta sembrada
-- (`reply_run`) y cada `json.decode` un valor (`reply_decode`).
local function arm(r1, d1, r2, d2)
	reply_run(r1)
	reply_decode(d1)
	if r2 ~= nil then
		reply_run(r2)
		reply_decode(d2)
	end
end

local OK = { exitCode = 0, stdout = '{"ok":true}' }

-- El backend instalado (B0) no tiene el subcomando `trial`: el service lo
-- descubre al arrancar y, sin el, el trial queda solo en memoria.
S.trialSupported = false
S.trialProbeDone = true

-- El service encadena schema -> snapshot: se siembran de a pares.
arm(OK, schemaDoc, OK, fixture)
request({ action = "schema", nonce = "p13b-0" })
check("el snapshot se cargo", lastPublished() ~= nil and lastPublished().status == "ready", lastPublished() and lastPublished().status)

-- ── H-05: el reset borra el override con `umbriel unset` ───────────────────

arm(OK, { ok = true, removed = true }, OK, fixture)
local antes = #commands
request({ action = "reset", key = "alpha.radius", nonce = "p13b-1" })
local unsets = cmdsWith("b3l0w", "settings", "umbriel", "unset")
check("el reset llama a umbriel unset", #unsets == 1 and unsets[1].argv[5] == "alpha.radius", unsets[1] and unsets[1].argv[5])
check("el reset no escribe el default", #cmdsWith("b3l0w", "settings", "umbriel", "set") == 0)
check("el reset re-lee el snapshot", #commands == antes + 2, #commands - antes)

-- `removed:false`: la clave no estaba escrita. El reset es idempotente.
arm(OK, { ok = true, removed = false }, OK, fixture)
antes = #commands
request({ action = "reset", key = "alpha.mode", nonce = "p13b-2" })
check("removed:false igual recarga el snapshot", #commands == antes + 2, #commands - antes)
check("removed:false no es un error", lastPublished().error == nil, lastPublished().error)

-- El backend rechaza el borrado: el mensaje viaja a la UI.
arm({ exitCode = 1, stdout = '{"ok":false,"error":"no se puede borrar"}' }, { ok = false, error = "no se puede borrar" })
antes = #commands
request({ action = "reset", key = "alpha.mode", nonce = "p13b-3" })
check("un unset fallido no re-lee el snapshot", #commands == antes + 1, #commands - antes)
check("el error del unset viaja a la UI", lastPublished().error ~= nil and lastPublished().error.message == "no se puede borrar",
	lastPublished().error and lastPublished().error.message)
check("el error del unset no rompe la lista", lastPublished().status == "ready", lastPublished().status)

-- Una clave que no esta en el snapshot no se toca.
antes = #commands
request({ action = "reset", key = "nope.nope", nonce = "p13b-4" })
check("una clave fuera del snapshot no se borra", #commands == antes, #commands - antes)
check("la clave desconocida se publica como error", lastPublished().error ~= nil and lastPublished().error.key == "nope.nope")

-- El backend borra pero no recarga: se reintenta la recarga y se avisa.
-- La secuencia es unset -> config-reload -> snapshot (tres `reply_run`).
reset_replies()
reply_run(OK)
reply_decode({ ok = true, removed = true, reloaded = false })
reply_run({ exitCode = 0, stdout = "" })
reply_run(OK)
reply_decode(fixture)
antes = #commands
request({ action = "reset", key = "alpha.radius", nonce = "p13b-5" })
local recargas = 0
for _, cmd in ipairs(commands) do
	if cmd.argv[1] == "umbriel" and cmd.argv[2] == "msg" and cmd.argv[3] == "config-reload" then recargas += 1 end
end
check("el unset reintenta la recarga del compositor", recargas == 1, recargas)
check("el unset sin recarga no rompe la lista", lastPublished().status == "ready", lastPublished().status)

-- ── H-04: una lista se escribe como array, no como texto ───────────────────

arm(OK, { ok = true }, OK, fixture)
antes = #commands
local encodedAntes = #encodedValues
request({ action = "set", key = "alpha.buttons", value = { "close", "minimize" }, nonce = "p13b-6" })
local sets = cmdsWith("b3l0w", "settings", "umbriel", "set")
check("la lista se escribe con la clave de la fila", #sets == 1 and sets[1].argv[5] == "alpha.buttons", sets[1] and sets[1].argv[5])
check("la lista se codifica como tabla (no como texto)", #encodedValues == encodedAntes + 1 and type(encodedValues[#encodedValues]) == "table",
	type(encodedValues[#encodedValues]))
check("la lista codificada trae sus elementos", encodedValues[#encodedValues][1] == "close" and encodedValues[#encodedValues][2] == "minimize",
	tostring(encodedValues[#encodedValues] and encodedValues[#encodedValues][2]))
check("el set de lista re-lee el snapshot", #commands == antes + 2, #commands - antes)

print(string.format("TOTAL: %d ok, %d fallas", ok, fallas))
if fallas > 0 then
	error(string.format("%d checks fallaron", fallas))
end
