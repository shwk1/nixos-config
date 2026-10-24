{ config, pkgs, lib, ... }:

{
boot.kernelParams = [
    # --- Video & Display ---
    "nvidia-drm.modeset=1"
    "nvidia-drm.fbdev=1"
    "nvidia.NVreg_TemporaryFilePath=/var/tmp"
    "amd_pstate=active"

    # --- Estabilidad CUDA / LLM ---
    "nvidia_uvm.uvm_disable_hmm=1"

    # --- ASUS & HID Quirks ---
    "initcall_blacklist=acpi_cpufreq"
    "asus_wmi.fnlock_default=1"
    "usbhid.quirks=0x0B05:0x19B6:0x40"
    "hid_asus.report_size_check=0"
    "snd_hda_intel.model=asus-g713"
    "usbcore.autosuspend=-1"

    # --- Estabilidad de Hardware ---
    # Se elimina acpi_enforce_resources=lax porque causa colisiones con el EC térmico de ASUS
    "processor.max_cstate=1"
    "idle=nomwait"
    "iommu=pt"
    "tsc=reliable"
    "clocksource=tsc"
    "quiet"
  ];

  # Bloqueamos sp5100_tco y amdgpu/amdkfd (ya que el MUX físico está en modo Dedicated NVIDIA)
  boot.blacklistedKernelModules = [
    "sp5100_tco"
    "amdgpu"
    "amdkfd"
  ];

  boot.initrd.kernelModules = [
    # Se retira "amdgpu" del initrd porque el MUX está en AsusMuxDgpu (pantallas en NVIDIA)
    "nvidia"
    "nvidia_modeset"
    "nvidia_uvm"
    "nvidia_drm"
    "r8169"
    "snd_usb_audio"
  ];

  boot.kernelModules = [
    "asus-nb-wmi"
    "asus-wmi"
    "ntsync"
    "ath12k" # Driver Qualcomm QCNCM865 (Wi-Fi 7 / FastConnect 7800)
  ];

  boot.initrd.availableKernelModules = [
    "snd_usb_audio"
    "uas"
    "nvme"
    "xhci_pci"
  ];

  boot.loader = {
    efi.canTouchEfiVariables = true;
    grub = {
      enable = true;
      device = "nodev";
      efiSupport = true;
      useOSProber = false;
      configurationLimit = 10;
      theme = lib.mkForce ../MilkGrub;
      gfxmodeEfi = "1920x1200";
    };
    systemd-boot.enable = false;
  };

  boot.kernelPackages = pkgs.linuxPackages_zen;

  # Nivel 4 permite registrar errores Xid de NVIDIA y fallos PCIe en journalctl
  boot.consoleLogLevel = 4;
  boot.initrd.verbose = false;
}
