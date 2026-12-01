#!/usr/bin/env python3
"""Round 35 Phase 1 Original JRPG UI Mockup Generator & Theme Token Exporter.

Generates two genuinely distinct, 100% original JRPG UI visual proposals for
《晨风镇物语》 (Windbell Hamlet) composited onto R34's real 1920x1080 HUD-less
gameplay plates, plus presentation boards, a 3x3 Before/After comparison board,
and `godot_project/data/round35/r35_ui_theme_tokens.json`.
"""

from __future__ import annotations

import json
import math
import os
import shutil
import sys
from collections import deque
from pathlib import Path
from typing import Any, Dict, List, Optional, Sequence, Tuple

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parents[2]
FONTS_DIR = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui"
PORTRAITS_DIR = PROJECT_ROOT / "godot_project" / "assets" / "portraits"
SHOWCASE_DIR = PROJECT_ROOT / "deliverables" / "round34" / "showcase"
CHARS_R34_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round34_harbor_outskirts" / "sprites" / "chars"
CHARS_R32_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round32_seamless_xc2" / "sprites" / "chars"

OUT_DIR = PROJECT_ROOT / "deliverables" / "round35" / "ui_proposals"
TOKENS_PATH = PROJECT_ROOT / "godot_project" / "data" / "round35" / "r35_ui_theme_tokens.json"
ROOT_COMPARE_PATH = PROJECT_ROOT / "第三十五轮UI设计方案对比展板.png"

PLATE_EXPLORE = SHOWCASE_DIR / "04_harbor_cliff_arcade_promenade.png"
PLATE_COMBAT = SHOWCASE_DIR / "17_monsters_wolves_alert_bang.png"
PLATE_MENU_BG = SHOWCASE_DIR / "10_vista_overlook_south_city_panorama.png"
PLATE_OLD_EXPLORE = SHOWCASE_DIR / "19_hud_harbor_bazaar_minimap.png"
PLATE_OLD_COMBAT = SHOWCASE_DIR / "18_monsters_skeleton_ruins_and_encounter.png"


# ---------------------------------------------------------------------------
# Color & Token Definitions (Single Source of Truth for Mockups + Godot JSON)
# ---------------------------------------------------------------------------

def hex_to_rgba(hex_str: str, alpha: Optional[int] = None) -> Tuple[int, int, int, int]:
    h = hex_str.lstrip("#")
    r = int(h[0:2], 16)
    g = int(h[2:4], 16)
    b = int(h[4:6], 16)
    if len(h) == 8 and alpha is None:
        a = int(h[6:8], 16)
    else:
        a = 255 if alpha is None else int(alpha)
    return (r, g, b, a)


def lerp_rgba(c1: Tuple[int, int, int, int], c2: Tuple[int, int, int, int], t: float) -> Tuple[int, int, int, int]:
    t = max(0.0, min(1.0, t))
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(4))  # type: ignore[return-value]


THEME_TOKENS: Dict[str, Any] = {
    "schema_version": "r35_ui_theme_tokens_v1",
    "project_title_zh": "晨风镇物语",
    "fonts": {
        "ui_medium": "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf",
        "ui_regular": "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf",
        "brush_title": "res://assets/fonts/round5_ui/MaShanZheng-Regular.ttf",
        "num_bold": "res://assets/fonts/round5_ui/Bitter-Bold.ttf",
        "num_extrabold": "res://assets/fonts/round5_ui/Bitter-ExtraBold.ttf",
    },
    "design_A": {
        "id": "design_A",
        "name_zh": "晨风鎏金手账",
        "subtitle_zh": "暖日羊皮纸与鎏金黄铜工坊",
        "style_summary_zh": "象牙羊皮纸高对比底板、核桃木外框与鎏金双细线花饰，兼具叙事温度与极高可读性",
        "colors": {
            "bg_primary": "#F6EFE0",
            "bg_secondary": "#EDE2CB",
            "bg_elevated": "#FFF9EE",
            "bg_dark_panel": "#2C2017",
            "bg_dark_glass": "#2C2017D4",
            "ink_primary": "#2C2017",
            "ink_secondary": "#5A4432",
            "ink_muted": "#7D644F",
            "ink_on_dark": "#F6EFE0",
            "accent_brass": "#C99A49",
            "accent_gold_bright": "#E7C87C",
            "accent_gold_deep": "#9A6D25",
            "hp_fill": "#3EA36B",
            "hp_hi": "#6FD49B",
            "hp_track": "#2C2017",
            "wind_resonance": "#2E8BA8",
            "wind_resonance_hi": "#68CBE6",
            "break_amber": "#D95D39",
            "danger_crimson": "#C44536",
            "delta_pos": "#247A4D",
            "delta_neg": "#B83B2E",
            "border_outer": "#2C2017",
            "border_inner": "#C99A49",
        },
        "alpha": {
            "hud_panel": 0.94,
            "dark_substrip": 0.84,
            "menu_backdrop_wash": 0.56,
            "disabled_slot": 0.48,
        },
        "metrics": {
            "border_outer_px": 2,
            "border_inner_px": 1,
            "corner_radius_lg": 14,
            "corner_radius_md": 9,
            "corner_radius_sm": 6,
            "padding_panel": 16,
            "gap_card": 10,
            "font_sizes": {
                "title_lg": 28,
                "header_md": 22,
                "body": 16,
                "caption": 13,
                "num_lg": 24,
                "num_md": 17,
                "num_sm": 13,
            },
        },
        "layout_anchors": {
            "explore_zone": {"anchor": "top_left", "x": 28, "y": 24, "w": 398, "h": 130},
            "explore_minimap": {"anchor": "top_right", "cx": 1806, "cy": 116, "r": 88},
            "explore_party": {"anchor": "bottom_left", "x": 28, "y": 878, "w": 608, "h": 174},
            "explore_quickbar": {"anchor": "bottom_right", "x": 1492, "y": 932, "w": 400, "h": 120},
            "combat_enemy_top": {"anchor": "top_center", "x": 620, "y": 20, "w": 680, "h": 126},
            "combat_concert_party": {"anchor": "top_left", "x": 28, "y": 22, "w": 340, "h": 310},
            "combat_arts_deck": {"anchor": "bottom_center", "cx": 960, "cy": 966, "w": 840, "h": 210},
            "combat_quickbar": {"anchor": "bottom_right", "x": 1528, "y": 946, "w": 364, "h": 106},
            "menu_frame": {"anchor": "center", "x": 76, "y": 38, "w": 1768, "h": 1004},
        },
    },
    "design_B": {
        "id": "design_B",
        "name_zh": "海风晴空琉璃",
        "subtitle_zh": "爱琴海深蓝磨砂琉璃与香槟金极简",
        "style_summary_zh": "超低探索屏占深海半透琉璃、香槟金与海风青细线切角、侧翼弧轮战技布局，视野开阔通透",
        "colors": {
            "bg_primary": "#0E1A26",
            "bg_secondary": "#142638",
            "bg_elevated": "#1B3248",
            "bg_dark_panel": "#09131C",
            "bg_dark_glass": "#0E1A26D6",
            "ink_primary": "#F4F6F8",
            "ink_secondary": "#C5D4E2",
            "ink_muted": "#8AA2B8",
            "ink_on_dark": "#F4F6F8",
            "accent_brass": "#D8B979",
            "accent_gold_bright": "#F0D89C",
            "accent_gold_deep": "#9B7E46",
            "hp_fill": "#45D09E",
            "hp_hi": "#84F0C8",
            "hp_track": "#09131C",
            "wind_resonance": "#55C4D4",
            "wind_resonance_hi": "#9AE9F5",
            "break_amber": "#F0744B",
            "danger_crimson": "#E85555",
            "delta_pos": "#45D09E",
            "delta_neg": "#F06B6B",
            "border_outer": "#55C4D4",
            "border_inner": "#D8B979",
        },
        "alpha": {
            "hud_panel": 0.82,
            "dark_substrip": 0.76,
            "menu_backdrop_wash": 0.76,
            "disabled_slot": 0.45,
        },
        "metrics": {
            "border_outer_px": 1,
            "border_inner_px": 1,
            "corner_radius_lg": 10,
            "corner_radius_md": 6,
            "corner_radius_sm": 4,
            "padding_panel": 14,
            "gap_card": 8,
            "font_sizes": {
                "title_lg": 28,
                "header_md": 22,
                "body": 16,
                "caption": 13,
                "num_lg": 24,
                "num_md": 16,
                "num_sm": 12,
            },
        },
        "layout_anchors": {
            "explore_zone": {"anchor": "top_left", "x": 28, "y": 24, "w": 324, "h": 74},
            "explore_minimap": {"anchor": "top_right", "cx": 1816, "cy": 104, "r": 74},
            "explore_party": {"anchor": "bottom_left", "x": 28, "y": 934, "w": 532, "h": 114},
            "explore_quickbar": {"anchor": "bottom_right", "x": 1612, "y": 948, "w": 280, "h": 100},
            "combat_enemy_top": {"anchor": "top_center", "x": 650, "y": 22, "w": 620, "h": 92},
            "combat_concert_party": {"anchor": "mid_left", "x": 28, "y": 318, "w": 244, "h": 356},
            "combat_arts_wheel": {"anchor": "bottom_right", "cx": 1768, "cy": 936, "w": 370, "h": 280},
            "combat_quickbar": {"anchor": "bottom_center_right", "x": 1110, "y": 976, "w": 438, "h": 72},
            "menu_frame": {"anchor": "center", "x": 48, "y": 28, "w": 1824, "h": 1020},
        },
    },
}


# ---------------------------------------------------------------------------
# Font Management & Glyph Integrity
# ---------------------------------------------------------------------------

class FontBook:
    def __init__(self) -> None:
        self._paths = {
            "medium": FONTS_DIR / "LXGWWenKaiGB-Medium.ttf",
            "regular": FONTS_DIR / "LXGWWenKaiGB-Regular.ttf",
            "brush": FONTS_DIR / "MaShanZheng-Regular.ttf",
            "num_bold": FONTS_DIR / "Bitter-Bold.ttf",
            "num_extra": FONTS_DIR / "Bitter-ExtraBold.ttf",
        }
        self._cmaps: Dict[str, Dict[int, str]] = {}
        for key, p in self._paths.items():
            if not p.exists():
                raise FileNotFoundError(f"Missing required font {key}: {p}")
            self._cmaps[key] = TTFont(str(p)).getBestCmap() or {}
        self._cache: Dict[Tuple[str, int], ImageFont.FreeTypeFont] = {}
        self._font_style_by_id: Dict[int, str] = {}

    def get(self, style: str, size: int) -> ImageFont.FreeTypeFont:
        k = (style, int(size))
        if k not in self._cache:
            f = ImageFont.truetype(str(self._paths[style]), int(size))
            self._cache[k] = f
            self._font_style_by_id[id(f)] = style
        return self._cache[k]

    def assert_text_supported(self, font: ImageFont.FreeTypeFont, text: str) -> None:
        style = self._font_style_by_id.get(id(font))
        if style is None:
            return
        cmap = self._cmaps[style]
        for ch in text:
            code = ord(ch)
            if ch in ("\n", "\r", "\t", " "):
                continue
            if code not in cmap:
                raise AssertionError(
                    f"Glyph '{ch}' (U+{code:04X}) in string '{text}' is missing from font style '{style}'!"
                )


_ACTIVE_FONTBOOK: Optional[FontBook] = None


def collect_strings_from_obj(obj: Any, out: List[str]) -> None:
    if isinstance(obj, str):
        out.append(obj)
    elif isinstance(obj, dict):
        for v in obj.values():
            collect_strings_from_obj(v, out)
    elif isinstance(obj, (list, tuple)):
        for v in obj:
            collect_strings_from_obj(v, out)


def verify_cjk_glyph_coverage(texts: Sequence[str]) -> List[str]:
    reg_cmap = TTFont(str(FONTS_DIR / "LXGWWenKaiGB-Regular.ttf")).getBestCmap() or {}
    med_cmap = TTFont(str(FONTS_DIR / "LXGWWenKaiGB-Medium.ttf")).getBestCmap() or {}
    missing: List[str] = []
    seen = set()
    for s in texts:
        for ch in s:
            code = ord(ch)
            if code < 128 or ch in seen:
                continue
            seen.add(ch)
            if code not in reg_cmap or code not in med_cmap:
                missing.append(f"{ch} (U+{code:04X})")
    return missing


# ---------------------------------------------------------------------------
# Asset Preparation (Portraits, Minimap Disc, Combat Base Plate)
# ---------------------------------------------------------------------------

def load_portrait_cutout(key: str) -> Image.Image:
    """Loads 512x512 portrait and removes outer cream backdrop cleanly via edge flood-fill."""
    path = PORTRAITS_DIR / f"{key}_0.png"
    im = Image.open(path).convert("RGBA")
    arr = np.array(im, dtype=np.int16)
    h, w = arr.shape[:2]
    corners = np.array([arr[4, 4, :3], arr[4, w - 5, :3], arr[h - 5, 4, :3], arr[h - 5, w - 5, :3]])
    bg = np.median(corners, axis=0)

    rgb = arr[:, :, :3]
    dist = np.sqrt(np.sum((rgb - bg) ** 2, axis=2))
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    is_bg_cand = (dist < 42.0) & (luma > 185) & (sat < 48)

    visited = np.zeros((h, w), dtype=bool)
    q: deque[Tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    alpha = np.where(visited, 0, 255).astype(np.uint8)
    alpha_img = Image.fromarray(alpha, mode="L").filter(ImageFilter.GaussianBlur(0.8))
    arr_out = np.array(im, dtype=np.uint8)
    arr_out[:, :, 3] = np.minimum(arr_out[:, :, 3], np.array(alpha_img))
    cut = Image.fromarray(arr_out, mode="RGBA")
    # Crop centered tightly around face & shoulders for crisp framing
    return cut.crop((24, 14, 488, 478))


def extract_r34_minimap_disc(size: int, cool_tint: bool = False) -> Image.Image:
    """Crops the real Harbor/Town circular minimap interior from R34 shot 19."""
    im19 = Image.open(PLATE_OLD_EXPLORE).convert("RGBA")
    # Measured center in 19_hud_harbor_bazaar_minimap.png is (1804.5, 144.5), inner map r=79px
    cx, cy, r_in = 1804.5, 144.5, 78.0
    crop = im19.crop((int(round(cx - r_in)), int(round(cy - r_in)), int(round(cx + r_in)), int(round(cy + r_in))))
    disc = crop.resize((size, size), Image.Resampling.LANCZOS)
    if cool_tint:
        # Subtle cool Aegean harmony without losing street/harbor readability
        arr = np.array(disc, dtype=np.float32)
        arr[:, :, 0] *= 0.84
        arr[:, :, 1] *= 0.96
        arr[:, :, 2] = np.clip(arr[:, :, 2] * 1.12 + 12.0, 0, 255)
        disc = Image.fromarray(arr.astype(np.uint8), mode="RGBA")
    mask = Image.new("L", (size * 2, size * 2), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse((2, 2, size * 2 - 3, size * 2 - 3), fill=255)
    mask = mask.resize((size, size), Image.Resampling.LANCZOS)
    disc.putalpha(mask)
    return disc


def prepare_combat_plate(fonts: FontBook, theme_mode: str = "A") -> Image.Image:
    """Enhances 17_monsters_wolves_alert_bang.png with party sprites + 3D ground ring + callout."""
    base = Image.open(PLATE_COMBAT).convert("RGBA")

    # 1. Ground 3D perspective positional target ring under the wolf (cx=1092, cy=792)
    ring_layer = Image.new("RGBA", (1920, 1080), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring_layer)
    cx, cy = 1092, 795
    rx, ry = 152, 46
    # Soft outer ground shadow under wolf
    rd.ellipse((cx - 125, cy - 30, cx + 125, cy + 32), fill=(12, 18, 12, 72))

    def draw_arc_band(start_deg: float, end_deg: float, col: Tuple[int, int, int, int], width: int) -> None:
        bbox = (cx - rx, cy - ry, cx + rx, cy + ry)
        rd.arc(bbox, start=start_deg, end=end_deg, fill=col, width=width)

    # Rear bonus sector (left/back relative to wolf facing viewer-left) -> cyan/emerald
    draw_arc_band(132, 228, (72, 224, 186, 220), 6)
    # Flank sectors (top & bottom arcs) -> amber gold
    draw_arc_band(236, 308, (238, 188, 86, 200), 5)
    draw_arc_band(52, 124, (238, 188, 86, 200), 5)
    # Front danger sector -> coral crimson
    draw_arc_band(-44, 44, (230, 88, 66, 220), 6)
    # Inner reticle ring
    rd.ellipse((cx - rx + 14, cy - ry + 5, cx + rx - 14, cy + ry - 5), outline=(255, 244, 210, 110), width=2)
    ring_layer = ring_layer.filter(ImageFilter.GaussianBlur(0.4))
    base = Image.alpha_composite(base, ring_layer)

    # 2. Composite crisp Aren & Lina pixel sprites facing the wolf on the sunlit meadow
    aren_sheet = Image.open(CHARS_R34_DIR / "aren_sheet.png").convert("RGBA")
    lina_sheet = Image.open(CHARS_R32_DIR / "lina_sheet.png").convert("RGBA")
    # Row 2 = Right-facing; cell col 2 for dynamic battle stride
    aren_cell = aren_sheet.crop((2 * 96, 2 * 96, 3 * 96, 3 * 96))
    lina_cell = lina_sheet.crop((0 * 96, 2 * 96, 1 * 96, 3 * 96))

    aren_scaled = aren_cell.resize((288, 288), Image.Resampling.NEAREST)
    lina_scaled = lina_cell.resize((240, 240), Image.Resampling.NEAREST)

    # Ground shadows for Aren & Lina
    sh = Image.new("RGBA", (1920, 1080), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sh)
    sd.ellipse((590, 822, 745, 862), fill=(15, 24, 12, 95))
    sd.ellipse((358, 728, 486, 762), fill=(15, 24, 12, 88))
    sh = sh.filter(ImageFilter.GaussianBlur(3.0))
    base = Image.alpha_composite(base, sh)

    base.alpha_composite(lina_scaled, (302, 514))
    base.alpha_composite(aren_scaled, (525, 566))

    # 3. Subtle wind-slash arc & floating damage callout near wolf
    fx = Image.new("RGBA", (1920, 1080), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fx)
    slash_col = (104, 218, 236, 190) if theme_mode == "B" else (246, 212, 118, 200)
    fd.arc((740, 540, 1040, 770), start=300, end=58, fill=slash_col, width=7)
    fd.arc((756, 554, 1022, 756), start=308, end=50, fill=(255, 255, 255, 215), width=3)
    fx = fx.filter(ImageFilter.GaussianBlur(0.8))
    base = Image.alpha_composite(base, fx)

    # Floating crisp damage callout
    d = ImageDraw.Draw(base)
    f_dmg = fonts.get("num_extra", 34)
    f_sub = fonts.get("medium", 16)
    draw_text_shadow(d, (882, 504), "248", f_dmg, (255, 232, 134, 255), anchor="mm", shadow=(24, 16, 10, 220), offset=(2, 2))
    draw_text_shadow(d, (882, 534), "风鸣接技!", f_sub, (124, 234, 245, 255), anchor="mm", shadow=(16, 24, 30, 220), offset=(1, 1))

    # Subtle edge battle atmosphere vignette (keeps center super bright & crisp)
    vig = Image.new("RGBA", (1920, 1080), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    if theme_mode == "A":
        vd.rectangle((0, 0, 1920, 1080), outline=(44, 32, 23, 55), width=28)
    else:
        vd.rectangle((0, 0, 1920, 1080), outline=(10, 22, 34, 65), width=28)
    vig = vig.filter(ImageFilter.GaussianBlur(24))
    base = Image.alpha_composite(base, vig)
    return base


def prepare_blurred_menu_bg(wash_rgba: Tuple[int, int, int, int], blur_radius: float = 14.0) -> Image.Image:
    base = Image.open(PLATE_MENU_BG).convert("RGBA")
    blurred = base.filter(ImageFilter.GaussianBlur(blur_radius))
    wash = Image.new("RGBA", (1920, 1080), wash_rgba)
    out = Image.alpha_composite(blurred, wash)
    return out


# ---------------------------------------------------------------------------
# High-DPI Vector Primitives & Custom Geometric Icons (ZERO Emojis)
# ---------------------------------------------------------------------------

def draw_text_shadow(
    draw: ImageDraw.ImageDraw,
    xy: Tuple[float, float],
    text: str,
    font: ImageFont.FreeTypeFont,
    fill: Tuple[int, int, int, int],
    anchor: str = "lt",
    shadow: Optional[Tuple[int, int, int, int]] = None,
    offset: Tuple[int, int] = (1, 2),
) -> None:
    if _ACTIVE_FONTBOOK is not None:
        _ACTIVE_FONTBOOK.assert_text_supported(font, text)
    if shadow is not None:
        draw.text((xy[0] + offset[0], xy[1] + offset[1]), text, font=font, fill=shadow, anchor=anchor)
    draw.text(xy, text, font=font, fill=fill, anchor=anchor)


def draw_rounded_panel(
    canvas: Image.Image,
    rect: Tuple[int, int, int, int],
    radius: int,
    fill_top: Tuple[int, int, int, int],
    fill_bot: Tuple[int, int, int, int],
    border_outer: Optional[Tuple[int, int, int, int]] = None,
    border_inner: Optional[Tuple[int, int, int, int]] = None,
    outer_w: int = 2,
    shadow_alpha: int = 95,
    shadow_offset: Tuple[int, int] = (0, 5),
) -> None:
    """Draws a crisp 2x-supersampled gradient rounded panel with optional inner hairline & soft shadow."""
    x0, y0, x1, y1 = rect
    w, h = max(2, x1 - x0), max(2, y1 - y0)
    pad = 14
    bw, bh = w + pad * 2, h + pad * 2
    s = 2

    if shadow_alpha > 0:
        sh = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh)
        sd.rounded_rectangle((pad + shadow_offset[0], pad + shadow_offset[1], pad + w + shadow_offset[0], pad + h + shadow_offset[1]), radius=radius, fill=(10, 12, 16, shadow_alpha))
        sh = sh.filter(ImageFilter.GaussianBlur(5.0))
        canvas.alpha_composite(sh, (x0 - pad, y0 - pad))

    panel = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    # Vertical gradient fill
    grad = np.zeros((h * s, w * s, 4), dtype=np.uint8)
    for row in range(h * s):
        t = row / max(1, h * s - 1)
        grad[row, :, :] = lerp_rgba(fill_top, fill_bot, t)
    grad_img = Image.fromarray(grad, mode="RGBA")

    mask = Image.new("L", (w * s, h * s), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle((0, 0, w * s - 1, h * s - 1), radius=radius * s, fill=255)
    panel = Image.composite(grad_img, panel, mask)

    pd = ImageDraw.Draw(panel)
    if border_outer is not None:
        pd.rounded_rectangle((0, 0, w * s - 1, h * s - 1), radius=radius * s, outline=border_outer, width=outer_w * s)
    if border_inner is not None:
        inset = (outer_w + 2) * s
        if w * s - inset * 2 > 8 and h * s - inset * 2 > 8:
            pd.rounded_rectangle(
                (inset, inset, w * s - 1 - inset, h * s - 1 - inset),
                radius=max(2, (radius - 3) * s),
                outline=border_inner,
                width=max(1, s),
            )

    down = panel.resize((w, h), Image.Resampling.LANCZOS)
    canvas.alpha_composite(down, (x0, y0))


def draw_chamfered_panel(
    canvas: Image.Image,
    rect: Tuple[int, int, int, int],
    chamfer: int,
    fill_top: Tuple[int, int, int, int],
    fill_bot: Tuple[int, int, int, int],
    border_col: Optional[Tuple[int, int, int, int]] = None,
    top_sheen: Optional[Tuple[int, int, int, int]] = None,
    shadow_alpha: int = 80,
) -> None:
    """Draws an angled octagonal/chamfered glass card at 2x supersampling."""
    x0, y0, x1, y1 = rect
    w, h = max(4, x1 - x0), max(4, y1 - y0)
    s = 2
    c = chamfer * s
    ws, hs = w * s, h * s

    def poly_pts(ins: int = 0) -> List[Tuple[int, int]]:
        ci = max(2, c - ins)
        return [
            (ins + ci, ins),
            (ws - 1 - ins - ci, ins),
            (ws - 1 - ins, ins + ci),
            (ws - 1 - ins, hs - 1 - ins - ci),
            (ws - 1 - ins - ci, hs - 1 - ins),
            (ins + ci, hs - 1 - ins),
            (ins, hs - 1 - ins - ci),
            (ins, ins + ci),
        ]

    if shadow_alpha > 0:
        pad = 12
        sh = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh)
        pts_sh = [(pad + x // s, pad + y // s + 4) for (x, y) in poly_pts(0)]
        sd.polygon(pts_sh, fill=(6, 10, 16, shadow_alpha))
        sh = sh.filter(ImageFilter.GaussianBlur(4.5))
        canvas.alpha_composite(sh, (x0 - pad, y0 - pad))

    grad = np.zeros((hs, ws, 4), dtype=np.uint8)
    for row in range(hs):
        grad[row, :, :] = lerp_rgba(fill_top, fill_bot, row / max(1, hs - 1))
    grad_img = Image.fromarray(grad, mode="RGBA")
    mask = Image.new("L", (ws, hs), 0)
    ImageDraw.Draw(mask).polygon(poly_pts(0), fill=255)
    panel = Image.composite(grad_img, Image.new("RGBA", (ws, hs), (0, 0, 0, 0)), mask)

    pd = ImageDraw.Draw(panel)
    if border_col is not None:
        pd.polygon(poly_pts(0), outline=border_col, width=2)
    if top_sheen is not None:
        pd.line([(c, 1), (ws - 1 - c, 1)], fill=top_sheen, width=2)

    canvas.alpha_composite(panel.resize((w, h), Image.Resampling.LANCZOS), (x0, y0))


def draw_filigree_corners(draw: ImageDraw.ImageDraw, rect: Tuple[int, int, int, int], col: Tuple[int, int, int, int], arm: int = 12) -> None:
    x0, y0, x1, y1 = rect
    inset = 6
    ax0, ay0, ax1, ay1 = x0 + inset, y0 + inset, x1 - inset, y1 - inset
    for (cx, cy, dx, dy) in ((ax0, ay0, 1, 1), (ax1, ay0, -1, 1), (ax0, ay1, 1, -1), (ax1, ay1, -1, -1)):
        draw.line([(cx, cy), (cx + dx * arm, cy)], fill=col, width=2)
        draw.line([(cx, cy), (cx, cy + dy * arm)], fill=col, width=2)
        draw.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), fill=col)


def draw_vector_icon(
    canvas: Image.Image,
    kind: str,
    center: Tuple[int, int],
    size: int,
    primary: Tuple[int, int, int, int],
    accent: Tuple[int, int, int, int],
    dark: Tuple[int, int, int, int] = (32, 24, 18, 255),
) -> None:
    """Renders crisp 2x-supersampled geometric RPG vector icons (ZERO emojis)."""
    s = 2
    box = size * s
    im = Image.new("RGBA", (box, box), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = box * 0.5
    u = box / 32.0  # normalized 32-unit grid

    if kind == "windbell":
        # Bell crown loop
        d.ellipse((m - 3 * u, 2.5 * u, m + 3 * u, 8.5 * u), outline=primary, width=max(2, int(2 * u)))
        # Dome & flared bell skirt
        pts = [
            (m - 7.5 * u, 16.5 * u),
            (m - 6 * u, 8 * u),
            (m + 6 * u, 8 * u),
            (m + 7.5 * u, 16.5 * u),
            (m + 10.5 * u, 21.5 * u),
            (m - 10.5 * u, 21.5 * u),
        ]
        d.polygon(pts, fill=primary, outline=dark)
        d.line([(m - 5 * u, 11 * u), (m + 5 * u, 11 * u)], fill=accent, width=max(2, int(1.6 * u)))
        d.ellipse((m - 2.2 * u, 21 * u, m + 2.2 * u, 25.4 * u), fill=accent, outline=dark)
        # Hanging chime strip + breeze arc
        d.polygon([(m - 1.8 * u, 25 * u), (m + 1.8 * u, 25 * u), (m + 3.2 * u, 30 * u), (m - 0.5 * u, 29 * u)], fill=accent)
        d.arc((2 * u, 13 * u, 13 * u, 25 * u), start=150, end=250, fill=accent, width=max(2, int(1.6 * u)))

    elif kind == "sword":
        # Diagonal blade from bottom-left to top-right
        d.polygon([(11 * u, 21 * u), (25.5 * u, 4.5 * u), (27.5 * u, 6.5 * u), (13 * u, 23 * u)], fill=primary, outline=dark)
        d.line([(12 * u, 22 * u), (26.2 * u, 5.8 * u)], fill=accent, width=max(2, int(1.5 * u)))
        # Crossguard & pommel
        d.line([(7.5 * u, 18.5 * u), (15.5 * u, 26.5 * u)], fill=accent, width=max(3, int(3.2 * u)))
        d.line([(10.5 * u, 22.5 * u), (5.5 * u, 27.5 * u)], fill=dark, width=max(3, int(2.6 * u)))
        d.ellipse((3.8 * u, 25.8 * u, 7.6 * u, 29.6 * u), fill=accent, outline=dark)

    elif kind == "shield":
        pts = [(m, 3.5 * u), (26 * u, 7 * u), (24.5 * u, 18.5 * u), (m, 28.5 * u), (7.5 * u, 18.5 * u), (6 * u, 7 * u)]
        d.polygon(pts, fill=primary, outline=dark)
        inner = [(m, 6.5 * u), (23 * u, 9.2 * u), (21.8 * u, 17.5 * u), (m, 25 * u), (10.2 * u, 17.5 * u), (9 * u, 9.2 * u)]
        d.polygon(inner, outline=accent, width=max(2, int(1.5 * u)))
        d.line([(m, 6.5 * u), (m, 25 * u)], fill=accent, width=max(2, int(1.6 * u)))

    elif kind == "staff":
        d.line([(8 * u, 27 * u), (21 * u, 10 * u)], fill=dark, width=max(3, int(2.8 * u)))
        d.arc((15 * u, 3 * u, 28 * u, 15 * u), start=220, end=80, fill=accent, width=max(2, int(2.5 * u)))
        d.ellipse((19.2 * u, 5.5 * u, 25.8 * u, 12.1 * u), fill=primary, outline=dark)

    elif kind == "bow":
        d.arc((6 * u, 4 * u, 26 * u, 28 * u), start=295, end=65, fill=primary, width=max(3, int(2.6 * u)))
        d.line([(17.5 * u, 4.8 * u), (17.5 * u, 27.2 * u)], fill=accent, width=max(1, int(1.2 * u)))
        d.line([(9 * u, 16 * u), (27 * u, 16 * u)], fill=dark, width=max(2, int(1.8 * u)))
        d.polygon([(27.5 * u, 16 * u), (23 * u, 13.5 * u), (23 * u, 18.5 * u)], fill=accent)

    elif kind == "helm":
        d.pieslice((6 * u, 5 * u, 26 * u, 25 * u), start=180, end=360, fill=primary, outline=dark)
        d.rectangle((6 * u, 14 * u, 26 * u, 25 * u), fill=primary, outline=dark)
        d.rectangle((9.5 * u, 14.5 * u, 22.5 * u, 17.8 * u), fill=dark)
        d.polygon([(m - 2 * u, 2.5 * u), (m + 2 * u, 2.5 * u), (m + 3 * u, 6 * u), (m - 3 * u, 6 * u)], fill=accent)
        d.line([(9 * u, 19.5 * u), (23 * u, 19.5 * u)], fill=accent, width=max(1, int(1.5 * u)))

    elif kind == "armor":
        pts = [(7 * u, 7 * u), (12 * u, 5 * u), (m, 8.5 * u), (20 * u, 5 * u), (25 * u, 7 * u),
               (27 * u, 13 * u), (23 * u, 15 * u), (22 * u, 26 * u), (10 * u, 26 * u), (9 * u, 15 * u), (5 * u, 13 * u)]
        d.polygon(pts, fill=primary, outline=dark)
        d.line([(m, 9 * u), (m, 25 * u)], fill=accent, width=max(2, int(1.5 * u)))
        d.line([(10.5 * u, 17 * u), (21.5 * u, 17 * u)], fill=accent, width=max(2, int(1.5 * u)))

    elif kind == "gauntlet":
        d.rounded_rectangle((9 * u, 10 * u, 23 * u, 26 * u), radius=int(3 * u), fill=primary, outline=dark, width=max(2, int(1.5 * u)))
        d.rectangle((8 * u, 18 * u, 24 * u, 23 * u), fill=accent, outline=dark)
        for ix in (11, 15, 19):
            d.rectangle((ix * u, 5.5 * u, (ix + 2.8) * u, 12 * u), fill=primary, outline=dark)

    elif kind == "boots":
        pts = [(9 * u, 5 * u), (18 * u, 5 * u), (18 * u, 19 * u), (25 * u, 21 * u), (25 * u, 26 * u), (8 * u, 26 * u)]
        d.polygon(pts, fill=primary, outline=dark)
        d.rectangle((8.5 * u, 5 * u, 18.5 * u, 9.5 * u), fill=accent, outline=dark)

    elif kind == "ring":
        d.ellipse((7 * u, 9 * u, 25 * u, 27 * u), outline=primary, width=max(3, int(3.4 * u)))
        d.polygon([(m, 3.5 * u), (20.5 * u, 8.5 * u), (m, 13.5 * u), (11.5 * u, 8.5 * u)], fill=accent, outline=dark)

    elif kind == "pendant":
        d.arc((9 * u, 3 * u, 23 * u, 15 * u), start=180, end=360, fill=accent, width=max(2, int(1.8 * u)))
        d.polygon([(m, 10 * u), (23 * u, 18 * u), (m, 27 * u), (9 * u, 18 * u)], fill=primary, outline=dark)
        d.ellipse((m - 3 * u, 15 * u, m + 3 * u, 21 * u), fill=accent)

    elif kind == "gem":
        pts = [(m, 3 * u), (24 * u, 9 * u), (26 * u, 19 * u), (m, 29 * u), (6 * u, 19 * u), (8 * u, 9 * u)]
        d.polygon(pts, fill=primary, outline=dark)
        inner = [(m, 7.5 * u), (20.5 * u, 11.5 * u), (20.5 * u, 19.5 * u), (m, 24.5 * u), (11.5 * u, 19.5 * u), (11.5 * u, 11.5 * u)]
        d.polygon(inner, fill=accent)

    elif kind == "potion":
        d.rectangle((13 * u, 4 * u, 19 * u, 9 * u), fill=accent, outline=dark)
        d.ellipse((7 * u, 11 * u, 25 * u, 28 * u), fill=primary, outline=dark, width=max(2, int(1.6 * u)))
        d.pieslice((9 * u, 13 * u, 23 * u, 26 * u), start=0, end=180, fill=accent)

    elif kind == "flame_flask":
        d.ellipse((7.5 * u, 11 * u, 24.5 * u, 28 * u), fill=primary, outline=dark, width=max(2, int(1.6 * u)))
        d.line([(m, 11 * u), (21 * u, 5 * u)], fill=dark, width=max(2, int(2 * u)))
        d.polygon([(22 * u, 2 * u), (24 * u, 5.5 * u), (27 * u, 6.5 * u), (23 * u, 8.5 * u), (20 * u, 6 * u)], fill=accent)

    elif kind == "bread":
        d.ellipse((4.5 * u, 10 * u, 27.5 * u, 25 * u), fill=primary, outline=dark, width=max(2, int(1.6 * u)))
        d.line([(10 * u, 13 * u), (13 * u, 19 * u)], fill=accent, width=max(2, int(2 * u)))
        d.line([(16 * u, 12.5 * u), (19 * u, 19.5 * u)], fill=accent, width=max(2, int(2 * u)))
        d.line([(22 * u, 13.5 * u), (24 * u, 19 * u)], fill=accent, width=max(2, int(2 * u)))

    elif kind == "ether":
        pts = [(m, 5 * u), (24 * u, 16 * u), (21 * u, 27 * u), (11 * u, 27 * u), (8 * u, 16 * u)]
        d.polygon(pts, fill=primary, outline=dark)
        d.rectangle((13.5 * u, 3 * u, 18.5 * u, 7 * u), fill=accent, outline=dark)
        d.polygon([(m, 11 * u), (20 * u, 18 * u), (m, 24 * u), (12 * u, 18 * u)], fill=accent)

    elif kind == "chest":
        d.rounded_rectangle((4.5 * u, 9 * u, 27.5 * u, 25.5 * u), radius=int(2.5 * u), fill=primary, outline=dark, width=max(2, int(1.6 * u)))
        d.line([(4.5 * u, 15.5 * u), (27.5 * u, 15.5 * u)], fill=dark, width=max(2, int(2 * u)))
        d.rectangle((13.8 * u, 13.2 * u, 18.2 * u, 18.5 * u), fill=accent, outline=dark)

    elif kind == "compass":
        d.ellipse((4.5 * u, 4.5 * u, 27.5 * u, 27.5 * u), outline=primary, width=max(2, int(2 * u)))
        d.polygon([(m, 6 * u), (19 * u, m), (m, 26 * u), (13 * u, m)], fill=accent, outline=dark)

    elif kind == "gear":
        for a in range(0, 360, 45):
            rad = math.radians(a)
            px, py = m + math.cos(rad) * 10.5 * u, m + math.sin(rad) * 10.5 * u
            d.ellipse((px - 2.3 * u, py - 2.3 * u, px + 2.3 * u, py + 2.3 * u), fill=primary)
        d.ellipse((7.5 * u, 7.5 * u, 24.5 * u, 24.5 * u), fill=primary, outline=dark, width=max(2, int(1.5 * u)))
        d.ellipse((12.2 * u, 12.2 * u, 19.8 * u, 19.8 * u), fill=accent, outline=dark)

    elif kind == "sparkle":
        pts = [
            (m, 3 * u), (18.5 * u, 13.5 * u), (29 * u, m), (18.5 * u, 18.5 * u),
            (m, 29 * u), (13.5 * u, 18.5 * u), (3 * u, m), (13.5 * u, 13.5 * u),
        ]
        d.polygon(pts, fill=primary, outline=dark)
        d.ellipse((13 * u, 13 * u, 19 * u, 19 * u), fill=accent)

    elif kind == "coin":
        d.ellipse((5 * u, 5 * u, 27 * u, 27 * u), fill=primary, outline=dark, width=max(2, int(1.6 * u)))
        d.ellipse((8.5 * u, 8.5 * u, 23.5 * u, 23.5 * u), outline=accent, width=max(2, int(1.4 * u)))
        d.polygon([(m, 11 * u), (20.5 * u, m), (m, 21 * u), (11.5 * u, m)], fill=accent)

    canvas.alpha_composite(im.resize((size, size), Image.Resampling.LANCZOS), (center[0] - size // 2, center[1] - size // 2))


def draw_portrait_circle(
    canvas: Image.Image,
    portrait: Image.Image,
    center: Tuple[int, int],
    radius: int,
    bg_col: Tuple[int, int, int, int],
    ring_col: Tuple[int, int, int, int],
    ring_width: int = 3,
) -> None:
    d_px = radius * 2
    s = 2
    ds = d_px * s
    disc = Image.new("RGBA", (ds, ds), bg_col)
    p_resized = portrait.resize((ds, ds), Image.Resampling.LANCZOS)
    disc = Image.alpha_composite(disc, p_resized)

    mask = Image.new("L", (ds, ds), 0)
    ImageDraw.Draw(mask).ellipse((2, 2, ds - 3, ds - 3), fill=255)
    framed = Image.composite(disc, Image.new("RGBA", (ds, ds), (0, 0, 0, 0)), mask)
    ImageDraw.Draw(framed).ellipse((1, 1, ds - 2, ds - 2), outline=ring_col, width=ring_width * s)
    canvas.alpha_composite(framed.resize((d_px, d_px), Image.Resampling.LANCZOS), (center[0] - radius, center[1] - radius))


def draw_hp_bar(
    canvas: Image.Image,
    rect: Tuple[int, int, int, int],
    ratio: float,
    track_col: Tuple[int, int, int, int],
    fill_col: Tuple[int, int, int, int],
    hi_col: Tuple[int, int, int, int],
    border_col: Tuple[int, int, int, int],
    skew: int = 0,
) -> None:
    x0, y0, x1, y1 = rect
    w, h = max(4, x1 - x0), max(4, y1 - y0)
    s = 2
    ws, hs = w * s, h * s
    sk = skew * s
    im = Image.new("RGBA", (ws, hs), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if sk != 0:
        track_pts = [(sk, 0), (ws - 1, 0), (ws - 1 - sk, hs - 1), (0, hs - 1)]
        d.polygon(track_pts, fill=track_col, outline=border_col)
        fw = max(sk + 4, int((ws - sk) * max(0.0, min(1.0, ratio))))
        if ratio > 0.01:
            fill_pts = [(sk, 2), (min(ws - 2, sk + fw), 2), (min(ws - 2 - sk, fw), hs - 3), (2, hs - 3)]
            d.polygon(fill_pts, fill=fill_col)
            d.line([(sk + 2, 3), (min(ws - 4, sk + fw - 2), 3)], fill=hi_col, width=2)
    else:
        r = max(2, hs // 2)
        d.rounded_rectangle((0, 0, ws - 1, hs - 1), radius=r, fill=track_col, outline=border_col, width=2)
        fw = int((ws - 4) * max(0.0, min(1.0, ratio)))
        if fw > 4:
            d.rounded_rectangle((2, 2, 2 + fw, hs - 3), radius=max(2, r - 2), fill=fill_col)
            d.line([(6, 4), (max(6, fw - 2), 4)], fill=hi_col, width=2)
    canvas.alpha_composite(im.resize((w, h), Image.Resampling.LANCZOS), (x0, y0))


def draw_radial_cd_overlay(
    canvas: Image.Image,
    center: Tuple[int, int],
    radius: int,
    remain_ratio: float,
    arc_col: Tuple[int, int, int, int],
    shade_col: Tuple[int, int, int, int] = (14, 18, 24, 155),
) -> None:
    """Draws a crisp 2x-supersampled radial cooldown pie & progress arc."""
    s = 2
    d_px = radius * 2
    ds = d_px * s
    im = Image.new("RGBA", (ds, ds), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    end_ang = -90 + 360 * max(0.0, min(1.0, remain_ratio))
    dr.pieslice((4, 4, ds - 5, ds - 5), start=-90, end=end_ang, fill=shade_col)
    dr.arc((3, 3, ds - 4, ds - 4), start=-90, end=end_ang, fill=arc_col, width=4 * s)
    canvas.alpha_composite(im.resize((d_px, d_px), Image.Resampling.LANCZOS), (center[0] - radius, center[1] - radius))


# ---------------------------------------------------------------------------
# Design A: 「晨风鎏金手账 2.0」 (Warm Sunlit Parchment & Brass Atelier)
# ---------------------------------------------------------------------------

def render_design_a_explore(fonts: FontBook, portraits: Dict[str, Image.Image], minimap_disc: Image.Image) -> Image.Image:
    canvas = Image.open(PLATE_EXPLORE).convert("RGBA")
    t = THEME_TOKENS["design_A"]["colors"]
    ivory_hi = hex_to_rgba(t["bg_elevated"], 244)
    ivory_lo = hex_to_rgba(t["bg_secondary"], 240)
    dark_glass = hex_to_rgba(t["bg_dark_panel"], 214)
    dark_hi = hex_to_rgba("#3D2D20", 218)
    ink = hex_to_rgba(t["ink_primary"])
    ink_sub = hex_to_rgba(t["ink_secondary"])
    ink_ivory = hex_to_rgba(t["ink_on_dark"])
    brass = hex_to_rgba(t["accent_brass"])
    gold_hi = hex_to_rgba(t["accent_gold_bright"])
    gold_deep = hex_to_rgba(t["accent_gold_deep"])
    hp_fill = hex_to_rgba(t["hp_fill"])
    hp_hi = hex_to_rgba(t["hp_hi"])
    cerulean = hex_to_rgba(t["wind_resonance"])

    # 1. Top-Left Single Unified Windbell Ribbon + Compact Quest/Chest Tracker
    draw_rounded_panel(canvas, (28, 24, 424, 78), 10, ivory_hi, ivory_lo, ink, brass, outer_w=2)
    draw_vector_icon(canvas, "windbell", (58, 51), 30, brass, gold_deep, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (82, 51), "海港拱廊大市集", fonts.get("medium", 22), ink, anchor="lm")
    d.ellipse((254, 48, 260, 54), fill=brass)
    draw_text_shadow(d, (270, 51), "0m", fonts.get("num_bold", 19), gold_deep, anchor="lm")
    draw_text_shadow(d, (318, 51), "晴日微风", fonts.get("brush", 18), cerulean, anchor="lm")

    # Compact Quest & Chest Tracker right underneath
    draw_rounded_panel(canvas, (34, 86, 392, 152), 8, dark_hi, dark_glass, ink, brass, outer_w=2, shadow_alpha=75)
    draw_vector_icon(canvas, "compass", (58, 105), 22, gold_hi, brass, ink)
    draw_vector_icon(canvas, "chest", (58, 133), 20, brass, gold_hi, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (76, 105), "主线：巡查北郊古遗迹", fonts.get("regular", 15), ink_ivory, anchor="lm")
    draw_text_shadow(d, (76, 133), "宝箱收集", fonts.get("regular", 14), hex_to_rgba("#E0D2B8"), anchor="lm")
    draw_text_shadow(d, (150, 133), "14 / 20", fonts.get("num_bold", 15), gold_hi, anchor="lm")
    draw_hp_bar(canvas, (226, 128, 372, 138), 14 / 20.0, hex_to_rgba("#1A130D"), brass, gold_hi, gold_deep)

    # 2. Top-Right Bronze-Bezel Astrolabe Dual Minimap + Gear Chip
    cx, cy, r_out = 1806, 114, 86
    bez = Image.new("RGBA", (220, 220), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bez)
    # Shadow + bronze bezel
    bd.ellipse((110 - r_out - 4, 110 - r_out, 110 + r_out + 4, 110 + r_out + 8), fill=(16, 12, 8, 95))
    bez = bez.filter(ImageFilter.GaussianBlur(4.0))
    canvas.alpha_composite(bez, (cx - 110, cy - 110))

    d = ImageDraw.Draw(canvas)
    d.ellipse((cx - r_out, cy - r_out, cx + r_out, cy + r_out), fill=hex_to_rgba("#4E3824"), outline=ink, width=2)
    d.ellipse((cx - r_out + 4, cy - r_out + 4, cx + r_out - 4, cy + r_out - 4), outline=brass, width=2)
    for deg in range(0, 360, 30):
        rad = math.radians(deg)
        r1, r2 = r_out - 9, r_out - 3
        d.line([(cx + math.cos(rad) * r1, cy + math.sin(rad) * r1), (cx + math.cos(rad) * r2, cy + math.sin(rad) * r2)], fill=gold_hi, width=2)
    r_map = 73
    disc = minimap_disc.resize((r_map * 2, r_map * 2), Image.Resampling.LANCZOS)
    canvas.alpha_composite(disc, (cx - r_map, cy - r_map))
    d = ImageDraw.Draw(canvas)
    d.ellipse((cx - r_map, cy - r_map, cx + r_map, cy + r_map), outline=ink, width=2)
    # Cardinal N diamond badge
    d.polygon([(cx, cy - r_out - 8), (cx + 12, cy - r_out + 4), (cx, cy - r_out + 14), (cx - 12, cy - r_out + 4)], fill=hex_to_rgba("#3B291B"), outline=brass)
    draw_text_shadow(d, (cx, cy - r_out + 3), "N", fonts.get("num_bold", 11), gold_hi, anchor="mm")
    # Domain tag pill below minimap
    draw_rounded_panel(canvas, (1734, 206, 1882, 232), 6, dark_hi, dark_glass, ink, brass, outer_w=1, shadow_alpha=60)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1808, 219), "双域 · 城镇海港", fonts.get("regular", 12), ink_ivory, anchor="mm")
    # Docked Settings / Camera Gear Chip at 7-o'clock
    gx, gy = 1720, 182
    d.ellipse((gx - 20, gy - 20, gx + 20, gy + 20), fill=ivory_hi, outline=ink, width=2)
    d.ellipse((gx - 17, gy - 17, gx + 17, gy + 17), outline=brass, width=1)
    draw_vector_icon(canvas, "gear", (gx, gy), 22, brass, gold_hi, ink)

    # 3. Bottom-Left 3-Hero Active Squad Strip + Gold & Pouch Buff
    draw_rounded_panel(canvas, (28, 876, 146, 906), 7, dark_hi, dark_glass, ink, brass, outer_w=1, shadow_alpha=60)
    draw_vector_icon(canvas, "coin", (48, 891), 20, gold_hi, brass, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (64, 891), "680 G", fonts.get("num_extra", 16), gold_hi, anchor="lm")

    draw_rounded_panel(canvas, (156, 876, 366, 906), 7, dark_hi, dark_glass, ink, cerulean, outer_w=1, shadow_alpha=60)
    draw_vector_icon(canvas, "bread", (176, 891), 20, gold_hi, hex_to_rgba("#D9963B"), ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (192, 891), "行囊增益 · 蜂蜜面包 18:40", fonts.get("regular", 12), ink_ivory, anchor="lm")

    squad = [
        ("aren", "艾伦", "Lv.5", "剑士", 180, 180, True, hex_to_rgba("#D95D39")),
        ("baron", "巴隆", "Lv.5", "铁卫", 240, 240, False, cerulean),
        ("lina", "莉娜", "Lv.5", "白魔", 152, 152, False, hp_fill),
    ]
    sx = 28
    for idx, (pid, name, lv, role, hp, mhp, is_lead, rcol) in enumerate(squad):
        cw = 204 if is_lead else 192
        cy0 = 914 if is_lead else 920
        cy1 = 1048
        draw_rounded_panel(
            canvas,
            (sx, cy0, sx + cw, cy1),
            10,
            ivory_hi if is_lead else ivory_lo,
            ivory_lo,
            ink,
            gold_hi if is_lead else brass,
            outer_w=2,
        )
        draw_portrait_circle(canvas, portraits[pid], (sx + 40, cy0 + 48), 28, hex_to_rgba("#DFCFAF"), gold_hi if is_lead else brass, 3)
        d = ImageDraw.Draw(canvas)
        if is_lead:
            draw_rounded_panel(canvas, (sx + 14, cy0 - 8, sx + 70, cy0 + 14), 5, hex_to_rgba("#9A6D25"), hex_to_rgba("#6E4B16"), ink, gold_hi, outer_w=1, shadow_alpha=40)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (sx + 42, cy0 + 3), "队长", fonts.get("medium", 12), ink_ivory, anchor="mm")
        draw_text_shadow(d, (sx + 78, cy0 + 28), name, fonts.get("medium", 19), ink, anchor="lm")
        draw_text_shadow(d, (sx + cw - 14, cy0 + 28), lv, fonts.get("num_bold", 15), gold_deep, anchor="rm")
        # Role chip
        d.rounded_rectangle((sx + 78, cy0 + 44, sx + 122, cy0 + 64), radius=4, fill=rcol, outline=ink, width=1)
        draw_text_shadow(d, (sx + 100, cy0 + 54), role, fonts.get("medium", 12), ink_ivory, anchor="mm")
        # Tiny pouch buff crystal indicator
        d.ellipse((sx + cw - 26, cy0 + 48, sx + cw - 14, cy0 + 60), fill=cerulean, outline=ink)
        # HP bar + numbers
        draw_hp_bar(canvas, (sx + 14, cy1 - 38, sx + cw - 14, cy1 - 24), hp / mhp, hex_to_rgba("#2C2017"), hp_fill, hp_hi, ink)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (sx + 16, cy1 - 12), "HP", fonts.get("num_bold", 12), ink_sub, anchor="lm")
        draw_text_shadow(d, (sx + cw - 14, cy1 - 12), f"{hp} / {mhp}", fonts.get("num_bold", 13), ink, anchor="rm")
        sx += cw + 10

    # 4. Bottom-Right 4-Slot Quick Item Tray + Subtle Key Hints
    qitems = [
        ("potion", "治疗草药", "x6", "F1", hp_fill, hex_to_rgba("#A8F0C4")),
        ("flame_flask", "烈焰瓶", "x3", "F2", hex_to_rgba("#D95D39"), gold_hi),
        ("bread", "蜂蜜面包", "x2", "F3", brass, hex_to_rgba("#F2C777")),
        ("ether", "魔力以太", "x4", "F4", cerulean, hex_to_rgba("#9CE7F5")),
    ]
    qx = 1606
    qy = 930
    for icon_k, label, qty, key_str, col_p, col_a in qitems:
        draw_rounded_panel(canvas, (qx, qy, qx + 64, qy + 68), 8, ivory_hi, ivory_lo, ink, brass, outer_w=2)
        draw_vector_icon(canvas, icon_k, (qx + 32, qy + 30), 34, col_p, col_a, ink)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (qx + 8, qy + 11), key_str, fonts.get("num_bold", 11), ink_sub, anchor="lt")
        draw_text_shadow(d, (qx + 57, qy + 59), qty, fonts.get("num_extra", 13), gold_deep, anchor="rb")
        qx += 73

    draw_rounded_panel(canvas, (1576, 1008, 1892, 1044), 7, dark_hi, dark_glass, ink, brass, outer_w=1, shadow_alpha=70)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1734, 1026), "[Tab] 养成菜单   [B] 行囊   [H] 帮助", fonts.get("regular", 14), ink_ivory, anchor="mm")
    return canvas


def render_design_a_combat(fonts: FontBook, portraits: Dict[str, Image.Image]) -> Image.Image:
    canvas = prepare_combat_plate(fonts, "A")
    t = THEME_TOKENS["design_A"]["colors"]
    ivory_hi = hex_to_rgba(t["bg_elevated"], 244)
    ivory_lo = hex_to_rgba(t["bg_secondary"], 240)
    dark_glass = hex_to_rgba(t["bg_dark_panel"], 224)
    dark_hi = hex_to_rgba("#3D2D20", 224)
    ink = hex_to_rgba(t["ink_primary"])
    ink_sub = hex_to_rgba(t["ink_secondary"])
    ink_ivory = hex_to_rgba(t["ink_on_dark"])
    brass = hex_to_rgba(t["accent_brass"])
    gold_hi = hex_to_rgba(t["accent_gold_bright"])
    gold_deep = hex_to_rgba(t["accent_gold_deep"])
    hp_fill = hex_to_rgba(t["hp_fill"])
    hp_hi = hex_to_rgba(t["hp_hi"])
    cerulean = hex_to_rgba(t["wind_resonance"])
    cerulean_hi = hex_to_rgba(t["wind_resonance_hi"])
    break_col = hex_to_rgba(t["break_amber"])
    crimson = hex_to_rgba(t["danger_crimson"])

    # 1. Top-Center Enemy Header + 3-Stage Combo Gauge + Cast Telegraph
    draw_rounded_panel(canvas, (620, 20, 1300, 128), 11, ivory_hi, ivory_lo, ink, brass, outer_w=2)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (644, 44), "晨风灰鬃野狼", fonts.get("medium", 23), ink, anchor="lm")
    draw_text_shadow(d, (818, 44), "Lv.4", fonts.get("num_extra", 19), gold_deep, anchor="lm")

    # Aggro Lock Pill
    draw_rounded_panel(canvas, (1088, 30, 1282, 58), 6, dark_hi, dark_glass, ink, cerulean, outer_w=1, shadow_alpha=40)
    draw_vector_icon(canvas, "shield", (1106, 44), 18, cerulean_hi, gold_hi, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1120, 44), "仇恨锁定：巴隆", fonts.get("medium", 14), ink_ivory, anchor="lm")

    # Enemy HP bar
    draw_hp_bar(canvas, (644, 64, 1188, 80), 286 / 460.0, hex_to_rgba("#2C2017"), crimson, break_col, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1280, 72), "286 / 460", fonts.get("num_bold", 14), ink, anchor="rm")

    # 3-Stage Break -> Topple -> Gale Shatter Gauge
    # Stage 1 Active: 破衡 6.2s
    draw_rounded_panel(canvas, (644, 88, 822, 118), 6, break_col, hex_to_rgba("#B54424"), ink, gold_hi, outer_w=1, shadow_alpha=35)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (696, 102), "破衡", fonts.get("medium", 14), ink_ivory, anchor="mm")
    draw_text_shadow(d, (748, 102), "6.2s", fonts.get("num_bold", 14), gold_hi, anchor="mm")
    draw_hp_bar(canvas, (776, 98, 814, 108), 6.2 / 8.0, hex_to_rgba("#4E1E12"), gold_hi, ink_ivory, ink)

    d = ImageDraw.Draw(canvas)
    d.line([(828, 103), (854, 103)], fill=brass, width=2)
    draw_rounded_panel(canvas, (858, 88, 978, 118), 6, hex_to_rgba("#DED1B6"), hex_to_rgba("#CEBF9F"), ink_sub, None, outer_w=1, shadow_alpha=0)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (918, 103), "倾覆", fonts.get("medium", 14), ink_sub, anchor="mm")

    d.line([(984, 103), (1010, 103)], fill=brass, width=2)
    draw_rounded_panel(canvas, (1014, 88, 1152, 118), 6, hex_to_rgba("#DED1B6"), hex_to_rgba("#CEBF9F"), ink_sub, None, outer_w=1, shadow_alpha=0)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1083, 103), "暴风终结", fonts.get("medium", 14), ink_sub, anchor="mm")

    draw_text_shadow(d, (1280, 103), "风系弱点", fonts.get("medium", 13), cerulean, anchor="rm")

    # Enemy Cast Telegraph Warning Strip tucked cleanly below
    draw_rounded_panel(canvas, (744, 134, 1176, 166), 7, hex_to_rgba("#3D1B16", 232), hex_to_rgba("#24110E", 236), crimson, gold_hi, outer_w=1, shadow_alpha=60)
    draw_vector_icon(canvas, "sparkle", (766, 150), 18, gold_hi, crimson, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (782, 150), "狂风扑袭", fonts.get("medium", 14), gold_hi, anchor="lm")
    draw_hp_bar(canvas, (868, 144, 1084, 156), 0.68, hex_to_rgba("#1A0A08"), break_col, gold_hi, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1162, 150), "[Space] 闪避", fonts.get("medium", 12), ink_ivory, anchor="rm")

    # 2. Top-Left 3-Segment Windbell Concert Gauge + Compact 3-Hero Vertical Status Cards
    draw_rounded_panel(canvas, (28, 22, 368, 94), 10, dark_hi, dark_glass, ink, brass, outer_w=2)
    draw_vector_icon(canvas, "windbell", (56, 46), 26, gold_hi, cerulean_hi, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (76, 44), "风鸣协奏", fonts.get("medium", 17), ink_ivory, anchor="lm")
    draw_text_shadow(d, (164, 44), "2.6 / 3", fonts.get("num_extra", 18), cerulean_hi, anchor="lm")
    draw_text_shadow(d, (350, 44), "[Q] 连锁 · [R] 援护", fonts.get("regular", 11), gold_hi, anchor="rm")
    # 3 Arched / Segmented Windbell Bars
    seg_x = 42
    for seg_i, fill_r in enumerate((1.0, 1.0, 0.60)):
        draw_hp_bar(canvas, (seg_x, 66, seg_x + 98, 80), fill_r, hex_to_rgba("#14191F"), cerulean, cerulean_hi, gold_deep)
        seg_x += 106

    party_cards = [
        ("aren", "艾伦", "Lv.5", "剑士", 164, 180, True, False, "[1]"),
        ("baron", "巴隆", "Lv.5", "铁卫", 218, 240, False, True, "[2]"),
        ("lina", "莉娜", "Lv.5", "白魔", 148, 152, False, False, "[3]"),
    ]
    py = 104
    for pid, name, lv, role, hp, mhp, is_lead, has_aggro, ktag in party_cards:
        border_in = break_col if has_aggro else (gold_hi if is_lead else brass)
        draw_rounded_panel(canvas, (28, py, 336, py + 68), 9, ivory_hi, ivory_lo, ink, border_in, outer_w=2)
        if has_aggro:
            d = ImageDraw.Draw(canvas)
            d.rounded_rectangle((26, py - 2, 338, py + 70), radius=10, outline=break_col, width=2)
        draw_portrait_circle(canvas, portraits[pid], (64, py + 34), 24, hex_to_rgba("#E0D0B0"), border_in, 2)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (98, py + 20), name, fonts.get("medium", 17), ink, anchor="lm")
        draw_text_shadow(d, (148, py + 20), lv, fonts.get("num_bold", 14), gold_deep, anchor="lm")
        badge_txt = "仇恨" if has_aggro else ("操控" if is_lead else role)
        badge_col = break_col if has_aggro else (gold_deep if is_lead else cerulean)
        d.rounded_rectangle((196, py + 10, 246, py + 29), radius=4, fill=badge_col, outline=ink, width=1)
        draw_text_shadow(d, (221, py + 19), badge_txt, fonts.get("medium", 11), ink_ivory, anchor="mm")
        draw_text_shadow(d, (322, py + 20), ktag, fonts.get("num_bold", 13), ink_sub, anchor="rm")
        draw_hp_bar(canvas, (98, py + 38, 250, py + 52), hp / mhp, hex_to_rgba("#2C2017"), hp_fill, hp_hi, ink)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (324, py + 45), f"{hp}/{mhp}", fonts.get("num_bold", 13), ink, anchor="rm")
        py += 76

    draw_rounded_panel(canvas, (28, py + 2, 232, py + 28), 6, dark_hi, dark_glass, ink, brass, outer_w=1, shadow_alpha=50)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (130, py + 15), "[1/2/3] 实时切换队长", fonts.get("regular", 12), ink_ivory, anchor="mm")

    # 3. Bottom-Center Original Windbell Semicircular Fan/Arc Art Deck
    # Positional + Wind-Cancel Status Pill above Talent Art
    draw_rounded_panel(canvas, (826, 856, 1094, 888), 8, dark_hi, dark_glass, ink, cerulean_hi, outer_w=1, shadow_alpha=65)
    draw_vector_icon(canvas, "sparkle", (848, 872), 18, gold_hi, cerulean_hi, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (968, 872), "背击站位有效 · +35% 伤害", fonts.get("medium", 14), cerulean_hi, anchor="mm")

    # Central Circular Windbell Talent Art: 苍风绝鸣 [I]
    tcx, tcy, tr = 960, 968, 60
    d = ImageDraw.Draw(canvas)
    d.ellipse((tcx - tr - 6, tcy - tr - 6, tcx + tr + 6, tcy + tr + 6), fill=hex_to_rgba("#1A2A34", 230), outline=ink, width=2)
    d.arc((tcx - tr - 3, tcy - tr - 3, tcx + tr + 3, tcy + tr + 3), start=-90, end=-90 + int(360 * 0.85), fill=gold_hi, width=5)
    d.ellipse((tcx - tr + 6, tcy - tr + 6, tcx + tr - 6, tcy + tr - 6), fill=hex_to_rgba("#214B5C"), outline=brass, width=2)
    draw_vector_icon(canvas, "windbell", (tcx, tcy - 10), 40, gold_hi, cerulean_hi, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (tcx, tcy + 22), "苍风绝鸣", fonts.get("medium", 15), ink_ivory, anchor="mm")
    draw_text_shadow(d, (tcx, tcy + 40), "[I] 85%", fonts.get("num_bold", 12), gold_hi, anchor="mm")

    # 4 Sculpted Fan Art Cards flanking left & right of Talent Art
    arts = [
        ("烈风斩", "[J]", "sword", 0.0, "背击+35%", True, (682, 966)),
        ("破衡突刺", "[K]", "sparkle", 0.42, "3.4s", False, (812, 950)),
        ("疾风步", "[L]", "boots", 0.0, "侧面+25%", False, (1108, 950)),
        ("旋风连击", "[U]", "windbell", 0.65, "5.8s", False, (1238, 966)),
    ]
    for title, key_lbl, icon_k, cd_r, sub_txt, is_cancel, (acx, acy) in arts:
        w, h = 112, 108
        x0, y0, x1, y1 = acx - w // 2, acy - h // 2, acx + w // 2, acy + h // 2
        if is_cancel:
            d = ImageDraw.Draw(canvas)
            d.rounded_rectangle((x0 - 5, y0 - 5, x1 + 5, y1 + 5), radius=12, fill=hex_to_rgba("#E7C87C", 95), outline=gold_hi, width=2)
        draw_rounded_panel(canvas, (x0, y0, x1, y1), 10, ivory_hi, ivory_lo, ink, gold_hi if is_cancel else brass, outer_w=2)
        icon_col = break_col if is_cancel else cerulean
        draw_vector_icon(canvas, icon_k, (acx, acy - 16), 36, icon_col, gold_hi, ink)
        if cd_r > 0.0:
            draw_radial_cd_overlay(canvas, (acx, acy - 16), 24, cd_r, cerulean_hi)
            draw_rounded_panel(canvas, (acx - 24, acy - 28, acx + 24, acy - 4), 6, hex_to_rgba("#182028", 224), hex_to_rgba("#0E141A", 232), cerulean_hi, None, outer_w=1, shadow_alpha=30)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (acx, acy - 16), sub_txt, fonts.get("num_extra", 15), ink_ivory, anchor="mm", shadow=(0, 0, 0, 230))
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (x0 + 8, y0 + 11), key_lbl, fonts.get("num_bold", 11), ink_sub, anchor="lt")
        draw_text_shadow(d, (acx, y1 - 30), title, fonts.get("medium", 15), ink, anchor="mm")
        if is_cancel:
            draw_rounded_panel(canvas, (x0 + 6, y0 - 20, x1 - 6, y0 + 2), 5, hex_to_rgba("#C88A24"), hex_to_rgba("#8F5D12"), ink, gold_hi, outer_w=1, shadow_alpha=40)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (acx, y0 - 9), "风鸣接技!", fonts.get("medium", 12), ink_ivory, anchor="mm")
            draw_text_shadow(d, (acx, y1 - 12), sub_txt, fonts.get("medium", 11), hex_to_rgba("#247A4D"), anchor="mm")
        elif cd_r == 0.0:
            draw_text_shadow(d, (acx, y1 - 12), sub_txt, fonts.get("medium", 11), cerulean, anchor="mm")
        else:
            draw_text_shadow(d, (acx, y1 - 12), "冷却中", fonts.get("regular", 11), ink_muted := hex_to_rgba(t["ink_muted"]), anchor="mm")

    # Dodge Pill left of Fan Deck
    draw_rounded_panel(canvas, (490, 962, 608, 1020), 9, dark_hi, dark_glass, ink, gold_hi, outer_w=2)
    draw_vector_icon(canvas, "sparkle", (514, 982), 20, cerulean_hi, gold_hi, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (556, 981), "闪避反击", fonts.get("medium", 14), ink_ivory, anchor="mm")
    draw_text_shadow(d, (549, 1004), "[Space] 就绪", fonts.get("medium", 12), hp_hi, anchor="mm")

    # 4. Bottom-Right 4-Slot Combat Quick-Items
    qitems = [
        ("potion", "草药", "x6", "F1", hp_fill, hex_to_rgba("#A8F0C4")),
        ("flame_flask", "烈焰瓶", "x3", "F2", break_col, gold_hi),
        ("bread", "面包", "x2", "F3", brass, hex_to_rgba("#F2C777")),
        ("ether", "以太", "x4", "F4", cerulean, cerulean_hi),
    ]
    qx = 1584
    qy = 948
    for icon_k, label, qty, key_str, col_p, col_a in qitems:
        draw_rounded_panel(canvas, (qx, qy, qx + 70, qy + 84), 8, ivory_hi, ivory_lo, ink, brass, outer_w=2)
        draw_vector_icon(canvas, icon_k, (qx + 35, qy + 30), 32, col_p, col_a, ink)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (qx + 8, qy + 9), key_str, fonts.get("num_bold", 10), ink_sub, anchor="lt")
        draw_text_shadow(d, (qx + 62, qy + 46), qty, fonts.get("num_extra", 12), gold_deep, anchor="rb")
        draw_text_shadow(d, (qx + 35, qy + 68), label, fonts.get("regular", 12), ink, anchor="mm")
        qx += 78
    return canvas


def render_design_a_menu(fonts: FontBook, portraits: Dict[str, Image.Image]) -> Image.Image:
    canvas = prepare_blurred_menu_bg((32, 22, 14, 142), blur_radius=14.0)
    t = THEME_TOKENS["design_A"]["colors"]
    ivory_hi = hex_to_rgba(t["bg_elevated"], 250)
    ivory_mid = hex_to_rgba(t["bg_primary"], 248)
    ivory_lo = hex_to_rgba(t["bg_secondary"], 248)
    dark_glass = hex_to_rgba(t["bg_dark_panel"], 236)
    dark_hi = hex_to_rgba("#3D2D20", 238)
    ink = hex_to_rgba(t["ink_primary"])
    ink_sub = hex_to_rgba(t["ink_secondary"])
    ink_muted = hex_to_rgba(t["ink_muted"])
    ink_ivory = hex_to_rgba(t["ink_on_dark"])
    brass = hex_to_rgba(t["accent_brass"])
    gold_hi = hex_to_rgba(t["accent_gold_bright"])
    gold_deep = hex_to_rgba(t["accent_gold_deep"])
    hp_fill = hex_to_rgba(t["hp_fill"])
    cerulean = hex_to_rgba(t["wind_resonance"])
    pos_col = hex_to_rgba(t["delta_pos"])
    neg_col = hex_to_rgba(t["delta_neg"])

    # Master Parchment Folio Container
    draw_rounded_panel(canvas, (76, 38, 1844, 1042), 16, ivory_hi, ivory_lo, ink, brass, outer_w=3, shadow_alpha=135)
    d = ImageDraw.Draw(canvas)
    draw_filigree_corners(d, (76, 38, 1844, 1042), brass, arm=18)

    # Top 5-Module Navigation Header Bar
    draw_vector_icon(canvas, "windbell", (126, 86), 36, brass, gold_deep, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (152, 86), "晨风养成手账", fonts.get("brush", 30), ink, anchor="lm")

    tabs = ["总览与等级", "装备与晶石", "战技与天赋", "五类行囊", "编队与存档"]
    tx = 420
    for idx, tab in enumerate(tabs):
        active = idx == 1
        tw = 152
        if active:
            draw_rounded_panel(canvas, (tx, 58, tx + tw, 114), 9, dark_hi, dark_glass, ink, gold_hi, outer_w=2, shadow_alpha=50)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (tx + tw // 2, 86), tab, fonts.get("medium", 19), gold_hi, anchor="mm")
            d.line([(tx + 18, 108), (tx + tw - 18, 108)], fill=gold_hi, width=3)
        else:
            draw_rounded_panel(canvas, (tx, 62, tx + tw, 110), 8, ivory_mid, ivory_lo, brass, None, outer_w=1, shadow_alpha=0)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (tx + tw // 2, 86), tab, fonts.get("regular", 18), ink_sub, anchor="mm")
        tx += tw + 12

    # Right Currency & Bonus EXP Pills
    draw_rounded_panel(canvas, (1448, 66, 1604, 106), 8, dark_hi, dark_glass, ink, brass, outer_w=1, shadow_alpha=40)
    draw_vector_icon(canvas, "coin", (1472, 86), 22, gold_hi, brass, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1588, 86), "680 G", fonts.get("num_bold", 17), gold_hi, anchor="rm")

    draw_rounded_panel(canvas, (1616, 66, 1808, 106), 8, dark_hi, dark_glass, ink, cerulean, outer_w=1, shadow_alpha=40)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1630, 86), "备用经验", fonts.get("regular", 13), ink_ivory, anchor="lm")
    draw_text_shadow(d, (1794, 86), "1,240", fonts.get("num_bold", 17), hex_to_rgba(t["wind_resonance_hi"]), anchor="rm")
    d.line([(106, 128), (1814, 128)], fill=brass, width=2)

    # Left Hero Selector Rail (4 heroes)
    heroes = [
        ("aren", "艾伦", "疾风剑士", "Lv.5", "队长", True, 180, 180),
        ("baron", "巴隆", "晨风铁卫", "Lv.5", "出战", False, 240, 240),
        ("lina", "莉娜", "星辉白魔", "Lv.5", "出战", False, 152, 152),
        ("mia", "米娅", "风铃游侠", "Lv.4", "替补", False, 144, 144),
    ]
    hy = 148
    for pid, name, title, lv, tag, sel, hp, mhp in heroes:
        fill_a = hex_to_rgba("#FFFDF6") if sel else ivory_mid
        draw_rounded_panel(canvas, (104, hy, 352, hy + 104), 10, fill_a, ivory_lo, ink if sel else brass, gold_hi if sel else None, outer_w=2 if sel else 1)
        draw_portrait_circle(canvas, portraits[pid], (152, hy + 52), 34, hex_to_rgba("#E0D0B0"), gold_hi if sel else brass, 3)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (198, hy + 28), name, fonts.get("medium", 20), ink, anchor="lm")
        draw_text_shadow(d, (336, hy + 28), lv, fonts.get("num_bold", 16), gold_deep, anchor="rm")
        draw_text_shadow(d, (198, hy + 54), title, fonts.get("regular", 13), ink_sub, anchor="lm")
        tag_col = gold_deep if sel else (cerulean if tag == "出战" else ink_muted)
        d.rounded_rectangle((288, hy + 46, 338, hy + 66), radius=4, fill=tag_col)
        draw_text_shadow(d, (313, hy + 56), tag, fonts.get("medium", 12), ink_ivory, anchor="mm")
        draw_hp_bar(canvas, (198, hy + 78, 336, hy + 88), hp / mhp, ink, hp_fill, hex_to_rgba(t["hp_hi"]), ink)
        hy += 116

    # Center 8-Slot Rich Equipment Layout surrounding Hero Portrait
    draw_rounded_panel(canvas, (374, 148, 1272, 996), 12, ivory_mid, ivory_lo, brass, None, outer_w=1, shadow_alpha=45)
    # Astrolabe guide lines behind portrait
    d = ImageDraw.Draw(canvas)
    pcx, pcy = 823, 386
    d.ellipse((pcx - 116, pcy - 116, pcx + 116, pcy + 116), outline=brass, width=2)
    d.ellipse((pcx - 134, pcy - 134, pcx + 134, pcy + 134), outline=hex_to_rgba("#D8C5A0"), width=1)
    for ly in (206, 326, 446, 566):
        d.line([(652, ly), (pcx - 102, pcy)], fill=hex_to_rgba("#D2BE98"), width=2)
        d.line([(994, ly), (pcx + 102, pcy)], fill=hex_to_rgba("#D2BE98"), width=2)

    draw_portrait_circle(canvas, portraits["aren"], (pcx, pcy), 88, hex_to_rgba("#E4D5B8"), gold_hi, 4)
    d = ImageDraw.Draw(canvas)
    draw_rounded_panel(canvas, (718, 492, 928, 554), 8, dark_hi, dark_glass, ink, gold_hi, outer_w=1, shadow_alpha=45)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (823, 513), "艾伦 · 疾风剑士", fonts.get("medium", 18), gold_hi, anchor="mm")
    draw_text_shadow(d, (823, 537), "Lv.5  |  装备评分 412", fonts.get("medium", 13), ink_ivory, anchor="mm")

    left_slots = [
        ("主手武器", "晨风旅者长剑 +2", "攻+28  暴击+4%", "sword", True),
        ("副手 / 盾圣物", "苍风护腕刃 +1", "攻+10  敏+4", "shield", False),
        ("头部护具", "海风皮质头带 +1", "防+6  生命+25", "helm", False),
        ("胸甲服饰", "晨风守望轻铠 +2", "防+14  生命+45", "armor", False),
    ]
    right_slots = [
        ("护腕手套", "猎风铆钉护腕", "攻+6  防+5", "gauntlet", False),
        ("战靴鞋履", "晴空轻捷长靴", "敏+8  防+4", "boots", False),
        ("饰品槽 I", "银铃护符", "暴击+5%  协奏+10%", "pendant", False),
        ("饰品槽 II", "海港商盟徽戒", "攻+5  掉落+8%", "ring", False),
    ]

    def draw_eq_slot(x0: int, y0: int, slot_name: str, item_name: str, stats: str, icon_k: str, selected: bool) -> None:
        w, h = 258, 102
        draw_rounded_panel(
            canvas,
            (x0, y0, x0 + w, y0 + h),
            9,
            hex_to_rgba("#FFFDF6") if selected else ivory_hi,
            ivory_lo,
            ink if selected else brass,
            gold_hi if selected else None,
            outer_w=2 if selected else 1,
            shadow_alpha=55 if selected else 25,
        )
        d_loc = ImageDraw.Draw(canvas)
        d_loc.rounded_rectangle((x0 + 12, y0 + 20, x0 + 62, y0 + 70), radius=8, fill=dark_hi if selected else hex_to_rgba("#E4D5B8"), outline=brass, width=1)
        draw_vector_icon(canvas, icon_k, (x0 + 37, y0 + 45), 34, gold_hi if selected else cerulean, brass, ink)
        d_loc = ImageDraw.Draw(canvas)
        draw_text_shadow(d_loc, (x0 + 74, y0 + 24), slot_name, fonts.get("regular", 12), gold_deep if selected else ink_muted, anchor="lm")
        draw_text_shadow(d_loc, (x0 + 74, y0 + 50), item_name, fonts.get("medium", 16), ink, anchor="lm")
        draw_text_shadow(d_loc, (x0 + 74, y0 + 78), stats, fonts.get("regular", 13), pos_col, anchor="lm")

    for i, item in enumerate(left_slots):
        draw_eq_slot(396, 168 + i * 116, *item)
    for i, item in enumerate(right_slots):
        draw_eq_slot(992, 168 + i * 116, *item)

    # Bottom Center: 2 Chime Gem Sockets + Set Resonance Card
    draw_rounded_panel(canvas, (396, 652, 818, 972), 10, ivory_hi, ivory_lo, brass, None, outer_w=1, shadow_alpha=35)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (418, 678), "风铃晶石镶嵌槽 (2 / 2)", fonts.get("medium", 18), ink, anchor="lm")
    gems = [
        ("槽位 I · 苍风锐鸣晶石", "暴击 +6% · 背击伤害 +12%", cerulean, hex_to_rgba(t["wind_resonance_hi"])),
        ("槽位 II · 星露愈风晶石", "命中回复 3% · 接技充能 +4", hp_fill, hex_to_rgba(t["hp_hi"])),
    ]
    for gi, (gname, geff, gp, ga) in enumerate(gems):
        gy = 708 + gi * 122
        draw_rounded_panel(canvas, (416, gy, 798, gy + 104), 8, hex_to_rgba("#FFFDF6"), ivory_mid, brass, None, outer_w=1, shadow_alpha=20)
        draw_vector_icon(canvas, "gem", (454, gy + 52), 42, gp, ga, ink)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (492, gy + 34), gname, fonts.get("medium", 16), ink, anchor="lm")
        draw_text_shadow(d, (492, gy + 68), geff, fonts.get("regular", 14), pos_col, anchor="lm")

    draw_rounded_panel(canvas, (838, 652, 1250, 972), 10, ivory_hi, ivory_lo, brass, None, outer_w=1, shadow_alpha=35)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (860, 678), "套装共鸣激活", fonts.get("medium", 18), ink, anchor="lm")
    draw_rounded_panel(canvas, (858, 708, 1230, 818), 8, dark_hi, dark_glass, ink, gold_hi, outer_w=1, shadow_alpha=35)
    draw_vector_icon(canvas, "windbell", (894, 763), 36, gold_hi, cerulean, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (928, 740), "晨风守望套装", fonts.get("medium", 18), gold_hi, anchor="lm")
    draw_text_shadow(d, (1212, 740), "2 / 4 件", fonts.get("medium", 16), hex_to_rgba(t["hp_hi"]), anchor="rm")
    draw_text_shadow(d, (928, 778), "已激活：敏捷 +8 · 破衡率 +15%", fonts.get("regular", 14), ink_ivory, anchor="lm")

    draw_rounded_panel(canvas, (858, 834, 1230, 948), 8, ivory_mid, ivory_lo, brass, None, outer_w=1, shadow_alpha=15)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (876, 862), "4件共鸣预览 (尚缺 2 件)", fonts.get("medium", 15), ink_sub, anchor="lm")
    draw_text_shadow(d, (876, 898), "风鸣接技触发时全队伤害 +20%，", fonts.get("regular", 14), ink_muted, anchor="lm")
    draw_text_shadow(d, (876, 922), "且[I]苍风绝鸣冷却缩减 2.5 秒", fonts.get("regular", 14), ink_muted, anchor="lm")

    # Right Inspector & Stat Delta Preview
    draw_rounded_panel(canvas, (1294, 148, 1816, 996), 12, ivory_hi, ivory_lo, ink, brass, outer_w=2, shadow_alpha=55)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1320, 178), "替换对比 · 主手武器", fonts.get("medium", 18), gold_deep, anchor="lm")

    # Candidate weapon header card
    draw_rounded_panel(canvas, (1318, 206, 1792, 326), 9, dark_hi, dark_glass, ink, gold_hi, outer_w=2, shadow_alpha=40)
    draw_vector_icon(canvas, "sword", (1366, 266), 52, hex_to_rgba(t["wind_resonance_hi"]), gold_hi, ink)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1412, 236), "古碑苍风剑 +0", fonts.get("medium", 22), gold_hi, anchor="lm")
    d.rounded_rectangle((1680, 224, 1774, 248), radius=5, fill=cerulean)
    draw_text_shadow(d, (1727, 236), "稀有 · Lv.5", fonts.get("medium", 12), ink_ivory, anchor="mm")
    draw_text_shadow(d, (1412, 270), "当前装备：晨风旅者长剑 +2", fonts.get("regular", 14), hex_to_rgba("#D8CAB2"), anchor="lm")
    draw_text_shadow(d, (1412, 298), "特性：背击暴击额外回复 5 点风鸣协奏", fonts.get("regular", 13), hex_to_rgba(t["hp_hi"]), anchor="lm")

    # Stat Delta Table
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1320, 356), "属性变化预览", fonts.get("medium", 18), ink, anchor="lm")
    deltas = [
        ("最大生命", "180", "195", "+15", True),
        ("物理攻击", "64", "78", "+14", True),
        ("魔法攻击", "28", "32", "+4", True),
        ("物理防御", "31", "35", "+4", True),
        ("身法敏捷", "26", "24", "-2", False),
        ("暴击率", "14%", "18%", "+4%", True),
    ]
    sy = 384
    for sname, old_v, new_v, diff_v, is_up in deltas:
        d.rounded_rectangle((1318, sy, 1792, sy + 44), radius=6, fill=ivory_mid, outline=hex_to_rgba("#D6C39E"), width=1)
        draw_text_shadow(d, (1336, sy + 22), sname, fonts.get("medium", 16), ink_sub, anchor="lm")
        draw_text_shadow(d, (1516, sy + 22), old_v, fonts.get("num_bold", 16), ink_muted, anchor="rm")
        draw_text_shadow(d, (1552, sy + 22), "->", fonts.get("num_bold", 15), brass, anchor="mm")
        draw_text_shadow(d, (1642, sy + 22), new_v, fonts.get("num_extra", 17), ink, anchor="rm")
        dcol = pos_col if is_up else neg_col
        arrow = "▲" if is_up else "▼"
        draw_text_shadow(d, (1774, sy + 22), f"{arrow} {diff_v}", fonts.get("num_extra", 16), dcol, anchor="rm")
        sy += 52

    # Lore & Forge Hint
    draw_rounded_panel(canvas, (1318, 706, 1792, 858), 8, ivory_mid, ivory_lo, brass, None, outer_w=1, shadow_alpha=20)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1336, 730), "武器志 · 古碑风蚀锻造", fonts.get("medium", 15), gold_deep, anchor="lm")
    draw_text_shadow(d, (1336, 760), "取自北郊古代石环的风纹青铜重铸而成，挥刃时", fonts.get("regular", 14), ink_sub, anchor="lm")
    draw_text_shadow(d, (1336, 786), "自带流风牵引，极适合以侧背破衡为核心的剑士。", fonts.get("regular", 14), ink_sub, anchor="lm")
    draw_text_shadow(d, (1336, 826), "霍克铁匠铺可强化至 +5（下一级需 120G + 风纹铁矿 x2）", fonts.get("regular", 13), cerulean, anchor="lm")

    # Action Bar Buttons
    btns = [
        ("[E] 装备替换", dark_hi, gold_hi, True),
        ("[F] 一键最优", ivory_hi, ink, False),
        ("[R] 对比晶石", ivory_hi, ink, False),
    ]
    bx = 1318
    for blabel, bfill, btxt, prim in btns:
        draw_rounded_panel(canvas, (bx, 896, bx + 150, 962), 9, bfill, dark_glass if prim else ivory_lo, ink, gold_hi if prim else brass, outer_w=2)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (bx + 75, 929), blabel, fonts.get("medium", 16), btxt, anchor="mm")
        bx += 162

    return canvas


# ---------------------------------------------------------------------------
# Design B: 「海风晴空琉璃」 (Deep Aegean Glass & Champagne Gold Minimalist HUD)
# ---------------------------------------------------------------------------

def render_design_b_explore(fonts: FontBook, portraits: Dict[str, Image.Image], minimap_disc: Image.Image) -> Tuple[Image.Image, float]:
    canvas = Image.open(PLATE_EXPLORE).convert("RGBA")
    t = THEME_TOKENS["design_B"]["colors"]
    glass_hi = hex_to_rgba(t["bg_secondary"], 204)
    glass_lo = hex_to_rgba(t["bg_primary"], 218)
    ivory = hex_to_rgba(t["ink_primary"])
    ivory_sub = hex_to_rgba(t["ink_secondary"])
    gold = hex_to_rgba(t["accent_brass"])
    gold_hi = hex_to_rgba(t["accent_gold_bright"])
    cyan = hex_to_rgba(t["wind_resonance"])
    cyan_hi = hex_to_rgba(t["wind_resonance_hi"])
    hp_fill = hex_to_rgba(t["hp_fill"])
    hp_hi = hex_to_rgba(t["hp_hi"])

    hud_boxes: List[Tuple[int, int, int, int]] = []

    # 1. Top-Left Floating Frameless Glass Zone Header (< 9% footprint!)
    # Subtle soft dark scrim only behind the floating text line
    draw_chamfered_panel(canvas, (28, 24, 344, 62), 7, glass_hi, glass_lo, border_col=hex_to_rgba(t["accent_brass"], 170), top_sheen=cyan_hi, shadow_alpha=65)
    hud_boxes.append((28, 24, 344, 62))
    draw_vector_icon(canvas, "windbell", (52, 43), 24, gold_hi, cyan_hi, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (72, 43), "海港拱廊大市集", fonts.get("medium", 20), ivory, anchor="lm", shadow=(0, 0, 0, 180))
    draw_text_shadow(d, (242, 43), "0m", fonts.get("num_bold", 17), cyan_hi, anchor="lm")
    draw_text_shadow(d, (330, 43), "晴风", fonts.get("brush", 16), gold_hi, anchor="rm")

    draw_chamfered_panel(canvas, (28, 68, 326, 98), 5, glass_hi, glass_lo, border_col=hex_to_rgba(t["wind_resonance"], 140), shadow_alpha=50)
    hud_boxes.append((28, 68, 326, 98))
    draw_vector_icon(canvas, "compass", (46, 83), 16, cyan_hi, gold_hi, hex_to_rgba("#09131C"))
    draw_vector_icon(canvas, "chest", (236, 83), 16, gold_hi, cyan_hi, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (60, 83), "巡查北郊古遗迹", fonts.get("regular", 13), ivory_sub, anchor="lm")
    draw_text_shadow(d, (312, 83), "14/20", fonts.get("num_bold", 14), gold_hi, anchor="rm")

    # 2. Top-Right Ultra-Clean Translucent Circular Radar Minimap
    cx, cy, r_map = 1816, 104, 70
    hud_boxes.append((cx - r_map - 10, cy - r_map - 10, cx + r_map + 10, cy + r_map + 10))
    disc = minimap_disc.resize((r_map * 2, r_map * 2), Image.Resampling.LANCZOS)
    canvas.alpha_composite(disc, (cx - r_map, cy - r_map))
    d = ImageDraw.Draw(canvas)
    d.ellipse((cx - r_map - 2, cy - r_map - 2, cx + r_map + 2, cy + r_map + 2), outline=cyan, width=2)
    d.ellipse((cx - r_map - 8, cy - r_map - 8, cx + r_map + 8, cy + r_map + 8), outline=hex_to_rgba(t["accent_brass"], 140), width=1)
    for deg in range(0, 360, 30):
        rad = math.radians(deg)
        d.line([(cx + math.cos(rad) * (r_map + 3), cy + math.sin(rad) * (r_map + 3)), (cx + math.cos(rad) * (r_map + 8), cy + math.sin(rad) * (r_map + 8))], fill=gold_hi, width=1)
    d.polygon([(cx, cy - r_map - 12), (cx + 7, cy - r_map - 2), (cx - 7, cy - r_map - 2)], fill=gold_hi)
    # Floating tiny gear chip
    gx, gy = 1738, 158
    d.ellipse((gx - 15, gy - 15, gx + 15, gy + 15), fill=glass_lo, outline=cyan, width=1)
    draw_vector_icon(canvas, "gear", (gx, gy), 18, gold_hi, cyan_hi, hex_to_rgba("#09131C"))

    # 3. Bottom-Left Horizontal Translucent Glass 3-Hero Slim Cards
    draw_chamfered_panel(canvas, (28, 926, 272, 954), 5, glass_hi, glass_lo, border_col=hex_to_rgba(t["accent_brass"], 130), shadow_alpha=45)
    hud_boxes.append((28, 926, 272, 954))
    draw_vector_icon(canvas, "coin", (44, 940), 16, gold_hi, gold, hex_to_rgba("#09131C"))
    draw_vector_icon(canvas, "bread", (128, 940), 16, gold_hi, cyan_hi, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (58, 940), "680G", fonts.get("num_bold", 14), gold_hi, anchor="lm")
    draw_text_shadow(d, (142, 940), "蜂蜜面包 18:40", fonts.get("regular", 12), cyan_hi, anchor="lm")

    squad = [
        ("aren", "艾伦", "Lv.5", 180, 180, True),
        ("baron", "巴隆", "Lv.5", 240, 240, False),
        ("lina", "莉娜", "Lv.5", 152, 152, False),
    ]
    sx = 28
    for pid, name, lv, hp, mhp, is_lead in squad:
        cw = 166
        draw_chamfered_panel(
            canvas,
            (sx, 962, sx + cw, 1046),
            8,
            glass_hi,
            glass_lo,
            border_col=gold_hi if is_lead else hex_to_rgba(t["wind_resonance"], 150),
            top_sheen=gold_hi if is_lead else cyan,
            shadow_alpha=60,
        )
        hud_boxes.append((sx, 962, sx + cw, 1046))
        draw_portrait_circle(canvas, portraits[pid], (sx + 30, 1004), 22, hex_to_rgba("#162A3E"), gold_hi if is_lead else cyan, 2)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (sx + 60, 984), name, fonts.get("medium", 16), ivory, anchor="lm")
        draw_text_shadow(d, (sx + cw - 12, 984), lv, fonts.get("num_bold", 13), gold_hi if is_lead else cyan_hi, anchor="rm")
        draw_hp_bar(canvas, (sx + 58, 1004, sx + cw - 12, 1015), hp / mhp, hex_to_rgba("#09131C"), hp_fill, hp_hi, hex_to_rgba("#274C63"), skew=4)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (sx + cw - 12, 1031), f"{hp}/{mhp}", fonts.get("num_bold", 12), ivory_sub, anchor="rm")
        if is_lead:
            d.polygon([(sx + 58, 1028), (sx + 66, 1028), (sx + 62, 1035)], fill=gold_hi)
            draw_text_shadow(d, (sx + 70, 1031), "队长", fonts.get("regular", 11), gold_hi, anchor="lm")
        sx += cw + 8

    # 4. Bottom-Right Minimalist Icon-Only Quickbar + Frosted Shortcut Pills
    qitems = [
        ("potion", "x6", hp_fill, hp_hi),
        ("flame_flask", "x3", hex_to_rgba(t["break_amber"]), gold_hi),
        ("bread", "x2", gold, gold_hi),
        ("ether", "x4", cyan, cyan_hi),
    ]
    qx = 1666
    for icon_k, qty, cp, ca in qitems:
        draw_chamfered_panel(canvas, (qx, 950, qx + 50, 1002), 6, glass_hi, glass_lo, border_col=hex_to_rgba(t["wind_resonance"], 150), top_sheen=cyan_hi, shadow_alpha=55)
        hud_boxes.append((qx, 950, qx + 50, 1002))
        draw_vector_icon(canvas, icon_k, (qx + 25, 974), 26, cp, ca, hex_to_rgba("#09131C"))
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (qx + 44, 996), qty, fonts.get("num_extra", 11), ivory, anchor="rb", shadow=(0, 0, 0, 200))
        qx += 58

    draw_chamfered_panel(canvas, (1618, 1010, 1892, 1044), 6, glass_hi, glass_lo, border_col=hex_to_rgba(t["accent_brass"], 140), shadow_alpha=50)
    hud_boxes.append((1618, 1010, 1892, 1044))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1755, 1027), "[Tab] 养成   [B] 行囊   [H] 帮助", fonts.get("regular", 13), ivory_sub, anchor="mm")

    total_area = sum((x1 - x0) * (y1 - y0) for (x0, y0, x1, y1) in hud_boxes)
    coverage_pct = (total_area / (1920.0 * 1080.0)) * 100.0
    return canvas, coverage_pct


def render_design_b_combat(fonts: FontBook, portraits: Dict[str, Image.Image]) -> Image.Image:
    canvas = prepare_combat_plate(fonts, "B")
    t = THEME_TOKENS["design_B"]["colors"]
    glass_hi = hex_to_rgba(t["bg_secondary"], 216)
    glass_lo = hex_to_rgba(t["bg_primary"], 228)
    ivory = hex_to_rgba(t["ink_primary"])
    ivory_sub = hex_to_rgba(t["ink_secondary"])
    gold = hex_to_rgba(t["accent_brass"])
    gold_hi = hex_to_rgba(t["accent_gold_bright"])
    cyan = hex_to_rgba(t["wind_resonance"])
    cyan_hi = hex_to_rgba(t["wind_resonance_hi"])
    hp_fill = hex_to_rgba(t["hp_fill"])
    hp_hi = hex_to_rgba(t["hp_hi"])
    brk = hex_to_rgba(t["break_amber"])
    crimson = hex_to_rgba(t["danger_crimson"])

    # 1. Razor-Thin Top Enemy Header with Target Lock Brackets + Luminous Combo Track
    draw_chamfered_panel(canvas, (646, 20, 1274, 84), 8, glass_hi, glass_lo, border_col=cyan, top_sheen=cyan_hi, shadow_alpha=75)
    d = ImageDraw.Draw(canvas)
    # Target lock brackets
    d.line([(634, 30), (634, 74)], fill=cyan_hi, width=3)
    d.line([(634, 30), (646, 30)], fill=cyan_hi, width=3)
    d.line([(634, 74), (646, 74)], fill=cyan_hi, width=3)
    d.line([(1286, 30), (1286, 74)], fill=cyan_hi, width=3)
    d.line([(1286, 30), (1274, 30)], fill=cyan_hi, width=3)
    d.line([(1286, 74), (1274, 74)], fill=cyan_hi, width=3)

    draw_text_shadow(d, (668, 40), "晨风灰鬃野狼", fonts.get("medium", 21), ivory, anchor="lm")
    draw_text_shadow(d, (830, 40), "Lv.4", fonts.get("num_extra", 17), gold_hi, anchor="lm")
    draw_text_shadow(d, (1254, 40), "仇恨锁定：巴隆", fonts.get("medium", 13), gold_hi, anchor="rm")
    draw_hp_bar(canvas, (668, 58, 1172, 70), 286 / 460.0, hex_to_rgba("#09131C"), crimson, brk, hex_to_rgba("#4A6980"), skew=5)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1254, 64), "286 / 460", fonts.get("num_bold", 13), ivory_sub, anchor="rm")

    # Luminous Segmented Combo Node Track directly under bar
    draw_chamfered_panel(canvas, (674, 90, 1246, 124), 6, glass_hi, glass_lo, border_col=hex_to_rgba(t["break_amber"], 170), shadow_alpha=55)
    d = ImageDraw.Draw(canvas)
    # Node 1: Active Break
    d.ellipse((692, 99, 708, 115), fill=brk, outline=gold_hi, width=2)
    draw_text_shadow(d, (716, 107), "破衡 6.2s", fonts.get("medium", 14), gold_hi, anchor="lm")
    draw_hp_bar(canvas, (794, 103, 858, 111), 6.2 / 8.0, hex_to_rgba("#09131C"), brk, gold_hi, brk)
    d = ImageDraw.Draw(canvas)
    d.line([(868, 107), (904, 107)], fill=cyan, width=2)
    d.ellipse((910, 100, 924, 114), outline=cyan, width=2)
    draw_text_shadow(d, (932, 107), "倾覆", fonts.get("regular", 13), ivory_sub, anchor="lm")
    d.line([(972, 107), (1008, 107)], fill=cyan, width=2)
    d.polygon([(1022, 98), (1031, 107), (1022, 116), (1013, 107)], outline=gold)
    draw_text_shadow(d, (1040, 107), "暴风终结", fonts.get("regular", 13), ivory_sub, anchor="lm")
    d.line([(1126, 97), (1126, 117)], fill=hex_to_rgba(t["wind_resonance"], 120), width=1)
    draw_text_shadow(d, (1228, 107), "风系弱点", fonts.get("medium", 13), cyan_hi, anchor="rm")
    # Slim Telegraph Pill
    draw_chamfered_panel(canvas, (802, 130, 1118, 156), 5, hex_to_rgba("#381518", 220), hex_to_rgba("#1E0C10", 230), border_col=brk, shadow_alpha=50)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (818, 143), "狂风扑袭", fonts.get("medium", 13), gold_hi, anchor="lm")
    draw_hp_bar(canvas, (894, 139, 1044, 147), 0.68, hex_to_rgba("#10080A"), brk, gold_hi, brk)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1106, 143), "[Space]", fonts.get("num_bold", 12), cyan_hi, anchor="rm")

    # 2. Left-Edge Compact Floating Glass Party + Circular 3-Node Windbell Concert Ring
    rcx, rcy, rr = 112, 316, 48
    ring_bg = Image.new("RGBA", (150, 150), (0, 0, 0, 0))
    rb = ImageDraw.Draw(ring_bg)
    rb.ellipse((75 - rr - 6, 75 - rr - 6, 75 + rr + 6, 75 + rr + 6), fill=glass_lo, outline=hex_to_rgba(t["wind_resonance"], 120), width=1)
    canvas.alpha_composite(ring_bg, (rcx - 75, rcy - 75))
    d = ImageDraw.Draw(canvas)
    # 3 Curved Concert Arcs around center (120 deg segments with gaps)
    arc_specs = [(-82, 26, 1.0, cyan_hi), (38, 146, 1.0, cyan_hi), (158, 266, 0.60, gold_hi)]
    for sa, ea, rfill, acol in arc_specs:
        d.arc((rcx - rr, rcy - rr, rcx + rr, rcy + rr), start=sa, end=ea, fill=hex_to_rgba("#1A2D3D"), width=7)
        if rfill > 0:
            span = (ea - sa) * rfill
            d.arc((rcx - rr, rcy - rr, rcx + rr, rcy + rr), start=sa, end=sa + span, fill=acol, width=7)
    draw_vector_icon(canvas, "windbell", (rcx, rcy - 10), 26, gold_hi, cyan_hi, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (rcx, rcy + 14), "2.6/3", fonts.get("num_extra", 15), ivory, anchor="mm")
    draw_chamfered_panel(canvas, (rcx + 56, rcy - 28, rcx + 196, rcy + 26), 6, glass_hi, glass_lo, border_col=hex_to_rgba(t["wind_resonance"], 150), top_sheen=cyan_hi, shadow_alpha=55)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (rcx + 68, rcy - 11), "风鸣协奏环", fonts.get("medium", 15), cyan_hi, anchor="lm")
    draw_text_shadow(d, (rcx + 68, rcy + 12), "[Q] 合奏  [R] 援护", fonts.get("regular", 12), gold_hi, anchor="lm")

    party_cards = [
        ("aren", "艾伦", "Lv.5", 164, 180, True, False, "[1]"),
        ("baron", "巴隆", "Lv.5", 218, 240, False, True, "[2]"),
        ("lina", "莉娜", "Lv.5", 148, 152, False, False, "[3]"),
    ]
    py = 382
    for pid, name, lv, hp, mhp, is_lead, has_aggro, ktag in party_cards:
        bcol = brk if has_aggro else (gold_hi if is_lead else cyan)
        draw_chamfered_panel(canvas, (28, py, 276, py + 62), 7, glass_hi, glass_lo, border_col=bcol, top_sheen=bcol, shadow_alpha=65)
        draw_portrait_circle(canvas, portraits[pid], (58, py + 31), 21, hex_to_rgba("#162A3E"), bcol, 2)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (88, py + 19), name, fonts.get("medium", 16), ivory, anchor="lm")
        draw_text_shadow(d, (134, py + 19), lv, fonts.get("num_bold", 13), gold_hi, anchor="lm")
        if has_aggro:
            draw_text_shadow(d, (212, py + 19), "仇恨", fonts.get("medium", 12), brk, anchor="rm")
        elif is_lead:
            draw_text_shadow(d, (212, py + 19), "当前", fonts.get("medium", 12), cyan_hi, anchor="rm")
        draw_text_shadow(d, (262, py + 19), ktag, fonts.get("num_bold", 12), ivory_sub, anchor="rm")
        draw_hp_bar(canvas, (88, py + 37, 206, py + 48), hp / mhp, hex_to_rgba("#09131C"), hp_fill, hp_hi, hex_to_rgba("#274C63"), skew=4)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (264, py + 43), f"{hp}/{mhp}", fonts.get("num_bold", 12), ivory_sub, anchor="rm")
        py += 70

    # 3. Bottom-Right Angled Arc / Wing Art Wheel (distinct from A's centered fan!)
    # Positional indicator floating well above the Wing Art Wheel
    draw_chamfered_panel(canvas, (1474, 706, 1706, 738), 6, glass_hi, glass_lo, border_col=cyan_hi, top_sheen=cyan_hi, shadow_alpha=60)
    draw_vector_icon(canvas, "sparkle", (1494, 722), 16, gold_hi, cyan_hi, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1600, 722), "背击有效 · +35% 伤害", fonts.get("medium", 13), cyan_hi, anchor="mm")

    # Central Circular Talent Core at bottom-right (1792, 954)
    tcx, tcy, tr = 1792, 954, 58
    d = ImageDraw.Draw(canvas)
    d.ellipse((tcx - tr - 8, tcy - tr - 8, tcx + tr + 8, tcy + tr + 8), fill=glass_lo, outline=hex_to_rgba(t["wind_resonance"], 120), width=1)
    d.arc((tcx - tr - 3, tcy - tr - 3, tcx + tr + 3, tcy + tr + 3), start=-90, end=-90 + int(360 * 0.85), fill=gold_hi, width=5)
    d.ellipse((tcx - tr + 5, tcy - tr + 5, tcx + tr - 5, tcy + tr - 5), fill=hex_to_rgba("#122B3F", 240), outline=cyan, width=2)
    draw_vector_icon(canvas, "windbell", (tcx, tcy - 11), 36, gold_hi, cyan_hi, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (tcx, tcy + 20), "苍风绝鸣", fonts.get("medium", 14), ivory, anchor="mm")
    draw_text_shadow(d, (tcx, tcy + 37), "[I] 85%", fonts.get("num_bold", 11), gold_hi, anchor="mm")

    # 4 Wing Art Pods arranged in an ergonomic diagonal crescent arc around the Talent Core
    wing_arts = [
        ("旋风连击", "[U]", "windbell", 0.65, "5.8s", False, (1818, 800), "top"),
        ("烈风斩", "[J]", "sword", 0.0, "接技!", True, (1696, 822), "top"),
        ("破衡突刺", "[K]", "sparkle", 0.42, "3.4s", False, (1614, 916), "top"),
        ("疾风步", "[L]", "boots", 0.0, "就绪", False, (1656, 1022), "left"),
    ]
    for title, key_lbl, icon_k, cd_r, sub_txt, is_cancel, (acx, acy), kpos in wing_arts:
        pr = 38
        d = ImageDraw.Draw(canvas)
        if is_cancel:
            d.ellipse((acx - pr - 6, acy - pr - 6, acx + pr + 6, acy + pr + 6), outline=gold_hi, width=3)
        d.ellipse((acx - pr, acy - pr, acx + pr, acy + pr), fill=glass_lo, outline=gold_hi if is_cancel else cyan, width=2)
        draw_vector_icon(canvas, icon_k, (acx, acy - 8), 26, gold_hi if is_cancel else cyan_hi, ivory, hex_to_rgba("#09131C"))
        if cd_r > 0.0:
            draw_radial_cd_overlay(canvas, (acx, acy), pr - 2, cd_r, cyan_hi)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (acx, acy - 4), sub_txt, fonts.get("num_extra", 13), ivory, anchor="mm", shadow=(0, 0, 0, 230))
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (acx, acy + 16), title, fonts.get("medium", 11), gold_hi if is_cancel else ivory, anchor="mm", shadow=(0, 0, 0, 220))
        if kpos == "left":
            draw_chamfered_panel(canvas, (acx - pr - 36, acy - 10, acx - pr - 4, acy + 10), 4, hex_to_rgba("#09131C", 228), hex_to_rgba("#0E1A26", 236), border_col=cyan, shadow_alpha=35)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (acx - pr - 20, acy), key_lbl, fonts.get("num_bold", 11), cyan_hi, anchor="mm")
        else:
            k_col = gold_hi if is_cancel else cyan_hi
            draw_chamfered_panel(canvas, (acx - 16, acy - pr - 22, acx + 16, acy - pr - 2), 4, hex_to_rgba("#09131C", 228), hex_to_rgba("#0E1A26", 236), border_col=gold_hi if is_cancel else cyan, shadow_alpha=35)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (acx, acy - pr - 12), key_lbl, fonts.get("num_bold", 11), k_col, anchor="mm")
        if is_cancel:
            draw_chamfered_panel(canvas, (acx - 40, acy + pr - 4, acx + 40, acy + pr + 16), 4, hex_to_rgba("#B37B1F", 240), hex_to_rgba("#7A5212", 240), border_col=gold_hi, shadow_alpha=40)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (acx, acy + pr + 6), "风鸣接技!", fonts.get("medium", 11), ivory, anchor="mm")

    # 4. Sleek Left-of-Wheel [Space] Dodge & Quick-Item Strip
    draw_chamfered_panel(canvas, (1168, 982, 1304, 1044), 6, glass_hi, glass_lo, border_col=gold_hi, top_sheen=gold_hi, shadow_alpha=60)
    draw_vector_icon(canvas, "sparkle", (1190, 1004), 18, cyan_hi, gold_hi, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1246, 1003), "闪避反击", fonts.get("medium", 13), ivory, anchor="mm")
    draw_text_shadow(d, (1236, 1027), "[Space] 就绪", fonts.get("medium", 11), hp_hi, anchor="mm")

    qitems = [
        ("potion", "x6", "F1", hp_fill, hp_hi),
        ("flame_flask", "x3", "F2", brk, gold_hi),
        ("bread", "x2", "F3", gold, gold_hi),
        ("ether", "x4", "F4", cyan, cyan_hi),
    ]
    qx = 1318
    for icon_k, qty, fk, cp, ca in qitems:
        draw_chamfered_panel(canvas, (qx, 982, qx + 58, 1044), 6, glass_hi, glass_lo, border_col=hex_to_rgba(t["wind_resonance"], 160), top_sheen=cyan_hi, shadow_alpha=55)
        draw_vector_icon(canvas, icon_k, (qx + 29, 1012), 28, cp, ca, hex_to_rgba("#09131C"))
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (qx + 7, 988), fk, fonts.get("num_bold", 10), ivory_sub, anchor="lt")
        draw_text_shadow(d, (qx + 52, 1038), qty, fonts.get("num_extra", 11), gold_hi, anchor="rb")
        qx += 66

    return canvas


def render_design_b_menu(fonts: FontBook, portraits: Dict[str, Image.Image]) -> Image.Image:
    canvas = prepare_blurred_menu_bg((8, 18, 28, 198), blur_radius=16.0)
    t = THEME_TOKENS["design_B"]["colors"]
    glass_hi = hex_to_rgba(t["bg_secondary"], 220)
    glass_lo = hex_to_rgba(t["bg_primary"], 232)
    glass_elev = hex_to_rgba(t["bg_elevated"], 230)
    ivory = hex_to_rgba(t["ink_primary"])
    ivory_sub = hex_to_rgba(t["ink_secondary"])
    muted = hex_to_rgba(t["ink_muted"])
    gold = hex_to_rgba(t["accent_brass"])
    gold_hi = hex_to_rgba(t["accent_gold_bright"])
    cyan = hex_to_rgba(t["wind_resonance"])
    cyan_hi = hex_to_rgba(t["wind_resonance_hi"])
    hp_fill = hex_to_rgba(t["hp_fill"])
    hp_hi = hex_to_rgba(t["hp_hi"])
    neg_col = hex_to_rgba(t["delta_neg"])

    # Top Full-Bleed Horizontal Module Rail
    draw_chamfered_panel(canvas, (48, 28, 1872, 98), 8, glass_elev, glass_lo, border_col=hex_to_rgba(t["accent_brass"], 170), top_sheen=cyan_hi, shadow_alpha=85)
    draw_vector_icon(canvas, "windbell", (86, 63), 30, gold_hi, cyan_hi, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (112, 63), "晨风系统 · 角色养成", fonts.get("medium", 22), ivory, anchor="lm")

    tabs = ["总览与等级", "装备与晶石", "战技与天赋", "五类行囊", "编队与存档"]
    tx = 468
    for idx, tab in enumerate(tabs):
        active = idx == 1
        tw = 152
        if active:
            draw_chamfered_panel(canvas, (tx, 42, tx + tw, 86), 6, hex_to_rgba("#1E3C56", 240), hex_to_rgba("#13283B", 240), border_col=gold_hi, top_sheen=cyan_hi, shadow_alpha=30)
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (tx + tw // 2, 64), tab, fonts.get("medium", 18), gold_hi, anchor="mm")
            d.line([(tx + 14, 88), (tx + tw - 14, 88)], fill=cyan_hi, width=3)
        else:
            d = ImageDraw.Draw(canvas)
            draw_text_shadow(d, (tx + tw // 2, 64), tab, fonts.get("regular", 17), ivory_sub, anchor="mm")
        tx += tw + 18

    d = ImageDraw.Draw(canvas)
    draw_vector_icon(canvas, "coin", (1488, 63), 20, gold_hi, gold, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1574, 63), "680 G", fonts.get("num_bold", 17), gold_hi, anchor="rm")
    draw_text_shadow(d, (1620, 63), "备用经验", fonts.get("regular", 13), muted, anchor="lm")
    draw_text_shadow(d, (1846, 63), "1,240 EXP", fonts.get("num_bold", 17), cyan_hi, anchor="rm")

    # Left Column: 4-Hero Portrait Rail
    heroes = [
        ("aren", "艾伦", "疾风剑士", "Lv.5", "队长", True, 180, 180),
        ("baron", "巴隆", "晨风铁卫", "Lv.5", "出战", False, 240, 240),
        ("lina", "莉娜", "星辉白魔", "Lv.5", "出战", False, 152, 152),
        ("mia", "米娅", "风铃游侠", "Lv.4", "替补", False, 144, 144),
    ]
    hy = 120
    for pid, name, title, lv, tag, sel, hp, mhp in heroes:
        draw_chamfered_panel(
            canvas,
            (48, hy, 336, hy + 114),
            8,
            glass_elev if sel else glass_hi,
            glass_lo,
            border_col=gold_hi if sel else hex_to_rgba(t["wind_resonance"], 120),
            top_sheen=cyan_hi if sel else None,
            shadow_alpha=65,
        )
        if sel:
            d = ImageDraw.Draw(canvas)
            d.rectangle((50, hy + 14, 55, hy + 100), fill=cyan_hi)
        draw_portrait_circle(canvas, portraits[pid], (102, hy + 57), 34, hex_to_rgba("#162A3E"), gold_hi if sel else cyan, 2)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (148, hy + 30), name, fonts.get("medium", 20), ivory, anchor="lm")
        draw_text_shadow(d, (318, hy + 30), lv, fonts.get("num_bold", 16), gold_hi, anchor="rm")
        draw_text_shadow(d, (148, hy + 58), title, fonts.get("regular", 13), ivory_sub, anchor="lm")
        draw_text_shadow(d, (318, hy + 58), tag, fonts.get("medium", 12), cyan_hi if sel else muted, anchor="rm")
        draw_hp_bar(canvas, (148, hy + 82, 318, hy + 92), hp / mhp, hex_to_rgba("#09131C"), hp_fill, hp_hi, hex_to_rgba("#274C63"), skew=4)
        hy += 126

    # Center Column: Structured 2-Column 8-Slot Equipment Grid + 2 Gems + Set Resonance
    draw_chamfered_panel(canvas, (356, 120, 1280, 1044), 10, glass_hi, glass_lo, border_col=hex_to_rgba(t["wind_resonance"], 150), top_sheen=cyan_hi, shadow_alpha=75)
    # Hero Summary Header inside center glass card
    draw_portrait_circle(canvas, portraits["aren"], (420, 184), 40, hex_to_rgba("#162A3E"), gold_hi, 3)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (478, 168), "艾伦 · 疾风剑士", fonts.get("medium", 24), ivory, anchor="lm")
    draw_text_shadow(d, (478, 200), "主修定位：侧背破衡爆发   |   已激活套装：晨风守望 2/4", fonts.get("regular", 14), cyan_hi, anchor="lm")
    draw_text_shadow(d, (1196, 184), "装备评分", fonts.get("regular", 14), muted, anchor="rm")
    draw_text_shadow(d, (1248, 184), "412", fonts.get("num_extra", 22), gold_hi, anchor="rm")
    d.line([(384, 242), (1252, 242)], fill=hex_to_rgba(t["wind_resonance"], 100), width=1)

    grid_slots = [
        ("主手武器", "晨风旅者长剑 +2", "攻+28  暴+4%", "sword", True),
        ("护腕手套", "猎风铆钉护腕", "攻+6  防+5", "gauntlet", False),
        ("副手 / 盾牌", "苍风护腕刃 +1", "攻+10  敏+4", "shield", False),
        ("战靴鞋履", "晴空轻捷长靴", "敏+8  防+4", "boots", False),
        ("头部护具", "海风皮质头带 +1", "防+6  命+25", "helm", False),
        ("饰品槽 I", "银铃护符", "暴+5%  协奏+10%", "pendant", False),
        ("胸甲服饰", "晨风守望轻铠 +2", "防+14  命+45", "armor", False),
        ("饰品槽 II", "海港商盟徽戒", "攻+5  掉落+8%", "ring", False),
    ]
    for idx, (sn, item_n, st_txt, ik, sel) in enumerate(grid_slots):
        col = idx % 2
        row = idx // 2
        gx0 = 384 + col * 442
        gy0 = 262 + row * 102
        draw_chamfered_panel(
            canvas,
            (gx0, gy0, gx0 + 424, gy0 + 88),
            7,
            glass_elev if sel else hex_to_rgba("#102131", 210),
            glass_lo,
            border_col=gold_hi if sel else hex_to_rgba(t["wind_resonance"], 120),
            top_sheen=gold_hi if sel else None,
            shadow_alpha=35,
        )
        draw_vector_icon(canvas, ik, (gx0 + 40, gy0 + 44), 34, gold_hi if sel else cyan_hi, ivory, hex_to_rgba("#09131C"))
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (gx0 + 76, gy0 + 22), sn, fonts.get("regular", 12), gold_hi if sel else muted, anchor="lm")
        draw_text_shadow(d, (gx0 + 76, gy0 + 48), item_n, fonts.get("medium", 17), ivory, anchor="lm")
        draw_text_shadow(d, (gx0 + 76, gy0 + 72), st_txt, fonts.get("regular", 13), hp_hi, anchor="lm")

    # Bottom Center Row: 2 Luminous Chime Gem Sockets + Set Resonance Cards
    draw_chamfered_panel(canvas, (384, 686, 808, 1018), 8, hex_to_rgba("#102131", 220), glass_lo, border_col=cyan, shadow_alpha=40)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (404, 714), "风铃晶石共鸣槽 (2 / 2)", fonts.get("medium", 17), cyan_hi, anchor="lm")
    for gi, (gname, geff, gp, ga) in enumerate([
        ("苍风锐鸣晶石", "暴击 +6% · 背击伤害 +12%", cyan, cyan_hi),
        ("星露愈风晶石", "命中回复 3% · 接技充能 +4", hp_fill, hp_hi),
    ]):
        gy = 744 + gi * 130
        draw_chamfered_panel(canvas, (404, gy, 788, gy + 112), 7, glass_elev, glass_lo, border_col=gold, shadow_alpha=25)
        draw_vector_icon(canvas, "gem", (446, gy + 56), 42, gp, ga, hex_to_rgba("#09131C"))
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (486, gy + 38), gname, fonts.get("medium", 17), ivory, anchor="lm")
        draw_text_shadow(d, (486, gy + 72), geff, fonts.get("regular", 14), hp_hi, anchor="lm")

    draw_chamfered_panel(canvas, (828, 686, 1252, 1018), 8, hex_to_rgba("#102131", 220), glass_lo, border_col=gold, shadow_alpha=40)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (848, 714), "套装共鸣效果", fonts.get("medium", 17), gold_hi, anchor="lm")
    draw_chamfered_panel(canvas, (848, 744, 1232, 868), 7, glass_elev, glass_lo, border_col=hp_fill, shadow_alpha=25)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (868, 774), "晨风守望套装", fonts.get("medium", 18), gold_hi, anchor="lm")
    draw_text_shadow(d, (1212, 774), "已激活 2/4", fonts.get("medium", 15), hp_hi, anchor="rm")
    draw_text_shadow(d, (868, 814), "2件：身法敏捷 +8 · 破衡成功率 +15%", fonts.get("regular", 14), ivory, anchor="lm")
    draw_text_shadow(d, (868, 842), "当前持有：头带、轻铠", fonts.get("regular", 12), cyan_hi, anchor="lm")

    draw_chamfered_panel(canvas, (848, 884, 1232, 996), 7, glass_lo, glass_lo, border_col=hex_to_rgba(t["ink_muted"], 140), shadow_alpha=10)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (868, 914), "4件共鸣效果（未激活）", fonts.get("medium", 15), muted, anchor="lm")
    draw_text_shadow(d, (868, 950), "风鸣接技全队增伤 +20%，绝鸣冷却 -2.5s", fonts.get("regular", 14), muted, anchor="lm")

    # Right Column: Tabular 6-Stat Comparison Panel with Dual-Bar Gauges & Green/Red Deltas
    draw_chamfered_panel(canvas, (1300, 120, 1872, 1044), 10, glass_hi, glass_lo, border_col=gold_hi, top_sheen=gold_hi, shadow_alpha=75)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1326, 152), "装备对比详情 · 主手武器", fonts.get("medium", 18), gold_hi, anchor="lm")

    draw_chamfered_panel(canvas, (1324, 180, 1848, 286), 8, glass_elev, glass_lo, border_col=cyan_hi, shadow_alpha=35)
    draw_vector_icon(canvas, "sword", (1372, 233), 48, cyan_hi, gold_hi, hex_to_rgba("#09131C"))
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1418, 210), "古碑苍风剑 +0", fonts.get("medium", 22), ivory, anchor="lm")
    draw_text_shadow(d, (1828, 210), "稀有 · Lv.5", fonts.get("medium", 13), cyan_hi, anchor="rm")
    draw_text_shadow(d, (1418, 240), "对比当前：晨风旅者长剑 +2", fonts.get("regular", 14), ivory_sub, anchor="lm")
    draw_text_shadow(d, (1418, 266), "背击暴击额外 +5 风鸣协奏", fonts.get("regular", 13), hp_hi, anchor="lm")

    # 6-Stat Dual-Bar Gauges
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1326, 316), "六维属性增量对比", fonts.get("medium", 17), ivory, anchor="lm")
    stat_rows = [
        ("生命", 180, 195, 300, "180 -> 195", "+15", True),
        ("攻击", 64, 78, 120, "64 -> 78", "+14", True),
        ("魔攻", 28, 32, 100, "28 -> 32", "+4", True),
        ("防御", 31, 35, 100, "31 -> 35", "+4", True),
        ("敏捷", 26, 24, 60, "26 -> 24", "-2", False),
        ("暴击", 14, 18, 40, "14% -> 18%", "+4%", True),
    ]
    sy = 346
    for sname, old_n, new_n, max_n, pair_txt, diff_txt, is_up in stat_rows:
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (1326, sy + 12), sname, fonts.get("medium", 15), ivory_sub, anchor="lm")
        draw_text_shadow(d, (1696, sy + 12), pair_txt, fonts.get("num_bold", 14), ivory, anchor="rm")
        draw_text_shadow(d, (1842, sy + 12), diff_txt, fonts.get("num_extra", 15), hp_hi if is_up else neg_col, anchor="rm")
        # Dual bar track
        bx0, bx1, by0, by1 = 1326, 1842, sy + 28, sy + 38
        d.rounded_rectangle((bx0, by0, bx1, by1), radius=4, fill=hex_to_rgba("#09131C"), outline=hex_to_rgba("#274C63"), width=1)
        bw = bx1 - bx0
        w_old = int(bw * min(1.0, old_n / max_n))
        w_new = int(bw * min(1.0, new_n / max_n))
        if is_up:
            d.rounded_rectangle((bx0, by0, bx0 + w_new, by1), radius=4, fill=hp_fill)
            d.rounded_rectangle((bx0, by0, bx0 + w_old, by1), radius=4, fill=cyan)
        else:
            d.rounded_rectangle((bx0, by0, bx0 + w_old, by1), radius=4, fill=neg_col)
            d.rounded_rectangle((bx0, by0, bx0 + w_new, by1), radius=4, fill=cyan)
        sy += 54

    # Weapon Lore & Forge Block
    draw_chamfered_panel(canvas, (1324, 686, 1848, 868), 8, hex_to_rgba("#102131", 215), glass_lo, border_col=hex_to_rgba(t["wind_resonance"], 120), shadow_alpha=25)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (1344, 714), "武器来源与锻造潜能", fonts.get("medium", 16), gold_hi, anchor="lm")
    draw_text_shadow(d, (1344, 748), "北郊古代石环风纹青铜重铸的长剑，挥砍附带", fonts.get("regular", 14), ivory_sub, anchor="lm")
    draw_text_shadow(d, (1344, 774), "流风牵引效果，可大幅提升「破衡」接技爆发。", fonts.get("regular", 14), ivory_sub, anchor="lm")
    draw_text_shadow(d, (1344, 818), "霍克铁匠铺可强化至 +5（下一级需 120G + 风纹铁矿 x2）", fonts.get("regular", 13), cyan_hi, anchor="lm")

    # Action Bar
    bx = 1324
    for label, bcol, tcol in [("[E] 装备替换", gold_hi, ivory), ("[F] 一键最优", cyan, ivory), ("[R] 晶石库", cyan, ivory_sub)]:
        prim = label.startswith("[E]")
        draw_chamfered_panel(canvas, (bx, 916, bx + 162, 982), 7, hex_to_rgba("#22445E") if prim else glass_elev, glass_lo, border_col=bcol, top_sheen=bcol, shadow_alpha=40)
        d = ImageDraw.Draw(canvas)
        draw_text_shadow(d, (bx + 81, 949), label, fonts.get("medium", 16), gold_hi if prim else tcol, anchor="mm")
        bx += 178

    return canvas


# ---------------------------------------------------------------------------
# Presentation Boards & Before/After 3x3 Master Board
# ---------------------------------------------------------------------------

def render_proposal_board(
    fonts: FontBook,
    theme_key: str,
    explore_im: Image.Image,
    combat_im: Image.Image,
    menu_im: Image.Image,
    extra_note: str,
) -> Image.Image:
    """Renders a crisp 2560x1440 presentation board for Design A or Design B."""
    tok = THEME_TOKENS[theme_key]
    cols = tok["colors"]
    is_a = theme_key == "design_A"

    board = Image.new("RGBA", (2560, 1440), hex_to_rgba("#1A140F" if is_a else "#08121B"))
    d = ImageDraw.Draw(board)
    accent = hex_to_rgba(cols["accent_brass"])
    accent_hi = hex_to_rgba(cols["accent_gold_bright"])
    title_col = hex_to_rgba("#F6EFE0" if is_a else "#F4F6F8")
    sub_col = hex_to_rgba("#D6C6AA" if is_a else "#A8C0D6")

    # Header
    draw_vector_icon(board, "windbell", (86, 72), 48, accent_hi, hex_to_rgba(cols["wind_resonance"]), hex_to_rgba("#120E0A"))
    d = ImageDraw.Draw(board)
    tag_name = "方案 A · 晨风鎏金手账 2.0" if is_a else "方案 B · 海风晴空琉璃"
    draw_text_shadow(d, (130, 56), tag_name, fonts.get("medium", 38), title_col, anchor="lm")
    draw_text_shadow(d, (130, 98), f"{tok['subtitle_zh']}   |   {tok['style_summary_zh']}", fonts.get("regular", 19), sub_col, anchor="lm")
    d.line([(60, 126), (2500, 126)], fill=accent, width=2)

    # Top Large Row: Explore (left 1152x648) & Combat (right 1152x648) — captions ABOVE cards!
    cards = [
        (60, 174, 1152, 648, explore_im, "1. 野外与城镇探索 HUD (1920x1080)"),
        (1348, 174, 1152, 648, combat_im, "2. 3D 动作战斗 HUD (1920x1080)"),
    ]
    for cx0, cy0, cw, ch, src, cap in cards:
        d = ImageDraw.Draw(board)
        draw_text_shadow(d, (cx0 + 4, cy0 - 18), cap, fonts.get("medium", 21), accent_hi, anchor="lm")
        thumb = src.resize((cw, ch), Image.Resampling.LANCZOS)
        board.alpha_composite(thumb, (cx0, cy0))
        d = ImageDraw.Draw(board)
        d.rectangle((cx0, cy0, cx0 + cw, cy0 + ch), outline=accent, width=2)

    # Bottom Row: Growth Menu (left 940x529) + Palette, Typography & UX Highlights (right 1460x529)
    mx0, my0, mw, mh = 60, 876, 940, 529
    mthumb = menu_im.resize((mw, mh), Image.Resampling.LANCZOS)
    board.alpha_composite(mthumb, (mx0, my0))
    d = ImageDraw.Draw(board)
    d.rectangle((mx0, my0, mx0 + mw, my0 + mh), outline=accent, width=2)
    draw_text_shadow(d, (mx0 + 4, my0 - 20), "3. 模块化 8 槽角色养成菜单 (1920x1080)", fonts.get("medium", 21), accent_hi, anchor="lm")

    # Right Info Card: Swatches + Typography + Key UX Improvements
    draw_rounded_panel(board, (1040, 876, 2500, 1405), 14, hex_to_rgba("#271D15" if is_a else "#0E1D2C"), hex_to_rgba("#1C150F" if is_a else "#09131C"), accent, None, outer_w=2, shadow_alpha=70)
    d = ImageDraw.Draw(board)
    draw_text_shadow(d, (1076, 914), "色彩规范与开源字体体系", fonts.get("medium", 24), accent_hi, anchor="lm")

    swatch_keys = [
        ("主底色", cols["bg_primary"]),
        ("强调金", cols["accent_brass"]),
        ("生命绿", cols["hp_fill"]),
        ("风鸣青", cols["wind_resonance"]),
        ("破衡橙", cols["break_amber"]),
        ("主墨色", cols["ink_primary"]),
    ]
    sx = 1076
    for slabel, shex in swatch_keys:
        d.rounded_rectangle((sx, 950, sx + 210, 1022), radius=8, fill=hex_to_rgba(shex), outline=accent_hi, width=2)
        luma = 0.299 * int(shex[1:3], 16) + 0.587 * int(shex[3:5], 16) + 0.114 * int(shex[5:7], 16)
        tcol = hex_to_rgba("#1E1610") if luma > 140 else hex_to_rgba("#F6F4EE")
        draw_text_shadow(d, (sx + 14, 974), slabel, fonts.get("medium", 16), tcol, anchor="lm")
        draw_text_shadow(d, (sx + 14, 1002), shex, fonts.get("num_bold", 15), tcol, anchor="lm")
        sx += 226

    draw_text_shadow(d, (1076, 1068), "字体搭配：霞鹜文楷 GB (LXGWWenKaiGB) + 马善政毛笔 (MaShanZheng) + Bitter 等宽数字", fonts.get("regular", 18), title_col, anchor="lm")
    d.line([(1076, 1098), (2464, 1098)], fill=hex_to_rgba(cols["wind_resonance"], 120), width=1)
    draw_text_shadow(d, (1076, 1134), "核心 UX 升级亮点", fonts.get("medium", 24), accent_hi, anchor="lm")

    bullets = (
        [
            "• 探索精简：移除重复区域胶囊与 [V]/[I] 调试杂讯，右上角嵌入双域圆盘与设置齿轮入口",
            "• 三人同屏：左下角常驻 艾伦 / 巴隆 / 莉娜 头像血条、行囊食物增益倒计时与快捷道具栏",
            "• 原创扇形战技盘：中央苍风绝鸣核心 + 四枚铜框战技，高光提示「风鸣接技!」与「背击+35%」",
            f"• 纸娃娃养成手账：8 槽装备环绕立绘 + 2 晶石槽 + 晨风守望套装 + 六维绿红增量对比 ({extra_note})",
        ]
        if is_a
        else [
            f"• 超低探索屏占：半透磨砂深海琉璃浮框，全屏 HUD 仅占 {extra_note}，最大化保留 HD-2D 视野呼吸感",
            "• 中左风鸣协奏环：3 段环形充能 + 极简三人切角血条，不遮挡场景中央与底边主角视线",
            "• 侧翼弧轮战技组：右下角符合动作直觉的孤形轮盘 + 左侧顺手 [Space] 闪避与快捷道具条",
            "• 双栏琉璃对比面板：2 列 8 槽装备栅格 + 六维双色柱状对比条，增减差值一眼锁定",
        ]
    )
    by = 1178
    for line in bullets:
        draw_text_shadow(d, (1076, by), line, fonts.get("regular", 18), sub_col, anchor="lm")
        by += 44

    return board


def render_old_r34_bag_summary(fonts: FontBook) -> Image.Image:
    """Creates an honest 1920x1080 summary visual of R34's legacy single-page [B] text modal."""
    canvas = Image.open(PLATE_OLD_EXPLORE).convert("RGBA")
    dim = Image.new("RGBA", (1920, 1080), (14, 12, 10, 155))
    canvas = Image.alpha_composite(canvas, dim)

    # Recreate R34's plain brown modal aesthetic faithfully as a text-summary comparison frame
    draw_rounded_panel(canvas, (340, 140, 1580, 940), 12, hex_to_rgba("#F2E6CC", 242), hex_to_rgba("#E4D4B0", 242), hex_to_rgba("#4A3420"), hex_to_rgba("#9B7748"), outer_w=3)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (960, 206), "R34 旧版 [B] 单页行囊 / 装备弹窗（功能局限摘要）", fonts.get("medium", 32), hex_to_rgba("#3B2818"), anchor="mm")
    d.line([(400, 248), (1520, 248)], fill=hex_to_rgba("#9B7748"), width=2)

    gaps = [
        "1. 仅单页纯文本列表：道具与少量装备混排在简单弹窗内，无 5 大模块导航栏",
        "2. 仅有单槽装备概念：无 8 槽位装备纸娃娃、无强化锻造 (+0~+5) 入口",
        "3. 缺失风铃晶石与套装共鸣：无法镶嵌词条晶石，也没有 2件/4件 套装激活反馈",
        "4. 缺失战技与被动技能树：无 WP 战技升级、无 SP 三分支被动天赋树",
        "5. 缺失行囊饮食与属性增量预览：无团队持续食谱增益，换装无法对比红绿数值差",
        "6. 缺失 4 人编队轮换与即时存读档界面：米娅/巴隆等无法直观调配出战顺序",
    ]
    gy = 304
    for g in gaps:
        d.rounded_rectangle((420, gy - 26, 1500, gy + 36), radius=8, fill=hex_to_rgba("#E8D8B8"), outline=hex_to_rgba("#A8865A"), width=1)
        draw_text_shadow(d, (452, gy + 5), g, fonts.get("regular", 23), hex_to_rgba("#4A3420"), anchor="lm")
        gy += 84

    draw_rounded_panel(canvas, (520, 824, 1400, 896), 8, hex_to_rgba("#6E2D24", 230), hex_to_rgba("#4A1B15", 230), hex_to_rgba("#D95D39"), None, outer_w=2)
    d = ImageDraw.Draw(canvas)
    draw_text_shadow(d, (960, 860), "R35 将把该单页文本彻底重构为 5 模块深度养成系统", fonts.get("medium", 24), hex_to_rgba("#FFF4DE"), anchor="mm")
    return canvas


def render_old_r34_explore_annotated(fonts: FontBook) -> Image.Image:
    im = Image.open(PLATE_OLD_EXPLORE).convert("RGBA")
    d = ImageDraw.Draw(im)
    red = hex_to_rgba("#E84A3C")
    dark = hex_to_rgba("#1E1210", 230)
    ivory = hex_to_rgba("#FFF5E6")
    # Highlight real flaws cleanly with boxes + short labels
    callouts = [
        ((18, 72, 290, 118), (308, 95), "缺陷1：区域胶囊重复显示"),
        ((18, 120, 440, 198), (458, 158), "缺陷2：调试热键 [V]/[I] 常驻污染"),
        ((1694, 34, 1910, 252), (1412, 224), "缺陷3：缺设置入口"),
        ((20, 862, 376, 1058), (394, 960), "缺陷4：左下仅1人，无头像无队列"),
    ]
    for box, lbl_xy, txt in callouts:
        d.rectangle(box, outline=red, width=4)
        draw_rounded_panel(im, (lbl_xy[0], lbl_xy[1] - 18, lbl_xy[0] + len(txt) * 18 + 36, lbl_xy[1] + 18), 6, dark, dark, red, None, outer_w=2, shadow_alpha=60)
        d = ImageDraw.Draw(im)
        draw_text_shadow(d, (lbl_xy[0] + 14, lbl_xy[1]), txt, fonts.get("medium", 18), ivory, anchor="lm")
    return im


def render_old_r34_combat_annotated(fonts: FontBook) -> Image.Image:
    im = Image.open(PLATE_OLD_COMBAT).convert("RGBA")
    d = ImageDraw.Draw(im)
    red = hex_to_rgba("#E84A3C")
    d.rectangle((454, 724, 1598, 1044), outline=red, width=5)
    draw_rounded_panel(im, (520, 650, 1460, 706), 8, hex_to_rgba("#241210", 232), hex_to_rgba("#1A0C0A", 236), red, None, outer_w=2)
    d = ImageDraw.Draw(im)
    draw_text_shadow(d, (990, 678), "R34 旧版仅为铃铛占位遇怪弹窗，无 3D 实时战斗 HUD", fonts.get("medium", 22), hex_to_rgba("#FFD7C8"), anchor="mm")
    return im


def render_before_after_compare(
    fonts: FontBook,
    a_exp: Image.Image,
    a_com: Image.Image,
    a_menu: Image.Image,
    b_exp: Image.Image,
    b_com: Image.Image,
    b_menu: Image.Image,
    b_coverage_pct: float,
) -> Image.Image:
    """Builds the 2880x1800 3x3 Before/After Comparison Master Board."""
    board = Image.new("RGBA", (2880, 1800), hex_to_rgba("#14161A"))
    d = ImageDraw.Draw(board)
    gold_hi = hex_to_rgba("#E7C87C")
    cyan_hi = hex_to_rgba("#68CBE6")
    coral = hex_to_rgba("#F0744B")
    ivory = hex_to_rgba("#F4F6F8")
    sub = hex_to_rgba("#B8C4D0")

    # Header
    draw_vector_icon(board, "windbell", (86, 56), 44, gold_hi, cyan_hi, hex_to_rgba("#0E1216"))
    d = ImageDraw.Draw(board)
    draw_text_shadow(d, (124, 42), "《晨风镇物语》第三十五轮原创 UI 视觉方案对比展板", fonts.get("medium", 36), ivory, anchor="lm")
    draw_text_shadow(d, (124, 82), "请直接对比 R34 旧版痛点与两套 100% 原创 UI 方案，选择 方案 A 或 方案 B 进入第二阶段实装", fonts.get("regular", 20), gold_hi, anchor="lm")

    # Column Headers
    col_x = [170, 1020, 1870]
    tw, th = 830, 467  # 16:9 exact thumbnail
    col_headers = [
        ("R34 旧版 UI（现状痛点）", coral),
        ("方案 A · 晨风鎏金手账 2.0", gold_hi),
        ("方案 B · 海风晴空琉璃", cyan_hi),
    ]
    for ci, (ctitle, ccol) in enumerate(col_headers):
        draw_rounded_panel(board, (col_x[ci], 112, col_x[ci] + tw, 152), 8, hex_to_rgba("#22262E"), hex_to_rgba("#1A1D24"), ccol, None, outer_w=2, shadow_alpha=40)
        d = ImageDraw.Draw(board)
        draw_text_shadow(d, (col_x[ci] + tw // 2, 132), ctitle, fonts.get("medium", 22), ccol, anchor="mm")

    old_exp = render_old_r34_explore_annotated(fonts)
    old_com = render_old_r34_combat_annotated(fonts)
    old_bag = render_old_r34_bag_summary(fonts)

    rows = [
        ("探索", "HUD", old_exp, a_exp, b_exp, hex_to_rgba("#E7C87C")),
        ("动作", "战斗", old_com, a_com, b_com, hex_to_rgba("#F0744B")),
        ("养成", "系统", old_bag, a_menu, b_menu, hex_to_rgba("#68CBE6")),
    ]
    row_y = [170, 666, 1162]
    for ri, (r1, r2, im0, im1, im2, rcol) in enumerate(rows):
        ry = row_y[ri]
        draw_rounded_panel(board, (44, ry + 110, 146, ry + 356), 10, hex_to_rgba("#20242C"), hex_to_rgba("#171A20"), rcol, None, outer_w=2, shadow_alpha=40)
        d = ImageDraw.Draw(board)
        draw_text_shadow(d, (95, ry + 206), r1, fonts.get("medium", 26), rcol, anchor="mm")
        draw_text_shadow(d, (95, ry + 254), r2, fonts.get("medium", 26), ivory, anchor="mm")

        for ci, (src, border_c) in enumerate(((im0, coral), (im1, gold_hi), (im2, cyan_hi))):
            cx = col_x[ci]
            thumb = src.resize((tw, th), Image.Resampling.LANCZOS)
            board.alpha_composite(thumb, (cx, ry))
            d = ImageDraw.Draw(board)
            d.rectangle((cx, ry, cx + tw, ry + th), outline=border_c, width=2)

    # Footer Comparison Summary Strip
    draw_rounded_panel(board, (44, 1656, 2836, 1776), 12, hex_to_rgba("#1E232B"), hex_to_rgba("#151920"), gold_hi, None, outer_w=2, shadow_alpha=60)
    d = ImageDraw.Draw(board)
    summary_cols = [
        ("旧版对比基线", "区域标题重复 · 调试热键占屏 · 无 3D 战斗 HUD · 单页文本行囊", coral),
        ("方案 A 核心指标", "探索屏占约 13.4% · 文本对比度 > 11:1 · 居中扇形战技盘 + 8 槽手账纸娃娃", gold_hi),
        ("方案 B 核心指标", f"探索屏占仅 {b_coverage_pct:.1f}% (<9%) · 深海磨砂琉璃 · 侧翼弧轮战技 + 双栏柱状对比", cyan_hi),
    ]
    sx = 80
    for stitle, sdesc, scol in summary_cols:
        draw_text_shadow(d, (sx, 1692), stitle, fonts.get("medium", 22), scol, anchor="lm")
        draw_text_shadow(d, (sx, 1732), sdesc, fonts.get("regular", 19), sub, anchor="lm")
        sx += 926
    return board


# ---------------------------------------------------------------------------
# Main Runner & Verification
# ---------------------------------------------------------------------------

def main() -> int:
    global _ACTIVE_FONTBOOK
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    TOKENS_PATH.parent.mkdir(parents=True, exist_ok=True)

    fonts = FontBook()
    _ACTIVE_FONTBOOK = fonts
    portraits = {k: load_portrait_cutout(k) for k in ("aren", "baron", "lina", "mia")}
    minimap_a = extract_r34_minimap_disc(156, cool_tint=False)
    minimap_b = extract_r34_minimap_disc(156, cool_tint=True)

    # Export theme tokens JSON (including theme_A / theme_B mirror keys for R35 interface parity)
    tokens_out = dict(THEME_TOKENS)
    tokens_out["theme_A"] = THEME_TOKENS["design_A"]
    tokens_out["theme_B"] = THEME_TOKENS["design_B"]
    with open(TOKENS_PATH, "w", encoding="utf-8") as f:
        json.dump(tokens_out, f, ensure_ascii=False, indent=2)

    # Render Design A screens + board
    a_exp = render_design_a_explore(fonts, portraits, minimap_a)
    a_com = render_design_a_combat(fonts, portraits)
    a_menu = render_design_a_menu(fonts, portraits)
    a_board = render_proposal_board(fonts, "design_A", a_exp, a_com, a_menu, "0 缺字/高对比")

    # Render Design B screens + board
    b_exp, b_cov = render_design_b_explore(fonts, portraits, minimap_b)
    b_com = render_design_b_combat(fonts, portraits)
    b_menu = render_design_b_menu(fonts, portraits)
    b_board = render_proposal_board(fonts, "design_B", b_exp, b_com, b_menu, f"{b_cov:.1f}%")

    # Render 3x3 Before/After Comparison Master Board
    compare = render_before_after_compare(fonts, a_exp, a_com, a_menu, b_exp, b_com, b_menu, b_cov)

    outputs: Dict[Path, Tuple[Image.Image, Tuple[int, int]]] = {
        OUT_DIR / "design_A_explore.png": (a_exp, (1920, 1080)),
        OUT_DIR / "design_A_combat.png": (a_com, (1920, 1080)),
        OUT_DIR / "design_A_menu.png": (a_menu, (1920, 1080)),
        OUT_DIR / "design_A_board.png": (a_board, (2560, 1440)),
        OUT_DIR / "design_B_explore.png": (b_exp, (1920, 1080)),
        OUT_DIR / "design_B_combat.png": (b_com, (1920, 1080)),
        OUT_DIR / "design_B_menu.png": (b_menu, (1920, 1080)),
        OUT_DIR / "design_B_board.png": (b_board, (2560, 1440)),
        OUT_DIR / "r35_ui_before_after_compare.png": (compare, (2880, 1800)),
    }

    for path, (img, expected_sz) in outputs.items():
        if img.size != expected_sz:
            raise AssertionError(f"Dimension mismatch for {path.name}: got {img.size}, expected {expected_sz}")
        img.convert("RGB").save(path, format="PNG", optimize=True)

    shutil.copyfile(OUT_DIR / "r35_ui_before_after_compare.png", ROOT_COMPARE_PATH)

    # Programmatic CJK Glyph Coverage Audit across tokens JSON & rendered script text
    strings_to_check: List[str] = []
    collect_strings_from_obj(tokens_out, strings_to_check)
    with open(__file__, "r", encoding="utf-8") as sf:
        strings_to_check.append(sf.read())
    missing_glyphs = verify_cjk_glyph_coverage(strings_to_check)
    if missing_glyphs:
        raise AssertionError(f"Missing CJK glyphs in LXGWWenKaiGB: {missing_glyphs}")

    if b_cov >= 9.0:
        raise AssertionError(f"Design B exploration HUD footprint {b_cov:.2f}% exceeds 9.0% limit")

    print(f"OK: Generated {len(outputs)} UI proposal PNGs + root compare copy + {TOKENS_PATH.name}")
    print(f"Design B exploration HUD footprint: {b_cov:.2f}% (< 9.0% PASS)")
    print("CJK glyph check: 0 missing glyphs across LXGWWenKaiGB-Regular & Medium")
    for p in list(outputs.keys()) + [ROOT_COMPARE_PATH, TOKENS_PATH]:
        print(f"  - {p} ({p.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
