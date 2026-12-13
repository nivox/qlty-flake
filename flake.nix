{
  description = "Unofficial Nix flake for qlty-cli";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
        in
        {
          qlty = pkgs.callPackage ./package.nix { };
          default = self.packages.${system}.qlty;
        }
      );

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.qlty}/bin/qlty";
        };
        qlty = self.apps.${system}.default;
      });

      overlays.default = final: prev: {
        qlty = final.callPackage ./package.nix { };
      };

      checks = forAllSystems (system: {
        qlty = self.packages.${system}.qlty;
      });
    };
}
