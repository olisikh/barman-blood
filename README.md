# Barman Blood

This repository is the **initial bootstrap** for a planned rewrite of Barman in the Blood language. It is not feature-complete and does not currently provide the existing Barman status-bar behavior, plugins, media controls, launchd host lifecycle, or complete Nix integration.

## Current scope

The Blood CLI implements top-level usage, `server --help`, `config path`, basic `config show`, stored `config view` and effective views (TOML, JSON and YAML) for local and locked Git plugin packages, basic `config check` for configurations with no content or local plugin packages (declaration loading and `init` execution; event callbacks are decoded in primitives but not yet dispatched by a host), `server install` / `server status` for the login LaunchAgent, and daemon requests for `server reload` / `server plugins`, read-only `config layout show`, `config layout move` / `config layout select`, plus `config edit` with safe config creation, `plugin check` including Git remote HEAD comparison against the lockfile and locked Git package resolution for inspection, `plugin install` / `plugin remove` for local and Git packages, and `plugin update` for local and Git-pinned packages (checkout fetch, lockfile publication, seeding, widget selection, layout updates, and running-host reload). `config view --effective` for configurations with package/plugin failures and other commands fail explicitly while their implementations are ported. The foreground `server run` host displays an AppKit bar for text, glyph, SF Symbol and local image content across all or the active screen, drains AppKit events, and handles `SIGINT`/`SIGTERM` with runtime-lock and socket cleanup (popups, menus, item actions and live redraw remain unimplemented). (images, popups, menus, item actions and live redraw remain unimplemented). Other not-yet-wired components cover configuration schemas and layering, safe snapshots and transaction recovery, layout, launch-agent formatting, IPC framing, Lua 5.4 and AppKit. This is only a starting point; no Rust implementation has been copied into this repository.

## Build and test

The flake provides native arm64 and Intel macOS package outputs. The arm64 output uses the Blood 0.0.25 macOS arm64 archive and matching `std-store`; the Intel output is cross-compiled on an arm64 macOS builder using Blood's `x86_64-apple-darwin` target, an x86_64 Lua 5.4 dylib, and the builder's macOS SDK/AppKit:

```sh
nix build .#packages.aarch64-darwin.default
nix build .#packages.x86_64-darwin.default
```

The Intel derivation has `aarch64-darwin` as its build platform, so an Intel-only Nix machine cannot build it directly. Configure an `aarch64-darwin` remote builder for the `x86_64-darwin` package output; the derivation uses the pinned nixpkgs Apple SDK for framework linkage. The x86 binary is not run by its build derivation; validate it under Rosetta 2 or on an Intel Mac. Both builds stage the locked TOML source offline. AppKit is linked by Blood's existing `package.blood` macOS FFI configuration. The outputs include `Applications/Barman.app` with the reference bundle identifier and designated requirement; `darwinModules.default` / `darwinModules.barman` expose the nix-darwin service module.

For development, enter the Nix shell to use the pinned Blood compiler and Lua 5.4 library. The shell copies the Nix-provided library into the ignored `lib/` directory for Blood's FFI linker:

```sh
nix develop
blood check
blood test
blood lint
blood build barman_blood.main -o ./barman-blood
```

The upstream Blood compiler release archive, TOML package source, and nixpkgs input are pinned. A first local Blood package fetch may require network access; the Nix build stages the pinned TOML source and builds offline. `blood lint` currently reports unwired exports for components awaiting integration.
Server lifecycle commands use `/bin/launchctl` and honor a `BARMAN_LAUNCHCTL` executable override for testing or custom launch environments.
