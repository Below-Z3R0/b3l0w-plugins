--!strict
-- Identidad y claves de estado del plugin en un solo lugar.
-- Si cambia el slug, se cambia aca y no en cuatro entries.

local M = {
	id = "b3l0w/settings",
	-- Snapshot que publica el service (doctor + estado del backend).
	snapshot = "b3l0w_settings_state",
	-- Pedidos del panel hacia el service: { action, target?, nonce }.
	request = "b3l0w_settings_request",
	-- Pagina de Umbriel: indice agrupado por dominio + estado de la carga.
	umbriel = "b3l0w_settings_umbriel",
	-- Editor de estructuras (B3a): raiz, campos, valor completo y estado.
	structures = "b3l0w_settings_structures",
	-- Atajos de Umbriel (B4): mapa de keybinds + global shortcuts releidos.
	keybinds = "b3l0w_settings_keybinds",
	-- Presets de Noctalia (B5): lista shipped/user, detalle, diff y resultado
	-- de la ultima aplicacion.
	presets = "b3l0w_settings_presets",
	-- Navegacion por IPC: { page = "home"|"umbriel"|"structure"|"keybinds"|"presets", query?, filter?, domain?, root? }.
	nav = "b3l0w_settings_nav",
	-- Los muestra el footer del panel; la version viaja en el manifest y se
	-- repite aca porque el panel no lee el manifest en runtime.
	version = "0.1.0",
	backend = "b3l0w settings",
	-- Contrato de acciones espejado en la tabla ACTIONS del service. La suite
	-- compara las dos listas: una accion nueva toca este archivo y el service.
	actions = {
		"open", "refresh", "schema", "set", "reset", "nav", "structure",
		"save-structure", "delete-item", "trial-keep", "trial-revert",
		"keybinds", "save-keybinds", "save-global-shortcuts",
		"presets", "preset-show", "preset-apply", "preset-save", "preset-delete",
	},
}

return M
