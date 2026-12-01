#!/usr/bin/env python3
"""Deterministic Round 33 Relief & De-Striped Meadow Texture Builder.

Reads R27 source textures from `godot_project/assets/round27_nextgen/textures/` and writes
upgraded RGBA8 textures to `godot_project/assets/round33_craft_relief/textures/`:
  - `grass_terrace_wheat`: horizontal/vertical mowing stripes & dark blotches removed via
    periodic row/col detrending + toroidal FFT high-pass + multi-scale directional blade
    micro-texture + crisp regenerated normal & rough (`A = 128` stochastic grass flag).
  - 5 masonry/brick textures (`cobble_street`, `plaza_flagstone`, `stone_foundation`,
    `curb_stone`, `hearth_brick_stone`): Poisson normal-map + local-luminance height
    integration (`G = height [0..255]`), crevice cavity AO (`B = cavity_ao [95..255]`),
    packed `(R=roughness, G=height, B=cavity_ao, A=200)` in `*_rough.png`, and bevel-
    clarified `*_normal.png` without noisy grain.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = REPO_ROOT / "godot_project" / "assets" / "round27_nextgen" / "textures"
OUT_DIR = REPO_ROOT / "godot_project" / "assets" / "round33_craft_relief" / "textures"

STONE_KEYS: Tuple[str, ...] = (
    "cobble_street",
    "plaza_flagstone",
    "stone_foundation",
    "curb_stone",
    "hearth_brick_stone",
)
GRASS_KEY = "grass_terrace_wheat"

GRASS_ALPHA_FLAG = 128
STONE_ALPHA_FLAG = 200


def _toroidal_gaussian(arr: np.ndarray, sigma: float) -> np.ndarray:
    """Apply periodic 2D Gaussian smoothing via FFT on a seamless grid."""
    if sigma <= 0.0:
        return arr.astype(np.float32, copy=True)
    h, w = arr.shape[:2]
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    kernel = np.exp(-2.0 * (np.pi ** 2) * (sigma ** 2) * (fx ** 2 + fy ** 2))
    if arr.ndim == 2:
        f_arr = np.fft.fft2(arr.astype(np.float64))
        return np.fft.ifft2(f_arr * kernel).real.astype(np.float32)
    out = np.empty_like(arr, dtype=np.float32)
    for c in range(arr.shape[2]):
        f_ch = np.fft.fft2(arr[:, :, c].astype(np.float64))
        out[:, :, c] = np.fft.ifft2(f_ch * kernel).real.astype(np.float32)
    return out


def _toroidal_gaussian_1d(vec: np.ndarray, sigma: float) -> np.ndarray:
    """Apply periodic 1D Gaussian smoothing via FFT."""
    if sigma <= 0.0:
        return vec.astype(np.float32, copy=True)
    n = vec.shape[0]
    freq = np.fft.fftfreq(n)
    kernel = np.exp(-2.0 * (np.pi ** 2) * (sigma ** 2) * (freq ** 2))
    return np.fft.ifft(np.fft.fft(vec.astype(np.float64)) * kernel).real.astype(np.float32)


def _toroidal_grad(h_map: np.ndarray) -> Tuple[np.ndarray, np.ndarray]:
    """Compute Scharr-like periodic central gradients (dh/dx, dh/dy_down)."""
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


def _poisson_height_from_normal(nrm_rgb: np.ndarray) -> np.ndarray:
    """Integrate OpenGL tangent-space normal map on a periodic torus via 2D FFT."""
    nx = (nrm_rgb[:, :, 0].astype(np.float64) - 128.0) / 127.0
    ny = (nrm_rgb[:, :, 1].astype(np.float64) - 128.0) / 127.0
    nz = np.maximum((nrm_rgb[:, :, 2].astype(np.float64) - 128.0) / 127.0, 0.28)

    # Verified OpenGL convention on source maps: nx = -dH/dx, ny = +dH/dy_down
    gx = -nx / nz
    gy = ny / nz

    h, w = gx.shape
    ky = (2.0 * np.pi * np.fft.fftfreq(h))[:, None]
    kx = (2.0 * np.pi * np.fft.fftfreq(w))[None, :]
    denom = kx ** 2 + ky ** 2
    denom[0, 0] = 1.0

    gx_f = np.fft.fft2(gx)
    gy_f = np.fft.fft2(gy)
    h_f = (-1j * kx * gx_f - 1j * ky * gy_f) / denom
    h_f[0, 0] = 0.0
    height = np.fft.ifft2(h_f).real.astype(np.float32)

    p_lo, p_hi = np.percentile(height, [2.0, 98.0])
    return np.clip((height - p_lo) / max(p_hi - p_lo, 1e-5), 0.0, 1.0).astype(np.float32)


def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return (t * t * (3.0 - 2.0 * t)).astype(np.float32)


def _make_periodic_aniso_noise(
    shape: Tuple[int, int],
    rng: np.random.Generator,
    sigma_u: float,
    sigma_v: float,
    angle_deg: float,
) -> np.ndarray:
    """Create seamless periodic anisotropic blade noise oriented along angle_deg."""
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


def _save_rgba8(arr_u8: np.ndarray, out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img = Image.fromarray(arr_u8, mode="RGBA")
    img.save(out_path, format="PNG", optimize=True)


def _pack_rgba_opaque(rgb_f: np.ndarray) -> np.ndarray:
    h, w, _ = rgb_f.shape
    out = np.empty((h, w, 4), dtype=np.uint8)
    out[:, :, :3] = np.clip(np.round(rgb_f * 255.0), 0, 255).astype(np.uint8)
    out[:, :, 3] = 255
    return out


def _build_grass_relief(rng: np.random.Generator) -> Dict[str, object]:
    """De-stripe grass_terrace_wheat and generate seamless RGBA8 albedo, normal, rough (A=128)."""
    src_alb = np.array(Image.open(SRC_DIR / f"{GRASS_KEY}.png").convert("RGB"), dtype=np.float32) / 255.0
    src_rgh = np.array(Image.open(SRC_DIR / f"{GRASS_KEY}_rough.png").convert("L"), dtype=np.float32) / 255.0
    h, w, _ = src_alb.shape

    lum = 0.299 * src_alb[:, :, 0] + 0.587 * src_alb[:, :, 1] + 0.114 * src_alb[:, :, 2]
    g_lum = float(np.mean(lum))

    # 1. Remove horizontal & vertical mowing/zebra stripes in row & column profiles.
    row_prof = lum.mean(axis=1)
    row_smooth = _toroidal_gaussian_1d(row_prof, sigma=1.2)
    row_target = g_lum + 0.08 * (row_prof - row_smooth)
    row_scale = np.clip((row_target / np.maximum(row_prof, 0.05))[:, None], 0.72, 1.38)

    col_prof = lum.mean(axis=0)
    col_smooth = _toroidal_gaussian_1d(col_prof, sigma=1.5)
    col_target = g_lum + 0.10 * (col_prof - col_smooth)
    col_scale = np.clip((col_target / np.maximum(col_prof, 0.05))[None, :], 0.80, 1.25)

    detrended = np.clip(src_alb * (row_scale * col_scale)[:, :, None], 0.0, 1.0)

    # 2. Toroidal 2D low-frequency blotch equalization (removes repeating dark shadows/bands).
    det_lum = 0.299 * detrended[:, :, 0] + 0.587 * detrended[:, :, 1] + 0.114 * detrended[:, :, 2]
    low_lum = _toroidal_gaussian(det_lum, sigma=5.8)
    hp_scale = np.clip((g_lum / np.maximum(low_lum, 0.06)) ** 0.92, 0.72, 1.44)
    eq_rgb = np.clip(detrended * hp_scale[:, :, None], 0.0, 1.0)

    # Gentle chroma equalization so no dark brown/olive band leaks through.
    low_rgb = _toroidal_gaussian(eq_rgb, sigma=9.5)
    mean_rgb = eq_rgb.mean(axis=(0, 1), keepdims=True)
    eq_rgb = np.clip(eq_rgb + 0.76 * (mean_rgb - low_rgb), 0.0, 1.0)

    # 3. Synthesize multi-scale seamless directional blade micro-texture (zero horizontal bias).
    b_a = _make_periodic_aniso_noise((h, w), rng, sigma_u=0.85, sigma_v=3.8, angle_deg=-14.0)
    b_b = _make_periodic_aniso_noise((h, w), rng, sigma_u=0.95, sigma_v=4.2, angle_deg=16.0)
    b_c = _make_periodic_aniso_noise((h, w), rng, sigma_u=1.6, sigma_v=2.0, angle_deg=4.0)
    clump = _make_periodic_aniso_noise((h, w), rng, sigma_u=3.4, sigma_v=3.4, angle_deg=0.0)

    blade_field = np.clip(0.50 + 0.16 * b_a + 0.15 * b_b + 0.08 * b_c, 0.0, 1.0)
    eq_lum = 0.299 * eq_rgb[:, :, 0] + 0.587 * eq_rgb[:, :, 1] + 0.114 * eq_rgb[:, :, 2]
    eq_lum_norm = np.clip((eq_lum - np.percentile(eq_lum, 4)) / max(np.percentile(eq_lum, 96) - np.percentile(eq_lum, 4), 1e-4), 0.0, 1.0)

    # Combine crisp detrended painted blades with clean multi-angle blade micro-texture.
    blade_height = np.clip(0.60 * eq_lum_norm + 0.40 * blade_field + 0.04 * clump, 0.0, 1.0)

    # Harmonized lush sunlit terrace meadow green (faithful to R27 wheat-meadow palette, slightly fresher & stripe-free).
    moss_col = np.array([0.275, 0.335, 0.155], dtype=np.float32)
    mid_col = np.array([0.392, 0.455, 0.228], dtype=np.float32)
    tip_col = np.array([0.525, 0.568, 0.305], dtype=np.float32)

    t_lo = _smoothstep(0.08, 0.55, blade_height)[:, :, None]
    t_hi = _smoothstep(0.48, 0.94, blade_height)[:, :, None]
    synth_rgb = np.where(
        blade_height[:, :, None] < 0.52,
        moss_col * (1.0 - t_lo) + mid_col * t_lo,
        mid_col * (1.0 - t_hi) + tip_col * t_hi,
    )
    # Preserve authentic painted blade silhouettes while guaranteeing flat global row/col uniformity.
    final_rgb = np.clip(0.55 * eq_rgb * np.array([0.96, 1.06, 0.94], dtype=np.float32) + 0.45 * synth_rgb, 0.0, 1.0)

    # Final smooth toroidal row/col variance guard so row_std <= 0.8 and edge wrap stays seamless.
    f_lum = 0.299 * final_rgb[:, :, 0] + 0.587 * final_rgb[:, :, 1] + 0.114 * final_rgb[:, :, 2]
    fg_lum = float(np.mean(f_lum))
    r_prof = _toroidal_gaussian_1d(f_lum.mean(axis=1), sigma=1.2)
    c_prof = _toroidal_gaussian_1d(f_lum.mean(axis=0), sigma=1.2)
    r_corr = np.clip((fg_lum / np.maximum(r_prof, 0.05)) ** 0.85, 0.88, 1.14)
    c_corr = np.clip((fg_lum / np.maximum(c_prof, 0.05)) ** 0.75, 0.90, 1.12)
    final_rgb = np.clip(final_rgb * (r_corr[:, None] * c_corr[None, :])[:, :, None], 0.0, 1.0)

    # 4. Crisp toroidal normal map from de-striped blade heightfield (OpenGL +Y up: nx=-dh/dx, ny=+dh/dy_down).
    h_nrm_src = _toroidal_gaussian(blade_height, sigma=0.55)
    gx, gy = _toroidal_grad(h_nrm_src)
    slope_scale = 2.65
    nx = -gx * slope_scale
    ny = gy * slope_scale
    nz = np.ones_like(nx)
    n_len = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= n_len
    ny /= n_len
    nz /= n_len
    nrm_u8 = np.empty((h, w, 4), dtype=np.uint8)
    nrm_u8[:, :, 0] = np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    nrm_u8[:, :, 1] = np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    nrm_u8[:, :, 2] = np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 128, 255).astype(np.uint8)
    nrm_u8[:, :, 3] = 255

    # 5. Pack rough RGBA8 with exact A = 128 flag for de-striped grass stochastic shading.
    r_base = np.clip(0.84 + 0.10 * (1.0 - blade_height) + 0.04 * (src_rgh - float(np.mean(src_rgh))), 0.76, 0.96)
    ao_g = np.clip(0.60 + 0.40 * blade_height, 0.58, 1.0)
    rgh_u8 = np.empty((h, w, 4), dtype=np.uint8)
    rgh_u8[:, :, 0] = np.clip(np.round(r_base * 255.0), 192, 246).astype(np.uint8)
    rgh_u8[:, :, 1] = np.clip(np.round(blade_height * 255.0), 0, 255).astype(np.uint8)
    rgh_u8[:, :, 2] = np.clip(np.round(ao_g * 255.0), 150, 255).astype(np.uint8)
    rgh_u8[:, :, 3] = GRASS_ALPHA_FLAG

    alb_u8 = _pack_rgba_opaque(final_rgb)
    _save_rgba8(alb_u8, OUT_DIR / f"{GRASS_KEY}.png")
    _save_rgba8(nrm_u8, OUT_DIR / f"{GRASS_KEY}_normal.png")
    _save_rgba8(rgh_u8, OUT_DIR / f"{GRASS_KEY}_rough.png")

    fin_lum255 = (0.299 * alb_u8[:, :, 0] + 0.587 * alb_u8[:, :, 1] + 0.114 * alb_u8[:, :, 2])
    return {
        "key": GRASS_KEY,
        "size": [w, h],
        "alpha_flag": GRASS_ALPHA_FLAG,
        "row_std_before": round(float((src_alb.mean(axis=2) * 255.0).mean(axis=1).std()), 2),
        "row_std_after": round(float(fin_lum255.mean(axis=1).std()), 2),
        "col_std_after": round(float(fin_lum255.mean(axis=0).std()), 2),
        "seam_xy": [
            round(float(np.abs(alb_u8[:, 0, :3].astype(np.float32) - alb_u8[:, -1, :3].astype(np.float32)).mean()), 3),
            round(float(np.abs(alb_u8[0, :, :3].astype(np.float32) - alb_u8[-1, :, :3].astype(np.float32)).mean()), 3),
        ],
    }


def _build_stone_relief(tex_key: str) -> Dict[str, object]:
    """Build height (G), cavity AO (B), packed rough (A=200), and bevel-enhanced normal."""
    src_alb = np.array(Image.open(SRC_DIR / f"{tex_key}.png").convert("RGB"), dtype=np.float32) / 255.0
    src_nrm = np.array(Image.open(SRC_DIR / f"{tex_key}_normal.png").convert("RGB"), dtype=np.float32)
    src_rgh = np.array(Image.open(SRC_DIR / f"{tex_key}_rough.png").convert("L"), dtype=np.float32) / 255.0
    h, w, _ = src_alb.shape

    # Fix curb_stone's vertical shading jump at x=35->36 without introducing a halo.
    alb_out = src_alb.copy()
    if tex_key == "curb_stone":
        x_idx = np.arange(w, dtype=np.float32)
        ramp = np.where((x_idx >= 8.0) & (x_idx <= 35.0), 1.0 + 0.205 * ((x_idx - 8.0) / 27.0), 1.0)
        alb_out = np.clip(alb_out * ramp[None, :, None], 0.0, 1.0)

    lum = 0.299 * alb_out[:, :, 0] + 0.587 * alb_out[:, :, 1] + 0.114 * alb_out[:, :, 2]

    # 1. Periodic Poisson integration from source normal map (accurate stone face vs mortar depth).
    h_poisson = _poisson_height_from_normal(src_nrm)

    # 2. Local + global luminance cues (captures deep mortar channels even across varied brick tones).
    lum_low = _toroidal_gaussian(lum, sigma=9.5)
    lum_diff = lum - lum_low
    d_scale = max(float(np.percentile(np.abs(lum_diff), 92)), 0.04)
    h_local = np.clip(0.56 + lum_diff / (2.3 * d_scale), 0.0, 1.0)

    lp4, lp94 = np.percentile(lum, [4.0, 94.0])
    h_glob = np.clip((lum - lp4) / max(lp94 - lp4, 1e-4), 0.0, 1.0)

    h_blend = 0.68 * h_poisson + 0.22 * h_local + 0.10 * h_glob

    # Deepen clear mortar joints cleanly & keep raised stone faces well-plateaued.
    mortar_lum_th = float(np.percentile(lum, 24.0))
    mortar_mask = (1.0 - _smoothstep(mortar_lum_th * 0.75, mortar_lum_th * 1.25, lum)) * (
        1.0 - _smoothstep(0.26, 0.56, h_poisson)
    )
    h_shaped = np.clip(h_blend - 0.24 * mortar_mask, 0.0, 1.0)
    hp3, hp97 = np.percentile(h_shaped, [3.0, 97.0])
    h_norm = np.clip((h_shaped - hp3) / max(hp97 - hp3, 1e-4), 0.0, 1.0)
    # Crisp bevel contrast curve: mortar sinks cleanly toward 0, stone faces hold 0.72..1.0.
    h_final = np.clip(0.55 * h_norm + 0.45 * _smoothstep(0.10, 0.86, h_norm), 0.0, 1.0)

    # 3. Cavity AO (`B` channel: 95=deep mortar, 255=stone top).
    h_blur_tight = _toroidal_gaussian(h_final, sigma=1.8)
    h_blur_wide = _toroidal_gaussian(h_final, sigma=4.2)
    crevice = np.clip(0.58 * (h_blur_tight - h_final) + 0.42 * (h_blur_wide - h_final), 0.0, 1.0)
    ao_01 = np.clip(0.14 + 0.88 * (h_final ** 0.72) - 0.70 * crevice, 0.0, 1.0)
    ao_u8 = np.clip(np.round(95.0 + 160.0 * ao_01), 95, 255).astype(np.uint8)

    # 4. Pack `(R=roughness, G=height, B=cavity_ao, A=200)` into `*_rough.png`.
    r_mortar_lift = 0.12 * (1.0 - h_final)
    r_val = np.clip(src_rgh + r_mortar_lift, 0.64, 0.97)
    rgh_u8 = np.empty((h, w, 4), dtype=np.uint8)
    rgh_u8[:, :, 0] = np.clip(np.round(r_val * 255.0), 162, 248).astype(np.uint8)
    rgh_u8[:, :, 1] = np.clip(np.round(h_final * 255.0), 0, 255).astype(np.uint8)
    rgh_u8[:, :, 2] = ao_u8
    rgh_u8[:, :, 3] = STONE_ALPHA_FLAG

    # 5. Enhance bevel clarity on `*_normal.png` without noisy micro-grain.
    nx0 = (src_nrm[:, :, 0] - 128.0) / 127.0
    ny0 = (src_nrm[:, :, 1] - 128.0) / 127.0
    nz0 = np.maximum((src_nrm[:, :, 2] - 128.0) / 127.0, 0.35)

    h_clean = _toroidal_gaussian(h_final, sigma=0.60)
    gx, gy = _toroidal_grad(h_clean)
    grad_mag = np.sqrt(gx * gx + gy * gy)
    bevel_w = _smoothstep(0.03, 0.14, grad_mag)

    # Suppress flat-face grain slightly while sharpening stone bevel shoulders.
    bevel_strength = 3.10
    nx_h = -gx * bevel_strength
    ny_h = gy * bevel_strength

    nx_mix = nx0 * (0.62 + 0.25 * bevel_w) + nx_h * (0.34 + 0.32 * bevel_w)
    ny_mix = ny0 * (0.62 + 0.25 * bevel_w) + ny_h * (0.34 + 0.32 * bevel_w)
    nz_mix = np.maximum(nz0 * 0.92, 0.50)

    n_len = np.sqrt(nx_mix * nx_mix + ny_mix * ny_mix + nz_mix * nz_mix)
    nx_mix /= n_len
    ny_mix /= n_len
    nz_mix /= n_len

    nrm_u8 = np.empty((h, w, 4), dtype=np.uint8)
    nrm_u8[:, :, 0] = np.clip(np.round((nx_mix * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    nrm_u8[:, :, 1] = np.clip(np.round((ny_mix * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    nrm_u8[:, :, 2] = np.clip(np.round((nz_mix * 0.5 + 0.5) * 255.0), 128, 255).astype(np.uint8)
    nrm_u8[:, :, 3] = 255

    alb_u8 = _pack_rgba_opaque(alb_out)
    _save_rgba8(alb_u8, OUT_DIR / f"{tex_key}.png")
    _save_rgba8(nrm_u8, OUT_DIR / f"{tex_key}_normal.png")
    _save_rgba8(rgh_u8, OUT_DIR / f"{tex_key}_rough.png")

    return {
        "key": tex_key,
        "size": [w, h],
        "alpha_flag": STONE_ALPHA_FLAG,
        "height_range": [int(rgh_u8[:, :, 1].min()), int(rgh_u8[:, :, 1].max())],
        "cavity_ao_range": [int(rgh_u8[:, :, 2].min()), int(rgh_u8[:, :, 2].max())],
        "rough_range": [int(rgh_u8[:, :, 0].min()), int(rgh_u8[:, :, 0].max())],
    }


def verify_outputs() -> List[Dict[str, object]]:
    """Verify every generated PNG exists, is RGBA8, non-empty, and carries exact alpha flags."""
    checks: List[Dict[str, object]] = []
    all_keys = (GRASS_KEY,) + STONE_KEYS
    for key in all_keys:
        expected_rough_a = GRASS_ALPHA_FLAG if key == GRASS_KEY else STONE_ALPHA_FLAG
        for suffix in ("", "_normal", "_rough"):
            path = OUT_DIR / f"{key}{suffix}.png"
            if not path.is_file() or path.stat().st_size <= 0:
                raise RuntimeError(f"Missing or empty output texture: {path}")
            with Image.open(path) as im:
                if im.mode != "RGBA":
                    raise RuntimeError(f"Expected RGBA8 mode for {path}, got {im.mode}")
                arr = np.array(im)
                if arr.dtype != np.uint8 or arr.ndim != 3 or arr.shape[2] != 4:
                    raise RuntimeError(f"Unexpected array shape/dtype for {path}: {arr.shape} {arr.dtype}")
                a_min, a_max = int(arr[:, :, 3].min()), int(arr[:, :, 3].max())
                expected_a = expected_rough_a if suffix == "_rough" else 255
                if a_min != expected_a or a_max != expected_a:
                    raise RuntimeError(
                        f"Alpha flag mismatch in {path.name}: expected {expected_a}, got [{a_min}, {a_max}]"
                    )
                checks.append({
                    "file": path.name,
                    "mode": im.mode,
                    "size": list(im.size),
                    "alpha_min": a_min,
                    "alpha_max": a_max,
                    "bytes": path.stat().st_size,
                })
    return checks


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(3301)

    summaries: List[Dict[str, object]] = []
    summaries.append(_build_grass_relief(rng))
    for key in STONE_KEYS:
        summaries.append(_build_stone_relief(key))

    verified = verify_outputs()
    manifest = {
        "out_dir": str(OUT_DIR),
        "texture_sets": summaries,
        "verified_files_count": len(verified),
        "verified_files": verified,
    }
    print(json.dumps(manifest, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
