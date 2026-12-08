{ config, pkgs, ... }:

{
  # ============================================================================
  # ASUS ROG Strix G16 (G614PR) — Custom daemon (rog-g614d), CLI & ratatui TUI
  # ============================================================================

  # Reemplaza asusd/asusctl por nuestro propio controlador ligero en Rust.
  services.asusd.enable = false;

  # GPU switching daemon. Off: conflicts with the RTX 50 series in Dedicated MUX mode.
  services.supergfxd.enable = false;

  # Avoid power-profile conflicts.
  services.power-profiles-daemon.enable = false;

  services.rog-g614 = {
    enable = true;
    acProfile = "balanced";
    batteryProfile = "quiet";
    chargeLimit = 80;
    remapCopilotToRightCtrl = true;
    m4Keycodes = [ 203 ];
    m5Keycodes = [ ];
    m4Action = "cycle_profile";
    m5Action = "none";
  };

  # ============================================================================
  # Fan curves (quiet at idle, controlled under load) vía rogctl
  # ============================================================================

  systemd.services.rog-g614-fan-curves = {
    description = "Apply custom G614PR fan curves via rogctl";
    after = [ "rog-g614d.service" ];
    wants = [ "rog-g614d.service" ];
    wantedBy = [ "multi-user.target" ];
    path = [ config.services.rog-g614.package pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for _ in $(seq 1 30); do
        [ -S /run/rog-g614d.sock ] && break
        sleep 1
      done

      fallos=0
      aplica() {
        "$@" || { echo "aviso: falló: $*" >&2; fallos=$((fallos + 1)); }
      }

      # Quiet
      aplica rogctl profile set quiet
      aplica rogctl fan set cpu "30:0,45:0,55:10,65:20,75:35,82:50,88:65,93:80"
      aplica rogctl fan set gpu "30:0,45:0,55:10,65:20,75:35,80:50,85:65,87:80"
      aplica rogctl fan set mid "30:0,45:15,55:25,65:35,75:50,82:65,87:75,92:85"

      # Balanced
      aplica rogctl profile set balanced
      aplica rogctl fan set cpu "30:0,45:0,55:10,65:25,75:45,82:65,88:85,93:100"
      aplica rogctl fan set gpu "30:0,45:0,55:0,65:25,75:50,80:70,85:85,87:100"
      aplica rogctl fan set mid "30:0,45:0,55:15,65:25,72:45,80:65,85:80,90:95"

      # Performance
      aplica rogctl profile set performance
      aplica rogctl fan set cpu "30:0,45:20,55:30,65:45,75:60,83:75,90:90,95:100"
      aplica rogctl fan set gpu "30:0,45:20,55:30,65:45,75:60,80:75,85:90,87:100"
      aplica rogctl fan set mid "30:0,45:25,55:35,65:50,75:65,83:80,90:90,95:100"

      # Boot into Balanced.
      aplica rogctl profile set balanced
      if [ "$fallos" -gt 0 ]; then
        echo "aviso: $fallos llamadas a rogctl fallaron" >&2
      fi
    '';
  };
}
