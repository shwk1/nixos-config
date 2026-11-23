# Actualizaciones y cadena de suministro (ticket 08)

Cómo entra un cambio en esta máquina sin que sea una apuesta.

## Cadencia

Una vuelta al mes, con el repo limpio y tiempo delante:

```bash
cd ~/nixos-config
nix flake update                    # mueve nixpkgs y todo lo que lo sigue
nix build --no-link .#nixosConfigurations.nixos.config.system.build.toplevel
sudo nixos-rebuild switch --flake .#nixos
# reiniciar y verificar NVIDIA, red, audio y tema
```

Reglas que vienen de un día malo:

- **Nunca** actualizar en medio de un diagnóstico en curso ni justo antes de necesitar el portátil.
- La generación anterior se queda en GRUB (`configurationLimit = 10`): el rollback está a un reinicio.
- Si el update toca el kernel, se aplica la política de `docs/kernel-policy.md` antes de confiar en
  ella: la generación anterior incluye su kernel y se elige desde el submenú.

Verificación mínima después del reinicio:

```bash
nvidia-smi -L                 # la GPU sigue ahí
ping -c1 1.1.1.1              # red
wpctl status | head -5        # audio (PipeWire)
systemctl --failed            # nada roto
```

## Inputs pinneados

Tres inputs ya no siguen `master`: se fijan a una revisión concreta, y moverlos es una edición
deliberada de `flake.nix` (no un efecto secundario de `nix flake update`). El resto sigue su rama y
el pin real es `flake.lock`, que está en git.

| Input | Revisión | Fecha | Por qué pinneado |
| --- | --- | --- | --- |
| `nixos-hardware` | `eb3c90bd715f` | 2026-11-23 | un quirk de hardware no debe llegar solo a la máquina que se está diagnosticando |
| `kenku-pkgs` | `974677ec4819` | 2026-11-23 | repo de terceros que baja un binario propietario |
| `antigravity` | `6d55867d1411` | 2026-11-23 | binario propietario |

Para mover uno: cambiar la revisión en la URL de `flake.nix`, correr `nix flake lock --update-input <nombre>`
y revisar el diff de `flake.lock` antes de construir.

`plasma-manager` no está pinneado y tampoco hace falta: su rama por defecto (`trunk`) no ha recibido
commits desde el 2026-08-03, así que la revisión de `flake.lock` **es** la cabeza de la rama.
Comprobado con `git ls-remote` el 2026-11-23.

## Qué ejecutan los binarios de terceros

Revisado en las fuentes que hay en el store (2026-11-23):

- **antigravity** (`jacopone/antigravity-nix`): `fetchurl` con hash de un tarball de Electron, sin
  scripts de instalación del upstream. La derivación extrae el `node_modules.asar`, parchea
  `@vscode/sudo-prompt` para apuntar a `/run/wrappers/bin/pkexec` y a un `bash` del store, y resuelve
  las bibliotecas con `autoPatchelfHook`. El riesgo real está en el `sha256`: un release nuevo exige
  subir el hash a mano, y ese es el punto donde se revisa lo que se baja.
- **kenku-pkgs** (`DanielTallon/nix-packages`): `kenku-fm` baja el `.deb` oficial de
  `owlbear-rodeo/kenku-fm` desde GitHub Releases, lo desempaqueta y lo envuelve con `--disable-gpu`
  (el wrapper vive en `modules/packages.nix`). Tampoco ejecuta instaladores.

Lo que no protege ninguno de los dos: que el upstream publique un release malicioso y alguien suba su
hash. Por eso están pinneados y por eso una subida de hash es un cambio que se revisa.

## Firmware y BIOS

`fwupd` está activo (`fwupdmgr get-devices` para ver qué cubre). Para el BIOS de este ASUS:

- LVFS **no** publica el BIOS de este modelo; se actualiza desde ASUS con EZ Flash y un USB FAT32
  (hoy va en `G614PR.316`).
- Verificación: `cat /sys/class/dmi/id/bios_version` (o `dmidecode -s bios-version` como root).
- Riesgo: es la operación menos reversible de todas. Con cargador conectado, batería por encima del
  50 % y sin trabajo pendiente. Si el equipo se cuelga a mitad de una escritura de firmware, se
  queda sin arranque y sin recuperación por software.

## Pendiente

- La primera vuelta completa está en marcha el 2026-11-23: `nix flake update` movió nixpkgs del
  2026-11-13 al 2026-11-21 (más stylix, zen-browser, rust-overlay y plasma-panel-colorizer). El
  efecto medido en la evaluación: kernel de **7.3.4 a 7.3.5** (misma serie, parche) y Plasma de
  **6.8.2 a 6.8.3**. Falta el switch y el reinicio con la verificación de arriba.
