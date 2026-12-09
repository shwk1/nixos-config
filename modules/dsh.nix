# modules/dsh.nix — DeepSeek Harness (DSH) agent runtime and web UI.
#
# DSH is a modular multi-agent orchestration runtime built on Cordis. It
# provides a web UI (port 3080), the `dsh` CLI, multi-provider support,
# browser tools (CDP) and plugin/skill management.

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
        # No pin: a fixed version ages and boots an old DSH.
        exec ${pkgs.nodejs_22}/bin/npx --yes @deepseek-ai/dsh@0.2.2-rc.5 "$@"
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
  # DSH web binds 127.0.0.1:3080, so it needs no firewall hole; remote access
  # goes through dsh-pocket on the tailnet (see docs/network-ports.md).

  # Unpatched dynamic binaries and carriers.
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
