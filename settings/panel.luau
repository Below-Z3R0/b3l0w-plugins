--!strict
-- Gemelo del entry flotante: mismo shell, cableado identico. El manifest monta
-- `float.luau` como panel `b3l0w/settings:panel` porque el modo elegido en B1 es
-- el flotante de 1100x760; este archivo queda para un futuro modo adjunto y
-- compila en las mismas suites.

local screen = require("./lib/screen.luau")

function onOpen(context: any): ()
	screen.open(context, "float")
end

function onClose(): ()
	screen.close()
end

function onConfigChanged(): ()
	screen.configChanged()
end
