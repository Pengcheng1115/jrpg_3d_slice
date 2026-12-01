#!/usr/bin/env python3
"""Deterministic 64x64 Illustrated JRPG Icon Pack Generator for Round 35.

Generates 93 studio-grade 64x64 RGBA icons (4x supersampled 256x256 -> LANCZOS)
with crisp metallic/crystal gradients, outer dark marine-ink contour outlines,
warm/cool specular highlights, and zero emojis under:
  godot_project/assets/round35_xc_systems/icons/*.png

Also generates a split light/dark labeled visual QA contact sheet:
  deliverables/round35/qa/r35_icons_contact_sheet.png
"""

from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Callable, Dict, List, Optional, Sequence, Tuple

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

PROJECT_ROOT = Path(__file__).resolve().parents[2]
ICONS_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round35_xc_systems" / "icons"
QA_DIR = PROJECT_ROOT / "deliverables" / "round35" / "qa"
CONTACT_SHEET_PATH = QA_DIR / "r35_icons_contact_sheet.png"
FONTS_DIR = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui"

SIZE = 64
SS = 4
CANVAS = SIZE * SS  # 256x256 supersampled working canvas

RGBA = Tuple[int, int, int, int]

INK_DARK: RGBA = (17, 34, 52, 255)
INK_WARM: RGBA = (36, 24, 18, 255)
WHITE_SPEC: RGBA = (255, 255, 255, 235)
SKY_GLOW: RGBA = (132, 224, 248, 220)
GOLD_BRIGHT: RGBA = (250, 214, 118, 255)
GOLD_MID: RGBA = (218, 158, 52, 255)
GOLD_DEEP: RGBA = (146, 94, 24, 255)
STEEL_BRIGHT: RGBA = (232, 244, 252, 255)
STEEL_MID: RGBA = (158, 184, 206, 255)
STEEL_DARK: RGBA = (82, 108, 134, 255)
BRONZE_BRIGHT: RGBA = (232, 176, 114, 255)
BRONZE_MID: RGBA = (176, 116, 62, 255)
BRONZE_DARK: RGBA = (108, 66, 34, 255)
WOOD_BRIGHT: RGBA = (196, 144, 88, 255)
WOOD_MID: RGBA = (146, 98, 52, 255)
WOOD_DARK: RGBA = (88, 54, 28, 255)
TEAL_BRIGHT: RGBA = (104, 232, 224, 255)
TEAL_MID: RGBA = (36, 176, 182, 255)
TEAL_DARK: RGBA = (20, 108, 124, 255)
AZURE_BRIGHT: RGBA = (114, 206, 250, 255)
AZURE_MID: RGBA = (44, 138, 204, 255)
AZURE_DARK: RGBA = (24, 78, 134, 255)
RUIN_BRONZE: RGBA = (134, 102, 76, 255)
RUIN_BRONZE_HI: RGBA = (192, 156, 116, 255)
RUIN_DARK: RGBA = (62, 48, 42, 255)
RUIN_CYAN: RGBA = (78, 242, 218, 255)
MYTHRIL_BRIGHT: RGBA = (240, 248, 255, 255)
MYTHRIL_MID: RGBA = (170, 204, 238, 255)
MYTHRIL_DARK: RGBA = (98, 138, 186, 255)
LEATHER_BRIGHT: RGBA = (202, 140, 88, 255)
LEATHER_MID: RGBA = (154, 96, 52, 255)
LEATHER_DARK: RGBA = (94, 54, 28, 255)
EMERALD_BRIGHT: RGBA = (118, 236, 168, 255)
EMERALD_MID: RGBA = (42, 174, 112, 255)
EMERALD_DARK: RGBA = (20, 108, 68, 255)
CRIMSON_BRIGHT: RGBA = (255, 134, 116, 255)
CRIMSON_MID: RGBA = (222, 68, 56, 255)
CRIMSON_DARK: RGBA = (136, 32, 32, 255)
AMBER_BRIGHT: RGBA = (255, 204, 104, 255)
AMBER_MID: RGBA = (232, 136, 44, 255)
AMBER_DARK: RGBA = (146, 72, 18, 255)
VIOLET_BRIGHT: RGBA = (212, 162, 255, 255)
VIOLET_MID: RGBA = (144, 86, 216, 255)
VIOLET_DARK: RGBA = (82, 42, 136, 255)
IVORY_BRIGHT: RGBA = (252, 250, 244, 255)
IVORY_MID: RGBA = (228, 224, 214, 255)
IVORY_DARK: RGBA = (176, 172, 164, 255)


def new_canvas() -> Image.Image:
    return Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))


def pt(x: float, y: float) -> Tuple[float, float]:
    """Converts normalized 0..64 coordinate space to 256x256 supersampled canvas."""
    return (x * SS, y * SS)


def pts(coords: Sequence[Tuple[float, float]]) -> List[Tuple[float, float]]:
    return [(x * SS, y * SS) for x, y in coords]


def rect(x0: float, y0: float, x1: float, y1: float) -> Tuple[float, float, float, float]:
    return (x0 * SS, y0 * SS, x1 * SS, y1 * SS)


def rot_pt(x: float, y: float, cx: float, cy: float, deg: float) -> Tuple[float, float]:
    rad = math.radians(deg)
    dx, dy = x - cx, y - cy
    return (cx + dx * math.cos(rad) - dy * math.sin(rad), cy + dx * math.sin(rad) + dy * math.cos(rad))


def rot_poly(coords: Sequence[Tuple[float, float]], cx: float, cy: float, deg: float) -> List[Tuple[float, float]]:
    return [rot_pt(x, y, cx, cy, deg) for x, y in coords]


def sw(w: float) -> int:
    return max(2, int(round(w * SS)))


def draw_sparkle(d: ImageDraw.ImageDraw, cx: float, cy: float, r: float, col: RGBA = WHITE_SPEC) -> None:
    x, y = cx * SS, cy * SS
    R = r * SS
    ri = R * 0.28
    poly = [
        (x, y - R), (x + ri, y - ri), (x + R, y), (x + ri, y + ri),
        (x, y + R), (x - ri, y + ri), (x - R, y), (x - ri, y - ri),
    ]
    d.polygon(poly, fill=col)


def draw_star(d: ImageDraw.ImageDraw, cx: float, cy: float, r_out: float, r_in: float, n: int, col: RGBA, outline: Optional[RGBA] = None, rot_deg: float = -90.0) -> None:
    poly = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        ang = math.radians(rot_deg + i * (180.0 / n))
        poly.append(((cx + math.cos(ang) * r) * SS, (cy + math.sin(ang) * r) * SS))
    d.polygon(poly, fill=col, outline=outline)


def shade_vertical(img: Image.Image, top_mul: float = 1.14, bot_mul: float = 0.80) -> Image.Image:
    arr = np.array(img, dtype=np.float32)
    alpha = arr[:, :, 3]
    ys = np.where(alpha > 20)[0]
    if ys.size == 0:
        return img
    y_min, y_max = float(ys.min()), float(max(ys.min() + 1, ys.max()))
    grad = np.linspace(0.0, 1.0, CANVAS, dtype=np.float32)[:, None]
    y_grid = np.broadcast_to(np.arange(CANVAS, dtype=np.float32)[:, None], (CANVAS, CANVAS))
    t = np.clip((y_grid - y_min) / (y_max - y_min), 0.0, 1.0)
    mul = top_mul + (bot_mul - top_mul) * t
    arr[:, :, 0] = np.clip(arr[:, :, 0] * mul, 0, 255)
    arr[:, :, 1] = np.clip(arr[:, :, 1] * mul, 0, 255)
    arr[:, :, 2] = np.clip(arr[:, :, 2] * mul, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def add_contour_and_shadow(img: Image.Image, outline_col: RGBA = INK_DARK, outline_px: int = 5, shadow_alpha: int = 75) -> Image.Image:
    """Adds a crisp dark outer contour + subtle ambient shadow so icons read on both pearl-white and azure HUD."""
    arr = np.array(img, dtype=np.uint8)
    alpha_img = Image.fromarray(arr[:, :, 3], mode="L")

    # Outer dark ink outline by max-filter dilation
    k = outline_px * 2 + 1
    dilated = alpha_img.filter(ImageFilter.MaxFilter(k))
    outline_layer = Image.new("RGBA", (CANVAS, CANVAS), (outline_col[0], outline_col[1], outline_col[2], 0))
    out_arr = np.array(outline_layer, dtype=np.uint8)
    out_arr[:, :, 3] = np.clip(np.array(dilated, dtype=np.int16) * outline_col[3] // 255, 0, 255).astype(np.uint8)
    outline_layer = Image.fromarray(out_arr, mode="RGBA")

    # Subtle bottom-offset drop shadow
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


def finalize_icon(img: Image.Image, apply_shade: bool = True, outline_px: int = 4) -> Image.Image:
    if apply_shade:
        img = shade_vertical(img, 1.10, 0.86)
    img = add_contour_and_shadow(img, INK_DARK, outline_px=outline_px, shadow_alpha=68)
    return img.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


# ===========================================================================
# WEAPONS (13)
# ===========================================================================

def _draw_sword_base(
    blade_hi: RGBA,
    blade_lo: RGBA,
    fuller_col: RGBA,
    guard_col: RGBA,
    guard_hi: RGBA,
    grip_col: RGBA,
    pommel_col: RGBA,
    style: str = "standard",
) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)

    if style == "mythril":
        # Slender ornate rapier / estoc
        upper_blade = [(19, 41), (53, 8), (55, 9), (21, 43)]
        lower_blade = [(21, 43), (55, 9), (56, 11), (23, 45)]
        d.polygon(pts(upper_blade), fill=blade_hi)
        d.polygon(pts(lower_blade), fill=blade_lo)
        d.line(pts([(22, 42), (53.5, 9.5)]), fill=WHITE_SPEC, width=sw(0.9))
        # Swept silver-gold basket guard
        d.arc(rect(10, 32, 28, 50), start=140, end=330, fill=guard_hi, width=sw(2.6))
        d.line(pts([(13, 35), (27, 49)]), fill=guard_col, width=sw(3.2))
        d.line(pts([(14, 36), (26, 48)]), fill=guard_hi, width=sw(1.3))
        d.line(pts([(19, 43), (10, 52)]), fill=grip_col, width=sw(3.2))
        d.ellipse(rect(7.5, 50.5, 13.5, 56.5), fill=pommel_col, outline=INK_DARK, width=sw(1.0))
        d.ellipse(rect(18, 39, 23, 44), fill=TEAL_BRIGHT, outline=INK_DARK, width=sw(0.9))
        draw_sparkle(d, 48, 14, 4.2, WHITE_SPEC)
    elif style == "ruin":
        # Massive notched greatsword with glowing rune groove
        upper = [(18, 38), (47, 9), (56, 8), (54, 15), (23, 43)]
        lower = [(23, 43), (54, 15), (55, 17), (25, 45)]
        d.polygon(pts(upper), fill=blade_hi)
        d.polygon(pts(lower), fill=blade_lo)
        #Glowing rune line
        d.line(pts([(24, 40), (49, 15)]), fill=RUIN_CYAN, width=sw(2.2))
        for t in (0.28, 0.52, 0.76):
            rx = 24 + (49 - 24) * t
            ry = 40 + (15 - 40) * t
            d.ellipse(rect(rx - 1.5, ry - 1.5, rx + 1.5, ry + 1.5), fill=WHITE_SPEC)
        # Horned heavy bronze crossguard
        d.polygon(pts([(11, 32), (16, 35), (27, 46), (31, 51), (24, 49), (14, 39)]), fill=guard_col, outline=INK_DARK)
        d.line(pts([(14, 35), (28, 49)]), fill=guard_hi, width=sw(1.6))
        d.line(pts([(20, 42), (10, 52)]), fill=grip_col, width=sw(4.2))
        d.polygon(pts([(7, 50), (13, 50), (12, 57), (6, 56)]), fill=pommel_col, outline=INK_DARK)
        draw_sparkle(d, 51, 11, 3.6, RUIN_CYAN)
    else:
        # Classic broadsword or winged windsteel
        upper = [(18, 40), (50, 8), (56, 8), (22, 42)]
        lower = [(22, 42), (56, 8), (56, 14), (24, 46)]
        d.polygon(pts(upper), fill=blade_hi)
        d.polygon(pts(lower), fill=blade_lo)
        d.line(pts([(22, 42), (50, 14)]), fill=fuller_col, width=sw(1.8))
        d.line(pts([(21, 39), (53, 9)]), fill=WHITE_SPEC, width=sw(1.0))

        if style == "windsteel":
            # Swept wing crossguard & wind swirl
            d.polygon(pts([(11, 32), (18, 37), (26, 45), (32, 51), (24, 48), (15, 39)]), fill=guard_col)
            d.line(pts([(13, 34), (29, 49)]), fill=guard_hi, width=sw(1.5))
            d.arc(rect(24, 14, 48, 38), start=220, end=330, fill=TEAL_BRIGHT, width=sw(2.0))
        else:
            d.polygon(pts([(13, 34), (16, 32), (30, 46), (27, 49)]), fill=guard_col, outline=INK_DARK)
            d.line(pts([(15, 34), (28, 47)]), fill=guard_hi, width=sw(1.4))
        # Grip + Pommel
        d.line(pts([(20, 44), (11, 53)]), fill=grip_col, width=sw(3.8))
        d.line(pts([(17, 45), (19, 47)]), fill=guard_hi, width=sw(1.2))
        d.line(pts([(13, 49), (15, 51)]), fill=guard_hi, width=sw(1.2))
        d.ellipse(rect(7.5, 50.5, 13.5, 56.5), fill=pommel_col, outline=INK_DARK, width=sw(1.0))
        d.ellipse(rect(18.8, 40.8, 22.8, 44.8), fill=guard_hi)
    return finalize_icon(im)


def icon_sword_bronze() -> Image.Image:
    return _draw_sword_base(BRONZE_BRIGHT, BRONZE_MID, BRONZE_DARK, GOLD_MID, GOLD_BRIGHT, LEATHER_DARK, GOLD_MID, "standard")


def icon_sword_windsteel() -> Image.Image:
    return _draw_sword_base(STEEL_BRIGHT, TEAL_MID, TEAL_DARK, GOLD_MID, GOLD_BRIGHT, AZURE_DARK, TEAL_BRIGHT, "windsteel")


def icon_sword_mythril() -> Image.Image:
    return _draw_sword_base(MYTHRIL_BRIGHT, MYTHRIL_MID, STEEL_DARK, GOLD_MID, GOLD_BRIGHT, AZURE_MID, MYTHRIL_BRIGHT, "mythril")


def icon_sword_ruin() -> Image.Image:
    return _draw_sword_base(RUIN_BRONZE_HI, RUIN_BRONZE, RUIN_DARK, GOLD_DEEP, BRONZE_BRIGHT, RUIN_DARK, RUIN_CYAN, "ruin")


def _draw_hammer(head_hi: RGBA, head_lo: RGBA, band_col: RGBA, shaft_col: RGBA, mode: str) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Shaft diagonal
    d.line(pts([(12, 52), (46, 18)]), fill=shaft_col, width=sw(4.6))
    d.line(pts([(13, 51), (45, 19)]), fill=WOOD_BRIGHT, width=sw(1.6))
    d.ellipse(rect(8.5, 49.5, 15.5, 56.5), fill=band_col, outline=INK_DARK, width=sw(1.1))

    if mode == "windbell":
        # Golden flared windbell warhammer head
        head_poly = rot_poly([(31, 10), (49, 10), (54, 24), (26, 24)], 40, 20, 45)
        d.polygon(pts(head_poly), fill=head_hi, outline=INK_DARK)
        mid_band = rot_poly([(32, 16), (48, 16), (50, 20), (30, 20)], 40, 20, 45)
        d.polygon(pts(mid_band), fill=band_col)
        # Azure chime ribbon tail
        d.polygon(pts([(47, 25), (54, 27), (57, 36), (51, 34)]), fill=TEAL_BRIGHT)
        draw_sparkle(d, 44, 15, 3.6, WHITE_SPEC)
    elif mode == "watch":
        # Heavy spiked knight/paladin warhammer
        block = rot_poly([(28, 10), (52, 10), (52, 26), (28, 26)], 40, 18, 45)
        d.polygon(pts(block), fill=head_lo, outline=INK_DARK)
        top_bevel = rot_poly([(29, 10), (51, 10), (48, 17), (32, 17)], 40, 18, 45)
        d.polygon(pts(top_bevel), fill=head_hi)
        # Spike finial
        spike = rot_poly([(38, 3), (42, 3), (44, 10), (36, 10)], 40, 18, 45)
        d.polygon(pts(spike), fill=GOLD_BRIGHT, outline=INK_DARK)
        # Glowing cyan core band
        band = rot_poly([(36, 12), (44, 12), (44, 24), (36, 24)], 40, 18, 45)
        d.polygon(pts(band), fill=band_col)
    else:
        # Classic oak & iron warhammer
        block = rot_poly([(27, 11), (51, 11), (51, 25), (27, 25)], 39, 18, 45)
        d.polygon(pts(block), fill=head_lo, outline=INK_DARK)
        face = rot_poly([(27, 11), (51, 11), (51, 17), (27, 17)], 39, 18, 45)
        d.polygon(pts(face), fill=head_hi)
        collar = rot_poly([(36, 11), (42, 11), (42, 25), (36, 25)], 39, 18, 45)
        d.polygon(pts(collar), fill=band_col)
    return finalize_icon(im)


def icon_hammer_iron() -> Image.Image:
    return _draw_hammer(STEEL_BRIGHT, STEEL_DARK, BRONZE_MID, WOOD_MID, "iron")


def icon_hammer_watch() -> Image.Image:
    return _draw_hammer(RUIN_BRONZE_HI, RUIN_DARK, RUIN_CYAN, WOOD_DARK, "watch")


def icon_hammer_windbell() -> Image.Image:
    return _draw_hammer(GOLD_BRIGHT, GOLD_MID, TEAL_BRIGHT, AZURE_DARK, "windbell")


def _draw_staff(shaft_col: RGBA, crown_col: RGBA, orb_hi: RGBA, orb_lo: RGBA, mode: str) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    d.line(pts([(11, 54), (42, 22)]), fill=shaft_col, width=sw(3.6))
    d.line(pts([(12, 53), (41, 23)]), fill=GOLD_BRIGHT if mode != "oak" else WOOD_BRIGHT, width=sw(1.1))

    if mode == "oak":
        # Curved wooden cradle + sky crystal orb
        d.arc(rect(34, 8, 54, 28), start=190, end=70, fill=WOOD_MID, width=sw(3.4))
        d.ellipse(rect(38, 12, 50, 24), fill=orb_lo, outline=INK_DARK, width=sw(1.1))
        d.ellipse(rect(40, 14, 46, 20), fill=orb_hi)
        draw_sparkle(d, 43, 16, 3.0, WHITE_SPEC)
    elif mode == "starlight":
        # Crescent moon cradle + radiant golden star
        d.arc(rect(33, 6, 55, 28), start=140, end=45, fill=crown_col, width=sw(3.6))
        draw_star(d, 46, 15, 7.2, 3.0, 4, orb_hi, outline=INK_DARK, rot_deg=0)
        draw_sparkle(d, 46, 15, 4.5, WHITE_SPEC)
    else:
        # Archon scepter with double wings & halo
        d.polygon(pts([(36, 24), (27, 13), (38, 17)]), fill=crown_col, outline=INK_DARK)
        d.polygon(pts([(41, 29), (53, 37), (47, 25)]), fill=crown_col, outline=INK_DARK)
        d.ellipse(rect(34, 6, 56, 28), outline=GOLD_BRIGHT, width=sw(2.2))
        d.ellipse(rect(39, 11, 51, 23), fill=orb_lo, outline=INK_DARK, width=sw(1.1))
        d.ellipse(rect(41, 13, 47, 19), fill=orb_hi)
        draw_sparkle(d, 45, 15, 4.5, WHITE_SPEC)
    return finalize_icon(im)


def icon_staff_oak() -> Image.Image:
    return _draw_staff(WOOD_MID, GOLD_MID, AZURE_BRIGHT, AZURE_MID, "oak")


def icon_staff_starlight() -> Image.Image:
    return _draw_staff(MYTHRIL_DARK, GOLD_BRIGHT, AMBER_BRIGHT, GOLD_MID, "starlight")


def icon_staff_archon() -> Image.Image:
    return _draw_staff(MYTHRIL_MID, GOLD_BRIGHT, TEAL_BRIGHT, AZURE_MID, "archon")


def _draw_bow(limb_col: RGBA, grip_col: RGBA, arrow_col: RGBA, recurve: bool) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    if recurve:
        # Twin-arc azure & gold recurve bow with exact string-to-tip contact
        d.arc(rect(10, 8, 50, 56), start=276, end=84, fill=limb_col, width=sw(4.2))
        d.arc(rect(13, 11, 47, 53), start=280, end=80, fill=GOLD_BRIGHT, width=sw(1.6))
        str_x = 32.0
    else:
        d.arc(rect(12, 9, 48, 55), start=278, end=82, fill=limb_col, width=sw(4.2))
        d.arc(rect(15, 12, 45, 52), start=282, end=78, fill=WOOD_BRIGHT, width=sw(1.4))
        str_x = 32.5
    # Bowstring cleanly anchored to upper and lower limb nocks
    d.line(pts([(str_x, 9.8), (str_x, 54.2)]), fill=IVORY_BRIGHT, width=sw(1.5))
    d.ellipse(rect(str_x - 2.0, 8.0, str_x + 2.0, 12.0), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(0.8))
    d.ellipse(rect(str_x - 2.0, 52.0, str_x + 2.0, 56.0), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(0.8))
    # Grip on front curve
    d.rounded_rectangle(rect(44.5, 27.5, 50.5, 36.5), radius=sw(1.8), fill=grip_col, outline=INK_DARK, width=sw(1.0))
    # Knocked arrow
    d.line(pts([(15, 32), (55, 32)]), fill=WOOD_BRIGHT, width=sw(2.2))
    d.polygon(pts([(57, 32), (49, 27.5), (49, 36.5)]), fill=arrow_col, outline=INK_DARK)
    d.polygon(pts([(13, 32), (18, 28), (23, 28), (19, 32), (23, 36), (18, 36)]), fill=TEAL_BRIGHT if recurve else CRIMSON_BRIGHT, outline=INK_DARK)
    if recurve:
        draw_sparkle(d, 52, 24, 3.2, TEAL_BRIGHT)
    return finalize_icon(im)


def icon_bow_ranger() -> Image.Image:
    return _draw_bow(WOOD_MID, LEATHER_DARK, STEEL_BRIGHT, False)


def icon_bow_gale() -> Image.Image:
    return _draw_bow(AZURE_MID, GOLD_MID, TEAL_BRIGHT, True)


def icon_dagger_wind() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Curved wind-compass blade
    blade = [(23, 37), (49, 11), (54, 10), (48, 21), (28, 41)]
    d.polygon(pts(blade), fill=STEEL_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(25, 39), (51, 13), (48, 21), (28, 41)]), fill=TEAL_MID)
    d.line(pts([(25, 38), (50, 12)]), fill=WHITE_SPEC, width=sw(1.1))
    # Brass compass rose guard
    d.ellipse(rect(18, 33, 30, 45), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.2))
    d.ellipse(rect(20.5, 35.5, 27.5, 42.5), fill=AZURE_MID)
    draw_star(d, 24, 39, 3.6, 1.3, 4, GOLD_BRIGHT, rot_deg=0)
    d.line(pts([(20, 43), (11, 52)]), fill=LEATHER_MID, width=sw(3.4))
    d.ellipse(rect(8.5, 50, 13.5, 55), fill=GOLD_MID, outline=INK_DARK, width=sw(0.9))
    return finalize_icon(im)


# ===========================================================================
# OFFHANDS (7)
# ===========================================================================

def icon_shield_buckler() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    d.ellipse(rect(9, 9, 55, 55), fill=RUIN_BRONZE, outline=INK_DARK, width=sw(1.6))
    d.ellipse(rect(13, 13, 51, 51), fill=RUIN_DARK, outline=GOLD_MID, width=sw(2.0))
    d.ellipse(rect(17, 17, 47, 47), outline=RUIN_CYAN, width=sw(1.8))
    d.ellipse(rect(24, 24, 40, 40), fill=RUIN_BRONZE_HI, outline=INK_DARK, width=sw(1.4))
    d.ellipse(rect(28, 28, 36, 36), fill=RUIN_CYAN)
    # Rivets
    for a in range(0, 360, 45):
        rx = 32 + math.cos(math.radians(a)) * 17.5
        ry = 32 + math.sin(math.radians(a)) * 17.5
        d.ellipse(rect(rx - 1.3, ry - 1.3, rx + 1.3, ry + 1.3), fill=GOLD_BRIGHT)
    return finalize_icon(im)


def icon_shield_kite() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    outer = [(32, 8), (52, 15), (49, 37), (32, 56), (15, 37), (12, 15)]
    inner = [(32, 12), (48, 18), (45.5, 36), (32, 51), (18.5, 36), (16, 18)]
    d.polygon(pts(outer), fill=STEEL_MID, outline=INK_DARK)
    d.polygon(pts(inner), fill=WOOD_MID, outline=INK_DARK)
    # Wood plank lines & iron cross band
    d.line(pts([(32, 12), (32, 51)]), fill=STEEL_BRIGHT, width=sw(3.2))
    d.line(pts([(16.5, 25), (47.5, 25)]), fill=STEEL_MID, width=sw(2.6))
    d.ellipse(rect(27.5, 20.5, 36.5, 29.5), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.1))
    return finalize_icon(im)


def icon_shield_windbell() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    outer = [(32, 7), (53, 13), (51, 36), (32, 57), (13, 36), (11, 13)]
    inner = [(32, 11), (49, 16), (47, 34), (32, 52), (17, 34), (15, 16)]
    d.polygon(pts(outer), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.polygon(pts(inner), fill=AZURE_MID, outline=INK_DARK)
    # Left highlight half
    half_hi = [(32, 11), (49, 16), (47, 34), (32, 52)]
    d.polygon(pts(half_hi), fill=AZURE_DARK)
    # Center windbell emblem
    d.polygon(pts([(27, 22), (37, 22), (40, 34), (24, 34)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.ellipse(rect(29, 18, 35, 23), outline=GOLD_BRIGHT, width=sw(1.6))
    d.ellipse(rect(29.5, 34, 34.5, 38), fill=TEAL_BRIGHT)
    draw_sparkle(d, 22, 20, 3.0, WHITE_SPEC)
    return finalize_icon(im)


def _draw_grimoire(cover_hi: RGBA, cover_lo: RGBA, clasp_col: RGBA, symbol: str) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Book pages edge
    d.rounded_rectangle(rect(14, 11, 52, 54), radius=sw(4), fill=IVORY_BRIGHT, outline=INK_DARK, width=sw(1.3))
    # Front cover
    d.rounded_rectangle(rect(12, 9, 48, 51), radius=sw(4), fill=cover_hi, outline=INK_DARK, width=sw(1.5))
    # Spine
    d.rectangle(rect(12, 9, 19, 51), fill=cover_lo, outline=INK_DARK, width=sw(1.2))
    # Brass corner guards & clasp
    d.polygon(pts([(40, 9), (48, 9), (48, 17)]), fill=clasp_col)
    d.polygon(pts([(40, 51), (48, 51), (48, 43)]), fill=clasp_col)
    d.rectangle(rect(46, 27, 52, 33), fill=clasp_col, outline=INK_DARK, width=sw(1.0))
    if symbol == "star":
        d.ellipse(rect(25, 20, 41, 36), outline=clasp_col, width=sw(1.6))
        draw_star(d, 33, 28, 7.0, 2.8, 4, TEAL_BRIGHT, outline=INK_DARK)
    else:
        d.line(pts([(33, 20), (33, 38)]), fill=clasp_col, width=sw(2.4))
        d.line(pts([(26, 27), (40, 27)]), fill=clasp_col, width=sw(2.4))
        d.ellipse(rect(29.5, 23.5, 36.5, 30.5), fill=AZURE_BRIGHT, outline=INK_DARK, width=sw(1.0))
    # Ribbon bookmark
    d.polygon(pts([(25, 51), (30, 51), (30, 58), (27.5, 55.5), (25, 58)]), fill=CRIMSON_MID)
    return finalize_icon(im)


def icon_grimoire_light() -> Image.Image:
    return _draw_grimoire(IVORY_MID, AZURE_MID, GOLD_BRIGHT, "cross")


def icon_grimoire_star() -> Image.Image:
    return _draw_grimoire(AZURE_MID, AZURE_DARK, GOLD_BRIGHT, "star")


def icon_quiver_wind() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # 3 arrows protruding top-right
    for ox, oy, fletch in ((-4, -3, TEAL_BRIGHT), (0, 0, GOLD_BRIGHT), (4, 3, EMERALD_BRIGHT)):
        d.line(pts([(33 + ox, 26 + oy), (47 + ox, 11 + oy)]), fill=WOOD_BRIGHT, width=sw(2.2))
        d.polygon(pts([(46 + ox, 12 + oy), (43 + ox, 8 + oy), (49 + ox, 9 + oy), (50 + ox, 15 + oy)]), fill=fletch, outline=INK_DARK)
    # Leather quiver body
    body = [(25, 22), (40, 29), (26, 54), (13, 47)]
    d.polygon(pts(body), fill=LEATHER_MID, outline=INK_DARK)
    d.polygon(pts([(25, 22), (33, 25.5), (20, 50.5), (13, 47)]), fill=LEATHER_BRIGHT)
    # Rim & strap + little windbell
    d.polygon(pts([(24, 21), (41, 28), (38, 33), (21, 26)]), fill=TEAL_MID, outline=INK_DARK)
    d.ellipse(rect(26, 36, 33, 43), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
    return finalize_icon(im)


def icon_offdagger_swift() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Sleek parrying main-gauche
    d.polygon(pts([(24, 38), (50, 12), (53, 14), (27, 41)]), fill=STEEL_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(27, 41), (53, 14), (50, 19), (29, 42)]), fill=STEEL_MID)
    # S-curved parry guard
    d.arc(rect(16, 31, 32, 47), start=150, end=330, fill=GOLD_BRIGHT, width=sw(2.8))
    d.line(pts([(18, 35), (30, 47)]), fill=GOLD_MID, width=sw(2.8))
    d.line(pts([(22, 41), (12, 51)]), fill=LEATHER_MID, width=sw(3.2))
    d.ellipse(rect(9, 49, 14, 54), fill=STEEL_BRIGHT, outline=INK_DARK, width=sw(1.0))
    return finalize_icon(im)


# ===========================================================================
# HEAD (6)
# ===========================================================================

def icon_helm_iron() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    d.pieslice(rect(12, 11, 52, 48), start=180, end=360, fill=STEEL_MID, outline=INK_DARK, width=sw(1.4))
    d.pieslice(rect(14, 13, 42, 42), start=180, end=275, fill=STEEL_BRIGHT)
    # Cheek guards & nasal bar
    d.polygon(pts([(12, 29), (25, 29), (23, 51), (13, 48)]), fill=STEEL_MID, outline=INK_DARK)
    d.polygon(pts([(39, 29), (52, 29), (51, 48), (41, 51)]), fill=STEEL_DARK, outline=INK_DARK)
    d.rectangle(rect(29.5, 24, 34.5, 42), fill=STEEL_BRIGHT, outline=INK_DARK, width=sw(1.1))
    d.rectangle(rect(12, 25, 52, 30), fill=BRONZE_MID, outline=INK_DARK, width=sw(1.1))
    return finalize_icon(im)


def icon_helm_knight() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Flowing sky-azure plume
    d.polygon(pts([(30, 12), (21, 5), (10, 11), (15, 19), (28, 17)]), fill=AZURE_BRIGHT, outline=INK_DARK)
    # Dome + sculpted angular knight visor
    d.pieslice(rect(13, 12, 51, 46), start=180, end=360, fill=STEEL_BRIGHT, outline=INK_DARK, width=sw(1.4))
    d.polygon(pts([(14, 27), (32, 24), (50, 27), (47, 48), (32, 56), (17, 48)]), fill=STEEL_MID, outline=INK_DARK)
    d.polygon(pts([(14, 27), (32, 24), (32, 56), (17, 48)]), fill=STEEL_BRIGHT)
    # Visor eye slit & gold crest + breather slits
    d.polygon(pts([(17, 30), (32, 32), (47, 30), (44, 35), (32, 36), (20, 35)]), fill=INK_DARK)
    d.line(pts([(32, 10), (32, 55)]), fill=GOLD_BRIGHT, width=sw(2.2))
    for vx in (23, 27, 37, 41):
        d.line(pts([(vx, 41), (vx, 46)]), fill=INK_DARK, width=sw(1.5))
    return finalize_icon(im)


def icon_helm_ruin() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Swept horns
    d.polygon(pts([(17, 23), (8, 11), (13, 9), (21, 19)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(47, 23), (56, 11), (51, 9), (43, 19)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    # Ancient bronze helm
    d.polygon(pts([(15, 22), (32, 12), (49, 22), (48, 50), (32, 56), (16, 50)]), fill=RUIN_BRONZE, outline=INK_DARK)
    d.polygon(pts([(18, 23), (32, 14), (32, 52), (18, 48)]), fill=RUIN_BRONZE_HI)
    # Glowing cyan T-visor
    d.polygon(pts([(20, 29), (44, 29), (42, 34), (34, 34), (34, 47), (30, 47), (30, 34), (22, 34)]), fill=INK_DARK)
    d.line(pts([(22, 31.5), (42, 31.5)]), fill=RUIN_CYAN, width=sw(2.0))
    d.line(pts([(32, 31.5), (32, 45)]), fill=RUIN_CYAN, width=sw(1.8))
    return finalize_icon(im)


def icon_hood_ranger() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Pointed draped traveler hood + shoulder cowl folds
    outer = [(36, 9), (49, 17), (53, 47), (32, 55), (11, 47), (15, 20)]
    d.polygon(pts(outer), fill=TEAL_MID, outline=INK_DARK)
    d.polygon(pts([(15, 20), (36, 9), (32, 23), (18, 46), (11, 47)]), fill=TEAL_BRIGHT)
    # Pointed arch shadow inside hood + folded collar drape
    arch = [(21, 44), (21, 25), (32, 18), (43, 25), (43, 44), (32, 47)]
    d.polygon(pts(arch), fill=(26, 48, 66, 255), outline=INK_DARK)
    # Warm linen/leather traveler headband wrapped across brow
    d.polygon(pts([(19, 24), (32, 20), (45, 24), (44, 30), (32, 27), (20, 30)]), fill=IVORY_BRIGHT, outline=INK_DARK)
    d.line(pts([(20, 27), (44, 27)]), fill=LEATHER_BRIGHT, width=sw(1.2))
    # Shoulder cowl lapel + gold brooch
    d.polygon(pts([(13, 44), (32, 49), (51, 44), (48, 53), (32, 56), (16, 53)]), fill=LEATHER_MID, outline=INK_DARK)
    d.ellipse(rect(29, 46, 35, 52), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
    return finalize_icon(im)


def icon_circlet_star() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Slender winged silver-gold crown
    d.arc(rect(10, 20, 54, 48), start=185, end=355, fill=MYTHRIL_MID, width=sw(4.2))
    d.polygon(pts([(12, 33), (9, 20), (21, 26), (32, 13), (43, 26), (55, 20), (52, 33), (32, 29)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    # Center star sapphire
    d.polygon(pts([(32, 18), (37, 24), (32, 31), (27, 24)]), fill=AZURE_BRIGHT, outline=INK_DARK)
    draw_sparkle(d, 32, 22, 3.6, WHITE_SPEC)
    return finalize_icon(im)


def icon_hat_harbor() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # White sea-gull feather
    d.polygon(pts([(41, 23), (54, 9), (56, 14), (45, 27)]), fill=IVORY_BRIGHT, outline=INK_DARK)
    # Tricorn brim & crown
    d.ellipse(rect(19, 16, 45, 36), fill=AZURE_DARK, outline=INK_DARK, width=sw(1.3))
    brim = [(8, 36), (22, 21), (42, 21), (56, 36), (44, 47), (20, 47)]
    d.polygon(pts(brim), fill=LEATHER_MID, outline=INK_DARK)
    d.polygon(pts([(11, 36), (23, 24), (41, 24), (53, 36), (43, 44), (21, 44)]), outline=GOLD_BRIGHT, width=sw(2.0))
    d.ellipse(rect(28, 25, 36, 33), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
    return finalize_icon(im)


# ===========================================================================
# BODY (8)
# ===========================================================================

def _draw_torso_garment(
    body_hi: RGBA,
    body_lo: RGBA,
    trim_col: RGBA,
    belt_col: RGBA,
    mode: str,
) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    if mode in ("robe", "archon"):
        # Full flowing robe silhouette
        pts_robe = [(19, 11), (26, 9), (32, 14), (38, 9), (45, 11), (54, 24), (47, 29), (44, 24), (49, 53), (15, 53), (20, 24), (17, 29), (10, 24)]
        d.polygon(pts(pts_robe), fill=body_hi, outline=INK_DARK)
        d.polygon(pts([(32, 14), (38, 9), (45, 11), (49, 53), (32, 53)]), fill=body_lo)
        # Stole / central vestment sash
        d.polygon(pts([(27, 13), (37, 13), (39, 53), (25, 53)]), fill=trim_col, outline=INK_DARK)
        d.line(pts([(17, 49), (47, 49)]), fill=belt_col, width=sw(2.2))
        d.ellipse(rect(28.5, 22, 35.5, 29), fill=belt_col, outline=INK_DARK, width=sw(1.0))
        if mode == "archon":
            draw_sparkle(d, 32, 25.5, 3.2, WHITE_SPEC)
    elif mode == "coat":
        # Harbor double-breasted longcoat
        pts_coat = [(18, 10), (26, 9), (32, 15), (38, 9), (46, 10), (54, 26), (48, 30), (45, 25), (47, 54), (17, 54), (19, 25), (16, 30), (10, 26)]
        d.polygon(pts(pts_coat), fill=body_hi, outline=INK_DARK)
        # Wide lapels
        d.polygon(pts([(23, 11), (32, 26), (22, 23)]), fill=trim_col, outline=INK_DARK)
        d.polygon(pts([(41, 11), (32, 26), (42, 23)]), fill=trim_col, outline=INK_DARK)
        # Brass buttons + belt
        for by in (30, 38, 46):
            d.ellipse(rect(26, by, 29.5, by + 3.5), fill=belt_col)
            d.ellipse(rect(34.5, by, 38, by + 3.5), fill=belt_col)
        d.rectangle(rect(19, 34, 45, 38), fill=LEATHER_DARK, outline=INK_DARK, width=sw(1.0))
        d.rectangle(rect(29, 33.5, 35, 38.5), fill=belt_col, outline=INK_DARK, width=sw(0.9))
    else:
        # Tunic / Plate / Hauberk / Ruin Cuirass
        chest = [(16, 12), (25, 10), (32, 16), (39, 10), (48, 12), (54, 22), (46, 28), (44, 49), (32, 53), (20, 49), (18, 28), (10, 22)]
        d.polygon(pts(chest), fill=body_hi, outline=INK_DARK)
        d.polygon(pts([(32, 16), (39, 10), (48, 12), (44, 49), (32, 53)]), fill=body_lo)
        # Pauldrons
        if mode in ("plate", "windwatch", "ruin"):
            d.ellipse(rect(8, 11, 23, 25), fill=trim_col, outline=INK_DARK, width=sw(1.2))
            d.ellipse(rect(41, 11, 56, 25), fill=trim_col, outline=INK_DARK, width=sw(1.2))
        if mode == "tunic":
            # Diagonal leather bandolier
            d.line(pts([(20, 14), (43, 44)]), fill=LEATHER_MID, width=sw(3.6))
        if mode == "ruin":
            d.line(pts([(32, 18), (32, 48)]), fill=RUIN_CYAN, width=sw(2.2))
            d.line(pts([(23, 28), (41, 28)]), fill=RUIN_CYAN, width=sw(1.8))
        elif mode == "windwatch":
            d.polygon(pts([(26, 22), (38, 22), (32, 33)]), fill=TEAL_BRIGHT, outline=INK_DARK)
        # Waist belt
        d.rectangle(rect(20, 39, 44, 44), fill=belt_col, outline=INK_DARK, width=sw(1.1))
        d.rectangle(rect(29, 38, 35, 45), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
    return finalize_icon(im)


def icon_armor_tunic() -> Image.Image:
    return _draw_torso_garment(TEAL_MID, TEAL_DARK, GOLD_BRIGHT, LEATHER_MID, "tunic")


def icon_armor_leather() -> Image.Image:
    return _draw_torso_garment(LEATHER_BRIGHT, LEATHER_MID, BRONZE_BRIGHT, LEATHER_DARK, "tunic")


def icon_armor_plate() -> Image.Image:
    return _draw_torso_garment(STEEL_MID, STEEL_DARK, GOLD_BRIGHT, LEATHER_DARK, "plate")


def icon_armor_windwatch() -> Image.Image:
    return _draw_torso_garment(AZURE_MID, AZURE_DARK, STEEL_BRIGHT, GOLD_MID, "windwatch")


def icon_robe_cloth() -> Image.Image:
    return _draw_torso_garment(IVORY_BRIGHT, IVORY_MID, AZURE_MID, GOLD_BRIGHT, "robe")


def icon_robe_archon() -> Image.Image:
    return _draw_torso_garment(AZURE_MID, AZURE_DARK, IVORY_BRIGHT, GOLD_BRIGHT, "archon")


def icon_coat_harbor() -> Image.Image:
    return _draw_torso_garment(AZURE_MID, AZURE_DARK, LEATHER_BRIGHT, GOLD_BRIGHT, "coat")


def icon_armor_ruin() -> Image.Image:
    return _draw_torso_garment(RUIN_BRONZE_HI, RUIN_BRONZE, RUIN_DARK, GOLD_DEEP, "ruin")


# ===========================================================================
# HANDS (5)
# ===========================================================================

def _draw_handwear(main_hi: RGBA, main_lo: RGBA, cuff_col: RGBA, mode: str) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Palm + cuff
    d.rounded_rectangle(rect(18, 24, 45, 48), radius=sw(5), fill=main_hi, outline=INK_DARK, width=sw(1.4))
    # Fingers
    for fx, fy0, fy1 in ((18, 12, 28), (24.5, 9, 28), (31, 10, 28), (37.5, 13, 28)):
        d.rounded_rectangle(rect(fx, fy0, fx + 5.8, fy1), radius=sw(2.5), fill=main_hi, outline=INK_DARK, width=sw(1.2))
    # Thumb
    d.rounded_rectangle(rect(11, 28, 21, 39), radius=sw(3), fill=main_lo, outline=INK_DARK, width=sw(1.2))
    # Cuff & knuckle plate
    d.rounded_rectangle(rect(17, 42, 46, 54), radius=sw(3), fill=cuff_col, outline=INK_DARK, width=sw(1.4))
    d.rectangle(rect(19, 27, 44, 33), fill=main_lo, outline=INK_DARK, width=sw(1.0))
    if mode == "ruin":
        d.line(pts([(23, 30), (40, 30)]), fill=RUIN_CYAN, width=sw(2.0))
    elif mode == "wind":
        d.ellipse(rect(28, 45, 35, 51), fill=TEAL_BRIGHT, outline=INK_DARK, width=sw(0.9))
    elif mode == "silk":
        d.line(pts([(20, 44), (43, 44)]), fill=GOLD_BRIGHT, width=sw(1.6))
    return finalize_icon(im)


def icon_gloves_leather() -> Image.Image:
    return _draw_handwear(LEATHER_BRIGHT, LEATHER_MID, LEATHER_DARK, "leather")


def icon_gauntlet_steel() -> Image.Image:
    return _draw_handwear(STEEL_BRIGHT, STEEL_MID, GOLD_MID, "steel")


def icon_bracer_wind() -> Image.Image:
    return _draw_handwear(MYTHRIL_BRIGHT, AZURE_MID, TEAL_MID, "wind")


def icon_gloves_silk() -> Image.Image:
    return _draw_handwear(IVORY_BRIGHT, IVORY_MID, TEAL_MID, "silk")


def icon_gauntlet_ruin() -> Image.Image:
    return _draw_handwear(RUIN_BRONZE_HI, RUIN_BRONZE, RUIN_DARK, "ruin")


# ===========================================================================
# FEET (5)
# ===========================================================================

def _draw_boot(main_hi: RGBA, main_lo: RGBA, cuff_col: RGBA, sole_col: RGBA, mode: str) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    boot = [(17, 11), (35, 11), (35, 36), (51, 41), (52, 50), (15, 50)]
    d.polygon(pts(boot), fill=main_hi, outline=INK_DARK)
    d.polygon(pts([(27, 11), (35, 11), (35, 36), (51, 41), (49, 49), (27, 49)]), fill=main_lo)
    # Folded cuff / knee guard
    d.rounded_rectangle(rect(15, 10, 37, 20), radius=sw(2.5), fill=cuff_col, outline=INK_DARK, width=sw(1.2))
    # Sole
    d.rectangle(rect(14, 48, 53, 54), fill=sole_col, outline=INK_DARK, width=sw(1.2))
    if mode == "gale":
        # Golden ankle wing!
        d.polygon(pts([(18, 36), (8, 29), (12, 37), (8, 41), (20, 41)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    elif mode == "iron":
        d.line(pts([(18, 28), (35, 28)]), fill=GOLD_BRIGHT, width=sw(2.0))
        d.line(pts([(36, 40), (47, 45)]), fill=STEEL_BRIGHT, width=sw(1.5))
    elif mode == "star":
        draw_star(d, 26, 36, 4.5, 2.0, 4, GOLD_BRIGHT, outline=INK_DARK)
    elif mode == "harbor":
        d.rectangle(rect(17, 36, 35, 40), fill=GOLD_MID, outline=INK_DARK, width=sw(1.0))
    return finalize_icon(im)


def icon_boots_traveler() -> Image.Image:
    return _draw_boot(LEATHER_BRIGHT, LEATHER_MID, LEATHER_DARK, WOOD_DARK, "traveler")


def icon_greaves_iron() -> Image.Image:
    return _draw_boot(STEEL_BRIGHT, STEEL_MID, STEEL_DARK, INK_DARK, "iron")


def icon_boots_gale() -> Image.Image:
    return _draw_boot(TEAL_MID, TEAL_DARK, GOLD_BRIGHT, LEATHER_DARK, "gale")


def icon_slippers_star() -> Image.Image:
    return _draw_boot(IVORY_BRIGHT, IVORY_MID, AZURE_MID, GOLD_MID, "star")


def icon_boots_harbor() -> Image.Image:
    return _draw_boot(AZURE_MID, AZURE_DARK, LEATHER_BRIGHT, WOOD_DARK, "harbor")


# ===========================================================================
# ACCESSORIES (6)
# ===========================================================================

def icon_acc_ring() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Band
    d.ellipse(rect(13, 19, 51, 55), outline=GOLD_MID, width=sw(6.5))
    d.ellipse(rect(15, 21, 49, 53), outline=GOLD_BRIGHT, width=sw(2.5))
    # Faceted aquamarine gemstone on crown
    d.polygon(pts([(32, 9), (42, 16), (38, 25), (26, 25), (22, 16)]), fill=TEAL_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(32, 12), (38, 16), (35, 22), (29, 22), (26, 16)]), fill=AZURE_BRIGHT)
    draw_sparkle(d, 30, 14, 3.6, WHITE_SPEC)
    return finalize_icon(im)


def icon_acc_amulet() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Chain
    d.arc(rect(14, 7, 50, 39), start=180, end=360, fill=GOLD_BRIGHT, width=sw(2.6))
    # Golden bezel & ruby core
    d.polygon(pts([(32, 20), (47, 35), (32, 55), (17, 35)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(32, 24), (42, 35), (32, 49), (22, 35)]), fill=CRIMSON_MID, outline=INK_DARK)
    d.polygon(pts([(32, 26), (38, 34), (32, 41), (26, 34)]), fill=CRIMSON_BRIGHT)
    draw_sparkle(d, 29, 31, 3.0, WHITE_SPEC)
    return finalize_icon(im)


def icon_acc_windbell() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Suspension ring
    d.ellipse(rect(27, 7, 37, 16), outline=GOLD_BRIGHT, width=sw(2.2))
    # Translucent coastal glass dome + golden rim
    bell = [(18, 33), (20, 18), (32, 14), (44, 18), (46, 33), (50, 39), (14, 39)]
    d.polygon(pts(bell), fill=AZURE_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(20, 18), (32, 14), (31, 39), (14, 39)]), fill=TEAL_BRIGHT)
    d.line(pts([(16, 36), (48, 36)]), fill=GOLD_BRIGHT, width=sw(2.8))
    d.ellipse(rect(28.5, 38, 35.5, 44), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
    # Hanging chime strip
    d.polygon(pts([(29, 43), (35, 43), (39, 57), (28, 54)]), fill=CRIMSON_BRIGHT, outline=INK_DARK)
    draw_sparkle(d, 25, 23, 3.0, WHITE_SPEC)
    return finalize_icon(im)


def icon_acc_compass() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    d.ellipse(rect(27, 6, 37, 14), outline=GOLD_BRIGHT, width=sw(2.2))
    d.ellipse(rect(11, 13, 53, 55), fill=GOLD_MID, outline=INK_DARK, width=sw(1.5))
    d.ellipse(rect(15, 17, 49, 51), fill=AZURE_DARK, outline=GOLD_BRIGHT, width=sw(1.6))
    # Cardinal ticks
    for a in (0, 90, 180, 270):
        rad = math.radians(a)
        d.line(pts([(32 + math.cos(rad) * 12, 34 + math.sin(rad) * 12), (32 + math.cos(rad) * 15.5, 34 + math.sin(rad) * 15.5)]), fill=GOLD_BRIGHT, width=sw(1.6))
    # Needle (north crimson, south ivory)
    d.polygon(pts([(32, 20), (36.5, 34), (27.5, 34)]), fill=CRIMSON_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(32, 48), (36.5, 34), (27.5, 34)]), fill=IVORY_BRIGHT, outline=INK_DARK)
    d.ellipse(rect(29.5, 31.5, 34.5, 36.5), fill=GOLD_BRIGHT)
    return finalize_icon(im)


def icon_acc_badge() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Ribbon tails
    d.polygon(pts([(21, 38), (28, 38), (24, 57), (17, 53)]), fill=AZURE_MID, outline=INK_DARK)
    d.polygon(pts([(36, 38), (43, 38), (47, 53), (40, 57)]), fill=AZURE_MID, outline=INK_DARK)
    # Heraldic shield medallion
    badge = [(32, 8), (49, 15), (47, 34), (32, 46), (17, 34), (15, 15)]
    d.polygon(pts(badge), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(32, 13), (44, 18), (42, 32), (32, 41), (22, 32), (20, 18)]), fill=GOLD_MID)
    draw_star(d, 32, 26, 7.5, 3.2, 5, IVORY_BRIGHT, outline=INK_DARK)
    return finalize_icon(im)


def icon_acc_charm() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Cord loop
    d.arc(rect(24, 8, 40, 23), start=180, end=360, fill=CRIMSON_MID, width=sw(2.2))
    # Emerald lucky leaf + golden wheat ears
    d.polygon(pts([(32, 19), (47, 29), (41, 49), (23, 49), (17, 29)]), fill=EMERALD_MID, outline=INK_DARK)
    d.line(pts([(32, 22), (32, 51)]), fill=GOLD_BRIGHT, width=sw(2.2))
    for wy in (27, 34, 41):
        d.ellipse(rect(23, wy, 30, wy + 5), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(0.8))
        d.ellipse(rect(34, wy, 41, wy + 5), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(0.8))
    return finalize_icon(im)


# ===========================================================================
# CHIME GEMS (8)
# ===========================================================================

def _draw_gem(hi: RGBA, mid: RGBA, lo: RGBA, cut: str) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    if cut == "emerald":
        outer = [(20, 10), (44, 10), (52, 18), (52, 46), (44, 54), (20, 54), (12, 46), (12, 18)]
        inner = [(24, 17), (40, 17), (44, 21), (44, 43), (40, 47), (24, 47), (20, 43), (20, 21)]
        d.polygon(pts(outer), fill=mid, outline=INK_DARK)
        d.polygon(pts([(20, 10), (44, 10), (52, 18), (44, 21), (20, 21), (12, 18)]), fill=hi)
        d.polygon(pts([(20, 43), (44, 43), (52, 46), (44, 54), (20, 54), (12, 46)]), fill=lo)
        d.polygon(pts(inner), fill=hi, outline=INK_DARK)
    elif cut == "ruby":
        # Cushion / heart-faceted crimson crystal
        outer = [(32, 11), (48, 17), (53, 33), (32, 54), (11, 33), (16, 17)]
        inner = [(32, 19), (41, 24), (43, 33), (32, 45), (21, 33), (23, 24)]
        d.polygon(pts(outer), fill=mid, outline=INK_DARK)
        d.polygon(pts([(32, 11), (48, 17), (32, 24), (16, 17)]), fill=hi)
        d.polygon(pts([(11, 33), (21, 33), (32, 45), (32, 54)]), fill=lo)
        d.polygon(pts(inner), fill=hi, outline=INK_DARK)
    elif cut == "sapphire":
        # Kite / diamond-cut cobalt crystal
        outer = [(32, 8), (52, 27), (32, 56), (12, 27)]
        inner = [(32, 17), (43, 27), (32, 45), (21, 27)]
        d.polygon(pts(outer), fill=mid, outline=INK_DARK)
        d.polygon(pts([(32, 8), (32, 27), (12, 27)]), fill=hi)
        d.polygon(pts([(32, 27), (52, 27), (32, 56)]), fill=lo)
        d.polygon(pts(inner), fill=hi, outline=INK_DARK)
    elif cut == "amber":
        # Hexagonal honeycomb amber
        outer = [(32, 9), (51, 20), (51, 44), (32, 55), (13, 44), (13, 20)]
        inner = [(32, 18), (42, 24), (42, 40), (32, 46), (22, 40), (22, 24)]
        d.polygon(pts(outer), fill=mid, outline=INK_DARK)
        d.polygon(pts([(32, 9), (51, 20), (42, 24), (22, 24), (13, 20)]), fill=hi)
        d.polygon(pts([(22, 40), (42, 40), (51, 44), (32, 55), (13, 44)]), fill=lo)
        d.polygon(pts(inner), fill=hi, outline=INK_DARK)
    elif cut == "amethyst":
        # Tall pointed crystal shard
        outer = [(32, 7), (46, 22), (43, 50), (32, 57), (21, 50), (18, 22)]
        inner = [(32, 15), (39, 25), (37, 45), (32, 50), (27, 45), (25, 25)]
        d.polygon(pts(outer), fill=mid, outline=INK_DARK)
        d.polygon(pts([(32, 7), (32, 57), (21, 50), (18, 22)]), fill=hi)
        d.polygon(pts([(32, 7), (46, 22), (43, 50), (32, 57)]), fill=lo)
        d.polygon(pts(inner), fill=hi, outline=INK_DARK)
    elif cut == "teal":
        # Marquis / teardrop wind-teal crystal
        outer = [(32, 7), (48, 25), (45, 44), (32, 56), (19, 44), (16, 25)]
        inner = [(32, 16), (40, 27), (32, 46), (24, 27)]
        d.polygon(pts(outer), fill=mid, outline=INK_DARK)
        d.polygon(pts([(32, 7), (48, 25), (32, 28), (16, 25)]), fill=hi)
        d.polygon(pts(inner), fill=hi, outline=INK_DARK)
    elif cut == "gold":
        # Brilliant round sunburst topaz
        d.ellipse(rect(11, 11, 53, 53), fill=mid, outline=INK_DARK, width=sw(1.5))
        draw_star(d, 32, 32, 18, 11, 8, hi, outline=INK_DARK)
        d.ellipse(rect(24, 24, 40, 40), fill=WHITE_SPEC, outline=lo, width=sw(1.2))
    else:  # pearl
        # Golden filigree crown setting cradling luminous pearl
        d.ellipse(rect(13, 12, 51, 50), fill=AZURE_BRIGHT, outline=INK_DARK, width=sw(1.5))
        d.ellipse(rect(16, 14, 46, 44), fill=IVORY_BRIGHT)
        d.ellipse(rect(20, 17, 32, 29), fill=WHITE_SPEC)
        # Sculpted golden base cradle
        d.polygon(pts([(14, 38), (22, 44), (32, 41), (42, 44), (50, 38), (44, 52), (32, 56), (20, 52)]), fill=GOLD_BRIGHT, outline=INK_DARK)
        d.polygon(pts([(13, 28), (18, 33), (17, 42), (12, 36)]), fill=GOLD_MID, outline=INK_DARK)
        d.polygon(pts([(51, 28), (46, 33), (47, 42), (52, 36)]), fill=GOLD_MID, outline=INK_DARK)
    draw_sparkle(d, 25, 21, 4.2, WHITE_SPEC)
    return finalize_icon(im, apply_shade=False)


def icon_gem_emerald() -> Image.Image:
    return _draw_gem(EMERALD_BRIGHT, EMERALD_MID, EMERALD_DARK, "emerald")


def icon_gem_ruby() -> Image.Image:
    return _draw_gem(CRIMSON_BRIGHT, CRIMSON_MID, CRIMSON_DARK, "ruby")


def icon_gem_sapphire() -> Image.Image:
    return _draw_gem(AZURE_BRIGHT, AZURE_MID, AZURE_DARK, "sapphire")


def icon_gem_amber() -> Image.Image:
    return _draw_gem(AMBER_BRIGHT, AMBER_MID, AMBER_DARK, "amber")


def icon_gem_amethyst() -> Image.Image:
    return _draw_gem(VIOLET_BRIGHT, VIOLET_MID, VIOLET_DARK, "amethyst")


def icon_gem_teal() -> Image.Image:
    return _draw_gem(TEAL_BRIGHT, TEAL_MID, TEAL_DARK, "teal")


def icon_gem_gold() -> Image.Image:
    return _draw_gem(GOLD_BRIGHT, GOLD_MID, GOLD_DEEP, "gold")


def icon_gem_pearl() -> Image.Image:
    return _draw_gem(IVORY_BRIGHT, AZURE_BRIGHT, AZURE_MID, "pearl")


# ===========================================================================
# 5-CATEGORY ITEMS (19)
# ===========================================================================

def icon_item_herb() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # 3 lush medicinal leaves + white blossom
    for cx, cy, deg, col in ((24, 30, -25, EMERALD_MID), (39, 30, 25, EMERALD_MID), (32, 25, 0, EMERALD_BRIGHT)):
        leaf = rot_poly([(cx, cy - 14), (cx + 8, cy - 3), (cx + 5, cy + 12), (cx - 5, cy + 12), (cx - 8, cy - 3)], cx, cy, deg)
        d.polygon(pts(leaf), fill=col, outline=INK_DARK)
        d.line(pts([rot_pt(cx, cy - 11, cx, cy, deg), rot_pt(cx, cy + 10, cx, cy, deg)]), fill=WHITE_SPEC, width=sw(1.1))
    # Linen twine wrap at stems
    d.rounded_rectangle(rect(24, 38, 40, 44), radius=sw(2), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.1))
    d.ellipse(rect(36, 36, 44, 44), fill=IVORY_BRIGHT, outline=INK_DARK, width=sw(1.0))
    d.ellipse(rect(38.5, 38.5, 41.5, 41.5), fill=GOLD_BRIGHT)
    return finalize_icon(im)


def _draw_vial(liq_hi: RGBA, liq_lo: RGBA, mode: str) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Cork & glass neck
    d.rounded_rectangle(rect(26, 8, 38, 16), radius=sw(2), fill=WOOD_BRIGHT, outline=INK_DARK, width=sw(1.2))
    d.rectangle(rect(25, 14, 39, 23), fill=AZURE_BRIGHT, outline=INK_DARK, width=sw(1.2))
    if mode == "hipotion":
        # Faceted octagonal bottle
        body = [(25, 22), (39, 22), (50, 32), (50, 45), (40, 54), (24, 54), (14, 45), (14, 32)]
        d.polygon(pts(body), fill=IVORY_BRIGHT, outline=INK_DARK)
        liq = [(18, 34), (46, 34), (47, 44), (38, 51), (26, 51), (17, 44)]
        d.polygon(pts(liq), fill=liq_lo)
        d.polygon(pts([(18, 34), (46, 34), (47, 39), (17, 39)]), fill=liq_hi)
        # Golden collar wings
        d.rectangle(rect(23, 20, 41, 24), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
    elif mode == "elixir":
        # Winged royal decanter
        d.polygon(pts([(24, 24), (10, 17), (15, 29)]), fill=GOLD_BRIGHT, outline=INK_DARK)
        d.polygon(pts([(40, 24), (54, 17), (49, 29)]), fill=GOLD_BRIGHT, outline=INK_DARK)
        d.ellipse(rect(15, 22, 49, 55), fill=liq_lo, outline=INK_DARK, width=sw(1.4))
        d.pieslice(rect(17, 24, 47, 53), start=175, end=365, fill=liq_hi)
        d.rectangle(rect(24, 20, 40, 25), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
        draw_sparkle(d, 32, 39, 4.2, WHITE_SPEC)
    else:
        # Classic round vial
        d.ellipse(rect(15, 21, 49, 55), fill=IVORY_BRIGHT, outline=INK_DARK, width=sw(1.4))
        d.pieslice(rect(17, 23, 47, 53), start=10, end=170, fill=liq_lo)
        d.ellipse(rect(18, 32, 46, 44), fill=liq_hi)
    # Glass specular crescent
    d.arc(rect(19, 25, 45, 51), start=195, end=255, fill=WHITE_SPEC, width=sw(2.2))
    return finalize_icon(im)


def icon_item_potion() -> Image.Image:
    return _draw_vial(EMERALD_BRIGHT, EMERALD_MID, "potion")


def icon_item_hipotion() -> Image.Image:
    return _draw_vial(CRIMSON_BRIGHT, CRIMSON_MID, "hipotion")


def icon_item_elixir() -> Image.Image:
    return _draw_vial(GOLD_BRIGHT, AMBER_MID, "elixir")


def icon_item_revive() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Golden resurrection windbell / censer with rising spirit wisps
    d.arc(rect(17, 10, 47, 30), start=190, end=350, fill=TEAL_BRIGHT, width=sw(2.4))
    d.ellipse(rect(27, 9, 37, 17), outline=GOLD_BRIGHT, width=sw(2.0))
    d.polygon(pts([(20, 34), (23, 20), (41, 20), (44, 34), (48, 41), (16, 41)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.ellipse(rect(24, 24, 40, 34), fill=EMERALD_BRIGHT)
    d.ellipse(rect(29, 41, 35, 46), fill=TEAL_BRIGHT, outline=INK_DARK, width=sw(1.0))
    # Floating golden petals/wisps
    draw_sparkle(d, 16, 20, 3.6, GOLD_BRIGHT)
    draw_sparkle(d, 48, 22, 3.6, EMERALD_BRIGHT)
    draw_sparkle(d, 32, 52, 3.2, TEAL_BRIGHT)
    return finalize_icon(im)


def icon_item_ether() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Faceted sky-crystal ether vial
    d.rounded_rectangle(rect(27, 8, 37, 15), radius=sw(2), fill=STEEL_BRIGHT, outline=INK_DARK, width=sw(1.2))
    body = [(32, 16), (48, 33), (41, 53), (23, 53), (16, 33)]
    d.polygon(pts(body), fill=AZURE_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(32, 16), (48, 33), (41, 53), (32, 53)]), fill=AZURE_MID)
    d.polygon(pts([(32, 24), (41, 35), (32, 47), (23, 35)]), fill=TEAL_BRIGHT, outline=INK_DARK)
    draw_sparkle(d, 27, 29, 3.4, WHITE_SPEC)
    return finalize_icon(im)


def icon_item_flame_flask() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Glowing spherical glass/copper firebomb flask
    d.ellipse(rect(13, 21, 47, 55), fill=CRIMSON_MID, outline=INK_DARK, width=sw(1.5))
    d.ellipse(rect(16, 24, 42, 50), fill=(242, 98, 48, 255))
    d.ellipse(rect(18, 27, 32, 41), fill=AMBER_BRIGHT)
    d.arc(rect(16, 25, 44, 51), start=195, end=255, fill=WHITE_SPEC, width=sw(2.0))
    # Brass flask collar
    d.rounded_rectangle(rect(24, 15, 36, 24), radius=sw(2), fill=GOLD_MID, outline=INK_DARK, width=sw(1.2))
    # Fuse + blazing flame
    d.line(pts([(30, 15), (43, 10)]), fill=WOOD_DARK, width=sw(2.4))
    flame = [(45, 4), (49, 10), (55, 11), (49, 15), (50, 21), (44, 16), (39, 18), (42, 12)]
    d.polygon(pts(flame), fill=AMBER_BRIGHT, outline=INK_DARK)
    draw_sparkle(d, 46, 12, 3.2, WHITE_SPEC)
    return finalize_icon(im)


def icon_item_oil() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Golden ceramic oil jar with wooden stopper
    d.rounded_rectangle(rect(27, 9, 37, 15), radius=sw(2), fill=WOOD_MID, outline=INK_DARK, width=sw(1.2))
    jar = [(25, 15), (39, 15), (42, 24), (48, 34), (45, 52), (19, 52), (16, 34), (22, 24)]
    d.polygon(pts(jar), fill=AMBER_MID, outline=INK_DARK)
    d.polygon(pts([(22, 24), (32, 24), (32, 51), (19, 51), (16, 34)]), fill=AMBER_BRIGHT)
    d.ellipse(rect(26, 33, 38, 45), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.0))
    return finalize_icon(im)


def icon_item_powder() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Tied teal pouch bursting with gale sparkles
    pouch = [(24, 21), (40, 21), (48, 34), (45, 52), (19, 52), (16, 34)]
    d.polygon(pts(pouch), fill=TEAL_MID, outline=INK_DARK)
    d.polygon(pts([(24, 21), (32, 21), (32, 51), (19, 51), (16, 34)]), fill=TEAL_BRIGHT)
    d.polygon(pts([(22, 13), (32, 17), (42, 13), (38, 22), (26, 22)]), fill=TEAL_BRIGHT, outline=INK_DARK)
    d.line(pts([(23, 22), (41, 22)]), fill=GOLD_BRIGHT, width=sw(2.6))
    draw_sparkle(d, 48, 16, 4.2, GOLD_BRIGHT)
    draw_sparkle(d, 16, 17, 3.2, TEAL_BRIGHT)
    draw_sparkle(d, 32, 37, 4.0, WHITE_SPEC)
    return finalize_icon(im)


def icon_item_smoke() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Billowing cloud silhouette behind iron smoke bell
    for cx, cy, r, col in ((22, 23, 10, IVORY_MID), (38, 19, 11, IVORY_BRIGHT), (47, 30, 9, IVORY_MID), (16, 33, 8, IVORY_MID)):
        d.ellipse(rect(cx - r, cy - r, cx + r, cy + r), fill=col)
    d.arc(rect(14, 13, 31, 29), start=160, end=320, fill=STEEL_MID, width=sw(1.4))
    d.arc(rect(29, 10, 48, 28), start=200, end=350, fill=STEEL_MID, width=sw(1.4))
    # Dark slate smoke bell / sphere
    d.ellipse(rect(21, 29, 43, 51), fill=STEEL_DARK, outline=INK_DARK, width=sw(1.5))
    d.ellipse(rect(25, 33, 34, 41), fill=STEEL_MID)
    d.rectangle(rect(20, 38, 44, 42), fill=GOLD_MID, outline=INK_DARK, width=sw(1.0))
    d.ellipse(rect(29, 25, 35, 31), outline=GOLD_BRIGHT, width=sw(1.6))
    return finalize_icon(im)


def icon_item_bread() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Golden honey-glazed artisan loaf
    d.ellipse(rect(10, 20, 54, 48), fill=AMBER_MID, outline=INK_DARK, width=sw(1.5))
    d.pieslice(rect(12, 21, 52, 46), start=180, end=360, fill=AMBER_BRIGHT)
    # Crust score marks & honey sheen
    for sx in (21, 31, 41):
        d.line(pts([(sx, 25), (sx + 4, 34)]), fill=WOOD_DARK, width=sw(2.2))
        d.line(pts([(sx - 1, 25), (sx + 3, 33)]), fill=GOLD_BRIGHT, width=sw(1.1))
    return finalize_icon(im)


def icon_item_skewer() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Wooden skewer diagonal
    d.line(pts([(11, 53), (53, 11)]), fill=WOOD_BRIGHT, width=sw(2.6))
    # Grilled shrimp / meat / bell pepper chunks
    d.ellipse(rect(34, 15, 48, 28), fill=CRIMSON_BRIGHT, outline=INK_DARK, width=sw(1.2))
    d.ellipse(rect(26, 23, 40, 36), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.2))
    d.rounded_rectangle(rect(18, 31, 31, 43), radius=sw(3), fill=BRONZE_MID, outline=INK_DARK, width=sw(1.2))
    d.ellipse(rect(15, 38, 24, 47), fill=EMERALD_MID, outline=INK_DARK, width=sw(1.1))
    return finalize_icon(im)


def icon_item_pie() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Fluted golden tart crust
    d.ellipse(rect(11, 18, 53, 49), fill=AMBER_MID, outline=INK_DARK, width=sw(1.5))
    d.ellipse(rect(15, 21, 49, 45), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.1))
    d.ellipse(rect(18, 23, 46, 42), fill=CRIMSON_MID)
    # Lattice strips & berries
    d.line(pts([(22, 26), (42, 39)]), fill=GOLD_BRIGHT, width=sw(2.0))
    d.line(pts([(22, 39), (42, 26)]), fill=GOLD_BRIGHT, width=sw(2.0))
    for bx, by in ((32, 26), (25, 33), (39, 33), (32, 39)):
        d.ellipse(rect(bx - 2.4, by - 2.4, bx + 2.4, by + 2.4), fill=VIOLET_BRIGHT, outline=INK_DARK, width=sw(0.8))
    return finalize_icon(im)


def icon_item_tea() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Breeze steam curls
    d.arc(rect(22, 9, 32, 23), start=90, end=270, fill=IVORY_BRIGHT, width=sw(2.0))
    d.arc(rect(33, 8, 43, 22), start=270, end=90, fill=TEAL_BRIGHT, width=sw(2.0))
    # Saucer
    d.ellipse(rect(11, 42, 53, 53), fill=IVORY_MID, outline=INK_DARK, width=sw(1.4))
    # Handle
    d.arc(rect(40, 27, 53, 41), start=270, end=90, fill=GOLD_BRIGHT, width=sw(3.0))
    # Porcelain cup & mint tea fill
    d.pieslice(rect(15, 20, 47, 48), start=0, end=180, fill=IVORY_BRIGHT, outline=INK_DARK, width=sw(1.4))
    d.ellipse(rect(15, 22, 47, 33), fill=EMERALD_BRIGHT, outline=GOLD_BRIGHT, width=sw(1.6))
    return finalize_icon(im)


def icon_item_dew() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Leaf cradle
    d.polygon(pts([(12, 44), (32, 34), (52, 44), (38, 54), (22, 54)]), fill=EMERALD_MID, outline=INK_DARK)
    # Radiant morning starlight dew droplet
    drop = [(32, 9), (45, 27), (46, 38), (39, 46), (25, 46), (18, 38), (19, 27)]
    d.polygon(pts(drop), fill=TEAL_BRIGHT, outline=INK_DARK)
    d.ellipse(rect(22, 25, 42, 44), fill=AZURE_BRIGHT)
    d.ellipse(rect(24, 24, 33, 33), fill=WHITE_SPEC)
    draw_sparkle(d, 44, 18, 3.6, GOLD_BRIGHT)
    return finalize_icon(im)


def icon_item_claw() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Sharp curved beast fang/claw with bone sheen
    fang = [(21, 12), (37, 13), (45, 29), (48, 49), (32, 42), (24, 28)]
    d.polygon(pts(fang), fill=IVORY_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(31, 13), (37, 13), (45, 29), (48, 49), (35, 40)]), fill=IVORY_DARK)
    # Binding leather strap
    d.rounded_rectangle(rect(19, 12, 37, 21), radius=sw(2.5), fill=LEATHER_MID, outline=INK_DARK, width=sw(1.2))
    d.line(pts([(22, 16), (34, 16)]), fill=GOLD_BRIGHT, width=sw(1.4))
    return finalize_icon(im)


def icon_item_rune() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Carved ancient stone tablet with glowing cyan rune
    slab = [(16, 12), (32, 8), (48, 13), (50, 49), (32, 55), (14, 49)]
    d.polygon(pts(slab), fill=STEEL_DARK, outline=INK_DARK)
    d.polygon(pts([(16, 12), (32, 8), (32, 54), (14, 49)]), fill=STEEL_MID)
    # Glowing wind rune glyph
    d.line(pts([(32, 17), (32, 46)]), fill=RUIN_CYAN, width=sw(2.6))
    d.line(pts([(23, 25), (32, 18), (41, 25)]), fill=RUIN_CYAN, width=sw(2.2))
    d.line(pts([(24, 35), (40, 35)]), fill=RUIN_CYAN, width=sw(2.0))
    draw_sparkle(d, 32, 26, 3.0, WHITE_SPEC)
    return finalize_icon(im)


def icon_item_ore() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Jagged dark iron rock chunk
    rock = [(15, 24), (27, 11), (45, 16), (53, 33), (45, 51), (21, 52), (11, 39)]
    d.polygon(pts(rock), fill=STEEL_DARK, outline=INK_DARK)
    d.polygon(pts([(15, 24), (27, 11), (36, 26), (25, 42), (11, 39)]), fill=STEEL_MID)
    # Gleaming azure-silver metallic ore veins
    d.polygon(pts([(26, 20), (38, 17), (34, 29), (24, 27)]), fill=AZURE_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(34, 34), (47, 32), (43, 44), (31, 44)]), fill=STEEL_BRIGHT, outline=INK_DARK)
    draw_sparkle(d, 32, 22, 3.2, WHITE_SPEC)
    return finalize_icon(im)


def icon_item_key() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Ornate gilded skeleton passkey rotated 45 deg
    shaft = rot_poly([(24, 30), (54, 30), (54, 34), (24, 34)], 32, 32, -45)
    d.polygon(pts(shaft), fill=GOLD_BRIGHT, outline=INK_DARK)
    teeth = rot_poly([(44, 34), (47, 34), (47, 43), (44, 43)], 32, 32, -45)
    d.polygon(pts(teeth), fill=GOLD_MID, outline=INK_DARK)
    teeth2 = rot_poly([(50, 34), (53, 34), (53, 41), (50, 41)], 32, 32, -45)
    d.polygon(pts(teeth2), fill=GOLD_MID, outline=INK_DARK)
    # Bow ring with azure gem
    d.ellipse(rect(11, 36, 29, 54), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.5))
    d.ellipse(rect(15.5, 40.5, 24.5, 49.5), fill=AZURE_BRIGHT, outline=INK_DARK, width=sw(1.1))
    draw_sparkle(d, 20, 45, 3.0, WHITE_SPEC)
    return finalize_icon(im)


# ===========================================================================
# ARTS & ROLES / UI (16)
# ===========================================================================

def icon_art_slash() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Tapered sweeping crescent slash wave
    crescent = [
        (11, 45), (17, 25), (32, 13), (50, 12), (55, 22),
        (46, 21), (33, 22), (21, 31), (16, 42),
    ]
    d.polygon(pts(crescent), fill=AZURE_MID, outline=INK_DARK)
    inner = [(14, 41), (20, 27), (33, 16), (48, 15), (52, 20), (44, 19), (32, 20), (21, 29)]
    d.polygon(pts(inner), fill=TEAL_BRIGHT)
    d.line(pts([(18, 32), (33, 18), (49, 17)]), fill=WHITE_SPEC, width=sw(2.0))
    # Secondary wind-trail arc
    d.polygon(pts([(19, 51), (34, 41), (49, 34), (36, 45)]), fill=GOLD_BRIGHT)
    draw_sparkle(d, 49, 17, 4.2, WHITE_SPEC)
    return finalize_icon(im, apply_shade=False)


def icon_art_pierce() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Concentric shock rings + razor diagonal thrust lance
    d.ellipse(rect(24, 14, 48, 38), outline=GOLD_BRIGHT, width=sw(2.2))
    d.polygon(pts([(10, 52), (44, 18), (54, 10), (46, 20), (14, 54)]), fill=TEAL_BRIGHT, outline=INK_DARK)
    d.line(pts([(13, 51), (51, 13)]), fill=WHITE_SPEC, width=sw(2.0))
    d.polygon(pts([(55, 9), (41, 15), (49, 23)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    draw_sparkle(d, 51, 13, 4.0, WHITE_SPEC)
    return finalize_icon(im, apply_shade=False)


def icon_art_whirl() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Twin tapered fiery cyclone blades spiraling around vortex core
    blade1 = [(14, 24), (28, 10), (47, 13), (53, 27), (43, 20), (29, 18), (19, 26)]
    blade2 = [(50, 40), (36, 54), (17, 51), (11, 37), (21, 44), (35, 46), (45, 38)]
    d.polygon(pts(blade1), fill=CRIMSON_MID, outline=INK_DARK)
    d.polygon(pts([(17, 24), (29, 13), (45, 15), (49, 23), (41, 18), (28, 17)]), fill=AMBER_BRIGHT)
    d.polygon(pts(blade2), fill=CRIMSON_MID, outline=INK_DARK)
    d.polygon(pts([(47, 40), (35, 51), (19, 49), (15, 41), (23, 46), (36, 47)]), fill=AMBER_BRIGHT)
    # Vortex glowing eye
    d.ellipse(rect(24, 24, 40, 40), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.3))
    d.ellipse(rect(28, 28, 36, 36), fill=WHITE_SPEC)
    draw_sparkle(d, 49, 16, 3.2, GOLD_BRIGHT)
    draw_sparkle(d, 15, 48, 3.2, GOLD_BRIGHT)
    return finalize_icon(im, apply_shade=False)


def icon_art_shield() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Glowing cerulean-gold hexagonal barrier dome
    hex_out = [(32, 8), (52, 19), (52, 43), (32, 56), (12, 43), (12, 19)]
    hex_in = [(32, 14), (46, 22), (46, 40), (32, 50), (18, 40), (18, 22)]
    d.polygon(pts(hex_out), fill=AZURE_MID, outline=INK_DARK)
    d.polygon(pts(hex_in), fill=TEAL_BRIGHT, outline=GOLD_BRIGHT)
    d.line(pts([(32, 15), (32, 49)]), fill=WHITE_SPEC, width=sw(2.5))
    d.line(pts([(19, 31), (45, 31)]), fill=WHITE_SPEC, width=sw(2.5))
    return finalize_icon(im, apply_shade=False)


def icon_art_taunt() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Roaring crimson-gold aggro shockwave & battle horn crest
    draw_star(d, 32, 32, 23, 13, 8, AMBER_BRIGHT, outline=INK_DARK)
    draw_star(d, 32, 32, 15, 8, 8, CRIMSON_MID, outline=INK_DARK, rot_deg=-67.5)
    d.ellipse(rect(24, 24, 40, 40), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.3))
    # Bold exclamation / warcry mark
    d.polygon(pts([(30, 18), (34, 18), (33.2, 33), (30.8, 33)]), fill=INK_DARK)
    d.ellipse(rect(30, 35.5, 34, 39.5), fill=INK_DARK)
    return finalize_icon(im, apply_shade=False)


def icon_art_heal() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Radiant emerald healing cross & floating aura petals
    d.ellipse(rect(13, 13, 51, 51), fill=EMERALD_DARK, outline=GOLD_BRIGHT, width=sw(2.0))
    d.rounded_rectangle(rect(27, 14, 37, 50), radius=sw(3), fill=EMERALD_BRIGHT, outline=INK_DARK, width=sw(1.2))
    d.rounded_rectangle(rect(14, 27, 50, 37), radius=sw(3), fill=EMERALD_BRIGHT, outline=INK_DARK, width=sw(1.2))
    d.rectangle(rect(28, 28, 36, 36), fill=WHITE_SPEC)
    draw_sparkle(d, 15, 16, 3.6, GOLD_BRIGHT)
    draw_sparkle(d, 49, 16, 3.6, TEAL_BRIGHT)
    return finalize_icon(im, apply_shade=False)


def icon_art_buff() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Soaring golden aura double chevrons + wing tips
    d.polygon(pts([(32, 9), (51, 28), (44, 33), (32, 21), (20, 33), (13, 28)]), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(32, 24), (51, 43), (44, 48), (32, 36), (20, 48), (13, 43)]), fill=TEAL_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(32, 40), (43, 51), (38, 55), (32, 49), (26, 55), (21, 51)]), fill=AMBER_BRIGHT, outline=INK_DARK)
    draw_sparkle(d, 32, 13, 3.6, WHITE_SPEC)
    return finalize_icon(im, apply_shade=False)


def icon_art_burst() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Celestial tempest 8-point starburst in teal, gold & white
    draw_star(d, 32, 32, 25, 10, 8, AZURE_MID, outline=INK_DARK, rot_deg=-90)
    draw_star(d, 32, 32, 21, 8, 8, GOLD_BRIGHT, outline=INK_DARK, rot_deg=-67.5)
    draw_star(d, 32, 32, 13, 5, 4, TEAL_BRIGHT, outline=INK_DARK, rot_deg=-90)
    d.ellipse(rect(27, 27, 37, 37), fill=WHITE_SPEC)
    return finalize_icon(im, apply_shade=False)


def icon_ui_windbell() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Signature Morningwind golden-azure emblem with breeze ripples
    d.arc(rect(7, 16, 23, 40), start=125, end=240, fill=TEAL_BRIGHT, width=sw(2.2))
    d.arc(rect(41, 16, 57, 40), start=300, end=55, fill=TEAL_BRIGHT, width=sw(2.2))
    d.ellipse(rect(27, 7, 37, 15), outline=GOLD_BRIGHT, width=sw(2.2))
    bell = [(17, 32), (20, 17), (32, 13), (44, 17), (47, 32), (51, 38), (13, 38)]
    d.polygon(pts(bell), fill=GOLD_BRIGHT, outline=INK_DARK)
    d.polygon(pts([(20, 17), (32, 13), (32, 38), (13, 38)]), fill=(255, 234, 154, 255))
    d.line(pts([(16, 33), (48, 33)]), fill=AZURE_MID, width=sw(2.4))
    d.ellipse(rect(28.5, 38, 35.5, 44), fill=TEAL_BRIGHT, outline=INK_DARK, width=sw(1.0))
    d.polygon(pts([(29, 43), (35, 43), (38, 57), (27, 54)]), fill=AZURE_BRIGHT, outline=INK_DARK)
    draw_sparkle(d, 25, 22, 3.0, WHITE_SPEC)
    return finalize_icon(im, apply_shade=False)


def _role_crest(bg_hi: RGBA, bg_lo: RGBA, emblem_fn: Callable[[ImageDraw.ImageDraw], None]) -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    badge = [(32, 7), (53, 18), (53, 44), (32, 57), (11, 44), (11, 18)]
    d.polygon(pts(badge), fill=bg_hi, outline=INK_DARK)
    d.polygon(pts([(32, 7), (53, 18), (53, 44), (32, 57)]), fill=bg_lo)
    d.polygon(pts([(32, 11), (49, 20), (49, 42), (32, 53), (15, 42), (15, 20)]), outline=GOLD_BRIGHT, width=sw(1.8))
    emblem_fn(d)
    return finalize_icon(im, apply_shade=False)


def icon_ui_sword_role() -> Image.Image:
    def _emblem(d: ImageDraw.ImageDraw) -> None:
        d.polygon(pts([(22, 40), (44, 16), (48, 16), (26, 43)]), fill=IVORY_BRIGHT, outline=INK_DARK)
        d.line(pts([(19, 34), (29, 44)]), fill=GOLD_BRIGHT, width=sw(3.2))
        d.line(pts([(24, 40), (17, 47)]), fill=GOLD_MID, width=sw(2.6))
    return _role_crest(CRIMSON_MID, CRIMSON_DARK, _emblem)


def icon_ui_shield_role() -> Image.Image:
    def _emblem(d: ImageDraw.ImageDraw) -> None:
        sh = [(32, 17), (43, 21), (41, 35), (32, 46), (23, 35), (21, 21)]
        d.polygon(pts(sh), fill=STEEL_BRIGHT, outline=INK_DARK)
        d.line(pts([(32, 18), (32, 44)]), fill=GOLD_BRIGHT, width=sw(2.2))
        d.line(pts([(23, 28), (41, 28)]), fill=GOLD_BRIGHT, width=sw(2.2))
    return _role_crest(AZURE_MID, AZURE_DARK, _emblem)


def icon_ui_heal_role() -> Image.Image:
    def _emblem(d: ImageDraw.ImageDraw) -> None:
        d.rounded_rectangle(rect(28, 18, 36, 46), radius=sw(2), fill=IVORY_BRIGHT, outline=INK_DARK, width=sw(1.0))
        d.rounded_rectangle(rect(18, 28, 46, 36), radius=sw(2), fill=IVORY_BRIGHT, outline=INK_DARK, width=sw(1.0))
    return _role_crest(EMERALD_MID, EMERALD_DARK, _emblem)


def icon_ui_bow_role() -> Image.Image:
    def _emblem(d: ImageDraw.ImageDraw) -> None:
        d.arc(rect(18, 17, 42, 47), start=280, end=80, fill=GOLD_BRIGHT, width=sw(3.2))
        d.line(pts([(29, 18), (29, 46)]), fill=IVORY_BRIGHT, width=sw(1.2))
        d.line(pts([(20, 32), (45, 32)]), fill=IVORY_BRIGHT, width=sw(2.0))
        d.polygon(pts([(47, 32), (40, 28), (40, 36)]), fill=TEAL_BRIGHT, outline=INK_DARK)
    return _role_crest(AMBER_MID, BRONZE_DARK, _emblem)


def icon_ui_gear_cog() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    for a in range(0, 360, 45):
        tooth = rot_poly([(28.5, 7), (35.5, 7), (36.5, 16), (27.5, 16)], 32, 32, a)
        d.polygon(pts(tooth), fill=STEEL_MID, outline=INK_DARK)
    d.ellipse(rect(13, 13, 51, 51), fill=STEEL_BRIGHT, outline=INK_DARK, width=sw(1.5))
    d.ellipse(rect(20, 20, 44, 44), fill=AZURE_MID, outline=GOLD_BRIGHT, width=sw(2.2))
    d.ellipse(rect(25.5, 25.5, 38.5, 38.5), fill=IVORY_BRIGHT, outline=INK_DARK, width=sw(1.2))
    return finalize_icon(im)


def icon_ui_bag() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Handle
    d.arc(rect(24, 8, 40, 21), start=180, end=360, fill=LEATHER_DARK, width=sw(3.0))
    # Satchel pack
    d.rounded_rectangle(rect(13, 17, 51, 53), radius=sw(7), fill=LEATHER_MID, outline=INK_DARK, width=sw(1.5))
    # Top flap
    d.polygon(pts([(13, 19), (51, 19), (49, 36), (32, 41), (15, 36)]), fill=LEATHER_BRIGHT, outline=INK_DARK)
    # Brass straps & clasp
    d.rectangle(rect(20, 30, 25, 45), fill=GOLD_MID, outline=INK_DARK, width=sw(1.0))
    d.rectangle(rect(39, 30, 44, 45), fill=GOLD_MID, outline=INK_DARK, width=sw(1.0))
    d.rounded_rectangle(rect(28, 35, 36, 44), radius=sw(2), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.1))
    return finalize_icon(im)


def icon_ui_chest() -> Image.Image:
    im = new_canvas()
    d = ImageDraw.Draw(im)
    # Oak chest base + arched lid
    d.rounded_rectangle(rect(10, 26, 54, 52), radius=sw(4), fill=WOOD_MID, outline=INK_DARK, width=sw(1.5))
    d.pieslice(rect(10, 12, 54, 40), start=180, end=360, fill=WOOD_BRIGHT, outline=INK_DARK, width=sw(1.5))
    d.rectangle(rect(10, 25, 54, 30), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.2))
    # Gold vertical straps
    d.rectangle(rect(16, 17, 21, 51), fill=GOLD_MID, outline=INK_DARK, width=sw(1.0))
    d.rectangle(rect(43, 17, 48, 51), fill=GOLD_MID, outline=INK_DARK, width=sw(1.0))
    # Center lock
    d.rounded_rectangle(rect(27, 24, 37, 36), radius=sw(2.5), fill=GOLD_BRIGHT, outline=INK_DARK, width=sw(1.2))
    d.ellipse(rect(30.5, 28, 33.5, 32.5), fill=AZURE_MID)
    draw_sparkle(d, 46, 13, 3.6, GOLD_BRIGHT)
    return finalize_icon(im)


# ===========================================================================
# REGISTRY (EXACT 93 ICONS)
# ===========================================================================

ICON_SPECS: List[Tuple[str, str, Callable[[], Image.Image]]] = [
    # Weapons (13)
    ("sword_bronze", "青铜长剑", icon_sword_bronze),
    ("sword_windsteel", "守望风钢剑", icon_sword_windsteel),
    ("sword_mythril", "秘银细剑", icon_sword_mythril),
    ("sword_ruin", "古碑重剑", icon_sword_ruin),
    ("hammer_iron", "铁木战锤", icon_hammer_iron),
    ("hammer_watch", "破碑巨锤", icon_hammer_watch),
    ("hammer_windbell", "金钟重锤", icon_hammer_windbell),
    ("staff_oak", "祈祷木杖", icon_staff_oak),
    ("staff_starlight", "星辉法杖", icon_staff_starlight),
    ("staff_archon", "秘银圣杖", icon_staff_archon),
    ("bow_ranger", "轻风短弓", icon_bow_ranger),
    ("bow_gale", "双弧猎弓", icon_bow_gale),
    ("dagger_wind", "罗盘风匕", icon_dagger_wind),
    # Offhands (7)
    ("shield_buckler", "古碑圆盾", icon_shield_buckler),
    ("shield_kite", "橡木鸢盾", icon_shield_kite),
    ("shield_windbell", "风铃大盾", icon_shield_windbell),
    ("grimoire_light", "圣堂典籍", icon_grimoire_light),
    ("grimoire_star", "天象圣典", icon_grimoire_star),
    ("quiver_wind", "风铃箭囊", icon_quiver_wind),
    ("offdagger_swift", "格挡匕首", icon_offdagger_swift),
    # Head (6)
    ("helm_iron", "巡逻铁盔", icon_helm_iron),
    ("helm_knight", "钢羽头盔", icon_helm_knight),
    ("helm_ruin", "古碑战盔", icon_helm_ruin),
    ("hood_ranger", "亚麻头带", icon_hood_ranger),
    ("circlet_star", "星辉银冠", icon_circlet_star),
    ("hat_harbor", "航海皮帽", icon_hat_harbor),
    # Body (8)
    ("armor_tunic", "翠风轻甲", icon_armor_tunic),
    ("armor_leather", "旅者皮甲", icon_armor_leather),
    ("armor_plate", "卫兵胸甲", icon_armor_plate),
    ("armor_windwatch", "守望重铠", icon_armor_windwatch),
    ("robe_cloth", "圣堂长袍", icon_robe_cloth),
    ("robe_archon", "星辉法袍", icon_robe_archon),
    ("coat_harbor", "商旅大衣", icon_coat_harbor),
    ("armor_ruin", "古碑胸铠", icon_armor_ruin),
    # Hands (5)
    ("gloves_leather", "鞣革护腕", icon_gloves_leather),
    ("gauntlet_steel", "精铁护手", icon_gauntlet_steel),
    ("bracer_wind", "秘银织腕", icon_bracer_wind),
    ("gloves_silk", "丝织指套", icon_gloves_silk),
    ("gauntlet_ruin", "古碑臂铠", icon_gauntlet_ruin),
    # Feet (5)
    ("boots_traveler", "行旅长靴", icon_boots_traveler),
    ("greaves_iron", "钢甲战靴", icon_greaves_iron),
    ("boots_gale", "守望疾靴", icon_boots_gale),
    ("slippers_star", "星辉轻履", icon_slippers_star),
    ("boots_harbor", "海港甲板靴", icon_boots_harbor),
    # Accessories (6)
    ("acc_ring", "海蓝宝戒", icon_acc_ring),
    ("acc_amulet", "红玉胸针", icon_acc_amulet),
    ("acc_windbell", "祈愿风铃", icon_acc_windbell),
    ("acc_compass", "航海罗盘", icon_acc_compass),
    ("acc_badge", "铁狮徽章", icon_acc_badge),
    ("acc_charm", "麦穗平安符", icon_acc_charm),
    # Chime Gems (8)
    ("gem_emerald", "轻风绿晶", icon_gem_emerald),
    ("gem_ruby", "绯红晶石", icon_gem_ruby),
    ("gem_sapphire", "镇魂蓝晶", icon_gem_sapphire),
    ("gem_amber", "破衡琥珀", icon_gem_amber),
    ("gem_amethyst", "狂岚紫晶", icon_gem_amethyst),
    ("gem_teal", "尖牙碧晶", icon_gem_teal),
    ("gem_gold", "星露金晶", icon_gem_gold),
    ("gem_pearl", "晨鸣珍珠", icon_gem_pearl),
    # 5-Category Items (19)
    ("item_herb", "治疗草药", icon_item_herb),
    ("item_potion", "薄荷舒缓膏", icon_item_potion),
    ("item_hipotion", "星露回春药", icon_item_hipotion),
    ("item_elixir", "金蜜圣水", icon_item_elixir),
    ("item_revive", "苏生风铃香", icon_item_revive),
    ("item_ether", "风鸣冰晶", icon_item_ether),
    ("item_flame_flask", "烈焰投掷瓶", icon_item_flame_flask),
    ("item_oil", "暖心蜜油", icon_item_oil),
    ("item_powder", "翠风音爆弹", icon_item_powder),
    ("item_smoke", "烟雾退敌铃", icon_item_smoke),
    ("item_bread", "蜂蜜烤面包", icon_item_bread),
    ("item_skewer", "海鲜烤串", icon_item_skewer),
    ("item_pie", "星辉莓果挞", icon_item_pie),
    ("item_tea", "海风薄荷茶", icon_item_tea),
    ("item_dew", "星辉琼浆", icon_item_dew),
    ("item_claw", "灰鬃利齿", icon_item_claw),
    ("item_rune", "古碑符文", icon_item_rune),
    ("item_ore", "晨风精铁矿", icon_item_ore),
    ("item_key", "通行金钥", icon_item_key),
    # Arts & Roles / UI (16)
    ("art_slash", "烈风斩技", icon_art_slash),
    ("art_pierce", "破衡突刺", icon_art_pierce),
    ("art_whirl", "炽风旋刃", icon_art_whirl),
    ("art_shield", "铁壁守护", icon_art_shield),
    ("art_taunt", "震岳战吼", icon_art_taunt),
    ("art_heal", "星辉愈疗", icon_art_heal),
    ("art_buff", "疾风鼓舞", icon_art_buff),
    ("art_burst", "暴风绝鸣", icon_art_burst),
    ("ui_windbell", "晨风风铃", icon_ui_windbell),
    ("ui_sword_role", "主攻剑徽", icon_ui_sword_role),
    ("ui_shield_role", "铁卫盾徽", icon_ui_shield_role),
    ("ui_heal_role", "愈疗圣徽", icon_ui_heal_role),
    ("ui_bow_role", "游侠弓徽", icon_ui_bow_role),
    ("ui_gear_cog", "系统设置", icon_ui_gear_cog),
    ("ui_bag", "冒险行囊", icon_ui_bag),
    ("ui_chest", "晨风宝箱", icon_ui_chest),
]


def render_contact_sheet(rendered: List[Tuple[str, str, Image.Image]]) -> None:
    cols = 10
    rows = math.ceil(len(rendered) / cols)
    cell_w, cell_h = 196, 134
    margin_x, margin_y = 28, 86
    board_w = margin_x * 2 + cols * cell_w
    board_h = margin_y + rows * cell_h + 28

    board = Image.new("RGBA", (board_w, board_h), (241, 247, 252, 255))
    d = ImageDraw.Draw(board)

    font_title = ImageFont.truetype(str(FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"), 28)
    font_zh = ImageFont.truetype(str(FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"), 15)
    font_key = ImageFont.truetype(str(FONTS_DIR / "Bitter-Bold.ttf"), 12)

    # Header bar
    d.rectangle((0, 0, board_w, 68), fill=(27, 65, 97, 255))
    d.text((28, 34), f"《晨风镇物语》R35 图形图标全集 ({len(rendered)} 枚 · 64x64 RGBA · 左亮Menu/右暗HUD双底对比)", font=font_title, fill=(248, 252, 255, 255), anchor="lm")

    for idx, (key, zh, icon) in enumerate(rendered):
        r = idx // cols
        c = idx % cols
        x0 = margin_x + c * cell_w + 4
        y0 = margin_y + r * cell_h + 4
        x1 = x0 + cell_w - 8
        y1 = y0 + cell_h - 8

        # Split cell background: top-left pearl-sky #F1F7FC, top-right luminous azure #1B4161
        d.rounded_rectangle((x0, y0, x1, y1), radius=8, fill=(255, 255, 255, 255), outline=(138, 182, 214, 255), width=2)
        mid_x = (x0 + x1) // 2
        d.rectangle((x0 + 6, y0 + 6, mid_x, y0 + 82), fill=(241, 247, 252, 255))
        d.rectangle((mid_x, y0 + 6, x1 - 6, y0 + 82), fill=(27, 65, 97, 255))

        # Paste 64x64 icon centered on the light/dark boundary + small left/right 32x32 checks?
        # Even clearer: place 64x64 on left light swatch AND 64x64 on right dark swatch!
        board.alpha_composite(icon, (x0 + 18, y0 + 12))
        board.alpha_composite(icon, (mid_x + 14, y0 + 12))

        d.text((mid_x, y0 + 96), zh, font=font_zh, fill=(20, 46, 70, 255), anchor="mm")
        d.text((mid_x, y0 + 114), key, font=font_key, fill=(73, 106, 133, 255), anchor="mm")

    QA_DIR.mkdir(parents=True, exist_ok=True)
    board.convert("RGB").save(CONTACT_SHEET_PATH, format="PNG", optimize=True)


def verify_outputs(expected_keys: List[str]) -> None:
    assert len(expected_keys) == len(set(expected_keys)), "Duplicate icon key!"
    for key in expected_keys:
        p = ICONS_DIR / f"{key}.png"
        if not p.exists():
            raise AssertionError(f"Missing generated icon: {p}")
        im = Image.open(p)
        if im.size != (SIZE, SIZE) or im.mode != "RGBA":
            raise AssertionError(f"Bad spec for {p.name}: size={im.size}, mode={im.mode}")
        arr = np.array(im)
        non_empty = int(np.sum(arr[:, :, 3] > 32))
        if non_empty < 120:
            raise AssertionError(f"Icon {p.name} appears nearly empty: non_empty={non_empty}")
    if not CONTACT_SHEET_PATH.exists():
        raise AssertionError(f"Missing contact sheet: {CONTACT_SHEET_PATH}")


def main() -> int:
    ICONS_DIR.mkdir(parents=True, exist_ok=True)
    rendered: List[Tuple[str, str, Image.Image]] = []
    for key, zh, fn in ICON_SPECS:
        icon = fn()
        if icon.size != (SIZE, SIZE) or icon.mode != "RGBA":
            raise AssertionError(f"{key} produced invalid size/mode {icon.size} {icon.mode}")
        out_path = ICONS_DIR / f"{key}.png"
        icon.save(out_path, format="PNG", optimize=True)
        rendered.append((key, zh, icon))

    render_contact_sheet(rendered)
    verify_outputs([k for k, _, _ in ICON_SPECS])
    print(f"OK: Generated {len(rendered)} 64x64 RGBA icons in {ICONS_DIR}")
    print(f"OK: Generated contact sheet {CONTACT_SHEET_PATH} ({CONTACT_SHEET_PATH.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
