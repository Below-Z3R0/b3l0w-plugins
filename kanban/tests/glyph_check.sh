#!/usr/bin/env bash
# Gate de glyphs (P10): todo glifo que el plugin dibuja existe en la fuente
# del host. Medido en /usr/share/noctalia/assets/fonts/tabler.json (5958
# glyphs). Si el host no expone la fuente, el gate se saltea (no es un fallo
# del plugin).
#
# Es un check de shell y no de Luau a propósito: el runner no resuelve
# `require` y el CLI de Luau de esta máquina no tiene `io` (no puede leer el
# JSON). El grep y el parseo los hace python.
set -uo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$raiz"

out="$(python3 - "$raiz" <<'PY'
import json
import pathlib
import re
import sys

raiz = pathlib.Path(sys.argv[1])
tabler = pathlib.Path("/usr/share/noctalia/assets/fonts/tabler.json")
if not tabler.exists():
    print("AVISO: sin tabler.json; gate de glyphs salteado")
    raise SystemExit(0)

glyphs = set(json.loads(tabler.read_text(encoding="utf-8")).keys())
patrones = (
    re.compile(r'(?<![A-Za-z0-9_])glyph\s*=\s*"([^"]+)"'),
    re.compile(r'ui\.glyph\(\{\s*name\s*=\s*"([^"]+)"'),
)
faltantes = []
for archivo in sorted(raiz.rglob("*.luau")):
    if "/tests/" in archivo.as_posix():
        continue
    for numero, linea in enumerate(archivo.read_text(encoding="utf-8").splitlines(), 1):
        for patron in patrones:
            for glyph in patron.findall(linea):
                if glyph not in glyphs:
                    faltantes.append(f"{archivo.relative_to(raiz)}:{numero}: {glyph}")

if faltantes:
    for item in faltantes:
        print("FAIL glyph inexistente en tabler.json: " + item)
    print(f"\n0 ok, {len(faltantes)} fallidos")
    raise SystemExit(1)

print(f"ok   {len(glyphs)} glyphs en tabler.json; los del plugin existen")
print("\n1 ok, 0 fallidos")
PY
)"

printf '%s\n' "$out"
resumen="${out##*$'\n'}"
if [[ "$resumen" =~ ^([0-9]+)\ ok,\ ([0-9]+)\ fallidos$ ]]; then
    [[ "${BASH_REMATCH[2]}" -eq 0 ]]
else
    exit 1
fi
