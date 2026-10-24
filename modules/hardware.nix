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
  # Wake-on-LAN and USB persistence
  # ============================================================================

  environment.systemPackages = [ pkgs.ethtool ];

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="net", KERNEL=="enp3s0", RUN+="${pkgs.ethtool}/bin/ethtool -s enp3s0 wol g"

    # Huion Kamvas 22 Gen 3 (GS2203 / 256c:2015)
    KERNEL=="hidraw*", ATTRS{idVendor}=="256c", ATTRS{idProduct}=="2015", TAG+="uaccess", TAG+="udev-acl"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="256c", ATTRS{idProduct}=="2015", TAG+="uaccess", TAG+="udev-acl"
    SUBSYSTEM=="input", ATTRS{idVendor}=="256c", ATTRS{idProduct}=="2015", ENV{ID_INPUT}="1", ENV{ID_INPUT_TABLET}="1"
  '';

  systemd.services.wol-enp3s0 = {
    after = [ "sys-subsystem-net-devices-enp3s0.device" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.ethtool}/bin/ethtool -s enp3s0 wol g";
      RemainAfterExit = true;
    };
  };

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
