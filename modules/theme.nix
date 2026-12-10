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
        package = pkgs.nerd-fonts.departure-mono;
        name = "DepartureMono Nerd Font";
      };
      serif = {
        package = pkgs.noto-fonts;
        name = "Noto Serif";
      };
      sansSerif = {
        package = pkgs.iosevka-bin.override { variant = "Aile"; };
        name = "Iosevka Aile";
      };

      sizes = {
        applications = 10;
        terminal = 11;
        desktop = 10;
        popups = 10;
      };
    };
  };
}
