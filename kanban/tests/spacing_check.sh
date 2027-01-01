#!/usr/bin/env bash
# Gate de espaciado (P10): ninguna vista fija gap/padding/margin con un
# número. La escala vive en lib/tokens.luau, lib/layout.luau y lib/ui.luau
# (los dueños del design system); el resto usa tokens.space.*/tokens.gap.*
# o una primitiva de lib/ui.luau.
#
# Es un check de shell y no de Luau a propósito: el runner no resuelve
# `require` y el CLI de Luau de esta máquina no tiene `io`.
set -uo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$raiz"

out="$(python3 - "$raiz" <<'PY'
import pathlib
import re
import sys

raiz = pathlib.Path(sys.argv[1])
# Los dueños de la escala: ahí los números están permitidos.
dueños = {"tokens.luau", "layout.luau", "ui.luau"}
props = (
    "gap", "padding", "paddingH", "paddingV", "paddingLeft", "paddingRight",
    "paddingTop", "paddingBottom", "margin", "marginH", "marginV", "marginLeft",
    "marginRight", "marginTop", "marginBottom",
)
patron = re.compile(r"\b(" + "|".join(props) + r")\s*=\s*(-?\d+(?:\.\d+)?)\b")

faltantes = []
for archivo in sorted((raiz / "lib").rglob("*.luau")):
    if archivo.name in dueños:
        continue
    for numero, linea in enumerate(archivo.read_text(encoding="utf-8").splitlines(), 1):
        for match in patron.finditer(linea):
            faltantes.append(
                f"{archivo.relative_to(raiz)}:{numero}: {match.group(0)} — "
                "usá tokens.space.*/tokens.gap.* o una primitiva de ui.luau"
            )

if faltantes:
    for item in faltantes:
        print("FAIL " + item)
    print(f"\n0 ok, {len(faltantes)} fallidos")
    raise SystemExit(1)

print("ok   las vistas no fijan espaciado con números")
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
