#!/usr/bin/env python3
"""
Generate a cached foreground RGBA cutout PNG for Depth Clock layering.
Tier A: Neural cutout via `rembg` (if installed).
Tier B: Fast zero-install sky/backdrop silhouette matte via numpy + Pillow.
"""
import hashlib
import json
import os
import sys
from pathlib import Path

CACHE_DIR = Path.home() / ".cache" / "quickshell" / "depth"


def cache_key(img_path: Path, engine_tag: str) -> Path:
    st = img_path.stat()
    raw = f"{img_path.resolve()}|{st.st_size}|{int(st.st_mtime)}|{engine_tag}"
    digest = hashlib.sha1(raw.encode("utf-8")).hexdigest()[:12]
    return CACHE_DIR / f"{digest}.png"


def generate_rembg(img_path: Path, out_path: Path) -> bool:
    try:
        from rembg import new_session, remove  # type: ignore
        from PIL import Image
    except Exception:
        return False

    # Use high-precision isnet-general-use (~170 MB) for crisp subject edges
    session = new_session("isnet-general-use")
    with Image.open(img_path) as im:
        im = im.convert("RGBA")
        out = remove(im, session=session)
        out.save(out_path, "PNG")
    return True


def generate_silhouette(img_path: Path, out_path: Path) -> None:
    import numpy as np
    from PIL import Image, ImageFilter, ImageOps

    with Image.open(img_path) as raw:
        im = ImageOps.exif_transpose(raw).convert("RGB")
        w, h = im.size
        # Work at moderate resolution for speed, then upscale alpha cleanly
        work_w = min(960, w)
        work_h = max(1, int(h * (work_w / float(w))))
        small = im.resize((work_w, work_h), Image.Resampling.BILINEAR)
        arr = np.asarray(small, dtype=np.float32)

        # Estimate upper backdrop / sky color from the top 16% band
        top_band = arr[: max(4, int(work_h * 0.16)), :, :]
        sky_med = np.median(top_band.reshape(-1, 3), axis=0)

        # Color distance from sky median (normalized 0..1)
        dist = np.linalg.norm(arr - sky_med, axis=2) / 255.0

        # Vertical gradient bias: foreground subjects tend to rise from lower/mid frame
        y_grid = np.linspace(0.0, 1.0, work_h, dtype=np.float32)[:, None]
        # Suppress very top strip so clock stays readable; gently favor lower 65%
        v_bias = np.clip((y_grid - 0.18) / 0.55, 0.0, 1.0)

        # Combined matte: pixels clearly different from the top backdrop OR lower silhouette
        score = dist * (0.85 + 0.50 * v_bias)
        alpha_f = np.clip((score - 0.16) / 0.14, 0.0, 1.0)

        # Keep very bottom strip less aggressively cut for grounded horizons
        alpha_f = np.maximum(alpha_f, np.clip((y_grid - 0.72) / 0.24, 0.0, 1.0) * 0.85)
        # Ensure upper sky stays transparent so the clock peeks cleanly behind the subject
        alpha_f *= np.clip((y_grid - 0.06) / 0.10, 0.0, 1.0)

        alpha_img = Image.fromarray((alpha_f * 255.0).astype(np.uint8), mode="L")
        alpha_img = alpha_img.filter(ImageFilter.GaussianBlur(radius=1.0))
        alpha_img = alpha_img.resize((w, h), Image.Resampling.BILINEAR)

        rgba = im.convert("RGBA")
        rgba.putalpha(alpha_img)
        rgba.save(out_path, "PNG", optimize=False)


def main() -> int:
    if len(sys.argv) < 2:
        print(json.dumps({"error": "missing image path"}))
        return 1

    img_path = Path(sys.argv[1]).expanduser()
    if not img_path.is_file():
        print(json.dumps({"error": "file not found"}))
        return 1

    CACHE_DIR.mkdir(parents=True, exist_ok=True)

    # Prefer rembg cache if installed
    has_rembg = False
    try:
        import importlib.util
        has_rembg = importlib.util.find_spec("rembg") is not None
    except Exception:
        has_rembg = False

    engine = "rembg-isnet" if has_rembg else "silhouette"
    out_path = cache_key(img_path, engine)

    if out_path.is_file() and out_path.stat().st_size > 1024:
        print(json.dumps({"path": str(out_path), "engine": engine, "cached": True}))
        return 0

    if has_rembg and generate_rembg(img_path, out_path):
        print(json.dumps({"path": str(out_path), "engine": "rembg", "cached": False}))
        return 0

    generate_silhouette(img_path, out_path)
    print(json.dumps({"path": str(out_path), "engine": "silhouette", "cached": False}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
