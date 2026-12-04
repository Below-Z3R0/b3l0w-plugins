#!/usr/bin/env bash
# Verificación del front: i18n, compilación y specs (puros y de service).
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
puro="$raiz/.pure-spec.luau"
servicio="$raiz/.service-spec.luau"
pantalla="$raiz/.screen-spec.luau"
trap 'rm -f "$puro" "$servicio" "$pantalla"' EXIT

python3 "$raiz/tests/check_i18n.py"

for archivo in "$raiz"/*.luau "$raiz"/lib/*.luau "$raiz"/lib/service/*.luau "$raiz"/lib/screen/*.luau "$raiz"/lib/screen/views/*.luau; do
	luau-compile "$archivo" >/dev/null
done
echo "compile OK"

python3 "$raiz/tests/inline.py"

luau-compile "$puro" >/dev/null
luau "$puro"

luau-compile "$servicio" >/dev/null
luau "$servicio"

luau-compile "$pantalla" >/dev/null
luau "$pantalla"
