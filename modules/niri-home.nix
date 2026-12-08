{ pkgs, lib, ... }:

let
  wallpaperDir = "/home/shwki/nixos-config/modules/wallpapers";
  defaultWallpaper = "${./wallpapers/subahibi-piano.png}";

  # Interactive wallpaper picker (Mod+W) with optional dynamic matugen pass (Mod+Shift+W).
  wallpaperPicker = pkgs.writeShellScriptBin "niri-wallpaper-picker" ''
    set -euo pipefail
    mode="''${1:-static}"
    dir="${wallpaperDir}"
    [ -d "$dir" ] || exit 1

    choice=$(find "$dir" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -printf '%f\n' \
      | sort \
      | ${pkgs.fuzzel}/bin/fuzzel --dmenu --prompt "Wallpaper > ")

    [ -n "$choice" ] || exit 0
    img="$dir/$choice"

    ${pkgs.awww}/bin/awww img "$img" \
      --transition-type grow \
      --transition-pos 0.5,0.5 \
      --transition-duration 0.8 \
      --transition-fps 60

    if [ "$mode" = "dynamic" ]; then
      ${pkgs.matugen}/bin/matugen image "$img" || true
    fi
  '';
in
{
  home.packages = [ wallpaperPicker ];

  # Declarative Noctalia 5.6 shell config (notch bar, no dock, Subahibi theme).
  xdg.configFile."noctalia/settings.toml".source = ./config/noctalia.toml;

  # ============================================================================
  # Fuzzel launcher (Stylix handles Rosé Pine colors & font; we set layout/glass)
  # ============================================================================
  programs.fuzzel = {
    enable = true;
    settings = {
      main = {
        dpi-aware = "no";
        prompt = "\"❯ \"";
        icon-theme = "Papirus-Dark";
        width = 36;
        lines = 10;
        horizontal-pad = 18;
        vertical-pad = 14;
        inner-pad = 8;
        layer = "overlay";
      };
      colors = {
        background = lib.mkForce "191724e6";
        border = lib.mkForce "ebbcba55";
      };
      border = {
        width = 1;
        radius = 12;
      };
    };
  };

  # ============================================================================
  # Niri 26.04 config.kdl (scrollable tiling, Rosé Pine, ROG Strix G16 outputs)
  # ============================================================================
  xdg.configFile."niri/config.kdl".text = ''
    // --- Input ---
    input {
        keyboard {
            xkb {
                layout "us"
                variant "altgr-intl"
            }
            numlock
        }

        touchpad {
            tap
            natural-scroll
            dwt
        }

        mouse {
            accel-profile "flat"
        }

        // Map Huion Kamvas 22 pen display directly to its HDMI output.
        tablet {
            map-to-output "HDMI-A-1"
        }

        focus-follows-mouse max-scroll-amount="0%"
    }

    // --- Outputs (ROG Strix G16 + external display, exact EDID modes) ---
    output "eDP-1" {
        mode "1920x1200@165.004"
        variable-refresh-rate on-demand=true
        scale 1.0
        position x=0 y=0
    }

    output "HDMI-A-1" {
        mode "1920x1080@179.998"
        scale 1.0
        position x=1920 y=0
    }

    // --- Layout & Rosé Pine chrome ---
    layout {
        gaps 10
        center-focused-column "never"

        preset-column-widths {
            proportion 0.33333
            proportion 0.5
            proportion 0.66667
            proportion 0.9
        }

        default-column-width { proportion 0.5; }

        focus-ring {
            width 2
            active-color "#ebbcba"
            inactive-color "#403d52"
            urgent-color "#eb6f92"
        }

        border {
            off
        }

        shadow {
            on
            softness 24
            spread 4
            offset x=0 y=6
            color "#0b091288"
        }

        struts {
            left 4
            right 4
        }
    }

    prefer-no-csd

    screenshot-path "~/Pictures/Screenshots/Screenshot-%Y-%m-%d_%H-%M-%S.png"

    overview {
        backdrop-color "#191724"
        zoom 0.5
    }

    // --- Autostart ---
    spawn-at-startup "noctalia"
    spawn-at-startup "awww-daemon"
    spawn-at-startup "sh" "-c" "sleep 0.4 && awww img '${defaultWallpaper}' --transition-type fade --transition-duration 0.6"
    spawn-at-startup "xwayland-satellite"

    environment {
        DISPLAY ":0"
        QT_QPA_PLATFORM "wayland"
        NIXOS_OZONE_WL "1"
        MOZ_ENABLE_WAYLAND "1"
        ELECTRON_OZONE_PLATFORM_HINT "auto"
    }

    // --- Window rules ---
    window-rule {
        geometry-corner-radius 12
        clip-to-geometry true
    }

    window-rule {
        match app-id=r#"^org\.pulseaudio\.pavucontrol$"#
        open-floating true
    }

    window-rule {
        match title=r#"^Picture-in-Picture$"#
        open-floating true
    }

    // --- Keybindings (aligned with KDE muscle memory) ---
    binds {
        Mod+Shift+Slash { show-hotkey-overlay; }

        // Apps & launchers
        Mod+Return { spawn "kitty"; }
        Mod+D { spawn "noctalia" "msg" "panel-toggle" "launcher"; }
        Mod+Space { spawn "noctalia" "msg" "panel-toggle" "launcher"; }
        Mod+E { spawn "dolphin"; }
        Mod+W { spawn "niri-wallpaper-picker" "static"; }
        Mod+Shift+W { spawn "niri-wallpaper-picker" "dynamic"; }

        // Window lifecycle & overview
        Mod+Q { close-window; }
        Mod+Tab { toggle-overview; }
        Mod+F { maximize-column; }
        Mod+Shift+F { fullscreen-window; }
        Mod+V { toggle-window-floating; }
        Mod+R { switch-preset-column-width; }
        Mod+C { center-column; }

        // Navigation (arrows + vim keys)
        Mod+Left  { focus-column-left; }
        Mod+Right { focus-column-right; }
        Mod+Up    { focus-window-up; }
        Mod+Down  { focus-window-down; }
        Mod+H     { focus-column-left; }
        Mod+L     { focus-column-right; }
        Mod+K     { focus-window-up; }
        Mod+J     { focus-window-down; }

        // Move windows / columns
        Mod+Shift+Left  { move-column-left; }
        Mod+Shift+Right { move-column-right; }
        Mod+Shift+Up    { move-window-up; }
        Mod+Shift+Down  { move-window-down; }
        Mod+Shift+H     { move-column-left; }
        Mod+Shift+L     { move-column-right; }

        // Workspaces 1..4
        Mod+1 { focus-workspace 1; }
        Mod+2 { focus-workspace 2; }
        Mod+3 { focus-workspace 3; }
        Mod+4 { focus-workspace 4; }
        Mod+Shift+1 { move-column-to-workspace 1; }
        Mod+Shift+2 { move-column-to-workspace 2; }
        Mod+Shift+3 { move-column-to-workspace 3; }
        Mod+Shift+4 { move-column-to-workspace 4; }

        // Monitor focus & moving columns between monitors
        Mod+Ctrl+Left        { focus-monitor-left; }
        Mod+Ctrl+Right       { focus-monitor-right; }
        Mod+Alt+Left         { move-column-to-monitor-left; }
        Mod+Alt+Right        { move-column-to-monitor-right; }
        Mod+Shift+Ctrl+Left  { move-column-to-monitor-left; }
        Mod+Shift+Ctrl+Right { move-column-to-monitor-right; }

        // Screenshots
        Print { screenshot; }
        Mod+Shift+S { screenshot; }
        Ctrl+Print { screenshot-screen; }
        Alt+Print { screenshot-window; }

        // Media & brightness
        XF86AudioRaiseVolume allow-when-locked=true { spawn "wpctl" "set-volume" "@DEFAULT_AUDIO_SINK@" "5%+"; }
        XF86AudioLowerVolume allow-when-locked=true { spawn "wpctl" "set-volume" "@DEFAULT_AUDIO_SINK@" "5%-"; }
        XF86AudioMute        allow-when-locked=true { spawn "wpctl" "set-mute" "@DEFAULT_AUDIO_SINK@" "toggle"; }
        XF86AudioPlay        allow-when-locked=true { spawn "playerctl" "play-pause"; }
        XF86AudioNext        allow-when-locked=true { spawn "playerctl" "next"; }
        XF86AudioPrev        allow-when-locked=true { spawn "playerctl" "previous"; }
        XF86MonBrightnessUp   allow-when-locked=true { spawn "brightnessctl" "set" "+5%"; }
        XF86MonBrightnessDown allow-when-locked=true { spawn "brightnessctl" "set" "5%-"; }

        // Session
        Mod+Shift+E { quit; }
    }
  '';
}
