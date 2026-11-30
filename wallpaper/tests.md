# tests.md — b3l0w/wallpaper

Inventario de specs. `tests/run.sh` cubre la pantalla nueva (93 checks, sin red);
`tests/pure.sh` cubre la base F2 (store, panel_size, cli, tema, ui, prefs) y los módulos de F3a
(sources, cycle, probe) con módulos inlinados y stubs del host, sin sesión gráfica ni procesos.

## Cómo correr

```bash
cd wallpaper

luau-compile tests/edge_*.luau     # sintaxis de los specs nuevos
./tests/pure.sh                    # 1259 checks (342 base + 688 de borde + 229 de F3a)
./tests/pure.sh store edge_cli     # un subconjunto
./tests/run.sh                     # 93 checks de la pantalla (screen + views)
```

`pure.sh` inlina cada módulo puro dentro de una función (`keys`, `engine`, `tokens`, `theme`,
`prefs`, `layout`, `ui` como `ui_lib`, `store`, `panel_size`, `cli`, `playback`, `outputs`,
`gpuprobe`, `cycle`, `probe`, `sources_engine`, `sources_local`, `sources_wh`) porque `luau` no resuelve los
`require("./x.luau")` del host desde un archivo temporal. Los specs incrustan sus fixtures
y reemplazan el global `noctalia`; nada toca disco real ni lanza procesos (`runAsync` se
intercepta). Los specs de fuentes reemplazan además `cli.we` por un stub síncrono.

Un caso rojo **no corta** la suite: se lista al final y `pure.sh` sale 1. Dentro de cada spec,
`check`/`eq` acumulan las fallas y las reportan todas juntas antes de fallar, así una falla no
esconde las siguientes.

## Specs

| Archivo | Caso | Qué cubre | Checks | Estado |
|---|---|---|---|---|
| `tests/store_spec.luau` | `store` | defaults, migrate, block, favoritos, overrides, copias, disco | 129 | verde |
| `tests/panel_size_spec.luau` | `panel_size` | escalera, `tierFor`, `entryFor`, celdas, carrusel, grilla | 45 | verde |
| `tests/panel_spec.luau` | `panel` (`run.sh`) | escalera y `desired()`, compacto/flotante, carrusel 3/5 y minimal, grilla con alto numérico y `revealKey`, click/teclas, selección y ciclo, Wallhaven (chips/pager/error/carga), vacío y error de catálogo, opciones (engine, debug, PgDn), propiedades, GPU, watchers y props inválidas | 93 | verde |
| `tests/cli_spec.luau` | `cli` | citado, `apply`/`stop`/`status`/`wallhaven`, callbacks | 46 | verde |
| `tests/ui_spec.luau` | `ui` | tokens, layout, `closeAction`, primitivas, árboles | 60 | verde |
| `tests/theme_spec.luau` | `tema` | roles por nombre, tema claro/oscuro, alfa, fallbacks | 44 | verde |
| `tests/prefs_spec.luau` | `prefs` | defaults y valores válidos de la config | 18 | verde |
| `tests/sources_spec.luau` | `sources` | `args` de `list`/`scan`/`wallhaven search`, normalización de las tres fuentes, `from_path`, miniaturas, `api_page`/`last_page`, whitelists de filtros, dedupe de páginas, `{ ok, items }`, `find_root` y propagación de errores con `cli` stubbeado y con `cli.json` real (exit 1) | 96 | verde |
| `tests/cycle_spec.luau` | `cycle` | `sanitize_ids`, minutos, orden, secuencial con vuelta, aleatorio con `rng` inyectado, vencimiento y bloque `cycle` de `wes_status` | 36 | verde |
| `tests/probe_spec.luau` | `probe` | umbral con piso/techo/NaN, duraciones, veredicto `heavy`/`ok`, fases warmup→sample→finish, cola de `probe_all` | 28 | verde |
| `tests/playback_spec.luau` | `playback` | orden `stop` → `setWallpaper` en imagen/Wallhaven, descarga y caché, fallos de entrada, `pids`/`signal_pids`/`signal` para motor y mpvpaper, `map_status` con 0/1/2 procesos, item anidado y array plano | 44 | verde |
| `tests/outputs_spec.luau` | `outputs` | `is_real`/`real`/`targets` (nunca `"*"`), `jobs` por salida con su id y `prune` de procesos muertos | 25 | verde |
| `tests/edge_store.luau` | `edge_store` | entrada no-tabla, versión futura, campos extra, `blocklist`/`favorites`/`cycle.ids` con tipos raros, `wallhaven_filters`, `view` parcial, `defaults()` completo, aislamiento de las 6 mutaciones, rangos de `engine.Opts`, idempotencia | 183 | verde |
| `tests/edge_panel_size.luau` | `edge_panel_size` | `tierFor` 0/1/799/800/1900/1901/100000/negativo/NaN, `entryFor` por escalón contra las 12 entries, `slots` 0/1/2/5/99, `gap` negativo, `card_w` 0/1/5000, matriz de 700 combinaciones, `grid` | 153 | verde |
| `tests/edge_cli.luau` | `edge_cli` | `quote` con apóstrofos/comillas/saltos/tabs/unicode/metacaracteres, args vacíos, `--opts`/`--props` que no serializan (encoder que lanza, nil, tabla, vacío), toggles de video, `stop`/`status`, callbacks con resultado nil, `wallhaven` | 99 | verde |
| `tests/edge_ui.luau` | `edge_ui` | huecos en acciones de `header`/`banner`, acciones vacías o con claves no numéricas, `closeAction` con ajuste true/false/ausente/0, `card` con opts nil/{} y ceros explícitos, `section`/`layout.page`/`layout.scroll` en orden, `tabs`/`pager`/`imageCard` | 90 | verde |
| `tests/edge_theme.luau` | `edge_theme` | `getColor` nil/vacío/no-string/que lanza, `isDarkMode` nil/string/número/que lanza, alfa fuera de 0..1 (incluye NaN e infinitos), paleta parcial, hex derivados | 123 | verde |
| `tests/edge_prefs.luau` | `edge_prefs` | host sin `getConfig`, config que lanza, tipos equivocados, mayúsculas, defaults | 40 | verde |

## Bordes cerrados (review-loop 2)

Los cuatro specs quedaron como los dejó el tester: el arreglo fue en producción y no se aflojó
una sola aserción.

| ID | Sev | archivo:línea | Escenario | Impacto | Fix sugerido |
|---|---|---|---|---|---|
| edge-store-1 | BAJA | `lib/store.luau:415` | `store.migrate({ wallhaven_filters = { max = 0/0 } })` → `wallhaven_filters.max` sigue siendo NaN (igual con `page = 1/0`). Todo el resto del archivo pasa números por `asNumber()` (finito); los filtros sólo miran `type(...) == "number"`. | `save()` serializa un estado con NaN/Infinity, que JSON no admite: el `state.json` no vuelve a leerse igual y el tópico de Wallhaven viaja con basura al backend (ver edge-cli-1). | Validar con `asNumber(raw_value)` en el mismo `if`, como `cleanBlocklist`/`cycle.minutes`. |
| edge-cli-1 | BAJA | `lib/cli.luau:193-196` | `cli.wallhaven({ page = 0/0 })` arma `b3l0w we 'wallhaven' 'search' '--page' 'nan' '--json'` (ídem `'inf'`). | El backend recibe una página imposible y falla la búsqueda; el usuario ve "respuesta inválida" sin causa. Encadenado con edge-store-1, el valor puede venir del propio `state.json`. | En la rama numérica: `if value == value and value ~= math.huge and value ~= -math.huge then` antes de `math.floor`. |
| edge-size-1 | BAJA | `lib/panel_size.luau:73` (y `:77`, `:91`) | `size.maxCellIn(1500, 0, 8)` → `inf`; `size.maxCard(0, 8)` → `inf`; `size.carousel(0, 8, 0, 1200)` → `(1200, inf)`. `available / slots` sin guarda. | El panel usa `maxCellIn` directo (`panel.luau:925`, con `carouselSlots()` sin normalizar): un `slots` 0 pone el ancho de tarjeta en infinito y rompe el layout del host. Hoy `store` normaliza 3/5, pero la función es API pública y F3 agrega el control de slots. | Normalizar `slots` al piso 1 antes de dividir (`local n = math.max(1, slots)`) o devolver 80 cuando `slots < 1`. |
| edge-ui-1 | BAJA | `lib/ui.luau:74` | Con `noctalia.getSetting` ausente (host viejo) o lanzando: `ui.closeAction()` propaga el error. | Un host sin ese ajuste tumba el render completo de la cabecera; `theme.luau` y `prefs.luau` ya envuelven sus lecturas del host en `pcall` por la misma razón (API 43 vs. hosts viejos). | `local ok, value = pcall(noctalia.getSetting, "shell.show_close_buttons"); if ok and value == false then return nil end`. |

Cierre: `edge-store-1` → ef7d814 · `edge-size-1` → 432969a · `edge-cli-1` → ed493c7 ·
`edge-ui-1` → 9a3bc39. `./tests/pure.sh` sale 0 y `./tests/run.sh` sigue 117/117.

## Ejes cubiertos fuera de los specs

- `lib/layout.luau` se prueba dentro del caso `ui` (`merge`, `page`, `fixed`, `row`, `scroll`, `spacer`).
- `lib/engine.luau` se prueba a través de `store` (rangos de `FIELDS` vía `cleanOpts`) y de `ui`/`cli` indirectamente; desde F3a no arma argv (`resolve` devuelve opciones canónicas y descarta el sentinel `default`), y ese camino lo ejerce `set_options` del service.
- `lib/playback.luau` se prueba con el CLI y el host stubbeados: el orden de las llamadas (`stop` antes de pintar), la pausa por PID y `map_status`. Lo que queda sin cubrir es el proceso real del backend (F4).
- La pantalla (`lib/screen.luau` + `lib/views/*`) la cubre `tests/panel_spec.luau` vía `tests/run.sh`:
  los módulos se inlinan, el host se stubea y `panel.render` se intercepta para mirar el árbol.
  Los entries reales son wrappers; el shim monta compacto o flotante y dispara los watchers.
