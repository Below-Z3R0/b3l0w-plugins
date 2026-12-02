# Tests — b3l0w/kanban

## Cómo se corre

```bash
cd kanban && bash tests/run.sh
```

El runner compila todos los `.luau` (sin `tests/`), regenera el fixture del panel
y corre los seis specs. Imprime el detalle de cada check y una línea final
`TOTAL: <ok> ok, <fallidos> fallidos`; sale con 1 si alguno falla.

El `luau` de esta máquina no resuelve `require`: el runner inlinea `lib/github.luau`
como `gh_mod` y cada módulo dentro de una función antes de pegar el spec. Por eso
los specs no tienen `require` propio.

## Matriz de la fase 1b

| Spec | Módulo / superficie | Checks | Qué cubre |
|---|---|---:|---|
| `tests/service_board_spec.luau` | `lib/service/board.luau` | 33 | `issues_board` (open/closed, labels, assignees, orden por `updatedAt`), `project_board` (columnas por Status, `No status`, options, fallback de campo, `board_status_field` y ubicación de la tarjeta con campo custom), `sort_cards`, `labelList`, `loginList` |
| `tests/service_meta_spec.luau` | `lib/service/meta.luau` | 13 | `pick_default_repo` (más abiertas, habilitadas sin abiertas, sin issues, lista vacía) y `classify_issue_error` (disabled/invalid/error) |
| `tests/service_feeds_spec.luau` | `lib/service/feeds.luau` | 22 | `merge_search` deduplica por kind+repo+número, acumula `scopes` y el kind separa PRs de issues; dos `refreshAll` descartan la respuesta vieja y notificaciones marca el intento al empezar |
| `tests/service_requests_spec.luau` | `state` + `actions` + `requests` | 20 | nonce repetido no re-despacha, `set_repo` publica tablero vacío y guarda `view.json`, `view` publica `screen`, acción desconocida avisa sin romper, `open_url` respeta `open_links` y el allowlist `http(s)`; `restore` sólo publica el cache que coincide con el view |
| `tests/cli_spec.luau` | `lib/cli.luau` | 11 | `pump` avisa al descartar tras `MAX_ATTEMPTS` y `launch` avisa cuando la cola está llena |
| `tests/panel_spec.luau` | `panel.luau` | 21 | plomería del panel contra el fuente real: filtros de actividad por `scope`/`scopes`, filtros de tarjetas, buscador, label fantasma tras cambiar de repo y traza |

**Total: 120 checks** (33 + 13 + 22 + 20 + 11 + 21). Estado esperado: `120 ok, 0 fallidos`.

## Fixture del panel

`tests/fixtures/panel_source.luau` es generado por `tests/build_panel_fixture.py`
(embebe `panel.luau` y reemplaza su `return M` por el `return` con los locales que
el spec necesita). Lo regenera `tests/run.sh` en cada corrida; no se edita a mano.

## Cobertura

Los specs ejercitan funciones puras y el despacho de requests. Fuera del alcance
del runner: el ciclo de vida del host (`update`, `onEnable`, `onSuspend`), los
comandos reales de `gh` y el render del panel. El service se verifica compilando
y con la captura de pantalla del plugin en Noctalia.
