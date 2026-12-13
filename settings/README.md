# b3l0w/settings

<!-- markdownlint-disable MD013 MD060 -->

Panel central de ajustes de b3l0wz3r0-os. Plugin de Noctalia **API 56**
(host 5.7.0): un shell flotante de 1100x760, un widget de barra, un service y dos
páginas: **home de 10 tarjetas** y **navegador de los escalares de Umbriel**.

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
  **set directo** y **reset al default**. Tablas, arrays, mapas, uniones y
  patterns quedan para B3/B4.
- **Widget**: glyph `settings`; el tooltip muestra el estado del backend si
  `show_status` está activo. Click abre el panel, click derecho abre los ajustes
  del plugin.

## Qué NO hace

- No escribe configuración desde el panel: ni `settings.toml`, ni TOML de
  Umbriel, ni presets, ni keybinds. La escritura la hace el backend Go
  (`b3l0w settings umbriel set`), incrementada por el service; el panel solo
  publica pedidos.
- No implementa tablas/arrays/mapas/patterns de Umbriel (B3/B4), ni presets
  (B5), ni el trial con auto-revert (B6), ni keybinds (B4).
- No lanza procesos desde el panel; no usa `sh -c`/`bash -c`; no ejecuta
  `pacman`, `docker` ni `sudo`.
- No reimplementa el Settings nativo de Noctalia: el botón del header y la
  tarjeta de Noctalia delegan en `noctalia msg settings-open`.
- No toca otros plugins ni `catalog.toml` de otros entries.

## Cómo lo consume otro módulo

| Pieza | Clave / comando | Forma |
|---|---|---|
| Snapshot | `noctalia.state` → `b3l0w_settings_state` | `{ backend = { available, version, reason, noctalia, umbriel, stateDir }, updatedAt }` |
| Pedidos | `noctalia.state` → `b3l0w_settings_request` | `{ action = "open"\|"refresh"\|"schema"\|"set"\|"reset", key?, value?, target?, nonce }` |
| Índice de Umbriel | `noctalia.state` → `b3l0w_settings_umbriel` | `{ status = "loading"\|"ready"\|"error", total, revision, order, domains, error?, message? }` |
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
| `service.luau` | 369 |
| `lib/home.luau` | 38 |
| `lib/keys.luau` | 24 |
| `lib/layout.luau` | 83 |
| `lib/prefs.luau` | 13 |
| `lib/screen.luau` | 321 |
| `lib/theme.luau` | 29 |
| `lib/tokens.luau` | 50 |
| `lib/ui.luau` | 94 |
| `lib/umbriel/schema.luau` | 186 |
| `lib/umbriel/controls.luau` | 126 |
| `lib/umbriel/page.luau` | 360 |
| `translations/en.json` | 98 |
| `translations/es.json` | 98 |
| `tests/run.sh` | 157 |
| `tests/host_stub.luau` | 127 |
| `tests/home_cards_spec.luau` | 158 |
| `tests/service_spec.luau` | 212 |
| `tests/umbriel_page_spec.luau` | 367 |

`panel.luau` es el gemelo no declarado del entry flotante: el manifest monta
`float.luau` como `b3l0w/settings:panel` (1100x760 flotante). Existe para un
futuro modo adjunto y compila en las mismas suites; si el modo no llega, se borra.

Los tres módulos de `lib/umbriel/` **no requieren nada** (ni `require`, ni
`noctalia`, ni `ui`): reciben tokens, tema, traductor y callbacks por el
contexto `C`, así el arnés los inlina sin renombrar requires del host.

## Decisiones

- **Geometría derivada**: `tokens.layout` tiene `panelW/panelH/pad/gap/columns/
  rows/cardPad`; `layout.luau` calcula el área interna (1100−2·12 x 760−2·12) y
  el ancho/alto de tarjeta. Las medidas de la página de Umbriel viven en
  `tokens.umbriel` (sidebar 200, fila 40, control 200, badge 96); `layout.luau`
  deriva el ancho de la clave y el alto de la lista. Ninguna vista repite
  medidas ni usa `flexGrow` para repartir ancho.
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

## Verificación

```bash
cd /home/b3low-z3r0/Documents/Github/Plugins/branches/settings
find settings -name '*.luau' ! -path 'settings/types/*' -print0 | xargs -0 -n1 luau-compile --binary
noctalia plugins lint settings/
python3 ~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/check_i18n.py settings/
python3 ~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/check_readme_table.py settings/
bash settings/tests/run.sh          # 3 chunks: 227 checks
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

B1 (shell + home) mergeado en `dev`; **B2 (páginas del schema de Umbriel)**
implementado sobre `plugin/settings-b2`: 494 escalares del snapshot, sidebar por
dominio, búsqueda/filtro, override y reset con escritura por el backend. El
backend B0 (#58) y el snapshot (#59) están mergeados y la extensión dev está
instalada. Pendientes por bloque: tablas/arrays (B3), keybinds (B4), presets (B5)
y trial con auto-revert (B6).
