#!/usr/bin/env python3
"""Build Round 40 Harmonized 128x128 NPC Sprite Sheets (RGBA8, Mip-0, Slender ~4.15x JRPG Proportions).

Sources (in priority order per NPC key):
  1. Optional Google Flow master:
     deliverables/round40/gen_raw/npc_<key>_master.{png,webp,jpg,jpeg}
     (5 poses on #FF00FF magenta -> R38 8x4 = 1024x512 pipeline)
  2. For `mia` (without Flow override):
     Direct copy/normalization of godot_project/assets/round38_heroes/sprites/chars/mia_sheet.png
     (8x4 = 1024x512, 128x128 cells) so NPC Mia is 100% identical to Party Mia.
  3. All other NPCs without Flow master:
     Anatomical re-proportioning from godot_project/assets/round28_expanded_city/sprites/chars/<key>_sheet.png
     (6x4 x 96x96) into 128x128 cells (6x4 = 768x512), bringing head-to-body ratio to ~4.15x,
     head width down to ~0.38-0.46m at ~0.0155 m/px, elongating torso/legs cleanly, anchoring feet
     at y=123 (foot_y=124), and enforcing binary alpha + warm sel-out outline luminance >= 44.5.

Outputs:
  godot_project/assets/round40_polish_ch1/sprites/chars/<key>_sheet.png (all 13 NPC keys)
  deliverables/round40/r40_npc_sheets_manifest.json
  deliverables/round40/qa/r40_npc_vs_hero_scale_check.png
"""

from __future__ import annotations

import argparse
import json
from collections import deque
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
GEN_RAW_DIR = REPO_ROOT / "deliverables" / "round40" / "gen_raw"
R38_HERO_DIR = REPO_ROOT / "godot_project" / "assets" / "round38_heroes" / "sprites" / "chars"
R28_NPC_DIR = REPO_ROOT / "godot_project" / "assets" / "round28_expanded_city" / "sprites" / "chars"
OUT_DIR = REPO_ROOT / "godot_project" / "assets" / "round40_polish_ch1" / "sprites" / "chars"
MANIFEST_PATH = REPO_ROOT / "deliverables" / "round40" / "r40_npc_sheets_manifest.json"
QA_SCALE_CHECK_PATH = REPO_ROOT / "deliverables" / "round40" / "qa" / "r40_npc_vs_hero_scale_check.png"

CELL_W = 128
CELL_H = 128
ROWS = 4
Y_BOT = 123
TARGET_M_PER_PX = 0.0155

R38_HERO_TARGET_HEIGHTS_M: Dict[str, float] = {
    "aren": 1.70,
    "baron": 1.82,
    "lina": 1.60,
    "mia": 1.56,
}

R40_NPC_TARGET_HEIGHTS_M: Dict[str, float] = {
    "hawk": 1.80,
    "guard_rain": 1.74,
    "patron_b": 1.73,
    "merchant": 1.70,
    "owen": 1.69,
    "morris": 1.68,
    "bard": 1.68,
    "harold": 1.67,
    "patron_a": 1.66,
    "marta": 1.62,
    "clara": 1.60,
    "villager_f": 1.58,
    "mia": 1.56,
}

NPC_KEYS: List[str] = [
    "morris",
    "mia",
    "hawk",
    "marta",
    "owen",
    "clara",
    "guard_rain",
    "harold",
    "bard",
    "merchant",
    "patron_a",
    "patron_b",
    "villager_f",
]

# Per-NPC anatomical calibration for clean 4.15x slender re-proportioning without crushing shoulders
NPC_REPROP_CFG: Dict[str, Dict] = {
    "hawk": {"head_u": 0.27, "target_head_w_px": 25.0, "body_sx": 1.02, "outline": (46, 35, 28, 255)},
    "guard_rain": {"head_u": 0.31, "target_head_w_px": 27.5, "body_sx": 1.00, "outline": (44, 36, 30, 255)},
    "patron_b": {"head_u": 0.27, "target_head_w_px": 25.0, "body_sx": 0.98, "outline": (48, 36, 28, 255)},
    "merchant": {"head_u": 0.32, "target_head_w_px": 28.0, "body_sx": 0.98, "outline": (48, 36, 28, 255)},
    "owen": {"head_u": 0.31, "target_head_w_px": 25.0, "body_sx": 0.96, "outline": (46, 36, 30, 255)},
    "morris": {"head_u": 0.31, "target_head_w_px": 25.0, "body_sx": 0.96, "outline": (48, 36, 28, 255)},
    "bard": {"head_u": 0.31, "target_head_w_px": 25.0, "body_sx": 0.98, "outline": (46, 36, 30, 255)},
    "harold": {"head_u": 0.31, "target_head_w_px": 25.5, "body_sx": 0.96, "outline": (48, 36, 28, 255)},
    "patron_a": {"head_u": 0.31, "target_head_w_px": 25.5, "body_sx": 0.98, "outline": (48, 36, 28, 255)},
    "marta": {"head_u": 0.31, "target_head_w_px": 24.5, "body_sx": 0.96, "outline": (50, 38, 30, 255)},
    "clara": {"head_u": 0.32, "target_head_w_px": 25.0, "body_sx": 0.96, "outline": (48, 38, 32, 255)},
    "villager_f": {"head_u": 0.31, "target_head_w_px": 24.0, "body_sx": 0.96, "outline": (50, 38, 30, 255)},
    "mia": {"head_u": 0.30, "target_head_w_px": 26.0, "body_sx": 1.00, "outline": (48, 36, 30, 255)},
}


def warm_border_guard(cell: np.ndarray, min_luma: float = 45.0) -> np.ndarray:
    """Enforce binary alpha (0 semi-transparent pixels) & warm sel-out outline luminance >= 44.5."""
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


# ---------------------------------------------------------------------------
# R38 Flow Master Ingestion Pipeline (Exact #FF00FF Chroma-Key + 8x4 Assembly)
# ---------------------------------------------------------------------------
def extract_five_magenta_poses(img_path: Path, min_area: int = 1800) -> List[np.ndarray]:
    """2D border-flood + enclosed pure-magenta chroma-key #FF00FF with despill & 5-pose extraction."""
    arr = np.asarray(Image.open(img_path).convert("RGB"), dtype=np.uint8)
    h, w, _ = arr.shape
    r = arr[:, :, 0].astype(np.int16)
    g = arr[:, :, 1].astype(np.int16)
    b = arr[:, :, 2].astype(np.int16)

    mag_ex = np.minimum(r, b) - g
    bg_strict = (r > 165) & (b > 155) & (mag_ex > 50)
    bg_loose = ((r > 140) & (b > 130) & (mag_ex > 32)) | ((mag_ex > 20) & ((r + b) > 190))

    # 2D flood-fill seeded from image borders AND enclosed pure-magenta pockets (e.g. elbow/leg gaps)
    bg = np.zeros((h, w), dtype=bool)
    q = deque()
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

    major = [c for c in comps if c[1] >= 8000]
    if len(major) == 5:
        major.sort(key=lambda t: (t[2] + t[3]) * 0.5)
        poses: List[np.ndarray] = []
        for idx_m, (m_cid, _, mx0, mx1, _my0, _my1) in enumerate(major):
            cmask = lbl == m_cid
            for s_cid, s_cnt, sx0, sx1, _sy0, _sy1 in comps:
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

    raise RuntimeError(
        f"{img_path.name}: expected 5 cleanly separated major pose components, got {len(major)} (all={len(comps)})"
    )


def cluster_quantize_128(
    pose_rgba: np.ndarray,
    tw: int,
    th: int,
    outline_col: Tuple[int, int, int, int],
    colors: int = 34,
    cluster_ratio: float = 0.85,
) -> np.ndarray:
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
    return warm_border_guard(out)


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


def _get_cell(sheet: np.ndarray, row: int, col: int, cw: int = CELL_W, ch: int = CELL_H) -> np.ndarray:
    return sheet[row * ch : (row + 1) * ch, col * cw : (col + 1) * cw].copy()


def _set_cell(sheet: np.ndarray, row: int, col: int, cell: np.ndarray, cw: int = CELL_W, ch: int = CELL_H) -> None:
    sheet[row * ch : (row + 1) * ch, col * cw : (col + 1) * cw] = cell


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


def _make_idle_b(base: np.ndarray, split_y: int) -> np.ndarray:
    return _shift_upper_body(base, split_y=split_y, dy=1, dx=0)


def _make_walk_frame(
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
            _leg_ys, leg_xs = np.where(res[split_y:, :, 3] > 127)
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


def build_from_flow_master(npc_key: str, raw_path: Path) -> Dict:
    """Ingest 5-pose Flow master on #FF00FF magenta into 8x4 = 1024x512 128x128 sheet."""
    cfg = NPC_REPROP_CFG[npc_key]
    ol = cfg["outline"]
    target_h_m = R40_NPC_TARGET_HEIGHTS_M[npc_key]
    target_px_h = float(round(target_h_m / TARGET_M_PER_PX))

    poses = extract_five_magenta_poses(raw_path)
    p_front, p_back, p_right_walk, p_right_atk, p_front_grd = poses
    scale = target_px_h / float(p_front.shape[0])

    c_front_idle = fit_pose_to_cell(p_front, scale, ol, colors=34, cluster_ratio=0.85)
    c_back_idle = fit_pose_to_cell(p_back, scale, ol, colors=34, cluster_ratio=0.85)
    c_right_base = fit_pose_to_cell(p_right_walk, scale, ol, colors=34, cluster_ratio=0.85)
    c_right_atk = fit_pose_to_cell(p_right_atk, scale, ol, colors=34, cluster_ratio=0.85, x_offset=3)
    c_front_grd = fit_pose_to_cell(p_front_grd, scale, ol, colors=34, cluster_ratio=0.85)

    ys_f, _ = np.where(c_front_idle[:, :, 3] > 127)
    top_y = int(ys_f.min())
    bot_y = int(ys_f.max())
    vis_h = bot_y - top_y + 1
    split_y = int(round(top_y + vis_h * 0.66))

    cols = 8
    sheet = np.zeros((ROWS * CELL_H, cols * CELL_W, 4), dtype=np.uint8)

    _set_cell(sheet, 0, 0, c_front_idle)
    _set_cell(sheet, 0, 1, _make_idle_b(c_front_idle, split_y))
    for wi in range(4):
        _set_cell(sheet, 0, 2 + wi, _make_walk_frame(c_front_idle, wi, split_y, ol, is_side=False))
    _set_cell(sheet, 0, 6, _smooth_stance_shift(c_front_grd, dy_top=2, dx_top=2, outline_col=ol))
    _set_cell(sheet, 0, 7, c_front_grd)

    _set_cell(sheet, 1, 0, c_back_idle)
    _set_cell(sheet, 1, 1, _make_idle_b(c_back_idle, split_y))
    for wi in range(4):
        _set_cell(sheet, 1, 2 + wi, _make_walk_frame(c_back_idle, wi, split_y, ol, is_side=False))
    _set_cell(sheet, 1, 6, _smooth_stance_shift(c_back_idle, dy_top=-2, dx_top=3, outline_col=ol))
    _set_cell(sheet, 1, 7, _smooth_stance_shift(c_back_idle, dy_top=3, dx_top=-2, outline_col=ol))

    _set_cell(sheet, 2, 0, c_right_base)
    _set_cell(sheet, 2, 1, _make_idle_b(c_right_base, split_y))
    for wi in range(4):
        _set_cell(sheet, 2, 2 + wi, _make_walk_frame(c_right_base, wi, split_y, ol, is_side=True))
    _set_cell(sheet, 2, 6, c_right_atk)
    _set_cell(sheet, 2, 7, _smooth_stance_shift(c_right_base, dy_top=4, dx_top=-3, outline_col=ol))

    for col in range(cols):
        _set_cell(sheet, 3, col, _get_cell(sheet, 2, col)[:, ::-1].copy())

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_DIR / f"{npc_key}_sheet.png"
    Image.fromarray(sheet, mode="RGBA").save(out_path)
    return _collect_sheet_metrics(npc_key, out_path, cols, "flow_master", str(raw_path))


# ---------------------------------------------------------------------------
# Piecewise Anatomical Re-Proportioning Pipeline (96x96 R28 -> 128x128 R40)
# ---------------------------------------------------------------------------
def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(1e-5, edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _measure_head_width_px(cell_rgba: np.ndarray, head_u: float = 0.30) -> int:
    op = cell_rgba[:, :, 3] > 127
    ys = np.where(op)[0]
    if ys.size == 0:
        return 0
    y0, y1 = int(ys.min()), int(ys.max())
    h = y1 - y0 + 1
    head_end = min(y1, y0 + max(4, int(round(h * head_u))))
    max_w = 0
    for yy in range(y0 + 1, head_end + 1):
        xs = np.where(op[yy])[0]
        if xs.size > 0:
            max_w = max(max_w, int(xs.max() - xs.min() + 1))
    return max_w


def _reproportion_cell_96_to_128(
    src_cell: np.ndarray,
    src_top_idle: int,
    src_bot_idle: int,
    src_cx: float,
    target_px_h: int,
    head_u: float,
    head_sx: float,
    body_sx: float,
) -> np.ndarray:
    """Crisp piecewise anatomical resampling: slimmer ~4.15x head + elongated torso/legs, feet at y=123."""
    sh, sw, _ = src_cell.shape
    old_h = float(src_bot_idle - src_top_idle + 1)

    dst_bot = float(Y_BOT)
    dst_top = dst_bot - float(target_px_h) + 1.0

    # Target ~4.15x head-to-body ratio -> head occupies ~24% of total height, torso+legs ~76%
    dst_head_h = float(round(float(target_px_h) / 4.15))
    dst_body_h = float(target_px_h) - dst_head_h
    dst_torso_h = round(dst_body_h * 0.44)
    dst_leg_h = dst_body_h - dst_torso_h

    src_neck_y = float(src_top_idle) + head_u * old_h
    src_waist_y = float(src_top_idle) + 0.64 * old_h
    dst_neck_y = dst_top + dst_head_h
    dst_waist_y = dst_neck_y + dst_torso_h

    head_sy = dst_head_h / max(4.0, src_neck_y - float(src_top_idle))
    torso_sy = dst_torso_h / max(4.0, src_waist_y - src_neck_y)
    leg_sy = dst_leg_h / max(4.0, float(src_bot_idle) + 1.0 - src_waist_y)

    # Piecewise monotonic dst_y -> src_y map (preserving walk bobbing above dst_top at head_sy)
    dy_arr = np.arange(CELL_H, dtype=np.float32)
    sy_arr = np.zeros(CELL_H, dtype=np.float32)
    for dy_i in range(CELL_H):
        dy = float(dy_i)
        if dy <= dst_neck_y:
            sy_arr[dy_i] = src_neck_y + (dy - dst_neck_y) / head_sy
        elif dy <= dst_waist_y:
            sy_arr[dy_i] = src_neck_y + (dy - dst_neck_y) / torso_sy
        else:
            sy_arr[dy_i] = src_waist_y + (dy - dst_waist_y) / leg_sy

    # Gentle 2px smoothing around neck & waist transitions so clothing seams never kink
    sy_smooth = sy_arr.copy()
    neck_i = int(round(dst_neck_y))
    waist_i = int(round(dst_waist_y))
    for k in (neck_i, waist_i):
        lo = max(1, k - 2)
        hi = min(CELL_H - 2, k + 2)
        for yi in range(lo, hi + 1):
            sy_smooth[yi] = 0.25 * sy_arr[yi - 1] + 0.50 * sy_arr[yi] + 0.25 * sy_arr[yi + 1]
    sy_arr = sy_smooth

    # Normalized height coordinate u(dy) for horizontal width blending (head_sx -> body_sx)
    u_arr = np.clip((sy_arr - float(src_top_idle)) / max(1.0, old_h), 0.0, 1.0)
    w_blend = _smoothstep(max(0.05, head_u - 0.04), min(0.60, head_u + 0.09), u_arr)
    sx_scale_y = head_sx * (1.0 - w_blend) + body_sx * w_blend

    dx_arr = np.arange(CELL_W, dtype=np.float32)[None, :]
    dst_cx = (CELL_W - 1) * 0.5
    sx_grid = src_cx + (dx_arr - dst_cx) / sx_scale_y[:, None]
    sy_grid = np.broadcast_to(sy_arr[:, None], (CELL_H, CELL_W))

    valid = (sx_grid >= 0.0) & (sx_grid <= float(sw - 1)) & (sy_grid >= 0.0) & (sy_grid <= float(sh - 1))

    src_op = (src_cell[:, :, 3] > 127).astype(np.float32)
    x0 = np.clip(np.floor(sx_grid).astype(np.int32), 0, sw - 1)
    y0 = np.clip(np.floor(sy_grid).astype(np.int32), 0, sh - 1)
    x1 = np.clip(x0 + 1, 0, sw - 1)
    y1 = np.clip(y0 + 1, 0, sh - 1)
    fx = sx_grid - x0
    fy = sy_grid - y0

    # Smooth bilinear alpha coverage thresholded cleanly to binary silhouette
    a_cov = (
        (1.0 - fx) * (1.0 - fy) * src_op[y0, x0]
        + fx * (1.0 - fy) * src_op[y0, x1]
        + (1.0 - fx) * fy * src_op[y1, x0]
        + fx * fy * src_op[y1, x1]
    )
    dst_op = valid & (a_cov >= 0.49)

    # Suppress isolated 1px noise speckles
    pad_o = np.pad(dst_op, 1, mode="constant", constant_values=False)
    n8 = (
        pad_o[:-2, :-2].astype(np.int8) + pad_o[:-2, 1:-1] + pad_o[:-2, 2:]
        + pad_o[1:-1, :-2] + pad_o[1:-1, 2:]
        + pad_o[2:, :-2] + pad_o[2:, 1:-1] + pad_o[2:, 2:]
    )
    dst_op[n8 == 0] = False

    # Sample RGB ONLY from opaque pixels (nearest valid opaque neighbor among the 4 corners)
    nx = np.clip(np.rint(sx_grid).astype(np.int32), 0, sw - 1)
    ny = np.clip(np.rint(sy_grid).astype(np.int32), 0, sh - 1)
    out = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)

    nearest_op = src_op[ny, nx] > 0.5
    direct_mask = dst_op & nearest_op
    out[direct_mask, :3] = src_cell[ny[direct_mask], nx[direct_mask], :3]
    out[direct_mask, 3] = 255

    # For boundary pixels where nearest corner was transparent, pick closest opaque corner of the 2x2 quad
    edge_fill = dst_op & (~nearest_op)
    if np.any(edge_fill):
        ey, ex = np.where(edge_fill)
        for yy, xx in zip(ey.tolist(), ex.tolist()):
            cands = []
            for cy, cx in ((y0[yy, xx], x0[yy, xx]), (y0[yy, xx], x1[yy, xx]), (y1[yy, xx], x0[yy, xx]), (y1[yy, xx], x1[yy, xx])):
                if src_op[cy, cx] > 0.5:
                    d2 = (float(cx) - float(sx_grid[yy, xx])) ** 2 + (float(cy) - float(sy_grid[yy, xx])) ** 2
                    cands.append((d2, cy, cx))
            if cands:
                cands.sort(key=lambda t: t[0])
                _, bcy, bcx = cands[0]
                out[yy, xx, :3] = src_cell[bcy, bcx, :3]
                out[yy, xx, 3] = 255

    return warm_border_guard(out)


def build_from_r28_reproportion(npc_key: str) -> Dict:
    src_path = R28_NPC_DIR / f"{npc_key}_sheet.png"
    if not src_path.exists():
        raise FileNotFoundError(f"Missing R28 NPC source sheet: {src_path}")

    src_arr = np.asarray(Image.open(src_path).convert("RGBA"), dtype=np.uint8)
    sh, sw, _ = src_arr.shape
    cols = 8 if sw >= 700 else 6
    scw = sw // cols
    sch = sh // ROWS

    front_idle = _get_cell(src_arr, 0, 0, scw, sch)
    ys0, _xs0 = np.where(front_idle[:, :, 3] > 127)
    src_top_idle = int(ys0.min())
    src_bot_idle = int(ys0.max())

    cfg = NPC_REPROP_CFG[npc_key]
    head_u = float(cfg["head_u"])
    old_head_w = max(16, _measure_head_width_px(front_idle, head_u=head_u))
    head_sx = float(np.clip(float(cfg["target_head_w_px"]) / float(old_head_w), 0.72, 1.02))
    body_sx = float(cfg["body_sx"])

    target_h_m = R40_NPC_TARGET_HEIGHTS_M[npc_key]
    target_px_h = int(round(target_h_m / TARGET_M_PER_PX))

    out_sheet = np.zeros((ROWS * CELL_H, cols * CELL_W, 4), dtype=np.uint8)

    for r in range(ROWS):
        row_idle = _get_cell(src_arr, r, 0, scw, sch)
        rys, _ = np.where(row_idle[:, :, 3] > 127)
        # Measure horizontal center around mid-torso & legs so asymmetrical arms/hats don't drift side poses
        y_mid0 = int(rys.min()) + int(round((int(rys.max()) - int(rys.min())) * 0.25))
        y_mid1 = int(rys.max())
        mids = []
        for yy in range(y_mid0, y_mid1 + 1):
            rxs = np.where(row_idle[yy, :, 3] > 127)[0]
            if rxs.size > 0:
                mids.append(0.5 * (float(rxs.min()) + float(rxs.max())))
        src_cx = float(np.median(mids)) if mids else (scw - 1) * 0.5

        for c in range(cols):
            scell = _get_cell(src_arr, r, c, scw, sch)
            dcell = _reproportion_cell_96_to_128(
                scell,
                src_top_idle=src_top_idle,
                src_bot_idle=src_bot_idle,
                src_cx=src_cx,
                target_px_h=target_px_h,
                head_u=head_u,
                head_sx=head_sx,
                body_sx=body_sx,
            )
            _set_cell(out_sheet, r, c, dcell)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_DIR / f"{npc_key}_sheet.png"
    Image.fromarray(out_sheet, mode="RGBA").save(out_path)
    return _collect_sheet_metrics(npc_key, out_path, cols, "r28_reproportioned", str(src_path))


def build_mia_from_r38() -> Dict:
    src_path = R38_HERO_DIR / "mia_sheet.png"
    if not src_path.exists():
        raise FileNotFoundError(f"Missing R38 Mia hero sheet: {src_path}")

    src_arr = np.asarray(Image.open(src_path).convert("RGBA"), dtype=np.uint8)
    sh, sw, _ = src_arr.shape
    cols = sw // CELL_W
    rows = sh // CELL_H
    out_sheet = np.zeros_like(src_arr)
    for r in range(rows):
        for c in range(cols):
            cell = _get_cell(src_arr, r, c, CELL_W, CELL_H)
            _set_cell(out_sheet, r, c, warm_border_guard(cell, min_luma=45.0), CELL_W, CELL_H)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_DIR / "mia_sheet.png"
    Image.fromarray(out_sheet, mode="RGBA").save(out_path)
    return _collect_sheet_metrics("mia", out_path, cols, "r38_mia_normalized", str(src_path))


def _collect_sheet_metrics(npc_key: str, out_path: Path, cols: int, pipeline: str, src_path: str) -> Dict:
    im = Image.open(out_path).convert("RGBA")
    arr = np.asarray(im, dtype=np.uint8)
    c0 = arr[0:CELL_H, 0:CELL_W]
    op0 = c0[:, :, 3] > 127
    ys, _xs = np.where(op0)
    top_y = int(ys.min())
    bot_y = int(ys.max())
    vis_h = bot_y - top_y + 1
    foot_y = bot_y + 1

    target_h_m = R40_NPC_TARGET_HEIGHTS_M[npc_key]
    world_px_m = target_h_m / float(max(16, vis_h))
    head_w_px = _measure_head_width_px(c0, head_u=0.22)
    head_w_m = round(head_w_px * world_px_m, 4)

    semi_alpha = int(np.sum((arr[:, :, 3] > 0) & (arr[:, :, 3] < 255)))

    # Check minimum warm sel-out outline luminance across all cells
    min_ol_luma = 255.0
    for r in range(ROWS):
        for c in range(cols):
            cell = arr[r * CELL_H : (r + 1) * CELL_H, c * CELL_W : (c + 1) * CELL_W]
            op = cell[:, :, 3] > 127
            if not np.any(op):
                continue
            pad = np.pad(op, 1, mode="constant", constant_values=False)
            has4 = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
            ring1 = op & (~has4)
            rgb = cell[:, :, :3].astype(np.float32)
            luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
            if np.any(ring1):
                min_ol_luma = min(min_ol_luma, float(luma[ring1].min()))

    nonempty_cells = sum(
        1
        for r in range(ROWS)
        for c in range(cols)
        if np.any(arr[r * CELL_H : (r + 1) * CELL_H, c * CELL_W : (c + 1) * CELL_W, 3] > 127)
    )

    return {
        "npc_key": npc_key,
        "pipeline": pipeline,
        "source_path": src_path,
        "out_path": str(out_path),
        "sheet_size": [im.width, im.height],
        "cols": cols,
        "rows": ROWS,
        "cell_px": [CELL_W, CELL_H],
        "nonempty_cells": nonempty_cells,
        "total_cells": cols * ROWS,
        "target_height_m": target_h_m,
        "front_vis_h_px": vis_h,
        "front_top_y": top_y,
        "front_foot_y": foot_y,
        "world_pixel_size_m": round(world_px_m, 6),
        "head_w_px": head_w_px,
        "head_w_m": head_w_m,
        "semi_alpha_px": semi_alpha,
        "min_outline_luma": round(min_ol_luma, 2),
        "has_mipmaps": bool(im.info.get("mipmaps", False)),
    }


def _find_flow_master(npc_key: str) -> Optional[Path]:
    for ext in (".png", ".webp", ".jpg", ".jpeg"):
        cand = GEN_RAW_DIR / f"npc_{npc_key}_master{ext}"
        if cand.exists():
            return cand
    return None


def _load_zh_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        REPO_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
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


def build_scale_contact_sheet(npc_records: List[Dict]) -> Path:
    """Line up all 4 R38 Heroes + all 13 R40 NPCs at true world meter scale (100 px = 1.0 m)."""
    entries: List[Dict] = []

    for hk in ("aren", "baron", "lina", "mia"):
        hp = R38_HERO_DIR / f"{hk}_sheet.png"
        arr = np.asarray(Image.open(hp).convert("RGBA"), dtype=np.uint8)
        c0 = arr[0:CELL_H, 0:CELL_W]
        ys, xs = np.where(c0[:, :, 3] > 127)
        y0, y1 = int(ys.min()), int(ys.max())
        x0, x1 = int(xs.min()), int(xs.max())
        crop = c0[y0 : y1 + 1, x0 : x1 + 1]
        vis_h = y1 - y0 + 1
        th_m = R38_HERO_TARGET_HEIGHTS_M[hk]
        entries.append({
            "group": "HERO",
            "key": f"{hk} (R38)",
            "crop": crop,
            "target_h_m": th_m,
            "vis_h_px": vis_h,
            "px_m": th_m / float(vis_h),
        })

    for rec in npc_records:
        nk = rec["npc_key"]
        arr = np.asarray(Image.open(rec["out_path"]).convert("RGBA"), dtype=np.uint8)
        c0 = arr[0:CELL_H, 0:CELL_W]
        ys, xs = np.where(c0[:, :, 3] > 127)
        y0, y1 = int(ys.min()), int(ys.max())
        x0, x1 = int(xs.min()), int(xs.max())
        crop = c0[y0 : y1 + 1, x0 : x1 + 1]
        vis_h = y1 - y0 + 1
        th_m = float(rec["target_height_m"])
        entries.append({
            "group": "NPC",
            "key": nk,
            "crop": crop,
            "target_h_m": th_m,
            "vis_h_px": vis_h,
            "px_m": th_m / float(vis_h),
        })

    slot_w = 136
    pad_x = 32
    header_h = 96
    footer_h = 84
    baseline_y = header_h + 230  # leaves room for up to 2.1m ruler
    W = pad_x * 2 + len(entries) * slot_w
    H = baseline_y + footer_h

    canvas = Image.new("RGBA", (W, H), (236, 242, 248, 255))
    draw = ImageDraw.Draw(canvas)
    f_title = _load_zh_font(28)
    f_sub = _load_zh_font(17)
    f_lbl = _load_zh_font(14)

    draw.rectangle([0, 0, W, header_h], fill=(22, 48, 72, 255))
    draw.text(
        (28, 16),
        "Round 40 角色世界比例对齐校检图 (100 px = 1.00 m | 4 名 R38 主角 vs 13 名 R40 128px NPC)",
        fill=(255, 244, 214, 255),
        font=f_title,
    )
    draw.text(
        (28, 56),
        "所有角色均按实际不透明像素高度换算世界像素密度 (~0.0155 m/px) 并严格对齐脚底地平线 y=0.00m",
        fill=(182, 224, 248, 255),
        font=f_sub,
    )

    # Meter ruler lines (100 px = 1.0 m)
    for m_step in (0.0, 0.5, 1.0, 1.5, 1.8, 2.0):
        ry = int(round(baseline_y - m_step * 100.0))
        col = (64, 88, 112, 255) if m_step == 0.0 else (188, 204, 220, 255)
        w_line = 3 if m_step == 0.0 else 1
        draw.line([(pad_x - 16, ry), (W - pad_x + 16, ry)], fill=col, width=w_line)
        draw.text((8, ry - 9), f"{m_step:.1f}m", fill=(54, 78, 102, 255), font=f_lbl)

    # Vertical divider between Heroes (4) and NPCs (13)
    div_x = pad_x + 4 * slot_w - 4
    draw.line([(div_x, header_h + 10), (div_x, H - 16)], fill=(208, 160, 62, 255), width=2)

    for idx, ent in enumerate(entries):
        sx = pad_x + idx * slot_w
        bg_c = (224, 240, 250, 255) if ent["group"] == "HERO" else (244, 246, 240, 255)
        draw.rounded_rectangle([sx + 4, header_h + 14, sx + slot_w - 8, baseline_y], radius=8, fill=bg_c, outline=(196, 210, 224, 255))

        crop = ent["crop"]
        ch, cw, _ = crop.shape
        # Exact true-scale display height in px (100 px = 1.0 m)
        disp_h = max(16, int(round(ent["target_h_m"] * 100.0)))
        disp_w = max(8, int(round(cw * (float(disp_h) / float(ch)))))
        scaled_im = Image.fromarray(crop, mode="RGBA").resize((disp_w, disp_h), Image.Resampling.NEAREST)

        px = sx + (slot_w - disp_w) // 2
        py = baseline_y - disp_h
        canvas.paste(scaled_im, (px, py), scaled_im)

        lbl_col = (18, 72, 128, 255) if ent["group"] == "HERO" else (36, 54, 72, 255)
        draw.text((sx + 10, baseline_y + 10), ent["key"], fill=lbl_col, font=f_lbl)
        draw.text((sx + 10, baseline_y + 30), f"{ent['target_h_m']:.2f}m ({ent['vis_h_px']}px)", fill=(74, 92, 110, 255), font=f_lbl)
        draw.text((sx + 10, baseline_y + 48), f"{ent['px_m']:.4f} m/px", fill=(96, 114, 130, 255), font=f_lbl)

    QA_SCALE_CHECK_PATH.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(QA_SCALE_CHECK_PATH)
    return QA_SCALE_CHECK_PATH


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", default=NPC_KEYS)
    args = ap.parse_args()

    records: List[Dict] = []
    for key in args.only:
        if key not in R40_NPC_TARGET_HEIGHTS_M:
            raise ValueError(f"Unknown R40 NPC key: {key}")
        flow_raw = _find_flow_master(key)
        if flow_raw is not None:
            rec = build_from_flow_master(key, flow_raw)
        elif key == "mia":
            rec = build_mia_from_r38()
        else:
            rec = build_from_r28_reproportion(key)
        records.append(rec)

    qa_path = build_scale_contact_sheet(records)
    manifest = {
        "round": 40,
        "target_m_per_px": TARGET_M_PER_PX,
        "npc_count": len(records),
        "qa_scale_check_path": str(qa_path),
        "npcs": {r["npc_key"]: r for r in records},
    }
    MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST_PATH.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")

    # Strict self-verification summary
    all_ok = all(
        r["semi_alpha_px"] == 0
        and not r["has_mipmaps"]
        and r["cell_px"] == [128, 128]
        and r["nonempty_cells"] == r["total_cells"]
        and r["min_outline_luma"] >= 44.5
        and abs(r["front_foot_y"] - 124) <= 1
        for r in records
    )
    print(json.dumps({"ok": all_ok, "npc_count": len(records), "qa_board": str(qa_path), "manifest": str(MANIFEST_PATH)}, ensure_ascii=False, indent=2))
    if not all_ok:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
