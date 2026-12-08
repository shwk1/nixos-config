{ pkgs, lib, ... }:

{
  # ============================================================================
  # Niri (scrollable-tiling Wayland compositor) — Dual-Session alongside KDE
  # ============================================================================
  # Keep KDE Plasma 6 as default in modules/desktop.nix; SDDM offers both.
  programs.niri.enable = true;

  environment.systemPackages = with pkgs; [
    xwayland-satellite
    noctalia
    awww
    matugen
    fuzzel
    playerctl
    brightnessctl
    cliphist
    wl-clipboard
    cava
  ];

  # Prevent NVIDIA driver from holding freed Wayland compositor buffers in VRAM
  # (upstream Niri + NVIDIA recommendation; keeps compositor VRAM ~100 MB).
  environment.etc."nvidia/nvidia-application-profiles-rc.d/50-limit-free-buffer-pool-in-wayland-compositors.json".text =
    builtins.toJSON {
      rules = [
        {
          pattern = {
            feature = "procname";
            matches = "niri";
          };
          profile = "Limit Free Buffer Pool On Wayland Compositors";
        }
      ];
      profiles = [
        {
          name = "Limit Free Buffer Pool On Wayland Compositors";
          settings = [
            {
              key = "GLVidHeapReuseRatio";
              value = 0;
            }
          ];
        }
      ];
    };
}
