{ pkgs, config, ... }:

{
  services.xserver.videoDrivers = [ "nvidia" ];

  environment.systemPackages = [
    pkgs.nvtopPackages.full
  ];

  # CUDA commands launched in a user session must ignore the AMD iGPU.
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

    # Only way past the default 65 W. This chassis' SBIOS supports Dynamic
    # Boost and the EC already allows 115 W TGP + 25 W boost. Cost: NVRM/SBIOS
    # noise in the journal.
    dynamicBoost.enable = true;

    # PRIME offload is off: the hardware MUX is in Dedicated mode
    # (AsusMuxDgpu), so every display (eDP and HDMI) hangs off the RTX 5070 Ti.
    # Forcing offload would make Xwayland believe the AMD iGPU (no displays) is
    # primary.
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
