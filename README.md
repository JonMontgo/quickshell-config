# Quickshell configs

```
~/.config/quickshell/
├── lib/
│   └── Theme.js          # shared theme library (single source of truth)
├── launcher/
│   ├── shell.qml         # fuzzy app launcher + VPN/1Password/Windows pages
│   ├── Theme.js -> ../lib/Theme.js
│   └── ...
└── bar/
    ├── shell.qml         # Waybar replacement
    ├── Theme.js -> ../lib/Theme.js
    ├── *Popup.qml        # hover/click popups
    ├── ResizeOsd.qml     # resize-submap OSD
    ├── DictationOsd.qml  # voice bars while Handy records
    ├── PillGlow.qml      # glowing outline used by DictationOsd
    ├── weather.conf      # optional weather location override
    └── scripts/          # bar-sys.py, bar-hypr.py, bar-weather.py, bar-vpn.py
```

## Shared theme

`lib/Theme.js` contains the full Nord palette (`nord0` … `nord15`) plus
semantic aliases and UI constants. The configs import it through symlinks so
there is only one file to edit:

```qml
import "Theme.js" as Theme
```

Use it like:

```qml
color: Theme.bg
color: Theme.accent
color: Theme.red
color: Theme.withAlpha(Theme.nord8, "80")
font.family: Theme.font
font.pixelSize: Theme.fontSize
```

Available aliases:

- Backgrounds: `bg`, `bgAlpha`, `base`, `base2`, `hover`, `surface`, `overlay`, `scrim`
- Borders: `border`, `borderSoft`, `borderBottom`
- Text: `text`, `textBright`, `textDim`, `muted`, `dim`
- Accent/status: `accent`, `accent2`, `accentBlue`, `accentAlpha`, `green`, `yellow`, `orange`, `red`, `purple`
- Fonts: `font`, `fontMono`, `fontSize`, `fontSizeSmall`, `fontSizeLarge`, `fontSizeXL`, `fontSizeTitle`, `fontSizeInput`, `fontSizeRow`, `fontSizeSub`, `fontSizeHint`, `fontSizeIcon`, `fontSizeHuge`
- Geometry: `radius`, `radiusSmall`, `radiusLarge`, `gap`, `padding`

Do **not** edit `launcher/Theme.js` or `bar/Theme.js` directly — they are
symlinks to `lib/Theme.js`.

## Bar

The Waybar replacement lives at `bar/shell.qml`.

Start/restart:

```bash
qs -p ~/.config/quickshell/bar/shell.qml -d
```

Stop:

```bash
qs kill -p ~/.config/quickshell/bar/shell.qml
```

The bar is started from `~/.config/hypr/hyprland.lua` in the
`hyprland.start` handler. Waybar is no longer autostarted (the package is still
installed if you want to switch back).

Features:

- **Workspaces** — click to focus, scroll to move between workspaces. Uses the
  Lua dispatcher (`hl.dsp.focus({ workspace = ... })`) because this Hyprland
  config runs the Lua backend. A workspace turns red when one of its windows
  asks for attention (for example clicking a link that opens in a browser on
  another workspace) and stays that way until you focus that workspace.
- **Volume** — default output volume; hover for output and input sliders.
- **Keep awake** — the eye icon left of the volume controls a Wayland idle
  inhibitor. Click to toggle: an open eye means the screen will not lock from
  idling, a muted crossed-out eye means normal idle/lock behaviour.
- **Weather** — current conditions next to the volume; hover for the next few
  hours, a 5-day forecast, highs/lows, humidity, wind, rain chance, and
  sunrise/sunset. It locates itself from your public IP, keeps using the last
  non-VPN location while a VPN is connected, and can be pinned in
  `bar/weather.conf`.
- **Network** — SSID/signal or Ethernet; hover for IP and gateway.
- **VPN** — shows `VPN On` right after the network indicator while a WireGuard
  or NordVPN tunnel is connected; hover to see the active connection and a
  Disconnect button. State comes from the launcher's `vpn.sh` backend, polled
  every 3 seconds.
- **Focused window** — the center shows only the focused window's title.
- **System** — CPU, RAM, and temperature are one bar item; hover it for the
  detailed breakdown (per-core load, load average, top processes, memory
  breakdown, sensors, disk).
- **Brightness** — hover for a brightness slider.
- **Battery** — hover for state, time remaining, health, and the power profile
  picker. While discharging, the bar text and icon turn orange below **20%** and
  red below **10%**. At **10%**, a warning pops out beneath the bar widget for 5
  seconds; at **5%**, a critical warning pops into the center of the screen for
  5 seconds. Plugging in the charger (or clicking an alert) dismisses it early.
- **Clock** — hover for a live date/time and month calendar.
- **Tray** — shows up to 3 app-service icons. Hover (or right-click) one for the
  app's name, status, and its own menu, with submenus expanding in place;
  left-click opens the app. The down arrow lists every item when there are more.
- **Resize OSD** — `Super+R` enters Hyprland's resize submap and a bottom-center
  Nord glass card shows `h`/`j`/`k`/`l` (narrower / taller / shorter / wider)
  plus `-`/`+` to decrease / increase the global gaps, and Esc / Super+R to
  exit. Hyprland blurs the `quickshell-resize-osd` layer through a layer rule
  in `hyprland.lua`; the OSD only exists while the submap is active. The gap
  keys call `~/.config/hypr/scripts/gaps.sh`, which adjusts `gaps_in` and
  `gaps_out` at runtime.

- **Dictation OSD** — a top-center pill with live voice bars and a glow that
  brightens as you speak, shown while Handy is recording. It appears when Handy opens its microphone stream in PipeWire and
  disappears when that stream closes, so it needs Handy's "always-on
  microphone" setting to stay off. The bars come from
  `bar/scripts/bar-dictation.py` (needs `python-numpy`), which listens to the
  default microphone and only runs while the pill is showing.

IPC helpers (useful for debugging):

```bash
qs ipc -p ~/.config/quickshell/bar/shell.qml call bar popup system
qs ipc -p ~/.config/quickshell/bar/shell.qml call bar trayMenu 0
qs ipc -p ~/.config/quickshell/bar/shell.qml call bar hide
qs ipc -p ~/.config/quickshell/bar/shell.qml call bar state
qs ipc -p ~/.config/quickshell/bar/shell.qml call bar toggleKeepAwake
qs ipc -p ~/.config/quickshell/bar/shell.qml call bar testBatteryAlert low
qs ipc -p ~/.config/quickshell/bar/shell.qml call bar testBatteryAlert critical
qs ipc -p ~/.config/quickshell/bar/shell.qml call bar testBatteryAlert dismiss
```

Data comes from two long-running Python feeds:

- `bar/scripts/bar-sys.py` — CPU, memory, temperatures, disk, network, backlight.
- `bar/scripts/bar-hypr.py` — workspaces, urgency hints, and the focused window.
- `bar/scripts/bar-weather.py` — current weather and forecast from Open-Meteo
  (no API key). Location override lives in `bar/weather.conf`; the last non-VPN
  location is cached in `~/.cache/quickshell/weather-location.json`.
- `bar/scripts/bar-vpn.py` — active WireGuard/NordVPN connection, using the
  launcher's `vpn.sh status` output.

## Launcher

The fuzzy launcher is documented in `launcher/README.md`. It uses the same
shared theme via its `Theme.js` symlink.
