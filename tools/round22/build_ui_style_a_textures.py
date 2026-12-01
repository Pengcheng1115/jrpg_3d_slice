#!/usr/bin/env python3
"""Generate Round 22 UI Style A (Warm Oak & Parchment Storybook) 2D textures.

Produces 2x/4x supersampled anti-aliased PNG assets in `godot_project/assets/round22_ui/`
and a labeled overview contact sheet in `deliverables/round22/ui_style_a/ui_textures_sheet.png`.
"""

from __future__ import annotations

import math
import pathlib
from typing import Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
OUT_DIR = ROOT / "godot_project" / "assets" / "round22_ui"
SHEET_PATH = ROOT / "deliverables" / "round22" / "ui_style_a" / "ui_textures_sheet.png"
FONT_WENKAI = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
FONT_BITTER = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "Bitter-Bold.ttf"

# Color palette strictly aligned with ui_style_A.png audit specs
C_OUTLINE = np.array([59.0, 34.0, 18.0])          # #3B2212
C_OAK_HI = np.array([189.0, 139.0, 92.0])         # #BD8B5C
C_OAK_MID = np.array([154.0, 106.0, 65.0])        # #9A6A41
C_OAK_DARK = np.array([117.0, 76.0, 41.0])        # #754C29
C_OAK_DEEP = np.array([82.0, 50.0, 24.0])         # #523218

C_WALNUT_TOP = np.array([126.0, 86.0, 52.0])      # #7E5634
C_WALNUT_BOT = np.array([92.0, 59.0, 30.0])       # #5C3B1E
C_WALNUT_GOLD = np.array([214.0, 184.0, 141.0])   # #D6B88D

C_BRASS_HI = np.array([255.0, 240.0, 184.0])      # #FFF0B8
C_BRASS_MID = np.array([229.0, 184.0, 82.0])      # #E5B852
C_BRASS_WARM = np.array([217.0, 168.0, 78.0])     # #D9A84E
C_BRASS_SHAD = np.array([142.0, 96.0, 32.0])      # #8E6020

C_PARCH_TOP = np.array([245.0, 233.0, 206.0])     # #F5E9CE
C_PARCH_BOT = np.array([234.0, 217.0, 183.0])     # #EAD9B7
C_PARCH_EDGE = np.array([210.0, 185.0, 142.0])    # #D2B98E
C_STITCH = np.array([140.0, 104.0, 70.0])         # #8C6846

C_SAGE_TOP = np.array([214.0, 210.0, 190.0])      # #D6D2BE
C_SAGE_BOT = np.array([186.0, 182.0, 162.0])      # #BAB6A2

C_AMBER_TOP = np.array([240.0, 213.0, 160.0])     # #F0D5A0
C_AMBER_BOT = np.array([229.0, 197.0, 142.0])     # #E5C58E
C_AMBER_LINE = np.array([157.0, 115.0, 70.0])     # #9D7346

C_HP_TOP = np.array([234.0, 123.0, 94.0])         # #EA7B5E
C_HP_MID = np.array([200.0, 75.0, 49.0])          # #C84B31
C_HP_BOT = np.array([143.0, 45.0, 25.0])          # #8F2D19

C_MP_TOP = np.array([113.0, 188.0, 212.0])        # #71BCD4
C_MP_MID = np.array([61.0, 139.0, 166.0])         # #3D8BA6
C_MP_BOT = np.array([37.0, 94.0, 116.0])          # #255E74


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(1e-6, edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def sdf_rounded_box(px: np.ndarray, py: np.ndarray, cx: float, cy: float, hw: float, hh: float, r: float) -> np.ndarray:
    qx = np.abs(px - cx) - (hw - r)
    qy = np.abs(py - cy) - (hh - r)
    out = np.sqrt(np.maximum(qx, 0.0) ** 2 + np.maximum(qy, 0.0) ** 2)
    inside = np.minimum(np.maximum(qx, qy), 0.0)
    return out + inside - r


def sdf_circle(px: np.ndarray, py: np.ndarray, cx: float, cy: float, r: float) -> np.ndarray:
    return np.sqrt((px - cx) ** 2 + (py - cy) ** 2) - r


def sdf_segment(px: np.ndarray, py: np.ndarray, x0: float, y0: float, x1: float, y1: float) -> np.ndarray:
    vx, vy = x1 - x0, y1 - y0
    wx, wy = px - x0, py - y0
    len2 = vx * vx + vy * vy + 1e-8
    h = np.clip((wx * vx + wy * vy) / len2, 0.0, 1.0)
    dx = wx - vx * h
    dy = wy - vy * h
    return np.sqrt(dx * dx + dy * dy)


def make_grid(w: int, h: int) -> Tuple[np.ndarray, np.ndarray]:
    xs = np.arange(w, dtype=np.float32) + 0.5
    ys = np.arange(h, dtype=np.float32) + 0.5
    return np.meshgrid(xs, ys)


def value_noise_2d(w: int, h: int, scale: float, seed: int = 42) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gw = max(4, int(math.ceil(w / scale)) + 2)
    gh = max(4, int(math.ceil(h / scale)) + 2)
    grid = rng.uniform(-1.0, 1.0, size=(gh, gw)).astype(np.float32)
    img = Image.fromarray(((grid + 1.0) * 127.5).astype(np.uint8), mode="L")
    img = img.resize((w, h), resample=Image.Resampling.BICUBIC)
    return (np.asarray(img, dtype=np.float32) / 127.5) - 1.0


def parchment_texture(w: int, h: int, horizontal_safe: bool = False, seed: int = 101) -> np.ndarray:
    """Organic warm cream parchment texture; if horizontal_safe=True, grain varies gently in X."""
    n1 = value_noise_2d(w, h, 24.0 if not horizontal_safe else 160.0, seed)
    n2 = value_noise_2d(w, h, 8.0 if not horizontal_safe else 48.0, seed + 7)
    n3 = value_noise_2d(w, h, 3.0 if not horizontal_safe else 16.0, seed + 13)
    grain = 0.55 * n1 + 0.30 * n2 + 0.15 * n3
    if horizontal_safe:
        # Keep horizontal cross section uniform enough for seamless 9-slice horizontal stretching
        grain = grain * 0.45 + 0.55 * np.mean(grain, axis=1, keepdims=True)
    return grain


def alpha_composite(dst: np.ndarray, src_rgb: np.ndarray, src_a: np.ndarray) -> np.ndarray:
    """Composite src_rgb + src_a (0..1) over dst RGBA float32 (0..255 RGB, 0..1 A)."""
    sa = np.clip(src_a, 0.0, 1.0)[..., None]
    da = dst[..., 3:4]
    out_a = sa + da * (1.0 - sa)
    safe_a = np.maximum(out_a, 1e-6)
    out_rgb = (src_rgb * sa + dst[..., :3] * da * (1.0 - sa)) / safe_a
    out = np.concatenate([out_rgb, out_a], axis=-1)
    return out


def blend_rgb(dst: np.ndarray, rgb: np.ndarray, mask: np.ndarray) -> np.ndarray:
    m = np.clip(mask, 0.0, 1.0)[..., None]
    out = dst.copy()
    out[..., :3] = dst[..., :3] * (1.0 - m) + rgb * m
    return out


def draw_brass_rivet(canvas: np.ndarray, px: np.ndarray, py: np.ndarray, cx: float, cy: float, r: float) -> np.ndarray:
    d = sdf_circle(px, py, cx, cy, r)
    # Soft drop shadow underneath rivet
    d_shad = sdf_circle(px, py, cx + r * 0.12, cy + r * 0.18, r * 1.15)
    shad_a = 1.0 - smoothstep(-1.5, 1.8, d_shad)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.75), shad_a * 0.45)

    # Outer dark outline
    ring_a = 1.0 - smoothstep(-1.0, 1.0, d - 1.4)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), ring_a)

    # Spherical brass shading
    nx = np.clip((px - cx) / max(1.0, r), -1.2, 1.2)
    ny = np.clip((py - cy) / max(1.0, r), -1.2, 1.2)
    light = np.clip((-nx * 0.55 - ny * 0.70 + 0.35), 0.0, 1.0)
    spec = np.exp(-(((px - (cx - r * 0.34)) ** 2 + (py - (cy - r * 0.36)) ** 2) / max(1.0, (r * 0.32) ** 2)))
    rim_shade = smoothstep(0.45, 1.0, np.sqrt(nx * nx + ny * ny))

    col = (
        C_BRASS_SHAD * (1.0 - light)[..., None]
        + C_BRASS_MID * light[..., None]
    )
    col = col * (1.0 - 0.30 * rim_shade[..., None]) + C_BRASS_SHAD * (0.30 * rim_shade[..., None])
    col = np.clip(col + (C_BRASS_HI - col) * (spec[..., None] * 0.85), 0.0, 255.0)
    fill_a = 1.0 - smoothstep(-1.0, 1.0, d)
    canvas = alpha_composite(canvas, col, fill_a)
    return canvas


def draw_tiny_windbell(
    canvas: np.ndarray,
    px: np.ndarray,
    py: np.ndarray,
    cx: float,
    cy: float,
    scale: float,
    tilt_deg: float = -10.0,
) -> np.ndarray:
    """Draw sculpted 3D hand-painted brass windbell centered around (cx, cy)."""
    th = math.radians(tilt_deg)
    ct, st = math.cos(th), math.sin(th)
    lx = (px - cx) * ct + (py - cy) * st
    ly = -(px - cx) * st + (py - cy) * ct
    u = lx / scale
    v = ly / scale

    # Coordinates in normalized bell space: top loop around v=-0.62, bell mouth around v=+0.42
    # 1. Top ring
    d_loop = np.abs(np.sqrt(u * u + (v + 0.62) ** 2) - 0.14) - 0.048
    # 2. Clapper bead at bottom
    d_clapper = np.sqrt(u * u + (v - 0.48) ** 2) - 0.12
    # 3. Bell dome + flared lip: for v in [-0.46, 0.36], half-width flares smoothly
    t_v = np.clip((v + 0.46) / 0.82, 0.0, 1.0)
    hw = 0.28 + 0.15 * np.sin(t_v * math.pi * 0.5) + 0.24 * (t_v ** 3.2)
    # Distance to bell body
    dx_body = np.abs(u) - hw
    dy_top = -0.46 - v
    dy_bot = v - 0.36
    # Rounded dome top
    d_dome = np.sqrt(u * u + (v + 0.20) ** 2) - 0.34
    d_skirt = np.maximum(dx_body, np.maximum(dy_top, dy_bot))
    d_bell = np.minimum(d_dome, d_skirt)
    # Soften skirt bottom rim as subtle ellipse
    d_rim_lip = np.sqrt((u / 0.68) ** 2 + ((v - 0.35) / 0.11) ** 2) - 1.0
    d_bell = np.minimum(d_bell, d_rim_lip * 0.22)
    d_bell = np.maximum(d_bell, v - 0.43)
    d_bell = np.maximum(d_bell, -0.52 - v)

    px_unit = 1.0 / scale
    outline_w = 2.4 * px_unit

    # Drop shadow
    d_all = np.minimum(d_bell, np.minimum(d_loop, d_clapper))
    # Shadow offset
    sx = (px - (cx + 1.8)) * ct + (py - (cy + 2.6)) * st
    sy = -(px - (cx + 1.8)) * st + (py - (cy + 2.6)) * ct
    su, sv = sx / scale, sy / scale
    st_v = np.clip((sv + 0.46) / 0.82, 0.0, 1.0)
    shw = 0.28 + 0.15 * np.sin(st_v * math.pi * 0.5) + 0.24 * (st_v ** 3.2)
    sd_bell = np.maximum(np.minimum(np.sqrt(su * su + (sv + 0.20) ** 2) - 0.34, np.maximum(np.abs(su) - shw, np.maximum(-0.46 - sv, sv - 0.40))), sv - 0.43)
    shad_a = (1.0 - smoothstep(-outline_w, outline_w * 2.2, sd_bell)) * 0.32
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.7), shad_a)

    # Outline of loop + clapper + bell
    out_a = 1.0 - smoothstep(-px_unit, px_unit, d_all - outline_w)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), out_a)

    # Top loop fill
    loop_a = 1.0 - smoothstep(-px_unit, px_unit, d_loop)
    loop_col = C_BRASS_MID * (1.0 - np.clip(v + 0.7, 0.0, 0.4)[..., None]) + C_BRASS_HI * 0.25
    canvas = alpha_composite(canvas, loop_col, loop_a)

    # Clapper fill
    clap_a = 1.0 - smoothstep(-px_unit, px_unit, d_clapper)
    clap_l = np.clip(0.55 - u * 1.8 - (v - 0.48) * 1.8, 0.0, 1.0)
    clap_col = C_BRASS_SHAD * (1.0 - clap_l)[..., None] + C_BRASS_HI * clap_l[..., None]
    canvas = alpha_composite(canvas, clap_col, clap_a)

    # Bell underside mouth dark hollow
    d_mouth = np.sqrt((u / 0.58) ** 2 + ((v - 0.37) / 0.10) ** 2) - 1.0
    mouth_a = (1.0 - smoothstep(-px_unit * 1.5, px_unit * 1.5, d_mouth * 0.20)) * (1.0 - smoothstep(-px_unit, px_unit, d_bell))
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OAK_DEEP * 0.75), mouth_a)

    # Bell body shading
    bell_body_mask = (1.0 - smoothstep(-px_unit, px_unit, d_bell)) * (1.0 - mouth_a * 0.85)
    # Cylindrical + dome lighting (upper-left key light)
    nx = np.clip(u / np.maximum(hw, 0.25), -1.0, 1.0)
    light = np.clip(0.52 - nx * 0.52 - (v * 0.22), 0.0, 1.0)
    spec_band = np.exp(-((nx + 0.36) ** 2) / 0.07) * smoothstep(0.42, -0.25, v)
    lip_hi = np.exp(-((v - 0.28) ** 2) / 0.0045) * np.clip(0.8 - nx * 0.4, 0.2, 1.0)
    bell_col = C_BRASS_SHAD * (1.0 - light)[..., None] + C_BRASS_MID * light[..., None]
    bell_col = np.clip(bell_col + (C_BRASS_HI - bell_col) * np.clip(spec_band * 0.85 + lip_hi * 0.55, 0.0, 1.0)[..., None], 0.0, 255.0)
    canvas = alpha_composite(canvas, bell_col, bell_body_mask)
    return canvas


def to_pil_rgba(arr: np.ndarray) -> Image.Image:
    rgb = np.clip(arr[..., :3], 0.0, 255.0).astype(np.uint8)
    a = np.clip(arr[..., 3] * 255.0, 0.0, 255.0).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, a]), mode="RGBA")


def save_supersampled(arr: np.ndarray, out_path: pathlib.Path, target_w: int, target_h: int) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img = to_pil_rgba(arr)
    if img.size != (target_w, target_h):
        img = img.resize((target_w, target_h), resample=Image.Resampling.LANCZOS)
    img.save(out_path, format="PNG")


# ---------------------------------------------------------------------------
# 1. parchment_banner_scroll.png (360x88 -> 720x176 2x)
# ---------------------------------------------------------------------------
def build_parchment_banner_scroll() -> pathlib.Path:
    W, H = 720, 176
    px, py = make_grid(W, H)
    canvas = np.zeros((H, W, 4), dtype=np.float32)

    # Ribbon main box center: x=106..614, y=14..136
    # Left tail (behind): x=14..132, y=38..154 with V-notch at left
    # Right tail (behind): x=588..706, y=38..154 with V-notch at right
    tail_top, tail_bot = 40.0, 152.0
    for side in (-1, 1):
        if side == -1:
            in_x = (px >= 16.0) & (px <= 144.0)
            # Swallowtail notch at left edge (tip at x=16, notch apex at x=50, y=96)
            notch_x = 16.0 + 34.0 * (1.0 - np.abs(py - 96.0) / 56.0)
            d_tail_x = notch_x - px
            crease_dist = 122.0 - px
        else:
            in_x = (px >= 576.0) & (px <= 704.0)
            notch_x = 704.0 - 34.0 * (1.0 - np.abs(py - 96.0) / 56.0)
            d_tail_x = px - notch_x
            crease_dist = px - 598.0

        d_tail_y = np.maximum(tail_top - py, py - tail_bot)
        d_tail = np.maximum(d_tail_x, d_tail_y)
        if side == -1:
            d_tail = np.maximum(d_tail, px - 144.0)
        else:
            d_tail = np.maximum(d_tail, 576.0 - px)

        # Tail drop shadow
        shad_a = (1.0 - smoothstep(-2.0, 7.0, d_tail - 3.0)) * 0.28
        canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.65), shad_a)

        # Tail dark outline
        out_a = 1.0 - smoothstep(-1.5, 1.5, d_tail - 4.2)
        canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), out_a)

        # Tail shading (shaded curled parchment + deep crease near main banner)
        ty = np.clip((py - tail_top) / (tail_bot - tail_top), 0.0, 1.0)
        tail_col = C_PARCH_EDGE * (1.0 - ty * 0.45)[..., None] + C_OAK_MID * (ty * 0.20)[..., None]
        # Crease shadow near main scroll fold
        crease = np.exp(-np.maximum(0.0, crease_dist) / 22.0)
        tail_col = tail_col * (1.0 - 0.36 * crease[..., None]) + C_OAK_DEEP * (0.36 * crease[..., None])
        # Inner thin brown line along top/bottom of tail
        t_line = np.exp(-((np.abs(py - (tail_top + 10.0))) ** 2) / 3.5) + np.exp(-((np.abs(py - (tail_bot - 10.0))) ** 2) / 3.5)
        tail_col = tail_col * (1.0 - 0.5 * np.clip(t_line, 0.0, 1.0))[..., None] + C_STITCH * (0.5 * np.clip(t_line, 0.0, 1.0))[..., None]

        fill_a = 1.0 - smoothstep(-1.5, 1.5, d_tail)
        canvas = alpha_composite(canvas, tail_col, fill_a)

    # Curled fold connectors tucked cleanly underneath the bottom left/right corners of the main scroll
    for fold_x in (122.0, 598.0):
        d_fold = sdf_rounded_box(px, py, fold_x, 138.0, 18.0, 12.0, 6.0)
        canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, d_fold - 3.8))
        canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OAK_DARK * 0.88), 1.0 - smoothstep(-1.5, 1.5, d_fold))

    # Main central parchment ribbon
    # Slight graceful vertical swell across the center? No, keep edges horizontal in stretch band x=160..560!
    d_main = sdf_rounded_box(px, py, 360.0, 76.0, 260.0, 60.0, 16.0)
    # Shadow
    d_main_sh = sdf_rounded_box(px, py, 360.0, 82.0, 260.0, 60.0, 16.0)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.65), (1.0 - smoothstep(-2.0, 8.0, d_main_sh)) * 0.34)
    # Dark outline
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, d_main - 4.4))

    # Main parchment fill with subtle paper grain (horizontal_safe=True)
    grain = parchment_texture(W, H, horizontal_safe=True, seed=21)
    my = np.clip((py - 16.0) / 120.0, 0.0, 1.0)
    pcol = C_PARCH_TOP * (1.0 - my)[..., None] + C_PARCH_BOT * my[..., None]
    pcol = np.clip(pcol + grain[..., None] * 6.0, 0.0, 255.0)
    # Subtle top highlight & bottom warm bevel
    top_hi = np.exp(-((py - 20.0) ** 2) / 10.0)
    bot_sh = smoothstep(116.0, 136.0, py)
    pcol = pcol + (np.array([255.0, 249.0, 232.0]) - pcol) * (top_hi * 0.45)[..., None]
    pcol = pcol * (1.0 - 0.16 * bot_sh[..., None]) + C_PARCH_EDGE * (0.16 * bot_sh[..., None])

    # Inner brown hand-drawn hairline inset 10px inside main ribbon
    d_stitch = sdf_rounded_box(px, py, 360.0, 76.0, 248.0, 48.0, 11.0)
    stitch_band = 1.0 - smoothstep(0.0, 2.2, np.abs(d_stitch))
    pcol = pcol * (1.0 - 0.85 * stitch_band[..., None]) + C_STITCH * (0.85 * stitch_band[..., None])

    main_a = 1.0 - smoothstep(-1.5, 1.5, d_main)
    canvas = alpha_composite(canvas, pcol, main_a)

    out_path = OUT_DIR / "parchment_banner_scroll.png"
    save_supersampled(canvas, out_path, 360, 88)
    return out_path


# ---------------------------------------------------------------------------
# 2 & 3. oak_parchment_panel_9p.png & oak_portrait_frame_9p.png (256x256 -> 512x512)
# ---------------------------------------------------------------------------
def build_oak_panel_variant(is_portrait: bool) -> pathlib.Path:
    S = 512
    px, py = make_grid(S, S)
    canvas = np.zeros((S, S, 4), dtype=np.float32)

    pad = 12.0
    hw = S * 0.5 - pad
    corner_r = 40.0 if not is_portrait else 44.0
    frame_w = 34.0 if not is_portrait else 40.0

    # Drop shadow
    d_sh = sdf_rounded_box(px, py, S * 0.5 + 3.0, S * 0.5 + 7.0, hw, hw, corner_r)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.65), (1.0 - smoothstep(-3.0, 12.0, d_sh)) * 0.36)

    # Outer dark outline
    d_out = sdf_rounded_box(px, py, S * 0.5, S * 0.5, hw, hw, corner_r)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, d_out))

    # Oak frame region
    d_wood = sdf_rounded_box(px, py, S * 0.5, S * 0.5, hw - 4.5, hw - 4.5, corner_r - 3.5)
    d_inner = sdf_rounded_box(px, py, S * 0.5, S * 0.5, hw - frame_w, hw - frame_w, max(12.0, corner_r - frame_w * 0.55))

    # Woodgrain directional along nearest rail/stile
    dx_c = np.abs(px - S * 0.5)
    dy_c = np.abs(py - S * 0.5)
    is_horiz = dy_c >= dx_c
    grain_h = value_noise_2d(S, S, 12.0, seed=55)
    grain_v = value_noise_2d(S, S, 12.0, seed=88)
    # Stretch grain softly along rail direction
    streak_h = np.sin(py * 0.42 + grain_h * 2.2) * 0.5 + grain_h * 0.5
    streak_v = np.sin(px * 0.42 + grain_v * 2.2) * 0.5 + grain_v * 0.5
    wood_grain = np.where(is_horiz, streak_h, streak_v)

    # Bevel lighting on wood frame (top-left warm highlight, bottom-right shade)
    light_dir = ((S * 0.5 - px) + (S * 0.5 - py)) / float(S)
    wood_t = np.clip(0.5 + light_dir * 0.45 + wood_grain * 0.14, 0.0, 1.0)
    wood_col = C_OAK_DARK * (1.0 - wood_t)[..., None] + C_OAK_MID * wood_t[..., None]

    # Outer highlight bevel near d_wood ~ -5 and inner lip highlight/shadow
    outer_rim = np.exp(-((d_wood + 6.0) ** 2) / 10.0) * smoothstep(-0.3, 0.5, light_dir)
    wood_col = wood_col + (C_OAK_HI - wood_col) * (outer_rim * 0.85)[..., None]
    inner_lip = 1.0 - smoothstep(0.0, 3.2, np.abs(d_inner))
    wood_col = wood_col * (1.0 - inner_lip[..., None]) + C_OUTLINE * inner_lip[..., None]

    wood_mask = 1.0 - smoothstep(-1.5, 1.5, d_wood)
    canvas = alpha_composite(canvas, wood_col, wood_mask)

    # Inner panel content
    inner_mask = 1.0 - smoothstep(-1.5, 1.5, d_inner)
    if is_portrait:
        # Recessed warm muted grey-sage backing + soft inner vignette shadow
        py_t = np.clip((py - (pad + frame_w)) / (S - 2 * (pad + frame_w)), 0.0, 1.0)
        bg_col = C_SAGE_TOP * (1.0 - py_t)[..., None] + C_SAGE_BOT * py_t[..., None]
        bg_noise = parchment_texture(S, S, horizontal_safe=False, seed=303)
        bg_col = np.clip(bg_col + bg_noise[..., None] * 5.0, 0.0, 255.0)
        # Inner cast shadow from oak bezel
        bezel_shadow = np.exp(-np.maximum(0.0, -d_inner) / 14.0)
        bg_col = bg_col * (1.0 - 0.24 * bezel_shadow[..., None]) + C_OUTLINE * (0.14 * bezel_shadow[..., None])
        # Subtle inner hairline
        d_st = sdf_rounded_box(px, py, S * 0.5, S * 0.5, hw - frame_w - 11.0, hw - frame_w - 11.0, 10.0)
        st_m = (1.0 - smoothstep(0.0, 2.0, np.abs(d_st))) * 0.45
        bg_col = bg_col * (1.0 - st_m[..., None]) + C_STITCH * st_m[..., None]
    else:
        # Warm cream parchment + inner brown hand-drawn stitch line (4-6px@256 = 8-12px@512)
        py_t = np.clip((py - (pad + frame_w)) / (S - 2 * (pad + frame_w)), 0.0, 1.0)
        bg_col = C_PARCH_TOP * (1.0 - py_t)[..., None] + C_PARCH_BOT * py_t[..., None]
        bg_noise = parchment_texture(S, S, horizontal_safe=False, seed=404)
        bg_col = np.clip(bg_col + bg_noise[..., None] * 5.5, 0.0, 255.0)
        # Subtle top/left inner oak cast shadow
        top_left_sh = np.exp(-np.maximum(0.0, -d_inner) / 9.0) * smoothstep(-0.3, 0.4, light_dir * -1.0 + 0.3)
        bg_col = bg_col * (1.0 - 0.14 * top_left_sh[..., None]) + C_OAK_DARK * (0.14 * top_left_sh[..., None])
        # Crisp thin brown journal hairline 10px inside parchment edge
        d_st = sdf_rounded_box(px, py, S * 0.5, S * 0.5, hw - frame_w - 11.0, hw - frame_w - 11.0, 11.0)
        st_m = (1.0 - smoothstep(0.0, 2.1, np.abs(d_st))) * 0.85
        bg_col = bg_col * (1.0 - st_m[..., None]) + C_STITCH * st_m[..., None]

    # Inner dark lip seam around interior opening
    canvas = alpha_composite(canvas, bg_col, inner_mask)
    seam_a = (1.0 - smoothstep(0.0, 2.6, np.abs(d_inner)))
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), seam_a)

    # 4 Brass circular corner rivets
    riv_off = pad + frame_w * 0.54
    riv_r = 10.5 if not is_portrait else 11.5
    for rx in (riv_off, S - riv_off):
        for ry in (riv_off, S - riv_off):
            canvas = draw_brass_rivet(canvas, px, py, rx, ry, riv_r)

    fname = "oak_portrait_frame_9p.png" if is_portrait else "oak_parchment_panel_9p.png"
    out_path = OUT_DIR / fname
    save_supersampled(canvas, out_path, 256, 256)
    return out_path


# ---------------------------------------------------------------------------
# 4. walnut_pill_ears_9p.png (280x64 -> 560x128)
# ---------------------------------------------------------------------------
def build_walnut_pill_ears() -> pathlib.Path:
    W, H = 560, 128
    px, py = make_grid(W, H)
    canvas = np.zeros((H, W, 4), dtype=np.float32)

    cy = H * 0.5 - 2.0
    # Main pill body + semicircular side ears at x=36 and x=W-36
    d_body = sdf_rounded_box(px, py, W * 0.5, cy, W * 0.5 - 38.0, 48.0, 24.0)
    d_ear_l = sdf_circle(px, py, 38.0, cy, 28.0)
    d_ear_r = sdf_circle(px, py, W - 38.0, cy, 28.0)
    d_all = np.minimum(d_body, np.minimum(d_ear_l, d_ear_r))

    # Drop shadow
    d_sh = np.minimum(
        sdf_rounded_box(px, py, W * 0.5, cy + 5.0, W * 0.5 - 38.0, 48.0, 24.0),
        np.minimum(sdf_circle(px, py, 38.0, cy + 5.0, 28.0), sdf_circle(px, py, W - 38.0, cy + 5.0, 28.0)),
    )
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.65), (1.0 - smoothstep(-2.0, 7.0, d_sh)) * 0.38)

    # Outer outline #3B2212
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, d_all - 4.0))

    # Dark walnut fill gradient + subtle horizontal woodgrain + top bevel highlight
    ty = np.clip((py - (cy - 48.0)) / 96.0, 0.0, 1.0)
    grain = value_noise_2d(W, H, 28.0, seed=77) * 0.5 + 0.5 * np.sin(py * 0.38)
    wcol = C_WALNUT_TOP * (1.0 - ty)[..., None] + C_WALNUT_BOT * ty[..., None]
    wcol = np.clip(wcol + grain[..., None] * 5.0, 0.0, 255.0)
    top_hi = np.exp(-((d_all + 5.5) ** 2) / 9.0) * smoothstep(cy + 10.0, cy - 38.0, py)
    wcol = wcol + (C_OAK_HI - wcol) * (top_hi * 0.45)[..., None]

    # Inner shallow gold hairline #D6B88D inset ~11px inside main capsule
    d_gold = sdf_rounded_box(px, py, W * 0.5, cy, W * 0.5 - 50.0, 36.0, 16.0)
    gold_m = (1.0 - smoothstep(0.0, 2.2, np.abs(d_gold))) * 0.90
    wcol = wcol * (1.0 - gold_m[..., None]) + C_WALNUT_GOLD * gold_m[..., None]

    canvas = alpha_composite(canvas, wcol, 1.0 - smoothstep(-1.5, 1.5, d_all))

    # Left & right brass rivets inside semicircular ears
    canvas = draw_brass_rivet(canvas, px, py, 35.0, cy, 10.5)
    canvas = draw_brass_rivet(canvas, px, py, W - 35.0, cy, 10.5)

    out_path = OUT_DIR / "walnut_pill_ears_9p.png"
    save_supersampled(canvas, out_path, 280, 64)
    return out_path


# ---------------------------------------------------------------------------
# 5. walnut_tab_folded_9p.png (256x64 -> 512x128)
# ---------------------------------------------------------------------------
def build_walnut_tab_folded() -> pathlib.Path:
    W, H = 512, 128
    px, py = make_grid(W, H)
    canvas = np.zeros((H, W, 4), dtype=np.float32)

    d_tab = sdf_rounded_box(px, py, W * 0.5, H * 0.5 - 2.0, W * 0.5 - 12.0, H * 0.5 - 10.0, 22.0)
    d_sh = sdf_rounded_box(px, py, W * 0.5 + 2.0, H * 0.5 + 4.0, W * 0.5 - 12.0, H * 0.5 - 10.0, 22.0)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.65), (1.0 - smoothstep(-2.0, 7.0, d_sh)) * 0.38)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, d_tab - 4.0))

    ty = np.clip((py - 10.0) / (H - 20.0), 0.0, 1.0)
    grain = value_noise_2d(W, H, 24.0, seed=91)
    wcol = C_WALNUT_TOP * (1.0 - ty)[..., None] + C_WALNUT_BOT * ty[..., None]
    wcol = np.clip(wcol + grain[..., None] * 4.5, 0.0, 255.0)
    top_hi = np.exp(-((py - 14.0) ** 2) / 8.0)
    wcol = wcol + (C_OAK_HI - wcol) * (top_hi * 0.42)[..., None]

    # Inner gold frame #D6B88D
    d_gold = sdf_rounded_box(px, py, W * 0.5, H * 0.5 - 2.0, W * 0.5 - 23.0, H * 0.5 - 21.0, 14.0)
    gold_m = (1.0 - smoothstep(0.0, 2.2, np.abs(d_gold))) * 0.90
    wcol = wcol * (1.0 - gold_m[..., None]) + C_WALNUT_GOLD * gold_m[..., None]

    canvas = alpha_composite(canvas, wcol, 1.0 - smoothstep(-1.5, 1.5, d_tab))

    # Upper-left brass rivet
    canvas = draw_brass_rivet(canvas, px, py, 32.0, 34.0, 9.5)

    out_path = OUT_DIR / "walnut_tab_folded_9p.png"
    save_supersampled(canvas, out_path, 256, 64)
    return out_path


# ---------------------------------------------------------------------------
# 6. elevator_row_active_9p.png (256x60 -> 512x120)
# ---------------------------------------------------------------------------
def build_elevator_row_active() -> pathlib.Path:
    W, H = 512, 120
    px, py = make_grid(W, H)
    canvas = np.zeros((H, W, 4), dtype=np.float32)

    d_row = sdf_rounded_box(px, py, W * 0.5, H * 0.5 - 1.0, W * 0.5 - 8.0, H * 0.5 - 8.0, 20.0)
    d_sh = sdf_rounded_box(px, py, W * 0.5, H * 0.5 + 3.0, W * 0.5 - 8.0, H * 0.5 - 8.0, 20.0)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_AMBER_LINE * 0.7), (1.0 - smoothstep(-2.0, 5.0, d_sh)) * 0.24)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_AMBER_LINE), 1.0 - smoothstep(-1.5, 1.5, d_row - 3.2))

    ty = np.clip((py - 8.0) / (H - 16.0), 0.0, 1.0)
    col = C_AMBER_TOP * (1.0 - ty)[..., None] + C_AMBER_BOT * ty[..., None]
    # Top warm cream sheen
    sheen = np.exp(-((py - 16.0) ** 2) / 24.0)
    col = col + (np.array([255.0, 246.0, 222.0]) - col) * (sheen * 0.45)[..., None]

    canvas = alpha_composite(canvas, col, 1.0 - smoothstep(-1.5, 1.5, d_row))

    out_path = OUT_DIR / "elevator_row_active_9p.png"
    save_supersampled(canvas, out_path, 256, 60)
    return out_path


# ---------------------------------------------------------------------------
# 7. minimap_oak_bezel.png (512x512 -> 1024x1024)
# ---------------------------------------------------------------------------
def build_minimap_oak_bezel() -> pathlib.Path:
    S = 1024
    cx, cy = S * 0.5, S * 0.5
    px, py = make_grid(S, S)
    canvas = np.zeros((S, S, 4), dtype=np.float32)

    r_inner = 368.0
    r_outer = 462.0
    dx = px - cx
    dy = py - cy
    dist = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    # 1. Inner delicate degree tick ring just inside r_inner (r=346..368) over transparent map aperture
    tick_ring_d = np.abs(dist - 365.0) - 2.0
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_STITCH), (1.0 - smoothstep(-1.0, 1.0, tick_ring_d)) * 0.72)
    for deg in range(0, 360, 10):
        rad = math.radians(deg)
        is_cardinal = (deg % 90 == 0)
        is_major = (deg % 30 == 0)
        r0 = 344.0 if is_cardinal else (350.0 if is_major else 356.0)
        r1 = 366.0
        w_t = 3.2 if is_cardinal else (2.2 if is_major else 1.5)
        x0, y0 = cx + math.cos(rad) * r0, cy + math.sin(rad) * r0
        x1, y1 = cx + math.cos(rad) * r1, cy + math.sin(rad) * r1
        dtk = sdf_segment(px, py, x0, y0, x1, y1) - w_t * 0.5
        t_col = C_OUTLINE if is_cardinal else C_STITCH
        canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], t_col), (1.0 - smoothstep(-1.0, 1.0, dtk)) * (0.88 if is_major else 0.65))

    # 2. 4 corner carved oak ear tabs at 45, 135, 225, 315 deg
    ear_angles = [45.0, 135.0, 225.0, 315.0]
    ear_centers = []
    d_ears = np.full_like(dist, 9999.0)
    for deg in ear_angles:
        rad = math.radians(deg)
        ex = cx + math.cos(rad) * 448.0
        ey = cy + math.sin(rad) * 448.0
        ear_centers.append((deg, ex, ey))
        d_ears = np.minimum(d_ears, sdf_circle(px, py, ex, ey, 48.0))

    # Main circular bezel ring SDF
    d_ring_out = dist - r_outer
    d_ring_combined = np.minimum(d_ring_out, d_ears)
    d_bezel_solid = np.maximum(d_ring_combined, r_inner - dist)

    # Outer drop shadow
    dist_sh = np.sqrt((px - (cx + 4.0)) ** 2 + (py - (cy + 10.0)) ** 2)
    d_sh = np.maximum(dist_sh - r_outer, r_inner - dist_sh)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.65), (1.0 - smoothstep(-3.0, 14.0, d_sh)) * 0.34)

    # Dark outline
    d_outline = np.maximum(d_ring_combined - 5.0, (r_inner - 5.0) - dist)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, d_outline))

    # Carved wood ring shading
    n_ring = value_noise_2d(S, S, 18.0, seed=123)
    radial_grain = np.sin(dist * 0.38 + n_ring * 2.5) * 0.5 + 0.5 * np.sin(ang * 3.0 + n_ring * 1.5)
    light_dir = (-dx - dy) / float(S)
    wt = np.clip(0.52 + light_dir * 0.50 + radial_grain * 0.14, 0.0, 1.0)
    wood_col = C_OAK_DARK * (1.0 - wt)[..., None] + C_OAK_MID * wt[..., None]

    # Top-left rim bevel highlight & carved concentric groove
    rim_outer_hi = np.exp(-((dist - (r_outer - 10.0)) ** 2) / 18.0) * smoothstep(-0.3, 0.5, light_dir)
    rim_inner_hi = np.exp(-((dist - (r_inner + 11.0)) ** 2) / 14.0) * smoothstep(-0.4, 0.5, -light_dir + 0.2)
    mid_groove = np.exp(-((dist - (r_inner + 46.0)) ** 2) / 7.0)
    wood_col = wood_col + (C_OAK_HI - wood_col) * np.clip(rim_outer_hi * 0.85 + rim_inner_hi * 0.55, 0.0, 1.0)[..., None]
    wood_col = wood_col * (1.0 - 0.35 * mid_groove[..., None]) + C_OAK_DEEP * (0.35 * mid_groove[..., None])

    bezel_a = 1.0 - smoothstep(-1.5, 1.5, d_bezel_solid)
    canvas = alpha_composite(canvas, wood_col, bezel_a)

    # Crisp dark inner lip at r_inner
    lip_a = 1.0 - smoothstep(0.0, 3.2, np.abs(dist - r_inner))
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), lip_a)

    # Corner brass rivets on all 4 ear tabs
    for deg, ex, ey in ear_centers:
        canvas = draw_brass_rivet(canvas, px, py, ex, ey, 18.0)

    # Bottom dual tiny golden windbells (near 135° bottom-left and 45° bottom-right, nestled nicely inside canvas)
    canvas = draw_tiny_windbell(canvas, px, py, cx - 322.0, cy + 344.0, scale=44.0, tilt_deg=14.0)
    canvas = draw_tiny_windbell(canvas, px, py, cx + 322.0, cy + 344.0, scale=44.0, tilt_deg=-14.0)

    # 12 o'clock dark walnut & gold 'N' medallion
    nx_c, ny_c = cx, cy - 418.0
    med_r = 52.0
    d_med = sdf_circle(px, py, nx_c, ny_c, med_r)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.7), (1.0 - smoothstep(-2.0, 8.0, sdf_circle(px, py, nx_c, ny_c + 4.0, med_r + 3.0))) * 0.40)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, d_med - 4.5))
    # Walnut gradient inside medallion
    mty = np.clip((py - (ny_c - med_r)) / (2.0 * med_r), 0.0, 1.0)
    med_col = C_WALNUT_TOP * (1.0 - mty)[..., None] + C_WALNUT_BOT * mty[..., None]
    # Gold inner border ring inside medallion
    gold_ring = 1.0 - smoothstep(0.0, 2.2, np.abs(sdf_circle(px, py, nx_c, ny_c, med_r - 9.0)))
    med_col = med_col * (1.0 - 0.92 * gold_ring[..., None]) + C_BRASS_MID * (0.92 * gold_ring[..., None])
    canvas = alpha_composite(canvas, med_col, 1.0 - smoothstep(-1.5, 1.5, d_med))

    # Render crisp gold 'N' onto the medallion via PIL
    pil_img = to_pil_rgba(canvas)
    draw = ImageDraw.Draw(pil_img)
    font_n = ImageFont.truetype(str(FONT_BITTER), 56)
    bbox = draw.textbbox((0, 0), "N", font=font_n)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = nx_c - tw * 0.5 - bbox[0]
    ty = ny_c - th * 0.5 - bbox[1] - 2.0
    draw.text((tx + 2, ty + 3), "N", font=font_n, fill=(45, 24, 10, 210))
    draw.text((tx, ty), "N", font=font_n, fill=(255, 240, 184, 255))

    out_path = OUT_DIR / "minimap_oak_bezel.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    pil_img.resize((512, 512), resample=Image.Resampling.LANCZOS).save(out_path, format="PNG")
    return out_path


# ---------------------------------------------------------------------------
# 8. minimap_plaza_parchment.png (512x512 -> 1024x1024)
# ---------------------------------------------------------------------------
def build_minimap_plaza_parchment() -> pathlib.Path:
    S = 1024
    cx, cy = S * 0.5, S * 0.5
    px, py = make_grid(S, S)
    canvas = np.zeros((S, S, 4), dtype=np.float32)

    r_disc = 384.0
    dx = px - cx
    dy = py - cy
    dist = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    # Warm parchment base
    py_t = np.clip(py / float(S), 0.0, 1.0)
    p_grain = parchment_texture(S, S, horizontal_safe=False, seed=202)
    base_col = C_PARCH_TOP * (1.0 - py_t)[..., None] + C_PARCH_BOT * py_t[..., None]
    vig = smoothstep(220.0, r_disc, dist)
    base_col = base_col * (1.0 - 0.14 * vig[..., None]) + C_PARCH_EDGE * (0.14 * vig[..., None])
    base_col = np.clip(base_col + p_grain[..., None] * 6.5, 0.0, 255.0)
    disc_a = 1.0 - smoothstep(-1.5, 1.5, dist - r_disc)
    canvas = alpha_composite(canvas, base_col, disc_a)

    # Hand-drawn light sepia inked cobblestone rings & radial plaza paths
    ink_col = np.array([118.0, 88.0, 58.0])
    stone_mask = np.zeros((S, S), dtype=np.float32)
    for rr, count in [(78.0, 14), (118.0, 20), (162.0, 26), (208.0, 32), (256.0, 38), (306.0, 44)]:
        ring_line = 1.0 - smoothstep(0.0, 2.0, np.abs(dist - rr))
        stone_mask = np.maximum(stone_mask, ring_line * 0.34)
        # Radial joints between cobblestones
        ang_step = (2.0 * math.pi) / count
        phase = (ang + math.pi + (0.5 * ang_step if int(rr) % 2 == 0 else 0.0)) % ang_step
        joint_d = np.minimum(phase, ang_step - phase) * dist
        in_band = (dist >= rr - 20.0) & (dist <= rr + 20.0)
        joint_line = (1.0 - smoothstep(0.0, 1.8, joint_d)) * in_band.astype(np.float32)
        stone_mask = np.maximum(stone_mask, joint_line * 0.24)

    # 4 cardinal soft avenue guide lines
    for rad in [0.0, math.pi * 0.5, math.pi, math.pi * 1.5]:
        x0, y0 = cx + math.cos(rad) * 60.0, cy + math.sin(rad) * 60.0
        x1, y1 = cx + math.cos(rad) * 356.0, cy + math.sin(rad) * 356.0
        d_av = sdf_segment(px, py, x0, y0, x1, y1) - 1.2
        stone_mask = np.maximum(stone_mask, (1.0 - smoothstep(-1.0, 1.0, d_av)) * 0.25)

    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], ink_col), stone_mask * disc_a)

    # Central turquoise fountain emblem
    # Stone basin rim
    d_rim = dist - 52.0
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], np.array([92.0, 66.0, 44.0])), 1.0 - smoothstep(-1.2, 1.2, d_rim))
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], np.array([218.0, 202.0, 174.0])), 1.0 - smoothstep(-1.2, 1.2, dist - 47.0))
    # Turquoise pool
    d_water = dist - 39.0
    w_col = np.array([72.0, 198.0, 206.0]) * (1.0 - smoothstep(10.0, 39.0, dist) * 0.28)[..., None]
    canvas = alpha_composite(canvas, w_col, 1.0 - smoothstep(-1.2, 1.2, d_water))
    # Inner fountain spire & highlight ring
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], np.array([82.0, 58.0, 38.0])), 1.0 - smoothstep(-1.0, 1.0, dist - 15.0))
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], np.array([225.0, 250.0, 250.0])), 1.0 - smoothstep(-1.0, 1.0, dist - 10.0))

    out_path = OUT_DIR / "minimap_plaza_parchment.png"
    save_supersampled(canvas, out_path, 512, 512)
    return out_path


# ---------------------------------------------------------------------------
# 9. icon_windbell.png (64x64 -> 256x256 4x supersampled)
# ---------------------------------------------------------------------------
def build_icon_windbell() -> pathlib.Path:
    S = 256
    px, py = make_grid(S, S)
    canvas = np.zeros((S, S, 4), dtype=np.float32)
    canvas = draw_tiny_windbell(canvas, px, py, S * 0.5, S * 0.54, scale=154.0, tilt_deg=-10.0)
    out_path = OUT_DIR / "icon_windbell.png"
    save_supersampled(canvas, out_path, 64, 64)
    return out_path


# ---------------------------------------------------------------------------
# 10. icon_gold_coin.png (64x64 -> 256x256 4x supersampled)
# ---------------------------------------------------------------------------
def build_icon_gold_coin() -> pathlib.Path:
    S = 256
    cx, cy = S * 0.5, S * 0.5
    px, py = make_grid(S, S)
    canvas = np.zeros((S, S, 4), dtype=np.float32)

    r = 96.0
    # Slight elliptical 3D coin tilt
    ex = (px - cx) / 0.94
    ey = (py - cy) / 1.0
    dist = np.sqrt(ex * ex + ey * ey)

    # Bottom rim thickness & shadow
    dist_rim = np.sqrt(((px - (cx + 7.0)) / 0.94) ** 2 + (py - (cy + 8.0)) ** 2)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE * 0.68), (1.0 - smoothstep(-2.0, 8.0, dist_rim - r - 5.0)) * 0.35)
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, dist_rim - r - 7.0))
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_BRASS_SHAD), 1.0 - smoothstep(-1.5, 1.5, dist_rim - r))

    # Front coin outline
    canvas = alpha_composite(canvas, np.full_like(canvas[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, dist - r - 6.0))

    # Coin face shading
    nx = ex / r
    ny = ey / r
    light = np.clip(0.54 - nx * 0.48 - ny * 0.56, 0.0, 1.0)
    coin_col = C_BRASS_WARM * (1.0 - light * 0.55)[..., None] + C_BRASS_MID * (light * 0.55)[..., None]
    # Raised outer milled border & inner sunken ring
    in_inner = smoothstep(70.0, 74.0, dist)
    rim_groove = np.exp(-((dist - 72.0) ** 2) / 14.0)
    rim_ring = np.exp(-((dist - 84.0) ** 2) / 36.0)
    coin_col = coin_col * (1.0 - 0.30 * rim_groove[..., None]) + C_BRASS_SHAD * (0.30 * rim_groove[..., None])
    coin_col = coin_col + (C_BRASS_HI - coin_col) * (rim_ring * 0.55 * smoothstep(-0.3, 0.5, -nx - ny))[..., None]
    # Inner embossed 4-point wind-star crest with dark shadow & highlight rim
    star_d = np.minimum(np.abs(ex) * 1.9 + np.abs(ey) * 0.52, np.abs(ey) * 1.9 + np.abs(ex) * 0.52) - 28.0
    star_m = (1.0 - smoothstep(-1.5, 1.5, star_d)) * (1.0 - in_inner)
    star_edge = (1.0 - smoothstep(0.0, 2.5, np.abs(star_d))) * (1.0 - in_inner)
    coin_col = coin_col * (1.0 - 0.32 * star_edge[..., None]) + C_BRASS_SHAD * (0.32 * star_edge[..., None])
    coin_col = coin_col * (1.0 - 0.38 * star_m[..., None]) + C_BRASS_HI * (0.38 * star_m[..., None])
    # Specular diagonal glint
    glint = np.exp(-(((ex + 32.0) + (ey + 34.0)) ** 2) / 320.0) * smoothstep(82.0, 20.0, dist)
    coin_col = np.clip(coin_col + (C_BRASS_HI - coin_col) * (glint * 0.65)[..., None], 0.0, 255.0)

    canvas = alpha_composite(canvas, coin_col, 1.0 - smoothstep(-1.5, 1.5, dist - r))
    out_path = OUT_DIR / "icon_gold_coin.png"
    save_supersampled(canvas, out_path, 64, 64)
    return out_path


# ---------------------------------------------------------------------------
# 11-13. bar_track_9p.png, bar_hp_fill_9p.png, bar_mp_fill_9p.png (128x28 -> 256x56)
# ---------------------------------------------------------------------------
def build_bar_textures() -> list[pathlib.Path]:
    W, H = 256, 56
    px, py = make_grid(W, H)
    paths: list[pathlib.Path] = []

    # Track
    c_trk = np.zeros((H, W, 4), dtype=np.float32)
    d_trk = sdf_rounded_box(px, py, W * 0.5, H * 0.5, W * 0.5 - 6.0, H * 0.5 - 6.0, 18.0)
    c_trk = alpha_composite(c_trk, np.full_like(c_trk[..., :3], C_OUTLINE), 1.0 - smoothstep(-1.5, 1.5, d_trk - 3.5))
    ty = np.clip((py - 6.0) / (H - 12.0), 0.0, 1.0)
    trk_col = np.array([62.0, 41.0, 24.0]) * (1.0 - ty)[..., None] + np.array([96.0, 65.0, 39.0]) * ty[..., None]
    inner_sh = np.exp(-((py - 10.0) ** 2) / 16.0)
    trk_col = trk_col * (1.0 - 0.35 * inner_sh[..., None])
    c_trk = alpha_composite(c_trk, trk_col, 1.0 - smoothstep(-1.5, 1.5, d_trk))
    p_trk = OUT_DIR / "bar_track_9p.png"
    save_supersampled(c_trk, p_trk, 128, 28)
    paths.append(p_trk)

    # Fills (HP brick red & MP lake blue)
    for fname, c_top, c_mid, c_bot in [
        ("bar_hp_fill_9p.png", C_HP_TOP, C_HP_MID, C_HP_BOT),
        ("bar_mp_fill_9p.png", C_MP_TOP, C_MP_MID, C_MP_BOT),
    ]:
        c_fill = np.zeros((H, W, 4), dtype=np.float32)
        d_f = sdf_rounded_box(px, py, W * 0.5, H * 0.5, W * 0.5 - 10.0, H * 0.5 - 10.0, 14.0)
        c_fill = alpha_composite(c_fill, np.full_like(c_fill[..., :3], C_OUTLINE * 0.85), 1.0 - smoothstep(-1.2, 1.2, d_f - 2.2))
        fy = np.clip((py - 10.0) / (H - 20.0), 0.0, 1.0)
        f_col = c_mid * (1.0 - fy * 0.55)[..., None] + c_bot * (fy * 0.55)[..., None]
        hi_band = np.exp(-((py - 16.5) ** 2) / 14.0)
        f_col = f_col + (c_top - f_col) * (hi_band * 0.88)[..., None]
        c_fill = alpha_composite(c_fill, f_col, 1.0 - smoothstep(-1.2, 1.2, d_f))
        p_f = OUT_DIR / fname
        save_supersampled(c_fill, p_f, 128, 28)
        paths.append(p_f)

    return paths


# ---------------------------------------------------------------------------
# Texture overview contact sheet
# ---------------------------------------------------------------------------
def build_textures_sheet(paths: list[pathlib.Path]) -> pathlib.Path:
    SHEET_PATH.parent.mkdir(parents=True, exist_ok=True)
    W, H = 1680, 1180
    sheet = Image.new("RGBA", (W, H), (242, 232, 210, 255))
    draw = ImageDraw.Draw(sheet)

    # Subtle checkerboard tile helper for alpha transparency preview
    font_title = ImageFont.truetype(str(FONT_WENKAI), 30)
    font_lbl = ImageFont.truetype(str(FONT_WENKAI), 19)
    font_sub = ImageFont.truetype(str(FONT_BITTER), 15)

    draw.rectangle([0, 0, W, 76], fill=(92, 59, 30, 255))
    draw.line([0, 76, W, 76], fill=(214, 184, 141, 255), width=3)
    draw.text((34, 20), "Round 22 · UI 方案 A（暖木手账风）2x 超采样贴图素材总览", font=font_title, fill=(255, 246, 227, 255))

    items = [
        ("parchment_banner_scroll.png", "地名卷轴横幅 (360x88, 9p)"),
        ("oak_parchment_panel_9p.png", "暖木羊皮纸面板 (256x256, 9p)"),
        ("oak_portrait_frame_9p.png", "暖木头像框 (256x256, 9p)"),
        ("walnut_pill_ears_9p.png", "深胡桃木凸耳铭牌 (280x64, 9p)"),
        ("walnut_tab_folded_9p.png", "深木折叠帮手标签 (256x64, 9p)"),
        ("elevator_row_active_9p.png", "升降梯琥珀金高亮条 (256x60, 9p)"),
        ("minimap_oak_bezel.png", "圆形暖木罗盘外环 (512x512)"),
        ("minimap_plaza_parchment.png", "羊皮纸手绘测绘底盘 (512x512)"),
        ("icon_windbell.png", "黄铜小风铃图标 (64x64)"),
        ("icon_gold_coin.png", "黄铜金币图标 (64x64)"),
        ("bar_track_9p.png", "进度条木槽底 (128x28, 9p)"),
        ("bar_hp_fill_9p.png", "暖砖红 HP 填充条 (128x28, 9p)"),
        ("bar_mp_fill_9p.png", "湖水青蓝 MP 填充条 (128x28, 9p)"),
    ]

    cols = 4
    pad_x, pad_y = 28, 96
    cell_w = (W - pad_x * (cols + 1)) // cols
    cell_h = 248

    for idx, (fname, title) in enumerate(items):
        row = idx // cols
        col = idx % cols
        x0 = pad_x + col * (cell_w + pad_x)
        y0 = pad_y + row * (cell_h + 18)
        x1, y1 = x0 + cell_w, y0 + cell_h

        # Card background with subtle neutral grid so alpha edges stand out clearly
        draw.rounded_rectangle([x0, y0, x1, y1], radius=12, fill=(214, 204, 186, 255), outline=(140, 104, 70, 255), width=2)
        draw.text((x0 + 12, y0 + 10), title, font=font_lbl, fill=(59, 34, 18, 255))

        img_path = OUT_DIR / fname
        tex = Image.open(img_path).convert("RGBA")
        tw, th = tex.size
        draw.text((x0 + 12, y0 + 36), f"{fname}  [{tw}x{th}]", font=font_sub, fill=(92, 59, 30, 255))

        avail_w = cell_w - 24
        avail_h = cell_h - 74
        scale = min(avail_w / tw, avail_h / th)
        if tw <= 64 and th <= 64:
            scale = min(scale, 2.2)
        nw, nh = max(1, int(round(tw * scale))), max(1, int(round(th * scale)))
        tex_r = tex.resize((nw, nh), resample=Image.Resampling.LANCZOS)
        px_pos = x0 + (cell_w - nw) // 2
        py_pos = y0 + 64 + (avail_h - nh) // 2
        sheet.alpha_composite(tex_r, (px_pos, py_pos))

    sheet.convert("RGB").save(SHEET_PATH, format="PNG")
    return SHEET_PATH


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    generated: list[pathlib.Path] = []
    generated.append(build_parchment_banner_scroll())
    generated.append(build_oak_panel_variant(is_portrait=False))
    generated.append(build_oak_panel_variant(is_portrait=True))
    generated.append(build_walnut_pill_ears())
    generated.append(build_walnut_tab_folded())
    generated.append(build_elevator_row_active())
    generated.append(build_minimap_oak_bezel())
    generated.append(build_minimap_plaza_parchment())
    generated.append(build_icon_windbell())
    generated.append(build_icon_gold_coin())
    generated.extend(build_bar_textures())

    sheet_path = build_textures_sheet(generated)
    print(f"[build_ui_style_a_textures] Generated {len(generated)} textures -> {OUT_DIR}")
    for p in generated:
        im = Image.open(p)
        print(f"  - {p.name}: {im.size} mode={im.mode}")
    print(f"  - Contact sheet: {sheet_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
