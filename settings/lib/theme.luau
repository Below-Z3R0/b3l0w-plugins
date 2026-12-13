--!strict
-- Colores por ROL. Nunca un hex: el fallback es el nombre del rol y el host lo
-- resuelve en el render, asi el tema claro/oscuro y una paleta comunitaria
-- siguen funcionando.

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

function M.text(): string return role("on_surface") or "on_surface" end
function M.muted(): string return role("on_surface_variant") or "on_surface_variant" end
function M.dim(): string return role("outline_variant") or "outline_variant" end
function M.border(): string return role("outline_variant") or "outline" end
function M.accent(): string return role("primary") or "primary" end
function M.ok(): string return role("primary") or "primary" end
function M.warn(): string return role("tertiary") or "tertiary" end
function M.danger(): string return role("error") or "error" end
return M
