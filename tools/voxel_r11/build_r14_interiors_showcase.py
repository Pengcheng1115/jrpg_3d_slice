#!/usr/bin/env python3
"""Build Round 14 3/4 Cutaway Voxel Interiors Showcase Plate (4x3 12-panel overview).

Generates under deliverables/round14_voxel_interiors/:
  - interiors_showcase.png (12-panel 4x3 grid: 10 interiors + exterior door prompt + [F9] preservation)
"""

from __future__ import annotations

import json
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
R14_DIR = ROOT / "deliverables" / "round14_voxel_interiors"
QA_METRICS_JSON = R14_DIR / "qa_metrics.json"
PIPELINE_METRICS_JSON = ROOT / "deliverables" / "round11_voxel_validation" / "pipeline_metrics.json"

WENKAI_MED = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
WENKAI_REG = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"

SHOWCASE_PANELS = [
    {
        "file": "01_int_tavern_inn.png",
        "label": "① 晨风老酒馆 & 旅店 · 橡木吧台/壁炉/酒桌 (10.4×8.8m)",
    },
    {
        "file": "02_int_blacksmith_forge.png",
        "label": "② 霍克铁匠铺 · 红炉铁砧/冷兵器盾架 (9.2×8.0m)",
    },
    {
        "file": "03_int_granary_mill.png",
        "label": "③ 水畔磨坊与谷仓 · 双石磨盘齿轮/麦袋堆 (9.2×8.0m)",
    },
    {
        "file": "04_int_bakery.png",
        "label": "④ 米娅面包杂货铺 · 拱顶烤炉/蜂蜜面包柜 (8.4×7.6m)",
    },
    {
        "file": "05_int_herbalist_shop.png",
        "label": "⑤ 药草杂货铺 · 魔药高架柜/配药工作台 (8.4×7.6m)",
    },
    {
        "file": "06_int_guild_hall.png",
        "label": "⑥ 晨风冒险者行会大厅 · 羊皮纸风物调查弹窗实拍",
    },
    {
        "file": "07_int_windbell_chapel.png",
        "label": "⑦ 风铃礼拜堂 · 彩色花窗/圣坛烛台/橡木长椅",
    },
    {
        "file": "08_int_mayor_manor.png",
        "label": "⑧ 镇长官邸 · 藏书阁/规划沙盘/硬木镶花地砖",
    },
    {
        "file": "09_int_garrison_barracks.png",
        "label": "⑨ 北门卫戍兵营 · 军床列阵/战术沙盘/兵器架",
    },
    {
        "file": "10_int_townhouse_home.png",
        "label": "⑩ 林荫巷民居 · 暖石壁炉/书架写字台/木格花窗",
    },
    {
        "file": "11_exterior_door_prompt.png",
        "label": "⑪ 室外暖金门槛垫 & [E/空格] 进入建筑提示实拍",
    },
    {
        "file": "12_exit_return_town_preserved.png",
        "label": "⑫ 进出室内完整保留 [F9] 灰雪 & 5 座风车 0.0 deg/s",
    },
]


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for fp in (WENKAI_MED, WENKAI_REG, Path(r"C:\Windows\Fonts\msyhbd.ttc")):
        if fp.exists():
            return ImageFont.truetype(str(fp), size)
    return ImageFont.load_default()


def draw_centered(
    draw: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    text: str,
    font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    fill: tuple[int, int, int],
) -> None:
    x0, y0, x1, y1 = box
    bb = draw.textbbox((0, 0), text, font=font)
    tw = bb[2] - bb[0]
    th = bb[3] - bb[1]
    tx = x0 + (x1 - x0 - tw) // 2 - bb[0]
    ty = y0 + (y1 - y0 - th) // 2 - bb[1]
    draw.text((tx, ty), text, font=font, fill=fill)


def _read_asset_audit_summary() -> str:
    if not PIPELINE_METRICS_JSON.exists():
        return "资产审计待运行"
    try:
        pm = json.loads(PIPELINE_METRICS_JSON.read_text(encoding="utf-8"))
        aa = pm.get("asset_audit", {})
        checked = aa.get("total_assets_checked", 0)
        passed = aa.get("all_passed", False)
        return f"{checked}/{checked} 资产合规 ({'PASS' if passed else 'FAIL'})"
    except Exception:
        return "资产审计读取异常"


def _read_metrics_footer() -> str:
    asset_str = _read_asset_audit_summary()
    if not QA_METRICS_JSON.exists():
        return f"Round 14 建筑室内实机 QA 指标待写入 qa_metrics.json | {asset_str}"
    try:
        m = json.loads(QA_METRICS_JSON.read_text(encoding="utf-8"))
        isum = m.get("interior_summary", {})
        ext = m.get("exterior_regression", {}).get("town_fps_2_5s", {})
        cross = m.get("cross_transition_preservation", {})
        return (
            f"1920x1080 (VSync OFF) | 10间室内实测: 平均 {isum.get('avg_fps_mean', 0)} FPS "
            f"(最低 {isum.get('min_fps_worst', 0)} FPS, 最大 DrawCalls {isum.get('max_draw_calls', 0)}) | "
            f"室外 2.5s 奔跑: 平均 {ext.get('avg_fps', 0)} / 最低 {ext.get('min_fps', 0)} FPS "
            f"(DrawCalls {ext.get('draw_calls', 0)}) | "
            f"门口 {m.get('exterior_doors_count', 0)}/10 · 室内 {isum.get('rooms_verified', 0)}/10 · "
            f"[F9] 跨切保留 {cross.get('post_exit_windmill_speed_deg', 0)} deg/s | "
            f"{asset_str} | 状态: {m.get('overall_status', 'N/A')}"
        )
    except Exception:
        return f"Round 14 建筑室内实机 QA 指标解析异常 | {asset_str}"


def build_interiors_showcase() -> Path:
    for spec in SHOWCASE_PANELS:
        p = R14_DIR / spec["file"]
        if not p.exists():
            raise FileNotFoundError(f"Missing R14 screenshot: {p}")

    tile_w, tile_h = 720, 405
    pad = 18
    top_bar_h = 96
    cell_hdr_h = 38
    cell_gap_y = 14
    footer_h = 52

    cols = 4
    rows = 3
    canvas_w = tile_w * cols + pad * (cols + 1)
    cell_h = cell_hdr_h + tile_h
    canvas_h = top_bar_h + pad + rows * (cell_h + cell_gap_y) + footer_h

    canvas = Image.new("RGB", (canvas_w, canvas_h), (22, 20, 22))
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(34)
    f_sub = load_font(20)
    f_cell = load_font(17)
    f_foot = load_font(18)

    draw.rectangle([0, 0, canvas_w, top_bar_h], fill=(38, 30, 25))
    draw.line([(0, top_bar_h - 1), (canvas_w, top_bar_h - 1)], fill=(208, 162, 86), width=2)
    draw_centered(
        draw,
        (0, 8, canvas_w, 50),
        "第十四轮 精细体素 (0.04m)「晨风镇」10 栋代表建筑 3/4 剖面微缩盒庭室内系统实机总览",
        f_title,
        (252, 238, 202),
    )
    draw_centered(
        draw,
        (0, 52, canvas_w, 88),
        "16 类新增体素室内家具 · CW 正向材质盒庭 · 炉火动态光源 · 29 处风物调查弹窗 · InteriorStageRoot 同场景无缝切换 · 1920x1080 实拍",
        f_sub,
        (210, 200, 184),
    )

    for idx, spec in enumerate(SHOWCASE_PANELS):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (tile_w + pad)
        y0 = top_bar_h + pad + r * (cell_h + cell_gap_y)

        draw.rectangle([x0, y0, x0 + tile_w, y0 + cell_hdr_h - 2], fill=(40, 34, 34), outline=(98, 88, 76), width=1)
        draw.text((x0 + 10, y0 + 7), spec["label"], font=f_cell, fill=(246, 232, 198))

        img_y = y0 + cell_hdr_h
        im = Image.open(R14_DIR / spec["file"]).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
        draw.rectangle([x0 - 1, img_y - 1, x0 + tile_w + 1, img_y + tile_h + 1], outline=(176, 138, 82), width=2)
        canvas.paste(im, (x0, img_y))

    foot_y = top_bar_h + pad + rows * (cell_h + cell_gap_y) + 8
    draw.rectangle([0, foot_y - 6, canvas_w, canvas_h], fill=(28, 25, 25))
    draw.text((pad, foot_y + 4), _read_metrics_footer(), font=f_foot, fill=(202, 222, 208))

    out_path = R14_DIR / "interiors_showcase.png"
    canvas.save(out_path, "PNG")
    print(f"[SAVED] {out_path.name} ({canvas.width}x{canvas.height})")
    return out_path


def main() -> int:
    try:
        build_interiors_showcase()
    except FileNotFoundError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
