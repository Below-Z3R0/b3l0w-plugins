-- Spec de compatibilidad: normalización del `compat` que agrega el backend a
-- `we list|status --json`, precedencia catálogo/status y la decisión del borde.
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

local function eq(a, b, nombre)
	ok(a == b, nombre, "esperado=" .. tostring(b) .. " obtenido=" .. tostring(a))
end

-- ── normalize ────────────────────────────────────────────────────────────

eq(compat.normalize(nil).state, "unknown", "sin compat es unknown")
eq(compat.normalize("x").state, "unknown", "compat no-tabla es unknown")
eq(compat.normalize({}).state, "unknown", "compat sin state es unknown")
eq(compat.normalize({ state = "raro" }).state, "unknown", "state desconocido cae a unknown")
eq(compat.normalize({ state = "partial" }).state, "partial", "partial se conserva")
eq(compat.normalize({ state = "unsupported" }).state, "unsupported", "unsupported se conserva")
eq(compat.normalize({ state = "full" }).state, "full", "full se conserva")

local completo = compat.normalize({
	state = "partial",
	video = "/home/u/Videos/wallpaper-compat/123.mp4",
	duration = 12.5,
	updated = "2026-11-30T10:00:00Z",
})
eq(completo.video, "/home/u/Videos/wallpaper-compat/123.mp4", "normalize conserva el video")
eq(completo.duration, 12.5, "normalize conserva la duración")
eq(completo.updated, "2026-11-30T10:00:00Z", "normalize conserva updated")
eq(compat.normalize({ state = "partial", video = "" }).video, nil, "video vacío no viaja")
eq(compat.normalize({ state = "partial", duration = 0 / 0 }).duration, nil, "duración NaN no viaja")

-- ── warns ────────────────────────────────────────────────────────────────

ok(compat.warns({ state = "partial" }), "partial avisa")
ok(compat.warns({ state = "unsupported" }), "unsupported avisa")
ok(not compat.warns({ state = "full" }), "full no avisa")
ok(not compat.warns({ state = "unknown" }), "unknown no avisa")
ok(not compat.warns(nil), "nil no avisa")

-- ── effective: el catálogo manda, status cubre el item en pantalla ───────

local item_unknown = { id = "123", compat = { state = "unknown" } }
local status_partial = { id = "123", compat = { state = "partial", video = "/tmp/123.mp4" } }
eq(compat.effective(item_unknown, status_partial).state, "partial", "status completa el item en pantalla")
eq(compat.effective({ id = "123" }, status_partial).state, "partial", "sin compat en el item vale la del status")
eq(compat.effective(item_unknown, { id = "otro", compat = { state = "partial" } }).state, "unknown", "status de otro id no contamina")
eq(compat.effective({ id = "123", compat = { state = "full" } }, status_partial).state, "full", "la del catálogo manda sobre status")
eq(compat.effective(nil, nil).state, "unknown", "sin item ni status es unknown")

-- ── warns_item: el toggle del store apaga el borde ───────────────────────

ok(compat.warns_item({ id = "1", compat = { state = "partial" } }, nil, true), "toggle on: partial avisa")
ok(compat.warns_item({ id = "1", compat = { state = "partial" } }, nil, nil), "toggle ausente vale por true")
ok(not compat.warns_item({ id = "1", compat = { state = "partial" } }, nil, false), "toggle off: partial no avisa")
ok(not compat.warns_item({ id = "1", compat = { state = "full" } }, nil, true), "full nunca avisa")
ok(not compat.warns_item({ id = "1", compat = { state = "unknown" } }, nil, true), "unknown nunca avisa")

print(string.format("  %d/%d checks OK", total - fallos, total))
if fallos > 0 then
	error(string.format("%d fallos", fallos))
end
