--!strict
-- Colores por ROL. Nunca un hex: si el host no define el rol, el fallback es
-- el NOMBRE del rol y el host lo resuelve en el render, así el tema claro, el
-- oscuro y una paleta comunitaria siguen funcionando.
--
-- `alpha(rol, a)` devuelve el sufijo "rol/0.00": el alpha va sobre el rol,
-- nunca sobre un color ya resuelto.
--
-- `warn` es un TONO (chip, banner), no un rol: para `alpha` hace falta el
-- nombre del rol, que vive acá y no se repite en las vistas.
--
-- Ver `references/design-system.md`.

local M = {}

-- El color que el host tiene para un rol. `nil` si la paleta no lo define.
local function role(name: string): string?
	local ok, value = pcall(function()
		return noctalia.getColor(name)
	end)
	if ok and type(value) == "string" and value ~= "" then
		return value
	end
	return nil
end

-- `name` es un rol ("surface_container", "primary"...); el host resuelve
-- "rol/alpha". No se le pasa un color ya resuelto.
function M.alpha(name: string, alpha: number): string
	local value = math.max(0, math.min(1, alpha))
	return string.format("%s/%.2f", name, value)
end

-- El nombre del rol del tono de aviso: `alpha` necesita el rol, no el tono.
function M.warnRole(): string return "tertiary" end

-- ── texto ────────────────────────────────────────────────────────────────
function M.text(): string return role("on_surface") or "on_surface" end
function M.muted(): string return role("on_surface_variant") or "on_surface_variant" end
function M.dim(): string return role("outline_variant") or "outline_variant" end
function M.border(): string return role("outline_variant") or "outline_variant" end

-- ── acento y semánticos (siempre en pareja con su `on_*`) ────────────────
function M.accent(): string return role("primary") or "primary" end
function M.ok(): string return role("primary") or "primary" end
function M.warn(): string return role(M.warnRole()) or M.warnRole() end
function M.danger(): string return role("error") or "error" end
function M.info(): string return role("secondary") or "secondary" end

-- ── superficies ──────────────────────────────────────────────────────────
-- Las superficies se piden SIEMPRE con alpha: un rol suelto es un bloque
-- opaco y el design system no permite blobs. Ver `lib/ui.luau`.
function M.surfaceFill(): string return M.alpha("surface_container", 0.45) end
function M.surfaceHighFill(): string return M.alpha("surface_container_high", 0.55) end
function M.chipFill(): string return M.alpha("surface_container_high", 0.65) end
function M.selectedFill(): string return M.alpha("primary", 0.20) end
function M.selectedBorder(): string return M.alpha("primary", 0.35) end
function M.hairline(): string return M.alpha("outline_variant", 0.55) end
function M.errorFill(): string return M.alpha("error", 0.16) end
function M.skeletonFill(): string return M.alpha("surface_container_high", 0.40) end
function M.warnFill(): string return M.alpha(M.warnRole(), 0.16) end

function M.isDark(): boolean
	local ok, value = pcall(function()
		return noctalia.isDarkMode()
	end)
	return ok and value == true
end

return M
