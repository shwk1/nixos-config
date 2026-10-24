{ config, pkgs, ... }:

{
  # =================================================================
  # SERVICIOS ASUS Y MUX SWITCH
  # =================================================================

  # Demonio principal de ASUS (control de ventiladores, perfiles y RGB)
  services.asusd = {
    enable = true;
  };

  # Demonio para conmutación de GPU (supergfxd)
  services.supergfxd.enable = false; # Desactivado por conflicto con RTX serie 50 en modo Dedicated MUX
  # systemd.services.supergfxd.path = [ pkgs.pciutils ];

  # Evitar conflictos de perfiles de energía
  services.power-profiles-daemon.enable = false;

  # =================================================================
  # PAQUETES DE SISTEMA
  # =================================================================

  environment.systemPackages = with pkgs; [
    asusctl      # Contiene la CLI y el ejecutable 'rog-control-center'
    supergfxctl  # Control del MUX switch
  ];

  # =================================================================
  # FAN CURVES EQUILIBRADAS (SILENCIOSAS EN REPOSO Y CONTROLADAS EN CARGA)
  # =================================================================

  systemd.services.asusctl-persistence = {
    after = [ "graphical.target" "asusd.service" ];
    wantedBy = [ "graphical.target" ];
    path = [ pkgs.asusctl pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      # `after=` ordena, pero no espera a que asusd termine de arrancar: sin él,
      # asusctl falla y los `|| true` de antes lo escondían.
      for _ in $(seq 1 30); do
        ${pkgs.systemd}/bin/systemctl is-active --quiet asusd.service && break
        sleep 1
      done

      fallos=0
      aplica() {
        "$@" || { echo "aviso: falló: $*" >&2; fallos=$((fallos + 1)); }
      }

      # -------------------------------------------------------------
      # QUIET
      # -------------------------------------------------------------
      asusctl profile set quiet
      # CPU: Silencioso en reposo, subida suave
      aplica asusctl fan-curve --mod-profile quiet --fan cpu --data "30c:0%,45c:0%,55c:10%,65c:20%,75c:35%,82c:50%,88c:65%,93c:80%" --enable-fan-curve true
      # GPU: Apagado en reposo
      aplica asusctl fan-curve --mod-profile quiet --fan gpu --data "30c:0%,45c:0%,55c:10%,65c:20%,75c:35%,80c:50%,85c:65%,87c:80%" --enable-fan-curve true
      # MID: Evita acumulacion termica en VRMs incluso en modo silencioso
      aplica asusctl fan-curve --mod-profile quiet --fan mid --data "30c:0%,45c:15%,55c:25%,65c:35%,75c:50%,82c:65%,87c:75%,92c:85%" --enable-fan-curve true
      aplica asusctl fan-curve --mod-profile quiet --enable-fan-curves true

      # -------------------------------------------------------------
      # BALANCED (Agresivo en el MID para proteger VRMs y GDDR7)
      # -------------------------------------------------------------
      asusctl profile set balanced
      # CPU: Progresivo; respuesta firme desde 65°C
      aplica asusctl fan-curve --mod-profile balanced --fan cpu --data "30c:0%,45c:10%,55c:20%,65c:35%,75c:60%,82c:80%,88c:92%,93c:100%" --enable-fan-curve true
      # GPU: Protege el hotspot de la RTX 5070 Ti y la GDDR7
      aplica asusctl fan-curve --mod-profile balanced --fan gpu --data "30c:0%,45c:10%,55c:20%,65c:40%,75c:65%,80c:85%,85c:95%,87c:100%" --enable-fan-curve true
      # MID (VRMs, inductores y GDDR7): Agresivo y activo desde 40°C para evitar heat soak y corte del EC
      aplica asusctl fan-curve --mod-profile balanced --fan mid --data "30c:0%,40c:15%,50c:25%,60c:40%,70c:60%,78c:75%,85c:85%,90c:95%" --enable-fan-curve true
      aplica asusctl fan-curve --mod-profile balanced --enable-fan-curves true

      # -------------------------------------------------------------
      # PERFORMANCE (Maxima refrigeracion para cargas sostenidas de GPU/LLM)
      # -------------------------------------------------------------
      asusctl profile set performance
      # CPU: Flujo alto continuo
      aplica asusctl fan-curve --mod-profile performance --fan cpu --data "30c:0%,45c:20%,55c:30%,65c:45%,75c:60%,83c:75%,90c:90%,95c:100%" --enable-fan-curve true
      # GPU
      aplica asusctl fan-curve --mod-profile performance --fan gpu --data "30c:0%,45c:20%,55c:30%,65c:45%,75c:60%,80c:75%,85c:90%,87c:100%" --enable-fan-curve true
      # MID: Maxima evacuacion termica en VRMs y VRAM sin silbidos extremos
      aplica asusctl fan-curve --mod-profile performance --fan mid --data "30c:0%,45c:25%,55c:35%,65c:50%,75c:65%,83c:80%,90c:90%,95c:100%" --enable-fan-curve true
      aplica asusctl fan-curve --mod-profile performance --enable-fan-curves true

      # Fijar Balanced como perfil predeterminado de inicio
      asusctl profile set balanced
      if [ "$fallos" -gt 0 ]; then
        echo "aviso: $fallos llamadas a asusctl fallaron (revisa asusd y el modelo)" >&2
      fi
    '';
  };
}
