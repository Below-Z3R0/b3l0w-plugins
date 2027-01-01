# b3l0w Audit

<!-- markdownlint-disable MD013 MD060 -->

Plugin de Noctalia (API 43) que audita el sistema: avisos de seguridad de
Arch/CachyOS, actualizaciones pendientes de Noctalia y Umbriel, y si el CLI
`b3l0w` necesita recompilar. Vive en la barra (widget) y en dos paneles.

## Qué es y por qué existe

Nació como la paridad de `cero800/arch-audit` dentro del shell: el tracker del
**Arch Security Team** leído con `arch-audit --json`, enriquecido con la
versión instalada (`pacman -Q`), con conteo y color en la barra, severidades,
filtro, lista de ignorados, notificación de CVEs nuevas e intervalo
configurable. Además mira las **actualizaciones pendientes** (`pacman -Qu`) y
compara el mtime del binario `b3l0w` con el `.go` más nuevo del repo ("necesita
recompilar").

## Qué NO hace

- **No instala nada por su cuenta.** "Actualizar todo" lista los pendientes y
  recompila el CLI; cada paquete se actualiza con confirmación propia y
  **nunca** corre `pacman -Syu` solo.
- No reimplementa `arch-audit` ni `pacman`: lee lo que esas herramientas
  reportan.
- No borra ni ignora avisos por su cuenta: la lista de ignorados la define el
  usuario en los ajustes y un aviso sólo desaparece cuando **todos** sus
  paquetes están ignorados.
- No toca la config del host: los ajustes se leen con `getConfig`.

## Features

- **Dos paneles**: `panel` (compacto, 560×640) y `float` (1200×860), ambos
  `attached` arriba a la derecha; el modo se elige desde el widget. Los dos
  entries son wrappers de 29 líneas sobre la misma pantalla (`panel.luau`): el
  modo se pasa al montar.
- **Pestañas** Vulnerabilidades / Actualizaciones (`Left`/`Right` en el teclado
  o con el mouse).
- **Vulnerabilidades**: fila con barra de severidad, paquete instalado,
  versión que lo arregla, estado, CVEs y los avisos del tracker. Filtro por
  severidad y por "sólo con versión que lo arregla", con paginación por alto
  medido (`Prior`/`Next` cambian de página).
- **Actualizaciones**: tres secciones (Noctalia, Umbriel, sistema) más el
  bloque del CLI `b3l0w`. Cada fila se actualiza con confirmación propia
  (click → "Confirmar" → ejecuta) y se puede copiar el comando a la terminal.
- **Widget**: glifo y color por estado, texto con `show_label`, tooltip con
  filas, click abre el panel, click derecho dispara un chequeo.
- **i18n** en/es.

## Cómo lo consume otro módulo

- **State** (in-memory, por plugin): `b3l0w_audit_state` (avisos y conteos),
  `b3l0w_audit_updates` (pendientes por grupo + estado del CLI),
  `b3l0w_audit_status` (busy), `b3l0w_audit_screen` (pestaña pedida por IPC).
- **Requests**: `b3l0w_audit_request` con `{ action, nonce, ... }`; 7 acciones
  (`refresh`, `check`, `updates`, `update_all`, `update_cli`, `update_pkg`,
  `open_settings`). El panel sólo publica; nunca ejecuta.
- **Entries**: `panel` (`panel_compact.luau`) y `float` (`float.luau`) pasan el
  modo a `panel.luau` (`open(context, "compact"|"float")`).
- **Widget**: `widget.luau` lee el state y manda `refresh` o `togglePanel`
  según el modo.

## Archivos

| Archivo | Líneas | Qué expone |
|---|---:|---|
| `plugin.toml` | 195 | manifest: API 43, entries `service`/`widget`/`panel`/`float`, 13 settings, dependencias |
| `service.luau` | 848 | service: `arch-audit --json`, `pacman -Q`/`-Qu`, freshness del CLI, las 7 acciones, snapshot y notify |
| `panel.luau` | 928 | pantalla: `S`, `open`/`close`/`key`/`frameTick`/`configChanged`, cabecera, pestañas, barra de acción, la lista de vulnerabilidades y el view de actualizaciones |
| `panel_compact.luau` | 29 | wrapper del entry compacto: `onOpen`/`onClose`/`onConfigChanged`/`onFrameTick` → `panel.luau` modo `compact` |
| `float.luau` | 29 | wrapper del entry flotante: los mismos callbacks con modo `float` |
| `widget.luau` | 183 | widget de barra: glifo, color, texto, tooltip, clicks; lee el state |
| `lib/audit.luau` | 371 | datos puros: parseo de `arch-audit`/`pacman -Qu`, severidades, filtros, normalización, ignorados, edad |
| `lib/cli.luau` | 196 | puente al CLI en Go y a los binarios del sistema, con argv citado y reintento |
| `lib/store.luau` | 52 | persistencia JSON en el directorio propio del plugin, con escritura diferida |
| `lib/theme.luau` | 75 | roles M3 del host con alfa (`"rol/0.00"`); sin hex, sin mezcla, sin fallback oscuro |
| `lib/tokens.luau` | 89 | escala de la familia (espacios, gaps, radios, tipografía, iconos) + medidas del panel y de las filas |
| `lib/ui.luau` | 392 | kit: header, closeAction, chip, statusChip, banner, toolbar, actions, field, section, listRow, card, state, pager, tabs, iconButton, footer |
| `lib/layout.luau` | 245 | geometría del panel: ancho, alto, cromo, viewport de la lista y filas por página |
| `lib/prefs.luau` | 43 | preferencias del plugin (densidad, animaciones, modo de panel) |
| `lib/anim.luau` | 61 | interpolación y escalonado de la entrada de las filas |

## P10 — estética de la familia (2027-01-01)

Aplicación del design system de la familia
(`references/design-system.md` de la skill `noctalia-plugin-development`):

- **`lib/theme.luau` reescrito como roles-only**: se fueron `hexToRgb`,
  `rgbToHex`, `mix` y los fallbacks oscuros fijos (`#1f1f28`, `#575279`…). El
  fallback de cada rol es **el nombre del rol** (`"on_surface"`,
  `"surface_container"`…), que el host resuelve en el render, así el tema
  claro, el oscuro y una paleta comunitaria siguen funcionando. `alpha(rol, a)`
  devuelve `"rol/0.00"` y hay atajos de superficie (`cardFill`, `raisedFill`,
  `chipFill`, `hairline`, `selectionFill`, `selectionBorder`, `errorFill`,
  `errorBorder`, `warnFill`, `warnBorder`).
- **`lib/tokens.luau` nuevo**: la escala de la familia (espacios, gaps
  semánticos, radios, tipografía, iconos) más las medidas del panel y de las
  filas. `lib/layout.luau` es el dueño de la geometría (ancho, alto, cromo,
  viewport, filas por página) y `lib/ui.luau` el de las primitivas.
- **`lib/ui.luau` nuevo**: las primitivas que usaba el panel — `header`,
  `closeAction`, `chip`, `statusChip`, `banner`, `toolbar`, `actions`, `field`,
  `section`, `listRow`, `card`, `state`, `pager`, `tabs`, `iconButton`,
  `footer` — y `panel.luau` las compone en vez de repetir árboles.
- **Los 39 literales de `gap`/`padding` de `panel.luau`** migrados a tokens:
  el panel ya no escribe un número de espaciado (el gate `check_spacing.py`
  sólo mira `lib/**`, pero la vista quedó limpia igual).
- **Superficies**: las filas y las cards pasaron de un bloque opaco
  (`theme.surface()`) a `surface_container/0.45` con borde hairline de 1 px; el
  chip a `surface_container_high/0.65`; la fila que espera confirmación se
  pinta como selección (`primary/0.20` + borde `primary/0.35`).
- **Banners con tono**: los dos fondos fijos (`#3a2a2a` y `#3a3226`) son
  `error/0.16` y `tertiary/0.16`, cada uno con su borde.
- **Un solo estado**: carga, vacío y error comparten `ui.state` con el alto
  del cuerpo (el pie no se mueve), glifo + título + descripción. El botón de
  reintento sólo aparece si la vista pasa la acción y el texto (el i18n es de
  la vista).
- **Botones**: la cabecera va fantasma (`closeAction` usa el glifo `x`, que sí
  existe en la fuente; `close` no existe), las pestañas y los iconos también,
  y **un solo botón filled por vista** ("Actualizar todo"). Las filas que
  esperan confirmación usan `secondary`.
- **Glifos**: todos contra `/usr/share/noctalia/assets/fonts/tabler.json`;
  `close` (que no existe) pasó a `x`.
- **Severidades**: `lib/audit.luau` ya no congela un color al cargar el
  módulo: cada severidad es un **rol** (`error`, `tertiary`, `primary`,
  `outline_variant`), así que el host lo resuelve en cada render y el cambio
  de tema se ve al instante.
- **Verificación**: `check_spacing.py` OK, `luau-compile` de los 12 archivos,
  `noctalia plugins lint` sin errores ni avisos, sin hex en el código de UI,
  arnés ad-hoc de P10 con **90/90 checks** y captura revisada en `wayland-1`.

## Decisiones

- El **modo del panel** lo pasa el entry (`open(context, "compact")`), no el
  setting: si el usuario abre el otro entry desde el launcher, el cálculo de
  anchos daba sobre el panel equivocado y el contenido se pasaba del borde.
- El **alto de las filas** viene de `tokens.row`/`tokens.updRow` según la
  densidad; el ancho, en modo `auto`, lo mide el host (`layout.row` devuelve
  `nil`).
- La **paginación** es por alto medido, no un scroll sin tope: el host no
  recorta los hijos de un `ui.scroll` y una lista larga se pinta sobre el pie.
- El **glifo del widget** es configurable (`glyph`), con `shield-check` para
  un chequeo limpio y `shield-x` para un error.
