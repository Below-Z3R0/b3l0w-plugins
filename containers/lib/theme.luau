--!strict
-- Colores por ROL. Nunca un hex: si el rol no existe, el fallback es el
-- nombre del rol y el host lo resuelve en el render, asi el tema claro/
-- oscuro y una paleta comunitaria siguen funcionando.
--
-- Contrato: `references/design-system.md` (skill noctalia-plugin-development).
-- - El fallback de un rol es SU NOMBRE ("surface_container"), no un color
--   calculado: no hay `mix`, ni `hexToRgb`, ni fallbacks oscuros fijos.
-- - `alpha(rol, a)` devuelve el sufijo "rol/0.00": el alpha va pegado al
--   nombre del rol, nunca sobre un color ya resuelto.
-- - Un tono (`warn`) no es un rol: para `alpha` se pasa el nombre del rol
--   (`warnRole()` -> "tertiary").

local M = {}

-- Resolucion de un rol del tema activo. `noctalia.getColor` devuelve nil
-- para los roles que el tema no define: ahi se devuelve el NOMBRE del rol.
local function role(name: string): string?
	local ok, value = pcall(function() return noctalia.getColor(name) end)
	if ok and type(value) == "string" and value ~= "" then return value end
	return nil
end

-- `name` es un rol ("surface_container", "primary"...); el host resuelve
-- "rol/alpha". No se le pasa un color resuelto.
function M.alpha(name: string, alpha: number): string
	local value = math.max(0, math.min(1, alpha))
	return string.format("%s/%.2f", name, value)
end

-- `warn` es un TONO (chip, banner), no un rol: para `theme.alpha` se necesita
-- el nombre del rol, que vive aca y no repetido en las vistas.
function M.warnRole(): string return "tertiary" end

function M.role(name: string): string? return role(name) end
function M.text(): string return role("on_surface") or "on_surface" end
function M.muted(): string return role("on_surface_variant") or "on_surface_variant" end
function M.dim(): string return role("outline_variant") or "outline_variant" end
function M.background(): string return role("surface") or "surface" end
function M.surface(): string return role("surface_container") or "surface_container" end
function M.elevated(): string return role("surface_container_high") or "surface_container_high" end
function M.chip(): string return role("surface_container_high") or "surface_container_high" end
function M.raised(): string return role("surface_container_highest") or "surface_container_highest" end
function M.border(): string return role("outline_variant") or "outline_variant" end
function M.accent(): string return role("primary") or "primary" end
function M.selected(): string return role("primary_container") or "primary_container" end
function M.ok(): string return role("primary") or "primary" end
function M.warn(): string return role(M.warnRole()) or M.warnRole() end
function M.danger(): string return role("error") or "error" end
function M.errorContainer(): string return role("error_container") or "error_container" end
function M.info(): string return role("secondary") or "secondary" end
function M.isDark(): boolean
	local ok, value = pcall(function() return noctalia.isDarkMode() end)
	return ok and value == true
end

return M
