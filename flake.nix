{
  description = "Configuration NixOS";

  inputs = {
    # --- Core ---
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    # Pinned, not master: a hardware quirk landing upstream should not arrive
    # silently on the machine that is being debugged for hard hangs. Bump is a
    # deliberate edit of the rev (2026-11-23).
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/eb3c90bd715f7a9a28719bb014f53d309ccb2fc8";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-index-database.url = "github:nix-community/nix-index-database";
    nix-index-database.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    # --- Desktop ---
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    plasma-panel-colorizer = {
      url = "github:luisbocanegra/plasma-panel-colorizer";
      flake = false;
    };

    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # --- Tools ---
    # Kenku FM package source. Pinned: it is a third-party repo with a
    # proprietary download, so bumping it is a reviewed change, not a side
    # effect of `nix flake update` (2026-11-23).
    kenku-pkgs = {
      url = "github:DanielTallon/nix-packages/974677ec4819a18056d2e74c34d759f94a1d9294";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Pinned for the same reason, and this one ships a proprietary binary.
    # Bumped 2026-12-18: app 2.42.0, ide 2.10.0, cli 1.6.0.
    antigravity = {
      url = "github:jacopone/antigravity-nix/052550d077a537af5e9380817d3e2ce2eb2be9d5";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Hermes Agent (CLI + Desktop app).
    # Keeps its own nixpkgs lock so uv2nix/pnpm-deps and runtime tools stay on
    # the upstream-tested channel.
    hermes-agent = {
      url = "github:NousResearch/hermes-agent/f79e026305a68036f68ca174cef9ed5577ac376c";
      inputs.home-manager.follows = "home-manager";
    };

    # Koudai: mobile <-> Linux companion (own project). Pinned to the v1.2.5
    # commit; bump is a deliberate edit of the rev (2026-12-18).
    koudai = {
      url = "github:shwk1/koudai/530ee358b6b06f9cbe2963ab4664ff1574cdc6a4";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Custom ROG Strix G16 (G614PR) daemon, CLI and ratatui TUI.
    rogd = {
      url = "git+file:///home/shwki/Documents/rog-strix-g16-control?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # shikiri (formerly tsui): NeXTSTEP-style Wayland compositor (own project, private repo).
    shikiri = {
      url = "git+file:///home/shwki/Documents/tsui?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Shutter: shutterd, the wallpaper slideshow of the shikiri session (own project). Bump is a
    # deliberate edit of the rev.
    shutter = {
      url = "github:shwk1/shutter/c759c73350a4409d4776dae0957782c47566e883";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Claude Desktop for Linux (official .deb repackaged with FHS + Cowork support).
    # Bumped 2026-12-21: 19.28495.1 -> 19.39161.7.
    claude-desktop = {
      url = "git+https://github.com/aaddrick/claude-desktop-debian?rev=d5637719c1f04081ced3c77f861ada4f01e90d06";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Orca (stablyai/orca) and Claude Code via numtide/llm-agents.nix. Pinned
    # because they ship upstream prebuilt binaries; bump is a deliberate rev edit.
    # Pinned 2026-12-21: claude-code 2.1.354, orca 1.4.317 (binary: orca-ide).
    llm-agents = {
      url = "github:numtide/llm-agents.nix/7d5bc99b10c70416faeb2003124c8c4defaee5f2";
      inputs.nixpkgs.follows = "nixpkgs";
    };

  };

  outputs = { self, nixpkgs, nixos-hardware, rust-overlay, home-manager, zen-browser, kenku-pkgs, ... }@inputs: {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      specialArgs = { inherit inputs; };
      modules = [
        ./hosts/rog-strix/default.nix
        nixos-hardware.nixosModules.common-cpu-amd-pstate
        nixos-hardware.nixosModules.common-gpu-nvidia-nonprime
        nixos-hardware.nixosModules.common-pc-laptop-ssd

        inputs.stylix.nixosModules.stylix
        inputs.rogd.nixosModules.default
        inputs.shikiri.nixosModules.default

        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.backupFileExtension = "backup";
        }

        ({ ... }: {
          nixpkgs.overlays = [
            inputs.rust-overlay.overlays.default
            (final: prev: {
              pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
                (py-final: py-prev: {
                  steamworkspy = py-prev.steamworkspy.overridePythonAttrs (old: {
                    dontCheckPythonMetadata = true;
                    pythonMetadataCheckPhase = "true";
                  });
                })
              ];
            })
          ];
        })
        inputs.nix-index-database.nixosModules.nix-index
      ];
    };

    # Each boots a VM; run them after an update of nixpkgs.
    checks.x86_64-linux =
      let
        test = file: args: import file ({
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
          shikiri = inputs.shikiri.nixosModules.default;
        } // args);
      in
      {
        gtk-module-unload = test ./tests/gtk-module-unload.nix { };
        # Shows that the fix is still needed.
        gtk-module-unload-unfixed = test ./tests/gtk-module-unload.nix { fixed = false; };
        shikiri-portal = test ./tests/shikiri-portal.nix { };
        polkit-agents = test ./tests/polkit-agents.nix { };
        shutterd = test ./tests/shutterd.nix { inherit inputs; };
      };
  };
}
