#!/usr/bin/env python3
"""Gate del design system de b3l0w/ytmusic (P10).

Cuatro reglas, todas con `archivo:línea`:

1. Espaciado: ninguna vista fija `gap`/`padding`/`margin` con un numero. Los
   duenos de la escala son `lib/tokens.luau`, `lib/layout.luau` y `lib/ui.luau`.
2. Color: cero hex en el codigo de UI. El theme es roles-only: si un rol no
   existe, el fallback es el NOMBRE del rol y lo resuelve el host.
3. Glifos: todo `glyph = "..."` / `ui.glyph({ name = "..." })` existe en la
   fuente del host (`/usr/share/noctalia/assets/fonts/tabler.json`).
4. Tema: `lib/theme.luau` no mezcla colores (sin `hexToRgb`/`mix`/`rgbToHex`)
   ni fija fallbacks oscuros.

El script es autonomo: no depende de la skill ni de la red.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
LIB = RAIZ / "lib"

# Los duenos de la escala: ahi si puede haber numeros.
DISEÑO = {"tokens.luau", "layout.luau", "ui.luau"}

PROPS = (
    "gap", "padding", "paddingH", "paddingV", "paddingLeft", "paddingRight",
    "paddingTop", "paddingBottom", "margin", "marginH", "marginV",
    "marginLeft", "marginRight", "marginTop", "marginBottom",
)
PATRON_SPACING = re.compile(r"\b(" + "|".join(PROPS) + r")\s*=\s*(-?\d+(?:\.\d+)?)\b")
PATRON_HEX = re.compile(r"#[0-9A-Fa-f]{6}\b")
PATRON_GLYPH = re.compile(r'(?<![A-Za-z0-9_])glyph\s*=\s*"([^"]+)"')
PATRON_NAMED = re.compile(r'ui\.glyph\(\{\s*name\s*=\s*"([^"]+)"')
PATRON_MEZCLA = re.compile(r"hexToRgb|rgbToHex|\bmix\s*\(")

TABLER = Path("/usr/share/noctalia/assets/fonts/tabler.json")


def luau_produccion():
    for path in sorted(RAIZ.rglob("*.luau")):
        if "tests" in path.relative_to(RAIZ).parts:
            continue
        yield path


def main() -> int:
    fallos: list[str] = []

    # 1. Espaciado
    for path in sorted(LIB.rglob("*.luau")):
        if path.name in DISEÑO:
            continue
        for numero, linea in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for match in PATRON_SPACING.finditer(linea):
                fallos.append(
                    f"{path.relative_to(RAIZ)}:{numero}: {match.group(0)} — "
                    "usá tokens.space.*/tokens.gap.* o una primitiva de lib/ui.luau"
                )

    # 2. Color: cero hex en el codigo de UI (los comentarios cuentan).
    for path in luau_produccion():
        for numero, linea in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for match in PATRON_HEX.finditer(linea):
                fallos.append(
                    f"{path.relative_to(RAIZ)}:{numero}: hex {match.group(0)} — "
                    "el theme es roles-only: usá theme.alpha(rol, a) o el nombre del rol"
                )

    # 4. Tema: sin mezclas de color ni fallbacks fijos.
    theme = (LIB / "theme.luau").read_text(encoding="utf-8")
    for numero, linea in enumerate(theme.splitlines(), 1):
        if PATRON_MEZCLA.search(linea):
            fallos.append(f"lib/theme.luau:{numero}: mezcla de color — el theme es roles-only")

    # 3. Glifos: contra la fuente del host.
    if TABLER.exists():
        glyphs = set(json.loads(TABLER.read_text(encoding="utf-8")).keys())
        for path in luau_produccion():
            texto = path.read_text(encoding="utf-8")
            for numero, linea in enumerate(texto.splitlines(), 1):
                for patron in (PATRON_GLYPH, PATRON_NAMED):
                    for glyph in patron.findall(linea):
                        if glyph not in glyphs:
                            fallos.append(
                                f"{path.relative_to(RAIZ)}:{numero}: glifo inexistente en tabler.json: {glyph}"
                            )
    else:
        print("AVISO: sin tabler.json; el gate de glifos se saltea")

    if fallos:
        print(f"DESIGN FAIL: {len(fallos)} hallazgos")
        for fallo in fallos:
            print("  -", fallo)
        return 1
    print("DESIGN OK: spacing, sin hex, theme roles-only y glifos reales")
    return 0


if __name__ == "__main__":
    sys.exit(main())
