#!/usr/bin/env python3
"""Build Round 37 Emerald Highlands Monster Sprite Sheets (8-Col x 4-Row, 768x384 RGBA8).

Ingests staged 1376x768 #FF00FF chroma-key masters from `deliverables/round37/qa/gen_raw/`:
  - mon_boar.png        -> mon_boar_sheet.png (~56px tall, grounded y_max=93)
  - mon_wind_hawk.png   -> mon_wind_hawk_sheet.png (~60px tall, hovering y_max=85)
  - mon_cliff_golem.png -> mon_cliff_golem_sheet.png (~92px tall, grounded y_max=93)

Outputs:
  - godot_project/assets/round37_emerald_highlands/sprites/chars/mon_{boar,wind_hawk,cliff_golem}_sheet.png
  - deliverables/round37/qa/r37_monsters_qa.png (4x nearest-neighbor alongside R36 Aren & Baron for scale/style QA)
"""

from __future__ import annotations

import json
import math
import sys
from collections import deque
from pathlib import Path
from typing import Callable, Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
R36_CHARS_DIR = REPO_ROOT / "godot_project" / "assets" / "round36_battle_cinema" / "sprites" / "chars"
RAW_GEN_DIR = REPO_ROOT / "deliverables" / "round37" / "qa" / "gen_raw"
OUT_DIR = REPO_ROOT / "godot_project" / "assets" / "round37_emerald_highlands" / "sprites" / "chars"
QA_DIR = REPO_ROOT / "deliverables" / "round37" / "qa"
QA_PATH = QA_DIR / "r37_monsters_qa.png"

CELL_W = 96
CELL_H = 96
COLS = 8
ROWS = 4


def rgba(r: int, g: int, b: int, a: int = 255) -> Tuple[int, int, int, int]:
    return (r, g, b, a)


def get_cell(sheet: np.ndarray, row: int, col: int) -> np.ndarray:
    return sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W].copy()


def set_cell(sheet: np.ndarray, row: int, col: int, cell: np.ndarray) -> None:
    sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = cell


def warm_border_guard(cell: np.ndarray, min_luma: float = 44.5) -> np.ndarray:
    """Ensure outer 1px silhouette pixels maintain >= 44.5 warm luminance with binary alpha."""
    out = cell.copy()
    opaque = out[:, :, 3] > 127
    if not np.any(opaque):
        return out
    out[~opaque] = (0, 0, 0, 0)
    out[opaque, 3] = 255
    pad = np.pad(opaque, 1, mode="constant", constant_values=False)
    has4 = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
    ring1 = opaque & (~has4)
    rgb = out[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    fix = ring1 & (luma < min_luma)
    if np.any(fix):
        warm_dir = np.array([1.06, 0.96, 0.88], dtype=np.float32)
        warm_l = float(0.299 * warm_dir[0] + 0.587 * warm_dir[1] + 0.114 * warm_dir[2])
        deficit = min_luma - luma[fix]
        step = (deficit / warm_l)[:, None] * warm_dir[None, :]
        rgb[fix] = np.clip(rgb[fix] + step, 0.0, 255.0)
        out[:, :, :3] = np.rint(rgb).astype(np.uint8)
    return out


def composite_layer(dst: np.ndarray, layer: np.ndarray) -> None:
    m = layer[:, :, 3] > 127
    dst[m] = layer[m]


def draw_pixel_line(
    cell: np.ndarray,
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    col: Tuple[int, int, int, int],
    radius: float = 1.0,
) -> None:
    min_x = max(1, int(math.floor(min(x0, x1) - radius)))
    max_x = min(CELL_W - 2, int(math.ceil(max(x0, x1) + radius)))
    min_y = max(1, int(math.floor(min(y0, y1) - radius)))
    max_y = min(CELL_H - 2, int(math.ceil(max(y0, y1) + radius)))
    vx, vy = x1 - x0, y1 - y0
    len2 = vx * vx + vy * vy
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            t = 0.0 if len2 < 1e-5 else max(0.0, min(1.0, ((x - x0) * vx + (y - y0) * vy) / len2))
            px, py = x0 + t * vx, y0 + t * vy
            if (x - px) ** 2 + (y - py) ** 2 <= radius * radius:
                cell[y, x] = col


def crouch_upper_body(cell: np.ndarray, split_y: int = 74, drop_px: int = 2, x_shift: int = 0) -> np.ndarray:
    """Shift upper body downward cleanly over anchored legs/feet."""
    out = cell.copy()
    op = cell[:, :, 3] > 127
    out[:split_y, :] = (0, 0, 0, 0)
    for y in range(1, split_y):
        src_y = y - drop_px
        if src_y < 0:
            continue
        for x in range(1, CELL_W - 1):
            sx = x - x_shift
            if 0 <= sx < CELL_W and op[src_y, sx]:
                out[y, x] = cell[src_y, sx]
    return out


def _lift_upper_body(cell: np.ndarray, split_y: int, lift_px: int = 1, x_shift: int = 0) -> np.ndarray:
    """Shift upper body upward cleanly while preserving lower stance & feet grounding."""
    out = cell.copy()
    op = cell[:, :, 3] > 127
    if not np.any(op):
        return out
    out[:split_y, :] = (0, 0, 0, 0)
    for y in range(max(1, lift_px), split_y):
        src_y = y + lift_px
        if src_y >= CELL_H:
            continue
        for x in range(1, CELL_W - 1):
            sx = x - x_shift
            if 0 <= sx < CELL_W and op[src_y, sx]:
                out[y, x] = cell[src_y, sx]
    for x in range(1, CELL_W - 1):
        if out[split_y - 1, x, 3] == 0 and out[split_y, x, 3] > 127 and split_y >= 2 and out[split_y - 2, x, 3] > 127:
            out[split_y - 1, x] = cell[split_y, x]
    return warm_border_guard(out)


def _patch_outline(cell: np.ndarray, y_start: int, y_end: int, outline_col: Tuple[int, int, int, int]) -> np.ndarray:
    """Seal ONLY newly opened bright edge pixels cleanly inside [y_start..y_end]."""
    out = cell.copy()
    op = cell[:, :, 3] > 127
    p2 = np.pad(op, 1, mode="constant", constant_values=False)
    has4 = p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:]
    ring1 = op & (~has4)
    rgb = out[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    ys, xs = np.where(ring1 & (luma >= 86.0))
    for y, x in zip(ys.tolist(), xs.tolist()):
        if not (y_start <= y <= y_end):
            continue
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x - 1), (y, x + 1)):
            if 1 <= ny <= y_end and 1 <= nx < CELL_W - 1 and not op[ny, nx]:
                out[ny, nx] = outline_col
    return out


def _rotate_part_nn(
    src: np.ndarray,
    part_mask: np.ndarray,
    pivot_src: Tuple[float, float],
    pivot_dst: Tuple[float, float],
    deg_ccw: float,
    mirror_x: bool = False,
) -> np.ndarray:
    layer = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    ys_p, xs_p = np.where(part_mask & (src[:, :, 3] > 127))
    if not len(ys_p):
        return layer
    sub = np.zeros_like(src)
    sub[part_mask] = src[part_mask]
    px_s, py_s = pivot_src
    if mirror_x:
        sub = sub[:, ::-1].copy()
        px_s = (CELL_W - 1) - px_s
    px_d, py_d = pivot_dst

    rad = math.radians(deg_ccw)
    ca, sa = math.cos(rad), math.sin(rad)
    gy, gx = np.mgrid[0:CELL_H, 0:CELL_W].astype(np.float32)
    odx, ody = gx - px_d, gy - py_d
    sx_f = px_s + (odx * ca - ody * sa)
    sy_f = py_s + (odx * sa + ody * ca)
    ix = np.rint(sx_f).astype(np.int32)
    iy = np.rint(sy_f).astype(np.int32)
    ok = (ix >= 0) & (ix < CELL_W) & (iy >= 0) & (iy < CELL_H)
    ixc = np.clip(ix, 0, CELL_W - 1)
    iyc = np.clip(iy, 0, CELL_H - 1)
    hit = ok & (sub[iyc, ixc, 3] > 127)
    layer[hit] = sub[iyc[hit], ixc[hit]]
    return layer


def _extract_magenta_poses(img_path: Path, min_area: int = 2000) -> List[np.ndarray]:
    """JPEG-safe chroma-key #FF00FF + interior holes + magenta despill -> 4 pose RGBA crops L->R."""
    arr = np.asarray(Image.open(img_path).convert("RGB"), dtype=np.uint8)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0].astype(np.int16), arr[:, :, 1].astype(np.int16), arr[:, :, 2].astype(np.int16)

    mag_ex = np.minimum(r, b) - g
    bg = ((r > 150) & (b > 140) & (mag_ex > 40)) | ((mag_ex > 26) & ((r + b) > 195))
    fg = ~bg

    bg_pad = np.pad(bg, 1, mode="constant", constant_values=True)
    near_bg = (
        bg_pad[:-2, 1:-1] | bg_pad[2:, 1:-1] | bg_pad[1:-1, :-2] | bg_pad[1:-1, 2:]
        | bg_pad[:-2, :-2] | bg_pad[:-2, 2:] | bg_pad[2:, :-2] | bg_pad[2:, 2:]
    )
    fg[fg & near_bg & (mag_ex > 16)] = False

    rgba_full = np.zeros((h, w, 4), dtype=np.uint8)
    rgba_full[:, :, :3] = arr
    rgba_full[fg, 3] = 255
    pink_cast = fg & (mag_ex > 8)
    if np.any(pink_cast):
        rgba_full[pink_cast, 0] = np.clip(np.minimum(r[pink_cast], g[pink_cast] + 14), 0, 255).astype(np.uint8)
        rgba_full[pink_cast, 2] = np.clip(np.minimum(b[pink_cast], g[pink_cast] + 6), 0, 255).astype(np.uint8)

    lbl = np.zeros((h, w), dtype=np.int32)
    cid = 0
    comps: List[Tuple[int, int, int, int, int, int]] = []
    for yy in range(h):
        for xx in np.flatnonzero(fg[yy]):
            xx = int(xx)
            if lbl[yy, xx] != 0:
                continue
            cid += 1
            q = deque([(yy, xx)])
            lbl[yy, xx] = cid
            cnt = 0
            x0 = x1 = xx
            y0 = y1 = yy
            while q:
                cy, cx = q.popleft()
                cnt += 1
                if cx < x0:
                    x0 = cx
                if cx > x1:
                    x1 = cx
                if cy < y0:
                    y0 = cy
                if cy > y1:
                    y1 = cy
                y_lo, y_hi = max(0, cy - 1), min(h, cy + 2)
                x_lo, x_hi = max(0, cx - 1), min(w, cx + 2)
                ny_offs, nx_offs = np.where(fg[y_lo:y_hi, x_lo:x_hi] & (lbl[y_lo:y_hi, x_lo:x_hi] == 0))
                for dy, dx in zip(ny_offs.tolist(), nx_offs.tolist()):
                    ny, nx = y_lo + dy, x_lo + dx
                    lbl[ny, nx] = cid
                    q.append((ny, nx))
            if cnt >= min_area:
                comps.append((cid, cnt, x0, x1, y0, y1))

    comps.sort(key=lambda t: t[2])
    assert len(comps) == 4, f"{img_path.name} expected 4 pose components, got {len(comps)}: {comps}"

    poses: List[np.ndarray] = []
    for p_cid, _, _, _, _, _ in comps:
        cmask = lbl == p_cid
        ys, xs = np.where(cmask)
        y0, y1 = int(ys.min()), int(ys.max())
        x0, x1 = int(xs.min()), int(xs.max())
        crop = rgba_full[y0 : y1 + 1, x0 : x1 + 1].copy()
        crop[~cmask[y0 : y1 + 1, x0 : x1 + 1]] = (0, 0, 0, 0)
        poses.append(crop)
    return poses


def _cluster_quantize_crop(
    pose_rgba: np.ndarray,
    tw: int,
    th: int,
    outline_col: Tuple[int, int, int, int],
    colors: int = 22,
    cluster_ratio: float = 0.56,
) -> np.ndarray:
    """Resample pose into crisp 16-bit cel-shaded clusters (0.56x -> warm lift -> quantize -> NEAREST) with 1px sel-out."""
    fg_orig = pose_rgba[:, :, 3] > 127
    # Replace dark ink / transparent border before coarse box downscale so interior colors stay vibrant
    fill_rgb = np.array([148, 124, 92], dtype=np.float32)
    if np.any(fg_orig):
        orig_luma = (
            0.299 * pose_rgba[:, :, 0].astype(np.float32)
            + 0.587 * pose_rgba[:, :, 1].astype(np.float32)
            + 0.114 * pose_rgba[:, :, 2].astype(np.float32)
        )
        mid_fg = fg_orig & (orig_luma >= 65.0)
        if np.any(mid_fg):
            fill_rgb = np.median(pose_rgba[:, :, :3][mid_fg], axis=0).astype(np.float32)

    pm_mask = pose_rgba.astype(np.float32)
    pm_mask[~fg_orig, :3] = np.array(outline_col[:3], dtype=np.float32)
    rs_full = np.asarray(
        Image.fromarray(np.clip(np.rint(pm_mask), 0, 255).astype(np.uint8), mode="RGBA").resize((tw, th), Image.Resampling.BOX),
        dtype=np.uint8,
    )
    opaque = rs_full[:, :, 3] >= 130
    pad_o = np.pad(opaque, 1, mode="constant", constant_values=False)
    n8 = (
        pad_o[:-2, :-2].astype(np.int8) + pad_o[:-2, 1:-1] + pad_o[:-2, 2:]
        + pad_o[1:-1, :-2] + pad_o[1:-1, 2:]
        + pad_o[2:, :-2] + pad_o[2:, 1:-1] + pad_o[2:, 2:]
    )
    opaque[n8 == 0] = False

    # Build bold 16-bit interior clusters at ~0.56x target resolution (keep dark interior ink lines for readable features!)
    pm_col = pose_rgba.astype(np.float32)
    pm_col[~fg_orig, :3] = fill_rgb
    cw_c = max(4, int(round(tw * cluster_ratio)))
    ch_c = max(4, int(round(th * cluster_ratio)))
    small = np.asarray(
        Image.fromarray(np.clip(np.rint(pm_col), 0, 255).astype(np.uint8), mode="RGBA").resize((cw_c, ch_c), Image.Resampling.BOX),
        dtype=np.float32,
    )
    # Golden-hour sunlit brightness & warmth lift (+12% lift preserving deep umber shadow crevices)
    s_rgb = small[:, :, :3] / 255.0
    s_lum = 0.299 * s_rgb[:, :, 0] + 0.587 * s_rgb[:, :, 1] + 0.114 * s_rgb[:, :, 2]
    lift_w = np.clip((s_lum - 0.18) / 0.30, 0.0, 1.0)[:, :, None]
    lifted = np.clip((np.maximum(s_rgb, 1e-4) ** 0.90) * np.array([1.14, 1.11, 1.04], dtype=np.float32)[None, None, :], 0.0, 1.0)
    s_rgb = s_rgb * (1.0 - lift_w) + lifted * lift_w
    s_u8 = np.clip(np.rint(s_rgb * 255.0), 0, 255).astype(np.uint8)

    # Adaptive 24-color MEDIANCUT quantization strictly on foreground pixels (0 wasted palette bins!)
    fg_c = small[:, :, 3] >= 120
    if np.any(fg_c):
        fg_pts = s_u8[fg_c][None, :, :]
        q_pts = np.asarray(
            Image.fromarray(fg_pts, mode="RGB").quantize(colors=max(colors, 24), method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB"),
            dtype=np.uint8,
        )[0]
        s_quant = s_u8.copy()
        s_quant[fg_c] = q_pts
    else:
        s_quant = s_u8
    cl_up = np.asarray(Image.fromarray(s_quant, mode="RGB").resize((tw, th), Image.Resampling.NEAREST), dtype=np.uint8)

    out = np.zeros((th, tw, 4), dtype=np.uint8)
    out[opaque, :3] = cl_up[opaque]
    out[opaque, 3] = 255

    # Wrap bold cel-clusters in a sleek, punchy 1px warm HD-2D sel-out perimeter border matching Aren/Baron
    pad2 = np.pad(opaque, 1, mode="constant", constant_values=False)
    has4 = pad2[:-2, 1:-1] & pad2[2:, 1:-1] & pad2[1:-1, :-2] & pad2[1:-1, 2:]
    ring1 = opaque & (~has4)
    top_lit_ol = (
        min(255, int(round(outline_col[0] * 1.18))),
        min(255, int(round(outline_col[1] * 1.16))),
        min(255, int(round(outline_col[2] * 1.10))),
        255,
    )
    ry, rx = np.where(ring1)
    for y, x in zip(ry.tolist(), rx.tolist()):
        is_top_air = (y == 0) or (not opaque[y - 1, x])
        out[y, x] = top_lit_ol if is_top_air else outline_col
    return out


def _downsample_pose_to_cell(
    pose_rgba: np.ndarray,
    scale: float,
    outline_col: Tuple[int, int, int, int],
    patch_luma_thresh: float = 84.0,
    x_offset: int = 0,
    y_bot: int = 93,
) -> np.ndarray:
    del patch_luma_thresh
    sh, sw, _ = pose_rgba.shape
    tw = max(4, int(round(sw * scale)))
    th = max(4, int(round(sh * scale)))
    arr = _cluster_quantize_crop(pose_rgba, tw, th, outline_col, colors=22, cluster_ratio=0.56)
    opaque = arr[:, :, 3] > 127

    work = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    ys, xs = np.where(opaque)
    crop = arr[int(ys.min()) : int(ys.max()) + 1, int(xs.min()) : int(xs.max()) + 1]
    ch, cw, _ = crop.shape
    if ch > y_bot:
        crop = crop[ch - y_bot :, :, :]
        ch = crop.shape[0]
    if cw > CELL_W - 2:
        dx0 = (cw - (CELL_W - 2)) // 2
        crop = crop[:, dx0 : dx0 + CELL_W - 2, :]
        cw = crop.shape[1]

    px = max(1, min(CELL_W - 1 - cw, (CELL_W - cw) // 2 + x_offset))
    py = max(1, y_bot - ch + 1)
    work[py : py + ch, px : px + cw] = crop
    return warm_border_guard(work)


def _make_walk_cell(
    base: np.ndarray,
    step_idx: int,
    split_y: int,
    outline_col: Tuple[int, int, int, int],
    y_bot: int = 93,
    lift_x_side: int = 0,
) -> np.ndarray:
    bob = {0: -1, 1: 0, 2: -1, 3: 1}[step_idx]
    xs_off = {0: 1, 1: 0, 2: -1, 3: 0}[step_idx]
    if bob < 0:
        res = _lift_upper_body(base, split_y=split_y, lift_px=1, x_shift=xs_off)
    elif bob > 0:
        res = crouch_upper_body(base, split_y=split_y, drop_px=1, x_shift=xs_off)
    else:
        res = base.copy()

    if step_idx in (0, 2):
        _, xs = np.where(res[:, :, 3] > 127)
        cx = int(round((int(xs.min()) + int(xs.max())) * 0.5)) + lift_x_side
        half_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
        if step_idx == 0:
            half_mask[split_y + 2 :, :cx] = True
        else:
            half_mask[split_y + 2 :, cx:] = True
        lifted = res.copy()
        ly, lx = np.where(half_mask & (res[:, :, 3] > 127))
        for y, x in zip(ly.tolist(), lx.tolist()):
            lifted[y, x] = (0, 0, 0, 0)
        for y, x in zip(ly.tolist(), lx.tolist()):
            if y - 1 >= split_y:
                lifted[y - 1, x] = res[y, x]
        res = _patch_outline(lifted, y_start=split_y, y_end=y_bot, outline_col=outline_col)
    return warm_border_guard(res)


def _derive_back_from_front(front: np.ndarray, paint_fn: Callable[[np.ndarray], None]) -> np.ndarray:
    back = front.copy()
    paint_fn(back)
    return warm_border_guard(back)


def build_mon_boar() -> np.ndarray:
    poses = _extract_magenta_poses(RAW_GEN_DIR / "mon_boar.png")
    p_idle_f, p_walk_r, p_atk_r, p_grd_f = poses
    OL = rgba(48, 36, 30)
    scale = 56.0 / float(p_idle_f.shape[0])

    c_idle_f = _downsample_pose_to_cell(p_idle_f, scale, OL, patch_luma_thresh=84.0, y_bot=93)
    c_walk_r = _downsample_pose_to_cell(p_walk_r, scale, OL, patch_luma_thresh=84.0, y_bot=93)
    c_atk_r = _downsample_pose_to_cell(p_atk_r, scale, OL, patch_luma_thresh=84.0, x_offset=2, y_bot=93)
    c_grd_f = _downsample_pose_to_cell(p_grd_f, scale, OL, patch_luma_thresh=84.0, y_bot=93)

    # Front Attack (C6): unmistakable low-head bull-ram lunge with wide sweeping curved ivory tusks & splayed stance!
    c_atk_f = crouch_upper_body(c_idle_f, split_y=79, drop_px=5, x_shift=0)
    # Keep rear mossy dorsal rock ridge arched high behind lowered charging head
    yy, xx = np.mgrid[0:CELL_H, 0:CELL_W]
    crest_m = (yy >= 38) & (yy <= 54) & (xx >= 34) & (xx <= 62) & (c_idle_f[:, :, 3] > 127)
    cy_c, cx_c = np.where(crest_m)
    for y, x in zip(cy_c.tolist(), cx_c.tolist()):
        if y - 2 >= 1:
            c_atk_f[y - 2, x] = c_idle_f[y, x]
    # Splay front hooves wider +-3px for wide charging bull-ram stance
    hoof_l = c_atk_f[79:, :46].copy()
    hoof_r = c_atk_f[79:, 50:].copy()
    c_atk_f[79:, :43] = hoof_l[:, 3:]
    c_atk_f[79:, 53:] = hoof_r[:, :-3]
    # Draw bold upward-sweeping curved ivory tusks (+3px wider & taller with crisp 1px dark OL!)
    IVORY_HI = rgba(255, 248, 222)
    IVORY_SH = rgba(230, 198, 134)
    for sign in (-1.0, 1.0):
        for k in range(18):
            t = k / 17.0
            tx = 48.0 + sign * (6.0 + t * 13.5)
            ty = 77.0 - (t ** 1.35) * 12.0
            draw_pixel_line(c_atk_f, tx, ty, tx + sign * 0.5, ty - 0.5, OL, radius=2.0)
    for sign in (-1.0, 1.0):
        for k in range(18):
            t = k / 17.0
            tx = 48.0 + sign * (6.0 + t * 13.5)
            ty = 77.0 - (t ** 1.35) * 12.0
            col_iv = IVORY_HI if t > 0.4 else IVORY_SH
            draw_pixel_line(c_atk_f, tx, ty, tx + sign * 0.4, ty - 0.4, col_iv, radius=1.0 if t < 0.78 else 0.65)
    c_atk_f = _patch_outline(c_atk_f, y_start=30, y_end=93, outline_col=OL)
    for gx, gy in [(43, 68), (53, 68)]:
        if c_atk_f[gy, gx, 3] > 127:
            c_atk_f[gy, gx] = rgba(255, 224, 88)

    # Right Guard (C7): unmistakable hunkered fortified rock-shell crouch (-18% squashed height + tucked snout!)
    op_wr = c_walk_r[:, :, 3] > 127
    yr_w, xr_w = np.where(op_wr)
    boar_crop = c_walk_r[int(yr_w.min()) : int(yr_w.max()) + 1, int(xr_w.min()) : int(xr_w.max()) + 1]
    sq_w = min(CELL_W - 4, int(round(boar_crop.shape[1] * 1.04)))
    sq_h = max(24, int(round(boar_crop.shape[0] * 0.80)))
    boar_sq = np.asarray(
        Image.fromarray(boar_crop, mode="RGBA").resize((sq_w, sq_h), Image.Resampling.NEAREST),
        dtype=np.uint8,
    ).copy()
    c_grd_r = np.zeros_like(c_walk_r)
    px_g = (CELL_W - sq_w) // 2 - 2
    py_g = 94 - sq_h
    c_grd_r[py_g : py_g + sq_h, px_g : px_g + sq_w] = boar_sq
    # Tuck front snout/tusks back -4px & pull dorsal mossy rocks slightly forward/low as an angled rock shield!
    snout_x = px_g + sq_w - 14
    snout_slice = c_grd_r[py_g + 12 :, snout_x : snout_x + 15].copy()
    c_grd_r[py_g + 12 :, snout_x + 2 : snout_x + 16] = (0, 0, 0, 0)
    sn_m = snout_slice[:, :, 3] > 127
    c_grd_r[py_g + 13 : py_g + 13 + snout_slice.shape[0] - 1, snout_x - 3 : snout_x + 12][sn_m[:-1, :]] = snout_slice[:-1, :][sn_m[:-1, :]]
    c_grd_r = _patch_outline(c_grd_r, y_start=36, y_end=93, outline_col=OL)

    def paint_boar_back(cell: np.ndarray) -> None:
        op = cell[:, :, 3] > 127
        ys, xs = np.where(op)
        if not len(ys):
            return
        yt, yb = int(ys.min()), int(ys.max())
        cx = int(round((int(xs.min()) + int(xs.max())) * 0.5))
        p_in = np.pad(op, 1, mode="constant", constant_values=False)
        int_m = p_in[:-2, 1:-1] & p_in[2:, 1:-1] & p_in[1:-1, :-2] & p_in[1:-1, 2:]
        cy_rump = yt + 31.0
        for y in range(yt + 15, min(CELL_H - 3, yb - 3)):
            for x in range(max(1, cx - 18), min(CELL_W - 1, cx + 19)):
                if not int_m[y, x]:
                    continue
                col = cell[y, x]
                ell = ((x - cx) / 11.5) ** 2 + ((y - cy_rump) / 15.5) ** 2
                # Organic shaggy fur edge (irregular radius wobble so no oval stamp edge!)
                jag_ell = ell + 0.18 * math.sin(x * 1.4 + y * 0.9)
                is_tusk = col[0] > 152 and col[1] > 130 and col[2] > 82 and (y >= yt + 26)
                is_eye = col[0] > 170 and col[1] > 110 and col[2] < 85 and y <= yt + 33
                if jag_ell <= 0.85 or ((ell <= 1.25) and (is_tusk or is_eye or abs(x - cx) <= 8)) or is_tusk or is_eye:
                    # Shaggy boar fur streaks matching original mahogany ramp (top-left lit -> umber bottom)
                    streak = ((x * 5 + y * 3) % 7) - 3
                    lit = -((x - cx) * 0.35 + (y - cy_rump) * 0.45) + streak * 0.6
                    if abs(x - cx) <= 1 and (yt + 25 <= y <= yt + 30):
                        cell[y, x] = rgba(96, 56, 34)
                    elif lit > 1.8:
                        cell[y, x] = rgba(182, 118, 66)
                    elif lit > -0.6:
                        cell[y, x] = rgba(148, 92, 52)
                    elif lit > -3.0:
                        cell[y, x] = rgba(118, 70, 42)
                    else:
                        cell[y, x] = rgba(94, 54, 34)

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    r0_frames = [
        c_idle_f,
        _lift_upper_body(c_idle_f, split_y=76, lift_px=1, x_shift=0),
        _make_walk_cell(c_idle_f, 0, split_y=77, outline_col=OL, y_bot=93),
        _make_walk_cell(c_idle_f, 1, split_y=77, outline_col=OL, y_bot=93),
        _make_walk_cell(c_idle_f, 2, split_y=77, outline_col=OL, y_bot=93),
        _make_walk_cell(c_idle_f, 3, split_y=77, outline_col=OL, y_bot=93),
        c_atk_f,
        c_grd_f,
    ]
    r2_frames = [
        c_walk_r,
        _lift_upper_body(c_walk_r, split_y=77, lift_px=1, x_shift=0),
        _make_walk_cell(c_walk_r, 0, split_y=79, outline_col=OL, y_bot=93, lift_x_side=3),
        _make_walk_cell(c_walk_r, 1, split_y=79, outline_col=OL, y_bot=93, lift_x_side=3),
        _make_walk_cell(c_walk_r, 2, split_y=79, outline_col=OL, y_bot=93, lift_x_side=3),
        _make_walk_cell(c_walk_r, 3, split_y=79, outline_col=OL, y_bot=93, lift_x_side=3),
        c_atk_r,
        c_grd_r,
    ]
    for col in range(COLS):
        set_cell(sheet, 0, col, warm_border_guard(r0_frames[col]))
        set_cell(sheet, 1, col, _derive_back_from_front(r0_frames[col], paint_boar_back))
        c2 = warm_border_guard(r2_frames[col])
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


def build_mon_wind_hawk() -> np.ndarray:
    poses = _extract_magenta_poses(RAW_GEN_DIR / "mon_wind_hawk.png")
    p_idle_f, p_glide_r, p_atk_r, p_grd_f = poses
    OL = rgba(48, 38, 32)
    scale = 60.0 / float(p_idle_f.shape[0])
    HOVER_Y = 85  # hovers cleanly ~8px above contact shadow!

    c_idle_f = _downsample_pose_to_cell(p_idle_f, scale, OL, y_bot=HOVER_Y)
    c_glide_r = _downsample_pose_to_cell(p_glide_r, scale, OL, y_bot=HOVER_Y)
    c_atk_r = _downsample_pose_to_cell(p_atk_r, scale, OL, x_offset=2, y_bot=87)
    c_grd_f = _downsample_pose_to_cell(p_grd_f, scale, OL, y_bot=HOVER_Y)

    def _stamp_windbell_charm(cell: np.ndarray, bx: int, by: int) -> None:
        """Paint crisp 6x7px outlined antique-gold windbell charm + sky-cyan cord on lower throat."""
        B_OL = rgba(68, 46, 22)
        B_DK = rgba(168, 114, 34)
        B_MD = rgba(238, 178, 54)
        B_HI = rgba(255, 238, 138)
        C_CY = rgba(94, 226, 248)
        # 6x7 readable gold bell sprite: sky-cyan 2px cord, gold dome, bright left highlight, dark lip & gold clapper
        bell_rows = {
            -2: (-1, [C_CY, C_CY, C_CY]),
            -1: (-2, [B_OL, B_MD, B_HI, B_DK, B_OL]),
             0: (-2, [B_OL, B_HI, B_MD, B_DK, B_OL]),
             1: (-2, [B_OL, B_MD, B_HI, B_MD, B_OL]),
             2: (-3, [B_OL, B_MD, B_HI, B_MD, B_DK, B_OL]),
             3: (-3, [B_OL, B_OL, B_DK, B_DK, B_OL, B_OL]),
             4: (-1, [B_OL, B_HI, B_OL]),
        }
        for dy, (dx0, cols_row) in bell_rows.items():
            for i, col in enumerate(cols_row):
                px, py = bx + dx0 + i, by + dy
                if 1 <= px < CELL_W - 1 and 1 <= py < CELL_H - 1:
                    cell[py, px] = col

    _stamp_windbell_charm(c_idle_f, 48, 44)
    _stamp_windbell_charm(c_glide_r, 66, 56)
    _stamp_windbell_charm(c_atk_r, 67, 56)
    _stamp_windbell_charm(c_grd_f, 48, 42)

    # Wing-flap hover cycle helper for airborne hawk (continuous gap-free vertical shear + hover bob!)
    def make_flap_cell(base: np.ndarray, phase: int, front_view: bool) -> np.ndarray:
        if phase == 1:
            return base.copy()
        dy_body = {0: -2, 2: -1, 3: 2}[phase]
        wing_tip_dy = {0: -4, 2: -2, 3: 3}[phase]
        res = np.zeros_like(base)
        op = base[:, :, 3] > 127
        ys_b, xs_b = np.where(op)
        cx_b = int(round((int(xs_b.min()) + int(xs_b.max())) * 0.5))
        for y in range(1, CELL_H - 1):
            for x in range(1, CELL_W - 1):
                if not op[y, x]:
                    continue
                if front_view:
                    t_wing = min(1.0, max(0.0, (abs(x - cx_b) - 8.0) / 14.0))
                else:
                    t_wing = min(1.0, max(0.0, (cx_b - x - 2.0) / 16.0))
                shift = int(round(dy_body * (1.0 - t_wing) + wing_tip_dy * t_wing))
                ny = max(1, min(92, y + shift))
                res[ny, x] = base[y, x]
        res_op = res[:, :, 3] > 127
        for y in range(2, CELL_H - 2):
            for x in range(2, CELL_W - 2):
                if not res_op[y, x] and res_op[y - 1, x] and res_op[y + 1, x]:
                    res[y, x] = res[y - 1, x]
        return warm_border_guard(_patch_outline(res, y_start=1, y_end=92, outline_col=OL))

    # Front Attack (C6): UNMISTAKABLE connected high V-wing diving talon strike!
    c_atk_f = np.zeros_like(c_idle_f)
    op_f = c_idle_f[:, :, 3] > 127
    _, xs_f = np.where(op_f)
    cx_f = int(round((int(xs_f.min()) + int(xs_f.max())) * 0.5))
    yy, xx = np.mgrid[0:CELL_H, 0:CELL_W]
    wing_l = op_f & (xx <= cx_f - 7)
    wing_r = op_f & (xx >= cx_f + 7)
    body_c = op_f & (np.abs(xx - cx_f) <= 9)
    # Drop body +5px into diving swoop & rotate wings around NEW lowered shoulder pivot (y=42+5=47) by -38/+38 deg so joints connect seamlessly!
    for y in range(2, 86):
        for x in range(cx_f - 10, cx_f + 11):
            if body_c[y, x]:
                c_atk_f[min(91, y + 5), x] = c_idle_f[y, x]
    l_up = _rotate_part_nn(c_idle_f, wing_l, pivot_src=(float(cx_f - 8), 42.0), pivot_dst=(float(cx_f - 7), 47.0), deg_ccw=-38.0)
    r_up = _rotate_part_nn(c_idle_f, wing_r, pivot_src=(float(cx_f + 8), 42.0), pivot_dst=(float(cx_f + 7), 47.0), deg_ccw=38.0)
    composite_layer(c_atk_f, l_up)
    composite_layer(c_atk_f, r_up)
    # Paint solid shoulder feather joints so wings stay 100% attached to shoulders & strip any 1px stray speck
    draw_pixel_line(c_atk_f, float(cx_f - 8), 47.0, float(cx_f - 13), 43.0, rgba(196, 138, 66), radius=2.2)
    draw_pixel_line(c_atk_f, float(cx_f + 8), 47.0, float(cx_f + 13), 43.0, rgba(196, 138, 66), radius=2.2)
    # Drop any disconnected small feather specks (<15px) left behind by wing rotation
    op_a = c_atk_f[:, :, 3] > 127
    lbl_a = np.zeros((CELL_H, CELL_W), dtype=np.int32)
    ca_id = 0
    for yy_i in range(CELL_H):
        for xx_i in np.flatnonzero(op_a[yy_i]):
            xx_i = int(xx_i)
            if lbl_a[yy_i, xx_i] != 0:
                continue
            ca_id += 1
            qa = deque([(yy_i, xx_i)])
            lbl_a[yy_i, xx_i] = ca_id
            pts_a = []
            while qa:
                cy_a, cx_a = qa.popleft()
                pts_a.append((cy_a, cx_a))
                for dy_a in (-1, 0, 1):
                    for dx_a in (-1, 0, 1):
                        ny_a, nx_a = cy_a + dy_a, cx_a + dx_a
                        if 0 <= ny_a < CELL_H and 0 <= nx_a < CELL_W and op_a[ny_a, nx_a] and lbl_a[ny_a, nx_a] == 0:
                            lbl_a[ny_a, nx_a] = ca_id
                            qa.append((ny_a, nx_a))
            if len(pts_a) < 15:
                for py_a, px_a in pts_a:
                    c_atk_f[py_a, px_a] = (0, 0, 0, 0)
    c_atk_f = warm_border_guard(_patch_outline(c_atk_f, y_start=1, y_end=92, outline_col=OL))
    for tx, ty in [(cx_f - 6, 81), (cx_f - 5, 82), (cx_f + 6, 81), (cx_f + 5, 82), (cx_f - 4, 85), (cx_f + 4, 85)]:
        c_atk_f[ty, tx] = rgba(255, 224, 108)
        c_atk_f[ty + 1, tx] = OL
    _stamp_windbell_charm(c_atk_f, cx_f, 50)

    # Right Guard (C7): derived cleanly from Pose [3] folded-wing shield cocoon facing rightward (single bell from c_grd_f!)
    c_grd_r = _rotate_part_nn(c_grd_f, c_grd_f[:, :, 3] > 127, pivot_src=(48.0, 56.0), pivot_dst=(48.0, 57.0), deg_ccw=8.0)
    yg_r, xg_r = np.where(c_grd_r[:, :, 3] > 127)
    yt_g = int(yg_r.min())
    cx_g = int(round((int(xg_r.min()) + int(xg_r.max())) * 0.5))
    for bx, by in [(cx_g + 8, yt_g + 15), (cx_g + 9, yt_g + 15), (cx_g + 10, yt_g + 16), (cx_g + 11, yt_g + 17)]:
        c_grd_r[by, bx] = rgba(255, 212, 86)
        c_grd_r[by + 1, bx] = OL
    c_grd_r = warm_border_guard(_patch_outline(c_grd_r, y_start=1, y_end=92, outline_col=OL))

    def paint_hawk_back(cell: np.ndarray) -> None:
        op = cell[:, :, 3] > 127
        ys, xs = np.where(op)
        if not len(ys):
            return
        yt = int(ys.min())
        cx = int(round((int(xs.min()) + int(xs.max())) * 0.5))
        p_in = np.pad(op, 1, mode="constant", constant_values=False)
        int_m = p_in[:-2, 1:-1] & p_in[2:, 1:-1] & p_in[1:-1, :-2] & p_in[1:-1, 2:]
        # Tapered anatomical nape + dorsal V-chevron feather cloak (zero rectangular block!)
        for y in range(yt + 8, min(CELL_H - 4, yt + 48)):
            t_y = (y - (yt + 8)) / 40.0
            hw = 5.2 + 3.8 * math.sin(t_y * math.pi)
            for x in range(max(1, int(cx - hw)), min(CELL_W - 1, int(cx + hw + 1))):
                if not int_m[y, x]:
                    continue
                if ((x - cx) / max(hw, 1.0)) ** 2 > 1.0:
                    continue
                v_row = (y + int(abs(x - cx) * 0.8)) % 4
                if v_row == 0:
                    cell[y, x] = rgba(122, 74, 38)
                elif x < cx:
                    cell[y, x] = rgba(196, 138, 72) if v_row == 1 else rgba(168, 112, 54)
                else:
                    cell[y, x] = rgba(164, 108, 52) if v_row == 1 else rgba(140, 88, 42)

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    r0_frames = [
        c_idle_f,
        _lift_upper_body(c_idle_f, split_y=68, lift_px=2, x_shift=0),
        make_flap_cell(c_idle_f, 0, True),
        make_flap_cell(c_idle_f, 1, True),
        make_flap_cell(c_idle_f, 2, True),
        make_flap_cell(c_idle_f, 3, True),
        c_atk_f,
        c_grd_f,
    ]
    r2_frames = [
        c_glide_r,
        _lift_upper_body(c_glide_r, split_y=68, lift_px=2, x_shift=0),
        make_flap_cell(c_glide_r, 0, False),
        make_flap_cell(c_glide_r, 1, False),
        make_flap_cell(c_glide_r, 2, False),
        make_flap_cell(c_glide_r, 3, False),
        c_atk_r,
        c_grd_r,
    ]
    for col in range(COLS):
        set_cell(sheet, 0, col, warm_border_guard(r0_frames[col]))
        set_cell(sheet, 1, col, _derive_back_from_front(r0_frames[col], paint_hawk_back))
        c2 = warm_border_guard(r2_frames[col])
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


def _prepare_golem_right_attack(pose2: np.ndarray, scale: float, outline_col: Tuple[int, int, int, int]) -> np.ndarray:
    """Scale pose[2] colossal raised fists cleanly with 16-bit cel-clusters into 96x96 (y=2..93)."""
    sh, sw, _ = pose2.shape
    tw, th = int(round(sw * scale)), int(round(sh * scale))
    arr = _cluster_quantize_crop(pose2, tw, th, outline_col, colors=22, cluster_ratio=0.56)
    op = arr[:, :, 3] > 127

    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    px0 = (CELL_W - tw) // 2 + 2
    y_shift = 94 - th
    for sy in range(23, th):
        dy = sy + y_shift
        if 1 <= dy <= 93:
            cell[dy, px0 : px0 + tw] = arr[sy]
    for sy in range(0, 32):
        for sx in range(tw):
            if not op[sy, sx]:
                continue
            if sx <= 22:
                dy = max(2, min(92, sy + y_shift + 14))
                dx = max(1, min(CELL_W - 2, px0 + sx - 3))
                cell[dy, dx] = arr[sy, sx]
            elif sx >= 38:
                dy = max(2, min(92, sy + y_shift + 14))
                dx = max(1, min(CELL_W - 2, px0 + sx + 2))
                cell[dy, dx] = arr[sy, sx]

    # Clean 1px warm outline around re-joined shoulder/fist contour
    op2 = cell[:, :, 3] > 127
    p2 = np.pad(op2, 1, mode="constant", constant_values=False)
    has4 = p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:]
    ring1 = op2 & (~has4)
    rgb = cell[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    by, bx = np.where(ring1 & (luma >= 84.0))
    for y, x in zip(by.tolist(), bx.tolist()):
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 1 <= ny <= 93 and 1 <= nx < CELL_W - 1 and not op2[ny, nx]:
                cell[ny, nx] = outline_col
    return warm_border_guard(cell)


def build_mon_cliff_golem() -> np.ndarray:
    poses = _extract_magenta_poses(RAW_GEN_DIR / "mon_cliff_golem.png")
    p_idle_f, p_walk_r, p_atk_r, p_grd_f = poses
    OL = rgba(46, 38, 34)
    scale = 92.0 / float(p_idle_f.shape[0])

    c_idle_f = _downsample_pose_to_cell(p_idle_f, scale, OL, patch_luma_thresh=84.0, y_bot=93)
    c_walk_r = _downsample_pose_to_cell(p_walk_r, scale, OL, patch_luma_thresh=84.0, y_bot=93)
    c_atk_r = _prepare_golem_right_attack(p_atk_r, scale, OL)
    c_grd_f = _downsample_pose_to_cell(p_grd_f, scale, OL, patch_luma_thresh=84.0, y_bot=93)

    def _accent_sacred_bell(cell: np.ndarray, bx: int, by: int, eye_pts: List[Tuple[int, int]]) -> None:
        """Give Zephyrus's chest Sacred Bronze Bell gleaming gold contrast & sharp glowing eyes."""
        bell_cols = {
            (0, -4): rgba(242, 182, 68),
            (-1, -3): rgba(232, 168, 56), (0, -3): rgba(255, 224, 118), (1, -3): rgba(196, 132, 42),
            (-2, -2): rgba(212, 148, 48), (-1, -2): rgba(255, 232, 128), (0, -2): rgba(238, 174, 62), (1, -2): rgba(174, 112, 34), (2, -2): rgba(124, 74, 24),
            (-2, -1): rgba(228, 164, 54), (-1, -1): rgba(255, 236, 142), (0, -1): rgba(232, 166, 56), (1, -1): rgba(164, 104, 30), (2, -1): rgba(116, 68, 22),
            (-3, 0): rgba(188, 124, 38), (-2, 0): rgba(255, 228, 120), (-1, 0): rgba(244, 186, 68), (0, 0): rgba(198, 136, 44), (1, 0): rgba(146, 88, 26), (2, 0): rgba(108, 62, 20),
            (-3, 1): rgba(132, 82, 26), (-2, 1): rgba(236, 172, 62), (-1, 1): rgba(218, 152, 48), (0, 1): rgba(176, 116, 34), (1, 1): rgba(124, 74, 24), (2, 1): rgba(94, 54, 18),
            (0, 2): rgba(255, 228, 118),
        }
        for (dx, dy), col in bell_cols.items():
            px, py = bx + dx, by + dy
            if 1 <= px < CELL_W - 1 and 1 <= py < CELL_H - 1 and cell[py, px, 3] > 127:
                cell[py, px] = col
        for ex, ey in eye_pts:
            if 1 <= ex < CELL_W - 1 and 1 <= ey < CELL_H - 1 and cell[ey, ex, 3] > 127:
                cell[ey, ex] = rgba(255, 244, 176)

    _accent_sacred_bell(c_idle_f, 47, 41, [(45, 16), (49, 16)])
    _accent_sacred_bell(c_walk_r, 56, 42, [(53, 17), (54, 17)])
    _accent_sacred_bell(c_atk_r, 54, 44, [(51, 20), (52, 20)])
    _accent_sacred_bell(c_grd_f, 47, 43, [(45, 20), (49, 20)])

    # Front Attack (C6): Titanic Double-Fist Overhead Slam!
    # Start from c_idle_f (clear hanging side forearms below y=36), crouch stance +2px,
    # and graft BOTH REAL massive bent overhead raised stone arms & rune fists from c_atk_r!
    c_atk_f = crouch_upper_body(c_idle_f, split_y=72, drop_px=2, x_shift=0)
    yy, xx = np.mgrid[0:CELL_H, 0:CELL_W]
    c_atk_f[(yy >= 36) & ((xx <= 29) | (xx >= 66))] = (0, 0, 0, 0)
    # Extract left & right raised rune arms+fists cleanly from c_atk_r (gap around crown x=42..58!)
    atk_op = c_atk_r[:, :, 3] > 127
    l_raised = np.zeros_like(c_atk_r)
    l_raised[(yy <= 38) & (xx <= 41) & atk_op] = c_atk_r[(yy <= 38) & (xx <= 41) & atk_op]
    r_raised = np.zeros_like(c_atk_r)
    r_raised[(yy <= 38) & (xx >= 59) & atk_op] = c_atk_r[(yy <= 38) & (xx >= 59) & atk_op]
    # Place symmetric overhead fists outward above left/right stone pauldrons (clear of crown!)
    l_arm_placed = _rotate_part_nn(l_raised, l_raised[:, :, 3] > 127, pivot_src=(33.0, 34.0), pivot_dst=(27.0, 38.0), deg_ccw=-8.0)
    r_arm_placed = _rotate_part_nn(r_raised, r_raised[:, :, 3] > 127, pivot_src=(67.0, 34.0), pivot_dst=(70.0, 38.0), deg_ccw=8.0)
    composite_layer(c_atk_f, l_arm_placed)
    composite_layer(c_atk_f, r_arm_placed)
    c_atk_f = _patch_outline(c_atk_f, y_start=1, y_end=93, outline_col=OL)

    # Right Guard (C7): hunkered stone fortress brace facing right + raised forward shield-fist
    c_grd_r = crouch_upper_body(c_walk_r, split_y=72, drop_px=4, x_shift=-2)
    c_grd_r = _patch_outline(c_grd_r, y_start=1, y_end=93, outline_col=OL)

    def paint_golem_back(cell: np.ndarray) -> None:
        op = cell[:, :, 3] > 127
        ys, xs = np.where(op)
        if not len(ys):
            return
        yt = int(ys.min())
        torso_xs = xs[(ys >= yt + 24) & (ys <= yt + 48) & (xs >= 30) & (xs <= 66)]
        cx = int(round(float(np.median(torso_xs)))) if len(torso_xs) else 48
        p_in = np.pad(op, 1, mode="constant", constant_values=False)
        int_m = p_in[:-2, 1:-1] & p_in[2:, 1:-1] & p_in[1:-1, :-2] & p_in[1:-1, 2:]
        # Smooth anatomical carved sandstone head backplate (elliptical!)
        for y in range(yt + 8, min(CELL_H - 1, yt + 22)):
            for x in range(max(1, cx - 6), min(CELL_W - 1, cx + 7)):
                if not int_m[y, x]:
                    continue
                if ((x - cx) / 5.2) ** 2 + ((y - (yt + 15)) / 6.2) ** 2 <= 1.0:
                    cell[y, x] = rgba(164, 146, 114) if x < cx else rgba(128, 112, 86)
        # Tapered carved monolith dorsal backplate with weathered mortar cracks & moss texture
        for y in range(yt + 22, min(CELL_H - 4, yt + 49)):
            t_y = (y - (yt + 22)) / 27.0
            hw = 9.2 * (1.0 - 0.32 * t_y * t_y)
            for x in range(max(1, int(cx - hw)), min(CELL_W - 1, int(cx + hw + 1))):
                if not int_m[y, x]:
                    continue
                is_mortar = (abs(x - cx) <= 1 and (y % 4 != 0)) or (y in (yt + 31, yt + 41) and abs(x - cx) <= int(hw - 2))
                is_moss = ((x * 7 + y * 11) % 13 < 3) and (y <= yt + 32 or abs(x - cx) >= hw - 3.0)
                if is_moss:
                    cell[y, x] = rgba(102, 134, 58)
                elif is_mortar or abs(x - cx) >= hw - 1.1:
                    cell[y, x] = rgba(98, 84, 66)
                elif (x - cx) * 0.45 + (y - (yt + 28)) * 0.3 + ((x + y) % 3 - 1) * 0.6 < 0:
                    cell[y, x] = rgba(188, 170, 132)
                else:
                    cell[y, x] = rgba(144, 126, 94)

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    r0_frames = [
        c_idle_f,
        _lift_upper_body(c_idle_f, split_y=72, lift_px=1, x_shift=0),
        _make_walk_cell(c_idle_f, 0, split_y=72, outline_col=OL, y_bot=93),
        _make_walk_cell(c_idle_f, 1, split_y=72, outline_col=OL, y_bot=93),
        _make_walk_cell(c_idle_f, 2, split_y=72, outline_col=OL, y_bot=93),
        _make_walk_cell(c_idle_f, 3, split_y=72, outline_col=OL, y_bot=93),
        c_atk_f,
        c_grd_f,
    ]
    r2_frames = [
        c_walk_r,
        _lift_upper_body(c_walk_r, split_y=72, lift_px=1, x_shift=0),
        _make_walk_cell(c_walk_r, 0, split_y=72, outline_col=OL, y_bot=93),
        _make_walk_cell(c_walk_r, 1, split_y=72, outline_col=OL, y_bot=93),
        _make_walk_cell(c_walk_r, 2, split_y=72, outline_col=OL, y_bot=93),
        _make_walk_cell(c_walk_r, 3, split_y=72, outline_col=OL, y_bot=93),
        c_atk_r,
        c_grd_r,
    ]
    for col in range(COLS):
        set_cell(sheet, 0, col, warm_border_guard(r0_frames[col]))
        set_cell(sheet, 1, col, _derive_back_from_front(r0_frames[col], paint_golem_back))
        c2 = warm_border_guard(r2_frames[col])
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


def verify_sheet(name: str, sh: np.ndarray, expected_y_bot: int) -> Dict[str, object]:
    assert sh.shape == (ROWS * CELL_H, COLS * CELL_W, 4), f"{name} bad shape {sh.shape}"
    assert sh.dtype == np.uint8
    semi = int(np.sum((sh[:, :, 3] > 0) & (sh[:, :, 3] < 255)))
    assert semi == 0, f"{name} has {semi} semi-transparent pixels"

    opaque_m = sh[:, :, 3] > 127
    mr = sh[:, :, 0].astype(np.int16)
    mg = sh[:, :, 1].astype(np.int16)
    mb = sh[:, :, 2].astype(np.int16)
    mag_fringe = int(np.sum(opaque_m & (mr > 190) & (mb > 190) & (mg < 80)))
    assert mag_fringe == 0, f"{name} has {mag_fringe} magenta fringe pixels!"

    worst_luma = 255.0
    for r in range(ROWS):
        for c in range(COLS):
            cell = get_cell(sh, r, c)
            opaque = cell[:, :, 3] > 127
            assert np.any(opaque), f"{name} R{r}C{c} empty!"
            pad = np.pad(opaque, 1, mode="constant", constant_values=False)
            has4 = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
            ring1 = opaque & (~has4)
            rgb = cell[:, :, :3].astype(np.float32)
            luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
            c_min = float(np.min(luma[ring1]))
            worst_luma = min(worst_luma, c_min)
            assert c_min >= 43.5, f"{name} R{r}C{c} min_luma={c_min:.2f} < 43.5"

    c0 = get_cell(sh, 0, 0)
    ys, xs = np.where(c0[:, :, 3] > 127)
    y_min, y_max = int(ys.min()), int(ys.max())
    assert y_max == expected_y_bot, f"{name} R0C0 bottom y={y_max} != {expected_y_bot}"
    span_h = y_max - y_min + 1

    for c in range(COLS):
        r2 = get_cell(sh, 2, c)
        r3 = get_cell(sh, 3, c)
        assert np.array_equal(r3, r2[:, ::-1]), f"{name} R3C{c} != mirror(R2C{c})"

    for r in range(ROWS):
        c0_r = get_cell(sh, r, 0)
        c6_r = get_cell(sh, r, 6)
        c7_r = get_cell(sh, r, 7)
        diff6 = int(np.sum(np.any(c0_r != c6_r, axis=-1)))
        diff7 = int(np.sum(np.any(c0_r != c7_r, axis=-1)))
        assert diff6 >= 45, f"{name} R{r}C6 too close to idle ({diff6}px)"
        assert diff7 >= 45, f"{name} R{r}C7 too close to idle ({diff7}px)"

    # Ensure Front C6 (Attack) is genuinely distinct from Front C7 (Guard)
    c6_f = get_cell(sh, 0, 6)
    c7_f = get_cell(sh, 0, 7)
    diff67 = int(np.sum(np.any(c6_f != c7_f, axis=-1)))
    assert diff67 >= 80, f"{name} R0C6 too close to R0C7 ({diff67}px)"

    return {
        "name": name,
        "size": [COLS * CELL_W, ROWS * CELL_H],
        "r0c0_height_px": span_h,
        "r0c0_bbox": [int(xs.min()), y_min, int(xs.max()), y_max],
        "min_border_luma": round(worst_luma, 2),
        "mag_fringe": mag_fringe,
        "semi_alpha": semi,
        "front_c6_vs_c7_diff_px": diff67,
    }


def build_qa_sheet(monster_sheets: Dict[str, np.ndarray]) -> None:
    scale = 4
    tw = CELL_W * scale
    th = CELL_H * scale
    pad_x = 16
    pad_y = 30
    aren_sh = np.asarray(Image.open(R36_CHARS_DIR / "aren_sheet.png").convert("RGBA"), dtype=np.uint8)
    baron_sh = np.asarray(Image.open(R36_CHARS_DIR / "baron_sheet.png").convert("RGBA"), dtype=np.uint8)
    sheets = {
        "aren": aren_sh,
        "baron": baron_sh,
        **monster_sheets,
    }
    order = ["aren", "baron", "mon_boar", "mon_wind_hawk", "mon_cliff_golem"]
    cols_view = [
        (0, 0, "Front C0 (Idle)"),
        (2, 2, "Right C2 (Walk)"),
        (0, 6, "Front C6 (Attack)"),
        (2, 6, "Right C6 (Attack)"),
        (0, 7, "Front C7 (Guard)"),
        (2, 7, "Right C7 (Guard)"),
    ]
    w = len(cols_view) * tw + (len(cols_view) + 1) * pad_x
    h = len(order) * (th + pad_y) + pad_y + 44
    board = Image.new("RGBA", (w, h), (26, 30, 38, 255))
    draw = ImageDraw.Draw(board)
    font = ImageFont.load_default()
    draw.text(
        (pad_x, 12),
        "R37 Emerald Highlands Monster Sprites QA (4x Nearest) | Aren & Baron Scale/Style Ref + 3 New R37 Monsters",
        fill=(250, 226, 156, 255),
        font=font,
    )

    for ri, key in enumerate(order):
        sh = sheets[key]
        is_mon = key.startswith("mon_")
        bg_col = (44, 52, 48, 255) if is_mon else (40, 48, 60, 255)
        border_col = (120, 200, 140, 255) if is_mon else (110, 175, 235, 255)
        for ci, (sr, sc, lbl) in enumerate(cols_view):
            ox = pad_x + ci * (tw + pad_x)
            oy = 40 + pad_y + ri * (th + pad_y)
            draw.rectangle([ox, oy, ox + tw, oy + th], fill=bg_col, outline=border_col, width=2)
            cell = get_cell(sh, sr, sc)
            im4 = Image.fromarray(cell, mode="RGBA").resize((tw, th), Image.Resampling.NEAREST)
            board.paste(im4, (ox, oy), im4)
            draw.text((ox + 6, oy - 16), f"{key} | {lbl}", fill=(228, 238, 248, 255), font=font)

    QA_DIR.mkdir(parents=True, exist_ok=True)
    board.save(QA_PATH, format="PNG", optimize=False)


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    built: Dict[str, Tuple[np.ndarray, int]] = {
        "mon_boar": (build_mon_boar(), 93),
        "mon_wind_hawk": (build_mon_wind_hawk(), 85),
        "mon_cliff_golem": (build_mon_cliff_golem(), 93),
    }

    summary: List[Dict[str, object]] = []
    mon_only: Dict[str, np.ndarray] = {}
    for key, (sh, y_bot) in built.items():
        stats = verify_sheet(key, sh, expected_y_bot=y_bot)
        out_p = OUT_DIR / f"{key}_sheet.png"
        Image.fromarray(sh, mode="RGBA").save(out_p, format="PNG", optimize=False)
        summary.append(stats)
        mon_only[key] = sh

    build_qa_sheet(mon_only)
    print(json.dumps({"sheets": summary, "qa_path": str(QA_PATH)}, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
