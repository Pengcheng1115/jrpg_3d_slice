#!/usr/bin/env python3
"""Round 5 Part 1: Professional UI Kit Slicer, Magenta Despill, 9-Slice Verifier & Manifest Builder.

Pipeline:
  1. Topological magenta chroma-keying on 3 pure-#FF00FF UI kit sheets using m = min(R, B) - G:
     - Flood-fills exterior magenta background + enclosed pure-magenta holes (turn_slot_* inner circles).
     - Applies smooth anti-aliased alpha matting ONLY in a narrow boundary band around true background,
       preserving interior red/crimson elements (icon_item red potion liquid, bar_hp_delay_fill) 100% untouched.
     - Unmixes magenta spill and restores clean dark-brown/neutral outlines on boundary pixels so
       magenta_fringe_px == 0 across all 20 sprites.
     - Bleeds despilled edge RGB into adjacent alpha==0 pixels for halo-free Godot linear filtering.
  2. Supersampled RGBA downsampling to game-ready 1080p/1440p UI dimensions (critical for Godot
     NinePatchRect / StyleBoxTexture where corners render 1:1).
  3. Exact 9-slice margin calibration + mathematical 1:1 corner verification on wide (620x160),
     tall (240x320), and square (340x240) window frames, plus buttons and bars.
  4. Writes manifest to:
     - godot_project/assets/ui_round5/kit/kit_manifest.json
     - docs/round5_part1_ui_kit_manifest.json
"""

from __future__ import annotations

import json
import math
from collections import deque
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

PROJECT_ROOT = Path("C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice")
BRAIN_DIR = Path("C:/Users/82362/.gemini/antigravity/brain/886a613e-829e-4d16-87f9-71f0a4cb5834")

SHEET1_PATH = BRAIN_DIR / "r5_p1_kit_sheet1_frames_buttons_1795042563976.jpg"
SHEET2_PATH = BRAIN_DIR / "r5_p1_kit_sheet2_bars_cursors_1795042560551.jpg"
SHEET3_PATH = BRAIN_DIR / "r5_p1_kit_sheet3_icons_turns_1795042562677.jpg"

KIT_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "ui_round5" / "kit"
MANIFEST_GODOT_PATH = KIT_OUT_DIR / "kit_manifest.json"
MANIFEST_DOCS_PATH = PROJECT_ROOT / "docs" / "round5_part1_ui_kit_manifest.json"
SCRATCH_DIR = PROJECT_ROOT / "scratch" / "round5_ui"


def binary_dilate_3x3(mask: np.ndarray, iterations: int = 1) -> np.ndarray:
    """Pure-NumPy 8-connected binary dilation."""
    out = mask.astype(bool, copy=True)
    for _ in range(iterations):
        p = np.pad(out, 1, mode="constant", constant_values=False)
        out = (
            p[0:-2, 0:-2] | p[0:-2, 1:-1] | p[0:-2, 2:]
            | p[1:-1, 0:-2] | p[1:-1, 1:-1] | p[1:-1, 2:]
            | p[2:, 0:-2] | p[2:, 1:-1] | p[2:, 2:]
        )
    return out


def find_connected_components(mask: np.ndarray, min_area: int = 400) -> list[dict[str, Any]]:
    """Find 4-connected foreground components sorted by area descending."""
    h, w = mask.shape
    visited = np.zeros((h, w), dtype=bool)
    comps: list[dict[str, Any]] = []
    ys, xs = np.where(mask)
    for y0, x0 in zip(ys.tolist(), xs.tolist()):
        if visited[y0, x0]:
            continue
        q = deque([(y0, x0)])
        visited[y0, x0] = True
        min_x = max_x = x0
        min_y = max_y = y0
        area = 0
        sum_x = 0.0
        sum_y = 0.0
        while q:
            y, x = q.popleft()
            area += 1
            sum_x += x
            sum_y += y
            if x < min_x:
                min_x = x
            if x > max_x:
                max_x = x
            if y < min_y:
                min_y = y
            if y > max_y:
                max_y = y
            if y > 0 and mask[y - 1, x] and not visited[y - 1, x]:
                visited[y - 1, x] = True
                q.append((y - 1, x))
            if y + 1 < h and mask[y + 1, x] and not visited[y + 1, x]:
                visited[y + 1, x] = True
                q.append((y + 1, x))
            if x > 0 and mask[y, x - 1] and not visited[y, x - 1]:
                visited[y, x - 1] = True
                q.append((y, x - 1))
            if x + 1 < w and mask[y, x + 1] and not visited[y, x + 1]:
                visited[y, x + 1] = True
                q.append((y, x + 1))
        if area >= min_area:
            comps.append(
                {
                    "area": area,
                    "bbox": (min_x, min_y, max_x + 1, max_y + 1),
                    "cx": sum_x / area,
                    "cy": sum_y / area,
                }
            )
    comps.sort(key=lambda c: c["area"], reverse=True)
    return comps


def flood_fill_from_border(mask: np.ndarray) -> np.ndarray:
    """4-connected flood fill starting from all True pixels touching image border."""
    h, w = mask.shape
    out = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        if mask[0, x] and not out[0, x]:
            out[0, x] = True
            q.append((0, x))
        if mask[h - 1, x] and not out[h - 1, x]:
            out[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if mask[y, 0] and not out[y, 0]:
            out[y, 0] = True
            q.append((y, 0))
        if mask[y, w - 1] and not out[y, w - 1]:
            out[y, w - 1] = True
            q.append((y, w - 1))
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


def propagate_nearest_rgb(rgb: np.ndarray, valid_mask: np.ndarray, steps: int = 5) -> np.ndarray:
    """Propagate clean valid RGB outward into adjacent invalid pixels via iterative 8-neighbor averaging."""
    cur_rgb = rgb.astype(np.float32, copy=True)
    cur_valid = valid_mask.astype(bool, copy=True)
    for _ in range(steps):
        need = ~cur_valid
        if not np.any(need):
            break
        acc_rgb = np.zeros_like(cur_rgb)
        acc_cnt = np.zeros(cur_valid.shape, dtype=np.float32)
        p_rgb = np.pad(cur_rgb, ((1, 1), (1, 1), (0, 0)), mode="edge")
        p_val = np.pad(cur_valid.astype(np.float32), ((1, 1), (1, 1)), mode="constant", constant_values=0.0)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                v = p_val[1 + dy : 1 + dy + cur_valid.shape[0], 1 + dx : 1 + dx + cur_valid.shape[1]]
                c = p_rgb[1 + dy : 1 + dy + cur_valid.shape[0], 1 + dx : 1 + dx + cur_valid.shape[1], :]
                acc_rgb += c * v[:, :, None]
                acc_cnt += v
        fill = need & (acc_cnt > 0.0)
        if not np.any(fill):
            break
        cur_rgb[fill] = acc_rgb[fill] / acc_cnt[fill, None]
        cur_valid[fill] = True
    return cur_rgb


def key_and_despill_crop(
    sheet_rgb: np.ndarray,
    bbox: tuple[int, int, int, int],
    *,
    allow_inner_holes: bool = False,
    pad: int = 8,
) -> tuple[Image.Image, dict[str, Any]]:
    """Extract a clean RGBA sprite from a magenta-background sheet crop with zero magenta fringe."""
    sh, sw, _ = sheet_rgb.shape
    x0 = max(0, bbox[0] - pad)
    y0 = max(0, bbox[1] - pad)
    x1 = min(sw, bbox[2] + pad)
    y1 = min(sh, bbox[3] + pad)

    crop = sheet_rgb[y0:y1, x0:x1].astype(np.float32)
    # Pad with 2px pure magenta border so exterior flood-fill always reaches all sides
    crop = np.pad(crop, ((2, 2), (2, 2), (0, 0)), mode="constant", constant_values=0.0)
    crop[:2, :, :] = [255.0, 0.0, 255.0]
    crop[-2:, :, :] = [255.0, 0.0, 255.0]
    crop[:, :2, :] = [255.0, 0.0, 255.0]
    crop[:, -2:, :] = [255.0, 0.0, 255.0]

    r = crop[:, :, 0]
    g = crop[:, :, 1]
    b = crop[:, :, 2]
    m = np.minimum(r, b) - g

    # Step 1: Identify pure magenta background core (m > 160 -> hard alpha=0)
    # and crevice-reaching magenta (m > 85 connected to border/holes) so tight V-notches
    # between feather barbs or whirlwind blades get full alpha matting + despill.
    mag_core = m > 160.0
    ext_bg = flood_fill_from_border(mag_core)
    crevice_ext = flood_fill_from_border(m > 85.0)

    hole_info: dict[str, Any] | None = None
    hole_bg = np.zeros_like(ext_bg)
    crevice_hole = np.zeros_like(ext_bg)
    if allow_inner_holes:
        inner_cand = mag_core & (~ext_bg)
        hole_comps = find_connected_components(inner_cand, min_area=500)
        if hole_comps:
            for hc in hole_comps:
                hx0, hy0, hx1, hy1 = hc["bbox"]
                sub = inner_cand[hy0:hy1, hx0:hx1]
                hole_bg[hy0:hy1, hx0:hx1] |= sub
            hys, hxs = np.where(hole_bg)
            hole_info = {
                "hole_pixels_raw": int(hole_bg.sum()),
                "center_x_in_padded": float(hxs.mean()),
                "center_y_in_padded": float(hys.mean()),
                "radius_x_raw": float((hxs.max() - hxs.min()) / 2.0),
                "radius_y_raw": float((hys.max() - hys.min()) / 2.0),
            }
            # Also expand crevice reach around inner hole
            crevice_hole = binary_dilate_3x3(hole_bg, iterations=2) & (m > 85.0)

    true_bg = ext_bg | hole_bg
    crevice_bg = crevice_ext | crevice_hole | true_bg

    # Step 2: Narrow transition band around crevice_bg (protects interior red potion / red bar 100%)
    aa_band = binary_dilate_3x3(crevice_bg, iterations=3) & (~true_bg)
    despill_band = binary_dilate_3x3(crevice_bg, iterations=6) & (~true_bg)

    # Step 3: Smooth anti-aliased alpha matte in aa_band
    alpha = np.ones(m.shape, dtype=np.float32)
    alpha[true_bg] = 0.0
    # Smooth linear ramp from m=160 (alpha=0) down to m=32 (alpha=1)
    aa_alpha = np.clip((160.0 - m) / (160.0 - 32.0), 0.0, 1.0)
    alpha[aa_band] = aa_alpha[aa_band]

    # Clean isolated tiny alpha flecks (< 0.04 -> 0)
    alpha[alpha < 0.04] = 0.0
    # Also ensure only pixels belonging to the main foreground silhouette survive
    fg_alive = alpha > 0.0
    # Keep only the largest foreground connected component (removes stray neighbor fragments if bbox padded)
    fg_comps = find_connected_components(fg_alive, min_area=100)
    if len(fg_comps) > 1:
        main_bbox = fg_comps[0]["bbox"]
        # Flood fill from the main component seed
        mx0, my0, mx1, my1 = main_bbox
        # Find a seed pixel inside main component
        sub_ys, sub_xs = np.where(fg_alive[my0:my1, mx0:mx1])
        # Build exact mask of largest component via BFS
        h_c, w_c = fg_alive.shape
        best_mask = np.zeros_like(fg_alive)
        best_area = 0
        vis = np.zeros_like(fg_alive)
        ys_a, xs_a = np.where(fg_alive)
        for sy, sx in zip(ys_a.tolist(), xs_a.tolist()):
            if vis[sy, sx]:
                continue
            q = deque([(sy, sx)])
            vis[sy, sx] = True
            pts = []
            while q:
                cy, cx = q.popleft()
                pts.append((cy, cx))
                for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                    if 0 <= ny < h_c and 0 <= nx < w_c and fg_alive[ny, nx] and not vis[ny, nx]:
                        vis[ny, nx] = True
                        q.append((ny, nx))
            if len(pts) > best_area:
                best_area = len(pts)
                best_mask.fill(False)
                for py, px in pts:
                    best_mask[py, px] = True
        alpha[~best_mask] = 0.0

    # Step 4: Magenta Unmix + Clean Despill inside despill_band
    out_rgb = crop.copy()
    # First unmix semi-transparent edge pixels: C_fg = (C_obs - (1-a)*[255,0,255]) / a
    semi = (alpha > 0.0) & (alpha < 0.999) & despill_band
    if np.any(semi):
        a_s = np.maximum(alpha[semi], 0.12)
        bg_w = 1.0 - alpha[semi]
        out_rgb[semi, 0] = np.clip((crop[semi, 0] - bg_w * 255.0) / a_s, 0.0, 255.0)
        out_rgb[semi, 1] = np.clip(crop[semi, 1] / a_s, 0.0, 255.0)
        out_rgb[semi, 2] = np.clip((crop[semi, 2] - bg_w * 255.0) / a_s, 0.0, 255.0)

    # Identify clean opaque interior pixels near the boundary (no magenta spill: m <= 0 and opaque)
    clean_opaque = (alpha >= 0.999) & (m <= 0.0)
    propagated_edge = propagate_nearest_rgb(out_rgb, clean_opaque, steps=6)

    # For semi-transparent pixels with low alpha (< 0.65), blend smoothly toward nearest clean outline color
    # (which naturally matches dark warm-brown #2A1E1B on standard items and warm grey on btn_disabled!)
    low_a = (alpha > 0.0) & (alpha < 0.65) & despill_band
    if np.any(low_a):
        blend_w = np.clip(alpha[low_a] / 0.65, 0.0, 1.0)[:, None]
        out_rgb[low_a] = blend_w * out_rgb[low_a] + (1.0 - blend_w) * propagated_edge[low_a]

    # Strict despill across the ENTIRE despill_band for any pixel with alpha > 0 and residual m > 0
    active_edge = despill_band & (alpha > 0.0)
    r_e = out_rgb[:, :, 0]
    g_e = out_rgb[:, :, 1]
    b_e = out_rgb[:, :, 2]
    m_e = np.minimum(r_e, b_e) - g_e
    spill_mask = active_edge & (m_e > 0.0)
    if np.any(spill_mask):
        # Pull magenta spill cleanly out: lower B below G, nudge R down, and bias dark outlines toward warm #2A1E1B
        ex = m_e[spill_mask]
        rs = r_e[spill_mask]
        gs = g_e[spill_mask]
        bs = b_e[spill_mask]
        # Replace B with min(B, G - 2), reduce R excess proportionally, keep warmth
        new_b = np.clip(np.minimum(bs - ex * 1.15, gs - 2.0), 0.0, 255.0)
        new_r = np.clip(rs - ex * 0.70, gs, 255.0)
        # If pixel is dark outline (luma < 90), gently blend 35% toward clean propagated dark outline / #2A1E1B
        luma = 0.299 * new_r + 0.587 * gs + 0.114 * new_b
        dark_w = np.clip((95.0 - luma) / 70.0, 0.0, 0.55)
        prop_s = propagated_edge[spill_mask]
        # Ensure propagated color itself has no magenta
        pm = np.minimum(prop_s[:, 0], prop_s[:, 2]) - prop_s[:, 1]
        bad_prop = pm > 0.0
        prop_s[bad_prop] = np.array([42.0, 30.0, 27.0], dtype=np.float32)

        final_r = (1.0 - dark_w) * new_r + dark_w * prop_s[:, 0]
        final_g = (1.0 - dark_w) * gs + dark_w * prop_s[:, 1]
        final_b = (1.0 - dark_w) * new_b + dark_w * prop_s[:, 2]
        # Guarantee min(R, B) <= G strictly
        final_b = np.minimum(final_b, np.maximum(final_g - 1.0, 0.0))

        out_rgb[spill_mask, 0] = np.clip(final_r, 0.0, 255.0)
        out_rgb[spill_mask, 1] = np.clip(final_g, 0.0, 255.0)
        out_rgb[spill_mask, 2] = np.clip(final_b, 0.0, 255.0)

    # Step 5: Bleed despilled edge RGB outward into alpha==0 pixels (prevents bilinear halo in Godot!)
    valid_fg = alpha > 0.0
    bled_rgb = propagate_nearest_rgb(out_rgb, valid_fg, steps=4)
    out_rgb[~valid_fg] = bled_rgb[~valid_fg]
    # Far-background transparent pixels set to dark warm brown (42, 30, 27) with alpha=0
    far_bg = ~binary_dilate_3x3(valid_fg, iterations=4)
    out_rgb[far_bg] = [42.0, 30.0, 27.0]

    # Step 6: Tight crop to non-zero alpha bounding box (with 1px clean transparent safety margin)
    ys, xs = np.where(alpha > 0.0)
    tx0 = max(0, int(xs.min()) - 1)
    ty0 = max(0, int(ys.min()) - 1)
    tx1 = min(alpha.shape[1], int(xs.max()) + 2)
    ty1 = min(alpha.shape[0], int(ys.max()) + 2)

    rgba = np.zeros((ty1 - ty0, tx1 - tx0, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(np.rint(out_rgb[ty0:ty1, tx0:tx1]), 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(np.rint(alpha[ty0:ty1, tx0:tx1] * 255.0), 0, 255).astype(np.uint8)

    meta: dict[str, Any] = {
        "raw_tight_size": [int(tx1 - tx0), int(ty1 - ty0)],
    }
    if hole_info is not None:
        meta["hole_raw"] = {
            "hole_pixels": hole_info["hole_pixels_raw"],
            "center_x": round(hole_info["center_x_in_padded"] - tx0, 2),
            "center_y": round(hole_info["center_y_in_padded"] - ty0, 2),
            "radius_x": round(hole_info["radius_x_raw"], 2),
            "radius_y": round(hole_info["radius_y_raw"], 2),
        }
    return Image.fromarray(rgba, mode="RGBA"), meta


def resize_rgba_clean(img: Image.Image, target_w: int, target_h: int) -> Image.Image:
    """High-precision premultiplied RGBA resize with edge RGB bleed for zero halo."""
    # Pillow's RGBA Lanczos performs premultiplied alpha resampling internally
    resized = img.resize((target_w, target_h), Image.Resampling.LANCZOS)
    arr = np.asarray(resized, dtype=np.uint8).copy()
    # Post-resize strict boundary despill guarantee & alpha==0 edge color bleed
    a = arr[:, :, 3]
    transparent = a == 0
    near_trans = binary_dilate_3x3(transparent, iterations=3) & (~transparent)
    if np.any(near_trans):
        r = arr[:, :, 0].astype(np.int16)
        g = arr[:, :, 1].astype(np.int16)
        b = arr[:, :, 2].astype(np.int16)
        m = np.minimum(r, b) - g
        fix = near_trans & (m > 0)
        if np.any(fix):
            arr[fix, 2] = np.clip(np.minimum(b[fix], g[fix] - 1), 0, 255).astype(np.uint8)
    # Re-bleed edge RGB into alpha==0 neighbors so Godot Texture2D linear sampling stays spotless
    valid = a > 0
    bled = propagate_nearest_rgb(arr[:, :, :3].astype(np.float32), valid, steps=2)
    near_fg_trans = binary_dilate_3x3(valid, iterations=2) & transparent
    arr[near_fg_trans, :3] = np.clip(np.rint(bled[near_fg_trans]), 0, 255).astype(np.uint8)
    far_trans = transparent & (~near_fg_trans)
    arr[far_trans, :3] = [42, 30, 27]
    return Image.fromarray(arr, mode="RGBA")


def fit_square_icon(img: Image.Image, size: int = 128, pad: int = 6) -> Image.Image:
    """Center an icon inside a uniform square RGBA canvas preserving aspect ratio."""
    inner = size - 2 * pad
    w, h = img.size
    scale = min(inner / w, inner / h)
    nw = max(1, int(round(w * scale)))
    nh = max(1, int(round(h * scale)))
    scaled = resize_rgba_clean(img, nw, nh)
    canvas = Image.new("RGBA", (size, size), (42, 30, 27, 0))
    ox = (size - nw) // 2
    oy = (size - nh) // 2
    canvas.paste(scaled, (ox, oy))
    return canvas


def inspect_fringe_metrics(img: Image.Image, *, check_hole_center: tuple[float, float] | None = None) -> dict[str, Any]:
    """Quantify boundary magenta fringe pixels (3px strict + 6px deep crevice) and inner-hole transparency."""
    arr = np.asarray(img.convert("RGBA"), dtype=np.int16)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    transparent = a == 0
    edge_band = binary_dilate_3x3(transparent, iterations=3) & (a >= 8)
    deep_band = binary_dilate_3x3(transparent, iterations=6) & (a >= 8)
    m = np.minimum(r, b) - g
    # Strict check on 3px edge band (m > 0) + magenta-hue deep crevice check up to 6px (m > 24 & B >= 0.65*R,
    # catching trapped V-notch magenta while preserving rose glass refraction on the red potion where m <= 16).
    fringe_strict = int((edge_band & (m > 0)).sum())
    fringe_deep = int((deep_band & (m > 24) & (b >= (r * 0.65))).sum())
    max_edge_m = int(m[edge_band].max()) if np.any(edge_band) else 0
    deep_mag_mask = deep_band & (b >= (r * 0.65))
    max_deep_m = int(m[deep_mag_mask].max()) if np.any(deep_mag_mask) else 0
    res: dict[str, Any] = {
        "width": img.width,
        "height": img.height,
        "opaque_px": int((a == 255).sum()),
        "semi_alpha_px": int(((a > 0) & (a < 255)).sum()),
        "transparent_px": int((a == 0).sum()),
        "magenta_fringe_px": fringe_strict,
        "magenta_fringe_deep_px": fringe_deep,
        "max_boundary_m": max_edge_m,
        "max_deep_band_m": max_deep_m,
    }
    if check_hole_center is not None:
        cx, cy = int(round(check_hole_center[0])), int(round(check_hole_center[1]))
        cx = max(0, min(img.width - 1, cx))
        cy = max(0, min(img.height - 1, cy))
        # Check 11x11 patch around center
        patch = a[max(0, cy - 5) : cy + 6, max(0, cx - 5) : cx + 6]
        res["inner_hole_center_alpha_max"] = int(patch.max())
        res["inner_hole_clear"] = bool(patch.max() == 0)
    return res


def render_nine_patch(
    src: Image.Image,
    target_w: int,
    target_h: int,
    left: int,
    top: int,
    right: int,
    bottom: int,
) -> Image.Image:
    """Standard Godot-equivalent NinePatchRect / StyleBoxTexture 9-slice renderer.

    The 4 corners (left x top, right x top, left x bottom, right x bottom) are copied 1:1
    with zero scaling; edge strips stretch along one axis; the center stretches along both axes.
    """
    src = src.convert("RGBA")
    sw, sh = src.size
    if target_w < left + right or target_h < top + bottom:
        raise ValueError(
            f"Target ({target_w}x{target_h}) smaller than 9-slice margins "
            f"(L+R={left + right}, T+B={top + bottom})"
        )

    out = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    mw_src = sw - left - right
    mh_src = sh - top - bottom
    mw_dst = target_w - left - right
    mh_dst = target_h - top - bottom

    # 4 Corners: exact 1:1 paste (zero deformation)
    out.paste(src.crop((0, 0, left, top)), (0, 0))
    out.paste(src.crop((sw - right, 0, sw, top)), (target_w - right, 0))
    out.paste(src.crop((0, sh - bottom, left, sh)), (0, target_h - bottom))
    out.paste(src.crop((sw - right, sh - bottom, sw, sh)), (target_w - right, target_h - bottom))

    # Top & Bottom edges (stretch horizontally only)
    if mw_dst > 0 and mw_src > 0:
        if top > 0:
            top_strip = src.crop((left, 0, sw - right, top)).resize((mw_dst, top), Image.Resampling.BILINEAR)
            out.paste(top_strip, (left, 0))
        if bottom > 0:
            bot_strip = src.crop((left, sh - bottom, sw - right, sh)).resize(
                (mw_dst, bottom), Image.Resampling.BILINEAR
            )
            out.paste(bot_strip, (left, target_h - bottom))

    # Left & Right edges (stretch vertically only)
    if mh_dst > 0 and mh_src > 0:
        if left > 0:
            left_strip = src.crop((0, top, left, sh - bottom)).resize((left, mh_dst), Image.Resampling.BILINEAR)
            out.paste(left_strip, (0, top))
        if right > 0:
            right_strip = src.crop((sw - right, top, sw, sh - bottom)).resize(
                (right, mh_dst), Image.Resampling.BILINEAR
            )
            out.paste(right_strip, (target_w - right, top))

    # Center patch (stretch both axes)
    if mw_dst > 0 and mh_dst > 0 and mw_src > 0 and mh_src > 0:
        center = src.crop((left, top, sw - right, sh - bottom)).resize(
            (mw_dst, mh_dst), Image.Resampling.BILINEAR
        )
        out.paste(center, (left, top))

    return out


def verify_nine_patch_corners_exact(
    src: Image.Image,
    stretched: Image.Image,
    left: int,
    top: int,
    right: int,
    bottom: int,
) -> dict[str, Any]:
    """Verify all 4 corners in stretched output are bit-exact 1:1 copies of src corners."""
    s_arr = np.asarray(src.convert("RGBA"), dtype=np.int16)
    d_arr = np.asarray(stretched.convert("RGBA"), dtype=np.int16)
    sh, sw, _ = s_arr.shape
    dh, dw, _ = d_arr.shape
    diffs = {
        "top_left": int(np.abs(s_arr[:top, :left] - d_arr[:top, :left]).max()),
        "top_right": int(np.abs(s_arr[:top, sw - right :] - d_arr[:top, dw - right :]).max()),
        "bottom_left": int(np.abs(s_arr[sh - bottom :, :left] - d_arr[dh - bottom :, :left]).max()),
        "bottom_right": int(
            np.abs(s_arr[sh - bottom :, sw - right :] - d_arr[dh - bottom :, dw - right :]).max()
        ),
    }
    return {
        "target_size": [dw, dh],
        "corner_max_abs_diff": diffs,
        "corners_1to1_exact": all(v == 0 for v in diffs.values()),
    }


def make_checkerboard(w: int, h: int, cell: int = 12, c1=(214, 214, 218), c2=(186, 186, 192)) -> Image.Image:
    """Create a neutral light-grey transparency checkerboard."""
    yy, xx = np.indices((h, w))
    grid = ((xx // cell) + (yy // cell)) % 2
    arr = np.empty((h, w, 3), dtype=np.uint8)
    arr[grid == 0] = c1
    arr[grid == 1] = c2
    return Image.fromarray(arr, mode="RGB")


def draw_dashed_rect_lines(
    draw: ImageDraw.ImageDraw,
    ox: int,
    oy: int,
    w: int,
    h: int,
    left: int,
    top: int,
    right: int,
    bottom: int,
    color=(0, 220, 255, 230),
    dash: int = 5,
    gap: int = 4,
) -> None:
    """Draw 9-slice L/T/R/B dashed guide lines over an asset preview."""
    # Vertical lines at left and w - right
    for lx in (ox + left, ox + w - right):
        y = oy
        while y < oy + h:
            draw.line([(lx, y), (lx, min(oy + h, y + dash))], fill=color, width=1)
            y += dash + gap
    # Horizontal lines at top and h - bottom
    for ly in (oy + top, oy + h - bottom):
        x = ox
        while x < ox + w:
            draw.line([(x, ly), (min(ox + w, x + dash), ly)], fill=color, width=1)
            x += dash + gap


def slice_all_sheets() -> dict[str, Any]:
    KIT_OUT_DIR.mkdir(parents=True, exist_ok=True)
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

    s1_arr = np.asarray(Image.open(SHEET1_PATH).convert("RGB"), dtype=np.uint8)
    s2_arr = np.asarray(Image.open(SHEET2_PATH).convert("RGB"), dtype=np.uint8)
    s3_arr = np.asarray(Image.open(SHEET3_PATH).convert("RGB"), dtype=np.uint8)

    def detect_sheet_comps(arr: np.ndarray) -> list[dict[str, Any]]:
        a16 = arr[::2, ::2].astype(np.int16)
        m = np.minimum(a16[:, :, 0], a16[:, :, 2]) - a16[:, :, 1]
        fg = m < 80
        comps = find_connected_components(fg, min_area=350)
        for c in comps:
            x0, y0, x1, y1 = c["bbox"]
            c["bbox"] = (x0 * 2, y0 * 2, min(arr.shape[1], x1 * 2), min(arr.shape[0], y1 * 2))
            c["cx"] *= 2.0
            c["cy"] *= 2.0
            c["area"] *= 4
        return comps

    c1 = detect_sheet_comps(s1_arr)
    c2 = detect_sheet_comps(s2_arr)
    c3 = detect_sheet_comps(s3_arr)

    assert len(c1) == 4, f"Sheet 1 expected 4 comps, got {len(c1)}"
    assert len(c2) == 8, f"Sheet 2 expected 8 comps, got {len(c2)}"
    assert len(c3) == 8, f"Sheet 3 expected 8 comps, got {len(c3)}"

    # Classify Sheet 1 components: 1 left window frame + 3 right buttons sorted top->bottom
    c1_left = [c for c in c1 if c["cx"] < 680]
    c1_right = sorted([c for c in c1 if c["cx"] >= 680], key=lambda c: c["cy"])
    assert len(c1_left) == 1 and len(c1_right) == 3

    # Classify Sheet 2 components: 2 left cursors top->bottom + 6 right bars top->bottom
    c2_left = sorted([c for c in c2 if c["cx"] < 580], key=lambda c: c["cy"])
    c2_right = sorted([c for c in c2 if c["cx"] >= 580], key=lambda c: c["cy"])
    assert len(c2_left) == 2 and len(c2_right) == 6

    # Classify Sheet 3 components: 5 top icons left->right + 3 bottom turn slots left->right
    c3_top = sorted([c for c in c3 if c["cy"] < 300], key=lambda c: c["cx"])
    c3_bot = sorted([c for c in c3 if c["cy"] >= 300], key=lambda c: c["cx"])
    assert len(c3_top) == 5 and len(c3_bot) == 3

    specs: list[dict[str, Any]] = [
        # Sheet 1
        {
            "id": "window_frame_9slice",
            "filename": "window_frame_9slice.png",
            "sheet": "sheet1",
            "category": "frame_9slice",
            "label_zh": "羊皮木框九宫格窗口",
            "comp": c1_left[0],
            "arr": s1_arr,
            "target_size": (256, 276),
            "nine_slice": {"left": 56, "top": 60, "right": 56, "bottom": 60},
            "allow_holes": False,
        },
        {
            "id": "btn_normal_9slice",
            "filename": "btn_normal_9slice.png",
            "sheet": "sheet1",
            "category": "button_9slice",
            "label_zh": "指令按钮·常态",
            "comp": c1_right[0],
            "arr": s1_arr,
            "target_size": (196, 64),
            "nine_slice": {"left": 18, "top": 15, "right": 18, "bottom": 15},
            "allow_holes": False,
        },
        {
            "id": "btn_selected_9slice",
            "filename": "btn_selected_9slice.png",
            "sheet": "sheet1",
            "category": "button_9slice",
            "label_zh": "指令按钮·选中态",
            "comp": c1_right[1],
            "arr": s1_arr,
            "target_size": (196, 64),
            "nine_slice": {"left": 18, "top": 15, "right": 18, "bottom": 15},
            "allow_holes": False,
        },
        {
            "id": "btn_disabled_9slice",
            "filename": "btn_disabled_9slice.png",
            "sheet": "sheet1",
            "category": "button_9slice",
            "label_zh": "指令按钮·禁用态",
            "comp": c1_right[2],
            "arr": s1_arr,
            "target_size": (196, 64),
            "nine_slice": {"left": 18, "top": 15, "right": 18, "bottom": 15},
            "allow_holes": False,
        },
        # Sheet 2 - Cursors
        {
            "id": "cursor_menu_right",
            "filename": "cursor_menu_right.png",
            "sheet": "sheet2",
            "category": "cursor",
            "label_zh": "风羽叶菜单光标",
            "comp": c2_left[0],
            "arr": s2_arr,
            "target_size": (224, 78),
            "nine_slice": None,
            "allow_holes": False,
        },
        {
            "id": "cursor_target_down",
            "filename": "cursor_target_down.png",
            "sheet": "sheet2",
            "category": "cursor",
            "label_zh": "风羽叶头顶目标光标",
            "comp": c2_left[1],
            "arr": s2_arr,
            "target_size": (76, 224),
            "nine_slice": None,
            "allow_holes": False,
        },
        # Sheet 2 - 6 Bars
        {
            "id": "bar_track_9slice",
            "filename": "bar_track_9slice.png",
            "sheet": "sheet2",
            "category": "bar_9slice",
            "label_zh": "HP/MP 通用槽底框",
            "comp": c2_right[0],
            "arr": s2_arr,
            "target_size": (288, 36),
            "nine_slice": {"left": 18, "top": 10, "right": 18, "bottom": 10},
            "allow_holes": False,
        },
        {
            "id": "bar_hp_fill_9slice",
            "filename": "bar_hp_fill_9slice.png",
            "sheet": "sheet2",
            "category": "bar_9slice",
            "label_zh": "HP 翠绿填充条",
            "comp": c2_right[1],
            "arr": s2_arr,
            "target_size": (284, 30),
            "nine_slice": {"left": 16, "top": 8, "right": 16, "bottom": 8},
            "allow_holes": False,
        },
        {
            "id": "bar_hp_delay_fill_9slice",
            "filename": "bar_hp_delay_fill_9slice.png",
            "sheet": "sheet2",
            "category": "bar_9slice",
            "label_zh": "HP 延迟扣血警示条",
            "comp": c2_right[2],
            "arr": s2_arr,
            "target_size": (284, 30),
            "nine_slice": {"left": 16, "top": 8, "right": 16, "bottom": 8},
            "allow_holes": False,
        },
        {
            "id": "bar_mp_fill_9slice",
            "filename": "bar_mp_fill_9slice.png",
            "sheet": "sheet2",
            "category": "bar_9slice",
            "label_zh": "MP 天蓝填充条",
            "comp": c2_right[3],
            "arr": s2_arr,
            "target_size": (284, 30),
            "nine_slice": {"left": 16, "top": 8, "right": 16, "bottom": 8},
            "allow_holes": False,
        },
        {
            "id": "bar_limit_track_9slice",
            "filename": "bar_limit_track_9slice.png",
            "sheet": "sheet2",
            "category": "bar_9slice",
            "label_zh": "极限槽太阳章底框",
            "comp": c2_right[4],
            "arr": s2_arr,
            "target_size": (326, 68),
            "nine_slice": {"left": 54, "top": 22, "right": 68, "bottom": 22},
            "allow_holes": False,
        },
        {
            "id": "bar_limit_fill_9slice",
            "filename": "bar_limit_fill_9slice.png",
            "sheet": "sheet2",
            "category": "bar_9slice",
            "label_zh": "极限槽鎏金斜纹填充",
            "comp": c2_right[5],
            "arr": s2_arr,
            "target_size": (284, 30),
            "nine_slice": {"left": 16, "top": 8, "right": 16, "bottom": 8},
            "allow_holes": False,
        },
        # Sheet 3 - 5 Icons
        {
            "id": "icon_attack",
            "filename": "icon_attack.png",
            "sheet": "sheet3",
            "category": "icon",
            "label_zh": "攻击图标",
            "comp": c3_top[0],
            "arr": s3_arr,
            "square_icon": 128,
            "nine_slice": None,
            "allow_holes": False,
        },
        {
            "id": "icon_skill",
            "filename": "icon_skill.png",
            "sheet": "sheet3",
            "category": "icon",
            "label_zh": "技能图标",
            "comp": c3_top[1],
            "arr": s3_arr,
            "square_icon": 128,
            "nine_slice": None,
            "allow_holes": False,
        },
        {
            "id": "icon_item",
            "filename": "icon_item.png",
            "sheet": "sheet3",
            "category": "icon",
            "label_zh": "道具图标",
            "comp": c3_top[2],
            "arr": s3_arr,
            "square_icon": 128,
            "nine_slice": None,
            "allow_holes": False,
        },
        {
            "id": "icon_defend",
            "filename": "icon_defend.png",
            "sheet": "sheet3",
            "category": "icon",
            "label_zh": "防御图标",
            "comp": c3_top[3],
            "arr": s3_arr,
            "square_icon": 128,
            "nine_slice": None,
            "allow_holes": False,
        },
        {
            "id": "icon_limit",
            "filename": "icon_limit.png",
            "sheet": "sheet3",
            "category": "icon",
            "label_zh": "极限必杀图标",
            "comp": c3_top[4],
            "arr": s3_arr,
            "square_icon": 128,
            "nine_slice": None,
            "allow_holes": False,
        },
        # Sheet 3 - 3 Hollow Turn Slots (exact uniform 0.5x scale so inner portrait radius matches ~60px!)
        {
            "id": "turn_slot_active",
            "filename": "turn_slot_active.png",
            "sheet": "sheet3",
            "category": "turn_slot",
            "label_zh": "行动顺序·当前太阳框",
            "comp": c3_bot[0],
            "arr": s3_arr,
            "uniform_scale": 0.5,
            "nine_slice": None,
            "allow_holes": True,
        },
        {
            "id": "turn_slot_ally",
            "filename": "turn_slot_ally.png",
            "sheet": "sheet3",
            "category": "turn_slot",
            "label_zh": "行动顺序·我方木铜框",
            "comp": c3_bot[1],
            "arr": s3_arr,
            "uniform_scale": 0.5,
            "nine_slice": None,
            "allow_holes": True,
        },
        {
            "id": "turn_slot_enemy",
            "filename": "turn_slot_enemy.png",
            "sheet": "sheet3",
            "category": "turn_slot",
            "label_zh": "行动顺序·敌方铁红框",
            "comp": c3_bot[2],
            "arr": s3_arr,
            "uniform_scale": 0.5,
            "nine_slice": None,
            "allow_holes": True,
        },
    ]

    assets_manifest: dict[str, Any] = {}
    exported_imgs: dict[str, Image.Image] = {}
    total_fringe = 0
    total_deep_fringe = 0

    for spec in specs:
        aid = spec["id"]
        raw_img, meta = key_and_despill_crop(
            spec["arr"],
            spec["comp"]["bbox"],
            allow_inner_holes=spec["allow_holes"],
        )

        hole_scaled = None
        if "square_icon" in spec:
            final_img = fit_square_icon(raw_img, size=spec["square_icon"], pad=6)
        elif "uniform_scale" in spec:
            sc = spec["uniform_scale"]
            nw = max(1, int(round(raw_img.width * sc)))
            nh = max(1, int(round(raw_img.height * sc)))
            final_img = resize_rgba_clean(raw_img, nw, nh)
            if "hole_raw" in meta:
                hr = meta["hole_raw"]
                sx = nw / raw_img.width
                sy = nh / raw_img.height
                hole_scaled = {
                    "center_x": round(hr["center_x"] * sx, 2),
                    "center_y": round(hr["center_y"] * sy, 2),
                    "radius_x": round(hr["radius_x"] * sx, 2),
                    "radius_y": round(hr["radius_y"] * sy, 2),
                    "recommended_portrait_radius": int(round(min(hr["radius_x"] * sx, hr["radius_y"] * sy) + 3)),
                }
        else:
            tw, th = spec["target_size"]
            final_img = resize_rgba_clean(raw_img, tw, th)

        out_path = KIT_OUT_DIR / spec["filename"]
        final_img.save(out_path, format="PNG", compress_level=6)
        exported_imgs[aid] = final_img

        hole_center = (
            (hole_scaled["center_x"], hole_scaled["center_y"]) if hole_scaled is not None else None
        )
        qa = inspect_fringe_metrics(final_img, check_hole_center=hole_center)
        total_fringe += qa["magenta_fringe_px"]
        total_deep_fringe += qa["magenta_fringe_deep_px"]

        entry: dict[str, Any] = {
            "id": aid,
            "filename": spec["filename"],
            "godot_res_path": f"res://assets/ui_round5/kit/{spec['filename']}",
            "abs_path": str(out_path).replace("\\", "/"),
            "category": spec["category"],
            "label_zh": spec["label_zh"],
            "source_sheet": spec["sheet"],
            "raw_bbox": list(spec["comp"]["bbox"]),
            "raw_tight_size": meta["raw_tight_size"],
            "size": [final_img.width, final_img.height],
            "bytes": out_path.stat().st_size,
            "nine_slice": spec["nine_slice"],
            "qa": qa,
        }
        if hole_scaled is not None:
            entry["inner_hole"] = hole_scaled
        assets_manifest[aid] = entry

    # Run real 9-slice stretch verifications
    stretch_tests: dict[str, Any] = {}
    wf = exported_imgs["window_frame_9slice"]
    wf_m = assets_manifest["window_frame_9slice"]["nine_slice"]
    wf_cases = [
        ("wide_dialogue_620x160", 620, 160),
        ("tall_command_240x320", 240, 320),
        ("square_victory_340x240", 340, 240),
    ]
    stretch_tests["window_frame_9slice"] = {}
    for cname, tw, th in wf_cases:
        st = render_nine_patch(wf, tw, th, wf_m["left"], wf_m["top"], wf_m["right"], wf_m["bottom"])
        st.save(SCRATCH_DIR / f"verify_9slice_{cname}.png")
        stretch_tests["window_frame_9slice"][cname] = verify_nine_patch_corners_exact(
            wf, st, wf_m["left"], wf_m["top"], wf_m["right"], wf_m["bottom"]
        )

    for bid in ("btn_normal_9slice", "btn_selected_9slice", "btn_disabled_9slice"):
        bimg = exported_imgs[bid]
        bm = assets_manifest[bid]["nine_slice"]
        st = render_nine_patch(bimg, 280, 64, bm["left"], bm["top"], bm["right"], bm["bottom"])
        stretch_tests[bid] = verify_nine_patch_corners_exact(
            bimg, st, bm["left"], bm["top"], bm["right"], bm["bottom"]
        )

    for bar_id, tw, th in (
        ("bar_track_9slice", 260, 32),
        ("bar_limit_track_9slice", 420, 68),
    ):
        bimg = exported_imgs[bar_id]
        bm = assets_manifest[bar_id]["nine_slice"]
        st = render_nine_patch(bimg, tw, th, bm["left"], bm["top"], bm["right"], bm["bottom"])
        stretch_tests[bar_id] = verify_nine_patch_corners_exact(
            bimg, st, bm["left"], bm["top"], bm["right"], bm["bottom"]
        )

    # Verify potion red liquid alpha==255 & color integrity
    pot_arr = np.asarray(exported_imgs["icon_item"], dtype=np.uint8)
    # Center-lower region of 128x128 potion where red liquid sits (~y=82..100, x=54..74)
    pot_liquid = pot_arr[82:102, 54:74]
    potion_integrity = {
        "liquid_alpha_min": int(pot_liquid[:, :, 3].min()),
        "liquid_mean_rgb": [round(float(pot_liquid[:, :, c].mean()), 1) for c in range(3)],
        "liquid_preserved_100pct": bool(int(pot_liquid[:, :, 3].min()) == 255 and pot_liquid[:, :, 0].mean() > 140),
    }

    all_holes_clear = all(
        assets_manifest[k]["qa"].get("inner_hole_clear", False)
        for k in ("turn_slot_active", "turn_slot_ally", "turn_slot_enemy")
    )
    all_9slice_exact = all(
        v["corners_1to1_exact"]
        for v in list(stretch_tests["window_frame_9slice"].values())
        + [
            stretch_tests["btn_normal_9slice"],
            stretch_tests["btn_selected_9slice"],
            stretch_tests["btn_disabled_9slice"],
            stretch_tests["bar_track_9slice"],
            stretch_tests["bar_limit_track_9slice"],
        ]
    )

    manifest = {
        "schema_version": "1.0",
        "generated_at_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "project": "晨风镇物语 (Windbell Hamlet) — Round 5 Part 1 UI Kit",
        "theme": "方案 A · 晨风羊皮手账 (Warm Parchment & Carved Wood + Brass)",
        "kit_dir_godot": "res://assets/ui_round5/kit/",
        "kit_dir_abs": str(KIT_OUT_DIR).replace("\\", "/"),
        "asset_count": len(assets_manifest),
        "qa_summary": {
            "total_magenta_fringe_px": total_fringe,
            "total_magenta_fringe_deep_px": total_deep_fringe,
            "zero_magenta_fringe_all_20": (total_fringe == 0 and total_deep_fringe == 0),
            "all_3_turn_slot_holes_transparent": all_holes_clear,
            "all_9slice_corners_1to1_exact": all_9slice_exact,
            "potion_red_liquid_integrity": potion_integrity,
            "overall_status": (
                "PASS"
                if (
                    len(assets_manifest) == 20
                    and total_fringe == 0
                    and total_deep_fringe == 0
                    and all_holes_clear
                    and all_9slice_exact
                    and potion_integrity["liquid_preserved_100pct"]
                )
                else "FAIL"
            ),
        },
        "nine_slice_verification": stretch_tests,
        "assets": assets_manifest,
    }

    payload_text = json.dumps(manifest, indent=2, ensure_ascii=False)
    MANIFEST_GODOT_PATH.write_text(payload_text, encoding="utf-8")
    MANIFEST_DOCS_PATH.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST_DOCS_PATH.write_text(payload_text, encoding="utf-8")

    # Build quick visual edge-audit sheet (over checkerboard + dark bg + 9-slice guide lines)
    build_edge_audit_sheet(exported_imgs, assets_manifest, SCRATCH_DIR / "kit_edge_audit.png")
    return manifest


def build_edge_audit_sheet(
    imgs: dict[str, Image.Image],
    manifest_assets: dict[str, Any],
    out_path: Path,
) -> None:
    """Create a diagnostic sheet inspecting all 20 sprites on checkerboard with 9-slice guides."""
    cols = 5
    cell_w, cell_h = 340, 290
    pad = 14
    rows = math.ceil(len(imgs) / cols)
    canvas = Image.new("RGB", (cols * cell_w + (cols + 1) * pad, rows * cell_h + (rows + 1) * pad), (32, 34, 40))
    draw = ImageDraw.Draw(canvas)

    order = list(manifest_assets.keys())
    for idx, aid in enumerate(order):
        r, c = divmod(idx, cols)
        x0 = pad + c * (cell_w + pad)
        y0 = pad + r * (cell_h + pad)
        im = imgs[aid]
        info = manifest_assets[aid]

        # Checkerboard box
        cb_h = cell_h - 46
        cb = make_checkerboard(cell_w, cb_h, cell=10)
        # Fit sprite inside checkerboard box with margin
        max_w, max_h = cell_w - 20, cb_h - 20
        sc = min(1.0, max_w / im.width, max_h / im.height)
        dw, dh = int(round(im.width * sc)), int(round(im.height * sc))
        disp = im if sc == 1.0 else im.resize((dw, dh), Image.Resampling.LANCZOS)
        ox = (cell_w - dw) // 2
        oy = (cb_h - dh) // 2
        cb_rgba = cb.convert("RGBA")
        cb_rgba.alpha_composite(disp, (ox, oy))
        if info["nine_slice"] is not None:
            ns = info["nine_slice"]
            d_cb = ImageDraw.Draw(cb_rgba)
            draw_dashed_rect_lines(
                d_cb,
                ox,
                oy,
                dw,
                dh,
                int(round(ns["left"] * sc)),
                int(round(ns["top"] * sc)),
                int(round(ns["right"] * sc)),
                int(round(ns["bottom"] * sc)),
                color=(0, 230, 255, 240),
            )
        canvas.paste(cb_rgba.convert("RGB"), (x0, y0))
        fringe = info["qa"]["magenta_fringe_px"]
        ns_txt = (
            f" 9S({info['nine_slice']['left']},{info['nine_slice']['top']},{info['nine_slice']['right']},{info['nine_slice']['bottom']})"
            if info["nine_slice"]
            else ""
        )
        draw.text((x0 + 4, y0 + cb_h + 4), f"{aid} [{im.width}x{im.height}]", fill=(245, 225, 165))
        draw.text(
            (x0 + 4, y0 + cb_h + 22),
            f"fringe={fringe} maxM={info['qa']['max_boundary_m']}{ns_txt}",
            fill=(130, 240, 150) if fringe == 0 else (255, 90, 90),
        )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG")


if __name__ == "__main__":
    result = slice_all_sheets()
    print(json.dumps(result["qa_summary"], indent=2, ensure_ascii=False))
    print("9-slice verification:")
    for k, v in result["nine_slice_verification"].items():
        print(" ", k, "->", v)
    if result["qa_summary"]["overall_status"] != "PASS":
        raise SystemExit(1)
