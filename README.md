# Barman Blood

This repository is the **initial bootstrap** for a planned rewrite of Barman in the Blood language. It is not feature-complete and does not currently provide the existing Barman status-bar behavior, plugins, media controls, launchd integration, or NixOS/nix-darwin module.

## Current scope

The Blood CLI implements top-level usage, `server --help`, and `config path`; other commands fail explicitly while their implementations are ported. Internal, not-yet-wired components cover parts of configuration, layout, IPC framing, Lua 5.4 and AppKit. This is only a starting point; no Rust implementation has been copied into this repository.

## Build and test

The Nix flake currently supports **macOS arm64 only**. It fetches the Blood 0.0.25 macOS arm64 release archive, which includes the matching `std-store`, and builds this project's Blood source with that toolchain:

```sh
nix build
./result/bin/barman server --help
```

For development, enter the Nix shell to use the pinned Blood compiler and Lua 5.4 library. The shell copies the Nix-provided library into the ignored `lib/` directory for Blood's FFI linker:

```sh
nix develop
blood check
blood test
blood lint
blood build barman_blood.main -o ./barman-blood
```

The upstream Blood compiler release archive, TOML package source, and nixpkgs input are pinned. A first local Blood package fetch may require network access; the Nix build stages the pinned TOML source and builds offline. `blood lint` currently reports unwired exports for components awaiting integration.
