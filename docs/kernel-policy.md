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

## Captura de un cuelgue (kdump)

Cadena completa, ya configurada:

1. `boot.kernelParams` reserva `crashkernel=2G`; `boot.crashDump.enable` arma el kernel de
   crash (comprobado: `kexec_crash_loaded = 1`).
2. Un panic o un hardlockup (los dos armados: `nmi_watchdog=panic`, `hardlockup_panic=1`)
   salta al kernel de crash.
3. `save-vmcore.service` copia `/proc/vmcore` en sparse a `/var/crash/vmcore.part`, lo
   renombra a `vmcore`, deja la marca `RAW` y reinicia (`ExecStopPost`).
4. En el arranque normal, `vmcore-postprocess.service` comprime con `zstd` (queda
   `vmcore.zst`), rota dejando **los dos dumps más nuevos** y escribe `/var/crash/ATTENTION`
   si hubo dump nuevo o si la copia falló (`FAILED.txt`).
5. `vmcore-notify` (servicio de usuario) muestra una notificación crítica al entrar, una vez
   por dump nuevo. El aviso no se repite en cada login.

Límite honesto: el journal del kernel de crash es volátil (vive en `/run`), así que su log
se pierde al reiniciar; la verdad persistente son los archivos de `/var/crash`. Y si el
firmware reinicia sin pasar por el kernel (lo que sospechamos en los 9 cuelgues), no hay
panic, no hay dump: eso es justo lo que el ticket 05 intenta alcanzar por otro lado.

### Prueba de humo (la corres tú)

Provoca un panic real. Es un reinicio duro provocado: **se pierde todo lo que no esté
guardado** (unos 2-4 minutos en total).

```bash
sudo sh -c 'echo c > /proc/sysrq-trigger'
```

Qué debe pasar: la pantalla se congela 1-3 s, el kernel de crash copia el dump (hasta ~2
minutos), la máquina reinicia sola y al entrar aparece el aviso. Después:

```bash
ls -lh /var/crash/                       # vmcore.zst + ATTENTION
zstd -l /var/crash/vmcore*.zst           # tamaño y ratio
journalctl -b -u vmcore-postprocess -o cat
```

Si aparece `vmcore.zst`, el camino de captura quedó probado y a partir de ahí cada cuelgue
real deja evidencia. Si el sistema no reinicia (panic=10) o `/var/crash` queda vacío, el
siguiente paso es `crashkernel=2G` → subir a 512M/1G si la reserva molesta y revisar
`journalctl -b -1 -k | grep -i crash`.
