# Respaldo del home (restic)

Snapshot cifrado diario con [restic](https://restic.net), en tres niveles:

| Nivel | Dónde | Qué cubre | Qué resiste |
| --- | --- | --- | --- |
| `main` | `/mnt/data/home-backup` (30 G) | todo `/home/shwki` menos cachés | un reinstall, **no** robo o pérdida del equipo |
| `critical` | USB `NIX_BACKUPS/restic-critical` (< 1 G) | lo que no se puede recrear | robo o pérdida del equipo |
| `full` | disco externo, en `nixos-backup/restic-home` | todo `/home/shwki` menos cachés | robo, pérdida y fallo de los dos discos internos |

Los tres repos son independientes (cada uno su `restic init`), no copias de packs. El nivel
`full` se busca por un archivo marcador (`.restic-home-full`) para que la etiqueta o el
punto de montaje del disco puedan cambiar sin tocar el script.

## Piezas

| Pieza | Ruta |
| --- | --- |
| Repo principal | `/mnt/data/home-backup` |
| Repo crítico | `/run/media/shwki/NIX_BACKUPS/restic-critical` (solo si el USB está montado) |
| Repo completo externo | `<disco>/nixos-backup/restic-home` (solo si el disco del marcador está montado) |
| Script | `~/.local/bin/restic-home-backup.sh` (`backup` / `stale`) |
| Aviso de fallo | `~/.local/bin/restic-home-notify.sh` |
| Clave (0600) | `~/.config/restic/home-password` |
| Unidades | `~/.config/systemd/user/restic-home-{backup,stale}.*` |
| Estado y log | `~/.local/state/restic-home/` (`backup.log`, `last-success.json`, `attention`) |

Linger está activo (`loginctl enable-linger shwki`), así que los timers corren
sin sesión gráfica y sobreviven reinicios.

- **Backup:** todos los días a las 03:00 + hasta 10 min de jitter, `Persistent=true`.
- **Antigüedad:** todos los días a las 09:00; falla si el último snapshot tiene más de 48 h.
- **Retención:** `main` 7 diarios, 4 semanales, 6 mensuales; `critical` 30 diarios y 12 mensuales.
  `prune` solo los domingos.
- **Integridad:** `restic check` a diario; los domingos `--read-data-subset=5%`.
- **Aviso:** los `OnFailure=` de ambos servicios lanzan una notificación crítica de escritorio,
  escriben en `~/.local/state/restic-home/failures.log` y dejan el flag `attention`.

## Primera copia (2026-11-23)

| Dato | Valor |
| --- | --- |
| Snapshot | `16406b9a` (tag `home`, host `nixos`) |
| Procesado | 78,7 GiB en 749.038 archivos |
| Duración | 136 s el primer backup; 15 s incremental por repo (33 s con USB) |
| Ocupado en disco | 29 G en `/mnt/data/home-backup` (compresión + dedup) |
| Integridad | `restic check` → `no errors were found` |

## Ensayo de restauración (2026-11-23)

Se restauró a `/tmp/restore-drill` un proyecto real (`~/nixos-config`, 779 entradas, 30,6 MiB)
y un archivo de configuración (`~/.config/restic/home-password`):

- `sha256` idéntico al original en `README.md`, `docs/backup.md` y `modules/boot.nix`.
- El archivo de configuración se restauró con `-rw-------` (0600) y contenido idéntico (`cmp`).

### El nivel `critical`

El USB que había (14,6 G) no puede llevar el repo completo: son 30 G y crece. En vez de
una copia completa imposible, lleva los datos irremplazables, que suman menos de 1 G:

| Ruta | Tamaño |
| --- | --- |
| `~/Documents` | 713 M |
| `~/Projects` | 142 M |
| `~/nixos-config` | 33 M |
| `~/.local/bin` (incluye el propio script) | 1,0 M |
| `~/.dsh/tools` | 992 K |
| `~/.agents` (skills) | 956 K |
| `~/.dsh/skills` | 160 K |
| `~/.gnupg` (solo llaves públicas: no hay privadas en el equipo) | 72 K |
| `~/.config/restic` (la clave, dentro de un repo cifrado) | 4 K |

Los dos repos se prueban con overrides (`RESTIC_HOME_REPO`, `RESTIC_HOME_USB_ROOT`,
`RESTIC_HOME_FULL_ROOT`) sin tocar los reales; esa fue la vía para verificar las ramas
`critical` y `full` antes de tener sus medios. El script construye la lista crítica solo con
las rutas que existen, así que se adapta si alguna desaparece.

### El nivel `full` (disco externo)

Un disco mecánico con más de 500 GB libres hace la copia completa, que es lo único que cubre
el incendio o el robo de los dos discos internos. No se formatea: restic funciona igual sobre
NTFS, exFAT o ext4 y guarda los permisos dentro del repo, así que el sistema de archivos del
disco da igual. El repo vive en `nixos-backup/restic-home` y el marcador `.restic-home-full`
dentro de `nixos-backup/`, que es lo que el script busca:

```bash
# en el disco externo, una sola vez
mkdir -p /run/media/shwki/ETIQUETA/nixos-backup
touch /run/media/shwki/ETIQUETA/nixos-backup/.restic-home-full
```

Con el disco montado, el backup diario escribe `main`, `critical` y `full`, y omite
los que no estén conectados dejando `null` en `last-success.json` para ese nivel.

Primera copia completa (2026-11-23, disco `LENOVO_USB_HDD`, NTFS via ntfs3):

| Dato | Valor |
| --- | --- |
| Snapshot | `700ff3d2` (tag `home`, host `nixos`) |
| Procesado | 78,773 GiB en 749.545 archivos |
| Duración | 411 s (6 min 51 s) por USB 3 |
| Ocupado | 29 G |
| Integridad | `restic check` → `no errors were found` |
| Ensayo | `~/Documents` restaurado completo: 1.503 archivos, `diff -r` sin diferencias; un `README.md` de `~/Projects` idéntico y con permisos 600 preservados pese a que el repo vive en NTFS |

Ojo con los archivos dispersos: `~/Documents/Proyecto/Local_LLM/.scratch/.../` tiene un
`.gguf` de 15,8 GiB aparentes que ocupa 0 bloques. No infla el repo (los ceros deduplican),
pero restaura como 15,8 GiB reales; para eso `restore --sparse`, o borrar el marcador si
solo es un resto de descarga.

## Exclusiones

| Excluido | Tamaño | Motivo |
| --- | --- | --- |
| `~/models` | — | desde el 2026-11-23 es un enlace a `/mnt/data/models` (fuera de `/home`); la exclusión queda como red por si vuelve a ser un directorio real |
| `~/.cache` | 3 G | caché |
| `~/Downloads` | 1,6 G | descargas |
| `~/.local/share/Trash` | — | papelera |
| `~/.local/share/Steam/steamapps/common` | 5,1 G | binarios de juegos (Steam los reinstala) |
| `~/.cargo/registry` | — | caché de crates |
| `**/target` | — | artefactos de compilación |

Entran configuraciones, repos, proyectos y `~/.gnupg` (que en este equipo solo tiene
llaves públicas: no hay llave privada ni `~/.ssh`, se comprobó el 2026-11-23).

Los 33 GB de modelos y scripts de llama.cpp viven desde el 2026-11-23 en `/mnt/data/models`
(mismo sitio que el repo), con `/home/shwki/models` como enlace simbólico para que
`server.sh`, `server_gemma.sh` y las unidades `qwen.service` y `gemma.service` sigan
funcionando sin tocar una línea. No entran al backup: se re-descargan.

## Comandos

```bash
# correr un backup a mano (respeta el lock: si ya hay uno, no hace nada)
~/.local/bin/restic-home-backup.sh backup

# ver snapshots
restic -r /mnt/data/home-backup snapshots

# comprobar antigüedad / integridad
~/.local/bin/restic-home-backup.sh stale
restic -r /mnt/data/home-backup check

# restaurar un proyecto a un directorio temporal (--sparse recrea los huecos)
restic -r /mnt/data/home-backup restore latest --target /tmp/restore --sparse \
  --include /home/shwki/Projects/Nix

# restaurar un archivo de configuración respetando permisos
restic -r /mnt/data/home-backup restore latest --target /tmp/restore \
  --include /home/shwki/.config/restic/home-password
```

La clave del repo está en `~/.config/restic/home-password` (0600). **Hay que
guardar una copia fuera del equipo** (gestor de contraseñas y papel); sin ella
el backup es irrecuperable. Huella para verificar la copia: `sha256` empieza por
`b7a797400b3fff7f`.

## Límites conocidos

- No hay copia off-site: `/mnt/data` y el USB están en la misma casa. El nivel `critical`
  protege del robo del portátil, no de un incendio. Si eso importa, un destino remoto
  (B2/S3/rest-server) es trabajo aparte.
- La copia completa fuera del equipo no cabe en ningún medio que haya hoy: hace falta un
  disco de 64 G o más (el repo `main` son 30 G y crece). Mientras tanto, `critical` es la
  copia que viaja.
- El repo `critical` solo se actualiza con el USB puesto; cuando no está, el log lo dice y
  el aviso de antigüedad sigue mirando el repo `main` (un nivel sin medio no alerta: su
  ausencia se ve en `last-success.json`, no en el timer).
- **El stick de 29,3 GB (label `NIX_BACKUPS`) sirve, pero solo en un puerto**: en el primer
  puerto (hub USB 2) las escrituras se quedaron bloqueadas en `jbd2_log_wait_commit` y el
  backup falló con el repo a 102 MB; cambiado de puerto, el mismo stick escribe a 6,1 MB/s
  en ráfaga y 4,7 MB/s sostenidos. Es lento (clase USB 2), no está roto. Si vuelve a
  bloquearse, sospechar del puerto antes que del stick.
- Primera copia del nivel `critical` (2026-11-23, stick ext4): snapshot `02c56ef4`, 17 G
  procesados (casi todo el `.gguf` disperso de `~/Documents`), 2.573 archivos, 174 s, repo
  **835 M**, `restic check` → `no errors were found`; restauración del propio script
  `restic-home-backup.sh` idéntica y con modo 700. Las nueve rutas del nivel están dentro.
- El script y las unidades viven en `~/.local/bin` y `~/.config/systemd/user`, no en
  este repo; moverlos a `home-manager` es un ticket de limpieza posterior (el script sí
  entra en el nivel `critical`, así que se recupera con una restauración).
