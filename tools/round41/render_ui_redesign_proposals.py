#!/usr/bin/env python3
"""
High-craft Windbell City R41 UI Redesign Proposal Renderer.

Generates two original sunlit Mediterranean fantasy UI proposals (never copying
FF9/Octopath/XC2 trademark cursors, frames, or palettes) over 4 HUD-less
1920x1080 in-game backdrops and builds:
  - proposal_A_01_dialogue.png .. proposal_A_04_combat.png + proposal_A_4screen_sheet.png
  - proposal_B_01_dialogue.png .. proposal_B_04_combat.png + proposal_B_4screen_sheet.png
  - UI换皮两版设计稿与新旧对比总板.png (4 rows x 3 columns side-by-side board)

Uses real project fonts, 64x64 R35 icons, and real hero/NPC portraits, and verifies
100% glyph coverage in LXGWWenKaiGB-Medium.ttf via fontTools.
"""

from __future__ import annotations

import argparse
import math
import pathlib
import sys
from dataclasses import dataclass
from typing import Dict, List, Optional, Tuple

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont


REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
FONT_MAIN_PATH = REPO_ROOT / "godot_project/assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
FONT_NUM_PATH = REPO_ROOT / "godot_project/assets/fonts/round5_ui/Bitter-Bold.ttf"
ICONS_DIR = REPO_ROOT / "godot_project/assets/round35_xc_systems/icons"
HERO_PORTRAITS_DIR = REPO_ROOT / "godot_project/assets/round38_heroes/portraits"
NPC_PORTRAITS_DIR = REPO_ROOT / "godot_project/assets/portraits"
R40_SHOWCASE_DIR = REPO_ROOT / "deliverables/round40/showcase"
R40_FIXED_CAMS_DIR = REPO_ROOT / "deliverables/round41/r40_baseline/fixed_cams"


@dataclass(frozen=True)
class ThemeSpec:
    key: str
    title_zh: str
    subtitle_zh: str
    surface_style: str  # "vellum" or "ceramic"
    bg_top: Tuple[int, int, int]
    bg_bot: Tuple[int, int, int]
    bg_inner_tint: Tuple[int, int, int]
    header_top: Tuple[int, int, int]
    header_bot: Tuple[int, int, int]
    card_top: Tuple[int, int, int]
    card_bot: Tuple[int, int, int]
    card_sel_top: Tuple[int, int, int]
    card_sel_bot: Tuple[int, int, int]
    border_outer: Tuple[int, int, int]
    border_mid: Tuple[int, int, int]
    border_inner: Tuple[int, int, int]
    rim_highlight: Tuple[int, int, int]
    accent_primary: Tuple[int, int, int]
    accent_secondary: Tuple[int, int, int]
    accent_warm: Tuple[int, int, int]
    accent_danger: Tuple[int, int, int]
    accent_heal: Tuple[int, int, int]
    ink_dark: Tuple[int, int, int]
    ink_mid: Tuple[int, int, int]
    ink_light: Tuple[int, int, int]
    ink_on_header: Tuple[int, int, int]
    hud_top: Tuple[int, int, int]
    hud_bot: Tuple[int, int, int]
    veil_rgba: Tuple[int, int, int, int]
    tag_bg: Tuple[int, int, int]


THEME_A = ThemeSpec(
    key="A",
    title_zh="方案 A〈风铃金箔手札〉",
    subtitle_zh="日光羊皮纸纹理 × 锻打暖铜金饰框 × 海风青与赤陶红印记",
    surface_style="vellum",
    bg_top=(252, 246, 232),
    bg_bot=(239, 224, 196),
    bg_inner_tint=(222, 198, 156),
    header_top=(236, 219, 184),
    header_bot=(221, 197, 154),
    card_top=(254, 250, 240),
    card_bot=(245, 234, 211),
    card_sel_top=(255, 248, 224),
    card_sel_bot=(247, 226, 178),
    border_outer=(116, 77, 29),
    border_mid=(198, 148, 63),
    border_inner=(238, 206, 134),
    rim_highlight=(255, 252, 242),
    accent_primary=(30, 111, 122),
    accent_secondary=(176, 118, 36),
    accent_warm=(200, 90, 50),
    accent_danger=(180, 56, 48),
    accent_heal=(44, 132, 92),
    ink_dark=(42, 30, 21),
    ink_mid=(107, 80, 56),
    ink_light=(138, 108, 78),
    ink_on_header=(56, 37, 19),
    hud_top=(250, 242, 222),
    hud_bot=(232, 214, 180),
    veil_rgba=(32, 24, 16, 108),
    tag_bg=(238, 225, 198),
)


THEME_B = ThemeSpec(
    key="B",
    title_zh="方案 B〈晴海瓷釉纹章〉",
    subtitle_zh="地中海釉白瓷板 × 群青珐琅镶金框 × 暖琥珀光晕与海湾徽记",
    surface_style="ceramic",
    bg_top=(249, 251, 255),
    bg_bot=(232, 240, 249),
    bg_inner_tint=(198, 215, 234),
    header_top=(38, 92, 143),
    header_bot=(24, 62, 102),
    card_top=(255, 255, 255),
    card_bot=(240, 246, 253),
    card_sel_top=(255, 250, 236),
    card_sel_bot=(246, 234, 204),
    border_outer=(23, 59, 97),
    border_mid=(42, 102, 156),
    border_inner=(212, 168, 78),
    rim_highlight=(255, 255, 255),
    accent_primary=(34, 104, 164),
    accent_secondary=(212, 152, 46),
    accent_warm=(214, 118, 44),
    accent_danger=(188, 62, 58),
    accent_heal=(36, 134, 104),
    ink_dark=(22, 39, 58),
    ink_mid=(76, 98, 122),
    ink_light=(108, 129, 152),
    ink_on_header=(255, 248, 230),
    hud_top=(27, 65, 106),
    hud_bot=(19, 46, 78),
    veil_rgba=(14, 28, 46, 110),
    tag_bg=(227, 238, 249),
)


class FontVault:
    def __init__(self, main_path: pathlib.Path, num_path: pathlib.Path):
        self.main_path = main_path
        self.num_path = num_path
        self._cache: Dict[Tuple[str, int], ImageFont.FreeTypeFont] = {}
        self._seen_text: List[str] = []

    def main(self, size: int) -> ImageFont.FreeTypeFont:
        key = ("main", size)
        if key not in self._cache:
            self._cache[key] = ImageFont.truetype(str(self.main_path), size=size)
        return self._cache[key]

    def num(self, size: int) -> ImageFont.FreeTypeFont:
        key = ("num", size)
        if key not in self._cache:
            self._cache[key] = ImageFont.truetype(str(self.num_path), size=size)
        return self._cache[key]

    def track(self, text: str) -> str:
        self._seen_text.append(text)
        return text

    def verify_all_glyphs(self) -> Tuple[int, List[str]]:
        tt = TTFont(str(self.main_path))
        cmap = tt.getBestCmap() or {}
        chars = sorted(set("".join(self._seen_text)))
        missing: List[str] = []
        for ch in chars:
            if ord(ch) < 32 or ch == "\n":
                continue
            if ord(ch) not in cmap:
                missing.append(f"{ch} (U+{ord(ch):04X})")
        return len(chars), missing


class AssetVault:
    def __init__(self):
        self._icons: Dict[str, Image.Image] = {}
        self._portraits: Dict[str, Image.Image] = {}

    def icon(self, name: str, size: int = 44) -> Image.Image:
        key = f"{name}:{size}"
        if key not in self._icons:
            p = ICONS_DIR / f"{name}.png"
            if not p.exists():
                raise FileNotFoundError(f"Missing R35 icon: {p}")
            im = Image.open(p).convert("RGBA")
            self._icons[key] = im.resize((size, size), Image.Resampling.LANCZOS)
        return self._icons[key]

    def portrait(self, who: str, size: int) -> Image.Image:
        key = f"{who}:{size}"
        if key not in self._portraits:
            if who in {"aren", "baron", "lina", "mia"}:
                p = HERO_PORTRAITS_DIR / f"{who}_0.png"
            elif who == "morris":
                p = NPC_PORTRAITS_DIR / "morris_0.png"
            else:
                p = NPC_PORTRAITS_DIR / f"{who}_0.png"
            if not p.exists():
                raise FileNotFoundError(f"Missing portrait: {p}")
            im = Image.open(p).convert("RGBA")
            self._portraits[key] = im.resize((size, size), Image.Resampling.LANCZOS)
        return self._portraits[key]


def draw_text(
    draw: ImageDraw.ImageDraw,
    fonts: FontVault,
    xy: Tuple[float, float],
    text: str,
    size: int,
    fill: Tuple[int, int, int],
    anchor: str = "la",
    shadow: Optional[Tuple[int, int, int, int]] = None,
) -> None:
    fonts.track(text)
    font = fonts.main(size)
    if shadow is not None:
        draw.text((xy[0] + 1, xy[1] + 1), text, font=font, fill=shadow, anchor=anchor)
    draw.text(xy, text, font=font, fill=fill, anchor=anchor)


def text_width(fonts: FontVault, text: str, size: int) -> int:
    fonts.track(text)
    bbox = fonts.main(size).getbbox(text)
    return int(bbox[2] - bbox[0])


def wrap_text(fonts: FontVault, text: str, size: int, max_w: int) -> List[str]:
    lines: List[str] = []
    cur = ""
    for ch in text:
        if ch == "\n":
            lines.append(cur)
            cur = ""
            continue
        cand = cur + ch
        if text_width(fonts, cand, size) <= max_w or not cur:
            cur = cand
        else:
            lines.append(cur)
            cur = ch
    if cur:
        lines.append(cur)
    return lines


def make_rounded_mask(w: int, h: int, radius: int) -> Image.Image:
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
    return mask


def make_procedural_panel(
    w: int,
    h: int,
    theme: ThemeSpec,
    top_col: Tuple[int, int, int],
    bot_col: Tuple[int, int, int],
    radius: int = 14,
    frame_thickness: int = 3,
    seed: int = 41,
    dark_enamel_header: bool = False,
) -> Image.Image:
    rng = np.random.default_rng(seed)
    yy = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    arr = np.zeros((h, w, 4), dtype=np.float32)
    for c in range(3):
        grad = top_col[c] * (1.0 - yy) + bot_col[c] * yy
        arr[:, :, c] = grad

    # Subtle corner vignette / radial warmth
    cx = (xx - 0.5) * 2.0
    cy = (yy - 0.5) * 2.0
    rad2 = np.clip(cx * cx + cy * cy, 0.0, 1.4)

    if theme.surface_style == "vellum" and not dark_enamel_header:
        # Procedural paper fibers & gentle sepia edge patina
        fine = rng.normal(0.0, 2.6, size=(h, w)).astype(np.float32)
        streak_h = rng.normal(0.0, 1.8, size=(h, 1)).astype(np.float32)
        streak_v = rng.normal(0.0, 1.2, size=(1, w)).astype(np.float32)
        grain = fine * 0.55 + streak_h * 0.65 + streak_v * 0.45
        edge_warm = rad2 * 10.0
        arr[:, :, 0] += grain - edge_warm * 0.35
        arr[:, :, 1] += grain - edge_warm * 0.65
        arr[:, :, 2] += grain - edge_warm * 1.15
    else:
        # Ceramic porcelain / glazed enamel sheen
        glaze = np.exp(-((yy - 0.14) ** 2) / 0.015) * (9.0 if dark_enamel_header else 6.0)
        speck = rng.normal(0.0, 1.1, size=(h, w)).astype(np.float32)
        edge_cool = rad2 * (5.5 if not dark_enamel_header else 8.0)
        for c in range(3):
            arr[:, :, c] += glaze + speck - edge_cool * 0.45

    arr[:, :, 3] = 250.0
    arr_u8 = np.clip(arr, 0, 255).astype(np.uint8)
    panel = Image.fromarray(arr_u8, mode="RGBA")
    mask = make_rounded_mask(w, h, radius)
    panel.putalpha(mask)

    d = ImageDraw.Draw(panel)
    # Top sunlit specular highlight inside rim
    d.rounded_rectangle(
        (frame_thickness, frame_thickness, w - 1 - frame_thickness, h - 1 - frame_thickness),
        radius=max(4, radius - 2),
        outline=(*theme.rim_highlight, 170) if not dark_enamel_header else (*theme.border_inner, 140),
        width=1,
    )

    # Outer sculpted frame
    d.rounded_rectangle(
        (0, 0, w - 1, h - 1),
        radius=radius,
        outline=theme.border_outer,
        width=2,
    )
    if frame_thickness >= 3:
        d.rounded_rectangle(
            (2, 2, w - 3, h - 3),
            radius=max(4, radius - 2),
            outline=theme.border_inner if dark_enamel_header else theme.border_mid,
            width=2,
        )
        d.rounded_rectangle(
            (5, 5, w - 6, h - 6),
            radius=max(3, radius - 4),
            outline=(*theme.border_inner, 165),
            width=1,
        )
    return panel


def draw_corner_ornaments(
    panel: Image.Image,
    theme: ThemeSpec,
    compact: bool = False,
) -> None:
    d = ImageDraw.Draw(panel)
    w, h = panel.size
    pad = 9 if compact else 12
    corners = [
        (pad, pad, 1, 1),
        (w - 1 - pad, pad, -1, 1),
        (pad, h - 1 - pad, 1, -1),
        (w - 1 - pad, h - 1 - pad, -1, -1),
    ]
    r = 4 if compact else 5
    arm = 11 if compact else 16
    if theme.surface_style == "vellum":
        # Wind-chime diamond boss + delicate brass filament ticks (original to Windbell City)
        for cx, cy, sx, sy in corners:
            pts = [(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)]
            d.polygon(pts, fill=theme.border_inner, outline=theme.border_outer)
            d.line([(cx + sx * (r + 1), cy), (cx + sx * arm, cy)], fill=theme.border_mid, width=2)
            d.line([(cx, cy + sy * (r + 1)), (cx, cy + sy * arm)], fill=theme.border_mid, width=2)
            if not compact and sy > 0:
                # Tiny wind-chime bell drop below top corners
                d.line([(cx, cy + r + 2), (cx, cy + r + 10)], fill=theme.border_mid, width=1)
                d.ellipse((cx - 2, cy + r + 9, cx + 2, cy + r + 13), fill=theme.accent_warm)
    else:
        # Azure ceramic champagne-gold rivet + coastal wave bracket
        for cx, cy, sx, sy in corners:
            d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=theme.border_inner, outline=theme.border_outer, width=1)
            d.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), fill=theme.rim_highlight)
            d.line([(cx + sx * (r + 2), cy), (cx + sx * arm, cy)], fill=theme.border_inner, width=2)
            d.line([(cx, cy + sy * (r + 2)), (cx, cy + sy * arm)], fill=theme.border_inner, width=2)


def draw_selection_cursor(draw: ImageDraw.ImageDraw, x: float, y: float, theme: ThemeSpec, scale: float = 1.0) -> None:
    s = 11.0 * scale
    if theme.surface_style == "vellum":
        # Custom brass wind-bell diamond pointer (original design)
        pts = [(x - s, y - s * 0.65), (x + s * 0.55, y), (x - s, y + s * 0.65), (x - s * 0.55, y)]
        draw.polygon([(p[0] + 1, p[1] + 2) for p in pts], fill=(40, 26, 12, 130))
        draw.polygon(pts, fill=theme.border_inner, outline=theme.border_outer)
        draw.ellipse((x - s * 0.42, y - 2.5 * scale, x - s * 0.08, y + 2.5 * scale), fill=theme.accent_warm)
    else:
        # Custom ceramic-gold twin chevron crest
        pts = [(x - s, y - s * 0.62), (x + s * 0.52, y), (x - s, y + s * 0.62), (x - s * 0.48, y)]
        draw.polygon([(p[0] + 1, p[1] + 2) for p in pts], fill=(16, 30, 52, 140))
        draw.polygon(pts, fill=theme.accent_secondary, outline=theme.border_outer)
        draw.ellipse((x - s * 0.44, y - 2.5 * scale, x - s * 0.10, y + 2.5 * scale), fill=theme.rim_highlight)


def paste_panel(
    canvas: Image.Image,
    x: int,
    y: int,
    w: int,
    h: int,
    theme: ThemeSpec,
    top_col: Optional[Tuple[int, int, int]] = None,
    bot_col: Optional[Tuple[int, int, int]] = None,
    radius: int = 14,
    frame_thickness: int = 3,
    ornaments: bool = True,
    compact_ornaments: bool = False,
    dark_enamel: bool = False,
    shadow_alpha: int = 95,
    seed: int = 41,
) -> None:
    if shadow_alpha > 0:
        sh = Image.new("RGBA", (w + 18, h + 18), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh)
        sd.rounded_rectangle((9, 11, w + 8, h + 10), radius=radius + 2, fill=(22, 18, 14, shadow_alpha))
        sh = sh.filter(ImageFilter.GaussianBlur(radius=6))
        canvas.alpha_composite(sh, (x - 9, y - 7))

    panel = make_procedural_panel(
        w,
        h,
        theme,
        top_col or theme.bg_top,
        bot_col or theme.bg_bot,
        radius=radius,
        frame_thickness=frame_thickness,
        seed=seed,
        dark_enamel_header=dark_enamel,
    )
    if ornaments:
        draw_corner_ornaments(panel, theme, compact=compact_ornaments)
    canvas.alpha_composite(panel, (x, y))


def draw_pill(
    draw: ImageDraw.ImageDraw,
    fonts: FontVault,
    x: int,
    y: int,
    text: str,
    size: int,
    bg: Tuple[int, int, int],
    border: Tuple[int, int, int],
    fg: Tuple[int, int, int],
    pad_x: int = 12,
    pad_y: int = 5,
    radius: int = 9,
) -> int:
    tw = text_width(fonts, text, size)
    pw = tw + pad_x * 2
    ph = size + pad_y * 2
    draw.rounded_rectangle((x, y, x + pw, y + ph), radius=radius, fill=bg, outline=border, width=1)
    draw_text(draw, fonts, (x + pw * 0.5, y + ph * 0.5), text, size, fg, anchor="mm")
    return pw


def draw_button_box(
    draw: ImageDraw.ImageDraw,
    fonts: FontVault,
    x: int,
    y: int,
    w: int,
    h: int,
    text: str,
    size: int,
    theme: ThemeSpec,
    kind: str = "primary",  # primary | secondary | muted
) -> None:
    if kind == "primary":
        top_c = theme.accent_primary
        bot_c = (max(0, top_c[0] - 26), max(0, top_c[1] - 26), max(0, top_c[2] - 26))
        fg = (255, 250, 238)
        bdr = theme.border_outer
    elif kind == "warm":
        top_c = theme.accent_warm
        bot_c = (max(0, top_c[0] - 28), max(0, top_c[1] - 28), max(0, top_c[2] - 28))
        fg = (255, 250, 238)
        bdr = theme.border_outer
    elif kind == "secondary":
        top_c = theme.card_top
        bot_c = theme.tag_bg
        fg = theme.ink_dark
        bdr = theme.border_mid
    else:
        top_c = theme.tag_bg
        bot_c = theme.bg_bot
        fg = theme.ink_light
        bdr = theme.border_inner

    draw.rounded_rectangle((x, y + 2, x + w, y + h + 2), radius=9, fill=(26, 20, 14, 55))
    draw.rounded_rectangle((x, y, x + w, y + h), radius=9, fill=top_c, outline=bdr, width=2)
    draw.line([(x + 8, y + 2), (x + w - 8, y + 2)], fill=(*theme.rim_highlight, 130), width=1)
    draw_text(draw, fonts, (x + w * 0.5, y + h * 0.5), text, size, fg, anchor="mm")


def draw_icon_badge(
    canvas: Image.Image,
    assets: AssetVault,
    icon_name: str,
    x: int,
    y: int,
    box_size: int,
    theme: ThemeSpec,
    rarity_border: Optional[Tuple[int, int, int]] = None,
) -> None:
    d = ImageDraw.Draw(canvas)
    bg = theme.card_sel_top if theme.surface_style == "vellum" else (244, 249, 255)
    bdr = rarity_border or theme.border_mid
    d.rounded_rectangle((x, y, x + box_size, y + box_size), radius=10, fill=bg, outline=bdr, width=2)
    d.rounded_rectangle((x + 3, y + 3, x + box_size - 3, y + box_size - 3), radius=7, outline=(*theme.border_inner, 180), width=1)
    pad = max(6, box_size // 7)
    ic = assets.icon(icon_name, size=box_size - pad * 2)
    canvas.alpha_composite(ic, (x + pad, y + pad))


def draw_portrait_medallion(
    canvas: Image.Image,
    assets: AssetVault,
    who: str,
    x: int,
    y: int,
    size: int,
    theme: ThemeSpec,
    border_col: Optional[Tuple[int, int, int]] = None,
) -> None:
    p_im = assets.portrait(who, size - 8)
    mask = make_rounded_mask(size - 8, size - 8, 10)
    d = ImageDraw.Draw(canvas)
    bdr = border_col or theme.border_mid
    d.rounded_rectangle((x, y, x + size, y + size), radius=12, fill=theme.border_outer, outline=bdr, width=2)
    d.rounded_rectangle((x + 2, y + 2, x + size - 2, y + size - 2), radius=10, fill=theme.card_top, outline=theme.border_inner, width=1)
    canvas.paste(p_im, (x + 4, y + 4), mask)


def draw_progress_bar(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    w: int,
    h: int,
    ratio: float,
    fill_col: Tuple[int, int, int],
    theme: ThemeSpec,
) -> None:
    draw.rounded_rectangle((x, y, x + w, y + h), radius=h // 2, fill=(38, 32, 26) if theme.surface_style == "vellum" else (20, 34, 52), outline=theme.border_mid, width=1)
    fw = max(h, int((w - 2) * max(0.0, min(1.0, ratio))))
    if ratio > 0.001:
        draw.rounded_rectangle((x + 1, y + 1, x + 1 + fw, y + h - 1), radius=max(2, h // 2 - 1), fill=fill_col)
        draw.line([(x + 4, y + 2), (x + fw - 2, y + 2)], fill=(255, 255, 255, 110), width=1)


def draw_minimap_ornament(
    canvas: Image.Image,
    fonts: FontVault,
    cx: int,
    cy: int,
    r: int,
    theme: ThemeSpec,
    combat: bool = False,
) -> None:
    d = ImageDraw.Draw(canvas)
    d.ellipse((cx - r - 8, cy - r - 8, cx + r + 8, cy + r + 8), fill=(18, 22, 28, 120))
    d.ellipse((cx - r - 4, cy - r - 4, cx + r + 4, cy + r + 4), fill=theme.border_outer, outline=theme.border_inner, width=3)
    map_bg = (232, 224, 198) if theme.surface_style == "vellum" else (214, 232, 240)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=map_bg, outline=theme.border_mid, width=2)
    # Concentric plaza / road rings inside compass map
    if not combat:
        d.ellipse((cx - int(r * 0.68), cy - int(r * 0.68), cx + int(r * 0.68), cy + int(r * 0.68)), fill=(214, 206, 178), outline=theme.border_mid, width=1)
        d.ellipse((cx - int(r * 0.34), cy - int(r * 0.34), cx + int(r * 0.34), cy + int(r * 0.34)), fill=(198, 218, 220), outline=theme.accent_primary, width=1)
        for ang in (0, 90, 180, 270):
            rad = math.radians(ang)
            d.line([(cx + int(math.cos(rad) * 14), cy + int(math.sin(rad) * 14)), (cx + int(math.cos(rad) * (r - 4)), cy + int(math.sin(rad) * (r - 4)))], fill=theme.border_mid, width=2)
        d.ellipse((cx + 18, cy - 36, cx + 26, cy - 28), fill=theme.accent_warm, outline=theme.border_outer)
    else:
        d.rectangle((cx - r + 14, cy - 18, cx + r - 14, cy + 18), fill=(198, 186, 152), outline=theme.border_mid)
        d.ellipse((cx - 10, cy - 10, cx - 2, cy - 2), fill=theme.accent_danger)
        d.ellipse((cx + 16, cy - 6, cx + 24, cy + 2), fill=theme.accent_danger)
    # Player arrow
    d.polygon([(cx, cy - 8), (cx + 7, cy + 7), (cx, cy + 3), (cx - 7, cy + 7)], fill=theme.accent_primary, outline=theme.rim_highlight)
    # North jewel
    d.rounded_rectangle((cx - 12, cy - r - 11, cx + 12, cy - r + 5), radius=5, fill=theme.border_outer, outline=theme.border_inner)
    draw_text(d, fonts, (cx, cy - r - 3), "北", 13, theme.rim_highlight, anchor="mm")


def load_backdrop(path: pathlib.Path, veil_rgba: Optional[Tuple[int, int, int, int]] = None) -> Image.Image:
    im = Image.open(path).convert("RGBA")
    if im.size != (1920, 1080):
        im = im.resize((1920, 1080), Image.Resampling.LANCZOS)
    if veil_rgba is not None:
        veil = Image.new("RGBA", (1920, 1080), veil_rgba)
        im = Image.alpha_composite(im, veil)
    return im


def render_dialogue_screen(bg_path: pathlib.Path, theme: ThemeSpec, fonts: FontVault, assets: AssetVault) -> Image.Image:
    canvas = load_backdrop(bg_path, None)
    d = ImageDraw.Draw(canvas)
    is_dark_hud = theme.surface_style == "ceramic"
    hud_fg = theme.ink_on_header if is_dark_hud else theme.ink_dark
    hud_sub = (210, 228, 246) if is_dark_hud else theme.ink_mid

    # 1. Top-left location + quest ribbon
    paste_panel(
        canvas, 28, 24, 620, 92, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=12, frame_thickness=3, ornaments=True, compact_ornaments=True, dark_enamel=is_dark_hud, seed=11
    )
    draw_icon_badge(canvas, assets, "ui_windbell", 42, 39, 54, theme, rarity_border=theme.border_inner)
    draw_text(d, fonts, (110, 40), "喷泉大广场 · 晨风镇上城 (+18m)", 20, hud_fg)
    draw_text(d, fonts, (110, 74), "[主线] 四方通途的序章 · 城外采集素材 0/2 · 宝箱 0/44", 16, theme.border_inner if is_dark_hud else theme.accent_primary)

    # 2. Top-right compass minimap + compact function buttons
    draw_minimap_ornament(canvas, fonts, 1796, 114, 78, theme, combat=False)
    paste_panel(
        canvas, 1692, 206, 208, 42, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=10, frame_thickness=2, ornaments=False, dark_enamel=is_dark_hud, seed=12
    )
    draw_text(d, fonts, (1796, 227), "[M] 音效:开   [H] 键位", 15, hud_fg, anchor="mm")

    # 3. Bottom-left party cameos (above dialogue box edge)
    paste_panel(
        canvas, 28, 868, 560, 44, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=10, frame_thickness=2, ornaments=False, dark_enamel=is_dark_hud, seed=13
    )
    draw_text(d, fonts, (48, 890), "金币 680 G   ·   风味干粮盒：空闲（点击可随时调配）", 16, theme.border_inner if is_dark_hud else theme.ink_dark, anchor="lm")

    party_data = [
        ("aren", "艾伦", "队长", 158, 158),
        ("baron", "巴隆", "", 285, 285),
        ("lina", "莉娜", "", 221, 221),
    ]
    px = 28
    for idx, (pid, pname, role_txt, hp, mhp) in enumerate(party_data):
        paste_panel(
            canvas, px, 922, 182, 130, theme,
            top_col=theme.hud_top, bot_col=theme.hud_bot,
            radius=12, frame_thickness=2, ornaments=False, dark_enamel=is_dark_hud, seed=20 + idx
        )
        draw_portrait_medallion(canvas, assets, pid, px + 12, 938, 60, theme, border_col=theme.accent_secondary if idx == 0 else theme.border_mid)
        if role_txt:
            draw_pill(d, fonts, px + 14, 928, role_txt, 13, theme.accent_warm, theme.border_outer, (255, 250, 238), pad_x=7, pad_y=2, radius=6)
        draw_text(d, fonts, (px + 80, 942), pname, 19, hud_fg)
        draw_text(d, fonts, (px + 168, 944), "Lv.1", 15, hud_sub, anchor="ra")
        draw_progress_bar(d, px + 80, 976, 88, 10, hp / float(mhp), theme.accent_heal, theme)
        draw_text(d, fonts, (px + 168, 996), f"{hp}/{mhp}", 15, hud_fg, anchor="ra")
        draw_text(d, fonts, (px + 16, 1022), "状态良好", 15, theme.border_inner if is_dark_hud else theme.accent_primary)
        px += 192

    # 4. Sculpted Dialogue Box (bottom-center-right)
    dx, dy, dw, dh = 616, 832, 1268, 220
    paste_panel(
        canvas, dx, dy, dw, dh, theme,
        top_col=theme.bg_top, bot_col=theme.bg_bot,
        radius=16, frame_thickness=4, ornaments=True, compact_ornaments=False, dark_enamel=False, seed=31
    )
    # Speaker crest medallion + raised nameplate ribbon
    draw_portrait_medallion(canvas, assets, "morris", dx + 24, dy + 22, 174, theme, border_col=theme.border_mid)
    paste_panel(
        canvas, dx + 216, dy - 22, 260, 48, theme,
        top_col=theme.header_top, bot_col=theme.header_bot,
        radius=10, frame_thickness=3, ornaments=True, compact_ornaments=True, dark_enamel=is_dark_hud, seed=32
    )
    draw_text(d, fonts, (dx + 346, dy + 2), "镇长 莫里斯", 22, theme.ink_on_header, anchor="mm")

    line1 = "欢迎回到晨风镇，艾伦！最近北门外聚集了不少魔物，"
    line2 = "镇里的商队都暂时停下来了。"
    draw_text(d, fonts, (dx + 224, dy + 56), line1, 27, theme.ink_dark)
    draw_text(d, fonts, (dx + 224, dy + 102), line2, 27, theme.ink_dark)

    # Bottom right prompt pills with exact right-aligned spacing & custom cursor
    esc_txt = "[Esc] 关闭"
    esc_w = text_width(fonts, esc_txt, 16) + 24
    cont_txt = "[点击 / E / 空格] 继续 (1/4)"
    cont_w = text_width(fonts, cont_txt, 16) + 28
    esc_x = dx + dw - 24 - esc_w
    cont_x = esc_x - 12 - cont_w
    draw_selection_cursor(d, cont_x - 20, dy + dh - 36, theme, scale=1.0)
    draw_pill(d, fonts, cont_x, dy + dh - 52, cont_txt, 16, theme.tag_bg, theme.border_mid, theme.ink_dark, pad_x=14, pad_y=6)
    draw_pill(d, fonts, esc_x, dy + dh - 52, esc_txt, 16, theme.card_top, theme.border_inner, theme.ink_mid, pad_x=12, pad_y=6)
    return canvas


def render_shop_screen(bg_path: pathlib.Path, theme: ThemeSpec, fonts: FontVault, assets: AssetVault) -> Image.Image:
    canvas = load_backdrop(bg_path, theme.veil_rgba)
    d = ImageDraw.Draw(canvas)

    mx, my, mw, mh = 76, 46, 1768, 988
    paste_panel(canvas, mx, my, mw, mh, theme, radius=18, frame_thickness=4, ornaments=True, seed=41)

    # Header band
    hx, hy, hw, hh = mx + 22, my + 20, mw - 44, 90
    paste_panel(
        canvas, hx, hy, hw, hh, theme,
        top_col=theme.header_top, bot_col=theme.header_bot,
        radius=12, frame_thickness=3, ornaments=True, compact_ornaments=True,
        dark_enamel=(theme.surface_style == "ceramic"), shadow_alpha=40, seed=42
    )
    h_ink = theme.ink_on_header
    h_sub = (212, 228, 246) if theme.surface_style == "ceramic" else theme.ink_mid
    draw_icon_badge(canvas, assets, "ui_windbell", hx + 18, hy + 16, 58, theme)
    draw_text(d, fonts, (hx + 92, hy + 18), "海港拱廊大市集", 30, h_ink)
    draw_text(d, fonts, (hx + 92, hy + 56), "汇聚商旅轻甲、游侠弓匕、晶石与港湾美食的阳光商廊 · 支持即时试穿与回收", 16, h_sub)

    draw_text(d, fonts, (hx + hw - 178, hy + 20), "金币  680 G", 24, theme.border_inner if theme.surface_style == "ceramic" else theme.accent_warm, anchor="ra")
    draw_text(d, fonts, (hx + hw - 178, hy + 54), "宿营经验池  160 EXP", 16, h_sub, anchor="ra")
    draw_button_box(d, fonts, hx + hw - 152, hy + 20, 132, 48, "离开 [Esc]", 17, theme, kind="secondary")

    # Category tabs (3 tabs)
    tabs = ["海港装备与晶石", "风味干粮与航海战备", "出售回收"]
    tx = hx
    ty = hy + hh + 16
    tw = (hw - 28) // 3
    for i, tname in enumerate(tabs):
        active = (i == 0)
        paste_panel(
            canvas, tx, ty, tw, 46, theme,
            top_col=theme.accent_primary if active else theme.card_top,
            bot_col=(max(0, theme.accent_primary[0] - 24), max(0, theme.accent_primary[1] - 24), max(0, theme.accent_primary[2] - 24)) if active else theme.tag_bg,
            radius=10, frame_thickness=2, ornaments=False, shadow_alpha=24, seed=50 + i
        )
        if active:
            draw_selection_cursor(d, tx + tw * 0.5 - text_width(fonts, tname, 19) * 0.5 - 18, ty + 23, theme, scale=0.9)
        draw_text(d, fonts, (tx + tw * 0.5 + (6 if active else 0), ty + 23), tname, 19, (255, 250, 238) if active else theme.ink_dark, anchor="mm")
        tx += tw + 14

    # Comparison target bar
    cy = ty + 60
    draw_text(d, fonts, (hx + 6, cy + 20), "属性对比与穿戴目标：", 17, theme.ink_dark, anchor="lm")
    targets = [
        ("艾伦 Lv.1 (攻43 / 魔13 / 防24)", True),
        ("巴隆 Lv.1 (攻27 / 魔8 / 防58)", False),
        ("莉娜 Lv.1 (攻16 / 魔46 / 防22)", False),
        ("米娅 Lv.1 (攻30 / 魔18 / 防23)", False),
    ]
    cx = hx + 198
    cw = (hw - 204 - 36) // 4
    for i, (tlabel, sel) in enumerate(targets):
        draw_button_box(d, fonts, cx, cy, cw, 40, tlabel, 16, theme, kind="primary" if sel else "secondary")
        cx += cw + 12

    # 2x4 Item Grid (8 authentic harbor shop items, generous padding, zero overlap)
    items = [
        ("acc_windbell", "铜制小风铃", "晨风镇居民佩戴的随身铜铃，清音令人心安。", "饰品槽 I", 4, 50, [("属性持平", "neutral"), ("需 Lv.1", "lvl")], True, True),
        ("acc_charm", "苍翠疾风尾羽", "悬崖风隼遗落的翡翠翎羽，佩戴后身轻如燕。", "饰品槽 I", 0, 165, [("生-12", "bad"), ("敏+5", "good"), ("暴+5.0%", "good"), ("需 Lv.3", "req")], False, False),
        ("acc_amulet", "麦穗平安符", "北郊麦农编织的金色麦穗护身结。", "饰品槽 II", 4, 50, [("属性持平", "neutral"), ("需 Lv.1", "lvl")], True, False),
        ("acc_ring", "海蓝宝水手戒", "南港老船长收藏的海蓝宝银戒，随风潮闪耀。", "饰品槽 II", 0, 175, [("生+30", "good"), ("防-2", "bad"), ("敏+5", "good"), ("需 Lv.3", "req")], False, False),
        ("boots_gale", "黄金麦穗脚环", "赐予行旅丰沛体力的金丝细链饰环。", "饰品槽 II", 0, 160, [("生+55", "good"), ("防+2", "good"), ("暴-2.0%", "bad"), ("需 Lv.3", "req")], False, False),
        ("coat_harbor", "商旅防风大衣", "涂蜡防潮的海蓝色商旅披风大衣，兼顾保暖。", "胸甲服饰", 0, 210, [("生+24", "good"), ("防+7", "good"), ("敏+5", "good"), ("需 Lv.3", "req")], False, False),
        ("robe_archon", "翡翠苔纹旅袍", "染有西境翡翠苔藓晶脂光泽的轻量战袍。", "胸甲服饰", 0, 390, [("生+104", "good"), ("魔+18", "good"), ("防+16", "good"), ("需 Lv.8", "req")], False, False),
        ("boots_harbor", "海港甲板疾靴", "在湿滑石桥与木甲板上依然稳健抓地的短靴。", "战靴鞋履", 0, 150, [("防+3", "good"), ("敏+4", "good"), ("需 Lv.3", "req")], False, False),
    ]

    gx = hx
    gy = cy + 56
    card_w = (hw - 20) // 2
    card_h = 158
    gap_y = 14
    for idx, (ic_name, name, desc, slot_lbl, owned_n, price_g, pills, can_equip, selected) in enumerate(items):
        col_i = idx % 2
        row_i = idx // 2
        ix = gx + col_i * (card_w + 20)
        iy = gy + row_i * (card_h + gap_y)
        paste_panel(
            canvas, ix, iy, card_w, card_h, theme,
            top_col=theme.card_sel_top if selected else theme.card_top,
            bot_col=theme.card_sel_bot if selected else theme.card_bot,
            radius=12, frame_thickness=3 if selected else 2,
            ornaments=selected, compact_ornaments=True, shadow_alpha=32, seed=70 + idx
        )
        if selected:
            draw_selection_cursor(d, ix + 14, iy + 26, theme, scale=1.0)
        draw_icon_badge(canvas, assets, ic_name, ix + 24, iy + 36, 78, theme, rarity_border=theme.accent_secondary if selected else theme.border_mid)
        draw_text(d, fonts, (ix + 118, iy + 20), name, 21, theme.ink_dark)

        # Right-aligned badges & price
        draw_text(d, fonts, (ix + card_w - 20, iy + 22), f"{price_g} G", 22, theme.accent_warm, anchor="ra")
        p_w1 = draw_pill(d, fonts, ix + card_w - 238, iy + 20, slot_lbl, 15, theme.tag_bg, theme.border_mid, theme.accent_primary, pad_x=10, pad_y=3)
        draw_pill(d, fonts, ix + card_w - 238 + p_w1 + 8, iy + 20, f"持有 {owned_n}", 15, theme.card_top, theme.border_inner, theme.ink_mid, pad_x=9, pad_y=3)

        draw_text(d, fonts, (ix + 118, iy + 54), desc, 15, theme.ink_mid)

        # Stat comparison pills row
        px_stat = ix + 118
        py_stat = iy + 86
        draw_text(d, fonts, (px_stat, py_stat + 13), "对比 艾伦", 15, theme.ink_mid, anchor="lm")
        px_stat += 76
        for pt, pkind in pills:
            if pkind == "good":
                pbg, pbdr, pfg = (232, 248, 238), theme.accent_heal, theme.accent_heal
            elif pkind == "bad":
                pbg, pbdr, pfg = (252, 236, 234), theme.accent_danger, theme.accent_danger
            elif pkind == "req":
                pbg, pbdr, pfg = (252, 238, 224), theme.accent_warm, theme.accent_warm
            else:
                pbg, pbdr, pfg = theme.tag_bg, theme.border_mid, theme.ink_mid
            pw_s = draw_pill(d, fonts, px_stat, py_stat, pt, 15, pbg, pbdr, pfg, pad_x=9, pad_y=3, radius=8)
            px_stat += pw_s + 7

        # Action buttons bottom-right
        draw_text(d, fonts, (ix + 118, iy + 124), "来源：海港大市集", 15, theme.ink_light)
        bx = ix + card_w - (290 if can_equip else 204)
        by = iy + 112
        draw_button_box(d, fonts, bx, by, 84, 34, "购买", 15, theme, kind="primary")
        draw_button_box(d, fonts, bx + 92, by, 96, 34, "购并装", 15, theme, kind="secondary" if owned_n > 0 else "muted")
        if can_equip:
            draw_button_box(d, fonts, bx + 196, by, 80, 34, "穿戴", 15, theme, kind="warm")

    # Footer bar
    fy = my + mh - 50
    d.line([(hx, fy - 6), (hx + hw, fy - 6)], fill=(*theme.border_mid, 140), width=1)
    draw_text(d, fonts, (hx + 6, fy + 10), "选定商品可立即购买并穿戴，对比数值实时随上方角色切换", 16, theme.ink_mid)
    draw_text(d, fonts, (hx + hw - 6, fy + 10), "按 [Esc] 返回港湾", 16, theme.ink_mid, anchor="ra")
    return canvas


def render_growth_screen(bg_path: pathlib.Path, theme: ThemeSpec, fonts: FontVault, assets: AssetVault) -> Image.Image:
    canvas = load_backdrop(bg_path, theme.veil_rgba)
    d = ImageDraw.Draw(canvas)

    mx, my, mw, mh = 76, 46, 1768, 988
    paste_panel(canvas, mx, my, mw, mh, theme, radius=18, frame_thickness=4, ornaments=True, seed=81)

    hx, hy, hw, hh = mx + 22, my + 20, mw - 44, 86
    paste_panel(
        canvas, hx, hy, hw, hh, theme,
        top_col=theme.header_top, bot_col=theme.header_bot,
        radius=12, frame_thickness=3, ornaments=True, compact_ornaments=True,
        dark_enamel=(theme.surface_style == "ceramic"), shadow_alpha=40, seed=82
    )
    h_ink = theme.ink_on_header
    h_sub = (212, 228, 246) if theme.surface_style == "ceramic" else theme.ink_mid

    draw_text(d, fonts, (hx + 24, hy + 18), "晨风冒险手札", 28, h_ink)
    draw_text(d, fonts, (hx + 24, hy + 54), "旅途养成与行囊总览", 16, h_sub)

    # Top module tabs
    mod_tabs = ["总览与等级", "装备与晶石", "战技与天赋", "行囊道具", "任务日志", "编队与存档"]
    tx = hx + 250
    ty = hy + 20
    draw_text(d, fonts, (tx - 22, ty + 23), "[Q]", 16, h_sub, anchor="mm")
    for i, mt in enumerate(mod_tabs):
        active = (i == 3)
        tw = 146 if active else 134
        draw_button_box(d, fonts, tx, ty, tw, 46, ("   " + mt) if active else mt, 17, theme, kind="warm" if active else "secondary")
        if active:
            draw_selection_cursor(d, tx + 22, ty + 23, theme, scale=0.82)
        tx += tw + 11
    draw_text(d, fonts, (tx + 12, ty + 23), "[E]", 16, h_sub, anchor="mm")

    draw_text(d, fonts, (hx + hw - 172, hy + 20), "金币  680 G", 23, theme.border_inner if theme.surface_style == "ceramic" else theme.accent_warm, anchor="ra")
    draw_text(d, fonts, (hx + hw - 172, hy + 52), "宿营经验池  160 EXP", 15, h_sub, anchor="ra")
    draw_button_box(d, fonts, hx + hw - 148, hy + 19, 128, 46, "关闭 [Esc]", 17, theme, kind="secondary")

    # Bag subtabs
    subtabs = ["回复药剂 (3)", "战备投掷 (2)", "风味干粮盒 (2)", "锻造素材 (4)", "重要珍藏 (2)"]
    sy = hy + hh + 16
    sx = hx
    sw = (hw - 48) // 5
    for i, st in enumerate(subtabs):
        draw_button_box(d, fonts, sx, sy, sw, 42, st, 16, theme, kind="primary" if i == 0 else "secondary")
        sx += sw + 12

    # Main 2-column split: Left Items List, Right Inspector + Quickbar + Ration Box
    body_y = sy + 58
    left_w = 1048
    right_x = hx + left_w + 22
    right_w = hw - left_w - 22

    paste_panel(canvas, hx, body_y, left_w, 728, theme, top_col=theme.card_bot, bot_col=theme.bg_bot, radius=14, frame_thickness=2, ornaments=False, shadow_alpha=24, seed=85)

    bag_items = [
        ("item_dew", "翡翠清泉圣露", 3, "汲自翡翠瀑布底石亭圣泉的清冽灵露，为全队大幅回复生命。", "风鸣翠谷宝箱 / 商铺", 120, True),
        ("item_elixir", "古磨坊风脉合剂", 3, "以古林苔藓晶脂与风铃香草调成的合剂，回复全队 280 点生命并充能 22 点协奏。", "星露炼金馆 / 合成", 130, False),
        ("item_herb", "治疗草药", 1, "晨风山坡采摘的鲜嫩药草，恢复单体队友 95 点生命。", "山坡采集 / 商铺", 20, False),
    ]
    cw = (left_w - 56) // 2
    ch = 166
    for i, (ic_nm, nm, qty, desc, src, sell_g, sel) in enumerate(bag_items):
        ci = i % 2
        ri = i // 2
        ix = hx + 18 + ci * (cw + 20)
        iy = body_y + 20 + ri * (ch + 18)
        paste_panel(
            canvas, ix, iy, cw, ch, theme,
            top_col=theme.card_sel_top if sel else theme.card_top,
            bot_col=theme.card_sel_bot if sel else theme.card_bot,
            radius=12, frame_thickness=3 if sel else 2, ornaments=sel, compact_ornaments=True, shadow_alpha=26, seed=90 + i
        )
        if sel:
            draw_selection_cursor(d, ix + 14, iy + 26, theme, scale=1.0)
        draw_icon_badge(canvas, assets, ic_nm, ix + 22, iy + 28, 72, theme, rarity_border=theme.accent_secondary if sel else theme.border_mid)
        draw_text(d, fonts, (ix + 108, iy + 24), nm, 21, theme.ink_dark)
        draw_text(d, fonts, (ix + cw - 20, iy + 24), f"x{qty}", 22, theme.accent_warm, anchor="ra")
        wrapped = wrap_text(fonts, desc, 15, cw - 134)
        for li, ln in enumerate(wrapped[:2]):
            draw_text(d, fonts, (ix + 108, iy + 58 + li * 22), ln, 15, theme.ink_mid)
        draw_text(d, fonts, (ix + 24, iy + 128), f"来源：{src}", 15, theme.ink_light)
        draw_pill(d, fonts, ix + cw - 114, iy + 120, f"回收 {sell_g}G", 15, theme.tag_bg, theme.border_mid, theme.accent_secondary, pad_x=10, pad_y=4)

    # Right side: 3 stacked sculpted cards
    # Card 1: Selected Item Inspector
    paste_panel(canvas, right_x, body_y, right_w, 228, theme, top_col=theme.card_sel_top, bot_col=theme.card_sel_bot, radius=14, frame_thickness=3, ornaments=False, shadow_alpha=28, seed=95)
    draw_icon_badge(canvas, assets, "item_dew", right_x + 20, body_y + 20, 74, theme, rarity_border=theme.accent_secondary)
    draw_text(d, fonts, (right_x + 108, body_y + 18), "翡翠清泉圣露（持有 x3）", 21, theme.ink_dark)
    insp_lines = wrap_text(fonts, "汲自翡翠瀑布底石亭圣泉的清冽灵露，为全队大幅回复生命。", 15, right_w - 134)
    for li, ln in enumerate(insp_lines[:2]):
        draw_text(d, fonts, (right_x + 108, body_y + 48 + li * 20), ln, 15, theme.ink_mid)
    draw_text(d, fonts, (right_x + 108, body_y + 92), "来源：风鸣翠谷宝箱  |  回收约 120 G", 15, theme.ink_light)
    draw_button_box(d, fonts, right_x + 20, body_y + 122, right_w - 40, 40, "立即在探索中使用", 18, theme, kind="primary")
    draw_text(d, fonts, (right_x + 20, body_y + 184), "快捷绑定：", 16, theme.ink_dark)
    for fi in range(4):
        draw_button_box(d, fonts, right_x + 112 + fi * 130, body_y + 174, 118, 34, f"绑 F{fi + 1}", 15, theme, kind="secondary")

    # Card 2: Quickslot Configuration
    q_y = body_y + 240
    paste_panel(canvas, right_x, q_y, right_w, 246, theme, top_col=theme.card_top, bot_col=theme.card_bot, radius=14, frame_thickness=2, ornaments=False, shadow_alpha=24, seed=96)
    draw_text(d, fonts, (right_x + 20, q_y + 16), "快捷栏配置 [F1 - F4 / 战斗 5 - 8]", 19, theme.ink_dark)
    qslots = [
        ("F1", "item_smoke", "云瀑鸣珠 (x3)"),
        ("F2", "item_dew", "翡翠清泉圣露 (x3)"),
        ("F3", "acc_charm", "高地疾风护符 (x3)"),
        ("F4", "item_elixir", "古磨坊风脉合剂 (x3)"),
    ]
    for qi, (ktxt, qic, qnm) in enumerate(qslots):
        ry = q_y + 50 + qi * 46
        d.rounded_rectangle((right_x + 18, ry, right_x + right_w - 18, ry + 38), radius=9, fill=theme.tag_bg, outline=theme.border_inner, width=1)
        draw_pill(d, fonts, right_x + 26, ry + 5, ktxt, 15, theme.card_top, theme.border_mid, theme.accent_primary, pad_x=10, pad_y=3)
        canvas.alpha_composite(assets.icon(qic, 28), (right_x + 84, ry + 5))
        draw_text(d, fonts, (right_x + 122, ry + 19), qnm, 16, theme.ink_dark, anchor="lm")
        draw_button_box(d, fonts, right_x + right_w - 182, ry + 4, 76, 30, f"绑{ktxt}", 15, theme, kind="primary")
        draw_button_box(d, fonts, right_x + right_w - 98, ry + 4, 68, 30, "清空", 15, theme, kind="secondary")

    # Card 3: Ration Box
    r_y = q_y + 258
    paste_panel(canvas, right_x, r_y, right_w, 230, theme, top_col=theme.card_top, bot_col=theme.card_bot, radius=14, frame_thickness=2, ornaments=False, shadow_alpha=24, seed=97)
    draw_text(d, fonts, (right_x + 20, r_y + 18), "风味干粮盒（3 槽 · 全队实时持续增益）", 19, theme.ink_dark)
    for ri in range(3):
        ry = r_y + 54 + ri * 54
        d.rounded_rectangle((right_x + 18, ry, right_x + right_w - 18, ry + 44), radius=9, fill=theme.tag_bg, outline=theme.border_inner, width=1)
        canvas.alpha_composite(assets.icon("item_bread", 32), (right_x + 28, ry + 6))
        draw_text(d, fonts, (right_x + 70, ry + 5), f"干粮槽 {ri + 1}（空闲）", 16, theme.ink_dark)
        draw_text(d, fonts, (right_x + 70, ry + 25), "可从「风味干粮盒」分类放入烘烤美食", 15, theme.ink_light)
        draw_button_box(d, fonts, right_x + right_w - 122, ry + 7, 94, 30, "放入干粮", 15, theme, kind="secondary")

    fy = my + mh - 50
    d.line([(hx, fy - 6), (hx + hw, fy - 6)], fill=(*theme.border_mid, 140), width=1)
    draw_text(d, fonts, (hx + 6, fy + 10), "轻点页签或按 [Q / E] 切换养成模块，[Esc] 返回探索", 16, theme.ink_mid)
    draw_text(d, fonts, (hx + hw - 6, fy + 10), "[Q / E] 切页签  |  [1-4] 切同伴  |  [J] 任务日志  |  [Esc] 关闭", 16, theme.ink_mid, anchor="ra")
    return canvas


def render_combat_screen(bg_path: pathlib.Path, theme: ThemeSpec, fonts: FontVault, assets: AssetVault) -> Image.Image:
    canvas = load_backdrop(bg_path, None)
    d = ImageDraw.Draw(canvas)
    is_dark = theme.surface_style == "ceramic"
    fg = theme.ink_on_header if is_dark else theme.ink_dark
    sub = (212, 228, 246) if is_dark else theme.ink_mid

    # 1. Top-center Boss Gauge
    bx, by, bw, bh = 626, 22, 668, 102
    paste_panel(
        canvas, bx, by, bw, bh, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=14, frame_thickness=3, ornaments=True, compact_ornaments=True, dark_enamel=is_dark, seed=101
    )
    draw_pill(d, fonts, bx + 18, by + 13, "冠名精英", 15, theme.accent_warm, theme.border_outer, (255, 250, 238), pad_x=10, pad_y=3)
    draw_text(d, fonts, (bx + 114, by + 16), "赤铁劫道队长 · 格雷  Lv.11", 21, fg)
    draw_text(d, fonts, (bx + bw - 20, by + 13), "仇恨锁定：巴隆", 15, theme.border_inner if is_dark else theme.accent_danger, anchor="ra")
    draw_text(d, fonts, (bx + bw - 20, by + 35), "11600 / 11600", 16, fg, anchor="ra")
    draw_progress_bar(d, bx + 18, by + 48, bw - 200, 14, 1.0, theme.accent_danger, theme)
    # Break combo chain pills
    p1 = draw_pill(d, fonts, bx + 18, by + 68, "破衡", 15, theme.card_top, theme.border_mid, theme.ink_dark, pad_x=10, pad_y=2)
    draw_text(d, fonts, (bx + 18 + p1 + 8, by + 79), "→", 16, fg, anchor="lm")
    p2 = draw_pill(d, fonts, bx + 18 + p1 + 26, by + 68, "倾覆", 15, theme.card_top, theme.border_mid, theme.ink_dark, pad_x=10, pad_y=2)
    draw_text(d, fonts, (bx + 18 + p1 + 26 + p2 + 8, by + 79), "→", 16, fg, anchor="lm")
    draw_pill(d, fonts, bx + 18 + p1 + p2 + 52, by + 68, "暴风终结", 15, theme.accent_warm, theme.border_outer, (255, 250, 238), pad_x=12, pad_y=2)
    draw_pill(d, fonts, bx + bw - 108, by + 68, "风系弱点", 15, theme.accent_primary, theme.border_outer, (255, 250, 238), pad_x=10, pad_y=2)

    paste_panel(
        canvas, 1314, 24, 126, 44, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=10, frame_thickness=2, ornaments=False, dark_enamel=is_dark, seed=102
    )
    draw_text(d, fonts, (1377, 46), "[Esc] 撤退", 16, fg, anchor="mm")

    # 2. Top-left Wind Resonance + 3 Hero Status Cards
    paste_panel(
        canvas, 26, 22, 304, 80, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=12, frame_thickness=2, ornaments=True, compact_ornaments=True, dark_enamel=is_dark, seed=103
    )
    canvas.alpha_composite(assets.icon("ui_windbell", 32), (38, 30))
    draw_text(d, fonts, (78, 34), "风鸣协奏", 18, fg)
    draw_text(d, fonts, (312, 34), "0.0 / 3", 18, theme.border_inner if is_dark else theme.accent_primary, anchor="ra")
    draw_progress_bar(d, 40, 62, 274, 8, 0.28, theme.accent_secondary, theme)
    draw_text(d, fonts, (40, 76), "普攻与接技积攒协奏共鸣", 15, sub)

    heroes = [
        ("aren", "艾伦", "主控", 158, 158, 0.42, [("破衡·就绪", theme.accent_primary)]),
        ("baron", "巴隆", "仇恨", 285, 285, 0.78, [("嘲讽·就绪", theme.accent_warm), ("倾覆·就绪", theme.accent_secondary)]),
        ("lina", "莉娜", "[3]", 221, 221, 0.30, [("治疗·就绪", theme.accent_heal), ("增益·就绪", theme.accent_primary)]),
    ]
    hy = 116
    for idx, (pid, pname, badge, hp, mhp, aggro, tags) in enumerate(heroes):
        paste_panel(
            canvas, 26, hy, 304, 134, theme,
            top_col=theme.hud_top, bot_col=theme.hud_bot,
            radius=12, frame_thickness=3 if idx == 0 else 2, ornaments=True, compact_ornaments=True, dark_enamel=is_dark, seed=110 + idx
        )
        draw_portrait_medallion(canvas, assets, pid, 38, hy + 14, 72, theme, border_col=theme.accent_secondary if idx == 0 else theme.border_mid)
        draw_text(d, fonts, (120, hy + 14), pname, 21, fg)
        draw_pill(d, fonts, 246, hy + 14, badge, 15, theme.accent_warm if idx < 2 else theme.tag_bg, theme.border_outer, (255, 250, 238) if idx < 2 else theme.ink_dark, pad_x=10, pad_y=2)
        draw_progress_bar(d, 120, hy + 46, 194, 11, hp / float(mhp), theme.accent_heal, theme)
        draw_text(d, fonts, (120, hy + 62), f"{hp}/{mhp}", 15, fg)
        draw_text(d, fonts, (314, hy + 62), "绝技 0%", 15, sub, anchor="ra")
        draw_text(d, fonts, (120, hy + 82), "仇恨", 15, sub)
        draw_progress_bar(d, 160, hy + 86, 154, 7, aggro, theme.accent_warm, theme)
        tx_t = 38
        for tag_txt, tag_col in tags:
            pw_t = draw_pill(d, fonts, tx_t, hy + 102, tag_txt, 15, theme.card_top, tag_col, tag_col, pad_x=9, pad_y=2)
            tx_t += pw_t + 8
        hy += 146

    # 3. Top-right minimap & audio
    draw_minimap_ornament(canvas, fonts, 1796, 114, 78, theme, combat=True)
    paste_panel(
        canvas, 1712, 204, 168, 40, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=10, frame_thickness=2, ornaments=False, dark_enamel=is_dark, seed=118
    )
    draw_text(d, fonts, (1796, 224), "[M] 音效:开", 15, fg, anchor="mm")

    # 4. Bottom-center Defense & Hotbar Items (clean compact cards without inner corner rivets)
    paste_panel(
        canvas, 902, 956, 168, 96, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=12, frame_thickness=2, ornaments=False, dark_enamel=is_dark, seed=120
    )
    draw_pill(d, fonts, 916, 970, "F", 15, theme.card_top, theme.border_mid, theme.ink_dark, pad_x=9, pad_y=2)
    draw_text(d, fonts, (952, 972), "格挡弹反", 16, fg)
    draw_text(d, fonts, (986, 1022), "格挡就绪", 15, theme.border_inner if is_dark else theme.accent_heal, anchor="mm")

    paste_panel(
        canvas, 1082, 956, 184, 96, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=12, frame_thickness=2, ornaments=False, dark_enamel=is_dark, seed=121
    )
    draw_pill(d, fonts, 1094, 970, "Space", 15, theme.card_top, theme.border_mid, theme.ink_dark, pad_x=8, pad_y=2)
    draw_text(d, fonts, (1160, 972), "闪避反击", 16, fg)
    draw_text(d, fonts, (1174, 1022), "闪避就绪", 15, theme.border_inner if is_dark else theme.accent_primary, anchor="mm")

    paste_panel(
        canvas, 1278, 956, 276, 96, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=12, frame_thickness=2, ornaments=False, dark_enamel=is_dark, seed=122
    )
    hot_icons = [("5", "item_smoke"), ("6", "item_dew"), ("7", "acc_charm"), ("8", "item_elixir")]
    for hi, (hk, hic) in enumerate(hot_icons):
        hx_i = 1296 + hi * 63
        draw_icon_badge(canvas, assets, hic, hx_i, 968, 52, theme)
        draw_pill(d, fonts, hx_i - 4, 960, hk, 15, theme.border_outer, theme.border_inner, (255, 250, 238), pad_x=6, pad_y=1, radius=5)
        draw_text(d, fonts, (hx_i + 26, 1034), "x3", 15, fg, anchor="mm")

    # 5. Bottom-right Tactical Hint & Sculpted Art Medallions
    paste_panel(
        canvas, 1584, 650, 310, 42, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=10, frame_thickness=2, ornaments=False, dark_enamel=is_dark, seed=124
    )
    draw_text(d, fonts, (1739, 671), "正面交锋 · 绕至侧背可增伤", 16, fg, anchor="mm")

    arts = [
        (1588, 706, "J", "art_slash", "烈风斩", ""),
        (1744, 706, "U", "art_whirl", "炽风旋刃", ""),
        (1588, 826, "K", "art_pierce", "破衡突刺", "破衡"),
        (1588, 946, "L", "art_burst", "背影绝杀", "背+35%"),
    ]
    for ax, ay, ak, aic, anm, atag in arts:
        w_box = 142
        h_box = 108
        paste_panel(
            canvas, ax, ay, w_box, h_box, theme,
            top_col=theme.hud_top, bot_col=theme.hud_bot,
            radius=12, frame_thickness=2, ornaments=False, dark_enamel=is_dark, seed=130 + ax + ay
        )
        draw_pill(d, fonts, ax + 8, ay + 6, ak, 15, theme.border_outer, theme.border_inner, (255, 250, 238), pad_x=7, pad_y=1, radius=6)
        if atag:
            tag_w = text_width(fonts, atag, 15) + 12
            draw_pill(d, fonts, ax + w_box - tag_w - 8, ay + 6, atag, 15, theme.accent_warm, theme.border_outer, (255, 250, 238), pad_x=6, pad_y=1, radius=6)
        draw_icon_badge(canvas, assets, aic, ax + (w_box - 48) // 2, ay + 30, 48, theme, rarity_border=theme.border_inner)
        draw_text(d, fonts, (ax + w_box * 0.5, ay + h_box - 14), anm, 16, fg, anchor="mm")

    # Ultimate Skill Circle Medallion [I]
    ux, uy, uw, uh = 1744, 838, 146, 212
    paste_panel(
        canvas, ux, uy, uw, uh, theme,
        top_col=theme.hud_top, bot_col=theme.hud_bot,
        radius=18, frame_thickness=3, ornaments=True, compact_ornaments=True, dark_enamel=is_dark, seed=140
    )
    draw_pill(d, fonts, ux + 56, uy + 14, "I", 15, theme.accent_warm, theme.border_outer, (255, 250, 238), pad_x=10, pad_y=2, radius=6)
    draw_icon_badge(canvas, assets, "art_buff", ux + (uw - 74) // 2, uy + 52, 74, theme, rarity_border=theme.accent_secondary)
    draw_text(d, fonts, (ux + uw * 0.5, uy + 150), "苍风绝鸣剑", 17, fg, anchor="mm")
    draw_text(d, fonts, (ux + uw * 0.5, uy + 180), "充能 0%", 16, theme.border_inner if is_dark else theme.accent_warm, anchor="mm")

    return canvas


def build_4screen_sheet(
    screens: List[Tuple[str, Image.Image]],
    theme: ThemeSpec,
    fonts: FontVault,
) -> Image.Image:
    board = Image.new("RGBA", (2400, 1480), (*theme.bg_bot, 255))
    paste_panel(board, 24, 18, 2352, 92, theme, top_col=theme.header_top, bot_col=theme.header_bot, radius=14, frame_thickness=3, ornaments=True, compact_ornaments=True, dark_enamel=(theme.surface_style == "ceramic"), seed=201)
    d = ImageDraw.Draw(board)
    h_ink = theme.ink_on_header
    h_sub = (212, 228, 246) if theme.surface_style == "ceramic" else theme.ink_mid
    draw_text(d, fonts, (54, 42), f"{theme.title_zh}  ·  四屏核心界面实机总览", 30, h_ink)
    draw_text(d, fonts, (54, 80), f"{theme.subtitle_zh}   |   全原创设计，零参考作元素照搬", 18, h_sub)

    cell_w, cell_h = 1152, 648
    coords = [(36, 128), (1212, 128), (36, 804), (1212, 804)]
    for (title, im), (cx, cy) in zip(screens, coords):
        paste_panel(board, cx - 8, cy - 8, cell_w + 16, cell_h + 16, theme, top_col=theme.card_top, bot_col=theme.card_bot, radius=12, frame_thickness=3, ornaments=False, seed=210)
        thumb = im.resize((cell_w, cell_h), Image.Resampling.LANCZOS)
        board.alpha_composite(thumb, (cx, cy))
        draw_pill(d, fonts, cx + 14, cy + 12, title, 18, theme.header_top, theme.border_inner, theme.ink_on_header, pad_x=14, pad_y=6)
    return board


def build_comparison_board(
    old_paths: List[Tuple[str, pathlib.Path]],
    prop_a: List[Image.Image],
    prop_b: List[Image.Image],
    fonts: FontVault,
) -> Image.Image:
    W, H = 3600, 2760
    board = Image.new("RGBA", (W, H), (244, 240, 231, 255))
    d = ImageDraw.Draw(board)

    # Top title banner
    d.rounded_rectangle((36, 26, W - 36, 148), radius=16, fill=(44, 34, 24), outline=(198, 148, 63), width=3)
    draw_text(d, fonts, (W * 0.5, 66), "晨风镇物语 · R41 UI 重做两版原创设计稿与新旧对比总板（待选定拍板）", 38, (255, 247, 226), anchor="mm")
    draw_text(d, fonts, (W * 0.5, 114), "左列：R40 现状（偏扁平 SaaS 卡片风）   |   中列：方案 A〈风铃金箔手札〉羊皮纸×暖铜风铃边框   |   右列：方案 B〈晴海瓷釉纹章〉海港瓷白×群青金铆钉", 22, (230, 212, 176), anchor="mm")

    col_titles = [
        ("R40 现状对照（偏 SaaS 扁平白/蓝卡）", (96, 108, 124), (245, 248, 252)),
        ("方案 A〈风铃金箔手札 · Sunlit Vellum & Brass〉", (116, 77, 29), (255, 246, 224)),
        ("方案 B〈晴海瓷釉纹章 · Azure Ceramic & Ivory Gold〉", (23, 59, 97), (242, 248, 255)),
    ]
    col_w = 1080
    col_h = 608
    row_x = [174, 1308, 2442]

    for ci, (ctitle, cbg, cfg) in enumerate(col_titles):
        d.rounded_rectangle((row_x[ci], 168, row_x[ci] + col_w, 218), radius=10, fill=cbg, outline=(198, 148, 63), width=2)
        draw_text(d, fonts, (row_x[ci] + col_w * 0.5, 193), ctitle, 22, cfg, anchor="mm")

    for ri, (row_lbl, old_p) in enumerate(old_paths):
        ry = 236 + ri * (col_h + 26)
        # Vertical row label strip
        d.rounded_rectangle((36, ry, 152, ry + col_h), radius=12, fill=(58, 44, 30), outline=(198, 148, 63), width=2)
        wrapped = wrap_text(fonts, row_lbl, 22, 86)
        cy0 = ry + col_h * 0.5 - (len(wrapped) - 1) * 16
        for li, ln in enumerate(wrapped):
            draw_text(d, fonts, (94, cy0 + li * 32), ln, 22, (255, 246, 224), anchor="mm")

        old_im = Image.open(old_p).convert("RGBA").resize((col_w, col_h), Image.Resampling.LANCZOS)
        a_im = prop_a[ri].resize((col_w, col_h), Image.Resampling.LANCZOS)
        b_im = prop_b[ri].resize((col_w, col_h), Image.Resampling.LANCZOS)

        for ci, cell_im in enumerate([old_im, a_im, b_im]):
            cx = row_x[ci]
            d.rounded_rectangle((cx - 4, ry - 4, cx + col_w + 4, ry + col_h + 4), radius=10, fill=(210, 198, 178), outline=(128, 108, 80), width=2)
            board.alpha_composite(cell_im, (cx, ry))

    return board


def main() -> int:
    parser = argparse.ArgumentParser(description="Render Windbell City R41 UI Redesign Proposals A & B + Old/New Comparison Board.")
    parser.add_argument("--bg-dialogue", type=pathlib.Path, default=R40_FIXED_CAMS_DIR / "cam02_hero_npc_lineup.png")
    parser.add_argument("--bg-shop", type=pathlib.Path, default=R40_FIXED_CAMS_DIR / "cam03_harbor_market.png")
    parser.add_argument("--bg-growth", type=pathlib.Path, default=R40_FIXED_CAMS_DIR / "cam01_town_plaza.png")
    parser.add_argument("--bg-combat", type=pathlib.Path, default=R40_FIXED_CAMS_DIR / "cam08_boss_clearing_shot10.png")
    parser.add_argument("--out-dir", type=pathlib.Path, required=True)
    args = parser.parse_args()

    for flag_name, p in [("dialogue", args.bg_dialogue), ("shop", args.bg_shop), ("growth", args.bg_growth), ("combat", args.bg_combat)]:
        if not p.exists():
            print(f"[ERROR] Missing --bg-{flag_name} backdrop: {p}", file=sys.stderr)
            return 2

    old_screens = [
        ("探索与角色对话", R40_SHOWCASE_DIR / "02_r40_dialogue_box_clean_polish.png"),
        ("海港拱廊大市集", R40_SHOWCASE_DIR / "03_r40_harbor_market_ui_upgraded.png"),
        ("晨风冒险手札", R40_SHOWCASE_DIR / "04_r40_growth_items_quests_ui.png"),
        ("东郊实时战斗", R40_SHOWCASE_DIR / "07_r40_east_elite_captain_combat.png"),
    ]
    for lbl, op in old_screens:
        if not op.exists():
            print(f"[ERROR] Missing R40 reference screenshot ({lbl}): {op}", file=sys.stderr)
            return 2

    args.out_dir.mkdir(parents=True, exist_ok=True)
    fonts = FontVault(FONT_MAIN_PATH, FONT_NUM_PATH)
    assets = AssetVault()

    renderers = [
        ("01_dialogue", "探索对话 HUD", args.bg_dialogue, render_dialogue_screen),
        ("02_shop", "海港拱廊大市集", args.bg_shop, render_shop_screen),
        ("03_growth", "晨风冒险手札", args.bg_growth, render_growth_screen),
        ("04_combat", "东郊实时战斗", args.bg_combat, render_combat_screen),
    ]

    imgs_a: List[Image.Image] = []
    imgs_b: List[Image.Image] = []
    labeled_a: List[Tuple[str, Image.Image]] = []
    labeled_b: List[Tuple[str, Image.Image]] = []

    for slug, title, bgp, fn in renderers:
        im_a = fn(bgp, THEME_A, fonts, assets)
        out_a = args.out_dir / f"proposal_A_{slug}.png"
        im_a.convert("RGB").save(out_a, optimize=True)
        imgs_a.append(im_a)
        labeled_a.append((f"{THEME_A.title_zh} · {title}", im_a))

        im_b = fn(bgp, THEME_B, fonts, assets)
        out_b = args.out_dir / f"proposal_B_{slug}.png"
        im_b.convert("RGB").save(out_b, optimize=True)
        imgs_b.append(im_b)
        labeled_b.append((f"{THEME_B.title_zh} · {title}", im_b))

    sheet_a = build_4screen_sheet(labeled_a, THEME_A, fonts)
    sheet_a.convert("RGB").save(args.out_dir / "proposal_A_4screen_sheet.png", optimize=True)

    sheet_b = build_4screen_sheet(labeled_b, THEME_B, fonts)
    sheet_b.convert("RGB").save(args.out_dir / "proposal_B_4screen_sheet.png", optimize=True)

    comp = build_comparison_board(old_screens, imgs_a, imgs_b, fonts)
    comp_path = args.out_dir / "UI换皮两版设计稿与新旧对比总板.png"
    comp.convert("RGB").save(comp_path, optimize=True)

    char_cnt, missing = fonts.verify_all_glyphs()
    print(f"Rendered 11 PNG deliverables into: {args.out_dir}")
    print(f"Font glyph coverage check: {char_cnt} distinct chars checked, {len(missing)} missing.")
    if missing:
        print(f"[ERROR] Missing glyphs in {FONT_MAIN_PATH.name}: {missing}", file=sys.stderr)
        return 3
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
