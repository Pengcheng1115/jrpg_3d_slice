#!/usr/bin/env python3
"""Build Round 10 Plan A 2D Visual Comparison & Character Consistency Audit Sheets.

Generates:
  1. deliverables/round10_plan_a_2d/old_3d_vs_new_2d_compare.png
     3x2 side-by-side comparison: Round 9 3D vs Round 10 Plan A 2D
       - Plaza / Fountain & Morris (r9_town_1a_plaza vs 01_town_fountain_morris)
       - Bakery & Mia (r9_town_1a_bakery vs 02_town_bakery_mia_bubble)
       - Grassland Battle (r9_battle_grassland_3d vs 05_battle_cmd_target)
  2. deliverables/round10_plan_a_2d/character_consistency_audit.png
     7x4 consistency audit for Aren, Baron, Lina, Morris, Mia, Wolf, Slime:
       Col 1: Original Portrait / Turn Icon
       Col 2: 2D Cutout Sprite (over split charcoal + warm parchment backdrop to expose fringes)
       Col 3: In-Game 1080p Screenshot Crop (from qa_metrics.json screenshot_crops)
       Col 4: Redrawn Event CG Reference (CG01 / CG02, or Plaza live context for Morris)

Usage:
  python tools/plan_a_2d/build_comparison_sheets.py
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys
from typing import Any

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
R9_RAW_DIR = ROOT / "deliverables" / "round9_3d_prologue" / "raw_captures"
R10_DIR = ROOT / "deliverables" / "round10_plan_a_2d"
R10_SHOTS_DIR = R10_DIR / "screenshots"
METRICS_JSON = R10_DIR / "qa_metrics.json"

ASSETS_DIR = ROOT / "godot_project" / "assets"
PORTRAITS_DIR = ASSETS_DIR / "portraits"
TURN_PORTRAITS_DIR = ASSETS_DIR / "ui_round5" / "portraits_turn"
SPRITES_2D_DIR = ASSETS_DIR / "plan_a_2d" / "sprites"
CG_DIR = ASSETS_DIR / "cg" / "prologue"

WENKAI_FONT = ASSETS_DIR / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
WENKAI_MED_FONT = ASSETS_DIR / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

OUT_COMPARE = R10_DIR / "old_3d_vs_new_2d_compare.png"
OUT_AUDIT = R10_DIR / "character_consistency_audit.png"


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for fp in (WENKAI_MED_FONT, WENKAI_FONT):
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


def contain_fit(im: Image.Image, target_w: int, target_h: int, pad: int = 12) -> Image.Image:
    avail_w = max(16, target_w - pad * 2)
    avail_h = max(16, target_h - pad * 2)
    scale = min(avail_w / max(1, im.width), avail_h / max(1, im.height))
    nw = max(1, int(round(im.width * scale)))
    nh = max(1, int(round(im.height * scale)))
    return im.resize((nw, nh), Image.Resampling.LANCZOS)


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


def build_old_vs_new_compare() -> Path:
    col_headers = [
        ("旧版 Round 9 · 全 3D 箱庭场景", (152, 168, 198), (30, 34, 44), (218, 228, 248)),
        ("新版 Round 10 方案 A · 2D 手绘横版长卷 + 纸片立绘", (224, 174, 88), (44, 34, 20), (255, 236, 186)),
    ]

    rows = [
        (
            "对比一 · 晨风镇主广场喷泉与镇长莫里斯",
            [
                (R9_RAW_DIR / "r9_town_1a_plaza.png", "Round 9 · 暖阳全 3D 广场与 3D 角色模型"),
                (R10_SHOTS_DIR / "01_town_fountain_morris.png", "Round 10 · 2D 手绘长卷喷泉广场 + 纸片人气泡对话"),
            ],
        ),
        (
            "对比二 · 面包杂货铺与少女米娅",
            [
                (R9_RAW_DIR / "r9_town_1a_bakery.png", "Round 9 · 全 3D 面包铺与摊位花草"),
                (R10_SHOTS_DIR / "02_town_bakery_mia_bubble.png", "Round 10 · 2D 手绘面包铺 + 礼貌退步后对话气泡"),
            ],
        ),
        (
            "对比三 · 晨风北门外草原战斗场景",
            [
                (R9_RAW_DIR / "r9_battle_grassland_3d.png", "Round 9 · 全 3D 草原透视战斗"),
                (R10_SHOTS_DIR / "05_battle_cmd_target.png", "Round 10 · 2D 草原舞台 + 纸片站阵 + 头顶选目标高亮"),
            ],
        ),
    ]

    missing = [str(p) for _, items in rows for p, _ in items if not p.exists()]
    if missing:
        raise FileNotFoundError("Missing images for old_3d_vs_new_2d_compare.png:\n  " + "\n  ".join(missing))

    tile_w, tile_h = 960, 540
    pad = 28
    header_h = 104
    col_bar_h = 54
    row_hdr_h = 42
    cap_h = 44
    row_gap = 20

    canvas_w = tile_w * 2 + pad * 3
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
    draw.text((pad, 14), "方案 A 视觉横评 · 旧版 Round 9 全 3D vs 新版 Round 10 2D 手绘横版样板", font=f_title, fill=(248, 232, 192))
    draw.text(
        (pad, 62),
        "1920x1080 实机同场景并排对比 · 主广场喷泉 / 米娅面包铺 / 北门草原战斗",
        font=f_sub,
        fill=(188, 196, 212),
    )

    col_y = header_h + 14
    for c_idx, (c_text, border_c, bg_c, fg_c) in enumerate(col_headers):
        cx = pad + c_idx * (tile_w + pad)
        draw.rectangle([cx, col_y, cx + tile_w, col_y + col_bar_h], fill=bg_c, outline=border_c, width=2)
        draw_centered_text(draw, (cx, col_y, cx + tile_w, col_y + col_bar_h), c_text, f_col, fg_c)

    cur_y = col_y + col_bar_h + 18
    for row_title, items in rows:
        draw.rectangle([pad, cur_y, canvas_w - pad, cur_y + row_hdr_h - 4], fill=(28, 31, 40), outline=(66, 74, 92), width=1)
        draw.text((pad + 14, cur_y + 7), row_title, font=f_row, fill=(236, 224, 196))
        tile_y = cur_y + row_hdr_h
        for c_idx, (img_p, cap) in enumerate(items):
            cx = pad + c_idx * (tile_w + pad)
            border_c = col_headers[c_idx][1]
            paste_tile_card(canvas, draw, img_p, cx, tile_y, tile_w, tile_h, cap, f_cap, border_c, cap_h=cap_h)
        cur_y += row_block_h

    OUT_COMPARE.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUT_COMPARE)
    print(f"[SAVED] {OUT_COMPARE} ({canvas.width}x{canvas.height})")
    return OUT_COMPARE


def _load_screenshot_crops() -> dict[str, Any]:
    if not METRICS_JSON.exists():
        return {}
    try:
        data = json.loads(METRICS_JSON.read_text(encoding="utf-8"))
        crops = data.get("screenshot_crops", {})
        return crops if isinstance(crops, dict) else {}
    except Exception:
        return {}


def _crop_from_shot(shot_path: Path, box: list[int] | None, fallback_box: tuple[int, int, int, int]) -> Image.Image:
    im = Image.open(shot_path).convert("RGB")
    if box and len(box) == 4:
        x0, y0, x1, y1 = [int(v) for v in box]
    else:
        x0, y0, x1, y1 = fallback_box
    x0 = max(0, min(x0, im.width - 16))
    y0 = max(0, min(y0, im.height - 16))
    x1 = max(x0 + 16, min(x1, im.width))
    y1 = max(y0 + 16, min(y1, im.height))
    return im.crop((x0, y0, x1, y1))


def _render_cutout_split_card(sprite_path: Path, w: int, h: int) -> Image.Image:
    """Render 2D sprite over split #181512 dark charcoal / #E6D5B8 warm stone backdrop to expose white or purple fringes."""
    card = Image.new("RGB", (w, h), (24, 21, 18))
    draw = ImageDraw.Draw(card)
    draw.rectangle([w // 2, 0, w, h], fill=(230, 213, 184))
    draw.line([(w // 2, 0), (w // 2, h)], fill=(120, 108, 92), width=1)
    sp = Image.open(sprite_path).convert("RGBA")
    fitted = contain_fit(sp, w, h, pad=14)
    ox = (w - fitted.width) // 2
    oy = (h - fitted.height) // 2
    card.paste(fitted, (ox, oy), fitted)
    return card


def build_character_consistency_audit() -> Path:
    crops_meta = _load_screenshot_crops()

    entries = [
        {
            "id": "aren",
            "label": "艾伦 · Aren",
            "portrait": PORTRAITS_DIR / "aren_0.png",
            "sprite": SPRITES_2D_DIR / "char_aren.png",
            "shot": R10_SHOTS_DIR / "05_battle_cmd_target.png",
            "shot_key": "05_battle_cmd_target",
            "crop_uid": "aren",
            "fallback_box": (1280, 520, 1620, 880),
            "shot_note": "实机战斗 (05 草原站位)",
            "cg": CG_DIR / "cg_p0_02_wind_resonance.png",
            "cg_note": "重绘 CG02 · 源初共鸣 (艾伦风剑)",
        },
        {
            "id": "baron",
            "label": "巴隆 · Baron",
            "portrait": PORTRAITS_DIR / "baron_0.png",
            "sprite": SPRITES_2D_DIR / "char_baron.png",
            "shot": R10_SHOTS_DIR / "05_battle_cmd_target.png",
            "shot_key": "05_battle_cmd_target",
            "crop_uid": "baron",
            "fallback_box": (1160, 440, 1500, 810),
            "shot_note": "实机战斗 (05 前排盾卫)",
            "cg": CG_DIR / "cg_p0_02_wind_resonance.png",
            "cg_note": "重绘 CG02 · 源初共鸣 (巴隆重盾)",
        },
        {
            "id": "lina",
            "label": "莉娜 · Lina",
            "portrait": PORTRAITS_DIR / "lina_0.png",
            "sprite": SPRITES_2D_DIR / "char_lina.png",
            "shot": R10_SHOTS_DIR / "05_battle_cmd_target.png",
            "shot_key": "05_battle_cmd_target",
            "crop_uid": "lina",
            "fallback_box": (1420, 580, 1760, 940),
            "shot_note": "实机战斗 (05 后排魔导)",
            "cg": CG_DIR / "cg_p0_02_wind_resonance.png",
            "cg_note": "重绘 CG02 · 源初共鸣 (莉娜法杖)",
        },
        {
            "id": "morris",
            "label": "镇长莫里斯 · Morris",
            "portrait": PORTRAITS_DIR / "morris_0.png",
            "sprite": SPRITES_2D_DIR / "npc_morris.png",
            "shot": R10_SHOTS_DIR / "01_town_fountain_morris.png",
            "shot_key": "01_town_fountain_morris",
            "crop_uid": "morris",
            "fallback_box": (820, 540, 1180, 940),
            "shot_note": "实机城镇 (01 喷泉广场)",
            "cg": R10_SHOTS_DIR / "01_town_fountain_morris.png",
            "cg_note": "无对应序章CG · 喷泉广场同框全景",
        },
        {
            "id": "mia",
            "label": "面包少女米娅 · Mia",
            "portrait": PORTRAITS_DIR / "mia_0.png",
            "sprite": SPRITES_2D_DIR / "npc_mia.png",
            "shot": R10_SHOTS_DIR / "02_town_bakery_mia_bubble.png",
            "shot_key": "02_town_bakery_mia_bubble",
            "crop_uid": "mia",
            "fallback_box": (880, 540, 1240, 940),
            "shot_note": "实机城镇 (02 面包铺前)",
            "cg": CG_DIR / "cg_p0_01_mia_charm.png",
            "cg_note": "重绘 CG01 · 防风护符与蜜饼",
        },
        {
            "id": "wolf",
            "label": "狂化灰狼 · Wolf",
            "portrait": TURN_PORTRAITS_DIR / "wolf.png",
            "sprite": SPRITES_2D_DIR / "mon_wolf.png",
            "shot": R10_SHOTS_DIR / "05_battle_cmd_target.png",
            "shot_key": "05_battle_cmd_target",
            "crop_uid": "wolf",
            "fallback_box": (260, 580, 560, 880),
            "shot_note": "实机战斗 (05 敌阵中卫)",
            "cg": CG_DIR / "cg_p0_02_wind_resonance.png",
            "cg_note": "重绘 CG02 · 源初共鸣 (敌方灰狼)",
        },
        {
            "id": "slime",
            "label": "草原史莱姆 · Slime",
            "portrait": TURN_PORTRAITS_DIR / "slime.png",
            "sprite": SPRITES_2D_DIR / "mon_slime.png",
            "shot": R10_SHOTS_DIR / "05_battle_cmd_target.png",
            "shot_key": "05_battle_cmd_target",
            "crop_uid": "slime",
            "fallback_box": (420, 540, 700, 810),
            "shot_note": "实机战斗 (05 敌阵史莱姆)",
            "cg": CG_DIR / "cg_p0_02_wind_resonance.png",
            "cg_note": "重绘 CG02 · 源初共鸣 (双芽史莱姆)",
        },
    ]

    missing: list[str] = []
    for e in entries:
        for k in ("portrait", "sprite", "shot", "cg"):
            p = e[k]
            if not p.exists():
                missing.append(f"{e['id']}.{k}: {p}")
    if missing:
        raise FileNotFoundError("Missing images for character_consistency_audit.png:\n  " + "\n  ".join(missing))

    label_col_w = 210
    cell_w = 340
    cg_w = 460
    cell_h = 260
    cap_h = 34
    pad = 22
    header_h = 96
    col_bar_h = 46
    row_gap = 18

    col_widths = [cell_w, cell_w, cell_w, cg_w]
    col_titles = [
        ("1. 原始头像 / 行动条图标", (152, 168, 198)),
        ("2. 2D 抠图全身立绘 (黑/羊皮纸双底)", (118, 214, 168)),
        ("3. 实机 1080p 截图局部", (224, 174, 88)),
        ("4. 重绘事件 CG 对照", (224, 146, 178)),
    ]

    canvas_w = pad + label_col_w + sum(w + pad for w in col_widths)
    row_h = cell_h + cap_h
    canvas_h = header_h + col_bar_h + pad + len(entries) * (row_h + row_gap) + pad

    canvas = Image.new("RGB", (canvas_w, canvas_h), (18, 20, 26))
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(32)
    f_sub = load_font(19)
    f_col = load_font(20)
    f_name = load_font(22)
    f_cap = load_font(16)

    draw.rectangle([0, 0, canvas_w, header_h], fill=(24, 27, 35))
    draw.line([(0, header_h - 1), (canvas_w, header_h - 1)], fill=(78, 86, 102), width=2)
    draw.text((pad, 12), "方案 A 角色视觉一致性审计 · 原始头像 + 抠图立绘 + 实机截图 + 重绘 CG 全对照", font=f_title, fill=(248, 232, 192))
    draw.text(
        (pad, 56),
        "核验项：抠图无白边/紫边/缺损 · 角色与背景比例统一 · 发色服饰与原设及 CG 100% 一致",
        font=f_sub,
        fill=(188, 196, 212),
    )

    col_y = header_h + 12
    cur_x = pad + label_col_w + pad
    for idx, (ctitle, cborder) in enumerate(col_titles):
        cw = col_widths[idx]
        draw.rectangle([cur_x, col_y, cur_x + cw, col_y + col_bar_h], fill=(28, 32, 42), outline=cborder, width=2)
        draw_centered_text(draw, (cur_x, col_y, cur_x + cw, col_y + col_bar_h), ctitle, f_col, (238, 234, 224))
        cur_x += cw + pad

    cur_y = col_y + col_bar_h + 16
    for e in entries:
        # Row label box
        draw.rectangle([pad, cur_y, pad + label_col_w, cur_y + row_h], fill=(26, 29, 38), outline=(72, 80, 98), width=2)
        draw_centered_text(draw, (pad, cur_y, pad + label_col_w, cur_y + row_h), e["label"], f_name, (246, 228, 186))

        cx = pad + label_col_w + pad

        # Col 1: Original portrait
        p_im = Image.open(e["portrait"]).convert("RGBA")
        p_card = Image.new("RGB", (cell_w, cell_h), (34, 32, 30))
        p_fit = contain_fit(p_im, cell_w, cell_h, pad=14)
        p_card.paste(p_fit, ((cell_w - p_fit.width) // 2, (cell_h - p_fit.height) // 2), p_fit)
        draw.rectangle([cx - 2, cur_y - 2, cx + cell_w + 2, cur_y + row_h + 2], fill=(24, 26, 33), outline=col_titles[0][1], width=2)
        canvas.paste(p_card, (cx, cur_y))
        draw.text((cx + 10, cur_y + cell_h + 7), f"原设头像: {e['portrait'].name}", font=f_cap, fill=(215, 222, 234))
        cx += cell_w + pad

        # Col 2: Cutout sprite over split dark/parchment card
        s_card = _render_cutout_split_card(e["sprite"], cell_w, cell_h)
        draw.rectangle([cx - 2, cur_y - 2, cx + cell_w + 2, cur_y + row_h + 2], fill=(24, 26, 33), outline=col_titles[1][1], width=2)
        canvas.paste(s_card, (cx, cur_y))
        draw.text((cx + 10, cur_y + cell_h + 7), f"2D 抠图立绘: {e['sprite'].name}", font=f_cap, fill=(204, 240, 218))
        cx += cell_w + pad

        # Col 3: Live screenshot crop
        shot_crops = crops_meta.get(e["shot_key"], {}) if isinstance(crops_meta, dict) else {}
        box = shot_crops.get(e["crop_uid"]) if isinstance(shot_crops, dict) else None
        crop_im = _crop_from_shot(e["shot"], box, e["fallback_box"])
        crop_fit = contain_fit(crop_im, cell_w, cell_h, pad=4)
        c_card = Image.new("RGB", (cell_w, cell_h), (22, 24, 28))
        c_card.paste(crop_fit, ((cell_w - crop_fit.width) // 2, (cell_h - crop_fit.height) // 2))
        draw.rectangle([cx - 2, cur_y - 2, cx + cell_w + 2, cur_y + row_h + 2], fill=(24, 26, 33), outline=col_titles[2][1], width=2)
        canvas.paste(c_card, (cx, cur_y))
        draw.text((cx + 10, cur_y + cell_h + 7), e["shot_note"], font=f_cap, fill=(246, 224, 174))
        cx += cell_w + pad

        # Col 4: Redrawn CG comparison
        cg_im = Image.open(e["cg"]).convert("RGB")
        cg_fit = contain_fit(cg_im, cg_w, cell_h, pad=4)
        cg_card = Image.new("RGB", (cg_w, cell_h), (20, 22, 26))
        cg_card.paste(cg_fit, ((cg_w - cg_fit.width) // 2, (cell_h - cg_fit.height) // 2))
        draw.rectangle([cx - 2, cur_y - 2, cx + cg_w + 2, cur_y + row_h + 2], fill=(24, 26, 33), outline=col_titles[3][1], width=2)
        canvas.paste(cg_card, (cx, cur_y))
        draw.text((cx + 10, cur_y + cell_h + 7), e["cg_note"], font=f_cap, fill=(244, 206, 222))

        cur_y += row_h + row_gap

    OUT_AUDIT.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUT_AUDIT)
    print(f"[SAVED] {OUT_AUDIT} ({canvas.width}x{canvas.height})")
    return OUT_AUDIT


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Round 10 Plan A 2D comparison & consistency sheets")
    parser.add_argument("--compare-only", action="store_true", help="Only build old_3d_vs_new_2d_compare.png")
    parser.add_argument("--audit-only", action="store_true", help="Only build character_consistency_audit.png")
    args = parser.parse_args()

    try:
        if args.compare_only:
            build_old_vs_new_compare()
        elif args.audit_only:
            build_character_consistency_audit()
        else:
            build_old_vs_new_compare()
            build_character_consistency_audit()
    except FileNotFoundError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
