--!strict
-- Entry del panel flotante: el mismo núcleo que el compacto, con otro modo.
--
-- El host es dueño del tamaño: el manifest declara este panel con 1240×860.
-- El modo se pasa al montar (`open(context, "float")`); una variable de
-- módulo pisada por `open(context)` era la que dibujaba el flotante como
-- compacto.

local screen = require("./lib/screen.luau")

function onOpen(context: any): ()
	screen.open(context, "float")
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
