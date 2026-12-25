# The desktop portal in the shikiri session: GTK, without starting anything of KDE.
# Run: nix build .#checks.x86_64-linux.shikiri-portal -L
{ pkgs, shikiri }:
let
  python = pkgs.python3.withPackages (p: [
    p.pyqt6
    p.dbus-python
    p.pygobject3
  ]);

  qtChooser = pkgs.writeText "chooser.py" ''
    import sys
    from PyQt6.QtWidgets import QApplication, QFileDialog
    app = QApplication(sys.argv)
    print("qt chose", QFileDialog.getOpenFileName(None, "qt-chooser", "/etc")[0], flush=True)
  '';

  gtkChooser = pkgs.writeText "gtk-chooser.py" ''
    import gi
    gi.require_version("Gtk", "3.0")
    from gi.repository import Gtk
    d = Gtk.FileChooserNative.new("gtk-chooser", None, Gtk.FileChooserAction.OPEN, None, None)
    d.run()
    print("gtk chose", d.get_filename(), flush=True)
  '';

  # File chooser and screen sharing as Vesktop, Orca and VS Code do them.
  electronApp = pkgs.writeTextDir "main.js" ''
    const { app, dialog, desktopCapturer, BrowserWindow } = require("electron");
    app.whenReady().then(async () => {
      if (process.env.ASK === "screen") {
        try {
          const s = await desktopCapturer.getSources({ types: ["screen"] });
          console.log("electron sources " + s.length);
        } catch (e) { console.log("electron refused " + e); }
        app.quit();
      } else {
        // Without a window of its own, shikiri would open the chooser behind.
        const w = new BrowserWindow({ width: 500, height: 300 });
        await w.loadURL("data:text/html,electron");
        await new Promise((done) => setTimeout(done, 2000));
        const r = await dialog.showOpenDialog(w, { title: "electron-chooser" });
        console.log("electron chose " + r.filePaths[0]);
        app.quit();
      }
    });
  '';

  # Prints the answer of the portal, or the error of a refused call.
  portal = pkgs.writeText "portal.py" ''
    import sys, time, dbus
    from dbus.mainloop.glib import DBusGMainLoop
    from gi.repository import GLib
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    o = bus.get_object("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop")
    def iface(n): return dbus.Interface(o, "org.freedesktop.portal." + n)
    what = sys.argv[1]
    start = time.time()
    try:
        if what == "screencast":
            iface("ScreenCast").CreateSession({"session_handle_token": "a"})
        elif what == "screenshot":
            iface("Screenshot").Screenshot("", dbus.Dictionary({}, signature="sv"))
        elif what == "settings":
            print("color-scheme", int(iface("Settings").ReadOne("org.freedesktop.appearance", "color-scheme")))
        elif what == "notify":
            iface("Notification").AddNotification("n1", {"title": "from-the-portal", "body": "hello"})
            time.sleep(1)
        elif what == "uri":
            iface("OpenURI").OpenURI("", sys.argv[2], dbus.Dictionary({}, signature="sv"))
            time.sleep(1)
        print("ok", what)
    except dbus.DBusException as e:
        print("refused", what, e.get_dbus_name(), "quickly" if time.time() - start < 2 else "slowly")
  '';

  browser = pkgs.makeDesktopItem {
    name = "test-browser";
    desktopName = "Test browser";
    exec = "touch /tmp/link-opened";
    mimeTypes = [ "x-scheme-handler/https" ];
  };
in
pkgs.testers.runNixOSTest {
  name = "shikiri-portal";
  node.pkgsReadOnly = false;

  nodes.machine = {
    imports = [
      shikiri
      ../modules/desktop.nix
      ../modules/kde-gtk-config.nix
    ];
    nixpkgs.hostPlatform = "x86_64-linux";
    nixpkgs.config.allowUnfree = true;

    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
      password = "foobar";
    };
    services.displayManager.defaultSession = pkgs.lib.mkOverride 40 "shikiri";
    services.displayManager.autoLogin = {
      enable = true;
      user = "alice";
    };
    environment.systemPackages = [
      python
      browser
      pkgs.electron
    ];
    environment.sessionVariables.GI_TYPELIB_PATH = pkgs.lib.makeSearchPath "lib/girepository-1.0" (
      with pkgs;
      [
        gtk3
        pango.out
        gdk-pixbuf
        at-spi2-core
        harfbuzz
        gobject-introspection
        glib.out
      ]
    );
    xdg.mime.defaultApplications."x-scheme-handler/https" = "test-browser.desktop";
    virtualisation.memorySize = 4096;
    virtualisation.cores = 4;
    virtualisation.qemu.options = [ "-vga none -device virtio-gpu-pci" ];
  };

  testScript = ''
    def user(cmd):
        return f"su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 {cmd}'"

    def run(unit, cmd, wait=False):
        return machine.succeed(user(f"systemd-run --user {'--wait --pipe' if wait else ""} --unit={unit} {cmd}"))

    def portal(*args):
        out = run(f"portal-{args[0]}", "python3 ${portal} " + " ".join(args), wait=True)
        print(out)
        return out

    def no_kde(when):
        found = machine.execute("ps -u alice -o args= | grep -E 'kded6|portal-kde|portal-wlr|xsettingsd|polkit-kde' | grep -v grep")[1]
        machine.log(f"KDE after {when}: {found!r}")
        assert "kded6" not in found and "portal-" not in found, found

    machine.wait_until_succeeds(user("systemctl --user is-active shikiri-session.target"), timeout=120)
    machine.sleep(5)

    with subtest("settings, links and notifications work"):
        assert "color-scheme" in portal("settings")
        assert "ok uri" in portal("uri", "https://example.org/")
        machine.wait_for_file("/tmp/link-opened", timeout=20)
        assert "ok notify" in portal("notify")
        machine.screenshot("notification")
        no_kde("settings, links and notifications")

    with subtest("sharing the screen is refused at once"):
        for what in ("screencast", "screenshot"):
            out = portal(what)
            assert f"refused {what}" in out and "quickly" in out, out
        run("electron-screen", "-E ASK=screen electron ${electronApp}/main.js")
        machine.wait_until_succeeds("journalctl -b -t electron | grep -E 'electron (refused|sources 0)'", timeout=60)
        no_kde("screen sharing")
        machine.fail(user("systemctl --user --failed --no-legend | grep ."))
        machine.fail("journalctl -b | grep -i 'portal.*Scheduled restart'")

    with subtest("file choosers open"):
        for name, cmd in (
            ("gtk", "-E GTK_USE_PORTAL=1 python3 ${gtkChooser}"),
            ("electron", "electron ${electronApp}/main.js"),
            ("qt", "python3 ${qtChooser}"),
            ("qt-kde-theme", "-E QT_QPA_PLATFORMTHEME=kde -E QT_STYLE_OVERRIDE=breeze python3 ${qtChooser}"),
        ):
            run(f"chooser-{name}", cmd)
            machine.sleep(10)
            machine.screenshot(f"chooser-{name}")
            machine.succeed(user(f"systemctl --user is-active chooser-{name}"))
            print(name, "portal backends:", machine.execute("pgrep -a -u alice -f 'desktop-portal-'")[1])
            no_kde(f"the {name} file chooser")
            # Typing "/" opens the field for a path in the GTK chooser.
            machine.send_chars("/etc/os-release")
            machine.sleep(2) # GTK completes the path and would swallow the key
            machine.send_key("ret")
            chose = f"{name.split('-')[0]} chose /etc/os-release"
            machine.wait_until_succeeds(f"journalctl -b -o cat --since -20s | grep -x '{chose}'", timeout=15)
            machine.sleep(1)
        machine.succeed(user("systemctl --user is-active xdg-desktop-portal-gtk"))
  '';
}
