# Rust parity

The reference is [Rust Barman `3891859`](https://github.com/olisikh/barman/tree/3891859ead64e170001e26b15492a67cd33f8d21). A pinned comparison makes differences reproducible.

| Behavior | Blood implementation and verification |
| --- | --- |
| Selector styles | `[style."selector"]` rules match widget classes, states, and ancestry. Default and user rules keep separate precedence. Existing valid `[theme]` and `[items]` configurations still load. The [CLI comparison](../scripts/check-cli-parity) matches all 156 cases, including target-specific conflicts and merged border validation. |
| Styled boxes | Bar and popup nodes have separate paint and content clips, with rounded edges, padding, margins, and borders. Native tests exercise the view hierarchy; layout tests check placement and hit rectangles. |
| Package management | Typed IPC stages candidates off the AppKit thread and streams progress. The host serves the active session while a candidate prepares, its plugin workers report ready, and an authorized worker publishes to disk. The [management smoke](../scripts/check-management-smoke) tests slow Git, rollback, updates when a newly selected plugin is absent from the old pin, and mixed Rust/Blood client–host pairs. The old checkout is inspected best-effort for update selection and progress; the proposed checkout must still pass strict validation before publication. The [publication protocol check](../scripts/check-publication-worker) verifies complete requests, truncated input, and stale snapshots. The [publication smoke](../scripts/check-publication-smoke) holds a complete, authorized request before the real worker commits. Replacement panels remain hidden until activation. On arm64 and x86_64 under Rosetta, it confirms that the active session remains available and stop waits for publication. |
| Images | Two worker processes decode and rasterize to the destination pixels. The cache keys include source revision, fit, box, and display scale. The [image smoke](../scripts/check-image-smoke) checks raster bytes, source limits, cache invalidation, and nonfatal diagnostics. |
| Layered settings | Default-only settings for absent packages are allowed. Explicit user settings for an absent package appear as configuration diagnostics. |
| Package identities | Duplicate manifests do not start. If two packages declare the same qualified item ID, both are reported as failed and unrelated packages can still run. Live workers must confirm their inspected item IDs before they can activate. |
| Lua data | Empty map/list fields, settings control bytes, menu fields, and nonblank display selectors are covered by the CLI differential or live callback smokes. |
| Lua execution | Each live plugin runs in a bounded duplex worker with an eight-event queue and a cooperative instruction budget. Startup probes have independent deadlines. The [plugin worker smoke](../scripts/check-plugin-worker-smoke) covers blocked native callbacks, persistent state, shutdown, rejection before publication, and a timed-out declaration that leaves healthy widgets running. |
| Pointer routing | Tests cover hover enter/leave, matching press/release, and popup actions without node IDs. A native test uses the app-local AppKit queue to open a popup, navigate and dismiss a menu, and check click, hover, and menu-action delivery to a live Lua worker. The renderer scopes hover and press to the originating bar. |
| Displays | Bar panels use CoreGraphics UUIDs and numbers as well as display names. Bounds-only changes reposition a popup without replacing the bar. Tests cover display add/remove, movement, scale, and identity using fixed snapshots. Removal and reattachment run through real AppKit window reconciliation and verify hover-leave delivery to the widget. The read-only [display smoke](../scripts/check-display-smoke) checks that the floating bars match Rust’s top-edge frames on extended displays, including switching between `all` and `active`. |
| nix-darwin | `services.barman.settings` matches the Rust settings interface; old Blood option names remain aliases. The [evaluation test](../nix/darwin-module-test.nix) checks both interfaces without activating a LaunchAgent. |

To run the native interaction and topology test with a real Lua worker in a macOS GUI session:

```sh
BARMAN_TEST_HOST_BINARY=/absolute/path/to/barman \
  nix develop -c blood --frozen test -k 'native event queue opens'
```

## Remaining verification and differences

- **Pointer and display verification:** [The pointer smoke](../scripts/check-pointer-smoke) requires an active macOS display and event-posting permission. The development session has returned skip (77) at preflight. The native test covers AppKit event translation, Lua dispatch, and topology reconciliation without posting system events. Physical input delivery and physical monitor hot-plug have not been exercised.
- **Legacy compatibility:** Blood also accepts the older item-level `padding`, `foreground`, and `background` Lua fields. Use `style` for widgets that need to run on both hosts.
- **Worker differences:** Blood uses subprocesses and Rust uses threads. Like the Rust reference, inspection tests one changed content-node state at a time; it does not exhaust simultaneous state changes on multiple nodes.
