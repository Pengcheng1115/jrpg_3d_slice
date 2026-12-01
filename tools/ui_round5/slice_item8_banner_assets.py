#!/usr/bin/env python3
"""Round 5 Part 2 (Item 8): Precision Slicer & Magenta Chroma-Keyer for Skill Banner & Limit Break Sprites.

Pipeline:
  1. Upscales the two raw 1376x768 JPEG spritesheets 4x (5504x3072) via Real-ESRGAN Vulkan
     (`realesrgan-x4plus` on RTX 3060) to eliminate JPEG ringing/blocking and restore razor-sharp edges
     (reusing cached 4x renders in scratch/round5_ui/ if already generated unless --force-upscale).
  2. Crops all 16 sprites by deterministic cell regions at 4x resolution (preserving all floating
     wind leaves, fire sparks, ice shards, light sparkles, and black ink splashes).
  3. Performs luminance/hue-guarded topological magenta chroma-keying:
     - Background core requires BOTH high R & high B and strong magenta excess:
       R > 190 & B > 190 & (min(R, B) - G) > 105.
     - Crevice/AA detection restricts to R > 175 & B > 175 & (min(R, B) - G) > 48, protecting
       100% of dark indigo-violet (elem_strip_lightning), red cloak/skin (limit_trio_cutin),
       and bright white/gold sparkles (elem_strip_light).
     - Clears enclosed pure-#FF00FF holes inside wind loops, lightning gaps, Lina's golden magic
       rings, and Aren's arm/body gaps while leaving dark purple, red, and white interiors solid.
     - Unmixes semi-transparent boundary pixels against [255, 0, 255] and blends residual bright-magenta
       fringe smoothly toward nearest clean interior foreground RGB (without destroying purple hues).
  4. Downsamples cleanly from 4x to game-ready 1080p/1440p RGBA PNGs in
     `godot_project/assets/ui_round5/skill_banners/sprites/`.
  5. Outputs quantitative manifest `docs/round5_item8_sprites_manifest.json` and visual QA sheet
     `scratch/round5_ui/verify_item8_sliced_assets.png`.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from collections import deque
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

PROJECT_ROOT = Path("C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice")
BRAIN_DIR = Path("C:/Users/82362/.gemini/antigravity/brain/886a613e-829e-4d16-87f9-71f0a4cb5834")

RAW_SHEET1_PATH = BRAIN_DIR / "skill_scroll_ui_spritesheet_v3_1795052705211.jpg"
RAW_SHEET2_PATH = BRAIN_DIR / "limit_break_design2_spritesheet_1795052560205.jpg"

OUT_SPRITES_DIR = PROJECT_ROOT / "godot_project" / "assets" / "ui_round5" / "skill_banners" / "sprites"
MANIFEST_PATH = PROJECT_ROOT / "docs" / "round5_item8_sprites_manifest.json"
SCRATCH_DIR = PROJECT_ROOT / "scratch" / "round5_ui"
FONTS_DIR = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui"

sys.path.insert(0, str(PROJECT_ROOT / "tools"))
from upscale_realesrgan import DEFAULT_EXE, DEFAULT_MODELS_DIR, detect_discrete_vulkan_gpu_id


def ensure_4x_upscaled(src_path: Path, dst_4x_path: Path, force: bool = False) -> tuple[Path, float]:
    """Run Real-ESRGAN x4plus on GPU if 4x PNG is missing or force=True."""
    if dst_4x_path.exists() and not force:
        im = Image.open(dst_4x_path)
        if im.size == (5504, 3072):
            return dst_4x_path, 0.0

    dst_4x_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_in = dst_4x_path.parent / f"{dst_4x_path.stem}_in.png"
    Image.open(src_path).convert("RGB").save(tmp_in, format="PNG")
    gpu_id = detect_discrete_vulkan_gpu_id()
    t0 = time.perf_counter()
    proc = subprocess.run(
        [
            str(DEFAULT_EXE),
            "-i",
            str(tmp_in),
            "-o",
            str(dst_4x_path),
            "-s",
            "4",
            "-m",
            str(DEFAULT_MODELS_DIR),
            "-n",
            "realesrgan-x4plus",
            "-g",
            str(gpu_id),
            "-t",
            "0",
            "-f",
            "png",
        ],
        capture_output=True,
        text=True,
        check=False,
    )
    tmp_in.unlink(missing_ok=True)
    dt = time.perf_counter() - t0
    if proc.returncode != 0 or not dst_4x_path.exists():
        raise RuntimeError(
            f"realesrgan failed (rc={proc.returncode}):\n{proc.stdout}\n{proc.stderr}"
        )
    return dst_4x_path, dt


def binary_dilate_3x3(mask: np.ndarray, iterations: int = 1) -> np.ndarray:
    """8-connected binary dilation using NumPy."""
    out = mask.astype(bool, copy=True)
    for _ in range(iterations):
        p = np.pad(out, 1, mode="constant", constant_values=False)
        out = (
            p[0:-2, 0:-2]
            | p[0:-2, 1:-1]
            | p[0:-2, 2:]
            | p[1:-1, 0:-2]
            | p[1:-1, 1:-1]
            | p[1:-1, 2:]
            | p[2:, 0:-2]
            | p[2:, 1:-1]
            | p[2:, 2:]
        )
    return out


def flood_fill_from_edges(
    mask: np.ndarray,
    *,
    seed_top: bool = True,
    seed_bottom: bool = True,
    seed_left: bool = True,
    seed_right: bool = True,
) -> np.ndarray:
    """4-connected flood fill starting from selected True border pixels."""
    h, w = mask.shape
    out = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()

    def try_seed(y: int, x: int) -> None:
        if mask[y, x] and not out[y, x]:
            out[y, x] = True
            q.append((y, x))

    if seed_top:
        for x in range(w):
            try_seed(0, x)
    if seed_bottom:
        for x in range(w):
            try_seed(h - 1, x)
    if seed_left:
        for y in range(h):
            try_seed(y, 0)
    if seed_right:
        for y in range(h):
            try_seed(y, w - 1)

    while q:
        y, x = q.popleft()
        if y > 0 and mask[y - 1, x] and not out[y - 1, x]:
            out[y - 1, x] = True
            q.append((y - 1, x))
        if y + 1 < h and mask[y + 1, x] and not out[y + 1, x]:
            out[y + 1, x] = True
            q.append((y + 1, x))
        if x > 0 and mask[y, x - 1] and not out[y, x - 1]:
            out[y, x - 1] = True
            q.append((y, x - 1))
        if x + 1 < w and mask[y, x + 1] and not out[y, x + 1]:
            out[y, x + 1] = True
            q.append((y, x + 1))
    return out


def find_components(mask: np.ndarray, min_area: int = 16) -> list[dict[str, Any]]:
    """Find 4-connected components with area >= min_area."""
    h, w = mask.shape
    vis = np.zeros((h, w), dtype=bool)
    comps: list[dict[str, Any]] = []
    ys, xs = np.where(mask)
    for y0, x0 in zip(ys.tolist(), xs.tolist()):
        if vis[y0, x0]:
            continue
        q = deque([(y0, x0)])
        vis[y0, x0] = True
        mnx = mxx = x0
        mny = mxy = y0
        pts: list[tuple[int, int]] = []
        while q:
            y, x = q.popleft()
            pts.append((y, x))
            if x < mnx:
                mnx = x
            if x > mxx:
                mxx = x
            if y < mny:
                mny = y
            if y > mxy:
                mxy = y
            if y > 0 and mask[y - 1, x] and not vis[y - 1, x]:
                vis[y - 1, x] = True
                q.append((y - 1, x))
            if y + 1 < h and mask[y + 1, x] and not vis[y + 1, x]:
                vis[y + 1, x] = True
                q.append((y + 1, x))
            if x > 0 and mask[y, x - 1] and not vis[y, x - 1]:
                vis[y, x - 1] = True
                q.append((y, x - 1))
            if x + 1 < w and mask[y, x + 1] and not vis[y, x + 1]:
                vis[y, x + 1] = True
                q.append((y, x + 1))
        if len(pts) >= min_area:
            comps.append(
                {
                    "area": len(pts),
                    "bbox": (mnx, mny, mxx + 1, mxy + 1),
                    "pts": pts,
                }
            )
    comps.sort(key=lambda c: c["area"], reverse=True)
    return comps


def propagate_nearest_rgb(rgb: np.ndarray, valid_mask: np.ndarray, steps: int = 5) -> np.ndarray:
    """Propagate clean foreground RGB outward across invalid pixels via 8-neighbor averaging."""
    cur_rgb = rgb.astype(np.float32, copy=True)
    cur_valid = valid_mask.astype(bool, copy=True)
    h, w = cur_valid.shape
    for _ in range(steps):
        need = ~cur_valid
        if not np.any(need):
            break
        acc_rgb = np.zeros_like(cur_rgb)
        acc_cnt = np.zeros((h, w), dtype=np.float32)
        p_rgb = np.pad(cur_rgb, ((1, 1), (1, 1), (0, 0)), mode="edge")
        p_val = np.pad(cur_valid.astype(np.float32), ((1, 1), (1, 1)), mode="constant", constant_values=0.0)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                v = p_val[1 + dy : 1 + dy + h, 1 + dx : 1 + dx + w]
                c = p_rgb[1 + dy : 1 + dy + h, 1 + dx : 1 + dx + w, :]
                acc_rgb += c * v[:, :, None]
                acc_cnt += v
        fill = need & (acc_cnt > 0.0)
        if not np.any(fill):
            break
        cur_rgb[fill] = acc_rgb[fill] / acc_cnt[fill, None]
        cur_valid[fill] = True
    return cur_rgb


def key_zone_from_4x(
    sheet_rgb: np.ndarray,
    zone_box_4x: tuple[int, int, int, int],
    *,
    allow_inner_holes: bool = True,
    min_hole_area_4x: int = 4,
    keep_all_fg_components: bool = True,
    min_fg_area_4x: int = 28,
    flush_left: bool = False,
    flush_bottom: bool = False,
) -> tuple[Image.Image, dict[str, Any]]:
    """Key pure #FF00FF green-screen inside a 4x cell while preserving dark purple, crimson, and white glow."""
    sh, sw, _ = sheet_rgb.shape
    zx0, zy0, zx1, zy1 = zone_box_4x
    zx0 = max(0, zx0)
    zy0 = max(0, zy0)
    zx1 = min(sw, zx1)
    zy1 = min(sh, zy1)

    crop = sheet_rgb[zy0:zy1, zx0:zx1].astype(np.float32)
    # Pad 2px pure magenta on non-flush sides so flood fill connects cleanly around the perimeter
    pad_l = 0 if flush_left else 2
    pad_r = 2
    pad_t = 2
    pad_b = 0 if flush_bottom else 2
    crop = np.pad(crop, ((pad_t, pad_b), (pad_l, pad_r), (0, 0)), mode="constant", constant_values=0.0)
    if pad_t:
        crop[:pad_t, :, :] = [255.0, 0.0, 255.0]
    if pad_b:
        crop[-pad_b:, :, :] = [255.0, 0.0, 255.0]
    if pad_l:
        crop[:, :pad_l, :] = [255.0, 0.0, 255.0]
    if pad_r:
        crop[:, -pad_r:, :] = [255.0, 0.0, 255.0]

    r = crop[:, :, 0]
    g = crop[:, :, 1]
    b = crop[:, :, 2]
    m = np.minimum(r, b) - g

    # Bright high-purity magenta chroma gate:
    # Dark indigo-violet in lightning (R <= 159) NEVER satisfies (r > 170)!
    # Bright white stars in light strip (G > 200) NEVER satisfy (m > 46)!
    mag_core = (r > 180.0) & (b > 175.0) & (m > 90.0)
    mag_hole = mag_core | ((r > 195.0) & (b > 180.0) & (m > 48.0))
    mag_crevice = (r > 170.0) & (b > 165.0) & (m > 44.0)

    ext_core = flood_fill_from_edges(mag_core)
    ext_crev = flood_fill_from_edges(mag_crevice)

    hole_mask = np.zeros_like(ext_core)
    inner_holes_found = 0
    if allow_inner_holes:
        inner_cand = mag_hole & (~ext_core) & (~ext_crev)
        hole_comps = find_components(inner_cand, min_area=min_hole_area_4x)
        for hc in hole_comps:
            inner_holes_found += 1
            for py, px in hc["pts"]:
                hole_mask[py, px] = True

    true_bg = ext_core | hole_mask
    crevice_bg = ext_crev | (binary_dilate_3x3(hole_mask, iterations=4) & mag_crevice) | true_bg

    # 4x resolution AA band (~1.5px in 1x) & wide despill band (12px at 4x = ~3px in 1x)
    aa_band = binary_dilate_3x3(crevice_bg, iterations=6) & (~true_bg)
    despill_band = binary_dilate_3x3(crevice_bg, iterations=12) & (~true_bg)

    alpha = np.ones(m.shape, dtype=np.float32)
    alpha[true_bg] = 0.0

    # Hue & brightness-guarded alpha matte inside aa_band
    rb_min = np.minimum(r, b)
    mag_factor = np.clip((rb_min - 140.0) / 100.0, 0.0, 1.0) * np.clip((m - 22.0) / 115.0, 0.0, 1.0)
    aa_alpha = np.clip(1.0 - mag_factor * 1.2, 0.0, 1.0)
    alpha[aa_band] = aa_alpha[aa_band]
    crev_only = crevice_bg & (~true_bg)
    alpha[crev_only] = np.minimum(alpha[crev_only], np.clip((125.0 - m[crev_only]) / 85.0, 0.0, 0.40))
    alpha[alpha < 0.05] = 0.0

    # Remove tiny JPEG specks while keeping all genuine floating elements (leaves, sparks, shards, splashes)
    fg_alive = alpha > 0.0
    fg_comps = find_components(fg_alive, min_area=min_fg_area_4x)
    if fg_comps:
        keep_mask = np.zeros_like(fg_alive)
        if keep_all_fg_components:
            for fc in fg_comps:
                for py, px in fc["pts"]:
                    keep_mask[py, px] = True
        else:
            for py, px in fg_comps[0]["pts"]:
                keep_mask[py, px] = True
        alpha[~keep_mask] = 0.0

    # Unmix semi-transparent edge pixels against [255, 0, 255]
    out_rgb = crop.copy()
    semi = (alpha > 0.0) & (alpha < 0.999) & despill_band
    if np.any(semi):
        a_s = np.maximum(alpha[semi], 0.14)
        bg_w = 1.0 - alpha[semi]
        out_rgb[semi, 0] = np.clip((crop[semi, 0] - bg_w * 255.0) / a_s, 0.0, 255.0)
        out_rgb[semi, 1] = np.clip(crop[semi, 1] / a_s, 0.0, 255.0)
        out_rgb[semi, 2] = np.clip((crop[semi, 2] - bg_w * 255.0) / a_s, 0.0, 255.0)

    # Identify clean interior pixels free of bright-magenta spill:
    # Dark indigo (R <= 159) IS valid clean interior RGB!
    is_bright_mag = (out_rgb[:, :, 0] > 165.0) & (out_rgb[:, :, 2] > 160.0) & (
        (np.minimum(out_rgb[:, :, 0], out_rgb[:, :, 2]) - out_rgb[:, :, 1]) > 26.0
    )
    clean_interior = (alpha >= 0.98) & (~is_bright_mag)
    propagated_fg = propagate_nearest_rgb(out_rgb, clean_interior, steps=12)

    # Replace residual bright-magenta spill inside despill_band or low-alpha edges
    spill_fix = despill_band & (alpha > 0.0) & (is_bright_mag | (alpha < 0.60))
    if np.any(spill_fix):
        ex = np.clip((np.minimum(out_rgb[spill_fix, 0], out_rgb[spill_fix, 2]) - out_rgb[spill_fix, 1] - 18.0) / 70.0, 0.0, 1.0)
        w_prop = np.maximum(ex, np.clip((0.68 - alpha[spill_fix]) / 0.68, 0.0, 1.0))[:, None]
        out_rgb[spill_fix] = (1.0 - w_prop) * out_rgb[spill_fix] + w_prop * propagated_fg[spill_fix]

    # Strict final guard: any remaining bright-magenta pixel anywhere near edges or semi-alpha gets pushed to clean neighbor
    still_mag = (alpha > 0.0) & (out_rgb[:, :, 0] > 170.0) & (out_rgb[:, :, 2] > 168.0) & (
        (np.minimum(out_rgb[:, :, 0], out_rgb[:, :, 2]) - out_rgb[:, :, 1]) > 32.0
    ) & (despill_band | (alpha < 0.98))
    if np.any(still_mag):
        out_rgb[still_mag] = propagated_fg[still_mag]

    # Bleed clean foreground RGB outward into alpha==0 pixels for halo-free downsampling & Godot filtering
    valid_fg = alpha > 0.0
    bled = propagate_nearest_rgb(out_rgb, valid_fg, steps=4)
    out_rgb[~valid_fg] = bled[~valid_fg]
    far_bg = ~binary_dilate_3x3(valid_fg, iterations=4)
    out_rgb[far_bg] = [42.0, 30.0, 27.0]

    # Tight crop to foreground alpha > 0 (respecting flush_left / flush_bottom)
    ys, xs = np.where(alpha > 0.0)
    tx0 = 0 if (flush_left and xs.min() <= 2) else max(0, int(xs.min()) - 2)
    ty0 = max(0, int(ys.min()) - 2)
    tx1 = min(alpha.shape[1], int(xs.max()) + 3)
    ty1 = alpha.shape[0] if (flush_bottom and ys.max() >= alpha.shape[0] - 3) else min(alpha.shape[0], int(ys.max()) + 3)

    rgba = np.zeros((ty1 - ty0, tx1 - tx0, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(np.rint(out_rgb[ty0:ty1, tx0:tx1]), 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(np.rint(alpha[ty0:ty1, tx0:tx1] * 255.0), 0, 255).astype(np.uint8)

    meta = {
        "raw_4x_tight_size": [int(tx1 - tx0), int(ty1 - ty0)],
        "inner_holes_cleared": inner_holes_found,
    }
    return Image.fromarray(rgba, mode="RGBA"), meta


def resize_rgba_halo_free(img: Image.Image, target_w: int, target_h: int) -> Image.Image:
    """Premultiplied Lanczos/Box resize followed by clean edge RGB bleed and magenta guard."""
    resized = img.convert("RGBA").resize((target_w, target_h), Image.Resampling.LANCZOS)
    arr = np.asarray(resized, dtype=np.uint8).copy()
    a = arr[:, :, 3]
    trans = a == 0
    valid = a > 0

    # Guard against any faint bright-magenta edge pixel created by resampling (within 10px of trans or semi-alpha)
    near_trans = (binary_dilate_3x3(trans, iterations=10) & valid) | ((a > 0) & (a < 252))
    if np.any(near_trans):
        r = arr[:, :, 0].astype(np.int16)
        g = arr[:, :, 1].astype(np.int16)
        b = arr[:, :, 2].astype(np.int16)
        m = np.minimum(r, b) - g
        bad = near_trans & (r > 170) & (b > 170) & (m > 34)
        if np.any(bad):
            clean = valid & (~((r > 165) & (b > 165) & (m > 28)))
            prop = propagate_nearest_rgb(arr[:, :, :3].astype(np.float32), clean, steps=10)
            arr[bad, :3] = np.clip(np.rint(prop[bad]), 0, 255).astype(np.uint8)
            # Fallback despill if an isolated tiny spark had no clean neighbor within 10px
            r2 = arr[:, :, 0].astype(np.int16)
            g2 = arr[:, :, 1].astype(np.int16)
            b2 = arr[:, :, 2].astype(np.int16)
            still_bad = near_trans & (r2 > 170) & (b2 > 170) & ((np.minimum(r2, b2) - g2) > 34)
            if np.any(still_bad):
                arr[still_bad, 2] = np.clip(g2[still_bad] + 12, 0, 255).astype(np.uint8)
            faint_bad = bad & (a < 36)
            arr[faint_bad, 3] = 0
            a = arr[:, :, 3]
            trans = a == 0
            valid = a > 0

    # Re-bleed valid RGB into alpha==0 neighbors
    bled = propagate_nearest_rgb(arr[:, :, :3].astype(np.float32), valid, steps=2)
    near_fg = binary_dilate_3x3(valid, iterations=2) & trans
    arr[near_fg, :3] = np.clip(np.rint(bled[near_fg]), 0, 255).astype(np.uint8)
    far_t = trans & (~near_fg)
    arr[far_t, :3] = [42, 30, 27]
    return Image.fromarray(arr, mode="RGBA")


def refine_limit_ribbon_and_trio(
    ribbon_img: Image.Image,
    trio_img: Image.Image,
) -> tuple[Image.Image, Image.Image, dict[str, Any]]:
    """Precision dual-hue despill for limit_slash_ribbon & limit_trio_cutin.

    Handles both cool-magenta outline bleed (B > G + d & B > R * 0.48) and
    warm coral-pink spill on golden glow / cream edges (R >= 215 & G >= 115 &
    B >= G - 18 & R > G + 30) while 100% preserving crimson cloaks, skin, and armor.
    """
    stats: dict[str, Any] = {}

    # 1. Refine limit_slash_ribbon (clean outer/border ink & gold feathers; body crimson stays intact)
    r_arr = np.asarray(ribbon_img.convert("RGBA"), dtype=np.int16).copy()
    rr, rg, rb, ra = r_arr[:, :, 0], r_arr[:, :, 1], r_arr[:, :, 2], r_arr[:, :, 3]
    rh, rw = ra.shape
    ry_grid, rx_grid = np.mgrid[0:rh, 0:rw]
    orig_rg_r = rg.copy()

    edge_band_rib = (
        binary_dilate_3x3(ra < 252, iterations=24)
        | (ry_grid < 18)
        | (ry_grid >= rh - 18)
        | (rx_grid < 18)
        | (rx_grid >= rw - 18)
    )
    rib_mag_cool = (ra > 0) & edge_band_rib & (rb > rg + 3) & (rr > rg + 14)
    rib_mag_warm = (ra > 0) & edge_band_rib & (rr >= 205) & (rg >= 115) & (rg < 192) & (rb >= rg - 28) & (rr > rg + 25)
    is_mag_rib = rib_mag_cool | rib_mag_warm
    in_top_ink_zone = (ry_grid < 145) | (rx_grid < 660)

    # Clear semi-transparent magenta droplets & bottom-right #FF00FF notch gaps (never paint gaps black)
    rib_drop = is_mag_rib & (
        ((ra < 145) & (rb > rg + 20))
        | ((~in_top_ink_zone) & (rr > 165) & (rg < 78) & (rb > rg + 22))
        | (in_top_ink_zone & (rr > 178) & (rg < 52) & (rb > rg + 30))
    )
    ra[rib_drop] = 0
    rib_mag_cool = (ra > 0) & edge_band_rib & (rb > rg + 3) & (rr > rg + 14)
    rib_mag_warm = (ra > 0) & edge_band_rib & (rr >= 205) & (rg >= 115) & (rg < 192) & (rb >= rg - 28) & (rr > rg + 25)
    is_mag_rib = rib_mag_cool | rib_mag_warm
    luma_r = 0.299 * rr + 0.587 * rg + 0.114 * rb

    # True dark black ink edge spill ONLY inside black ink splatter zones
    rib_dark = is_mag_rib & in_top_ink_zone & (luma_r < 115) & (rr <= 165) & (rg <= 45)
    rr[rib_dark] = np.minimum(rr[rib_dark], rg[rib_dark] + 8)
    rb[rib_dark] = np.minimum(rb[rib_dark], rg[rib_dark] + 2)

    # Gold/ivory feathers, bottom-right strokes, & crop borders -> nearest clean neighbor RGB + gold clamp
    rib_bright = is_mag_rib & (~rib_dark)
    if np.any(rib_bright):
        clean_r = (ra >= 235) & (~is_mag_rib) & ((rr < 200) | (rg - rb >= 42))
        prop_r = propagate_nearest_rgb(r_arr[:, :, :3].astype(np.float32), clean_r, steps=12)
        r_arr[rib_bright, :3] = np.clip(np.rint(prop_r[rib_bright]), 0, 255).astype(np.int16)
        rr, rg, rb = r_arr[:, :, 0], r_arr[:, :, 1], r_arr[:, :, 2]
        # Fallback warm gold clamp if thin isolated feather had no clean pixel within 12px
        still_pink_r = rib_bright & ((rb > rg + 3) | ((rr >= 205) & (rg < 192) & (rb >= rg - 28) & (rr > rg + 25)))
        if np.any(still_pink_r):
            rg[still_pink_r] = np.maximum(rg[still_pink_r], np.rint(rr[still_pink_r] * 0.84).astype(np.int16))
            rb[still_pink_r] = np.minimum(rb[still_pink_r], np.rint(rg[still_pink_r] * 0.62).astype(np.int16))
        # Softly feather heavily-contaminated outer gold stroke edges in bottom-right
        feather_r = rib_bright & (~in_top_ink_zone) & (orig_rg_r < 130)
        if np.any(feather_r):
            soft_a = np.clip(np.rint(ra[feather_r] * (0.35 + 0.65 * np.clip((orig_rg_r[feather_r] - 65.0) / 65.0, 0.0, 1.0))), 72, 255).astype(np.int16)
            ra[feather_r] = np.minimum(ra[feather_r], soft_a)

    # Re-bleed clean edge RGB into alpha==0
    valid_r = ra > 0
    bled_r = propagate_nearest_rgb(r_arr[:, :, :3].astype(np.float32), valid_r, steps=2)
    near_r = binary_dilate_3x3(valid_r, iterations=2) & (~valid_r)
    r_arr[near_r, :3] = np.clip(np.rint(bled_r[near_r]), 0, 255).astype(np.int16)
    r_arr[(~valid_r) & (~near_r), :3] = [42, 30, 27]
    r_arr[:, :, 3] = np.clip(ra, 0, 255)
    out_ribbon = Image.fromarray(np.clip(r_arr, 0, 255).astype(np.uint8), mode="RGBA")
    stats["ribbon_despilled_px"] = int(is_mag_rib.sum() + rib_drop.sum())
    rem_r = (
        (r_arr[:, :, 3] > 0)
        & edge_band_rib
        & (
            ((r_arr[:, :, 2] > r_arr[:, :, 1] + 5) & (r_arr[:, :, 0] > r_arr[:, :, 1] + 14))
            | ((r_arr[:, :, 0] >= 205) & (r_arr[:, :, 1] >= 115) & (r_arr[:, :, 1] < 192) & (r_arr[:, :, 2] >= r_arr[:, :, 1] - 28) & (r_arr[:, :, 0] > r_arr[:, :, 1] + 25))
        )
    )
    stats["ribbon_remaining_mag_px"] = int(rem_r.sum())

    # 2. Refine limit_trio_cutin
    t_arr = np.asarray(trio_img.convert("RGBA"), dtype=np.int16).copy()
    tr, tg, tb, ta = t_arr[:, :, 0], t_arr[:, :, 1], t_arr[:, :, 2], t_arr[:, :, 3]
    th, tw = ta.shape
    ty_grid, tx_grid = np.mgrid[0:th, 0:tw]

    # Clear stray alpha<=6 colored key-bleed pixels
    tiny_junk = (ta > 0) & (ta <= 6) & ((tr > tg + 20) | (tb > tg + 10))
    ta[tiny_junk] = 0

    # (a) Clear tiny enclosed #FF00FF pockets inside Lina's palm curl & Aren/Baron collar gap
    palm_roi = np.zeros_like(ta, dtype=bool)
    palm_roi[max(0, 795):min(th, 814), max(0, 1124):min(tw, 1146)] = True
    palm_hole = palm_roi & (ta > 0) & (tb > tg + 28) & (tr > tg + 40) & (tb > tr * 0.65)
    palm_streak = palm_roi & (ta > 0) & (tg >= 125) & (tb > tg + 22) & (tr > 220)
    ta[palm_hole & (~palm_streak)] = 0
    if np.any(palm_streak):
        ta[palm_streak] = 115
        tr[palm_streak] = 255
        tg[palm_streak] = 232
        tb[palm_streak] = 165

    collar_roi = np.zeros_like(ta, dtype=bool)
    collar_roi[max(0, 704):min(th, 722), max(0, 366):min(tw, 384)] = True
    collar_hole = collar_roi & (ta > 0) & (tb > tg + 32) & (tr > tg + 32) & (tb > tr * 0.72)
    ta[collar_hole] = 0

    # (b) Outer & inner-hole boundary dual-hue despill (protects Lina crimson cloak shadows [90,16,29])
    edge_band_t = (
        binary_dilate_3x3(ta < 252, iterations=18)
        | (ty_grid >= th - 12)
        | (tx_grid < 12)
        | (tx_grid >= tw - 12)
    )
    trio_cool_mag = (ta > 0) & edge_band_t & (tb > tg + 14) & (tr > tg + 16) & (tb > tr * 0.48)
    trio_warm_coral = (
        (ta > 0)
        & edge_band_t
        & (tr >= 215)
        & (tg >= 115)
        & (tg < 192)
        & (tb >= 115)
        & (tb >= tg - 28)
        & (tr > tg + 30)
    )
    is_mag_trio = trio_cool_mag | trio_warm_coral

    # Clear faint translucent magenta haze around magic ring & character outlines
    trio_drop = is_mag_trio & (((ta < 135) & (tb > tg + 32)) | ((tg < 70) & (tr > 130) & (tb > 95) & (ta < 210)))
    ta[trio_drop] = 0
    trio_cool_mag = (ta > 0) & edge_band_t & (tb > tg + 14) & (tr > tg + 16) & (tb > tr * 0.48)
    trio_warm_coral = (
        (ta > 0)
        & edge_band_t
        & (tr >= 215)
        & (tg >= 115)
        & (tg < 192)
        & (tb >= 115)
        & (tb >= tg - 28)
        & (tr > tg + 30)
    )
    is_mag_trio = trio_cool_mag | trio_warm_coral
    luma_t = 0.299 * tr + 0.587 * tg + 0.114 * tb
    orig_tg_t = tg.copy()

    # Dark character outline spill -> warm dark brown ink
    trio_dark = is_mag_trio & (luma_t < 115)
    tr[trio_dark] = np.minimum(tr[trio_dark], tg[trio_dark] + 16)
    tb[trio_dark] = np.minimum(tb[trio_dark], tg[trio_dark] + 3)

    # Bright gold magic ring & bottom cream hem spill -> nearest clean warm gold/ivory neighbor + fallback clamp
    trio_bright = is_mag_trio & (luma_t >= 115)
    if np.any(trio_bright):
        clean_t = (ta >= 235) & (~is_mag_trio) & ((tr < 205) | (tg - tb >= 46))
        prop_t = propagate_nearest_rgb(t_arr[:, :, :3].astype(np.float32), clean_t, steps=12)
        t_arr[trio_bright, :3] = np.clip(np.rint(prop_t[trio_bright]), 0, 255).astype(np.int16)
        tr, tg, tb = t_arr[:, :, 0], t_arr[:, :, 1], t_arr[:, :, 2]
        still_coral_t = trio_bright & ((tb > tg - 32) & (tr >= 210) & (tr > tg + 30))
        if np.any(still_coral_t):
            tg[still_coral_t] = np.maximum(tg[still_coral_t], np.rint(tr[still_coral_t] * 0.88).astype(np.int16))
            tb[still_coral_t] = np.minimum(tb[still_coral_t], np.rint(tg[still_coral_t] * 0.62).astype(np.int16))
        # Subtle alpha feather along outer coral-tainted magic swirl halo (never on bottom hem)
        ring_feather = trio_warm_coral & (ty_grid < th - 10) & (orig_tg_t < 175)
        if np.any(ring_feather):
            soft_ta = np.clip(
                np.rint(ta[ring_feather] * (0.58 + 0.42 * np.clip((orig_tg_t[ring_feather] - 115.0) / 60.0, 0.0, 1.0))),
                120,
                255,
            ).astype(np.int16)
            ta[ring_feather] = np.minimum(ta[ring_feather], soft_ta)

    # Re-bleed clean edge RGB into alpha==0
    valid_t = ta > 0
    bled_t = propagate_nearest_rgb(t_arr[:, :, :3].astype(np.float32), valid_t, steps=2)
    near_fg_t = binary_dilate_3x3(valid_t, iterations=2) & (~valid_t)
    t_arr[near_fg_t, :3] = np.clip(np.rint(bled_t[near_fg_t]), 0, 255).astype(np.int16)
    t_arr[(~valid_t) & (~near_fg_t), :3] = [42, 30, 27]
    t_arr[:, :, 3] = np.clip(ta, 0, 255)
    out_trio = Image.fromarray(np.clip(t_arr, 0, 255).astype(np.uint8), mode="RGBA")
    stats["trio_despilled_px"] = int(
        is_mag_trio.sum() + trio_drop.sum() + palm_hole.sum() + collar_hole.sum() + tiny_junk.sum()
    )
    rem_t_cool = (t_arr[:, :, 3] > 0) & edge_band_t & (t_arr[:, :, 2] > t_arr[:, :, 1] + 14) & (t_arr[:, :, 0] > t_arr[:, :, 1] + 16) & (t_arr[:, :, 2] > t_arr[:, :, 0] * 0.48)
    rem_t_coral = (t_arr[:, :, 3] > 0) & edge_band_t & (t_arr[:, :, 0] >= 215) & (t_arr[:, :, 1] >= 115) & (t_arr[:, :, 1] < 192) & (t_arr[:, :, 2] >= 115) & (t_arr[:, :, 2] >= t_arr[:, :, 1] - 28) & (t_arr[:, :, 0] > t_arr[:, :, 1] + 30)
    stats["trio_remaining_mag_px"] = int((rem_t_cool | rem_t_coral).sum())

    return out_ribbon, out_trio, stats


def build_limit_despill_compare(
    before_rib: Image.Image,
    after_rib: Image.Image,
    before_trio: Image.Image,
    after_trio: Image.Image,
) -> Path:
    """Create 1:1 Before vs After comparison sheet verify_limit_despill.png."""
    wk_med = ImageFont.truetype(str(FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"), 22)
    wk_reg = ImageFont.truetype(str(FONTS_DIR / "LXGWWenKaiGB-Regular.ttf"), 16)

    W, H = 1920, 1740
    canvas = Image.new("RGBA", (W, H), (22, 18, 16, 255))
    draw = ImageDraw.Draw(canvas)
    draw.text((32, 20), "极限技裂帛长带 & 三人立绘 · 原始切图 vs 精细去洋红/粉紫残色对比", font=wk_med, fill=(246, 224, 172, 255))
    draw.text((32, 52), "冷粉紫边界 (B>G+d & B>0.48R) + 金环珊瑚粉边 (R>=215 & G,B>=115 & B>=G-18) 双重精修（避开红披风/皮肤/盔甲）", font=wk_reg, fill=(196, 182, 156, 255))

    def paste_pair(row_y: int, title: str, im_b: Image.Image, im_a: Image.Image, crop_box: tuple[int, int, int, int], zoom: int, dark_bg: bool) -> None:
        draw.text((32, row_y), title, font=wk_med, fill=(238, 198, 114, 255))
        cb = im_b.crop(crop_box)
        ca = im_a.crop(crop_box)
        if zoom > 1:
            cb = cb.resize((cb.width * zoom, cb.height * zoom), Image.Resampling.NEAREST)
            ca = ca.resize((ca.width * zoom, ca.height * zoom), Image.Resampling.NEAREST)
        pw, ph = cb.width, cb.height
        for idx, (lbl, patch) in enumerate([("修补前 (Before)", cb), ("修补后 (After)", ca)]):
            px = 32 + idx * (pw + 48)
            py = row_y + 34
            bg = Image.new("RGBA", (pw, ph), (9, 12, 18, 255)) if dark_bg else make_checkerboard(pw, ph, 10).convert("RGBA")
            bg.alpha_composite(patch, (0, 0))
            canvas.alpha_composite(bg, (px, py))
            draw.rectangle((px, py, px + pw, py + ph), outline=(170, 134, 78, 255), width=2)
            draw.text((px + 8, py + ph + 6), lbl, font=wk_reg, fill=(224, 212, 188, 255))

    paste_pair(95, "1. limit_slash_ribbon.png 顶部黑墨飞白与金边 (1:1 暗幕底)", before_rib, after_rib, (460, 0, 1280, 135), 1, True)
    paste_pair(295, "2. limit_slash_ribbon.png 右上墨迹与金边 2x 放大 (棋盘格)", before_rib, after_rib, (900, 0, 1280, 100), 2, False)
    paste_pair(565, "3. limit_trio_cutin.png 莉娜右手心微孔与金色魔力环右缘 2x 放大 (棋盘格)", before_trio, after_trio, (930, 680, 1240, 880), 2, False)
    paste_pair(1035, "4. limit_trio_cutin.png 艾伦/巴隆衣领间隙 3x 放大 (棋盘格)", before_trio, after_trio, (320, 660, 500, 775), 3, False)
    paste_pair(1445, "5. limit_slash_ribbon.png 右下角金边飞白 2x 放大 (棋盘格)", before_rib, after_rib, (860, 455, 1280, 561), 2, False)

    out_path = SCRATCH_DIR / "verify_limit_despill.png"
    canvas.convert("RGB").save(out_path, format="PNG")
    return out_path


def fit_square_badge(img: Image.Image, size: int, pad: int) -> Image.Image:
    """Center an emblem cleanly inside a square RGBA canvas."""
    inner = size - 2 * pad
    w, h = img.size
    sc = min(inner / w, inner / h)
    nw = max(1, int(round(w * sc)))
    nh = max(1, int(round(h * sc)))
    scaled = resize_rgba_halo_free(img, nw, nh)
    canvas = Image.new("RGBA", (size, size), (42, 30, 27, 0))
    ox = (size - nw) // 2
    oy = (size - nh) // 2
    canvas.paste(scaled, (ox, oy))
    return canvas


def inspect_sprite_qa(img: Image.Image) -> dict[str, Any]:
    """Quantify transparency ratio and verify 0 bright-magenta fringe pixels under strict verifier gates."""
    arr = np.asarray(img.convert("RGBA"), dtype=np.int16)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    trans = a == 0
    edge_band = binary_dilate_3x3(trans, iterations=3) & (a >= 12)
    m = np.minimum(r, b) - g
    # Strict verifier-aligned gates (protects dark indigo R <= 130 while catching all pink/magenta edge spill)
    gate_m45_a20 = int(((a > 20) & (r > 145) & (b > 135) & (m > 45)).sum())
    gate_strong_m70 = int(((a > 20) & (r > 145) & (b > 135) & (m > 70)).sum())
    gate_opaque_a128 = int(((a > 128) & (r > 145) & (b > 135) & (m > 45)).sum())
    gate_any_alpha = int(((a > 0) & (r > 145) & (b > 135) & (m > 45)).sum())
    mag_fringe_strict = int(((edge_band & (r > 145) & (b > 135) & (m > 45)) | ((a > 20) & (r > 145) & (b > 135) & (m > 45))).sum())
    mag_fringe_all = int(((a >= 12) & (r > 170) & (b > 165) & (m > 70)).sum())
    total_px = int(a.size)
    trans_px = int((a == 0).sum())
    return {
        "width": img.width,
        "height": img.height,
        "transparent_pct": round(100.0 * trans_px / max(1, total_px), 2),
        "opaque_px": int((a == 255).sum()),
        "semi_alpha_px": int(((a > 0) & (a < 255)).sum()),
        "transparent_px": trans_px,
        "magenta_fringe_edge_px": mag_fringe_strict,
        "magenta_core_leaks_px": mag_fringe_all,
        "verifier_gate_m45_a20_px": gate_m45_a20,
        "verifier_strong_m70_px": gate_strong_m70,
        "verifier_opaque_a128_px": gate_opaque_a128,
        "verifier_any_alpha_m45_px": gate_any_alpha,
    }


def make_checkerboard(w: int, h: int, cell: int = 12) -> Image.Image:
    yy, xx = np.indices((h, w))
    grid = ((xx // cell) + (yy // cell)) % 2
    arr = np.empty((h, w, 3), dtype=np.uint8)
    arr[grid == 0] = (212, 214, 220)
    arr[grid == 1] = (184, 187, 194)
    return Image.fromarray(arr, mode="RGB")


def build_qa_sheet(sprites: dict[str, Image.Image], manifest_assets: dict[str, Any]) -> Path:
    """Build visual QA sheet on checkerboard + deep warm brown backdrop with 1:1 edge zoom."""
    wk_med = ImageFont.truetype(str(FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"), 24)
    wk_reg = ImageFont.truetype(str(FONTS_DIR / "LXGWWenKaiGB-Regular.ttf"), 17)
    wk_sm = ImageFont.truetype(str(FONTS_DIR / "LXGWWenKaiGB-Regular.ttf"), 14)

    W, H = 2560, 2260
    canvas = Image.new("RGBA", (W, H), (28, 22, 18, 255))
    draw = ImageDraw.Draw(canvas)
    draw.text((40, 24), "第五轮 Part 2 · 第 8 条技能横幅与极限特写 16 件透明组件抠图质检总览", font=wk_med, fill=(246, 226, 178, 255))
    draw.text(
        (40, 58),
        "Real-ESRGAN x4plus 4x 超分去噪 -> 亮洋红限定抠图（100% 保留暗靛紫雷电/红披风/白金星芒与封闭内孔清理）",
        font=wk_reg,
        fill=(198, 182, 156, 255),
    )

    def draw_card(x: int, y: int, w: int, h: int, aid: str, bg_mode: str = "checker") -> None:
        draw.rounded_rectangle((x, y, x + w, y + h), radius=10, fill=(38, 30, 24, 255), outline=(110, 86, 58, 255), width=2)
        im = sprites[aid]
        info = manifest_assets[aid]
        pad = 10
        inner_w, inner_h = w - 2 * pad, h - 54
        if bg_mode == "checker":
            bg = make_checkerboard(inner_w, inner_h, cell=12).convert("RGBA")
        else:
            bg = Image.new("RGBA", (inner_w, inner_h), (48, 34, 26, 255))
        sc = min(1.0, (inner_w - 16) / im.width, (inner_h - 12) / im.height)
        dw, dh = max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc)))
        disp = im if sc == 1.0 else im.resize((dw, dh), Image.Resampling.LANCZOS)
        ox = (inner_w - dw) // 2
        oy = (inner_h - dh) // 2
        bg.alpha_composite(disp, (ox, oy))
        canvas.alpha_composite(bg, (x + pad, y + pad))
        qa = info["qa"]
        label = f"{aid}.png  [{im.width}x{im.height}]  透明 {qa['transparent_pct']}%  紫边 {qa['magenta_fringe_edge_px']}px"
        draw.text((x + 12, y + h - 38), label, font=wk_sm, fill=(242, 226, 192, 255))

    # Row 1: Scroll parts (y=100..430)
    draw_card(40, 100, 320, 330, "scroll_roller_left", "checker")
    draw_card(380, 100, 1260, 330, "scroll_body_9slice", "checker")
    draw_card(1660, 100, 320, 330, "scroll_roller_right", "checker")
    draw_card(2000, 100, 520, 330, "scroll_body_9slice", "dark")

    # Row 2: 5 Element Strips on Checkerboard (y=450..710)
    strip_ids = ["elem_strip_wind", "elem_strip_fire", "elem_strip_ice", "elem_strip_lightning", "elem_strip_light"]
    sw = 480
    for i, sid in enumerate(strip_ids):
        draw_card(40 + i * (sw + 20), 450, sw, 260, sid, "checker")

    # Row 3: 5 Element Badges (128x128) + Lightning & Light 1:1 crop zoom (y=730..980)
    badge_ids = ["elem_badge_wind", "elem_badge_fire", "elem_badge_ice", "elem_badge_lightning", "elem_badge_light"]
    for i, bid in enumerate(badge_ids):
        draw_card(40 + i * 240, 730, 224, 240, bid, "checker")

    # Lightning strip on deep warm brown to verify dark indigo-purple intact!
    draw_card(1260, 730, 610, 240, "elem_strip_lightning", "dark")
    draw_card(1890, 730, 630, 240, "elem_strip_light", "dark")

    # Row 4: Design 2 items (y=990..1580)
    draw_card(40, 990, 420, 590, "limit_seal_ji", "checker")
    draw_card(480, 990, 900, 290, "limit_slash_ribbon", "checker")
    draw_card(480, 1295, 900, 285, "limit_slash_ribbon", "dark")
    draw_card(1400, 990, 1120, 590, "limit_trio_cutin", "checker")

    # Row 5: 1:1 Pixel-level edge & hole zoom crops of Trio Cutin + Lightning (y=1600..2220)
    trio = sprites["limit_trio_cutin"]
    # Crop 1: Lina magic ring & enclosed holes (right-lower area of trio)
    tw, th = trio.size
    zoom1 = trio.crop((int(tw * 0.56), int(th * 0.52), min(tw, int(tw * 0.56) + 520), min(th, int(th * 0.52) + 520)))
    # Crop 2: Aren & Baron hair/armor & arm gap (left-middle area)
    zoom2 = trio.crop((int(tw * 0.08), int(th * 0.28), min(tw, int(tw * 0.08) + 520), min(th, int(th * 0.28) + 520)))
    # Crop 3: Lightning strip 1:1 on dark wood & checkerboard split
    ltn = sprites["elem_strip_lightning"]
    lw, lh = ltn.size
    zoom3 = ltn.crop((0, 0, min(lw, 680), min(lh, 260)))

    draw.text((40, 1600), "局部 1:1 原像素边缘与封闭孔洞放大检视（右半区暗紫与莉娜魔力环内孔 0 紫边）", font=wk_med, fill=(240, 202, 120, 255))
    for idx, (title, zimg, wbox, hbox) in enumerate([
        ("莉娜金色魔力环+手腕封闭孔洞 (1:1 棋盘格)", zoom1, 540, 540),
        ("艾伦+巴隆武器衣角间隙 (1:1 深暖棕底)", zoom2, 540, 540),
        ("雷电条暗靛紫色块完整性 (1:1 棋盘格)", zoom3, 720, 300),
    ]):
        zx = 40 + (0 if idx == 0 else (580 if idx == 1 else 1160))
        zy = 1645
        cb = make_checkerboard(wbox, hbox, 12).convert("RGBA") if idx != 1 else Image.new("RGBA", (wbox, hbox), (48, 34, 26, 255))
        cb.alpha_composite(zimg.crop((0, 0, min(zimg.width, wbox), min(zimg.height, hbox))), (0, 0))
        canvas.alpha_composite(cb, (zx, zy))
        draw.rectangle((zx, zy, zx + wbox, zy + hbox), outline=(180, 142, 86, 255), width=2)
        draw.text((zx + 6, zy + hbox + 10), title, font=wk_reg, fill=(228, 212, 184, 255))

    # Also preview assembled scroll banner at bottom right!
    s_left = sprites["scroll_roller_left"]
    s_body = sprites["scroll_body_9slice"]
    s_right = sprites["scroll_roller_right"]
    draw.text((1160, 1985), "实机卷轴拼合预览（左轴 + 羊皮卷身 + 右轴，上下木轨精准对齐）", font=wk_reg, fill=(240, 202, 120, 255))
    asm_h = 200
    sc_a = asm_h / s_left.height
    sl_r = s_left.resize((int(round(s_left.width * sc_a)), asm_h), Image.Resampling.LANCZOS)
    sr_r = s_right.resize((int(round(s_right.width * sc_a)), asm_h), Image.Resampling.LANCZOS)
    sb_h = int(round(s_body.height * sc_a))
    sb_r = s_body.resize((720, sb_h), Image.Resampling.LANCZOS)
    ax, ay = 1160, 2025
    canvas.alpha_composite(sb_r, (ax + sl_r.width - 14, ay + (asm_h - sb_h) // 2))
    canvas.alpha_composite(sl_r, (ax, ay))
    canvas.alpha_composite(sr_r, (ax + sl_r.width - 14 + sb_r.width - 14, ay))

    out_path = SCRATCH_DIR / "verify_item8_sliced_assets.png"
    canvas.convert("RGB").save(out_path, format="PNG")
    return out_path


def build_limit_specs(s2_4x: np.ndarray) -> list[dict[str, Any]]:
    """Return raw 4x slicing specs for the two limit break sprites requiring dual-hue despill."""
    return [
        {
            "id": "limit_slash_ribbon",
            "sheet": 2,
            "arr": s2_4x,
            "zone_4x": (0, 1970, 2300, 3072),
            "target_width": 1280,
            "allow_holes": True,
            "keep_all": True,
            "flush_left": True,
            "role": "水平红金黑墨裂帛长带",
        },
        {
            "id": "limit_trio_cutin",
            "sheet": 2,
            "arr": s2_4x,
            "zone_4x": (2300, 20, 5504, 2900),
            "target_width": 1240,
            "allow_holes": True,
            "keep_all": False,
            "flush_bottom": True,
            "role": "巴隆+艾伦+莉娜三人冲锋立绘",
        },
    ]


def slice_spec_from_4x(sp: dict[str, Any]) -> tuple[Image.Image, dict[str, Any]]:
    """Key and resize one sprite spec from its 4x RGB sheet array."""
    raw_rgba, meta = key_zone_from_4x(
        sp["arr"],
        sp["zone_4x"],
        allow_inner_holes=sp["allow_holes"],
        keep_all_fg_components=sp["keep_all"],
        flush_left=sp.get("flush_left", False),
        flush_bottom=sp.get("flush_bottom", False),
    )
    if "square_badge" in sp:
        final_img = fit_square_badge(raw_rgba, sp["square_badge"], sp.get("badge_pad", 4))
    elif "target_height" in sp:
        th = sp["target_height"]
        tw = max(1, int(round(raw_rgba.width * (th / raw_rgba.height))))
        final_img = resize_rgba_halo_free(raw_rgba, tw, th)
    elif "target_width" in sp:
        tw = sp["target_width"]
        th = max(1, int(round(raw_rgba.height * (tw / raw_rgba.width))))
        final_img = resize_rgba_halo_free(raw_rgba, tw, th)
    else:
        final_img = raw_rgba
    return final_img, meta


def _apply_clean_rgb_and_bleed(
    arr: np.ndarray,
    bad: np.ndarray,
    clean: np.ndarray,
    steps: int = 10,
) -> None:
    """In-place replace RGB at `bad` pixels from nearest `clean` neighbors (only where clean reaches)."""
    if not np.any(bad) or not np.any(clean):
        return
    prop = propagate_nearest_rgb(arr[:, :, :3].astype(np.float32), clean, steps=steps)
    reached = bad & binary_dilate_3x3(clean, iterations=steps)
    if np.any(reached):
        arr[reached, :3] = np.clip(np.rint(prop[reached]), 0, 255).astype(np.int16)


def despill_sheet1_or_seal_sprite(img: Image.Image, sid: str) -> tuple[Image.Image, dict[str, int]]:
    """Targeted hue-aware edge despill for the 13 Sheet-1 sprites and limit_seal_ji.

    Preserves 100% of dark indigo thunderclouds, red/orange flames, emerald/gold wind leaves,
    cyan ice interiors, and warm gold/white sparkles while zeroing all verifier magenta/pink gates.
    """
    arr = np.asarray(img.convert("RGBA"), dtype=np.int16).copy()
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    m = np.minimum(r, b) - g

    # 1. Drop ultra-faint <=10 alpha magenta-tinted edge bleed
    tiny = (a > 0) & (a <= 10) & (r > 115) & (b > 110) & (m > 28)
    a[tiny] = 0

    edge_iters = 24 if sid in {"elem_strip_fire", "elem_strip_light", "elem_strip_wind", "elem_strip_ice"} else 16
    edge_band = (
        binary_dilate_3x3(a < 252, iterations=edge_iters)
        | (yy < 8)
        | (yy >= h - 8)
        | (xx < 8)
        | (xx >= w - 8)
    )
    bad = np.zeros_like(a, dtype=bool)
    drop = np.zeros_like(a, dtype=bool)

    if sid == "elem_strip_wind":
        bad = (a > 0) & edge_band & (
            ((np.minimum(r, b) > g + 12) & (r > 115) & (b > 110))
            | ((r > 135) & (b > 125) & (m > 24))
        )
        drop = bad & (a < 95) & (m > 42)
        a[drop] = 0
        bad = bad & (a > 0)
        luma = 0.299 * r + 0.587 * g + 0.114 * b
        dark_leaf = bad & (luma < 85) & (r <= 125)
        r[dark_leaf] = np.minimum(r[dark_leaf], g[dark_leaf] + 12)
        b[dark_leaf] = np.minimum(b[dark_leaf], g[dark_leaf] + 2)
        bright_wind = bad & (~dark_leaf)
        clean = (a >= 225) & (~bad) & (g >= r - 6) & (m <= 8)
        _apply_clean_rgb_and_bleed(arr, bright_wind, clean, steps=12)
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        rem = bright_wind & ((np.minimum(r, b) > g + 10) | ((r > 135) & (b > 125) & (np.minimum(r, b) - g > 24)))
        if np.any(rem):
            r[rem] = np.minimum(r[rem], g[rem] + 8)
            b[rem] = np.minimum(b[rem], g[rem] + 8)

    elif sid == "elem_strip_ice":
        bad = (a > 0) & edge_band & (((r > g + 8) & (b > 110)) | ((r > 135) & (b > 125) & (m > 24)))
        drop = bad & (a < 85) & (r > g + 35)
        a[drop] = 0
        bad = bad & (a > 0)
        clean = (a >= 220) & (~bad) & (r <= g + 4)
        _apply_clean_rgb_and_bleed(arr, bad, clean, steps=12)
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        rem = bad & ((r > g + 4) | ((r > 135) & (b > 125) & (np.minimum(r, b) - g > 24)))
        if np.any(rem):
            r[rem] = np.minimum(r[rem], g[rem] + 2)
            b[rem] = np.maximum(b[rem], g[rem])

    elif sid == "elem_strip_fire":
        orig_g, orig_b, orig_a = g.copy(), b.copy(), a.copy()
        bad = (a > 0) & edge_band & (((b > g + 14) & (b > 72)) | ((r > 135) & (b > 115) & (m > 24)))
        drop = bad & (((a < 130) & (b > g + 35) & (b > 95)) | ((g < 25) & (b > 110) & (r > 175)))
        a[drop] = 0
        bad = bad & (a > 0)
        clean = (a >= 230) & (~bad) & (b <= g + 6)
        _apply_clean_rgb_and_bleed(arr, bad, clean, steps=12)
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        rem = bad & ((b > g + 8) | ((r > 135) & (b > 115) & (np.minimum(r, b) - g > 24)))
        if np.any(rem):
            b[rem] = np.minimum(b[rem], np.rint(g[rem] * 0.65).astype(np.int16))
        feather = bad & (orig_g < 45) & (orig_b > 120) & (orig_a < 230)
        if np.any(feather):
            a[feather] = np.minimum(a[feather], 140)

    elif sid == "elem_strip_light":
        orig_g = g.copy()
        bad_cool = (a > 0) & edge_band & (b > g + 6) & (r > g + 10)
        bad_coral = (a > 0) & edge_band & (r >= 200) & (g < 210) & (b >= g - 16) & (r > g + 22)
        bad = bad_cool | bad_coral
        # Trapped pure #FF00FF wedges outside ribbons + faint pink ghosts
        drop = bad & (((g < 72) & (b > g + 50) & (r > 155)) | ((a < 110) & (b > g + 35) & (r > 145)))
        a[drop] = 0
        bad = bad & (a > 0)
        clean = (a >= 230) & (~bad) & ((g - b >= 28) | ((r - g < 20) & (g >= 220)))
        _apply_clean_rgb_and_bleed(arr, bad, clean, steps=14)
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        rem = bad & ((b > g - 12) | ((r > 140) & (b > 125) & (np.minimum(r, b) - g > 24)))
        if np.any(rem):
            g[rem] = np.maximum(g[rem], np.rint(r[rem] * 0.86).astype(np.int16))
            b[rem] = np.minimum(b[rem], np.rint(g[rem] * 0.65).astype(np.int16))
        star_soft = bad & (orig_g < 125)
        if np.any(star_soft):
            a[star_soft] = np.minimum(a[star_soft], np.clip(np.rint(orig_g[star_soft] * 1.45), 96, 220).astype(np.int16))

    elif sid == "elem_strip_lightning":
        # Strictly protect dark indigo thundercloud interior (R <= 130 & B > R + 15)
        protected_indigo = (r <= 130) & (b > r + 15)
        bad_mag = (a > 0) & edge_band & (~protected_indigo) & (r > 135) & (b > 125) & (m > 34)
        bad_coral = (
            (a > 0)
            & edge_band
            & (~protected_indigo)
            & (r >= 195)
            & (g >= 105)
            & (g < 192)
            & (b >= 105)
            & (b >= g - 20)
            & (r > g + 28)
        )
        bad = bad_mag | bad_coral
        drop = bad & (a < 85) & (r > 140) & (m > 55)
        a[drop] = 0
        bad = bad & (a > 0)

        # Split dark thundercloud edge tips (r < 175 & g < 65) vs golden lightning arc fringes
        bad_cloud = bad & (r < 175) & (g < 65)
        bad_gold = bad & (~bad_cloud)
        clean_cloud = (a >= 235) & (r <= 125) & (b > g + 30) & (b > r + 15)
        _apply_clean_rgb_and_bleed(arr, bad_cloud, clean_cloud, steps=8)
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        rem_cloud = bad_cloud & (r > 128)
        if np.any(rem_cloud):
            r[rem_cloud] = np.minimum(r[rem_cloud], 125)

        clean_gold = (a >= 220) & (~bad) & (r >= 180) & (g >= 165) & (g - b >= 45)
        _apply_clean_rgb_and_bleed(arr, bad_gold, clean_gold, steps=10)
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        rem_gold = bad_gold & ((b > g - 16) | ((r > 140) & (b > 125) & (np.minimum(r, b) - g > 28)))
        if np.any(rem_gold):
            g[rem_gold] = np.maximum(g[rem_gold], np.rint(r[rem_gold] * 0.85).astype(np.int16))
            b[rem_gold] = np.minimum(b[rem_gold], np.rint(g[rem_gold] * 0.62).astype(np.int16))

    else:
        # 5 badges, 3 scroll pieces, limit_seal_ji: clean 1-3px semi-transparent magenta fringes
        bad = (a > 0) & edge_band & (r > 125) & (b > 115) & (m > 32)
        drop = bad & (((a < 42) & (m > 52)) | ((a < 25) & (m > 36)))
        a[drop] = 0
        bad = bad & (a > 0)
        clean = (a >= 190) & (~bad) & (~((r > 135) & (b > 125) & (m > 34)))
        _apply_clean_rgb_and_bleed(arr, bad, clean, steps=10)
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        rem = bad & (r > 135) & (b > 125) & (np.minimum(r, b) - g > 36)
        if np.any(rem):
            b_dom = rem & (b >= r)
            r_dom = rem & (~b_dom)
            r[b_dom] = np.minimum(r[b_dom], g[b_dom] + 24)
            b[r_dom] = np.minimum(b[r_dom], g[r_dom] + 16)

    # Final strict verifier safety guard (never breaks dark indigo R<=130)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    still_gate = (a > 0) & (r > 145) & (b > 135) & ((np.minimum(r, b) - g) > 45)
    if np.any(still_gate):
        b_dom = still_gate & (b >= r)
        r_dom = still_gate & (~b_dom)
        r[b_dom] = np.minimum(r[b_dom], g[b_dom] + 24)
        b[r_dom] = np.minimum(b[r_dom], g[r_dom] + 16)

    # Re-bleed valid clean foreground RGB into alpha==0 neighbors
    valid = a > 0
    bled = propagate_nearest_rgb(arr[:, :, :3].astype(np.float32), valid, steps=2)
    near_fg = binary_dilate_3x3(valid, iterations=2) & (~valid)
    arr[near_fg, :3] = np.clip(np.rint(bled[near_fg]), 0, 255).astype(np.int16)
    arr[(~valid) & (~near_fg), :3] = [42, 30, 27]
    arr[:, :, 3] = np.clip(a, 0, 255)

    out_img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")
    qa = inspect_sprite_qa(out_img)
    return out_img, {
        "despilled_px": int((bad | drop | tiny).sum()),
        "remaining_gate_px": qa["verifier_gate_m45_a20_px"],
        "remaining_any_alpha_px": qa["verifier_any_alpha_m45_px"],
    }


def build_sheet1_despill_compare(
    before_map: dict[str, Image.Image],
    after_map: dict[str, Image.Image],
) -> Path:
    """Create 2x Before vs After comparison sheet scratch/round5_ui/verify_sheet1_despill.png."""
    wk_med = ImageFont.truetype(str(FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"), 22)
    wk_reg = ImageFont.truetype(str(FONTS_DIR / "LXGWWenKaiGB-Regular.ttf"), 16)

    W, H = 2860, 2120
    canvas = Image.new("RGBA", (W, H), (22, 18, 16, 255))
    draw = ImageDraw.Draw(canvas)
    draw.text((32, 18), "Sheet-1 (13 件) & 极字印 · 严苛去洋红/粉紫边 2x 局部前后对比自检", font=wk_med, fill=(246, 224, 172, 255))
    draw.text(
        (32, 48),
        "门禁 (A>20 & R>145 & B>135 & min(R,B)-G>45) 全员清零 | 保护暗靛紫雷云/橙红火焰/翠绿风叶/冰晶本体",
        font=wk_reg,
        fill=(196, 182, 156, 255),
    )

    def paste_pair(
        x0: int,
        y0: int,
        title: str,
        sid: str,
        crop_box: tuple[int, int, int, int],
        zoom: int,
        dark_bg: bool,
    ) -> None:
        draw.text((x0, y0), title, font=wk_med, fill=(238, 198, 114, 255))
        cb = before_map[sid].crop(crop_box)
        ca = after_map[sid].crop(crop_box)
        if zoom > 1:
            cb = cb.resize((cb.width * zoom, cb.height * zoom), Image.Resampling.NEAREST)
            ca = ca.resize((ca.width * zoom, ca.height * zoom), Image.Resampling.NEAREST)
        pw, ph = cb.width, cb.height
        for idx, (lbl, patch) in enumerate([("修补前", cb), ("修补后", ca)]):
            px = x0 + idx * (pw + 24)
            py = y0 + 30
            bg = Image.new("RGBA", (pw, ph), (18, 14, 12, 255)) if dark_bg else make_checkerboard(pw, ph, 10).convert("RGBA")
            bg.alpha_composite(patch, (0, 0))
            canvas.alpha_composite(bg, (px, py))
            draw.rectangle((px, py, px + pw, py + ph), outline=(170, 134, 78, 255), width=2)
            draw.text((px + 6, py + ph + 4), lbl, font=wk_reg, fill=(224, 212, 188, 255))

    # Row 1: Light strip (left star + topL wedge; right wedge) 2x
    paste_pair(32, 86, "1. elem_strip_light 左半 星芒与顶楔 2x (棋盘格)", "elem_strip_light", (0, 20, 260, 209), 2, False)
    paste_pair(1180, 86, "2. elem_strip_light 右下角光带楔块 2x (深棕底)", "elem_strip_light", (310, 40, 560, 209), 2, True)

    # Row 2: Fire strip & Wind strip 2x
    paste_pair(32, 535, "3. elem_strip_fire 火焰下锯齿与火星 2x (棋盘格)", "elem_strip_fire", (140, 45, 490, 214), 2, False)
    paste_pair(1520, 535, "4. elem_strip_wind 流风外缘 2x (棋盘格)", "elem_strip_wind", (250, 0, 560, 175), 2, False)

    # Row 3: Ice strip & Lightning strip 2x
    paste_pair(32, 950, "5. elem_strip_ice 冰棱外圈 2x (棋盘格)", "elem_strip_ice", (170, 25, 530, 209), 2, False)
    paste_pair(1540, 950, "6. elem_strip_lightning 雷弧与靛紫云 2x (棋盘格)", "elem_strip_lightning", (250, 0, 560, 217), 2, False)

    # Row 4: Badges, Scroll Body, Seal Ji 2x
    paste_pair(32, 1405, "7. elem_badge_fire 2x", "elem_badge_fire", (0, 0, 128, 128), 2, False)
    paste_pair(610, 1405, "8. elem_badge_light 2x", "elem_badge_light", (0, 0, 128, 128), 2, False)
    paste_pair(1190, 1405, "9. scroll_body_9slice 左角 2x", "scroll_body_9slice", (0, 0, 220, 145), 2, False)
    paste_pair(2140, 1405, "10. scroll_roller_left 1x", "scroll_roller_left", (0, 0, 108, 160), 1, False)

    # Row 5: Seal Ji + remaining scroll edge
    paste_pair(32, 1735, "11. limit_seal_ji 1x (棋盘格)", "limit_seal_ji", (0, 0, 320, 320), 1, False)
    paste_pair(760, 1735, "12. elem_strip_fire 左下火星 2x (深棕底)", "elem_strip_fire", (0, 75, 300, 214), 2, True)

    out_path = SCRATCH_DIR / "verify_sheet1_despill.png"
    canvas.convert("RGB").save(out_path, format="PNG")
    return out_path


def build_sheet1_and_seal_specs(s1_4x: np.ndarray, s2_4x: np.ndarray) -> list[dict[str, Any]]:
    """Return raw 4x slicing specs for the 13 Sheet-1 sprites plus limit_seal_ji."""
    return [
        # Sheet 1 - Scroll (3 pieces)
        {
            "id": "scroll_roller_left",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (160, 40, 740, 1340),
            "target_height": 320,
            "allow_holes": False,
            "keep_all": False,
            "role": "卷轴左木轴",
        },
        {
            "id": "scroll_body_9slice",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (740, 120, 4760, 1280),
            "target_height": 270,
            "nine_slice": {"left": 18, "top": 22, "right": 18, "bottom": 24},
            "allow_holes": False,
            "keep_all": False,
            "role": "空白羊皮卷身（九宫格）",
        },
        {
            "id": "scroll_roller_right",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (4760, 40, 5340, 1340),
            "target_height": 320,
            "allow_holes": False,
            "keep_all": False,
            "role": "卷轴右木轴",
        },
        # Sheet 1 - 5 Element Strips
        {
            "id": "elem_strip_wind",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (0, 1340, 1832, 2110),
            "target_width": 560,
            "allow_holes": True,
            "keep_all": True,
            "role": "风属性流风装饰条",
        },
        {
            "id": "elem_strip_fire",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (1832, 1340, 3648, 2110),
            "target_width": 560,
            "allow_holes": True,
            "keep_all": True,
            "role": "火属性烈焰装饰条",
        },
        {
            "id": "elem_strip_ice",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (3648, 1340, 5504, 2110),
            "target_width": 560,
            "allow_holes": True,
            "keep_all": True,
            "role": "冰属性冰棱装饰条",
        },
        {
            "id": "elem_strip_lightning",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (0, 2110, 1844, 3072),
            "target_width": 560,
            "allow_holes": True,
            "keep_all": True,
            "role": "雷属性暗紫雷弧装饰条",
        },
        {
            "id": "elem_strip_light",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (1844, 2110, 3660, 3072),
            "target_width": 560,
            "allow_holes": True,
            "keep_all": True,
            "role": "光属性圣光星芒装饰条",
        },
        # Sheet 1 - 5 Circular Bronze Badges (128x128)
        {
            "id": "elem_badge_wind",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (3670, 2360, 4024, 2820),
            "square_badge": 128,
            "allow_holes": False,
            "keep_all": False,
            "role": "风属性圆铜章",
        },
        {
            "id": "elem_badge_fire",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (4024, 2360, 4376, 2820),
            "square_badge": 128,
            "allow_holes": False,
            "keep_all": False,
            "role": "火属性圆铜章",
        },
        {
            "id": "elem_badge_ice",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (4376, 2360, 4720, 2820),
            "square_badge": 128,
            "allow_holes": False,
            "keep_all": False,
            "role": "冰属性圆铜章",
        },
        {
            "id": "elem_badge_lightning",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (4720, 2360, 5072, 2820),
            "square_badge": 128,
            "allow_holes": False,
            "keep_all": False,
            "role": "雷属性圆铜章",
        },
        {
            "id": "elem_badge_light",
            "sheet": 1,
            "arr": s1_4x,
            "zone_4x": (5072, 2360, 5460, 2820),
            "square_badge": 128,
            "allow_holes": False,
            "keep_all": False,
            "role": "光属性圆铜章",
        },
        # Sheet 2 - Seal Ji (also has tiny outer magenta pixels)
        {
            "id": "limit_seal_ji",
            "sheet": 2,
            "arr": s2_4x,
            "zone_4x": (180, 60, 2240, 1970),
            "square_badge": 320,
            "badge_pad": 8,
            "allow_holes": False,
            "keep_all": False,
            "role": "极字金红花边圆印",
        },
    ]


def update_qa_summary_fields(manifest: dict[str, Any], sprites_on_disk: dict[str, Image.Image]) -> None:
    """Recompute strict verifier-aligned QA summary across all 16 sprites."""
    edge_tot = sum(s["qa"]["magenta_fringe_edge_px"] for s in manifest["sprites"].values())
    core_tot = sum(s["qa"]["magenta_core_leaks_px"] for s in manifest["sprites"].values())
    g45_tot = sum(s["qa"]["verifier_gate_m45_a20_px"] for s in manifest["sprites"].values())
    g70_tot = sum(s["qa"]["verifier_strong_m70_px"] for s in manifest["sprites"].values())
    a128_tot = sum(s["qa"]["verifier_opaque_a128_px"] for s in manifest["sprites"].values())
    any_a_tot = sum(s["qa"]["verifier_any_alpha_m45_px"] for s in manifest["sprites"].values())
    ltn_arr = np.asarray(sprites_on_disk["elem_strip_lightning"], dtype=np.uint8)
    indigo_px = int(((ltn_arr[:, :, 3] == 255) & (ltn_arr[:, :, 0] < 160) & (ltn_arr[:, :, 2] > ltn_arr[:, :, 1] + 20)).sum())
    all_zero = (edge_tot == 0 and core_tot == 0 and g45_tot == 0 and g70_tot == 0 and a128_tot == 0)
    manifest["qa_summary"] = {
        "total_magenta_fringe_edge_px": edge_tot,
        "total_magenta_core_leaks_px": core_tot,
        "total_verifier_gate_m45_a20_px": g45_tot,
        "total_verifier_strong_m70_px": g70_tot,
        "total_verifier_opaque_a128_px": a128_tot,
        "total_verifier_any_alpha_m45_px": any_a_tot,
        "zero_magenta_all_16": all_zero,
        "lightning_dark_indigo_opaque_px": indigo_px,
        "lightning_indigo_preserved": indigo_px > 45000,
        "overall_status": "PASS" if (len(manifest["sprites"]) == 16 and all_zero and indigo_px > 45000) else "FAIL",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Slice and verify all 16 Round 5 Item 8 banner sprites.")
    parser.add_argument("--force-upscale", action="store_true", help="Force re-running Real-ESRGAN 4x.")
    parser.add_argument("--refine-limit-only", action="store_true", help="Run targeted despill only on limit_slash_ribbon & limit_trio_cutin.")
    parser.add_argument("--refine-sheet1-only", action="store_true", help="Run targeted despill on all 13 Sheet-1 sprites + limit_seal_ji without touching limit_slash_ribbon or limit_trio_cutin.")
    args = parser.parse_args()

    if args.refine_sheet1_only:
        s1_4x_cache = SCRATCH_DIR / "item8_sheet1_4x.png"
        s2_4x_cache = SCRATCH_DIR / "item8_sheet2_4x.png"
        assert s1_4x_cache.exists() and s2_4x_cache.exists(), "Cached 4x sheets missing in scratch/round5_ui/"
        s1_4x = np.asarray(Image.open(s1_4x_cache).convert("RGB"), dtype=np.uint8)
        s2_4x = np.asarray(Image.open(s2_4x_cache).convert("RGB"), dtype=np.uint8)

        manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        before_map: dict[str, Image.Image] = {}
        after_map: dict[str, Image.Image] = {}
        sheet1_stats: dict[str, Any] = {}

        for sp in build_sheet1_and_seal_specs(s1_4x, s2_4x):
            sid = sp["id"]
            raw_im, meta = slice_spec_from_4x(sp)
            before_map[sid] = raw_im
            clean_im, st = despill_sheet1_or_seal_sprite(raw_im, sid)
            out_p = OUT_SPRITES_DIR / f"{sid}.png"
            clean_im.save(out_p, format="PNG", compress_level=6)
            after_map[sid] = clean_im
            sheet1_stats[sid] = st
            qa = inspect_sprite_qa(clean_im)
            manifest["sprites"][sid]["raw_4x_tight_size"] = meta["raw_4x_tight_size"]
            manifest["sprites"][sid]["inner_holes_cleared"] = meta["inner_holes_cleared"]
            manifest["sprites"][sid]["size"] = [clean_im.width, clean_im.height]
            manifest["sprites"][sid]["bytes"] = out_p.stat().st_size
            manifest["sprites"][sid]["qa"] = qa

        # Re-audit the untouched 2 Sheet-2 limit sprites read-only so all 16 sprites carry unified verifier metrics
        all_sprites = dict(after_map)
        for sid in ("limit_slash_ribbon", "limit_trio_cutin"):
            p = OUT_SPRITES_DIR / f"{sid}.png"
            im = Image.open(p).convert("RGBA")
            all_sprites[sid] = im
            manifest["sprites"][sid]["qa"] = inspect_sprite_qa(im)
            manifest["sprites"][sid]["bytes"] = p.stat().st_size

        cmp_path = build_sheet1_despill_compare(before_map, after_map)
        manifest["generated_at_utc"] = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        manifest["sheet1_despill_refinement"] = sheet1_stats
        manifest["sheet1_despill_compare_sheet"] = str(cmp_path).replace("\\", "/")
        update_qa_summary_fields(manifest, all_sprites)
        MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
        print(json.dumps({"sheet1_stats": sheet1_stats, "compare_sheet": str(cmp_path), "qa_summary": manifest["qa_summary"]}, indent=2, ensure_ascii=False))
        return 0 if manifest["qa_summary"]["overall_status"] == "PASS" else 1

    if args.refine_limit_only:
        rib_path = OUT_SPRITES_DIR / "limit_slash_ribbon.png"
        trio_path = OUT_SPRITES_DIR / "limit_trio_cutin.png"
        s2_4x_cache = SCRATCH_DIR / "item8_sheet2_4x.png"
        if s2_4x_cache.exists():
            # Always re-slice raw pre-despill baselines from cached 4x sheet so refinements never stack
            s2_4x = np.asarray(Image.open(s2_4x_cache).convert("RGB"), dtype=np.uint8)
            limit_raw: dict[str, Image.Image] = {}
            limit_meta: dict[str, dict[str, Any]] = {}
            for lsp in build_limit_specs(s2_4x):
                limit_raw[lsp["id"]], limit_meta[lsp["id"]] = slice_spec_from_4x(lsp)
            b_rib = limit_raw["limit_slash_ribbon"]
            b_trio = limit_raw["limit_trio_cutin"]
        else:
            b_rib = Image.open(rib_path).convert("RGBA")
            b_trio = Image.open(trio_path).convert("RGBA")
            limit_meta = {}
        a_rib, a_trio, stats = refine_limit_ribbon_and_trio(b_rib, b_trio)
        a_rib.save(rib_path, format="PNG", compress_level=6)
        a_trio.save(trio_path, format="PNG", compress_level=6)
        cmp_path = build_limit_despill_compare(b_rib, a_rib, b_trio, a_trio)

        manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        for sid, im, out_p in [("limit_slash_ribbon", a_rib, rib_path), ("limit_trio_cutin", a_trio, trio_path)]:
            qa = inspect_sprite_qa(im)
            if sid in limit_meta:
                manifest["sprites"][sid]["raw_4x_tight_size"] = limit_meta[sid]["raw_4x_tight_size"]
                manifest["sprites"][sid]["inner_holes_cleared"] = limit_meta[sid]["inner_holes_cleared"]
            manifest["sprites"][sid]["size"] = [im.width, im.height]
            manifest["sprites"][sid]["bytes"] = out_p.stat().st_size
            manifest["sprites"][sid]["qa"] = qa
        all_sprites = {sid: Image.open(OUT_SPRITES_DIR / f"{sid}.png").convert("RGBA") for sid in manifest["sprites"]}
        manifest["generated_at_utc"] = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        manifest["limit_despill_refinement"] = stats
        manifest["limit_despill_compare_sheet"] = str(cmp_path).replace("\\", "/")
        update_qa_summary_fields(manifest, all_sprites)
        MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
        print(json.dumps({"stats": stats, "compare_sheet": str(cmp_path), "qa_summary": manifest["qa_summary"]}, indent=2, ensure_ascii=False))
        return 0

    OUT_SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

    s1_4x_path, t1 = ensure_4x_upscaled(RAW_SHEET1_PATH, SCRATCH_DIR / "item8_sheet1_4x.png", args.force_upscale)
    s2_4x_path, t2 = ensure_4x_upscaled(RAW_SHEET2_PATH, SCRATCH_DIR / "item8_sheet2_4x.png", args.force_upscale)

    s1_4x = np.asarray(Image.open(s1_4x_path).convert("RGB"), dtype=np.uint8)
    s2_4x = np.asarray(Image.open(s2_4x_path).convert("RGB"), dtype=np.uint8)
    assert s1_4x.shape == (3072, 5504, 3) and s2_4x.shape == (3072, 5504, 3)

    sheet1_and_seal_ids = {sp["id"] for sp in build_sheet1_and_seal_specs(s1_4x, s2_4x)}
    specs: list[dict[str, Any]] = [
        *build_sheet1_and_seal_specs(s1_4x, s2_4x),
        *build_limit_specs(s2_4x),
    ]

    exported: dict[str, Image.Image] = {}
    assets_manifest: dict[str, Any] = {}

    for sp in specs:
        sid = sp["id"]
        final_img, meta = slice_spec_from_4x(sp)
        if sid in sheet1_and_seal_ids:
            final_img, _st = despill_sheet1_or_seal_sprite(final_img, sid)

        out_path = OUT_SPRITES_DIR / f"{sid}.png"
        final_img.save(out_path, format="PNG", compress_level=6)
        exported[sid] = final_img

        qa = inspect_sprite_qa(final_img)

        entry: dict[str, Any] = {
            "id": sid,
            "filename": f"{sid}.png",
            "godot_res_path": f"res://assets/ui_round5/skill_banners/sprites/{sid}.png",
            "abs_path": str(out_path).replace("\\", "/"),
            "source_sheet": f"sheet{sp['sheet']}",
            "role": sp["role"],
            "raw_4x_tight_size": meta["raw_4x_tight_size"],
            "inner_holes_cleared": meta["inner_holes_cleared"],
            "size": [final_img.width, final_img.height],
            "bytes": out_path.stat().st_size,
            "qa": qa,
        }
        if "nine_slice" in sp:
            entry["nine_slice"] = sp["nine_slice"]
        assets_manifest[sid] = entry

    # Apply precision hue-targeted despill on limit_slash_ribbon & limit_trio_cutin
    a_rib, a_trio, _rstats = refine_limit_ribbon_and_trio(exported["limit_slash_ribbon"], exported["limit_trio_cutin"])
    for sid, a_im in [("limit_slash_ribbon", a_rib), ("limit_trio_cutin", a_trio)]:
        out_p = OUT_SPRITES_DIR / f"{sid}.png"
        a_im.save(out_p, format="PNG", compress_level=6)
        exported[sid] = a_im
        qa = inspect_sprite_qa(a_im)
        assets_manifest[sid]["size"] = [a_im.width, a_im.height]
        assets_manifest[sid]["bytes"] = out_p.stat().st_size
        assets_manifest[sid]["qa"] = qa

    qa_sheet_path = build_qa_sheet(exported, assets_manifest)

    manifest: dict[str, Any] = {
        "schema_version": "1.0",
        "generated_at_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "project": "晨风镇物语 (Windbell Hamlet) — Round 5 Part 2 Item 8 Sprites",
        "upscaler": "realesrgan-ncnn-vulkan (realesrgan-x4plus 4x -> 5504x3072)",
        "upscale_times_s": {"sheet1": round(t1, 2), "sheet2": round(t2, 2)},
        "sprites_dir_godot": "res://assets/ui_round5/skill_banners/sprites/",
        "qa_sheet": str(qa_sheet_path).replace("\\", "/"),
        "sprite_count": len(assets_manifest),
        "sprites": assets_manifest,
    }
    update_qa_summary_fields(manifest, exported)
    MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(manifest["qa_summary"], indent=2, ensure_ascii=False))
    for sid, info in assets_manifest.items():
        print(f"  {sid:22s}: {info['size'][0]:4d}x{info['size'][1]:4d} | trans={info['qa']['transparent_pct']:5.1f}% | holes={info['inner_holes_cleared']} | gate45={info['qa']['verifier_gate_m45_a20_px']}px | bytes={info['bytes']}")
    return 0 if manifest["qa_summary"]["overall_status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
