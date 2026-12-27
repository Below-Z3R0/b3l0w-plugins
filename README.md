# b3l0w-plugins

Frontend de los plugins de **b3l0w** para Noctalia (shell Wayland): un directorio por plugin con su
interfaz en Luau, traducciones y assets.

## Plugins

| Directorio | Id | Qué hace |
|---|---|---|
| `anilist/` | `b3l0w/anilist` | Seguimiento de anime y manga |
| `audio/` | `b3l0w/audio` | Control de audio del sistema |
| `audit/` | `b3l0w/audit` | Auditoría del sistema |
| `containers/` | `b3l0w/containers` | Contenedores, imágenes, volúmenes y redes Docker en un widget |
| `hover-zones/` | `b3l0w/hover-zones` | Abre paneles de Noctalia al pasar el puntero por widgets invisibles de la barra |
| `igpu-power/` | `b3l0w/igpu-power` | Perfil de iGPU (performance/balanced/low-power) y configuración de `modprobe.d` |
| `kanban/` | `b3l0w/kanban` | Tablero kanban |
| `net/` | `b3l0w/net` | Red (interfaces, estado, tráfico) |
| `settings/` | `b3l0w/settings` | Panel central de ajustes: accesos, páginas de Umbriel y presets de Noctalia |
| `wallpaper/` | `b3l0w/wallpaper` | Gestor de fondo: Steam Workshop, imágenes y videos locales, búsqueda en Wallhaven |
| `ytmusic/` | `b3l0w/ytmusic` | Control de YouTube Music |

Cada plugin sigue la misma forma: `plugin.toml` (metadatos y entradas), `panel.luau` y
`panel_compact.luau` (UI), `service.luau` (lógica), `translations/`, `lib/` y su `LICENSE`.

## `catalog.toml`

Lo genera `b3l0w plugins build`; no se edita a mano. Lista cada plugin con `id`, `name`, `version`,
`icon`, `license` y fechas.

## Backend

La lógica privilegiada de cada plugin vive en Go, dentro del CLI:
`~/Documents/Github/Cli/b3l0w-cli/internal/plugins/<nombre>/`. Este repo es la capa de
presentación.

## Stack

Noctalia (QML/Luau) y Luau (`luau-compile`).

## Licencia

MIT en los plugins que incluyen `LICENSE` (ver el archivo en cada directorio).
