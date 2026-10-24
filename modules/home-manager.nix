{ config, pkgs, inputs, lib, ... }:

{
  # ============================================================================
  # Packages for Niri and KDE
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
  # HOME MANAGER
  # ============================================================================
  home-manager.users.shwki = { config, pkgs, lib, ... }: {
    imports = [
      ./plasma.nix
      ./zen.nix
      inputs.hermes-agent.homeManagerModules.default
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
        supergfxctl-plasmoid
      ];

    home.sessionPath = [ "$HOME/.local/bin" "$HOME/.npm-global/bin" ];

    home.sessionVariables = {
      NIXOS_OZONE_WL = "1";
      MOZ_ENABLE_WAYLAND = "1";
      ELECTRON_OZONE_PLATFORM_HINT = "auto";
      TERMINAL = "kitty";
    };


    # === HERMES AGENT ===
    programs.hermes-agent = {
      enable = true;
      desktop.enable = true;
    };

    # === TERMINAL (Monochrome Cyberpunk / My Rice) ===
    programs.kitty = {
      enable = true;
      settings = {
        background = "#000000";
        foreground = "#ffffff";
        background_opacity = pkgs.lib.mkForce "0.85";
        background_blur = 20;
        dynamic_background_opacity = "yes";
        confirm_os_window_close = 0;
        font_family = "JetBrains Mono Nerd Font";
        font_size = 11;
        cursor_shape = "beam";
        cursor_blink_interval = "0.5";
        window_padding_width = 10;
        hide_window_decorations = "yes";
      };
    };

    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "x-scheme-handler/terminal" = [ "kitty.desktop" ];
        "text/x-shellscript" = [ "kitty.desktop" ];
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


    # === SHELL & TOOLS ===
    programs.btop = {
      enable = true;
      package = pkgs.btop.override { cudaSupport = true; };

      settings = {
        update_ms = 1000; # Subido de 100ms a 1000ms para no saturar NVML/GSP durante inferencia CUDA
        use_gpu = true;
        show_gpu = true;
        gpu_proc_stats = true;
      };
    };

    programs.starship.enable = true;
    programs.starship.enableZshIntegration = true;
    programs.ranger.enable = true;

    # === SHELL (Zsh) ===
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
        rebuild = "nh os switch /home/shwki/nixos-config";
        cleargb = "nh clean all";
        fastfetch = "/home/shwki/.config/fastfetch/gif-ascii/fastfetch-gif.sh";
      };
    };

    #=== MangoHud ===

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

        # Otros
        ram = true;
        vram = true;
        battery = true;
        engine_version = true;
      };
    };

    # === Git ===

    programs.git = {
      enable = true;
      settings = {
        user = {
          name = "shwki";
          email = "131273340+shwk1@users.noreply.github.com";
        };
      };
    };

    # === Config Fixes ===
    xdg.configFile."mimeapps.list".force = true;
  };
}
