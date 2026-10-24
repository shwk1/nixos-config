{ pkgs, config, ... }:

{
  services.xserver.videoDrivers = [ "nvidia" ];

  environment.systemPackages = [
    pkgs.nvtopPackages.full
  ];

  # Asegura que los comandos de CUDA lanzados en sesión de usuario ignoren la iGPU AMD
  environment.sessionVariables = {
    CUDA_VISIBLE_DEVICES = "0";
    CUDA_MODULE_LOADING = "EAGER";
  };

  hardware.graphics.enable = true;

  hardware.nvidia = {
    package = config.boot.kernelPackages.nvidiaPackages.stable;

    open = true;
    nvidiaPersistenced = true;
    modesetting.enable = true;

    powerManagement = {
      enable = true;
      finegrained = false;
    };

    # Activado: es la única vía para pasar de los 65 W por defecto. El SBIOS de este
    # chasis soporta Dynamic Boost («Notebook Dynamic Boost: Supported») y el EC ya
    # concede 115 W de TGP + 25 W de boost. Coste asumido: ruido NVRM/SBIOS en el journal.
    dynamicBoost.enable = true;

    # PRIME Offload: Desactivado porque el MUX Switch físico del portátil está configurado
    # en modo Dedicated (AsusMuxDgpu). En este modo, todas las pantallas (eDP y HDMI) están
    # conectadas exclusivamente a la GPU NVIDIA RTX 5070 Ti. Forzar offload confunde a
    # Xwayland haciéndole creer que la AMD iGPU (sin pantallas conectadas) es la primaria.
    prime = {
      offload = {
        enable = false;
        enableOffloadCmd = false;
      };

      amdgpuBusId = "PCI:106:0:0";
      nvidiaBusId = "PCI:1:0:0";
    };
  };
}
