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

    dynamicBoost.enable = true;

    prime = {
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };

      amdgpuBusId = "PCI:106:0:0";
      nvidiaBusId = "PCI:1:0:0";
    };
  };
}
