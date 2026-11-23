# Política de kernel, rollback y captura de cuelgues

Este documento es la parte de arranque del ticket 04: qué kernel corre, cómo se vuelve
atrás cuando una actualización rompe algo, y qué hace el sistema cuando un cuelgue duro
reinicia la máquina.

## Kernel

- `boot.kernelPackages = linuxPackages_latest` (`modules/boot.nix`). Motivo: driver NVIDIA
  open 595, `ath12k_wifi7` y las correcciones de PCIe/ASPM que el equipo necesita; el kernel
  estable se queda atrás en soporte de hardware nuevo.
- El precio: cada `nix flake update` puede traer un kernel distinto sin banco de pruebas. Por
  eso el flake está pinneado (`flake.lock`) y **no hay actualización automática**: se sube a
  propósito (ticket 08), se arranca, se mira `journalctl -b -p err` y `nvidia-smi`, y solo
  entonces se sigue.
- Las 10 últimas generaciones quedan en GRUB (`boot.loader.grub.configurationLimit = 10`),
  así que cada kernel anterior es bootable mientras no se poden las generaciones a mano.

## Rollback, de menos a más

| Qué falla | Qué hacer | Qué comprobar |
| --- | --- | --- |
| Un servicio o ajuste de config | `sudo nixos-rebuild switch --rollback` | `readlink -f /run/current-system` cambia; el servicio arranca |
| El kernel nuevo rompe drivers (NVIDIA, wifi) | Reiniciar y elegir en GRUB la entrada anterior (`NixOS - Configuration N-1`) | `uname -r` y `nvidia-smi` responden |
| No se llega ni al login | GRUB → generación anterior o `memtest` | login en tty; aplicar el rollback desde ahí |
| No arranca nada | USB live, `nixos-enter` sobre el sistema | reparar o restaurar una generación |

El mecanismo está disponible y sin probar todavía de punta a punta: el primer `switch` real
que hagas es el ensayo. Después del switch, este es el guion corto:

```bash
# antes y después del rollback, para ver el cambio de generación
readlink -f /run/current-system
sudo nixos-rebuild switch --rollback
readlink -f /run/current-system
sudo nixos-rebuild switch          # volver al árbol actual
```

Riesgo del ensayo: ninguno más allá de un minuto con la generación anterior; los datos no
se tocan y `--rollback` no borra nada.

## Captura de un cuelgue (kdump) — apagado el 2026-11-23

`boot.crashDump.enable = false`. El motivo está medido, no supuesto: el 2026-11-23 se provocó un
panic real (`echo c > /proc/sysrq-trigger`) y el kernel de crash arrancó pero se quedó colgado
montando el btrfs de la raíz. Su journal (`journalctl -b -2`) termina así:

```text
Mounting /sysroot...
BTRFS: device label root devid 1 transid 85450 /dev/nvme0n1p2 scanned by mount (136)
BTRFS info (device nvme0n1p2): first mount of filesystem b94ae375-...
```

Nunca se llegó a `save-vmcore`, `/var/crash` quedó vacío y la máquina **no volvió sola**: hubo que
rescatarla con un live CD. Un mecanismo que no captura y además se come el reinicio de `panic=10`
es peor que no tenerlo, así que queda apagado hasta que la causa de los cuelgues esté resuelta.

Lo que sigue armado: `panic=10` (un panic reinicia solo), `nmi_watchdog=panic` y
`hardlockup_panic=1` (para que un hardlockup se convierta en panic y al menos reinicie), y el
journal con `SyncIntervalSec=10s`, que es lo que sobrevive a un corte.

La cadena mejorada del ticket 04 se queda escrita en `modules/boot.nix`, inerte: `save-vmcore`
(comprime a `vmcore.zst`, rotación a dos dumps, marca `ATTENTION`), `vmcore-postprocess.service` y
`vmcore-notify` de usuario. Sin `crashDump` no hay `/proc/vmcore`, así que `save-vmcore` no corre.

### Cómo volver a activarla

1. `boot.crashDump.enable = true` en `modules/boot.nix` (las opciones de reserva y de kernelParams
   ya están puestas).
2. Antes de confiar en ella, arreglar el cuelgue del kernel de crash: montar la raíz en `ro` y
   elegir un destino escribible para el dump que no sea el btrfs de la raíz montado en caliente.
3. Repetir la prueba de humo y comprobar que `/var/crash/vmcore.zst` existe y que la máquina
   reinicia sola.

Límite honesto que sigue en pie: si el firmware se lleva la CPU sin panic (lo que sospechamos en los
cuelgues de noviembre), no hay panic, no hay dump, y ninguna versión de kdump lo captura. Ese caso
se persigue en el ticket 05 por el lado de firmware y hardware.
