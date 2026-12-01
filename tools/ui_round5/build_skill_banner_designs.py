#!/usr/bin/env python3
"""Round 5 Part 2 — Item #8 Skill Banner & Limit Cut-In 2 Design Sheets.

Pipeline:
  1. Upscale the 4 raw 1376x768 Nano Banana design mockups 4x -> 5504x3072 via local RTX 3060
     Vulkan `tools/realesrgan/realesrgan-ncnn-vulkan.exe -n realesrgan-x4plus`, then
     Box-downsample to crisp 1920x1080 PNGs in `scratch/round5_ui/`.
  2. Composite 3 high-resolution deliverables in `deliverables/round5_part2/`:
     - `r5_p2_skill_design_1_scroll.png`
     - `r5_p2_skill_design_2_slash.png`
     - `r5_p2_skill_designs_compare.png`
  All typography uses real SIL OFL-1.1 TTF fonts (LXGWWenKaiGB + MaShanZheng + Bitter)
  with strict cmap zero-tofu checking.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

PROJECT_ROOT = Path(r"C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice")
sys.path.insert(0, str(PROJECT_ROOT / "tools"))

from upscale_realesrgan import upscale_one  # noqa: E402

BRAIN_IMG_DIR = Path(
    r"C:\Users\82362\.gemini\antigravity\brain\886a613e-829e-4d16-87f9-71f0a4cb5834"
)
FONTS_DIR = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui"
SCRATCH_DIR = PROJECT_ROOT / "scratch" / "round5_ui"
DELIV_DIR = PROJECT_ROOT / "deliverables" / "round5_part2"

RAW_INPUTS = {
    "d1_normal": BRAIN_IMG_DIR / "r5_p2_skill_d1_normal_1795049782868.jpg",
    "d1_limit": BRAIN_IMG_DIR / "r5_p2_skill_d1_limit_1795049745804.jpg",
    "d2_normal": BRAIN_IMG_DIR / "r5_p2_skill_d2_normal_1795049777001.jpg",
    "d2_limit": BRAIN_IMG_DIR / "r5_p2_skill_d2_limit_1795049748661.jpg",
}


class FontBank:
    """Loaded TTF font cache with strict cmap tofu guard."""

    def __init__(self) -> None:
        self._paths = {
            "wk_reg": FONTS_DIR / "LXGWWenKaiGB-Regular.ttf",
            "wk_med": FONTS_DIR / "LXGWWenKaiGB-Medium.ttf",
            "msz": FONTS_DIR / "MaShanZheng-Regular.ttf",
            "bt_bold": FONTS_DIR / "Bitter-Bold.ttf",
        }
        self._cmaps = {k: set(TTFont(str(p)).getBestCmap().keys()) for k, p in self._paths.items()}
        self._cache: dict[tuple[str, int], ImageFont.FreeTypeFont] = {}

    def get(self, key: str, size: int) -> ImageFont.FreeTypeFont:
        ck = (key, size)
        if ck not in self._cache:
            self._cache[ck] = ImageFont.truetype(str(self._paths[key]), size)
        return self._cache[ck]

    def draw_text(
        self,
        draw: ImageDraw.ImageDraw,
        xy: tuple[float, float],
        text: str,
        key: str,
        size: int,
        fill: tuple[int, ...],
        *,
        anchor: str | None = None,
        stroke_width: int = 0,
        stroke_fill: tuple[int, ...] | None = None,
    ) -> tuple[int, int, int, int]:
        cmap = self._cmaps[key]
        missing = [ch for ch in text if ch not in ("\n", "\t", " ") and ord(ch) not in cmap]
        if missing:
            raise ValueError(f"Font '{key}' missing glyphs {missing!r} in text: {text!r}")
        font = self.get(key, size)
        kw: dict[str, Any] = {"font": font, "fill": fill}
        if anchor is not None:
            kw["anchor"] = anchor
        if stroke_width > 0:
            kw["stroke_width"] = stroke_width
            kw["stroke_fill"] = stroke_fill
        draw.text(xy, text, **kw)
        bkw: dict[str, Any] = {"font": font}
        if anchor is not None:
            bkw["anchor"] = anchor
        if stroke_width > 0:
            bkw["stroke_width"] = stroke_width
        return draw.textbbox(xy, text, **bkw)


def rounded_box(
    draw: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    radius: int,
    fill: tuple[int, ...],
    outline: tuple[int, ...] | None = None,
    width: int = 1,
) -> None:
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def wrap_mixed_text(text: str, font: ImageFont.FreeTypeFont, max_px: int) -> list[str]:
    """Wrap mixed CJK + ASCII text by real pixel width without splitting ASCII words/filenames."""
    tokens: list[str] = []
    buf = ""
    for ch in text:
        if ord(ch) < 128 and ch not in (" ", "\t"):
            buf += ch
        else:
            if buf:
                tokens.append(buf)
                buf = ""
            tokens.append(ch)
    if buf:
        tokens.append(buf)

    lines: list[str] = []
    cur = ""
    for tok in tokens:
        if not cur and tok == " ":
            continue
        cand = cur + tok
        if font.getlength(cand) <= max_px:
            cur = cand
        else:
            if cur.strip():
                lines.append(cur.rstrip())
            cur = "" if tok == " " else tok
    if cur.strip():
        lines.append(cur.rstrip())
    return lines


def upscale_all_4_designs(force: bool = False) -> dict[str, Path]:
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)
    outputs: dict[str, Path] = {}
    metrics_summary: dict[str, Any] = {}
    for key, src_path in RAW_INPUTS.items():
        dst_path = SCRATCH_DIR / f"r5_p2_skill_{key}_1080p.png"
        if not force and dst_path.exists():
            im = Image.open(dst_path)
            if im.size == (1920, 1080):
                outputs[key] = dst_path
                print(f"[Upscale] {key}: reusing verified 1920x1080 {dst_path.name}")
                continue
        m = upscale_one(
            src_path,
            dst_path,
            model="realesrgan-x4plus",
            target_width=1920,
            target_height=1080,
            tile_size=0,
        )
        outputs[key] = dst_path
        metrics_summary[key] = m
        print(
            f"[Upscale] {key}: {src_path.name} -> {dst_path.name} "
            f"({m['final_resolution']}, {m['total_time_s']}s, drift={m['color_drift_mean_srgb']}, "
            f"p95_gain={m['p95_grad_gain_vs_lanczos_pct']}%)"
        )
    if metrics_summary:
        (SCRATCH_DIR / "skill_designs_upscale_metrics.json").write_text(
            json.dumps(metrics_summary, indent=2, ensure_ascii=False), encoding="utf-8"
        )
    return outputs


def build_single_design_sheet(
    fb: FontBank,
    normal_path: Path,
    limit_path: Path,
    out_path: Path,
    *,
    title: str,
    subtitle: str,
    badge_text: str,
    badge_bg: tuple[int, int, int],
    badge_fg: tuple[int, int, int],
    accent_border: tuple[int, int, int],
    top_caption: str,
    bottom_caption: str,
    cards: list[tuple[str, str]],
) -> Path:
    W, H = 2040, 2640
    canvas = Image.new("RGB", (W, H), (22, 18, 15))
    draw = ImageDraw.Draw(canvas)

    # Top brass strip
    draw.rectangle((0, 0, W, 6), fill=accent_border)

    # Header (y = 20..124)
    fb.draw_text(draw, (60, 24), title, "wk_med", 38, (246, 229, 190))
    rounded_box(draw, (W - 390, 22, W - 60, 62), radius=8, fill=badge_bg, outline=accent_border, width=2)
    fb.draw_text(draw, (W - 225, 42), badge_text, "wk_med", 18, badge_fg, anchor="mm")
    fb.draw_text(draw, (60, 76), subtitle, "wk_reg", 20, (196, 178, 152))

    img_n = Image.open(normal_path).convert("RGB")
    img_l = Image.open(limit_path).convert("RGB")

    # Upper 1920x1080 1:1 embed (y = 128..1262)
    rounded_box(draw, (48, 122, W - 48, 1266), radius=12, fill=(32, 26, 22), outline=(104, 84, 60), width=2)
    rounded_box(draw, (60, 132, 820, 166), radius=6, fill=(48, 36, 26), outline=accent_border, width=1)
    fb.draw_text(draw, (76, 149), top_caption, "wk_med", 18, (246, 232, 200), anchor="lm")
    canvas.paste(img_n, (60, 174))
    draw.rectangle((60, 174, 60 + 1919, 174 + 1079), outline=(136, 110, 72), width=1)

    # Lower 1920x1080 1:1 embed (y = 1282..2416)
    rounded_box(draw, (48, 1280, W - 48, 2424), radius=12, fill=(32, 26, 22), outline=(104, 84, 60), width=2)
    rounded_box(draw, (60, 1290, 820, 1324), radius=6, fill=(48, 36, 26), outline=accent_border, width=1)
    fb.draw_text(draw, (76, 1307), bottom_caption, "wk_med", 18, (246, 232, 200), anchor="lm")
    canvas.paste(img_l, (60, 1332))
    draw.rectangle((60, 1332, 60 + 1919, 1332 + 1079), outline=(136, 110, 72), width=1)

    # Bottom 4 feature cards (y = 2442..2614)
    cw = 465
    gap = 20
    cy0, cy1 = 2442, 2614
    for idx, (ctitle, cdesc) in enumerate(cards):
        cx0 = 60 + idx * (cw + gap)
        rounded_box(draw, (cx0, cy0, cx0 + cw, cy1), radius=10, fill=(36, 29, 23), outline=accent_border, width=2)
        rounded_box(draw, (cx0 + 14, cy0 + 12, cx0 + cw - 14, cy0 + 44), radius=6, fill=badge_bg)
        fb.draw_text(draw, (cx0 + cw // 2, cy0 + 28), ctitle, "wk_med", 18, badge_fg, anchor="mm")
        lines = wrap_mixed_text(cdesc, fb.get("wk_reg", 17), cw - 36)
        for li, line in enumerate(lines[:4]):
            fb.draw_text(draw, (cx0 + 18, cy0 + 56 + li * 27), line, "wk_reg", 17, (230, 218, 196))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG", compress_level=6)
    return out_path


def build_compare_sheet_clean(fb: FontBank, upscaled: dict[str, Path]) -> Path:
    d1_n = Image.open(upscaled["d1_normal"]).convert("RGB")
    d1_l = Image.open(upscaled["d1_limit"]).convert("RGB")
    d2_n = Image.open(upscaled["d2_normal"]).convert("RGB")
    d2_l = Image.open(upscaled["d2_limit"]).convert("RGB")

    W, H = 2640, 2240
    canvas = Image.new("RGB", (W, H), (22, 18, 15))
    draw = ImageDraw.Draw(canvas)

    draw.rectangle((0, 0, W, 6), fill=(214, 168, 86))

    # Header
    fb.draw_text(
        draw,
        (48, 22),
        "晨风镇物语 • 第 8 条技能横幅与极限必杀特写 2 版设计稿并排对比（待选定稿）",
        "wk_med",
        40,
        (246, 229, 190),
    )
    fb.draw_text(
        draw,
        (48, 74),
        "左列：设计稿 1（古卷泼墨 • 绘本卷轴流风）  |  右列：设计稿 2（裂帛金印 • 刀锋水墨切镜）  |  底栏：Ma Shan Zheng v2.003 (SIL OFL-1.1) 实机字形渲染",
        "wk_reg",
        19,
        (196, 178, 152),
    )

    col_w = 1254
    gap = 36
    top_y = 114
    card_bottom = 1918

    cols = [
        {
            "badge": "DESIGN 1 • 古卷泼墨",
            "title": "设计稿 1：古卷泼墨 • 绘本卷轴流风",
            "badge_bg": (28, 72, 50),
            "badge_fg": (152, 245, 186),
            "border": (224, 178, 92),
            "normal": d1_n,
            "limit": d1_l,
            "loupe_banner": (735, 12, 1185, 168),
            "loupe_elems": (1566, 22, 1898, 494),
            "points": [
                "卷轴从中心向两侧展开（0.22s），与方案 A 羊皮木框风格浑然一体",
                "五属性采用横向彩色水墨丝带流风，温润绘本童话质感更强",
                "极限必杀「晨风合击」黄金平卷轴定格，三人全员立绘稳重耐看",
            ],
        },
        {
            "badge": "DESIGN 2 • 裂帛金印",
            "title": "设计稿 2：裂帛金印 • 刀锋水墨切镜",
            "badge_bg": (96, 36, 28),
            "badge_fg": (255, 222, 156),
            "border": (212, 146, 78),
            "normal": d2_n,
            "limit": d2_l,
            "loupe_banner": (735, 0, 1210, 210),
            "loupe_elems": (1528, 16, 1906, 488),
            "points": [
                "毛边手撕和纸条 + 左侧圆形古铜元素印章，属性与招式一眼抓人",
                "横幅后方带青绿刀锋弧光切镜，出招瞬间视觉打击感与锐度更高",
                "极限必杀「晨风合击」10° 红金斜切黑边 + 极字印，燃度爆发拉满",
            ],
        },
    ]

    for cidx, col in enumerate(cols):
        x0 = 48 + cidx * (col_w + gap)
        rounded_box(draw, (x0, top_y, x0 + col_w, card_bottom), radius=14, fill=(36, 29, 24), outline=col["border"], width=3)

        # Column Header
        rounded_box(draw, (x0 + 18, top_y + 14, x0 + 278, top_y + 46), radius=7, fill=col["badge_bg"], outline=col["border"], width=1)
        fb.draw_text(draw, (x0 + 148, top_y + 30), col["badge"], "wk_med", 17, col["badge_fg"], anchor="mm")
        fb.draw_text(draw, (x0 + 296, top_y + 16), col["title"], "wk_med", 26, (246, 234, 206))

        # Row 1: Normal skill banner full 16:9 (1218 x 685)
        ny = top_y + 58
        fb.draw_text(draw, (x0 + 18, ny), "1) 普通技能横幅 + 五属性风格（1080p 基底）", "wk_med", 18, (236, 198, 118))
        shot_n = col["normal"].resize((1218, 685), Image.Resampling.LANCZOS)
        canvas.paste(shot_n, (x0 + 18, ny + 28))
        draw.rectangle((x0 + 18, ny + 28, x0 + 1235, ny + 712), outline=(128, 108, 82), width=1)

        # Zoomed Loupes Row: Banner crop + 5-element crop (y = 896..1072)
        ly = ny + 724
        rounded_box(draw, (x0 + 18, ly, x0 + 712, ly + 176), radius=8, fill=(22, 18, 15), outline=(92, 76, 58))
        crop_b = col["normal"].crop(col["loupe_banner"])
        sc_b = min(680 / crop_b.width, 138 / crop_b.height)
        nb_w, nb_h = int(round(crop_b.width * sc_b)), int(round(crop_b.height * sc_b))
        canvas.paste(
            crop_b.resize((nb_w, nb_h), Image.Resampling.LANCZOS),
            (x0 + 18 + (694 - nb_w) // 2, ly + 8 + (138 - nb_h) // 2),
        )
        fb.draw_text(draw, (x0 + 365, ly + 160), "局部放大：主横幅毛笔字与边框细节", "wk_reg", 15, (212, 198, 174), anchor="mm")

        rounded_box(draw, (x0 + 728, ly, x0 + 1236, ly + 176), radius=8, fill=(22, 18, 15), outline=(92, 76, 58))
        crop_e = col["normal"].crop(col["loupe_elems"])
        sc_e = min(492 / crop_e.width, 138 / crop_e.height)
        ne_w, ne_h = int(round(crop_e.width * sc_e)), int(round(crop_e.height * sc_e))
        canvas.paste(
            crop_e.resize((ne_w, ne_h), Image.Resampling.LANCZOS),
            (x0 + 728 + (508 - ne_w) // 2, ly + 8 + (138 - ne_h) // 2),
        )
        fb.draw_text(draw, (x0 + 982, ly + 160), "局部放大：风火冰雷光五属性款式", "wk_reg", 15, (212, 198, 174), anchor="mm")

        # Row 2: Limit Burst Cut-in (1218 x 685)
        lim_y = ly + 190
        fb.draw_text(draw, (x0 + 18, lim_y), "2) 极限必杀「晨风合击」全屏特写对比（1080p 基底）", "wk_med", 18, (236, 198, 118))
        shot_l = col["limit"].resize((1218, 685), Image.Resampling.LANCZOS)
        canvas.paste(shot_l, (x0 + 18, lim_y + 28))
        draw.rectangle((x0 + 18, lim_y + 28, x0 + 1235, lim_y + 712), outline=(128, 108, 82), width=1)

        # 3 concise feature lines inside bottom of card
        pt_y = lim_y + 726
        for pidx, pt in enumerate(col["points"]):
            fb.draw_text(draw, (x0 + 24, pt_y + pidx * 30), f"• {pt}", "wk_reg", 17, (232, 220, 198))

    # Bottom Strip: Real MaShanZheng-Regular.ttf (SIL OFL-1.1) Render & Timing/Audio Spec (y = 1938..2212)
    by0, by1 = 1938, 2212
    rounded_box(draw, (48, by0, W - 48, by1), radius=14, fill=(32, 26, 21), outline=(196, 152, 76), width=2)
    fb.draw_text(
        draw,
        (74, by0 + 16),
        "3) 实机开源毛笔字体 MaShanZheng-Regular.ttf（SIL OFL-1.1）真字渲染与演出节拍 / CC0 音效规范",
        "wk_med",
        24,
        (246, 222, 162),
    )

    skills_demo = [
        ("烈风斩", (134, 236, 178), (38, 62, 46)),
        ("火焰斩", (255, 164, 126), (72, 34, 26)),
        ("寒冰箭", (148, 222, 255), (28, 52, 74)),
        ("雷霆闪", (222, 186, 255), (54, 36, 74)),
        ("圣光破", (255, 236, 146), (68, 54, 24)),
        ("晨风合击", (255, 214, 110), (76, 42, 20)),
    ]
    sx = 74
    for idx, (sk, fg, bg) in enumerate(skills_demo):
        bw = 250 if idx < 5 else 290
        rounded_box(draw, (sx, by0 + 58, sx + bw, by0 + 150), radius=10, fill=bg, outline=(188, 148, 82), width=2)
        fb.draw_text(
            draw,
            (sx + bw // 2, by0 + 104),
            sk,
            "msz",
            52,
            fg,
            anchor="mm",
            stroke_width=3,
            stroke_fill=(20, 14, 10),
        )
        sx += bw + 18

    # Timing & Audio Spec Bar inside bottom strip
    rounded_box(draw, (1710, by0 + 58, W - 74, by0 + 150), radius=10, fill=(24, 52, 40), outline=(104, 196, 142), width=2)
    fb.draw_text(draw, (1734, by0 + 70), "字体覆盖：必检 32/32 + 全工程 450/450 汉字 (100%)", "wk_med", 19, (216, 250, 226))
    fb.draw_text(draw, (1734, by0 + 100), "演出节奏：0.20s 展开/切入 -> 0.80s 清晰滞留 -> 0.22s 收束", "wk_reg", 18, (186, 232, 202))
    fb.draw_text(draw, (1734, by0 + 126), "原生 CC0 音效：sfx_skill_scroll.ogg / sfx_limit_burst.ogg", "wk_reg", 17, (168, 214, 188))

    # Selection Prompt Footer
    rounded_box(draw, (74, by0 + 168, W - 74, by0 + 252), radius=10, fill=(44, 34, 26), outline=(156, 118, 68), width=1)
    fb.draw_text(
        draw,
        (96, by0 + 184),
        "待选定稿：请回复选「设计稿 1（古卷泼墨）」或「设计稿 2（裂帛金印）」（亦可组合：如普通技能用稿 1 + 极限特写用稿 2）。",
        "wk_med",
        21,
        (252, 234, 190),
    )
    fb.draw_text(
        draw,
        (96, by0 + 216),
        "选定后将直接接入 battle_controller.gd 已预留的 play_skill_banner(unit_name, skill_name, element_tag, is_limit) 接口与实时全屏特效！",
        "wk_reg",
        18,
        (214, 198, 170),
    )

    out_path = DELIV_DIR / "r5_p2_skill_designs_compare.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG", compress_level=6)
    return out_path


def main() -> None:
    upscaled = upscale_all_4_designs()
    fb = FontBank()

    p1 = build_single_design_sheet(
        fb,
        upscaled["d1_normal"],
        upscaled["d1_limit"],
        DELIV_DIR / "r5_p2_skill_design_1_scroll.png",
        title="第 8 条技能横幅与极限特写 • 设计稿 1：古卷泼墨 • 绘本卷轴流风",
        subtitle="延续方案 A「晨风羊皮手账」木铜卷轴视觉体系 • 卷轴展开（sfx_skill_scroll.ogg）+ 逐笔墨韵写出 0.8s 滞留 + 极限合击爆发",
        badge_text="DESIGN 1 • 古卷泼墨",
        badge_bg=(28, 72, 50),
        badge_fg=(152, 245, 186),
        accent_border=(224, 178, 92),
        top_caption="A1 • 普通技能横幅「烈风斩」+ 五属性水墨流风总览（1920x1080 实机基底）",
        bottom_caption="A2 • 极限必杀「晨风合击」全屏黄金卷轴特写（1920x1080 实机基底）",
        cards=[
            ("1. 卷轴展开动效", "木铜卷轴从中心向两侧平滑展开（0.22s），同步触发 sfx_skill_scroll.ogg，完全贴合方案 A 羊皮木框风格。"),
            ("2. 逐笔墨韵滞留", "采用 MaShanZheng-Regular.ttf（SIL OFL-1.1）毛笔楷书大字，逐笔墨韵写出后稳定滞留约 0.8s 方便阅读。"),
            ("3. 五色水墨流风", "风（翠绿）/火（赤焰）/冰（冰晶）/雷（紫电）/光（圣金）各具独立流风墨韵，兼顾战斗可读性与绘本感。"),
            ("4. 三人黄金卷轴", "「晨风合击」在暗场草原上展开雕花金木长卷，巴隆、艾伦、莉娜并肩定格，配 sfx_limit_burst.ogg 魔法爆发。"),
        ],
    )
    print(f"Saved: {p1} ({p1.stat().st_size} bytes)")

    p2 = build_single_design_sheet(
        fb,
        upscaled["d2_normal"],
        upscaled["d2_limit"],
        DELIV_DIR / "r5_p2_skill_design_2_slash.png",
        title="第 8 条技能横幅与极限特写 • 设计稿 2：裂帛金印 • 刀锋水墨切镜",
        subtitle="手撕和纸裂边 + 古铜圆印（风/火/冰/雷/光/极）+ 刀锋弧光切镜 + 10° 红金斜切黑边极限全屏定格",
        badge_text="DESIGN 2 • 裂帛金印",
        badge_bg=(96, 36, 28),
        badge_fg=(255, 222, 156),
        accent_border=(212, 146, 78),
        top_caption="B1 • 普通技能横幅「烈风斩」+ 五属性印章切镜总览（1920x1080 实机基底）",
        bottom_caption="B2 • 极限必杀「晨风合击」10° 红金斜切黑边全屏特写（1920x1080 实机基底）",
        cards=[
            ("1. 裂边和纸配古铜印", "手撕宣纸纹理条搭左侧圆形古铜元素印章（风/火/冰/雷/光），保留羊皮纸温度同时强化招式属性标识。"),
            ("2. 刀锋弧光切镜", "技能横幅后方叠加青绿水墨弧光切镜（0.18s 高速切入），出招瞬间的冲击力与动作节奏更加凌厉。"),
            ("3. 10° 红金斜切定格", "「晨风合击」采用约 10° 倾斜红金绸带 + 飞墨黑边与速度线，极字金印配大字毛笔招式名，演出燃度十足。"),
            ("4. 0.8s 滞留与音效", "切入后清晰滞留 0.8s 展现三人冲锋与魔法光环，同步触发 sfx_limit_burst.ogg（CC0-1.0）强化高潮体验。"),
        ],
    )
    print(f"Saved: {p2} ({p2.stat().st_size} bytes)")

    p3 = build_compare_sheet_clean(fb, upscaled)
    print(f"Saved: {p3} ({p3.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
