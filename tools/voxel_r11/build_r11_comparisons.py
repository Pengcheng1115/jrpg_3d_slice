#!/usr/bin/env python3
"""Build Round 11 Side-by-Side Comparison Images (Round 10 2D vs Round 11 0.04m Fine Voxel).

Generates under deliverables/round11_voxel_validation/:
  - compare_01_plaza_fountain.png
  - compare_02_bakery_dialogue.png
  - compare_03_north_gate.png
  - compare_04_grassland_battle.png
  - compare_all_4_grid.png
"""

from __future__ import annotations

import json
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
R10_SHOTS_DIR = ROOT / "deliverables" / "round10_plan_a_2d" / "screenshots"
R11_DIR = ROOT / "deliverables" / "round11_voxel_validation"
QA_METRICS_JSON = R11_DIR / "qa_metrics.json"

WENKAI_MED = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
WENKAI_REG = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"

PAIRS = [
    {
        "out": "compare_01_plaza_fountain.png",
        "title": "对比 1/4 · 风铃喷泉广场与镇长莫里斯 (P0_S01_002)",
        "left": R10_SHOTS_DIR / "01_town_fountain_morris.png",
        "right": R11_DIR / "voxel_01_plaza_fountain.png",
    },
    {
        "out": "compare_02_bakery_dialogue.png",
        "title": "对比 2/4 · 米娅面包杂货铺与礼貌退步对话 (P0_S01_010)",
        "left": R10_SHOTS_DIR / "02_town_bakery_mia_bubble.png",
        "right": R11_DIR / "voxel_02_bakery_dialogue.png",
    },
    {
        "out": "compare_03_north_gate.png",
        "title": "对比 3/4 · 北门石拱汇合巴隆与莉娜 (P0_S02_003)",
        "left": R10_SHOTS_DIR / "04_town_north_gate_party.png",
        "right": R11_DIR / "voxel_03_north_gate.png",
    },
    {
        "out": "compare_04_grassland_battle.png",
        "title": "对比 4/4 · 镇北草原战斗与目标选框 (SELECT_TARGET)",
        "left": R10_SHOTS_DIR / "05_battle_cmd_target.png",
        "right": R11_DIR / "voxel_04_grassland_battle.png",
    },
]

HEADER_LABEL = "左：第十轮 2D 手绘 | 右：第十一轮 精细体素 (0.04m)"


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


def build_pair_image(spec: dict) -> Path:
    left_p: Path = spec["left"]
    right_p: Path = spec["right"]
    out_p = R11_DIR / spec["out"]

    for p in (left_p, right_p):
        if not p.exists():
            raise FileNotFoundError(f"Missing screenshot: {p}")

    tile_w, tile_h = 1280, 720
    pad = 20
    top_bar_h = 74
    canvas_w = tile_w * 2 + pad * 3
    canvas_h = top_bar_h + tile_h + pad * 2

    canvas = Image.new("RGB", (canvas_w, canvas_h), (24, 22, 20))
    draw = ImageDraw.Draw(canvas)

    f_main = load_font(30)
    f_sub = load_font(20)

    draw.rectangle([0, 0, canvas_w, top_bar_h], fill=(34, 28, 24))
    draw.line([(0, top_bar_h - 1), (canvas_w, top_bar_h - 1)], fill=(198, 152, 82), width=2)
    draw.text((pad, 10), HEADER_LABEL, font=f_main, fill=(252, 238, 202))
    draw.text((pad, 44), spec["title"], font=f_sub, fill=(208, 198, 182))

    im_l = Image.open(left_p).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
    im_r = Image.open(right_p).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)

    y_img = top_bar_h + pad
    x_l = pad
    x_r = pad * 2 + tile_w

    draw.rectangle([x_l - 2, y_img - 2, x_l + tile_w + 2, y_img + tile_h + 2], outline=(186, 146, 86), width=2)
    draw.rectangle([x_r - 2, y_img - 2, x_r + tile_w + 2, y_img + tile_h + 2], outline=(96, 184, 154), width=2)
    canvas.paste(im_l, (x_l, y_img))
    canvas.paste(im_r, (x_r, y_img))

    out_p.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_p, "PNG")
    print(f"[SAVED] {out_p.name} ({canvas.width}x{canvas.height})")
    return out_p


def build_grid_overview() -> Path:
    tile_w, tile_h = 960, 540
    pad = 20
    top_bar_h = 88
    row_hdr_h = 36
    row_gap = 14
    footer_h = 44

    canvas_w = tile_w * 2 + pad * 3
    row_block_h = row_hdr_h + tile_h + row_gap
    canvas_h = top_bar_h + len(PAIRS) * row_block_h + footer_h + pad

    canvas = Image.new("RGB", (canvas_w, canvas_h), (20, 21, 25))
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(32)
    f_sub = load_font(20)
    f_row = load_font(20)
    f_foot = load_font(18)

    draw.rectangle([0, 0, canvas_w, top_bar_h], fill=(34, 28, 24))
    draw.line([(0, top_bar_h - 1), (canvas_w, top_bar_h - 1)], fill=(198, 152, 82), width=2)
    draw_centered(draw, (0, 6, canvas_w, 48), HEADER_LABEL, f_title, (252, 238, 202))
    draw_centered(
        draw,
        (0, 48, canvas_w, 82),
        "1920x1080 实机同场景四组对比总览 · 喷泉广场 / 面包杂货铺 / 北门石拱 / 镇北草原战斗",
        f_sub,
        (206, 198, 184),
    )

    cur_y = top_bar_h + 14
    for spec in PAIRS:
        draw.rectangle([pad, cur_y, canvas_w - pad, cur_y + row_hdr_h - 4], fill=(32, 34, 42), outline=(82, 88, 104), width=1)
        draw.text((pad + 12, cur_y + 4), spec["title"], font=f_row, fill=(242, 228, 194))
        img_y = cur_y + row_hdr_h
        im_l = Image.open(spec["left"]).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
        im_r = Image.open(spec["right"]).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
        x_l = pad
        x_r = pad * 2 + tile_w
        draw.rectangle([x_l - 2, img_y - 2, x_l + tile_w + 2, img_y + tile_h + 2], outline=(186, 146, 86), width=2)
        draw.rectangle([x_r - 2, img_y - 2, x_r + tile_w + 2, img_y + tile_h + 2], outline=(96, 184, 154), width=2)
        canvas.paste(im_l, (x_l, img_y))
        canvas.paste(im_r, (x_r, img_y))
        cur_y += row_block_h

    foot_txt = "Round 11 体素验证实测数据待写入 qa_metrics.json"
    if QA_METRICS_JSON.exists():
        try:
            m = json.loads(QA_METRICS_JSON.read_text(encoding="utf-8"))
            t_fps = m.get("town_fps_2_5s", {})
            b_idle = m.get("battle_static_fps", {})
            b_comb = m.get("battle_combat_fps", {})
            foot_txt = (
                f"实机性能汇总 (1920x1080 VSync OFF): 城镇平均 {t_fps.get('avg_fps', 0)} FPS "
                f"(DrawCalls {t_fps.get('draw_calls', 0)}) | "
                f"战斗静态平均 {b_idle.get('avg_fps', 0)} FPS | "
                f"战斗特效平均 {b_comb.get('avg_fps', 0)} FPS | "
                f"状态: {m.get('overall_status', 'N/A')}"
            )
        except Exception:
            pass
    draw.text((pad, cur_y + 6), foot_txt, font=f_foot, fill=(196, 214, 204))

    out_grid = R11_DIR / "compare_all_4_grid.png"
    canvas.save(out_grid, "PNG")
    print(f"[SAVED] {out_grid.name} ({canvas.width}x{canvas.height})")
    return out_grid


def main() -> int:
    try:
        for spec in PAIRS:
            build_pair_image(spec)
        build_grid_overview()
    except FileNotFoundError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
