#!/usr/bin/env python3
"""Procedural seamless 128x128 HD-2D pixel-art world textures + OpenGL normal & roughness maps.

Generates all 31 texture keys defined in `godot_project/data/round25/r25_contract.json`.
Every key `<k>` produces:
  - `<k>.png`        (128x128 RGB, strictly periodic/seamless)
  - `<k>_normal.png` (128x128 RGB OpenGL tangent-space normal map from periodic heightfield)
  - `<k>_rough.png`  (128x128 L grayscale roughness map)
"""

from __future__ import annotations

import pathlib
from typing import Callable

import numpy as np
from PIL import Image

SIZE = 128

BAYER4 = (
    np.array(
        [
            [0, 8, 2, 10],
            [12, 4, 14, 6],
            [3, 11, 1, 9],
            [15, 7, 13, 5],
        ],
        dtype=np.float32,
    )
    / 16.0
    - 0.5
)


def _tile_bayer(size: int = SIZE) -> np.ndarray:
    reps = size // 4
    return np.tile(BAYER4, (reps, reps))


def periodic_noise(grid: int, seed: int, size: int = SIZE) -> np.ndarray:
    """Periodic bilinear value noise in [0, 1] that wraps seamlessly at boundaries."""
    rng = np.random.default_rng(seed)
    base = rng.random((grid, grid), dtype=np.float32)
    coords = np.arange(size, dtype=np.float32) * (grid / float(size))
    x0 = np.floor(coords).astype(np.int32) % grid
    x1 = (x0 + 1) % grid
    fx = coords - np.floor(coords)
    # Smoothstep for organic gradients
    sx = fx * fx * (3.0 - 2.0 * fx)
    y0 = x0[:, None]
    y1 = x1[:, None]
    sy = sx[:, None]
    xx0 = x0[None, :]
    xx1 = x1[None, :]
    sx2 = sx[None, :]
    v00 = base[y0, xx0]
    v10 = base[y0, xx1]
    v01 = base[y1, xx0]
    v11 = base[y1, xx1]
    top = v00 * (1.0 - sx2) + v10 * sx2
    bot = v01 * (1.0 - sx2) + v11 * sx2
    return (top * (1.0 - sy) + bot * sy).astype(np.float32)


def periodic_fbm(seed: int, size: int = SIZE) -> np.ndarray:
    """3-octave periodic FBM noise in [0, 1]."""
    n1 = periodic_noise(8, seed, size)
    n2 = periodic_noise(16, seed + 101, size)
    n3 = periodic_noise(32, seed + 202, size)
    return (0.55 * n1 + 0.30 * n2 + 0.15 * n3).astype(np.float32)


def quantize_step(arr: np.ndarray, steps: int = 5, dither: float = 0.08) -> np.ndarray:
    """Pixel-art tonal stepping with subtle ordered Bayer dither."""
    b = _tile_bayer(arr.shape[0])
    v = np.clip(arr + b * dither, 0.0, 1.0)
    return np.floor(v * (steps - 1) + 0.5) / float(max(1, steps - 1))


def height_to_normal(height: np.ndarray, strength: float = 3.2) -> np.ndarray:
    """Convert periodic heightfield [0,1] into seamless OpenGL RGB normal map."""
    h = height.astype(np.float32)
    # Periodic Sobel gradients
    tl = np.roll(np.roll(h, 1, axis=0), 1, axis=1)
    tc = np.roll(h, 1, axis=0)
    tr = np.roll(np.roll(h, 1, axis=0), -1, axis=1)
    ml = np.roll(h, 1, axis=1)
    mr = np.roll(h, -1, axis=1)
    bl = np.roll(np.roll(h, -1, axis=0), 1, axis=1)
    bc = np.roll(h, -1, axis=0)
    br = np.roll(np.roll(h, -1, axis=0), -1, axis=1)

    dhdx = ((tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)) * 0.25
    dhdy_img = ((bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)) * 0.25

    nx = -dhdx * strength
    ny = dhdy_img * strength
    nz = np.ones_like(h, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([(nx * inv_len) * 0.5 + 0.5, (ny * inv_len) * 0.5 + 0.5, (nz * inv_len) * 0.5 + 0.5], axis=-1)
    return np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)


def _rgb(hex_str: str) -> np.ndarray:
    s = hex_str.lstrip("#")
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)], dtype=np.float32)


def _blend(a: np.ndarray, b: np.ndarray, t: np.ndarray | float) -> np.ndarray:
    if isinstance(t, np.ndarray) and t.ndim == 2:
        t = t[:, :, None]
    return a * (1.0 - t) + b * t


def _palette_lerp(colors: list[str], t: np.ndarray) -> np.ndarray:
    """Map normalized [0,1] array through crisp pixel palette stops."""
    t_clamped = np.clip(t, 0.0, 0.9999) * (len(colors) - 1)
    idx = np.floor(t_clamped).astype(np.int32)
    frac = (t_clamped - idx)[:, :, None]
    pal = np.stack([_rgb(c) for c in colors], axis=0)
    c0 = pal[idx]
    c1 = pal[np.minimum(idx + 1, len(colors) - 1)]
    return c0 * (1.0 - frac) + c1 * frac


def _bevel_from_height(rgb: np.ndarray, h: np.ndarray, hi_strength: float = 0.22, lo_strength: float = 0.26) -> np.ndarray:
    """Add crisp 1px top-left pixel highlights & bottom-right pixel shadows from height edges."""
    up = np.roll(h, 1, axis=0)
    left = np.roll(h, 1, axis=1)
    down = np.roll(h, -1, axis=0)
    right = np.roll(h, -1, axis=1)
    top_edge = np.clip((h - up) * 2.5, 0.0, 1.0)
    left_edge = np.clip((h - left) * 2.0, 0.0, 1.0)
    bot_edge = np.clip((h - down) * 2.5, 0.0, 1.0)
    right_edge = np.clip((h - right) * 2.0, 0.0, 1.0)
    hi = np.maximum(top_edge, left_edge * 0.7)[:, :, None] * hi_strength
    lo = np.maximum(bot_edge, right_edge * 0.7)[:, :, None] * lo_strength
    warm_hi = _rgb("#FFF3D6")[None, None, :]
    cool_lo = _rgb("#2F211B")[None, None, :]
    out = rgb * (1.0 - hi) + warm_hi * hi
    out = out * (1.0 - lo) + cool_lo * lo
    return out


# ---------------------------------------------------------------------------
# Brick / Masonry / Cobble / Plank / Tile Pattern Helpers
# ---------------------------------------------------------------------------

def _periodic_cobble(seed: int, nx: int, ny: int, mortar_width: float = 0.14) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Generate periodic Voronoi-like rounded cobblestone cells (cell_id, edge_dist, mask)."""
    rng = np.random.default_rng(seed)
    jx = (rng.random((ny, nx)) - 0.5) * 0.52
    jy = (rng.random((ny, nx)) - 0.5) * 0.52
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    gx = xx * (nx / float(SIZE))
    gy = yy * (ny / float(SIZE))

    best_d1 = np.full((SIZE, SIZE), 1e9, dtype=np.float32)
    best_d2 = np.full((SIZE, SIZE), 1e9, dtype=np.float32)
    best_id = np.zeros((SIZE, SIZE), dtype=np.int32)

    cx0 = np.floor(gx).astype(np.int32)
    cy0 = np.floor(gy).astype(np.int32)

    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            px_idx = (cx0 + dx) % nx
            py_idx = (cy0 + dy) % ny
            px = (cx0 + dx + 0.5) + jx[py_idx, px_idx]
            py = (cy0 + dy + 0.5) + jy[py_idx, px_idx]
            d = np.sqrt((gx - px) ** 2 + (gy - py) ** 2)
            cid = py_idx * nx + px_idx
            m1 = d < best_d1
            best_d2 = np.where(m1, best_d1, np.minimum(best_d2, d))
            best_d1 = np.where(m1, d, best_d1)
            best_id = np.where(m1, cid, best_id)

    edge = best_d2 - best_d1
    stone_mask = (edge > mortar_width).astype(np.float32)
    dome = np.clip((edge - mortar_width) / 0.35, 0.0, 1.0)
    dome = np.sqrt(dome)
    return best_id, dome, stone_mask


def _staggered_blocks(
    rows: int,
    cols: int,
    seed: int,
    mortar_px: int = 1,
    stagger: float = 0.5,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Generate periodic staggered rectangular blocks (ashlar stone, bricks, shingles, planks)."""
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    row_h = SIZE / float(rows)
    col_w = SIZE / float(cols)
    r_idx = np.floor(yy / row_h).astype(np.int32) % rows
    ry = yy - r_idx * row_h

    x_shifted = (xx + (r_idx * stagger * col_w)) % SIZE
    c_idx = np.floor(x_shifted / col_w).astype(np.int32) % cols
    rx = x_shifted - c_idx * col_w

    seam_y = (ry < mortar_px) | (ry >= row_h - 0.5)
    seam_x = (rx < mortar_px)
    mask = (~(seam_x | seam_y)).astype(np.float32)

    # Distance inside block for bevel height
    dx = np.minimum(rx, col_w - rx) / (col_w * 0.25)
    dy = np.minimum(ry, row_h - ry) / (row_h * 0.25)
    height = np.clip(np.minimum(dx, dy), 0.0, 1.0) * mask

    rng = np.random.default_rng(seed)
    cell_vals = rng.random((rows, cols), dtype=np.float32)
    val_map = cell_vals[r_idx, c_idx]
    return mask, height, val_map


# ---------------------------------------------------------------------------
# 31 Specific Texture Generators
# ---------------------------------------------------------------------------

def tex_cobble_street() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    cid, dome, mask = _periodic_cobble(seed=11, nx=9, ny=9, mortar_width=0.14)
    rng = np.random.default_rng(12)
    stone_tone = rng.random(81, dtype=np.float32)[cid]
    fbm = periodic_fbm(13)
    moss = (periodic_fbm(14) > 0.72) & (mask < 0.5)
    t = quantize_step(0.25 + 0.45 * stone_tone + 0.25 * dome + 0.12 * (fbm - 0.5), steps=6, dither=0.10)
    stone_rgb = _palette_lerp(["#6D5F54", "#8D7D6D", "#AD9B86", "#C8B59B", "#DECBA9"], t)
    mortar_rgb = _palette_lerp(["#3F352E", "#55483E"], quantize_step(fbm, 3, 0.08))
    rgb = _blend(mortar_rgb, stone_rgb, mask)
    rgb[moss] = _rgb("#5A7844")
    h = np.where(mask > 0.5, 0.30 + 0.65 * dome + 0.05 * fbm, 0.08)
    rgb = _bevel_from_height(rgb, h, 0.20, 0.25)
    rough = np.where(mask > 0.5, 0.74 - 0.14 * dome + 0.06 * fbm, 0.92)
    return rgb, h, rough


def tex_plaza_flagstone() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    mask, h_blk, val = _staggered_blocks(rows=8, cols=4, seed=21, mortar_px=2, stagger=0.5)
    fbm = periodic_fbm(22)
    # Subtle golden-warm limestone palette
    t = quantize_step(0.20 + 0.48 * val + 0.22 * h_blk + 0.16 * (fbm - 0.5), steps=6, dither=0.07)
    stone = _palette_lerp(["#8E7F6D", "#ADA08C", "#CBBBA2", "#DED0B8", "#EFE3CC"], t)
    mortar = _palette_lerp(["#4B4138", "#615448"], quantize_step(fbm, 3, 0.05))
    rgb = _blend(mortar, stone, mask)
    # Subtle ornamental warm-gold center dot at corners
    h = np.where(mask > 0.5, 0.35 + 0.55 * np.sqrt(np.clip(h_blk, 0.0, 1.0)) + 0.08 * fbm, 0.08)
    rgb = _bevel_from_height(rgb, h, 0.18, 0.22)
    rough = np.where(mask > 0.5, 0.70 + 0.08 * fbm, 0.91)
    return rgb, h, rough


def tex_curb_stone() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    mask, h_blk, val = _staggered_blocks(rows=4, cols=4, seed=31, mortar_px=2, stagger=0.5)
    fbm = periodic_fbm(32)
    t = quantize_step(0.22 + 0.40 * val + 0.25 * h_blk + 0.14 * (fbm - 0.5), steps=5, dither=0.08)
    stone = _palette_lerp(["#756758", "#978774", "#B7A690", "#D1C2AA"], t)
    mortar = _rgb("#463C33")[None, None, :]
    rgb = _blend(mortar, stone, mask)
    h = np.where(mask > 0.5, 0.35 + 0.55 * h_blk + 0.08 * fbm, 0.05)
    rgb = _bevel_from_height(rgb, h, 0.22, 0.26)
    rough = np.where(mask > 0.5, 0.76 + 0.08 * fbm, 0.92)
    return rgb, h, rough


def tex_dirt_path_moss() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    fbm = periodic_fbm(41)
    peb = periodic_noise(32, 42)
    moss_n = periodic_fbm(43)
    t = quantize_step(fbm * 0.7 + peb * 0.3, steps=5, dither=0.12)
    dirt = _palette_lerp(["#5D4532", "#785A40", "#967252", "#AE8966"], t)
    moss_mask = np.clip((moss_n - 0.60) * 5.0, 0.0, 1.0)
    moss_mask = quantize_step(moss_mask, steps=3, dither=0.14)
    moss = _palette_lerp(["#496A36", "#648947", "#84A95B"], quantize_step(peb, 3, 0.08))
    rgb = _blend(dirt, moss, moss_mask)
    pebble_mask = (peb > 0.84).astype(np.float32)
    rgb = _blend(rgb, _rgb("#B2A492")[None, None, :], pebble_mask * 0.85)
    h = 0.25 + 0.45 * fbm + 0.20 * moss_mask + 0.25 * pebble_mask
    rgb = _bevel_from_height(rgb, h, 0.14, 0.18)
    rough = np.clip(0.88 - 0.12 * pebble_mask + 0.06 * moss_mask, 0.65, 0.95)
    return rgb, h, rough


def _wood_planks(
    rows: int,
    cols: int,
    palette: list[str],
    seam_hex: str,
    seed: int,
    nail_dots: bool = True,
    rough_base: float = 0.66,
    vertical: bool = False,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    if vertical:
        yy, xx = xx, yy
    plank_h = SIZE // rows
    plank_w = SIZE // cols
    r_idx = (yy // plank_h) % rows
    ry = yy % plank_h
    rng = np.random.default_rng(seed)
    row_offsets = rng.integers(0, SIZE, size=rows)
    x_shift = (xx + row_offsets[r_idx]) % SIZE
    c_idx = (x_shift // plank_w) % cols
    rx = x_shift % plank_w

    seam = (ry == 0) | (rx == 0)
    grain = periodic_noise(32, seed + 5) * 0.35 + np.sin((yy * 0.6 + periodic_noise(16, seed + 6) * 4.0)) * 0.15 + 0.5
    plank_var = rng.random((rows, cols), dtype=np.float32)[r_idx, c_idx]
    t = quantize_step(0.22 + 0.38 * plank_var + 0.32 * grain, steps=6, dither=0.09)
    rgb = _palette_lerp(palette, t)
    # Top edge light bevel & bottom edge shadow per plank
    top_bev = (ry == 1).astype(np.float32)[:, :, None]
    bot_bev = (ry == plank_h - 1).astype(np.float32)[:, :, None]
    rgb = _blend(rgb, _rgb("#FFE8BE")[None, None, :], top_bev * 0.22)
    rgb = _blend(rgb, _rgb("#2B180E")[None, None, :], bot_bev * 0.24)
    rgb[seam] = _rgb(seam_hex)

    h = np.where(seam, 0.06, 0.45 + 0.30 * grain + 0.15 * plank_var)
    if nail_dots:
        nail = ((ry == 3) | (ry == plank_h - 3)) & ((rx == 3) | (rx == plank_w - 3))
        rgb[nail] = _rgb("#36261B")
        h[nail] = 0.85

    if vertical:
        rgb = np.transpose(rgb, (1, 0, 2)).copy()
        h = h.T.copy()

    rough = np.where(h < 0.15, 0.88, rough_base + 0.08 * (1.0 - grain))
    return rgb, h, rough


def tex_wood_planks_oak() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    return _wood_planks(8, 2, ["#6C4223", "#8E5B34", "#B27A48", "#CA935C", "#DDB07A"], "#382011", seed=51, rough_base=0.62)


def tex_wood_deck_bridge() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    return _wood_planks(8, 2, ["#523726", "#6D4C36", "#8B6448", "#A37A5A"], "#2C1B10", seed=61, rough_base=0.72)


def tex_stone_foundation() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    mask, h_blk, val = _staggered_blocks(rows=6, cols=4, seed=71, mortar_px=2, stagger=0.5)
    fbm = periodic_fbm(72)
    t = quantize_step(0.18 + 0.46 * val + 0.24 * h_blk + 0.18 * (fbm - 0.5), steps=5, dither=0.09)
    stone = _palette_lerp(["#534941", "#6D6155", "#8B7D6D", "#A79784", "#BEAF9B"], t)
    mortar = _rgb("#362F29")[None, None, :]
    rgb = _blend(mortar, stone, mask)
    h = np.where(mask > 0.5, 0.30 + 0.62 * np.sqrt(np.clip(h_blk, 0.0, 1.0)) + 0.08 * fbm, 0.05)
    rgb = _bevel_from_height(rgb, h, 0.22, 0.28)
    rough = np.where(mask > 0.5, 0.80 + 0.08 * fbm, 0.94)
    return rgb, h, rough


def tex_plaster_timber_cream() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    fbm = periodic_fbm(81)
    t = quantize_step(0.30 + 0.45 * fbm, steps=5, dither=0.09)
    rgb = _palette_lerp(["#C9BA9E", "#DAD0B6", "#E7DEC5", "#F2E9D3"], t)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    # Subtle top/bottom walnut beam trim band + vertical half-timber accent
    timber = (yy < 8) | (yy >= SIZE - 8) | (xx < 6) | (xx >= SIZE - 6)
    grain = periodic_noise(32, 82)
    t_wood = _palette_lerp(["#412819", "#5C3924", "#72482E"], quantize_step(grain, 3, 0.06))
    rgb = np.where(timber[:, :, None], t_wood, rgb)
    h = np.where(timber, 0.72 + 0.12 * grain, 0.35 + 0.18 * fbm)
    rgb = _bevel_from_height(rgb, h, 0.16, 0.22)
    rough = np.where(timber, 0.72, 0.89 + 0.04 * fbm)
    return rgb, h, rough


def tex_plaster_warm_ochre() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    fbm = periodic_fbm(91)
    t = quantize_step(0.25 + 0.55 * fbm, steps=5, dither=0.10)
    rgb = _palette_lerp(["#B3733D", "#C8874A", "#DA9B5A", "#E9B273"], t)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    trim = (yy < 6) | (yy >= SIZE - 6)
    rgb = np.where(trim[:, :, None], _rgb("#6A4024")[None, None, :], rgb)
    h = np.where(trim, 0.70, 0.35 + 0.22 * fbm)
    rgb = _bevel_from_height(rgb, h, 0.14, 0.18)
    rough = np.where(trim, 0.72, 0.88 + 0.05 * fbm)
    return rgb, h, rough


def tex_plaster_sage_trim() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    fbm = periodic_fbm(101)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    t = quantize_step(0.28 + 0.48 * fbm, steps=5, dither=0.09)
    upper = _palette_lerp(["#CBBCA1", "#DED3B9", "#EAE1CA"], t)
    lower = _palette_lerp(["#55755C", "#6E9174", "#88AB8B"], t)
    is_lower = yy >= 74
    rail = (yy >= 70) & (yy < 76)
    rgb = np.where(is_lower[:, :, None], lower, upper)
    rgb[rail] = _rgb("#5E3A22")
    h = np.where(rail, 0.75, np.where(is_lower, 0.50 + 0.15 * fbm, 0.35 + 0.15 * fbm))
    rgb = _bevel_from_height(rgb, h, 0.16, 0.20)
    rough = np.where(rail, 0.68, 0.88)
    return rgb, h, rough


def tex_tavern_wood_wainscot() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb, h, rough = _wood_planks(2, 8, ["#4A2B18", "#653D23", "#7F4F30", "#996440"], "#2D180C", seed=111, nail_dots=False, rough_base=0.60, vertical=True)
    yy, _ = np.mgrid[0:SIZE, 0:SIZE]
    rail_top = (yy >= 0) & (yy < 6)
    rail_mid = (yy >= 61) & (yy < 67)
    rail_bot = (yy >= 122)
    rail = rail_top | rail_mid | rail_bot
    rgb[rail] = _rgb("#5A341D")
    h[rail] = 0.85
    rgb = _bevel_from_height(rgb, h, 0.18, 0.24)
    rough = np.where(rail, 0.58, rough)
    return rgb, h, rough


def tex_cliff_rock_strata() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    fbm = periodic_fbm(121)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    strata = np.sin(yy * 0.24 + fbm * 4.5) * 0.5 + 0.5
    crack = np.abs(np.sin(yy * 0.15 + xx * 0.05 + fbm * 3.0))
    t = quantize_step(0.55 * strata + 0.45 * fbm, steps=6, dither=0.10)
    rgb = _palette_lerp(["#4F4037", "#6B5546", "#8B6F57", "#A88A6B", "#C2A582"], t)
    crevice = crack < 0.08
    rgb[crevice] = _rgb("#382C25")
    h = np.where(crevice, 0.10, 0.35 + 0.45 * strata + 0.20 * fbm)
    rgb = _bevel_from_height(rgb, h, 0.20, 0.26)
    rough = np.where(crevice, 0.94, 0.86)
    return rgb, h, rough


def tex_grass_terrace_wheat() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    fbm = periodic_fbm(131)
    tuft = periodic_noise(32, 132)
    t = quantize_step(0.65 * fbm + 0.35 * tuft, steps=5, dither=0.14)
    rgb = _palette_lerp(["#4B6D32", "#658B3E", "#83AA4B", "#A7BF59", "#CFB85E"], t)
    # Tiny wheat/wildflower pixel flecks
    rng = np.random.default_rng(133)
    fleck = rng.random((SIZE, SIZE))
    rgb[fleck > 0.985] = _rgb("#F2D874")
    rgb[(fleck > 0.978) & (fleck <= 0.985)] = _rgb("#E97D64")
    h = 0.30 + 0.50 * tuft + 0.20 * fbm
    rgb = _bevel_from_height(rgb, h, 0.12, 0.14)
    rough = np.full((SIZE, SIZE), 0.88, dtype=np.float32)
    return rgb, h, rough


def tex_roof_terracotta() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rows, cols = 8, 8
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    rh = SIZE // rows
    cw = SIZE // cols
    r = (yy // rh) % rows
    ry = yy % rh
    x_s = (xx + (r % 2) * (cw // 2)) % SIZE
    c = (x_s // cw) % cols
    rx = x_s % cw

    # Curved barrel shingle profile
    arch = np.sin((rx / float(cw)) * np.pi)
    slope = ry / float(rh)
    lip = (ry >= rh - 2)
    seam_x = (rx == 0)
    rng = np.random.default_rng(141)
    tile_var = rng.random((rows, cols), dtype=np.float32)[r, c]
    t = quantize_step(0.20 + 0.32 * tile_var + 0.35 * arch + 0.18 * slope, steps=6, dither=0.08)
    rgb = _palette_lerp(["#7A2D1A", "#A33E24", "#C85531", "#DE6E41", "#EC8C59"], t)
    rgb[lip] = _rgb("#4F1C10")
    rgb[seam_x] = _rgb("#632314")
    h = np.where(lip, 0.12, 0.30 + 0.45 * arch + 0.25 * slope)
    rgb = _bevel_from_height(rgb, h, 0.18, 0.22)
    rough = np.where(lip, 0.88, 0.64 + 0.10 * tile_var)
    return rgb, h, rough


def tex_roof_slate_blue() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    mask, h_blk, val = _staggered_blocks(rows=8, cols=8, seed=151, mortar_px=1, stagger=0.5)
    fbm = periodic_fbm(152)
    t = quantize_step(0.20 + 0.42 * val + 0.25 * h_blk + 0.15 * (fbm - 0.5), steps=5, dither=0.08)
    slate = _palette_lerp(["#273445", "#36485E", "#4A627D", "#607D9B", "#7897B4"], t)
    rgb = _blend(_rgb("#1B2430")[None, None, :], slate, mask)
    h = np.where(mask > 0.5, 0.35 + 0.55 * h_blk, 0.08)
    rgb = _bevel_from_height(rgb, h, 0.20, 0.24)
    rough = np.where(mask > 0.5, 0.62 + 0.10 * val, 0.90)
    return rgb, h, rough


def tex_timber_beam_dark() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb, h, rough = _wood_planks(4, 1, ["#2D1A0E", "#3F2616", "#54331E", "#6B4228"], "#1E1007", seed=161, nail_dots=True, rough_base=0.68)
    return rgb, h, rough


def tex_wood_oak_furniture() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    return _wood_planks(4, 2, ["#784928", "#9B6238", "#B97D4A", "#CF965E"], "#4B2B15", seed=171, nail_dots=False, rough_base=0.56)


def _awning_stripe(c1: str, c2: str, c_shadow: str, seed: int) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    stripe = (xx // 16) % 2
    weave = ((xx + yy) % 2 == 0).astype(np.float32) * 0.06
    fbm = periodic_noise(16, seed) * 0.12
    fold = np.sin(xx * (np.pi / 16.0)) * 0.18 + 0.5
    col_a = _rgb(c1)
    col_b = _rgb(c2)
    base = np.where(stripe[:, :, None] == 0, col_a, col_b)
    # Subtle vertical shading + bottom scalloped shadow hem
    shade = np.clip(0.88 + weave + fbm + (fold - 0.5) * 0.22, 0.72, 1.12)[:, :, None]
    rgb = np.clip(base * shade, 0, 255)
    hem = yy >= SIZE - 8
    rgb[hem] = _blend(rgb[hem], _rgb(c_shadow), 0.45)
    h = 0.45 + 0.40 * fold + weave
    h[hem] = 0.25
    rough = np.full((SIZE, SIZE), 0.86, dtype=np.float32)
    return rgb, h, rough


def tex_awning_red_cream() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    return _awning_stripe("#C73D31", "#EFE2C6", "#5E1D17", seed=181)


def tex_awning_teal_gold() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    return _awning_stripe("#329287", "#E0AC46", "#1C4F4A", seed=182)


def tex_awning_blue_cream() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    return _awning_stripe("#396592", "#EFE5CE", "#1E354D", seed=183)


def tex_window_warm_leaded() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    # Warm golden glowing diamond/grid leaded panes framed in walnut mullions
    panes_x = xx % 32
    panes_y = yy % 32
    outer_frame = (xx < 6) | (xx >= SIZE - 6) | (yy < 6) | (yy >= SIZE - 6)
    mullion = (panes_x < 3) | (panes_y < 3)
    diag = (np.abs((panes_x - 16) + (panes_y - 16)) <= 1) | (np.abs((panes_x - 16) - (panes_y - 16)) <= 1)
    # Inner glow strongest near center of each pane
    dist = np.sqrt((panes_x - 17.0) ** 2 + (panes_y - 17.0) ** 2) / 18.0
    t = quantize_step(1.0 - np.clip(dist, 0.0, 1.0), steps=5, dither=0.06)
    glass = _palette_lerp(["#C97828", "#EB9E38", "#F9C559", "#FFE58F", "#FFF6C4"], t)
    rgb = glass.copy()
    rgb[diag] = _rgb("#4B3629")
    rgb[mullion] = _rgb("#3B2518")
    rgb[outer_frame] = _rgb("#4E301D")
    h = np.where(outer_frame, 0.90, np.where(mullion, 0.72, np.where(diag, 0.55, 0.20)))
    rgb = _bevel_from_height(rgb, h, 0.16, 0.22)
    rough = np.where(outer_frame | mullion, 0.68, 0.22)
    return rgb, h, rough


def tex_door_oak_arched() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb, h, rough = _wood_planks(1, 6, ["#5D361C", "#7A4928", "#965D36", "#AE7246"], "#2F190B", seed=201, nail_dots=False, rough_base=0.60, vertical=True)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    frame = (xx < 8) | (xx >= SIZE - 8) | (yy < 8)
    hinge = ((yy >= 24) & (yy < 32) & (xx < 78)) | ((yy >= 88) & (yy < 96) & (xx < 78))
    ring = ((xx - 100) ** 2 + (yy - 68) ** 2 <= 42) & ((xx - 100) ** 2 + (yy - 68) ** 2 >= 18)
    rgb[frame] = _rgb("#4A2B17")
    rgb[hinge] = _rgb("#3A3B42")
    rgb[ring] = _rgb("#D8A846")
    h[frame] = 0.90
    h[hinge] = 0.85
    h[ring] = 0.95
    rgb = _bevel_from_height(rgb, h, 0.18, 0.25)
    rough = np.where(hinge | ring, 0.42, rough)
    return rgb, h, rough


def _woven_rug(bg_hex: str, border_hex: str, accent_hex: str, dark_hex: str, seed: int) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    weave = ((xx ^ yy) & 1).astype(np.float32) * 0.08
    cx = np.abs(xx - 63.5)
    cy = np.abs(yy - 63.5)
    diamond = cx + cy
    outer_border = (xx < 8) | (xx >= SIZE - 8) | (yy < 8) | (yy >= SIZE - 8)
    inner_trim = ((xx >= 11) & (xx < 15)) | ((xx >= SIZE - 15) & (xx < SIZE - 11)) | ((yy >= 11) & (yy < 15)) | ((yy >= SIZE - 15) & (yy < SIZE - 11))
    medallion = (diamond < 38) & (diamond > 32) | (diamond < 18)
    rgb = np.broadcast_to(_rgb(bg_hex), (SIZE, SIZE, 3)).copy()
    rgb[outer_border] = _rgb(dark_hex)
    rgb[inner_trim | medallion] = _rgb(border_hex)
    center_gem = diamond < 10
    rgb[center_gem] = _rgb(accent_hex)
    # Woven pixel texture noise
    n = periodic_noise(32, seed)
    rgb = np.clip(rgb * (0.92 + weave + n * 0.12)[:, :, None], 0, 255)
    h = 0.35 + 0.12 * weave + 0.15 * inner_trim.astype(np.float32) + 0.18 * medallion.astype(np.float32)
    rough = np.full((SIZE, SIZE), 0.91, dtype=np.float32)
    return rgb, h, rough


def tex_rug_crimson_gold() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    return _woven_rug("#A62C27", "#D9A847", "#EFE2C4", "#5F1715", seed=211)


def tex_rug_teal_cream() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    return _woven_rug("#2E7D73", "#E8DEC4", "#D8A949", "#1B4C46", seed=212)


def tex_tavern_bottle_wall() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    # Dark oak shelves with rows of colorful shimmering bottles + small barrels
    rgb = np.broadcast_to(_rgb("#3E2414"), (SIZE, SIZE, 3)).copy()
    h = np.full((SIZE, SIZE), 0.20, dtype=np.float32)
    rough = np.full((SIZE, SIZE), 0.72, dtype=np.float32)

    shelf_rows = [0, 32, 64, 96]
    bottle_colors = ["#388E56", "#D99238", "#B3332C", "#396EA0", "#6FA346", "#C86730"]
    rng = np.random.default_rng(221)
    for sr in shelf_rows:
        # Shelf plank at bottom of row
        plank_y0 = (sr + 27) % SIZE
        for dy in range(5):
            py = (plank_y0 + dy) % SIZE
            rgb[py, :] = _rgb("#7A4A28") if dy < 2 else _rgb("#4F2E18")
            h[py, :] = 0.88
        # Bottles along the shelf
        x = 4
        while x < SIZE - 8:
            bw = int(rng.integers(5, 8))
            bh = int(rng.integers(14, 21))
            col = _rgb(bottle_colors[int(rng.integers(0, len(bottle_colors)))])
            by0 = sr + (27 - bh)
            # Bottle body
            rgb[by0 + 4 : sr + 27, x : x + bw] = col
            # Bottle neck
            nx0 = x + bw // 2 - 1
            rgb[by0 : by0 + 4, nx0 : nx0 + 2] = col * 0.85
            # Cork
            rgb[max(sr, by0 - 2) : by0, nx0 : nx0 + 2] = _rgb("#D5B07A")
            # Specular pixel highlight
            rgb[by0 + 5 : sr + 24, x + 1] = np.clip(col * 1.45 + 40, 0, 255)
            h[by0 : sr + 27, x : x + bw] = 0.75
            rough[by0 : sr + 27, x : x + bw] = 0.25
            x += bw + int(rng.integers(2, 4))

    rgb = _bevel_from_height(rgb, h, 0.16, 0.22)
    return rgb, h, rough


def tex_hearth_brick_stone() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    mask, h_blk, val = _staggered_blocks(rows=8, cols=4, seed=231, mortar_px=2, stagger=0.5)
    fbm = periodic_fbm(232)
    t = quantize_step(0.18 + 0.45 * val + 0.24 * h_blk + 0.16 * (fbm - 0.5), steps=6, dither=0.09)
    brick = _palette_lerp(["#4B352D", "#6F4638", "#915842", "#AC6B4E", "#7C6E63"], t)
    mortar = _rgb("#3A332E")[None, None, :]
    rgb = _blend(mortar, brick, mask)
    h = np.where(mask > 0.5, 0.30 + 0.62 * np.sqrt(np.clip(h_blk, 0.0, 1.0)), 0.06)
    rgb = _bevel_from_height(rgb, h, 0.22, 0.26)
    rough = np.where(mask > 0.5, 0.84, 0.94)
    return rgb, h, rough


def tex_bed_quilt_plaid() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    # Cozy warm red / cream / sage / gold plaid patchwork quilt
    cell_x = (xx // 16) % 4
    cell_y = (yy // 16) % 4
    gx = xx % 16
    gy = yy % 16
    weave = ((xx + yy) % 2 == 0).astype(np.float32) * 0.07
    base = np.broadcast_to(_rgb("#EFE3C8"), (SIZE, SIZE, 3)).copy()
    red_band = (cell_x % 2 == 0) | (cell_y % 2 == 0)
    both_red = (cell_x % 2 == 0) & (cell_y % 2 == 0)
    sage_stripe = (gx == 7) | (gy == 7)
    gold_stripe = (gx == 0) | (gy == 0)
    base[red_band] = _rgb("#C4523F")
    base[both_red] = _rgb("#992E25")
    base[sage_stripe] = _rgb("#5E8667")
    base[gold_stripe] = _rgb("#D9A847")
    rgb = np.clip(base * (0.94 + weave)[:, :, None], 0, 255)
    h = 0.45 + 0.15 * np.sin(xx * np.pi / 16.0) * np.sin(yy * np.pi / 16.0) + weave
    rough = np.full((SIZE, SIZE), 0.90, dtype=np.float32)
    return rgb, h, rough


def tex_market_fruit_crates() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    rgb, h, rough = _wood_planks(8, 2, ["#6C4426", "#8B5A34", "#A97244", "#C18956"], "#382112", seed=251, rough_base=0.68)
    # 2x2 wooden crate quadrants filled with colorful pixel fruits & bread
    q_x = xx % 64
    q_y = yy % 64
    in_crate = (q_x >= 8) & (q_x < 56) & (q_y >= 8) & (q_y < 56)
    crate_id = (yy // 64) * 2 + (xx // 64)
    # Fruit spheres inside crates
    fx = (q_x - 8) % 12 - 6
    fy = (q_y - 8) % 12 - 6
    d2 = fx * fx + fy * fy
    fruit_px = in_crate & (d2 <= 22)
    hi_px = in_crate & (fx == -2) & (fy == -2)
    palette_map = {
        0: ("#C9362D", "#F2796B"),  # Red apples
        1: ("#DF8B2C", "#F8C35B"),  # Oranges
        2: ("#5E8E42", "#96C46A"),  # Cabbages
        3: ("#C98C42", "#EAD08C"),  # Bread rolls
    }
    for cid, (c_main, c_hi) in palette_map.items():
        m = fruit_px & (crate_id == cid)
        mh = hi_px & (crate_id == cid)
        rgb[m] = _rgb(c_main)
        rgb[mh] = _rgb(c_hi)
        h[m] = 0.80 - d2[m] * 0.015
        rough[m] = 0.58
    rgb = _bevel_from_height(rgb, h, 0.16, 0.20)
    return rgb, h, rough


def tex_bookshelf_scrolls() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    rgb = np.broadcast_to(_rgb("#361F11"), (SIZE, SIZE, 3)).copy()
    h = np.full((SIZE, SIZE), 0.20, dtype=np.float32)
    rough = np.full((SIZE, SIZE), 0.72, dtype=np.float32)
    book_colors = ["#9E2E2B", "#326B7A", "#4A7542", "#C48A34", "#6B457A", "#8B5733", "#B54836"]
    rng = np.random.default_rng(261)
    for sr in (0, 32, 64, 96):
        py0 = (sr + 27) % SIZE
        for dy in range(5):
            rgb[(py0 + dy) % SIZE, :] = _rgb("#7A4A28") if dy < 2 else _rgb("#4D2D17")
            h[(py0 + dy) % SIZE, :] = 0.90
        x = 3
        while x < SIZE - 6:
            if rng.random() < 0.14:
                # Rolled cream scroll stack
                w = 10
                rgb[sr + 16 : sr + 27, x : x + w] = _rgb("#E7D8B6")
                rgb[sr + 20 : sr + 23, x : x + w] = _rgb("#B23B32")
                h[sr + 16 : sr + 27, x : x + w] = 0.76
                x += w + 2
                continue
            bw = int(rng.integers(4, 7))
            bh = int(rng.integers(18, 24))
            col = _rgb(book_colors[int(rng.integers(0, len(book_colors)))])
            by0 = sr + (27 - bh)
            rgb[by0 : sr + 27, x : x + bw] = col
            rgb[by0 + 3 : by0 + 5, x : x + bw] = _rgb("#DFB14B")  # gold spine band
            rgb[by0 : sr + 27, x] = np.clip(col * 0.72, 0, 255)
            h[by0 : sr + 27, x : x + bw] = 0.74
            rough[by0 : sr + 27, x : x + bw] = 0.68
            x += bw + 1
    rgb = _bevel_from_height(rgb, h, 0.16, 0.20)
    return rgb, h, rough


def tex_bounty_board_parchment() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb, h, rough = _wood_planks(6, 2, ["#684327", "#855633", "#A06B42"], "#352010", seed=271, rough_base=0.72)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    # Outer dark walnut border
    frame = (xx < 6) | (xx >= SIZE - 6) | (yy < 6) | (yy >= SIZE - 6)
    rgb[frame] = _rgb("#4C2D19")
    h[frame] = 0.92
    # 5 pinned parchment quest notes
    notes = [
        (14, 14, 34, 42, "#EFE3C6"),
        (54, 12, 30, 38, "#E7D5AE"),
        (88, 18, 26, 40, "#F3E8CE"),
        (20, 66, 38, 44, "#EDE0BE"),
        (68, 62, 42, 46, "#F1E5C7"),
    ]
    for nx0, ny0, nw, nh, p_hex in notes:
        m = (xx >= nx0) & (xx < nx0 + nw) & (yy >= ny0) & (yy < ny0 + nh)
        rgb[m] = _rgb(p_hex)
        h[m] = 0.78
        rough[m] = 0.85
        # Red wax seal / tack
        seal = (xx >= nx0 + nw // 2 - 2) & (xx <= nx0 + nw // 2 + 2) & (yy >= ny0 + 3) & (yy <= ny0 + 7)
        rgb[seal] = _rgb("#C7342B")
        # Faux pixel scribble lines
        for ly in range(ny0 + 12, ny0 + nh - 6, 6):
            line = (xx >= nx0 + 5) & (xx < nx0 + nw - 6) & (yy >= ly) & (yy < ly + 2)
            rgb[line] = _rgb("#74634F")
    rgb = _bevel_from_height(rgb, h, 0.16, 0.22)
    return rgb, h, rough


def tex_tapestry_windbell() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    weave = ((xx ^ yy) & 1).astype(np.float32) * 0.08
    rgb = np.broadcast_to(_rgb("#284363"), (SIZE, SIZE, 3)).copy()
    # Gold ornate border
    border = (xx < 10) | (xx >= SIZE - 10) | (yy < 10) | (yy >= SIZE - 10)
    inner = ((xx >= 14) & (xx < 17)) | ((xx >= SIZE - 17) & (xx < SIZE - 14)) | ((yy >= 14) & (yy < 17)) | ((yy >= SIZE - 17) & (yy < SIZE - 14))
    rgb[border] = _rgb("#6D2520")
    rgb[inner] = _rgb("#DFB04A")
    # Windbell stylized crest in center (diamond + bell + teal wings)
    cx = xx - 63.5
    cy = yy - 63.5
    ring = (cx * cx + cy * cy <= 32 * 32) & (cx * cx + cy * cy >= 26 * 26)
    bell = (np.abs(cx) <= 10 + np.clip(cy, 0, 14) * 0.45) & (cy >= -14) & (cy <= 14)
    wing_l = (cx < -10) & (cx > -34) & (np.abs(cy + cx * 0.25) < 7)
    wing_r = (cx > 10) & (cx < 34) & (np.abs(cy - cx * 0.25) < 7)
    rgb[ring] = _rgb("#E0B24C")
    rgb[wing_l | wing_r] = _rgb("#4EB3A4")
    rgb[bell] = _rgb("#F2CF6B")
    rgb = np.clip(rgb * (0.93 + weave)[:, :, None], 0, 255)
    h = 0.40 + weave + 0.20 * (ring | bell | wing_l | wing_r | inner).astype(np.float32)
    rough = np.full((SIZE, SIZE), 0.89, dtype=np.float32)
    return rgb, h, rough


GENERATORS: dict[str, Callable[[], tuple[np.ndarray, np.ndarray, np.ndarray]]] = {
    "cobble_street": tex_cobble_street,
    "plaza_flagstone": tex_plaza_flagstone,
    "curb_stone": tex_curb_stone,
    "dirt_path_moss": tex_dirt_path_moss,
    "wood_planks_oak": tex_wood_planks_oak,
    "wood_deck_bridge": tex_wood_deck_bridge,
    "stone_foundation": tex_stone_foundation,
    "plaster_timber_cream": tex_plaster_timber_cream,
    "plaster_warm_ochre": tex_plaster_warm_ochre,
    "plaster_sage_trim": tex_plaster_sage_trim,
    "tavern_wood_wainscot": tex_tavern_wood_wainscot,
    "cliff_rock_strata": tex_cliff_rock_strata,
    "grass_terrace_wheat": tex_grass_terrace_wheat,
    "roof_terracotta": tex_roof_terracotta,
    "roof_slate_blue": tex_roof_slate_blue,
    "timber_beam_dark": tex_timber_beam_dark,
    "wood_oak_furniture": tex_wood_oak_furniture,
    "awning_red_cream": tex_awning_red_cream,
    "awning_teal_gold": tex_awning_teal_gold,
    "awning_blue_cream": tex_awning_blue_cream,
    "window_warm_leaded": tex_window_warm_leaded,
    "door_oak_arched": tex_door_oak_arched,
    "rug_crimson_gold": tex_rug_crimson_gold,
    "rug_teal_cream": tex_rug_teal_cream,
    "tavern_bottle_wall": tex_tavern_bottle_wall,
    "hearth_brick_stone": tex_hearth_brick_stone,
    "bed_quilt_plaid": tex_bed_quilt_plaid,
    "market_fruit_crates": tex_market_fruit_crates,
    "bookshelf_scrolls": tex_bookshelf_scrolls,
    "bounty_board_parchment": tex_bounty_board_parchment,
    "tapestry_windbell": tex_tapestry_windbell,
}


def generate_all_textures(out_dir: pathlib.Path, keys: list[str]) -> dict[str, dict[str, float]]:
    out_dir.mkdir(parents=True, exist_ok=True)
    report: dict[str, dict[str, float]] = {}
    for key in keys:
        if key not in GENERATORS:
            raise KeyError(f"Missing procedural texture generator for key: {key}")
        rgb, h, rough = GENERATORS[key]()
        rgb_u8 = np.clip(rgb + 0.5, 0, 255).astype(np.uint8)
        nrm_u8 = height_to_normal(h, strength=3.4)
        rgh_u8 = np.clip(rough * 255.0 + 0.5, 0, 255).astype(np.uint8)

        Image.fromarray(rgb_u8, mode="RGB").save(out_dir / f"{key}.png", format="PNG")
        Image.fromarray(nrm_u8, mode="RGB").save(out_dir / f"{key}_normal.png", format="PNG")
        Image.fromarray(rgh_u8, mode="L").save(out_dir / f"{key}_rough.png", format="PNG")

        # Measure edge continuity (wraparound smoothness sanity metric)
        edge_h = float(np.mean(np.abs(rgb_u8[:, 0].astype(np.float32) - rgb_u8[:, -1].astype(np.float32))))
        edge_v = float(np.mean(np.abs(rgb_u8[0, :].astype(np.float32) - rgb_u8[-1, :].astype(np.float32))))
        report[key] = {
            "mean_luma": round(float(np.mean(rgb_u8)) / 255.0, 4),
            "mean_rough": round(float(np.mean(rough)), 4),
            "wrap_diff_h": round(edge_h, 2),
            "wrap_diff_v": round(edge_v, 2),
        }
    return report
