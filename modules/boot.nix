{ config, pkgs, lib, ... }:

{
  boot.kernelParams = [
    # --- Video & Display ---
    "nvidia-drm.modeset=1"
    "nvidia-drm.fbdev=1"
    "nvidia.NVreg_TemporaryFilePath=/var/tmp"
    "amd_pstate=active"

    # --- CUDA / LLM stability ---
    "nvidia_uvm.uvm_disable_hmm=1"

    # --- ASUS & HID quirks ---
    "initcall_blacklist=acpi_cpufreq"
    "asus_wmi.fnlock_default=1"
    "usbhid.quirks=0x0B05:0x19B6:0x40"
    "hid_asus.report_size_check=0"
    "snd_hda_intel.model=asus-g713"
    "usbcore.autosuspend=-1"

    # --- Hardware stability ---
    # acpi_enforce_resources=lax is omitted: it collides with the ASUS thermal EC.
    "processor.max_cstate=1"
    "idle=nomwait"
    "iommu=pt"
    "tsc=reliable"
    "clocksource=tsc"
    "quiet"
  ];

  # sp5100_tco and amdgpu/amdkfd are blacklisted: the MUX runs in Dedicated NVIDIA mode.
  boot.blacklistedKernelModules = [
    "sp5100_tco"
    "amdgpu"
    "amdkfd"
  ];

  boot.initrd.kernelModules = [
    # amdgpu is not loaded in initrd: the MUX routes the displays to NVIDIA.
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
    "ath12k" # Qualcomm QCNCM865 (Wi-Fi 7 / FastConnect 7800)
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

  # Level 4 keeps NVIDIA Xid errors and PCIe failures in the journal.
  boot.consoleLogLevel = 4;
  boot.initrd.verbose = false;
}
