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

  # Apply the Stylix theme to Zen's default profile.
  stylix.targets.zen-browser.profileNames = [ "default" ];

  # Windows 98 Classic light chrome for Zen Browser (high-contrast black on silver-gray
  # with sharp corners and navy selection; avoids breaking Zen's sidebar icon visibility).
  programs.zen-browser.profiles.default.userChrome = lib.mkAfter ''
    :root,
    #navigator-toolbox,
    #zen-sidebar-top-buttons,
    #nav-bar {
      --zen-main-browser-background: #c0c0c0 !important;
      --zen-main-browser-background-toolbar: #c0c0c0 !important;
      --zen-primary-color: #000080 !important;
      --toolbox-textcolor: #000000 !important;
      --lwt-toolbarbutton-icon-fill: #000000 !important;
      --toolbarbutton-icon-fill: #000000 !important;
      --toolbar-bgcolor: #c0c0c0 !important;
      --toolbar-color: #000000 !important;
      --toolbar-field-background-color: #ffffff !important;
      --toolbar-field-color: #000000 !important;
      --toolbar-field-border-color: #808080 !important;
      --toolbar-field-focus-background-color: #ffffff !important;
      --toolbar-field-focus-color: #000000 !important;
      --toolbar-field-focus-border-color: #000080 !important;
      --zen-border-radius: 0px !important;
      --tab-border-radius: 0px !important;
      --toolbarbutton-border-radius: 0px !important;
    }

    #zen-sidebar-top-buttons .toolbarbutton-1,
    #nav-bar .toolbarbutton-1,
    toolbar .toolbarbutton-1 {
      color: #000000 !important;
      fill: #000000 !important;
      border-radius: 0px !important;
    }

    #zen-sidebar-top-buttons .toolbarbutton-1 > .toolbarbutton-icon,
    #zen-sidebar-top-buttons .toolbarbutton-1 > .toolbarbutton-badge-stack > .toolbarbutton-icon,
    #nav-bar .toolbarbutton-1 > .toolbarbutton-icon,
    #nav-bar .toolbarbutton-1 > .toolbarbutton-badge-stack > .toolbarbutton-icon,
    toolbar .toolbarbutton-1:not([disabled]):is([open], [checked]) > :is(.toolbarbutton-icon, .toolbarbutton-text, .toolbarbutton-badge-stack) {
      color: #000000 !important;
      fill: #000000 !important;
    }

    #zen-sidebar-top-buttons .toolbarbutton-1[disabled="true"],
    #nav-bar .toolbarbutton-1[disabled="true"] {
      color: #808080 !important;
      fill: #808080 !important;
      opacity: 0.65 !important;
    }

    #urlbar-background {
      background-color: #ffffff !important;
      border-radius: 0px !important;
      border-top: 2px solid #808080 !important;
      border-left: 2px solid #808080 !important;
      border-right: 2px solid #ffffff !important;
      border-bottom: 2px solid #ffffff !important;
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
  '';
}
