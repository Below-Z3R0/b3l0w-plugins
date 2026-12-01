--!strict
-- Compatibilidad de una escena convertida a MP4 por el backend.
--
-- `b3l0w we list --json` / `status --json` agregan a cada item
-- `compat = { state, video, duration, updated }` cuando la escena necesitó
-- conversión. Los items viejos no lo traen: eso es `unknown`, nunca `full`.
--
-- `partial` y `unsupported` se reproducen pero perdieron interactividad, así
-- que el panel les pinta el borde de aviso. La conversión la hace el backend;
-- acá sólo se lee el estado.

local M = {}

local STATES: { [string]: boolean } = { full = true, partial = true, unsupported = true }

-- Forma estable para el panel: siempre una tabla con `state` válido.
function M.normalize(raw: any): any
	if type(raw) ~= "table" then
		return { state = "unknown" }
	end
	local state = raw.state
	if type(state) ~= "string" or not STATES[state] then
		state = "unknown"
	end
	local video = raw.video
	local duration = raw.duration
	local updated = raw.updated
	return {
		state = state,
		video = (type(video) == "string" and video ~= "") and video or nil,
		duration = (type(duration) == "number" and duration == duration) and duration or nil,
		updated = (type(updated) == "string" and updated ~= "") and updated or nil,
	}
end

-- Compat vigente de un item: manda la del catálogo (`list`); si el item no la
-- trae y es el que está en pantalla, vale la de `status`.
function M.effective(item: any, status: any): any
	local own = M.normalize(if type(item) == "table" then item.compat else nil)
	if own.state ~= "unknown" then
		return own
	end
	if type(item) == "table" and type(status) == "table" and status.id ~= nil and status.id == item.id then
		return M.normalize(status.compat)
	end
	return own
end

-- ¿Perdió interactividad? `full` y `unknown` no avisan.
function M.warns(compat: any): boolean
	if type(compat) ~= "table" then
		return false
	end
	return compat.state == "partial" or compat.state == "unsupported"
end

-- Decisión de la card: el toggle del store manda (`false` apaga el aviso).
function M.warns_item(item: any, status: any, enabled: any): boolean
	if enabled == false then
		return false
	end
	return M.warns(M.effective(item, status))
end

return M
