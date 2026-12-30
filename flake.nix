{
  description = "github pages";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    { nixpkgs, flake-utils, ... }:
    (
      flake-utils.lib.eachDefaultSystem (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          inherit (flake-utils.lib) mkApp;
          pythonEnv = pkgs.python3.withPackages (
            ps: with ps; [
              pyyaml
            ]
          );
          openwrt = pkgs.callPackage ./openwrt/package.nix { };
        in
        rec {
          devShells.default = pkgs.mkShellNoCC {
            name = "github-pages-dev";
            buildInputs = with pkgs; [
              nodejs
              pythonEnv
              packages.apk-tools
              yq
            ];
          };
          apps.openwrt-feed-sync = mkApp { drv = openwrt; };
          packages.apk-tools = pkgs.apk-tools.overrideAttrs (prevAttrs: rec {
            version = "3.0.15";
            src = pkgs.fetchFromGitLab {
              domain = "gitlab.alpinelinux.org";
              owner = "alpine";
              repo = "apk-tools";
              rev = "v${version}";
              hash = "sha256-XzfDRbfxOFoVlXyjdpm/pVtv3TTcLBFCiODgvIPgVdg=";
            };
          });
        }
      )
      // {
        overlays.default = final: prev: {
          openwrt-feed-sync = prev.callPackage ./openwrt/package.nix { };
        };
      }
    );
}
