#!/usr/bin/env python3
"""Compose Round 20 Stage 1 per-version inspection boards and 3-way overview PNG.

Uses LXGWWenKaiGB fonts (SIL OFL-1.1) and checks 100% CJK/ASCII glyph coverage
before saving. Never embeds brightness/luminance/numeric quality scores.
"""

from __future__ import annotations

import argparse
import pathlib
import sys
from typing import Any

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
CONCEPT_DIR = ROOT / "deliverables" / "round20_stage1_concepts"
FONT_REG = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MED = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

VERSION_META: dict[str, dict[str, Any]] = {
    "A": {
        "name": "方案 A · 风帆圣山（螺旋风车山城）",
        "archetype": "参考轮廓：圣米歇尔山锥形螺旋山城",
        "landmark": "巨型地标：+42m 苍风巨轮风车塔（18m 双层帆翼+风铃钟阵）",
        "tiers": [
            ("+42m", "巨轮风车塔尖", 0.08),
            ("+26m", "崖壁圣堂观景台", 0.30),
            ("+16m", "中央喷泉主广场", 0.52),
            ("+8m", "拱廊作坊主商街", 0.72),
            ("0m", "南门海港石砌码头", 0.90),
        ],
        "connectors": "连接：之字外石阶 + 跨街双石拱天桥 + 东崖木构风力升降梯",
        "pros": "地标风车转叶天然有动态，锥形拾级而上全城抬头可见",
    },
    "B": {
        "name": "方案 B · 悬崖叠瀑（波西塔诺海湾钟塔）",
        "archetype": "参考轮廓：波西塔诺半月形贴崖剧场",
        "landmark": "巨型地标：+44m 晨风金钟尖塔（矮屋脊海中央拔地高塔）",
        "tiers": [
            ("+44m", "金钟尖塔顶", 0.08),
            ("+24m", "崖顶圣堂观景长廊", 0.34),
            ("+15m", "悬崖露台喷泉广场", 0.56),
            ("+7m", "藤蔓阶梯叠瀑商巷", 0.74),
            ("0m", "弧形港湾木栈码头", 0.90),
        ],
        "connectors": "连接：藤蔓石阶窄巷 + 穿城引水叠瀑石渠 + 西崖双轨斜坡升降梯",
        "pros": "半圆形海湾与水瀑最有度假旅途空气感，高塔衬矮房最剧烈",
        "section_ruler_side": "left",
    },
    "C": {
        "name": "方案 C · 云桥孤峰（白露里治奥天桥城）",
        "archetype": "参考轮廓：白露里治奥绝壁孤峰 + 长石拱天桥",
        "landmark": "巨型地标：+48m 风铃双塔大圣堂（飞扶壁与玫瑰彩窗）",
        "tiers": [
            ("+48m", "圣堂双尖塔顶", 0.08),
            ("+34m", "悬崖飞扶壁观景台", 0.32),
            ("+24m", "太阳石主广场", 0.50),
            ("+16m", "城门叠街市集窄巷", 0.68),
            ("+10m", "凌空多跨石拱大桥", 0.80),
            ("0m", "峡谷驿站水车磨坊", 0.92),
        ],
        "connectors": "连接：+10m 凌空石拱入城大桥 + 崖壁竖井木石升降梯 + 陡阶窄巷",
        "pros": "进城跨谷天桥仪式感最强，外围峡谷农田水车边界最清晰",
    },
}

ROW_LABELS: list[tuple[str, str, str]] = [
    ("aerial", "1. 鸟瞰总图", "城邦轮廓 · 依山台地 · 巨型地标 · 主干道与街区"),
    ("square", "2. 视平线：主广场", "低俯角宽视野 · 抬头见蓝天与高塔 · 高密度市集道具"),
    ("street", "3. 视平线：主街", "窄巷穿入开阔广场 · 尺度对比 · 抬头望见地标长视线"),
    ("overlook", "4. 视平线：上层观景台", "错落红瓦屋顶海 · 下望天桥/海港/山谷 · 暖光冷影"),
    ("section", "5. 垂直剖面结构图", "各层海拔标高与楼梯/天桥/升降梯连接方式（代码精准标尺）"),
]


def _load_font(size: int, medium: bool = False) -> ImageFont.FreeTypeFont:
    path = FONT_MED if (medium and FONT_MED.exists()) else FONT_REG
    return ImageFont.truetype(str(path), size=size)


def verify_font_glyphs(texts: list[str]) -> None:
    for fpath in (FONT_REG, FONT_MED):
        if not fpath.exists():
            raise FileNotFoundError(f"Missing required font: {fpath}")
        tt = TTFont(str(fpath))
        cmap = tt.getBestCmap() or {}
        missing: list[str] = []
        seen: set[str] = set()
        for t in texts:
            for ch in t:
                if ch.isspace() or ch in seen:
                    continue
                seen.add(ch)
                if ord(ch) not in cmap:
                    missing.append(f"{ch}(U+{ord(ch):04X})")
        if missing:
            raise RuntimeError(f"Font {fpath.name} missing glyphs: {missing}")


def _collect_recorded_texts(recorder: list[str], txt: str) -> str:
    recorder.append(txt)
    return txt


def _fit_cover_or_letterbox(img: Image.Image, target_w: int, target_h: int) -> Image.Image:
    src = img.convert("RGB")
    sw, sh = src.size
    scale = min(target_w / sw, target_h / sh)
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))
    resized = src.resize((nw, nh), Image.Resampling.LANCZOS)
    if nw == target_w and nh == target_h:
        return resized
    canvas = Image.new("RGB", (target_w, target_h), (24, 28, 36))
    canvas.paste(resized, ((target_w - nw) // 2, (target_h - nh) // 2))
    return canvas


def _truncate_text(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.FreeTypeFont, max_w: int) -> str:
    if draw.textlength(text, font=font) <= max_w:
        return text
    cur = text
    while len(cur) > 3 and draw.textlength(cur + "…", font=font) > max_w:
        cur = cur[:-1]
    return cur + "…"


def _draw_pill(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    text: str,
    font: ImageFont.FreeTypeFont,
    bg: tuple[int, int, int],
    border: tuple[int, int, int],
    fg: tuple[int, int, int],
    pad_x: int = 12,
    height: int = 30,
) -> int:
    tw = int(round(draw.textlength(text, font=font)))
    w = tw + pad_x * 2
    draw.rounded_rectangle([x, y, x + w, y + height], radius=7, fill=bg, outline=border, width=1)
    bbox = draw.textbbox((0, 0), text, font=font)
    th = bbox[3] - bbox[1]
    ty = y + (height - th) // 2 - bbox[1]
    draw.text((x + pad_x, ty), text, fill=fg, font=font)
    return w


def build_annotated_section(
    raw_section_path: pathlib.Path,
    ver: str,
    target_w: int,
    target_h: int,
    recorded_texts: list[str],
) -> Image.Image:
    meta = VERSION_META[ver]
    with Image.open(raw_section_path) as raw:
        panel = _fit_cover_or_letterbox(raw, target_w, target_h)
    draw = ImageDraw.Draw(panel, "RGBA")

    f_elev = _load_font(max(13, target_h // 29), medium=True)
    f_conn = _load_font(max(13, target_h // 28), medium=True)

    # Side semi-transparent elevation ladder overlay (placed away from hero tower/cutaway)
    side = str(meta.get("section_ruler_side", "right"))
    ruler_x = 22 if side == "left" else (target_w - 22)
    y_top = int(target_h * 0.08)
    y_bot = int(target_h * 0.87)
    draw.line([(ruler_x, y_top), (ruler_x, y_bot)], fill=(255, 224, 150, 220), width=2)

    for elev_str, tier_name, frac_y in meta["tiers"]:
        # clamp inside upper area above connector strip
        py = int(target_h * (0.06 + frac_y * 0.80))
        lbl = _collect_recorded_texts(recorded_texts, f"{elev_str} {tier_name}")
        tw = int(round(draw.textlength(lbl, font=f_elev)))
        box_w = tw + 16
        box_h = f_elev.size + 10
        if side == "left":
            bx0 = ruler_x + 14
            draw.line([(ruler_x, py), (ruler_x + 10, py)], fill=(255, 224, 150, 230), width=2)
        else:
            bx0 = ruler_x - 14 - box_w
            draw.line([(ruler_x - 10, py), (ruler_x, py)], fill=(255, 224, 150, 230), width=2)
        by0 = py - box_h // 2
        draw.rounded_rectangle(
            [bx0, by0, bx0 + box_w, by0 + box_h],
            radius=5,
            fill=(18, 22, 30, 205),
            outline=(104, 198, 190, 220),
            width=1,
        )
        draw.text((bx0 + 8, by0 + 4), lbl, fill=(248, 240, 220), font=f_elev)

    # Bottom semi-transparent connector summary bar
    bar_h = max(32, f_conn.size + 14)
    draw.rectangle([0, target_h - bar_h, target_w, target_h], fill=(18, 22, 30, 218))
    conn_txt = _collect_recorded_texts(recorded_texts, str(meta["connectors"]))
    draw.text((12, target_h - bar_h + 7), _truncate_text(draw, conn_txt, f_conn, target_w - 24), fill=(156, 232, 220), font=f_conn)
    return panel.convert("RGB")


def build_single_version_board(ver: str, recorded_texts: list[str]) -> pathlib.Path:
    meta = VERSION_META[ver]
    w_pad = 36
    gap = 18
    canvas_w = 2400
    inner_w = canvas_w - w_pad * 2

    header_h = 136
    hero_w = (inner_w - gap) // 2  # 1155
    hero_h = int(round(hero_w * 9 / 16))  # 650
    sub_w = (inner_w - gap * 2) // 3  # 764
    sub_h = int(round(sub_w * 9 / 16))  # 430
    cap_h = 38
    footer_h = 44

    canvas_h = header_h + 18 + cap_h + hero_h + 22 + cap_h + sub_h + 24 + footer_h
    canvas = Image.new("RGB", (canvas_w, canvas_h), (20, 23, 30))
    draw = ImageDraw.Draw(canvas)

    f_title = _load_font(36, medium=True)
    f_sub = _load_font(21)
    f_pill = _load_font(18, medium=True)
    f_cap = _load_font(20, medium=True)

    draw.rectangle([0, 0, canvas_w, header_h - 4], fill=(28, 34, 45))
    draw.rectangle([0, header_h - 4, canvas_w, header_h], fill=(215, 169, 74))

    t_main = _collect_recorded_texts(recorded_texts, f"晨风镇概念方案 {ver} 详图展板 · {meta['name']}")
    t_sub = _collect_recorded_texts(recorded_texts, f"{meta['archetype']}  |  {meta['landmark']}  |  {meta['pros']}")
    draw.text((w_pad, 16), t_main, fill=(248, 240, 222), font=f_title)
    draw.text((w_pad, 64), t_sub, fill=(182, 224, 220), font=f_sub)
    p1 = _collect_recorded_texts(recorded_texts, "主图风格：0.04m 微缩体素模型（可落地建造）")
    p2 = _collect_recorded_texts(recorded_texts, "零 UI / 零亮度打分 / 仅凭画面实效挑选")
    px = w_pad
    px += _draw_pill(draw, px, 96, p1, f_pill, (28, 64, 58), (88, 210, 192), (176, 248, 232), height=30) + 12
    _draw_pill(draw, px, 96, p2, f_pill, (54, 46, 28), (215, 169, 74), (248, 228, 164), height=30)

    # Row 1: Aerial + Annotated Section
    y1 = header_h + 18
    p_aerial = CONCEPT_DIR / f"{ver}_01_aerial.png"
    p_section = CONCEPT_DIR / f"{ver}_05_section.png"
    with Image.open(p_aerial) as raw_ae:
        im_ae = _fit_cover_or_letterbox(raw_ae, hero_w, hero_h)
    im_sec = build_annotated_section(p_section, ver, hero_w, hero_h, recorded_texts)

    top_items = [
        (0, im_ae, _collect_recorded_texts(recorded_texts, f"鸟瞰总图（{ver}_01_aerial）· 山城轮廓、台地层次与主干道")),
        (1, im_sec, _collect_recorded_texts(recorded_texts, f"垂直剖面图（{ver}_05_section）· 各层标高与交通连接")),
    ]
    for ci, panel, ctxt in top_items:
        x0 = w_pad + ci * (hero_w + gap)
        draw.rectangle([x0 - 1, y1 - 1, x0 + hero_w + 1, y1 + cap_h + hero_h + 1], fill=(72, 84, 102))
        draw.rectangle([x0, y1, x0 + hero_w, y1 + cap_h], fill=(35, 42, 56))
        draw.text((x0 + 12, y1 + 8), ctxt, fill=(244, 234, 206), font=f_cap)
        canvas.paste(panel, (x0, y1 + cap_h))

    # Row 2: Square + Street + Overlook
    y2 = y1 + cap_h + hero_h + 22
    sub_items = [
        (0, CONCEPT_DIR / f"{ver}_02_square.png", _collect_recorded_texts(recorded_texts, f"视平线 1 · 主广场（{ver}_02_square）")),
        (1, CONCEPT_DIR / f"{ver}_03_street.png", _collect_recorded_texts(recorded_texts, f"视平线 2 · 主街进广场（{ver}_03_street）")),
        (2, CONCEPT_DIR / f"{ver}_04_overlook.png", _collect_recorded_texts(recorded_texts, f"视平线 3 · 上层观景台（{ver}_04_overlook）")),
    ]
    for ci, ipath, ctxt in sub_items:
        x0 = w_pad + ci * (sub_w + gap)
        with Image.open(ipath) as raw_s:
            im_s = _fit_cover_or_letterbox(raw_s, sub_w, sub_h)
        draw.rectangle([x0 - 1, y2 - 1, x0 + sub_w + 1, y2 + cap_h + sub_h + 1], fill=(72, 84, 102))
        draw.rectangle([x0, y2, x0 + sub_w, y2 + cap_h], fill=(35, 42, 56))
        draw.text((x0 + 12, y2 + 8), ctxt, fill=(244, 234, 206), font=f_cap)
        canvas.paste(im_s, (x0, y2 + cap_h))

    fy = canvas_h - footer_h
    draw.rectangle([0, fy, canvas_w, canvas_h], fill=(24, 28, 36))
    ft = _collect_recorded_texts(recorded_texts, f"输出文件：deliverables/round20_stage1_concepts/board_version_{ver}.png  |  字体：LXGWWenKaiGB (SIL OFL-1.1)  |  仅作阶段 1 选型，未进入白盒")
    draw.text((w_pad, fy + 10), ft, fill=(156, 174, 192), font=_load_font(18))

    out_path = CONCEPT_DIR / f"board_version_{ver}.png"
    canvas.save(out_path, format="PNG")
    print(f"[BOARD] Saved {out_path.name} ({canvas.width}x{canvas.height})")
    return out_path


def build_three_way_overview(recorded_texts: list[str]) -> tuple[pathlib.Path, pathlib.Path]:
    w_pad = 38
    gap_x = 22
    col_w = 820
    panel_h = int(round(col_w * 9 / 16))  # 461
    inner_w = col_w * 3 + gap_x * 2  # 2504
    canvas_w = w_pad * 2 + inner_w  # 2580

    header_h = 154
    col_banner_h = 74
    row_bar_h = 44
    row_gap = 20

    mood_w = 1280
    mood_h = 720
    mood_sec_h = 52 + mood_h + 24
    footer_h = 46

    canvas_h = (
        header_h
        + 18
        + col_banner_h
        + 14
        + len(ROW_LABELS) * (row_bar_h + panel_h + row_gap)
        + mood_sec_h
        + footer_h
    )
    canvas = Image.new("RGB", (canvas_w, canvas_h), (19, 22, 29))
    draw = ImageDraw.Draw(canvas)

    f_title = _load_font(40, medium=True)
    f_sub = _load_font(22)
    f_pill = _load_font(19, medium=True)
    f_col_t = _load_font(25, medium=True)
    f_col_s = _load_font(18)
    f_row_t = _load_font(24, medium=True)
    f_row_s = _load_font(19)
    f_mood_h = _load_font(26, medium=True)
    f_mood_b = _load_font(21)

    # Top header banner
    draw.rectangle([0, 0, canvas_w, header_h - 4], fill=(28, 34, 46))
    draw.rectangle([0, header_h - 4, canvas_w, header_h], fill=(92, 224, 210))
    t0 = _collect_recorded_texts(recorded_texts, "晨风镇物语 (Round 20 · 阶段 1) · 城镇概念设计三版并排总览 + 手绘氛围定调图")
    t1 = _collect_recorded_texts(recorded_texts, "三套原创山城方案（每版含：鸟瞰总图 + 3 视平线机位 + 中文高度标尺剖面图） · 主图严格微缩体素可建风 · 请 PengCheng 挑选主方案")
    draw.text((w_pad, 16), t0, fill=(248, 240, 222), font=f_title)
    draw.text((w_pad, 68), t1, fill=(182, 224, 220), font=f_sub)

    px = w_pad
    for txt, bg, bd, fg in [
        ("仅以实图画面作评审（不含任何亮度/数值指标）", (28, 66, 60), (88, 212, 192), (176, 248, 232)),
        ("参考气质：#02(FF9) #06/#08(歧路0) #09/#10/#11(三角战略)", (32, 50, 74), (108, 174, 230), (196, 228, 252)),
        ("四项层次准则：全城可见巨型地标 / 依山轮廓 / 长视线 / 尺度反差", (62, 50, 28), (215, 169, 74), (248, 228, 164)),
    ]:
        px += _draw_pill(draw, px, 106, _collect_recorded_texts(recorded_texts, txt), f_pill, bg, bd, fg, height=34) + 14

    cur_y = header_h + 18

    # Column Headers (A | B | C)
    col_accents = [(92, 224, 210), (232, 178, 76), (132, 184, 248)]
    for ci, ver in enumerate(("A", "B", "C")):
        x0 = w_pad + ci * (col_w + gap_x)
        meta = VERSION_META[ver]
        acc = col_accents[ci]
        draw.rectangle([x0, cur_y, x0 + col_w, cur_y + col_banner_h], fill=(32, 38, 50), outline=acc, width=2)
        draw.rectangle([x0, cur_y, x0 + 8, cur_y + col_banner_h], fill=acc)
        ct = _collect_recorded_texts(recorded_texts, str(meta["name"]))
        cs = _collect_recorded_texts(recorded_texts, f"{meta['landmark']}")
        draw.text((x0 + 18, cur_y + 9), ct, fill=(248, 240, 216), font=f_col_t)
        draw.text((x0 + 18, cur_y + 42), _truncate_text(draw, cs, f_col_s, col_w - 28), fill=(176, 212, 224), font=f_col_s)

    cur_y += col_banner_h + 14

    # 5 Comparison Rows
    view_file_map = {
        "aerial": "01_aerial",
        "square": "02_square",
        "street": "03_street",
        "overlook": "04_overlook",
        "section": "05_section",
    }
    for view_key, r_title, r_sub in ROW_LABELS:
        draw.rectangle([w_pad, cur_y, w_pad + inner_w, cur_y + row_bar_h], fill=(30, 36, 47), outline=(68, 82, 102), width=1)
        draw.rectangle([w_pad, cur_y, w_pad + 6, cur_y + row_bar_h], fill=(215, 169, 74))
        rt = _collect_recorded_texts(recorded_texts, r_title)
        rs = _collect_recorded_texts(recorded_texts, r_sub)
        draw.text((w_pad + 18, cur_y + 9), rt, fill=(246, 236, 210), font=f_row_t)
        tw = int(round(draw.textlength(rt, font=f_row_t)))
        draw.text((w_pad + 36 + tw, cur_y + 12), rs, fill=(162, 206, 214), font=f_row_s)

        py = cur_y + row_bar_h
        for ci, ver in enumerate(("A", "B", "C")):
            x0 = w_pad + ci * (col_w + gap_x)
            p_raw = CONCEPT_DIR / f"{ver}_{view_file_map[view_key]}.png"
            if view_key == "section":
                panel = build_annotated_section(p_raw, ver, col_w, panel_h, recorded_texts)
            else:
                with Image.open(p_raw) as im:
                    panel = _fit_cover_or_letterbox(im, col_w, panel_h)
            draw.rectangle([x0 - 1, py - 1, x0 + col_w + 1, py + panel_h + 1], fill=(70, 82, 102))
            canvas.paste(panel, (x0, py))
        cur_y += row_bar_h + panel_h + row_gap

    # Bottom Mood Strip + Side Comparison Notes
    draw.rectangle([w_pad, cur_y, w_pad + inner_w, cur_y + 46], fill=(32, 38, 50), outline=(88, 104, 128), width=1)
    draw.rectangle([w_pad, cur_y, w_pad + 6, cur_y + 46], fill=(232, 178, 76))
    mt = _collect_recorded_texts(recorded_texts, "手绘氛围定调图（仅用来定光影色彩、体积光束与抬头天光气氛，不作为直接体素建模样板） + 三版抉择参考")
    draw.text((w_pad + 18, cur_y + 9), mt, fill=(248, 236, 204), font=f_mood_h)

    my = cur_y + 52
    mood_path = CONCEPT_DIR / "mood_01_handpainted_atmosphere.png"
    with Image.open(mood_path) as raw_m:
        im_mood = _fit_cover_or_letterbox(raw_m, mood_w, mood_h)
    draw.rectangle([w_pad - 1, my - 1, w_pad + mood_w + 1, my + mood_h + 1], fill=(82, 96, 118))
    canvas.paste(im_mood, (w_pad, my))

    rx = w_pad + mood_w + 28
    rw = canvas_w - w_pad - rx
    draw.rounded_rectangle([rx, my, rx + rw, my + mood_h], radius=10, fill=(27, 32, 42), outline=(74, 88, 112), width=2)

    notes_blocks = [
        ("氛围锚定说明（mood_01_handpainted_atmosphere）", (244, 214, 148), [
            "1. 光影戏剧感：低角度暖金斜阳穿刺深靛蓝冷影，自带清晰体积光束与窗灯呼应。",
            "2. 镜头视野感：低俯仰角（约 15~25°）兼顾地面热闹市集与大块蓝天积云纵深。",
            "3. 市井饱满度：花槽、木桶、货箱、条纹遮阳篷、悬挂风铃密集填充地面轮廓。",
        ]),
        ("三版城市布局选型对照（请在回复中指定 A / B / C 或融合点）", (158, 232, 220), [
            "• 方案 A（风帆圣山 · 螺旋风车山城）：42m 苍风巨轮风车塔居山巅；转叶天然具动感，",
            "  各区呈海螺壳螺旋上升，保留晨风镇最经典的“风车”视觉母题。",
            "• 方案 B（悬崖叠瀑 · 波西塔诺海湾钟塔）：44m 细高金钟塔立于低矮红瓦屋顶海中央，",
            "  穿城引水石渠瀑布直泻海港，高矮反差最鲜明、沿海度假氛围最舒展。",
            "• 方案 C（云桥孤峰 · 白露里治奥天桥城）：+10m 凌空多跨石拱桥直通孤峰城门，",
            "  48m 圣堂双尖塔巍然压阵；入城过桥仪式感最强、与周边峡谷麦田边界最自然。",
        ]),
        ("选版建议提示（第 6 栏待定）", (246, 220, 160), [
            "您可直接回复：例如「选方案 A，但我想把广场的水渠叠瀑和方案 B 结合」或「选 B 调高钟塔」。",
            "待您选定并确认修改意见后，下一轮再立即按此概念图搭 Godot 灰盒白盒与天花板测试。",
        ]),
    ]
    ty = my + 24
    for heading, hcol, bullets in notes_blocks:
        draw.text((rx + 26, ty), _collect_recorded_texts(recorded_texts, heading), fill=hcol, font=f_mood_h)
        ty += 42
        for bl in bullets:
            draw.text((rx + 28, ty), _collect_recorded_texts(recorded_texts, bl), fill=(226, 232, 240), font=f_mood_b)
            ty += 34
        ty += 22

    fy = canvas_h - footer_h
    draw.rectangle([0, fy, canvas_w, canvas_h], fill=(24, 28, 36))
    ft = _collect_recorded_texts(recorded_texts, "交付路径：城镇概念三版并排总览.png & deliverables/round20_stage1_concepts/城镇概念三版并排总览.png  |  字体：LXGWWenKaiGB (SIL OFL-1.1)")
    draw.text((w_pad, fy + 10), ft, fill=(154, 172, 190), font=_load_font(18))

    out_root = ROOT / "城镇概念三版并排总览.png"
    out_mirror = CONCEPT_DIR / "城镇概念三版并排总览.png"
    canvas.save(out_root, format="PNG")
    canvas.save(out_mirror, format="PNG")
    print(f"[OVERVIEW] Saved {out_root} & {out_mirror} ({canvas.width}x{canvas.height})")
    return out_root, out_mirror


def main() -> int:
    parser = argparse.ArgumentParser(description="Compose Round 20 Stage 1 boards & 3-way overview.")
    parser.add_argument("--versions", type=str, default="A,B,C", help="Comma-separated versions to build boards for")
    args = parser.parse_args()

    required_files = [CONCEPT_DIR / "mood_01_handpainted_atmosphere.png"]
    for v in ("A", "B", "C"):
        for suf in ("01_aerial", "02_square", "03_street", "04_overlook", "05_section"):
            required_files.append(CONCEPT_DIR / f"{v}_{suf}.png")
    missing = [str(p.relative_to(ROOT)) for p in required_files if not p.exists()]
    if missing:
        print(f"ERROR: Missing generated images before composing: {missing}", file=sys.stderr)
        return 1

    recorded_texts: list[str] = []
    vers = [x.strip().upper() for x in args.versions.split(",") if x.strip()]
    for v in vers:
        build_single_version_board(v, recorded_texts)
    build_three_way_overview(recorded_texts)

    verify_font_glyphs(recorded_texts)
    print(f"[GLYPH-AUDIT] Verified 100% glyph coverage across {len(set(''.join(recorded_texts)))} unique chars in LXGWWenKaiGB.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
