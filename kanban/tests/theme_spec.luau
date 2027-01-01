-- Contrato del design system (P10) en `lib/theme.luau`:
--
-- - los colores son ROLES del tema activo, nunca hex;
-- - si el rol no existe, el fallback es el NOMBRE del rol (lo resuelve el
--   host en el render), no un color inventado;
-- - `theme.alpha(rol, a)` devuelve el sufijo "rol/0.00", nunca un color ya
--   resuelto;
-- - un TONO (warn) no es un rol: `theme.warnRole()` da el nombre del rol.

local theme = mod_theme

local passed, failed = 0, 0

local function check(label: string, ok: boolean, detail: any)
	if ok then
		passed += 1
		print("ok   " .. label)
	else
		failed += 1
		print("FAIL " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or ""))
	end
end

-- ── alpha: siempre "rol/0.00" ────────────────────────────────────────
check("alpha: sufijo de dos decimales",
	theme.alpha("primary", 0.35) == "primary/0.35", theme.alpha("primary", 0.35))
check("alpha: un cuarto de primary",
	theme.alpha("surface_container", 0.25) == "surface_container/0.25", theme.alpha("surface_container", 0.25))
check("alpha: el rol no se resuelve",
	theme.alpha("primary", 0.5) == "primary/0.50", theme.alpha("primary", 0.5))
check("alpha: el alpha se acota arriba", theme.alpha("primary", 4) == "primary/1.00", theme.alpha("primary", 4))
check("alpha: el alpha se acota abajo", theme.alpha("primary", -1) == "primary/0.00", theme.alpha("primary", -1))
check("alpha: el rol va tal cual (no un hex)",
	string.find(theme.alpha("surface_container_high", 0.4), "^surface_container_high/") == 1,
	theme.alpha("surface_container_high", 0.4))

-- ── tonos: `warn` es un tono, no un rol ───────────────────────────────
check("warnRole: el tono warn es el rol tertiary",
	theme.warnRole() == "tertiary", theme.warnRole())
check("warn: el color de warn sale del rol del tono",
	theme.warn() == theme.role("tertiary") or theme.warn() == "tertiary", theme.warn())

-- ── el fallback: si el host no define el rol, el NOMBRE del rol ────
-- El host resuelve `getColor` en runtime (por eso el color final puede
-- ser un hex del tema activo: eso no es un hex en NUESTRO fuente). Lo que
-- no puede pasar es que el plugin invente un color: sin el rol, el valor
-- que se entrega al render es el nombre del rol, que el host resuelve.
local realGetColor = noctalia.getColor
local function sinRoles(fn: any)
	noctalia.getColor = function() return nil end
	local ok, err = pcall(fn)
	noctalia.getColor = realGetColor
	if not ok then
		error(tostring(err))
	end
end

sinRoles(function()
	check("text: sin el rol, el fallback es el nombre del rol",
		theme.text() == "on_surface", theme.text())
	check("muted: sin el rol, el fallback es el nombre del rol",
		theme.muted() == "on_surface_variant", theme.muted())
	check("dim: sin el rol, el fallback es el nombre del rol",
		theme.dim() == "outline_variant", theme.dim())
	check("border: sin el rol, el fallback es el nombre del rol",
		theme.border() == "outline_variant", theme.border())
	check("accent: sin el rol, el fallback es el nombre del rol",
		theme.accent() == "primary", theme.accent())
	check("ok: sin el rol, el fallback es el nombre del rol",
		theme.ok() == "primary", theme.ok())
	check("danger: sin el rol, el fallback es el nombre del rol",
		theme.danger() == "error", theme.danger())
	check("info: sin el rol, el fallback es el nombre del rol",
		theme.info() == "secondary", theme.info())
	check("warn: sin el rol, el fallback es el nombre del rol del tono",
		theme.warn() == "tertiary", theme.warn())
	check("surface: sin el rol, el fallback es el nombre del rol",
		theme.surface() == "surface_container", theme.surface())
	check("elevated: sin el rol, el fallback es el nombre del rol",
		theme.elevated() == "surface_container_high", theme.elevated())
	check("raised: sin el rol, el fallback es el nombre del rol",
		theme.raised() == "surface_container_highest", theme.raised())
end)

-- ── roles en pareja ──────────────────────────────────────────────────
check("dim: usa outline_variant (outline está retirado en API 43)",
	theme.dim() == "outline_variant" or theme.dim() == realGetColor("outline_variant"),
	theme.dim())
check("border: el borde sale del rol, no de un color inventado",
	theme.border() == "outline_variant" or theme.border() == realGetColor("outline_variant"),
	theme.border())
check("selected: el rol del container de selección",
	theme.selected() == "primary_container" or theme.selected() == realGetColor("primary_container"),
	theme.selected())
check("errorContainer: el container de error es su propio rol",
	theme.errorContainer() == "error_container" or theme.errorContainer() == realGetColor("error_container"),
	theme.errorContainer())

-- ── superficies: un paso de tono por plano ───────────────────────────
check("surface: surface_container",
	theme.surface() == "surface_container" or theme.surface() == realGetColor("surface_container"),
	theme.surface())
check("elevated: surface_container_high",
	theme.elevated() == "surface_container_high" or theme.elevated() == realGetColor("surface_container_high"),
	theme.elevated())
check("raised: surface_container_highest",
	theme.raised() == "surface_container_highest" or theme.raised() == realGetColor("surface_container_highest"),
	theme.raised())

-- ── sin hex en el theme ──────────────────────────────────────────────
local fuente = nil
do
	local ok, contenido = pcall(function()
		local handle = io.open("lib/theme.luau", "r")
		if handle == nil then
			return nil
		end
		local texto = handle:read("*a")
		handle:close()
		return texto
	end)
	if ok then
		fuente = contenido
	end
end
if fuente ~= nil then
	local hex = fuente:match("#%x%x%x%x%x%x")
	check("theme: cero hex en el fuente", hex == nil, hex)
	check("theme: no mezcla colores a mano",
		fuente:find("hexToRgb") == nil and fuente:find("rgbToHex") == nil and fuente:find("function mix") == nil)
else
	-- El CLI de Luau de esta máquina no tiene `io`: el grep del shell
	-- (tests/settings_check.sh) cubre el "cero hex" en el fuente.
	check("theme: sin io en el runner (el grep del shell lo cubre)", true)
end

print("")
print(tostring(passed) .. " ok, " .. tostring(failed) .. " fallidos")
if failed > 0 then
	error(tostring(failed) .. " checks fallidos")
end
