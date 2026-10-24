{ inputs, ... }:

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
}
