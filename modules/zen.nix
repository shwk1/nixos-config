{ inputs, lib, ... }:

{
  programs.zen-browser = {
    enable = true;
    setAsDefaultBrowser = true;

    # Extensions
    policies = {
      ExtensionSettings = {
        "uBlock0@raymondhill.net" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
          installation_mode = "normal_installed";
        };
      };

      # --- Privacy ---
      DisableAppUpdate = true;
      DisableFeedbackCommands = true;
      DisableFirefoxStudies = true;
      DisablePocket = true;
      DisableTelemetry = true;
      DontCheckDefaultBrowser = true;
      NoDefaultBookmarks = true;

      EnableTrackingProtection = {
        Value = true;
        Locked = true;
        Cryptomining = true;
        Fingerprinting = true;
      };

      # ETP's daily tracker purge treats google.com and youtube.com as
      # trackers (content-track-digest256) and wipes their state when idle,
      # which logged the accounts out. A cookie "allow" entry exempts the
      # origin from the purge and disables TCP isolation (dFPI) for it.
      Cookies = {
        Allow = [
          "https://google.com"
          "https://www.google.com"
          "https://accounts.google.com"
          "https://youtube.com"
          "https://www.youtube.com"
          "https://google.cl"
          "https://www.google.cl"
        ];
      };
    };
  };

  # Zen module from the community flake.
  imports = [ inputs.zen-browser.homeModules.default ];

  # Disable Stylix for Zen: the system Stylix palette is light Win98 (#ffffff/#c0c0c0),
  # which injects white borders/chrome (--zen-themed-toolbar-bg, #sidebar-box, etc.).
  stylix.targets.zen-browser.enable = false;

  # Force dark preference for web pages and Zen internal chrome, and enable userChrome.css.
  programs.zen-browser.profiles.default.settings = {
    "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
    "zen.view.window.scheme" = 0; # 0 = Dark, 1 = Light, 2 = Auto
    "ui.systemUsesDarkTheme" = 1;
    "layout.css.prefers-color-scheme.content-override" = 0; # 0 = Dark
    "browser.theme.content-theme" = 0;
    "browser.theme.toolbar-theme" = 0;

    # No session restore: Zen was the top idle writer on the system SSD
    # (sessionstore every 15 s). Start on the home page, never resume after a
    # crash, and write the in-memory session (closed-tab undo) every 10 min.
    "browser.startup.page" = 1; # 1 = home page, 3 = restore previous session
    "browser.sessionstore.resume_from_crash" = false;
    "browser.sessionstore.interval" = 600000;
  };

  # Neo-Win98 Dark chrome for Zen Browser (#2b2b2b charcoal chrome, #1c1c1c sunken urlbar,
  # #e6e6e6 high-contrast text/icons, sharp 0px corners, and #000080 navy active tab).
  programs.zen-browser.profiles.default.userChrome = ''
    :root,
    #navigator-toolbox,
    #zen-sidebar-top-buttons,
    #nav-bar {
      --zen-main-browser-background: #2b2b2b !important;
      --zen-main-browser-background-toolbar: #2b2b2b !important;
      --zen-themed-toolbar-bg: #2b2b2b !important;
      --zen-themed-toolbar-bg-transparent: #2b2b2b !important;
      --toolbox-bgcolor-inactive: #242424 !important;
      --zen-colors-primary: #2b2b2b !important;
      --zen-colors-secondary: #242424 !important;
      --zen-colors-tertiary: #1c1c1c !important;
      --zen-colors-border: #3a3a3a !important;
      --zen-primary-color: #000080 !important;
      --toolbox-textcolor: #e6e6e6 !important;
      --lwt-toolbarbutton-icon-fill: #e6e6e6 !important;
      --toolbarbutton-icon-fill: #e6e6e6 !important;
      --toolbar-bgcolor: #2b2b2b !important;
      --toolbar-color: #e6e6e6 !important;
      --toolbar-field-background-color: #1c1c1c !important;
      --toolbar-field-color: #e6e6e6 !important;
      --toolbar-field-border-color: #161616 !important;
      --toolbar-field-focus-background-color: #1c1c1c !important;
      --toolbar-field-focus-color: #ffffff !important;
      --toolbar-field-focus-border-color: #1084d0 !important;
      --zen-border-radius: 0px !important;
      --tab-border-radius: 0px !important;
      --toolbarbutton-border-radius: 0px !important;
    }

    #main-window,
    #zen-main-app-wrapper,
    #navigator-toolbox,
    #zen-tabbox-wrapper,
    #zen-appcontent-wrapper,
    #browser {
      background-color: #2b2b2b !important;
      background-image: none !important;
    }

    #zen-sidebar-top-buttons .toolbarbutton-1,
    #nav-bar .toolbarbutton-1,
    toolbar .toolbarbutton-1 {
      color: #e6e6e6 !important;
      fill: #e6e6e6 !important;
      border-radius: 0px !important;
    }

    #zen-sidebar-top-buttons .toolbarbutton-1:hover,
    #nav-bar .toolbarbutton-1:hover,
    toolbar .toolbarbutton-1:hover {
      background-color: #383838 !important;
    }

    #zen-sidebar-top-buttons .toolbarbutton-1 > .toolbarbutton-icon,
    #zen-sidebar-top-buttons .toolbarbutton-1 > .toolbarbutton-badge-stack > .toolbarbutton-icon,
    #nav-bar .toolbarbutton-1 > .toolbarbutton-icon,
    #nav-bar .toolbarbutton-1 > .toolbarbutton-badge-stack > .toolbarbutton-icon,
    toolbar .toolbarbutton-1:not([disabled]):is([open], [checked]) > :is(.toolbarbutton-icon, .toolbarbutton-text, .toolbarbutton-badge-stack) {
      color: #e6e6e6 !important;
      fill: #e6e6e6 !important;
    }

    #zen-sidebar-top-buttons .toolbarbutton-1[disabled="true"],
    #nav-bar .toolbarbutton-1[disabled="true"] {
      color: #888888 !important;
      fill: #888888 !important;
      opacity: 0.6 !important;
    }

    #urlbar-background {
      background-color: #1c1c1c !important;
      border-radius: 0px !important;
      border-top: 2px solid #161616 !important;
      border-left: 2px solid #161616 !important;
      border-right: 2px solid #585858 !important;
      border-bottom: 2px solid #585858 !important;
    }

    .tabbrowser-tab[selected="true"] .tab-background {
      background-color: #000080 !important;
      border-radius: 0px !important;
    }

    .tabbrowser-tab[selected="true"] .tab-label,
    .tabbrowser-tab[selected="true"] .tab-close-button {
      color: #ffffff !important;
      fill: #ffffff !important;
    }

    .tabbrowser-tab:not([selected="true"]):hover .tab-background {
      background-color: #383838 !important;
      border-radius: 0px !important;
    }
  '';
}
