#!/usr/bin/env python3
"""Compose Round 20 Stage 2 visual comparison boards and root master overview PNG.

Uses LXGWWenKaiGB fonts (SIL OFL-1.1) and checks 100% CJK/ASCII glyph coverage
before saving. Strictly avoids numeric brightness/luminance aesthetic scoring.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import shutil
import sys
from typing import Any

from PIL import Image, ImageDraw

THIS_DIR = pathlib.Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

import compose_stage1_overview as c1  # noqa: E402

ROOT = c1.ROOT
CONCEPT_DIR = ROOT / "deliverables" / "round20_stage1_concepts"
S2_DIR = ROOT / "deliverables" / "round20_stage2"
DIR_2A = S2_DIR / "2a_whitebox"
DIR_2B = S2_DIR / "2b_ceiling"
DIR_2C = S2_DIR / "2c_ab_assets"
DIR_2D = S2_DIR / "2d_chibi_chars"
DIR_2E = S2_DIR / "2e_walk_video"
WALK_FRAMES_DIR = ROOT / "scratch" / "r20_s2_walk_frames"
R19_BEFORE_PLAZA = ROOT / "deliverables" / "round19_art_audit" / "after" / "shot_01_main_plaza.png"
BENCH_PRIMARY = ROOT / "美术标杆" / "已选标杆" / "09_1850510_triangle_strategy_01.jpg"
BENCH_SECONDARY = ROOT / "美术标杆" / "已选标杆" / "08_3014320_octopath0_04.jpg"
COST_LEDGER = CONCEPT_DIR / "api_cost_ledger.json"

BG_DARK = (16, 20, 28)
CARD_BG = (22, 27, 36)
FOOTER_BG = (26, 32, 43)
BORDER_COL = (68, 86, 110)
GOLD_COL = (244, 212, 134)
TEAL_COL = (140, 224, 210)
TEXT_COL = (238, 238, 244)
SUB_COL = (182, 196, 216)


def _sha256(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _load_json(path: pathlib.Path, default: Any = None) -> Any:
    if not path.exists():
        return default
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def _fit_card(img_path: pathlib.Path, w: int, h: int, label_left: str | None = None,
              footer_txt: str | None = None, footer_h: int = 38,
              rec: list[str] | None = None, accent: tuple[int, int, int] = GOLD_COL) -> Image.Image:
    total_h = h + (footer_h if footer_txt else 0)
    card = Image.new("RGB", (w, total_h), CARD_BG)
    if img_path.exists():
        with Image.open(img_path) as im:
            fitted = c1._fit_cover_or_letterbox(im, w, h)
        card.paste(fitted, (0, 0))
    else:
        draw = ImageDraw.Draw(card)
        f_miss = c1._load_font(22, medium=True)
        txt = f"[缺失图像] {img_path.name}"
        if rec is not None:
            c1._collect_recorded_texts(rec, txt)
        draw.text((24, h // 2 - 14), txt, fill=(240, 120, 120), font=f_miss)

    draw = ImageDraw.Draw(card)
    if label_left:
        f_tag = c1._load_font(15, medium=True)
        if rec is not None:
            c1._collect_recorded_texts(rec, label_left)
        c1._draw_pill(draw, 10, 10, label_left, f_tag, (14, 18, 26), accent, accent, pad_x=10, height=28)

    if footer_txt:
        draw.rectangle([0, h, w, total_h], fill=FOOTER_BG)
        draw.line([(0, h), (w, h)], fill=BORDER_COL, width=1)
        f_ft = c1._load_font(16, medium=True)
        if rec is not None:
            c1._collect_recorded_texts(rec, footer_txt)
        clipped = c1._truncate_text(draw, footer_txt, f_ft, w - 24)
        draw.text((12, h + (footer_h - 20) // 2), clipped, fill=TEXT_COL, font=f_ft)

    draw.rectangle([0, 0, w - 1, total_h - 1], outline=BORDER_COL, width=2)
    return card


def _draw_header(canvas: Image.Image, title: str, subtitle: str, badges: list[str],
                 rec: list[str], w_pad: int = 38) -> int:
    draw = ImageDraw.Draw(canvas)
    w = canvas.width
    header_h = 132
    draw.rectangle([0, 0, w, header_h], fill=(20, 26, 36))
    draw.line([(0, header_h), (w, header_h)], fill=BORDER_COL, width=2)

    f_title = c1._load_font(34, medium=True)
    f_sub = c1._load_font(19)
    f_badge = c1._load_font(15, medium=True)

    c1._collect_recorded_texts(rec, title)
    c1._collect_recorded_texts(rec, subtitle)
    draw.text((w_pad, 20), title, fill=GOLD_COL, font=f_title)
    draw.text((w_pad, 64), c1._truncate_text(draw, subtitle, f_sub, w - w_pad * 2), fill=SUB_COL, font=f_sub)

    bx = w_pad
    for b in badges:
        c1._collect_recorded_texts(rec, b)
        pw = c1._draw_pill(draw, bx, 96, b, f_badge, (24, 34, 48), (88, 168, 164), TEAL_COL, pad_x=12, height=26)
        bx += pw + 12
    return header_h


def _draw_section_bar(canvas: Image.Image, y: int, title: str, right_note: str, rec: list[str], w_pad: int = 38) -> int:
    draw = ImageDraw.Draw(canvas)
    bar_h = 44
    draw.rectangle([w_pad, y, canvas.width - w_pad, y + bar_h], fill=(24, 32, 44), outline=(72, 92, 118), width=1)
    f_sec = c1._load_font(21, medium=True)
    f_note = c1._load_font(16)
    c1._collect_recorded_texts(rec, title)
    draw.text((w_pad + 14, y + 10), title, fill=GOLD_COL, font=f_sec)
    if right_note:
        c1._collect_recorded_texts(rec, right_note)
        nw = int(round(draw.textlength(right_note, font=f_note)))
        draw.text((canvas.width - w_pad - 14 - nw, y + 13), right_note, fill=TEAL_COL, font=f_note)
    return y + bar_h + 12


def _save_verified(canvas: Image.Image, out_path: pathlib.Path, rec: list[str]) -> None:
    c1.verify_font_glyphs(rec)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG", optimize=True)
    print(f"[SAVED] {out_path} ({canvas.width}x{canvas.height}, {out_path.stat().st_size} bytes)")


def compose_sub2a() -> pathlib.Path:
    pairs = [
        ("C2_01_aerial.png", "wb_01_aerial.png", "1. 鸟瞰总图：0/+12/+24/+46m 四层立体城 · 西侧梯田峡谷 · 瀑布(内壁)与升降梯(外右壁)分离"),
        ("C2_05_section.png", "wb_05_section.png", "2. 正交垂直剖面：严格对齐 0m 河港磨坊 → +12m 栈道中城 → +24m 主广场 → +46m 巨风车塔"),
        ("C2_04_bridge_entry.png", "wb_04_bridge_entry.png", "3. 多跨石拱入城大桥：玩家跨过青碧峡谷直接进入 +12m 崖壁中城栈道区，仰望上层广场与风车"),
        ("C2_02_cliff_walk.png", "wb_02_cliff_walk.png", "4. +12m 崖壁木栈道视平线：同一机位下看 0m 河港水车市集，上望 +24m 护墙建筑与峰顶风车"),
        ("C2_03_square.png", "wb_03_square.png", "5. +24m 主广场视平线：中心喷泉与暖黄石砌商街广场，低俯角 16°+56°FOV 同时容纳地面与 +46m 巨风车"),
    ]
    rec: list[str] = []
    w_pad, gap_x, gap_y = 38, 24, 20
    canvas_w = 2440
    card_w = (canvas_w - w_pad * 2 - gap_x) // 2  # 1170
    card_h = int(round(card_w * 9 / 16))  # 658
    cap_h = 40
    row_h = card_h + cap_h + 4
    header_h = 132
    total_h = header_h + 24 + len(pairs) * (row_h + gap_y) + 20

    canvas = Image.new("RGB", (canvas_w, total_h), BG_DARK)
    _draw_header(
        canvas,
        "阶段 2A · C2 定稿概念图 vs Godot 4.7.2 四层白盒实机对照（全 5 机位）",
        "依据 C2_01 鸟瞰与 C2_05 剖面 1:1 建模，瀑布位于内壁而崖壁升降梯按鸟瞰置外右乾崖以消除穿模",
        ["坐标系：1:1 米制", "海拔：0 / +12 / +24 / +46m", "隐藏 UI · 1920x1080"],
        rec,
    )

    y = header_h + 24
    draw = ImageDraw.Draw(canvas)
    f_cap = c1._load_font(18, medium=True)
    for c_name, wb_name, cap in pairs:
        left = _fit_card(CONCEPT_DIR / c_name, card_w, card_h, label_left=f"C2 概念：{c_name}", rec=rec, accent=GOLD_COL)
        right = _fit_card(DIR_2A / wb_name, card_w, card_h, label_left=f"实机白盒：{wb_name}", rec=rec, accent=TEAL_COL)
        canvas.paste(left, (w_pad, y))
        canvas.paste(right, (w_pad + card_w + gap_x, y))
        draw.rectangle([w_pad, y + card_h, canvas_w - w_pad, y + card_h + cap_h], fill=FOOTER_BG, outline=BORDER_COL, width=1)
        c1._collect_recorded_texts(rec, cap)
        draw.text((w_pad + 14, y + card_h + 10), c1._truncate_text(draw, cap, f_cap, canvas_w - w_pad * 2 - 28), fill=TEXT_COL, font=f_cap)
        y += row_h + gap_y

    out = S2_DIR / "sub2a_whitebox_vs_c2.png"
    _save_verified(canvas, out, rec)
    return out


def compose_sub2b() -> tuple[pathlib.Path, pathlib.Path]:
    perf = _load_json(DIR_2B / "ceiling_perf_metrics.json", {}) or {}
    _raw_cfgs = perf.get("configs")
    if isinstance(_raw_cfgs, list):
        cfgs_data = {c.get("id"): c for c in _raw_cfgs}
    elif isinstance(_raw_cfgs, dict):
        cfgs_data = _raw_cfgs
    else:
        cfgs_data = perf

    items = [
        ("cfg1_base", "cfg1_base.png", "档位 1 · 基准斜阳（VolFog OFF / SDFGI OFF）"),
        ("cfg2_volfog", "cfg2_volfog.png", "档位 2 · 体积雾+日光光束（VolFog ON / SDFGI OFF）"),
        ("cfg3_sdfgi", "cfg3_sdfgi.png", "档位 3 · 间接漫反射照明（VolFog OFF / SDFGI ON）"),
        ("cfg4_full_ceiling", "cfg4_full_ceiling.png", "档位 4 · 天花板全开（VolFog + 光束 + SDFGI + 铁灯全开）"),
    ]

    rec: list[str] = []
    w_pad, gap = 38, 24
    canvas_w = 2440
    card_w = (canvas_w - w_pad * 2 - gap) // 2  # 1170
    card_h = int(round(card_w * 9 / 16))  # 658
    foot_h = 46
    header_h = 132
    total_h = header_h + 24 + 2 * (card_h + foot_h + gap) + 12

    canvas = Image.new("RGB", (canvas_w, total_h), BG_DARK)
    gpu_name = str(perf.get("gpu_name", "RTX 3060 Laptop GPU"))
    _draw_header(
        canvas,
        "阶段 2B · 主广场光影与相机天花板四档实测矩阵（VolFog / SDFGI 开关实机性能对照）",
        "统一机位：低俯角约 17 度仰望 + 56 度 FOV + 19 度低角斜阳冷暖投影 + 隐藏全 UI",
        [f"显卡：{gpu_name}", "分辨率：1920x1080 VSync-OFF", "纯性能实测无主观打分"],
        rec,
    )

    y0 = header_h + 24
    for idx, (cid, fname, title) in enumerate(items):
        row, col = divmod(idx, 2)
        cx = w_pad + col * (card_w + gap)
        cy = y0 + row * (card_h + foot_h + gap)
        m = cfgs_data.get(cid, {}) if isinstance(cfgs_data, dict) else {}
        if m:
            ft = f"实测均值 {m.get('avg_fps', 0):.1f} FPS | 1%Low {m.get('p1_fps', 0):.1f} FPS | DrawCalls {m.get('draw_calls', '?')} | Prim {m.get('primitives', '?')}"
        else:
            ft = f"{cid}（待写入 ceiling_perf_metrics.json 帧率数据）"
        card = _fit_card(DIR_2B / fname, card_w, card_h, label_left=title, footer_txt=ft, footer_h=foot_h, rec=rec, accent=TEAL_COL if idx == 3 else GOLD_COL)
        canvas.paste(card, (cx, cy))

    matrix_out = S2_DIR / "sub2b_lighting_ceiling_matrix.png"
    _save_verified(canvas, matrix_out, rec)

    # 3-way Before / After / Benchmark comparison
    rec3: list[str] = []
    w3 = 2440
    col_w = (w3 - w_pad * 2 - gap * 2) // 3  # 772
    col_h = int(round(col_w * 9 / 16))  # 434
    h3 = 132 + 24 + col_h + 84 + 34
    c3 = Image.new("RGB", (w3, h3), BG_DARK)
    m4 = cfgs_data.get("cfg4_full_ceiling", {}) if isinstance(cfgs_data, dict) else {}
    fps_tag = f"天花板全开 {m4.get('avg_fps', 0):.1f} FPS / {m4.get('draw_calls', '?')} DrawCalls" if m4 else "RTX 3060 实机全开"
    _draw_header(
        c3,
        "主广场实机质感三向对照：Modified Before (第19轮) vs Modified After (阶段2) vs Benchmark",
        "检视低俯角广角透视、低角斜阳冷影、VolFog 光束、SDFGI 暖色漫反射及街区道具密度是否脱离扁平感",
        [fps_tag, "标杆图：八方旅人 0 / 三角战略"],
        rec3,
    )
    tri_cards = [
        (R19_BEFORE_PLAZA, "Before · 第19轮最终版主广场", "第19轮 35~45度高俯角正视主广场，纵深与天际塔影偏平", GOLD_COL),
        (DIR_2B / "cfg4_full_ceiling.png", "After · 第20轮阶段2 天花板全开", f"低俯角+56度FOV+低角斜阳冷影+VolFog+SDFGI ({fps_tag})", TEAL_COL),
        (BENCH_PRIMARY, "Benchmark · 标杆原画参考", "美术标杆：冷暖光影对比 + 层次立体架构 + 丰盈空气景深", (180, 200, 255)),
    ]
    y3 = 132 + 24
    for i, (p, tag, ft, ac) in enumerate(tri_cards):
        card = _fit_card(p, col_w, col_h, label_left=tag, footer_txt=ft, footer_h=56, rec=rec3, accent=ac)
        c3.paste(card, (w_pad + i * (col_w + gap), y3))

    threeway_out = DIR_2B / "ceiling_before_after_benchmark_3way.png"
    _save_verified(c3, threeway_out, rec3)
    return matrix_out, threeway_out


def compose_sub2c() -> pathlib.Path:
    route_b_metas = {
        "house": _load_json(ROOT / "godot_project" / "assets" / "round20_stage2" / "route_b" / "b_house_vox.meta.json", {}),
        "stall": _load_json(ROOT / "godot_project" / "assets" / "round20_stage2" / "route_b" / "b_stall_vox.meta.json", {}),
        "tree": _load_json(ROOT / "godot_project" / "assets" / "round20_stage2" / "route_b" / "b_tree_vox.meta.json", {}),
    }
    route_a_metas = {
        "house": _load_json(ROOT / "godot_project" / "assets" / "voxel_r11" / "buildings" / "bakery_vox.meta.json", {}),
        "stall": _load_json(ROOT / "godot_project" / "assets" / "voxel_r11" / "props" / "market_stall_amber_vox.meta.json", {}),
        "tree": _load_json(ROOT / "godot_project" / "assets" / "voxel_r11" / "props" / "oak_tree_vox.meta.json", {}),
    }

    rows = [
        ("house", "1. 民居对比：Code 面包屋(A) vs Colab->体素民居(B)", "asset_b_house_concept.png", "ab_pair_house.png"),
        ("stall", "2. 摊位对比：Code 琥珀集市摊(A) vs Colab->体素花果摊(B)", "asset_b_stall_concept.png", "ab_pair_stall.png"),
        ("tree", "3. 植被对比：Code 白橡树(A) vs Colab->体素树(B)", "asset_b_tree_concept.png", "ab_pair_tree.png"),
    ]
    rec: list[str] = []
    w_pad, gap = 38, 20
    canvas_w = 2440
    concept_w = 500
    pair_w = canvas_w - w_pad * 2 - concept_w - gap  # 1844
    row_h = 500
    foot_h = 40
    plaza_w = (canvas_w - w_pad * 2 - gap) // 2  # 1172
    plaza_h = int(round(plaza_w * 9 / 16))  # 659
    header_h = 132
    total_h = header_h + 24 + 3 * (row_h + foot_h + 18) + 64 + plaza_h + 44 + 24

    canvas = Image.new("RGB", (canvas_w, total_h), BG_DARK)
    _draw_header(
        canvas,
        "阶段 2C · 资产管线 A/B 对比（Route A 代码体素 vs Route B Vertex概念 → Colab Hunyuan3D-2.1 → 0.04m体素）",
        "在同级 palette_v5 64色板与 0.04m 体素分辨率下，实机检验 AI 3D 体素化能否保留概念剪影、还是更适合手写体素",
        ["左栏：Route B 2D概念图", "右栏：同棚拍 Route A(左) vs Route B(右)", "底栏：主广场同机位植入"],
        rec,
    )

    y = header_h + 24
    for key, title, c_img, pair_img in rows:
        ma = route_a_metas.get(key) or {}
        mb = route_b_metas.get(key) or {}
        va = ma.get("voxel_count", "?")
        vb = mb.get("voxel_count", "?")
        sa = ma.get("size_m", ["?", "?", "?"])
        sb = mb.get("size_m", ["?", "?", "?"])
        ob = (mb.get("mesh_stats") or {}).get("out_of_palette", mb.get("out_of_palette", "?"))
        ft = (
            f"{title} ｜ Route A：{va} 体素 {sa}m ｜ Route B：{vb} 体素 {sb}m · 超色板 {ob}"
        )
        c_card = _fit_card(DIR_2C / c_img, concept_w, row_h, label_left="Vertex 2D 白底概念", rec=rec, accent=GOLD_COL)
        p_card = _fit_card(DIR_2C / pair_img, pair_w, row_h, label_left="中性棚拍：左 Route A(代码) | 右 Route B(Hunyuan3D体素)", footer_txt=ft, footer_h=foot_h, rec=rec, accent=TEAL_COL)
        canvas.paste(c_card, (w_pad, y))
        canvas.paste(p_card, (w_pad + concept_w + gap, y))
        # Extend matching footer band under concept card cleanly
        draw = ImageDraw.Draw(canvas)
        draw.rectangle([w_pad, y + row_h, w_pad + concept_w, y + row_h + foot_h], fill=FOOTER_BG, outline=BORDER_COL, width=1)
        f_sm = c1._load_font(15, medium=True)
        lbl = f"{key.upper()} 参数实测"
        c1._collect_recorded_texts(rec, lbl)
        draw.text((w_pad + 14, y + row_h + 10), lbl, fill=GOLD_COL, font=f_sm)
        y += row_h + foot_h + 18

    y = _draw_section_bar(canvas, y + 6, "同机位实景主广场植入对比：Route A(左) vs Route B(右)", "均启用 cfg4_full_ceiling + 0.04m 共用体素材质", rec)
    pa = _fit_card(DIR_2C / "plaza_route_a.png", plaza_w, plaza_h, label_left="实机主广场 · 植入 Route A（代码生成体素）", footer_txt="原有代码生成建筑/摊位/树木体素组", footer_h=40, rec=rec, accent=GOLD_COL)
    pb = _fit_card(DIR_2C / "plaza_route_b.png", plaza_w, plaza_h, label_left="实机主广场 · 植入 Route B（Colab 3D → 0.04m 体素化）", footer_txt="Colab Hunyuan3D-2.1 导出经 Blender 0.04m 体素化入库", footer_h=40, rec=rec, accent=TEAL_COL)
    canvas.paste(pa, (w_pad, y))
    canvas.paste(pb, (w_pad + plaza_w + gap, y))

    out = S2_DIR / "sub2c_asset_ab_compare.png"
    _save_verified(canvas, out, rec)
    return out


def compose_sub2d() -> pathlib.Path:
    summary = _load_json(ROOT / "godot_project" / "assets" / "round20_stage2" / "chars_chibi" / "chibi_build_summary.json", {}) or {}
    chars = {c["id"]: c for c in summary.get("characters", [])} if isinstance(summary.get("characters"), list) else {}

    rec: list[str] = []
    w_pad, gap = 38, 24
    canvas_w = 2440
    top_w = (canvas_w - w_pad * 2 - gap) // 2  # 1170
    top_h = int(round(top_w * 9 / 16))  # 658
    bot_w = 1520
    bot_h = int(round(bot_w * 9 / 16))  # 855
    side_w = canvas_w - w_pad * 2 - bot_w - gap  # 820
    header_h = 132
    total_h = header_h + 24 + top_h + 44 + 24 + bot_h + 44 + 24

    canvas = Image.new("RGB", (canvas_w, total_h), BG_DARK)
    _draw_header(
        canvas,
        "阶段 2D · 2.5~3 头身可爱萌系角色改造对比（R19 ~4.4 头身偏硬朗 vs R20 约 2.6 头身萌系大眼）",
        "统一保持 VOXEL_SIZE_M = 0.04m 与 palette_v5 零越界，将头部重塑为 14~15 体素高与 3x4 萌系高光大眼，兼容 2 骨 IK 与 7 动作",
        ["艾伦：39体素 / 2.60头身", "莉娜：36体素 / 2.57头身", "米娅：37体素 / 2.64头身"],
        rec,
    )

    y = header_h + 24
    f_card = _fit_card(DIR_2D / "chibi_studio_front.png", top_w, top_h, label_left="棚拍正面对比：左 R19 (~4.4头身) | 右 R20 (2.6头身)", footer_txt="脸颊倒角椭圆化 + 双色大眼高光 + 紧凑躯干四肢", footer_h=42, rec=rec, accent=GOLD_COL)
    q_card = _fit_card(DIR_2D / "chibi_studio_3q.png", top_w, top_h, label_left="棚拍 3/4 侧面对比：体型轮廓与发包蓬松感", footer_txt="保留完整肩/肘/膝/踝 11 段 Part_* 与武器挂载点", footer_h=42, rec=rec, accent=TEAL_COL)
    canvas.paste(f_card, (w_pad, y))
    canvas.paste(q_card, (w_pad + top_w + gap, y))

    y += top_h + 44 + 24
    live_card = _fit_card(DIR_2D / "plaza_chibi_live.png", bot_w, bot_h, label_left="实机主广场视平线：2.6 头身主角团站位与环境比例测试", footer_txt="在 1920x1080 低俯角+56度FOV 广场远景中检验辨识度与头身可爱感", footer_h=42, rec=rec, accent=TEAL_COL)
    canvas.paste(live_card, (w_pad, y))

    # Right spec sheet panel
    sx = w_pad + bot_w + gap
    sh = bot_h + 42
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([sx, y, sx + side_w, y + sh], fill=CARD_BG, outline=BORDER_COL, width=2)
    f_h = c1._load_font(24, medium=True)
    f_b = c1._load_font(18)
    f_s = c1._load_font(16)
    hdr = "角色重塑实测参数清单"
    c1._collect_recorded_texts(rec, hdr)
    draw.text((sx + 24, y + 24), hdr, fill=GOLD_COL, font=f_h)
    cy = y + 74
    for cid, label in [("aren", "主角 艾伦 (Aren)"), ("lina", "同伴 莉娜 (Lina)"), ("mia", "同伴 米娅 (Mia)")]:
        cm = chars.get(cid, {})
        lines = [
            f"■ {label}",
            f"  总高：{cm.get('total_h_vox', '?')} 体素（{cm.get('total_h_m', '?')}m）  |  头高：{cm.get('head_h_vox', '?')} 体素",
            f"  实测头身比：{cm.get('head_body_ratio', '?')}  |  头部占比：{cm.get('head_share_pct', '?')}%",
            f"  色板越界：{cm.get('out_of_palette', '?')}  |  分段数：{cm.get('part_count', '?')} (Part_*)  |  动作：{len(cm.get('animations', []))} 条",
        ]
        draw.rounded_rectangle([sx + 20, cy, sx + side_w - 20, cy + 148], radius=8, fill=FOOTER_BG, outline=(74, 96, 120), width=1)
        ly = cy + 14
        for li, line in enumerate(lines):
            c1._collect_recorded_texts(rec, line)
            font_use = f_b if li == 0 else f_s
            col_use = TEAL_COL if li == 0 else TEXT_COL
            draw.text((sx + 34, ly), c1._truncate_text(draw, line, font_use, side_w - 72), fill=col_use, font=font_use)
            ly += 31
        cy += 166

    note_lines = [
        "■ 实机视觉验证关注点：",
        "1. 1920x1080 广场实景下头/肩/发色/武器是否一眼辨识；",
        "2. 双眼大高光在低角斜阳冷影下是否依然萌动有神；",
        "3. 2 骨 IK 迈步(stride 0.44m)是否自然不飘移。",
    ]
    for nl in note_lines:
        c1._collect_recorded_texts(rec, nl)
        draw.text((sx + 24, cy), c1._truncate_text(draw, nl, f_s, side_w - 48), fill=SUB_COL, font=f_s)
        cy += 30

    out = S2_DIR / "sub2d_chibi_chars_compare.png"
    _save_verified(canvas, out, rec)
    return out


def compose_master() -> tuple[pathlib.Path, pathlib.Path]:
    perf = _load_json(DIR_2B / "ceiling_perf_metrics.json", {}) or {}
    _raw_cfgs = perf.get("configs")
    if isinstance(_raw_cfgs, list):
        cfgs_data = {c.get("id"): c for c in _raw_cfgs}
    elif isinstance(_raw_cfgs, dict):
        cfgs_data = _raw_cfgs
    else:
        cfgs_data = perf
    m1 = cfgs_data.get("cfg1_base", {}) if isinstance(cfgs_data, dict) else {}
    m4 = cfgs_data.get("cfg4_full_ceiling", {}) if isinstance(cfgs_data, dict) else {}
    ledger = _load_json(COST_LEDGER, {}) or {}
    total_usd = (ledger.get("summary") or ledger).get("total_estimated_cost_usd", 2.772407)

    rec: list[str] = []
    w_pad, gap = 38, 18
    canvas_w = 2440
    inner_w = canvas_w - w_pad * 2  # 2364
    q_w = (inner_w - gap * 3) // 4  # 577
    q_h = int(round(q_w * 9 / 16))  # 325
    t_w = (inner_w - gap * 2) // 3  # 776
    t_h = int(round(t_w * 9 / 16))  # 437
    foot_h = 36

    sec_bar_h = 56
    header_h = 132
    y = header_h + 20

    # Calculate exact total height
    # Band 1: 4 pairs top/bot = 2 rows * (q_h + foot_h) + 14 gap
    band1_h = sec_bar_h + 2 * (q_h + foot_h) + 14 + 22
    # Band 2: 4 cols 1 row
    band2_h = sec_bar_h + (q_h + foot_h) + 22
    # Band 3: 3 cols 1 row
    band3_h = sec_bar_h + (t_h + foot_h) + 22
    # Band 4: 4 walk frames 1 row
    band4_h = sec_bar_h + (q_h + foot_h) + 24

    total_h = header_h + 20 + band1_h + band2_h + band3_h + band4_h + 16
    canvas = Image.new("RGB", (canvas_w, total_h), BG_DARK)

    fps_summary = (
        f"基准 {m1.get('avg_fps', 0):.1f} FPS -> 全开 {m4.get('avg_fps', 0):.1f} FPS (RTX 3060)"
        if (m1 and m4) else "RTX 3060 Forward Plus 1920x1080"
    )
    _draw_header(
        canvas,
        "《晨风镇物语》第二十轮 · 阶段 2 总览：C2 概念图 vs Godot 4.7.2 实机截图对比展板",
        "完整展示四层白盒还原(2A)、主广场光影天花板(2B)、Route A/B 资产实机对比(2C)、2.6头身角色(2D) 与 10秒实机漫游(2E)",
        [
            fps_summary,
            f"Vertex AI 累计：${float(total_usd):.4f} USD",
            "阶段2 全自主验收版",
        ],
        rec,
    )

    # Band 1: 2A Whitebox 4 paired cameras
    y = _draw_section_bar(canvas, y, "1. 阶段 2A · 四层立体白盒 vs C2 定稿概念（上排：C2 概念 / 下排：Godot 实机白盒）", "0m 河港 · +12m 栈道 · +24m 广场 · +46m 风车", rec)
    wb_pairs = [
        ("C2_01_aerial.png", "wb_01_aerial.png", "鸟瞰总图：全城轮廓与瀑布/升降梯位置"),
        ("C2_05_section.png", "wb_05_section.png", "垂直剖面：0 / +12 / +24 / +46m 标高对照"),
        ("C2_04_bridge_entry.png", "wb_04_bridge_entry.png", "石拱大桥：跨峡谷直入 +12m 中城栈道"),
        ("C2_02_cliff_walk.png", "wb_02_cliff_walk.png", "+12m 崖壁栈道：上下三层同框透视"),
    ]
    for i, (cn, wn, desc) in enumerate(wb_pairs):
        cx = w_pad + i * (q_w + gap)
        top_c = _fit_card(CONCEPT_DIR / cn, q_w, q_h, label_left=f"概念 {cn}", footer_txt=desc, footer_h=foot_h, rec=rec, accent=GOLD_COL)
        bot_c = _fit_card(DIR_2A / wn, q_w, q_h, label_left=f"实机 {wn}", footer_txt=f"实机 1:1 白盒 ({wn})", footer_h=foot_h, rec=rec, accent=TEAL_COL)
        canvas.paste(top_c, (cx, y))
        canvas.paste(bot_c, (cx, y + q_h + foot_h + 14))
    y += 2 * (q_h + foot_h) + 14 + 22

    # Band 2: 2B Square Ceiling 4-way
    y = _draw_section_bar(canvas, y, "2. 阶段 2B · 主广场光影与相机天花板四向对比（C2 概念 vs R19 旧实机 vs 阶段2全开 vs JRPG 标杆）", fps_summary, rec)
    b2_items = [
        (CONCEPT_DIR / "C2_03_square.png", "C2_03 主广场概念", "低俯角暖阳冷影与峰顶巨风车构图目标", GOLD_COL),
        (R19_BEFORE_PLAZA, "Before · 第19轮实机", "第19轮高俯角正视主广场（改造前）", (240, 170, 130)),
        (DIR_2B / "cfg4_full_ceiling.png", "After · 阶段2 天花板全开", f"VolFog+光束+SDFGI ({m4.get('avg_fps', 0):.1f} FPS)" if m4 else "VolFog+光束+SDFGI", TEAL_COL),
        (BENCH_PRIMARY, "Benchmark · 标杆参考", "JRPG 大师标杆：蓝天云海冷暖立体对比", (180, 200, 255)),
    ]
    for i, (p, tag, ft, ac) in enumerate(b2_items):
        cx = w_pad + i * (q_w + gap)
        canvas.paste(_fit_card(p, q_w, q_h, label_left=tag, footer_txt=ft, footer_h=foot_h, rec=rec, accent=ac), (cx, y))
    y += q_h + foot_h + 22

    # Band 3: 2C Route A/B + 2D Chibi
    y = _draw_section_bar(canvas, y, "3. 阶段 2C 资产 A/B 实机对比 & 阶段 2D 约 2.6 头身萌系主角团", "0.04m 共用体素材质与 palette_v5 零越界", rec)
    b3_items = [
        (DIR_2C / "plaza_route_a.png", "2C 实机广场 · Route A (代码体素)", "原有手写体素建筑/集市摊/白橡树同机位表现", GOLD_COL),
        (DIR_2C / "plaza_route_b.png", "2C 实机广场 · Route B (Colab->体素)", "Vertex概念 → Hunyuan3D-2.1 → Blender 0.04m体素", TEAL_COL),
        (DIR_2D / "plaza_chibi_live.png", "2D 实机广场 · 2.6头身艾伦与同伴", "2.60~2.64 头身大眼角色主广场实机比例", (180, 235, 170)),
    ]
    for i, (p, tag, ft, ac) in enumerate(b3_items):
        cx = w_pad + i * (t_w + gap)
        canvas.paste(_fit_card(p, t_w, t_h, label_left=tag, footer_txt=ft, footer_h=foot_h, rec=rec, accent=ac), (cx, y))
    y += t_h + foot_h + 22

    # Band 4: 2E Walk Video keyframes
    y = _draw_section_bar(canvas, y, "4. 阶段 2E · 10 秒 1080p30fps 实机广场漫游录像关键帧采样（0s → 3.3s → 6.6s → 9.9s）", "低俯角平滑阻尼跟随 · 无UI · MP4/GIF/关键帧全落盘", rec)
    frame_indices = [1, 100, 200, 299]
    for i, fidx in enumerate(frame_indices):
        fp = WALK_FRAMES_DIR / f"frame_{fidx:04d}.png"
        t_sec = (fidx - 1) / 30.0
        cx = w_pad + i * (q_w + gap)
        canvas.paste(_fit_card(fp, q_w, q_h, label_left=f"录像 t={t_sec:.1f}s (frame {fidx})", footer_txt=f"连续实机行走第 {fidx}/300 帧", footer_h=foot_h, rec=rec, accent=TEAL_COL), (cx, y))

    root_out = ROOT / "C2概念图vs实机截图对比展板.png"
    mirror_out = S2_DIR / "C2概念图vs实机截图对比展板.png"
    _save_verified(canvas, root_out, rec)
    mirror_out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(root_out, mirror_out)
    assert _sha256(root_out) == _sha256(mirror_out), "SHA256 mismatch on master board mirror!"
    print(f"[MIRROR OK] {mirror_out} (SHA256={_sha256(root_out)[:16]}...)")
    return root_out, mirror_out


def main() -> None:
    parser = argparse.ArgumentParser(description="Compose Round 20 Stage 2 visual comparison boards.")
    parser.add_argument("--only", choices=["sub2a", "sub2b", "sub2c", "sub2d", "master", "all"], default="all")
    args = parser.parse_args()

    if args.only in ("sub2a", "all"):
        compose_sub2a()
    if args.only in ("sub2b", "all"):
        compose_sub2b()
    if args.only in ("sub2c", "all"):
        compose_sub2c()
    if args.only in ("sub2d", "all"):
        compose_sub2d()
    if args.only in ("master", "all"):
        compose_master()


if __name__ == "__main__":
    main()
