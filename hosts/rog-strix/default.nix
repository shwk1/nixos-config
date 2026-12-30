{ config, pkgs, inputs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/hardware.nix
    ../../modules/home-manager.nix
    ../../modules/asus.nix
    ../../modules/nvidia.nix
    ../../modules/llm.nix
    ../../modules/games.nix
    ../../modules/boot.nix
    ../../modules/packages.nix
    ../../modules/desktop.nix
    ../../modules/shutterd.nix
    ../../modules/kde-gtk-config.nix
    ../../modules/niri.nix
    ../../modules/searxng.nix
    ../../modules/dsh.nix
    ../../modules/phone-ssh.nix
    ../../modules/theme.nix
  ];

  # ============================================================================
  # General
  # ============================================================================
  networking.hostName = "nixos";
  networking.networkmanager = {
    enable = true;
    wifi.powersave = false;
    settings = {
      device = {
        "wifi.scan-rand-mac-address" = "no";
      };
      connection = {
        "wifi.powersave" = 2;
      };
    };
  };

  time.timeZone = "America/Santiago";

  # --- nix-ld: unpatched binaries (LSP servers, VS Code, Node) ---
  programs.nix-ld.enable = true;

  programs.xwayland.enable = true;

  services.tailscale.enable = true;

  environment.etc."libinput/local-overrides.quirks".text = ''
    [Logitech G502 Disable Hi-Res Scroll]
    MatchName=*Logitech G502*
    AttrEventCode=-REL_WHEEL_HI_RES;-REL_HWHEEL_HI_RES;
  '';

  # --- Locale ---
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "es_CL.UTF-8";
    LC_IDENTIFICATION = "es_CL.UTF-8";
    LC_MEASUREMENT = "es_CL.UTF-8";
    LC_MONETARY = "es_CL.UTF-8";
    LC_NAME = "es_CL.UTF-8";
    LC_NUMERIC = "es_CL.UTF-8";
    LC_PAPER = "es_CL.UTF-8";
    LC_TELEPHONE = "es_CL.UTF-8";
    LC_TIME = "es_CL.UTF-8";
  };

  # --- Network ---
  networking.nameservers = [ "1.1.1.1" "8.8.8.8" ];
  # Ports are audited in docs/network-ports.md: every listener has an owner, a
  # bind address and an auth story. The firewall only opens what a remote
  # device genuinely needs, and only on the interface it needs:
  #   3080  DSH web      -> 127.0.0.1, no firewall hole needed
  #   8080  llm-server   -> 127.0.0.1, on demand, no firewall hole needed
  #   3081  dsh-pocket   -> binds 0.0.0.0, allowed only on tailscale0 (phone over tailnet)
  #   8787  peer-notify  -> binds 0.0.0.0, allowed only on tailscale0 (pairing over tailnet)
  # 2026-11-23: 3080/8080/3081 came out of the global list; the two that must be
  # reachable from another device are scoped to the tailnet instead.
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ ];
    allowedUDPPorts = [ 4950 4955 2302 2303 ];
    allowedUDPPortRanges = [ { from = 27000; to = 27050; } ];
    interfaces."wlp4s0".allowedTCPPorts = [ 9876 ];
    interfaces."tailscale0".allowedTCPPorts = [ 3081 8787 9876 ];
  };

  hardware.enableAllFirmware = true;
  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;

  # ============================================================================
  # Users and system
  # ============================================================================
  programs.zsh.enable = true;
  users.users.shwki = {
    isNormalUser = true;
    description = "shwki";
    shell = pkgs.zsh;
    extraGroups = [ "networkmanager" "wheel" "gamemode" "video" "render" "input" ];
    packages = [ ];
  };

  # --- nh (Nix helper) ---
  programs.nh = {
    enable = true;
    clean = {
      enable = true;
      extraArgs = "--keep-since 7d --keep 5";
    };
    flake = "/home/shwki/nixos-config";
  };

  # --- Garbage collection ---
  nix.gc.automatic = false; # handled by programs.nh.clean
  nix.optimise.automatic = true;

  # --- /tmp in RAM ---
  # nix-daemon builds in /tmp; local CUDA builds (llama-cpp-cuda, btop) wrote
  # their intermediates to the system SSD. 50 % of 38 GiB fits those builds;
  # if one ever runs out of space, point nix.settings.build-dir elsewhere.
  boot.tmp = {
    useTmpfs = true;
    tmpfsSize = "50%";
  };
  # Without this, switching to a generation without this /tmp unmounts it. D-Bus
  # needs /tmp, stops with it, and takes the desktop session down.
  # WARNING: any change to this block restarts tmp.mount and causes just that.
  # Apply it with `nh os boot` and reboot, never with `switch` (2026-12-24: the
  # session froze and /boot was damaged by the forced power-off).
  systemd.packages = [
    (pkgs.writeTextDir "etc/systemd/system/tmp.mount.d/keep.conf" ''
      [Unit]
      X-StopOnRemoval=false
    '')
  ];

  # --- Ananicy (priority tuning for games and desktop) ---
  services.ananicy = {
    enable = true;
    package = pkgs.ananicy-cpp;
    rulesProvider = pkgs.ananicy-rules-cachyos;
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nixpkgs.config.allowUnfree = true;
  system.stateVersion = "25.11";

}
