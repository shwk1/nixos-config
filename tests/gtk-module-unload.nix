# A KDE program wakes kded6 in the shikiri session: open GTK 3 programs must survive it.
# Run: nix build .#checks.x86_64-linux.gtk-module-unload -L
{
  pkgs,
  shikiri,
  fixed ? true, # with modules/kde-gtk-config.nix
  readOnly ? true, # settings.ini as Home Manager leaves it
}:
let
  crashes = readOnly && !fixed;
in
pkgs.testers.runNixOSTest {
  name = "gtk-module-unload";
  node.pkgsReadOnly = false; # the fix is an overlay

  nodes.machine = {
    imports = [ shikiri ] ++ pkgs.lib.optional fixed ../modules/kde-gtk-config.nix;
    nixpkgs.hostPlatform = "x86_64-linux";
    programs.shikiri.enable = true;
    services.desktopManager.plasma6.enable = true;

    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
      password = "foobar";
    };
    services.displayManager = {
      sddm.enable = true;
      defaultSession = "shikiri";
      autoLogin = {
        enable = true;
        user = "alice";
      };
    };
    environment.systemPackages = [ pkgs.gtk3.dev ]; # gtk3-demo
    virtualisation.memorySize = 4096;
    virtualisation.cores = 4;
    virtualisation.qemu.options = [ "-vga none -device virtio-gpu-pci" ];
  };

  testScript = ''
    settings = "${pkgs.writeText "settings.ini" "[Settings]\ngtk-theme-name=Adwaita\n"}"
    module = "libcolorreload-gtk-module.so"

    def user(cmd):
        return f"su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 {cmd}'"

    def pid(unit):
        return machine.succeed(user(f"systemctl --user show -P MainPID {unit}")).strip()

    machine.wait_for_unit("display-manager.service")
    machine.wait_until_succeeds(user("systemctl --user is-active shikiri-session.target"), timeout=90)
    machine.succeed(user("mkdir -p .config/gtk-3.0"))
    machine.succeed(user(f"${if readOnly then "ln -s" else "install -m644"} {settings} .config/gtk-3.0/settings.ini"))

    with subtest("GTK 3 programs run without kded6"):
        machine.succeed(user("systemd-run --user --unit=demo gtk3-demo"))
        machine.succeed(user("systemctl --user start xdg-desktop-portal-gtk"))
        machine.sleep(5)
        machine.fail("pgrep -u alice kded6")
        programs = {unit: pid(unit) for unit in ("demo", "xdg-desktop-portal-gtk")}
        assert "0" not in programs.values(), programs
        machine.fail(f"grep {module} /proc/{programs['demo']}/maps")

    with subtest("a KDE program wakes kded6, which rewrites the GTK colors"):
        machine.succeed(user("busctl --user call org.freedesktop.DBus / org.freedesktop.DBus StartServiceByName su org.kde.kded6 0"))
        machine.wait_until_succeeds("test -s /home/alice/.config/gtk-3.0/colors.css", timeout=30)
        machine.sleep(5)
        # Announced with the module, but empty when asked again: this is what unloads it.
        modules = machine.succeed(user("busctl --user get-property org.gtk.Settings /org/gtk/Settings org.gtk.Settings Modules"))
        assert ("colorreload" in modules) == ${if readOnly then "False" else "True"}, modules
        print(machine.execute("journalctl -k -b --no-pager | grep segfault")[1])

    with subtest("the GTK 3 programs ${if crashes then "crash" else "are still there"}"):
        for unit, before in programs.items():
            if ${if crashes then "True" else "False"}:
                machine.succeed(f"journalctl -k -b | grep -F '[{before}]: segfault'")
            else:
                assert pid(unit) == before, unit
                machine.succeed(f"grep {module} /proc/{before}/maps") # else this proves nothing

    ${pkgs.lib.optionalString (!crashes) ''
      with subtest("and also survive a second change and the end of kded6"):
          machine.succeed(user("touch .config/gtk-3.0/colors.css"))
          machine.succeed("pkill -u alice kded6")
          machine.sleep(2)
          machine.succeed(user("busctl --user call org.freedesktop.DBus / org.freedesktop.DBus StartServiceByName su org.kde.kded6 0"))
          machine.sleep(5)
          for unit, before in programs.items():
              assert pid(unit) == before, unit
          machine.fail("journalctl -k -b | grep segfault")
    ''}
  '';
}
