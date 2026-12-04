#!/usr/bin/env python3
"""Build Round 43 Chapter 1 Character Sprite Sheets (128x128 8x4 = 1024x512 RGBA8),
Unified 512x512 Portraits, and Visual Recognition & Scale Comparison Board.

Inputs:
  deliverables/round43/gen_raw/hero_{kai,vera,lorne,inspector}_master.{png,jpg,jpeg,webp}
  deliverables/round43/gen_raw/portrait_{kai,vera,lorne,inspector}_master.{png,jpg,jpeg,webp}
  Fallback for inspector sheet (when hero_inspector_master.* absent):
    godot_project/assets/round40_polish_ch1/sprites/chars/guard_rain_sheet.png
    (recolored & refined into austere white-and-gold Church Inspector vestments).

Outputs:
  godot_project/assets/round43/sprites/chars/{kai,vera,lorne,inspector}_sheet.png
  godot_project/assets/round43/portraits/{kai,vera,lorne,inspector}_0.png
  deliverables/round43/r43_chars_recognition_board.png
"""

from __future__ import annotations

import argparse
import json
from collections import deque
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont, ImageOps

REPO_ROOT = Path(__file__).resolve().parents[2]
RAW_DIR = REPO_ROOT / "deliverables" / "round43" / "gen_raw"
DELIV_R43 = REPO_ROOT / "deliverables" / "round43"
OUT_SPRITES_DIR = REPO_ROOT / "godot_project" / "assets" / "round43" / "sprites" / "chars"
OUT_PORTRAITS_DIR = REPO_ROOT / "godot_project" / "assets" / "round43" / "portraits"
GUARD_RAIN_SHEET = REPO_ROOT / "godot_project" / "assets" / "round40_polish_ch1" / "sprites" / "chars" / "guard_rain_sheet.png"
R38_SPRITES_DIR = REPO_ROOT / "godot_project" / "assets" / "round38_heroes" / "sprites" / "chars"
R38_PORTRAITS_DIR = REPO_ROOT / "godot_project" / "assets" / "round38_heroes" / "portraits"
LEGACY_KAI_PORTRAIT = REPO_ROOT / "godot_project" / "assets" / "portraits" / "kai_0.png"
FONT_WENKAI = REPO_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

CELL_W = 128
CELL_H = 128
COLS = 8
ROWS = 4
Y_BOT = 123

CHAR_KEYS: List[str] = ["kai", "vera", "lorne", "inspector"]

CHAR_CONFIGS: Dict[str, Dict] = {
    "kai": {
        "name_zh": "凯伊 · 北境纯雷游骑",
        "target_h": 111.0,
        "world_h_m": 1.72,
        "outline": (46, 36, 30, 255),
        "split_ratio": 0.65,
        "colors": 34,
        "cluster_ratio": 0.85,
        "theme_rgb": (64, 148, 178),
    },
    "vera": {
        "name_zh": "维拉 · 联邦银发税官",
        "target_h": 108.0,
        "world_h_m": 1.68,
        "outline": (46, 36, 32, 255),
        "split_ratio": 0.68,
        "colors": 34,
        "cluster_ratio": 0.85,
        "theme_rgb": (92, 108, 148),
    },
    "lorne": {
        "name_zh": "洛恩 · 教国灰银剑士",
        "target_h": 114.0,
        "world_h_m": 1.76,
        "outline": (44, 34, 30, 255),
        "split_ratio": 0.64,
        "colors": 34,
        "cluster_ratio": 0.85,
        "theme_rgb": (132, 68, 72),
    },
    "inspector": {
        "name_zh": "教国督察 · 白金法衣巡检",
        "target_h": 112.0,
        "world_h_m": 1.74,
        "outline": (48, 36, 28, 255),
        "split_ratio": 0.65,
        "colors": 34,
        "cluster_ratio": 0.85,
        "theme_rgb": (208, 176, 98),
    },
}

R38_REF_CONFIGS: List[Tuple[str, str, float]] = [
    ("aren", "艾伦 (R38)", 1.70),
    ("baron", "巴隆 (R38)", 1.82),
    ("lina", "莉娜 (R38)", 1.60),
]

VALID_EXTS = (".png", ".jpg", ".jpeg", ".webp")


def find_raw_master(prefix: str, char_key: str) -> Optional[Path]:
    for ext in VALID_EXTS:
        p = RAW_DIR / f"{prefix}_{char_key}_master{ext}"
        if p.exists():
            return p
    return None


def get_cell(sheet: np.ndarray, row: int, col: int) -> np.ndarray:
    return sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W].copy()


def set_cell(sheet: np.ndarray, row: int, col: int, cell: np.ndarray) -> None:
    sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = cell


def warm_border_guard(cell: np.ndarray, min_luma: float = 45.0) -> np.ndarray:
    """Enforce binary alpha (0 semi-transparent pixels) & warm sel-out luminance >= 44.5."""
    out = cell.copy()
    opaque = out[:, :, 3] > 127
    if not np.any(opaque):
        out[:, :, :] = 0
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
        deficit = (min_luma + 0.35) - luma[fix]
        step = (deficit / warm_l)[:, None] * warm_dir[None, :]
        rgb[fix] = np.clip(rgb[fix] + step, 0.0, 255.0)
        out[:, :, :3] = np.clip(np.ceil(rgb), 0, 255).astype(np.uint8)
    return out


def extract_five_magenta_poses(img_path: Path, min_area: int = 1200) -> List[np.ndarray]:
    """2D border-flood + enclosed pure-magenta chroma-key #FF00FF with despill & 5-pose extraction."""
    arr = np.asarray(Image.open(img_path).convert("RGB"), dtype=np.uint8)
    h, w, _ = arr.shape
    r = arr[:, :, 0].astype(np.int16)
    g = arr[:, :, 1].astype(np.int16)
    b = arr[:, :, 2].astype(np.int16)

    mag_ex = np.minimum(r, b) - g
    bg_strict = (r > 165) & (b > 155) & (mag_ex > 50)
    bg_loose = ((r > 140) & (b > 130) & (mag_ex > 32)) | ((mag_ex > 20) & ((r + b) > 190))

    bg = np.zeros((h, w), dtype=bool)
    q: deque = deque()
    for x in range(w):
        for y in (0, h - 1):
            if bg_loose[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if bg_loose[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    sy_pts, sx_pts = np.where(bg_strict & (~bg))
    for y, x in zip(sy_pts.tolist(), sx_pts.tolist()):
        if not bg[y, x]:
            bg[y, x] = True
            q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and bg_loose[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))

    fg = ~bg

    bg_pad = np.pad(bg, 1, mode="constant", constant_values=True)
    near_bg = (
        bg_pad[:-2, 1:-1] | bg_pad[2:, 1:-1] | bg_pad[1:-1, :-2] | bg_pad[1:-1, 2:]
        | bg_pad[:-2, :-2] | bg_pad[:-2, 2:] | bg_pad[2:, :-2] | bg_pad[2:, 2:]
    )
    fg[fg & near_bg & (mag_ex > 14)] = False

    fg_pad = np.pad(fg, 1, mode="constant", constant_values=False)
    n8 = (
        fg_pad[:-2, :-2].astype(np.int8) + fg_pad[:-2, 1:-1] + fg_pad[:-2, 2:]
        + fg_pad[1:-1, :-2] + fg_pad[1:-1, 2:]
        + fg_pad[2:, :-2] + fg_pad[2:, 1:-1] + fg_pad[2:, 2:]
    )
    fg[fg & (n8 <= 1)] = False

    rgba_full = np.zeros((h, w, 4), dtype=np.uint8)
    rgba_full[:, :, :3] = arr
    rgba_full[fg, 3] = 255

    pink_cast = fg & (mag_ex > 6)
    if np.any(pink_cast):
        rgba_full[pink_cast, 0] = np.clip(np.minimum(r[pink_cast], g[pink_cast] + 12), 0, 255).astype(np.uint8)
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
            comp_q: deque = deque([(yy, xx)])
            lbl[yy, xx] = cid
            cnt = 0
            x0 = x1 = xx
            y0 = y1 = yy
            while comp_q:
                cy, cx = comp_q.popleft()
                cnt += 1
                if cx < x0:
                    x0 = cx
                if cx > x1:
                    x1 = cx
                if cy < y0:
                    y0 = cy
                if cy > y1:
                    y1 = cy
                for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                    if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and lbl[ny, nx] == 0:
                        lbl[ny, nx] = cid
                        comp_q.append((ny, nx))
            if cnt >= min_area:
                comps.append((cid, cnt, x0, x1, y0, y1))

    major_thresh = max(4000, int(h * w * 0.004))
    major = [c for c in comps if c[1] >= major_thresh]
    if len(major) != 5 and len(comps) >= 5:
        by_area = sorted(comps, key=lambda t: t[1], reverse=True)
        major = by_area[:5]
    if len(major) == 5:
        major.sort(key=lambda t: (t[2] + t[3]) * 0.5)
        poses: List[np.ndarray] = []
        for idx_m, (m_cid, _, _, _, _, _) in enumerate(major):
            cmask = lbl == m_cid
            for s_cid, s_cnt, sx0, sx1, _, _ in comps:
                if any(mc[0] == s_cid for mc in major):
                    continue
                s_cx = (sx0 + sx1) * 0.5
                dists = [abs(s_cx - (mc[2] + mc[3]) * 0.5) for mc in major]
                if int(np.argmin(dists)) == idx_m and min(dists) < max(180.0, w * 0.14):
                    cmask |= (lbl == s_cid)
            ys, xs = np.where(cmask)
            y0, y1 = int(ys.min()), int(ys.max())
            x0, x1 = int(xs.min()), int(xs.max())
            crop = rgba_full[y0 : y1 + 1, x0 : x1 + 1].copy()
            crop[~cmask[y0 : y1 + 1, x0 : x1 + 1]] = (0, 0, 0, 0)
            poses.append(crop)
        return poses

    # Valley projection fallback for tight horizontal pose rows (handling thin weapon bridges!)
    col_sums = fg.sum(axis=0)
    slice_w = w // 5
    splits: List[int] = [0]
    for si in range(1, 5):
        center = si * slice_w
        search_l = max(splits[-1] + 20, center - slice_w // 4)
        search_r = min(w - 20, center + slice_w // 4)
        win = col_sums[search_l : search_r + 1]
        min_v = int(win.min())
        if min_v == 0:
            zero_xs = [search_l + idx_z for idx_z in np.flatnonzero(win == 0).tolist()]
            splits.append(int(zero_xs[len(zero_xs) // 2]))
        else:
            # Thin horizontal bridge (e.g. extended rapier tip touching next pose's shoulder):
            # cut right BEFORE the next character's lower body/cape starts!
            bridge_xs = [search_l + idx_b for idx_b in np.flatnonzero(win <= max(24, min_v + 14)).tolist()]
            cut_x = int(search_l + np.argmin(win))
            for bx in reversed(bridge_xs):
                ys_col = np.where(fg[:, bx])[0]
                if ys_col.size > 0 and int(ys_col.max()) < int(h * 0.55):
                    cut_x = bx + 1
                    break
            splits.append(cut_x)
    splits.append(w)

    poses_fb: List[np.ndarray] = []
    for si in range(5):
        sx0, sx1 = splits[si], splits[si + 1]
        sub_mask = fg[:, sx0:sx1]
        ys, xs = np.where(sub_mask)
        if ys.size == 0:
            raise RuntimeError(f"{img_path.name}: empty pose slice {si} in valley fallback (major={len(major)})")
        y0, y1 = int(ys.min()), int(ys.max())
        x0, x1 = int(xs.min()) + sx0, int(xs.max()) + sx0
        crop = rgba_full[y0 : y1 + 1, x0 : x1 + 1].copy()
        crop[~fg[y0 : y1 + 1, x0 : x1 + 1]] = (0, 0, 0, 0)
        poses_fb.append(crop)
    return poses_fb


def cluster_quantize_128(
    pose_rgba: np.ndarray,
    tw: int,
    th: int,
    outline_col: Tuple[int, int, int, int],
    colors: int = 34,
    cluster_ratio: float = 0.85,
) -> np.ndarray:
    """High-clarity 128x128 HD-2D pixelization matching R38 hero sheets."""
    fg_orig = pose_rgba[:, :, 3] > 127
    fill_rgb = np.array([156, 132, 104], dtype=np.float32)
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
        Image.fromarray(np.clip(np.rint(pm_mask), 0, 255).astype(np.uint8), mode="RGBA").resize(
            (tw, th), Image.Resampling.BOX
        ),
        dtype=np.uint8,
    )
    opaque = rs_full[:, :, 3] >= 128
    pad_o = np.pad(opaque, 1, mode="constant", constant_values=False)
    n8 = (
        pad_o[:-2, :-2].astype(np.int8) + pad_o[:-2, 1:-1] + pad_o[:-2, 2:]
        + pad_o[1:-1, :-2] + pad_o[1:-1, 2:]
        + pad_o[2:, :-2] + pad_o[2:, 1:-1] + pad_o[2:, 2:]
    )
    opaque[n8 == 0] = False

    pm_col = pose_rgba.astype(np.float32)
    pm_col[~fg_orig, :3] = fill_rgb
    cw_c = max(6, int(round(tw * cluster_ratio)))
    ch_c = max(6, int(round(th * cluster_ratio)))
    small = np.asarray(
        Image.fromarray(np.clip(np.rint(pm_col), 0, 255).astype(np.uint8), mode="RGBA").resize(
            (cw_c, ch_c), Image.Resampling.LANCZOS
        ),
        dtype=np.float32,
    )

    s_rgb = small[:, :, :3] / 255.0
    s_lum = 0.299 * s_rgb[:, :, 0] + 0.587 * s_rgb[:, :, 1] + 0.114 * s_rgb[:, :, 2]
    lift_w = np.clip((s_lum - 0.16) / 0.28, 0.0, 1.0)[:, :, None]
    lifted = np.clip(
        (np.maximum(s_rgb, 1e-4) ** 0.93) * np.array([1.09, 1.07, 1.03], dtype=np.float32)[None, None, :],
        0.0,
        1.0,
    )
    s_rgb = s_rgb * (1.0 - lift_w) + lifted * lift_w
    s_u8 = np.clip(np.rint(s_rgb * 255.0), 0, 255).astype(np.uint8)

    fg_c = small[:, :, 3] >= 115
    if np.any(fg_c):
        fg_pts = s_u8[fg_c][None, :, :]
        q_pts = np.asarray(
            Image.fromarray(fg_pts, mode="RGB")
            .quantize(colors=max(colors, 28), method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
            .convert("RGB"),
            dtype=np.uint8,
        )[0]
        s_quant = s_u8.copy()
        s_quant[fg_c] = q_pts
    else:
        s_quant = s_u8

    cl_up = np.asarray(
        Image.fromarray(s_quant, mode="RGB").resize((tw, th), Image.Resampling.NEAREST),
        dtype=np.uint8,
    )

    out = np.zeros((th, tw, 4), dtype=np.uint8)
    out[opaque, :3] = cl_up[opaque]
    out[opaque, 3] = 255

    pad2 = np.pad(opaque, 1, mode="constant", constant_values=False)
    has4 = pad2[:-2, 1:-1] & pad2[2:, 1:-1] & pad2[1:-1, :-2] & pad2[1:-1, 2:]
    ring1 = opaque & (~has4)
    top_lit_ol = (
        min(255, int(round(outline_col[0] * 1.20))),
        min(255, int(round(outline_col[1] * 1.18))),
        min(255, int(round(outline_col[2] * 1.12))),
        255,
    )
    ry, rx = np.where(ring1)
    for y, x in zip(ry.tolist(), rx.tolist()):
        is_top_air = (y == 0) or (not opaque[y - 1, x])
        out[y, x] = top_lit_ol if is_top_air else outline_col
    return out


def fit_pose_to_cell(
    pose_rgba: np.ndarray,
    scale: float,
    outline_col: Tuple[int, int, int, int],
    colors: int = 34,
    cluster_ratio: float = 0.85,
    x_offset: int = 0,
    y_bot: int = Y_BOT,
) -> np.ndarray:
    sh, sw, _ = pose_rgba.shape
    eff_scale = scale
    if sw * eff_scale > CELL_W - 4:
        eff_scale = min(eff_scale, (CELL_W - 4) / float(sw))
    if sh * eff_scale > y_bot - 2:
        eff_scale = min(eff_scale, (y_bot - 2) / float(sh))

    tw = max(8, int(round(sw * eff_scale)))
    th = max(8, int(round(sh * eff_scale)))
    arr = cluster_quantize_128(pose_rgba, tw, th, outline_col, colors=colors, cluster_ratio=cluster_ratio)
    opaque = arr[:, :, 3] > 127
    ys, xs = np.where(opaque)
    crop = arr[int(ys.min()) : int(ys.max()) + 1, int(xs.min()) : int(xs.max()) + 1]
    ch, cw, _ = crop.shape

    work = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    px = max(2, min(CELL_W - 2 - cw, (CELL_W - cw) // 2 + x_offset))
    py = max(2, y_bot - ch + 1)
    work[py : py + ch, px : px + cw] = crop
    return warm_border_guard(work)


def _shift_upper_body(cell: np.ndarray, split_y: int, dy: int, dx: int = 0) -> np.ndarray:
    out = cell.copy()
    op = cell[:, :, 3] > 127
    if not np.any(op):
        return out
    out[:split_y, :] = (0, 0, 0, 0)
    for y in range(1, split_y):
        sy = y - dy
        if sy < 0 or sy >= CELL_H:
            continue
        for x in range(1, CELL_W - 1):
            sx = x - dx
            if 0 <= sx < CELL_W and op[sy, sx]:
                out[y, x] = cell[sy, sx]
    if dy < 0:
        for y in range(max(1, split_y + dy), split_y):
            for x in range(1, CELL_W - 1):
                if out[y, x, 3] == 0 and out[y - 1, x, 3] > 127 and out[min(CELL_H - 1, y + 1), x, 3] > 127:
                    out[y, x] = cell[min(CELL_H - 1, split_y), x]
    return warm_border_guard(out)


def _patch_open_outline(cell: np.ndarray, y_start: int, y_end: int, outline_col: Tuple[int, int, int, int]) -> np.ndarray:
    out = cell.copy()
    op = cell[:, :, 3] > 127
    p2 = np.pad(op, 1, mode="constant", constant_values=False)
    has4 = p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:]
    ring1 = op & (~has4)
    rgb = out[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    ys, xs = np.where(ring1 & (luma >= 82.0))
    for y, x in zip(ys.tolist(), xs.tolist()):
        if not (y_start <= y <= y_end):
            continue
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x - 1), (y, x + 1)):
            if 1 <= ny <= y_end and 1 <= nx < CELL_W - 1 and not op[ny, nx]:
                out[ny, nx] = outline_col
    return out


def make_idle_b(base: np.ndarray, split_y: int) -> np.ndarray:
    return _shift_upper_body(base, split_y=split_y, dy=1, dx=0)


def make_walk_frame(
    base: np.ndarray,
    step_idx: int,
    split_y: int,
    outline_col: Tuple[int, int, int, int],
    is_side: bool = False,
) -> np.ndarray:
    bob = {0: -2, 1: 0, 2: -2, 3: 1}[step_idx]
    sway = ({0: 2, 1: 0, 2: -1, 3: 0} if is_side else {0: -1, 1: 0, 2: 1, 3: 0})[step_idx]
    res = _shift_upper_body(base, split_y=split_y, dy=bob, dx=sway)

    if step_idx in (0, 2):
        ys_all, xs_all = np.where(res[:, :, 3] > 127)
        if xs_all.size > 0:
            _, leg_xs = np.where(res[split_y:, :, 3] > 127)
            cx = int(round(float(leg_xs.mean()))) if leg_xs.size > 0 else int(round((int(xs_all.min()) + int(xs_all.max())) * 0.5))
            lower = res[split_y:, :].copy()
            new_lower = np.zeros_like(lower)
            lift_px = 3
            shift_fwd = 3 if is_side else 0

            left_m = np.zeros_like(lower[:, :, 0], dtype=bool)
            left_m[:, :cx] = lower[:, :cx, 3] > 127
            right_m = np.zeros_like(lower[:, :, 0], dtype=bool)
            right_m[:, cx:] = lower[:, cx:, 3] > 127

            if step_idx == 0:
                new_lower[right_m] = lower[right_m]
                ly, lx = np.where(left_m)
                for y, x in zip(ly.tolist(), lx.tolist()):
                    ny = max(0, y - lift_px)
                    nx = max(1, min(CELL_W - 2, x + shift_fwd))
                    new_lower[ny, nx] = lower[y, x]
            else:
                new_lower[left_m] = lower[left_m]
                ry, rx = np.where(right_m)
                for y, x in zip(ry.tolist(), rx.tolist()):
                    ny = max(0, y - lift_px)
                    nx = max(1, min(CELL_W - 2, x - shift_fwd))
                    new_lower[ny, nx] = lower[y, x]

            res[split_y:, :] = new_lower
            res = _patch_open_outline(res, y_start=split_y - 2, y_end=Y_BOT, outline_col=outline_col)
    return warm_border_guard(res)


def _smooth_stance_shift(
    cell: np.ndarray,
    dy_top: int,
    dx_top: int,
    outline_col: Tuple[int, int, int, int],
) -> np.ndarray:
    op = cell[:, :, 3] > 127
    if not np.any(op):
        return cell.copy()
    ys, _ = np.where(op)
    y_top, y_bot = int(ys.min()), int(ys.max())
    span = max(1.0, float(y_bot - y_top))
    out = np.zeros_like(cell)
    for y in range(1, CELL_H - 1):
        t = min(1.0, max(0.0, float(y_bot - y) / (span * 0.65)))
        dx = int(round(dx_top * (t * t)))
        dy = int(round(dy_top * t))
        sy = y - dy
        if sy < 0 or sy >= CELL_H:
            continue
        for x in range(1, CELL_W - 1):
            sx = x - dx
            if 0 <= sx < CELL_W and op[sy, sx]:
                out[y, x] = cell[sy, sx]
    return warm_border_guard(_patch_open_outline(out, y_start=max(1, y_top - 2), y_end=Y_BOT, outline_col=outline_col))


def make_front_attack_from_idle(
    front_idle: np.ndarray,
    front_guard: np.ndarray,
    split_y: int,
    outline_col: Tuple[int, int, int, int],
) -> np.ndarray:
    del front_idle, split_y
    return _smooth_stance_shift(front_guard, dy_top=2, dx_top=2, outline_col=outline_col)


def make_back_action(back_idle: np.ndarray, split_y: int, dy: int, dx: int, outline_col: Tuple[int, int, int, int]) -> np.ndarray:
    del split_y
    return _smooth_stance_shift(back_idle, dy_top=dy, dx_top=dx, outline_col=outline_col)


def assemble_8x4_from_5_poses(poses: List[np.ndarray], cfg: Dict) -> Tuple[np.ndarray, int, int]:
    p_front, p_back, p_right_walk, p_right_atk, p_front_grd = poses
    scale = float(cfg["target_h"]) / float(p_front.shape[0])
    ol = cfg["outline"]
    colors = int(cfg["colors"])
    c_ratio = float(cfg["cluster_ratio"])

    c_front_idle = fit_pose_to_cell(p_front, scale, ol, colors=colors, cluster_ratio=c_ratio)
    c_back_idle = fit_pose_to_cell(p_back, scale, ol, colors=colors, cluster_ratio=c_ratio)
    c_right_base = fit_pose_to_cell(p_right_walk, scale, ol, colors=colors, cluster_ratio=c_ratio)
    c_right_atk = fit_pose_to_cell(p_right_atk, scale, ol, colors=colors, cluster_ratio=c_ratio, x_offset=3)
    c_front_grd = fit_pose_to_cell(p_front_grd, scale, ol, colors=colors, cluster_ratio=c_ratio)

    ys_f, _ = np.where(c_front_idle[:, :, 3] > 127)
    top_y = int(ys_f.min())
    bot_y = int(ys_f.max())
    vis_h = bot_y - top_y + 1
    split_y = int(round(top_y + vis_h * float(cfg["split_ratio"])))

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)

    set_cell(sheet, 0, 0, c_front_idle)
    set_cell(sheet, 0, 1, make_idle_b(c_front_idle, split_y))
    for wi in range(4):
        set_cell(sheet, 0, 2 + wi, make_walk_frame(c_front_idle, wi, split_y, ol, is_side=False))
    set_cell(sheet, 0, 6, make_front_attack_from_idle(c_front_idle, c_front_grd, split_y, ol))
    set_cell(sheet, 0, 7, c_front_grd)

    set_cell(sheet, 1, 0, c_back_idle)
    set_cell(sheet, 1, 1, make_idle_b(c_back_idle, split_y))
    for wi in range(4):
        set_cell(sheet, 1, 2 + wi, make_walk_frame(c_back_idle, wi, split_y, ol, is_side=False))
    set_cell(sheet, 1, 6, make_back_action(c_back_idle, split_y, dy=-2, dx=3, outline_col=ol))
    set_cell(sheet, 1, 7, make_back_action(c_back_idle, split_y, dy=3, dx=-2, outline_col=ol))

    set_cell(sheet, 2, 0, c_right_base)
    set_cell(sheet, 2, 1, make_idle_b(c_right_base, split_y))
    for wi in range(4):
        set_cell(sheet, 2, 2 + wi, make_walk_frame(c_right_base, wi, split_y, ol, is_side=True))
    set_cell(sheet, 2, 6, c_right_atk)
    set_cell(sheet, 2, 7, make_back_action(c_right_base, split_y, dy=4, dx=-3, outline_col=ol))

    for col in range(COLS):
        set_cell(sheet, 3, col, get_cell(sheet, 2, col)[:, ::-1].copy())

    return sheet, vis_h, bot_y


def _recolor_inspector_cell(cell: np.ndarray, row_idx: int = 0) -> np.ndarray:
    """Transform guard_rain cell into austere white-and-gold Church Inspector vestments."""
    out = cell.copy()
    op = out[:, :, 3] > 127
    if not np.any(op):
        return out

    ys, xs = np.where(op)
    y_top, y_bot = int(ys.min()), int(ys.max())
    span = max(1.0, float(y_bot - y_top))
    cx = float(np.median(xs))

    pad = np.pad(op, 1, mode="constant", constant_values=False)
    has4 = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
    ring1 = op & (~has4)

    rgb = out[:, :, :3].astype(np.float32)
    r = rgb[:, :, 0]
    g = rgb[:, :, 1]
    b = rgb[:, :, 2]
    luma = 0.299 * r + 0.587 * g + 0.114 * b

    yy_grid = np.broadcast_to(np.arange(CELL_H, dtype=np.float32)[:, None], (CELL_H, CELL_W))
    rel_y = (yy_grid - y_top) / span

    # Preserve face/skin tones and hair in upper head zone
    is_skin = op & (luma > 165.0) & ((r - b) > 12.0) & (rel_y < 0.36)
    is_hair = op & (~ring1) & (rel_y < 0.24) & (luma < 85.0)
    interior = op & (~ring1) & (~is_skin) & (~is_hair)

    # 1. Dark navy tunic & trousers -> crisp ivory-white Church vestments with subtle warm shading
    is_navy = interior & ((b >= r + 1.0) | ((b >= g) & (luma < 105.0))) & (rel_y >= 0.22)
    if np.any(is_navy):
        t = np.clip((luma[is_navy] - 28.0) / 55.0, 0.0, 1.0)
        rgb[is_navy, 0] = 212.0 + 40.0 * t
        rgb[is_navy, 1] = 208.0 + 40.0 * t
        rgb[is_navy, 2] = 198.0 + 40.0 * t

    # 2. Cool silver armor plates / halberd head -> burnished Church gold & pearl-white trim
    is_armor = interior & (luma >= 105.0) & (np.abs(r - b) < 26.0) & (rel_y >= 0.20) & (rel_y <= 0.85)
    if np.any(is_armor):
        t = np.clip((luma[is_armor] - 105.0) / 95.0, 0.0, 1.0)
        rgb[is_armor, 0] = 224.0 + 30.0 * t
        rgb[is_armor, 1] = 192.0 + 42.0 * t
        rgb[is_armor, 2] = 108.0 + 48.0 * t

    # 3. Brown leather straps, belt & greaves -> Church gold sash & austere dark-plum/bronze boots
    is_leather = interior & (~is_navy) & (~is_armor) & ((r - b) >= 8.0) & (luma < 135.0) & (rel_y >= 0.26)
    if np.any(is_leather):
        is_belt_band = (rel_y >= 0.44) & (rel_y <= 0.56)
        m_belt = is_leather & is_belt_band
        m_boots = is_leather & (~is_belt_band)
        if np.any(m_belt):
            t_b = np.clip((luma[m_belt] - 32.0) / 65.0, 0.0, 1.0)
            rgb[m_belt, 0] = 206.0 + 44.0 * t_b
            rgb[m_belt, 1] = 158.0 + 50.0 * t_b
            rgb[m_belt, 2] = 56.0 + 38.0 * t_b
        if np.any(m_boots):
            t_bt = np.clip((luma[m_boots] - 30.0) / 70.0, 0.0, 1.0)
            rgb[m_boots, 0] = 88.0 + 54.0 * t_bt
            rgb[m_boots, 1] = 66.0 + 42.0 * t_bt
            rgb[m_boots, 2] = 74.0 + 40.0 * t_bt

    # 4. Crisp Church gold vertical stole / cross-trim down center ONLY on front/back rows
    if row_idx in (0, 1):
        xx_grid = np.broadcast_to(np.arange(CELL_W, dtype=np.float32)[None, :], (CELL_H, CELL_W))
        chest_stole = (
            interior
            & (rel_y >= 0.29)
            & (rel_y <= 0.58)
            & (np.abs(xx_grid - cx) <= 1.6)
        )
        if np.any(chest_stole):
            rgb[chest_stole, 0] = 234.0
            rgb[chest_stole, 1] = 188.0
            rgb[chest_stole, 2] = 76.0

    # Refresh warm gold-umber outer sel-out border
    rgb[ring1, 0] = 66.0
    rgb[ring1, 1] = 52.0
    rgb[ring1, 2] = 36.0

    out[:, :, :3] = np.clip(np.rint(rgb), 0, 255).astype(np.uint8)
    return warm_border_guard(out, min_luma=45.0)


def build_inspector_from_guard_rain() -> Tuple[np.ndarray, int, int]:
    if not GUARD_RAIN_SHEET.exists():
        raise FileNotFoundError(f"Missing guard_rain_sheet.png: {GUARD_RAIN_SHEET}")
    src = np.asarray(Image.open(GUARD_RAIN_SHEET).convert("RGBA"), dtype=np.uint8)
    sheet = np.zeros_like(src)
    for row in range(ROWS):
        for col in range(COLS):
            cell = get_cell(src, row, col)
            sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = _recolor_inspector_cell(cell, row_idx=row)
    c0 = get_cell(sheet, 0, 0)
    ys, _ = np.where(c0[:, :, 3] > 127)
    return sheet, int(ys.max() - ys.min() + 1), int(ys.max())


def build_placeholder_sheet(char_key: str) -> Tuple[np.ndarray, int, int]:
    """Safe labeled fallback used ONLY under --allow-missing when raw Flow master hasn't landed yet."""
    cfg = CHAR_CONFIGS[char_key]
    if GUARD_RAIN_SHEET.exists():
        src = np.asarray(Image.open(GUARD_RAIN_SHEET).convert("RGBA"), dtype=np.uint8)
        tint = np.array(cfg["theme_rgb"], dtype=np.float32) / 255.0
        sheet = src.copy()
        op = sheet[:, :, 3] > 127
        rgb = sheet[:, :, :3].astype(np.float32)
        rgb[op] = np.clip(rgb[op] * (0.55 + 0.65 * tint[None, :]), 0, 255)
        sheet[:, :, :3] = np.rint(rgb).astype(np.uint8)
        for r in range(ROWS):
            for c in range(COLS):
                set_cell(sheet, r, c, warm_border_guard(get_cell(sheet, r, c), min_luma=45.0))
        c0 = get_cell(sheet, 0, 0)
        ys, _ = np.where(c0[:, :, 3] > 127)
        return sheet, int(ys.max() - ys.min() + 1), int(ys.max())
    raise FileNotFoundError(f"Missing raw master for {char_key} and no guard fallback available.")


def _refine_r43_char_sheet(sheet: np.ndarray, char_key: str) -> Tuple[np.ndarray, int, int]:
    """Apply Round-3 visual critic palette/clarity refinements per R43 character."""
    out_sheet = sheet.copy()
    if char_key not in ("kai", "vera", "lorne"):
        c0 = get_cell(out_sheet, 0, 0)
        ys, _ = np.where(c0[:, :, 3] > 127)
        return out_sheet, int(ys.max() - ys.min() + 1), int(ys.max())

    for row in range(ROWS):
        for col in range(COLS):
            cell = get_cell(out_sheet, row, col)
            op = cell[:, :, 3] > 127
            if not np.any(op):
                continue
            ys, _ = np.where(op)
            y_top, y_bot = int(ys.min()), int(ys.max())
            span = max(1.0, float(y_bot - y_top))
            pad = np.pad(op, 1, mode="constant", constant_values=False)
            has4 = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
            ring1 = op & (~has4)
            interior = op & (~ring1)

            rgb = cell[:, :, :3].astype(np.float32)
            r = rgb[:, :, 0]
            g = rgb[:, :, 1]
            b = rgb[:, :, 2]
            luma = 0.299 * r + 0.587 * g + 0.114 * b
            rel_y = np.broadcast_to((np.arange(CELL_H, dtype=np.float32)[:, None] - y_top) / span, (CELL_H, CELL_W))

            if char_key == "vera" and row == 1:
                cape = interior & (b >= r + 14.0) & (b >= 115.0) & (g >= 95.0) & (rel_y >= 0.21)
                if np.any(cape):
                    t = np.clip((luma[cape] - 108.0) / 86.0, 0.0, 1.0)
                    rgb[cape, 0] = 38.0 + 26.0 * t
                    rgb[cape, 1] = 56.0 + 34.0 * t
                    rgb[cape, 2] = 98.0 + 42.0 * t
                    # Subtle crisp silver-white uniform lower hem trim on back cape
                    cape_pad = np.pad(cape, 1, mode="constant", constant_values=False)
                    hem = cape & (~cape_pad[2:, 1:-1]) & (rel_y >= 0.52)
                    if np.any(hem):
                        rgb[hem, 0] = 210.0
                        rgb[hem, 1] = 222.0
                        rgb[hem, 2] = 238.0
                cell[:, :, :3] = np.clip(np.rint(rgb), 0, 255).astype(np.uint8)
                set_cell(out_sheet, row, col, warm_border_guard(cell, min_luma=45.0))
            elif char_key == "kai":
                w_shadow = 1.0 - np.clip(luma / 145.0, 0.0, 1.0)
                gamma_rgb = ((np.maximum(rgb, 1.0) / 255.0) ** 0.78) * 255.0
                lifted = gamma_rgb + 20.0 * w_shadow[:, :, None]
                dark_hair = interior & (rel_y < 0.21) & (luma < 26.0)
                rgb[interior] = lifted[interior]
                if np.any(dark_hair):
                    rgb[dark_hair] = np.clip(cell[:, :, :3].astype(np.float32)[dark_hair] * 1.15 + 8.0, 0.0, 255.0)
                teal_scarf = interior & (g >= r + 5.0) & (b >= r + 7.0)
                if np.any(teal_scarf):
                    rgb[teal_scarf, 1] = np.clip(rgb[teal_scarf, 1] * 1.22 + 8.0, 0.0, 248.0)
                    rgb[teal_scarf, 2] = np.clip(rgb[teal_scarf, 2] * 1.20 + 8.0, 0.0, 250.0)
                skin_face = interior & (r > b + 12.0) & (luma > 90.0) & (rel_y < 0.36)
                if np.any(skin_face):
                    rgb[skin_face] = np.clip(rgb[skin_face] * 1.10, 0.0, 255.0)
                cell[:, :, :3] = np.clip(np.rint(rgb), 0, 255).astype(np.uint8)
                set_cell(out_sheet, row, col, warm_border_guard(cell, min_luma=50.0))
            elif char_key == "lorne":
                w_shadow = 1.0 - np.clip(luma / 150.0, 0.0, 1.0)
                gamma_rgb = ((np.maximum(rgb, 1.0) / 255.0) ** 0.85) * 255.0
                lifted = gamma_rgb + 11.0 * w_shadow[:, :, None]
                rgb[interior] = lifted[interior]
                hi = interior & (luma > 105.0)
                if np.any(hi):
                    rgb[hi] = np.clip(rgb[hi] * 1.07, 0.0, 255.0)
                cell[:, :, :3] = np.clip(np.rint(rgb), 0, 255).astype(np.uint8)
                set_cell(out_sheet, row, col, warm_border_guard(cell, min_luma=48.0))

    c0 = get_cell(out_sheet, 0, 0)
    ys0, _ = np.where(c0[:, :, 3] > 127)
    return out_sheet, int(ys0.max() - ys0.min() + 1), int(ys0.max())


def build_char_sheet(char_key: str, allow_missing: bool) -> Dict:
    cfg = CHAR_CONFIGS[char_key]
    raw_path = find_raw_master("hero", char_key)
    source_kind = "flow_master"
    is_placeholder = False

    if raw_path is not None:
        poses = extract_five_magenta_poses(raw_path)
        sheet, vis_h, bot_y = assemble_8x4_from_5_poses(poses, cfg)
        sheet, vis_h, bot_y = _refine_r43_char_sheet(sheet, char_key)
        src_desc = str(raw_path.relative_to(REPO_ROOT))
    elif char_key == "inspector":
        sheet, vis_h, bot_y = build_inspector_from_guard_rain()
        source_kind = "guard_rain_recolor"
        src_desc = str(GUARD_RAIN_SHEET.relative_to(REPO_ROOT))
    elif allow_missing:
        sheet, vis_h, bot_y = build_placeholder_sheet(char_key)
        source_kind = "placeholder_guard_tint"
        is_placeholder = True
        src_desc = "MISSING_RAW_FALLBACK"
    else:
        raise FileNotFoundError(f"Missing raw character master: {RAW_DIR}/hero_{char_key}_master.*")

    OUT_SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_SPRITES_DIR / f"{char_key}_sheet.png"
    Image.fromarray(sheet, mode="RGBA").save(out_path, optimize=True)

    semi_alpha = int(np.sum((sheet[:, :, 3] > 0) & (sheet[:, :, 3] < 255)))
    c0 = get_cell(sheet, 0, 0)
    op0 = c0[:, :, 3] > 127
    p2 = np.pad(op0, 1, mode="constant", constant_values=False)
    has4 = p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:]
    ring1 = op0 & (~has4)
    rgb0 = c0[:, :, :3].astype(np.float32)
    luma0 = 0.299 * rgb0[:, :, 0] + 0.587 * rgb0[:, :, 1] + 0.114 * rgb0[:, :, 2]
    min_ol_luma = float(luma0[ring1].min()) if np.any(ring1) else 0.0

    return {
        "char": char_key,
        "source_kind": source_kind,
        "is_placeholder": is_placeholder,
        "source_path": src_desc,
        "out_path": str(out_path.relative_to(REPO_ROOT)),
        "sheet_size": [COLS * CELL_W, ROWS * CELL_H],
        "cell_px": [CELL_W, CELL_H],
        "front_vis_h_px": vis_h,
        "front_foot_y": bot_y,
        "semi_alpha_px": semi_alpha,
        "min_outline_luma": round(min_ol_luma, 2),
    }


def _make_placeholder_portrait(char_key: str) -> Image.Image:
    cfg = CHAR_CONFIGS[char_key]
    bg_rgb = cfg["theme_rgb"]
    im = Image.new("RGBA", (512, 512), (242, 236, 224, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 512, 512), fill=(bg_rgb[0], bg_rgb[1], bg_rgb[2], 255))
    d.rectangle((14, 14, 498, 498), outline=(232, 198, 120, 255), width=6)
    sheet_p = OUT_SPRITES_DIR / f"{char_key}_sheet.png"
    if sheet_p.exists():
        sh = Image.open(sheet_p).convert("RGBA").crop((0, 0, CELL_W, CELL_H))
        sh_big = sh.resize((360, 360), Image.Resampling.NEAREST)
        im.alpha_composite(sh_big, (76, 84))
    font = ImageFont.truetype(str(FONT_WENKAI), 28)
    d.rectangle((0, 440, 512, 512), fill=(28, 36, 48, 220))
    d.text((256, 476), f"[待生图占位] {cfg['name_zh']}", font=font, fill=(255, 244, 210, 255), anchor="mm")
    return im


def build_char_portrait(char_key: str, allow_missing: bool) -> Dict:
    raw_path = find_raw_master("portrait", char_key)
    source_kind = "flow_master"
    is_placeholder = False

    if raw_path is not None:
        im = Image.open(raw_path).convert("RGBA")
        sq = ImageOps.fit(im, (512, 512), method=Image.Resampling.LANCZOS, centering=(0.5, 0.46))
        src_desc = str(raw_path.relative_to(REPO_ROOT))
    elif char_key == "kai" and LEGACY_KAI_PORTRAIT.exists():
        im = Image.open(LEGACY_KAI_PORTRAIT).convert("RGBA")
        sq = ImageOps.fit(im, (512, 512), method=Image.Resampling.LANCZOS, centering=(0.5, 0.48))
        source_kind = "existing_kai_portrait"
        src_desc = str(LEGACY_KAI_PORTRAIT.relative_to(REPO_ROOT))
    elif allow_missing:
        sq = _make_placeholder_portrait(char_key)
        source_kind = "placeholder_portrait"
        is_placeholder = True
        src_desc = "MISSING_RAW_FALLBACK"
    else:
        raise FileNotFoundError(f"Missing portrait master: {RAW_DIR}/portrait_{char_key}_master.*")

    OUT_PORTRAITS_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_PORTRAITS_DIR / f"{char_key}_0.png"
    sq.save(out_path, optimize=True)
    return {
        "char": char_key,
        "source_kind": source_kind,
        "is_placeholder": is_placeholder,
        "source_path": src_desc,
        "portrait_path": str(out_path.relative_to(REPO_ROOT)),
        "size": [512, 512],
    }


def build_recognition_board(char_keys: List[str], sprite_recs: Dict[str, Dict], portrait_recs: Dict[str, Dict]) -> Path:
    """Side-by-side Visual Recognition Board comparing R38 anchors with R43 Ch1 characters."""
    W = 2480
    header_h = 120
    ref_h = 285
    row_h = 330
    scale_h = 285
    footer_h = 46
    H = header_h + ref_h + len(char_keys) * row_h + scale_h + footer_h

    canvas = Image.new("RGBA", (W, H), (249, 243, 231, 255))
    d = ImageDraw.Draw(canvas)
    f_title = ImageFont.truetype(str(FONT_WENKAI), 34)
    f_sub = ImageFont.truetype(str(FONT_WENKAI), 19)
    f_head = ImageFont.truetype(str(FONT_WENKAI), 23)
    f_lbl = ImageFont.truetype(str(FONT_WENKAI), 17)
    f_sm = ImageFont.truetype(str(FONT_WENKAI), 14)

    used_texts: List[str] = []

    def txt(xy: Tuple[float, float], s: str, font: ImageFont.FreeTypeFont, fill: Tuple[int, int, int, int], anchor: str = "la") -> None:
        used_texts.append(s)
        d.text(xy, s, font=font, fill=fill, anchor=anchor)

    d.rectangle((0, 0, W, header_h - 4), fill=(35, 68, 78, 255))
    d.rectangle((0, header_h - 4, W, header_h), fill=(216, 173, 90, 255))
    txt((32, 22), "《晨风镇物语》R43 第一章核心角色视觉辨识与画风统一验收展板", f_title, (255, 250, 238, 255))
    txt(
        (32, 72),
        "基准锚点：R38 艾伦 / 巴隆 / 莉娜（128×128 精灵 + 512×512 头像）  |  R43 新增：凯伊 / 维拉 / 洛恩 / 教国督察（概念原画 → 128×128 多态 → 头像 → 世界身高标尺）",
        f_sub,
        (221, 242, 244, 255),
    )

    # --- Top Reference Anchor Strip: Aren / Baron / Lina ---
    ry = header_h + 14
    d.rounded_rectangle((28, ry, W - 28, ry + ref_h - 22), radius=12, fill=(242, 248, 250, 255), outline=(107, 184, 196, 255), width=2)
    txt((46, ry + 12), "画风与比例基准锚点（R38 已验货角色）", f_head, (27, 74, 84, 255))

    ref_col_w = (W - 96) // 3
    for idx, (rk, rzh, rhm) in enumerate(R38_REF_CONFIGS):
        rx = 46 + idx * ref_col_w
        cy = ry + 48
        d.rounded_rectangle((rx, cy, rx + ref_col_w - 22, ry + ref_h - 36), radius=10, fill=(255, 253, 248, 255), outline=(194, 166, 115, 255), width=1)
        rp = R38_PORTRAITS_DIR / f"{rk}_0.png"
        if rp.exists():
            pim = Image.open(rp).convert("RGBA").resize((154, 154), Image.Resampling.LANCZOS)
            canvas.alpha_composite(pim, (rx + 14, cy + 12))
            d.rectangle((rx + 14, cy + 12, rx + 168, cy + 166), outline=(216, 173, 90, 255), width=2)
        rs = R38_SPRITES_DIR / f"{rk}_sheet.png"
        if rs.exists():
            sim = Image.open(rs).convert("RGBA")
            for ci, (rr, cc, cap) in enumerate(((0, 0, "正面"), (2, 0, "侧面"), (2, 6, "攻击"))):
                bx = rx + 184 + ci * 182
                d.rounded_rectangle((bx, cy + 12, bx + 170, cy + 166), radius=8, fill=(104, 132, 94, 255), outline=(72, 102, 66, 255))
                crop = sim.crop((cc * CELL_W, rr * CELL_H, (cc + 1) * CELL_W, (rr + 1) * CELL_H)).resize((142, 142), Image.Resampling.NEAREST)
                canvas.alpha_composite(crop, (bx + 14, cy + 2))
                txt((bx + 85, cy + 152), cap, f_sm, (248, 252, 240, 255), anchor="mm")
        txt((rx + 460, cy + 186), f"{rzh} · {rhm:.2f}m", f_sm, (58, 43, 31, 255), anchor="mm")

    # --- R43 Character Rows ---
    bg_sprite = (104, 132, 94, 255)
    for idx, ck in enumerate(char_keys):
        y0 = header_h + ref_h + idx * row_h
        cfg = CHAR_CONFIGS[ck]
        srec = sprite_recs[ck]
        prec = portrait_recs[ck]
        is_ph = bool(srec.get("is_placeholder") or prec.get("is_placeholder"))

        d.rounded_rectangle((28, y0, W - 28, y0 + row_h - 14), radius=12, fill=(255, 253, 248, 255), outline=(194, 166, 115, 255), width=2)
        status_note = f"来源: {srec['source_kind']} | 有效高 {srec['front_vis_h_px']}px | 脚底 y={srec['front_foot_y']} | 半透明={srec['semi_alpha_px']}px | 描边最低亮度={srec['min_outline_luma']}"
        if is_ph:
            status_note += "  [注意: 含生图前临时占位]"
        txt((48, y0 + 14), f"{idx + 1}. {cfg['name_zh']} ({ck})", f_head, (58, 43, 31, 255))
        txt((560, y0 + 18), status_note, f_lbl, (176, 56, 48, 255) if is_ph else (27, 74, 84, 255))

        # Column 1: Raw Concept / Source Reference (x=48..540)
        d.rounded_rectangle((46, y0 + 52, 540, y0 + row_h - 26), radius=10, fill=(246, 240, 228, 255), outline=(210, 192, 162, 255))
        raw_hero = find_raw_master("hero", ck)
        raw_port = find_raw_master("portrait", ck)
        if raw_hero is not None:
            rh_im = ImageOps.contain(Image.open(raw_hero).convert("RGBA"), (320, 210), method=Image.Resampling.LANCZOS)
            canvas.alpha_composite(rh_im, (58, y0 + 78))
            txt((58, y0 + 58), f"Flow 原画 ({raw_hero.name})", f_sm, (107, 83, 61, 255))
        elif ck == "inspector" and GUARD_RAIN_SHEET.exists():
            gim = Image.open(GUARD_RAIN_SHEET).convert("RGBA").crop((0, 0, CELL_W, CELL_H)).resize((180, 180), Image.Resampling.NEAREST)
            d.rounded_rectangle((62, y0 + 84, 248, y0 + 276), radius=8, fill=bg_sprite)
            canvas.alpha_composite(gim, (66, y0 + 86))
            txt((58, y0 + 58), "底表来源: guard_rain_sheet (卫队改色前)", f_sm, (107, 83, 61, 255))
        else:
            txt((210, y0 + 170), "待写入 hero_" + ck + "_master", f_lbl, (140, 88, 66, 255), anchor="mm")

        if raw_port is not None:
            rp_raw = ImageOps.fit(Image.open(raw_port).convert("RGBA"), (144, 144), method=Image.Resampling.LANCZOS)
            canvas.alpha_composite(rp_raw, (386, y0 + 104))
            d.rectangle((386, y0 + 104, 530, y0 + 248), outline=(186, 152, 92, 255), width=2)
        elif ck == "kai" and LEGACY_KAI_PORTRAIT.exists():
            kp_im = ImageOps.fit(Image.open(LEGACY_KAI_PORTRAIT).convert("RGBA"), (144, 144), method=Image.Resampling.LANCZOS)
            canvas.alpha_composite(kp_im, (386, y0 + 104))
            txt((458, y0 + 86), "现有凯伊头像", f_sm, (107, 83, 61, 255), anchor="mm")

        # Arrow
        draw_ay = y0 + 176
        d.polygon([(554, draw_ay - 14), (582, draw_ay), (554, draw_ay + 14)], fill=(38, 128, 140, 255))

        # Column 2: Processed 128x128 Sprite Sheet 5 Poses (x=596..1930)
        d.rounded_rectangle((594, y0 + 52, 1938, y0 + row_h - 26), radius=10, fill=(235, 246, 248, 255), outline=(107, 184, 196, 255), width=2)
        txt((612, y0 + 58), "R43 实机 128×128 精灵表 5 态实样（正面 / 背面 / 右侧 / 动作攻击 / 正面警戒）", f_sm, (27, 74, 84, 255))
        sp_path = REPO_ROOT / srec["out_path"]
        if sp_path.exists():
            sim = Image.open(sp_path).convert("RGBA")
            for ci, (rr, cc, cap) in enumerate(((0, 0, "正面待机"), (1, 0, "背面"), (2, 0, "右侧面"), (2, 6, "战斗动作"), (0, 7, "警戒态"))):
                bx = 612 + ci * 262
                by = y0 + 84
                d.rounded_rectangle((bx, by, bx + 248, by + 206), radius=8, fill=bg_sprite, outline=(72, 102, 66, 255))
                crop = sim.crop((cc * CELL_W, rr * CELL_H, (cc + 1) * CELL_W, (rr + 1) * CELL_H)).resize((176, 176), Image.Resampling.NEAREST)
                canvas.alpha_composite(crop, (bx + 36, by + 4))
                txt((bx + 124, by + 190), cap, f_sm, (252, 255, 244, 255), anchor="mm")

        # Column 3: Processed 512x512 Portrait (x=1956..2436)
        d.rounded_rectangle((1954, y0 + 52, W - 46, y0 + row_h - 26), radius=10, fill=(252, 248, 238, 255), outline=(216, 173, 90, 255), width=2)
        txt((1972, y0 + 58), "512×512 实装立绘头像", f_sm, (58, 43, 31, 255))
        pp_path = REPO_ROOT / prec["portrait_path"]
        if pp_path.exists():
            pim = Image.open(pp_path).convert("RGBA").resize((200, 200), Image.Resampling.LANCZOS)
            canvas.alpha_composite(pim, (2096, y0 + 84))
            d.rectangle((2096, y0 + 84, 2296, y0 + 284), outline=(216, 173, 90, 255), width=3)

    # --- World Height Alignment Strip (100 px = 1.0 m) ---
    sy = header_h + ref_h + len(char_keys) * row_h + 6
    d.rounded_rectangle((28, sy, W - 28, sy + scale_h - 14), radius=12, fill=(242, 247, 250, 255), outline=(107, 184, 196, 255), width=2)
    txt((48, sy + 12), "世界身高与地平线对齐校检 (100 px = 1.00 m · R38 三主角 vs R43 四角色)", f_head, (27, 74, 84, 255))
    baseline_y = sy + 230
    d.line([(68, baseline_y), (W - 68, baseline_y)], fill=(64, 88, 112, 255), width=3)
    for m_step in (0.5, 1.0, 1.5, 1.8):
        ly = int(round(baseline_y - m_step * 100.0))
        d.line([(68, ly), (W - 68, ly)], fill=(196, 210, 222, 255), width=1)
        txt((36, ly - 8), f"{m_step:.1f}m", f_sm, (74, 92, 110, 255))

    scale_entries: List[Tuple[str, float, Path]] = []
    for rk, rzh, rhm in R38_REF_CONFIGS:
        scale_entries.append((rzh, rhm, R38_SPRITES_DIR / f"{rk}_sheet.png"))
    for ck in char_keys:
        scale_entries.append((CHAR_CONFIGS[ck]["name_zh"].split(" · ")[0] + " (R43)", float(CHAR_CONFIGS[ck]["world_h_m"]), REPO_ROOT / sprite_recs[ck]["out_path"]))

    col_step = (W - 180) // len(scale_entries)
    for idx, (lbl, hm, sp_p) in enumerate(scale_entries):
        sx = 100 + idx * col_step
        if sp_p.exists():
            arr = np.asarray(Image.open(sp_p).convert("RGBA"), dtype=np.uint8)
            c0 = arr[0:CELL_H, 0:CELL_W]
            ys, xs = np.where(c0[:, :, 3] > 127)
            crop = c0[int(ys.min()) : int(ys.max()) + 1, int(xs.min()) : int(xs.max()) + 1]
            ch, cw, _ = crop.shape
            disp_h = max(16, int(round(hm * 100.0)))
            disp_w = max(8, int(round(cw * (float(disp_h) / float(ch)))))
            scaled = Image.fromarray(crop, mode="RGBA").resize((disp_w, disp_h), Image.Resampling.NEAREST)
            canvas.alpha_composite(scaled, (sx + (col_step - disp_w) // 2, baseline_y - disp_h))
        txt((sx + col_step // 2, baseline_y + 18), f"{lbl} · {hm:.2f}m", f_sm, (58, 43, 31, 255), anchor="mm")

    txt(
        (W // 2, H - 22),
        "《晨风镇物语》R43 角色资产流水线输出 · 二值 Alpha (0 半透明像素) · Sel-out 描边亮度 >= 44.5 · 脚底基准 Y=123",
        f_sm,
        (107, 83, 61, 255),
        anchor="mm",
    )

    tt = TTFont(str(FONT_WENKAI))
    cmap = tt.getBestCmap() or {}
    missing = [ch for ch in sorted(set("".join(used_texts))) if ord(ch) >= 128 and ord(ch) not in cmap]
    if missing:
        raise RuntimeError(f"Recognition board missing glyphs in {FONT_WENKAI.name}: {missing}")

    DELIV_R43.mkdir(parents=True, exist_ok=True)
    out_board = DELIV_R43 / "r43_chars_recognition_board.png"
    canvas.convert("RGB").save(out_board, optimize=True)
    return out_board


def main() -> int:
    ap = argparse.ArgumentParser(description="Build Round 43 Ch1 character sprites, portraits, and visual recognition board.")
    ap.add_argument("--only", nargs="*", default=CHAR_KEYS)
    ap.add_argument("--allow-missing", action="store_true", help="Allow placeholder fallback when raw Flow masters are not yet in deliverables/round43/gen_raw/.")
    ap.add_argument("--skip-portraits", action="store_true")
    ap.add_argument("--skip-board", action="store_true")
    args = ap.parse_args()

    sprite_recs: Dict[str, Dict] = {}
    portrait_recs: Dict[str, Dict] = {}
    for ck in args.only:
        if ck not in CHAR_CONFIGS:
            raise ValueError(f"Unknown character key: {ck}")
        sprite_recs[ck] = build_char_sheet(ck, allow_missing=args.allow_missing)
        if not args.skip_portraits:
            portrait_recs[ck] = build_char_portrait(ck, allow_missing=args.allow_missing)

    board_path = None
    if not args.skip_board:
        board_path = str(build_recognition_board(args.only, sprite_recs, portrait_recs).relative_to(REPO_ROOT))

    has_placeholder = any(r.get("is_placeholder", False) for r in list(sprite_recs.values()) + list(portrait_recs.values()))
    summary = {
        "ok": True,
        "allow_missing": args.allow_missing,
        "has_placeholder": has_placeholder,
        "sprites": sprite_recs,
        "portraits": portrait_recs,
        "recognition_board": board_path,
    }
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
