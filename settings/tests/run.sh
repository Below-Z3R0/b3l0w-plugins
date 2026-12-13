#!/usr/bin/env bash
# Corre el spec del shell de b3l0w/settings sin sesion grafica.
#
# El host de Noctalia carga los plugins de una forma que el CLI de Luau no
# imita:
#   1. resuelve `require("./lib/x.luau")` CON extension; Luau CLI la rechaza.
#   2. un modulo requireado no ve las globales del host (`ui`, `noctalia`).
#
# El runner arma UN chunk: host_stub + cada modulo lib/ inlineado en una funcion
# (sin sus require y expuestos como global con el nombre que el codigo usa) +
# el spec. El fuente del plugin no se toca; lo generado vive en .test/ y se
# borra al salir.
#
#   bash settings/tests/run.sh

set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$raiz/.test"
trap 'rm -rf "$tmp"' EXIT
rm -rf "$tmp"
mkdir -p "$tmp"

python3 - "$raiz" "$tmp" <<'PYGEN'
import json, pathlib, re, sys

raiz = pathlib.Path(sys.argv[1])
tmp = pathlib.Path(sys.argv[2])

# ── allowlist real del service (el spec la contrasta con la home) ──────────
service = (raiz / "service.luau").read_text(encoding="utf-8")
bloque = re.search(r"local TARGETS = \{(.*?)\n\}\n", service, re.S)
if bloque is None:
    sys.exit("service.luau: no encuentro local TARGETS = { ... }")
targets = re.findall(r"^\t([a-z_]+) = \{", bloque.group(1), re.M)
if not targets:
    sys.exit("service.luau: TARGETS vacio")
(tmp / "targets.luau").write_text(
    "return {\n" + "".join('\t"%s",\n' % t for t in targets) + "}\n", encoding="utf-8"
)

# ── manifest: el spec tambien chequea el contrato del panel ─────────────────
toml = (raiz / "plugin.toml").read_text(encoding="utf-8")
plugin_api = re.search(r"^plugin_api\s*=\s*(\d+)", toml, re.M)
if plugin_api is None or plugin_api.group(1) != "56":
    sys.exit("plugin.toml: plugin_api tiene que ser 56")
for campo, valor in (("width", "1100"), ("height", "760")):
    if not re.search(r"^%s\s*=\s*%s\s*$" % (campo, valor), toml, re.M):
        sys.exit(f"plugin.toml: el panel tiene que declarar {campo} = {valor}")

# ── i18n: paridad y claves dinamicas de la home y de Umbriel ───────────────
def hojas(node, prefijo=""):
    out = {}
    for key, value in node.items():
        if isinstance(value, dict):
            out.update(hojas(value, f"{prefijo}{key}."))
        else:
            out[f"{prefijo}{key}"] = value
    return out

en = hojas(json.loads((raiz / "translations/en.json").read_text(encoding="utf-8")))
es = hojas(json.loads((raiz / "translations/es.json").read_text(encoding="utf-8")))
faltan = sorted(set(en) ^ set(es))
if faltan:
    sys.exit("i18n sin paridad en/es: " + ", ".join(faltan))

home = (raiz / "lib/home.luau").read_text(encoding="utf-8")
claves_home = re.findall(r'(?:title|subtitle) = "([a-z0-9_.]+)"', home)
if len(claves_home) != 20:
    sys.exit(f"home.luau: esperaba 20 claves de tarjeta, hay {len(claves_home)}")
dinamicas = claves_home + ["umbriel.plan." + p for p in (
    "appearance", "windows", "input", "rules", "keybinds", "outputs", "presets"
)]
for clave in dinamicas:
    if clave not in en or clave not in es:
        sys.exit("i18n: falta la clave dinamica " + clave)

# ── el chunk: host stub + modulos inlineados + spec ────────────────────────
partes = [(raiz / "tests/host_stub.luau").read_text(encoding="utf-8")]
orden = [("keys", "keys"), ("tokens", "tokens"), ("theme", "theme"), ("layout", "layout"),
         ("ui", "kit"), ("prefs", "prefs"), ("home", "home"), ("screen", "screen")]
for archivo, global_ in orden:
    src = (raiz / "lib" / f"{archivo}.luau").read_text(encoding="utf-8")
    if src.startswith("--!strict\n"):
        src = src[len("--!strict\n"):]
    src = re.sub(r'^local \w+ = require\("\./[a-z_]+\.luau"\)\n', "", src, flags=re.M)
    partes.append(f"-- mod {archivo}\n{global_} = (function()\n{src}\nend)()\n")
partes.append('TARGETS = require("./targets")\n')
partes.append((raiz / "tests/home_cards_spec.luau").read_text(encoding="utf-8"))

destino = tmp / "spec.luau"
destino.write_text("\n".join(partes), encoding="utf-8")
PYGEN

if ! luau-compile --binary "$tmp/spec.luau" >/dev/null 2>"$tmp/compile.err"; then
	echo "el chunk generado no compila:"
	cat "$tmp/compile.err"
	exit 1
fi

luau "$tmp/spec.luau"
