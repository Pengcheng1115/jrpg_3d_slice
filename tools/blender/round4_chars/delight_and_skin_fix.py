"""Round 4 Part 1: 3D-Guided Domain-Masked Retinex De-lighting & Skin Tone Calibration.

Takes the native raw Hunyuan3D-2.1 2048x2048 AI Aren GLB:
  third_party_packs/round3_ai_raw/hunyuan21_aren_2048_raw.glb
NEVER uses 2D concept projection or the old modified v3_aren_ai.glb as input.

Algorithm:
1. Orient & normalize raw mesh to TARGET_HEIGHT_M = 2.357m (-Y front, min_z = 0.0).
2. Rasterize all 17,200 triangles in UV space (2048x2048) to obtain per-texel
   3D coordinates (x, y, z) and surface normals (nx, ny, nz).
3. Segment 3D + HSV masks while strictly protecting facial features:
   - Eye whites (S < 0.20, V > 0.62 inside eye 3D bounds)
   - Dark eyelashes / pupils / mouth line (V < 0.26 eyes, V < 0.42 mouth, strictly inside inner face bounds)
   - Amber iris (S > 0.45, H in [12, 58] deg inside eye 3D bounds) & eyebrows
   - Face/neck/ear skin (z >= 1.325m neck-to-head front/side) and hands (|x| >= 0.34m, z in [0.62, 1.12])
4. Perform domain-masked separable 2D Gaussian normalized illumination estimation
   (pure NumPy FFT convolution, sigma = 36 px) strictly within skin_mask so dark hair/eyes
   never pollute the skin illumination field. Divide out baked shadows, clamp, map to
   SKIN_BASE #F6D5BC (246, 213, 188) with warm cheek blush #ECC0A3 (236, 192, 163),
   enforce SKIN_MIN #DFB193 (223, 177, 147) floor, and 3px feather borders.
5. Apply controlled dead-black crease lift & tonal harmony for chestnut hair (#B46230),
   silver-white armor (#EAEEF2), and tunic/pants/boots while preserving 2048px UV crispness.
6. Dilate UV island margins (16px) to eliminate mipmap seam dark edges.
7. Run KayKit 41-bone Rig_Medium + 1H_Sword + 14-track animation export with --shadow-lift 0.0.

Usage:
  E:/Blender/blender-5.2.1-windows-x64/blender.exe --background --python \
    tools/blender/round4_chars/delight_and_skin_fix.py -- \
    [--input third_party_packs/round3_ai_raw/hunyuan21_aren_2048_raw.glb] \
    [--out godot_project/assets/chars_v3/v3_aren_ai.glb] \
    [--save-tex <optional_2048_png>] [--report docs/metrics_r4_part1_char.json]
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
from typing import Any, Dict, Optional, Tuple

import bpy
import numpy as np

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(THIS_DIR, "..", "..", ".."))
ROUND3_AREN_DIR = os.path.join(PROJECT_ROOT, "tools", "blender", "round3_ai_aren")
if ROUND3_AREN_DIR not in sys.path:
    sys.path.insert(0, ROUND3_AREN_DIR)

import rig_ai_aren as r3  # noqa: E402

RAW_AREN_DEFAULT = os.path.join(PROJECT_ROOT, "third_party_packs", "round3_ai_raw", "hunyuan21_aren_2048_raw.glb")
OUT_GLB_DEFAULT = os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_aren_ai.glb")
REPORT_DEFAULT = os.path.join(PROJECT_ROOT, "docs", "metrics_r4_part1_char.json")

# Locked Round 4 Character Style & Skin Tone Palette (sRGB 0..255 -> 0..1)
SKIN_BASE_HEX = "#F6D5BC"
SKIN_WARM_HEX = "#ECC0A3"
SKIN_MIN_HEX = "#DFB193"
HAIR_CHESTNUT_HEX = "#B46230"
ARMOR_SILVER_HEX = "#EAEEF2"


def _hex_to_srgb01(hx: str) -> np.ndarray:
    h = hx.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)], dtype=np.float32) / 255.0


SKIN_BASE = _hex_to_srgb01(SKIN_BASE_HEX)        # (246, 213, 188)
SKIN_WARM = _hex_to_srgb01(SKIN_WARM_HEX)        # (236, 192, 163)
SKIN_MIN = _hex_to_srgb01(SKIN_MIN_HEX)          # (223, 177, 147)
HAIR_CHESTNUT = _hex_to_srgb01(HAIR_CHESTNUT_HEX)  # (180, 98, 48)
ARMOR_SILVER = _hex_to_srgb01(ARMOR_SILVER_HEX)    # (234, 238, 242)

BONE_BASE_HEX = "#EFE9DB"
BONE_MIN_HEX = "#CFC6B2"
BONE_BASE = _hex_to_srgb01(BONE_BASE_HEX)        # (239, 233, 218)
BONE_MIN = _hex_to_srgb01(BONE_MIN_HEX)          # (207, 198, 178)

WEAPONS_DIR = os.path.join(PROJECT_ROOT, "godot_project", "assets", "kaykit_library", "weapons_tools")


def _wpath(filename: str) -> str:
    return os.path.join(WEAPONS_DIR, filename)


CHAR_PROFILES: Dict[str, Dict[str, Any]] = {
    "lina": {
        "category": "character",
        "raw_glb": os.path.join(PROJECT_ROOT, "third_party_packs", "round4_ai_raw", "hunyuan21_lina_2048_raw.glb"),
        "out_glb": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_lina_ai.glb"),
        "height_m": 2.28,
        "neck_override_norm": 1.440,
        "mode": "human_skin",
        "iris_mode": "blue",
        "has_bare_hands": True,
        "weapons": [
            {"glb": _wpath("adv_staff.glb"), "bone": "handslot.r", "name": "Lina_Staff", "scale": 0.76, "kind": "staff", "pitch_deg": 56.0},
        ],
    },
    "baron": {
        "category": "character",
        "raw_glb": os.path.join(PROJECT_ROOT, "third_party_packs", "round4_ai_raw", "hunyuan21_baron_2048_raw.glb"),
        "out_glb": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_baron_ai.glb"),
        "height_m": 2.45,
        "neck_override_norm": 1.580,
        "mode": "human_skin",
        "iris_mode": "dark_brown",
        "has_bare_hands": False,
        "weapons": [
            {"glb": _wpath("adv_axe_1handed.glb"), "bone": "handslot.r", "name": "Baron_1H_Axe", "scale": 0.84, "kind": "1h_axe", "pitch_deg": 24.0},
            {"glb": _wpath("adv_shield_round_color.glb"), "bone": "handslot.l", "name": "Baron_Round_Shield", "scale": 0.85, "kind": "shield", "pitch_deg": 0.0},
        ],
    },
    "morris": {
        "category": "character",
        "raw_glb": os.path.join(PROJECT_ROOT, "third_party_packs", "round4_ai_raw", "hunyuan21_morris_2048_raw.glb"),
        "out_glb": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_morris_ai.glb"),
        "height_m": 2.32,
        "neck_override_norm": None,
        "mode": "human_skin",
        "iris_mode": "blue",
        "has_bare_hands": True,
        "weapons": [],
    },
    "mia": {
        "category": "character",
        "raw_glb": os.path.join(PROJECT_ROOT, "third_party_packs", "round4_ai_raw", "hunyuan21_mia_2048_raw.glb"),
        "out_glb": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_mia_ai.glb"),
        "height_m": 2.25,
        "neck_override_norm": None,
        "mode": "human_skin",
        "iris_mode": "amber",
        "has_bare_hands": True,
        "weapons": [],
    },
    "skeleton_warrior": {
        "category": "monster",
        "raw_glb": os.path.join(PROJECT_ROOT, "third_party_packs", "round4_ai_raw", "hunyuan21_skeleton_warrior_2048_raw.glb"),
        "out_glb": os.path.join(PROJECT_ROOT, "godot_project", "assets", "monsters_v3", "v3_skeleton_warrior_ai.glb"),
        "height_m": 2.38,
        "neck_override_norm": 1.540,
        "mode": "skeleton_bone",
        "iris_mode": "socket",
        "has_bare_hands": False,
        "weapons": [
            {"glb": _wpath("Skeleton_Blade.glb"), "bone": "handslot.r", "name": "Skeleton_Blade", "scale": 0.82, "kind": "1h_axe", "pitch_deg": 24.0},
            {"glb": _wpath("Skeleton_Shield_Small_A.glb"), "bone": "handslot.l", "name": "Skeleton_Round_Shield", "scale": 0.88, "kind": "shield", "pitch_deg": 0.0},
        ],
    },
    "skeleton_mage": {
        "category": "monster",
        "raw_glb": os.path.join(PROJECT_ROOT, "third_party_packs", "round4_ai_raw", "hunyuan21_skeleton_mage_2048_raw.glb"),
        "out_glb": os.path.join(PROJECT_ROOT, "godot_project", "assets", "monsters_v3", "v3_skeleton_mage_ai.glb"),
        "height_m": 2.42,
        "neck_override_norm": None,
        "center_y_by_body": True,
        "mode": "skeleton_bone",
        "iris_mode": "purple_glow",
        "has_bare_hands": False,
        "weapons": [
            {"glb": _wpath("Skeleton_Staff.glb"), "bone": "handslot.r", "name": "Skeleton_Staff", "scale": 0.76, "kind": "staff", "pitch_deg": 56.0},
        ],
    },
    "kai": {
        "category": "character",
        "raw_glb": os.path.join(PROJECT_ROOT, "third_party_packs", "round8_ai_raw", "hunyuan21_kai_2048_raw.glb"),
        "out_glb": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_kai_ai.glb"),
        "height_m": 2.34,
        "neck_override_norm": None,
        "center_y_by_body": True,
        "mode": "human_skin",
        "iris_mode": "blue_grey",
        "has_bare_hands": True,
        "weapons": [
            {"glb": _wpath("adv_crossbow_1handed.glb"), "bone": "handslot.r", "name": "Kai_Crossbow", "scale": 0.68, "kind": "crossbow", "pitch_deg": -16.0, "offset": [0.02, -0.08, 0.04]},
            {"glb": _wpath("adv_quiver.glb"), "bone": "chest", "name": "Kai_Quiver", "scale": 0.92, "kind": "back_quiver", "pitch_deg": 28.0, "offset": [0.06, -0.16, -0.27]},
        ],
    },
    "ranger_captain": {
        "category": "monster",
        "raw_glb": os.path.join(PROJECT_ROOT, "third_party_packs", "round8_ai_raw", "hunyuan21_ranger_captain_2048_raw.glb"),
        "out_glb": os.path.join(PROJECT_ROOT, "godot_project", "assets", "monsters_v3", "v3_ranger_captain_ai.glb"),
        "height_m": 2.52,
        "yaw_deg": 0.0,
        "neck_override_norm": 1.540,
        "center_y_by_body": True,
        "mode": "skeleton_bone",
        "iris_mode": "socket",
        "has_bare_hands": False,
        "weapons": [
            {"glb": _wpath("sword_D.glb"), "bone": "handslot.r", "name": "RangerCaptain_Sword", "scale": 0.72, "kind": "1h_melee", "pitch_deg": 24.0},
            {"glb": _wpath("Skeleton_Shield_Large_A.glb"), "bone": "handslot.l", "name": "RangerCaptain_Shield", "scale": 0.86, "kind": "shield", "pitch_deg": 0.0},
        ],
    },
}


def _next_smooth_len(m: int) -> int:
    best = 1 << int(np.ceil(np.log2(max(2, m))))
    for p2 in range(1, 14):
        for p3 in range(0, 4):
            cand = (1 << p2) * (3 ** p3)
            if cand >= m and cand < best:
                best = cand
    return best


def gaussian_blur_2d_separable(arr: np.ndarray, sigma: float) -> np.ndarray:
    """Exact separable 2D Gaussian convolution (fast spatial kernel for small sigma, zero-padded FFT for large sigma)."""
    if sigma <= 1e-3:
        return arr.copy().astype(np.float32)
    h, w = arr.shape[:2]
    r = int(np.ceil(3.0 * sigma))

    if r <= 8:
        x = np.arange(-r, r + 1, dtype=np.float32)
        k = np.exp(-0.5 * (x / float(sigma)) ** 2)
        k /= k.sum()
        arr_f = arr.astype(np.float32)
        pad_w = np.pad(arr_f, ((0, 0), (r, r)) + (() if arr.ndim == 2 else ((0, 0),)), mode="constant")
        row_blur = np.zeros_like(arr_f, dtype=np.float32)
        for i, weight in enumerate(k):
            row_blur += weight * pad_w[:, i : i + w]
        pad_h = np.pad(row_blur, ((r, r), (0, 0)) + (() if arr.ndim == 2 else ((0, 0),)), mode="constant")
        out = np.zeros_like(arr_f, dtype=np.float32)
        for i, weight in enumerate(k):
            out += weight * pad_h[i : i + h, :]
        return out

    nh = _next_smooth_len(h + 2 * r)
    nw = _next_smooth_len(w + 2 * r)

    def _kern_rfft(n: int) -> np.ndarray:
        x = np.arange(n, dtype=np.float32)
        x = np.where(x > n // 2, x - n, x)
        k = np.exp(-0.5 * (x / float(sigma)) ** 2)
        k[np.abs(x) > r] = 0.0
        k /= k.sum()
        return np.fft.rfft(k)

    kh = _kern_rfft(nh)[:, None]
    kw = _kern_rfft(nw)[None, :]

    if arr.ndim == 2:
        row_blur = np.fft.irfft(np.fft.rfft(arr.astype(np.float32), n=nw, axis=1) * kw, n=nw, axis=1)[:, :w]
        out = np.fft.irfft(np.fft.rfft(row_blur, n=nh, axis=0) * kh, n=nh, axis=0)[:h, :]
        return out.astype(np.float32)

    c = arr.shape[2]
    out = np.empty((h, w, c), dtype=np.float32)
    for ch in range(c):
        row_blur = np.fft.irfft(np.fft.rfft(arr[..., ch].astype(np.float32), n=nw, axis=1) * kw, n=nw, axis=1)[:, :w]
        out[..., ch] = np.fft.irfft(np.fft.rfft(row_blur, n=nh, axis=0) * kh, n=nh, axis=0)[:h, :].astype(np.float32)
    return out


def rgb_to_hsv_np(srgb: np.ndarray) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Convert (H, W, 3) float32 sRGB [0..1] to H_deg [0..360), S [0..1], V [0..1]."""
    r, g, b = srgb[..., 0], srgb[..., 1], srgb[..., 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    df = mx - mn
    hue = np.zeros_like(mx)
    md = df > 1e-6
    mr = md & (mx == r)
    mg = md & (mx == g)
    mb = md & (mx == b)
    hue[mr] = ((g[mr] - b[mr]) / df[mr]) % 6.0
    hue[mg] = ((b[mg] - r[mg]) / df[mg]) + 2.0
    hue[mb] = ((r[mb] - g[mb]) / df[mb]) + 4.0
    h_deg = (hue * 60.0) % 360.0
    s_sat = np.where(mx > 1e-6, df / np.maximum(mx, 1e-6), 0.0)
    v_val = mx
    return h_deg, s_sat, v_val


def rasterize_uv_to_3d(mesh_obj: bpy.types.Object, width: int, height: int) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Rasterize oriented mesh triangles into UV space (row 0 = v=0 bottom, matching Blender img.pixels)."""
    me = mesh_obj.data
    uv_lay = me.uv_layers.active.data
    pos_map = np.zeros((height, width, 3), dtype=np.float32)
    nrm_map = np.zeros((height, width, 3), dtype=np.float32)
    cov_map = np.zeros((height, width), dtype=bool)

    verts = me.vertices
    loops = me.loops
    v_cos = np.array([v.co for v in verts], dtype=np.float32)
    v_nrms = np.array([v.normal for v in verts], dtype=np.float32)

    for poly in me.polygons:
        l_idx = poly.loop_indices
        if len(l_idx) != 3:
            continue
        i0, i1, i2 = l_idx[0], l_idx[1], l_idx[2]
        uv0, uv1, uv2 = uv_lay[i0].uv, uv_lay[i1].uv, uv_lay[i2].uv
        x0, y0 = uv0.x * width - 0.5, uv0.y * height - 0.5
        x1, y1 = uv1.x * width - 0.5, uv1.y * height - 0.5
        x2, y2 = uv2.x * width - 0.5, uv2.y * height - 0.5
        denom = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(denom) < 1e-8:
            continue

        xmin = max(0, int(np.floor(min(x0, x1, x2))))
        xmax = min(width - 1, int(np.ceil(max(x0, x1, x2))))
        ymin = max(0, int(np.floor(min(y0, y1, y2))))
        ymax = min(height - 1, int(np.ceil(max(y0, y1, y2))))
        if xmin > xmax or ymin > ymax:
            continue

        xs = np.arange(xmin, xmax + 1, dtype=np.float32)[None, :]
        ys = np.arange(ymin, ymax + 1, dtype=np.float32)[:, None]
        w0 = ((y1 - y2) * (xs - x2) + (x2 - x1) * (ys - y2)) / denom
        w1 = ((y2 - y0) * (xs - x2) + (x0 - x2) * (ys - y2)) / denom
        w2 = 1.0 - w0 - w1

        inside = (w0 >= -2e-3) & (w1 >= -2e-3) & (w2 >= -2e-3)
        sub_cov = cov_map[ymin : ymax + 1, xmin : xmax + 1]
        write = inside & (~sub_cov)
        if not np.any(write):
            continue

        iy, ix = np.where(write)
        b0 = w0[iy, ix][:, None]
        b1 = w1[iy, ix][:, None]
        b2 = w2[iy, ix][:, None]
        vi0 = loops[i0].vertex_index
        vi1 = loops[i1].vertex_index
        vi2 = loops[i2].vertex_index

        pos_map[ymin + iy, xmin + ix] = b0 * v_cos[vi0] + b1 * v_cos[vi1] + b2 * v_cos[vi2]
        n_interp = b0 * v_nrms[vi0] + b1 * v_nrms[vi1] + b2 * v_nrms[vi2]
        n_len = np.linalg.norm(n_interp, axis=-1, keepdims=True)
        nrm_map[ymin + iy, xmin + ix] = n_interp / np.maximum(n_len, 1e-6)
        cov_map[ymin + iy, xmin + ix] = True

    return cov_map, pos_map, nrm_map


def dilate_uv_islands(srgb: np.ndarray, valid_mask: np.ndarray, passes: int = 16) -> np.ndarray:
    """Propagate updated UV island border colors outward into padding gutters to prevent mipmap seams."""
    out = srgb.copy()
    valid = valid_mask.copy()
    h, w, _ = out.shape
    if not np.any(valid):
        return out

    for _ in range(passes):
        if np.all(valid):
            break
        acc = np.zeros((h, w, 3), dtype=np.float32)
        cnt = np.zeros((h, w), dtype=np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                ys_dst = slice(max(0, dy), h + min(0, dy))
                xs_dst = slice(max(0, dx), w + min(0, dx))
                ys_src = slice(max(0, -dy), h + min(0, -dy))
                xs_src = slice(max(0, -dx), w + min(0, -dx))
                v_shift = valid[ys_src, xs_src]
                acc[ys_dst, xs_dst][v_shift] += out[ys_src, xs_src][v_shift]
                cnt[ys_dst, xs_dst][v_shift] += 1.0
        fill = (~valid) & (cnt > 0.0)
        if not np.any(fill):
            break
        out[fill] = acc[fill] / cnt[fill, None]
        valid = valid | fill
    return np.clip(out, 0.0, 1.0)


def _fill_skin_pinholes(skin_mask: np.ndarray, allowed_mask: np.ndarray, passes: int = 2) -> np.ndarray:
    """Clean 1px pinholes inside skin regions without crossing into protected features or hair."""
    m = skin_mask.copy()
    h, w = m.shape
    for _ in range(passes):
        nbr_cnt = np.zeros((h, w), dtype=np.int32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                ys_dst = slice(max(0, dy), h + min(0, dy))
                xs_dst = slice(max(0, dx), w + min(0, dx))
                ys_src = slice(max(0, -dy), h + min(0, -dy))
                xs_src = slice(max(0, -dx), w + min(0, -dx))
                nbr_cnt[ys_dst, xs_dst] += m[ys_src, xs_src].astype(np.int32)
        m = m | (allowed_mask & (nbr_cnt >= 6))
    return m


def _interior_erode(mask: np.ndarray, cov_map: np.ndarray, pixels: int = 2) -> np.ndarray:
    """Erode skin mask inward ONLY away from covered non-skin pixels (never eroding away from UV island gutters!)."""
    m = mask.copy()
    non_skin_cov = cov_map & (~mask)
    h, w = m.shape
    for _ in range(pixels):
        hit_other = np.zeros_like(m)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ys_dst = slice(max(0, dy), h + min(0, dy))
            xs_dst = slice(max(0, dx), w + min(0, dx))
            ys_src = slice(max(0, -dy), h + min(0, -dy))
            xs_src = slice(max(0, -dx), w + min(0, -dx))
            sub = np.zeros_like(m)
            sub[ys_dst, xs_dst] = non_skin_cov[ys_src, xs_src]
            hit_other |= sub
        m = m & (~hit_other)
        non_skin_cov = cov_map & (~m)
    return m


def delight_and_calibrate_albedo(
    srgb_orig: np.ndarray,
    cov_map: np.ndarray,
    pos_map: np.ndarray,
    nrm_map: np.ndarray,
    sigma_skin: float = 36.0,
) -> Tuple[np.ndarray, Dict[str, Any]]:
    """Run 3D-guided domain-masked Retinex delighting & Round 4 skin/hair/armor calibration."""
    h_deg, s_sat, v_val = rgb_to_hsv_np(srgb_orig)
    X, Y, Z = pos_map[..., 0], pos_map[..., 1], pos_map[..., 2]
    _NX, NY, _NZ = nrm_map[..., 0], nrm_map[..., 1], nrm_map[..., 2]

    # 1. Tight 3D facial feature protection boxes (never trigger on outer sideburn/temple shadows or bangs!)
    eye_box = cov_map & (np.abs(X) >= 0.052) & (np.abs(X) <= 0.255) & (Z >= 1.545) & (Z <= 1.705) & (Y < -0.24)
    mouth_box = cov_map & (np.abs(X) <= 0.095) & (Z >= 1.455) & (Z <= 1.518) & (Y < -0.30)

    eye_white = eye_box & (s_sat < 0.20) & (v_val > 0.62)
    iris_amber = eye_box & (s_sat > 0.45) & (h_deg >= 12.0) & (h_deg <= 58.0) & (v_val >= 0.18)
    dark_lash_pupil = eye_box & (v_val < 0.26)
    mouth_line = mouth_box & (v_val < 0.42)

    protect_feat = eye_white | iris_amber | dark_lash_pupil | mouth_line

    # 2. 3D + Color masks for Face/Neck/Ears Skin and Hands Skin
    warm_skin_hue = (h_deg <= 46.0) | (h_deg >= 336.0)
    not_blue_collar = ~((h_deg >= 140.0) & (h_deg <= 290.0))

    # Face (z >= 1.38m front/sides/ears) + Neck down to collar seam (z in [1.325, 1.385], |x|<=0.155, S>=0.20)
    face_head_3d = cov_map & (Z >= 1.38) & ((Y < 0.08) | ((np.abs(X) >= 0.22) & (Z <= 1.76) & (Y < 0.12)))
    neck_3d = cov_map & (Z >= 1.325) & (Z < 1.385) & (np.abs(X) <= 0.155) & (Y < 0.16)
    face_allowed = (face_head_3d | neck_3d) & not_blue_collar & (~protect_feat) & (s_sat <= 0.63)
    min_skin_sat = np.where(Z < 1.385, 0.20, 0.08)
    face_skin_raw = face_allowed & warm_skin_hue & (s_sat >= min_skin_sat) & (s_sat <= 0.62) & (v_val >= 0.20)
    face_skin_mask = _fill_skin_pinholes(face_skin_raw, face_allowed, passes=2)

    # Hands (|x| >= 0.34m, z in [0.62, 1.12] refined to exclude silver bracer & dark leather cuff)
    hand_3d = cov_map & (np.abs(X) >= 0.34) & (Z >= 0.62) & (Z <= 1.12)
    hand_allowed = hand_3d & (np.abs(X) >= 0.47) & (Z <= 0.89) & not_blue_collar & (s_sat <= 0.62)
    hand_skin_raw = hand_allowed & warm_skin_hue & (s_sat >= 0.18) & (s_sat <= 0.60) & (v_val >= 0.26)
    hand_skin_mask = _fill_skin_pinholes(hand_skin_raw, hand_allowed, passes=2)

    skin_mask = face_skin_mask | hand_skin_mask

    # 3. Domain-Masked Normalized Gaussian Local Illumination Estimation (sigma ~ 32-42px)
    m_float = skin_mask.astype(np.float32)
    i_blur = gaussian_blur_2d_separable(srgb_orig * m_float[..., None], sigma=sigma_skin)
    m_blur = gaussian_blur_2d_separable(m_float, sigma=sigma_skin)
    l_local = i_blur / np.maximum(m_blur[..., None], 1e-4)

    # Divide out low-frequency baked shadow field & clamp against blowouts
    ratio = srgb_orig / np.maximum(l_local, 0.06)
    ratio_clamped = np.clip(ratio, 0.88, 1.06)
    detail = 1.0 + 0.50 * (ratio_clamped - 1.0)
    skin_mapped = SKIN_BASE[None, None, :] * detail

    # Warm cheek blush (#ECC0A3) + gentle ear & fingertip warmth
    cheek_d2 = (
        ((np.abs(X) - 0.142) / 0.072) ** 2
        + ((Z - 1.535) / 0.052) ** 2
        + (np.maximum(0.0, Y + 0.24) / 0.10) ** 2
    )
    cheek_w = np.where((Z >= 1.44) & (Y < -0.20), 0.36 * np.exp(-0.5 * cheek_d2), 0.0)
    ear_w = np.where((np.abs(X) >= 0.245) & (Z >= 1.46) & (Z <= 1.76), 0.22, 0.0)
    hand_w = np.where(hand_skin_mask & (Z < 0.77), 0.16, 0.0)
    warm_w = np.clip(np.maximum(cheek_w, np.maximum(ear_w, hand_w)), 0.0, 0.42)

    skin_blushed = skin_mapped * (1.0 - warm_w[..., None]) + SKIN_WARM[None, None, :] * warm_w[..., None]
    # Enforce SKIN_MIN (#DFB193) floor across skin domain so real-time lights/shadows drive all shading
    skin_target = np.clip(np.maximum(skin_blushed, SKIN_MIN[None, None, :]), 0.0, 1.0)

    # 3px edge feathering ONLY against covered non-skin pixels (never pull UV chart edges toward empty gutter!)
    skin_interior = _interior_erode(skin_mask, cov_map, pixels=2)
    m_cov_blur = gaussian_blur_2d_separable(m_float, sigma=1.05)
    cov_blur = gaussian_blur_2d_separable(cov_map.astype(np.float32), sigma=1.05)
    m_feather = m_cov_blur / np.maximum(cov_blur, 1e-4)
    skin_alpha = np.where(skin_interior, 1.0, np.clip(m_feather, 0.0, 1.0))
    skin_alpha = np.where(cov_map & (~protect_feat), skin_alpha, 0.0)

    # 4. Hair (#B46230), Silver Armor (#EAEEF2), & Clothing Dead-Black Crease Recovery
    hair_mask = (
        cov_map
        & (Z >= 1.44)
        & ((h_deg <= 52.0) | (h_deg >= 340.0))
        & (s_sat >= 0.56)
        & (~skin_mask)
        & (~protect_feat)
    )
    silver_3d = ((Z >= 0.95) & (Z <= 1.46)) | ((np.abs(X) >= 0.34) & (Z >= 0.82) & (Z <= 1.16))
    silver_mask = (
        cov_map
        & silver_3d
        & (s_sat < 0.18)
        & (v_val >= 0.36)
        & (~skin_mask)
        & (~protect_feat)
        & (~hair_mask)
    )
    other_mask = cov_map & (~skin_mask) & (~protect_feat) & (~hair_mask) & (~silver_mask)

    out_srgb = srgb_orig.copy()

    # 4a. Hair: lift dead-black folds (V < 0.14) and calibrate toward warm chestnut #B46230
    # balanced with oak-chestnut G/B warmth so ACES + toon renders chestnut brown (not scarlet red or grey)
    if np.any(hair_mask):
        hm_f = hair_mask.astype(np.float32)
        h_blur = gaussian_blur_2d_separable(srgb_orig * hm_f[..., None], sigma=24.0)
        hm_blur = gaussian_blur_2d_separable(hm_f, sigma=24.0)
        l_hair = h_blur / np.maximum(hm_blur[..., None], 1e-4)
        v_l_hair = np.max(l_hair, axis=-1)
        # Preserve local strand highlights & creases while keeping highlights below red ACES saturation shift
        v_detail_hair = np.clip(v_val / np.maximum(v_l_hair, 0.14), 0.56, 1.08)
        v_detail_hair = np.where(v_val < 0.14, np.maximum(v_detail_hair, 0.54 + 1.0 * v_val), v_detail_hair)
        # Warm chestnut anchor pre-compensated for ACES + toon G/B compression so it renders matching #B46230
        chestnut_aces_safe = np.array([176.0 / 255.0, 114.0 / 255.0, 68.0 / 255.0], dtype=np.float32)
        hair_chestnut_field = chestnut_aces_safe[None, None, :] * v_detail_hair[..., None]
        hair_updated = np.clip(srgb_orig * 0.10 + hair_chestnut_field * 0.90, 0.0, 1.0)
        out_srgb[hair_mask] = hair_updated[hair_mask]

    # 4b. Silver armor (chestplate, pauldrons, bracers): delight & lift toward #EAEEF2 preserving bevels
    if np.any(silver_mask):
        sm_f = silver_mask.astype(np.float32)
        s_blur = gaussian_blur_2d_separable(srgb_orig * sm_f[..., None], sigma=28.0)
        sm_blur = gaussian_blur_2d_separable(sm_f, sigma=28.0)
        l_silver = s_blur / np.maximum(sm_blur[..., None], 1e-4)
        v_l_silver = np.max(l_silver, axis=-1)
        v_detail_silver = np.clip(v_val / np.maximum(v_l_silver, 0.20), 0.74, 1.03)
        v_detail_silver = np.where(v_val < 0.14, np.maximum(v_detail_silver, 0.72), v_detail_silver)
        silver_target = ARMOR_SILVER[None, None, :] * v_detail_silver[..., None]
        silver_updated = np.clip(srgb_orig * 0.28 + silver_target * 0.72, 0.0, 1.0)
        out_srgb[silver_mask] = silver_updated[silver_mask]

    # 4c. Tunic, pants, belt, boots: hue-preserving dead-black crease lift (V < 0.14 & gentle shadow toe)
    if np.any(other_mask):
        # Hue-preserving value curve: lifts V < 0.14 cleanly without washing out midtones or turning grey
        v_safe = np.maximum(v_val, 1e-4)
        v_lifted = np.where(
            v_val < 0.14,
            0.16 + v_val * 0.72,
            np.where(v_val < 0.42, v_val + (0.42 - v_val) * 0.28, v_val),
        )
        scale_other = np.clip(v_lifted / v_safe, 1.0, 2.6)
        other_rgb = np.clip(srgb_orig * scale_other[..., None], 0.0, 1.0)
        out_srgb[other_mask] = other_rgb[other_mask]

    # 5. Composite feathered skin over background & keep protected facial features 100% sharp
    out_srgb = out_srgb * (1.0 - skin_alpha[..., None]) + skin_target * skin_alpha[..., None]
    out_srgb[protect_feat] = srgb_orig[protect_feat]

    # 6. Dilate UV islands outward 16px into uncovered padding gutter to eliminate mipmap black seams
    out_srgb = dilate_uv_islands(out_srgb, cov_map, passes=16)

    # Gather exact diagnostic stats on face & hands & features
    front_face_skin = face_skin_mask & (Z >= 1.44) & (Y < -0.18)
    neck_skin = face_skin_mask & (Z < 1.44)
    before_face_rgb = (srgb_orig[front_face_skin] * 255.0) if np.any(front_face_skin) else np.zeros((1, 3))
    after_face_rgb = (out_srgb[front_face_skin] * 255.0) if np.any(front_face_skin) else np.zeros((1, 3))
    after_neck_rgb = (out_srgb[neck_skin] * 255.0) if np.any(neck_skin) else np.zeros((1, 3))
    after_hand_rgb = (out_srgb[hand_skin_mask] * 255.0) if np.any(hand_skin_mask) else np.zeros((1, 3))
    after_hair_rgb = (out_srgb[hair_mask] * 255.0) if np.any(hair_mask) else np.zeros((1, 3))
    after_silver_rgb = (out_srgb[silver_mask] * 255.0) if np.any(silver_mask) else np.zeros((1, 3))

    protect_diff = float(np.max(np.abs(out_srgb[protect_feat] - srgb_orig[protect_feat]))) if np.any(protect_feat) else 0.0

    stats = {
        "uv_covered_pixels": int(cov_map.sum()),
        "uv_coverage_pct": round(100.0 * float(cov_map.mean()), 2),
        "sigma_skin_px": sigma_skin,
        "feather_px": 3.0,
        "uv_dilation_px": 16,
        "mask_counts": {
            "face_neck_skin_px": int(face_skin_mask.sum()),
            "hand_skin_px": int(hand_skin_mask.sum()),
            "protected_eye_white_px": int(eye_white.sum()),
            "protected_iris_amber_px": int(iris_amber.sum()),
            "protected_dark_lash_pupil_px": int(dark_lash_pupil.sum()),
            "protected_mouth_line_px": int(mouth_line.sum()),
            "protected_total_px": int(protect_feat.sum()),
            "hair_px": int(hair_mask.sum()),
            "silver_armor_px": int(silver_mask.sum()),
            "other_cloth_px": int(other_mask.sum()),
        },
        "protected_features_max_delta": round(protect_diff, 6),
        "face_skin_before_srgb_mean": [round(float(x), 1) for x in before_face_rgb.mean(axis=0)],
        "face_skin_before_srgb_p10": [round(float(x), 1) for x in np.percentile(before_face_rgb, 10, axis=0)],
        "face_skin_after_srgb_mean": [round(float(x), 1) for x in after_face_rgb.mean(axis=0)],
        "face_skin_after_srgb_median": [round(float(x), 1) for x in np.median(after_face_rgb, axis=0)],
        "face_skin_after_srgb_p05": [round(float(x), 1) for x in np.percentile(after_face_rgb, 5, axis=0)],
        "neck_skin_after_srgb_mean": [round(float(x), 1) for x in after_neck_rgb.mean(axis=0)],
        "hand_skin_after_srgb_mean": [round(float(x), 1) for x in after_hand_rgb.mean(axis=0)],
        "hair_after_srgb_median": [round(float(x), 1) for x in np.median(after_hair_rgb, axis=0)],
        "silver_armor_after_srgb_median": [round(float(x), 1) for x in np.median(after_silver_rgb, axis=0)],
    }
    return out_srgb, stats


def delight_and_calibrate_character(
    srgb_orig: np.ndarray,
    cov_map: np.ndarray,
    pos_map: np.ndarray,
    nrm_map: np.ndarray,
    char_id: str,
    height_m: float,
    sigma_skin: float = 36.0,
) -> Tuple[np.ndarray, Dict[str, Any]]:
    """Character-aware 3D-Guided Domain-Masked Retinex delighting & skin/bone calibration."""
    if char_id == "aren":
        return delight_and_calibrate_albedo(srgb_orig, cov_map, pos_map, nrm_map, sigma_skin=sigma_skin)

    prof = CHAR_PROFILES[char_id]
    scale_ref = r3.TARGET_HEIGHT_M / max(0.5, float(height_m))
    X = pos_map[..., 0] * scale_ref
    Y = pos_map[..., 1] * scale_ref
    Z = pos_map[..., 2] * scale_ref

    h_deg, s_sat, v_val = rgb_to_hsv_np(srgb_orig)
    warm_skin_hue = (h_deg <= 46.0) | (h_deg >= 336.0)
    not_blue_collar = ~((h_deg >= 140.0) & (h_deg <= 290.0))

    # --- Case A: Skeletons (bone-neutral Retinex #EFE9DB, dark eye/rib cavities 100% protected, NEVER flesh-tinted!) ---
    if prof["mode"] == "skeleton_bone":
        if char_id == "skeleton_warrior":
            eye_box = cov_map & (np.abs(X) >= 0.03) & (np.abs(X) <= 0.23) & (Z >= 1.50) & (Z <= 1.83) & (Y < -0.05)
            mouth_box = cov_map & (np.abs(X) <= 0.13) & (Z >= 1.44) & (Z <= 1.65) & (Y < -0.08)
            nose_box = cov_map & (np.abs(X) <= 0.06) & (Z >= 1.54) & (Z <= 1.71) & (Y < -0.10)
            rib_pelvis_box = cov_map & (np.abs(X) <= 0.27) & (Z >= 0.72) & (Z <= 1.46) & (Y < 0.08)
            dark_sockets = (eye_box | mouth_box | nose_box) & (v_val < 0.30)
            dark_rib_gaps = rib_pelvis_box & (v_val < 0.25)
            protect_feat = dark_sockets | dark_rib_gaps

            # Strictly protect neutral steel helmet dome/cheek guards & bronze pauldrons / leather straps/belt
            helmet_prot = (
                (Z >= 1.79)
                | ((Z >= 1.66) & (s_sat < 0.115))
                | ((Z >= 1.46) & ((np.abs(X) >= 0.205) | (Y >= -0.01)) & (s_sat < 0.18))
            )
            pauldron_belt_prot = (
                ((Z >= 0.96) & (Z <= 1.52) & (np.abs(X) >= 0.17) & ((s_sat >= 0.36) | (h_deg < 24.0)))
                | ((Z >= 0.68) & (Z <= 1.38) & (np.abs(X) <= 0.26) & ((s_sat >= 0.38) | (h_deg < 24.0)))
            )
            bone_mask = (
                cov_map
                & (~protect_feat)
                & (~helmet_prot)
                & (~pauldron_belt_prot)
                & (s_sat <= 0.36)
                & (v_val >= 0.42)
                & (((h_deg >= 20.0) & (h_deg <= 55.0)) | ((Z < 1.48) & (s_sat < 0.12)))
            )
        elif char_id == "ranger_captain":
            eye_box = cov_map & (np.abs(X) >= 0.025) & (np.abs(X) <= 0.23) & (Z >= 1.45) & (Z <= 1.84) & (Y < 0.02)
            mouth_box = cov_map & (np.abs(X) <= 0.13) & (Z >= 1.38) & (Z <= 1.64) & (Y < 0.02)
            nose_box = cov_map & (np.abs(X) <= 0.06) & (Z >= 1.48) & (Z <= 1.70) & (Y < 0.0)
            rib_pelvis_box = cov_map & (np.abs(X) <= 0.28) & (Z >= 0.68) & (Z <= 1.44) & (Y < 0.10)
            is_teal_cloak = (h_deg >= 130.0) & (h_deg <= 240.0) & (s_sat >= 0.14)
            dark_sockets = (eye_box | mouth_box | nose_box) & (~is_teal_cloak) & (v_val < 0.30)
            dark_rib_gaps = rib_pelvis_box & (~is_teal_cloak) & (v_val < 0.25)
            protect_feat = dark_sockets | dark_rib_gaps

            hood_cloak_prot = (
                (Z >= 1.78)
                | ((Z >= 1.56) & ((np.abs(X) >= 0.205) | (Y >= 0.01)))
                | is_teal_cloak
                | ((Z >= 0.88) & (Z <= 1.52) & (np.abs(X) >= 0.17) & ((s_sat >= 0.34) | (h_deg < 26.0)))
                | (s_sat >= 0.38)
            )
            bone_mask = (
                cov_map
                & (~protect_feat)
                & (~hood_cloak_prot)
                & (s_sat <= 0.36)
                & (v_val >= 0.40)
                & (((h_deg >= 18.0) & (h_deg <= 56.0)) | ((Z < 1.46) & (s_sat < 0.14)))
            )
        else:  # skeleton_mage (new v2 exposed-rib + black-empty-socket skeleton mage!)
            eye_box = cov_map & (np.abs(X) >= 0.025) & (np.abs(X) <= 0.23) & (Z >= 1.38) & (Z <= 1.78) & (Y < 0.04)
            mouth_box = cov_map & (np.abs(X) <= 0.12) & (Z >= 1.34) & (Z <= 1.56) & (Y < 0.04)
            nose_box = cov_map & (np.abs(X) <= 0.055) & (Z >= 1.44) & (Z <= 1.62) & (Y < 0.02)
            rib_pelvis_box = cov_map & (np.abs(X) <= 0.27) & (Z >= 0.65) & (Z <= 1.38) & (Y < 0.10)
            is_purple_robe = (h_deg >= 205.0) & (h_deg <= 340.0) & (s_sat >= 0.14)
            dark_sockets = (eye_box | mouth_box | nose_box) & (~is_purple_robe) & (v_val < 0.30)
            dark_rib_gaps = rib_pelvis_box & (~is_purple_robe) & (v_val < 0.25)
            protect_feat = dark_sockets | dark_rib_gaps

            # Exclude purple pointed hat dome/brim (Z>=1.76 or brim edges), purple robes & gold trim (S>=0.37)
            hat_robe_prot = (
                (Z >= 1.78)
                | ((Z >= 1.66) & ((np.abs(X) >= 0.205) | (Y >= 0.02)))
                | is_purple_robe
                | (s_sat >= 0.37)
            )
            bone_mask = (
                cov_map
                & (~protect_feat)
                & (~hat_robe_prot)
                & (s_sat <= 0.36)
                & (v_val >= 0.42)
                & (((h_deg >= 20.0) & (h_deg <= 55.0)) | ((Z < 1.42) & (s_sat < 0.12)))
            )

        # Keep bone_mask tight (do NOT call _fill_skin_pinholes across dark rib gaps/eye sockets!)
        m_float = bone_mask.astype(np.float32)
        i_blur = gaussian_blur_2d_separable(srgb_orig * m_float[..., None], sigma=32.0)
        m_blur = gaussian_blur_2d_separable(m_float, sigma=32.0)
        l_local = i_blur / np.maximum(m_blur[..., None], 1e-4)

        ratio = srgb_orig / np.maximum(l_local, 0.06)
        ratio_clamped = np.clip(ratio, 0.86, 1.06)
        detail = 1.0 + 0.55 * (ratio_clamped - 1.0)
        bone_mapped = BONE_BASE[None, None, :] * detail
        bone_target = np.clip(np.maximum(bone_mapped, BONE_MIN[None, None, :]), 0.0, 1.0)

        bone_interior = _interior_erode(bone_mask, cov_map, pixels=2)
        m_cov_blur = gaussian_blur_2d_separable(m_float, sigma=1.05)
        cov_blur = gaussian_blur_2d_separable(cov_map.astype(np.float32), sigma=1.05)
        m_feather = m_cov_blur / np.maximum(cov_blur, 1e-4)
        bone_alpha = np.where(bone_interior, 1.0, np.clip(m_feather, 0.0, 1.0))
        bone_alpha = np.where(cov_map & (~protect_feat), bone_alpha, 0.0)

        # Gentle midtone robe/armor shadow lift ONLY on mid-dark colored armor/robes (never lift pitch-black holes!)
        other_mask = cov_map & (~bone_mask) & (~protect_feat) & (v_val >= 0.12)
        out_srgb = srgb_orig.copy()
        if np.any(other_mask):
            v_safe = np.maximum(v_val, 1e-4)
            v_lifted = np.where(v_val < 0.42, v_val + (0.42 - v_val) * 0.25, v_val)
            scale_other = np.clip(v_lifted / v_safe, 1.0, 1.75)
            other_rgb = np.clip(srgb_orig * scale_other[..., None], 0.0, 1.0)
            out_srgb[other_mask] = other_rgb[other_mask]

        out_srgb = out_srgb * (1.0 - bone_alpha[..., None]) + bone_target * bone_alpha[..., None]
        out_srgb[protect_feat] = srgb_orig[protect_feat]
        out_srgb = dilate_uv_islands(out_srgb, cov_map, passes=16)

        front_skull = bone_mask & (Z >= 1.38) & (Y < 0.05)
        before_rgb = (srgb_orig[front_skull] * 255.0) if np.any(front_skull) else np.zeros((1, 3))
        after_rgb = (out_srgb[front_skull] * 255.0) if np.any(front_skull) else np.zeros((1, 3))
        protect_diff = float(np.max(np.abs(out_srgb[protect_feat] - srgb_orig[protect_feat]))) if np.any(protect_feat) else 0.0
        stats = {
            "mode": "skeleton_bone",
            "target_tone_hex": BONE_BASE_HEX,
            "uv_covered_pixels": int(cov_map.sum()),
            "uv_coverage_pct": round(100.0 * float(cov_map.mean()), 2),
            "sigma_px": 32.0,
            "feather_px": 3.0,
            "uv_dilation_px": 16,
            "mask_counts": {
                "bone_px": int(bone_mask.sum()),
                "protected_total_px": int(protect_feat.sum()),
                "other_cloth_armor_px": int(other_mask.sum()),
            },
            "protected_features_max_delta": round(protect_diff, 6),
            "face_skin_before_srgb_mean": [round(float(x), 1) for x in before_rgb.mean(axis=0)],
            "face_skin_after_srgb_mean": [round(float(x), 1) for x in after_rgb.mean(axis=0)],
            "face_skin_after_srgb_median": [round(float(x), 1) for x in np.median(after_rgb, axis=0)],
            "face_skin_after_srgb_p05": [round(float(x), 1) for x in np.percentile(after_rgb, 5, axis=0)],
            "neck_skin_after_srgb_mean": [],
            "hand_skin_after_srgb_mean": [],
        }
        return out_srgb, stats

    # --- Case B: Humanoids with Skin Calibration (#F6D5BC, #ECC0A3, #DFB193) ---
    if char_id == "lina":
        eye_box = cov_map & (np.abs(X) >= 0.055) & (np.abs(X) <= 0.255) & (Z >= 1.60) & (Z <= 1.85) & (Y < -0.24)
        mouth_box = cov_map & (np.abs(X) <= 0.11) & (Z >= 1.46) & (Z <= 1.58) & (Y < -0.28)
        eye_white = eye_box & (s_sat < 0.22) & (v_val > 0.60)
        iris_prot = eye_box & (h_deg >= 175.0) & (h_deg <= 265.0) & (s_sat > 0.22)
        dark_lash_pupil = eye_box & (v_val < 0.28)
        mouth_line = mouth_box & (v_val < 0.46)
        protect_feat = eye_white | iris_prot | dark_lash_pupil | mouth_line

        # Protect Lina's golden blonde hair (H >= 30 & S >= 0.42, or crown/side twin-tails)
        hair_prot = (
            ((h_deg >= 29.5) & (h_deg <= 60.0) & (s_sat >= 0.42))
            | (Z >= 1.89)
            | ((np.abs(X) >= 0.24) & (Z >= 1.24))
            | (Y >= 0.02)
        )
        face_head_3d = cov_map & (Z >= 1.40) & (Z <= 1.92) & (np.abs(X) <= 0.24) & (Y < 0.04)
        neck_3d = cov_map & (Z >= 1.35) & (Z < 1.44) & (np.abs(X) <= 0.16) & (Y < 0.10)
        face_allowed = (face_head_3d | neck_3d) & not_blue_collar & (~protect_feat) & (~hair_prot) & (s_sat <= 0.56)
        face_skin_raw = face_allowed & (h_deg <= 32.0) & (s_sat >= 0.12) & (v_val >= 0.24)
        face_skin_mask = _fill_skin_pinholes(face_skin_raw, face_allowed, passes=2)

        hand_3d = cov_map & (np.abs(X) >= 0.43) & (Z >= 0.56) & (Z <= 0.90)
        hand_allowed = hand_3d & not_blue_collar & (s_sat <= 0.58)
        hand_skin_raw = hand_allowed & (h_deg <= 34.0) & (s_sat >= 0.16) & (v_val >= 0.24)
        hand_skin_mask = _fill_skin_pinholes(hand_skin_raw, hand_allowed, passes=2)
        cheek_z_mid = 1.60

    elif char_id == "baron":
        eye_box = cov_map & (np.abs(X) >= 0.048) & (np.abs(X) <= 0.205) & (Z >= 1.75) & (Z <= 1.885) & (Y < -0.23)
        eye_white = eye_box & (s_sat < 0.24) & (v_val > 0.54)
        dark_lash_pupil = eye_box & ((v_val < 0.22) | ((v_val < 0.34) & (s_sat < 0.48)))
        # Keep eyebrows right over eye sockets protected while allowing glabella/nose-bridge shadow (|X|<0.048) to delight!
        brow_prot = cov_map & (np.abs(X) >= 0.045) & (np.abs(X) <= 0.21) & (Z >= 1.86) & (Z <= 1.93) & (Y < -0.24) & (v_val < 0.38)
        protect_feat = eye_white | dark_lash_pupil | brow_prot

        # Exposed skin strictly inside visor-to-beard window (helmet only outside |X|>0.18 or Z>1.93)
        beard_prot = (Z <= 1.685) | ((Z <= 1.73) & (v_val < 0.52))
        helmet_prot = (Z >= 1.93) | ((np.abs(X) >= 0.18) & (s_sat < 0.22))
        face_head_3d = cov_map & (Z >= 1.68) & (Z <= 1.93) & (np.abs(X) <= 0.22) & (Y < -0.22)
        face_allowed = face_head_3d & not_blue_collar & (~protect_feat) & (~beard_prot) & (~helmet_prot) & (s_sat <= 0.88)
        face_skin_raw = face_allowed & (warm_skin_hue | (s_sat < 0.24)) & (v_val >= 0.22)
        face_skin_mask = _fill_skin_pinholes(face_skin_raw, face_allowed, passes=2)
        # Baron wears dark-brown armored gauntlets -> never paint hands flesh!
        hand_skin_mask = np.zeros_like(cov_map, dtype=bool)
        cheek_z_mid = 1.76

    elif char_id == "morris":
        eye_box = cov_map & (np.abs(X) >= 0.055) & (np.abs(X) <= 0.225) & (Z >= 1.735) & (Z <= 1.835) & (Y < -0.24)
        eye_white = eye_box & (s_sat < 0.22) & (v_val > 0.58)
        iris_prot = eye_box & (h_deg >= 175.0) & (h_deg <= 265.0) & (s_sat > 0.22)
        dark_lash_pupil = eye_box & ((v_val < 0.20) | ((v_val < 0.34) & (s_sat < 0.45)))
        # Silver eyebrows sit above eye_box (Z in [1.84, 1.93]) and silver mustache sits at Z in [1.56, 1.67]
        brow_silver = cov_map & (np.abs(X) >= 0.05) & (np.abs(X) <= 0.21) & (Z >= 1.84) & (Z <= 1.925) & (Y < -0.24) & (s_sat < 0.22)
        protect_feat = eye_white | iris_prot | dark_lash_pupil | brow_silver

        # Protect silver hair/sideburns/beard by neutral low saturation (S<0.24), NEVER chopping upper forehead (Z=1.945..2.14)!
        hair_beard_prot = (
            (Z >= 2.155)
            | ((Z >= 1.94) & (s_sat < 0.24))
            | ((np.abs(X) >= 0.205) & (Z >= 1.74) & (s_sat < 0.25))
            | ((Z <= 1.665) & (s_sat < 0.22))
            | (Y >= 0.02)
        )
        # Full cheeks/temples/ears/nose/upper-forehead up to hairline Z=2.15 (outer regions |X|>0.20 or Z>1.94 require warm skin hue S>=0.24)
        inner_skin_zone = (
            cov_map
            & (Z >= 1.61)
            & (Z <= 2.15)
            & (np.abs(X) <= 0.325)
            & (Y < -0.02)
            & (((np.abs(X) <= 0.20) & (Z <= 1.94)) | (s_sat >= 0.24))
        )
        lower_lip_skin = cov_map & (Z >= 1.56) & (Z < 1.61) & (np.abs(X) <= 0.14) & (Y < -0.24) & (s_sat >= 0.22)
        face_allowed = (inner_skin_zone | lower_lip_skin) & not_blue_collar & (~protect_feat) & (~hair_beard_prot) & (s_sat <= 0.92)
        face_skin_raw = face_allowed & (warm_skin_hue | ((np.abs(X) <= 0.20) & (Z <= 1.94) & (s_sat < 0.22))) & (v_val >= 0.14)
        face_skin_mask = _fill_skin_pinholes(face_skin_raw, face_allowed, passes=2)

        hand_3d = cov_map & (np.abs(X) >= 0.48) & (Z >= 0.64) & (Z <= 0.98)
        hand_allowed = hand_3d & not_blue_collar & (s_sat <= 0.72)
        hand_skin_raw = hand_allowed & (warm_skin_hue | (s_sat < 0.22)) & (v_val >= 0.24)
        hand_skin_mask = _fill_skin_pinholes(hand_skin_raw, hand_allowed, passes=2)
        cheek_z_mid = 1.69

    elif char_id == "kai":
        eye_box = cov_map & (np.abs(X) >= 0.05) & (np.abs(X) <= 0.24) & (Z >= 1.54) & (Z <= 1.74) & (Y < -0.22)
        mouth_box = cov_map & (np.abs(X) <= 0.10) & (Z >= 1.44) & (Z <= 1.54) & (Y < -0.26)
        eye_white = eye_box & (s_sat < 0.22) & (v_val > 0.60)
        iris_prot = eye_box & (h_deg >= 165.0) & (h_deg <= 265.0) & (s_sat > 0.20)
        dark_lash_pupil = eye_box & (v_val < 0.28)
        mouth_line = mouth_box & (v_val < 0.46)
        protect_feat = eye_white | iris_prot | dark_lash_pupil | mouth_line

        # Protect silver/ash-grey hair, fur-trimmed hood, and forehead brass goggles (low sat S < 0.23 or goggles Z >= 1.76)
        hood_goggles_hair_prot = (
            (Z >= 1.84)
            | ((Z >= 1.74) & ((s_sat < 0.23) | ((h_deg >= 25.0) & (h_deg <= 58.0) & (s_sat >= 0.44))))
            | ((np.abs(X) >= 0.205) & (Z >= 1.48) & (s_sat < 0.24))
            | (Y >= 0.02)
        )
        face_head_3d = cov_map & (Z >= 1.40) & (Z <= 1.86) & (np.abs(X) <= 0.23) & (Y < 0.02)
        neck_3d = cov_map & (Z >= 1.34) & (Z < 1.44) & (np.abs(X) <= 0.16) & (Y < 0.10)
        face_allowed = (face_head_3d | neck_3d) & not_blue_collar & (~protect_feat) & (~hood_goggles_hair_prot) & (s_sat <= 0.64)
        face_skin_raw = face_allowed & warm_skin_hue & (s_sat >= 0.12) & (s_sat <= 0.60) & (v_val >= 0.22)
        face_skin_mask = _fill_skin_pinholes(face_skin_raw, face_allowed, passes=2)

        hand_3d = cov_map & (np.abs(X) >= 0.42) & (Z >= 0.58) & (Z <= 0.94)
        hand_allowed = hand_3d & not_blue_collar & (s_sat <= 0.60)
        hand_skin_raw = hand_allowed & warm_skin_hue & (s_sat >= 0.15) & (v_val >= 0.24)
        hand_skin_mask = _fill_skin_pinholes(hand_skin_raw, hand_allowed, passes=2)
        cheek_z_mid = 1.56

    else:  # mia
        eye_box = cov_map & (np.abs(X) >= 0.065) & (np.abs(X) <= 0.22) & (Z >= 1.68) & (Z <= 1.85) & (Y < -0.24)
        mouth_box = cov_map & (np.abs(X) <= 0.10) & (Z >= 1.52) & (Z <= 1.62) & (Y < -0.28)
        eye_white = eye_box & (s_sat < 0.22) & (v_val > 0.60)
        # Mia's amber/brown irises have S > 0.54 and V < 0.64 (lid skin is S <= 0.46, V >= 0.66!)
        iris_prot = eye_box & (s_sat >= 0.52) & (v_val <= 0.64)
        dark_lash_pupil = eye_box & (v_val < 0.30)
        mouth_line = mouth_box & (v_val < 0.48)
        protect_feat = eye_white | iris_prot | dark_lash_pupil | mouth_line

        # Protect Mia's reddish-brown bangs & buns (S >= 0.49 or H <= 17.5 or V < 0.55 above Z=1.79)
        hair_prot = (
            (s_sat >= 0.49)
            | (h_deg <= 17.5)
            | ((Z >= 1.80) & (v_val < 0.56))
            | (Z >= 1.92)
            | ((np.abs(X) >= 0.21) & (Z >= 1.50))
            | (Y >= 0.04)
        )
        face_head_3d = cov_map & (Z >= 1.44) & (Z <= 1.92) & (np.abs(X) <= 0.23) & (Y < 0.04)
        neck_3d = cov_map & (Z >= 1.37) & (Z < 1.46) & (np.abs(X) <= 0.15) & (Y < 0.10)
        face_allowed = (face_head_3d | neck_3d) & not_blue_collar & (~protect_feat) & (~hair_prot)
        face_skin_raw = face_allowed & warm_skin_hue & (s_sat >= 0.14) & (s_sat <= 0.48) & (v_val >= 0.30)
        face_skin_mask = _fill_skin_pinholes(face_skin_raw, face_allowed, passes=2)

        # Mia wears short blue puff sleeves -> forearms & hands (|X| >= 0.38, Z in [0.72, 1.15]) are bare skin!
        hand_3d = cov_map & (np.abs(X) >= 0.38) & (Z >= 0.72) & (Z <= 1.15)
        hand_allowed = hand_3d & not_blue_collar & (s_sat <= 0.54)
        hand_skin_raw = hand_allowed & warm_skin_hue & (s_sat >= 0.16) & (v_val >= 0.26)
        hand_skin_mask = _fill_skin_pinholes(hand_skin_raw, hand_allowed, passes=2)
        cheek_z_mid = 1.64

    skin_mask = face_skin_mask | hand_skin_mask

    # Domain-Masked Normalized Gaussian Local Illumination Estimation
    m_float = skin_mask.astype(np.float32)
    i_blur = gaussian_blur_2d_separable(srgb_orig * m_float[..., None], sigma=sigma_skin)
    m_blur = gaussian_blur_2d_separable(m_float, sigma=sigma_skin)
    l_local = i_blur / np.maximum(m_blur[..., None], 1e-4)

    ratio = srgb_orig / np.maximum(l_local, 0.06)
    ratio_clamped = np.clip(ratio, 0.88, 1.06)
    detail = 1.0 + 0.50 * (ratio_clamped - 1.0)
    skin_mapped = SKIN_BASE[None, None, :] * detail

    cheek_d2 = (
        ((np.abs(X) - 0.142) / 0.072) ** 2
        + ((Z - cheek_z_mid) / 0.052) ** 2
        + (np.maximum(0.0, Y + 0.24) / 0.10) ** 2
    )
    cheek_w = np.where((Z >= cheek_z_mid - 0.10) & (Y < -0.20), 0.34 * np.exp(-0.5 * cheek_d2), 0.0)
    ear_w = np.where((np.abs(X) >= 0.24) & (Z >= cheek_z_mid - 0.08) & (Z <= cheek_z_mid + 0.20), 0.20, 0.0)
    hand_w = np.where(hand_skin_mask, 0.14, 0.0)
    warm_w = np.clip(np.maximum(cheek_w, np.maximum(ear_w, hand_w)), 0.0, 0.40)

    skin_blushed = skin_mapped * (1.0 - warm_w[..., None]) + SKIN_WARM[None, None, :] * warm_w[..., None]
    skin_target = np.clip(np.maximum(skin_blushed, SKIN_MIN[None, None, :]), 0.0, 1.0)

    skin_interior = _interior_erode(skin_mask, cov_map, pixels=2)
    m_cov_blur = gaussian_blur_2d_separable(m_float, sigma=1.05)
    cov_blur = gaussian_blur_2d_separable(cov_map.astype(np.float32), sigma=1.05)
    m_feather = m_cov_blur / np.maximum(cov_blur, 1e-4)
    skin_alpha = np.where(skin_interior, 1.0, np.clip(m_feather, 0.0, 1.0))
    skin_alpha = np.where(cov_map & (~protect_feat), skin_alpha, 0.0)

    # Hue-preserving dead-black crease lift across hair, armor, coat, dress, boots
    other_mask = cov_map & (~skin_mask) & (~protect_feat)
    out_srgb = srgb_orig.copy()
    if np.any(other_mask):
        v_safe = np.maximum(v_val, 1e-4)
        v_lifted = np.where(
            v_val < 0.14,
            0.16 + v_val * 0.72,
            np.where(v_val < 0.42, v_val + (0.42 - v_val) * 0.28, v_val),
        )
        scale_other = np.clip(v_lifted / v_safe, 1.0, 2.6)
        other_rgb = np.clip(srgb_orig * scale_other[..., None], 0.0, 1.0)
        out_srgb[other_mask] = other_rgb[other_mask]

    out_srgb = out_srgb * (1.0 - skin_alpha[..., None]) + skin_target * skin_alpha[..., None]
    out_srgb[protect_feat] = srgb_orig[protect_feat]
    out_srgb = dilate_uv_islands(out_srgb, cov_map, passes=16)

    front_face_skin = face_skin_mask & (Y < -0.18)
    before_face_rgb = (srgb_orig[front_face_skin] * 255.0) if np.any(front_face_skin) else np.zeros((1, 3))
    after_face_rgb = (out_srgb[front_face_skin] * 255.0) if np.any(front_face_skin) else np.zeros((1, 3))
    after_hand_rgb = (out_srgb[hand_skin_mask] * 255.0) if np.any(hand_skin_mask) else np.zeros((1, 3))
    protect_diff = float(np.max(np.abs(out_srgb[protect_feat] - srgb_orig[protect_feat]))) if np.any(protect_feat) else 0.0

    stats = {
        "mode": "human_skin",
        "target_tone_hex": SKIN_BASE_HEX,
        "uv_covered_pixels": int(cov_map.sum()),
        "uv_coverage_pct": round(100.0 * float(cov_map.mean()), 2),
        "sigma_skin_px": sigma_skin,
        "feather_px": 3.0,
        "uv_dilation_px": 16,
        "mask_counts": {
            "face_neck_skin_px": int(face_skin_mask.sum()),
            "hand_skin_px": int(hand_skin_mask.sum()),
            "protected_total_px": int(protect_feat.sum()),
            "other_hair_cloth_armor_px": int(other_mask.sum()),
        },
        "protected_features_max_delta": round(protect_diff, 6),
        "face_skin_before_srgb_mean": [round(float(x), 1) for x in before_face_rgb.mean(axis=0)],
        "face_skin_before_srgb_p10": [round(float(x), 1) for x in np.percentile(before_face_rgb, 10, axis=0)],
        "face_skin_after_srgb_mean": [round(float(x), 1) for x in after_face_rgb.mean(axis=0)],
        "face_skin_after_srgb_median": [round(float(x), 1) for x in np.median(after_face_rgb, axis=0)],
        "face_skin_after_srgb_p05": [round(float(x), 1) for x in np.percentile(after_face_rgb, 5, axis=0)],
        "hand_skin_after_srgb_mean": [round(float(x), 1) for x in after_hand_rgb.mean(axis=0)] if np.any(hand_skin_mask) else [],
    }
    return out_srgb, stats


def _save_srgb_png(srgb: np.ndarray, png_path: str) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(png_path)), exist_ok=True)
    h, w, _ = srgb.shape
    im = bpy.data.images.new("_tmp_export_2k", width=w, height=h)
    im.colorspace_settings.name = "sRGB"
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(srgb, 0.0, 1.0)
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = png_path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


def _mount_custom_kaykit_weapon(
    ai_arm: bpy.types.Object,
    wspec: Dict[str, Any],
) -> bpy.types.Object:
    """Mount custom prologue weapons (crossbow on handslot.r, back_quiver on chest)."""
    import math
    import bmesh
    from mathutils import Euler, Matrix, Quaternion

    glb_path = wspec["glb"]
    bone_name = wspec.get("bone", "handslot.r")
    name = wspec.get("name", "Weapon")
    scale = float(wspec.get("scale", 0.80))
    kind = wspec.get("kind", "crossbow")
    pitch_deg = float(wspec.get("pitch_deg", 0.0))

    imported = r3._import_glb_clean(glb_path)
    meshes = [o for o in imported if o.type == "MESH"]
    for nm in imported:
        if nm.type != "MESH":
            bpy.data.objects.remove(nm, do_unlink=True)
    if not meshes:
        raise RuntimeError(f"No mesh in custom weapon GLB: {glb_path}")

    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.parent = None
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    w_obj = bpy.context.view_layer.objects.active
    w_obj.name = name

    for mat in w_obj.data.materials:
        nt = getattr(mat, "node_tree", None) if mat else None
        if nt:
            for node in nt.nodes:
                if node.type == "BSDF_PRINCIPLED":
                    node.inputs["Metallic"].default_value = 0.0
                    node.inputs["Roughness"].default_value = 0.90
                    if "Specular IOR Level" in node.inputs:
                        node.inputs["Specular IOR Level"].default_value = 0.12
                elif node.type == "TEX_IMAGE" and node.image is not None:
                    node.image.pack()

    if abs(scale - 1.0) > 1e-4:
        bm_s = bmesh.new()
        bm_s.from_mesh(w_obj.data)
        for v in bm_s.verts:
            v.co *= scale
        bm_s.normal_update()
        bm_s.to_mesh(w_obj.data)
        bm_s.free()
        w_obj.data.update()

    w_obj.parent = ai_arm
    w_obj.parent_type = "BONE"
    w_obj.parent_bone = bone_name
    w_obj.matrix_parent_inverse = Matrix.Identity(4)
    w_obj.rotation_mode = "QUATERNION"
    w_obj.scale = (1.0, 1.0, 1.0)

    if kind == "back_quiver":
        # chest bone axes: bone_X=world +X, bone_Y=world +Z (up), bone_Z=world -Y (front)
        # Map quiver +Z (fletchings) -> +bone_Y (up), +Y -> +bone_Z, +X -> -bone_X (det=+1); tilt around bone_Z
        base_m = Matrix(((-1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0)))
        tilt_m = Euler((0.0, 0.0, math.radians(pitch_deg)), "XYZ").to_matrix()
        w_obj.rotation_quaternion = (tilt_m @ base_m).to_quaternion()
        off = wspec.get("offset", [0.06, -0.16, -0.27])
        w_obj.location = (float(off[0]), float(off[1]), float(off[2]))
    else:  # crossbow on handslot.r: bone_X=world -Z (down), bone_Y=world -Y (forward), bone_Z=world -X (right)
        # Map crossbow -local_Y (muzzle) -> +bone_Y (forward), +local_Z (top) -> -bone_X (up), +local_X -> -bone_Z (det=+1)
        base_m = Matrix(((0.0, 0.0, -1.0), (0.0, -1.0, 0.0), (-1.0, 0.0, 0.0)))
        tilt_m = Euler((0.0, 0.0, math.radians(pitch_deg)), "XYZ").to_matrix()
        w_obj.rotation_quaternion = (tilt_m @ base_m).to_quaternion()
        off = wspec.get("offset", [0.02, -0.08, 0.04])
        w_obj.location = (float(off[0]), float(off[1]), float(off[2]))

    return w_obj


def process_part2_character(
    char_id: str,
    input_override: str = "",
    out_override: str = "",
    yaw_arg: str = "auto",
    sigma: float = 36.0,
    save_tex: str = "",
) -> Dict[str, Any]:
    """Run Round 4 Part 2 delighting + KayKit 41-bone rigging + weapon mounting for one humanoid."""
    prof = CHAR_PROFILES[char_id]
    t0 = time.time()
    in_abs = os.path.abspath(input_override or prof["raw_glb"])
    out_abs = os.path.abspath(out_override or prof["out_glb"])
    if not os.path.exists(in_abs):
        raise FileNotFoundError(f"Input raw GLB missing for {char_id}: {in_abs}")

    knight_glb = r3._first_existing(r3.KAYKIT_KNIGHT_CANDIDATES)
    if not knight_glb:
        raise RuntimeError("Knight.glb not found!")

    height_m = float(prof["height_m"])
    cap_name = "".join(w.capitalize() for w in char_id.split("_"))
    img_name = f"{cap_name}_AI_Albedo_Native"
    body_obj, tex_info = r3._prepare_raw_body_mesh(
        in_abs,
        obj_name=f"{cap_name}_AI",
        mesh_name=f"{cap_name}_AI_Mesh",
        img_name=img_name,
    )
    main_img = bpy.data.images.get(img_name)
    if main_img is None:
        raise RuntimeError(f"Missing {img_name} image")

    w, h = int(main_img.size[0]), int(main_img.size[1])
    if w != 2048 or h != 2048:
        raise RuntimeError(f"Expected 2048x2048 native texture for {char_id}, got {w}x{h}")

    if str(yaw_arg).lower() == "auto" and prof.get("yaw_deg") is not None:
        yaw_deg = float(prof["yaw_deg"])
        orient_diag = {"chosen_yaw_deg": yaw_deg, "profile_override": True}
    elif str(yaw_arg).lower() == "auto":
        yaw_deg, orient_diag = r3._detect_front_yaw_deg(body_obj)
    else:
        yaw_deg = float(yaw_arg)
        orient_diag = {"chosen_yaw_deg": yaw_deg, "manual_override": True}

    r3._orient_ground_and_scale(
        body_obj,
        yaw_deg=yaw_deg,
        target_height=height_m,
        center_y_by_body=bool(prof.get("center_y_by_body", False)),
    )

    weapon_specs = prof["weapons"]
    weapon_tris = 0
    for wspec in weapon_specs:
        wp = wspec.get("glb", "")
        if wp and os.path.exists(wp):
            tmp_objs = r3._import_glb_clean(wp)
            weapon_tris += sum(max(0, len(p.vertices) - 2) for o in tmp_objs if o.type == "MESH" for p in o.data.polygons)
            for o in tmp_objs:
                bpy.data.objects.remove(o, do_unlink=True)

    raw_body_tris, final_body_tris = r3._enforce_triangle_budget(body_obj, sword_tris=weapon_tris)

    t_ras = time.time()
    cov_map, pos_map, nrm_map = rasterize_uv_to_3d(body_obj, w, h)
    ras_sec = round(time.time() - t_ras, 2)

    px = np.array(main_img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    srgb_orig = np.clip(px[..., :3], 0.0, 1.0)

    t_dl = time.time()
    out_srgb, delight_stats = delight_and_calibrate_character(
        srgb_orig, cov_map, pos_map, nrm_map, char_id=char_id, height_m=height_m, sigma_skin=sigma
    )
    delight_sec = round(time.time() - t_dl, 2)

    if save_tex:
        _save_srgb_png(out_srgb, save_tex)

    px_out = np.ones((h, w, 4), dtype=np.float32)
    px_out[..., :3] = np.clip(out_srgb, 0.0, 1.0)
    main_img.colorspace_settings.name = "sRGB"
    main_img.pixels.foreach_set(px_out.ravel())
    main_img.pack()

    tex_info["shadow_lifted"] = False
    tex_info["round4_retinex_delighted"] = True
    tex_info["rasterize_sec"] = ras_sec
    tex_info["delight_sec"] = delight_sec

    r3._configure_clean_material(body_obj, main_img, mat_name=f"{cap_name}_AI_Mat")

    neck_ov = prof.get("neck_override_norm")
    if neck_ov is not None:
        neck_ov = float(neck_ov) * (height_m / r3.TARGET_HEIGHT_M)

    std_weapon_specs = [w for w in weapon_specs if w.get("kind") not in ("crossbow", "back_quiver")]
    custom_weapon_specs = [w for w in weapon_specs if w.get("kind") in ("crossbow", "back_quiver")]

    ai_arm, weapon_objs, rig_metrics = r3.rig_and_animate_humanoid(
        body_obj,
        knight_glb=knight_glb,
        weapon_specs=std_weapon_specs,
        neck_override=neck_ov,
        knight_sword_fallback_enable=False,
    )
    for cw in custom_weapon_specs:
        wp = cw.get("glb", "")
        if wp and os.path.exists(wp):
            weapon_objs.append(_mount_custom_kaykit_weapon(ai_arm, cw))

    body_obj.data.validate(verbose=False)
    for w_obj in weapon_objs:
        w_obj.data.validate(verbose=False)

    os.makedirs(os.path.dirname(out_abs), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    for w_obj in weapon_objs:
        w_obj.select_set(True)
    ai_arm.select_set(True)
    bpy.context.view_layer.objects.active = ai_arm

    bpy.ops.export_scene.gltf(
        filepath=out_abs,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="NONE",
        export_extras=False,
        export_skins=True,
        export_def_bones=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_anim_slide_to_zero=True,
        export_optimize_animation_size=True,
        export_rest_position_armature=True,
    )

    elapsed = round(time.time() - t0, 2)
    glb_audit = r3.audit_exported_glb(out_abs)
    passed = (
        glb_audit["within_tri_budget_15k_20k"]
        and glb_audit["bones"] == 41
        and len(glb_audit["missing_required_anims"]) == 0
        and len(glb_audit["external_uris"]) == 0
        and glb_audit["has_2048x2048_embedded"]
        and not rig_metrics["exploded"]
        and rig_metrics["weight_stats"]["zero_weight_verts"] == 0
        and abs(glb_audit["body_min_y_godot_m"]) < 1e-3
    )

    return {
        "char_id": char_id,
        "category": prof["category"],
        "passed": passed,
        "height_m": height_m,
        "town_scale_074_height_m": round(height_m * 0.74, 4),
        "raw_input_glb": os.path.relpath(in_abs, PROJECT_ROOT).replace("\\", "/"),
        "output_glb": os.path.relpath(out_abs, PROJECT_ROOT).replace("\\", "/"),
        "shadow_lift_cli_arg": 0.0,
        "blender_2d_projection_used": False,
        "elapsed_sec": elapsed,
        "weapons_mounted": [{"name": w["name"], "bone": w["bone"], "scale": w["scale"], "kind": w["kind"]} for w in weapon_specs],
        "orientation_diagnostics": orient_diag,
        "texture_info": tex_info,
        "delight_stats": delight_stats,
        "raw_body_tris": raw_body_tris,
        "final_body_tris": final_body_tris,
        "weapon_tris": weapon_tris,
        "total_tris": final_body_tris + weapon_tris,
        "rig_metrics": rig_metrics,
        "glb_audit": glb_audit,
    }


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Round 4 AI Humanoid 3D-guided Retinex de-lighting, skin calibration & KayKit 41-bone rigging.")
    parser.add_argument("--char", default="aren", help="aren | lina | baron | morris | mia | skeleton_warrior | skeleton_mage | heroes | all | comma-separated")
    parser.add_argument("--input", default="", help="Optional input raw GLB path (for single character)")
    parser.add_argument("--out", default="", help="Optional output rigged GLB path (for single character)")
    parser.add_argument("--yaw", default="auto", help="Yaw in deg or 'auto'")
    parser.add_argument("--sword-scale", type=float, default=0.82, help="Scale multiplier for KayKit 1H_Sword (Aren)")
    parser.add_argument("--sigma", type=float, default=36.0, help="Skin Retinex Gaussian sigma in px (32-42)")
    parser.add_argument("--save-tex", default="", help="Optional path to save processed 2048x2048 PNG")
    parser.add_argument("--report", default="", help="JSON report output path")
    args = parser.parse_args(argv)

    char_arg = args.char.lower().strip()
    if char_arg in ("all", "heroes") or ("," in char_arg):
        t_batch = time.time()
        if char_arg == "all":
            targets = ["lina", "baron", "morris", "mia", "skeleton_warrior", "skeleton_mage"]
        elif char_arg == "heroes":
            targets = ["lina", "baron", "morris", "mia"]
        else:
            targets = [c.strip() for c in char_arg.split(",") if c.strip()]
        report_path = os.path.abspath(args.report or os.path.join(PROJECT_ROOT, "docs", "metrics_r4_part2_humanoid_rig.json"))
        results: Dict[str, Any] = {}
        if "," in char_arg and os.path.exists(report_path):
            try:
                with open(report_path, "r", encoding="utf-8") as fr:
                    prev_doc = json.load(fr)
                for k, v in prev_doc.get("characters", {}).items():
                    if k in ("lina", "baron", "morris", "mia", "skeleton_warrior", "skeleton_mage"):
                        results[k] = v
            except Exception:
                pass
        for cid in targets:
            res = process_part2_character(cid, yaw_arg=args.yaw, sigma=float(args.sigma))
            results[cid] = res
            ds = res["delight_stats"]
            print(
                f"[R4_P2_RIG] {cid:17s} | {'PASS' if res['passed'] else 'FAIL'} | "
                f"tris={res['total_tris']} | bones={res['glb_audit']['bones']} | anims={len(res['glb_audit']['animations'])} | "
                f"face_before={ds['face_skin_before_srgb_mean']} -> face_after={ds['face_skin_after_srgb_mean']} | "
                f"bbox_ratio={res['rig_metrics']['max_anim_bbox_ratio']} | zero_w={res['rig_metrics']['weight_stats']['zero_weight_verts']} | "
                f"t={res['elapsed_sec']}s"
            )
        all_passed = all(r["passed"] for r in results.values())
        os.makedirs(os.path.dirname(report_path), exist_ok=True)
        slime_out = os.path.join(PROJECT_ROOT, "godot_project", "assets", "monsters_v3", "v3_slime_ai.glb")
        pending_v2 = [m for m in ("skeleton_warrior", "skeleton_mage") if m not in results]
        if not os.path.exists(slime_out):
            pending_v2.append("slime")
        summary = {
            "module": "rig-delight-r4",
            "section": "Round 4 Part 2: Humanoid Characters & Skeletons Delighting + 41-Bone KayKit Rigging",
            "passed": all_passed,
            "batch_elapsed_sec": round(time.time() - t_batch, 2),
            "shadow_lift_cli_arg": 0.0,
            "blender_2d_projection_used": False,
            "pending_colab_v2_refresh": pending_v2,
            "skin_palette_srgb": {
                "SKIN_BASE": {"hex": SKIN_BASE_HEX, "srgb": [246, 213, 188]},
                "SKIN_WARM": {"hex": SKIN_WARM_HEX, "srgb": [236, 192, 163]},
                "SKIN_MIN": {"hex": SKIN_MIN_HEX, "srgb": [223, 177, 147]},
            },
            "skeleton_bone_palette_srgb": {
                "BONE_BASE": {"hex": BONE_BASE_HEX, "srgb": [239, 233, 218]},
                "BONE_MIN": {"hex": BONE_MIN_HEX, "srgb": [207, 198, 178]},
            },
            "characters": results,
        }
        with open(report_path, "w", encoding="utf-8") as fw:
            json.dump(summary, fw, ensure_ascii=False, indent=2)
        print(f"[R4_P2_RIG] BATCH {'PASS' if all_passed else 'FAIL'} -> {report_path}")
        return 0 if all_passed else 1

    if char_arg in CHAR_PROFILES:
        res = process_part2_character(
            char_arg,
            input_override=args.input,
            out_override=args.out,
            yaw_arg=args.yaw,
            sigma=float(args.sigma),
            save_tex=args.save_tex,
        )
        if args.report and args.report.lower() != "none":
            os.makedirs(os.path.dirname(os.path.abspath(args.report)), exist_ok=True)
            with open(args.report, "w", encoding="utf-8") as fw:
                json.dump(res, fw, ensure_ascii=False, indent=2)
        ds = res["delight_stats"]
        print(
            f"[R4_P2_RIG] {char_arg} | {'PASS' if res['passed'] else 'FAIL'} | "
            f"tris={res['total_tris']} | bones={res['glb_audit']['bones']} | anims={len(res['glb_audit']['animations'])} | "
            f"face_before={ds['face_skin_before_srgb_mean']} -> face_after={ds['face_skin_after_srgb_mean']}"
        )
        return 0 if res["passed"] else 1

    # Default legacy Aren Part 1 path (100% preserved)
    t0 = time.time()
    in_abs = os.path.abspath(args.input or RAW_AREN_DEFAULT)
    out_abs = os.path.abspath(args.out or OUT_GLB_DEFAULT)
    report_abs = args.report or REPORT_DEFAULT
    if not os.path.exists(in_abs):
        print(f"[R4_DELIGHT] ERROR: Input raw GLB missing: {in_abs}")
        return 2
    if os.path.basename(in_abs).lower() == "v3_aren_ai.glb" or in_abs == out_abs:
        print(f"[R4_DELIGHT] ERROR: Refusing to use modified v3_aren_ai.glb as input ({in_abs})! Must use raw GLB.")
        return 3

    knight_glb = r3._first_existing(r3.KAYKIT_KNIGHT_CANDIDATES)
    if not knight_glb:
        raise RuntimeError("Knight.glb not found!")
    sword_glb = r3._first_existing(r3.KAYKIT_SWORD_CANDIDATES)

    # 1. Load raw GLB and orient to 2.357m (-Y front, min_z = 0.0)
    body_obj, tex_info = r3._prepare_raw_body_mesh(in_abs)
    main_img = bpy.data.images.get("Aren_AI_Albedo_Native")
    if main_img is None:
        raise RuntimeError("Missing Aren_AI_Albedo_Native image")

    w, h = int(main_img.size[0]), int(main_img.size[1])
    if w != 2048 or h != 2048:
        raise RuntimeError(f"Expected 2048x2048 native texture, got {w}x{h}")

    if str(args.yaw).lower() == "auto":
        yaw_deg, orient_diag = r3._detect_front_yaw_deg(body_obj)
    else:
        yaw_deg = float(args.yaw)
        orient_diag = {"chosen_yaw_deg": yaw_deg, "manual_override": True}

    r3._orient_ground_and_scale(body_obj, yaw_deg=yaw_deg, target_height=r3.TARGET_HEIGHT_M)

    # 2. Check sword tris and enforce mesh budget (17,200 body + 300 sword = 17,500 tris)
    sword_tris = r3.SWORD_TRIS_ESTIMATE
    if sword_glb and os.path.exists(sword_glb):
        tmp_objs = r3._import_glb_clean(sword_glb)
        sword_tris = sum(max(0, len(p.vertices) - 2) for o in tmp_objs if o.type == "MESH" for p in o.data.polygons)
        for o in tmp_objs:
            bpy.data.objects.remove(o, do_unlink=True)

    raw_body_tris, final_body_tris = r3._enforce_triangle_budget(body_obj, sword_tris=sword_tris)

    # 3. Rasterize UV -> 3D coordinates & normals, then run 3D-guided Retinex & skin calibration
    t_ras = time.time()
    cov_map, pos_map, nrm_map = rasterize_uv_to_3d(body_obj, w, h)
    ras_sec = round(time.time() - t_ras, 2)

    px = np.array(main_img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    srgb_orig = np.clip(px[..., :3], 0.0, 1.0)

    t_dl = time.time()
    out_srgb, delight_stats = delight_and_calibrate_albedo(
        srgb_orig, cov_map, pos_map, nrm_map, sigma_skin=float(args.sigma)
    )
    delight_sec = round(time.time() - t_dl, 2)

    if args.save_tex:
        _save_srgb_png(out_srgb, args.save_tex)

    # Write calibrated sRGB pixels back into Blender sRGB image (verified 1:1 PNG export roundtrip)
    px_out = np.ones((h, w, 4), dtype=np.float32)
    px_out[..., :3] = np.clip(out_srgb, 0.0, 1.0)
    main_img.colorspace_settings.name = "sRGB"
    main_img.pixels.foreach_set(px_out.ravel())
    main_img.pack()

    tex_info["shadow_lifted"] = False
    tex_info["round4_retinex_delighted"] = True
    tex_info["rasterize_sec"] = ras_sec
    tex_info["delight_sec"] = delight_sec

    r3._configure_clean_material(body_obj, main_img)

    # 4. Rig & animate using exact Round 3 KayKit 41-bone Rig_Medium + 1H_Sword + 14 tracks
    ai_arm, sword_obj, rig_metrics = r3.rig_and_animate_aren(
        body_obj,
        knight_glb=knight_glb,
        sword_glb=sword_glb,
        sword_scale=args.sword_scale,
        neck_override=None,
    )

    body_obj.data.validate(verbose=False)
    sword_obj.data.validate(verbose=False)

    os.makedirs(os.path.dirname(out_abs), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    sword_obj.select_set(True)
    ai_arm.select_set(True)
    bpy.context.view_layer.objects.active = ai_arm

    bpy.ops.export_scene.gltf(
        filepath=out_abs,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="NONE",
        export_extras=False,
        export_skins=True,
        export_def_bones=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_anim_slide_to_zero=True,
        export_optimize_animation_size=True,
        export_rest_position_armature=True,
    )

    elapsed = round(time.time() - t0, 2)
    glb_audit = r3.audit_exported_glb(out_abs)

    passed = (
        glb_audit["within_tri_budget_15k_20k"]
        and glb_audit["bones"] == 41
        and len(glb_audit["missing_required_anims"]) == 0
        and len(glb_audit["external_uris"]) == 0
        and glb_audit["has_2048x2048_embedded"]
        and not rig_metrics["exploded"]
        and rig_metrics["weight_stats"]["zero_weight_verts"] == 0
        and abs(glb_audit["body_min_y_godot_m"]) < 1e-3
    )

    summary = {
        "module": "char-spec-r4",
        "section": "Round 4 Part 1: Character Style Spec & 3D-Guided Retinex Skin Calibration",
        "passed": passed,
        "style_spec": {
            "head_to_body_ratio": "~3.0",
            "rig_space_height_m": r3.TARGET_HEIGHT_M,
            "town_scale": 0.74,
            "town_height_m": round(r3.TARGET_HEIGHT_M * 0.74, 3),
            "tri_budget": [r3.TRI_MIN_TOTAL, r3.TRI_MAX_TOTAL],
            "native_texture_size": [2048, 2048],
            "rig_skeleton": "KayKit Rig_Medium (41 bones, 14 animation tracks / 7 clips + aliases)",
            "palette_srgb": {
                "SKIN_BASE": {"hex": SKIN_BASE_HEX, "srgb": [246, 213, 188]},
                "SKIN_WARM": {"hex": SKIN_WARM_HEX, "srgb": [236, 192, 163]},
                "SKIN_MIN": {"hex": SKIN_MIN_HEX, "srgb": [223, 177, 147]},
                "HAIR_CHESTNUT": {"hex": HAIR_CHESTNUT_HEX, "srgb": [180, 98, 48]},
                "ARMOR_SILVER": {"hex": ARMOR_SILVER_HEX, "srgb": [234, 238, 242]},
            },
        },
        "pipeline": {
            "script": "tools/blender/round4_chars/delight_and_skin_fix.py",
            "raw_input_glb": os.path.relpath(in_abs, PROJECT_ROOT).replace("\\", "/"),
            "output_glb": os.path.relpath(out_abs, PROJECT_ROOT).replace("\\", "/"),
            "shadow_lift_cli_arg": 0.0,
            "blender_2d_projection_used": False,
            "elapsed_sec": elapsed,
            "orientation_diagnostics": orient_diag,
            "texture_info": tex_info,
            "delight_stats": delight_stats,
            "raw_body_tris": raw_body_tris,
            "final_body_tris": final_body_tris,
            "sword_tris": sword_tris,
            "total_tris": final_body_tris + sword_tris,
            "rig_metrics": rig_metrics,
            "glb_audit": glb_audit,
        },
    }

    if report_abs and report_abs.lower() != "none":
        os.makedirs(os.path.dirname(os.path.abspath(report_abs)), exist_ok=True)
        with open(report_abs, "w", encoding="utf-8") as fw:
            json.dump(summary, fw, ensure_ascii=False, indent=2)

    print(
        f"[R4_DELIGHT] {'PASS' if passed else 'FAIL'} | tris={glb_audit['total_tris']} | "
        f"bones={glb_audit['bones']} | anims={len(glb_audit['animations'])} | "
        f"face_before={delight_stats['face_skin_before_srgb_mean']} -> "
        f"face_after={delight_stats['face_skin_after_srgb_mean']} | "
        f"neck_after={delight_stats['neck_skin_after_srgb_mean']} | "
        f"hand_after={delight_stats['hand_skin_after_srgb_mean']} | time={elapsed}s"
    )
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
