#!/usr/bin/env python3
"""
Antigravity Zed Editor Dynamic Theme Syncer
Synchronizes ~/.config/zed/themes/antigravity.json with the active Quickshell theme.
Zed watches ~/.config/zed/themes/ and hot-reloads changes automatically without restarting.
"""

import json
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from apply_hyprlock_theme import THEME_FILE, resolve_palette
from apply_kitty_theme import THEMES, CUSTOM_THEMES_FILE, TEMP_THEME_FILE, palette_to_kitty

ZED_DIR = os.path.expanduser("~/.config/zed")
ZED_THEMES_DIR = os.path.join(ZED_DIR, "themes")
ZED_THEME_FILE = os.path.join(ZED_THEMES_DIR, "antigravity.json")


def hex_rgb(color: str, fallback: str = "#090D14") -> str:
    """Normalize a hex color string to uppercase #RRGGBB (strip QML alpha if present)."""
    raw = (color or fallback).strip().lstrip("#")
    if len(raw) == 8:
        # QML uses #AARRGGBB
        raw = raw[2:]
    elif len(raw) == 3:
        raw = "".join(c * 2 for c in raw)
    if len(raw) != 6:
        return fallback.upper()
    return f"#{raw.upper()}"


def with_alpha(color: str, alpha_hex: str) -> str:
    """Return Zed #RRGGBBAA color from any hex string and 2-char hex alpha."""
    return f"{hex_rgb(color)}{alpha_hex.upper()}"


def resolve_kitty_colors(theme_key: str, palette: dict) -> dict:
    """Resolve terminal/ANSI color table using apply_kitty_theme palettes or custom fallback."""
    if theme_key in ("temp_wallpaper", "from_wp") and os.path.exists(TEMP_THEME_FILE):
        try:
            with open(TEMP_THEME_FILE, "r") as f:
                data = json.load(f)
                temp_obj = data.get("theme", data)
                if temp_obj:
                    return palette_to_kitty(temp_obj)
        except Exception:
            pass
    if theme_key in THEMES:
        return THEMES[theme_key]
    if os.path.exists(CUSTOM_THEMES_FILE):
        try:
            with open(CUSTOM_THEMES_FILE, "r") as f:
                data = json.load(f)
                custom = data.get("themes", {}).get(theme_key)
                if custom:
                    return palette_to_kitty(custom)
        except Exception:
            pass
    return palette_to_kitty(palette)


def build_zed_theme(theme_key: str) -> dict:
    """Build a Zed v0.2.0 theme payload mapped from Quickshell palette tokens."""
    palette = resolve_palette(theme_key)
    kitty = resolve_kitty_colors(theme_key, palette)
    ansi = kitty.get("colors", [])
    while len(ansi) < 16:
        ansi.append("#CBD5E1")

    starship = kitty.get("starship", {})
    bg_base = hex_rgb(palette.get("bgBase") or starship.get("232") or kitty.get("bg"), "#090D14")
    bg_surface = hex_rgb(palette.get("bgSurface") or kitty.get("bg") or palette.get("bgCard"), bg_base)
    bg_card = hex_rgb(palette.get("bgCard") or starship.get("248"), "#171F2E")
    bg_hover = hex_rgb(palette.get("bgHover") or kitty.get("sel_bg"), "#1E2B43")
    bg_active = hex_rgb(palette.get("bgActive") or bg_hover, bg_hover)

    text_primary = hex_rgb(palette.get("textPrimary") or kitty.get("fg"), "#F8FAFC")
    text_secondary = hex_rgb(palette.get("textSecondary"), "#CBD5E1")
    text_muted = hex_rgb(palette.get("textMuted") or ansi[7], "#94A3B8")

    border_dim = hex_rgb(palette.get("borderDim") or starship.get("252") or bg_hover, "#1E293B")
    border_active = hex_rgb(palette.get("borderActive") or palette.get("accentSky"), "#38BDF8")

    acc_sky = hex_rgb(palette.get("accentSky") or ansi[12], "#38BDF8")
    acc_violet = hex_rgb(palette.get("accentViolet") or ansi[13], "#A78BFA")
    acc_cyan = hex_rgb(palette.get("accentCyan") or ansi[14], "#22D3EE")
    acc_emerald = hex_rgb(palette.get("accentEmerald") or ansi[10], "#34D399")
    acc_amber = hex_rgb(palette.get("accentAmber") or ansi[11], "#FBBF24")
    acc_rose = hex_rgb(palette.get("accentRose") or ansi[9], "#FB7185")
    acc_orange = hex_rgb(kitty.get("starship", {}).get("254") or palette.get("accentIndigo") or acc_amber, acc_amber)
    cursor_col = hex_rgb(kitty.get("cursor") or border_active, border_active)

    theme_label = palette.get("name", theme_key)

    return {
        "$schema": "https://zed.dev/schema/themes/v0.2.0.json",
        "name": "Antigravity Sync",
        "author": "Antigravity Quickshell",
        "themes": [
            {
                "name": "Antigravity",
                "appearance": "dark",
                "style": {
                    "background": bg_surface,
                    "surface.background": bg_surface,
                    "elevated_surface.background": bg_card,
                    "border": border_dim,
                    "border.variant": border_dim,
                    "border.focused": border_active,
                    "border.selected": border_active,
                    "border.transparent": "#00000000",
                    "border.disabled": with_alpha(border_dim, "80"),

                    "text": text_primary,
                    "text.muted": text_muted,
                    "text.placeholder": with_alpha(text_muted, "AA"),
                    "text.disabled": with_alpha(text_muted, "70"),
                    "text.accent": border_active,

                    "icon": text_secondary,
                    "icon.muted": text_muted,
                    "icon.disabled": with_alpha(text_muted, "70"),
                    "icon.placeholder": text_muted,
                    "icon.accent": border_active,

                    "element.background": bg_card,
                    "element.hover": bg_hover,
                    "element.active": bg_active,
                    "element.selected": bg_active,
                    "element.disabled": with_alpha(bg_card, "80"),
                    "ghost_element.background": "#00000000",
                    "ghost_element.hover": with_alpha(bg_hover, "AA"),
                    "ghost_element.active": bg_active,
                    "ghost_element.selected": bg_active,
                    "ghost_element.disabled": "#00000000",

                    "drop_target.background": with_alpha(border_active, "28"),
                    "title_bar.background": bg_base,
                    "title_bar.inactive_background": bg_base,
                    "toolbar.background": bg_surface,
                    "tab_bar.background": bg_base,
                    "tab.inactive_background": bg_base,
                    "tab.active_background": bg_surface,
                    "status_bar.background": bg_base,
                    "panel.background": bg_base,
                    "panel.focused_border": border_active,
                    "pane.focused_border": border_active,
                    "search.match_background": with_alpha(acc_amber, "44"),

                    "scrollbar.thumb.background": with_alpha(text_muted, "40"),
                    "scrollbar.thumb.hover_background": with_alpha(text_muted, "75"),
                    "scrollbar.thumb.border": "#00000000",
                    "scrollbar.track.background": "#00000000",
                    "scrollbar.track.border": "#00000000",

                    "editor.foreground": text_primary,
                    "editor.background": bg_surface,
                    "editor.gutter.background": bg_surface,
                    "editor.subheader.background": bg_card,
                    "editor.active_line.background": with_alpha(bg_hover, "55"),
                    "editor.highlighted_line.background": with_alpha(bg_hover, "77"),
                    "editor.line_number": with_alpha(text_muted, "88"),
                    "editor.active_line_number": border_active,
                    "editor.invisible": with_alpha(text_muted, "44"),
                    "editor.wrap_guide": with_alpha(border_dim, "88"),
                    "editor.active_wrap_guide": with_alpha(border_active, "66"),
                    "editor.document_highlight.read_background": with_alpha(acc_sky, "26"),
                    "editor.document_highlight.write_background": with_alpha(acc_amber, "2E"),
                    "link_text.hover": acc_cyan,

                    "terminal.background": bg_base,
                    "terminal.foreground": text_primary,
                    "terminal.bright_foreground": hex_rgb(ansi[15], text_primary),
                    "terminal.dim_foreground": text_muted,
                    "terminal.ansi.black": hex_rgb(ansi[0]),
                    "terminal.ansi.red": hex_rgb(ansi[1]),
                    "terminal.ansi.green": hex_rgb(ansi[2]),
                    "terminal.ansi.yellow": hex_rgb(ansi[3]),
                    "terminal.ansi.blue": hex_rgb(ansi[4]),
                    "terminal.ansi.magenta": hex_rgb(ansi[5]),
                    "terminal.ansi.cyan": hex_rgb(ansi[6]),
                    "terminal.ansi.white": hex_rgb(ansi[7]),
                    "terminal.ansi.bright_black": hex_rgb(ansi[8]),
                    "terminal.ansi.bright_red": hex_rgb(ansi[9]),
                    "terminal.ansi.bright_green": hex_rgb(ansi[10]),
                    "terminal.ansi.bright_yellow": hex_rgb(ansi[11]),
                    "terminal.ansi.bright_blue": hex_rgb(ansi[12]),
                    "terminal.ansi.bright_magenta": hex_rgb(ansi[13]),
                    "terminal.ansi.bright_cyan": hex_rgb(ansi[14]),
                    "terminal.ansi.bright_white": hex_rgb(ansi[15]),

                    "conflict": acc_amber,
                    "conflict.background": with_alpha(acc_amber, "20"),
                    "conflict.border": acc_amber,
                    "created": acc_emerald,
                    "created.background": with_alpha(acc_emerald, "20"),
                    "created.border": acc_emerald,
                    "deleted": acc_rose,
                    "deleted.background": with_alpha(acc_rose, "20"),
                    "deleted.border": acc_rose,
                    "modified": acc_amber,
                    "modified.background": with_alpha(acc_amber, "20"),
                    "modified.border": acc_amber,
                    "renamed": acc_sky,
                    "renamed.background": with_alpha(acc_sky, "20"),
                    "renamed.border": acc_sky,
                    "ignored": text_muted,
                    "ignored.background": with_alpha(text_muted, "18"),
                    "ignored.border": border_dim,
                    "hidden": text_muted,
                    "hidden.background": with_alpha(text_muted, "18"),
                    "hidden.border": border_dim,

                    "error": acc_rose,
                    "error.background": with_alpha(acc_rose, "22"),
                    "error.border": acc_rose,
                    "warning": acc_amber,
                    "warning.background": with_alpha(acc_amber, "22"),
                    "warning.border": acc_amber,
                    "info": acc_sky,
                    "info.background": with_alpha(acc_sky, "22"),
                    "info.border": acc_sky,
                    "hint": acc_cyan,
                    "hint.background": with_alpha(acc_cyan, "20"),
                    "hint.border": acc_cyan,
                    "success": acc_emerald,
                    "success.background": with_alpha(acc_emerald, "20"),
                    "success.border": acc_emerald,
                    "predictive": text_muted,
                    "predictive.background": with_alpha(bg_card, "80"),
                    "predictive.border": border_dim,
                    "unreachable": text_muted,
                    "unreachable.background": with_alpha(text_muted, "18"),
                    "unreachable.border": border_dim,

                    "players": [
                        {
                            "cursor": cursor_col,
                            "background": cursor_col,
                            "selection": with_alpha(bg_hover, "AA"),
                        },
                        {
                            "cursor": acc_cyan,
                            "background": acc_cyan,
                            "selection": with_alpha(acc_cyan, "33"),
                        },
                        {
                            "cursor": acc_emerald,
                            "background": acc_emerald,
                            "selection": with_alpha(acc_emerald, "33"),
                        },
                        {
                            "cursor": acc_violet,
                            "background": acc_violet,
                            "selection": with_alpha(acc_violet, "33"),
                        },
                    ],

                    "syntax": {
                        "attribute": {"color": acc_amber},
                        "boolean": {"color": acc_violet},
                        "comment": {"color": text_muted, "font_style": "italic"},
                        "comment.doc": {"color": text_muted, "font_style": "italic"},
                        "constant": {"color": acc_violet},
                        "constructor": {"color": acc_amber},
                        "embedded": {"color": text_primary},
                        "emphasis": {"color": acc_amber, "font_style": "italic"},
                        "emphasis.strong": {"color": acc_orange, "font_weight": 700},
                        "enum": {"color": acc_amber},
                        "function": {"color": acc_emerald},
                        "function.method": {"color": acc_emerald},
                        "function.builtin": {"color": acc_cyan},
                        "hint": {"color": text_muted},
                        "keyword": {"color": acc_rose},
                        "label": {"color": acc_cyan},
                        "link_text": {"color": acc_sky, "font_style": "italic"},
                        "link_uri": {"color": acc_cyan},
                        "number": {"color": acc_violet},
                        "operator": {"color": acc_cyan},
                        "predictive": {"color": text_muted, "font_style": "italic"},
                        "preproc": {"color": acc_cyan},
                        "primary": {"color": text_primary},
                        "property": {"color": acc_sky},
                        "punctuation": {"color": text_secondary},
                        "punctuation.bracket": {"color": text_secondary},
                        "punctuation.delimiter": {"color": text_secondary},
                        "punctuation.list_marker": {"color": acc_amber},
                        "punctuation.special": {"color": acc_orange},
                        "string": {"color": acc_emerald},
                        "string.escape": {"color": acc_amber},
                        "string.regex": {"color": acc_cyan},
                        "string.special": {"color": acc_orange},
                        "string.special.symbol": {"color": acc_violet},
                        "tag": {"color": acc_sky},
                        "text.literal": {"color": acc_emerald},
                        "title": {"color": acc_amber, "font_weight": 700},
                        "type": {"color": acc_amber},
                        "variable": {"color": text_primary},
                        "variable.special": {"color": acc_violet},
                        "variant": {"color": acc_sky},
                    },
                },
            }
        ],
    }


def main():
    theme_key = sys.argv[1] if len(sys.argv) > 1 else None
    if not theme_key:
        if os.path.exists(THEME_FILE):
            try:
                with open(THEME_FILE, "r") as f:
                    theme_key = json.load(f).get("currentTheme", "deepspace")
            except Exception:
                theme_key = "deepspace"
        else:
            theme_key = "deepspace"

    os.makedirs(ZED_THEMES_DIR, exist_ok=True)
    payload = build_zed_theme(theme_key)

    tmp_path = ZED_THEME_FILE + ".tmp"
    with open(tmp_path, "w") as f:
        json.dump(payload, f, indent=2)
        f.write("\n")
    os.replace(tmp_path, ZED_THEME_FILE)


if __name__ == "__main__":
    main()
