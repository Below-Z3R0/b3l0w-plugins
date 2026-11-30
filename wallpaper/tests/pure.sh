#!/usr/bin/env bash
# Specs puros del plugin: store, panel_size y el puente al CLI, sin sesión
# gráfica ni procesos.
#
# `luau` no resuelve los `require` relativos desde un archivo temporal, así que
# cada módulo puro se INLINA dentro de una función que devuelve su tabla (el
# mismo truco que tests/run.sh usa para panel_size). Las dependencias también se
# inlinan: `keys` como tabla y `engine` antes que `store`.
#
#   ./tests/pure.sh            # los tres specs
#   ./tests/pure.sh store      # uno solo
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
trap 'rm -f "$raiz"/.pure-*.luau "$raiz"/.pure-*.err' EXIT

# Inlina un módulo: borra los `require` (los resuelve el preludio) y degrada los
# `export type`, que son ilegales dentro de una función.
modulo() {
	sed -e 's|^local keys = require("\./keys\.luau")|-- keys inline|' \
		-e 's|^local engine = require("\./engine\.luau")|-- engine inline|' \
		-e 's|^local tokens = require("\./tokens\.luau")|-- tokens inline|' \
		-e 's|^local theme = require("\./theme\.luau")|-- theme inline|' \
		-e 's|^local prefs = require("\./prefs\.luau")|-- prefs inline|' \
		-e 's|^export type |type |' \
		"$1"
}

# Todo lo puro que los specs comparten, en un solo scope de archivo.
preludio() {
	printf 'local keys = { id = "b3l0w/wallpaper", base_panel = "b3l0w/wallpaper:panel" }\n'
	printf 'local engine = (function()\n'
	modulo "$raiz/lib/engine.luau"
	printf '\nend)()\n'
	printf 'local tokens = (function()\n'
	modulo "$raiz/lib/tokens.luau"
	printf '\nend)()\n'
	printf 'local theme = (function()\n'
	modulo "$raiz/lib/theme.luau"
	printf '\nend)()\n'
	printf 'local prefs = (function()\n'
	modulo "$raiz/lib/prefs.luau"
	printf '\nend)()\n'
	printf 'local layout = (function()\n'
	modulo "$raiz/lib/layout.luau"
	printf '\nend)()\n'
	# Ojo: `ui` es un GLOBAL del host; el módulo se inlina como `ui_lib` para no
	# taparlo con un local (un local `ui` dejaría al host sin UI dentro del spec).
	printf 'local ui_lib = (function()\n'
	modulo "$raiz/lib/ui.luau"
	printf '\nend)()\n'
	printf 'local store = (function()\n'
	modulo "$raiz/lib/store.luau"
	printf '\nend)()\n'
	printf 'local size = (function()\n'
	modulo "$raiz/lib/panel_size.luau"
	printf '\nend)()\n'
	printf 'local cli = (function()\n'
	modulo "$raiz/lib/cli.luau"
	printf '\nend)()\n'
}

# Compila y corre un spec contra el preludio.
correr() {
	local nombre="$1" spec="$2"
	local temporal="$raiz/.pure-$nombre.luau"
	{
		preludio
		cat "$raiz/tests/$spec"
	} >"$temporal"

	if ! luau-compile --binary "$temporal" >/dev/null 2>"$temporal.err"; then
		echo "no compila: $spec"
		cat "$temporal.err"
		return 1
	fi
	echo "── $nombre ──"
	luau "$temporal"
}

casos=("$@")
if [ ${#casos[@]} -eq 0 ]; then
	casos=(store panel_size cli ui tema prefs)
fi

for caso in "${casos[@]}"; do
	case "$caso" in
		store) correr store store_spec.luau ;;
		panel_size) correr panel_size panel_size_spec.luau ;;
		cli) correr cli cli_spec.luau ;;
		ui) correr ui ui_spec.luau ;;
		tema) correr tema theme_spec.luau ;;
		prefs) correr prefs prefs_spec.luau ;;
		*)
			echo "caso desconocido: $caso (store|panel_size|cli|ui|tema|prefs)"
			exit 2
			;;
	esac
done
