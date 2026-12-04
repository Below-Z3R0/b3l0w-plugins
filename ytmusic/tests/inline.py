#!/usr/bin/env python3
"""Arma chunks de Luau con el host stub y los módulos inlineados.

`luau` corre sandboxed (sin io/os) y el require del host no existe acá: el
runner reemplaza cada module por una función que devuelve su tabla `M`.

Dos chunks:

- `pure`   -> host_stub + libs puras + tests/spec_pure.luau
- `service`-> host_stub + libs puras + lib/service/* + service.luau +
             tests/spec_service.luau

En el chunk de service los `require` se borran: el preludio ya tiene `keys`,
`state`, `feeds` y `playback` como locales del chunk, y el `cli` falso lo
define el spec (los módulos lo leen como global).
"""
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SALIDA_PURE = RAIZ / ".pure-spec.luau"
SALIDA_SERVICE = RAIZ / ".service-spec.luau"
SALIDA_SCREEN = RAIZ / ".screen-spec.luau"

REQUIRES = re.compile(r'^local [A-Za-z_][A-Za-z0-9_]* = require\("[^"]*"\)\n', re.MULTILINE)
REQUIRE_LINE = re.compile(r'^local [A-Za-z_][A-Za-z0-9_]* = require\("([^"]+)"\)$', re.MULTILINE)


def valida_requires():
    """Cada `require` tiene que resolver a un archivo real.

    El inliner borra los `require` para poder correr el chunk: sin esta
    comprobación, una ruta mal escrita (`../state.luau` en vez de
    `./state.luau`) pasaría el spec y sólo fallaría en el host.
    """
    for archivo in sorted(RAIZ.rglob("*.luau")):
        for ruta in REQUIRE_LINE.findall(archivo.read_text(encoding="utf-8")):
            destino = (archivo.parent / ruta).resolve()
            if not destino.is_file():
                raise SystemExit(f"require roto: {archivo.relative_to(RAIZ)} -> {ruta}")



def modulo(ruta, nombre, quitar=()):
    cuerpo = (RAIZ / ruta).read_text(encoding="utf-8")
    for patron in quitar:
        cuerpo = re.sub(patron, "", cuerpo, flags=re.MULTILINE)
    return f"local {nombre} = (function()\n{cuerpo}\nend)()\n"


def modulo_servicio(ruta, nombre):
    """Módulo de lib/service: sus requires los resuelve el preludio."""
    cuerpo = (RAIZ / ruta).read_text(encoding="utf-8")
    cuerpo = REQUIRES.sub("", cuerpo)
    return f"local {nombre} = (function()\n{cuerpo}\nend)()\n"


def entrada(ruta):
    """El entry del plugin: no devuelve tabla, define hooks globales."""
    cuerpo = (RAIZ / ruta).read_text(encoding="utf-8")
    return REQUIRES.sub("", cuerpo)


def libs_puras():
    partes = [modulo("lib/keys.luau", "keys")]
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
    return partes


def pantalla(stub):
    """Chunk del engine + fixture viejo para la paridad de pantalla."""
    partes = [stub]
    partes.extend(libs_puras())
    for ruta, nombre in (
        ("lib/anim.luau", "anim"),
        ("lib/layout.luau", "layout"),
        ("lib/prefs.luau", "prefs"),
        ("lib/theme.luau", "theme"),
        ("lib/columns.luau", "columns"),
        ("lib/sidebar.luau", "sidebar"),
        ("lib/playerbar.luau", "playerbar"),
    ):
        partes.append(modulo_servicio(ruta, nombre))
    for vista in ("feed", "search", "queue", "settings", "library", "discover"):
        partes.append(modulo_servicio(f"lib/screen/views/{vista}.luau", vista))
    partes.append(modulo_servicio("lib/screen/chrome.luau", "chrome"))
    partes.append(modulo_servicio("lib/screen/content.luau", "content"))
    partes.append(modulo_servicio("lib/screen/engine.luau", "engine"))
    partes.append(modulo_servicio("tests/fixtures/panel_old.luau", "old"))
    partes.append((RAIZ / "tests" / "spec_screen.luau").read_text(encoding="utf-8"))
    SALIDA_SCREEN.write_text("\n".join(partes), encoding="utf-8")


def main():
    valida_requires()
    stub = (RAIZ / "tests" / "host_stub.luau").read_text(encoding="utf-8")

    puras = [stub]
    puras.extend(libs_puras())
    puras.append((RAIZ / "tests" / "spec_pure.luau").read_text(encoding="utf-8"))
    SALIDA_PURE.write_text("\n".join(puras), encoding="utf-8")

    servicio = [stub]
    servicio.extend(libs_puras())
    servicio.append(modulo_servicio("lib/service/state.luau", "state"))
    servicio.append(modulo_servicio("lib/service/feeds.luau", "feeds"))
    servicio.append(modulo_servicio("lib/service/playback.luau", "playback"))
    servicio.append(modulo_servicio("lib/service/actions.luau", "actions"))
    servicio.append(entrada("service.luau"))
    servicio.append((RAIZ / "tests" / "spec_service.luau").read_text(encoding="utf-8"))
    SALIDA_SERVICE.write_text("\n".join(servicio), encoding="utf-8")

    pantalla(stub)


if __name__ == "__main__":
    main()
