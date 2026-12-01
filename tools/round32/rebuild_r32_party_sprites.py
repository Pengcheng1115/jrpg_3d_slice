#!/usr/bin/env python3
"""Rebuild Round 32 party character sprite sheets (Aren, Lina, Mia) - Rev 2.

Fixes:
1. Aren (aren_sheet.png):
   - Row 0 (Front) ALL 6 cols:
     * Rounded 4px chin (lifted outer corners), warm 1px shadow under bangs,
       warm cheek blush/shading matching Lina/Mia warmth, faint 1px nose-bridge
       hint, softer warm-brown 2px mouth.
     * Rich TRUE DEEP-SEA BLUE eyes (#0E2347 pupil, #1B4278 mid iris, #2E64A8
       lower reflection), curved dark brown-black upper lash (#241410 + #5E3626
       outer corner), and cohesive symmetric outer-upper soft ice-blue/cream
       catchlights (#DCEAF8) so eyes focus cleanly forward without walleye.
     * Eliminated stiff white collar: recessed V-shaped warm cream inner collar
       (#D8CEB8 / #B6A68C) tucked inside the dark teal tunic V-neck with
       natural shaded neck skin.
   - Locks head & shoulder width identically across all 6 front frames (only
     0-1px vertical walk bob on cols 2 & 4, zero flickering/widening/melting).
   - Rebuilds Row 0 cols 2 & 4 with clean alternating contralateral arm swing
     (1px dark contour separating arm/fist from belt & dagger/scabbard, zero
     gray-blue smudge under R0C4 glove, crisp tapered R0C2 left forearm/fist)
     and separated leg stride (shadow/alpha gap between thighs & boots, forward
     boot grounded at y=93, trailing boot lifted 3px to y=90 & shaded darker).
   - Fixes Row 0/1/2/3 col 1 idle to clean 1px vertical breathing (no bloat).
   - Row 1 (Back): 1px shaded neck skin meeting dark teal collar (no white bar),
     locked shoulders + clean alternating arm/leg stride.
   - Rows 2 & 3 (Right & Left): removes gray/white neck cut seam completely;
     uses 1-2px shaded warm neck skin flowing smoothly into teal collar with
     2px soft warm cream front lapel edge, true deep-sea blue side profile eye
     with soft catchlight, locked head across C0..C5, and exact mirror R3.
2. Lina (lina_sheet.png):
   - Removes stray dark noise pixels near Row 1 back gold hair / green ribbon.
   - Removes bright white & dark specks near Row 0 col 2 & 4 collar and staff,
     plus 2-3 stray dark green pixels near bottom-right cloak corner on R0C2.
   - Balances Row 0 col 2 boot step lift symmetrically with col 4.
   - Fixes col 1 idle horizontal bloat across all 4 rows.
3. Mia (mia_sheet.png):
   - Cleans noisy dark/clashing pixels on Row 1 back white bonnet bow and adds
     smooth curved hair/neck gap above the apron X-straps.
   - Fixes col 1 idle horizontal bloat across all 4 rows.

Outputs:
- godot_project/assets/round32_seamless_xc2/sprites/chars/{aren,lina,mia}_sheet.png
- deliverables/round32/qa/r32_party_sprites_compare.png (4x nearest-neighbor)
"""

from __future__ import annotations

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round28_expanded_city" / "sprites" / "chars"
OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round32_seamless_xc2" / "sprites" / "chars"
QA_PATH = PROJECT_ROOT / "deliverables" / "round32" / "qa" / "r32_party_sprites_compare.png"

CELL_W = 96
CELL_H = 96
COLS = 6
ROWS = 4


def rgba(r: int, g: int, b: int, a: int = 255) -> tuple[int, int, int, int]:
    return (r, g, b, a)


# Aren hair ramp (matches R28 warm chestnut/reddish-brown)
HR_OUT = rgba(96, 48, 30)
HR_DRK = rgba(122, 58, 36)
HR_MID = rgba(154, 74, 38)
HR_HI  = rgba(192, 106, 56)

# Aren warm peach skin ramp (richer 3D shading matching Lina & Mia warmth)
SK_HI  = rgba(254, 202, 150)  # forehead / inner cheek / chin center highlight
SK_MD  = rgba(246, 180, 126)  # natural warm peach face tone
SK_SH  = rgba(228, 150, 106)  # 1px under-bangs / temple / jaw shadow
SK_NK  = rgba(212, 134, 92)   # shaded warm neck skin
SK_CK  = rgba(240, 154, 124)  # warm cheek blush under eyes
SK_NS  = rgba(232, 160, 114)  # faint 1px nose-bridge hint
SK_MT  = rgba(194, 118, 82)   # soft warm-brown 2px mouth
SK_OL  = rgba(148, 86, 60)    # warm chin sel-out

# Aren TRUE deep-sea blue eyes
EYE_LASH  = rgba(36, 20, 16)    # #241410 curved dark brown-black upper lash
EYE_CRN   = rgba(94, 54, 38)    # #5E3626 softened outer lash corner
EYE_PUPIL = rgba(14, 35, 71)    # #0E2347 deep-sea dark pupil
EYE_MID   = rgba(27, 66, 120)   # #1B4278 rich deep-sea blue mid iris
EYE_REFL  = rgba(46, 100, 168)  # #2E64A8 lower reflection
EYE_CATCH = rgba(220, 234, 248) # #DCEAF8 cohesive soft ice-blue/cream catchlight

# Recessed warm cream inner V-collar (NO plastic white!)
COL_HI  = rgba(216, 206, 184)   # #D8CEB8 warm cream inner collar
COL_SH  = rgba(182, 166, 142)   # #B6A68C warm-taupe collar shadow
COL_OUT = rgba(48, 96, 100)     # dark teal tunic V-neck seam

# Tunic, boots, trousers
TUN_HI  = rgba(70, 134, 132)
TUN_MD  = rgba(62, 122, 122)
TUN_SH  = rgba(40, 86, 90)
TUN_OUT = rgba(36, 70, 74)
BOT_HI  = rgba(178, 96, 54)
PNT_MD  = rgba(92, 106, 128)


def load_sheet(name: str) -> np.ndarray:
    im = Image.open(SRC_DIR / f"{name}_sheet.png").convert("RGBA")
    arr = np.array(im, dtype=np.uint8)
    assert arr.shape == (ROWS * CELL_H, COLS * CELL_W, 4), f"Unexpected shape {arr.shape}"
    return arr


def get_cell(sheet: np.ndarray, row: int, col: int) -> np.ndarray:
    return sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W].copy()


def set_cell(sheet: np.ndarray, row: int, col: int, cell: np.ndarray) -> None:
    sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = cell


def shift_region_x(arr: np.ndarray, dx: int) -> np.ndarray:
    if dx == 0:
        return arr.copy()
    out = np.zeros_like(arr)
    if dx > 0:
        out[:, dx:] = arr[:, :-dx]
    else:
        out[:, :dx] = arr[:, -dx:]
    return out


def shift_region_y(arr: np.ndarray, dy: int) -> np.ndarray:
    if dy == 0:
        return arr.copy()
    out = np.zeros_like(arr)
    if dy > 0:
        out[dy:, :] = arr[:-dy, :]
    else:
        out[:dy, :] = arr[-dy:, :]
    return out


def make_clean_idle_col1(base_cell: np.ndarray, split_y: int = 69) -> np.ndarray:
    """Create Col 1 idle breathing pose: 1px vertical drop on upper body, ZERO horizontal bloat."""
    out = np.zeros_like(base_cell)
    out[split_y:, :] = base_cell[split_y:, :]
    upper = base_cell[:split_y, :]
    u_mask = upper[:, :, 3] > 0
    out[1 : split_y + 1][u_mask] = upper[u_mask]
    out[split_y + 1 :, :] = base_cell[split_y + 1 :, :]
    return out


def shade_region(cell: np.ndarray, mask: np.ndarray, factor: float) -> None:
    m = mask & (cell[:, :, 3] > 0)
    if not np.any(m):
        return
    rgb = cell[m, :3].astype(np.float32) * factor
    cell[m, :3] = np.clip(np.rint(rgb), 0, 255).astype(np.uint8)


def is_skin_px(rgb: np.ndarray) -> np.ndarray:
    r = rgb[..., 0].astype(np.int32)
    g = rgb[..., 1].astype(np.int32)
    b = rgb[..., 2].astype(np.int32)
    return (r >= 190) & (g >= 126) & (r - b >= 42) & (g - b >= 16)


def is_deep_blue_iris(rgb: np.ndarray) -> np.ndarray:
    r = rgb[..., 0].astype(np.int32)
    g = rgb[..., 1].astype(np.int32)
    b = rgb[..., 2].astype(np.int32)
    return (b >= 68) & (b - r >= 45) & (b > g)


def warm_border_guard(cell: np.ndarray, min_luma: float = 44.0) -> np.ndarray:
    """Ensure outer 1px silhouette pixels avoid harsh pure-black borders (R28 sel-out compatibility)."""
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


# ---------------------------------------------------------------------------
# 1. AREN REBUILD
# ---------------------------------------------------------------------------

def paint_aren_front_head_and_collar(cell: np.ndarray) -> np.ndarray:
    """Sculpt Aren's Row 0 head, face shading, rounded chin, true deep-sea blue eyes,
    and recessed V-shaped warm cream inner collar tucked into the teal tunic V-neck.
    """
    c = cell.copy()
    cmap: dict[str, tuple[int, int, int, int] | None] = {
        ".": None,
        "D": HR_DRK,
        "M": HR_MID,
        "H": HR_HI,
        "O": HR_OUT,
        "F": SK_HI,
        "S": SK_MD,
        "Z": SK_SH,
        "K": SK_NK,
        "C": SK_CK,
        "N": SK_NS,
        "U": SK_MT,
        "J": SK_OL,
        "L": EYE_LASH,
        "E": EYE_CRN,
        "P": EYE_PUPIL,
        "B": EYE_MID,
        "R": EYE_REFL,
        "Q": EYE_CATCH,
        "1": COL_HI,
        "2": COL_SH,
        "3": COL_OUT,
        "T": TUN_MD,
        "t": TUN_SH,
        "u": TUN_OUT,
    }
    # 28 chars across x=34..61:
    # A(6: 34..39) + B(5: 40..44) + C(6: 45..50) + D(5: 51..55) + E(6: 56..61)
    # Left eye = x42..44 (Q, P, B on y32; B, R, B on y33), Right eye = x51..53 (B, P, Q on y32; B, R, B on y33)
    # Outer lash corner E=(41,32) and E=(54,32); inner edges B stay deep-sea blue -> cohesive focused gaze!
    # Chin narrows cleanly at y37..38 to a 4px rounded chin (x=46..49) with lifted outer corners.
    # Collar is a natural recessed cream V-neck (#D8CEB8 / #B6A68C) tucked inside the dark teal tunic!
    rows_28 = {
        26: "ODMMMM" + "DDMZZ" + "HMMMMH" + "ZZMDD" + "MMMMDO",
        27: "ODMMMD" + "MZZFF" + "ZDMMDZ" + "FFZZM" + "DMMMDO",
        28: "ODMHMD" + "DMZFF" + "ZZDDZZ" + "FFZMD" + "DMHMDO",
        29: "ODMMMD" + "DMZZF" + "FFZZFF" + "FZZMD" + "DMMMDO",
        30: "ODMMMD" + "DZSSS" + "FFFFFF" + "SSSZD" + "DMMMDO",
        31: "ODMMMS" + "DFLLL" + "FFFFFF" + "LLLFD" + "SMMMDO",
        32: ".OMZSS" + "DEQPB" + "FFFFFF" + "BPQED" + "SSZMO.",
        33: ".OMZSS" + "DFBRB" + "FFFFFF" + "BRBFD" + "SSZMO.",
        34: "..OZZS" + "DSCCF" + "FFNFFF" + "FCCSD" + "SZZO..",
        35: "...OZS" + "SZSSF" + "FFFFFF" + "FSSZS" + "SZO...",
        36: "....OZ" + "ZZSSS" + "FFUUFF" + "SSSZZ" + "ZO....",
        37: ".....O" + ".JZZS" + "SFFFFS" + "SZZJ." + "O.....",
        38: "......" + "..OJZ" + "SSSSSS" + "ZJO.." + "......",
        39: "......" + "..uT3" + "2KKKK2" + "3Tu.." + "......",
        40: "......" + ".uTT3" + "12KK21" + "3TTu." + "......",
        41: "......" + "uTTt3" + "211112" + "3tTTu" + "......",
        42: "......" + "TTTTt" + "321123" + "tTTTT" + "......",
        43: "......" + ".TTTT" + "t3223t" + "TTTT." + "......",
    }
    for y, pat in rows_28.items():
        assert len(pat) == 28, f"Row {y} len={len(pat)} != 28"
        for i, ch in enumerate(pat):
            x = 34 + i
            if ch == ".":
                if y <= 38:
                    c[y, x] = (0, 0, 0, 0)
            else:
                c[y, x] = cmap[ch]

    # Re-apply diagonal leather chest strap crossing over tunic at y=42..43 on viewer-left/center-right
    # (keep strap pixels intact from R0C0 around x=38..40, y=42..43; center V-collar sits cleanly in x=44..51!)
    for y in (42, 43):
        for x in range(38, 44):
            if cell[y, x, 3] > 0:
                c[y, x] = cell[y, x]
        for x in range(52, 57):
            if cell[y, x, 3] > 0:
                c[y, x] = cell[y, x]

    # Keep outer hair/ear pixels at x=34,61 in y=28..32 from original R0C0 for exact 28px crown width
    for y in range(28, 33):
        if cell[y, 34, 3] > 0:
            c[y, 34] = cell[y, 34]
        if cell[y, 61, 3] > 0:
            c[y, 61] = cell[y, 61]
    return c


def clean_aren_front_base(src_aren: np.ndarray) -> np.ndarray:
    base = get_cell(src_aren, 0, 0)
    base = paint_aren_front_head_and_collar(base)
    base[74:94, 47:49] = (0, 0, 0, 0)
    for lx in (36, 37, 38, 39):
        base[89, lx] = BOT_HI
    for rx in (56, 57, 58, 59):
        base[89, rx] = BOT_HI
    return base


def extract_aren_front_leg(base: np.ndarray, side: str) -> np.ndarray:
    leg = np.zeros_like(base)
    if side == "left":
        leg[68:94, 34:47] = base[68:94, 34:47]
    else:
        leg[68:94, 49:62] = base[68:94, 49:62]
    return leg


def paint_clean_back_swing_arm(out: np.ndarray, side: str, clear_end_y: int = 71) -> None:
    """Paint crisp, sculpted back-swinging forearm + fist with 1px dark contour separating
    it cleanly from belt (left) and dagger/scabbard (right). Zero smudge or boxy blob.
    """
    acmap = {
        "K": rgba(66, 40, 32),   # crisp 1px dark warm contour
        "T": TUN_SH,             # shaded sleeve cuff
        "B": rgba(120, 62, 38),  # shaded bracer mid
        "H": rgba(148, 82, 48),  # bracer subtle highlight ridge
        "D": rgba(88, 44, 30),   # bracer dark inner edge
        "S": rgba(208, 146, 102),# shaded hand/knuckles
        "Z": rgba(174, 114, 78), # shaded finger edge
    }
    if side == "vleft":
        out[51:clear_end_y, 29:37] = (0, 0, 0, 0)
        rows = {
            51: (32, "KTTKK"),     # x=32..36 sleeve cuff
            52: (32, "KBBHK"),     # bracer top with inner dark contour K at x=36!
            53: (31, "KBHHBK"),    # x=31..36 bracer ridge
            54: (31, "KDBBBK"),    # dark inner contour x=36 separating cleanly from belt
            55: (31, "KDBBDK"),
            56: (31, "KZSSZK"),    # wrist / hand top
            57: (32, "KSSZK"),     # rounded tucked fist
            58: (32, "KZZZK"),
            59: (33, "KKK"),       # tapered fist bottom
        }
    else:
        out[51:clear_end_y, 60:67] = (0, 0, 0, 0)
        rows = {
            51: (60, "KKTTK"),     # x=60..64
            52: (60, "KHBBK"),     # x=60..64
            53: (60, "KBHHBK"),    # x=60..65
            54: (60, "KBBBDK"),    # x=60..65
            55: (60, "KDBBDK"),
            56: (60, "KZSSZK"),
            57: (60, "KZSSK"),     # rounded tucked fist
            58: (60, "KZZZK"),
            59: (61, "KKK"),       # tapered fist bottom
        }
    for y, (x0, pat) in rows.items():
        for i, ch in enumerate(pat):
            out[y, x0 + i] = acmap[ch]


def paint_tucked_hip_scabbard(out: np.ndarray, side: str) -> None:
    """Paint crisp intact silver scabbard strictly tucked on hip with zero smudge under glove."""
    cmap = {
        "O": rgba(66, 76, 92),
        "S": rgba(198, 212, 226),
        "M": rgba(132, 148, 168),
        "H": rgba(226, 234, 244),
    }
    if side == "vright":
        # Viewer-right hip (Front R0C4): tucked cleanly at x=57..60, y=60..69 (1px clear of glove x=60..65!)
        rows = {
            60: (57, "OM"),
            61: (57, "OHM"),
            62: (57, "OSH"),
            63: (58, "OSM"),
            64: (58, "OHM"),
            65: (58, "OSM"),
            66: (59, "OM"),
            67: (59, "OS"),
            68: (59, "OO"),
        }
    else:
        # Viewer-left hip (Back R1C2): tucked cleanly against hip x=35..37 (zero floating gap or double scabbard!)
        out[61:74, 37] = (0, 0, 0, 0)
        rows = {
            61: (36, "MO"),
            62: (35, "MSO"),
            63: (35, "MHO"),
            64: (34, "MSO"),
            65: (34, "MHO"),
            66: (34, "MSO"),
            67: (33, "MSO"),
            68: (33, "MHO"),
            69: (33, "MSO"),
            70: (32, "MSO"),
            71: (32, "OO"),
        }
    for y, (x0, pat) in rows.items():
        for i, ch in enumerate(pat):
            out[y, x0 + i] = cmap[ch]


def apply_aren_front_swing_arms(out: np.ndarray, base: np.ndarray, forward_side: str) -> None:
    """Natural alternating contralateral arm swing with clean arm/dagger separation."""
    l_arm = np.zeros_like(base)
    l_arm[50:69, 29:37] = base[50:69, 29:37]

    r_arm = np.zeros_like(base)
    r_arm[50:66, 58:66] = base[50:66, 58:66]

    scab = np.zeros_like(base)
    scab[56:71, 56:64] = base[56:71, 56:64]
    scab_mask = (scab[:, :, 3] > 0) & (
        (np.arange(CELL_H)[:, None] >= 62) | (scab[:, :, 2].astype(int) >= scab[:, :, 0].astype(int))
    )

    if forward_side == "left":
        paint_clean_back_swing_arm(out, "vleft")

        out[51:73, 59:67] = (0, 0, 0, 0)
        sc_shifted = shift_region_y(scab, +1)
        sc_m = (shift_region_y(scab_mask.astype(np.uint8), +1) > 0) & (sc_shifted[:, :, 3] > 0)
        out[sc_m] = sc_shifted[sc_m]

        ra = shift_region_y(r_arm, +1)
        shade_region(ra, np.ones((CELL_H, CELL_W), dtype=bool), 1.06)
        rm = (ra[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 52)
        out[rm] = ra[rm]
        out[51, 59:65] = base[50, 59:65]
    else:
        out[51:72, 29:37] = (0, 0, 0, 0)
        la = shift_region_y(l_arm, +1)
        shade_region(la, np.ones((CELL_H, CELL_W), dtype=bool), 1.06)
        lm = (la[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 52)
        out[lm] = la[lm]
        out[51, 31:37] = base[50, 31:37]

        # Clear x=58..67 y=51..73 completely (removing any smudge under glove),
        # restore crisp trouser/hip edge at x=58..59, draw clean back glove + tucked hip scabbard!
        out[51:73, 58:67] = (0, 0, 0, 0)
        out[51:65, 58] = base[50:64, 58]
        out[64:70, 58] = base[63:69, 58]
        paint_clean_back_swing_arm(out, "vright", clear_end_y=72)
        paint_tucked_hip_scabbard(out, "vright")


def build_aren_front_stride(base: np.ndarray, forward_side: str) -> np.ndarray:
    out = np.zeros_like(base)
    out[14:69, :] = base[13:68, :]

    l_leg = extract_aren_front_leg(base, "left")
    r_leg = extract_aren_front_leg(base, "right")
    if forward_side == "left":
        l_placed = l_leg.copy()
        r_placed = shift_region_y(r_leg, -3)
        shade_region(r_placed, np.ones((CELL_H, CELL_W), dtype=bool), 0.80)
        rm = (r_placed[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 70)
        lm = (l_placed[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 70)
        out[rm] = r_placed[rm]
        out[lm] = l_placed[lm]
    else:
        r_placed = r_leg.copy()
        l_placed = shift_region_y(l_leg, -3)
        shade_region(l_placed, np.ones((CELL_H, CELL_W), dtype=bool), 0.80)
        lm = (l_placed[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 70)
        rm = (r_placed[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 70)
        out[lm] = l_placed[lm]
        out[rm] = r_placed[rm]

    out[69:74, 36:60] = base[68:73, 36:60]
    out[74:94, 47:49] = (0, 0, 0, 0)
    apply_aren_front_swing_arms(out, base, forward_side)
    out[14:51, :] = base[13:50, :]
    return out


def clean_aren_back_base(src_aren: np.ndarray) -> np.ndarray:
    """Row 1 (Back) base: remove white bar under hair tips; use 1px shaded neck skin meeting dark teal collar."""
    base = get_cell(src_aren, 1, 0)
    # y=36..37: hair tips stay natural from R1C0; y=37 center nape x=44..51 shaded warm neck skin;
    # y=38..39: dark teal tunic/hood collar meeting neck cleanly (ZERO white bar!).
    for x in range(44, 52):
        base[37, x] = SK_NK
    for x in range(42, 54):
        base[38, x] = TUN_OUT
        base[39, x] = TUN_SH
    base[75:94, 46:49] = (0, 0, 0, 0)
    return base


def apply_aren_back_swing_arms(out: np.ndarray, base: np.ndarray, forward_side: str) -> None:
    l_arm = np.zeros_like(base)
    l_arm[50:66, 31:37] = base[50:66, 31:37]
    scab = np.zeros_like(base)
    scab[60:75, 29:37] = base[60:75, 29:37]
    scab_mask = (scab[:, :, 3] > 0) & (
        (np.arange(CELL_H)[:, None] >= 65) | (scab[:, :, 2].astype(int) >= scab[:, :, 0].astype(int))
    )

    r_arm = np.zeros_like(base)
    r_arm[50:69, 59:67] = base[50:69, 59:67]

    if forward_side == "left":
        out[51:78, 29:37] = (0, 0, 0, 0)
        paint_clean_back_swing_arm(out, "vleft", clear_end_y=61)
        paint_tucked_hip_scabbard(out, "vleft")

        out[51:70, 59:67] = (0, 0, 0, 0)
        ra = shift_region_y(r_arm, +1)
        shade_region(ra, np.ones((CELL_H, CELL_W), dtype=bool), 1.06)
        rm = (ra[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 52)
        out[rm] = ra[rm]
        out[51, 59:65] = base[50, 59:65]
    else:
        out[51:75, 29:37] = (0, 0, 0, 0)
        sc_s = shift_region_y(scab, +1)
        sc_m = (shift_region_y(scab_mask.astype(np.uint8), +1) > 0) & (sc_s[:, :, 3] > 0)
        out[sc_m] = sc_s[sc_m]

        la = shift_region_y(l_arm, +1)
        shade_region(la, np.ones((CELL_H, CELL_W), dtype=bool), 1.06)
        lm = (la[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 52)
        out[lm] = la[lm]
        out[51, 31:37] = base[50, 31:37]

        out[51:70, 59:67] = (0, 0, 0, 0)
        paint_clean_back_swing_arm(out, "vright", clear_end_y=70)


def build_aren_back_stride(base: np.ndarray, forward_side: str) -> np.ndarray:
    out = np.zeros_like(base)
    out[14:69, :] = base[13:68, :]

    l_leg = np.zeros_like(base)
    r_leg = np.zeros_like(base)
    l_leg[68:94, 33:46] = base[68:94, 33:46]
    r_leg[68:94, 49:62] = base[68:94, 49:62]

    if forward_side == "left":
        l_placed = l_leg.copy()
        r_placed = shift_region_y(r_leg, -3)
        shade_region(r_placed, np.ones((CELL_H, CELL_W), dtype=bool), 0.80)
        rm = (r_placed[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 70)
        lm = (l_placed[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 70)
        out[rm] = r_placed[rm]
        out[lm] = l_placed[lm]
    else:
        r_placed = r_leg.copy()
        l_placed = shift_region_y(l_leg, -3)
        shade_region(l_placed, np.ones((CELL_H, CELL_W), dtype=bool), 0.80)
        lm = (l_placed[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 70)
        rm = (r_placed[:, :, 3] > 0) & (np.arange(CELL_H)[:, None] >= 70)
        out[lm] = l_placed[lm]
        out[rm] = r_placed[rm]

    out[69:74, 35:60] = base[68:73, 35:60]
    out[74:94, 46:49] = (0, 0, 0, 0)
    apply_aren_back_swing_arms(out, base, forward_side)
    out[14:51, :] = base[13:50, :]
    return out


def paint_aren_side_head_and_collar(cell: np.ndarray) -> np.ndarray:
    """Rebuild Aren's Row 2 (Right-facing) head with true deep-sea blue side profile eye,
    warm neck skin flowing seamlessly into dark teal collar, and 2px soft cream front lapel edge.
    """
    c = cell.copy()
    cmap = {
        "D": HR_DRK,
        "M": HR_MID,
        "H": HR_HI,
        "O": HR_OUT,
        "F": SK_HI,
        "S": SK_MD,
        "Z": SK_SH,
        "K": SK_NK,
        "C": SK_CK,
        "U": SK_MT,
        "J": SK_OL,
        "L": EYE_LASH,
        "E": EYE_CRN,
        "P": EYE_PUPIL,
        "B": EYE_MID,
        "R": EYE_REFL,
        "Q": EYE_CATCH,
        "1": COL_HI,
        "2": COL_SH,
        "T": TUN_MD,
        "t": TUN_SH,
        "u": TUN_OUT,
    }
    # Facing RIGHT:
    # - True deep-sea blue eye at x=50..52, y=31..33 with soft corner E=(49,32), Q=(50,32), P=(51,32), B=(52,32)
    # - Warm shaded neck skin (K/Z) at y=38..40 flowing cleanly into teal collar (u/t/T) at y=39..41
    # - ONLY 2px soft cream front lapel edge (1/2) at front of collar (x=52..53, y=40..41), ZERO neck cut band!
    side_rows: dict[int, tuple[int, str]] = {
        28: (47, "DMMZZFFFDO"),
        29: (47, "MZFFFFFZSO"),
        30: (48,  "FFFFFFFFO"),
        31: (48,  "FFLLLFFFO"),
        32: (48,  "FEQPBFFSZ"),
        33: (48,  "FFBRBFSSZO"),
        34: (47, "SFFCCFFFFZO"),
        35: (48,  "FFFFFFFFZO"),
        36: (48,  "FFFFFFUUZO"),
        37: (48,  "ZFFFFFFZO"),
        38: (46, "DOZZSSSSJ"),
        39: (44, "uDKKKKKKK"),
        40: (43, "utTTKKTT12"),
        41: (42, "uTTTTtTTT1"),
    }
    for y, (x0, pat) in side_rows.items():
        for i, ch in enumerate(pat):
            c[y, x0 + i] = cmap[ch]
    for y in range(28, 39):
        max_x = 57 if y in (33, 34, 35, 36) else 56
        c[y, max_x + 1 : 63] = (0, 0, 0, 0)
    # Clean stray pixels right in front of neck/collar (x=54..58, y=39..41)
    c[39, 53:59] = (0, 0, 0, 0)
    c[40, 53:59] = (0, 0, 0, 0)
    c[41, 52:58] = (0, 0, 0, 0)
    c[31, 46] = HR_DRK
    c[32, 46] = SK_MD
    c[33, 46] = SK_HI
    c[34, 46] = SK_SH
    c[35, 46] = HR_DRK
    c[35, 47] = SK_OL
    return c


def clean_side_stride_glitches(band: np.ndarray) -> np.ndarray:
    out = band.copy()
    opaque = out[:, :, 3] > 0
    rgb = out[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    pad = np.pad(opaque, 1, mode="constant", constant_values=False)
    nbrs = pad[:-2, 1:-1].astype(int) + pad[2:, 1:-1].astype(int) + pad[1:-1, :-2].astype(int) + pad[1:-1, 2:].astype(int)
    out[opaque & (nbrs <= 1)] = (0, 0, 0, 0)
    bright_speck = opaque & (luma > 225) & (nbrs <= 2)
    if np.any(bright_speck):
        out[bright_speck] = PNT_MD
    return out


def rebuild_aren_sheet(src_aren: np.ndarray) -> np.ndarray:
    out = np.zeros_like(src_aren)

    # Row 0 (Front)
    r0_base = clean_aren_front_base(src_aren)
    r0_c1 = make_clean_idle_col1(r0_base, split_y=69)
    r0_c2 = build_aren_front_stride(r0_base, "left")
    r0_c4 = build_aren_front_stride(r0_base, "right")
    for col, cell in [(0, r0_base), (1, r0_c1), (2, r0_c2), (3, r0_base), (4, r0_c4), (5, r0_base)]:
        set_cell(out, 0, col, warm_border_guard(cell))

    # Row 1 (Back)
    r1_base = clean_aren_back_base(src_aren)
    r1_c1 = make_clean_idle_col1(r1_base, split_y=69)
    r1_c2 = build_aren_back_stride(r1_base, "left")
    r1_c4 = build_aren_back_stride(r1_base, "right")
    for col, cell in [(0, r1_base), (1, r1_c1), (2, r1_c2), (3, r1_base), (4, r1_c4), (5, r1_base)]:
        set_cell(out, 1, col, warm_border_guard(cell))

    # Row 2 (Right) -> Rebuild R2C0 head & neck, lock cleanly onto C2..C5 without leftover chin/white neck cut!
    r2_base = paint_aren_side_head_and_collar(get_cell(src_aren, 2, 0))
    r2_c1 = make_clean_idle_col1(r2_base, split_y=69)

    r2_head = r2_base[13:42, :]  # rows 13..41 (29px tall, includes smooth warm neck & teal collar)
    r2_cells = {0: r2_base, 1: r2_c1}
    walk_specs = {
        2: (0, 1, 1),
        3: (-1, 1, 0),
        4: (0, 1, 1),
        5: (0, 1, 0),
    }
    for col, (tdx, hdx, hdy) in walk_specs.items():
        wcell = get_cell(src_aren, 2, col)
        if tdx != 0:
            wcell = shift_region_x(wcell, tdx)
        # Clear ALL old head, chin, and leftover white neck-collar pixels down through y=44!
        wcell[: 44 + hdy, :] = (0, 0, 0, 0)
        # Also remove any lingering skin/cream chin artifacts on front shoulder at y=44..46, x=46..58
        for yy in (44, 45, 46):
            for xx in range(46, 59):
                if wcell[yy, xx, 3] > 0:
                    r, g, b = int(wcell[yy, xx, 0]), int(wcell[yy, xx, 1]), int(wcell[yy, xx, 2])
                    is_old_chin_or_white = (r > 180 and g > 130) or (r > 190 and g > 190 and b > 170)
                    if is_old_chin_or_white:
                        wcell[yy, xx] = (0, 0, 0, 0) if xx >= 52 else TUN_MD

        head_shifted = shift_region_x(r2_head, hdx)
        hm = head_shifted[:, :, 3] > 0
        target_slice = wcell[13 + hdy : 13 + hdy + head_shifted.shape[0], :]
        target_slice[hm] = head_shifted[hm]

        # Extend teal shoulder/collar cleanly down through y=42..44 to meet torso seamlessly
        collar_band = shift_region_x(r2_base[41:42, :], hdx)
        cb_mask = collar_band[0, :, 3] > 0
        for yy in range(42 + hdy, 45 + hdy):
            for xx in range(41, 56):
                if wcell[yy, xx, 3] == 0 and cb_mask[xx]:
                    # Keep front lapel edge subtle teal (no thick cream slab), only 2px lapel at y=40..41
                    wcell[yy, xx] = TUN_MD if xx < 51 else TUN_SH
        # Smooth out outer silhouette of upper shoulder y=42..45
        for y_fill in range(40, 46):
            for x_fill in range(40, 54):
                if wcell[y_fill, x_fill, 3] == 0:
                    has_v = wcell[y_fill - 1, x_fill, 3] > 0 and wcell[y_fill + 1, x_fill, 3] > 0
                    has_h = wcell[y_fill, x_fill - 1, 3] > 0 and wcell[y_fill, x_fill + 1, 3] > 0
                    has_br = wcell[y_fill + 1, x_fill, 3] > 0 and wcell[y_fill, x_fill + 1, 3] > 0
                    if has_v or has_h or (x_fill <= 46 and has_br):
                        wcell[y_fill, x_fill] = TUN_MD if x_fill >= 43 else TUN_OUT

        wcell[69:77, :] = clean_side_stride_glitches(wcell[69:77, :])
        r2_cells[col] = wcell

    for col in range(COLS):
        c2 = warm_border_guard(r2_cells[col])
        set_cell(out, 2, col, c2)
        c3 = c2[:, ::-1].copy()
        set_cell(out, 3, col, c3)

    return out


# ---------------------------------------------------------------------------
# 2. LINA CLEANUP & BALANCE
# ---------------------------------------------------------------------------

def clean_lina_back_hair_noise(cell: np.ndarray) -> np.ndarray:
    c = cell.copy()
    rgb = c[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    opaque = c[:, :, 3] > 0

    ys, xs = np.mgrid[0:CELL_H, 0:CELL_W]
    region = opaque & (ys >= 26) & (ys <= 42) & (xs >= 34) & (xs <= 61)
    dark_specks = region & (luma < 75.0)
    gold_or_green = opaque & (luma >= 82.0)

    for y, x in zip(*np.nonzero(dark_specks)):
        if not (opaque[y - 1, x] and opaque[y + 1, x] and opaque[y, x - 1] and opaque[y, x + 1]):
            continue
        y0, y1 = max(25, y - 1), min(44, y + 2)
        x0, x1 = max(33, x - 1), min(63, x + 2)
        sub_m = gold_or_green[y0:y1, x0:x1]
        if np.any(sub_m):
            cands = c[y0:y1, x0:x1][sub_m]
            med = np.median(cands[:, :3], axis=0)
            dists = np.sum((cands[:, :3].astype(np.float32) - med) ** 2, axis=1)
            c[y, x] = cands[int(np.argmin(dists))]
    return c


def clean_lina_front_collar_and_staff(walk_cell: np.ndarray, base_cell: np.ndarray, dx_align: int) -> np.ndarray:
    out = walk_cell.copy()
    ref = shift_region_x(base_cell, dx_align)

    for y in range(39, 52):
        for x in range(38, 59):
            r, g, b, a = [int(v) for v in out[y, x]]
            if a == 0:
                continue
            r0, g0, b0, a0 = [int(v) for v in ref[y, x]]
            is_bright_speck = (r > 235 and g > 230 and b > 190) and (a0 == 0 or r0 < 225)
            is_dark_speck = (0.299 * r + 0.587 * g + 0.114 * b < 55) and (a0 > 0 and (0.299 * r0 + 0.587 * g0 + 0.114 * b0 >= 80))
            if is_bright_speck or is_dark_speck or (40 <= y <= 46 and 39 <= x <= 57 and a0 > 0):
                out[y, x] = ref[y, x]

    for y in range(45, 70):
        for x in range(33, 43):
            r, g, b, a = [int(v) for v in out[y, x]]
            if a == 0:
                continue
            r0, g0, b0, a0 = [int(v) for v in ref[y, x]]
            if (r > 232 and g > 226 and b > 188) and (a0 == 0 or r0 < 215):
                out[y, x] = ref[y, x]
            elif (0.299 * r + 0.587 * g + 0.114 * b < 45) and a0 > 0 and (0.299 * r0 + 0.587 * g0 + 0.114 * b0 > 65):
                out[y, x] = ref[y, x]
    return out


def balance_lina_col2_stride(c2: np.ndarray, c4: np.ndarray, c0: np.ndarray) -> np.ndarray:
    out = c2.copy()
    mirrored_lower = np.zeros_like(c4)
    for y in range(72, 94):
        for x in range(37, 66):
            xm = 100 - x
            if 37 <= xm < 66:
                mirrored_lower[y, xm] = c4[y, x]

    # Clear entire lower skirt/boots + dangling right cloak nub (x=37..74, y=72..94)
    out[72:94, 37:75] = (0, 0, 0, 0)
    mask_m = mirrored_lower[72:94, 37:66, 3] > 0
    out[72:94, 37:66][mask_m] = mirrored_lower[72:94, 37:66][mask_m]
    out[72:94, 25:37] = c0[72:94, 25:37]

    # Close right cloak edge cleanly at y=70..72 without any dangling vertical nub
    for sx, sy in [(62, 70), (64, 70)]:
        out[sy, sx] = rgba(92, 99, 76)
    out[71, 68:71] = (0, 0, 0, 0)
    out[71, 67] = rgba(64, 65, 50)
    return out


def rebuild_lina_sheet(src_lina: np.ndarray) -> np.ndarray:
    out = np.zeros_like(src_lina)

    r0_c0 = get_cell(src_lina, 0, 0)
    r0_c1 = make_clean_idle_col1(r0_c0, split_y=70)
    r0_c4 = clean_lina_front_collar_and_staff(get_cell(src_lina, 0, 4), r0_c0, dx_align=0)
    r0_c2_raw = clean_lina_front_collar_and_staff(get_cell(src_lina, 0, 2), r0_c0, dx_align=0)
    r0_c2 = balance_lina_col2_stride(r0_c2_raw, r0_c4, r0_c0)

    for col, cell in [(0, r0_c0), (1, r0_c1), (2, r0_c2), (3, r0_c0), (4, r0_c4), (5, r0_c0)]:
        set_cell(out, 0, col, warm_border_guard(cell))

    r1_c0 = clean_lina_back_hair_noise(get_cell(src_lina, 1, 0))
    r1_c1 = make_clean_idle_col1(r1_c0, split_y=70)
    r1_c2 = clean_lina_back_hair_noise(get_cell(src_lina, 1, 2))
    r1_c4 = clean_lina_back_hair_noise(get_cell(src_lina, 1, 4))
    for col, cell in [(0, r1_c0), (1, r1_c1), (2, r1_c2), (3, r1_c0), (4, r1_c4), (5, r1_c0)]:
        set_cell(out, 1, col, warm_border_guard(cell))

    r2_c0 = get_cell(src_lina, 2, 0)
    r2_c1 = make_clean_idle_col1(r2_c0, split_y=70)
    for col in range(COLS):
        cell2 = r2_c1 if col == 1 else get_cell(src_lina, 2, col)
        cell2 = warm_border_guard(cell2)
        set_cell(out, 2, col, cell2)
        c3 = cell2[:, ::-1].copy()
        set_cell(out, 3, col, c3)

    return out


# ---------------------------------------------------------------------------
# 3. MIA CLEANUP
# ---------------------------------------------------------------------------

def clean_mia_back_bonnet_bow(cell: np.ndarray, head_dx: int = 0) -> np.ndarray:
    c = cell.copy()
    BON_WHT = rgba(255, 246, 217)
    BON_CRM = rgba(236, 208, 168)
    BON_SH  = rgba(206, 164, 122)
    BON_OUT = rgba(146, 98, 68)
    HR_M_BR = rgba(179, 75, 33)
    HR_M_SH = rgba(146, 57, 38)
    SK_NECK = rgba(230, 174, 128)

    rgb = c[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    for y in range(26, 40):
        for x in range(38 + head_dx, 58 + head_dx):
            if c[y, x, 3] > 0 and luma[y, x] < 58.0:
                c[y, x] = BON_SH if y <= 32 else HR_M_SH

    cmap = {
        "W": BON_WHT,
        "C": BON_CRM,
        "S": BON_SH,
        "O": BON_OUT,
        "H": HR_M_BR,
        "D": HR_M_SH,
        "N": SK_NECK,
    }
    bow_rows: dict[int, str] = {
        32: ".SSCCCCCCCSS.",
        33: ".OOWWCSCSWWOO",
        34: "OWWWWCCSWWWWO",
        35: "OWWWSCWWCSWWO",
        36: ".OOWWCCSSWWOO",
        37: "..OOHSSSSHHOO",
        38: ".DHHHHHHHHHHD",
        39: "..DHHHHHHHHHD",
        40: "...ODNNNNDO..",
    }
    for y, pat in bow_rows.items():
        for i, ch in enumerate(pat):
            if ch != ".":
                c[y, 42 + head_dx + i] = cmap[ch]

    for y in (41, 42):
        for x in range(44 + head_dx, 52 + head_dx):
            r, g, b, a = [int(v) for v in c[y, x]]
            if a > 0 and (0.299 * r + 0.587 * g + 0.114 * b < 45):
                c[y, x] = HR_M_SH if y == 41 else rgba(81, 145, 198)
    return c


def rebuild_mia_sheet(src_mia: np.ndarray) -> np.ndarray:
    out = np.zeros_like(src_mia)

    r0_c0 = get_cell(src_mia, 0, 0)
    r0_c1 = make_clean_idle_col1(r0_c0, split_y=70)
    for col in range(COLS):
        cell = r0_c1 if col == 1 else get_cell(src_mia, 0, col)
        set_cell(out, 0, col, warm_border_guard(cell))

    r1_c0 = clean_mia_back_bonnet_bow(get_cell(src_mia, 1, 0), head_dx=0)
    r1_c1 = make_clean_idle_col1(r1_c0, split_y=70)
    r1_c2 = clean_mia_back_bonnet_bow(get_cell(src_mia, 1, 2), head_dx=1)
    r1_c4 = clean_mia_back_bonnet_bow(get_cell(src_mia, 1, 4), head_dx=0)
    for col, cell in [(0, r1_c0), (1, r1_c1), (2, r1_c2), (3, r1_c0), (4, r1_c4), (5, r1_c0)]:
        set_cell(out, 1, col, warm_border_guard(cell))

    r2_c0 = get_cell(src_mia, 2, 0)
    r2_c1 = make_clean_idle_col1(r2_c0, split_y=70)
    for col in range(COLS):
        cell2 = r2_c1 if col == 1 else get_cell(src_mia, 2, col)
        cell2 = warm_border_guard(cell2)
        set_cell(out, 2, col, cell2)
        c3 = cell2[:, ::-1].copy()
        set_cell(out, 3, col, c3)

    return out


# ---------------------------------------------------------------------------
# 4. QA COMPARISON PNG (4x nearest-neighbor) & QUANTITATIVE STATS
# ---------------------------------------------------------------------------

def crop_tight_cell(sheet: np.ndarray, row: int, col: int, x0: int = 22, x1: int = 74, y0: int = 10, y1: int = 95) -> Image.Image:
    sub = sheet[row * CELL_H + y0 : row * CELL_H + y1, col * CELL_W + x0 : col * CELL_W + x1]
    return Image.fromarray(sub, mode="RGBA")


def build_qa_compare(
    old_aren: np.ndarray, new_aren: np.ndarray,
    old_lina: np.ndarray, new_lina: np.ndarray,
    old_mia: np.ndarray,  new_mia: np.ndarray,
) -> None:
    SCALE = 4
    cw, ch = 52, 85
    pad_x, pad_y = 6, 26
    tile_w, tile_h = cw * SCALE, ch * SCALE

    cols_canvas = 9
    total_w = cols_canvas * (tile_w + pad_x) + pad_x + 20
    sub_rows = 6
    total_h = sub_rows * (tile_h + pad_y) + 48

    canvas = Image.new("RGBA", (total_w, total_h), (34, 38, 46, 255))
    draw = ImageDraw.Draw(canvas)

    def paste_tile(row_idx: int, col_idx: int, sheet: np.ndarray, sr: int, sc: int, label: str, bg=(48, 54, 66, 255)) -> None:
        ox = 10 + col_idx * (tile_w + pad_x)
        oy = 32 + row_idx * (tile_h + pad_y)
        draw.rectangle([ox, oy, ox + tile_w, oy + tile_h], fill=bg, outline=(72, 80, 96, 255))
        tile = crop_tight_cell(sheet, sr, sc).resize((tile_w, tile_h), Image.Resampling.NEAREST)
        canvas.paste(tile, (ox, oy), tile)
        draw.text((ox + 4, oy - 14), label, fill=(240, 236, 210, 255))

    draw.text((12, 8), "R32 PARTY SPRITES QA REV2 (4x NEAREST-NEIGHBOR) | Row A: Old vs New Aren R0 | Row B: Party Compare | Row C: Aren R1-R3 & Back Cleanups", fill=(255, 224, 128, 255))

    for c in range(6):
        paste_tile(0, c, old_aren, 0, c, f"OLD Aren R0C{c}")
    for idx, (lbl, sh, col) in enumerate([
        ("6x OLD R0C0 Head", old_aren, 0),
        ("6x OLD R0C2 Head", old_aren, 2),
        ("6x OLD R0C4 Head", old_aren, 4),
    ]):
        ox = 10 + (6 + idx) * (tile_w + pad_x)
        oy = 32
        draw.rectangle([ox, oy, ox + tile_w, oy + tile_h], fill=(42, 46, 56, 255), outline=(140, 90, 90, 255))
        head = Image.fromarray(get_cell(sh, 0, col)[12:46, 31:65], mode="RGBA").resize((34 * 6, 34 * 6), Image.Resampling.NEAREST)
        canvas.paste(head, (ox + 2, oy + 60), head)
        draw.text((ox + 4, oy - 14), lbl, fill=(255, 160, 160, 255))

    for c in range(6):
        paste_tile(1, c, new_aren, 0, c, f"NEW Aren R0C{c}", bg=(44, 58, 70, 255))
    for idx, (lbl, sh, col) in enumerate([
        ("6x NEW R0C0 Head", new_aren, 0),
        ("6x NEW R0C2 Head", new_aren, 2),
        ("6x NEW R0C4 Head", new_aren, 4),
    ]):
        ox = 10 + (6 + idx) * (tile_w + pad_x)
        oy = 32 + 1 * (tile_h + pad_y)
        draw.rectangle([ox, oy, ox + tile_w, oy + tile_h], fill=(40, 56, 70, 255), outline=(100, 180, 255, 255))
        head = Image.fromarray(get_cell(sh, 0, col)[12:46, 31:65], mode="RGBA").resize((34 * 6, 34 * 6), Image.Resampling.NEAREST)
        canvas.paste(head, (ox + 2, oy + 60), head)
        draw.text((ox + 4, oy - 14), lbl, fill=(140, 220, 255, 255))

    party_b = [
        ("NEW Aren C0", new_aren, 0), ("NEW Aren C2", new_aren, 2), ("NEW Aren C4", new_aren, 4),
        ("NEW Lina C0", new_lina, 0), ("NEW Lina C2", new_lina, 2), ("NEW Lina C4", new_lina, 4),
        ("NEW Mia C0",  new_mia,  0), ("NEW Mia C2",  new_mia,  2), ("NEW Mia C4",  new_mia,  4),
    ]
    for idx, (lbl, sh, col) in enumerate(party_b):
        paste_tile(2, idx, sh, 0, col, lbl, bg=(52, 58, 68, 255))

    for c in range(6):
        paste_tile(3, c, new_aren, 1, c, f"NEW Aren R1C{c}")
        paste_tile(4, c, new_aren, 2, c, f"NEW Aren R2C{c}")
        paste_tile(5, c, new_aren, 3, c, f"NEW Aren R3C{c}")

    paste_tile(3, 6, old_lina, 1, 0, "OLD Lina R1C0", bg=(62, 48, 48, 255))
    paste_tile(3, 7, new_lina, 1, 0, "NEW Lina R1C0", bg=(44, 62, 54, 255))
    paste_tile(3, 8, new_lina, 1, 2, "NEW Lina R1C2", bg=(44, 62, 54, 255))

    paste_tile(4, 6, old_mia,  1, 0, "OLD Mia R1C0",  bg=(62, 48, 48, 255))
    paste_tile(4, 7, new_mia,  1, 0, "NEW Mia R1C0",  bg=(44, 56, 68, 255))
    paste_tile(4, 8, new_mia,  1, 2, "NEW Mia R1C2",  bg=(44, 56, 68, 255))

    paste_tile(5, 6, old_lina, 0, 2, "OLD Lina R0C2", bg=(62, 48, 48, 255))
    paste_tile(5, 7, new_lina, 0, 2, "NEW Lina R0C2", bg=(44, 62, 54, 255))
    paste_tile(5, 8, new_mia,  0, 1, "NEW Mia R0C1",  bg=(44, 56, 68, 255))

    QA_PATH.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(QA_PATH, optimize=False)


def count_stride_gap(cell: np.ndarray, y0: int = 75, y1: int = 93, x_mid: int = 47) -> int:
    gap_rows = 0
    for y in range(y0, y1):
        xs = np.where(cell[y, :, 3] > 0)[0]
        if xs.size == 0:
            continue
        left_xs = xs[xs < x_mid]
        right_xs = xs[xs > x_mid]
        if left_xs.size and right_xs.size and int(right_xs.min() - left_xs.max() - 1) >= 1:
            gap_rows += 1
    return gap_rows


def print_sanity_stats(
    old_aren: np.ndarray, new_aren: np.ndarray,
    old_lina: np.ndarray, new_lina: np.ndarray,
    old_mia: np.ndarray,  new_mia: np.ndarray,
) -> None:
    print("=== R32 PARTY SPRITES QUANTITATIVE SANITY STATS (REV 2) ===")
    for name, sh in [("OLD Aren", old_aren), ("NEW Aren", new_aren), ("NEW Lina", new_lina), ("NEW Mia", new_mia)]:
        c0 = get_cell(sh, 0, 0)
        skin_c0 = int(np.sum((c0[24:40, :, 3] > 0) & is_skin_px(c0[24:40, :, :3])))
        c2 = get_cell(sh, 0, 2)
        skin_c2 = int(np.sum((c2[24:41, :, 3] > 0) & is_skin_px(c2[24:41, :, :3])))
        blue_c0 = int(np.sum((c0[28:38, :, 3] > 0) & is_deep_blue_iris(c0[28:38, :, :3])))
        blue_r2 = int(np.sum((get_cell(sh, 2, 0)[28:38, :, 3] > 0) & is_deep_blue_iris(get_cell(sh, 2, 0)[28:38, :, :3])))
        print(f"  {name:10s} | R0C0 face skin px={skin_c0:3d} | R0C2 face skin px={skin_c2:3d} | R0 blue iris px={blue_c0:2d} | R2 blue iris px={blue_r2:2d}")

    hw_list, tw_list = [], []
    head_diffs = {}
    c0 = get_cell(new_aren, 0, 0)
    for col in range(COLS):
        cc = get_cell(new_aren, 0, col)
        _, hxs = np.where(cc[13:41, :, 3] > 0)
        _, txs = np.where(cc[43:51, :, 3] > 0)
        hw_list.append(int(hxs.max() - hxs.min() + 1))
        tw_list.append(int(txs.max() - txs.min() + 1))
        if col in (1, 2, 4):
            head_diffs[col] = int(np.sum(np.any(cc[14:40] != c0[13:39], axis=-1)))
        elif col in (3, 5):
            head_diffs[col] = int(np.sum(np.any(cc[13:40] != c0[13:40], axis=-1)))
    print(f"  Aren R0 head widths (c0..c5): {hw_list} (all equal={len(set(hw_list))==1})")
    print(f"  Aren R0 shoulder widths (c0..c5, y43..50): {tw_list} (all equal={len(set(tw_list))==1})")
    print(f"  Aren R0 aligned head pixel diff vs C0: {head_diffs}")

    for col in (2, 4):
        cc = get_cell(new_aren, 0, col)
        gap_rows = count_stride_gap(cc, y0=75, y1=93, x_mid=47)
        ly = np.where(cc[75:95, 34:47, 3] > 0)[0].max() + 75
        ry = np.where(cc[75:95, 49:62, 3] > 0)[0].max() + 75
        print(f"  Aren R0C{col} stride: gap_rows(y75..92)={gap_rows}/18, left_boot_ymax={ly}, right_boot_ymax={ry}")

    r2_skin, r2_iris = [], []
    for col in range(COLS):
        cc = get_cell(new_aren, 2, col)
        r2_skin.append(int(np.sum((cc[25:40, :, 3] > 0) & is_skin_px(cc[25:40, :, :3]))))
        r2_iris.append(int(np.sum((cc[28:38, :, 3] > 0) & is_deep_blue_iris(cc[28:38, :, :3]))))
    print(f"  Aren R2 face skin px (c0..c5): {r2_skin}")
    print(f"  Aren R2 blue iris px (c0..c5): {r2_iris}")

    for label, old_s, new_s in [("Lina", old_lina, new_lina), ("Mia", old_mia, new_mia)]:
        c0 = get_cell(new_s, 0, 0)
        c1 = get_cell(new_s, 0, 1)
        _, hx0 = np.where(c0[16:40, :, 3] > 0)
        _, hx1 = np.where(c1[16:41, :, 3] > 0)
        _, tx0 = np.where(c0[45:62, :, 3] > 0)
        _, tx1 = np.where(c1[45:62, :, 3] > 0)
        print(f"  {label:4s} R0 C0 vs C1 bloat check: hw {hx0.max()-hx0.min()+1}->{hx1.max()-hx1.min()+1}, tw {tx0.max()-tx0.min()+1}->{tx1.max()-tx1.min()+1}")
        if label == "Lina":
            cc2 = get_cell(new_s, 0, 2)
            cc4 = get_cell(new_s, 0, 4)
            print(f"  Lina R0C2 boot lift balance: left_ymax={np.where(cc2[75:95,37:53,3]>0)[0].max()+75}, right_ymax={np.where(cc2[75:95,54:65,3]>0)[0].max()+75}")
            print(f"  Lina R0C4 boot lift balance: left_ymax={np.where(cc4[75:95,37:49,3]>0)[0].max()+75}, right_ymax={np.where(cc4[75:95,50:65,3]>0)[0].max()+75}")
            print(f"  Lina R1C0 cleaned dark noise pixels: {int(np.sum(np.any(get_cell(old_s,1,0) != get_cell(new_s,1,0), axis=-1)))}")
        else:
            print(f"  Mia R1C0 cleaned bonnet bow/gap pixels: {int(np.sum(np.any(get_cell(old_s,1,0) != get_cell(new_s,1,0), axis=-1)))}")

    for name, sh in [("aren", new_aren), ("lina", new_lina), ("mia", new_mia)]:
        semi = int(np.sum((sh[:, :, 3] > 0) & (sh[:, :, 3] < 255)))
        assert semi == 0, f"{name} has {semi} semi-transparent pixels!"
        assert sh.shape == (384, 576, 4), f"{name} wrong shape {sh.shape}"
    print("  All 3 sheets verified: 576x384 RGBA, 0 semi-transparent pixels (crisp pixel art).")


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    old_aren = load_sheet("aren")
    old_lina = load_sheet("lina")
    old_mia = load_sheet("mia")

    new_aren = rebuild_aren_sheet(old_aren)
    new_lina = rebuild_lina_sheet(old_lina)
    new_mia = rebuild_mia_sheet(old_mia)

    for name, sh in [("aren", new_aren), ("lina", new_lina), ("mia", new_mia)]:
        Image.fromarray(sh, mode="RGBA").save(OUT_DIR / f"{name}_sheet.png", optimize=False)

    build_qa_compare(old_aren, new_aren, old_lina, new_lina, old_mia, new_mia)
    print_sanity_stats(old_aren, new_aren, old_lina, new_lina, old_mia, new_mia)
    print(f"Saved sheets -> {OUT_DIR}")
    print(f"Saved QA compare -> {QA_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
