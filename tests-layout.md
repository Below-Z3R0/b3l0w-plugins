# Tests de layout (contexto cero) — `fix/layout-hardcoded`

Rama `fix/layout-hardcoded`, HEAD `cd55256`, base `f5aaaa5`. Solo se tocaron
specs: no se modificó producción, no se commiteó, no se ejecutó nada gráfico.

## Suites

| Comando | Antes | Después | Exit |
|---|---|---|---|
| `./tests/run.sh` (panel spec) | 211 checks, 0 fallos | 211 checks, 0 fallos | `0` |
| `./tests/pure.sh` | todo verde | **3 rojos** (todos nuevos) | `1` |

`pure.sh` sale 1 por los rojos de abajo; las otras 20 suites siguen verdes.

## Casos nuevos: 231 (228 verdes, 3 rojos)

| Archivo | Nuevos | Verdes | Rojos |
|---|---|---|---|
| `tests/panel_size_spec.luau` | 46 | 46 | 0 |
| `tests/grid_spec.luau` | 60 | 60 | 0 |
| `tests/edge_panel_size.luau` | 113 | 112 | 1 |
| `tests/edge_grid.luau` | 12 | 10 | 2 |

## Tabla caso → esperado → resultado

### `cardHeight` — matriz del `fixed` (`panel_size.luau:166-175`)

| Caso | Esperado | Resultado |
|---|---|---|
| fixed 0, minimal, w 268 | 140 | verde |
| fixed 0, full, w 268 | 150 | verde |
| fixed 39, minimal, w 268 (39 < piso) | 140 (cae al auto) | verde |
| fixed 39, full, w 268 | 150 | verde |
| fixed 40, minimal / full | 40 / 40 | verde |
| fixed 41, minimal / full | 41 / 41 (no se recorta a 140) | verde |
| fixed 420, minimal / full | 420 / 420 | verde |
| fixed 421, minimal / full | 420 / 420 | verde |
| fixed 900, minimal / full | 420 / 420 | verde |
| fixed 2000, minimal / full | 420 / 420 | verde |
| fixed 200 con w 1 / 100 / 800 / 1900 | 200 (ignora el ancho) | verde |
| matriz fixed(8) × w(48/268/800) × minimal(true/false), 96 checks | oráculo: fixed manda y se acota; si no, 9:16 y tope 140 en minimal | verde (96/96) |
| fixed `math.huge`, minimal / full | 420 / 420 | verde |
| fixed NaN, minimal / full | 140 / 150 | verde |

### `cardHeight` — ancho degenerado

| Caso | Esperado | Resultado |
|---|---|---|
| w 0, full / minimal | 40 / 40 | verde |
| w -1, full / minimal | 40 / 40 | verde |
| w NaN (`0/0`), full / minimal | 40 / 40 | verde |
| w `-math.huge`, full / minimal | 40 / 40 | verde |
| w `math.huge`, minimal | 140 | verde |
| **w `math.huge`, full** | **finito (<= 420 o al menos no inf)** | **ROJO: devuelve `inf` (`panel_size.luau:170`)** |
| auto minimal en w 0/40/100/268/748/800/1900 | en `[40, 140]` | verde (7/7) |

### `gridCellIn` — tope del slider (`panel_size.luau:140-149`)

| Caso | Esperado | Resultado |
|---|---|---|
| 800 / gap 0 | 376 | verde |
| 800 / gap 8 | 372 | verde |
| 1000 / gap 0 | 476 | verde |
| 1000 / gap 8 | 472 | verde |
| 1500 / gap 0 | 726 | verde |
| 1500 / gap 8 | 722 | verde |
| 2 celdas + gap = interior exacto (800/1000/1500 × gap 0/8) | `2*celda + gap == w - 2*PAD_H - 2*GRID_PAD_H` | verde (6/6) |
| `gridCellIn` == `grid.cellWidths(2, w, gap)[1]` (800/1000/1500/1900 × gap 0/4/8) | iguales (el tope es la celda real) | verde (12/12) |
| ese tope en `columnsFor` da 2 columnas | 2, no 3 | verde (12/12) |
| tope >= 80 (mínimo del slider) en 800/850/1000/1500/1900 | >= 80 | verde (12/12) |
| **gap NaN: `gridCellIn(1500, NaN, 8)` vs `cellWidths(2, 1500, NaN)[1]`** | **mismo tope** | **ROJO: 726 vs 724** (fallbacks distintos: 0 en `panel_size.luau:141`, `TILE_GAP=4` en `grid.luau:48`) |
| gap NaN no propaga NaN | entero usable | verde |
| w NaN / pad NaN | entero usable (1 píxel de celda) | verde |
| w `-100` | entero >= 1 | verde |
| **w `math.huge`** | **tope finito** | **ROJO: `inf` (`panel_size.luau:146`)** |
| w 200 (fuera de dominio) | 74, bajo el mínimo del control | verde (documentado) |

### Altura compartida grilla / carrusel

| Caso | Esperado | Resultado |
|---|---|---|
| `grid.cardHeight == nil` (ya existía) | la grilla no tiene fórmula propia | verde |
| celda real de 800/1000/1500/1900 con h=420, minimal y full | 420 exactos (sin sumarle nada) | verde (8/8) |
| idem con h=40 | 40 exactos | verde (8/8) |
| auto de la grilla en minimal | <= 140 y >= 40 | verde (8/8) |
| delegación: `grid.luau:191` y `carousel.luau:66` llaman `ctx.size.cardHeight(width, h, minimal)` | misma fórmula, mismo `(ancho, h, minimal)` ⇒ mismo alto | verde (verificado en el código, ambos sin piso propio) |

### Constantes

| Caso | Esperado | Resultado |
|---|---|---|
| `MINIMAL_CARD_MAX === MINIMAL_AUTO_H` | true (ambos 140) | verde (ya existía y sigue) |
| `CARD_MIN_H` / `CARD_MAX_H` / `CARD_RATIO` | 40 / 420 / 9:16 | verde |
| `COLUMNS_MIN == grid.COLUMNS_MIN` | 2 == 2 | verde (ya existía) |

## Rojos reales (3) vs propiedades esperadas

1. **`cardHeight` devuelve `inf` con ancho `+inf`** — `wallpaper/lib/panel_size.luau:170`.
   `math.max(1, width)` no acota el infinito: `floor(inf * 9/16) = inf` y el auto
   full sale `inf` (minimal sí queda en 140 porque lo recorta `min(inf, 140)`).
   El guard existe para NaN/negativos, no para `+inf`. Caso:
   `tests/edge_panel_size.luau` — «alto: ancho inf no puede dar alto inf».
   Severidad baja: `ctx.width` viene del host (800..1900), no es alcanzable hoy;
   es el mismo tipo de guarda que la función ya tiene para NaN.

2. **`gridCellIn` devuelve `inf` con ancho `+inf`** — `wallpaper/lib/panel_size.luau:146`.
   `usable = inf`, `base = floor(inf/2) = inf`, `extra = inf - inf*2 = NaN` → `inf`.
   Sería el `max` de `ui.slider` en Opciones. Mismo origen que (1): falta una
   guarda de finitud, no un error de fórmula. Caso: `tests/edge_grid.luau`
   — «gridCellIn: ancho inf no puede dar tope inf».

3. **Fallback de gap NaN distinto en las dos fuentes** —
   `wallpaper/lib/panel_size.luau:141` (`0`) vs `wallpaper/lib/views/grid.luau:48`
   (`TILE_GAP = 4`). Con gap NaN el tope del slider queda 2 px por encima de la
   celda real (726 vs 724 a 1500 px), que es exactamente lo que el fix quiso
   evitar para gaps normales. Inalcanzable desde la UI (`grid.GAP` es la
   constante 4), pero es una divergencia de contrato entre las dos funciones.
   Caso: `tests/edge_grid.luau` — «gridCellIn: gap NaN da el mismo tope que cellWidths».

Rojos que **no** aparecieron (propiedades del fix que se sostienen):
`fixed 420 + minimal` sigue 420; 900 y 2000 se acotan a 420; 41 no se recorta a
140; auto minimal tope 140; auto full es 9:16 con piso 40; NaN/inf de `width`
no rompen el camino normal (salvo `+inf` full); `gridCellIn` coincide con la
celda real en 800/1000/1500/1900 y gaps 0/4/8; `MINIMAL_CARD_MAX ==
MINIMAL_AUTO_H == 140`; grilla y carrusel comparten `cardHeight` con el mismo
`(ancho, h, minimal)`.

Propiedades del tester que quedaron **cerradas** por los fixes posteriores (no
se marcan rojo porque el spec base las codificaba así):

- **El auto full no se acotaba a `CARD_MAX_H`** (800 → 450, 1500 → 843, 1900 →
  1068). Cerrado en **R4**: el auto full y el minimal se acotan a `CARD_MAX_H`
  (`min(MINIMAL_AUTO_H, CARD_MAX_H)` en minimal). Los asertos 450/843/1068 se
  invirtieron a 420 y el oráculo de la matriz del `fixed` ahora incluye el tope.
- **A 200 px el tope del slider (74) queda por debajo del mínimo del control
  (80)**: sigue documentado y fuera de dominio (`grid()` nunca baja de 800).

## Cierre de esta ronda

| ID | Estado | Commit | Qué cambió |
|---|---|---|---|
| R4 | cerrado | `fix(wallpaper): el alto automático se acota al rango del control` | `cardHeight` acota el auto a `CARD_MAX_H` (full) y a `min(MINIMAL_AUTO_H, CARD_MAX_H)` (minimal); asertos 450/843/1068 invertidos a 420 y oráculo de la matriz actualizado |
| R1 | cerrado | `fix(wallpaper): cardHeight no devuelve inf con ancho no finito` | guard de finitud en `cardHeight` (NaN/-inf → 1 px → piso 40) y el `+inf` queda acotado por el tope del control (420/140) |
| R2 | cerrado | `fix(wallpaper): gridCellIn acota anchos no finitos` | guard de finitud en `gridCellIn`: width NaN/±inf devuelve un tope finito (`CARD_MIN_H`) |
| R3 | cerrado | `fix(wallpaper): gridCellIn usa el mismo gap de la grilla` | fallback de gap NaN unificado en `TILE_GAP` (4) vía `panel_size.GRID_GAP`, que `grid.luau` usa como su `TILE_GAP` |


## Reproducir

```bash
cd wallpaper
./tests/pure.sh      # exit 0: los 3 rojos cerrados (R1/R2/R3) y los 231 casos verdes
./tests/run.sh       # exit 0, 211 checks
```

Los 231 casos del tester siguen en el árbol (ninguno borrado ni saltado); los
únicos asertos reescritos son los que fijaban el auto full sin tope
(450/843/1068 → 420) y el oráculo de la matriz, que ahora incluye `CARD_MAX_H`.
