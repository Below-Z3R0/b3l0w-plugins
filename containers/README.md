# b3l0w/containers

## Qué es y por qué existe

Plugin de Noctalia 5 (`plugin_api = 56`) para manejar Docker **y** Podman desde
la shell: un widget de barra, un panel compacto, uno flotante y un desktop a
pantalla completa con barra lateral.

El plugin no habla con el socket del motor ni implementa la API REST: publica
pedidos y el `service` ejecuta `b3l0w docker …`. El CLI Go (otro repo,
`b3l0w-cli/internal/plugins/docker`) resuelve los datos, etiqueta cada recurso
con su motor (`docker` o `podman`) y devuelve JSON.

Existe porque abrir una terminal para cada `ps`, `logs` o `prune` rompe el
flujo del escritorio; el plugin da lo mismo que Docker Desktop sin Electron ni
un daemon propio.

## Qué NO hace

- No instala ni arranca motores: si falta el binario, el snapshot sale con
  `available: false` y el panel lo muestra; no ejecuta `systemctl`.
- No edita archivos compose: lee el YAML del stack y lanza `compose up/down/
  restart/pull`. Cambiar el archivo es tarea del editor.
- No implementa la API de Docker/Podman ni abre el socket: todo pasa por el
  CLI, que es también el que conserva `docker compose`.
- No gestiona credenciales de registry: usa las del CLI (`docker login`).
- No es un cliente de Swarm ni de Kubernetes.
- No es multi-usuario ni remoto: habla con el motor local del usuario.

## Features

- **Doble motor**: el snapshot declara `engine` por recurso y el estado de los
  dos binarios (`docker`, `podman`); `--engine auto|docker|podman|all` vive en
  el CLI. La cabecera muestra un chip por motor con su versión, cada fila lleva
  el de su recurso y la lista de contenedores se filtra por motor cuando hay
  dos disponibles.
- **Dashboard**: contenedores corriendo/total, imágenes, volúmenes, redes,
  espacio reclamable, top de CPU/memoria, daemon y eventos recientes.
- **Contenedores**: filtro por estado y texto, start/stop/restart/pause,
  logs, inspect, top, diff, exec, commit, rename, copiar archivos y remove con
  confirmación en el mismo botón.
- **Imágenes**: run, tag, pull, push, history, remove; búsqueda en el Hub.
- **Volúmenes y redes**: inspect aplanado en pares clave/valor, backup y
  restore de volúmenes en `.tar.gz`, creación.
- **Compose**: up/down/restart/pull por proyecto y lectura del YAML del stack.
- **Terminal**: `exec` con comandos rápidos y apertura de un shell interactivo
  en la terminal del host.
- **Build**: tag, contexto y Dockerfile.
- **Disco**: `system df` por tipo y `prune` por objetivo, también con
  confirmación en el mismo botón.
- **Detalle**: summary, ports, mounts, env, logs (con follow por archivo),
  top y diff.
- **Eventos**: lista paginada de `docker events`.
- Los puertos publicados se abren en el navegador con un clic; la URL la
  calcula el CLI.

## Cómo lo consume otro módulo

- **Estado compartido** (`lib/state.luau`): el `service` publica y los paneles
  leen. Claves: `b3l0w_containers_snapshot`, `_status`, `_detail`, `_logs`,
  `_disk`, `_info`, `_stats`, `_events`, `_exec`, `_top`, `_history`, `_diff`,
  `_ports`, `_hub`, `_volinfo`, `_netinfo`, `_screen`, `_logstream`,
  `_composefile`.
- **Pedidos**: el panel escribe en `b3l0w_containers_request` con
  `{ action, … , nonce }`; el `service` es el único que ejecuta.
- **Abrir una sección**: `state.set("b3l0w_containers_screen", { tab, id?,
  detTab?, name?, kind? })` o el IPC `section` del entry `desktop` con el
  mismo payload en JSON.
- **Desktop desde el compacto**: `noctalia.togglePanel("b3l0w/containers:desktop")`.

## Dependencias de desarrollo

- **`ydotool`** (paquete `cachyos-extra`, `ydotool` + `ydotoold`): simula
  entrada de puntero y teclado en Wayland. Se usa para verificar tooltips y
  hovers: `grim` captura la pantalla pero no mueve el puntero, así que sin
  `ydotool` no se puede comprobar que el tooltip de la columna de memoria
  aparezca.
  - Servicio de usuario: `systemctl --user enable --now ydotool` levanta
    `ydotoold`, que mantiene el dispositivo virtual en `/dev/uinput` (lo
    abre la regla udev que trae el paquete).
  - Socket: `$XDG_RUNTIME_DIR/.ydotool_socket` (por defecto
    `/run/user/<uid>/.ydotool_socket`). El cliente lo cambia con la variable
    `YDOTOOL_SOCKET`; el daemon, con `ydotoold --socket-path`.
  - Permisos: el usuario tiene que estar en el grupo `input` para escribir en
    `/dev/uinput`; el socket del daemon es `0600` y del mismo usuario.
  - Uso típico: `ydotool mousemove --absolute <x> <y>` para poner el puntero
    sobre la celda y `ydotool click 0xC0` para click izquierdo.

## Archivos

| Archivo | Líneas | Qué expone |
|---|---:|---|
| `plugin.toml` | 135 | Manifest: `plugin_api = 56`, 1 service, 1 widget, 3 paneles (`panel` 760×content, `float` 1240×860, `desktop` fill×fill) y los settings de la familia. Pasa `noctalia plugins lint` con 0 errores. |
| `service.luau` | 1479 | Entry del service: cola de pedidos, llamadas al CLI (`cli.json`/`cli.text`), shell, `open_url`, estado, logs y ciclo de vida (`onEnable`/`onConfigChanged`/`onExit`). Notificaciones por i18n. Único dueño de procesos. |
| `widget.luau` | 69 | Entry del widget de barra: glifo, contador de contenedores y tooltip; repinta al cambiar los settings. |
| `panel.luau` | 41 | Entry del panel compacto: delega en `screen.open(context, "compact")`; repinta al cambiar los settings. |
| `float.luau` | 44 | Entry del panel flotante: delega en `screen.open(context, "float")`; repinta al cambiar los settings. |
| `desktop.luau` | 37 | Entry del desktop: delega en `desktop.open/close/key/frameTick/update/ipc`. |
| `lib/anim.luau` | 61 | Animación de entrada: `ease_out`, `stagger`. |
| `lib/cli.luau` | 58 | Puente al CLI: `json`, `text`, `quote`; `runAsync` con timeout. |
| `lib/desk/geometry.luau` | 133 | Geometría del desktop: salida real, barras reservadas, `viewport` e `inner`. La escala de densidad NO vive acá: está en `lib/layout.luau`. |
| `lib/desk/rows.luau` | 112 | Filas del dashboard: consumo por contenedor, info del daemon y eventos. |
| `lib/desk/views/build.luau` | 101 | Vista Build: campos en tarjeta y acción primaria. |
| `lib/desk/views/compose.luau` | 212 | Vista Compose: tarjeta por proyecto con sus contenedores y acciones; pagina por alto real. |
| `lib/desk/views/containers.luau` | 321 | Vista Contenedores: fila con acciones, filtros por motor/estado y tabla paginada (key única por fila); el tooltip de la columna de memoria sale de las stats de la fila. |
| `lib/desk/views/dashboard.luau` | 181 | Vista Dashboard: métricas, top de consumo, daemon y eventos recientes (alto acotado). |
| `lib/desk/views/detail.luau` | 365 | Vista Detalle: pestañas de resumen, puertos, mounts, env (secretos enmascarados), logs, top y diff; valida que el dato sea del contenedor abierto. |
| `lib/desk/views/forms.luau` | 311 | Formularios: crear, renombrar, copiar, tag, commit, run, backup de volumen. |
| `lib/desk/views/images.luau` | 195 | Vista Imágenes: fila con acciones y tabla paginada. |
| `lib/desk/views/panes.luau` | 267 | Paneles auxiliares: compose file, inspect y hub de imágenes (paginado por presupuesto de alto). |
| `lib/desk/views/resources.luau` | 164 | Vistas Volúmenes y Redes: fila con detalle en tooltip, acciones y caja de búsqueda. |
| `lib/desk/views/tables.luau` | 134 | Vistas Disk y Events: tablas con cabecera, pie y acciones de prune. |
| `lib/desk/views/terminal.luau` | 175 | Vista Terminal: selector de contenedor (valida que siga corriendo), comandos rápidos y salida monoespaciada. |
| `lib/desktop.luau` | 1022 | Núcleo del desktop: contexto, barra lateral, topbar, dispatcher de vistas y hooks (suscripción a los watchers al abrir, ticks y densidad). |
| `lib/tokens.luau` | 95 | Escala única: `space` (0/1/2/4/6/8/12/16/24), `radius` (6/8/12/16/999), `font` (10/11/12/13/16/20), gaps semánticos (`inline`/`field`/`row`/`section`/`page`) y las medidas del panel. Ninguna vista escribe un número de espaciado. |
| `lib/layout.luau` | 228 | Layout puro: ancho de columnas, `scrollExtra`, `merge`, bytes (`parseBytes`/`humanBytes`), `ellipsis` (recorte por codepoints) y la escala de densidad (`ROW_H_BY_DENSITY` 62/70/78 + `ROW_H_DEFAULT`), única fuente de la altura de fila para el desktop y el compacto. |
| `lib/prefs.luau` | 48 | Lectura de settings con defaults que replican los del manifest. |
| `lib/redact.luau` | 79 | Ocultamiento de secretos: `esSecreto`, `enmascarar` y la bandera de reveal compartida (`b3l0w_containers_reveal`). |
| `lib/screen.luau` | 1179 | Núcleo del compacto/flotante: lista, detalle, formularios y acciones de la vista chica; lee la escala de densidad en `lib/layout.luau`. |
| `lib/state.luau` | 44 | Caché del estado compartido (`read`/`store`/`table`/`watch`). |
| `lib/store.luau` | 52 | Persistencia JSON en `pluginDataDir()` para lo que sobrevive al reinicio. |
| `lib/theme.luau` | 57 | Colores por ROL del tema (M3): el fallback es el nombre del rol, nunca un color mezclado ni un hex. `alpha(rol, a)` devuelve el sufijo `"rol/0.00"`. |
| `lib/ui.luau` | 400 | Design system: superficies con alfa + hairline (`rowFill`/`cardFill`/`hairline`/`selectedFill`), una sola función de estado (`state`), primitivas de composición (`toolbar`/`actions`/`field`/`section`/`listRow`/`card`), `chip`, `iconButton`, `celda`, `usageBar`, `metricCard`, `tableHeader`, `sectionTitle`, `pageFooter`, `errorBanner`. |
| `translations/{es,en}.json` | 377 c/u | Árbol anidado de textos, paridad exacta entre los dos idiomas (321 claves). |

## Decisiones

1. **Un núcleo por pantalla, entries como wrappers.** Los entries solo definen
   los callbacks globales del host y delegan; la lógica vive en `lib/`. Así el
   compacto y el flotante comparten código y el modo se pasa al montar
   (`open(context, "float")`), sin una variable de módulo que un `open(context)`
   pise con `nil`.
2. **El service es el único que lanza procesos.** El panel publica pedidos;
   incluso abrir una URL o un shell pasa por el service (con allowlist
   `http(s)` en `open_url`).
3. **Un solo design system.** `lib/ui.luau` es la única definición de chips,
   celdas, barras y pies de página; las dos pantallas dibujan igual y un cambio
   de estilo se hace una vez.
4. **El motor lo dice el backend.** El plugin no adivina si un contenedor es de
   Docker o Podman: lee `engine` del snapshot y el service usa ese binario.
5. **El host es dueño del tamaño, pero no reparte alto.** No se pide `setSize`:
   el manifest declara `content`/`fill`. En un panel `fill`, `flexGrow` vertical
   no distribuye (la fila se queda en su contenido y clipea filas): las vistas
   usan `CONTENT_H` y cada scroll su viewport numérico, como el template large.
6. **La geometría sale del monitor.** `noctalia.outputs()` (API 56) da el tamaño
   real; se descuenta el margen del panel. Nada de 1080/1400 fijos: en un monitor
   de 720 el dashboard se cortaba.
7. **Compuerta de render.** `S.open` corta el render de los watchers cuando el
   panel está cerrado: la VM del entry sigue viva después de `onClose`.
8. **Los watchers se suscriben al abrir.** El host no tiene `unwatch`: al
   suscribirse entrega el valor actual de cada clave, así que suscribir al
   cargar el módulo pintaba 14 veces de golpe. La suscripción va en
   `D.open`, con guard para que una segunda instancia no duplique renders.
9. **Los secretos se ocultan en los dos paneles.** `lib/redact.luau` es la
   única definición de qué es un secreto; la bandera de "revelar" vive en
   el estado compartido (`b3l0w_containers_reveal`) para que el compacto y
   el desktop coincidan.
10. **Una sola escala de densidad.** El alto de fila según la densidad
    (`ROW_H_BY_DENSITY`: compact 62, cozy 70, comfortable 78, con fallback
    70) vive en `lib/layout.luau` y lo leen las dos pantallas: el desktop
    (`lib/desktop.luau`) y el compacto/flotante (`lib/screen.luau`). Antes
    había dos tablas (48/56/64 en el desktop, 62/70/78 en el compacto) y la
    misma densidad mostraba filas de alto distinto según el panel.
11. **La escala vive en `lib/tokens.luau` (P10).** Antes cada vista escribía su
    número (`gap = 10`, `padding = 8`) y el espaciado era un segundo sistema
    paralelo al del resto de la familia. Ahora `lib/tokens.luau` es el dueño de
    la escala (espacio, radio, tipografía y gaps semánticos) y las vistas
    piden `tokens.space.*`/`tokens.gap.*`; `lib/ui.luau` expone las primitivas
    (`toolbar`, `actions`, `field`, `section`, `listRow`, `card`) para que una
    vista no repita árboles.
12. **El color es un ROL, nunca un hex (P10).** `lib/theme.luau` ya no mezcla
    colores ni tiene fallbacks oscuros fijos: si el tema no define el rol,
    devuelve su NOMBRE y lo resuelve el host, así el tema claro y las paletas
    comunitarias funcionan. `theme.alpha(rol, a)` devuelve el sufijo
    `"rol/0.00"`.
13. **Superficies con alfa y hairline (P10).** La raíz del panel no lleva
    `fill`; las tarjetas y filas son `surface_container` con alfa (0.35 la fila,
    0.45 la tarjeta) y un borde de 1 px `outline_variant/0.55`. La selección
    (sección activa de la barra lateral) es `primary/0.18` con borde
    `primary/0.35`. La barra lateral no lleva `fill`.
14. **Un solo bloque de estado (P10).** Loading, vacío y error salen de una
    sola función (`kit.state`): glifo + título + descripción y `Retry` `sm`,
    con el alto del cuerpo para que el pie no se mueva. El error también se ve
    como banner con alfa y borde (`kit.errorBanner`), no sólo en el log.
