# Cifrado del disco del sistema (ticket 06)

Estado: **runbook escrito, nada ejecutado**. La ventana la decide el usuario y la ejecuta él desde
un USB en vivo; el agente prepara los archivos y verifica después.

## Qué se cifra y qué no

| Volumen | Dispositivo hoy | Decisión |
| --- | --- | --- |
| `/boot` (ESP) | `nvme1n1p1`, 1 G, vfat | queda en claro (el firmware tiene que leerlo) |
| `/`, `/home`, `/nix` | `nvme1n1p2`, 910 G, btrfs | entran en **un** LUKS2 |
| swap | `nvme1n1p3`, 42 G | se **elimina** la partición: zram (15 G) + swapfile de 16 G dentro del LUKS |
| `/mnt/data` | `nvme0n1p1`, 1,8 T btrfs (Crucial) | **no se toca**; ahí vive el repo de restic y ahí se copia el repo del sistema |

Cifrar `/mnt/data` se descartó (ver el ticket 06): lo único personal que tiene es el repo de restic,
que ya va cifrado por restic.

## Por qué reinstalar y no cifrar en sitio

`cryptsetup reencrypt --encrypt` sobre un btrfs exige encoger el sistema de archivos para hacer sitio
al header, y deja el disco en un estado intermedio durante horas. Con la configuración en git y un
backup verificado, reinstalar cuesta menos y tiene un solo camino: o el sistema nuevo arranca, o se
vuelve a intentar. No hay estado a medias.

## Requisitos antes de empezar

1. Snapshot fresco y verificado de `/home` en `/mnt/data/home-backup` (`restic snapshots` el más
   reciente, `restic check` sin errores). El del 2026-11-23 14:07 es `86c73edd`.
2. La contraseña del repo **fuera del portátil** (gestor de contraseñas y papel). Es la única llave
   que abre el backup; si se pierde con el disco, no hay vuelta.
3. El repo `nixos-config` commiteado y **copiado a `/mnt/data`** (el disco que se va a borrar no puede
   ser la única copia).
4. USB en vivo de NixOS (el mismo que sirvió para recuperar el ESP), cargador conectado, 2–3 horas sin
   prisa.
5. `/mnt/data` montado y con espacio: el restore de `/home` no pasa por ahí, pero el repo y los
   modelos sí viven en ese disco.

## Procedimiento (sesión en vivo, todo root)

```bash
# 0. Comprobar que el repo del sistema está a salvo y ver el disco a borrar
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS
cp -a /mnt/data/luks-window/nixos-config /root/nixos-config   # copia hecha antes de arrancar en vivo

# 1. Formatear: ESP nueva + un solo LUKS2 con todo lo demás
umount /dev/nvme1n1p2 2>/dev/null || true
sgdisk --zap-all /dev/nvme1n1
sgdisk -n1:0:+1G -t1:ef00 -c1:ESP \
       -n2:0:0   -t2:8309 -c2:cryptroot /dev/nvme1n1
mkfs.vfat -F32 -n ESP /dev/nvme1n1p1
cryptsetup luksFormat --type luks2 --pbkdf argon2id /dev/nvme1n1p2
cryptsetup open /dev/nvme1n1p2 cryptroot
mkfs.btrfs -L nixos /dev/mapper/cryptroot

# 2. Subvolúmenes y montaje
mount /dev/mapper/cryptroot /mnt
btrfs subvolume create /mnt/@ /mnt/@home /mnt/@nix
umount /mnt
mount -o subvol=@,compress=zstd:3,noatime /dev/mapper/cryptroot /mnt
mkdir -p /mnt/{home,nix,boot}
mount -o subvol=@home,compress=zstd:3,noatime /dev/mapper/cryptroot /mnt/home
mount -o subvol=@nix,compress=zstd:3,noatime  /dev/mapper/cryptroot /mnt/nix
mount /dev/nvme1n1p1 /mnt/boot

# 3. Instalar con la config del repo (ya editada con el UUID del LUKS)
nixos-generate-config --root /mnt          # genera hardware-configuration.nix nuevo
# comparar el generado con hosts/rog-strix/hardware-configuration.nix y fusionar a mano
# (LUKS + subvolúmenes + /mnt/data + /boot vfat), después:
nixos-install --flake /root/nixos-config#nixos
```

Detalles que no pueden fallar:

- `boot.initrd.luks.devices."cryptroot".device = "/dev/disk/by-uuid/<UUID del LUKS>"`. El UUID se lee
  con `cryptsetup luksUUID /dev/nvme1n1p2` y va escrito en el repo **antes** de `nixos-install`.
- `fileSystems."/".device = "/dev/mapper/cryptroot"` con `options = [ "subvol=@" ... ]`; lo mismo para
  `/home` (`subvol=@home`) y `/nix` (`subvol=@nix`).
- La swap: fuera la partición; en el repo, `swapDevices = [ ]` y zram como está. El swapfile se crea
  después del primer arranque: `btrfs filesystem mkswapfile --size 16G /swapfile` y se declara con
  `swapDevices = [ { device = "/swapfile"; } ]` (no sirve para hibernar, que aquí no se usa).
- `/mnt/data` se declara igual que hoy (`/dev/disk/by-uuid/562be1ec…`), y la unidad `save-vmcore` y
  `mnt-data.mount` siguen en pie.

## Después del primer arranque

```bash
# 1. El sistema nuevo arranca con passphrase; comprobar base
lsblk -o NAME,FSTYPE,MOUNTPOINTS | grep -E 'crypt|nvme1n1'
systemctl --failed
nvidia-smi -L

# 2. Restaurar /home desde el repo del disco intacto
restic -r /mnt/data/home-backup restore latest --target / \
  --exclude /home/shwki/.cache --exclude /home/shwki/models
chown -R shwki:users /home/shwki

# 3. Verificar que el restore es el de verdad
diff <(cd /home/shwki/nixos-config && git rev-parse HEAD) <(echo e4ab2f9…)   # el commit que tocaba
restic -r /mnt/data/home-backup check

# 4. Swapfile y backup
btrfs filesystem mkswapfile --size 16G /swapfile
# añadir swapDevices al repo, rebuild, y comprobar que el timer vuelve a escribir en el repo
systemctl --user start restic-home-backup.service && systemctl --user show -p Result restic-home-backup.service
```

## Si sale mal

- **No se pierde nada**: el repo de restic estaba en `/mnt/data`, que no se toca, y el sistema viejo
  ya no existe pero su contenido está en el snapshot `86c73edd`.
- Se repite el procedimiento desde el paso 1 con el mismo USB. `luksFormat` y `mkfs.btrfs` son
  idempotentes sobre el disco que se está creando.
- Lo único irreversible es la passphrase del LUKS nueva: si se olvida, los datos del sistema nuevo no
  se abren (los del backup siguen a salvo porque su cifrado es de restic).

## Impacto esperado

- El arranque pide la passphrase una vez (initrd). No hay TPM2: se puede añadir con el 07 (UKI +
  `systemd-cryptenroll`), que es justo el ticket que viene después.
- Coste de CPU: LUKS2 con AES-NI en un 8940HX no se nota en uso normal; btrfs con `compress=zstd:3`
  ya está en la configuración actual.
- `MemTotal` no cambia (los 2 G del crashkernel ya están liberados).
