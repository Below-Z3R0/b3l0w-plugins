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
- No cambia de ancho en runtime: cierra y reabre la entrada correcta desde el widget.
- No usa `fill` en la raíz ni hex de superficie: colores por rol del tema.
- No captura Escape (lo consume el host) ni teclas fuera de `capture_keys`.

## Features

- **Carrusel** coverflow con 3 o 5 slots, separación 0–100, barra de progreso, layout
  full/minimal, títulos y contador; teclado (←/→/↑/↓/Home/End/PgUp/PgDn), click y hover en los
  bordes.
- **Grilla** con 2–8 columnas, ancho/alto de tarjeta, scroll con alto numérico y ventana de 120
  tarjetas que crece cerca del final; `revealKey` sigue al foco del teclado.
- **Wallhaven**: chips de pureza y categorías, orden, proporción, paginador con salto de página,
  resolución mínima/exacta, tope de resultados y estados de carga/error.
- **Opciones**: los 13 campos del engine agrupados, herencia por wallpaper (`overrides`), API key
  marcada como secreto, tema, color sólido, orden local, debug, densidad y forma del panel.
- **Propiedades** del `project.json` por wallpaper, con `--set-property` y reset.
- **Ciclo** con selección múltiple, minutos y orden secuencial/aleatorio.
- **Pausa/reanudar** (`p` o el header), favoritos (`f`, botón o botón del medio del widget).
- **Multi-monitor**: selector “Aplicar en” (todas o una salida).
- **Diagnóstico de GPU**: medición por wallpaper, progreso, bloqueados con “permitir” y reporte
  autocontenido (`report`).
- **Widget**: tooltip con lo que suena y ★, click abre el panel correcto, derecho abre Opciones,
  medio alterna favorito, rueda rota el ciclo o navega la vista.

## Cómo lo consume otro módulo

- Entry del panel: el widget lee `panel_entry` (`wes_store`-style map `b3l0w/wallpaper:panel` →
  `b3l0w/wallpaper:panel_w<N>`) o `~/.local/state/noctalia/panel-entries.json`, y llama
  `noctalia.togglePanel(entry)`. El service es el dueño de ese mapa.
- Estado: `wes_status`, `wes_catalog`, `wes_store`, `wes_nav`, `wes_screen`. Requests:
  `wes_request` con `action` + `nonce`.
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
| `widget.luau` | 184 | Bar widget: tooltip, click/derecho/medio/rueda y resolución de entrada. |
| `plugin.toml` | 340 | Manifest API 56: settings, widget, 11 escalones + base + flotante, service. |
| `translations/en.json`, `es.json` | 240 | i18n **plana** (`"panel.title": …`), 238 claves con paridad exacta. |
| `lib/screen.luau` | 1299 | Modo/ancho, pestañas, header/footer, ciclo, teclas, watchers, animación, `desired()`. |
| `lib/views/carousel.luau` | 289 | Tira coverflow, geometría, firma de animación, celdas y caption. |
| `lib/views/grid.luau` | 192 | Columnas/ancho, celdas, scroll con ventana y `revealKey`. |
| `lib/views/wallhaven.luau` | 276 | Barra de filtros, chips, paginador y estados. |
| `lib/views/options.luau` | 832 | Engine (FIELDS), wallhaven, disposición, ajustes y GPU. |
| `lib/views/properties.luau` | 79 | Tarjeta de propiedades del proyecto. |
| `lib/{keys,tokens,theme,prefs,layout,ui,panel_size,engine,store,cli}.luau` | — | Base F2: identidad, escala, roles, ajustes, layout, primitivas, geometría, campos, estado y CLI. |
| `lib/{sources,playback,cycle,probe,engine,gpuprobe}*.luau` | — | F3a: service, fuentes y medición (no los toca el panel). |
| `service.luau` | 1671 | Orquestador: catálogo, aplicación, ciclo, probe, publicación e IPC. |
| `tests/panel_spec.luau` | 444 | 93 checks de la pantalla (modos, teclas, vistas, estados, entry resolution). |
| `tests/run.sh` | 59 | Inlina los módulos y corre el spec con el host stub. |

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
  resuelvan las mismas claves; ninguna cadena de UI vive en Luau salvo glifos.
