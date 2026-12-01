#!/usr/bin/env python3
"""Build Round 36 Warm HD-2D 8-Column Battle Sprite Sheets (4 Heroes + 4 Overhauled Monsters).

Output directory: `godot_project/assets/round36_battle_cinema/sprites/chars/`
Format: 8 columns x 4 rows (`768x384` RGBA8, 96x96 cells, 0 semi-transparent pixels,
warm sel-out borders `min_luma >= 44.0`, grounded strictly at `y=93`):
  - Cols 0..1: Idle (2 frames)
  - Cols 2..5: Walk / Patrol (4 frames)
  - Col 6:     Active Combat Attack / Cast / Lunge Pose
  - Col 7:     Guard / Parry / Brace / Recoil Pose
  - Rows:      0 = Down (Front), 1 = Up (Back), 2 = Right, 3 = Left (exact mirror of Row 2)

QA Sheet (4x nearest-neighbor): `deliverables/round36/qa/r36_sprites_qa.png`
"""

from __future__ import annotations

import json
import math
import sys
from collections import deque
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
R32_DIR = REPO_ROOT / "godot_project" / "assets" / "round32_seamless_xc2" / "sprites" / "chars"
R34_DIR = REPO_ROOT / "godot_project" / "assets" / "round34_harbor_outskirts" / "sprites" / "chars"
R35_DIR = REPO_ROOT / "godot_project" / "assets" / "round35_xc_systems" / "sprites" / "chars"
OUT_DIR = REPO_ROOT / "godot_project" / "assets" / "round36_battle_cinema" / "sprites" / "chars"
QA_DIR = REPO_ROOT / "deliverables" / "round36" / "qa"
RAW_GEN_DIR = QA_DIR / "gen_raw"
QA_PATH = QA_DIR / "r36_sprites_qa.png"

CELL_W = 96
CELL_H = 96
COLS = 8
ROWS = 4
SRC_COLS = 6


# ---------------------------------------------------------------------------
# Core Pixel Art Utilities & Strict Quality Guards
# ---------------------------------------------------------------------------

def rgba(r: int, g: int, b: int, a: int = 255) -> Tuple[int, int, int, int]:
    return (r, g, b, a)


def get_cell(sheet: np.ndarray, row: int, col: int) -> np.ndarray:
    return sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W].copy()


def set_cell(sheet: np.ndarray, row: int, col: int, cell: np.ndarray) -> None:
    sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = cell


def warm_border_guard(cell: np.ndarray, min_luma: float = 44.5) -> np.ndarray:
    """Ensure outer 1px silhouette pixels avoid harsh pure-black borders (warm sel-out compatibility)."""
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


def add_selout_border(
    cell: np.ndarray,
    outline_col: Tuple[int, int, int, int],
    top_highlight_col: Tuple[int, int, int, int] | None = None,
) -> np.ndarray:
    out = cell.copy()
    opaque = cell[:, :, 3] > 127
    if not np.any(opaque):
        return out
    ys, xs = np.where(opaque)
    for y in range(max(0, int(ys.min()) - 1), min(CELL_H, int(ys.max()) + 2)):
        for x in range(max(0, int(xs.min()) - 1), min(CELL_W, int(xs.max()) + 2)):
            if opaque[y, x]:
                continue
            has_n = (
                (y > 0 and opaque[y - 1, x])
                or (y < CELL_H - 1 and opaque[y + 1, x])
                or (x > 0 and opaque[y, x - 1])
                or (x < CELL_W - 1 and opaque[y, x + 1])
            )
            if has_n:
                if top_highlight_col is not None and y + 1 < CELL_H and opaque[y + 1, x] and (y == 0 or not opaque[y - 1, x]):
                    out[y, x] = top_highlight_col
                else:
                    out[y, x] = outline_col
    return out


def paint_capsule(
    mask: np.ndarray,
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    r0: float,
    r1: float,
) -> None:
    min_x = max(1, int(np.floor(min(x0 - r0, x1 - r1))))
    max_x = min(CELL_W - 2, int(np.ceil(max(x0 + r0, x1 + r1))))
    min_y = max(1, int(np.floor(min(y0 - r0, y1 - r1))))
    max_y = min(CELL_H - 2, int(np.ceil(max(y0 + r0, y1 + r1))))
    vx, vy = x1 - x0, y1 - y0
    len2 = vx * vx + vy * vy
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            t = 0.0 if len2 < 1e-5 else max(0.0, min(1.0, ((x - x0) * vx + (y - y0) * vy) / len2))
            px, py = x0 + t * vx, y0 + t * vy
            rr = r0 + t * (r1 - r0)
            if (x - px) ** 2 + (y - py) ** 2 <= rr * rr:
                mask[y, x] = True


def paint_ellipse(mask: np.ndarray, cx: float, cy: float, rx: float, ry: float) -> None:
    min_x = max(1, int(np.floor(cx - rx)))
    max_x = min(CELL_W - 2, int(np.ceil(cx + rx)))
    min_y = max(1, int(np.floor(cy - ry)))
    max_y = min(CELL_H - 2, int(np.ceil(cy + ry)))
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            if ((x - cx) / max(rx, 0.25)) ** 2 + ((y - cy) / max(ry, 0.25)) ** 2 <= 1.0:
                mask[y, x] = True


def paint_poly(mask: np.ndarray, pts: List[Tuple[float, float]]) -> None:
    n = len(pts)
    if n < 3:
        return
    min_y = max(1, int(math.floor(min(p[1] for p in pts))))
    max_y = min(CELL_H - 2, int(math.ceil(max(p[1] for p in pts))))
    for y in range(min_y, max_y + 1):
        yf = y + 0.2
        xs_hit: List[float] = []
        for i in range(n):
            x0, y0 = pts[i]
            x1, y1 = pts[(i + 1) % n]
            if (y0 <= yf < y1) or (y1 <= yf < y0):
                xs_hit.append(x0 + (yf - y0) * (x1 - x0) / (y1 - y0))
        xs_hit.sort()
        for k in range(0, len(xs_hit) - 1, 2):
            xa = max(1, int(math.ceil(xs_hit[k])))
            xb = min(CELL_W - 2, int(math.floor(xs_hit[k + 1])))
            if xb >= xa:
                mask[y, xa : xb + 1] = True


def apply_mask_rows(
    cell: np.ndarray,
    rows_map: Dict[int, Tuple[int, str]],
    cmap: Dict[str, Tuple[int, int, int, int] | None],
    dx: int = 0,
    dy: int = 0,
) -> None:
    for y_base, (x0, pat) in rows_map.items():
        y = y_base + dy
        if y < 0 or y >= CELL_H:
            continue
        for i, ch in enumerate(pat):
            x = x0 + i + dx
            if x < 0 or x >= CELL_W or ch == ".":
                continue
            if ch == "_":
                cell[y, x] = (0, 0, 0, 0)
            else:
                val = cmap[ch]
                if val is not None:
                    cell[y, x] = val


def draw_pixel_line(
    cell: np.ndarray,
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    col: Tuple[int, int, int, int],
    radius: float = 0.6,
) -> None:
    steps = max(2, int(math.ceil(math.hypot(x1 - x0, y1 - y0) * 2.0)))
    for i in range(steps + 1):
        t = i / float(steps)
        px = x0 + t * (x1 - x0)
        py = y0 + t * (y1 - y0)
        for yy in range(max(0, int(round(py - radius))), min(CELL_H, int(round(py + radius)) + 1)):
            for xx in range(max(0, int(round(px - radius))), min(CELL_W, int(round(px + radius)) + 1)):
                if (xx - px) ** 2 + (yy - py) ** 2 <= radius * radius + 0.15:
                    cell[yy, xx] = col


def composite_layer(dst: np.ndarray, layer: np.ndarray) -> None:
    m = layer[:, :, 3] > 127
    dst[m] = layer[m]


def crouch_upper_body(cell: np.ndarray, split_y: int = 67, drop_px: int = 2, x_shift: int = 0) -> np.ndarray:
    out = np.zeros_like(cell)
    out[split_y:, :] = cell[split_y:, :]
    upper = cell[:split_y, :]
    ys, xs = np.where(upper[:, :, 3] > 127)
    for y, x in zip(ys, xs):
        ny, nx = y + drop_px, x + x_shift
        if 0 <= ny < CELL_H and 0 <= nx < CELL_W:
            out[ny, nx] = upper[y, x]
    return out


def shade_volume_ramp(
    mask: np.ndarray,
    ramp: Tuple[Tuple[int, int, int, int], Tuple[int, int, int, int], Tuple[int, int, int, int], Tuple[int, int, int, int]],
    outline_col: Tuple[int, int, int, int],
    top_outline: Tuple[int, int, int, int] | None = None,
    dither_strength: float = 0.14,
) -> np.ndarray:
    dk, md, lt, hi = ramp
    layer = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    ys, xs = np.where(mask)
    if ys.size == 0:
        return layer
    cy_mid = float(ys.mean())
    cx_mid = float(xs.mean())
    ry_half = max(2.0, float(ys.max() - ys.min()) * 0.5)
    rx_half = max(2.0, float(xs.max() - xs.min()) * 0.5)

    for y, x in zip(ys, xs):
        top_edge = (y <= 1) or (not mask[y - 1, x]) or (y > 2 and not mask[y - 2, x])
        bot_edge = (y >= CELL_H - 2) or (not mask[y + 1, x])
        left_edge = (x <= 1) or (not mask[y, x - 1])
        right_edge = (x >= CELL_W - 2) or (not mask[y, x + 1])

        nx = (x - cx_mid) / rx_half
        ny = (y - cy_mid) / ry_half
        light = -0.52 * nx - 0.72 * ny
        bayer = ((x & 1) * 2 + (y & 1)) * 0.25 - 0.375
        light += bayer * dither_strength

        if top_edge and left_edge:
            c = hi
        elif bot_edge or (right_edge and light < -0.1):
            c = dk
        elif light > 0.42:
            c = hi
        elif light > 0.05:
            c = lt
        elif light < -0.28:
            c = dk
        else:
            c = md
        layer[y, x] = c

    return add_selout_border(layer, outline_col, top_highlight_col=top_outline)


# ---------------------------------------------------------------------------
# 1. 4 HEROES (Cols 0..5 exact copy; Col 6 Attack/Cast; Col 7 Guard/Brace)
# ---------------------------------------------------------------------------

def _build_aren_r36() -> np.ndarray:
    src = np.asarray(Image.open(R34_DIR / "aren_sheet.png").convert("RGBA"), dtype=np.uint8)
    out = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    for r in range(ROWS):
        for c in range(SRC_COLS):
            set_cell(out, r, c, get_cell(src, r, c))

    SW_OL = rgba(54, 62, 74)
    SW_MD = rgba(164, 184, 206)
    SW_HI = rgba(232, 240, 248)
    GLD_DK = rgba(166, 122, 48)
    GLD_HI = rgba(242, 204, 108)
    SK_MD = rgba(246, 180, 126)
    LTH_MD = rgba(154, 84, 48)
    LTH_OL = rgba(96, 52, 34)
    SCF_OL = rgba(42, 86, 98)
    SCF_MD = rgba(70, 146, 154)
    SCF_HI = rgba(132, 212, 212)

    def paint_sword_line(cell: np.ndarray, hx: float, hy: float, tx: float, ty: float, width: float = 1.6) -> None:
        draw_pixel_line(cell, hx, hy, tx, ty, SW_OL, radius=width + 0.5)
        draw_pixel_line(cell, hx, hy, tx, ty, SW_MD, radius=width - 0.15)
        dx_p = -(ty - hy)
        dy_p = (tx - hx)
        ln = max(1e-4, math.hypot(dx_p, dy_p))
        ux, uy = dx_p / ln * 0.65, dy_p / ln * 0.65
        draw_pixel_line(cell, hx + ux, hy + uy, tx + ux, ty + uy, SW_HI, radius=0.65)
        px, py = -dy_p / ln, dx_p / ln
        draw_pixel_line(cell, hx - uy * 3.8, hy + ux * 3.8, hx + uy * 3.8, hy - ux * 3.8, GLD_DK, radius=1.0)
        draw_pixel_line(cell, hx - uy * 2.8, hy + ux * 2.8, hx + uy * 2.8, hy - ux * 2.8, GLD_HI, radius=0.6)
        draw_pixel_line(cell, hx - px * 3.5, hy - py * 3.5, hx, hy, LTH_MD, radius=0.9)
        cell[int(round(hy - py * 3.8)), int(round(hx - px * 3.8))] = GLD_HI

    def paint_flutter_scarf(cell: np.ndarray, pts: List[Tuple[float, float]]) -> None:
        m = np.zeros((CELL_H, CELL_W), dtype=bool)
        for i in range(len(pts) - 1):
            paint_capsule(m, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 2.2 - i * 0.4, 1.8 - i * 0.4)
        composite_layer(cell, shade_volume_ramp(m, (SCF_OL, SCF_MD, SCF_MD, SCF_HI), SCF_OL))

    # Row 0 Col 6: Front Wind-Blade Slash (clean silhouette, NO disconnected cyan arc!)
    r0c6 = get_cell(src, 0, 2).copy()
    r0c6[58:79, 57:67] = (0, 0, 0, 0)
    r0c6[49:66, 29:36] = (0, 0, 0, 0)
    del paint_flutter_scarf
    arm_m = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_m, 36.0, 48.0, 25.0, 56.0, 2.7, 2.1)
    composite_layer(r0c6, shade_volume_ramp(arm_m, (LTH_OL, LTH_MD, SK_MD, SK_MD), LTH_OL))
    paint_sword_line(r0c6, 24.0, 56.0, 11.0, 35.0, width=1.6)
    set_cell(out, 0, 6, warm_border_guard(r0c6))

    # Row 0 Col 7: Front Cross-Guard Parry Stance (clean shoulders & cross-guard)
    r0c7 = crouch_upper_body(get_cell(src, 0, 0), split_y=68, drop_px=2)
    r0c7[56:78, 57:67] = (0, 0, 0, 0)
    r0c7[49:68, 29:37] = (0, 0, 0, 0)
    r0c7[49:68, 59:67] = (0, 0, 0, 0)
    arm_p = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_p, 37.0, 50.0, 42.0, 58.0, 2.7, 2.2)
    paint_capsule(arm_p, 58.0, 50.0, 52.0, 56.0, 2.6, 2.1)
    composite_layer(r0c7, shade_volume_ramp(arm_p, (LTH_OL, LTH_MD, SK_MD, SK_MD), LTH_OL))
    paint_sword_line(r0c7, 41.0, 58.0, 59.0, 37.0, width=1.5)
    set_cell(out, 0, 7, warm_border_guard(r0c7))

    # Row 1 Col 6: Back Slash
    r1c6 = get_cell(src, 1, 2).copy()
    r1c6[58:78, 29:39] = (0, 0, 0, 0)
    r1c6[48:66, 58:66] = (0, 0, 0, 0)
    arm_b = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_b, 58.0, 47.0, 68.0, 43.0, 2.8, 2.2)
    composite_layer(r1c6, shade_volume_ramp(arm_b, (LTH_OL, LTH_MD, SK_MD, SK_MD), LTH_OL))
    paint_sword_line(r1c6, 68.0, 43.0, 82.0, 25.0, width=1.6)
    set_cell(out, 1, 6, warm_border_guard(r1c6))

    # Row 1 Col 7: Back Guard
    r1c7 = crouch_upper_body(get_cell(src, 1, 0), split_y=68, drop_px=2)
    r1c7[56:78, 29:39] = (0, 0, 0, 0)
    paint_sword_line(r1c7, 56.0, 54.0, 72.0, 36.0, width=1.5)
    set_cell(out, 1, 7, warm_border_guard(r1c7))

    # Row 2 Col 6: Right (+x) Lunge Slash
    r2c6 = get_cell(src, 2, 2).copy()
    r2c6[63:77, 29:39] = (0, 0, 0, 0)
    arm_r = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_r, 50.0, 47.0, 63.0, 49.0, 2.8, 2.2)
    composite_layer(r2c6, shade_volume_ramp(arm_r, (LTH_OL, LTH_MD, SK_MD, SK_MD), LTH_OL))
    paint_sword_line(r2c6, 63.0, 49.0, 86.0, 36.0, width=1.65)
    set_cell(out, 2, 6, warm_border_guard(r2c6))

    # Row 2 Col 7: Right (+x) Parry Brace
    r2c7 = crouch_upper_body(get_cell(src, 2, 0), split_y=68, drop_px=2)
    r2c7[63:77, 29:39] = (0, 0, 0, 0)
    arm_rg = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_rg, 49.0, 49.0, 58.0, 53.0, 2.7, 2.2)
    composite_layer(r2c7, shade_volume_ramp(arm_rg, (LTH_OL, LTH_MD, SK_MD, SK_MD), LTH_OL))
    paint_sword_line(r2c7, 58.0, 54.0, 66.0, 30.0, width=1.55)
    set_cell(out, 2, 7, warm_border_guard(r2c7))

    for c in (6, 7):
        set_cell(out, 3, c, get_cell(out, 2, c)[:, ::-1].copy())
    return out


def _build_baron_r36() -> np.ndarray:
    src = np.asarray(Image.open(R35_DIR / "baron_sheet.png").convert("RGBA"), dtype=np.uint8)
    out = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    for r in range(ROWS):
        for c in range(SRC_COLS):
            set_cell(out, r, c, get_cell(src, r, c))

    STL_OL = rgba(64, 72, 82)
    STL_DK = rgba(96, 108, 122)
    STL_MD = rgba(146, 162, 178)
    STL_HI = rgba(214, 224, 236)
    GLD_OL = rgba(98, 72, 34)
    GLD_MD = rgba(198, 152, 64)
    GLD_HI = rgba(244, 210, 114)
    OLV_MD = rgba(112, 134, 72)
    OLV_DK = rgba(78, 94, 54)
    LTH_OL = rgba(74, 48, 34)
    LTH_MD = rgba(138, 88, 52)
    CRM_MD = rgba(222, 210, 184)
    CRM_SH = rgba(182, 166, 142)

    def draw_kite_shield_patch(cell: np.ndarray, sx: int, sy: int) -> None:
        cmap = {
            ".": None, "q": GLD_OL, "G": GLD_MD, "Y": GLD_HI,
            "k": STL_OL, "s": STL_DK, "A": STL_MD, "a": STL_HI,
            "d": OLV_DK, "m": OLV_MD,
        }
        rows = {
            sy + 0: (sx, "..qGGGGGGGGGGGGGq.."),
            sy + 1: (sx, ".qGYYYYYYYYYYYYYGq."),
            sy + 2: (sx, "qGYaaAAAAAAAAAAAYGq"),
            sy + 3: (sx, "GYaaAAmmmmmmmmmAAqY"),
            sy + 4: (sx, "GYaAAmmmmmmmmmmAAqG"),
            sy + 5: (sx, "GYAAmmddYYYYddmmAqG"),
            sy + 6: (sx, "GYAAmmdYYYYYYdmmAqG"),
            sy + 7: (sx, "GYAAmmYYGGGGYYmmAqG"),
            sy + 8: (sx, "GYAAmmYYYYYYYYmmAqG"),
            sy + 9: (sx, ".GYAmmYYqGYGqYYmAq."),
            sy + 10: (sx, ".GYAmmddqGGqdddmAq."),
            sy + 11: (sx, "..GYAmddddddddmAq.."),
            sy + 12: (sx, "..GYAAmddddddmAAq.."),
            sy + 13: (sx, "...GYAAmddddmAAq..."),
            sy + 14: (sx, "...GYAAAmddmAAAq..."),
            sy + 15: (sx, "....GYAAmmmmAAAq..."),
            sy + 16: (sx, "....GYAAmddmAAq...."),
            sy + 17: (sx, ".....GYAAmmAAq....."),
            sy + 18: (sx, ".....GYAAmmAq......"),
            sy + 19: (sx, "......GYAAAq......."),
            sy + 20: (sx, ".......GYGq........"),
            sy + 21: (sx, "........Gq........."),
        }
        apply_mask_rows(cell, rows, cmap)

    def draw_hammer_swing(cell: np.ndarray, hx: float, hy: float, tx: float, ty: float) -> None:
        draw_pixel_line(cell, hx, hy, tx, ty, LTH_OL, radius=1.7)
        draw_pixel_line(cell, hx, hy, tx, ty, LTH_MD, radius=0.9)
        dx, dy = tx - hx, ty - hy
        ln = max(1e-4, math.hypot(dx, dy))
        ux, uy = dx / ln, dy / ln
        px, py = -uy, ux
        pts = [
            (tx - px * 6.0 - ux * 3.5, ty - py * 6.0 - uy * 3.5),
            (tx + px * 6.0 - ux * 3.5, ty + py * 6.0 - uy * 3.5),
            (tx + px * 6.5 + ux * 3.5, ty + py * 6.5 + uy * 3.5),
            (tx - px * 6.5 + ux * 3.5, ty - py * 6.5 + uy * 3.5),
        ]
        hm = np.zeros((CELL_H, CELL_W), dtype=bool)
        paint_poly(hm, pts)
        composite_layer(cell, shade_volume_ramp(hm, (STL_OL, STL_DK, STL_MD, STL_HI), STL_OL))
        draw_pixel_line(cell, tx - ux * 3.0, ty - uy * 3.0, tx + ux * 3.0, ty + uy * 3.0, GLD_HI, radius=1.1)

    # Row 0 Col 6: Front Heavy Overhead Warhammer Strike
    r0c6 = get_cell(src, 0, 2).copy()
    r0c6[26:67, 17:30] = (0, 0, 0, 0)
    arm_m = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_m, 33.0, 44.0, 26.0, 32.0, 3.2, 2.5)
    composite_layer(r0c6, shade_volume_ramp(arm_m, (STL_OL, OLV_DK, OLV_MD, STL_HI), STL_OL))
    draw_hammer_swing(r0c6, 26.0, 34.0, 19.0, 15.0)
    set_cell(out, 0, 6, warm_border_guard(r0c6))

    # Row 0 Col 7: Front Kite-Shield Fortress Guard (NO hole carved out of torso/cape!)
    r0c7 = crouch_upper_body(get_cell(src, 0, 0), split_y=67, drop_px=3)
    # Only erase protruding shield beyond right shoulder (x >= 63) so cape/arm stays solid
    r0c7[45:72, 63:76] = (0, 0, 0, 0)
    draw_kite_shield_patch(r0c7, sx=40, sy=40)
    set_cell(out, 0, 7, warm_border_guard(r0c7))

    # Row 1 Col 6: Back Overhead Warhammer Strike
    r1c6 = get_cell(src, 1, 2).copy()
    r1c6[26:67, 63:77] = (0, 0, 0, 0)
    arm_b = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_b, 62.0, 44.0, 69.0, 32.0, 3.2, 2.5)
    composite_layer(r1c6, shade_volume_ramp(arm_b, (STL_OL, OLV_DK, OLV_MD, STL_HI), STL_OL))
    draw_hammer_swing(r1c6, 69.0, 34.0, 76.0, 15.0)
    set_cell(out, 1, 6, warm_border_guard(r1c6))

    # Row 1 Col 7: Back Fortress Guard (hunkered + shield raised slightly wider)
    r1c7 = crouch_upper_body(get_cell(src, 1, 0), split_y=67, drop_px=3)
    set_cell(out, 1, 7, warm_border_guard(r1c7))

    # Row 2 Col 6: Right (+x) Forward Warhammer Swing — keep torso 100% solid!
    r2c6 = get_cell(src, 2, 2).copy()
    # Only clear protruding side hammerhead above y=42 & x>55 (NOT torso!)
    r2c6[34:46, 56:68] = (0, 0, 0, 0)
    # Paint solid olive/steel chestplate reinforcement over old diagonal shaft so torso is 100% clean
    chest_fill = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_poly(chest_fill, [(39, 39), (53, 39), (54, 54), (39, 54)])
    composite_layer(r2c6, shade_volume_ramp(chest_fill, (STL_OL, OLV_DK, OLV_MD, STL_HI), STL_OL))
    arm_r = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_r, 45.0, 44.0, 58.0, 42.0, 3.3, 2.6)
    composite_layer(r2c6, shade_volume_ramp(arm_r, (STL_OL, OLV_DK, OLV_MD, STL_HI), STL_OL))
    draw_hammer_swing(r2c6, 56.0, 45.0, 77.0, 26.0)
    set_cell(out, 2, 6, warm_border_guard(r2c6))

    # Row 2 Col 7: Right (+x) Hunkered Kite-Shield Fortress Guard (solid torso + forward shield!)
    r2c7 = crouch_upper_body(get_cell(src, 2, 0), split_y=67, drop_px=3)
    chest_f2 = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_poly(chest_f2, [(39, 41), (53, 41), (54, 57), (39, 57)])
    composite_layer(r2c7, shade_volume_ramp(chest_f2, (STL_OL, OLV_DK, OLV_MD, STL_HI), STL_OL))
    draw_kite_shield_patch(r2c7, sx=52, sy=41)
    # Billow cream cape edge cleanly
    del CRM_MD, CRM_SH
    set_cell(out, 2, 7, warm_border_guard(r2c7))

    for c in (6, 7):
        set_cell(out, 3, c, get_cell(out, 2, c)[:, ::-1].copy())
    return out


def _build_lina_r36() -> np.ndarray:
    src = np.asarray(Image.open(R32_DIR / "lina_sheet.png").convert("RGBA"), dtype=np.uint8)
    out = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    for r in range(ROWS):
        for c in range(SRC_COLS):
            set_cell(out, r, c, get_cell(src, r, c))

    WD_OL = rgba(86, 56, 38)
    WD_MD = rgba(176, 122, 74)
    GEM_CY = rgba(96, 242, 224)
    GEM_HI = rgba(232, 255, 248)
    GEM_GL = rgba(255, 232, 128)
    SK_MD = rgba(255, 204, 154)
    SK_OL = rgba(154, 92, 62)
    CL_MD = rgba(210, 212, 171)

    def draw_raised_staff(cell: np.ndarray, bx: float, by: float, tx: float, ty: float, glow: bool = True) -> None:
        draw_pixel_line(cell, bx, by, tx, ty, WD_OL, radius=1.5)
        draw_pixel_line(cell, bx, by, tx, ty, WD_MD, radius=0.85)
        om = np.zeros((CELL_H, CELL_W), dtype=bool)
        paint_ellipse(om, tx, ty, 4.0, 4.0)
        ol = shade_volume_ramp(om, (WD_OL, rgba(46, 156, 146), GEM_CY, GEM_HI), rgba(42, 106, 98))
        composite_layer(cell, ol)
        if glow:
            for dx_s, dy_s in [(-5, 0), (5, 0), (0, -5), (0, 5), (-4, -4), (4, -4), (4, 4)]:
                sx, sy = int(round(tx + dx_s)), int(round(ty + dy_s))
                if 0 <= sx < CELL_W and 0 <= sy < CELL_H:
                    cell[sy, sx] = GEM_GL if (dx_s * dy_s == 0) else GEM_HI

    def clean_old_staff(cell: np.ndarray, row_idx: int) -> None:
        # Remove 100% of R32 resting staff shaft AND green orb (starting at y=23!) without clipping hair/cheek
        if row_idx == 0:
            cell[23:48, 22:34] = (0, 0, 0, 0)
            cell[48:94, 22:33] = (0, 0, 0, 0)
            # Smooth any stray dark hair-part notch on front crown top (y=17..18)
            for hx, hy, hcol in [(43, 17, rgba(164, 114, 67)), (44, 17, rgba(169, 118, 69)), (53, 17, rgba(169, 118, 69)), (54, 17, rgba(164, 114, 67))]:
                if cell[hy, hx, 3] > 127:
                    cell[hy, hx] = hcol
        elif row_idx == 1:
            cell[23:48, 60:74] = (0, 0, 0, 0)
            cell[48:94, 62:74] = (0, 0, 0, 0)
            # Smooth dark crown notch pixels on back blonde crown (y=16..18) visible in close-up
            for hx, hy, hcol in [
                (40, 17, rgba(174, 121, 61)), (41, 17, rgba(193, 134, 65)), (41, 18, rgba(212, 148, 70)),
                (52, 18, rgba(212, 148, 70)), (53, 17, rgba(174, 121, 61)),
            ]:
                if cell[hy, hx, 3] > 127:
                    cell[hy, hx] = hcol
        elif row_idx == 2:
            # Clear green orb (x=57..68, y=23..36) cleanly to the right of back hair (x<=56) + shaft below
            cell[23:36, 57:68] = (0, 0, 0, 0)
            cell[36:94, 58:68] = (0, 0, 0, 0)
            # Also remove stray floating green gem pixels at (56,26..31) if strictly greenish
            for yy_g in range(25, 34):
                for xx_g in range(55, 58):
                    px_g = cell[yy_g, xx_g]
                    if px_g[3] > 127 and int(px_g[1]) >= int(px_g[0]) - 6:
                        cell[yy_g, xx_g] = (0, 0, 0, 0)

    # Row 0 Col 6: Front Raised Glowing Ether Staff Cast (keep hair & cloak edges intact!)
    r0c6 = get_cell(src, 0, 0).copy()
    clean_old_staff(r0c6, 0)
    # Clean leftover lower hanging left arm on viewer-right (x=62..69, y=54..63)
    r0c6[52:64, 62:70] = (0, 0, 0, 0)
    arm_l = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_l, 36.0, 48.0, 26.0, 38.0, 2.5, 1.9)
    paint_capsule(arm_l, 58.0, 48.0, 67.0, 41.0, 2.4, 1.8)
    composite_layer(r0c6, shade_volume_ramp(arm_l, (SK_OL, CL_MD, SK_MD, SK_MD), SK_OL))
    draw_raised_staff(r0c6, 23.0, 74.0, 25.0, 15.0, glow=True)
    set_cell(out, 0, 6, warm_border_guard(r0c6))

    # Row 0 Col 7: Front Protective Ward Prayer Stance (BOTH hands firmly grip cross-braced diagonal staff!)
    r0c7 = crouch_upper_body(get_cell(src, 0, 0), split_y=70, drop_px=2)
    clean_old_staff(r0c7, 0)
    r0c7[50:66, 61:69] = (0, 0, 0, 0)
    # Draw staff diagonally held across body from (33, 91) up to (48, 25)
    draw_raised_staff(r0c7, 33.0, 91.0, 48.0, 25.0, glow=True)
    # Right arm & hand firmly gripping at (40, 56); left arm & hand crossing to firmly grip at (43, 47)
    arm_g = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_g, 36.0, 50.0, 40.0, 57.0, 2.4, 1.9)
    paint_capsule(arm_g, 58.0, 50.0, 44.0, 48.0, 2.4, 1.9)
    composite_layer(r0c7, shade_volume_ramp(arm_g, (SK_OL, CL_MD, SK_MD, SK_MD), SK_OL))
    # Explicit hand wrap pixels around staff shaft
    for hx, hy in [(40, 57), (41, 56), (44, 48), (43, 49)]:
        r0c7[hy, hx] = SK_MD
        r0c7[hy, hx - 1] = SK_OL
    set_cell(out, 0, 7, warm_border_guard(r0c7))

    # Row 1 Col 6: Back Staff Cast
    r1c6 = get_cell(src, 1, 0).copy()
    clean_old_staff(r1c6, 1)
    arm_lb = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_lb, 58.0, 48.0, 69.0, 38.0, 2.5, 1.9)
    composite_layer(r1c6, shade_volume_ramp(arm_lb, (SK_OL, CL_MD, SK_MD, SK_MD), SK_OL))
    draw_raised_staff(r1c6, 71.0, 74.0, 69.0, 15.0, glow=True)
    set_cell(out, 1, 6, warm_border_guard(r1c6))

    # Row 1 Col 7: Back Ward Stance
    r1c7 = crouch_upper_body(get_cell(src, 1, 0), split_y=70, drop_px=2)
    clean_old_staff(r1c7, 1)
    draw_raised_staff(r1c7, 59.0, 91.0, 59.0, 27.0, glow=True)
    set_cell(out, 1, 7, warm_border_guard(r1c7))

    # Row 2 Col 6: Right (+x) Forward Staff Cast
    r2c6 = get_cell(src, 2, 0).copy()
    clean_old_staff(r2c6, 2)
    arm_lr = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_lr, 49.0, 49.0, 60.0, 43.0, 2.5, 1.9)
    composite_layer(r2c6, shade_volume_ramp(arm_lr, (SK_OL, CL_MD, SK_MD, SK_MD), SK_OL))
    draw_raised_staff(r2c6, 55.0, 74.0, 70.0, 16.0, glow=True)
    set_cell(out, 2, 6, warm_border_guard(r2c6))

    # Row 2 Col 7: Right (+x) Ward Prayer Brace (staff slanted forward-shielding + glowing orb!)
    r2c7 = crouch_upper_body(get_cell(src, 2, 0), split_y=70, drop_px=2)
    clean_old_staff(r2c7, 2)
    arm_rg = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_rg, 49.0, 51.0, 57.0, 53.0, 2.5, 1.9)
    composite_layer(r2c7, shade_volume_ramp(arm_rg, (SK_OL, CL_MD, SK_MD, SK_MD), SK_OL))
    draw_raised_staff(r2c7, 55.0, 91.0, 60.0, 28.0, glow=True)
    set_cell(out, 2, 7, warm_border_guard(r2c7))

    for c in (6, 7):
        set_cell(out, 3, c, get_cell(out, 2, c)[:, ::-1].copy())
    return out


def _build_mia_r36() -> np.ndarray:
    src = np.asarray(Image.open(R32_DIR / "mia_sheet.png").convert("RGBA"), dtype=np.uint8)
    out = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    for r in range(ROWS):
        for c in range(SRC_COLS):
            set_cell(out, r, c, get_cell(src, r, c))

    BOW_OL = rgba(86, 48, 30)
    BOW_DK = rgba(132, 78, 42)
    BOW_MD = rgba(176, 110, 56)
    BOW_HI = rgba(224, 158, 92)
    STR_COL = rgba(242, 232, 206)
    ARW_GL = rgba(132, 250, 184)
    ARW_TP = rgba(255, 240, 140)
    DR_OL = rgba(48, 87, 138)
    DR_MD = rgba(79, 140, 195)
    DR_HI = rgba(130, 195, 230)
    APR_MD = rgba(235, 201, 162)
    APR_HI = rgba(255, 246, 217)
    SK_MD = rgba(255, 195, 150)
    SK_OL = rgba(146, 86, 58)

    def paint_curved_bow_and_arrow(
        cell: np.ndarray,
        bx: float,
        by: float,
        aim_dx: float,
        aim_dy: float,
        bow_len: float = 17.0,
    ) -> None:
        ln = max(1e-4, math.hypot(aim_dx, aim_dy))
        ux, uy = aim_dx / ln, aim_dy / ln
        px, py = -uy, ux
        bow_pts: List[Tuple[float, float]] = []
        for s in range(-6, 7):
            t = s / 6.0
            curve = (t * t) * 5.2
            bow_pts.append((bx + px * (t * bow_len) - ux * curve, by + py * (t * bow_len) - uy * curve))
        bm = np.zeros((CELL_H, CELL_W), dtype=bool)
        for i in range(len(bow_pts) - 1):
            paint_capsule(bm, bow_pts[i][0], bow_pts[i][1], bow_pts[i + 1][0], bow_pts[i + 1][1], 1.5, 1.5)
        composite_layer(cell, shade_volume_ramp(bm, (BOW_OL, BOW_DK, BOW_MD, BOW_HI), BOW_OL))

        top_tip, bot_tip = bow_pts[0], bow_pts[-1]
        nock = (bx - ux * 11.0, by - uy * 11.0)
        draw_pixel_line(cell, top_tip[0], top_tip[1], nock[0], nock[1], STR_COL, radius=0.45)
        draw_pixel_line(cell, bot_tip[0], bot_tip[1], nock[0], nock[1], STR_COL, radius=0.45)

        tip = (bx + ux * 13.5, by + uy * 13.5)
        draw_pixel_line(cell, nock[0], nock[1], tip[0], tip[1], BOW_HI, radius=0.7)
        draw_pixel_line(cell, tip[0] - ux * 4.5, tip[1] - uy * 4.5, tip[0], tip[1], ARW_GL, radius=1.0)
        cell[int(round(tip[1])), int(round(tip[0]))] = ARW_TP
        draw_pixel_line(cell, nock[0], nock[1], nock[0] - ux * 2.5 + px * 2.0, nock[1] - uy * 2.5 + py * 2.0, ARW_GL, radius=0.6)
        draw_pixel_line(cell, nock[0], nock[1], nock[0] - ux * 2.5 - px * 2.0, nock[1] - uy * 2.5 - py * 2.0, ARW_GL, radius=0.6)

    def paint_dress_patch(cell: np.ndarray, x0: int, y0: int, x1: int, y1: int) -> None:
        m = np.zeros((CELL_H, CELL_W), dtype=bool)
        paint_poly(m, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)])
        composite_layer(cell, shade_volume_ramp(m, (DR_OL, DR_MD, DR_MD, DR_HI), DR_OL))

    # Row 0 Col 6: Front Drawn Oak Wind-Bow Shot (completely remove hanging bread basket x=53..68, y=50..67!)
    r0c6 = get_cell(src, 0, 2).copy()
    r0c6[50:68, 56:70] = (0, 0, 0, 0)
    paint_dress_patch(r0c6, 54, 52, 58, 66)
    arm_m0 = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_m0, 38.0, 48.0, 28.0, 52.0, 2.3, 1.8)
    paint_capsule(arm_m0, 54.0, 48.0, 44.0, 51.0, 2.3, 1.8)
    composite_layer(r0c6, shade_volume_ramp(arm_m0, (SK_OL, DR_MD, SK_MD, SK_MD), SK_OL))
    paint_curved_bow_and_arrow(r0c6, 26.0, 52.0, -0.95, 0.22, bow_len=15.0)
    set_cell(out, 0, 6, warm_border_guard(r0c6))

    # Row 0 Col 7: Front Agile Crouch Dodge/Brace (completely clean basket + bow held defensively!)
    r0c7 = crouch_upper_body(get_cell(src, 0, 0), split_y=70, drop_px=3, x_shift=1)
    r0c7[52:70, 57:70] = (0, 0, 0, 0)
    paint_dress_patch(r0c7, 54, 54, 59, 68)
    draw_pixel_line(r0c7, 36.0, 60.0, 59.0, 48.0, BOW_OL, radius=1.5)
    draw_pixel_line(r0c7, 36.0, 60.0, 59.0, 48.0, BOW_HI, radius=0.7)
    set_cell(out, 0, 7, warm_border_guard(r0c7))

    # Row 1 Col 6: Back Bow Shot (completely clean basket on viewer-left!)
    r1c6 = get_cell(src, 1, 2).copy()
    r1c6[50:68, 25:38] = (0, 0, 0, 0)
    paint_dress_patch(r1c6, 37, 52, 42, 66)
    arm_m1 = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_m1, 56.0, 48.0, 68.0, 46.0, 2.3, 1.8)
    composite_layer(r1c6, shade_volume_ramp(arm_m1, (SK_OL, DR_MD, SK_MD, SK_MD), SK_OL))
    paint_curved_bow_and_arrow(r1c6, 68.0, 46.0, 0.94, -0.25, bow_len=15.0)
    set_cell(out, 1, 6, warm_border_guard(r1c6))

    # Row 1 Col 7: Back Crouch Dodge/Brace
    r1c7 = crouch_upper_body(get_cell(src, 1, 0), split_y=70, drop_px=3, x_shift=-1)
    r1c7[52:70, 25:38] = (0, 0, 0, 0)
    paint_dress_patch(r1c7, 36, 54, 41, 68)
    draw_pixel_line(r1c7, 36.0, 48.0, 59.0, 60.0, BOW_OL, radius=1.5)
    draw_pixel_line(r1c7, 36.0, 48.0, 59.0, 60.0, BOW_HI, radius=0.7)
    set_cell(out, 1, 7, warm_border_guard(r1c7))

    # Row 2 Col 6: Right (+x) Drawn Oak Wind-Bow (C2 boots y>=77 + C0 dress/torso with clean apron, ZERO basket!)
    r2c6 = get_cell(src, 2, 0).copy()
    r2c6[77:, :] = get_cell(src, 2, 2)[77:, :]
    paint_dress_patch(r2c6, 40, 52, 53, 70)
    ap_m = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_poly(ap_m, [(49, 52), (56, 53), (57, 70), (48, 70)])
    composite_layer(r2c6, shade_volume_ramp(ap_m, (DR_OL, APR_MD, APR_HI, APR_HI), BOW_OL))
    arm_m2 = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(arm_m2, 47.0, 47.0, 63.0, 48.0, 2.4, 1.9)
    composite_layer(r2c6, shade_volume_ramp(arm_m2, (SK_OL, DR_MD, SK_MD, SK_MD), SK_OL))
    paint_curved_bow_and_arrow(r2c6, 65.0, 48.0, 1.0, -0.05, bow_len=17.0)
    set_cell(out, 2, 6, warm_border_guard(r2c6))

    # Row 2 Col 7: Right (+x) Agile Dodge/Brace Crouch (clean dress + slung bow!)
    r2c7 = crouch_upper_body(get_cell(src, 2, 0), split_y=70, drop_px=3, x_shift=-1)
    paint_dress_patch(r2c7, 42, 54, 54, 69)
    draw_pixel_line(r2c7, 43.0, 50.0, 57.0, 61.0, BOW_OL, radius=1.5)
    draw_pixel_line(r2c7, 43.0, 50.0, 57.0, 61.0, BOW_HI, radius=0.7)
    set_cell(out, 2, 7, warm_border_guard(r2c7))

    for c in (6, 7):
        set_cell(out, 3, c, get_cell(out, 2, c)[:, ::-1].copy())
    return out


# ---------------------------------------------------------------------------
# 2. WARM HD-2D GEN_RAW MONSTER INGESTION & 8x4 COMBAT SHEET COMPOSITOR
# ---------------------------------------------------------------------------

def _extract_magenta_poses(
    img_path: Path,
    top_half_only: bool = False,
    clear_bridge_slices: List[Tuple[slice, slice]] | None = None,
    bridge_assign: List[Tuple[slice, slice, int]] | None = None,
    min_area: int = 4000,
) -> List[np.ndarray]:
    """Chroma-key #FF00FF backdrop + enclosed gaps, despill magenta fringe, return 4 pose crops L->R."""
    arr = np.asarray(Image.open(img_path).convert("RGB"), dtype=np.uint8)
    if top_half_only:
        arr = arr[: arr.shape[0] // 2].copy()

    h, w, _ = arr.shape
    r = arr[:, :, 0].astype(np.int16)
    g = arr[:, :, 1].astype(np.int16)
    b = arr[:, :, 2].astype(np.int16)

    mag_ex = np.minimum(r, b) - g
    strong_mag = (r > 150) & (b > 140) & (mag_ex > 40)
    soft_mag = (mag_ex > 26) & ((r + b) > 195)
    bg = strong_mag | soft_mag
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

    fg_label = fg.copy()
    if clear_bridge_slices:
        for sy, sx in clear_bridge_slices:
            fg_label[sy, sx] = False

    lbl = np.zeros((h, w), dtype=np.int32)
    cid = 0
    comps: List[Tuple[int, int, int, int, int, int]] = []
    for yy in range(h):
        xs_row = np.flatnonzero(fg_label[yy])
        for xx in xs_row:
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
                sub_fg = fg_label[y_lo:y_hi, x_lo:x_hi]
                sub_lb = lbl[y_lo:y_hi, x_lo:x_hi]
                ny_offs, nx_offs = np.where(sub_fg & (sub_lb == 0))
                for dy, dx in zip(ny_offs.tolist(), nx_offs.tolist()):
                    ny, nx = y_lo + dy, x_lo + dx
                    lbl[ny, nx] = cid
                    q.append((ny, nx))
            if cnt >= min_area:
                comps.append((cid, cnt, x0, x1, y0, y1))

    comps.sort(key=lambda t: t[2])
    assert len(comps) == 4, f"{img_path.name} expected 4 pose components, got {len(comps)}: {comps}"

    if bridge_assign:
        for sy, sx, target_pose_idx in bridge_assign:
            tcid = comps[target_pose_idx][0]
            mask_ok = fg[sy, sx]
            lbl[sy, sx][mask_ok] = tcid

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


def _tilt_ruin_knight_attack_sword(pose2: np.ndarray) -> np.ndarray:
    """Tilt & compact Pose 2 raised greatsword blade cleanly so full blade fits y=2..93 at 0.153x scale."""
    h, w, _ = pose2.shape
    pad_top, pad_right = 80, 120
    work = np.zeros((h + pad_top, w + pad_right, 4), dtype=np.uint8)
    work[pad_top:, :w] = pose2

    yy, xx = np.mgrid[0 : work.shape[0], 0 : work.shape[1]].astype(np.float32)
    px, py = 152.0, float(pad_top + 206)
    sword_zone = (work[:, :, 3] > 127) & (xx >= 152.0) & (yy < (py + 6.0 - 0.21 * np.maximum(0.0, xx - 170.0)))

    body = work.copy()
    body[sword_zone] = (0, 0, 0, 0)

    ang = math.radians(25.5)
    ca, sa = math.cos(ang), math.sin(ang)
    sx, sy = 0.77, 0.88

    sy_idx, sx_idx = np.where(sword_zone)
    dx = sx_idx.astype(np.float32) - px
    dy = sy_idx.astype(np.float32) - py
    fx = px + (dx * sx) * ca - (dy * sy) * sa
    fy = py + (dx * sx) * sa + (dy * sy) * ca
    ty_min = max(0, int(np.floor(fy.min())) - 2)
    ty_max = min(work.shape[0] - 1, int(np.ceil(fy.max())) + 2)
    tx_min = max(0, int(np.floor(fx.min())) - 2)
    tx_max = min(work.shape[1] - 1, int(np.ceil(fx.max())) + 2)

    gy, gx = np.mgrid[ty_min : ty_max + 1, tx_min : tx_max + 1].astype(np.float32)
    odx, ody = gx - px, gy - py
    udx = (odx * ca + ody * sa) / sx
    udy = (-odx * sa + ody * ca) / sy
    ix = np.rint(px + udx).astype(np.int32)
    iy = np.rint(py + udy).astype(np.int32)

    valid = (ix >= 0) & (ix < work.shape[1]) & (iy >= 0) & (iy < work.shape[0])
    ix_c = np.clip(ix, 0, work.shape[1] - 1)
    iy_c = np.clip(iy, 0, work.shape[0] - 1)
    hit = valid & sword_zone[iy_c, ix_c]

    sword_dst = np.zeros_like(work)
    sword_dst[ty_min : ty_max + 1, tx_min : tx_max + 1][hit] = work[iy_c[hit], ix_c[hit]]

    out = body.copy()
    sm = sword_dst[:, :, 3] > 127
    out[sm] = sword_dst[sm]
    ys, xs = np.where(out[:, :, 3] > 127)
    return out[int(ys.min()) : int(ys.max()) + 1, int(xs.min()) : int(xs.max()) + 1].copy()


def _downsample_pose_to_cell(
    pose_rgba: np.ndarray,
    scale: float,
    outline_col: Tuple[int, int, int, int],
    patch_luma_thresh: float = 88.0,
    x_offset: int = 0,
    y_bot: int = 93,
) -> np.ndarray:
    """Resample gen_raw pose with crisp BOX filter, binary alpha, unbroken 1px sel-out & y_max=93 grounding."""
    sh, sw, _ = pose_rgba.shape
    tw = max(4, int(round(sw * scale)))
    th = max(4, int(round(sh * scale)))
    pm = pose_rgba.astype(np.float32)
    pm[pm[:, :, 3] <= 127, :3] = np.array(outline_col[:3], dtype=np.float32)
    im_rs = Image.fromarray(np.clip(np.rint(pm), 0, 255).astype(np.uint8), mode="RGBA").resize(
        (tw, th), Image.Resampling.BOX
    )
    arr = np.asarray(im_rs, dtype=np.uint8).copy()

    opaque = arr[:, :, 3] >= 130
    pad_o = np.pad(opaque, 1, mode="constant", constant_values=False)
    n8 = (
        pad_o[:-2, :-2].astype(np.int8) + pad_o[:-2, 1:-1] + pad_o[:-2, 2:]
        + pad_o[1:-1, :-2] + pad_o[1:-1, 2:]
        + pad_o[2:, :-2] + pad_o[2:, 1:-1] + pad_o[2:, 2:]
    )
    opaque[n8 == 0] = False
    arr[~opaque] = (0, 0, 0, 0)
    arr[opaque, 3] = 255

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

    op2 = work[:, :, 3] > 127
    p2 = np.pad(op2, 1, mode="constant", constant_values=False)
    has4 = p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:]
    ring1 = op2 & (~has4)
    rgb = work[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    bright_ring = ring1 & (luma >= patch_luma_thresh)
    if np.any(bright_ring):
        by, bx = np.where(bright_ring)
        for y, x in zip(by.tolist(), bx.tolist()):
            for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= ny < CELL_H and 0 <= nx < CELL_W and not op2[ny, nx]:
                    work[ny, nx] = outline_col

    ys_f = np.where(work[:, :, 3] > 127)[0]
    if len(ys_f) and int(ys_f.max()) != y_bot:
        shift = y_bot - int(ys_f.max())
        shifted = np.zeros_like(work)
        if shift < 0:
            shifted[: CELL_H + shift] = work[-shift:]
        elif shift > 0:
            shifted[shift:] = work[: CELL_H - shift]
        work = shifted

    return warm_border_guard(work)


def _lift_upper_body(cell: np.ndarray, split_y: int, lift_px: int = 1, x_shift: int = 0) -> np.ndarray:
    """Shift upper silhouette upward for crisp idle/walk breathing while feet stay planted at y=93."""
    out = cell.copy()
    op = cell[:, :, 3] > 127
    ys, _ = np.where(op)
    if not len(ys):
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


def _patch_lower_outline(cell: np.ndarray, y_start: int, outline_col: Tuple[int, int, int, int]) -> np.ndarray:
    """Seal ONLY newly lifted lower foot pixels without thickening upper body outlines."""
    out = cell.copy()
    op = cell[:, :, 3] > 127
    p2 = np.pad(op, 1, mode="constant", constant_values=False)
    has4 = p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:]
    ring1 = op & (~has4)
    rgb = out[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    ys, xs = np.where(ring1 & (luma >= 86.0))
    for y, x in zip(ys.tolist(), xs.tolist()):
        if y < y_start:
            continue
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x - 1), (y, x + 1)):
            if y_start <= ny <= 93 and 1 <= nx < CELL_W - 1 and not op[ny, nx]:
                out[ny, nx] = outline_col
    return out


def _make_walk_cell(
    base: np.ndarray,
    step_idx: int,
    split_y: int,
    outline_col: Tuple[int, int, int, int],
    lift_x_side: int = 0,
) -> np.ndarray:
    """Synthesize 4-frame walk cycle keeping grounded y_max=93 and crisp non-pulsing outlines."""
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
        res = _patch_lower_outline(lifted, y_start=split_y, outline_col=outline_col)
    return warm_border_guard(res)


def _derive_back_from_front(front: np.ndarray, paint_fn) -> np.ndarray:
    """Convert a Front sprite into an authentic Back view keeping outer 1px outline & legs intact."""
    back = front.copy()
    paint_fn(back)
    return warm_border_guard(back)


def _rotate_part_nn(
    src: np.ndarray,
    part_mask: np.ndarray,
    pivot_src: Tuple[float, float],
    pivot_dst: Tuple[float, float],
    deg_ccw: float,
    mirror_x: bool = False,
) -> np.ndarray:
    """Rotate/place an extracted pixel-art sub-part cleanly into a 96x96 RGBA layer via nearest-neighbor."""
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
    # Standard image coords (y down): inverse rotation by -deg_ccw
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


def build_mon_slime() -> np.ndarray:
    poses = _extract_magenta_poses(RAW_GEN_DIR / "mon_slime.png")
    p_idle, p_hop, p_atk_r, p_grd = poses
    OL = rgba(38, 52, 38)
    scale = 46.0 / float(p_idle.shape[0])

    c_front_idle = _downsample_pose_to_cell(p_idle, scale, OL, patch_luma_thresh=74.0)
    c_hop_r = _downsample_pose_to_cell(p_hop, scale, OL, patch_luma_thresh=74.0)
    c_atk_r = _downsample_pose_to_cell(p_atk_r, scale, OL, patch_luma_thresh=74.0, x_offset=3)
    c_grd_f = _downsample_pose_to_cell(p_grd, scale, OL, patch_luma_thresh=74.0)

    def _shift_slime_face_right(src: np.ndarray, dx: int = 3) -> np.ndarray:
        out = src.copy()
        op = src[:, :, 3] > 127
        ys, xs = np.where(op)
        yt, yb = int(ys.min()), int(ys.max())
        cx = int(round((int(xs.min()) + int(xs.max())) * 0.5))
        p_in = np.pad(op, 1, mode="constant", constant_values=False)
        int_m = p_in[:-2, 1:-1] & p_in[2:, 1:-1] & p_in[1:-1, :-2] & p_in[1:-1, 2:]
        r, g, b = src[:, :, 0].astype(np.int16), src[:, :, 1].astype(np.int16), src[:, :, 2].astype(np.int16)
        dark_amber = (
            int_m
            & (np.arange(CELL_H)[:, None] >= yt + 16)
            & (np.arange(CELL_H)[:, None] <= yb - 3)
            & (np.abs(np.arange(CELL_W)[None, :] - cx) <= 13)
            & ((r > g - 6) | ((r + g + b) < 250))
        )
        # Dilate 1px strictly inside interior so zero brown anti-aliased edge pixels survive behind shift
        dp = np.pad(dark_amber, 1, mode="constant", constant_values=False)
        dil = int_m & (
            dark_amber | dp[:-2, 1:-1] | dp[2:, 1:-1] | dp[1:-1, :-2] | dp[1:-1, 2:]
        ) & ((r > g - 16) | ((r + g + b) < 305))
        # Scanline interpolate jade body over old face mask
        for y in range(yt + 15, yb - 2):
            bad_xs = np.where(dil[y])[0]
            if not len(bad_xs):
                continue
            good_xs = np.where(int_m[y] & (~dil[y]))[0]
            if len(good_xs) >= 2:
                for ch in range(3):
                    out[y, bad_xs, ch] = np.rint(np.interp(bad_xs, good_xs, src[y, good_xs, ch])).astype(np.uint8)
        # Stamp clean face core +dx rightward
        fy, fx = np.where(dark_amber)
        for y, x in zip(fy.tolist(), fx.tolist()):
            if x + dx < CELL_W - 1 and int_m[y, x + dx]:
                out[y, x + dx] = src[y, x]
        return out

    # Slime Right Idle & Right Guard: crisp shifted face with ZERO leftover dark pixels
    c_idle_r = _shift_slime_face_right(c_front_idle, dx=3)
    c_grd_r = _shift_slime_face_right(c_grd_f, dx=3)

    # Front Attack (C6): squashed lunge with angry eyes + jade splash droplets
    c_atk_f = crouch_upper_body(c_front_idle, split_y=84, drop_px=3, x_shift=0)
    yg, _ = np.where(c_grd_f[:, :, 3] > 127)
    yg0, yg1 = int(yg.min()) + 12, int(yg.max()) - 3
    ya0 = int(np.where(c_atk_f[:, :, 3] > 127)[0].min()) + 13
    copy_h = min(yg1 - yg0, 90 - ya0)
    if copy_h > 4:
        mask_eye = (
            (c_grd_f[yg0 : yg0 + copy_h, :, 0] < 130)
            & (c_grd_f[yg0 : yg0 + copy_h, :, 1] < 110)
            & (c_grd_f[yg0 : yg0 + copy_h, :, 3] > 127)
        )
        calm_eye = (
            (c_atk_f[ya0 : ya0 + copy_h, :, 0] < 120)
            & (c_atk_f[ya0 : ya0 + copy_h, :, 1] < 110)
            & (c_atk_f[ya0 : ya0 + copy_h, :, 3] > 127)
        )
        c_atk_f[ya0 : ya0 + copy_h, :, :3][calm_eye] = np.array([58, 174, 114], dtype=np.uint8)
        c_atk_f[ya0 : ya0 + copy_h, :][mask_eye] = c_grd_f[yg0 : yg0 + copy_h, :][mask_eye]
    for dx_drop, dy_drop in [(-18, -11), (18, -12), (-20, -4), (20, -5)]:
        px, py = 48 + dx_drop, 89 + dy_drop
        if 2 <= px < CELL_W - 2 and 2 <= py < CELL_H - 2:
            c_atk_f[py, px] = rgba(162, 238, 166)
            c_atk_f[py - 1, px] = OL
            c_atk_f[py + 1, px] = OL
            c_atk_f[py, px + (1 if dx_drop > 0 else -1)] = OL
            c_atk_f[py, px - (1 if dx_drop > 0 else -1)] = OL

    def paint_slime_back(cell: np.ndarray) -> None:
        op = cell[:, :, 3] > 127
        ys, xs = np.where(op)
        if not len(ys):
            return
        yt_b, yb_b = int(ys.min()), int(ys.max())
        cx = int(round((int(xs.min()) + int(xs.max())) * 0.5))
        p_in_b = np.pad(op, 1, mode="constant", constant_values=False)
        int_b = p_in_b[:-2, 1:-1] & p_in_b[2:, 1:-1] & p_in_b[1:-1, :-2] & p_in_b[1:-1, 2:]
        r, g, b = cell[:, :, 0].astype(np.int16), cell[:, :, 1].astype(np.int16), cell[:, :, 2].astype(np.int16)
        face_m = (
            int_b
            & (np.arange(CELL_H)[:, None] >= yt_b + 15)
            & (np.arange(CELL_H)[:, None] <= yb_b - 2)
            & (np.abs(np.arange(CELL_W)[None, :] - cx) <= 13)
            & ((r > g - 12) | ((r + g + b) < 280))
        )
        for y in range(yt_b + 15, yb_b - 1):
            bad_xs = np.where(face_m[y])[0]
            if not len(bad_xs):
                continue
            good_xs = np.where(int_b[y] & (~face_m[y]))[0]
            if len(good_xs) >= 2:
                for ch in range(3):
                    cell[y, bad_xs, ch] = np.rint(np.interp(bad_xs, good_xs, cell[y, good_xs, ch])).astype(np.uint8)

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    r0_frames = [
        c_front_idle,
        crouch_upper_body(c_front_idle, split_y=87, drop_px=1, x_shift=0),
        _lift_upper_body(c_front_idle, split_y=85, lift_px=2, x_shift=0),
        crouch_upper_body(c_front_idle, split_y=86, drop_px=2, x_shift=0),
        _lift_upper_body(c_front_idle, split_y=85, lift_px=2, x_shift=0),
        crouch_upper_body(c_front_idle, split_y=87, drop_px=1, x_shift=0),
        c_atk_f,
        c_grd_f,
    ]
    r2_frames = [
        c_idle_r,
        crouch_upper_body(c_idle_r, split_y=87, drop_px=1, x_shift=0),
        c_hop_r,
        _lift_upper_body(c_hop_r, split_y=84, lift_px=2, x_shift=1),
        c_hop_r,
        crouch_upper_body(c_hop_r, split_y=86, drop_px=2, x_shift=0),
        c_atk_r,
        c_grd_r,
    ]
    for col in range(COLS):
        set_cell(sheet, 0, col, warm_border_guard(r0_frames[col]))
        set_cell(sheet, 1, col, _derive_back_from_front(r0_frames[col], paint_slime_back))
        c2 = warm_border_guard(r2_frames[col])
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


def build_mon_wolf() -> np.ndarray:
    poses = _extract_magenta_poses(RAW_GEN_DIR / "mon_wolf.png")
    p_idle_f, p_walk_r, p_atk_r, p_grd_f = poses
    OL = rgba(48, 36, 32)
    scale = 54.0 / float(p_idle_f.shape[0])

    c_idle_f = _downsample_pose_to_cell(p_idle_f, scale, OL, patch_luma_thresh=84.0)
    c_walk_r = _downsample_pose_to_cell(p_walk_r, scale, OL, patch_luma_thresh=84.0)
    c_atk_r = _downsample_pose_to_cell(p_atk_r, scale, OL, patch_luma_thresh=84.0, x_offset=2)
    c_grd_f = _downsample_pose_to_cell(p_grd_f, scale, OL, patch_luma_thresh=84.0)

    # Front Attack (C6): unmistakable forward/upward reared wolf lunge with raised right forepaw strike & bared fangs (no stray arcs!)
    c_atk_f = _lift_upper_body(c_idle_f, split_y=75, lift_px=4, x_shift=1)
    # Bridge any 1px lift gaps cleanly across upper-chest/shoulder seam (y=70..76) with cream-ochre mane shading
    for x in range(36, 65):
        for y in range(70, 76):
            if c_atk_f[y, x, 3] == 0 and c_atk_f[y - 2, x, 3] > 127 and c_atk_f[y + 2, x, 3] > 127:
                c_atk_f[y, x] = c_atk_f[y + 2, x]
    # Keep rear leg (x<44) & planted center leg (x=44..56) grounded at y=93; raise front-right forepaw (x>=57, y>=72) forward/upward!
    rpaw_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    rpaw_mask[72:94, 57:72] = c_atk_f[72:94, 57:72, 3] > 127
    lifted_rpaw = _rotate_part_nn(c_atk_f, rpaw_mask, pivot_src=(60.0, 74.0), pivot_dst=(63.0, 69.0), deg_ccw=24.0)
    c_atk_f[73:94, 57:72] = (0, 0, 0, 0)
    composite_layer(c_atk_f, lifted_rpaw)
    c_atk_f = _patch_lower_outline(c_atk_f, y_start=66, outline_col=OL)
    # Fierce golden-amber eye gleam & wide open snarling fangs inside mouth
    for gx, gy in [(50, 46), (59, 46)]:
        if c_atk_f[gy, gx, 3] > 127:
            c_atk_f[gy, gx] = rgba(255, 224, 108)
    for mx in range(52, 58):
        c_atk_f[54, mx] = rgba(88, 32, 28)
        c_atk_f[55, mx] = rgba(72, 24, 22)
    for fx, fy in [(52, 53), (57, 53), (53, 56), (56, 56)]:
        c_atk_f[fy, fx] = rgba(255, 246, 218)

    # Right Guard (C7): crouched low snarl brace facing right
    c_grd_r = crouch_upper_body(c_walk_r, split_y=79, drop_px=4, x_shift=-2)

    def paint_wolf_back(cell: np.ndarray) -> None:
        op = cell[:, :, 3] > 127
        ys, xs = np.where(op)
        if not len(ys):
            return
        yt, yb = int(ys.min()), int(ys.max())
        cx = int(round((int(xs.min()) + int(xs.max())) * 0.5))
        p_in = np.pad(op, 1, mode="constant", constant_values=False)
        int_m = p_in[:-2, 1:-1] & p_in[2:, 1:-1] & p_in[1:-1, :-2] & p_in[1:-1, 2:]
        for y in range(yt + 6, min(CELL_H - 1, yb - 4)):
            for x in range(max(1, cx - 10), min(CELL_W - 1, cx + 11)):
                if not int_m[y, x]:
                    continue
                col = cell[y, x]
                luma_v = int(col[0]) + int(col[1]) + int(col[2])
                is_face = (
                    (col[0] > 140 and col[1] < 138 and col[2] < 92 and abs(x - cx) <= 10)
                    or (luma_v > 520 and y > yt + 14 and abs(x - cx) <= 8)
                    or (luma_v < 185 and abs(x - cx) <= 8 and y > yt + 10)
                )
                if is_face:
                    dist_c = abs(x - cx)
                    cell[y, x] = (
                        rgba(142, 128, 110) if dist_c <= 3 and y < yt + 22
                        else (rgba(182, 162, 128) if y < yt + 24 else rgba(208, 184, 144))
                    )

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    r0_frames = [
        c_idle_f,
        _lift_upper_body(c_idle_f, split_y=76, lift_px=1, x_shift=0),
        _make_walk_cell(c_idle_f, 0, split_y=77, outline_col=OL),
        _make_walk_cell(c_idle_f, 1, split_y=77, outline_col=OL),
        _make_walk_cell(c_idle_f, 2, split_y=77, outline_col=OL),
        _make_walk_cell(c_idle_f, 3, split_y=77, outline_col=OL),
        c_atk_f,
        c_grd_f,
    ]
    r2_frames = [
        c_walk_r,
        _lift_upper_body(c_walk_r, split_y=77, lift_px=1, x_shift=0),
        _make_walk_cell(c_walk_r, 0, split_y=79, outline_col=OL, lift_x_side=4),
        _make_walk_cell(c_walk_r, 1, split_y=79, outline_col=OL, lift_x_side=4),
        _make_walk_cell(c_walk_r, 2, split_y=79, outline_col=OL, lift_x_side=4),
        _make_walk_cell(c_walk_r, 3, split_y=79, outline_col=OL, lift_x_side=4),
        c_atk_r,
        c_grd_r,
    ]
    for col in range(COLS):
        set_cell(sheet, 0, col, warm_border_guard(r0_frames[col]))
        set_cell(sheet, 1, col, _derive_back_from_front(r0_frames[col], paint_wolf_back))
        c2 = warm_border_guard(r2_frames[col])
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


def build_mon_skeleton() -> np.ndarray:
    poses = _extract_magenta_poses(RAW_GEN_DIR / "mon_skeleton.png", top_half_only=True)
    p_idle_f, p_walk_r, p_atk_r, p_grd_f = poses
    OL = rgba(46, 38, 32)
    scale = 69.0 / float(p_idle_f.shape[0])

    c_idle_f = _downsample_pose_to_cell(p_idle_f, scale, OL, patch_luma_thresh=88.0)
    c_walk_r = _downsample_pose_to_cell(p_walk_r, scale, OL, patch_luma_thresh=88.0)
    c_atk_r = _downsample_pose_to_cell(p_atk_r, scale, OL, patch_luma_thresh=88.0, x_offset=2)
    c_grd_f = _downsample_pose_to_cell(p_grd_f, scale, OL, patch_luma_thresh=88.0)

    # Front Attack (C6): keep bronze shoulder intact; transplant REAL shaded scimitar from c_atk_r overhead!
    c_atk_f = crouch_upper_body(c_idle_f, split_y=78, drop_px=2, x_shift=0)
    # Remove hanging scimitar blade AND lower pommel/hilt below fist, keeping bronze shoulder intact
    yy, xx = np.mgrid[0:CELL_H, 0:CELL_W]
    c_atk_f[(xx <= 26) & (yy >= 34) & (yy <= 71)] = (0, 0, 0, 0)
    # Extract genuine raised scimitar + bone wrist cleanly from c_atk_r without skull overlap
    scim_mask = (yy >= 14) & (yy <= 40) & (xx >= 22) & ((xx <= 49) | (yy <= 27)) & ~((xx >= 46) & (yy >= 28))
    scim_layer = _rotate_part_nn(c_atk_r, scim_mask, pivot_src=(26.0, 38.0), pivot_dst=(29.0, 42.0), deg_ccw=10.0)
    draw_pixel_line(c_atk_f, 31.0, 48.0, 29.0, 42.0, rgba(164, 126, 74), radius=1.8)
    composite_layer(c_atk_f, scim_layer)

    # Right Guard (C7): lowered brace with REAL bronze round buckler cropped from c_grd_f!
    c_grd_r = crouch_upper_body(c_walk_r, split_y=78, drop_px=3, x_shift=-2)
    c_grd_r[(yy >= 68) & (xx >= 50)] = (0, 0, 0, 0)
    buckler_mask = ((xx - 66.0) ** 2 + (yy - 63.0) ** 2) <= (13.2 ** 2)
    buckler_layer = _rotate_part_nn(c_grd_f, buckler_mask, pivot_src=(66.0, 63.0), pivot_dst=(57.0, 60.0), deg_ccw=0.0)
    composite_layer(c_grd_r, buckler_layer)

    def paint_skeleton_back(cell: np.ndarray) -> None:
        op = cell[:, :, 3] > 127
        ys, xs = np.where(op)
        if not len(ys):
            return
        yt = int(ys.min())
        # Anchor spine/skull center from upper cranium band (ignores hanging left sword / right buckler overhang!)
        head_xs = xs[(ys >= yt + 6) & (ys <= yt + 22)]
        cx = int(round(float(np.median(head_xs)))) if len(head_xs) else int(round((int(xs.min()) + int(xs.max())) * 0.5))
        p_in = np.pad(op, 1, mode="constant", constant_values=False)
        int_m = p_in[:-2, 1:-1] & p_in[2:, 1:-1] & p_in[1:-1, :-2] & p_in[1:-1, 2:]
        # Scanline-smooth ONLY eye sockets, nose & jaw teeth while preserving exact outer skull contour & bone lighting
        for y in range(yt + 7, min(CELL_H - 1, yt + 25)):
            row_dark = np.zeros(CELL_W, dtype=bool)
            for x in range(max(1, cx - 10), min(CELL_W - 1, cx + 11)):
                if int_m[y, x]:
                    col = cell[y, x]
                    if (col[0] > 165 and col[1] < 140 and col[2] < 72) or int(col[0]) + int(col[1]) + int(col[2]) < 265:
                        row_dark[x] = True
            bad_xs = np.where(row_dark)[0]
            if len(bad_xs):
                good_xs = np.where(int_m[y] & (~row_dark) & (np.abs(np.arange(CELL_W) - cx) <= 13))[0]
                if len(good_xs) >= 2:
                    for ch in range(3):
                        cell[y, bad_xs, ch] = np.rint(np.interp(bad_xs, good_xs, cell[y, good_xs, ch])).astype(np.uint8)
        # Curved collar + jagged ragged olive-slate cape draped between pauldrons
        cloak_bot = min(CELL_H - 6, yt + 54)
        for x in range(max(1, cx - 12), min(CELL_W - 1, cx + 13)):
            dx = x - cx
            y_start = yt + 24 + int(round(0.06 * dx * dx))
            jag = int(round(2.5 * math.sin(dx * 1.15)))
            y_end = cloak_bot + jag
            hw_max = 12.2
            if abs(dx) > hw_max:
                continue
            for y in range(y_start, min(CELL_H - 4, y_end)):
                if not int_m[y, x]:
                    continue
                fold = math.sin(dx * 0.92)
                if y >= y_end - 2 or abs(dx) >= hw_max - 1.2:
                    cell[y, x] = rgba(52, 62, 48)
                elif y == y_start:
                    cell[y, x] = rgba(64, 76, 58)
                elif fold > 0.35:
                    cell[y, x] = rgba(96, 110, 84)
                elif fold < -0.35:
                    cell[y, x] = rgba(60, 72, 54)
                else:
                    cell[y, x] = rgba(78, 92, 70)

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    r0_frames = [
        c_idle_f,
        _lift_upper_body(c_idle_f, split_y=76, lift_px=1, x_shift=0),
        _make_walk_cell(c_idle_f, 0, split_y=77, outline_col=OL),
        _make_walk_cell(c_idle_f, 1, split_y=77, outline_col=OL),
        _make_walk_cell(c_idle_f, 2, split_y=77, outline_col=OL),
        _make_walk_cell(c_idle_f, 3, split_y=77, outline_col=OL),
        c_atk_f,
        c_grd_f,
    ]
    r2_frames = [
        c_walk_r,
        _lift_upper_body(c_walk_r, split_y=76, lift_px=1, x_shift=0),
        _make_walk_cell(c_walk_r, 0, split_y=78, outline_col=OL, lift_x_side=2),
        _make_walk_cell(c_walk_r, 1, split_y=78, outline_col=OL, lift_x_side=2),
        _make_walk_cell(c_walk_r, 2, split_y=78, outline_col=OL, lift_x_side=2),
        _make_walk_cell(c_walk_r, 3, split_y=78, outline_col=OL, lift_x_side=2),
        c_atk_r,
        c_grd_r,
    ]
    for col in range(COLS):
        set_cell(sheet, 0, col, warm_border_guard(r0_frames[col]))
        set_cell(sheet, 1, col, _derive_back_from_front(r0_frames[col], paint_skeleton_back))
        c2 = warm_border_guard(r2_frames[col])
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


def build_mon_ruin_knight() -> np.ndarray:
    poses = _extract_magenta_poses(
        RAW_GEN_DIR / "mon_ruin_knight.png",
        clear_bridge_slices=[(slice(670, 692), slice(722, 724))],
        bridge_assign=[(slice(670, 691), slice(722, 723), 1), (slice(670, 692), slice(723, 724), 2)],
    )
    p_idle_f, p_walk_r, p_atk_r_raw, p_grd_f = poses
    p_atk_r = _tilt_ruin_knight_attack_sword(p_atk_r_raw)
    OL = rgba(46, 38, 34)
    scale = 86.0 / float(p_idle_f.shape[0])

    c_idle_f = _downsample_pose_to_cell(p_idle_f, scale, OL, patch_luma_thresh=84.0)
    c_walk_r = _downsample_pose_to_cell(p_walk_r, scale, OL, patch_luma_thresh=84.0)
    c_atk_r = _downsample_pose_to_cell(p_atk_r, scale, OL, patch_luma_thresh=84.0, x_offset=3)
    c_grd_f = _downsample_pose_to_cell(p_grd_f, scale, OL, patch_luma_thresh=84.0)

    yy, xx = np.mgrid[0:CELL_H, 0:CELL_W]

    # Crop REAL artist-rendered diagonal rune greatsword cleanly from c_grd_f (zero horn overlap!)
    diag_blade_mask = (yy >= 5) & (yy <= 45) & (xx >= 15) & (xx <= 39) & (yy < 46.0 - 0.55 * (xx - 20.0))

    # Front Attack (C6): derive from c_idle_f with grounded sword cleared & REAL rune greatsword raised HIGH overhead!
    c_atk_f = crouch_upper_body(c_idle_f, split_y=76, drop_px=2, x_shift=0)
    # Clear resting vertical greatsword cleanly (keeping chest/pauldron x>=35 intact)
    c_atk_f[(xx <= 33) & (yy >= 14)] = (0, 0, 0, 0)
    # Raise left armored forearm cleanly from pauldron (36,41) to overhead grip (32,31)
    draw_pixel_line(c_atk_f, 36.0, 41.0, 32.0, 31.0, rgba(96, 128, 122), radius=2.2)
    draw_pixel_line(c_atk_f, 35.0, 40.0, 32.0, 32.0, rgba(164, 134, 82), radius=1.0)
    sw_atk = _rotate_part_nn(c_grd_f, diag_blade_mask, pivot_src=(35.0, 42.0), pivot_dst=(32.0, 32.0), deg_ccw=10.0)
    composite_layer(c_atk_f, sw_atk)
    c_atk_f = _patch_lower_outline(c_atk_f, y_start=2, outline_col=OL)

    # Right Guard (C7): crouch c_walk_r, remove trailing low back blade & hold REAL rune blade forward-up!
    c_grd_r = crouch_upper_body(c_walk_r, split_y=74, drop_px=3, x_shift=-2)
    trail_blade = (yy >= 67) & (xx >= 56) & (yy <= 88) & ~((xx <= 55) & (yy >= 77))
    c_grd_r[trail_blade] = (0, 0, 0, 0)
    sw_guard_r = _rotate_part_nn(c_grd_f, diag_blade_mask, pivot_src=(35.0, 42.0), pivot_dst=(46.0, 58.0), deg_ccw=-8.0, mirror_x=True)
    composite_layer(c_grd_r, sw_guard_r)

    def paint_rk_back(cell: np.ndarray) -> None:
        op = cell[:, :, 3] > 127
        ys, xs = np.where(op)
        if not len(ys):
            return
        yt, yb = int(ys.min()), int(ys.max())
        torso_xs = xs[(ys >= yt + 28) & (ys <= yt + 50) & (xs >= 33)]
        cx = int(round(float(np.median(torso_xs)))) if len(torso_xs) else int(round((int(xs.min()) + int(xs.max())) * 0.5))
        p_in = np.pad(op, 1, mode="constant", constant_values=False)
        int_m = p_in[:-2, 1:-1] & p_in[2:, 1:-1] & p_in[1:-1, :-2] & p_in[1:-1, 2:]
        # Blend ONLY visor slit & glowing eyes into smooth bronze-teal helm back + subtle vertical ridge
        for y in range(yt + 11, min(CELL_H - 1, yt + 24)):
            for x in range(max(1, cx - 5), min(CELL_W - 1, cx + 6)):
                if not int_m[y, x]:
                    continue
                col = cell[y, x]
                if (col[0] > 175 and col[1] > 155 and col[2] < 130) or (int(col[0]) + int(col[1]) + int(col[2]) < 155):
                    cell[y, x] = rgba(146, 126, 82) if abs(x - cx) <= 1 else (rgba(74, 106, 100) if x < cx else rgba(56, 84, 80))
        # Curved U-collar storm-cloak draped smoothly down back with ragged tattered hem (preserves gauntlets & blades!)
        ck_base_bot = min(CELL_H - 12, yb - 16)
        for x in range(max(1, cx - 14), min(CELL_W - 1, cx + 15)):
            dx = x - cx
            y_start = yt + 23 + int(round(0.07 * dx * dx))
            jag = int(round(3.0 * math.sin(dx * 0.95)))
            y_end = ck_base_bot + jag
            for y in range(y_start, min(CELL_H - 8, y_end)):
                if not int_m[y, x]:
                    continue
                if y < yt + 42 and x < cx - 8:
                    continue
                t_y = (y - y_start) / max(1, y_end - y_start)
                hw_row = 10.0 + 4.5 * t_y
                if abs(dx) > hw_row:
                    continue
                fold = math.sin(dx * 0.72)
                if y >= y_end - 2 or abs(dx) >= hw_row - 1.2:
                    cell[y, x] = rgba(44, 64, 62)
                elif y == y_start:
                    cell[y, x] = rgba(54, 78, 74)
                elif fold > 0.35:
                    cell[y, x] = rgba(82, 114, 108)
                elif fold < -0.35:
                    cell[y, x] = rgba(48, 74, 70)
                else:
                    cell[y, x] = rgba(64, 92, 88)

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    r0_frames = [
        c_idle_f,
        _lift_upper_body(c_idle_f, split_y=72, lift_px=1, x_shift=0),
        _make_walk_cell(c_idle_f, 0, split_y=73, outline_col=OL),
        _make_walk_cell(c_idle_f, 1, split_y=73, outline_col=OL),
        _make_walk_cell(c_idle_f, 2, split_y=73, outline_col=OL),
        _make_walk_cell(c_idle_f, 3, split_y=73, outline_col=OL),
        c_atk_f,
        c_grd_f,
    ]
    r2_frames = [
        c_walk_r,
        _lift_upper_body(c_walk_r, split_y=72, lift_px=1, x_shift=0),
        _make_walk_cell(c_walk_r, 0, split_y=74, outline_col=OL, lift_x_side=0),
        _make_walk_cell(c_walk_r, 1, split_y=74, outline_col=OL, lift_x_side=0),
        _make_walk_cell(c_walk_r, 2, split_y=74, outline_col=OL, lift_x_side=0),
        _make_walk_cell(c_walk_r, 3, split_y=74, outline_col=OL, lift_x_side=0),
        c_atk_r,
        c_grd_r,
    ]
    for col in range(COLS):
        set_cell(sheet, 0, col, warm_border_guard(r0_frames[col]))
        set_cell(sheet, 1, col, _derive_back_from_front(r0_frames[col], paint_rk_back))
        c2 = warm_border_guard(r2_frames[col])
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


# ---------------------------------------------------------------------------
# 6. STRICT VERIFICATION & 4x NEAREST-NEIGHBOR VISUAL QA BOARD
# ---------------------------------------------------------------------------

def verify_sheet(name: str, sh: np.ndarray, is_monster: bool) -> Dict[str, object]:
    assert sh.shape == (ROWS * CELL_H, COLS * CELL_W, 4), f"{name} bad shape {sh.shape}"
    assert sh.dtype == np.uint8
    semi = int(np.sum((sh[:, :, 3] > 0) & (sh[:, :, 3] < 255)))
    assert semi == 0, f"{name} has {semi} semi-transparent pixels"

    if is_monster:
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
    assert y_max == 93, f"{name} R0C0 bottom y={y_max} != 93"
    span_h = y_max - y_min + 1

    if is_monster:
        for c in range(COLS):
            r2 = get_cell(sh, 2, c)
            r3 = get_cell(sh, 3, c)
            assert np.array_equal(r3, r2[:, ::-1]), f"{name} R3C{c} != mirror(R2C{c})"
    else:
        src_map = {
            "aren": R34_DIR / "aren_sheet.png",
            "baron": R35_DIR / "baron_sheet.png",
            "lina": R32_DIR / "lina_sheet.png",
            "mia": R32_DIR / "mia_sheet.png",
        }
        src = np.asarray(Image.open(src_map[name]).convert("RGBA"), dtype=np.uint8)
        assert np.array_equal(sh[:, : SRC_COLS * CELL_W], src), f"{name} Cols 0..5 altered!"

    for r in range(ROWS):
        c0_r = get_cell(sh, r, 0)
        c6_r = get_cell(sh, r, 6)
        c7_r = get_cell(sh, r, 7)
        diff6 = int(np.sum(np.any(c0_r != c6_r, axis=-1)))
        diff7 = int(np.sum(np.any(c0_r != c7_r, axis=-1)))
        assert diff6 >= 45, f"{name} R{r}C6 too close to idle ({diff6}px)"
        assert diff7 >= 45, f"{name} R{r}C7 too close to idle ({diff7}px)"

    return {
        "name": name,
        "size": [COLS * CELL_W, ROWS * CELL_H],
        "r0c0_height_px": span_h,
        "r0c0_bbox": [int(xs.min()), y_min, int(xs.max()), y_max],
        "min_border_luma": round(worst_luma, 2),
    }


def build_qa_sheet(sheets: Dict[str, np.ndarray]) -> None:
    scale = 4
    tw = CELL_W * scale
    th = CELL_H * scale
    pad_x = 16
    pad_y = 30
    order = ["aren", "baron", "lina", "mia", "mon_slime", "mon_wolf", "mon_skeleton", "mon_ruin_knight"]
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
    draw.text((pad_x, 12), "R36 Warm HD-2D 8-Col Battle Sprite QA (4x Nearest) | Heroes + Overhauled Monsters (Col0, Walk, Col6 Attack, Col7 Guard)", fill=(250, 226, 156, 255), font=font)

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
    built: Dict[str, np.ndarray] = {
        "aren": _build_aren_r36(),
        "baron": _build_baron_r36(),
        "lina": _build_lina_r36(),
        "mia": _build_mia_r36(),
        "mon_slime": build_mon_slime(),
        "mon_wolf": build_mon_wolf(),
        "mon_skeleton": build_mon_skeleton(),
        "mon_ruin_knight": build_mon_ruin_knight(),
    }

    summary: List[Dict[str, object]] = []
    for key, sh in built.items():
        stats = verify_sheet(key, sh, is_monster=key.startswith("mon_"))
        out_p = OUT_DIR / f"{key}_sheet.png"
        Image.fromarray(sh, mode="RGBA").save(out_p, format="PNG", optimize=False)
        summary.append(stats)

    build_qa_sheet(built)
    print(json.dumps({"sheets": summary, "qa_path": str(QA_PATH)}, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
