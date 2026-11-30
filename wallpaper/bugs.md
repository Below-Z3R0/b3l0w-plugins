# bugs.md — b3l0w/wallpaper

Hallazgos verificados por revisión de integridad. Una fila = un hallazgo con línea,
escenario reproducible e impacto. La columna Estado dice si ya se cerró (con el commit
que lo arregla y lo prueba) o si está diferido a otra fase.

## F2 — Base del frontend (design system, store, panel_size, cli)

Revisión en contexto cero de `75abdee..f3c791a`. Sin hallazgos críticos ni altos.

Cierre de la revisión: **9 cerrados** en esta fase (un commit por ID, con su test puro nuevo)
y **2 diferidos a F3**. F2-05 se difiere porque las tres settings (`density`, `show_label`,
`panel_mode`) se declaran en el `plugin.toml` nuevo y F2-09 porque `cli.luau` se cablea en el
service nuevo: `plugin.toml` y `service.luau` no se tocan en F2.

### Store · `lib/store.luau`

| ID | Sev | Estado | archivo:línea | Escenario reproducible | Impacto | Fix |
|---|---|---|---|---|---|---|
| F2-01 | MEDIA | cerrado (a6e9902) | `lib/store.luau:145` (y `203`, `211-212`) | `local a = store.migrate({ view = { carousel = { slots = 5 } } })` → `local b = store.toggle_favorite(a, "w1")` → `b.view.carousel.slots = 3` → `print(a.view.carousel.slots)` imprime **3**. Igual con `wallhaven_filters`: mutar la copia cambia el original. | `copyState` copia el nivel superior pero deja `view.carousel`, `view.grid` y `wallhaven_filters` **por referencia**, mientras el comentario de `142-144` promete que "el llamador puede mutar el resultado sin tocar el original". Cualquier vista F3 que ajuste `slots`/`panel_w` sobre una copia "inmutable" corrompe el estado ya publicado en `wes_store` sin pasar por `save`. | Copiar también `carousel`, `grid` y los filtros en `copyState` (o quitar la promesa del comentario y documentar que son tablas compartidas). |
| F2-02 | BAJA | cerrado (512e673) | `lib/store.luau:345` | `store.defaults().view.grid.panel_w` → `nil` y `store.defaults().view.grid.slots` → `nil`, pero `store.migrate({}).view.grid.panel_w` → `0` y `slots` → `5`. | `LayoutState` declara `panel_w`/`slots` obligatorios y `defaults()` los omite: el `State` de una instalación nueva (sin `state.json`, `load()` devuelve `defaults()` **sin** migrar) no cumple su propio tipo. Hoy lo tapan `tonumber(...) or 0` en `panel.luau:915` y `service.luau:206`; el primer consumidor que compare `state.view.grid.panel_w < 800` explota con "attempt to compare nil". | Completar la grilla en `defaults()` (`slots = 5, panel_w = 0`), como ya hace `cleanLayout`. |

### Design system · `lib/theme.luau`, `lib/prefs.luau`, `lib/ui.luau`

| ID | Sev | Estado | archivo:línea | Escenario reproducible | Impacto | Fix |
|---|---|---|---|---|---|---|
| F2-03 | BAJA | cerrado (548d72e) | `lib/theme.luau:90` | Tema API 43+ que define `outline` y `outline_variant`: `getColor("outline")` gana siempre en `theme.dim()`. El estándar de la familia y `theme-and-colors.md` dicen `dim() = outline_variant`. | `outline` está retirado como nombre en API 43 (el host lo mapea con warning): el texto tenue y los glifos apagados salen con el color equivocado en shells nuevas. | Invertir el orden: `role("outline_variant") or role("outline")`. |
| F2-04 | BAJA | cerrado (d2e4627) | `lib/theme.luau:59` y `:64` | Tema donde `getColor("on_surface")` devuelve `nil` (host viejo o rol no definido): `theme.text()` → `"#FFFFFF"` y `theme.surface()` → `"#808080"`. | Contradice el encabezado del módulo ("el fallback se deriva MEZCLANDO `surface`/`on_surface`, no de un hex pensado para modo oscuro"): con superficie clara, texto blanco sobre blanco — exactamente el bug que el módulo dice evitar. | Antes del hex, derivar un polo por luminancia (`noctalia.isDarkMode()`) o caer a `on_surface_variant`/`surface_container`. |
| F2-05 | BAJA | **DIFERIDO a F3** | `lib/prefs.luau:22`, `:31`, `:36` | `noctalia.getConfig("density")`, `("show_label")` y `("panel_mode")` — esas tres claves **no existen** en `wallpaper/plugin.toml` (las settings declaradas son `grid_columns`, `wallhaven_*`, `images_dir`, `videos_dir`, `scan_depth`, `debug`, `animations`, `default_view`, `sync_colors`, `gpu_threshold`, `probe_*`, `video_*`, `download_dir`). | Los tres lectores devuelven siempre su default: `density() = "cozy"` → `ui.densityPadding()` siempre `tokens.space.md`; `show_label()` siempre `false`; `panel_mode()` siempre `"compact"`. `tokens.row.*` (48/56/64) no lo usa nadie: la densidad que la capa promete no es configurable. | Declarar las tres settings en `plugin.toml` o borrar los tres lectores y la tabla `tokens.row`. |
| F2-06 | BAJA | cerrado (29e4284) | `lib/ui.luau:41` (retorno `nil` en `:43`) | `ui.header(t, nil, { ui.closeAction(), ui.button({ text = "x" }) })` con `shell.show_close_buttons == false`: `ui.closeAction()` devuelve `nil`, la tabla queda con un hueco y `ipairs` corta en 1 (verificado: `#t = 3` pero `ipairs` recorre sólo el primer elemento). | El patrón natural de F3 (lista literal de acciones) **pierde silenciosamente** todos los botones que siguen al de cierre, justo cuando el shell oculta ese botón. | Documentar "nunca en lista literal; insertar con `if x then table.insert(...)`", o devolver un nodo invisible (`visible = false`) en vez de `nil`. |
| F2-07 | INFO | cerrado (85e323b) | `lib/ui.luau:209` | `grep -n 'fill = "' lib/ui.luau` → único literal de color del módulo: `fill = "surface_container"` en `imageCard`. | El encabezado dice "colores sólo por `theme.*`"; este punto queda fuera del módulo de tema y no sigue un cambio de rol. | `fill = theme.surface()`. |

### CLI · `lib/cli.luau`

| ID | Sev | Estado | archivo:línea | Escenario reproducible | Impacto | Fix |
|---|---|---|---|---|---|---|
| F2-08 | BAJA | cerrado (ba3ad69) | `lib/cli.luau:106-110` (y `113-117`) | `req.opts` con un valor que el encoder del host rechaza → `encode()` devuelve `nil` → el flag `--opts` se omite y el `apply` sigue igual. | El wallpaper se aplica con los defaults del engine y el usuario pierde `fps`/`scaling` **sin error, sin log y sin aviso**, cuando el resto del puente sí distingue éxito de fallo. | Abortar con `cb(nil, "no se pudo serializar --opts")` en vez de seguir. |
| F2-09 | INFO | **DIFERIDO a F3** | `lib/cli.luau:1` | `grep -rn "cli\." panel.luau service.luau widget.luau` → 0 resultados: sólo `tests/cli_spec.luau` lo ejercita, con `noctalia.runAsync` stubbeado. | El puente al backend no tiene consumidor ni prueba de integración real; el contrato (flags de `b3l0w we` en `feat/we-processes`) está validado a mano, no por un test. | Nada en F2: wirearlo en el service (donde corresponde) y dejar el stub como unidad. |

### Tests · `tests/pure.sh`, `tests/panel_size_spec.luau`

| ID | Sev | Estado | archivo:línea | Escenario reproducible | Impacto | Fix |
|---|---|---|---|---|---|---|
| F2-10 | BAJA | cerrado (7b28552) | `tests/pure.sh:63` | `casos=(store panel_size cli)`: no hay caso para `tokens`, `theme`, `prefs`, `layout` ni `ui`. | Los dos defectos de tema (F2-03 y F2-04) y el mapeo de densidad (F2-05) pasaron sin que nada los mirara; el design system es la única capa nueva con cero cobertura. | Agregar `tema` y `prefs` al preludio con un stub de `noctalia.getColor`/`getConfig` (son puros fuera del global). |
| F2-11 | INFO | cerrado (99cbe27) | `tests/panel_size_spec.luau:107` | `ok(odd_c > 0, "carousel: celda positiva con panel no alineado")` — el valor real es 254 (`carousel(5, 8, 0, 1350)`). | La única aserción de ese caso es casi vacía: pasaría igual con una celda de 1 px o con la fórmula rota en cualquier punto por encima de 80. | `eq(odd_c, 254, ...)`. |

### Bordes de la review-loop 2 · `store`, `panel_size`, `cli`, `ui`

Segunda pasada del tester (contexto cero). Cada fila nació de un spec que fallaba en rojo; el
arreglo va en producción y el spec que lo reproduce quedó intacto.

| ID | Sev | Estado | archivo:línea | Escenario reproducible | Impacto | Fix |
|---|---|---|---|---|---|---|
| edge-store-1 | BAJA | cerrado (ef7d814) | `lib/store.luau:415` | `store.migrate({ wallhaven_filters = { max = 0/0 } })` deja `max = NaN` (igual con `page = 1/0`): el saneo de filtros sólo mira `type(...) == "number"`. | `save()` escribe un `state.json` con NaN/Infinity que JSON no admite y no vuelve a leerse igual; el valor viaja al backend como `--page nan`. | Usar el mismo `asNumber` finito que el resto de la migración. |
| edge-size-1 | BAJA | cerrado (432969a) | `lib/panel_size.luau:73` (y `:77`, `:91`) | `size.maxCellIn(1500, 0, 8)` → `inf`; `maxCard(0, 8)` → `inf`; `carousel(0, 8, 0, 1200)` → `(1200, inf)`. | `available / slots` sin guarda: `panel.luau:925` pasa `carouselSlots()` y un `slots` 0 pone el ancho de tarjeta en infinito. | Sin conteo usable (0, negativo o no finito) devolver la celda mínima de 80 px; el resto de la cuenta queda igual. |
| edge-cli-1 | BAJA | cerrado (ed493c7) | `lib/cli.luau:193-196` | `cli.wallhaven({ page = 0/0 })` arma `--page nan` (ídem `inf`). | El backend recibe una página imposible y la búsqueda falla sin causa visible; encadenado con edge-store-1 el valor llega desde el propio `state.json`. | `page` se normaliza a entero finito `>= 1`; los demás numéricos no finitos se omiten. |
| edge-ui-1 | BAJA | cerrado (9a3bc39) | `lib/ui.luau:74` | Con `noctalia.getSetting` ausente (host viejo) `ui.closeAction()` propaga el error y tumba la cabecera. | Un host sin ese ajuste rompe el render completo. `theme` y `prefs` ya envuelven sus lecturas del host. | `pcall` alrededor de `getSetting`: sin ajuste vale el default (botón visible). |

### Ejes revisados sin hallazgos

- **store, contrato con `75abdee`**: comparación diferencial automatizada (viejo vs nuevo, mismo `engine`,
  `defaults()` + 18 entradas de `migrate` incl. `nil`, `{}`, basura, rangos, `slots` pares): **0
  diferencias** en 1015 checks. `block`/`unblock`/`toggle_favorite`/`replace_override`/
  `replace_defaults`/`drop_override_keys`/`is_blocked` conservan semántica y firma; ninguna muta la
  tabla recibida. `save`/`load` siguen escribiendo/leyendo `state.json` v1 (`VERSION = 1`, mismo
  `noctalia.json.encode(state, true)`, mismos campos). `M.key()` es aditivo.
- **panel_size, contrato con `75abdee`**: las 7 funciones y las 6 constantes comparadas sobre
  `tierFor`/`entryFor`/`grid` para todo ancho 0..2000 (paso 7) y `maxCellIn`/`maxCard`/`carousel`
  sobre 5 anchos × 2 slots × 4 gaps × 5 tarjetas: **idénticas**. `entryFor(1500)` →
  `b3l0w/wallpaper:panel`; el resto `b3l0w/wallpaper:panel_w<N>`, y esos ids coinciden con los 12
  entries de `plugin.toml`. Único agregado: `M.BASE_W`.
- **keys**: `status/catalog/store/nav/screen/request` valen lo mismo que los literales vivos de
  `panel.luau:15-19,3495`, `service.luau:22-25,1612,1754` y `widget.luau:5-9` (`wes_*`);
  `panel_entry = "panel_entry"` y `base_panel = "b3l0w/wallpaper:panel"` coinciden con
  `service.luau:192-215`.
- **cli contra el contrato real**: `internal/plugins/we/cli/{apply,stop,status,wallhaven}.go` de la
  rama `feat/we-processes` acepta exactamente `--kind|--id|--file|--output|--opts|--props|--json`,
  `--video-loop/--no-video-loop|--video-mute/--no-video-mute|--video-hwdec/--no-video-hwdec`,
  `--video-options` (con `value(true)`: sí acepta un valor que empieza con `-`, así que `--vo=gpu`
  viaja bien), `stop --output` repetible y `wallhaven search --page/--query/--purity/--categories/--sorting`.
  El citado con `'…'` + `'\''` es correcto y los callbacks reciben `(nil, "exit N: …")`.
- **UI contra API 56**: `ui.scroll(props, children)` sólo se invoca desde `layout.scroll(children, opts)`
  en el orden correcto (y el comentario lo advierte); no hay `wrap`, ni `width` en `ui.label`, ni
  `maxWidth` en `row/column`; `ui.box` se usa como hoja; colores por rol, sin literales (F2-07 cerrado).
- **`tests/run.sh`**: el runner viejo quedó intacto; el único cambio es inlinar `keys` antes de
  `panel_size`, sin tocar el spec de 117 checks.
- **`tests/pure.sh`**: inlina `tokens`, `theme`, `prefs`, `layout` y `ui` además de `store`,
  `panel_size` y `cli`. Ojo: el módulo `ui` se inlina como `ui_lib` porque `ui` es un GLOBAL del
  host; un `local ui` dejaría al host sin UI dentro del spec.

### Observación (fuera del alcance F2, preexistente)

`types/noctalia.d.luau:1` documenta `luau-analyze --defs=types/noctalia.d.luau`, pero el
`luau-analyze` instalado no acepta `--defs` y rechaza `declare` como error de sintaxis si el archivo
se pasa como input: el chequeo de tipos que la cabecera promete no se puede correr con este
toolchain. No lo introduce este diff (`types/` no está en `75abdee..HEAD`). `luau-compile` de los 9
módulos revisados sí da limpio.
