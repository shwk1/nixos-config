# The wallpapers of shutterd: on the screen in the shikiri session, and only there.
# Run: nix build .#checks.x86_64-linux.shutterd -L
{
  pkgs,
  shikiri,
  inputs,
}:
let
  # Two pictures in the folder that shutterd reads if it has no config.
  pictures = pkgs.runCommand "pictures" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    mkdir $out
    magick -size 1280x800 gradient:'#d02020-#20d040' -depth 8 $out/a.png
    magick -size 1280x800 gradient:'#f0e020-#2030e0' -depth 8 $out/b.png
  '';
in
pkgs.testers.runNixOSTest {
  name = "shutterd";
  node.pkgsReadOnly = false;
  extraPythonPackages = p: [ p.pillow ];

  nodes.machine = {
    imports = [
      shikiri
      ../modules/desktop.nix
      ../modules/kde-gtk-config.nix
      ../modules/niri.nix
      ../modules/shutterd.nix
    ];
    _module.args.inputs = inputs;
    nixpkgs.hostPlatform = "x86_64-linux";
    nixpkgs.config.allowUnfree = true;

    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
      password = "foobar";
      # The user services outlive the session.
      linger = true;
    };
    systemd.tmpfiles.rules = [
      "d /home/alice/Pictures 0755 alice users"
      "L /home/alice/Pictures/Wallpapers - - - - ${pictures}"
    ];
    services.displayManager.defaultSession = pkgs.lib.mkOverride 40 "shikiri";
    services.displayManager.autoLogin = {
      enable = true;
      user = "alice";
    };
    virtualisation = {
      memorySize = 4096;
      cores = 4;
      qemu.options = [ "-vga none -device virtio-gpu-pci" ];
    };
  };

  testScript = { nodes, ... }: ''
    import time
    from PIL import Image, ImageChops

    def user(cmd):
        return f"su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 {cmd}'"

    def on_screen(name):
        """The picture on the screen, "" if none. Without the pointer and the dock."""
        machine.screenshot(name)
        box = (100, 100, 800, 700)
        screen = Image.open(machine.out_dir / f"{name}.png").convert("RGB")
        assert screen.size == (1280, 800), screen.size
        for picture in "ab":
            wanted = Image.open(f"${pictures}/{picture}.png").convert("RGB")
            difference = ImageChops.difference(screen.crop(box), wanted.crop(box))
            if max(difference.tobytes()) <= 3:
                return picture
        return ""

    def wait_for_picture(name):
        for _ in range(30):
            if shown := on_screen(name):
                return shown
            machine.sleep(1)
        raise Exception(f"no picture on the screen: {name}")

    def pid():
        return machine.succeed(user("systemctl --user show -P MainPID shutterd")).strip()

    def compositor():
        return machine.succeed("cat /run/user/1000/shikiri-session-owner").strip()

    def display(environment):
        return next(line for line in environment.splitlines() if line.startswith("WAYLAND_DISPLAY="))

    def new_session(old):
        machine.wait_until_succeeds(f"test $(cat /run/user/1000/shikiri-session-owner) != {old}", timeout=60)
        machine.wait_until_succeeds(user("systemctl --user is-active shutterd"), timeout=60)

    def offer(session):
        """The login screen offers the last session first."""
        path = f"${nodes.machine.services.displayManager.sessionData.desktops}/share/wayland-sessions/{session}.desktop"
        machine.succeed(f"test -e {path} && sed -i 's|^Session=.*|Session={path}|' /var/lib/sddm/state.conf")

    def log_out():
        """Returns how long shikiri needed to leave."""
        old = compositor()
        took = float(machine.succeed(
            f"start=$(date +%s.%N); kill {old}; while [ -e /proc/{old} ]; do sleep 0.02; done; "
            "echo $(date +%s.%N) - $start | ${pkgs.bc}/bin/bc"
        ))
        machine.wait_until_succeeds("pgrep -u sddm -f greeter", timeout=60)
        machine.sleep(5)
        machine.fail("pgrep -u alice -x shutterd")
        machine.fail(user("systemctl --user is-active shutterd"))
        machine.succeed("systemctl is-active user@1000")
        return took

    def log_in():
        machine.send_chars("foobar\n")

    machine.wait_until_succeeds(user("systemctl --user is-active shutterd"), timeout=120)

    with subtest("a picture after the login"):
        first = wait_for_picture("login")

    with subtest("shutterd next shows the other one"):
        machine.succeed(user("shutterd next"))
        machine.sleep(3)
        assert {first, on_screen("next")} == {"a", "b"}

    with subtest("it comes back after it was killed or ended"):
        for signal in ("KILL", "TERM"):
            old = pid()
            machine.succeed(f"kill -{signal} {old}")
            machine.wait_until_succeeds(f"pgrep -u alice -x shutterd | grep -vx {old}", timeout=20)
            wait_for_picture(f"after-{signal}")

    with subtest("a picture after shikiri restarts"):
        old = compositor()
        machine.succeed(f"kill -USR1 {old}")
        new_session(old)
        wait_for_picture("restart")

    with subtest("and after it crashes"):
        machine.sleep(60) # shikiri does not start again after a shorter life
        old = compositor()
        start = time.time()
        machine.succeed(f"kill -KILL {old}")
        new_session(old)
        print(f"back {time.time() - start:.1f} s after the crash")
        wait_for_picture("crash")

    with subtest("it ends with the session and starts in the next, on another display"):
        before = display(machine.succeed(f"tr '\\0' '\\n' < /proc/{pid()}/environ"))
        old = compositor()
        with_shutterd = log_out()
        machine.succeed(user("systemd-run --user --unit=taken flock /run/user/1000/wayland-1.lock sleep infinity"))
        log_in()
        new_session(old)
        wait_for_picture("second-login")
        after = display(machine.succeed(f"tr '\\0' '\\n' < /proc/{pid()}/environ"))
        assert before != after == display(machine.succeed(user("systemctl --user show-environment"))), (before, after)
        machine.succeed(user("systemctl --user stop taken"))

    with subtest("it does not slow down the logout"):
        machine.succeed(user("systemctl --user stop shutterd"))
        machine.sleep(1)
        # Also shows that the comparison can fail.
        assert not on_screen("without")
        offer("labwc")
        without = log_out()
        print(f"logout: {with_shutterd:.2f} s with shutterd, {without:.2f} s without")
        assert with_shutterd < without + 1

    with subtest("not in labwc, niri or Plasma"):
        for process, following in (("labwc", "niri"), ("niri", "plasma"), ("plasmashell", None)):
            log_in()
            machine.wait_until_succeeds(f"pgrep -u alice {process}", timeout=60)
            machine.sleep(15)
            machine.screenshot(process)
            if process != "labwc": # does not start it
                machine.succeed(user("systemctl --user is-active graphical-session.target"))
            machine.fail("pgrep -u alice -x shutterd")
            machine.fail(user("systemctl --user is-active shutterd"))
            if following:
                offer(following)
                machine.succeed(f"pkill -u alice -x {process}")
                machine.wait_until_succeeds("pgrep -u sddm -f greeter", timeout=60)
                machine.sleep(5)
  '';
}
