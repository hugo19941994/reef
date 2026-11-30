{
  description = "NixOS configs for the reef Hetzner project";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      disko,
      sops-nix,
      ...
    }:
    let
      # Systems we run tooling on: the Mac, CI runners, and octo itself.
      forAllSystems = nixpkgs.lib.genAttrs [
        "aarch64-darwin"
        "x86_64-linux"
        "aarch64-linux"
      ];
    in
    {
      nixosConfigurations.octo = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        modules = [
          disko.nixosModules.disko
          sops-nix.nixosModules.sops
          ./disk-config.nix
          ./secrets.nix
          ./configuration.nix
          ./deploy.nix
          ./auto-reboot.nix
          ./flux.nix
          ./storagebox.nix
          # Lets `nixos-version --configuration-revision` show the deployed git commit.
          { system.configurationRevision = self.rev or self.dirtyRev or null; }
        ];
      };

      # `nix fmt` formats every .nix file in the repo with nixfmt.
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
