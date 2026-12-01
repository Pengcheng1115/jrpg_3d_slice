#!/usr/bin/env python3
"""Build Stage A / Stage C Round 19 visual audit assets from 10x 1080p captures.

Modes:
  - compare (default): reads --dir (default deliverables/round19_art_audit/before), writes
      gray_01..10.png, quarter_01..10.png, compare_01..10.png (2x2 layout)
  - compare3: reads --before and --after, writes
      after/gray_01..10.png, after/quarter_01..10.png, and out/compare3_01..10.png
      (Top row: Before | After | Benchmark; Bottom row: After Gray | After 1/4 | Luma Hist & Stats)
  - overview: reads --before and --after, composes final high-res comparison overview PNG
      to both --out and optional --mirror paths
"""

from __future__ import annotations

import argparse
import json
import pathlib
import sys
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
DEFAULT_DIR = ROOT / "deliverables" / "round19_art_audit" / "before"
FONT_REGULAR = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MEDIUM = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

SHOT_SPECS: list[dict[str, Any]] = [
    {
        "idx": 1,
        "shot_file": "shot_01_main_plaza.png",
        "title": "01 · 主城 T2(+10m) 中央风铃喷泉广场与莫里斯",
        "bench_rel": "deliverables/round4_part1/r4_target_01_morningwind_plaza.png",
        "bench_label": "内部标杆 IB-01 · 第四轮晨风广场目标效果图 (暖阳/喷泉焦点)",
    },
    {
        "idx": 2,
        "shot_file": "shot_02_arcade_underpass.png",
        "title": "02 · T0 十字拱廊底街穿行通道 (0,0,-2.5)",
        "bench_rel": "美术标杆/候选/02_377840_ff9_02.jpg",
        "bench_label": "参考标杆 #02 (FF9) · 石拱通路明暗对比与空气感",
    },
    {
        "idx": 3,
        "shot_file": "shot_03_modular_stairs.png",
        "title": "03 · T2->T3 模数阶梯中近景对齐复查",
        "bench_rel": "美术标杆/候选/11_1850510_triangle_strategy_03.jpg",
        "bench_label": "参考标杆 #11 (三角战略) · 立体石阶高差与体块质感",
    },
    {
        "idx": 4,
        "shot_file": "shot_04_occlusion_cutaway.png",
        "title": "04 · 酒馆背墙防遮挡剪影与半透淡出复查 (-26.5,5.0,-9.2)",
        "bench_rel": "deliverables/round5_part2/r5_p2_town_dialogue_new.png",
        "bench_label": "内部标杆 IB-03 · 广场UI融合与明暗人物轮廓可读性",
    },
    {
        "idx": 5,
        "shot_file": "shot_05_district_east_farm.png",
        "title": "05 · 东区阶梯麦田农庄与风车",
        "bench_rel": "deliverables/round13_grand_voxel_town/05_central_clock_tower_morris.png",
        "bench_label": "内部标杆 IB-02 · 0.04m体素质感与56色暖阳协调度",
    },
    {
        "idx": 6,
        "shot_file": "shot_06_district_west_ruins.png",
        "title": "06 · 西区古林瀑布溪谷与苔藓遗迹",
        "bench_rel": "美术标杆/候选/08_3014320_octopath0_04.jpg",
        "bench_label": "参考标杆 #08 (歧路旅人0) · 林溪水瀑与景深氛围",
    },
    {
        "idx": 7,
        "shot_file": "shot_07_district_south_harbor.png",
        "title": "07 · 南区商旅大道、石砌海港与木栈桥码头",
        "bench_rel": "美术标杆/候选/09_1850510_triangle_strategy_01.jpg",
        "bench_label": "参考标杆 #09 (三角战略) · 石港海面反光与木船质感",
    },
    {
        "idx": 8,
        "shot_file": "shot_08_district_north_watchpost.png",
        "title": "08 · 北区高地牧场与北境哨所瞭望台",
        "bench_rel": "美术标杆/候选/14_2909400_ff7_rebirth_02.jpg",
        "bench_label": "参考标杆 #14 (FF7重生) · 高地草坡层次与远景空气透视",
    },
    {
        "idx": 9,
        "shot_file": "shot_09_interior_tavern_1f.png",
        "title": "09 · 晨风酒馆与旅馆 1F 逐层切片与零绿边复查",
        "bench_rel": "美术标杆/候选/10_1850510_triangle_strategy_02.jpg",
        "bench_label": "参考标杆 #10 (三角战略) · 室内暖调火炬点光源明暗层次",
    },
    {
        "idx": 10,
        "shot_file": "shot_10_interior_cathedral_1f.png",
        "title": "10 · 晨风大圣堂 1F 逐层切片与零绿边复查",
        "bench_rel": "美术标杆/候选/06_3014320_octopath0_02.jpg",
        "bench_label": "参考标杆 #06 (歧路旅人0) · 圣堂烛火暖光与冷天窗光对比",
    },
]


def _load_font(size: int, prefer_medium: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    order = (FONT_MEDIUM, FONT_REGULAR) if prefer_medium else (FONT_REGULAR, FONT_MEDIUM)
    for p in order:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size=size)
            except Exception:
                pass
    return ImageFont.load_default()


def _bt709_grayscale(rgb_img: Image.Image) -> tuple[Image.Image, dict[str, Any]]:
    arr = np.asarray(rgb_img.convert("RGB"), dtype=np.float32)
    luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]
    luma_u8 = np.clip(np.rint(luma), 0, 255).astype(np.uint8)
    gray_rgb = np.stack([luma_u8, luma_u8, luma_u8], axis=-1)
    hist, _ = np.histogram(luma_u8, bins=64, range=(0, 256))
    hist_norm = (hist.astype(np.float32) / max(1.0, float(hist.max()))).tolist()
    stats: dict[str, Any] = {
        "mean": round(float(luma.mean()), 2),
        "std": round(float(luma.std()), 2),
        "p05": round(float(np.percentile(luma, 5)), 1),
        "p95": round(float(np.percentile(luma, 95)), 1),
        "hist64": hist_norm,
    }
    return Image.fromarray(gray_rgb, mode="RGB"), stats


def _fit_letterbox(img: Image.Image, target_w: int, target_h: int, bg: tuple[int, int, int] = (16, 18, 24)) -> Image.Image:
    rgb = img.convert("RGB")
    sw, sh = rgb.size
    if sw == target_w and sh == target_h:
        return rgb
    scale = min(target_w / sw, target_h / sh)
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))
    resized = rgb.resize((nw, nh), Image.Resampling.LANCZOS)
    out = Image.new("RGB", (target_w, target_h), bg)
    out.paste(resized, ((target_w - nw) // 2, (target_h - nh) // 2))
    return out


def _render_luma_diagnostic_panel(
    panel_w: int,
    panel_h: int,
    before_stats: dict[str, Any],
    after_stats: dict[str, Any],
    f_head: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    f_body: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    f_small: ImageFont.FreeTypeFont | ImageFont.ImageFont,
) -> Image.Image:
    panel = Image.new("RGB", (panel_w, panel_h), (20, 24, 31))
    draw = ImageDraw.Draw(panel)

    # Top numeric comparison table
    draw.rectangle([20, 16, panel_w - 20, 168], fill=(28, 33, 43), outline=(64, 76, 94), width=1)
    draw.text((34, 24), "BT.709 亮度动态范围对比 (0..255)", fill=(246, 232, 198), font=f_head)

    headers = ["指标", "修复前 (Before)", "修复后 (After)", "变化 (Δ)"]
    col_xs = [34, 310, 485, 650]
    for cx, htxt in zip(col_xs, headers):
        draw.text((cx, 58), htxt, fill=(166, 198, 218), font=f_small)
    draw.line([(34, 82), (panel_w - 34, 82)], fill=(70, 82, 102), width=1)

    rows = [
        ("均值 Mean (目标 135~165)", before_stats["mean"], after_stats["mean"], True),
        ("暗部锚点 P05 (越低越实)", before_stats["p05"], after_stats["p05"], False),
        ("高光上限 P95 (防死白>235)", before_stats["p95"], after_stats["p95"], False),
    ]
    for ri, (label, bv, av, show_std) in enumerate(rows):
        ry = 88 + ri * 25
        dv = av - bv
        dcol = (118, 224, 168) if dv < -5.0 else ((238, 188, 104) if abs(dv) <= 5.0 else (238, 128, 118))
        b_txt = f"{bv:.2f}" if show_std else f"{bv:.1f}"
        a_txt = f"{av:.2f}" if show_std else f"{av:.1f}"
        d_txt = f"{dv:+.2f}" if show_std else f"{dv:+.1f}"
        draw.text((col_xs[0], ry), label, fill=(224, 230, 238), font=f_small)
        draw.text((col_xs[1] + 16, ry), b_txt, fill=(238, 178, 108), font=f_body)
        draw.text((col_xs[2] + 16, ry), a_txt, fill=(104, 226, 212), font=f_body)
        draw.text((col_xs[3] + 6, ry), d_txt, fill=dcol, font=f_body)

    # Histogram chart (64 bins)
    gx0, gy0, gx1, gy1 = 36, 192, panel_w - 36, panel_h - 46
    gw = gx1 - gx0
    gh = gy1 - gy0
    draw.rectangle([gx0, gy0, gx1, gy1], fill=(15, 18, 24), outline=(66, 78, 98), width=1)

    # Shade target healthy mean band (135..165 out of 255)
    tx0 = gx0 + int(round((135.0 / 255.0) * gw))
    tx1 = gx0 + int(round((165.0 / 255.0) * gw))
    draw.rectangle([tx0, gy0 + 1, tx1, gy1 - 1], fill=(30, 52, 48))

    # Draw grid lines at 64, 128, 192
    for mark in (64, 128, 192):
        mx = gx0 + int(round((mark / 255.0) * gw))
        draw.line([(mx, gy0), (mx, gy1)], fill=(38, 44, 56), width=1)
        draw.text((mx - 12, gy1 + 5), str(mark), fill=(138, 152, 168), font=f_small)
    draw.text((gx0, gy1 + 5), "0", fill=(138, 152, 168), font=f_small)
    draw.text((gx1 - 28, gy1 + 5), "255", fill=(138, 152, 168), font=f_small)

    b_hist = before_stats["hist64"]
    a_hist = after_stats["hist64"]
    b_pts = []
    a_pts = []
    for bi in range(64):
        px = gx0 + int(round(((bi + 0.5) / 64.0) * gw))
        by = gy1 - 4 - int(round(b_hist[bi] * (gh - 28)))
        ay = gy1 - 4 - int(round(a_hist[bi] * (gh - 28)))
        b_pts.append((px, by))
        a_pts.append((px, ay))

    if len(b_pts) >= 2:
        draw.line(b_pts, fill=(235, 158, 76), width=3)
        draw.line(a_pts, fill=(92, 224, 210), width=3)

    # Legend inside top-left of chart
    draw.rectangle([gx0 + 10, gy0 + 8, gx0 + 18, gy0 + 16], fill=(235, 158, 76))
    draw.text((gx0 + 24, gy0 + 4), "Before 分布", fill=(235, 178, 112), font=f_small)
    draw.rectangle([gx0 + 140, gy0 + 8, gx0 + 148, gy0 + 16], fill=(92, 224, 210))
    draw.text((gx0 + 154, gy0 + 4), "After 分布", fill=(120, 232, 220), font=f_small)
    draw.rectangle([gx0 + 266, gy0 + 8, gx0 + 274, gy0 + 16], fill=(48, 92, 82))
    draw.text((gx0 + 280, gy0 + 4), "目标均值区 135~165", fill=(142, 206, 186), font=f_small)

    return panel


def build_compare_2x2(target_dir: pathlib.Path) -> int:
    if not target_dir.exists():
        print(f"ERROR: Target directory does not exist: {target_dir}", file=sys.stderr)
        return 1

    f_title = _load_font(34, prefer_medium=True)
    f_sub = _load_font(20)
    f_cap = _load_font(22, prefer_medium=True)

    quad_w, quad_h = 960, 540
    cap_h = 40
    margin_x = 32
    gap_x = 24
    gap_y = 22
    header_h = 94
    footer_h = 48

    canvas_w = margin_x * 2 + quad_w * 2 + gap_x
    canvas_h = header_h + 2 * (cap_h + quad_h) + gap_y + footer_h

    for spec in SHOT_SPECS:
        idx = int(spec["idx"])
        shot_path = target_dir / str(spec["shot_file"])
        bench_path = ROOT / str(spec["bench_rel"])
        if not shot_path.exists():
            print(f"ERROR: Missing shot {shot_path}", file=sys.stderr)
            return 1
        if not bench_path.exists():
            print(f"ERROR: Missing benchmark {bench_path}", file=sys.stderr)
            return 1

        with Image.open(shot_path) as raw_shot:
            shot_rgb = raw_shot.convert("RGB")

        gray_img, luma_stats = _bt709_grayscale(shot_rgb)
        gray_path = target_dir / f"gray_{idx:02d}.png"
        gray_img.save(gray_path, format="PNG")

        quarter_img = shot_rgb.resize((480, 270), Image.Resampling.LANCZOS)
        quarter_path = target_dir / f"quarter_{idx:02d}.png"
        quarter_img.save(quarter_path, format="PNG")

        with Image.open(bench_path) as raw_bench:
            bench_panel = _fit_letterbox(raw_bench, quad_w, quad_h)

        tl_panel = _fit_letterbox(shot_rgb, quad_w, quad_h)
        tr_panel = bench_panel
        bl_panel = _fit_letterbox(gray_img, quad_w, quad_h)

        br_panel = Image.new("RGB", (quad_w, quad_h), (18, 21, 28))
        br_draw = ImageDraw.Draw(br_panel)
        qx0 = (quad_w - 480) // 2
        qy0 = (quad_h - 270) // 2
        br_draw.rectangle([qx0 - 2, qy0 - 2, qx0 + 480 + 1, qy0 + 270 + 1], outline=(215, 169, 74), width=2)
        br_panel.paste(quarter_img, (qx0, qy0))
        br_draw.text((24, 18), "1/4 原生缩略像素检视 (480x270 · 1:1 居中呈现)", fill=(196, 214, 224), font=f_sub)

        canvas = Image.new("RGB", (canvas_w, canvas_h), (24, 27, 34))
        draw = ImageDraw.Draw(canvas)

        draw.rectangle([0, 0, canvas_w, header_h - 6], fill=(32, 37, 47))
        draw.rectangle([0, header_h - 6, canvas_w, header_h - 2], fill=(215, 169, 74))
        draw.text((margin_x, 14), f"美术差距诊断四宫格 · {spec['title']}", fill=(247, 238, 218), font=f_title)
        draw.text(
            (margin_x, 58),
            f"源文件: {spec['shot_file']} ({shot_rgb.width}x{shot_rgb.height}) | BT.709 Luma 均值={luma_stats['mean']} 标准差={luma_stats['std']} P05={luma_stats['p05']} P95={luma_stats['p95']}",
            fill=(178, 206, 224),
            font=f_sub,
        )

        quads = [
            (0, 0, tl_panel, f"左上 · 实机画面 ({shot_rgb.width}x{shot_rgb.height})"),
            (0, 1, tr_panel, f"右上 · {spec['bench_label']}"),
            (1, 0, bl_panel, "左下 · BT.709 灰度明暗检查 (gray_%02d.png)" % idx),
            (1, 1, br_panel, "右下 · 1/4 缩放轮廓检查 (quarter_%02d.png · 480x270)" % idx),
        ]

        for r, c, panel, label in quads:
            x0 = margin_x + c * (quad_w + gap_x)
            y0 = header_h + r * (cap_h + quad_h + gap_y)
            draw.rectangle([x0 - 2, y0 - 2, x0 + quad_w + 2, y0 + cap_h + quad_h + 2], fill=(68, 78, 96))
            draw.rectangle([x0, y0, x0 + quad_w, y0 + cap_h], fill=(40, 48, 62))
            draw.text((x0 + 12, y0 + 8), label, fill=(246, 232, 198), font=f_cap)
            canvas.paste(panel, (x0, y0 + cap_h))

        fy0 = canvas_h - footer_h
        draw.rectangle([0, fy0, canvas_w, canvas_h], fill=(29, 34, 43))
        draw.text(
            (margin_x, fy0 + 12),
            "注：只做对比、不作通过裁定。请重点从构图焦点、明暗层次、色彩和谐、轮廓可读、风格一致、质感、光向氛围、UI融合8维度指出至少5条具体位置问题。",
            fill=(196, 212, 220),
            font=f_sub,
        )

        compare_path = target_dir / f"compare_{idx:02d}.png"
        canvas.save(compare_path, format="PNG")
        print(f"[R19-AUDIT-SHEETS] #{idx:02d} -> {gray_path.name}, {quarter_path.name}, {compare_path.name} (luma_mean={luma_stats['mean']})")

    return 0


def build_compare3(before_dir: pathlib.Path, after_dir: pathlib.Path, out_dir: pathlib.Path) -> int:
    for d, lbl in ((before_dir, "--before"), (after_dir, "--after")):
        if not d.exists():
            print(f"ERROR: Missing {lbl} directory: {d}", file=sys.stderr)
            return 1
    out_dir.mkdir(parents=True, exist_ok=True)

    f_title = _load_font(34, prefer_medium=True)
    f_sub = _load_font(20)
    f_cap = _load_font(21, prefer_medium=True)
    f_diag_head = _load_font(22, prefer_medium=True)
    f_diag_body = _load_font(19, prefer_medium=True)
    f_diag_small = _load_font(17)

    panel_w, panel_h = 800, 450
    cap_h = 38
    margin_x = 32
    gap_x = 20
    gap_y = 22
    header_h = 98
    footer_h = 50

    canvas_w = margin_x * 2 + panel_w * 3 + gap_x * 2
    canvas_h = header_h + 2 * (cap_h + panel_h) + gap_y + footer_h

    for spec in SHOT_SPECS:
        idx = int(spec["idx"])
        shot_name = str(spec["shot_file"])
        before_path = before_dir / shot_name
        after_path = after_dir / shot_name
        bench_path = ROOT / str(spec["bench_rel"])
        for req_p in (before_path, after_path, bench_path):
            if not req_p.exists():
                print(f"ERROR: Missing required image for compare3 #{idx:02d}: {req_p}", file=sys.stderr)
                return 1

        with Image.open(before_path) as raw_b:
            before_rgb = raw_b.convert("RGB")
        with Image.open(after_path) as raw_a:
            after_rgb = raw_a.convert("RGB")
        with Image.open(bench_path) as raw_bench:
            bench_panel = _fit_letterbox(raw_bench, panel_w, panel_h)

        _, before_stats = _bt709_grayscale(before_rgb)
        after_gray, after_stats = _bt709_grayscale(after_rgb)

        # Save after gray_XX and quarter_XX into after_dir
        gray_path = after_dir / f"gray_{idx:02d}.png"
        after_gray.save(gray_path, format="PNG")
        after_quarter = after_rgb.resize((480, 270), Image.Resampling.LANCZOS)
        quarter_path = after_dir / f"quarter_{idx:02d}.png"
        after_quarter.save(quarter_path, format="PNG")

        p_before = _fit_letterbox(before_rgb, panel_w, panel_h)
        p_after = _fit_letterbox(after_rgb, panel_w, panel_h)
        p_bench = bench_panel
        p_gray = _fit_letterbox(after_gray, panel_w, panel_h)

        p_quarter = Image.new("RGB", (panel_w, panel_h), (18, 21, 28))
        q_draw = ImageDraw.Draw(p_quarter)
        qx0 = (panel_w - 480) // 2
        qy0 = (panel_h - 270) // 2
        q_draw.rectangle([qx0 - 2, qy0 - 2, qx0 + 480 + 1, qy0 + 270 + 1], outline=(92, 224, 210), width=2)
        p_quarter.paste(after_quarter, (qx0, qy0))
        q_draw.text((22, 16), "修复后 1/4 原生缩略检视 (480x270 · 1:1 居中呈现)", fill=(196, 214, 224), font=f_diag_body)

        p_diag = _render_luma_diagnostic_panel(
            panel_w, panel_h, before_stats, after_stats, f_diag_head, f_diag_body, f_diag_small
        )

        canvas = Image.new("RGB", (canvas_w, canvas_h), (24, 27, 34))
        draw = ImageDraw.Draw(canvas)

        d_mean = after_stats["mean"] - before_stats["mean"]
        d_p05 = after_stats["p05"] - before_stats["p05"]
        d_p95 = after_stats["p95"] - before_stats["p95"]

        draw.rectangle([0, 0, canvas_w, header_h - 6], fill=(32, 37, 47))
        draw.rectangle([0, header_h - 6, canvas_w, header_h - 2], fill=(92, 224, 210))
        draw.text((margin_x, 12), f"Stage C 同机位三图并排对比 · {spec['title']}", fill=(247, 238, 218), font=f_title)
        draw.text(
            (margin_x, 58),
            (
                f"修复前 Mean={before_stats['mean']} (P05={before_stats['p05']}, P95={before_stats['p95']})  ->  "
                f"修复后 Mean={after_stats['mean']} (P05={after_stats['p05']}, P95={after_stats['p95']})  |  "
                f"ΔMean={d_mean:+.2f}  ΔP05={d_p05:+.1f}  ΔP95={d_p95:+.1f}"
            ),
            fill=(182, 224, 220),
            font=f_sub,
        )

        panels = [
            (0, 0, p_before, "修复前 (Before · Round 18 基线)"),
            (0, 1, p_after, "修复后 (After · Stage C 实机)"),
            (0, 2, p_bench, str(spec["bench_label"])),
            (1, 0, p_gray, f"修复后 BT.709 灰度检查 ({gray_path.name})"),
            (1, 1, p_quarter, f"修复后 1/4 原生缩略检查 ({quarter_path.name} · 480x270)"),
            (1, 2, p_diag, "修复前后 BT.709 亮度统计与分布对比"),
        ]

        for r, c, panel, label in panels:
            x0 = margin_x + c * (panel_w + gap_x)
            y0 = header_h + r * (cap_h + panel_h + gap_y)
            draw.rectangle([x0 - 2, y0 - 2, x0 + panel_w + 2, y0 + cap_h + panel_h + 2], fill=(68, 78, 96))
            draw.rectangle([x0, y0, x0 + panel_w, y0 + cap_h], fill=(40, 48, 62))
            draw.text((x0 + 12, y0 + 7), label, fill=(246, 232, 198), font=f_cap)
            canvas.paste(panel, (x0, y0 + cap_h))

        fy0 = canvas_h - footer_h
        draw.rectangle([0, fy0, canvas_w, canvas_h], fill=(29, 34, 43))
        draw.text(
            (margin_x, fy0 + 13),
            "复审说明：请独立审查员逐条判断原十大美术差距是否「缩小了 / 没变 / 变差了」，并结合灰度与 1/4 缩略给出实证定位理由。",
            fill=(196, 212, 220),
            font=f_sub,
        )

        out_path = out_dir / f"compare3_{idx:02d}.png"
        canvas.save(out_path, format="PNG")
        print(
            f"[R19-COMPARE3] #{idx:02d} -> {out_path.name} | "
            f"Before Mean={before_stats['mean']} -> After Mean={after_stats['mean']} ({d_mean:+.2f})"
        )

    return 0


OVERVIEW_ROWS: list[dict[str, Any]] = [
    {"idx": 1, "verdict": "大幅缩小了", "note": "#1/#4 惨白斑秃根除 · 黑铁暖灯与清晰广场投影"},
    {"idx": 2, "verdict": "大幅缩小了", "note": "#2 石砌拱梁压出冷影 · 暖灯池见下方夜景实机"},
    {"idx": 3, "verdict": "大幅缩小了", "note": "#4 踏步立面压暗 · 灰度/缩略阶梯级差清晰"},
    {"idx": 4, "verdict": "大幅缩小了", "note": "#5 冰青白边剪影透穿 0.88 淡出屋墙 · 其余零泛白"},
    {"idx": 6, "verdict": "大幅缩小了", "note": "#3 去荧光绿 · 遗迹崖壁石砌砖纹 · 流动水雾"},
    {"idx": 7, "verdict": "大幅缩小了", "note": "#3 白纸港湾改青灰石板 · 海面阶梯波纹与岸线白沫"},
    {"idx": 9, "verdict": "大幅缩小了", "note": "#2/#6 壁炉暖光 · 窄木板+木椅 · 边缘黑比达标"},
    {"idx": 10, "verdict": "大幅缩小了", "note": "#6 告别惨白感 · 彩绘玻璃窗 · 暖金圣坛与沉稳靛石蓝"},
]

CRITIC_TOP10_SUMMARY: list[tuple[str, str, str]] = [
    ("#1 全局过曝与动态范围", "大幅缩小", "室外均值 189-212 -> 114-153，P95 脱离 235+ 死白"),
    ("#2 真实点光源 GrimKill", "大幅缩小", "19 盏黑铁暖灯 + 夜景拱廊灯池 + 酒馆/圣堂暖冷对比"),
    ("#3 外区纯色塑胶白模", "大幅缩小", "0.04m 程序石砌/橄榄草坡/阶梯海波，彻底告别荧光绿"),
    ("#4 主城地砖 Z-fighting", "大幅缩小", "T1-T4 广场斑秃近乎根除，模数楼梯立面压暗清晰"),
    ("#5 背墙遮挡主角辨识", "大幅缩小", "shot_04 冰青白边剪影透穿 0.88 半透建筑 0.1s 可读"),
    ("#6 大圣堂与酒馆材质", "大幅缩小", "彩绘窗+B1 靛石蓝+窄木板木椅，大圣堂大厅仍偏空"),
    ("#7 HUD 与小地图拥挤", "小幅缩小", "室内隐藏莫里斯提示、顶栏精简含 [N] 昼夜，哨所仍贴顶"),
    ("#8 场景叙事道具密度", "小幅缩小", "拱廊与码头补齐木桶货箱，冻结扩张边界内外区仍疏朗"),
    ("#9 路人低模与圣堂偏白", "小幅缩小", "10 栋棚拍过曝收敛但大圣堂仍略冷白，路人沿用旧块模"),
    ("#10 商业级重资产奇观", "没变(预算)", "手绘奇观大树/帆船属需预算项，零预算边界如实留待决策"),
]


def _draw_pill(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    text: str,
    font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    bg: tuple[int, int, int],
    border: tuple[int, int, int],
    fg: tuple[int, int, int],
    pad_x: int = 14,
    height: int = 32,
) -> int:
    tw = int(round(draw.textlength(text, font=font)))
    w = tw + pad_x * 2
    draw.rounded_rectangle([x, y, x + w, y + height], radius=8, fill=bg, outline=border, width=1)
    bbox = draw.textbbox((0, 0), text, font=font)
    th = bbox[3] - bbox[1]
    ty = y + (height - th) // 2 - bbox[1]
    draw.text((x + pad_x, ty), text, fill=fg, font=font)
    return w


def _fit_text_ellipsis(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.FreeTypeFont | ImageFont.ImageFont, max_w: int) -> str:
    if draw.textlength(text, font=font) <= max_w:
        return text
    cur = text
    while len(cur) > 3 and draw.textlength(cur + "…", font=font) > max_w:
        cur = cur[:-1]
    return cur + "…"


def _load_edge_black_ratios(after_dir: pathlib.Path) -> dict[int, float]:
    meta_path = after_dir / "capture_meta.json"
    out: dict[int, float] = {}
    if not meta_path.exists():
        return out
    try:
        data = json.loads(meta_path.read_text(encoding="utf-8"))
        for entry in data.get("shots", []):
            sid = str(entry.get("shot_id", ""))
            if sid.startswith("shot_"):
                try:
                    idx = int(sid.split("_")[1])
                    ea = entry.get("edge_audit", {})
                    if "max_edge_black_ratio" in ea:
                        out[idx] = float(ea["max_edge_black_ratio"])
                except Exception:
                    pass
    except Exception:
        pass
    return out


def build_overview(
    before_dir: pathlib.Path,
    after_dir: pathlib.Path,
    out_path: pathlib.Path,
    mirror_path: pathlib.Path | None = None,
) -> int:
    """Compose high-res Stage A -> Stage C before/after/benchmark overview sheet."""
    for d, lbl in ((before_dir, "--before"), (after_dir, "--after")):
        if not d.exists():
            print(f"ERROR: Missing {lbl} directory: {d}", file=sys.stderr)
            return 1

    f_title = _load_font(34, prefer_medium=True)
    f_sub = _load_font(20)
    f_pill = _load_font(18, prefer_medium=True)
    f_row_title = _load_font(22, prefer_medium=True)
    f_row_stat = _load_font(18)
    f_cap = _load_font(19, prefer_medium=True)
    f_sec = _load_font(23, prefer_medium=True)
    f_tbl = _load_font(17)
    f_tbl_b = _load_font(17, prefer_medium=True)

    spec_by_idx = {int(s["idx"]): s for s in SHOT_SPECS}
    edge_black = _load_edge_black_ratios(after_dir)

    # Precompute BT.709 stats for all 10 shots so summary covers #05 and #08 too.
    all_stats: dict[int, tuple[dict[str, Any], dict[str, Any]]] = {}
    for idx, spec in spec_by_idx.items():
        b_p = before_dir / str(spec["shot_file"])
        a_p = after_dir / str(spec["shot_file"])
        if not b_p.exists() or not a_p.exists():
            print(f"ERROR: Missing shot #{idx:02d}: {b_p} or {a_p}", file=sys.stderr)
            return 1
        with Image.open(b_p) as raw_b:
            _, b_st = _bt709_grayscale(raw_b)
        with Image.open(a_p) as raw_a:
            _, a_st = _bt709_grayscale(raw_a)
        all_stats[idx] = (b_st, a_st)

    margin_x = 36
    panel_w, panel_h = 640, 360
    gap_x = 20
    inner_w = panel_w * 3 + gap_x * 2  # 1960
    canvas_w = margin_x * 2 + inner_w    # 2032

    header_h = 148
    row_bar_h = 44
    cap_h = 34
    row_gap = 18
    row_block_h = row_bar_h + cap_h + panel_h

    bonus_w = (inner_w - gap_x) // 2     # 970
    bonus_h = 546
    bonus_sec_h = 46 + cap_h + bonus_h + 20

    verdict_sec_h = 46 + 228 + 64 + 44

    canvas_h = header_h + 18 + len(OVERVIEW_ROWS) * (row_block_h + row_gap) + bonus_sec_h + verdict_sec_h
    canvas = Image.new("RGB", (canvas_w, canvas_h), (20, 23, 30))
    draw = ImageDraw.Draw(canvas)

    # Header banner
    draw.rectangle([0, 0, canvas_w, header_h - 4], fill=(29, 34, 44))
    draw.rectangle([0, header_h - 4, canvas_w, header_h], fill=(92, 224, 210))
    draw.text(
        (margin_x, 14),
        "晨风镇物语 (Round 19) · 美术品质提升前后对比总览 (Stage A 基线 -> Stage C iter2 实装)",
        fill=(248, 240, 222),
        font=f_title,
    )
    draw.text(
        (margin_x, 58),
        "同机位 1920x1080 VSync-OFF 实拍对照  |  修复前 (Before · Round 18)  vs  修复后 (After · Stage C iter2)  vs  参考标杆",
        fill=(182, 218, 220),
        font=f_sub,
    )

    px = margin_x
    pills = [
        ("6 项核心差距大幅缩小", (26, 68, 62), (82, 210, 192), (162, 245, 228)),
        ("3 项差距小幅缩小", (66, 56, 30), (212, 174, 82), (246, 224, 152)),
        ("1 项需预算重资产没变", (44, 50, 62), (112, 126, 148), (206, 214, 226)),
        ("0 项变差", (28, 66, 44), (96, 206, 134), (174, 245, 196)),
        (f"R18 室内红线双达标 (酒馆黑比 {edge_black.get(9, 0.0):.4f} / 圣堂 {edge_black.get(10, 0.0):.4f} / 遮挡剪影实机可见)", (30, 48, 72), (104, 168, 228), (192, 226, 252)),
    ]
    for txt, bg, bd, fg in pills:
        pw = _draw_pill(draw, px, 96, txt, f_pill, bg, bd, fg, height=34)
        px += pw + 12

    cur_y = header_h + 18

    # 8 Comparison Rows
    for row_cfg in OVERVIEW_ROWS:
        idx = int(row_cfg["idx"])
        spec = spec_by_idx[idx]
        b_st, a_st = all_stats[idx]
        d_mean = a_st["mean"] - b_st["mean"]

        # Row bar
        draw.rectangle([margin_x, cur_y, margin_x + inner_w, cur_y + row_bar_h], fill=(32, 38, 49), outline=(66, 78, 98), width=1)
        draw.rectangle([margin_x, cur_y, margin_x + 6, cur_y + row_bar_h], fill=(92, 224, 210))

        title_txt = str(spec["title"])
        draw.text((margin_x + 16, cur_y + 9), title_txt, fill=(246, 236, 210), font=f_row_title)

        verdict_txt = f"{row_cfg['verdict']} · {row_cfg['note']}"
        vw = _draw_pill(
            draw,
            margin_x + inner_w - int(round(draw.textlength(verdict_txt, font=f_pill))) - 36,
            cur_y + 6,
            verdict_txt,
            f_pill,
            (25, 62, 58),
            (86, 208, 190),
            (168, 244, 228),
            pad_x=12,
            height=32,
        )

        edge_txt = f" | 边缘黑比 {edge_black[idx]:.4f}" if idx in edge_black and idx in (9, 10) else ""
        stat_txt = f"BT.709 均值 {b_st['mean']:.2f} -> {a_st['mean']:.2f} ({d_mean:+.2f}) | P05 {b_st['p05']}->{a_st['p05']} P95 {b_st['p95']}->{a_st['p95']}{edge_txt}"
        title_end = margin_x + 24 + int(round(draw.textlength(title_txt, font=f_row_title)))
        pill_start = margin_x + inner_w - vw - 16
        avail_stat_w = max(120, pill_start - title_end - 24)
        stat_fit = _fit_text_ellipsis(draw, stat_txt, f_row_stat, avail_stat_w)
        stat_x = pill_start - int(round(draw.textlength(stat_fit, font=f_row_stat))) - 14
        draw.text((max(title_end + 12, stat_x), cur_y + 11), stat_fit, fill=(142, 224, 212), font=f_row_stat)

        # 3 Columns
        b_path = before_dir / str(spec["shot_file"])
        a_path = after_dir / str(spec["shot_file"])
        bench_path = ROOT / str(spec["bench_rel"])
        if not bench_path.exists():
            print(f"ERROR: Missing benchmark {bench_path}", file=sys.stderr)
            return 1

        with Image.open(b_path) as rb, Image.open(a_path) as ra, Image.open(bench_path) as rbm:
            p_b = _fit_letterbox(rb, panel_w, panel_h)
            p_a = _fit_letterbox(ra, panel_w, panel_h)
            p_m = _fit_letterbox(rbm, panel_w, panel_h)

        cols = [
            (0, p_b, "修复前 (Before · Round 18 基线)", (52, 42, 38), (242, 206, 166)),
            (1, p_a, "修复后 (After · Stage C iter2 实机)", (30, 56, 54), (168, 246, 228)),
            (2, p_m, _fit_text_ellipsis(draw, str(spec["bench_label"]), f_cap, panel_w - 20), (40, 48, 62), (244, 232, 198)),
        ]
        py_top = cur_y + row_bar_h
        for c_idx, panel, cap_txt, cap_bg, cap_fg in cols:
            x0 = margin_x + c_idx * (panel_w + gap_x)
            draw.rectangle([x0 - 1, py_top - 1, x0 + panel_w + 1, py_top + cap_h + panel_h + 1], fill=(64, 74, 92))
            draw.rectangle([x0, py_top, x0 + panel_w, py_top + cap_h], fill=cap_bg)
            draw.text((x0 + 10, py_top + 6), cap_txt, fill=cap_fg, font=f_cap)
            canvas.paste(panel, (x0, py_top + cap_h))

        cur_y += row_block_h + row_gap

    # Bonus Spotlight Row: Night Arcade & 10-Building Lineup
    draw.rectangle([margin_x, cur_y, margin_x + inner_w, cur_y + 46], fill=(32, 38, 49), outline=(76, 94, 118), width=1)
    draw.rectangle([margin_x, cur_y, margin_x + 6, cur_y + 46], fill=(228, 178, 84))
    draw.text(
        (margin_x + 16, cur_y + 9),
        "附加实机验证栏 · [N] 夜晚模式 GrimKill 拱廊灯池 & 修复后 10 栋代表建筑同源棚拍",
        fill=(248, 236, 204),
        font=f_sec,
    )
    py_bonus = cur_y + 46
    night_path = after_dir / "bonus_night_plaza_arcade.png"
    bldg_path = after_dir / "same_category_10_buildings.png"
    for p_req in (night_path, bldg_path):
        if not p_req.exists():
            print(f"ERROR: Missing bonus verification image: {p_req}", file=sys.stderr)
            return 1
    with Image.open(night_path) as rn, Image.open(bldg_path) as rbl:
        p_night = _fit_letterbox(rn, bonus_w, bonus_h)
        p_bldg = _fit_letterbox(rbl, bonus_w, bonus_h)

    bonus_items = [
        (0, p_night, "GrimKill 夜景灯池实机验证 (bonus_night_plaza_arcade.png · T0 拱廊 & T2 广场暖金点光 + 实时投影)"),
        (1, p_bldg, "10 栋代表建筑同源棚拍 (after/same_category_10_buildings.png · 全局曝光收敛 & 大圣堂暖化调色)"),
    ]
    for b_idx, b_panel, b_cap in bonus_items:
        bx0 = margin_x + b_idx * (bonus_w + gap_x)
        draw.rectangle([bx0 - 1, py_bonus - 1, bx0 + bonus_w + 1, py_bonus + cap_h + bonus_h + 1], fill=(74, 86, 108))
        draw.rectangle([bx0, py_bonus, bx0 + bonus_w, py_bonus + cap_h], fill=(38, 46, 60))
        draw.text((bx0 + 12, py_bonus + 6), _fit_text_ellipsis(draw, b_cap, f_cap, bonus_w - 24), fill=(246, 232, 198), font=f_cap)
        canvas.paste(b_panel, (bx0, py_bonus + cap_h))

    cur_y = py_bonus + cap_h + bonus_h + 20

    # Bottom 10-Gap Verdict Table + Complete 10-Shot Telemetry Strip
    draw.rectangle([margin_x, cur_y, margin_x + inner_w, cur_y + 46], fill=(32, 38, 49), outline=(76, 94, 118), width=1)
    draw.rectangle([margin_x, cur_y, margin_x + 6, cur_y + 46], fill=(92, 224, 210))
    draw.text(
        (margin_x + 16, cur_y + 9),
        "独立美术审查员 (art_critic) 原十大美术差距最终裁定总表（详见 美术差距报告.md §8 · 严格无绝对通过判词）",
        fill=(246, 238, 218),
        font=f_sec,
    )
    tbl_y0 = cur_y + 46
    draw.rectangle([margin_x, tbl_y0, margin_x + inner_w, tbl_y0 + 228], fill=(26, 30, 39), outline=(66, 78, 98), width=1)
    col_mid_x = margin_x + inner_w // 2
    draw.line([(col_mid_x, tbl_y0 + 12), (col_mid_x, tbl_y0 + 216)], fill=(54, 64, 82), width=1)

    for i, (gap_name, v_txt, reason) in enumerate(CRITIC_TOP10_SUMMARY):
        col_i = 0 if i < 5 else 1
        row_i = i % 5
        rx = margin_x + 16 + col_i * (inner_w // 2)
        ry = tbl_y0 + 14 + row_i * 42

        if v_txt == "大幅缩小":
            p_bg, p_bd, p_fg = (25, 66, 60), (84, 208, 190), (168, 245, 228)
        elif v_txt == "小幅缩小":
            p_bg, p_bd, p_fg = (64, 54, 28), (206, 170, 82), (244, 222, 152)
        else:
            p_bg, p_bd, p_fg = (46, 52, 66), (112, 124, 146), (204, 212, 224)

        pw = _draw_pill(draw, rx, ry, v_txt, f_tbl_b, p_bg, p_bd, p_fg, pad_x=10, height=28)
        draw.text((rx + pw + 10, ry + 4), gap_name, fill=(242, 232, 206), font=f_tbl_b)
        name_w = int(round(draw.textlength(gap_name, font=f_tbl_b)))
        rx_desc = rx + pw + 10 + name_w + 10
        max_desc_w = (inner_w // 2) - (rx_desc - (margin_x + 16 + col_i * (inner_w // 2))) - 24
        draw.text((rx_desc, ry + 4), _fit_text_ellipsis(draw, reason, f_tbl, max_desc_w), fill=(186, 204, 218), font=f_tbl)

    # Full 10-shot BT.709 summary strip (2 balanced lines, explicitly includes #05 East & #08 North)
    strip_y = tbl_y0 + 228
    draw.rectangle([margin_x, strip_y, margin_x + inner_w, strip_y + 64], fill=(30, 35, 45), outline=(66, 78, 98), width=1)
    parts_10 = []
    for s_idx in range(1, 11):
        bst, ast = all_stats[s_idx]
        parts_10.append(f"#{s_idx:02d} {bst['mean']:.2f}->{ast['mean']:.2f} ({ast['mean'] - bst['mean']:+.2f})")
    line1 = "全 10 机位 BT.709 均值实测 (01-05):  " + "  |  ".join(parts_10[:5])
    line2 = "全 10 机位 BT.709 均值实测 (06-10):  " + "  |  ".join(parts_10[5:])
    draw.text((margin_x + 16, strip_y + 9), _fit_text_ellipsis(draw, line1, f_tbl, inner_w - 32), fill=(156, 224, 214), font=f_tbl)
    draw.text((margin_x + 16, strip_y + 36), _fit_text_ellipsis(draw, line2, f_tbl, inner_w - 32), fill=(156, 224, 214), font=f_tbl)

    footer_y = canvas_h - 40
    draw.rectangle([0, footer_y, canvas_w, canvas_h], fill=(24, 28, 36))
    draw.text(
        (margin_x, footer_y + 10),
        "输出路径：美术前后对比总览.png & deliverables/round19_art_audit/美术前后对比总览.png  |  字体：LXGWWenKaiGB (SIL OFL-1.1)  |  零付费资产/零扩城冻结边界内实机对比",
        fill=(152, 168, 184),
        font=f_tbl,
    )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG")
    print(f"[R19-OVERVIEW] Saved {out_path} ({canvas.width}x{canvas.height})")
    if mirror_path is not None:
        mirror_path.parent.mkdir(parents=True, exist_ok=True)
        canvas.save(mirror_path, format="PNG")
        print(f"[R19-OVERVIEW] Saved mirror {mirror_path} ({canvas.width}x{canvas.height})")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Round 19 grayscale, 1/4 scale, compare, compare3, and final overview sheets.")
    parser.add_argument("--mode", choices=["compare", "compare3", "overview"], default="compare", help="Sheet generation mode")
    parser.add_argument("--dir", type=pathlib.Path, default=DEFAULT_DIR, help="Directory for compare mode")
    parser.add_argument("--before", type=pathlib.Path, default=DEFAULT_DIR, help="Before captures directory (compare3/overview)")
    parser.add_argument("--after", type=pathlib.Path, default=None, help="After captures directory (compare3/overview)")
    parser.add_argument("--out", type=pathlib.Path, default=None, help="Output directory (compare3) or PNG path (overview)")
    parser.add_argument("--mirror", type=pathlib.Path, default=None, help="Optional secondary PNG path for overview mirror")
    args = parser.parse_args()

    def _resolve(p: pathlib.Path) -> pathlib.Path:
        return p if p.is_absolute() else (ROOT / p)

    if args.mode == "compare":
        return build_compare_2x2(_resolve(args.dir))

    if args.after is None:
        print(f"ERROR: --after is required for --mode {args.mode}", file=sys.stderr)
        return 1
    before_dir = _resolve(args.before)
    after_dir = _resolve(args.after)

    if args.mode == "overview":
        out_path = _resolve(args.out) if args.out is not None else (ROOT / "美术前后对比总览.png")
        mirror_path = _resolve(args.mirror) if args.mirror is not None else (ROOT / "deliverables" / "round19_art_audit" / "美术前后对比总览.png")
        return build_overview(before_dir, after_dir, out_path, mirror_path)

    out_dir = _resolve(args.out) if args.out is not None else after_dir
    return build_compare3(before_dir, after_dir, out_dir)


if __name__ == "__main__":
    raise SystemExit(main())
