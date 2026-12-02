#!/usr/bin/env python3
"""Arma un solo chunk de Luau con el host stub y los módulos puros inlineados.

`luau` corre sandboxed (sin io/os) y el require del host no existe acá: el
runner reemplaza cada module por una función que devuelve su tabla `M`.
"""
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SALIDA = RAIZ / ".pure-spec.luau"


def modulo(ruta, nombre, quitar=()):
    cuerpo = (RAIZ / ruta).read_text(encoding="utf-8")
    for patron in quitar:
        cuerpo = re.sub(patron, "", cuerpo, flags=re.MULTILINE)
    return f"local {nombre} = (function()\n{cuerpo}\nend)()\n"


def main():
    partes = [(RAIZ / "tests" / "host_stub.luau").read_text(encoding="utf-8")]
    partes.append(modulo("lib/keys.luau", "keys"))
    partes.append(modulo("lib/tokens.luau", "tokens"))
    partes.append(modulo("lib/format.luau", "format"))
    partes.append(
        modulo(
            "lib/panel_size.luau",
            "size",
            (r'^local tokens = require\("\./tokens\.luau"\)$',),
        )
    )
    partes.append(modulo("lib/workarea.luau", "workarea"))
    partes.append((RAIZ / "tests" / "spec_pure.luau").read_text(encoding="utf-8"))
    SALIDA.write_text("\n".join(partes), encoding="utf-8")


if __name__ == "__main__":
    main()
