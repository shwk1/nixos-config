{ config, pkgs, lib, ... }:

let
  grubNeoWin98Theme = pkgs.runCommand "grub-neo-win98-theme" {
    nativeBuildInputs = [
      (pkgs.python3.withPackages (p: [ p.pillow ]))
      pkgs.grub2
    ];
  } ''
    mkdir -p "$out"
    fontOtf="${pkgs.nerd-fonts.departure-mono}/share/fonts/opentype/NerdFonts/DepartureMono/DepartureMonoNerdFont-Regular.otf"
    grub-mkfont -s 16 -o "$out/departure_16.pf2" "$fontOtf"
    grub-mkfont -s 14 -o "$out/departure_14.pf2" "$fontOtf"
    python3 ${./grub-neo-win98/build-theme.py} \
      ${./wallpapers/grub-wallpaper.jpg} \
      "$fontOtf" \
      "$out"
  '';

  # The GRUB console keeps this font: Stylix would take the monospace font of the desktop.
  grubFont = pkgs.runCommand "grub-departure-mono.pf2" { nativeBuildInputs = [ pkgs.grub2 ]; } ''
    grub-mkfont -s 10 -o "$out" ${pkgs.nerd-fonts.departure-mono}/share/fonts/opentype/NerdFonts/DepartureMono/DepartureMonoNerdFont-Regular.otf
  '';
in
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
    #"processor.max_cstate=1"
    #"idle=nomwait"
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

  # `all` was 0 while the per-interface default was already 2, which made the
  # effective policy depend on which interface a packet came in on. Loose (2)
  # instead of strict (1): with tailscale0 plus wlan0 there is asymmetric
  # routing, and strict would drop the tailnet path we do use.
  boot.kernel.sysctl."net.ipv4.conf.all.rp_filter" = 2;
  boot.kernel.sysctl."net.ipv4.conf.default.rp_filter" = 2;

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
  # 2026-11-23: off. The crash kernel hangs mounting the root btrfs (journal of
  # boot -2: "first mount of filesystem" and nothing more), so it never writes a
  # dump and the machine stays in rescue instead of rebooting on panic. The
  # improved chain below is kept, inert, to re-enable it if the hang cause is
  # ever found.
  boot.crashDump.enable = false;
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

  # /var/crash must exist before the crash kernel tries to write into it.
  # 2026-11-23: the 28-10 attempt died before creating the directory, so the
  # dump had nowhere to land even though the kexec itself worked.
  systemd.tmpfiles.rules = [ "d /var/crash 0755 root root -" ];

  # Only runs in the crash kernel. It cannot wait for local-fs.target: it runs as
  # soon as systemd has the root read-write and before any other filesystem is
  # mounted, because /nix is a separate subvolume that is not there yet (so this
  # unit may only use tools the initrd already carries). nixpkgs has no
  # makedumpfile, so the dump is the full sparse copy: holes keep it down to a
  # few GB instead of all 38. It writes to a .part file first so a failed copy
  # never looks like a complete dump, and leaves a marker the normal boot can
  # turn into an alert.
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
      rm -f /var/crash/vmcore.part
      echo "save-vmcore: dump iniciado; espacio en /var/crash: $(df -h /var/crash | tail -n 1)"
      if cp --sparse=always /proc/vmcore /var/crash/vmcore.part; then
        mv -f /var/crash/vmcore.part /var/crash/vmcore
        echo "save-vmcore: guardado $(du -h /var/crash/vmcore | cut -f1) en /var/crash/vmcore"
        printf '%s\n' "vmcore sin comprimir desde el crash kernel ($(date -Is))" > /var/crash/RAW
      else
        echo "save-vmcore: la copia falló" >&2
        printf '%s\n' "falló la copia de /proc/vmcore el $(date -Is)" > /var/crash/FAILED.txt
      fi
      sync
    '';
    serviceConfig = {
      Type = "oneshot";
      StandardOutput = "journal+console";
      StandardError = "journal+console";
      ExecStopPost = "${config.systemd.package}/bin/systemctl reboot";
    };
  };

  # Runs in the normal boot after a crash left a raw dump: compresses it (zstd
  # lives in /nix/store, which is mounted by then), keeps the two newest dumps
  # as the size cap, and writes /var/crash/ATTENTION so the desktop notifier can
  # tell the user instead of waiting for them to look.
  systemd.services.vmcore-postprocess = {
    description = "Compress and rotate captured vmcores";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    path = [ pkgs.coreutils pkgs.zstd pkgs.findutils ];
    script = ''
      set -u
      new=0
      for raw in /var/crash/vmcore /var/crash/vmcore.[0-9]*; do
        [ -f "$raw" ] || continue
        case "$raw" in *.zst) continue ;; esac
        # One name per dump: a fixed vmcore.zst made zstd refuse the second
        # crash ("already exists") and the rotation never had two dumps to keep.
        dest="/var/crash/vmcore-$(date -r "$raw" +%Y%m%d-%H%M%S).zst"
        echo "comprimiendo $raw ($(du -h "$raw" | cut -f1)) -> $dest"
        if zstd -T0 -q --rm "$raw" -o "$dest"; then
          new=1
        else
          echo "zstd falló sobre $raw" >&2
        fi
      done
      # Size cap: only the two newest dumps survive.
      ls -1t /var/crash/vmcore*.zst 2>/dev/null | tail -n +3 | while read -r old; do
        echo "rotando: $old"
        rm -f "$old"
      done
      count=$(ls -1 /var/crash/vmcore*.zst 2>/dev/null | wc -l)
      total=$(du -sh /var/crash 2>/dev/null | cut -f1)
      if [ "$new" = 1 ] || [ -f /var/crash/FAILED.txt ]; then
        {
          [ "$new" = 1 ] && echo "vmcore nuevo: $(ls -1t /var/crash/vmcore*.zst | head -n 1)"
          [ -f /var/crash/FAILED.txt ] && cat /var/crash/FAILED.txt
        } > /var/crash/ATTENTION
      fi
      echo "vmcores guardados: $count (/var/crash: $total)"
    '';
    serviceConfig = {
      Type = "oneshot";
      Nice = 15;
      IOSchedulingClass = "idle";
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
      # Custom Neo-Win98 GRUB2 theme (1920x1200, floating Win98 dialog over wallpaper).
      theme = lib.mkForce grubNeoWin98Theme;
      splashImage = lib.mkForce null;
      font = lib.mkForce "${grubFont}";
      gfxmodeEfi = "1920x1200";
      memtest86.enable = true;
    };
    systemd-boot.enable = false;
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;

  # Level 4 keeps NVIDIA Xid errors and PCIe failures in the journal.
  boot.consoleLogLevel = 4;
}
