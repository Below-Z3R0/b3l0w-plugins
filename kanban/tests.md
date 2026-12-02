# Tests — b3l0w/kanban

## Cómo se corre

```bash
cd kanban && bash tests/run.sh
```

El runner compila todos los `.luau` (sin `tests/`), inlinea los módulos y corre
los 11 specs. Imprime el detalle de cada check y una línea final
`TOTAL: <ok> ok, <fallidos> fallidos`; sale con 1 si alguno falla.

El `luau` de esta máquina no resuelve `require`: el runner arma un bundle por
spec. Los módulos del front entran como `local mod_<nombre> = (function() ...
end)()` y cada `require("./x.luau")` se reescribe al alias ya inlineado
(`mod_x`), así el orden de dependencia queda explícito. Los specs del service
conservan su inliner (`inline_modulo`), que además embebe `lib/github.luau`
como `gh_mod`.

Para `service_service_spec.luau` el runner inlinea los nueve módulos y
`service.luau` (con sus `require` reemplazados por los locales ya inlineados)
después de `tests/service_prelude.luau`, un host de Noctalia observable. Así el
spec entra por `onIpc`, el punto real de IPC, y no por una copia de la lógica.
El reloj del spec de `state` se stubea con un `local os` que el módulo resuelve
léxicamente (`os` es readonly en Luau); no se usa `os.time` real.

## Matriz del front modular (fase 2)

| Spec | Módulo / superficie | Checks | Qué cubre |
|---|---|---:|---|
| `tests/panel_size_spec.luau` | `lib/panel_size.luau` | 25 | ancho/alto por modo, `chromeH` por partes, `bodyHeight`, `innerWidth`, reparto y mínimo de columnas, viewport del tablero, `titleLines`, `cardHeight` con/sin labels y assignees, alto de columna vacía/con gap/`+N`, viewport de repos y `heatmapFit` |
| `tests/format_spec.luau` | `lib/format.luau` | 12 | ISO con `Z`/offset/fracciones, ISO inválido, `days_since`, `display_time` relativo/local/iso y `ellipsis` |
| `tests/selectors_spec.luau` | `lib/selectors.luau` | 30 | los 21 checks del panel migrados: actividad por `scope` y `scopes` (B4, una fila sin duplicar), default de Ajustes, acciones, filtros de tarjeta (login sin mayúsculas, sin asignar, label, buscador, stale), labels, columnas y eventos |
| `tests/screen_spec.luau` | `lib/screen.luau` + `lib/views/*` | 27 | raíz `column` con `padding = 6`, `gap = 4` y sin `width`/`height`/`fill`; columnas a 426 (compacto) y 636 (flotante); `open(nil, nil)` conserva el modo; las 6 tabs renderizan textos representativos; label que existe se conserva y el que desaparece vuelve a `all`; traza `\| notif=`; sin `render`/`onFrameTick` globales; watcher con panel cerrado no renderiza |

## Matriz del service (fase 1)

| Spec | Módulo / superficie | Checks | Qué cubre |
|---|---|---:|---|
| `tests/service_board_spec.luau` | `lib/service/board.luau` | 44 | `issues_board` (open/closed, labels, assignees, orden por `updatedAt`), `project_board` (columnas por Status, `No status`, options, campo custom `estado`, Status sin options, items vacío, labels no-tabla/assignees nil), `sort_cards`, `labelList`, `loginList`, y `move` (sin projectId/fieldId/opción, tarjeta inexistente, sin tablero, issue close/reopen) |
| `tests/service_meta_spec.luau` | `lib/service/meta.luau` | 13 | `pick_default_repo` (más abiertas, habilitadas sin abiertas, sin issues, lista vacía) y `classify_issue_error` (disabled/invalid/error) |
| `tests/service_feeds_spec.luau` | `lib/service/feeds.luau` | 26 | `merge_search` deduplica por kind+repo+número y acumula `scopes` (mismo PR en created+review = una fila con ambos scopes); dos `refreshAll` descartan la respuesta vieja en cualquier orden; notificaciones marca el intento al empezar, también al fallar; calendario sin `weeks` publica `weeks = {}` |
| `tests/service_requests_spec.luau` | `state` + `actions` + `requests` | 20 | nonce repetido no re-despacha, `set_repo` publica tablero vacío y guarda `view.json`, `view` publica `screen`, acción desconocida avisa sin romper, `open_url` respeta `open_links` y el allowlist `http(s)`; `restore` sólo publica el cache que coincide con el view |
| `tests/service_state_spec.luau` | `lib/service/state.luau` | 23 | `cfgInt` recorta mínimo/máximo y acepta string numérico, `cfgString`/`cfgBool` con tipos raros; `publishStatus`/`publishBoard` con `S.board = nil`; `finish` idempotente y con `now` negativo; `restore` (view guardado pisa setting, `project=0` no pisa, source/repo inválidos no pisan, descarta cache de otro source/proyecto); `feedT`/`metaT` crean tablas |
| `tests/service_service_spec.luau` | `service.luau` + todos los módulos | 27 | entra por `onIpc`: `view` con tab y nonce, payload no-tabla, JSON roto, payload vacío, JSON string válido, watcher de `state.request`, nonce repetido; y las 11 acciones (refresh, discover, set_repo, set_source inválido→issues, set_source project, set_project fija source, move sin tarjeta, create sin/con título, open file://·javascript:·HTTP://·https, mark_read, mark_all_read) |
| `tests/cli_spec.luau` | `lib/cli.luau` | 23 | `pump` descarta tras `MAX_ATTEMPTS` y llama al callback; cola llena avisa; `quote` con espacios y comillas simples; `jsonBin`/`textBin`/`json` con exit 0 y stdout vacío vs exit != 0 vs stdout no-JSON; el comando que llega al host cita cada argumento |

**Total: 270 checks** (44 + 13 + 26 + 20 + 23 + 27 + 23 + 25 + 12 + 30 + 27).
Estado real de la última corrida: `270 ok, 0 fallidos`, exit 0.

## Host stub

`tests/host_stub.luau` se pega al principio de los bundles del front. Define
`ui` (constructor genérico `{ __name, props, children }`), `panel` (captura el
árbol en `captured.tree` y cuenta en `renders.n`) y `noctalia` con `state` real
y `getConfig` sobre una tabla `CONFIG` que el spec puede editar. Los helpers
`walk`, `find_key`, `find_text`, `collect_texts` y `fire` dejan aseverar props,
textos y el camino de los watchers sin sesión gráfica.

## Matriz de acciones IPC

| Acción | Spec / checks |
|---|---|
| `refresh` | `service` (nonce repetido despacha una vez y traza `action=refresh`) |
| `discover` | `service` (`{}` sin `action` usa el event y relanza meta) |
| `set_repo` | `requests` + `service` (repo en status, tablero vacío antes de `gh`) |
| `set_source` | `service` (valor inválido → `issues`; `project` se acepta) |
| `set_project` | `service` (project, owner y `source = "project"`) |
| `move` | `service` (tarjeta inexistente deja error) + `board` (metadatos e issues) |
| `create` | `service` (sin título deja error; con título encola `gh issue create --title`) |
| `open` | `requests` + `service` (`file://`, `javascript:`, `HTTP://`, `https`) |
| `mark_read` | `service` (PATCH `notifications/threads/<id>`) |
| `mark_all_read` | `service` (PUT `notifications`) |
| `view` | `service` (tab + nonce; payload roto/no-tabla; watcher) |

## Hallazgos del tester (B7)

Ningún check falla. Estos dos bordes no rompen nada y se cubren afirmando el
comportamiento actual; quedan como limitación conocida, no como bug abierto.

| ID | Severidad | Archivo:línea | Qué pasa | Repro mínima |
|---|---|---|---|---|
| T1 | BAJO | `lib/service/actions.luau:77` | El allowlist compara `^https?://` con case-sensitive: `HTTP://Example.com` se rechaza aunque un esquema URI es case-insensitive. No afecta enlaces reales (la API de GitHub los devuelve en minúsculas) y falla del lado seguro (no abre). | `onIpc("open", { url = "HTTP://Example.com/x" })` → log `esquema no permitido`, sin `xdg-open`. Check: `open: HTTP:// en mayúsculas no se abre`. |
| T2 | BAJO | `service.luau:112-116` · `lib/service/requests.luau:75-77` | Un evento sin payload (`onIpc("", "")`) o un JSON roto con event vacío termina en `notifyError("Kanban", "acción desconocida: ")` con la acción en blanco: ruido visible si el host emite un evento sin `action`. Sin crash ni cambio de estado. | `onIpc("", "")` → `NOCT_ERRORS` recibe `acción desconocida: `. Check: `onIpc: payload vacío termina en acción desconocida`. |

## Cobertura

Los specs ejercitan funciones puras, el despacho de requests, el service completo
por `onIpc` y el render del front con host stub. Fuera del alcance del runner: el
ciclo de vida del host (`update`, `onEnable`, `onSuspend`, `onResume`), los
comandos reales de `gh` y la captura visual, que se verifica en Noctalia en la
fase 3.
