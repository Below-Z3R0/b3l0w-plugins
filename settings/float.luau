--!strict
-- Entry del panel flotante (1100x700). El shell vive en lib/screen.luau; aca
-- solo se cablean los callbacks del host.

local screen = require("./lib/screen.luau")

function onOpen(context: any): ()
	screen.open(context, "float")
end

function onClose(): ()
	screen.close()
end

function onKey(chord: string, pressed: boolean): ()
	if pressed and chord == "Escape" then panel.close() end
end

function onConfigChanged(): ()
	screen.configChanged()
end
