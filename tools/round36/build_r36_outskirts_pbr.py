#!/usr/bin/env python3
"""Build Round 36 1K CC0 Outskirts Battlefield PBR Pack & Scorch Crater Decal.

Reuses real local CC0 1K Poly Haven scans from:
  C:/Users/82362/.gemini/antigravity/scratch/medieval_hd2d_tactics/tools/r3/polyhaven_cache/

Outputs into `godot_project/assets/round36_battle_cinema/textures/`:
  6 seamless 1024x1024 RGBA8 triplets (<name>.png, <name>_normal.png, <name>_rough.png)
  matching R33 `r33_world_relief.gdshader` channel packing:
    * rough.png channels: R = Roughness, G = Height [0..255], B = CavityAO [95..255], A = ModeFlag
      - A = 128: stochastic grass / dirt (`r36_outskirts_meadow_grass`, `r36_outskirts_dirt_edge`)
      - A = 200: 2-step steep parallax stone / ruin / cliff (`r36_outskirts_cobble_road`,
        `r36_ruins_flagstone_weathered`, `r36_ruins_carved_stone`, `r36_outskirts_cliff_rock`)
  1 feathered impact decal (`512x512` RGBA8):
    * `r36_scorch_crater_decal.png` (derived from `burned_ground_01`)
  Attribution document:
    * `CC0_TEXTURE_SOURCES.md`
  QA contact sheet (2x2 tiled seamless check + normal/rough previews):
    * `deliverables/round36/qa/r36_outskirts_pbr_qa.png`
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path
from typing import Any, Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
PH_CACHE = Path(r"C:\Users\82362\.gemini\antigravity\scratch\medieval_hd2d_tactics\tools\r3\polyhaven_cache")
OUT_DIR = REPO_ROOT / "godot_project" / "assets" / "round36_battle_cinema" / "textures"
QA_DIR = REPO_ROOT / "deliverables" / "round36" / "qa"
QA_SHEET_PATH = QA_DIR / "r36_outskirts_pbr_qa.png"
SOURCES_MD_PATH = OUT_DIR / "CC0_TEXTURE_SOURCES.md"

TEX_SIZE = 1024
DECAL_SIZE = 512
GRASS_ALPHA_FLAG = 128
STONE_ALPHA_FLAG = 200


# ---------------------------------------------------------------------------
# Periodic Signal Processing & Poly Haven Loaders
# ---------------------------------------------------------------------------

def _toroidal_gaussian(arr: np.ndarray, sigma: float) -> np.ndarray:
    """Apply periodic 2D Gaussian smoothing via FFT on a seamless torus."""
    if sigma <= 0.0:
        return arr.astype(np.float32, copy=True)
    h, w = arr.shape[:2]
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    kernel = np.exp(-2.0 * (np.pi ** 2) * (sigma ** 2) * (fx ** 2 + fy ** 2))
    if arr.ndim == 2:
        return np.fft.ifft2(np.fft.fft2(arr.astype(np.float64)) * kernel).real.astype(np.float32)
    out = np.empty_like(arr, dtype=np.float32)
    for c in range(arr.shape[2]):
        out[:, :, c] = np.fft.ifft2(np.fft.fft2(arr[:, :, c].astype(np.float64)) * kernel).real.astype(np.float32)
    return out


def _toroidal_gaussian_1d(vec: np.ndarray, sigma: float) -> np.ndarray:
    if sigma <= 0.0:
        return vec.astype(np.float32, copy=True)
    freq = np.fft.fftfreq(vec.shape[0])
    kernel = np.exp(-2.0 * (np.pi ** 2) * (sigma ** 2) * (freq ** 2))
    return np.fft.ifft(np.fft.fft(vec.astype(np.float64)) * kernel).real.astype(np.float32)


def _toroidal_grad(h_map: np.ndarray) -> Tuple[np.ndarray, np.ndarray]:
    """Periodic Scharr central gradients (dh/dx, dh/dy_down)."""
    hx = (
        3.0 * (np.roll(np.roll(h_map, -1, axis=1), -1, axis=0) - np.roll(np.roll(h_map, 1, axis=1), -1, axis=0))
        + 10.0 * (np.roll(h_map, -1, axis=1) - np.roll(h_map, 1, axis=1))
        + 3.0 * (np.roll(np.roll(h_map, -1, axis=1), 1, axis=0) - np.roll(np.roll(h_map, 1, axis=1), 1, axis=0))
    ) / 32.0
    hy = (
        3.0 * (np.roll(np.roll(h_map, -1, axis=0), -1, axis=1) - np.roll(np.roll(h_map, 1, axis=0), -1, axis=1))
        + 10.0 * (np.roll(h_map, -1, axis=0) - np.roll(h_map, 1, axis=0))
        + 3.0 * (np.roll(np.roll(h_map, -1, axis=0), 1, axis=1) - np.roll(np.roll(h_map, 1, axis=0), 1, axis=1))
    ) / 32.0
    return hx.astype(np.float32), hy.astype(np.float32)


def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return (t * t * (3.0 - 2.0 * t)).astype(np.float32)


def _luma(rgb_f: np.ndarray) -> np.ndarray:
    return (0.299 * rgb_f[:, :, 0] + 0.587 * rgb_f[:, :, 1] + 0.114 * rgb_f[:, :, 2]).astype(np.float32)


def _periodic_fbm(size: int, octaves: Tuple[Tuple[int, float], ...], seed: int) -> np.ndarray:
    """Generate smooth seamless periodic multi-octave value noise in [0..1]."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    wsum = 0.0
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    for freq, w in octaves:
        grid = rng.random((freq, freq), dtype=np.float32)
        gx = (xx / float(size)) * float(freq)
        gy = (yy / float(size)) * float(freq)
        ix = np.floor(gx).astype(np.int32)
        iy = np.floor(gy).astype(np.int32)
        fx = gx - ix
        fy = gy - iy
        ux = fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
        uy = fy * fy * fy * (fy * (fy * 6.0 - 15.0) + 10.0)
        x0, x1 = ix % freq, (ix + 1) % freq
        y0, y1 = iy % freq, (iy + 1) % freq
        val = (grid[y0, x0] * (1.0 - ux) + grid[y0, x1] * ux) * (1.0 - uy) + (
            grid[y1, x0] * (1.0 - ux) + grid[y1, x1] * ux
        ) * uy
        acc += val * w
        wsum += w
    return (acc / max(wsum, 1e-6)).astype(np.float32)


def _make_seamless_periodic(arr_f: np.ndarray, band_frac: float = 0.14) -> np.ndarray:
    """Equalize low-frequency brightness via periodic 2D FFT (no half-shift ghosting seams)."""
    del band_frac
    h, w = arr_f.shape[:2]
    is_2d = arr_f.ndim == 2
    x = arr_f[:, :, None].astype(np.float32) if is_2d else arr_f.astype(np.float32)
    lp = _toroidal_gaussian(x, sigma=max(32.0, w / 14.0))
    mean_v = np.mean(x, axis=(0, 1), keepdims=True)
    detrended = np.clip(x - 0.30 * (lp - mean_v), 0.0, 1.0)
    return detrended[:, :, 0] if is_2d else detrended


def _make_seamless_edge_blend(arr_f: np.ndarray, band_px: int = 28) -> np.ndarray:
    """Keep natively seamless Poly Haven masonry scans crisp without mirror-fold creases."""
    del band_px
    return np.clip(arr_f, 0.0, 1.0).astype(np.float32)


def _open_gray_f32(path: Path) -> np.ndarray:
    im = Image.open(path)
    arr = np.asarray(im)
    if arr.ndim == 3:
        arr = arr[:, :, 0]
    if arr.dtype == np.uint16 or arr.dtype in (np.int32, np.uint32) or float(arr.max()) > 255.0:
        return np.clip(arr.astype(np.float32) / 65535.0, 0.0, 1.0)
    if arr.dtype in (np.float32, np.float64):
        scale = 1.0 if float(arr.max()) <= 1.05 else 1.0 / 255.0
        return np.clip(arr.astype(np.float32) * scale, 0.0, 1.0)
    return np.clip(arr.astype(np.float32) / 255.0, 0.0, 1.0)


def _load_ph(asset_id: str, force_seamless: bool = False) -> Dict[str, np.ndarray]:
    """Load 1K Poly Haven diffuse, OpenGL normal, rough, ao (and optional disp) as float32 [0..1]."""
    d = PH_CACHE / asset_id
    alb = np.asarray(Image.open(d / f"{asset_id}_diffuse_1k.png").convert("RGB"), dtype=np.float32) / 255.0
    nrm = np.asarray(Image.open(d / f"{asset_id}_nor_gl_1k.png").convert("RGB"), dtype=np.float32) / 255.0
    rgh = _open_gray_f32(d / f"{asset_id}_rough_1k.png")
    ao = _open_gray_f32(d / f"{asset_id}_ao_1k.png")
    disp_path = d / f"{asset_id}_disp_1k.png"
    disp = _open_gray_f32(disp_path) if disp_path.is_file() else None

    if force_seamless:
        alb = _make_seamless_periodic(alb, band_frac=0.14)
        nrm = _make_seamless_periodic(nrm, band_frac=0.14)
        rgh = _make_seamless_periodic(rgh, band_frac=0.14)
        ao = _make_seamless_periodic(ao, band_frac=0.14)
        if disp is not None:
            disp = _make_seamless_periodic(disp, band_frac=0.14)
    else:
        alb = _make_seamless_edge_blend(alb, band_px=28)
        nrm = _make_seamless_edge_blend(nrm, band_px=28)
        rgh = _make_seamless_edge_blend(rgh, band_px=28)
        ao = _make_seamless_edge_blend(ao, band_px=28)

    # Re-normalize normal map to valid OpenGL unit vectors
    nv = nrm * 2.0 - 1.0
    nv[:, :, 2] = np.maximum(nv[:, :, 2], 0.25)
    nlen = np.sqrt(np.sum(nv * nv, axis=2, keepdims=True))
    nv /= np.maximum(nlen, 1e-5)
    nrm = np.clip(nv * 0.5 + 0.5, 0.0, 1.0).astype(np.float32)

    out: Dict[str, np.ndarray] = {"alb": alb, "nrm": nrm, "rgh": rgh, "ao": ao}
    if disp is not None:
        out["disp"] = disp
    return out


def _poisson_height_from_normal(nrm_f: np.ndarray) -> np.ndarray:
    """Integrate OpenGL tangent-space normal map [0..1] on a periodic torus via 2D FFT."""
    nv = nrm_f * 2.0 - 1.0
    nx = nv[:, :, 0].astype(np.float64)
    ny = nv[:, :, 1].astype(np.float64)
    nz = np.maximum(nv[:, :, 2].astype(np.float64), 0.28)
    gx = -nx / nz
    gy = ny / nz

    h, w = gx.shape
    ky = (2.0 * np.pi * np.fft.fftfreq(h))[:, None]
    kx = (2.0 * np.pi * np.fft.fftfreq(w))[None, :]
    denom = kx ** 2 + ky ** 2
    denom[0, 0] = 1.0

    h_f = (-1j * kx * np.fft.fft2(gx) - 1j * ky * np.fft.fft2(gy)) / denom
    h_f[0, 0] = 0.0
    height = np.fft.ifft2(h_f).real.astype(np.float32)
    p_lo, p_hi = np.percentile(height, [2.0, 98.0])
    return np.clip((height - p_lo) / max(p_hi - p_lo, 1e-5), 0.0, 1.0).astype(np.float32)


def _grade_warm_sunlit(
    rgb: np.ndarray,
    target_mean: Tuple[float, float, float],
    sat_scale: float = 1.0,
    contrast: float = 1.08,
    gamma: float = 0.94,
) -> np.ndarray:
    """Color-grade an RGB [0..1] map cleanly into Windbell Hamlet's warm sunlit golden-hour palette."""
    x = np.clip(rgb, 1e-4, 1.0) ** gamma
    # Preserve detail contrast around local mean
    lum = _luma(x)[:, :, None]
    chroma = x - lum
    x = np.clip(lum + chroma * sat_scale, 0.0, 1.0)
    x = np.clip((x - np.mean(x, axis=(0, 1), keepdims=True)) * contrast + np.mean(x, axis=(0, 1), keepdims=True), 0.0, 1.0)

    cur_mean = np.maximum(np.mean(x, axis=(0, 1), keepdims=True), 1e-4)
    tgt = np.array(target_mean, dtype=np.float32)[None, None, :]
    scale = tgt / cur_mean
    # Soft roll-off near highlights so sunlit whites never clip harshly
    graded = x * scale
    graded = graded / (1.0 + 0.12 * np.maximum(graded - 0.85, 0.0))
    return np.clip(graded, 0.0, 1.0).astype(np.float32)


def _detrend_lowfreq(rgb: np.ndarray, sigma: float = 96.0, strength: float = 0.65) -> np.ndarray:
    """Equalize macro lighting uneven blotches so tiled fields have ZERO repeating dark patches."""
    lum = _luma(rgb)
    g_lum = float(np.mean(lum))
    low = _toroidal_gaussian(lum, sigma=sigma)
    scale = np.clip((g_lum / np.maximum(low, 0.06)) ** strength, 0.78, 1.28)
    out = np.clip(rgb * scale[:, :, None], 0.0, 1.0)

    # Also equalize row/col 1D luminance profiles gently
    lum2 = _luma(out)
    g2 = float(np.mean(lum2))
    r_prof = _toroidal_gaussian_1d(lum2.mean(axis=1), sigma=4.0)
    c_prof = _toroidal_gaussian_1d(lum2.mean(axis=0), sigma=4.0)
    r_sc = np.clip((g2 / np.maximum(r_prof, 0.06)) ** 0.55, 0.90, 1.12)
    c_sc = np.clip((g2 / np.maximum(c_prof, 0.06)) ** 0.55, 0.90, 1.12)
    return np.clip(out * (r_sc[:, None] * c_sc[None, :])[:, :, None], 0.0, 1.0).astype(np.float32)


def _finalize_stone_triplet(
    key: str,
    alb: np.ndarray,
    nrm_src: np.ndarray,
    rgh_src: np.ndarray,
    ao_src: np.ndarray,
    bevel_strength: float = 2.4,
    rough_floor: float = 0.60,
    rough_ceil: float = 0.96,
) -> Dict[str, Any]:
    """Pack stone/ruin/cliff 1K triplet matching R33 (R=rough, G=height, B=cavity_ao, A=200)."""
    h, w, _ = alb.shape
    lum = _luma(alb)

    h_poisson = _poisson_height_from_normal(nrm_src)
    lum_low = _toroidal_gaussian(lum, sigma=18.0)
    lum_diff = lum - lum_low
    d_scale = max(float(np.percentile(np.abs(lum_diff), 92)), 0.04)
    h_local = np.clip(0.54 + lum_diff / (2.4 * d_scale), 0.0, 1.0)

    h_blend = 0.64 * h_poisson + 0.22 * h_local + 0.14 * ao_src
    hp2, hp98 = np.percentile(h_blend, [2.0, 98.0])
    h_norm = np.clip((h_blend - hp2) / max(hp98 - hp2, 1e-4), 0.0, 1.0)
    h_final = np.clip(0.55 * h_norm + 0.45 * _smoothstep(0.08, 0.88, h_norm), 0.0, 1.0)

    # Cavity AO (B channel in [95..255], matching R33 shader smoothstep(0.37, 0.96))
    h_tight = _toroidal_gaussian(h_final, sigma=3.0)
    h_wide = _toroidal_gaussian(h_final, sigma=8.0)
    crevice = np.clip(0.58 * (h_tight - h_final) + 0.42 * (h_wide - h_final), 0.0, 1.0)
    ao_comb = np.clip(0.45 * ao_src + 0.55 * (h_final ** 0.72) - 0.55 * crevice, 0.0, 1.0)
    ao_u8 = np.clip(np.round(95.0 + 160.0 * ao_comb), 95, 255).astype(np.uint8)

    # Roughness (R channel)
    r_val = np.clip(0.70 * rgh_src + 0.30 * (0.86 - 0.16 * h_final), rough_floor, rough_ceil)
    rgh_u8 = np.empty((h, w, 4), dtype=np.uint8)
    rgh_u8[:, :, 0] = np.clip(np.round(r_val * 255.0), 152, 248).astype(np.uint8)
    rgh_u8[:, :, 1] = np.clip(np.round(h_final * 255.0), 0, 255).astype(np.uint8)
    rgh_u8[:, :, 2] = ao_u8
    rgh_u8[:, :, 3] = STONE_ALPHA_FLAG

    # Bevel-clarified OpenGL normal map
    nv0 = nrm_src * 2.0 - 1.0
    nx0, ny0, nz0 = nv0[:, :, 0], nv0[:, :, 1], np.maximum(nv0[:, :, 2], 0.35)
    gx, gy = _toroidal_grad(_toroidal_gaussian(h_final, sigma=0.9))
    grad_mag = np.sqrt(gx * gx + gy * gy)
    bevel_w = _smoothstep(0.02, 0.12, grad_mag)

    nx_mix = nx0 * (0.72 + 0.22 * bevel_w) + (-gx * bevel_strength) * (0.28 + 0.30 * bevel_w)
    ny_mix = ny0 * (0.72 + 0.22 * bevel_w) + (gy * bevel_strength) * (0.28 + 0.30 * bevel_w)
    nz_mix = np.maximum(nz0 * 0.94, 0.45)
    nlen = np.sqrt(nx_mix * nx_mix + ny_mix * ny_mix + nz_mix * nz_mix)
    nx_mix /= nlen
    ny_mix /= nlen
    nz_mix /= nlen

    nrm_u8 = np.empty((h, w, 4), dtype=np.uint8)
    nrm_u8[:, :, 0] = np.clip(np.round((nx_mix * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    nrm_u8[:, :, 1] = np.clip(np.round((ny_mix * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    nrm_u8[:, :, 2] = np.clip(np.round((nz_mix * 0.5 + 0.5) * 255.0), 128, 255).astype(np.uint8)
    nrm_u8[:, :, 3] = 255

    alb_u8 = np.empty((h, w, 4), dtype=np.uint8)
    alb_u8[:, :, :3] = np.clip(np.round(alb * 255.0), 0, 255).astype(np.uint8)
    alb_u8[:, :, 3] = 255

    _save_rgba8(alb_u8, OUT_DIR / f"{key}.png")
    _save_rgba8(nrm_u8, OUT_DIR / f"{key}_normal.png")
    _save_rgba8(rgh_u8, OUT_DIR / f"{key}_rough.png")
    return _collect_stats(key, alb_u8, rgh_u8, STONE_ALPHA_FLAG)


def _finalize_stochastic_triplet(
    key: str,
    alb: np.ndarray,
    nrm_src: np.ndarray,
    rgh_src: np.ndarray,
    height_src: np.ndarray,
) -> Dict[str, Any]:
    """Pack stochastic grass/dirt 1K triplet matching R33 (R=rough, G=height, B=cavity_ao, A=128)."""
    h, w, _ = alb.shape
    hp2, hp98 = np.percentile(height_src, [2.0, 98.0])
    h_final = np.clip((height_src - hp2) / max(hp98 - hp2, 1e-4), 0.0, 1.0)

    r_val = np.clip(0.76 + 0.16 * (1.0 - h_final) + 0.06 * (rgh_src - float(np.mean(rgh_src))), 0.72, 0.96)
    ao_g = np.clip(0.58 + 0.42 * h_final, 0.56, 1.0)

    rgh_u8 = np.empty((h, w, 4), dtype=np.uint8)
    rgh_u8[:, :, 0] = np.clip(np.round(r_val * 255.0), 182, 246).astype(np.uint8)
    rgh_u8[:, :, 1] = np.clip(np.round(h_final * 255.0), 0, 255).astype(np.uint8)
    rgh_u8[:, :, 2] = np.clip(np.round(ao_g * 255.0), 142, 255).astype(np.uint8)
    rgh_u8[:, :, 3] = GRASS_ALPHA_FLAG

    nv0 = nrm_src * 2.0 - 1.0
    gx, gy = _toroidal_grad(_toroidal_gaussian(h_final, sigma=0.75))
    nx = nv0[:, :, 0] * 0.70 - gx * 1.45
    ny = nv0[:, :, 1] * 0.70 + gy * 1.45
    nz = np.maximum(nv0[:, :, 2], 0.48)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= nlen
    ny /= nlen
    nz /= nlen

    nrm_u8 = np.empty((h, w, 4), dtype=np.uint8)
    nrm_u8[:, :, 0] = np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    nrm_u8[:, :, 1] = np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    nrm_u8[:, :, 2] = np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 128, 255).astype(np.uint8)
    nrm_u8[:, :, 3] = 255

    alb_u8 = np.empty((h, w, 4), dtype=np.uint8)
    alb_u8[:, :, :3] = np.clip(np.round(alb * 255.0), 0, 255).astype(np.uint8)
    alb_u8[:, :, 3] = 255

    _save_rgba8(alb_u8, OUT_DIR / f"{key}.png")
    _save_rgba8(nrm_u8, OUT_DIR / f"{key}_normal.png")
    _save_rgba8(rgh_u8, OUT_DIR / f"{key}_rough.png")
    return _collect_stats(key, alb_u8, rgh_u8, GRASS_ALPHA_FLAG)


def _save_rgba8(arr_u8: np.ndarray, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(arr_u8, mode="RGBA").save(path, format="PNG", optimize=True)


def _collect_stats(key: str, alb_u8: np.ndarray, rgh_u8: np.ndarray, flag: int) -> Dict[str, Any]:
    sx = float(np.abs(alb_u8[:, 0, :3].astype(np.float32) - alb_u8[:, -1, :3].astype(np.float32)).mean())
    sy = float(np.abs(alb_u8[0, :, :3].astype(np.float32) - alb_u8[-1, :, :3].astype(np.float32)).mean())
    return {
        "key": key,
        "size": [alb_u8.shape[1], alb_u8.shape[0]],
        "alpha_flag": flag,
        "mean_rgb": [round(float(alb_u8[:, :, c].mean()), 1) for c in range(3)],
        "seam_xy": [round(sx, 2), round(sy, 2)],
        "height_range": [int(rgh_u8[:, :, 1].min()), int(rgh_u8[:, :, 1].max())],
        "cavity_ao_range": [int(rgh_u8[:, :, 2].min()), int(rgh_u8[:, :, 2].max())],
    }


# ---------------------------------------------------------------------------
# 6 Outskirts PBR Texture Builders + Scorch Decal
# ---------------------------------------------------------------------------

def _make_periodic_aniso_noise(
    shape: Tuple[int, int],
    rng: np.random.Generator,
    sigma_u: float,
    sigma_v: float,
    angle_deg: float,
) -> np.ndarray:
    """Create seamless periodic directional grass-blade micro-texture."""
    h, w = shape
    white = rng.standard_normal((h, w))
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    th = np.deg2rad(angle_deg)
    fu = fx * np.cos(th) - fy * np.sin(th)
    fv = fx * np.sin(th) + fy * np.cos(th)
    kernel = np.exp(-2.0 * (np.pi ** 2) * ((sigma_u ** 2) * (fu ** 2) + (sigma_v ** 2) * (fv ** 2)))
    field = np.fft.ifft2(np.fft.fft2(white) * kernel).real
    std = float(np.std(field))
    if std > 1e-6:
        field = (field - float(np.mean(field))) / std
    return field.astype(np.float32)


def build_meadow_grass() -> Dict[str, Any]:
    """Warm sunlit golden-hour Mediterranean meadow grass with subtle clover & fine blades (A=128)."""
    bml = _load_ph("brown_mud_leaves_01", force_seamless=True)
    gp2 = _load_ph("grass_path_2", force_seamless=True)
    fg3 = _load_ph("forrest_ground_03", force_seamless=True)

    # Neutralize any blue/cyan wildflower dots or hyper-saturated neon greens before grading
    alb_bml = bml["alb"].copy()
    alb_bml[:, :, 2] = np.minimum(alb_bml[:, :, 2], alb_bml[:, :, 1] * 0.66)
    alb_bml[:, :, 1] = np.minimum(alb_bml[:, :, 1], alb_bml[:, :, 0] * 1.18 + 0.05)

    # Strongly equalize low-frequency blotches BEFORE blending so 2x2 tiling shows 0 repeating blobs
    eq_bml = _detrend_lowfreq(alb_bml, sigma=48.0, strength=0.88)
    eq_gp2 = _detrend_lowfreq(gp2["alb"], sigma=48.0, strength=0.88)
    eq_fg3 = _detrend_lowfreq(fg3["alb"], sigma=48.0, strength=0.88)

    # Color-grade each layer softly into Windbell's warm sunlit meadow palette (matching R33 grass harmony)
    clover_warm = _grade_warm_sunlit(eq_bml, target_mean=(0.38, 0.45, 0.22), sat_scale=0.82, contrast=1.04, gamma=0.95)
    turf_warm = _grade_warm_sunlit(eq_gp2, target_mean=(0.40, 0.46, 0.23), sat_scale=0.92, contrast=1.05, gamma=0.95)
    turf_warm = np.clip(turf_warm * np.array([0.90, 1.06, 0.78], dtype=np.float32)[None, None, :] + np.array([0.02, 0.04, 0.0], dtype=np.float32)[None, None, :], 0.0, 1.0)
    straw_warm = _grade_warm_sunlit(eq_fg3, target_mean=(0.44, 0.47, 0.25), sat_scale=0.88, contrast=1.04, gamma=0.96)

    # Multi-scale fine seamless grass-blade micro-texture (zero blotches, rich crisp blade grain!)
    rng = np.random.default_rng(3608)
    b1 = _make_periodic_aniso_noise((TEX_SIZE, TEX_SIZE), rng, sigma_u=1.3, sigma_v=6.2, angle_deg=-15.0)
    b2 = _make_periodic_aniso_noise((TEX_SIZE, TEX_SIZE), rng, sigma_u=1.4, sigma_v=6.8, angle_deg=17.0)
    b3 = _make_periodic_aniso_noise((TEX_SIZE, TEX_SIZE), rng, sigma_u=2.6, sigma_v=3.2, angle_deg=3.0)
    blade_field = np.clip(0.50 + 0.14 * b1 + 0.14 * b2 + 0.08 * b3, 0.0, 1.0)

    # Smooth macro sunlit variation (very gentle so tiles never reveal grid seams)
    sun_var = _periodic_fbm(TEX_SIZE, ((3, 0.55), (6, 0.45)), seed=3609)
    w_clover = (0.34 + 0.14 * _smoothstep(0.25, 0.75, sun_var))[:, :, None]
    meadow = clover_warm * w_clover + turf_warm * (1.0 - w_clover)
    meadow = meadow * 0.84 + straw_warm * 0.16

    # Modulate gently with natural sunlit grass-blade tips & olive moss crevices
    blade_tint = np.where(
        blade_field[:, :, None] > 0.5,
        np.array([1.07, 1.06, 0.96], dtype=np.float32)[None, None, :],
        np.array([0.90, 0.93, 0.88], dtype=np.float32)[None, None, :],
    )
    meadow = np.clip(meadow * (0.78 + 0.22 * blade_tint), 0.0, 1.0)
    meadow = _detrend_lowfreq(meadow, sigma=64.0, strength=0.85)
    meadow = _grade_warm_sunlit(meadow, target_mean=(0.405, 0.465, 0.235), sat_scale=0.90, contrast=1.06, gamma=0.95)
    # Final clamp ensuring zero cyan/neon outlier specks
    meadow[:, :, 2] = np.minimum(meadow[:, :, 2], meadow[:, :, 1] * 0.74)

    h_bml = _poisson_height_from_normal(bml["nrm"])
    h_gp2 = _poisson_height_from_normal(gp2["nrm"])
    height = np.clip(0.36 * h_bml + 0.34 * h_gp2 + 0.30 * blade_field, 0.0, 1.0)
    nrm_blend = np.clip(0.50 * bml["nrm"] + 0.50 * gp2["nrm"], 0.0, 1.0)
    rgh_blend = np.clip(0.50 * bml["rgh"] + 0.50 * gp2["rgh"], 0.0, 1.0)

    return _finalize_stochastic_triplet("r36_outskirts_meadow_grass", meadow, nrm_blend, rgh_blend, height)


def build_dirt_edge() -> Dict[str, Any]:
    """Warm sunlit sandy-loam footpath with fine gravel & scattered leaves (A=128)."""
    gp2 = _load_ph("grass_path_2", force_seamless=True)
    fg3 = _load_ph("forrest_ground_03", force_seamless=True)

    path_rgb = _grade_warm_sunlit(gp2["alb"], target_mean=(0.62, 0.52, 0.37), sat_scale=1.08, contrast=1.12, gamma=0.92)
    leaf_rgb = _grade_warm_sunlit(fg3["alb"], target_mean=(0.56, 0.45, 0.30), sat_scale=1.12, contrast=1.08, gamma=0.95)

    patch = _periodic_fbm(TEX_SIZE, ((5, 0.55), (12, 0.30), (24, 0.15)), seed=3605)
    w = (0.22 * _smoothstep(0.32, 0.72, patch))[:, :, None]
    dirt = _detrend_lowfreq(path_rgb * (1.0 - w) + leaf_rgb * w, sigma=96.0, strength=0.68)
    dirt = _grade_warm_sunlit(dirt, target_mean=(0.61, 0.51, 0.365), sat_scale=1.10, contrast=1.10, gamma=0.94)

    height = np.clip(0.75 * _poisson_height_from_normal(gp2["nrm"]) + 0.25 * _poisson_height_from_normal(fg3["nrm"]), 0.0, 1.0)
    nrm_blend = np.clip(0.78 * gp2["nrm"] + 0.22 * fg3["nrm"], 0.0, 1.0)
    rgh_blend = np.clip(0.78 * gp2["rgh"] + 0.22 * fg3["rgh"], 0.0, 1.0)
    return _finalize_stochastic_triplet("r36_outskirts_dirt_edge", dirt, nrm_blend, rgh_blend, height)


def build_cobble_road() -> Dict[str, Any]:
    """Weathered warm cobblestone road with subtle moss joints (A=200)."""
    cf4 = _load_ph("cobblestone_floor_04", force_seamless=False)
    gc = _load_ph("grassy_cobblestone", force_seamless=False)

    # Primarily cobblestone_floor_04 for crisp Windbell road scale, enriched with warm golden-hour tone
    alb0 = cf4["alb"].copy()
    # Keep moss joints lush olive-emerald while lifting warm limestone cobbles
    green_joint = _smoothstep(0.02, 0.09, alb0[:, :, 1] - alb0[:, :, 0])
    # Subtle per-stone warm/cool variation via low-freq noise on raised cobbles
    stone_var = _periodic_fbm(TEX_SIZE, ((6, 0.5), (14, 0.35), (28, 0.15)), seed=3610)
    warm_shift = np.stack([1.04 + 0.08 * (stone_var - 0.5), 1.00 + 0.03 * (stone_var - 0.5), 0.92 - 0.06 * (stone_var - 0.5)], axis=2)

    cobble = _grade_warm_sunlit(alb0 * warm_shift, target_mean=(0.57, 0.50, 0.375), sat_scale=1.08, contrast=1.14, gamma=0.90)
    # Boost moss saturation slightly in joints
    moss_boost = np.array([0.84, 1.12, 0.76], dtype=np.float32)[None, None, :]
    cobble = cobble * (1.0 - 0.45 * green_joint[:, :, None]) + np.clip(cobble * moss_boost, 0.0, 1.0) * (0.45 * green_joint[:, :, None])
    cobble = _detrend_lowfreq(cobble, sigma=140.0, strength=0.40)

    # Blend subtle macro pebble grain from grassy_cobblestone normal
    nrm = np.clip(0.88 * cf4["nrm"] + 0.12 * gc["nrm"], 0.0, 1.0)
    return _finalize_stone_triplet("r36_outskirts_cobble_road", cobble, nrm, cf4["rgh"], cf4["ao"], bevel_strength=2.6)


def build_ruins_flagstone() -> Dict[str, Any]:
    """Cracked mossy ancient limestone slabs with strong stone-to-stone tone variation & cracks (A=200)."""
    msf = _load_ph("monastery_stone_floor", force_seamless=False)
    sf2 = _load_ph("slate_floor_02", force_seamless=False)
    msw = _load_ph("mossy_stone_wall", force_seamless=False)

    h_msf = _poisson_height_from_normal(msf["nrm"])
    h_sf2 = _poisson_height_from_normal(sf2["nrm"])

    # Strong stone-to-stone tone variation & micro-veins from slate_floor_02 + multi-octave FBM
    slab_var = _periodic_fbm(TEX_SIZE, ((5, 0.55), (11, 0.30), (22, 0.15)), seed=3621)
    # Combine monastery limestone layout with slate_floor weathered surface veins
    base_rgb = 0.72 * msf["alb"] + 0.28 * sf2["alb"]
    # Warm limestone variation: honey-ochre slabs vs warm alabaster vs cool weathered travertine
    tint_map = np.stack(
        [
            1.02 + 0.14 * (slab_var - 0.5),
            0.99 + 0.08 * (slab_var - 0.5),
            0.90 - 0.10 * (slab_var - 0.5),
        ],
        axis=2,
    )
    graded = _grade_warm_sunlit(base_rgb * tint_map, target_mean=(0.59, 0.525, 0.415), sat_scale=0.98, contrast=1.18, gamma=0.84)

    # Inject mossy weathering into deep joints and slab edges (where height is low + FBM mask)
    moss_noise = _periodic_fbm(TEX_SIZE, ((8, 0.45), (20, 0.35), (44, 0.20)), seed=3622)
    crevice_mask = (1.0 - _smoothstep(0.22, 0.54, h_msf)) * _smoothstep(0.32, 0.68, moss_noise)
    moss_rgb = _grade_warm_sunlit(msw["alb"], target_mean=(0.30, 0.39, 0.19), sat_scale=1.25, contrast=1.08, gamma=0.88)
    graded = graded * (1.0 - 0.65 * crevice_mask[:, :, None]) + moss_rgb * (0.65 * crevice_mask[:, :, None])

    # Enhance crack & joint crispness
    crack_dark = _smoothstep(0.18, 0.42, 0.65 * h_msf + 0.35 * h_sf2)
    graded *= (0.74 + 0.26 * crack_dark)[:, :, None]
    graded = _detrend_lowfreq(graded, sigma=96.0, strength=0.58)

    nrm = np.clip(0.78 * msf["nrm"] + 0.22 * sf2["nrm"], 0.0, 1.0)
    rgh = np.clip(0.75 * msf["rgh"] + 0.25 * sf2["rgh"], 0.0, 1.0)
    ao = np.clip(0.78 * msf["ao"] + 0.22 * sf2["ao"], 0.0, 1.0)
    return _finalize_stone_triplet("r36_ruins_flagstone_weathered", graded, nrm, rgh, ao, bevel_strength=2.8)


def build_ruins_carved_stone() -> Dict[str, Any]:
    """Ancient warm sandstone block/column relief with weathered moss (A=200)."""
    mb3 = _load_ph("medieval_blocks_03", force_seamless=False)
    msw = _load_ph("mossy_stone_wall", force_seamless=False)

    h_mb3 = _poisson_height_from_normal(mb3["nrm"])
    block_var = _periodic_fbm(TEX_SIZE, ((6, 0.5), (14, 0.35), (28, 0.15)), seed=3630)
    warm_tint = np.stack([1.03 + 0.09 * (block_var - 0.5), 1.00 + 0.05 * (block_var - 0.5), 0.90 - 0.07 * (block_var - 0.5)], axis=2)

    carved = _grade_warm_sunlit(mb3["alb"] * warm_tint, target_mean=(0.61, 0.545, 0.42), sat_scale=1.05, contrast=1.16, gamma=0.88)
    moss_noise = _periodic_fbm(TEX_SIZE, ((7, 0.45), (18, 0.35), (40, 0.20)), seed=3631)
    joint_moss = (1.0 - _smoothstep(0.18, 0.50, h_mb3)) * _smoothstep(0.35, 0.72, moss_noise)
    moss_col = _grade_warm_sunlit(msw["alb"], target_mean=(0.31, 0.40, 0.20), sat_scale=1.24, contrast=1.08, gamma=0.88)
    carved = carved * (1.0 - 0.58 * joint_moss[:, :, None]) + moss_col * (0.58 * joint_moss[:, :, None])

    return _finalize_stone_triplet("r36_ruins_carved_stone", carved, mb3["nrm"], mb3["rgh"], mb3["ao"], bevel_strength=2.7)


def build_cliff_rock() -> Dict[str, Any]:
    """Sculpted alpine cliff & boulder rock strata (A=200, native Poly Haven periodic + FFT detrend)."""
    rf3 = _load_ph("rock_face_03", force_seamless=False)
    rg2 = _load_ph("rocks_ground_02", force_seamless=False)

    # Equalize macro brightness via pure periodic 2D FFT so 2x2 tiling has 0 blur or center seams
    rf_alb = _detrend_lowfreq(rf3["alb"], sigma=72.0, strength=0.72)
    rg_alb = _detrend_lowfreq(rg2["alb"], sigma=56.0, strength=0.86)

    h_rf3 = _poisson_height_from_normal(rf3["nrm"])
    strata_blend = 0.78 * rf_alb + 0.22 * rg_alb
    cliff = _grade_warm_sunlit(strata_blend, target_mean=(0.54, 0.465, 0.37), sat_scale=0.94, contrast=1.15, gamma=0.89)

    moss_noise = _periodic_fbm(TEX_SIZE, ((6, 0.5), (16, 0.35), (32, 0.15)), seed=3640)
    up_shelf = _smoothstep(0.58, 0.88, rf3["nrm"][:, :, 1]) * _smoothstep(0.45, 0.75, moss_noise)
    cliff = cliff * (1.0 - 0.32 * up_shelf[:, :, None]) + np.array([0.36, 0.44, 0.22], dtype=np.float32)[None, None, :] * (0.32 * up_shelf[:, :, None])
    cliff *= (0.80 + 0.20 * _smoothstep(0.12, 0.55, h_rf3))[:, :, None]
    cliff = _detrend_lowfreq(cliff, sigma=84.0, strength=0.65)

    nrm = np.clip(0.82 * rf3["nrm"] + 0.18 * rg2["nrm"], 0.0, 1.0)
    rgh = np.clip(0.82 * rf3["rgh"] + 0.18 * rg2["rgh"], 0.0, 1.0)
    ao = np.clip(0.82 * rf3["ao"] + 0.18 * rg2["ao"], 0.0, 1.0)
    return _finalize_stone_triplet("r36_outskirts_cliff_rock", cliff, nrm, rgh, ao, bevel_strength=2.6)


def build_scorch_crater_decal() -> Dict[str, Any]:
    """512x512 RGBA transparent feathered impact scorch/crack decal derived from burned_ground_01."""
    bg = _load_ph("burned_ground_01", force_seamless=False)
    alb_512 = np.asarray(Image.fromarray((bg["alb"] * 255).astype(np.uint8)).resize((DECAL_SIZE, DECAL_SIZE), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0
    disp_src = bg.get("disp", bg["ao"])
    disp_512 = np.asarray(Image.fromarray((disp_src * 255).astype(np.uint8)).resize((DECAL_SIZE, DECAL_SIZE), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0
    ao_512 = np.asarray(Image.fromarray((bg["ao"] * 255).astype(np.uint8)).resize((DECAL_SIZE, DECAL_SIZE), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0

    yy, xx = np.mgrid[0:DECAL_SIZE, 0:DECAL_SIZE].astype(np.float32)
    nx = (xx - DECAL_SIZE * 0.5) / (DECAL_SIZE * 0.5)
    ny = (yy - DECAL_SIZE * 0.5) / (DECAL_SIZE * 0.5)
    r = np.sqrt(nx * nx + ny * ny)
    theta = np.arctan2(ny, nx)

    noise_512 = _periodic_fbm(DECAL_SIZE, ((6, 0.50), (14, 0.30), (32, 0.20)), seed=3650)
    # Sharp radial blast streaks & fracture crevices
    spoke = np.abs(np.sin(theta * 7.0 + noise_512 * 3.8)) * 0.55 + np.abs(np.cos(theta * 13.0 - noise_512 * 2.5)) * 0.45
    radial_crack = _smoothstep(0.66, 0.94, spoke) * (1.0 - _smoothstep(0.18, 0.86, r)) * _smoothstep(0.10, 0.24, r)
    ray_mod = 0.84 + 0.16 * np.sin(theta * 9.0 + noise_512 * 4.5) * np.cos(theta * 5.0 - 1.2)
    r_warped = r / np.maximum(ray_mod, 0.68) + (noise_512 - 0.5) * 0.14

    core_alpha = 1.0 - _smoothstep(0.22, 0.82, r_warped)
    crack_detail = 1.0 - _smoothstep(0.22, 0.68, disp_512 * 0.60 + ao_512 * 0.40)
    alpha = np.clip(core_alpha * (0.64 + 0.36 * crack_detail) + 0.52 * radial_crack, 0.0, 0.92)
    edge_guard = 1.0 - _smoothstep(0.82, 0.96, r)
    alpha *= edge_guard

    # Deep charred soot crater core + subtle dark fissure lines (neutral warm charcoal, no bright pine needles)
    bg_lum = _luma(alb_512)[:, :, None]
    charred = np.clip(bg_lum * np.array([0.36, 0.30, 0.26], dtype=np.float32)[None, None, :], 0.0, 1.0)
    charred *= (1.0 - 0.42 * radial_crack)[:, :, None]
    ember_ring = (1.0 - _smoothstep(0.05, 0.34, r_warped)) * _smoothstep(0.55, 0.88, crack_detail)
    decal_rgb = np.clip(charred + ember_ring[:, :, None] * np.array([0.32, 0.11, 0.02], dtype=np.float32)[None, None, :], 0.0, 1.0)

    out_u8 = np.empty((DECAL_SIZE, DECAL_SIZE, 4), dtype=np.uint8)
    out_u8[:, :, :3] = np.clip(np.round(decal_rgb * 255.0), 0, 255).astype(np.uint8)
    out_u8[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
    _save_rgba8(out_u8, OUT_DIR / "r36_scorch_crater_decal.png")
    return {
        "key": "r36_scorch_crater_decal",
        "size": [DECAL_SIZE, DECAL_SIZE],
        "alpha_min": int(out_u8[:, :, 3].min()),
        "alpha_max": int(out_u8[:, :, 3].max()),
        "border_max_alpha": int(max(out_u8[0, :, 3].max(), out_u8[-1, :, 3].max(), out_u8[:, 0, 3].max(), out_u8[:, -1, 3].max())),
    }


def write_cc0_sources_md() -> None:
    md = """# Round 36 Outskirts & Ruins CC0 PBR Texture Sources

All textures in `godot_project/assets/round36_battle_cinema/textures/` are derived from authentic **Poly Haven** 1K PBR scans released under the **CC0 1.0 Universal (Public Domain)** license (`https://polyhaven.com/license`), color-graded and packed by `tools/round36/build_r36_outskirts_pbr.py` to match Windbell Hamlet's sunlit golden-hour palette and R33 `r33_world_relief.gdshader` channel layout (`R=Roughness`, `G=Height`, `B=CavityAO`, `A=128|200`).

| Output Texture Set | Channel Packing | Reused Poly Haven CC0 Source IDs | Source URLs |
|---|---|---|---|
| `r36_outskirts_meadow_grass` | 1024x1024 RGBA8 (`rough.a=128`) | `brown_mud_leaves_01`, `grass_path_2`, `forrest_ground_03` | https://polyhaven.com/a/brown_mud_leaves_01<br>https://polyhaven.com/a/grass_path_2<br>https://polyhaven.com/a/forrest_ground_03 |
| `r36_outskirts_dirt_edge` | 1024x1024 RGBA8 (`rough.a=128`) | `grass_path_2`, `forrest_ground_03` | https://polyhaven.com/a/grass_path_2<br>https://polyhaven.com/a/forrest_ground_03 |
| `r36_outskirts_cobble_road` | 1024x1024 RGBA8 (`rough.a=200`) | `cobblestone_floor_04`, `grassy_cobblestone` | https://polyhaven.com/a/cobblestone_floor_04<br>https://polyhaven.com/a/grassy_cobblestone |
| `r36_ruins_flagstone_weathered` | 1024x1024 RGBA8 (`rough.a=200`) | `monastery_stone_floor`, `slate_floor_02`, `mossy_stone_wall` | https://polyhaven.com/a/monastery_stone_floor<br>https://polyhaven.com/a/slate_floor_02<br>https://polyhaven.com/a/mossy_stone_wall |
| `r36_ruins_carved_stone` | 1024x1024 RGBA8 (`rough.a=200`) | `medieval_blocks_03`, `mossy_stone_wall` | https://polyhaven.com/a/medieval_blocks_03<br>https://polyhaven.com/a/mossy_stone_wall |
| `r36_outskirts_cliff_rock` | 1024x1024 RGBA8 (`rough.a=200`) | `rock_face_03`, `rocks_ground_02` | https://polyhaven.com/a/rock_face_03<br>https://polyhaven.com/a/rocks_ground_02 |
| `r36_scorch_crater_decal.png` | 512x512 RGBA8 Transparent Decal | `burned_ground_01` | https://polyhaven.com/a/burned_ground_01 |

**License:** CC0 1.0 Universal — No copyright reserved; free for commercial and personal use without attribution requirements.
"""
    SOURCES_MD_PATH.write_text(md, encoding="utf-8")


def verify_and_build_qa(decal_info: Dict[str, Any]) -> None:
    """Verify every output PNG & render 2x2 tiled seamless QA board."""
    expected = [
        ("r36_outskirts_meadow_grass", GRASS_ALPHA_FLAG),
        ("r36_outskirts_dirt_edge", GRASS_ALPHA_FLAG),
        ("r36_outskirts_cobble_road", STONE_ALPHA_FLAG),
        ("r36_ruins_flagstone_weathered", STONE_ALPHA_FLAG),
        ("r36_ruins_carved_stone", STONE_ALPHA_FLAG),
        ("r36_outskirts_cliff_rock", STONE_ALPHA_FLAG),
    ]
    for key, flag in expected:
        for sfx, exp_a in (("", 255), ("_normal", 255), ("_rough", flag)):
            p = OUT_DIR / f"{key}{sfx}.png"
            assert p.is_file() and p.stat().st_size > 0, f"Missing {p}"
            with Image.open(p) as im:
                assert im.mode == "RGBA" and im.size == (TEX_SIZE, TEX_SIZE), f"Bad {p}: {im.mode} {im.size}"
                arr = np.asarray(im)
                amin, amax = int(arr[:, :, 3].min()), int(arr[:, :, 3].max())
                assert amin == exp_a and amax == exp_a, f"{p.name} alpha [{amin},{amax}] != {exp_a}"
                if sfx == "":
                    f32 = arr[:, :, :3].astype(np.float32)
                    sx = float(np.abs(f32[:, 0] - f32[:, -1]).mean())
                    ix = float(np.abs(f32[:, :-1] - f32[:, 1:]).mean())
                    sy = float(np.abs(f32[0, :] - f32[-1, :]).mean())
                    iy = float(np.abs(f32[:-1, :] - f32[1:, :]).mean())
                    rx = sx / max(ix, 1.0)
                    ry = sy / max(iy, 1.0)
                    assert rx <= 1.35 and ry <= 1.35, f"{p.name} seam ratio too high: rx={rx:.2f}, ry={ry:.2f}"
                    lp = _toroidal_gaussian(f32, sigma=6.0)
                    lsx = float(np.abs(lp[:, 0] - lp[:, -1]).mean())
                    lsy = float(np.abs(lp[0, :] - lp[-1, :]).mean())
                    assert lsx <= 2.5 and lsy <= 2.5, f"{p.name} low-freq seam too high: ({lsx:.2f}, {lsy:.2f})"

    decal_path = OUT_DIR / "r36_scorch_crater_decal.png"
    with Image.open(decal_path) as im:
        assert im.mode == "RGBA" and im.size == (DECAL_SIZE, DECAL_SIZE)
    assert decal_info["border_max_alpha"] == 0, f"Decal edge non-transparent: {decal_info['border_max_alpha']}"
    assert SOURCES_MD_PATH.is_file() and SOURCES_MD_PATH.stat().st_size > 200

    # Build visual QA board: 4 columns x 2 rows (each cell shows 2x2 tiled albedo + inset normal/height + scorch decal)
    tile_sz = 384
    pad = 24
    cols, rows = 4, 2
    cw = cols * tile_sz + (cols + 1) * pad
    ch = rows * (tile_sz + 36) + (rows + 1) * pad + 44
    board = Image.new("RGBA", (cw, ch), (28, 32, 38, 255))
    draw = ImageDraw.Draw(board)
    font = ImageFont.load_default()
    draw.text((pad, 14), "R36 Outskirts 1K CC0 PBR Pack (2x2 Seamless Tile Check + Normal/Height Insets + Scorch Decal)", fill=(242, 232, 200, 255), font=font)

    for idx, (key, flag) in enumerate(expected):
        r = idx // cols
        c = idx % cols
        ox = pad + c * (tile_sz + pad)
        oy = 48 + pad + r * (tile_sz + 36 + pad)
        # Tile 2x2 BEFORE LANCZOS downsampling so filter taps wrap circularly with 0 clamped-edge artifact!
        alb_1x = Image.open(OUT_DIR / f"{key}.png").convert("RGB")
        tiled_full = Image.new("RGB", (TEX_SIZE * 2, TEX_SIZE * 2))
        for ty in (0, TEX_SIZE):
            for tx in (0, TEX_SIZE):
                tiled_full.paste(alb_1x, (tx, ty))
        tiled = tiled_full.resize((tile_sz, tile_sz), Image.Resampling.LANCZOS).convert("RGBA")
        # Small inset of normal & height
        nrm = Image.open(OUT_DIR / f"{key}_normal.png").convert("RGB").resize((92, 92), Image.Resampling.BILINEAR)
        rgh_arr = np.asarray(Image.open(OUT_DIR / f"{key}_rough.png"))
        h_img = Image.fromarray(rgh_arr[:, :, 1], mode="L").convert("RGB").resize((92, 92), Image.Resampling.BILINEAR)
        tiled.paste(nrm, (tile_sz - 190, tile_sz - 96))
        tiled.paste(h_img, (tile_sz - 94, tile_sz - 96))
        board.paste(tiled, (ox, oy))
        draw.text((ox, oy + tile_sz + 6), f"{key} (A={flag})", fill=(225, 235, 240, 255), font=font)

    # Cell 6: Scorch decal composited over weathered ruins flagstone
    ox = pad + 2 * (tile_sz + pad)
    oy = 48 + pad + 1 * (tile_sz + 36 + pad)
    bg_flag = Image.open(OUT_DIR / "r36_ruins_flagstone_weathered.png").convert("RGBA").resize((tile_sz, tile_sz), Image.Resampling.LANCZOS)
    decal_im = Image.open(decal_path).convert("RGBA").resize((tile_sz - 40, tile_sz - 40), Image.Resampling.LANCZOS)
    bg_flag.alpha_composite(decal_im, (20, 20))
    board.paste(bg_flag, (ox, oy))
    draw.text((ox, oy + tile_sz + 6), "r36_scorch_crater_decal (on flagstone)", fill=(255, 210, 160, 255), font=font)

    # Cell 7: Side-by-side color harmony strip vs R33 grass/flagstone
    ox = pad + 3 * (tile_sz + pad)
    r33_dir = REPO_ROOT / "godot_project" / "assets" / "round33_craft_relief" / "textures"
    comp = Image.new("RGBA", (tile_sz, tile_sz), (40, 44, 52, 255))
    samples = [
        ("R33 grass", r33_dir / "grass_terrace_wheat.png"),
        ("R36 meadow", OUT_DIR / "r36_outskirts_meadow_grass.png"),
        ("R33 flagstone", r33_dir / "plaza_flagstone.png"),
        ("R36 ruins slab", OUT_DIR / "r36_ruins_flagstone_weathered.png"),
    ]
    for si, (lbl, spath) in enumerate(samples):
        if spath.is_file():
            sim = Image.open(spath).convert("RGBA").resize((tile_sz // 2 - 4, tile_sz // 2 - 4), Image.Resampling.LANCZOS)
            sx0 = (si % 2) * (tile_sz // 2 + 2)
            sy0 = (si // 2) * (tile_sz // 2 + 2)
            comp.paste(sim, (sx0, sy0))
            ImageDraw.Draw(comp).text((sx0 + 6, sy0 + 6), lbl, fill=(255, 255, 220, 255), font=font)
    board.paste(comp, (ox, oy))
    draw.text((ox, oy + tile_sz + 6), "Palette Harmony: R33 vs R36", fill=(200, 240, 200, 255), font=font)

    QA_DIR.mkdir(parents=True, exist_ok=True)
    board.save(QA_SHEET_PATH, format="PNG", optimize=True)


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    results = [
        build_meadow_grass(),
        build_dirt_edge(),
        build_cobble_road(),
        build_ruins_flagstone(),
        build_ruins_carved_stone(),
        build_cliff_rock(),
    ]
    decal_info = build_scorch_crater_decal()
    write_cc0_sources_md()
    verify_and_build_qa(decal_info)
    print(json.dumps({"textures": results, "decal": decal_info, "qa_sheet": str(QA_SHEET_PATH)}, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
