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
    ../../modules/searxng.nix
    ../../modules/dsh.nix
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
  networking.firewall = {
    enable = true;
    # 3080 (DSH web) and 8080 (LLM) bind to loopback, so this only matters if
    # their bind address changes. 80/443/3000 had no listeners.
    # 3081 is dsh-pocket's phone proxy: it binds 0.0.0.0 by design, so this one
    # has to be really open for the phone to reach the DSH UI.
    allowedTCPPorts = [ 3080 3081 8080 ];
    allowedUDPPorts = [ 4950 4955 2302 2303 ];
    allowedUDPPortRanges = [ { from = 27000; to = 27050; } ];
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
    packages = with pkgs; [ kdePackages.kate ];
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
