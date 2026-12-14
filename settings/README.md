# b3l0w/settings

<!-- markdownlint-disable MD013 MD060 -->

Panel central de ajustes de b3l0wz3r0-os. Plugin de Noctalia **API 56**
(host 5.7.0): un shell flotante de 1100x760, un widget de barra, un service y
tres páginas: **home de 10 tarjetas**, **navegador de los escalares de Umbriel**
y **editor de estructuras de Umbriel** (B3a).

## Qué hace

- **Home**: 10 tarjetas en grilla 2x5 (`kitty`, `yazi`, `nvim`, `easyeffects`,
  `shelly`, `sunshine`, `tailscale`, `btop`, ajustes de Noctalia y ajustes de
  Umbriel). Cada click publica un pedido; el service valida el target contra su
  allowlist y ejecuta.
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
- **Widget**: glyph `settings`; el tooltip muestra el estado del backend si
  `show_status` está activo. Click abre el panel, click derecho abre los ajustes
  del plugin.

## Qué NO hace

- No escribe configuración desde el panel: ni `settings.toml`, ni TOML de
  Umbriel, ni presets, ni keybinds. La escritura la hace el backend Go
  (`b3l0w settings umbriel set`), orquestada por el service; el panel solo
  publica pedidos.
- No implementa keybinds/global shortcuts (B4), presets (B5), el trial general
  de otros dominios (B6) ni el picker visual de ventana/capa (B3d). El trial de
  15 s está acotado a la raíz `output` y vive en memoria del service.
- No lanza procesos desde el panel; no usa `sh -c`/`bash -c`; no ejecuta
  `pacman`, `docker` ni `sudo`.
- No reimplementa el Settings nativo de Noctalia: el botón del header y la
  tarjeta de Noctalia delegan en `noctalia msg settings-open`.
- No toca otros plugins ni `catalog.toml` de otros entries.

## Cómo lo consume otro módulo

| Pieza | Clave / comando | Forma |
|---|---|---|
| Snapshot | `noctalia.state` → `b3l0w_settings_state` | `{ backend = { available, version, reason, noctalia, umbriel, stateDir }, updatedAt }` |
| Pedidos | `noctalia.state` → `b3l0w_settings_request` | `{ action = "open"\|"refresh"\|"schema"\|"set"\|"reset"\|"structure"\|"save-structure"\|"delete-item"\|"trial-keep"\|"trial-revert", key?, value?, root?, target?, nonce }` |
| Índice de Umbriel | `noctalia.state` → `b3l0w_settings_umbriel` | `{ status = "loading"\|"ready"\|"error", total, revision, order, domains, error?, message? }` |
| Estructuras | `noctalia.state` → `b3l0w_settings_structures` | `{ status, root, kind, roots, fields, value, trial? = { root, seconds, remainingMs, expiresAt }, error?, updatedAt }` |
| IPC refresh | `noctalia msg plugin b3l0w/settings:service all refresh '{}'` | reprobea el doctor |
| IPC schema | `noctalia msg plugin b3l0w/settings:service all schema '{}'` | carga/retorna el índice cacheado |
| IPC open | `noctalia msg plugin b3l0w/settings:service all open '{"target":"kitty"}'` | valida el target |
| IPC nav | `noctalia msg plugin b3l0w/settings:service all nav '{"page":"umbriel","query":"…","filter":"modified","domain":"input"}'` | publica `b3l0w_settings_nav`; el panel navega |

La allowlist vive en `service.luau` (`local TARGETS`). Un target desconocido se
descarta con log; el panel nunca arma un comando con datos propios.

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

## Trial de outputs (B3b)

Guardar la raíz `output` abre una ventana de **15 s** con **Keep / Go back**; las
otras raíces se guardan directo.

| Acción | Qué manda el panel | Qué hace el service |
|---|---|---|
| guardar `output` | `{ action = "save-structure", root = "output", value }` | guarda el valor previo, hace `set output <json>` y publica `trial`; cambia el tick a 1 s |
| Keep | `{ action = "trial-keep" }` | cierra el trial, deja el valor nuevo y vuelve el tick largo |
| Go back | `{ action = "trial-revert" }` | `set output <valor previo>` + relectura y cierra el trial |

- **Sin `setTimeout`**: `noctalia.setUpdateInterval(1000)` mientras dura el trial
  y `update()` compara `noctalia.nowMs()` con `expiresAt`; al vencer restaura el
  valor previo y publica sin `trial`. Los botones y el IPC comparten las acciones
  (`noctalia msg plugin b3l0w/settings:service all trial-keep` no necesita
  payload).
- **Banner**: `st:trial` arriba de la columna del formulario, con el restante
  cada segundo, `Keep` y `Go back`. Su alto (`tokens.structure.trialH`) se
  descuenta del formulario (`layout.structureFormH(hasName, hasBanner)`), así no
  tapa `Guardar` ni `Borrar`. El borde usa `theme.alpha(theme.warnRole(), 0.4)`:
  `warn` es un **tono**, no un rol, y pasarlo a `theme.alpha` hacía que el host
  descartara el color con un warning por tick.
- **Alcance**: sólo `output`. Un `set` que falla no abre trial; el trial de otra
  raíz no se dibuja aunque el estado lo traiga.
- **Array vacío**: al borrar el último item de una raíz `array` el service manda
  `[]` y no `{}` (Luau no distingue una lista vacía de un mapa vacío); un mapa
  vacío sigue siendo `{}`. Verificado con `umbriel config validate`:
  `window_rule = []` valida y `window_rule = {}` no.
- **En memoria**: si el service se reinicia durante los 15 s, el valor queda como
  se guardó. No hay archivo de trial en B3b; la persistencia es B6.
- **Descarte**: cambiar de raíz o de item con `Cambios sin guardar` pide
  confirmación (`Descartar` / `Cancelar`); `Cancelar` conserva el borrador y no
  publica nada.
- **Contador**: `1 item` / `N items` (`countOne` / `count`).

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
  formulario 30) y `layout.keybindsListH/FormH` derivan los altos del cuerpo;
  todo color sale de `theme`.
- **UI en B4b/B4c**: la captura física de teclas y el picker de acciones con
  búsqueda no entran en este bloque; el input es de texto libre.

## Tarjetas

| target | acción |
|---|---|
| `kitty` | `kitty` |
| `yazi` | `kitty -e yazi` |
| `nvim` | `kitty -e nvim` |
| `easyeffects` | `easyeffects` |
| `shelly` | `shelly` |
| `sunshine` | `xdg-open http://localhost:47990` (allowlist `http(s)` + `localhost`/`127.0.0.1`) |
| `tailscale` | `kitty -e tailscale status` |
| `btop` | `kitty -e btop` |
| `noctalia` | `noctalia msg settings-open` |
| `umbriel` | página local (sin proceso) |

## Archivos

| Archivo | Líneas |
|---|---|
| `plugin.toml` | 54 |
| `float.luau` | 17 |
| `panel.luau` | 19 |
| `widget.luau` | 52 |
| `service.luau` | 1132 |
| `lib/home.luau` | 38 |
| `lib/keys.luau` | 36 |
| `lib/layout.luau` | 166 |
| `lib/prefs.luau` | 13 |
| `lib/screen.luau` | 1272 |
| `lib/theme.luau` | 32 |
| `lib/tokens.luau` | 129 |
| `lib/ui.luau` | 157 |
| `lib/umbriel/schema.luau` | 186 |
| `lib/umbriel/controls.luau` | 126 |
| `lib/umbriel/page.luau` | 372 |
| `lib/umbriel/structures.luau` | 497 |
| `lib/umbriel/structure_page.luau` | 536 |
| `lib/umbriel/keybinds.luau` | 438 |
| `lib/umbriel/keybinds_page.luau` | 507 |
| `translations/en.json` | 307 |
| `translations/es.json` | 307 |
| `tests/run.sh` | 317 |
| `tests/host_stub.luau` | 161 |
| `tests/home_cards_spec.luau` | 158 |
| `tests/service_spec.luau` | 755 |
| `tests/umbriel_page_spec.luau` | 367 |
| `tests/structures_spec.luau` | 308 |
| `tests/structure_page_spec.luau` | 489 |
| `tests/keybinds_spec.luau` | 227 |
| `tests/keybinds_page_spec.luau` | 325 |
| `tests/b3_edge_spec.luau` | 198 |
| `tests/spacing_spec.luau` | 112 |

`panel.luau` es el gemelo no declarado del entry flotante: el manifest monta
`float.luau` como `b3l0w/settings:panel` (1100x760 flotante). Existe para un
futuro modo adjunto y compila en las mismas suites; si el modo no llega, se borra.

Los cinco módulos de `lib/umbriel/` **no requieren nada** (ni `require`, ni
`noctalia`, ni `ui`): reciben tokens, tema, traductor y callbacks por el
contexto `C`, así el arnés los inlina sin renombrar requires del host.
`structures.luau` es además el único que declara el alcance de raíces; el gate
de claves hardcodeadas de `tests/run.sh` lo excluye a propósito y sigue
aplicando a las páginas y los controles.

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
  rows/cardPad`; `layout.luau` calcula el área interna (1100−2·12 x 760−2·12) y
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
bash settings/tests/run.sh          # 11 chunks verdes: 1569 checks, spacing 0
b3l0w plugins build --registry "$PWD"
```

UI en la sesión aislada (`wayland-1`):

```bash
S=~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/noctalia-test-session.sh
$S start && eval "$($S env)"
noctalia msg panel-toggle b3l0w/settings:panel
grim /tmp/settings-umbriel.png
```

El sesión headless expone 1280x720: para que el panel de 760 de alto entre, se
escala el output (`wlr-randr --output HEADLESS-1 --scale 0.6666` → 1920x1080
lógicos) y se restaura con `--scale 1`.

## Estado

B1 (shell + home), B2 (páginas del schema de Umbriel) y B3 (editor de
estructuras, trial de outputs y fixes del tester) mergeados en `dev`.
**B4 (keybinds y global shortcuts)** implementado sobre `plugin/settings-b4`:
página con dos pestañas, lista agrupada por submapa, formulario con flags,
conflicto visible, guardado del mapa completo por el backend y global shortcuts
`app → id → chord`. Pendientes por bloque: captura física de teclas y picker de
acciones con búsqueda (B4b/B4c), presets (B5) y trial general (B6).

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
- **Dónde lo lee el backend:** `Paths.ShippedPresets` =
  `$B3L0W_SETTINGS_HOME` o `~/.local/state/b3l0w/settings/presets`; **no** es
  el directorio del plugin. El service lo materializa ahí
  (`pluginDir()/presets/noctalia/b3l0w.toml` -> `<state_dir>/presets/b3l0w.toml`
  con `mkdir -p` + `writeFile`) y compara el texto para no reescribirlo: es la
  única escritura fuera de `pluginDataDir` y es idempotente.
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

### Archivos de B5

| Archivo | Líneas |
|---|---|
| `plugin.toml` | 54 |
| `float.luau` | 17 |
| `panel.luau` | 19 |
| `widget.luau` | 52 |
| `service.luau` | 1132 |
| `lib/home.luau` | 38 |
| `lib/screen.luau` | 1272 |
| `lib/ui.luau` | 157 |
| `lib/layout.luau` | 166 |
| `lib/tokens.luau` | 129 |
| `lib/theme.luau` | 32 |
| `lib/keys.luau` | 36 |
| `lib/prefs.luau` | 13 |
| `lib/presets_page.luau` | 511 |
| `lib/umbriel/presets.luau` | 377 |
| `presets/noctalia/b3l0w.toml` | 715 |
| `translations/en.json` | 307 |
| `translations/es.json` | 307 |
| `tests/run.sh` | 317 |
| `tests/host_stub.luau` | 161 |
| `tests/presets_spec.luau` | 197 |
| `tests/presets_page_spec.luau` | 333 |
