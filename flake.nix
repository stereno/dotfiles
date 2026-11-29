{
  description = "My NixOS Configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    herdr = {
      url = "github:herdrdev/herdr/v0.8.2";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.rust-overlay.follows = "rust-overlay";
    };
    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.uv2nix.follows = "uv2nix";
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    uv2nix = {
      url = "github:pyproject-nix/uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agent-sandbox = {
      url = "github:archie-judd/agent-sandbox.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      plasma-manager,
      herdr,
      git-hooks,
      disko,
      ...
    }@inputs:
    let
      overlays = [ herdr.overlays.default ];

      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      inherit (pkgs) betterleaks;
      betterleaksExe = pkgs.lib.getExe betterleaks;
      betterleaksGitArgs = [
        "git"
        "--config"
        ".betterleaks.toml"
        "--no-banner"
        "--redact"
        "--verbose"
      ];

      preCommit = git-hooks.lib.${system}.run {
        src = ./.;
        hooks = {
          actionlint.enable = true;
          betterleaks-staged = {
            enable = true;
            name = "betterleaks staged diff";
            description = "Scan staged changes for secrets.";
            package = betterleaks;
            entry = betterleaksExe;
            args = betterleaksGitArgs ++ [
              "--pre-commit"
              "--staged"
            ];
            pass_filenames = false;
            stages = [ "pre-commit" ];
            formatter = false;
          };
          betterleaks-history = {
            enable = true;
            name = "betterleaks git history";
            description = "Scan commit history for secrets before pushing.";
            package = betterleaks;
            entry = betterleaksExe;
            args = betterleaksGitArgs ++ [ "." ];
            pass_filenames = false;
            always_run = true;
            stages = [ "pre-push" ];
            formatter = false;
          };
          detect-private-keys.enable = true;
          nixfmt.enable = true;
          statix.enable = true;
          deadnix.enable = true;
        };
      };
    in
    {
      checks.${system} = {
        pre-commit = preCommit;
        # The staged hook has no staged diff inside the check sandbox, so scan
        # the source tree here. Git history is covered by the pre-push hook and CI.
        betterleaks = pkgs.runCommand "betterleaks" { } ''
          ${betterleaksExe} dir --config ${./.betterleaks.toml} --no-banner --redact --verbose ${./.}
          touch $out
        '';
      };

      devShells.${system}.default = pkgs.mkShell {
        inherit (preCommit) shellHook;
        packages = preCommit.enabledPackages;
      };

      formatter.${system} = pkgs.nixfmt-tree;

      packages.${system}.installer-iso =
        (nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules = [ ./modules/installer-iso.nix ];
        }).config.system.build.isoImage;

      nixosConfigurations.dev = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          ./hosts/dev
          ./system
          home-manager.nixosModules.home-manager
          {
            nixpkgs.overlays = overlays;
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "bak";
            home-manager.overwriteBackup = true;
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.sharedModules = [ plasma-manager.homeModules.plasma-manager ];
            home-manager.users.user = import ./home;
          }
        ];
      };

      nixosConfigurations.vps = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          disko.nixosModules.disko
          ./hosts/vps
        ];
      };
    };
}
