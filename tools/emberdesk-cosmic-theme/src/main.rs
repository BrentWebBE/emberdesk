//! emberdesk-cosmic-theme: read Emberdesk's colors.css and write COSMIC's dark theme
//! (the builder plus the computed theme), exactly like cosmic-settings does
//! when you edit the theme by hand. Running components pick it up live.
//!
//! Usage: emberdesk-cosmic-theme [path/to/colors.css]   (default: ~/.config/emberdesk/colors.css)

use std::{collections::HashMap, env, fs, path::PathBuf, process::ExitCode};

use cosmic_config::CosmicConfigEntry;
use cosmic_theme::{
    palette::{Srgb, Srgba},
    CornerRadii, FontConfig, Theme, ThemeBuilder, ThemeMode,
};

/// `@define-color name #rrggbb;` lines → name → (r, g, b) in 0..=1.
fn parse_colors(css: &str) -> HashMap<String, Srgb> {
    let mut map = HashMap::new();
    for line in css.lines() {
        let line = line.trim();
        let Some(rest) = line.strip_prefix("@define-color") else { continue };
        let mut parts = rest.split_whitespace();
        let (Some(name), Some(value)) = (parts.next(), parts.next()) else { continue };
        let hex = value.trim_end_matches(';').trim_start_matches('#');
        if hex.len() != 6 {
            continue;
        }
        let byte = |i: usize| u8::from_str_radix(&hex[i..i + 2], 16).ok();
        if let (Some(r), Some(g), Some(b)) = (byte(0), byte(2), byte(4)) {
            map.insert(
                name.to_string(),
                Srgb::new(r as f32 / 255.0, g as f32 / 255.0, b as f32 / 255.0),
            );
        }
    }
    map
}

fn radius(r: f32) -> [f32; 4] {
    [r; 4]
}

fn run() -> Result<(), String> {
    let path = env::args_os().nth(1).map(PathBuf::from).unwrap_or_else(|| {
        let base = env::var_os("XDG_CONFIG_HOME")
            .map(PathBuf::from)
            .unwrap_or_else(|| PathBuf::from(env::var_os("HOME").unwrap_or_default()).join(".config"));
        base.join("emberdesk/colors.css")
    });
    let css = fs::read_to_string(&path).map_err(|e| format!("{}: {e}", path.display()))?;
    let c = parse_colors(&css);
    let get = |name: &str| c.get(name).copied().ok_or_else(|| format!("colors.css: missing @{name}"));
    let opaque = |s: Srgb| Srgba::new(s.red, s.green, s.blue, 1.0);

    let mut b = ThemeBuilder::dark();
    // Shown as the theme name in COSMIC Settings > Appearance.
    b.palette.as_mut().name = "Emberdesk".into();
    // Ember Slate surfaces. COSMIC derives its neutral ramp from neutral_tint,
    // so tinting with `muted` keeps every derived grey warm.
    b.bg_color = Some(opaque(get("paper")?));
    b.primary_container_bg = Some(opaque(get("paper-2")?));
    b.secondary_container_bg = Some(opaque(get("paper-3")?));
    b.neutral_tint = Some(get("muted")?);
    b.text_tint = Some(get("ink")?);
    b.accent = Some(get("accent")?);
    b.success = Some(get("success")?);
    b.warning = Some(get("warning")?);
    b.destructive = Some(get("error")?);
    // Focused window: thin accent outline (spec: 1px).
    b.active_hint = 1;
    b.window_hint = Some(get("accent")?);
    // Radii: 10 controls, 12 windows, 14 popups. Gaps (outer, inner) = 10.
    b.corner_radii = CornerRadii {
        radius_0: radius(0.0),
        radius_xs: radius(4.0),
        radius_s: radius(10.0),
        radius_m: radius(12.0),
        radius_l: radius(14.0),
        radius_xl: radius(160.0),
    };
    b.gaps = (0, 10);
    // Flat and matte: no frosted surfaces.
    b.frosted_windows = false;
    b.frosted_system_interface = false;
    b.frosted_panel = false;
    b.frosted_applets = false;
    b.frosted_maximized_apps = false;
    // Fonts and icons (mirrored by cosmic-settings-daemon into COSMIC's own
    // dconf database, not GNOME's).
    b.font = FontConfig::new("Rethink Sans");
    b.mono_font = FontConfig::new("JetBrainsMono Nerd Font");
    b.icon_theme = "MoreWaita".into();
    b.cursor_theme = Some("Adwaita".into());

    let err = |e: cosmic_config::Error| e.to_string();
    let builder_cfg = ThemeBuilder::dark_config().map_err(err)?;
    let theme_cfg = Theme::dark_config().map_err(err)?;
    let theme = b.clone().build();
    b.write_entry(&builder_cfg).map_err(err)?;
    theme.write_entry(&theme_cfg).map_err(err)?;

    // Dark mode on, no automatic light/dark switching.
    let mode_cfg = ThemeMode::config().map_err(err)?;
    let mode = ThemeMode { is_dark: true, auto_switch: false };
    mode.write_entry(&mode_cfg).map_err(err)?;

    println!("COSMIC dark theme written from {}", path.display());
    Ok(())
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("emberdesk-cosmic-theme: {e}");
            ExitCode::FAILURE
        }
    }
}
