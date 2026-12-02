#!/usr/bin/env bash
# Runner de los specs del plugin: sin sesión gráfica y sin host real.
#
#   ./tests/run.sh            # all: design, panel_size, store y service
#   ./tests/run.sh pure       # design, panel_size, store + chequeo de settings
#   ./tests/run.sh service    # probe, actions y dispatch del service
#
# `luau` no resuelve los `require` relativos desde un archivo temporal, así que
# el runner INLINEA los módulos (en orden de dependencia) en un archivo único y
# lo corre con `luau`.
#
# El regex del `require` es global y no está anclado a `^local`: un módulo
# puede pedirlo en cualquier punto de la línea, y el camino puede ser
# "./x.luau" o "./sub/x.luau".
set -uo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
caso="${1:-all}"

case "$caso" in
all)
	specs="design_spec panel_size_spec store_spec service_spec"
	con_ajustes=1
	;;
pure)
	specs="design_spec panel_size_spec store_spec"
	con_ajustes=1
	;;
service)
	specs="service_spec"
	con_ajustes=0
	;;
*)
	echo "caso desconocido: $caso (all|pure|service)"
	exit 2
	;;
esac

# Los bundles viven fuera del repo: el árbol de trabajo queda limpio aunque
# el runner se corte.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Módulos inlined en orden de dependencia + el spec, todo en un chunk.
bundle() {
	python3 - "$raiz" "$1" <<'PY'
import os
import re
import sys

raiz, spec = sys.argv[1], sys.argv[2]

MODULES = [
    "lib/keys.luau",
    "lib/tokens.luau",
    "lib/theme.luau",
    "lib/prefs.luau",
    "lib/layout.luau",
    "lib/panel_size.luau",
    "lib/store.luau",
    "lib/ui.luau",
    "lib/fmt.luau",
    "lib/tail.luau",
    "lib/sun.luau",
    "lib/service/probe.luau",
    "lib/service/actions.luau",
    "lib/service/handle.luau",
]

PUBLIC = {
    "lib/keys.luau": "keys",
    "lib/tokens.luau": "tokens",
    "lib/theme.luau": "theme",
    "lib/prefs.luau": "prefs",
    "lib/layout.luau": "layout",
    "lib/panel_size.luau": "size",
    "lib/store.luau": "store",
    "lib/ui.luau": "kit",
    "lib/fmt.luau": "fmt",
    "lib/tail.luau": "tail",
    "lib/sun.luau": "sun",
    "lib/service/probe.luau": "probe",
    "lib/service/actions.luau": "actions",
    "lib/service/handle.luau": "dispatch",
}

# Global y sin anclar a `^local`: el require puede estar en cualquier punto
# de la línea, y el camino puede ser "./x.luau" o "./sub/x.luau".
REQUIRE = re.compile(r'require\(\s*"([^"]+)"\s*\)')


def read(path):
    with open(os.path.join(raiz, path)) as handle:
        return handle.read()


def internal(path):
    return "__mod_" + path.replace("/", "_").replace(".luau", "")


def dependencies(path):
    found = []
    for match in REQUIRE.finditer(read(path)):
        target = match.group(1)
        if not target.startswith("./"):
            continue
        resolved = os.path.normpath(os.path.join(os.path.dirname(path), target))
        found.append(resolved.replace(os.sep, "/"))
    return found


order = []
seen = set()


def visit(path):
    if path in seen:
        return
    seen.add(path)
    for dependency in dependencies(path):
        visit(dependency)
    order.append(path)


for module in MODULES:
    visit(module)

inlined = set(order)


# Cada `require` se reescribe al alias del módulo ya inlined: el regex corre
# sobre toda la línea, no sólo sobre un `local` al principio.
def rewrite_requires(source, origin):
    def replace(match):
        target = match.group(1)
        resolved = os.path.normpath(os.path.join(os.path.dirname(origin), target))
        resolved = resolved.replace(os.sep, "/")
        if resolved not in inlined:
            sys.exit("el runner no conoce el módulo " + resolved + " (desde " + origin + ")")
        return internal(resolved)

    return REQUIRE.sub(replace, source)


print("-- stub del host")
print(read("tests/host_stub.luau"))

for path in order:
    source = read(path)
    source = rewrite_requires(source, path)
    # El modo de Luau es por archivo: inlined, el `--!strict` de un módulo
    # no puede quedar a mitad del chunk.
    source = re.sub(r"(?m)^--!(strict|nonstrict|nocheck)\s*$", "-- (modo movido al chunk)", source)
    print("local %s = (function()" % internal(path))
    print(source)
    print("end)()")
    public = PUBLIC.get(path)
    if public:
        print("local %s = %s" % (public, internal(path)))

print("-- spec: %s" % spec)
print(rewrite_requires(read("tests/%s.luau" % spec), "tests/%s.luau" % spec))
PY
}

total=0
fallas=0

# El awk consume TODA la entrada (no `exit`): con `exit` el pipe cerraría
# antes y `pipefail` devolvería 141 sobre un resultado correcto.
contar() {
	printf '%s\n' "$1" | awk -F': ' -v clave="$2" '$0 ~ "^" clave ": " && !visto {print $2; visto=1}'
}

for spec in $specs; do
	archivo="$tmp/$spec.luau"
	bundle "$spec" >"$archivo"

	if ! luau-compile --binary "$archivo" >/dev/null 2>"$tmp/$spec.err"; then
		echo "── $spec ──"
		echo "no compila:"
		cat "$tmp/$spec.err"
		fallas=$((fallas + 1))
		continue
	fi

	salida="$(luau "$archivo" 2>&1)"
	codigo=$?
	echo "── $spec ──"
	printf '%s\n' "$salida"

	checks="$(contar "$salida" checks)"
	fallos_spec="$(contar "$salida" fallas)"
	total=$((total + ${checks:-0}))
	fallas=$((fallas + ${fallos_spec:-0}))

	if [ "$codigo" -ne 0 ]; then
		echo "el spec terminó con código $codigo"
		fallas=$((fallas + 1))
	fi
done

if [ "$con_ajustes" -eq 1 ]; then
	# ── el chequeo de settings ───────────────────────────────────────────
	#
	# Toda clave leída con `noctalia.getConfig("x")` en lib/prefs.luau tiene que
	# existir como `key = "x"` en plugin.toml.
	ajustes="$(python3 - "$raiz" <<'PY'
import os
import re
import sys
import tomllib

raiz = sys.argv[1]

with open(os.path.join(raiz, "plugin.toml"), "rb") as handle:
    manifest = tomllib.load(handle)

declaradas = {setting["key"] for setting in manifest.get("setting", [])}
with open(os.path.join(raiz, "lib", "prefs.luau")) as handle:
    prefs = handle.read()

usadas = sorted(set(re.findall(r'getConfig\(\s*"([^"]+)"\s*\)', prefs)))
faltan = [key for key in usadas if key not in declaradas]

print("checks: " + str(len(usadas)))
print("fallas: " + str(len(faltan)))
for key in faltan:
    print("FALLA: la clave " + key + " no esta declarada en plugin.toml")
PY
)"
echo "── settings ──"
printf '%s
' "$ajustes"
checks="$(contar "$ajustes" checks)"
fallos_spec="$(contar "$ajustes" fallas)"
total=$((total + ${checks:-0}))
fallas=$((fallas + ${fallos_spec:-0}))
fi

echo
echo "checks: $total, $fallas fallas"

if [ "$fallas" -ne 0 ]; then
	exit 1
fi
exit 0
