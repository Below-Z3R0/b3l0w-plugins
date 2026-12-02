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
| `lib/screen.luau` | 300 | estado `S`/`SNAP`, `send`, `render`, `open/close/key/frameTick/configChanged`; compone cromo + vista activa |
| `lib/views/chrome.luau` | 231 | `build(C)` → `header`, `tabBar`, `filterBar`, `tabs`, `enabledTabs` |
| `lib/views/board.luau` | 168 | tablero: columnas, tarjetas, select por tarjeta, labels/assignees/stale |
| `lib/views/overview.luau` | 181 | perfil, métricas y heatmap de contribuciones |
| `lib/views/notifications.luau` | 116 | notificaciones con filtro leídas/no leídas y marcado |
| `lib/views/activity.luau` | 123 | PRs, issues y runs de Actions |
| `lib/views/following.luau` | 141 | eventos públicos y releases |
| `lib/views/repositories.luau` | 83 | repositorios en lista o grilla |
| `lib/views/repo_picker.luau` | 177 | selector de repo, proyecto y fuente |
| `lib/views/create.luau` | 89 | formulario de issue |
| `lib/views/state.luau` | 48 | estados de carga/error/auth |
| `lib/tokens.luau` | 228 | escala (`space`, `radius`, `font`, `icon`, `card`, `board`) y lectores de `appearance_*` |
| `lib/format.luau` | 82 | `parse_iso`, `days_since`, `display_time`, `ellipsis` |
| `lib/panel_size.luau` | 118 | `width/height`, `chromeH`, `bodyHeight`, `innerWidth`, `columnWidth`, altos de tarjeta/columna/repos y `heatmapFit` |
| `lib/selectors.luau` | 239 | filtros de tarjetas y actividad (`scope`/`scopes`), labels, columnas, eventos y `view_stats` |
| `lib/ui.luau` | 146 | `chip`, `dot`, `labelChips`, `emptyState`, `rowCard`, `cardHover`, `scrollList`, `errorBanner`, `metric`, `statsRow` |
| `panel_compact.luau` | 9 | entry del panel compacto: `screen.open(context, "compact")` |
| `float.luau` | 9 | entry del panel flotante: `screen.open(context, "float")` |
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
| `tests/run.sh` | 205 | compila todo, inlinea los módulos y corre los 11 specs; imprime el total |
| `tests/host_stub.luau` | 114 | host mínimo (`ui`, `panel`, `noctalia`) y helpers `captured`, `renders`, `values`, `fire`, `walk` |
| `tests/panel_size_spec.luau` | 54 | 25 checks de geometría, altos estimados y topes |
| `tests/format_spec.luau` | 41 | 12 checks de ISO, relativo/local y elipsis |
| `tests/selectors_spec.luau` | 129 | 30 checks: los 21 del panel migrados (actividad `scope`/`scopes`, filtros, labels, columnas) |
| `tests/screen_spec.luau` | 109 | 27 checks: raíz sin medidas, 6 tabs, modo persistente, label fantasma, traza y watcher cerrado |
| `tests/service_board_spec.luau` | 280 | 44 checks de `issues_board`, `project_board` (incluye campo status custom), `sort_cards`, `labelList`, `loginList` |
| `tests/service_meta_spec.luau` | 66 | 13 checks de `pick_default_repo` y `classify_issue_error` |
| `tests/service_feeds_spec.luau` | 180 | 26 checks de `merge_search` con `scopes`, secuencia `feedSeq` y marca de intento de notificaciones |
| `tests/service_requests_spec.luau` | 184 | 20 checks de nonce, `set_repo`, `view`, acción desconocida, `open_url` y `restore` contra el cache |
| `tests/service_state_spec.luau` | 170 | 23 checks de `cfg*`, `publish*`, `finish` y `restore` |
| `tests/service_service_spec.luau` | 199 | 27 checks por `onIpc`: `view`, nonce y las 11 acciones |
| `tests/cli_spec.luau` | 155 | 23 checks de la cola de reintento, `quote` y `json`/`text` |
| `bugs.md` | 36 | hallazgos del review de la fase 1b y su cierre (IDs, commit, test) |
| `README.md` | 166 | este archivo |
| `tests.md` | 92 | matriz de la fase y total de checks |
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
12. **El modo lo fija el entry (D1).** `screen.open(context, mode)` sólo acepta
    `compact`/`float`; un `mode` nil conserva el anterior. Antes `MODE` era una
    constante que nadie asignaba y el flotante dibujaba con medidas de 880.
13. **La raíz no declara medidas (D2/D3/D4).** El manifest usa `height = "content"`:
    el host mide el árbol. Por eso la raíz va sin `width`/`height`/`fill`, no hay
    `minWidth`/`maxWidth` en flex ni `width` en labels, y el ancho se reparte con
    `ui.spacer` (nunca con `flexGrow` en un texto).
14. **El núcleo no define globales (D14).** `lib/screen.luau` no publica
    `onOpen/onClose/onKey/onFrameTick`: los entries de 9 líneas los exponen y el
    panel no dibuja hasta `open`, así un panel cerrado no gasta renders.
15. **Actividad consulta `scope` y `scopes` (B4).** Un PR que entró por dos
    búsquedas se lista una vez y aparece en ambas pestañas; el test lo cubre en
    `selectors_spec` y no se puede perder al mover el filtro de archivo.
