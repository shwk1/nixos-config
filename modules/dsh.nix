# modules/dsh.nix — DeepSeek Harness (DSH) Agent Runtime & Web UI
#
# DSH es el framework de orquestación y runtime multi-agente modular basado en Cordis.
# Proporciona interfaz Web (puerto 3080), CLI (dsh), soporte multi-proveedor,
# herramientas de navegador (CDP) y gestión de plugins/skills.

{ config, pkgs, lib, ... }:

let
  dsh-launcher = pkgs.writeShellApplication {
    name = "dsh";
    runtimeInputs = with pkgs; [
      nodejs_22
      pnpm
      chromium
      git
      curl
      coreutils
    ];
    text = ''
      export DSH_HOME="''${DSH_HOME:-$HOME/.dsh}"
      export DSH_BROWSER_CHROME_PATH="''${DSH_BROWSER_CHROME_PATH:-${pkgs.chromium}/bin/chromium}"
      
      DSH_JS="$HOME/.npm-global/lib/node_modules/@deepseek-ai/dsh/lib/bin.js"
      if [ -f "$DSH_JS" ]; then
        exec ${pkgs.nodejs_22}/bin/node --expose-internals "$DSH_JS" "$@"
      elif [ -x "$HOME/.npm-global/bin/dsh" ]; then
        exec "$HOME/.npm-global/bin/dsh" "$@"
      else
        # Sin pin: una versión fija aquí envejece y arranca una DSH vieja.
        exec ${pkgs.nodejs_22}/bin/npx --yes @deepseek-ai/dsh@latest "$@"
      fi
    '';
  };

  dsh-desktop-item = pkgs.makeDesktopItem {
    name = "deepseek-harness";
    desktopName = "DeepSeek Harness";
    genericName = "AI Agent Platform";
    comment = "DeepSeek Harness AI Agent Web Dashboard";
    exec = "${dsh-launcher}/bin/dsh web";
    icon = "system-run";
    categories = [ "Development" "Network" "Utility" ];
    terminal = false;
  };
in
{
  # Puerto 3080 para la Web UI de DSH y acceso en red local
  networking.firewall.allowedTCPPorts = [ 3080 ];

  # Asegurar compatibilidad para binarios dinámicos y carriers
  programs.nix-ld.enable = true;

  environment.systemPackages = with pkgs; [
    nodejs_22
    pnpm
    chromium
    dsh-launcher
    dsh-desktop-item
  ];

  environment.shellAliases = {
    dsh-web = "dsh web";
    dsh-tui = "dsh tui";
  };
}
