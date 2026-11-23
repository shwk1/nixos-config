# Runbook del sistema

Lo mínimo para operar y recuperar este host sin adivinar. Host `nixos`, flake en este repo, generación actual en `/nix/var/nix/profiles/system`.

## Verificar qué está corriendo

```bash
# toplevel en marcha (el init del kernel apunta a la generación activa)
tr ' ' '\n' < /proc/cmdline | grep '^init='

# toplevel que produce el árbol de trabajo
nix eval --raw .#nixosConfigurations.nixos.config.system.build.toplevel
```

Si los dos coinciden, el árbol está desplegado. Si no, hay cambios sin aplicar (o un `result` viejo: no confiar en el symlink `result`).

## Rebuild y actualización

```bash
nh os switch /home/shwki/nixos-config   # alias: rebuild
nh os switch --update /home/shwki/nixos-config  # + flake update
```

Antes de un cambio grande: `nh os build` y revisar, luego `switch`. Las generaciones se guardan (GRUB, límite 10).

## Rollback

```bash
sudo nixos-rebuild switch --rollback   # vuelve a la generación anterior
```

O desde el menú de GRUB: elegir la generación anterior (misma cosa, sin depender de la sesión). El rollback reinstala kernel, initrd y módulos de esa generación.

## Si no arranca

1. Menú de GRUB → generación anterior. Si el fallo es del kernel, esa generación trae el kernel viejo.
2. Si GRUB no aparece o el disco no monta: USB live, montar los subvolúmenes btrfs (`/`, `/home`, `/nix`) y revisar `journalctl -D` o el journal del sistema.
3. `/boot` es vfat de 1022M (hoy ~43 % usado) con 10 generaciones: si se llena, `nh clean` y bajar `configurationLimit`.

## Cuelgues: qué deja el sistema
    
Un panic o hardlockup reinicia la máquina y deja el dump en `/var/crash` (comprimido,
rotación de 2, aviso al entrar). Detalle y prueba de humo: [kernel-policy.md](kernel-policy.md).

    ls -lh /var/crash/
    journalctl -b -u vmcore-postprocess -o cat

## Workarounds activos y cuándo se revisan

| Workaround | Dónde | Por qué | Condición de salida |
| --- | --- | --- | --- |
| `SyncIntervalSec = "10s"` | modules/boot.nix:139 | el default de 5 min pierde la cola del journal en un cuelgue | al cerrar el caso de cuelgues (ticket 05): volver al default |
| `processor.max_cstate=1`, `idle=nomwait` | modules/boot.nix | evitar estados profundos de CPU durante el diagnóstico | ticket 05, tras medir consumo (mismo ticket) |
| `pcie_aspm.policy=performance` + unidad `pcie-aspm-off` | modules/boot.nix | el firmware dejaba ASPM L1 en 12 enlaces | ticket 05 |
| `nvme_core.default_ps_max_latency_us=0` | modules/boot.nix | evitar APST del NVMe durante el diagnóstico | ticket 05 |
| `crashkernel=2G` + `save-vmcore` | modules/boot.nix | capturar vmcore de un cuelgue; sin compresión ni rotación aún | ticket 04 |
| dshpet con GC roots | `~/.local/share/dshpet/gcroots` | el cache apuntaba a store paths que `nh clean` borraba y el autostart fallaba | cerrado en ticket 02; si vuelve a fallar, revisar el cache |

## Unidades y journal

```bash
systemctl --failed            # sistema: debe estar vacío
systemctl --user --failed     # usuario: debe estar vacío
journalctl -b -p err          # errores del boot actual
```

`app-dshpet@autostart.service` sale de `~/.config/autostart/dshpet.desktop`; su entorno se cachea en `~/.cache/dshpet/env.sh` y los paquetes quedan como GC roots en `~/.local/share/dshpet/gcroots`.
