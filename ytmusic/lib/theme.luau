--!strict
-- Colores por ROL. Nunca un hex: el fallback es el nombre del rol y el host lo
-- resuelve en el render, así el tema claro/oscuro y una paleta comunitaria
-- siguen funcionando.
--
-- El error anterior (P10) era derivar el color MEZCLANDO roles y caer a un
-- hex fijo oscuro o claro: con el tema en modo claro el texto quedaba
-- blanco sobre blanco y las tarjetas seguian negras mientras la shell
-- cambiaba. Ademas el color mezclado era opaco: una "tarjeta" negra solida.
--
-- Reglas del contrato (references/design-system.md):
--   - `alpha(rol, a)` devuelve "rol/0.00": el alpha viaja como sufijo del rol,
--     nunca sobre un color ya resuelto.
--   - Un TONO (warn) no es un rol: `warnRole()` devuelve el nombre del rol.
--   - Los roles van en pareja y el fallback es el nombre del rol.
--   - Un color que viene del DATO (portada, seal) es dato: acento del item y
--     cae al rol cuando falta. Aca la portada es una imagen (no un color), así
--     que el acento del item es el rol `primary` (ver `selectionFill`).

local M = {}

-- El rol resuelto por el host; nil si el tema no lo define.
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
function M.warnRole(): string
	return "tertiary"
end

function M.role(name: string): string?
	return role(name)
end

-- Texto y bordes.
function M.text(): string
	return role("on_surface") or "on_surface"
end

function M.muted(): string
	return role("on_surface_variant") or "on_surface_variant"
end

function M.dim(): string
	return role("outline_variant") or "outline_variant"
end

function M.border(): string
	return role("outline_variant") or "outline_variant"
end

-- Superficies: un paso de tono por plano.
function M.background(): string
	return role("surface") or "surface"
end

function M.surface(): string
	return role("surface_container") or "surface_container"
end

function M.elevated(): string
	return role("surface_container_high") or "surface_container_high"
end

function M.chip(): string
	return role("surface_container_high") or "surface_container_high"
end

function M.raised(): string
	return role("surface_container_highest") or "surface_container_highest"
end

-- Acento y semánticos.
function M.accent(): string
	return role("primary") or "primary"
end

function M.selected(): string
	return role("primary_container") or "primary_container"
end

function M.ok(): string
	return role("primary") or "primary"
end

function M.warn(): string
	return role(M.warnRole()) or M.warnRole()
end

function M.danger(): string
	return role("error") or "error"
end

function M.errorContainer(): string
	return role("error_container") or "error_container"
end

function M.info(): string
	return role("secondary") or "secondary"
end

-- ── superficies del contrato (alpha + hairline) ──────────────────────
--
-- Una superficie nunca es un color opaco: es el rol con alpha y un borde de
-- 1 px. Estos atajos son la UNICA forma de pedir una superficie, para que las
-- vistas no inventen números de alpha.

-- Card: superficie del host con alpha y borde hairline.
function M.cardFill(): string
	return M.alpha("surface_container", 0.35)
end

-- Un plano más elevado (barras, chips).
function M.raisedFill(): string
	return M.alpha("surface_container_high", 0.45)
end

-- Placeholder de portada/caratula.
function M.placeholderFill(): string
	return M.alpha("surface_container", 0.45)
end

-- Seleccion: primary 0.14-0.35 + borde primary/0.35.
function M.selectionFill(): string
	return M.alpha("primary", 0.20)
end

function M.selectionBorder(): string
	return M.alpha("primary", 0.35)
end

-- Borde 1 px de las superficies.
function M.hairline(): string
	return M.alpha("outline_variant", 0.55)
end

-- Banner de error visible en la UI: error/0.16 con borde.
function M.errorFill(): string
	return M.alpha("error", 0.16)
end

function M.errorBorder(): string
	return M.alpha("error", 0.45)
end

function M.isDark(): boolean
	local ok, value = pcall(function()
		return noctalia.isDarkMode()
	end)
	return ok and value == true
end

return M
