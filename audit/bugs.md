# b3l0w Audit — bugs y límites conocidos

<!-- markdownlint-disable MD013 MD060 -->

Límites y hallazgos medidos del plugin. Lo que está *por diseño* se marca
como tal; lo que es un defecto queda con su evidencia (`archivo:línea`).

## P10 (2027-01-01)

- **Sin suite propia.** El plugin no tiene `tests/`: la verificación de P10
  fue un arnés ad-hoc temporal (stub del host + `theme`/`tokens`/`ui`
  inlined, **90/90 checks**), los gates (`check_spacing.py`, `luau-compile`,
  `noctalia plugins lint`, grep de hex) y la captura en `wayland-1`. El arnés
  no quedó en el repo: el encargo lo pedía temporal. Queda como deuda
  convertirlo en `tests/run.sh` con el runner de la familia.
- **`check_i18n.py` falla por claves planas con punto** (preexistente, no de
  P10): `settings.layout_mode.label` y las tres hermanas están como claves planas
  en `translations/{en,es}.json`, y el checker de la familia espera i18n
  anidada. Verificado contra `origin/dev` (`e473000`): el mismo FAIL ya
  existía antes de este bloque. El WARN de "claves no usadas" (40) también es
  preexistente: el checker ve una fracción de las claves porque el panel usa
  `T(clave)` con la clave construida (`T(tab.key)`, `T("severity." ..
  severity)`).
- **La captura puede mostrar un estado vacío.** El service audita los
  paquetes del sistema (`arch-audit --json` + `pacman -Q`): en la sesión
  aislada `wayland-1` el chequeo tarda, así que la primera captura puede
  mostrar el estado de carga o el vacío. Es un estado válido de la pantalla,
  no un defecto; con datos reales la lista muestra severidad, versión y CVEs.
- **El color de la fila que espera confirmación** usa `primary/0.20` con borde
  `primary/0.35`: es la superficie de "selección" del contrato, no un color
  de estado. Si el tema no define `primary` con esos alfas, el host lo
  degrada al rol sin alpha.

## Límites del plugin (preexistentes)

- **La versión del tracker puede no estar.** `arch-audit` compara la
  versión instalada (`pacman -Q`) contra la del aviso: si `pacman` no conoce
  el paquete, la fila muestra sólo el nombre.
- **Un aviso sólo desaparece con TODOS sus paquetes ignorados**
  (`lib/audit.luau`, `apply_ignore`): ignorar uno de tres deja el aviso
  visible, que es lo pedido pero sorprende.
- **`checkupdates` vs `pacman -Qu`**: si `checkupdates` está instalado se usa
  ese (`audit/service.luau`), y su base local puede estar desactualizada: el
  panel lo aclara con la línea de "pendientes" al pie.
- **El freshness del CLI se compara por mtime**: un binario compilado a mano
  con una fuente más nueva se marca como "needs rebuild", aunque el código
  sea equivalente.
- **`update_pkg` corre `pkexec`**: si el usuario cancela el diálogo, la
  fila queda en estado pendiente y el aviso sale por `noctalia.notifyError`.
- **Sin `onSuspend`/`onResume`**: el service puede seguir un chequeo
  scheduleado durante una suspensión; el watchdog del service lo corta.

## Detalle del host que condiciona el diseño

- **`ui.scroll` sin tope no recorta**: los hijos se pintan sobre el pie
  (`ui_tree_reconciler`). Por eso la lista de vulnerabilidades se pagina por
  alto medido y no se deja un scroll infinito.
- **`ui.label` no tiene ancho propio**: el reconciler descarta el `width` de
  un label (`label.h`: "Flex ignores preset setSize()"), así que las filas con
  varias columnas se arman con un flex de `width` (`lib/layout.luau`).
- **`flexGrow` no reparte el ancho de forma confiable**: las columnas se
  calculan (el panel mide su ancho por tokens y `layout.row`), no se dejan
  al `flexGrow`.
- **El panel es dueño del tamaño**: `plugin.toml` declara 560×640 y 1200×860;
  el código no puede pedir otro tamaño en runtime, y por eso hay dos entries
  y el modo se pasa al montar.
