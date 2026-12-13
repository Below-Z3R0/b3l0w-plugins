# Tests — b3l0w/settings (B1 + B2)

<!-- markdownlint-disable MD013 MD060 -->

## Cómo se corre

```bash
cd /home/b3low-z3r0/Documents/Github/Plugins/branches/settings
bash settings/tests/run.sh
```

Salida esperada: un `TOTAL` por chunk (`89`, `105`, `45`), el resumen
`SUITE: 239 ok, 0 fallas` y exit 0. El runner sale con código ≠ 0 si algún check
falla, si un chunk no compila o si algún spec no imprime su `TOTAL`.

## Qué hace el runner

`tests/run.sh` arma **tres chunks** en `settings/.test/` (se borra al salir):

| Chunk | Módulos inlineados | Spec |
|---|---|---|
| `spec_home` | `keys`, `tokens`, `theme`, `layout`, `ui` (`kit`), `prefs`, `home`, los tres de `umbriel/`, `screen` + `targets.luau` generado de `local TARGETS` | `home_cards_spec.luau` |
| `spec_umbriel` | los mismos sin `targets` | `umbriel_page_spec.luau` |
| `spec_service` | `keys`, `umbriel/schema` y `service.luau` inlineado como entry (globals `update`/`onIpc`/`onExit` y sus locales visibles al spec) | `service_spec.luau` |

1. `tests/host_stub.luau`: host falso con `ui.*` genérico, `panel.render` que
   captura el árbol, `noctalia.state` con `values`/`config`/`sent`/`watch`,
   `fire(key, value)`, `noctalia.tr` con sustitución de `{placeholder}` y un
   `runAsync` que registra cada comando en `commands` y devuelve la respuesta
   sembrada con `reply_run` / `reply_decode`.
2. Cada módulo de `lib/` **inlineado** en una función: se le quitan los
   `require("./x.luau")` (el CLI de Luau no los resuelve) y se expone como global
   con el nombre que usa el código (`keys`, `tokens`, `theme`, `layout`, `kit`,
   `prefs`, `home`, `umbSchema`, `umbControls`, `umbPage`, `screen`).

Por qué no se `require`an los módulos: el host de Noctalia exige
`require("./x.luau")` con extensión y aísla las globales por VM; el arnés prueba
render y lógica, no la resolución de `require` del host (esa se prueba con la
captura real).

## Cobertura

### Home y shell (89 checks)

- `home.build` devuelve 10 tarjetas, ids únicos, iconos y textos traducidos.
- Todo `target` de la home existe en la allowlist del service y no hay
  duplicados; la allowlist tiene 10 entradas.
- Render con `doctor` sembrado (backend listo): raíz con `width=1076`,
  `height=736`, sin `fill`; 10 tarjetas dibujadas; cabecera, chip de versión y
  pie.
- Click de tarjeta: publica exactamente un pedido en `b3l0w_settings_request`
  con `action="open"`, `target` y `nonce`; el panel no lanza procesos.
- Tarjeta de Umbriel: abre la página, publica un pedido `schema`, muestra el
  estado de carga y el botón de volver repinta la home.
- `show_status = false` apaga el chip sin perder tarjetas.
- Backend ausente (`available=false`): se dibuja "Backend no instalado" y la
  home sigue completa.
- Compuerta: con el panel cerrado el watcher no repinta; al reabrir vuelve a la
  home.

### Página de Umbriel (105 checks)

- Índice puro: agrupación por primer segmento, orden alfabético de dominios y de
  claves, counts por dominio, tipo/valor/default/rango (min/max del schema),
  `domainOf`/`domainLabelKey`/`isTemplate`/`isModified`/`clampMode`.
- Formato de valores: bool, `nil` (`—`), entero, float recortado, string vacío.
- `keySet`/`defaults` (la base de la validación del service) y las 4 claves sin
  default del fixture.
- Búsqueda case-insensitive, filtros `modified`/`orphan`, índice vacío y
  snapshot ausente sin romper.
- Controles: `hasRange`, `step` (1 en int, 1/100 del rango en float), toggle
  (escribe al cambiar), slider (no escribe durante el arrastre y sí en
  `onDragEnd`), input (escribe en `onSubmit`), plantilla sin control, número
  inválido que avisa en lugar de escribir.
- Render con el fixture: 4 dominios en la sidebar con label fallback al id,
  contador, búsqueda y los tres filtros en la cabecera, filas del dominio
  activo (paginadas de a 13), badge del archivo de origen, reset solo cuando hay default, set de
  toggle/slider/reset publicados con la clave correcta, búsqueda, filtros,
  plantilla con badge y sin controles, error del backend en franja, estados
  `loading`/`error`/vacío, reintento y compuerta de panel cerrado.

### Service (45 checks)

- `keys.actions` y la tabla `ACTIONS` tienen las mismas 5 acciones.
- Ningún `argv` usa `sh`/`bash`; el arranque sondea `b3l0w settings doctor`.
- `schema` lanza `schema` + `snapshot`, publica `status="ready"`, `total`, el
  orden de dominios y los groups; con la VM cacheada no relanza procesos.
- `set` manda `{ bin, settings, umbriel, set, key, json }` con el valor
  codificado y después re-lee el snapshot; una clave fuera del snapshot y una
  plantilla no se escriben; un `set` rechazado publica el mensaje sin vaciar la
  lista.
- `reset` escribe el `default` del schema tomado del snapshot del service; una
  clave sin default no dispara nada.
- Nonce repetido, acción desconocida, `open` con target válido e inválido.
- `nav` por IPC: valida la página, recorta la búsqueda a 64 caracteres y
  publica `b3l0w_settings_nav`; `open {"target":"umbriel"}` navega sin lanzar
  procesos.

## Gates del runner (además de los specs)

- `plugin.toml`: `plugin_api = 56`, panel `width = 1100` y `height = 760`.
- i18n: paridad exacta en/es, las 20 claves de tarjeta, al menos 12 labels de
  `umbriel.domain.*` y las claves de la página (`filter.*`, `badge.*`,
  `loading.title`, `empty.title`, `error.*`).
- Ningún literal citado con claves de Umbriel hardcodeadas en
  `lib/umbriel/*.luau` (`"appearance.`, `"window_rule`, `"layer_rule`,
  `"input.device`, `"scratchpad`).
- `local TARGETS` de `service.luau` parseable (si desaparece, el runner corta).

El `WARN` de claves no usadas de `check_i18n.py` es un falso positivo: el código
llama `T(...)` por alias y las claves dinámicas no se ven. El exit es 0.

## Verificación manual (2026-12-13, wayland-1)

- Home (B1): 5 aperturas/cierres + 45 s abierto, plugin `enabled`, 0 errores
  nuevos en el log, captura oscura y clara revisadas.
- Página de Umbriel (B2): home → Umbriel → dominio → búsqueda → filtro →
  volver, 5 aperturas/cierres + 45 s con el panel abierto, log sin errores
  nuevos y captura `/tmp/settings-umbriel-final2.png` revisada con
  `vision_analyze`.
