# Tests — b3l0w/settings (B1)

## Cómo se corre

```bash
cd /home/b3low-z3r0/Documents/Github/Plugins/branches/settings
bash settings/tests/run.sh
```

Salida esperada: `TOTAL: 88 ok, 0 fallas`. El runner sale con código ≠ 0 si
algún check falla o si el chunk generado no compila.

## Qué hace el runner

`tests/run.sh` arma **un chunk** en `settings/.test/` (se borra al salir):

1. `tests/host_stub.luau`: host falso con `ui.*` genérico, `panel.render` que
   captura el árbol, `noctalia.state` con `values`/`config`/`sent`/`watch` y
   `fire(key, value)`.
2. Cada módulo de `lib/` **inlineado** en una función: se le quitan los
   `require("./x.luau")` (el CLI de Luau no los resuelve) y se expone como
   global con el nombre que usa el código (`keys`, `tokens`, `theme`, `layout`,
   `kit`, `prefs`, `home`, `screen`).
3. `targets.luau` generado del `local TARGETS` real de `service.luau`.
4. `home_cards_spec.luau`.

Por qué no se `require`an los módulos: el host de Noctalia exige
`require("./x.luau")` con extensión y aísla las globales por VM; el arnés prueba
render y lógica, no la resolución de `require` del host (esa se prueba con la
captura real).

## Cobertura del spec (88 checks)

- `home.build` devuelve 10 tarjetas, ids únicos, iconos y textos traducidos.
- Todo `target` de la home existe en la allowlist del service y no hay
  duplicados; la allowlist tiene 10 entradas.
- Render con `doctor` sembrado (backend listo): raíz con `width=1076`,
  `height=736`, sin `fill`; 10 tarjetas dibujadas; cabecera, chip de versión y
  pie.
- Click de tarjeta: publica exactamente un pedido en `b3l0w_settings_request`
  con `action="open"`, `target` y `nonce`; el panel no lanza procesos.
- Tarjeta de Umbriel: abre la página local, no publica pedidos, lista las
  páginas de B2 y el botón de volver repinta la home.
- `show_status = false` apaga el chip sin perder tarjetas.
- Backend ausente (`available=false`): se dibuja "Backend no instalado" y la
  home sigue completa.
- Compuerta: con el panel cerrado el watcher no repinta; al reabrir vuelve a la
  home.

## Gates del runner (además del spec)

- `plugin.toml`: `plugin_api = 56`, panel `width = 1100` y `height = 760`.
- i18n: paridad exacta en/es y existencia de las 20 claves de tarjeta más las 7
  de `umbriel.plan.*` (claves dinámicas que `check_i18n.py` no ve y reporta como
  no usadas: es un falso positivo, no un FAIL).
- `local TARGETS` de `service.luau` parseable (si desaparece, el runner corta).

## Verificación manual (2026-12-13, wayland-1)

- 5 aperturas/cierres + 45 s abierto: `panelOpen: true`, `activePanelId`
  correcto, plugin sigue `enabled`, 0 errores nuevos en el log (sólo el
  `missing glyph: equalizer` previo al fix, que ahora es `volume-2`).
- Captura oscura y clara revisadas con `vision_analyze`: grilla 2x5 completa,
  chip, botones y pie dentro del panel; contrastes correctos en claro tras
  reabrir (la primera captura clara cayó en la transición de tema).
