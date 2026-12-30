//! Native System Theme Syncer (`bin/apply_system_theme`, `bin/apply_hyprlock_theme`, `bin/apply_zed_theme`)
//! Replaces the multi-process Python theme pipeline (GTK, Flatpak, dconf, Hyprlock, Hyprland, Zed)
//! with a single sub-30ms native implementation inside `agy-tools`.

use regex::{Captures, Regex};
use serde_json::{json, Value};
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};

#[derive(Debug, Clone)]
struct Palette {
    name: String,
    wallpaper: String,
    gtk_theme: String,
    bg_base: String,
    bg_surface: String,
    bg_card: String,
    bg_hover: String,
    bg_active: String,
    border_dim: String,
    border_active: String,
    accent_violet: String,
    #[allow(dead_code)]
    accent_indigo: String,
    accent_cyan: String,
    accent_sky: String,
    accent_emerald: String,
    accent_amber: String,
    accent_rose: String,
    text_primary: String,
    text_secondary: String,
    text_muted: String,
    cursor: String,
    ansi: Vec<String>,
    orange: String,
}

fn home_dir() -> String {
    env::var("HOME").unwrap_or_else(|_| "/home/alvin".to_string())
}

fn state_dir() -> PathBuf {
    PathBuf::from(home_dir()).join(".local/state/quickshell/user")
}

fn hypr_dir() -> PathBuf {
    PathBuf::from(home_dir()).join(".config/hypr")
}

fn default_gtk_theme(key: &str) -> &'static str {
    match key {
        "arythmatic" | "gruvbox" => "Obsidian-flow-yellow-dark",
        "catppuccin" => "Obsidian-flow-purple-dark",
        "nord" => "Obsidian-flow-gray-dark",
        "cyberpunk" => "Obsidian-flow-red-dark",
        _ => "Obsidian-flow-blue-dark",
    }
}

fn built_in_palette(key: &str) -> Option<Palette> {
    let home = home_dir();
    let wp = |file: &str| format!("{home}/Pictures/Wallpapers/{file}");

    match key {
        "arythmatic" => Some(Palette {
            name: "Arythmatic".into(),
            wallpaper: wp("arythmatic-obsidian.png"),
            gtk_theme: "Obsidian-flow-yellow-dark".into(),
            bg_base: "#080B10".into(),
            bg_surface: "#0E131C".into(),
            bg_card: "#171F2E".into(),
            bg_hover: "#222C40".into(),
            bg_active: "#2D3A54".into(),
            border_dim: "#1C2536".into(),
            border_active: "#FFAA00".into(),
            accent_violet: "#FFAA00".into(),
            accent_indigo: "#FF8C00".into(),
            accent_cyan: "#FFC533".into(),
            accent_sky: "#FFAA00".into(),
            accent_emerald: "#00C758".into(),
            accent_amber: "#FFAA00".into(),
            accent_rose: "#F43F5E".into(),
            text_primary: "#F8FAFC".into(),
            text_secondary: "#CBD5E1".into(),
            text_muted: "#8E9EB5".into(),
            cursor: "#FFAA00".into(),
            ansi: vec![
                "#0E131C", "#F43F5E", "#00C758", "#FFAA00", "#FF8C00", "#FFC533", "#00C758", "#8E9EB5",
                "#171F2E", "#FB7185", "#05DF72", "#FFC533", "#FFAA00", "#FFD266", "#38E1FF", "#F8FAFC",
            ].into_iter().map(String::from).collect(),
            orange: "#FF8C00".into(),
        }),
        "askmeidentity" => Some(Palette {
            name: "AskMeIdentity".into(),
            wallpaper: wp("fedora-neon-blue-black.jpg"),
            gtk_theme: "Obsidian-flow-blue-dark".into(),
            bg_base: "#080B11".into(),
            bg_surface: "#0E1522".into(),
            bg_card: "#172338".into(),
            bg_hover: "#223352".into(),
            bg_active: "#2E446D".into(),
            border_dim: "#1C2B42".into(),
            border_active: "#2962FF".into(),
            accent_violet: "#60B01C".into(),
            accent_indigo: "#1965D8".into(),
            accent_cyan: "#00F0FF".into(),
            accent_sky: "#2962FF".into(),
            accent_emerald: "#60B01C".into(),
            accent_amber: "#F59E0B".into(),
            accent_rose: "#F43F5E".into(),
            text_primary: "#F8FAFC".into(),
            text_secondary: "#CBD5E1".into(),
            text_muted: "#8295AD".into(),
            cursor: "#00F0FF".into(),
            ansi: vec![
                "#0E1522", "#F43F5E", "#60B01C", "#F59E0B", "#2962FF", "#60B01C", "#00F0FF", "#8295AD",
                "#172338", "#FB7185", "#78D32E", "#FBBF24", "#3D7BFF", "#8AE63D", "#38E1FF", "#F8FAFC",
            ].into_iter().map(String::from).collect(),
            orange: "#1965D8".into(),
        }),
        "deepspace" => Some(Palette {
            name: "Deep Space".into(),
            wallpaper: wp("fedora-neon-blue-black.jpg"),
            gtk_theme: "Obsidian-flow-blue-dark".into(),
            bg_base: "#090D14".into(),
            bg_surface: "#0F172A".into(),
            bg_card: "#131C2E".into(),
            bg_hover: "#1E2B43".into(),
            bg_active: "#28395A".into(),
            border_dim: "#1E293B".into(),
            border_active: "#6366F1".into(),
            accent_violet: "#A78BFA".into(),
            accent_indigo: "#818CF8".into(),
            accent_cyan: "#22D3EE".into(),
            accent_sky: "#38BDF8".into(),
            accent_emerald: "#34D399".into(),
            accent_amber: "#FBBF24".into(),
            accent_rose: "#FB7185".into(),
            text_primary: "#F8FAFC".into(),
            text_secondary: "#CBD5E1".into(),
            text_muted: "#94A3B8".into(),
            cursor: "#8B5CF6".into(),
            ansi: vec![
                "#141D2D", "#F43F5E", "#10B981", "#F59E0B", "#38BDF8", "#8B5CF6", "#06B6D4", "#94A3B8",
                "#1E293B", "#FB7185", "#34D399", "#FBBF24", "#60A5FA", "#A78BFA", "#22D3EE", "#F8FAFC",
            ].into_iter().map(String::from).collect(),
            orange: "#6366F1".into(),
        }),
        "catppuccin" => Some(Palette {
            name: "Catppuccin Mocha".into(),
            wallpaper: wp("wallhaven-rqyoo1.png"),
            gtk_theme: "Obsidian-flow-purple-dark".into(),
            bg_base: "#11111B".into(),
            bg_surface: "#181825".into(),
            bg_card: "#24273A".into(),
            bg_hover: "#363A4F".into(),
            bg_active: "#494D64".into(),
            border_dim: "#313244".into(),
            border_active: "#CBA6F7".into(),
            accent_violet: "#DDB6F2".into(),
            accent_indigo: "#B4BEFE".into(),
            accent_cyan: "#89DCEB".into(),
            accent_sky: "#74C7EC".into(),
            accent_emerald: "#A6E3A1".into(),
            accent_amber: "#F9E2AF".into(),
            accent_rose: "#F38BA8".into(),
            text_primary: "#CDD6F4".into(),
            text_secondary: "#BAC2DE".into(),
            text_muted: "#A6ADC8".into(),
            cursor: "#F5E0DC".into(),
            ansi: vec![
                "#45475A", "#F38BA8", "#A6E3A1", "#F9E2AF", "#89B4FA", "#F5C2E7", "#94E2D5", "#BAC2DE",
                "#585B70", "#F38BA8", "#A6E3A1", "#F9E2AF", "#89B4FA", "#F5C2E7", "#94E2D5", "#A6ADC8",
            ].into_iter().map(String::from).collect(),
            orange: "#B4BEFE".into(),
        }),
        "tokyonight" => Some(Palette {
            name: "Tokyo Night".into(),
            wallpaper: wp("fedora-neon.jpg"),
            gtk_theme: "Obsidian-flow-blue-dark".into(),
            bg_base: "#16161E".into(),
            bg_surface: "#1A1B26".into(),
            bg_card: "#24283B".into(),
            bg_hover: "#2F3549".into(),
            bg_active: "#3B4261".into(),
            border_dim: "#292E42".into(),
            border_active: "#7AA2F7".into(),
            accent_violet: "#C0CAF5".into(),
            accent_indigo: "#7AA2F7".into(),
            accent_cyan: "#7DCFFF".into(),
            accent_sky: "#2AC3DE".into(),
            accent_emerald: "#9ECE6A".into(),
            accent_amber: "#E0AF68".into(),
            accent_rose: "#F7768E".into(),
            text_primary: "#C0CAF5".into(),
            text_secondary: "#A9B1D6".into(),
            text_muted: "#787C99".into(),
            cursor: "#C0CAF5".into(),
            ansi: vec![
                "#15161E", "#F7768E", "#9ECE6A", "#E0AF68", "#7AA2F7", "#BB9AF7", "#7DCFFF", "#A9B1D6",
                "#414868", "#F7768E", "#9ECE6A", "#E0AF68", "#7AA2F7", "#BB9AF7", "#7DCFFF", "#C0CAF5",
            ].into_iter().map(String::from).collect(),
            orange: "#FF9E64".into(),
        }),
        "nord" => Some(Palette {
            name: "Nord Frost".into(),
            wallpaper: wp("wallhaven-nrd9oj.jpg"),
            gtk_theme: "Obsidian-flow-gray-dark".into(),
            bg_base: "#242933".into(),
            bg_surface: "#2E3440".into(),
            bg_card: "#383F4D".into(),
            bg_hover: "#434C5E".into(),
            bg_active: "#4C566A".into(),
            border_dim: "#434C5E".into(),
            border_active: "#88C0D0".into(),
            accent_violet: "#D0A8C7".into(),
            accent_indigo: "#5E81AC".into(),
            accent_cyan: "#8FBCBB".into(),
            accent_sky: "#88C0D0".into(),
            accent_emerald: "#A3BE8C".into(),
            accent_amber: "#EBCB8B".into(),
            accent_rose: "#BF616A".into(),
            text_primary: "#ECEFF4".into(),
            text_secondary: "#E5E9F0".into(),
            text_muted: "#98A2B3".into(),
            cursor: "#D8DEE9".into(),
            ansi: vec![
                "#3B4252", "#BF616A", "#A3BE8C", "#EBCB8B", "#81A1C1", "#B48EAD", "#88C0D0", "#E5E9F0",
                "#4C566A", "#BF616A", "#A3BE8C", "#EBCB8B", "#81A1C1", "#B48EAD", "#8FBCBB", "#ECEFF4",
            ].into_iter().map(String::from).collect(),
            orange: "#EBCB8B".into(),
        }),
        "cyberpunk" => Some(Palette {
            name: "Cyberpunk Neon".into(),
            wallpaper: wp("wallhaven-95kpwx.jpg"),
            gtk_theme: "Obsidian-flow-red-dark".into(),
            bg_base: "#08040C".into(),
            bg_surface: "#0F0A1C".into(),
            bg_card: "#1E1035".into(),
            bg_hover: "#2C174D".into(),
            bg_active: "#462F76".into(),
            border_dim: "#2D1F4E".into(),
            border_active: "#FF0055".into(),
            accent_violet: "#FF79C6".into(),
            accent_indigo: "#BD93F9".into(),
            accent_cyan: "#00F0FF".into(),
            accent_sky: "#38BDF8".into(),
            accent_emerald: "#10E599".into(),
            accent_amber: "#FFE600".into(),
            accent_rose: "#FF007F".into(),
            text_primary: "#FFF0FA".into(),
            text_secondary: "#E2D9F3".into(),
            text_muted: "#BA93B9".into(),
            cursor: "#FF007F".into(),
            ansi: vec![
                "#18122B", "#FF007F", "#10E599", "#FFE600", "#38BDF8", "#D946EF", "#00F0FF", "#E0B0DF",
                "#462F76", "#FF3399", "#33FFBB", "#FFFF33", "#60A5FA", "#E879F9", "#38BDF8", "#FFFFFF",
            ].into_iter().map(String::from).collect(),
            orange: "#D946EF".into(),
        }),
        "gruvbox" => Some(Palette {
            name: "Gruvbox Warm".into(),
            wallpaper: wp("wallhaven-1353qg.jpg"),
            gtk_theme: "Obsidian-flow-yellow-dark".into(),
            bg_base: "#1D2021".into(),
            bg_surface: "#282828".into(),
            bg_card: "#32302F".into(),
            bg_hover: "#504945".into(),
            bg_active: "#665C54".into(),
            border_dim: "#3C3836".into(),
            border_active: "#FABD2F".into(),
            accent_violet: "#D3869B".into(),
            accent_indigo: "#83A598".into(),
            accent_cyan: "#8EC07C".into(),
            accent_sky: "#83A598".into(),
            accent_emerald: "#B8BB26".into(),
            accent_amber: "#FABD2F".into(),
            accent_rose: "#FB4934".into(),
            text_primary: "#FBF1C7".into(),
            text_secondary: "#EBDBB2".into(),
            text_muted: "#A89984".into(),
            cursor: "#EBDBB2".into(),
            ansi: vec![
                "#282828", "#CC241D", "#98971A", "#D79921", "#458588", "#B16286", "#689D6A", "#A89984",
                "#928374", "#FB4934", "#B8BB26", "#FABD2F", "#83A598", "#D3869B", "#8EC07C", "#EBDBB2",
            ].into_iter().map(String::from).collect(),
            orange: "#FE8019".into(),
        }),
        _ => None,
    }
}

fn palette_from_json(v: &Value, key: &str) -> Palette {
    let s = |field: &str, fallback: &str| -> String {
        v.get(field)
            .and_then(|x| x.as_str())
            .filter(|x| !x.is_empty())
            .unwrap_or(fallback)
            .to_string()
    };

    let bg_base = s("bgBase", "#090D14");
    let bg_surface = s("bgSurface", &bg_base);
    let bg_card = s("bgCard", "#131C2E");
    let bg_hover = s("bgHover", "#1E2B43");
    let bg_active = s("bgActive", &bg_hover);
    let bg_pill = s("bgPill", "#141D2D");
    let border_dim = s("borderDim", "#1E293B");
    let acc_sky = s("accentSky", "#38BDF8");
    let acc_violet = s("accentViolet", "#A78BFA");
    let acc_indigo = s("accentIndigo", &acc_sky);
    let acc_cyan = s("accentCyan", "#22D3EE");
    let acc_emerald = s("accentEmerald", "#34D399");
    let acc_amber = s("accentAmber", "#FBBF24");
    let acc_rose = s("accentRose", "#FB7185");
    let text_primary = s("textPrimary", "#F8FAFC");
    let text_secondary = s("textSecondary", "#CBD5E1");
    let text_muted = s("textMuted", "#94A3B8");

    Palette {
        name: s("name", key),
        wallpaper: s("wallpaper", ""),
        gtk_theme: s("gtkTheme", default_gtk_theme(key)),
        bg_base,
        bg_surface,
        bg_card,
        bg_hover,
        bg_active,
        border_dim: border_dim.clone(),
        border_active: s("borderActive", &acc_sky),
        accent_violet: acc_violet.clone(),
        accent_indigo: acc_indigo.clone(),
        accent_cyan: acc_cyan.clone(),
        accent_sky: acc_sky.clone(),
        accent_emerald: acc_emerald.clone(),
        accent_amber: acc_amber.clone(),
        accent_rose: acc_rose.clone(),
        text_primary: text_primary.clone(),
        text_secondary,
        text_muted: text_muted.clone(),
        cursor: acc_violet.clone(),
        ansi: vec![
            bg_pill,
            acc_rose.clone(),
            acc_emerald.clone(),
            acc_amber.clone(),
            acc_sky.clone(),
            acc_violet.clone(),
            acc_cyan.clone(),
            text_muted,
            border_dim,
            acc_rose,
            acc_emerald,
            acc_amber,
            acc_sky,
            acc_violet,
            acc_cyan,
            text_primary,
        ],
        orange: acc_indigo,
    }
}

fn read_json_file(path: &Path) -> Option<Value> {
    let text = fs::read_to_string(path).ok()?;
    serde_json::from_str(&text).ok()
}

fn resolve_theme_key(explicit_key: Option<&str>) -> String {
    if let Some(k) = explicit_key.filter(|s| !s.is_empty()) {
        return k.to_string();
    }
    let theme_file = state_dir().join("antigravity-theme.json");
    if let Some(v) = read_json_file(&theme_file) {
        if let Some(cur) = v.get("currentTheme").and_then(|x| x.as_str()) {
            if !cur.is_empty() {
                return cur.to_string();
            }
        }
    }
    "deepspace".to_string()
}

fn resolve_palette(theme_key: &str) -> Palette {
    if let Some(p) = built_in_palette(theme_key) {
        return p;
    }

    let sdir = state_dir();
    if matches!(theme_key, "temp_wallpaper" | "from_wp") {
        if let Some(v) = read_json_file(&sdir.join("temp-wallpaper-theme.json")) {
            let obj = v.get("theme").unwrap_or(&v);
            if obj.get("borderActive").is_some() || obj.get("accentSky").is_some() {
                return palette_from_json(obj, theme_key);
            }
        }
    }

    if let Some(v) = read_json_file(&sdir.join("antigravity-custom-themes.json")) {
        if let Some(custom) = v.get("themes").and_then(|t| t.get(theme_key)) {
            return palette_from_json(custom, theme_key);
        }
    }

    let saved = resolve_theme_key(None);
    if saved != theme_key {
        if let Some(p) = built_in_palette(&saved) {
            return p;
        }
    }

    built_in_palette("deepspace").expect("built-in deepspace palette exists")
}

fn parse_rgb_tuple(hex_code: &str, fallback: (u8, u8, u8)) -> (u8, u8, u8) {
    let clean = hex_code.trim().trim_start_matches('#');
    let expanded: String;
    let rgb_hex = match clean.len() {
        8 => &clean[2..8],
        6 => clean,
        3 => {
            expanded = clean.chars().flat_map(|c| [c, c]).collect();
            &expanded
        }
        _ => return fallback,
    };

    let r = u8::from_str_radix(&rgb_hex[0..2], 16);
    let g = u8::from_str_radix(&rgb_hex[2..4], 16);
    let b = u8::from_str_radix(&rgb_hex[4..6], 16);
    match (r, g, b) {
        (Ok(r), Ok(g), Ok(b)) => (r, g, b),
        _ => fallback,
    }
}

fn hex_to_rgb(hex_code: &str) -> String {
    let (r, g, b) = parse_rgb_tuple(hex_code, (255, 170, 0));
    format!("rgb({}, {}, {})", r, g, b)
}

fn hex_to_rgba(hex_code: &str, alpha: f32) -> String {
    let (r, g, b) = parse_rgb_tuple(hex_code, (255, 170, 0));
    format!("rgba({}, {}, {}, {:.2})", r, g, b, alpha)
}

fn hex_clean(hex_code: &str) -> String {
    let (r, g, b) = parse_rgb_tuple(hex_code, (142, 158, 181));
    format!("{:02X}{:02X}{:02X}", r, g, b)
}

fn hex_rgb(hex_code: &str, fallback: &str) -> String {
    let fb = parse_rgb_tuple(fallback, (9, 13, 20));
    let (r, g, b) = parse_rgb_tuple(hex_code, fb);
    format!("#{:02X}{:02X}{:02X}", r, g, b)
}

fn hex_rgba_zed(hex_code: &str, alpha_hex: &str, fallback: &str) -> String {
    format!("{}{}", hex_rgb(hex_code, fallback), alpha_hex.to_ascii_uppercase())
}

fn hex_lower6(hex_code: &str, fallback: &str) -> String {
    let fb = parse_rgb_tuple(fallback, (41, 98, 255));
    let (r, g, b) = parse_rgb_tuple(hex_code, fb);
    format!("{:02x}{:02x}{:02x}", r, g, b)
}

fn update_ini_content(existing: &str, key: &str, value: &str) -> String {
    let mut has_settings = false;
    let mut key_found = false;
    let mut out = Vec::new();
    let eq_prefix = format!("{key}=");
    let spaced_prefix = format!("{key} =");

    for line in existing.lines() {
        let trimmed = line.trim();
        if trimmed == "[Settings]" {
            has_settings = true;
            out.push(line.to_string());
        } else if trimmed.starts_with(&eq_prefix) || trimmed.starts_with(&spaced_prefix) {
            out.push(format!("{key} = {value}"));
            key_found = true;
        } else {
            out.push(line.to_string());
        }
    }

    if !has_settings {
        out.insert(0, "[Settings]".to_string());
    }
    if !key_found {
        out.push(format!("{key} = {value}"));
    }

    let mut joined = out.join("\n");
    joined.push('\n');
    joined
}

fn update_ini_file(path: &Path, key: &str, value: &str) {
    if let Some(parent) = path.parent() {
        let _ = fs::create_dir_all(parent);
    }
    let existing = fs::read_to_string(path).unwrap_or_default();
    let updated = update_ini_content(&existing, key, value);
    let _ = fs::write(path, updated);
}

fn update_gtk2_file(path: &Path, gtk_theme: &str) {
    let existing = fs::read_to_string(path).unwrap_or_default();
    let mut found = false;
    let mut out = Vec::new();
    for line in existing.lines() {
        if line.trim_start().starts_with("gtk-theme-name=") {
            out.push(format!("gtk-theme-name=\"{gtk_theme}\""));
            found = true;
        } else {
            out.push(line.to_string());
        }
    }
    if !found {
        out.push(format!("gtk-theme-name=\"{gtk_theme}\""));
    }
    let mut joined = out.join("\n");
    joined.push('\n');
    let _ = fs::write(path, joined);
}

fn resolve_wallpaper(palette: &Palette) -> String {
    let wp_file = state_dir().join("antigravity-wallpaper.json");
    if let Some(v) = read_json_file(&wp_file) {
        let mode = v.get("mode").and_then(|x| x.as_str()).unwrap_or("");
        if mode == "manual" {
            if let Some(p) = v.get("manualWallpaper").and_then(|x| x.as_str()) {
                if !p.is_empty() && Path::new(p).exists() {
                    return p.to_string();
                }
            }
        }
    }

    if !palette.wallpaper.is_empty() && Path::new(&palette.wallpaper).exists() {
        return palette.wallpaper.clone();
    }

    "screenshot".to_string()
}

fn apply_hyprlock(theme_key: &str, palette: &Palette) {
    let wallpaper = resolve_wallpaper(palette);
    let content = format!(
        "# ==============================================================================\n\
         # ANTIGRAVITY DYNAMIC HYPRLOCK PALETTE\n\
         # Auto-generated by Antigravity Theme Engine\n\
         # Active Theme: {name} ({theme_key})\n\
         # ==============================================================================\n\
         \n\
         $themeName = {name}\n\
         $lockWallpaper = {wallpaper}\n\
         \n\
         $bgBase = {bg_base}\n\
         $bgCard = {bg_card}\n\
         $bgCardHover = {bg_hover}\n\
         \n\
         $accentActive = {acc_active}\n\
         $accentSecondary = {acc_sec}\n\
         $accentCyan = {acc_cyan}\n\
         $accentRose = {acc_rose}\n\
         \n\
         $borderOuter = {border_outer}\n\
         $borderGlow = {border_glow}\n\
         $avatarBorder = {avatar_border}\n\
         \n\
         $textPrimary = {txt_pri}\n\
         $textSecondary = {txt_sec}\n\
         $textMuted = {txt_mut}\n\
         \n\
         $placeholderColor = ##{placeholder}\n\
         $failColor = {fail_col}\n",
        name = palette.name,
        theme_key = theme_key,
        wallpaper = wallpaper,
        bg_base = hex_to_rgb(&palette.bg_base),
        bg_card = hex_to_rgba(&palette.bg_card, 0.70),
        bg_hover = hex_to_rgba(&palette.bg_hover, 0.85),
        acc_active = hex_to_rgb(&palette.border_active),
        acc_sec = hex_to_rgb(&palette.accent_violet),
        acc_cyan = hex_to_rgb(&palette.accent_cyan),
        acc_rose = hex_to_rgb(&palette.accent_rose),
        border_outer = hex_to_rgba(&palette.border_active, 0.38),
        border_glow = hex_to_rgba(&palette.border_active, 0.50),
        avatar_border = hex_to_rgba(&palette.border_active, 0.45),
        txt_pri = hex_to_rgb(&palette.text_primary),
        txt_sec = hex_to_rgb(&palette.text_secondary),
        txt_mut = hex_to_rgb(&palette.text_muted),
        placeholder = hex_clean(&palette.text_muted),
        fail_col = hex_to_rgb(&palette.accent_rose),
    );

    let dir = hypr_dir();
    let _ = fs::create_dir_all(&dir);
    let _ = fs::write(dir.join("hyprlock-colors.conf"), content);
}

fn update_hyprland_lua_content(content: &str, primary: &str, secondary: &str, dim: &str) -> String {
    let mut out = content.to_string();

    if let Ok(re_active) = Regex::new(r"active_border\s*=\s*\{\s*colors\s*=\s*\{[^}]+\}\s*,\s*angle\s*=\s*\d+\s*\}") {
        let rep = format!(
            "active_border   = {{ colors = {{\"rgba({primary}ee)\", \"rgba({secondary}ee)\"}}, angle = 45 }}"
        );
        out = re_active.replace(&out, rep.as_str()).into_owned();
    }
    if let Ok(re_inactive) = Regex::new(r#"inactive_border\s*=\s*"[^"]+""#) {
        let rep = format!("inactive_border = \"rgba({dim}aa)\"");
        out = re_inactive.replace(&out, rep.as_str()).into_owned();
    }
    if let Ok(re_shadow) = Regex::new(r#"(?s)(shadow\s*=\s*\{[^}]*?\bcolor\s*=\s*")([^"]+)(")"#) {
        out = re_shadow
            .replace(&out, |caps: &Captures| format!("{}rgba({}44){}", &caps[1], primary, &caps[3]))
            .into_owned();
    }

    out
}

fn update_hyprland_conf_content(content: &str, primary: &str, secondary: &str, dim: &str) -> String {
    let mut out = content.to_string();

    if let Ok(re_active) = Regex::new(r"col\.active_border\s*=\s*[^\n]+") {
        let rep = format!("col.active_border = rgba({primary}ee) rgba({secondary}ee) 45deg");
        out = re_active.replace(&out, rep.as_str()).into_owned();
    }
    if let Ok(re_inactive) = Regex::new(r"col\.inactive_border\s*=\s*[^\n]+") {
        let rep = format!("col.inactive_border = rgba({dim}aa)");
        out = re_inactive.replace(&out, rep.as_str()).into_owned();
    }
    if let Ok(re_shadow) = Regex::new(r"(?s)(shadow\s*\{[^}]*?\bcolor\s*=\s*)([^\n]+)") {
        out = re_shadow
            .replace(&out, |caps: &Captures| format!("{}rgba({}44)", &caps[1], primary))
            .into_owned();
    }

    out
}

fn spawn_quiet(prog: &str, args: &[&str]) -> Option<Child> {
    Command::new(prog)
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .ok()
}

fn build_zed_theme_json(palette: &Palette) -> Value {
    let bg_base = hex_rgb(&palette.bg_base, "#090D14");
    let bg_surface = hex_rgb(&palette.bg_surface, &bg_base);
    let bg_card = hex_rgb(&palette.bg_card, "#171F2E");
    let bg_hover = hex_rgb(&palette.bg_hover, "#1E2B43");
    let bg_active = hex_rgb(&palette.bg_active, &bg_hover);

    let text_primary = hex_rgb(&palette.text_primary, "#F8FAFC");
    let text_secondary = hex_rgb(&palette.text_secondary, "#CBD5E1");
    let text_muted = hex_rgb(&palette.text_muted, "#94A3B8");

    let border_dim = hex_rgb(&palette.border_dim, "#1E293B");
    let border_active = hex_rgb(&palette.border_active, "#38BDF8");

    let acc_sky = hex_rgb(&palette.accent_sky, "#38BDF8");
    let acc_violet = hex_rgb(&palette.accent_violet, "#A78BFA");
    let acc_cyan = hex_rgb(&palette.accent_cyan, "#22D3EE");
    let acc_emerald = hex_rgb(&palette.accent_emerald, "#34D399");
    let acc_amber = hex_rgb(&palette.accent_amber, "#FBBF24");
    let acc_rose = hex_rgb(&palette.accent_rose, "#FB7185");
    let acc_orange = hex_rgb(&palette.orange, &acc_amber);
    let cursor_col = hex_rgb(&palette.cursor, &border_active);

    let ansi_hex = |idx: usize, fallback: &str| -> String {
        palette
            .ansi
            .get(idx)
            .map(|c| hex_rgb(c, fallback))
            .unwrap_or_else(|| fallback.to_string())
    };

    let players = json!([
        {
            "cursor": cursor_col,
            "background": cursor_col,
            "selection": hex_rgba_zed(&bg_hover, "AA", "#1E2B43"),
        },
        {
            "cursor": acc_cyan,
            "background": acc_cyan,
            "selection": hex_rgba_zed(&acc_cyan, "33", "#22D3EE"),
        },
        {
            "cursor": acc_emerald,
            "background": acc_emerald,
            "selection": hex_rgba_zed(&acc_emerald, "33", "#34D399"),
        },
        {
            "cursor": acc_violet,
            "background": acc_violet,
            "selection": hex_rgba_zed(&acc_violet, "33", "#A78BFA"),
        },
    ]);

    let syn_color = |color: &str| json!({ "color": color });
    let syn_styled = |color: &str, style: Option<&str>, weight: Option<u16>| {
        let mut m = serde_json::Map::new();
        m.insert("color".to_string(), Value::String(color.to_string()));
        if let Some(s) = style {
            m.insert("font_style".to_string(), Value::String(s.to_string()));
        }
        if let Some(w) = weight {
            m.insert("font_weight".to_string(), json!(w));
        }
        Value::Object(m)
    };

    let mut syntax_map = serde_json::Map::new();
    for (k, v) in [
        ("attribute", syn_color(&acc_amber)),
        ("boolean", syn_color(&acc_violet)),
        ("comment", syn_styled(&text_muted, Some("italic"), None)),
        ("comment.doc", syn_styled(&text_muted, Some("italic"), None)),
        ("constant", syn_color(&acc_violet)),
        ("constructor", syn_color(&acc_amber)),
        ("embedded", syn_color(&text_primary)),
        ("emphasis", syn_styled(&acc_amber, Some("italic"), None)),
        ("emphasis.strong", syn_styled(&acc_orange, None, Some(700))),
        ("enum", syn_color(&acc_amber)),
        ("function", syn_color(&acc_emerald)),
        ("function.method", syn_color(&acc_emerald)),
        ("function.builtin", syn_color(&acc_cyan)),
        ("hint", syn_color(&text_muted)),
        ("keyword", syn_color(&acc_rose)),
        ("label", syn_color(&acc_cyan)),
        ("link_text", syn_styled(&acc_sky, Some("italic"), None)),
        ("link_uri", syn_color(&acc_cyan)),
        ("number", syn_color(&acc_violet)),
        ("operator", syn_color(&acc_cyan)),
        ("predictive", syn_styled(&text_muted, Some("italic"), None)),
        ("preproc", syn_color(&acc_cyan)),
        ("primary", syn_color(&text_primary)),
        ("property", syn_color(&acc_sky)),
        ("punctuation", syn_color(&text_secondary)),
        ("punctuation.bracket", syn_color(&text_secondary)),
        ("punctuation.delimiter", syn_color(&text_secondary)),
        ("punctuation.list_marker", syn_color(&acc_amber)),
        ("punctuation.special", syn_color(&acc_orange)),
        ("string", syn_color(&acc_emerald)),
        ("string.escape", syn_color(&acc_amber)),
        ("string.regex", syn_color(&acc_cyan)),
        ("string.special", syn_color(&acc_orange)),
        ("string.special.symbol", syn_color(&acc_violet)),
        ("tag", syn_color(&acc_sky)),
        ("text.literal", syn_color(&acc_emerald)),
        ("title", syn_styled(&acc_amber, None, Some(700))),
        ("type", syn_color(&acc_amber)),
        ("variable", syn_color(&text_primary)),
        ("variable.special", syn_color(&acc_violet)),
        ("variant", syn_color(&acc_sky)),
    ] {
        syntax_map.insert(k.to_string(), v);
    }

    let mut style = serde_json::Map::new();
    for (k, v) in [
        ("background", bg_surface.clone()),
        ("surface.background", bg_surface.clone()),
        ("elevated_surface.background", bg_card.clone()),
        ("border", border_dim.clone()),
        ("border.variant", border_dim.clone()),
        ("border.focused", border_active.clone()),
        ("border.selected", border_active.clone()),
        ("border.transparent", "#00000000".to_string()),
        ("border.disabled", hex_rgba_zed(&border_dim, "80", "#1E293B")),
        ("text", text_primary.clone()),
        ("text.muted", text_muted.clone()),
        ("text.placeholder", hex_rgba_zed(&text_muted, "AA", "#94A3B8")),
        ("text.disabled", hex_rgba_zed(&text_muted, "70", "#94A3B8")),
        ("text.accent", border_active.clone()),
        ("icon", text_secondary.clone()),
        ("icon.muted", text_muted.clone()),
        ("icon.disabled", hex_rgba_zed(&text_muted, "70", "#94A3B8")),
        ("icon.placeholder", text_muted.clone()),
        ("icon.accent", border_active.clone()),
        ("element.background", bg_card.clone()),
        ("element.hover", bg_hover.clone()),
        ("element.active", bg_active.clone()),
        ("element.selected", bg_active.clone()),
        ("element.disabled", hex_rgba_zed(&bg_card, "80", "#171F2E")),
        ("ghost_element.background", "#00000000".to_string()),
        ("ghost_element.hover", hex_rgba_zed(&bg_hover, "AA", "#1E2B43")),
        ("ghost_element.active", bg_active.clone()),
        ("ghost_element.selected", bg_active.clone()),
        ("ghost_element.disabled", "#00000000".to_string()),
        ("drop_target.background", hex_rgba_zed(&border_active, "28", "#38BDF8")),
        ("title_bar.background", bg_base.clone()),
        ("title_bar.inactive_background", bg_base.clone()),
        ("toolbar.background", bg_surface.clone()),
        ("tab_bar.background", bg_base.clone()),
        ("tab.inactive_background", bg_base.clone()),
        ("tab.active_background", bg_surface.clone()),
        ("status_bar.background", bg_base.clone()),
        ("panel.background", bg_base.clone()),
        ("panel.focused_border", border_active.clone()),
        ("pane.focused_border", border_active.clone()),
        ("search.match_background", hex_rgba_zed(&acc_amber, "44", "#FBBF24")),
        ("scrollbar.thumb.background", hex_rgba_zed(&text_muted, "40", "#94A3B8")),
        ("scrollbar.thumb.hover_background", hex_rgba_zed(&text_muted, "75", "#94A3B8")),
        ("scrollbar.thumb.border", "#00000000".to_string()),
        ("scrollbar.track.background", "#00000000".to_string()),
        ("scrollbar.track.border", "#00000000".to_string()),
        ("editor.foreground", text_primary.clone()),
        ("editor.background", bg_surface.clone()),
        ("editor.gutter.background", bg_surface.clone()),
        ("editor.subheader.background", bg_card.clone()),
        ("editor.active_line.background", hex_rgba_zed(&bg_hover, "55", "#1E2B43")),
        ("editor.highlighted_line.background", hex_rgba_zed(&bg_hover, "77", "#1E2B43")),
        ("editor.line_number", hex_rgba_zed(&text_muted, "88", "#94A3B8")),
        ("editor.active_line_number", border_active.clone()),
        ("editor.invisible", hex_rgba_zed(&text_muted, "44", "#94A3B8")),
        ("editor.wrap_guide", hex_rgba_zed(&border_dim, "88", "#1E293B")),
        ("editor.active_wrap_guide", hex_rgba_zed(&border_active, "66", "#38BDF8")),
        ("editor.document_highlight.read_background", hex_rgba_zed(&acc_sky, "26", "#38BDF8")),
        ("editor.document_highlight.write_background", hex_rgba_zed(&acc_amber, "2E", "#FBBF24")),
        ("link_text.hover", acc_cyan.clone()),
        ("terminal.background", bg_base),
        ("terminal.foreground", text_primary.clone()),
        ("terminal.bright_foreground", ansi_hex(15, &text_primary)),
        ("terminal.dim_foreground", text_muted.clone()),
        ("terminal.ansi.black", ansi_hex(0, "#0E131C")),
        ("terminal.ansi.red", ansi_hex(1, "#F43F5E")),
        ("terminal.ansi.green", ansi_hex(2, "#10B981")),
        ("terminal.ansi.yellow", ansi_hex(3, "#F59E0B")),
        ("terminal.ansi.blue", ansi_hex(4, "#38BDF8")),
        ("terminal.ansi.magenta", ansi_hex(5, "#A78BFA")),
        ("terminal.ansi.cyan", ansi_hex(6, "#22D3EE")),
        ("terminal.ansi.white", ansi_hex(7, "#94A3B8")),
        ("terminal.ansi.bright_black", ansi_hex(8, "#1E293B")),
        ("terminal.ansi.bright_red", ansi_hex(9, "#FB7185")),
        ("terminal.ansi.bright_green", ansi_hex(10, "#34D399")),
        ("terminal.ansi.bright_yellow", ansi_hex(11, "#FBBF24")),
        ("terminal.ansi.bright_blue", ansi_hex(12, "#60A5FA")),
        ("terminal.ansi.bright_magenta", ansi_hex(13, "#C084FC")),
        ("terminal.ansi.bright_cyan", ansi_hex(14, "#38E1FF")),
        ("terminal.ansi.bright_white", ansi_hex(15, "#F8FAFC")),
        ("conflict", acc_amber.clone()),
        ("conflict.background", hex_rgba_zed(&acc_amber, "20", "#FBBF24")),
        ("conflict.border", acc_amber.clone()),
        ("created", acc_emerald.clone()),
        ("created.background", hex_rgba_zed(&acc_emerald, "20", "#34D399")),
        ("created.border", acc_emerald.clone()),
        ("deleted", acc_rose.clone()),
        ("deleted.background", hex_rgba_zed(&acc_rose, "20", "#FB7185")),
        ("deleted.border", acc_rose.clone()),
        ("modified", acc_amber.clone()),
        ("modified.background", hex_rgba_zed(&acc_amber, "20", "#FBBF24")),
        ("modified.border", acc_amber.clone()),
        ("renamed", acc_sky.clone()),
        ("renamed.background", hex_rgba_zed(&acc_sky, "20", "#38BDF8")),
        ("renamed.border", acc_sky.clone()),
        ("ignored", text_muted.clone()),
        ("ignored.background", hex_rgba_zed(&text_muted, "18", "#94A3B8")),
        ("ignored.border", border_dim.clone()),
        ("hidden", text_muted.clone()),
        ("hidden.background", hex_rgba_zed(&text_muted, "18", "#94A3B8")),
        ("hidden.border", border_dim.clone()),
        ("error", acc_rose.clone()),
        ("error.background", hex_rgba_zed(&acc_rose, "22", "#FB7185")),
        ("error.border", acc_rose),
        ("warning", acc_amber.clone()),
        ("warning.background", hex_rgba_zed(&acc_amber, "22", "#FBBF24")),
        ("warning.border", acc_amber),
        ("info", acc_sky.clone()),
        ("info.background", hex_rgba_zed(&acc_sky, "22", "#38BDF8")),
        ("info.border", acc_sky),
        ("hint", acc_cyan.clone()),
        ("hint.background", hex_rgba_zed(&acc_cyan, "20", "#22D3EE")),
        ("hint.border", acc_cyan),
        ("success", acc_emerald.clone()),
        ("success.background", hex_rgba_zed(&acc_emerald, "20", "#34D399")),
        ("success.border", acc_emerald),
        ("predictive", text_muted.clone()),
        ("predictive.background", hex_rgba_zed(&bg_card, "80", "#171F2E")),
        ("predictive.border", border_dim.clone()),
        ("unreachable", text_muted.clone()),
        ("unreachable.background", hex_rgba_zed(&text_muted, "18", "#94A3B8")),
        ("unreachable.border", border_dim),
    ] {
        style.insert(k.to_string(), Value::String(v));
    }
    style.insert("players".to_string(), players);
    style.insert("syntax".to_string(), Value::Object(syntax_map));

    json!({
        "$schema": "https://zed.dev/schema/themes/v0.2.0.json",
        "name": "Antigravity Sync",
        "author": "Antigravity Quickshell",
        "themes": [
            {
                "name": "Antigravity",
                "appearance": "dark",
                "style": Value::Object(style),
            }
        ],
    })
}

fn apply_zed(palette: &Palette) {
    let themes_dir = PathBuf::from(home_dir()).join(".config/zed/themes");
    let _ = fs::create_dir_all(&themes_dir);
    let dest = themes_dir.join("antigravity.json");
    let tmp = themes_dir.join("antigravity.json.tmp");

    let payload = build_zed_theme_json(palette);
    if let Ok(mut json_str) = serde_json::to_string_pretty(&payload) {
        json_str.push('\n');
        if fs::write(&tmp, json_str).is_ok() {
            let _ = fs::rename(&tmp, &dest);
        }
    }
}

fn apply_hyprland(palette: &Palette, children: &mut Vec<Child>) {
    let primary = hex_lower6(&palette.border_active, "#2962FF");
    let secondary = hex_lower6(&palette.accent_cyan, "#00F0FF");
    let dim = hex_lower6(&palette.border_dim, "#1C2B42");

    let lua_cmd = format!(
        "hl.config({{ general = {{ col = {{ active_border = {{ colors = {{\"rgba({primary}ee)\", \"rgba({secondary}ee)\"}}, angle = 45 }}, inactive_border = \"rgba({dim}aa)\" }} }}, decoration = {{ shadow = {{ enabled = true, range = 28, render_power = 4, color = \"rgba({primary}44)\", color_inactive = \"rgba(00000044)\" }} }} }})"
    );
    if let Some(c) = spawn_quiet("hyprctl", &["eval", &lua_cmd]) {
        children.push(c);
    }

    let dir = hypr_dir();
    let lua_path = dir.join("hyprland.lua");
    if let Ok(existing) = fs::read_to_string(&lua_path) {
        let updated = update_hyprland_lua_content(&existing, &primary, &secondary, &dim);
        if updated != existing {
            let _ = fs::write(&lua_path, updated);
        }
    }

    let conf_path = dir.join("hyprland.conf");
    if let Ok(existing) = fs::read_to_string(&conf_path) {
        let updated = update_hyprland_conf_content(&existing, &primary, &secondary, &dim);
        if updated != existing {
            let _ = fs::write(&conf_path, updated);
        }
    }
}

fn build_gtk_css(p: &Palette) -> String {
    let bg_base = hex_rgb(&p.bg_base, "#090D14");
    let bg_surface = hex_rgb(&p.bg_surface, "#0F172A");
    let bg_card = hex_rgb(&p.bg_card, "#131C2E");
    let bg_hover = hex_rgb(&p.bg_hover, "#1E2B43");
    let border_dim = hex_rgb(&p.border_dim, "#1E293B");
    let accent = hex_rgb(&p.accent_cyan, "#38BDF8");
    let accent_alt = hex_rgb(&p.accent_violet, "#A78BFA");
    let on_accent = if luminance(&accent) > 0.45 {
        "#0F172A"
    } else {
        "#F8FAFC"
    };
    let ok = hex_rgb(&p.accent_emerald, "#34D399");
    let warn = hex_rgb(&p.accent_amber, "#FBBF24");
    let err = hex_rgb(&p.accent_rose, "#FB7185");
    let fg = hex_rgb(&p.text_primary, "#F8FAFC");
    let fg_dim = hex_rgb(&p.text_secondary, "#CBD5E1");
    let fg_muted = hex_rgb(&p.text_muted, "#94A3B8");
    let header_border = hex_to_rgba(&accent, 0.16);
    let sel_bg = hex_to_rgba(&accent, 0.28);

    format!(
        r#"/* Antigravity Quickshell Dynamic GTK3 / GTK4 / Libadwaita Palette */
/* Auto-generated by agy-tools apply_system_theme */

@define-color accent_color {accent};
@define-color accent_bg_color {accent};
@define-color accent_fg_color {on_accent};
@define-color destructive_color {err};
@define-color destructive_bg_color {err};
@define-color destructive_fg_color {fg};
@define-color success_color {ok};
@define-color success_bg_color {ok};
@define-color success_fg_color #0F172A;
@define-color warning_color {warn};
@define-color warning_bg_color {warn};
@define-color warning_fg_color #0F172A;
@define-color error_color {err};
@define-color error_bg_color {err};
@define-color error_fg_color {fg};

@define-color window_bg_color {bg_base};
@define-color window_fg_color {fg};
@define-color view_bg_color {bg_surface};
@define-color view_fg_color {fg};
@define-color headerbar_bg_color {bg_base};
@define-color headerbar_fg_color {fg};
@define-color headerbar_backdrop_color {bg_base};
@define-color headerbar_border_color {header_border};
@define-color headerbar_shade_color rgba(0, 0, 0, 0.24);
@define-color sidebar_bg_color {bg_surface};
@define-color sidebar_fg_color {fg_dim};
@define-color sidebar_backdrop_color {bg_base};
@define-color sidebar_border_color {border_dim};
@define-color card_bg_color {bg_card};
@define-color card_fg_color {fg};
@define-color dialog_bg_color {bg_surface};
@define-color dialog_fg_color {fg};
@define-color popover_bg_color {bg_card};
@define-color popover_fg_color {fg};
@define-color thumbnail_bg_color {bg_card};
@define-color thumbnail_fg_color {fg_dim};
@define-color shade_color rgba(0, 0, 0, 0.28);
@define-color scrollbar_outline_color rgba(0, 0, 0, 0.18);
@define-color borders {border_dim};

/* Subtle polish shared across GTK3 & GTK4 */
selection, *:selected {{
    background-color: {sel_bg};
    color: {fg};
}}

popover contents, menu {{
    background-color: {bg_card};
    color: {fg};
    border: 1px solid {border_dim};
}}

scrollbar slider {{
    background-color: {fg_muted};
    border-radius: 99px;
    opacity: 0.45;
}}

scrollbar slider:hover {{
    background-color: {accent_alt};
    opacity: 0.85;
}}
"#
    )
}

fn build_qt_colors_conf(p: &Palette) -> String {
    let to_argb = |hex: &str, fallback: &str| -> String {
        let c = hex_clean(&hex_rgb(hex, fallback)).to_lowercase();
        format!("#ff{c}")
    };
    let fg = to_argb(&p.text_primary, "#F8FAFC");
    let fg_dim = to_argb(&p.text_muted, "#94A3B8");
    let bg_base = to_argb(&p.bg_base, "#090D14");
    let bg_surface = to_argb(&p.bg_surface, "#0F172A");
    let bg_card = to_argb(&p.bg_card, "#131C2E");
    let bg_hover = to_argb(&p.bg_hover, "#1E2B43");
    let border = to_argb(&p.border_dim, "#1E293B");
    let accent = to_argb(&p.accent_cyan, "#38BDF8");
    let accent_alt = to_argb(&p.accent_violet, "#A78BFA");
    let on_accent = if luminance(&p.accent_cyan) > 0.45 {
        "#ff0f172a"
    } else {
        "#fff8fafc"
    };
    // 21 Qt ColorGroup roles:
    // WindowText, Button, Light, Midlight, Dark, Mid, Text, BrightText, ButtonText,
    // Base, Window, Shadow, Highlight, HighlightedText, Link, LinkVisited, AlternateBase,
    // NoRole, ToolTipBase, ToolTipText, PlaceholderText
    let active = [
        fg.as_str(), bg_card.as_str(), bg_hover.as_str(), bg_card.as_str(), bg_base.as_str(),
        border.as_str(), fg.as_str(), fg.as_str(), fg.as_str(), bg_surface.as_str(),
        bg_base.as_str(), "#ff000000", accent.as_str(), on_accent, accent.as_str(),
        accent_alt.as_str(), bg_card.as_str(), bg_base.as_str(), bg_card.as_str(),
        fg.as_str(), fg_dim.as_str(),
    ].join(", ");
    let disabled = [
        fg_dim.as_str(), bg_base.as_str(), bg_card.as_str(), bg_surface.as_str(), bg_base.as_str(),
        border.as_str(), fg_dim.as_str(), fg_dim.as_str(), fg_dim.as_str(), bg_base.as_str(),
        bg_base.as_str(), "#ff000000", bg_hover.as_str(), fg_dim.as_str(), fg_dim.as_str(),
        fg_dim.as_str(), bg_surface.as_str(), bg_base.as_str(), bg_card.as_str(),
        fg_dim.as_str(), fg_dim.as_str(),
    ].join(", ");
    format!(
        "[ColorScheme]\nactive_colors={active}\ndisabled_colors={disabled}\ninactive_colors={active}\n"
    )
}

fn build_qtct_conf(scheme_path: &Path) -> String {
    let sp = scheme_path.to_string_lossy();
    let icon_theme = if Path::new("/usr/share/icons/Papirus-Dark").is_dir() {
        "Papirus-Dark"
    } else if Path::new("/usr/share/icons/breeze-dark").is_dir() {
        "breeze-dark"
    } else {
        "Adwaita"
    };
    format!(
        "[Appearance]\ncolor_scheme_path={sp}\ncustom_palette=true\nicon_theme={icon_theme}\nstyle=Fusion\n"
    )
}

fn apply_qt_theme(palette: &Palette) {
    let home = PathBuf::from(home_dir());
    let colors_conf = build_qt_colors_conf(palette);

    for ver in ["qt6ct", "qt5ct"] {
        let colors_path = home.join(format!(".config/{ver}/colors/Antigravity.conf"));
        if let Some(parent) = colors_path.parent() {
            let _ = fs::create_dir_all(parent);
        }
        let _ = fs::write(&colors_path, &colors_conf);

        let main_conf = home.join(format!(".config/{ver}/{ver}.conf"));
        let _ = fs::write(&main_conf, build_qtct_conf(&colors_path));
    }

    // Write Kvantum color override so installing Kvantum works immediately too
    let kv_dir = home.join(".config/Kvantum/Antigravity");
    let _ = fs::create_dir_all(&kv_dir);
    let bg_base = hex_rgb(&palette.bg_base, "#090D14");
    let bg_surface = hex_rgb(&palette.bg_surface, "#0F172A");
    let bg_card = hex_rgb(&palette.bg_card, "#131C2E");
    let accent = hex_rgb(&palette.accent_cyan, "#38BDF8");
    let fg = hex_rgb(&palette.text_primary, "#F8FAFC");
    let kv_colors = format!(
        "[%General]\nauthor=Antigravity\ncomment=Synced dynamically from Quickshell\n\n[GeneralColors]\nwindow.color={bg_base}\nbase.color={bg_surface}\nalt.base.color={bg_card}\nbutton.color={bg_card}\nhighlight.color={accent}\nlink.color={accent}\ntext.color={fg}\nwindow.text.color={fg}\nbutton.text.color={fg}\ntooltip.base.color={bg_card}\ntooltip.text.color={fg}\n"
    );
    let _ = fs::write(kv_dir.join("Antigravity.colors"), kv_colors);
    let kv_cfg = home.join(".config/Kvantum/kvantum.kvconfig");
    if !kv_cfg.exists() {
        let _ = fs::write(&kv_cfg, "[General]\ntheme=Antigravity\n");
    }
}

fn apply_gtk_and_portals(palette: &Palette, children: &mut Vec<Child>) {
    let gtk = &palette.gtk_theme;
    let dconf_gtk = format!("'{gtk}'");
    let flatpak_env = format!("--env=GTK_THEME={gtk}");

    for (prog, args) in [
        ("gsettings", vec!["set", "org.gnome.desktop.interface", "color-scheme", "prefer-dark"]),
        ("gsettings", vec!["set", "org.gnome.desktop.interface", "gtk-theme", gtk.as_str()]),
        ("flatpak", vec!["override", "--user", flatpak_env.as_str()]),
        ("dconf", vec!["write", "/org/gnome/desktop/interface/gtk-theme", dconf_gtk.as_str()]),
        ("dconf", vec!["write", "/org/gnome/desktop/interface/color-scheme", "'prefer-dark'"]),
    ] {
        if let Some(c) = spawn_quiet(prog, &args) {
            children.push(c);
        }
    }

    let home = PathBuf::from(home_dir());
    let gtk_css = build_gtk_css(palette);
    for rel in [".config/gtk-3.0", ".config/gtk-4.0"] {
        let dir = home.join(rel);
        let _ = fs::create_dir_all(&dir);
        let ini = dir.join("settings.ini");
        update_ini_file(&ini, "gtk-theme-name", gtk);
        update_ini_file(&ini, "gtk-application-prefer-dark-theme", "1");
        let _ = fs::write(dir.join("gtk.css"), &gtk_css);
    }
    update_gtk2_file(&home.join(".gtkrc-2.0"), gtk);
}

fn build_teams_css(p: &Palette, theme_key: &str) -> String {
    let bg_base = hex_rgb(&p.bg_base, "#0b1120");
    let bg_surface = hex_rgb(&p.bg_surface, "#0f172a");
    let bg_card = hex_rgb(&p.bg_card, "#162032");
    let bg_hover = hex_rgb(&p.bg_hover, "#1e293b");
    let bg_active = hex_rgb(&p.bg_active, "#253349");
    let text_primary = hex_rgb(&p.text_primary, "#f8fafc");
    let text_secondary = hex_rgb(&p.text_secondary, "#cbd5e1");
    let text_muted = hex_rgb(&p.text_muted, "#94a3b8");
    let accent = hex_rgb(&p.accent_cyan, "#38bdf8");
    let accent_alt = hex_rgb(&p.accent_violet, "#a78bfa");
    let accent_ok = hex_rgb(&p.accent_emerald, "#34d399");
    let accent_warn = hex_rgb(&p.accent_amber, "#fbbf24");
    let accent_err = hex_rgb(&p.accent_rose, "#fb7185");
    let border_dim = hex_to_rgba(&accent, 0.16);
    let border_glow = hex_to_rgba(&accent, 0.48);
    let sel_bg = hex_to_rgba(&accent, 0.16);
    let sel_bg_end = hex_to_rgba(&accent_alt, 0.08);
    let hover_bg = hex_to_rgba(&accent, 0.10);
    let ambient_a = hex_to_rgba(&accent, 0.07);
    let ambient_b = hex_to_rgba(&accent_alt, 0.08);
    let focus_ring = hex_to_rgba(&accent, 0.22);
    let scroll_thumb = hex_to_rgba(&accent, 0.30);
    let scroll_hover = hex_to_rgba(&accent, 0.55);

    format!(
        r#"/* Antigravity Quickshell Synced Theme ({theme_key}) */
/* Auto-generated natively by Rust apply_system_theme */

:root,
html,
body,
[data-theme],
.fui-FluentProvider,
[class*="fui-FluentProvider"] {{
  /* Fluent UI v9 Surface & Background Tokens */
  --colorNeutralBackground1: {bg_base} !important;
  --colorNeutralBackground1Hover: {bg_hover} !important;
  --colorNeutralBackground1Pressed: {bg_active} !important;
  --colorNeutralBackground1Selected: {bg_active} !important;
  --colorNeutralBackground2: {bg_surface} !important;
  --colorNeutralBackground2Hover: {bg_hover} !important;
  --colorNeutralBackground2Pressed: {bg_active} !important;
  --colorNeutralBackground2Selected: {bg_active} !important;
  --colorNeutralBackground3: {bg_card} !important;
  --colorNeutralBackground3Hover: {bg_hover} !important;
  --colorNeutralBackground3Pressed: {bg_active} !important;
  --colorNeutralBackground3Selected: {bg_active} !important;
  --colorNeutralBackground4: {bg_card} !important;
  --colorNeutralBackground5: {bg_surface} !important;
  --colorNeutralBackground6: {bg_hover} !important;
  --colorNeutralBackgroundStatic: {bg_card} !important;
  --colorNeutralBackgroundAlpha: {bg_surface} !important;
  --colorNeutralBackgroundAlpha2: {bg_card} !important;
  --colorSubtleBackground: transparent !important;
  --colorSubtleBackgroundHover: {hover_bg} !important;
  --colorSubtleBackgroundPressed: {sel_bg} !important;
  --colorSubtleBackgroundSelected: {sel_bg} !important;
  --colorSubtleBackgroundLightAlphaHover: {hover_bg} !important;
  --colorSubtleBackgroundLightAlphaSelected: {sel_bg} !important;

  /* Foreground / Text Tokens */
  --colorNeutralForeground1: {text_primary} !important;
  --colorNeutralForeground1Hover: {text_primary} !important;
  --colorNeutralForeground1Pressed: {text_primary} !important;
  --colorNeutralForeground1Selected: {text_primary} !important;
  --colorNeutralForeground2: {text_secondary} !important;
  --colorNeutralForeground2Hover: {text_primary} !important;
  --colorNeutralForeground2BrandHover: {accent} !important;
  --colorNeutralForeground2BrandSelected: {accent} !important;
  --colorNeutralForeground3: {text_muted} !important;
  --colorNeutralForeground4: {text_muted} !important;

  /* Brand & Accent Tokens */
  --colorBrandBackground: {accent} !important;
  --colorBrandBackgroundHover: {accent_alt} !important;
  --colorBrandBackgroundPressed: {accent_alt} !important;
  --colorBrandBackgroundSelected: {accent} !important;
  --colorBrandBackground2: {sel_bg} !important;
  --colorBrandForeground1: {accent} !important;
  --colorBrandForeground2: {accent_alt} !important;
  --colorBrandForegroundLink: {accent} !important;
  --colorBrandForegroundLinkHover: {accent_alt} !important;
  --colorBrandStroke1: {accent} !important;
  --colorBrandStroke2: {border_glow} !important;

  /* Borders & Dividers */
  --colorNeutralStroke1: {border_dim} !important;
  --colorNeutralStroke1Hover: {border_glow} !important;
  --colorNeutralStroke2: {border_dim} !important;
  --colorNeutralStroke3: {border_dim} !important;
  --colorNeutralStrokeAccessible: {text_muted} !important;

  /* Status Colors */
  --colorPaletteGreenForeground1: {accent_ok} !important;
  --colorPaletteYellowForeground1: {accent_warn} !important;
  --colorPaletteRedForeground1: {accent_err} !important;
}}

/* Global base */
html,
body,
#app,
#outer-shell,
.app-container {{
  background-color: {bg_base} !important;
  color: {text_primary} !important;
}}

/* Segment 1: Top Title Bar & Search Pill */
[data-tid="title-bar"],
header[role="banner"] {{
  background: linear-gradient(90deg, {bg_base} 0%, {bg_surface} 50%, {bg_base} 100%) !important;
  border-bottom: 1px solid {border_dim} !important;
}}
[data-tid="AUTOSUGGEST_INPUT"],
header[role="banner"] [role="combobox"] {{
  background-color: {bg_card} !important;
  border: 1px solid {border_dim} !important;
  color: {text_primary} !important;
  border-radius: 10px !important;
  transition: border-color 0.16s ease, box-shadow 0.16s ease !important;
}}
[data-tid="AUTOSUGGEST_INPUT"]:focus-within,
header[role="banner"] [role="combobox"]:focus-within {{
  border-color: {accent} !important;
  box-shadow: 0 0 0 2px {focus_ring} !important;
}}

/* Segment 2: Left App Icon Rail */
[data-tid="app-bar-wrapper"],
[data-tid="app-bar"],
nav[aria-label*="App bar"],
.app-bar {{
  background-color: {bg_base} !important;
  border-right: 1px solid {border_dim} !important;
}}
[data-tid="app-bar-wrapper"] button[aria-selected="true"],
[data-tid="app-bar"] button[aria-selected="true"],
nav[aria-label*="App bar"] button[aria-pressed="true"] {{
  background: linear-gradient(135deg, {sel_bg}, {sel_bg_end}) !important;
  color: {accent} !important;
  border-radius: 10px !important;
  box-shadow: inset 2px 0 0 {accent} !important;
}}

/* Segment 3: Chat / Channel Left Sidebar */
[data-tid="left-rail-wrapper"],
[data-tid="chat-pane-list"],
[data-tid="chat-list"],
[data-tid="rail-header"],
.ts-left-rail-wrapper,
aside {{
  background-color: {bg_surface} !important;
  border-right: 1px solid {border_dim} !important;
}}

/* Filter pills (Unread, Channels, Chats) */
[data-tid="chat-list-filter-pills"] button,
.fui-Tag,
.fui-ToggleButton {{
  background-color: {bg_card} !important;
  border: 1px solid {border_dim} !important;
  color: {text_secondary} !important;
  border-radius: 999px !important;
  transition: all 0.15s ease !important;
}}
[data-tid="chat-list-filter-pills"] button[aria-pressed="true"],
.fui-ToggleButton[aria-checked="true"] {{
  background: linear-gradient(135deg, {sel_bg}, {sel_bg_end}) !important;
  border-color: {accent} !important;
  color: {accent} !important;
}}

/* Active / Selected & Hovered Chat Rows */
[data-tid="chat-list-item"],
[data-tid="channel-list-item"],
[role="treeitem"] {{
  border-radius: 10px !important;
  margin: 1px 6px !important;
  transition: background-color 0.14s ease !important;
}}
[data-tid="chat-list-item"][aria-selected="true"],
[data-tid="channel-list-item"][aria-selected="true"],
[role="treeitem"][aria-selected="true"],
[role="listitem"][aria-selected="true"],
[aria-current="page"] {{
  background: linear-gradient(90deg, {sel_bg} 0%, {sel_bg_end} 100%) !important;
  box-shadow: inset 3px 0 0 {accent}, 0 2px 10px rgba(0, 0, 0, 0.18) !important;
}}
[data-tid="chat-list-item"]:hover,
[data-tid="channel-list-item"]:hover,
[role="treeitem"]:hover {{
  background-color: {hover_bg} !important;
}}

/* Segment 4: Main Message Pane with Subtle Ambient Depth */
[data-tid="message-pane-layout"],
[data-tid="chat-pane-message-list"],
main {{
  background:
    radial-gradient(circle at 82% 14%, {ambient_b} 0%, transparent 42%),
    radial-gradient(circle at 18% 82%, {ambient_a} 0%, transparent 45%),
    {bg_base} !important;
}}
[data-tid="message-pane-header"] {{
  background-color: {bg_surface} !important;
  border-bottom: 1px solid {border_dim} !important;
}}

/* Segment 5: Message Cards, Bubbles & Adaptive Cards */
[data-tid="message-body"],
[data-tid="adaptive-card"],
.ac-adaptiveCard,
.ac-container,
.fui-Card,
[class*="messageBody"] {{
  background-color: {bg_card} !important;
  border: 1px solid {border_dim} !important;
  border-radius: 12px !important;
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.05), 0 4px 14px rgba(0, 0, 0, 0.20) !important;
}}
.ac-pushButton,
[data-tid="adaptive-card"] button {{
  background: linear-gradient(135deg, {bg_hover}, {bg_card}) !important;
  border: 1px solid {border_glow} !important;
  color: {text_primary} !important;
  border-radius: 8px !important;
  font-weight: 600 !important;
  transition: all 0.15s ease !important;
}}
.ac-pushButton:hover,
[data-tid="adaptive-card"] button:hover {{
  background: linear-gradient(135deg, {sel_bg}, {sel_bg_end}) !important;
  border-color: {accent} !important;
  color: {accent} !important;
  transform: translateY(-1px) !important;
}}

/* Segment 6: Compose Box (single elevated pill with focus glow) */
[data-tid="new-message-box"],
[data-tid="compose-box"],
[data-tid="ckeditor"] {{
  background-color: {bg_card} !important;
  border: 1px solid {border_dim} !important;
  border-radius: 14px !important;
  box-shadow: 0 4px 16px rgba(0, 0, 0, 0.22) !important;
  transition: border-color 0.16s ease, box-shadow 0.16s ease !important;
}}
[data-tid="new-message-box"]:focus-within,
[data-tid="compose-box"]:focus-within,
[data-tid="ckeditor"]:focus-within {{
  border-color: {accent} !important;
  box-shadow: 0 0 0 2px {focus_ring}, 0 6px 20px rgba(0, 0, 0, 0.28) !important;
}}
[data-tid="ckeditor"] [role="textbox"],
[data-tid="ckeditor"] div[contenteditable="true"],
[data-tid="new-message-box"] [role="textbox"],
[data-tid="new-message-box"] div[contenteditable="true"],
[data-tid="compose-box"] [role="textbox"],
[data-tid="compose-box"] div[contenteditable="true"] {{
  background-color: transparent !important;
  border: none !important;
  border-radius: 0 !important;
  box-shadow: none !important;
  color: {text_primary} !important;
}}

/* Popups, Context Menus & Dialogs */
.fui-MenuPopover,
.fui-PopoverSurface,
.fui-DialogSurface,
[role="menu"],
[role="dialog"] {{
  background-color: {bg_surface} !important;
  border: 1px solid {border_glow} !important;
  border-radius: 14px !important;
  box-shadow: 0 12px 32px rgba(0, 0, 0, 0.45) !important;
  color: {text_primary} !important;
}}

/* Compact full-width message layout */
.ts-message-list-container,
virtual-repeat > .list-wrap > .item-wrap {{
  max-width: 100% !important;
}}

/* Custom thin scrollbars */
::-webkit-scrollbar {{
  width: 6px !important;
  height: 6px !important;
}}
::-webkit-scrollbar-track {{
  background: {bg_base} !important;
}}
::-webkit-scrollbar-thumb {{
  background: {scroll_thumb} !important;
  border-radius: 3px !important;
}}
::-webkit-scrollbar-thumb:hover {{
  background: {scroll_hover} !important;
}}
"#
    )
}

fn apply_teams(theme_key: &str, p: &Palette) {
    let teams_dir = PathBuf::from(home_dir())
        .join(".var/app/com.github.IsmaelMartinez.teams_for_linux/config/teams-for-linux");
    if !teams_dir.exists() {
        return;
    }

    let theme_dir = teams_dir.join("themes/antigravity");
    if fs::create_dir_all(&theme_dir).is_err() {
        return;
    }

    let meta = json!({
        "id": "antigravity",
        "name": "Antigravity (Synced)",
        "css": "theme.css",
        "author": "Antigravity Quickshell",
        "version": "1.0.0",
        "description": format!("Synced natively with Antigravity theme: {}", theme_key)
    });
    if let Ok(s) = serde_json::to_string_pretty(&meta) {
        let _ = fs::write(theme_dir.join("theme.json"), s);
    }

    let css = build_teams_css(p, theme_key);
    let _ = fs::write(theme_dir.join("theme.css"), css);

    let cfg_path = teams_dir.join("config.json");
    let mut cfg: Value = fs::read_to_string(&cfg_path)
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_else(|| json!({}));
    if !cfg.is_object() {
        cfg = json!({});
    }
    if cfg.get("appearance").and_then(|v| v.as_object()).is_none() {
        cfg["appearance"] = json!({});
    }
    cfg["appearance"]["cssName"] = Value::String("custom:antigravity".to_string());
    if let Ok(s) = serde_json::to_string_pretty(&cfg) {
        let _ = fs::write(&cfg_path, s);
    }
}

fn blend_hex(a: &str, b: &str, t: f32) -> String {
    let (ar, ag, ab) = parse_rgb_tuple(a, (99, 102, 241));
    let (br, bg, bb) = parse_rgb_tuple(b, (255, 255, 255));
    let mix = |x: u8, y: u8| -> u8 {
        ((x as f32) * (1.0 - t) + (y as f32) * t).round().clamp(0.0, 255.0) as u8
    };
    format!("#{:02x}{:02x}{:02x}", mix(ar, br), mix(ag, bg), mix(ab, bb))
}

fn luminance(hex_code: &str) -> f32 {
    let (r, g, b) = parse_rgb_tuple(hex_code, (15, 23, 42));
    0.2126 * (r as f32) + 0.7152 * (g as f32) + 0.0722 * (b as f32)
}

fn build_spotifast_theme_json(p: &Palette) -> Value {
    let is_light = luminance(&p.bg_base) > 128.0;
    let base = if is_light { "light" } else { "dark" };

    let accent = hex_lower6(&p.border_active, &p.accent_violet);
    let accent_hex = format!("#{accent}");
    let accent_hover = if is_light {
        blend_hex(&accent_hex, "#000000", 0.14)
    } else {
        blend_hex(&accent_hex, "#ffffff", 0.16)
    };
    let on_accent = if luminance(&accent_hex) > 145.0 {
        if is_light {
            "#0b0f17".to_string()
        } else {
            format!("#{}", hex_lower6(&p.bg_base, "#0b0f17"))
        }
    } else {
        "#f8fafc".to_string()
    };

    let bg_base = hex_lower6(&p.bg_base, "#090d14");
    let overlay = format!("#{bg_base}b8");
    let shadow = if is_light { "#00000028" } else { "#00000066" };
    let tint = format!("#{accent}22");

    json!({
        "base": base,
        "colors": {
            "window": format!("#{bg_base}"),
            "panel": format!("#{}", hex_lower6(&p.bg_surface, "#0f172a")),
            "surface": format!("#{}", hex_lower6(&p.bg_card, "#131c2e")),
            "surface_hover": format!("#{}", hex_lower6(&p.bg_hover, "#1e2b43")),
            "surface_active": format!("#{}", hex_lower6(&p.bg_active, "#28395a")),
            "outline": format!("#{}", hex_lower6(&p.border_dim, "#1e293b")),
            "text": format!("#{}", hex_lower6(&p.text_primary, "#f8fafc")),
            "secondary": format!("#{}", hex_lower6(&p.text_secondary, "#cbd5e1")),
            "dim": format!("#{}", hex_lower6(&p.text_muted, "#94a3b8")),
            "accent": accent_hex,
            "accent_hover": accent_hover,
            "on_accent": on_accent,
            "danger": format!("#{}", hex_lower6(&p.accent_rose, "#fb7185")),
            "warning": format!("#{}", hex_lower6(&p.accent_amber, "#fbbf24")),
            "overlay": overlay,
            "shadow": shadow,
            "tint": tint
        }
    })
}

fn binary_exists(name: &str) -> bool {
    env::var_os("PATH")
        .map(|paths| {
            env::split_paths(&paths).any(|dir| {
                let candidate = dir.join(name);
                if !candidate.is_file() {
                    return false;
                }
                #[cfg(unix)]
                {
                    use std::os::unix::fs::PermissionsExt;
                    fs::metadata(&candidate)
                        .map(|m| m.permissions().mode() & 0o111 != 0)
                        .unwrap_or(false)
                }
                #[cfg(not(unix))]
                {
                    true
                }
            })
        })
        .unwrap_or(false)
}

fn apply_spotifast(p: &Palette, children: &mut Vec<Child>) {
    if !binary_exists("spotifast") {
        return;
    }

    let cfg_dir = PathBuf::from(home_dir()).join(".config/spotifast");
    if !cfg_dir.exists() {
        return;
    }

    let themes_dir = cfg_dir.join("themes");
    if fs::create_dir_all(&themes_dir).is_err() {
        return;
    }

    let theme_file = "Antigravity.json";
    let theme_json = build_spotifast_theme_json(p);
    if let Ok(s) = serde_json::to_string_pretty(&theme_json) {
        let _ = fs::write(themes_dir.join(theme_file), s);
    }

    let settings_path = cfg_dir.join("settings.json");
    if let Ok(raw) = fs::read_to_string(&settings_path) {
        if let Ok(mut cfg) = serde_json::from_str::<Value>(&raw) {
            if cfg.is_object() {
                let needs_update = cfg
                    .get("custom_theme")
                    .and_then(|v| v.as_str())
                    != Some(theme_file);
                if needs_update {
                    cfg["custom_theme"] = Value::String(theme_file.to_string());
                    if let Ok(s) = serde_json::to_string_pretty(&cfg) {
                        let _ = fs::write(&settings_path, s);
                    }
                }
            }
        }
    }

    if let Ok(child) = Command::new("spotifast")
        .arg("reload-themes")
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
    {
        children.push(child);
    }
}

pub fn run_mode(args: &[String], default_mode: &str) {
    let mut mode = default_mode;
    let mut key_arg: Option<&str> = None;

    for a in args {
        match a.as_str() {
            "--hyprlock-only" | "--hyprlock" => mode = "hyprlock",
            "--zed-only" | "--zed" => mode = "zed",
            "--hyprland-only" | "--hyprland" => mode = "hyprland",
            "--teams-only" | "--teams" => mode = "teams",
            "--spotifast-only" | "--spotifast" => mode = "spotifast",
            "--gtk-qt-only" | "--gtk-qt" => mode = "gtkqt",
            s if !s.starts_with('-') && key_arg.is_none() => key_arg = Some(s),
            _ => {}
        }
    }

    let theme_key = resolve_theme_key(key_arg);
    let palette = resolve_palette(&theme_key);
    let mut children: Vec<Child> = Vec::new();

    match mode {
        "hyprlock" => apply_hyprlock(&theme_key, &palette),
        "zed" => apply_zed(&palette),
        "hyprland" => apply_hyprland(&palette, &mut children),
        "teams" => apply_teams(&theme_key, &palette),
        "spotifast" => apply_spotifast(&palette, &mut children),
        "gtkqt" => {
            apply_gtk_and_portals(&palette, &mut children);
            apply_qt_theme(&palette);
        }
        _ => {
            apply_gtk_and_portals(&palette, &mut children);
            apply_qt_theme(&palette);
            apply_hyprlock(&theme_key, &palette);
            apply_hyprland(&palette, &mut children);
            apply_zed(&palette);
            apply_teams(&theme_key, &palette);
            apply_spotifast(&palette, &mut children);
        }
    }

    for mut child in children {
        let _ = child.wait();
    }
}

pub fn run(args: &[String]) {
    run_mode(args, "all");
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hex_helpers_handle_6_8_and_3_digit_hex() {
        assert_eq!(hex_rgb("#282828", "#000000"), "#282828");
        assert_eq!(hex_rgb("#F2181825", "#000000"), "#181825");
        assert_eq!(hex_rgb("#abc", "#000000"), "#AABBCC");
        assert_eq!(hex_to_rgb("#FABD2F"), "rgb(250, 189, 47)");
        assert_eq!(hex_to_rgba("#FABD2F", 0.5), "rgba(250, 189, 47, 0.50)");
        assert_eq!(hex_clean("#A89984"), "A89984");
    }

    #[test]
    fn gruvbox_zed_theme_has_layered_surfaces() {
        let pal = resolve_palette("gruvbox");
        let zed = build_zed_theme_json(&pal);
        let style = &zed["themes"][0]["style"];
        assert_eq!(style["background"], "#282828");
        assert_eq!(style["title_bar.background"], "#1D2021");
        assert_eq!(style["elevated_surface.background"], "#32302F");
        assert_eq!(style["border"], "#3C3836");
        assert_eq!(style["border.focused"], "#FABD2F");
        assert_eq!(style["text"], "#FBF1C7");
    }

    #[test]
    fn ini_and_hyprland_updates_preserve_other_settings() {
        let ini = "[Settings]\ngtk-font-name = Sans 10\ngtk-theme-name = OldTheme\n";
        let updated = update_ini_content(ini, "gtk-theme-name", "Obsidian-flow-yellow-dark");
        assert!(updated.contains("gtk-font-name = Sans 10"));
        assert!(updated.contains("gtk-theme-name = Obsidian-flow-yellow-dark"));
        assert!(!updated.contains("OldTheme"));

        let lua = "        col = {\n            active_border   = { colors = {\"rgba(111111ee)\", \"rgba(222222ee)\"}, angle = 45 },\n            inactive_border = \"rgba(333333aa)\",\n        },\n        shadow = {\n            enabled = true,\n            color = \"rgba(11111144)\",\n            color_inactive = \"rgba(00000044)\",\n        },";
        let lua_out = update_hyprland_lua_content(lua, "fabd2f", "8ec07c", "3c3836");
        assert!(lua_out.contains("rgba(fabd2fee)"));
        assert!(lua_out.contains("rgba(8ec07cee)"));
        assert!(lua_out.contains("inactive_border = \"rgba(3c3836aa)\""));
        assert!(lua_out.contains("color = \"rgba(fabd2f44)\""));
        assert!(lua_out.contains("color_inactive = \"rgba(00000044)\""));
    }

    #[test]
    fn spotifast_theme_json_matches_schema() {
        let pal = resolve_palette("catppuccin");
        let sf = build_spotifast_theme_json(&pal);
        assert_eq!(sf["base"], "dark");
        let colors = sf["colors"].as_object().unwrap();
        for key in [
            "window",
            "panel",
            "surface",
            "surface_hover",
            "surface_active",
            "outline",
            "text",
            "secondary",
            "dim",
            "accent",
            "accent_hover",
            "on_accent",
            "danger",
            "warning",
            "overlay",
            "shadow",
            "tint",
        ] {
            let val = colors[key].as_str().unwrap();
            assert!(val.starts_with('#'), "{key} missing #: {val}");
            assert!(
                val.len() == 7 || val.len() == 9,
                "{key} invalid hex len: {val}"
            );
        }
    }

    #[test]
    fn gtk_and_qt_themes_contain_palette_tokens() {
        let pal = resolve_palette("gruvbox");
        let css = build_gtk_css(&pal);
        assert!(css.contains("@define-color window_bg_color #1D2021;"));
        assert!(css.contains("@define-color accent_color #8EC07C;"));
        let qt = build_qt_colors_conf(&pal);
        assert!(qt.contains("[ColorScheme]"));
        assert!(qt.contains("active_colors="));
        assert!(qt.contains("#ff1d2021"));
    }
}
