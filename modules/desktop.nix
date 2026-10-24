{ config, pkgs, lib,  ... }:

{
  # ============================================================================
  # KDE Plasma 6 + SDDM
  # ============================================================================
  services.displayManager.sddm = {
    enable = true;
    wayland.enable =  true;
  };

  services.desktopManager.plasma6.enable = true;
  services.displayManager.defaultSession = lib.mkForce "plasma";

  # KDE Connect (integración con smartphone y apertura automática de puertos)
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
  # Services & Connectivity
  # ============================================================================
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };



  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
    # Hermes Desktop (NVIDIA + Wayland): el binario trae un fallback que rutea ANGLE
    # por SwiftShader (render por SOFTWARE) y lo deja PEGADO en
    # ~/.config/Hermes/nvidia-egl-fallback.json. Como el paquete reporta version
    # 0.0.0, ese marcador nunca expira y la app queda acelerada por CPU
    # (~10 nucleos al 100%). Con esto la app siempre reintenta GL por hardware.
    HERMES_DESKTOP_NVIDIA_SWIFTSHADER = "0";
  };

  services.printing.enable = true;
  services.fstrim.enable = true;
  services.fwupd.enable = true;
  services.flatpak.enable = true;
  #services.cloudflare-warp.enable = true;
}
