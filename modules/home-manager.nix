{ config, pkgs, inputs, lib, ... }:

{
  # ============================================================================
  # System packages (fonts, audio)
  # ============================================================================
  environment.systemPackages = with pkgs; [
    pavucontrol
    jetbrains-mono
    nerd-fonts.jetbrains-mono
    font-awesome
    noto-fonts-color-emoji
    fira-code
  ];

  # ============================================================================
  # Home Manager
  # ============================================================================
  home-manager.users.shwki = { config, pkgs, lib, ... }: {
    imports = [
      ./plasma.nix
      ./zen.nix
    ];
    home.stateVersion = "25.11";
    home.packages = with pkgs;
      [
        eza
        bibata-cursors
        papirus-nord
        nordzy-icon-theme
        nordzy-cursor-theme
        kdePackages.qtstyleplugin-kvantum
        libsForQt5.qtstyleplugin-kvantum
      ];

    home.sessionPath = [ "$HOME/.local/bin" "$HOME/.npm-global/bin" ];

    home.sessionVariables = {
      NIXOS_OZONE_WL = "1";
      MOZ_ENABLE_WAYLAND = "1";
      ELECTRON_OZONE_PLATFORM_HINT = "auto";
      TERMINAL = "kitty";
    };

    # --- Aviso de vmcore ---
    # modules/boot.nix deja /var/crash/ATTENTION cuando un cuelgue produjo un
    # dump; esto lo convierte en una notificación de escritorio al entrar, sin
    # que haya que revisar el directorio a mano. El sello por mtime evita
    # repetir el aviso en cada login (el usuario no puede borrar el archivo,
    # /var/crash es de root).
    systemd.user.services.vmcore-notify = {
      Unit = {
        Description = "Avisa si hay un vmcore nuevo sin revisar";
        After = [ "graphical-session.target" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.writeShellScript "vmcore-notify" ''
          stamp="$HOME/.local/state/vmcore-notified"
          [ -f /var/crash/ATTENTION ] || exit 0
          mtime=$(stat -c %Y /var/crash/ATTENTION 2>/dev/null || echo 0)
          [ "$mtime" = 0 ] && exit 0
          if [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$mtime" ]; then
            exit 0
          fi
          mkdir -p "$(dirname "$stamp")"
          msg=$(tr '\n' ' ' < /var/crash/ATTENTION)
          notify-send -u critical -a "vmcore" "Cuelgue capturado" "$msg" || true
          printf '%s' "$mtime" > "$stamp"
        ''}";
      };
      Install.WantedBy = [ "default.target" ];
    };


    # --- Terminal (smoked glass, My Rice) ---
    programs.kitty = {
      enable = true;
      settings = {
        foreground = "#ffffff";
        background_blur = 20;
        dynamic_background_opacity = "yes";
        confirm_os_window_close = 0;
        font_family = "JetBrains Mono Nerd Font";
        cursor_shape = "beam";
        cursor_blink_interval = "0.5";
        window_padding_width = 10;
        # hide_window_decorations stays unset (default `no`): with `yes` kitty
        # forces client-side decoration mode and the window ends up frameless,
        # so it can only be closed with `exit`.
      };
      # stylix appends its base16 include after `settings`, so the Nord
      # #2e3440 background wins there; re-assert a darker base after the
      # include so the glass reads as smoked instead of solid grey.
      extraConfig = lib.mkAfter ''
        background #0b0e14
      '';
    };

    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "x-scheme-handler/terminal" = [ "kitty.desktop" ];
        "text/x-shellscript" = [ "kitty.desktop" ];
        "video/mp4" = [ "org.kde.haruna.desktop" ];
        "video/x-matroska" = [ "org.kde.haruna.desktop" ];
        "video/webm" = [ "org.kde.haruna.desktop" ];
        "video/quicktime" = [ "org.kde.haruna.desktop" ];
        "video/mpeg" = [ "org.kde.haruna.desktop" ];
        "video/ogg" = [ "org.kde.haruna.desktop" ];
        "video/vnd.avi" = [ "org.kde.haruna.desktop" ];
        "video/mp2t" = [ "org.kde.haruna.desktop" ];
        "video/x-ms-wmv" = [ "org.kde.haruna.desktop" ];
      };
    };


    xdg.configFile."xdg-terminals.list".text = ''
      kitty.desktop
    '';


    xdg.configFile."fastfetch/config.jsonc".text = ''
    {
      "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",

      "logo": {
        "type": "kitty",
        "source": "${./assets/fastfetch.png}",
        "width": 28,
        "height": 14,
        "padding": {
          "top": 1,
          "left": 1,
          "right": 3
        }
      },
      "display": {
        "separator": " 󰄾 ",
        "color": {
          "separator": "bright_black"
        }
      },

      "modules": [
        {
          "type": "title",
          "color": {
            "user": "blue",
            "at": "bright_black",
            "host": "cyan"
          }
        },
        {
          "type": "separator",
          "string": "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        },

        { "type": "os", "key": "󰣇 OS         ", "keyColor": "cyan" },
        { "type": "host", "key": "󰌢 Host       ", "keyColor": "cyan" },
        { "type": "kernel", "key": " Kernel     ", "keyColor": "cyan" },
        { "type": "uptime", "key": "󰅐 Uptime     ", "keyColor": "cyan" },
        { "type": "packages", "key": "󰏖 Packages   ", "keyColor": "cyan" },

        {
          "type": "separator",
          "string": "────────────────────────────────────────────────"
        },

        { "type": "de", "key": "󰧨 Desktop    ", "keyColor": "blue" },
        { "type": "wm", "key": "󰖯 WM         ", "keyColor": "blue" },
        { "type": "terminal", "key": " Terminal   ", "keyColor": "blue" },
        { "type": "shell", "key": " Shell      ", "keyColor": "blue" },
        { "type": "display", "key": "󰍹 Display    ", "keyColor": "blue" },

        {
          "type": "separator",
          "string": "────────────────────────────────────────────────"
        },

        { "type": "cpu", "key": "󰍛 CPU        ", "keyColor": "cyan", "temp": true },
        { "type": "gpu", "key": "󰢮 GPU        ", "keyColor": "cyan", "temp": true },
        { "type": "memory", "key": "󰑭 Memory     ", "keyColor": "cyan", "format": "{used} / {total} ({percentage})" },
        { "type": "swap", "key": "󰓡 Swap       ", "keyColor": "cyan", "format": "{used} / {total} ({percentage})" },
        { "type": "disk", "key": " Disk (/)   ", "keyColor": "cyan", "folders": ["/"] },
        { "type": "disk", "key": " Data       ", "keyColor": "cyan", "folders": ["/mnt/data"] },
        { "type": "battery", "key": "󰁹 Battery    ", "keyColor": "cyan" },

        {
          "type": "separator",
          "string": "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        },

        {
          "type": "colors",
          "symbol": "circle",
          "paddingLeft": 2
        }
      ]
    }
    '';


    # --- Shell & tools ---
    programs.btop = {
      enable = true;
      package = pkgs.btop.override { cudaSupport = true; };

      settings = {
        update_ms = 1000; # 1000ms: avoids saturating NVML/GSP during CUDA inference.
        use_gpu = true;
        show_gpu = true;
        gpu_proc_stats = true;
      };
    };

    programs.starship.enable = true;
    programs.starship.enableZshIntegration = true;
    programs.ranger.enable = true;

    # --- Zsh ---
    programs.zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
      oh-my-zsh = {
        enable = true;
        plugins = [ "git" "sudo" "rust" ];
      };
      shellAliases = {
        l = "eza -lh --icons=auto";
        ls = "eza -1 --icons=auto";
        rebuild = "/home/shwki/.local/bin/rebuild";
        cleargb = "nh clean all";
        fastfetch = "/home/shwki/.config/fastfetch/gif-ascii/fastfetch-gif.sh";
      };
    };

    # --- MangoHud ---

    programs.mangohud = {
      enable = true;
      settings = {
        legacy_layout = false;
        horizontal = false;
        table_columns = 3;
        font_size = lib.mkForce 24;
        background_alpha = lib.mkForce 0.5;
        round_corners = 10;

        # GPU
        gpu_stats = true;
        gpu_temp = true;
        gpu_core_clock = true;
        gpu_power = true;
        gpu_load_change = true;

        # CPU
        cpu_stats = true;
        cpu_temp = true;
        cpu_mhz = true;
        cpu_power = true;

        fps = true;
        frametime = true;
        frame_timing = true;
        fps_limit = "160,120,60";

        # Misc
        ram = true;
        vram = true;
        battery = true;
        engine_version = true;
      };
    };

    # --- Git ---

    programs.git = {
      enable = true;
      settings = {
        user = {
          name = "shwki";
          email = "131273340+shwk1@users.noreply.github.com";
        };
      };
    };

    # --- Config fixes ---
    xdg.configFile."mimeapps.list".force = true;

    # Stylix targets GNOME Shell with an autostart entry that runs on every KDE
    # login and makes xdg-desktop-portal-kde log an unsupported
    # "org.gnome.desktop.interface" namespace. The KDE activation stays.
    stylix.targets.gnome.enable = false;
  };
}
