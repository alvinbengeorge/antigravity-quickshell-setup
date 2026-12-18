//! Native Display Layout Persister (`bin/save_display_layout`)
//! Replaces `scripts/save_display_layout.py` so Quickshell has zero Python runtime calls.

use serde::Deserialize;
use std::env;
use std::fs;
use std::path::PathBuf;

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
struct MonitorInput {
    name: String,
    #[serde(default)]
    mode: Option<String>,
    #[serde(default)]
    x: f64,
    #[serde(default)]
    y: f64,
    #[serde(default = "default_scale")]
    scale: f64,
    #[serde(default)]
    transform: i32,
    #[serde(default)]
    disabled: bool,
    #[serde(default)]
    mirror_of: Option<String>,
}

fn default_scale() -> f64 {
    1.0
}

fn format_scale(s: f64) -> String {
    if (s - s.round()).abs() < 0.001 {
        format!("{}", s.round() as i64)
    } else {
        let formatted = format!("{:.2}", s);
        formatted.trim_end_matches('0').trim_end_matches('.').to_string()
    }
}

fn format_lua_monitors(monitors: &[MonitorInput]) -> String {
    let mut lines = vec![
        "------------------".to_string(),
        "---- MONITORS ----".to_string(),
        "------------------".to_string(),
    ];

    for m in monitors {
        let mode = m.mode.as_deref().filter(|s| !s.is_empty()).unwrap_or("preferred");
        let x = m.x.round() as i64;
        let y = m.y.round() as i64;
        let scale_str = format_scale(if m.scale > 0.0 { m.scale } else { 1.0 });
        let mirror = m.mirror_of.as_deref().unwrap_or("none");

        if m.disabled {
            lines.push(format!("-- {} (disabled)", m.name));
            lines.push("hl.monitor({".to_string());
            lines.push(format!("    output   = \"{}\",", m.name));
            lines.push("    disabled = true,".to_string());
            lines.push("})".to_string());
            lines.push(String::new());
            continue;
        }

        lines.push(format!("-- {} ({} @ {}x{}):", m.name, mode, x, y));
        lines.push("hl.monitor({".to_string());
        lines.push(format!("    output   = \"{}\",", m.name));
        lines.push(format!("    mode     = \"{}\",", mode));
        lines.push(format!("    position = \"{}x{}\",", x, y));
        lines.push(format!("    scale    = {},", scale_str));
        if m.transform != 0 {
            lines.push(format!("    transform = {},", m.transform));
        }
        if !mirror.is_empty() && mirror != "none" && mirror != m.name {
            lines.push(format!("    mirror   = \"{}\",", mirror));
        }
        lines.push("})".to_string());
        lines.push(String::new());
    }

    lines.extend([
        "-- Fallback for any newly connected display:".to_string(),
        "hl.monitor({".to_string(),
        "    output   = \"\",".to_string(),
        "    mode     = \"preferred\",".to_string(),
        "    position = \"auto\",".to_string(),
        "    scale    = 1,".to_string(),
        "})".to_string(),
    ]);

    lines.join("\n")
}

fn format_conf_monitors(monitors: &[MonitorInput]) -> String {
    let mut lines = vec!["# Monitor Configuration (Managed by Antigravity Display Studio)".to_string()];

    for m in monitors {
        if m.disabled {
            lines.push(format!("monitor = {}, disable", m.name));
            continue;
        }
        let mode = m.mode.as_deref().filter(|s| !s.is_empty()).unwrap_or("preferred");
        let x = m.x.round() as i64;
        let y = m.y.round() as i64;
        let scale_str = format_scale(if m.scale > 0.0 { m.scale } else { 1.0 });
        let mirror = m.mirror_of.as_deref().unwrap_or("none");

        let mut parts = vec![
            m.name.clone(),
            mode.to_string(),
            format!("{}x{}", x, y),
            scale_str,
        ];
        if m.transform != 0 {
            parts.push("transform".to_string());
            parts.push(m.transform.to_string());
        }
        if !mirror.is_empty() && mirror != "none" && mirror != m.name {
            parts.push("mirror".to_string());
            parts.push(mirror.to_string());
        }
        lines.push(format!("monitor = {}", parts.join(", ")));
    }

    lines.push("monitor = , preferred, auto, 1".to_string());
    lines.join("\n")
}

fn update_lua_file(path: &PathBuf, block: &str) {
    let Ok(text) = fs::read_to_string(path) else {
        return;
    };
    let start_marker = "------------------\n---- MONITORS ----\n------------------";
    let Some(start) = text.find(start_marker) else {
        return;
    };
    let after_start = &text[start + start_marker.len()..];
    let end_rel = after_start
        .find("\n-------------------------")
        .or_else(|| after_start.find("\n---- WORKSPACE RULES ----"));
    let Some(end_rel) = end_rel else {
        return;
    };
    let end = start + start_marker.len() + end_rel;
    let new_text = format!("{}{}\n{}", &text[..start], block, &text[end..]);
    let _ = fs::write(path, new_text);
}

fn update_conf_file(path: &PathBuf, block: &str) {
    let Ok(text) = fs::read_to_string(path) else {
        return;
    };
    let Some(start) = text.find("# Monitor Configuration") else {
        return;
    };
    let after_start = &text[start..];
    let end_rel = after_start
        .find("\n# Workspace")
        .or_else(|| after_start.find("\nworkspace"));
    let Some(end_rel) = end_rel else {
        return;
    };
    let end = start + end_rel;
    let new_text = format!("{}{}\n{}", &text[..start], block, &text[end..]);
    let _ = fs::write(path, new_text);
}

pub fn run(args: &[String]) {
    let Some(payload) = args.first() else {
        eprintln!("Usage: save_display_layout <json_payload>");
        std::process::exit(1);
    };

    let monitors: Vec<MonitorInput> = match serde_json::from_str(payload) {
        Ok(v) => v,
        Err(e) => {
            eprintln!("Invalid monitor JSON payload: {}", e);
            std::process::exit(1);
        }
    };

    let home = env::var("HOME").unwrap_or_else(|_| "/home/alvin".to_string());
    let live_hypr = PathBuf::from(&home).join(".config/hypr");
    let repo_hypr = PathBuf::from(&home).join("Desktop/personal/custom_quickshell/hypr");

    let lua_block = format_lua_monitors(&monitors);
    let conf_block = format_conf_monitors(&monitors);

    for base in [&live_hypr, &repo_hypr] {
        update_lua_file(&base.join("hyprland.lua"), &lua_block);
        update_conf_file(&base.join("hyprland.conf"), &conf_block);
    }

    println!("Saved monitor layout");
}
