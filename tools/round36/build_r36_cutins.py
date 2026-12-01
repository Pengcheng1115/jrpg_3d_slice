#!/usr/bin/env python3
"""Build Round 36 Dynamic Movie-Grade Hero Cut-in Banners (1120x280 RGBA).

Outputs:
  - godot_project/assets/round36_battle_cinema/cutins/cutin_aren.png
  - godot_project/assets/round36_battle_cinema/cutins/cutin_baron.png
  - godot_project/assets/round36_battle_cinema/cutins/cutin_lina.png
  - godot_project/assets/round36_battle_cinema/cutins/cutin_mia.png
  - deliverables/round36/qa/r36_cutins_qa.png

Design alignment with `R36UIHud._R36CutinCanvas`:
  - Matches `_R36CutinCanvas` slanted parallelogram silhouette (`slant ~ 68px` over `280px` height)
    with feathered diagonal alpha-masked edges (ZERO rectangular crop boxes!).
  - Cleanly isolates each hero portrait (`_3.png` fierce / `_0.png` heroic) via border-seeded
    flood-fill + soft 1.5px anti-aliased edge feathering (preserving white eyes, teeth, armor).
  - Frames the close-up hero bust on the left-mid (`x ~ 90..515`) with dynamic elemental
    rim-lighting, diagonal slash energy arcs, and swept speed-streaks fading cleanly across
    the right half (`x > 520`) so HUD typography (`第 N 奏 · X.Xx` + Art Title) stays 100% crisp.
"""

from __future__ import annotations

import json
import math
import sys
from collections import deque
from pathlib import Path
from typing import Any, Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
PORTRAITS_DIR = REPO_ROOT / "godot_project" / "assets" / "portraits"
RAW_GEN_DIR = REPO_ROOT / "deliverables" / "round36" / "qa" / "gen_raw"
OUT_DIR = REPO_ROOT / "godot_project" / "assets" / "round36_battle_cinema" / "cutins"
QA_DIR = REPO_ROOT / "deliverables" / "round36" / "qa"
QA_PATH = QA_DIR / "r36_cutins_qa.png"

CUTIN_W = 1120
CUTIN_H = 280
SLANT_PX = 68.0


HERO_SPECS: List[Dict[str, Any]] = [
    {
        "key": "aren",
        "title": "AREN · GALE SLASH",
        "portrait": "aren_3.png",
        "mirror": False,
        "crop_box": (36, 28, 492, 356),   # spiked chestnut hair, fierce eyes & scarf/pauldrons
        "primary_rgb": (78, 240, 198),     # Windbell gale cyan-emerald
        "accent_rgb": (255, 224, 112),     # Sunlit golden spark
        "bg_dark": (14, 46, 62),
        "bg_mid": (24, 92, 108),
        "seed": 3611,
    },
    {
        "key": "baron",
        "title": "BARON · AEGIS IMPACT",
        "portrait": "baron_3.png",
        "mirror": False,
        "crop_box": (40, 26, 476, 354),   # slotted gold visor helm, fierce amber eyes, beard & pauldrons
        "primary_rgb": (255, 194, 72),     # Golden earth-fortress amber
        "accent_rgb": (255, 128, 56),      # Heavy hammer spark orange
        "bg_dark": (48, 32, 14),
        "bg_mid": (108, 72, 26),
        "seed": 3622,
    },
    {
        "key": "lina",
        "title": "LINA · STARLIGHT HYMN",
        "gen_raw": "cutin_lina_alt.png",
        "raw_crop_y": (28, 520),         # full face, swirling golden hair, hood clasp & cyan sparkles
        "dst_x": 62,
        "primary_rgb": (98, 232, 255),     # Ether starlight cyan
        "accent_rgb": (176, 255, 206),     # Healing emerald sheen
        "bg_dark": (14, 42, 68),
        "bg_mid": (28, 96, 134),
        "seed": 3633,
    },
    {
        "key": "mia",
        "title": "MIA · ZEPHYR VOLLEY",
        "gen_raw": "cutin_mia.png",
        "raw_crop_y": (14, 590),         # bandana, drawn oak wind-bow, glowing cyan arrow & tunic
        "dst_x": 58,
        "primary_rgb": (132, 246, 152),    # Fresh wind-leaf emerald
        "accent_rgb": (255, 226, 116),     # Golden sunlight streak
        "bg_dark": (18, 48, 42),
        "bg_mid": (38, 104, 78),
        "seed": 3644,
    },
]


def _extract_portrait_subject(path: Path) -> Image.Image:
    """Remove exterior cream background via border flood-fill, keeping eyes/teeth/armor 100% solid."""
    im = Image.open(path).convert("RGBA")
    arr = np.asarray(im, dtype=np.uint8).copy()
    h, w, _ = arr.shape
    rgb = arr[:, :, :3].astype(np.int16)

    # Sample top-left & top-right sky pockets (shoulders cover bottom corners on Baron!)
    top_strip = rgb[:12, :, :].reshape(-1, 3)
    cream_mask = (top_strip[:, 0] > 210) & (top_strip[:, 1] > 195) & (top_strip[:, 2] > 170)
    if np.any(cream_mask):
        bg_ref = np.median(top_strip[cream_mask], axis=0)
    else:
        bg_ref = np.median(np.stack([rgb[2, 2], rgb[2, w - 3]], axis=0), axis=0)

    dist = np.sqrt(np.sum((rgb - bg_ref[None, None, :]) ** 2, axis=2))
    is_bg_cand = dist < 44.0

    visited = np.zeros((h, w), dtype=bool)
    q: deque[Tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    alpha = np.where(visited, 0.0, 255.0).astype(np.float32)
    # Soft 1.5px anti-aliased edge feathering against exterior background
    alpha_im = Image.fromarray(alpha.astype(np.uint8), mode="L").filter(ImageFilter.GaussianBlur(radius=0.85))
    aa = np.asarray(alpha_im, dtype=np.float32)
    # Only soften pixels near the mask boundary so interior remains 255 opaque
    alpha_final = np.where(visited, np.minimum(aa, 110.0), np.where(aa < 220.0, aa, 255.0))
    # Defringe remaining cream halo on semi-transparent boundary pixels
    fringe = (~visited) & (alpha_final < 245.0) & (dist < 62.0)
    if np.any(fringe):
        arr[fringe, 0] = np.clip(arr[fringe, 0].astype(np.int16) - 24, 0, 255).astype(np.uint8)
        arr[fringe, 1] = np.clip(arr[fringe, 1].astype(np.int16) - 24, 0, 255).astype(np.uint8)
        arr[fringe, 2] = np.clip(arr[fringe, 2].astype(np.int16) - 18, 0, 255).astype(np.uint8)

    arr[:, :, 3] = np.clip(np.round(alpha_final), 0, 255).astype(np.uint8)
    return Image.fromarray(arr, mode="RGBA")


def _smoothstep(e0: Any, e1: Any, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / np.maximum(e1 - e0, 1e-6), 0.0, 1.0)
    return (t * t * (3.0 - 2.0 * t)).astype(np.float32)


def _compose_hero_cutin(spec: Dict[str, Any]) -> Dict[str, Any]:
    """Compose 1120x280 RGBA slanted feathered dynamic Cut-in banner."""
    subj_full = _extract_portrait_subject(PORTRAITS_DIR / spec["portrait"])
    if spec["mirror"]:
        subj_full = subj_full.transpose(Image.Transpose.FLIP_LEFT_RIGHT)

    x0, y0, x1, y1 = spec["crop_box"]
    subj_crop = subj_full.crop((x0, y0, x1, y1))
    # Scale tightly to banner height (276px tall) preserving aspect ratio
    target_h = 276
    scale = target_h / float(subj_crop.height)
    target_w = int(round(subj_crop.width * scale))
    subj_scaled = subj_crop.resize((target_w, target_h), Image.Resampling.LANCZOS)

    # Create base RGBA canvas
    yy, xx = np.mgrid[0:CUTIN_H, 0:CUTIN_W].astype(np.float32)
    ny = yy / float(CUTIN_H - 1)
    # Exact parallelogram envelope matching _R36CutinCanvas
    x_left_edge = SLANT_PX * (1.0 - ny) + 4.0
    x_right_edge = float(CUTIN_W) - SLANT_PX * ny - 4.0

    # Feathered slanted parallelogram alpha mask (ZERO rectangular crop!)
    m_left = _smoothstep(x_left_edge, x_left_edge + 26.0, xx)
    m_right = 1.0 - _smoothstep(x_right_edge - 120.0, x_right_edge, xx)
    m_top = _smoothstep(0.0, 10.0, yy)
    m_bot = 1.0 - _smoothstep(CUTIN_H - 11.0, CUTIN_H - 1.0, yy)
    banner_mask = m_left * m_right * m_top * m_bot

    # Rich directional gradient backdrop (intense behind portrait x~120..520, airy translucent right half)
    prim = np.array(spec["primary_rgb"], dtype=np.float32) / 255.0
    acc = np.array(spec["accent_rgb"], dtype=np.float32) / 255.0
    bg_d = np.array(spec["bg_dark"], dtype=np.float32) / 255.0
    bg_m = np.array(spec["bg_mid"], dtype=np.float32) / 255.0

    nx_norm = np.clip((xx - x_left_edge) / max(float(CUTIN_W) - SLANT_PX, 1.0), 0.0, 1.0)
    grad_t = np.exp(-((nx_norm - 0.25) / 0.28) ** 2)
    bg_rgb = bg_d[None, None, :] * (1.0 - grad_t[:, :, None]) + bg_m[None, None, :] * grad_t[:, :, None]

    # Diagonal wind/energy speed streaks across the banner
    rng = np.random.default_rng(int(spec["seed"]))
    streak_field = np.zeros((CUTIN_H, CUTIN_W), dtype=np.float32)
    # Skewed horizontal-diagonal coordinate (tilted slightly upward-right -5 deg)
    y_skew = yy + xx * 0.045
    for _ in range(36):
        yc = rng.uniform(14.0, CUTIN_H - 14.0)
        thickness = rng.uniform(1.2, 4.4)
        xc_start = rng.uniform(40.0, 380.0)
        xc_len = rng.uniform(280.0, 760.0)
        intensity = rng.uniform(0.18, 0.55)
        band = np.exp(-((y_skew - yc) / thickness) ** 2) * _smoothstep(xc_start, xc_start + 70.0, xx) * (
            1.0 - _smoothstep(xc_start + xc_len - 110.0, xc_start + xc_len, xx)
        )
        streak_field += band * intensity
    streak_field = np.clip(streak_field, 0.0, 1.0)

    # Diagonal power slash arc behind the hero bust
    slash_dist = np.abs((xx - 455.0) * 0.88 + (yy - 140.0) * 0.47)
    slash_core = np.exp(-(slash_dist / 11.0) ** 2) * (1.0 - _smoothstep(0.55, 0.92, nx_norm))
    slash_halo = np.exp(-(slash_dist / 42.0) ** 2) * 0.45

    bg_alpha = banner_mask * np.clip(0.84 * (1.0 - 0.58 * _smoothstep(0.38, 0.82, nx_norm)) + 0.24 * streak_field + 0.28 * slash_core, 0.0, 0.94)
    bg_col = np.clip(
        bg_rgb + streak_field[:, :, None] * prim[None, None, :] * 0.55 + (slash_core + slash_halo)[:, :, None] * acc[None, None, :] * 0.65,
        0.0,
        1.0,
    )

    canvas = Image.new("RGBA", (CUTIN_W, CUTIN_H), (0, 0, 0, 0))
    bg_u8 = np.empty((CUTIN_H, CUTIN_W, 4), dtype=np.uint8)
    bg_u8[:, :, :3] = np.clip(np.round(bg_col * 255.0), 0, 255).astype(np.uint8)
    bg_u8[:, :, 3] = np.clip(np.round(bg_alpha * 255.0), 0, 255).astype(np.uint8)
    canvas.alpha_composite(Image.fromarray(bg_u8, mode="RGBA"), (0, 0))

    # Build luminous elemental outer rim aura behind the hero portrait
    subj_canvas = Image.new("RGBA", (CUTIN_W, CUTIN_H), (0, 0, 0, 0))
    paste_x = 122
    paste_y = 2
    subj_canvas.paste(subj_scaled, (paste_x, paste_y))

    subj_arr = np.asarray(subj_canvas, dtype=np.float32) / 255.0
    # Mask portrait strictly inside the slanted parallelogram with soft right-shoulder feather
    subj_mask_clip = banner_mask * (1.0 - _smoothstep(495.0, 545.0, xx))
    subj_arr[:, :, 3] *= subj_mask_clip

    # Glow silhouette aura offset slightly rightward along velocity vector
    glow_alpha = Image.fromarray(np.clip(subj_arr[:, :, 3] * 255.0, 0, 255).astype(np.uint8), mode="L")
    glow_blur = np.asarray(glow_alpha.filter(ImageFilter.GaussianBlur(radius=9.0)), dtype=np.float32) / 255.0
    glow_shift = np.roll(glow_blur, 8, axis=1)
    rim_only = np.clip(glow_shift - subj_arr[:, :, 3] * 0.85, 0.0, 1.0) * banner_mask
    rim_u8 = np.empty((CUTIN_H, CUTIN_W, 4), dtype=np.uint8)
    rim_col = prim * 0.65 + acc * 0.35
    rim_u8[:, :, :3] = np.clip(np.round(rim_col[None, None, :] * 255.0), 0, 255).astype(np.uint8)
    rim_u8[:, :, 3] = np.clip(np.round(rim_only * 0.82 * 255.0), 0, 255).astype(np.uint8)
    canvas.alpha_composite(Image.fromarray(rim_u8, mode="RGBA"), (0, 0))

    # Composite crisp rim-lit subject
    # Subtle warm-elemental edge rim light on the character's right-facing silhouette
    edge_band = np.clip(glow_blur - subj_arr[:, :, 3], -0.4, 0.0) * (-2.0) * subj_arr[:, :, 3]
    subj_lit = np.clip(subj_arr[:, :, :3] + edge_band[:, :, None] * acc[None, None, :] * 0.32, 0.0, 1.0)
    subj_u8 = np.empty((CUTIN_H, CUTIN_W, 4), dtype=np.uint8)
    subj_u8[:, :, :3] = np.clip(np.round(subj_lit * 255.0), 0, 255).astype(np.uint8)
    subj_u8[:, :, 3] = np.clip(np.round(subj_arr[:, :, 3] * 255.0), 0, 255).astype(np.uint8)
    canvas.alpha_composite(Image.fromarray(subj_u8, mode="RGBA"), (0, 0))

    # Foreground crisp speed-line highlights + glowing slash accents over edge
    fg_u8 = np.zeros((CUTIN_H, CUTIN_W, 4), dtype=np.uint8)
    fg_streak = np.clip(streak_field * _smoothstep(380.0, 560.0, xx), 0.0, 1.0) * banner_mask
    # Bright top/bottom subtle elemental edge trim lines inside the parallelogram
    top_trim = np.exp(-((yy - 6.0) / 1.8) ** 2) * _smoothstep(x_left_edge + 12.0, x_left_edge + 60.0, xx) * (
        1.0 - _smoothstep(x_right_edge - 90.0, x_right_edge - 12.0, xx)
    )
    bot_trim = np.exp(-((yy - (CUTIN_H - 7.0)) / 1.8) ** 2) * _smoothstep(x_left_edge + 12.0, x_left_edge + 60.0, xx) * (
        1.0 - _smoothstep(x_right_edge - 90.0, x_right_edge - 12.0, xx)
    )
    trim_mask = np.clip(top_trim + bot_trim, 0.0, 1.0)
    fg_alpha = np.clip(fg_streak * 0.38 + trim_mask * 0.72, 0.0, 1.0)
    fg_rgb = prim[None, None, :] * (1.0 - trim_mask[:, :, None]) + acc[None, None, :] * trim_mask[:, :, None]
    fg_u8[:, :, :3] = np.clip(np.round(fg_rgb * 255.0), 0, 255).astype(np.uint8)
    fg_u8[:, :, 3] = np.clip(np.round(fg_alpha * 255.0), 0, 255).astype(np.uint8)
    canvas.alpha_composite(Image.fromarray(fg_u8, mode="RGBA"), (0, 0))

    # Final hard corner safety: ensure corners (0,0), (W-1,0), (0,H-1), (W-1,H-1) are strictly alpha=0
    final_arr = np.asarray(canvas, dtype=np.uint8).copy()
    final_arr[:, :, 3] = np.round(final_arr[:, :, 3].astype(np.float32) * banner_mask).astype(np.uint8)
    final_arr[0, :, 3] = 0
    final_arr[-1, :, 3] = 0
    final_arr[:, 0, 3] = 0
    final_arr[:, -1, 3] = 0

    out_path = OUT_DIR / f"cutin_{spec['key']}.png"
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    Image.fromarray(final_arr, mode="RGBA").save(out_path, format="PNG", optimize=True)

    return {
        "key": spec["key"],
        "path": str(out_path),
        "size": [CUTIN_W, CUTIN_H],
        "corner_max_alpha": int(max(final_arr[0, 0, 3], final_arr[0, -1, 3], final_arr[-1, 0, 3], final_arr[-1, -1, 3])),
        "opaque_frac": round(float((final_arr[:, :, 3] > 20).mean()), 3),
    }


def _compose_wide_cutin(spec: Dict[str, Any]) -> Dict[str, Any]:
    """Compose 1120x280 RGBA slanted feathered Cut-in directly from a staged 16:9 gen_raw key-art plate."""
    raw = Image.open(RAW_GEN_DIR / spec["gen_raw"]).convert("RGB")
    y0, y1 = spec["raw_crop_y"]
    cropped = raw.crop((0, y0, raw.width, y1))

    scale = float(CUTIN_H) / float(cropped.height)
    scaled_w = int(round(cropped.width * scale))
    scaled = np.asarray(cropped.resize((scaled_w, CUTIN_H), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0

    dst_x = int(spec["dst_x"])
    canvas_rgb = np.zeros((CUTIN_H, CUTIN_W, 3), dtype=np.float32)

    # Smooth horizontal edge-clamp padding on the left so the slanted left edge never shows a vertical seam
    left_edge_col = np.mean(scaled[:, :8, :], axis=1, keepdims=True)
    if dst_x > 0:
        canvas_rgb[:, :dst_x, :] = left_edge_col

    # Place scaled plate & extend dark atmospheric right-tail smoothly to CUTIN_W
    end_x = min(dst_x + scaled_w, CUTIN_W)
    take_w = end_x - dst_x
    canvas_rgb[:, dst_x:end_x, :] = scaled[:, :take_w, :]

    # Sample rightmost dark gradient profile and crossfade cleanly across x = [end_x - 120 .. CUTIN_W]
    tail_ref = np.median(scaled[:, max(0, scaled_w - 72):, :], axis=1, keepdims=True)
    bg_d = np.array(spec["bg_dark"], dtype=np.float32) / 255.0
    yy, xx = np.mgrid[0:CUTIN_H, 0:CUTIN_W].astype(np.float32)
    ny = yy / float(CUTIN_H - 1)
    x_left_edge = SLANT_PX * (1.0 - ny) + 4.0
    x_right_edge = float(CUTIN_W) - SLANT_PX * ny - 4.0

    right_t = _smoothstep(float(end_x - 110), float(end_x - 4), xx)
    far_t = _smoothstep(float(end_x - 30), float(CUTIN_W - 20), xx)
    tail_rgb = tail_ref * (1.0 - 0.35 * far_t[:, :, None]) + bg_d[None, None, :] * (0.35 * far_t[:, :, None])
    canvas_rgb = canvas_rgb * (1.0 - right_t[:, :, None]) + tail_rgb * right_t[:, :, None]

    # Subtle matching elemental motion streaks + crisp top/bottom trim in the right action lane
    prim = np.array(spec["primary_rgb"], dtype=np.float32) / 255.0
    acc = np.array(spec["accent_rgb"], dtype=np.float32) / 255.0
    rng = np.random.default_rng(int(spec["seed"]))
    streak_field = np.zeros((CUTIN_H, CUTIN_W), dtype=np.float32)
    y_skew = yy + xx * 0.045
    for _ in range(28):
        yc = rng.uniform(18.0, CUTIN_H - 18.0)
        thickness = rng.uniform(1.2, 3.8)
        xc_start = rng.uniform(420.0, 620.0)
        xc_len = rng.uniform(220.0, 500.0)
        intensity = rng.uniform(0.14, 0.38)
        band = np.exp(-((y_skew - yc) / thickness) ** 2) * _smoothstep(xc_start, xc_start + 75.0, xx) * (
            1.0 - _smoothstep(xc_start + xc_len - 100.0, xc_start + xc_len, xx)
        )
        streak_field += band * intensity
    streak_field = np.clip(streak_field, 0.0, 1.0) * _smoothstep(450.0, 620.0, xx)

    # Exact parallelogram envelope matching _R36CutinCanvas & Aren/Baron
    m_left = _smoothstep(x_left_edge, x_left_edge + 24.0, xx)
    m_right = 1.0 - _smoothstep(x_right_edge - 120.0, x_right_edge, xx)
    m_top = _smoothstep(0.0, 9.0, yy)
    m_bot = 1.0 - _smoothstep(CUTIN_H - 10.0, CUTIN_H - 1.0, yy)
    banner_mask = m_left * m_right * m_top * m_bot

    top_trim = np.exp(-((yy - 6.0) / 1.8) ** 2) * _smoothstep(x_left_edge + 12.0, x_left_edge + 60.0, xx) * (
        1.0 - _smoothstep(x_right_edge - 90.0, x_right_edge - 12.0, xx)
    )
    bot_trim = np.exp(-((yy - (CUTIN_H - 7.0)) / 1.8) ** 2) * _smoothstep(x_left_edge + 12.0, x_left_edge + 60.0, xx) * (
        1.0 - _smoothstep(x_right_edge - 90.0, x_right_edge - 12.0, xx)
    )
    trim_mask = np.clip(top_trim + bot_trim, 0.0, 1.0)

    nx_norm = np.clip((xx - x_left_edge) / max(float(CUTIN_W) - SLANT_PX, 1.0), 0.0, 1.0)
    # Keep hero portrait side solid (0.98), feather right dark lane gracefully (0.86 -> 0.36) for HUD overlay
    lane_alpha = 0.98 * (1.0 - 0.56 * _smoothstep(0.46, 0.88, nx_norm)) + 0.22 * streak_field + 0.35 * trim_mask
    final_alpha = banner_mask * np.clip(lane_alpha, 0.0, 1.0)

    final_rgb = np.clip(
        canvas_rgb
        + streak_field[:, :, None] * prim[None, None, :] * 0.42
        + trim_mask[:, :, None] * (prim * 0.45 + acc * 0.55)[None, None, :] * 0.65,
        0.0,
        1.0,
    )

    final_arr = np.empty((CUTIN_H, CUTIN_W, 4), dtype=np.uint8)
    final_arr[:, :, :3] = np.clip(np.round(final_rgb * 255.0), 0, 255).astype(np.uint8)
    final_arr[:, :, 3] = np.clip(np.round(final_alpha * 255.0), 0, 255).astype(np.uint8)
    final_arr[0, :, 3] = 0
    final_arr[-1, :, 3] = 0
    final_arr[:, 0, 3] = 0
    final_arr[:, -1, 3] = 0

    out_path = OUT_DIR / f"cutin_{spec['key']}.png"
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    Image.fromarray(final_arr, mode="RGBA").save(out_path, format="PNG", optimize=True)

    return {
        "key": spec["key"],
        "path": str(out_path),
        "size": [CUTIN_W, CUTIN_H],
        "corner_max_alpha": int(max(final_arr[0, 0, 3], final_arr[0, -1, 3], final_arr[-1, 0, 3], final_arr[-1, -1, 3])),
        "opaque_frac": round(float((final_arr[:, :, 3] > 20).mean()), 3),
    }


def build_qa_sheet(items: List[Dict[str, Any]]) -> None:
    """Save stacked QA preview of all 4 Cut-in banners over a dark battle backdrop."""
    pad = 24
    w = CUTIN_W + pad * 2
    h = 4 * (CUTIN_H + 34) + pad * 2 + 44
    board = Image.new("RGBA", (w, h), (16, 22, 32, 255))

    # Subtle battle gradient backdrop so transparency & feathered edges can be verified clearly
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    rad = np.sqrt(((xx - w * 0.5) / (w * 0.5)) ** 2 + ((yy - h * 0.5) / (h * 0.5)) ** 2)
    bg = np.zeros((h, w, 4), dtype=np.uint8)
    bg[:, :, 0] = np.clip(np.round(28.0 - 12.0 * rad), 10, 40).astype(np.uint8)
    bg[:, :, 1] = np.clip(np.round(38.0 - 14.0 * rad), 14, 52).astype(np.uint8)
    bg[:, :, 2] = np.clip(np.round(54.0 - 18.0 * rad), 20, 72).astype(np.uint8)
    bg[:, :, 3] = 255
    board = Image.fromarray(bg, mode="RGBA")
    draw = ImageDraw.Draw(board)
    font = ImageFont.load_default()
    draw.text((pad, 14), "R36 Dynamic Hero Cut-in Banners (1120x280 Diagonal Feathered RGBA over Dark Battle Backdrop)", fill=(246, 228, 174, 255), font=font)

    for idx, (spec, info) in enumerate(zip(HERO_SPECS, items)):
        oy = 48 + pad + idx * (CUTIN_H + 34)
        cut_im = Image.open(info["path"]).convert("RGBA")
        board.alpha_composite(cut_im, (pad, oy))
        draw.text((pad, oy + CUTIN_H + 6), f"cutin_{spec['key']}.png | {spec['title']} | corner_a={info['corner_max_alpha']} opaque={info['opaque_frac']}", fill=(210, 232, 244, 255), font=font)

    QA_DIR.mkdir(parents=True, exist_ok=True)
    board.save(QA_PATH, format="PNG", optimize=True)


def main() -> int:
    results = [
        _compose_wide_cutin(spec) if "gen_raw" in spec else _compose_hero_cutin(spec)
        for spec in HERO_SPECS
    ]
    for res in results:
        assert res["size"] == [CUTIN_W, CUTIN_H]
        assert res["corner_max_alpha"] == 0, f"Rectangular corner leak on {res['key']}"
        assert 0.30 <= res["opaque_frac"] <= 0.90
    build_qa_sheet(results)
    print(json.dumps({"cutins": results, "qa_path": str(QA_PATH)}, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
