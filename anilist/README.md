# b3l0w/anilist

## Qué es

Plugin de Noctalia (`plugin_api = 43`) que muestra la biblioteca de AniList:
anime y manga con progreso, más un catálogo de descubrimiento, la agenda de
emisión y las estadísticas de la cuenta. Tiene widget de barra y dos paneles
(uno compacto de 740 px y uno flotante de 1180 px con rejilla de dos columnas).

Existe porque AniList no tiene cliente de escritorio para el escritorio que
usa la shell: la API es GraphQL pública y el token del usuario alcanza para
leer y mutar su propia biblioteca. Acá el `service.luau` habla con la API y
publica el resultado en `noctalia.state`; el panel y el widget sólo dibujan y
mandan órdenes. El service es el único que lanza procesos.

## Qué NO hace

- No toca la API de AniList más allá de lo que ya hacía: el contrato GraphQL
  y las mutaciones son los del plugin original.
- No guarda el token en el `settings.toml` del host: el access token vive en
  el estado del plugin (`lib/store.luau`) y se migra desde la ruta vieja.
- No escribe ajustes del host ni toca la config de la shell.
- No toca la lógica: P10 (el design system de la familia) cambió **sólo** el
  acabado y la estructura visual. Botones, filtros, scroll, paginación,
  atajos y orden de los datos quedaron igual.
- No hay suite de tests en el plugin: la verificación de P10 fue por gates
  (`check_spacing.py`, `luau-compile`, `noctalia plugins lint`, grep de hex) y
  por un harness ad-hoc temporal (ver `bugs.md`).

## Features

- Biblioteca con pestañas Anime / Manga / Descubrir / Emisión.
- Filtros por estado y por género (los géneros salen de la biblioteca del
  usuario, no de una lista fija de AniList) y cinco órdenes: actualizados,
  título, progreso, emisión y nota.
- Carátula con mapa de carátulas propio (`b3l0w_anilist_covers`): un refresco
  de la lista nunca puede dejar la UI sin imágenes.
- Progreso ±1 por fila (en la biblioteca y en la ficha), con la ficha de la
  API (sinopsis, géneros, próximo capítulo y agenda de la serie).
- Catálogo de descubrimiento por cinco categorías (trending, popular, top,
  nuevo, temporada) y agenda de emisión de las series que el usuario sigue.
- Estadísticas: días vistos, episodios, nota media, ranking de géneros y de
  notas, con barras de progreso.
- Paginación propia (la rueda no llega a los paneles) con teclado: `g`
  cambia de pestaña, `Prior`/`Next` paginan, `Home` vuelve a la biblioteca.
- Widget de barra: glifo, contador de "en curso" y tooltip con el detalle.
- Ajustes: token, intervalo de refresco, etiqueta en el widget, modo de
  panel, glifo, animaciones, densidad, orden, tamaño de carátula, airing,
  géneros, formato de nota y ocultar planificados.

## Cómo lo consume otro módulo

- `plugin.toml` declara el `[[service]]` (`service.luau`), el `[[widget]]`
  (`widget.luau`) y los dos `[[panel]]` (`panel_compact.luau` y
  `float.luau`). Los entries publican las callbacks globales de ciclo de vida
  y delegan en `panel.luau` (un `require` no exporta sus locals).
- El service publica nueve claves de estado y el panel las mira por
  `noctalia.state.watch`:
  `b3l0w_anilist_library`, `_stats`, `_covers`, `_status`, `_discover`,
  `_detail`, `_schedule`, `_filters` y `_screen`. El panel manda órdenes por
  `b3l0w_anilist_request` (`action` + `nonce`).
- `lib/ui.luau` es la capa de primitivas: `header`, `chip`, `statusChip`,
  `state`, `errorBanner`, `mediaRow`, `statBar`, `toolbar`, `actions`,
  `field`, `section`, `listRow`, `card`, `iconButton` y `pager`. Una vista
  compone; no repite árboles de `ui.*`.
- `lib/theme.luau` es el dueño del color (roles M3 + `alpha`); `lib/tokens.luau`
  de la escala; `lib/layout.luau` de la geometría del panel.

## Mapa de archivos

| Archivo | Líneas | Qué hace |
|---|---:|---|
| `plugin.toml` | 168 | Manifest: service, widget, dos panels, 13 ajustes |
| `panel.luau` | 1686 | Toda la UI: vistas, filtros, filas, paginador, ficha y estadísticas |
| `panel_compact.luau` | 29 | Entry del panel compacto (740 px): publica el ciclo de vida |
| `float.luau` | 29 | Entry del panel flotante (1180 px): publica el ciclo de vida |
| `service.luau` | 878 | Dueño del CLI y del estado: sync, carátulas, descubrimiento, agenda, stats |
| `widget.luau` | 67 | Widget de barra: glifo, contador y tooltip |
| `lib/theme.luau` | 86 | Roles M3 del tema, `alpha(rol, a)` → `"rol/0.00"`, superficies con alpha |
| `lib/tokens.luau` | 40 | Escala de la familia: `space`, `gap`, `radius`, `font`, `icon`, `control`, `chip` |
| `lib/ui.luau` | 365 | Primitivas visuales (header, chip, state, mediaRow, pager, card…) |
| `lib/layout.luau` | 293 | Geometría del panel (medidas, filas, rejilla, scroll) y modo auto/fixed |
| `lib/columns.luau` | 28 | Props de una columna de ancho fijo (el host descarta el `width` de un label) |
| `lib/anim.luau` | 61 | Interpolación y `ease_out` (OutCubic) de la entrada de filas |
| `lib/cli.luau` | 66 | Envoltura de `b3l0w` (JSON y texto) con comprobación de disponibilidad |
| `lib/store.luau` | 52 | Lectura/escritura del estado en disco y copia defensiva |
| `lib/prefs.luau` | 43 | Lectores de los ajustes comunes (label, modo de panel, densidad, animaciones) |
| `translations/en.json` | 113 | 109 claves de i18n (EN) |
| `translations/es.json` | 113 | 109 claves de i18n (ES) |

## P10 — qué cambió (design system de la familia)

Contrato canónico: `references/design-system.md` de la skill
`noctalia-plugin-development`.

- **Theme roles-only.** `lib/theme.luau` ya no mezcla roles ni trae hex:
  `hexToRgb`, `rgbToHex`, `mix` y los fallbacks oscuros fijos salieron. El
  fallback de cada rol es **el nombre del rol** (`"on_surface"`,
  `"surface_container"`), que el host resuelve en el render. `theme.alpha(rol, a)`
  devuelve `"rol/0.00"` (el alpha va como sufijo, nunca sobre un color ya
  resuelto). Se agregaron los atajos de superficie del contrato: `cardFill`,
  `raisedFill`, `chipFill`, `hairline`, `selectionFill`, `selectionBorder`,
  `errorFill` y `errorBorder`.
- **Tokens nuevos.** `lib/tokens.luau` (nuevo) con la escala de la familia:
  `space` (none 0, hairline 1, xxs 2, xs 4, sm 6, md 8, lg 12, xl 16, xxl 24),
  `gap` (inline/field/row/section/page), `radius`, `font`, `icon`, `control` y
  el padding de las píldoras.
- **Geometría con dueño.** `lib/layout.luau` pasó a ser el dueño de las
  medidas del panel (ancho de fila, alto de fila, carátula, columnas de la
  rejilla, ancho de los selects, alto de la lista): el panel dejó de tener
  tablas de números propias.
- **Cero números de espaciado en la vista.** `panel.luau` tenía 57 literales
  de `gap`/`padding`/`paddingH`/`paddingV`; hoy ninguno: todo sale de
  `tokens.space.*`, `tokens.gap.*` o de una primitiva. Lo mismo en
  `lib/columns.luau`, que fallaba el gate con `gap = 0`.
- **Primitivas nuevas.** `lib/ui.luau` (nuevo) con las de la familia. La
  cabecera, la barra de filtros, las pestañas, las filas de biblioteca /
  descubrimiento / agenda, las píldoras de género, el pie de estadísticas, el
  paginador y los estados de carga / vacío / error se construyen con ellas:
  la vista ya no repite árboles de `ui.*`.
- **Superficies.** La raíz del panel no lleva `fill`; las filas son cards
  con alpha (`surface_container/0.35`) y borde hairline de 1 px
  (`outline_variant/0.55`); las píldoras usan `surface_container_high/0.45`;
  el banner de error usa `error/0.16` con borde `error/0.35`.
- **Un solo estado.** Carga, vacío y error pasan por `ui.state` (glifo +
  título + descripción + acción `sm`, con el mismo alto que el cuerpo para
  que el pie no se mueva). El error de la biblioteca se ve en la UI como
  banner, no sólo en el log.
- **Botones.** `controlSize = "sm"` en casi todo, `ghost` en la cabecera y en
  las acciones de fila, un único botón filled por vista. Los ±1 de la ficha
  pasaron a glifos Tabler (`plus`/`minus`) con tooltip, porque "texto por
  control" está prohibido: el texto queda en el tooltip.
- **Tabs.** Los cuatro tabs van `variant = "ghost"` con `selected` en el
  activo (cuatro píldoras de color primario se leen como cuatro acciones, no
  como una selección).
- **Glifos.** Los que usa el plugin (`book-2`, `minus`, `plus`, `refresh`,
  `settings`, `chevron-left`, `chevron-right`, `arrow-left`, `chart-bar` y
  los de estado: `loader`, `inbox`, `alert-triangle`) existen en la fuente
  real de Tabler.
- **Sin hex.** `grep -rn '#[0-9A-Fa-f]\{6\}' anilist --include='*.luau'` no
  encuentra nada. El hex `#6f9fd8` de las barras de género pasó a
  `theme.alpha("primary", 0.7)`.

## Verificación de P10

- Gates: `check_spacing.py anilist` → `OK: spacing`; `luau-compile` de los
  15 `.luau` → limpio; `noctalia plugins lint anilist` → 0 errores, 0 avisos;
  grep de hex → vacío; `check_i18n.py` → falla igual que en `origin/dev`
  (ver `bugs.md`).
- Harness ad-hoc temporal (no se commitió): 183 checks sobre el contrato
  (fallback = nombre del rol, `alpha`, superficies, escala de tokens, la
  primitiva de estado única) y 3 de render del panel contra un host mínimo.
- Capturas en la sesión `wayland-1` con el panel compacto, el flotante
  (rejilla de dos columnas) y el tema claro: textos legibles, filas con
  superficie y borde, sin elementos rotos.

## Limitaciones conocidas

- `plugin_api = 43`: el plugin declara la API más baja que la familia (56),
  así que no usa las capacidades nuevas del host (acciones tipadas, `openPath`,
  `revealPath`, segmented). No se sube en P10 porque no hace falta para el
  acabado.
- Sin suite: no hay `tests/` en el plugin, así que una regresión funcional
  sólo la encuentra la captura o el uso real.
- El i18n usa claves planas con punto (`panel.filter.label`): el checker las
  marca, pero es el formato que ya usaba el plugin y no se renombra en una
  migración de estética.
