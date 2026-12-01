#!/usr/bin/env python3
"""Generate crisp, sunlit HD-2D pixel-art foliage & bark PBR textures (256x256) for Round 28 3D trees.

Outputs into godot_project/assets/round28_expanded_city/textures/foliage/:
  - r28_oak_leaves.png (+ _normal.png, _rough.png)
  - r28_pine_needles.png (+ _normal.png, _rough.png)
  - r28_cypress_leaves.png (+ _normal.png, _rough.png)
  - r28_shrub_blossoms.png (+ _normal.png, _rough.png)
  - r28_tree_bark.png (+ _normal.png, _rough.png)

Optional:
  --preview <path.png>  Save a 5-column visual contact sheet (albedo/checker + normal + rough).
"""

from __future__ import annotations

import argparse
import json
import math
import os
import pathlib
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image

SCRIPT_DIR = pathlib.Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent.parent
OUT_DIR = REPO_ROOT / "godot_project" / "assets" / "round28_expanded_city" / "textures" / "foliage"

GRID = 128   # Crisp pixel-art painting resolution (2x2 pixel blocks at 256x256)
SIZE = 256   # Final exported texture resolution


def _hex(h: str) -> np.ndarray:
    s = h.lstrip("#")
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)], dtype=np.float32) / 255.0


def _lerp3(a: np.ndarray, b: np.ndarray, t: float) -> np.ndarray:
    return a * (1.0 - t) + b * t


def _clamp(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def _luma(rgb: np.ndarray) -> np.ndarray:
    return 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]


def _periodic_noise(grid: int, seed: int, size: int = GRID) -> np.ndarray:
    rng = np.random.default_rng(seed)
    base = rng.random((grid, grid), dtype=np.float32)
    coords = np.arange(size, dtype=np.float32) * (grid / float(size))
    x0 = np.floor(coords).astype(np.int32) % grid
    x1 = (x0 + 1) % grid
    fx = coords - np.floor(coords)
    sx = fx * fx * (3.0 - 2.0 * fx)
    v00 = base[x0[:, None], x0[None, :]]
    v10 = base[x0[:, None], x1[None, :]]
    v01 = base[x1[:, None], x0[None, :]]
    v11 = base[x1[:, None], x1[None, :]]
    top = v00 * (1.0 - sx[None, :]) + v10 * sx[None, :]
    bot = v01 * (1.0 - sx[None, :]) + v11 * sx[None, :]
    return (top * (1.0 - sx[:, None]) + bot * sx[:, None]).astype(np.float32)


def _dilate_transparent_rgb(rgb: np.ndarray, alpha: np.ndarray, passes: int = 16) -> np.ndarray:
    """Voronoi-like RGB bleed into alpha==0 pixels so mipmaps never pull dark fringes."""
    out = rgb.copy()
    filled = alpha > 0.5
    h, w = alpha.shape
    for _ in range(passes):
        if np.all(filled):
            break
        cur_filled = filled.copy()
        cur_rgb = out.copy()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            sy0 = max(0, -dy)
            sy1 = min(h, h - dy)
            sx0 = max(0, -dx)
            sx1 = min(w, w - dx)
            dy0 = max(0, dy)
            dy1 = min(h, h + dy)
            dx0 = max(0, dx)
            dx1 = min(w, w + dx)

            src_f = cur_filled[sy0:sy1, sx0:sx1]
            dst_f = filled[dy0:dy1, dx0:dx1]
            take = (~dst_f) & src_f
            if np.any(take):
                out[dy0:dy1, dx0:dx1][take] = cur_rgb[sy0:sy1, sx0:sx1][take]
                filled[dy0:dy1, dx0:dx1] |= take
    return out


def _sobel_normal(height: np.ndarray, strength: float, periodic: bool = False) -> np.ndarray:
    h = np.clip(height.astype(np.float32), 0.0, 1.0)
    if periodic:
        tl = np.roll(np.roll(h, 1, axis=0), 1, axis=1)
        tc = np.roll(h, 1, axis=0)
        tr = np.roll(np.roll(h, 1, axis=0), -1, axis=1)
        ml = np.roll(h, 1, axis=1)
        mr = np.roll(h, -1, axis=1)
        bl = np.roll(np.roll(h, -1, axis=0), 1, axis=1)
        bc = np.roll(h, -1, axis=0)
        br = np.roll(np.roll(h, -1, axis=0), -1, axis=1)
    else:
        p = np.pad(h, 1, mode="edge")
        tl, tc, tr = p[:-2, :-2], p[:-2, 1:-1], p[:-2, 2:]
        ml, mr = p[1:-1, :-2], p[1:-1, 2:]
        bl, bc, br = p[2:, :-2], p[2:, 1:-1], p[2:, 2:]

    dhdx = ((tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)) * 0.25
    dhdy = ((bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)) * 0.25
    nx = -dhdx * strength
    ny = dhdy * strength
    nz = np.ones_like(h, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm = np.stack(
        [(nx * inv_len) * 0.5 + 0.5, (ny * inv_len) * 0.5 + 0.5, (nz * inv_len) * 0.5 + 0.5],
        axis=-1,
    )
    return np.clip(nrm, 0.0, 1.0)


def _draw_pixel_line(
    rgb: np.ndarray,
    alpha: np.ndarray,
    height: np.ndarray,
    rough: np.ndarray,
    p0: Tuple[float, float],
    p1: Tuple[float, float],
    thickness: float,
    col0: np.ndarray,
    col1: np.ndarray,
    h_val: float,
    r_val: float,
) -> None:
    dx = p1[0] - p0[0]
    dy = p1[1] - p0[1]
    steps = max(2, int(math.ceil(math.hypot(dx, dy) * 2.2)))
    rad2 = max(0.35, thickness * 0.5) ** 2
    ir = int(math.ceil(thickness * 0.65)) + 1
    for s in range(steps + 1):
        t = s / float(steps)
        px = p0[0] + dx * t
        py = p0[1] + dy * t
        c = _lerp3(col0, col1, t)
        ix0 = max(1, int(round(px)) - ir)
        ix1 = min(GRID - 2, int(round(px)) + ir)
        iy0 = max(1, int(round(py)) - ir)
        iy1 = min(GRID - 2, int(round(py)) + ir)
        for yy in range(iy0, iy1 + 1):
            for xx in range(ix0, ix1 + 1):
                if (xx - px) ** 2 + (yy - py) ** 2 <= rad2:
                    rgb[yy, xx] = c
                    alpha[yy, xx] = 1.0
                    height[yy, xx] = max(height[yy, xx], h_val)
                    rough[yy, xx] = r_val


def _stamp_oak_leaf(
    rgb: np.ndarray,
    alpha: np.ndarray,
    height: np.ndarray,
    rough: np.ndarray,
    cx: float,
    cy: float,
    angle: float,
    length: float,
    width: float,
    col_base: np.ndarray,
    col_mid: np.ndarray,
    col_tip: np.ndarray,
    col_edge: np.ndarray,
    layer_h: float,
) -> None:
    """Paint one crisp pixel-art scalloped multi-lobe oak leaf."""
    ca, sa = math.cos(angle), math.sin(angle)
    bound = int(math.ceil(max(length, width) * 1.15)) + 2
    x0 = max(2, int(math.floor(cx - bound)))
    x1 = min(GRID - 3, int(math.ceil(cx + bound)))
    y0 = max(2, int(math.floor(cy - bound)))
    y1 = min(GRID - 3, int(math.ceil(cy + bound)))
    if x1 < x0 or y1 < y0:
        return

    yy, xx = np.mgrid[y0 : y1 + 1, x0 : x1 + 1].astype(np.float32)
    dx = xx - cx
    dy = yy - cy
    # u along leaf axis [0..1], v lateral [-1..1]
    along = (dx * ca + dy * sa) / max(1.0, length) + 0.15
    perp = (-dx * sa + dy * ca) / max(1.0, width * 0.5)

    # Scalloped 3-lobe oak profile along leaf length
    in_len = (along >= 0.0) & (along <= 1.0)
    base_env = np.maximum(0.0, np.sin(np.clip(along, 0.0, 1.0) * math.pi)) ** 0.72
    scallop = 0.76 + 0.28 * np.cos(np.clip(along, 0.0, 1.0) * math.pi * 4.5 - 0.5)
    half_w = base_env * scallop
    dist_norm = np.abs(perp) / np.maximum(half_w, 1e-4)
    mask = in_len & (dist_norm <= 1.0) & (half_w > 0.08)
    if not np.any(mask):
        return

    # Lighting across leaf: tip + upper/sunlit side brighter, rim crisp 1px dark edge
    sun_bias = np.clip(0.5 + 0.35 * (-perp) + 0.45 * (along - 0.35), 0.0, 1.0)
    vein = (np.abs(perp) < 0.16) & (along > 0.12) & (along < 0.84)
    rim = (dist_norm > 0.76) | (along < 0.09)

    sub_rgb = np.zeros((y1 - y0 + 1, x1 - x0 + 1, 3), dtype=np.float32)
    t_mid = np.clip(sun_bias * 1.15, 0.0, 1.0)[..., None]
    t_tip = np.clip((sun_bias - 0.45) / 0.55, 0.0, 1.0)[..., None]
    leaf_c = np.where(
        t_mid < 0.5,
        col_base[None, None, :] * (1.0 - t_mid * 2.0) + col_mid[None, None, :] * (t_mid * 2.0),
        col_mid[None, None, :] * (1.0 - t_tip) + col_tip[None, None, :] * t_tip,
    )
    leaf_c = np.where(vein[..., None], leaf_c * 1.10 + 0.03, leaf_c)
    leaf_c = np.where(rim[..., None] & (sun_bias[..., None] < 0.65), col_edge[None, None, :], leaf_c)

    sub_h = layer_h + (1.0 - np.clip(dist_norm, 0.0, 1.0)) * 0.18 + vein.astype(np.float32) * 0.05
    sub_r = np.where(sun_bias > 0.60, 0.73, 0.86) - vein.astype(np.float32) * 0.04

    rgb[y0 : y1 + 1, x0 : x1 + 1][mask] = np.clip(leaf_c[mask], 0.0, 1.0)
    alpha[y0 : y1 + 1, x0 : x1 + 1][mask] = 1.0
    height[y0 : y1 + 1, x0 : x1 + 1][mask] = np.maximum(
        height[y0 : y1 + 1, x0 : x1 + 1][mask], sub_h[mask]
    )
    rough[y0 : y1 + 1, x0 : x1 + 1][mask] = sub_r[mask]


def build_oak_leaves() -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb = np.zeros((GRID, GRID, 3), dtype=np.float32)
    alpha = np.zeros((GRID, GRID), dtype=np.float32)
    height = np.zeros((GRID, GRID), dtype=np.float32)
    rough = np.full((GRID, GRID), 0.86, dtype=np.float32)

    twig_dark = _hex("#4F3727")
    twig_light = _hex("#78563C")
    shade_deep = _hex("#2D5D2E")
    shade_mid = _hex("#3E7435")
    mid_leaf = _hex("#4F8C3A")
    mid_olive = _hex("#62A042")
    sun_olive = _hex("#7DB84E")
    sun_tip = _hex("#A2D468")
    rim_dark = _hex("#274F28")
    rim_mid = _hex("#3B6C32")

    rng = np.random.default_rng(2801)
    # Central woody twig skeleton peeking inside gaps
    for ang in (-2.2, -1.3, -0.5, 0.4, 1.4, 2.3):
        p0 = (64.0, 70.0)
        p1 = (64.0 + math.cos(ang) * 26.0, 68.0 + math.sin(ang) * 24.0)
        _draw_pixel_line(rgb, alpha, height, rough, p0, p1, 1.6, twig_dark, twig_light, 0.28, 0.90)

    # Layer 1: Dense shaded underside oak leaves (forming rich core & back silhouette)
    leaves_back: List[Tuple[float, float, float, float, float]] = []
    for i in range(42):
        th = (i / 42.0) * math.tau + rng.uniform(-0.18, 0.18)
        rad = rng.uniform(3.0, 44.0)
        cx = 64.0 + math.cos(th) * rad
        cy = 64.0 + math.sin(th) * rad
        ang = th + rng.uniform(-0.55, 0.55)
        leaves_back.append((cx, cy, ang, rng.uniform(17.5, 24.5), rng.uniform(11.0, 15.0)))
    for cx, cy, ang, l_len, l_wid in leaves_back:
        _stamp_oak_leaf(
            rgb, alpha, height, rough, cx, cy, ang, l_len, l_wid,
            shade_deep, shade_mid, mid_leaf, rim_dark, layer_h=0.28,
        )

    # Layer 2: Mid emerald leaf clusters (with organic ragged boundary)
    for i in range(36):
        th = (i / 36.0) * math.tau + 0.12 + rng.uniform(-0.20, 0.20)
        rad = rng.uniform(5.0, 44.0)
        cx = 64.0 + math.cos(th) * rad
        cy = 63.0 + math.sin(th) * rad - 1.5
        ang = th + rng.uniform(-0.48, 0.48)
        _stamp_oak_leaf(
            rgb, alpha, height, rough, cx, cy, ang,
            rng.uniform(16.0, 22.5), rng.uniform(10.5, 14.0),
            shade_mid, mid_leaf, mid_olive, rim_mid, layer_h=0.48,
        )

    # Layer 3: Sunlit olive-emerald crown leaves & ragged protruding tips
    for i in range(28):
        th = (i / 28.0) * math.tau + rng.uniform(-0.22, 0.22)
        rad = rng.uniform(4.0, 41.0)
        cx = 64.0 + math.cos(th) * rad - 2.0
        cy = 61.0 + math.sin(th) * rad - 2.5
        ang = th + rng.uniform(-0.45, 0.45)
        _stamp_oak_leaf(
            rgb, alpha, height, rough, cx, cy, ang,
            rng.uniform(15.0, 21.0), rng.uniform(9.5, 13.0),
            mid_leaf, sun_olive, sun_tip, shade_mid, layer_h=0.68,
        )

    # Ensure opaque central heart [0.28..0.72] has zero tiny pinhole gaps for solid core UVs
    yy, xx = np.mgrid[0:GRID, 0:GRID].astype(np.float32)
    heart = ((xx - 64.0) ** 2 + (yy - 64.0) ** 2) <= (28.0 ** 2)
    pinholes = heart & (alpha < 0.5)
    if np.any(pinholes):
        rgb[pinholes] = shade_deep
        alpha[pinholes] = 1.0
        height[pinholes] = 0.25

    rgb = _dilate_transparent_rgb(rgb, alpha, passes=18)
    nrm = _sobel_normal(height, strength=2.2, periodic=False)
    return np.stack([rgb[..., 0], rgb[..., 1], rgb[..., 2], alpha], axis=-1), nrm, rough


def _stamp_needle_fan(
    rgb: np.ndarray,
    alpha: np.ndarray,
    height: np.ndarray,
    rough: np.ndarray,
    ox: float,
    oy: float,
    base_angle: float,
    fan_spread: float,
    n_needles: int,
    n_len: float,
    col_root: np.ndarray,
    col_mid: np.ndarray,
    col_tip: np.ndarray,
    layer_h: float,
    rng: np.random.Generator,
    thickness: float = 1.25,
) -> None:
    for ni in range(n_needles):
        t = (ni / max(1, n_needles - 1)) - 0.5
        ang = base_angle + t * fan_spread + rng.uniform(-0.07, 0.07)
        ln = n_len * (1.0 - 0.22 * abs(t)) * rng.uniform(0.86, 1.12)
        p1 = (ox + math.cos(ang) * ln, oy + math.sin(ang) * ln)
        c0 = col_root
        c1 = _lerp3(col_mid, col_tip, 0.50 + 0.50 * rng.random())
        _draw_pixel_line(rgb, alpha, height, rough, (ox, oy), p1, thickness, c0, c1, layer_h + 0.14 * (1.0 - abs(t)), 0.78)


def build_pine_needles() -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb = np.zeros((GRID, GRID, 3), dtype=np.float32)
    alpha = np.zeros((GRID, GRID), dtype=np.float32)
    height = np.zeros((GRID, GRID), dtype=np.float32)
    rough = np.full((GRID, GRID), 0.82, dtype=np.float32)

    bark_dark = _hex("#5A402E")
    bark_light = _hex("#826045")
    spruce_core = _hex("#275639")
    spruce_mid = _hex("#377246")
    jade_mid = _hex("#4F9256")
    jade_tip = _hex("#6EB068")
    jade_hi = _hex("#86C67A")

    rng = np.random.default_rng(2802)

    # Radial bough sprig: hub near lower-center (64, 86) with crisp individual needle tufts per branchlet
    hub = (64.0, 86.0)
    branches = [
        (-math.pi * 0.5 - 1.50, 44.0),
        (-math.pi * 0.5 - 1.05, 52.0),
        (-math.pi * 0.5 - 0.58, 60.0),
        (-math.pi * 0.5 - 0.22, 65.0),
        (-math.pi * 0.5 + 0.22, 65.0),
        (-math.pi * 0.5 + 0.58, 60.0),
        (-math.pi * 0.5 + 1.05, 52.0),
        (-math.pi * 0.5 + 1.50, 44.0),
        (-math.pi * 0.5 - 2.15, 28.0),
        (-math.pi * 0.5 + 2.15, 28.0),
    ]

    # Layer 1: Shaded deep spruce under-needles leaving crisp airy gaps between branchlets
    for b_ang, b_len in branches:
        for k in range(5):
            ft = 0.18 + 0.17 * k
            ox = hub[0] + math.cos(b_ang) * (b_len * ft)
            oy = hub[1] + math.sin(b_ang) * (b_len * ft)
            _stamp_needle_fan(
                rgb, alpha, height, rough, ox, oy, b_ang, 1.85, 10, 16.5 - 2.5 * ft,
                spruce_core, spruce_mid, jade_mid, 0.26, rng, thickness=1.55,
            )

    # Woody central twigs clearly peeking along each branchlet axis
    for b_ang, b_len in branches[:8]:
        p1 = (hub[0] + math.cos(b_ang) * (b_len * 0.76), hub[1] + math.sin(b_ang) * (b_len * 0.76))
        _draw_pixel_line(rgb, alpha, height, rough, hub, p1, 1.9, bark_dark, bark_light, 0.44, 0.90)

    # Layer 2: Sunlit jade-pine needle tufts with crisp separation & height relief across ALL tiers
    for bi, (b_ang, b_len) in enumerate(branches):
        for k in range(6):
            ft = 0.20 + 0.145 * k
            ox = hub[0] + math.cos(b_ang) * (b_len * ft)
            oy = hub[1] + math.sin(b_ang) * (b_len * ft) - 0.9
            tip_c = jade_hi if (k >= 3 or bi % 2 == 0) else jade_tip
            _stamp_needle_fan(
                rgb, alpha, height, rough, ox, oy, b_ang, 1.65, 11, 14.5 - 2.0 * ft,
                spruce_core, jade_mid, tip_c, 0.52 + 0.18 * ft + (0.06 if k % 2 == 0 else 0.0), rng, thickness=1.36,
            )

    # Center hub ruff (also crisp V-needles, not solid disc)
    for a_off in (-2.5, -1.6, -0.7, 0.2, 1.1, 2.0):
        _stamp_needle_fan(rgb, alpha, height, rough, 64.0, 78.0, a_off, 1.4, 7, 15.0, spruce_core, spruce_mid, jade_tip, 0.55, rng, thickness=1.25)

    # Guarantee solid inner heart pocket for optional core UVs [0.36..0.64, 0.44..0.72]
    yy, xx = np.mgrid[0:GRID, 0:GRID].astype(np.float32)
    heart = ((xx - 64.0) ** 2 + (yy - 72.0) ** 2) <= (16.0 ** 2)
    pin = heart & (alpha < 0.5)
    if np.any(pin):
        rgb[pin] = spruce_core
        alpha[pin] = 1.0
        height[pin] = 0.28

    rgb = _dilate_transparent_rgb(rgb, alpha, passes=18)
    nrm = _sobel_normal(height, strength=2.3, periodic=False)
    return np.stack([rgb[..., 0], rgb[..., 1], rgb[..., 2], alpha], axis=-1), nrm, rough


def build_cypress_leaves() -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb = np.zeros((GRID, GRID, 3), dtype=np.float32)
    alpha = np.zeros((GRID, GRID), dtype=np.float32)
    height = np.zeros((GRID, GRID), dtype=np.float32)
    rough = np.full((GRID, GRID), 0.84, dtype=np.float32)

    bark_c = _hex("#5B402D")
    cy_dark = _hex("#2F643A")
    cy_mid = _hex("#3D7A48")
    cy_bright = _hex("#559452")
    cy_tip = _hex("#6AA65E")

    rng = np.random.default_rng(2803)
    # Upward feathery Mediterranean cypress scale-leaf sprays
    _draw_pixel_line(rgb, alpha, height, rough, (64.0, 114.0), (64.0, 44.0), 2.2, bark_c, bark_c, 0.30, 0.90)

    def stamp_plume(cx: float, cy: float, ang: float, plen: float, pwid: float, c0: np.ndarray, c1: np.ndarray, lh: float, thick: float = 1.60) -> None:
        # Fine feathery scale-leaf cypress fernlet: alternating short upward-swept side branchlets + scale tips
        n_nodes = 16
        for si in range(n_nodes):
            t = si / float(n_nodes - 1)
            sx = cx + math.cos(ang) * (plen * t)
            sy = cy + math.sin(ang) * (plen * t)
            env = math.sin(max(0.05, t) * math.pi * 0.92) * (1.18 - 0.50 * t)
            for side in (-1.0, 1.0):
                sa = ang + side * (0.50 - 0.16 * t) + rng.uniform(-0.08, 0.08)
                sl = max(2.6, pwid * env * rng.uniform(0.88, 1.16))
                p_end = (sx + math.cos(sa) * sl, sy + math.sin(sa) * sl)
                col_tip = _lerp3(c0, c1, min(1.0, 0.25 + 0.75 * t))
                _draw_pixel_line(rgb, alpha, height, rough, (sx, sy), p_end, thick, c0, col_tip, lh + 0.18 * t, 0.80)
                if sl > 4.5:
                    mid_p = ((sx + p_end[0]) * 0.5, (sy + p_end[1]) * 0.5)
                    sa2 = sa + side * 0.34
                    p2 = (mid_p[0] + math.cos(sa2) * (sl * 0.60), mid_p[1] + math.sin(sa2) * (sl * 0.60))
                    _draw_pixel_line(rgb, alpha, height, rough, mid_p, p2, thick * 0.92, c0, c1, lh + 0.22 * t, 0.78)
        p_top = (cx + math.cos(ang) * (plen * 1.04), cy + math.sin(ang) * (plen * 1.04))
        _draw_pixel_line(rgb, alpha, height, rough, (cx, cy), p_top, thick * 1.08, c0, c1, lh + 0.20, 0.82)

    # Back layer dense shaded feathery emerald cypress plumes
    for i in range(40):
        rx = rng.uniform(-36.0, 36.0)
        ry = rng.uniform(-4.0, 44.0)
        ang = -math.pi * 0.5 + rx * 0.011 + rng.uniform(-0.18, 0.18)
        plen = rng.uniform(38.0, 56.0) * (1.0 - 0.20 * abs(rx) / 36.0)
        stamp_plume(64.0 + rx, 72.0 + ry, ang, plen, rng.uniform(9.0, 12.0), cy_dark, cy_mid, 0.28, thick=1.75)

    # Front layer sunlit feathery cypress scale sprays with crisp dark-vs-light contrast
    for i in range(36):
        rx = rng.uniform(-32.0, 32.0)
        ry = rng.uniform(-6.0, 40.0)
        ang = -math.pi * 0.5 + rx * 0.010 + rng.uniform(-0.14, 0.14)
        plen = rng.uniform(34.0, 52.0) * (1.0 - 0.18 * abs(rx) / 32.0)
        stamp_plume(64.0 + rx, 70.0 + ry, ang, plen, rng.uniform(8.2, 11.2), cy_mid, cy_tip if i % 2 == 0 else cy_bright, 0.56, thick=1.48)

    # Heart fill for opaque inner cypress core UVs
    yy, xx = np.mgrid[0:GRID, 0:GRID].astype(np.float32)
    core_m = (((xx - 64.0) / 18.0) ** 2 + ((yy - 68.0) / 28.0) ** 2) <= 1.0
    pin = core_m & (alpha < 0.5)
    if np.any(pin):
        rgb[pin] = cy_dark
        alpha[pin] = 1.0
        height[pin] = 0.28

    rgb = _dilate_transparent_rgb(rgb, alpha, passes=18)
    nrm = _sobel_normal(height, strength=2.2, periodic=False)
    return np.stack([rgb[..., 0], rgb[..., 1], rgb[..., 2], alpha], axis=-1), nrm, rough


def _stamp_blossom(
    rgb: np.ndarray,
    alpha: np.ndarray,
    height: np.ndarray,
    rough: np.ndarray,
    cx: float,
    cy: float,
    radius: float,
    petal_col: np.ndarray,
    petal_hi: np.ndarray,
    center_col: np.ndarray,
    rot: float,
) -> None:
    # 5 dainty petals + bright golden center
    for pi in range(5):
        ang = rot + pi * (math.tau / 5.0)
        px = cx + math.cos(ang) * (radius * 0.62)
        py = cy + math.sin(ang) * (radius * 0.62)
        _draw_pixel_line(rgb, alpha, height, rough, (cx, cy), (px, py), radius * 0.85, petal_col, petal_hi, 0.90, 0.70)
    _draw_pixel_line(rgb, alpha, height, rough, (cx, cy), (cx + 0.1, cy + 0.1), radius * 0.68, center_col, center_col, 0.96, 0.76)


def build_shrub_blossoms() -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb = np.zeros((GRID, GRID, 3), dtype=np.float32)
    alpha = np.zeros((GRID, GRID), dtype=np.float32)
    height = np.zeros((GRID, GRID), dtype=np.float32)
    rough = np.full((GRID, GRID), 0.84, dtype=np.float32)

    shade_leaf = _hex("#2F6632")
    mid_leaf = _hex("#49883D")
    sun_leaf = _hex("#76B64E")
    tip_leaf = _hex("#98CE64")
    rim_leaf = _hex("#26532A")

    rng = np.random.default_rng(2804)

    # Layered leafy garden bush sprigs (compact rounded-oval leaves)
    for i in range(56):
        th = (i / 56.0) * math.tau + rng.uniform(-0.2, 0.2)
        rad = rng.uniform(3.0, 45.0)
        cx = 64.0 + math.cos(th) * rad
        cy = 66.0 + math.sin(th) * rad
        _stamp_oak_leaf(
            rgb, alpha, height, rough, cx, cy, th + rng.uniform(-0.4, 0.4),
            rng.uniform(15.5, 21.5), rng.uniform(11.0, 15.0),
            shade_leaf, mid_leaf, sun_leaf, rim_leaf, layer_h=0.35,
        )
    for i in range(40):
        th = (i / 40.0) * math.tau + rng.uniform(-0.2, 0.2)
        rad = rng.uniform(4.0, 41.0)
        cx = 64.0 + math.cos(th) * rad - 1.5
        cy = 63.0 + math.sin(th) * rad - 2.0
        _stamp_oak_leaf(
            rgb, alpha, height, rough, cx, cy, th + rng.uniform(-0.4, 0.4),
            rng.uniform(14.0, 19.0), rng.uniform(10.0, 13.5),
            mid_leaf, sun_leaf, tip_leaf, shade_leaf, layer_h=0.62,
        )

    # Dainty clustered wildflowers perched across upper/outer leaf sprays
    palettes = [
        (_hex("#F2DFC4"), _hex("#FFF9EC"), _hex("#EA9A2E")),  # warm ivory star flower
        (_hex("#EC8A96"), _hex("#FFD8DC"), _hex("#F4BA42")),  # wild rose pink
        (_hex("#F4C446"), _hex("#FFF094"), _hex("#C86E1E")),  # golden buttercup
    ]
    bloom_pts = [
        (44, 38, 0), (58, 30, 1), (78, 34, 0), (92, 48, 2),
        (32, 56, 1), (50, 52, 2), (72, 50, 0), (94, 68, 1),
        (38, 78, 0), (62, 72, 1), (82, 78, 2), (54, 92, 0),
        (74, 92, 1), (42, 46, 2), (84, 58, 0), (64, 44, 1),
    ]
    for idx, (bx, by, p_idx) in enumerate(bloom_pts):
        pc, ph, cc = palettes[p_idx]
        _stamp_blossom(
            rgb, alpha, height, rough,
            float(bx) + rng.uniform(-2.0, 2.0),
            float(by) + rng.uniform(-2.0, 2.0),
            rng.uniform(4.2, 5.6),
            pc, ph, cc, idx * 0.7,
        )

    yy, xx = np.mgrid[0:GRID, 0:GRID].astype(np.float32)
    heart = ((xx - 64.0) ** 2 + (yy - 66.0) ** 2) <= (24.0 ** 2)
    pin = heart & (alpha < 0.5)
    if np.any(pin):
        rgb[pin] = shade_leaf
        alpha[pin] = 1.0
        height[pin] = 0.25

    rgb = _dilate_transparent_rgb(rgb, alpha, passes=18)
    nrm = _sobel_normal(height, strength=2.1, periodic=False)
    return np.stack([rgb[..., 0], rgb[..., 1], rgb[..., 2], alpha], axis=-1), nrm, rough


def build_tree_bark() -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Seamless periodic warm furrowed pixel-art oak/cedar bark (#6E4E37..#8E6A4C)."""
    yy, xx = np.mgrid[0:GRID, 0:GRID].astype(np.float32)
    fbm_w = _periodic_noise(8, 2811, GRID)
    fbm_m = _periodic_noise(16, 2812, GRID)
    fbm_f = _periodic_noise(32, 2813, GRID)
    fbm_lichen = _periodic_noise(8, 2814, GRID)

    # Vertical interlocking wavy bark plates (periodic horizontally & vertically)
    warp_x = (fbm_w - 0.5) * 8.5 + (fbm_m - 0.5) * 3.5
    u_coord = (xx + warp_x) % GRID
    # 8 main bark plates across 128px (16px wide each)
    plate_phase = (u_coord / 16.0)
    plate_idx = np.floor(plate_phase).astype(np.int32)
    plate_frac = plate_phase - plate_idx

    # Vertical plate breaks staggered by column
    v_shift = (plate_idx * 37) % 64
    v_coord = (yy + v_shift + (fbm_m - 0.5) * 6.0) % 64.0
    horiz_crack = (v_coord < 2.2) & (fbm_f > 0.35)

    # Furrow profile: deep crevice near 0/1 edges, rounded warm ridge in middle
    ridge_shape = np.sin(plate_frac * math.pi) ** 0.65
    fine_grain = np.sin(u_coord * 1.45 + fbm_f * 3.5) * 0.08
    h_map = np.clip(ridge_shape * 0.72 + fbm_m * 0.18 + fine_grain + 0.10, 0.0, 1.0)
    h_map = np.where(horiz_crack, h_map * 0.35, h_map)

    bark_furrow = _hex("#543A28")   # Warm umber furrow (NEVER black!)
    bark_mid = _hex("#6E4E37")      # Medium warm oak/cedar bark
    bark_warm = _hex("#8E6A4C")     # Sunlit warm cedar ridge
    bark_hi = _hex("#A27C5A")       # Crisp ridge catchlight
    lichen = _hex("#768652")        # Subtle sunlit olive moss/lichen fleck

    t1 = np.clip(h_map * 1.35, 0.0, 1.0)[..., None]
    t2 = np.clip((h_map - 0.58) / 0.42, 0.0, 1.0)[..., None]
    rgb = np.where(
        t1 < 0.5,
        bark_furrow[None, None, :] * (1.0 - t1 * 2.0) + bark_mid[None, None, :] * (t1 * 2.0),
        bark_mid[None, None, :] * (1.0 - t2) + bark_warm[None, None, :] * t2,
    )
    rgb = np.where((h_map > 0.84)[..., None], bark_hi[None, None, :], rgb)

    # Subtle weathering moss/lichen flecks on select ridges
    lich_mask = (fbm_lichen > 0.76) & (fbm_f > 0.52) & (h_map > 0.45)
    rgb = np.where(lich_mask[..., None], _lerp3(rgb, lichen[None, None, :], 0.55), rgb)

    # Quantize gently into crisp painterly pixel tones while staying periodic
    u8 = np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)
    q = Image.fromarray(u8, mode="RGB").quantize(colors=28, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    rgb_q = np.array(q, dtype=np.float32) / 255.0
    # Enforce exact horizontal & vertical seamless wrap
    rgb_q[:, 0] = 0.5 * (rgb_q[:, 0] + rgb_q[:, -1])
    rgb_q[:, -1] = rgb_q[:, 0]
    rgb_q[0, :] = 0.5 * (rgb_q[0, :] + rgb_q[-1, :])
    rgb_q[-1, :] = rgb_q[0, :]

    h_map[:, 0] = 0.5 * (h_map[:, 0] + h_map[:, -1])
    h_map[:, -1] = h_map[:, 0]
    h_map[0, :] = 0.5 * (h_map[0, :] + h_map[-1, :])
    h_map[-1, :] = h_map[0, :]

    nrm = _sobel_normal(h_map, strength=2.4, periodic=True)
    rough = np.clip(0.95 - h_map * 0.14, 0.78, 0.96).astype(np.float32)
    alpha = np.ones((GRID, GRID), dtype=np.float32)
    return np.stack([rgb_q[..., 0], rgb_q[..., 1], rgb_q[..., 2], alpha], axis=-1), nrm, rough


def _upscale_nearest_2x(arr: np.ndarray) -> np.ndarray:
    u8 = np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8)
    mode = "RGBA" if u8.shape[-1] == 4 else ("RGB" if u8.ndim == 3 else "L")
    im = Image.fromarray(u8, mode=mode)
    up = im.resize((SIZE, SIZE), resample=Image.Resampling.NEAREST)
    return np.array(up)


def _save_texture_triplet(
    stem: str,
    rgba_grid: np.ndarray,
    nrm_grid: np.ndarray,
    rough_grid: np.ndarray,
    opaque: bool,
) -> Dict[str, object]:
    rgba_u8 = _upscale_nearest_2x(rgba_grid)
    nrm_u8 = _upscale_nearest_2x(nrm_grid)
    rgh_u8 = _upscale_nearest_2x(rough_grid)

    albedo_path = OUT_DIR / f"{stem}.png"
    normal_path = OUT_DIR / f"{stem}_normal.png"
    rough_path = OUT_DIR / f"{stem}_rough.png"

    if opaque:
        Image.fromarray(rgba_u8[..., :3], mode="RGB").save(albedo_path)
    else:
        Image.fromarray(rgba_u8, mode="RGBA").save(albedo_path)
    Image.fromarray(nrm_u8, mode="RGB").save(normal_path)
    Image.fromarray(rgh_u8, mode="L").save(rough_path)

    # Stats & assertions
    a_mask = rgba_u8[..., 3] >= 128 if not opaque else np.ones((SIZE, SIZE), dtype=bool)
    cov = float(np.mean(a_mask))
    rgb_f = rgba_u8[..., :3].astype(np.float32) / 255.0
    lum = _luma(rgb_f)
    opaque_lum = lum[a_mask]
    mean_lum = float(np.mean(opaque_lum))
    min_lum = float(np.min(opaque_lum))
    max_lum = float(np.max(opaque_lum))

    assert mean_lum >= 0.30, f"{stem} too dark! mean_lum={mean_lum:.3f}"
    if not opaque:
        assert 0.36 <= cov <= 0.78, f"{stem} unexpected alpha coverage={cov:.3f}"
        # Check RGB dilation into transparent border near edges (no pitch-black 0,0,0 fringes adjacent to opaque!)
        trans = ~a_mask
        assert np.mean(lum[trans]) > 0.15, f"{stem} has dark un-dilated transparent halo!"
    else:
        wrap_h = float(np.max(np.abs(rgba_u8[:, 0, :3].astype(np.int32) - rgba_u8[:, -1, :3].astype(np.int32))))
        wrap_v = float(np.max(np.abs(rgba_u8[0, :, :3].astype(np.int32) - rgba_u8[-1, :, :3].astype(np.int32))))
        assert wrap_h == 0.0 and wrap_v == 0.0, f"{stem} seam wrap diff h={wrap_h} v={wrap_v}"

    return {
        "name": stem,
        "size": [SIZE, SIZE],
        "opaque": opaque,
        "alpha_coverage": round(cov, 4),
        "opaque_luma_mean": round(mean_lum, 4),
        "opaque_luma_min": round(min_lum, 4),
        "opaque_luma_max": round(max_lum, 4),
    }


def _save_preview_sheet(out_png: pathlib.Path, stems: List[str]) -> None:
    cell = 256
    pad = 16
    cols = len(stems)
    rows = 3  # Albedo on sky-slate checker, Normal, Rough
    W = cols * cell + (cols + 1) * pad
    H = rows * cell + (rows + 1) * pad
    sheet = Image.new("RGB", (W, H), (34, 40, 50))

    # Subtle checker background for alpha transparency verification
    yy, xx = np.mgrid[0:cell, 0:cell]
    chk = ((xx // 16 + yy // 16) % 2 == 0)
    bg = np.where(chk[..., None], np.array([76, 98, 124], dtype=np.uint8), np.array([58, 76, 98], dtype=np.uint8))
    bg_im = Image.fromarray(bg, mode="RGB")

    for ci, stem in enumerate(stems):
        x = pad + ci * (cell + pad)
        alb = Image.open(OUT_DIR / f"{stem}.png").convert("RGBA")
        comp = bg_im.copy()
        comp.paste(alb, (0, 0), alb)
        sheet.paste(comp, (x, pad))

        nrm = Image.open(OUT_DIR / f"{stem}_normal.png").convert("RGB")
        sheet.paste(nrm, (x, pad * 2 + cell))

        rgh = Image.open(OUT_DIR / f"{stem}_rough.png").convert("RGB")
        sheet.paste(rgh, (x, pad * 3 + cell * 2))

    out_png.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_png)
    print(f"[R28-FOLIAGE-TEX] Saved preview sheet -> {out_png}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", default="", help="Optional contact sheet PNG path")
    args = parser.parse_args()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    specs = [
        ("r28_oak_leaves", build_oak_leaves, False),
        ("r28_pine_needles", build_pine_needles, False),
        ("r28_cypress_leaves", build_cypress_leaves, False),
        ("r28_shrub_blossoms", build_shrub_blossoms, False),
        ("r28_tree_bark", build_tree_bark, True),
    ]

    manifest = []
    for stem, fn, is_opaque in specs:
        rgba_g, nrm_g, rgh_g = fn()
        stats = _save_texture_triplet(stem, rgba_g, nrm_g, rgh_g, is_opaque)
        manifest.append(stats)
        print(
            f"[R28-FOLIAGE-TEX] {stem:20s} 256x256 cov={stats['alpha_coverage']:.2f} "
            f"luma_mean={stats['opaque_luma_mean']:.3f} [{stats['opaque_luma_min']:.3f}..{stats['opaque_luma_max']:.3f}]"
        )

    manifest_path = OUT_DIR / "r28_foliage_textures_manifest.json"
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump({"textures": manifest}, f, indent=2)

    if args.preview:
        _save_preview_sheet(pathlib.Path(args.preview), [s[0] for s in specs])


if __name__ == "__main__":
    main()
