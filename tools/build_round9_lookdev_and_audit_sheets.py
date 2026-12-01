#!/usr/bin/env python3
"""Compose Round 9 3D Look-Dev Comparison & All-Prologue-Scenes Overview Sheets.

Generates:
  1. deliverables/round9_3d_prologue/lookdev_old_vs_3d_ab_compare.png
     3x3 side-by-side comparison:
       Col 1: 旧版: 2D贴图投影(易穿模/切镜抖动) (raw_before_2d/old_cam01,02,07)
       Col 2: 方案1A: 暖阳手绘全3D(高清) (r9_town_1a_plaza, bakery, windmill)
       Col 3: 方案1B: 微缩移轴全3D(景深) (r9_town_1b_plaza, bakery, windmill)
  2. deliverables/round9_3d_prologue/prologue_all_3d_scenes_sheet.png
     2x3 overview of all Prologue 3D scenes:
       (r9_town_1a_north_gate, r9_battle_grassland_3d, r9_d1_mill_z1,
        r9_d1_mill_z2_boss, r9_d1_mill_z3_kai, r9_battle_boss_mill_3d)

Usage:
  python tools/build_round9_lookdev_and_audit_sheets.py
"""

from __future__ import annotations

import argparse
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DELIV_DIR = ROOT / "deliverables" / "round9_3d_prologue"
RAW_BEFORE_DIR = DELIV_DIR / "raw_before_2d"
RAW_CAPTURES_DIR = DELIV_DIR / "raw_captures"

WENKAI_FONT = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
WENKAI_MED_FONT = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

OUT_AB_COMPARE = DELIV_DIR / "lookdev_old_vs_3d_ab_compare.png"
OUT_ALL_SCENES = DELIV_DIR / "prologue_all_3d_scenes_sheet.png"


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for fp in (WENKAI_FONT, WENKAI_MED_FONT):
        if fp.exists():
            return ImageFont.truetype(str(fp), size)
    return ImageFont.load_default()


def draw_centered_text(
    draw: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    text: str,
    font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    fill: tuple[int, int, int],
) -> None:
    x0, y0, x1, y1 = box
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = x0 + (x1 - x0 - tw) // 2 - bbox[0]
    ty = y0 + (y1 - y0 - th) // 2 - bbox[1]
    draw.text((tx, ty), text, font=font, fill=fill)


def paste_tile_card(
    canvas: Image.Image,
    draw: ImageDraw.ImageDraw,
    img_path: Path,
    x: int,
    y: int,
    tile_w: int,
    tile_h: int,
    caption: str,
    cap_font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    border_col: tuple[int, int, int],
    cap_bg: tuple[int, int, int] = (24, 26, 33),
    cap_fg: tuple[int, int, int] = (238, 232, 218),
    cap_h: int = 44,
) -> None:
    im = Image.open(img_path).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
    draw.rectangle(
        [x - 3, y - 3, x + tile_w + 3, y + tile_h + cap_h + 3],
        fill=cap_bg,
        outline=border_col,
        width=3,
    )
    canvas.paste(im, (x, y))
    draw.line([(x, y + tile_h), (x + tile_w, y + tile_h)], fill=border_col, width=2)
    draw.text((x + 14, y + tile_h + 10), caption, font=cap_font, fill=cap_fg)


def build_ab_compare_sheet() -> Path:
    col_headers = [
        ("旧版: 2D贴图投影(易穿模/切镜抖动)", (186, 108, 92), (48, 28, 26), (255, 214, 204)),
        ("方案1A: 暖阳手绘全3D(高清)", (216, 168, 86), (44, 34, 20), (255, 236, 186)),
        ("方案1B: 微缩移轴全3D(景深)", (118, 178, 218), (24, 38, 52), (210, 238, 255)),
    ]

    rows = [
        (
            "点位一 · 主广场喷泉与镇长莫里斯 (Cam 01 对比)",
            [
                (RAW_BEFORE_DIR / "old_cam01.png", "旧版 Cam 01 · 固定贴图透视（切换瞬断）"),
                (RAW_CAPTURES_DIR / "r9_town_1a_plaza.png", "方案1A · 无HUD全3D实机（锐利手绘暖阳）"),
                (RAW_CAPTURES_DIR / "r9_town_1b_plaza.png", "方案1B · 微缩移轴景深（FOV 31.5° 立体层次）"),
            ],
        ),
        (
            "点位二 · 东侧面包杂货铺与米娅 (Cam 02 对比)",
            [
                (RAW_BEFORE_DIR / "old_cam02.png", "旧版 Cam 02 · 贴图阴影与人物边缘生硬"),
                (RAW_CAPTURES_DIR / "r9_town_1a_bakery.png", "方案1A · 面包展示柜与花草全3D立体实景"),
                (RAW_CAPTURES_DIR / "r9_town_1b_bakery.png", "方案1B · 前景虚化凸显面包铺与主角交互"),
            ],
        ),
        (
            "点位三 · 东北石阶高台与风车磨坊 (Cam 07 对比)",
            [
                (RAW_BEFORE_DIR / "old_cam07.png", "旧版 Cam 07 · 仅转风车扇叶，远景静止贴图"),
                (RAW_CAPTURES_DIR / "r9_town_1a_windmill.png", "方案1A · 镇长官邸/风车/远山草地全3D联动"),
                (RAW_CAPTURES_DIR / "r9_town_1b_windmill.png", "方案1B · 远景柔焦突出微缩箱庭质感"),
            ],
        ),
    ]

    missing = [str(p) for _, items in rows for p, _ in items if not p.exists()]
    if missing:
        raise FileNotFoundError(f"Missing required lookdev images:\n  " + "\n  ".join(missing))

    tile_w, tile_h = 880, 495
    pad = 26
    header_h = 98
    col_bar_h = 54
    row_hdr_h = 40
    cap_h = 42
    row_gap = 18

    canvas_w = tile_w * 3 + pad * 4
    row_block_h = row_hdr_h + tile_h + cap_h + row_gap
    canvas_h = header_h + col_bar_h + pad + len(rows) * row_block_h + pad

    canvas = Image.new("RGB", (canvas_w, canvas_h), (18, 20, 26))
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(34)
    f_sub = load_font(20)
    f_col = load_font(24)
    f_row = load_font(22)
    f_cap = load_font(19)

    draw.rectangle([0, 0, canvas_w, header_h], fill=(24, 27, 35))
    draw.line([(0, header_h - 1), (canvas_w, header_h - 1)], fill=(78, 86, 102), width=2)
    draw.text((pad, 14), "晨风镇全3D箱庭改造 · 旧版 2D投影 vs 方案1A/1B 实机画风对比", font=f_title, fill=(248, 232, 192))
    draw.text(
        (pad, 60),
        "1920x1080 无HUD实机截图 · 单一平滑跟随3D镜头 (0切镜 / 0朝向锁死) · 按 [V] 实时切换 1A 暖阳卡通 <-> 1B 微缩移轴",
        font=f_sub,
        fill=(188, 196, 212),
    )

    # Column Headers
    col_y = header_h + 12
    for c_idx, (c_text, border_c, bg_c, fg_c) in enumerate(col_headers):
        cx = pad + c_idx * (tile_w + pad)
        draw.rectangle([cx, col_y, cx + tile_w, col_y + col_bar_h], fill=bg_c, outline=border_c, width=2)
        draw_centered_text(draw, (cx, col_y, cx + tile_w, col_y + col_bar_h), c_text, f_col, fg_c)

    # 3x3 Rows
    cur_y = col_y + col_bar_h + 18
    for row_title, items in rows:
        draw.rectangle([pad, cur_y, canvas_w - pad, cur_y + row_hdr_h - 4], fill=(28, 31, 40), outline=(66, 74, 92), width=1)
        draw.text((pad + 14, cur_y + 6), row_title, font=f_row, fill=(236, 224, 196))
        tile_y = cur_y + row_hdr_h
        for c_idx, (img_p, cap) in enumerate(items):
            cx = pad + c_idx * (tile_w + pad)
            border_c = col_headers[c_idx][1]
            paste_tile_card(canvas, draw, img_p, cx, tile_y, tile_w, tile_h, cap, f_cap, border_c, cap_h=cap_h)
        cur_y += row_block_h

    OUT_AB_COMPARE.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUT_AB_COMPARE)
    print(f"[SAVED] {OUT_AB_COMPARE} ({canvas.width}x{canvas.height})")
    return OUT_AB_COMPARE


def build_all_scenes_sheet() -> Path:
    items = [
        (
            RAW_CAPTURES_DIR / "r9_town_1a_north_gate.png",
            "1. T1 晨风镇北门高台 · 艾伦/巴隆/莉娜汇合 (全3D)",
            (216, 168, 86),
        ),
        (
            RAW_CAPTURES_DIR / "r9_battle_grassland_3d.png",
            "2. P0_S03 晨风北门外草原 · 3v3 实机战斗场景 (全3D)",
            (116, 206, 148),
        ),
        (
            RAW_CAPTURES_DIR / "r9_d1_mill_z1.png",
            "3. D1 北风古磨坊 Zone 1 · 朽木大堂与管风琴浮雕",
            (132, 184, 228),
        ),
        (
            RAW_CAPTURES_DIR / "r9_d1_mill_z2_boss.png",
            "4. D1 北风古磨坊 Zone 2 · 齿轮大厅与骸化巡林队长",
            (176, 152, 226),
        ),
        (
            RAW_CAPTURES_DIR / "r9_d1_mill_z3_kai.png",
            "5. D1 北风古磨坊 Zone 3 · 竖井铁桥与凯伊对峙",
            (112, 208, 240),
        ),
        (
            RAW_CAPTURES_DIR / "r9_battle_boss_mill_3d.png",
            "6. P0_S05 齿轮大厅 Boss 战 · 骸化巡林队长对决",
            (226, 128, 128),
        ),
    ]

    missing = [str(p) for p, _, _ in items if not p.exists()]
    if missing:
        raise FileNotFoundError(f"Missing required scene overview images:\n  " + "\n  ".join(missing))

    tile_w, tile_h = 920, 518
    pad = 26
    header_h = 96
    cap_h = 46

    canvas_w = tile_w * 3 + pad * 4
    canvas_h = header_h + pad + (tile_h + cap_h + pad) * 2

    canvas = Image.new("RGB", (canvas_w, canvas_h), (18, 20, 26))
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(34)
    f_sub = load_font(20)
    f_cap = load_font(20)

    draw.rectangle([0, 0, canvas_w, header_h], fill=(24, 27, 35))
    draw.line([(0, header_h - 1), (canvas_w, header_h - 1)], fill=(78, 86, 102), width=2)
    draw.text((pad, 14), "序章全 3D 实机场景总览 · 晨风镇 -> 北门草原 -> 北风古磨坊 Z1~Z3 -> 齿轮Boss战", font=f_title, fill=(248, 232, 192))
    draw.text(
        (pad, 58),
        "Round 9 全场景物理碰撞、地形贴地、队友穿墙拦截与平滑镜头全面验证实拍 (1920x1080 无HUD实机帧)",
        font=f_sub,
        fill=(188, 196, 212),
    )

    for idx, (img_p, cap, border_c) in enumerate(items):
        r = idx // 3
        c = idx % 3
        x = pad + c * (tile_w + pad)
        y = header_h + pad + r * (tile_h + cap_h + pad)
        paste_tile_card(canvas, draw, img_p, x, y, tile_w, tile_h, cap, f_cap, border_c, cap_h=cap_h)

    OUT_ALL_SCENES.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUT_ALL_SCENES)
    print(f"[SAVED] {OUT_ALL_SCENES} ({canvas.width}x{canvas.height})")
    return OUT_ALL_SCENES


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Round 9 lookdev & scene audit sheets")
    parser.add_argument("--ab-only", action="store_true", help="Only build lookdev_old_vs_3d_ab_compare.png")
    parser.add_argument("--scenes-only", action="store_true", help="Only build prologue_all_3d_scenes_sheet.png")
    args = parser.parse_args()

    try:
        if args.ab_only:
            build_ab_compare_sheet()
        elif args.scenes_only:
            build_all_scenes_sheet()
        else:
            build_ab_compare_sheet()
            build_all_scenes_sheet()
    except FileNotFoundError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
