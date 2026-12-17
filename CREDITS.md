# Credits and third-party notices

Emberdesk is licensed under the GNU General Public License v3.0 or later
(`LICENSE`).

Emberdesk configures and launches many programs; they are installed by
`install.sh` from Arch Linux and the AUR and are **not** part of this
repository. Each keeps its own license.

## Files in this repository that come from others

| File | Source | License |
|---|---|---|
| `system/sddm/emberdesk/fonts/RethinkSans.ttf` | [Rethink Sans](https://github.com/google/fonts/tree/main/ofl/rethinksans), via Google Fonts | SIL Open Font License 1.1 (`system/sddm/emberdesk/fonts/OFL.txt`) |
| `system/nvidia/50-limit-free-buffer-pool-in-wayland-compositors.json` | NVIDIA application profile from the [niri wiki](https://github.com/YaLTeR/niri/wiki/Nvidia) | configuration snippet |

## Generated at install time (not in the repository)

| File | Generated from | License |
|---|---|---|
| `~/.config/Kvantum/EmberdeskLibadwaita/*` | [KvLibadwaita](https://github.com/GabePoel/KvLibadwaita), recoloured by `emberdesk-theme-sync` | GPL-3.0 |
| `~/.config/cosmic/com.system76.CosmicTheme.Dark*` | written by `tools/emberdesk-cosmic-theme` with [libcosmic](https://github.com/pop-os/libcosmic)'s `cosmic-theme` crate | MPL-2.0 |

## Built on

- The Emberdesk GTK3 theme imports [adw-gtk3](https://github.com/lassekongo83/adw-gtk3)
  (LGPL-2.1) from `/usr/share/themes`; no adw-gtk3 code is copied.
- [niri](https://github.com/YaLTeR/niri), [Waybar](https://github.com/Alexays/Waybar),
  [SwayNC](https://github.com/ErikReider/SwayNotificationCenter),
  [fuzzel](https://codeberg.org/dnkl/fuzzel), [Walker](https://github.com/abenz1267/walker)
  and [Elephant](https://github.com/abenz1267/elephant),
  [hyprlock / hypridle](https://github.com/hyprwm), [Ghostty](https://ghostty.org),
  [gtk4-layer-shell](https://github.com/wmww/gtk4-layer-shell),
  [Monique](https://github.com/ToRvaLDz/monique), the COSMIC apps
  and the other packages listed in `install.sh`.
- Weather data: [wttr.in](https://wttr.in).
