{ pkgs, lib, inputs, ... }:

{
  imports = [
    inputs.plasma-manager.homeModules.plasma-manager
  ];

  # ============================================================================
  # INSTALACIÓN DEL PLASMOID Y PRESETS DE PANEL COLORIZER
  # ============================================================================
  # Enlace directo a la carpeta package (donde reside metadata.json)
  xdg.dataFile."plasma/plasmoids/luisbocanegra.panel.colorizer".source =
    "${inputs.plasma-panel-colorizer}/package";

  # Enlace secundario sin puntos por compatibilidad con nombres de upstream
  xdg.dataFile."plasma/plasmoids/luisbocanegra.panelcolorizer".source =
    "${inputs.plasma-panel-colorizer}/package";

  # Declarar presets y configuración global de Panel Colorizer
  xdg.configFile."panel-colorizer/settings.json".source = ./config/settings.json;
  xdg.configFile."panel-colorizer/presets/Main Setup/settings.json".source = ./config/presets/Main_Setup/settings.json;
  xdg.configFile."panel-colorizer/presets/Main Setup/preview.png".source = ./config/presets/Main_Setup/preview.png;
  xdg.configFile."panel-colorizer/presets/Main Blur/settings.json".source = ./config/presets/Main_Blur/settings.json;
  xdg.configFile."panel-colorizer/presets/Main Blur/preview.png".source = ./config/presets/Main_Blur/preview.png;

  # ============================================================================
  # CONFIGURACIÓN DE KDE PLASMA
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
    # ARQUITECTURA DE DOS PANELES (TOP + BOTTOM)
    # ==========================================================================
    panels = [
      # ------------------------------------------------------------------------
      # 1. PANEL SUPERIOR (Status Bar con Píldoras / Islas y Sensores HUD)
      # ------------------------------------------------------------------------
      {
        location = "top";
        alignment = "center";
        height = 36;
        floating = true;

        widgets = [
          # Motor de estilo (con el ID exacto que indexa Plasma)
          "luisbocanegra.panel.colorizer"

          # ISLA IZQUIERDA: Menú Kickoff
          {
            kickoff = {
              sortAlphabetically = true;
              icon = "nix-snowflake";
            };
          }

          # Sensores circulares de recursos (Estilo HUD cyberpunk de la referencia)
          "org.kde.plasma.systemmonitor.cpu"
          "org.kde.plasma.systemmonitor.memory"
          "org.kde.plasma.systemmonitor.diskusage"
          "org.kde.plasma.systemmonitor.net"

          # Separador elástico central (empuja todo el estado hacia la derecha)
          "org.kde.plasma.panelspacer"

          # ISLA DERECHA: Bandeja del sistema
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

          # Separador delimitador
          "org.kde.plasma.panelspacer"

          # Clima + Reloj a 2 líneas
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

          # Separador delimitador
          "org.kde.plasma.panelspacer"

          # Papelera
          "org.kde.plasma.trash"
        ];
      }

      # ------------------------------------------------------------------------
      # 2. PANEL INFERIOR (Dock Flotante centrado para aplicaciones)
      # ------------------------------------------------------------------------
      {
        location = "bottom";
        alignment = "center";
        height = 50;
        floating = true;
        hiding = "dodgewindows";

        widgets = [
          # Barra de aplicaciones centradas estilo Dock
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
    # AJUSTES DE KWIN ESTABLES & FORCE BLUR
    # ==========================================================================
    configFile = {
      "kdeglobals"."KDE"."SingleClick" = false;
      "kwinrc"."Compositing"."LatencyPolicy" = "Low";

      # Desenfoque esmerilado monocromático estilo My Rice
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
