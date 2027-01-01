--!strict
-- Colores por ROL. Nunca un hex: si el rol no existe, el fallback es el
-- NOMBRE del rol y el host lo resuelve en el render, así el tema claro/oscuro
-- y una paleta comunitaria siguen funcionando.
--
-- `theme.alpha(rol, a)` devuelve "rol/0.00": el alpha viaja como sufijo del
-- nombre del rol, nunca sobre un color ya resuelto.
--
-- Ver `references/design-system.md` (contrato canónico de la familia).

local M = {}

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
-- el nombre del rol, que vive acá y no repetido en las vistas.
function M.warnRole(): string return "tertiary" end

-- Un rol crudo del tema: nil si el tema no lo define.
function M.role(name: string): string? return role(name) end

-- Texto principal y secundario.
function M.text(): string return role("on_surface") or "on_surface" end
function M.muted(): string return role("on_surface_variant") or "on_surface_variant" end

-- Texto tenue / bordes. El rol `outline` se retiró en la API 43: el que queda
-- es `outline_variant`.
function M.dim(): string return role("outline_variant") or "outline_variant" end
function M.border(): string return role("outline_variant") or "outline_variant" end

-- Superficies: un paso de tono por plano.
function M.background(): string return role("surface") or "surface" end
function M.surface(): string return role("surface_container") or "surface_container" end
function M.elevated(): string return role("surface_container_high") or "surface_container_high" end
function M.chip(): string return role("surface_container_high") or "surface_container_high" end
function M.raised(): string return role("surface_container_highest") or "surface_container_highest" end

-- Acento y semánticos. Siempre en pareja con su `on_*`.
function M.accent(): string return role("primary") or "primary" end
function M.selected(): string return role("primary_container") or "primary_container" end
function M.ok(): string return role("primary") or "primary" end
function M.warn(): string return role(M.warnRole()) or M.warnRole() end
function M.danger(): string return role("error") or "error" end
function M.info(): string return role("secondary") or "secondary" end
function M.errorContainer(): string return role("error_container") or "error_container" end

function M.isDark(): boolean
	local ok, value = pcall(function() return noctalia.isDarkMode() end)
	return ok and value == true
end

return M
