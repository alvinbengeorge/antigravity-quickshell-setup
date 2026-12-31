#!/usr/bin/env python3
"""
Generate ultra-clean, lightweight Pixel "Material You" style Plymouth assets
using the Arythmatic emblem ONLY (pure OLED black #000000, zero subtitles).
"""
import math
import subprocess
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = Path("/home/alvin/Desktop/personal/custom_quickshell/workspace/arythmatic_pixel_plymouth")
SRC_SVG = Path("/home/alvin/Desktop/personal/custom_quickshell/workspace/arythmatic_source/icon.svg")

AMBER = (255, 170, 0)       # #FFAA00
CREAM = (255, 248, 232)     # #FFF8E8
HALO_DIM = (58, 39, 8)      # subtle OLED amber-brown M3 tonal container
TRACK_COL = (34, 34, 38)    # #222226 minimal Pixel track


def render_emblem(color_hex: str, size: int, out_path: Path) -> None:
    svg_text = SRC_SVG.read_text(encoding="utf-8").replace("#ffaa00", color_hex)
    tmp_svg = OUT_DIR / f"_tmp_{out_path.stem}.svg"
    tmp_svg.write_text(svg_text, encoding="utf-8")
    # Rasterize at 4x then downsample with Lanczos for razor-sharp edges
    hi = size * 4
    tmp_png = OUT_DIR / f"_tmp_{out_path.stem}.png"
    subprocess.run(
        ["magick", "-background", "none", "-density", "600", str(tmp_svg),
         "-resize", f"{int(hi * 0.72)}x{int(hi * 0.72)}",
         "-gravity", "center", "-extent", f"{hi}x{hi}", str(tmp_png)],
        check=True,
    )
    with Image.open(tmp_png) as im:
        final = im.convert("RGBA").resize((size, size), Image.Resampling.LANCZOS)
        final.save(out_path, "PNG", optimize=True)
    tmp_svg.unlink(missing_ok=True)
    tmp_png.unlink(missing_ok=True)


def make_m3_shape_mask(size: int, lobes: int, amp: float, rotation_rad: float = 0.0) -> Image.Image:
    """Create a smooth Material 3 Expressive scalloped/cookie/clover silhouette."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    cx = (size - 1) * 0.5
    cy = (size - 1) * 0.5
    dx = (x - cx) / (size * 0.5)
    dy = (y - cy) / (size * 0.5)
    r = np.sqrt(dx * dx + dy * dy)
    theta = np.arctan2(dy, dx) + rotation_rad

    # Smooth periodic radial modulation (Pixel / Material You organic shapes)
    target_r = 0.78 + amp * np.cos(lobes * theta)
    edge = np.clip((target_r - r) / 0.018, 0.0, 1.0)
    return Image.fromarray((edge * 255.0).astype(np.uint8), mode="L")


def generate_halos(size: int = 240, count: int = 12) -> None:
    """Generate soft morphing Material You halo frames (subtle tonal ring behind logo)."""
    # Cycle cleanly: circle -> 4-clover -> 8-cookie -> 12-cookie -> circle
    keyframes = [
        (4, 0.00, 0.0),
        (4, 0.075, 0.25),
        (4, 0.095, 0.50),
        (6, 0.060, 0.70),
        (8, 0.048, 0.90),
        (8, 0.056, 1.15),
        (10, 0.038, 1.35),
        (12, 0.034, 1.55),
        (12, 0.028, 1.80),
        (8, 0.022, 2.00),
        (4, 0.015, 2.20),
        (4, 0.005, 2.40),
    ]
    for i in range(count):
        lobes, amp, rot = keyframes[i % len(keyframes)]
        mask = make_m3_shape_mask(size, lobes, amp, rot)

        # Base tonal fill + subtle inner rim highlight
        layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        fill = Image.new("RGBA", (size, size), (*HALO_DIM, 235))
        layer.paste(fill, (0, 0), mask)

        # Delicate amber inner glow ring along the scalloped perimeter
        eroded = mask.filter(ImageFilter.MinFilter(5))
        arr_m = np.asarray(mask, dtype=np.int16)
        arr_e = np.asarray(eroded, dtype=np.int16)
        ring = np.clip(arr_m - arr_e, 0, 255).astype(np.uint8)
        ring_img = Image.fromarray(ring, mode="L").filter(ImageFilter.GaussianBlur(radius=1.1))
        rim_col = Image.new("RGBA", (size, size), (*AMBER, 95))
        layer.paste(rim_col, (0, 0), ring_img)

        # Save cleanly
        layer.save(OUT_DIR / f"halo-{i:02d}.png", "PNG", optimize=True)


def generate_bar_assets() -> None:
    w, h = 216, 6
    s = 4  # 4x supersampling for silky capsule tips

    # Track
    track = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(track)
    d.rounded_rectangle([0, 0, w * s - 1, h * s - 1], radius=(h * s) // 2, fill=(*TRACK_COL, 255))
    track.resize((w, h), Image.Resampling.LANCZOS).save(OUT_DIR / "bar_track.png", "PNG", optimize=True)

    # Full fill (scaled dynamically by Plymouth script for progress)
    fill = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    df = ImageDraw.Draw(fill)
    df.rounded_rectangle([0, 0, w * s - 1, h * s - 1], radius=(h * s) // 2, fill=(*AMBER, 255))
    fill.resize((w, h), Image.Resampling.LANCZOS).save(OUT_DIR / "bar_fill.png", "PNG", optimize=True)

    # Traveling Pixel-style glider capsule
    gw = 72
    glider = Image.new("RGBA", (gw * s, h * s), (0, 0, 0, 0))
    dg = ImageDraw.Draw(glider)
    dg.rounded_rectangle([0, 0, gw * s - 1, h * s - 1], radius=(h * s) // 2, fill=(*AMBER, 255))
    glider.resize((gw, h), Image.Resampling.LANCZOS).save(OUT_DIR / "bar_glider.png", "PNG", optimize=True)

    # LUKS password dot (crisp cream dot)
    dot = Image.new("RGBA", (14 * s, 14 * s), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dot)
    dd.ellipse([s, s, 13 * s - 1, 13 * s - 1], fill=(*CREAM, 240))
    dot.resize((14, 14), Image.Resampling.LANCZOS).save(OUT_DIR / "dot.png", "PNG", optimize=True)


def generate_edge_glows(w: int = 384, h: int = 216, count: int = 24) -> None:
    """
    Generate Pixel / Gemini Intelligence-style UPWARD pulsing edge glow frames:
    - Begins pooled along the bottom edge
    - Pulses upward simultaneously along the left and right sides toward the top
    - Rounded-rectangle SDF rim + soft inward bloom, pure OLED black center
    """
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    aspect = w / float(h)
    nx = ((x / (w - 1)) * 2.0 - 1.0) * aspect  # -aspect..aspect
    ny = (y / (h - 1)) * 2.0 - 1.0             # -1 (top) .. +1 (bottom)

    # Rounded-rectangle SDF hugging screen perimeter
    r_corner = 0.28
    bx = aspect - 0.008 - r_corner
    by = 1.0 - 0.008 - r_corner
    qx = np.abs(nx) - bx
    qy = np.abs(ny) - by
    sdf = np.sqrt(np.maximum(qx, 0.0) ** 2 + np.maximum(qy, 0.0) ** 2) + np.minimum(np.maximum(qx, qy), 0.0) - r_corner
    dist_in = np.maximum(0.0, -sdf)

    # Thin luminous edge rim + soft inward halo
    rim = np.exp(-dist_in * 24.0) * 0.95
    bloom = np.exp(-dist_in * 6.0) * 0.55
    base_edge = np.clip(rim + bloom, 0.0, 1.0)
    # Keep center pure OLED black
    base_edge *= np.clip((0.46 - dist_in) / 0.22, 0.0, 1.0)

    # Warm Arythmatic Gemini palette
    c_amber = np.array([255.0, 170.0, 0.0], dtype=np.float32)
    c_gold  = np.array([255.0, 224.0, 130.0], dtype=np.float32)
    c_cream = np.array([255.0, 246.0, 214.0], dtype=np.float32)
    c_coral = np.array([255.0, 102.0, 48.0], dtype=np.float32)

    # Horizontal spread factor (brightest near center on bottom, hugging sides as it rises)
    x_norm = np.abs(nx) / aspect  # 0 (center) .. 1 (side edges)

    for i in range(count):
        # Normalized pulse progress 0.0 (bottom ignition) -> 1.0 (top fade-out)
        p = i / float(count)

        # Wave front rises smoothly from bottom (y=+1.15) up past top (y=-1.20)
        wave_y = 1.15 - p * 2.35
        # Soft envelope that swells quickly from bottom, holds bright along sides, fades at top
        env = math.sin(min(1.0, p) * math.pi) ** 0.72

        # Bottom ambient anchor glow (pulses strongly right at launch, softens as wave climbs)
        bottom_pool = np.exp(-((ny - 1.02) / 0.34) ** 2) * (0.45 + 0.55 * math.exp(-((p - 0.14) / 0.22) ** 2))
        bottom_pool *= np.clip(1.0 - (x_norm - 0.85) * 0.2, 0.65, 1.0)

        # Rising pulse band climbing up BOTH left & right sides simultaneously
        side_band = np.exp(-((ny - wave_y) / 0.42) ** 2) * (0.35 + 0.65 * x_norm ** 1.3)
        # Trailing shimmer slightly behind the rising wave front
        trail_band = np.exp(-((ny - (wave_y + 0.48)) / 0.50) ** 2) * 0.42 * x_norm

        # Suppress top-center slightly until the pulse arrives
        pulse = np.clip((bottom_pool * 0.85 + side_band * 1.15 + trail_band) * (0.28 + 0.72 * env), 0.0, 1.0)

        alpha = np.clip(base_edge * pulse * 1.05, 0.0, 0.92)

        # Color shifts from warm coral/amber at bottom base -> bright gold -> cream crest at wavefront
        crest = np.clip(side_band, 0.0, 1.0)[..., None]
        btm_t = np.clip((ny + 1.0) * 0.5, 0.0, 1.0)[..., None]  # 0 top .. 1 bottom
        rgb = (
            c_amber * (0.55 + 0.25 * (1.0 - crest))
            + c_gold * (0.38 * crest)
            + c_cream * (0.32 * (crest ** 2.0))
            + c_coral * (0.30 * btm_t * (1.0 - crest))
        )
        peak = np.maximum(1.0, np.max(rgb, axis=2, keepdims=True) / 255.0)
        rgb = np.clip(rgb / peak, 0.0, 255.0)

        rgba = np.dstack([rgb.astype(np.uint8), (alpha * 255.0).astype(np.uint8)])
        img = Image.fromarray(rgba, mode="RGBA").filter(ImageFilter.GaussianBlur(radius=1.5))
        img.save(OUT_DIR / f"glow-{i:02d}.png", "PNG", optimize=True)


def generate_preview_gif() -> None:
    """Create a realistic 16:9 dark OLED preview GIF showing the exact boot sequence."""
    pw, ph = 640, 360
    logo_a = Image.open(OUT_DIR / "logo_amber.png").convert("RGBA")
    logo_w = Image.open(OUT_DIR / "logo_white.png").convert("RGBA")
    halos = [Image.open(OUT_DIR / f"halo-{i:02d}.png").convert("RGBA") for i in range(12)]
    glows = [Image.open(OUT_DIR / f"glow-{i:02d}.png").convert("RGBA").resize((pw, ph), Image.Resampling.BILINEAR) for i in range(24)]
    track = Image.open(OUT_DIR / "bar_track.png").convert("RGBA")
    glider = Image.open(OUT_DIR / "bar_glider.png").convert("RGBA")

    frames = []
    total = 72  # 2.4s @ 30fps loopable preview
    cx, cy = pw // 2, ph // 2 - 18

    for f in range(total):
        t = f / 30.0
        canvas = Image.new("RGBA", (pw, ph), (0, 0, 0, 255))

        # Phase 1: Pixel damped spring pop-in (0.0 -> 0.9s)
        if t < 0.9:
            spring = 1.0 - math.exp(-6.5 * t) * math.cos(11.5 * t)
            logo_scale = max(0.05, 0.56 * spring)
            halo_scale = max(0.05, 0.88 * max(0.0, spring))
            white_mix = max(0.0, 1.0 - t / 0.55)
            alpha = min(1.0, t / 0.18)
            glow_alpha = min(1.0, t / 0.45)
        else:
            bt = t - 0.9
            logo_scale = 0.56 * (1.0 + 0.018 * math.sin(bt * 2.4))
            halo_scale = 0.88 * (1.0 + 0.045 * math.sin(bt * 1.9))
            white_mix = 0.0
            alpha = 1.0
            glow_alpha = 0.82 + 0.14 * math.sin(bt * 2.1)

        # Draw Pixel upward-pulsing edge glow
        gi = (f // 3) % len(glows)
        g_bg = glows[gi]
        if glow_alpha < 0.99:
            r, g, b, a = g_bg.split()
            a = a.point(lambda p: int(p * glow_alpha))
            g_bg = Image.merge("RGBA", (r, g, b, a))
        canvas.alpha_composite(g_bg, (0, 0))

        # Draw morphing Material You halo
        hi = (f // 6) % len(halos)
        halo_src = halos[hi]
        hs = max(1, int(halo_src.width * halo_scale))
        h_img = halo_src.resize((hs, hs), Image.Resampling.BILINEAR)
        if alpha < 1.0:
            r, g, b, a = h_img.split()
            a = a.point(lambda p: int(p * alpha))
            h_img = Image.merge("RGBA", (r, g, b, a))
        canvas.alpha_composite(h_img, (cx - hs // 2, cy - hs // 2))

        # Draw Arythmatic logo (white -> amber crossfade)
        ls = max(1, int(logo_a.width * logo_scale))
        la = logo_a.resize((ls, ls), Image.Resampling.LANCZOS)
        if white_mix > 0.01:
            lw = logo_w.resize((ls, ls), Image.Resampling.LANCZOS)
            l_img = Image.blend(la, lw, white_mix)
        else:
            l_img = la
        if alpha < 1.0:
            r, g, b, a = l_img.split()
            a = a.point(lambda p: int(p * alpha))
            l_img = Image.merge("RGBA", (r, g, b, a))
        canvas.alpha_composite(l_img, (cx - ls // 2, cy - ls // 2))

        # Draw Pixel rounded capsule track & traveling glider bar
        bx = (pw - track.width) // 2
        by = cy + 92
        bar_alpha = min(1.0, max(0.0, (t - 0.35) / 0.3))
        if bar_alpha > 0.01:
            t_img = track.copy()
            r, g, b, a = t_img.split()
            a = a.point(lambda p: int(p * bar_alpha))
            t_img = Image.merge("RGBA", (r, g, b, a))
            canvas.alpha_composite(t_img, (bx, by))

            phase = (math.sin(t * 2.6 - math.pi / 2) + 1.0) * 0.5
            gx = bx + int(phase * (track.width - glider.width))
            g_img = glider.copy()
            r, g, b, a = g_img.split()
            a = a.point(lambda p: int(p * bar_alpha))
            g_img = Image.merge("RGBA", (r, g, b, a))
            canvas.alpha_composite(g_img, (gx, by))

        frames.append(canvas.convert("RGB"))

    frames[0].save(
        OUT_DIR / "preview.gif",
        save_all=True,
        append_images=frames[1:],
        duration=33,
        loop=0,
        optimize=True,
    )


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    render_emblem("#ffaa00", 164, OUT_DIR / "logo_amber.png")
    render_emblem("#fff8e8", 164, OUT_DIR / "logo_white.png")
    generate_halos(240, 12)
    generate_edge_glows(384, 216, 24)
    generate_bar_assets()
    generate_preview_gif()
    print("Generated Pixel-style Arythmatic Plymouth assets in", OUT_DIR)


if __name__ == "__main__":
    main()
