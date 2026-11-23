# Respaldo del home (restic)

Snapshot cifrado diario de `/home/shwki` con [restic](https://restic.net), a
`/mnt/data/home-backup`, más una copia al USB cuando está montado.

## Piezas

| Pieza | Ruta |
| --- | --- |
| Repo principal | `/mnt/data/home-backup` |
| Copia secundaria | `/run/media/shwki/NIX_BACKUPS/restic-home` (solo si está montado) |
| Script | `~/.local/bin/restic-home-backup.sh` (`backup` / `stale`) |
| Aviso de fallo | `~/.local/bin/restic-home-notify.sh` |
| Clave (0600) | `~/.config/restic/home-password` |
| Unidades | `~/.config/systemd/user/restic-home-{backup,stale}.*` |
| Estado y log | `~/.local/state/restic-home/` (`backup.log`, `last-success.json`, `attention`) |

Linger está activo (`loginctl enable-linger shwki`), así que los timers corren
sin sesión gráfica y sobreviven reinicios.

- **Backup:** todos los días a las 03:00 + hasta 10 min de jitter, `Persistent=true`.
- **Antigüedad:** todos los días a las 09:00; falla si el último snapshot tiene más de 48 h.
- **Retención:** 7 diarios, 4 semanales, 6 mensuales. `prune` solo los domingos.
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

La copia al USB se probó apuntando `RESTIC_HOME_USB_ROOT` a un directorio local: el repo
secundario se inicializa solo, hace su propio snapshot de `$HOME` y aplica la misma retención
(es un repo independiente, no una copia de packs). Ese override también existe para el repo
principal (`RESTIC_HOME_REPO`), solo para pruebas.

Ciclo incremental sin cambios: 15 s en `/mnt/data` + 15 s en el USB, 33 s el ciclo completo.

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

Entran configuraciones, repos, proyectos, `~/.ssh` y `~/.gnupg`.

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

# restaurar un proyecto a un directorio temporal
restic -r /mnt/data/home-backup restore latest --target /tmp/restore \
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

- No hay copia off-site: `/mnt/data` y el USB están en la misma casa. Si eso importa,
  un destino remoto (B2/S3/rest-server) es trabajo aparte.
- El script y las unidades viven en `~/.local/bin` y `~/.config/systemd/user`, no en
  este repo; moverlos a `home-manager` es un ticket de limpieza posterior.
