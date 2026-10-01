{ config, lib, pkgs, modulesPath, ... }:

{
  # ============================================================================
  # 1. SOUND (Pipewire)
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

  #=== graphics ===
  hardware.graphics = {
    enable = true;

    enable32Bit = true;
  };

  # === zram ===
  zramSwap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "zstd";
  };
  # ============================================================================
  # 2. WoL & USB Persistence
  # ============================================================================

  environment.systemPackages = [ pkgs.ethtool ];

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="pci", ATTR{power/control}="on"
    ACTION=="add", SUBSYSTEM=="net", KERNEL=="enp3s0", RUN+="${pkgs.ethtool}/bin/ethtool -s enp3s0 wol g"
  '';

  systemd.services.wol-enp3s0 = {
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.ethtool}/bin/ethtool -s enp3s0 wol g";
      RemainAfterExit = true;
    };
  };

  # Thunderbolt / USB4 support
  services.hardware.bolt.enable = true;

  # ============================================================================
  # 3. BTRFS MAINTENANCE
  # ============================================================================
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/" "/mnt/data" ];
  };
}
