--!strict
-- Kitty (P9b): modelo PURO de las dieciocho claves de `kitty.conf` que edita
-- la pagina Terminal.
--
-- Modulo puro: no habla con el host, no ejecuta nada, no toca el disco.
-- Recibe el texto de `~/.config/kitty/kitty.conf` y devuelve valores y
-- ocurrencias; edita linea a linea; valida rangos y enums; parsea la salida
-- de `fc-list` y de `fc-match`.
--
-- FORMATO REAL de kitty.conf (medido en la maquina, 188 lineas):
--
--     font_family      JetBrainsMono Nerd Font
--     font_size 11.0
--     cursor #f4b8e4
--     include themes/noctalia.conf
--
-- O sea: `clave valor` separado por ESPACIOS (no `clave = valor` como
-- `sunshine.conf`), con separadores ASCII decorativos, comentarios que
-- empiezan con `#`, dos claves duplicadas (`cursor` y `cursor_text_color`) y
-- una linea `include` que trae el tema de Noctalia.
--
-- Regla de comentarios (la de kitty): un `#` precedido de ESPACIO abre un
-- comentario final; el resto de la linea es el valor. Por eso
-- `color0  #51576d   # Black` vale `#51576d` y no incluye el texto final.
--
-- Reglas de la edicion (identicas a las de `sunshine_model.editConf`, pero
-- con el formato de kitty):
--   * se reemplazan TODAS las apariciones de la clave editable (las claves
--     duplicadas se actualizan en las dos, y la pagina avisa "2 ocurrencias");
--   * se preservan comentarios, separadores, orden y claves desconocidas;
--   * si la clave no existe, se agrega al final como `clave valor`;
--   * el resto del archivo (colores, `map`, `include`) queda intacto.
--
-- Lo que NO se hace: tocar `themes/noctalia.conf` (lo genera Noctalia), las
-- plantillas de Noctalia, `allow_remote_control`, `auto_reload_config`, los
-- `map` (keybinds) ni los colores.

local M = {}

-- ── las dieciocho claves editables ───────────────────────────────────────────
--
-- El orden es el de la UI. Son las unicas claves que esta pagina escribe:
-- cualquier otra se ignora (y el service la rechaza).

M.KEYS = {
	"font_family",
	"bold_font",
	"italic_font",
	"font_size",
	"cursor_shape",
	"cursor_blink_interval",
	"disable_ligatures",
	"background_opacity",
	"dynamic_background_opacity",
	"window_padding_width",
	"scrollback_lines",
	"scrollbar",
	"tab_bar_style",
	"tab_bar_edge",
	"confirm_os_window_close",
	"hide_window_decorations",
	"open_url_with",
	"url_style",
}

-- Schema de cada clave: tipo, rango, valores permitidos y default oficial
-- de kitty (doc https://sw.kovidgoyal.net/kitty/conf/).
--
-- `kind`:
--   "text"   texto libre (con `maxLen`)
--   "float"  numero con decimales (rango cerrado)
--   "int"    numero entero (rango cerrado)
--   "enum"   uno de `choices`
--   "bool"   "yes"/"no"
--
-- `default` es el default oficial de kitty: la pagina lo muestra como valor
-- cuando la clave no esta escrita en el archivo.

M.SCHEMA = {
	font_family = { kind = "text", maxLen = 120, default = "monospace" },
	bold_font = { kind = "text", maxLen = 120, default = "auto" },
	italic_font = { kind = "text", maxLen = 120, default = "auto" },
	font_size = { kind = "float", min = 6.0, max = 24.0, step = 0.5, default = 11.0 },
	cursor_shape = { kind = "enum", choices = { "block", "beam", "underline" }, default = "block" },
	cursor_blink_interval = { kind = "float", min = 0.0, max = 1.0, step = 0.05, default = 0.0 },
	disable_ligatures = { kind = "enum", choices = { "never", "always", "cursor" }, default = "never" },
	background_opacity = { kind = "float", min = 0.0, max = 1.0, step = 0.05, default = 1.0 },
	dynamic_background_opacity = { kind = "bool", default = "no" },
	window_padding_width = { kind = "int", min = 0, max = 24, default = 0 },
	scrollback_lines = { kind = "int", min = 0, max = 200000, default = 2000 },
	scrollbar = {
		kind = "enum",
		choices = { "scrolled", "always", "never", "hovered", "scrolled-and-hovered", "scrolled-or-hovered" },
		default = "scrolled",
	},
	-- `custom` no se ofrece: el usuario tendria que escribir el archivo a mano.
	tab_bar_style = { kind = "enum", choices = { "fade", "slant", "separator", "powerline" }, default = "fade" },
	tab_bar_edge = { kind = "enum", choices = { "top", "bottom", "left", "right" }, default = "bottom" },
	confirm_os_window_close = { kind = "int", min = -1, max = 1, default = -1 },
	hide_window_decorations = {
		kind = "enum",
		choices = { "no", "yes", "titlebar-only", "titlebar-and-corners" },
		default = "no",
	},
	open_url_with = { kind = "text", maxLen = 120, default = "default" },
	url_style = {
		kind = "enum",
		choices = { "none", "straight", "double", "curly", "dotted", "dashed" },
		default = "curly",
	},
}

-- Las claves de texto que son NOMBRES DE FUENTE: la validacion contra
-- `fc-list` es del service (el modelo puro no conoce la lista instalada).
M.FONT_KEYS = { font_family = true, bold_font = true, italic_font = true }

-- Los valores que significan "dejalo como esta" para una fuente.
M.FONT_ALIASES = { auto = true, monospace = true }

-- ── helpers ─────────────────────────────────────────────────────────────────

local function trim(text: any): string
	if type(text) ~= "string" then return "" end
	local out = string.match(text, "^%s*(.-)%s*$")
	return out or ""
end

local function str(value: any): string
	if type(value) == "string" then return value end
	if type(value) == "number" or type(value) == "boolean" then return tostring(value) end
	return ""
end

-- El schema de una clave (nil si no es editable).
function M.schemaFor(key: any): any?
	if type(key) ~= "string" then return nil end
	return M.SCHEMA[key]
end

-- Una clave es editable si esta en la allowlist de las dieciocho.
function M.isEditable(key: any): boolean
	if type(key) ~= "string" then return false end
	for _, name in ipairs(M.KEYS) do
		if name == key then return true end
	end
	return false
end

-- ── parseo ──────────────────────────────────────────────────────────────────

-- Saca el comentario final de un valor: kitty abre un comentario con un `#`
-- precedido de espacio. Un `#` pegado al valor (un color) NO abre nada.
local function stripComment(text: any): string
	local value = trim(text)
	local at = string.find(value, "%s#")
	if at == nil then return value end
	return trim(string.sub(value, 1, at - 1))
end

-- Parte una linea de kitty.conf en clave y valor.
--
-- El parser de kitty (medido en `/usr/lib/kitty/kitty/conf/utils.py:24`) es
-- `([a-zA-Z][a-zA-Z0-9_-]*)\s+(.+)$`: la clave y el VALOR separados por
-- espacios. NO existe la forma `clave=valor` (kitty ignora esas lineas) y el
-- valor es TODO lo que queda de la linea.
--
-- Un `#` al inicio de la linea es comentario. Un `#` precedido de espacio
-- dentro del valor abre un comentario final: por eso
-- `color0  #51576d   # Black` vale `#51576d`. (Medido con `kitty +runpy`:
-- el color parsea a `Color(81, 87, 109)` y no al texto con el comentario.)
--
-- Devuelve `nil` si la linea no es una directiva.
function M.parseLine(line: any): (string?, string?)
	if type(line) ~= "string" then return nil, nil end
	local clean = trim(line)
	if clean == "" then return nil, nil end
	if string.sub(clean, 1, 1) == "#" then return nil, nil end
	local key, rest = string.match(clean, "^([a-zA-Z][a-zA-Z0-9_-]*)%s+(.+)$")
	if key == nil then return nil, nil end
	return key, stripComment(rest)
end

-- Parsea el archivo entero.
--
-- Devuelve:
--   values      clave -> valor (la ULTIMA aparicion gana, como kitty)
--   occurrences clave -> cantidad de lineas con esa clave
--
-- Las claves duplicadas (`cursor` y `cursor_text_color` en el archivo real)
-- quedan con `occurrences == 2` para que la pagina lo avise.
function M.parseConf(text: any): { values: { [string]: string }, occurrences: { [string]: number } }
	local out: { values: { [string]: string }, occurrences: { [string]: number } } = { values = {}, occurrences = {} }
	if type(text) ~= "string" then return out end
	for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
		local key, value = M.parseLine(line)
		if key ~= nil and value ~= nil then
			out.values[key] = value
			out.occurrences[key] = (out.occurrences[key] or 0) + 1
		end
	end
	return out
end

-- El valor CRUDO de una clave en el mapa de valores ("" si no esta).
function M.rawValue(values: any, key: string): string
	if type(values) ~= "table" then return "" end
	return str(values[key])
end

-- El valor EFECTIVO de una clave: lo que dice el archivo o el default
-- oficial de kitty. El mapa es el CRUDO (`parseConf(...).values`), que es
-- lo que viaja por el estado del service y lo que usa la pagina.
function M.valueOf(values: any, key: string): string
	local value = M.rawValue(values, key)
	if value ~= "" then return value end
	local schema = M.SCHEMA[key]
	if schema == nil then return "" end
	return str(schema.default)
end

-- ── formato ─────────────────────────────────────────────────────────────────

-- Formato de un valor para `kitty.conf`.
--
-- kitty NO tiene comillas: el valor es todo lo que queda de la linea
-- (`key_pat` de `/usr/lib/kitty/kitty/conf/utils.py:24`). Medido con
-- `kitty +runpy`: `font_family "Foo Bar"` deja la familia como `"Foo Bar"`
-- CON las comillas. Por eso el valor se escribe crudo: sin comillas.
--
-- Lo unico que se rechaza es un salto de linea (romperia el archivo) y un
-- valor vacio (kitty lo ignora: la linea necesita `(.+)`).
function M.formatValue(value: any): string
	local text = str(value)
	if text == "" then return "" end
	return text
end

-- ── validacion ──────────────────────────────────────────────────────────────

-- Valida `key`/`value` contra el schema. Devuelve `(ok, errKey, normalized)`.
-- `errKey` es una palabra corta ("key", "value", "range", "choice", "int",
-- "float", "empty", "length") que la pagina traduce.
function M.validate(key: any, value: any): (boolean, string?, string?)
	if type(key) ~= "string" or key == "" then return false, "key", nil end
	local schema = M.SCHEMA[key]
	if schema == nil then return false, "key", nil end
	if type(value) == "number" then value = tostring(value) end
	if type(value) == "boolean" then value = value and "yes" or "no" end
	if type(value) ~= "string" then return false, "value", nil end
	if string.find(value, "\n", 1, true) ~= nil or string.find(value, "\r", 1, true) ~= nil then
		return false, "value", nil
	end
	local clean = trim(value)
	if clean == "" then return false, "empty", nil end
	if schema.kind == "enum" then
		for _, choice in ipairs(schema.choices or {}) do
			if clean == choice then return true, nil, clean end
		end
		return false, "choice", nil
	end
	if schema.kind == "bool" then
		if clean == "yes" then return true, nil, "yes" end
		if clean == "no" then return true, nil, "no" end
		return false, "choice", nil
	end
	if schema.kind == "int" then
		local number = tonumber(clean)
		if number == nil then return false, "int", nil end
		if number ~= math.floor(number) then return false, "int", nil end
		if schema.min ~= nil and number < schema.min then return false, "range", nil end
		if schema.max ~= nil and number > schema.max then return false, "range", nil end
		return true, nil, tostring(math.floor(number))
	end
	if schema.kind == "float" then
		local number = tonumber(clean)
		if number == nil then return false, "float", nil end
		if schema.min ~= nil and number < schema.min then return false, "range", nil end
		if schema.max ~= nil and number > schema.max then return false, "range", nil end
		return true, nil, clean
	end
	-- text
	if schema.maxLen ~= nil and #clean > schema.maxLen then return false, "length", nil end
	return true, nil, clean
end

-- ── edicion linea a linea ───────────────────────────────────────────────────

-- Reemplaza la linea de una clave (o todas sus apariciones) preservando el
-- resto del archivo.
--
-- * si la clave es editable y el valor valida, se reescribe la linea como
--   `clave valor` (con la separacion y el comentario final que ya tenia);
-- * si la clave no aparece, se agrega `clave valor` al final;
-- * si la clave no es editable o el valor no valida, el texto vuelve intacto.
function M.editConf(text: any, key: any, value: any): string
	local source = if type(text) == "string" then text else ""
	if not M.isEditable(key) then return source end
	local ok, _err, normalized = M.validate(key, value)
	if not ok then return source end
	local rendered = str(key) .. " " .. M.formatValue(normalized)
	if source == "" then return rendered .. "\n" end
	local out: { string } = {}
	local replaced = false
	local hadTrailingNewline = string.sub(source, -1) == "\n"
	for line in string.gmatch(source .. "\n", "([^\n]*)\n") do
		local indent = string.match(line, "^(%s*)") or ""
		local clean = trim(line)
		local matched = false
		if clean ~= "" and string.sub(clean, 1, 1) ~= "#" then
			local lineKey = M.parseLine(clean)
			if lineKey ~= nil and lineKey == key then
				matched = true
				-- Se conserva la separacion que ya usaba la linea (el
				-- archivo alinea las claves en columnas). `string.match`
				-- con dos capturas devuelve las DOS: la segunda es la
				-- separacion.
				local head = indent .. str(key)
				local _, spaces = string.match(clean, "^([%w_]+)(%s+)")
				if spaces ~= nil then head = head .. spaces else head = head .. " " end
				-- Comentario final: se conserva solo si el valor nuevo no
				-- trae un `#` (que kitty leeria como parte del valor).
				local replacement = head .. M.formatValue(normalized)
				if string.find(normalized, "#", 1, true) == nil then
					local trailing = string.match(clean, "%s+#(.*)$")
					if trailing ~= nil then replacement = replacement .. " #" .. trailing end
				end
				table.insert(out, replacement)
				replaced = true
			end
		end
		if not matched then table.insert(out, line) end
	end
	-- El gmatch con "\n" final agrega una ultima linea vacia: se descarta
	-- para no duplicar el salto al unir.
	if #out > 0 and out[#out] == "" then table.remove(out) end
	if not replaced then table.insert(out, rendered) end
	local joined = table.concat(out, "\n")
	-- El archivo conserva su salto final: si lo tenia, se mantiene; si se
	-- agrega una clave nueva, la linea nueva queda terminada.
	if joined ~= "" and (hadTrailingNewline or not replaced) then joined = joined .. "\n" end
	return joined
end

-- ── fuentes ─────────────────────────────────────────────────────────────────

-- Parsea la salida de `fc-list : family`.
--
-- Cada linea es una familia o varias separadas por coma:
--
--     Noto Sans CJK TC,Noto Sans CJK TC Medium
--
-- Devuelve la lista de familias NORMALIZADAS (sin duplicados) y ORDENADA.
function M.parseFonts(text: any): { string }
	local out: { string } = {}
	if type(text) ~= "string" then return out end
	local seen: { [string]: boolean } = {}
	for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
		local clean = trim(line)
		if clean ~= "" then
			for piece in string.gmatch(clean, "[^,]+") do
				local family = trim(piece)
				if family ~= "" and seen[family] == nil then
					seen[family] = true
					table.insert(out, family)
				end
			end
		end
	end
	table.sort(out)
	return out
end

-- Parseo POR TRAMOS de `fc-list` (mismo patron que el catalogo de XKB de
-- P9a): el callback del host tiene ~1 ms de CPU y la lista tiene ~700 lineas.
--
-- `state` es `{ seen = {}, list = {} }` y se va llenando.
function M.newFontState(): any
	return { seen = {}, list = {} }
end

function M.parseFontsChunk(text: any, pos: number, limit: number, state: any): any
	local out = { state = state, pos = pos, done = false }
	if type(text) ~= "string" then
		out.done = true
		return out
	end
	if type(state) ~= "table" then state = M.newFontState() end
	if type(state.seen) ~= "table" then state.seen = {} end
	if type(state.list) ~= "table" then state.list = {} end
	local count = 0
	while pos <= #text and count < limit do
		local lineEnd = string.find(text, "\n", pos, true)
		local line = ""
		if lineEnd == nil then
			line = string.sub(text, pos)
			pos = #text + 1
		else
			line = string.sub(text, pos, lineEnd - 1)
			pos = lineEnd + 1
		end
		count += 1
		local clean = trim(line)
		if clean ~= "" then
			for piece in string.gmatch(clean, "[^,]+") do
				local family = trim(piece)
				if family ~= "" and state.seen[family] == nil then
					state.seen[family] = true
					table.insert(state.list, family)
				end
			end
		end
	end
	out.pos = pos
	out.done = pos > #text
	return out
end

-- Termina el parseo: ordena la lista y la deja lista para publicar.
function M.finishFonts(state: any): { string }
	if type(state) ~= "table" or type(state.list) ~= "table" then return {} end
	local out = state.list
	table.sort(out)
	return out
end

-- Parsea la salida de `fc-match -f '%{family}\n' <familia>`: devuelve la
-- familia resuelta (la primera linea no vacia) o "".
function M.parseFcMatch(text: any): string
	if type(text) ~= "string" then return "" end
	for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
		local clean = trim(line)
		if clean ~= "" then return clean end
	end
	return ""
end

-- La fuente pedida NO esta instalada si `fc-match` resolvio otra familia.
--
-- Los alias (`auto`, `monospace`) no se marcan: kitty los resuelve solo.
function M.fontMissing(requested: any, resolved: any): boolean
	local want = trim(str(requested))
	if want == "" then return false end
	if M.FONT_ALIASES[want] == true then return false end
	local got = trim(str(resolved))
	if got == "" then return true end
	if got == want then return false end
	-- `Noto Sans Mono` pedido resuelve a `Noto Sans Mono`: sin aviso.
	if string.find(got, want, 1, true) ~= nil then return false end
	return true
end

return M
