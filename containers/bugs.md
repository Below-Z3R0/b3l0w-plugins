# bugs.md — b3l0w/containers

Formato: `ID | severidad | archivo | qué pasaba | fix`. Los cerrados se
verificaron con `luau-compile` y el arnés de render con host stub
(`tests.md`).

## Cerrados en el rework del front

| ID | Sev. | Archivo | Qué pasaba | Fix |
|---|---|---|---|---|
| F1 | ALTA | `lib/screen.luau` | El panel flotante se dibujaba como compacto: `open(context)` pisaba el modo con `nil`. | El modo se pasa al montar (`open(context, "float")`) y `M.open` no lo resetea sin argumento. |
| F2 | ALTA | `lib/screen.luau` | La raíz del compacto fijaba `height = 720`, anulando `height = "content"` del manifest: bloque muerto con pocos contenedores. | Alto solo en modo `float`; el compacto lo deja al host. |
| F3 | ALTA | `lib/desktop.luau` | El filtro "Parados" comparaba `"stopped"` contra un backend que emite `"exited"`: siempre vacío. | `estado ~= nil and estado ~= "running"`. |
| F4 | ALTA | `lib/screen.luau`, `panel.luau` | El panel compacto lanzaba `docker exec -it` (proceso desde la UI, binario fijo). | Acción `shell` al service, que elige el binario según el motor del snapshot. |
| F5 | MEDIA | `lib/screen.luau` | Dos colores hex fijos (`#7dc47d`, `#c9cede`): texto invisible en tema claro. | `theme.ok()` / `theme.muted()`. |
| F6 | MEDIA | `lib/desktop.luau` | `width` en `ui.label` lo descarta el host: columnas desalineadas en compose y filas de eventos. | Columnas dentro de un flex con `width` (`kit.celda`). |
| F7 | MEDIA | `service.luau` | `S.pending` se escribía en 4 sitios y no se leía: los pedidos con el service ocupado se perdían. | `encolar(...)` real en cada handler. |
| F8 | MEDIA | `lib/desktop.luau` | Paginar con el alto de fila de contenedores saltaba páginas en Events y Build. | Alto por sección (24/50/`ROW_H`). |
| F9 | BAJA | `service.luau` | Un `update` que devolvía `ok:false` notificaba "límites aplicados". | Chequeo de `resultado.ok == false` y error publicado. |
| F10 | BAJA | `lib/columns.luau` | Archivo vacío requerido por el desktop (no aportaba nada). | Borrado; el require también. |
| F11 | BAJA | `lib/screen.luau` | El corte de logs a 200 líneas dejaba escapes ANSI y podía partir UTF-8. | Limpieza de CSI al leer y corte por líneas. |
| F12 | BAJA | `service.luau` | El shell usaba siempre `docker`, aunque el contenedor fuera de Podman. | Motor leído del snapshot. |
| F13 | BAJA | `service.luau` | Recorte de logs por bytes (`string.sub`) podía cortar un UTF-8 al medio. | Se descarta la primera línea parcial tras el corte. |

## Cerrados en el rework estructural

| ID | Sev. | Archivo | Qué pasaba | Fix |
|---|---|---|---|---|
| B1 | ALTA | `lib/desktop.luau` | El panel abría puertos con `noctalia.runAsync({"xdg-open"})`: proceso lanzado desde la UI. | Acción `open_url` en el service, con allowlist `http(s)`. |
| B2 | ALTA | `lib/screen.luau`, `lib/desktop.luau` | Los watchers seguían renderizando después de cerrar el panel (la VM del entry sobrevive). | Compuerta `S.open` en `render`. |
| B3 | MEDIA | `lib/desktop.luau` | `createView` era inalcanzable: ninguna vista ofrecía crear volumen/red. | Botón "+" en volúmenes y redes; abre el formulario con el tipo correcto. |
| B4 | MEDIA | `lib/desktop.luau` | `S.composeName` se usaba sin estar declarado y `S.form.create*` tampoco: strict roto aunque `luau-compile` no lo note. | Campos declarados en `S` y `S.form`. |
| B5 | MEDIA | ambos núcleos | `stateColor`, `chip`, `metricCard`, `usageBar`, `emptyState`, `sectionTitle`, `celda` y `pageFooter` duplicados y con diferencias. | Una sola definición en `lib/ui.luau`; las dos pantallas la consumen. |
| B6 | BAJA | ambos núcleos | `function render()` creaba un global en la VM del entry. | `local render` declarado adelantado y asignación a ese upvalue. |
| B7 | ALTA | `lib/desktop.luau` | El alto se pedía con `flexGrow`: el host no lo reparte en vertical, la fila quedaba en su contenido y las listas clipeaban filas con media pantalla muerta. | `CONTENT_H` explícito en las vistas y viewport numérico por scroll. |
| B8 | ALTA | `lib/desktop.luau` | La sidebar era un bloque sólido (`theme.raised()`) pegado al borde: tapaba el redondeo de la superficie y parecía una columna externa. | Fondo del host + `border`/`radius`; el row del cuerpo con `padding`. |
| B9 | ALTA | `lib/desktop.luau` | `PANEL_H = 1080` / `PANEL_W = 1400` fijos: en un monitor de 720 el dashboard se cortaba y las tarjetas no entraban. | `noctalia.outputs()` en cada render, menos el margen del panel. |

## Abiertos

| ID | Sev. | Dónde | Qué falta |
|---|---|---|---|
| A1 | MEDIA | host real | Sin verificación visual: no hay copia instalada del plugin en esta máquina. El arnés prueba el árbol, no los píxeles. |
| A2 | BAJA | `lib/desktop.luau` | `PANEL_H = 1080` es una estimación para paginar (el script no puede medir el panel). En monitores más altos entran menos filas por página; no se corta contenido. |
| A3 | BAJA | volúmenes/redes | La lista no pagina: todo va al scroll. Con cientos de volúmenes el render pesa. |
| A4 | BAJA | `lib/desktop.luau` | `hubRows()` reconstruye todas las filas en cada render; con muchos resultados conviene cachear por consulta. |
