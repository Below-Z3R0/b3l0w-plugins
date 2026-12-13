# Bugs y límites conocidos — b3l0w/settings (B1)

## Abiertos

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

### Navegación de la home no verificada con click real en headless

En la sesión `wayland-1` (headless, layer-shell, output escalado) `ydotool`
mueve el puntero pero el click no llegó al panel: ni la tarjeta de Umbriel ni el
botón de cerrar reaccionaron. La captura sí prueba el render; la navegación
(página de Umbriel y volver) está cubierta por el spec, que dispara los
`onClick` del árbol renderizado. Repetir con mouse real o `ydotool` sobre la
sesión del usuario antes de dar la UI por cerrada al 100%.

## Límites a propósito

- `panel.luau` no está declarado en el manifest (el entry montado es
  `float.luau`); existe como gemelo del mismo shell para un futuro modo adjunto.
- El shell de B1 no escribe nada: `b3l0w settings doctor` puede faltar y la UI
  muestra "Backend no instalado". No hay reintento automático más allá del
  intervalo de `update()` (120 s) y el botón de refresh.
- El selector de tema de la sesión de prueba se cambió por IPC
  (`config-set theme.mode 'light'`); no hay control de tema en el panel.
