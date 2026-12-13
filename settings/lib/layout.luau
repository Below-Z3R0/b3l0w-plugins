--!strict
-- Helpers de layout. El host mide; aca solo se piden relaciones.
-- Todos los numeros salen de `tokens`: la vista no repite medidas.

local tokens = require("./tokens.luau")

local M = {}

local L = tokens.layout

function M.merge(a: any, b: any): any
	local out: any = {}
	for _, source in ipairs({ a or {}, b or {} }) do
		if type(source) == "table" then
			for key, value in pairs(source) do out[key] = value end
		end
	end
	return out
end

function M.innerW(): number
	return L.panelW - L.pad * 2
end

function M.innerH(): number
	return L.panelH - L.pad * 2
end

-- Alto del cuerpo: area interna menos header, footer y los dos gaps.
function M.bodyH(): number
	return M.innerH() - L.headerH - L.footerH - L.gap * 2
end

function M.cardW(): number
	return math.floor((M.innerW() - L.gap * (L.columns - 1)) / L.columns)
end

function M.cardH(): number
	return math.floor((M.bodyH() - L.gap * (L.rows - 1)) / L.rows)
end

-- Raiz del panel flotante: declara el area INTERNA del modo. El host ya
-- inseta la superficie, asi que la raiz no lleva `fill` ni `padding`.
function M.page(props: any, children: { any }): any
	return ui.column(M.merge({
		width = M.innerW(),
		height = M.innerH(),
		gap = L.gap,
		align = "stretch",
	}, props), children)
end

return M
