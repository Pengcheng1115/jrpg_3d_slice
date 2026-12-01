#!/usr/bin/env python3
"""Master all 35 Round 25 + Round 26 HD-2D pixel PBR textures into Round 27 Next-Gen palette.

Reads (read-only) all 31 R25 + 4 R26 textures (`<k>.png`, `<k>_normal.png`, `<k>_rough.png`)
and outputs mastered, aged, pixel-crisp 128x128 PBR maps into:
  godot_project/assets/round27_nextgen/textures/

Key fixes over R26:
- Eliminates chalky white overexposure on flagstone, cobble, curb, plaster & sails.
- Eliminates zebra-striped orange/black `cliff_rock_strata` -> cohesive weathered
  sandstone-slate geological strata (`#6E5D50`, `#8B7460`, `#4B423D`) + mossy crevices.
- Tones down neon-lime grass/moss into alpine meadow-olive & warm sunlit golden grass.
- Deepens mortar/plank crevices & boosts normal depth (`1.35x` stone, `1.25x` rock/roof/wood).
- Guarantees exact `wrap_diff_h == 0.0` and `wrap_diff_v == 0.0` on all 30 repeating tiles.
"""

from __future__ import annotations

import json
import pathlib
from typing import Any

import numpy as np
from PIL import Image

TOOLS_R27 = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS_R27.parent.parent
R25_TEX_DIR = ROOT / "godot_project" / "assets" / "round25_hd2d_xc2" / "textures"
R26_TEX_DIR = ROOT / "godot_project" / "assets" / "round26_hd2d_full" / "textures"
R27_TEX_DIR = ROOT / "godot_project" / "assets" / "round27_nextgen" / "textures"

SIZE = 128

FRAMED_PANELS = {
    "bounty_board_parchment",
    "door_oak_arched",
    "tapestry_windbell",
    "window_warm_leaded",
    "stained_glass_chapel",
}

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


def _rgb(hex_str: str) -> np.ndarray:
    s = hex_str.lstrip("#")
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)], dtype=np.float32) / 255.0


def _luma(rgb_f: np.ndarray) -> np.ndarray:
    return 0.299 * rgb_f[:, :, 0] + 0.587 * rgb_f[:, :, 1] + 0.114 * rgb_f[:, :, 2]


def _periodic_noise(grid: int, seed: int, size: int = SIZE) -> np.ndarray:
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


def _periodic_fbm(seed: int, size: int = SIZE) -> np.ndarray:
    return (
        0.55 * _periodic_noise(8, seed, size)
        + 0.30 * _periodic_noise(16, seed + 101, size)
        + 0.15 * _periodic_noise(32, seed + 202, size)
    ).astype(np.float32)


def _local_mean_2d(arr: np.ndarray, radius: int, periodic: bool) -> np.ndarray:
    """Fast box filter via summed shifts; respects periodic wrap or edge clamp."""
    acc = np.zeros_like(arr, dtype=np.float32)
    cnt = 0
    if periodic:
        for dy in range(-radius, radius + 1):
            ry = np.roll(arr, dy, axis=0)
            for dx in range(-radius, radius + 1):
                acc += np.roll(ry, dx, axis=1)
                cnt += 1
    else:
        pad = np.pad(arr, radius, mode="edge")
        h, w = arr.shape[:2]
        for dy in range(-radius, radius + 1):
            y0 = radius + dy
            for dx in range(-radius, radius + 1):
                x0 = radius + dx
                acc += pad[y0 : y0 + h, x0 : x0 + w]
                cnt += 1
    return acc / float(cnt)


def _darken_crevices(
    rgb_f: np.ndarray,
    periodic: bool,
    strength: float = 0.36,
    radius: int = 3,
    cool_tint: tuple[float, float, float] = (0.94, 0.95, 1.00),
) -> np.ndarray:
    """Amplify local luminance valleys (mortar/plank crevices) without blurring pixels."""
    lum = _luma(rgb_f)
    local_avg = _local_mean_2d(lum, radius=radius, periodic=periodic)
    valley = np.clip((local_avg - lum) / np.maximum(local_avg, 0.08), 0.0, 1.0)
    # Also catch very dark pre-existing mortar pixels
    deep = np.clip((0.28 - lum) * 2.2, 0.0, 1.0)
    crev = np.maximum(valley, deep * 0.55)
    darken = (1.0 - strength * crev)[:, :, None]
    tint = np.array(cool_tint, dtype=np.float32)[None, None, :]
    out = rgb_f * darken * (1.0 - crev[:, :, None] * (1.0 - tint) * 0.5)
    return np.clip(out, 0.0, 1.0)


def _soft_highlight_knee(rgb_f: np.ndarray, scale: float, knee: float = 0.64, knee_slope: float = 0.48) -> np.ndarray:
    """Darken overall exposure and gently roll off chalky white highlights above knee."""
    scaled = rgb_f * scale
    lum = _luma(scaled)
    over = np.maximum(0.0, lum - knee)
    target_lum = np.where(lum > knee, knee + over * knee_slope, lum)
    ratio = np.where(lum > 1e-4, target_lum / np.maximum(lum, 1e-4), 1.0)
    return np.clip(scaled * ratio[:, :, None], 0.0, 1.0)


def _adjust_saturation(rgb_f: np.ndarray, sat_scale: float) -> np.ndarray:
    lum = _luma(rgb_f)[:, :, None]
    return np.clip(lum + (rgb_f - lum) * sat_scale, 0.0, 1.0)


def _quantize_crisp(rgb_f: np.ndarray, colors: int = 56) -> np.ndarray:
    u8 = np.clip(rgb_f * 255.0 + 0.5, 0, 255).astype(np.uint8)
    im = Image.fromarray(u8, mode="RGB")
    q = im.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    return np.array(q, dtype=np.float32) / 255.0


def _enforce_zero_wrap_diff(rgb_u8: np.ndarray) -> np.ndarray:
    out = rgb_u8.copy()
    avg_lr = ((out[:, 0].astype(np.int32) + out[:, -1].astype(np.int32)) // 2).astype(np.uint8)
    out[:, 0] = avg_lr
    out[:, -1] = avg_lr
    avg_tb = ((out[0, :].astype(np.int32) + out[-1, :].astype(np.int32)) // 2).astype(np.uint8)
    out[0, :] = avg_tb
    out[-1, :] = avg_tb
    return out


def _compute_sobel_normal(height: np.ndarray, strength: float, periodic: bool) -> np.ndarray:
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
    dhdy_img = ((bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)) * 0.25

    nx = -dhdx * strength
    ny = dhdy_img * strength
    nz = np.ones_like(h, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm = np.stack([(nx * inv_len) * 0.5 + 0.5, (ny * inv_len) * 0.5 + 0.5, (nz * inv_len) * 0.5 + 0.5], axis=-1)
    nrm_u8 = np.clip(nrm * 255.0 + 0.5, 0, 255).astype(np.uint8)
    if periodic:
        nrm_u8 = _enforce_zero_wrap_diff(nrm_u8)
    return nrm_u8


def _height_from_albedo(rgb_f: np.ndarray, periodic: bool) -> np.ndarray:
    lum = _luma(rgb_f)
    local_avg = _local_mean_2d(lum, radius=3, periodic=periodic)
    valley = np.clip((local_avg - lum) / np.maximum(local_avg, 0.10), 0.0, 1.0)
    deep = np.clip((0.26 - lum) * 2.4, 0.0, 1.0)
    return np.clip(lum * 0.80 + 0.18 - valley * 0.36 - deep * 0.22, 0.0, 1.0)


# ---------------------------------------------------------------------------
# Dedicated Next-Gen Geological Cliff Strata Generator (Eliminates Zebra Look)
# ---------------------------------------------------------------------------

def _build_master_cliff_strata() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Cohesive weathered warm sandstone-slate geological strata (#4B423D / #6E5D50 / #8B7460) without brick patterns."""
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)

    fbm_low = _periodic_fbm(711)
    fbm_mid = _periodic_noise(16, 712)
    fbm_fine = _periodic_noise(32, 713)
    fbm_moss = _periodic_noise(16, 714)
    fbm_shear = _periodic_noise(8, 741)

    # Organic undulating geological strata layers (no rectangular brick columns)
    warp_y = (fbm_low - 0.5) * 8.5 + (fbm_mid - 0.5) * 3.2
    y_eff = (yy + warp_y) % SIZE

    bed_edges = np.array([0, 10, 23, 34, 49, 61, 75, 88, 102, 114, 128], dtype=np.float32)
    n_beds = len(bed_edges) - 1
    bed_idx = np.zeros((SIZE, SIZE), dtype=np.int32)
    bed_local = np.zeros((SIZE, SIZE), dtype=np.float32)
    for bi in range(n_beds):
        y0, y1 = bed_edges[bi], bed_edges[bi + 1]
        m = (y_eff >= y0) & (y_eff < y1)
        bed_idx[m] = bi
        bed_local[m] = (y_eff[m] - y0) / max(1.0, y1 - y0)

    rng = np.random.default_rng(725)
    bed_tones = rng.uniform(0.32, 0.72, size=n_beds).astype(np.float32)

    # Diagonal rock cleavage & irregular natural cracks instead of vertical brick joints
    shear_coord = (xx * 0.85 + yy * 0.55 + (fbm_shear - 0.5) * 14.0) % SIZE
    diag_crack = (np.abs((shear_coord % 32.0) - 16.0) < 1.1) & (fbm_mid > 0.52)

    # Softened narrow horizontal strata seams (no harsh black brick grid)
    horiz_seam = (bed_local < 0.08) & (fbm_fine > 0.24)
    fissure = horiz_seam | diag_crack

    shelf_bevel = np.clip(1.0 - np.abs(bed_local - 0.24) * 3.4, 0.0, 1.0) * 0.14
    rock_t = (
        bed_tones[bed_idx] * 0.42
        + (fbm_low - 0.5) * 0.34
        + (fbm_mid - 0.5) * 0.24
        + (fbm_fine - 0.5) * 0.14
        + shelf_bevel
    )
    rock_t = np.where(fissure, rock_t * 0.62 - 0.07, rock_t)
    rock_t = np.clip(rock_t, 0.0, 1.0)

    bayer = _tile_bayer()
    rock_q = np.floor(np.clip(rock_t + bayer * 0.05, 0.0, 1.0) * 6.0 + 0.5) / 6.0

    stops = [
        _rgb("#4B423D"),
        _rgb("#5A4E45"),
        _rgb("#6E5D50"),
        _rgb("#7A6757"),
        _rgb("#8B7460"),
        _rgb("#967E69"),
    ]
    idx_f = np.clip(rock_q, 0.0, 0.9999) * (len(stops) - 1)
    i0 = np.floor(idx_f).astype(np.int32)
    frac = (idx_f - i0)[:, :, None]
    pal = np.stack(stops, axis=0)
    rgb_f = pal[i0] * (1.0 - frac) + pal[np.minimum(i0 + 1, len(stops) - 1)] * frac

    moss_speck = (horiz_seam | (bed_local < 0.18)) & (fbm_moss > 0.67) & (fbm_fine > 0.42)
    moss_dark = _rgb("#46553B")
    moss_light = _rgb("#5E6E47")
    moss_col = np.where((fbm_fine > 0.62)[:, :, None], moss_light[None, None, :], moss_dark[None, None, :])
    rgb_f = np.where(moss_speck[:, :, None], rgb_f * 0.38 + moss_col * 0.62, rgb_f)

    height = np.where(
        fissure,
        0.20 + 0.10 * fbm_fine,
        0.42 + 0.40 * rock_q + 0.10 * shelf_bevel + 0.08 * fbm_fine,
    )
    rgb_u8 = _enforce_zero_wrap_diff(np.clip(rgb_f * 255.0 + 0.5, 0, 255).astype(np.uint8))
    nrm_u8 = _compute_sobel_normal(height, strength=3.65, periodic=True)

    rough = np.where(fissure, 0.93, 0.87 - 0.15 * rock_q)
    rough = np.where(moss_speck, 0.86, rough)
    rgh_u8 = np.clip(rough * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return rgb_u8, nrm_u8, rgh_u8


# ---------------------------------------------------------------------------
# Per-Category Mastering Rules (All 35 R25 + R26 Textures)
# ---------------------------------------------------------------------------

def _master_stone(key: str, rgb_f: np.ndarray, rgh_f: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    if key == "plaza_flagstone":
        out = _soft_highlight_knee(rgb_f, scale=0.77, knee=0.58, knee_slope=0.46)
        out = _adjust_saturation(out, 0.86)
        out *= np.array([1.01, 0.99, 0.95], dtype=np.float32)[None, None, :]
        out = _darken_crevices(out, periodic=True, strength=0.46, radius=3)
        out = _quantize_crisp(out, colors=56)
        nrm_strength = 3.3 * 1.35
        rgh_out = np.clip(rgh_f * 1.04 + 0.03, 0.45, 0.96)
    elif key == "cobble_street":
        out = _soft_highlight_knee(rgb_f, scale=0.80, knee=0.56, knee_slope=0.48)
        out = _adjust_saturation(out, 0.82)
        out *= np.array([0.99, 0.98, 0.97], dtype=np.float32)[None, None, :]
        out = _darken_crevices(out, periodic=True, strength=0.48, radius=3)
        out = _quantize_crisp(out, colors=56)
        nrm_strength = 3.3 * 1.35
        rgh_out = np.clip(rgh_f * 1.03 + 0.02, 0.48, 0.96)
    elif key == "curb_stone":
        out = _soft_highlight_knee(rgb_f, scale=0.82, knee=0.58, knee_slope=0.48)
        out = _adjust_saturation(out, 0.80)
        out *= np.array([0.99, 0.99, 1.01], dtype=np.float32)[None, None, :]
        out = _darken_crevices(out, periodic=True, strength=0.44, radius=3)
        out = _quantize_crisp(out, colors=52)
        nrm_strength = 3.3 * 1.35
        rgh_out = np.clip(rgh_f * 1.02 + 0.02, 0.48, 0.96)
    elif key == "stone_foundation":
        out = _soft_highlight_knee(rgb_f, scale=0.84, knee=0.58, knee_slope=0.50)
        out = _adjust_saturation(out, 0.78)
        out *= np.array([0.98, 0.99, 1.03], dtype=np.float32)[None, None, :]
        out = _darken_crevices(out, periodic=True, strength=0.45, radius=3)
        out = _quantize_crisp(out, colors=52)
        nrm_strength = 3.3 * 1.35
        rgh_out = np.clip(rgh_f * 1.02 + 0.02, 0.50, 0.96)
    elif key == "hearth_brick_stone":
        out = _soft_highlight_knee(rgb_f, scale=0.84, knee=0.54, knee_slope=0.52)
        out = _adjust_saturation(out, 0.88)
        out = _darken_crevices(out, periodic=True, strength=0.46, radius=3)
        out = _quantize_crisp(out, colors=48)
        nrm_strength = 3.3 * 1.35
        rgh_out = np.clip(rgh_f * 1.04 + 0.03, 0.54, 0.96)
    else:  # water_stone_moss
        out = _soft_highlight_knee(rgb_f, scale=0.80, knee=0.56, knee_slope=0.48)
        out = _adjust_saturation(out, 0.88)
        out *= np.array([0.96, 1.00, 0.98], dtype=np.float32)[None, None, :]
        out = _darken_crevices(out, periodic=True, strength=0.45, radius=3)
        out = _quantize_crisp(out, colors=52)
        nrm_strength = 3.3 * 1.35
        rgh_out = np.clip(rgh_f * 0.92, 0.36, 0.90)

    height = _height_from_albedo(out, periodic=True)
    rgb_u8 = _enforce_zero_wrap_diff(np.clip(out * 255.0 + 0.5, 0, 255).astype(np.uint8))
    nrm_u8 = _compute_sobel_normal(height, strength=nrm_strength, periodic=True)
    rgh_u8 = np.clip(rgh_out * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return rgb_u8, nrm_u8, rgh_u8


def _master_plaster(key: str, rgb_f: np.ndarray, rgh_f: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    fbm_age = _periodic_fbm(901 if key == "plaster_timber_cream" else 902)
    age_mod = (0.94 + 0.09 * fbm_age)[:, :, None]

    if key == "plaster_timber_cream":
        out = _soft_highlight_knee(rgb_f, scale=0.84, knee=0.66, knee_slope=0.52)
        out *= np.array([1.01, 0.99, 0.94], dtype=np.float32)[None, None, :]
        out *= age_mod
        out = _darken_crevices(out, periodic=True, strength=0.38, radius=3)
    elif key == "plaster_warm_ochre":
        out = _soft_highlight_knee(rgb_f, scale=0.82, knee=0.62, knee_slope=0.50)
        out = _adjust_saturation(out, 0.88)
        out *= np.array([1.00, 0.98, 0.96], dtype=np.float32)[None, None, :]
        out *= age_mod
        out = _darken_crevices(out, periodic=True, strength=0.34, radius=3)
    else:  # plaster_sage_trim
        out = _soft_highlight_knee(rgb_f, scale=0.85, knee=0.64, knee_slope=0.50)
        out = _adjust_saturation(out, 0.86)
        out *= age_mod
        out = _darken_crevices(out, periodic=True, strength=0.40, radius=3)

    out = _quantize_crisp(out, colors=56)
    height = _height_from_albedo(out, periodic=True)
    rgb_u8 = _enforce_zero_wrap_diff(np.clip(out * 255.0 + 0.5, 0, 255).astype(np.uint8))
    nrm_u8 = _compute_sobel_normal(height, strength=2.45, periodic=True)
    rgh_u8 = np.clip(np.clip(rgh_f * 1.03 + 0.02, 0.62, 0.95) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return rgb_u8, nrm_u8, rgh_u8


def _master_foliage(key: str, rgb_f: np.ndarray, rgh_f: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    if key == "grass_terrace_wheat":
        # Remap neon yellow-green into alpine meadow-olive & sunlit golden grass
        r, g, b = rgb_f[:, :, 0], rgb_f[:, :, 1], rgb_f[:, :, 2]
        lum = _luma(rgb_f)
        new_r = np.clip(r * 0.62 + g * 0.08, 0.0, 1.0)
        new_g = np.clip(g * 0.76 + r * 0.05, 0.0, 1.0)
        new_b = np.clip(b * 1.15 + lum * 0.14, 0.0, 1.0)
        out = np.stack([new_r, new_g, new_b], axis=-1)
        out = _soft_highlight_knee(out, scale=0.88, knee=0.52, knee_slope=0.50)
        out = _adjust_saturation(out, 0.84)
        out = _darken_crevices(out, periodic=True, strength=0.38, radius=2)
    else:  # dirt_path_moss
        # Earthy worn trail loam + muted alpine moss patches
        r, g, b = rgb_f[:, :, 0], rgb_f[:, :, 1], rgb_f[:, :, 2]
        moss_mask = np.clip((g - r * 0.86) * 3.5, 0.0, 1.0)
        out = _soft_highlight_knee(rgb_f, scale=0.80, knee=0.56, knee_slope=0.50)
        out = _adjust_saturation(out, 0.80)
        moss_tone = _rgb("#5A6E40")[None, None, :]
        out = out * (1.0 - moss_mask[:, :, None] * 0.35) + moss_tone * (moss_mask[:, :, None] * 0.35)
        out = _darken_crevices(out, periodic=True, strength=0.40, radius=3)

    out = _quantize_crisp(out, colors=52)
    height = _height_from_albedo(out, periodic=True)
    rgb_u8 = _enforce_zero_wrap_diff(np.clip(out * 255.0 + 0.5, 0, 255).astype(np.uint8))
    nrm_u8 = _compute_sobel_normal(height, strength=3.3 * 1.25, periodic=True)
    rgh_u8 = np.clip(np.clip(rgh_f * 1.03, 0.68, 0.96) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return rgb_u8, nrm_u8, rgh_u8


def _master_roof_or_wood(key: str, rgb_f: np.ndarray, rgh_f: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    if key == "roof_terracotta":
        out = _soft_highlight_knee(rgb_f, scale=0.80, knee=0.54, knee_slope=0.48)
        out = _adjust_saturation(out, 0.82)
        out *= np.array([0.99, 0.96, 0.96], dtype=np.float32)[None, None, :]
        out = _darken_crevices(out, periodic=True, strength=0.48, radius=3)
        nrm_strength = 3.3 * 1.28
        rgh_out = np.clip(rgh_f * 1.03 + 0.02, 0.56, 0.96)
    elif key == "roof_slate_blue":
        out = _soft_highlight_knee(rgb_f, scale=0.84, knee=0.54, knee_slope=0.50)
        out = _adjust_saturation(out, 0.92)
        out *= np.array([0.94, 0.97, 1.03], dtype=np.float32)[None, None, :]
        out = _darken_crevices(out, periodic=True, strength=0.48, radius=3)
        nrm_strength = 3.3 * 1.28
        rgh_out = np.clip(rgh_f * 0.98, 0.48, 0.92)
    elif key in ("wood_oak_furniture", "wood_planks_oak"):
        out = _soft_highlight_knee(rgb_f, scale=0.76, knee=0.52, knee_slope=0.48)
        out = _adjust_saturation(out, 0.82)
        out *= np.array([0.99, 0.97, 0.96], dtype=np.float32)[None, None, :]
        out = _darken_crevices(out, periodic=True, strength=0.48, radius=3)
        nrm_strength = 3.3 * 1.25
        rgh_out = np.clip(rgh_f * 0.96, 0.46, 0.88)
    elif key == "timber_beam_dark":
        out = _soft_highlight_knee(rgb_f, scale=0.86, knee=0.45, knee_slope=0.55)
        out = _adjust_saturation(out, 0.88)
        out = _darken_crevices(out, periodic=True, strength=0.42, radius=3)
        nrm_strength = 3.3 * 1.25
        rgh_out = np.clip(rgh_f * 1.02, 0.58, 0.92)
    elif key == "harbor_wood_pier":
        out = _soft_highlight_knee(rgb_f, scale=0.82, knee=0.54, knee_slope=0.50)
        out = _adjust_saturation(out, 0.84)
        out *= np.array([0.97, 0.98, 1.01], dtype=np.float32)[None, None, :]
        out = _darken_crevices(out, periodic=True, strength=0.46, radius=3)
        nrm_strength = 3.3 * 1.25
        rgh_out = np.clip(rgh_f * 0.94, 0.48, 0.88)
    elif key == "wood_deck_bridge":
        out = _soft_highlight_knee(rgb_f, scale=0.81, knee=0.54, knee_slope=0.48)
        out = _adjust_saturation(out, 0.84)
        out = _darken_crevices(out, periodic=True, strength=0.46, radius=3)
        nrm_strength = 3.3 * 1.25
        rgh_out = np.clip(rgh_f * 1.02, 0.54, 0.90)
    else:  # tavern_wood_wainscot
        out = _soft_highlight_knee(rgb_f, scale=0.84, knee=0.50, knee_slope=0.52)
        out = _adjust_saturation(out, 0.88)
        out = _darken_crevices(out, periodic=True, strength=0.44, radius=3)
        nrm_strength = 3.3 * 1.25
        rgh_out = np.clip(rgh_f * 0.94, 0.46, 0.86)

    out = _quantize_crisp(out, colors=52)
    height = _height_from_albedo(out, periodic=True)
    rgb_u8 = _enforce_zero_wrap_diff(np.clip(out * 255.0 + 0.5, 0, 255).astype(np.uint8))
    nrm_u8 = _compute_sobel_normal(height, strength=nrm_strength, periodic=True)
    rgh_u8 = np.clip(rgh_out * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return rgb_u8, nrm_u8, rgh_u8


def _master_remaining(key: str, rgb_f: np.ndarray, rgh_f: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    periodic = key not in FRAMED_PANELS

    if key == "sail_cloth_cream":
        out = _soft_highlight_knee(rgb_f, scale=0.86, knee=0.64, knee_slope=0.52)
        out = _adjust_saturation(out, 0.92)
        out = _darken_crevices(out, periodic=True, strength=0.22, radius=3)
    elif key in ("awning_red_cream", "awning_teal_gold", "awning_blue_cream"):
        out = _soft_highlight_knee(rgb_f, scale=0.86, knee=0.62, knee_slope=0.50)
        out = _adjust_saturation(out, 0.90)
        out = _darken_crevices(out, periodic=True, strength=0.26, radius=3)
    elif key in ("window_warm_leaded", "stained_glass_chapel"):
        # Keep glowing leaded glass luminous while softening extreme white clipping & deepening mullions
        out = _soft_highlight_knee(rgb_f, scale=0.95, knee=0.72, knee_slope=0.65)
        out = _adjust_saturation(out, 0.96)
        out = _darken_crevices(out, periodic=False, strength=0.28, radius=2)
    elif key in ("bounty_board_parchment", "door_oak_arched", "tapestry_windbell"):
        out = _soft_highlight_knee(rgb_f, scale=0.90, knee=0.62, knee_slope=0.56)
        out = _adjust_saturation(out, 0.92)
        out = _darken_crevices(out, periodic=False, strength=0.30, radius=3)
    else:
        # rug_*, bed_quilt_plaid, market_fruit_crates, bookshelf_scrolls, tavern_bottle_wall
        out = _soft_highlight_knee(rgb_f, scale=0.89, knee=0.60, knee_slope=0.54)
        out = _adjust_saturation(out, 0.90)
        out = _darken_crevices(out, periodic=periodic, strength=0.30, radius=3)

    out = _quantize_crisp(out, colors=56)
    height = _height_from_albedo(out, periodic=periodic)
    nrm_strength = 2.4 if key in ("sail_cloth_cream", "awning_red_cream", "awning_teal_gold", "awning_blue_cream") else 3.4
    rgb_u8 = np.clip(out * 255.0 + 0.5, 0, 255).astype(np.uint8)
    if periodic:
        rgb_u8 = _enforce_zero_wrap_diff(rgb_u8)
    nrm_u8 = _compute_sobel_normal(height, strength=nrm_strength, periodic=periodic)
    rgh_u8 = np.clip(np.clip(rgh_f, 0.16, 0.96) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return rgb_u8, nrm_u8, rgh_u8


def master_all_textures() -> dict[str, Any]:
    R27_TEX_DIR.mkdir(parents=True, exist_ok=True)

    sources: dict[str, pathlib.Path] = {}
    for d in (R25_TEX_DIR, R26_TEX_DIR):
        for p in sorted(d.glob("*.png")):
            if p.stem.endswith("_normal") or p.stem.endswith("_rough"):
                continue
            sources[p.stem] = d

    stone_keys = {
        "plaza_flagstone",
        "cobble_street",
        "curb_stone",
        "stone_foundation",
        "hearth_brick_stone",
        "water_stone_moss",
    }
    plaster_keys = {"plaster_timber_cream", "plaster_warm_ochre", "plaster_sage_trim"}
    foliage_keys = {"grass_terrace_wheat", "dirt_path_moss"}
    roof_wood_keys = {
        "roof_terracotta",
        "roof_slate_blue",
        "wood_oak_furniture",
        "wood_planks_oak",
        "timber_beam_dark",
        "harbor_wood_pier",
        "wood_deck_bridge",
        "tavern_wood_wainscot",
    }

    report: dict[str, Any] = {}
    for key in sorted(sources.keys()):
        src_dir = sources[key]
        rgb_in = np.array(Image.open(src_dir / f"{key}.png").convert("RGB"), dtype=np.float32) / 255.0
        rgh_in = np.array(Image.open(src_dir / f"{key}_rough.png").convert("L"), dtype=np.float32) / 255.0

        if key == "cliff_rock_strata":
            rgb_u8, nrm_u8, rgh_u8 = _build_master_cliff_strata()
        elif key in stone_keys:
            rgb_u8, nrm_u8, rgh_u8 = _master_stone(key, rgb_in, rgh_in)
        elif key in plaster_keys:
            rgb_u8, nrm_u8, rgh_u8 = _master_plaster(key, rgb_in, rgh_in)
        elif key in foliage_keys:
            rgb_u8, nrm_u8, rgh_u8 = _master_foliage(key, rgb_in, rgh_in)
        elif key in roof_wood_keys:
            rgb_u8, nrm_u8, rgh_u8 = _master_roof_or_wood(key, rgb_in, rgh_in)
        else:
            rgb_u8, nrm_u8, rgh_u8 = _master_remaining(key, rgb_in, rgh_in)

        Image.fromarray(rgb_u8, mode="RGB").save(R27_TEX_DIR / f"{key}.png", format="PNG")
        Image.fromarray(nrm_u8, mode="RGB").save(R27_TEX_DIR / f"{key}_normal.png", format="PNG")
        Image.fromarray(rgh_u8, mode="L").save(R27_TEX_DIR / f"{key}_rough.png", format="PNG")

        eh = float(np.mean(np.abs(rgb_u8[:, 0].astype(np.float32) - rgb_u8[:, -1].astype(np.float32))))
        ev = float(np.mean(np.abs(rgb_u8[0, :].astype(np.float32) - rgb_u8[-1, :].astype(np.float32))))
        report[key] = {
            "framed": key in FRAMED_PANELS,
            "mean_rgb": [round(float(v), 1) for v in rgb_u8.mean(axis=(0, 1))],
            "p98_rgb": [int(v) for v in np.percentile(rgb_u8, 98, axis=(0, 1))],
            "mean_rough": round(float(np.mean(rgh_u8)) / 255.0, 3),
            "wrap_diff_h": round(eh, 2),
            "wrap_diff_v": round(ev, 2),
        }

    return report


def main() -> None:
    report = master_all_textures()
    total_pngs = len(list(R27_TEX_DIR.glob("*.png")))
    repeating_bad = [
        k for k, v in report.items() if not v["framed"] and (v["wrap_diff_h"] > 0.0 or v["wrap_diff_v"] > 0.0)
    ]
    print(f"Mastered {len(report)} texture sets ({total_pngs} PNGs) -> {R27_TEX_DIR}")
    print(f"Repeating tile seam errors: {len(repeating_bad)} ({repeating_bad})")
    for key in [
        "cliff_rock_strata",
        "plaza_flagstone",
        "cobble_street",
        "plaster_timber_cream",
        "plaster_warm_ochre",
        "grass_terrace_wheat",
        "roof_terracotta",
        "wood_oak_furniture",
        "water_stone_moss",
    ]:
        if key in report:
            print(f"  {key:24s} -> {json.dumps(report[key])}")
    if len(report) != 35 or total_pngs != 105 or repeating_bad:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
