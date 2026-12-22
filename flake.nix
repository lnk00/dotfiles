{
  description = "lnk0's NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.home-manager.url = "github:nix-community/home-manager";
  inputs.home-manager.inputs.nixpkgs.follows = "nixpkgs";
  # Ardia's own flake: repackages its release tarball (nothing built from source)
  inputs.ardia.url = "github:ardia-browser/ardia";
  inputs.ardia.inputs.nixpkgs.follows = "nixpkgs";

  outputs = { nixpkgs, home-manager, ardia, ... }: {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      modules = [
        ./configuration.nix
        home-manager.nixosModules.home-manager
        # pkgs.ardia for home/ (stable; `.nightly` for the nightly channel)
        { nixpkgs.overlays = [ (final: prev: { ardia = ardia.packages.${final.stdenv.hostPlatform.system}.default; }) ]; }
      ];
    };

    # `dev` here: nixd, the Nix language server, for Tern (lsp.custom_commands in
    # home/tern/settings.json)
    devShells.x86_64-linux.default = nixpkgs.legacyPackages.x86_64-linux.mkShell {
      packages = [ nixpkgs.legacyPackages.x86_64-linux.nixd ];
    };
  };
}
