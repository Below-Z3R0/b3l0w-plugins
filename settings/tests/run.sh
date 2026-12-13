#!/usr/bin/env bash
# Corre los specs de b3l0w/settings sin sesion grafica.
#
# El host de Noctalia carga los plugins de una forma que el CLI de Luau no
# imita:
#   1. resuelve `require("./lib/x.luau")` CON extension; Luau CLI la rechaza.
#   2. un modulo requireado no ve las globales del host (`ui`, `noctalia`).
#
# El runner arma UN chunk por spec: host_stub + cada modulo inlineado en una
# funcion (sin sus require y expuestos como global con el nombre que el codigo
# usa) + el spec. El fuente del plugin no se toca; lo generado vive en .test/ y
# se borra al salir.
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
for clave in claves_home:
    if clave not in en or clave not in es:
        sys.exit("i18n: falta la clave dinamica " + clave)

# Los dominios de Umbriel salen del snapshot, pero su label es i18n: se exige
# un minimo de labels para que borrar el bloque no pase en silencio.
labels = [k for k in en if k.startswith("umbriel.domain.")]
if len(labels) < 12:
    sys.exit(f"i18n: faltan labels de dominio (hay {len(labels)})")
for clave in ("umbriel.filter.all", "umbriel.filter.modified", "umbriel.filter.orphan",
              "umbriel.badge.orphan", "umbriel.badge.template", "umbriel.loading.title",
              "umbriel.empty.title", "umbriel.error.title", "umbriel.error.retry",
              "umbriel.structure.title", "umbriel.structure.save", "umbriel.structure.add",
              "umbriel.structure.delete", "umbriel.structure.deleteConfirm",
              "umbriel.structure.dirty", "umbriel.structure.count", "umbriel.structure.open",
              "umbriel.structure.countOne", "umbriel.structure.trial.label",
              "umbriel.structure.trial.keep", "umbriel.structure.trial.revert",
              "umbriel.structure.discard.title", "umbriel.structure.discard.desc",
              "umbriel.structure.discard.cancel", "umbriel.structure.discard.confirm"):
    if clave not in en or clave not in es:
        sys.exit("i18n: falta la clave de la pagina " + clave)

# Las siete raices del editor tienen label propio en los dos idiomas.
for suffix in ("window_rule", "layer_rule", "scratchpad", "workspace", "output",
               "effects_pool", "effects_preset"):
    clave = "umbriel.structure.label." + suffix
    if clave not in en or clave not in es:
        sys.exit("i18n: falta el label de raiz " + clave)

# Editor de atajos (B4): pestanas, campos, flags y errores en los dos idiomas.
claves_atajos = [
    "umbriel.keybinds.title", "umbriel.keybinds.save", "umbriel.keybinds.add",
    "umbriel.keybinds.delete", "umbriel.keybinds.deleteConfirm", "umbriel.keybinds.dirty",
    "umbriel.keybinds.list", "umbriel.keybinds.empty", "umbriel.keybinds.count",
    "umbriel.keybinds.countOne", "umbriel.keybinds.open", "umbriel.keybinds.openHint",
    "umbriel.keybinds.back", "umbriel.keybinds.retry", "umbriel.keybinds.submapDefault",
    "umbriel.keybinds.hint", "umbriel.keybinds.globalHint", "umbriel.keybinds.loading",
    "umbriel.keybinds.loadingDesc", "umbriel.keybinds.tab.keybinds", "umbriel.keybinds.tab.global",
    "umbriel.keybinds.field.chord", "umbriel.keybinds.field.action", "umbriel.keybinds.field.submap",
    "umbriel.keybinds.field.app", "umbriel.keybinds.field.id", "umbriel.keybinds.error.title",
    "umbriel.keybinds.error.chord", "umbriel.keybinds.error.action", "umbriel.keybinds.error.app",
    "umbriel.keybinds.error.id", "umbriel.keybinds.error.conflict",
    "umbriel.keybinds.error.globalConflict", "umbriel.keybinds.error.badMap",
    "umbriel.keybinds.error.backend",
]
# Un label por flag declarado en el modulo puro: si se agrega un flag sin i18n,
# el panel dibuja la clave cruda.
flags = re.findall(r'\{ key = "([a-z_]+)", kind = ', (raiz / "lib/umbriel/keybinds.luau").read_text(encoding="utf-8"))
if len(flags) < 5:
    sys.exit(f"keybinds.luau: esperaba al menos 5 flags, hay {len(flags)}")
for flag in flags:
    claves_atajos.append("umbriel.keybinds.flag." + flag)
for clave in claves_atajos:
    if clave not in en or clave not in es:
        sys.exit("i18n: falta la clave de atajos " + clave)

# ── sin claves de Umbriel hardcodeadas en los modulos de la pagina ────────
# Sólo literales citados: un comentario puede nombrar un dominio. `structures`
# queda afuera porque declara el ALCANCE de raices (no campos): los campos, los
# tipos y los rangos siguen saliendo del schema.
prohibidas = ['"appearance.', '"window_rule', '"layer_rule', '"input.device', '"scratchpad']
for archivo in sorted((raiz / "lib/umbriel").glob("*.luau")):
    if archivo.name == "structures.luau":
        continue
    texto = archivo.read_text(encoding="utf-8")
    for aguja in prohibidas:
        if aguja in texto:
            sys.exit(f"{archivo.name}: clave de Umbriel hardcodeada ({aguja})")

# ── los chunks: host stub + modulos inlineados + spec ─────────────────────
stub = (raiz / "tests/host_stub.luau").read_text(encoding="utf-8")
REQUIRE = re.compile(r'^local \w+ = require\("\./[a-z_/]+\.luau"\)\n', re.M)

def inline_lib(archivo, global_):
    src = (raiz / "lib" / f"{archivo}.luau").read_text(encoding="utf-8")
    if src.startswith("--!strict\n"):
        src = src[len("--!strict\n"):]
    src = REQUIRE.sub("", src)
    return f"-- mod {archivo}\n{global_} = (function()\n{src}\nend)()\n"

def inline_entry(nombre):
    src = (raiz / nombre).read_text(encoding="utf-8")
    if src.startswith("--!strict\n"):
        src = src[len("--!strict\n"):]
    return f"-- entry {nombre}\n{REQUIRE.sub('', src)}\n"

BASE = [("keys", "keys"), ("tokens", "tokens"), ("theme", "theme"), ("layout", "layout"),
        ("ui", "kit"), ("prefs", "prefs"), ("home", "home")]
UMBRIEL = [("umbriel/schema", "umbSchema"), ("umbriel/structures", "umbStructures"),
           ("umbriel/controls", "umbControls"), ("umbriel/page", "umbPage"),
           ("umbriel/structure_page", "structPage")]

def chunk(destino, modulos, spec, extra=""):
    partes = [stub]
    for archivo, global_ in modulos:
        partes.append(inline_lib(archivo, global_))
    if extra:
        partes.append(extra)
    partes.append((raiz / "tests" / spec).read_text(encoding="utf-8"))
    (tmp / destino).write_text("\n".join(partes), encoding="utf-8")

chunk("spec_home.luau", BASE + UMBRIEL + [("screen", "screen")], "home_cards_spec.luau",
      extra='TARGETS = require("./targets")\nstructures = umbStructures\n')
chunk("spec_umbriel.luau", BASE + UMBRIEL + [("screen", "screen")], "umbriel_page_spec.luau",
      extra='structures = umbStructures\n')
chunk("spec_structures.luau", [("umbriel/structures", "umbStructures")], "structures_spec.luau")
# bordes del tester (entradas raras): mismo modulo puro
chunk("spec_b3_edge.luau", [("umbriel/structures", "umbStructures")], "b3_edge_spec.luau")
chunk("spec_structure_page.luau", BASE + UMBRIEL + [("screen", "screen")], "structure_page_spec.luau",
      extra='structures = umbStructures\n')
chunk("spec_service.luau",
      [("keys", "keys"), ("umbriel/schema", "umbSchema"), ("umbriel/structures", "umbStructures")],
      "service_spec.luau",
      extra=inline_entry("service.luau"))
chunk("spec_keybinds.luau", [("umbriel/keybinds", "umbKeybinds")], "keybinds_spec.luau")
chunk("spec_keybinds_page.luau",
      BASE + UMBRIEL + [("umbriel/keybinds", "umbKeybinds"), ("umbriel/keybinds_page", "kbPage")]
      + [("screen", "screen")],
      "keybinds_page_spec.luau",
      extra='structures = umbStructures\nkeybinds = umbKeybinds\nkeybindsPage = kbPage\n')
PYGEN

total_ok=0
total_fallas=0
for spec in spec_home spec_umbriel spec_structures spec_b3_edge spec_structure_page spec_service spec_keybinds spec_keybinds_page; do
	if ! luau-compile --binary "$tmp/$spec.luau" >/dev/null 2>"$tmp/compile.err"; then
		echo "el chunk $spec no compila:"
		cat "$tmp/compile.err"
		exit 1
	fi
	# `|| true`: un spec con fallas termina en `error()` y, con `set -e`, el
	# runner moria ANTES de imprimir su TOTAL (el veredicto se perdia).
	salida="$(luau "$tmp/$spec.luau" 2>&1 || true)"
	echo "$salida"
	linea="$(echo "$salida" | sed -n 's/^TOTAL: \([0-9]*\) ok, \([0-9]*\) fallas$/\1 \2/p' | tail -1)"
	if [ -z "$linea" ]; then
		echo "el chunk $spec no imprimio su TOTAL"
		exit 1
	fi
	total_ok=$((total_ok + $(echo "$linea" | cut -d' ' -f1)))
	total_fallas=$((total_fallas + $(echo "$linea" | cut -d' ' -f2)))
done

echo "SUITE: $total_ok ok, $total_fallas fallas"
if [ "$total_fallas" -ne 0 ]; then
	exit 1
fi

