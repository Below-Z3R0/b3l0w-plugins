--!strict
-- Vista de biblioteca: estado vacío honesto.
--
-- El backend todavía no expone playlists, canciones, álbumes ni artistas.
-- No hay una clave de estado `library`: mostrar una lista vacía con controles
-- inventados sería peor que decir que aún no está disponible.
--
-- Es un estado del kit (`kit.state`): mismo alto que el cuerpo, glifo +
-- título + descripción.

local kit = require("../../ui.luau")

local M: any = {}

function M.build(C: any, props: any): any
	return kit.state({
		kind = "empty",
		glyph = "library",
		title = C.t("panel.library.title"),
		description = C.t("panel.library.hint"),
		height = C.bodyHeight(),
	})
end

return M
