# modules/dsh.nix — DeepSeek Harness (DSH) agent runtime and web UI.
#
# DSH is a modular multi-agent orchestration runtime built on Cordis. It
# provides a web UI (port 3080), the `dsh` CLI, multi-provider support,
# browser tools (CDP) and plugin/skill management.

{
  config,
  pkgs,
  lib,
  ...
}:

let
  # Official Node.js binary: nixpkgs' GCC 16 build breaks node-addon-require-builtin's
  # x64 sysv getter decoder (Unsupported/no-getter in PrincipalRealm::builtin_module_require).
  nodejs-dsh = pkgs.stdenv.mkDerivation rec {
    pname = "nodejs-dsh";
    version = "24.22.3";

    src = pkgs.fetchurl {
      url = "https://nodejs.org/dist/v${version}/node-v${version}-linux-x64.tar.xz";
      sha256 = "4f2b175a6d53a5c617a80dba2676238a0688cef28c6da4eba35c7d844e66fcfb";
    };

    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    dontStrip = true;

    installPhase = ''
      mkdir -p "$out"
      cp -r bin include lib share "$out/"
    '';
  };

  dsh-launcher = pkgs.writeShellApplication {
    name = "dsh";
    runtimeInputs = [
      nodejs-dsh
      pkgs.pnpm
      pkgs.chromium
      pkgs.git
      pkgs.curl
      pkgs.coreutils
    ];
    text = ''
      export DSH_HOME="''${DSH_HOME:-$HOME/.dsh}"
      export DSH_BROWSER_CHROME_PATH="''${DSH_BROWSER_CHROME_PATH:-${pkgs.chromium}/bin/chromium}"

      DSH_JS="$HOME/.npm-global/lib/node_modules/@deepseek-ai/dsh/lib/bin.js"
      if [ -f "$DSH_JS" ]; then
        exec ${nodejs-dsh}/bin/node "$DSH_JS" "$@"
      elif [ -x "$HOME/.npm-global/bin/dsh" ]; then
        exec "$HOME/.npm-global/bin/dsh" "$@"
      else
        # Pinned to 0.3.0-rc.2 (requires Node ^24.22.3 || >=26.13.1).
        exec ${nodejs-dsh}/bin/npx --yes @deepseek-ai/dsh@0.3.0-rc.2 "$@"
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
    categories = [
      "Development"
      "Network"
      "Utility"
    ];
    terminal = false;
  };
in
{
  # DSH web binds 127.0.0.1:3080, so it needs no firewall hole; remote access
  # goes through dsh-pocket on the tailnet (see docs/network-ports.md).

  # Unpatched dynamic binaries and carriers.
  programs.nix-ld.enable = true;

  environment.systemPackages = [
    nodejs-dsh
    pkgs.pnpm
    pkgs.chromium
    dsh-launcher
    dsh-desktop-item
  ];

  environment.shellAliases = {
    dsh-web = "dsh web";
    dsh-tui = "dsh tui";
  };
}
