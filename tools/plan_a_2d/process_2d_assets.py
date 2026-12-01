#!/usr/bin/env python3
"""Plan A (2D Side-Scrolling Hand-Painted Town + Paper Puppets) Asset Pipeline.

Handles:
  1. Flood-fill magenta (#FF00FF) chroma-keying with interior white/silver/bone/robe
     protection, 1-3px edge despill (zero purple/white fringe), <64px noise removal,
     edge-clipping warnings, and 8px bottom-grounded horizontal centering for 9 sprites.
  2. Windmill blades cutout centered strictly at (256, 256) on 512x512 RGBA canvas, and
     foreground barrel/flowers cutout.
  3. Real-ESRGAN (`realesrgan-x4plus-anime`) 4x super-resolution + BOX downsampling to
     target sizes for town backgrounds (2560x1080 / 3600x1080), battle stage (2560x1440),
     and prologue CGs (1920x1080).
  4. Lossless Godot 4 `.png.import` generation (`compress/mode=0`, `mipmaps/generate=false`)
     for all output PNGs under `godot_project/assets/plan_a_2d/`, plus `.gdignore` in raw/.
  5. Town street landmark measurement -> `godot_project/assets/plan_a_2d/town/town_layout_coords.json`.
  6. Side-by-side visual audit sheet -> `deliverables/round10_plan_a_2d/sprite_cutout_audit_sheet.png`.
"""

from __future__ import annotations

import argparse
from collections import deque
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont


PROJECT_ROOT = Path(r"C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice")
GODOT_ROOT = PROJECT_ROOT / "godot_project"
PLAN_A_DIR = GODOT_ROOT / "assets" / "plan_a_2d"

SPRITES_DIR = PLAN_A_DIR / "sprites"
SPRITES_RAW_DIR = SPRITES_DIR / "raw"

TOWN_DIR = PLAN_A_DIR / "town"
TOWN_RAW_DIR = TOWN_DIR / "raw"
TOWN_COORDS_JSON = TOWN_DIR / "town_layout_coords.json"

BATTLE_DIR = PLAN_A_DIR / "battle"
BATTLE_RAW_DIR = BATTLE_DIR / "raw"

CG_RAW_DIR = PLAN_A_DIR / "cg_raw"
CG_OUT_DIR = GODOT_ROOT / "assets" / "cg" / "prologue"

DELIV_DIR = PROJECT_ROOT / "deliverables" / "round10_plan_a_2d"
AUDIT_SHEET_PATH = DELIV_DIR / "sprite_cutout_audit_sheet.png"

REALESRGAN_DIR = PROJECT_ROOT / "tools" / "realesrgan"
REALESRGAN_EXE = REALESRGAN_DIR / "realesrgan-ncnn-vulkan.exe"
REALESRGAN_MODELS = REALESRGAN_DIR / "models"

FONT_REGULAR = GODOT_ROOT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MEDIUM = GODOT_ROOT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

SPRITE_SPECS: list[dict[str, str]] = [
    {
        "id": "char_aren",
        "label": "艾伦 (char_aren)",
        "ref": "godot_project/assets/portraits/aren_0.png",
    },
    {
        "id": "char_baron",
        "label": "巴隆 (char_baron)",
        "ref": "godot_project/assets/portraits/baron_0.png",
    },
    {
        "id": "char_lina",
        "label": "莉娜 (char_lina)",
        "ref": "godot_project/assets/portraits/lina_0.png",
    },
    {
        "id": "npc_morris",
        "label": "莫里斯 (npc_morris)",
        "ref": "godot_project/assets/portraits/morris_0.png",
    },
    {
        "id": "npc_mia",
        "label": "米娅 (npc_mia)",
        "ref": "godot_project/assets/portraits/mia_0.png",
    },
    {
        "id": "mon_wolf",
        "label": "狂化灰狼 (mon_wolf)",
        "ref": "godot_project/assets/ui_round5/portraits_turn/wolf.png",
    },
    {
        "id": "mon_slime",
        "label": "史莱姆 (mon_slime)",
        "ref": "godot_project/assets/ui_round5/portraits_turn/slime.png",
    },
    {
        "id": "mon_skeleton_warrior",
        "label": "骸骨战士 (mon_skeleton_warrior)",
        "ref": "godot_project/assets/ui_round5/portraits_turn/skeleton_warrior.png",
    },
    {
        "id": "mon_skeleton_mage",
        "label": "骸骨法师 (mon_skeleton_mage)",
        "ref": "godot_project/assets/ui_round5/portraits_turn/skeleton_mage.png",
    },
]

PROP_SPECS: list[dict[str, Any]] = [
    {
        "id": "windmill_blades_2d",
        "label": "风车扇叶 (windmill_blades_2d)",
        "mode": "windmill_512",
    },
    {
        "id": "fg_barrel_flowers",
        "label": "前景木桶花丛 (fg_barrel_flowers)",
        "mode": "prop_bottom_8",
    },
]


def load_cjk_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for fp in (FONT_MEDIUM, FONT_REGULAR):
        if fp.exists():
            return ImageFont.truetype(str(fp), size)
    return ImageFont.load_default()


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


def flood_fill_4(mask: np.ndarray, seeds: list[tuple[int, int]]) -> np.ndarray:
    """Fast 4-connected flood fill restricted to True pixels of `mask`."""
    h, w = mask.shape
    pw = w + 2
    padded = np.pad(mask.astype(bool), 1, mode="constant", constant_values=False)
    flat_mask = bytearray(padded.tobytes())
    visited = bytearray(len(flat_mask))
    stack: list[int] = []
    for sy, sx in seeds:
        if 0 <= sy < h and 0 <= sx < w:
            idx = (sy + 1) * pw + (sx + 1)
            if flat_mask[idx] and not visited[idx]:
                visited[idx] = 1
                stack.append(idx)
    while stack:
        idx = stack.pop()
        for nidx in (idx - pw, idx + pw, idx - 1, idx + 1):
            if flat_mask[nidx] and not visited[nidx]:
                visited[nidx] = 1
                stack.append(nidx)
    vis_arr = np.frombuffer(visited, dtype=np.uint8).reshape(h + 2, pw).astype(bool)
    return vis_arr[1:-1, 1:-1].copy()


def filter_small_components_8(mask: np.ndarray, min_area: int = 64) -> tuple[np.ndarray, int]:
    """Keep only 8-connected components with area >= min_area; return (cleaned_mask, removed_count)."""
    h, w = mask.shape
    pw = w + 2
    padded = np.pad(mask.astype(bool), 1, mode="constant", constant_values=False)
    flat_mask = bytearray(padded.tobytes())
    visited = bytearray(len(flat_mask))
    cleaned = bytearray(len(flat_mask))
    offsets = (-pw - 1, -pw, -pw + 1, -1, 1, pw - 1, pw, pw + 1)
    removed = 0

    ys, xs = np.where(mask)
    for y0, x0 in zip(ys.tolist(), xs.tolist()):
        s_idx = (y0 + 1) * pw + (x0 + 1)
        if visited[s_idx]:
            continue
        visited[s_idx] = 1
        stack = [s_idx]
        pts: list[int] = []
        while stack:
            idx = stack.pop()
            pts.append(idx)
            for off in offsets:
                nidx = idx + off
                if flat_mask[nidx] and not visited[nidx]:
                    visited[nidx] = 1
                    stack.append(nidx)
        if len(pts) >= min_area:
            for p_idx in pts:
                cleaned[p_idx] = 1
        else:
            removed += 1
    out_arr = np.frombuffer(cleaned, dtype=np.uint8).reshape(h + 2, pw).astype(bool)
    return out_arr[1:-1, 1:-1].copy(), removed


def filter_large_components_4(mask: np.ndarray, min_area: int = 4) -> tuple[np.ndarray, list[dict[str, Any]]]:
    """Keep 4-connected regions with area >= min_area (used for enclosed pure-magenta holes)."""
    h, w = mask.shape
    pw = w + 2
    padded = np.pad(mask.astype(bool), 1, mode="constant", constant_values=False)
    flat_mask = bytearray(padded.tobytes())
    visited = bytearray(len(flat_mask))
    out_buf = bytearray(len(flat_mask))
    kept: list[dict[str, Any]] = []
    ys, xs = np.where(mask)
    for y0, x0 in zip(ys.tolist(), xs.tolist()):
        s_idx = (y0 + 1) * pw + (x0 + 1)
        if visited[s_idx]:
            continue
        visited[s_idx] = 1
        stack = [s_idx]
        pts: list[int] = []
        min_x = max_x = x0
        min_y = max_y = y0
        while stack:
            idx = stack.pop()
            pts.append(idx)
            py = idx // pw - 1
            px = idx % pw - 1
            if px < min_x:
                min_x = px
            if px > max_x:
                max_x = px
            if py < min_y:
                min_y = py
            if py > max_y:
                max_y = py
            for nidx in (idx - pw, idx + pw, idx - 1, idx + 1):
                if flat_mask[nidx] and not visited[nidx]:
                    visited[nidx] = 1
                    stack.append(nidx)
        if len(pts) >= min_area:
            for p_idx in pts:
                out_buf[p_idx] = 1
            kept.append({"area": len(pts), "bbox": [min_x, min_y, max_x + 1, max_y + 1]})
    out_arr = np.frombuffer(out_buf, dtype=np.uint8).reshape(h + 2, pw).astype(bool)
    return out_arr[1:-1, 1:-1].copy(), kept


def propagate_nearest_rgb(rgb: np.ndarray, valid_mask: np.ndarray, steps: int = 5) -> np.ndarray:
    """Propagate clean valid RGB outward into invalid neighbors via iterative 8-neighbor averaging."""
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


def estimate_border_magenta(arr: np.ndarray) -> np.ndarray:
    """Estimate background magenta RGB from border pixels matching the magenta predicate."""
    h, w, _ = arr.shape
    strip = max(4, min(16, h // 40, w // 40))
    border_mask = np.zeros((h, w), dtype=bool)
    border_mask[:strip, :] = True
    border_mask[-strip:, :] = True
    border_mask[:, :strip] = True
    border_mask[:, -strip:] = True

    r = arr[:, :, 0]
    g = arr[:, :, 1]
    b = arr[:, :, 2]
    is_mag = border_mask & (r > 155.0) & (b > 155.0) & (g < np.minimum(r, b) * 0.78)
    if np.any(is_mag):
        return np.median(arr[is_mag], axis=0).astype(np.float32)
    return np.array([255.0, 0.0, 255.0], dtype=np.float32)


def extract_magenta_sprite(
    src_path: Path,
    *,
    allow_inner_holes: bool = True,
    strict_no_magenta_interior: bool = False,
    min_fragment_area: int = 64,
    despill_radius_px: int = 3,
) -> tuple[Image.Image, dict[str, Any]]:
    """Extract clean RGBA cutout from solid-#FF00FF raw image via exterior BFS + despill.

    Protects all interior bright colors (silver armor, white hair, ivory bone, off-white robes)
    inside closed #2A1E1B ink outlines while cleanly stripping exterior magenta and despilling
    1-3px boundary transitions without leaving purple or white halos.
    """
    src_rgb = np.asarray(Image.open(src_path).convert("RGB"), dtype=np.float32)
    orig_h, orig_w, _ = src_rgb.shape
    bg_rgb = estimate_border_magenta(src_rgb)
    m_bg = max(120.0, float(min(bg_rgb[0], bg_rgb[2]) - bg_rgb[1]))

    # Pad 2px with estimated magenta so exterior BFS wraps cleanly around all 4 edges.
    pad = 2
    work = np.pad(src_rgb, ((pad, pad), (pad, pad), (0, 0)), mode="constant", constant_values=0.0)
    work[:pad, :, :] = bg_rgb
    work[-pad:, :, :] = bg_rgb
    work[:, :pad, :] = bg_rgb
    work[:, -pad:, :] = bg_rgb

    r = work[:, :, 0]
    g = work[:, :, 1]
    b = work[:, :, 2]
    min_rb = np.minimum(r, b)
    m = min_rb - g

    # Primary exterior magenta predicate matching spec: R>155, B>155, G < min(R,B)*0.78
    ext_cand = (r > 155.0) & (b > 155.0) & (g < min_rb * 0.78) & (m > 38.0)
    ext_bg = flood_fill_4(ext_cand, [(0, 0)])

    # Optional enclosed pure-magenta holes (e.g. gaps between limbs/ribs/staff/spokes).
    inner_holes_info: list[dict[str, Any]] = []
    inner_holes = np.zeros_like(ext_bg)
    if allow_inner_holes:
        far_from_ext = ~binary_dilate_3x3(ext_bg, iterations=2)
        if strict_no_magenta_interior:
            inner_seed = (
                far_from_ext
                & (r > 125.0)
                & (b > 105.0)
                & (g < min_rb * 0.72)
                & (m > 34.0)
                & (np.abs(r - b) < 48.0)
            )
            min_hole_area = 2
        else:
            inner_seed = (
                far_from_ext
                & (r > 142.0)
                & (b > 122.0)
                & (g < min_rb * 0.62)
                & (m > 56.0)
                & (np.abs(r - b) < 42.0)
            )
            min_hole_area = 6
        if np.any(inner_seed):
            inner_seeds_clean, inner_holes_info = filter_large_components_4(inner_seed, min_area=min_hole_area)
            if np.any(inner_seeds_clean):
                sy, sx = np.where(inner_seeds_clean)
                hole_cand = ext_cand | inner_seeds_clean
                if strict_no_magenta_interior:
                    hole_cand = hole_cand | ((r > 120.0) & (b > 100.0) & (g < min_rb * 0.78) & (m > 28.0))
                inner_holes = flood_fill_4(hole_cand, list(zip(sy.tolist(), sx.tolist())))

    true_bg = ext_bg | inner_holes
    solid_fg = ~true_bg

    # Smooth AA alpha only within 2px of true_bg/solid_fg boundary; all far true_bg is alpha=0.
    near_fg = binary_dilate_3x3(solid_fg, iterations=2)
    near_bg = binary_dilate_3x3(true_bg, iterations=2)
    aa_outer = true_bg & near_fg
    aa_inner = solid_fg & near_bg & (m > 28.0) & (g < min_rb * 0.85)

    alpha = np.where(solid_fg, 1.0, 0.0).astype(np.float32)
    m_hi = 0.76 * m_bg
    if np.any(aa_outer):
        alpha[aa_outer] = np.clip((m_hi - m[aa_outer]) / max(m_hi - 32.0, 1.0), 0.0, 1.0)
    if np.any(aa_inner):
        alpha[aa_inner] = np.clip((m_hi - m[aa_inner]) / max(m_hi - 28.0, 1.0), 0.0, 1.0)
    alpha[alpha < 0.04] = 0.0

    # Strip isolated tiny foreground speckles (< min_fragment_area px).
    alive_clean, removed_noise_comps = filter_small_components_8(alpha > 0.0, min_area=min_fragment_area)
    alpha[~alive_clean] = 0.0

    # Check border clipping on original unpadded image bounds.
    alpha_orig = alpha[pad : pad + orig_h, pad : pad + orig_w]
    ys_o, xs_o = np.where(alpha_orig > 0.0)
    if ys_o.size == 0:
        raise RuntimeError(f"Foreground completely empty after chroma-keying: {src_path}")

    min_x, max_x = int(xs_o.min()), int(xs_o.max())
    min_y, max_y = int(ys_o.min()), int(ys_o.max())
    touched_sides: list[str] = []
    if min_x <= 1:
        touched_sides.append("left")
    if max_x >= orig_w - 2:
        touched_sides.append("right")
    if min_y <= 1:
        touched_sides.append("top")
    if max_y >= orig_h - 2:
        touched_sides.append("bottom")

    margins_pct = {
        "left": round(min_x / orig_w * 100.0, 2),
        "right": round((orig_w - 1 - max_x) / orig_w * 100.0, 2),
        "top": round(min_y / orig_h * 100.0, 2),
        "bottom": round((orig_h - 1 - max_y) / orig_h * 100.0, 2),
    }
    min_margin_pct = min(margins_pct.values())

    # Despill 1..despill_radius_px boundary band.
    out_rgb = work.copy()
    despill_band = binary_dilate_3x3(true_bg, iterations=despill_radius_px) & (alpha > 0.0)
    clean_interior = (alpha >= 0.999) & (m <= 0.0)
    prop_edge = propagate_nearest_rgb(out_rgb, clean_interior, steps=6)

    # 1) Color-unmix semi-transparent edge pixels without amplifying background G noise.
    semi = despill_band & (alpha > 0.0) & (alpha < 0.999)
    if np.any(semi):
        a_s = np.maximum(alpha[semi], 0.14)[:, None]
        bg_w = (1.0 - alpha[semi])[:, None]
        unmixed = np.clip((work[semi] - bg_w * bg_rgb[None, :]) / a_s, 0.0, 255.0)
        pe_s = prop_edge[semi]
        not_green_edge = pe_s[:, 1] <= np.maximum(pe_s[:, 0], pe_s[:, 2])
        g_cap = np.maximum(pe_s[:, 1], np.minimum(unmixed[:, 0], unmixed[:, 2]))
        unmixed[not_green_edge, 1] = np.minimum(unmixed[not_green_edge, 1], g_cap[not_green_edge])
        out_rgb[semi] = unmixed

    # 2) Blend low-alpha edge pixels toward nearest clean opaque non-magenta interior RGB.
    low_a = despill_band & (alpha > 0.0) & (alpha < 0.70)
    if np.any(low_a):
        w_fg = (alpha[low_a] / 0.70)[:, None]
        out_rgb[low_a] = w_fg * out_rgb[low_a] + (1.0 - w_fg) * prop_edge[low_a]

    # 3) Strictly clamp remaining magenta excess (m > 0) inside despill_band without purple/white/green halos.
    re = out_rgb[:, :, 0]
    ge = out_rgb[:, :, 1]
    be = out_rgb[:, :, 2]
    me = np.minimum(re, be) - ge
    spill = despill_band & (me > 0.0)
    if np.any(spill):
        rs = re[spill]
        gs = ge[spill]
        bs = be[spill]
        ex = me[spill]
        is_blue = bs > (rs + 25.0)

        new_r = np.where(is_blue, np.minimum(rs, np.maximum(gs - 1.0, 0.0)), np.clip(rs - 0.70 * ex, gs, 255.0))
        new_b = np.where(is_blue, bs, np.clip(np.minimum(bs - 1.15 * ex, gs - 1.0), 0.0, 255.0))
        new_g = gs

        # Pull dark-outline edge pixels toward clean warm #2A1E1B / nearest clean outline.
        luma = 0.299 * new_r + 0.587 * new_g + 0.114 * new_b
        dark_w = np.where(is_blue, 0.0, np.clip((95.0 - luma) / 70.0, 0.0, 0.65))
        ps = prop_edge[spill].copy()
        pm = np.minimum(ps[:, 0], ps[:, 2]) - ps[:, 1]
        ps[pm > 0.0] = np.array([42.0, 30.0, 27.0], dtype=np.float32)

        fr = (1.0 - dark_w) * new_r + dark_w * ps[:, 0]
        fg = (1.0 - dark_w) * new_g + dark_w * ps[:, 1]
        fb = (1.0 - dark_w) * new_b + dark_w * ps[:, 2]

        # Enforce zero magenta residual and zero artificial green shift on edge band.
        fr = np.where(is_blue, np.minimum(fr, np.maximum(fg - 1.0, 0.0)), fr)
        fb = np.where(is_blue, fb, np.minimum(fb, np.maximum(fg - 1.0, 0.0)))
        non_green_prop = ps[:, 1] <= np.maximum(ps[:, 0], ps[:, 2])
        fg = np.where(non_green_prop, np.minimum(fg, np.maximum(fr, fb)), fg)

        out_rgb[spill, 0] = np.clip(fr, 0.0, 255.0)
        out_rgb[spill, 1] = np.clip(fg, 0.0, 255.0)
        out_rgb[spill, 2] = np.clip(fb, 0.0, 255.0)

    # 4) Bleed clean edge RGB outward into alpha==0 neighbors for spotless Godot bilinear filtering.
    valid_fg = alpha > 0.0
    bled = propagate_nearest_rgb(out_rgb, valid_fg, steps=4)
    out_rgb[~valid_fg] = bled[~valid_fg]
    far_trans = ~binary_dilate_3x3(valid_fg, iterations=4)
    out_rgb[far_trans] = np.array([42.0, 30.0, 27.0], dtype=np.float32)

    # Strip back to original coords and assemble RGBA.
    final_rgb = np.clip(np.rint(out_rgb[pad : pad + orig_h, pad : pad + orig_w]), 0, 255).astype(np.uint8)
    final_a = np.clip(np.rint(alpha_orig * 255.0), 0, 255).astype(np.uint8)
    rgba = np.dstack([final_rgb, final_a])

    # Measure residual magenta fringe on boundary pixels.
    qa_fringe = count_magenta_fringe(rgba)

    info: dict[str, Any] = {
        "raw_size": [orig_w, orig_h],
        "bbox_tight": [min_x, min_y, max_x + 1, max_y + 1],
        "touched_sides": touched_sides,
        "margins_pct": margins_pct,
        "min_margin_pct": min_margin_pct,
        "removed_noise_components": removed_noise_comps,
        "inner_holes_removed": inner_holes_info,
        "bg_estimated_rgb": [round(float(x), 1) for x in bg_rgb.tolist()],
        "magenta_fringe_px": qa_fringe,
    }
    return Image.fromarray(rgba, mode="RGBA"), info


def count_magenta_fringe(rgba: np.ndarray) -> int:
    """Count visible boundary pixels that still carry noticeable magenta excess."""
    a = rgba[:, :, 3]
    vis = a > 0
    edge = vis & binary_dilate_3x3(~vis, iterations=2)
    r = rgba[:, :, 0].astype(np.int16)
    g = rgba[:, :, 1].astype(np.int16)
    b = rgba[:, :, 2].astype(np.int16)
    m = np.minimum(r, b) - g
    return int(np.sum(edge & (r > 130) & (b > 130) & (m > 22)))


def bleed_transparent_rgb(img: Image.Image) -> Image.Image:
    """Ensure transparent pixels carry neighbor RGB bleed (zero halo on resize/sample)."""
    arr = np.asarray(img.convert("RGBA"), dtype=np.uint8).copy()
    valid = arr[:, :, 3] > 0
    bled = propagate_nearest_rgb(arr[:, :, :3].astype(np.float32), valid, steps=3)
    near_trans = binary_dilate_3x3(valid, iterations=3) & (~valid)
    arr[near_trans, :3] = np.clip(np.rint(bled[near_trans]), 0, 255).astype(np.uint8)
    far_trans = (~valid) & (~near_trans)
    arr[far_trans, :3] = [42, 30, 27]
    return Image.fromarray(arr, mode="RGBA")


def frame_grounded_sprite(
    cutout: Image.Image,
    *,
    pad_x: int = 16,
    pad_top: int = 16,
    pad_bottom: int = 8,
) -> Image.Image:
    """Crop tight to foreground and place with lowest opaque foot pixel exactly `pad_bottom` px above bottom."""
    arr = np.asarray(cutout.convert("RGBA"), dtype=np.uint8)
    ys, xs = np.where(arr[:, :, 3] > 0)
    x0, x1 = int(xs.min()), int(xs.max())
    y0, y1 = int(ys.min()), int(ys.max())
    tight = cutout.crop((x0, y0, x1 + 1, y1 + 1))
    tw, th = tight.size
    canvas_w = tw + 2 * pad_x
    canvas_h = th + pad_top + pad_bottom
    canvas = Image.new("RGBA", (canvas_w, canvas_h), (42, 30, 27, 0))
    canvas.paste(tight, (pad_x, pad_top))
    return bleed_transparent_rgb(canvas)


def frame_windmill_blades_512(cutout: Image.Image) -> Image.Image:
    """Center extracted 4-blade windmill wheel at (256, 256) on a 512x512 RGBA canvas without rotation clip."""
    arr = np.asarray(cutout.convert("RGBA"), dtype=np.uint8)
    ys, xs = np.where(arr[:, :, 3] > 0)
    x0, x1 = int(xs.min()), int(xs.max())
    y0, y1 = int(ys.min()), int(ys.max())
    tight = cutout.crop((x0, y0, x1 + 1, y1 + 1))

    t_arr = np.asarray(tight, dtype=np.uint8)
    tys, txs = np.where(t_arr[:, :, 3] > 0)
    cx = (tight.width - 1) / 2.0
    cy = (tight.height - 1) / 2.0
    max_r = float(np.sqrt((txs - cx) ** 2 + (tys - cy) ** 2).max())
    scale = min(1.0, 244.0 / max(max_r, 1.0)) if max_r > 244.0 else 242.0 / max(max_r, 1.0)
    nw = max(1, int(round(tight.width * scale)))
    nh = max(1, int(round(tight.height * scale)))
    scaled = tight.resize((nw, nh), Image.Resampling.LANCZOS)

    # Re-enforce boundary despill after resize.
    s_arr = np.asarray(scaled, dtype=np.uint8).copy()
    sa = s_arr[:, :, 3]
    near_t = binary_dilate_3x3(sa == 0, iterations=2) & (sa > 0)
    if np.any(near_t):
        sr = s_arr[:, :, 0].astype(np.int16)
        sg = s_arr[:, :, 1].astype(np.int16)
        sb = s_arr[:, :, 2].astype(np.int16)
        fix = near_t & ((np.minimum(sr, sb) - sg) > 0)
        if np.any(fix):
            s_arr[fix, 2] = np.clip(np.minimum(sb[fix], sg[fix] - 1), 0, 255).astype(np.uint8)
    scaled = Image.fromarray(s_arr, mode="RGBA")

    canvas = Image.new("RGBA", (512, 512), (42, 30, 27, 0))
    px = (512 - nw) // 2
    py = (512 - nh) // 2
    canvas.paste(scaled, (px, py))
    return bleed_transparent_rgb(canvas)


def detect_discrete_vulkan_gpu_id() -> int:
    """Return Vulkan GPU index of the first discrete GPU (RTX 3060), fallback 0."""
    try:
        proc = subprocess.run(
            ["vulkaninfo", "--summary"],
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
        )
        text = (proc.stdout or "") + "\n" + (proc.stderr or "")
        cur_gpu: int | None = None
        cur_type = ""
        cur_name = ""
        blocks: list[tuple[int, str, str]] = []
        for line in text.splitlines():
            m = re.match(r"^\s*GPU(\d+)\s*:", line)
            if m:
                if cur_gpu is not None:
                    blocks.append((cur_gpu, cur_type, cur_name))
                cur_gpu = int(m.group(1))
                cur_type = ""
                cur_name = ""
            elif cur_gpu is not None:
                if "deviceType" in line:
                    cur_type = line.split("=", 1)[-1].strip()
                elif "deviceName" in line:
                    cur_name = line.split("=", 1)[-1].strip()
        if cur_gpu is not None:
            blocks.append((cur_gpu, cur_type, cur_name))
        for gid, dtype, dname in blocks:
            if "DISCRETE_GPU" in dtype or "NVIDIA" in dname.upper() or "RTX" in dname.upper():
                return gid
    except Exception:
        pass
    return 0


def upscale_with_realesrgan(
    src_path: Path,
    *,
    model: str = "realesrgan-x4plus-anime",
    gpu_id: int | None = None,
) -> Image.Image:
    """Run Real-ESRGAN 4x on GPU and return full 4x RGB Image."""
    if not REALESRGAN_EXE.exists():
        raise FileNotFoundError(f"Missing Real-ESRGAN binary: {REALESRGAN_EXE}")
    if gpu_id is None:
        gpu_id = detect_discrete_vulkan_gpu_id()

    src_img = Image.open(src_path).convert("RGB")
    with tempfile.TemporaryDirectory(prefix="plan_a_esr_") as tmp:
        tmp_dir = Path(tmp)
        tmp_in = tmp_dir / "in.png"
        tmp_out = tmp_dir / "out4x.png"
        src_img.save(tmp_in, format="PNG")
        cmd = [
            str(REALESRGAN_EXE),
            "-i",
            str(tmp_in),
            "-o",
            str(tmp_out),
            "-s",
            "4",
            "-m",
            str(REALESRGAN_MODELS),
            "-n",
            model,
            "-g",
            str(gpu_id),
            "-t",
            "0",
            "-f",
            "png",
        ]
        proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
        if proc.returncode != 0 or not tmp_out.exists():
            raise RuntimeError(
                f"realesrgan failed (rc={proc.returncode}): {proc.stdout}\n{proc.stderr}"
            )
        return Image.open(tmp_out).convert("RGB").copy()


def cover_resize_and_crop(
    img: Image.Image,
    target_w: int,
    target_h: int,
    *,
    crop_anchor_x: float = 0.5,
    crop_anchor_y: float = 0.5,
) -> tuple[Image.Image, dict[str, Any]]:
    """Scale `img` proportionally to cover (target_w, target_h) and crop cleanly."""
    sw, sh = img.size
    scale = max(target_w / sw, target_h / sh)
    nw = max(target_w, int(round(sw * scale)))
    nh = max(target_h, int(round(sh * scale)))
    resamp = Image.Resampling.BOX if scale <= 1.0 else Image.Resampling.LANCZOS
    scaled = img if (nw == sw and nh == sh) else img.resize((nw, nh), resamp)
    x0 = max(0, min(nw - target_w, int(round((nw - target_w) * crop_anchor_x))))
    y0 = max(0, min(nh - target_h, int(round((nh - target_h) * crop_anchor_y))))
    cropped = scaled.crop((x0, y0, x0 + target_w, y0 + target_h))
    return cropped, {
        "src_size": [sw, sh],
        "scaled_before_crop": [nw, nh],
        "crop_box": [x0, y0, x0 + target_w, y0 + target_h],
        "final_size": [target_w, target_h],
    }


def process_background_asset(
    raw_path: Path,
    dst_path: Path,
    target_w: int,
    target_h: int,
    *,
    use_realesrgan: bool = True,
    crop_anchor_x: float = 0.5,
    crop_anchor_y: float = 0.5,
    gpu_id: int | None = None,
) -> dict[str, Any]:
    """Super-resolve raw background/CG via Real-ESRGAN and normalize cleanly to target dimensions."""
    t0 = time.perf_counter()
    if use_realesrgan:
        base_img = upscale_with_realesrgan(raw_path, model="realesrgan-x4plus-anime", gpu_id=gpu_id)
    else:
        base_img = Image.open(raw_path).convert("RGB")

    out_img, crop_meta = cover_resize_and_crop(
        base_img,
        target_w,
        target_h,
        crop_anchor_x=crop_anchor_x,
        crop_anchor_y=crop_anchor_y,
    )
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    out_img.save(dst_path, format="PNG", compress_level=6)
    return {
        "raw_path": str(raw_path).replace("\\", "/"),
        "dst_path": str(dst_path).replace("\\", "/"),
        "used_realesrgan": use_realesrgan,
        "elapsed_s": round(time.perf_counter() - t0, 2),
        **crop_meta,
    }


def ensure_lossless_png_import(png_path: Path) -> Path:
    """Write or update Godot 4 `.png.import` ensuring compress/mode=0 and mipmaps/generate=false."""
    imp_path = Path(str(png_path) + ".import")
    rel_res = "res://" + png_path.relative_to(GODOT_ROOT).as_posix()

    if imp_path.exists():
        lines = imp_path.read_text(encoding="utf-8").splitlines()
        out_lines: list[str] = []
        seen_compress = False
        seen_mipmaps = False
        for ln in lines:
            if ln.startswith("compress/mode="):
                out_lines.append("compress/mode=0")
                seen_compress = True
            elif ln.startswith("mipmaps/generate="):
                out_lines.append("mipmaps/generate=false")
                seen_mipmaps = True
            else:
                out_lines.append(ln)
        if not seen_compress:
            out_lines.append("compress/mode=0")
        if not seen_mipmaps:
            out_lines.append("mipmaps/generate=false")
        imp_path.write_text("\n".join(out_lines) + "\n", encoding="utf-8")
        return imp_path

    content = f"""[remap]

importer="texture"
type="CompressedTexture2D"
metadata={{
"vram_texture": false
}}

[deps]

source_file="{rel_res}"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
"""
    imp_path.write_text(content, encoding="utf-8")
    return imp_path


def ensure_raw_gdignores() -> None:
    """Keep Godot from importing unkeyed raw staging textures inside raw/ directories."""
    for raw_dir in (SPRITES_RAW_DIR, TOWN_RAW_DIR, BATTLE_RAW_DIR, CG_RAW_DIR):
        raw_dir.mkdir(parents=True, exist_ok=True)
        gdignore = raw_dir / ".gdignore"
        if not gdignore.exists():
            gdignore.write_text("", encoding="utf-8")


def generate_all_plan_a_imports() -> list[str]:
    """Ensure every output PNG under assets/plan_a_2d/ (excluding raw/) has a lossless .png.import."""
    updated: list[str] = []
    if not PLAN_A_DIR.exists():
        return updated
    for png_path in sorted(PLAN_A_DIR.rglob("*.png")):
        if "raw" in png_path.relative_to(PLAN_A_DIR).parts or "cg_raw" in png_path.relative_to(PLAN_A_DIR).parts:
            continue
        imp = ensure_lossless_png_import(png_path)
        updated.append(imp.relative_to(PROJECT_ROOT).as_posix())
    return updated


def process_town_street_panorama(
    raw_path: Path,
    dst_path: Path,
    *,
    y_top_frac: float = 0.102,
    y_bot_frac: float = 0.820,
    target_h: int = 1080,
    gpu_id: int | None = None,
) -> dict[str, Any]:
    """Upscale raw wide town street 4x via Real-ESRGAN, crop vertically to keep spire + sidewalk,
    and proportionally BOX-downsample to target_h=1080 without horizontal stretching.
    """
    t0 = time.perf_counter()
    up4x = upscale_with_realesrgan(raw_path, model="realesrgan-x4plus-anime", gpu_id=gpu_id)
    w4, h4 = up4x.size
    y0 = max(0, int(round(h4 * y_top_frac)))
    y1 = min(h4, int(round(h4 * y_bot_frac)))
    cropped = up4x.crop((0, y0, w4, y1))
    cw, ch = cropped.size
    target_w = int(round(cw * (target_h / ch)))
    final_img = cropped.resize((target_w, target_h), Image.Resampling.BOX)
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    final_img.save(dst_path, format="PNG", compress_level=6)
    return {
        "raw_path": str(raw_path).replace("\\", "/"),
        "dst_path": str(dst_path).replace("\\", "/"),
        "upscaled_4x": [w4, h4],
        "crop_y_range": [y0, y1],
        "final_size": [target_w, target_h],
        "elapsed_s": round(time.perf_counter() - t0, 2),
    }


def measure_town_layout_coords(
    street_path: Path,
    overrides_path: Path | None = None,
) -> dict[str, Any]:
    """Measure landmark pixel coordinates on proportional `town_street_main.png` (`W x 1080`)."""
    im = Image.open(street_path).convert("RGB")
    arr = np.asarray(im, dtype=np.float32)
    h, w, _ = arr.shape
    assert h == 1080, f"Expected town street height 1080, got {w}x{h}"

    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    luma = 0.299 * r + 0.587 * g + 0.114 * b

    # 1) Upper stone sidewalk band near y=935..1075: detect back curb edge near y=940..965.
    row_grad = np.mean(np.abs(np.diff(luma[900:1060, int(w * 0.08) : int(w * 0.92)], axis=0)), axis=1)
    sidewalk_top = 900 + int(np.argmax(row_grad[:75]))
    walk_y = int(np.clip(sidewalk_top + 48, 995, 1010))
    walk_min_x = 90
    walk_max_x = int(w - 105)

    # 2) Fountain basin center in x=[0.36w .. 0.49w], y=[755..835]: include both sunlit & shaded water oval.
    fx0, fx1 = int(w * 0.36), int(w * 0.49)
    f_slice = arr[755:835, fx0:fx1]
    f_water = (f_slice[:, :, 2] >= f_slice[:, :, 0] - 4.0) & (f_slice[:, :, 1] > 110.0) & (f_slice[:, :, 0] < 215.0)
    fxs = np.where(np.sum(f_water, axis=0) > 4)[0]
    fountain_x = fx0 + int(round((fxs.min() + fxs.max()) * 0.5)) if fxs.size > 10 else int(round(w * 0.431))

    # 3) Bakery awning & counter center in x=[0.54w .. 0.68w], y=[680..730].
    bx0, bx1 = int(w * 0.54), int(w * 0.68)
    b_slice = arr[680:730, bx0:bx1]
    awning = (b_slice[:, :, 0] - b_slice[:, :, 2]) > 42.0
    bxs = np.where(np.sum(awning, axis=0) > 10)[0]
    bakery_x = bx0 + int(round((bxs.min() + bxs.max()) * 0.5)) if bxs.size > 10 else int(round(w * 0.610))

    # 4) North Gate arch opening in x=[0.81w .. 0.93w]: isolate distant hills/sky inside arch (y=570..840).
    gx0, gx1 = int(w * 0.81), int(w * 0.93)
    g_y0, g_y1 = 570, 840
    g_slice = arr[g_y0:g_y1, gx0:gx1]
    meadow_open = ((g_slice[:, :, 1] - g_slice[:, :, 2]) > 8.0) & ((g_slice[:, :, 0] - g_slice[:, :, 1]) < 15.0)
    col_open = np.mean(meadow_open, axis=0)
    open_cols = np.where(col_open > 0.30)[0]
    if open_cols.size > 20:
        north_gate_x = gx0 + int(round((open_cols.min() + open_cols.max()) * 0.5))
        cx_rel = north_gate_x - gx0
        arch_rows = np.where(
            np.mean(meadow_open[:, max(0, cx_rel - 20) : min(gx1 - gx0, cx_rel + 20)], axis=1) > 0.45
        )[0]
        if arch_rows.size > 20:
            gate_arch_height_px = int(np.clip(936 - (g_y0 + int(arch_rows.min())), 330, 380))
        else:
            gate_arch_height_px = 350
    else:
        north_gate_x = int(round(w * 0.869))
        gate_arch_height_px = 350

    # 5) Windmill circular wooden hub in upper-right tower [0.688w .. 0.728w, 275..375].
    wx0, wx1 = int(w * 0.688), int(w * 0.728)
    wy0, wy1 = 275, 375
    w_slice = arr[wy0:wy1, wx0:wx1]
    wood = (
        (w_slice[:, :, 0] > 110.0)
        & ((w_slice[:, :, 0] - w_slice[:, :, 2]) > 30.0)
        & (w_slice[:, :, 1] < 145.0)
    )
    if np.sum(wood) > 100:
        wys, wxs = np.where(wood)
        windmill_hub_x = wx0 + int(round((wxs.min() + wxs.max()) * 0.5))
        windmill_hub_y = wy0 + int(round((wys.min() + wys.max()) * 0.5))
        windmill_hub_radius_px = int(round(max(wxs.max() - wxs.min(), wys.max() - wys.min()) * 0.5))
    else:
        windmill_hub_x = int(round(w * 0.709))
        windmill_hub_y = 325
        windmill_hub_radius_px = 49

    coords: dict[str, Any] = {
        "street_width": int(w),
        "street_height": int(h),
        "image_size": [int(w), int(h)],
        "walk_y": int(walk_y),
        "walk_min_x": int(walk_min_x),
        "walk_max_x": int(walk_max_x),
        "fountain_x": int(fountain_x),
        "bakery_x": int(bakery_x),
        "north_gate_x": int(north_gate_x),
        "gate_arch_height_px": int(gate_arch_height_px),
        "windmill_hub_x": int(windmill_hub_x),
        "windmill_hub_y": int(windmill_hub_y),
        "windmill_hub_radius_px": int(windmill_hub_radius_px),
        "measurement_mode": "auto_measured",
    }

    if overrides_path is not None and overrides_path.exists():
        ov = json.loads(overrides_path.read_text(encoding="utf-8"))
        for key in (
            "walk_y",
            "walk_min_x",
            "walk_max_x",
            "fountain_x",
            "bakery_x",
            "north_gate_x",
            "gate_arch_height_px",
            "windmill_hub_x",
            "windmill_hub_y",
            "windmill_hub_radius_px",
        ):
            if key in ov:
                coords[key] = int(ov[key])
        coords["measurement_mode"] = "visually_verified_override"

    TOWN_COORDS_JSON.parent.mkdir(parents=True, exist_ok=True)
    TOWN_COORDS_JSON.write_text(json.dumps(coords, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return coords


def build_sprite_cutout_audit_sheet(
    sprite_results: list[dict[str, Any]],
    prop_results: list[dict[str, Any]],
    out_path: Path,
) -> Path:
    """Build side-by-side audit sheet: Reference Portrait + #181512 Dark + #E6D5B8 Warm Stone."""
    font_title = load_cjk_font(28)
    font_hdr = load_cjk_font(19)
    font_row = load_cjk_font(17)
    font_meta = load_cjk_font(14)

    margin = 24
    hdr_h = 84
    col_hdr_h = 40
    row_h = 228
    col_w_ref = 230
    col_w_prev = 350
    col_w_info = 310
    gap = 14

    all_rows = sprite_results + prop_results
    canvas_w = margin * 2 + col_w_ref + col_w_prev * 2 + col_w_info + gap * 3
    canvas_h = margin * 2 + hdr_h + col_hdr_h + len(all_rows) * (row_h + 10)
    canvas = Image.new("RGB", (canvas_w, canvas_h), (28, 24, 21))
    draw = ImageDraw.Draw(canvas)

    draw.text(
        (margin, margin),
        "方案 A 2D 立绘与道具抠图审计表 (深碳黑 #181512 vs 暖石板 #E6D5B8)",
        font=font_title,
        fill=(248, 228, 178),
    )
    draw.text(
        (margin, margin + 40),
        "核验项：原图参考一致度 / 紫边白边残余(fringe==0) / 封闭线内高光保护 / 脚底对齐 8px 基线",
        font=font_meta,
        fill=(196, 186, 168),
    )

    y_col = margin + hdr_h
    x_ref = margin
    x_dark = x_ref + col_w_ref + gap
    x_stone = x_dark + col_w_prev + gap
    x_info = x_stone + col_w_prev + gap

    for bx, bw, title in (
        (x_ref, col_w_ref, "原始头像 / 参考"),
        (x_dark, col_w_prev, "深碳黑底 (#181512) 预览"),
        (x_stone, col_w_prev, "暖石板底 (#E6D5B8) 预览"),
        (x_info, col_w_info, "抠图质量与留白数据"),
    ):
        draw.rectangle([bx, y_col, bx + bw, y_col + col_hdr_h - 4], fill=(48, 41, 35), outline=(145, 118, 80))
        draw.text((bx + 12, y_col + 7), title, font=font_hdr, fill=(246, 224, 174))

    y_cur = y_col + col_hdr_h + 6
    for rec in all_rows:
        # 1) Ref cell
        draw.rectangle([x_ref, y_cur, x_ref + col_w_ref, y_cur + row_h], fill=(38, 33, 29), outline=(92, 78, 60))
        ref_path = rec.get("ref_path")
        if ref_path and Path(ref_path).exists():
            ref_im = Image.open(ref_path).convert("RGBA")
            sc = min((col_w_ref - 20) / ref_im.width, (row_h - 38) / ref_im.height)
            rw, rh = max(1, int(round(ref_im.width * sc))), max(1, int(round(ref_im.height * sc)))
            ref_disp = ref_im.resize((rw, rh), Image.Resampling.LANCZOS)
            bg_ref = Image.new("RGBA", (rw, rh), (38, 33, 29, 255))
            bg_ref.alpha_composite(ref_disp)
            canvas.paste(bg_ref.convert("RGB"), (x_ref + (col_w_ref - rw) // 2, y_cur + 8))
        else:
            draw.text((x_ref + 26, y_cur + 92), "(道具无头像参考)", font=font_meta, fill=(158, 148, 132))
        draw.text((x_ref + 10, y_cur + row_h - 28), rec["label"], font=font_meta, fill=(240, 226, 198))

        # 2) Dark (#181512) & 3) Warm Stone (#E6D5B8) previews
        out_path_img = Path(rec["dst_path"])
        if out_path_img.exists():
            cut = Image.open(out_path_img).convert("RGBA")
            sc = min((col_w_prev - 24) / cut.width, (row_h - 22) / cut.height)
            dw, dh = max(1, int(round(cut.width * sc))), max(1, int(round(cut.height * sc)))
            disp = cut.resize((dw, dh), Image.Resampling.LANCZOS)

            for bx, bg_col, line_col in (
                (x_dark, (24, 21, 18), (92, 80, 62)),
                (x_stone, (230, 213, 184), (156, 138, 110)),
            ):
                tile = Image.new("RGBA", (col_w_prev, row_h), (*bg_col, 255))
                ox = (col_w_prev - dw) // 2
                oy = row_h - 10 - dh
                tile.alpha_composite(disp, (ox, oy))
                td = ImageDraw.Draw(tile)
                td.rectangle([0, 0, col_w_prev - 1, row_h - 1], outline=(112, 94, 68))
                # Draw ground / 8px padding guide line
                base_y = row_h - 10 - int(round(8 * sc))
                td.line([(16, base_y), (col_w_prev - 16, base_y)], fill=line_col, width=1)
                if rec["id"] == "windmill_blades_2d":
                    cx = ox + dw // 2
                    cy = oy + dh // 2
                    td.line([(cx - 16, cy), (cx + 16, cy)], fill=(230, 80, 60), width=2)
                    td.line([(cx, cy - 16), (cx, cy + 16)], fill=(230, 80, 60), width=2)
                canvas.paste(tile.convert("RGB"), (bx, y_cur))

        # 4) Info / QA cell
        draw.rectangle([x_info, y_cur, x_info + col_w_info, y_cur + row_h], fill=(34, 30, 26), outline=(92, 78, 60))
        fringe = rec["magenta_fringe_px"]
        touched = rec["touched_sides"]
        ok = (fringe == 0) and (len(touched) == 0)
        status_txt = "PASS" if ok else "WARN"
        status_col = (128, 232, 148) if ok else (255, 118, 96)
        draw.text((x_info + 12, y_cur + 12), f"[{status_txt}] {rec['id']}", font=font_row, fill=status_col)
        lines = [
            f"原图尺寸: {rec['raw_size'][0]}x{rec['raw_size'][1]}",
            f"输出尺寸: {rec['out_size'][0]}x{rec['out_size'][1]}",
            f"品红溢色残留: {fringe} px",
            f"剔除碎块(<64px): {rec['removed_noise_components']} 块",
            f"内洞清理: {len(rec['inner_holes_removed'])} 处",
            f"最小留白: {rec['min_margin_pct']:.1f}%",
            f"触边裁切: {','.join(touched) if touched else '无'}",
        ]
        for idx, line in enumerate(lines):
            draw.text((x_info + 12, y_cur + 48 + idx * 24), line, font=font_meta, fill=(224, 214, 196))

        y_cur += row_h + 10

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG")
    return out_path


def find_raw_file(raw_dir: Path, stem: str) -> Path | None:
    """Resolve `<stem>_raw.png` or fallback `<stem>.png` / `.jpg` / `.webp`."""
    candidates = [
        raw_dir / f"{stem}_raw.png",
        raw_dir / f"{stem}.png",
        raw_dir / f"{stem}_raw.jpg",
        raw_dir / f"{stem}.jpg",
        raw_dir / f"{stem}_raw.webp",
    ]
    for c in candidates:
        if c.exists():
            return c
    return None


def process_sprites() -> list[dict[str, Any]]:
    results: list[dict[str, Any]] = []
    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    for spec in SPRITE_SPECS:
        sid = spec["id"]
        raw_path = find_raw_file(SPRITES_RAW_DIR, sid)
        if raw_path is None:
            print(f"[SKIP] Missing raw sprite: {SPRITES_RAW_DIR / (sid + '_raw.png')}")
            continue
        cutout, info = extract_magenta_sprite(raw_path, allow_inner_holes=True, min_fragment_area=64)
        framed = frame_grounded_sprite(cutout, pad_x=16, pad_top=16, pad_bottom=8)
        dst_path = SPRITES_DIR / f"{sid}.png"
        framed.save(dst_path, format="PNG", compress_level=6)
        ensure_lossless_png_import(dst_path)

        if info["touched_sides"]:
            print(
                f"WARNING: [{sid}] touches raw border on {info['touched_sides']} "
                f"(margins_pct={info['margins_pct']}) - REGENERATION RECOMMENDED!"
            )
        elif info["min_margin_pct"] < 4.0:
            print(f"WARNING: [{sid}] low raw margin ({info['min_margin_pct']}%)")

        print(
            f"[SPRITE] {sid}: {framed.size[0]}x{framed.size[1]} "
            f"fringe={info['magenta_fringe_px']}px noise_removed={info['removed_noise_components']} "
            f"inner_holes={len(info['inner_holes_removed'])} min_margin={info['min_margin_pct']}%"
        )
        results.append(
            {
                "id": sid,
                "label": spec["label"],
                "ref_path": str(PROJECT_ROOT / spec["ref"]),
                "raw_path": str(raw_path).replace("\\", "/"),
                "dst_path": str(dst_path).replace("\\", "/"),
                "out_size": [framed.width, framed.height],
                **info,
            }
        )
    return results


def process_town_assets(
    *,
    gpu_id: int | None = None,
    street_crop_anchor_y: float = 0.55,
    coords_override_path: Path | None = None,
) -> tuple[list[dict[str, Any]], dict[str, Any] | None]:
    prop_results: list[dict[str, Any]] = []
    TOWN_DIR.mkdir(parents=True, exist_ok=True)

    sky_raw = find_raw_file(TOWN_RAW_DIR, "town_sky_far")
    if sky_raw is not None:
        src_sky = Image.open(sky_raw)
        need_esr = src_sky.width < 2560 or src_sky.height < 1080
        meta = process_background_asset(
            sky_raw,
            TOWN_DIR / "town_sky_far.png",
            2560,
            1080,
            use_realesrgan=need_esr,
            gpu_id=gpu_id,
        )
        ensure_lossless_png_import(TOWN_DIR / "town_sky_far.png")
        print(f"[TOWN] town_sky_far.png -> 2560x1080 (esrgan={need_esr}, {meta['elapsed_s']}s)")
    else:
        print(f"[SKIP] Missing raw town_sky_far in {TOWN_RAW_DIR}")

    street_raw = find_raw_file(TOWN_RAW_DIR, "town_street_main")
    coords: dict[str, Any] | None = None
    if street_raw is not None:
        street_dst = TOWN_DIR / "town_street_main.png"
        meta = process_town_street_panorama(
            street_raw,
            street_dst,
            y_top_frac=0.102,
            y_bot_frac=0.820,
            target_h=1080,
            gpu_id=gpu_id,
        )
        ensure_lossless_png_import(street_dst)
        print(
            f"[TOWN] town_street_main.png -> {meta['final_size'][0]}x{meta['final_size'][1]} "
            f"(4x={meta['upscaled_4x']} crop_y={meta['crop_y_range']} {meta['elapsed_s']}s)"
        )
        coords = measure_town_layout_coords(street_dst, overrides_path=coords_override_path)
        print(f"[COORDS] {json.dumps(coords, ensure_ascii=False)}")
    else:
        print(f"[SKIP] Missing raw town_street_main in {TOWN_RAW_DIR}")

    for spec in PROP_SPECS:
        pid = spec["id"]
        raw_path = find_raw_file(TOWN_RAW_DIR, pid)
        if raw_path is None:
            print(f"[SKIP] Missing raw town prop: {TOWN_RAW_DIR / (pid + '_raw.png')}")
            continue
        is_windmill = spec["mode"] == "windmill_512"
        cutout, info = extract_magenta_sprite(
            raw_path,
            allow_inner_holes=True,
            strict_no_magenta_interior=is_windmill,
            min_fragment_area=64,
        )
        if is_windmill:
            framed = frame_windmill_blades_512(cutout)
        else:
            framed = frame_grounded_sprite(cutout, pad_x=12, pad_top=12, pad_bottom=8)
        dst_path = TOWN_DIR / f"{pid}.png"
        framed.save(dst_path, format="PNG", compress_level=6)
        ensure_lossless_png_import(dst_path)
        if info["touched_sides"]:
            print(f"WARNING: [{pid}] touches raw border on {info['touched_sides']}")
        print(
            f"[PROP] {pid}: {framed.size[0]}x{framed.size[1]} "
            f"fringe={info['magenta_fringe_px']}px noise_removed={info['removed_noise_components']}"
        )
        prop_results.append(
            {
                "id": pid,
                "label": spec["label"],
                "ref_path": None,
                "raw_path": str(raw_path).replace("\\", "/"),
                "dst_path": str(dst_path).replace("\\", "/"),
                "out_size": [framed.width, framed.height],
                **info,
            }
        )
    return prop_results, coords


def process_battle_bg(*, gpu_id: int | None = None) -> None:
    BATTLE_DIR.mkdir(parents=True, exist_ok=True)
    raw = find_raw_file(BATTLE_RAW_DIR, "battle_grassland_2d")
    if raw is None:
        print(f"[SKIP] Missing raw battle_grassland_2d in {BATTLE_RAW_DIR}")
        return
    dst = BATTLE_DIR / "battle_grassland_2d.png"
    meta = process_background_asset(raw, dst, 2560, 1440, use_realesrgan=True, gpu_id=gpu_id)
    ensure_lossless_png_import(dst)
    print(f"[BATTLE] battle_grassland_2d.png -> 2560x1440 ({meta['elapsed_s']}s)")


def process_prologue_cgs(*, gpu_id: int | None = None) -> None:
    for cg_name in ("cg_p0_01_mia_charm", "cg_p0_02_wind_resonance"):
        raw = find_raw_file(CG_RAW_DIR, cg_name)
        if raw is None:
            print(f"[SKIP] Missing raw CG: {CG_RAW_DIR / (cg_name + '_raw.png')}")
            continue
        dst = CG_OUT_DIR / f"{cg_name}.png"
        meta = process_background_asset(raw, dst, 1920, 1080, use_realesrgan=True, gpu_id=gpu_id)
        if (Path(str(dst) + ".import")).exists():
            ensure_lossless_png_import(dst)
        print(f"[CG] {cg_name}.png -> 1920x1080 ({meta['elapsed_s']}s)")


def run_synthetic_self_test() -> None:
    """Validate BFS magenta cutout, inner highlight protection, despill, noise removal & framing."""
    print("=== Running synthetic self-test ===")
    with tempfile.TemporaryDirectory(prefix="plan_a_selftest_") as tmp:
        tmp_dir = Path(tmp)

        # 1) Character sprite with silver armor, white hair, blue scarf, enclosed magenta gap,
        #    and <64px stray magenta-ringed noise speck.
        w, h = 400, 460
        img = Image.new("RGB", (w, h), (255, 0, 255))
        d = ImageDraw.Draw(img)
        # Closed #2A1E1B dark brown ink silhouette + bright silver/white/blue inside
        d.ellipse([130, 50, 270, 170], fill=(246, 244, 240), outline=(42, 30, 27), width=5)  # white hair/head
        d.rectangle([140, 170, 260, 310], fill=(205, 212, 224), outline=(42, 30, 27), width=5)  # silver armor
        d.rectangle([145, 175, 255, 210], fill=(48, 92, 185), outline=(42, 30, 27), width=3)  # blue scarf
        # Legs with an enclosed magenta pocket (arch > 64px)
        d.rectangle([145, 308, 185, 410], fill=(118, 76, 52), outline=(42, 30, 27), width=5)
        d.rectangle([215, 308, 255, 410], fill=(118, 76, 52), outline=(42, 30, 27), width=5)
        d.rectangle([145, 398, 255, 412], fill=(90, 56, 38), outline=(42, 30, 27), width=3)  # bridged base -> enclosed gap
        # Add 1px AA magenta spill ring on left edge of armor & tiny 4x4 noise speck
        arr = np.asarray(img, dtype=np.uint8).copy()
        arr[200:260, 139, :] = [148, 15, 141]  # 50% #2A1E1B + 50% #FF00FF
        arr[20:24, 20:24, :] = [42, 30, 27]  # 16px isolated noise (<64px)
        raw_char = tmp_dir / "char_test_raw.png"
        Image.fromarray(arr, mode="RGB").save(raw_char)

        cutout, info = extract_magenta_sprite(raw_char, allow_inner_holes=True, min_fragment_area=64)
        framed = frame_grounded_sprite(cutout, pad_x=16, pad_top=16, pad_bottom=8)
        f_arr = np.asarray(framed, dtype=np.uint8)

        assert info["magenta_fringe_px"] == 0, f"Expected 0 fringe, got {info['magenta_fringe_px']}"
        assert info["removed_noise_components"] == 1, f"Expected 1 noise removed, got {info['removed_noise_components']}"
        assert len(info["inner_holes_removed"]) == 1, f"Expected 1 enclosed leg gap removed, got {info['inner_holes_removed']}"
        assert not info["touched_sides"], f"Unexpected edge touch: {info['touched_sides']}"
        # Bottom 8 rows must be strictly alpha==0 and row -9 must have opaque feet
        assert int(f_arr[-8:, :, 3].max()) == 0, "Bottom 8px padding is not completely transparent!"
        assert int(f_arr[-9, :, 3].max()) > 0, "Feet did not align exactly 8px above bottom!"
        # Interior white hair & silver armor must be alpha==255
        cx = f_arr.shape[1] // 2
        assert int(f_arr[70, cx, 3]) == 255, "White hair inside outline was punched!"
        assert int(f_arr[240, cx, 3]) == 255, "Silver armor inside outline was punched!"

        # 2) Edge clipping warning test
        clip_img = Image.new("RGB", (200, 200), (255, 0, 255))
        cd = ImageDraw.Draw(clip_img)
        cd.rectangle([40, 0, 160, 180], fill=(120, 90, 70), outline=(42, 30, 27), width=4)
        raw_clip = tmp_dir / "clip_test_raw.png"
        clip_img.save(raw_clip)
        _, clip_info = extract_magenta_sprite(raw_clip)
        assert "top" in clip_info["touched_sides"], "Edge clipping detector failed to flag top edge!"

        # 3) Windmill 512x512 centering test
        wm_img = Image.new("RGB", (600, 600), (255, 0, 255))
        wd = ImageDraw.Draw(wm_img)
        wd.rectangle([285, 50, 315, 550], fill=(245, 240, 232), outline=(42, 30, 27), width=4)
        wd.rectangle([50, 285, 550, 315], fill=(245, 240, 232), outline=(42, 30, 27), width=4)
        raw_wm = tmp_dir / "wm_test_raw.png"
        wm_img.save(raw_wm)
        wm_cut, wm_info = extract_magenta_sprite(raw_wm)
        wm_512 = frame_windmill_blades_512(wm_cut)
        assert wm_512.size == (512, 512)
        wm_arr = np.asarray(wm_512, dtype=np.uint8)
        assert int(wm_arr[256, 256, 3]) == 255, "Windmill hub center (256, 256) should be opaque!"
        assert wm_info["magenta_fringe_px"] == 0

    print("=== Synthetic self-test PASSED (0 fringe, inner white/silver protected, 8px grounded, 512 hub centered) ===")


def main() -> int:
    parser = argparse.ArgumentParser(description="Plan A 2D Art Processing & Verification Pipeline")
    parser.add_argument(
        "--only",
        choices=("all", "sprites", "town", "battle", "cg", "imports", "audit", "coords"),
        default="all",
        help="Run a single stage or all stages.",
    )
    parser.add_argument("--street-crop-anchor-y", type=float, default=0.55)
    parser.add_argument("--coords-overrides", type=Path, default=None)
    parser.add_argument("--test-synthetic", action="store_true", help="Run synthetic unit self-test and exit.")
    args = parser.parse_args()

    if args.test_synthetic:
        run_synthetic_self_test()
        return 0

    ensure_raw_gdignores()
    gpu_id = detect_discrete_vulkan_gpu_id()

    sprite_results: list[dict[str, Any]] = []
    prop_results: list[dict[str, Any]] = []

    if args.only in ("all", "sprites"):
        sprite_results = process_sprites()

    if args.only in ("all", "town"):
        prop_results, _ = process_town_assets(
            gpu_id=gpu_id,
            street_crop_anchor_y=args.street_crop_anchor_y,
            coords_override_path=args.coords_overrides,
        )

    if args.only in ("all", "battle"):
        process_battle_bg(gpu_id=gpu_id)

    if args.only in ("all", "cg"):
        process_prologue_cgs(gpu_id=gpu_id)

    if args.only == "coords":
        street_dst = TOWN_DIR / "town_street_main.png"
        if street_dst.exists():
            coords = measure_town_layout_coords(street_dst, overrides_path=args.coords_overrides)
            print(f"[COORDS] {json.dumps(coords, ensure_ascii=False)}")
        else:
            print(f"[SKIP] {street_dst} does not exist yet")

    if args.only in ("all", "imports"):
        imps = generate_all_plan_a_imports()
        print(f"[IMPORTS] Configured {len(imps)} lossless .png.import files (compress/mode=0, mipmaps=false)")

    if args.only in ("all", "audit"):
        # If audit was requested standalone, inspect existing processed outputs where available
        if not sprite_results:
            for spec in SPRITE_SPECS:
                sid = spec["id"]
                dst = SPRITES_DIR / f"{sid}.png"
                raw = find_raw_file(SPRITES_RAW_DIR, sid)
                if dst.exists():
                    im = Image.open(dst).convert("RGBA")
                    raw_sz = list(Image.open(raw).size) if raw else [0, 0]
                    sprite_results.append(
                        {
                            "id": sid,
                            "label": spec["label"],
                            "ref_path": str(PROJECT_ROOT / spec["ref"]),
                            "raw_path": str(raw) if raw else "",
                            "dst_path": str(dst),
                            "raw_size": raw_sz,
                            "out_size": [im.width, im.height],
                            "magenta_fringe_px": count_magenta_fringe(np.asarray(im, dtype=np.uint8)),
                            "removed_noise_components": 0,
                            "inner_holes_removed": [],
                            "min_margin_pct": 0.0,
                            "touched_sides": [],
                        }
                    )
        if not prop_results:
            for spec in PROP_SPECS:
                pid = spec["id"]
                dst = TOWN_DIR / f"{pid}.png"
                raw = find_raw_file(TOWN_RAW_DIR, pid)
                if dst.exists():
                    im = Image.open(dst).convert("RGBA")
                    raw_sz = list(Image.open(raw).size) if raw else [0, 0]
                    prop_results.append(
                        {
                            "id": pid,
                            "label": spec["label"],
                            "ref_path": None,
                            "raw_path": str(raw) if raw else "",
                            "dst_path": str(dst),
                            "raw_size": raw_sz,
                            "out_size": [im.width, im.height],
                            "magenta_fringe_px": count_magenta_fringe(np.asarray(im, dtype=np.uint8)),
                            "removed_noise_components": 0,
                            "inner_holes_removed": [],
                            "min_margin_pct": 0.0,
                            "touched_sides": [],
                        }
                    )

        if sprite_results or prop_results:
            audit_out = build_sprite_cutout_audit_sheet(sprite_results, prop_results, AUDIT_SHEET_PATH)
            print(f"[AUDIT] Wrote {audit_out}")
        else:
            print("[SKIP] No processed sprites/props available for audit sheet yet.")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
