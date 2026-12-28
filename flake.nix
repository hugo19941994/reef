{
  description = "NixOS configs for reef: octo (Hetzner) and pi (home)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      disko,
      sops-nix,
      nixos-hardware,
      ...
    }:
    let
      # Systems we run tooling on: the Mac, CI runners, and octo itself.
      forAllSystems = nixpkgs.lib.genAttrs [
        "aarch64-darwin"
        "x86_64-linux"
        "aarch64-linux"
      ];

      # What every machine gets: secrets, SSH, Tailscale, auto-deploy, auto-reboot.
      mkHost =
        modules:
        nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          modules = [
            sops-nix.nixosModules.sops
            ./common.nix
            ./secrets.nix
            ./deploy.nix
            ./auto-reboot.nix
            # Lets `nixos-version --configuration-revision` show the deployed git commit.
            { system.configurationRevision = self.rev or self.dirtyRev or null; }
          ]
          ++ modules;
        };
    in
    {
      nixosConfigurations = {
        # Hetzner Cloud server
        octo = mkHost [
          disko.nixosModules.disko
          ./octo/disk-config.nix
          ./octo/configuration.nix
          ./octo/flux.nix
          ./octo/storagebox.nix
        ];
        # Raspberry Pi 4 at home
        pi = mkHost [
          ./pi/configuration.nix
          ./pi/containers.nix
          "${nixos-hardware}/raspberry-pi/common/firmware.nix"
          "${nixos-hardware}/raspberry-pi/common/config-txt.nix"
          ./pi/firmware.nix
          ./pi/samba.nix
        ];
      };

      # `nix fmt` formats every .nix file in the repo with nixfmt.
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
