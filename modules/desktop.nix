{ config, pkgs, lib, ... }:

{
  # ============================================================================
  # KDE Plasma 6 + SDDM
  # ============================================================================
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
    # The greeter must not run kwin. Two kwin instances handing over the DRM
    # master at login throw "atomic commit failed: Permission denied" and can
    # leave the session unable to present frames. weston is the nixpkgs default.
    wayland.compositor = lib.mkForce "weston";

    # Pin the login screen to the laptop panel. Weston's kiosk shell draws the
    # greeter on the output that owns the seat, and the seat follows the first
    # connected output -- HDMI-A-1 (the Kamvas pen display) here -- so eDP-1
    # stayed black. Turning the external outputs off only for the greeter keeps
    # the login on the built-in screen whatever is plugged in.
    # shortcut: this re-creates the weston.ini nixpkgs generates internally
    # (keyboard + libinput only); re-check it after a nixpkgs update.
    wayland.compositorCommand = lib.mkForce (
      let
        xkb = config.services.xserver.xkb;
        mouse = config.services.libinput.mouse;
        greeterIni = pkgs.writeText "weston-greeter.ini" ''
          [libinput]
          enable-tap=${lib.boolToString mouse.tapping}
          left-handed=${lib.boolToString mouse.leftHanded}

          [keyboard]
          keymap_model=${xkb.model}
          keymap_layout=${xkb.layout}
          keymap_variant=${xkb.variant}
          keymap_options=${xkb.options}

          [output]
          name=HDMI-A-1
          mode=off

          [output]
          name=DP-1
          mode=off

          [output]
          name=DP-2
          mode=off
        '';
      in
      "${lib.getExe pkgs.weston} --shell=kiosk -c ${greeterIni}"
    );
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

  services.printing.enable = true;
  services.fstrim.enable = true;
  services.fwupd.enable = true;
  services.flatpak.enable = true;
  #services.cloudflare-warp.enable = true;
}
