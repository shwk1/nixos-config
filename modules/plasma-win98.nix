{ config, pkgs, lib, ... }:

let
  iosevkaAile = pkgs.iosevka-bin.override { variant = "Aile"; };

  se98IconsSrc = pkgs.fetchFromGitHub {
    owner = "nestoris";
    repo = "Win98SE";
    rev = "a837b57a47242d6eefe63cadc9e6906a5be7e7a6";
    hash = "sha256-TTRzHtgCnEHYjFHRIH+Apx5E/Xc3I6BaCL/zucn4IqE=";
  };

  se98Icons = pkgs.runCommand "se98-icons" {} ''
    mkdir -p "$out/share/icons/SE98"
    cp -r "${se98IconsSrc}/SE98"/* "$out/share/icons/SE98/"
    chmod -R u+w "$out/share/icons/SE98"
    sed -i 's/^Name=SE98$/Name=SE98\nInherits=breeze,hicolor/' "$out/share/icons/SE98/index.theme"
  '';

  # Classic Windows 98 color scheme (#c0c0c0 silver-gray + #000080 navy titlebar).
  win98ColorScheme = ''
    [ColorEffects:Disabled]
    Color=128,128,128
    ColorAmount=0.5
    ColorEffect=0
    ContrastAmount=0.5
    ContrastEffect=1
    IntensityAmount=0
    IntensityEffect=0

    [ColorEffects:Inactive]
    ChangeSelectionColor=true
    Color=128,128,128
    ColorAmount=0.025
    ColorEffect=0
    ContrastAmount=0.1
    ContrastEffect=0
    Enable=false
    IntensityAmount=0
    IntensityEffect=0

    [Colors:Button]
    BackgroundAlternate=223,223,223
    BackgroundNormal=192,192,192
    DecorationFocus=0,0,128
    DecorationHover=0,0,128
    ForegroundActive=0,0,0
    ForegroundInactive=128,128,128
    ForegroundLink=0,0,255
    ForegroundNegative=192,0,0
    ForegroundNeutral=128,128,0
    ForegroundNormal=0,0,0
    ForegroundPositive=0,128,0
    ForegroundVisited=128,0,128

    [Colors:Header]
    BackgroundAlternate=192,192,192
    BackgroundNormal=192,192,192
    DecorationFocus=0,0,128
    DecorationHover=0,0,128
    ForegroundActive=0,0,0
    ForegroundInactive=128,128,128
    ForegroundLink=0,0,255
    ForegroundNegative=192,0,0
    ForegroundNeutral=128,128,0
    ForegroundNormal=0,0,0
    ForegroundPositive=0,128,0
    ForegroundVisited=128,0,128

    [Colors:Selection]
    BackgroundAlternate=0,0,128
    BackgroundNormal=0,0,128
    DecorationFocus=0,0,128
    DecorationHover=0,0,128
    ForegroundActive=255,255,255
    ForegroundInactive=223,223,223
    ForegroundLink=255,255,0
    ForegroundNegative=255,128,128
    ForegroundNeutral=255,255,128
    ForegroundNormal=255,255,255
    ForegroundPositive=128,255,128
    ForegroundVisited=255,192,255

    [Colors:Tooltip]
    BackgroundAlternate=255,255,225
    BackgroundNormal=255,255,225
    DecorationFocus=0,0,128
    DecorationHover=0,0,128
    ForegroundActive=0,0,0
    ForegroundInactive=128,128,128
    ForegroundLink=0,0,255
    ForegroundNegative=192,0,0
    ForegroundNeutral=128,128,0
    ForegroundNormal=0,0,0
    ForegroundPositive=0,128,0
    ForegroundVisited=128,0,128

    [Colors:View]
    BackgroundAlternate=240,240,240
    BackgroundNormal=255,255,255
    DecorationFocus=0,0,128
    DecorationHover=0,0,128
    ForegroundActive=0,0,0
    ForegroundInactive=128,128,128
    ForegroundLink=0,0,255
    ForegroundNegative=192,0,0
    ForegroundNeutral=128,128,0
    ForegroundNormal=0,0,0
    ForegroundPositive=0,128,0
    ForegroundVisited=128,0,128

    [Colors:Window]
    BackgroundAlternate=212,208,200
    BackgroundNormal=192,192,192
    DecorationFocus=0,0,128
    DecorationHover=0,0,128
    ForegroundActive=0,0,0
    ForegroundInactive=128,128,128
    ForegroundLink=0,0,255
    ForegroundNegative=192,0,0
    ForegroundNeutral=128,128,0
    ForegroundNormal=0,0,0
    ForegroundPositive=0,128,0
    ForegroundVisited=128,0,128

    [General]
    ColorScheme=Win98Classic
    Name=Win98 Classic
    shadeSortColumn=true

    [KDE]
    contrast=4

    [WM]
    activeBackground=0,0,128
    activeBlend=16,132,208
    activeForeground=255,255,255
    inactiveBackground=128,128,128
    inactiveBlend=181,181,181
    inactiveForeground=212,208,200
  '';

  # Windows 98 Classic QuickCSS for Vesktop / Vencord.
  win98VesktopCss = ''
    /* Windows 98 Classic theme for Vesktop */
    :root, .theme-dark, .theme-light {
      --font-primary: "Iosevka Aile", sans-serif !important;
      --font-display: "Iosevka Aile", sans-serif !important;
      --background-primary: #ffffff !important;
      --background-secondary: #c0c0c0 !important;
      --background-secondary-alt: #d4d0c8 !important;
      --background-tertiary: #a6a6a6 !important;
      --background-floating: #d4d0c8 !important;
      --background-accent: #000080 !important;
      --background-modifier-hover: rgba(0, 0, 128, 0.14) !important;
      --background-modifier-active: rgba(0, 0, 128, 0.24) !important;
      --background-modifier-selected: #000080 !important;
      --channeltextarea-background: #ffffff !important;
      --input-background: #ffffff !important;
      --text-normal: #000000 !important;
      --text-muted: #404040 !important;
      --text-link: #0000ff !important;
      --header-primary: #000000 !important;
      --header-secondary: #202020 !important;
      --channels-default: #000000 !important;
      --interactive-normal: #000000 !important;
      --interactive-hover: #000080 !important;
      --interactive-active: #ffffff !important;
      --brand-experiment: #000080 !important;
      --brand-experiment-560: #1084d0 !important;
      --bg-overlay-1: #c0c0c0 !important;
      --bg-overlay-2: #c0c0c0 !important;
      --bg-overlay-3: #c0c0c0 !important;
      --bg-overlay-chat: #ffffff !important;
      --bg-base-primary: #ffffff !important;
      --bg-base-secondary: #c0c0c0 !important;
      --bg-base-tertiary: #a6a6a6 !important;
    }

    * {
      border-radius: 0 !important;
      box-shadow: none !important;
    }

    /* Grayscale 3D depth hierarchy (Win98 multi-tone silver/gray bevels) */
    nav[class*="guilds_"] {
      background-color: #9e9e9e !important;
      border-right: 2px solid #404040 !important;
    }

    [class*="sidebar_"],
    [class*="sidebar_"] [class*="scroller_"] {
      background-color: #c0c0c0 !important;
    }

    [class*="sidebar_"] {
      border-top: 2px solid #ffffff !important;
      border-left: 2px solid #ffffff !important;
      border-right: 2px solid #808080 !important;
    }

    [class*="sidebar_"] header[class*="header_"] {
      background-color: #b0b0b0 !important;
      border-bottom: 2px solid #808080 !important;
      color: #000000 !important;
    }

    [class*="panels_"] {
      background-color: #d4d0c8 !important;
      border-top: 2px solid #ffffff !important;
      border-left: 2px solid #ffffff !important;
      border-right: 2px solid #404040 !important;
      border-bottom: 2px solid #404040 !important;
    }

    section[class*="title_"] {
      background-color: #b8b8b8 !important;
      border-bottom: 2px solid #808080 !important;
      color: #000000 !important;
    }

    section[class*="title_"] h1,
    section[class*="title_"] [class*="titleWrapper_"],
    [class*="channelName_"] {
      color: #000000 !important;
    }

    [class*="chatContent_"], [class*="scroller_"][class*="messages"] {
      background-color: #ffffff !important;
      border-top: 2px solid #808080 !important;
      border-left: 2px solid #808080 !important;
      border-right: 2px solid #ffffff !important;
      border-bottom: 2px solid #ffffff !important;
    }

    button {
      background-color: #c0c0c0 !important;
      color: #000000 !important;
      border-top: 2px solid #ffffff !important;
      border-left: 2px solid #ffffff !important;
      border-right: 2px solid #404040 !important;
      border-bottom: 2px solid #404040 !important;
    }

    button:active {
      border-top: 2px solid #404040 !important;
      border-left: 2px solid #404040 !important;
      border-right: 2px solid #ffffff !important;
      border-bottom: 2px solid #ffffff !important;
    }

    [class*="modeSelected_"] [class*="link_"],
    [class*="modeSelected_"] > div {
      background-color: #000080 !important;
    }

    [class*="selected_"] [class*="name_"],
    [class*="modeSelected_"] * {
      color: #ffffff !important;
    }

    /* High-visibility speaking indicators (sidebar voice list + call grid) */
    [class*="avatarSpeaking_"] {
      outline: 2px solid #00b800 !important;
      box-shadow: 0 0 0 2px #00e600 !important;
    }

    [class*="usernameSpeaking_"] {
      color: #005a00 !important;
      font-weight: 700 !important;
    }

    [class*="voiceUser_"]:has([class*="avatarSpeaking_"]) {
      background-color: #cfeecf !important;
      border-top: 1px solid #008000 !important;
      border-left: 1px solid #008000 !important;
      border-right: 1px solid #ffffff !important;
      border-bottom: 1px solid #ffffff !important;
    }

    [class*="border_"][class*="speaking_"] {
      border: 3px solid #00dd00 !important;
      box-shadow: inset 0 0 0 2px #00ff00 !important;
    }
  '';
in
{
  # Disable Stylix KDE, Qt & GTK targets in Home Manager so Win98Classic/Chicago95 own them
  # and Home Manager does not inject QT_STYLE_OVERRIDE=kvantum (which breaks Plasma 6 QML).
  stylix.targets.kde.enable = false;
  stylix.targets.qt.enable = false;
  stylix.targets.gtk.enable = false;

  home.packages = with pkgs; [
    chicago95
    se98Icons
    nixos-icons
    vanilla-dmz
    iosevkaAile
  ];

  # Declarative GTK theme -> Chicago95 widgets with SE98 icons & Iosevka Aile (Neo-Win98).
  gtk = {
    enable = true;
    gtk2.force = true;
    gtk4.theme = config.gtk.theme;
    theme = {
      name = "Chicago95";
      package = pkgs.chicago95;
    };
    iconTheme = {
      name = "SE98";
      package = se98Icons;
    };
    cursorTheme = {
      name = "Vanilla-DMZ";
      package = pkgs.vanilla-dmz;
      size = 24;
    };
    font = {
      name = "Iosevka Aile";
      size = 10;
    };
  };

  # Install Win98 Classic color scheme for Plasma.
  xdg.dataFile."color-schemes/Win98Classic.colors".text = win98ColorScheme;

  # Declarative Win98 CSS for Vesktop.
  xdg.configFile."vesktop/settings/quickCss.css".text = win98VesktopCss;

  # Isolated Win98 desktop shortcuts (never touches ~/Desktop).
  xdg.dataFile."win98-desktop/Mi-PC.desktop".text = ''
    [Desktop Entry]
    Type=Link
    Name=Mi PC
    Icon=computer
    URL=file:///
  '';
  xdg.dataFile."win98-desktop/Home.desktop".text = ''
    [Desktop Entry]
    Type=Link
    Name=Mis Documentos
    Icon=user-home
    URL=file://${config.home.homeDirectory}
  '';
  xdg.dataFile."win98-desktop/Papelera.desktop".text = ''
    [Desktop Entry]
    Type=Link
    Name=Papelera de reciclaje
    Icon=user-trash
    URL=trash:/
  '';
}
