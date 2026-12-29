# Rust parity

The reference is [Rust Barman `3891859`](https://github.com/olisikh/barman/tree/3891859ead64e170001e26b15492a67cd33f8d21). A pinned comparison makes differences reproducible.

| Behavior | Blood implementation and verification |
| --- | --- |
| Selector styles | `[style."selector"]` rules match widget classes, states, and ancestry. Default and user rules keep separate precedence. Existing valid `[theme]` and `[items]` configurations still load. The [CLI comparison](../scripts/check-cli-parity) matches all 124 cases, including effective TOML, JSON, and YAML. |
| Styled boxes | Bar and popup nodes have separate paint and content clips, with rounded edges, padding, margins, and borders. Native tests exercise the view hierarchy; layout tests check placement and hit rectangles. |
| Package management | Typed IPC stages candidates off the AppKit thread and streams progress. The host keeps serving the active session while a candidate prepares and waits for its plugin workers. The [management smoke](../scripts/check-management-smoke) tests slow Git, rollback, and mixed Rust/Blood client–host pairs. |
| Images | Two worker processes decode and rasterize to the destination pixels. The cache keys include source revision, fit, box, and display scale. The [image smoke](../scripts/check-image-smoke) checks raster bytes, source limits, cache invalidation, and nonfatal diagnostics. |
| Lua execution | Each live plugin runs in a bounded duplex worker with an eight-event queue and a cooperative instruction budget. The [plugin worker smoke](../scripts/check-plugin-worker-smoke) covers blocked native callbacks, persistent state, shutdown, and rejection before publication when startup fails. |
| nix-darwin | `services.barman.settings` matches the Rust settings interface; old Blood option names remain aliases. The [evaluation test](../nix/darwin-module-test.nix) checks both interfaces without activating a LaunchAgent. |

## Remaining verification and differences

- **Pointer and display verification:** [The pointer smoke](../scripts/check-pointer-smoke) requires macOS event-posting permission and a single display. It returned skip (77) on the development host. Real clicks, hover transitions, and display hot-plug remain unverified. Geometry and native hierarchy tests do not replace those checks.
- **Startup timeout granularity:** The initial config inspection has one bounded helper for the batch. A blocked plugin initializer can time out the batch. Rust can abandon an individual blocked startup while keeping the others. Live Lua callbacks run separately after inspection.
- **Worker differences:** Blood uses subprocesses and Rust uses threads. Blood authorizes and performs durable publication on the host thread; Rust also performs publication on a worker. Slow-disk responsiveness has not been measured. Exact diagnostics outside the differential fixtures, including ordering and multiplicity for complex selector conflicts, are not established.
