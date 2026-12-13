# qlty-flake

> **Note:** This is an **unofficial** Nix flake for [qlty-cli](https://github.com/qltysh/qlty) and is not affiliated with or endorsed by Qlty Software Inc.

Nix flake packaging the prebuilt GitHub release binaries of `qlty-cli` for `x86_64-linux`, `aarch64-linux`, `x86_64-darwin`, and `aarch64-darwin`.

## Usage

Run `qlty` directly:

```sh
nix run . -- --version
```

Build the package:

```sh
nix build .
./result/bin/qlty --version
```

## Using in Another Flake

Add `qlty-flake` to your `inputs` and use either `packages.${system}.qlty` or `overlays.default`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    qlty-flake.url = "github:your-org/qlty-flake";
  };

  outputs = { nixpkgs, qlty-flake, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true; # qlty is licensed under BSL-1.1
        overlays = [ qlty-flake.overlays.default ];
      };
    in {
      # pkgs.qlty is now available
    };
}
```

## Updating

The update script fetches the release version and per-platform SHA256 hashes from GitHub and updates `sources.json` without needing any manual `.nix` edits (requires `curl`, `jq`, and `nix`):

```sh
# Update to the latest release
./scripts/update.sh

# Update to a specific version
./scripts/update.sh 0.680.0
```

A scheduled GitHub Actions workflow ([`.github/workflows/update.yml`](.github/workflows/update.yml)) also checks for new releases weekly (Mondays at 06:00 UTC) and can be triggered manually via `workflow_dispatch`.
