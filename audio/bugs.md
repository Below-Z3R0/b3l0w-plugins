# Bugs — b3l0w/audio

> Inventario vivo del rework. Una fila por hallazgo, con severidad, `archivo:línea`, evidencia y
> estado. El commit que arregla actualiza la fila (o se cita por subject).

## F1 — Design system (revisión 2026-12-01)

El revisor de integridad corrió en contexto cero sobre `75abdee..7a2eb37` y se cortó por cuota del
proveedor (HTTP 429) a las 16 llamadas. Alcanzó a ejecutar mutaciones sobre una copia del árbol;
los resultados que siguen son evidencia real de sus corridas, no una revisión completa. Las
mutaciones MUT12+ no se ejecutaron.

| ID | Sev | Hallazgo | Evidencia | Estado |
|---|---|---|---|---|
| F1-01 | MEDIO | `tests/pure_spec.luau` no fija el valor de `CARD_BASE`; cambiar 64 → 200 deja los specs en 89+101 checks, 0 fallos | mutación `M.CARD_BASE = 200` en copia: antes 89/101 con 0 fallos, ahora `./tests/run.sh pure` → 95 checks, 15 fallos (`la card base cozy mide 120 -> 256`) | ARREGLADO (`test(audio): cubren las mutaciones del design system`) |
| F1-02 | — | **Descartado: falso positivo del revisor.** El spec sí distingue el rol; su mutación quedó mal aplicada. Verificado por el padre: `rol("outline")` dentro de `dim()` hace fallar `design_spec` con 1 fallo (`#B7B0B9` en vez de `#123456`) | mutación correcta en copia; `./tests/run.sh pure` → 101 checks, 1 fallo | descartado |
| F1-03 | MEDIO | `tests/design_spec.luau` no prueba los fallbacks de `prefs` cuando `getConfig` devuelve nil; cambiar el fallback de `showLabel` false → true pasa | mutación del fallback `showLabel` false → true con `getConfig` en nil; antes 101 checks/0 fallos, ahora `design_spec` → 131 checks, 1 fallo (`sin config showLabel cae al default del manifest -> true`) | ARREGLADO (`test(audio): cubren las mutaciones del design system`) |
| F1-04 | ALTO | `tests/design_spec.luau` no valida props de `ui.*`: un `label` con `width`/`tooltip` y un `row` con `minWidth` pasan sin fallo; el front nuevo puede heredar un árbol inválido sin que el spec lo vea | MUT11 (`label.width`/`tooltip` + `row.minWidth` en `ui.header`) en copia; antes sin `FAIL`, ahora `design_spec` → 131 checks, 1 fallo (`row.minWidth=10, label.width=40, label.tooltip=x`) | ARREGLADO (`test(audio): cubren las mutaciones del design system`) |

## Cómo se cierran

- F1-01: aserción con el número literal (`cardHeight({}) == 120`, avanzado `== 512`), no con
  `M.CARD_BASE`.
- F1-03: stub de `getConfig` que devuelve nil y aserciones de los 11 defaults del manifest.
- F1-04: stub de `ui` que captura `{__name, props, children}`; recorrer el árbol de `header`,
  `card`, `chip`, `tabs` y `closeAction` y afirmar que ningún label lleva `width`, `tooltip`,
  `padding*`, y que ningún flex lleva `minWidth`/`maxWidth`; `closeAction` devuelve nil con
  `shell.show_close_buttons = false`.
- F1-02 quedó descartado: no lleva test nuevo.

La prueba de que el test sirve es la mutación: se aplica en una copia, el spec tiene que fallar, se
restaura. Sin esa reversión, el test no prueba nada.

## F2a — Dominio en `lib/domain` (2026-12-01)

| ID | Sev | Hallazgo | Evidencia | Estado |
|---|---|---|---|---|
| F2a-01 | CRÍTICO | La fachada y los módulos de dominio usaban `require("./domain/text")` sin extensión. El CLI de Luau lo resuelve; el host de Noctalia no: `plugin b3l0w/audio:service: call to 'chunk' failed: require path must be relative and end in .luau` | materialización del commit `7210172` en el source; log 21:01:16. Confirmado que con `.luau` el service arranca (`pactl subscribe: true`, `out=1 in=1 cards=1`) | CERRADO (`fix(audio): dominio con requires del host`; el runner `domain` genera una copia sin extensión y sigue en 90/0) |
| F2a-02 | BAJO | `lib/domain/pactl.luau` quedó en 374 líneas, sobre el tope blando de 320 del encargo: 15 funciones y 358 líneas de cuerpo | `wc -l`; dividir más sería sobre-fragmentación de un dominio cohesivo | ACEPTADO |

## F2b — Service modular y CPU budget (2026-12-01)

El service se partió en orquestador (`service.luau`, 350 líneas) + `lib/service/{collect,refresh,persist}.luau`
y `lib/service/actions/{device,profile,bluetooth}.luau`, con el dominio puro en `lib/domain/*`.

| ID | Sev | Hallazgo | Evidencia | Estado |
|---|---|---|---|---|
| B01 | CRÍTICO | El service excedía el presupuesto de 25 ms: `collect_command` metía `wpctl status`, cinco JSON de `pactl`, `pw-metadata` y `bluetoothctl` en UN shell y el parseo entero corría en un callback; publicaba `phase=error` de forma intermitente (16 excesos en el log) | `lib/audio.luau:46`, `service.luau:185/311` (viejo); 19-31 ms por vuelta | CERRADO: un `proc.run` por comando con el parseo de su sección en el callback (`lib/service/collect.luau`), caché de `wpctl status` y `cards` por texto, `wpctl inspect <id>` en vez del volcado completo en cada refresco |
| B02 | ALTO | `now_ms()` usaba el reloj de CPU del intérprete para un debounce de pared: el vencimiento de `pactl subscribe` no seguía al reloj | `service.luau:87-89` (viejo) | CERRADO: `lib/service/refresh.luau` usa `noctalia.nowMs()`; el service lo envuelve en `pcall` con fallback 0 |
| B11 | ALTO | Con default bluez el estado publicaba `bt=0 codecs=0` y el selector de códec quedaba muerto: `decorate` sólo marcaba bluetooth si la tarjeta traía `device.api == "bluez5"` (y las filas de respaldo nunca) | log `out=1 ... cards=1 bt=0/false codecs=0 pin=bluez_output...` | CERRADO: `normalize.decorate` detecta por tarjeta (`bluetooth`/`address`) o por prefijo del nodo (`bluez_output`/`bluez_input`/`bluez_card`) y el códec real se lee con `wpctl inspect <id>` del nodo |
| F2a-02 | BAJO | `lib/domain/pactl.luau` en 374 líneas | `wc -l` | ACEPTADO (sin cambios en F2b) |

Medición del padre (2026-12-02): rama `a460c16` materializada en el source; el service arrancó
(`pactl subscribe: true`), **0** `exceeded its CPU budget` desde la materialización, 33 snapshots
`[b3l0w-audio] out=...` y el panel viejo abrió con el estado nuevo (`activePanelId
b3l0w/audio:panel`, captura revisada). B01/B02/B11 cerrados en el host.

## Revisión F1 — 2026-12-01

Revisor en contexto cero; commit `7a2eb37`. Leyó el encargo, los 9 módulos, los specs y el código
viejo; corrió `luau-compile`, los tres runners y mutaciones en `~/.hermes/profiles/coding/cache/scratch/mut`.
Hallazgos F1-01..F1-04. Se cortó por 429 antes de escribir este archivo; la evidencia se recuperó de
su transcript y se reproduce en el encargo `f1-fix-tests.md`.

## F3 — Front modular (2026-12-02)

MiniMax cortó por cuota (HTTP 429) a las 110 llamadas, con el front ya escrito y sin el runner del
panel; el padre terminó el arnés. Runners al cierre: panel **88/0**, domain **90/0**, pure **131/0**.

| ID | Sev | Hallazgo | Evidencia | Estado |
|---|---|---|---|---|
| F3-01 | ALTO | El slider de canal usaba el porcentaje crudo (0..150) contra un slider 0..1.5 y mandaba el payload sin escalar: el control quedaba saturado y el service recibía un valor fuera de rango | `lib/views/device.luau` `channelRow`; el spec prueba `set_channel_volume` con 50 | CERRADO: valor `/100`, formato `*100`, payload en porcentaje |
| F3-02 | ALTO | `device.profileBar` existía pero ninguna vista lo insertaba: los tres perfiles (música/telefonía/Hi-Res) no se veían | `lib/views/outputs.luau`; el spec busca `profile-hires` | CERRADO: la barra vive en Salidas, donde están los sinks |
| F3-03 | MEDIO | El runner nuevo transformaba `panel.` también dentro de las claves de traducción (`"panel.filters"` → `"STUB.panel.filters"`) y el spec interpolaba `80%` como patrón de `gsub` | `tests/run.sh` transform; `tests/panel_spec.luau` | CERRADO: sólo se reescriben las llamadas `panel.render/close/setNeedsFrameTick`; el reemplazo del spec va por función |
| F3-04 | BAJO | `lib/screen.luau` 424 líneas y `lib/views/device.luau` 523, sobre los topes blandos 350/250 | `wc -l` | ACEPTADO: F4 no agrandó el alcance; el split de `device` queda como deuda menor |
| F3-05 | ALTO | El panel nuevo todavía no se probó en el host: el CLI no reproduce `require` con `.luau` ni la API 56 | materializado `ca05f8a`; `b3l0w/audio [b3l0w] 2.0.0 enabled`, 4 entries; 0 `require path`, 0 `CPU budget`, 0 `ui tree`; compacto y flotante abren en `wayland-0` | CERRADO: el host carga el front modular; la UI se ajusta en F4 |

## F4 — Rework visual del panel (2026-12-02)

Capturas del compacto (640×720) y del flotante (1120×820) en `wayland-0`, revisadas contra el estado
real que muestran los tabs: 1 salida, 1 entrada, 0 streams, 27 módulos de filtro y 3 equipos bluetooth.

| ID | Sev | Hallazgo | Evidencia | Estado |
|---|---|---|---|---|
| F4-01 | ALTO | Las acciones globales (`Mute all`, `Next`) salían dos veces en el flotante: en la sidebar y en la fila de tabs | captura `f3-float.png`; `lib/screen.luau` `tabsRow` | CERRADO: en flotante viven sólo en la sidebar; en compacto quedan como iconos al lado de los tabs |
| F4-02 | MEDIO | El subtítulo del header usaba los nombres crudos de PipeWire (`alsa_output.pci-...`) y ocupaba una línea entera | capturas compacto/flotante; `lib/screen.luau` `header` | CERRADO: `defaultLabel` usa la descripción de la fila activa (Built-in Audio…) |
| F4-03 | MEDIO | Las master cards de la sidebar (190 px) truncaban la descripción a `Built-in Audio Anal…` | captura `f3-float.png`; `lib/views/device.luau` `masterCard` | CERRADO: la descripción admite 2 líneas |
| F4-04 | ALTO | El flotante medía ~314 px pese a `max_height=820`: `height="content"` medía el primer hijo del scroll y no la lista | captura `f3-float.png` (panel corto, sólo la primera card) | CERRADO: alto fijo 720/820, sin `max_height`; ver F4-06 |
| F4-05 | MEDIO | Falta el re-test visual del compacto/flotante con los ajustes F4 y la revisión de las vistas Entradas/Streams/Filtros/Bluetooth en el host | — | CERRADO: capturas `docs/plans/captures/f4-compact-final.png` y `f4-float-final.png` (640×720 y 1120×820, footer al pie, sin clipping); las 5 vistas se verifican en `panel_spec` (88 checks) porque Umbriel no expone click sintético |
| F4-06 | ALTO | El host no habilitaba el plugin: `panel entry 'panel': max_height requires height = "content"`. El F4 había dejado `height=720/820` **con** `max_height`; Noctalia lo rechaza y el plugin queda disabled (el list seguía mostrando 1.0.0) | `~/.cache/noctalia/noctalia.log` `cannot enable 'b3l0w/audio'`; `audio/plugin.toml` paneles | CERRADO: `max_height` fuera; `height` numérico 720/820 |
| F4-07 | MEDIO | Aun con el panel de 720, el cuerpo no llenaba: el footer quedaba a media altura y sobraba un vacío de ~230 px. El alto numérico del scroll no lo estiraba y el spacer no tenía contra qué crecer (la columna raíz no llenaba la superficie) | capturas `f4-real-1/2/3.png`; comparación con `official/example/panel.luau` | CERRADO: columna raíz y scroll con `flexGrow = 1` (patrón del panel de ejemplo), sin spacer; el cuerpo se lleva el alto restante y el footer queda al pie |

## P10 — Estética de la familia (2026-12-31)

Aplicación del design system de la familia al plugin (sin tocar funcionalidad:
servicios, IPC, estado ni sonido). Gates antes: `check_spacing.py` fallaba en
seis `gap = 1` y `lib/theme.luau` tenía hex, mezclas y fallbacks oscuros fijos.

| ID | Sev | Hallazgo | Evidencia | Estado |
|---|---|---|---|---|
| P10-01 | ALTO | `lib/theme.luau` era un theme "derivado": `hexToRgb`/`rgbToHex`/`mix` y seis fallbacks hex fijos (`#F2E9E1`, `#575279`, `#D7827E`, `#286983`, `#B4637A`, `#56949F`). Con el tema claro el texto quedaba ilegible y con una paleta comunitaria los colores salían de la paleta | `lib/theme.luau:17-52` (utilidades), `:71-76`, `:182-200` (fallbacks); grep `#[0-9A-Fa-f]\{6\}` sobre `audio/` | CERRADO: theme roles-only, fallback = nombre del rol; gate "sin hex" en `tests/run.sh` |
| P10-02 | MEDIO | Seis `gap = 1` numéricos en las vistas: el espaciado no era un sistema (cada vista con su propio número) | `check_spacing.py audio` → 6 FAIL (`lib/views/{bluetooth:40,device:282,device:423,filters:23,outputs:39,streams:44}`) | CERRADO: `tokens.space.xxs`; gate `check_spacing.py` en verde y dentro de `tests/run.sh` |
| P10-03 | ALTO | Tres glifos usados no existen en la fuente real de Tabler: `close`, `info` y `volume-x`. El render NO falla: deja el botón vacío y llena el log de "missing glyph" | `/usr/share/noctalia/assets/fonts/tabler.json` (5958 nombres): `close`/`info`/`volume-x` ausentes; `x`/`info-circle`/`volume-off` presentes | CERRADO: glifos corregidos; gate de glifos contra el JSON en `tests/run.sh` |
| P10-04 | MEDIO | El error del backend sólo se veía como texto en el header, sin superficie: no se distinguía de un aviso cualquiera | `lib/screen.luau` (header, `subtitleColor = theme.danger()`) | CERRADO: banner `error/0.16` con borde de 1 px (`ui.banner`), verificado por `panel_spec` |
| P10-05 | MEDIO | Las listas vivían en un `ui.scroll` sin tope: el host no recorta el contenido de un scroll, así que una lista larga (27 módulos de filtro, 3+ streams) se pintaba sobre el pie | `lib/screen.luau` `body()` (scroll con `flexGrow`) | CERRADO: paginación por alto medido (`lib/pager.luau`, 91 líneas, puro) + `ui.pager`; `panel_spec` recorre las páginas |
| P10-06 | BAJO | La card activa se distinguía sólo por el color del borde (`theme.accent()`): el fondo no marcaba la selección | `lib/views/device.luau:373-376` | CERRADO: la card activa es selección (`primary` 0.14 de fondo, borde `primary` 0.35) |
| P10-07 | BAJO | La sidebar del flotante era una columna sin borde: se pegaba al borde de la ventana | `lib/screen.luau` (columna de la sidebar) | CERRADO: sin fill, con borde hairline y radio `md` |
| P10-08 | ALTO | Quedó un `S.tab = "filters"` de depuración en `lib/screen.luau` (resto de una captura): el panel abría en la pestaña Filtros en vez de Salidas. Las 30 fallas del `panel_spec` salían todas de ahí (las cards de salidas, la barra de perfiles, los canales, el balance, la barra del flotante, el scroll del cuerpo y el estado vacío) | `lib/screen.luau` `M.open` (`S.tab = "filters"` con el comentario `TEMP-P10-CAPTURA`); `bash tests/run.sh` → 61 ok / 30 fallas | CERRADO: `S.tab = "outputs"`; `bash tests/run.sh` → 95 ok / 0 fallas |
| P10-09 | MEDIO | El runner resolvía su raíz con `$0`, que es relativo (`audio/tests/run.sh`): invocado desde la raíz del worktree fallaba el `cd` (`audio/tests/..: No such file or directory`) | `tests/run.sh` (segundo `raiz=`, con `dirname "$0"`); `cd .. && bash audio/tests/run.sh` → error de `cd` | CERRADO: `raiz` se resuelve con `${BASH_SOURCE[0]}`; el runner funciona desde `audio/` y desde la raíz del worktree |
| P10-10 | MEDIO | `tests/design_spec.luau` armaba el árbol de `field` con `ui.label(...)`, pero `label` es una primitiva del HOST: `UI.label` no existe y el caso `pure` reventaba con "attempt to call a nil value" | `tests/design_spec.luau` (campo `field`); `bash tests/run.sh pure` → stacktrace en `.pure-design_spec.luau:193` | CERRADO: la etiqueta sale del stub del host (`stub.ui.label`); `bash tests/run.sh pure` → 167 + 169 checks, 0 fallas |
| P10-11 | BAJO | `check_i18n.py audio` falla con "claves con punto" en las 11 claves de `settings.*` y avisa 93 claves "no usadas": el plugin usa claves **planas con punto** (`panel.active`, `settings.show_advanced.label`) y el checker sólo espera i18n anidada | `python3 .../check_i18n.py audio` → `i18n FAIL`; el mismo checker sobre el baseline `93764cc` (`git archive 93764cc audio`) → **idéntico** (mismas 11 claves, mismos 93 warnings) | PREEXISTENTE (falso positivo del checker, no del plugin): no se renombra el i18n. La paridad en/es y el consumo de claves los cubre el runner |

### Límites de P10

- La paginación usa el **alto estimado** de cada fila (`panel_size.cardHeight`),
  no el alto real que mide el host (la API de plugins no expone medición). Con
  una card más alta que la estimada, la última fila puede quedar un poco más
  cerca del pie: el paginador siempre está, así que no hay contenido inaccesible.
- `theme.dim()` devuelve el color **resuelto** por el host cuando el rol existe
  (el stub del spec devuelve `#123456`): el "sin hex" del contrato es sobre el
  **fuente**, no sobre el valor que el host devuelve.
- La captura de verificación se hizo en `wayland-1` (sesión compartida): el
  diálogo de bienvenida de Noctalia puede tapar el panel; si aparece, la
  captura se toma tras cerrarlo.
- Capturas de cierre (2026-01-01, `wayland-1`, plugin re-materializado desde
  el worktree con `plugins disable`/`enable`): `/tmp/audio-p10-compact.png`
  (compacto 640×720, tema claro) y `/tmp/audio-p10-float.png` +
  `/tmp/audio-p10-float-dark.png` (flotante 1120×820, claro y oscuro).
  Revisadas: el compacto y el flotante **abren en Salidas** (la pestaña
  default), la barra de perfiles (Music/Telephony/Hi-Res) se ve, la card del
  dispositivo con slider, mute, default, pin y el selector de perfil se
  dibujan sin cortes ni solapes, y en tema oscuro los textos y las superficies
  se leen bien (los roles los resuelve el host). 0 errores de plugin en el
  log tras la recarga; el plugin queda `enabled`.
- El `panel_spec` recorre las páginas del paginador para afirmar sobre el nodo
  que está en la página donde vive: con la lista en una sola página, los
  checks de paginación (`una lista larga trae paginador`) no se ejecutan. Los
  95 checks cuentan lo que se ejecutó, no el máximo posible.