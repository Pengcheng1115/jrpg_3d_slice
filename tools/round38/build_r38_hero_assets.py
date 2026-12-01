#!/usr/bin/env python3
"""Build Round 38 High-Detail 128x128 Hero Sprite Sheets (8x4 = 1024x512 RGBA8)
and Unified 512x512 Hero Portraits + Side-by-Side Old-vs-New Approval Board.

Inputs (staged from Google Flow Nano Banana 2.1):
  deliverables/round38/qa/gen_raw/hero_{aren,baron,lina,mia}_master.jpg
  deliverables/round38/qa/gen_raw/portrait_{aren,baron,lina,mia}_master.jpg

Outputs:
  godot_project/assets/round38_heroes/sprites/chars/{aren,baron,lina,mia}_sheet.png
  godot_project/assets/round38_heroes/portraits/{aren,baron,lina,mia}_0.png
  deliverables/round38/qa/r38_heroes_preview_board.png  (root copy: 第三十八轮四主角重做样张对比展板.png)
"""

from __future__ import annotations

import argparse
import json
import math
from collections import deque
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

REPO_ROOT = Path(__file__).resolve().parents[2]
RAW_DIR = REPO_ROOT / "deliverables" / "round38" / "qa" / "gen_raw"
QA_DIR = REPO_ROOT / "deliverables" / "round38" / "qa"
OUT_SPRITES_DIR = REPO_ROOT / "godot_project" / "assets" / "round38_heroes" / "sprites" / "chars"
OUT_PORTRAITS_DIR = REPO_ROOT / "godot_project" / "assets" / "round38_heroes" / "portraits"
OLD_SPRITES_DIR = REPO_ROOT / "godot_project" / "assets" / "round36_battle_cinema" / "sprites" / "chars"
OLD_PORTRAITS_DIR = REPO_ROOT / "godot_project" / "assets" / "portraits"

CELL_W = 128
CELL_H = 128
COLS = 8
ROWS = 4
Y_BOT = 123

HERO_CONFIGS: Dict[str, Dict] = {
    "aren": {
        "name_zh": "艾伦 · 风剑士",
        "target_h": 110.0,
        "outline": (46, 34, 28, 255),
        "split_ratio": 0.64,
        "colors": 34,
        "cluster_ratio": 0.85,
    },
    "baron": {
        "name_zh": "巴隆 · 重盾铁卫",
        "target_h": 118.0,
        "outline": (44, 34, 26, 255),
        "split_ratio": 0.65,
        "colors": 36,
        "cluster_ratio": 0.85,
    },
    "lina": {
        "name_zh": "莉娜 · 治愈白魔导",
        "target_h": 102.0,
        "outline": (50, 38, 32, 255),
        "split_ratio": 0.72,
        "colors": 34,
        "cluster_ratio": 0.85,
    },
    "mia": {
        "name_zh": "米娅 · 烘焙游侠",
        "target_h": 99.0,
        "outline": (48, 36, 30, 255),
        "split_ratio": 0.68,
        "colors": 34,
        "cluster_ratio": 0.85,
    },
}


def get_cell(sheet: np.ndarray, row: int, col: int) -> np.ndarray:
    return sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W].copy()


def set_cell(sheet: np.ndarray, row: int, col: int, cell: np.ndarray) -> None:
    sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = cell


def warm_border_guard(cell: np.ndarray, min_luma: float = 44.5) -> np.ndarray:
    """Enforce binary alpha (0 semi-transparent pixels) & warm sel-out luminance >= 44.5."""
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


def extract_five_magenta_poses(img_path: Path, min_area: int = 1800) -> List[np.ndarray]:
    """JPEG-safe chroma-key #FF00FF with despill & clean 5-pose extraction left-to-right."""
    arr = np.asarray(Image.open(img_path).convert("RGB"), dtype=np.uint8)
    h, w, _ = arr.shape
    r = arr[:, :, 0].astype(np.int16)
    g = arr[:, :, 1].astype(np.int16)
    b = arr[:, :, 2].astype(np.int16)

    mag_ex = np.minimum(r, b) - g
    bg = ((r > 145) & (b > 135) & (mag_ex > 38)) | ((mag_ex > 24) & ((r + b) > 190))
    fg = ~bg

    # Remove 1px anti-aliased pink halo pixels adjacent to magenta background
    bg_pad = np.pad(bg, 1, mode="constant", constant_values=True)
    near_bg = (
        bg_pad[:-2, 1:-1] | bg_pad[2:, 1:-1] | bg_pad[1:-1, :-2] | bg_pad[1:-1, 2:]
        | bg_pad[:-2, :-2] | bg_pad[:-2, 2:] | bg_pad[2:, :-2] | bg_pad[2:, 2:]
    )
    fg[fg & near_bg & (mag_ex > 14)] = False

    # Also suppress stray 1-2px magenta jpeg speckles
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

    # Magenta despill on foreground edge pixels
    pink_cast = fg & (mag_ex > 6)
    if np.any(pink_cast):
        rgba_full[pink_cast, 0] = np.clip(np.minimum(r[pink_cast], g[pink_cast] + 12), 0, 255).astype(np.uint8)
        rgba_full[pink_cast, 2] = np.clip(np.minimum(b[pink_cast], g[pink_cast] + 6), 0, 255).astype(np.uint8)

    # Connected components (4-connected is cleaner for tight spacing)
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
                for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                    if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and lbl[ny, nx] == 0:
                        lbl[ny, nx] = cid
                        q.append((ny, nx))
            if cnt >= min_area:
                comps.append((cid, cnt, x0, x1, y0, y1))

    # Merge tiny detached sparkles/arrow-tips belonging to the nearest major pose horizontally
    major = [c for c in comps if c[1] >= 8000]
    if len(major) == 5:
        major.sort(key=lambda t: (t[2] + t[3]) * 0.5)
        poses: List[np.ndarray] = []
        for idx_m, (m_cid, _, mx0, mx1, my0, my1) in enumerate(major):
            cmask = lbl == m_cid
            # Absorb any small detached piece inside horizontal band of this pose
            m_cx = (mx0 + mx1) * 0.5
            for s_cid, s_cnt, sx0, sx1, sy0, sy1 in comps:
                if s_cnt >= 8000:
                    continue
                s_cx = (sx0 + sx1) * 0.5
                dists = [abs(s_cx - (mc[2] + mc[3]) * 0.5) for mc in major]
                if int(np.argmin(dists)) == idx_m and min(dists) < 160:
                    cmask |= (lbl == s_cid)
            ys, xs = np.where(cmask)
            y0, y1 = int(ys.min()), int(ys.max())
            x0, x1 = int(xs.min()), int(xs.max())
            crop = rgba_full[y0 : y1 + 1, x0 : x1 + 1].copy()
            crop[~cmask[y0 : y1 + 1, x0 : x1 + 1]] = (0, 0, 0, 0)
            poses.append(crop)
        return poses

    # Fallback: vertical projection valleys if needed
    comps.sort(key=lambda t: t[2])
    raise RuntimeError(
        f"{img_path.name}: expected 5 cleanly separated major pose components, got {len(major)} "
        f"(all={len(comps)}): {[(c[2], c[3], c[4], c[5], c[1]) for c in major]}"
    )


def cluster_quantize_128(
    pose_rgba: np.ndarray,
    tw: int,
    th: int,
    outline_col: Tuple[int, int, int, int],
    colors: int = 32,
    cluster_ratio: float = 0.74,
) -> np.ndarray:
    """High-clarity 128x128 HD-2D pixelization preserving luminous eyes, sculpted faces & crisp sel-out."""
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

    # Silhouette mask at exact target pixel dimensions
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

    # High-clarity interior pixel clusters (0.74x -> crisp 32-bit HD-2D face & eye highlights!)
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
    # Gentle sunlit warmth & clarity lift without washing out eye catchlights or dark pupils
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

    # Crisp 1px warm HD-2D sel-out outer border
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
    colors: int = 32,
    cluster_ratio: float = 0.74,
    x_offset: int = 0,
    y_bot: int = Y_BOT,
) -> np.ndarray:
    sh, sw, _ = pose_rgba.shape
    eff_scale = scale
    # Keep wide attack swings inside 124px safely without cutting weapon tips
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
    """Shift upper body cleanly over anchored legs, sealing any 1px seam gap."""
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
    # Bridge 1px waist seam when lifting upward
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
    """Gentle 1px breathing settle on torso/head keeping feet rock-solid."""
    return _shift_upper_body(base, split_y=split_y, dy=1, dx=0)


def make_walk_frame(
    base: np.ndarray,
    step_idx: int,
    split_y: int,
    outline_col: Tuple[int, int, int, int],
    is_side: bool = False,
) -> np.ndarray:
    """Crisp 4-frame JRPG stride cycle with alternating leg lift + natural stride sway (0 deformation)."""
    # step_idx: 0=left stride, 1=pass neutral, 2=right stride, 3=pass settle
    bob = {0: -2, 1: 0, 2: -2, 3: 1}[step_idx]
    sway = ({0: 2, 1: 0, 2: -1, 3: 0} if is_side else {0: -1, 1: 0, 2: 1, 3: 0})[step_idx]
    res = _shift_upper_body(base, split_y=split_y, dy=bob, dx=sway)

    if step_idx in (0, 2):
        ys_all, xs_all = np.where(res[:, :, 3] > 127)
        if xs_all.size > 0:
            # Find leg-region horizontal center so weapons on one side don't skew leg split
            leg_ys, leg_xs = np.where(res[split_y:, :, 3] > 127)
            cx = int(round(float(leg_xs.mean()))) if leg_xs.size > 0 else int(round((int(xs_all.min()) + int(xs_all.max())) * 0.5))
            lower = res[split_y:, :].copy()
            new_lower = np.zeros_like(lower)
            lh = lower.shape[0]
            lift_px = 3
            shift_fwd = 3 if is_side else 0

            # Left half & right half alternate cleanly
            left_m = np.zeros_like(lower[:, :, 0], dtype=bool)
            left_m[:, :cx] = lower[:, :cx, 3] > 127
            right_m = np.zeros_like(lower[:, :, 0], dtype=bool)
            right_m[:, cx:] = lower[:, cx:, 3] > 127

            if step_idx == 0:
                # Plant right foot, lift/advance left foot
                new_lower[right_m] = lower[right_m]
                ly, lx = np.where(left_m)
                for y, x in zip(ly.tolist(), lx.tolist()):
                    ny = max(0, y - lift_px)
                    nx = max(1, min(CELL_W - 2, x + shift_fwd))
                    new_lower[ny, nx] = lower[y, x]
            else:
                # Plant left foot, lift/advance right foot
                new_lower[left_m] = lower[left_m]
                ry, rx = np.where(right_m)
                for y, x in zip(ry.tolist(), rx.tolist()):
                    ny = max(0, y - lift_px)
                    nx = max(1, min(CELL_W - 2, x - shift_fwd))
                    new_lower[ny, nx] = lower[y, x]

            res[split_y:, :] = new_lower
            res = _patch_open_outline(res, y_start=split_y - 2, y_end=Y_BOT, outline_col=outline_col)
    return warm_border_guard(res)


def make_front_attack_from_idle(
    front_idle: np.ndarray,
    front_guard: np.ndarray,
    split_y: int,
    outline_col: Tuple[int, int, int, int],
) -> np.ndarray:
    """Dynamic forward lunge stance derived from front guard with smooth foot-anchored lean (0 horizontal cut seams)."""
    del front_idle, split_y
    return _smooth_stance_shift(front_guard, dy_top=2, dx_top=2, outline_col=outline_col)


def _smooth_stance_shift(
    cell: np.ndarray,
    dy_top: int,
    dx_top: int,
    outline_col: Tuple[int, int, int, int],
) -> np.ndarray:
    """Apply subtle, strictly continuous vertical/horizontal stance shift anchored at feet so cloaks/dresses NEVER tear."""
    op = cell[:, :, 3] > 127
    if not np.any(op):
        return cell.copy()
    ys, _ = np.where(op)
    y_top, y_bot = int(ys.min()), int(ys.max())
    span = max(1.0, float(y_bot - y_top))
    out = np.zeros_like(cell)
    for y in range(1, CELL_H - 1):
        # Smoothly ramp shift from 0 at feet to full (dx_top, dy_top) in upper 55% of body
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


def make_back_action(back_idle: np.ndarray, split_y: int, dy: int, dx: int, outline_col: Tuple[int, int, int, int]) -> np.ndarray:
    del split_y
    return _smooth_stance_shift(back_idle, dy_top=dy, dx_top=dx, outline_col=outline_col)


def build_hero_sheet(hero_key: str) -> Dict:
    cfg = HERO_CONFIGS[hero_key]
    raw_path = RAW_DIR / f"hero_{hero_key}_master.jpg"
    if not raw_path.exists():
        raise FileNotFoundError(f"Missing master image: {raw_path}")

    poses = extract_five_magenta_poses(raw_path)
    p_front, p_back, p_right_walk, p_right_atk, p_front_grd = poses

    # Compute ONE shared scale factor from Front Idle height so all poses keep 100% consistent head & body scale!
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

    # Row 0: Front (Down)
    set_cell(sheet, 0, 0, c_front_idle)
    set_cell(sheet, 0, 1, make_idle_b(c_front_idle, split_y))
    for wi in range(4):
        set_cell(sheet, 0, 2 + wi, make_walk_frame(c_front_idle, wi, split_y, ol, is_side=False))
    set_cell(sheet, 0, 6, make_front_attack_from_idle(c_front_idle, c_front_grd, split_y, ol))
    set_cell(sheet, 0, 7, c_front_grd)

    # Row 1: Back (Up)
    set_cell(sheet, 1, 0, c_back_idle)
    set_cell(sheet, 1, 1, make_idle_b(c_back_idle, split_y))
    for wi in range(4):
        set_cell(sheet, 1, 2 + wi, make_walk_frame(c_back_idle, wi, split_y, ol, is_side=False))
    set_cell(sheet, 1, 6, make_back_action(c_back_idle, split_y, dy=-2, dx=3, outline_col=ol))
    set_cell(sheet, 1, 7, make_back_action(c_back_idle, split_y, dy=3, dx=-2, outline_col=ol))

    # Row 2: Right
    set_cell(sheet, 2, 0, c_right_base)
    set_cell(sheet, 2, 1, make_idle_b(c_right_base, split_y))
    for wi in range(4):
        set_cell(sheet, 2, 2 + wi, make_walk_frame(c_right_base, wi, split_y, ol, is_side=True))
    set_cell(sheet, 2, 6, c_right_atk)
    # Right Guard: solid lowered stance shifting slightly back
    set_cell(sheet, 2, 7, make_back_action(c_right_base, split_y, dy=4, dx=-3, outline_col=ol))

    # Row 3: Left (exact crisp horizontal mirror of Row 2)
    for col in range(COLS):
        set_cell(sheet, 3, col, get_cell(sheet, 2, col)[:, ::-1].copy())

    OUT_SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_SPRITES_DIR / f"{hero_key}_sheet.png"
    Image.fromarray(sheet, mode="RGBA").save(out_path)

    # Metrics check
    semi_alpha = int(np.sum((sheet[:, :, 3] > 0) & (sheet[:, :, 3] < 255)))
    return {
        "hero": hero_key,
        "out_path": str(out_path),
        "sheet_size": [COLS * CELL_W, ROWS * CELL_H],
        "cell_px": [CELL_W, CELL_H],
        "front_vis_h_px": vis_h,
        "front_foot_y": bot_y,
        "semi_alpha_px": semi_alpha,
    }


def build_hero_portrait(hero_key: str) -> Dict:
    raw_path = RAW_DIR / f"portrait_{hero_key}_master.jpg"
    if not raw_path.exists():
        raise FileNotFoundError(f"Missing portrait master: {raw_path}")
    im = Image.open(raw_path).convert("RGBA")
    # Center-crop to square and resize with crisp Lanczos to 512x512
    sq = ImageOps.fit(im, (512, 512), method=Image.Resampling.LANCZOS, centering=(0.5, 0.46))
    # Harmonize Lina's softer pastel highlight exposure to match Aren & Mia's warm cel-shaded contrast
    if hero_key == "lina":
        arr = np.asarray(sq, dtype=np.float32)
        rgb = arr[:, :, :3] / 255.0
        # Subtle midtone/shadow grounding (+12% contrast, gentle gamma 1.09, +6% saturation)
        rgb = np.clip(np.power(np.maximum(rgb, 1e-4), 1.09), 0.0, 1.0)
        mean_c = np.mean(rgb, axis=2, keepdims=True)
        rgb = np.clip(mean_c + (rgb - mean_c) * 1.07, 0.0, 1.0)
        rgb = np.clip((rgb - 0.5) * 1.08 + 0.495, 0.0, 1.0)
        arr[:, :, :3] = np.rint(rgb * 255.0)
        sq = Image.fromarray(arr.astype(np.uint8), mode="RGBA")
    OUT_PORTRAITS_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_PORTRAITS_DIR / f"{hero_key}_0.png"
    sq.save(out_path)
    return {"hero": hero_key, "portrait_path": str(out_path), "size": [512, 512]}


def _load_zh_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        REPO_ROOT / "godot_project" / "assets" / "ui_round5" / "fonts" / "LXGWWenKaiGB-Regular.ttf",
        Path("C:/Windows/Fonts/msyhbd.ttc"),
        Path("C:/Windows/Fonts/msyh.ttc"),
    ]
    for p in candidates:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size)
            except Exception:
                pass
    return ImageFont.load_default()


def build_preview_board(heroes: List[str]) -> Path:
    """Build crisp high-resolution Old-vs-New comparison approval board for PengCheng."""
    W = 2240
    row_h = 370
    header_h = 112
    H = header_h + len(heroes) * row_h + 36

    canvas = Image.new("RGBA", (W, H), (242, 246, 250, 255))
    draw = ImageDraw.Draw(canvas)
    f_title = _load_zh_font(38)
    f_sub = _load_zh_font(22)
    f_h = _load_zh_font(26)
    f_lbl = _load_zh_font(18)

    # Top header banner
    draw.rectangle([0, 0, W, header_h], fill=(24, 52, 78, 255))
    draw.text(
        (36, 18),
        "《晨风镇物语》R38 四主角 128×128 高精精灵 + 统一手绘头像 重做样张（新旧对比）",
        fill=(255, 247, 224, 255),
        font=f_title,
    )
    draw.text(
        (38, 68),
        "左侧：R36 旧版（96×96 精灵 + 旧头像）   |   右侧：R38 新版（128×128 高精 3.5 头身精灵：正面 / 背面 / 右侧 / 攻击 / 格挡 + 统一画风新头像）",
        fill=(182, 224, 248, 255),
        font=f_sub,
    )

    # Neutral grass-stone backdrop color for clear silhouette inspection
    bg_sprite_old = (112, 134, 96, 255)
    bg_sprite_new = (104, 132, 94, 255)

    for idx, hk in enumerate(heroes):
        y0 = header_h + 18 + idx * row_h
        # Card background
        draw.rounded_rectangle([24, y0, W - 24, y0 + row_h - 18], radius=14, fill=(255, 255, 255, 255), outline=(188, 206, 224, 255), width=2)
        draw.text((44, y0 + 14), f"{idx + 1}. {HERO_CONFIGS[hk]['name_zh']} ({hk})", fill=(22, 48, 72, 255), font=f_h)

        # --- OLD SIDE (left: x=44..720) ---
        draw.rounded_rectangle([42, y0 + 52, 722, y0 + row_h - 32], radius=10, fill=(244, 238, 234, 255), outline=(218, 198, 186, 255), width=1)
        draw.text((54, y0 + 58), "旧版 R36（旧头像 + 96×96 正/侧/攻）", fill=(138, 66, 48, 255), font=f_lbl)

        old_p = OLD_PORTRAITS_DIR / f"{hk}_0.png"
        if old_p.exists():
            op_im = Image.open(old_p).convert("RGBA").resize((176, 176), Image.Resampling.LANCZOS)
            canvas.paste(op_im, (56, y0 + 96), op_im)

        old_s = OLD_SPRITES_DIR / f"{hk}_sheet.png"
        if old_s.exists():
            os_im = Image.open(old_s).convert("RGBA")
            old_cells = [(0, 0, "旧正面"), (2, 0, "旧侧面"), (2, 6, "旧攻击")]
            for ci, (rr, cc, cap) in enumerate(old_cells):
                bx = 248 + ci * 154
                by = y0 + 96
                draw.rounded_rectangle([bx, by, bx + 144, by + 176], radius=8, fill=bg_sprite_old)
                crop = os_im.crop((cc * 96, rr * 96, (cc + 1) * 96, (rr + 1) * 96)).resize((144, 144), Image.Resampling.NEAREST)
                canvas.paste(crop, (bx, by + 10), crop)
                draw.text((bx + 42, by + 152), cap, fill=(248, 252, 240, 255), font=f_lbl)

        # Vector arrow divider (0 missing glyphs)
        ay_mid = y0 + 186
        draw.polygon([(736, ay_mid - 16), (764, ay_mid), (736, ay_mid + 16)], fill=(42, 134, 196, 255))

        # --- NEW SIDE (right: x=776..2196) ---
        draw.rounded_rectangle([776, y0 + 52, W - 42, y0 + row_h - 32], radius=10, fill=(236, 247, 254, 255), outline=(120, 178, 218, 255), width=2)
        draw.text((792, y0 + 58), "新版 R38（统一手绘新头像 + 128×128 高精 5 态精灵：正面 / 背面 / 右侧 / 攻击 / 格挡）", fill=(20, 88, 136, 255), font=f_lbl)

        new_p = OUT_PORTRAITS_DIR / f"{hk}_0.png"
        if new_p.exists():
            np_im = Image.open(new_p).convert("RGBA").resize((224, 224), Image.Resampling.LANCZOS)
            canvas.paste(np_im, (792, y0 + 90), np_im)
            draw.rectangle([792, y0 + 90, 792 + 224, y0 + 90 + 224], outline=(218, 168, 64, 255), width=3)

        new_s = OUT_SPRITES_DIR / f"{hk}_sheet.png"
        if new_s.exists():
            ns_im = Image.open(new_s).convert("RGBA")
            new_cells = [
                (0, 0, "正面待机"),
                (1, 0, "背面"),
                (2, 0, "右侧面"),
                (2, 6, "战斗攻击"),
                (0, 7, "正面格挡"),
            ]
            for ci, (rr, cc, cap) in enumerate(new_cells):
                bx = 1034 + ci * 228
                by = y0 + 90
                draw.rounded_rectangle([bx, by, bx + 216, by + 224], radius=8, fill=bg_sprite_new, outline=(72, 102, 66, 255), width=1)
                crop = ns_im.crop((cc * CELL_W, rr * CELL_H, (cc + 1) * CELL_W, (rr + 1) * CELL_H)).resize(
                    (192, 192), Image.Resampling.NEAREST
                )
                canvas.paste(crop, (bx + 12, by + 6), crop)
                draw.text((bx + 68, by + 198), cap, fill=(252, 255, 244, 255), font=f_lbl)

    QA_DIR.mkdir(parents=True, exist_ok=True)
    out_board = QA_DIR / "r38_heroes_preview_board.png"
    canvas.convert("RGB").save(out_board)
    root_board = REPO_ROOT / "第三十八轮四主角重做样张对比展板.png"
    canvas.convert("RGB").save(root_board)
    return out_board


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", default=["aren", "baron", "lina", "mia"])
    ap.add_argument("--skip-portraits", action="store_true")
    ap.add_argument("--skip-board", action="store_true")
    args = ap.parse_args()

    results = {"sprites": [], "portraits": []}
    for hk in args.only:
        results["sprites"].append(build_hero_sheet(hk))
        if not args.skip_portraits and (RAW_DIR / f"portrait_{hk}_master.jpg").exists():
            results["portraits"].append(build_hero_portrait(hk))

    if not args.skip_board:
        board_p = build_preview_board(args.only)
        results["board"] = str(board_p)

    print(json.dumps(results, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
