# NixOS Config — ASUS ROG Strix G16 (`G614PR`)

Mi configuración de NixOS (Flakes + Home Manager) para un ASUS ROG Strix G16 `G614PR` con AMD y NVIDIA. Incluye un tema propio de estilo Windows 98 ("Neo-Win98") aplicado a GRUB, SDDM, Plasma y el navegador.

Es una configuración personal: depende de mi hardware y de mi usuario, así que no está pensada para aplicarse tal cual en otro equipo. Si te sirve algo, lo más fácil es copiar módulos sueltos.

![Pantalla de login SDDM con el tema Neo-Win98](assets/sddm-neo-win98.jpg)

## Qué usa

| Categoría | Componente |
| :--- | :--- |
| Sistema | NixOS unstable con `linuxPackages_latest` |
| Arranque | GRUB con tema propio ([`grub-neo-win98`](modules/grub-neo-win98)) |
| Login | SDDM con tema Qt6 propio ([`sddm-neo-win98`](modules/sddm-neo-win98)) |
| Escritorio | KDE Plasma 6 en Wayland, configurado con `plasma-manager`, y menú de inicio propio ([`plasma-startmenu-win98`](modules/plasma-startmenu-win98)) |
| Tema | Neo-Win98 claro y oscuro: Stylix, Klassy, iconos SE98, Iosevka Aile y DepartureMono Nerd Font |
| Terminal y shell | Kitty, Zsh y Starship |
| Navegador | Zen Browser |
| Editores | Neovim, VS Code, Antigravity IDE |
| Servicios | Tailscale, SearXNG local, servidor LLM bajo demanda, DSH, Ananicy-cpp |
| Mantenimiento | `nh` para rebuild y limpieza automática |

## Estructura

```text
├── flake.nix                  # inputs y salida nixosConfigurations.nixos
├── hosts/rog-strix/
│   ├── default.nix            # red, firewall, usuario, nh, ananicy
│   └── hardware-configuration.nix
├── modules/
│   ├── asus.nix               # plataforma ASUS ROG
│   ├── boot.nix               # GRUB, parámetros de kernel
│   ├── desktop.nix            # Plasma 6, PipeWire, servicios de sesión
│   ├── dsh.nix                # servicios DSH
│   ├── games.nix              # Steam y GameMode
│   ├── grub-neo-win98/        # tema de GRUB (1920x1200)
│   ├── hardware.nix           # hardware, audio y energía
│   ├── home-manager.nix       # configuración de usuario (Kitty, Zsh, Git, Plasma, Zen)
│   ├── llm.nix                # servidor LLM local bajo demanda, aislado
│   ├── nvidia.nix             # driver NVIDIA
│   ├── packages.nix           # paquetes de sistema y desarrollo
│   ├── plasma.nix             # configuración declarativa de Plasma 6
│   ├── plasma-startmenu-win98/# plasmoid del menú de inicio
│   ├── plasma-win98.nix       # tema Neo-Win98 (iconos, Look-and-Feel, GTK, Vesktop)
│   ├── sddm-neo-win98/        # tema de login
│   ├── searxng.nix            # SearXNG local + Redis
│   ├── theme.nix              # Stylix, paleta, consola y fuentes
│   └── zen.nix                # perfil y estilos de Zen Browser
├── assets/                    # imágenes del README
└── docs/                      # runbooks y políticas
```

## Aplicar cambios

```bash
nh os switch
# o
sudo nixos-rebuild switch --flake ~/nixos-config#nixos
```

## Documentación

- [Runbook](docs/runbook.md): rebuild, rollback, recuperación y problemas conocidos.
- [Respaldo del home](docs/backup.md): restic, retención y restauración.
- [Puertos y firewall](docs/network-ports.md): qué escucha dónde y qué abre el firewall.
- [Kernel y cuelgues](docs/kernel-policy.md): rollback y captura de vmcore con kdump.
- [Endurecimiento](docs/hardening.md): aislamiento del servidor LLM, `rp_filter` y decisiones descartadas.
- [Actualizaciones](docs/updates.md): cadencia, inputs fijados y firmware/BIOS.
- [Cifrado del disco](docs/luks.md): LUKS2, qué se cifra y qué no.
- [Issue tracker](docs/agents/issue-tracker.md): dónde publican tickets las skills de agentes.

---

## Licencia

[MIT](LICENSE) © 2026 shwk1
