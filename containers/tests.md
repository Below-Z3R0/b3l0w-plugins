# Verificación — b3l0w/containers

<!-- markdownlint-disable MD013 MD060 -->

El plugin **no tiene suite propia** (`tests/`): no hay specs que correr.
La verificación de este bloque (P10) son gates + un harness ad-hoc temporal.

## Gates (los que pasan hoy)

```bash
cd Plugins/branches/containers-p10

# 1. Espaciado: ningún gap/padding/margin numérico en las vistas.
python3 ~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/check_spacing.py containers
# -> OK: spacing

# 2. Compilación de todos los .luau (menos tests/).
find containers -name '*.luau' ! -path '*/tests/*' -print0 | xargs -0 -n1 luau-compile >/dev/null && echo compile OK

# 3. Lint del plugin.
noctalia plugins lint containers/
# -> b3l0w/containers  ok  /  0 errors, 0 warnings

# 4. Cero hex en el código de UI.
grep -rn '#[0-9A-Fa-f]\{6\}' containers --include='*.luau' | grep -v '/tests/' || echo "sin hex"

# 5. Glifos contra la fuente real de Tabler.
python3 - <<'EOF'
import json, re, pathlib
tab = json.load(open("/usr/share/noctalia/assets/fonts/tabler.json"))
usados = set()
for p in pathlib.Path("containers").rglob("*.luau"):
    t = p.read_text()
    usados |= set(re.findall(r'glyph\s*=\s*"([a-z0-9-]+)"', t))
    usados |= set(re.findall(r'ui\.glyph\(\{[^}]*?name\s*=\s*"([a-z0-9-]+)"', t))
faltan = sorted(g for g in usados if g not in tab)
print("glifos:", len(usados), "faltantes:", faltan)
EOF
```

Los gates de `noctalia plugins build` con `--check` **no** se usan: el CLI
0.5.1 consume `--registry` como valor de `--check` (bug conocido del CLI).

## Harness ad-hoc (P10)

El plugin no tiene `tests/`, así que el contrato del design system se
verifica con un harness **temporal**, fuera del repo: vive en el scratch
del perfil (`~/.hermes/profiles/coding/cache/scratch/`), con el prefijo
`hermes-verify-p10-`, y se borra al terminar.

Qué verifica (91 aserciones):

- **tokens**: la escala exacta de la familia (`space` 0/1/2/4/6/8/12/16/24,
  `radius` 6/8/12/16/999, `font` 10/11/12/13/16/20) y los gaps semánticos
  (`inline`/`field`/`row`/`section`/`page`).
- **theme roles-only**: el fallback de cada rol es SU NOMBRE
  (`on_surface`, `on_surface_variant`, `outline_variant`,
  `surface_container`, `primary`, `tertiary`, `error`, `secondary`), y
  `alpha(rol, a)` devuelve el sufijo `"rol/0.00"` (con recorte a 0..1).
  Se verifica además que `theme` **no** tenga `mix`, `hexToRgb` ni
  `rgbToHex`.
- **Superficies del contrato**: `rowFill` = `surface_container/0.35`,
  `cardFill` = `surface_container/0.45`, `hairline` = `outline_variant/0.55`,
  `selectedFill` = `primary/0.18`, `selectedBorder` = `primary/0.35`.
- **Un solo estado**: `kit.state` existe y `kit.emptyState`,
  `kit.loadingState` y `kit.errorState` **no**; el bloque trae glifo +
  título + descripción y `Retry` `sm`, con el alto que le pasa la vista.
- **Banner de error**: `error/0.16` de relleno, borde `error/0.55` de 1 px.
- **Primitivas**: `toolbar`/`actions`/`field`/`section`/`listRow`/`card`
  fijan su gap desde `tokens.gap.*`, y `props` gana sobre la geometría
  pero **no** sobre el gap interno.
- **Sin spacing fuera de la escala** en los nodos que arma el pie de página.

Dos adaptaciones son del CLI `luau` (el host de Noctalia no las necesita):
el `require` no acepta la extensión (`"./x"`, no `"./x.luau"`) y los
módulos requeridos no ven los globales del script principal (por eso el
stub mínimo se inyecta en cada copia temporal). El runner copia
`theme/tokens/ui/layout` a un directorio temporal, corre el harness y
borra todo al terminar.

## Captura

Sesión aislada `wayland-1` (`noctalia-test-session.sh`), con el worktree
como source `path` (`plugins source add p10-test path <worktree>` +
`plugins enable b3l0w/containers`).

- `b3l0w/containers:panel` (compacto) en tema oscuro y en tema claro.
- `b3l0w/containers:desktop` (barra lateral + dashboard) en ambos temas.
- Se revisó con `vision_analyze`: las filas y las tarjetas se leen, el
  borde hairline se ve, la selección de la barra lateral se marca y el
  pie queda completo.

Cerrar el panel, `plugins disable` y `plugins source remove p10-test`
antes de `$S stop`.
