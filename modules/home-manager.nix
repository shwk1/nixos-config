{ config, pkgs, inputs, lib, ... }:

{
  # ============================================================================
  # System packages (fonts, audio)
  # ============================================================================
  environment.systemPackages = with pkgs; [
    pavucontrol
    jetbrains-mono
    nerd-fonts.jetbrains-mono
    nerd-fonts.departure-mono
    font-awesome
    noto-fonts-color-emoji
    fira-code
  ];

  # ============================================================================
  # Home Manager
  # ============================================================================
  home-manager.users.shwki = { config, pkgs, lib, ... }: {
    imports = [
      inputs.hermes-agent.homeManagerModules.default
      ./plasma.nix
      ./plasma-win98.nix
      ./niri-home.nix
      ./zen.nix
    ];
    home.stateVersion = "25.11";
    home.packages = with pkgs;
      [
        eza
        bibata-cursors
        nordzy-icon-theme
        nordzy-cursor-theme
      ]
      ++ [ inputs.koudai.packages.${pkgs.stdenv.hostPlatform.system}.default ];

    home.sessionPath = [ "$HOME/.local/bin" "$HOME/.npm-global/bin" ];

    home.sessionVariables = {
      NIXOS_OZONE_WL = "1";
      MOZ_ENABLE_WAYLAND = "1";
      ELECTRON_OZONE_PLATFORM_HINT = "auto";
      TERMINAL = "kitty";
    };

    # --- Koudai ---
    # Sustituye la unit a mano de ~/.config/systemd/user/koudai.service y el
    # binario suelto de ~/.local/bin: ahora el paquete viene del input `koudai`.
    # El primer switch moverá esa unit a *.backup (backupFileExtension).
    systemd.user.services.koudai = {
      Unit = {
        Description = "Koudai — mobile <-> Linux companion server";
        After = [ "network-online.target" "graphical-session.target" ];
        Wants = [ "network-online.target" ];
      };
      Service = {
        ExecStart = "${inputs.koudai.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/koudai";
        # Optional secrets (DEEPSEEK_API_KEY for [quotas]); kept out of the
        # Nix store and the repo. The leading "-" makes a missing file fine.
        EnvironmentFile = "-%h/.config/koudai/secrets.env";
        Restart = "on-failure";
        RestartSec = 3;
        NoNewPrivileges = true;
        PrivateTmp = true;
      };
      Install.WantedBy = [ "default.target" ];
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
          # libnotify is not installed anywhere else, and a failed send must not
          # write the stamp: that would swallow the warning for good.
          ${pkgs.libnotify}/bin/notify-send -u critical -a "vmcore" "Cuelgue capturado" "$msg" || exit 1
          printf '%s' "$mtime" > "$stamp"
        ''}";
      };
      # default.target is reached before the desktop's notification daemon.
      Install.WantedBy = [ "graphical-session.target" ];
    };


    # --- Terminal (Windows 98 MS-DOS Prompt — authentic 16-color VGA palette) ---
    programs.kitty = {
      enable = true;
      settings = {
        background_blur = 0;
        dynamic_background_opacity = "no";
        confirm_os_window_close = 0;
        font_family = "DepartureMono Nerd Font";
        cursor_shape = "block";
        cursor_blink_interval = "0.5";
        window_padding_width = 6;
        # hide_window_decorations stays unset (default `no`): keeps the Klassy Win98 titlebar.
      };
      # Override Stylix light base16 so Kitty renders as an authentic Win98 MS-DOS Prompt.
      extraConfig = lib.mkAfter ''
        background #000000
        foreground #c0c0c0
        cursor #c0c0c0
        cursor_text_color #000000
        selection_background #c0c0c0
        selection_foreground #000000

        # Classic 16-color VGA / MS-DOS palette
        color0  #000000
        color1  #aa0000
        color2  #00aa00
        color3  #aa5500
        color4  #0000aa
        color5  #aa00aa
        color6  #00aaaa
        color7  #c0c0c0
        color8  #555555
        color9  #ff5555
        color10 #55ff55
        color11 #ffff55
        color12 #5555ff
        color13 #ff55ff
        color14 #55ffff
        color15 #ffffff
      '';
    };

    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "x-scheme-handler/terminal" = [ "kitty.desktop" ];
        "text/x-shellscript" = [ "kitty.desktop" ];

        # Archives (PeaZip)
        "application/zip" = [ "peazip.desktop" ];
        "application/x-7z-compressed" = [ "peazip.desktop" ];
        "application/vnd.rar" = [ "peazip.desktop" ];
        "application/x-rar" = [ "peazip.desktop" ];
        "application/x-tar" = [ "peazip.desktop" ];
        "application/gzip" = [ "peazip.desktop" ];
        "application/x-bzip2" = [ "peazip.desktop" ];
        "application/x-xz" = [ "peazip.desktop" ];
        "application/zstd" = [ "peazip.desktop" ];
        "application/x-compressed-tar" = [ "peazip.desktop" ];
        "application/x-bzip2-compressed-tar" = [ "peazip.desktop" ];
        "application/x-xz-compressed-tar" = [ "peazip.desktop" ];
        "application/x-zstd-compressed-tar" = [ "peazip.desktop" ];

        # Plain text & configs (NotepadNext; mkForce overrides zen-browser's setAsDefaultBrowser)
        "text/plain" = lib.mkForce [ "NotepadNext.desktop" ];
        "application/json" = lib.mkForce [ "NotepadNext.desktop" ];
        "text/markdown" = [ "NotepadNext.desktop" ];
        "text/x-log" = [ "NotepadNext.desktop" ];
        "text/csv" = [ "NotepadNext.desktop" ];
        "application/x-yaml" = [ "NotepadNext.desktop" ];
        "application/toml" = [ "NotepadNext.desktop" ];
        "application/xml" = [ "NotepadNext.desktop" ];

        # PDF (Sioyek)
        "application/pdf" = [ "sioyek.desktop" ];

        # Images (qView)
        "image/png" = [ "com.interversehq.qView.desktop" ];
        "image/jpeg" = [ "com.interversehq.qView.desktop" ];
        "image/webp" = [ "com.interversehq.qView.desktop" ];
        "image/gif" = [ "com.interversehq.qView.desktop" ];
        "image/bmp" = [ "com.interversehq.qView.desktop" ];
        "image/tiff" = [ "com.interversehq.qView.desktop" ];
        "image/avif" = [ "com.interversehq.qView.desktop" ];
        "image/svg+xml" = [ "com.interversehq.qView.desktop" ];

        # Video (Haruna)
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


    # Orca links its CLI as ~/.local/bin/orca-ide, which shadows the GUI binary of the
    # same name in PATH, so the launcher needs an absolute Exec.
    xdg.dataFile."applications/orca-ide.desktop".source =
      let
        orca = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.orca;
      in
      pkgs.runCommand "orca-ide.desktop" { } ''
        substitute ${orca}/share/applications/orca-ide.desktop $out \
          --replace-fail "Exec=orca-ide" "Exec=${orca}/bin/orca-ide"
      '';

    xdg.configFile."xdg-terminals.list".text = ''
      kitty.desktop
    '';


    xdg.configFile."fastfetch/config.jsonc".text = ''
    {
      "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",

      "logo": {
        "type": "builtin",
        "source": "nixos",
        "color": {
          "1": "38;2;16;132;208",
          "2": "38;2;0;168;168"
        },
        "padding": {
          "top": 1,
          "left": 2,
          "right": 4
        }
      },
      "display": {
        "separator": " │ ",
        "color": {
          "separator": "38;2;128;128;128"
        }
      },

      "modules": [
        {
          "type": "title",
          "format": "{user-name-colored}{at-symbol-colored}{host-name-colored}  \u001b[48;2;0;0;128;38;2;255;255;255;1m NixOS 98 \u001b[0m",
          "color": {
            "user": "bright_white",
            "at": "38;2;128;128;128",
            "host": "38;2;16;132;208"
          }
        },
        {
          "type": "custom",
          "format": "\u001b[38;2;128;128;128m────────────────────────────────────────────────\u001b[0m"
        },

        { "type": "os",       "key": "OS      ", "keyColor": "38;2;16;132;208" },
        { "type": "host",     "key": "Host    ", "keyColor": "38;2;16;132;208" },
        { "type": "kernel",   "key": "Kernel  ", "keyColor": "38;2;16;132;208" },
        { "type": "uptime",   "key": "Uptime  ", "keyColor": "38;2;16;132;208" },
        { "type": "packages", "key": "Packages", "keyColor": "38;2;16;132;208" },

        "break",

        { "type": "de",       "key": "Desktop ", "keyColor": "38;2;0;168;168" },
        { "type": "wm",       "key": "WM      ", "keyColor": "38;2;0;168;168" },
        { "type": "theme",    "key": "Theme   ", "keyColor": "38;2;0;168;168" },
        { "type": "icons",    "key": "Icons   ", "keyColor": "38;2;0;168;168" },
        { "type": "terminal", "key": "Terminal", "keyColor": "38;2;0;168;168" },
        { "type": "shell",    "key": "Shell   ", "keyColor": "38;2;0;168;168" },
        { "type": "display",  "key": "Display ", "keyColor": "38;2;0;168;168" },

        "break",

        { "type": "cpu",      "key": "CPU     ", "keyColor": "38;2;192;192;192", "temp": true },
        { "type": "gpu",      "key": "GPU     ", "keyColor": "38;2;192;192;192", "temp": true },
        { "type": "memory",   "key": "Memory  ", "keyColor": "38;2;192;192;192", "format": "{used} / {total} ({percentage})" },
        { "type": "disk",     "key": "Disk Nix", "keyColor": "38;2;192;192;192", "folders": ["/nix"] },
        { "type": "disk",     "key": "Data    ", "keyColor": "38;2;192;192;192", "folders": ["/mnt/data"] },
        { "type": "battery",  "key": "Battery ", "keyColor": "38;2;192;192;192" },

        {
          "type": "custom",
          "format": "\u001b[38;2;128;128;128m────────────────────────────────────────────────\u001b[0m"
        },

        {
          "type": "colors",
          "symbol": "block",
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

    programs.starship = {
      enable = true;
      enableZshIntegration = true;
      settings = {
        add_newline = false;
        format = "$directory$git_branch$git_status$cmd_duration$character";
        directory = {
          style = "bold #ffffff";
          truncation_length = 3;
          truncation_symbol = ".../";
        };
        git_branch = {
          symbol = "git:";
          style = "bold #55ffff";
          format = "[$symbol$branch]($style) ";
        };
        git_status = {
          style = "bold #ffff55";
          format = "([$all_status$ahead_behind]($style) )";
        };
        cmd_duration = {
          min_time = 2000;
          style = "#808080";
          format = "[$duration]($style) ";
        };
        character = {
          success_symbol = "[>](bold #55ff55) ";
          error_symbol = "[>](bold #ff5555) ";
        };
      };
    };
    programs.ranger.enable = true;
    programs.yazi = {
      enable = true;
      enableZshIntegration = true;
      shellWrapperName = "yy";
      settings = {
        mgr = {
          show_hidden = false;
          sort_by = "natural";
          sort_dir_first = true;
          linemode = "size";
        };
      };
    };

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
        background_alpha = lib.mkForce 0.85;
        round_corners = 0;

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

    programs.gh = {
      enable = true;
      gitCredentialHelper.enable = true;
    };

    # --- Hermes Agent ---
    # Upstream's flake stamps "0.0.0", which fails plugin gates (mcp-serve needs >=0.22.0).
    # shortcut: pinned to the last tag the locked rev descends from; bump on flake update.
    services.hermes-agent.package =
      inputs.hermes-agent.packages.${pkgs.stdenv.hostPlatform.system}.default.override { version = "0.23.6"; };
    programs.hermes-agent = {
      enable = true;
      desktop.enable = true;
    };

    # --- Config fixes ---
    xdg.configFile."mimeapps.list".force = true;

    # Stylix targets GNOME Shell with an autostart entry that runs on every KDE
    # login and makes xdg-desktop-portal-kde log an unsupported
    # "org.gnome.desktop.interface" namespace. The KDE activation stays.
    stylix.targets.gnome.enable = false;
  };
}
