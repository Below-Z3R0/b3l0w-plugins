--!strict
-- Colores por ROL. Nunca un hex: si el rol no existe, el fallback es el nombre
-- del rol y el host lo resuelve en el render, así el tema claro/oscuro y una
-- paleta comunitaria siguen funcionando. Ver `references/design-system.md`.
--
-- P10: se fueron `hexToRgb`, `rgbToHex` y `mix`. El tema ya no Fabrica colores:
-- pide un rol al host y, si el host no lo define, deja el nombre del rol para
-- que el shell lo resuelva (mismo contrato que el resto de la familia).

local M = {}

-- Sólo devuelve el rol si el tema lo define; si no, nil para que el llamador
-- derive al nombre del rol.
local function role(name: string): string?
	local ok, value = pcall(function()
		return noctalia.getColor(name)
	end)
	if ok and type(value) == "string" and value ~= "" then
		return value
	end
	return nil
end

-- ── API pública ────────────────────────────────────────────────────────

function M.role(name: string): string?
	return role(name)
end

-- Rol con alfa ("surface_container/0.50"): el host resuelve el rol y el alfa.
-- `name` es SIEMPRE un rol ("surface_container", "primary"...), nunca un color
-- ya resuelto: un tono (`warn`, `accent`) necesita su nombre de rol, que vive
-- en `warnRole()`.
function M.alpha(name: string, value: number): string
	return string.format("%s/%.2f", name, math.max(0, math.min(1, value)))
end

-- `warn` es un TONO (chip, banner), no un rol: para `theme.alpha` se necesita
-- el nombre del rol, que vive acá y no repetido en las vistas.
function M.warnRole(): string
	return "tertiary"
end

-- Texto principal.
function M.text(): string
	return role("on_surface") or "on_surface"
end

-- Texto secundario.
function M.muted(): string
	return role("on_surface_variant") or "on_surface_variant"
end

-- Texto tenue: el rol vigente en API 43+ es `outline_variant`; `outline` quedó
-- retirado (el host lo mapea con warning), así que va como segundo recurso.
function M.dim(): string
	return role("outline_variant") or "outline_variant"
end

-- Fondo del panel (lo dibuja el host; acá sirve para comparar contrastes).
function M.background(): string
	return role("surface") or "surface"
end

-- Fondo de fila / tarjeta.
function M.surface(): string
	return role("surface_container") or "surface_container"
end

-- Superficie elevada.
function M.elevated(): string
	return role("surface_container_high") or "surface_container_high"
end

-- Fondo de chip (ligeramente más elevado que la superficie).
function M.chip(): string
	return role("surface_container_high") or "surface_container_high"
end

-- Superficie más elevada (cabecera, barra de acciones).
function M.raised(): string
	return role("surface_container_highest") or "surface_container_highest"
end

-- Borde sutil.
function M.border(): string
	return role("outline_variant") or "outline_variant"
end

-- Acento del tema (lo que el shell usa para "selected").
function M.accent(): string
	return role("primary") or "primary"
end

-- Fondo de un ítem seleccionado.
function M.selected(): string
	return role("primary_container") or "primary_container"
end

-- Semánticos: cada uno es un rol del tema; si el tema no lo define, el nombre
-- del rol lo resuelve el host (sin colores inventados).
function M.ok(): string
	return role("primary") or "primary"
end

function M.warn(): string
	return role(M.warnRole()) or M.warnRole()
end

function M.danger(): string
	return role("error") or "error"
end

-- Fondo de un aviso de error: el contenedor del rol, o el nombre del rol.
function M.errorContainer(): string
	return role("error_container") or "error_container"
end

function M.info(): string
	return role("secondary") or "secondary"
end

function M.isDark(): boolean
	local ok, value = pcall(function()
		return noctalia.isDarkMode()
	end)
	return ok and value == true
end

return M
