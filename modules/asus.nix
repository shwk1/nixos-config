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
      sleep 5

      # -------------------------------------------------------------
      # QUIET
      # -------------------------------------------------------------
      asusctl profile set quiet
      # CPU: Ventilador apagado hasta los 60°C; subida muy suave
      asusctl fan-curve --mod-profile quiet --fan cpu --data "30c:0%,50c:0%,60c:10%,70c:20%,78c:35%,85c:50%,90c:65%,95c:80%" --enable-fan-curves true || true
      # GPU: Apagado en reposo
      asusctl fan-curve --mod-profile quiet --fan gpu --data "30c:0%,50c:0%,60c:10%,70c:20%,78c:35%,83c:50%,87c:65%,90c:80%" --enable-fan-curves true || true
      # MID: Apagado hasta los 75°C para evitar ruidos de alta frecuencia
      asusctl fan-curve --mod-profile quiet --fan mid --data "30c:0%,55c:0%,65c:0%,75c:15%,82c:25%,87c:40%,90c:50%,95c:65%" --enable-fan-curves true || true

      # -------------------------------------------------------------
      # BALANCED
      # -------------------------------------------------------------
      asusctl profile set balanced
      # CPU: Progresivo; solo ruge si pasa de 85°C
      asusctl fan-curve --mod-profile balanced --fan cpu --data "30c:0%,45c:0%,55c:10%,65c:20%,75c:30%,82c:45%,90c:70%,95c:85%" --enable-fan-curves true || true
      # GPU: Aceleración controlada
      asusctl fan-curve --mod-profile balanced --fan gpu --data "30c:0%,45c:0%,55c:10%,65c:20%,75c:30%,80c:45%,85c:65%,87c:85%" --enable-fan-curves true || true
      # MID: Asistencia secundaria solo cuando hay calor acumulado sostenido
      asusctl fan-curve --mod-profile balanced --fan mid --data "30c:0%,50c:0%,60c:0%,70c:15%,78c:25%,85c:40%,90c:60%,95c:75%" --enable-fan-curves true || true

      # -------------------------------------------------------------
      # PERFORMANCE
      # -------------------------------------------------------------
      asusctl profile set performance
      # CPU: Base en 25% a partir de 55°C, evitando el pico de 5700 RPM a 79°C
      asusctl fan-curve --mod-profile performance --fan cpu --data "30c:0%,45c:15%,55c:25%,65c:35%,75c:45%,83c:60%,90c:80%,95c:95%" --enable-fan-curves true || true
      # GPU
      asusctl fan-curve --mod-profile performance --fan gpu --data "30c:0%,45c:15%,55c:25%,65c:35%,75c:45%,80c:60%,85c:80%,87c:95%" --enable-fan-curves true || true
      # MID: Limitado al 75% máximo para evitar el silbido de 6800 RPM
      asusctl fan-curve --mod-profile performance --fan mid --data "30c:0%,45c:0%,55c:15%,65c:20%,75c:30%,83c:45%,90c:65%,95c:75%" --enable-fan-curves true || true

      # Fijar Balanced como perfil predeterminado de inicio
      asusctl profile set balanced
    '';
  };
}
