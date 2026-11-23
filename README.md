# ❄️ My NixOS Dotfiles

![NixOS](https://img.shields.io/badge/NixOS-27385D?style=for-the-badge&logo=nixos&logoColor=white)
![Asus](https://img.shields.io/badge/ASUS_ROG-0057D8?style=for-the-badge&logo=asus&logoColor=white)
![KDE Plasma](https://img.shields.io/badge/KDE_Plasma-1D99F3?style=for-the-badge&logo=kde&logoColor=white)

Configuration files for my **NixOS** system on **ASUS ROG Strix**.

## 🖼️ Showcase

![Desktop Screenshot](https://placehold.co/800x450/1a1b26/FFF?text=Screenshot+Coming+Soon)
## 🛠️ Tech Stack

| Category | Component |
|----------|-----------|
| **OS** | NixOS Unstable |
| **Host** | ASUS ROG Strix |
| **DE** | KDE Plasma 6 |
| **WM** | Niri (WIP) |
| **Terminal** | Kitty |
| **Shell** | Zsh + Starship |
| **Editor** | Neovim / VSCode |
| **Launcher** | Wofi / KRunner |


## 📂 Structure

```text
├── flake.nix          # Entry point (inputs & outputs)
├── hosts/
│   └── rog-strix/     # ASUS Laptop configuration
├── modules/
│   ├── asus.nix       # Fan curves & ROG Control
│   ├── desktop.nix    # KDE Plasma 6 & Pipewire
│   ├── games.nix      # Steam & Performance scripts
│   ├── nvidia.nix     # GPU Drivers & Prime Offload
│   └── ...
└── MilkGrub/          # Bootloader Theme
```

## 🚀 Installation

To replicate this setup on a fresh NixOS installation:

```bash
# 1. Clone the repository
git clone https://github.com/shwk1/dotfiles.git /etc/nixos
```
```bash
# 2. Switch to the new configuration
sudo nixos-rebuild switch --flake .#nixos
```

## 📚 Docs

- [Runbook](docs/runbook.md) — rebuild, rollback, recuperación y workarounds activos.
- [Issue tracker](docs/agents/issue-tracker.md) — dónde publican los tickets las skills.
- [Respaldo del home](docs/backup.md) — restic, retención, restauración y alertas.
- [Puertos y firewall](docs/network-ports.md) — quién escucha dónde y qué abre el firewall.
- [Kernel y cuelgues](docs/kernel-policy.md) — rollback y captura de vmcore con kdump.
- [Endurecimiento](docs/hardening.md) — sandbox del llm-server, rp_filter y decisiones negativas.
- [Actualizaciones](docs/updates.md) — cadencia, inputs pinneados y firmware/BIOS.
- [Cifrado del disco](docs/luks.md) — LUKS2 por reinstalación, qué se cifra y qué no.
 
 
