-- Fixture con entradas REALES medidas de `umbriel 1.0.0` (schema v1.0.0-45-gae24886b16f5)
-- via `b3l0w settings umbriel schema|snapshot` el 2026-12-14. Sin valores inventados.
umbFixture = {
	revision = "v1.0.0-45-gae24886b16f5",
snapshot = {
		revision = "v1.0.0-45-gae24886b16f5",
		values = {
			["animation.border.curve"] = { value = nil, type = "string", source = "default" },
			["animation.border.duration_ms"] = { value = nil, type = "int", source = "default" },
			["animation.border.effect"] = { value = "", type = "string", default = "", source = "default" },
			["animation.border.enabled"] = { value = true, type = "bool", default = true, source = "default" },
			["animation.windows_in.style"] = { value = "popin", type = "enum", default = "popin", source = "default" },
			["animation.dialogs.dim"] = { value = 0.3, type = "float", default = 0.3, source = "default" },
			["animation.dialogs.duration_ms"] = { value = 250, type = "int", default = 250, source = "default" },
			["colors.accent_primary"] = { value = "#ebbcbaFF", type = "color", default = "#7aa3ffff", source = "noctalia.toml" },
			["colors.background"] = { value = "#26233aFF", type = "color", default = "#141419ff", source = "noctalia.toml" },
			["colors.border.focused"] = { value = "#ebbcbaFF", type = "color", default = "#7aa3ffff", source = "noctalia.toml" },
			["hot_corners.bottom_left.action"] = { value = nil, type = "string", source = "default" },
			["appearance.tab_bar.font"] = { value = "sans 10", type = "string", default = "sans 10", source = "default" },
			-- H-04 (P13b): listas simples que el backend publica con el valor
			-- como array JSON (medidas del schema real de `umbriel 1.0.0`).
			["appearance.title_bar.buttons"] = { value = { "minimize", "maximize", "close" }, type = "string_array", default = { "minimize", "maximize", "close" }, source = "default" },
			["layout.extent_presets"] = { value = { 0.3333333333333333, 0.5, 0.6666666666666666 }, type = "float_array", default = { 0.3333333333333333, 0.5, 0.6666666666666666 }, source = "default" },
			["input.device[].accel_profile"] = { value = nil, type = "string", source = "default" },
			["input.touchpad.accel_profile"] = { value = nil, type = "string", source = "default" },
			-- P11: claves reales del teclado (medidas de `b3l0w settings umbriel snapshot`).
			["input.keyboard.layout"] = { value = "latam,gb", type = "string", default = "", source = "b3l0w/input.toml" },
			["input.keyboard.track_layout"] = { value = "global", type = "enum", default = "global", source = "default" },
			["effects.border"] = { value = "", type = "string", default = "", source = "default" },
			["window_rule[].blur"] = { value = nil, type = "bool", source = "default" },
			["scratchpad[].layout.gap"] = { value = nil, type = "int", source = "default" },
		},
	},
	schema = {
		version = "1.0.0",
		revision = "v1.0.0-45-gae24886b16f5",
		options = {
			{ path = "animation.border.curve", type = "string", format = "curve" },
			{ path = "animation.border.duration_ms", type = "int", min = 1, max = 10000 },
			{ path = "animation.border.effect", type = "string", format = "effect", default = "" },
			{ path = "animation.border.enabled", type = "bool", default = true },
			{ path = "animation.windows_in.style", type = "enum", values = { "popin", "zoom", "slide", "fade", "none" }, default = "popin" },
			{ path = "animation.dialogs.dim", type = "float", min = 0, max = 1, default = 0.3 },
			{ path = "animation.dialogs.duration_ms", type = "int", min = 1, max = 10000, default = 250 },
			{ path = "colors.accent_primary", type = "color", default = "#7aa3ffff" },
			{ path = "colors.background", type = "color", default = "#141419ff" },
			{ path = "colors.border.focused", type = "color", default = "#7aa3ffff" },
			{ path = "hot_corners.bottom_left.action", type = "string", format = "action" },
			{ path = "appearance.tab_bar.font", type = "string", default = "sans 10" },
			-- H-04 (P13b): las dos listas simples del schema real.
			{ path = "appearance.title_bar.buttons", type = "string_array", default = { "minimize", "maximize", "close" } },
			{ path = "layout.extent_presets", type = "float_array", default = { 0.3333333333333333, 0.5, 0.6666666666666666 } },
			{ path = "input.device[].accel_profile", type = "string", values = { "flat", "adaptive" }, format = "accel_profile" },
			{ path = "input.touchpad.accel_profile", type = "string", values = { "flat", "adaptive" }, format = "accel_profile" },
			{ path = "input.keyboard.layout", type = "string", default = "" },
			{ path = "input.keyboard.track_layout", type = "enum", values = { "global", "window" }, default = "global" },
			{ path = "effects.border", type = "string", format = "effect", default = "" },
			{ path = "window_rule[].blur", type = "bool" },
			{ path = "scratchpad[].layout.gap", type = "int", min = 0, max = 500 },
		},
	},
}
