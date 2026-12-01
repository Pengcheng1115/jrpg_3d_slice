#!/usr/bin/env python3
"""Build Round 35 Baron & Unique Elite Ruin Knight HD-2D Mip-0 sprite sheets (Rev 2):
1. Baron (`baron_sheet.png`, 576x384, 4 rows x 6 cols, 96x96 cells, y=10..93 -> 84px, +3px vs Aren 81px):
   - Matches `godot_project/assets/portraits/baron_0.png` & `char_baron.png`:
     * Iconic steel-and-gold slotted-visor helmet with gold top spike & steel cheek guards
     * Expressive dark-amber eyes (4px inner gap locked across C0..C5) under warm brows
     * Prominent curled warm-brown mustache + full sculpted beard seated firmly into gold-riveted gorget
     * Olive-green & brushed-steel chestplate/pauldrons with warm-gold trim & rivets
     * Large heavy kite shield (steel & gold rim + crisp gold windbell emblem) & beefy flanged warhammer
     * Organic tapered armored legs, curved 3/4 boots grounded at y=93, cream cape & tabard, lively 6-frame walk
2. Unique Named Elite Monster (`mon_ruin_knight_sheet.png`, 576x384, 4 rows x 6 cols, 96x96 cells, y=1..93 -> 93px):
   - 【冠名精英】古碑疾风骑士 · 阿尔瓦 — towering ~93px height (vs Skeleton 69px, Aren 81px, Baron 84px)
   - Sweeping horned helm with razor-sharp glowing cyan-gold visor slit & solid gorget (zero floating head)
   - Broad weathered jade-bronze rune armor, gale aura shoulder crests, layered hip tassets & tapered greaves
   - Sweeping tattered emerald-slate wind cloak & massive broad weathered-steel rune greatsword (44px blade)
3. Outputs 4x nearest-neighbor visual QA sheet `deliverables/round35/qa/r35_baron_and_elite_sheet.png`.
"""

from __future__ import annotations

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw


PROJECT_ROOT = Path(__file__).resolve().parents[2]
R32_CHAR_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round32_seamless_xc2" / "sprites" / "chars"
R34_CHAR_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round34_harbor_outskirts" / "sprites" / "chars"
R35_CHAR_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round35_xc_systems" / "sprites" / "chars"
QA_PATH = PROJECT_ROOT / "deliverables" / "round35" / "qa" / "r35_baron_and_elite_sheet.png"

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


def warm_border_guard(cell: np.ndarray, min_luma: float = 44.5) -> np.ndarray:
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


def assert_warm_borders(sheet: np.ndarray, name: str, min_luma: float = 44.0) -> float:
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
    vx = x1 - x0
    vy = y1 - y0
    len2 = vx * vx + vy * vy
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            t = 0.0 if len2 < 1e-5 else max(0.0, min(1.0, ((x - x0) * vx + (y - y0) * vy) / len2))
            px = x0 + t * vx
            py = y0 + t * vy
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
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                mask[y, x] = True


def add_selout_border(cell: np.ndarray, outline_col: tuple[int, int, int, int]) -> np.ndarray:
    out = cell.copy()
    opaque = cell[:, :, 3] > 127
    if not np.any(opaque):
        return out
    ys, xs = np.where(opaque)
    for y in range(max(0, int(ys.min()) - 1), min(CELL_H, int(ys.max()) + 2)):
        for x in range(max(0, int(xs.min()) - 1), min(CELL_W, int(xs.max()) + 2)):
            if opaque[y, x]:
                continue
            if (
                (y > 0 and opaque[y - 1, x])
                or (y < CELL_H - 1 and opaque[y + 1, x])
                or (x > 0 and opaque[y, x - 1])
                or (x < CELL_W - 1 and opaque[y, x + 1])
            ):
                out[y, x] = outline_col
    return out


# ---------------------------------------------------------------------------
# 1. BARON — Matching `godot_project/assets/portraits/baron_0.png` (y=10..93 -> 84px)
# ---------------------------------------------------------------------------

# Olive-green armor & cool-steel helm/plate + warm-gold visor/trim (exact baron_0.png palette)
BR_OLV_OL = rgba(58, 66, 46)
BR_OLV_DK = rgba(78, 94, 54)
BR_OLV_MD = rgba(112, 134, 72)
BR_OLV_HI = rgba(154, 178, 102)

BR_STL_OL = rgba(64, 72, 82)
BR_STL_DK = rgba(96, 108, 122)
BR_STL_MD = rgba(146, 162, 178)
BR_STL_HI = rgba(202, 214, 226)
BR_STL_SP = rgba(236, 242, 248)

BR_GLD_OL = rgba(98, 72, 34)
BR_GLD_DK = rgba(146, 108, 44)
BR_GLD_MD = rgba(198, 152, 64)
BR_GLD_HI = rgba(240, 206, 112)

BR_VISOR  = rgba(44, 48, 56)

# Warm beard/mustache & brows (baron_0.png chestnut brown)
BR_BRD_OL = rgba(76, 44, 28)
BR_BRD_DK = rgba(98, 54, 30)
BR_BRD_MD = rgba(132, 74, 38)
BR_BRD_HI = rgba(168, 102, 54)

# Warm rosy peach skin
BR_SK_HI  = rgba(252, 200, 150)
BR_SK_MD  = rgba(240, 174, 122)
BR_SK_SH  = rgba(214, 140, 96)
BR_SK_CK  = rgba(236, 146, 114)
BR_SK_NS  = rgba(226, 148, 104)
BR_SK_OL  = rgba(144, 84, 58)

# Expressive dark-amber eyes (4px gap)
BR_EYE_LASH  = rgba(48, 28, 20)
BR_EYE_CRN   = rgba(102, 62, 42)
BR_EYE_PUPIL = rgba(68, 36, 14)
BR_EYE_MID   = rgba(144, 78, 22)
BR_EYE_REFL  = rgba(198, 122, 36)
BR_EYE_CATCH = rgba(248, 238, 210)

# Cream cape/tabard & warm brown trousers/leather boots
BR_CRM_OL = rgba(114, 102, 84)
BR_CRM_SH = rgba(182, 166, 142)
BR_CRM_MD = rgba(222, 210, 184)
BR_CRM_HI = rgba(244, 236, 216)

BR_LTH_OL = rgba(74, 48, 34)
BR_LTH_DK = rgba(104, 66, 40)
BR_LTH_MD = rgba(138, 88, 52)
BR_LTH_HI = rgba(172, 116, 68)

BR_PNT_DK = rgba(76, 56, 42)
BR_PNT_MD = rgba(102, 76, 56)

BR_CMAP: dict[str, tuple[int, int, int, int] | None] = {
    ".": None,
    "o": BR_OLV_OL, "d": BR_OLV_DK, "m": BR_OLV_MD, "h": BR_OLV_HI,
    "k": BR_STL_OL, "s": BR_STL_DK, "A": BR_STL_MD, "a": BR_STL_HI, "w": BR_STL_SP,
    "q": BR_GLD_OL, "g": BR_GLD_DK, "G": BR_GLD_MD, "Y": BR_GLD_HI,
    "V": BR_VISOR,
    "O": BR_BRD_OL, "b": BR_BRD_DK, "B": BR_BRD_MD, "r": BR_BRD_HI,
    "F": BR_SK_HI, "S": BR_SK_MD, "Z": BR_SK_SH, "C": BR_SK_CK, "N": BR_SK_NS, "J": BR_SK_OL,
    "L": BR_EYE_LASH, "E": BR_EYE_CRN, "P": BR_EYE_PUPIL, "I": BR_EYE_MID, "R": BR_EYE_REFL, "Q": BR_EYE_CATCH,
    "c": BR_CRM_OL, "t": BR_CRM_SH, "T": BR_CRM_MD, "W": BR_CRM_HI,
    "l": BR_LTH_OL, "u": BR_LTH_DK, "U": BR_LTH_MD, "v": BR_LTH_HI,
    "p": BR_PNT_DK, "P2": BR_PNT_MD,
}


def _paint_baron_warhammer(
    cell: np.ndarray,
    hx: int,
    hy: int,
    dx: int = 0,
    dy: int = 0,
    dark: bool = False,
    tilted_side: bool = False,
) -> None:
    """Paint chunky flanged iron/steel & gold warhammer (thick shaft + heavy beveled head)."""
    if not tilted_side:
        shaft_rows = {yy: (hx - 1, "luUu") for yy in range(hy - 13, hy + 11)}
        shaft_rows[hy + 11] = (hx - 1, "gGYg")
        apply_mask_rows(cell, shaft_rows, BR_CMAP, dx=dx, dy=dy)

        head_y = hy - 24
        if dark:
            head_rows = {
                head_y + 0: (hx - 3, "..ksssk.."),
                head_y + 1: (hx - 6, ".kAssssAsk."),
                head_y + 2: (hx - 7, "kAAAsgsAAAk"),
                head_y + 3: (hx - 7, "kAAAsGGsAAk"),
                head_y + 4: (hx - 7, "kAAAsGGsAAk"),
                head_y + 5: (hx - 7, "kAAAsgsAAAk"),
                head_y + 6: (hx - 6, ".kAssssAsk."),
                head_y + 7: (hx - 3, "..kGYGk.."),
            }
        else:
            head_rows = {
                head_y + 0: (hx - 3, "..kwaak.."),
                head_y + 1: (hx - 6, ".kwaAAssAsk."),
                head_y + 2: (hx - 7, "kwaAAGYGsAAk"),
                head_y + 3: (hx - 7, "kaAAAGGGsAAk"),
                head_y + 4: (hx - 7, "kAAAGGGGsAAk"),
                head_y + 5: (hx - 7, "kAAssGYGsAAk"),
                head_y + 6: (hx - 6, ".ksssssssAk."),
                head_y + 7: (hx - 3, "..kGYGk.."),
            }
        apply_mask_rows(cell, head_rows, BR_CMAP, dx=dx, dy=dy)
    else:
        # Angled forward-down / chest-level heavy warhammer for side profile (clearly visible, zero face overlap!)
        for t in range(-8, 17):
            sx = hx + int(round(t * 0.55)) + dx
            sy = hy - int(round(t * 0.85)) + dy
            for oy in (0, 1):
                for ox in (-1, 0, 1):
                    xx, yy = sx + ox, sy + oy
                    if 0 <= yy < CELL_H and 0 <= xx < CELL_W:
                        cell[yy, xx] = BR_LTH_OL if ox == -1 else (BR_LTH_MD if ox == 0 else BR_LTH_DK)
        # Pommel
        pom_x, pom_y = hx + int(round(-9 * 0.55)) + dx, hy - int(round(-9 * 0.85)) + dy
        for oy in (-1, 0, 1):
            for ox in (-1, 0, 1):
                if 0 <= pom_y + oy < CELL_H and 0 <= pom_x + ox < CELL_W:
                    cell[pom_y + oy, pom_x + ox] = BR_GLD_MD
        # Heavy hammerhead at top of diagonal shaft (clear of face!)
        hhx = hx + int(round(14 * 0.55)) + dx
        hhy = hy - int(round(14 * 0.85)) + dy
        head_rows = {
            hhy - 4: (hhx - 4, ".kwaaak.."),
            hhy - 3: (hhx - 6, "kwaAAsssk"),
            hhy - 2: (hhx - 7, "kwaAAGYGsk"),
            hhy - 1: (hhx - 7, "kaAAAGGGsk"),
            hhy + 0: (hhx - 7, "kAAAGGGGsk"),
            hhy + 1: (hhx - 6, "kAssGYGsk"),
            hhy + 2: (hhx - 5, ".ksssssk."),
            hhy + 3: (hhx - 3, "..kGYGk.."),
        }
        apply_mask_rows(cell, head_rows, BR_CMAP)


def _paint_baron_kite_shield(
    cell: np.ndarray,
    sx: int,
    sy: int,
    dx: int = 0,
    dy: int = 0,
    back_face: bool = False,
) -> None:
    """Large torso-protecting Heavy Kite Shield: olive-steel/cool-steel field, thick gold rim, crisp windbell emblem."""
    if not back_face:
        shield_rows = {
            sy + 0:  (sx, "..qGGGGGGGGGGGGGq.."),
            sy + 1:  (sx, ".qGYYYYYYYYYYYYYGq."),
            sy + 2:  (sx, "qGYaaAAAAAAAAAAAYGq"),
            sy + 3:  (sx, "GYaaAAmmhhhhmmAAAqY"),
            sy + 4:  (sx, "GYaAAmhhhhhhhhmAAqG"),
            sy + 5:  (sx, "GYAAmmhhYYYYhhmmAqG"),
            sy + 6:  (sx, "GYAAmmhYYYYYYhmmAqG"),
            sy + 7:  (sx, "GYAAmmYYGGGGYYmmAqG"),
            sy + 8:  (sx, "GYAAmmYYYYYYYYmmAqG"),
            sy + 9:  (sx, ".GYAmmYYgGYGgYYmAq."),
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
    else:
        shield_rows = {
            sy + 0:  (sx, "..qGGGGGGGGGGGGGq.."),
            sy + 1:  (sx, ".qGluuuuuuuuuuulGq."),
            sy + 2:  (sx, "qGlUUUUUUUUUUUUUlGq"),
            sy + 3:  (sx, "GYluuukkkkkkkuuulqY"),
            sy + 4:  (sx, "GYlUUUuuuuuuuUUUlqG"),
            sy + 5:  (sx, "GYluuukGGGGkkuuulqG"),
            sy + 6:  (sx, "GYlUUUkGYYGkUUUulqG"),
            sy + 7:  (sx, "GYluuukGGGGkkuuulqG"),
            sy + 8:  (sx, "GYluuuuuuuuuuuuulqG"),
            sy + 9:  (sx, ".GYlUUUUUUUUUUUlq.."),
            sy + 10: (sx, ".GYluuuuuuuuuuulq.."),
            sy + 11: (sx, "..GYlUUUUUUUUUlq..."),
            sy + 12: (sx, "..GYluuuuuuuulq...."),
            sy + 13: (sx, "...GYlUUUUUUlq....."),
            sy + 14: (sx, "...GYluuuuulq......"),
            sy + 15: (sx, "....GYlUUUlq......."),
            sy + 16: (sx, "....GYluulq........"),
            sy + 17: (sx, ".....GYUlq........."),
            sy + 18: (sx, "......GYq.........."),
        }
    apply_mask_rows(cell, shield_rows, BR_CMAP, dx=dx, dy=dy)


def _paint_baron_tapered_legs(cell: np.ndarray, l_lift: int, r_lift: int, dy_pelvis: int = 0) -> None:
    """Organic tapered thighs, curved steel/olive knee cops, leather boots & natural 3/4 soles at y=93."""
    def draw_leg(cx: float, lift: int, dark: bool) -> None:
        m_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
        # Tapered thigh (r=4.6 -> 3.5) and calf/boot (r=3.5 -> 2.8 -> flare cuff 3.4)
        paint_capsule(m_mask, cx, 64.0 + dy_pelvis, cx, 78.0 - lift * 0.5, 4.7, 3.6)
        paint_capsule(m_mask, cx, 78.0 - lift * 0.5, cx, 90.0 - lift, 3.6, 2.9)
        # Rounded 3/4 boot foot toe
        paint_ellipse(m_mask, cx + (-0.6 if cx < 48 else 0.6), 90.5 - lift, 4.6, 2.2)
        m_mask[93:, :] = False

        layer = np.zeros_like(cell)
        ys, xs = np.where(m_mask)
        for yy, xx in zip(ys, xs):
            dx_c = xx - cx
            if yy < 72 + dy_pelvis:
                # Warm brown heavy trousers
                layer[yy, xx] = BR_PNT_DK if (dark or dx_c > 1.5) else BR_PNT_MD
            elif yy < 77 - lift * 0.5:
                # Olive-green & steel rounded knee cop with gold rim
                if yy == 72 + dy_pelvis:
                    layer[yy, xx] = BR_GLD_DK if dark else BR_GLD_MD
                else:
                    layer[yy, xx] = BR_OLV_DK if dark else (BR_OLV_HI if dx_c < -0.5 else BR_OLV_MD)
            elif yy < 87 - lift:
                # Steel-cuffed leather greaves
                if yy <= 79 - lift * 0.5:
                    layer[yy, xx] = BR_STL_DK if dark else (BR_STL_HI if dx_c < 0 else BR_STL_MD)
                else:
                    layer[yy, xx] = BR_LTH_DK if dark else (BR_LTH_HI if dx_c < -0.5 else BR_LTH_MD)
            else:
                # Curved steel-toed boot & gold strap
                if yy == 87 - lift:
                    layer[yy, xx] = BR_GLD_DK if dark else BR_GLD_MD
                elif yy >= 91 - lift:
                    layer[yy, xx] = BR_LTH_OL if dark else BR_LTH_DK
                else:
                    layer[yy, xx] = BR_STL_DK if dark else (BR_STL_HI if dx_c < 0.5 else BR_STL_MD)

        layer = add_selout_border(layer, BR_LTH_OL)
        ml = layer[:, :, 3] > 0
        cell[ml] = layer[ml]

    # Grounded hips connecting thighs smoothly behind tassets
    hip_rows = {
        63: (36, "kppppppppppppppppppppppk"),
        64: (36, "kppppppppppppppppppppppk"),
        65: (36, "kppppppppppppppppppppppk"),
        66: (36, "kppppppppppppppppppppppk"),
    }
    apply_mask_rows(cell, hip_rows, BR_CMAP, dx=0, dy=dy_pelvis)

    if l_lift >= 2:
        draw_leg(41.0, l_lift, True)
        draw_leg(54.0, r_lift, False)
    elif r_lift >= 2:
        draw_leg(54.0, r_lift, True)
        draw_leg(41.0, l_lift, False)
    else:
        draw_leg(41.0, l_lift, False)
        draw_leg(54.0, r_lift, False)


def _render_baron_front_cell(col: int) -> np.ndarray:
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    # Lively walk cadence: Col 1 idle 1px breathe; Col 2 & 4 strides bob -1px; Col 3 & 5 pass bob +0px
    dy_up = 1 if col == 1 else (-1 if col in (2, 4) else 0)
    l_lift = 3 if col == 4 else (1 if col == 5 else 0)
    r_lift = 3 if col == 2 else (1 if col == 3 else 0)
    hm_dy = -1 if col == 2 else (1 if col == 4 else 0)
    sh_dy = 1 if col == 2 else (-1 if col == 4 else 0)

    # 1. Cream cape edges peeking behind pauldrons
    cape_rows = {}
    for yy in range(47, 73):
        if yy < 57:
            cape_rows[yy] = (30, "cTTt..............................tTTc")
        elif yy < 66:
            cape_rows[yy] = (31, "cTTt............................tTTc")
        else:
            cape_rows[yy] = (32, "cttc..........................cttc")
    apply_mask_rows(cell, cape_rows, BR_CMAP, dx=0, dy=dy_up)

    # 2. Organic tapered legs & boots grounded at y=93
    _paint_baron_tapered_legs(cell, l_lift, r_lift, dy_pelvis=dy_up)

    # 3. Broad Olive-Green & Steel Armor + Gold-Studded Gorget + Layered Tassets & Cream Tabard
    torso_c = {
        38: "..........qGGGGGGGGGGGGGq..........",
        39: "......qGGGGGGGGGYYYGGGGGGGGGq......",
        40: "...kGGaaAAAAaaGGYGYGGaaAAAAaaGGk...",
        41: ".oGhmhAAwwAAmmGGGGGGGmmAAwwAAhmhGo.",
        42: "oGhhmmhhAAAAmmhGGGGGhmmAAAAhhmmhhGo",
        43: "oGhmmmhhsAAAsmhhhhhhmsAAAsmmmmmhGo",
        44: "oGmmddddksAAmmhGGGGGhmmAAAsddddmmGo",
        45: ".kGGGGGGkssAAmmhGGGhmAAAsskGGGGGGk.",
        46: "..kkkkkkkssAAmmmdwdmmmAAsskkkkkkk..",
        47: "......osAAmmhhaGYGaahhmmAAso.......",
        48: "......osAmmhhhAAwAAhhhmmAAso.......",
        49: "......osAmmhhhAAaAAhhhmmAAso.......",
        50: "......osAmmmddAAaAAddmmmAAso.......",
        51: "......osddddAAaAaAAddddAAso........",
        52: "......oqGGGGGGGGGGGGGGGGGGqo.......",
        53: "......luuuuuuGGGGGGGGuuuuuul.......",
        54: "......lUUUUUUGYYGGYYGUUUUUUl.......",
        55: "......luuuuuuGGGGGGGGuuuuuul.......",
        56: "......oGmmhGGkWWWWWWkGGhmmGo.......",
        57: "......oGmmmGGkWTTTTWkGGmmmGo.......",
        58: "......odmmmsGkWTYYTWkGsmmmdo.......",
        59: "......oddddsGkWTGGTWkGsddddo.......",
        60: "......oGGGGsGkWTTTTWkGsGGGGo.......",
        61: "......oooooo..kWTTWk..oooooo.......",
        62: "..............kGGGGk...............",
        63: "...............kkkk................",
    }
    torso_centered = {yy + 1: (48 - len(pat) // 2, pat) for yy, pat in torso_c.items()}
    apply_mask_rows(cell, torso_centered, BR_CMAP, dx=0, dy=dy_up)

    # 4. Iconic Baron Head (`baron_0.png`): Gold Spike + Steel/Olive Slotted Visor Helm + Cheek Guards + Curled Mustache + Beard!
    # Strict 28-char x=34..61: L-eye x=43..45, Gap x=46..49 (4px), R-eye x=50..52!
    helm_head = {
        10: "............qYYq............",
        11: "...........qGYYGq...........",
        12: "..........qGGYYGGq..........",
        13: ".........kssGYYGssk.........",
        14: ".......kAAmmhGGhmmAAk.......",
        15: "......kAmmhhhhhhhmAAk.......",
        16: ".....kAAmmhGYYYYGhmmAAk.....",
        17: ".....kAmdGGYYYYYYGGdmAk.....",
        18: "....kAmGGYYVVYYVVYYGGmAk....",
        19: "....kAGGYYVVGGYYVVYYGGAk....",
        20: "....kAGGYVVGGYYYYGGVVYGAk...",
        21: "....kAGGGGGGGGGGGGGGGGGAk...",
        22: "....kAqqqqqqqqqqqqqqqqqAk...",
        23: "....kAsZZZbbbbFFbbbbZZZsAk..",
        24: "....kAsSS" + "FFFFFFFFFFF" + "SsAk..",
    }
    # Let's build rows 10..39 with exact 28-char centering at x=34..61 and strict 4px eye gap at y=27..28!
    head_strict = {
        10: (34, "............qYYq............"),
        11: (34, "...........qGYYGq..........."),
        12: (34, "..........qGGYYGGq.........."),
        13: (34, ".........kssGYYGssk........."),
        14: (34, ".......kAAmmhGGhmmAAk......."),
        15: (34, "......kAmmhhhhhhhhmmAk......"),
        16: (34, ".....kAAmmhGYYYYYYhmmAAk...."),
        17: (34, ".....kAmdGGYYYYYYYYGGdmAk..."),
        18: (34, "....kAmGGYYVVYYYYVVYYGGmAk.."),
        19: (34, "....kAGGYYVVGGYYGGVVYYGGAk.."),
        20: (34, "....kAGGYVVGGYYYYGGVVYGGAk.."),
        21: (34, "....kAGGGGGGGGGGGGGGGGGGAk.."),
        22: (34, "....kAqqqqqqqqqqqqqqqqqqAk.."),
        23: (34, "....kAsZ" + "bbbbFFFFbbbb" + "ZsAk.."),
        24: (34, "....kAsS" + "FFFFFFFFFFFS" + "SsAk.."),
        25: (34, "....kAsS" + "ELLLFFFFLLLE" + "SsAk.."),
        26: (34, "....kAsS" + "FFFFFFFFFFFF" + "SsAk.."),  # place eyes at y=27..28!
    }
    head_strict = {
        10: (34, "............qYYq............"),
        11: (34, "...........qGYYGq..........."),
        12: (34, "..........qGGYYGGq.........."),
        13: (34, ".........kssGYYGssk........."),
        14: (34, ".......kAAmmhGGhmmAAk......."),
        15: (34, "......kAmmhhhhhhhhmmAk......"),
        16: (34, ".....kAAmmhGYYYYYYhmmAAk...."),
        17: (34, ".....kAmdGGYYYYYYYYGGdmAk..."),
        18: (34, "....kAmGGYYVVYYYYVVYYGGmAk.."),
        19: (34, "....kAGGYYVVGGYYGGVVYYGGAk.."),
        20: (34, "....kAGGYVVGGYYYYGGVVYGGAk.."),
        21: (34, "....kAGGGGGGGGGGGGGGGGGGAk.."),
        22: (34, "....kAqqqqqqqqqqqqqqqqqqAk.."),
        23: (34, "....kAsZ" + "SSSSFFFFSSSS" + "ZsAk.."),
        24: (34, "....kAsS" + "BBBBFFFFBBBB" + "SsAk.."),  # Thick warm brows!
        25: (34, "....kAsS" + "FFFFFFFFFFFS" + "SsAk.."),
        26: (34, "....kAsS" + "ELLLFFFFLLLE" + "SsAk.."),
        27: (34, "....kAsS" + "EQPIFFFFIPQE" + "SsAk.."),  # Left x43..45, Gap x46..49 (4px), Right x50..52!
        28: (34, "....kAsS" + "SIRIFFFFIRIS" + "SsAk.."),
        29: (34, "....kAsS" + "CCFFFNFFFFCC" + "SsAk.."),
        30: (34, "....kAOb" + "BrrFFFFFFrrB" + "bOAk.."),  # Curled mustache tips!
        31: (34, ".....OOb" + "BBBBSSSSBBBB" + "bOO..."),
        32: (34, ".....Obb" + "BBBFFFFFFBBB" + "bbO..."),  # Warm friendly chin peek
        33: (34, ".....Obb" + "BBrrBBBBrrBB" + "bbO..."),
        34: (34, "......Ob" + "BBBBBBBBBBBB" + "bO...."),
        35: (34, ".......O" + "bBrrrrrrrrBb" + "O....."),
        36: (34, "........" + "ObBBBBBBBBbO" + "......"),
        37: (34, "........" + ".ObbbbbbbbO." + "......"),
        38: (34, "........" + "..OOOOOOOO.." + "......"),
    }
    for yy, (x0, pat) in list(head_strict.items()):
        head_strict[yy] = (x0, pat.ljust(28, ".")[:28])
    apply_mask_rows(cell, head_strict, BR_CMAP, dx=0, dy=dy_up)

    # 5. Right Arm (viewer-left, seated cleanly into pauldron) + Beefy Flanged Warhammer
    r_arm_rows = {
        45: (27, "oGmmAAho"),
        46: (27, "okssAAko"),
        47: (27, "okAAAAko"),
        48: (27, "okAAAAk."),
        49: (27, "oqGGGGq."),
        50: (27, "oksAAk.."),
        51: (26, "kqGYYGq."),
        52: (26, "kssAAk.."),
        53: (26, "kGGGGk.."),
        54: (26, "kssssk.."),
        55: (27, "kkkk...."),
    }
    apply_mask_rows(cell, r_arm_rows, BR_CMAP, dx=0, dy=dy_up + hm_dy)
    _paint_baron_warhammer(cell, hx=26, hy=53, dx=0, dy=dy_up + hm_dy, dark=(col == 4))

    # 6. Left Arm (viewer-right, seated into pauldron) + Large Heavy Kite Shield with Gold Windbell Emblem!
    l_arm_rows = {
        45: (61, "ohAAmmGo"),
        46: (61, "okAAssko"),
        47: (62, "okAAAAko"),
        48: (62, "kAAssko."),
        49: (63, "qGGGGqo."),
        50: (63, "kAAssk.."),
    }
    apply_mask_rows(cell, l_arm_rows, BR_CMAP, dx=0, dy=dy_up + sh_dy)
    _paint_baron_kite_shield(cell, sx=56, sy=45, dx=0, dy=dy_up + sh_dy, back_face=False)

    return warm_border_guard(cell)


def _render_baron_back_cell(col: int) -> np.ndarray:
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    dy_up = 1 if col == 1 else (-1 if col in (2, 4) else 0)
    l_lift = 3 if col == 2 else (1 if col == 3 else 0)
    r_lift = 3 if col == 4 else (1 if col == 5 else 0)
    sh_dy = -1 if col == 2 else (1 if col == 4 else 0)
    hm_dy = 1 if col == 2 else (-1 if col == 4 else 0)

    _paint_baron_tapered_legs(cell, l_lift, r_lift, dy_pelvis=dy_up)
    # Left & Right arms connecting pauldrons solidly to shield & warhammer (zero floating weapon!)
    back_l_arm = {
        45: (27, "oGmmAAko"),
        46: (26, "okssAAko"),
        47: (26, "okAAAAk."),
        48: (26, "oqGGGGq."),
        49: (26, "oksAAk.."),
    }
    back_r_arm = {
        45: (61, "okAAmmGo"),
        46: (62, "okAAssko"),
        47: (62, "kAAAAko."),
        48: (63, "qGGGGqo."),
        49: (63, "kAAssk.."),
        50: (64, "kssAAk.."),
        51: (64, "qGYYGq.."),
        52: (65, "kssssk.."),
    }
    apply_mask_rows(cell, back_l_arm, BR_CMAP, dx=0, dy=dy_up + sh_dy)
    apply_mask_rows(cell, back_r_arm, BR_CMAP, dx=0, dy=dy_up + hm_dy)
    _paint_baron_kite_shield(cell, sx=20, sy=45, dx=0, dy=dy_up + sh_dy, back_face=True)
    _paint_baron_warhammer(cell, hx=69, hy=53, dx=0, dy=dy_up + hm_dy, dark=(col == 2))

    back_armor = {
        37: "..........qGGGGGGGGGGGGGGGq..........",
        38: "......qGGGGGGGGGGGGGGGGGGGGGGGq......",
        39: "...kGGaaAAAAaaGGGGGGGGGaaAAAAaaGGk...",
        40: ".oGhmhAAwwAAmmGGGGGGGGGmmAAwwAAhmhGo.",
        41: "oGhhmmhhAAAAmmhGGGGGGGhmAAAAhhmmhhGo",
        42: "oGhmmmhhsAAAsmGGGGGGGGmsAAAsmmmmmhGo",
        43: ".kGGGGGGkssGGGGGGGGGGGGGGsskGGGGGGk.",
        44: "..kkkkkkkssGGGGGGGGGGGGGGsskkkkkkk..",
    }
    apply_mask_rows(cell, {yy: (48 - len(pat) // 2, pat) for yy, pat in back_armor.items()}, BR_CMAP, dx=0, dy=dy_up)

    sway = -1 if col == 2 else (1 if col == 4 else 0)
    cape_back = {}
    for yy in range(42, 75):
        t = (yy - 42) / 32.0
        half_w = int(round(12 + t * 5))
        x0 = 48 - half_w + int(round(sway * t))
        w = half_w * 2
        chars = ["c"]
        for ix in range(1, w - 1):
            if yy >= 72:
                chars.append("G" if yy == 73 else "g")
            elif ix <= 3 or ix >= w - 4 or ix in (6, 7, w - 8, w - 7):
                chars.append("t")
            elif (w // 2 - 4 <= ix <= w // 2 + 4) and yy < 57:
                chars.append("W")
            else:
                chars.append("T")
        chars.append("c")
        cape_back[yy] = (x0, "".join(chars))
    apply_mask_rows(cell, cape_back, BR_CMAP, dx=0, dy=dy_up)

    # Continuous back of helmet (olive-green + steel crest + gold rim, matching baron_0.png) + back hair + gold collar
    helm_back_full = {
        10: "............qYYq............",
        11: "...........qGYYGq...........",
        12: "..........qGGYYGGq..........",
        13: ".........kssGYYGssk.........",
        14: ".......kAAmmhGGhmmAAk.......",
        15: "......kAmmhhhhhhhhmmAk......",
        16: ".....kAAmmhhaaaahhmmAAk.....",
        17: ".....kAmmmmhawwahmmmmAk.....",
        18: "....oGmmhhhhaGGahhhhmmGo....",
        19: "....oGmmmmhhaGGahhmmmmmGo...",
        20: "....oGmmmmmmhGGhmmmmmmmGo...",
        21: "....oGmmmddmhGGhmddmmmmGo...",
        22: "....kAsmmddmmGGmmddmmmsAk...",
        23: "....kAAsmddddGGddddmmsAAk...",
        24: "....kAAmddddGGGGddddmmAAk...",
        25: "....kAssddddGGGGddddssAAk...",
        26: "....kssGGGGGGGGGGGGGGssAk...",
        27: ".....kssGGYYYYYYYYGGssk.....",
        28: ".....kssAAssssssssAAssk.....",
        29: "......kssOObbBBbbOOssk......",
        30: ".......kOObbBBBBbbOOk.......",
        31: "........ObbbBBBBbbbO........",
        32: "........ObbbbBBbbbbO........",
        33: "........ObbbbbbbbbbO........",
        34: ".......qGGGGGGGGGGGGq.......",
        35: "......qGYYYYYYYYYYYYGq......",
        36: "......qGGGGGGGGGGGGGGq......",
        37: ".......qqqqqqqqqqqqqq.......",
    }
    apply_mask_rows(cell, {yy: (48 - len(pat) // 2, pat) for yy, pat in helm_back_full.items()}, BR_CMAP, dx=0, dy=dy_up)
    return warm_border_guard(cell)


def _render_baron_side_cell(col: int) -> np.ndarray:
    """Right-facing (+x) Baron with ZERO floating head gap, full armor profile, kite shield & warhammer."""
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    dy_up = 1 if col == 1 else (-1 if col in (2, 4) else 0)
    l_dx, r_dx, l_lift, r_lift, l_dark, r_dark = {
        0: (-2,  3, 0, 0, True,  False),
        1: (-2,  3, 0, 0, True,  False),
        2: (-6,  6, 2, 0, True,  False),
        3: (-2,  2, 2, 0, True,  False),
        4: ( 6, -6, 0, 2, False, True),
        5: ( 2, -2, 0, 2, False, True),
    }[col]
    hm_sw = -2 if col == 2 else (2 if col == 4 else 0)
    sh_sw = 1 if col == 2 else (-1 if col == 4 else 0)

    def draw_side_leg(hip_x: int, foot_dx: int, lift: int, dark: bool) -> None:
        lm = BR_LTH_DK if dark else BR_LTH_MD
        lh = BR_LTH_MD if dark else BR_LTH_HI
        om = BR_OLV_DK if dark else BR_OLV_MD
        oh = BR_OLV_DK if dark else BR_OLV_HI
        sm = BR_STL_DK if dark else BR_STL_MD
        sh = BR_STL_DK if dark else BR_STL_HI
        pt = BR_PNT_DK if dark else BR_PNT_MD
        leg_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
        paint_capsule(leg_mask, float(hip_x), 61.0 + dy_up, float(hip_x) + foot_dx * 0.52, 76.0 + dy_up, 4.0, 3.2)
        paint_capsule(leg_mask, float(hip_x) + foot_dx * 0.52, 76.0 + dy_up, float(hip_x) + foot_dx, 89.5 - lift, 3.2, 2.5)
        paint_ellipse(leg_mask, float(hip_x) + foot_dx + 1.5, 90.5 - lift, 4.8, 2.2)
        leg_mask[93:, :] = False
        layer = np.zeros_like(cell)
        ys, xs = np.where(leg_mask)
        for yy, xx in zip(ys, xs):
            if yy < 71 + dy_up:
                layer[yy, xx] = pt
            elif yy < 78 + dy_up:
                layer[yy, xx] = om if dark else (oh if xx >= hip_x + foot_dx * 0.2 else om)
            elif yy < 87 - lift:
                layer[yy, xx] = lm if dark else (lh if xx >= hip_x + foot_dx * 0.2 else lm)
            elif yy >= 91 - lift:
                layer[yy, xx] = BR_LTH_OL if dark else BR_LTH_DK
            elif xx >= hip_x + foot_dx + 2:
                layer[yy, xx] = sm if dark else sh
            else:
                layer[yy, xx] = lm if dark else lh
        layer = add_selout_border(layer, BR_LTH_OL)
        ml = layer[:, :, 3] > 0
        cell[ml] = layer[ml]

    if l_dark:
        draw_side_leg(46, l_dx, l_lift, True)
    else:
        draw_side_leg(46, r_dx, r_lift, True)

    # Cream cape billowing smoothly behind (-x)
    cape_side = {}
    for yy in range(41, 74):
        t = (yy - 41) / 32.0
        x_back = int(round(34 - t * 6 + (1 if col in (2, 4) else 0)))
        w = int(round(8 + t * 5))
        pat = "c" + ("W" if yy < 51 else ("G" if yy >= 71 else "T")) * (w - 2) + "c"
        cape_side[yy] = (x_back, pat)
    apply_mask_rows(cell, cape_side, BR_CMAP, dx=0, dy=dy_up)

    # Large Heavy Kite Shield held forward on far arm (+x)
    _paint_baron_kite_shield(cell, sx=52, sy=45, dx=sh_sw, dy=dy_up, back_face=False)

    if not l_dark:
        draw_side_leg(46, l_dx, l_lift, False)
    else:
        draw_side_leg(46, r_dx, r_lift, False)

    # Solid broad olive-green & steel armor torso + gold gorget reaching y=36..68 (ZERO neck gap!)
    side_torso = {
        36: (38, "qGGGGGGGGGGGGGGq"),
        37: (37, "qGYYYYYYYYYYYYYGq"),
        38: (36, "kGGaaAAAAAAAAAAAGGk"),
        39: (35, "oGhmhAAwwAAmmGGGGGGmo"),
        40: (35, "oGhhmmhhAAAmmhGGGGGmo"),
        41: (35, "oGhmmmhhsAAmmhGGGGmmo"),
        42: (35, "oGmmddddksAAmmhhhhmmo"),
        43: (35, "oGGGGGGGGGGGGGGGGGGGo"),
        44: (36, "osAAmmhhaAAAAhhmmAAs"),
        45: (36, "osAmmhhhAAwAAhhhmmAs"),
        46: (36, "osAmmmddAAAAAddmmmAs"),
        47: (36, "osddddAAaAAaAAddddAs"),
        48: (36, "osddddmmmmmmmmddddAs"),
        49: (36, "oqGGGGGGGGGGGGGGGGqo"),
        50: (36, "luuuuuuuGGGGuuuuuuul"),
        51: (36, "lUUUUUUUGYYGUUUUUUUl"),
        52: (36, "luuuuuuuGGGGuuuuuuul"),
        53: (36, "oGmmhGGkWWWWkGGhmmGo"),
        54: (36, "oGmmmGGkWTTWkGGmmmGo"),
        55: (36, "odmmmsGkWYYWkGsmmmdo"),
        56: (37, "oddddsGkWTTWkGsdddo"),
        57: (37, "oGGGGsGkWWWWkGsGGGo"),
        58: (37, "kpppppppppppppppppk"),
        59: (38, "kppppppppppppppppk"),
        60: (39, "kkkkkkkkkkkkkkkk"),
    }
    apply_mask_rows(cell, {y - 1: v for y, v in side_torso.items()}, BR_CMAP, dx=0, dy=dy_up)

    # Profile Baron Helm & Bearded Face seated deep into y=35..39 gorget (ZERO gap!)
    side_helm = {
        10: (43, "...qYYq..."),
        11: (42, "..qGYYGq.."),
        12: (41, ".qGGYYGGq."),
        13: (40, "kssGYYGssk"),
        14: (38, "kAAmmhGGhmmAAk"),
        15: (37, "kAmmhhhhhhhhmmAk"),
        16: (36, "kAAmmhGYYYYYYhmAAk"),
        17: (36, "kAmdGGYYYYYYYYGGmAk"),
        18: (36, "kAmGGYYVVYYVVYYGGmAk"),
        19: (36, "kAGGYYVVGGYYVVYYGGAk"),
        20: (36, "kAGGYVVGGYYYYGGVVYGAk"),
        21: (36, "kAGGGGGGGGGGGGGGGGGAk"),
        22: (36, "kAqqqqqqqqqqqqqqqqqAk"),
        23: (36, "kAAsssZZZZFFFFSSSSsAk"),
        24: (36, "kAAsssSSBBBBFFFFSSsAk"),
        25: (36, "kAAsssSSEQQPFFFFFSsAk"),
        26: (36, "kAAsssSSSIRIFFFFFSsAk"),
        27: (37, "kAAsssSSCCFFFFFFFSsAk"),
        28: (37, "kAAsssZZOBBrrrrBBbOO."),
        29: (38, "kAAsssObbBBBBBBBBbOO."),
        30: (38, ".kAsssObbBBrrrrBBbO.."),
        31: (38, ".kAsssObbbbBBBBBBbO.."),
        32: (39, "..kAssObbbbBBBBbbOO.."),
        33: (39, "..kAsObbbbbbbbbbbO..."),
        34: (39, "...kAOObbbbbbbbbOO..."),
    }
    apply_mask_rows(cell, {yy + 2: v for yy, v in side_helm.items()}, BR_CMAP, dx=0, dy=dy_up)

    # Near arm + Chunky Flanged Warhammer held cleanly forward/chest-high (zero beard/face overlap!)
    near_arm = {
        44: (41, "oGmmAAhGo"),
        45: (41, "oGmmmAAho"),
        46: (41, "oGGGGGGGo"),
        47: (42, "kssAAssk"),
        48: (42, "kssAAssk"),
        49: (43, "qGGGGq"),
        50: (43, "kssAAk"),
        51: (44, "qGYYGq"),
        52: (44, "kssssk"),
    }
    apply_mask_rows(cell, near_arm, BR_CMAP, dx=hm_sw, dy=dy_up)
    _paint_baron_warhammer(cell, hx=45, hy=56, dx=hm_sw, dy=dy_up, dark=False, tilted_side=True)

    return warm_border_guard(cell)


def build_baron() -> np.ndarray:
    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    for col in range(COLS):
        set_cell(sheet, 0, col, _render_baron_front_cell(col))
        set_cell(sheet, 1, col, _render_baron_back_cell(col))
        c2 = _render_baron_side_cell(col)
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


# ---------------------------------------------------------------------------
# 2. UNIQUE ELITE MONSTER: 古碑疾风骑士 · 阿尔瓦 (y=1..93 -> 93px towering stature!)
# ---------------------------------------------------------------------------

RK_OL   = rgba(46, 62, 58)
RK_JDDK = rgba(46, 84, 76)
RK_JDMD = rgba(68, 122, 108)
RK_JDHI = rgba(102, 166, 146)
RK_JDSP = rgba(144, 208, 186)

RK_BRDK = rgba(114, 88, 48)
RK_BRMD = rgba(166, 130, 68)
RK_BRHI = rgba(218, 182, 100)

RK_CLK_OL = rgba(46, 58, 64)
RK_CLK_DK = rgba(48, 72, 74)
RK_CLK_MD = rgba(64, 102, 98)
RK_CLK_HI = rgba(94, 144, 134)

RK_VOID = rgba(36, 42, 46)
RK_CY_DK = rgba(44, 186, 176)
RK_CY_HI = rgba(124, 250, 234)
RK_GL_HI = rgba(254, 228, 126)

RK_SW_OL = rgba(52, 62, 68)
RK_SW_DK = rgba(76, 94, 102)
RK_SW_MD = rgba(128, 154, 164)
RK_SW_HI = rgba(196, 218, 226)

RK_CMAP: dict[str, tuple[int, int, int, int] | None] = {
    ".": None,
    "O": RK_OL, "D": RK_JDDK, "M": RK_JDMD, "H": RK_JDHI, "S": RK_JDSP,
    "b": RK_BRDK, "B": RK_BRMD, "Y": RK_BRHI,
    "c": RK_CLK_OL, "k": RK_CLK_DK, "e": RK_CLK_MD, "l": RK_CLK_HI,
    "V": RK_VOID, "C": RK_CY_DK, "Q": RK_CY_HI, "G": RK_GL_HI,
    "K": RK_SW_OL, "s": RK_SW_DK, "i": RK_SW_MD, "w": RK_SW_HI,
}


def _paint_ruin_greatsword(
    cell: np.ndarray,
    gx: int,
    gy: int,
    dx: int = 0,
    dy: int = 0,
    side_angle: bool = False,
) -> None:
    """Paint towering 44px weathered-steel rune greatsword with bronze crossguard & cyan-gold fuller."""
    if not side_angle:
        rows = {
            gy - 43: (gx - 1, "..w.."),
            gy - 42: (gx - 1, ".KwK."),
            gy - 41: (gx - 2, ".KwiK."),
            gy - 40: (gx - 2, "KwiwiK"),
            gy - 39: (gx - 2, "KwQQiK"),
        }
        for yy in range(gy - 38, gy - 5):
            rune_ch = "G" if (yy % 7 == 0) else ("Q" if (yy % 2 == 0) else "C")
            rows[yy] = (gx - 3, f"Kwi{rune_ch}isK")
        rows.update({
            gy - 5: (gx - 4, "bBBBBBBBb"),
            gy - 4: (gx - 6, "bBBYYQGYYBBBb"),
            gy - 3: (gx - 5, ".bBBBBBBBBBb."),
            gy - 2: (gx - 1, ".ODO."),
            gy - 1: (gx - 1, ".ODO."),
            gy + 0: (gx - 1, ".ODO."),
            gy + 1: (gx - 1, ".ODO."),
            gy + 2: (gx - 2, ".bBYBb."),
        })
        apply_mask_rows(cell, rows, RK_CMAP, dx=dx, dy=dy)
    else:
        # Broad weathered-steel diagonal greatsword sweeping powerfully forward (34px!)
        blade_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
        paint_capsule(blade_mask, float(gx + dx), float(gy + dy), float(gx + 30 + dx), float(gy - 30 + dy), 3.3, 1.5)
        b_layer = np.zeros_like(cell)
        ys, xs = np.where(blade_mask)
        for yy, xx in zip(ys, xs):
            t_along = ((xx - (gx + dx)) + ((gy + dy) - yy)) * 0.5
            perp = (xx - (gx + dx)) - ((gy + dy) - yy)
            if abs(perp) < 0.7 and 3 <= t_along <= 27:
                b_layer[yy, xx] = RK_GL_HI if (int(t_along) % 6 == 0) else (RK_CY_HI if (int(t_along) % 2 == 0) else RK_CY_DK)
            elif perp < 0:
                b_layer[yy, xx] = RK_SW_HI if perp > -1.8 else RK_SW_MD
            else:
                b_layer[yy, xx] = RK_SW_MD if perp < 1.8 else RK_SW_DK
        b_layer = add_selout_border(b_layer, RK_SW_OL)
        mb = b_layer[:, :, 3] > 0
        cell[mb] = b_layer[mb]
        guard_rows = {
            gy - 3: (gx - 3, "bBBYQG"),
            gy - 2: (gx - 4, "bBBGYBBb"),
            gy - 1: (gx - 3, ".bBBBBb."),
            gy + 0: (gx - 4, "ODDO"),
            gy + 1: (gx - 5, "ODDO"),
            gy + 2: (gx - 6, "bBYBb"),
        }
        apply_mask_rows(cell, guard_rows, RK_CMAP, dx=dx, dy=dy)


def _paint_rk_tapered_legs(cell: np.ndarray, l_lift: int, r_lift: int, dy_pelvis: int = 0) -> None:
    """Heavy tapered jade-bronze armored thighs, fluted knee plates & grounded 3/4 sabatons at y=93."""
    pelvis_rows = {
        56: (35, "ODDDDDDDDDDDDDDDDDDDDDDDDO"),
        57: (35, "ODDDMMMMDDDDDDDDDDMMMMDDDO"),
        58: (35, "ODDDDDDDDDDDDDDDDDDDDDDDDO"),
        59: (35, "ODDDMMMMDDDDDDDDDDMMMMDDDO"),
        60: (35, "ODDDDDDDDDDDDDDDDDDDDDDDDO"),
    }
    apply_mask_rows(cell, pelvis_rows, RK_CMAP, dx=0, dy=dy_pelvis)

    def draw_leg(cx: float, lift: int, dark: bool) -> None:
        m_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
        paint_capsule(m_mask, cx, 58.0 + dy_pelvis, cx, 75.0 - lift * 0.5, 4.6, 3.5)
        paint_capsule(m_mask, cx, 75.0 - lift * 0.5, cx, 89.5 - lift, 3.5, 2.9)
        paint_ellipse(m_mask, cx + (-0.6 if cx < 48 else 0.6), 90.5 - lift, 4.6, 2.2)
        m_mask[93:, :] = False

        layer = np.zeros_like(cell)
        ys, xs = np.where(m_mask)
        for yy, xx in zip(ys, xs):
            dx_c = xx - cx
            if yy in (68 + dy_pelvis, 75 - lift // 2, 85 - lift):
                layer[yy, xx] = RK_BRDK if dark else RK_BRMD
            elif abs(dx_c) < 0.7 and (78 - lift <= yy <= 83 - lift):
                layer[yy, xx] = RK_CY_DK if dark else RK_CY_HI
            elif yy >= 91 - lift:
                layer[yy, xx] = RK_OL if dark else RK_JDDK
            else:
                layer[yy, xx] = RK_JDDK if dark else (RK_JDHI if dx_c < -0.5 else RK_JDMD)
        layer = add_selout_border(layer, RK_OL)
        ml = layer[:, :, 3] > 0
        cell[ml] = layer[ml]

    if l_lift >= 2:
        draw_leg(40.5, l_lift, True)
        draw_leg(54.5, r_lift, False)
    elif r_lift >= 2:
        draw_leg(54.5, r_lift, True)
        draw_leg(40.5, l_lift, False)
    else:
        draw_leg(40.5, l_lift, False)
        draw_leg(54.5, r_lift, False)


def _render_rk_front_cell(col: int) -> np.ndarray:
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    dy_up = 1 if col == 1 else (-1 if col in (3, 5) else 0)
    l_lift = 3 if col == 4 else (1 if col == 5 else 0)
    r_lift = 3 if col == 2 else (1 if col == 3 else 0)
    sw_dy = -1 if col == 2 else (1 if col == 4 else 0)
    off_dy = 1 if col == 2 else (-1 if col == 4 else 0)

    # 1. Tattered emerald-slate wind cloak behind legs & shoulders
    cloak_rows = {}
    for yy in range(36, 82):
        if yy < 52:
            cloak_rows[yy] = (27, "clleeeee..........................eeeeellc")
        elif yy < 66:
            cloak_rows[yy] = (28, "ceeeeeee........................eeeeeeekc.")
        elif yy < 76:
            cloak_rows[yy] = (29, "ceeeeeek........................kkkkkkc...")
        elif yy < 79:
            cloak_rows[yy] = (29, "ceckckc..........................ckckkc...")
        else:
            cloak_rows[yy] = (30, "cc..c..............................c..c...")
    apply_mask_rows(cell, cloak_rows, RK_CMAP, dx=0, dy=dy_up)

    # 2. Tapered armored legs grounded at y=93
    _paint_rk_tapered_legs(cell, l_lift, r_lift, dy_pelvis=dy_up)

    # 3. Broad Jade-Bronze Chestplate + Gale Aura Pauldrons + Connected Waist & Tassets (y=28..64)
    aura_top = "Q..C" if col % 2 == 0 else "C..Q"
    torso_c = {
        28: f"..{aura_top}............................{aura_top[::-1]}..",
        29: ".CQQ..bbbbBBBB............BBBBbbbb..QQC.",
        30: "CQ..bBYSSSHHHHBBb......bBBHHHHSSSYBb..QC",
        31: "O.bBYSHHHMMMMMMHHBb..bBHHMMMMMMHHHHSYBb.O",
        32: "ObBSHHMMMMDDMMMMMHHBBHHMMMMMDDMMMMHHHSBbO",
        33: "OBSHMMDDDD..MMMMMMQGGQMMMMMM..DDDDMMHSBO",
        34: "OBBMMMDDDD..MMMHMGGGGGGMHMMM..DDDDMMMBBO",
        35: "OBBBMMMMDD..MMHHMQQCCQQMHHMM..DDMMMMBBBO",
        36: ".OOOOOOOO...OMMMMQMMMMQMMMO...OOOOOOOO.",
        37: "..........OMMMHHHHQMMMMQHHHHMMMO..........",
        38: "..........OMMMMQQQQMMMMQQQQMMMMO..........",
        39: "..........OMMMMCGGGGGGCQMMMMMMMO..........",
        40: "..........OMMMMDMMMMMMMDMMMMMMMO..........",
        41: "..........OMMMMDDDDDDDDDMMMMMMMO..........",
        42: "..........OMMMMDDDDQDDDDMMMMMMMO..........",
        43: ".........OBBBBBBBBBGYGBBBBBBBBBBO.........",
        44: "........bBBBBBBBBBBYYGBBBBBBBBBBBb........",
        45: "........OMMMMHMMbBeeeeeBbMMMHMMMMO........",
        46: "........OMMMMHMMbBeQQQebBMMMHMMMMO........",
        47: "........OMMMMDMMbBeCCCebBMMMDMMMMO........",
        48: "........OMMMMDMMbBeeeeebBMMMDMMMMO........",
        49: "........OMMMMDDMbBeeeeebBMMMDDMMMO........",
        50: "........OMMMMDDMceeeeeecBMMMDDMMMO........",
        51: "........OBBBBBBBceeeeeecBBBBBBBBBO........",
        52: "........OMMMMHMMcekkkkecMMMMHMMMMO........",
        53: "........OMMMMDDMckkkkkkcMMMMDDMMMO........",
        54: "........OBBBBBBb.ckkkkc.bBBBBBBBBO........",
        55: ".........OOOOOO..ckkkkc..OOOOOOO..........",
        56: "..................ckkc....................",
        57: "...................cc.....................",
    }
    apply_mask_rows(cell, {yy: (48 - len(pat) // 2, pat) for yy, pat in torso_c.items()}, RK_CMAP, dx=0, dy=dy_up)

    # 4. Towering Sweeping Crescent Horned Helm (`y=1..30` -> total height 93px!)
    helm_raw = {
        1:  "bY..................................Yb",
        2:  "bBYb..............................bYBb",
        3:  ".OBYb............................bYBO.",
        4:  "..OBYb...........bBBb...........bYBO..",
        5:  "...OBYb.........bBYYBb.........bYBO...",
        6:  "....OBMb.......OBBYGYBO.......bMBO....",
        7:  ".....ODMb.....OHHHMMHHHO.....bMDO.....",
        8:  "......ODMb...OHHHHMMHHHHO...bMDO......",
        9:  ".......ODMb.OHHHHHMMHHHHHO.bMDO.......",
        10: "........OOMMMMMMMQGGQMMMMMMMOO........",
        11: ".........OMMMMMHHQCCQHHMMMMMO.........",
        12: "........OMMMMMMHHHHHHHHMMMMMMO........",
        13: "........OMMMMMDDDDDDDDDDMMMMMO........",
        14: "........OMMMMMBBBBBBBBBBBMMMMO........",
        15: "........OMMMVVVVVVVVVVVVVVMMMO........",
        16: "........OMMVQQQQGGGGGGQQQQVMMO........",
        17: "........OMMVVCCVVVVVVVVCCVVMMO........",
        18: "........OMMMMMBBBBBBBBBBBMMMMO........",
        19: "........ODMMMHHHHHHHHHHHHMMMDO........",
        20: "........ODDMMMHHHHHHHHHHMMMMDO........",
        21: ".........ODDMMMBBBBBBBBMMMMDO.........",
        22: ".........OODDMMMDDDDDDMMMMDDO.........",
        23: "..........OODDBBBBBBBBBBDDOO..........",
        24: "...........OOODDDDDDDDDDOOO...........",
        25: "............OOBBBBBBBBBBBOO...........",
        26: "............OMMMMMMMMMMMMMO...........",
        27: ".............OBBBBBBBBBBBO............",
        28: "..............OOOOOOOOOOO.............",
    }
    apply_mask_rows(cell, {yy: (48 - len(pat) // 2, pat) for yy, pat in helm_raw.items()}, RK_CMAP, dx=0, dy=dy_up)

    # 5. Right Arm + Massive 44px Weathered-Steel Rune Greatsword (viewer-left)
    r_arm = {
        38: (27, "ODMMHO"),
        39: (27, "ODMMHO"),
        40: (26, "OBBBBO"),
        41: (26, "ODMMO"),
        42: (26, "ODMMO"),
        43: (25, "OBBYBO"),
        44: (25, "ODDDDO"),
    }
    apply_mask_rows(cell, r_arm, RK_CMAP, dx=0, dy=dy_up + sw_dy)
    _paint_ruin_greatsword(cell, gx=26, gy=45, dx=0, dy=dy_up + sw_dy, side_angle=False)

    # 6. Left Arm + Gale Rune Gauntlet-Buckler (viewer-right)
    l_arm = {
        38: (63, "OHMMDO"),
        39: (63, "OHMMDO"),
        40: (64, "OBBBBO"),
        41: (64, "OMMDO"),
        42: (64, "OMMDO"),
        43: (64, "OBYBO"),
        44: (63, "ObBGYBb"),
        45: (63, "OMQCCMO"),
        46: (64, "ODDDDO"),
    }
    apply_mask_rows(cell, l_arm, RK_CMAP, dx=0, dy=dy_up + off_dy)

    return warm_border_guard(cell)


def _render_rk_back_cell(col: int) -> np.ndarray:
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    dy_up = 1 if col == 1 else (-1 if col in (3, 5) else 0)
    l_lift = 3 if col == 2 else (1 if col == 3 else 0)
    r_lift = 3 if col == 4 else (1 if col == 5 else 0)
    sw_dy = -1 if col == 4 else (1 if col == 2 else 0)

    _paint_rk_tapered_legs(cell, l_lift, r_lift, dy_pelvis=dy_up)
    # Armored arm connecting right pauldron to greatsword hilt
    apply_mask_rows(cell, {
        38: (63, "OHMMDO"),
        39: (63, "OHMMDO"),
        40: (64, "OBBBBO"),
        41: (64, "OMMDO"),
        42: (64, "OMMDO"),
        43: (65, "OBYBO"),
    }, RK_CMAP, dx=0, dy=dy_up + sw_dy)
    _paint_ruin_greatsword(cell, gx=69, gy=45, dx=0, dy=dy_up + sw_dy, side_angle=False)

    aura_top = "Q..C" if col % 2 == 0 else "C..Q"
    pauldron_back = {
        28: f"..{aura_top}............................{aura_top[::-1]}..",
        29: ".CQQ..bbbbBBBB............BBBBbbbb..QQC.",
        30: "CQ..bBYSSSHHHHBBb......bBBHHHHSSSYBb..QC",
        31: "O.bBYSHHHMMMMMMHHBb..bBHHMMMMMMHHHHSYBb.O",
        32: "ObBSHHMMMMDDMMMMMHHBBHHMMMMMDDMMMMHHHSBbO",
        33: "OBBMMMDDDD..MMMMMMQGGQMMMMMM..DDDDMMMBBO",
    }
    apply_mask_rows(cell, {yy: (48 - len(pat) // 2, pat) for yy, pat in pauldron_back.items()}, RK_CMAP, dx=0, dy=dy_up)

    sway = -1 if col == 2 else (1 if col == 4 else 0)
    cloak_back = {}
    for yy in range(32, 81):
        t = (yy - 32) / 48.0
        half_w = int(round(13 + t * 7))
        x0 = 48 - half_w + int(round(sway * t))
        w = half_w * 2
        row_chars = ["c"]
        for ix in range(1, w - 1):
            dx_c = abs(ix - w // 2)
            if yy >= 74:
                notch = ((ix + yy) % 5 == 0) or (yy >= 78 and ix % 3 != 1)
                row_chars.append("." if notch else ("C" if yy == 75 and ix % 4 == 0 else "k"))
            elif 43 <= yy <= 57 and dx_c <= 3 and (dx_c == 0 or yy in (46, 47, 52)):
                row_chars.append("G" if (yy == 47 and dx_c == 0) else "C")
            elif ix <= 3 or ix >= w - 4:
                row_chars.append("k")
            elif (ix % 7 == 0):
                row_chars.append("l")
            else:
                row_chars.append("e")
        row_chars.append("c")
        cloak_back[yy] = (x0, "".join(row_chars))
    apply_mask_rows(cell, cloak_back, RK_CMAP, dx=0, dy=dy_up)

    helm_back_full = {
        1:  "bY..................................Yb",
        2:  "bBYb..............................bYBb",
        3:  ".OBYb............................bYBO.",
        4:  "..OBYb...........bBBb...........bYBO..",
        5:  "...OBYb.........bBYYBb.........bYBO...",
        6:  "....OBMb.......OBBBBBBO.......bMBO....",
        7:  ".....ODMb.....OHHHMMHHHO.....bMDO.....",
        8:  "......ODMb...OHHHHMMHHHHO...bMDO......",
        9:  ".......ODMb.OHHHHHMMHHHHHO.bMDO.......",
        10: "........OOMMMMMMMBYYBMMMMMMMOO........",
        11: ".........OMMMMMHHBYYBHHMMMMMO.........",
        12: "........OMMMMMMHHBBBBHHMMMMMMO........",
        13: "........OMMMMMMMHHHHHHMMMMMMMO........",
        14: "........OMMMMMMHHHHHHHHMMMMMMO........",
        15: "........OMMMMMHHHHHHHHHHMMMMMO........",
        16: "........OMMMMMDDDDHHDDDDMMMMMO........",
        17: "........OMMMMMDDDDMMDDDDMMMMMO........",
        18: "........ODMMMMDDDDMMDDDDMMMMDO........",
        19: ".........ODMMMDDDDMMDDDDMMMDO.........",
        20: ".........ODDDMMMMMMMMMMMMDDDO.........",
        21: "..........OODDDDDMMMMDDDDDOO..........",
        22: "...........OOBBBBBBBBBBBBOO...........",
        23: "...........OMMMMYYYYYYMMMMO...........",
        24: "...........OMMMMBBBBBBMMMMO...........",
        25: "..........ODDDDDDDDDDDDDDDDO..........",
        26: "..........OBBBBBBBBBBBBBBBBO..........",
        27: ".........OMMMMMMMMMMMMMMMMMMO.........",
        28: ".........OBBBBBBBBBBBBBBBBBBO.........",
        29: "..........OOOOOOOOOOOOOOOOOO..........",
    }
    apply_mask_rows(cell, {yy: (48 - len(pat) // 2, pat) for yy, pat in helm_back_full.items()}, RK_CMAP, dx=0, dy=dy_up)
    return warm_border_guard(cell)


def _render_rk_side_cell(col: int) -> np.ndarray:
    """Right-facing (+x) towering Ruin Knight with zero neck gap, broad armor, sweeping tattered cape & huge greatsword."""
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    dy_up = 1 if col == 1 else (-1 if col in (3, 5) else 0)
    l_dx, r_dx, l_lift, r_lift, l_dark, r_dark = {
        0: (-2,  3, 0, 0, True,  False),
        1: (-2,  3, 0, 0, True,  False),
        2: (-6,  6, 2, 0, True,  False),
        3: (-2,  2, 2, 0, True,  False),
        4: ( 6, -6, 0, 2, False, True),
        5: ( 2, -2, 0, 2, False, True),
    }[col]
    sw_dx = -1 if col == 2 else (2 if col == 4 else 0)

    def draw_side_leg(hip_x: int, foot_dx: int, lift: int, dark: bool) -> None:
        m = RK_JDDK if dark else RK_JDMD
        h = RK_JDDK if dark else RK_JDHI
        b = RK_BRDK if dark else RK_BRMD
        leg_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
        paint_capsule(leg_mask, float(hip_x), 56.0 + dy_up, float(hip_x) + foot_dx * 0.52, 74.0 + dy_up, 4.1, 3.2)
        paint_capsule(leg_mask, float(hip_x) + foot_dx * 0.52, 74.0 + dy_up, float(hip_x) + foot_dx, 89.5 - lift, 3.2, 2.5)
        paint_ellipse(leg_mask, float(hip_x) + foot_dx + 1.5, 90.5 - lift, 4.8, 2.2)
        leg_mask[93:, :] = False
        layer = np.zeros_like(cell)
        ys, xs = np.where(leg_mask)
        for yy, xx in zip(ys, xs):
            if yy in (68 + dy_up, 83 + dy_up):
                layer[yy, xx] = b
            elif yy >= 91 - lift:
                layer[yy, xx] = RK_OL if dark else RK_JDDK
            else:
                layer[yy, xx] = m if dark else (h if xx >= hip_x + foot_dx * 0.25 else m)
        layer = add_selout_border(layer, RK_OL)
        ml = layer[:, :, 3] > 0
        cell[ml] = layer[ml]

    if l_dark:
        draw_side_leg(46, l_dx, l_lift, True)
    else:
        draw_side_leg(46, r_dx, r_lift, True)

    # Sweeping dynamic tattered emerald-slate cape streaming backward (-x) with curved drape & wind notches!
    cape_mask = np.zeros((CELL_H, CELL_W), dtype=bool)
    billow = 1.5 if col in (2, 4) else 0.0
    paint_capsule(cape_mask, 39.0, 32.0 + dy_up, 25.0 - billow, 76.0 + dy_up, 5.5, 7.5)
    paint_capsule(cape_mask, 42.0, 36.0 + dy_up, 34.0 - billow * 0.5, 73.0 + dy_up, 5.5, 6.0)
    # Notched tattered hem
    for xx in range(14, 42):
        if (xx % 5 == 0):
            cape_mask[75 + dy_up : 82 + dy_up, xx] = False
        elif (xx % 5 == 2):
            cape_mask[78 + dy_up : 84 + dy_up, xx] = False
    c_layer = np.zeros_like(cell)
    c_ys, c_xs = np.where(cape_mask)
    for yy, xx in zip(c_ys, c_xs):
        if yy >= 73 + dy_up and (xx % 4 == 0):
            c_layer[yy, xx] = RK_CY_DK
        elif xx < 27 or yy > 68 + dy_up:
            c_layer[yy, xx] = RK_CLK_DK
        elif (xx + yy) % 7 == 0:
            c_layer[yy, xx] = RK_CLK_HI
        else:
            c_layer[yy, xx] = RK_CLK_MD
    c_layer = add_selout_border(c_layer, RK_CLK_OL)
    mc = c_layer[:, :, 3] > 0
    cell[mc] = c_layer[mc]

    if not l_dark:
        draw_side_leg(46, l_dx, l_lift, False)
    else:
        draw_side_leg(46, r_dx, r_lift, False)

    # Broad Side Armor Torso + Gale Shoulder Crest + Heavy Gorget & Tassets (y=28..63, zero gaps!)
    aura_p = "CQQ" if col % 2 == 0 else "QC."
    side_torso = {
        28: (38, f"{aura_p}..bbbbBBBB.."),
        29: (37, "CQ.bBYSHHHHBBBb"),
        30: (36, "ObBSHHMMMMMMHHSBb"),
        31: (35, "OBBMMMDDDDMMMMMMBBO"),
        32: (35, "OMMMMQGGQMMMMMMMMMO"),
        33: (35, "OMMMMQCCQMMMMMMMMMO"),
        34: (35, "OMMMMDDDDMMMMMMMMMO"),
        35: (35, "OMMMMDDDDQMMMMMMMMO"),
        36: (35, "OMMMMDDDDMMMMMMMMMO"),
        37: (35, "OMMMDDDDDDMMMMMMMMO"),
        38: (35, "OMMMDDDDDDMMMMMMMMO"),
        39: (35, "OMMMMDDDDMMMMMMMMMO"),
        40: (35, "OBBBBBBBBGYGBBBBBBO"),
        41: (35, "bBBBBBBBBYYGBBBBBBb"),
        42: (35, "OMMMMHbBeeeeeBbMMMO"),
        43: (35, "OMMMMDbBeQQQebBMMMO"),
        44: (35, "OMMMMDbBeCCCebBMMMO"),
        45: (36, "OMMMMMceeeeeecMMMO"),
        46: (36, "OBBBBBcekkkkecBBBO"),
        47: (36, "OMMMMckkkkkkcMMMMO"),
        48: (37, "OMMMMcceeeecMMMMO"),
        49: (37, "OBBBBBbkkkkBBBBBO"),
        50: (37, "ODDDDDDDDDDDDDDDO"),
        51: (37, "ODDDMMMMDDMMMMDDO"),
        52: (38, "ODDDDDDDDDDDDDDO"),
        53: (38, "OBBBBBBBBBBBBBBO"),
        54: (39, "ODDDDDDDDDDDDDO"),
    }
    apply_mask_rows(cell, {y + 3: v for y, v in side_torso.items()}, RK_CMAP, dx=0, dy=dy_up)

    # Profile Crescent Horned Helm (`y=1..33`, seated deep into y=31..34 armor gorget — ZERO gap!)
    side_helm = {
        1:  (36, "bY............bY."),
        2:  (36, "bBYb.........bBYb"),
        3:  (37, "OBYb........bBYb."),
        4:  (37, "OBMb.......bBYBb."),
        5:  (38, "ODMb......OBYYBO."),
        6:  (38, ".ODMb....OHHHMHO."),
        7:  (39, ".OOMMb..OHHHHMMO."),
        8:  (39, "..OOMMbbOHHHHHMMO"),
        9:  (39, ".OMMMMHHHHHHHMMMO"),
        10: (39, "OMMMMMMDDDDDDMMMO"),
        11: (39, "OMMMMMMBBBBBBMMMO"),
        12: (39, "OMMMMMMVVVVVVVVVO"),
        13: (39, "OMMMMMMVVQQQGGQQO"),
        14: (39, "OMMMMMMVVCCVVCCCO"),
        15: (39, "OMMMMMMMBBBBBBBBO"),
        16: (39, "ODMMMHHHHHHHHHMDO"),
        17: (40, "ODDMMHHHHHHHHMDO"),
        18: (40, "ODDDMMBBBBBBBMDO"),
        19: (40, ".OODDDMMMMMMMDDO"),
        20: (41, ".OODDBBBBBBBDOO."),
        21: (41, "..OODDDDDDDDDOO."),
        22: (42, "..OOBBBBBBBBBOO."),
        23: (42, "..OMMMMMMMMMMMO."),
    }
    apply_mask_rows(cell, {y + 6: v for y, v in side_helm.items()}, RK_CMAP, dx=0, dy=dy_up)
    # Wait: let's keep top horn tip at y=1..2 (`y + 0` on horns, helm base overlapping y=29..33!)
    # Clear and restamp side_helm cleanly starting at y=1 -> helm bottom at y=31 overlapping y=31 torso!
    side_helm_tall = {
        1:  (35, "bY............bY."),
        2:  (35, "bBYb.........bBYb"),
        3:  (36, "OBYb........bBYb."),
        4:  (36, "OBMb.......bBYBb."),
        5:  (37, "ODMb......OBYYBO."),
        6:  (37, ".ODMb....OHHHMHO."),
        7:  (38, ".OOMMb..OHHHHMMO."),
        8:  (38, "..OOMMbbOHHHHHMMO"),
        9:  (38, ".OMMMMHHHHHHHHMMO"),
        10: (38, "OMMMMMMDDDDDDDMMO"),
        11: (38, "OMMMMMMBBBBBBBMMO"),
        12: (38, "OMMMMMMVVVVVVVVVO"),
        13: (38, "OMMMMMMVVQQQGGQQO"),
        14: (38, "OMMMMMMVVCCVVCCCO"),
        15: (38, "OMMMMMMMBBBBBBBBO"),
        16: (38, "ODMMMHHHHHHHHHMDO"),
        17: (38, "ODDMMMHHHHHHHHMDO"),
        18: (39, "ODDMMBBBBBBBBBDO"),
        19: (39, "OODDDMMMMMMMMMDO"),
        20: (39, "OODDBBBBBBBBBBDO"),
        21: (40, "OODDDDDDDDDDDDO."),
        22: (40, "OOBBBBBBBBBBBBO."),
        23: (40, "OMMMMMMMMMMMMMO."),
        24: (40, "ODDDDDDDDDDDDDO."),
        25: (40, "OBBBBBBBBBBBBBO."),
        26: (40, "OMMMMMMMMMMMMMO."),
        27: (40, "ODDDDDDDDDDDDDO."),
        28: (40, "OBBBBBBBBBBBBBO."),
        29: (40, "OMMMMMMMMMMMMMO."),
        30: (40, "ODDDDDDDDDDDDDO."),
        31: (40, "OBBBBBBBBBBBBBO."),
    }
    # No, let's keep head height realistic (~24px helm dome `y=8..31` + horns `y=1..8` = `31px` head+horns, body `y=31..60`, legs `y=60..93`)!
    side_helm_clean = {
        1:  (35, "bY.............bY."),
        2:  (35, "bBYb..........bBYb"),
        3:  (36, "OBYb.........bBYb."),
        4:  (36, "OBMb........bBYBb."),
        5:  (37, "ODMb.......OBYYBO."),
        6:  (37, ".ODMb.....OHHHMHO."),
        7:  (38, ".OOMMb...OHHHHMMO."),
        8:  (38, "..OOMMbbOHHHHHMMO."),
        9:  (38, ".OMMMMMHHHHHHHHMMO"),
        10: (38, "OMMMMMMMDDDDDDDMMO"),
        11: (38, "OMMMMMMMBBBBBBBMMO"),
        12: (38, "OMMMMMMMVVVVVVVVVO"),
        13: (38, "OMMMMMMMVVQQQGGQQO"),
        14: (38, "OMMMMMMMVVCCVVCCCO"),
        15: (38, "OMMMMMMMMVVVVVVVVO"),
        16: (38, "OMMMMMMMMBBBBBBBBO"),
        17: (38, "ODMMMMHHHHHHHHHMDO"),
        18: (38, "ODDMMMHHHHHHHHHMDO"),
        19: (39, "ODDMMBBBBBBBBBBDO"),
        20: (39, "OODDDMMMMMMMMMMDO"),
        21: (39, "OODDBBBBBBBBBBBDO"),
        22: (39, "OODDDDDDDDDDDDDDO"),
        23: (39, "OOBBBBBBBBBBBBBBO"),
        24: (39, "OMMMMMMMMMMMMMMMO"),
        25: (39, "ODDDDDDDDDDDDDDDO"),
        26: (39, "OBBBBBBBBBBBBBBBO"),
        27: (39, "OMMMMMMMMMMMMMMMO"),
        28: (39, "ODDDDDDDDDDDDDDDO"),
        29: (39, "OBBBBBBBBBBBBBBBO"),
        30: (39, "OMMMMMMMMMMMMMMMO"),
        31: (39, "OBBBBBBBBBBBBBBBO"),
    }
    # Actually let's make helm `y=1..32` cleanly tapering at neck `y=26..32` so it joins `side_torso` at `y=31` without making a cylinder neck:
    side_helm_final = {
        1:  (35, "bY.............bY."),
        2:  (35, "bBYb..........bBYb"),
        3:  (36, "OBYb.........bBYb."),
        4:  (36, "OBMb........bBYBb."),
        5:  (37, "ODMb.......OBYYBO."),
        6:  (37, ".ODMb.....OHHHMHO."),
        7:  (38, ".OOMMb...OHHHHMMO."),
        8:  (38, "..OOMMbbOHHHHHMMO."),
        9:  (38, ".OMMMMMHHHHHHHHMMO"),
        10: (38, "OMMMMMMMDDDDDDDMMO"),
        11: (38, "OMMMMMMMBBBBBBBMMO"),
        12: (38, "OMMMMMMMMVVVVVVVVO"),
        13: (38, "OMMMMMMMMVVQQQGGQO"),
        14: (38, "OMMMMMMMMVVCCVVCCO"),
        15: (38, "OMMMMMMMMBBBBBBBBO"),
        16: (38, "ODMMMMHHHHHHHHHMDO"),
        17: (38, "ODDMMMHHHHHHHHHMDO"),
        18: (39, "ODDMMBBBBBBBBBBDO"),
        19: (39, "OODDDMMMMMMMMMMDO"),
        20: (39, "OODDBBBBBBBBBBBDO"),
        21: (40, "OODDDDDDDDDDDDDO"),
        22: (40, "OOBBBBBBBBBBBBBO"),
        23: (40, "OMMMMMMMMMMMMMMO"),
        24: (41, "ODDDDDDDDDDDDDO"),
        25: (41, "OBBBBBBBBBBBBBO"),
        26: (41, "OMMMMMMMMMMMMMO"),
        27: (40, "ODDDDDDDDDDDDDDO"),
        28: (40, "OBBBBBBBBBBBBBBO"),
        29: (39, "OMMMMMMMMMMMMMMMO"),
        30: (39, "OBBBBBBBBBBBBBBBBO"),
        31: (38, "OMMMMMMMMMMMMMMMMO"),
    }
    # Wait: let's simply keep helm dome `y=9..27` and overlap neck/gorget `y=26..33` cleanly!
    # Re-render side torso slightly higher (y=28..54 +3 -> starts at y=31) so y=26..33 helm+gorget seats right inside y=31 pauldrons!
    side_helm_v2 = {
        1:  (35, "bY.............bY."),
        2:  (35, "bBYb..........bBYb"),
        3:  (36, "OBYb.........bBYb."),
        4:  (36, "OBMb........bBYBb."),
        5:  (37, "ODMb.......OBYYBO."),
        6:  (37, ".ODMb.....OHHHMHO."),
        7:  (38, ".OOMMb...OHHHHMMO."),
        8:  (38, "..OOMMbbOHHHHHMMO."),
        9:  (38, ".OMMMMMHHHHHHHHMMO"),
        10: (38, "OMMMMMMMDDDDDDDMMO"),
        11: (38, "OMMMMMMMBBBBBBBMMO"),
        12: (38, "OMMMMMMMMVVVVVVVVO"),
        13: (38, "OMMMMMMMMVVQQQGGQO"),
        14: (38, "OMMMMMMMMVVCCVVCCO"),
        15: (38, "OMMMMMMMMBBBBBBBBO"),
        16: (38, "ODMMMMHHHHHHHHHMDO"),
        17: (38, "ODDMMMHHHHHHHHHMDO"),
        18: (39, "ODDMMBBBBBBBBBBDO"),
        19: (39, "OODDDMMMMMMMMMMDO"),
        20: (39, "OODDBBBBBBBBBBBDO"),
        21: (40, "OODDDDDDDDDDDDDO"),
        22: (40, "OOBBBBBBBBBBBBBO"),
        23: (41, "OMMMMMMMMMMMMMO"),
        24: (41, "ODDDDDDDDDDDDDO"),
        25: (40, "OBBBBBBBBBBBBBBO"),
        26: (39, "OMMMMMMMMMMMMMMMO"),
        27: (39, "ODDDDDDDDDDDDDDDO"),
        28: (39, "OBBBBBBBBBBBBBBBO"),
        29: (38, "OMMMMMMMMMMMMMMMMO"),
        30: (38, "OBBBBBBBBBBBBBBBBO"),
        31: (38, "OMMMMMMMMMMMMMMMMO"),
    }
    # Note: Let's draw a crisp gorget collar at y=29..34 AFTER helm so it looks like real overlapping shoulder-armor!
    side_helm_crisp = {
        1:  (35, "bY.............bY."),
        2:  (35, "bBYb..........bBYb"),
        3:  (36, "OBYb.........bBYb."),
        4:  (36, "OBMb........bBYBb."),
        5:  (37, "ODMb.......OBYYBO."),
        6:  (37, ".ODMb.....OHHHMHO."),
        7:  (38, ".OOMMb...OHHHHMMO."),
        8:  (38, "..OOMMbbOHHHHHMMO."),
        9:  (38, ".OMMMMMHHHHHHHHMMO"),
        10: (38, "OMMMMMMMDDDDDDDMMO"),
        11: (38, "OMMMMMMMBBBBBBBMMO"),
        12: (38, "OMMMMMMMMVVVVVVVVO"),
        13: (38, "OMMMMMMMMVVQQQGGQO"),
        14: (38, "OMMMMMMMMVVCCVVCCO"),
        15: (38, "OMMMMMMMMBBBBBBBBO"),
        16: (38, "ODMMMMHHHHHHHHHMDO"),
        17: (38, "ODDMMMHHHHHHHHHMDO"),
        18: (39, "ODDMMBBBBBBBBBBDO"),
        19: (39, "OODDDMMMMMMMMMMDO"),
        20: (40, "OODDBBBBBBBBBBDO"),
        21: (41, "OODDDDDDDDDDDDO"),
        22: (41, "OOBBBBBBBBBBBBO"),
        23: (42, "OMMMMMMMMMMMMO"),
        24: (42, "ODDDDDDDDDDDDO"),
        25: (42, "OBBBBBBBBBBBBO"),
    }
    # Shift side_helm_crisp down +7 -> y=8..32 (Wait: then total height is 86px, not 93px! To reach 93px AND avoid elongated face, put horns y=1..14, helm dome y=12..32, gorget y=29..35!)
    side_helm_93 = {
        1:  (34, "bY..............bY."),
        2:  (34, "bBYb...........bBYb"),
        3:  (35, "OBYb..........bBYb."),
        4:  (35, ".OBYb........bBYBb."),
        5:  (36, ".OBMb.......bBYYBO."),
        6:  (36, "..ODMb.....bBYYBO.."),
        7:  (37, "..ODMb....OBBBBO..."),
        8:  (37, "...ODMb..OHHHHMO..."),
        9:  (38, "...ODMb.OHHHHHMMO.."),
        10: (38, "...OOMMbOHHHHHMMMO."),
        11: (38, "..OMMMMMHHHHHHHHMMO"),
        12: (38, ".OMMMMMMDDDDDDDDMMO"),
        13: (38, ".OMMMMMMBBBBBBBBMMO"),
        14: (38, ".OMMMMMMVVVVVVVVVVO"),
        15: (38, ".OMMMMMMVVQQQGGGQQO"),
        16: (38, ".OMMMMMMVVCCVVVCCCO"),
        17: (38, ".OMMMMMMMBBBBBBBBBO"),
        18: (38, ".ODMMMMHHHHHHHHHMDO"),
        19: (38, ".ODDMMMHHHHHHHHHMDO"),
        20: (39, "ODDMMBBBBBBBBBBBDO"),
        21: (39, "OODDDMMMMMMMMMMMDO"),
        22: (39, "OODDBBBBBBBBBBBBDO"),
        23: (40, "OODDDDDDDDDDDDDDO."),
        24: (40, "OOBBBBBBBBBBBBBBO."),
        25: (40, "OMMMMMMMMMMMMMMMO."),
        26: (41, "ODDDDDDDDDDDDDDO.."),
        27: (41, "OBBBBBBBBBBBBBBO.."),
        28: (40, "OMMMMMMMMMMMMMMMO."),
        29: (39, "OBBBBBBBBBBBBBBBBO"),
        30: (38, "OMMMMMMMMMMMMMMMMO"),
        31: (38, "ODDDDDDDDDDDDDDDDO"),
    }
    # Wait: rows 18..31 had 14 rows of chin/neck -> shorten chin to rows 18..24 and put gorget + torso at 25..34!
    side_helm_93_clean = {
        1:  (34, "bY..............bY."),
        2:  (34, "bBYb...........bBYb"),
        3:  (35, "OBYb..........bBYb."),
        4:  (35, ".OBYb........bBYBb."),
        5:  (36, ".OBMb.......bBYYBO."),
        6:  (36, "..ODMb.....bBYYBO.."),
        7:  (37, "..ODMb....OBBBBO..."),
        8:  (37, "...ODMb..OHHHHMO..."),
        9:  (38, "...ODMb.OHHHHHMMO.."),
        10: (38, "...OOMMbOHHHHHMMMO."),
        11: (38, "..OMMMMMHHHHHHHHMMO"),
        12: (38, ".OMMMMMMDDDDDDDDMMO"),
        13: (38, ".OMMMMMMBBBBBBBBMMO"),
        14: (38, ".OMMMMMMVVVVVVVVVVO"),
        15: (38, ".OMMMMMMVVQQQGGGQQO"),
        16: (38, ".OMMMMMMVVCCVVVCCCO"),
        17: (38, ".OMMMMMMMBBBBBBBBBO"),
        18: (38, ".ODMMMMHHHHHHHHHMDO"),
        19: (38, ".ODDMMMHHHHHHHHHMDO"),
        20: (39, "ODDMMBBBBBBBBBBBDO"),
        21: (39, "OODDDMMMMMMMMMMMDO"),
        22: (39, "OODDBBBBBBBBBBBBDO"),
        23: (40, "OODDDDDDDDDDDDDDO."),
        24: (40, "OOBBBBBBBBBBBBBBO."),
        25: (39, "OBBBBBBBBBBBBBBBBO"),
        26: (38, "OMMMMMMMQGGQMMMMMO"),
        27: (37, "OBBBMMMMQCCQMMMMBBO"),
        28: (37, "ODDDMMMMMMMMMMMMDDO"),
        29: (37, "OBBBBBBBBBBBBBBBBBO"),
        30: (37, "OMMMMMMMMMMMMMMMMMO"),
        31: (37, "ODDDDDDDDDDDDDDDDDO"),
    }
    apply_mask_rows(cell, side_helm_93_clean, RK_CMAP, dx=0, dy=dy_up)

    # Near arm + Towering 34px Weathered-Steel Diagonal Rune Greatsword!
    near_arm = {
        38: (43, "OBBYYBO"),
        39: (43, "ODMMHHO"),
        40: (44, "ODMMHO"),
        41: (44, "OBBBBO"),
        42: (45, "ODMMO"),
        43: (46, "OBBYBO"),
    }
    apply_mask_rows(cell, near_arm, RK_CMAP, dx=sw_dx, dy=dy_up)
    _paint_ruin_greatsword(cell, gx=50, gy=46, dx=sw_dx, dy=dy_up, side_angle=True)

    return warm_border_guard(cell)


def build_mon_ruin_knight() -> np.ndarray:
    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    for col in range(COLS):
        set_cell(sheet, 0, col, _render_rk_front_cell(col))
        set_cell(sheet, 1, col, _render_rk_back_cell(col))
        c2 = _render_rk_side_cell(col)
        set_cell(sheet, 2, col, c2)
        set_cell(sheet, 3, col, c2[:, ::-1].copy())
    return sheet


# ---------------------------------------------------------------------------
# 3. INTEGRITY ASSERTIONS & 4x NEAREST-NEIGHBOR VISUAL QA SHEET
# ---------------------------------------------------------------------------

def verify_sheet_integrity(name: str, sh: np.ndarray, check_mirror_r2_r3: bool = True) -> dict[str, object]:
    assert sh.shape == (ROWS * CELL_H, COLS * CELL_W, 4), f"{name} bad shape {sh.shape}"
    assert sh.dtype == np.uint8, f"{name} bad dtype {sh.dtype}"
    semi = int(np.sum((sh[:, :, 3] > 0) & (sh[:, :, 3] < 255)))
    assert semi == 0, f"{name} has {semi} semi-transparent pixels"
    worst_luma = assert_warm_borders(sh, name, min_luma=44.0)

    c0 = get_cell(sh, 0, 0)
    ys, xs = np.where(c0[:, :, 3] > 0)
    assert ys.size > 0, f"{name} R0C0 empty!"
    y_min = int(ys.min())
    y_max = int(ys.max())
    assert y_max == 93, f"{name} R0C0 bottom pixel y={y_max} != 93"

    for rr in range(ROWS):
        cr = get_cell(sh, rr, 0)
        y_r, _ = np.where(cr[:, :, 3] > 0)
        assert int(y_r.max()) == 93, f"{name} R{rr}C0 bottom pixel y={int(y_r.max())} != 93"

    if check_mirror_r2_r3:
        for col in range(COLS):
            r2 = get_cell(sh, 2, col)
            r3 = get_cell(sh, 3, col)
            assert np.array_equal(r3, r2[:, ::-1]), f"{name} R3C{col} != mirror(R2C{col})"

    return {
        "name": name,
        "shape": sh.shape,
        "r0c0_bbox": (int(xs.min()), y_min, int(xs.max()), y_max),
        "r0c0_height_px": y_max - y_min + 1,
        "min_border_luma": round(worst_luma, 2),
    }


def verify_baron_eye_spacing(baron: np.ndarray) -> None:
    for col in range(COLS):
        dy = 1 if col == 1 else (-1 if col in (2, 4) else 0)
        cc = get_cell(baron, 0, col)
        y_eye = 27 + dy
        assert tuple(int(v) for v in cc[y_eye, 44]) == BR_EYE_PUPIL, f"Baron C{col} left pupil mismatch"
        assert tuple(int(v) for v in cc[y_eye, 51]) == BR_EYE_PUPIL, f"Baron C{col} right pupil mismatch"
        assert tuple(int(v) for v in cc[y_eye, 42]) == BR_EYE_CRN, f"Baron C{col} left corner mismatch"
        assert tuple(int(v) for v in cc[y_eye, 53]) == BR_EYE_CRN, f"Baron C{col} right corner mismatch"
        for yy in (27 + dy, 28 + dy):
            for gx in (46, 47, 48, 49):
                assert tuple(int(v) for v in cc[yy, gx]) == BR_SK_HI, f"Baron C{col} inner gap not skin at ({gx},{yy})"


def build_qa_sheet(
    aren: np.ndarray,
    baron: np.ndarray,
    lina: np.ndarray,
    mia: np.ndarray,
    skeleton: np.ndarray,
    ruin_knight: np.ndarray,
) -> None:
    scale = 4
    tile_w = CELL_W * scale
    tile_h = CELL_H * scale
    pad_x = 16
    pad_y = 32
    cols_n = 7
    rows_n = 4

    w = cols_n * tile_w + (cols_n + 1) * pad_x
    h = rows_n * tile_h + (rows_n + 1) * pad_y + 42
    canvas = Image.new("RGBA", (w, h), (26, 30, 40, 255))
    draw = ImageDraw.Draw(canvas)
    draw.text(
        (16, 12),
        "R35 QA Rev2: Baron (baron_0.png Slotted-Visor Helm & Olive/Steel Plate) & Ruin Knight (93px) vs Party & Skeleton (4x Nearest)",
        fill=(255, 224, 150, 255),
    )

    def paste_cell(grid_r: int, grid_c: int, sh: np.ndarray, sr: int, sc: int, label: str, bg=(40, 46, 56, 255), border=(95, 110, 130, 255)):
        ox = pad_x + grid_c * (tile_w + pad_x)
        oy = 42 + pad_y + grid_r * (tile_h + pad_y)
        draw.rectangle([ox, oy, ox + tile_w, oy + tile_h], fill=bg, outline=border, width=2)
        by = oy + 93 * scale + 2
        draw.line([(ox + 8, by), (ox + tile_w - 8, by)], fill=(120, 145, 110, 180), width=1)
        cell = get_cell(sh, sr, sc)
        img4 = Image.fromarray(cell, mode="RGBA").resize((tile_w, tile_h), Image.Resampling.NEAREST)
        canvas.paste(img4, (ox, oy), img4)
        draw.text((ox + 6, oy - 16), label, fill=(225, 235, 250, 255))

    def paste_zoom(grid_r: int, grid_c: int, sh: np.ndarray, sr: int, sc: int, crop_box: tuple[int, int, int, int], label: str, border=(110, 190, 255, 255)):
        ox = pad_x + grid_c * (tile_w + pad_x)
        oy = 42 + pad_y + grid_r * (tile_h + pad_y)
        draw.rectangle([ox, oy, ox + tile_w, oy + tile_h], fill=(38, 46, 58, 255), outline=border, width=2)
        y0, y1, x0, x1 = crop_box
        crop = get_cell(sh, sr, sc)[y0:y1, x0:x1]
        zoom = Image.fromarray(crop, mode="RGBA").resize((tile_w - 24, tile_h - 24), Image.Resampling.NEAREST)
        canvas.paste(zoom, (ox + 12, oy + 12), zoom)
        draw.text((ox + 6, oy - 16), label, fill=(170, 225, 255, 255))

    paste_cell(0, 0, mia, 0, 0, "R32 Mia Front (78px)", bg=(42, 50, 64, 255))
    paste_cell(0, 1, lina, 0, 0, "R32 Lina Front (78px)", bg=(42, 54, 46, 255))
    paste_cell(0, 2, aren, 0, 0, "R34 Aren Front (81px)", bg=(40, 56, 64, 255))
    paste_cell(0, 3, baron, 0, 0, "R35 Baron Front (84px)", bg=(44, 54, 62, 255), border=(240, 195, 95, 255))
    paste_cell(0, 4, skeleton, 0, 0, "R34 Skeleton Front (69px)", bg=(50, 46, 44, 255))
    paste_cell(0, 5, ruin_knight, 0, 0, "R35 Ruin Knight (93px)", bg=(38, 54, 52, 255), border=(95, 235, 210, 255))
    paste_zoom(0, 6, baron, 0, 0, (10, 42, 32, 64), "Baron 11x Helm/Face (4px gap)", border=(240, 195, 95, 255))

    for c in range(6):
        paste_cell(1, c, baron, 0, c, f"Baron Front C{c}", bg=(44, 54, 62, 255))
    paste_cell(1, 6, baron, 1, 0, "Baron Back R1C0", bg=(44, 54, 62, 255))

    baron_side_views = [
        (1, 2, "Baron Back C2 (Stride)"),
        (2, 0, "Baron Right R2C0"),
        (2, 2, "Baron Right R2C2"),
        (2, 4, "Baron Right R2C4"),
        (3, 0, "Baron Left R3C0 (Mirror)"),
        (3, 2, "Baron Left R3C2 (Mirror)"),
    ]
    for i, (sr, sc, lbl) in enumerate(baron_side_views):
        paste_cell(2, i, baron, sr, sc, lbl, bg=(44, 52, 62, 255))
    paste_zoom(2, 6, ruin_knight, 0, 0, (1, 33, 30, 66), "Ruin Knight 10x Helm", border=(95, 235, 210, 255))

    rk_views = [
        (0, 0, "Ruin Knight Front C0"),
        (0, 2, "Ruin Knight Front C2"),
        (0, 4, "Ruin Knight Front C4"),
        (1, 0, "Ruin Knight Back R1C0"),
        (2, 0, "Ruin Knight Right R2C0"),
        (2, 2, "Ruin Knight Right R2C2"),
        (3, 0, "Ruin Knight Left R3C0 (Mirror)"),
    ]
    for i, (sr, sc, lbl) in enumerate(rk_views):
        paste_cell(3, i, ruin_knight, sr, sc, lbl, bg=(38, 54, 52, 255))

    QA_PATH.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(QA_PATH, optimize=False)


def main() -> int:
    R35_CHAR_DIR.mkdir(parents=True, exist_ok=True)

    aren = np.array(Image.open(R34_CHAR_DIR / "aren_sheet.png").convert("RGBA"), dtype=np.uint8)
    lina = np.array(Image.open(R32_CHAR_DIR / "lina_sheet.png").convert("RGBA"), dtype=np.uint8)
    mia = np.array(Image.open(R32_CHAR_DIR / "mia_sheet.png").convert("RGBA"), dtype=np.uint8)
    skeleton = np.array(Image.open(R34_CHAR_DIR / "mon_skeleton_sheet.png").convert("RGBA"), dtype=np.uint8)

    baron = build_baron()
    ruin_knight = build_mon_ruin_knight()

    print("=== R35 SPRITE BUILD & VERIFICATION (REV 2) ===")
    for name, sh in [("baron", baron), ("mon_ruin_knight", ruin_knight)]:
        stats = verify_sheet_integrity(name, sh, check_mirror_r2_r3=True)
        out_p = R35_CHAR_DIR / f"{name}_sheet.png"
        Image.fromarray(sh, mode="RGBA").save(out_p, optimize=False)
        print(f"  [OK] {out_p.relative_to(PROJECT_ROOT)} | {stats}")

    verify_baron_eye_spacing(baron)
    print("  [OK] Baron Row 0 eyes locked at 4px inner gap (x=46..49), pupil dist 7px (x=44, 51) across cols 0..5")

    aren_ys = np.where(get_cell(aren, 0, 0)[:, :, 3] > 0)[0]
    baron_ys = np.where(get_cell(baron, 0, 0)[:, :, 3] > 0)[0]
    skel_ys = np.where(get_cell(skeleton, 0, 0)[:, :, 3] > 0)[0]
    rk_ys = np.where(get_cell(ruin_knight, 0, 0)[:, :, 3] > 0)[0]
    aren_h = int(aren_ys.max() - aren_ys.min() + 1)
    baron_h = int(baron_ys.max() - baron_ys.min() + 1)
    skel_h = int(skel_ys.max() - skel_ys.min() + 1)
    rk_h = int(rk_ys.max() - rk_ys.min() + 1)
    assert baron_h == aren_h + 3, f"Expected Baron ({baron_h}px) == Aren ({aren_h}px) + 3px"
    assert rk_h >= 92, f"Expected Ruin Knight ({rk_h}px) >= 92px"
    print(f"  [OK] Height Hierarchy: Mia/Lina=78px, Aren={aren_h}px, Baron={baron_h}px (+3px), Skeleton={skel_h}px, Ruin Knight={rk_h}px")

    build_qa_sheet(aren, baron, lina, mia, skeleton, ruin_knight)
    print(f"  [OK] Visual QA Sheet -> {QA_PATH.relative_to(PROJECT_ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
