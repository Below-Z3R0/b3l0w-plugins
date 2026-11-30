# b3l0w/wallpaper — README del módulo

## Qué es y por qué existe

Administrador único de fondos de Noctalia: Wallpaper Engine (Steam Workshop), imágenes y videos
locales y búsqueda en Wallhaven. El **service es la única fuente de datos**: escanea, aplica,
detecta la carga de GPU y persiste `state.json`. El **panel no lanza procesos ni lee archivos**:
publica requests por `wes_request` y dibuja los snapshots que el service publica.

La pantalla (`lib/screen.luau` + `lib/views/*`) es compartida por el panel compacto, la ventana
flotante y la escalera de anchos. Los entries son wrappers de nueve líneas que pasan el modo y el
ancho **al montar**: el host es dueño del tamaño y no se puede redimensionar un panel abierto.

## Qué NO hace

- No ejecuta `linux-wallpaperengine`, `mpvpaper` ni `pkill`: eso es del service y del CLI Go.
- No habla con la API de Wallhaven: publica `set_wallhaven` y el service consulta.
- No escribe `state.json`: cada control manda un request (`set_view`, `set_options`, …).
- No cambia de ancho en runtime: el widget resuelve la entrada correcta **antes** de abrir.
- No usa `fill` en la raíz ni hex de superficie: colores por rol del tema.
- No captura Escape (lo consume el host) ni teclas fuera de `capture_keys`.

## Features

- **Carrusel** coverflow con 3 o 5 slots, separación 0–100, barra de progreso, layout
  full/minimal, títulos y contador. La tira se ajusta al ancho real (`fitStrip`): si el panel
  abierto no coincide con la config, la celda se achica antes que recortar la última tarjeta.
  Teclado (←/→/↑/↓/Home/End/PgUp/PgDn), click y hover en los bordes.
- **Grilla** con columnas automáticas desde el ancho real y una tarjeta objetivo de 240 px
  (override manual 2–8), celdas que llenan el ancho exacto, ancho/alto de tarjeta, scroll con
  alto numérico y **ventana virtualizada** desde el offset (filas visibles + buffer, tope de 300
  celdas por render); `revealKey` sigue al foco del teclado.
- **Wallhaven**: chips de pureza y categorías, orden, proporción, paginador con salto de página,
  resolución mínima/exacta, tope de resultados y estados de carga/error.
- **Opciones**: los 13 campos del engine en bloques colapsables cerrados por defecto (Playback
  abierto; Playback/Image/Performance/Input/Wallhaven/Layout/Avanzado), scroll con viewport
  calculado (`min(820, max_height - chrome)`, rueda + PgUp/PgDn), herencia por wallpaper
  (`overrides`), API key marcada como secreto, tema, color sólido, orden local, debug y
  diagnóstico de GPU. La densidad, la forma del panel (`panel_mode`), `show_header`, las
  animaciones y `show_label` viven en los ajustes del plugin, no en Opciones (el panel no puede
  escribir settings).
- **Propiedades** del `project.json` por wallpaper, con `--set-property` y reset.
- **Ciclo** con selección múltiple, minutos y orden secuencial/aleatorio.
- **Pausa/reanudar** (`p` o el botón del header), favoritos (`f`, el botón ★ del header para el
  wallpaper en pantalla, o el botón del medio del widget).
- **Teclado**: ←/→/↑/↓ y `h/j/k/l`, Home/End, PgUp/PgDn, Enter (aplica el foco), `g` (vista),
  `f` (favorito), `p` (pausa).
- **Multi-monitor**: selector “Aplicar en” (todas o una salida).
- **Diagnóstico de GPU**: medición por wallpaper, progreso, bloqueados con “permitir” y reporte
  autocontenido (`report`).
- **Widget**: tooltip con lo que suena y ★, click abre el panel correcto, derecho abre Opciones,
  medio alterna favorito, rueda rota el ciclo o navega la vista.

## Cómo lo consume otro módulo

- Entry del panel: el widget lee `panel_entry` (`wes_store`-style map `b3l0w/wallpaper:panel` →
  `b3l0w/wallpaper:panel_w<N>`) o `~/.local/state/noctalia/panel-entries.json`, y llama
  `noctalia.togglePanel(entry)`. El service es el dueño de ese mapa.
- Estado: `wes_status`, `wes_catalog`, `wes_store`, `wes_nav`, `wes_screen` y `wes_panel_open`
  (lo publica la pantalla al abrir/cerrar para que el widget no cierre el panel al pedir
  Opciones). `wes_screen` acepta `screen`/`name`/`tab` + `nonce`; el widget publica
  `tab = "options"` **antes** de abrir. Requests: `wes_request` con `action` + `nonce`.
- Acciones aceptadas: `apply`, `stop`, `refresh`, `cycle_start`, `cycle_stop`, `probe`,
  `probe_all`, `set_options`, `set_property`, `clear_properties`, `set_wh_max`, `set_debug`,
  `report` (`debug_dump`), `set_theme`, `favorite`, `pause`, `resume`, `unblock`,
  `open_screen`, `nav`, `set_wallhaven`, `set_source`, `set_local_sort`, `apply_color`,
  `set_view`.
- Otro entry/plugin puede abrir `b3l0w/wallpaper:panel` (compacto base), `:float` o cualquier
  `:panel_w<N>`.

## Archivos

| Archivo | Líneas | Qué expone |
|---|---:|---|
| `panel.luau` | 9 | Wrapper del entry compacto base (1500 px): `onOpen/onClose/onKey/onFrameTick`. |
| `float.luau` | 9 | Wrapper del entry flotante (1500×820, `layer="follow"`). |
| `panel_e800.luau` … `panel_e1900.luau` | 9 c/u | 11 wrappers de la escalera (sin el escalón 1500, que es `panel`). |
| `widget.luau` | 207 | Bar widget: tooltip, texto según `show_label`, click/derecho/medio/rueda y resolución de entrada. |
| `plugin.toml` | 352 | Manifest API 56: settings, widget, 11 escalones + base + flotante, service. |
| `translations/en.json`, `es.json` | 221 | i18n **plana** (`"panel.title": …`), 221 claves con paridad exacta y sin claves muertas. |
| `lib/screen.luau` | 1428 | Modo/ancho, pestañas, header condicional en minimal, footer, ciclo, teclas, watchers, animación, `desired()`. |
| `lib/views/carousel.luau` | 303 | Tira coverflow ajustada al ancho, geometría, firma de animación, celdas y caption. |
| `lib/views/grid.luau` | 271 | Columnas automáticas por ancho, celdas que llenan la fila, scroll virtualizado, huecos y `revealKey`. |
| `lib/views/wallhaven.luau` | 283 | Barra de filtros, chips, paginador y estados. |
| `lib/views/options.luau` | 876 | Engine (FIELDS) en bloques colapsables, viewport del scroll, wallhaven, disposición, ajustes y GPU. |
| `lib/views/properties.luau` | 79 | Tarjeta de propiedades del proyecto. |
| `lib/{keys,tokens,theme,prefs,layout,ui,panel_size,engine,store,cli}.luau` | — | Base F2: identidad, escala, roles, ajustes, layout, primitivas, geometría, campos, estado y CLI. |
| `lib/{sources,playback,cycle,probe,engine,gpuprobe}*.luau` | — | F3a: service, fuentes y medición (no los toca el panel). |
| `service.luau` | 1781 | Orquestador: catálogo, aplicación, ciclo, probe, publicación e IPC. |
| `tests/panel_spec.luau` | 701 | 185 checks: modos, teclas, vistas, minimal/`show_header`, estados, opciones colapsables, wrappers vs manifest, widget, warm, ventana y caption. |
| `tests/grid_spec.luau`, `tests/edge_grid.luau` | 113, 57 | Geometría pura de la grilla: columnas, celdas que llenan el ancho y anchos degenerados. |
| `tests/panel_bench.luau` | 78 | Bench de 2400 items (grilla, grilla al final y Opciones); `./tests/run.sh bench`. |
| `tests/run.sh` | 191 | Inlina los módulos, carga los 13 wrappers reales y corre spec, edge o bench. |

## Decisiones

- **Escalera antes de abrir.** El host no redimensiona: el widget resuelve `panel_entry` (o
  `view.<modo>.panel_w` con `lib/panel_size`) y abre la entrada correcta. Un panel abierto nunca
  cambia de ancho; la opción de ancho avisa “aplica al reabrir”.
- **Escalón base visible.** `panel` (1500 px) es la única entrada visible en el launcher. Las
  otras once son la misma vista con otro ancho y se ocultan con:

  ```toml
  [shell.launcher.panels]
  ignored = [
    "b3l0w/wallpaper:panel_w800", "b3l0w/wallpaper:panel_w900",
    "b3l0w/wallpaper:panel_w1000", "b3l0w/wallpaper:panel_w1100",
    "b3l0w/wallpaper:panel_w1200", "b3l0w/wallpaper:panel_w1300",
    "b3l0w/wallpaper:panel_w1400", "b3l0w/wallpaper:panel_w1600",
    "b3l0w/wallpaper:panel_w1700", "b3l0w/wallpaper:panel_w1800",
    "b3l0w/wallpaper:panel_w1900"
  ]
  ```

- **Compacto vs flotante.** Compacto: `attached`, `height="content"` + `max_height=920`, scroll
  con alto numérico. Flotante: `floating`, `1500×820`, `layer="follow"`, scroll con `flexGrow`.
  `persistent` no se usa con `content`.
- **API 56** y `wallhaven_api_key` con `secret = true`: la credencial no sale en
  `noctalia config export --credentials`.
- **Vistas sin estado propio.** `lib/views/*` recibe un `ctx` (S, snapshots, primitivas, requests)
  y no define callbacks globales; sólo los entries publican `onOpen/onClose/onKey/onFrameTick`.
- **i18n plana** para que el service viejo (`noctalia.tr("panel.apply_failed")`) y el panel nuevo
  resuelvan las mismas claves; ninguna cadena de UI vive en Luau salvo glifos, y los chips de
  Wallhaven usan `panel.wh_*` en vez de literales.
- **Ventana del grid por offset.** Se dibujan las filas visibles ± buffer con huecos arriba/abajo
  (el scroll tiene rango real); al cambiar fuente, búsqueda, favoritos, columnas o refrescar, el
  offset se reinicia y la ventana nunca pasa de 300 celdas.
- **Minimal real.** En `minimal` el header completo (título + subtítulo) sólo se dibuja con
  `show_header = true`; por defecto queda una fila con fuente, toolbar e iconos, el footer pierde
  el ancho redundante, el vacío mide 180 px y la tarjeta del carrusel se recorta a 140 px de alto.
- **Grilla por ancho.** `grid_columns = 0` (default) deriva las columnas del ancho real y una
  tarjeta objetivo de 240 px (o `view.grid.w` si es >= 80); un valor 2–8 es override manual. El
  resto de la división se reparte de a 1 px para que la fila llene el panel.
- **Viewport de Opciones.** El scroll usa `min(820, max_height - 132)`; el chrome (header, footer
  y padding) se descuenta de 920. Los bloques largos arrancan cerrados y el primero (Playback)
  abierto, para que el final sea alcanzable con rueda o PgUp/PgDn.
