#!/usr/bin/env python3
"""Compose Task A visual deliverables for Round 21 Windbell Town:
1. player_views_vs_c2_compare.png  - 5-tier third-person player captures vs C2 concepts
2. before_after_topdown_compare.png - identical-projection R20 vs R21 ortho top-down views
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "deliverables" / "round21" / "task_a_visuals"
C2_DIR = ROOT / "deliverables" / "round20_stage1_concepts"
SPEC_PATH = ROOT / "deliverables" / "round21" / "blueprints" / "layout_spec_r21.json"


def find_cjk_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Regular.ttf",
        ROOT / "assets" / "fonts" / "LXGWWenKaiGB-Regular.ttf",
        Path(r"C:\Windows\Fonts\msyh.ttc"),
        Path(r"C:\Windows\Fonts\simhei.ttf"),
    ]
    for p in ROOT.rglob("LXGWWenKai*.ttf"):
        candidates.insert(0, p)
        break
    for p in candidates:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size=size)
            except Exception:
                continue
    return ImageFont.load_default()


def fit_cover_or_contain(img: Image.Image, target_w: int, target_h: int, bg=(26, 22, 18)) -> Image.Image:
    src = img.convert("RGB")
    sw, sh = src.size
    scale = min(target_w / sw, target_h / sh)
    nw, nh = max(1, int(round(sw * scale))), max(1, int(round(sh * scale)))
    resized = src.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (target_w, target_h), bg)
    canvas.paste(resized, ((target_w - nw) // 2, (target_h - nh) // 2))
    return canvas


def load_img_or_stub(path: Path, w: int, h: int, label: str) -> Image.Image:
    if path.exists():
        return fit_cover_or_contain(Image.open(path), w, h)
    stub = Image.new("RGB", (w, h), (60, 28, 28))
    d = ImageDraw.Draw(stub)
    d.text((20, 20), f"MISSING: {label}\n{path.name}", fill=(255, 210, 210))
    return stub


def annotate_badge(img: Image.Image, text: str, font, bg_rgba=(20, 16, 12, 205), fg=(246, 224, 158)) -> Image.Image:
    base = img.convert("RGBA")
    draw = ImageDraw.Draw(base)
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    pad_x, pad_y = 12, 6
    draw.rounded_rectangle([12, 10, 12 + tw + pad_x * 2, 10 + th + pad_y * 2], radius=6, fill=bg_rgba, outline=(216, 182, 106, 230), width=2)
    draw.text((12 + pad_x, 10 + pad_y - 1), text, font=font, fill=fg)
    return base.convert("RGB")


def compose_player_vs_c2() -> Path:
    f_title = find_cjk_font(34)
    f_sub = find_cjk_font(20)
    f_badge = find_cjk_font(18)

    rows = [
        ("0m 河港商业码头", "player_0m_1.png", "player_0m_2.png", "C2_05_section.png", "0m 西码头·拱桥·水车", "0m 东码头商铺与木支架", "C2 竖向剖面与河港参考"),
        ("+12m 七孔桥 & 崖壁城门", "player_12m_1.png", "player_12m_2.png", "C2_04_bridge_entry.png", "+12m 七孔桥直穿城门洞", "+12m 崖壁商道与建筑", "C2_04 入城桥城门概念"),
        ("+12m/0m 瀑布峡谷 & 升降梯", "player_12m_3.png", "player_0m_3.png", "C2_02_cliff_walk.png", "+12m 东望瀑布与机械升降梯", "0m 东码头看栈道廊柱与瀑布口", "C2_02 悬崖栈道与瀑布"),
        ("+24m 风铃镇主广场", "player_24m_1.png", "player_24m_2.png", "C2_03_square.png", "+24m 主广场·喷泉·蓝天风车", "+24m 集市与烘焙坊", "C2_03 主广场概念图"),
        ("+34m 东高台晨曦圣堂", "player_34m_1.png", "player_34m_3.png", "C2_02_cliff_walk.png", "+34m 晨曦圣堂玫瑰花窗", "+34m 圣堂回廊俯瞰广场", "C2_02 高台悬崖建筑参考"),
        ("+46m 山顶观景台全景", "player_46m_1.png", "player_46m_2.png", "C2_01_aerial.png", "+46m 观景台望远镜·群山与巨风车", "+46m 西望七孔长桥·麦田与广场", "C2_01 全城鸟瞰概念图"),
    ]

    tile_w, tile_h = 640, 360
    margin, gap, row_hdr_h, header_h = 26, 18, 38, 92
    canvas_w = margin * 2 + tile_w * 3 + gap * 2
    canvas_h = header_h + len(rows) * (row_hdr_h + tile_h + 18) + margin

    canvas = Image.new("RGB", (canvas_w, canvas_h), (24, 20, 17))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, canvas_w, header_h], fill=(34, 27, 22))
    draw.line([(0, header_h), (canvas_w, header_h)], fill=(214, 176, 98), width=3)
    draw.text((margin, 16), "新晨风镇 Round 21 — 五层实机第三人称玩家视角 vs C2 概念设计图对比", font=f_title, fill=(248, 228, 166))
    draw.text((margin, 58), "全部16栋建筑按 0.04m 原尺寸 (scale=1.0) 零浮空落地，实机第三人称跟随相机 (FOV=56°) 拍摄，无遮罩与UI干扰", font=f_sub, fill=(214, 204, 186))

    y = header_h + 14
    for tier_title, p_a, p_b, c2_name, lbl_a, lbl_b, lbl_c in rows:
        draw.text((margin, y + 4), tier_title, font=f_sub, fill=(242, 208, 128))
        y += row_hdr_h
        img_a = annotate_badge(load_img_or_stub(OUT_DIR / p_a, tile_w, tile_h, p_a), lbl_a, f_badge)
        img_b = annotate_badge(load_img_or_stub(OUT_DIR / p_b, tile_w, tile_h, p_b), lbl_b, f_badge)
        img_c = annotate_badge(load_img_or_stub(C2_DIR / c2_name, tile_w, tile_h, c2_name), lbl_c, f_badge, bg_rgba=(32, 46, 62, 215), fg=(214, 238, 255))
        canvas.paste(img_a, (margin, y))
        canvas.paste(img_b, (margin + tile_w + gap, y))
        canvas.paste(img_c, (margin + (tile_w + gap) * 2, y))
        y += tile_h + 18

    out_path = OUT_DIR / "player_views_vs_c2_compare.png"
    canvas.save(out_path)
    return out_path


def compose_before_after_topdown() -> Path:
    f_title = find_cjk_font(34)
    f_sub = find_cjk_font(20)
    f_badge = find_cjk_font(18)

    metrics = {}
    if SPEC_PATH.exists():
        metrics = json.loads(SPEC_PATH.read_text(encoding="utf-8")).get("validation_summary", {}).get("tier_metrics", {})

    def fmt_m(tk: str, fallback: str) -> str:
        m = metrics.get(tk, {})
        if not m:
            return fallback
        return f"R20净 {m.get('r20_gross_m2', 0):.0f}m2 -> R21净 {m.get('r21_net_walkable_m2', 0):.0f}m2 ({m.get('expansion_net_x', 0):.2f}x)"

    def load_upper_crop(name: str, lbl: str, bg_rgba, fg) -> Image.Image:
        p = OUT_DIR / name
        if not p.exists():
            return annotate_badge(load_img_or_stub(p, tile_w, tile_h, name), lbl, f_badge, bg_rgba=bg_rgba, fg=fg)
        src = Image.open(p).convert("RGB")
        # Identical world crop covering X=[-18..+52], Z=[-64..-22] (px_per_m = 1080 / 132 = 8.1818)
        px_m = 1080.0 / 132.0
        box = (
            int(round(960 + (-18.0 - (-6.0)) * px_m)),
            int(round(540 + (-64.0 - (-4.0)) * px_m)),
            int(round(960 + (52.0 - (-6.0)) * px_m)),
            int(round(540 + (-22.0 - (-4.0)) * px_m)),
        )
        cropped = src.crop(box)
        return annotate_badge(fit_cover_or_contain(cropped, tile_w, tile_h), lbl, f_badge, bg_rgba=bg_rgba, fg=fg)

    pairs = [
        ("全城总览 (All Tiers Orthographic 132m)", "r20_topdown_all.png", "r21_topdown_all.png", "修改前 R20 Stage3 · 总净可走约1446m2", "修改后 R21 扩建版 · 总净可走5147m2 (3.56x)", False),
        ("0m 河港商业码头层 (隔离上层俯视)", "r20_topdown_0m.png", "r21_topdown_0m.png", "修改前 R20 0m", f"修改后 R21 0m · {fmt_m('0m', '2067m2 / 2.71x')}", False),
        ("+12m 崖壁中层与七孔入城桥 (隔离+24m+)", "r20_topdown_12m.png", "r21_topdown_12m.png", "修改前 R20 +12m", f"修改后 R21 +12m · {fmt_m('+12m', '1252m2 / 6.55x')}", False),
        ("+24m 主广场核心商业层", "r20_topdown_24m.png", "r21_topdown_24m.png", "修改前 R20 +24m", f"修改后 R21 +24m · {fmt_m('+24m', '1338m2 / 3.04x')}", False),
        ("+34m 圣堂高台 & +46m 山顶平台 (北部高区局部同比例放大)", "r20_topdown_all.png", "r21_topdown_all.png", f"修改前 R20 +34m({metrics.get('+34m',{}).get('r20_gross_m2',0):.0f}m2) & +46m({metrics.get('+46m',{}).get('r20_gross_m2',0):.0f}m2)", f"修改后 R21 +34m({metrics.get('+34m',{}).get('r21_net_walkable_m2',0):.0f}m2·{metrics.get('+34m',{}).get('expansion_net_x',0):.2f}x) & +46m({metrics.get('+46m',{}).get('r21_net_walkable_m2',0):.0f}m2·{metrics.get('+46m',{}).get('expansion_net_x',0):.2f}x)", True),
    ]

    tile_w, tile_h = 880, 495
    margin, gap, row_hdr_h, header_h = 28, 22, 36, 94
    canvas_w = margin * 2 + tile_w * 2 + gap
    canvas_h = header_h + len(pairs) * (row_hdr_h + tile_h + 18) + margin

    canvas = Image.new("RGB", (canvas_w, canvas_h), (24, 20, 17))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, canvas_w, header_h], fill=(34, 27, 22))
    draw.line([(0, header_h), (canvas_w, header_h)], fill=(214, 176, 98), width=3)
    draw.text((margin, 16), "新晨风镇 修改前 (Round 20) vs 修改后 (Round 21) 同比例正交正俯视尺寸对比", font=f_title, fill=(248, 228, 166))
    draw.text((margin, 58), "相同正交相机参数 (Ortho Size = 132.0m, 中心(-6, -4), 16:9)；右侧右下角比例尺标注 20m 真实长度", font=f_sub, fill=(214, 204, 186))

    # Exact scale bar length: full frame tile_h / 132.0 * 20.0; crop frame 42m tall -> min(tile_w/70m, tile_h/42m)
    scale_full_20m = int(round(tile_h / 132.0 * 20.0))
    scale_crop_20m = int(round(min(tile_w / 70.0, tile_h / 42.0) * 20.0))

    y = header_h + 14
    for row_title, left_name, right_name, lbl_l, lbl_r, is_crop in pairs:
        draw.text((margin, y + 4), row_title, font=f_sub, fill=(242, 208, 128))
        y += row_hdr_h
        if is_crop:
            img_l = load_upper_crop(left_name, lbl_l, (42, 34, 30, 215), (246, 224, 158))
            img_r = load_upper_crop(right_name, lbl_r, (22, 48, 34, 215), (196, 250, 210))
            bar_px = scale_crop_20m
        else:
            img_l = annotate_badge(load_img_or_stub(OUT_DIR / left_name, tile_w, tile_h, left_name), lbl_l, f_badge, bg_rgba=(42, 34, 30, 215))
            img_r = annotate_badge(load_img_or_stub(OUT_DIR / right_name, tile_w, tile_h, right_name), lbl_r, f_badge, bg_rgba=(22, 48, 34, 215), fg=(196, 250, 210))
            bar_px = scale_full_20m

        # Draw crisp 20m ortho scale bar on bottom-right of each tile
        for tile in (img_l, img_r):
            td = ImageDraw.Draw(tile)
            bx1 = tile_w - 22
            bx0 = bx1 - bar_px
            by = tile_h - 24
            td.rectangle([bx0 - 8, by - 22, bx1 + 8, by + 10], fill=(18, 16, 14))
            td.line([(bx0, by), (bx1, by)], fill=(250, 224, 140), width=4)
            td.line([(bx0, by - 6), (bx0, by + 4)], fill=(250, 224, 140), width=3)
            td.line([(bx1, by - 6), (bx1, by + 4)], fill=(250, 224, 140), width=3)
            td.text((bx0 + 4, by - 21), "20 m", font=f_badge, fill=(250, 224, 140))

        canvas.paste(img_l, (margin, y))
        canvas.paste(img_r, (margin + tile_w + gap, y))
        y += tile_h + 18

    out_path = OUT_DIR / "before_after_topdown_compare.png"
    canvas.save(out_path)
    return out_path


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    p1 = compose_player_vs_c2()
    p2 = compose_before_after_topdown()
    print(f"Composed:\n  {p1}\n  {p2}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
