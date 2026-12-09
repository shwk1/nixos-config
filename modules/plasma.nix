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
      theme = "breeze-dark";
      iconTheme = "Papirus-Dark";
      widgetStyle = "klassy";
      windowDecorations = {
        library = "org.kde.klassy";
        theme = "Klassy";
      };
      wallpaper = ./wallpapers/subahibi-piano.png;
      splashScreen = {
        engine = "none";
        theme = "None";
      };
      cursor = {
        theme = "Bibata-Modern-Ice";
        size = 24;
      };
    };

    kscreenlocker = {
      appearance = {
        wallpaper = ./wallpapers/subahibi-piano-standing.png;
        alwaysShowClock = true;
        showMediaControls = true;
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
        "Window Quick Tile Left" = "Meta+Left";
        "Window Quick Tile Right" = "Meta+Right";
        "Window Close" = "Meta+Q";
        "Overview" = "Meta+Tab";
        "Walk Through Windows" = "Alt+Tab";
        "Switch to Desktop 1" = "Meta+1";
        "Switch to Desktop 2" = "Meta+2";
        "Switch to Desktop 3" = "Meta+3";
        "Switch to Desktop 4" = "Meta+4";
      };
    };

    # ==========================================================================
    # Two-panel layout (full-width macOS-style top bar + floating bottom dock)
    # ==========================================================================
    panels = [
      # ------------------------------------------------------------------------
      # 1. Top panel: slim full-width smoked-glass bar.
      # ------------------------------------------------------------------------
      {
        location = "top";
        alignment = "center";
        height = 30;
        floating = false;
        lengthMode = "fill";

        widgets = [
          # Style engine: hidden icon, full-width smoked-glass bar with 1px hairline.
          {
            name = "luisbocanegra.panel.colorizer";
            config.General = {
              isEnabled = true;
              hideWidget = true;
              globalSettings = builtins.readFile ./config/topbar-global.json;
            };
          }

          # Left island: Nix launcher + clean numeric virtual desktop indicator.
          {
            kickoff = {
              sortAlphabetically = true;
              icon = "nix-snowflake";
            };
          }
          {
            pager.general = {
              showWindowOutlines = false;
              showOnlyCurrentScreen = true;
              displayedText = "desktopNumber";
            };
          }

          # Left elastic spacer: centers the clock island.
          "org.kde.plasma.panelspacer"

          # Center island: bold 24h clock (date on click via calendar popup).
          {
            digitalClock = {
              calendar.firstDayOfWeek = "monday";
              time.format = "24h";
              date.enable = false;
              font = {
                family = "Plus Jakarta Sans";
                weight = 600;
                size = 11;
              };
            };
          }

          # Right elastic spacer: pushes right island to the right edge.
          "org.kde.plasma.panelspacer"

          # Right island: compact system tray + quick lock/logout/power button.
          {
            systemTray = {
              items = {
                shown = [
                  "org.kde.plasma.mediacontroller"
                  "org.kde.plasma.volume"
                  "org.kde.plasma.networkmanagement"
                  "org.kde.plasma.battery"
                  "org.kde.plasma.bluetooth"
                ];
              };
            };
          }
          "org.kde.plasma.lock_logout"
        ];
      }

      # ------------------------------------------------------------------------
      # 2. Bottom panel: compact floating centered smoked-glass dock.
      # ------------------------------------------------------------------------
      {
        location = "bottom";
        alignment = "center";
        height = 46;
        floating = true;
        hiding = "dodgewindows";
        lengthMode = "fit";

        widgets = [
          {
            name = "luisbocanegra.panel.colorizer";
            config.General = {
              isEnabled = true;
              hideWidget = true;
              globalSettings = builtins.readFile ./config/dock-global.json;
            };
          }

          # Dock-style task bar.
          {
            iconTasks = {
              appearance.showTooltips = true;
              behavior = {
                grouping.method = "byProgramName";
                middleClickAction = "close";
              };
              launchers = [
                "applications:kitty.desktop"
                "applications:zen-beta.desktop"
                "applications:org.kde.dolphin.desktop"
                "applications:steam.desktop"
              ];
            };
          }
        ];
      }
    ];

    # ==========================================================================
    # KWin, Klassy, KRunner & notifications
    # ==========================================================================
    configFile = {
      "kdeglobals"."KDE"."SingleClick" = false;
      "kdeglobals"."KDE"."AnimationDurationFactor" = 0.5;
      "ksmserverrc"."General"."loginMode" = "emptySession";
      "kwinrc"."Compositing"."LatencyPolicy" = "Low";
      "kwinrc"."Windows"."Placement" = "Centered";
      "kwinrc"."Tiling"."padding" = 8;

      # Native KWin frosted blur + smooth desktop slide (Force Blur stays removed).
      "kwinrc"."Plugins"."blurEnabled" = true;
      "kwinrc"."Plugins"."slideEnabled" = true;
      "kwinrc"."Plugins"."wobblywindowsEnabled" = false;
      "kwinrc"."Plugins"."diminactiveEnabled" = false;
      "kwinrc"."Effect-blur"."BlurStrength" = 10;
      "kwinrc"."Effect-blur"."NoiseStrength" = 2;

      # Klassy window decorations: minimalist circular buttons, subtle 1px border & translucent titlebar.
      "klassyrc"."Windeco"."CornerRadius" = 10;
      "klassyrc"."Windeco"."DrawTitleBarSeparator" = false;
      "klassyrc"."Windeco"."ButtonShape" = "ShapeSmallCircle";
      "klassyrc"."Windeco"."ButtonSpacingLeft" = 6;
      "klassyrc"."Windeco"."ButtonSpacingRight" = 6;
      "klassyrc"."Windeco"."TitlebarTopMargin" = 4;
      "klassyrc"."Windeco"."TitlebarBottomMargin" = 4;
      "klassyrc"."Windeco"."ActiveTitlebarOpacity" = 92;
      "klassyrc"."Windeco"."InactiveTitlebarOpacity" = 86;
      "klassyrc"."Windeco"."OpaqueTitleBar" = false;
      "klassyrc"."Windeco"."ThinWindowOutlineStyleActive" = "WindowOutlineAccentColor";
      "klassyrc"."Windeco"."ThinWindowOutlineStyleInactive" = "WindowOutlineTranslucentContrast";
      "klassyrc"."Windeco"."ThinWindowOutlineThickness" = 1.0;
      "klassyrc"."Windeco"."ShadowStrength" = 50;
      "klassyrc"."Windeco"."ShadowSize" = "ShadowMedium";

      # KRunner centered (Spotlight-style), clean notifications & minimal Dolphin.
      "krunnerrc"."General"."FreeFloating" = true;
      "krunnerrc"."General"."historyBehavior" = "ImmediateCompletion";
      "plasmanotifyrc"."Notifications"."PopupPosition" = "TopRight";
      "plasmanotifyrc"."Notifications"."PopupTimeout" = 5000;
      "dolphinrc"."MainWindow"."MenuBar" = "Disabled";
      "dolphinrc"."General"."RememberOpenedTabs" = false;
      "dolphinrc"."General"."ShowFullPath" = false;
      "dolphinrc"."General"."ShowToolTips" = true;
      "dolphinrc"."IconsMode"."PreviewSize" = 64;
      "baloofilerc"."Basic Settings"."Indexing-Enabled" = false;
    };
  };

  # Hide unnecessary XDG autostart entries on NixOS/KDE Plasma.
  xdg.configFile = {
    "autostart/org.kde.discover.notifier.desktop".text = "[Desktop Entry]\nHidden=true\n";
    "autostart/nm-applet.desktop".text = "[Desktop Entry]\nHidden=true\n";
    "autostart/orca-autostart.desktop".text = "[Desktop Entry]\nHidden=true\n";
  };
}
