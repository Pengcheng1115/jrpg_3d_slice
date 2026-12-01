#!/usr/bin/env python3
"""Compose Round 20 C2 master inspection board (`城镇概念C2定稿展板.png` + mirror).

Row 1 renders `C2_01_aerial` (1070x602) on the left and `C2_05_section` (1070x602) + an
independent 204px right-hand elevation ruler gutter on the right so labels NEVER overlap
buildings. Both Row-1 cards align cleanly via matching 32px bottom descriptor strips.
"""

from __future__ import annotations

import pathlib
import sys
from typing import Any

from PIL import Image, ImageDraw

THIS_DIR = pathlib.Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

import compose_stage1_overview as c1  # noqa: E402

ROOT = c1.ROOT
CONCEPT_DIR = c1.CONCEPT_DIR

DEFAULT_C2_TIERS: list[tuple[str, str, float]] = [
    ("+46m", "峰顶巨轮风车塔", 0.10),
    ("+34m", "崖顶小体量圣堂", 0.28),
    ("+24m", "台地主广场与商街", 0.42),
    ("+12m", "崖壁中城 · 长桥入口", 0.57),
    ("0m", "谷底下城 · 河港水车", 0.87),
]


def _build_c2_section_with_gutter(
    raw_section_path: pathlib.Path,
    img_w: int,
    img_h: int,
    gutter_w: int,
    footer_strip_h: int,
    tiers: list[tuple[str, str, float]],
    recorded_texts: list[str],
) -> Image.Image:
    total_w = img_w + gutter_w
    total_h = img_h + footer_strip_h
    panel = Image.new("RGB", (total_w, total_h), (22, 27, 36))
    with Image.open(raw_section_path) as raw:
        im_sec = c1._fit_cover_or_letterbox(raw, img_w, img_h)
    panel.paste(im_sec, (0, 0))

    draw = ImageDraw.Draw(panel)
    # Vertical separator between clean architectural slice and external ruler column
    draw.line([(img_w, 0), (img_w, img_h)], fill=(76, 94, 118), width=2)
    axis_x = img_w + 14
    y_top = int(round(img_h * 0.06))
    y_bot = int(round(img_h * 0.94))
    draw.line([(axis_x, y_top), (axis_x, y_bot)], fill=(238, 200, 118), width=2)

    f_elev = c1._load_font(15, medium=True)
    f_name = c1._load_font(14)
    f_strip = c1._load_font(17, medium=True)

    card_h = 44
    card_x0 = axis_x + 8
    card_x1 = total_w - 8

    for elev_str, tier_name, frac_y in tiers:
        py = max(card_h // 2 + 4, min(img_h - card_h // 2 - 4, int(round(img_h * frac_y))))
        # Crisp tick line touching exact right edge of architectural image (0px overlap onto buildings)
        draw.line([(img_w + 1, py), (card_x0, py)], fill=(255, 224, 150), width=2)
        draw.ellipse([axis_x - 3, py - 3, axis_x + 3, py + 3], fill=(255, 224, 150))

        by0 = py - card_h // 2
        by1 = py + card_h // 2
        draw.rounded_rectangle(
            [card_x0, by0, card_x1, by1],
            radius=6,
            fill=(16, 20, 28),
            outline=(92, 188, 180),
            width=1,
        )
        e_txt = c1._collect_recorded_texts(recorded_texts, elev_str)
        n_txt = c1._collect_recorded_texts(recorded_texts, tier_name)
        draw.text((card_x0 + 8, by0 + 4), e_txt, fill=(255, 224, 150), font=f_elev)
        draw.text((card_x0 + 8, by0 + 23), c1._truncate_text(draw, n_txt, f_name, card_x1 - card_x0 - 16), fill=(244, 236, 216), font=f_name)

    # Bottom connector strip across full width of right hero card
    draw.rectangle([0, img_h, total_w, total_h], fill=(26, 32, 43))
    draw.line([(0, img_h), (total_w, img_h)], fill=(66, 82, 104), width=1)
    conn_txt = c1._collect_recorded_texts(
        recorded_texts,
        "连接：+12m 石拱长桥直入中城 + 崖壁之字石阶/栈道 + 贯通 0~24m 崖壁升降梯 + 裸岩瀑布疏密",
    )
    draw.text((12, img_h + 7), c1._truncate_text(draw, conn_txt, f_strip, total_w - 24), fill=(156, 232, 220), font=f_strip)
    return panel


def _build_c2_aerial_panel(
    raw_aerial_path: pathlib.Path,
    img_w: int,
    img_h: int,
    footer_strip_h: int,
    recorded_texts: list[str],
) -> Image.Image:
    total_h = img_h + footer_strip_h
    panel = Image.new("RGB", (img_w, total_h), (22, 27, 36))
    with Image.open(raw_aerial_path) as raw:
        im_ae = c1._fit_cover_or_letterbox(raw, img_w, img_h)
    panel.paste(im_ae, (0, 0))

    draw = ImageDraw.Draw(panel)
    draw.rectangle([0, img_h, img_w, total_h], fill=(26, 32, 43))
    draw.line([(0, img_h), (img_w, img_h)], fill=(66, 82, 104), width=1)
    f_strip = c1._load_font(17, medium=True)
    note_txt = c1._collect_recorded_texts(
        recorded_texts,
        "四层布局：0m 河港磨坊 → +12m 长桥入崖壁中城（栈道/晾衣绳/裸岩瀑布）→ +24m 广场 → +46m 巨风车",
    )
    draw.text((12, img_h + 7), c1._truncate_text(draw, note_txt, f_strip, img_w - 24), fill=(242, 224, 176), font=f_strip)
    return panel


def compose_c2_board(tiers: list[tuple[str, str, float]] | None = None) -> tuple[pathlib.Path, pathlib.Path]:
    active_tiers = tiers or DEFAULT_C2_TIERS
    required = [
        CONCEPT_DIR / "C2_01_aerial.png",
        CONCEPT_DIR / "C2_02_cliff_walk.png",
        CONCEPT_DIR / "C2_03_square.png",
        CONCEPT_DIR / "C2_04_bridge_entry.png",
        CONCEPT_DIR / "C2_05_section.png",
        CONCEPT_DIR / "C_01_aerial.png",
        CONCEPT_DIR / "C_05_section.png",
    ]
    missing = [str(p.relative_to(ROOT)) for p in required if not p.exists()]
    if missing:
        raise FileNotFoundError(f"Missing C2/C1 images before composing board: {missing}")

    recorded_texts: list[str] = []
    w_pad = 38
    gap_big = 20
    gap_mid = 20
    gap_cmp = 16
    canvas_w = 2440
    inner_w = canvas_w - w_pad * 2  # 2364

    header_h = 152
    cap_h = 38

    hero_img_w = 1070
    hero_img_h = 602  # exact 16:9
    gutter_w = inner_w - gap_big - hero_img_w * 2  # 2364 - 20 - 2140 = 204
    hero_strip_h = 34
    hero_total_h = hero_img_h + hero_strip_h

    sub_w = (inner_w - gap_mid * 2) // 3  # 774
    sub_h = int(round(sub_w * 9 / 16))  # 435

    cmp_bar_h = 42
    cmp_w = (inner_w - gap_cmp * 3) // 4  # 579
    cmp_h = int(round(cmp_w * 9 / 16))  # 326

    footer_h = 46

    canvas_h = (
        header_h
        + 18
        + cap_h + hero_total_h
        + 22
        + cap_h + sub_h
        + 24
        + cmp_bar_h + 10 + cap_h + cmp_h
        + 22
        + footer_h
    )
    canvas = Image.new("RGB", (canvas_w, canvas_h), (19, 22, 29))
    draw = ImageDraw.Draw(canvas)

    f_title = c1._load_font(36, medium=True)
    f_sub = c1._load_font(20)
    f_pill = c1._load_font(18, medium=True)
    f_cap = c1._load_font(19, medium=True)
    f_bar = c1._load_font(22, medium=True)
    f_bar_sub = c1._load_font(18)

    # Header
    draw.rectangle([0, 0, canvas_w, header_h - 4], fill=(28, 34, 46))
    draw.rectangle([0, header_h - 4, canvas_w, header_h], fill=(92, 224, 210))
    t0 = c1._collect_recorded_texts(
        recorded_texts,
        "晨风镇概念定稿方案 C2 · 云桥孤峰四层连续风车山城（峰顶巨轮风车 + 崖壁中城 + 长桥入中段）",
    )
    t1 = c1._collect_recorded_texts(
        recorded_texts,
        "深化架构：0m 谷底下城(水车/河港/市集) → +8~18m 崖壁中城(凿壁/吊脚/阳台/晾衣绳/栈道/升降梯+裸岩瀑布) → +24m 台地主广场 → 峰顶+46m巨风车+小圣堂",
    )
    draw.text((w_pad, 15), t0, fill=(248, 240, 222), font=f_title)
    draw.text((w_pad, 64), c1._truncate_text(draw, t1, f_sub, inner_w), fill=(182, 224, 220), font=f_sub)

    px = w_pad
    for txt, bg, bd, fg in [
        ("仅以实图画面作评审（不含亮度/数值指标）", (28, 66, 60), (88, 212, 192), (176, 248, 232)),
        ("石拱长桥直入 +12m 崖壁中城 · 进城即身处城市中段", (62, 50, 28), (215, 169, 74), (248, 228, 164)),
        ("原方案 B 全套已归档至 美术标杆/备用_白钟港/（本轮不用）", (32, 50, 74), (108, 174, 230), (196, 228, 252)),
    ]:
        px += c1._draw_pill(draw, px, 102, c1._collect_recorded_texts(recorded_texts, txt), f_pill, bg, bd, fg, height=32) + 14

    # Row 1: C2 Aerial (left) + C2 Section with dedicated 204px right ruler gutter (right)
    cur_y = header_h + 18
    im_ae = _build_c2_aerial_panel(CONCEPT_DIR / "C2_01_aerial.png", hero_img_w, hero_img_h, hero_strip_h, recorded_texts)
    im_sec = _build_c2_section_with_gutter(
        CONCEPT_DIR / "C2_05_section.png",
        hero_img_w,
        hero_img_h,
        gutter_w,
        hero_strip_h,
        active_tiers,
        recorded_texts,
    )

    x_left = w_pad
    c_left = c1._collect_recorded_texts(recorded_texts, "1. 鸟瞰总图（C2_01_aerial · 已锁死）· 四层连续城区、疏密裸岩瀑布与峰顶巨风车")
    draw.rectangle([x_left - 1, cur_y - 1, x_left + hero_img_w + 1, cur_y + cap_h + hero_total_h + 1], fill=(78, 92, 114))
    draw.rectangle([x_left, cur_y, x_left + hero_img_w, cur_y + cap_h], fill=(35, 42, 56))
    draw.text((x_left + 12, cur_y + 8), c1._truncate_text(draw, c_left, f_cap, hero_img_w - 24), fill=(246, 236, 210), font=f_cap)
    canvas.paste(im_ae, (x_left, cur_y + cap_h))

    x_right = w_pad + hero_img_w + gap_big
    right_w = hero_img_w + gutter_w
    c_right = c1._collect_recorded_texts(recorded_texts, "2. 垂直剖面结构图（C2_05_section）· 右侧独立标尺栏（0 遮挡建筑主体）")
    draw.rectangle([x_right - 1, cur_y - 1, x_right + right_w + 1, cur_y + cap_h + hero_total_h + 1], fill=(78, 92, 114))
    draw.rectangle([x_right, cur_y, x_right + right_w, cur_y + cap_h], fill=(35, 42, 56))
    draw.text((x_right + 12, cur_y + 8), c1._truncate_text(draw, c_right, f_cap, right_w - 24), fill=(246, 236, 210), font=f_cap)
    canvas.paste(im_sec, (x_right, cur_y + cap_h))

    # Row 2: 3 True Eye-Level Views
    cur_y += cap_h + hero_total_h + 22
    sub_items = [
        (0, CONCEPT_DIR / "C2_02_cliff_walk.png", c1._collect_recorded_texts(recorded_texts, "3. 视平线 1 · 崖壁中城栈道（同框看清下城与峰顶）")),
        (1, CONCEPT_DIR / "C2_03_square.png", c1._collect_recorded_texts(recorded_texts, "4. 视平线 2 · +24m 台地主广场（市集仰望完整巨风车）")),
        (2, CONCEPT_DIR / "C2_04_bridge_entry.png", c1._collect_recorded_texts(recorded_texts, "5. 视平线 3 · +12m 石拱长桥直入崖壁中城门")),
    ]
    for ci, ipath, ctxt in sub_items:
        x0 = w_pad + ci * (sub_w + gap_mid)
        with Image.open(ipath) as raw_s:
            im_s = c1._fit_cover_or_letterbox(raw_s, sub_w, sub_h)
        draw.rectangle([x0 - 1, cur_y - 1, x0 + sub_w + 1, cur_y + cap_h + sub_h + 1], fill=(78, 92, 114))
        draw.rectangle([x0, cur_y, x0 + sub_w, cur_y + cap_h], fill=(35, 42, 56))
        draw.text((x0 + 12, cur_y + 8), c1._truncate_text(draw, ctxt, f_cap, sub_w - 24), fill=(246, 236, 210), font=f_cap)
        canvas.paste(im_s, (x0, cur_y + cap_h))

    # Row 3: C1 -> C2 Evolution Comparison Strip
    cur_y += cap_h + sub_h + 24
    draw.rectangle([w_pad, cur_y, w_pad + inner_w, cur_y + cmp_bar_h], fill=(30, 36, 48), outline=(74, 90, 112), width=1)
    draw.rectangle([w_pad, cur_y, w_pad + 6, cur_y + cmp_bar_h], fill=(215, 169, 74))
    bt = c1._collect_recorded_texts(recorded_texts, "6. C1 → C2 架构进化对照")
    bs = c1._collect_recorded_texts(recorded_texts, "对比原版中段光秃岩壁与大教堂压阵，验证 C2 四层连续饱满、裸岩瀑布疏密、长桥入中城与峰顶风车主导")
    draw.text((w_pad + 18, cur_y + 9), bt, fill=(248, 236, 204), font=f_bar)
    tw = int(round(draw.textlength(bt, font=f_bar)))
    draw.text((w_pad + 36 + tw, cur_y + 12), bs, fill=(166, 208, 216), font=f_bar_sub)

    cur_y += cmp_bar_h + 10
    cmp_items = [
        (0, CONCEPT_DIR / "C_01_aerial.png", "对照 · C1 原版鸟瞰（建筑聚顶，中段光秃）", (178, 190, 208)),
        (1, CONCEPT_DIR / "C2_01_aerial.png", "定稿 · C2 鸟瞰（四层连续 + 疏密瀑布 + 风车）", (156, 236, 220)),
        (2, CONCEPT_DIR / "C_05_section.png", "对照 · C1 原版剖面（长桥入上层，双塔圣堂）", (178, 190, 208)),
        (3, CONCEPT_DIR / "C2_05_section.png", "定稿 · C2 剖面（长桥入+12m中城，0m~+46m）", (156, 236, 220)),
    ]
    f_cmp_cap = c1._load_font(17, medium=True)
    for ci, ipath, ctxt, fgcol in cmp_items:
        x0 = w_pad + ci * (cmp_w + gap_cmp)
        with Image.open(ipath) as raw_c:
            panel = c1._fit_cover_or_letterbox(raw_c, cmp_w, cmp_h)
        ctxt_rec = c1._collect_recorded_texts(recorded_texts, ctxt)
        draw.rectangle([x0 - 1, cur_y - 1, x0 + cmp_w + 1, cur_y + cap_h + cmp_h + 1], fill=(70, 82, 102))
        draw.rectangle([x0, cur_y, x0 + cmp_w, cur_y + cap_h], fill=(32, 38, 50))
        draw.text((x0 + 10, cur_y + 9), c1._truncate_text(draw, ctxt_rec, f_cmp_cap, cmp_w - 20), fill=fgcol, font=f_cmp_cap)
        canvas.paste(panel, (x0, cur_y + cap_h))

    # Footer
    fy = canvas_h - footer_h
    draw.rectangle([0, fy, canvas_w, canvas_h], fill=(24, 28, 36))
    ft = c1._collect_recorded_texts(
        recorded_texts,
        "交付文件：城镇概念C2定稿展板.png & deliverables/round20_stage1_concepts/board_version_C2.png  |  字体：LXGWWenKaiGB (SIL OFL-1.1)  |  待 PengCheng 确认后进阶段 2",
    )
    draw.text((w_pad, fy + 11), ft, fill=(156, 174, 192), font=c1._load_font(18))

    c1.verify_font_glyphs(recorded_texts)
    print(f"[GLYPH-AUDIT] Verified 100% glyph coverage across {len(set(''.join(recorded_texts)))} unique chars in LXGWWenKaiGB.")

    out_board = CONCEPT_DIR / "board_version_C2.png"
    out_root = ROOT / "城镇概念C2定稿展板.png"
    canvas.save(out_board, format="PNG")
    canvas.save(out_root, format="PNG")
    print(f"[C2-BOARD] Saved {out_root} & {out_board} ({canvas.width}x{canvas.height})")
    return out_root, out_board


def main() -> int:
    compose_c2_board()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
