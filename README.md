# Emberdesk — niri edition

Emberdesk is a cozy, fast, flat and matte Wayland desktop session on
[niri](https://github.com/YaLTeR/niri), inspired by macOS and GNOME/Libadwaita.
Warm "Ember Slate" colours, everything one shortcut away, features that only
appear when needed.

It runs **next to GNOME**: GNOME's settings are never changed and all theming
is scoped to the niri session. The login screen can stay GDM (pick **Niri** in
its session menu) or be switched to Emberdesk's own SDDM theme
(`./install.sh --switch-to-sddm`, back with `--restore-gdm`).

Made on an AMD + NVIDIA laptop with a touchscreen, and set up to install on
any Arch Linux machine: hardware-specific settings are detected at install
time (see [Hardware](#hardware)).

License: **GPL-3.0-or-later** (`LICENSE`). Third-party notices: `CREDITS.md`.

## Screenshots

![Windows: Ghostty and COSMIC Text Editor, bar and dock](docs/screenshots/windows.png)

| | |
|---|---|
| ![Desktop with icons and widgets](docs/screenshots/desktop.png) | ![Overview](docs/screenshots/overview.png) |
| ![Power panel under the bar](docs/screenshots/panel-power.png) | ![Launcher](docs/screenshots/launcher.png) |

## Requirements

- **Arch Linux** (or an Arch-based distro that uses the Arch repos), up to date.
- A **Wayland-capable GPU**: AMD, Intel, or NVIDIA with its proprietary
  driver (`nvidia-open`/`nvidia`); hybrid laptops work too.
- **paru** for the handful of AUR packages. If it's missing, `install.sh`
  offers to build it (`paru-bin`) for you.
- A normal user with `sudo`. Don't run the installer as root.

Everything else (niri, Waybar, SwayNC, fonts, COSMIC apps, …) is installed by
`install.sh`. GNOME and GDM are optional: any display manager that lists
Wayland sessions can start **Niri**, or use Emberdesk's SDDM theme.

## Install

```sh
git clone https://github.com/BrentWebBE/emberdesk.git ~/dev/emberdesk && cd ~/dev/emberdesk
./install.sh            # packages (pacman + paru), fonts, services, theme files
./install.sh --stow     # same, and link the dotfiles into $HOME
```

`install.sh` is idempotent. It asks for sudo itself (run it in a real terminal),
does a full `pacman -Syu` with the package list (Arch does not support partial
upgrades; `--no-upgrade` skips that), and ends with a summary. `--dry-run`
prints every step without changing anything.

Then log out and pick **Niri** in your login screen's session menu.

Stow backs up anything in the way to `~/.config-backup/emberdesk-<date>/` first.

### Personal settings

Copy `~/.config/emberdesk/settings.example.conf` to `~/.config/emberdesk/settings.conf`
(ignored by git) and fill in what you want:

| Key | Used for | Empty means |
|---|---|---|
| `EMBERDESK_NAME` | Lock-screen greeting | First name from your account, else `$USER` |
| `EMBERDESK_LOCATION` | Weather (bar + desktop widget) | wttr.in guesses from your IP |
| `EMBERDESK_LAT`, `EMBERDESK_LON` | Night light sunset/sunrise | Fixed 19:30–07:00 |
| `EMBERDESK_EDITOR` | `emberdesk-projects` | `code` |
| `EMBERDESK_LOGO` | Bar logo and login screen | `assets/emberdesk-mark.svg` |
| `EMBERDESK_WALLPAPER` | Default wallpaper and login background | `assets/wallpaper-ember.png` |

Paths can be absolute, `~/…`, or relative to the repo. Run `emberdesk-theme-sync`
after changing the logo or wallpaper (and `./install.sh --switch-to-sddm` again
for the login screen).

### Language

Emberdesk follows your system language (`LANG`, or `LANGUAGE` for a fallback
list). Dates, day and month names use it everywhere: bar clock, calendar,
lock screen and login screen. Emberdesk's own texts (bar tooltips, panels,
dock, desktop, notifications, login screen) come from `po/`:

- English is built in; **Dutch** (`po/nl.po`) is included.
- Languages without a translation show English, with dates still localized.
- Weather descriptions come from wttr.in in your language; OCR (Super+Shift+T)
  reads English plus your language when its `tesseract-data-*` package exists
  (the installer adds it).

Change the language with `localectl set-locale LANG=de_DE.UTF-8` (or your
login screen) and log in again.

Adding a language:

```sh
tools/emberdesk-i18n pot                                   # refresh po/emberdesk.pot
msginit -i po/emberdesk.pot -l de -o po/de.po --no-translator
# translate po/de.po (Poedit, Lokalize, or a text editor), then:
./install.sh --no-upgrade                                  # builds and installs it
```

Not translated yet: the keybinding cheat sheet (Super+/, part of niri's
config), Walker's search placeholders and the emoji names in Walker.


What `install.sh` detects or only applies where it fits:

- **GPU**: `emberdesk-hwdetect` writes `~/.config/emberdesk/generated/niri-gpu.kdl`.
  On hybrid laptops (NVIDIA + AMD/Intel) niri composites on the integrated GPU;
  with one GPU the file is empty. Re-run it after changing GPUs.
- **NVIDIA**: the VRAM profile in `system/nvidia/` is installed only when
  `nvidia-utils` is.
- **AMD laptops**: Panel Self Refresh is turned off only on an AMD built-in
  panel (`system/amdgpu/`, needs a reboot).
- **Keyboard**: niri uses the system layout (`localectl set-x11-keymap be,us`
  for example). Several layouts switch with Super+Alt+Space or the bar.
- **Screens**: niri picks modes and scale itself; change them with Monique
  ("Displays" in the launcher). Examples are in `outputs.kdl`.
- **Touchscreen gestures**: `emberdesk-gestures` finds the touchscreen by
  itself, but reading it needs the `input` group
  (`sudo usermod -aG input $USER`, then log in again). The installer tells you
  when a touchscreen is present.

## Layout

One [GNU Stow](https://www.gnu.org/software/stow/) package per program,
mirroring `$HOME`:

| Package | What |
|---|---|
| `niri/` | `config.kdl` (includes only) → `input`, `outputs`, `layout`, `animations`, `rules`, `startup`, `binds` |
| `waybar/` | floating pill bar, `style.css`, monogram |
| `fuzzel/` | launcher look |
| `swaync/` | notifications + control centre |
| `ghostty/` | terminal |
| `hypr/` | `hyprlock.conf`, `hypridle.conf` (next to any existing Hyprland config) |
| `swayosd/` | volume / brightness OSD |
| `gtk/` | `Emberdesk` GTK3/GTK4 theme (adw-gtk3-dark + accent) |
| `qt/` | qt6ct + Kvantum settings |
| `emberdesk-theme/` | `colors.css` (the tokens) + everything generated from it |
| `bin/` | `~/.local/bin/emberdesk-*` scripts |
| `assets/` | logos, wallpaper (not stowed) |
| `system/` | root-owned files `install.sh` copies (NVIDIA profile; not stowed) |

## Theme: Ember Slate

All colours live in **`emberdesk-theme/.config/emberdesk/colors.css`**. Waybar, SwayNC,
swayosd and the GTK theme import it; `emberdesk-theme-sync` generates the rest
(Fuzzel, hyprlock, Ghostty, niri borders, Kvantum, shell variables) into
`~/.config/emberdesk/generated/`. After editing `colors.css`:

```sh
emberdesk-theme-sync          # regenerate
emberdesk-theme-sync --check  # exit 1 if anything is out of date
```

| Token | Hex | Use |
|---|---|---|
| `paper` | `#1a1717` | bar, lock screen |
| `paper-2` | `#221e1e` | fuzzel, swaync, popups, tooltips |
| `paper-3` | `#2c2727` | hover, selected rows |
| `rule` | `#3a3333` | 1px borders / dividers |
| `ink` / `ink-2` / `muted` | `#f2eded` / `#d0c9c8` / `#aba2a1` | text, secondary, tertiary |
| `accent` | `#ec5b59` | Ember red — see below |
| `accent-hover` / `focus` | `#f5746f` / `#f3625f` | |
| `success` / `warning` / `error` | `#267543` / `#ca8a10` / `#ba1e20` | status |

Red is only used for: the active workspace dot, Fuzzel selection, the SwayNC
stripe and critical notifications, the focused window border (60%), the
hyprlock ring, text selection and toggles that are on.

Motion: `cubic-bezier(.16, 1, .3, 1)` — 120 ms hover, 220 ms windows/popups,
420 ms overview and workspace switch. Fonts: Rethink Sans (shell), Adwaita Sans
(apps), JetBrains Mono Nerd Font (terminal, icons).

### How theming stays out of GNOME

- **GTK**: niri sets `DCONF_PROFILE` (generated `niri-env.kdl`) to a profile
  that stacks a small database with **locked** keys — GTK theme `Emberdesk`,
  MoreWaita icons, Adwaita cursor, Adwaita Sans / JetBrains Mono fonts, dark —
  on top of the normal user database. Other settings stay shared with GNOME;
  GNOME never sees the profile.
- **libadwaita (GTK4) apps** take the accent from the settings portal, so they
  use GNOME's built-in `red`, not exactly `#ec5b59`.
- **Qt**: `QT_QPA_PLATFORMTHEME=qt6ct` only in niri; Kvantum theme
  `EmberdeskLibadwaita` is generated from KvLibadwaitaDark with the Emberdesk accent.
- **Daemons** (Waybar, SwayNC, hypridle, …) start from `startup.kdl`, not as
  systemd user units, which GNOME would also start.
- Ghostty's config is a normal app config and applies in every session.

## Keybindings

Super = ⌘. `Super+/` shows the cheat sheet.
The keyboard is Belgian AZERTY; where the US key differs, the AZERTY key on the
same physical position also works (right column).

| Action | Bind | AZERTY |
|---|---|---|
| Launcher (`=` calculator, `?` web search) | Super+Space | |
| Overview | Super+Tab, top-left hot corner, 4-finger swipe | |
| Focus column / window | Super+←/→/↑/↓, Super+H/J/K/L | |
| Move column / window | Super+Shift+←/→/↑/↓ (or H/J/K/L) | |
| Focus first / last column | Super+Home / End | |
| Workspace 1–9 | Super+1…9 | Super+& é " ' ( § è ! ç |
| Workspace up / down | Super+Page_Up / Page_Down, Super+scroll | |
| Column to workspace 1, 2, 6–9 | Super+Shift+1…9 (3/4/5 are screenshots) | Super+Shift+& é § è ! ç |
| Column to workspace 1–9 | Super+Alt+1…9 | Super+Alt+& é " ' ( § è ! ç |
| Column to workspace up / down | Super+Shift+Page_Up / Page_Down | |
| Cycle width ⅓ · ½ · ⅔ | Super+R | |
| Narrower / wider | Super+− / Super+= | |
| Maximize column / fullscreen | Super+F / Super+Shift+F | |
| Center column | Super+C | |
| Minimize window (restore from the dock) | Super+M | |
| Toggle floating / focus floating ↔ tiled | Super+Shift+Space / Super+Alt+Tab | |
| Consume / expel window into column | Super+[ / Super+] | Super+^ / Super+$ |
| Close window | Super+Q | |
| Terminal / Files / Browser | Super+Return / Super+E / Super+B | |
| Drop-down terminal | Super+\` | Super+² |
| Clipboard / wipe history | Super+V / Super+Shift+V | |
| Emoji | Super+. | Super+; |
| Windows / Projects | Super+W / Super+P | |
| Power menu | Super+Escape | |
| Lock | Super+L | |
| Control centre / Do Not Disturb | Super+N / Super+Shift+N | |
| Screenshot screen / area / window | Super+Shift+3 / 4 / 5, Print (area), Super+Print, Alt+Print | Super+Shift+" ' ( |
| Annotate area (satty) | Super+Shift+A | |
| OCR area → clipboard (nld + eng) | Super+Shift+T | |
| Start / stop screen recording | Super+Shift+R | |
| Colour picker → hex on clipboard | Super+Shift+C | |
| Screens off / quit niri | Super+Shift+P / Super+Shift+E | |
| Cheat sheet | Super+/ | Super+: |
| Media, volume, brightness | media keys (swayosd + playerctl, also when locked) | |

## Scripts (`bin/`)

| Script | Does |
|---|---|
| `emberdesk-launch` | Apps (GIO, most-used first); `=expr` → qalc, Enter copies; `?query` → web search (`EMBERDESK_SEARCH_URL`) |
| `emberdesk-clipboard` | cliphist history with image thumbnails; `--wipe` asks first |
| `emberdesk-emoji` | Emoji picker (unicode-emoji data): copies and types it |
| `emberdesk-windows` | Window switcher across workspaces |
| `emberdesk-projects` | `~/dev/*` → `EMBERDESK_EDITOR` (settings.conf, default `code`) + Ghostty there |
| `emberdesk-power` | Lock / suspend / log out / reboot / shut down (last three confirm) |
| `emberdesk-dropdown` | Drop-down Ghostty (see below) |
| `emberdesk-annotate`, `emberdesk-ocr`, `emberdesk-colorpicker` | Capture helpers (grim + slurp, satty, tesseract, hyprpicker) |
| `emberdesk-record` | gpu-screen-recorder toggle → `~/Videos/Recordings` |
| `emberdesk-idle` | "Stay awake" (logind idle inhibitor), shared by Waybar and SwayNC |
| `emberdesk-nightlight` | wlsunset at `EMBERDESK_LAT`/`EMBERDESK_LON` (settings.conf) |
| `emberdesk-wallpaper [image]` | swaybg wallpaper + blurred awww copy for the Overview backdrop |
| `emberdesk-weather`, `emberdesk-updates`, `emberdesk-vpn-status` | Waybar helpers |
| `emberdesk-wifi`, `emberdesk-bluetooth` | wifitui / bluetui in a floating Ghostty |
| `emberdesk-greeting`, `emberdesk-nowplaying` | Lock-screen labels |
| `emberdesk-theme-sync` | Generates theme files from `colors.css` |
| `emberdesk-hwdetect` | Picks the render GPU on hybrid laptops (`niri-gpu.kdl`) |

## Notes and known limitations

- **GPU**: on hybrid laptops niri renders on the integrated GPU (see
  [Hardware](#hardware)). The NVIDIA application profile in `system/nvidia/`
  stops niri holding a large VRAM buffer pool.
- **Drop-down terminal**: niri has no scratchpads. Hiding parks the window on a
  workspace that `emberdesk-dropdown` names `scratch` at runtime, always behind the
  real workspaces (a workspace declared in the config would become workspace 1).
  With *n* workspaces in use, workspace *n+1* shows the parked terminal; it is
  hidden in Waybar but visible in the Overview.
- **Overview backdrop**: swaybg always uses the layer name `wallpaper`, so the
  blurred backdrop copy is drawn by awww (layer `awww-daemon`).
- **Notifications**: SwayNC has no "max visible" setting; the popup area is
  capped at 270 px, which fits about three.
- **Wi-Fi UI**: wifitui instead of impala, which needs iwd (this machine uses
  NetworkManager + wpa_supplicant).
- Scripts are spawned as `~/.local/bin/…` because niri's environment doesn't
  include `~/.local/bin` in `PATH`.

## Remove

```sh
cd ~/dev/emberdesk && stow -D -t ~ bin fuzzel ghostty gtk hypr niri qt swaync swayosd emberdesk-theme waybar
```

Then restore anything you need from `~/.config-backup/emberdesk-<date>/`.
GNOME is unaffected either way.

## License

Emberdesk is free software: you can redistribute it and/or modify it under the
terms of the GNU General Public License as published by the Free Software
Foundation, either version 3 of the License, or (at your option) any later
version. See `LICENSE`.
