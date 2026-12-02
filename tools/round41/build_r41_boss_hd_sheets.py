#!/usr/bin/env python3
"""Build Round 41 HD Boss/Captain Sprite Sheets & Contact Shadow AO Decal into scratch/r41_boss_hd/.

Generates (without modifying godot_project/ or launching Godot):
  - scratch/r41_boss_hd/mon_siphon_golem_sheet.png      (2048x1024 RGBA8, 8x4 x 256x256)
  - scratch/r41_boss_hd/mon_road_bandit_boss_sheet.png  (1536x768  RGBA8, 8x4 x 192x192)
  - scratch/r41_boss_hd/contact_shadow_ao.png           (256x256   RGBA8, RGB=(10,14,24), peak alpha ~0.86)
  - scratch/r41_boss_hd/r41_boss_hd_metrics.json
  - scratch/r41_boss_hd/boss_hd_qa.png                  (R40 vs R41 visual comparison)
"""

from __future__ import annotations

import json
import math
from collections import deque
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
RAW_DIR = REPO_ROOT / "deliverables" / "round40" / "gen_raw"
R40_DIR = REPO_ROOT / "godot_project" / "assets" / "round40_polish_ch1" / "sprites" / "monsters"
R41_AO_ORIG = REPO_ROOT / "godot_project" / "assets" / "round41" / "textures" / "contact_shadow_ao.png"
OUT_DIR = REPO_ROOT / "scratch" / "r41_boss_hd"

COLS = 8
ROWS = 4
MIN_OUTLINE_LUMA = 44.8

SPECS = [
    {
        "key": "mon_siphon_golem",
        "out_name": "mon_siphon_golem_sheet.png",
        "r40_name": "mon_siphon_golem_sheet.png",
        "master": "mon_siphon_golem_master.jpg",
        "name_zh": "失控汲风魔像·零号试作 (4.00m -> 256x256 HD / 0.0170m per px)",
        "cell_w": 256,
        "cell_h": 256,
        "target_h": 235,
        "max_w": 240,
        "foot_y": 247,
        "stride_dx": 5.0,
        "stride_dy": -4.0,
        "atk_scale_mult": 1.04,
    },
    {
        "key": "mon_road_bandit_boss",
        "out_name": "mon_road_bandit_boss_sheet.png",
        "r40_name": "mon_road_bandit_sheet.png",
        "master": "mon_road_bandit_master.jpg",
        "name_zh": "赤铁劫道队长·格雷 (2.20m -> 192x192 HD / 0.0149m per px)",
        "cell_w": 192,
        "cell_h": 192,
        "target_h": 148,
        "max_w": 176,
        "foot_y": 185,
        "stride_dx": 4.0,
        "stride_dy": -3.0,
        "atk_scale_mult": 1.0,
    },
]


def _extract_five_poses_2d(img_path: Path, min_area: int = 1200) -> List[np.ndarray]:
    """Border-connected flood-fill chroma-key extraction on #FF00FF with magenta spill removal."""
    arr = np.asarray(Image.open(img_path).convert("RGB"), dtype=np.uint8)
    h, w, _ = arr.shape
    r = arr[:, :, 0].astype(np.int16)
    g = arr[:, :, 1].astype(np.int16)
    b = arr[:, :, 2].astype(np.int16)

    mag_ex = np.minimum(r, b) - g
    bg_cand = ((r > 148) & (b > 138) & (mag_ex > 38)) | ((mag_ex > 24) & ((r + b) > 190))

    bg = np.zeros((h, w), dtype=bool)
    q_bg: deque[Tuple[int, int]] = deque()
    for x in range(w):
        if bg_cand[0, x]:
            bg[0, x] = True
            q_bg.append((0, x))
        if bg_cand[h - 1, x]:
            bg[h - 1, x] = True
            q_bg.append((h - 1, x))
    for y in range(1, h - 1):
        if bg_cand[y, 0]:
            bg[y, 0] = True
            q_bg.append((y, 0))
        if bg_cand[y, w - 1]:
            bg[y, w - 1] = True
            q_bg.append((y, w - 1))
    while q_bg:
        cy, cx = q_bg.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and bg_cand[ny, nx]:
                bg[ny, nx] = True
                q_bg.append((ny, nx))

    pure_mag = (r > 145) & (b > 135) & (mag_ex > 55)
    bg = bg | pure_mag

    fg = ~bg
    # Trim corner watermarks if any
    fg[max(0, h - 18) :, max(0, w - 18) :] = False

    bg_pad = np.pad(bg, 1, mode="constant", constant_values=True)
    near_bg = (
        bg_pad[:-2, 1:-1]
        | bg_pad[2:, 1:-1]
        | bg_pad[1:-1, :-2]
        | bg_pad[1:-1, 2:]
        | bg_pad[:-2, :-2]
        | bg_pad[:-2, 2:]
        | bg_pad[2:, :-2]
        | bg_pad[2:, 2:]
    )
    nb_pad = np.pad(near_bg, 1, mode="constant", constant_values=True)
    near_bg2 = (
        near_bg
        | nb_pad[:-2, 1:-1]
        | nb_pad[2:, 1:-1]
        | nb_pad[1:-1, :-2]
        | nb_pad[1:-1, 2:]
    )
    fg[fg & near_bg & (mag_ex > 14)] = False
    fg[fg & near_bg2 & (mag_ex > 24)] = False

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = arr
    rgba[fg, 3] = 255

    pink_cast = fg & (mag_ex > 8) & near_bg2
    if np.any(pink_cast):
        rgba[pink_cast, 0] = np.clip(np.minimum(r[pink_cast], g[pink_cast] + 10), 0, 255).astype(np.uint8)
        rgba[pink_cast, 2] = np.clip(np.minimum(b[pink_cast], g[pink_cast] + 8), 0, 255).astype(np.uint8)
    any_lavender = fg & (mag_ex > 28) & (r > 120) & (b > 120)
    if np.any(any_lavender):
        rgba[any_lavender, 0] = np.clip(np.minimum(r[any_lavender], g[any_lavender] + 6), 0, 255).astype(np.uint8)
        rgba[any_lavender, 2] = np.clip(np.minimum(b[any_lavender], g[any_lavender] + 6), 0, 255).astype(np.uint8)

    lbl = np.zeros((h, w), dtype=np.int32)
    cid = 0
    comps: List[Dict] = []
    for yy in range(h):
        xs_row = np.flatnonzero(fg[yy])
        for xx_np in xs_row:
            xx = int(xx_np)
            if lbl[yy, xx] != 0:
                continue
            cid += 1
            q = deque([(yy, xx)])
            lbl[yy, xx] = cid
            cnt = 0
            x0 = x1 = xx
            y0 = y1 = yy
            sum_x = 0.0
            sum_y = 0.0
            while q:
                cy, cx = q.popleft()
                cnt += 1
                sum_x += cx
                sum_y += cy
                x0 = min(x0, cx)
                x1 = max(x1, cx)
                y0 = min(y0, cy)
                y1 = max(y1, cy)
                y_lo, y_hi = max(0, cy - 1), min(h, cy + 2)
                x_lo, x_hi = max(0, cx - 1), min(w, cx + 2)
                sub_m = fg[y_lo:y_hi, x_lo:x_hi] & (lbl[y_lo:y_hi, x_lo:x_hi] == 0)
                if np.any(sub_m):
                    ny_offs, nx_offs = np.where(sub_m)
                    for dy, dx in zip(ny_offs.tolist(), nx_offs.tolist()):
                        ny, nx = y_lo + dy, x_lo + dx
                        lbl[ny, nx] = cid
                        q.append((ny, nx))
            comps.append(
                {
                    "id": cid,
                    "cnt": cnt,
                    "x0": x0,
                    "y0": y0,
                    "x1": x1,
                    "y1": y1,
                    "cx": sum_x / max(1, cnt),
                    "cy": sum_y / max(1, cnt),
                }
            )

    majors = sorted([c for c in comps if c["cnt"] >= min_area], key=lambda c: c["cnt"], reverse=True)[:5]
    majors.sort(key=lambda c: c["cx"])
    if len(majors) != 5:
        raise RuntimeError(f"{img_path.name}: expected 5 major components, found {len(majors)}")

    major_ids = {m["id"]: idx for idx, m in enumerate(majors)}
    group_ids: List[List[int]] = [[m["id"]] for m in majors]
    for c in comps:
        if c["id"] in major_ids or c["cnt"] < 14:
            continue
        best_i = -1
        best_d = 1e9
        for idx, m in enumerate(majors):
            dx = max(0.0, m["x0"] - c["x1"], c["x0"] - m["x1"])
            dy = max(0.0, m["y0"] - c["y1"], c["y0"] - m["y1"])
            d = math.hypot(dx, dy)
            if d < best_d:
                best_d = d
                best_i = idx
        if best_i >= 0 and best_d <= 80.0:
            group_ids[best_i].append(c["id"])

    poses: List[np.ndarray] = []
    for idx in range(5):
        mask = np.isin(lbl, group_ids[idx])
        ys, xs = np.where(mask)
        y0, y1 = int(ys.min()), int(ys.max())
        x0, x1 = int(xs.min()), int(xs.max())
        crop = np.zeros((y1 - y0 + 1, x1 - x0 + 1, 4), dtype=np.uint8)
        sub_m = mask[y0 : y1 + 1, x0 : x1 + 1]
        crop[sub_m] = rgba[y0 : y1 + 1, x0 : x1 + 1][sub_m]
        poses.append(crop)
    return poses


def _enforce_warm_selout_guard(rgba: np.ndarray, min_luma: float = MIN_OUTLINE_LUMA) -> np.ndarray:
    """Guarantee binary alpha and warm sel-out outline luminance >= min_luma."""
    out = rgba.copy()
    op = out[:, :, 3] > 127
    out[op, 3] = 255
    out[~op] = (0, 0, 0, 0)
    if not np.any(op):
        return out

    p2 = np.pad(op, 1, mode="constant", constant_values=False)
    ring = op & ~(p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:])
    rgb_o = out[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb_o[:, :, 0] + 0.587 * rgb_o[:, :, 1] + 0.114 * rgb_o[:, :, 2]

    hi_rim = ring & (luma > 192.0)
    if np.any(hi_rim):
        rgb_o[hi_rim] = rgb_o[hi_rim] * 0.64 + np.array([62.0, 46.0, 34.0]) * 0.36

    luma = 0.299 * rgb_o[:, :, 0] + 0.587 * rgb_o[:, :, 1] + 0.114 * rgb_o[:, :, 2]
    lo_rim = ring & (luma < min_luma)
    if np.any(lo_rim):
        warm = np.array([1.10, 0.96, 0.84], dtype=np.float32)
        wl = float(0.299 * warm[0] + 0.587 * warm[1] + 0.114 * warm[2])
        delta = (min_luma + 1.4 - luma[lo_rim]) / wl
        rgb_o[lo_rim] = np.clip(rgb_o[lo_rim] + delta[:, None] * warm[None, :], 0, 255)

    out[:, :, :3] = np.rint(rgb_o).astype(np.uint8)
    rgb_chk = out[:, :, :3].astype(np.float32)
    luma_chk = 0.299 * rgb_chk[:, :, 0] + 0.587 * rgb_chk[:, :, 1] + 0.114 * rgb_chk[:, :, 2]
    still_lo = ring & (luma_chk < 44.5)
    if np.any(still_lo):
        out[still_lo, 0] = np.clip(out[still_lo, 0].astype(np.int32) + 4, 0, 255).astype(np.uint8)
        out[still_lo, 1] = np.clip(out[still_lo, 1].astype(np.int32) + 3, 0, 255).astype(np.uint8)
        out[still_lo, 2] = np.clip(out[still_lo, 2].astype(np.int32) + 2, 0, 255).astype(np.uint8)
    return out


def _pixelize_pose_hd(crop: np.ndarray, scale: float, max_w: int, max_h: int) -> np.ndarray:
    """Premultiplied-safe HD sprite downscale preserving sharp detail + binary alpha."""
    sh, sw, _ = crop.shape
    eff_s = min(scale, max_w / max(1.0, sw), max_h / max(1.0, sh))
    tw = max(16, int(round(sw * eff_s)))
    th = max(16, int(round(sh * eff_s)))

    alpha_f = (crop[:, :, 3] > 127).astype(np.float32)
    rgb_f = crop[:, :, :3].astype(np.float32) * alpha_f[:, :, None]

    # Use BOX filtering for crisp integer-pixel averages when downscaling, BILINEAR if near 1:1
    resample = Image.Resampling.BOX if eff_s < 0.90 else Image.Resampling.BILINEAR
    a_im = Image.fromarray((alpha_f * 255.0).astype(np.uint8), mode="L").resize((tw, th), resample)
    a_ds = np.asarray(a_im, dtype=np.float32) / 255.0

    out = np.zeros((th, tw, 4), dtype=np.uint8)
    valid = a_ds >= 0.44
    for ch in range(3):
        c_im = Image.fromarray(np.clip(rgb_f[:, :, ch], 0, 255).astype(np.uint8), mode="L").resize(
            (tw, th), resample
        )
        c_ds = np.asarray(c_im, dtype=np.float32)
        out[valid, ch] = np.clip(np.rint(c_ds[valid] / np.maximum(a_ds[valid], 0.05)), 0, 255).astype(np.uint8)
    out[valid, 3] = 255
    out[~valid] = (0, 0, 0, 0)

    # Remove tiny isolated dust specks
    op = out[:, :, 3] > 127
    if np.any(op):
        clbl = np.zeros((th, tw), dtype=np.int32)
        ccid = 0
        for yy in range(th):
            for xx in range(tw):
                if not op[yy, xx] or clbl[yy, xx] != 0:
                    continue
                ccid += 1
                cq = deque([(yy, xx)])
                clbl[yy, xx] = ccid
                pts = [(yy, xx)]
                while cq:
                    cy, cx = cq.popleft()
                    for ny in range(max(0, cy - 1), min(th, cy + 2)):
                        for nx in range(max(0, cx - 1), min(tw, cx + 2)):
                            if op[ny, nx] and clbl[ny, nx] == 0:
                                clbl[ny, nx] = ccid
                                cq.append((ny, nx))
                                pts.append((ny, nx))
                if len(pts) < 6:
                    for py, px in pts:
                        out[py, px] = (0, 0, 0, 0)

    return _enforce_warm_selout_guard(out)


def _place_in_cell(sprite: np.ndarray, cell_w: int, cell_h: int, foot_y: int) -> np.ndarray:
    cell = np.zeros((cell_h, cell_w, 4), dtype=np.uint8)
    sh, sw, _ = sprite.shape
    op = sprite[:, :, 3] > 127
    if not np.any(op):
        return cell
    ys, xs = np.where(op)
    cx = int(round((xs.min() + xs.max()) * 0.5))
    y_bot = int(ys.max())
    ox = cell_w // 2 - cx
    oy = foot_y - y_bot
    ox = max(4 - int(xs.min()), min((cell_w - 5) - int(xs.max()), ox))
    oy = max(4 - int(ys.min()), min((cell_h - 5) - int(ys.max()), oy))
    for y in range(sh):
        ty = oy + y
        if ty < 4 or ty >= cell_h - 4:
            continue
        row_m = op[y]
        if not np.any(row_m):
            continue
        x_idxs = np.flatnonzero(row_m)
        x_lo = max(0, 4 - ox)
        x_hi = min(sw, (cell_w - 4) - ox)
        valid_x = x_idxs[(x_idxs >= x_lo) & (x_idxs < x_hi)]
        if valid_x.size > 0:
            cell[ty, ox + valid_x] = sprite[y, valid_x]
    return cell


def _smooth_stance_shift(cell: np.ndarray, cell_w: int, cell_h: int, top_dx: float = 0.0, mid_dy: float = 0.0) -> np.ndarray:
    op = cell[:, :, 3] > 127
    if not np.any(op):
        return cell.copy()
    ys, _ = np.where(op)
    y_top, y_bot = int(ys.min()), int(ys.max())
    span = max(1.0, float(y_bot - y_top))
    out = np.zeros_like(cell)
    for y in range(4, cell_h - 4):
        u = max(0.0, min(1.0, (y_bot - y) / span))
        u_curve = u * u
        sx_off = int(round(top_dx * u_curve))
        sy_off = int(round(mid_dy * u))
        src_y = y - sy_off
        if src_y < 0 or src_y >= cell_h:
            continue
        x0 = max(4, 4 + sx_off)
        x1 = min(cell_w - 4, (cell_w - 4) + sx_off)
        if x1 <= x0:
            continue
        xs = np.arange(x0, x1)
        sxs = xs - sx_off
        m = cell[src_y, sxs, 3] > 127
        if np.any(m):
            out[y, xs[m]] = cell[src_y, sxs[m]]
    return _enforce_warm_selout_guard(out)


def _build_hd_sheet(spec: Dict) -> Tuple[np.ndarray, Dict]:
    raw_path = RAW_DIR / spec["master"]
    poses = _extract_five_poses_2d(raw_path)
    p_front, p_back, p_right, p_atk, p_grd = poses
    cw = int(spec["cell_w"])
    ch = int(spec["cell_h"])
    max_w = int(spec["max_w"])
    foot_y = int(spec["foot_y"])
    sdx = float(spec["stride_dx"])
    sdy = float(spec["stride_dy"])

    base_scale = float(spec["target_h"]) / max(1.0, float(p_front.shape[0]))
    s_front = _pixelize_pose_hd(p_front, base_scale, max_w, ch - 12)
    s_back = _pixelize_pose_hd(p_back, base_scale, max_w, ch - 12)
    s_right = _pixelize_pose_hd(p_right, base_scale, max_w, ch - 12)
    s_left = s_right[:, ::-1].copy()
    atk_scale = base_scale * float(spec["atk_scale_mult"])
    s_atk_r = _pixelize_pose_hd(p_atk, atk_scale, max_w + 8, ch - 8)
    s_atk_l = s_atk_r[:, ::-1].copy()
    s_grd_f = _pixelize_pose_hd(p_grd, base_scale, max_w, ch - 12)
    s_grd_l = s_grd_f[:, ::-1].copy()

    sheet = np.zeros((ROWS * ch, COLS * cw, 4), dtype=np.uint8)
    row_bases = [
        (0, s_front, s_atk_r, s_grd_f),
        (1, s_back, s_back, s_back),
        (2, s_right, s_atk_r, s_grd_f),
        (3, s_left, s_atk_l, s_grd_l),
    ]
    for r_idx, base_sp, atk_sp, grd_sp in row_bases:
        c0 = _place_in_cell(base_sp, cw, ch, foot_y)
        c1 = _smooth_stance_shift(c0, cw, ch, top_dx=0.0, mid_dy=sdy * 0.5)
        c2 = _smooth_stance_shift(c0, cw, ch, top_dx=sdx, mid_dy=sdy)
        c3 = _smooth_stance_shift(c0, cw, ch, top_dx=0.0, mid_dy=0.0)
        c4 = _smooth_stance_shift(c0, cw, ch, top_dx=-sdx, mid_dy=sdy)
        c5 = _smooth_stance_shift(c0, cw, ch, top_dx=0.0, mid_dy=0.0)
        if r_idx == 1:
            c6 = _smooth_stance_shift(c0, cw, ch, top_dx=sdx * 1.2, mid_dy=sdy * 1.1)
            c7 = _smooth_stance_shift(c0, cw, ch, top_dx=-sdx * 0.7, mid_dy=abs(sdy))
        else:
            c6 = _place_in_cell(atk_sp, cw, ch, foot_y)
            c7 = _place_in_cell(grd_sp, cw, ch, foot_y)
        for col_i, cell_img in enumerate([c0, c1, c2, c3, c4, c5, c6, c7]):
            sheet[r_idx * ch : (r_idx + 1) * ch, col_i * cw : (col_i + 1) * cw] = cell_img

    semi_a = int(np.sum((sheet[:, :, 3] > 0) & (sheet[:, :, 3] < 255)))
    op = sheet[:, :, 3] == 255
    r_c = sheet[:, :, 0].astype(np.int16)
    g_c = sheet[:, :, 1].astype(np.int16)
    b_c = sheet[:, :, 2].astype(np.int16)
    mag_cnt = int(np.sum(op & ((np.minimum(r_c, b_c) - g_c) > 45) & (r_c > 150) & (b_c > 150)))

    c0_op = sheet[:ch, :cw, 3] == 255
    ys0, _ = np.where(c0_op)
    vis_h = int(ys0.max() - ys0.min() + 1) if len(ys0) else 0
    foot_px = int(ys0.max() + 1) if len(ys0) else 0

    edge_touch = []
    min_rim_luma = 255.0
    for ri in range(ROWS):
        for ci in range(COLS):
            sub = sheet[ri * ch : (ri + 1) * ch, ci * cw : (ci + 1) * cw]
            sub_a = sub[:, :, 3] > 127
            if np.any(sub_a[0, :]) or np.any(sub_a[-1, :]) or np.any(sub_a[:, 0]) or np.any(sub_a[:, -1]):
                edge_touch.append(f"r{ri}c{ci}")
            if np.any(sub_a):
                p2 = np.pad(sub_a, 1, mode="constant", constant_values=False)
                ring = sub_a & ~(p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:])
                if np.any(ring):
                    luma_r = (
                        0.299 * sub[:, :, 0].astype(np.float32)
                        + 0.587 * sub[:, :, 1].astype(np.float32)
                        + 0.114 * sub[:, :, 2].astype(np.float32)
                    )
                    min_rim_luma = min(min_rim_luma, float(luma_r[ring].min()))

    metrics = {
        "key": spec["key"],
        "out_file": spec["out_name"],
        "master": spec["master"],
        "size": f"{sheet.shape[1]}x{sheet.shape[0]}",
        "cell_px": f"{cw}x{ch}",
        "cols": COLS,
        "rows": ROWS,
        "visual_h_px": vis_h,
        "foot_y_px": foot_px,
        "foot_ratio": round(foot_px / float(ch), 4),
        "semi_alpha": semi_a,
        "magenta": mag_cnt,
        "edge_touch": edge_touch,
        "min_outline_luma": round(min_rim_luma, 2),
    }
    return sheet, metrics


def _build_contact_shadow_ao(size: int = 256) -> Tuple[Image.Image, Dict]:
    """256x256 RGBA Decal contact shadow AO: warm slate (10,14,24), elliptical Gaussian alpha peak 0.86."""
    half = (size - 1) * 0.5
    yy, xx = np.mgrid[0:size, 0:size]
    dx = (xx - half) / half
    dy = (yy - half) / half
    r_ell = np.sqrt((dx / 0.90) ** 2 + (dy / 0.72) ** 2)
    gauss = np.exp(-2.65 * (r_ell ** 2))
    # Smoothly clamp strictly to 0 before texture border
    t = np.clip((r_ell - 0.52) / (0.98 - 0.52), 0.0, 1.0)
    fade = 1.0 - (t * t * (3.0 - 2.0 * t))
    alpha_f = np.clip(0.86 * gauss * fade, 0.0, 1.0)

    rgba = np.zeros((size, size, 4), dtype=np.uint8)
    rgba[:, :, 0] = 10
    rgba[:, :, 1] = 14
    rgba[:, :, 2] = 24
    rgba[:, :, 3] = np.rint(alpha_f * 255.0).astype(np.uint8)
    metrics = {
        "file": "contact_shadow_ao.png",
        "size": f"{size}x{size}",
        "rgb": [10, 14, 24],
        "peak_alpha_u8": int(rgba[:, :, 3].max()),
        "peak_alpha_norm": round(float(rgba[:, :, 3].max()) / 255.0, 3),
        "corner_alpha_u8": int(rgba[0, 0, 3]),
    }
    return Image.fromarray(rgba, mode="RGBA"), metrics


def _load_zh_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for p in [
        REPO_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
        Path("C:/Windows/Fonts/msyhbd.ttc"),
    ]:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size)
            except Exception:
                pass
    return ImageFont.load_default()


def _compose_qa_board(results: List[Tuple[Dict, np.ndarray, Dict]], ao_img: Image.Image, ao_m: Dict) -> Path:
    tile = 256
    pad = 18
    header_h = 88
    cols_show = [("正面(0,0)", 0, 0), ("背面(1,0)", 1, 0), ("行走(2,2)", 2, 2), ("攻击(2,6)", 2, 6), ("受击(0,7)", 0, 7)]
    w = pad + len(cols_show) * (tile + pad) + tile + pad
    h = header_h + len(results) * (tile + 54) + 32
    board = Image.new("RGBA", (w, h), (22, 34, 48, 255))
    draw = ImageDraw.Draw(board)
    ft = _load_zh_font(28)
    fs = _load_zh_font(18)
    draw.rectangle([0, 0, w, header_h], fill=(14, 24, 38, 255))
    draw.text((20, 14), "《晨风镇物语》R41 首领/头目高清切图 & 地面接触阴影升级验证板", fill=(255, 244, 210), font=ft)
    draw.text(
        (20, 52),
        "左侧对比：R40 96x96 最近邻放大 vs R41 256x256/192x192 高清直出 + contact_shadow_ao.png (10,14,24 / alpha 0.86)",
        fill=(152, 224, 246),
        font=fs,
    )

    for ri, (spec, sheet, m) in enumerate(results):
        cw, ch = int(spec["cell_w"]), int(spec["cell_h"])
        y0 = header_h + 12 + ri * (tile + 54)
        draw.text(
            (pad, y0),
            f"{spec['name_zh']} | {m['size']} | vis_h={m['visual_h_px']}px | foot_ratio={m['foot_ratio']} | rim={m['min_outline_luma']}",
            fill=(255, 232, 168),
            font=fs,
        )
        cy0 = y0 + 28
        for ci, (lbl_t, r_i, c_i) in enumerate(cols_show):
            x0 = pad + ci * (tile + pad)
            draw.rectangle([x0, cy0, x0 + tile, cy0 + tile], fill=(214, 198, 170, 255), outline=(92, 136, 170, 255), width=2)
            cell = Image.fromarray(sheet[r_i * ch : (r_i + 1) * ch, c_i * cw : (c_i + 1) * cw], mode="RGBA")
            if cw != tile:
                cell = cell.resize((tile, tile), Image.Resampling.NEAREST)
            board.alpha_composite(cell, (x0, cy0))
            if ri == 0:
                draw.text((x0 + 8, cy0 + 6), lbl_t, fill=(24, 40, 58), font=fs)

        # Rightmost comparison slot: R40 96x96 Front vs AO Preview
        rx0 = pad + len(cols_show) * (tile + pad)
        draw.rectangle([rx0, cy0, rx0 + tile, cy0 + tile], fill=(214, 198, 170, 255), outline=(228, 194, 112, 255), width=2)
        if ri == 0:
            r40_p = R40_DIR / spec["r40_name"]
            if r40_p.exists():
                r40_cell = Image.open(r40_p).convert("RGBA").crop((0, 0, 96, 96)).resize((tile, tile), Image.Resampling.NEAREST)
                board.alpha_composite(r40_cell, (rx0, cy0))
            draw.text((rx0 + 8, cy0 + 6), "旧版 R40 (96x96)", fill=(138, 36, 36), font=fs)
        else:
            # Show upgraded contact_shadow_ao on sunlit stone tile vs old AO
            draw.rectangle([rx0, cy0, rx0 + tile, cy0 + tile], fill=(216, 200, 168, 255), outline=(228, 194, 112, 255), width=2)
            board.alpha_composite(ao_img.resize((220, 220), Image.Resampling.BILINEAR), (rx0 + 18, cy0 + 18))
            draw.text((rx0 + 8, cy0 + 6), f"AO贴图(峰={ao_m['peak_alpha_norm']})", fill=(24, 40, 58), font=fs)

    qa_p = OUT_DIR / "boss_hd_qa.png"
    board.convert("RGB").save(qa_p)
    return qa_p


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    all_metrics: List[Dict] = []
    results: List[Tuple[Dict, np.ndarray, Dict]] = []

    for spec in SPECS:
        sheet, m = _build_hd_sheet(spec)
        out_p = OUT_DIR / spec["out_name"]
        Image.fromarray(sheet, mode="RGBA").save(out_p)
        assert m["semi_alpha"] == 0, f"Semi-alpha in {spec['out_name']}: {m['semi_alpha']}"
        assert m["magenta"] == 0, f"Magenta in {spec['out_name']}: {m['magenta']}"
        assert len(m["edge_touch"]) == 0, f"Edge touch in {spec['out_name']}: {m['edge_touch']}"
        assert m["min_outline_luma"] >= 44.5, f"Dark outline in {spec['out_name']}: {m['min_outline_luma']}"
        all_metrics.append(m)
        results.append((spec, sheet, m))
        print(f"[R41 HD SHEET] {out_p} | {m}")

    ao_img, ao_m = _build_contact_shadow_ao(256)
    ao_p = OUT_DIR / "contact_shadow_ao.png"
    ao_img.save(ao_p)
    all_metrics.append(ao_m)
    print(f"[R41 CONTACT AO] {ao_p} | {ao_m}")

    metrics_p = OUT_DIR / "r41_boss_hd_metrics.json"
    metrics_p.write_text(json.dumps(all_metrics, ensure_ascii=False, indent=2), encoding="utf-8")
    qa_p = _compose_qa_board(results, ao_img, ao_m)
    print(f"[R41 QA BOARD] {qa_p}")


if __name__ == "__main__":
    main()
