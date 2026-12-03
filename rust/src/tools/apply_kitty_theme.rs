//! Native Kitty Terminal Theme Generator (`bin/apply_kitty_theme`)
//! Writes `~/.local/state/quickshell/user/generated/terminal/kitty-theme.conf`
//! and sends SIGUSR1 to active kitty instances.

use serde_json::Value;
use std::env;
use std::fs;
use std::path::PathBuf;

struct KittyPalette {
    bg: String,
    fg: String,
    cursor: String,
    sel_bg: String,
    sel_fg: String,
    colors: Vec<String>,
    starship: [(&'static str, String); 20],
}

pub(crate) fn home_dir() -> String {
    env::var("HOME").unwrap_or_else(|_| "/home/alvin".to_string())
}

pub(crate) fn state_dir() -> PathBuf {
    PathBuf::from(home_dir()).join(".local/state/quickshell/user")
}

fn built_in_kitty(key: &str) -> Option<KittyPalette> {
    let make = |bg: &str,
                fg: &str,
                cursor: &str,
                sel_bg: &str,
                sel_fg: &str,
                colors: [&str; 16],
                st: [&str; 20]| {
        KittyPalette {
            bg: bg.to_string(),
            fg: fg.to_string(),
            cursor: cursor.to_string(),
            sel_bg: sel_bg.to_string(),
            sel_fg: sel_fg.to_string(),
            colors: colors.iter().map(|s| s.to_string()).collect(),
            starship: [
                ("255", st[0].to_string()),
                ("254", st[1].to_string()),
                ("253", st[2].to_string()),
                ("252", st[3].to_string()),
                ("251", st[4].to_string()),
                ("250", st[5].to_string()),
                ("249", st[6].to_string()),
                ("248", st[7].to_string()),
                ("232", st[8].to_string()),
                ("233", st[9].to_string()),
                ("234", st[10].to_string()),
                ("235", st[11].to_string()),
                ("236", st[12].to_string()),
                ("237", st[13].to_string()),
                ("238", st[14].to_string()),
                ("239", st[15].to_string()),
                ("240", st[16].to_string()),
                ("243", st[17].to_string()),
                ("244", st[18].to_string()),
                ("245", st[19].to_string()),
            ],
        }
    };

    match key {
        "arythmatic" => Some(make(
            "#080B10",
            "#F8FAFC",
            "#FFAA00",
            "#222C40",
            "#F8FAFC",
            [
                "#0E131C", "#F43F5E", "#00C758", "#FFAA00", "#FF8C00", "#FFC533", "#00C758", "#8E9EB5",
                "#171F2E", "#FB7185", "#05DF72", "#FFC533", "#FFAA00", "#FFD266", "#38E1FF", "#F8FAFC",
            ],
            [
                "#FFAA00", "#FF8C00", "#FFC533", "#1C2536", "#00C758", "#05DF72", "#F43F5E", "#0E131C",
                "#080B10", "#F8FAFC", "#141B29", "#171F2E", "#FFAA00", "#00C758", "#F43F5E", "#FB7185",
                "#080B10", "#FFAA00", "#FFC533", "#8E9EB5",
            ],
        )),
        "askmeidentity" => Some(make(
            "#080B11",
            "#F8FAFC",
            "#00F0FF",
            "#1C2B42",
            "#F8FAFC",
            [
                "#0E1522", "#F43F5E", "#60B01C", "#F59E0B", "#2962FF", "#60B01C", "#00F0FF", "#8295AD",
                "#172338", "#FB7185", "#78D32E", "#FBBF24", "#3D7BFF", "#8AE63D", "#38E1FF", "#F8FAFC",
            ],
            [
                "#2962FF", "#1965D8", "#00F0FF", "#1C2B42", "#60B01C", "#78D32E", "#F43F5E", "#0E1522",
                "#080B11", "#F8FAFC", "#141F32", "#172338", "#2962FF", "#60B01C", "#F43F5E", "#FB7185",
                "#080B11", "#2962FF", "#00F0FF", "#8295AD",
            ],
        )),
        "deepspace" => Some(make(
            "#090D14",
            "#F8FAFC",
            "#8B5CF6",
            "#1E2B43",
            "#F8FAFC",
            [
                "#141D2D", "#F43F5E", "#10B981", "#F59E0B", "#38BDF8", "#8B5CF6", "#06B6D4", "#94A3B8",
                "#1E293B", "#FB7185", "#34D399", "#FBBF24", "#60A5FA", "#A78BFA", "#22D3EE", "#F8FAFC",
            ],
            [
                "#8B5CF6", "#6366F1", "#38BDF8", "#1E2B43", "#06B6D4", "#10B981", "#F43F5E", "#141D2D",
                "#090D14", "#F8FAFC", "#1E293B", "#1E2B43", "#8B5CF6", "#6366F1", "#F43F5E", "#FB7185",
                "#090D14", "#8B5CF6", "#F43F5E", "#64748B",
            ],
        )),
        "catppuccin" => Some(make(
            "#1E1E2E",
            "#CDD6F4",
            "#F5E0DC",
            "#45475A",
            "#CDD6F4",
            [
                "#45475A", "#F38BA8", "#A6E3A1", "#F9E2AF", "#89B4FA", "#F5C2E7", "#94E2D5", "#BAC2DE",
                "#585B70", "#F38BA8", "#A6E3A1", "#F9E2AF", "#89B4FA", "#F5C2E7", "#94E2D5", "#A6ADC8",
            ],
            [
                "#CBA6F7", "#B4BEFE", "#74C7EC", "#313244", "#89DCEB", "#A6E3A1", "#F38BA8", "#181825",
                "#11111B", "#CDD6F4", "#313244", "#45475A", "#CBA6F7", "#B4BEFE", "#F38BA8", "#F5C2E7",
                "#11111B", "#CBA6F7", "#F38BA8", "#A6ADC8",
            ],
        )),
        "tokyonight" => Some(make(
            "#1A1B26",
            "#C0CAF5",
            "#C0CAF5",
            "#283457",
            "#C0CAF5",
            [
                "#15161E", "#F7768E", "#9ECE6A", "#E0AF68", "#7AA2F7", "#BB9AF7", "#7DCFFF", "#A9B1D6",
                "#414868", "#F7768E", "#9ECE6A", "#E0AF68", "#7AA2F7", "#BB9AF7", "#7DCFFF", "#C0CAF5",
            ],
            [
                "#BB9AF7", "#7AA2F7", "#7DCFFF", "#292E42", "#2AC3DE", "#9ECE6A", "#F7768E", "#1F2335",
                "#16161E", "#C0CAF5", "#292E42", "#343B58", "#BB9AF7", "#7AA2F7", "#F7768E", "#FF9E64",
                "#16161E", "#BB9AF7", "#F7768E", "#565F89",
            ],
        )),
        "nord" => Some(make(
            "#2E3440",
            "#ECEFF4",
            "#D8DEE9",
            "#434C5E",
            "#ECEFF4",
            [
                "#3B4252", "#BF616A", "#A3BE8C", "#EBCB8B", "#81A1C1", "#B48EAD", "#88C0D0", "#E5E9F0",
                "#4C566A", "#BF616A", "#A3BE8C", "#EBCB8B", "#81A1C1", "#B48EAD", "#8FBCBB", "#ECEFF4",
            ],
            [
                "#88C0D0", "#81A1C1", "#8FBCBB", "#3B4252", "#5E81AC", "#A3BE8C", "#BF616A", "#2E3440",
                "#242933", "#ECEFF4", "#3B4252", "#434C5E", "#88C0D0", "#B48EAD", "#BF616A", "#EBCB8B",
                "#242933", "#88C0D0", "#BF616A", "#98A2B3",
            ],
        )),
        "cyberpunk" => Some(make(
            "#0F0A1C",
            "#FFF0FA",
            "#FF007F",
            "#322353",
            "#00F0FF",
            [
                "#18122B", "#FF007F", "#10E599", "#FFE600", "#38BDF8", "#D946EF", "#00F0FF", "#E0B0DF",
                "#462F76", "#FF3399", "#33FFBB", "#FFFF33", "#60A5FA", "#E879F9", "#38BDF8", "#FFFFFF",
            ],
            [
                "#FF007F", "#D946EF", "#00F0FF", "#21193D", "#10E599", "#FFE600", "#FF007F", "#18122B",
                "#08040C", "#FFF0FA", "#21193D", "#322353", "#FF007F", "#D946EF", "#FF007F", "#FFE600",
                "#08040C", "#FF007F", "#FF007F", "#9F7B9E",
            ],
        )),
        "gruvbox" => Some(make(
            "#282828",
            "#EBDBB2",
            "#EBDBB2",
            "#504945",
            "#EBDBB2",
            [
                "#282828", "#CC241D", "#98971A", "#D79921", "#458588", "#B16286", "#689D6A", "#A89984",
                "#928374", "#FB4934", "#B8BB26", "#FABD2F", "#83A598", "#D3869B", "#8EC07C", "#EBDBB2",
            ],
            [
                "#FABD2F", "#FE8019", "#8EC07C", "#3C3836", "#83A598", "#B8BB26", "#FB4934", "#32302F",
                "#1D2021", "#EBDBB2", "#32302F", "#504945", "#FABD2F", "#D3869B", "#FB4934", "#FE8019",
                "#1D2021", "#FABD2F", "#FB4934", "#A89984",
            ],
        )),
        _ => None,
    }
}

fn jstr(v: &Value, key: &str, default: &str) -> String {
    v.get(key)
        .and_then(|x| x.as_str())
        .map(|s| s.to_string())
        .unwrap_or_else(|| default.to_string())
}

fn palette_to_kitty(p: &Value) -> KittyPalette {
    let bg = jstr(p, "bgBase", "#090D14");
    let fg = jstr(p, "textPrimary", "#F8FAFC");
    let acc_sky = jstr(p, "accentSky", "#38BDF8");
    let acc_violet = jstr(p, "accentViolet", "#A78BFA");
    let acc_indigo = jstr(p, "accentIndigo", &acc_sky);
    let acc_cyan = jstr(p, "accentCyan", "#22D3EE");
    let acc_emerald = jstr(p, "accentEmerald", "#34D399");
    let acc_amber = jstr(p, "accentAmber", "#FBBF24");
    let acc_rose = jstr(p, "accentRose", "#FB7185");
    let bg_pill = jstr(p, "bgPill", "#141D2D");
    let bg_hover = jstr(p, "bgHover", "#1E2B43");
    let border_dim = jstr(p, "borderDim", "#1E293B");
    let text_muted = jstr(p, "textMuted", "#94A3B8");

    KittyPalette {
        bg: bg.clone(),
        fg: fg.clone(),
        cursor: acc_violet.clone(),
        sel_bg: bg_hover.clone(),
        sel_fg: fg.clone(),
        colors: vec![
            bg_pill.clone(),
            acc_rose.clone(),
            acc_emerald.clone(),
            acc_amber.clone(),
            acc_sky.clone(),
            acc_violet.clone(),
            acc_cyan.clone(),
            text_muted.clone(),
            border_dim.clone(),
            acc_rose.clone(),
            acc_emerald.clone(),
            acc_amber.clone(),
            acc_sky.clone(),
            acc_violet.clone(),
            acc_cyan.clone(),
            fg.clone(),
        ],
        starship: [
            ("255", acc_violet.clone()),
            ("254", acc_indigo.clone()),
            ("253", acc_sky),
            ("252", bg_hover.clone()),
            ("251", acc_cyan),
            ("250", acc_emerald),
            ("249", acc_rose.clone()),
            ("248", bg_pill),
            ("232", bg.clone()),
            ("233", fg),
            ("234", border_dim),
            ("235", bg_hover),
            ("236", acc_violet.clone()),
            ("237", acc_indigo),
            ("238", acc_rose.clone()),
            ("239", acc_rose.clone()),
            ("240", bg),
            ("243", acc_violet),
            ("244", acc_rose),
            ("245", text_muted),
        ],
    }
}

fn resolve_kitty_palette(theme_key: &str) -> KittyPalette {
    let dir = state_dir();
    if matches!(theme_key, "temp_wallpaper" | "from_wp") {
        let temp_file = dir.join("temp-wallpaper-theme.json");
        if let Ok(raw) = fs::read_to_string(&temp_file) {
            if let Ok(val) = serde_json::from_str::<Value>(&raw) {
                let temp_obj = val.get("theme").unwrap_or(&val);
                if temp_obj.is_object() {
                    return palette_to_kitty(temp_obj);
                }
            }
        }
    }

    if let Some(built) = built_in_kitty(theme_key) {
        return built;
    }

    let custom_file = dir.join("antigravity-custom-themes.json");
    if let Ok(raw) = fs::read_to_string(&custom_file) {
        if let Ok(val) = serde_json::from_str::<Value>(&raw) {
            if let Some(custom) = val.get("themes").and_then(|t| t.get(theme_key)) {
                return palette_to_kitty(custom);
            }
        }
    }

    built_in_kitty("deepspace").expect("deepspace palette must exist")
}

pub(crate) fn generate_conf(theme_key: &str) -> String {
    let t = resolve_kitty_palette(theme_key);
    let mut lines = Vec::with_capacity(48);
    lines.push(format!(
        "# Generated by Antigravity Quickshell - Theme: {}",
        theme_key
    ));
    lines.push(format!("background            {}", t.bg));
    lines.push(format!("foreground            {}", t.fg));
    lines.push(format!("cursor                {}", t.cursor));
    lines.push(format!("selection_background  {}", t.sel_bg));
    lines.push(format!("selection_foreground  {}", t.sel_fg));
    lines.push(String::new());
    for (i, c) in t.colors.iter().enumerate() {
        let key = format!("color{}", i);
        lines.push(format!("{:<22} {}", key, c));
    }
    lines.push(String::new());
    lines.push("# Starship prompt colors".to_string());
    for (k, v) in &t.starship {
        let key = format!("color{}", k);
        lines.push(format!("{:<22} {}", key, v));
    }
    lines.push(String::new());
    lines.join("\n")
}

fn signal_kitty_reload() {
    let self_pid = std::process::id();
    let Ok(entries) = fs::read_dir("/proc") else {
        return;
    };
    for entry in entries.flatten() {
        let Ok(name) = entry.file_name().into_string() else {
            continue;
        };
        let Ok(pid) = name.parse::<u32>() else {
            continue;
        };
        if pid == self_pid {
            continue;
        }
        if let Ok(comm) = fs::read_to_string(entry.path().join("comm")) {
            if comm.trim() == "kitty" {
                unsafe {
                    libc::kill(pid as libc::pid_t, libc::SIGUSR1);
                }
            }
        }
    }
}

pub fn apply_kitty(theme_key: &str) {
    let term_dir = state_dir().join("generated/terminal");
    let _ = fs::create_dir_all(&term_dir);
    let dest = term_dir.join("kitty-theme.conf");
    let tmp = term_dir.join("kitty-theme.conf.tmp");

    let content = generate_conf(theme_key);
    if fs::write(&tmp, &content).is_ok() {
        let _ = fs::rename(&tmp, &dest);
    } else {
        let _ = fs::write(&dest, &content);
    }

    signal_kitty_reload();
}

pub fn run(args: &[String]) {
    let theme_key = args.first().map(|s| s.as_str()).unwrap_or("deepspace");
    apply_kitty(theme_key);
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn gruvbox_conf_contains_expected_colors_and_starship() {
        let conf = generate_conf("gruvbox");
        assert!(conf.contains("# Generated by Antigravity Quickshell - Theme: gruvbox"));
        assert!(conf.contains("background            #282828"));
        assert!(conf.contains("foreground            #EBDBB2"));
        assert!(conf.contains("color0                 #282828"));
        assert!(conf.contains("color15                #EBDBB2"));
        assert!(conf.contains("# Starship prompt colors"));
        assert!(conf.contains("color255               #FABD2F"));
        assert!(conf.contains("color245               #A89984"));
    }

    #[test]
    fn palette_to_kitty_maps_custom_theme_fields() {
        let custom = json!({
            "bgBase": "#0A0C10",
            "textPrimary": "#F1F5F9",
            "accentViolet": "#C084FC",
            "accentSky": "#38BDF8",
            "accentIndigo": "#818CF8",
            "accentCyan": "#22D3EE",
            "accentEmerald": "#34D399",
            "accentAmber": "#FBBF24",
            "accentRose": "#FB7185",
            "bgPill": "#111827",
            "bgHover": "#1F2937",
            "borderDim": "#374151",
            "textMuted": "#9CA3AF"
        });
        let p = palette_to_kitty(&custom);
        assert_eq!(p.bg, "#0A0C10");
        assert_eq!(p.cursor, "#C084FC");
        assert_eq!(p.colors.len(), 16);
        assert_eq!(p.colors[0], "#111827");
        assert_eq!(p.colors[7], "#9CA3AF");
        assert_eq!(p.starship[0], ("255", "#C084FC".to_string()));
        assert_eq!(p.starship[1], ("254", "#818CF8".to_string()));
    }
}
