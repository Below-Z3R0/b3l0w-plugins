--!strict
-- Catalogo de ayuda de la pagina de atajos (P12d-2): que hace cada campo
-- del formulario de Umbriel, en es/en.
--
-- Modulo PURO: sin `ui`, `host` ni `noctalia`. Las descripciones NO se
-- inventan: salen de la documentacion oficial de Umbriel
-- (https://docs.noctalia.dev/umbriel/keybinds/, secciones "Release bindings",
-- "Repeat", "Allow when locked", "Keyboard shortcuts inhibition", "Cooldown"
-- y "Submaps") y del schema real (`umbriel config schema --json`).
--
-- El texto es una linea y no pasa de 120 caracteres. La pagina lo muestra en
-- el tooltip de la etiqueta del campo (el formulario tiene el alto justo y
-- agregar una segunda linea romperia el paginador).

local M = {}

local DESC_ES: { [string]: string } = {
	["chord"] = "Combinación de teclas que dispara el atajo (Mod+T, Mod+Shift+S).",
	["action"] = "Acción que se ejecuta en el compositor al pulsar el atajo.",
	["submap"] = "Grupo de atajos: el chord solo dispara dentro de ese submapa.",
	["repeat"] = "Repite la acción mientras la tecla se mantiene presionada.",
	["release"] = "Acción que se ejecuta al soltar la tecla.",
	["cooldown_ms"] = "Espera antes de que el atajo vuelva a dispararse; 0 lo desactiva.",
	["allow_when_inhibited"] = "El atajo sigue activo aunque el compositor inhiba los atajos.",
	["allow_when_locked"] = "El atajo sigue activo con la sesión bloqueada.",
	["app"] = "Aplicación a la que se aplica el atajo global.",
	["id"] = "Identificador del atajo dentro de esa aplicación.",
}

local DESC_EN: { [string]: string } = {
	["chord"] = "Key combination that triggers the binding (Mod+T, Mod+Shift+S).",
	["action"] = "Action the compositor runs when the binding fires.",
	["submap"] = "Binding group: the chord only fires inside that submap.",
	["repeat"] = "Repeats the action while the key stays held down.",
	["release"] = "Action that runs when the key is released.",
	["cooldown_ms"] = "Wait before the binding can fire again; 0 disables it.",
	["allow_when_inhibited"] = "The binding stays active even when the compositor inhibits shortcuts.",
	["allow_when_locked"] = "The binding stays active while the session is locked.",
	["app"] = "Application the global shortcut applies to.",
	["id"] = "Identifier of the shortcut inside that application.",
}

M.DESC_ES = DESC_ES
M.DESC_EN = DESC_EN

local function langOf(lang: any): string
	if lang == "es" then return "es" end
	return "en"
end

-- Descripcion de un campo del formulario (nil si no hay texto para el).
function M.description(field: any, lang: any): string?
	if type(field) ~= "string" or field == "" then return nil end
	local es = langOf(lang) == "es"
	local primary = if es then DESC_ES else DESC_EN
	local fallback = if es then DESC_EN else DESC_ES
	local hit = primary[field]
	if type(hit) == "string" and hit ~= "" then return hit end
	hit = fallback[field]
	if type(hit) == "string" and hit ~= "" then return hit end
	return nil
end

return M
