# Barman Blood

This repository is the **initial bootstrap** for a planned rewrite of Barman in the Blood language. It is not feature-complete and does not currently provide the existing Barman status-bar behavior, plugins, media controls, launchd integration, or NixOS/nix-darwin module.

## Current scope

The project contains a tiny Blood executable that prints an explicit incomplete-status message, plus a test for that behavior. This is only a compiling starting point; no Rust implementation has been copied into this repository.

## Build and test

The Nix flake currently supports **macOS arm64 only**. It fetches the Blood 0.0.25 macOS arm64 release archive, which includes the matching `std-store`, and builds this project's Blood source with that toolchain:

```sh
nix build
./result/bin/barman-blood
```

On a host with Blood 0.0.25 available, the project can also be validated directly:

```sh
blood check
blood test
blood lint
blood build barman_blood.main -o ./barman-blood
```

The upstream Blood compiler release archive and the nixpkgs input are pinned by the flake and `flake.lock`.
