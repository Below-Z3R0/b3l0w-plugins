#!/usr/bin/env bash
# Verificación del front: i18n, compilación y specs puros.
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
temporal="$raiz/.pure-spec.luau"
trap 'rm -f "$temporal"' EXIT

python3 "$raiz/tests/check_i18n.py"

for archivo in "$raiz"/*.luau "$raiz"/lib/*.luau "$raiz"/lib/service/*.luau; do
	luau-compile "$archivo" >/dev/null
done
echo "compile OK"

python3 "$raiz/tests/inline.py"
luau-compile "$temporal" >/dev/null
luau "$temporal"
