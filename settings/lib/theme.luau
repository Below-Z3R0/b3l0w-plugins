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

-- `warn` es un TONO (chip, banner), no un rol: para `theme.alpha` se necesita
-- el nombre del rol, que vive aca y no repetido en las vistas.
function M.warnRole(): string return "tertiary" end
function M.text(): string return role("on_surface") or "on_surface" end
function M.muted(): string return role("on_surface_variant") or "on_surface_variant" end
function M.dim(): string return role("outline_variant") or "outline_variant" end
function M.border(): string return role("outline_variant") or "outline" end
function M.accent(): string return role("primary") or "primary" end
function M.ok(): string return role("primary") or "primary" end
function M.warn(): string return role(M.warnRole()) or M.warnRole() end
function M.danger(): string return role("error") or "error" end

-- Swatches del picker de color (P12a): los colores que el host ya resolvió
-- para los roles de la paleta. `ui.colorPicker` sólo acepta hex: un rol sin
-- resolver ("primary", "on_surface") se descarta. Sin duplicados, con tope 16
-- (límite del control) y nil si no quedan al menos dos.
function M.swatches(): { string }?
	local candidatos: { string } = {
		M.accent(), M.text(), M.muted(), M.dim(),
		M.warn(), M.danger(), M.ok(),
	}
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, value in ipairs(candidatos) do
		-- Sólo hex: el host descarta (y avisa) los swatches que no son color.
		if type(value) == "string" and string.sub(value, 1, 1) == "#" and not seen[value] then
			seen[value] = true
			table.insert(out, value)
		end
		if #out >= 16 then break end
	end
	if #out < 2 then return nil end
	return out
end

return M
