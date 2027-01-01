--!strict
-- Barra de reproducción del panel full.
--
-- Pista a la izquierda, scrubber y transporte al centro. Sin like, repeat
-- ni volumen: el backend no expone esas acciones y un botón muerto es peor
-- que no tenerlo. Es hermana del scroll del contenido, nunca hija.
--
-- Superficie: barra elevada con alpha y borde hairline; nunca un color
-- opaco.

local theme = require("./theme.luau")
local tokens = require("./tokens.luau")

local M = {}

M.HEIGHT = tokens.layout.playerbar

local function icon(glyph: string, tooltip: string, active: boolean, onClick: () -> ()): any
	return ui.button({
		glyph = glyph,
		variant = if active then "primary" else "ghost",
		controlSize = "sm",
		tooltip = tooltip,
		onClick = onClick,
	})
end

-- `player` es la tabla de PLAYER_KEY; `onAction` manda la acción al service.
function M.build(C: any, player: any, onAction: (string, any) -> ()): any
	local isPlaying = player.playing == true
	local isPaused = player.paused == true
	local isLoading = player.starting == true
	local title = tostring(player.title or "")
	local hasTrack = title ~= ""
	if not hasTrack then
		title = C.t("panel.nothing_playing")
	end
	local artist = tostring(player.artist or "")
	local duration = tonumber(player.duration) or 0
	local position = math.min(tonumber(player.position) or 0, duration)

	local thumbPath = player.thumb_path
	if (type(thumbPath) ~= "string" or thumbPath == "") and type(player.thumb) == "string" then
		thumbPath = player.thumb
	end
	local thumb: any
	if type(thumbPath) == "string" and thumbPath ~= "" then
		thumb = ui.image({ path = thumbPath, width = 48, height = 48, radius = tokens.radius.md, fit = "cover" })
	else
		thumb = ui.box({ width = 48, height = 48, radius = tokens.radius.md, fill = theme.placeholderFill() })
	end

	local left = ui.row({ key = "pb-now", gap = tokens.gap.row, align = "center", width = 340 }, {
		thumb,
		ui.column({ gap = tokens.space.xxs, flexGrow = 1, minWidth = 0 }, {
			ui.label({
				text = title,
				fontSize = tokens.font.label,
				fontWeight = "bold",
				color = theme.text(),
				maxLines = 1,
				maxWidth = 300,
			}),
			ui.label({
				text = artist,
				fontSize = tokens.font.body,
				color = if isPlaying then theme.accent() else theme.muted(),
				maxLines = 1,
				maxWidth = 300,
			}),
		}),
	})

	local playGlyph = if isLoading then "loader" else (if isPlaying and not isPaused then "player-pause" else "player-play")
	local seekValue = if C.S.seekDraft ~= nil then C.S.seekDraft else math.floor(position)

	local center = ui.column({
		key = "pb-center",
		flexGrow = 1,
		minWidth = 0,
		align = "center",
		justify = "center",
		gap = tokens.space.xs,
	}, {
		ui.row({ key = "pb-scrub", align = "center", gap = tokens.gap.row }, {
			ui.label({ text = C.clock(position), fontSize = tokens.font.micro, color = theme.dim() }),
			ui.slider({
				key = "pb-seek",
				min = 0,
				max = math.max(1, duration),
				step = 1,
				value = seekValue,
				flexGrow = 1,
				controlSize = "sm",
				onChange = function(value: any)
					C.S.seekDraft = tonumber(value) or 0
				end,
				onDragEnd = function(value: any)
					local seconds = tonumber(value) or C.S.seekDraft or 0
					C.S.seekDraft = nil
					onAction("seek", { seconds = seconds })
				end,
			}),
			ui.label({ text = C.clock(duration), fontSize = tokens.font.micro, color = theme.dim() }),
		}),
		ui.row({ key = "pb-controls", align = "center", justify = "center", gap = tokens.gap.inline }, {
			icon("arrows-shuffle", C.t("panel.shuffle"), player.shuffle == true, function()
				onAction("shuffle", {})
			end),
			icon("player-track-prev", "", false, function()
				onAction("prev", {})
			end),
			ui.button({
				key = "pb-play",
				glyph = playGlyph,
				variant = "primary",
				controlSize = "md",
				tooltip = if isPaused or not isPlaying then C.t("panel.play") else C.t("panel.pause"),
				onClick = function()
					-- El service decide `pause` o `resume` según el estado vivo.
					onAction("pause", {})
				end,
			}),
			icon("player-track-next", "", false, function()
				onAction("next", {})
			end),
			icon("player-stop", C.t("panel.stop"), false, function()
				onAction("stop", {})
			end),
		}),
	})

	return ui.row({
		key = "player-bar",
		gap = tokens.gap.section,
		align = "center",
		height = M.HEIGHT,
		paddingH = tokens.space.xl,
		paddingV = tokens.space.md,
		fill = theme.raisedFill(),
		radius = tokens.radius.md,
		border = theme.hairline(),
		borderWidth = 1,
	}, { left, center })
end

return M
