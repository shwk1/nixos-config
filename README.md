# ❄️ NixOS Config — ASUS ROG Strix G16 (`G614PR`)

![NixOS](https://img.shields.io/badge/NixOS-Unstable-27385D?style=for-the-badge&logo=nixos&logoColor=white)
![ASUS ROG](https://img.shields.io/badge/ASUS_ROG-G614PR-0057D8?style=for-the-badge&logo=asus&logoColor=white)
![KDE Plasma 6](https://img.shields.io/badge/KDE_Plasma_6-Wayland-1D99F3?style=for-the-badge&logo=kde&logoColor=white)

Configuración declarativa de **NixOS** (Flakes + Home Manager) para mi **ASUS ROG Strix G16 (`G614PR`)** con estética **Neo-Win98**.

## 🖼️ Preview

![SDDM Neo-Win98 Login](assets/sddm-neo-win98.jpg)

## 🛠️ Stack Actual

| Categoría | Componente |
|-----------|------------|
| **OS / Kernel** | NixOS Unstable (`linuxPackages_latest`) |
| **Bootloader** | GRUB + tema a medida [`grub-neo-win98`](modules/grub-neo-win98) |
| **Host** | ASUS ROG Strix G16 (`G614PR` · AMD + NVIDIA) |
| **Login (SDDM)** | Tema Qt6 a medida [`neo-win98`](modules/sddm-neo-win98) (teclado virtual bajo demanda) |
| **Escritorio** | KDE Plasma 6 (Wayland · `plasma-manager` · Start Menu [`neo-win98`](modules/plasma-startmenu-win98)) |
| **Tema** | **Neo-Win98 (Light & Dark)** — Stylix · Klassy · Iconos `SE98` · `Iosevka Aile` + `DepartureMono Nerd Font` |
| **Terminal** | Kitty |
| **Shell** | Zsh + Starship |
| **Navegador** | Zen Browser |
| **Editores** | Neovim · VS Code · Antigravity IDE |
| **Red / Servicios** | Tailscale · SearXNG (local) · `llm-server` (on-demand) · DSH · Ananicy-cpp |
| **Gestión Nix** | `nh` (rebuild y limpieza automática) |

## 📂 Estructura

```text
├── flake.nix                  # Inputs pinneados y salida nixosConfigurations.nixos
├── hosts/
│   └── rog-strix/
│       ├── default.nix        # Red, firewall (tailscale0), usuario, nh, ananicy
│       └── hardware-configuration.nix
├── modules/
│   ├── asus.nix               # Soporte plataforma ASUS ROG
│   ├── boot.nix               # GRUB, parámetros de kernel y linuxPackages_latest
│   ├── desktop.nix            # KDE Plasma 6, PipeWire y servicios de sesión
│   ├── dsh.nix                # Servicios DSH
│   ├── games.nix              # Steam, GameMode y ajustes de gaming
│   ├── grub-neo-win98/        # Generador del tema GRUB Neo-Win98 (1920x1200)
│   ├── hardware.nix           # Ajustes de hardware, audio y energía
│   ├── home-manager.nix       # Configuración de usuario (Kitty, Zsh, Git, Plasma, Zen)
│   ├── llm.nix                # Servidor LLM local bajo demanda (sandboxed)
│   ├── nvidia.nix             # Driver NVIDIA y ajustes gráficos
│   ├── packages.nix           # Paquetes de sistema y desarrollo
│   ├── plasma.nix             # Configuración declarativa de KDE Plasma 6
│   ├── plasma-startmenu-win98/# Plasmoid Qt6 Start Menu Neo-Win98 (franja NixOS 98 + búsqueda)
│   ├── plasma-win98.nix       # Estética Neo-Win98 Light & Dark (SE98, Look-and-Feel, GTK, Vesktop)
│   ├── sddm-neo-win98/        # Tema Qt6 personalizado de login SDDM Neo-Win98
│   ├── searxng.nix            # Instancia local de SearXNG + Redis
│   ├── theme.nix              # Stylix, paleta clásica, consola VT oscura y fuentes
│   └── zen.nix                # Perfil, estilos Neo-Win98 y extensiones de Zen Browser
├── assets/                    # Capturas de pantalla para el README
└── docs/                      # Runbooks operativos y políticas
```

## 🚀 Uso y Rebuild

```bash
# Clonar en ~/nixos-config
git clone https://github.com/shwk1/nixos-config.git ~/nixos-config

# Aplicar cambios (con nh o nixos-rebuild)
nh os switch
# o:
sudo nixos-rebuild switch --flake ~/nixos-config#nixos
```

## 📚 Documentación

- [Runbook](docs/runbook.md) — rebuild, rollback, recuperación y workarounds activos.
- [Issue tracker](docs/agents/issue-tracker.md) — dónde publican los tickets las skills.
- [Respaldo del home](docs/backup.md) — restic, retención, restauración y alertas.
- [Puertos y firewall](docs/network-ports.md) — quién escucha dónde y qué abre el firewall.
- [Kernel y cuelgues](docs/kernel-policy.md) — rollback y captura de vmcore con kdump.
- [Endurecimiento](docs/hardening.md) — sandbox del llm-server, `rp_filter` y decisiones negativas.
- [Actualizaciones](docs/updates.md) — cadencia, inputs pinneados y firmware/BIOS.
- [Cifrado del disco](docs/luks.md) — LUKS2 por reinstalación, qué se cifra y qué no.
