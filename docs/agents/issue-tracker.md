# Issue tracker: Local Markdown

Issues y specs de este repo viven como markdown en `.scratch/` y no se versionan (está en `.gitignore`).

## Convenciones

- Un esfuerzo por directorio: `.scratch/<feature-slug>/`
- El spec, si lo hay: `.scratch/<feature-slug>/spec.md`
- Los tickets de implementación van uno por archivo en `.scratch/<feature-slug>/issues/<NN>-<slug>.md`, numerados desde `01` en orden de dependencia (bloqueantes primero). Nunca un archivo combinado.
- El estado de triage se registra en una línea `Status:` cerca del principio de cada archivo (ver la tabla de labels).
- Los tickets declaran sus bloqueos en una línea `**Blocked by:** NN, NN` (o `None`), y una línea `**Status:** <label>`.
- El historial y los comentarios se añaden al final del archivo bajo un encabezado `## Comments`.

## Labels de triage

| Rol canónico | Label en este repo | Significado |
| --- | --- | --- |
| `needs-triage` | `needs-triage` | Falta evaluar el ticket |
| `needs-info` | `needs-info` | Esperando información para poder actuar |
| `ready-for-agent` | `ready-for-agent` | Especificado y listo para un agente |
| `ready-for-human` | `ready-for-human` | Necesita una persona |
| `wontfix` | `wontfix` | No se va a hacer |

Cuando una skill diga "aplica el label de listo para agente", usa `ready-for-agent`.

Un ticket cerrado pasa a `**Status:** done` y deja bajo `## Comments` el commit que lo cerró y la evidencia de verificación.

## Cuando una skill dice "publica en el issue tracker"

Crear un archivo nuevo bajo `.scratch/<feature-slug>/` (creando el directorio si hace falta), numerado desde `01` y en orden de dependencia.

## Cuando una skill dice "lee el ticket"

Leer el archivo de la ruta indicada. Normalmente el usuario pasa la ruta o el número.

## Campos por ticket

- `# NN: título`
- `**What to build:**` comportamiento de extremo a extremo, desde el punto de vista del usuario
- `**Blocked by:**` números de ticket que lo bloquean, o `None`
- `**Status:**` label de triage
- checklist de criterios de aceptación verificables

## Wayfinding

- **Mapa:** `.scratch/<effort>/map.md`
- **Hijo:** `.scratch/<effort>/issues/NN-<slug>.md` con el tipo (`research`/`prototype`/`grilling`/`task`) y `Status: claimed`/`resolved`
- **Bloqueo:** línea `Blocked by: NN, NN`; un ticket está libre cuando todos los que lista están `resolved`
- **Frontier:** archivos abiertos, sin bloqueo y sin reclamar; gana el número más bajo
- **Claim/Resolve:** poner `Status: claimed` antes de trabajar; al cerrar, añadir `## Answer` y `Status: resolved`
