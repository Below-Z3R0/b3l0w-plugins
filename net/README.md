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
- **Sunshine**: unit, puertos, HTTP (traducido con su sentido: `requires auth`, `no response`, `up`),
  sesión, encoder, captura, salida y warnings de configuración.
- **Widget**: glyph y color por estado, texto con `show_label`, tooltip con filas, click abre el panel,
  click derecho refresca.
- **i18n** en/es, `snapshot.json` v1 para abrir con datos, watchdog de 30 s para el poller.
- **Roles, cero hex**: todo el color sale de un rol M3 del host (`on_surface`, `surface_container`,
  `primary`…) y el fallback es el NOMBRE del rol, que el host resuelve en el render. `theme.alpha(rol, a)`
  devuelve `"rol/0.00"`. No hay un hex en el código de UI, ni un color derivado ni un fallback oscuro.
- **Estados con una sola función**: loading, vacío y error comparten `kit.state` (glifo + mensaje + reintento
  `sm`), el error se ve como un bloque `error/0.16` con su borde y el pie del panel no se mueve.
- **Lista paginada por alto medido**: la lista de pares no usa un scroll (el host no lo recorta): se pagina con
  el paginador de la cabecera, y `Prior`/`Next` cambian de página.
- Un `running` de netcheck vencido se lee como el último reporte que sí terminó, así que no queda un skeleton
  eterno. La métrica de pares y el subtítulo del header leen la misma fuente de conteo.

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
| `plugin.toml` | 142 | manifest: API 56, entries `panel`/`float` con altos fijos 720/880, 7 settings, dependencias |
| `service.luau` | 373 | service: `S`, `publish`, snapshot, `runBusy`/`finish` + watchdog, `update`, lifecycle |
| `lib/service/probe.luau` | 162 | `TS_CMD`/`SUN_CMD` y parseo → `probe.ts`/`probe.sun` |
| `lib/service/actions.luau` | 244 | ejecución de las 12 acciones (ping, netcheck, set_pref, …) |
| `lib/service/handle.luau` | 128 | dispatch por `req.action` + dedupe por nonce |
| `panel.luau` | 9 | wrapper del entry compacto: `onOpen`/`onClose`/`onKey`/`onFrameTick` → `screen` modo `compact` |
| `float.luau` | 9 | wrapper del entry flotante: los mismos callbacks con modo `float` |
| `widget.luau` | 147 | widget de barra: glyph, texto, tooltip, clicks; lee `lib/state` |
| `lib/keys.luau` | 29 | claves de state, requests, panel y snapshot |
| `lib/tokens.luau` | 86 | escala de la familia (espacios, gaps, radios, tipografía, iconos) y plazos (`time.netcheckFresh`) |
| `lib/theme.luau` | 70 | roles M3 del host con alfa (`"rol/0.00"`); sin hex, sin mezcla, sin fallback oscuro |
| `lib/layout.luau` | 200 | `page`, `column`, `row`, `scroll`, `fixed`, `spacer`, saneo |
| `lib/ui.luau` | 388 | kit: header, closeAction, statusChip, toolbar, actions, field, section, listRow, card, state, pager, metric, footer, tabs |
| `lib/prefs.luau` | 103 | preferencias del plugin (animaciones, densidad, widget) |
| `lib/panel_size.luau` | 301 | geometría pura: anchos, altos, viewport de peers y filas por página |
| `lib/store.luau` | 92 | `load`/`save` JSON con `pcall` y fail-closed, copia profunda |
| `lib/state.luau` | 63 | cache por superficie: `get`/`seed`/`watch` + `send` con nonce |
| `lib/screen.luau` | 495 | pantalla: `S`, `open`/`close`/`key`/`frameTick`/`configChanged`, header/tabs/footer, `C`, `peerCounts`, memoria del netcheck, watchers |
| `lib/views/tailscale.luau` | 794 | `M.build(C)`: self, prefs, netcheck (frescura del `running`), banner relay, pares paginados por alto |
| `lib/views/sunshine.luau` | 469 | `M.build(C)`: unit, fix en dos pasos, HTTP traducido, encoder, sesión, config y warnings |
| `lib/fmt.luau` | 142 | formato: bytes, tiempos, `kv`, `quote`, `trim`, detalle acotado |
| `lib/tail.luau` | 314 | parseo de `tailscale status --json`, pares, exit nodes, ping |
| `lib/sun.luau` | 192 | parseo de Sunshine (kv, log, puertos, sesión) |
| `lib/anim.luau` | 61 | stagger de entrada con `prefs.animations()` |
| `translations/en.json` | 187 | textos en inglés, plano (sólo los plurales son objeto) |
| `translations/es.json` | 187 | textos en español, misma paridad exacta |
| `tests/run.sh` | 509 | runner: `all`, `pure`, `service`, `screen`; inlina módulos y corre i18n/settings/tema/glyphs |
| `tests/screen_spec.luau` | 301 | render compacto/flotante, 2 pestañas, cierre, teclas, wrappers, fuente común de conteo |
| `tests/service_spec.luau` | 545 | service real: state, 12 acciones, snapshot |
| `tests/service_edge_spec.luau` | 699 | bordes: nonce, cola, ping, probes, store, shapes |
| `tests/service_regression_spec.luau` | 242 | regresiones: watchdog, ping estricto, `onIpc`, probe |
| `tests/design_spec.luau` | 368 | tokens (escala de la familia), theme (roles + alfa), layout, ui (primitivas y estados), prefs |
| `tests/panel_size_spec.luau` | 185 | escalera de anchos/altos y filas por página |
| `tests/store_spec.luau` | 156 | store: pcall, versión, fail-closed |
| `tests/views_spec.luau` | 462 | render de las vistas: netcheck vencido, métrica, HTTP traducido y paginación |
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
- **P10 — el color es un ROL, no un valor**: `lib/theme.luau` quedó en 70 líneas de roles M3: cada helper
  devuelve el rol del host y, si la paleta no lo define, el NOMBRE del rol (que el host resuelve en el
  render). `theme.alpha(rol, a)` devuelve `"rol/0.00"`, nunca un color ya resuelto, y el tono de aviso usa
  `theme.warnRole()` (`tertiary`). Se fueron el mezclado de contraste, los fallbacks oscuros fijos y las
  funciones de luminancia: el dueño de la paleta es el shell. El runner vigila que **no haya un hex en todo
  el código de UI** (bloque `tema`) y que todo glifo exista en la fuente Tabler del host (bloque `glyphs`).
- **P10 — el espaciado es un token**: la escala de la familia quedó completa (`hairline` 1 y `xxs` 2 se
  agregaron) y los `gap`/`padding` numéricos que estaban en las vistas pasaron a `tokens.space.*` /
  `tokens.gap.*`. `check_spacing.py` da **OK**; antes fallaba en `lib/views/tailscale.luau` y
  `lib/views/sunshine.luau`.
- **P10 — superficies continuas, sin bloques opacos**: la raíz del panel sigue sin `fill` (la pinta el
  host); las cards son `surface_container/0.45` con radio y borde hairline `outline_variant/0.55`; la
  selección es `primary/0.20` con borde `primary/0.35`; el chip es `surface_container_high/0.65`; el error
  se ve con `error/0.16` y su borde.
- **P10 — un botón lleno por vista**: las preferencias de Tailscale pasaron de un botón `primary` por fila a
  un `ui.toggle` controlado; el netcheck y el fix de Sunshine son `secondary`; el CTA de Sunshine
  (`Abrir panel web`) queda como el único `primary`, en `md`.
- **P10 — glifos con nombre real**: el botón de cierre usaba `close` y el de diagnóstico `info`, que **no
  existen** en la fuente Tabler del host (el botón salía vacío): ahora son `x` e `info-circle`. El runner
  lo vigila contra `/usr/share/noctalia/assets/fonts/tabler.json`.
- **P10 — la lista se pagina**: la lista de pares no usa `ui.scroll` (el host no recorta su contenido, así
  que una lista larga se salía del panel): se pagina por el alto medido (`panel_size.peerRows`) con el
  paginador en la cabecera de la lista, y `Prior`/`Next` cambian de página.
- **Una sola fuente de conteo**: `screen.luau` calcula `peerCounts` (online, total, relayed) y lo pasa en el
  contexto; la vista lo consume tal cual. La lista de pares cuenta los pares listados con su propia clave, para
  no decir "2 pares online" cuando ninguno lo está.
- **Un `running` viejo no es una medición**: el service publica `{running = true}` al arrancar el comando y el
  reporte cuando termina; si el comando no vuelve, el panel muestra el último reporte (o el botón para medir)
  en vez de "midiendo…" para siempre. El plazo vive en `tokens.time.netcheckFresh` (60 s), más que el timeout
  del comando (25 s) y más que dos veces el refresco por defecto.
- **El código HTTP no sale crudo**: el 401 es una respuesta sana (el panel pide credenciales) y el 000 es que
  no hubo respuesta; ambos se traducen. Los dos idiomas tienen las mismas claves.
