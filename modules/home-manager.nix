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
    imports = [./plasma.nix ];
    home.stateVersion = "25.11";
    home.packages = with pkgs; [
      eza
      kdePackages.qtstyleplugin-kvantum
      libsForQt5.qtstyleplugin-kvantum
      supergfxctl-plasmoid
    ];

    home.sessionVariables = {
      NIXOS_OZONE_WL = "1";
      MOZ_ENABLE_WAYLAND = "1";
      ELECTRON_OZONE_PLATFORM_HINT = "auto";
      TERMINAL = "kitty";
    };


    # === TERMINAL  ===
    programs.kitty = {
      enable = true;
      settings = {
        background_opacity = pkgs.lib.mkForce "0.85";
        dynamic_background_opacity = "yes";
        confirm_os_window_close = 0;
        font_family = "JetBrains Mono Nerd Font";
        font_size = 11;
        include = "~/.cache/wal/colors-kitty.conf";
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
        "source": "nixos",
        "padding": {
          "right": 4
        }
      },
      "display": {
        "separator": "  ",
        "key": {
          "width": 12
        }
      },

      "modules": [
        "title",

        {
          "type": "separator",
          "string": "────────────────────────────────────────────────────────────"
        },

        {
          "type": "os",
          "key": "󰣇 OS",
          "keyColor": "cyan"
        },
        {
          "type": "kernel",
          "key": " Kernel",
          "keyColor": "cyan"
        },
        {
          "type": "wm",
          "key": "󰖯 WM",
          "keyColor": "cyan"
        },
        {
          "type": "de",
          "key": "󰧨 DE",
          "keyColor": "cyan"
        },
        {
          "type": "terminal",
          "key": " Term",
          "keyColor": "cyan"
        },

        {
          "type": "separator",
          "string": "────────────────────────────────────────────────────────────"
        },

        {
          "type": "cpu",
          "key": "󰍛 CPU",
          "keyColor": "cyan"
        },
        {
          "type": "gpu",
          "key": "󰍛 GPU",
          "keyColor": "cyan"
        },

        {
          "type": "temperature",
          "key": " CPU Temp",
          "sensor": "cpu",
          "keyColor": "cyan"
        },
        {
          "type": "temperature",
          "key": "󰍛 GPU Temp",
          "sensor": "gpu",
          "keyColor": "cyan"
        },

        {
          "type": "memory",
          "key": "󰑭 RAM",
          "keyColor": "cyan",
          "format": "{used} / {total} ({percentage})"
        },

        {
          "type": "disk",
          "key": " Disk",
          "keyColor": "cyan",
          "folders": [ "/" ],
          "bar": {
            "width": 12
          }
        },

        {
          "type": "separator",
          "string": "────────────────────────────────────────────────────────────"
        },

        {
          "type": "battery",
          "key": "󰁹 Battery",
          "keyColor": "cyan"
        },
        {
          "type": "uptime",
          "key": "󰅐 Uptime",
          "keyColor": "cyan"
        },
        {
          "type": "packages",
          "key": "󰏖 Pkgs",
          "keyColor": "cyan"
        },
        {
          "type": "shell",
          "key": " Shell",
          "keyColor": "cyan"
        },
        {
          "type": "display",
          "key": "󰍹 Display",
          "keyColor": "cyan"
        }
      ]
    }

    '';


    # === SHELL & TOOLS ===
    programs.btop = {
      enable = true;
      package = pkgs.btop.override { cudaSupport = true; };

      settings = {
        update_ms = 100;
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



    # === Cursor ===
    xdg.configFile."mimeapps.list".force = true;

    home.pointerCursor = {
      enable = true;
      name = "Adwaita";
      package = pkgs.adwaita-icon-theme;
      size = 24;
      gtk.enable = true;
    };
  };
}
