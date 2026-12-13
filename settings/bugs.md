# Bugs y límites conocidos — b3l0w/settings (B1 + B2)

<!-- markdownlint-disable MD013 MD060 -->

## Abiertos

### Las claves de array (`[]`) son de solo lectura

El snapshot publica las plantillas de array del schema (`window_rule[]`,
`layer_rule[]`, `scratchpad[]`, `workspace[]`, `input.device[]`, …) como
escalares con `value = null`. La página las muestra con su valor efectivo y un
badge `plantilla`, sin control editable, porque el escritor del backend no tiene
ruta de array: `b3l0w settings umbriel set 'window_rule[].blur' true` **sí** escribe y crea la
tabla literal `["window_rule[]"]` en `b3l0w/general.toml`
(reproducido en una copia temporal). El service rechaza la escritura
(`isTemplate`) y el bloque que las resuelve es B3.

### El input de texto no tiene submit al perder foco

La API 56 declara `onChange` y `onSubmit` en `ui.input`, pero no `onBlur`. Los
`set` de `enum`/`string`/`color`/`int_or_string` (y de los numéricos sin rango)
salen con **Enter**; al cerrar el campo sin Enter el valor no se escribe. El
resto de los controles sí cumple el contrato (toggle en `onChange`, slider en
`onDragEnd`).

### La lista se pagina en vez de scrollear

Dentro de un `ui.scroll`, el host no reparte el ancho entre los hijos y las
columnas fijas de la fila (clave, badge, control, reset) se clipan: con controles
la fila queda a medias. La página usa una lista paginada de 13 filas con
`‹ n / m ›`; se pierde el scroll continuo, no la función. Probado también con
`ui.scroll` + columna interna y con `flexGrow`: ninguno dio columnas alineadas.

### La búsqueda pedida por IPC no se pinta en el campo

`ui.input` es no controlado: el buffer lo posee el host. Si la búsqueda llega por
`nav` (IPC), el filtro se aplica pero el campo sigue vacío hasta el próximo
remount; escribiendo a mano no pasa.

### El slider muestra el valor del snapshot, no el del arrastre

Durante el arrastre el `onChange` guarda el borrador y no dispara render (un
repintado por tick rearma 90 filas). El número de al lado se actualiza cuando
vuelve el snapshot después del `set`, no en vivo.

### `b3l0w plugins build --check` cae al registry por defecto (CLI 0.5.1)

El parser de flags del CLI instalado trata `--check` como flag con valor: en
`b3l0w plugins build --check --registry <ruta>` consume `--registry` como valor
y `<ruta>` queda libre, así que el build corre sobre
`~/Documents/Github/Plugins/b3l0w-plugins` (10 plugins) en vez del worktree y
**escribe** ese catálogo. Reproducido dos veces; el `git checkout -- catalog.toml`
del repo ajeno ya se hizo.

Mitigación: usar `b3l0w plugins build --registry "$PWD"` (idempotente; dos
corridas seguidas dan el mismo md5) y no confiar en `--check` hasta que el CLI
lo arregle. El gate de catálogo de este bloque es ese build idempotente.

### Navegación no verificada con click real en headless

En la sesión `wayland-1` (headless, layer-shell, output escalado) `ydotool`
mueve el puntero pero el click no llegó al panel: ni las tarjetas ni los botones
reaccionaron. La captura sí prueba el render; la navegación (home → Umbriel →
dominio → búsqueda → filtro → volver) está cubierta por los specs, que disparan
los `onClick`/`onSubmit` del árbol renderizado. Repetir con mouse real o
`ydotool` sobre la sesión del usuario antes de dar la UI por cerrada al 100%.

## Límites a propósito

- `panel.luau` no está declarado en el manifest (el entry montado es
  `float.luau`); existe como gemelo del mismo shell para un futuro modo adjunto.
- El panel no escribe nada: el único escritor es el service, y el service solo
  llama a `b3l0w settings umbriel {schema,snapshot,set}` con argv separado.
- `noctalia msg config-set` no se usa: los ajustes de Noctalia son del Settings
  nativo (B5 y presets lo retoman).
- El selector de tema de la sesión de prueba se cambió por IPC
  (`config-set theme.mode 'light'`); no hay control de tema en el panel.
- El contrato del plan listaba `domain` y `search` como acciones del service; se
  implementaron como estado de vista local del panel porque no necesitan backend
  (un round-trip por tecla no agrega nada y el service no debe recibir UI state).
  Las acciones reales del service son `open|refresh|schema|set|reset`, espejadas
  en `keys.actions`.
