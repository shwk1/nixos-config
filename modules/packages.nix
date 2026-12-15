{ pkgs, inputs, ... }:

{
  # Allow unfree packages.
  nixpkgs.config.allowUnfree = true;

  programs.gpu-screen-recorder.enable = true;

  # --- GSR hardware encoding ---
  # Driver 595 caps NVENC at API 13.0. GSR >= 6.1.7 pins nv-codec-headers
  # 13.0.19.0 and patches ffmpeg to negotiate the NVENC API at runtime, so the
  # old ffmpeg_8 override is gone: the argument was renamed to ffmpeg_9.

  environment.systemPackages = with pkgs; [
    # --- System & terminal ---
    neovim
    wget
    curl
    git
    github-cli
    fastfetch
    lm_sensors
    nftables
    efibootmgr
    smartmontools
    pciutils
    usbutils
    iotop
    btop
    lshw
    mold

    # --- LazyVim dependencies ---
    ripgrep
    fd
    unzip
    lua-language-server

    # --- Development ---
    gcc
    gnumake
    p7zip
    vscode
    nil
    nixfmt
    (rust-bin.stable.latest.default.override {
      extensions = [ "rust-src" "rust-analyzer" "clippy" "rustfmt" ];
    })
    (python3.withPackages (ps: with ps; [
      dbus-python
      pygobject3
    ]))

    # --- Graphics utilities ---
    krita
    grim
    slurp
    wl-clipboard
    networkmanagerapplet
    pywal
    obsidian
    rclone

    # --- Apps ---
    xdg-terminal-exec
    peazip
    notepad-next
    qview
    sioyek
    heroic
    pear-desktop
    obs-studio
    gpu-screen-recorder-gtk
    haruna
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
    }) # Kenku FM: forced --disable-gpu.
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-cli
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-ide
    claude-code
    inputs.claude-desktop.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop-fhs
    # --- Gaming ---
    (prismlauncher.override {
      jdks = [
        temurin-bin-8
        temurin-bin-17
        temurin-bin-21
        jdk25
      ];
    })

    # --- Audio ---
    wireplumber
    nicotine-plus

    # --- Others ---
    w3m
    rimsort
    cloudflare-warp

    # --- Scripts & patches ---

    # Gemini Desktop: isolated Chromium web app window for gemini.google.com.
    (pkgs.symlinkJoin {
      name = "gemini-desktop";
      paths = [
        (pkgs.writeShellScriptBin "gemini-desktop" ''
          exec ${pkgs.chromium}/bin/chromium \
            --app="https://gemini.google.com" \
            --user-data-dir="$HOME/.local/share/gemini-desktop" \
            --class="gemini-desktop" \
            --ozone-platform-hint=auto \
            "$@"
        '')
        (pkgs.makeDesktopItem {
          name = "gemini-desktop";
          desktopName = "Gemini Desktop";
          comment = "Google Gemini standalone web app";
          exec = "gemini-desktop";
          icon = "chromium";
          startupWMClass = "gemini-desktop";
          categories = [ "Network" "Utility" ];
        })
      ];
    })

    # Tidal: disable GPU.
    (pkgs.symlinkJoin {
      name = "tidal-hifi";
      paths = [ pkgs.tidal-hifi ];
      buildInputs = [ pkgs.makeWrapper ];
      postBuild = ''wrapProgram $out/bin/tidal-hifi --add-flags "--disable-gpu"'';
    })

    # usbackup: copy this repo to the USB drive.
    (pkgs.writeShellScriptBin "usbackup" ''
        TIMESTAMP=$(date +%Y-%m-%d_%H-%M)
        USB_ROOT="/run/media/shwki/NIX_BACKUPS"
        TARGET_DIR="$USB_ROOT/backups/$TIMESTAMP"

        if [ ! -d "$USB_ROOT" ]; then
          echo "USB Drive (NIX_BACKUPS) not found." >&2
          exit 1
        fi
        # A failed copy (full drive, unplugged mid-run) must not report success.
        if mkdir -p "$TARGET_DIR" \
          && ${pkgs.rsync}/bin/rsync -av --delete /home/shwki/nixos-config/ "$TARGET_DIR/"; then
          echo "Backup created successfully at: $TARGET_DIR"
        else
          echo "Backup FAILED: $TARGET_DIR is incomplete." >&2
          exit 1
        fi
    '')
  ];
}
