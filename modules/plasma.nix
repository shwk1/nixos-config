{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    inputs.plasma-manager.homeModules.plasma-manager
  ];

  # Stable wallpaper paths so Plasma doesn't lose them when /nix/store/*-source changes
  xdg.dataFile."wallpapers/win98-wallpaper.jpg".source = ./wallpapers/win98-wallpaper.jpg;
  xdg.dataFile."wallpapers/subahibi-piano-standing.png".source = ./wallpapers/subahibi-piano-standing.png;

  # ============================================================================
  # KDE Plasma configuration (Windows 98 Classic — 100% declarative)
  # ============================================================================
  programs.plasma = {
    enable = true;

    workspace = {
      theme = "default";
      colorScheme = "Win98Classic";
      iconTheme = "SE98";
      widgetStyle = "Fusion";
      windowDecorations = {
        library = "org.kde.klassy";
        theme = "Klassy";
      };
      wallpaperCustomPlugin = {
        plugin = "org.nixos.neowin98.wallpaper";
        config.General = {
          FolderPath = "${config.home.homeDirectory}/Pictures/Wallpapers";
          FallbackImage = "${config.xdg.dataHome}/wallpapers/win98-wallpaper.jpg";
          IntervalMinutes = 15;
          RandomOrder = true;
          PauseOnMaximized = true;
          MuteVideo = true;
        };
      };
      splashScreen = {
        engine = "none";
        theme = "None";
      };
      cursor = {
        theme = "Vanilla-DMZ";
        size = 24;
      };
    };

    fonts = {
      general = {
        family = "IBM Plex Sans";
        pointSize = 10;
      };
      fixedWidth = {
        family = "DepartureMono Nerd Font";
        pointSize = 10;
      };
      small = {
        family = "IBM Plex Sans";
        pointSize = 8;
      };
      toolbar = {
        family = "IBM Plex Sans";
        pointSize = 10;
      };
      menu = {
        family = "IBM Plex Sans";
        pointSize = 10;
      };
      windowTitle = {
        family = "IBM Plex Sans";
        pointSize = 10;
        weight = "bold";
      };
    };

    kscreenlocker = {
      appearance = {
        wallpaper = "${config.xdg.dataHome}/wallpapers/subahibi-piano-standing.png";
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

    # Windows-style region screenshot shortcuts (Shift+Meta+S and Print Screen) -> Spectacle
    hotkeys.commands.region-screenshot = {
      name = "Region Screenshot";
      comment = "Capture screen region to copy or save";
      command = "spectacle -r";
      keys = [ "Meta+Shift+S" "Print" ];
    };

    # ==========================================================================
    # Classic Windows 98 bottom taskbar
    # ==========================================================================
    panels = [
      {
        location = "bottom";
        alignment = "center";
        height = 38;
        floating = false;
        hiding = "none";
        lengthMode = "fill";

        widgets = [
          # Classic Neo-Win98 Start Menu (NixOS 98 vertical blue sidebar + snowflake button)
          "org.nixos.neowin98.startmenu"

          # Classic non-grouped task manager (Win98 window buttons, no pinned Dolphin)
          {
            name = "org.kde.plasma.taskmanager";
            config.General = {
              groupingStrategy = 0;
              onlyGroupWhenFull = false;
              showToolTips = true;
              launchers = [
                "applications:systemsettings.desktop"
                "preferred://browser"
              ];
            };
          }

          # System tray
          {
            systemTray = {
              items = {
                shown = [
                  "org.kde.plasma.volume"
                  "org.kde.plasma.networkmanagement"
                  "org.kde.plasma.battery"
                  "org.kde.plasma.bluetooth"
                  "org.kde.plasma.mediacontroller"
                ];
                hidden = [
                  "org.kde.merkuro.contact.applet"
                ];
              };
            };
          }

          # Classic Neo-Win98 24h sunken tray clock + Date/Time Properties calendar
          "org.nixos.neowin98.clock"
        ];
      }
    ];

    # ==========================================================================
    # KWin, Klassy (sharp Win98 borders), Dolphin & window rules
    # ==========================================================================
    configFile = {
      # KDE KTerminalLauncherJob reads kdeglobals (ignores $TERMINAL/xdg-terminals.list); konsole is excluded.
      "kdeglobals"."General"."TerminalApplication" = "kitty";
      "kdeglobals"."General"."TerminalService" = "kitty.desktop";
      "kdeglobals"."KDE"."SingleClick" = false;
      "kdeglobals"."KDE"."AnimationDurationFactor" = 0;
      # Wire Plasma 6 Light/Dark toggle to Neo-Win98 Look-and-Feel packages so SE98/Klassy/Fusion stay intact.
      "kdeglobals"."KDE"."LookAndFeelPackage" = "org.nixos.neowin98.light";
      "kdeglobals"."KDE"."DefaultLightLookAndFeel" = "org.nixos.neowin98.light";
      "kdeglobals"."KDE"."DefaultDarkLookAndFeel" = "org.nixos.neowin98.dark";
      "ksmserverrc"."General"."loginMode" = "emptySession";
      "kwinrc"."Compositing"."LatencyPolicy" = "Low";
      "kwinrc"."Windows"."Placement" = "Centered";
      "kwinrc"."Tiling"."padding" = 0;

      # Disable blur & animations for authentic crisp Win98 feel.
      "kwinrc"."Plugins"."blurEnabled" = false;
      "kwinrc"."Plugins"."slideEnabled" = false;
      "kwinrc"."Plugins"."wobblywindowsEnabled" = false;
      "kwinrc"."Plugins"."diminactiveEnabled" = false;

      # Klassy window decorations: sharp 0px corners, opaque navy titlebar, no shadow.
      "klassyrc"."Windeco"."CornerRadius" = 0;
      "klassyrc"."Windeco"."DrawTitleBarSeparator" = true;
      "klassyrc"."Windeco"."ButtonShape" = "ShapeFullHeightRectangle";
      "klassyrc"."Windeco"."ButtonSpacingLeft" = 2;
      "klassyrc"."Windeco"."ButtonSpacingRight" = 2;
      "klassyrc"."Windeco"."TitlebarTopMargin" = 2;
      "klassyrc"."Windeco"."TitlebarBottomMargin" = 2;
      "klassyrc"."Windeco"."ActiveTitlebarOpacity" = 100;
      "klassyrc"."Windeco"."InactiveTitlebarOpacity" = 100;
      "klassyrc"."Windeco"."OpaqueTitleBar" = true;
      "klassyrc"."Windeco"."ShadowStrength" = 0;

      # Classic Dolphin Explorer layout (follows active Light/Dark Neo-Win98 scheme).
      "dolphinrc"."MainWindow"."MenuBar" = "Enabled";
      "dolphinrc"."General"."RememberOpenedTabs" = false;
      "dolphinrc"."General"."ShowFullPath" = true;
      "dolphinrc"."General"."ShowToolTips" = true;
      "dolphinrc"."IconsMode"."PreviewSize" = 48;
      # Clear per-app ColorScheme override so Dolphin always follows Light/Dark global theme.
      "dolphinrc"."UiSettings"."ColorScheme" = "";
      "baloofilerc"."Basic Settings"."Indexing-Enabled" = false;

      # Spectacle configured like Windows Snipping Tool: auto-copy to clipboard for instant Ctrl+V.
      "spectaclerc"."General"."clipboardGroup" = "PostScreenshotCopyImage";
      "spectaclerc"."General"."autoSaveImage" = false;
      "spectaclerc"."GuiConfig"."quitAfterSaveCopyExport" = true;
      "spectaclerc"."ImageSave"."imageSaveLocation" = "file://${config.home.homeDirectory}/Pictures/Screenshots";

      # KWin rules: keep Cúpula Central borderless (let CSD apps like Steam/Kenku FM use their own chrome).
      "kwinrulesrc"."1"."Description" = "Cúpula Central sin bordes";
      "kwinrulesrc"."1"."decorationpolicy" = "none";
      "kwinrulesrc"."1"."decorationpolicyrule" = 2;
      "kwinrulesrc"."1"."wmclass" = "cupula-central";
      "kwinrulesrc"."1"."wmclassmatch" = 1;

      "kwinrulesrc"."General"."Order" = "1";
    };
  };

  # Hide unnecessary XDG autostart entries on NixOS/KDE Plasma.
  xdg.configFile = {
    "autostart/org.kde.discover.notifier.desktop".text = "[Desktop Entry]\nHidden=true\n";
    "autostart/nm-applet.desktop".text = "[Desktop Entry]\nHidden=true\n";
    "autostart/orca-autostart.desktop".text = "[Desktop Entry]\nHidden=true\n";
  };
}
