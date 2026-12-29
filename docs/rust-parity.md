# Rust parity work

Behavior reference for this work: [Rust Barman `3891859`](https://github.com/olisikh/barman/tree/3891859ead64e170001e26b15492a67cd33f8d21). Keeping the revision fixed makes a mismatch reproducible. The Rust style schema changed after the rewrite; the three implementation gaps below are separate from migrating existing Blood configurations to that newer schema.

| Unit | Delivered | Proof |
| --- | --- | --- |
| Nested node backgrounds | Retain resolved node backgrounds and borders for bar and popup trees, and refresh them without changing hit targets. | Tests for state precedence and clipped placement. |
| Image resource handling | Bound encoded files at 32 MiB, source dimensions at 4096 pixels, decoded memory at 64 MiB per image, and retained cache cost at 128 MiB per session. Failures are nonfatal and reported. | Decoder and eviction tests; [native image smoke](../scripts/check-image-smoke) exercises file changes and rejection while widgets keep running. |
| Host-owned management | Route install, remove, update, update-all, select, and layout move through typed IPC. Stage and validate before publication; keep the listener across live replacements. Use the same publication path under the host slot when stopped. | [Management smoke](../scripts/check-management-smoke) checks valid edits, wrong-path and broken Git rejection, disk state, and listener continuity. It passes with either implementation as client or host. Pass a second binary to test a mixed pair. |

## Remaining differences

1. **Style schema and CLI output.** Port Rust's selector-based configuration and effective-view representation with a compatibility migration for existing theme and item overrides. The full CLI comparison against `3891859` matches 102 of 116 cases. All 14 output differences also occur in the pre-change Blood binary; exit statuses match in all 116. The first difference is the extra `padding = 0` field in Blood’s effective TOML. Use `scripts/check-cli-parity --keep-going` to see the full set.
2. **Management scheduling.** Preparation is synchronous on the Blood host and update progress is buffered. Match Rust's worker scheduling and incremental progress delivery, and prove that the bar continues to respond during slow updates and still rejects expired candidates.
3. **Image scheduling and rasterization.** Blood caches bounded source-resolution images and AppKit fits them. Rust decodes off-thread and caches destination-sized rasters keyed by fit, box, and display scale. Match the retained-view behavior while images are pending and measure responsiveness with many large sources.
4. **Nested clips.** Blood positions decoration views in the rectangular clip from layout. Rust's nested layer hierarchy also clips descendants to rounded node boundaries. Match that pixel behavior without changing hits.
5. **Interactive verification.** The unit tests cover popup/menu hit-testing, but the live smokes don't simulate physical clicks, hover transitions, or display hot-plug. Verify those on a macOS GUI session.

Keep the [repository scope](../README.md#current-scope) current as each gap closes. A passing Blood-to-Blood comparison guards against regressions; it does not establish full Rust parity.
