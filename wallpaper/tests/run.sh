#!/usr/bin/env bash
# Corre el spec de la pantalla (y sus wrappers/widget) sin sesión gráfica.
#
# `luau` no resuelve `require` relativos desde un archivo temporal, así que cada
# módulo se INLINA dentro de una función que devuelve su tabla (el mismo truco
# que tests/pure.sh). Los entries reales también se cargan: el runner convierte
# `function onOpen` en `M.onOpen` para poder invocarlos y comparar el
# (modo, ancho, id) con `plugin.toml`.
#
#   ./tests/run.sh          # spec
#   ./tests/run.sh bench    # benchmark del render con 2400 items
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
caso="${1:-spec}"
temporal="$raiz/.panel-spec.luau"
trap 'rm -f "$temporal" "$temporal.err"' EXIT

# Quita los `require` (los resuelve el preludio) y degrada los `export type`,
# que son ilegales dentro de una función.
modulo() {
	sed -E -e 's|^local [A-Za-z_][A-Za-z0-9_]* = require\("[^"]*"\)$|-- require inline|' \
		-e 's|^export type |type |' \
		"$1"
}

# Igual que `modulo` pero publica los hooks como `M.*` para invocar un entry.
wrapper() {
	sed -E -e 's|^local [A-Za-z_][A-Za-z0-9_]* = require\("[^"]*"\)$|-- require inline|' \
		-e 's|^function onOpen|function M.onOpen|' \
		-e 's|^function onClose|function M.onClose|' \
		-e 's|^function onKey|function M.onKey|' \
		-e 's|^function onFrameTick|function M.onFrameTick|' \
		"$1"
}

inlina() {
	local nombre="$1" archivo="$2"
	printf 'local %s = (function()\n' "$nombre"
	modulo "$archivo"
	printf '\nend)()\n'
}

# Los 13 entries reales: M.onOpen pide el modo y el ancho de su manifest.
entries() {
	local archivo nombre
	for archivo in "$raiz"/panel.luau "$raiz"/float.luau "$raiz"/panel_e*.luau; do
		nombre="$(basename "$archivo" .luau)"
		printf 'local w_%s = (function()\nlocal M = {}\n' "$nombre"
		wrapper "$archivo"
		printf '\nreturn M\nend)()\n'
	done
}

# (id, entry, archivo, ancho, modo) leídos del manifest, no de una lista a mano.
manifest() {
	python3 - "$raiz/plugin.toml" <<'PY'
import sys, tomllib
m = tomllib.loads(open(sys.argv[1]).read())
print("local MANIFEST = {")
for p in m["panel"]:
    entry = p["entry"]
    print('\t{ id = "%s", entry = "%s", file = "%s", width = %d, mode = "%s" },'
          % (p["id"], entry, entry[:-5], int(p["width"]),
             "float" if p.get("placement") == "floating" else "compact"))
print("}")
print("local WRAPPERS = {")
for p in m["panel"]:
    print('\t%s = w_%s,' % (p["entry"][:-5], p["entry"][:-5]))
print("}")
PY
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
	# El widget real: define onClick/onRightClick/onMiddleClick/onScroll como
	# globales y se registra en los watchers al cargar.
	printf 'local widget = (function()\n'
	modulo "$raiz/widget.luau"
	printf '\nend)()\n'
	entries
	manifest
	cat "$raiz/tests/panel_entry_shim.luau"
	if [ "$caso" = "bench" ]; then
		cat "$raiz/tests/panel_bench.luau"
	else
		cat "$raiz/tests/panel_spec.luau"
	fi
} >"$temporal"

if ! luau-compile --binary "$temporal" >/dev/null 2>"$temporal.err"; then
	echo "no compila:"
	cat "$temporal.err"
	exit 1
fi

echo "── panel ($caso) ──"
luau "$temporal"
