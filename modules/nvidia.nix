{ pkgs, config, lib, ... }:

let
  nvidia-offload = pkgs.writeShellScriptBin "nvidia-offload" ''
    export __NV_PRIME_RENDER_OFFLOAD=1
    export __NV_PRIME_RENDER_OFFLOAD_PROVIDER=NVIDIA-G0
    export __GLX_VENDOR_LIBRARY_NAME=nvidia
    export __VK_LAYER_NV_optimus=NVIDIA_only
    exec "$@"
  '';
in
{
  services.xserver.videoDrivers = ["nvidia"];

  environment.systemPackages = [
    nvidia-offload
    pkgs.nvtopPackages.full
  ];

  hardware.graphics.enable = true;

  hardware.nvidia = {

    package = config.boot.kernelPackages.nvidiaPackages.production;

    open = true;
    nvidiaPersistenced = true;
    modesetting.enable = true;

    powerManagement = {
      enable = true;
      finegrained = false;
    };

    # Desactivado: El control térmico y TDP en ASUS ROG lo gestiona el EC/firmware vía asusd.
    # nvidia-powerd falla y satura el bus con errores de SBIOS en este chasis.
    dynamicBoost.enable = false;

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
