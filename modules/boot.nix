{ config, pkgs, lib, ... }:

{
  boot.kernelParams = [
    # --- Video & Display ---
    "nvidia-drm.modeset=1"
    "nvidia.NVreg_PreserveVideoMemoryAllocations=1"
    "nvidia-drm.fbdev=1"
    "amd_pstate=active"

    # --- ASUS & HID Quirks ---
    "initcall_blacklist=acpi_cpufreq"
    "asus_wmi.fnlock_default=1"
    "asus_nb_wmi.throttle_thermal_policy=1"
    "usbhid.quirks=0x0B05:0x19B6:0x40"
    "hid_asus.report_size_check=0"
    "snd_hda_intel.model=asus-g713"
    "usbcore.autosuspend=-1"

    # --- Estabilidad de Hardware (Crítico) ---
    "acpi_enforce_resources=lax"
    "pcie_aspm=off"
    "pci=realloc"
    "pcie_ports=native"
    "pci=nommconf"
    "processor.max_cstate=5"
    # "pci=noaer"
  ];

  boot.initrd.kernelModules = [
    "nvidia"
    "nvidia_modeset"
    "nvidia_uvm"
    "nvidia_drm"
    "r8169"
    "snd_usb_audio"
    "mt7921e" # Driver Mediatek (Tarjeta de Red)
  ];

  boot.kernelModules = [
    "asus-nb-wmi"
    "asus-wmi"
    "ntsync"
    "mt7921e"
  ];

  # Prevenir congelamiento de enlaces PCIe / ahorro agresivo en tarjeta MediaTek MT7922
  boot.extraModprobeConfig = ''
    options mt7921e disable_aspm=y
  '';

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
      useOSProber = true;
      configurationLimit = 10;
      theme = lib.mkForce ../MilkGrub;
      gfxmodeEfi = "1920x1200";
    };
    systemd-boot.enable = false;
  };

  boot.kernelPackages = pkgs.linuxPackages_zen;
  boot.consoleLogLevel = 0;
  boot.initrd.verbose = false;
}
