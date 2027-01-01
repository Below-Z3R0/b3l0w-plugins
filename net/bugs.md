# bugs.md — b3l0w/net

Estado de los hallazgos del bloque back (design system + service) tras el review-loop. Fuentes:
`docs/reviews/bugs-01a.md` (revisor de 01a), `net/tests.md` y `tests/service_regression_spec.luau` (tester
del bloque back). Un hallazgo sin evidencia en un spec no se considera cerrado.

| ID | Dónde | Hallazgo | Sev | Estado | Evidencia |
|---|---|---|---|---|---|
| R01 | `lib/store.luau` (`load`) | `json.decode` sin `pcall`: un `snapshot.json` corrupto tiraba el service | MEDIA | corregido `9d46111` | `store_spec`: decode que lanza → `nil` |
| R02 | `lib/store.luau` (`save`) | `writeFile` devolviendo `nil` se reportaba como guardado | MEDIA | corregido `9d46111` | `store_spec`: nil/false → `false`, true → `true` |
| R03 | `lib/ui.luau` | literales `paddingV = 2` / `gap = 1` | BAJA | **corregido en P10** | la escala de la familia trae `hairline` (1) y `xxs` (2): los literales pasaron a `tokens.space.*` y `check_spacing.py` da OK |
| R04 | `lib/ui.luau` | comentarios de bloque multilínea | BAJA | corregido `9d46111` | cada bloque, una línea; el diff sólo toca `--` |
| R05 | `lib/ui.luau` (`closeAction`) | el comentario nombraba `shell.hide buttons`, que no existe | BAJA | corregido `9d46111` | dice `shell.show_close_buttons` |
| S4 | `service.luau` (`runBusy`/`finish`/`update`) | un callback de `runAsync` que nunca llega dejaba `S.busy = true` para siempre y la cola no corría | ALTA | corregido `57adabc` | P1: a los 29 s sigue en vuelo; a los 30 s abre proceso nuevo y corre el encolado |
| S11 | `lib/service/probe.luau` | `json.decode` sin `pcall` en el probe de Tailscale: si el decoder lanzaba, `finish()` no llegaba y se wedgeaba | ALTA | corregido `57adabc` | P4: `ts.err`, `ok = false`, busy liberado |
| S6 | `lib/service/actions.luau` | el validador de ping aceptaba `1.2.3` (IPv6 con puntos) y `999.999.999.999` (octetos sin rango) | MEDIA | corregido `57adabc` | P2: no abre proceso y avisa el error |
| S1-v | `service.luau` (`onIpc`) | payload string ilegible: `json.decode` sin `pcall` propagaba el error fuera del handler | MEDIA | corregido `57adabc` | P3: el handler no propaga; log y no despacha |
| S2 | `service.luau` / `handle.luau` | dedupe por nonce | — | verde | `service_edge_spec` |
| S3 | `service.luau` | cola con busy: nada se descarta | — | verde | `service_edge_spec` |
| S5 | `lib/service/handle.luau` | 12 acciones + desconocida al camino correcto | — | verde | `service_spec` + `service_edge_spec` |
| S7 | `lib/service/actions.luau` | quoting de ping / set_pref | — | verde | `service_edge_spec` |
| S8 | `lib/service/actions.luau` | `reset_failed` sólo con la unit en `failed` | — | verde | `service_edge_spec` |
| S9 | `lib/service/handle.luau` | `toggle_exit_node` usa el id del peer y limpia con `exit-node=` | — | verde | `service_edge_spec` |
| S10 | `lib/service/actions.luau` | `list_exit_nodes` publica sólo online con id | — | verde | `service_edge_spec` |
| S12 | `lib/service/probe.luau` | parseo de Sunshine (kv + `@@LOG`, outputs por coma, prefs, local_ip) | — | verde | `service_edge_spec` con fixture |
| S13 | `lib/store.luau` | decode que lanza, versión distinta, encode nil, writeFile nil | — | verde | `store_spec` |
| S14 | `service.luau` | shapes de `state`/`status` con las claves exactas | — | verde | `service_spec` + `service_edge_spec` |
| S15 | `translations/{en,es}.json` | cobertura de claves (`tr`, `trp`, manifest) con paridad en/es | — | verde | bloque `i18n` de `tests/run.sh` (330 checks) |
| P10-01 | `lib/theme.luau` | 366 líneas de mezcla de contraste, luminancia y seis fallbacks hex: una paleta propia dentro del plugin | MEDIA | **corregido en P10** | `theme.luau` quedó en 70 líneas de roles; bloque `tema` del runner: 0 hex en el código de UI |
| P10-02 | `lib/views/tailscale.luau`, `lib/views/sunshine.luau` | `gap = 1` / `gap = 2` a mano en las vistas | BAJA | **corregido en P10** | `check_spacing.py` → OK |
| P10-03 | `lib/ui.luau` (`closeAction`), `lib/screen.luau` | glifos `close` e `info`, que **no existen** en la fuente Tabler del host: el botón salía vacío | MEDIA | **corregido en P10** | ahora `x` e `info-circle`; bloque `glyphs` del runner contra `tabler.json` |
| P10-04 | `lib/views/tailscale.luau` | la lista de pares usaba `ui.scroll` sin recorte del host: una lista larga se salía del panel | MEDIA | **corregido en P10** | lista paginada por alto medido (`panel_size.peerRows`) con paginador; `views_spec` |
| P10-05 | `lib/views/tailscale.luau` (preferencias) | un botón `primary` por fila: cuatro preferencias llenaban la vista con cuatro botones llenos | BAJA | **corregido en P10** | `ui.toggle` controlado; un solo botón lleno por vista |

## P10 — aplicación del design system de la familia

| ID | Dónde | Hallazgo | Sev | Estado | Evidencia |
|---|---|---|---|---|---|
| P10-01 | `lib/theme.luau` | 366 líneas de mezcla de contraste, luminancia y seis fallbacks hex: una paleta propia dentro del plugin | MEDIA | **corregido en P10** | `theme.luau` quedó en 70 líneas de roles; bloque `tema` del runner: 0 hex en el código de UI |
| P10-02 | `lib/views/tailscale.luau`, `lib/views/sunshine.luau` | `gap = 1` / `gap = 2` a mano en las vistas | BAJA | **corregido en P10** | `check_spacing.py` → OK |
| P10-03 | `lib/ui.luau` (`closeAction`), `lib/screen.luau` | glifos `close` e `info`, que **no existen** en la fuente Tabler del host: el botón salía vacío | MEDIA | **corregido en P10** | ahora `x` e `info-circle`; bloque `glyphs` del runner contra `tabler.json`; captura con los cuatro iconos del header dibujados |
| P10-04 | `lib/views/tailscale.luau` | la lista de pares usaba `ui.scroll` sin recorte del host: una lista larga se salía del panel | MEDIA | **corregido en P10** | lista paginada por alto medido (`panel_size.peerRows`) con paginador; `views_spec` |
| P10-05 | `lib/views/tailscale.luau` (preferencias) | un botón `primary` por fila: cuatro preferencias llenaban la vista con cuatro botones llenos | BAJA | **corregido en P10** | `ui.toggle` controlado; un solo botón lleno por vista |
| P10-06 | `lib/views/tailscale.luau` | el selector de exit node pasaba `label = peer.name` al botón: `ui.button` no tiene esa prop, así que el botón salía sin texto | MEDIA | **corregido en P10** | ahora `text = ...` |
| P10-07 | `lib/views/tailscale.luau` (foco) | `Prior`/`Next` movían una fila de un scroll que ya no existe | BAJA | **corregido en P10** | cambian de página (`S.pageRows`); la vista calcula la página con el foco |

## Riesgos residuales (documentados, no bloquean)

- **Callback viejo (BAJA).** La generación impide que cierre el trabajo nuevo, pero el callback tardío
  puede terminar su propia secuencia de probes (abre el de Sunshine); el próximo poll pisa el dato.
- **`SUN_CMD` sin `timeout` de proceso (BAJA).** El watchdog de 30 s cubre el service; el proceso puede
  quedar vivo hasta que el host lo cierre. `TS_CMD` sí lleva `timeout 20` en `tailscale status`.
- **Contrato de `json.decode` (BAJA).** El host no documenta si devuelve `nil, err` o lanza; los dos
  caminos están cubiertos con `pcall`, pero cuál ocurre en producción no se verificó.
- **Claves i18n muertas (BAJA).** El checker detecta 7 claves con prefijo duplicado
  (`settings.settings.layout_mode.*`, `panel.ts.panel.ts.conn_*`); se limpian al aplanar en la fase 2.
- **Contraste de los roles (BAJA).** Con el theme roles-only el plugin **no** ajusta el color del host: si
  una paleta/community theme deja `on_surface_variant` en 3.2:1, el texto secundario se ve lavado. El dueño
  de la paleta es el shell; el plugin ya no inventa colores. Queda anotado como riesgo de la paleta, no como
  defecto del plugin.
- **`ui.toggle` (BAJA).** El control de las preferencias pasó de botón a `ui.toggle` controlado: el estado
  real sigue viniendo del snapshot del service, pero hasta que el service re-lée la preferencia el toggle
  puede mostrar el valor viejo. Es el mismo comportamiento que tenía el botón.
- **Contraste de `outline_variant` en tema claro (BAJA).** Con el theme roles-only, `theme.dim()` (el rol
  `outline_variant`) es muy claro sobre la card en tema claro: la línea "path: …" de cada par se ve floja.
  El rol es el del host y el plugin no lo ajusta: es un riesgo de la paleta, no del plugin.

## Invariantes que no se negocian

- Ningún botón detiene, reinicia ni deshabilita servicios. El único write es `reset-failed` + `start` con
  la unit en `failed` (y la UI lo confirma en dos pasos).
- Ningún secreto se lee ni se publica: el state sólo lleva estado de Tailscale/Sunshine y preferencias.
- El state es in-memory por plugin; `snapshot.json` v1 es la única persistencia y se relee al arrancar.
