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

      # === Privacidad ===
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

      # El purgado diario de rastreadores de ETP clasifica google.com y
      # youtube.com como rastreadores (content-track-digest256) y borra su
      # estado cuando no hay interacción registrada: la cuenta volvía a pedir
      # contraseña. Un permiso de cookie "allow" exime al origen del purgado
      # y además desactiva el aislamiento TCP (dFPI) para él.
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

  # Módulo de Zen (beta) desde el flake comunitario
  imports = [ inputs.zen-browser.homeModules.default ];

  # Stylix: aplica el tema al perfil por defecto de Zen
  stylix.targets.zen-browser.profileNames = [ "default" ];
}