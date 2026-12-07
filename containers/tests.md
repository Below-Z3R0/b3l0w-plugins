# tests.md — b3l0w/containers (front)

El plugin no tiene runner propio en el repo: la verificación es
`luau-compile` sobre los 15 archivos Luau más un arnés de render con host
stub (sin sesión gráfica). El backend Go tiene sus tests en el repo del CLI
(`internal/plugins/docker/...`, `go test -race`).

## Qué cubre el arnés de render

El script vive fuera del repo (scratch) y hace:

1. **Compilación**: `luau-compile` de cada `.luau`.
2. **Convenciones**: sin hex en las pantallas, sin `runInTerminal`/`runAsync`
   fuera del service, sin hooks globales en `lib/`, `require("./x")` dentro de
   `lib/`, `plugin_api = 56`.
3. **Render real con host stub**: `ui.*` devuelve nodos con nombre y props;
   `panel.render` captura el árbol; `noctalia.state` guarda los watchers para
   dispararlos a mano.
4. **Núcleo compacto/flotante**: abre en `float` → raíz 1216×860; abre sin modo
   → conserva `float` (F1); cierra → los watchers no vuelven a renderizar;
   abre en `compact` → 736 de ancho y sin alto (F2).
5. **Entries** `panel` y `float`: los wrappers llaman al núcleo con el modo
   correcto y exponen `onOpen`/`onClose`/`onKey`/`onFrameTick`.
6. **Desktop**: abre, verifica raíz `height = "fill"`, recorre las 18 secciones
   (dashboard, containers, images, volumes, networks, compose, terminal, build,
   disk, events, hub, composefile, create, run, rename, commit, copy, tag) con
   un snapshot de datos real, abre el detalle con sus 7 pestañas, dispara
   `Right`/`Left`/`Next`/`Prior`, `update()` e IPC inválido; cierra y confirma
   que los watchers no renderizan.
7. **Entry `desktop`**: `onOpen`/`onKey`/`update`/`onIpc`/`onClose` delegan.
8. **Motores**: con un snapshot de dos motores, el arnés verifica el chip por
   motor en la cabecera, la fila "Motores" del bloque Engine, el chip en cada
   fila y los botones de filtro por motor.

## Qué NO cubre

- **Píxeles**: el stub no mide texto ni aplica el tema. La aprobación visual
  exige el host real (Noctalia 5.6) y una captura revisada; sin copia
  instalada del plugin no se puede hacer.
- **CLI real**: el arnés no ejecuta `b3l0w docker`; eso lo cubre el backend
  con `go test` y la prueba manual contra el daemon.
- **IPC del host**: `onIpc` se llama directo; el payload real llega como texto
  y se decodifica con `noctalia.json` (probado con un JSON en el entry).
- **Timers del host**: `update()` se llama a mano, no por segundo.

## Cómo reproducirlo

```bash
# 1. Sintaxis de todo el plugin
cd containers && for f in *.luau lib/*.luau; do luau-compile "$f"; done

# 2. Backend (otro repo)
cd ../../../../Cli/branches/docker-engines
go build ./... && go vet ./... && go test -race -count=1 ./internal/plugins/docker/...

# 3. Host real (cuando esté instalado)
noctalia msg plugins list | grep b3l0w/containers
```

Para el arnés de render: se arma un archivo único concatenando el stub, los
módulos de `lib/` (en orden `anim`, `prefs`, `state`, `theme`, `layout`, `ui`,
`screen`/`desktop`) y el spec, porque el CLI de Luau no resuelve `require`
relativos a subdirectorios.
