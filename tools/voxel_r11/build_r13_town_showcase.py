#!/usr/bin/env python3
"""Build Round 13 Grand Voxel Morningwind Town Showcase & Sunny-vs-Ash Comparison Plates.

Generates under deliverables/round13_grand_voxel_town/:
  - grand_town_showcase.png    (12-panel tour grid: 01..10 districts + 11/12 overviews + metrics footer)
  - overview_sunny_vs_ash.png  (Side-by-side Sunny vs Chapter 4 Wind-Stop Ash-Snow overview)
"""

from __future__ import annotations

import json
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
R13_DIR = ROOT / "deliverables" / "round13_grand_voxel_town"
QA_METRICS_JSON = R13_DIR / "qa_metrics.json"

WENKAI_MED = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
WENKAI_REG = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"

SHOWCASE_PANELS = [
    {
        "file": "01_south_welcome_avenue.png",
        "label": "① 南门迎宾大道 · 南门石拱 / 商队货车 / 联排民居",
    },
    {
        "file": "02_sw_tavern_courtyard.png",
        "label": "② 西南老酒馆庭院 · 跨南桥 / 二层酒馆 / 露天酒桌",
    },
    {
        "file": "03_west_canal_blacksmith_waterwheels.png",
        "label": "③ 西城铁匠双水车水渠 · 中央桥 / 铁匠炉火 / 双水车",
    },
    {
        "file": "04_nw_pocket_park_lane.png",
        "label": "④ 西北民居林荫巷 · 十字绿地公园 / 石井长椅",
    },
    {
        "file": "05_central_clock_tower_morris.png",
        "label": "⑤ 中央钟楼广场 · 10.4m风铃钟楼 / 莫里斯对话",
    },
    {
        "file": "06_se_commercial_guild_mia.png",
        "label": "⑥ 东南商业街与行会 · 面包铺 / 米娅退步对话",
    },
    {
        "file": "07_east_windbell_chapel.png",
        "label": "⑦ 东城风铃礼拜堂 · 玫瑰花窗 / 绿意前庭",
    },
    {
        "file": "08_ne_terrace_manor_windmill.png",
        "label": "⑧ 东北+2.00m高台 · 50级石阶 / 镇长官邸 / 主风车",
    },
    {
        "file": "09_north_gate_garrison_baron_lina.png",
        "label": "⑨ 北门卫戍广场 · 卫戍兵营 / 巴隆莉娜汇合",
    },
    {
        "file": "10_north_wheat_valley_windmills.png",
        "label": "⑩ 镇北麦田牧道 · 出北门 / 金黄麦田 / 坡地风车",
    },
    {
        "file": "11_overview_grand_town_sunny.png",
        "label": "⑪ [V] 晴日全镇高空俯瞰 · 112m×104m 环城十街区",
    },
    {
        "file": "12_overview_grand_town_ash_snow.png",
        "label": "⑫ [V]+[F9] 灰雪全镇俯瞰 · 5风车2水车全停 (0 deg/s)",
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


def _read_metrics_footer() -> str:
    if not QA_METRICS_JSON.exists():
        return "Round 13 全镇实机 QA 指标待写入 qa_metrics.json"
    try:
        m = json.loads(QA_METRICS_JSON.read_text(encoding="utf-8"))
        fps = m.get("town_fps_2_5s", {})
        rot = m.get("rotating_nodes", {})
        ash = m.get("overview_and_ash_snow", {})
        brs = m.get("canal_bridges_walk", {})
        tr = m.get("ne_terrace_climb", {})
        peaks = "/".join(
            f"{brs.get(k, {}).get('peak_y_m', 0)}m"
            for k in ("south_tavern_bridge", "central_market_bridge", "north_mill_bridge")
        )
        return (
            f"1920x1080 实测 (VSync OFF): 2.5s 奔跑平均 {fps.get('avg_fps', 0)} FPS (最低 {fps.get('min_fps', 0)} FPS, "
            f"DrawCalls {fps.get('draw_calls', 0)}) | {rot.get('windmill_count', 0)} 风车 + {rot.get('waterwheel_count', 0)} 水车联动 | "
            f"3 桥峰高 {peaks} | 东北高台 {tr.get('terrace_top_y_m', 0)}m | "
            f"街区地名 {m.get('zone_plaques_count', 0)}/10 | [F9] 全停 {ash.get('windmill_speed_deg', 0)}/{ash.get('waterwheel_speed_deg', 0)} deg/s | "
            f"状态: {m.get('overall_status', 'N/A')}"
        )
    except Exception:
        return "Round 13 全镇实机 QA 指标解析异常"


def build_town_showcase() -> Path:
    for spec in SHOWCASE_PANELS:
        p = R13_DIR / spec["file"]
        if not p.exists():
            raise FileNotFoundError(f"Missing R13 screenshot: {p}")

    tile_w, tile_h = 800, 450
    pad = 18
    top_bar_h = 94
    cell_hdr_h = 36
    cell_gap_y = 14
    footer_h = 48

    cols = 3
    rows = 4
    canvas_w = tile_w * cols + pad * (cols + 1)
    cell_h = cell_hdr_h + tile_h
    canvas_h = top_bar_h + pad + rows * (cell_h + cell_gap_y) + footer_h

    canvas = Image.new("RGB", (canvas_w, canvas_h), (20, 21, 25))
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(34)
    f_sub = load_font(20)
    f_cell = load_font(18)
    f_foot = load_font(18)

    draw.rectangle([0, 0, canvas_w, top_bar_h], fill=(34, 28, 24))
    draw.line([(0, top_bar_h - 1), (canvas_w, top_bar_h - 1)], fill=(198, 152, 82), width=2)
    draw_centered(
        draw,
        (0, 8, canvas_w, 50),
        "第十三轮 精细体素 (0.04m) 大城镇版「晨风镇」全镇 10 大街区与城北麦田导览",
        f_title,
        (252, 238, 202),
    )
    draw_centered(
        draw,
        (0, 52, canvas_w, 86),
        "112m×104m 环城防线与 8 箭楼 · 3 桥 2 水车 5 风车 · +2.00m 东北高台 · 42m 空间分块 MultiMesh · 1920x1080 实机",
        f_sub,
        (206, 198, 184),
    )

    for idx, spec in enumerate(SHOWCASE_PANELS):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (tile_w + pad)
        y0 = top_bar_h + pad + r * (cell_h + cell_gap_y)

        draw.rectangle([x0, y0, x0 + tile_w, y0 + cell_hdr_h - 2], fill=(36, 34, 38), outline=(92, 86, 78), width=1)
        draw.text((x0 + 10, y0 + 6), spec["label"], font=f_cell, fill=(246, 232, 198))

        img_y = y0 + cell_hdr_h
        im = Image.open(R13_DIR / spec["file"]).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
        draw.rectangle([x0 - 1, img_y - 1, x0 + tile_w + 1, img_y + tile_h + 1], outline=(168, 134, 82), width=2)
        canvas.paste(im, (x0, img_y))

    foot_y = top_bar_h + pad + rows * (cell_h + cell_gap_y) + 6
    draw.text((pad, foot_y), _read_metrics_footer(), font=f_foot, fill=(196, 214, 204))

    out_path = R13_DIR / "grand_town_showcase.png"
    canvas.save(out_path, "PNG")
    print(f"[SAVED] {out_path.name} ({canvas.width}x{canvas.height})")
    return out_path


def build_sunny_vs_ash() -> Path:
    sunny_p = R13_DIR / "11_overview_grand_town_sunny.png"
    ash_p = R13_DIR / "12_overview_grand_town_ash_snow.png"
    for p in (sunny_p, ash_p):
        if not p.exists():
            raise FileNotFoundError(f"Missing overview screenshot: {p}")

    tile_w, tile_h = 1280, 720
    pad = 22
    top_bar_h = 84
    sub_hdr_h = 36
    canvas_w = tile_w * 2 + pad * 3
    canvas_h = top_bar_h + sub_hdr_h + tile_h + pad * 2

    canvas = Image.new("RGB", (canvas_w, canvas_h), (22, 22, 26))
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(30)
    f_sub = load_font(19)
    f_col = load_font(20)

    draw.rectangle([0, 0, canvas_w, top_bar_h], fill=(34, 28, 24))
    draw.line([(0, top_bar_h - 1), (canvas_w, top_bar_h - 1)], fill=(198, 152, 82), width=2)
    draw_centered(
        draw,
        (0, 8, canvas_w, 46),
        "112m×104m 晨风镇大城镇鸟瞰天气对比 · 左：晴日暖阳运转 | 右：[F9] 第四章风停灰雪",
        f_title,
        (252, 238, 202),
    )
    draw_centered(
        draw,
        (0, 48, canvas_w, 78),
        "实时同步切换天空光影、全镇 5 座风车阻尼回弹停转 (0 deg/s)、2 座水车停转与全域漫天体素灰雪粒子",
        f_sub,
        (206, 198, 184),
    )

    x_l = pad
    x_r = pad * 2 + tile_w
    hdr_y = top_bar_h + 10
    img_y = hdr_y + sub_hdr_h

    draw.rectangle([x_l, hdr_y, x_l + tile_w, hdr_y + sub_hdr_h - 4], fill=(42, 48, 38), outline=(186, 146, 86), width=1)
    draw.text((x_l + 14, hdr_y + 4), "晴日暖阳全景 · 5 座风车 36 deg/s 运转 + 2 座水车转动 + 金色花粉", font=f_col, fill=(250, 236, 196))

    draw.rectangle([x_r, hdr_y, x_r + tile_w, hdr_y + sub_hdr_h - 4], fill=(36, 44, 52), outline=(112, 162, 184), width=1)
    draw.text((x_r + 14, hdr_y + 4), "[F9] 第四章「风停之日」灰雪暮色 · 5 风车 2 水车全停 (0 deg/s) + 漫天灰雪", font=f_col, fill=(214, 232, 242))

    im_l = Image.open(sunny_p).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
    im_r = Image.open(ash_p).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)

    draw.rectangle([x_l - 2, img_y - 2, x_l + tile_w + 2, img_y + tile_h + 2], outline=(196, 152, 86), width=2)
    draw.rectangle([x_r - 2, img_y - 2, x_r + tile_w + 2, img_y + tile_h + 2], outline=(112, 162, 184), width=2)
    canvas.paste(im_l, (x_l, img_y))
    canvas.paste(im_r, (x_r, img_y))

    out_path = R13_DIR / "overview_sunny_vs_ash.png"
    canvas.save(out_path, "PNG")
    print(f"[SAVED] {out_path.name} ({canvas.width}x{canvas.height})")
    return out_path


def main() -> int:
    try:
        build_town_showcase()
        build_sunny_vs_ash()
    except FileNotFoundError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
