# Build a widget

A widget is an item exported by a Lua plugin. The plugin package is a directory containing `plugin.toml` and a Lua entry point, `init.lua` by default. Start with the [clock example](../examples/clock): its [manifest](../examples/clock/plugin.toml) sets the plugin ID and defaults; its [Lua code](../examples/clock/init.lua) declares `time` and updates it on every tick.

## Run the clock without touching your bar

Build `./barman` using the [development commands](../README.md#build-and-test), then run this from the repository root in a macOS GUI session. Press Ctrl-C to stop the foreground host.

```sh
(
  work=$(mktemp -d /tmp/barman-clock.XXXXXX) || exit 1
  trap 'rm -rf "$work"' EXIT
  mkdir "$work/home" "$work/cache"
  cp -R examples/clock "$work/clock"
  cat > "$work/config.toml" <<'TOML'
packages = ["./clock"]

[layout]
left = ["clock.time"]

[plugins.clock]
format = "%H:%M"
TOML
  export HOME="$work/home" XDG_CACHE_HOME="$work/cache"
  ./barman config check --config "$work/config.toml" &&
    ./barman server run --config "$work/config.toml"
)
```

Relative package sources resolve from the config file's directory. Layout positions use a qualified ID (`plugin_id.item_id`); callback updates use the plugin-local ID (`time`).

## Read and update widget state

- Return a table with `items`; each item declares an `id` and `content`, for example `{ type = "text", text = "Ready" }`. The plugin can populate `items` in `init(config, context)` before the host reads it.
- `config` merges `[defaults]` from the manifest with `[plugins.<plugin_id>]` from the bar configuration. `context` includes the package and cache directories, a monotonic clock, and `run(command)` for shell commands. Load only trusted plugins: Lua code can run commands and access local files. `config check` and other declaration inspection commands can execute `init`, too.
- `on_event(event)` sees host events including `tick` and any enabled `animation` events. Return `nil` for no changes, or an array of partial updates: `{{ id = "time", content = { type = "text", text = "Ready" } }}`. Event and return values are checked in [`plugin_runtime`](../src/plugins/plugin_runtime.blood) and [`content_model`](../src/model/content_model.blood).
- For a tiling-manager widget, read workspace state via the manager's local interface and turn it into items or content. Keep queries short: callbacks run in the plugin's own worker, but a long callback delays its next event. Route clicks through item handlers and use IDs for stable interaction targets. Keep manager-specific commands in the plugin; the bar host doesn't need to know about the manager.

Run [`scripts/check-host-smoke ./barman`](../scripts/check-host-smoke) to exercise the example through the live host, including tick dispatch and reload.

Right-click a widget with a `menu` to open its actions. Use the pointer or arrow keys to select an enabled entry, Return to activate it, and Escape to dismiss the menu. Separators and disabled entries cannot be selected.

## Choose a display

Items render on every selected bar unless they set `display`. Use the exact macOS display name, or `id:<CoreGraphics UUID or display number>` to distinguish displays with the same name. UUIDs are case-insensitive. A nonmatching selector hides the item. On an update, omit `display` to leave the selector alone, pass a string to replace it, or use `display = false` to clear it. The Lua context advertises this behavior as `display_scope_version = 2`.

## Style widgets with selectors

Add semantic classes to an item, content node, or popup in Lua: `classes = { "workspace", "active" }`. Classes affect styling only. In `config.toml` or its sibling `default.toml`, define rules against item IDs, plugin IDs, classes, states, and content ancestry:

```toml
[style."item[plugin=clock]#time"]
foreground = "#d8dee9"
padding = { left = 5, right = 5 }

[style."item[plugin=clock]#time[state=hover] > text"]
background = "#303846"
border = { radius = 4 }
```

Rules in the user file override default-file rules, regardless of specificity. Within a file, selectors with more IDs, then classes or attributes, then target types take precedence. At equal specificity, state rules override base rules. Conflicting rules at the same priority are rejected. Box dimensions and backgrounds stay on their target; typography and foreground inherit from the resolved parent.
