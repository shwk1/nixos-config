# One polkit agent in each session: that of LXQt in shikiri, that of KDE in Plasma.
# Run: nix build .#checks.x86_64-linux.polkit-agents -L
{ pkgs, shikiri }:
let
  node = session: {
    imports = [
      shikiri
      ../modules/desktop.nix
      ../modules/kde-gtk-config.nix
    ];
    nixpkgs.hostPlatform = "x86_64-linux";
    nixpkgs.config.allowUnfree = true;
    security.polkit.enablePkexecWrapper = true;
    qt = {
      enable = true;
      platformTheme = "kde";
      style = "breeze";
    };

    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
      password = "foobar";
      extraGroups = [ "wheel" ];
    };
    services.displayManager.defaultSession = pkgs.lib.mkOverride 40 session;
    services.displayManager.autoLogin = {
      enable = true;
      user = "alice";
    };
    virtualisation.memorySize = 4096;
    virtualisation.cores = 4;
    virtualisation.qemu.options = [ "-vga none -device virtio-gpu-pci" ];
  };
in
pkgs.testers.runNixOSTest {
  name = "polkit-agents";
  node.pkgsReadOnly = false;
  nodes.shikiri = node "shikiri";
  nodes.plasma = node "plasma";

  testScript = ''
    def user(cmd):
        return f"su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 {cmd}'"

    def agents(machine):
        return machine.succeed("ps -u alice -o args= | grep -E '[p]olicykit-agent|[p]olkit-.*agent' || true").splitlines()

    def ask(name):
        shikiri.succeed(user(f"systemd-run --user --unit={name} -p RemainAfterExit=yes sh -c \"/run/wrappers/bin/pkexec id -u >/tmp/{name}.out 2>&1; echo status \\$? >>/tmp/{name}.out\""))
        shikiri.sleep(4)
        shikiri.screenshot(name)

    def answer(name):
        shikiri.wait_until_succeeds(f"grep status /tmp/{name}.out", timeout=20)
        return shikiri.succeed(f"cat /tmp/{name}.out")

    start_all()

    with subtest("Plasma keeps its own agent, and only that"):
        plasma.wait_until_succeeds(user("systemctl --user is-active plasma-polkit-agent"), timeout=180)
        plasma.sleep(10)
        found = agents(plasma)
        assert len(found) == 1 and "polkit-kde" in found[0], found
        plasma.fail(user("systemctl --user is-active shikiri-polkit-agent"))

    with subtest("shikiri has the agent of LXQt, and only that"):
        shikiri.wait_until_succeeds(user("systemctl --user is-active shikiri-polkit-agent"), timeout=120)
        shikiri.sleep(8)
        found = agents(shikiri)
        assert len(found) == 1 and "lxqt-policykit" in found[0], found
        shikiri.fail(user("systemctl --user is-active plasma-polkit-agent"))

    with subtest("shikiri can recognise it: unit, name and owner of the program"):
        pid = shikiri.succeed(user("systemctl --user show -P MainPID shikiri-polkit-agent")).strip()
        exe = shikiri.succeed(user(f"readlink /proc/{pid}/exe")).strip()
        assert exe.endswith("/.lxqt-policykit-agent-wrapped"), exe
        assert shikiri.succeed(f"stat -L -c %u /proc/{pid}/exe").strip() == "0"
        shikiri.succeed(f"grep -E '/shikiri-polkit-agent.service$' /proc/{pid}/cgroup")

    with subtest("the right password"):
        ask("right")
        shikiri.send_chars("foobar\n")
        out = answer("right")
        assert out.splitlines() == ["0", "status 0"], out

    with subtest("a wrong password"):
        ask("wrong")
        shikiri.send_chars("nonsense\n")
        shikiri.sleep(5)
        shikiri.screenshot("wrong-answer")
        shikiri.send_key("ret") # the message
        out = answer("wrong")
        assert "status 127" in out, out

    with subtest("cancel"):
        ask("cancel")
        shikiri.send_key("esc")
        out = answer("cancel")
        assert "status 127" in out, out

    # Fails with a shikiri that does not know shikiri-polkit-agent.service: the terminal would get
    # the password.
    with subtest("the prompt takes the focus from the window in use, and gives it back"):
        for n in ("1", "2"):
            shikiri.succeed(user(f"systemd-run --user --unit=typing{n} foot sh -c \"cat >>/tmp/typed\""))
            shikiri.sleep(3)
        # Without this, shikiri still counts the agent as just started by the user.
        shikiri.send_key("meta_l-tab")
        shikiri.sleep(1)
        shikiri.send_chars("before\n")
        shikiri.wait_until_succeeds("grep -x before /tmp/typed", timeout=10)
        ask("focus")
        shikiri.send_chars("foobar\n")
        shikiri.sleep(3)
        shikiri.send_chars("after\n")
        shikiri.sleep(2)
        typed = shikiri.succeed("cat /tmp/typed").split()
        assert typed == ["before", "after"], typed
        assert "status 0" in answer("focus")
        shikiri.succeed(user("systemctl --user stop typing1 typing2"))

    with subtest("the same agent is still there, and nothing of KDE"):
        assert shikiri.succeed(user("systemctl --user show -P MainPID shikiri-polkit-agent")).strip() == pid
        assert len(agents(shikiri)) == 1
        shikiri.fail("ps -u alice -o args= | grep -E '[k]ded6|[p]ortal-kde'")

    with subtest("dark colors, and the Qt theme that Plasma leaves behind"):
        shikiri.succeed(user("dconf write /org/gnome/desktop/interface/color-scheme \"\\\"prefer-dark\\\"\""))
        scheme = shikiri.succeed(user("busctl --user call org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.Settings ReadOne ss org.freedesktop.appearance color-scheme"))
        assert scheme.strip().endswith("u 1"), scheme
        shikiri.succeed(user("systemctl --user set-environment QT_QPA_PLATFORMTHEME=kde QT_STYLE_OVERRIDE=breeze"))
        shikiri.succeed(user("systemctl --user restart shikiri-polkit-agent"))
        shikiri.sleep(4)
        ask("dark")
        pid = shikiri.succeed(user("systemctl --user show -P MainPID shikiri-polkit-agent")).strip()
        shikiri.fail(f"grep -iE 'KDEPlasmaPlatformTheme|breeze' /proc/{pid}/maps")
        shikiri.send_chars("foobar\n")
        assert "status 0" in answer("dark")
  '';
}
