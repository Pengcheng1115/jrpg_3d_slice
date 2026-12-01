#!/usr/bin/env python3
"""Build Round 40 Chapter 1 Monster Sprite Sheets (8-Col x 4-Row, 768x384 RGBA8, 0 Mipmaps).

Generates:
  - godot_project/assets/round40_polish_ch1/sprites/monsters/mon_road_bandit_sheet.png
  - godot_project/assets/round40_polish_ch1/sprites/monsters/mon_moss_stalker_sheet.png
  - godot_project/assets/round40_polish_ch1/sprites/monsters/mon_siphon_golem_sheet.png
  - deliverables/round40/r40_ch1_monsters_metrics.json
  - deliverables/round40/qa/r40_ch1_monsters_qa.png

Pipeline:
  1. Whenever `deliverables/round40/gen_raw/<key>_master.{png,jpg,jpeg,webp}` exists,
     ingests the 5 poses on `#FF00FF` magenta chroma-key using the exact R38 2D
     border-flood connected-component extraction pipeline, premultiplied-safe box
     downscale, binary alpha, and warm sel-out outline luminance >= 44.5.
  2. When a Flow master is not yet present on disk, synthesizes crisp high-craft
     pixel-art fallback sprites directly at target cell resolution so headless and
     3D gates run immediately, while remaining 100% ready for drop-in Flow masters.
"""

from __future__ import annotations

import json
import math
from collections import deque
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
RAW_DIR = REPO_ROOT / "deliverables" / "round40" / "gen_raw"
OUT_DIR = REPO_ROOT / "godot_project" / "assets" / "round40_polish_ch1" / "sprites" / "monsters"
R38_HERO_DIR = REPO_ROOT / "godot_project" / "assets" / "round38_heroes" / "sprites" / "chars"
METRICS_PATH = REPO_ROOT / "deliverables" / "round40" / "r40_ch1_monsters_metrics.json"
QA_DIR = REPO_ROOT / "deliverables" / "round40" / "qa"

CELL_W = 96
CELL_H = 96
COLS = 8
ROWS = 4
MIN_OUTLINE_LUMA = 44.8  # Strictly >= 44.5 warm sel-out outline luminance

SPECS = [
    {
        "key": "mon_road_bandit",
        "name_zh": "赤铁劫道贼 (Lv.7-11 · 1.74m)",
        "target_h": 74,
        "max_w": 78,
        "foot_y": 92,
        "hover": False,
        "stride_dx": 2.4,
    },
    {
        "key": "mon_moss_stalker",
        "name_zh": "苔皮林潜行兽 (Lv.8-10 · 1.58m)",
        "target_h": 68,
        "max_w": 80,
        "foot_y": 92,
        "hover": False,
        "stride_dx": 2.5,
    },
    {
        "key": "mon_siphon_golem",
        "name_zh": "失控汲风魔像·零号试作 (Lv.12 Boss · 2.48m)",
        "target_h": 88,
        "max_w": 86,
        "foot_y": 92,
        "hover": False,
        "stride_dx": 2.0,
    },
]


def _find_flow_master(key: str) -> Optional[Path]:
    for ext in ("png", "jpg", "jpeg", "webp"):
        cand = RAW_DIR / f"{key}_master.{ext}"
        if cand.exists():
            return cand
    return None


def _extract_five_poses_2d(img_path: Path, min_area: int = 1200) -> List[np.ndarray]:
    """Border-connected flood-fill chroma-key extraction on #FF00FF (R38 pipeline)."""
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
        rgba[pink_cast, 0] = np.clip(np.minimum(r[pink_cast], g[pink_cast] + 12), 0, 255).astype(np.uint8)
        rgba[pink_cast, 2] = np.clip(np.minimum(b[pink_cast], g[pink_cast] + 10), 0, 255).astype(np.uint8)
    # Remove residual lavender AA fringe on bright edges (none of the 3 Ch1 monsters use purple)
    any_lavender = fg & (mag_ex > 30) & (r > 125) & (b > 125)
    if np.any(any_lavender):
        rgba[any_lavender, 0] = np.clip(np.minimum(r[any_lavender], g[any_lavender] + 8), 0, 255).astype(np.uint8)
        rgba[any_lavender, 2] = np.clip(np.minimum(b[any_lavender], g[any_lavender] + 8), 0, 255).astype(np.uint8)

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
        raise RuntimeError(f"{img_path.name}: expected 5 major components, found {len(majors)} (all={len(comps)})")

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
        if best_i >= 0 and best_d <= 65.0:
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

    h, w, _ = out.shape
    p2 = np.pad(op, 1, mode="constant", constant_values=False)
    ring = op & ~(p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:])
    rgb_o = out[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb_o[:, :, 0] + 0.587 * rgb_o[:, :, 1] + 0.114 * rgb_o[:, :, 2]

    hi_rim = ring & (luma > 188.0)
    if np.any(hi_rim):
        rgb_o[hi_rim] = rgb_o[hi_rim] * 0.62 + np.array([58.0, 44.0, 34.0]) * 0.38

    luma = 0.299 * rgb_o[:, :, 0] + 0.587 * rgb_o[:, :, 1] + 0.114 * rgb_o[:, :, 2]
    lo_rim = ring & (luma < min_luma)
    if np.any(lo_rim):
        warm = np.array([1.10, 0.96, 0.84], dtype=np.float32)
        wl = float(0.299 * warm[0] + 0.587 * warm[1] + 0.114 * warm[2])
        delta = (min_luma + 1.2 - luma[lo_rim]) / wl
        rgb_o[lo_rim] = np.clip(rgb_o[lo_rim] + delta[:, None] * warm[None, :], 0, 255)

    out[:, :, :3] = np.rint(rgb_o).astype(np.uint8)
    # Final clamp pass in case integer rounding dropped a rim pixel below 44.5
    rgb_chk = out[:, :, :3].astype(np.float32)
    luma_chk = 0.299 * rgb_chk[:, :, 0] + 0.587 * rgb_chk[:, :, 1] + 0.114 * rgb_chk[:, :, 2]
    still_lo = ring & (luma_chk < 44.5)
    if np.any(still_lo):
        out[still_lo, 0] = np.clip(out[still_lo, 0].astype(np.int32) + 4, 0, 255).astype(np.uint8)
        out[still_lo, 1] = np.clip(out[still_lo, 1].astype(np.int32) + 3, 0, 255).astype(np.uint8)
        out[still_lo, 2] = np.clip(out[still_lo, 2].astype(np.int32) + 2, 0, 255).astype(np.uint8)
    return out


def _pixelize_pose(crop: np.ndarray, scale: float, max_w: int, max_h: int) -> np.ndarray:
    """Crisp pixel-art downsampling with cluster-aware binary alpha & warm outline guard."""
    sh, sw, _ = crop.shape
    eff_s = min(scale, max_w / max(1.0, sw), max_h / max(1.0, sh))
    tw = max(12, int(round(sw * eff_s)))
    th = max(12, int(round(sh * eff_s)))

    alpha_f = (crop[:, :, 3] > 127).astype(np.float32)
    rgb_f = crop[:, :, :3].astype(np.float32) * alpha_f[:, :, None]

    a_im = Image.fromarray((alpha_f * 255.0).astype(np.uint8), mode="L").resize((tw, th), Image.Resampling.BOX)
    a_ds = np.asarray(a_im, dtype=np.float32) / 255.0

    out = np.zeros((th, tw, 4), dtype=np.uint8)
    valid = a_ds >= 0.42
    for ch in range(3):
        c_im = Image.fromarray(np.clip(rgb_f[:, :, ch], 0, 255).astype(np.uint8), mode="L").resize(
            (tw, th), Image.Resampling.BOX
        )
        c_ds = np.asarray(c_im, dtype=np.float32)
        out[valid, ch] = np.clip(np.rint(c_ds[valid] / np.maximum(a_ds[valid], 0.05)), 0, 255).astype(np.uint8)
    out[valid, 3] = 255
    out[~valid] = (0, 0, 0, 0)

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
                if len(pts) < 5:
                    for py, px in pts:
                        out[py, px] = (0, 0, 0, 0)

    return _enforce_warm_selout_guard(out)


def _place_in_cell(sprite: np.ndarray, foot_y: int, dx: int = 0, dy: int = 0) -> np.ndarray:
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    sh, sw, _ = sprite.shape
    op = sprite[:, :, 3] > 127
    if not np.any(op):
        return cell
    ys, xs = np.where(op)
    cx = int(round((xs.min() + xs.max()) * 0.5))
    y_bot = int(ys.max())
    ox = (CELL_W // 2 - cx) + dx
    oy = (foot_y - y_bot) + dy
    ox = max(2 - int(xs.min()), min((CELL_W - 3) - int(xs.max()), ox))
    oy = max(2 - int(ys.min()), min((CELL_H - 3) - int(ys.max()), oy))
    for y in range(sh):
        ty = oy + y
        if ty < 2 or ty >= CELL_H - 2:
            continue
        for x in range(sw):
            tx = ox + x
            if tx < 2 or tx >= CELL_W - 2:
                continue
            if sprite[y, x, 3] > 127:
                cell[ty, tx] = sprite[y, x]
    return cell


def _smooth_stance_shift(cell: np.ndarray, top_dx: float = 0.0, mid_dy: float = 0.0, hover: bool = False) -> np.ndarray:
    op = cell[:, :, 3] > 127
    if not np.any(op):
        return cell.copy()
    ys, _ = np.where(op)
    y_top, y_bot = int(ys.min()), int(ys.max())
    span = max(1.0, float(y_bot - y_top))
    out = np.zeros_like(cell)
    for y in range(2, CELL_H - 2):
        u = 1.0 if hover else max(0.0, min(1.0, (y_bot - y) / span))
        u_curve = u * u if not hover else (0.5 + 0.5 * math.sin(u * math.pi))
        sx_off = int(round(top_dx * u_curve))
        sy_off = int(round(mid_dy * (1.0 if hover else u)))
        src_y = y - sy_off
        if src_y < 0 or src_y >= CELL_H:
            continue
        for x in range(2, CELL_W - 2):
            src_x = x - sx_off
            if 0 <= src_x < CELL_W and cell[src_y, src_x, 3] > 127:
                out[y, x] = cell[src_y, src_x]
    return _enforce_warm_selout_guard(out)


# ---------------------------------------------------------------------------
# Procedural High-Craft Pixel Art Fallback Sprites (when gen_raw is absent)
# ---------------------------------------------------------------------------
def _new_canvas(w: int = 64, h: int = 76) -> Tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _apply_pixel_outline_and_crop(img: Image.Image) -> np.ndarray:
    """Add warm dark sepia sel-out outline (>= 45 luma) around opaque pixels and tightly crop."""
    arr = np.asarray(img, dtype=np.uint8)
    h, w, _ = arr.shape
    op = arr[:, :, 3] > 127
    if not np.any(op):
        return arr

    out = arr.copy()
    outline_col = np.array([62, 42, 34, 255], dtype=np.uint8)  # Luma = 47.0 >= 44.5
    pad = np.pad(op, 1, mode="constant", constant_values=False)
    adj = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]
    border = (~op) & adj
    out[border] = outline_col

    op2 = out[:, :, 3] > 127
    ys, xs = np.where(op2)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    cropped = out[y0 : y1 + 1, x0 : x1 + 1]
    return _enforce_warm_selout_guard(cropped)


def _shade_textured_pixels(arr: np.ndarray, mode: str) -> np.ndarray:
    """Add crisp directional top-left pixel-art shading & subtle surface texture inside opaque regions."""
    out = arr.copy()
    h, w, _ = out.shape
    op = out[:, :, 3] > 127
    if not np.any(op):
        return out
    ys, xs = np.where(op)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    span_y = max(1.0, float(y1 - y0))
    span_x = max(1.0, float(x1 - x0))
    yy, xx = np.mgrid[0:h, 0:w]
    u = (yy - y0) / span_y
    v = (xx - x0) / span_x

    # Preserve outline pixels untouched; shade interior pixels for rich 16-bit JRPG pixel craft
    p2 = np.pad(op, 1, mode="constant", constant_values=False)
    interior = op & (p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:])
    checker = ((xx + yy) & 1) == 0

    rgb = out[:, :, :3].astype(np.float32)
    # Top-left rim highlight & bottom-right core shadow
    lit = interior & ((u * 0.72 + v * 0.48) < 0.42)
    shd = interior & ((u * 0.72 + v * 0.48) > 0.72)
    rgb[lit] = np.clip(rgb[lit] * 1.12 + 8.0, 0, 255)
    rgb[shd] = np.clip(rgb[shd] * 0.84, 0, 255)
    # Subtle pixel dither grain so large flats read like hand-pixelled 16-bit sprites
    grain = interior & checker & ((u > 0.30) & (u < 0.88))
    rgb[grain] = np.clip(rgb[grain] * 0.94, 0, 255)

    # Interior dark crease lines where neighboring pixels have high color contrast
    rgb_pad = np.pad(rgb, ((1, 1), (1, 1), (0, 0)), mode="edge")
    diff_up = np.max(np.abs(rgb - rgb_pad[:-2, 1:-1]), axis=2)
    crease = interior & (diff_up > 52.0) & (u > 0.12)
    rgb[crease] = np.clip(rgb[crease] * 0.78, 0, 255)

    out[:, :, :3] = np.rint(rgb).astype(np.uint8)
    return out


def _draw_bandit_pose(mode: str) -> np.ndarray:
    """Crimson-iron highway bandit with hood, leather armor, brass shoulder pauldrons, twin sabers."""
    w, h = 82, 86
    img, d = _new_canvas(w, h)
    cx = 40
    ink = (72, 48, 38, 255)
    crimson = (176, 46, 48, 255)
    crimson_hi = (224, 86, 72, 255)
    crimson_sh = (118, 32, 36, 255)
    leather = (116, 78, 52, 255)
    leather_hi = (158, 114, 76, 255)
    brass = (224, 178, 76, 255)
    brass_sh = (162, 118, 44, 255)
    steel = (196, 208, 224, 255)
    steel_hi = (242, 248, 255, 255)
    skin = (232, 192, 158, 255)
    boot = (76, 56, 46, 255)
    boot_hi = (108, 82, 66, 255)

    # Flowing cloak tail behind legs
    if mode in ("front", "back", "guard"):
        d.polygon([(cx - 16, 36), (cx + 16, 36), (cx + 21, 70), (cx + 9, 67), (cx, 72), (cx - 10, 67), (cx - 21, 70)], fill=crimson_sh)
    else:
        d.polygon([(cx - 16, 36), (cx + 8, 36), (cx - 2, 70), (cx - 22, 68)], fill=crimson_sh)

    # Legs, knee guards & cuffed boots
    if mode in ("front", "guard", "back"):
        d.rectangle([cx - 11, 56, cx - 3, 74], fill=leather)
        d.rectangle([cx + 3, 56, cx + 11, 74], fill=leather)
        d.rectangle([cx - 11, 61, cx - 3, 64], fill=brass_sh)
        d.rectangle([cx + 3, 61, cx + 11, 64], fill=brass_sh)
        d.rectangle([cx - 13, 70, cx - 2, 80], fill=boot)
        d.rectangle([cx + 2, 70, cx + 13, 80], fill=boot)
        d.rectangle([cx - 13, 70, cx - 2, 73], fill=boot_hi)
        d.rectangle([cx + 2, 70, cx + 13, 73], fill=boot_hi)
    else:
        d.polygon([(cx - 8, 56), (cx - 1, 56), (cx - 8, 78), (cx - 15, 78)], fill=leather)
        d.polygon([(cx + 1, 56), (cx + 8, 56), (cx + 14, 78), (cx + 7, 78)], fill=leather_hi)
        d.rectangle([cx - 17, 72, cx - 6, 80], fill=boot)
        d.rectangle([cx + 6, 72, cx + 17, 80], fill=boot_hi)

    # Torso coat, cross-chest bandolier & belt
    if mode in ("front", "back", "guard"):
        d.polygon([(cx - 15, 29), (cx + 15, 29), (cx + 17, 61), (cx - 17, 61)], fill=crimson)
        d.rectangle([cx - 11, 32, cx + 11, 54], fill=leather if mode != "back" else crimson_sh)
        if mode != "back":
            d.line([(cx - 10, 32), (cx + 10, 48)], fill=leather_hi, width=3)
            d.rectangle([cx - 1, 37, cx + 2, 41], fill=brass)
        d.rectangle([cx - 14, 48, cx + 14, 53], fill=ink)
        d.rectangle([cx - 4, 47, cx + 4, 54], fill=brass)
        d.ellipse([cx - 20, 27, cx - 7, 39], fill=brass)
        d.ellipse([cx + 7, 27, cx + 20, 39], fill=brass)
        d.ellipse([cx - 18, 29, cx - 11, 34], fill=(248, 214, 128, 255))
        d.ellipse([cx + 11, 29, cx + 18, 34], fill=(248, 214, 128, 255))
    else:
        lean = 4 if mode == "attack" else 0
        d.polygon([(cx - 11 + lean, 29), (cx + 12 + lean, 29), (cx + 14, 61), (cx - 14, 61)], fill=crimson)
        d.rectangle([cx - 8 + lean, 33, cx + 9 + lean, 53], fill=leather_hi)
        d.line([(cx - 6 + lean, 33), (cx + 8 + lean, 47)], fill=brass_sh, width=2)
        d.rectangle([cx - 10, 48, cx + 12, 53], fill=brass)
        d.ellipse([cx - 8 + lean, 27, cx + 8 + lean, 39], fill=brass)

    # Head & crimson hood with fold rim
    hx = cx + (5 if mode == "attack" else (2 if mode == "right" else 0))
    d.polygon([(hx - 13, 12), (hx + 13, 12), (hx + 16, 30), (hx - 16, 30)], fill=crimson_hi)
    d.polygon([(hx - 10, 7), (hx + 10, 7), (hx + 13, 15), (hx - 13, 15)], fill=crimson)
    if mode != "back":
        if mode in ("front", "guard"):
            d.rectangle([hx - 8, 17, hx + 8, 26], fill=skin)
            d.polygon([(hx - 10, 22), (hx + 10, 22), (hx + 9, 31), (hx - 9, 31)], fill=crimson_sh)
            d.rectangle([hx - 6, 19, hx - 2, 22], fill=(255, 220, 96, 255))
            d.rectangle([hx + 2, 19, hx + 6, 22], fill=(255, 220, 96, 255))
        else:
            d.rectangle([hx - 2, 17, hx + 10, 26], fill=skin)
            d.polygon([(hx - 4, 22), (hx + 10, 22), (hx + 9, 31), (hx - 4, 31)], fill=crimson_sh)
            d.rectangle([hx + 4, 19, hx + 8, 22], fill=(255, 220, 96, 255))
    else:
        d.polygon([(hx - 12, 15), (hx + 12, 15), (hx + 16, 46), (hx - 16, 46)], fill=crimson_sh)
        d.line([(hx - 5, 18), (hx - 8, 42)], fill=crimson, width=2)
        d.line([(hx + 5, 18), (hx + 8, 42)], fill=crimson, width=2)

    # Curved iron sabers with brass handguards
    if mode == "front":
        d.line([(cx - 16, 36), (cx - 25, 59)], fill=steel, width=3)
        d.line([(cx - 17, 36), (cx - 26, 58)], fill=steel_hi, width=1)
        d.rectangle([cx - 19, 35, cx - 14, 39], fill=brass)
        d.line([(cx + 16, 36), (cx + 25, 59)], fill=steel, width=3)
        d.rectangle([cx + 14, 35, cx + 19, 39], fill=brass)
    elif mode == "guard":
        d.line([(cx - 18, 28), (cx + 16, 52)], fill=steel_hi, width=4)
        d.line([(cx + 18, 28), (cx - 16, 52)], fill=steel, width=4)
        d.rectangle([cx - 4, 37, cx + 4, 44], fill=brass)
    elif mode == "right":
        d.line([(cx + 6, 40), (cx + 29, 28)], fill=steel_hi, width=3)
        d.rectangle([cx + 2, 38, cx + 8, 43], fill=brass)
    elif mode == "attack":
        d.polygon([(cx + 10, 34), (cx + 39, 17), (cx + 35, 30), (cx + 14, 42)], fill=steel_hi)
        d.arc([cx + 12, 11, cx + 41, 52], start=-70, end=65, fill=(255, 210, 110, 255), width=3)
    else:
        d.line([(cx - 14, 34), (cx - 22, 54)], fill=steel, width=3)
        d.line([(cx + 14, 34), (cx + 22, 54)], fill=steel, width=3)

    return _apply_pixel_outline_and_crop(Image.fromarray(_shade_textured_pixels(np.asarray(img), mode)))


def _draw_moss_stalker_pose(mode: str) -> np.ndarray:
    """Emerald moss-armored forest beast with branched bark antlers, glowing eyes, stone claws."""
    w, h = 84, 78
    img, d = _new_canvas(w, h)
    cx = 42
    moss_dark = (52, 102, 58, 255)
    moss_mid = (84, 152, 76, 255)
    moss_hi = (144, 210, 110, 255)
    bark = (118, 86, 56, 255)
    bark_hi = (162, 122, 82, 255)
    stone = (148, 162, 154, 255)
    stone_hi = (192, 206, 198, 255)
    eye = (255, 212, 76, 255)

    # Hind legs & stone talons
    if mode in ("front", "back", "guard"):
        d.rectangle([cx - 16, 48, cx - 8, 70], fill=bark)
        d.rectangle([cx + 8, 48, cx + 16, 70], fill=bark)
        d.polygon([(cx - 19, 67), (cx - 7, 67), (cx - 5, 73), (cx - 21, 73)], fill=stone)
        d.polygon([(cx + 7, 67), (cx + 19, 67), (cx + 21, 73), (cx + 5, 73)], fill=stone)
    else:
        d.polygon([(cx - 20, 48), (cx - 10, 48), (cx - 16, 72), (cx - 24, 72)], fill=bark)
        d.polygon([(cx + 6, 48), (cx + 16, 48), (cx + 22, 72), (cx + 14, 72)], fill=bark_hi)

    # Mossy hunched torso + leafy back ridge tufts
    if mode in ("front", "back", "guard"):
        d.ellipse([cx - 22, 22, cx + 22, 56], fill=moss_dark)
        d.ellipse([cx - 19, 20, cx + 19, 48], fill=moss_mid)
        d.ellipse([cx - 13, 21, cx + 13, 35], fill=moss_hi)
        for tx in (-14, -5, 5, 14):
            d.polygon([(cx + tx - 4, 24), (cx + tx, 15), (cx + tx + 4, 24)], fill=moss_mid)
    else:
        sh = 5 if mode == "attack" else 0
        d.ellipse([cx - 22 + sh, 24, cx + 20 + sh, 54], fill=moss_dark)
        d.ellipse([cx - 18 + sh, 22, cx + 18 + sh, 46], fill=moss_mid)
        d.ellipse([cx - 10 + sh, 22, cx + 12 + sh, 34], fill=moss_hi)
        for tx in (-12, -3, 6):
            d.polygon([(cx + tx + sh - 3, 24), (cx + tx + sh, 16), (cx + tx + sh + 4, 24)], fill=moss_hi)

    # Bark mask head & branched horns
    hx = cx + (7 if mode == "attack" else (4 if mode == "right" else 0))
    hy = 28 if mode != "guard" else 32
    d.ellipse([hx - 12, hy - 10, hx + 12, hy + 10], fill=bark_hi)
    d.polygon([(hx - 10, hy - 6), (hx - 23, hy - 22), (hx - 17, hy - 22), (hx - 5, hy - 8)], fill=bark_hi)
    d.line([(hx - 16, hy - 14), (hx - 11, hy - 21)], fill=bark, width=2)
    d.polygon([(hx + 10, hy - 6), (hx + 23, hy - 22), (hx + 17, hy - 22), (hx + 5, hy - 8)], fill=bark_hi)
    d.line([(hx + 16, hy - 14), (hx + 11, hy - 21)], fill=bark, width=2)
    if mode != "back":
        if mode in ("front", "guard"):
            d.rectangle([hx - 8, hy - 2, hx - 2, hy + 2], fill=eye)
            d.rectangle([hx + 2, hy - 2, hx + 8, hy + 2], fill=eye)
            d.polygon([(hx - 5, hy + 5), (hx, hy + 8), (hx + 5, hy + 5)], fill=stone_hi)
        else:
            d.rectangle([hx + 3, hy - 2, hx + 9, hy + 2], fill=eye)
            d.polygon([(hx + 6, hy + 4), (hx + 12, hy + 6), (hx + 6, hy + 8)], fill=stone_hi)

    # Forelimbs / stone claws
    if mode == "front":
        d.polygon([(cx - 26, 36), (cx - 16, 34), (cx - 20, 62), (cx - 30, 60)], fill=moss_mid)
        d.polygon([(cx + 16, 34), (cx + 26, 36), (cx + 30, 60), (cx + 20, 62)], fill=moss_mid)
        d.rectangle([cx - 31, 58, cx - 19, 65], fill=stone_hi)
        d.rectangle([cx + 19, 58, cx + 31, 65], fill=stone_hi)
    elif mode == "guard":
        d.ellipse([cx - 20, 26, cx + 20, 58], fill=moss_hi)
        d.rectangle([cx - 14, 34, cx + 14, 54], fill=stone_hi)
        d.rectangle([cx - 10, 38, cx + 10, 50], fill=moss_dark)
    elif mode == "right":
        d.polygon([(cx + 8, 38), (cx + 24, 42), (cx + 28, 66), (cx + 16, 66)], fill=moss_hi)
        d.rectangle([cx + 16, 62, cx + 30, 69], fill=stone_hi)
    elif mode == "attack":
        d.polygon([(cx + 10, 34), (cx + 38, 28), (cx + 38, 42), (cx + 12, 46)], fill=moss_hi)
        d.polygon([(cx + 34, 24), (cx + 42, 32), (cx + 34, 46)], fill=(235, 248, 224, 255))
    return _apply_pixel_outline_and_crop(Image.fromarray(_shade_textured_pixels(np.asarray(img), mode)))


def _draw_siphon_golem_pose(mode: str) -> np.ndarray:
    """Towering Chapter 1 Boss: moss granite wind-golem with cyan rune core & brass siphon pipes."""
    w, h = 92, 92
    img, d = _new_canvas(w, h)
    cx = 46
    granite_dk = (92, 102, 106, 255)
    granite = (132, 144, 146, 255)
    granite_hi = (176, 188, 188, 255)
    moss = (86, 148, 82, 255)
    moss_hi = (134, 194, 102, 255)
    brass = (212, 162, 68, 255)
    brass_hi = (244, 206, 114, 255)
    cyan = (68, 236, 255, 255)
    cyan_hi = (196, 252, 255, 255)

    # Heavy stone legs & ankle rings
    if mode in ("front", "back", "guard"):
        d.rectangle([cx - 20, 56, cx - 6, 86], fill=granite_dk)
        d.rectangle([cx + 6, 56, cx + 20, 86], fill=granite_dk)
        d.rectangle([cx - 22, 77, cx - 4, 88], fill=granite)
        d.rectangle([cx + 4, 77, cx + 22, 88], fill=granite)
        d.rectangle([cx - 20, 74, cx - 6, 77], fill=brass)
        d.rectangle([cx + 6, 74, cx + 20, 77], fill=brass)
    else:
        d.polygon([(cx - 18, 56), (cx - 5, 56), (cx - 10, 88), (cx - 24, 88)], fill=granite_dk)
        d.polygon([(cx + 4, 56), (cx + 18, 56), (cx + 24, 88), (cx + 10, 88)], fill=granite)

    # Massive torso monolith + carved stone panel seams
    sh = 4 if mode == "attack" else 0
    d.polygon(
        [(cx - 24 + sh, 20), (cx + 24 + sh, 20), (cx + 18, 60), (cx - 18, 60)],
        fill=granite,
    )
    d.polygon(
        [(cx - 20 + sh, 22), (cx + 20 + sh, 22), (cx + 14, 34), (cx - 14, 34)],
        fill=granite_hi,
    )
    d.rectangle([cx - 16 + sh, 54, cx + 16 + sh, 58], fill=brass)
    # Overgrown emerald moss on shoulders
    d.ellipse([cx - 26 + sh, 16, cx - 8 + sh, 28], fill=moss)
    d.ellipse([cx + 8 + sh, 16, cx + 26 + sh, 28], fill=moss)
    d.ellipse([cx - 22 + sh, 17, cx - 12 + sh, 22], fill=moss_hi)
    d.ellipse([cx + 12 + sh, 17, cx + 22 + sh, 22], fill=moss_hi)

    # Federation illegal brass siphon pipes & pressure valves on back/shoulders
    d.rectangle([cx - 20 + sh, 6, cx - 12 + sh, 24], fill=brass)
    d.rectangle([cx + 12 + sh, 6, cx + 20 + sh, 24], fill=brass)
    d.rectangle([cx - 22 + sh, 4, cx - 10 + sh, 9], fill=brass_hi)
    d.rectangle([cx + 10 + sh, 4, cx + 22 + sh, 9], fill=brass_hi)
    d.ellipse([cx - 18 + sh, 10, cx - 10 + sh, 18], fill=cyan)
    d.ellipse([cx + 10 + sh, 10, cx + 18 + sh, 18], fill=cyan)

    # Head & glowing cyan visor
    hx = cx + sh + (3 if mode == "right" else 0)
    d.rectangle([hx - 10, 12, hx + 10, 26], fill=granite_hi)
    if mode != "back":
        d.rectangle([hx - 6, 17, hx + 6, 21], fill=cyan)
        d.rectangle([hx - 3, 18, hx + 3, 20], fill=cyan_hi)
        # Chest brass collar + wind-vein diamond core
        d.polygon([(cx + sh, 28), (cx + 12 + sh, 42), (cx + sh, 55), (cx - 12 + sh, 42)], fill=brass)
        d.polygon([(cx + sh, 30), (cx + 10 + sh, 42), (cx + sh, 53), (cx - 10 + sh, 42)], fill=cyan)
        d.polygon([(cx + sh, 35), (cx + 5 + sh, 42), (cx + sh, 49), (cx - 5 + sh, 42)], fill=cyan_hi)
    else:
        d.rectangle([cx - 8, 28, cx + 8, 52], fill=brass)
        d.ellipse([cx - 5, 34, cx + 5, 46], fill=cyan)

    # Huge rune stone fists
    if mode == "front":
        d.rectangle([cx - 36, 26, cx - 22, 62], fill=granite_hi)
        d.rectangle([cx + 22, 26, cx + 36, 62], fill=granite_hi)
        d.rectangle([cx - 36, 38, cx - 22, 42], fill=brass)
        d.rectangle([cx + 22, 38, cx + 36, 42], fill=brass)
        d.rectangle([cx - 34, 46, cx - 24, 54], fill=cyan)
        d.rectangle([cx + 24, 46, cx + 34, 54], fill=cyan)
    elif mode == "guard":
        d.rectangle([cx - 24, 24, cx - 4, 58], fill=granite_hi)
        d.rectangle([cx + 4, 24, cx + 24, 58], fill=granite_hi)
        d.rectangle([cx - 18, 32, cx + 18, 48], fill=brass)
        d.rectangle([cx - 10, 36, cx + 10, 44], fill=cyan_hi)
    elif mode == "right":
        d.rectangle([cx + 8, 28, cx + 28, 60], fill=granite_hi)
        d.rectangle([cx + 8, 38, cx + 28, 42], fill=brass)
        d.rectangle([cx + 14, 44, cx + 24, 52], fill=cyan)
    elif mode == "attack":
        d.polygon([(cx + 12, 24), (cx + 43, 16), (cx + 43, 46), (cx + 14, 48)], fill=granite_hi)
        d.rectangle([cx + 28, 24, cx + 40, 38], fill=cyan_hi)
        d.arc([cx + 20, 10, cx + 45, 54], start=-65, end=70, fill=cyan, width=3)

    return _apply_pixel_outline_and_crop(Image.fromarray(_shade_textured_pixels(np.asarray(img), mode)))


def _synthesize_five_poses(key: str) -> List[np.ndarray]:
    fn = {
        "mon_road_bandit": _draw_bandit_pose,
        "mon_moss_stalker": _draw_moss_stalker_pose,
        "mon_siphon_golem": _draw_siphon_golem_pose,
    }[key]
    return [fn("front"), fn("back"), fn("right"), fn("attack"), fn("guard")]


def _build_monster_sheet(spec: Dict) -> Tuple[np.ndarray, Dict]:
    key = spec["key"]
    raw_path = _find_flow_master(key)
    if raw_path is not None:
        source_mode = "flow_master"
        poses = _extract_five_poses_2d(raw_path)
        p_front, p_back, p_right, p_atk, p_grd = poses
        base_scale = spec["target_h"] / max(1.0, float(p_front.shape[0]))
        s_front = _pixelize_pose(p_front, base_scale, spec["max_w"], CELL_H - 6)
        s_back = _pixelize_pose(p_back, base_scale, spec["max_w"], CELL_H - 6)
        s_right = _pixelize_pose(p_right, base_scale, spec["max_w"], CELL_H - 6)
        s_left = s_right[:, ::-1].copy()
        atk_scale = base_scale * (1.08 if key == "mon_siphon_golem" else 1.0)
        s_atk_r = _pixelize_pose(p_atk, atk_scale, spec["max_w"] + 4, CELL_H - 4)
        s_atk_l = s_atk_r[:, ::-1].copy()
        s_grd_f = _pixelize_pose(p_grd, base_scale, spec["max_w"], CELL_H - 6)
        s_grd_l = s_grd_f[:, ::-1].copy()
    else:
        source_mode = "procedural_fallback"
        p_front, p_back, p_right, p_atk, p_grd = _synthesize_five_poses(key)
        base_scale = spec["target_h"] / max(1.0, float(p_front.shape[0]))
        s_front = _pixelize_pose(p_front, base_scale, spec["max_w"], CELL_H - 6)
        s_back = _pixelize_pose(p_back, base_scale, spec["max_w"], CELL_H - 6)
        s_right = _pixelize_pose(p_right, base_scale, spec["max_w"], CELL_H - 6)
        s_left = s_right[:, ::-1].copy()
        s_atk_r = _pixelize_pose(p_atk, base_scale, spec["max_w"] + 4, CELL_H - 4)
        s_atk_l = s_atk_r[:, ::-1].copy()
        s_grd_f = _pixelize_pose(p_grd, base_scale, spec["max_w"], CELL_H - 6)
        s_grd_l = s_grd_f[:, ::-1].copy()

    foot_y = int(spec["foot_y"])
    hover = bool(spec["hover"])
    sdx = float(spec["stride_dx"])

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    row_bases = [
        (0, s_front, s_atk_r, s_grd_f),
        (1, s_back, s_back, s_back),
        (2, s_right, s_atk_r, s_grd_f),
        (3, s_left, s_atk_l, s_grd_l),
    ]
    for r_idx, base_sp, atk_sp, grd_sp in row_bases:
        c0 = _place_in_cell(base_sp, foot_y)
        c1 = _smooth_stance_shift(c0, top_dx=0.0, mid_dy=-0.8, hover=hover)
        c2 = _smooth_stance_shift(c0, top_dx=sdx, mid_dy=-1.5, hover=hover)
        c3 = _smooth_stance_shift(c0, top_dx=0.0, mid_dy=0.0, hover=hover)
        c4 = _smooth_stance_shift(c0, top_dx=-sdx, mid_dy=-1.5, hover=hover)
        c5 = _smooth_stance_shift(c0, top_dx=0.0, mid_dy=0.0, hover=hover)
        if r_idx == 1:
            c6 = _smooth_stance_shift(c0, top_dx=2.6, mid_dy=-1.8, hover=hover)
            c7 = _smooth_stance_shift(c0, top_dx=-1.4, mid_dy=1.4, hover=hover)
        else:
            c6 = _place_in_cell(atk_sp, foot_y)
            c7 = _place_in_cell(grd_sp, foot_y)
        for col_i, cell_img in enumerate([c0, c1, c2, c3, c4, c5, c6, c7]):
            sheet[r_idx * CELL_H : (r_idx + 1) * CELL_H, col_i * CELL_W : (col_i + 1) * CELL_W] = cell_img

    # Strict QA metrics
    semi_a = int(np.sum((sheet[:, :, 3] > 0) & (sheet[:, :, 3] < 255)))
    op = sheet[:, :, 3] == 255
    r_c = sheet[:, :, 0].astype(np.int16)
    g_c = sheet[:, :, 1].astype(np.int16)
    b_c = sheet[:, :, 2].astype(np.int16)
    mag_cnt = int(np.sum(op & ((np.minimum(r_c, b_c) - g_c) > 45) & (r_c > 150) & (b_c > 150)))

    c0_op = sheet[:CELL_H, :CELL_W, 3] == 255
    ys0, _ = np.where(c0_op)
    vis_h = int(ys0.max() - ys0.min() + 1) if len(ys0) else 0

    edge_touch = []
    min_rim_luma = 255.0
    for ri in range(ROWS):
        for ci in range(COLS):
            sub = sheet[ri * CELL_H : (ri + 1) * CELL_H, ci * CELL_W : (ci + 1) * CELL_W]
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
        "key": key,
        "source_mode": source_mode,
        "raw_master": str(raw_path.name) if raw_path is not None else "",
        "size": f"{sheet.shape[1]}x{sheet.shape[0]}",
        "cell_px": f"{CELL_W}x{CELL_H}",
        "cols": COLS,
        "rows": ROWS,
        "visual_h_px": vis_h,
        "foot_y_px": int(ys0.max()) if len(ys0) else 0,
        "semi_alpha": semi_a,
        "magenta": mag_cnt,
        "edge_touch": edge_touch,
        "min_outline_luma": round(min_rim_luma, 2),
        "mipmaps": 0,
    }
    return sheet, metrics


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


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    METRICS_PATH.parent.mkdir(parents=True, exist_ok=True)
    QA_DIR.mkdir(parents=True, exist_ok=True)

    all_metrics: List[Dict] = []
    sheets: List[Tuple[Dict, np.ndarray]] = []
    for spec in SPECS:
        sheet, m = _build_monster_sheet(spec)
        out_p = OUT_DIR / f"{spec['key']}_sheet.png"
        Image.fromarray(sheet, mode="RGBA").save(out_p)
        all_metrics.append(m)
        sheets.append((spec, sheet))
        print(f"[R40 CH1 MONSTER] {spec['key']} -> {out_p.name} | {m}")
        assert m["size"] == "768x384", f"Bad size: {m['size']}"
        assert m["semi_alpha"] == 0, f"Semi-alpha detected: {m['semi_alpha']}"
        assert m["magenta"] == 0, f"Magenta residue: {m['magenta']}"
        assert len(m["edge_touch"]) == 0, f"Edge touch: {m['edge_touch']}"
        assert m["min_outline_luma"] >= 44.5, f"Outline too dark: {m['min_outline_luma']}"

    METRICS_PATH.write_text(json.dumps(all_metrics, ensure_ascii=False, indent=2), encoding="utf-8")

    # Compose 4x nearest-neighbor QA board alongside R38 Aren & Baron
    scale_q = 4
    tile = CELL_W * scale_q
    pad = 16
    header_h = 96
    ref_panel_w = 460
    cols_show = [("正面待机", 0, 0), ("背面", 1, 0), ("右侧行走", 2, 2), ("攻击招式(Col6)", 2, 6), ("受击/防御(Col7)", 0, 7)]
    W = pad + len(cols_show) * (tile + pad) + ref_panel_w + pad
    H = header_h + len(sheets) * (tile + 48) + 32
    board = Image.new("RGBA", (W, H), (28, 44, 62, 255))
    draw = ImageDraw.Draw(board)
    ft = _load_zh_font(32)
    fs = _load_zh_font(20)
    draw.rectangle([0, 0, W, header_h], fill=(16, 36, 56, 255))
    draw.text((22, 16), "《晨风镇物语》R40 第一章 · 东/西境与古磨坊新魔物 96×96 切图验收板（4× 最近邻）", fill=(255, 245, 212), font=ft)
    draw.text((22, 58), "Google Flow 母版 2D 泛洪切分 / 零半透零紫边 / 暖色外轮廓亮度 >= 44.5 / 艾伦 & 巴伦实比例参照", fill=(150, 224, 246), font=fs)

    aren_cell = None
    aren_p = R38_HERO_DIR / "aren_sheet.png"
    if aren_p.exists():
        aren_cell = Image.open(aren_p).convert("RGBA").crop((0, 0, 128, 128)).resize((int(128 * 2.8), int(128 * 2.8)), Image.Resampling.NEAREST)
    baron_cell = None
    baron_p = R38_HERO_DIR / "baron_sheet.png"
    if baron_p.exists():
        baron_cell = Image.open(baron_p).convert("RGBA").crop((0, 0, 128, 128)).resize((int(128 * 2.8), int(128 * 2.8)), Image.Resampling.NEAREST)

    for ri, (spec, sheet) in enumerate(sheets):
        m = all_metrics[ri]
        y0 = header_h + 14 + ri * (tile + 48)
        draw.text(
            (pad, y0),
            f"{spec['name_zh']} [{m['source_mode']}] ({m['visual_h_px']}px, rim_luma={m['min_outline_luma']}, semi={m['semi_alpha']}, mag={m['magenta']})",
            fill=(255, 236, 175),
            font=fs,
        )
        for ci, (lbl_t, r_i, c_i) in enumerate(cols_show):
            x0 = pad + ci * (tile + pad)
            cy0 = y0 + 30
            draw.rectangle([x0, cy0, x0 + tile, cy0 + tile], fill=(214, 200, 172, 255), outline=(92, 136, 170, 255), width=2)
            cell = Image.fromarray(sheet[r_i * CELL_H : (r_i + 1) * CELL_H, c_i * CELL_W : (c_i + 1) * CELL_W], mode="RGBA")
            board.alpha_composite(cell.resize((tile, tile), Image.Resampling.NEAREST), (x0, cy0))
            if ri == 0:
                draw.text((x0 + 8, cy0 + 6), lbl_t, fill=(24, 42, 62), font=fs)
        rx0 = pad + len(cols_show) * (tile + pad)
        cy0 = y0 + 30
        draw.rectangle([rx0, cy0, rx0 + ref_panel_w, cy0 + tile], fill=(196, 186, 164, 255), outline=(228, 194, 112, 255), width=2)
        if aren_cell is not None:
            board.alpha_composite(aren_cell, (rx0 - 40, cy0 + tile - aren_cell.height))
        if baron_cell is not None:
            board.alpha_composite(baron_cell, (rx0 + 160, cy0 + tile - baron_cell.height))
        draw.text((rx0 + 10, cy0 + 6), "比例参照: 艾伦 & 巴伦", fill=(24, 42, 62), font=fs)

    qa_path = QA_DIR / "r40_ch1_monsters_qa.png"
    board.convert("RGB").save(qa_path)
    print("[R40 CH1 MONSTER METRICS]", METRICS_PATH)
    print("[R40 CH1 MONSTER QA]", qa_path)


if __name__ == "__main__":
    main()
