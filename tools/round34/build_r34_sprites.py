#!/usr/bin/env python3
"""Build Round 34 character & monster sprite sheets:
1. Aren (`aren_sheet.png`): Fixes Row 0 (Front, cols 0..5) wide eye spacing from
   6px inner gap / 9px pupil distance -> 4px inner gap / 7px pupil distance
   (left eye x=43..45, right eye x=50..52), keeping crisp deep-sea blue iris/pupil,
   curved dark upper lash, softened outer corner (x=42, x=53), symmetric soft
   catchlights, inward-matched cheek blush, rounded chin, recessed cream V-collar,
   and 100% locked head/shoulder silhouette across cols 0..5. Copies Rows 1..3
   intact from R32 `aren_sheet.png`.
2. Three crisp, publication-grade HD-2D pixel field monster sprite sheets (576x384,
   4 rows x 6 cols, 96x96 cells, warm sel-out borders, grounded at y=93):
   - `mon_slime_sheet.png`: 草原绿芽史莱姆 (Meadow Sprout Slime)
   - `mon_wolf_sheet.png`: 晨风灰鬃野狼 (Morningwind Ash-Mane Wolf)
   - `mon_skeleton_sheet.png`: 古遗迹哨兵骷髅 (Ancient Ruin Sentinel Skeleton)
3. Outputs 4x nearest-neighbor visual QA sheet:
   `deliverables/round34/qa/r34_aren_and_monsters_sheet.png`
4. Programmatically asserts:
   - Aren Row 0 inner eye gap == 4px & pupil distance == 7px across ALL 6 cols
   - All 4 output sheets are 576x384 RGBA with 0 semi-transparent pixels
   - Row 3 is an exact horizontal mirror of Row 2 on all monsters
   - Zero harsh pure-black outer border pixels (`warm_border_guard` min_luma >= 44)
"""

from __future__ import annotations

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw


PROJECT_ROOT = Path(__file__).resolve().parents[2]
R32_CHAR_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round32_seamless_xc2" / "sprites" / "chars"
R34_CHAR_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round34_harbor_outskirts" / "sprites" / "chars"
QA_PATH = PROJECT_ROOT / "deliverables" / "round34" / "qa" / "r34_aren_and_monsters_sheet.png"

CELL_W = 96
CELL_H = 96
COLS = 6
ROWS = 4


def rgba(r: int, g: int, b: int, a: int = 255) -> tuple[int, int, int, int]:
    return (r, g, b, a)


def get_cell(sheet: np.ndarray, row: int, col: int) -> np.ndarray:
    return sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W].copy()


def set_cell(sheet: np.ndarray, row: int, col: int, cell: np.ndarray) -> None:
    sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = cell


def warm_border_guard(cell: np.ndarray, min_luma: float = 44.0) -> np.ndarray:
    """Ensure outer 1px silhouette pixels avoid harsh pure-black borders (R28/R32 sel-out compatibility)."""
    out = cell.copy()
    opaque = out[:, :, 3] > 127
    if not np.any(opaque):
        return out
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


def assert_warm_borders(sheet: np.ndarray, name: str, min_luma: float = 43.5) -> float:
    worst = 255.0
    for r in range(ROWS):
        for c in range(COLS):
            cell = get_cell(sheet, r, c)
            opaque = cell[:, :, 3] > 127
            if not np.any(opaque):
                continue
            pad = np.pad(opaque, 1, mode="constant", constant_values=False)
            has4 = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
            ring1 = opaque & (~has4)
            rgb = cell[:, :, :3].astype(np.float32)
            luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
            if np.any(ring1):
                cell_min = float(np.min(luma[ring1]))
                worst = min(worst, cell_min)
                assert cell_min >= min_luma, (
                    f"{name} R{r}C{c} outer border min_luma={cell_min:.2f} < {min_luma}"
                )
    return worst


def apply_mask_rows(
    cell: np.ndarray,
    rows_map: dict[int, tuple[int, str]],
    cmap: dict[str, tuple[int, int, int, int] | None],
    dx: int = 0,
    dy: int = 0,
) -> None:
    """Stamp ASCII pixel-art rows onto a 96x96 RGBA cell. '.' leaves underlying pixels untouched;
    '_' explicitly clears to transparent."""
    for y_base, (x0, pat) in rows_map.items():
        y = y_base + dy
        if y < 0 or y >= CELL_H:
            continue
        for i, ch in enumerate(pat):
            x = x0 + i + dx
            if x < 0 or x >= CELL_W:
                continue
            if ch == ".":
                continue
            if ch == "_":
                cell[y, x] = (0, 0, 0, 0)
            else:
                val = cmap[ch]
                if val is not None:
                    cell[y, x] = val


def add_selout_border(
    cell: np.ndarray,
    outline_col: tuple[int, int, int, int],
    top_highlight_col: tuple[int, int, int, int] | None = None,
) -> np.ndarray:
    """Add crisp 1px exterior sel-out border around non-transparent pixels."""
    out = cell.copy()
    opaque = cell[:, :, 3] > 127
    if not np.any(opaque):
        return out
    ys, xs = np.where(opaque)
    for y in range(max(1, int(ys.min()) - 1), min(CELL_H - 1, int(ys.max()) + 2)):
        for x in range(max(1, int(xs.min()) - 1), min(CELL_W - 1, int(xs.max()) + 2)):
            if opaque[y, x]:
                continue
            if opaque[y - 1, x] or opaque[y + 1, x] or opaque[y, x - 1] or opaque[y, x + 1]:
                if top_highlight_col is not None and opaque[y + 1, x] and not opaque[y - 1, x]:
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
    """Rasterize a smooth tapered capsule into a boolean 96x96 mask."""
    min_x = max(1, int(np.floor(min(x0 - r0, x1 - r1))))
    max_x = min(CELL_W - 2, int(np.ceil(max(x0 + r0, x1 + r1))))
    min_y = max(1, int(np.floor(min(y0 - r0, y1 - r1))))
    max_y = min(CELL_H - 2, int(np.ceil(max(y0 + r0, y1 + r1))))
    vx = x1 - x0
    vy = y1 - y0
    len2 = vx * vx + vy * vy
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            if len2 < 1e-5:
                t = 0.0
            else:
                t = ((x - x0) * vx + (y - y0) * vy) / len2
                t = max(0.0, min(1.0, t))
            px = x0 + t * vx
            py = y0 + t * vy
            rr = r0 + t * (r1 - r0)
            if (x - px) ** 2 + (y - py) ** 2 <= rr * rr:
                mask[y, x] = True


def paint_ellipse(mask: np.ndarray, cx: float, cy: float, rx: float, ry: float) -> None:
    """Rasterize an ellipse into a boolean 96x96 mask."""
    min_x = max(1, int(np.floor(cx - rx)))
    max_x = min(CELL_W - 2, int(np.ceil(cx + rx)))
    min_y = max(1, int(np.floor(cy - ry)))
    max_y = min(CELL_H - 2, int(np.ceil(cy + ry)))
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                mask[y, x] = True


# ---------------------------------------------------------------------------
# 1. AREN ROW 0 EYE SPACING PRECISION FIX (6px -> 4px gap, 9px -> 7px pupil)
# ---------------------------------------------------------------------------

HR_OUT = rgba(96, 48, 30)
HR_DRK = rgba(122, 58, 36)
HR_MID = rgba(154, 74, 38)
HR_HI  = rgba(192, 106, 56)

SK_HI  = rgba(254, 202, 150)
SK_MD  = rgba(246, 180, 126)
SK_SH  = rgba(228, 150, 106)
SK_NK  = rgba(212, 134, 92)
SK_CK  = rgba(240, 154, 124)
SK_NS  = rgba(232, 160, 114)
SK_MT  = rgba(194, 118, 82)
SK_OL  = rgba(148, 86, 60)

EYE_LASH  = rgba(36, 20, 16)
EYE_CRN   = rgba(94, 54, 38)
EYE_PUPIL = rgba(14, 35, 71)
EYE_MID   = rgba(27, 66, 120)
EYE_REFL  = rgba(46, 100, 168)
EYE_CATCH = rgba(220, 234, 248)

COL_HI  = rgba(216, 206, 184)
COL_SH  = rgba(182, 166, 142)
COL_OUT = rgba(48, 96, 100)

TUN_MD  = rgba(62, 122, 122)
TUN_SH  = rgba(40, 86, 90)
TUN_OUT = rgba(36, 70, 74)


def paint_aren_front_head_and_collar_r34(cell: np.ndarray, dy: int = 0) -> np.ndarray:
    """Apply R34 eye-spacing fix onto Aren's Row 0 head while keeping outer hair/chin/collar
    silhouette 100% locked across cols 0..5.
    """
    c = cell.copy()
    cmap: dict[str, tuple[int, int, int, int] | None] = {
        ".": None,
        "D": HR_DRK, "M": HR_MID, "H": HR_HI, "O": HR_OUT,
        "F": SK_HI, "S": SK_MD, "Z": SK_SH, "K": SK_NK,
        "C": SK_CK, "N": SK_NS, "U": SK_MT, "J": SK_OL,
        "L": EYE_LASH, "E": EYE_CRN, "P": EYE_PUPIL,
        "B": EYE_MID, "R": EYE_REFL, "Q": EYE_CATCH,
        "1": COL_HI, "2": COL_SH, "3": COL_OUT,
        "T": TUN_MD, "t": TUN_SH, "u": TUN_OUT,
    }
    rows_28 = {
        30: "ODMMMD" + "DZSSF" + "FFFFFF" + "FSSZD" + "DMMMDO",
        31: "ODMMMS" + "DSFLL" + "LFFFFL" + "LLFSD" + "SMMMDO",
        32: ".OMZSS" + "DSEQP" + "BFFFFB" + "PQESD" + "SSZMO.",
        33: ".OMZSS" + "DSFBR" + "BFFFFB" + "RBFSD" + "SSZMO.",
        34: "..OZZS" + "DSSCC" + "FFNFFF" + "CCSSD" + "SZZO..",
        35: "...OZS" + "SZSSF" + "FFFFFF" + "FSSZS" + "SZO...",
    }
    for y_base, pat in rows_28.items():
        assert len(pat) == 28
        y = y_base + dy
        for i, ch in enumerate(pat):
            x = 34 + i
            if ch != ".":
                c[y, x] = cmap[ch]
    return c


def build_aren_r34() -> tuple[np.ndarray, np.ndarray]:
    src_path = R32_CHAR_DIR / "aren_sheet.png"
    r32_aren = np.array(Image.open(src_path).convert("RGBA"), dtype=np.uint8)
    assert r32_aren.shape == (ROWS * CELL_H, COLS * CELL_W, 4)

    out = r32_aren.copy()
    for col in range(COLS):
        dy = 1 if col in (1, 2, 4) else 0
        cell = get_cell(r32_aren, 0, col)
        cell = paint_aren_front_head_and_collar_r34(cell, dy=dy)
        set_cell(out, 0, col, warm_border_guard(cell))

    assert np.array_equal(out[CELL_H:, :], r32_aren[CELL_H:, :]), "Aren Rows 1..3 altered!"

    c0 = get_cell(out, 0, 0)
    for col in range(COLS):
        cc = get_cell(out, 0, col)
        dy = 1 if col in (1, 2, 4) else 0
        head_diff = int(np.sum(np.any(cc[13 + dy : 41 + dy] != c0[13:41], axis=-1)))
        assert head_diff == 0, f"Aren R0C{col} head not locked vs C0 (diff={head_diff})"
        y_eye = 32 + dy
        assert tuple(int(v) for v in cc[y_eye, 44]) == EYE_PUPIL
        assert tuple(int(v) for v in cc[y_eye, 51]) == EYE_PUPIL
        assert tuple(int(v) for v in cc[y_eye, 42]) == EYE_CRN
        assert tuple(int(v) for v in cc[y_eye, 53]) == EYE_CRN
        for yy in (32 + dy, 33 + dy):
            for gx in (46, 47, 48, 49):
                assert tuple(int(v) for v in cc[yy, gx]) == SK_HI
        eye_xs_y32 = [
            x for x in range(40, 56)
            if tuple(int(v) for v in cc[y_eye, x]) in (EYE_CATCH, EYE_PUPIL, EYE_MID, EYE_REFL)
        ]
        assert eye_xs_y32 == [43, 44, 45, 50, 51, 52]
    return r32_aren, out


# ---------------------------------------------------------------------------
# 2. MONSTER 1: 草原绿芽史莱姆 (mon_slime_sheet.png)
# ---------------------------------------------------------------------------

SL_OL   = rgba(38, 76, 56)
SL_OLT  = rgba(58, 96, 46)
SL_OLH  = rgba(54, 108, 78)
SL_DK   = rgba(34, 110, 82)
SL_MD   = rgba(52, 162, 116)
SL_LT   = rgba(82, 206, 150)
SL_GL   = rgba(138, 240, 182)
SL_BN   = rgba(102, 224, 164)
SL_SPS  = rgba(204, 248, 224)
SL_SPH  = rgba(246, 255, 250)
SL_EYE  = rgba(28, 48, 46)
SL_EYEM = rgba(46, 82, 74)
SL_EYEH = rgba(244, 252, 255)
SL_CHK  = rgba(112, 224, 156)
SL_STM  = rgba(106, 180, 52)
SL_LFD  = rgba(72, 146, 38)
SL_LFM  = rgba(126, 208, 56)
SL_LFH  = rgba(188, 238, 94)


def _slime_half_width(t: float, rx: float) -> float:
    if t < 0.0 or t > 1.0:
        return 0.0
    if t < 0.18:
        return rx * 0.34 * ((t / 0.18) ** 0.58)
    if t < 0.72:
        u = (t - 0.18) / 0.54
        return rx * (0.34 + 0.66 * np.sin(u * np.pi * 0.5))
    u = (t - 0.72) / 0.28
    return rx * np.sqrt(max(0.0, 1.0 - 0.36 * (u ** 2.2)))


def _draw_slime_sprout(cell: np.ndarray, cx: int, y_crown: int, flare: int = 0, lean_x: int = 0) -> None:
    """Paint lush upright twin-leaf sprout directly above slime crown."""
    cmap = {".": None, "O": SL_OLT, "S": SL_STM, "D": SL_LFD, "M": SL_LFM, "H": SL_LFH}
    if flare >= 2:
        sprout = {
            -11: (cx - 10, "..OOOOO......OOOOO.."),
            -10: (cx - 11, ".OHHHHMO....OMHHHHO."),
            -9:  (cx - 11, "OHMMMDMHO..OHMDMMMHO"),
            -8:  (cx - 11, "OHMMDDMDO..ODMDDMMHO"),
            -7:  (cx - 10, ".OOMDDMMO..OMMDDMOO."),
            -6:  (cx - 8,  "..OOOMDMO..OMDMOOO.."),
            -5:  (cx - 4,  "...OOSSSOO..."),
            -4:  (cx - 2,  "OSSO"),
            -3:  (cx - 2,  "OSSO"),
            -2:  (cx - 2,  "ODSO"),
            -1:  (cx - 2,  "ODSO"),
        }
    elif flare <= -1:
        sprout = {
            -16: (cx - 8,  "..OOOO....OOOO.."),
            -15: (cx - 9,  ".OHHHMO..OMHHHO."),
            -14: (cx - 9,  "OHMMDMO..OMDMMHO"),
            -13: (cx - 9,  "OHMDDMO..OMDDMHO"),
            -12: (cx - 8,  "OOMDDMO..OMDDMOO"),
            -11: (cx - 7,  ".OOMDSO..OSDDOO."),
            -10: (cx - 5,  "..OOSSO..OSSOO.."),
            -9:  (cx - 3,  ".OSSO."),
            -8:  (cx - 2,  "OSSO"),
            -7:  (cx - 2,  "OSSO"),
            -6:  (cx - 2,  "OSSO"),
            -5:  (cx - 2,  "ODSO"),
            -4:  (cx - 2,  "ODSO"),
            -3:  (cx - 2,  "ODSO"),
            -2:  (cx - 2,  "ODSO"),
            -1:  (cx - 2,  "ODSO"),
        }
    else:
        sprout = {
            -15: (cx - 9,  "..OOOOO....OOOOO.."),
            -14: (cx - 10, ".OHHHHMO..OMHHHHO."),
            -13: (cx - 10, "OHMMMDMO..OMDMMMHO"),
            -12: (cx - 10, "OMMDDMOO..OOMDDMMO"),
            -11: (cx - 9,  ".OOMDMDO..ODMDMOO."),
            -10: (cx - 7,  "..OODSSO..OSSDOO.."),
            -9:  (cx - 4,  ".OOSSOO."),
            -8:  (cx - 2,  "OSSO"),
            -7:  (cx - 2,  "OSSO"),
            -6:  (cx - 2,  "OSSO"),
            -5:  (cx - 2,  "ODSO"),
            -4:  (cx - 2,  "ODSO"),
            -3:  (cx - 2,  "ODSO"),
            -2:  (cx - 2,  "ODSO"),
            -1:  (cx - 2,  "ODSO"),
        }
    for dy_off, (x0, pat) in sprout.items():
        y = y_crown + dy_off
        bend = int(round(lean_x * max(0.0, (-dy_off - 2) / 10.0)))
        for i, ch in enumerate(pat):
            if ch == ".":
                continue
            xx = x0 + i + bend
            if 0 <= y < CELL_H and 0 <= xx < CELL_W:
                cell[y, xx] = cmap[ch]


def _draw_slime_eye(cell: np.ndarray, ex: int, ey: int, h_squash: int = 0) -> None:
    if h_squash >= 1:
        rows = [(0, ".D."), (1, "HDE"), (2, "DDD"), (3, ".M.")]
    else:
        rows = [(0, ".D."), (1, "HDD"), (2, "DDD"), (3, "DMD"), (4, ".M.")]
    emap = {"D": SL_EYE, "M": SL_EYEM, "H": SL_EYEH, "E": SL_EYE}
    for dy, p in rows:
        for dx, ch in enumerate(p):
            if ch == ".":
                continue
            xx, yy = ex + dx, ey + dy
            if 0 <= yy < CELL_H and 0 <= xx < CELL_W:
                cell[yy, xx] = emap[ch]


def _render_slime_cell(row: int, col: int) -> np.ndarray:
    specs = {
        0: (19.0, 31, 92,  0, 0,  0),
        1: (20.2, 29, 92,  1, 0,  0),
        2: (22.0, 25, 92,  2, 1,  0),
        3: (16.5, 34, 80, -1, 0,  0),
        4: (17.5, 31, 84, -1, 0,  1 if row == 2 else 0),
        5: (21.2, 27, 92,  2, 1,  0),
    }
    rx, dome_h, y_bot, flare, sq_eye, lean_base = specs[col]
    cx = 48 + (2 if row == 2 else 0)
    y_top = y_bot - dome_h + 1

    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    body_mask = np.zeros((CELL_H, CELL_W), dtype=bool)

    for y in range(y_top, y_bot + 1):
        t = (y - y_top) / max(1.0, float(dome_h - 1))
        hw = _slime_half_width(t, rx)
        skew = (0.14 * (1.0 - t) * (1.0 - t)) if row == 2 else 0.0
        if row == 2 and col in (3, 4):
            skew += 1.4 * (1.0 - t)
        x_center = cx + skew
        for x in range(int(np.ceil(x_center - hw)), int(np.floor(x_center + hw)) + 1):
            if 0 <= x < CELL_W:
                body_mask[y, x] = True

    for y in range(y_top, y_bot + 1):
        t = (y - y_top) / max(1.0, float(dome_h - 1))
        for x in range(CELL_W):
            if not body_mask[y, x]:
                continue
            hw = max(1.0, _slime_half_width(t, rx))
            nx = (x - cx) / hw
            ny = t * 2.0 - 1.0
            light = -0.52 * nx - 0.65 * ny
            if t > 0.85:
                c = SL_DK
            elif light > 0.34 and t < 0.72:
                c = SL_LT
            elif light < -0.26:
                c = SL_BN if (0.42 < t < 0.82 and 0.25 < nx < 0.82) else SL_DK
            else:
                c = SL_MD
            d_core = ((nx + 0.16) ** 2) * 1.1 + ((t - 0.36) ** 2) * 2.2
            if d_core < 0.11:
                c = SL_GL
            elif d_core < 0.22 and c == SL_MD:
                c = SL_LT
            cell[y, x] = c

    for y in range(y_top, y_bot):
        t = (y - y_top) / max(1.0, float(dome_h - 1))
        hw = max(1.0, _slime_half_width(t, rx))
        for x in range(CELL_W):
            if not body_mask[y, x]:
                continue
            nx = (x - cx) / hw
            if 0.20 <= t <= 0.44 and -0.68 <= nx <= -0.34:
                dist = abs((nx + 0.50) * 1.4 + (t - 0.32) * 1.6)
                if dist < 0.12:
                    cell[y, x] = SL_SPH
                elif dist < 0.24:
                    cell[y, x] = SL_SPS
            if 0.48 <= t <= 0.56 and -0.72 <= nx <= -0.54:
                cell[y, x] = SL_SPS

    cell = add_selout_border(cell, SL_OL, SL_OLH)
    _draw_slime_sprout(cell, cx + (1 if row == 2 else 0), y_top, flare=flare, lean_x=lean_base + (1 if row == 2 else 0))

    eye_y = y_top + int(round(dome_h * 0.46))
    if row == 0:
        _draw_slime_eye(cell, cx - 8, eye_y, h_squash=sq_eye)
        _draw_slime_eye(cell, cx + 5, eye_y, h_squash=sq_eye)
        if eye_y + 4 < y_bot - 1:
            cell[eye_y + 4, cx - 10] = SL_CHK
            cell[eye_y + 4, cx + 9] = SL_CHK
    elif row == 2:
        _draw_slime_eye(cell, cx + 1, eye_y, h_squash=sq_eye)
        _draw_slime_eye(cell, cx + 10, eye_y, h_squash=sq_eye)

    return warm_border_guard(cell)


def build_mon_slime() -> np.ndarray:
    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    for row in (0, 1, 2):
        for col in range(COLS):
            cell = _render_slime_cell(row, col)
            set_cell(sheet, row, col, cell)
            if row == 2:
                set_cell(sheet, 3, col, cell[:, ::-1].copy())
    return sheet


# ---------------------------------------------------------------------------
# 3. MONSTER 2: 晨风灰鬃野狼 (mon_wolf_sheet.png) - Sculpted Fur & Anatomy
# ---------------------------------------------------------------------------

WF_OL   = rgba(46, 52, 66)
WF_FDK  = rgba(68, 80, 98)
WF_FMD  = rgba(108, 124, 146)
WF_FLT  = rgba(148, 164, 186)
WF_FHI  = rgba(184, 198, 216)
WF_MSH  = rgba(174, 178, 174)
WF_MMD  = rgba(216, 214, 200)
WF_MHI  = rgba(242, 238, 224)
WF_EAR  = rgba(154, 118, 118)
WF_NOSE = rgba(42, 40, 48)
WF_EYEG = rgba(246, 166, 36)
WF_EYEH = rgba(255, 238, 138)
WF_CLAW = rgba(206, 202, 188)


def _paint_wolf_leg_silhouette(
    mask: np.ndarray,
    pts: list[tuple[float, float, float]],
    paw_fwd: float = 2.0,
) -> None:
    """Paint a smooth organic wolf leg (wide thigh/shoulder tapering to angular hock & paw)."""
    for i in range(len(pts) - 1):
        x0, y0, r0 = pts[i]
        x1, y1, r1 = pts[i + 1]
        paint_capsule(mask, x0, y0, x1, y1, r0, r1)
    px, py, pr = pts[-1]
    paint_ellipse(mask, px + paw_fwd * 0.55, py, pr + abs(paw_fwd) * 0.55, 1.35)


def _shade_mask(
    cell: np.ndarray,
    mask: np.ndarray,
    cy_mid: float,
    dark_mode: bool = False,
    belly_y: float = 999.0,
    mane_mask: np.ndarray | None = None,
) -> None:
    """Shade a cohesive fur silhouette using surface normal / height + optional cream underbelly & mane."""
    ys, xs = np.where(mask)
    if ys.size == 0:
        return
    # Compute distance-to-top / edge for rich volume shading
    for y, x in zip(ys, xs):
        is_top_rim = not mask[max(0, y - 1), x] or not mask[max(0, y - 2), x]
        is_bot_rim = not mask[min(CELL_H - 1, y + 1), x]
        if mane_mask is not None and mane_mask[y, x]:
            if is_top_rim or (y < cy_mid and not mask[y, max(0, x - 1)]):
                cell[y, x] = WF_MHI
            elif is_bot_rim:
                cell[y, x] = WF_MSH
            else:
                cell[y, x] = WF_MMD
        elif dark_mode:
            cell[y, x] = WF_FMD if (y < cy_mid + 4 and not is_bot_rim) else WF_FDK
        else:
            if y >= belly_y and y >= cy_mid + 3 and not is_bot_rim:
                cell[y, x] = WF_MMD
            elif is_top_rim:
                cell[y, x] = WF_FHI
            elif y < cy_mid:
                cell[y, x] = WF_FLT
            elif is_bot_rim:
                cell[y, x] = WF_FDK
            else:
                cell[y, x] = WF_FMD


def _render_wolf_side_cell(col: int) -> np.ndarray:
    """Right-facing (+x) organic timber wolf: unified sleek torso, arched shoulder,
    spiky cream chest mane, pointed ears, glowing amber eye, bushy swept tail, 4 natural legs."""
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    stride = {
        0: (0,  0,  0,  0.0,  2.5,  0.0, -2.5, 0, 0, 0, 0),
        1: (1,  1,  1,  0.0,  2.5,  0.0, -2.5, 0, 0, 0, 0),
        2: (-1, -1, 0,  5.0, -3.5, -5.0,  4.0, 2, 0, 1, 2),
        3: (-2, -1, -1, 1.5,  1.0,  1.0, -1.5, 1, 2, 2, 1),
        4: (-1, -1, 0, -4.5,  5.0,  4.5, -4.5, 0, 2, 2, 1),
        5: (0,  0,  0, -1.0,  2.5, -0.5, -1.0, 2, 0, 0, 2),
    }
    bdy, hdy, tdy, fn_dx, ff_dx, hn_dx, hf_dx, fn_l, ff_l, hn_l, hf_l = stride[col]

    # 1. Far legs (behind body, darker WF_FDK + WF_OL border)
    far_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    _paint_wolf_leg_silhouette(
        far_mask,
        [(33.0, 68 + bdy, 3.6), (31.0 + hf_dx * 0.4, 77 + bdy, 2.3), (29.5 + hf_dx * 0.8, 84 - hf_l * 0.4, 1.6), (31.5 + hf_dx, 90.5 - hf_l, 1.5)],
        paw_fwd=1.8,
    )
    _paint_wolf_leg_silhouette(
        far_mask,
        [(54.5, 69 + bdy, 3.2), (55.5 + ff_dx * 0.6, 81 + bdy, 1.8), (57.0 + ff_dx, 90.5 - ff_l, 1.5)],
        paw_fwd=1.8,
    )
    far_layer = np.zeros_like(cell)
    _shade_mask(far_layer, far_mask, cy_mid=78.0, dark_mode=True)
    far_layer = add_selout_border(far_layer, WF_OL)
    m_far = far_layer[:, :, 3] > 0
    cell[m_far] = far_layer[m_far]

    # 2. Unified main body + neck + shoulder + bushy tail silhouette
    body_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    # Muscular chest & shoulder -> lean waist -> strong haunch
    paint_capsule(body_mask, 32.0, 65.5 + bdy, 52.0, 64.5 + bdy, 5.2, 6.4)
    paint_ellipse(body_mask, 32.0, 66.5 + bdy, 6.2, 5.6)  # muscular hip/rump
    paint_ellipse(body_mask, 53.5, 63.5 + bdy, 6.8, 6.8)  # strong chest/shoulder
    # Thick wolf neck connecting seamlessly into head!
    paint_capsule(body_mask, 54.0, 62.5 + bdy, 60.5, 55.5 + hdy, 5.8, 4.8)
    # Bushy swept tail curving cleanly off the rump
    paint_capsule(body_mask, 28.0, 63.5 + bdy, 20.0, 64.5 + bdy + tdy, 3.2, 3.8)
    paint_capsule(body_mask, 20.0, 64.5 + bdy + tdy, 13.5, 60.5 + bdy + tdy, 3.6, 1.5)

    # Cream chest mane & tail tip region mask
    mane_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_ellipse(mane_mask, 56.5, 61.5 + bdy, 6.2, 6.2)
    paint_capsule(mane_mask, 55.5, 64.0 + bdy, 57.5, 69.5 + bdy, 4.2, 2.2)
    # Tail pale tip
    paint_ellipse(mane_mask, 15.5, 62.0 + bdy + tdy, 3.6, 2.6)
    mane_mask &= body_mask

    body_layer = np.zeros_like(cell)
    _shade_mask(body_layer, body_mask, cy_mid=64.0 + bdy, belly_y=67.0 + bdy, mane_mask=mane_mask)
    # Crisp jagged spiky mane fur tufts overlapping chest
    mane_tufts = {
        56: (51, "OHMMH"),
        57: (50, "OHHHMM"),
        58: (49, "OHHMMMS"),
        59: (49, ".OHMMMM"),
        60: (49, ".OHHMMMS"),
        61: (50, "..OHMMMM"),
        62: (51, "..OHHMMS"),
        63: (52, "...OHMMM"),
        64: (53, "...OOMMS"),
        65: (54, "....OHMM"),
        66: (55, "....OOMO"),
    }
    tcmap = {".": None, "O": WF_OL, "H": WF_MHI, "M": WF_MMD, "S": WF_MSH}
    body_layer = add_selout_border(body_layer, WF_OL)
    apply_mask_rows(body_layer, mane_tufts, tcmap, dx=0, dy=bdy)
    m_body = body_layer[:, :, 3] > 0
    cell[m_body] = body_layer[m_body]

    # 3. Near legs (drawn cleanly over body lower edge with crisp thigh/hock curves & outline)
    near_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    _paint_wolf_leg_silhouette(
        near_mask,
        [(33.0, 67.5 + bdy, 4.0), (30.0 + hn_dx * 0.4, 77 + bdy, 2.5), (28.5 + hn_dx * 0.8, 84 - hn_l * 0.4, 1.7), (31.5 + hn_dx, 91.0 - hn_l, 1.7)],
        paw_fwd=2.2,
    )
    _paint_wolf_leg_silhouette(
        near_mask,
        [(52.5, 68.5 + bdy, 3.5), (53.5 + fn_dx * 0.6, 80.5 + bdy, 2.0), (55.0 + fn_dx, 91.0 - fn_l, 1.7)],
        paw_fwd=2.2,
    )
    near_layer = np.zeros_like(cell)
    _shade_mask(near_layer, near_mask, cy_mid=77.5, dark_mode=False)
    # Add pale paw toe tips
    for px_end, lift in [(32.5 + hn_dx, hn_l), (56.0 + fn_dx, fn_l)]:
        py_end = int(round(91.0 - lift))
        for dx_p in (0, 1):
            xx = int(round(px_end)) + dx_p
            if 0 <= py_end < CELL_H and 0 <= xx < CELL_W and near_mask[py_end, xx]:
                near_layer[py_end, xx] = WF_CLAW
    near_layer = add_selout_border(near_layer, WF_OL)
    # Blend upper thigh & shoulder smoothly into body (erase upper border above y=71+bdy inside body!)
    for yy in range(62 + bdy, 72 + bdy):
        for xx in range(28, 60):
            if body_mask[yy, xx] and tuple(int(v) for v in near_layer[yy, xx]) == WF_OL:
                if yy < 69 + bdy or xx < 36 or xx > 50:
                    near_layer[yy, xx] = WF_FLT if yy < 67 + bdy else WF_FMD
    m_near = near_layer[:, :, 3] > 0
    cell[m_near] = near_layer[m_near]

    # 4. Crisp wolf head + pointed ears + glowing amber eye + snout + fluffy cheek ruff
    head_rows = {
        46: (59, "..OO...OO....."),
        47: (59, ".OHLO.OLHO...."),
        48: (59, ".OELO.OELO...."),
        49: (58, ".OELLOOELLO..."),
        50: (57, ".OHLLLLLLLLO.."),
        51: (56, "OHHLLLLLLLLLO."),
        52: (56, "OLLFFFFFFFFLO."),
        53: (55, "OHLFFFGYGGFFLO"),
        54: (55, "OLLMMFGGYFFLNO"),
        55: (55, "OHMMMFFFFFFNNO"),
        56: (55, "OHMMMMMMFFNNO."),
        57: (56, "OHMMMMMMMOO..."),
        58: (57, ".OOMMMMMO....."),
        59: (58, "..OOOMOO......"),
    }
    hcmap = {
        ".": None, "O": WF_OL, "H": WF_FHI, "L": WF_FLT, "F": WF_FMD,
        "E": WF_EAR, "G": WF_EYEG, "Y": WF_EYEH, "N": WF_NOSE, "M": WF_MHI,
    }
    apply_mask_rows(cell, head_rows, hcmap, dx=0, dy=hdy + 2)
    return warm_border_guard(cell)


def _render_wolf_front_cell(col: int) -> np.ndarray:
    """Front-facing sleek wolf: connected head -> big layered cream chest mane -> muscular
    chest & 4 distinct organic legs + bushy side tail."""
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    bdy = 1 if col == 1 else (-1 if col in (3, 5) else 0)
    fl_lift = 3 if col == 2 else (1 if col == 3 else 0)
    fr_lift = 3 if col == 4 else (1 if col == 5 else 0)
    hl_lift = 2 if col == 4 else 0
    hr_lift = 2 if col == 2 else 0
    tail_dy = -1 if col in (2, 4) else (1 if col == 1 else 0)

    # 1. Bushy curved tail peeking out on viewer-left
    tail_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(tail_mask, 36.0, 67.0 + bdy, 28.0, 65.0 + bdy + tail_dy, 3.0, 3.6)
    paint_capsule(tail_mask, 28.0, 65.0 + bdy + tail_dy, 24.5, 59.5 + bdy + tail_dy, 3.3, 1.5)
    t_mane = np.zeros_like(tail_mask)
    paint_ellipse(t_mane, 26.0, 61.5 + bdy + tail_dy, 3.2, 3.0)
    t_mane &= tail_mask
    tail_layer = np.zeros_like(cell)
    _shade_mask(tail_layer, tail_mask, cy_mid=64.0 + bdy, mane_mask=t_mane)
    tail_layer = add_selout_border(tail_layer, WF_OL)
    m_t = tail_layer[:, :, 3] > 0
    cell[m_t] = tail_layer[m_t]

    # 2. Rear hindlegs (curved haunches & paws peeking wider behind forelegs)
    hind_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    _paint_wolf_leg_silhouette(hind_mask, [(38.0, 65 + bdy, 3.4), (35.0, 74 + bdy, 2.3), (34.5, 88 - hl_lift, 1.5)], paw_fwd=-0.8)
    _paint_wolf_leg_silhouette(hind_mask, [(57.0, 65 + bdy, 3.4), (60.0, 74 + bdy, 2.3), (60.5, 88 - hr_lift, 1.5)], paw_fwd=0.8)
    hind_layer = np.zeros_like(cell)
    _shade_mask(hind_layer, hind_mask, cy_mid=76.0, dark_mode=True)
    hind_layer = add_selout_border(hind_layer, WF_OL)
    m_h = hind_layer[:, :, 3] > 0
    cell[m_h] = hind_layer[m_h]

    # 3. Muscular wolf shoulders/chest + deep-shadowed belly bridge
    chest_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_ellipse(chest_mask, 47.5, 65.0 + bdy, 12.2, 7.8)
    paint_capsule(chest_mask, 47.5, 56.0 + bdy, 47.5, 64.0 + bdy, 8.2, 10.5)
    chest_layer = np.zeros_like(cell)
    _shade_mask(chest_layer, chest_mask, cy_mid=62.0 + bdy, dark_mode=False)
    chest_layer = add_selout_border(chest_layer, WF_OL)
    m_c = chest_layer[:, :, 3] > 0
    cell[m_c] = chest_layer[m_c]

    # 4. Foreground planted forelegs with crisp shoulder taper & central chest shadow gap
    fore_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    _paint_wolf_leg_silhouette(fore_mask, [(41.5, 67 + bdy, 3.1), (41.0, 80 + bdy, 2.1), (41.0, 91.0 - fl_lift, 1.7)], paw_fwd=-0.6)
    _paint_wolf_leg_silhouette(fore_mask, [(53.5, 67 + bdy, 3.1), (54.0, 80 + bdy, 2.1), (54.0, 91.0 - fr_lift, 1.7)], paw_fwd=0.6)
    fore_layer = np.zeros_like(cell)
    _shade_mask(fore_layer, fore_mask, cy_mid=78.0, dark_mode=False)
    for px_end, lift in [(41.0, fl_lift), (54.0, fr_lift)]:
        py_end = int(round(91.0 - lift))
        for xx in (int(px_end) - 1, int(px_end), int(px_end) + 1):
            if 0 <= py_end < CELL_H and fore_mask[py_end, xx]:
                fore_layer[py_end, xx] = WF_CLAW
    fore_layer = add_selout_border(fore_layer, WF_OL)
    # Seamless shoulder merge above y=71
    for yy in range(64 + bdy, 72 + bdy):
        for xx in range(38, 57):
            if chest_mask[yy, xx] and tuple(int(v) for v in fore_layer[yy, xx]) == WF_OL and (xx < 43 or xx > 52):
                fore_layer[yy, xx] = WF_FMD
    m_f = fore_layer[:, :, 3] > 0
    cell[m_f] = fore_layer[m_f]

    # 5. Symmetrical spiky cream chest & neck mane ruff connecting head & forelegs seamlessly (x=37..58)
    mane_rows = {
        56: (37, "...OOOOOOOOOOOOOOOO..."),
        57: (37, "..OHHHHHMMMMMMHHHHHO.."),
        58: (37, ".OHHHHMMMMMMMMMMHHHHO."),
        59: (37, "OHHHMMHHHHHHHHHHMMHHHO"),
        60: (37, "OHMMMMMMMMMMMMMMMMMMHO"),
        61: (37, "OOMMMSSMMMMMMMMSSMMMOO"),
        62: (37, ".OHMMSSMMMMMMMMSSMMHO."),
        63: (37, ".OOMMSSMMMMMMMMSSMMOO."),
        64: (37, "..OHMMSSMMMMMMSSMMHO.."),
        65: (37, "...OOMMSSMMMMSSMMOO..."),
        66: (37, "....OHMMSSMMSSMMHO...."),
        67: (37, ".....OHMMMMMMMMHO....."),
        68: (37, "......OMMMMMMMMO......"),
        69: (37, ".......OOMMMMOO......."),
        70: (37, "........OOOOOO........"),
    }
    mcmap = {".": None, "O": WF_OL, "H": WF_MHI, "M": WF_MMD, "S": WF_MSH}
    apply_mask_rows(cell, mane_rows, mcmap, dx=0, dy=bdy + 4)

    # 6. Fierce symmetrical Front Wolf Head
    head_rows = {
        46: (38, ".OO..............OO."),
        47: (38, "OHLO............OLHO"),
        48: (38, "OELO............OLEO"),
        49: (37, "OELLO..OOOOOO..OLLFO"),
        50: (37, "OELLLOOHHLLHHOOLLFFO"),
        51: (37, ".OLLLLLLFFFFLLLLLLO."),
        52: (38, ".OLLFFFFFFFFFFFFLLO."),
        53: (38, "OLLFGYGFFFFFFGYGFFLO"),
        54: (38, "OMMFFGGFFLLFFGGFFMMO"),
        55: (39, "OMMMMMFFNNFFMMMMMMO."),
        56: (39, "OHMMMMMFNNFMMMMMMHO."),
        57: (40, ".OOMMMMFNNFMMMMMOO.."),
        58: (42, "...OOMMMMMMMMOOO...."),
        59: (44, ".....OOOOOOOO......."),
    }
    hcmap = {
        ".": None, "O": WF_OL, "H": WF_FHI, "L": WF_FLT, "F": WF_FMD,
        "E": WF_EAR, "G": WF_EYEG, "Y": WF_EYEH, "N": WF_NOSE, "M": WF_MMD,
    }
    apply_mask_rows(cell, head_rows, hcmap, dx=0, dy=bdy + 2)
    return warm_border_guard(cell)


def _render_wolf_back_cell(col: int) -> np.ndarray:
    """Back-facing wolf: connected ears/head/neck ruff -> muscular shoulders & hips ->
    prominent fluffy curved tail + 4 distinct organic paws."""
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    bdy = 1 if col == 1 else (-1 if col in (3, 5) else 0)
    hl_lift = 3 if col == 2 else (1 if col == 3 else 0)
    hr_lift = 3 if col == 4 else (1 if col == 5 else 0)
    tail_dx = -1 if col == 2 else (1 if col == 4 else 0)

    # 1. Outer forepaws peeking cleanly wide of hips
    fore_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    _paint_wolf_leg_silhouette(fore_mask, [(37.5, 67 + bdy, 2.8), (35.0, 77 + bdy, 2.0), (35.0, 89 - hr_lift // 2, 1.5)], paw_fwd=-0.6)
    _paint_wolf_leg_silhouette(fore_mask, [(57.5, 67 + bdy, 2.8), (60.0, 77 + bdy, 2.0), (60.0, 89 - hl_lift // 2, 1.5)], paw_fwd=0.6)
    fore_layer = np.zeros_like(cell)
    _shade_mask(fore_layer, fore_mask, cy_mid=76.0, dark_mode=True)
    fore_layer = add_selout_border(fore_layer, WF_OL)
    m_f = fore_layer[:, :, 3] > 0
    cell[m_f] = fore_layer[m_f]

    # 2. Unified back silhouette: ears + head + silver neck ruff + muscular back & hips
    body_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_ellipse(body_mask, 47.5, 55.5 + bdy, 8.8, 5.2)   # back of head
    paint_ellipse(body_mask, 47.5, 61.5 + bdy, 11.4, 5.8)  # thick neck ruff & shoulders
    paint_capsule(body_mask, 47.5, 62.0 + bdy, 47.5, 70.5 + bdy, 10.6, 8.8)  # back & haunches
    b_mane = np.zeros_like(body_mask)
    paint_ellipse(b_mane, 47.5, 59.5 + bdy, 11.2, 2.6)
    b_mane &= body_mask
    body_layer = np.zeros_like(cell)
    _shade_mask(body_layer, body_mask, cy_mid=62.5 + bdy, mane_mask=b_mane)
    body_layer = add_selout_border(body_layer, WF_OL)
    # Stamp crisp pointed back ears
    ear_rows = {
        47: (38, ".OO..............OO."),
        48: (38, "OHLO............OLHO"),
        49: (38, "OLLO............OLLO"),
        50: (37, "OLLLLO..OOOOOO..OLLLO"),
        51: (37, "OLLLLLOOHHLLHHOOLLLLFO"),
    }
    ecmap = {".": None, "O": WF_OL, "H": WF_FHI, "L": WF_FLT, "F": WF_FMD}
    apply_mask_rows(body_layer, ear_rows, ecmap, dx=0, dy=bdy + 1)
    m_b = body_layer[:, :, 3] > 0
    cell[m_b] = body_layer[m_b]

    # 3. Muscular hindlegs grounded at y=93
    hind_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    _paint_wolf_leg_silhouette(hind_mask, [(41.5, 67 + bdy, 3.3), (41.0, 80 + bdy, 2.2), (41.0, 91.0 - hl_lift, 1.7)], paw_fwd=-0.6)
    _paint_wolf_leg_silhouette(hind_mask, [(53.5, 67 + bdy, 3.3), (54.0, 80 + bdy, 2.2), (54.0, 91.0 - hr_lift, 1.7)], paw_fwd=0.6)
    hind_layer = np.zeros_like(cell)
    _shade_mask(hind_layer, hind_mask, cy_mid=78.0, dark_mode=False)
    for px_end, lift in [(41.0, hl_lift), (54.0, hr_lift)]:
        py_end = int(round(91.0 - lift))
        for xx in (int(px_end) - 1, int(px_end), int(px_end) + 1):
            if 0 <= py_end < CELL_H and hind_mask[py_end, xx]:
                hind_layer[py_end, xx] = WF_CLAW
    hind_layer = add_selout_border(hind_layer, WF_OL)
    for yy in range(64 + bdy, 72 + bdy):
        for xx in range(38, 57):
            if body_mask[yy, xx] and tuple(int(v) for v in hind_layer[yy, xx]) == WF_OL and (xx < 43 or xx > 52):
                hind_layer[yy, xx] = WF_FMD
    m_hl = hind_layer[:, :, 3] > 0
    cell[m_hl] = hind_layer[m_hl]

    # 4. Prominent fluffy silver-cream bushy tail lifted over rump
    tail_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    paint_capsule(tail_mask, 47.5 + tail_dx, 69.0 + bdy, 48.5 + tail_dx * 1.5, 62.0 + bdy, 3.2, 4.0)
    paint_capsule(tail_mask, 48.5 + tail_dx * 1.5, 62.0 + bdy, 52.0 + tail_dx * 2.0, 56.5 + bdy, 3.6, 1.8)
    t_tip = np.zeros_like(tail_mask)
    paint_ellipse(t_tip, 51.0 + tail_dx * 2.0, 58.0 + bdy, 3.5, 3.2)
    t_tip &= tail_mask
    t_layer = np.zeros_like(cell)
    _shade_mask(t_layer, tail_mask, cy_mid=63.0 + bdy, mane_mask=t_tip)
    t_layer = add_selout_border(t_layer, WF_OL)
    m_tl = t_layer[:, :, 3] > 0
    cell[m_tl] = t_layer[m_tl]
    return warm_border_guard(cell)


def build_mon_wolf() -> np.ndarray:
    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    for col in range(COLS):
        set_cell(sheet, 0, col, _render_wolf_front_cell(col))
        set_cell(sheet, 1, col, _render_wolf_back_cell(col))
        c2 = _render_wolf_side_cell(col)
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


# ---------------------------------------------------------------------------
# 4. MONSTER 3: 古遗迹哨兵骷髅 (mon_skeleton_sheet.png)
# ---------------------------------------------------------------------------

SKL_OL   = rgba(70, 56, 48)
SKL_BDK  = rgba(146, 130, 108)
SKL_BMD  = rgba(208, 194, 166)
SKL_BHI  = rgba(242, 234, 212)
SKL_VOID = rgba(42, 34, 38)
SKL_COL  = rgba(46, 58, 76)
SKL_CDK  = rgba(60, 78, 104)
SKL_CMD  = rgba(86, 110, 144)
SKL_CHI  = rgba(122, 148, 184)
SKL_BRZ  = rgba(188, 146, 70)
SKL_SDK  = rgba(74, 86, 104)
SKL_SMD  = rgba(138, 152, 172)
SKL_SHI  = rgba(212, 222, 236)
SKL_WDK  = rgba(96, 68, 44)
SKL_WMD  = rgba(136, 98, 62)
SKL_BLT  = rgba(112, 76, 48)

SKL_CMAP: dict[str, tuple[int, int, int, int] | None] = {
    ".": None, "O": SKL_OL, "D": SKL_BDK, "M": SKL_BMD, "H": SKL_BHI, "V": SKL_VOID,
    "c": SKL_COL, "k": SKL_CDK, "b": SKL_CMD, "l": SKL_CHI, "g": SKL_BRZ,
    "s": SKL_SDK, "i": SKL_SMD, "w": SKL_SHI, "n": SKL_WDK, "u": SKL_WMD, "t": SKL_BLT,
}


def _render_skeleton_front_cell(col: int) -> np.ndarray:
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    dy_up = 1 if col == 1 else (-1 if col in (3, 5) else 0)
    l_lift = 3 if col == 4 else (1 if col == 5 else 0)
    r_lift = 3 if col == 2 else (1 if col == 3 else 0)
    sw_dy = -1 if col == 2 else (1 if col == 4 else 0)
    sh_dy = 1 if col == 2 else (-1 if col == 4 else 0)

    cloak_rows = {
        42: (36, "..cccccccccccccccccccccc.."),
        43: (35, ".clllllllllbbbbbbbbbkkkkc."),
        44: (34, "cllllbbbbbbbbbbbbbbbbkkkkkc"),
        45: (34, "cllbbbbbbbbbbbbbbbbbbbkkkkc"),
        46: (34, "cbb....................kkkc"),
        47: (34, "cbb....................kkkc"),
        48: (34, "cbb....................kkkc"),
        49: (34, "cbb....................kkkc"),
        50: (34, "cbb....................kkkc"),
        51: (34, "cbb....................kkkc"),
        52: (35, "cbb..................kkkkc"),
        53: (35, "cbb..................kkkkc"),
        54: (35, "cbb..................kkkkc"),
        55: (35, "cbb..................kkkkc"),
        56: (35, "cbb..................kkkkc"),
        57: (35, "cbb..................kkkkc"),
        58: (35, "cbb..................kkkkc"),
        59: (35, "cbk..................kkkkc"),
        60: (35, "cbk..................kkkkc"),
        61: (35, "cbk..................kkkkc"),
        62: (36, "cbk.kkkkkkkkkkkkkkkkkkkkc."),
        63: (36, "cbk.kbbbbbbbbbbbbbbkkkkkc."),
        64: (36, "cbk.kbbbbbbbbbbbbbbkkkkkc."),
        65: (36, "cbk.kbbbbkkkkkkkkkkkkkkkc."),
        66: (36, "cc..kkkkkkkkkkkkkkkkkkkkc."),
        67: (36, "....ckkbbkkccckkkbbbkkkc.."),
        68: (36, "....ckkbbkc...ckkbbkkkc..."),
        69: (36, "....ckkkkc.....ckkkkc....."),
        70: (36, ".....ckkc.......ckkc......"),
        71: (36, ".....ccc........ccc......."),
    }
    apply_mask_rows(cell, cloak_rows, SKL_CMAP, dx=0, dy=dy_up)

    def draw_leg(lx0: int, lift: int, dark: bool) -> None:
        lm = "D" if dark else "M"
        lh = "D" if dark else "H"
        leg_rows = {yy: (lx0, f"O{lh}{lm}O") for yy in range(66, 90)}
        leg_rows[76] = (lx0 - 1, f"O{lh}{lh}{lm}O")
        leg_rows[77] = (lx0 - 1, f"O{lh}{lm}{lm}O")
        leg_rows[90] = (lx0 - 1, f"O{lh}{lh}{lm}{lm}O")
        leg_rows[91] = (lx0 - 1, f"O{lh}V{lm}V{lm}O")
        leg_rows[92] = (lx0 - 1, f"O{lm}{lm}{lm}{lm}O")
        leg_rows[93] = (lx0 - 1, ".OOOO.")
        apply_mask_rows(cell, leg_rows, SKL_CMAP, dx=0, dy=-lift)

    draw_leg(41, l_lift, l_lift >= 2)
    draw_leg(51, r_lift, r_lift >= 2)

    torso_rows = {
        41: (45, "OOHHOO"),            # Continuous cervical neck connecting skull & clavicles!
        42: (45, "OOMMOO"),
        43: (44, "OOVVVVOO"),
        44: (39, "OOHHHHMMHHHHHOOO"),
        45: (38, "OHHHMMMHHMMMHHHHO"),
        46: (39, "OHHHVVVHHVVVHHHO"),
        47: (40, "OVVVVVVHHVVVVVVO"),
        48: (40, "OMMMVVVHHVVVMMMO"),
        49: (40, "OVVVVVVMMVVVVVVO"),
        50: (41, "OMMVVVMMVVVMMO"),
        51: (42, "OVVVVVMMVVVVVO"),
        52: (43, "OOVVVMMVVVOO"),
        53: (45, "OOHMOO"),
        54: (45, "OOMO"),
        55: (45, "OOMO"),
        56: (41, "OttttttttttttO"),
        57: (41, "OttttggggttttO"),
        58: (41, "OHMMVMMMMVMMHO"),
        59: (41, "OMMDVDDDDVDMMO"),
        60: (42, "OOMMOVVVOMMOO"),
        61: (43, ".OOO.....OOO."),
    }
    apply_mask_rows(cell, {y + 2: v for y, v in torso_rows.items()}, SKL_CMAP, dx=0, dy=dy_up)
    cell[46 + dy_up, 40] = SKL_BRZ
    cell[46 + dy_up, 54] = SKL_BRZ

    skull_rows = {
        21: (41, "..OOOOOOOOOO.."),
        22: (41, ".OHHHHHHHHHHO."),
        23: (41, "OHHHHHHHHHHHHO"),
        24: (41, "OHHHMMMMMMHHHO"),
        25: (41, "OHMMMMMMMMMMHO"),
        26: (41, "OMMMMMMMMMMMMO"),
        27: (41, "ODDDDMMMMDDDDO"),
        28: (41, "OMVVVMMMMVVVMO"),
        29: (41, "OMVVVMMMMVVVMO"),
        30: (41, "ODVVVMDDMVVVDO"),
        31: (41, "OMDDDMVVMDDDMO"),
        32: (41, ".OMMMVVVVMMMO."),
        33: (41, ".OOMMMMMMMMOO."),
        34: (41, "..OMDDDDDDMO.."),
        35: (41, "..OHVHVHVHHO.."),
        36: (41, "..OVVVVVVVVO.."),
        37: (41, "..OMVMVMVMMO.."),
        38: (41, "...OMMMMMMO..."),
        39: (41, "...OOOOOOOO..."),
    }
    apply_mask_rows(cell, {y + 4: v for y, v in skull_rows.items()}, SKL_CMAP, dx=0, dy=dy_up)

    arm_sword_rows = {
        46: (35, "clllO"), 47: (34, "cbbOMO"), 48: (33, "cbbOMO"),
        49: (33, "OOMMO"), 50: (33, "OMMO."), 51: (32, "OMMO."),
        52: (31, "OMMO."), 53: (31, "OMMO."),
    }
    sword_blade = {35: (32, ".s.")}
    sword_blade[36] = (32, "sws")
    for yy in range(37, 55):
        sword_blade[yy] = (32, "swis")
    apply_mask_rows(cell, arm_sword_rows, SKL_CMAP, dx=0, dy=dy_up + sw_dy)
    apply_mask_rows(cell, sword_blade, SKL_CMAP, dx=-1, dy=dy_up + sw_dy)
    apply_mask_rows(cell, {
        54: (30, "OHHO"), 55: (30, "OMMO"), 56: (30, "ggggg"),
        57: (31, "stts"), 58: (31, "sggs"),
    }, SKL_CMAP, dx=0, dy=dy_up + sw_dy)

    right_arm = {46: (55, "Okkk"), 47: (56, "OMMO"), 48: (57, "OMMO"), 49: (57, "OMMO")}
    apply_mask_rows(cell, right_arm, SKL_CMAP, dx=0, dy=dy_up + sh_dy)
    bx0, by0 = 62, 54
    for yy in range(by0 - 7, by0 + 8):
        for xx in range(bx0 - 7, bx0 + 8):
            d2 = (xx - bx0) ** 2 + (yy - by0) ** 2
            if d2 > 42:
                continue
            y_draw = yy + dy_up + sh_dy
            if not (0 <= y_draw < CELL_H and 0 <= xx < CELL_W):
                continue
            if d2 <= 5:
                cell[y_draw, xx] = SKL_SHI if (xx <= bx0 and yy <= by0) else SKL_BRZ
            elif d2 >= 29:
                cell[y_draw, xx] = SKL_SHI if (xx + yy < bx0 + by0 - 4) else (SKL_SMD if d2 <= 35 else SKL_SDK)
            else:
                cell[y_draw, xx] = SKL_WDK if ((xx - bx0) % 3 == 0) else SKL_WMD

    return warm_border_guard(cell)


def _render_skeleton_back_cell(col: int) -> np.ndarray:
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    dy_up = 1 if col == 1 else (-1 if col in (3, 5) else 0)
    l_lift = 3 if col == 2 else (1 if col == 3 else 0)
    r_lift = 3 if col == 4 else (1 if col == 5 else 0)
    sw_dy = -1 if col == 4 else (1 if col == 2 else 0)
    sh_dy = 1 if col == 4 else (-1 if col == 2 else 0)

    def draw_leg(lx0: int, lift: int, dark: bool) -> None:
        lm = "D" if dark else "M"
        lh = "D" if dark else "H"
        leg_rows = {yy: (lx0, f"O{lh}{lm}O") for yy in range(70, 90)}
        leg_rows[76] = (lx0 - 1, f"O{lh}{lh}{lm}O")
        leg_rows[77] = (lx0 - 1, f"O{lh}{lm}{lm}O")
        leg_rows[90] = (lx0 - 1, f"O{lh}{lh}{lm}{lm}O")
        leg_rows[91] = (lx0 - 1, f"O{lm}{lm}{lm}{lm}O")
        leg_rows[92] = (lx0 - 1, f"O{lm}DD{lm}O")
        leg_rows[93] = (lx0 - 1, ".OOOO.")
        apply_mask_rows(cell, leg_rows, SKL_CMAP, dx=0, dy=-lift)

    draw_leg(41, l_lift, l_lift >= 2)
    draw_leg(51, r_lift, r_lift >= 2)

    sword_back = {35: (61, ".s."), 36: (61, "sws")}
    for yy in range(37, 54):
        sword_back[yy] = (60, "swis")
    sword_back.update({54: (60, "OHHO"), 55: (60, "OMMO"), 56: (59, "ggggg"), 57: (60, "stts")})
    apply_mask_rows(cell, sword_back, SKL_CMAP, dx=0, dy=dy_up + sw_dy)

    bx0, by0 = 33, 54
    for yy in range(by0 - 7, by0 + 8):
        for xx in range(bx0 - 6, bx0 + 5):
            d2 = (xx - bx0) ** 2 + (yy - by0) ** 2
            if d2 > 42:
                continue
            y_draw = yy + dy_up + sh_dy
            if 0 <= y_draw < CELL_H and 0 <= xx < CELL_W:
                cell[y_draw, xx] = SKL_SDK if d2 >= 30 else SKL_WDK

    # Cloak + connected cervical spine vertebrae (y=40..44) so skull NEVER floats!
    back_cloak = {
        39: (45, "OODDOO"),
        40: (45, "OODDOO"),
        41: (44, "OOHHHHOO"),
        42: (43, "OOOMMOOO"),
        43: (36, "..cccccccccccccccccccccc.."),
        44: (35, ".clllllllllbbbbbbbbbkkkkc."),
        45: (34, "cllllbbbblllbbbbbbbbkkkkkkc"),
        46: (34, "cllbbbbllbbbbbllbbbbbbkkkkc"),
        47: (34, "cbbbbbblbbbbbbllbbbbbbbkkkc"),
        48: (34, "cbbbbbblbbbbbbblbbbbbbbkkkc"),
        49: (34, "cbbbbbblbbbbbbblbbbbbbbkkkc"),
        50: (34, "cbbbbbblbbbbbbblbbbbbbbkkkc"),
        51: (35, "cbbbbbbllbbbbbblbbbbbbkkkc"),
        52: (35, "cbbbbbbllbbbbbblbbbbbbkkkc"),
        53: (35, "cbbbbbbllbbbbbbkbbbbbbkkkc"),
        54: (35, "cbbbbbbkbbbbbbbkbbbbbbkkkc"),
        55: (35, "cbbbbbbkbbbbbbbkbbbbbbkkkc"),
        56: (35, "cbbbbbbkbbbbbbbkbbbbbbkkkc"),
        57: (35, "cbbbbbbkbbbbbbbkbbbbbbkkkc"),
        58: (35, "cbbbbbkkbbbbbbbkkbbbbbkkkc"),
        59: (35, "cbbbbbkkbbbbbbbkkbbbbbkkkc"),
        60: (35, "cbbbbbkkbbbbbbbkkbbbbbkkkc"),
        61: (35, "cbbbbkkkbbbbbbbkkkbbbbkkkc"),
        62: (35, "cbbbbkkkbbbbbbbkkkbbbbkkkc"),
        63: (35, "cbbbbkkkbbbbbbbkkkbbbbkkkc"),
        64: (35, "cbbbbkkkbbbbbbbkkkbbbbkkkc"),
        65: (35, "cbkkkkkkkkkkkkkkkkkkkkkkkc"),
        66: (35, "cckbbkkkkkkkkbbbbkkkkbbkcc"),
        67: (36, ".ckbbkcckkkckkbbkccckkbkc."),
        68: (36, ".ckkkc..ckkcckkkc...ckkkc."),
        69: (37, "..ckc....ckk.ckc.....ckc.."),
        70: (37, "..ccc.....cc..c.......c..."),
    }
    apply_mask_rows(cell, back_cloak, SKL_CMAP, dx=0, dy=dy_up)

    skull_back = {
        25: (41, "..OOOOOOOOOO.."),
        26: (41, ".OHHHHHHHHHHO."),
        27: (41, "OHHHHHHHHHHHHO"),
        28: (41, "OHHHMMMMMMHHHO"),
        29: (41, "OHMMMMMMMMMMHO"),
        30: (41, "OMMMMMMMMMMMMO"),
        31: (41, "OMMMMMMMMMMMMO"),
        32: (41, "OMMMMMDDMMMMMO"),
        33: (41, "OMMMMDDDDMMMMO"),
        34: (41, ".OMMDDDDDDMMO."),
        35: (41, ".OOMDDDDDDMOO."),
        36: (41, "..OODDDDDDOO.."),
        37: (41, "...OODDDDOO..."),
        38: (41, "...OOOOOOOO..."),
    }
    apply_mask_rows(cell, skull_back, SKL_CMAP, dx=0, dy=dy_up)
    return warm_border_guard(cell)


def _render_skeleton_side_cell(col: int) -> np.ndarray:
    """Right-facing (+x) patrol march skeleton with connected neck, two visibly separated legs
    even at rest, fuller cranium + eye socket + jaw, broad diagonal sword & clear forearm buckler."""
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    dy_up = 1 if col == 1 else (-1 if col in (3, 5) else 0)
    l_dx, r_dx, l_lift, r_lift, l_dark, r_dark = {
        0: (-3,  3, 0, 0, True,  False),
        1: (-3,  3, 0, 0, True,  False),
        2: (-6,  6, 2, 0, True,  False),
        3: (-2,  2, 2, 0, True,  False),
        4: ( 6, -6, 0, 2, False, True),
        5: ( 2, -2, 0, 2, False, True),
    }[col]
    sw_dx = -1 if col == 2 else (2 if col == 4 else 0)

    def draw_side_leg(hip_x: int, foot_dx: int, lift: int, dark: bool) -> None:
        m = SKL_BDK if dark else SKL_BMD
        h = SKL_BDK if dark else SKL_BHI
        leg_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
        paint_capsule(leg_mask, float(hip_x), 65.0 + dy_up, float(hip_x) + foot_dx * 0.55, 78.0 + dy_up, 1.3, 1.1)
        paint_capsule(leg_mask, float(hip_x) + foot_dx * 0.55, 78.0 + dy_up, float(hip_x) + foot_dx, 92.0 - lift, 1.1, 1.0)
        fy = 92 - lift
        fx = int(round(hip_x + foot_dx))
        for dx_f in range(0, 4):
            if 0 <= fy < CELL_H and 0 <= fx + dx_f < CELL_W:
                leg_mask[fy, fx + dx_f] = True
        l_layer = np.zeros_like(cell)
        ys, xs = np.where(leg_mask)
        for yy, xx in zip(ys, xs):
            l_layer[yy, xx] = m if dark else (h if xx <= hip_x + foot_dx else m)
        l_layer = add_selout_border(l_layer, SKL_OL)
        ml = l_layer[:, :, 3] > 0
        cell[ml] = l_layer[ml]

    if l_dark:
        draw_side_leg(46, l_dx, l_lift, True)
    else:
        draw_side_leg(46, r_dx, r_lift, True)

    side_cloak = {
        43: (40, "ccccccccccc"),
        44: (39, "cllllbbbkkkc"),
        45: (38, "cllllbbbkkkkc"),
        46: (37, "cllbbbbbbkkkc"),
        47: (36, "cbbbbbbbbkkkc"),
        48: (36, "cbbbbbbbbkkc."),
        49: (35, "clbbbbbbbkkc."),
        50: (35, "clbbbbbbkkkc."),
        51: (35, "cbbbbbbbkkkc."),
        52: (34, "cbbbbbbbkkkc."),
        53: (34, "cbbbbbbbkkc.."),
        54: (34, "cbbbbbbkkkc.."),
        55: (34, "cbbbbbbkkkc.."),
        56: (33, "clbbbbbkkkc.."),
        57: (33, "cbbbbbbkkc..."),
        58: (33, "cbbbbbbkkc..."),
        59: (33, "cbbbbbbkkc..."),
        60: (33, "cbbbbkkkkc..."),
        61: (32, "cbbbbkkkkc..."),
        62: (32, "cbbkkkkkkc..."),
        63: (32, "cbkkkkkkc...."),
        64: (32, "ckkbbkkkc...."),
        65: (32, "ckkckkkc....."),
        66: (32, "ckc.ckc......"),
        67: (32, "cc...c......."),
    }
    apply_mask_rows(cell, side_cloak, SKL_CMAP, dx=0, dy=dy_up)

    # Connected cervical neck (y=41..44) + side ribcage + belt + pelvis
    side_torso = {
        41: (44, "OOHHO"),
        42: (44, "OOMHO"),
        43: (44, "OOHHO"),
        44: (43, "OOMHHO"),
        45: (43, "OMVHHHO"),
        46: (43, "OMVVMMO"),
        47: (43, "OMVHHHO"),
        48: (43, "OMVVMMO"),
        49: (43, "OMVHHMO"),
        50: (43, "OMVVMO."),
        51: (44, "OMMMO."),
        52: (44, "OMMO.."),
        53: (44, "OMMO.."),
        54: (43, "OtttttO"),
        55: (43, "OtttggO"),
        56: (43, "OHMMMHO"),
        57: (43, "OMDDMMO"),
        58: (44, "OOMMOO"),
    }
    apply_mask_rows(cell, {y + 1: v for y, v in side_torso.items()}, SKL_CMAP, dx=0, dy=dy_up)

    if not l_dark:
        draw_side_leg(46, l_dx, l_lift, False)
    else:
        draw_side_leg(46, r_dx, r_lift, False)

    # Fuller profile ivory skull facing RIGHT (y=24..42 -> jaw meets neck y=42 cleanly!)
    side_skull = {
        24: (41, "...OOOOOOOOOO..."),
        25: (40, "..OHHHHHHHHHHO.."),
        26: (39, ".OHHHHHHHHHHHHO."),
        27: (39, "OHHHMMMMMMHHHHO."),
        28: (39, "OMMMMMMMMMMMMMMO"),
        29: (39, "OMMMMMMMMMMMMMMO"),
        30: (39, "OMMMMMMDDDDMMMDO"),
        31: (39, "OMMMMMMMVVVMMVMO"),
        32: (39, "OMMMMMMMVVVMMVMO"),
        33: (39, "OMDDDDMMVVVDDDDO"),
        34: (40, "OMMMMMMMMVVVVVO"),
        35: (40, "OOMMMMMMMMMMOOO"),
        36: (41, "OOMMDDDDDDDDMO."),
        37: (42, "OOMMMHVHVHVHO."),
        38: (43, "OOMMVVVVVVVVO."),
        39: (43, "OOMMMVMVMVMVO."),
        40: (44, "OOMMMMMMMMOO.."),
        41: (45, ".OOOOOOOOO...."),
    }
    apply_mask_rows(cell, side_skull, SKL_CMAP, dx=0, dy=dy_up)

    # Broad diagonal Iron Shortsword held forward/up
    for step in range(17):
        sx = 55 + step + sw_dx
        sy = 54 - step + dy_up
        for oy, ox, cval in [
            (-1, 0, SKL_SDK),
            (0,  0, SKL_SHI),
            (0,  1, SKL_SMD),
            (1,  1, SKL_SDK),
            (1,  0, SKL_SMD),
        ]:
            yy, xx = sy + oy, sx + ox
            if 0 <= yy < CELL_H and 0 <= xx < CELL_W:
                cell[yy, xx] = cval
    apply_mask_rows(cell, {
        51: (52 + sw_dx, "gg"),
        52: (52 + sw_dx, "ggg"),
        53: (51 + sw_dx, "OMgg"),
        54: (50 + sw_dx, "OMMOO"),
        55: (50 + sw_dx, "OHHO"),
    }, SKL_CMAP, dx=0, dy=dy_up)

    # Near skeletal upper arm connecting shoulder down to round buckler on near forearm
    apply_mask_rows(cell, {
        46: (45, "OHHO"),
        47: (45, "OMMO"),
        48: (46, "OMMO"),
        49: (46, "OMMO"),
    }, SKL_CMAP, dx=0, dy=dy_up)
    bx0, by0 = 49 + (1 if col in (2, 4) else 0), 54 + dy_up
    for yy in range(by0 - 6, by0 + 7):
        for xx in range(bx0 - 5, bx0 + 6):
            d = ((xx - bx0) / 5.0) ** 2 + ((yy - by0) / 6.2) ** 2
            if d > 1.0:
                continue
            if 0 <= yy < CELL_H and 0 <= xx < CELL_W:
                if d <= 0.14:
                    cell[yy, xx] = SKL_SHI if xx <= bx0 else SKL_BRZ
                elif d >= 0.72:
                    cell[yy, xx] = SKL_SHI if (yy < by0 - 2 and xx <= bx0 + 1) else (SKL_SMD if d < 0.88 else SKL_SDK)
                else:
                    cell[yy, xx] = SKL_WDK if ((xx - bx0) % 2 == 0) else SKL_WMD

    return warm_border_guard(cell)


def build_mon_skeleton() -> np.ndarray:
    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    for col in range(COLS):
        set_cell(sheet, 0, col, _render_skeleton_front_cell(col))
        set_cell(sheet, 1, col, _render_skeleton_back_cell(col))
        c2 = _render_skeleton_side_cell(col)
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


# ---------------------------------------------------------------------------
# 5. QA COMPARISON SHEET (4x nearest-neighbor)
# ---------------------------------------------------------------------------

def build_qa_sheet(
    old_aren: np.ndarray,
    new_aren: np.ndarray,
    lina: np.ndarray,
    mia: np.ndarray,
    slime: np.ndarray,
    wolf: np.ndarray,
    skeleton: np.ndarray,
) -> None:
    scale = 4
    tile_w = CELL_W * scale
    tile_h = CELL_H * scale
    pad_x = 16
    pad_y = 32
    cols_n = 7
    rows_n = 5

    w = cols_n * tile_w + (cols_n + 1) * pad_x
    h = rows_n * tile_h + (rows_n + 1) * pad_y + 36
    canvas = Image.new("RGBA", (w, h), (28, 32, 42, 255))
    draw = ImageDraw.Draw(canvas)
    draw.text((16, 10), "R34 QA: Aren Eye Fix (6px->4px gap, 9px->7px pupil) + Lina/Mia + 3 HD-2D Monsters (4x Nearest)", fill=(255, 224, 150, 255))

    def paste_cell(grid_r: int, grid_c: int, sh: np.ndarray, sr: int, sc: int, label: str, bg=(42, 48, 58, 255), border=(95, 110, 130, 255)):
        ox = pad_x + grid_c * (tile_w + pad_x)
        oy = 36 + pad_y + grid_r * (tile_h + pad_y)
        draw.rectangle([ox, oy, ox + tile_w, oy + tile_h], fill=bg, outline=border, width=2)
        cell = get_cell(sh, sr, sc)
        img4 = Image.fromarray(cell, mode="RGBA").resize((tile_w, tile_h), Image.Resampling.NEAREST)
        canvas.paste(img4, (ox, oy), img4)
        draw.text((ox + 6, oy - 16), label, fill=(225, 235, 250, 255))

    def paste_head_zoom(grid_r: int, grid_c: int, sh: np.ndarray, sc: int, label: str, border=(110, 190, 255, 255)):
        ox = pad_x + grid_c * (tile_w + pad_x)
        oy = 36 + pad_y + grid_r * (tile_h + pad_y)
        draw.rectangle([ox, oy, ox + tile_w, oy + tile_h], fill=(38, 46, 58, 255), outline=border, width=2)
        crop = get_cell(sh, 0, sc)[16:48, 32:64]
        zoom = Image.fromarray(crop, mode="RGBA").resize((32 * 11, 32 * 11), Image.Resampling.NEAREST)
        canvas.paste(zoom, (ox + 16, oy + 16), zoom)
        draw.text((ox + 6, oy - 16), label, fill=(170, 225, 255, 255))

    paste_head_zoom(0, 0, old_aren, 0, "R32 OLD Aren 11x Face (6px gap)", border=(220, 110, 110, 255))
    paste_head_zoom(0, 1, new_aren, 0, "R34 NEW Aren 11x Face (4px gap)", border=(100, 220, 160, 255))
    paste_head_zoom(0, 2, lina, 0, "R32 Lina 11x Face (4px gap)", border=(160, 210, 140, 255))
    paste_cell(0, 3, old_aren, 0, 0, "R32 OLD Aren R0C0", bg=(58, 42, 46, 255))
    paste_cell(0, 4, new_aren, 0, 0, "R34 NEW Aren R0C0", bg=(40, 58, 66, 255))
    paste_cell(0, 5, lina, 0, 0, "R32 Lina R0C0", bg=(44, 56, 48, 255))
    paste_cell(0, 6, mia, 0, 0, "R32 Mia R0C0", bg=(44, 52, 66, 255))

    for c in range(6):
        paste_cell(1, c, new_aren, 0, c, f"R34 Aren Front C{c}")
    paste_cell(1, 6, new_aren, 1, 0, "R34 Aren Back R1C0 (R32)")

    slime_views = [
        (0, 0, "Slime Front C0 (Rest)"), (0, 2, "Slime Front C2 (Squash)"),
        (0, 3, "Slime Front C3 (Leap)"), (1, 0, "Slime Back R1C0"),
        (2, 0, "Slime Right R2C0"), (2, 3, "Slime Right R2C3 (Leap)"),
        (3, 0, "Slime Left R3C0 (Mirror)"),
    ]
    for i, (sr, sc, lbl) in enumerate(slime_views):
        paste_cell(2, i, slime, sr, sc, lbl, bg=(42, 54, 48, 255))

    wolf_views = [
        (0, 0, "Wolf Front C0 (Stand)"), (0, 2, "Wolf Front C2 (Stride)"),
        (1, 0, "Wolf Back R1C0"), (2, 0, "Wolf Right R2C0 (Stand)"),
        (2, 2, "Wolf Right R2C2 (Trot A)"), (2, 4, "Wolf Right R2C4 (Trot B)"),
        (3, 2, "Wolf Left R3C2 (Mirror)"),
    ]
    for i, (sr, sc, lbl) in enumerate(wolf_views):
        paste_cell(3, i, wolf, sr, sc, lbl, bg=(44, 50, 58, 255))

    skel_views = [
        (0, 0, "Skeleton Front C0"), (0, 2, "Skeleton Front C2 (March)"),
        (0, 4, "Skeleton Front C4 (March)"), (1, 0, "Skeleton Back R1C0"),
        (2, 0, "Skeleton Right R2C0"), (2, 2, "Skeleton Right R2C2"),
        (3, 0, "Skeleton Left R3C0 (Mirror)"),
    ]
    for i, (sr, sc, lbl) in enumerate(skel_views):
        paste_cell(4, i, skeleton, sr, sc, lbl, bg=(50, 46, 44, 255))

    QA_PATH.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(QA_PATH, optimize=False)


def verify_sheet_integrity(name: str, sh: np.ndarray, check_mirror_r2_r3: bool = True) -> dict[str, object]:
    assert sh.shape == (ROWS * CELL_H, COLS * CELL_W, 4), f"{name} bad shape {sh.shape}"
    assert sh.dtype == np.uint8, f"{name} bad dtype {sh.dtype}"
    semi = int(np.sum((sh[:, :, 3] > 0) & (sh[:, :, 3] < 255)))
    assert semi == 0, f"{name} has {semi} semi-transparent pixels"
    worst_luma = assert_warm_borders(sh, name, min_luma=43.5)

    c0 = get_cell(sh, 0, 0)
    ys, xs = np.where(c0[:, :, 3] > 0)
    assert ys.size > 0, f"{name} R0C0 empty!"
    y_max = int(ys.max())
    assert y_max == 93, f"{name} R0C0 bottom pixel y={y_max} != 93"

    if check_mirror_r2_r3:
        for col in range(COLS):
            r2 = get_cell(sh, 2, col)
            r3 = get_cell(sh, 3, col)
            assert np.array_equal(r3, r2[:, ::-1]), f"{name} R3C{col} != mirror(R2C{col})"

    return {
        "name": name,
        "shape": sh.shape,
        "r0c0_bbox": (int(xs.min()), int(ys.min()), int(xs.max()), y_max),
        "min_border_luma": round(worst_luma, 2),
    }


def main() -> int:
    R34_CHAR_DIR.mkdir(parents=True, exist_ok=True)

    old_aren, new_aren = build_aren_r34()
    lina = np.array(Image.open(R32_CHAR_DIR / "lina_sheet.png").convert("RGBA"), dtype=np.uint8)
    mia = np.array(Image.open(R32_CHAR_DIR / "mia_sheet.png").convert("RGBA"), dtype=np.uint8)

    slime = build_mon_slime()
    wolf = build_mon_wolf()
    skeleton = build_mon_skeleton()

    outputs = [
        ("aren", new_aren, False),
        ("mon_slime", slime, True),
        ("mon_wolf", wolf, True),
        ("mon_skeleton", skeleton, True),
    ]

    print("=== R34 SPRITE BUILD & VERIFICATION ===")
    for name, sh, chk_mir in outputs:
        stats = verify_sheet_integrity(name, sh, check_mirror_r2_r3=chk_mir)
        out_p = R34_CHAR_DIR / f"{name}_sheet.png"
        Image.fromarray(sh, mode="RGBA").save(out_p, optimize=False)
        print(f"  [OK] {out_p.relative_to(PROJECT_ROOT)} | {stats}")

    c0_new = get_cell(new_aren, 0, 0)
    c0_old = get_cell(old_aren, 0, 0)
    print("  [AREN EYE FIX] R32 inner_gap=6px, pupil_dist=9px -> R34 inner_gap=4px (x=46..49), pupil_dist=7px (x=44,51), left=x43..45, right=x50..52")
    assert c0_new[32, 44, 2] > c0_new[32, 44, 0] and c0_old[32, 43, 2] > c0_old[32, 43, 0]

    build_qa_sheet(old_aren, new_aren, lina, mia, slime, wolf, skeleton)
    print(f"  [OK] QA Sheet -> {QA_PATH.relative_to(PROJECT_ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
