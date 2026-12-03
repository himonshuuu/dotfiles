# dotfiles

Arch Linux + Hyprland (Lua) with a Quickshell island bar.

| folder | what |
|---|---|
| `hypr/` | monitors, appearance, input, keybinds, autostart, window rules |
| `quickshell/` | GNOME-style top bar, OSD, notifications, app-grid launcher, window overview, power menu, lock screen, wallpaper, screenshot/recording, quick settings (Wi-Fi, Bluetooth, volume, brightness, DND, night light, power profiles, updates), polkit agent |
| `kitty/` | terminal |

## Install

```sh
git clone <repo-url> ~/.dotfiles
~/.dotfiles/install.sh
```

`install.sh` symlinks every folder in the repo into `~/.config`, backing up
anything already there to `<name>.bak.<timestamp>`. It is safe to re-run.

- `-n`, `--dry-run` — show what it would do
- `--unlink` — remove the links this repo created

## IPC

```sh
qs ipc call <target> <function>
```

Targets: `notifcenter`, `notifviewer`, `launcher`, `powermenu`, `quicksettings`,
`calendar`, `caffeine`, `nightlight`, `powerprofile`, `updates`, `recorder`,
`cheatsheet`, `overview`, `clipboard`, `battery`, `display`, `audio`,
`wallpaper`, `screenshot`, `bluetooth`, `network`, `polkit`, `session`.

Quick settings opens with `SUPER + S`; click the clock/date in the bar for the
calendar; `SUPER + /` opens the keyboard shortcut cheat sheet.

## Calendar

The clock opens a month view with an agenda for the selected day. Events come
from Google Calendar's read-only iCal feeds, so there is no OAuth app, API key,
or Google API project.

1. Google Calendar → Settings → select the calendar → **Integrate calendar** →
   copy **Secret address in iCal format**.
2. If `quickshell/config/calendar.json` does not exist yet, copy the example:

   ```sh
   cp quickshell/config/calendar.example.json quickshell/config/calendar.json
   ```

3. Put the secret address in the `Personal` feed's `url`. The `Holidays`
   entry points at Google's public holiday feed; change `en.indian` to your
   country (for example `en.usa` or `en.uk`), or delete that feed. Add one
   feed object per Google calendar (work, family, etc.).
4. Force a sync without waiting for the 15-minute timer:

   ```sh
   qs ipc call calendar refresh
   ```

   The panel also refreshes whenever it is opened. Complex recurring events,
   all-day events, and overrides are expanded by
   `quickshell/scripts/calendar_sync.py`.

`quickshell/config/calendar.json` is gitignored: the secret iCal address is
effectively a read-only calendar password. The Wi-Fi section talks to `iwd` over
D-Bus through `quickshell/scripts/iwd_bridge.py`, so it needs `iwd`,
`python-dbus`, and `python-gobject` rather than NetworkManager.

## Icons

Bar and quick-settings chrome use monochrome SVGs from Tabler, vendored by
Iconify into `quickshell/icons/`. There is no runtime network dependency.
`quickshell/icons/manifest.json` maps semantic names to icon IDs; after editing
it, refresh the files with:

```sh
python3 quickshell/scripts/fetch_icons.py
```

Tabler is MIT licensed; the license is kept in `quickshell/icons/LICENSE`.

## Quick settings extras

- **DND** suppresses notification popups; notifications still land in history.
- **Awake** holds a Wayland idle inhibitor until toggled off.
- **Night** uses `hyprsunset` (`sudo pacman -S hyprsunset`). The service starts
  it on demand if it is not already running.
- **Updates** uses `paru -Qu` so AUR packages are included; it falls back to
  `checkupdates` / `pacman -Qu` if paru is missing. The Update button opens
  `kitty -e paru -Syu`.
- **Power profile** needs `power-profiles-daemon`; the row is hidden until it
  is installed and the service is running:

  ```sh
  sudo pacman -S power-profiles-daemon
  sudo systemctl enable --now power-profiles-daemon
  ```
- **Record** uses `wf-recorder`, video only (no audio). The Record tile opens
  the drag-to-select region overlay; `qs ipc call recorder start` records the
  whole screen. Files land in `~/Videos`.
- **Audio** rows cycle output and input devices; the app rows under them are
  per-stream PipeWire volumes (click an app name to mute it).
- **Battery** shows time remaining, health, and a `Limit` button that cycles
  `60/80/100%` through the sysfs charge threshold (pkexec asks for auth).
- **Displays** lists each monitor with refresh-rate and scale buttons plus a
  layout reset.
- **Overview** (`SUPER + O`) shows live window thumbnails; clicking one focuses
  it.
- **Clipboard** (`SUPER + V`) needs `cliphist`:

  ```sh
  sudo pacman -S cliphist
  ```

  The service starts `wl-paste --watch cliphist store` automatically. Images
  are decoded into `/tmp/qs-clipboard` for previews.
- **Launcher** shows recent apps when the query is empty and searches files
  with `find` (depth 4) when you type. The calculator still works with `=`.
- **Cheatsheet** is curated from `hypr/keybinds.lua` because Hyprland's Lua
  binding metadata exposes dispatcher indices instead of command text.

## Boot

No display manager: `/etc/systemd/system/getty@tty1.service.d/autologin.conf`
auto-logs in and `~/.zprofile` runs `start-hyprland`, so the machine boots
straight into Hyprland. Quickshell is the login prompt — `Session.locked`
starts `true` on a fresh shell and is restored across hot reloads, so config
saves never re-lock. Escape hatch: `Ctrl+Alt+F2`, log in on tty2, `pkill -x quickshell`.

After config changes Quickshell hot-reloads; a clean restart is
`pkill -x quickshell; qs`.

![Terminal with fastfetch](screenshots/terminal.png)
<img width="1920" height="1080" alt="image" src="https://github.com/user-attachments/assets/f7fbf154-786c-4319-9573-13c797cfb460" />
