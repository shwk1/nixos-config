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

    # --- Shutter wallpaper slideshow (headless, drives Tsui) ---
    # shortcut: Shutter is not packaged in Nix (like tsui above); runs the repo launcher
    # (nix develop + uv). Migrate to a flake package/input once Shutter has one.
    # `shutter cycle` idles while $XDG_RUNTIME_DIR/tsui.sock is absent (Plasma sessions).
    systemd.user.services.shutter-cycle = {
      Unit = {
        Description = "Shutter wallpaper slideshow for Tsui";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "/home/shwki/Documents/Proyectos/Shutter/shutter.sh cycle";
        Restart = "on-failure";
        RestartSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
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


    # --- Terminal (NeXT: dark ink on light grey paper) ---
    programs.kitty = {
      enable = true;
      # mkForce: Stylix would set its monospace font here.
      font = lib.mkForce {
        package = pkgs.nerd-fonts.iosevka-term;
        name = "IosevkaTerm Nerd Font";
        size = 12.5;
      };
      settings = {
        background_blur = 0;
        dynamic_background_opacity = "no";
        confirm_os_window_close = 0;
        # On "auto" Kitty picks SemiBold for bold text.
        bold_font = "postscript_name=IosevkaTermNF-Bold";
        bold_italic_font = "postscript_name=IosevkaTermNF-BoldItalic";
        cursor_shape = "block";
        cursor_blink_interval = "0.5";
        window_padding_width = 6;
      };
      # Override the Stylix palette; all but color15 (white, for dark badges) are at least 4.5:1 on the background.
      extraConfig = lib.mkAfter ''
        # ss15: letters like IBM Plex Mono; zero: slashed 0, where ss15 has a dotted one. Kitty needs one line per face, by PostScript name.
        font_features IosevkaTermNF +ss15 +zero
        font_features IosevkaTermNF-Bold +ss15 +zero
        font_features IosevkaTermNF-Italic +ss15 +zero
        font_features IosevkaTermNF-BoldItalic +ss15 +zero

        background #dfdfdf
        foreground #000000
        cursor #000000
        cursor_text_color #dfdfdf
        selection_background #525252
        selection_foreground #ffffff

        # High-contrast 16-color palette tuned for #dfdfdf
        color0  #000000
        color1  #8c1d18
        color2  #1b5e20
        color3  #6e4b00
        color4  #26426e
        color5  #5e2a6e
        color6  #145a63
        color7  #4a4a4a
        color8  #525252
        color9  #a32620
        color10 #226b2a
        color11 #7a5200
        color12 #2d518a
        color13 #733487
        color14 #186973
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
          "1": "38;2;82;82;82",
          "2": "38;2;38;66;110",
          "3": "38;2;82;82;82",
          "4": "38;2;38;66;110",
          "5": "38;2;82;82;82",
          "6": "38;2;38;66;110"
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
          "separator": "38;2;82;82;82"
        }
      },

      "modules": [
        {
          "type": "title",
          "format": "{user-name-colored}{at-symbol-colored}{host-name-colored}  \u001b[48;2;0;0;0;38;2;255;255;255;1m Shikiri \u001b[0m",
          "color": {
            "user": "38;2;0;0;0",
            "at": "38;2;82;82;82",
            "host": "38;2;38;66;110"
          }
        },
        {
          "type": "custom",
          "format": "\u001b[38;2;82;82;82m────────────────────────────────────────────────\u001b[0m"
        },

        { "type": "os",       "key": "OS      ", "keyColor": "38;2;0;0;0" },
        { "type": "host",     "key": "Host    ", "keyColor": "38;2;0;0;0" },
        { "type": "kernel",   "key": "Kernel  ", "keyColor": "38;2;0;0;0" },
        { "type": "uptime",   "key": "Uptime  ", "keyColor": "38;2;0;0;0" },
        { "type": "packages", "key": "Packages", "keyColor": "38;2;0;0;0" },

        "break",

        { "type": "de",       "key": "Desktop ", "keyColor": "38;2;38;66;110" },
        { "type": "wm",       "key": "WM      ", "keyColor": "38;2;38;66;110" },
        { "type": "theme",    "key": "Theme   ", "keyColor": "38;2;38;66;110" },
        { "type": "icons",    "key": "Icons   ", "keyColor": "38;2;38;66;110" },
        { "type": "terminal", "key": "Terminal", "keyColor": "38;2;38;66;110" },
        { "type": "shell",    "key": "Shell   ", "keyColor": "38;2;38;66;110" },
        { "type": "display",  "key": "Display ", "keyColor": "38;2;38;66;110" },

        "break",

        { "type": "cpu",      "key": "CPU     ", "keyColor": "38;2;74;74;74", "temp": true },
        { "type": "gpu",      "key": "GPU     ", "keyColor": "38;2;74;74;74", "temp": true },
        { "type": "memory",   "key": "Memory  ", "keyColor": "38;2;74;74;74", "format": "{used} / {total} ({percentage})" },
        { "type": "disk",     "key": "Disk Nix", "keyColor": "38;2;74;74;74", "folders": ["/nix"] },
        { "type": "disk",     "key": "Data    ", "keyColor": "38;2;74;74;74", "folders": ["/mnt/data"] },
        { "type": "battery",  "key": "Battery ", "keyColor": "38;2;74;74;74" },

        {
          "type": "custom",
          "format": "\u001b[38;2;82;82;82m────────────────────────────────────────────────\u001b[0m"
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
      package = pkgs.btop-cuda;

      settings = {
        update_ms = 1000; # 1000ms: avoids saturating NVML/GSP during CUDA inference.
        shown_boxes = "cpu mem net proc gpu0";
        show_gpu_info = "Auto";
        shown_gpus = "nvidia";
      };
    };

    programs.starship = {
      enable = true;
      enableZshIntegration = true;
      settings = {
        add_newline = false;
        format = "$directory$git_branch$git_status$cmd_duration$character";
        directory = {
          style = "bold #000000";
          truncation_length = 3;
          truncation_symbol = ".../";
        };
        git_branch = {
          symbol = "git:";
          style = "bold #145a63";
          format = "[$symbol$branch]($style) ";
        };
        git_status = {
          style = "bold #6e4b00";
          format = "([$all_status$ahead_behind]($style) )";
        };
        cmd_duration = {
          min_time = 2000;
          style = "#525252";
          format = "[$duration]($style) ";
        };
        character = {
          success_symbol = "[>](bold #1b5e20) ";
          error_symbol = "[>](bold #8c1d18) ";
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

    # --- Labwc (parallel session for Tsui validation) ---
    xdg.configFile."labwc/environment".text = ''
      XKB_DEFAULT_LAYOUT=us
      XKB_DEFAULT_VARIANT=altgr-intl
      XCURSOR_THEME=Vanilla-DMZ
      XCURSOR_SIZE=24
    '';

    # Window Maker / NeXTSTEP window decorations matching Tsui and Dolphin.
    xdg.configFile."labwc/themerc".text = ''
      border.width: 1
      padding.height: 3
      window.titlebar.padding.width: 6
      window.titlebar.padding.height: 2
      window.label.text.justify: center

      window.active.border.color: #000000
      window.inactive.border.color: #000000

      window.active.title.bg: flat solid
      window.active.title.bg.color: #525252
      window.active.label.text.color: #ffffff
      window.active.button.unpressed.image.color: #ffffff

      window.inactive.title.bg: flat solid
      window.inactive.title.bg.color: #aeaaae
      window.inactive.label.text.color: #000000
      window.inactive.button.unpressed.image.color: #000000

      menu.border.width: 1
      menu.border.color: #000000
      menu.title.bg.color: #525252
      menu.title.text.color: #ffffff
      menu.title.text.justify: left
      menu.items.bg.color: #aeaaae
      menu.items.text.color: #000000
      menu.items.active.bg.color: #ffffff
      menu.items.active.text.color: #000000
      menu.separator.color: #000000
      menu.separator.width: 1
      menu.separator.padding.height: 0
    '';

    # Window Maker style desktop right-click root menu.
    xdg.configFile."labwc/menu.xml".text = let
      tsuiSend = cmd: "python3 -c 'import os,socket;s=socket.socket(socket.AF_UNIX);s.connect(os.path.join(os.environ.get(&quot;XDG_RUNTIME_DIR&quot;,f&quot;/run/user/{os.getuid()}&quot;),&quot;tsui.sock&quot;));s.sendall(b&quot;${cmd}\\n&quot;)'";
    in ''
      <?xml version="1.0" encoding="UTF-8"?>
      <openbox_menu>
        <menu id="root-menu" label="Window Maker">
          <separator label="Window Maker" />
          <menu id="apps-menu" label="Applications">
            <separator label="Applications" />
            <item label="Terminal (kitty)"><action name="Execute" command="kitty" /></item>
            <item label="Browser (Zen)"><action name="Execute" command="zen-beta" /></item>
            <item label="Files (Dolphin)"><action name="Execute" command="dolphin" /></item>
            <item label="Helm (M5)"><action name="Execute" command="kitty --class cupula-central --title Helm -o hide_window_decorations=yes -o background=#191724 -o background_opacity=0.80 -o background_blur=1 -o window_padding_width=0 -o remember_window_size=no -o initial_window_width=132c -o initial_window_height=38c /home/shwki/.local/bin/cup" /></item>
            <item label="Wallpapers (kabe98)"><action name="Execute" command="kabe98" /></item>
            <item label="Slideshow (Shutter)"><action name="Execute" command="shutter" /></item>
          </menu>
          <item label="Run..."><action name="Execute" command="${tsuiSend "menu"}" /></item>
          <menu id="ws-menu" label="Workspaces">
            <separator label="Workspaces" />
            <item label="main    W+1"><action name="GoToDesktop" to="1" /></item>
            <item label="term    W+2"><action name="GoToDesktop" to="2" /></item>
            <item label="music   W+3"><action name="GoToDesktop" to="3" /></item>
            <item label="misc    W+4"><action name="GoToDesktop" to="4" /></item>
          </menu>
          <item label="Screenshot Region"><action name="Execute" command="${tsuiSend "screenshot region"}" /></item>
          <item label="Lock Screen"><action name="Execute" command="pkill -USR1 -x tsui" /></item>
          <item label="Reconfigure"><action name="Reconfigure" /></item>
          <item label="Exit"><action name="Exit" /></item>
        </menu>
      </openbox_menu>
    '';

    # Window Maker / NeXTSTEP color scheme for Dolphin and Qt6/KDE apps.
    xdg.dataFile."color-schemes/WindowMaker.colors".text = ''
      [General]
      ColorScheme=WindowMaker
      Name=Window Maker

      [Colors:View]
      BackgroundNormal=181,178,181
      BackgroundAlternate=174,170,174
      ForegroundNormal=0,0,0
      ForegroundInactive=74,74,74
      ForegroundLink=30,60,140
      ForegroundVisited=90,40,90
      DecorationFocus=82,82,82
      DecorationHover=82,82,82

      [Colors:Window]
      BackgroundNormal=174,170,174
      BackgroundAlternate=154,150,154
      ForegroundNormal=0,0,0
      ForegroundInactive=74,74,74
      DecorationFocus=82,82,82
      DecorationHover=82,82,82

      [Colors:Button]
      BackgroundNormal=174,170,174
      BackgroundAlternate=154,150,154
      ForegroundNormal=0,0,0
      ForegroundInactive=74,74,74
      DecorationFocus=82,82,82
      DecorationHover=82,82,82

      [Colors:Selection]
      BackgroundNormal=255,255,255
      BackgroundAlternate=255,255,255
      ForegroundNormal=0,0,0
      ForegroundInactive=74,74,74

      [Colors:Header]
      BackgroundNormal=82,82,82
      BackgroundAlternate=96,96,96
      ForegroundNormal=255,255,255
      ForegroundInactive=210,210,210

      [Colors:Tooltip]
      BackgroundNormal=255,255,255
      BackgroundAlternate=223,223,223
      ForegroundNormal=0,0,0
      ForegroundInactive=74,74,74

      [WM]
      activeBackground=82,82,82
      activeForeground=255,255,255
      inactiveBackground=174,170,174
      inactiveForeground=0,0,0
    '';

    xdg.configFile."labwc/autostart" = {
      executable = true;
      text = ''
        dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP BROWSER >/dev/null 2>&1
        systemctl --user start labwc-session.target >/dev/null 2>&1 &
        wlr-randr --output eDP-1 --mode 1920x1200@165.004 --pos 0,0 --output HDMI-A-1 --mode 2560x1440@90.002998 --pos 1920,0 >/dev/null 2>&1 &
        wl-paste --type text --watch cliphist store >/dev/null 2>&1 &
        /run/current-system/sw/libexec/polkit-kde-authentication-agent-1 >/dev/null 2>&1 &
      '';
    };

    xdg.configFile."labwc/rc.xml".text = let
      tsuiSend = cmd: "python3 -c 'import os,socket;s=socket.socket(socket.AF_UNIX);s.connect(os.path.join(os.environ.get(&quot;XDG_RUNTIME_DIR&quot;,f&quot;/run/user/{os.getuid()}&quot;),&quot;tsui.sock&quot;));s.sendall(b&quot;${cmd}\\n&quot;)'";
    in ''
      <?xml version="1.0"?>
      <labwc_config>
        <theme>
          <dropShadows>no</dropShadows>
          <font place="ActiveWindow">
            <name>Liberation Mono</name>
            <size>9</size>
          </font>
          <font place="InactiveWindow">
            <name>Liberation Mono</name>
            <size>9</size>
          </font>
          <font place="MenuHeader">
            <name>Liberation Mono</name>
            <size>9</size>
          </font>
          <font place="MenuItem">
            <name>Liberation Mono</name>
            <size>9</size>
          </font>
        </theme>
        <desktops>
          <number>4</number>
        </desktops>
        <tablet mapToOutput="HDMI-A-1" />
        <libinput>
          <device category="default">
            <accelProfile>flat</accelProfile>
          </device>
        </libinput>
        <mouse>
          <default />
          <context name="Desktop">
            <mousebind button="Right" action="Press">
              <action name="ShowMenu" menu="root-menu" />
            </mousebind>
            <mousebind button="Middle" action="Press">
              <action name="ShowMenu" menu="client-list-combined-menu" />
            </mousebind>
          </context>
        </mouse>
        <keyboard>
          <default />
          <keybind key="Super_L">
            <action name="Execute" command="${tsuiSend "menu"}" />
          </keybind>
          <keybind key="W-space">
            <action name="Execute" command="${tsuiSend "menu"}" />
          </keybind>
          <keybind key="W-Return">
            <action name="Execute" command="kitty" />
          </keybind>
          <keybind key="W-S-q">
            <action name="Exit" />
          </keybind>
          <keybind key="A-Tab">
            <action name="Execute" command="pkill -USR2 -x tsui" />
          </keybind>
          <keybind key="W-l">
            <action name="Execute" command="pkill -USR1 -x tsui" />
          </keybind>
          <keybind key="Print">
            <action name="Execute" command="${tsuiSend "screenshot region"}" />
          </keybind>
          <keybind key="S-Print">
            <action name="Execute" command="${tsuiSend "screenshot full"}" />
          </keybind>
          <keybind key="XF86AudioRaiseVolume">
            <action name="Execute" command="${tsuiSend "volume up"}" />
          </keybind>
          <keybind key="XF86AudioLowerVolume">
            <action name="Execute" command="${tsuiSend "volume down"}" />
          </keybind>
          <keybind key="XF86AudioMute">
            <action name="Execute" command="${tsuiSend "volume mute"}" />
          </keybind>
          <keybind key="XF86MonBrightnessUp">
            <action name="Execute" command="${tsuiSend "brightness up"}" />
          </keybind>
          <keybind key="XF86MonBrightnessDown">
            <action name="Execute" command="${tsuiSend "brightness down"}" />
          </keybind>
          <keybind key="XF86AudioPlay">
            <action name="Execute" command="playerctl play-pause" />
          </keybind>
          <keybind key="XF86AudioNext">
            <action name="Execute" command="playerctl next" />
          </keybind>
          <keybind key="XF86AudioPrev">
            <action name="Execute" command="playerctl previous" />
          </keybind>
          <keybind key="XF86Launch1">
            <action name="Execute" command="sh -c 'pkill -f &quot;[k]itty --class cupula-central&quot; || exec kitty --class cupula-central --title Helm -o hide_window_decorations=yes -o background=#191724 -o background_opacity=0.80 -o background_blur=1 -o window_padding_width=0 -o remember_window_size=no -o initial_window_width=132c -o initial_window_height=38c /home/shwki/.local/bin/cup'" />
          </keybind>
          <keybind key="W-Left">
            <action name="SnapToEdge" direction="left" />
          </keybind>
          <keybind key="W-Right">
            <action name="SnapToEdge" direction="right" />
          </keybind>
          <keybind key="W-Up">
            <action name="ToggleMaximize" />
          </keybind>
          <keybind key="W-Down">
            <action name="Iconify" />
          </keybind>
          <keybind key="W-1">
            <action name="GoToDesktop" to="1" />
          </keybind>
          <keybind key="W-2">
            <action name="GoToDesktop" to="2" />
          </keybind>
          <keybind key="W-3">
            <action name="GoToDesktop" to="3" />
          </keybind>
          <keybind key="W-4">
            <action name="GoToDesktop" to="4" />
          </keybind>
          <keybind key="C-A-Left">
            <action name="GoToDesktop" to="left" wrap="yes" />
          </keybind>
          <keybind key="C-A-Right">
            <action name="GoToDesktop" to="right" wrap="yes" />
          </keybind>
        </keyboard>
      </labwc_config>
    '';

    # --- Config fixes ---
    xdg.configFile."mimeapps.list".force = true;

    # Stylix targets GNOME Shell with an autostart entry that runs on every KDE
    # login and makes xdg-desktop-portal-kde log an unsupported
    # "org.gnome.desktop.interface" namespace. The KDE activation stays.
    stylix.targets.gnome.enable = false;
  };
}
