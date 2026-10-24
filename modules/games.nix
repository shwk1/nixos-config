{ config, pkgs, inputs, ... }:

let
  # dwproton (Dawn Winery): fork de Proton basado en Proton-CachyOS; no está en
  # nixpkgs, así que se empaqueta aquí. El hash es de fetchzip (árbol ya
  # descomprimido, sin el directorio raíz) y el tarball verifica contra el
  # sha512 oficial de la release: 7d117a56…e8f3e4.
  dwproton = pkgs.stdenvNoCC.mkDerivation {
    pname = "dwproton";
    version = "11.0-14";

    src = pkgs.fetchzip {
      url = "https://dawn.wine/dawn-winery/dwproton/releases/download/dwproton-11.0-14/dwproton-11.0-14-x86_64.tar.xz";
      hash = "sha256-dXtOdfqIU0wWQ0OXDRbHuFTifGJ7ti+Ij4g+a/RV71Q=";
    };

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    # programs.steam.extraCompatPackages busca la salida "steamcompattool".
    outputs = [ "out" "steamcompattool" ];

    installPhase = ''
      runHook preInstall
      echo "dwproton: usar programs.steam.extraCompatPackages" > $out
      mkdir -p $steamcompattool
      ln -s $src/* $steamcompattool/
      # Steam lee un vdf real: se copia y se le quita el sufijo de arquitectura
      # para que en el desplegable se vea «dwproton-11.0-14».
      rm $steamcompattool/compatibilitytool.vdf
      cp $src/compatibilitytool.vdf $steamcompattool
      substituteInPlace $steamcompattool/compatibilitytool.vdf \
        --replace-fail "dwproton-11.0-14-x86_64" "dwproton-11.0-14"
      runHook postInstall
    '';

    meta = {
      description = "Dawn Winery's Proton fork (proton-cachyos based) as a Steam compatibility tool";
      platforms = [ "x86_64-linux" ];
    };
  };
in
{
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;

    extraCompatPackages = [
      pkgs.proton-ge-bin
      dwproton
    ];
  };

  programs.gamescope = {
    enable = true;
    capSysNice = true;
  };

  programs.gamemode = {
    enable = true;
    settings = {
      custom = {
        start = "${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kwinrc --group ModifierOnlyShortcuts --key Meta \"\" && ${pkgs.qt6.qttools}/bin/qdbus6 org.kde.KWin /KWin reconfigure";
        end = "${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kwinrc --group ModifierOnlyShortcuts --key Meta \"org.kde.plasmashell,/PlasmaShell,org.kde.PlasmaShell,activateLauncherMenu\" && ${pkgs.qt6.qttools}/bin/qdbus6 org.kde.KWin /KWin reconfigure";
      };
    };
  };

  services.ratbagd.enable = true;

  environment.systemPackages = with pkgs; [
    mangohud
    protonup-qt
    vesktop
    wine-staging
    winetricks
    piper

    
    (pkgs.writeShellScriptBin "mode-silent" ''
      echo "Deactivating boost CPU..."
      if [ -f /sys/devices/system/cpu/cpufreq/boost ]; then
        echo 0 | sudo tee /sys/devices/system/cpu/cpufreq/boost
      fi
      asusctl profile set quiet
    '')

    (pkgs.writeShellScriptBin "mode-boost" ''
      echo "Activating Boost CPU..."
      if [ -f /sys/devices/system/cpu/cpufreq/boost ]; then
        echo 1 | sudo tee /sys/devices/system/cpu/cpufreq/boost
      fi
      asusctl profile set balanced
    '')
  ];
}
