--!strict
-- Colores por ROL del tema activo. Nunca un hex.
--
-- La versión anterior derivaba los roles que faltaban MEZCLANDO los que sí
-- existían (`hexToRgb` + `mix`) con fallbacks oscuros fijos: eso era un hex
-- en el código de UI y además ataba el plugin a una paleta (con el tema en
-- modo claro el texto quedaba blanco sobre blanco y las tarjetas seguían
-- negras mientras la shell cambiaba).
--
-- Ahora el plugin no inventa color: pide el rol y deja que el host lo
-- resuelva en el render. Si el rol no existe, el fallback es el NOMBRE del
-- rol. Ver `references/design-system.md` (contrato canónico de la familia).

local M = {}

-- El color del rol en el tema activo, o nil si el tema no lo define.
-- Sin caché: el usuario puede cambiar de tema en runtime y un valor
-- congelado devolvería el color del tema anterior.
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

-- `warn` es un TONO (chip, banner), no un rol: para `alpha` se necesita el
-- nombre del rol, que vive acá y no repetido en las vistas.
function M.warnRole(): string return "tertiary" end

function M.role(name: string): string? return role(name) end

-- ── texto ────────────────────────────────────────────────────────────
function M.text(): string return role("on_surface") or "on_surface" end
function M.muted(): string return role("on_surface_variant") or "on_surface_variant" end
function M.dim(): string return role("outline_variant") or "outline_variant" end

-- ── superficies (un paso de tono por plano) ──────────────────────────
function M.background(): string return role("surface") or "surface" end
function M.surface(): string return role("surface_container") or "surface_container" end
function M.elevated(): string return role("surface_container_high") or "surface_container_high" end
function M.chip(): string return role("surface_container_high") or "surface_container_high" end
function M.raised(): string return role("surface_container_highest") or "surface_container_highest" end

-- ── bordes y acentos ─────────────────────────────────────────────────
function M.border(): string return role("outline_variant") or "outline_variant" end
function M.accent(): string return role("primary") or "primary" end
function M.selected(): string return role("primary_container") or "primary_container" end

-- ── semánticos ───────────────────────────────────────────────────────
function M.ok(): string return role("primary") or "primary" end
function M.warn(): string return role(M.warnRole()) or M.warnRole() end
function M.danger(): string return role("error") or "error" end
function M.errorContainer(): string return role("error_container") or "error_container" end
function M.info(): string return role("secondary") or "secondary" end

-- ── superficies de la familia ───────────────────────────────────────
-- Una card es un ALPHA de superficie + borde hairline de 1 px: nunca un
-- bloque opaco. La selección usa `primary` con borde propio.

function M.cardFill(): string return M.alpha("surface_container", 0.35) end
function M.raisedFill(): string return M.alpha("surface_container_high", 0.55) end
function M.chipFill(): string return M.alpha("surface_container_high", 0.45) end
function M.hairline(): string return M.alpha("outline_variant", 0.55) end
function M.selectionFill(): string return M.alpha("primary", 0.20) end
function M.selectionBorder(): string return M.alpha("primary", 0.35) end
function M.errorFill(): string return M.alpha("error", 0.16) end
function M.errorBorder(): string return M.alpha("error", 0.35) end

function M.isDark(): boolean
	local ok, value = pcall(function()
		return noctalia.isDarkMode()
	end)
	return ok and value == true
end

return M
