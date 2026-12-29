# PID-targeted pointer smoke

Run `scripts/check-pointer-smoke /absolute/path/to/barman` in an interactive macOS
session with exactly one active display. The driver requires existing event-posting
permission for its executable; it never requests permissions. Exit 77 means the
preconditions are unavailable and no passing interaction result was established.
The script creates a temporary HOME, config, plugin and IPC socket and terminates
only its own host. It checks the owner's on-screen window ID and bounds before
posting each mouse event directly to that host PID. It does not warp the cursor or
post global events. Keep the physical cursor outside the fixture windows: otherwise
the test skips, because this host falls back to global pointer position if an event
has no window.

The intended checks are a Lua callback with the bar node's ID/action, opening and
closing a click popup, and opening a context menu then dismissing it with Escape.
A failure or timeout is not a pass and may indicate that macOS did not deliver a
window-associated event to the host. WindowServer visibility and event-posting
permission vary by session and signing identity; the compiled temporary driver
may require its own existing authorization.

This is synthetic PID-directed input, not hardware input. It deliberately does not
move the global cursor: the host polls that cursor for hover, so hover enter/leave
and hover-triggered popups remain untested. Nor does it change display settings or
prove real display hot-plug. Unit tests for geometry are not a substitute for that.
