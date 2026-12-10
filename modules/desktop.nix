{ config, pkgs, lib, ... }:

let
  # Custom Qt6 SDDM theme matching Neo-Win98: floating beveled dialog, retro banner,
  # classic bottom taskbar with session Start menu & clock, full-screen wallpaper.
  sddmTheme = pkgs.runCommand "sddm-neo-win98-theme" { } ''
    themeDir=$out/share/sddm/themes/neo-win98
    mkdir -p "$themeDir"
    install -Dm644 ${./sddm-neo-win98/metadata.desktop} "$themeDir/metadata.desktop"
    install -Dm644 ${./sddm-neo-win98/theme.conf} "$themeDir/theme.conf"
    install -Dm644 ${./sddm-neo-win98/Main.qml} "$themeDir/Main.qml"
    install -Dm644 ${./wallpapers/win98-wallpaper.jpg} "$themeDir/win98-wallpaper.jpg"
    install -Dm644 ${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg "$themeDir/nix-snowflake.svg"
    install -Dm644 ${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake-white.svg "$themeDir/nix-snowflake-white.svg"
  '';
in
{
  # ============================================================================
  # KDE Plasma 6 + SDDM
  # ============================================================================
  services.displayManager.sddm = {
    enable = true;
    # Run the SDDM greeter on X11 (user sessions Plasma and Niri stay Wayland).
    # Avoids both the KWin-in-SDDM DRM master handoff bug and Weston 16 kiosk
    # pointer/cursor breakage on NVIDIA RTX 5070 Ti.
    wayland.enable = false;
    theme = "neo-win98";
    extraPackages = [
      sddmTheme
      pkgs.kdePackages.qtsvg
      pkgs.kdePackages.qtvirtualkeyboard
    ];
    settings = {
      General = {
        GreeterEnvironment = "XCURSOR_THEME=Vanilla-DMZ,XCURSOR_SIZE=24";
      };
      Theme = {
        CursorTheme = "Vanilla-DMZ";
        CursorSize = 24;
      };
    };
  };

  services.desktopManager.plasma6.enable = true;
  services.displayManager.defaultSession = lib.mkForce "plasma";

  # KDE Connect disabled at startup (enable if phone integration is needed).
  programs.kdeconnect.enable = false;

  # Skip 16s wait-online boot delay when starting desktop session.
  systemd.services.NetworkManager-wait-online.enable = false;

  services.xserver = {
    enable = true;
    xkb.layout = "us";
    xkb.variant = "altgr-intl";
  };

  environment.systemPackages = with pkgs; [
    kdePackages.xdg-desktop-portal-kde
    klassy
    vanilla-dmz
    bibata-cursors
    sddmTheme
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
    # Not powered at boot: it measured "Powered: no" in the daily session and
    # the controller is only used on demand. Flip to true to get it back.
    powerOnBoot = false;
  };



  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
  };

  services.printing.enable = false;
  # Plasma uses KWallet for org.freedesktop.secrets; avoid D-Bus duplicate conflict with gnome-keyring.
  services.gnome.gnome-keyring.enable = lib.mkForce false;
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    discover
  ];
  services.fstrim.enable = true;
  services.fwupd.enable = true;
  services.flatpak.enable = true;
  #services.cloudflare-warp.enable = true;
}
