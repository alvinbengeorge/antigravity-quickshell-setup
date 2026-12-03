//! Native Wallpaper Theme Extractor (`bin/extract_wallpaper_theme`)
//! Extracts a cohesive dark palette from a wallpaper image using Median Cut quantization
//! (32 buckets) via the `image` crate and shares HLS/tonal theme helpers.

use super::apply_kitty_theme::{apply_kitty, home_dir, state_dir};
use super::apply_system_theme;
use regex::Regex;
use serde_json::{json, Value};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

pub(crate) fn to_hex(r: f64, g: f64, b: f64) -> String {
    let ri = r.clamp(0.0, 255.0) as u8;
    let gi = g.clamp(0.0, 255.0) as u8;
    let bi = b.clamp(0.0, 255.0) as u8;
    format!("#{:02X}{:02X}{:02X}", ri, gi, bi)
}

/// Exact port of Python `colorsys.rgb_to_hls(r, g, b)` returning `(h, l, s)` in `[0.0, 1.0]`.
pub(crate) fn rgb_to_hls(r: u8, g: u8, b: u8) -> (f64, f64, f64) {
    let rf = r as f64 / 255.0;
    let gf = g as f64 / 255.0;
    let bf = b as f64 / 255.0;
    let maxc = rf.max(gf).max(bf);
    let minc = rf.min(gf).min(bf);
    let sumc = maxc + minc;
    let l = sumc / 2.0;
    if (maxc - minc).abs() < f64::EPSILON {
        return (0.0, l, 0.0);
    }
    let rangec = maxc - minc;
    let s = if l <= 0.5 {
        rangec / sumc
    } else {
        rangec / (2.0 - maxc - minc)
    };
    let rc = (maxc - rf) / rangec;
    let gc = (maxc - gf) / rangec;
    let bc = (maxc - bf) / rangec;
    let h = if (rf - maxc).abs() < f64::EPSILON {
        bc - gc
    } else if (gf - maxc).abs() < f64::EPSILON {
        2.0 + rc - bc
    } else {
        4.0 + gc - rc
    };
    let h = (h / 6.0).rem_euclid(1.0);
    (h, l, s)
}

fn hls_v(m1: f64, m2: f64, hue: f64) -> f64 {
    let hue = hue.rem_euclid(1.0);
    if hue < 1.0 / 6.0 {
        m1 + (m2 - m1) * hue * 6.0
    } else if hue < 0.5 {
        m2
    } else if hue < 2.0 / 3.0 {
        m1 + (m2 - m1) * (2.0 / 3.0 - hue) * 6.0
    } else {
        m1
    }
}

/// Exact port of Python `colorsys.hls_to_rgb(h, l, s)` producing hex `#RRGGBB`.
pub(crate) fn hsl_to_hex(h: f64, s: f64, l: f64) -> String {
    let h = h.rem_euclid(1.0);
    let l = l.clamp(0.0, 1.0);
    let s = s.clamp(0.0, 1.0);
    let (r, g, b) = if s == 0.0 {
        (l, l, l)
    } else {
        let m2 = if l <= 0.5 {
            l * (1.0 + s)
        } else {
            l + s - (l * s)
        };
        let m1 = 2.0 * l - m2;
        (
            hls_v(m1, m2, h + 1.0 / 3.0),
            hls_v(m1, m2, h),
            hls_v(m1, m2, h - 1.0 / 3.0),
        )
    };
    to_hex(r * 255.0, g * 255.0, b * 255.0)
}

/// Parses `#RRGGBB` into `(h, s, l)`.
pub(crate) fn hex_to_hsl(hex_str: &str) -> (f64, f64, f64) {
    let cleaned = hex_str.trim().trim_start_matches('#');
    if cleaned.len() == 6 {
        if let (Ok(r), Ok(g), Ok(b)) = (
            u8::from_str_radix(&cleaned[0..2], 16),
            u8::from_str_radix(&cleaned[2..4], 16),
            u8::from_str_radix(&cleaned[4..6], 16),
        ) {
            let (h, l, s) = rgb_to_hls(r, g, b);
            return (h, s, l);
        }
    }
    (0.6, 0.7, 0.5)
}

pub(crate) fn gtk_theme_for_hue(primary_h: f64) -> &'static str {
    if (0.50..=0.66).contains(&primary_h) {
        "Obsidian-flow-blue-dark"
    } else if (0.67..=0.85).contains(&primary_h) {
        "Obsidian-flow-purple-dark"
    } else if primary_h >= 0.90 || primary_h <= 0.06 {
        "Obsidian-flow-red-dark"
    } else if (0.07..=0.20).contains(&primary_h) {
        "Obsidian-flow-yellow-dark"
    } else if (0.21..=0.45).contains(&primary_h) {
        "Obsidian-flow-green-dark"
    } else {
        "Obsidian-flow-blue-dark"
    }
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn build_tonal_theme_json(
    id: &str,
    name: &str,
    wallpaper: &str,
    is_wallpaper_theme: bool,
    base_h: f64,
    base_s: f64,
    gtk_theme: &str,
    acc_sky: &str,
    acc_violet: &str,
    acc_cyan: &str,
    acc_indigo: &str,
    acc_emerald: &str,
    acc_amber: &str,
    acc_rose: &str,
    text_primary: &str,
    text_secondary: &str,
    text_muted: &str,
    text_on_accent: &str,
) -> Value {
    let bg_base = hsl_to_hex(base_h, base_s, 0.05);
    let bg_surface = hsl_to_hex(base_h, base_s, 0.08);
    let bg_surface_glass = format!("#F2{}", bg_surface.trim_start_matches('#'));
    let bg_modal = hsl_to_hex(base_h, base_s, 0.11);
    let bg_card = hsl_to_hex(base_h, base_s, 0.14);
    let bg_pill = hsl_to_hex(base_h, base_s, 0.16);
    let bg_hover = hsl_to_hex(base_h, base_s, 0.22);
    let bg_active = hsl_to_hex(base_h, base_s, 0.28);
    let border_dim = hsl_to_hex(base_h, base_s, 0.18);
    let border_glow = format!("#40{}", acc_sky.trim_start_matches('#'));

    json!({
        "id": id,
        "name": name,
        "wallpaper": wallpaper,
        "isCustom": true,
        "isWallpaperTheme": is_wallpaper_theme,
        "gtkTheme": gtk_theme,
        "bgBase": bg_base,
        "bgSurface": bg_surface,
        "bgSurfaceGlass": bg_surface_glass,
        "bgModal": bg_modal,
        "bgCard": bg_card,
        "bgPill": bg_pill,
        "bgHover": bg_hover,
        "bgActive": bg_active,
        "borderDim": border_dim,
        "borderGlow": border_glow,
        "borderActive": acc_sky,
        "accentViolet": acc_violet,
        "accentIndigo": acc_indigo,
        "accentCyan": acc_cyan,
        "accentSky": acc_sky,
        "accentEmerald": acc_emerald,
        "accentAmber": acc_amber,
        "accentRose": acc_rose,
        "textPrimary": text_primary,
        "textSecondary": text_secondary,
        "textMuted": text_muted,
        "textOnAccent": text_on_accent,
    })
}

pub(crate) fn save_custom_theme(theme_obj: &Value) {
    let dir = state_dir();
    let _ = fs::create_dir_all(&dir);
    let custom_file = dir.join("antigravity-custom-themes.json");

    let mut custom_themes = serde_json::Map::new();
    if let Ok(raw) = fs::read_to_string(&custom_file) {
        if let Ok(val) = serde_json::from_str::<Value>(&raw) {
            if let Some(obj) = val.get("themes").and_then(|v| v.as_object()) {
                custom_themes = obj.clone();
            }
        }
    }

    if let Some(id) = theme_obj.get("id").and_then(|v| v.as_str()) {
        custom_themes.insert(id.to_string(), theme_obj.clone());
    }

    if let Ok(out) = serde_json::to_string_pretty(&json!({ "themes": custom_themes })) {
        let tmp = dir.join("antigravity-custom-themes.json.tmp");
        if fs::write(&tmp, &out).is_ok() {
            let _ = fs::rename(&tmp, &custom_file);
        } else {
            let _ = fs::write(&custom_file, &out);
        }
    }
}

pub(crate) fn save_temp_theme(theme_obj: &Value) {
    let dir = state_dir();
    let _ = fs::create_dir_all(&dir);
    let dest = dir.join("temp-wallpaper-theme.json");
    if let Ok(out) = serde_json::to_string_pretty(&json!({ "theme": theme_obj })) {
        let _ = fs::write(dest, out);
    }
}

pub(crate) fn update_theme_state(theme_id: &str) {
    let dir = state_dir();
    let _ = fs::create_dir_all(&dir);
    let dest = dir.join("antigravity-theme.json");
    if let Ok(out) = serde_json::to_string_pretty(&json!({ "currentTheme": theme_id })) {
        let _ = fs::write(dest, out);
    }
}

fn expand_home(rel: &str) -> PathBuf {
    PathBuf::from(home_dir()).join(rel)
}

fn get_current_wallpaper_path() -> Option<String> {
    let dir = state_dir();
    let wp_state = dir.join("antigravity-wallpaper.json");
    if let Ok(raw) = fs::read_to_string(&wp_state) {
        if let Ok(val) = serde_json::from_str::<Value>(&raw) {
            if let Some(manual) = val.get("manualWallpaper").and_then(|v| v.as_str()) {
                if !manual.is_empty() && Path::new(manual).exists() {
                    return Some(manual.to_string());
                }
            }
        }
    }

    let theme_state = dir.join("antigravity-theme.json");
    if let Ok(raw) = fs::read_to_string(&theme_state) {
        if let Ok(val) = serde_json::from_str::<Value>(&raw) {
            let cur = val
                .get("currentTheme")
                .and_then(|v| v.as_str())
                .unwrap_or("deepspace");
            let candidate = match cur {
                "deepspace" => Some(expand_home("Pictures/Wallpapers/fedora-neon-blue-black.jpg")),
                "catppuccin" => Some(expand_home("Pictures/Wallpapers/wallhaven-rqyoo1.png")),
                "tokyonight" => Some(expand_home("Pictures/Wallpapers/fedora-neon.jpg")),
                "nord" => Some(expand_home("Pictures/Wallpapers/wallhaven-nrd9oj.jpg")),
                "cyberpunk" => Some(expand_home("Pictures/Wallpapers/wallhaven-95kpwx.jpg")),
                "gruvbox" => Some(expand_home("Pictures/Wallpapers/wallhaven-48wlq2.jpg")),
                _ => None,
            };
            if let Some(p) = candidate {
                if p.exists() {
                    return Some(p.to_string_lossy().to_string());
                }
            }
        }
    }

    let wp_dir = expand_home("Pictures/Wallpapers");
    if let Ok(entries) = fs::read_dir(&wp_dir) {
        let mut files: Vec<PathBuf> = entries
            .filter_map(|e| e.ok().map(|e| e.path()))
            .filter(|p| {
                p.extension()
                    .and_then(|ext| ext.to_str())
                    .map(|ext| {
                        matches!(
                            ext.to_ascii_lowercase().as_str(),
                            "jpg" | "jpeg" | "png" | "webp"
                        )
                    })
                    .unwrap_or(false)
            })
            .collect();
        files.sort();
        if let Some(first) = files.first() {
            return Some(first.to_string_lossy().to_string());
        }
    }

    None
}

#[derive(Clone, Debug)]
struct ColorStat {
    h: f64,
    s: f64,
    l: f64,
    count: usize,
}

/// Splits RGB pixels into up to `max_colors` buckets using Median Cut.
fn median_cut_palette(mut pixels: Vec<[u8; 3]>, max_colors: usize) -> Vec<ColorStat> {
    if pixels.is_empty() {
        return Vec::new();
    }

    let mut buckets: Vec<Vec<[u8; 3]>> = vec![std::mem::take(&mut pixels)];

    while buckets.len() < max_colors {
        let mut best_idx: Option<usize> = None;
        let mut best_range: u8 = 0;
        let mut best_channel: usize = 0;

        for (idx, bucket) in buckets.iter().enumerate() {
            if bucket.len() < 2 {
                continue;
            }
            let (mut r_min, mut r_max) = (255u8, 0u8);
            let (mut g_min, mut g_max) = (255u8, 0u8);
            let (mut b_min, mut b_max) = (255u8, 0u8);
            for p in bucket {
                r_min = r_min.min(p[0]);
                r_max = r_max.max(p[0]);
                g_min = g_min.min(p[1]);
                g_max = g_max.max(p[1]);
                b_min = b_min.min(p[2]);
                b_max = b_max.max(p[2]);
            }
            let rr = r_max - r_min;
            let gr = g_max - g_min;
            let br = b_max - b_min;
            let (ch, range) = if rr >= gr && rr >= br {
                (0, rr)
            } else if gr >= br {
                (1, gr)
            } else {
                (2, br)
            };
            if range > best_range {
                best_range = range;
                best_channel = ch;
                best_idx = Some(idx);
            }
        }

        let Some(split_idx) = best_idx else {
            break;
        };
        if best_range == 0 {
            break;
        }

        let mut bucket = buckets.swap_remove(split_idx);
        bucket.sort_unstable_by_key(|p| p[best_channel]);
        let mid = bucket.len() / 2;
        let right = bucket.split_off(mid);
        buckets.push(bucket);
        buckets.push(right);
    }

    buckets
        .into_iter()
        .filter(|b| !b.is_empty())
        .map(|bucket| {
            let count = bucket.len();
            let (mut sr, mut sg, mut sb) = (0u64, 0u64, 0u64);
            for p in &bucket {
                sr += p[0] as u64;
                sg += p[1] as u64;
                sb += p[2] as u64;
            }
            let r = (sr / count as u64) as u8;
            let g = (sg / count as u64) as u8;
            let b = (sb / count as u64) as u8;
            let (h, l, s) = rgb_to_hls(r, g, b);
            ColorStat { h, s, l, count }
        })
        .collect()
}

fn title_case_words(input: &str) -> String {
    input
        .split_whitespace()
        .map(|w| {
            let mut chars = w.chars();
            match chars.next() {
                None => String::new(),
                Some(first) => {
                    first.to_uppercase().collect::<String>() + &chars.as_str().to_lowercase()
                }
            }
        })
        .collect::<Vec<_>>()
        .join(" ")
}

fn hue_dist(h1: f64, h2: f64) -> f64 {
    let diff = (h1 - h2).abs();
    diff.min(1.0 - diff)
}

fn wall_tone(h: f64, raw_s: f64, l: f64, sat_scale: f64) -> String {
    let sat = if raw_s < 0.08 {
        raw_s.clamp(0.0, 0.08)
    } else {
        (raw_s * sat_scale).clamp(0.14, 0.72)
    };
    hsl_to_hex(h, sat, l)
}

fn extract_palette_from_stats(
    color_stats: &[ColorStat],
    image_path: &str,
    theme_name: Option<&str>,
) -> Value {
    let total_pixels = color_stats.iter().map(|c| c.count).sum::<usize>().max(1);

    let mut dark_tones: Vec<&ColorStat> = color_stats.iter().filter(|c| c.l < 0.28).collect();
    if dark_tones.is_empty() {
        let mut by_l: Vec<&ColorStat> = color_stats.iter().collect();
        by_l.sort_by(|a, b| a.l.total_cmp(&b.l));
        dark_tones = by_l.into_iter().take(4).collect();
    }
    dark_tones.sort_by(|a, b| b.count.cmp(&a.count));

    let base = dark_tones.first().copied().unwrap_or(&ColorStat {
        h: 0.6,
        s: 0.2,
        l: 0.08,
        count: 1,
    });
    let base_h = base.h;
    let base_s = if base.s < 0.05 {
        base.s
    } else {
        base.s.clamp(0.08, 0.28)
    };

    // Only keep clusters with real perceptible chroma (ignore near-neutral cloud whites/greys
    // and sub-0.5% JPEG fringe clusters so pale grey clouds never get boosted into fake purple/pink).
    let min_count = (total_pixels / 200).max(1);
    let mut accents_cand: Vec<&ColorStat> = color_stats
        .iter()
        .filter(|c| c.s >= 0.16 && c.l > 0.10 && c.l < 0.88 && c.count >= min_count)
        .collect();
    if accents_cand.is_empty() {
        accents_cand = color_stats
            .iter()
            .filter(|c| c.s >= 0.08 && c.l > 0.08 && c.l < 0.92 && c.count >= min_count)
            .collect();
    }
    if accents_cand.is_empty() {
        let mut by_count: Vec<&ColorStat> = color_stats.iter().collect();
        by_count.sort_by(|a, b| b.count.cmp(&a.count));
        accents_cand = by_count.into_iter().take(6).collect();
    }

    // Score by both pixel coverage and saturation (dominant wallpaper colors win).
    accents_cand.sort_by(|a, b| {
        let frac_a = (a.count as f64) / (total_pixels as f64);
        let frac_b = (b.count as f64) / (total_pixels as f64);
        let sa = frac_a.powf(0.55) * (0.20 + a.s) * (1.0 - (a.l - 0.52).abs() * 0.55);
        let sb = frac_b.powf(0.55) * (0.20 + b.s) * (1.0 - (b.l - 0.52).abs() * 0.55);
        sb.total_cmp(&sa)
    });

    // Collect genuinely distinct hue families that actually hold >=1% of pixels (or are primary).
    let mut distinct_accents: Vec<&ColorStat> = Vec::new();
    for &c in &accents_cand {
        if distinct_accents.is_empty() {
            distinct_accents.push(c);
            continue;
        }
        let neighborhood_count: usize = accents_cand
            .iter()
            .filter(|x| hue_dist(x.h, c.h) < 0.06)
            .map(|x| x.count)
            .sum();
        let significant = neighborhood_count * 100 >= total_pixels * 2 && c.s >= 0.18;
        let too_close = distinct_accents
            .iter()
            .any(|a| hue_dist(c.h, a.h) < 0.09);
        if significant && !too_close {
            distinct_accents.push(c);
        }
    }

    let primary = distinct_accents.first().copied().unwrap_or(base);
    let primary_h = primary.h;
    let primary_s = primary.s;

    // Secondary tonal cluster (subtle hue/value shift inside the image if monochrome/single-hue)
    let secondary_tonal = accents_cand
        .iter()
        .copied()
        .find(|c| hue_dist(c.h, primary_h) >= 0.025 || (c.l - primary.l).abs() >= 0.10)
        .unwrap_or(base);

    // Brightest soft highlight / cloud tone present in image
    let mut highlight_pool: Vec<&ColorStat> = color_stats
        .iter()
        .filter(|c| c.l >= 0.65 && c.count >= min_count)
        .collect();
    highlight_pool.sort_by(|a, b| b.count.cmp(&a.count));
    let highlight = highlight_pool.first().copied();

    // Primary accent = wallpaper's true dominant accent hue & natural saturation
    let acc_sky = wall_tone(primary_h, primary_s, 0.62, 1.05);
    let acc_indigo = wall_tone(
        base_h,
        primary_s.max(base_s),
        0.54,
        0.92,
    );

    // Secondary & tertiary accents: ONLY use another hue if genuinely present in the wallpaper;
    // otherwise stay strictly within the wallpaper's extracted hue(s) using lighter/muted tonal steps.
    let acc_violet = if let Some(sec) = distinct_accents.get(1) {
        wall_tone(sec.h, sec.s, 0.65, 1.0)
    } else {
        wall_tone(secondary_tonal.h, secondary_tonal.s, 0.68, 0.90)
    };

    let acc_cyan = if let Some(third) = distinct_accents.get(2) {
        wall_tone(third.h, third.s, 0.64, 1.0)
    } else {
        wall_tone(primary_h, primary_s, 0.74, 0.85)
    };

    // Semantic accents: ONLY pick green / amber / rose if that hue actually exists in `distinct_accents`.
    // Otherwise constrain ALL semantic accents to the wallpaper's own extracted tonal family!
    let mut acc_emerald = wall_tone(primary_h, primary_s, 0.68, 0.80);
    let mut acc_amber = match highlight {
        Some(hl) if hl.s >= 0.16 => hsl_to_hex(hl.h, hl.s.min(0.24), 0.79),
        _ => hsl_to_hex(base_h, (base_s * 0.35).min(0.10), 0.79),
    };
    let mut acc_rose = wall_tone(base_h, primary_s.max(base_s), 0.50, 0.95);

    for c in &distinct_accents {
        let ch = c.h;
        if (0.24..=0.45).contains(&ch) {
            acc_emerald = wall_tone(ch, c.s, 0.62, 1.0);
        } else if (0.07..=0.20).contains(&ch) {
            acc_amber = wall_tone(ch, c.s, 0.62, 1.0);
        } else if ch >= 0.92 || ch <= 0.05 {
            acc_rose = wall_tone(ch, c.s, 0.64, 1.0);
        }
    }

    let text_sat = if base_s < 0.05 { 0.0 } else { (base_s * 0.45).min(0.14) };
    let text_primary = hsl_to_hex(base_h, text_sat, 0.95);
    let text_secondary = hsl_to_hex(base_h, text_sat.min(0.12), 0.80);
    let text_muted = hsl_to_hex(base_h, text_sat.min(0.12), 0.60);
    let text_on_accent = hsl_to_hex(base_h, base_s, 0.06);

    let gtk_theme = gtk_theme_for_hue(primary_h);

    let file_stem = Path::new(image_path)
        .file_stem()
        .and_then(|s| s.to_str())
        .unwrap_or("wallpaper");
    let sep_re = Regex::new(r"[_\-]+").unwrap();
    let slug_re = Regex::new(r"[^a-zA-Z0-9]+").unwrap();

    let resolved_name = match theme_name {
        Some(n) if !n.trim().is_empty() => n.trim().to_string(),
        _ => {
            let cleaned = sep_re.replace_all(file_stem, " ");
            format!("{} (WP)", title_case_words(cleaned.trim()))
        }
    };

    let clean_id = format!(
        "wp_{}",
        slug_re
            .replace_all(&file_stem.to_lowercase(), "_")
            .trim_matches('_')
    );

    build_tonal_theme_json(
        &clean_id,
        &resolved_name,
        image_path,
        true,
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
        &text_primary,
        &text_secondary,
        &text_muted,
        &text_on_accent,
    )
}

pub fn extract_palette(image_path: &str, theme_name: Option<&str>) -> Result<Value, String> {
    if !Path::new(image_path).exists() {
        return Err(format!("Image not found: {}", image_path));
    }
    let img = image::open(image_path).map_err(|e| format!("Failed to open image: {}", e))?;
    let thumb = img.thumbnail(160, 160).to_rgb8();
    let pixels: Vec<[u8; 3]> = thumb.pixels().map(|p| p.0).collect();
    let color_stats = median_cut_palette(pixels, 32);
    Ok(extract_palette_from_stats(
        &color_stats,
        image_path,
        theme_name,
    ))
}

pub fn run(args: &[String]) {
    let mut image_path: Option<String> = None;
    let mut theme_name: Option<String> = None;
    let mut save = true;
    let mut is_temp = false;
    let mut apply_now = false;

    let mut i = 0;
    while i < args.len() {
        let arg = &args[i];
        match arg.as_str() {
            "--apply" => apply_now = true,
            "--temp" => {
                is_temp = true;
                save = false;
            }
            "--no-save" => save = false,
            "--name" if i + 1 < args.len() => {
                theme_name = Some(args[i + 1].clone());
                i += 1;
            }
            _ if !arg.starts_with("--") && image_path.is_none() => {
                if !arg.is_empty() {
                    image_path = Some(arg.clone());
                }
            }
            _ => {}
        }
        i += 1;
    }

    let resolved_path = match image_path {
        Some(p) if !p.is_empty() => p,
        _ => match get_current_wallpaper_path() {
            Some(p) => p,
            None => {
                println!(r#"{{"error": "No wallpaper image found"}}"#);
                std::process::exit(1);
            }
        },
    };

    let mut theme_obj = match extract_palette(&resolved_path, theme_name.as_deref()) {
        Ok(obj) => obj,
        Err(e) => {
            println!("{}", json!({ "error": e }));
            std::process::exit(1);
        }
    };

    if is_temp {
        if let Some(map) = theme_obj.as_object_mut() {
            map.insert("id".to_string(), Value::String("temp_wallpaper".to_string()));
            map.insert(
                "name".to_string(),
                Value::String("From Wallpaper (Live)".to_string()),
            );
            map.insert("isTemporary".to_string(), Value::Bool(true));
        }
        save_temp_theme(&theme_obj);
    } else if save {
        save_custom_theme(&theme_obj);
    }

    if apply_now {
        if is_temp {
            apply_kitty("temp_wallpaper");
            apply_system_theme::run_mode(&["temp_wallpaper".to_string()], "all");
        } else if let Some(id) = theme_obj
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
    fn hls_roundtrip_matches_python_colorsys() {
        // Pure red: H=0.0, L=0.5, S=1.0
        assert_eq!(hsl_to_hex(0.0, 1.0, 0.5), "#FF0000");
        let (h, s, l) = hex_to_hsl("#38BDF8");
        assert!((h - 0.551).abs() < 0.02);
        assert!(s > 0.85);
        assert!(l > 0.55 && l < 0.65);
    }

    #[test]
    fn median_cut_extracts_dark_base_and_vivid_accents() {
        let mut pixels = vec![[10u8, 15u8, 30u8]; 400];
        pixels.extend(vec![[56u8, 189u8, 248u8]; 120]);
        pixels.extend(vec![[168u8, 85u8, 247u8]; 90]);
        pixels.extend(vec![[16u8, 185u8, 129u8]; 60]);

        let stats = median_cut_palette(pixels, 32);
        assert!(stats.len() >= 4);

        let obj = extract_palette_from_stats(
            &stats,
            "/home/alvin/Pictures/Wallpapers/fedora-neon-blue.jpg",
            None,
        );
        assert_eq!(obj["id"], "wp_fedora_neon_blue");
        assert_eq!(obj["name"], "Fedora Neon Blue (WP)");
        assert_eq!(obj["isWallpaperTheme"], true);
        assert_eq!(obj["isCustom"], true);
        assert!(obj["bgBase"].as_str().unwrap().starts_with('#'));
        assert!(obj["accentSky"].as_str().unwrap().starts_with('#'));
    }

    #[test]
    fn single_hue_sky_and_cloud_photo_never_invents_purple_or_pink() {
        let mut pixels = vec![[105u8, 149u8, 189u8]; 500]; // sky blue H=209 S=0.39
        pixels.extend(vec![[71u8, 123u8, 170u8]; 300]); // deeper sky H=209 S=0.41
        pixels.extend(vec![[104u8, 116u8, 145u8]; 250]); // cloud shadow H=222 S=0.16
        pixels.extend(vec![[185u8, 181u8, 194u8]; 200]); // pale grey cloud H=258 S=0.10

        let stats = median_cut_palette(pixels, 32);
        let obj = extract_palette_from_stats(
            &stats,
            "/home/alvin/Pictures/Wallpapers/PXL_sky.jpg",
            None,
        );

        for field in [
            "accentSky",
            "accentViolet",
            "accentCyan",
            "accentIndigo",
            "accentEmerald",
            "accentAmber",
            "accentRose",
        ] {
            let hex = obj[field].as_str().unwrap();
            let (h, s, _l) = hex_to_hsl(hex);
            let deg = h * 360.0;
            assert!(
                s < 0.08 || (deg >= 195.0 && deg <= 240.0),
                "{} leaked outside sky-blue/cloud-silver: {} (H={:.1}, S={:.2})",
                field,
                hex,
                deg,
                s
            );
        }
    }
}
