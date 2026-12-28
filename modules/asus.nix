{ config, lib, pkgs, ... }:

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
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      set -euo pipefail

      rogctl=${lib.escapeShellArg "${config.services.rogd.package}/bin/rogctl"}
      sleep_bin=${lib.escapeShellArg "${pkgs.coreutils}/bin/sleep"}

      # Esperar a que rogd responda por el socket (garantiza que ya aplicó acProfile/batteryProfile).
      daemon_listo=0
      for ((i = 1; i <= 30; i++)); do
        if [ -S /run/rogd.sock ] && "$rogctl" rules >/dev/null 2>&1; then
          daemon_listo=1
          break
        fi
        "$sleep_bin" 1
      done
      if [ "$daemon_listo" -ne 1 ]; then
        echo "error: rogd no respondió en /run/rogd.sock tras 30s" >&2
        exit 1
      fi

      perfil_por_energia() {
        local ac_online="" supply type scope
        for supply in /sys/class/power_supply/*; do
          [ -r "$supply/type" ] || continue
          type=""
          read -r type < "$supply/type" 2>/dev/null || [ -n "$type" ] || continue
          [ "$type" = "Mains" ] || continue
          if [ -r "$supply/scope" ]; then
            scope=""
            read -r scope < "$supply/scope" 2>/dev/null || true
            [ "$scope" = "Device" ] && continue
          fi
          if [ -r "$supply/online" ]; then
            read -r ac_online < "$supply/online" 2>/dev/null || true
            [ -n "$ac_online" ] && break
          fi
        done
        if [ -z "$ac_online" ] && [ -r /sys/class/power_supply/ADP0/online ]; then
          read -r ac_online < /sys/class/power_supply/ADP0/online 2>/dev/null || true
        fi
        if [ "$ac_online" = "0" ]; then
          printf '%s\n' ${lib.escapeShellArg config.services.rogd.batteryProfile}
        else
          printf '%s\n' ${lib.escapeShellArg config.services.rogd.acProfile}
        fi
      }

      # Conservar el perfil activo previo; si la consulta falla, derivarlo del estado AC/batería.
      perfil_final="$("$rogctl" profile get 2>/dev/null || true)"
      case "$perfil_final" in
        quiet|balanced|performance) ;;
        *) perfil_final="$(perfil_por_energia)" ;;
      esac

      fallos=0
      aplica() {
        if ! "$@"; then
          echo "aviso: falló: $*" >&2
          fallos=$((fallos + 1))
        fi
      }

      # Quiet (silencio real en escritorio ~60-68°C, sin ahogar bajo picos)
      aplica "$rogctl" profile set quiet
      aplica "$rogctl" fan set cpu "30:0,45:0,62:0,70:10,77:25,84:45,90:65,95:85"
      aplica "$rogctl" fan set gpu "30:0,45:0,58:0,66:10,74:25,80:45,84:65,87:85"
      aplica "$rogctl" fan set mid "30:0,45:0,62:0,70:10,77:25,84:45,90:60,95:80"

      # Balanced (diario: sin efecto sierra hasta 68°C, firme bajo carga real)
      aplica "$rogctl" profile set balanced
      aplica "$rogctl" fan set cpu "30:0,45:0,58:5,68:20,76:40,83:60,89:80,94:100"
      aplica "$rogctl" fan set gpu "30:0,45:0,55:0,64:20,72:40,79:65,84:85,87:100"
      aplica "$rogctl" fan set mid "30:0,45:0,58:5,68:18,76:35,83:55,89:75,94:95"

      # Performance (gaming/LLM: menos ruido agudo en 60-75°C, flujo máximo 80°C+)
      aplica "$rogctl" profile set performance
      aplica "$rogctl" fan set cpu "30:0,45:10,58:20,68:35,76:52,83:72,89:88,94:100"
      aplica "$rogctl" fan set gpu "30:0,45:10,55:15,64:30,72:50,79:72,84:90,87:100"
      aplica "$rogctl" fan set mid "30:0,45:10,58:18,68:30,76:48,83:68,89:85,94:100"

      # Restaurar el perfil activo previo (o el correspondiente a AC/batería).
      aplica "$rogctl" profile set "$perfil_final"
      if [ "$fallos" -gt 0 ]; then
        echo "error: $fallos llamadas a rogctl fallaron" >&2
        exit 1
      fi
    '';
  };
}
