{ config, pkgs, ... }:

{
  # ============================================================================
  # ASUS services and MUX switch
  # ============================================================================

  # Main ASUS daemon: fan curves, profiles and RGB.
  services.asusd = {
    enable = true;
  };

  # GPU switching daemon. Off: it conflicts with the RTX 50 series in Dedicated MUX mode.
  services.supergfxd.enable = false;
  # systemd.services.supergfxd.path = [ pkgs.pciutils ];

  # Avoid power-profile conflicts.
  services.power-profiles-daemon.enable = false;

  # ============================================================================
  # System packages
  # ============================================================================

  environment.systemPackages = with pkgs; [
    asusctl      # CLI and rog-control-center
    supergfxctl  # MUX switch control
  ];

  # ============================================================================
  # Fan curves (quiet at idle, controlled under load)
  # ============================================================================

  systemd.services.asusctl-persistence = {
    after = [ "graphical.target" "asusd.service" ];
    wantedBy = [ "graphical.target" ];
    path = [ pkgs.asusctl pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      # `after=` orders units but does not wait for asusd to be ready; without
      # this poll asusctl fails and the old `|| true` hid it.
      for _ in $(seq 1 30); do
        ${pkgs.systemd}/bin/systemctl is-active --quiet asusd.service && break
        sleep 1
      done

      fallos=0
      aplica() {
        "$@" || { echo "aviso: falló: $*" >&2; fallos=$((fallos + 1)); }
      }

      # -------------------------------------------------------------------------
      # Quiet
      # -------------------------------------------------------------------------
      asusctl profile set quiet
      # CPU: silent at idle, gentle ramp-up.
      aplica asusctl fan-curve --mod-profile quiet --fan cpu --data "30c:0%,45c:0%,55c:10%,65c:20%,75c:35%,82c:50%,88c:65%,93c:80%" --enable-fan-curve true
      # GPU: off at idle.
      aplica asusctl fan-curve --mod-profile quiet --fan gpu --data "30c:0%,45c:0%,55c:10%,65c:20%,75c:35%,80c:50%,85c:65%,87c:80%" --enable-fan-curve true
      # MID: keeps VRMs cool even in quiet mode.
      aplica asusctl fan-curve --mod-profile quiet --fan mid --data "30c:0%,45c:15%,55c:25%,65c:35%,75c:50%,82c:65%,87c:75%,92c:85%" --enable-fan-curve true
      aplica asusctl fan-curve --mod-profile quiet --enable-fan-curves true

      # -------------------------------------------------------------------------
      # Balanced (aggressive on MID to protect VRMs and GDDR7)
      # -------------------------------------------------------------------------
      asusctl profile set balanced
      # CPU: progressive; firm response from 65C.
      aplica asusctl fan-curve --mod-profile balanced --fan cpu --data "30c:0%,45c:10%,55c:20%,65c:35%,75c:60%,82c:80%,88c:92%,93c:100%" --enable-fan-curve true
      # GPU: protects the RTX 5070 Ti hotspot and GDDR7.
      aplica asusctl fan-curve --mod-profile balanced --fan gpu --data "30c:0%,45c:10%,55c:20%,65c:40%,75c:65%,80c:85%,85c:95%,87c:100%" --enable-fan-curve true
      # MID (VRMs, inductors, GDDR7): active from 40C to avoid heat soak and EC shutdown.
      aplica asusctl fan-curve --mod-profile balanced --fan mid --data "30c:0%,40c:15%,50c:25%,60c:40%,70c:60%,78c:75%,85c:85%,90c:95%" --enable-fan-curve true
      aplica asusctl fan-curve --mod-profile balanced --enable-fan-curves true

      # -------------------------------------------------------------------------
      # Performance (maximum cooling for sustained GPU/LLM load)
      # -------------------------------------------------------------------------
      asusctl profile set performance
      # CPU: high continuous airflow.
      aplica asusctl fan-curve --mod-profile performance --fan cpu --data "30c:0%,45c:20%,55c:30%,65c:45%,75c:60%,83c:75%,90c:90%,95c:100%" --enable-fan-curve true
      # GPU.
      aplica asusctl fan-curve --mod-profile performance --fan gpu --data "30c:0%,45c:20%,55c:30%,65c:45%,75c:60%,80c:75%,85c:90%,87c:100%" --enable-fan-curve true
      # MID: maximum heat evacuation from VRMs and VRAM.
      aplica asusctl fan-curve --mod-profile performance --fan mid --data "30c:0%,45c:25%,55c:35%,65c:50%,75c:65%,83c:80%,90c:90%,95c:100%" --enable-fan-curve true
      aplica asusctl fan-curve --mod-profile performance --enable-fan-curves true

      # Boot into Balanced.
      asusctl profile set balanced
      if [ "$fallos" -gt 0 ]; then
        echo "aviso: $fallos llamadas a asusctl fallaron (revisa asusd y el modelo)" >&2
      fi
    '';
  };
}
