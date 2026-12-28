{ config, pkgs, lib, ... }: {
  stylix = {
    enable = true;
    image = ./wallpapers/win98-wallpaper.jpg;
    base16Scheme = {
      scheme = "Windows 98 Classic";
      author = "Win98";
      base00 = "ffffff"; # Background (pure white view)
      base01 = "dfdfdf"; # Lighter gray surface
      base02 = "c0c0c0"; # Classic Win98 silver-gray
      base03 = "808080"; # Comments / dark bevel
      base04 = "404040"; # Dark foreground
      base05 = "000000"; # Default foreground (black)
      base06 = "000000";
      base07 = "ffffff";
      base08 = "800000"; # VGA Dark Red
      base09 = "804000"; # VGA Brown
      base0A = "808000"; # VGA Olive
      base0B = "008000"; # VGA Dark Green
      base0C = "008080"; # Win98 Desktop Teal
      base0D = "000080"; # Win98 Navy Blue
      base0E = "800080"; # VGA Dark Magenta
      base0F = "404040";
    };

    polarity = "light";

    # Keep Linux VT (boot & shutdown console) dark instead of Stylix's light base00=ffffff.
    targets.console.enable = false;

    cursor = {
      package = pkgs.vanilla-dmz;
      name = "Vanilla-DMZ";
      size = 24;
    };

    opacity = {
      applications = 1.0;
      terminal = 1.0;
      desktop = 1.0;
      popups = 1.0;
    };

    fonts = {
      monospace = {
        package = pkgs.ibm-plex.mono;
        name = "IBM Plex Mono";
      };
      serif = {
        package = pkgs.ibm-plex.serif;
        name = "IBM Plex Serif";
      };
      sansSerif = {
        package = pkgs.ibm-plex.sans;
        name = "IBM Plex Sans";
      };

      sizes = {
        applications = 10;
        terminal = 11;
        desktop = 10;
        popups = 10;
      };
    };
  };

  # Japanese fallback; last, so it only serves text the fonts before it lack.
  fonts.packages = [ pkgs.ibm-plex.sans-jp ];
  fonts.fontconfig.defaultFonts.sansSerif = lib.mkAfter [ "IBM Plex Sans JP" ];
  # Kitty takes its fallback glyphs from monospace too; symbol_map would lose bold and show boxes for missing kanji.
  fonts.fontconfig.defaultFonts.monospace = lib.mkAfter [ "IBM Plex Sans JP" ];

  # Classic MS-DOS / VGA black background + crisp light text for boot & shutdown console.
  console.colors = [
    "000000" # 0: Black (background)
    "aa0000" # 1: Red
    "00aa00" # 2: Green
    "aa5500" # 3: Brown / Yellow
    "0000aa" # 4: Blue
    "aa00aa" # 5: Magenta
    "00aaaa" # 6: Cyan
    "e0e0e0" # 7: Crisp light gray / white (default text)
    "555555" # 8: Bright black / dark gray
    "ff5555" # 9: Bright red
    "55ff55" # 10: Bright green
    "ffff55" # 11: Bright yellow
    "5555ff" # 12: Bright blue
    "ff55ff" # 13: Bright magenta
    "55ffff" # 14: Bright cyan
    "ffffff" # 15: Pure white (bold text)
  ];
}
