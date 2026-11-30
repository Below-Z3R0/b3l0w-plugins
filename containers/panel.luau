--!strict
-- Entry del panel compacto: wrapper fino sobre el núcleo compartido.
-- El modo se pasa al montar; el tamaño lo declara el manifest
-- (`width = 760`, `height = "content"`, `max_height = 720`).

local screen = require("./lib/screen.luau")

function onOpen(context: any): ()
	screen.open(context, "compact")
end

function onClose(): ()
	screen.close()
end

function onKey(chord: string, pressed: boolean): ()
	screen.key(chord, pressed)
end

function onFrameTick(delta: number): ()
	screen.frameTick(delta)
end
