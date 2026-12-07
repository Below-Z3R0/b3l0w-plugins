# b3l0w Net

## Qué es y por qué existe

Plugin de Noctalia (API 56) que muestra el estado de **Tailscale** y **Sunshine** en un panel y en un
widget de la barra, sin abrir una terminal. Nació para tener a mano el backend de Tailscale, los pares, el
exit node y las preferencias (MagicDNS, rutas, shields-up) junto con la unit de Sunshine, sus puertos, su
HTTP y la sesión activa.

## Qué NO hace

- **No inicia, detiene, reinicia ni deshabilita servicios.** El único write es `reset-failed` + `start` con
  la unit en `failed`, y la UI lo confirma en dos pasos.
- No conecta ni desconecta Tailscale, ni cambia `up`/`down`.
- No reimplementa `systemctl`, `tailscale` ni `ss`: lee lo que esas herramientas reportan.
- No lee ni muestra secretos (tokens, claves, contraseñas).
- No persiste preferencias propias más allá del `snapshot.json` de lectura.

## Features

- **Dos paneles**: `panel` (compacto, 560×720) y `float` (1180×880), ambos `attached` arriba a la
  derecha; el modo se elige desde el widget. Los dos entries son wrappers de 9 líneas sobre la misma
  pantalla (`lib/screen.luau`): el modo se pasa al montar.
- **Pestañas** Tailscale / Sunshine (`Left`/`Right`, click).
- **Tailscale**: backend y estado, self card (hostname, MagicDNS, IPv4/IPv6, camino directo/relay, salud),
  preferencias con toggles, exit node, netcheck, pares con ping y copia de diagnóstico.
- **Sunshine**: unit, puertos, HTTP, sesión, encoder, captura, salida y warnings de configuración.
- **Widget**: glyph y color por estado, texto con `show_label`, tooltip con filas, click abre el panel,
  click derecho refresca.
- **i18n** en/es, `snapshot.json` v1 para abrir con datos, watchdog de 30 s para el poller.

## Cómo lo consume otro módulo

- **State** (in-memory, por plugin): `b3l0w_net_state`, `b3l0w_net_status`, `b3l0w_net_netcheck`,
  `b3l0w_net_ping`, `b3l0w_net_screen`, `b3l0w_net_exit_nodes` (claves de `lib/keys.luau`).
- **Requests**: `b3l0w_net_request` con `{ action, nonce, ... }`; 12 acciones (`refresh`, `netcheck`,
  `ping`, `set_pref`, `toggle_dns`, `toggle_routes`, `toggle_shields`, `toggle_exit_node`,
  `list_exit_nodes`, `reset_failed`, `open_web`, `refresh_sun`). El panel sólo publica; nunca ejecuta.
- **Entries**: `panel` (`panel.luau`) y `float` (`float.luau`) pasan el modo a `lib/screen.luau`
  (`open(context, "compact"|"float")`).
- **Vistas**: `lib/screen.luau` arma un contexto `C` y llama `M.build(C) -> { body }` en
  `lib/views/tailscale.luau` y `lib/views/sunshine.luau`. Las vistas no hacen `require` de hermanos:
  reciben `T/trp`, `theme`, `tokens`, `kit`, `layout`, `prefs`, `G`, `fmt`, `tail`, `state`, `keys`, `S`,
  `send` y los helpers `anim`/`copy`/`url`/`render` de la pantalla.
- **Widget**: `widget.luau` lee el state por `lib/state` y manda `refresh`/`open` según el modo.

## Archivos

| Archivo | Líneas | Qué expone |
|---|---:|---|
| `plugin.toml` | 132 | manifest: API 56, entries `panel`/`float` con altos fijos 720/880, 7 settings, dependencias |
| `service.luau` | 373 | service: `S`, `publish`, snapshot, `runBusy`/`finish` + watchdog, `update`, lifecycle |
| `lib/service/probe.luau` | 162 | `TS_CMD`/`SUN_CMD` y parseo → `probe.ts`/`probe.sun` |
| `lib/service/actions.luau` | 244 | ejecución de las 12 acciones (ping, netcheck, set_pref, …) |
| `lib/service/handle.luau` | 128 | dispatch por `req.action` + dedupe por nonce |
| `panel.luau` | 9 | wrapper del entry compacto: `onOpen`/`onClose`/`onKey`/`onFrameTick` → `screen` modo `compact` |
| `float.luau` | 9 | wrapper del entry flotante: los mismos callbacks con modo `float` |
| `widget.luau` | 148 | widget de barra: glyph, texto, tooltip, clicks; lee `lib/state` |
| `lib/keys.luau` | 29 | claves de state, requests, panel y snapshot |
| `lib/tokens.luau` | 36 | espacios, radios, tipografía |
| `lib/theme.luau` | 204 | colores por rol sobre la paleta del host, alfa y contraste |
| `lib/layout.luau` | 199 | `page`, `column`, `row`, `scroll`, `fixed`, `spacer`, saneo |
| `lib/ui.luau` | 271 | kit: header, chips, `card` (gap/padding/width/height/key/opacity), section, settingRow, estados, metric, listRow, footer, tabs |
| `lib/prefs.luau` | 103 | preferencias del plugin (animaciones, densidad, widget) |
| `lib/panel_size.luau` | 142 | geometría pura: anchos, altos, viewport de peers |
| `lib/store.luau` | 92 | `load`/`save` JSON con `pcall` y fail-closed, copia profunda |
| `lib/state.luau` | 63 | cache por superficie: `get`/`seed`/`watch` + `send` con nonce |
| `lib/screen.luau` | 340 | pantalla: `S`, `open`/`close`/`key`/`frameTick`/`configChanged`, header/tabs/footer, `C`, watchers |
| `lib/views/tailscale.luau` | 585 | `M.build(C)`: self, prefs, acciones, netcheck, banner relay, pares en scroll (`revealKey`) |
| `lib/views/sunshine.luau` | 336 | `M.build(C)`: unit, fix en dos pasos, encoder, sesión, config y warnings |
| `lib/fmt.luau` | 142 | formato: bytes, tiempos, `kv`, `quote`, `trim`, detalle acotado |
| `lib/tail.luau` | 314 | parseo de `tailscale status --json`, pares, exit nodes, ping |
| `lib/sun.luau` | 192 | parseo de Sunshine (kv, log, puertos, sesión) |
| `lib/anim.luau` | 61 | stagger de entrada con `prefs.animations()` |
| `translations/en.json` | 163 | textos en inglés, plano (sólo los plurales son objeto) |
| `translations/es.json` | 163 | textos en español, misma paridad exacta |
| `tests/run.sh` | 409 | runner: `all`, `pure`, `service`, `screen`; inlina módulos y corre i18n/settings |
| `tests/screen_spec.luau` | 210 | render compacto/flotante, 2 pestañas, scroll, cierre, teclas, wrappers |
| `tests/service_spec.luau` | 545 | service real: state, 12 acciones, snapshot |
| `tests/service_edge_spec.luau` | 699 | bordes: nonce, cola, ping, probes, store, shapes |
| `tests/service_regression_spec.luau` | 242 | regresiones: watchdog, ping estricto, `onIpc`, probe |
| `tests/design_spec.luau` | 312 | tokens, theme, layout, ui, prefs |
| `tests/panel_size_spec.luau` | 114 | escalera de anchos/altos |
| `tests/store_spec.luau` | 156 | store: pcall, versión, fail-closed |
| `tests/host_stub.luau` | 64 | host falso compartido |
| `paridad.md` | — | inventario de paridad (state, acciones, features) |
| `tests.md` | — | matriz de casos, cobertura y lo no probado |
| `bugs.md` | — | hallazgos y estado del bloque back |

## Decisiones

- **API 56** (host 5.6.0), igual que `wallpaper` y `containers`; el resto de la familia está en 43.
- **Read-only** por invariante: el plugin informa; el único write es el `reset-failed` + `start` de una
  unit en `failed`, confirmado en dos pasos.
- **State in-memory + `snapshot.json` v1**: el host limpia el state al parar; el snapshot siembra el panel
  para que abra con datos.
- **Watchdog de 30 s** (`STUCK_SECONDS`) + generación: un callback de `runAsync` que se pierde no deja el
  service trabado; `TS_CMD` lleva `timeout 20`.
- **Altos fijos** 720/880: el cuerpo se presupuesta con `panel_size` y no cambia de alto al cambiar de
  pestaña. Sin `max_height`: el host no recorta.
- **Peers con scroll** (`ui.scroll` + viewport de `panel_size`), sin paginación: `Prior`/`Next` mueven la
  fila enfocada y `revealKey` la revela.
- **Pantalla única**: los dos entries son wrappers que pasan el modo al montar; no hay `MODE` de módulo
  pisado por `open`.
- **i18n plano** (claves completas `panel.ts.…`) con paridad exacta en/es; sólo los plurales
  (`count.*`, `time.*_ago`) son objeto `one/other`. Se borraron `settings.layout_mode.*` y las claves
  duplicadas `panel.conn_*`; el código usa `panel.ts.conn_*`.
- **Design system** (`tokens`/`theme`/`layout`/`ui`) con cero literales en las vistas; los porqués están en
  `docs/plans/plan.md` y `docs/research/noctalia-patterns.md`.
