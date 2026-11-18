# Quickshell launcher

A single Nord-themed fuzzy launcher for Hyprland that replaces the old
`switcher.py` + standalone VPN/1Password scripts. It supports arbitrarily
nested pages: every item either runs an action or opens another page.

## Files

```
~/.config/quickshell/launcher/
├── shell.qml                       # the launcher UI + page stack
├── toggle.sh                       # starts the daemon if needed, then invokes IPC
└── scripts/
    ├── vpn.sh                      # WireGuard + NordVPN backend (JSON on stdout)
    └── 1password.sh                # 1Password item/field backend (JSON on stdout)
```

## Keybinds

These are already wired into `~/.config/hypr/hyprland.lua` (the active config):

| Keys | Action |
| --- | --- |
| `Super + Space` | Toggle the launcher (apps + VPN/1Password/Windows items) |
| `Super + Shift + V` | Open the launcher directly on the VPN page |
| `Super + Shift + P` | Open the launcher directly on the 1Password page |
| `Super + Ctrl + Space` | Open the window switcher page |

`~/.config/hypr/hyprland.conf` (hyprlang) is **not** the active config and still
points at `hyprlauncher`. If you ever revert to it, add the same binds there.

## How nesting works

`shell.qml` keeps a `pageStack`. An item with `open:` pushes a page; an item
with `run:` executes something. Select the `← Back` entry at the top of a page
to go back, and `Esc` closes the launcher from any depth.

Current pages:

- **Root** - special actions at the top, followed by all desktop applications.
- **VPN** - WireGuard profiles, NordVPN quick connect, countries -> cities, groups.
- **1Password** - item list -> fields; selecting a field copies it to the clipboard.
- **Windows** - open Hyprland windows; selecting one switches to its workspace
  and focuses it.

Type to fuzzy-filter, `Up`/`Down` (or `Ctrl+P`/`Ctrl+N`) to move, `Enter` to
select, and `Esc` to close the launcher. Use the `← Back` entry to go back.

## Search ranking

The app name is scored first: exact match > prefix > word-boundary substring >
substring > fuzzy subsequence. Comment, generic name, keywords, and desktop ID
are only a fallback, with contiguous matches and a much lower weight. So `dis`
ranks Discord and Disk Usage Analyzer above Obsidian, and `disc` matches
Discord without pulling in Disk Usage Analyzer through its comment.

## VPN notes

- WireGuard profiles are read from `~/.config/vpn/*.conf`.
- Selecting one imports it into NetworkManager on first use (same approach as
  the i3 desktop script) and brings it up with `nmcli`. It disconnects any
  active VPN first.
- NordVPN is available when the `nordvpn` CLI is installed and logged in.

## 1Password notes

- This machine uses the **1Password desktop app integration**, so the helper
  does *not* set `OP_BIOMETRIC_UNLOCK_ENABLED=false` and does not ask for the
  master password. `op` talks to the running 1Password app.
- `op whoami` is not a reliable signed-in check with app integration (it can
  report "account is not signed in" while `op item list` works), so the check
  is a real item load plus a short grace timer.
- If the app is locked, `op item list` blocks waiting for authentication. After
  ~1.2 seconds the launcher hides itself so the 1Password/system auth prompt is
  not behind the overlay, sends a notification, and reopens on the 1Password
  page automatically when `op` succeeds.
- The helper gives up after 60 seconds. If that happens you get a notification;
  press `Super + Space` to reopen and use **Retry**.
- The item list is cached in memory after the first successful load. Use
  **Refresh 1Password items** on the 1Password page to re-read it.
- Passwords and OTPs are masked in the preview. Selecting a field copies the
  real value with `wl-copy`; the value never goes through the QML model.

## Restarting / debugging

```bash
# Restart the daemon
qs kill -p ~/.config/quickshell/launcher/shell.qml
qs -p ~/.config/quickshell/launcher/shell.qml -d

# Inspect the IPC surface
qs ipc -p ~/.config/quickshell/launcher/shell.qml show

# Current page state (also useful for scripting)
qs ipc -p ~/.config/quickshell/launcher/shell.qml call launcher state

# Test search ranking without opening the UI
qs ipc -p ~/.config/quickshell/launcher/shell.qml call launcher search disc

# Focus a window by address (the window switcher uses this)
qs ipc -p ~/.config/quickshell/launcher/shell.qml call launcher focus 0x...

# Logs
qs log -p ~/.config/quickshell/launcher/shell.qml -t 100
```

The old `hyprlauncher` daemon is still started by the config as a fallback, but
the `Super + Space` binding now goes through `toggle.sh`.
