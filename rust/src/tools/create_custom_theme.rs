//! Native Custom Theme Creator (`bin/create_custom_theme`)
//! Generates a harmonized dark palette JSON object from `--name`, `--primary`, `--secondary`,
//! `--base`, and `--wallpaper`, optionally persisting and applying it natively.

use super::apply_kitty_theme::apply_kitty;
use super::apply_system_theme;
use super::extract_wallpaper_theme::{
    build_tonal_theme_json, gtk_theme_for_hue, hex_to_hsl, hsl_to_hex, save_custom_theme,
    update_theme_state,
};
use regex::Regex;
use serde_json::Value;
use std::process::{Command, Stdio};

pub fn build_custom_theme(
    name: &str,
    primary_hex: &str,
    secondary_hex: Option<&str>,
    base_hex: &str,
    wallpaper: &str,
) -> Value {
    let trimmed = name.trim();
    let final_name = if trimmed.is_empty() {
        "Custom Theme"
    } else {
        trimmed
    };

    let (pri_h, pri_s, _pri_l) = hex_to_hsl(primary_hex);
    let (sec_h, sec_s) = match secondary_hex {
        Some(s) if !s.trim().is_empty() => {
            let (h, sat, _) = hex_to_hsl(s);
            (h, sat)
        }
        _ => ((pri_h + 0.15) % 1.0, 0.75),
    };

    let (base_h, raw_base_s, _) = hex_to_hsl(base_hex);
    let base_s = raw_base_s.clamp(0.06, 0.32);

    let acc_sky = hsl_to_hex(pri_h, pri_s.max(0.70), 0.65);
    let acc_violet = hsl_to_hex(sec_h, sec_s.max(0.65), 0.68);
    let acc_cyan = hsl_to_hex((pri_h + 0.10) % 1.0, 0.80, 0.62);
    let acc_indigo = hsl_to_hex((sec_h + 0.05) % 1.0, 0.75, 0.65);
    let acc_emerald = hsl_to_hex(0.35, 0.75, 0.62);
    let acc_amber = hsl_to_hex(0.12, 0.88, 0.60);
    let acc_rose = hsl_to_hex(0.97, 0.85, 0.66);

    let gtk_theme = gtk_theme_for_hue(pri_h);

    let slug_re = Regex::new(r"[^a-zA-Z0-9]+").unwrap();
    let clean_id = format!(
        "custom_{}",
        slug_re
            .replace_all(&final_name.to_lowercase(), "_")
            .trim_matches('_')
    );

    build_tonal_theme_json(
        &clean_id,
        final_name,
        wallpaper,
        false,
        base_h,
        base_s,
        gtk_theme,
        &acc_sky,
        &acc_violet,
        &acc_cyan,
        &acc_indigo,
        &acc_emerald,
        &acc_amber,
        &acc_rose,
        "#F8FAFC",
        "#CBD5E1",
        "#94A3B8",
        "#FFFFFF",
    )
}

pub fn run(args: &[String]) {
    let mut name = "Custom Theme".to_string();
    let mut primary = "#38BDF8".to_string();
    let mut secondary = Some("#A78BFA".to_string());
    let mut base = "#090D14".to_string();
    let mut wallpaper = String::new();
    let mut apply_now = false;
    let mut no_save = false;

    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "--name" if i + 1 < args.len() => {
                name = args[i + 1].clone();
                i += 1;
            }
            "--primary" if i + 1 < args.len() => {
                primary = args[i + 1].clone();
                i += 1;
            }
            "--secondary" if i + 1 < args.len() => {
                secondary = Some(args[i + 1].clone());
                i += 1;
            }
            "--base" if i + 1 < args.len() => {
                base = args[i + 1].clone();
                i += 1;
            }
            "--wallpaper" if i + 1 < args.len() => {
                wallpaper = args[i + 1].clone();
                i += 1;
            }
            "--apply" => apply_now = true,
            "--no-save" => no_save = true,
            _ => {}
        }
        i += 1;
    }

    let theme_obj = build_custom_theme(&name, &primary, secondary.as_deref(), &base, &wallpaper);

    if !no_save {
        save_custom_theme(&theme_obj);
    }

    if apply_now {
        if let Some(id) = theme_obj
            .get("id")
            .and_then(|v| v.as_str())
            .map(|s| s.to_string())
        {
            update_theme_state(&id);
            apply_kitty(&id);
            apply_system_theme::run_mode(std::slice::from_ref(&id), "all");
            let _ = Command::new("qs")
                .args(["-c", "antigravity", "ipc", "call", "theme", "set", &id])
                .stdout(Stdio::null())
                .stderr(Stdio::null())
                .status();
        }
    }

    if let Ok(out) = serde_json::to_string(&theme_obj) {
        println!("{}", out);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn build_custom_theme_generates_expected_id_and_scale() {
        let obj = build_custom_theme(
            "Solar Flare!!",
            "#FF8800",
            Some("#FF0066"),
            "#120A05",
            "/tmp/wp.png",
        );
        assert_eq!(obj["id"], "custom_solar_flare");
        assert_eq!(obj["name"], "Solar Flare!!");
        assert_eq!(obj["isCustom"], true);
        assert_eq!(obj["isWallpaperTheme"], false);
        assert_eq!(obj["wallpaper"], "/tmp/wp.png");
        assert_eq!(obj["gtkTheme"], "Obsidian-flow-yellow-dark");
        assert_eq!(obj["borderGlow"], format!("#40{}", obj["accentSky"].as_str().unwrap().trim_start_matches('#')));
    }
}
