{ config, pkgs, inputs, ... }:

let
  # dwproton (Dawn Winery) is a Proton-CachyOS fork not packaged in nixpkgs.
  # The hash is fetchzip's (unpacked tree, no root directory) and matches the
  # release's official sha512: 7d117a56…e8f3e4.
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

    # programs.steam.extraCompatPackages looks for the "steamcompattool" output.
    outputs = [ "out" "steamcompattool" ];

    installPhase = ''
      runHook preInstall
      echo "dwproton: usar programs.steam.extraCompatPackages" > $out
      mkdir -p $steamcompattool
      ln -s $src/* $steamcompattool/
      # Steam reads a real vdf: copy it and strip the architecture suffix so
      # the dropdown shows "dwproton-11.0-14".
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
    # Stops early buffer release on pointer warps (upstream PR 2620); drop once nixpkgs has gamescope >= 3.17.4.
    package = pkgs.gamescope.overrideAttrs (_: prev: {
      version = "3.17.4";
      src = prev.src.override { hash = "sha256-mdW1r8axYUV5w8s7ylVIdu/aPxE6+o99KKgdNxqp4o8="; };
    });
    enable = true;
    # The wrapper that gives it CAP_SYS_NICE fails inside Steam's sandbox.
    capSysNice = false;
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
      rogctl profile set quiet
    '')

    (pkgs.writeShellScriptBin "mode-boost" ''
      echo "Activating Boost CPU..."
      if [ -f /sys/devices/system/cpu/cpufreq/boost ]; then
        echo 1 | sudo tee /sys/devices/system/cpu/cpufreq/boost
      fi
      rogctl profile set balanced
    '')
  ];
}
