--!strict
-- Identidad y claves de estado del plugin en un solo lugar.
-- Si cambia el slug, se cambia aca y no en cuatro entries.

local M = {
	id = "b3l0w/settings",
	-- Snapshot que publica el service (doctor + estado del backend).
	snapshot = "b3l0w_settings_state",
	-- Pedidos del panel hacia el service: { action, target?, nonce }.
	request = "b3l0w_settings_request",
	-- Los muestra el footer del panel; la version viaja en el manifest y se
	-- repite aca porque el panel no lee el manifest en runtime.
	version = "0.1.0",
	backend = "b3l0w settings",
}

return M
