# b3l0w/settings

<!-- markdownlint-disable MD013 MD060 -->

Panel central de ajustes de b3l0wz3r0-os. Plugin de Noctalia **API 56**
(host 5.7.0): un shell flotante de 1100x700, un widget de barra, un service y
catorce páginas: **home de 14 tarjetas**, **navegador de los escalares de Umbriel**
(B2), **editor de estructuras de Umbriel** (B3a), **atajos** (B4), **presets**
(B5), **backups** (B6), **tienda b3l0w**, **ventana de actualizaciones** (016),
**huecos de Noctalia** (P1), **Red** (P2), **Audio** (P3), **Tailscale** (P7),
**Sunshine** (P7), **Teclado** (P9a), **Terminal/kitty** (P9b) y
**Editor/Neovim** (P9d).

## Qué hace

- **Home**: 14 tarjetas en grilla 2x7 (`kitty`, `yazi`, `nvim`, `easyeffects`,
  `shelly`, `sunshine`, `tailscale`, `btop`, ajustes de Noctalia, ajustes de
  Umbriel, **tienda b3l0w**, **Red**, **Audio** y **Teclado**). Cada click publica un pedido; el service
  valida el target contra su allowlist y ejecuta. La tienda, Umbriel, Red, Audio,
  Tailscale, Sunshine, Teclado, Terminal y Editor son páginas locales (no lanzan proceso). Las
  tarjetas `tailscale`, `sunshine`, `keyboard`, `kitty` y `nvim` abren sus páginas; se conservan
  las 14 tarjetas.
- **Terminal (P9b)**: la tarjeta `kitty` abre la **página de kitty.conf** con
  las dieciocho claves editables línea a línea, las **fuentes instaladas** de
  `fc-list` (con aviso si la del archivo no está), backup + **deshacer**,
  recarga con `kitten @ load-config` y botón **Abrir Kitty**. Ver
  [P9b](#p9b--terminal-kittyconf-con-las-fuentes-reales-2026-12-23).
- **Estado del backend**: el service corre `b3l0w settings doctor` (argv, sin
  shell, timeout 15 s). Si el CLI o la extensión no están, publica
  `{ available = false, reason = "not-installed" | "extension-missing" }` y la UI
  sigue funcionando: chip "Backend no instalado" en la cabecera y tooltip del
  widget.
- **Página de Umbriel (B2)**: la tarjeta "Ajustes de Umbriel" abre un navegador
  con **todos los escalares del snapshot** (494 en la revisión del schema
  instalada), con sidebar por dominio, búsqueda, filtro
  `Todos`/`Modificados`/`Huérfanos`, badge del archivo que aporta el valor,
  badge `plantilla` para las claves de array y `sin schema` para las huérfanas,
  **set directo** y **reset al default**.
- **Editor de estructuras (B3a)**: lista, crea, edita y borra los items de las
  siete estructuras de Umbriel —`window_rule`, `layer_rule`, `scratchpad`,
  `workspace`, `output`, `effects.pool` y `effects.preset`—. Las raíces y los
  campos salen del schema: selector de raíz, lista de items (por `name`,
  `match.app_id` o clave del mapa), formulario agrupado por tabla con los
  controles de B2, defaults del schema para los campos ausentes y **guardado
  explícito** del bloque completo (`Guardar`, no por tecla). Una plantilla de B2
  (`window_rule[]`, `output.<name>.scale`) abre su raíz en este editor.
- **Trial general (B6)**: guardar cualquiera de las **siete raíces** de
  estructuras o de los **dos mapas de atajos** abre una ventana de
  arrepentimiento de **15 s** con **Keep / Go back**. El banner es **global**:
  lo dibuja el shell y se ve en Estructuras, Atajos y Backups.
- **Backups (B6)**: página propia con el historial del backend (`id`, fecha,
  archivos y destinos), detalle y **Restore con confirmación**. El resultado
  publica el `pre_backup` (el backup del estado anterior) cuando el backend lo
  devuelve, para deshacer el restore.
- **Atajos (B4 + B4b)**: editor de `keybinds` y `global_shortcuts` con
  **captura física del chord** — botón `Capturar`, se aprieta la combinación y
  el campo se llena normalizado (`Ctrl+Shift+t`, `F5`) —, submapas, flags y
  guardado explícito.
- **Noctalia avanzado (P1)**: una página propia con las cuatro secciones de
  los huecos que el Settings nativo de Noctalia **no** expone
  (`docs/research/noctalia-gaps.md`): **Plantillas de usuario** (G2),
  **Fondo / Backdrop** (G1), **Pantalla y brillo** (G3) y **Shell avanzado**
  (G4). Todo lo que el nativo sí cubre se **enlaza** (`settings-open`), no se
  reimplementa. Entrada: botón **Noctalia avanzado** en la cabecera de la home
  y navegación por IPC (`nav {"page":"noctalia","section":"backdrop"}`).
- **Red (P2)**: página propia con tres secciones — **Wifi**, **Bluetooth** y
  **Firewall** — abierta desde la tarjeta **Red** de la home (la 12.ª, la
  grilla 2x7 ya tenía el hueco). El **service** es el único que lanza
  `nmcli`, `bluetoothctl`, `rfkill` y `systemctl` (allowlist `NET_BINS`, argv
  separado, sin shell, timeouts de 5 s para leer y 15 s para conectar o
  escanear).
  - **Wifi**: lista de redes (`nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device
    wifi list`) con señal, seguridad y la activa; **escanear**
    (`nmcli device wifi rescan`), **conectar** y **desconectar**. Una red
    **abierta** se conecta de un clic; una red **con clave** pide la
    contraseña en un input **enmascarado** (`password = true`): el service la
    escribe en un archivo **0600** del data dir del plugin y se la pasa a
    `nmcli connection up <perfil> passwd-file <archivo>`; el secreto **nunca**
    va en argv, nunca se loguea y el archivo se borra al terminar.
  - **Bluetooth**: dispositivos (`bluetoothctl devices`), **escanear**
    (`bluetoothctl --timeout 8 scan on` + `scan off`), **conectar**,
    **desconectar**, **emparejar** y **olvidar** (`bluetoothctl <verbo> <MAC>`,
    con la MAC validada antes de armar el argv) y el estado de bloqueo por
    `rfkill list`.
  - **Firewall**: el estado se lee con `systemctl is-active ufw` (**no pide
    root**). Leer las reglas y cambiarlas **piden root**: la página **no las
    ejecuta** — los tres verbos (`status`, `enable`, `disable`) abren una
    **terminal** con el comando de `ufw`. El panel nunca corre `ufw` ni `sudo`.
- **Widget**: glyph `settings`; el tooltip muestra el estado del backend si
  `show_status` está activo. Click abre el panel, click derecho abre los ajustes
  del plugin.

## Qué NO hace

- No escribe configuración desde el panel: ni `settings.toml`, ni TOML de
  Umbriel, ni presets, ni keybinds. La escritura la hace el backend Go
  (`b3l0w settings umbriel set`), orquestada por el service; el panel solo
  publica pedidos.
- No implementa el picker visual de ventana/capa (B3d) ni el picker de acciones
  con búsqueda de los atajos (B4c).
- El trial de 15 s es **best-effort**: si el backend no tiene el subcomando
  `trial` (hoy el instalado es B0), el trial vive **solo en memoria** del
  service y se avisa con log. El plugin no inventa otra ruta de persistencia.
- El restore de backups **no** promete un undo con el backend B0: sin
  `pre_backup` en la respuesta, la UI lo dice en vez de prometerlo.
- No lanza procesos desde el panel; no usa `sh -c`/`bash -c`; no ejecuta
  `pacman`, `docker` ni `sudo`.
- No reimplementa el Settings nativo de Noctalia: el botón del header y la
  tarjeta de Noctalia delegan en `noctalia msg settings-open`.
- No toca otros plugins ni `catalog.toml` de otros entries.
- No ejecuta `ufw` ni `sudo` desde el panel: el firewall que necesita root se
  **abre en una terminal** (el service arma el argv de kitty; el `sudo` corre
  dentro de la terminal del usuario, si hace falta). El estado se lee de
  `/etc/ufw/ufw.conf` (`ENABLED=yes|no`, legible sin root) además de la unidad:
  `ufw.service` es `oneshot` y queda `active` con `SubState=exited`, así que la
  unidad sola no dice si las reglas están cargadas.
- Todas las terminales usan `kitty --hold -e`: sin `--hold` kitty se cierra
  al instante y la salida no se lee. Al cerrarse, el service relee el estado
  que corresponde (catálogo, check de updates, firewall, Tailscale, Sunshine).
- No toca la red real desde el panel salvo que el usuario apriete Conectar o
  Desconectar: el resto son lecturas.
- No ejecuta `sudo` desde el panel: Tailscale (`tailscale up/down` o login) que
  pide root o AuthURL se **abre en una terminal** con `kitty --hold -e tailscale <verbo>`.
  Las preferencias de este nodo (`tailscale get`/`set`, una bandera por
  llamada) publican `rootRequired` si piden root y muestran una tarjeta con el
  comando copiable `sudo tailscale set --operator=$USER` y un botón **Abrir
  terminal** que corre `kitty --hold -e {sudo|run0} tailscale set
  --operator=<usuario>` (el `sudo`/`run0` va dentro de kitty, nunca en argv[1]).
  El manager web de Sunshine abre `https://localhost:47990` (TLS self-signed).
- **Sunshine apps (P8d-2)**: `apps.json` se lee y se edita con CRUD validado
  (agregar/editar/eliminar) desde la página; el objeto `env` y las claves
  desconocidas de cada app se preservan, y cada escritura guarda backup,
  escribe tmp+rename, reinicia el servicio y hace rollback si falla. Los logs
  salen de `~/.config/sunshine/sunshine.log` (default 50 líneas, tope 300).
  `sunshine.conf` se edita clave
  a clave desde `CONF_SCHEMA` (línea a línea, preservando comentarios, orden y
  claves desconocidas) con backup + `systemctl --user restart sunshine` +
  rollback si el servicio no vuelve; **nunca** lee ni muestra las credenciales
  de Sunshine (ni `credentials/` ni `sunshine_state.json`, y `credentials_file`,
  `pkey`, `cert`, `file_state`, `log_path` no están en el schema editable).
- Iniciar/detener/reiniciar Sunshine usa la unidad de **usuario**
  (`systemctl --user start|stop|restart sunshine`), sin root; si el argv no
  coincide exactamente con `--user <is-active|start|stop|restart>
  <sunshine|tailscaled>` (restart solo `sunshine`) no se ejecuta.

## Cómo lo consume otro módulo

| Pieza | Clave / comando | Forma |
|---|---|---|
| Snapshot | `noctalia.state` → `b3l0w_settings_state` | `{ backend = { available, version, reason, noctalia, umbriel, stateDir }, updatedAt }` |
| Pedidos | `noctalia.state` → `b3l0w_settings_request` | `{ action = "open"\|"refresh"\|"schema"\|"set"\|"reset"\|"structure"\|"save-structure"\|"delete-item"\|"keybinds"\|"save-keybinds"\|"save-global-shortcuts"\|"presets"\|"preset-show"\|"preset-apply"\|"preset-save"\|"preset-delete"\|"trial-keep"\|"trial-revert"\|"backups"\|"backup-refresh"\|"backup-restore", key?, value?, root?, target?, id?, nonce }` |
| Índice de Umbriel | `noctalia.state` → `b3l0w_settings_umbriel` | `{ status = "loading"\|"ready"\|"error", total, revision, order, domains, error?, message? }` |
| Estructuras | `noctalia.state` → `b3l0w_settings_structures` | `{ status, root, kind, roots, fields, value, error?, updatedAt }` |
| Trial (B6) | `noctalia.state` → `b3l0w_settings_trial` | `{ active, id?, kind? = "structure"\|"keybinds", target?, seconds?, remainingMs?, expiresAt?, updatedAt }` |
| Backups (B6) | `noctalia.state` → `b3l0w_settings_backups` | `{ status = "loading"\|"ready"\|"error"\|"restoring", list = { id, createdAt, files, targets }, id?, error?, restored? = { id, restored, preBackup }, updatedAt }` |
| Red (P2) | `noctalia.state` → `b3l0w_settings_network` | `{ status = "loading"\|"ready", wifi = { list = { ssid, signal, security, active }, device, connected }, bluetooth = { devices = { address, name }, info = { [clave] = valor } }, rfkill = { list = { id, name, soft, hard }, blocked? }, firewall = { state = "active"\|"inactive"\|"unknown" }, error?, result?, updatedAt }` — **nunca** lleva la contraseña |
| Tailscale (P7) | `noctalia.state` → `b3l0w_settings_tailscale` | `{ status = "loading"\|"ready"\|"error", data = { backendState, version, authUrl, tailnet, magicDns, ips, self = { name, dnsName, os, online, ip }, peers = { id, name, dnsName, os, online, lastSeen, ip }, onlineCount, health }, rootRequired, error?, result?, message?, updatedAt }` |
| Terminal (P9b) | `noctalia.state` → `b3l0w_settings_kitty` | `{ status = "loading"\|"ready"\|"saving"\|"error", values = { <clave> = <valor> }, occurrences = { <clave> = <n> }, fonts = { <familia> }, monoFonts = { <familia> }, fontMissing = <bool>, fontRequested = <familia>, fontResolved = <familia>, lastBackup = <ruta>, error?, result?, saved?, updatedAt }` |
| Teclado (P9a) | `noctalia.state` → `b3l0w_settings_keyboard` | `{ status = "loading"\|"ready"\|"saving"\|"error", catalog = { layouts = { id, desc }, variants = { id, layout, desc }, options = { id, desc }, models = { id, desc }, variantsByLayout }, current = { layout, variant, options, model, repeat_rate, repeat_delay, numlock_toggle, track_layout }, active = { names, active, count }, error?, result?, saved?, updatedAt }` |
| Sunshine (P7) | `noctalia.state` → `b3l0w_settings_sunshine` | `{ status = "loading"\|"ready"\|"error", data = { serviceState = "active"\|"inactive"\|"unknown", version, conf = { capture, encoder, output_name, sunshine_name }, apps = { env, apps = { name, command, image } } }, error?, result?, updatedAt }` — **nunca** credenciales |
| IPC refresh | `noctalia msg plugin b3l0w/settings:service all refresh '{}'` | reprobea el doctor |
| IPC schema | `noctalia msg plugin b3l0w/settings:service all schema '{}'` | carga/retorna el índice cacheado |
| IPC open | `noctalia msg plugin b3l0w/settings:service all open '{"target":"kitty"}'` | valida el target |
| IPC nav | `noctalia msg plugin b3l0w/settings:service all nav '{"page":"umbriel","query":"…","filter":"modified","domain":"input"}'` | publica `b3l0w_settings_nav`; el panel navega |

La allowlist vive en `service.luau` (`local TARGETS`). Un target desconocido se
descarta con log; el panel nunca arma un comando con datos propios.

## Página de Red (P2)

| Acción | Qué manda el panel | Qué hace el service |
|---|---|---|
| abrir / actualizar | `{ action = "network" }` | cinco lecturas en cadena: `nmcli … device wifi list`, `nmcli … device status`, `bluetoothctl devices`, `rfkill list`, `systemctl is-active ufw`; publica el estado |
| escanear wifi | `{ action = "wifi-scan" }` | `nmcli device wifi rescan` y después relee el estado |
| conectar (abierta) | `{ action = "wifi-connect", ssid }` | `nmcli device wifi connect <ssid>` (el SSID va como argumento) |
| conectar (con clave) | `{ action = "wifi-connect", ssid, password }` | escribe `802-11-wireless-security.psk:<clave>` en un archivo **0600** del data dir y corre `nmcli connection up <perfil> passwd-file <archivo>`; borra el archivo al terminar |
| desconectar | `{ action = "wifi-disconnect", ssid }` | `nmcli device disconnect <ifname>` (el device sale de la última lectura) |
| bluetooth | `{ action = "bt-scan"\|"bt-connect"\|"bt-disconnect"\|"bt-pair"\|"bt-forget", address }` | `bluetoothctl --timeout 8 scan on` + `scan off`, o `bluetoothctl --timeout 10 <verbo> <MAC>` con la MAC validada |
| firewall (leer) | `{ action = "firewall-status" }` | `systemctl is-active ufw` + `/etc/ufw/ufw.conf` (`ENABLED=yes\|no`, sin root) |
| firewall (cambiar) | `{ action = "firewall-terminal", verb }` | **abre kitty** con el comando de `ufw`; el panel no ejecuta `ufw` ni `sudo` |

- El **service** es el único que lanza procesos: el panel publica pedidos y
  dibuja el estado. La allowlist de binarios es `NET_BINS` (`nmcli`,
  `bluetoothctl`, `rfkill`, `systemctl`, `kitty`); nada fuera de esa tabla
  llega a un argv, y el argv **siempre** va como tabla (el host ejecuta sin
  `sh -c`).
- La **contraseña** viaja en el pedido (una sola vez), no se guarda en el
  estado del panel y no aparece en ningún argv ni en el log. El canal de
  pedidos (`noctalia.state`) es **memoria del proceso**, sin persistencia a
  disco (`PluginStateStore`, `src/scripting/plugin_state_store.cpp:12-29`). El input del
  panel va enmascarado (`password = true`) y se limpia al enviar: el host
  siembra el buffer solo al crear el control, así que la `key` del input lleva
  un nonce que cambia en cada envío.
- `nmcli` **no** acepta la contraseña por el stdin del plugin: el backend de
  procesos del host (`lib/core/process/process.cpp`) redirige stdout/stderr a
  pipes y deja el stdin del hijo heredado, sin una API para escribir en él. Por
  eso la forma real es `passwd-file` con un archivo 0600 (medido: nmcli 1.58.1-3
  acepta `<setting>.<property>:<secret>` y rechaza el formato roto con
  `missing dot for "<setting>.<property>:<secret>" format`).
- La red con clave necesita un **perfil** de NetworkManager para ese SSID: si
  no existe, el service lo crea **sin secreto** (`nmcli connection add type
  wifi … ssid <ssid>`, con el `key-mgmt` de la red) y lo activa con el
  `passwd-file`.
- Navegación por IPC: `nav {"page":"network","section":"wifi"|"bluetooth"|"firewall"}`.

## Página de Umbriel

| Acción | Qué manda el panel | Qué hace el service |
|---|---|---|
| abrir la página | `{ action = "schema" }` | `b3l0w settings umbriel schema` + `snapshot` (una vez por VM) y publica el índice agrupado por dominio |
| escribir | `{ action = "set", key, value }` | valida `key` contra el set del snapshot, `json.encode(value)` como argv y `b3l0w settings umbriel set <key> <json>`; después re-lee el snapshot |
| reset | `{ action = "reset", key }` | toma el `default` **del snapshot del service** (no del panel) y escribe con `set` |

- Los dominios, las claves y los valores salen del snapshot/schema: el código no
  tiene una sola clave de Umbriel hardcodeada (el gate de `tests/run.sh` lo
  verifica). El label del dominio es i18n (`umbriel.domain.<id>`) con fallback
  al id.
- Una clave con `[` (`window_rule[]`, `input.device[]`) es una **plantilla de
  array**: se muestra con su valor efectivo y badge, pero no se escribe — el
  backend la guardaría como una tabla literal `["window_rule[]"]`.
- Un error de `set` no vacía la lista: el service republica el índice con
  `error = { key, message }` y el panel deja además el mensaje en una franja
  roja; el valor que se ve es el del snapshot re-leído.
- Los `set` son los únicos eventos que escriben: `onChange` del toggle,
  `onDragEnd` del slider y `onSubmit` (Enter) del input. `ui.input` no tiene
  `onBlur` en la API 56, así que no hay submit al perder foco.
- La lista se **pagina** (13 filas por página, `‹ n / m ›`): dentro de un
  `ui.scroll` el host no reparte anchos y clipea las columnas fijas de la fila,
  así que la página fija da columnas alineadas y alto determinista.
- `noctalia msg plugin b3l0w/settings:service all nav '{"page":"umbriel","query":"touchpad","filter":"modified","domain":"input"}'`
  abre la página con búsqueda, filtro y dominio ya aplicados (también lo hace
  `open {"target":"umbriel"}`); no lanza procesos.

## Página de Umbriel: UX de labels y controles (P8b)

La página de Umbriel ya no muestra la clave TOML cruda con inputs de texto:

- **Labels descriptivos es/en** (`lib/umbriel/labels.luau`): diccionario de
  segmentos (`border` → Borde/Border, `duration_ms` → Duración (ms)/Duration
  (ms), `accent_primary` → Acento primario/Primary accent, …), fallback
  humanizado `snake_case`, `M.label(path, lang)` (campo), `M.group(path, lang)`
  (subgrupo padre: `animation.border` → Borde) y `M.description` con pistas de
  curva/efecto/duración/color. El idioma sale de `umbriel.lang` (`en`/`es`).
- **Fila**: nombre descriptivo como etiqueta principal y la clave cruda en
  micro texto debajo; tooltip con clave + pista. La lista se agrupa por
  subgrupo dentro del dominio (encabezados `Border`, `Dialogs`, …) y el
  breadcrumb (`umb:crumb`) muestra dominio y subgrupo de la primera fila; la
  paginación se recalcula por alto de fila + encabezados.
- **Búsqueda** por etiqueta es/en, grupo y clave (multi-término) además del
  path; filtros y reset siguen igual.
- **Controles por type/format del schema** (`lib/umbriel/controls.luau`,
  `schema.luau` copia `format/values/default/type` y `group`):
  `enum`/`values` → `ui.select` (agrega el valor actual si falta);
  `color` → `ui.colorPicker` (`alpha`, `inputs = "full"`, escribe en
  `onChangeEnd` normalizado a `#RRGGBB`/`#RRGGBBAA` — medido con el backend:
  acepta y devuelve los dos); `format: curve` → select con las curvas built-in
  (deduplicadas) + actual; `format: effect` → select con `(ninguno)` (`""`) +
  actual; `int`/`float` con rango → slider; sin rango → input numérico;
  `bool` → toggle; `format: action` → botón `Elegir…` + picker buscable de
  acciones (`actions.luau`, mismo service `actions`, modo manual); `format:
  chord` → input normalizado con `chord.luau`; `regex`/`path`/`pci_address`/
  `output_mode`/string → input. `C.schemaControls = false` conserva los inputs
  del editor de estructuras.
- **Límite medido**: el backend no expone los presets de efecto ni los
  nombres custom de beziers/springs (`get effects.preset` y
  `get animation.beziers` responden `clave desconocida o sin valor`), así que
  el select de efecto queda con `(ninguno)` + el valor actual. El encargo
  listaba 52 nombres de curva con uno repetido (51 únicas); se usa esa lista
  tal cual sin duplicados. Detalle en `bugs.md`.

## P8c — scratchpads con select/picker y keybinds paginados

- **`window_rule[].default_scratchpad`** es un `ui.select` con `(ninguno)`,
  `default` y los nombres reales de `[[scratchpad]]` (`scratchpad[].name` que
  publica el service en `scratchpadNames`, leído con
  `b3l0w settings umbriel get scratchpad` al cargar `window_rule`). Si el valor
  actual no está en la lista se agrega para no perderlo.
- **`scratchpad[].spawn_when_empty`** conserva el input y suma el botón
  **Elegir…**, que abre un picker con las entradas `.desktop` de
  `/usr/share/applications` y `~/.local/share/applications` (service `apps`,
  módulo puro `lib/umbriel/apps.luau`, tope 400 entradas / 64 KiB): muestra
  nombre y comando, filtra por búsqueda, y elegir escribe el `Exec` sin códigos
  de campo (`%u`, `%f`, `%F`, …). El input sigue siendo el fallback.
- **Enums de estructuras**: `controls.luau` ahora usa `ui.select` para todo
  campo con `values` aunque `C.schemaControls = false` (los formatos
  `curve/effect/action/chord` de Umbriel siguen gateados).
- **Keybinds**: la lista se **pagina** (`‹ Página X de Y ›`, mismo patrón que
  la página de Umbriel) según alto real de filas/encabezados, con `revealKey`
  (API 33) en la fila seleccionada; la fila del formulario pasa a
  `formRowH = 44` porque el input del host mide ~44 y con 30 las cajas se
  solapaban. El paginador se recorre completo en `spec_keybinds_page`, que
  verifica que las 80 filas de prueba son alcanzables sin repetirse. Causa
  medida del solapamiento/scroll en `bugs.md` (capturas `/tmp/p8c-kb-before.png`
  y `/tmp/p8c-kb-after2.png`; scratchpad `/tmp/p8c-scratch-after.png`).

## Editor de estructuras (B3a)

`lib/umbriel/structures.luau` es puro: recibe el schema y el valor, y devuelve
raíces, campos, items y operaciones inmutables. `lib/umbriel/structure_page.luau`
dibuja la página; `screen.luau` guarda el **borrador** y publica pedidos.

| Acción | Qué manda el panel | Qué hace el service |
|---|---|---|
| abrir una raíz | `{ action = "structure", root }` | `b3l0w settings umbriel get <root>`; si el backend responde `clave desconocida o sin valor`, publica la raíz **vacía** (`[]`/`{}`), no un error |
| guardar | `{ action = "save-structure", root, value }` | valida la raíz contra el schema, `json.encode(value)` y `b3l0w settings umbriel set <root> <json>`; después re-lee la raíz |
| borrar un item | `{ action = "delete-item", root, value }` | mismo `set` con el bloque ya sin el item (el panel manda el valor completo) |

- **Raíces**: las siete del bloque, validadas contra el schema (`array_of_tables`
  o `map`); si una no está declarada se omite. `keybinds` y `global_shortcuts`
  son B4. Los **campos** de cada raíz salen de `root[].<path>` o
  `root.<name>.<path>`: tipos, `values` de enum, `min`/`max`, `format` y
  `default` viajan del schema; no hay una lista de campos de Umbriel escrita a
  mano. Los campos se agrupan por el primer segmento (`match`, `layout`,
  `default_position`, …) y los planos caen en `general`.
- **Items**: array por índice (`name` → `match.app_id` → índice como label);
  mapa por clave ordenada (`output`, `effects.pool`, `effects.preset`). En un
  mapa el formulario tiene un campo **Nombre** que renombra la clave al guardar.
- **Borrador y guardado**: editar un campo solo cambia el borrador local (aviso
  `Cambios sin guardar` y `Guardar` habilitado); el backend escribe recién en
  `Guardar`. Agregar crea el item con los defaults del schema y también espera
  `Guardar`. Borrar pide confirmación y escribe en el acto.
- **Preservación**: el item editado conserva las claves que el schema no muestra
  (se copia el valor completo y solo se toca el path editado); los campos que el
  item no trae se dibujan con su `default` y no se escriben hasta que cambian.
- **Validación al escribir**: un `int`/`float` fuera de `min`/`max` se
  **clampea** al borde y el campo muestra el valor clampeado (un `int` se
  clampea a entero aunque el borde no lo sea); `inf`/`nan` se rechazan; un `enum`
  solo acepta un valor de sus `values` y el resto es error de campo, sin llegar
  al backend. Mandar un fuera de rango no sirve: Umbriel lo corrige recién al
  cargar y el formulario mostraría un valor que no está en efecto.
- **Salir con cambios**: `Volver`, el close del panel y `nav {page="home"}` con
  `Cambios sin guardar` piden confirmación (`Descartar` / `Cancelar`) igual que
  cambiar de raíz o de item; `Cancelar` deja el borrador y no navega.
- **Mapas**: la lista son las claves; el formulario edita el item. El trial de
  la raíz `output` es B3b (ver abajo) y el picker visual es B3d.

## Trial general y backups (B6)

Guardar cualquiera de las **siete raíces** de estructuras
(`window_rule`, `layer_rule`, `scratchpad`, `workspace`, `output`,
`effects.pool`, `effects.preset`) o de los **dos mapas de atajos** abre una
ventana de **15 s** con **Keep / Go back**.

| Acción | Qué manda el panel | Qué hace el service |
|---|---|---|
| guardar una raíz | `{ action = "save-structure", root, value }` | guarda el valor previo de ESA raíz, hace `set <root> <json>`, publica el trial y cambia el tick a 1 s |
| guardar atajos | `{ action = "save-keybinds"\|"save-global-shortcuts", value }` | idem con el mapa publicado como valor previo |
| Keep | `{ action = "trial-keep" }` | cierra el trial, deja el valor nuevo, borra el trial persistido y vuelve el tick largo |
| Go back | `{ action = "trial-revert" }` | `set <target> <valor previo>` + relectura de la página afectada y cierre del trial |
| listar backups | `{ action = "backups"\|"backup-refresh" }` | `b3l0w settings backup list` y publica la lista normalizada |
| restaurar | `{ action = "backup-restore", id }` | `b3l0w settings backup restore <id>` y publica el resultado con el `pre_backup` |

### El trial

- **Sin `setTimeout`**: `noctalia.setUpdateInterval(1000)` mientras dura el trial
  y `update()` compara `noctalia.nowMs()` con `expiresAt`; al vencer restaura el
  valor previo. Los botones y el IPC comparten las acciones
  (`noctalia msg plugin b3l0w/settings:service all trial-keep` no necesita
  payload).
- **`previous` es el último valor PUBLICADO de esa raíz/mapa**
  (`S.structPrev[root]`, `S.kbKeybinds`, `S.kbGlobal`). Si la raíz nunca se leyó
  no hay valor previo y **no hay trial**: no se puede volver a un valor
  desconocido. Un `set` que falla tampoco abre trial.
- **Banner global**: lo dibuja el shell (`lib/screen.luau`), **no** una página.
  Se ve en Estructuras, Atajos y Backups mientras haya trial, con el
  `kind`/`target`, los segundos restantes, `Keep` y `Go back`. Su alto
  (`tokens.layout.bannerH`) lo descuenta `layout.bodyH()` vía
  `layout.setBanner(...)`, así que **no tapa** el contenido. El borde usa
  `theme.alpha(theme.warnRole(), 0.4)`: `warn` es un **tono**, no un rol, y
  pasarlo a `theme.alpha` hacía que el host descartara el color con un warning
  por tick. La página de estructuras ya **no** dibuja banner: si lo hiciera se
  verían dos.
- **El `previous` no viaja al panel**: el service lo conserva y el panel solo
  recibe `kind`, `target` y los segundos.
- **Persistencia best-effort**: al abrir el trial el service intenta
  `b3l0w settings trial set <json>` (id, kind, target, previous, created_at,
  expires_at) y al cerrarlo `b3l0w settings trial clear`. El **soporte se
  sondea al cargar la VM** (`b3l0w settings trial get`), no solo con
  `onEnable`: una service recargada igual lo sabe. Con el backend B0 (sin ese
  subcomando) el service deja el trial **solo en memoria**, lo avisa con **un**
  log por VM y **no vuelve a lanzar procesos inútiles**. Un trial abierto
  antes de que termine el sondeo **espera** en vez de escribirse a ciegas. No
  hay una segunda ruta de persistencia inventada.
- **Adopción al arrancar**: al habilitar el service (y al volver de una
  suspensión) se lee `trial get`. Un trial **vivo** se adopta con su cuenta
  regresiva; uno **vencido** (la VM estaba caída) restaura el valor anterior y
  borra el archivo. Un flag evita el doble restore.
- **Array vacío**: al borrar el último item de una raíz `array` el service manda
  `[]` y no `{}` (Luau no distingue una lista vacía de un mapa vacío); un mapa
  vacío sigue siendo `{}`. Verificado con `umbriel config validate`:
  `window_rule = []` valida y `window_rule = {}` no.
- **Descarte**: cambiar de raíz o de item con `Cambios sin guardar` pide
  confirmación (`Descartar` / `Cancelar`); `Cancelar` conserva el borrador y no
  publica nada.
- **Contador**: `1 item` / `N items` (`countOne` / `count`).

### La página de Backups

- **Lista a la izquierda, detalle a la derecha**: fecha local, `id`, cantidad de
  archivos y de destinos por backup; el detalle lista los archivos y los
  destinos de la entrada elegida.
- **Restore con confirmación**: el primer click abre la confirmación (que avisa
  que se guarda un backup del estado actual antes de restaurar); el segundo
  confirma; `Cancelar` vuelve atrás.
- **`pre_backup`**: si el backend lo devuelve (B6), la UI nombra el backup del
  estado anterior y ofrece el hint para deshacer. **Con el backend B0 el
  restore no deja red de seguridad** y la UI no promete un undo que no existe.
- **Después de restaurar** el service relee el snapshot, los atajos y los
  presets para que la UI muestre el estado nuevo.
- **Ids validados**: un id con `/`, `\`, `..` o espacios no lanza el proceso
  (`backups.validID`).
- **Estados**: cargando, error (con reintentar), lista vacía y resultado.

## Atajos de Umbriel (B4)

Dos pestañas en una página propia, abierta con `Atajos` en la cabecera de
Umbriel:

- **Keybinds**: lista agrupada por submapa (el `default` primero), con el chord
  y la acción en dos columnas. Formulario con `Chord`, `Action`, `Submap` (input
  más chips de los submapas que ya existen) y los cinco flags del schema
  (`repeat`, `release`, `cooldown_ms`, `allow_when_inhibited`,
  `allow_when_locked`). Agregar/borrar/guardar explícito.
- **Global shortcuts**: `app → id → chord`, con el mismo agregar/borrar/guardar.

Decisiones del bloque:

- **Modelo puro aparte**: `lib/umbriel/keybinds.luau` normaliza el mapa
  (`"Mod+T" = "action"` pasa a tabla), agrupa por submapa, detecta conflictos,
  valida chord/acción vacíos y arma el mapa completo de vuelta. La página
  (`keybinds_page.luau`) sólo dibuja; el service es el único que escribe.
- **Conflicto**: un chord repetido en el MISMO submapa se marca mientras se
  tipea (banner `kb:conflict`) y `Guardar` no publica nada. El mismo chord en
  otro submapa se permite. La comparación ignora mayúsculas (`Mod+T` ≡ `mod+t`),
  porque Umbriel parsea modificadores sin distinguirlas.
- **Flags**: el schema dice que `release` es un **string con `format = action`**
  (la acción al soltar), no un booleano, y que `repeat` default es `true`. Un
  flag en su default no se escribe: `repeat = false`, `cooldown_ms > 0` y un
  `release` no vacío son los únicos que aparecen en el TOML.
- **Preservación**: lo que B4 no conoce viaja en `extra` del borrador y vuelve
  tal cual (campos futuros de un item, una app entera de `global_shortcuts` con
  valor no-tabla). Un valor de `keybinds` que no es string ni tabla se conserva
  en `opaque` y no se lista.
- **Mapa completo**: guardar y borrar publican el mapa entero
  (`save-keybinds` / `save-global-shortcuts`) y el service lo manda con
  `set keybinds <json>` — clave y JSON como argv separado, nunca por shell. Un
  mapa vacío viaja como `{}` y el backend lo acepta (verificado con
  `umbriel config validate -c`).
- **Dos lecturas**: `keybinds` de la VM dispara `get keybinds` y después
  `get global_shortcuts`. `clave desconocida o sin valor` se traduce a `{}` (no
  es error: la clave no está escrita); cualquier otro fallo se publica.
- **Borrador sin escribir**: cambiar de fila reemplaza el formulario y descarta
  el texto tipeado (el mapa no se toca); lo tipeado sólo llega al backend en
  `Guardar`. La limitación está anotada en `bugs.md`.
- **Sin colores ni medidas literales**: `tokens.keybinds` (lista 340, fila 26,
  formulario 30, botón de captura 96) y `layout.keybindsListH/FormH` derivan los
  altos del cuerpo; todo color sale de `theme`.
- **Picker de acciones (B4c)**: la acción se elige de la lista real de Umbriel;
  el input de texto queda como fallback. Sección propia abajo.

## Captura física de teclas (B4b)

El campo `Chord` ya no se escribe a mano: el botón **Capturar** arma la espera y
la combinación se toma del teclado. Aplica a las dos pestañas (`chord` y
`gchord`).

- **Botón y estado**: `kb:capture:chord` / `kb:capture:gchord`
  (`keybinds_page.luau:338-411`). Armado, el botón pasa a **Cancelar**
  (`variant = "primary"`) y debajo del campo aparece `kb:capture-state` con
  `umbriel.keybinds.capturing` («Presioná la combinación… (Escape cancela)»).
  Mientras dura, el input queda `enabled = false` y vacío: lo que se guarda es
  lo que llegó del teclado, no lo tipeado.
- **Ruteo**: `float.luau:15` y `panel.luau:17` mandan `onKey` a `screen.onKey`;
  con `S.kb.capturing` se normaliza y se escribe en `chord` o `gchord` según
  `S.kb.captureTarget`, se marca el borrador sucio y se apaga la captura
  (`screen.luau:1315-1352`). **Guardar no se dispara**: sigue siendo un click.
- **Vía de teclas: `capture_keys` estático** (`plugin.toml:73-491`, 419 chords:
  letras, dígitos, `F1`–`F12`, `Ctrl/Alt/Shift + letra` y sus combinaciones).
  Medido en `wayland-1`: el host entrega el **literal** del manifest
  (`Ctrl+Shift+t` llega como `Ctrl+Shift+t`), así que declarar el chord es la
  decisión de consumir la tecla y una pulsación que no esté en la lista no llega
  nunca al panel. `ui.pixelStream` con `onKeyEvent` no entregó pulsaciones en la
  misma medición: no se usa.
- **Escape**: con la captura armada la cancela; sin captura sigue cerrando el
  panel (B7 intacto). Medido: el host **no entrega** Escape a `onKey` (lo reserva
  para cerrar), así que el botón Cancelar es la salida visible y el camino de
  Escape en el shell queda para cuando el host lo entregue.
- **Qué queda afuera y por qué**: las teclas de edición (`BackSpace`, `Delete`,
  `Return`, `Tab`, flechas, `Home/End/PageUp/PageDown`) porque el panel las
  necesita para sus campos; `Ctrl+c/v/x/z/a/s` (copiar, pegar, cortar, deshacer,
  seleccionar todo, guardar); `Shift+<letra>` (el host entrega la letra en
  minúscula y el par de la lista no coincide, medido); y `Super`, que el host
  nunca entrega a un panel. Un chord que necesite una tecla excluida se sigue
  escribiendo a mano en el input.
- **Normalización pura**: `lib/umbriel/chord.luau` (sin host, sin `ui`) ordena
  `Ctrl, Alt, Shift`, nombra teclas (`Return`, `Escape`, `Left`, `F5`), baja
  letras y dígitos a minúscula, colapsa alias (`esc`→`Escape`, `enter`→`Return`)
  y **rechaza** vacíos, sólo-modificadores y modificadores desconocidos (incluido
  `Super`).
- **Cancelación implícita**: cambiar de pestaña, elegir otra fila o `Agregar`
  desarma la captura (`screen.luau:834, 844, 866`): un chord
  capturado nunca cae en otro formulario.
- **Límite**: la lista de `capture_keys` es estática en el manifest; una tecla no
  declarada (F13+, media keys, símbolos con modificador) no se puede capturar.
  Está anotado en `bugs.md` y en `tests.md`.

## Picker de acciones (B4c)

El campo **Acción** ya no se escribe de memoria: el botón `Elegir…` abre la
lista de acciones de Umbriel con búsqueda. Sólo existe en la pestaña
**Keybinds** (el mapa `global_shortcuts` no tiene campo de acción: es
app → id → chord).

- **Fuente**: `umbriel msg --help` (219 líneas, **194 acciones** en **9 grupos**:
  Apps, Screencasting, Focus, Move & size, Windows, Scratchpad, Workspaces,
  Overview, System), medido en esta máquina. Se ejecuta **sólo en el service**;
  el panel no lanza procesos.
- **IPC `actions`** (`service.luau`): `{ UMBRIEL_BIN, "msg", "--help" }`, argv
  separado sin shell y timeout de 5 s. Publica
  `{ status, groups, actions, error }` en `keys.actionPicker`
  (`b3l0w_settings_actions`). La lista parseada se cachea en la VM: abrir el
  picker otra vez no gasta un proceso.
- **Parseo puro** (`lib/umbriel/actions.luau`): `parse`, `filter`, `groups`,
  `at`, `step`, `label` y el parseo **por tramos** (`lines`, `chunk`, `merge`).
  El formato real tiene dos alineaciones (columna corta y columna ancha) y los
  argumentos siempre empiezan con `<` o `[`: por eso el corte es por el primer
  hueco de 2+ espacios y no por columna fija.
- **Presupuesto de CPU**: el callback de `runAsync` revienta con 2,1 ms de
  parseo (medido: *exceeded its CPU budget*). El callback sólo guarda el texto;
  `update()` procesa **40 líneas por tick** (intervalo 20 ms) y al terminar
  publica `ready` y restaura el intervalo normal.
- **UI** (`keybinds_page.luau`, `pickerView`): ocupa la columna del formulario
  con su mismo alto. Cabecera con contador + `↑`/`↓` + **Escribir a mano** +
  volver, buscador (`kb:pick:input`), aviso de teclas y lista agrupada
  (`kb:pick:group:*`, `kb:pick:row:<acción>`). El resaltado sigue al índice de
  la lista **filtrada**.
- **Teclado**: se filtra tipeando y **Enter en el buscador elige el resaltado**
  (`onSubmit`). Las flechas y Return **no** se declaran en `capture_keys`
  (`plugin.toml:60-63`: declararlas deja al panel sin cursor en sus campos de
  texto), así que el paso arriba/abajo también está como botones y el ruteo de
  `onKey` para `ArrowUp`/`ArrowDown`/`Enter` queda listo por si el host los
  entrega (`screen.luau`, mismo bloque).
- **Escape**: con el picker abierto cierra **el picker**; sin picker sigue
  cerrando el panel (B7).
- **Fallback**: `ok=false` → el picker muestra el error, **Reintentar** y
  **Escribir a mano**; el input de texto del campo sigue disponible. Una acción
  con argumentos (`spawn <cmd...>`) deja el nombre y un espacio en el campo para
  completar los argumentos a mano.
- **Deep link**: `nav { page = "keybinds", query = "..." }` abre el picker ya
  filtrado (lo usa la captura por IPC).

## Tarjetas

| target | acción |
|---|---|
| `kitty` | `kitty` |
| `find` | `find <dir-de-extras> -name '*.lua'` (solo lista los extras reales de LazyVim) |
| `nvim` | `nvim --version` (la versión; nunca `-c`) |
| `luac` | `luac -p <temporal>` (valida la sintaxis antes del rename) |
| `yazi` | `kitty -e yazi` |
| `nvim` | página local `nvim` (P9d, sin proceso al abrir); el botón «Abrir Neovim» es el que hace `kitty -e nvim` |
| `easyeffects` | `easyeffects` |
| `shelly` | `shelly` |
| `sunshine` | página local `sunshine` (P7, sin proceso al abrir; el manager web es `sunshine-open` → `xdg-open http://localhost:47990`) |
| `tailscale` | página local `tailscale` (P7, sin proceso al abrir; `tailscale` lee `status --json`; up/down en terminal si pide root) |
| `btop` | `kitty -e btop` |
| `noctalia` | `noctalia msg settings-open` |
| `umbriel` | página local (sin proceso) |
| `store` | página local de la tienda (016, sin proceso) |

## Archivos

| Archivo | Líneas |
|---|---|
| `plugin.toml` | 493 |
| `float.luau` | 23 |
| `panel.luau` | 25 |
| `widget.luau` | 52 |
| `service.luau` | 5361 |
| `lib/home.luau` | 52 |
| `lib/keys.luau` | 115 |
| `lib/layout.luau` | 251 |
| `lib/prefs.luau` | 13 |
| `lib/screen.luau` | 4531 |
| `lib/theme.luau` | 56 |
| `lib/tokens.luau` | 429 |
| `lib/ui.luau` | 157 |
| `lib/keyboard_model.luau` | 512 | modelo puro: catálogo de XKB (`evdev.lst`), CSV de layout/variante, validacion de las ocho claves y composicion por posicion (P9a) |
| `lib/keyboard_page.luau` | 596 | pagina de Teclado: las ocho claves, el picker con buscador y el boton de ciclar (P9a) |
| `lib/kitty_model.luau` | 452 | modelo puro de kitty: parseo de `kitty.conf` (`clave valor`), edicion linea a linea, validacion de las dieciocho claves, `valueOf`/`rawValue` y parseo de `fc-list`/`fc-match` (P9b) |
| `lib/kitty_help.luau` | 294 | catalogo de ayuda de la pagina de Terminal: descripcion es/en de las dieciocho claves de `kitty.conf` (de `/usr/share/doc/kitty/kitty.conf` y `man 5 kitty.conf`) y etiqueta legible de cada enum, `description`/`label`/`prettify`/`tooltip` (P12d-2) |
| `lib/neovim_help.luau` | 155 | catalogo de ayuda de la pagina de Editor: descripcion es/en de las doce opciones de `options.lua` (de `/usr/share/nvim/runtime/doc/options.txt`) y etiqueta legible de `signcolumn`, `description`/`label`/`prettify`/`tooltip` (P12d-2) |
| `lib/neovim_model.luau` | 759 | modelo puro de Neovim: parseo de `lazyvim.json` (extras + `version`/`install_version`/`news`), edicion **en sitio** del array `extras`, parseo de `options.lua` (las doce claves editables, el resto intacto), edicion linea a linea, el schema de las doce claves y la regla de ids de LazyVim (el `init.lua` es el id del directorio) (P9d) |
| `lib/neovim_page.luau` | 570 | pagina de Editor: el estado (version de nvim, commit de LazyVim, plugins del lock), las doce opciones **paginadas por alto** con su control, las notas en 2 lineas, la lista de extras con buscador y paginador, y los botones Abrir Neovim / Abrir carpeta (P9d/P12d-1) |
| `lib/kitty_page.luau` | 677 | pagina de Terminal: las dieciocho claves de `kitty.conf` **paginadas por alto**, el aviso de fuente faltante como **banner**, el picker de fuentes instaladas y el boton de deshacer (P9b/P12d-1) |
| `lib/backups_page.luau` | 471 |
| `lib/presets_page.luau` | 616 | pagina de Presets con el input de nombre etiquetado (placeholder + tooltip), tooltip de la descripcion de cada preset y estado de error del diff con Reintentar (P12d-1) |
| `lib/umbriel/array.luau` | 175 | modulo puro de las listas (`string_array`/`float_array`): parsea el JSON que escribe el usuario, lo canonicaliza y lo compara por contenido (H-04) |
| `lib/umbriel/schema.luau` | 277 |
| `lib/umbriel/labels.luau` | 628 |
| `lib/umbriel/help.luau` | 972 | catalogo de ayuda es/en: 301 claves escalares con descripcion propia (DESC_ES/DESC_EN), alias de plantilla y `bySuffix` para las 494 del snapshot; `description`/`bySuffix`/`describe` (P12b/P12d-1) |
| `lib/umbriel/taxonomy.luau` | 277 | taxonomia P11: 6 categorias, orden curado de los 16 dominios y de los subgrupos, solo lectura de `input.keyboard.*` y dominio de plantillas |
| `lib/umbriel/pager.luau` | 211 | paginacion por alto y pager `< n / m >` compartidos (P8f) |
| `lib/umbriel/value_labels.luau` | 404 | etiquetas legibles es/en de las 51 curvas (`CURVE_ES/EN`) y los 103 valores enum (`VALUE_ES/EN`), `prettify`, `label`, `curve` y `sourceBadge` (P12c) |
| `lib/umbriel/controls.luau` | 452 | select con etiquetas legibles y valores crudos, slider con tooltip de rango, color compacto, toggles, inputs, action y chord (P8b/P12a/P12c) |
| `lib/umbriel/page.luau` | 1134 | pagina de Umbriel: fila con nombre + **descripcion visible**, tooltip con clave + ayuda + Default/Rango/Opciones, badge de origen corto con tooltip, reset con default, overlay de color y picker de acciones (P12a/P12b/P12c) |
| `lib/umbriel/structures.luau` | 532 |
| `lib/umbriel/structure_page.luau` | 1132 | editor de estructuras: los campos muestran la **descripcion de help.luau** (la clave cruda queda en el tooltip), placeholder «(ninguno)» en los strings vacios, etiqueta del input de nombre y «Elemento N» para items sin nombre (P12d-1) |
| `lib/umbriel/keybinds.luau` | 438 |
| `lib/umbriel/chord.luau` | 199 |
| `lib/umbriel/actions.luau` | 217 | parseo del help de `umbriel msg` + filtro y parseo por tramos (B4c) |
| `lib/umbriel/matches.luau` | 296 | coincidencias existentes + ventanas vivas de `umbriel windows --json` (B3d) |
| `lib/umbriel/apps.luau` | 186 | parseo de `.desktop` para el picker de `spawn_when_empty` (P8c) |
| `lib/umbriel/keybinds_page.luau` | 1141 | pagina de Atajos: el formulario con la **descripcion de cada campo** debajo del nombre, el tooltip con el texto completo y la clave, y el paginador de la lista (P12d-2) |
| `lib/umbriel/keybinds_help.luau` | 64 | catalogo de ayuda de la pagina de Atajos: descripcion es/en de los diez campos del formulario (de la documentacion oficial de Umbriel), `description` (P12d-2) |
| `lib/umbriel/presets.luau` | 424 | modelo puro de los presets: lista ordenada, saneo de secretos, aplanado, diff y etiquetas de los shipped (P9c) |
| `lib/umbriel/backups.luau` | 155 |
| `presets/noctalia/b3l0w.toml` | 715 | preset shipped de referencia: la config de referencia del OS, saneada (B5) |
| `presets/noctalia/macos.toml` | 718 | preset shipped `macOS`: barra arriba, Dock flotante, tema oscuro (P9c) |
| `presets/noctalia/windows-11.toml` | 719 | preset shipped `Windows 11`: taskbar centrada abajo, tema claro (P9c) |
| `lib/noctalia/model.luau` | 368 | modelo puro: secciones, allowlist de claves, parseo del bloque de plantillas y codificacion de valores (P1) |
| `lib/noctalia_page.luau` | 518 | pagina de los huecos del Settings nativo: plantillas, backdrop, brillo y shell avanzado (P1) |
| `tests/noctalia_spec.luau` | 183 | modelo puro de los huecos (P1) |
| `tests/noctalia_page_spec.luau` | 272 | pagina de los huecos: secciones, controles, confirmacion G4 y fallback (P1) |
| `translations/en.json` | 1403 |
| `translations/es.json` | 1403 |
| `tests/run.sh` | 1204 |
| `tests/host_stub.luau` | 195 |
| `tests/home_cards_spec.luau` | 187 |
| `tests/keyboard_model_spec.luau` | 260 | modelo de Teclado: parseo del `evdev.lst`, CSV, validaciones y composicion (P9a) |
| `tests/keyboard_page_spec.luau` | 303 | pagina de Teclado: las ocho claves, el picker y los pedidos (P9a) |
| `tests/service_keyboard_spec.luau` | 258 | service de Teclado: allowlist, lectura, escritura por el backend y ciclo (P9a) |
| `tests/kitty_model_spec.luau` | 316 | modelo de kitty: parseo del `kitty.conf` real, edicion linea a linea, validaciones y `fc-list`/`fc-match` (P9b) |
| `tests/kitty_page_spec.luau` | 483 | pagina de Terminal: las dieciocho claves, el aviso de fuente faltante, el picker y los pedidos (P9b), la **descripcion de cada fila** y el select con **etiqueta legible** que escribe el valor crudo (P12d-2) |
| `tests/kitty_help_spec.luau` | 121 | catalogo de ayuda de Terminal: paridad es/en de las dieciocho claves, una linea y <=120 caracteres, cobertura de cada enum del schema con su etiqueta legible, `description`/`label`/`prettify`/`tooltip` (P12d-2) |
| `tests/service_kitty_spec.luau` | 295 | service de Terminal: allowlist, lectura de fuentes, escritura con backup y recarga, undo y abrir kitty (P9b) |
| `tests/neovim_model_spec.luau` | 273 | modelo de Neovim: el `lazyvim.json` real (11 extras), ida y vuelta byte a byte, el toggle de extras preservando `version`/`install_version`/`news`, el `options.lua` real, la edicion linea a linea y el schema de las doce claves (P9d) |
| `tests/neovim_page_spec.luau` | 401 | pagina de Editor: las doce opciones con su control, el estado real, la vista de extras con buscador y paginador, y los pedidos que publica (P9d), la **descripcion de cada fila** y el select de `signcolumn` con **etiqueta legible** que escribe el valor crudo (P12d-2) |
| `tests/neovim_help_spec.luau` | 90 | catalogo de ayuda de Editor: paridad es/en de las doce opciones, una linea y <=120 caracteres, etiqueta legible de `signcolumn`, `description`/`label`/`prettify`/`tooltip` (P12d-2) |
| `tests/service_nvim_spec.luau` | 263 | service de Neovim: la lectura completa, la allowlist de argv, el toggle de un extra con backup y rename, la escritura de una opcion con `luac -p` antes de renombrar y los botones de abrir (P9d) |
| `tests/service_spec.luau` | 1124 |
| `tests/service_p13b_spec.luau` | 156 | service del bloque P13b-plugin: el reset por `umbriel unset` (con default, sin default, `removed:false` y error del backend) y el set de una lista como array (H-04/H-05) |
| `tests/umbriel_page_spec.luau` | 383 |
| `tests/umbriel_fixture.luau` | 62 | fixture REAL (schema/snapshot de `umbriel 1.0.0`) para P8b |
| `tests/labels_spec.luau` | 69 | labels es/en, grupo padre y fallback (P8b) |
| `tests/taxonomy_spec.luau` | 148 | taxonomia: categorias, los 16 dominios sin repetir, dominios del fixture presentes, claves i18n, orden curado de subgrupos y solo lectura del teclado (P11) |
| `tests/pager_spec.luau` | 139 | paginacion y pager: paginas por alto, grupos, clamp y botones (P8f) |
| `tests/schema_spec.luau` | 123 | campos nuevos, grupos, busqueda por etiqueta (P8b) y por descripcion de ayuda (P12b) |
| `tests/controls_spec.luau` | 269 | control por tipo/formato del schema (P8b), selects con etiquetas legibles/escribe crudo y tooltip de rango del slider (P12c), fila compacta de color y su tooltip con ayuda (P12a/P12b) |
| `tests/page_spec.luau` | 437 | render con fixture real, grupos, breadcrumb, picker, overlay de color, descripcion en la fila, tooltip con Default/Rango/Opciones, selects legibles, badge de origen corto + tooltip y reset con default (P8b/P12a/P12b/P12c) |
| `tests/help_spec.luau` | 120 | cobertura de help.luau sobre las 494 claves reales: paridad es/en, no vacias y <=120 chars, alias/sufijo de plantillas y textos clave (P12b) |
| `tests/value_labels_spec.luau` | 118 | paridad y cobertura de `CURVE_ES/EN` (51) y `VALUE_ES/EN` (los 103 valores enum medidos), `prettify`, `label`, `curve` y `sourceBadge` (P12c) |
| `tests/keybinds_help_spec.luau` | 62 | catalogo de ayuda de Atajos: paridad es/en de los diez campos del formulario, una linea y <=120 caracteres, `description` (P12d-2) |
| `tests/umbriel_keys.luau` | 515 | fixture DATA: las 494 claves reales del snapshot (`umbKeys`) para la cobertura de ayuda (P12b) |
| `tests/structures_spec.luau` | 318 |
| `tests/structure_page_spec.luau` | 867 |
| `tests/matches_spec.luau` | 217 | modelo de coincidencias y fuente viva (B3d) |
| `tests/apps_spec.luau` | 132 | parseo `.desktop`, dedupe, tope y filtro del picker de apps (P8c) |
| `tests/keybinds_spec.luau` | 227 |
| `tests/keybinds_page_spec.luau` | 818 |
| `tests/presets_spec.luau` | 219 |
| `tests/presets_page_spec.luau` | 422 |
| `tests/backups_spec.luau` | 131 |
| `tests/backups_page_spec.luau` | 241 |
| `tests/trial_banner_spec.luau` | 159 |
| `tests/b3_edge_spec.luau` | 198 |
| `tests/spacing_spec.luau` | 112 |
| `lib/network_model.luau` | 344 | modelo puro de Red: parseo de `nmcli`, `bluetoothctl`, `rfkill` y `systemctl` + validaciones (P2) |
| `lib/network_page.luau` | 627 | pagina de Red: wifi, bluetooth y firewall (el firewall solo en terminal) (P2) |
| `tests/network_model_spec.luau` | 171 | modelo puro de Red con las salidas reales medidas (P2) |
| `tests/network_page_spec.luau` | 339 | pagina de Red: pestanas, contrasena enmascarada y firewall read-only (P2) |
| `tests/service_network_spec.luau` | 335 | service de Red: allowlist, argv, timeouts y contrasena por archivo (P2) |
| `lib/audio_model.luau` | 462 | modelo puro de Audio: parseo de wpctl/pactl/pw-dump/easyeffects y validaciones (P3) |
| `lib/audio_page.luau` | 606 | pagina de Audio: dispositivos, codecs y EasyEffects (P3) |
| `tests/audio_model_spec.luau` | 291 | modelo puro de Audio con las salidas reales medidas (P3) |
| `tests/audio_page_spec.luau` | 268 | pagina de Audio: pestanas, volumen/mute/default y EasyEffects (P3) |
| `tests/service_audio_spec.luau` | 271 | service de Audio: allowlist, argv y timeouts (P3) |
| `lib/tailscale_model.luau` | 740 | modelo puro de Tailscale: parseo de `status --json`, prefs, netcheck, Serve/Funnel y avanzadas (P7/P8d) |
| `lib/tailscale_page.luau` | 1260 | pagina de Tailscale: estado, IPs, nodos, preferencias, operator, Serve/Funnel editable (solo loopback, con confirmacion) y avanzadas (P7/P8d) |
| `lib/sunshine_model.luau` | 855 | modelo puro de Sunshine: `sunshine.conf`, `apps.json` CRUD/logs, version y estado (P7/P8d) |
| `lib/sunshine_page.luau` | 942 | pagina de Sunshine: servicio, config, apps CRUD, logs y manager web (P7/P8d) |
| `tests/tailscale_model_spec.luau` | 415 | modelo de Tailscale con la salida real medida + parseServe, puertos/CIDR y flags avanzadas (P7/P8d) |
| `tests/tailscale_page_spec.luau` | 523 | pagina de Tailscale: estado/nodos, acciones, root/login, Serve/Funnel editable/avanzadas y Escape (P7/P8d) |
| `tests/service_tailscale_spec.luau` | 560 | service de Tailscale: allowlist, argv, timeouts, root, terminal, serve/funnel por puertos y avanzadas (P7/P8d) |
| `tests/sunshine_model_spec.luau` | 308 | modelo de Sunshine con conf/apps/version reales, CRUD/logs y audio_sink (P7/P8d) |
| `tests/sunshine_page_spec.luau` | 434 | pagina de Sunshine: config (audio_sink/locale/upnp), apps CRUD/formulario, logs, manager, start/stop (P7/P8d) |
| `tests/service_sunshine_spec.luau` | 462 | service de Sunshine: systemctl --user validado, conf, apps CRUD con rollback, logs (P7/P8d) |

`panel.luau` es el gemelo no declarado del entry flotante: el manifest monta
`float.luau` como `b3l0w/settings:panel` (1100x700 flotante). Existe para un
futuro modo adjunto y compila en las mismas suites; si el modo no llega, se borra.

Los quince archivos de `lib/umbriel/` no hablan con el host (`noctalia`, `ui`):
reciben tokens, tema, traductor y callbacks por el contexto `C`. `labels.luau`,
`pager.luau` y `chord.luau` son puros de punta a punta; `schema`, `controls` y `page`
requieren esos dos módulos hermanos con `require("./...")` (P8b) y el arnés los
expone como globales `labels`/`chordMod` al inlinear. `labels.luau` es además el
diccionario es/en de segmentos y nunca devuelve una clave con puntos como
etiqueta principal.
`structures.luau` es además el único que declara el alcance de raíces; el gate
de claves hardcodeadas de `tests/run.sh` lo excluye a propósito y sigue
aplicando a las páginas y los controles.

| `lib/store.luau` | 293 |
| `lib/updates.luau` | 197 |
| `lib/store_page.luau` | 521 |
| `lib/updates_page.luau` | 465 |
| `tests/store_spec.luau` | 243 |
| `tests/store_page_spec.luau` | 474 |
| `tests/service_store_spec.luau` | 280 |

## Escala de espacio (B5c)

El bug que el usuario veía —dos filas con `Apply`/`Save current` y gaps distintos—
era de sistema: cada página armaba sus filas con números propios. Ahora el
espaciado sale de un solo lugar:

- `tokens.space = { none = 0, hairline = 1, xxs = 2, xs = 4, sm = 6, md = 8,
  lg = 12, xl = 16, xxl = 24 }` y los atajos semánticos `tokens.gap = { inline =
  xs, field = xs, row = sm, section = md, page = lg }`. `hairline`/`xxs` existen
  para los stacks ajustados (título + subtítulo, filas de un `ui.scroll`).
- `lib/ui.luau` suma las primitivas `toolbar` (fila de trabajo, `gap.row`),
  `actions` (botones hermanos, `gap.inline`), `field` (label + control,
  `gap.field`), `section` (bloque de página, `gap.section`), `listRow`
  (`gap.row`, `paddingH = space.md`, `paddingV = space.sm`) y `card`
  (`gap.field`, `padding = space.md`, `radius`). Todas aceptan `props` para la
  geometría (`width`/`height`/`key`/`fill`/`border`/`onClick`) pero fijan el gap.
- La fila `Apply`/`Save current` de Presets es `toolbar` + `ui.spacer` +
  `actions`: aplicar a la izquierda, el nombre y los botones en el bloque de la
  derecha. La confirmación de aplicar/borrar usa la misma `toolbar`.
- Una página no pasa `gap`, `padding`, `margin` ni sus variantes numéricas; `0`
  se escribe `tokens.space.none`. Lo verifica `scripts/check_spacing.py` de la
  skill (excluye el design system: `tokens.luau`, `layout.luau`, `ui.luau`) y
  corre en `tests/run.sh` antes de los chunks.
- Migración B5c: los 11 `gap = 1/2` de `umbriel/page.luau`,
  `umbriel/structure_page.luau`, `umbriel/keybinds_page.luau` y
  `presets_page.luau` pasaron a `tokens.space.hairline`/`xxs` (mismos píxeles,
  ahora nombrados) y `tests/spacing_spec.luau` fija la escala y el spacing de
  cada primitiva.

## Decisiones

- **Geometría derivada**: `tokens.layout` tiene `panelW/panelH/pad/gap/columns/
  rows/cardPad`; `layout.luau` calcula el área interna (1100−2·12 x 700−2·12) y
  el ancho/alto de tarjeta. Las medidas de la página de Umbriel viven en
  `tokens.umbriel` (sidebar 200, fila 40, control 200, badge 96) y las del
  editor en `tokens.structure` (raíces 168, items 208, campo 28); `layout.luau`
  deriva el ancho de la clave/etiqueta y los altos de lista y formulario.
  Ninguna vista repite medidas ni usa `flexGrow` para repartir ancho.
- **Raíz sin `fill`**: el host dibuja la superficie; la raíz declara `width` y
  `height` del área interna. Sin `height` numérico + `max_height`.
- **Colores por rol**: `theme.luau` no tiene ningún hex; el fallback es el
  nombre del rol (`"on_surface"`, `"primary"`), que el host resuelve en el
  render. Verificado en tema claro y oscuro.
- **Compuerta `S.open`**: el watcher de `noctalia.state` no repinta con el panel
  cerrado (la VM del entry sigue viva tras `onClose`).
- **`show_status`**: default `true`; se lee con `getConfig(...) ~= false` porque
  `getConfig` devuelve `nil` cuando el usuario nunca tocó el ajuste.
- **i18n anidada** con paridad exacta es/en; las claves de la home son dinámicas
  (`home.card.<id>.title/desc`) y los labels de dominio son
  `umbriel.domain.<id>`; el gate de `tests/run.sh` verifica que existan.
- **Una sola fuente del contrato de acciones**: `keys.actions` y la tabla
  `ACTIONS` del service; la suite compara las dos listas y el `TOTAL` del
  service spec no cierra si divergen.
- **Alcance explícito, campos del schema**: `structures.luau` declara las siete
  raíces de B3a y valida cada una contra el schema; todo lo que hay adentro
  (campos, tipos, rangos, enums, defaults) se deriva del schema. Es la única
  lista de ids de Umbriel en el plugin y el gate de claves hardcodeadas la
  excluye a propósito.
- **Borrador antes del backend**: el panel edita una copia del item; el service
  recibe el bloque completo solo en `Guardar`/`Borrar`. Un cambio sin guardar
  nunca toca el estado publicado ni el TOML.
- **Espaciado con una sola fuente**: una página no escribe `gap`, `padding` ni
  `margin` numéricos; pide `tokens.gap.*`/`tokens.space.*` o una primitiva
  (`ui.toolbar/actions/field/section/listRow/card`) y `check_spacing.py` falla
  en `tests/run.sh` si aparece un número.

## Verificación

```bash
cd /home/b3low-z3r0/Documents/Github/Plugins/branches/settings
find settings -name '*.luau' ! -path 'settings/types/*' -print0 | xargs -0 -n1 luau-compile --binary
noctalia plugins lint settings/
python3 ~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/check_i18n.py settings/
python3 ~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/check_readme_table.py settings/
python3 ~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/check_spacing.py settings/
bash settings/tests/run.sh          # 51 chunks verdes: 8177 checks, spacing 0
b3l0w plugins build --registry "$PWD"
```

UI en la sesión aislada (`wayland-1`):

```bash
S=~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/noctalia-test-session.sh
$S start && eval "$($S env)"
noctalia msg panel-toggle b3l0w/settings:panel
grim /tmp/settings-umbriel.png
```

El panel mide 1100x700: entra nativo en 1280x720. La sesión headless arranca en
1280x720; para la captura 1920x1080 usá
`wlr-randr --output HEADLESS-1 --custom-mode 1920x1080` y volvé con
`--custom-mode 1280x720`.

## Estado

B1–B6 mergeados en `dev`: shell + home, páginas del schema de Umbriel,
editor de estructuras, keybinds + global shortcuts, presets y trial general
+ backups. **B7 (cierre) mergeado**: panel 1100x700 para entrar nativo en
1280x720, Escape del panel, capturas 1920/1280 y tester final.
**B4b (captura física de teclas) en esta rama**: botón Capturar, ruteo por
`onKey` y `capture_keys` estático; ver la sección de arriba.
**B4c (picker de acciones) en esta rama**: `lib/umbriel/actions.luau`, IPC
`actions`, picker con búsqueda y fallback de texto; ver
«Picker de acciones (B4c)».
Post-MVP: picker visual de ventana/capa (B3d),
tienda b3l0w y actualizaciones.

## Presets de Noctalia (B5)

Página **Presets** (`lib/presets_page.luau`): lista shipped/usuario, detalle y
**diff** contra el state actual, aplicar (reemplazar o mantener overrides),
guardar la config actual como preset propio y borrar los del usuario. Un preset
**shipped es inmutable**: se aplica, no se borra.

- **Preset shipped `b3l0w`** (`presets/noctalia/b3l0w.toml`, 715 líneas,
  428 hojas): sale de `~/.config/noctalia/config.toml` saneado con la MISMA
  regla del backend (`sanitizeDoc`): sin `[wallpaper]`,
  `[plugin_settings.*]`, `[calendar.account.*]`, sin claves
  `secret|token|password|*_key` y sin valores con rutas `/home/`.
- **Presets shipped `macos` y `windows-11`** (P9c,
  `presets/noctalia/macos.toml` y `presets/noctalia/windows-11.toml`): TOML
  completos de Noctalia con el mismo conjunto de secciones que `b3l0w.toml` y
  el mismo saneo, con las tablas medidas de la investigación (P9 §5.2/§5.3):
  `macos` pone la barra arriba (`position = "top"`, `layer = "overlay"`,
  sin espacio reservado), enciende el Dock (`dock.enabled = true`, `radius* =
  16`, `magnification_scale = 1.35`) y el tema en `dark`; `windows-11` pone la
  barra abajo (`position = "bottom"`, `reserve_space = true`, `thickness =
  48`), deja el Dock apagado, el tema en `light`, `shell.corner_radius_scale =
  0.5` y `osd.position = "bottom_center"`. Difieren de `b3l0w.toml` en 36 y 23
  claves; `noctalia config validate` da `✓ Config is valid` en los dos.
- **Etiquetas** (P9c): el id es técnico (`macos`), así que la lista y el
  detalle muestran el nombre legible (`b3l0w`, `macOS`, `Windows 11`) y una
  descripción corta i18n (`presets.desc.*`). El id crudo sigue a la vista en
  el detalle: es el que viaja al backend al aplicar.
- **Dónde lo lee el backend:** `Paths.ShippedPresets` =
  `$B3L0W_SETTINGS_HOME` o `~/.local/state/b3l0w/settings/presets`; **no** es
  el directorio del plugin. El service materializa ahí **los tres** shipped
  (`pluginDir()/presets/noctalia/<id>.toml` -> `<state_dir>/presets/<id>.toml`
  con un único `mkdir -p` + `writeFile`) y compara el texto para no
  reescribirlos: es la única escritura fuera de `pluginDataDir` y es
  idempotente. Si uno falta o falla, los otros se materializan igual y el
  aviso `presets.error.shipped` queda publicado.
- **Validación propia en el backend** (P9c): `noctalia config validate` no ve
  un widget inexistente ni un `bar.<nombre>.position` fuera de enum (medido
  en P9 §5.5), así que `b3l0w settings preset apply` valida el preset antes
  de escribir nada: widget desconocido, `position` inválida, `group:<id>` que
  no existe en los `capsule_group` de esa barra, entrada no-string o `[bar]`
  sin `order` cortan la aplicación con exit 2 y **sin** tocar `settings.toml`
  ni crear backup.
- **Contrato de acciones** (`lib/keys.luau` <-> tabla `ACTIONS` del service):
  `presets`, `preset-show`, `preset-apply`, `preset-save`, `preset-delete`.
  Toda llamada al backend va con argv separado, nunca por shell; el id se
  valida con `presets.validID` (sin separadores de path) y el nombre con
  `presets.validName` (mismo slug que el backend) antes de lanzar el proceso.
- **Diff:** el service lee el TOML del preset (`preset show`) y el state
  efectivo (`noctalia export --json --sanitized`), los aplana a
  `path -> valor textual` y cuenta agregadas / cambiadas / perdidas. Publica
  hasta 200 filas (`truncated` dice cuántas quedaron afuera y la UI lo avisa) y
  enmascara (`***`) todo path sensible. El cálculo corre en el tick de
  `update()`, no en el callback del comando: con cientos de claves ese callback
  se pasa del presupuesto de CPU del host y el diff no llegaba nunca (ver
  `bugs.md`).
- **Aplicar** pregunta **Reemplazar todo** o **Mantener mis overrides**
  (`--keep-overrides`); el resultado publica el backup y si se conservaron
  overrides. **Guardar actual** crea una copia de usuario saneada y la
  selecciona. **Borrar** pide un segundo click y sólo aplica a presets del
  usuario.
- Entradas: botón **Presets** en la cabecera de la home y navegación por IPC
  (`nav {"page":"presets"}`).


## P1 — huecos del Settings nativo de Noctalia

Página **Noctalia avanzado** (`lib/noctalia_page.luau` + el modelo puro
`lib/noctalia/model.luau`): las cuatro secciones del inventario
`docs/research/noctalia-gaps.md`. El service es el único que habla con el
backend; el panel publica pedidos.

| Sección | Hueco | Claves | Estado |
|---|---|---|---|
| Plantillas de usuario | G2 | `theme.templates.user.<id>.{enabled,input_path,output_path,output_path_dynamic,input_path_modes.*}` | editable, clave por clave |
| Fondo / Backdrop | G1 | `backdrop.{enabled,blur_intensity,tint_intensity}` | **solo lectura** (medido: inerte en Umbriel) |
| Pantalla y brillo | G3 | `brightness.ignore_mmids` | editable + enlace a *Servicios* |
| Shell avanzado | G4 | `shell.{disable_mipmaps,shared_gl_context,setup_wizard_enabled}`, `bar.order` | editable **con confirmación** |

- **Dónde entran los datos**: `b3l0w settings noctalia export --json` trae el
  config efectivo (backdrop, `brightness.ignore_mmids`, `shell.*`, `bar.order`)
  y `b3l0w settings noctalia get theme.templates.user` trae el bloque de
  plantillas, que `config-get` imprime como **texto TOML**: el modelo lo
  parsea (`model.parseTemplates`). Los headers del bloque son **relativos**
  (`[nvim]`, `[nvim.input_path_modes]`), no `theme.templates.user.nvim`.
- **Escritura**: `b3l0w settings noctalia set <clave> <json>`; el backend
  escribe el archivo de estado de Noctalia y después hace `config-reload`
  (medido: el md5 de `~/.local/state/noctalia/settings.toml` de la sesión
  aislada cambia y el del usuario no). **Una clave por vez**: el bloque de la
  plantilla no se reescribe entero, así que las claves que el modelo no conoce
  (`compare_to`, `requires_path`, `colors_to_compare`…) quedan intactas
  (medido: tras editar `input_path` el `get` sigue devolviendo el resto).
- **Un string viaja como literal TOML dentro de un JSON string**
  (`model.encodeValue`): el backend pasa el valor tal cual al
  `noctalia msg config-set`, que lo parsea como TOML. Medido: `set` con un
  string sin comillas falla con `invalid TOML value`; con el literal
  (`"\"/ruta/x.lua\""`) escribe bien.
- **Allowlist de escritura**: el service rechaza con
  `noctalia.error.key` cualquier clave que no sea del modelo (nada de
  `wallpaper.enabled` ni rutas libres). Las de G4 exigen `confirm = true` en
  el pedido: sin él el service responde `noctalia.error.confirm` y **no**
  escribe (medido).
- **Confirmación en la UI**: G4 levanta una barra con **Aplicar / Cancelar**
  antes de escribir; el resto de las escrituras van directas y cada fila
  guarda el valor anterior para **deshacer**.
- **Enlaces al Settings nativo**: *Plantillas* → `settings-open templates`,
  *Pantalla y brillo* → `settings-open services`, *Shell avanzado* →
  `settings-open shell`. Son enlaces, no reimplementaciones.
- **El panel nunca lanza procesos**: el service llama al backend con argv
  separado (`b3l0w settings noctalia ...`, `noctalia msg settings-open
  <seccion>`), nunca por shell.

### Límite medido: `[backdrop]` es inerte en Umbriel

`Backdrop::isSupportedForCurrentCompositor()` de Noctalia 5.7.0 es
`m_wayland != nullptr && compositors::isNiri()`
(`src/shell/backdrop/backdrop.cpp:25`): el backdrop **sólo** existe en Niri.
Medido en la sesión `wayland-1` (compositor Umbriel, `niri` no instalado):
tras `config-set backdrop.enabled true` + `config-reload` el log del host
**no** registra ninguna instancia de backdrop (las líneas `[backdrop]` del log
son todas `disabled in config` de arranques anteriores) y el compositor no
toma la clave. Por eso la sección **Fondo / Backdrop** es informativa: muestra
los tres valores y avisa que en Umbriel no hacen nada. Ver `bugs.md`.

## B3d — picker de `match` (ventana y capa)

El campo `match.app_id`, `match.title`, `match.class` y `match.namespace` de las
reglas se elige de una lista con buscador en vez de escribirse a mano. El input
sigue estando al lado del botón **Elegir…**: es el fallback para un valor que
ninguna fuente conoce (una clase X11, un título que todavía no existe).

**Fuentes (medidas, `bugs.md` para los límites):**

| Fuente | Cómo | Qué aporta |
|---|---|---|
| Config | `b3l0w settings umbriel get window_rule` / `get layer_rule` | `match.{app_id,title,class}` y `match.namespace` que ya existen |
| Vivas | `umbriel windows --json`, `umbriel layers --json` | `app_id` + `title` por ventana y `namespace` por capa (`class` no existe en el contrato) |
| Borrador | el item abierto en el editor | el valor que el usuario está escribiendo, primero en la lista |
| Catálogo | — | **no disponible**: `b3l0w list --json` no existe en el CLI 0.5.1 |

El service es el único que lee: cuatro comandos en serie, cacheados por VM
(`loadMatches`, `service.luau`). El panel filtra, agrupa por fuente y escribe el
**borrador**; guardar sigue siendo explícito.

**Archivos:** `lib/umbriel/matches.luau` (modelo puro: dedupe, orden por fuente,
filtro, grupos, índice), `lib/umbriel/structure_page.luau` (botón + `pickerView`
en la columna del formulario), `lib/screen.luau` (estado, filtrado, ruteo de
Escape), `lib/keys.luau` (`matchPicker` + acción `matches`), `lib/tokens.luau`
(tokens `structure.pick*`).

**Escape:** con el picker abierto cierra el picker; sin picker cierra el panel
(host). Enter elige el resaltado y las flechas lo mueven.

**Estilos:** es el patrón del picker de acciones (B4c): encabezado con contador y
acciones, buscador, cuerpo agrupado dentro de un `ui.scroll`, pie con el hint.
No hay estilos duplicados: los tokens son propios pero las primitivas y los
cálculos de ancho son los mismos.

## Tienda b3l0w y actualizaciones (016)

La tienda y la ventana de actualizaciones consumen el contrato del backend 015:
`b3l0w settings catalog apps|plugins|services|system` →
`{"ok":true,"items":[...]}` y `b3l0w settings update check|status|doctor|channel`
→ `{"ok":true,...}`. Si 015 todavía no está mergeado, el falso del arnés fija el
shape y el plugin muestra fallback limpio (`store.error.backend` /
`store.error.list`) sin romper.

- **Tienda** (`lib/store_page.luau`, modelo puro `lib/store.luau`): el catálogo
  llega por categoría con la clave real del CLI (`programs` para los programas,
  `plugins`, `services` y `profiles`; **no** `items`). Cada item tiene su
  identidad de mutación: los plugins y los servicios por `id`
  (`b3l0w/anilist`, `argos`), los programas por nombre. La mutación manda el
  **tipo** y el **id** con `--yes` (`b3l0w settings catalog install <tipo> <id>
  --yes`); `system` es un catálogo de lectura y no se instala desde la tienda.
  Pestañas
  Apps / Plugins / Servicios / Sistema, buscador en memoria (nombre, descripción
  y versión, sin distinguir mayúsculas), lista con nombre, versión y estado,
  detalle con descripción y acciones Instalar / Desinstalar con confirmación de
  dos pasos. Un ítem con `needsSudo` (o `source = "pacman"|"system"`) muestra
  "Abrir en terminal": el panel publica `store-install`/`store-uninstall` con
  `terminal = true` y el service abre `kitty --hold -e b3l0w settings catalog <verbo>
  <name>` con argv separado. El panel **nunca** ejecuta `pacman`, `docker`,
  `sudo` ni `sh -c`.
- **Ventana de actualizaciones** (`lib/updates_page.luau`, modelo puro
  `lib/updates.luau`): se dibuja centrada sobre la página anterior
  (`st:updates` desde la tienda, botón `home:updates` desde la home). Secciones
  Disponibles (`check`), Estado (`status`), Doctor (`doctor`, checks ok/fail con
  resumen) y Canal (`stable`/`edge`, con confirmación antes de cambiarlo).
  "Actualizar" publica `update-check { upgrade = true }` y el service abre
  `kitty --hold -e b3l0w update` (el upgrade real necesita sudo/TTY y no se
  ejecuta).
  Con novedades del último `check`, la home muestra un chip
  (`updates.availableCount`).
- **IPC nuevos** (`lib/keys.luau:54-56`, `service.luau:276-287`): `store`,
  `store-install`, `store-uninstall`, `update-check`, `update-status`,
  `update-doctor`, `update-channel`. El service usa `noctalia.runAsync` con argv
  separado y timeout de 30 s (`STORE_TIMEOUT_MS`). `nav { page = "store", tab?,
  query? }` y `nav { page = "updates", section? }` abren por IPC.
- **Allowlist**: `TARGETS.store` es `{ kind = "page", page = "store" }`; total
  11 targets igual que las 11 tarjetas de la home.
- **Ruteo de Escape**: picker (estructuras/atajos) → ventana de actualizaciones
  → confirmación/página (`store` vuelve a la home) → panel. La ventana de
  actualizaciones recuerda la página desde la que se abrió (`S.upd.back`).
- **Pendiente de integrar (015)**: el shape real de `update status` (la
  ventana pinta los escalares que publique), el alias exacto de
  `update channel <canal>` y la respuesta de `catalog install|uninstall`. El
  service ya invoca `b3l0w settings update channel <canal>` al cambiar y sin
  argumento al leer; si 015 fija otro flag se ajusta solo esa línea.

## Teclado (P9a)

Página propia con las **ocho claves** de `input.keyboard` de Umbriel:

| Clave | Control | Origen |
|---|---|---|
| `input.keyboard.layout` | picker con buscador sobre el catálogo real de XKB (99 layouts) | `umbriel config get` |
| `input.keyboard.variant` | select con las variantes del layout principal | `umbriel config get` |
| `input.keyboard.options` | multiselect con buscador sobre las 247 opciones de XKB | `umbriel config get` |
| `input.keyboard.model` | select con los 186 modelos | `umbriel config get` |
| `input.keyboard.repeat_rate` | slider 0–1000 | `umbriel config get` |
| `input.keyboard.repeat_delay` | slider 0–10000 ms | `umbriel config get` |
| `input.keyboard.numlock_toggle` | toggle | `umbriel config get` |
| `input.keyboard.track_layout` | select `global`/`window` | `umbriel config get` |

Además:

- **Ciclar layout ahora**: botón que llama a `umbriel msg keyboard-layout-next`
  (acción del compositor, no persiste nada).
- El **catálogo real** sale de `/usr/share/X11/xkb/rules/evdev.lst`: lo lee el
  service con `noctalia.readFile` y lo parsea por tramos (el archivo tiene
  ~1030 lineas y el callback del host tiene ~1 ms de CPU).
- La **escritura** va por el backend: `b3l0w settings umbriel set
  input.keyboard.<clave> <json>`, que escribe
  `~/.config/umbriel/b3l0w/input.toml` con backup y suma el include al
  `config.toml` raíz. Después el service recarga con `umbriel msg
  config-reload` y vuelve a leer los valores.
- `layout` y `variant` son CSV: la **posición 1** es el layout principal y la
  **2** el alterno; la variante va en la misma posición que su layout. Cuando
  cambia el layout, el service vacía la variante que ya no corresponde.
- El **layout activo** lo muestra Noctalia (widget y OSD): el plugin no lo
  duplica, sólo informa el del compositor y ofrece el ciclo.
- Lo que **no** hace: instalar layouts, `localectl set-x11-keymap`, exponer
  `keyboard-layout-set N` (no está en el `--help` local), editar los alias de
  Noctalia ni tocar el Settings nativo.

## Audio (P3)

Página propia del plugin (`lib/audio_page.luau`, modelo puro `lib/audio_model.luau`)
con tres secciones: **Dispositivos**, **Códecs** y **EasyEffects**. Es la
13.ª tarjeta de la home y una página local: el panel publica el pedido y el
service es el único que llama a las herramientas.

- **Dispositivos**: salidas y entradas con el nombre legible, el volumen, el
  mute y la marca de default. Los controles son **±5 %**, **silenciar** y
  **usar por defecto**; el hardware (tarjetas) se lista como referencia.
- **Códecs**: el formato, la frecuencia y el estado **en uso** de cada
  dispositivo (los lee `pactl list short`), el códec de bluetooth si hay un
  nodo `bluez_*` (lo lee `pw-dump`) y la **preferencia de códecs de
  WirePlumber**, que es de **solo lectura**: se muestra el valor, el archivo
  donde está y la ruta, con el aviso de que cambiarla pide editar el `.conf`
  y reiniciar WirePlumber. El panel **nunca** escribe esa config ni reinicia
  el daemon.
- **EasyEffects**: estado (corriendo o apagado), preset cargado de entrada y
  de salida, lista de presets con botón **Cargar** y el **bypass global**.
  Con EasyEffects apagado el panel avisa y **no manda** las acciones: el CLI
  de `easyeffects` se cuelga esperando al daemon y el callback nunca
  llegaría.

- **IPC nuevos** (`lib/keys.luau`, `service.luau`): `audio` (lee todo),
  `audio-set` (volumen / mute / default), `ee-preset` (cargar preset),
  `ee-bypass` (bypass global) y `ee-refresh` (relee EasyEffects).
  `nav { page = "audio", section? }` abre por IPC.
- **Allowlist de binarios**: `AUDIO_BINS` suma `wpctl`, `pactl`, `pw-dump` y
  `easyeffects`. El argv va separado (nunca `sh -c`), sin `sudo` y sin nada
  que pida root. Timeouts: **5 s** para las lecturas y **15 s** para las
  acciones.
- **Cruce de fuentes**: el id de `pactl` **no** es el id de `wpctl` (medido:
  el mismo sink de prueba fue 84 en `wpctl` y 258396 en `pactl`), así que el
  cruce es por **nombre de nodo**. El volumen de `wpctl` es un factor lineal
  (1.00 = 100 %): 1.20 se muestra como 120 %.
- **Límites**: no cambia la config de WirePlumber, no reinicia
  PipeWire/WirePlumber, no toca hardware ni kernel, y no administra red (eso
  es P2). El `pw-dump` (200 KB) solo se lanza cuando hay un nodo de bluetooth
  de audio: sin él, no se pide.

## Tailscale y Sunshine (P7)

Dos páginas propias más (`lib/tailscale_page.luau` con el modelo puro
`lib/tailscale_model.luau`; `lib/sunshine_page.luau` con
`lib/sunshine_model.luau`). Las tarjetas `tailscale` y `sunshine` que ya
existían en la home se redirigieron a estas páginas (siguen siendo **13
tarjetas**; `TARGETS.tailscale` y `TARGETS.sunshine` pasan a `kind = "page"`).

- **Tailscale (P7)**: estado del backend (`BackendState`, tono del chip),
  versión, hostname, IPs propias y tailnet desde `tailscale status --json`;
  lista de **nodos** (nombre, IP, SO, chip online/offline, última vez) parseando
  el mapa `Peer` por nodekey y ordenando online primero y luego por nombre.
  **Conectar/Desconectar** publican `tailscale-up`/`tailscale-down`. Medido en
  el equipo: `tailscale status --json` funciona como usuario
  (`BackendState = Running`, 1.106.5), pero `tailscale debug prefs` **no trae
  `OperatorUser`** y el socket `/run/tailscale/tailscaled.sock` es
  `srw-rw-rw- root:root`: las escrituras (`up`/`down`) piden root. El service
  detecta el fallo de permisos (`tailscale_model.rootRequired`) y publica
  `rootRequired = true`; la página muestra el aviso y **Abrir en terminal**
  (`kitty --hold -e tailscale up|down`, argv separado, **sin `sudo`**). Con `AuthURL`
  pendiente (`NeedsLogin`) el botón de login también abre `tailscale up` en
  una terminal.
- **Sunshine (P7)**: estado del servicio (`systemctl --user is-active
  sunshine`), versión (`sunshine --version`; la salida mezcla logs y el modelo
  parsea la línea `Sunshine version:`), configuración de `sunshine.conf`
  (`capture`, `encoder`, `output_name`, `sunshine_name`) y apps de `apps.json`
  (nombre + comando), **todo en solo lectura**. Las credenciales de Sunshine
  **NO se leen ni se muestran**: el service solo abre
  `~/.config/sunshine/sunshine.conf` y `~/.config/sunshine/apps.json` (con
  `HOME` de `noctalia.getenv`). **Abrir manager web** publica `sunshine-open`
  y el service corre `xdg-open http://localhost:47990` (URL fija que pasa
  `allowedUrl`). Con el servicio inactivo se ofrece **Iniciar**
  (`systemctl --user start sunshine`) y **Abrir en terminal**; con el activo,
  **Detener**. Start/stop usan la unidad de **usuario** (medido:
  `systemd --user` activo; no piden root) y el service valida el argv exacto
  con `validSystemctlUser`: `systemctl --user <is-active|start|stop>
  <sunshine|tailscaled>` (cualquier otra forma se descarta antes de ejecutar).
- **IPC nuevos** (`lib/keys.luau:79-83`, `service.luau:389-395`): `tailscale`
  (lee estado), `tailscale-up` / `tailscale-down` (con `terminal = true` abre
  kitty), `sunshine` (lee estado/config/apps; `op = "start"|"stop"` directo o
  `terminal = true` con kitty) y `sunshine-open`. `nav { page = "tailscale" }`
  y `nav { page = "sunshine" }` abren las páginas por IPC.
- **Allowlist**: `TS_BINS = { tailscale, kitty }` y `SUN_BINS = { sunshine,
  systemctl, kitty, xdg-open }` (`service.luau`), argv separado, sin `sh -c`;
  timeouts de **5 s** para lecturas y **15 s** para up/down/start/stop. El
  panel nunca ejecuta `sudo`.
- **Tests**: `spec_tailscale_model` (61), `spec_tailscale_page` (63),
  `spec_service_tailscale` (158), `spec_sunshine_model` (51),
  `spec_sunshine_page` (54) y `spec_service_sunshine` (221); suite **4056 ok /
  0 fallas** con **33 chunks**. Gates `check_spacing`, `check_i18n` (601
  claves, paridad), `luau-compile` y `noctalia plugins lint` verdes.
- **Capturas** (`wayland-1`, plugin cargado desde este worktree):
  `/tmp/p7-tailscale.png` (1280x720), `/tmp/p7-tailscale-1920.png`,
  `/tmp/p7-sunshine.png` (1280x720) y `/tmp/p7-sunshine-1920.png`; revisadas
  sin clipping ni solapamiento del footer. Límites en `bugs.md` (sección P7).

## P8d-1 — administración real de Tailscale y Sunshine

- **Tailscale prefs**: el service lee `tailscale get` (`tailscale-prefs`, 5 s) y
  publica `data.prefs`; `tailscale-set` `{key, value}` arma **una** bandera
  `--<flag>=<valor>` con la whitelist pura de `tailscale_model` (`accept-dns`,
  `accept-routes`, `advertise-exit-node`, `ssh`, `shields-up`, `auto-update`,
  `update-check`, `exit-node-allow-lan-access`, `exit-node`, `hostname`),
  valida hostname (`^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$`, vacío = default del OS) y
  exit-node (`100.x.y.z`, hostname o vacío), y tras el éxito relee `tailscale get`
  + `tailscale status --json`. Si el set falla por permisos publica
  `rootRequired = true` sin insistir y la página muestra la tarjeta de
  desbloqueo operator (comando copiable + terminal con elevator).
- **Allowlist Tailscale**: `validTailscaleArgv` sólo admite `status, version,
  get, ip, netcheck, whoami, exit-node list, serve status, funnel status, ping
  --c 1 --timeout 2s <target>, set --<flag permitida>=..., up, down`; rechaza
  `logout`, `login`, `switch`, `update`, `debug`, `serve reset`, `funnel reset`
  y flags desconocidas o `--accept-risk`. `tailscale-ping` valida el target
  contra los peers o `^100\.\d+\.\d+\.\d+$` (5 s); `tailscale-netcheck` corre
  `netcheck --format json` + la salida humana para el nombre del DERP (10 s).
- **Página Tailscale**: Estado (DNSName, MagicDNS, IPs con copiar, `KeyExpiry`
  con aviso a <15 días, `Health[]`, Conectar/Desconectar con confirmación en
  down, Analizar red, netcheck y resultado de ping), **Preferencias de este
  nodo** (toggles, select de exit node con "Ninguno" + peers
  `ExitNodeOption == true` o deshabilitado "sin exit nodes", input de hostname
  con Enter, fila y tarjeta Operator) y **Dispositivos** (ruta directa/relay,
  Copiar IP, Ping, Copiar DNSName).
- **Sunshine**: `sunshine` acepta `op ∈ start|stop|restart` (confirmación en
  stop/restart desde la UI); `sunshine-conf-set` valida contra `CONF_SCHEMA`
  (15 claves: selects `capture`/`encoder`/`origin_web_ui_allowed`/
  `address_family`/`min_log_level`, toggles `stream_audio`/`controller`/
  `keyboard`/`mouse`/`upnp`/`system_tray`, texto `output_name`/`sunshine_name`/
  `locale`, entero `port` 1029..65514), edita **línea a línea** con
  `sunshine_model.editConf` (reemplaza/agrega, preserva comentarios, orden,
  claves desconocidas y comentario final; no toca prohibidas), guarda backup en
  `~/.local/state/b3l0w/settings/backups/sunshine.conf.<ts>`, escribe con tmp +
  `renameFile` y corre `systemctl --user restart sunshine`; si el restart falla
  restaura el contenido previo, reintenta el restart y reporta error. El link
  del manager es `https://localhost:47990` con aviso de certificado self-signed
  y pairing en el manager. `systemctl --user` acepta `is-active|start|stop|restart`
  (restart sólo `sunshine`).
- **IPC nuevos** (`lib/keys.luau` ↔ `ACTIONS`): `tailscale-prefs`,
  `tailscale-set`, `tailscale-netcheck`, `tailscale-ping`,
  `tailscale-operator-terminal`, `sunshine-conf-set`.
- **Tests**: suite **5240 ok / 0 fallas**; `check_i18n` 720 claves en paridad;
  gates `check_spacing`, `luau-compile` y `noctalia plugins lint`.
- **Límites**: igual que P7, el click real en headless no se verificó; las
  pruebas de escritura de `sunshine.conf` son puras/en mock (`host_stub` con
  `files`/`writes`/`failWrites`), sin tocar el conf real. `apps.json` y logs
  quedan para P8d-2 (implementados); Serve/Funnel sólo lectura en P8d-2.


## P8f — fixes ALTO de la revisión y glyphs (2026-12-15)

- **H-01 labels de estructuras**: `structureContext` pasa `labels` y `lang`
  (`screen.luau`); `fieldRow` usa `labels.label(path, lang)` como etiqueta
  principal, humaniza como fallback (`snake_case` -> palabras) y deja el path
  crudo como micro texto y tooltip (`structure_page.luau`, claves
  `st:field-label:*` / `st:field-path:*`).
- **H-02 + M updates**: `statusRows` aplana el JSON real `{base:{updater,
  available,repo,aur},plugins:[...]}` a filas i18n (repo, AUR, actualizador,
  disponible y resumen de plugins con `update_available`); `availableItem`
  conserva `kind` y `count`; la lista de Disponibles muestra «N paquetes», sin
  `?` cuando no hay `current`, y el botón Actualizar queda deshabilitado sin
  novedades; `doctor` conserva `level` (warn -> `alert-triangle` + tono warn),
  usa key `up:doctor:<i>:<name>` y la ventana pagina la lista con el pager
  común.
- **H-03 tienda**: `service.loadStore` publica `status="error"` con el mensaje
  cuando `catalog` falla; `store_page` muestra la vista de error con Reintentar
  también si un payload viejo trae `status="ready"` + error + lista vacía.
- **Tienda M**: `store.luau` normaliza `version` de catálogo vs
  `installed_version`, `update_available` y `catalog_behind`; la lista y el
  detalle muestran chips «actualización» / «catálogo atrasado» y las dos
  versiones cuando difieren; la lista pagina por alto (pager `st:*`).
- **H-04 pickers paginados**: `lib/umbriel/pager.luau` (puro) concentra
  `paginateRows`/`pagesOf`/`pageOfRange`/`clamp`/`row`; lo usan los 4 pickers
  (acciones en `keybinds_page.luau` y `page.luau`, `match` y apps en
  `structure_page.luau`), la lista de la tienda, la ventana de actualizaciones y
  la lista de atajos de P8c. Cada pagina entra en el alto del contenedor y el
  resaltado sigue siendo alcanzable con el pager.
- **Glyphs**: `store` -> `apps`, `refresh-cw` -> `refresh`, `undo-2` ->
  `arrow-back-up`, `close` -> `x` (todos verificados contra
  `/usr/share/noctalia/assets/fonts/tabler.json`, 5958 glyphs). Gate en
  `tests/run.sh`: extrae `glyph = "..."` y `ui.glyph({ name = "..." })` de
  `settings/**/*.luau` y falla si falta el glyph; si la fuente no existe,
  avisa y saltea.
- **Tests y gates**: suite **5315 ok / 0 fallas** (39 chunks, incluye
  `spec_pager`), `check_i18n` **736 claves** en paridad, `check_spacing`,
  `check_readme_table`, `luau-compile` y `noctalia plugins lint` verdes.
- **Límites**: la captura en `wayland-1` y el click real en headless siguen
  sin verificarse en este bloque (ver `bugs.md`); los payloads reales de
  updates se cubren en `store_spec`/`store_page_spec`.


## P8g — fixes MEDIO de la revisión (2026-12-15)

- **Red**: la tarjeta de contraseña wifi tiene botón **Conectar** (el texto se
  guarda como borrador con `onChange`, Enter sigue enviando y el input se
  recrea con el nonce), hint que menciona Enter/Conectar y error propio
  `network.error.passwordEmpty`; `btRow` lee `bt.info` (chip **Conectado**,
  oculta Conectar/Emparejar según corresponda); la red activa no abre la
  tarjeta de contraseña; wifi y bluetooth paginan con `net:wifi:pager` /
  `net:bt:pager`; el chip de arranque del firewall usa tono propio (`warn`
  si `ENABLED=no`).
- **Audio**: Bypass y Cargar quedan deshabilitados con EasyEffects apagado
  (`enabled = active`, tooltip `audio.ee.disabledHint` y guard en handlers del
  panel y del screen); el cuerpo pagina por secciones con `aud:pager`; el
  estado del codec saliente de `pactl` se mapea a i18n
  (`audio.codec.state.{running,idle,suspended,unknown,other}`).
- **Presets/Backups**: `presetsDiffH(hasConfirm, hasName)` recibe `true` como
  nombre (antes era un global inexistente); la fila `pr:diffhead` descuenta el
  ancho del chip extra; listas de presets y backups paginadas (`pr:list:pager`,
  `bk:list:pager`); `undoHint` sólo aparece si `pre_backup` existe; la vista de
  archivos/destinos se acota a 6 filas con `backups.filesMore`.
- **Keybinds**: el flag `release` es un `ui.select` sobre el inventario de
  acciones del picker (con «(ninguno)») en vez de texto libre; los chips de
  submapa se recortan a 3 + `+N` con tooltip cuando no entran.
- **Noctalia avanzado**: `bar.order` se valida contra el inventario de barras
  (`noctaliaModel.validateBarOrder`: `bar|top|bottom|left|right`, sin duplicados)
  y un nombre desconocido muestra `noctalia.error.barOrder` sin publicar; el
  cuerpo pagina por secciones (`nc:pager`).
- **Estructuras/Umbriel**: `structures.clearPath(item, path)` borra la clave y
  el select `default_scratchpad` manda `nil` para «(ninguno)» (sin guardar un
  espacio); la lista de items pagina (`st:items:pager`); Umbriel muestra
  `umbriel.noResults` cuando la búsqueda/filtro deja el dominio activo vacío
  con `view.total > 0`.
- **Tailscale/Sunshine**: con `rootRequired` no se muestra el botón directo
  Conectar/Desconectar (sólo terminal/desbloqueo); nodos y apps paginan
  (`ts:nodes:pager`, `sun:apps:pager`); pager común extendido con
  `nodeHeight`/`splitBlocks`.
- **Home**: comentarios actualizados a 13 tarjetas en 2x7.
- **Tests y gates**: suite **5357 ok / 0 fallas** (39 chunks), `check_i18n`
  **748 claves** en paridad, `check_spacing`, `check_readme_table`,
  `luau-compile` y `noctalia plugins lint` verdes.
- **Límites**: `release` ofrece nombres de acción del inventario (acciones con
  argumentos se editan por TOML o con el campo Acción); el inventario de
  `bar.order` es la lista de barras conocidas; la captura en `wayland-1` de
  este bloque queda pendiente (ver `bugs.md`).

## P8d-2 — Sunshine apps/logs y Tailscale Serve/Funnel (2026-12-15)

- **Modelo de apps**: `sunshine_model.APPS_SCHEMA` (10 campos confirmados:
  `name`, `cmd`, `working-dir`, `image-path`, `detached`, `prep-cmd`,
  `auto-detach`, `wait-all`, `exit-timeout`, `exclude-global-prep-cmd`),
  `parseApps` devuelve `{ok, env, envRaw, apps, appsRaw}` conservando el objeto
  `env` crudo, `validateApp` da errores por campo (`required`, `length`,
  `newline`, `duplicate`, `value`, `int`, `range`, `bool`, `prep`),
  `upsertApp`/`deleteApp` (índices 1-based) preservan env, apps previas y
  claves desconocidas de la app editada, y `serializeApps` emite JSON legible
  indent 2 con orden canónico. `parseLogs` recorta a las últimas N líneas
  (default 50, tope 300).
- **Service**: `sunshine-app-add`, `sunshine-app-save` `{index, app}` y
  `sunshine-app-delete` `{index}` validan, leen `apps.json`, aplican, guardan
  backup `~/.local/state/b3l0w/settings/backups/apps.json.<ts>`, escriben con
  tmp + `renameFile`, reinician `sunshine` y hacen rollback al contenido previo
  si el restart falla. `sunshine-logs` `{lines?}` lee `sunshine.log` y publica
  `data.logs`. `tailscale-serve-status` corre `tailscale serve status --json` y
  `tailscale funnel status` (allowlist actual: sólo status) y publica
  `data.serve`.
- **Página Sunshine**: sección **Aplicaciones** con lista paginada, botones
  Editar/Eliminar (confirmación), **Agregar aplicación** y formulario con
  validación visible campo por campo (name, cmd, working-dir, image-path,
  detached multilínea, prep-cmd do/undo, toggles y timeout); sección **Logs**
  con límite de líneas, pager y botón Refrescar.
- **Página Tailscale**: sección **Serve / Funnel** después de Dispositivos,
  sólo lectura: “Sin configurar” cuando no hay entradas, filas puerto→destino,
  chip `Funnel público` y botón Refrescar; sin botones de mutación.
- **Tests y gates**: suite **5753 ok / 0 fallas** (39 chunks), `check_i18n`
  **802 claves** en paridad, `check_spacing`, `check_readme_table`,
  `luau-compile` y `noctalia plugins lint` verdes.
- **Límites**: `env` no se edita desde el panel; `serve/funnel` no se mutan
  (P8d-3); el tope de logs es 300 líneas; la captura en `wayland-1` queda
  pendiente: la sesión aislada estaba libre (detenida) al cerrar el bloque y no
  se levantó (ver `bugs.md`).

## P8d-3/4 — Serve/Funnel por puertos y avanzadas (2026-12-15)

- **Modelo Tailscale**: `validPort` (1..65535, normaliza texto), `validServeTarget`
  (solo `http://127.0.0.1:<puerto>`), `serveArgs(kind, port, target?)` →
  `{ kind, "--bg", "--https=<p>", target }`, `serveOffArgs(kind, port)` →
  `{ kind, "--https=<p>", "off" }` (sintaxis medida en `tailscale 1.106.5`:
  `serve/funnel --help`), `validCidrList` (IPv4 CIDRs con octetos ≤255 y prefijo
  ≤32, sin vacios; vacio deja de anunciar), `NETFILTER_MODES` (`on`, `nodivert`,
  `off` según `tailscale set --help`) y `prefArgAdvanced` para
  `advertise-routes`, `netfilter-mode`, `snat-subnet-routes` y
  `stateful-filtering`.
- **Allowlist/service Tailscale**: `validTailscaleArgv` acepta solo los patrones
  exactos de `serve|funnel --bg --https=<p> <loopback>` y `--https=<p> off`
  (rechaza `reset`, archivos/directorios, `unix:`, `--webclient` y flags extra)
  y valida `set` con el modelo. Acciones IPC `tailscale-serve-set`
  `{kind, port, target}` (Funnel exige `confirm=true`), `tailscale-serve-off`
  `{kind, port}` y `tailscale-set-adv` `{key, value}`. **Gate**: si
  `isOperator(prefs, USER)` es falso → `tailscale.error.operator` y no se
  ejecuta; tras exito se releen `serve/funnel status` o `get`+`status`; si
  piden root se publica `rootRequired` sin insistir. Nada de `reset`,
  `logout/login/switch/update`, `--accept-risk` ni `--force-reauth`.
- **Pagina Tailscale**: seccion **Serve / Funnel** con alta por puerto (kind
  serve/funnel, puerto HTTPS y puerto local → loopback), confirmacion
  obligatoria con aviso de exposicion en Funnel y por fila **Apagar** con
  confirmacion; sin operator queda solo lectura + tarjeta de desbloqueo.
  Seccion **Avanzado** (solo con operator): `advertise-routes` con validacion
  CIDR, `netfilter-mode` select, toggles `snat-subnet-routes` y
  `stateful-filtering`, aviso de riesgo y confirmacion antes de publicar.
- **Sunshine**: `audio_sink` agregado a `CONF_SCHEMA` (texto opcional,
  `^[A-Za-z0-9._:%-]+$`), junto a `locale` (texto opcional `ll_CC`) y `upnp`
  (toggle `enabled|disabled` con aviso de red); todo reusa `sunshine-conf-set`
  (backup/rollback) y el schema se dibuja solo.
- **Tests y gates**: suite **6247 ok / 0 fallas** (39 chunks), `check_i18n`
  **832 claves** en paridad, `check_spacing`, `check_readme_table`,
  `luau-compile` y `noctalia plugins lint` verdes.
- **Limites**: no se muto Tailscale real ni `sunshine.conf`/`apps.json` reales
  (todo con fixtures/replies); `serve/funnel` con operator real no se probo
  en el equipo; la captura en `wayland-1` queda pendiente si la sesion no esta
  libre (ver `bugs.md`).


## P9b — Terminal (kitty.conf con las fuentes reales) (2026-12-23)

Suite **7699 ok / 0 fallas** (45 chunks). Gates: `check_spacing` (`OK: spacing`),
`check_i18n` (946 claves, paridad es/en), `check_readme_table`,
`luau-compile` y `noctalia plugins lint` (0 errores, 0 warnings).

La tarjeta **Terminal** de la home (la 1.ª, la de `kitty`) deja de lanzar kitty
directo y abre la **página de Terminal**: las dieciocho claves de
`~/.config/kitty/kitty.conf` que el plugin edita, con las **fuentes que están
instaladas** y un aviso cuando la `font_family` del archivo no lo está.

### Lo que hace

| Clave | Control | Tipo | Rango / valores |
|---|---|---|---|
| `font_family` | picker con buscador | texto | familias de `fc-list` (las instaladas) |
| `bold_font` / `italic_font` | select | texto | `auto` + las familias monoespaciadas |
| `font_size` | slider | float | 6.0 – 24.0 (step 0.5) |
| `cursor_shape` | select | enum | `block`/`beam`/`underline` |
| `cursor_blink_interval` | slider | float | 0.0 – 1.0 |
| `disable_ligatures` | select | enum | `never`/`always`/`cursor` |
| `background_opacity` | slider | float | 0.0 – 1.0 (step 0.05) |
| `dynamic_background_opacity` | toggle | bool | `yes`/`no` |
| `window_padding_width` | slider | int | 0 – 24 |
| `scrollback_lines` | slider | int | 0 – 200000 |
| `scrollbar` | select | enum | 6 valores de kitty |
| `tab_bar_style` | select | enum | `fade`/`slant`/`separator`/`powerline` |
| `tab_bar_edge` | select | enum | `top`/`bottom`/`left`/`right` |
| `confirm_os_window_close` | select | int | `-1` (nunca) / `0` (siempre) / `1` |
| `hide_window_decorations` | select | enum | 4 valores de kitty |
| `open_url_with` | texto | texto | comando |
| `url_style` | select | enum | 6 valores de kitty |

- **Aviso de fuente faltante**: si la `font_family` del archivo no está
  instalada, la página avisa con la resolución de `fc-match` ("*JetBrainsMono
  Nerd Font* no está instalada; kitty está dibujando con *Noto Sans Mono*").
  En esta máquina es exactamente el caso: la fuente del archivo no existe.
- **Fuentes reales**: la lista sale de `fc-list` (las instaladas), no de lo que
  diga el archivo. La lista monoespaciada es la EXACTA de
  `fc-list :spacing=100 family` (37 familias acá). El toggle del picker
  cambia entre las dos.
- **Escritura línea a línea**: se conservan comentarios, separadores ASCII,
  orden y claves desconocidas. Las claves duplicadas se actualizan en **todas**
  sus apariciones y la página avisa el conteo ("2 ocurrencias").
- **Backup + deshacer**: antes de escribir se guarda
  `~/.config/kitty/kitty.conf.bak-<fecha>` (el naming que ya usa el usuario) y
  la página ofrece **Deshacer el último cambio**.
- **Recarga**: tras escribir se corre `kitten @ load-config` (funciona porque
  `allow_remote_control yes` está en `kitty.conf:178`). Si no hay kitty vivo
  o falla, **no es un error**: `auto_reload_config` (0.1 s) recarga solo.
- **Abrir Kitty**: botón en la cabecera; es el único que lanza el proceso
  (`kitty` a secas, sin `--hold` porque es interactiva).

### Lo que NO hace

- No toca `themes/noctalia.conf` (lo genera Noctalia) ni las plantillas de
  Noctalia.
- No cambia `allow_remote_control` ni `auto_reload_config`.
- No edita los `map` (keybinds), los colores ni el `include`.
- No escribe claves fuera de las dieciocho de la tabla.

### La página lo consume otro módulo así

| Página | Estado | Forma |
|---|---|---|
| Terminal (P9b) | `noctalia.state` → `b3l0w_settings_kitty` | `{ status = "loading"\|"ready"\|"saving"\|"error", values = { <clave> = <valor> }, occurrences = { <clave> = <n> }, fonts = { <familia> }, monoFonts = { <familia> }, fontMissing = <bool>, fontRequested = <familia>, fontResolved = <familia>, lastBackup = <ruta>, error?, result?, saved?, updatedAt }` |
| Editor (P9d) | `noctalia.state` → `b3l0w_settings_nvim` | `{ status = "loading"\|"ready"\|"saving"\|"error", nvimVersion = <v>, lazyvimSha = <sha>, plugins = <n>, active = { <id> }, available = { <id> }, options = { <clave> = { value, raw, line } }, lastBackup = <ruta>, error?, result?, saved?, updatedAt }` |

Acciones: `kitty` (leer), `kitty-set` (escribir una clave),
`kitty-undo` (restaurar el backup) y `kitty-open` (lanzar kitty).

## P9d — Editor/Neovim (LazyVim: extras y `options.lua`)

La tarjeta `nvim` de la home abre la **página de Editor**: el estado real de
Neovim/LazyVim y las dos cosas que se pueden tocar desde el panel, los
**extras** de `lazyvim.json` y las **doce opciones** de `options.lua`.

- **Estado (lectura)**: la versión de Neovim (`nvim --version`), el commit de
  LazyVim que fija `lazy-lock.json` (`855de226…`), cuántos plugins bloquea el
  lock (48), los extras activos (11) sobre los disponibles (**115**, medidos
  del directorio real de extras de LazyVim) y el valor de cada opción.
- **Extras**: la lista real sale de
  `~/.local/share/nvim/lazy/LazyVim/lua/lazyvim/plugins/extras` (115 archivos
  `.lua`). El id es la ruta relativa sin `.lua`, con `/` → `.` y el prefijo
  `lazyvim.plugins.extras.`, **igual que LazyVim** (`util/extras.lua:68`): el
  `init.lua` de un directorio es el id del **directorio**
  (`lang/typescript/init.lua` → `lang.typescript`). La lista se filtra con un
  buscador local (no vuelve a preguntar al service) y se pagina.
- **Opciones**: las doce claves editables son `number`, `relativenumber`,
  `cursorline`, `ignorecase`, `smartcase`, `undofile`, `splitright`,
  `splitbelow`, `signcolumn`, `scrolloff`, `sidescrolloff` y `updatetime`. El
  valor sale del **archivo**: si la clave no está en `options.lua`, la página
  muestra «(no fijado)» y no inventa un default.
- **Escritura segura**: el service saca un backup con fecha, escribe a un
  temporal, valida la sintaxis con **`luac -p`** y recién ahí renombra. Si
  `luac` se queja, el archivo bueno sigue intacto y el temporal se borra.
  Para `lazyvim.json` se edita **en sitio** (se preservan `version`,
  `install_version`, `news`, el orden, el indent y la ausencia de salto final).
- **Botones**: «Abrir Neovim» (`kitty -e nvim`), «Abrir carpeta»
  (`kitty -e yazi ~/.config/nvim`) y «Abrir lazyvim.json»/«Abrir
  `options.lua`» (`kitty -e nvim <archivo>`).

**Fuera de alcance**: `lazy-lock.json` (los plugins se instalan con
`:Lazy sync`), los plugins, el LSP, los temas (los pone Noctalia), los keymaps
y los formatters.


## P11 — taxonomía de la página de Umbriel (producción)

La página de Umbriel (494 escalares en 16 dominios) se organiza con una
**taxonomía pura** (`lib/umbriel/taxonomy.luau`) en vez del orden alfabético
de los ids crudos. Diseño completo en
`docs/plans/p11-umbriel-settings-ia.md`.

- **Sidebar con 6 categorías** (caption arriba de sus dominios):
  **General** (`general`, `workspaces`, `events`, `screencast`), **Apariencia**
  (`appearance`, `colors`, `effects`), **Animación** (`animation`), **Entrada**
  (`input`), **Distribución** (`layout`, `overview`, `hot_corners`) y
  **Reglas y plantillas** (`window_rule[]`, `scratchpad[]`, `workspace[]`,
  `layer_rule[]`). El orden de dominios dentro de `index.order` es el de la
  taxonomía; un dominio que la tabla no conoce va al final, por id.
- **Nombres y descripciones**: cada dominio tiene nombre es/en
  (`umbriel.domain.*`) y una línea de descripción
  (`umbriel.domain.intro.*`) debajo del breadcrumb; las categorías llevan
  `umbriel.category.*` y la de plantillas su bajada
  (`umbriel.category.rules.hint`).
- **Subgrupos con orden curado** (`GROUP_ORDER`, relativos al dominio): la
  raíz primero, después el orden de la tabla (en `animation`: raíz →
  `windows_in` → `windows_out` → … → `scratchpad`; en `input`: raíz → `focus`
  → `cursor` → `mouse` → `touchpad` → … → `keyboard` → `device[]`; en
  `hot_corners`: `top_left`, `top_right`, `bottom_left`, `bottom_right`); lo
  que no está en la tabla cae alfabético al final. Dentro del subgrupo las
  filas siguen por clave. Los encabezados usan `labels.groupLabel` con
  nombres curados (29 es / 25 en) y fallback a los segmentos.
- **Plantillas agrupadas** en la categoría final, con su badge y botón
  `Editar` de siempre.
- **`input.keyboard.*` es sólo lectura acá**: badge «sólo lectura», sin
  control ni reset, y botón **Abrir Teclado** que salta a la página Teclado
  (P9a), editor único de esas 8 claves (`C.onKeyboard` en `screen.luau`).
  Las 494 filas siguen visibles y buscables.
- **Alto**: la descripción (`domainDescH`) y la bajada (`categoryHintH`)
  descuentan de `layout.umbrielListH(errorH, extraH)`; `sidebarRowH` 24 y
  `sidebarCatH` 14 para que los 16 dominios + 6 captions entren también con
  el banner del trial.
- **Búsqueda y filtros** no cambian de motor (`matches.luau`); los resultados
  conservan el orden de la taxonomía.
- **Gate**: `run.sh` exige las claves i18n de categorías e intros y exime a
  `taxonomy.luau` y `labels.luau` del gate de «clave de Umbriel hardcodeada»
  (son la tabla de orden y el diccionario de nombres, no leen el schema).

## P12a — picker de color usable (fila compacta + overlay)

El dominio `colors` (37 filas) era inutilizable: cada fila dibujaba un
`ui.colorPicker` de ~170 px dentro de una fila de 40 px, así que los pickers
se apilaban encima de las filas siguientes (`ux-colors.png`). Ahora la fila
es compacta y el picker vive en un **overlay** con un solo control.

- **Fila compacta** (`lib/umbriel/controls.luau`, `colorRow`): `ui.row` de
  `U.colorRowH` (30) con `key = "umb:color:<clave>"`, muestra `18×18`
  (`U.colorSwatch`) con `fill` = **el hex del dato** (no un rol: el color
  configurado es dato), el hex en `#RRGGBBAA` mayúsculas o `—`, y un glifo
  `palette` de edición. Es clickeable (`C.onColorOpen(row)`) y su tooltip
  lleva la clave + la descripción (`labels.description`).
- **Overlay** (`lib/umbriel/page.luau`, `colorView`, patrón `pickerView`):
  reemplaza la lista mientras está abierto. Encabezado con botón de volver,
  nombre, clave y descripción; **un solo `ui.colorPicker`** de
  `min(U.colorPickerW = 420, contentW)` con `alpha`, `inputs = "full"`,
  `value` = borrador y `swatches` = los colores de la paleta ya resueltos
  por el host (`theme.swatches()`, máximo 16, sin duplicados, `nil` si no
  hay al menos dos hex); línea **Actual** / **Por defecto**; botones
  **Aplicar** (`umb:color:apply`) y **Cancelar** (`umb:color:cancel`); y la
  pista de uso (`umbriel.color.hint`).
- **Nada se escribe hasta Aplicar**: `onChange` sólo mueve el borrador
  (`S.umb.color.value`); `onColorApply` normaliza con `M.normalizeColor`, y
  si el hex es inválido deja el banner `umbriel.error.invalid` **sin**
  cerrar el overlay; si es válido publica `set` y cierra. Cancelar no
  publica.
- **El overlay se cierra** al cambiar de dominio, al buscar, al filtrar, al
  resetear, al volver a la home y al abrir la página de Umbriel.
- **La fila de estructuras no cambia**: `schemaControls = false` sigue con
  su input de texto (el picker es sólo de la página de Umbriel).
- **Tokens nuevos**: `colorRowH` 30, `colorSwatch` 18, `colorPickerW` 420
  (`lib/tokens.luau`).
- **i18n**: `umbriel.color.{title,edit,current,default,apply,cancel,hint}` en
  es/en, con paridad exacta.

## P12b — descripciones y ayuda para todas las settings de Umbriel

Cada fila de la página de Umbriel dice **qué hace** la opción y no sólo su
nombre: la segunda línea es una descripción de una línea, y la clave cruda pasó
al tooltip.

- **Catálogo** (`lib/umbriel/help.luau`, puro): `DESC_ES`/`DESC_EN` con
  **301** claves escalares (todas las del snapshot sin `[]`), una línea cada
  una (≤120 chars), en español e inglés con las mismas claves. Las **193** de
  plantilla (`window_rule[]` 89, `scratchpad[]` 38, `workspace[]` 37,
  `layer_rule[]` 8, `input.device[]` 21) se resuelven por **alias** (se quita
  `dominio[].` y se busca la clave suelta: `workspace[].layout.gap` →
  `layout.gap`) o por **sufijo** (`SUF_ES`/`SUF_EN`: `blur`, `default_*`,
  `match.*`, `title_bar_*`). `description(key, lang)` busca exacta y cae al
  otro idioma; `bySuffix(key, lang)` prueba el último segmento y los dos
  últimos; `describe` = `description` o `bySuffix`.
- **Fuentes (sin inventar)**: comentarios de `/usr/share/umbriel/config.toml`
  y las tablas *Key / Default / Description* de
  `https://docs.noctalia.dev/umbriel/` (appearance, animation, input,
  layout*, pointer-and-focus, tab-groups, title-bars, window-rules*,
  layer-rules, effects, configuration, scratchpads, workspaces*). El dump
  quedó en `docs/research/umbriel-docs/` (gitignored).
- **Fallback genérico** (`page.luau`, `helpText`): si `help.describe` es nil
  se arma con `C.tr` según `row.type`: `umbriel.help.bool|number|enum|color|text`
  con `{ name }`. Nunca vacío.
- **Fila** (`page.luau`, `scalarRow`): línea 1 nombre descriptivo, línea 2
  descripción (`tokens.font.micro`, `theme.muted()`, `maxLines = 1`); la clave
  ya no se dibuja como línea. `rowTooltip` arma clave + descripción +
  `Default: X` (`umbriel.help.default`), `Rango: min–max` (`.range`) y
  `Opciones: a, b, c` (`.options`) según lo que traiga la fila del schema.
- **Color**: `controls.luau` `colorRow` y `page.luau` `colorView` usan
  `help.describe` (con fallback `umbriel.help.color`) en vez de
  `labels.description`.
- **Búsqueda por descripción**: `schema.luau` suma `help.describe(key, "es")`
  y `help.describe(key, "en")` al haystack de `matches`, así que buscar
  «desenfoque», «esquinas» o «retardo» encuentra filas aunque la etiqueta no
  lo diga.
- **Fixture**: `tests/umbriel_keys.luau` guarda las 494 claves reales del
  snapshot (`b3l0w settings umbriel snapshot`, 2026-12-28) como DATA medida.
- **i18n**: `umbriel.help.{bool,number,enum,color,text,default,range,options}`
  en es/en; `run.sh` las exige y verifica que `.bool`/`.options` estén
  traducidas.
- **Gate**: `help.luau` queda exento del gate de «clave de Umbriel
  hardcodeada» (es el diccionario de descripciones, igual que `labels`).

## P12c — controles y valores intuitivos

- **Módulo puro** (`lib/umbriel/value_labels.luau`): `CURVE_ES`/`CURVE_EN`
  con las 51 curvas de `controls.M.CURVES` (`easeinsine` → «Entrada · seno» /
  «Ease in · sine», `defaultspring` → «Resorte por defecto»), `VALUE_ES`/`VALUE_EN`
  con los 103 valores enum medidos con `umbriel config schema --json`
  (`forced` → «Forzado», `popin` → «Aparecer (pop-in)», `on_overflow` → «Al
  desbordar»), `prettify` (fallback `snake_case`/`camelCase` → «On overflow»),
  `label(value, lang)`, `curve(value, lang)` y `sourceBadge(source)` (basename
  sin `.toml`: `b3l0w/input.toml` → `input`; `full` conserva el original).
- **Selects** (`controls.luau`, `selectModel`): el label visible sale de
  `valueLabels` en es/en; el valor que se escribe sigue siendo el crudo
  (`model.values[index]`) y, si el host no manda índice, se busca por la
  etiqueta visible. `effect` conserva los presets crudos + «(ninguno)».
  `C.lang` decide el idioma; sin `lang` usa inglés.
- **Slider**: el `ui.row` que envuelve slider + valor lleva
  `tooltip = C.tr("umbriel.control.range", { min, max })`.
- **Badge de origen** (`page.luau`, `badge`): tono y badge usan el nombre corto
  (`noctalia`, `config`, `noctalia-shaders`, `input`) y el tooltip conserva el
  archivo completo (`umbriel.badge.source`: «Viene de {file}» / «From {file}»).
  Los badges sin fuente (huérfano/plantilla/solo lectura) mantienen su texto
  como tooltip por defecto.
- **Reset**: tooltip `umbriel.resetDefault` con el default formateado
  («Restablecer al valor por defecto (0.3)»); el botón sólo aparece si hay
  default y la fila no es plantilla/solo lectura.
- **Textos**: `umbriel.search` → «Buscar ajustes…» / «Search settings…»;
  `umbriel.count` → «{count} ajustes» / «{count} settings».
- **Gate**: `value_labels.luau` entra en `UMBRIEL` y en el alias `valueLabels`
  de `run.sh`; `run.sh` exige `umbriel.control.range`, `umbriel.badge.source`
  y `umbriel.resetDefault` en paridad y con su idioma real.
- **Captura**: sesión aislada `wayland-1` (ver `bugs.md`), dominios `animation`
  y `general`.

## P12d-1 — revisión visual de páginas (sólape con el pie, textos cortados y campos crudos)

La revisión visual (capturas de `wayland-1` en
`~/.hermes/profiles/coding/cache/scratch/p12-ux-capturas/`) encontró siete
páginas con el mismo tipo de problema: **contenido que se pasa del alto del
cuerpo**, **textos de ayuda cortados a una línea** y **el formulario de
Estructuras mostrando la clave cruda**. Este bloque lo cierra sin tocar el
backend.

- **Terminal (kitty)**: las cinco secciones (18 claves) colgaban de una columna
  con `height = bodyH()` y la última («Scrollbar, history and tabs») se
  dibujaba **encima del pie**. Ahora las secciones se reparten por alto
  medido con `pager.splitBlocks` (`lib/kitty_page.luau:596`) y el pager
  `‹ n / m ›` va al final; **una sección no se parte a la mitad**. La medición
  era el problema de fondo: `pager.nodeHeight` leía `node.__name`, un campo
  que **solo existe en el stub de los tests**; el host real expone el tipo en
  `node.type` (`lib/umbriel/pager.luau:87`), así que cada bloque medía 40 px
  y las cinco secciones caían en una sola página. Además el alto de una
  etiqueta no es `fontSize + 4` sino **la línea real del host**, medida en
  `wayland-1` (13 → 20, 11 → 17, 10 → 15 px):
  `lib/umbriel/pager.luau:92`. El aviso de
  fuente faltante pasó de texto plano a **banner con glifo** (`kt:banner` +
  `kt:banner-label`, `lib/kitty_page.luau:396-427`) y queda arriba de todo, con
  el texto completo en el tooltip. El botón de deshacer sigue primero.
- **Editor (nvim)**: las doce opciones, las dos notas y el botón de Extras
  colgaban de una sola columna y abajo se solapaban con la nota del tema y con
  el pie. Ahora las doce opciones se paginan por alto medido
  (`lib/neovim_page.luau:291-327`) y las **dos notas van en 2 líneas con alto
  propio** (`nvim.options.hint`, `nvim.theme.note`, `tokens.nvim.note2H = 34`)
  con el texto completo en el tooltip. Nada pasa de `bodyH()`.
- **Noctalia**: la descripción de la pestaña activa se cortaba («Your templates
  are edited one key at a time. Keys No…»). Va en **2 líneas con alto propio**
  (`nc:tab-desc`, `lib/noctalia_page.luau:328`,
  `tokens.noctalia.descH = 30`) y tooltip; las notas de cada
  sección usan el mismo alto. El corte **no era del alto**: dentro de un
  `ui.scroll` el host recorta la etiqueta a ~250 px (medido en `wayland-1`),
  así que la nota se dibuja **fuera del scroll del cuerpo**
  (`lib/noctalia_page.luau:484-495`) y se lee entera.
- **Teclado**: la ayuda de «Track layout» («global follows the window, window
  changes…») se cortaba al lado del select. Ahora va en **2 líneas con alto
  propio** (`kb:track-hint`, `lib/keyboard_page.luau:541-559`,
  `tokens.keyboard.trackRowH = 44`) y tooltip con el
  texto completo.
- **Atajos de Umbriel**: la ayuda inferior («Chord: Mod+T, Mod+Shift+S…») se
  cortaba con `maxLines = 1`; va en **2 líneas con alto propio** (`kb:hint-row`
  / `kb:hint`, `lib/umbriel/keybinds_page.luau:1021-1035`,
  `tokens.keybinds.hintH = 30`) y tooltip. El input «Cooldown
  (ms)» ahora tiene **placeholder `0`** y el tooltip
  `umbriel.keybinds.cooldownHint`.
- **Presets**: el input de nombre para «Save current» era un rectángulo vacío
  sin pista: ahora tiene **etiqueta** (`presets.saveNameLabel` → «Nombre» /
  «Name»), **placeholder** (`presets.savePlaceholder`) y tooltip; «Apply» lleva
  el tooltip `presets.applyHint`; la descripción de la lista de presets vive en
  el **tooltip** de la fila. El estado «Computing changes…» **ya no queda
  colgado**: el service envuelve el diff en `pcall` (`service.luau:5156-5163`)
  y, si falla, publica el error; la página lo muestra con el texto
  `presets.diffError` y un botón **Reintentar** (`pr:diff-retry`, `lib/presets_page.luau:536-548`).
- **Estructuras**: los campos del formulario mostraban la **clave cruda**
  (`allow_shortcuts_inhibit`, `backdrop_effect`, `blur_client_requests`). Ahora
  la línea de abajo muestra la **descripción del catálogo de ayuda**
  (`help.luau`,
  `st:field-desc:<clave>`, `lib/umbriel/structure_page.luau:396-410` y
  `480-512`) y la clave cruda pasa al **tooltip**. La fila del campo creció a
  **36 px** (`tokens.structure.fieldRowH`,
  `lib/umbriel/structure_page.luau:486`): con 28 px la descripción se solapaba
  con el nombre del campo siguiente.
  Los strings vacíos («Backdrop effect») llevan el placeholder **«(ninguno)»**,
  el input de nombre del item/mapa tiene etiqueta (`st:name-label`) y un item
  sin nombre ni `app_id` se lista como «Elemento N» (`umbriel.structure.itemN`,
  `lib/umbriel/structure_page.luau:226-240`)
  en vez del índice crudo.
- **Ayuda**: `help.luau` suma la entrada `match.app_id` en es/en (la que faltaba
  para que la descripción de ese campo saliera del catálogo y no del fallback).
- **Dos errores de runtime que deshabilitaban el panel** (los encontró la
  sesión real, no los specs):
  - `presets_page.luau:409` usaba `theme.muted()` sin declarar `theme` en esa
    función: el global no existe y el callback del `state watch` moría con
    «attempt to index nil with 'muted'». Ahora `actionsView` declara
    `local theme = C.theme` (`lib/presets_page.luau:394`).
  - `PR_DIFF_TICK_MS` estaba declarado **dentro** de `installShipped` y lo usaba
    `showPreset`, otra función: leía `nil` y
    `noctalia.setUpdateInterval(nil)` era un error en runtime
    (`service.luau:1652`). La constante ahora vive a nivel de módulo
    (`service.luau:1499`).
  Con los dos errores, el host «plugin disabled: hit too many errors» y la
  página de Presets se quedaba en «Reading presets» para siempre.

### Claves i18n nuevas

| Clave | es | en |
|---|---|---|
| `umbriel.structure.itemN` | «Elemento {n}» | «Item {n}» |
| `umbriel.keybinds.cooldownHint` | «Espera antes de que este atajo vuelva a dispararse; 0 lo desactiva.» | «Wait before this shortcut can fire again; 0 disables it.» |
| `presets.savePlaceholder` | «Nombre del preset» | «Preset name» |
| `presets.saveNameLabel` | «Nombre» | «Name» |
| `presets.applyHint` | «Aplicar este preset a los ajustes de Noctalia» | «Apply this preset to Noctalia's settings» |
| `presets.diffError` | «No se pudieron calcular los cambios: {error}» | «Could not compute the changes: {error}» |

## P12d-2 — descripciones y valores legibles en Terminal, Editor y Atajos

Las tres páginas que quedaron sin descripciones después de P12b/P12c (sólo
Umbriel y Estructuras las tenían) ahora muestran **qué hace cada clave** y
**cómo se lee cada valor**. Las descripciones **no se inventan**: salen de las
fuentes instaladas en la máquina.

- **Terminal (kitty)**: las **dieciocho claves** de `kitty.conf` muestran su
  descripción en la segunda línea de la fila (micro, `dim`, una línea) y el
  tooltip conserva la **clave cruda** con el default, el rango y las opciones
  (`kitty_help.tooltip`, `lib/kitty_help.luau:270`). La fuente es
  `/usr/share/doc/kitty/kitty.conf` (los comentarios `#:` de cada clave) y
  `man 5 kitty.conf` (kitty 0.51.1). Los **siete enums** del schema
  (`cursor_shape`, `disable_ligatures`, `scrollbar`, `tab_bar_style`,
  `tab_bar_edge`, `hide_window_decorations`, `url_style`) muestran la etiqueta
  legible (`Block`/`Bloque`, `Beam`/`Barra`, `Underline`/`Subrayado`) y
  **siguen escribiendo el valor crudo**: el select resuelve por posición y, si
  el host no manda índice, por la etiqueta visible
  (`lib/kitty_page.luau:186-224`). Las etiquetas van **por enum**, no en una
  tabla plana: `never`/`always` significan cosas opuestas en
  `disable_ligatures` (nunca/siempre se **desactivan**) y en `scrollbar`
  (nunca/siempre se **muestran**).
- **Editor (nvim)**: las **doce opciones** de `options.lua` muestran su
  descripción (de `/usr/share/nvim/runtime/doc/options.txt`) y el select de
  `signcolumn` muestra «Sí/No/Automático» (`Yes/No/Automatic`) escribiendo el
  crudo (`lib/neovim_help.luau`, `lib/neovim_page.luau:107-165`).
- **Atajos (keybinds)**: los **ocho campos** del formulario (Chord, Action,
  Submap, Repeat while held, On release, Cooldown, Allow when inhibited, Allow
  when locked) muestran su descripción debajo del nombre y el tooltip lleva el
  texto completo más la clave del campo
  (`lib/umbriel/keybinds_help.luau`, `lib/umbriel/keybinds_page.luau:422-471`).
  La fuente es la documentación oficial de Umbriel
  (`docs.noctalia.dev/umbriel/keybinds/`). El **alto de la fila no cambia**
  (44 px): la columna de texto (17 + 1 + 15 = 33) entra en el alto del
  control y el paginador no se mueve.

Los tres catálogos son **módulos puros** (`kitty_help`, `neovim_help`,
`keybinds_help`): sin `ui`, sin host y sin `noctalia`. `help.luau` y
`value_labels.luau` de Umbriel **no se tocan**: los catálogos nuevos son
propios de cada página.

Los **textos no van en i18n**: son descripciones de fuentes técnicas (el
`kitty.conf` y el `options.txt`-installed) y el idioma lo elige el módulo
(`langOf`), como ya hacía `umbriel/help.luau`. Las claves i18n siguen en
**1054** en paridad.

### Capturas de P12d-2 (sesión `wayland-1`)

El plugin se cargó desde este worktree (`noctalia msg plugins source add
p12d2-test path .../settings-p12d2` + `plugins enable b3l0w/settings`) y las
páginas se abrieron por IPC (`noctalia msg plugin b3l0w/settings:service all
nav '{"page":"kitty"}'`). Capturas en
`~/.hermes/profiles/coding/cache/scratch/p12d2-capturas/`.

| Captura | Qué se verificó |
|---|---|
| `p12d2-kitty.png` | las **descripciones** de las dieciocho claves debajo del nombre (micro, apagadas): «Main font family of the terminal.», «Cursor shape: block, beam or underline.», «When multi-character ligatures get disabled.»; los selects con **etiqueta legible** («Beam», «Never disabled») en vez del valor crudo; el **tooltip** con la clave cruda, la descripción, «Default: block» y «Options: block, beam, underline»; el banner de fuente faltante arriba; el paginador «1 / 3» y el pie «v0.1.0 · b3l0w settings» **intactos** |
| `p12d2-nvim.png` | las descripciones de las doce opciones («Print the line number in front of each line.», «Save the undo history to a file and restore it on read.», «A split window opens to the right of the current one.»); el tooltip con la clave cruda (`undofile`); el paginador «1 / 2», las dos notas en 2 líneas y el pie **intactos** |
| `p12d2-keybinds.png` | los **ocho campos** del formulario con su descripción («Key combination that triggers the binding (Mod+T, Mod+Shift+S).», «Repeats the action while the key stays held down.», «The binding stays active while the session is locked.»); el tooltip con la descripción y la clave del campo; el **alto de la fila no cambió**: las filas no se solapan entre sí, el hint inferior («Chord: Mod+T…») y el pie quedan enteros |

Lo **no** verificado en la sesión real (límite conocido, igual que B1–P9d): el
**click** no llega al panel en headless, así que la **página 2 de nvim** (donde
vive el select de `signcolumn`) no se pudo capturar. El select con etiqueta
legible de `signcolumn` queda cubierto por `tests/neovim_page_spec.luau`
(escribe el valor crudo `no` y `auto` con índice y con la etiqueta visible).

### Gates

`bash settings/tests/run.sh` → **8702 ok, 0 fallas** (54 chunks);
`check_spacing` (`OK: spacing`), `check_i18n` (**1054** claves en paridad),
`check_readme_table` (**118 filas**), `luau-compile` y `noctalia plugins lint`
(0 errores, 0 warnings).

## P13b — recarga avisada y layout de teclado de a uno (2026-12-30)

Arreglos del plugin salidos de la auditoría funcional P13
(`docs/research/p13-funcional-umbriel.md` §5): el panel decía «guardado»
aunque Umbriel no hubiera recargado, y el layout de teclado se escribía como
CSV cuando el compositor aplica un solo id.

- **H-07 — recarga fallida visible** (`service.luau`): el handler de
  `umbriel set` mira `reloaded:false`; si el backend no recargó, reintenta
  `umbriel msg config-reload` y, si vuelve a fallar, publica el aviso
  `umbriel.error.reloadFailed` (el valor ya quedó escrito). El `kbOps.write`
  del teclado hace lo mismo con `keyboard.error.reload`.
- **H-08 — un layout por vez** (`lib/keyboard_model.luau`,
  `lib/keyboard_page.luau`): `input.keyboard.layout` se escribe con un solo
  id (sin CSV); la variante va en `input.keyboard.variant`. Un valor viejo en
  CSV (`"latam,gb"`) se lee normalizando al primero (`M.singleId`), se
  listan los que sobran (`M.extraIds`) y la página avisa
  `keyboard.warn.layoutExtra`. `validateField` rechaza comas en
  `layout`/`variant` (`layout-csv`/`variant-csv`). Se quitó el slot «Layout
  alterno» (`keyboard.field.layoutAlt`); para alternar se sugiere una opción
  XKB de grupo (`grp:…`) en `keyboard.hint.singleLayout`.
- **Claves i18n**: `umbriel.error.reloadFailed`,
  `keyboard.error.reload`, `keyboard.warn.layoutExtra` y
  `keyboard.hint.singleLayout` (se van `keyboard.field.layoutAlt` y
  `keyboard.warn.altNoVariant`).
- **Gates**: suite **8808 ok, 0 fallas** (56 chunks) tras mergear P12d-2;
  i18n **1056** claves en paridad; README **118 filas**; `luau-compile` y
  `noctalia plugins lint` limpios.


## P13b-plugin — reset por `unset` y control de listas (2026-12-31)

Parte Luau del bloque P13b (auditoría funcional P13,
`docs/research/p13-funcional-umbriel.md` §5 H-04/H-05): el reset de una fila de
Umbriel escribía el default y dejaba la fila marcada como modificada para
siempre, y las claves de lista (`string_array`/`float_array`) no se podían
editar desde el panel.

- **H-05 — el reset borra el override** (`service.luau`): la entrada `reset` de
  `ACTIONS` llama a `b3l0w settings umbriel unset <clave>` (argv separado, sin
  shell). El backend responde `{ok:true,key,file?,removed:true|false,
  reloaded?:bool}`: `removed:false` es idempotente (la clave no estaba
  escrita) y también recarga el snapshot; un `ok:false` publica el mensaje del
  backend y no rompe la lista. Si el backend borra y no recarga
  (`reloaded:false`), se reintenta `umbriel msg config-reload` una vez y, si
  tampoco, se avisa con `umbriel.error.reloadFailed`. **Ya no se escribe el
  default**: eso fijaba el valor en el archivo del usuario y la fila quedaba
  «modificada» para siempre. La entrada vive fuera del literal de `ACTIONS`
  porque usa `fail` y `loadSnapshot`, que se definen después (el chunk del
  arnés ya está en el límite de 200 registros de Luau).
- **H-05 — el botón de reset depende del override** (`lib/umbriel/page.luau`):
  se dibuja cuando `row.source ~= "default"` (hay override), tenga o no default
  declarado. Sin default, el tooltip es `umbriel.reset` («quitar el valor
  propio»); con default, `umbriel.resetDefault` con el valor.
- **H-04 — control de listas** (`lib/umbriel/array.luau` +
  `lib/umbriel/controls.luau`): las filas `string_array`/`float_array` se
  editan en un `ui.input` con el array en JSON
  (`["minimize","maximize","close"]`), con placeholder de ejemplo, tooltip de
  ayuda (`umbriel.help.string_array` / `umbriel.help.float_array`) y
  validación: si no es una lista del tipo que pide la fila, se avisa con
  `umbriel.error.badArray` y **no** se escribe nada. El módulo puro
  `array.luau` parsea, canonicaliza y compara **por contenido** (una lista
  igual no genera escritura) y es el que decide el tipo de cada elemento.
- **Claves i18n**: `umbriel.help.string_array`, `umbriel.help.float_array`,
  `umbriel.error.badArray`, `umbriel.control.array`,
  `umbriel.control.floatArray`; `umbriel.reset` cambió de texto (ya no dice
  «restablecer al default» sino que quita el valor propio).
- **Captura en `wayland-1` (2026-12-31)**: la sesión aislada se levantó, se
  cargó el plugin desde este worktree (`plugins source add p13b path
  .../branches/settings-p13b-ui` + `plugins enable b3l0w/settings`) y se
  navegó por IPC (`nav {"page":"umbriel"}`), pero **no se pudo capturar el
  panel**: el estado de la sesión muestra el diálogo de bienvenida de Noctalia
  («Welcome to Noctalia») por encima y el inyector de clicks no está
  disponible en esta sesión (`ydotool`: *failed to connect socket
  `/run/user/1000/.ydotool_socket`*). La captura `/tmp/p13b-umbriel.png`
  muestra el diálogo, no la página de Umbriel. Aparte de eso, **la fila de
  lista no puede aparecer todavía**: el backend instalado publica 494
  escalares y **cero** arrays (el `string_array`/`float_array` del snapshot
  llega con el backend 049). El render del control de listas y del botón de
  reset por override queda cubierto por los specs (`controls_spec`,
  `schema_spec`, `page_spec`, `umbriel_page_spec`). La sesión quedó detenida
  y la fuente `p13b` del state temporal se borró.
- **Gates**: suite **8875 ok, 0 fallas** (55 chunks; base P13b 8808);
  i18n **1061** claves en paridad; README **120 filas**; `luau-compile` y
  `noctalia plugins lint` limpios.

## P13c — backups: orden determinista y destino en la lista (H-10)

- **Lista con destino** (`lib/backups_page.luau`, `lib/tokens.luau`): cada
  fila de Backups muestra debajo del id el archivo que restaura
  (`lib/umbriel/backups.luau` `M.rowLabel`: basename del primer target y
  `+N` si hay más; sin targets cae al nombre interno) y el tooltip agrega el
  target completo. La fila creció de 34 a 44 px (`tokens.backups.rowH`); el
  paginador se recalcula solo con `rowH`.
- **Orden y secuencia** (`lib/umbriel/backups.luau`): `entryOf` lee `seq` del
  backend (o lo deduce del sufijo del id con `seqOf`, que exige el formato
  `YYYYMMDD-HHMMSS-N`) y `M.list` desempata por `seq` numérico antes que por
  id (así `-10` va después de `-9`).
- **Gates**: suite **8886 ok, 0 fallas** (55 chunks); i18n **1061** claves;
  README **120 filas**; `luau-compile` y `noctalia plugins lint` limpios.
  Captura en `wayland-1` no hecha (el diálogo de bienvenida de Noctalia tapa
  el panel en la sesión aislada, igual que en P13b; ver `bugs.md`).
