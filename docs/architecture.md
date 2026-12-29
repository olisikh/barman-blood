# Architecture

Barman is a macOS bar host for Lua 5.4 widgets. The CLI, AppKit adapter, and Lua runtime ship in one executable; the CLI talks to a running host over a per-user Unix socket. The [Rust Barman project](https://github.com/olisikh/barman) is the compatibility reference. Compare against a known revision: the two implementations can differ on features added since the rewrite.

## Source map

`package.blood` defines the package, entry point, and native link symbols. Blood discovers files under `src/` and resolves symbols by `namespace`, independent of the directory layout. The directories group code by ownership:

| Directory | Owns | Start here |
| --- | --- | --- |
| [`cli`](../src/cli) | Command routing, options, terminal output, and config/package/server command orchestration. | [`main`](../src/cli/main.blood) binds services and writes output. [`cli_route`](../src/cli/cli_route.blood) selects a typed action and option offset without OS effects. [`cli_execute`](../src/cli/cli_execute.blood) maps actions to command handlers. |
| [`config`](../src/config) | Config paths, snapshots, locking, interrupted-write recovery, recursive default/user merge, and structural validation. | [`config_snapshot`](../src/config/config_snapshot.blood), [`transaction_recovery`](../src/config/transaction_recovery.blood), [`config_layers`](../src/config/config_layers.blood), and [`core_config`](../src/config/core_config.blood). |
| [`packages`](../src/packages) | Package specs/collections, local and Git source resolution, locked materialization, and lockfile representation. | [`package_specs`](../src/packages/package_specs.blood), [`package_sources`](../src/packages/package_sources.blood), [`git_packages`](../src/packages/git_packages.blood), and [`package_lock`](../src/packages/package_lock.blood). |
| [`plugins`](../src/plugins) | Manifest and settings, protected Lua calls, callback validation, event routing, and per-plugin animation schedules. | [`plugin_manifest`](../src/plugins/plugin_manifest.blood), [`plugin_runtime`](../src/plugins/plugin_runtime.blood), and [`lua`](../src/plugins/lua.blood). |
| [`model`](../src/model) | Typed widget contents, item and display updates, style precedence, group ordering, geometry, and layout calculations. No native windows or Lua handles. | [`content_model`](../src/model/content_model.blood), [`content_apply`](../src/model/content_apply.blood), [`style_model`](../src/model/style_model.blood), [`layout`](../src/model/layout.blood), and [`geometry`](../src/model/geometry.blood). |
| [`bar`](../src/bar) | Pure hit-testing and interaction rules, retained rendering, and native window, view, event, and font calls. | [`bar_interaction`](../src/bar/bar_interaction.blood) returns effects from input. [`bar_render`](../src/bar/bar_render.blood) draws items from layout groups and widget state. [`appkit_bar`](../src/bar/appkit_bar.blood) owns Objective-C FFI and ABI handling. |
| [`host`](../src/host) | Package inspection and assembly of a live bar, plugin sessions, UI events, and the IPC loop. | [`local_inspection`](../src/host/local_inspection.blood), [`host_config`](../src/host/host_config.blood), [`host_run`](../src/host/host_run.blood), and [`host_session`](../src/host/host_session.blood). |
| [`platform`](../src/platform) | Framed JSON IPC, socket/process-slot ownership, signal polling, launchctl, and LaunchAgent files. | [`ipc`](../src/platform/ipc.blood), [`daemon_runtime`](../src/platform/daemon_runtime.blood), [`daemon_client`](../src/platform/daemon_client.blood), and [`launchd_install`](../src/platform/launchd_install.blood). The daemon runtime has no AppKit dependency. |

## From config to a running widget

1. `host_config.load` recovers and reads a snapshot, merges the sibling defaults with the user file, validates the configuration, then calls `local_inspection`. Inspection resolves packages, validates declarations and qualified IDs such as `clock.time`, and builds the layout groups. A preparation helper uses temporary Lua states; the host checks its data without running the initializers again.
2. `host_session.open_prepared` starts the live Lua workers, registers package fonts, and creates retained AppKit panels. Declaration inspection and live loading use separate Lua states; plugin authors should make `init` safe to repeat. The workers use bounded queues and return typed item updates.
3. `host_run` owns the Unix listener and process slot, starts the session's timers, and alternates a session pump with a bounded IPC poll. The transport checks the accepted client's UID and bounds request frame reads. `host_pointer.blood` translates native input into bar interaction effects and synchronizes popup and menu windows. The session also dispatches tick and animation events and checks for screen changes.
4. A plugin dispatch produces typed updates and can remove a failed runtime. `host_items.apply` removes its qualified items, then applies remaining updates in order and returns the affected IDs and any errors. The session refreshes retained views, updates transient UI state as needed, and publishes changed plugin status and diagnostics at the next IPC poll.
5. A reload prepares a replacement and keeps the listener and process slot. A stop request or shutdown signal closes the Lua runtimes, windows, and listener. Package mutations use the same live replacement path after publication.

## Publishing package and layout changes

[`management_command`](../src/cli/management_command.blood) acquires the host slot for a stopped-host edit, or submits a [typed request](../src/platform/management_wire.blood) to the running host. It never falls back to local writes after an IPC error. [`package_management`](../src/host/package_management.blood) prepares the candidate and validates its configuration against the proposed Git pins. The live host checks the request's config path and stages a replacement session while keeping the old one active. [`transaction_recovery`](../src/config/transaction_recovery.blood) rechecks the user config, defaults, and lockfile under the writer lock; two-file publications use the recoverable journal. The live host replaces the session and snapshot before replying successfully. The host polls a bounded preparation subprocess and forwards its progress frames. A replacement is published only after the inspection and all required live startup acknowledgments succeed. The host thread owns publication and activation.

## Painting widgets

[`bar_render`](../src/bar/bar_render.blood) retains item and nested node decorations as well as content views for both bars and popups. Layers clip the original paint bounds separately from the interactive rectangles. [`style_sheet`](../src/model/style_sheet.blood) resolves selector rules against the widget ancestry. [`image_source`](../src/bar/image_source.blood) opens a bounded file and decodes the same checked bytes through ImageIO. Up to two [image workers](../src/host/image_workers.blood) return destination-sized rasters. The session owns the native views and a [byte-budgeted LRU](../src/bar/image_cache.blood); rejections reserve widget space and enter host diagnostics.

## Making changes

- Keep widget data and calculations in `model`. Keep native calls in `bar/appkit_bar`, and translate between native events and the pure interaction model in `host/host_pointer`.
- Keep socket framing and request handling in `platform`, independent of scheduling and AppKit. `host_run` coordinates the loop; `host_session` owns the state and resources of one generation.
- Leave CLI option parsing in the command that owns it. Update routing tests when adding a command and keep stdout, stderr, and exit status covered by the [CLI comparison script](../scripts/check-cli-parity).
- Add behavior tests beside the owning Blood module. Run the [live host smoke](../scripts/check-host-smoke) on macOS when changing host, view, or plugin code. It uses the [clock example](../examples/clock) and an isolated home directory; it cannot verify physical pointer gestures or display changes.
- Keep this map current when responsibilities move. Update the [widget guide](widgets.md) when changing the Lua contract or its example.
