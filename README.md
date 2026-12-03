# dotfiles

Arch Linux + Hyprland (Lua) with a Quickshell desktop shell.

## Layout

| folder | contents |
|---|---|
| `hypr/` | monitors, appearance, input, keybinds, autostart and window rules |
| `quickshell/` | bar, quick settings, app grid, window overview, calendar, notifications, OSD, lock screen, screenshot/recording, wallpaper and polkit |
| `kitty/` | terminal |

## Arch install

This repository assumes Arch Linux is already installed. For a manual install,
follow the [Arch Linux install guide](https://himon.xyz/blog/arch-linux-install-guide).
For an automated install, use `archinstall` from the live ISO.

## Requirements

Install the base packages:

```sh
sudo pacman -S --needed hyprland quickshell kitty ttf-jetbrains-mono-nerd \
  gnome-keyring polkit upower \
  pipewire pipewire-pulse wireplumber libpulse \
  bluez bluez-utils \
  iwd python python-dbus python-gobject \
  brightnessctl grim wf-recorder wl-clipboard cliphist \
  hyprsunset power-profiles-daemon libnotify xdg-utils
```

Enable the services the shell uses:

```sh
sudo systemctl enable --now iwd bluetooth power-profiles-daemon
```

`quickshell` starts from `hypr/autostart.lua`. Do not run NetworkManager on the
same wireless device as `iwd`; this setup uses `iwd`.

Optional packages:

- `paru` from the AUR for the Updates panel. Without it the panel falls back to
  `checkupdates` or `pacman -Qu`.
- `pacman-contrib` for the `checkupdates` fallback.
- `xdg-desktop-portal-hyprland` for screen sharing from applications.

## Install

```sh
git clone <repo-url> ~/.dotfiles
~/.dotfiles/install.sh
```

`install.sh` symlinks each folder into `~/.config`. Existing files are backed up
to `<name>.bak.<timestamp>`, so it is safe to run again.

- `-n`, `--dry-run` prints the changes without applying them
- `--unlink` removes the links this repo created

## Keybindings

| keys | action |
|---|---|
| `SUPER + S` | Quick settings |
| `SUPER + A` | App grid |
| `SUPER + O` | Window overview |
| `SUPER + V` | Clipboard history |
| `SUPER + /` | Keyboard shortcut cheat sheet |
| `SUPER + M` | Power menu |
| `SUPER + N` | Notifications |
| `SUPER + Tab` | Window switcher |

The full list lives in `hypr/keybinds.lua` and in the cheat sheet.

## IPC

```sh
qs ipc call <target> <function>
```

- Notifications: `notifcenter`, `notifviewer`
- Shell: `launcher`, `quicksettings`, `calendar`, `overview`, `cheatsheet`, `clipboard`, `powermenu`, `session`
- System: `network`, `bluetooth`, `audio`, `battery`, `display`, `powerprofile`, `nightlight`, `caffeine`, `updates`, `recorder`, `screenshot`, `activity`, `polkit`
- Desktop: `wallpaper`, `wallpicker`, `switcher`

## Setup

### Wi-Fi

The Wi-Fi panel uses `iwd` over D-Bus through
`quickshell/scripts/iwd_bridge.py`. NetworkManager is not required.

```sh
sudo pacman -S iwd python-dbus python-gobject
sudo systemctl enable --now iwd
```

### Calendar

The clock opens a month view with an agenda for the selected day. Events come
from Google Calendar's read-only iCal feeds. There is no OAuth app, API key or
Google API project.

1. In Google Calendar, open **Settings**, select the calendar, then
   **Integrate calendar**, and copy **Secret address in iCal format**.
2. Create the config from the example:

   ```sh
   cp quickshell/config/calendar.example.json quickshell/config/calendar.json
   ```

3. Put the secret address in the `Personal` feed's `url`. The `Holidays` entry
   points at Google's public holiday feed. Change `en.indian` to your country,
   or delete the feed.
4. Force a sync:

   ```sh
   qs ipc call calendar refresh
   ```

   The panel also refreshes when it is opened. Recurring events, all-day
   events and overrides are expanded by
   `quickshell/scripts/calendar_sync.py`.

`quickshell/config/calendar.json` is gitignored. The secret iCal address grants
read access to the calendar, so keep it out of commits.

### Optional packages

| feature | package | notes |
|---|---|---|
| Night light | `hyprsunset` | Started on demand |
| Clipboard | `cliphist` | The watcher starts automatically |
| Recording | `wf-recorder` | Video only, no audio |
| Power profiles | `power-profiles-daemon` | Enable the service |
| Updates | `paru` | AUR helper; falls back to `checkupdates` or `pacman -Qu` |

```sh
sudo pacman -S hyprsunset cliphist wf-recorder power-profiles-daemon
sudo systemctl enable --now power-profiles-daemon
```

The Record tile opens the region picker; `qs ipc call recorder start` records
the whole screen. Files land in `~/Videos`. The battery charge limit uses
`pkexec`, so the polkit agent asks for authentication.

### Icons

UI chrome uses monochrome Tabler SVGs, pre-tinted into the theme's text and
accent tones. They are vendored in `quickshell/icons/`, so there is no runtime
network dependency.

After editing `quickshell/icons/manifest.json`, refresh the SVGs:

```sh
python3 quickshell/scripts/fetch_icons.py
```

Tabler is MIT licensed. The license is in `quickshell/icons/LICENSE`.

## Boot

There is no display manager. `getty@tty1` autologs in and `~/.zprofile` runs
`start-hyprland`, so the machine boots straight into Hyprland. Quickshell owns
the lock screen. `Session.locked` starts `true` and survives hot reloads, so
saving config does not lock the session again.

Escape hatch: `Ctrl+Alt+F2`, log in on tty2, then `pkill -x quickshell`.

After config changes Quickshell hot-reloads. A clean restart is:

```sh
pkill -x quickshell; qs
```

## License

MIT. See [LICENSE](LICENSE).

The Tabler icons in `quickshell/icons/` are MIT licensed; their license is in
`quickshell/icons/LICENSE`.

## Screenshots

![Home](screenshots/home.png)

![App Launcher](screenshots/applauncher.png)

![Quick Settings](screenshots/quicksettings.png)
