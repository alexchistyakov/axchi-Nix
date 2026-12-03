{
  description = "AxchiOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Keeps its own nixpkgs so hyprland.cachix.org has the builds
    hyprland.url = "github:hyprwm/Hyprland/main";
    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    departure = {
      url = "github:alexchistyakov/departure";
      flake = false;
    };
  };

  outputs =
    { nixpkgs, home-manager, hyprland, ... }@inputs:
    let
      username = "axchi";
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };

      hosts = [
        "axchi-nix-desktop"
        "axchi-nix-laptop"
      ];

      # Private, gitignored config (./work). Flakes only see git-tracked files, so it
      # is read from the working tree, which requires --impure (fr/fu pass it).
      workModule = /home/${username}/axchios/work;
      hasWork = builtins ? currentSystem && builtins.pathExists workModule;

      # Every subdirectory of ./rice is a selectable rice theme
      rices = builtins.attrNames (
        nixpkgs.lib.filterAttrs (name: type: type == "directory") (builtins.readDir ./rice)
      );

      # riceName = null means "use the default set in rice/default.nix"
      mkHost = host: riceName: nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs username host riceName;
        };
        modules = [
          ./hosts/${host}/config.nix
          inputs.stylix.nixosModules.stylix
          inputs.nix-index-database.nixosModules.default
          home-manager.nixosModules.home-manager
          {
            home-manager.extraSpecialArgs = {
              inherit username inputs host riceName;
            };
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "backup";
            home-manager.users.${username} = import ./config/core/home.nix;
          }
        ] ++ nixpkgs.lib.optional hasWork workModule;
      };
    in
    {
      # "<host>" uses the default rice; "<host>-<rice>" pins a specific one
      nixosConfigurations = nixpkgs.lib.listToAttrs (
        (map (host: nixpkgs.lib.nameValuePair host (mkHost host null)) hosts)
        ++ nixpkgs.lib.concatMap (
          host: map (rice: nixpkgs.lib.nameValuePair "${host}-${rice}" (mkHost host rice)) rices
        ) hosts
      );

      devShells.${system}.default = pkgs.mkShell {
        buildInputs = with pkgs; [
          cargo
          rustc
          SDL2
          alsa-lib.dev
          code-cursor
          pkg-config
        ];

        shellHook = ''
          export PKG_CONFIG_PATH=${pkgs.alsa-lib.dev}/lib/pkgconfig:$PKG_CONFIG_PATH
        '';
      };
    };
}
