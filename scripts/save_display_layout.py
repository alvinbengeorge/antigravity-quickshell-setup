#!/usr/bin/env python3
"""Persist monitor layout from Quickshell DisplayService into Hyprland configs."""

import json
import os
import re
import sys
from pathlib import Path


def format_lua_monitors(monitors: list[dict]) -> str:
    lines = [
        "------------------",
        "---- MONITORS ----",
        "------------------",
    ]
    for m in monitors:
        name = m["name"]
        disabled = bool(m.get("disabled", False))
        mode = m.get("mode") or "preferred"
        x = int(round(m.get("x", 0)))
        y = int(round(m.get("y", 0)))
        scale = m.get("scale", 1)
        transform = int(m.get("transform", 0))
        mirror = m.get("mirrorOf") or "none"

        if disabled:
            lines.append(f"-- {name} (disabled)")
            lines.append("hl.monitor({")
            lines.append(f'    output   = "{name}",')
            lines.append("    disabled = true,")
            lines.append("})")
            lines.append("")
            continue

        lines.append(f"-- {name} ({mode} @ {x}x{y}):")
        lines.append("hl.monitor({")
        lines.append(f'    output   = "{name}",')
        lines.append(f'    mode     = "{mode}",')
        lines.append(f'    position = "{x}x{y}",')
        lines.append(f"    scale    = {scale},")
        if transform != 0:
            lines.append(f"    transform = {transform},")
        if mirror and mirror != "none":
            lines.append(f'    mirror   = "{mirror}",')
        lines.append("})")
        lines.append("")

    lines.extend([
        "-- Fallback for any newly connected display:",
        "hl.monitor({",
        '    output   = "",',
        '    mode     = "preferred",',
        '    position = "auto",',
        "    scale    = 1,",
        "})",
    ])
    return "\n".join(lines)


def format_conf_monitors(monitors: list[dict]) -> str:
    lines = ["# Monitor Configuration (Managed by Antigravity Display Studio)"]
    for m in monitors:
        name = m["name"]
        if m.get("disabled", False):
            lines.append(f"monitor = {name}, disable")
            continue
        mode = m.get("mode") or "preferred"
        x = int(round(m.get("x", 0)))
        y = int(round(m.get("y", 0)))
        scale = m.get("scale", 1)
        transform = int(m.get("transform", 0))
        mirror = m.get("mirrorOf") or "none"

        parts = [name, mode, f"{x}x{y}", str(scale)]
        if transform != 0:
            parts.extend(["transform", str(transform)])
        if mirror and mirror != "none":
            parts.extend(["mirror", mirror])
        lines.append("monitor = " + ", ".join(parts))

    lines.append("monitor = , preferred, auto, 1")
    return "\n".join(lines)


def update_lua_file(path: Path, block: str) -> None:
    if not path.exists():
        return
    text = path.read_text(encoding="utf-8")
    pattern = re.compile(
        r"------------------\s*\n---- MONITORS ----\s*\n------------------.*?(?=\n-------------------------|\n---- WORKSPACE RULES ----)",
        re.DOTALL,
    )
    if pattern.search(text):
        new_text = pattern.sub(block + "\n", text, count=1)
        path.write_text(new_text, encoding="utf-8")


def update_conf_file(path: Path, block: str) -> None:
    if not path.exists():
        return
    text = path.read_text(encoding="utf-8")
    pattern = re.compile(
        r"# Monitor Configuration.*?(?=\n# Workspace|\nworkspace\s*=)",
        re.DOTALL,
    )
    if pattern.search(text):
        new_text = pattern.sub(block + "\n", text, count=1)
        path.write_text(new_text, encoding="utf-8")


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: save_display_layout.py <json_payload>", file=sys.stderr)
        return 1

    monitors = json.loads(sys.argv[1])
    home = Path(os.path.expanduser("~"))
    repo_hypr = Path("/home/alvin/Desktop/personal/custom_quickshell/hypr")
    live_hypr = home / ".config/hypr"

    lua_block = format_lua_monitors(monitors)
    conf_block = format_conf_monitors(monitors)

    for base in (live_hypr, repo_hypr):
        update_lua_file(base / "hyprland.lua", lua_block)
        update_conf_file(base / "hyprland.conf", conf_block)

    print("Saved monitor layout")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
