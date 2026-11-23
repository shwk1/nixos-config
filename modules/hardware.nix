{ config, lib, pkgs, modulesPath, ... }:

{
  # ============================================================================
  # Sound (PipeWire)
  # ============================================================================

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
    extraConfig.pipewire."92-low-latency" = {
      "context.properties" = {
        "default.clock.rate" = 48000;
        "default.clock.quantum" = 512;
        "default.clock.min-quantum" = 256;
        "default.clock.max-quantum" = 1024;
      };
    };
  };

  # --- Graphics ---
  hardware.graphics = {
    enable = true;

    enable32Bit = true;
  };

  # --- zram ---
  zramSwap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "zstd";
  };

  # ============================================================================
  # udev rules
  # ============================================================================
  # Wake-on-LAN removed 2026-11-23: it needs a permanent Ethernet link, which
  # this laptop does not have, and it keeps the PHY powered on battery.

  services.udev.extraRules = ''
    # Huion Kamvas 22 Gen 3 (GS2203 / 256c:2015)
    KERNEL=="hidraw*", ATTRS{idVendor}=="256c", ATTRS{idProduct}=="2015", TAG+="uaccess", TAG+="udev-acl"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="256c", ATTRS{idProduct}=="2015", TAG+="uaccess", TAG+="udev-acl"
    SUBSYSTEM=="input", ATTRS{idVendor}=="256c", ATTRS{idProduct}=="2015", ENV{ID_INPUT}="1", ENV{ID_INPUT_TABLET}="1"
  '';

  # Thunderbolt / USB4 support.
  services.hardware.bolt.enable = true;

  # ============================================================================
  # Drawing tablet (OpenTabletDriver for Huion Kamvas)
  # ============================================================================
  hardware.opentabletdriver = {
    enable = true;
    daemon.enable = true;
  };

  # ============================================================================
  # Btrfs maintenance
  # ============================================================================
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/" "/mnt/data" ];
  };
}
