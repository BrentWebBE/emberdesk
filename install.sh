#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Emberdesk (niri edition) installer.
#
# Idempotent: safe to re-run. Installs packages (pacman + paru), fonts,
# system services, theme files and, with --stow, links the dotfiles.
# GNOME / GDM are never touched, and nothing global (gsettings, ~/.config/gtk-*)
# is changed: Emberdesk's theming is niri-only and lives in niri's environment.
#
# Usage: ./install.sh [--stow] [--no-upgrade] [--remove-cosmic-session]
#                     [--switch-to-sddm | --restore-gdm] [--dry-run]
#   --stow        also stow every package into $HOME (backs up conflicts to
#                 ~/.config-backup/emberdesk-<date>/ first)
#   --no-upgrade  use `pacman -S` instead of `pacman -Syu` (not recommended:
#                 Arch does not support partial upgrades)
#   --remove-cosmic-session
#                 remove the COSMIC desktop session tried in Dec 2026 (keeps
#                 COSMIC Files + Settings, which Emberdesk uses inside niri)
#   --switch-to-sddm
#                 replace GDM with SDDM + the Emberdesk login theme (GDM stays
#                 installed, only disabled); root/system logins refused;
#                 face login unlocks the keyrings (TPM-sealed password)
#   --restore-gdm undo that: GDM is the login screen again
#   --dry-run     print what would run, change nothing
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
DATE="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$HOME/.config-backup/emberdesk-$DATE"

do_stow=0
upgrade=1
dry=0
rm_cosmic=0
login_dm=""
for arg in "$@"; do
    case $arg in
        --stow) do_stow=1 ;;
        --no-upgrade) upgrade=0 ;;
        --dry-run) dry=1 ;;
        --remove-cosmic-session) rm_cosmic=1 ;;
        --switch-to-sddm) login_dm=sddm ;;
        --restore-gdm) login_dm=gdm ;;
        -h|--help) sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) printf 'unknown argument: %s\n' "$arg" >&2; exit 2 ;;
    esac
done

# --- packages ---------------------------------------------------------------

# Official repos (all verified with `pacman -Si`, Dec 2026).
PACMAN_PKGS=(
    # compositor + session glue
    niri xwayland-satellite
    xdg-desktop-portal-gnome xdg-desktop-portal-gtk
    gnome-keyring polkit-gnome
    # shell
    waybar fuzzel swaync ghostty
    hyprlock hypridle swaybg awww swayosd wlsunset
    # screenshots / recording / colour
    satty grim slurp imagemagick
    tesseract tesseract-data-eng
    # translations (gettext/msgfmt for po/ -> .mo, gettext for the scripts)
    gettext
    gpu-screen-recorder hyprpicker
    # clipboard, input, media
    wl-clipboard cliphist wtype playerctl brightnessctl
    # wifi/bluetooth UI (impala replaced by wifitui, see AUR list)
    bluetui
    # system
    power-profiles-daemon pacman-contrib libnotify xdg-utils
    # theming
    adw-gtk-theme qt6ct kvantum qt6-wayland adwaita-cursors
    # fonts
    adwaita-fonts ttf-jetbrains-mono-nerd noto-fonts-emoji
    # script deps
    libqalculate jq curl unicode-emoji
    python-pyudev                 # monitor hotplug events for moniqued
    fd                            # Walker file search
    # repo tooling
    stow shellcheck
    # COSMIC apps used inside niri (themed by emberdesk-cosmic-apply)
    cosmic-files cosmic-settings cosmic-text-editor cosmic-player cosmic-store
)

# AUR (installed with paru).
AUR_PKGS=(
    morewaita-icon-theme          # MoreWaita icons
    kvantum-theme-libadwaita-git  # KvLibadwaita (upstream last touched 2022)
    wifitui                       # NetworkManager wifi TUI (impala needs iwd)
    pwvucontrol                   # volume mixer (COSMIC sound page needs its daemon)
    monique                       # monitor layout GUI + hotplug profiles (moniqued)
    # Walker + Elephant (search box). All -bin: Elephant's providers are Go
    # plugins and only load when built with the same toolchain as elephant.
    walker-bin elephant-bin
    elephant-desktopapplications-bin elephant-files-bin elephant-calc-bin
    elephant-websearch-bin elephant-symbols-bin elephant-menus-bin
    elephant-windows-bin elephant-providerlist-bin
    elephant-niriactions-bin elephant-nirisessions-bin
)

# --- helpers ----------------------------------------------------------------

if [[ -t 1 ]]; then
    B=$'\e[1m' DIM=$'\e[2m' RED=$'\e[31m' GRN=$'\e[32m' YLW=$'\e[33m' RST=$'\e[0m'
else
    B='' DIM='' RED='' GRN='' YLW='' RST=''
fi
SUMMARY=()
WARNINGS=()

step() { printf '\n%s==> %s%s\n' "$B" "$*" "$RST"; }
info() { printf '  %s\n' "$*"; }
ok()   { SUMMARY+=("${GRN}ok${RST}    $*"); }
warn() { WARNINGS+=("$*"); printf '  %swarning:%s %s\n' "$YLW" "$RST" "$*"; }
run()  {
    if ((dry)); then printf '  %s[dry-run]%s %s\n' "$DIM" "$RST" "$*"; else "$@"; fi
}

# --- preflight --------------------------------------------------------------

step "Preflight"
if ((EUID == 0)); then
    printf '%sRun this as your normal user; it calls sudo where needed.%s\n' "$RED" "$RST" >&2
    exit 1
fi
[[ -f /etc/arch-release ]] || { echo "This installer targets Arch Linux." >&2; exit 1; }
if ! command -v paru >/dev/null; then
    # paru (AUR helper) isn't in the official repos: offer to build it once.
    printf '  paru (AUR helper) is required for a few packages and is not installed.\n'
    if ((dry)); then
        info "[dry-run] would build paru-bin from the AUR"
    elif [[ -t 0 ]] && read -rp "  Build and install paru-bin from the AUR now? [Y/n] " ans && [[ ${ans:-y} == [Yy]* ]]; then
        sudo pacman -S --needed --noconfirm git base-devel
        tmp="$(mktemp -d)"
        git clone --depth 1 https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin"
        (cd "$tmp/paru-bin" && makepkg -si --noconfirm)
        rm -rf "$tmp"
        command -v paru >/dev/null || { echo "paru install failed." >&2; exit 1; }
    else
        echo "Install paru (https://github.com/Morganamilo/paru) and re-run." >&2
        exit 1
    fi
fi
info "repo:  $REPO"
info "user:  $USER  ($HOME)"

# --- 1. official packages ---------------------------------------------------

step "Official packages (${#PACMAN_PKGS[@]})"
# OCR in the system language too, when Arch packages its tesseract data.
declare -A TESS=([nl]=nld [de]=deu [fr]=fra [es]=spa [it]=ita [pt]=por [pl]=pol [sv]=swe
    [da]=dan [nb]=nor [no]=nor [fi]=fin [cs]=ces [tr]=tur [ru]=rus [uk]=ukr [ja]=jpn
    [zh]=chi_sim [ko]=kor [el]=ell [hu]=hun [ro]=ron)
sys_lang="$(sed -n 's/^LANG=\([a-z]*\).*/\1/p' /etc/locale.conf 2>/dev/null)"
tess=${TESS[${sys_lang:-en}]:-}
if [[ -n $tess ]] && pacman -Si "tesseract-data-$tess" &>/dev/null; then
    PACMAN_PKGS+=("tesseract-data-$tess")
fi
missing=()
for p in "${PACMAN_PKGS[@]}"; do pacman -Q "$p" &>/dev/null || missing+=("$p"); done
info "not yet installed: ${missing[*]:-none}"
if ((upgrade)); then
    # Full upgrade + install in one transaction: avoids partial upgrades
    # (e.g. shellcheck vs. haskell-* mismatches).
    run sudo pacman -Syu --needed "${PACMAN_PKGS[@]}"
else
    run sudo pacman -S --needed "${PACMAN_PKGS[@]}"
fi
ok "official packages (${#missing[@]} newly installed)"

# --- 2. AUR packages --------------------------------------------------------

step "AUR packages (${#AUR_PKGS[@]})"
# walker-bin depends on "elephant"; paru may resolve that to the source-built
# AUR package, whose Go plugin ABI doesn't match the -bin providers. Swap it
# for elephant-bin first, then install the rest.
if pacman -Q elephant &>/dev/null && ! pacman -Q elephant-bin &>/dev/null; then
    info "replacing source-built elephant with elephant-bin"
    run sudo pacman -Rdd --noconfirm elephant
fi
if ! pacman -Q elephant-bin &>/dev/null; then
    run paru -S --needed --aur elephant-bin || warn "paru failed for elephant-bin"
fi
missing=()
for p in "${AUR_PKGS[@]}"; do pacman -Q "$p" &>/dev/null || missing+=("$p"); done
if ((${#missing[@]})); then
    # A failing AUR build must not stop fonts/services below.
    if run paru -S --needed --aur "${missing[@]}"; then
        ok "AUR packages (installed: ${missing[*]})"
    else
        warn "paru failed for: ${missing[*]} (rest of the install continues; re-run later)"
    fi
else
    info "all present"
    ok "AUR packages (already installed)"
fi

# --- 3. fonts ---------------------------------------------------------------

step "Fonts"
FONT_DIR="$HOME/.local/share/fonts/RethinkSans"
FONT_BASE="https://raw.githubusercontent.com/google/fonts/main/ofl/rethinksans"
FONT_FILES=("RethinkSans[wght].ttf" "RethinkSans-Italic[wght].ttf" "OFL.txt")
fonts_new=0
run mkdir -p "$FONT_DIR"
for f in "${FONT_FILES[@]}"; do
    if [[ -s $FONT_DIR/$f ]]; then
        info "present: $f"
        continue
    fi
    url="$FONT_BASE/${f//\[/%5B}"
    url="${url//\]/%5D}"
    info "downloading $f"
    if ((dry)); then
        run curl -fsSL -o "$FONT_DIR/$f" "$url"
    elif curl -fsSL --retry 2 -o "$FONT_DIR/$f.part" "$url"; then
        mv -f "$FONT_DIR/$f.part" "$FONT_DIR/$f"
        fonts_new=1
    else
        rm -f "$FONT_DIR/$f.part"
        warn "could not download $f (Rethink Sans); re-run later"
    fi
done
((fonts_new)) && run fc-cache -f "$FONT_DIR" >/dev/null
if ((dry)) || grep -qi 'Rethink Sans' <<<"$(fc-list : family)"; then
    ok "Rethink Sans in $FONT_DIR"
else
    warn "Rethink Sans not visible to fontconfig yet"
fi

# --- 4. services ------------------------------------------------------------
# Only system services that are session-agnostic. Shell daemons (waybar,
# swaync, hypridle, swayosd-server, ...) are started from niri's startup.kdl,
# NOT via `systemctl --user enable`: their units hook graphical-session.target,
# which GNOME also reaches, so enabling them would leak Emberdesk into GNOME.

step "Services"
if systemctl is-enabled --quiet power-profiles-daemon 2>/dev/null; then
    info "power-profiles-daemon already enabled"
else
    run sudo systemctl enable --now power-profiles-daemon.service
fi
ok "power-profiles-daemon enabled"

# swayosd's libinput backend gives caps-lock/num-lock OSDs. Optional.
if [[ -f /usr/lib/systemd/system/swayosd-libinput-backend.service ]]; then
    if systemctl is-enabled --quiet swayosd-libinput-backend 2>/dev/null; then
        info "swayosd-libinput-backend already enabled"
    else
        run sudo systemctl enable --now swayosd-libinput-backend.service
    fi
    ok "swayosd-libinput-backend enabled"
elif ((!dry)); then
    info "swayosd-libinput-backend unit not shipped; skipping (lock-key OSD unavailable)"
fi

# NVIDIA: stop niri from keeping a large free-buffer pool in VRAM (niri
# wiki, "Nvidia"). Matches only the `niri` process, so GNOME is unaffected.
NV_PROFILE=50-limit-free-buffer-pool-in-wayland-compositors.json
NV_DIR=/etc/nvidia/nvidia-application-profiles-rc.d
if pacman -Q nvidia-utils &>/dev/null; then
    if cmp -s "$REPO/system/nvidia/$NV_PROFILE" "$NV_DIR/$NV_PROFILE"; then
        info "NVIDIA application profile already installed"
    else
        run sudo install -Dm644 "$REPO/system/nvidia/$NV_PROFILE" "$NV_DIR/$NV_PROFILE"
    fi
    ok "NVIDIA VRAM profile for niri ($NV_DIR)"
fi

# amdgpu: Panel Self Refresh off. Only for AMD laptops with a built-in panel
# (eDP), where PSR froze an OLED; elsewhere it would just cost power. amdgpu
# loads from the initramfs (modconf hook copies /etc/modprobe.d), so rebuild
# it when the file changes. Takes effect after a reboot.
psr_conf=/etc/modprobe.d/emberdesk-amdgpu-no-psr.conf
amd_edp=0
for c in /sys/class/drm/card[0-9]*-eDP-*; do
    [[ -e $c ]] || continue
    [[ $(basename "$(readlink -f "${c%-eDP-*}/device/driver")") == amdgpu ]] && amd_edp=1
done
if ((amd_edp)); then
    if cmp -s "$REPO/system/amdgpu/emberdesk-amdgpu-no-psr.conf" "$psr_conf"; then
        info "$psr_conf already installed"
    else
        run sudo install -Dm644 "$REPO/system/amdgpu/emberdesk-amdgpu-no-psr.conf" "$psr_conf"
        run sudo mkinitcpio -P
        warn "amdgpu PSR turned off: reboot to apply"
    fi
    if [[ $(cat /sys/module/amdgpu/parameters/dcdebugmask 2>/dev/null) == 16 ]]; then
        ok "amdgpu Panel Self Refresh off (dcdebugmask=0x10, active)"
    else
        ok "amdgpu Panel Self Refresh off after the next reboot"
    fi
else
    info "no AMD built-in panel: Panel Self Refresh fix not needed"
fi

# The COSMIC desktop session froze the display on this laptop (Dec 2026).
# --remove-cosmic-session undoes it: session entry, wrapper and the
# session-only packages. Files + Settings are marked explicit first so
# `pacman -Rs` keeps them (they came in as dependencies of cosmic-session).
COSMIC_SESSION_PKGS=(
    cosmic-session cosmic-greeter cosmic-comp cosmic-panel cosmic-applets
    cosmic-bg cosmic-launcher cosmic-app-library cosmic-workspaces cosmic-osd
    cosmic-idle cosmic-notifications cosmic-screenshot cosmic-settings-daemon
    cosmic-wallpapers
)
if ((rm_cosmic)); then
    for f in /usr/share/wayland-sessions/emberdesk-cosmic.desktop /usr/local/bin/emberdesk-cosmic-session; do
        [[ -e $f ]] && run sudo rm -f "$f"
    done
    present=()
    for p in "${COSMIC_SESSION_PKGS[@]}"; do pacman -Q "$p" &>/dev/null && present+=("$p"); done
    if ((${#present[@]})); then
        run sudo pacman -D --asexplicit cosmic-files cosmic-settings
        run sudo pacman -Rs --noconfirm "${present[@]}"
    fi
    ok "COSMIC desktop session removed (Files + Settings kept)"
elif [[ -e /usr/share/wayland-sessions/emberdesk-cosmic.desktop ]] || pacman -Q cosmic-session &>/dev/null; then
    warn "COSMIC desktop session still installed; ./install.sh --remove-cosmic-session removes it"
fi

# --- 5. user directories + theme --------------------------------------------

step "User directories and theme files"
for d in "$HOME/Pictures/Screenshots" "$HOME/Videos/Recordings" "$HOME/.cache/emberdesk"; do
    [[ -d $d ]] || run mkdir -p "$d"
done
ok "$HOME/Pictures/Screenshots, $HOME/Videos/Recordings, $HOME/.cache/emberdesk"

run "$REPO/bin/.local/bin/emberdesk-theme-sync" --no-cosmic --dir "$REPO/emberdesk-theme/.config/emberdesk"
ok "theme files generated from colors.css"

# Translations: po/*.po -> ~/.local/share/locale/<lang>/LC_MESSAGES/emberdesk.mo.
# The UI follows LANGUAGE / LANG; languages without a .po stay English.
run python3 -I "$REPO/tools/emberdesk-i18n" mo "$HOME/.local/share/locale"
po_langs=()
for f in "$REPO"/po/*.po; do po_langs+=("$(basename "$f" .po)"); done
ok "translations (${po_langs[*]} + English)"

# Hardware: GPU choice for hybrid graphics (niri-gpu.kdl).
run "$REPO/bin/.local/bin/emberdesk-hwdetect" --dir "$REPO/emberdesk-theme/.config/emberdesk"
ok "hardware config ($("$REPO/bin/.local/bin/emberdesk-hwdetect" --print | sed -n 2p | sed 's|^// ||'))"

# Touchscreen gestures read /dev/input, which needs the 'input' group.
# Not added automatically: that group can read every input device.
if grep -q '^B: PROP=2$' /proc/bus/input/devices 2>/dev/null &&
    [[ " $(id -nG) " != *" input "* ]]; then
    warn "touchscreen found: for edge/multi-finger gestures run 'sudo usermod -aG input $USER' and log in again"
fi

# COSMIC apps' theme: emberdesk-cosmic-theme is a tiny Rust tool on COSMIC's own
# theme library (pinned to the libcosmic commit COSMIC was built with). Built
# as the user, installed to ~/.local/bin, then applied (emberdesk-cosmic-apply).
tool_src="$REPO/tools/emberdesk-cosmic-theme"
tool_bin="$HOME/.local/bin/emberdesk-cosmic-theme"
if ! command -v cargo >/dev/null; then
    warn "cargo not found: COSMIC theme not built (install rustup or rust)"
elif ((dry)); then
    run cargo build --release --locked --manifest-path "$tool_src/Cargo.toml"
    run install -Dm755 "$tool_src/target/release/emberdesk-cosmic-theme" "$tool_bin"
    run "$REPO/bin/.local/bin/emberdesk-cosmic-apply" --dir "$REPO/emberdesk-theme/.config/emberdesk"
elif cargo build --release --locked --quiet --manifest-path "$tool_src/Cargo.toml"; then
    cmp -s "$tool_src/target/release/emberdesk-cosmic-theme" "$tool_bin" ||
        install -Dm755 "$tool_src/target/release/emberdesk-cosmic-theme" "$tool_bin"
    if "$REPO/bin/.local/bin/emberdesk-cosmic-apply" --dir "$REPO/emberdesk-theme/.config/emberdesk"; then
        ok "COSMIC apps themed (Ember Slate)"
    else
        warn "emberdesk-cosmic-apply failed; re-run it after fixing the error above"
    fi
else
    warn "building emberdesk-cosmic-theme failed; COSMIC apps keep their default theme"
fi

# Dark preference is shared with GNOME; only report it, never change it.
scheme="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || echo unknown)"
if [[ $scheme == "'prefer-dark'" ]]; then
    ok "color-scheme already prefer-dark (shared with GNOME, left untouched)"
else
    warn "color-scheme is $scheme; Emberdesk expects prefer-dark. Not changed (shared with GNOME)."
fi

# --- 6. stow (optional) -----------------------------------------------------

stow_packages() {
    local pkgs=() d
    for d in "$REPO"/*/; do
        d="$(basename "$d")"
        case $d in assets|system|tools|.git) continue ;; esac
        pkgs+=("$d")
    done
    info "packages: ${pkgs[*]}"

    # Collect conflicts from a dry run, move them to the backup dir.
    local out conflicts=() rel
    out="$(cd "$REPO" && stow -n -v -t "$HOME" "${pkgs[@]}" 2>&1 || true)"
    while IFS= read -r rel; do
        [[ -n $rel ]] && conflicts+=("$rel")
    done < <(sed -nE \
        -e 's/.*existing target is not owned by stow: (.*)$/\1/p' \
        -e 's/.*over existing target (.*) since neither a link nor a directory.*/\1/p' \
        -e 's/.*existing target is neither a link nor a directory: (.*)$/\1/p' \
        <<<"$out" | sort -u)

    if ((${#conflicts[@]})); then
        info "backing up ${#conflicts[@]} conflicting path(s) to $BACKUP_DIR"
        for rel in "${conflicts[@]}"; do
            run mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
            run mv "$HOME/$rel" "$BACKUP_DIR/$rel"
        done
        ok "backed up ${#conflicts[@]} existing file(s) to $BACKUP_DIR"
    fi

    (cd "$REPO" && run stow -v -t "$HOME" "${pkgs[@]}")
    ok "stowed: ${pkgs[*]}"
}

if ((do_stow)); then
    step "Stow"
    stow_packages
else
    info "skipping stow (pass --stow to link the dotfiles)"
fi

# --- 7. login screen (optional) ---------------------------------------------
# --switch-to-sddm: SDDM (Wayland greeter in KWin) with the Emberdesk theme instead
# of GDM. GDM stays installed (disabled), so --restore-gdm switches back.

if [[ $login_dm == sddm ]]; then
    step "Login screen: SDDM + Emberdesk"
    run sudo pacman -S --needed sddm qt6-declarative qt6-svg qt6-virtualkeyboard layer-shell-qt kwin

    theme_dir=/usr/share/sddm/themes/emberdesk
    stage="$(mktemp -d)"
    cp -R "$REPO/system/sddm/emberdesk/." "$stage/"
    python3 -I "$REPO/tools/emberdesk-i18n" js "$stage/i18n.js" >/dev/null
    cp "$REPO/emberdesk-theme/.config/emberdesk/generated/sddm-theme.conf" "$stage/theme.conf"
    # Logo + background follow settings.conf (EMBERDESK_LOGO / EMBERDESK_WALLPAPER),
    # resolved by emberdesk-theme-sync above; neutral Emberdesk assets by default.
    cp -L "$REPO/emberdesk-theme/.config/emberdesk/generated/logo.svg" "$stage/logo.svg"
    cp -L "$REPO/emberdesk-theme/.config/emberdesk/wallpaper.png" "$stage/background.png"
    if [[ -f /lib/security/howdy/pam.py ]]; then
        echo "faceLogin=true" >>"$stage/theme.conf"
    fi
    run sudo rm -rf "$theme_dir"
    run sudo install -d -m755 "$theme_dir"
    run sudo cp -R "$stage/." "$theme_dir/"
    run sudo chmod -R a+rX "$theme_dir"
    rm -rf "$stage"
    run sudo install -Dm644 "$REPO/system/sddm/zz-emberdesk.conf" /etc/sddm.conf.d/zz-emberdesk.conf
    ok "SDDM theme 'emberdesk' + /etc/sddm.conf.d/zz-emberdesk.conf"

    # PAM: no root/system logins; face login + keyring unlock (see system/pam).
    [[ -f /etc/pam.d/sddm.emberdesk-bak ]] || run sudo cp -a /etc/pam.d/sddm /etc/pam.d/sddm.emberdesk-bak
    run sudo install -Dm644 "$REPO/system/pam/sddm" /etc/pam.d/sddm
    run sudo install -Dm644 "$REPO/system/pam/pam_emberdesk_keyunlock.py" \
        /usr/local/lib/emberdesk/pam_emberdesk_keyunlock.py
    run sudo install -d -m700 /etc/emberdesk/login-secrets
    ok "PAM: root/system logins refused; face login unlocks the keyrings (backup: /etc/pam.d/sddm.emberdesk-bak)"

    if ! systemctl is-enabled --quiet sddm.service 2>/dev/null; then
        # First switch: start in Niri. Afterwards SDDM remembers the last pick.
        run sudo install -d -o sddm -g sddm /var/lib/sddm
        printf '[Last]\nSession=/usr/share/wayland-sessions/niri.desktop\nUser=%s\n' "$USER" |
            run sudo tee /var/lib/sddm/state.conf >/dev/null
        run sudo chown sddm:sddm /var/lib/sddm/state.conf
        run sudo systemctl disable gdm.service
        run sudo systemctl enable sddm.service
        ok "display manager: SDDM (from the next boot; GDM disabled, still installed)"
    else
        ok "display manager: SDDM (already enabled)"
    fi
elif [[ $login_dm == gdm ]]; then
    step "Login screen: back to GDM"
    run sudo systemctl disable sddm.service
    run sudo systemctl enable gdm.service
    ok "display manager: GDM (from the next boot)"
fi

# --- summary ----------------------------------------------------------------

step "Summary"
for line in "${SUMMARY[@]}"; do printf '  %s\n' "$line"; done
if ((${#WARNINGS[@]})); then
    printf '\n  %sWarnings:%s\n' "$YLW" "$RST"
    for w in "${WARNINGS[@]}"; do printf '  - %s\n' "$w"; done
fi
if [[ $login_dm == sddm ]]; then
    cat <<EOF

  Next: reboot. The Emberdesk login screen starts in Niri (GNOME is in the
  session menu, bottom left). Log in once with your PASSWORD: that seals it
  for face login. Undo: ./install.sh --restore-gdm, then reboot.
EOF
else
    cat <<EOF

  Next: log out and pick "Niri" in the login screen's session menu.
EOF
fi
((dry)) && printf '\n  %s(dry run: nothing was changed)%s\n' "$DIM" "$RST"
exit 0
