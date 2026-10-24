{ pkgs, inputs, ... }:

{
  # Allow unFree packages
  nixpkgs.config.allowUnfree = true;

  programs.gpu-screen-recorder.enable = true;

  environment.systemPackages = with pkgs; [
    # === System & Terminal ===
    neovim
    wget
    curl
    git
    github-cli
    fastfetch
    lm_sensors
    pciutils
    usbutils
    iotop
    btop
    lshw
    mold

    # === LazyVim Dependencies ===
    ripgrep
    fd
    unzip
    lua-language-server

    # === Develop ===
    gcc
    gnumake
    p7zip
    vscode
    (rust-bin.stable.latest.default.override {
      extensions = [ "rust-src" "rust-analyzer" "clippy" "rustfmt" ];
    })
    (python3.withPackages (ps: with ps; [
      dbus-python
      pygobject3
    ]))

    # === Graphic Utils ===
    krita
    grim
    slurp
    wl-clipboard
    networkmanagerapplet
    nautilus
    pywal
    obsidian
    rclone

    #=== Some apps... ===
    heroic
    pear-desktop
    obs-studio
    gpu-screen-recorder-gtk
    (let
      kenkuOrig = inputs.kenku-pkgs.packages.${pkgs.stdenv.hostPlatform.system}.kenku-fm;
    in pkgs.symlinkJoin {
      name = "kenku-fm";
      paths = [ kenkuOrig ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        rm $out/bin/kenku-fm
        makeWrapper ${kenkuOrig}/bin/kenku-fm $out/bin/kenku-fm \
          --add-flags "--disable-gpu"
      '';
    }) # <-- Kenku FM con --disable-gpu por defecto
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-ide
    #=== AI Coding & Agents ===
    opencode
    opencode-desktop
    #=== Gaming ===
    (prismlauncher.override {
      jdks = [
        temurin-bin-8
        temurin-bin-17
        temurin-bin-21
        jdk25
      ];
    })

    #=== Audio ===
    easyeffects
    wireplumber
    nicotine-plus

    #=== Others ===
    w3m
    rimsort
    cloudflare-warp

    #=== Scripts & Patches ===

    # Patch Tidal
    (pkgs.symlinkJoin {
      name = "tidal-hifi";
      paths = [ pkgs.tidal-hifi ];
      buildInputs = [ pkgs.makeWrapper ];
      postBuild = ''wrapProgram $out/bin/tidal-hifi --add-flags "--disable-gpu"'';
    })

    # Script Backup
    (pkgs.writeShellScriptBin "usbackup" ''
        TIMESTAMP=$(date +%Y-%m-%d_%H-%M)
        USB_ROOT="/run/media/shwki/NIX_BACKUPS"
        TARGET_DIR="$USB_ROOT/backups/$TIMESTAMP"

        if [ -d "$USB_ROOT" ]; then
          mkdir -p "$TARGET_DIR"
          ${pkgs.rsync}/bin/rsync -av --delete /home/shwki/nixos-config/ "$TARGET_DIR/"
          echo "Backup created successfully at: $TARGET_DIR"
        else
          echo "USB Drive (NIX_BACKUPS) not found."
        fi
    '')
  ];
}
