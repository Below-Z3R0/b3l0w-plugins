#!/usr/bin/env bash
# Specs puros del plugin: store, panel_size, el puente al CLI y el design
# system, sin sesión gráfica ni procesos.
#
# `luau` no resuelve los `require` relativos desde un archivo temporal, así que
# cada módulo puro se INLINA dentro de una función que devuelve su tabla (el
# mismo truco que tests/run.sh usa para panel_size). Las dependencias también se
# inlinan: `keys` como tabla, `engine` antes que `store`, `tokens`/`theme`/`prefs`
# antes que `ui` y `layout`.
#
#   ./tests/pure.sh                 # todos los casos
#   ./tests/pure.sh store edge_cli  # los que se pidan
#
# Los specs acumulan sus fallas y terminan con error: un caso rojo NO corta la
# suite, se lista al final y el runner sale 1.
set -uo pipefail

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
		-e 's|^local gpuprobe = require("\./gpuprobe\.luau")|-- gpuprobe inline|' \
		-e 's|^local cli = require("\.\./cli\.luau")|-- cli inline|' \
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
	# Medición de GPU y sus consumidores: `probe` requiere gpuprobe, así que va
	# después. Las fuentes se apoyan en `cli`, que ya está arriba; los specs
	# reemplazan `cli.we` por un stub síncrono.
	printf 'local gpuprobe = (function()\n'
	modulo "$raiz/lib/gpuprobe.luau"
	printf '\nend)()\n'
	printf 'local cycle = (function()\n'
	modulo "$raiz/lib/cycle.luau"
	printf '\nend)()\n'
	printf 'local probe = (function()\n'
	modulo "$raiz/lib/probe.luau"
	printf '\nend)()\n'
	printf 'local sources_engine = (function()\n'
	modulo "$raiz/lib/sources/engine.luau"
	printf '\nend)()\n'
	printf 'local sources_local = (function()\n'
	modulo "$raiz/lib/sources/local.luau"
	printf '\nend)()\n'
	printf 'local sources_wh = (function()\n'
	modulo "$raiz/lib/sources/wallhaven.luau"
	printf '\nend)()\n'
}

# Compila y corre un spec contra el preludio. Devuelve el código de `luau`.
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
	casos=(store panel_size cli ui tema prefs sources cycle probe edge_store edge_panel_size edge_cli edge_ui edge_theme edge_prefs)
fi

fallos=()
for caso in "${casos[@]}"; do
	estado=0
	case "$caso" in
		store) correr store store_spec.luau || estado=$? ;;
		panel_size) correr panel_size panel_size_spec.luau || estado=$? ;;
		cli) correr cli cli_spec.luau || estado=$? ;;
		ui) correr ui ui_spec.luau || estado=$? ;;
		tema) correr tema theme_spec.luau || estado=$? ;;
		prefs) correr prefs prefs_spec.luau || estado=$? ;;
		sources) correr sources sources_spec.luau || estado=$? ;;
		cycle) correr cycle cycle_spec.luau || estado=$? ;;
		probe) correr probe probe_spec.luau || estado=$? ;;
		edge_store) correr edge_store edge_store.luau || estado=$? ;;
		edge_panel_size) correr edge_panel_size edge_panel_size.luau || estado=$? ;;
		edge_cli) correr edge_cli edge_cli.luau || estado=$? ;;
		edge_ui) correr edge_ui edge_ui.luau || estado=$? ;;
		edge_theme) correr edge_theme edge_theme.luau || estado=$? ;;
		edge_prefs) correr edge_prefs edge_prefs.luau || estado=$? ;;
		*)
			echo "caso desconocido: $caso (store|panel_size|cli|ui|tema|prefs|edge_*)"
			exit 2
			;;
	esac
	if [ "$estado" -ne 0 ]; then
		fallos+=("$caso")
	fi
done

echo
if [ ${#fallos[@]} -gt 0 ]; then
	echo "en rojo: ${fallos[*]}"
	exit 1
fi
echo "todo verde"
