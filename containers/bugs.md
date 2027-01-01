# Bugs y límites conocidos — b3l0w/containers

<!-- markdownlint-disable MD013 MD060 -->

## P10 — estética de la familia

### Límites encontrados y corregidos en el bloque

- **Contraste de los chips de estado en tema claro**: el texto del chip
  usaba `theme.dim()` (`outline_variant`), que es un rol de BORDE, no de
  texto. Sobre el chip (`surface_container_high/0.60`) en tema claro se
  lavaba y `exited`/`docker` quedaban casi ilegibles
  (`lib/ui.luau`, `stateText`; los chips de estado de
  `lib/screen.luau` y `lib/desk/views/`). La BARRA de estado de la fila
  sigue con `dim`: ahí el rol de borde es el correcto.
- **El bloque de estado repetía tres árboles**: `emptyState`,
  `loadingState` y `errorState` eran tres funciones distintas con alturas
  y gaps distintos, y el error era una etiqueta suelta sin borde. Ahora hay
  una sola (`kit.state`) con glifo + título + descripción + `Retry` `sm`, y
  el error se ve además como banner con alfa y borde (`kit.errorBanner`).
- **El botón "Reiniciar" del detalle quedaba sin variante**: era el único
  `ui.button` del plugin sin `variant`, o sea el único "filled" implícito
  de la vista, junto al `primary` de start/stop. Ahora es `secondary`.

### Límites que quedan (no se corrigen en este bloque)

- **El chip de motor se oculta con un solo motor**: `engineChip` devuelve
  un `ui.box` de 0×0 cuando hay menos de dos motores disponibles. El nodo
  existe (para poder usarlo en literales) pero es invisible: el
  reconciler del host lo ignora y no queda marca de la fila. Es
  intencional (el chip repetido en cada fila es ruido), pero no es un
  patrón que la familia recomiende.
- **`ui.scroll` sin tope**: las listas largas se paginan por alto medido,
  pero el scroll en sí sigue sin recorte nativo del host (`lib/layout.luau`,
  `scrollExtra`). Paginación y scroll conviven: la paginación es la que
  garantiza que se llegue al final.
- **Sin suite propia**: el plugin no tiene `tests/`; la verificación de P10
  es por gates (spacing, compile, lint, sin hex) más un harness ad-hoc
  temporal (ver `tests.md`).

## P9 y anteriores

- **El panel compacto mide el ancho declarado**: `PANEL_W_BY_MODE` (748
  compacto / 1228 flotante) es el ANCHO ÚTIL que el host da, no el ancho
  pedido; si el usuario cambia la escala del monitor, las columnas se
  recalculan por `ROW_W()` pero el ancho del marco lo pone el host.
- **`noctalia.getConfig("glyph")` puede devolver un glifo inexistente**:
  si el usuario pone un nombre de glifo que no está en `tabler.json`, el
  widget queda en blanco. El valor por defecto (`brand-docker`) sí existe.
- **La redacción de secretos es heurística**: `lib/redact.luau` marca por
  nombre de variable (`password`, `token`, `key`…), no por contenido. Una
  variable con nombre inocente y valor sensible queda visible.
