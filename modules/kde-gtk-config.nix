{ ... }:

{
  # kde-gtk-config announces its GTK 3 module over D-Bus and saves it in gtk-3.0/settings.ini. Home
  # Manager makes that file read-only, so it soon answers with an empty list and every open GTK 3
  # program unloads the module. The module leaves its file monitor behind: the next write to
  # colors.css then crashes them all. Keep the module in memory once loaded.
  # shortcut: remove when the check gtk-module-unload-unfixed fails, upstream has fixed it then.
  nixpkgs.overlays = [
    (final: prev: {
      kdePackages = prev.kdePackages.overrideScope (
        kfinal: kprev: {
          kde-gtk-config = kprev.kde-gtk-config.overrideAttrs (old: {
            cmakeFlags = (old.cmakeFlags or [ ]) ++ [ "-DCMAKE_MODULE_LINKER_FLAGS=-Wl,-z,nodelete" ];
          });
        }
      );
    })
  ];
}
