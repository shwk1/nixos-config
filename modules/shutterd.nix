{ inputs, lib, pkgs, ... }:

let
  shutterd = inputs.shutter.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  # For "shutterd next" in a terminal.
  environment.systemPackages = [ shutterd ];

  # Wallpapers of the shikiri session; Plasma has its own plugin. The key `wallpaper` of shikiri's
  # config.toml has to stay unset, or its swaybg draws there, too.
  systemd.user.services.shutterd = {
    description = "Wallpaper slideshow of the shikiri session";
    wantedBy = [ "shikiri-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = lib.getExe shutterd;
      Restart = "always";
      # Not at once: after a crash of shikiri its socket still accepts connections, but nobody answers.
      RestartSec = 3;
      # shutterd ignores SIGTERM while it waits for such an answer; shikiri waits 5 s at logout.
      TimeoutStopSec = 2;
    };
  };
}
