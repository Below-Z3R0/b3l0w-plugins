# b3l0w/kanban

## Qué es y por qué existe

Plugin de Noctalia (`plugin_api = 56`) que muestra el trabajo de GitHub —issues o
un proyecto v2— como tablero de columnas, más seis dashboards (overview,
notificaciones, actividad, following, repositorios) y un widget de barra.

Existe porque mirar GitHub con `gh` en una terminal obliga a cambiar de ventana.
Acá el service corre `gh` y publica el resultado en `noctalia.state`; el panel y
el widget sólo dibujan. El service es el único que lanza procesos.

## Qué NO hace

- No tiene backend Go: el "back" es `service.luau`, que orquesta `lib/service/*`.
- No escribe en GitHub sin un pedido explícito del panel (crear, mover, marcar).
- No tiene drag & drop: mover una tarjeta es un select por tarjeta.
- No descarga nada más que el avatar (`curl` a `pluginDataDir/avatar.png`).
- No guarda tokens ni credenciales: usa la sesión de `gh` del usuario.
- No abre esquemas que no sean `http(s)` con `xdg-open`.

## Features

- Tablero por issues: columnas Open/Closed desde `gh issue list --state all`;
  mover = cerrar/reabrir.
- Tablero por proyecto v2: columnas = opciones del campo Status (o el que diga
  `board_status_field`); mover = `gh project item-edit`.
- Tarjeta: número, título, labels, assignees, chip de estancamiento y select de
  columna. Filtros: búsqueda, "mis issues", "sin asignar", label, sólo estancadas.
- Notas del service cuando el tablero no se puede mostrar: `no_repo`,
  `no_project`, `no_project_items`, `no_issues`, `issues_disabled`, `invalid_repo`.
- Repo por defecto elegido por issues abiertas, no por orden de `gh repo list`.
- Overview con perfil, heatmap de contribuciones y métricas.
- Notificaciones con no leídas, filtros y marcar una/todas.
- Actividad: PRs propios y en revisión, issues propios y asignados, runs de Actions;
  un PR que entra por dos búsquedas aparece en ambas pestañas.
- Following: eventos públicos del viewer y releases de repos con estrella.
- Repositorios: lista o grilla, privado/actualizado, seleccionar repo.
- Widget de barra: tarjetas y no leídas, glifo y color por estado de auth.

## Cómo lo consume otro módulo

`service.luau` es el dueño del estado: todo viaja por `noctalia.state` con las
claves de `lib/keys.luau`.

| Clave | Productor | Consumidor | Forma |
|---|---|---|---|
| `keys.status` | service | panel, widget | `busy, phase, error, auth, at, source, repo, project, owner, columns, cards, unread, login` |
| `keys.board` | service | panel | `source, repo, project, owner, projectId, fieldId, options, total, at, note, empty, error, columns[]` |
| `keys.meta` | service | panel | `viewer, repos, projects, reposError, projectsError` |
| `keys.feed` | service | panel | `notifications, unread, prs, issues, runs, events, releases, calendar, *Error` |
| `keys.request` | panel | service | `{action, ...}` + `nonce` |
| `keys.screen` | service | panel | `{tab, url, nonce}` |

Para pedir una acción, el panel publica en `keys.request`; el service responde
publicando `keys.board`/`keys.status`/`keys.feed` o `keys.screen`. Otro plugin
puede leer `b3l0w_kanban_status` (`cards`, `unread`, `auth`, `repo`) sin tocar el
service.

## Archivos

| Archivo | Líneas | Qué expone |
|---|---:|---|
| `service.luau` | 157 | ciclo de vida: arma `deps`, crea los 6 módulos, registra el watcher de requests y define `update/onEnable/onConfigChanged/onIpc/onSuspend/onResume/onOutputsChanged/onExit` |
| `panel.luau` | 2328 | pantalla completa (tablero + dashboards); `M.open`, `M.render`, `M.configChanged` hacia el entry |
| `panel_compact.luau` | 29 | entry del panel compacto |
| `float.luau` | 29 | entry del panel flotante |
| `widget.luau` | 86 | widget de barra; `onClick`, `onRightClick` |
| `plugin.toml` | 917 | manifiesto: settings, entries, traducciones y `plugin_api = 56` |
| `lib/keys.luau` | 21 | ids de entrada y las 6 claves de `noctalia.state` |
| `lib/cli.luau` | 231 | `json`, `text`, `jsonBin`, `textBin`, `available`, `pump`, `quote` (runAsync + cola de reintento) |
| `lib/github.luau` | 180 | argv de `gh` (`issueList`, `projectFields`, `notifications`, `searchPrs`, …) y `asList`/`list`; no ejecuta |
| `lib/layout.luau` | 162 | helpers de props (`text`, `celdaProps`, `scrollExtra`, `merge`) y modo de panel |
| `lib/theme.luau` | 166 | roles de color |
| `lib/anim.luau` | 61 | `stagger`, `ease_out` |
| `lib/store.luau` | 52 | `load`, `save`, `copy` (JSON en `pluginDataDir`) |
| `lib/prefs.luau` | 43 | lectores de settings de familia del panel |
| `lib/service/state.luau` | 230 | `make({host, gh, store, keys})` → `S`, `now`, `trace`, `cfg*`, `feedT/metaT`, `publish*`, `saveBoard/saveView`, `finish`, `restore` |
| `lib/service/board.luau` | 416 | `make(deps)` → `refresh`, `move`, `find`; puras `labelList`, `loginList`, `sort_cards`, `issues_board`, `project_board` |
| `lib/service/meta.luau` | 218 | `make(deps)` → `refresh(reload)`, `checkAuth`, `loadProjects`; puras `classify_issue_error`, `pick_default_repo` |
| `lib/service/feeds.luau` | 319 | `make(deps)` → `refreshAll`, `refreshNotifications`; pura `merge_search` |
| `lib/service/actions.luau` | 111 | `make(deps)` → `create`, `openUrl`, `markRead` |
| `lib/service/requests.luau` | 89 | `make(deps)` → `handle(req)`: despacho de las 11 acciones |
| `tests/run.sh` | 95 | compila todo, inlinea los módulos y corre los 6 specs; imprime el total |
| `tests/panel_spec.luau` | 319 | 21 checks de plomería del panel contra el fuente real |
| `tests/build_panel_fixture.py` | 44 | embebe `panel.luau` en `tests/fixtures/panel_source.luau` |
| `tests/fixtures/panel_source.luau` | generado | fuente del panel dentro de una función (no editar a mano) |
| `tests/service_board_spec.luau` | 171 | 33 checks de `issues_board`, `project_board` (incluye campo status custom), `sort_cards`, `labelList`, `loginList` |
| `tests/service_meta_spec.luau` | 66 | 13 checks de `pick_default_repo` y `classify_issue_error` |
| `tests/service_feeds_spec.luau` | 134 | 22 checks de `merge_search` con `scopes`, secuencia `feedSeq` y marca de intento de notificaciones |
| `tests/service_requests_spec.luau` | 184 | 20 checks de nonce, `set_repo`, `view`, acción desconocida, `open_url` y `restore` contra el cache |
| `tests/cli_spec.luau` | 75 | 11 checks de la cola de reintento: descarte tras `MAX_ATTEMPTS` avisa al llamador y cola llena también |
| `bugs.md` | 36 | hallazgos del review de la fase 1b y su cierre (IDs, commit, test) |
| `README.md` | 134 | este archivo |
| `tests.md` | 41 | matriz de la fase y total de checks |
| `translations/es.json` | 549 | textos en español |
| `translations/en.json` | 549 | textos en inglés |

Los `types/` no se versionan en este worktree; `luau-compile` no typechequea.

## Decisiones

1. **Un módulo por responsabilidad, con `deps` explícitas.** El monolito de 1207
   líneas no se podía testear: cada módulo recibe `host/cli/gh/store/keys/state`
   por parámetro y no toca globals, así que el runner lo carga sin host. Las
   referencias cruzadas (`board` ↔ `meta`, `actions` → `board`/`feeds`) se
   resuelven asignando las seis instancias antes de la primera llamada.
2. **Las claves viven en `lib/keys.luau`.** Estaban repetidas en panel, service y
   widget; cambiar una obligaba a tocar tres archivos y un typo dejaba el panel
   mudo sin error.
3. **La inicialización de arranque está en el top-level de `service.luau`.**
   `onEnable()` sólo corre ante una acción explícita del plugin manager: en un
   arranque normal de Noctalia no se llama. Con todo dentro de `onEnable`, el
   auth se quedaba en `checking` para siempre y el avatar no se descargaba.
4. **El nonce deduplica los pedidos.** El panel publica el mismo request dos
   veces si el usuario hace clic antes de que el service responda; sin nonce, se
   duplicaban los procesos de `gh`.
5. **`onIpc` decodifica con `pcall`.** Un payload roto no debe llegar al host
   como error del service: se ignora y se sigue.
6. **`onSuspend`/`onResume` (API 56).** Durante la suspensión `update()` corta
   antes de lanzar `gh`; al volver se relanza config, meta, tablero y feeds.
7. **`open_url` sólo acepta `http(s)`.** `xdg-open` abre lo que le pasen; una URL
   con `file://` no es un enlace del panel. La validación vive en `actions.luau`.
8. **`pick_default_repo` cuenta las issues abiertas de verdad.** Antes usaba un
   global (`withCount`) y nunca actualizaba el contador, así que elegía el último
   repo con issues y reportaba "0 abiertas".
9. **El tablero se persiste (`board.json`) y se publica al instante.** Sin eso,
   cada reinicio de la shell dejaba el panel vacío hasta que `gh` respondía.
10. **Watchdog de auth y `cli.pump()` en `update()`.** `runAsync` devuelve
    `false` cuando el pool está lleno; sin relanzar, ese callback no llega nunca
    y el estado se queda en el inicial.
11. **`board_repo`/`board_source`/`board_project_number` rigen al reiniciar.** El
    `view.json` guardado por el selector pisa al setting: `onConfigChanged` sólo
    aplica el owner cuando no hay uno guardado y no toca los demás campos.
