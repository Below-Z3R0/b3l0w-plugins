# b3l0w/settings

Panel central de ajustes de b3l0wz3r0-os. Plugin de Noctalia **API 56**
(host 5.7.0): un shell flotante de 1100x760, un widget de barra, un service y una
**home de 10 tarjetas** que abre las apps del sistema.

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
- **Placeholder de Umbriel**: la tarjeta "Ajustes de Umbriel" abre una página
  local con las páginas previstas para B2. No hay escritura de configuración.
- **Widget**: glyph `settings`; el tooltip muestra el estado del backend si
  `show_status` está activo. Click abre el panel, click derecho abre los ajustes
  del plugin.

## Qué NO hace

- No escribe configuración: ni `settings.toml`, ni TOML de Umbriel, ni presets,
  ni keybinds. Eso es B2–B6 y pasa por el backend Go (PR #58 de `b3l0w-cli`).
- No implementa las páginas generadas del schema de Umbriel (B2).
- No lanza procesos desde el panel; no usa `sh -c`/`bash -c`; no ejecuta
  `pacman`, `docker` ni `sudo`.
- No reimplementa el Settings nativo de Noctalia: el botón del header y la
  tarjeta de Noctalia delegan en `noctalia msg settings-open`.
- No toca otros plugins ni `catalog.toml` de otros entries.

## Cómo lo consume otro módulo

| Pieza | Clave / comando | Forma |
|---|---|---|
| Snapshot | `noctalia.state` → `b3l0w_settings_state` | `{ backend = { available, version, reason, noctalia, umbriel, stateDir }, updatedAt }` |
| Pedidos | `noctalia.state` → `b3l0w_settings_request` | `{ action = "open"\|"refresh", target?, nonce }` |
| IPC refresh | `noctalia msg plugin b3l0w/settings:service all refresh '{}'` | reprobea el doctor |
| IPC open | `noctalia msg plugin b3l0w/settings:service all open '{"target":"kitty"}'` | valida el target |

La allowlist vive en `service.luau` (`local TARGETS`). Un target desconocido se
descarta con log; el panel nunca arma un comando con datos propios.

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
| `service.luau` | 180 |
| `lib/home.luau` | 38 |
| `lib/keys.luau` | 17 |
| `lib/layout.luau` | 53 |
| `lib/prefs.luau` | 13 |
| `lib/screen.luau` | 191 |
| `lib/theme.luau` | 29 |
| `lib/tokens.luau` | 31 |
| `lib/ui.luau` | 94 |
| `translations/en.json` | 55 |
| `translations/es.json` | 55 |
| `tests/run.sh` | 101 |
| `tests/host_stub.luau` | 86 |
| `tests/home_cards_spec.luau` | 156 |

`panel.luau` es el gemelo no declarado del entry flotante: el manifest monta
`float.luau` como `b3l0w/settings:panel` (1100x760 flotante). Existe para un
futuro modo adjunto y compila en las mismas suites; si el modo no llega, se borra.

## Decisiones

- **Geometría derivada**: `tokens.layout` tiene `panelW/panelH/pad/gap/columns/
  rows/cardPad`; `layout.luau` calcula el área interna (1100−2·12 x 760−2·12) y
  el ancho/alto de tarjeta. Ninguna vista repite medidas ni usa `flexGrow` para
  repartir ancho.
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
  (`home.card.<id>.title/desc`), y el gate de `tests/run.sh` verifica que existan.

## Verificación

```bash
cd /home/b3low-z3r0/Documents/Github/Plugins/branches/settings
luau-compile --binary settings/*.luau settings/lib/*.luau >/dev/null
noctalia plugins lint settings/
python3 ~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/check_i18n.py settings/
bash settings/tests/run.sh          # host stub + spec de la home (88 checks)
b3l0w plugins build --registry "$PWD"
```

UI en la sesión aislada (`wayland-1`):

```bash
S=~/.hermes/profiles/coding/skills/noctalia-plugin-development/scripts/noctalia-test-session.sh
$S start && eval "$($S env)"
noctalia msg panel-open b3l0w/settings:panel
grim /tmp/settings-home.png
```

El sesión headless expone 1280x720: para que el panel de 760 de alto entre, se
escala el output (`wlr-randr --output HEADLESS-1 --scale 0.6666` → 1920x1080
lógicos) y se restaura con `--scale 1`.

## Estado

B1 (shell + home). El backend B0 está en la PR #58 de `b3l0w-cli` y **no** está
publicado: el plugin se probó contra ese fallback. B2+ agrega las páginas de
Umbriel, presets, keybinds y trial.
