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
    # Bumped 2026-12-15: app 2.41.1, ide 2.10.0, cli 1.5.31 (matches the
    # self-updated ~/.local/bin/agy 1.5.31).
    antigravity = {
      url = "github:jacopone/antigravity-nix/96f41520806a8032ee290ad4fecc20b63d389c2b";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Hermes Agent (CLI + Desktop app).
    # Keeps its own nixpkgs lock so uv2nix/pnpm-deps and runtime tools stay on
    # the upstream-tested channel.
    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
      inputs.home-manager.follows = "home-manager";
    };

    # Koudai: mobile <-> Linux companion (own project). Pinned to main after
    # #105 (AI Quotas rings + Claude plan + DeepSeek wallet); bump is a
    # deliberate edit of the rev (2026-12-18).
    koudai = {
      url = "github:shwk1/koudai/d5f8f9593dbb746a1b3552f6d69311ce724f32d2";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Custom ROG Strix G16 (G614PR) daemon, CLI and ratatui TUI.
    rogd = {
      url = "path:/home/shwki/Documents/rog-strix-g16-control";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Claude Desktop for Linux (official .deb repackaged with FHS + Cowork support).
    claude-desktop = {
      url = "git+https://github.com/aaddrick/claude-desktop-debian?rev=3acaced19dadb2b2dd745abb4ecee801da3634ba";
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
  };
}
