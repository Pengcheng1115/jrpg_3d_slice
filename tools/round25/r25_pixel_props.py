#!/usr/bin/env python3
"""Hand-crafted 32-bit HD-2D pixel-art cutout prop sprites + pigeon sprite sheet.

Generates all 15 prop keys defined in `godot_project/data/round25/r25_contract.json`:
  prop_sign_tavern (64x64)
  prop_sign_forge (64x64)
  prop_sign_bakery (64x64)
  prop_sign_alchemy (64x64)
  prop_lantern_warm (64x64)
  prop_flower_box (96x64)
  prop_potted_plant (64x80)
  prop_food_feast (64x64)
  prop_beer_mugs (64x64)
  prop_hearth_fire_sheet (256x64 = 4 animated 64x64 frames)
  prop_tree_canopy (128x128)
  prop_shrub_flowers (96x64)
  prop_hanging_herbs (64x64)
  prop_pennant_banner (64x96)
  prop_wall_shield (64x64)

Plus `pigeon_sheet.png` (192x96 = 4x2 grid of 48x48 crisp pixel dove/pigeon frames).
"""

from __future__ import annotations

import pathlib
from typing import Callable

import numpy as np
from PIL import Image, ImageDraw

OUTLINE = (36, 22, 16, 255)       # #241610 dark espresso pixel outline
LEAF_OUTLINE = (30, 48, 24, 255)  # #1E3018 dark olive pixel outline


def _rgba(hex_str: str, alpha: int = 255) -> tuple[int, int, int, int]:
    s = hex_str.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), alpha)


def _new(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def _add_pixel_outline(im: Image.Image, outline_rgba: tuple[int, int, int, int] = OUTLINE) -> Image.Image:
    """Apply crisp 1px 4-connected outline around opaque pixels on transparent pixels."""
    arr = np.array(im, dtype=np.uint8)
    alpha = arr[:, :, 3] > 127
    h, w = alpha.shape
    padded = np.pad(alpha, 1, mode="constant", constant_values=False)
    nbr = (
        padded[0:h, 1 : w + 1]
        | padded[2 : h + 2, 1 : w + 1]
        | padded[1 : h + 1, 0:w]
        | padded[1 : h + 1, 2 : w + 2]
    )
    edge = (~alpha) & nbr
    arr[edge] = outline_rgba
    return Image.fromarray(arr, mode="RGBA")


def _shade_rect(
    drw: ImageDraw.ImageDraw,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    main: str,
    hi: str,
    lo: str,
) -> None:
    drw.rectangle([x0, y0, x1, y1], fill=_rgba(main))
    drw.line([x0, y0, x1, y0], fill=_rgba(hi))
    drw.line([x0, y0, x0, y1], fill=_rgba(hi))
    drw.line([x0, y1, x1, y1], fill=_rgba(lo))
    drw.line([x1, y0, x1, y1], fill=_rgba(lo))


def _sign_frame(
    badge_draw_fn: Callable[[ImageDraw.ImageDraw], None],
    frame_wood: str = "#8B5832",
    frame_hi: str = "#B67C4C",
    frame_lo: str = "#52311A",
    bg_hex: str = "#E6D5B4",
) -> Image.Image:
    """Shared wrought-iron bracket + hanging carved oak sign template (64x64)."""
    im, drw = _new(64, 64)
    # Iron crossbar & wall mount bracket at top
    _shade_rect(drw, 6, 4, 57, 8, "#454852", "#6A707E", "#26282E")
    _shade_rect(drw, 6, 2, 11, 14, "#3B3E47", "#626876", "#1F2026")
    # Hanging chains
    for cx in (18, 45):
        drw.rectangle([cx, 9, cx + 1, 16], fill=_rgba("#555964"))
        drw.point((cx, 12), fill=_rgba("#9298A6"))
    # Sign board
    _shade_rect(drw, 10, 16, 53, 56, frame_wood, frame_hi, frame_lo)
    _shade_rect(drw, 13, 19, 50, 53, bg_hex, "#F5EBD4", "#C9B48B")
    # Brass corner rivets
    for rx, ry in ((12, 18), (51, 18), (12, 54), (51, 54)):
        drw.point((rx, ry), fill=_rgba("#E0B24B"))
    badge_draw_fn(drw)
    return _add_pixel_outline(im)


def prop_sign_tavern() -> Image.Image:
    def _badge(drw: ImageDraw.ImageDraw) -> None:
        # Foaming golden ale mug emblem + sun rays
        _shade_rect(drw, 22, 29, 39, 48, "#B76E32", "#DF974F", "#743E1A")
        drw.rectangle([23, 35, 38, 37], fill=_rgba("#D9AA44"))
        drw.rectangle([23, 43, 38, 45], fill=_rgba("#D9AA44"))
        # Mug handle
        drw.rectangle([40, 32, 44, 44], outline=_rgba("#8B5832"), width=2)
        # Creamy foam crown
        drw.ellipse([21, 23, 40, 31], fill=_rgba("#FFF5DC"))
        drw.rectangle([24, 29, 27, 36], fill=_rgba("#FFF5DC"))
        drw.rectangle([33, 29, 36, 34], fill=_rgba("#FFF5DC"))
    return _sign_frame(_badge, bg_hex="#334B69")


def prop_sign_forge() -> Image.Image:
    def _badge(drw: ImageDraw.ImageDraw) -> None:
        # Glowing orange embers + dark iron anvil + hammer
        drw.ellipse([17, 39, 46, 50], fill=_rgba("#D8632B"))
        drw.ellipse([22, 42, 41, 49], fill=_rgba("#F7B848"))
        # Anvil
        _shade_rect(drw, 21, 31, 43, 37, "#474D58", "#798394", "#282C33")
        drw.polygon([(16, 31), (22, 31), (22, 35)], fill=_rgba("#626A78"))
        _shade_rect(drw, 25, 37, 38, 43, "#3A3E47", "#5C6472", "#22252B")
        _shade_rect(drw, 21, 43, 42, 46, "#474D58", "#70798A", "#24272D")
        # Hammer diagonal
        drw.line([23, 22, 39, 30], fill=_rgba("#8F5A32"), width=2)
        _shade_rect(drw, 19, 20, 26, 26, "#7A8496", "#B6C1D4", "#3E4450")
    return _sign_frame(_badge, frame_wood="#494D56", frame_hi="#717786", frame_lo="#2B2D33", bg_hex="#2E2522")


def prop_sign_bakery() -> Image.Image:
    def _badge(drw: ImageDraw.ImageDraw) -> None:
        # Golden braided bread loaf + wheat stalks
        drw.ellipse([17, 29, 46, 45], fill=_rgba("#CE7B32"))
        drw.ellipse([19, 30, 44, 41], fill=_rgba("#E79C48"))
        drw.ellipse([22, 31, 40, 36], fill=_rgba("#F7C873"))
        # Crust slash highlights
        for sx in (24, 31, 38):
            drw.line([sx, 31, sx - 2, 38], fill=_rgba("#9E541E"), width=2)
        # Golden wheat ear below
        drw.line([20, 48, 43, 48], fill=_rgba("#D9A844"), width=1)
        for wx in range(23, 41, 4):
            drw.rectangle([wx, 46, wx + 2, 49], fill=_rgba("#F0CA5E"))
    return _sign_frame(_badge, bg_hex="#EFE2C5")


def prop_sign_alchemy() -> Image.Image:
    def _badge(drw: ImageDraw.ImageDraw) -> None:
        # Glowing teal/emerald round potion flask
        _shade_rect(drw, 28, 22, 35, 25, "#B88148", "#DFAA6E", "#754C24")  # cork
        _shade_rect(drw, 27, 25, 36, 31, "#A6D8DF", "#E0F7FA", "#6499A3")  # neck
        drw.ellipse([20, 30, 43, 50], fill=_rgba("#247B6F"))
        drw.ellipse([22, 32, 41, 48], fill=_rgba("#38B29D"))
        drw.ellipse([24, 34, 38, 43], fill=_rgba("#7AE8D2"))
        drw.rectangle([25, 35, 27, 38], fill=_rgba("#E9FFF9"))  # bright highlight
        # Green herb leaf accent
        drw.polygon([(38, 28), (46, 24), (44, 33)], fill=_rgba("#59A44D"))
    return _sign_frame(_badge, bg_hex="#263B47")


def prop_lantern_warm() -> Image.Image:
    im, drw = _new(64, 64)
    # Iron bracket & ring
    _shade_rect(drw, 29, 4, 34, 13, "#3C404A", "#68707E", "#1F2229")
    drw.ellipse([27, 10, 36, 17], outline=_rgba("#4A505E"), width=2)
    # Lantern cap
    drw.polygon([(20, 24), (32, 15), (43, 24)], fill=_rgba("#4A4F5C"))
    drw.line([21, 23, 32, 16], fill=_rgba("#798294"))
    _shade_rect(drw, 18, 24, 45, 27, "#595F6E", "#8A92A6", "#2B2E36")
    # Warm glowing amber glass body
    _shade_rect(drw, 21, 28, 42, 49, "#EB9C35", "#FFDC72", "#B55D1C")
    drw.ellipse([25, 31, 38, 46], fill=_rgba("#FFF5B8"))
    drw.ellipse([28, 34, 35, 43], fill=_rgba("#FFFFFF"))
    # Vertical iron cage bars
    drw.line([21, 28, 21, 49], fill=_rgba("#383C45"), width=2)
    drw.line([32, 28, 32, 49], fill=_rgba("#454A54"), width=1)
    drw.line([42, 28, 42, 49], fill=_rgba("#383C45"), width=2)
    # Base & finial
    _shade_rect(drw, 20, 49, 43, 53, "#4A4F5C", "#788092", "#262930")
    drw.polygon([(27, 54), (36, 54), (32, 60)], fill=_rgba("#3A3E47"))
    return _add_pixel_outline(im)


def prop_flower_box() -> Image.Image:
    im, drw = _new(96, 64)
    # Lush cascading green foliage & blossoms above terracotta/oak planter box
    foliage_clusters = [
        (16, 22, 34, 38, "#3B6A2E"),
        (30, 18, 52, 36, "#4D823A"),
        (48, 20, 68, 38, "#3B6A2E"),
        (62, 22, 82, 38, "#4D823A"),
        (22, 16, 44, 32, "#6CA84B"),
        (42, 14, 64, 32, "#7BB856"),
        (56, 17, 76, 33, "#6CA84B"),
    ]
    for x0, y0, x1, y1, col in foliage_clusters:
        drw.ellipse([x0, y0, x1, y1], fill=_rgba(col))
    # Bright floral pixel blossoms (coral red, marigold gold, sky blue, cream)
    flowers = [
        (22, 22, "#E34A3D", "#FF9A8B"),
        (36, 17, "#F5C242", "#FFF09E"),
        (48, 24, "#5CA3DF", "#B4E1FF"),
        (58, 16, "#E34A3D", "#FF9A8B"),
        (71, 23, "#F5C242", "#FFF09E"),
        (30, 28, "#FFF2CF", "#FFFFFF"),
        (64, 29, "#E34A3D", "#FF9A8B"),
        (43, 19, "#FFF2CF", "#FFFFFF"),
    ]
    for fx, fy, f_main, f_hi in flowers:
        drw.ellipse([fx - 4, fy - 4, fx + 4, fy + 4], fill=_rgba(f_main))
        drw.rectangle([fx - 1, fy - 1, fx + 1, fy + 1], fill=_rgba(f_hi))
    # Warm oak window box planter
    _shade_rect(drw, 12, 35, 84, 58, "#8F5A32", "#BA7E4D", "#543219")
    _shade_rect(drw, 10, 33, 86, 38, "#A66C3E", "#CE9260", "#633B1E")
    # Plank seams & trailing ivy leaves over lip
    drw.line([13, 46, 83, 46], fill=_rgba("#4E2D16"))
    drw.polygon([(20, 36), (26, 36), (23, 47)], fill=_rgba("#5F9644"))
    drw.polygon([(68, 36), (75, 36), (71, 49)], fill=_rgba("#4B8036"))
    return _add_pixel_outline(im)


def prop_potted_plant() -> Image.Image:
    im, drw = _new(64, 80)
    # Lush Mediterranean indoor/outdoor broadleaf plant
    drw.line([32, 22, 32, 50], fill=_rgba("#4B3624"), width=3)
    leaves = [
        (14, 20, 32, 34, "#3F7330"),
        (32, 18, 50, 32, "#4F8A3B"),
        (10, 30, 30, 44, "#4A8236"),
        (34, 28, 54, 42, "#3B6B2C"),
        (18, 10, 40, 26, "#65A14B"),
        (28, 12, 48, 28, "#7BB858"),
        (24, 24, 42, 38, "#70AE50"),
    ]
    for x0, y0, x1, y1, col in leaves:
        drw.ellipse([x0, y0, x1, y1], fill=_rgba(col))
    # Tiny cream flower buds
    for bx, by in ((24, 17), (39, 19), (20, 34)):
        drw.rectangle([bx, by, bx + 2, by + 2], fill=_rgba("#F7E69C"))
    # Terracotta pot
    drw.polygon([(19, 48), (45, 48), (41, 74), (23, 74)], fill=_rgba("#C65934"))
    drw.polygon([(21, 50), (31, 50), (29, 72), (24, 72)], fill=_rgba("#DF794E"))
    _shade_rect(drw, 16, 44, 48, 50, "#D3663E", "#EE8E63", "#88361C")
    return _add_pixel_outline(im)


def prop_food_feast() -> Image.Image:
    im, drw = _new(64, 64)
    # Oak wooden platter + golden roast + bread + cheese + glowing brass candle
    drw.ellipse([8, 34, 56, 56], fill=_rgba("#8A542C"))
    drw.ellipse([10, 35, 54, 52], fill=_rgba("#B77B48"))
    # Roasted feast joint
    drw.ellipse([15, 30, 39, 46], fill=_rgba("#B85224"))
    drw.ellipse([17, 31, 35, 41], fill=_rgba("#DF783B"))
    drw.ellipse([21, 33, 28, 37], fill=_rgba("#F6AE60"))
    # Golden bread roll & apples
    drw.ellipse([36, 36, 50, 47], fill=_rgba("#DA953E"))
    drw.ellipse([38, 37, 47, 43], fill=_rgba("#F2C368"))
    drw.ellipse([16, 42, 24, 50], fill=_rgba("#CA362C"))
    drw.point((18, 44), fill=_rgba("#FF9B8C"))
    # Brass candlestick & flame
    _shade_rect(drw, 42, 22, 47, 37, "#EFE2C4", "#FFFFFF", "#C8B894")
    _shade_rect(drw, 39, 36, 50, 39, "#D9A844", "#F5D678", "#8B621D")
    drw.polygon([(44, 12), (41, 20), (47, 20)], fill=_rgba("#FF9B2B"))
    drw.ellipse([43, 15, 46, 20], fill=_rgba("#FFF3A1"))
    return _add_pixel_outline(im)


def prop_beer_mugs() -> Image.Image:
    im, drw = _new(64, 64)
    # Pair of chunky oak & brass tavern tankards with frothy beer foam
    for ox, oy in ((12, 20), (33, 24)):
        _shade_rect(drw, ox, oy + 6, ox + 17, oy + 29, "#9C5B2D", "#C88148", "#5C3216")
        drw.rectangle([ox + 1, oy + 12, ox + 16, oy + 14], fill=_rgba("#D9AB46"))
        drw.rectangle([ox + 1, oy + 23, ox + 16, oy + 25], fill=_rgba("#D9AB46"))
        # Handle
        drw.rectangle([ox + 17, oy + 10, ox + 21, oy + 24], outline=_rgba("#7E4621"), width=2)
        # Foam crown + drip
        drw.ellipse([ox - 1, oy, ox + 18, oy + 9], fill=_rgba("#FFF5DC"))
        drw.rectangle([ox + 3, oy + 6, ox + 6, oy + 15], fill=_rgba("#FFF5DC"))
        drw.rectangle([ox + 11, oy + 6, ox + 14, oy + 12], fill=_rgba("#FFF5DC"))
    return _add_pixel_outline(im)


def prop_hearth_fire_sheet() -> Image.Image:
    """256x64 RGBA = 4 horizontal 64x64 crisp animated pixel flame frames."""
    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    offsets = [
        (0, -2, 1, 0),
        (2, 0, -2, -2),
        (-1, -3, 2, 1),
        (-2, 1, -1, -2),
    ]
    for f_idx, (dx1, dy1, dx2, dy2) in enumerate(offsets):
        im, drw = _new(64, 64)
        # Charred firewood logs & iron grate
        _shade_rect(drw, 12, 48, 52, 57, "#45281A", "#683D28", "#22120B")
        _shade_rect(drw, 18, 44, 46, 51, "#5A3320", "#B5461E", "#2C160C")
        # Glowing ember bed
        drw.ellipse([16, 46, 48, 55], fill=_rgba("#D94A1E"))
        drw.ellipse([22, 48, 42, 54], fill=_rgba("#FF9B2E"))
        # Outer orange-red tongues
        drw.polygon([(14, 48), (22 + dx1, 18 + dy1), (32, 30), (40 + dx2, 15 + dy2), (50, 48)], fill=_rgba("#E84E1B"))
        drw.polygon([(18, 48), (28 - dx1, 12 + dy2), (38 + dx1, 24), (46, 48)], fill=_rgba("#FF8224"))
        # Mid golden-yellow core
        drw.polygon([(21, 48), (29 + dx2, 22 + dy1), (36, 30), (42, 48)], fill=_rgba("#FFC83D"))
        # Hot white-yellow inner core
        drw.ellipse([25, 34, 39, 49], fill=_rgba("#FFF29E"))
        drw.ellipse([29, 39, 35, 47], fill=_rgba("#FFFFFF"))
        # Floating sparks
        drw.rectangle([20 + dx1, 10 + (f_idx % 2) * 3, 22 + dx1, 12 + (f_idx % 2) * 3], fill=_rgba("#FFD563"))
        drw.rectangle([42 + dx2, 8 + ((f_idx + 1) % 2) * 4, 44 + dx2, 10 + ((f_idx + 1) % 2) * 4], fill=_rgba("#FFA73B"))
        framed = _add_pixel_outline(im)
        sheet.paste(framed, (f_idx * 64, 0))
    return sheet


def prop_tree_canopy() -> Image.Image:
    """128x128 lush layered sunlit pixel oak foliage cluster (ZERO blocky rectangles!)."""
    im, drw = _new(128, 128)
    yy, xx = np.mgrid[0:128, 0:128]
    # Soft organic cloud-cluster circles in pixel art layers
    dark_clusters = [
        (64, 70, 48),
        (36, 74, 30),
        (92, 74, 30),
        (46, 48, 32),
        (82, 48, 32),
        (64, 38, 30),
    ]
    mid_clusters = [
        (64, 62, 42),
        (36, 68, 25),
        (90, 66, 25),
        (46, 44, 27),
        (80, 44, 27),
        (64, 33, 25),
    ]
    lit_clusters = [
        (44, 38, 19),
        (76, 36, 18),
        (60, 26, 18),
        (33, 58, 16),
        (64, 52, 20),
        (86, 56, 15),
    ]
    hi_clusters = [
        (42, 31, 11),
        (60, 21, 11),
        (75, 30, 10),
        (31, 52, 8),
        (62, 45, 10),
    ]

    mask = np.zeros((128, 128), dtype=bool)
    rgba = np.zeros((128, 128, 4), dtype=np.uint8)
    rng = np.random.default_rng(905)
    dither_noise = rng.random((128, 128))

    def _paint(clusters: list[tuple[int, int, int]], hex_col: str, jitter: float = 0.08) -> None:
        col = _rgba(hex_col)
        for cx, cy, r in clusters:
            d2 = (xx - cx) ** 2 + (yy - cy) ** 2
            inside = d2 <= (r + (dither_noise - 0.5) * 4.0) ** 2
            rgba[inside] = col
            mask[inside] = True

    _paint(dark_clusters, "#2E5425")
    _paint(mid_clusters, "#457A33")
    _paint(lit_clusters, "#68A444")
    _paint(hi_clusters, "#98C957")

    # Individual sunlit leaf cluster accents & golden-hour flecks
    for _ in range(90):
        lx = int(rng.integers(24, 104))
        ly = int(rng.integers(18, 92))
        if mask[ly, lx]:
            col = _rgba("#C4DE6D") if ly < 55 else _rgba("#36602A")
            rgba[ly : ly + 2, lx : lx + 3] = col

    im = Image.fromarray(rgba, mode="RGBA")
    # Also paint small visible trunk stub cleanly at bottom-center if needed as canopy+crown
    return _add_pixel_outline(im, outline_rgba=LEAF_OUTLINE)


def prop_shrub_flowers() -> Image.Image:
    im, drw = _new(96, 64)
    for x0, y0, x1, y1, col in (
        (10, 26, 46, 56, "#2E5A26"),
        (32, 18, 68, 56, "#3D7231"),
        (52, 26, 86, 56, "#2E5A26"),
        (16, 22, 44, 48, "#4C8A3C"),
        (36, 15, 64, 46, "#65A64A"),
        (54, 22, 82, 48, "#4C8A3C"),
        (40, 17, 60, 32, "#87C259"),
    ):
        drw.ellipse([x0, y0, x1, y1], fill=_rgba(col))
    for fx, fy, c1, c2 in (
        (24, 34, "#EE5947", "#FFA699"),
        (38, 25, "#F6CA4E", "#FFF5AE"),
        (52, 22, "#FFF2CF", "#FFFFFF"),
        (66, 31, "#EE5947", "#FFA699"),
        (74, 40, "#F6CA4E", "#FFF5AE"),
        (32, 44, "#FFF2CF", "#FFFFFF"),
        (58, 42, "#59A1DE", "#B7E3FF"),
    ):
        drw.ellipse([fx - 3, fy - 3, fx + 3, fy + 3], fill=_rgba(c1))
        drw.rectangle([fx - 1, fy - 1, fx + 1, fy + 1], fill=_rgba(c2))
    return _add_pixel_outline(im, outline_rgba=LEAF_OUTLINE)


def prop_hanging_herbs() -> Image.Image:
    im, drw = _new(64, 64)
    # Horizontal twine beam
    _shade_rect(drw, 6, 8, 57, 11, "#8D5E38", "#B58152", "#4E3019")
    bundles = [
        (16, "#7A529E", "#A77BC9", "#547B46"),  # Lavender
        (32, "#5E8E49", "#87BA6B", "#D9A844"),  # Rosemary / Sage
        (48, "#C73A2E", "#EA6A5B", "#6A8F4A"),  # Dried chilies / herbs
    ]
    for bx, c_main, c_hi, c_stem in bundles:
        drw.rectangle([bx - 1, 11, bx + 1, 18], fill=_rgba(c_stem))
        drw.rectangle([bx - 3, 17, bx + 3, 20], fill=_rgba("#DFC58E"))  # twine knot
        drw.polygon([(bx - 6, 48), (bx - 2, 20), (bx + 2, 20), (bx + 6, 48)], fill=_rgba(c_main))
        drw.polygon([(bx - 3, 44), (bx - 1, 22), (bx + 1, 22), (bx + 2, 44)], fill=_rgba(c_hi))
    return _add_pixel_outline(im)


def prop_pennant_banner() -> Image.Image:
    im, drw = _new(64, 96)
    # Crossbar & finials
    _shade_rect(drw, 8, 8, 55, 13, "#7E4F2C", "#AC7548", "#482B14")
    _shade_rect(drw, 5, 7, 9, 14, "#D9A844", "#F8D774", "#8F651D")
    _shade_rect(drw, 54, 7, 58, 14, "#D9A844", "#F8D774", "#8F651D")
    # Swallowtail teal & gold Windbell banner
    drw.polygon([(14, 14), (49, 14), (49, 86), (32, 70), (14, 86)], fill=_rgba("#2B8379"))
    drw.polygon([(17, 16), (46, 16), (46, 80), (32, 66), (17, 80)], outline=_rgba("#DFB14B"), width=2)
    # Wind crest emblem
    drw.ellipse([24, 28, 39, 44], outline=_rgba("#F4CF6C"), width=2)
    drw.polygon([(32, 30), (27, 42), (37, 42)], fill=_rgba("#F4CF6C"))
    return _add_pixel_outline(im)


def prop_wall_shield() -> Image.Image:
    im, drw = _new(64, 64)
    # Crossed steel swords behind heater shield
    drw.line([12, 10, 52, 50], fill=_rgba("#B8C4D4"), width=3)
    drw.line([52, 10, 12, 50], fill=_rgba("#9AA7BA"), width=3)
    drw.line([12, 10, 52, 50], fill=_rgba("#EEF4FA"), width=1)
    # Hilts
    _shade_rect(drw, 9, 46, 16, 53, "#D9A844", "#F8D87A", "#8B601D")
    _shade_rect(drw, 47, 46, 54, 53, "#D9A844", "#F8D87A", "#8B601D")
    # Heater shield
    pts = [(18, 16), (46, 16), (45, 37), (32, 53), (19, 37)]
    drw.polygon(pts, fill=_rgba("#2D567D"))
    drw.polygon([(20, 18), (44, 18), (43, 36), (32, 50), (21, 36)], outline=_rgba("#DFB14B"), width=2)
    drw.polygon([(32, 23), (26, 33), (32, 43), (38, 33)], fill=_rgba("#F4CF6C"))
    return _add_pixel_outline(im)


def generate_pigeon_sheet(out_path: pathlib.Path) -> None:
    """192x96 RGBA = 4x2 grid of 48x48 crisp pixel Windbell dove/pigeon frames.

    Row 0: ground idle / peck / step cycle (all facing right; shader flip_h handles left).
    Row 1: aerial wing-flap cycle (4 wing heights facing right).
    """
    sheet = Image.new("RGBA", (192, 96), (0, 0, 0, 0))

    def _draw_pigeon(mode: str, step: int) -> Image.Image:
        im, drw = _new(48, 48)
        foot_y = 43
        if mode == "ground":
            bob = -1 if step == 2 else 0
            head_dx = 3 if step == 1 else (1 if step == 3 else 0)
            head_dy = 7 if step == 1 else (3 if step == 3 else bob)
            # Ground legs
            drw.line([21, 36, 20 if step != 2 else 17, foot_y], fill=_rgba("#C76A4D"), width=2)
            drw.line([27, 36, 28 if step != 2 else 31, foot_y], fill=_rgba("#C76A4D"), width=2)
            # Tail
            drw.polygon([(11, 29 + bob), (19, 27 + bob), (17, 34 + bob), (9, 33 + bob)], fill=_rgba("#6D7E94"))
            # Plump dove body
            drw.ellipse([15, 22 + bob, 33, 37 + bob], fill=_rgba("#CBD6E2"))
            drw.ellipse([17, 23 + bob, 32, 34 + bob], fill=_rgba("#EFF4FA"))
            # Folded wing
            drw.ellipse([17, 24 + bob, 29, 34 + bob], fill=_rgba("#98ACC4"))
            drw.line([18, 27 + bob, 27, 27 + bob], fill=_rgba("#E7EFF7"))
        else:
            # Aerial flapping frames: wings high, wings mid-up, wings down, wings glide
            bob_list = [-3, -1, 1, -2]
            bob = bob_list[step]
            head_dx, head_dy = 2, bob - 1
            # Tucked flight feet
            drw.line([20, 34 + bob, 16, 39 + bob], fill=_rgba("#C76A4D"), width=2)
            drw.line([24, 34 + bob, 20, 40 + bob], fill=_rgba("#C76A4D"), width=2)
            # Tail fanned
            drw.polygon([(8, 27 + bob), (18, 26 + bob), (16, 34 + bob), (7, 32 + bob)], fill=_rgba("#6D7E94"))
            # Body
            drw.ellipse([15, 22 + bob, 33, 36 + bob], fill=_rgba("#CBD6E2"))
            drw.ellipse([17, 23 + bob, 32, 33 + bob], fill=_rgba("#EFF4FA"))
            if step == 0:  # Wings high up
                drw.polygon([(17, 23 + bob), (10, 6), (27, 10), (27, 25 + bob)], fill=_rgba("#8CA0B8"))
                drw.polygon([(18, 23 + bob), (13, 9), (25, 13), (25, 24 + bob)], fill=_rgba("#E2ECF6"))
            elif step == 1:  # Wings mid-level
                drw.polygon([(17, 24 + bob), (9, 14), (28, 16), (26, 26 + bob)], fill=_rgba("#8CA0B8"))
                drw.polygon([(18, 24 + bob), (12, 16), (25, 18), (24, 25 + bob)], fill=_rgba("#DCE6F2"))
            elif step == 2:  # Wings swept down
                drw.polygon([(17, 27 + bob), (12, 42), (28, 39), (27, 26 + bob)], fill=_rgba("#7E93AC"))
                drw.polygon([(18, 27 + bob), (15, 39), (26, 36), (25, 27 + bob)], fill=_rgba("#CBD9E8"))
            else:  # Glide spread
                drw.polygon([(16, 23 + bob), (12, 11), (29, 14), (27, 26 + bob)], fill=_rgba("#90A5BE"))
                drw.polygon([(18, 23 + bob), (15, 13), (26, 16), (25, 25 + bob)], fill=_rgba("#E7F0F9"))

        hx, hy = 29 + head_dx, 17 + head_dy
        drw.ellipse([hx - 5, hy - 5, hx + 6, hy + 5], fill=_rgba("#EDF2F8"))
        drw.rectangle([hx + 2, hy - 2, hx + 3, hy - 1], fill=_rgba("#1D1B1A"))
        drw.polygon([(hx + 6, hy - 1), (hx + 10, hy), (hx + 6, hy + 2)], fill=_rgba("#E3A342"))
        return _add_pixel_outline(im)

    for col in range(4):
        sheet.paste(_draw_pigeon("ground", col), (col * 48, 0))
        sheet.paste(_draw_pigeon("flap", col), (col * 48, 48))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG")


PROP_GENERATORS: dict[str, Callable[[], Image.Image]] = {
    "prop_sign_tavern": prop_sign_tavern,
    "prop_sign_forge": prop_sign_forge,
    "prop_sign_bakery": prop_sign_bakery,
    "prop_sign_alchemy": prop_sign_alchemy,
    "prop_lantern_warm": prop_lantern_warm,
    "prop_flower_box": prop_flower_box,
    "prop_potted_plant": prop_potted_plant,
    "prop_food_feast": prop_food_feast,
    "prop_beer_mugs": prop_beer_mugs,
    "prop_hearth_fire_sheet": prop_hearth_fire_sheet,
    "prop_tree_canopy": prop_tree_canopy,
    "prop_shrub_flowers": prop_shrub_flowers,
    "prop_hanging_herbs": prop_hanging_herbs,
    "prop_pennant_banner": prop_pennant_banner,
    "prop_wall_shield": prop_wall_shield,
}


def generate_all_props(out_dir: pathlib.Path, keys: list[str]) -> dict[str, tuple[int, int]]:
    out_dir.mkdir(parents=True, exist_ok=True)
    sizes: dict[str, tuple[int, int]] = {}
    for key in keys:
        if key not in PROP_GENERATORS:
            raise KeyError(f"Missing prop generator for key: {key}")
        im = PROP_GENERATORS[key]()
        im.save(out_dir / f"{key}.png", format="PNG")
        sizes[key] = im.size
    return sizes
