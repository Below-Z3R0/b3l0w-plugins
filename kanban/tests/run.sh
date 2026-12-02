#!/usr/bin/env bash
# Specs del service modular y del panel. El `luau` de esta máquina no resuelve
# `require`, así que cada módulo se inlinea en un temporal antes de correr.
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$raiz"

build="$raiz/.build"
rm -rf "$build"
mkdir -p "$build"
trap 'rm -rf "$build"' EXIT

echo "== compilación =="
n=0
while IFS= read -r archivo; do
	luau-compile --binary "$archivo" >/dev/null
	n=$((n + 1))
done < <(find . -name '*.luau' ! -path './tests/*' ! -path './types/*' ! -path './.build/*')
echo "$n archivos compilan"

# github.luau es puro: se inlinea como `gh_mod` y reemplaza el require real.
inline_modulo() {
	local fuente="$1"
	local nombre="$2"
	if grep -qF 'require("../github.luau")' "$fuente"; then
		printf 'local gh_mod = (function()\n'
		cat lib/github.luau
		printf '\nend)()\n'
	fi
	printf 'local %s = (function()\n' "$nombre"
	sed 's|^local gh = require("../github.luau")$|local gh = gh_mod|' "$fuente"
	printf '\nend)()\n'
}

# armar <spec> <módulo> <nombre> [<módulo> <nombre> ...]
armar() {
	local spec="$1"
	shift
	local destino="$build/${spec%.luau}.luau"
	{
		while [ "$#" -gt 0 ]; do
			inline_modulo "$1" "$2"
			shift 2
		done
		cat "tests/$spec"
	} >"$destino"
}

armar service_board_spec.luau lib/service/board.luau board
armar service_meta_spec.luau lib/service/meta.luau meta
armar service_feeds_spec.luau lib/service/feeds.luau feeds
armar service_requests_spec.luau \
	lib/service/state.luau state \
	lib/service/actions.luau actions \
	lib/service/requests.luau requests
armar cli_spec.luau lib/cli.luau cli

echo "== fixture del panel =="
python3 tests/build_panel_fixture.py

echo "== specs =="
total_ok=0
total_fail=0

correr() {
	local etiqueta="$1"
	shift
	local salida resumen
	if ! salida="$("$@")"; then
		printf '%s\n' "$salida"
		echo "FALLÓ: $etiqueta"
		exit 1
	fi
	printf '%s\n' "$salida"
	resumen="${salida##*$'\n'}"
	if [[ "$resumen" =~ ^([0-9]+)\ ok,\ ([0-9]+)\ fallidos$ ]]; then
		total_ok=$((total_ok + BASH_REMATCH[1]))
		total_fail=$((total_fail + BASH_REMATCH[2]))
	else
		echo "sin resumen legible en $etiqueta: $resumen"
		exit 1
	fi
}

correr board luau "$build/service_board_spec.luau"
correr meta luau "$build/service_meta_spec.luau"
correr feeds luau "$build/service_feeds_spec.luau"
correr requests luau "$build/service_requests_spec.luau"
correr cli luau "$build/cli_spec.luau"
correr panel luau tests/panel_spec.luau

echo ""
echo "TOTAL: $total_ok ok, $total_fail fallidos"
[ "$total_fail" -eq 0 ]
