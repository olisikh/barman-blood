# Barman Blood

This repository is a Blood-language rewrite of Barman. It preserves the reference CLI surface, Lua 5.4 plugin runtime, AppKit status-bar host, IPC protocol, launchagent management, config layering/recovery, and Nix packaging. The Rust implementation is kept as the behavioral oracle; this rewrite has been verified against it with differential CLI tests and live host smokes.

## Current scope

- **CLI:** `config path`, `show`, `view` (stored and effective TOML/JSON/YAML), `check`, `edit`, `layout show|move|select`; `plugin check|install|remove|update` including Git packages and lockfiles; `server install|status|start|stop|restart|run|reload|plugins`.
- **Configuration:** layered user/default TOML merge, serde-compatible schema errors, safe snapshots, interrupted transaction recovery, comment-preserving layout/lock/config mutations, LaunchAgent plist generation, and running-host reload.
- **Plugins:** Lua 5.4 via Blood FFI with protected boundaries, manifest and declaration validation, `init`/`tick`/`animation`/item events, handler validation, `ItemUpdate`/`DisplayUpdate` application, per-plugin animation intervals, and matching Lua error/traceback diagnostics.
- **Host/UI:** Unix-socket IPC host, AppKit bar panels across displays with screen identity/configuration monitoring, styled text/glyph/SF Symbol/image content, image fit modes, custom font names/weights, item backgrounds/borders/corner radius, hit testing, hover/pressed states, popups, context menus, selective panel/item refresh, signal cleanup, and display selectors.
- **Nix:** native arm64 and Intel macOS builds, pinned Blood compiler and Lua 5.4, staged offline TOML source, signed app bundle, and nix-darwin module.

Remaining parity gaps are tracked honestly: host-owned typed package-management publication while a host is running (the Blood CLI currently mutates configuration locally and requests a host reload; the `manage` command is recognized but reports missing/unsupported operations), image resource/cache limits and diagnostics, node-level background rendering outside item boxes, and interactive pointer verification (popup/menu click behavior is covered by pure tests and host wiring but cannot be synthetically clicked in a headless shell). `blood lint` still reports warnings for tested/unwired helpers and style advice.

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

The upstream Blood compiler release archive, TOML package source, and nixpkgs input are pinned. A first local Blood package fetch may require network access; the Nix build stages the pinned TOML source and builds offline. Server lifecycle commands use `/bin/launchctl` and honor a `BARMAN_LAUNCHCTL` executable override for testing or custom launch environments.
