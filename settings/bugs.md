# Bugs y límites conocidos — b3l0w/settings (B1 → B7)

<!-- markdownlint-disable MD013 MD060 -->

## P1 — huecos del Settings nativo

- **`[backdrop]` es inerte en Umbriel (medido, no inventado)**: el backdrop de
  Noctalia 5.7.0 sólo existe en Niri —
  `Backdrop::isSupportedForCurrentCompositor()` es
  `m_wayland != nullptr && compositors::isNiri()`
  (`src/shell/backdrop/backdrop.cpp:25`) y `shouldHaveInstances()` corta con
  `!isSupportedForCurrentCompositor()`. En la sesión `wayland-1` (Umbriel,
  `niri` no instalado) se forzó `backdrop.enabled = true` + `config-reload` y
  el log del host **no** registró ninguna instancia de backdrop: las líneas
  `[backdrop]` son todas `disabled in config` de arranques anteriores. La
  sección **Fondo / Backdrop** queda por eso **informativa** (muestra los tres
  valores, no los edita) con la nota a la vista. En un host Niri la clave sí
  aplica, pero el plugin no puede cambiar de compositor.
- **Un string necesita el literal TOML**: `b3l0w settings noctalia set` pasa
  el valor tal cual al `noctalia msg config-set`, que lo parsea como TOML. Un
  string sin comillas falla (`invalid TOML value`); el modelo lo envuelve en
  un literal TOML dentro de un JSON string (`model.encodeValue`). Si el
  backend cambia ese contrato, hay que tocar `model.encodeValue` y nada más.
- **`config-set` reescribe el bloque de la plantilla**: el estado de Noctalia
  guarda la plantilla con las claves **escritas** (medido: tras editar
  `input_path`, el bloque en `settings.toml` queda con `enabled` +
  `input_path`), no con el bloque entero. Las claves que el plugin no conoce
  (`compare_to`, `requires_path`, `colors_to_compare`) **no se borran**: viven
  en el archivo de *defaults* (`~/.config/noctalia/config.toml`) y el `get`
  efectivo las sigue devolviendo (medido). El plugin nunca reescribe el
  bloque entero por su cuenta: escribe **una clave por vez**.
- **El bloque de plantillas llega como texto TOML, no como tabla**: `config-get`
  imprime el subárbol (`[nvim]`, `[nvim.input_path_modes]`) y el backend lo
  devuelve como string. El modelo lo parsea; si Noctalia cambia el formato de
  `config-get`, hay que tocar `model.parseTemplates`.
- **Sin `noctalia msg config-reload` explícito**: el backend ya hace el
  `config-reload` después del `set` (medido: el valor se ve al instante en el
  `get` siguiente). El plugin no lo duplica.
- **Sin trial de 15 s para estas escrituras**: el trial general (B6) cubre
  estructuras y atajos de Umbriel. Las escrituras de esta página se deshacen
  con el botón de la fila (valor anterior guardado por el service), no con el
  banner de trial.
- **`bar.order` no tiene editor nativo** (verificado en el inventario: no
  aparece en ningún `settings_registry_bar.cpp`): el plugin lo edita como
  lista ordenada, con la misma confirmación que los otros flags de G4.
- **Click real en headless no verificable**: las capturas de las cuatro
  secciones se hacen por IPC (`nav {"page":"noctalia","section":"..."}`),
  igual que B6/B7.

## P8a — tienda, terminales y firewall

- **El catálogo del backend no tiene una clave única**: cada categoría trae la
  suya (`programs`, `plugins`, `services`, `profiles`). El plugin las conoce
  (`store.CATEGORY_KEY`) y el service pide una categoría por vez. Si el CLI
  cambia una clave, hay que tocar `store.luau` y nada más.
- **`system` es un catálogo de lectura**: los perfiles se aplican con
  `b3l0w install system`, no desde la tienda. El backend lo rechaza como
  conflicto (exit 2) y el plugin no ofrece Instalar ni Desinstalar.
- **La terminal queda abierta hasta que el usuario la cierra**: `kitty --hold`
  deja la ventana viva cuando el comando termina; el `runAsync` del host
  devuelve recién ahí, así que el timeout tiene que ser largo
  (`TERMINAL_TIMEOUT_MS = 600000`). Mientras la ventana está abierta, el
  plugin **no** puede saber que el comando terminó: el refresco del estado
  pasa por el callback.
- **`ufw status` pide root**: el estado se arma con `systemctl is-active ufw`
  (lectura) y `/etc/ufw/ufw.conf` (`ENABLED=yes|no`, legible por el usuario).
  `ufw.service` es `oneshot` y queda `active` con `SubState=exited`, así que
  la unidad sola no dice si las reglas están cargadas: sin el archivo el
  estado cae al de la unidad.

## P8b — UX de la pagina de Umbriel

- **El backend no expone los presets de efecto ni los beziers/springs custom**
  (medido 2026-12-14 con `b3l0w` del harness: `b3l0w settings umbriel get
  effects.preset` y `get animation.beziers` responden
  `{"error":"clave desconocida o sin valor: effects.preset","ok":false}` y
  `umbriel config get` no tiene socket fuera de la sesion). El select de
  `format: effect` queda con `(ninguno)` (`""`) + el valor actual, y el de
  `format: curve` con las curvas built-in + el valor actual. No se inventan
  nombres; cuando el backend publique los mapas se suman via `C.effectPresets`
  o la lista del schema.
- **La lista de curvas del encargo no coincide con su conteo**: el encargo
  decia "70 nombres" pero la lista transcripta tiene 52 tokens con
  `easeoutquint` repetido = **51 unicas**; no hay fuente local de Umbriel para
  medir 70 (`/usr/sbin/umbriel` se movio con `strings` sin tablas legibles). Se
  usan las 51 unicas de la lista del encargo, sin duplicados, y los tests
  verifican que no hay repetidas. Si aparece la lista completa se cambia solo
  `M.CURVES` en `controls.luau`.
- **`colorPicker` manda 6 u 8 digitos segun el picker**: medido contra el
  backend en un sandbox temporal (`B3L0W_SETTINGS_UMBRIEL_DIR`): `set
  colors.background '"#112233"'` y `'"#11223344"'` responden `ok` y el `get`
  devuelve el mismo formato. El control normaliza `#RGB`/`#RGBA` a
  `#RRGGBB`/`#RRGGBBAA` en mayuscula (el snapshot usa mayuscula en `value` y
  minuscula en `default`; Umbriel acepta las dos) y avisa `onInvalid` si no es
  hex.
- **El colorPicker inline ocupaba el alto de la fila (resuelto en P12a)**: la
  API 56 no tiene un modo compacto, asi que `inputs = "full"` medía ~170 px
  dentro de una fila de 40 y los pickers se apilaban (`ux-colors.png`). Desde
  P12a la fila es compacta (muestra + hex) y el picker vive en un overlay con
  un solo control; ver la seccion P12a de este archivo.
- **Picker de acciones de la pagina**: reusa la accion `actions` del service
  (la misma lista de B4c, cacheada en la VM) y el modulo `actions.luau`; la
  busqueda y el modo manual son locales. No ejecuta nada: elegir publica
  `set { key, value = <accion> }`. Las acciones con argumentos se completan en
  el modo manual (`Escribir a mano`), igual que en atajos.
- **Agrupacion y paginacion**: los encabezados de subgrupo consumen alto de la
  pagina (`tokens.umbriel.groupH`), asi que la pagina muestra menos filas que
  las 13 de B2 cuando hay grupos. El breadcrumb muestra el subgrupo de la
  primera fila visible, no una lista de todos.
- **Click real en headless no verificado** (mismo limite de B1-P7): la
  interaccion nueva (selects, colorPicker, picker) la cubren `controls_spec` y
  `page_spec` disparando los callbacks del arbol renderizado.
- **`isModifierOnly` de `chord.luau` estaba mal**: trataba `Ctrl+t` como
  "solo modificadores" porque no revisaba el ultimo token. Lo detecto el spec
  de chord de P8b y se corrigio (ahora un chord valido con modificador + tecla
  pasa). El arnes no tenia tests previos de esa funcion.


## P8c — keybinds, scratchpads y picker de apps

- **Causa medida del solapamiento y la falta de scroll en Keybinds**: el host
  no recorta los hijos de `ui.scroll` al alto declarado ni dibuja barra
  (`settings/types/noctalia.d.luau:866-887` no tiene prop de scrollbar; solo
  `onScroll` y `revealKey`). En `wayland-1` con la config real (126 atajos del
  mapa `keybinds`; el reporte hablaba de ~418 chords) la lista de
  `settings/lib/umbriel/keybinds_page.luau` se dibujaba completa más allá del
  viewport: las filas seguían de largo sobre el pie y fuera del panel
  (`/tmp/p8c-kb-before.png`) y los botones Agregar/Borrar quedaban debajo del
  borde inalcanzables. No era un `Height` chico del scroll sino que el host no
  lo recorta. Además las filas del formulario tenían `formRowH = 30`
  (`settings/lib/tokens.luau:114`) mientras el input del host mide ~44: las
  cajas de Chord/Acción se solapaban entre filas.
  Fix: paginación por alto medido (filas 26 + gap 2, encabezados 22) con
  `‹ Página X de Y ›` y `revealKey` en la fila seleccionada
  (`settings/lib/umbriel/keybinds_page.luau`), `formRowH = 44` y `listPage` en
  `screen.luau` que sigue a la selección. Captura posterior:
  `/tmp/p8c-kb-after2.png` (paginador 1/9, Agregar/Borrar visibles, sin
  solapamiento).
- **El picker de apps no tiene captura abierta en headless**: no hay click real
  inyectable en `wayland-1` (límite ya anotado). La página de scratchpad sí se
  capturó (`/tmp/p8c-scratch-after.png`): `spawn_when_empty` con input + botón
  y enums como select; el picker abierto lo cubren los checks de
  `spec_structure_page` disparando callbacks del árbol.
- **El service lee `scratchpad` después de `window_rule`**: si esa segunda
  lectura falla, `scratchpadNames` queda vacío y la página sigue con
  `(ninguno)`/`default` (no bloquea el formulario). Los nombres se deduplican y
  se ignoran vacíos (`structures.luau:395-412`).
- **`apps` limita a 400 entradas y 64 KiB por archivo** (`apps.luau:15-17`);
  si un `.desktop` no es `Application`, está `Hidden`/`NoDisplay` o no tiene
  `Exec`, se excluye. `Name[xx]` no reemplaza a `Name`. El comando guardado es
  el `Exec` sin códigos de campo, no la ruta del lanzador.

## P2 — Red (wifi, bluetooth, firewall)

- **La contraseña no puede ir por stdin: la API de procesos del host no
  expone stdin.** El encargo la pedía por stdin a `nmcli --ask`. Medido en el
  fuente del host: `lib/core/process/process.cpp:391-412` (el camino async)
  hace `fork`, redirige **stdout** y **stderr** a pipes y ejecuta `execvp`; el
  `RunOptions` (`lib/core/process/process.h`) no tiene ningún campo de
  entrada, y `attachStdioToDevNull` (`:52-62`) manda stdin a `/dev/null` en el
  camino de proceso suelto. No hay una API para escribirle al stdin de un hijo
  desde Luau, así que `nmcli --ask` no puede recibir la clave desde el plugin.
  **La forma real que sí funciona** es `nmcli connection up <perfil>
  passwd-file <archivo>` (medido en nmcli 1.58.1-3: acepta
  `802-11-wireless-security.psk:<secreto>` y rechaza el formato roto con
  `Error: invalid passwd-file '…' at line 1: missing dot for
  "<setting>.<property>:<secret>" format`). El service escribe ese archivo en
  el **data dir del plugin** con modo **0600** (`luau_writeFile`,
  `src/scripting/luau_host.cpp:1185-1205`, abre con `O_CREAT … 0600`) y lo
  borra al terminar (`luau_removeFile`, `:1252`). El secreto **no** va en argv,
  **no** se loguea y **no** se publica en el estado. Queda documentado como
  desviación del encargo, con la evidencia.
- **La contraseña pasa por el canal de pedidos del plugin.** El panel publica
  el pedido con `noctalia.state.set(b3l0w_settings_request, …)` y el service lo
  toma del watcher: ese canal es la **memoria del proceso**
  (`PluginStateStore`, `src/scripting/plugin_state_store.cpp:12-29`: un mapa
  en memoria, **sin escritura a disco**), o sea que el secreto no se persiste
  en ningún archivo del estado de Noctalia. Sigue siendo el mismo canal que
  usa el resto del plugin (y que el encargo no pidió cambiar); si algún día
  el store se persistiera, la contraseña quedaría en ese archivo: por eso el
  input se limpia al enviar y el service borra el archivo 0600.
- **`nmcli connection up` necesita un perfil para ese SSID.** Para una red con
  clave que no tiene perfil, el service lo crea **sin secreto**
  (`nmcli connection add type wifi … ssid <ssid>`) y lo activa con el
  `passwd-file`. El perfil queda en la config del sistema: es lo que hace
  NetworkManager cuando uno se conecta desde una GUI.
- **El bluetooth de la máquina estaba apagado.** Medido: `bluetoothctl show`
  devuelve `Powered: no` y `scan on` falla con
  `SetDiscoveryFilter failed: org.bluez.Error.NotReady` /
  `Failed to start discovery: org.bluez.Error.NotReady`. El service lo trata
  como un resultado con error (el bluetooth sigue siendo del usuario); para
  escanear de verdad hay que encender el radio.
- **El estado del bluetooth no sale de `systemctl is-active bluetooth`**: ese
  servicio puede estar `inactive` con el adaptador presente. La página usa
  `bluetoothctl devices` (los dispositivos conocidos) y `bluetoothctl info
  <MAC>` (el estado real de uno), que es lo que el bluetooth responde de
  verdad.
- **El firewall se lee, no se ejecuta.** `ufw status` como usuario responde
  `ERROR: You need to be root` (medido): por eso el estado sale de
  `systemctl is-active ufw` (no pide root) y los tres verbos (`status`,
  `enable`, `disable`) **abren una terminal** con el comando de `ufw`. El
  panel nunca corre `ufw` ni `sudo`: el `kitty` que abre el service es el
  único proceso que se ejecuta, y la elevación ocurre **dentro** de la
  terminal del usuario.
- **La elevación de la terminal es `sudo`, no `run0`.** Medido: `run0 id -u`
  sin agente de autenticación responde `Failed to start transient service
  unit: Access denied` (16 s). La terminal **tiene TTY**, así que `sudo` es la
  vía que siempre funciona (el usuario autoriza con su contraseña); `run0`
  queda de respaldo para cuando hay agente de polkit. `kitty -e <cmd> <args…>`
  reparte los argumentos al comando (medido).
- **El `signal` no es un glyph de la casa.** El plan de la barra de señal usaba
  `signal`, que **no existe** en la fuente (`assets/fonts/tabler.json`): el
  host tiraba `missing glyph: signal`. Ahora la fila usa el glyph `wifi`
  (coloreado por señal) más el número. El mismo paso detectó que `store`
  tampoco existía y la tarjeta de la tienda quedó sin icono: se cambió por
  `apps`.
- **La fila de la lista de wifi recorta el lado derecho.** En la captura de
  1280x720 los botones `Conectar` quedan pegados al borde del panel (el
  `ui.scroll` reparte el ancho como en la lista de items de B3). La red y la
  señal se leen bien; el botón se ve entero en 1920x1080.
- **La captura en headless no prueba click real** (mismo límite que B1–B7):
  las capturas de las tres secciones se hacen por IPC
  (`nav {"page":"network","section":"…"}`).
- **La red real del usuario: solo lectura, salvo la forma del comando.** Las
  **lecturas** que se midieron sobre la red real son
  `nmcli … device wifi list`, `nmcli … device status`,
  `bluetoothctl devices`, `rfkill list` y `systemctl is-active ufw`: ninguna
  cambia nada. Para verificar la **forma real** de `nmcli connection up …
  passwd-file` hubo que **crear y activar un perfil de prueba**
  (`b3l0w-p2probe`, con un SSID que no existe): al activarlo, NetworkManager
  **desactivó la conexión activa** (`wlan0` pasó a `deactivating:
  b3l0w-p2probe`) y **`Fides` volvió solo** al expirar la activación; el
  perfil se borró y la red quedó como estaba (`wlan0:wifi:connected:Fides`).
  El **connect/disconnect** del plugin, en sí, se verificó contra el **stub**
  del arnés, no contra la red real.

## 016 — tienda y actualizaciones

- **Backend 015 en paralelo**: si `b3l0w settings catalog|update` no está
  mergeado todavía, el service recibe error del backend y publica
  `store.error.list` / `updates.error.action`; la UI muestra el estado de error
  con Reintentar y no se rompe. El shape de `update status` se pinta como filas
  clave/valor genéricas; el cambio de canal invoca `b3l0w settings update
  channel <canal>` (si 015 usa otro flag se ajusta `service.luau` en una línea).
- **El upgrade real no se ejecuta**: "Actualizar" manda `update-check` con
  `upgrade = true` y el service abre `kitty -e b3l0w update` (necesita sudo/TTY).
- **Instalar/Desinstalar sin sudo corre en el service** (timeout 30 s); si el
  ítem necesita sudo la UI ofrece "Abrir en terminal" y el service abre kitty
  con argv separado. Nunca se invoca `pacman`, `docker`, `sudo` ni `sh -c`.
- **Escape en el host**: el panel rutea picker → ventana → confirmación/página
  → panel en `screen.onKey`, pero según lo medido en B4b el host puede cerrar el
  panel con su acción Cancel antes de entregar Escape; las páginas ofrecen
  botones Volver/Cancelar propios como respaldo.
- **Click real en headless no verificable**: las capturas de la tienda y de la
  ventana de actualizaciones se hacen por IPC (`nav`), igual que B6/B7.

## B4c — picker de acciones

- **Flechas y Enter no llegan por `onKey`**: `capture_keys` (`plugin.toml:73-491`)
  no declara `ArrowUp`, `ArrowDown` ni `Return` porque el panel los necesita para
  el cursor de sus campos de texto (medido en B4b). El picker mueve el resaltado
  con los botones `↑`/`↓` y elige con **Enter en el buscador** (`onSubmit` del
  input). El ruteo de `onKey` para esas teclas está escrito y probado en el spec,
  pero con el manifest actual es código inalcanzable hasta que el host cambie.
- **El callback de `runAsync` tiene ~1 ms de CPU**: el parseo completo del help
  (2,1 ms medidos) revienta con *exceeded its CPU budget* (log del host,
  2026-12-14). Se resuelve con parseo por tramos en `update()`: 40 líneas por
  tick, intervalo 20 ms, ~6 ticks para las 219 líneas. Mientras tanto el picker
  dice «Leyendo las acciones…».
- **Las descripciones largas se truncan** al ancho de la fila, igual que en la
  lista de atajos: el host no dibuja elipsis y `maxLines = 1` corta el texto.
- **`ui.scroll` no recorta**: la lista de atajos ya se sale del panel por abajo
  (medido en `wayland-1`, captura del picker); el picker pone sus botones en la
  cabecera para que sigan visibles aunque la última fila quede fuera.
- **Deep link `nav { page = "keybinds", query = "..." }`**: abre el picker ya
  filtrado. Es lo que usa la captura por IPC: el click inyectado en headless no
  llega al compositor.

## B4b — captura de teclas

- **La lista de `capture_keys` es estática en el manifest.** El host entrega a
  `onKey` sólo el literal declarado en `plugin.toml`, así que una tecla que no
  esté en la lista (F13–F24, media keys, símbolos con modificador, `Shift+<letra>`)
  **no se puede capturar**: queda el input de texto. No hay forma de pedirle al
  host "todas las teclas" por panel en la API 56; `ui.pixelStream`/`onKeyEvent`
  no entregó pulsaciones en la medición de `wayland-1`.
- **Escape no llega al panel.** Con `capture_keys = ["Escape"]` el host lo
  consume antes: cierra el panel y `onKey` no lo recibe. La salida real de la
  captura es el botón **Cancelar**; el ruteo de Escape en `screen.onKey` queda
  vivo por si el host cambia de comportamiento.
- **El chord capturado se escribe en el campo, no se valida contra Umbriel.**
  `chord.luau` normaliza la forma (`Ctrl+Shift+t`) y rechaza vacío /
  sólo-modificadores / modificadores desconocidos, pero no comprueba que el
  chord exista en el compositor: un chord sintácticamente válido que Umbriel no
  mapee se guarda igual (misma familia que el resto de B4: valida el backend).
- **Los modificadores con un solo nombre están en la lista.** `Ctrl+Alt+Shift+t`
  y sus variantes están declaradas, pero el host no entrega la tecla si el par
  exacto (modificadores + tecla, en ese orden) no coincide con el manifest: el
  panel declara `Ctrl+Alt+Shift+a` etc. para las letras, no para los dígitos ni
  las teclas de función con tres modificadores.
- **Sin click real en headless.** La captura visual de B4b
  (`/tmp/b4b-capture.png`) prueba el render del botón `Capture` al lado del
  campo `Chord`; **no** se pudo capturar el estado armado: en `wayland-1`
  `ydotool mousemove --absolute` mueve el puntero pero el click no llega al
  panel (mismo síntoma que B1–B7, reproducido dos veces con capturas idénticas).
  Armar la captura, apretar la combinación y cancelar se verifican en el spec,
  que dispara los `onClick`/`onKey` del árbol renderizado.

## Límites de B6

- **El trial persiste solo si el backend tiene el subcomando `trial`.** El
  backend instalado hoy es **B0** (`backup list|restore` sí, `trial` no). Al
  cargar la VM, el service lo descubre con `b3l0w settings trial get`: si el
  comando falla, marca `S.trialSupported = false` y el trial queda **solo en
  memoria** del service, con un log que lo dice. **No** se lanza
  `trial set`/`trial clear` en cada escritura si el backend no los soporta (serían
  procesos que siempre fallan) y **no** se inventó otra ruta de persistencia.
  Con el backend B6 el mismo código persiste, borra y adopta el trial al
  arrancar.
- **El aviso sale una vez por VM.** El sondeo del arranque ya dice que el
  backend no soporta `trial`; las escrituras siguientes no repiten el log.
  Un trial abierto **antes** de que el sondeo termine espera (`S.trialPending`)
  en vez de escribirse a ciegas; si el sondeo dice que el backend sí lo
  soporta, se persiste ahí; si dice que no, se descarta.
- **El soporte se sondea al cargar la VM, no solo con `onEnable`.** Con el
  sondeo solo en `onEnable`, una service recargada sin `onEnable` creía que el
  backend soportaba `trial` y lanzaba un `trial set` doomed en cada escritura
  (bug encontrado en la captura de B6, corregido antes de entregar).
- **Sin `pre_backup`, el restore no se puede deshacer.** El `backup restore`
  del backend B0 devuelve `{ok, id, restored}` y **no** deja un backup del
  estado anterior. La UI muestra el `pre_backup` solo cuando el backend lo
  manda; con B0 no promete un undo que no existe. El backend B6 agrega
  `pre_backup` al mismo contrato: el plugin ya lo consume.
- **El trial necesita un valor previo publicado.** `previous` es el último
  valor **publicado** de esa raíz o mapa (`S.structPrev[root]`, `S.kbKeybinds`,
  `S.kbGlobal`). Una raíz que el service nunca leyó no abre trial: no se puede
  volver a un valor que no se conoce. En la UI esto es invisible (la raíz se
  lee antes de editarla) pero es la regla real.
- **El trial del service vive 15 s, no 15 s de reloj de pared.** El tick es de
  1 s (`setUpdateInterval(1000)`) y el vencimiento se compara con
  `noctalia.nowMs()`. Si la VM del host se congela, el vencimiento se corre.
- **El banner del trial vive en el shell, no en una página.** Se ve en
  Estructuras, Atajos y Backups. En la página de Umbriel y en la home **no**
  sale, aunque haya un trial vivo: esas páginas no editan lo que el trial
  protects. Es una decisión de alcance, no un olvido.
- **El restore relee el snapshot, los atajos y los presets**, pero la página de
  estructuras se relee cuando el usuario vuelve a abrir la raíz: el service no
  fuerza la relectura de una raíz que el panel no está mostrando.
- **Sin captura real del click.** El click en headless no se verificó (mismo
  límite que B1–B5): la captura de B6 muestra el panel dibujado, no un click
  real sobre `Keep`/`Go back`/`Restore`.

## Cerrados (B5c)

- **Dos filas de acciones con espacios distintos.** La fila `Apply`/`Save
  current` de Presets se armaba a mano (`ui.row` con `gap = tokens.space.sm`) y
  quedaba distinta de las otras páginas; la confirmación de aplicar/borrar tenía
  otro `gap` más. Ahora las dos son `C.kit.toolbar` (`gap.row`) + `ui.spacer` +
  `C.kit.actions` (`gap.inline`), la misma primitiva en todas las páginas.
- **Once `gap = 1/2` numéricos en páginas.** `umbriel/page.luau` (2),
  `umbriel/structure_page.luau` (3), `umbriel/keybinds_page.luau` (5) y
  `presets_page.luau` (1) fijaban el spacing a mano: dos stacks equivalentes
  quedaban a 1 px y a 2 px según la página. Pasan a `tokens.space.hairline`/`xxs`
  (mismos píxeles, ahora nombrados) y `check_spacing.py` corre en
  `tests/run.sh`, así un número nuevo falla el build.
- **La home escapaba de la escala.** `ui.homeCard` tenía un `gap = 2` literal en
  el stack de texto (el design system puede tener números, pero no uno que no
  esté en `tokens.space`); ahora usa `tokens.space.xxs`.

### Límite de B5c

- `check_spacing.py` recorre `settings/lib/` (páginas y controladores). Los
  entries (`float.luau`, `panel.luau`, `widget.luau`) no se escanean: hoy no
  pasan spacing. El design system (`tokens.luau`, `layout.luau`, `ui.luau`) queda
  excluido a propósito: es el único lugar con números.

## Cerrados (B3c)

- **`coerce` no aplicaba `min`/`max` del schema.** Un `output.scale=99` pasaba al
  backend, Umbriel lo clampeaba recién al cargar (`scale = 99 out of range,
  clamped to 4`) y el formulario mostraba un valor que no estaba en efecto.
  Ahora `structures.coerce` clampea `int`/`float` (el `int` a entero aunque el
  borde no lo sea, también el número ya tipado de un slider), rechaza `inf`,
  `-inf` y `nan`, y la página escribe y muestra el valor clampeado.
- **`coerce` no validaba `values` de un enum.** Cualquier texto se escribía y
  `umbriel config validate` marcaba la config inválida. Ahora un valor fuera de
  `field.values` es `nil, false` y el panel muestra el error de campo sin llamar
  al backend; un enum sin `values` sigue libre.
- **El banner del trial usaba `theme.alpha("warn", 0.4)`.** `warn` es un tono, no
  un rol: el host tiraba `alpha suffix requires a color role, got 'warn'` una vez
  por tick y no dibujaba el borde. El rol (`tertiary`) vive en
  `theme.warnRole()` y el banner usa `theme.alpha(theme.warnRole(), 0.4)`; `warn`
  y `tertiary` no se repiten en las vistas ni en los módulos.
- **`structures.luau` definía `base` dos veces.** Quedaba un global en la VM
  compartida del plugin (nombre genérico, colisión latente). Ahora hay una sola
  definición, `local`, arriba del módulo; un check fija que el módulo no filtra
  globals (`type(base) == "nil"`).
- **Volver a Umbriel con un borrador sucio no preguntaba.** `st:back` salía del
  editor sin mirar `dirty` y el borrador se perdía en silencio. `onBack`, el
  close del panel (`st:close`) y un `nav {page="home"}` con cambios pasan por el
  mismo pedido de descarte de B3b (`Descartar` navega, `Cancelar` conserva el
  borrador y no navega).

## Cerrados (B3b)

- **Borrar el último item de un array mandaba `{}` y el backend lo rechazaba.**
  Ahora `service.luau` encodea según la forma de la raíz: `[]` para un `array`
  vacío y `{}` para un `map` vacío (`encodeStructure`). Verificado con
  `umbriel config validate` sobre un archivo temporal: `window_rule = []` valida
  y `window_rule = {}` no (`expected [[window_rule]] array of tables`).
- **Cambiar de raíz o de ítem descartaba el borrador.** Con `Cambios sin
  guardar`, el cambio abre el pedido de descarte (`st:discard-view` con
  `Descartar`/`Cancelar`); no navega hasta confirmar y `Cancelar` conserva el
  borrador y el aviso.
- **El header decía `1 items`.** `countOne`/`count` eligen singular y plural.
- **Un evento IPC sin payload (`noctalia msg plugin … all trial-keep`) llegaba
  como cadena vacía y se descartaba.** `onIpc` lo trata como `{}`; verificado
  con `trial-keep`/`trial-revert` reales en `wayland-1`.

## Abiertos

### El remoto afirmaba que el binario no honra `B3L0W_SETTINGS_UMBRIEL_DIR`; sí lo honra

Medido el 2026-12-13 con `b3l0w` del harness: `get`, `set` y `snapshot` leen y
escriben bajo `$B3L0W_SETTINGS_UMBRIEL_DIR`; `set` responde
`file: <tmp>/b3l0w/general.toml` con `backup: <stamp>` y sin la variable
`get window_rule` responde `clave desconocida o sin valor`. El reporte de B3b
que afirmaba lo contrario **era un falso bloqueo**: la variable sí se honra y el
service escribe ahí dentro de la sesión de prueba. Reprobado por B3c sobre una
copia temporal (`b3c-probe.*`): el `general.toml` de la copia queda con
`scale = 99`, `~/.config/umbriel/config.toml` mantiene su md5 y
`umbriel config validate -c` avisa `scale = 99 out of range, clamped to 4` — por
eso el clamp tiene que hacerlo el panel (`coerce`), que es lo que hace B3c.

### Las plantillas de array no se editan como escalar

El snapshot publica las plantillas del schema (`window_rule[]`,
`layer_rule[]`, `scratchpad[]`, `workspace[]`, `input.device[]`, …) como
escalares con `value = null`. La página de B2 las muestra con un badge
`plantilla` y un botón **Abrir** que entra al editor de estructuras (B3a); el
`set` de la clave-plantilla sigue rechazado (`isTemplate`) porque el writer
crearía la tabla literal `["window_rule[]"]` en `b3l0w/general.toml`
(reproducido en una copia temporal). El editor escribe la raíz completa
(`window_rule`, no `window_rule[]`).

### Sin reordenar items

Los arrays se listan en el orden del índice y no hay drag/ordenar en este
bloque. Para cambiar el orden hay que editar el TOML por fuera del panel (el
editor respeta el orden que lee y conserva el resto del archivo).

### El renombre de clave de un mapa colisiona con error, no con merge

Renombrar `eDP-1` a una clave que ya existe falla con el mensaje del editor y no
escribe; no hay merge ni sufijo automático.

### La captura en headless no prueba click real

En la sesión `wayland-1` (headless, layer-shell, output escalado) `ydotool`
mueve el puntero pero el click no llegó al panel: ni las tarjetas ni los botones
reaccionaron. La captura sí prueba el render; la navegación y el editado están
cubiertos por los specs, que disparan los `onClick`/`onSubmit`/`onChange` del
árbol renderizado. Repetir con mouse real antes de dar la UI por cerrada al
100%.

### El trial de outputs vive en memoria del service

El `Go back` y el auto-revert de los 15 s los ejecuta la VM del service
(`S.trial`). Si el service se reinicia durante la ventana —`disable`/`enable`,
caída de la sesión o `config-reload` del plugin— el valor escrito **queda como se
guardó**: no hay archivo de trial. Es una limitación aceptada en B3b; la
persistencia del trial es B6. El panel sí muestra el banner segundo a segundo
mientras la VM vive.

### La lista de items no ocupa el alto del scroll

En la captura de `wayland-1` la columna de items dibuja `Agregar`, la lista y
`Borrar` pegados arriba: el `ui.scroll` con `height` numérico
(`layout.structureListH()`) colapsa al alto del contenido y el botón `Borrar`
queda debajo de la última fila en vez de al pie de la columna. No rompe ninguna
acción (los specs disparan los mismos `onClick`) y es previo a B3b; queda para el
bloque de UX que revise el layout del editor.

### `b3l0w plugins build --check` cae al registry por defecto (CLI 0.5.1)

El parser de flags del CLI instalado trata `--check` como flag con valor: en
`b3l0w plugins build --check --registry <ruta>` consume `--registry` como valor
y `<ruta>` queda libre, así que el build corre sobre
`~/Documents/Github/Plugins/b3l0w-plugins` (10 plugins) en vez del worktree y
**escribe** ese catálogo. Reproducido dos veces; el `git checkout -- catalog.toml`
del repo ajeno ya se hizo.

Mitigación: usar `b3l0w plugins build --registry "$PWD"` (idempotente; dos
corridas seguidas dan el mismo md5) y no confiar en `--check` hasta que el CLI
lo arregle. El gate de catálogo de este bloque es ese build idempotente.

### El input de texto no tiene submit al perder foco

La API 56 declara `onChange` y `onSubmit` en `ui.input`, pero no `onBlur`. Los
`set` de `enum`/`string`/`color`/`int_or_string` (y de los numéricos sin rango)
salen con **Enter**; al cerrar el campo sin Enter el valor no se escribe. El
resto de los controles sí cumple el contrato (toggle en `onChange`, slider en
`onDragEnd`).

### La lista se pagina en vez de scrollear

Dentro de un `ui.scroll`, el host no reparte el ancho entre los hijos y las
columnas fijas de la fila (clave, badge, control, reset) se clipan: con controles
la fila queda a medias. La página usa una lista paginada de 13 filas con
`‹ n / m ›`; se pierde el scroll continuo, no la función. Probado también con
`ui.scroll` + columna interna y con `flexGrow`: ninguno dio columnas alineadas.

### La búsqueda pedida por IPC no se pinta en el campo

`ui.input` es no controlado: el buffer lo posee el host. Si la búsqueda llega por
`nav` (IPC), el filtro se aplica pero el campo sigue vacío hasta el próximo
remount; escribiendo a mano no pasa.

### El slider muestra el valor del snapshot, no el del arrastre

Durante el arrastre el `onChange` guarda el borrador y no dispara render (un
repintado por tick rearma 90 filas). El número de al lado se actualiza cuando
vuelve el snapshot después del `set`, no en vivo.

## B4 — atajos agregados

### Cambiar de fila descarta el formulario a medio tipear

`onSelect` reemplaza el borrador con la fila elegida y limpia `dirty`: lo
tipeado en el formulario se pierde (el mapa no se toca, así que no hay escritura
parcial). A diferencia de B3 no hay pedido de confirmación; queda para B4b junto
con el picker.

### El chord se tipea a mano

B4 no captura teclas ni valida el chord contra el parser de Umbriel: un typo
(`Mod+Shif+T`) entra en el mapa y lo rechaza el compositor al recargar. El
`set` sólo falla si el backend valida el mapa; si acepta el archivo con un chord
inválido, el error aparece recién en `umbriel config validate -c`.

**Cerrado en B4b** para las teclas declaradas en `capture_keys`: el botón
`Capturar` arma la espera y `chord.luau` normaliza el chord. Sigue abierto para
las teclas fuera de esa lista (ver la sección de B4b arriba).

### Una app con valor no-tabla no se lista

`global_shortcuts.<app>` que no es tabla (forma vieja o a mano) se preserva en
`opaque` y no aparece en la lista, así que no se puede editar desde el panel.
Lo mismo con un `keybinds.<chord>` que no sea string ni tabla.

### El `get` del mapa depende del directorio de Umbriel

Si el entorno del daemon trae `B3L0W_SETTINGS_UMBRIEL_DIR` apuntando a un
directorio sin `keybinds`, `get keybinds` responde `clave desconocida o sin
valor` y la página aparece vacía aunque `~/.config/umbriel/config.toml` tenga
atajos. En la sesión real (sin esa variable) el backend devuelve el mapa del
archivo. Verificado en los dos casos.

### Sin clics reales en la sesión aislada

La navegación y la captura se hicieron por IPC (`nav`) y el guardado se
verificó por el mismo camino del panel (`save-keybinds` → service → backend →
archivo `/tmp/kbt2/b3l0w/keybinds.toml` → relectura en pantalla). Un clic real
sobre `Guardar` en el formulario no se inyectó (misma limitación que B1); el
camino está cubierto por `keybinds_page_spec.luau`.

## Límites a propósito

- `panel.luau` no está declarado en el manifest (el entry montado es
  `float.luau`); existe como gemelo del mismo shell para un futuro modo adjunto.
- El panel no escribe nada: el único escritor es el service, y el service solo
  llama a `b3l0w settings umbriel {schema,snapshot,get,set}` con argv separado.
- `noctalia msg config-set` no se usa: los ajustes de Noctalia son del Settings
  nativo (B5 y presets lo retoman).
- El selector de tema de la sesión de prueba se cambió por IPC
  (`config-set theme.mode 'light'`); no hay control de tema en el panel.
- El contrato del plan listaba `domain` y `search` como acciones del service; se
  implementaron como estado de vista local del panel porque no necesitan backend
  (un round-trip por tecla no agrega nada y el service no debe recibir UI state).
  Las acciones reales del service son
  `open|refresh|schema|set|reset|nav|structure|save-structure|delete-item|trial-keep|trial-revert`,
  espejadas en `keys.actions`.

## B5 — presets (2026-12-13)

- **El callback de un comando no aguanta el diff de un state real.** El service
  calculaba el diff (parsear 715 líneas de TOML + aplanar ~1.300 hojas del
  export + recorrer 446 claves) dentro del callback de
  `settings noctalia export --json`. El host cortaba el callback con
  `script callback 'async command callback' exceeded its CPU budget`: sin
  excepción visible, la página quedaba con el detalle cargado y `CHANGES` en
  "Pick a preset" para siempre. Fix: el callback sólo decodifica y guarda el
  documento (`S.prPending`), deja el intervalo en 250 ms y el diff se calcula
  en el tick de `update()`, que tiene su propio presupuesto. Además el aplanado
  y el diff tienen caminos rápidos (escalares sin comillas ni espacios,
  `trim` con early-out) y el tope de 200 filas.
- **`string.find` con `plain = true` y un patrón escapado no matchea.** El
  camino rápido de `compact` usaba `find(text, "%[", 1, true)`: con `plain`
  el `%` es literal y la rama de arrays nunca corría (las listas quedaban con
  corchetes y comillas y el diff marcaba cambios falsos). Es
  `find(text, "[", 1, true)` o un patrón sin `plain`.
- **La regla de secretos no se puede escribir como regex.** Lua/Luau no tiene
  alternancia (`(^|[_.-])(secret|…)($|[_.-])` no matchea nunca; el primer
  intento de `isSecret` devolvía `false` siempre y los valores sensibles
  viajaban crudos al estado). Se resuelve con un set de segmentos y un
  recorrido de `gmatch`.
- **El preset shipped no vive en el plugin.** `b3l0w settings preset list`
  lee `Paths.ShippedPresets` (`<state_dir>/presets`), así que el archivo del
  plugin no aparece hasta que el service lo copia. Si `pluginDir()` o el
  `state_dir` del doctor no están disponibles, la página muestra
  `presets.error.shipped` y sigue listando los del usuario: no se inventa una
  ruta.
- Sin resolver en este bloque: el click real en headless sigue sin verificarse
  (mismo límite que B1-B4), y el `state_dir` que usa la sesión de prueba es el
  que hereda el daemon (por eso las capturas se hacen con `B3L0W_SETTINGS_*`
  apuntando a una copia temporal).
- **Las filas del diff se recortan antes del borde.** En la captura de
  `wayland-1` el `ui.scroll` del diff clipea sus filas a ~250 px aunque el nodo
  declara `width = presetsDetailW()` (766): los valores largos se cortan a media
  palabra. El valor completo viaja en el `tooltip` de la fila, así que no se
  pierde información. Misma familia que el picker y la altura de la lista que
  quedaron para B3d; no se toca en B5.
- **Tooltip fantasma en la captura headless.** El puntero del compositor
  headless queda sobre la primera fila de la lista y `grim` captura su tooltip
  (`b3low · shipped`). Es artefacto de la sesión de prueba, no del panel.

## B7 — auditoría final (tester, contexto cero)

### ALTO — `global_shortcuts` se escribe en `general.toml` y puede quedar tapado por `keybinds.toml`

El service escribe el mapa entero con la clave raíz `global_shortcuts`
(`settings/service.luau:195`, la acción `save-global-shortcuts` →
`writeKeybindMap("global_shortcuts", …)`, que arma
`umbriel set global_shortcuts <json>` en `settings/service.luau:860-881`). El
backend mapea prefijos a archivo de dominio
(`Cli/branches/settings-b6/internal/plugins/settings/umbriel.go:176-202`)
y la regla es `{"global_shortcuts.", "keybinds.toml"}`: con punto final, así
que sólo las claves **hijas** (`global_shortcuts.kitty`) caen en
`keybinds.toml`; la clave raíz cae en `general.toml` (regla "resto"). El
propio README del backend (`…/internal/plugins/settings/README.md:78`) anuncia
`keybinds, global_shortcuts. → b3l0w/keybinds.toml`, que no es lo que pasa con
la raíz.

Reproducido en un sandbox temporal (copia de `~/.config/umbriel`):

```text
set global_shortcuts '{"kitty":{"terminal":"Mod+Shift+Return"}}'
→ {"ok":true,"key":"global_shortcuts","file":"<tmp>/b3l0w/general.toml"}

grep -A1 include.optional <tmp>/config.toml
→ files = […, "b3l0w/general.toml", "b3l0w/keybinds.toml"]
```

Como el include es *último gana* y el orden de los includes lo determina el
**orden de escritura**, el mapa guardado por el panel puede quedar invisible:
agregando a mano `[global_shortcuts.foot]` en `b3l0w/keybinds.toml` (un archivo
que el usuario puede tener, y que el backend documenta como el destino de los
global shortcuts), la lectura efectiva pasa a devolver **sólo** `foot` y el atajo
que el panel acababa de guardar desaparece de la vista:

```text
get global_shortcuts  → {"value":{"foot":{"terminal":"Mod+Alt+F"}}, …}
```

Es decir: el panel escribe, el backend responde `ok`, y el valor guardado no
es el que queda en efecto. Dos arreglos posibles: (a) en el backend, agregar la
raíz `global_shortcuts` a la regla de `keybinds.toml` (y al README); (b) en el
plugin, escribir cada clave hija (`global_shortcuts.<id>`) en vez de la raíz.
El defecto está en el backend; el plugin es quien lo dispara.

### MEDIO — El diff de presets muestra los floats con la precisión cruda

`settings/lib/umbriel/presets.luau:157-164` (`M.short`) convierte el valor con
`tostring` sin recortar decimales, mientras la página de Umbriel (B2) sí
recorta los floats. En la captura de 1280x720 (`/tmp/b7audit-pr.png`) el diff
muestra `bar.barcapsule_thickness 0.75999999046325684` y
`dock.background_opacity 0.87999999523162842`. Ruido visual en una columna que
compara valores; el valor real viaja en el tooltip de la fila.

### MEDIO — La sección "Estado" del README quedó en B4

`settings/README.md:443-451` sigue diciendo que B4 "está implementado sobre
`plugin/settings-b4`" y que quedan pendientes "presets (B5) y trial general
(B6)". Los dos bloques existen y están mergeados (página de presets y trial
general, con sus specs). El lector que llegue por el README conclude que el
plugin no tiene presets ni trial.

### BAJO — El bloque "Verificación" del README anuncia la suite de B5c

`settings/README.md:425` documenta `bash settings/tests/run.sh  # 11 chunks
verdes: 1569 checks, spacing 0`. La suite real es de **14 chunks y 1732 checks**
(medido: `SUITE: 1732 ok, 0 fallas`). Drift de documentación, no del código.

### BAJO — El README cuenta mal los módulos de `lib/umbriel/`

`settings/README.md:343` dice "Los **cinco** módulos de `lib/umbriel/` no
requieren nada". En el árbol hay nueve archivos en `lib/umbriel/` y **los
nueve** están sin `require` (comprobado archivo por archivo): seis puros
(`schema`, `controls`, `structures`, `keybinds`, `presets`, `backups`) y tres
páginas que también reciben todo por el contexto `C` (`page`,
`structure_page`, `keybinds_page`).

### BAJO — La lista de backups se dibuja debajo del pie del panel

En 1280x720 las últimas filas de la lista de backups quedan **encima** del pie
(`v0.1.0 · b3l0w settings`): `/tmp/b7audit-bk.png` y el recorte del borde
inferior izquierdo muestran `20261213-225826` dibujado sobre el texto del pie.
La lista es un `ui.scroll` con `height = layout.backupsListH()`
(`settings/lib/backups_page.luau`, `settings/lib/layout.luau:182-184`) y el
host no recorta el alto: la columna se pasa del área del cuerpo. **Es
preexistente**, no lo introdujo el fix de B7: la captura de referencia
`/tmp/b7-1280-backups.png` del bloque anterior muestra el mismo solapamiento.
Misma familia que el límite ya anotado de "la lista de items no ocupa el alto
del scroll".

### BAJO — El panel no maneja el teclado

**Actualizado en B4b**: el panel ya declara `capture_keys` y cablea `onKey`
(`float.luau`, `panel.luau` → `screen.onKey`) para la captura de chords. Lo que
sigue sin existir es navegación general por teclado (tab/flechas entre
controles) y un `Escape` propio garantizado: el host consume Escape antes de
entregarlo (medido en B4b), así que el cierre por teclado es del host, no del
plugin.

### Límite de procedimiento — El daemon de la sesión de prueba no trae los overrides del sandbox

El service es el único escritor y escribe con el backend; el backend resuelve
sus rutas con `B3L0W_SETTINGS_HOME`, `B3L0W_SETTINGS_UMBRIEL_DIR`,
`B3L0W_SETTINGS_NOCTALIA_STATE` y `B3L0W_SETTINGS_PRESETS_DIR`
(`Cli/branches/settings-b6/internal/plugins/settings/backend.go:89-116`). El
daemon de `wayland-1` que levanta el helper **no hereda esas variables**
(comprobado en `/proc/<pid>/environ` del proceso `noctalia` de la sesión: sólo
`HOME`, `XDG_*`, `WAYLAND_DISPLAY` y `UMBRIEL_SOCKET`). Consecuencia: si se
envía `save-structure`, `save-keybinds`, `preset-apply`, `preset-save` o
`backup-restore` por IPC contra esa sesión **sin** arrancar el daemon con esas
variables, la escritura cae en `~/.config/umbriel/`,
`~/.local/state/noctalia/settings.toml` y `~/.local/state/b3l0w/settings/` del
usuario real. El plugin no decide esto (el backend sí), pero el procedimiento
de prueba tiene que arrancar la sesión con los overrides; la prueba de B7 lo
hizo así y verificó que la config real quedó intacta (md5 igual antes y
después).

## B3d — límites medidos del picker de `match`

- **`b3l0w list --json` no existe (CLI 0.5.1).** Medido: `b3l0w list --json`
  sale con exit 0 pero imprime la **tabla humana** y no falla por el flag; parsear
  esa tabla está prohibido por el encargo. Por eso el grupo "Del catálogo" queda
  en el modelo (`matches.collect` acepta `catalog`) pero el service **no lo
  alimenta**: hoy las fuentes reales son la config y el compositor. Cuando el CLI
  tenga `--json` se agrega una lectura más en `loadMatches`.
- **`umbriel windows --json` no trae `class`.** Campos medidos de una ventana:
  `app_id`, `title`, `id`, `pid`, `workspace`, `output`, geometría y flags.
  `match.class` se puede elegir de la config (reglas existentes) pero no de las
  ventanas vivas.
- **`umbriel layers --json` trae `namespace`** (no `app_id`): las capas solo
  alimentan `match.namespace`. El `detail` de la fila es la capa (`overlay`,
  `background`, …).
- **Solo reglas escritas dan coincidencias.** Con `window_rule` vacío la lista
  arranca sin el grupo "En tu config"; el picker no inventa valores y el input
  sigue siendo el camino.
- **Click inyectado en headless no verificado.** `ydotool mousemove` funciona,
  pero `ydotool click 1` devuelve `1 111` y no mueve la página del formulario, así
  que la captura del picker **abierto** quedó pendiente: la verificación visual
  es la de la página de estructuras (`/tmp/b3d-structure.png`), con el plugin
  cargado desde este worktree, y la del picker abierto la cubren los 142 checks
  del arnés (sección 15), que dibujan `pickerView` con la lista sembrada.
- **El picker reemplaza la columna del formulario.** No se dibuja encima: con el
  picker abierto el nombre del item (raíces mapa) tampoco se ve hasta cerrarlo.

## P7 — Tailscale y Sunshine (2026-12-14)

- **`tailscale up/down` pide root en este equipo (medido).** `tailscale status
  --json` funciona como usuario (`BackendState = Running`, 1.106.5,
  `TailscaleIPs`/`Self`/`Peer`) y `tailscale debug prefs` también, pero las
  prefs **no traen `OperatorUser`** y el socket `/run/tailscale/tailscaled.sock`
  es `srw-rw-rw- root:root`; la API local de tailscaled exige root u operador
  para las escrituras. No se ejecutó `tailscale up/down` contra la red real
  (para no cambiar el estado); el service llama al comando, detecta el error de
  permisos con `tailscale_model.rootRequired` y publica `rootRequired = true`,
  y la página ofrece **Abrir en terminal** (`kitty -e tailscale up|down`, sin
  `sudo` desde el panel). Si el usuario configura `--operator`, el mismo botón
  Conectar/Desconectar funciona directo sin cambios.
- **Login por terminal.** Con `AuthURL` no vacía o `BackendState = NeedsLogin`
  la página no intenta `tailscale up` directo (podría quedar esperando el
  login hasta el timeout de 15 s): muestra el aviso y el botón que abre
  `tailscale up` en kitty.
- **`tailscale status --json` puede salir con código ≠ 0** (p. ej. `Stopped`) y
  aun traer JSON válido: el service decodifica el stdout y acepta el resultado
  si tiene `BackendState`; si el decode falla o no hay JSON publica error en
  vez de un estado inventado.
- **Sunshine no expone las credenciales y el plugin no las toca.** El service
  solo lee `~/.config/sunshine/sunshine.conf` y `~/.config/sunshine/apps.json`
  (vía `HOME` de `noctalia.getenv`); el spec siembra un archivo `credentials`
  falso y el check de `run.sh` prohíbe la palabra `credentials` en
  `service.luau`. La página muestra config y apps en solo lectura.
- **`sunshine --version` mezcla logs en stdout/stderr** (medido: líneas
  `[...] [info] ...`, `config: ...` y la real `[...]: Info: Sunshine version:
  2026.1127.15710 commit: ...`). El modelo parsea `Sunshine version: <token>`;
  si el formato cambia, se toca solo `sunshine_model.parseVersion`.
- **El estado del servicio Sunshine se lee aunque `systemctl is-active` salga
  con código 3** (`inactive`): el service parsea el stdout sin exigir exit 0.
- **Iniciar/detener Sunshine es seguro como usuario (medido parcialmente).**
  `systemd --user` está activo y `systemctl --user is-active sunshine`
  responde `active`; la unidad es de usuario (no pide root). En las pruebas se
  usaron mocks (`reply_run`) y **no** se ejecutó start/stop contra el servicio
  real. El argv está validado: solo `systemctl --user
  is-active|start|stop sunshine|tailscaled`; cualquier otra forma se rechaza.
- **El manager web abre por `xdg-open` con URL fija.** `sunshine-open` corre
  `xdg-open http://localhost:47990` (allowlist `xdg-open`, URL validada por
  `allowedUrl`); en las pruebas se mockeó, no se abrió el navegador real.
- **Click real en headless no verificado** (mismo límite que B1–P3): las
  capturas de las dos páginas se hicieron por IPC (`nav`) con el plugin cargado
  desde `branches/settings-p7`; cubren el render real con Tailscale/Sunshine
  del equipo. La interacción (Conectar/Desconectar, Iniciar/Detener, terminal,
  Escape) la cubren los specs disparando los callbacks del árbol.
- **La sesión de prueba `wayland-1` guarda las fuentes de plugins en el state**
  (`/tmp/noc-test/state/noctalia/settings.toml`): apuntar el `config.toml` a
  este worktree no alcanza si el state todavía lista la rama vieja; se
  reemplazó `branches/settings-p3` por `branches/settings-p7` en el state de
  la sesión aislada y quedó registrado
  `loaded plugin 'b3l0w/settings' ... from .../branches/settings-p7/settings`.

## P8d-1 — Tailscale y Sunshine (2026-12-15)

- **`tailscale set` pide root sin operator (medido en P7/P8d).** `tailscale get`
  trae `operator` vacío y `tailscale set --help` confirma la sintaxis
  `--flag=valor`; el service arma una bandera por llamada, valida contra la
  whitelist pura y, si el error es de permisos, publica `rootRequired = true` sin
  reintentar. El panel **no ejecuta sudo**: la tarjeta operator muestra el
  comando copiable `sudo tailscale set --operator=$USER` y el botón de terminal
  corre `kitty --hold -e {sudo|run0} tailscale set --operator=<usuario>` (mismo
  patrón y mismo límite que `firewallTerminal` de P2: el usuario escribe su
  contraseña en la terminal). No se ejecutó el desbloqueo real durante el
  bloque; los tests cubren el argv y el camino `rootRequired`.
- **`tailscale get` es una tabla humana de 2 columnas.** El parser corta por el
  primer espacio en bloque (nombre `%S+`, valor resto con trim) y salta la
  cabecera `NAME`; `advertise-routes` y demás vacíos quedan en `""`. Si una
  versión futura cambia el formato, `parsePrefs` es el único punto a tocar.
- **`netcheck --format json` no trae `NearestDERP` (medido).** Trae
  `PreferredDERP` numérico y latencias por región; el nombre legible
  (`Nearest DERP: Miami (mia 70.7ms)`) sólo está en la salida humana. El service
  corre ambas variantes (10 s cada una) y `parseNetcheck` usa el humano como
  respaldo; si falta, cae a `DERP <n>`. `netcheck` tarda ~5 s: el botón no
  bloquea el panel porque el service publica `loading` hasta terminar.
- **`editConf` normaliza comillas.** Un valor con espacios (`sunshine_name`)
  se escribe entre comillas dobles; los simples (`wlr`, `eDP-1`, `47989`) van
  desnudos. Un comentario al final de la línea original se conserva. Las claves
  prohibidas (`credentials_file`, `pkey`, `cert`, `file_state`, `log_path`) no
  están en `CONF_SCHEMA` y `editConf` devuelve el texto intacto si se intentan.
- **`noctalia.writeFile` no es atómico.** Para `sunshine.conf` se escribe
  `sunshine.conf.tmp` y se renombra con `noctalia.renameFile` (API 56); el
  backup previo va a `~/.local/state/b3l0w/settings/backups/sunshine.conf.<ts>`
  (con `mkdirAll`). Si el restart falla, se reescribe el contenido original con
  el mismo mecanismo y se reintenta el restart. Los tests usan el `host_stub`
  (que ahora implementa `mkdirAll`/`renameFile` y `failWrites`) y no tocaron el
  `sunshine.conf` real.
- **`sunshine.conf` y `apps.json` siguen separados de las credenciales.** El
  service no nombra `credentials/` ni `sunshine_state.json`; el gate de
  `tests/run.sh` sigue prohibiendo la palabra `credentials` en `service.luau`.
- **URL del manager corregida a `https://localhost:47990`.** Medido en P8d:
  `curl -sk https://localhost:47990/` devuelve 401 (TLS self-signed). La página
  avisa del certificado y de que el pairing se hace en el manager, no en el
  panel.
- **`ui.select` del host es 0-based (medido en captura).** Con
  `selectedIndex = 1` (1-based, como lo asume `umbriel/controls.luau`) el host
  pintaba la **segunda** opción: `capture` mostraba `kwin` y `encoder` `nvenc`
  con el conf real en `wlr`/`vaapi`. Las páginas de P8d-1 pasan
  `selectedIndex = indice - 1` y resuelven el `onChange` por el `text` (label)
  antes que por el índice; capturas nuevas muestran `wlr`/`vaapi`. Si se toca
  `controls.luau` de Umbriel, revisar el mismo off-by-one.
- **Claves ausentes del conf muestran su default documentado.** Para selects
  (`origin_web_ui_allowed` → `lan`, `address_family` → `ipv4`,
  `min_log_level` → `info`) `CONF_SCHEMA.default` fija lo que se ve cuando el
  archivo no trae la clave; antes el select caía en la primera opción (`pc`,
  que es más restrictiva que el default real `lan`).
- **Click real en headless sigue sin verificarse** (mismo límite que P7). Las
  capturas de `wayland-1` se hicieron por IPC (`nav`) con el plugin cargado
  desde `branches/settings-p8d1`: `/tmp/p8d1-tailscale.png` y
  `/tmp/p8d1-sunshine.png` (1280x720). Se revisaron con visión: Tailscale con
  estado real (`Connected`, `1.106.5`, DNSName/MagicDNS, IPs con copiar,
  `Key expiry 2027-03-15`, tarjeta operator con comando y botón completo,
  toggles `Accept DNS`/`Accept routes`/`Advertise as exit node`), Sunshine
  (`Active`, versión, Stop/Restart, selects `wlr`/`vaapi`/`lan`/`ipv4`,
  inputs `eDP-1`/`parrallel-cachyos`). El click real sobre toggles/botones lo
  cubren los specs del árbol.

## P8f — fixes de la revisión y glyphs (2026-12-15)

- **Sin captura en `wayland-1` en este bloque.** No se levantó la sesión
  aislada para no chocar con los otros worktrees; H-01 (labels), H-02/M
  (Estado/Doctor), H-03 (tienda error), H-04 (pagers) y glyphs se verifican con
  `settings/tests/run.sh` (5315 checks) y los gates. Queda pendiente la captura
  visual cuando la sesión esté libre.
- **Gate de glyphs depende de la fuente del host.** Si
  `/usr/share/noctalia/assets/fonts/tabler.json` no existe, el gate imprime
  `AVISO` y no falla (otro host puede traer otra fuente). En este equipo
  (5958 glyphs) `store`, `refresh-cw`, `undo-2` y `close` no existían y se
  reemplazaron por `apps`, `refresh`, `arrow-back-up` y `x`; `circle-alert`
  tampoco está en la fuente y el tono warn de Doctor usa `alert-triangle`.
- **Pager de pickers sigue al resaltado.** El estado de los pickers guarda un
  índice (no una página): los botones del paginador mueven el índice al primer
  elemento de la página destino y la página visible se deriva del índice. Las
  flechas/Enter siguen funcionando y todas las filas son alcanzables; si en el
  futuro se quiere recordar una página distinta de la del resaltado, hay que
  agregar `listPage` al estado del picker.
- **`statusRows` conserva el fallback de escalares viejos.** Un payload sin
  `base`/`plugins` sigue mostrando sus escalares top-level como antes (el test
  legacy de `store_spec` lo cubre); las filas nuevas usan claves i18n
  `updates.status.*`, `updates.common.*`.
- **Error de tienda: doble guardia.** El service ahora publica
  `status="error"` cuando falla `catalog`; `store_page` además muestra la vista
  de error si recibe un payload viejo con `status="ready"`, mensaje de error y
  lista vacía. Un error de mutación sigue mostrando el chip de error en la
  cabecera con la lista existente (no se convierte en vista de error).


## P8g — fixes MEDIO de la revisión (2026-12-15)

- **Sin captura en `wayland-1` en este bloque.** La sesión aislada quedó fuera
  del presupuesto (se priorizó cerrar los 10 frentes con tests y gates); los
  cambios visuales (tarjeta de contraseña con Conectar, chips de submapa `+N`,
  pagers de red/audio/tailscale/sunshine) se verifican por árbol renderizado en
  los specs. Queda pendiente capturar red/audio cuando la sesión esté libre.
- **`release` con argumentos.** El flag `release` ahora es un `ui.select` con
  las acciones del inventario (`umbriel msg --help` + fallback del picker). Las
  acciones que necesitan argumentos (p. ej. `spawn notify-send ...`) no tienen
  input de argumentos en ese select: se escriben por TOML o se cambia el campo
  Acción y se guarda el mapa. Es el mismo límite del picker cuando se elige
  `spawn` sin completar el argumento.
- **Inventario de `bar.order` acotado.** El modelo valida contra
  `bar|top|bottom|left|right` (las barras que use la config real más
  `bar`/posiciones estándar). Si una versión futura de Noctalia agrega otra
  barra, hay que ampliar `noctalia/model.luau: BAR_ORDER_INVENTORY`.
- **Paginación de cuerpos por alto estimado.** Audio/Noctalia usan
  `pager.nodeHeight` con alturas explícitas o suma de tipografía; es una
  estimación conservadora (no un layout real del host) y puede dejar una
  sección sola al pie en casos extremos, pero nunca corta un nodo por la mitad
  en la aritmética del pager. Los nodos de Tailscale/Sunshine se paginan con
  stride fijo (`rowH` + gap).
- **`backups.filesMore` acota a 6 filas.** Archivos y destinos comparten el
  mismo tope; el resto se resume en una fila `+N` sin tooltip individual (los
  nombres completos siguen en el backend/TOML).

## P8d-2 — Sunshine apps/logs y Tailscale Serve/Funnel (2026-12-15)

- **`noctalia.writeFile` no es atómico (API 56).** Para `apps.json` se escribe
  `apps.json.tmp` y se renombra con `noctalia.renameFile`, igual que el conf de
  P8d-1; antes se guarda una copia en
  `~/.local/state/b3l0w/settings/backups/apps.json.<ts>`. Si el rename o el
  restart fallan, se restaura el texto original por el mismo camino y se
  reintenta `systemctl --user restart sunshine`; el error publicado es
  `sunshine.error.restart` y la UI lo muestra en la cabecera.
- **`env` no se edita desde el panel.** `parseApps` conserva el objeto `env`
  crudo (`envRaw`) y `serializeApps` lo reescribe; las claves desconocidas de
  cada app también se preservan (`appsRaw`) al editar, pero el formulario sólo
  expone los 10 campos del schema confirmado. Un cambio de `env` requiere
  editar el archivo a mano.
- **Tope de logs de 300 líneas.** `sunshine-logs` acepta `{lines}` con default
  50 y lo recorta a 1..300 (`parseLogs`); el servicio lee
  `~/.config/sunshine/sunshine.log` sin root y nunca la carpeta de credenciales
  ni `sunshine_state.json`. La página muestra el conteo “mostrando N de M” y
  pagina las líneas con el pager común; el refresco no hace seguimiento en vivo.
- **Índices 1-based en el contrato de apps.** `sunshine-app-save`/`delete`
  reciben `index` 1-based (el mismo de la lista que dibuja la página); fuera de
  rango responde `sunshine.error.appIndex` sin escribir. El service valida
  también el `name` duplicado (`sunshine.error.appDuplicate`) aunque el panel ya
  lo haya chequeado con el modelo puro.
- **Serve/Funnel es sólo lectura.** `tailscale-serve-status` corre `serve status
  --json` + `funnel status` con la allowlist vigente (rechaza `reset` y flags);
  el modelo arma `{port, target, mode, funnel}` desde `Web`/`Handlers` o `TCP`,
  usa `AllowFunnel` y el texto de funnel, y ordena por puerto. En este equipo la
  salida real es `{}` + `No serve config`, así que la página muestra “Sin
  configurar”. Las mutaciones quedan para P8d-3.
- **Captura en `wayland-1` pendiente.** La sesión aislada estaba libre
  (detenida) al cerrar el bloque y no se levantó para no chocar con otros
  worktrees ni exceder el presupuesto; el render queda cubierto por
  `spec_sunshine_page` y `spec_tailscale_page` disparando callbacks del árbol
  (el click real en headless sigue sin poder verificarse). No se tocó el
  `apps.json` real: todos los tests de escritura usan `files`/`writes` del
  `host_stub` y el `sunshine.conf`/`apps.json` del HOME simulado.

## P8d-3/4 — Serve/Funnel por puertos y avanzadas (2026-12-15)

- **No se muto Tailscale real**: los tests usan el host simulado (replies /
  fixtures); `serve`/`funnel` add/off y `tailscale set` avanzado no se
  corrieron contra tailscaled real (no hay operator habilitado en el equipo).
  La sintaxis se midio en seco con `tailscale serve|funnel|set --help` 1.106.5.
- **Funnel pide `confirm=true` en el payload del service**: la pagina lo manda
  tras el dialogo; un llamador IPC directo sin `confirm` recibe
  `tailscale.error.confirm` sin ejecutar nada.
- **Gate de operator depende de prefs cargadas**: `tailscale-serve-set`,
  `tailscale-serve-off` y `tailscale-set-adv` leen `data.prefs.operator` ya
  publicado por `tailscale-prefs`; si las prefs no se cargaron todavia se
  rechaza con `tailscale.error.operator` aunque el usuario sea operator (la
  pagina las pide al abrir).
- **Solo loopback HTTP**: el destino se arma como `http://127.0.0.1:<local>`;
  archivos, directorios, `unix:`, `https`, otros hosts, `reset`, `--webclient`,
  `--accept-risk` y `--force-reauth` quedan fuera de la allowlist y del modelo.
- **Sin `reset` global**: Apagar usa `--https=<puerto> off` y no toca otros
  puertos; no hay boton para borrar toda la config de Serve/Funnel.
- **Sunshine `audio_sink`**: patron `^[A-Za-z0-9._:%-]+$` (nombres PipeWire /
  PulseAudio); no se listan sinks dinamicamente ni se valida que existan.
- **Captura `wayland-1`**: la sesión estaba libre; se capturó `/tmp/p8d34-tailscale.png`
  (estado real + tarjeta operator + preferencias, sin clipping). Como no hay
  operator en el equipo, Serve/Funnel se ve solo lectura y Avanzado con el aviso
  de operator; el formulario editable y Avanzado no entraron en el viewport y
  no se pudo hacer scroll en headless (sin `wtype`), así que quedan cubiertos
  por specs y pendientes de captura con operator real.

## P9a — Teclado (2026-12-21)

- **`keyboard-layout-set N` no se expone**: la acción aparece en la doc
  oficial de Umbriel pero **no** está en el `umbriel msg --help` local
  (medido: `umbriel msg --help` lista `keyboard-layout-next` y nada más del
  teclado). El plugin sólo ofrece el ciclo.
- **El include lo escribe el backend**: `b3l0w settings umbriel set
  input.keyboard.<clave>` resuelve el dominio `input.` a `input.toml`, hace
  backup y suma `b3l0w/input.toml` a `[include.optional].files` del
  `config.toml` raíz. El plugin **no** escribe TOML ni toca el `config.toml`.
- **Precedencia entre el `config.toml` raíz y el include**: el `config.toml`
  de la máquina tiene `[input.keyboard] layout = "latam"` **y** el include
  `b3l0w/input.toml`. Con `umbriel -c <archivo>` (o `XDG_CONFIG_HOME`) el
  compositor no toma el archivo de prueba: la precedencia real **no** se pudo
  medir en esta sesión (spike S2 de `docs/research/findings.md`, sigue
  pendiente). La página muestra siempre el valor **efectivo** que devuelve
  `umbriel config get`, así que una precedencia adversa se ve como "el valor
  no cambió", no como un error silencioso.
- **Sin verificación headless de un cambio real de teclado**: los specs usan
  el host simulado (`files`, `replies`, `commands`) y **no** escriben el
  `config.toml`/`input.toml` reales. No se probó en `wayland-1` un cambio de
  layout real (el `umbriel config set` es runtime y `localectl` queda fuera
  de alcance).
- **El catálogo de XKB depende del archivo del sistema**: si
  `/usr/share/X11/xkb/rules/evdev.lst` no está (o no se puede leer), la página
  avisa (`keyboard.error.catalog`) y muestra sólo los valores efectivos: sin
  catálogo no hay picker de layouts ni de opciones.
- **El layout activo lo muestra Noctalia**: el widget y el OSD de Noctalia ya
  muestran el layout; el plugin **no** los duplica. Sólo informa el layout
  activo que devuelve `umbriel keyboard-layouts` (por **nombre**, no por id)
  y ofrece el ciclo.


## P9b — Terminal (kitty.conf)

- **El formato de `kitty.conf` es `clave valor`, NO `clave = valor`** (medido
  en `/usr/lib/kitty/kitty/conf/utils.py:24`: el patrón de kitty es
  `([a-zA-Z][a-zA-Z0-9_-]*)\s+(.+)$`). El editor de P9b escribe en ese
  formato; si alguna vez se copiara el patrón de `sunshine.conf` (`clave =
  valor`), kitty ignoraría esas líneas (`Ignoring invalid config line`).
- **kitty NO tiene comillas**: el valor es todo lo que queda de la línea. Medido
  con `kitty +runpy`: `font_family "Foo Bar"` deja la familia como
  `"Foo Bar"` **con** las comillas. Por eso el modelo escribe el valor crudo.
- **Un `#` precedido de espacio abre un comentario final**: `color0  #51576d
  # Black` vale `#51576d` (medido: `kitty +runpy` devuelve
  `Color(81, 87, 109)`). Un `#` pegado al valor es el valor.
- **`auto_reload_config` no se puede cambiar en caliente** (doc oficial: "the
  changes to this setting by reloading configuration are ignored"): por eso la
  página no lo ofrece. La recarga efectiva de los kitty vivos la hace
  `kitten @ load-config` (el `allow_remote_control yes` de `kitty.conf:178` lo
  permite); si no hay kitty vivo, el comando falla y **no es un error**: el
  `auto_reload_config` (0.1 s por default) recarga en el próximo arranque.
- **`kitty +list-fonts` está descartado** para el service: sin TTY responde
  `Error: open /dev/tty: no such device or address` y con PTY se cuelga
  ("Scanning system for fonts, please wait..."). Las fuentes salen de
  `fc-list`; `kitty +kitten choose-fonts` es interactivo y queda para el
  usuario, no para el service.
- **Las claves duplicadas se actualizan en TODAS sus apariciones**: el archivo
  real tiene `cursor` y `cursor_text_color` duplicadas (líneas 24/25 y 60/61).
  Ninguna de las dos es editable por esta página, pero el modelo cuenta las
  apariciones de cualquier clave y la página muestra el chip "N ocurrencias"
  para las que sí lo son.
- **`JetBrainsMono Nerd Font` NO está instalada** en esta máquina (medido:
  `fc-match -f '%{family}\n' 'JetBrainsMono Nerd Font'` → `Noto Sans Mono`).
  La página lo avisa y ofrece las familias instaladas. Una fuente que no está
  en la lista de `fc-list` **no se escribe**: el service la rechaza antes de
  tocar el archivo.
- **`hide_window_decorations` con `titlebar-only` depende del compositor**: en
  Wayland (la sesión real, Umbriel) funciona; en X11 no. La página no lo
  filtra por sesión: el valor vigente se muestra como está.
- **`dynamic_background_opacity` solo cambia en vivo si ya estaba activo** en
  la config original (doc oficial). La página lo ofrece igual porque el
  cambio persiste; lo que no hace es prometer el efecto en vivo.
- **El backup vive al lado del archivo** (`~/.config/kitty/kitty.conf.bak-<ms>`)
  con el naming que ya usa el usuario (`kitty.conf.bak-20261212-172740`), no
  en el directorio de estado del backend: el plugin escribe el archivo de
  kitty, no un dominio del backend.
- **La escritura es atómica pero no valida el archivo resultante**: se hace
  backup + `tmp` + `rename` (si el rename falla, el archivo viejo queda
  intacto y kitty no se queda sin terminal). No se corre `kitty +runpy` sobre
  el texto parseado antes de renombrar: es un proceso extra por cada cambio y
  la validación real la hace kitty al recargar.
- **Click real en headless no verificable** (mismo límite que B1–P7): la
  captura de la página se hace por IPC (`nav {"page":"kitty"}`).
- **La escritura deja el `kitty.conf` en modo 600**: el `writeFile` del host
  crea el archivo con permisos restrictivos y el `renameFile` los hereda. El
  archivo del usuario estaba en 644. Medido en `wayland-1` (md5 antes/despues
  y restauracion): el contenido quedo intacto salvo la linea editada, pero el
  modo paso a `600`. **No hay API de chmod en el host** (`noctalia.d.luau`
  expone `writeFile`/`renameFile`/`fileInfo`, nada de permisos), asi que el
  plugin no puede preservarlo. Affecta por igual al patron atomico de
  Sunshine. Workaround: `chmod 644 ~/.config/kitty/kitty.conf` despues de
  escribir, o dejar el 600 (kitty lo lee igual: corre como el mismo usuario).
- **`selectedIndex` de `ui.select` es 0-based**: el host toma el indice Lua
  MENOS uno y su `onChange(index, text)` entrega ESE indice (0-based). Con el
  indice 1-based, todos los selects mostraban la opcion siguiente a la real
  (`cursor_shape beam` se veia como `underline`). Corregido en la pagina de
  Terminal: `selectedIndex - 1` y `values[position + 1]`. Hay un check en
  `tests/kitty_page_spec.luau` que lo cubre.
- **El aviso de fuente faltante tiene que ir ARRIBA del cuerpo**: primero
  estaba al final de las secciones y quedaba bajo el fold (la pagina es un
  float de 700 px de alto): el usuario no lo veía. Ahora el aviso y el boton
  de deshacer van primero.
- **El valor por defecto de una clave ausente**: `str(11.0)` deja `"11"`, no
  `"11.0"`. Para kitty es lo mismo (`font_size 11` == `font_size 11.0`), pero
  el archivo escribe "11".

## P9c — Presets `macos` y `windows-11` (2026-12-23)

- **`noctalia config validate` NO valida widgets ni `position`** (medido en la
  investigación P9 §5.5): un `start = ["no_existe_widget"]` y un
  `position = "arriba"` dan `✓ Config is valid`. Por eso el backend valida
  contra su propia lista de 32 widgets integrados (más `plugin:<id>` y las
  instancias `_<n>`) y su propio enum `top|bottom|left|right` **antes** de
  escribir nada: `b3l0w settings preset apply` sale con exit 2 y sin tocar
  `settings.toml` ni crear backup. `noctalia config validate` sigue siendo el
  primer filtro (el service no lo corre: el backend valida).
- **La lista de widgets Integrados es fija y puede quedar vieja.** Los 32
  nombres son de Noctalia 5.8 (doc v5.6.0 + `config export full`). Si una
  versión nueva agrega un widget integrado, el backend rechaza los presets que
  lo usen hasta que se sume a `integratedWidgets`
  (`internal/plugins/settings/preset_validate.go`).
- **Un widget de plugin tiene que estar en el mismo preset.** La lane acepta
  `plugin:<id>` y también una instancia definida en `[widget.<nombre>]` del
  propio preset; un widget de plugin que el usuario tiene en su config pero
  **no** en el preset se rechaza (el preset se aplica entero y dejaría la lane
  apuntando a algo inexistente).
- **`group:<id>` se resuelve contra los `capsule_group` de ESA barra.** Un
  grupo que existe en otra barra no vale: el error lo dice con el nombre de la
  barra, la lane y el id.
- **La bandeja de Windows 11 queda a la izquierda.** La tabla de la
  investigación (§5.3) pone `tray` en `start` para que quede visible con el
  resto de los widgets a la derecha; en Windows 11 real la bandeja va con el
  reloj. Es una lista: el backend y el panel la dejan reordenar.
- **El preset `macos` deja el Dock con `reserve_space = false` y
  `background_opacity = 0.55`**: es una barra flotante, no empuja ventanas.
  Si el usuario prefiere el Dock de macOS real (que sí reserva espacio), el
  cambio se hace desde el preset de usuario.
- **El `taskbar` de Windows 11 no necesita `[widget.taskbar]`**: el schema no
  lo exige y `noctalia config validate` da `✓ Config is valid` sin esa tabla.
- **No se aplicó ningún preset sobre la sesión real.** Aplicar `macos` o
  `windows-11` reescribe el `settings.toml` entero del usuario y cambia el
  escritorio; el bloque no lo hizo (md5 de
  `~/.local/state/noctalia/settings.toml` sin cambios). Queda para una prueba
  explícita del usuario.
- **Click real en headless no verificable** (mismo límite que B1–P9b): la
  captura de la página se hace por IPC (`nav {"page":"presets"}`).

## P9d — Editor/Neovim

- **El cambio de opciones necesita reabrir Neovim**: la página escribe
  `options.lua` y valida la sintaxis con `luac -p`, pero **no** recarga la
  sesión de Neovim que esté corriendo (no hay un canal para eso). El valor
  nuevo se ve al reabrir Neovim; la página lo avisa.
- **Activar un extra no instala sus plugins**: la página edita `lazyvim.json`
  y nada más. Los plugins del extra se instalan con `:Lazy sync` dentro de
  Neovim. La página lo dice, y `lazy-lock.json` queda intacto a propósito.
- **`noctalia.writeFile` deja los archivos en `0600` y `renameFile` no
  conserva el modo**: el backup y el temporal se crean con el modo que pone
  el host. El `options.lua` del usuario ya estaba en `0600`, así que no se
  nota; si un usuario lo tuviera en `0644`, el archivo queda en `0600` después
  de un cambio. El panel no tiene una API de `chmod`: queda documentado y no
  se hace nada extra.
- **El listado de extras depende de la instalación de LazyVim**: si el
  directorio `~/.local/share/nvim/lazy/LazyVim/lua/lazyvim/plugins/extras`
  no existe (LazyVim no instalado o movido), la lista de disponibles sale
  vacía y **no se puede activar ni desactivar ningún extra** (la validación
  del id contra la lista real lo rechaza). La página muestra el contador en
  cero; el estado de Neovim y las opciones siguen funcionando.
- **La lista de extras se lee con `find`**: el host no expone un listado
  recursivo (`noctalia.listDir` es de un solo nivel), así que el service usa
  `find <dir> -name '*.lua'` con argv fijo. Si `find` no está en el `PATH`,
  la lista sale vacía.
- **El valor de una opción sale del archivo, no de un default**: si la clave
  no está en `options.lua`, la página muestra «(no fijado)» y el control
  queda en su valor por defecto de la UI. Al guardar se **agrega** la línea
  al final del archivo (con el prefijo que usa el archivo: `opt.` o
  `vim.opt.`), así que el cambio es visible.
- **El `init.lua` de un directorio es un id, no un archivo**: siguiendo la
  regla de LazyVim (`util/extras.lua:68`), `lang/typescript/init.lua` es el
  extra `lang.typescript` y **no** aparece como `lang.typescript.init`. Los
  115 ids salen de los 115 `.lua` del directorio de extras, sin repetidos.
- **`vscode.lua` está en la lista pero no se puede activar**: es un extra
  compuesto que devuelve `{}` si `vim.g.vscode` no está activo. Aparece en
  la lista (su id existe) pero activarlo no cambia nada en una sesión normal.
- **El tema de Neovim lo maneja Noctalia**: el plugin no escribe
  `~/.config/noctalia/templates/nvim.lua` ni toca los colores de Neovim; la
  página lo avisa.
- **El click real en headless no está verificado**: la captura de la página
  se revisó en la sesión `wayland-1`; el arnés cubre el dibujo y los pedidos,
  no el clic del host.

## P11 — taxonomía de Umbriel

- **`input.keyboard.*` ya no se edita desde la página de Umbriel**: se ve
  (badge «sólo lectura») con botón **Abrir Teclado**; el editor único es la
  página Teclado (P9a). Si se necesita cambiar un valor, se hace allá; el
  backend de Umbriel es el mismo en las dos.
- **Los encabezados de subgrupo usan nombres curados** (`labels.groupLabel`):
  si el schema nuevo de Umbriel agrega un subgrupo que no está en
  `GROUP_ORDER` ni en `GROUP_ES/GROUP_EN`, cae al final del dominio y al
  nombre compuesto por segmentos; no se omite ninguna fila.
- **El sidebar entra justo**: 16 dominios (24 px) + 6 captions (14 px) + gaps
  = 510 px contra 520 px disponibles con el banner del trial (564 sin banner).
  Si se agrega un dominio nuevo al schema, la barra pasa a scroll; medir de
  nuevo y sumar el alto al `ui.scroll` de la sidebar.
- **El dominio activo al abrir es el primero de la taxonomía** (`appearance`),
  no `animation` como con el orden alfabético; los specs viejos que asumían
  el orden anterior se actualizaron (no había usuarios con esa expectativa
  documentada).

## P12a — picker de color

- **La causa del bug era el alto variable del picker contra una fila de alto
  fijo**: `ui.colorPicker` con `inputs = "full"` y `alpha = true` mide ~170 px
  (el alto "sigue al contenido"), pero `pagesOf` (`lib/umbriel/page.luau`)
  pagina con `U.rowH + U.colGap` (40 + 10). Los 8 pickers del dominio
  `colors` se apilaban encima de las filas siguientes y tapaban el resto de la
  tabla (`~/.hermes/profiles/coding/cache/scratch/p12-ux-capturas/ux-colors.png`).
  Ahora la fila es compacta (`colorRow`, 30 px) y el picker grande se dibuja
  solo, en un overlay.
- **El overlay reemplaza la lista, no la tapa**: con el overlay abierto la
  página de Umbriel muestra el `colorView` en vez de la lista de escalares
  (mismo patrón que `pickerView`/`umb:pick`). No hay scroll ni solapamiento:
  el picker mide ~170 px y entra en `layout.umbrielListH`.
- **Los swatches dependen de que el host resuelva la paleta**: `theme.swatches()`
  usa `noctalia.getColor` para los roles de la paleta y **descarta** los que no
  devuelven un hex (el host avisa `ui tree: colorPicker keeps the first {} swatches`
  con un swatch que no es color). Si el host no resuelve al menos dos hex, la
  lista queda vacía y el picker se usa sin swatches: el control sigue siendo
  usable (rueda + inputs).
- **El color del snapshot manda en la muestra**: la muestra 18x18 usa el hex
  **del dato** (`row.value`), no un rol del tema: el color configurado es un
  valor, no una paleta. Si el valor no es hex, la muestra usa el rol
  `surface_container_high` y el texto muestra `—`.
- **Nada se escribe hasta Aplicar**: `onChange` sólo mueve el borrador
  (`S.umb.color.value`); el `set` se publica en **Aplicar**. Un hex inválido
  deja el banner `umbriel.error.invalid` y **no** cierra el overlay. Cancelar
  descarta el borrador.
- **El overlay se cierra solo**: al cambiar de dominio, al buscar, al filtrar,
  al resetear una fila, al volver a la home y al abrir la página de Umbriel.
  El botón de atrás del overlay (`umb:color:back`) también lo cierra.
- **La fila de estructuras no cambió**: el editor de estructuras usa
  `schemaControls = false` y sigue con su input de texto para los colores;
  el picker es sólo de la página de Umbriel.
- **Click real en headless no verificado** (mismo límite que B1-P9d): la
  captura se hace por IPC (`nav {"page":"umbriel","domain":"colors"}`) y el
  overlay se abre por el mismo canal; los callbacks (abrir, mover, aplicar,
  cancelar, error) los cubren `tests/page_spec.luau` disparando el árbol
  renderizado.

## P12b — límites de la ayuda de Umbriel

- **Descripciones derivadas de las fuentes oficiales**: `config.toml` de
  `/usr/share/umbriel` y `docs.noctalia.dev/umbriel/` (dump en
  `docs/research/umbriel-docs/`, gitignored). El texto es una línea propia en
  español e inglés, no una copia literal; lo que no tenía fuente quedó por
  sufijo o por el fallback genérico.
- **Claves sin texto en las fuentes usan el fallback genérico**: si una clave
  nueva no está en `DESC_*` ni por alias/sufijo, la fila muestra
  `umbriel.help.bool|number|enum|color|text` con el nombre del campo (nunca
  vacío). `tests/help_spec.luau` exige que hoy las 494 resuelvan por catálogo;
  si Umbriel agrega claves, el test lo marca y hay que sumarlas al catálogo o
  al diccionario de sufijos.
- **Tres claves de `input` no están en las tablas de docs**:
  `client_window_drag`, `mod_right_double_click` y `window_drag_toggle` se
  describieron desde su nombre, tipo y valores de enum del schema (boolean,
  `none|maximize`, `none|floating|pinned`); conviene revisarlas si el
  comportamiento real difiere.
- **Texto en una sola línea**: la descripción de la fila usa `maxLines = 1` y
  se recorta por el ancho de la columna; el texto completo se lee en el
  tooltip, junto con la clave cruda y el detalle (`Default`/`Rango`/
  `Opciones`).
- **Tooltips largos en enums**: el tooltip de un enum con muchas opciones
  (p. ej. `curves` de efecto) puede superar las cinco líneas; el host lo
  recorta. No afecta a la fila.
- **La búsqueda por descripción agrega resultados**: al sumar la ayuda al
  haystack aparecen coincidencias por texto que antes no estaban (p. ej.
  «curva» trae también `duration_ms` porque su texto habla de curvas no
  spring). Es el comportamiento buscado; los specs se ajustaron a términos
  precisos.

## P12c — límites de etiquetas legibles y badge

- **Las etiquetas son sólo de display**: el valor que viaja al schema y se
  escribe sigue siendo el crudo (`model.values[index]`), también cuando el host
  no manda índice (se busca por la etiqueta visible). Los tests de controls y
  page cubren escribir `zoom`, `slide`, `easeoutsine`, `easeinsine` y
  `my_custom_curve` desde la etiqueta.
- **Valores nuevos del schema caen a prettify**: si Umbriel suma un enum o una
  curva que no está en `VALUE_*`/`CURVE_*`, se muestra con inicial mayúscula y
  separadores convertidos («on_overflow» → «On overflow»). El gate no falla;
  conviene sumarlo al diccionario cuando aparezca.
- **El badge corto pierde extensión pero no información**: `noctalia.toml` →
  `noctalia`, `b3l0w/input.toml` → `input`; el tooltip conserva el archivo
  completo (`Viene de b3l0w/input.toml`). Si el host no dibuja tooltips (barra),
  el badge sigue siendo legible por el nombre corto.
- **Reset con default**: el tooltip usa el mismo formato que el resto
  (`defaultText`): enteros sin decimales, floats con `%.4g`, booleanos
  `true`/`false`, strings tal cual.
- **Captura**: sesión aislada `wayland-1` con `nav {"page":"umbriel","domain":"animation"}`
  y `general`; el clique real sobre el select no se prueba en headless (los
  callbacks los cubre `tests/controls_spec.luau`).
## P12d-2 — límites de las descripciones de Terminal, Editor y Atajos

- **Las descripciones salen de fuentes instaladas, no de la documentación
  web**: kitty de `/usr/share/doc/kitty/kitty.conf` (los comentarios `#:` de
  cada clave, kitty 0.51.1) y `man 5 kitty.conf`; nvim de
  `/usr/share/nvim/runtime/doc/options.txt` (la sección de cada opción). Si
  se actualiza kitty o Neovim, el texto puede quedar viejo: hay que revisar
  `lib/kitty_help.luau` y `lib/neovim_help.luau`.
- **Tres claves de kitty no tienen texto propio en la fuente y se describen
  por su tipo y nombre**: `bold_font` e `italic_font` (kitty.conf:10-11 sólo
  dice «the bold font to use» y «the italic font to use»; el valor `auto`
  significa «seguir `font_family`») y `dynamic_background_opacity`
  (kitty.conf:1949; el texto oficial explica que **sólo** puede cambiar en
  caliente si ya estaba activo). Del resto, las dieciocho tienen su
  comentario `#:` en el archivo.
- **La descripción es una línea y se recorta por el ancho de la columna**
  (igual que en Umbriel): el texto completo se lee en el tooltip, junto con
  la clave cruda, el default, el rango y las opciones.
- **Las etiquetas de los enums son de display; el valor crudo es el que se
  escribe.** El select resuelve por índice (0-based, `values[position + 1]`)
  y, si el host no manda índice, por la etiqueta visible. Si el host mudou
  el contrato de `onChange`, hay que tocar `selectControl` en
  `lib/kitty_page.luau` y `lib/neovim_page.luau`.
- **`never`/`always` dependen del enum**: en `disable_ligatures` el valor dice
  cuándo se **desactivan** las ligaduras («Nunca se desactivan» / «Siempre se
  desactivan») y en `scrollbar` cuándo se **muestra** la barra («Nunca» /
  «Siempre»). Por eso las etiquetas van **por enum** y no en una tabla plana.
- **Dos palabras coinciden en es y en**: `no` → «No» y `powerline` → «Powerline».
  Los specs no exigen que difieran para esos valores (`IGUALES` en
  `tests/kitty_help_spec.luau`).
- **La página de Atajos no puede mostrar la descripción en una 2.ª fila con
  su propio alto**: el formulario tiene el alto justo (44 px por fila, el
  alto real del input del host) y agregar una línea lo rompería. La
  descripción va **debajo del nombre dentro de la misma fila** (17 + 1 + 15
  = 33 px, entra) y el tooltip lleva el texto completo y la clave.
- **El texto de los catálogos no pasa por i18n**: son descripciones de
  fuentes técnicas y el idioma lo elige el módulo (`langOf`), como ya hacía
  `umbriel/help.luau`. Las claves i18n del plugin siguen en 1054.
- **Captura en `wayland-1`**: ver la sección de capturas de P12d-2 en el
  `README.md`. Las tres páginas se capturaron por IPC
  (`nav {"page":"kitty"|"nvim"|"keybinds"}`) y se revisaron con visión: las
  descripciones se leen, los selects muestran la etiqueta legible y el pie
  queda intacto.
- **El click no llega al panel en headless** (mismo límite que B1–P9d): el
  puntero virtual de `wayland-1` **sí** mueve el tooltip (`ydotool mousemove`
  lo abre), pero el **click** no llega a los controles, así que la **página 2
  de nvim** —donde vive el select de `signcolumn`— no se pudo capturar. El
  select queda cubierto por `tests/neovim_page_spec.luau`: muestra la
  etiqueta legible y escribe el valor crudo (`no` por índice, `auto` por la
  etiqueta visible).
- **El tooltip del headless se queda pegado**: al mover el puntero virtual, el
  host redibuja el tooltip del control bajo el cursor pero **no** lo saca
  (el evento de «salida» no llega). En la captura de Atajos el tooltip de
  «On release» tapa parte de la descripción de «Cooldown (ms)»: es un
  artefacto del puntero virtual, **no** un recorte de layout (el texto entra
  en los 340 px de la columna y el texto completo está en el tooltip).

## P12d-1 — límites que quedaron de la revisión visual

- **La paginación por alto es una estimación, no el layout real del host.**
  `pager.splitBlocks`/`paginateRows` reparten con las alturas declaradas por
  cada página (secciones de kitty, filas de nvim). Como el host no recorta los
  hijos de `ui.scroll`, la aritmética es conservadora: una sección queda entera
  en una página y nunca se parte a la mitad, pero puede quedar **una sección
  sola al pie** si el alto disponible no alcanza. Es el mismo límite que ya
  está anotado para los pagers de Tailscale/Sunshine.
- **La descripción de un campo de Estructuras sale de `help.luau`, y el
  catálogo no cubre todas las claves de plantilla.** Para las claves que no
  tienen entrada (`description` ni `bySuffix`) la página cae al **label
  humanizado** («App ID», «Escala») como descripción: es legible, pero **no
  es una explicación**. Con P12d-1 se agregó `match.app_id` al catálogo; si
  Umbriel agrega claves de plantilla nuevas, hay que sumar su entrada al
  `help.luau` (o el texto vuelve a ser el label).
- **El tooltip de la descripción es la única copia del texto completo.** El
  label de la descripción se dibuja con `maxLines = 1` (una línea, como el
  resto de las filas) y el ancho de la columna de la etiqueta recorta: el
  texto largo se lee entero en el tooltip, no en la fila.
- **La ayuda de nvim, noctalia, teclado y keybinds va en 2 líneas, no en 3.**
  Con el texto actual (es/en) entra en dos líneas al ancho del panel; si una
  traducción crece, se recorta y el texto completo queda en el tooltip.
- **El diff de presets puede quedar en «Computing changes…» si el service
  muere.** El `pcall` (`service.luau:5156-5163`) cubre el error del cálculo
  del diff, pero si la VM del service **no llega al tick** (se cuelga el
  callback del backend), la página sigue mostrando el estado de carga: no
  hay timeout del lado del panel. Con el error publicado, en cambio, la
  página muestra el mensaje y el botón Reintentar.
- **El botón Reintentar del diff llama `C.onRetry()`**: vuelve a pedir el
  diff al service; no vuelve a exportar la config de Noctalia (eso lo hace
  el service al recibir el pedido).
- **Click real en headless no verificable** (mismo límite que B1–P9d): las
  capturas de esta revisión se hacen por IPC (`nav {"page":"…"}`) con el
  plugin cargado desde este worktree; la interacción (paginadores, banner,
  placeholders) la cubren los specs disparando los callbacks del árbol
  renderizado.
- **El arnés no reproduce el layout del host real.** El stub arma los nodos con
  `__name` y reparte anchos de otra forma: por eso la paginación de kitty, el
  corte de la nota de Noctalia y el solape de las descripciones de Estructuras
  **pasaban la suite** y se encontraron recién con las capturas de
  `wayland-1`. Los specs no pueden afirmar geometría del host; hay que
  medirla (como se hizo acá con `node.type` y el alto real de etiqueta).
- **Dentro de un `ui.scroll` el host recorta las etiquetas largas** a ~250 px
  (medido en `wayland-1`), aunque el label lleve `width` explícito. Por eso
  la nota de la pestaña de Noctalia se dibuja fuera del scroll del cuerpo: un
  texto largo dentro de un scroll se lee en el tooltip, no en la fila.
- **El panel se deshabilita a sí mismo ante errores de runtime.** Dos callbacks
  que morían (`theme` global inexistente en `actionsView`, y
  `PR_DIFF_TICK_MS` leído de otro scope) dejaron la página de Presets colgada
  en «Reading presets» y el host terminó con «plugin disabled: hit too many
  errors». El log del host (`noctalia.log`) es el único lugar donde aparecen:
  el arnés no ejecuta esos callbacks.
- **P13 (auditoría funcional)**: el backend escribía `colors.*` en
  `b3l0w/appearance.toml`, pero `noctalia.toml` estaba después en
  `[include.optional]` y en Umbriel gana el último include → 36 escrituras
  quedaban tapadas aunque el `set` devolviera `ok:true`. Arreglado en
  `b3l0w-cli` (P13a: el include del plugin va al final). El plugin ahora
  avisa si `reloaded:false` (H-07) y escribe un solo layout de teclado
  (H-08): un CSV viejo (`"latam,gb"`) se normaliza al primero y la página
  avisa cuáles se descartan; el `validateField` rechaza comas. Capturado en
  `wayland-1`: la página Teclado muestra un solo slot «Main layout», el hint
  `keyboard.hint.singleLayout` y el aviso `keyboard.warn.layoutExtra` con el
  CSV viejo («The saved file had several layouts (gb): only the first one is
  kept…»), sin solapes con el pie.

## P13b-plugin — límites del reset por `unset` y del control de listas

- **El reset depende del backend nuevo (encargo 049).** El subcomando
  `b3l0w settings umbriel unset <clave>` todavía **no está en el backend
  instalado** (`subcomando de umbriel desconocido: unset`): hasta que 049 se
  mergee, el botón de reset falla y publica el error del backend. El plugin
  se construyó contra el contrato (`{ok:true,key,removed,reloaded?}`) y lo
  verifica con stubs (`service_p13b_spec.luau`), no contra el binario real.
- **El botón de reset aparece con override, no con default.** Una fila cuyo
  valor viene del `default` de Umbriel no tiene nada que borrar: el botón se
  oculta. Una fila con override y **sin** default declarado (246 de las 495
  claves del snapshot) sí lo tiene: el tooltip dice «quitar el valor propio».
- **Las listas se editan como texto JSON.** El control es un `ui.input` con el
  array en JSON (`["minimize","maximize","close"]`): el backend publica esas
  claves con el valor como array y el panel no tiene un control de lista
  nativo en la API 56. El parseo lo hace el módulo puro
  `lib/umbriel/array.luau` (no `noctalia.json.decode`): acepta **sólo**
  arrays planos de escalares y valida que cada elemento sea del tipo de la
  fila (`string_array` → textos, `float_array` → números). Una lista anidada,
  un objeto o un `null` son un error (`umbriel.error.badArray`) y no se
  escribe nada. Los números se canonicalizan con `%.16g` (1/3 se escribe
  `0.3333333333333333`).
- **El input no escribe al perder foco.** La API 56 no tiene `onBlur`: la
  lista se confirma con **Enter** (mismo límite que el resto de los inputs).
- **Una lista igual no se escribe.** El control compara el array nuevo con el
  vigente **por contenido**: si no cambió, no publica nada (evita escrituras
  de más). Si el backend normaliza el array (orden o formato), el snapshot
  siguiente puede mostrar una diferencia mínima: es el backend, no el panel.
- **Sólo `string_array` y `float_array`.** Los demás tipos que el schema de
  Umbriel declara (`string_or_string_array`, `enum_or_array`, `float_or_table`,
  `map`, `array_of_tables`, `table`) siguen fuera del alcance de este bloque:
  las tablas y los mapas se editan en la página de Estructuras y el resto no
  tiene control.
- **Click real en headless no verificado** (mismo límite que B1–P9d): las
  capturas se hacen por IPC (`nav {"page":"umbriel"}`); los callbacks (reset,
  escribir la lista, el error) los cubren los specs disparando el árbol
  renderizado.
- **La captura de `wayland-1` de este bloque no llegó al panel** (2026-12-31):
  la sesión aislada se levantó y el plugin se cargó desde el worktree
  (`plugins source add p13b path .../branches/settings-p13b-ui` + `plugins
  enable b3l0w/settings`, `nav {"page":"umbriel"}` por IPC), pero el estado de
  la sesión muestra el diálogo de bienvenida de Noctalia («Welcome to
  Noctalia») por encima y **no hay inyector de clicks** en esa sesión
  (`ydotool`: *failed to connect socket
  `/run/user/1000/.ydotool_socket`*: el demonio no está corriendo), así que no
  se puede cerrar el diálogo ni abrir el panel. `/tmp/p13b-umbriel.png` es el
  diálogo, no la página de Umbriel. La sesión quedó detenida y la fuente
  `p13b` (temporal, en `/tmp/noc-test/state`) se borró. El render del
  control de listas y del botón de reset por override queda cubierto por los
  specs; falta la foto hasta que la sesión tenga el diálogo cerrado.
- **La fila de lista no puede verse hasta que llegue el backend 049**: el
  snapshot del backend instalado publica 494 escalares y **cero** arrays
  (`string_array`/`float_array` no llegan todavía), así que la página de
  Umbriel no tiene ninguna fila de lista que dibujar.
- **P13c (backups)**: la fila de la lista de Backups ahora muestra el destino
  (`rowLabel`) y creció a 44 px; el contrato de orden es `created_at` y, si
  empata, `seq` (lo manda el backend; los payloads viejos lo deducen del
  sufijo del id). La captura en `wayland-1` de la página queda pendiente por
  el diálogo de bienvenida de Noctalia; cubierto por `backups_page_spec`.
