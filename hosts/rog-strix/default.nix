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
    #../../modules/niri.nix
    ../../modules/theme.nix
  ];

  # ============================================================================
  # GENERAL CONFIGURATION
  # ============================================================================
  networking.hostName = "nixos";
  networking.networkmanager= {
    enable = true;
    wifi.powersave = false;
  };
  time.timeZone = "America/Santiago";

  # === Compatibilidad de Binarios Externos (LSP, VSCode, NodeJS) ===
  programs.nix-ld.enable = true;

  programs.xwayland.enable = true;

  services.tailscale.enable = true;

  environment.etc."libinput/local-overrides.quirks".text = ''
    [Logitech G502 Disable Hi-Res Scroll]
    MatchName=*Logitech G502*
    AttrEventCode=-REL_WHEEL_HI_RES;-REL_HWHEEL_HI_RES;
  '';

  
  # === Localization ===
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

  # === Red ===
  networking.nameservers = [ "1.1.1.1" "8.8.8.8" ];
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 80 443 3000 8080 ];
    allowedUDPPorts = [ 4950 4955 2302 2303 ];
    allowedUDPPortRanges = [ { from = 27000; to = 27050; } ];
  };

  hardware.enableAllFirmware = true;
  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;

  # ============================================================================
  # USERS & SYSTEM
  # ============================================================================
  programs.zsh.enable = true;
  users.users.shwki = {
    isNormalUser = true;
    description = "shwki";
    shell = pkgs.zsh;
    extraGroups = [ "networkmanager" "wheel" "gamemode" "video" "render" "input" ];
    packages = with pkgs; [ kdePackages.kate ];
  };
  
  environment.shellAliases = {
    l = "eza -lh --icons=auto";
    ls = "eza -1 --icons=auto";
    rebuild = "nh os switch /home/shwki/nixos-config";
    cleargb = "nh clean all";
  };

  # === Nix Helper (nh) CLI ===
  programs.nh = {
    enable = true;
    clean = {
      enable = true;
      extraArgs = "--keep-since 7d --keep 5";
    };
    flake = "/home/shwki/nixos-config";
  };

  # === Automatic Garbage Collection & Store Optimisation ===
  nix.gc.automatic = false; # Gestionado por programs.nh.clean
  nix.optimise.automatic = true;

  # === Auto Process Tuning for Gaming and Desktop (Ananicy) ===
  services.ananicy = {
    enable = true;
    package = pkgs.ananicy-cpp;
    rulesProvider = pkgs.ananicy-rules-cachyos;
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nixpkgs.config.allowUnfree = true;
  system.stateVersion = "25.11";


}
