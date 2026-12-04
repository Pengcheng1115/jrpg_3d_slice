#!/usr/bin/env python3
"""Deterministic 64x64 RGBA8 Accessory Icon Pack Generator for Round 43.

Matches the Round 35 icon pipeline (4x supersampled 256x256 -> LANCZOS 64x64,
vertical gradient shading, crisp dark marine-ink contour & soft ambient drop shadow)
and generates 8 unique accessory icons under:
  godot_project/assets/round43/icons/*.png

Also renders a side-by-side light/dark labeled contact sheet (comparing R35 + R43
accessory icons to prove 0 duplication and instant silhouette recognition):
  deliverables/round43/r43_accessory_icons_sheet.png
"""

from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Callable, List, Optional, Sequence, Tuple

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
R35_ICONS_DIR = REPO_ROOT / "godot_project" / "assets" / "round35_xc_systems" / "icons"
R43_ICONS_DIR = REPO_ROOT / "godot_project" / "assets" / "round43" / "icons"
DELIV_R43 = REPO_ROOT / "deliverables" / "round43"
CONTACT_SHEET_PATH = DELIV_R43 / "r43_accessory_icons_sheet.png"
FONTS_DIR = REPO_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui"
FONT_WENKAI = FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"
FONT_NUM = FONTS_DIR / "Bitter-Bold.ttf"

SIZE = 64
SS = 4
CANVAS = SIZE * SS  # 256x256 supersampled canvas

RGBA = Tuple[int, int, int, int]

INK_DARK: RGBA = (17, 34, 52, 255)
INK_WARM: RGBA = (46, 30, 20, 255)
WHITE_SPEC: RGBA = (255, 255, 255, 238)
SKY_GLOW: RGBA = (146, 236, 252, 225)
GOLD_BRIGHT: RGBA = (250, 214, 118, 255)
GOLD_MID: RGBA = (218, 158, 52, 255)
GOLD_DEEP: RGBA = (146, 94, 24, 255)
BRASS_BRIGHT: RGBA = (238, 198, 108, 255)
BRASS_MID: RGBA = (188, 138, 56, 255)
BRASS_DARK: RGBA = (118, 78, 28, 255)
STEEL_BRIGHT: RGBA = (234, 244, 252, 255)
STEEL_MID: RGBA = (162, 188, 210, 255)
STEEL_DARK: RGBA = (82, 108, 134, 255)
SILVER_BRIGHT: RGBA = (242, 248, 255, 255)
SILVER_MID: RGBA = (184, 204, 226, 255)
SILVER_DARK: RGBA = (106, 128, 154, 255)
TEAL_BRIGHT: RGBA = (104, 234, 224, 255)
TEAL_MID: RGBA = (36, 176, 182, 255)
TEAL_DARK: RGBA = (20, 108, 124, 255)
EMERALD_BRIGHT: RGBA = (122, 240, 172, 255)
EMERALD_MID: RGBA = (42, 176, 118, 255)
EMERALD_DARK: RGBA = (18, 106, 68, 255)
JADE_BRIGHT: RGBA = (170, 242, 206, 255)
JADE_MID: RGBA = (88, 198, 152, 255)
JADE_DARK: RGBA = (42, 128, 94, 255)
CRIMSON_BRIGHT: RGBA = (255, 132, 118, 255)
CRIMSON_MID: RGBA = (218, 56, 54, 255)
CRIMSON_DARK: RGBA = (132, 24, 30, 255)
PEARL_BRIGHT: RGBA = (254, 252, 248, 255)
PEARL_MID: RGBA = (224, 232, 244, 255)
PEARL_SHADE: RGBA = (126, 166, 206, 255)
IVORY_BRIGHT: RGBA = (252, 248, 236, 255)
IVORY_MID: RGBA = (224, 214, 190, 255)


def new_canvas() -> Image.Image:
    return Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))


def pt(x: float, y: float) -> Tuple[float, float]:
    return (x * SS, y * SS)


def pts(coords: Sequence[Tuple[float, float]]) -> List[Tuple[float, float]]:
    return [(x * SS, y * SS) for x, y in coords]


def rect(x0: float, y0: float, x1: float, y1: float) -> Tuple[float, float, float, float]:
    return (x0 * SS, y0 * SS, x1 * SS, y1 * SS)


def sw(w: float) -> int:
    return max(2, int(round(w * SS)))


def draw_sparkle(d: ImageDraw.ImageDraw, cx: float, cy: float, r: float, col: RGBA = WHITE_SPEC) -> None:
    x, y = cx * SS, cy * SS
    big = r * SS
    small = big * 0.28
    poly = [
        (x, y - big), (x + small, y - small), (x + big, y), (x + small, y + small),
        (x, y + big), (x - small, y + small), (x - big, y), (x - small, y - small),
    ]
    d.polygon(poly, fill=col)


def draw_star(
    d: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r_out: float,
    r_in: float,
    n: int,
    col: RGBA,
    outline: Optional[RGBA] = None,
    rot_deg: float = -90.0,
) -> None:
    poly = []
    for i in range(n * 2):
        rad_r = r_out if i % 2 == 0 else r_in
        ang = math.radians(rot_deg + i * (180.0 / n))
        poly.append(((cx + math.cos(ang) * rad_r) * SS, (cy + math.sin(ang) * rad_r) * SS))
    d.polygon(poly, fill=col, outline=outline)


def shade_vertical(img: Image.Image, top_mul: float = 1.10, bot_mul: float = 0.86) -> Image.Image:
    arr = np.array(img, dtype=np.float32)
    alpha = arr[:, :, 3]
    ys = np.where(alpha > 20)[0]
    if ys.size == 0:
        return img
    y_min, y_max = float(ys.min()), float(max(ys.min() + 1, ys.max()))
    y_grid = np.broadcast_to(np.arange(CANVAS, dtype=np.float32)[:, None], (CANVAS, CANVAS))
    t = np.clip((y_grid - y_min) / (y_max - y_min), 0.0, 1.0)
    mul = top_mul + (bot_mul - top_mul) * t
    arr[:, :, 0] = np.clip(arr[:, :, 0] * mul, 0, 255)
    arr[:, :, 1] = np.clip(arr[:, :, 1] * mul, 0, 255)
    arr[:, :, 2] = np.clip(arr[:, :, 2] * mul, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def add_contour_and_shadow(
    img: Image.Image,
    outline_col: RGBA = INK_DARK,
    outline_px: int = 4,
    shadow_alpha: int = 68,
    solid_outline: bool = False,
) -> Image.Image:
    arr = np.array(img, dtype=np.uint8)
    alpha_src = ((arr[:, :, 3] > 64).astype(np.uint8) * 255) if solid_outline else arr[:, :, 3]
    alpha_img = Image.fromarray(alpha_src, mode="L")
    k = outline_px * 2 + 1
    dilated = alpha_img.filter(ImageFilter.MaxFilter(k))

    outline_layer = Image.new("RGBA", (CANVAS, CANVAS), (outline_col[0], outline_col[1], outline_col[2], 0))
    out_arr = np.array(outline_layer, dtype=np.uint8)
    out_arr[:, :, 3] = np.clip(np.array(dilated, dtype=np.int16) * outline_col[3] // 255, 0, 255).astype(np.uint8)
    outline_layer = Image.fromarray(out_arr, mode="RGBA")

    sh_alpha = dilated.filter(ImageFilter.GaussianBlur(4.0))
    sh_arr = np.zeros((CANVAS, CANVAS, 4), dtype=np.uint8)
    sh_arr[:, :, 0] = 10
    sh_arr[:, :, 1] = 24
    sh_arr[:, :, 2] = 40
    sh_arr[:, :, 3] = (np.array(sh_alpha, dtype=np.float32) * (shadow_alpha / 255.0)).astype(np.uint8)
    sh_img = Image.fromarray(sh_arr, mode="RGBA")
    sh_shifted = ImageChops.offset(sh_img, 0, 7)

    comp = Image.alpha_composite(sh_shifted, outline_layer)
    comp = Image.alpha_composite(comp, img)
    return comp


def finalize_icon(
    img: Image.Image,
    apply_shade: bool = True,
    outline_px: int = 4,
    outline_col: RGBA = INK_DARK,
    solid_outline: bool = False,
) -> Image.Image:
    if apply_shade:
        img = shade_vertical(img, 1.10, 0.86)
    img = add_contour_and_shadow(img, outline_col, outline_px=outline_px, shadow_alpha=68, solid_outline=solid_outline)
    return img.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


# ===========================================================================
# R43 NEW ACCESSORY ICONS (8)
# ===========================================================================

def icon_acc_feather() -> Image.Image:
    """Emerald-teal gale tail feather with curved gold quill."""
    im = new_canvas()
    d = ImageDraw.Draw(im)

    # Outer emerald-teal plume vane with crisp gale V-notches
    upper_vane = [
        (17, 45), (16, 36), (21, 27), (26, 25), (27, 19),
        (35, 13), (42, 12), (46, 9), (53, 8), (52, 14),
        (46, 20), (35, 31), (24, 41),
    ]
    lower_vane = [
        (17, 45), (24, 41), (35, 31), (46, 20), (52, 14),
        (51, 21), (44, 29), (39, 31), (41, 35), (34, 43),
        (26, 47), (21, 48),
    ]
    d.polygon(pts(lower_vane), fill=EMERALD_DARK)
    d.polygon(pts(upper_vane), fill=EMERALD_MID)

    # Bright teal-cyan upper highlight ribbon + feather barb ribs
    highlight_band = [
        (20, 41), (22, 32), (28, 24), (36, 16), (45, 11), (51, 10),
        (47, 16), (36, 27), (25, 38),
    ]
    d.polygon(pts(highlight_band), fill=TEAL_BRIGHT)
    for t in (0.28, 0.44, 0.60, 0.76):
        bx = 18 + (49 - 18) * t
        by = 44 + (11 - 44) * t
        d.line(pts([(bx, by), (bx - 5.5, by - 5.0)]), fill=EMERALD_BRIGHT, width=sw(1.2))
        d.line(pts([(bx, by), (bx + 5.5, by + 2.5)]), fill=TEAL_MID, width=sw(1.2))

    # Sweeping golden quill spine + ornate gold quill ferrule at base
    d.line(pts([(10, 53), (20, 43), (34, 29), (50, 12)]), fill=GOLD_MID, width=sw(2.6))
    d.line(pts([(10.5, 52.5), (20, 43), (34, 29), (49, 13)]), fill=GOLD_BRIGHT, width=sw(1.2))
    d.polygon(pts([(9, 54), (16, 43), (20, 47), (11, 55)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.ellipse(rect(16.5, 42.5, 21.5, 47.5), fill=GOLD_MID, outline=INK_DARK, width=sw(0.9))

    # Gale wind-wisp & sparkle
    d.arc(rect(24, 14, 48, 38), start=190, end=275, fill=SKY_GLOW, width=sw(1.5))
    draw_sparkle(d, 46, 13, 3.2, WHITE_SPEC)
    return finalize_icon(im)


def icon_acc_anklet() -> Image.Image:
    """Golden wheat-braided anklet ring with emerald leaf & wheat charm."""
    im = new_canvas()
    d = ImageDraw.Draw(im)

    # Back half of braided elliptical anklet band (3/4 perspective)
    d.arc(rect(10, 16, 54, 42), start=180, end=360, fill=GOLD_DEEP, width=sw(6.2))
    d.arc(rect(11, 17, 53, 41), start=188, end=352, fill=GOLD_MID, width=sw(3.6))

    # Front braided gold band with repeating wheat-knot segments
    d.arc(rect(10, 16, 54, 42), start=0, end=180, fill=GOLD_MID, width=sw(6.8))
    d.arc(rect(11, 17, 53, 41), start=10, end=170, fill=GOLD_BRIGHT, width=sw(3.2))

    for deg in range(25, 165, 22):
        rad = math.radians(deg)
        lx = 32 + math.cos(rad) * 21.0
        ly = 29 + math.sin(rad) * 12.2
        d.ellipse(rect(lx - 2.3, ly - 1.8, lx + 2.3, ly + 1.8), fill=GOLD_BRIGHT, outline=GOLD_DEEP, width=sw(0.8))

    # Dangling emerald leaf + golden wheat charm suspended from front-right (x=37, y=40)
    d.ellipse(rect(34.5, 37.5, 40.5, 43.5), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
    leaf = [(38, 41), (48, 46), (47, 55), (37, 56), (33, 48)]
    d.polygon(pts(leaf), fill=EMERALD_MID, outline=INK_DARK)
    d.polygon(pts([(38, 42), (46, 47), (43, 53), (36, 48)]), fill=EMERALD_BRIGHT)
    d.line(pts([(38, 42), (44, 53)]), fill=GOLD_BRIGHT, width=sw(1.2))
    # Tiny twin golden wheat drops beside leaf
    d.ellipse(rect(26, 41, 32, 48), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(0.9))
    d.ellipse(rect(25, 46, 30, 52), fill=GOLD_MID, outline=INK_DARK, width=sw(0.8))
    draw_sparkle(d, 23, 21, 2.8, WHITE_SPEC)
    return finalize_icon(im)


def icon_acc_jade_bell() -> Image.Image:
    """Carved celadon-jade windbell with gold clapper & red silk tassel."""
    im = new_canvas()
    d = ImageDraw.Draw(im)

    # Top carved gold-and-jade suspension ring
    d.ellipse(rect(27.5, 6, 36.5, 14.5), outline=GOLD_BRIGHT, width=sw(2.2))
    d.ellipse(rect(29, 12.5, 35, 17.5), fill=GOLD_MID, outline=INK_DARK, width=sw(0.9))

    # Lotus-curved carved celadon jade dome
    bell_body = [
        (16, 33), (18, 21), (25, 15), (32, 14),
        (39, 15), (46, 21), (48, 33),
        (51, 38), (44, 40), (32, 39), (20, 40), (13, 38),
    ]
    d.polygon(pts(bell_body), fill=JADE_MID, outline=INK_DARK)
    # Left luminous celadon highlight + right cool shadow
    d.polygon(pts([(18, 21), (25, 15), (32, 14), (31, 39), (20, 40), (13, 38), (16, 33)]), fill=JADE_BRIGHT)
    d.polygon(pts([(36, 15), (46, 21), (48, 33), (51, 38), (44, 40), (36, 39)]), fill=JADE_DARK)
    # Carved cloud-scroll collar & scalloped gold rim
    d.arc(rect(18, 24, 34, 34), start=20, end=170, fill=PEARL_BRIGHT, width=sw(1.4))
    d.line(pts([(15, 36.5), (49, 36.5)]), fill=GOLD_BRIGHT, width=sw(2.2))

    # Golden clapper bead & crimson Chinese silk knot
    d.ellipse(rect(28.5, 37.5, 35.5, 44.0), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
    d.rounded_rectangle(rect(28.5, 42.5, 35.5, 46.5), radius=sw(1.4), fill=CRIMSON_MID, outline=INK_DARK, width=sw(0.9))

    # Flowing crimson silk tassel
    tassel = [(29, 46), (35, 46), (40, 57), (34.5, 55.5), (32, 58), (29, 55.5), (24, 57)]
    d.polygon(pts(tassel), fill=CRIMSON_MID, outline=INK_DARK)
    d.polygon(pts([(30, 46.5), (33.5, 46.5), (35, 56), (27, 56)]), fill=CRIMSON_BRIGHT)
    draw_sparkle(d, 23, 21, 3.0, WHITE_SPEC)
    return finalize_icon(im)


def icon_acc_ruby_brooch() -> Image.Image:
    """Crimson faceted oval ruby brooch in ornate gold scroll bezel."""
    im = new_canvas()
    d = ImageDraw.Draw(im)

    # Subtle gold brooch pin ends peeking behind left/right
    d.line(pts([(7, 32), (57, 32)]), fill=GOLD_MID, width=sw(2.0))
    d.ellipse(rect(6, 30, 10, 34), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(0.8))

    # Ornate baroque gold filigree frame (4 scroll lobes + oval ring)
    d.ellipse(rect(27, 10, 37, 20), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.1))
    d.ellipse(rect(27, 44, 37, 54), fill=GOLD_MID, outline=INK_DARK, width=sw(1.1))
    d.ellipse(rect(9, 27, 19, 37), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.1))
    d.ellipse(rect(45, 27, 55, 37), fill=GOLD_MID, outline=INK_DARK, width=sw(1.1))

    d.ellipse(rect(12, 15, 52, 49), fill=GOLD_MID, outline=INK_DARK, width=sw(1.4))
    d.ellipse(rect(14, 17, 50, 47), fill=GOLD_BRIGHT)

    # Multi-faceted crimson oval ruby core
    d.ellipse(rect(18, 21, 46, 43), fill=CRIMSON_DARK, outline=INK_DARK, width=sw(1.1))
    d.polygon(pts([(23, 23), (41, 23), (45, 32), (41, 41), (23, 41), (19, 32)]), fill=CRIMSON_MID)
    d.polygon(pts([(25, 25), (39, 25), (41, 31), (37, 37), (25, 37), (22, 31)]), fill=CRIMSON_BRIGHT)
    # 4 gold claw prongs clamping the ruby
    for px, py in ((21, 22), (43, 22), (21, 42), (43, 42)):
        d.ellipse(rect(px - 2.0, py - 2.0, px + 2.0, py + 2.0), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(0.8))

    draw_sparkle(d, 26, 27, 3.6, WHITE_SPEC)
    return finalize_icon(im)


def icon_acc_sentinel_seal() -> Image.Image:
    """Silver-steel shield-crested sentinel wax/metal seal."""
    im = new_canvas()
    d = ImageDraw.Draw(im)

    # Top steel ring tab (with clean dark ink rim)
    d.ellipse(rect(27.5, 6, 36.5, 14.5), outline=INK_DARK, width=sw(3.2))
    d.ellipse(rect(27.5, 6, 36.5, 14.5), outline=STEEL_MID, width=sw(1.8))

    # Organic scalloped crimson wax seal backing (seamless unified polygon, no detached dots)
    wax_pts = []
    for i in range(16):
        ang = math.radians(i * 22.5)
        rad_w = 22.0 if i % 2 == 0 else 19.0
        if i in (2, 3):
            rad_w += 1.2
        wax_pts.append((32 + math.cos(ang) * rad_w, 34 + math.sin(ang) * rad_w))
    d.polygon(pts(wax_pts), fill=CRIMSON_MID, outline=INK_DARK)

    # Crisp octagonal silver-steel sentinel signet plate
    oct_pts = []
    for i in range(8):
        ang = math.radians(22.5 + i * 45.0)
        oct_pts.append((32 + math.cos(ang) * 16.5, 33 + math.sin(ang) * 16.5))
    d.polygon(pts(oct_pts), fill=STEEL_MID, outline=INK_DARK)
    d.ellipse(rect(18.5, 19.5, 45.5, 46.5), fill=CRIMSON_DARK, outline=STEEL_BRIGHT, width=sw(1.5))

    # Raised silver-steel sentinel kite shield + gold star/chevron inside
    shield = [(32, 20.5), (41.5, 24), (40, 35.5), (32, 43.5), (24, 35.5), (22.5, 24)]
    d.polygon(pts(shield), fill=STEEL_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(32, 20.5), (41.5, 24), (40, 35.5), (32, 43.5)]), fill=STEEL_MID)
    d.polygon(pts([(32, 25), (36.5, 29.5), (32, 37), (27.5, 29.5)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    draw_sparkle(d, 25, 22, 2.8, WHITE_SPEC)
    return finalize_icon(im)


def icon_acc_caravan_compass() -> Image.Image:
    """Open hinged brass expedition pocket compass with turquoise needle."""
    im = new_canvas()
    d = ImageDraw.Draw(im)

    # Open hinged top-left brass lid (foreshortened oval tilted at upper-left)
    d.ellipse(rect(10, 7, 36, 26), fill=BRASS_MID, outline=INK_DARK, width=sw(1.3))
    d.ellipse(rect(13, 9.5, 33, 23.5), fill=BRASS_BRIGHT, outline=BRASS_DARK, width=sw(1.0))
    d.line(pts([(18, 16.5), (28, 16.5)]), fill=BRASS_DARK, width=sw(1.1))

    # Hinge + top-right crown ring
    d.rounded_rectangle(rect(20, 20, 27, 26), radius=sw(1.0), fill=BRASS_DARK, outline=INK_DARK, width=sw(0.8))
    d.ellipse(rect(44, 19, 53, 28), outline=BRASS_BRIGHT, width=sw(2.0))

    # Main brass pocket compass body (shifted slightly lower-right for open silhouette)
    d.ellipse(rect(16, 20, 54, 58), fill=BRASS_MID, outline=INK_DARK, width=sw(1.5))
    d.ellipse(rect(20, 24, 50, 54), fill=IVORY_BRIGHT, outline=BRASS_BRIGHT, width=sw(1.6))

    # Compass rose crosshairs
    cx, cy = 35.0, 39.0
    for a in (0, 90, 180, 270):
        rad = math.radians(a)
        d.line(
            pts([(cx + math.cos(rad) * 10.5, cy + math.sin(rad) * 10.5),
                 (cx + math.cos(rad) * 14.0, cy + math.sin(rad) * 14.0)]),
            fill=BRASS_DARK,
            width=sw(1.4),
        )

    # Tilted turquoise/brass expedition needle pointing NE (~40 deg)
    d.polygon(pts([(44, 29), (37, 41), (33, 37)]), fill=TEAL_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(26, 49), (33, 37), (37, 41)]), fill=BRASS_DARK, outline=INK_DARK)
    d.ellipse(rect(32.5, 36.5, 37.5, 41.5), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(0.8))
    draw_sparkle(d, 25, 29, 2.8, WHITE_SPEC)
    return finalize_icon(im)


def icon_acc_pearl_pendant() -> Image.Image:
    """Luminous ocean pearl teardrop pendant on silver chain with crisp parchment contrast."""
    im = new_canvas()
    d = ImageDraw.Draw(im)

    deep_ink: RGBA = (10, 22, 38, 255)
    chain_steel: RGBA = (84, 114, 146, 255)
    rim_pearl: RGBA = (102, 142, 186, 255)

    # Graceful silver chain arch (high-contrast dark steel outer rim + bright silver highlight)
    d.arc(rect(15, 7, 49, 31), start=15, end=165, fill=deep_ink, width=sw(3.8))
    d.arc(rect(15, 7, 49, 31), start=15, end=165, fill=chain_steel, width=sw(2.8))
    d.arc(rect(15.5, 7.5, 48.5, 30.5), start=20, end=160, fill=SILVER_BRIGHT, width=sw(1.3))

    # Sculpted silver seashell bail + turquoise gem stud
    d.polygon(pts([(24.5, 22), (32, 17.0), (39.5, 22), (36, 28.5), (28, 28.5)]), fill=chain_steel, outline=deep_ink)
    d.polygon(pts([(27, 22), (32, 19), (37, 22), (34.5, 27), (29.5, 27)]), fill=SILVER_BRIGHT)
    d.ellipse(rect(29.8, 21.3, 34.2, 25.7), fill=TEAL_BRIGHT, outline=deep_ink, width=sw(0.9))

    # Luminous ocean teardrop pearl with deeper slate-blue outer bevel so outline pops on #FCF8EE
    drop_poly = [
        (32, 26), (39.8, 33), (44.8, 41.5), (42.8, 50.2), (37.5, 55.2),
        (32, 56.8), (26.5, 55.2), (21.2, 50.2), (19.2, 41.5), (24.2, 33),
    ]
    d.polygon(pts(drop_poly), fill=rim_pearl, outline=deep_ink)
    d.ellipse(rect(21.5, 32.5, 42.0, 53.5), fill=PEARL_MID)
    d.ellipse(rect(22.5, 33.0, 38.8, 49.0), fill=PEARL_BRIGHT)
    d.ellipse(rect(24.5, 34.5, 32.5, 42.5), fill=WHITE_SPEC)
    draw_sparkle(d, 27, 36, 3.3, WHITE_SPEC)
    return finalize_icon(im, apply_shade=False, outline_px=5, outline_col=deep_ink, solid_outline=True)


def icon_item_highland_elixir() -> Image.Image:
    """Jade-cyan highland wind-lotus crystal elixir flask with sapphire stopper & swirling wind leaf."""
    im = new_canvas()
    d = ImageDraw.Draw(im)

    # Faceted sapphire-cyan crystal diamond stopper + silver collar
    stopper = [(32, 6), (38, 12), (35.5, 18), (28.5, 18), (26, 12)]
    d.polygon(pts(stopper), fill=SKY_GLOW, outline=INK_DARK)
    d.polygon(pts([(32, 6), (38, 12), (35.5, 18), (32, 18)]), fill=TEAL_MID)
    d.rounded_rectangle(rect(25, 17.5, 39, 22.5), radius=sw(1.2), fill=SILVER_MID, outline=INK_DARK, width=sw(1.2))
    d.line(pts([(27, 19.5), (37, 19.5)]), fill=SILVER_BRIGHT, width=sw(1.1))

    # Tall faceted emerald-teal crystal bottle silhouette (distinct from round golden honey elixir)
    flask_poly = [
        (26.5, 22.5), (37.5, 22.5), (48, 34), (46.5, 48.5),
        (38.5, 56.5), (25.5, 56.5), (17.5, 48.5), (16, 34),
    ]
    d.polygon(pts(flask_poly), fill=TEAL_DARK, outline=INK_DARK)
    # Inner jade-emerald glass facets + bright cyan elixir liquid level
    inner_glass = [
        (27.5, 24.5), (36.5, 24.5), (45.5, 34.5), (44.2, 47.2),
        (37.5, 54.2), (26.5, 54.2), (19.8, 47.2), (18.5, 34.5),
    ]
    d.polygon(pts(inner_glass), fill=JADE_DARK)
    liquid_poly = [
        (19.0, 35.5), (45.0, 35.5), (44.2, 47.2),
        (37.5, 54.2), (26.5, 54.2), (19.8, 47.2),
    ]
    d.polygon(pts(liquid_poly), fill=EMERALD_MID)
    d.polygon(pts([(21, 35.5), (37, 35.5), (34, 52), (25.5, 52), (20.8, 46)]), fill=TEAL_BRIGHT)

    # Diagonal emerald-jade highland wind-lotus leaf & swirling gale ribbon across waist
    d.arc(rect(10, 29, 54, 51), start=15, end=172, fill=SKY_GLOW, width=sw(2.6))
    d.arc(rect(11, 25, 53, 47), start=192, end=342, fill=EMERALD_BRIGHT, width=sw(1.8))
    lotus_leaf = [(42, 44), (54, 34), (55, 41), (48, 49)]
    d.polygon(pts(lotus_leaf), fill=EMERALD_BRIGHT, outline=INK_DARK)
    d.line(pts([(43, 44), (53, 36)]), fill=WHITE_SPEC, width=sw(1.0))

    # Crisp diagonal crystal glass specular streak & central wind-star emblem
    d.line(pts([(22, 30), (20, 44)]), fill=WHITE_SPEC, width=sw(1.8))
    draw_sparkle(d, 32, 43, 4.4, WHITE_SPEC)
    return finalize_icon(im, apply_shade=False, outline_px=5, solid_outline=True)


def icon_acc_wind_crest() -> Image.Image:
    """Radiant gold-and-cyan winged wind-seal emblem."""
    im = new_canvas()
    d = ImageDraw.Draw(im)

    # Sweeping symmetric triple-feather golden & cyan wings (left & right)
    left_wing = [(22, 32), (6, 17), (12, 27), (7, 29), (15, 36), (10, 39), (22, 40)]
    right_wing = [(42, 32), (58, 17), (52, 27), (57, 29), (49, 36), (54, 39), (42, 40)]
    d.polygon(pts(left_wing), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.polygon(pts(right_wing), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(21, 33), (10, 22), (16, 32), (14, 37), (22, 38)]), fill=TEAL_BRIGHT)
    d.polygon(pts([(43, 33), (54, 22), (48, 32), (50, 37), (42, 38)]), fill=TEAL_BRIGHT)

    # Top & bottom golden wind-crest spires
    d.polygon(pts([(32, 9), (37, 20), (27, 20)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(32, 55), (36, 46), (28, 46)]), fill=GOLD_MID, outline=INK_DARK)

    # Central glowing cyan wind-seal medallion inside ornate gold bezel
    d.ellipse(rect(19, 19, 45, 45), fill=GOLD_MID, outline=INK_DARK, width=sw(1.4))
    d.ellipse(rect(22, 22, 42, 42), fill=TEAL_DARK, outline=GOLD_BRIGHT, width=sw(1.6))
    d.ellipse(rect(24.5, 24.5, 39.5, 39.5), fill=TEAL_MID)
    # Crisp glowing cyan wind-swirl glyph
    d.arc(rect(25.5, 25.5, 38.5, 38.5), start=200, end=70, fill=SKY_GLOW, width=sw(2.2))
    d.arc(rect(28, 28, 36, 36), start=20, end=250, fill=WHITE_SPEC, width=sw(1.6))
    draw_sparkle(d, 32, 32, 3.0, WHITE_SPEC)
    return finalize_icon(im, apply_shade=False)


ICON_SPECS: List[Tuple[str, str, str, Callable[[], Image.Image]]] = [
    ("acc_feather", "苍翠疾风尾羽", "eq_acc_gale_feather", icon_acc_feather),
    ("acc_anklet", "黄金麦穗脚环", "eq_acc_vital_anklet", icon_acc_anklet),
    ("acc_jade_bell", "碧玉风铃", "eq_acc_jade_windbell", icon_acc_jade_bell),
    ("acc_ruby_brooch", "红宝石胸针", "eq_acc_ruby_brooch", icon_acc_ruby_brooch),
    ("acc_sentinel_seal", "哨卫印记", "eq_acc_sentinel_seal", icon_acc_sentinel_seal),
    ("acc_caravan_compass", "商队罗盘", "eq_acc_caravan_compass", icon_acc_caravan_compass),
    ("acc_pearl_pendant", "珍珠吊坠", "eq_acc_pearl_pendant", icon_acc_pearl_pendant),
    ("acc_wind_crest", "风印纹章", "eq_acc_wind_seal_crest", icon_acc_wind_crest),
    ("item_highland_elixir", "云崖苍风圣药", "item_highland_elixir", icon_item_highland_elixir),
]

R35_REF_SPECS: List[Tuple[str, str, str]] = [
    ("acc_windbell", "铜铸祈愿风铃 (R35)", "eq_acc_copper_bell"),
    ("acc_charm", "麦穗平安符 (R35)", "eq_acc_lucky_charm"),
    ("acc_badge", "嘲讽铁狮纹章 (R35)", "eq_acc_taunt_emblem"),
    ("acc_ring", "海蓝宝水手戒 (R35)", "eq_acc_seabreeze_ring"),
    ("acc_compass", "深海星象罗盘 (R35)", "eq_acc_abyssal_compass"),
    ("acc_amulet", "旧红玉护符 (R35)", "eq_acc_legacy_amulet"),
    ("item_elixir", "金蜜圣水 (R35 对比)", "item_honey_elixir"),
]


def render_contact_sheet(rendered: List[Tuple[str, str, str, Image.Image]]) -> None:
    entries: List[Tuple[str, str, str, Image.Image, bool]] = []
    for key, zh, eq_id, icon in rendered:
        entries.append((key, zh, eq_id, icon, True))
    for key, zh, eq_id in R35_REF_SPECS:
        p = R35_ICONS_DIR / f"{key}.png"
        if p.exists():
            entries.append((key, zh, eq_id, Image.open(p).convert("RGBA"), False))

    cols = 8
    rows = math.ceil(len(entries) / cols)
    cell_w, cell_h = 220, 152
    margin_x, margin_y = 28, 92
    board_w = margin_x * 2 + cols * cell_w
    board_h = margin_y + rows * cell_h + 32

    board = Image.new("RGBA", (board_w, board_h), (252, 248, 238, 255))
    d = ImageDraw.Draw(board)

    font_title = ImageFont.truetype(str(FONT_WENKAI), 28)
    font_sub = ImageFont.truetype(str(FONT_WENKAI), 16)
    font_zh = ImageFont.truetype(str(FONT_WENKAI), 16)
    font_key = ImageFont.truetype(str(FONT_NUM), 12)

    used_texts: List[str] = []

    def txt(xy: Tuple[float, float], s: str, font: ImageFont.FreeTypeFont, fill: RGBA, anchor: str) -> None:
        used_texts.append(s)
        d.text(xy, s, font=font, fill=fill, anchor=anchor)

    d.rectangle((0, 0, board_w, 76), fill=(35, 68, 78, 255))
    d.rectangle((0, 72, board_w, 76), fill=(216, 173, 90, 255))
    txt((28, 26), "《晨风镇物语》R43 饰品与圣药独立图标全集（9 枚新增 vs 7 枚 R35 对比 · 64x64 RGBA8）", font_title, (255, 250, 238, 255), "lm")
    txt((28, 55), "左：design_A_light 浅羊皮底色 (#FCF8EE)  |  右：海风青深底 (#1B4A54)  |  14 件饰品 + 云崖苍风圣药 0 图标重复", font_sub, (221, 242, 244, 255), "lm")

    for idx, (key, zh, eq_id, icon, is_new) in enumerate(entries):
        r = idx // cols
        c = idx % cols
        x0 = margin_x + c * cell_w + 5
        y0 = margin_y + r * cell_h + 5
        x1 = x0 + cell_w - 10
        y1 = y0 + cell_h - 10
        mid_x = (x0 + x1) // 2

        border = (216, 173, 90, 255) if is_new else (164, 182, 196, 255)
        d.rounded_rectangle((x0, y0, x1, y1), radius=9, fill=(255, 253, 248, 255), outline=border, width=2)
        d.rectangle((x0 + 8, y0 + 8, mid_x, y0 + 86), fill=(252, 248, 238, 255))
        d.rectangle((mid_x, y0 + 8, x1 - 8, y0 + 86), fill=(27, 74, 84, 255))

        board.alpha_composite(icon, (x0 + 30, y0 + 18))
        board.alpha_composite(icon, (mid_x + 22, y0 + 18))

        tag = "NEW" if is_new else "R35"
        tag_bg = (36, 134, 146, 255) if is_new else (120, 128, 136, 255)
        d.rounded_rectangle((x0 + 8, y0 + 8, x0 + 44, y0 + 23), radius=4, fill=tag_bg)
        txt((x0 + 26, y0 + 15), tag, font_key, (255, 253, 248, 255), "mm")

        txt((mid_x, y0 + 102), zh, font_zh, (58, 43, 31, 255), "mm")
        txt((mid_x, y0 + 121), key, font_key, (107, 83, 61, 255), "mm")
        txt((mid_x, y0 + 135), eq_id, font_key, (132, 114, 96, 255), "mm")

    tt = TTFont(str(FONT_WENKAI))
    cmap = tt.getBestCmap() or {}
    missing = [ch for ch in sorted(set("".join(used_texts))) if ord(ch) >= 128 and ord(ch) not in cmap]
    if missing:
        raise RuntimeError(f"Missing glyphs in {FONT_WENKAI.name}: {missing}")

    DELIV_R43.mkdir(parents=True, exist_ok=True)
    board.convert("RGB").save(CONTACT_SHEET_PATH, format="PNG", optimize=True)


def verify_outputs(expected_keys: List[str]) -> None:
    assert len(expected_keys) == len(set(expected_keys)), "Duplicate icon key!"
    for key in expected_keys:
        p = R43_ICONS_DIR / f"{key}.png"
        if not p.exists():
            raise AssertionError(f"Missing generated icon: {p}")
        im = Image.open(p)
        if im.size != (SIZE, SIZE) or im.mode != "RGBA":
            raise AssertionError(f"Bad spec for {p.name}: size={im.size}, mode={im.mode}")
        arr = np.array(im)
        non_empty = int(np.sum(arr[:, :, 3] > 32))
        if non_empty < 250:
            raise AssertionError(f"Icon {p.name} too sparse: non_empty={non_empty}")
    if not CONTACT_SHEET_PATH.exists():
        raise AssertionError(f"Missing contact sheet: {CONTACT_SHEET_PATH}")


def main() -> int:
    R43_ICONS_DIR.mkdir(parents=True, exist_ok=True)
    rendered: List[Tuple[str, str, str, Image.Image]] = []
    for key, zh, eq_id, fn in ICON_SPECS:
        icon = fn()
        if icon.size != (SIZE, SIZE) or icon.mode != "RGBA":
            raise AssertionError(f"{key} invalid size/mode {icon.size} {icon.mode}")
        out_path = R43_ICONS_DIR / f"{key}.png"
        icon.save(out_path, format="PNG", optimize=True)
        rendered.append((key, zh, eq_id, icon))

    render_contact_sheet(rendered)
    verify_outputs([k for k, _, _, _ in ICON_SPECS])
    print(f"OK: Generated {len(rendered)} R43 64x64 RGBA8 icons in {R43_ICONS_DIR}")
    print(f"OK: Generated contact sheet {CONTACT_SHEET_PATH} ({CONTACT_SHEET_PATH.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
