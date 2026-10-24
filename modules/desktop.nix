{ config, pkgs, lib, ... }:

{
  # ============================================================================
  # KDE Plasma 6 + SDDM
  # ============================================================================
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
  };

  services.desktopManager.plasma6.enable = true;
  services.displayManager.defaultSession = lib.mkForce "plasma";

  # KDE Connect: phone integration and automatic port opening.
  programs.kdeconnect.enable = true;

  services.xserver = {
    enable = true;
    xkb.layout = "us";
    xkb.variant = "altgr-intl";
  };

  environment.systemPackages = with pkgs; [
    kdePackages.xdg-desktop-portal-kde
    (pkgs.sddm-astronaut.override {
      themeConfig = {
        MainColor = "#2e3440";
        AccentColor = "#88c0d0";
        Background = "${./wallpapers/wallhaven-1jv6qw_2560x1440.png}";
      };
    })
  ];

  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;
    extraPortals = [
      pkgs.kdePackages.xdg-desktop-portal-kde
      pkgs.xdg-desktop-portal-gtk
    ];
    config.common.default = "kde";

  };

  # ============================================================================
  # Services & connectivity
  # ============================================================================
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };



  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
    # Hermes Desktop (NVIDIA + Wayland) ships a fallback that routes ANGLE
    # through SwiftShader (software rendering) and persists it in
    # ~/.config/Hermes/nvidia-egl-fallback.json. The package reports version
    # 0.0.0, so the marker never expires and the app stays CPU-bound. This
    # forces a hardware GL retry.
    HERMES_DESKTOP_NVIDIA_SWIFTSHADER = "0";
  };

  services.printing.enable = true;
  services.fstrim.enable = true;
  services.fwupd.enable = true;
  services.flatpak.enable = true;
  #services.cloudflare-warp.enable = true;
}
