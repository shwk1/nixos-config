{ config, pkgs, inputs, ... }:

{
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;

    extraCompatPackages = [
      pkgs.proton-ge-bin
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
