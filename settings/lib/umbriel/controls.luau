--!strict
-- Control de un escalar según su tipo. Sin estado propio ni escrituras: cada
-- submit llama a `C.onSet(row, value)` y el service es el único que escribe.
--
-- Los eventos son los del contrato: `onChange` del toggle, `onDragEnd` del
-- slider y `onSubmit` del input. Nunca una escritura por tecla.

local M = {}

-- Paso del slider: entero 1; float 1/100 del rango (mínimo 0.001) para que
-- 0..1 tenga 100 posiciones y 0..1000 no tenga miles.
function M.step(row: any): number
	if row.type == "int" then return 1 end
	local min = tonumber(row.min)
	local max = tonumber(row.max)
	if min == nil or max == nil then return 0.01 end
	local span = max - min
	if span <= 0 then return 0.01 end
	local step = span / 100
	if step < 0.001 then step = 0.001 end
	return step
end

function M.hasRange(row: any): boolean
	local min = tonumber(row.min)
	local max = tonumber(row.max)
	return min ~= nil and max ~= nil and max > min
end

local function numeric(row: any, value: any): any
	local text = tostring(value or "")
	local number = tonumber(text)
	if number == nil then return nil end
	if row.type == "int" then return math.floor(number) end
	return number
end

-- Control de la fila. `C` trae tokens/theme/traductor/format y los callbacks
-- (`onSet`, `onInvalid`). El ancho lo fija la columna del control.
function M.build(C: any, row: any): any
	local tokens = C.tokens
	local theme = C.theme
	local width = tokens.umbriel.controlW
	if row.template then
		-- Plantilla de array: se muestra el valor efectivo, no se escribe.
		return ui.row({ width = width, height = tokens.umbriel.rowH - tokens.space.md, align = "center", justify = "end" }, {
			ui.label({
				text = C.format(row.value),
				fontSize = tokens.font.small,
				color = theme.muted(),
				maxWidth = width,
				maxLines = 1,
				textAlign = "end",
			}),
		})
	end
	if row.type == "bool" then
		return ui.toggle({
			key = "umb:toggle:" .. row.key,
			checked = row.value == true,
			onChange = function(value: any)
				local wanted = value
				if type(value) == "string" then wanted = value == "true" end
				C.onSet(row, wanted == true)
			end,
		})
	end
	if (row.type == "int" or row.type == "float") and M.hasRange(row) then
		-- `onDragEnd` no lleva argumentos: el valor se captura en `onChange`
		-- durante el arrastre y se escribe al soltar.
		local draft: number? = nil
		local value = tonumber(row.value)
		if value == nil then value = tonumber(row.min) end
		return ui.row({ width = width, gap = tokens.space.sm, align = "center" }, {
			ui.slider({
				key = "umb:slider:" .. row.key,
				width = width - tokens.umbriel.valueW,
				min = tonumber(row.min),
				max = tonumber(row.max),
				step = M.step(row),
				value = value,
				onChange = function(raw: any)
					draft = tonumber(raw)
				end,
				onDragEnd = function()
					if draft ~= nil then C.onSet(row, draft) end
				end,
			}),
			ui.label({
				text = C.format(row.value),
				fontSize = tokens.font.small,
				color = theme.muted(),
				width = tokens.umbriel.valueW,
				maxLines = 1,
				textAlign = "end",
			}),
		})
	end
	-- enum / string / color / int_or_string y numéricos sin rango: input de
	-- texto. La clave incluye el valor para que el host vuelva a sembrar el
	-- buffer después de un set o un reset.
	local seed = C.format(row.value)
	return ui.input({
		key = "umb:input:" .. row.key .. ":" .. seed,
		width = width,
		controlSize = "sm",
		fontSize = tokens.font.small,
		value = seed,
		submitOnEnter = true,
		onSubmit = function(text: any)
			local raw = tostring(text or "")
			if row.type == "int" or row.type == "float" then
				local number = numeric(row, raw)
				if number == nil then
					C.onInvalid(row)
					return
				end
				C.onSet(row, number)
				return
			end
			C.onSet(row, raw)
		end,
	})
end

return M
