{ config, pkgs, lib, ... }:

{
  boot.kernelParams = [
    # --- Video & Display ---
    "nvidia-drm.modeset=1"
    # nvidia-drm.fbdev=1 removed 2026-11-05: letting nvidia-drm take over the
    # framebuffer console is a known source of failed atomic commits on this
    # GPU. The greeter now runs weston, so nothing needs fbdev anymore.
    "nvidia.NVreg_TemporaryFilePath=/var/tmp"
    # amd_pstate=active is already set by nixos-hardware common-cpu-amd-pstate.

    # --- CUDA / LLM stability ---
    "nvidia_uvm.uvm_disable_hmm=1"

    # --- ASUS & HID quirks ---
    "initcall_blacklist=acpi_cpufreq"
    "asus_wmi.fnlock_default=1"
    "usbhid.quirks=0x0B05:0x19B6:0x40"
    "usbcore.autosuspend=-1"

    # --- Hardware stability ---
    # acpi_enforce_resources=lax is omitted: it collides with the ASUS thermal EC.
    # ASPM: pcie_aspm=off only stopped the kernel from managing ASPM; it never
    # cleared the L1 the firmware left in LnkCtl (2026-11-20: 12 devices still
    # read "ASPM L1 Enabled", Wi-Fi and both NVMe links among them). The policy
    # disables it whenever the ACPI _OSC hands control over; pcie-aspm-off below
    # forces the register writes for the case where it does not.
    "pcie_aspm.policy=performance"
    "processor.max_cstate=1"
    "idle=nomwait"
    "iommu=pt"
    # No cma= pool: the ath12k "qmi dma allocation failed (7274496 B)" is
    # benign. The driver answers "will try later with small size" and recovers
    # on its own, in every boot and on every kernel checked (6.x through 7.3.1).
    "tsc=reliable"
    "clocksource=tsc"
    "quiet"

    # --- Crash diagnosis (temporary: remove once the case is closed) ---
    # panic=10: a detected panic reboots in 10s instead of hanging silent.
    # pstore is NOT a safety net here: this board has no ACPI ERST table, so an
    # efi_pstore record cannot survive a reset (kdump below is the real capture).
    "panic=10"
    # NVMe APST off: the ASPM hypothesis did not fix the freezes, and QLC drives
    # without DRAM keep their own aggressive power states.
    "nvme_core.default_ps_max_latency_us=0"
  ];

  # Turn stalls into panics so they get captured instead of hanging silently.
  # softlockup/hung_task cover I/O stalls (thread in D state), which hardlockup misses.
  boot.kernel.sysctl."kernel.hardlockup_panic" = 1;
  boot.kernel.sysctl."kernel.softlockup_panic" = 1;
  boot.kernel.sysctl."kernel.hung_task_panic" = 1;

  # The kernel won the _OSC negotiation but doesn't get ASPM in its control set,
  # so pcie_aspm.policy=performance is the one doing the work today (2026-11-20:
  # every link reads L0-only after a reboot). This unit is the backstop for the
  # case where the firmware re-enables L1 before the kernel program the links:
  # it writes LnkCtl directly, bits [1:0] = 0b00 is "ASPM Disabled" (L0 only).
  # It always logs a summary so an empty journal never reads as "did it run?".
  systemd.services.pcie-aspm-off = {
    description = "Clear the PCIe ASPM bits in LnkCtl (L0 only)";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    path = [ pkgs.pciutils pkgs.gnugrep pkgs.coreutils ];
    script = ''
      seen=0
      cleared=0
      for dev in $(lspci -D | cut -d' ' -f1); do
        lspci -D -s "$dev" -vv 2>/dev/null | grep -q "LnkCtl:.*ASPM" || continue
        cur=$(setpci -s "$dev" CAP_EXP+0x10.w 2>/dev/null) || continue
        [ -n "$cur" ] || continue
        seen=$((seen + 1))
        want=$(printf '%04x' $(( 0x$cur & ~3 )))
        [ "$cur" = "$want" ] && continue
        if setpci -s "$dev" CAP_EXP+0x10.w=$want 2>/dev/null; then
          cleared=$((cleared + 1))
          echo "ASPM off: $dev $cur -> $want"
        else
          echo "ASPM off FAILED: $dev $cur" >&2
        fi
      done
      echo "ASPM: $seen links expose an ASPM control, cleared $cleared here"
    '';
  };

  # kdump: the crashkernel keeps a tiny kernel and the dump in RAM across the panic.
  # Panic capture cannot rely on a screen here: nvidia-drm has no DRM panic
  # renderer and the crash kernel asks for a VGA text console this laptop does
  # not have, so a panic shows nothing at all. 512M was also smaller than the
  # real initrd (113M compressed), so the crash kernel never reached userspace;
  # 2G is the usual reservation for a 38G machine.
  boot.crashDump.enable = true;
  boot.crashDump.reservedMemory = "2G";
  # The crash kernel gets only these params, not the normal boot line. The root
  # spec stays: on 28-10 stage-1 found the root without it, but nothing guarantees
  # that fallback, and landing in an invisible shell_on_fail is the worst outcome
  # here. The mask drops the second NVMe, which does not answer after the reset
  # and is the best candidate for killing the crash boot.
  boot.crashDump.kernelParams = [
    "1"
    "boot.shell_on_fail"
    "root=fstab"
    "console=tty0"
    "systemd.mask=mnt-data.mount"
  ];

  # Only runs in the crash kernel. It cannot wait for local-fs.target: on 28-10
  # the crash kernel reached Rescue Mode and then stopped with no /var/crash, so
  # this runs as soon as systemd has the root read-write and before any other
  # filesystem is mounted. nixpkgs here has no makedumpfile, so the dump is the
  # full sparse copy: holes keep it down to a few GB instead of all 38.
  systemd.services.save-vmcore = {
    description = "Save /proc/vmcore from the crash kernel";
    wantedBy = [ "sysinit.target" ];
    after = [ "systemd-remount-fs.service" "systemd-journald.socket" ];
    before = [ "local-fs.target" ];
    unitConfig = {
      DefaultDependencies = false;
      ConditionPathExists = "/proc/vmcore";
    };
    path = [ pkgs.coreutils ];
    script = ''
      mkdir -p /var/crash
      cp --sparse=always /proc/vmcore /var/crash/vmcore
      sync
    '';
    serviceConfig = {
      Type = "oneshot";
      ExecStopPost = "${config.systemd.package}/bin/systemctl reboot";
    };
  };

  # journald: fsync every 10s; the 5 min default loses the journal tail on a freeze.
  services.journald.settings.Journal.SyncIntervalSec = "10s";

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
    "ath12k_wifi7" # Qualcomm QCNCM865 (Wi-Fi 7 / FastConnect 7800)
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
      memtest86.enable = true;
    };
    systemd-boot.enable = false;
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;

  # Level 4 keeps NVIDIA Xid errors and PCIe failures in the journal.
  boot.consoleLogLevel = 4;
}
