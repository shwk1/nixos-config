{ config, pkgs, lib, ... }:

let
  # SDDM Astronaut themed to match Rosé Pine + smoked glass wallpaper.
  sddmTheme =
    (pkgs.sddm-astronaut.override {
      embeddedTheme = "astronaut";
      themeConfig = {
        ScreenWidth = "1920";
        ScreenHeight = "1200";
        Font = "Plus Jakarta Sans";
        FontSize = "13";
        RoundCorners = "14";
        HourFormat = "HH:mm";
        DateFormat = "dddd d MMMM";

        Background = "Backgrounds/subahibi-piano-standing.png";
        CropBackground = "true";
        DimBackground = "0.22";
        DimBackgroundColor = "#191724";

        # Right-side frosted panel leaves the piano/character unobstructed on the left.
        FormPosition = "right";
        HaveFormBackground = "true";
        PartialBlur = "true";
        BlurMax = "48";
        Blur = "1.5";

        HeaderTextColor = "#e0def4";
        DateTextColor = "#e0def4";
        TimeTextColor = "#e0def4";

        FormBackgroundColor = "#191724";
        BackgroundColor = "#191724";

        LoginFieldBackgroundColor = "#1f1d2e";
        PasswordFieldBackgroundColor = "#1f1d2e";
        LoginFieldTextColor = "#e0def4";
        PasswordFieldTextColor = "#e0def4";
        UserIconColor = "#ebbcba";
        PasswordIconColor = "#ebbcba";
        PlaceholderTextColor = "#908caa";
        WarningColor = "#eb6f92";

        LoginButtonTextColor = "#191724";
        LoginButtonBackgroundColor = "#ebbcba";
        SystemButtonsIconsColor = "#e0def4";
        SessionButtonTextColor = "#e0def4";
        VirtualKeyboardButtonTextColor = "#e0def4";

        DropdownTextColor = "#e0def4";
        DropdownSelectedBackgroundColor = "#26233a";
        DropdownBackgroundColor = "#191724";

        HighlightTextColor = "#191724";
        HighlightBackgroundColor = "#ebbcba";
        HighlightBorderColor = "#ebbcba";

        HoverUserIconColor = "#c4a7e7";
        HoverPasswordIconColor = "#c4a7e7";
        HoverSystemButtonsIconsColor = "#ebbcba";
        HoverSessionButtonTextColor = "#ebbcba";
        HoverVirtualKeyboardButtonTextColor = "#ebbcba";
      };
    }).overrideAttrs (old: {
      installPhase = (old.installPhase or "") + ''
        chmod u+w $out/share/sddm/themes/sddm-astronaut-theme/Backgrounds
        install -Dm644 ${./wallpapers/subahibi-piano-standing.png} \
          $out/share/sddm/themes/sddm-astronaut-theme/Backgrounds/subahibi-piano-standing.png
      '';
    });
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
    theme = "sddm-astronaut-theme";
    extraPackages = [ sddmTheme ];
    settings = {
      General = {
        GreeterEnvironment = "XCURSOR_THEME=Bibata-Modern-Ice,XCURSOR_SIZE=24";
      };
      Theme = {
        CursorTheme = "Bibata-Modern-Ice";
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
