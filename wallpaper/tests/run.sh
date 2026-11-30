#!/usr/bin/env bash
# Corre el spec de la pantalla sin sesión gráfica.
#
# `luau` no resuelve `require` relativos desde un archivo temporal, así que cada
# módulo se INLINA dentro de una función que devuelve su tabla (el mismo truco
# que tests/pure.sh). El orden importa: las dependencias van antes que sus
# consumidores y las vistas antes que `screen`.
#
#   ./tests/run.sh
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
temporal="$raiz/.panel-spec.luau"
trap 'rm -f "$temporal" "$temporal.err"' EXIT

# Quita los `require` (los resuelve el preludio) y degrada los `export type`,
# que son ilegales dentro de una función.
modulo() {
	sed -E -e 's|^local [A-Za-z_][A-Za-z0-9_]* = require\("[^"]*"\)$|-- require inline|' \
		-e 's|^export type |type |' \
		"$1"
}

inlina() {
	local nombre="$1" archivo="$2"
	printf 'local %s = (function()\n' "$nombre"
	modulo "$archivo"
	printf '\nend)()\n'
}

{
	cat "$raiz/tests/host_stub.luau"
	# Identidad y claves de estado: el service las publica con estos nombres.
	printf 'local keys = { id = "b3l0w/wallpaper", base_panel = "b3l0w/wallpaper:panel", status = "wes_status", catalog = "wes_catalog", store = "wes_store", nav = "wes_nav", screen = "wes_screen", request = "wes_request", panel_entry = "panel_entry" }\n'
	inlina tokens "$raiz/lib/tokens.luau"
	inlina theme "$raiz/lib/theme.luau"
	inlina prefs "$raiz/lib/prefs.luau"
	inlina kit "$raiz/lib/ui.luau"
	inlina size "$raiz/lib/panel_size.luau"
	inlina engine "$raiz/lib/engine.luau"
	inlina properties "$raiz/lib/views/properties.luau"
	inlina carousel "$raiz/lib/views/carousel.luau"
	inlina grid "$raiz/lib/views/grid.luau"
	inlina wallhaven "$raiz/lib/views/wallhaven.luau"
	inlina options "$raiz/lib/views/options.luau"
	inlina page "$raiz/lib/layout.luau"
	inlina screen "$raiz/lib/screen.luau"
	cat "$raiz/tests/panel_entry_shim.luau"
	cat "$raiz/tests/panel_spec.luau"
} >"$temporal"

if ! luau-compile --binary "$temporal" >/dev/null 2>"$temporal.err"; then
	echo "no compila:"
	cat "$temporal.err"
	exit 1
fi

echo "── panel (screen) ──"
luau "$temporal"
