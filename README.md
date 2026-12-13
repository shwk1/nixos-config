# NixOS Config — ASUS ROG Strix G16 (`G614PR`)

Configuración declarativa de **NixOS** (Flakes + Home Manager) para un portátil **ASUS ROG Strix G16 `G614PR`** (AMD + NVIDIA), construida alrededor de un tema propio de estética Windows 98 (**Neo-Win98**) aplicado de extremo a extremo en GRUB, SDDM, KDE Plasma 6 y el navegador.

> **Nota:** está ajustada a mi hardware y usuario específicos; no está pensada para aplicarse tal cual en otra máquina, sino como referencia o para reutilizar módulos puntuales.

![Pantalla de login SDDM con el tema Neo-Win98](assets/sddm-neo-win98.jpg)

## Stack principal

| Categoría | Componente |
| :--- | :--- |
| Sistema | NixOS unstable con `linuxPackages_latest` |
| Arranque | GRUB con tema propio ([`grub-neo-win98`](modules/grub-neo-win98)) |
| Login | SDDM con tema Qt6 propio ([`sddm-neo-win98`](modules/sddm-neo-win98)) |
| Escritorio | KDE Plasma 6 en Wayland (`plasma-manager`) y menú de inicio propio ([`plasma-startmenu-win98`](modules/plasma-startmenu-win98)) |
| Estética | Neo-Win98 claro y oscuro: Stylix, Klassy, iconos SE98, Iosevka Aile y DepartureMono Nerd Font |
| Terminal y shell | Kitty, Zsh y Starship |
| Navegador | Zen Browser |
| Editores | Neovim, VS Code y Antigravity IDE |
| Servicios | Tailscale, SearXNG local, servidor LLM bajo demanda, DSH y Ananicy-cpp |
| Mantenimiento | `nh` para rebuilds y limpieza automática |

## Estructura

```text
├── flake.nix                   # inputs y salida nixosConfigurations.nixos
├── hosts/rog-strix/
│   ├── default.nix             # red, firewall, usuario, nh, ananicy
│   └── hardware-configuration.nix
├── modules/
│   ├── asus.nix                # plataforma ASUS ROG
│   ├── boot.nix                # GRUB y parámetros de kernel
│   ├── desktop.nix             # Plasma 6, PipeWire y servicios de sesión
│   ├── dsh.nix                 # servicios DSH
│   ├── games.nix               # Steam y GameMode
│   ├── grub-neo-win98/         # tema GRUB (1920x1200)
│   ├── hardware.nix            # hardware, audio y energía
│   ├── home-manager.nix        # configuración de usuario (Kitty, Zsh, Git, Plasma, Zen)
│   ├── llm.nix                 # servidor LLM local bajo demanda, aislado
│   ├── nvidia.nix              # driver NVIDIA
│   ├── packages.nix            # paquetes de sistema y desarrollo
│   ├── plasma.nix              # configuración declarativa de Plasma 6
│   ├── plasma-startmenu-win98/ # plasmoid del menú de inicio
│   ├── plasma-win98.nix        # tema Neo-Win98 (iconos, Look-and-Feel, GTK, Vesktop)
│   ├── sddm-neo-win98/         # tema de login Qt6
│   ├── searxng.nix             # SearXNG local + Redis
│   ├── theme.nix               # Stylix, paleta, consola y fuentes
│   └── zen.nix                 # perfil y estilos de Zen Browser
├── assets/                     # capturas del README
└── docs/                       # runbooks y políticas operativas
```

## Aplicar cambios

```bash
nh os switch
# o directamente:
sudo nixos-rebuild switch --flake ~/nixos-config#nixos
```

## Documentación operativa

- [Runbook](docs/runbook.md): rebuild, rollback, recuperación y problemas conocidos.
- [Respaldo del home](docs/backup.md): Restic, políticas de retención y restauración.
- [Puertos y firewall](docs/network-ports.md): servicios expuestos y reglas activas.
- [Kernel y cuelgues](docs/kernel-policy.md): rollback y captura de `vmcore` con `kdump`.
- [Endurecimiento](docs/hardening.md): aislamiento del servidor LLM, `rp_filter` y medidas descartadas.
- [Actualizaciones](docs/updates.md): cadencia, inputs fijados y firmware/BIOS.
- [Cifrado del disco](docs/luks.md): LUKS2, qué se cifra y qué queda fuera.
- [Issue tracker](docs/agents/issue-tracker.md): dónde publican tickets las skills de agentes.

## Ecosistema relacionado

Este repositorio articula el resto de herramientas que construí para este mismo equipo:

- [`rog-strix-g16-control`](https://github.com/shwk1/rog-strix-g16-control): daemon, CLI y TUI en Rust para perfiles, ventiladores, potencia y Aura RGB del `G614PR`.
- [`Helm`](https://github.com/shwk1/Helm): cockpit de terminal (`ratatui`) para servicios de IA local, hardware y acciones de NixOS.
- [`kabe98`](https://github.com/shwk1/kabe98): descarga y escalado GPU (PyTorch CUDA + Spandrel) de fondos de pantalla con estilo Neo-Win98.
- [`shutter`](https://github.com/shwk1/shutter): controlador de slideshow y transiciones de fondos para KDE Plasma 6.

---

## Licencia

[MIT](LICENSE) © 2026 shwk1
