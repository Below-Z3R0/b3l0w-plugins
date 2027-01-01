# b3l0w Audio

Plugin de Noctalia para manejar el audio del sistema. El backend es WirePlumber/PipeWire:
el service habla `wpctl`, `pactl`, `pw-metadata`, `busctl` y `bluetoothctl`, publica un snapshot en
`noctalia.state` y ejecuta las acciones que manda la UI. No hay backend Go: todo el
plugin es Luau y corre dentro del host.

## Qué es y por qué existe

Noctalia no trae un panel de audio completo: el widget de volumen abre el panel de
control del sistema y no hay una vista de dispositivos, perfiles, streams ni filtros.
Este plugin cubre ese hueco con dos paneles del mismo núcleo (`lib/screen.luau`):

- **Compacto** (`b3l0w/audio:panel`, 640×720): fila maestra de salida/entrada, tabs,
  perfiles y la card del dispositivo activo.
- **Flotante** (`b3l0w/audio:float`, 1120×820): sidebar de 190 px con las master cards
  y las acciones globales, tabs en el contenido.

El `service.luau` lee el sistema en callbacks separados (cada callback tiene 25 ms de
CPU en el host) y publica un snapshot que el panel, el widget y cualquier otro módulo
pueden leer.

## Qué NO hace

- No renombra, oculta ni agrupa dispositivos o puertos: el service no publica esos
  datos y el panel no inventa estado.
- No lista streams de grabación (recording): sólo playback. No es un `pavucontrol`.
- No cambia el códec de Bluetooth por sí solo: aplica perfiles de tarjeta
  (`pactl set-card-profile`); el códec real se lee de `api.bluez5.codec` cuando
  WirePlumber lo expone.
- No configura WirePlumber más allá de los módulos de filtro que ya existen.
- No corre si falta `pactl`: el service entra en `phase = "error"` con un mensaje
  traducido.

## Features

- **Fila maestra**: salida y entrada por defecto con volumen, mute y descripción.
- **Tabs con conteo**: Salidas, Entradas, Streams, Filtros y Bluetooth.
- **Card de dispositivo**: volumen, mute, default, pin, mover streams, perfiles,
  códec, canales, balance y batería cuando el dispositivo los expone.
- **Perfiles de audio**: Música, Telefonía y Hi-Res.
- **Bluetooth**: equipos conocidos, conexión/desconexión y batería.
- **Widget de barra**: icono según salida/mute/Bluetooth, tooltip con salida, entrada,
  códec y batería; click abre el panel según `panel_mode`; rueda sube/baja volumen;
  click derecho cicla la salida.
- **i18n** en español e inglés con paridad exacta de claves.
- **Snapshot persistido** con versión: el panel abre con la última foto mientras
  llega el primer refresco.

## Cómo lo consume otro módulo

El contrato está en `lib/keys.luau`:

- `noctalia.state` `b3l0w_audio_state`: snapshot publicado por el service.
- `noctalia.state` `b3l0w_audio_request`: pedido con `action` y `nonce`.
- `lib/keys.luau` lista las **24 acciones** válidas; el service las valida con
  `keys.isAction` antes de ejecutar.
- Paneles: `b3l0w/audio:panel` (compacto) y `b3l0w/audio:float` (flotante), ambos
  `attached` y `top_right`; el widget elige uno según `panel_mode`.

Un módulo externo puede leer el snapshot y publicar una request con una acción del
contrato. No hace falta importar nada del plugin: las claves son estables.

## Archivos

| Archivo | Líneas | Qué expone |
|---|---:|---|
| `plugin.toml` | 202 | Manifest API 56: 11 settings, service, widget y dos paneles (640×720 / 1120×820) |
| `service.luau` | 350 | Entry del service: tabla `ACTIONS` (24), refresh, publicación y ciclo de vida |
| `widget.luau` | 157 | Widget de barra: glifo, tooltip, click/rueda/click derecho |
| `panel.luau` | 28 | Wrapper: abre `screen` en modo compacto |
| `float.luau` | 23 | Wrapper: abre `screen` en modo flotante |
| `lib/screen.luau` | 469 | Núcleo compartido: estado, render, header, fila maestra, tabs, sidebar, cuerpo y footer |
| `lib/keys.luau` | 72 | Id, claves de state, paneles y las 24 acciones |
| `lib/state.luau` | 69 | Única puerta a `noctalia.state`: publicar, leer, watch y pedir con nonce |
| `lib/prefs.luau` | 150 | Lectura de los settings con sus defaults del manifest |
| `lib/store.luau` | 100 | Persistencia JSON diferida en el directorio del plugin |
| `lib/proc.luau` | 45 | Puente a procesos del sistema (`wpctl`, `pactl`, etc.) |
| `lib/audio.luau` | 62 | Fachada del dominio: parseo puro de `wpctl`/`pactl` |
| `lib/domain/pactl.luau` | 374 | `pactl`: volumen, sinks/sources, streams, tarjetas y códecs |
| `lib/domain/wpctl.luau` | 160 | `wpctl`: status y detalle de settings/filtros de WirePlumber |
| `lib/domain/normalize.luau` | 145 | Normaliza filas: default, mute global y códec por perfil |
| `lib/domain/bluetooth.luau` | 81 | `bluetoothctl`/`busctl`: equipos, conexión y batería |
| `lib/domain/metadata.luau` | 39 | Parsers de `pw-metadata` (pin) y de `pw-dump` (respaldo puro; el service ya no ejecuta `pw-dump`) |
| `lib/domain/text.luau` | 39 | Recorte y partido de secciones de texto |
| `lib/service/collect.luau` | 426 | Lectura del sistema, un comando por callback |
| `lib/service/persist.luau` | 43 | Snapshot con versión en el directorio de datos |
| `lib/service/refresh.luau` | 61 | Disparadores: `pactl subscribe`, tick y eventos |
| `lib/views/outputs.luau` | 89 | Salidas: perfiles de audio y cards de sinks |
| `lib/views/inputs.luau` | 34 | Entradas: cards de sources |
| `lib/views/streams.luau` | 130 | Streams: volumen y salida de lo que suena |
| `lib/views/filters.luau` | 123 | Filtros: settings Boolean y nodos de filtro vivos |
| `lib/views/bluetooth.luau` | 101 | Bluetooth: equipos conocidos y conectar/desconectar |
| `lib/views/device.luau` | 528 | Card compartida de dispositivo (salidas y entradas) |
| `lib/theme.luau` | 63 | Colores por rol del tema, nunca hex fijo |
| `lib/tokens.luau` | 120 | Escala única de números de la UI (espaciado, radios, fuentes, filas) |
| `lib/ui.luau` | 372 | Primitivas visuales: header, cards, filas, banners y tabs |
| `lib/layout.luau` | 194 | Layout compartido de los plugins b3l0w |
| `lib/panel_size.luau` | 160 | Geometría pura: anchos, altos, viewport y alto de card |
| `lib/pager.luau` | 91 | Paginación pura: empaqueta filas en páginas por alto medido |
| `lib/anim.luau` | 61 | Animación por frame para los paneles |
| `tests/run.sh` | 690 | Runner de las suites (domain, pure, panel, design) |
| `tests/audio_spec.luau` | 288 | Spec del dominio `audio.luau` |
| `tests/pure_spec.luau` | 394 | Spec de las funciones puras |
| `tests/panel_spec.luau` | 553 | Spec del panel: árbol, tabs, acciones, vacíos y cierre |
| `tests/design_spec.luau` | 271 | Spec de diseño: tokens, paleta y glifos |
| `translations/es.json` | 178 | Textos en español |
| `translations/en.json` | 178 | Textos en inglés |
| `bugs.md` | 137 | Historial de bugs por fase (F1–F4) y P10 |
| `LICENSE` | 21 | MIT |

## Decisiones

- **API 56 y dos paneles**, no un panel con dos modos: el host es dueño del tamaño y
  cada modo declara su `height` en el manifest.
- **Sin `max_height` numérico.** El host exige `height = "content"` cuando hay
  `max_height`; con `height` fijo hay que omitirlo. El alto se declara en el manifest
  (720/820) y el layout lo llena con `flexGrow` (el patrón del panel de ejemplo
  oficial).
- **La raíz del panel no lleva `width`, `fill` ni `padding`**: el host ya inseta la
  superficie (`Style::panelPadding`). Los anchos se pasan como número y el scroll
  tampoco fija un alto numérico: usa `flexGrow = 1`.
- **Slider con commit al soltar** (`onDragEnd`) o throttled; nunca una acción por
  tick.
- **Colores sólo por rol** (`theme.*` / `getColor`); los números, sólo de `tokens`.
- **El service hace un comando por callback** para no pasarse del presupuesto de CPU
  por callback del host.
- **Snapshot con versión**: un archivo de otra versión se ignora y se reescribe.
- **i18n plana y con paridad exacta**: cada clave del manifest tiene consumidor y
  cada texto existe en los dos idiomas.

## P10 — Estética de la familia (2026-12-31)

El plugin pasó por el design system de la familia (contrato canónico:
`noctalia-plugin-development` → `references/design-system.md`). Lo que cambió:

### Theme roles-only

- `lib/theme.luau` (210 → 63 líneas) es **roles M3 solamente**: `on_surface`,
  `on_surface_variant`, `outline_variant`, `primary`, `tertiary`, `error`,
  `secondary` y las superficies (`surface`, `surface_container`,
  `surface_container_high`, `surface_container_highest`, `primary_container`,
  `error_container`).
- **Cero hex** en el fuente: se borraron `hexToRgb`/`rgbToHex`/`mix` y los
  fallbacks oscuros fijos (`#F2E9E1`, `#575279`, `#D7827E`, `#286983`,
  `#B4637A`, `#56949F`). Si el host no resuelve un rol, el fallback es **el
  nombre del rol** (`"on_surface"`), que el host resuelve en el render: así el
  tema claro y las paletas comunitarias siguen funcionando.
- `theme.alpha(rol, a)` devuelve `"rol/0.00"` (sufijo), nunca un color
  resuelto. `theme.warnRole()` expone el rol del tono `warn` (`tertiary`).

### Tokens y espaciado

- `lib/tokens.luau` (81 → 120 líneas) completa la escala de la familia:
  `space` = `none 0, hairline 1, xxs 2, xs 4, sm 6, md 8, lg 12, xl 16,
  xxl 24` (faltaban `hairline` y `xxs`), más los atajos semánticos
  `tokens.gap.{inline,field,row,section,page}`.
- **Gate de espaciado en verde**: `check_spacing.py` fallaba en seis `gap = 1`
  sueltos (`lib/views/{bluetooth,device,filters,outputs,streams}.luau`); ahora
  las vistas usan `tokens.space.xxs` y no queda ningún literal de espaciado
  fuera de `tokens.luau`/`layout.luau`/`ui.luau`.

### Superficies y primitivas

- La raíz del panel sigue **sin `fill`** (el host pinta la superficie).
- Cards: alpha (`surface_container` 0.35) + radio `md` + borde hairline de
  `outline_variant` 0.55. La card **activa** es la selección: `primary` 0.14
  de fondo y `primary` 0.35 de borde.
- La **sidebar del flotante va sin fill**, con borde y radio.
- `lib/ui.luau` (214 → 372 líneas) suma las primitivas de la familia que
  faltaban: `toolbar`, `actions`, `field`, `statusChip`, `state` (carga /
  vacío / error en **una sola función**), `listEmpty`, `retryAction` y
  `paged`. Las vistas ya no repiten árboles de `ui.*`.

### Estados y listas

- **Loading / vacío / error** comparten `ui.state`: glifo + título + descripción
  y el **mismo alto que el cuerpo** (el pie no se mueve).
- El error del backend se ve como **banner** `error/0.16` con borde, no sólo
  como texto en el header.
- Las listas largas se **pagan por alto medido** con `lib/pager.luau`
  (módulo puro, 91 líneas): el host no recorta el contenido de un `ui.scroll`,
  así que una lista que excede el viewport se pintaría sobre el pie. El
  paginador (`‹ 1 / 3 ›`) vive en `ui.pager`.

### Glifos

Los glifos se corrigen contra la fuente real de Tabler
(`/usr/share/noctalia/assets/fonts/tabler.json`, 5958 nombres): `close` → `x`,
`info` → `info-circle`, `volume-x` → `volume-off`. El gate vive en
`tests/run.sh` (falla si un glifo no existe en la fuente).

### Gates

`tests/run.sh` corre antes de los specs el gate de **sin hex**, el de
**espaciado** y el de **glifos reales**; después los tres runners
(`panel` 95 checks, `pure` 336 checks — `pure_spec` 167 + `design_spec` 169 —,
`domain` 90 checks). Los tres en verde.

El runner resuelve su raíz **una sola vez**, con `BASH_SOURCE` y antes de
cualquier `cd`: funciona igual desde `audio/` (`bash tests/run.sh`), desde la
raíz del worktree (`bash audio/tests/run.sh`), desde `audio/tests/` y con ruta
absoluta. Antes fallaba con `cd: audio/tests/..: No such file or directory`
en el segundo caso.

### Cierre de P10

Al retomar el trabajo (2026-01-01) quedaban **30 fallas** en el `panel_spec` y
un crash en el caso `pure`. Los dos tenían una sola causa cada uno:

- `lib/screen.luau` tenía un `S.tab = "filters"` de depuración (resto de una
  captura): el panel abría en Filtros en vez de Salidas, así que faltaban las
  cards de salidas, la barra de perfiles, los canales, el balance, el scroll del
  cuerpo y el estado vacío. Volvió a `S.tab = "outputs"` y las 30 fallas
  desaparecieron (el `panel_spec` pasó de 61 ok / 30 fallas a 95 ok / 0).
- `tests/design_spec.luau` armaba el árbol de `field` con `ui.label(...)`,
  pero `label` es una primitiva del **host**: `UI.label` no existe y el caso
  `pure` moría con "attempt to call a nil value". La etiqueta sale ahora del
  stub del runner (`stub.ui.label`).

Las capturas de cierre (`wayland-1`, claro y oscuro) confirman que el compacto
y el flotante **abren en Salidas** y que la barra de perfiles y las cards se
dibujan bien. Los cuatro hallazgos quedaron en `bugs.md` (P10-08 a P10-11).