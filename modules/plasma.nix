{ pkgs, lib, inputs, ... }:

{
  imports = [
    inputs.plasma-manager.homeModules.plasma-manager
  ];

  # ============================================================================
  # Plasmoid install and Panel Colorizer presets
  # ============================================================================
  # Direct link to the package folder (contains metadata.json).
  xdg.dataFile."plasma/plasmoids/luisbocanegra.panel.colorizer".source =
    "${inputs.plasma-panel-colorizer}/package";

  # Dotless alias kept for upstream naming compatibility.
  xdg.dataFile."plasma/plasmoids/luisbocanegra.panelcolorizer".source =
    "${inputs.plasma-panel-colorizer}/package";

  # Global config and presets for Panel Colorizer.
  xdg.configFile."panel-colorizer/settings.json".source = ./config/settings.json;
  xdg.configFile."panel-colorizer/presets/Main Setup/settings.json".source = ./config/presets/Main_Setup/settings.json;
  xdg.configFile."panel-colorizer/presets/Main Setup/preview.png".source = ./config/presets/Main_Setup/preview.png;
  xdg.configFile."panel-colorizer/presets/Main Blur/settings.json".source = ./config/presets/Main_Blur/settings.json;
  xdg.configFile."panel-colorizer/presets/Main Blur/preview.png".source = ./config/presets/Main_Blur/preview.png;

  # ============================================================================
  # KDE Plasma configuration
  # ============================================================================
  programs.plasma = {
    enable = true;

    workspace = {
      iconTheme = "Papirus-Dark";
      cursor = {
        theme = "Bibata-Modern-Ice";
        size = 24;
      };
    };

    kwin = {
      virtualDesktops = {
        rows = 1;
        number = 4;
      };
      nightLight.enable = false;
    };

    shortcuts = {
      services = {
        "kitty.desktop" = "Meta+Return";
      };
      kwin = {
        "Window Maximize" = "Meta+Up";
        "Window Minimize" = "Meta+Down";
        "Window Close" = "Meta+Q";
        "Walk Through Windows" = "Alt+Tab";
        "Switch to Desktop 1" = "Meta+1";
        "Switch to Desktop 2" = "Meta+2";
        "Switch to Desktop 3" = "Meta+3";
        "Switch to Desktop 4" = "Meta+4";
      };
    };

    # ==========================================================================
    # Two-panel layout (top + bottom)
    # ==========================================================================
    panels = [
      # ------------------------------------------------------------------------
      # 1. Top panel: status bar with pills and HUD sensors.
      # ------------------------------------------------------------------------
      {
        location = "top";
        alignment = "center";
        height = 36;
        floating = true;

        widgets = [
          # Style engine (exact ID Plasma indexes).
          "luisbocanegra.panel.colorizer"

          # Left island: Kickoff menu.
          {
            kickoff = {
              sortAlphabetically = true;
              icon = "nix-snowflake";
            };
          }

          # Circular resource sensors (HUD style).
          "org.kde.plasma.systemmonitor.cpu"
          "org.kde.plasma.systemmonitor.memory"
          "org.kde.plasma.systemmonitor.diskusage"
          "org.kde.plasma.systemmonitor.net"

          # Elastic central spacer: pushes the status cluster right.
          "org.kde.plasma.panelspacer"

          # Right island: system tray.
          {
            systemTray = {
              items = {
                shown = [
                  "org.kde.plasma.volume"
                  "org.kde.plasma.networkmanagement"
                  "org.kde.plasma.battery"
                  "org.kde.plasma.bluetooth"
                ];
              };
            };
          }

          # Divider.
          "org.kde.plasma.panelspacer"

          # Weather and two-line clock.
          "org.kde.plasma.weather"
          {
            digitalClock = {
              calendar.firstDayOfWeek = "monday";
              time.format = "12h";
              date = {
                enable = true;
                position = "belowTime";
                format = "isoDate";
              };
            };
          }

          # Divider.
          "org.kde.plasma.panelspacer"

          # Trash.
          "org.kde.plasma.trash"
        ];
      }

      # ------------------------------------------------------------------------
      # 2. Bottom panel: floating centered dock.
      # ------------------------------------------------------------------------
      {
        location = "bottom";
        alignment = "center";
        height = 50;
        floating = true;
        hiding = "dodgewindows";

        widgets = [
          # Dock-style task bar.
          {
            iconTasks = {
              launchers = [
                "applications:kitty.desktop"
                "applications:zen-beta.desktop"
                "applications:org.kde.dolphin.desktop"
                "applications:steam.desktop"
                "applications:heroic.desktop"
              ];
            };
          }
        ];
      }
    ];

    # ==========================================================================
    # KWin: latency and blur
    # ==========================================================================
    configFile = {
      "kdeglobals"."KDE"."SingleClick" = false;
      "kwinrc"."Compositing"."LatencyPolicy" = "Low";

      # Monochrome frosted blur (My Rice style).
      "kwinrc"."Plugins"."blurEnabled" = true;
      "kwinrc"."Plugins"."forceblurEnabled" = true;
      "kwinrc"."Effect-forceblur"."blurMatching" = true;
      "kwinrc"."Effect-forceblur"."blurStrength" = 4;
      "kwinrc"."Effect-forceblur"."noiseStrength" = 5;
      "kwinrc"."Effect-forceblur"."brightness" = 25;
      "kwinrc"."Effect-forceblur"."saturation" = 0;
      "kwinrc"."Effect-forceblur"."contrast" = 105;
      "kwinrc"."Effect-forceblur"."classes" = "zen-beta,zen,kitty,konsole";
    };
  };
}
