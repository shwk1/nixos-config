{ config, pkgs, ... }:

{
  # ============================================================================
  # ASUS ROG Strix G16 (G614PR) — Custom daemon (rogd), CLI & ratatui TUI
  # ============================================================================

  # Reemplaza asusd/asusctl por nuestro propio controlador ligero en Rust.
  services.asusd.enable = false;

  # GPU switching daemon. Off: conflicts with the RTX 50 series in Dedicated MUX mode.
  services.supergfxd.enable = false;

  # Avoid power-profile conflicts.
  services.power-profiles-daemon.enable = false;

  services.rogd = {
    enable = true;
    acProfile = "balanced";
    batteryProfile = "quiet";
    chargeLimit = 80;
    remapCopilotToRightCtrl = true;
    m4Keycodes = [ 203 ];
    m5Keycodes = [ 202 ]; # Fn+F4 (Aura key)
    m4Action = "cycle_profile";
    m5Action = "cycle_aura_mode";
  };

  # rog-tui look: Win98 (matches the Plasma Neo-Win98 theme); the public default is "modern".
  home-manager.users.shwki.xdg.configFile."rogd/tui.toml".text = ''
    theme = "win98"
  '';

  # ============================================================================
  # Fan curves (quiet at idle, controlled under load) vía rogctl
  # ============================================================================

  systemd.services.rogd-fan-curves = {
    description = "Apply custom G614PR fan curves via rogctl";
    after = [ "rogd.service" ];
    wants = [ "rogd.service" ];
    partOf = [ "rogd.service" ];
    wantedBy = [ "rogd.service" "multi-user.target" ];
    path = [ config.services.rogd.package pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for _ in $(seq 1 30); do
        [ -S /run/rogd.sock ] && break
        sleep 1
      done
      # Esperar a que el daemon termine de abrir el socket tras un reinicio.
      sleep 1

      fallos=0
      aplica() {
        "$@" || { echo "aviso: falló: $*" >&2; fallos=$((fallos + 1)); }
      }

      # Quiet (silencio real en escritorio ~60-68°C, sin ahogar bajo picos)
      aplica rogctl profile set quiet
      aplica rogctl fan set cpu "30:0,45:0,62:0,70:10,77:25,84:45,90:65,95:85"
      aplica rogctl fan set gpu "30:0,45:0,58:0,66:10,74:25,80:45,84:65,87:85"
      aplica rogctl fan set mid "30:0,45:0,62:0,70:10,77:25,84:45,90:60,95:80"

      # Balanced (diario: sin efecto sierra hasta 68°C, firme bajo carga real)
      aplica rogctl profile set balanced
      aplica rogctl fan set cpu "30:0,45:0,58:5,68:20,76:40,83:60,89:80,94:100"
      aplica rogctl fan set gpu "30:0,45:0,55:0,64:20,72:40,79:65,84:85,87:100"
      aplica rogctl fan set mid "30:0,45:0,58:5,68:18,76:35,83:55,89:75,94:95"

      # Performance (gaming/LLM: menos ruido agudo en 60-75°C, flujo máximo 80°C+)
      aplica rogctl profile set performance
      aplica rogctl fan set cpu "30:0,45:10,58:20,68:35,76:52,83:72,89:88,94:100"
      aplica rogctl fan set gpu "30:0,45:10,55:15,64:30,72:50,79:72,84:90,87:100"
      aplica rogctl fan set mid "30:0,45:10,58:18,68:30,76:48,83:68,89:85,94:100"

      # Boot into Balanced.
      aplica rogctl profile set balanced
      if [ "$fallos" -gt 0 ]; then
        echo "aviso: $fallos llamadas a rogctl fallaron" >&2
      fi
    '';
  };
}
