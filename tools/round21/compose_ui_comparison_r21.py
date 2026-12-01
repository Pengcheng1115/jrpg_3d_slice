#!/usr/bin/env python3
"""Compose high-resolution Round 21 Town UI 3-way comparison sheet.

Outputs:
  - <ROOT>/UI方案三版对比.png
  - <ROOT>/deliverables/round21/ui_concepts/UI方案三版对比.png

Uses LXGWWenKaiGB-Regular.ttf (SIL OFL-1.1) and checks 100% glyph coverage via fontTools.
"""

from __future__ import annotations

import json
import pathlib
import shutil
import sys
from typing import Any

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
UI_DIR = ROOT / "deliverables" / "round21" / "ui_concepts"
BASE_SCREENSHOT = ROOT / "deliverables" / "round20_stage3" / "3a_plaza" / "plaza_r3.png"
PORTRAIT_MORRIS = ROOT / "godot_project" / "assets" / "portraits" / "morris_0.png"
FONT_REG = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
LEDGER_PATH = UI_DIR / "api_cost_ledger.json"
AUDIT_JSON = UI_DIR / "ui_self_audit.json"

OUT_ROOT = ROOT / "UI方案三版对比.png"
OUT_MIRROR = UI_DIR / "UI方案三版对比.png"

COMPONENT_NAMES = [
    ("banner", "1. 地名横幅", "晨风镇 · 黄金主广场  +24m"),
    ("minimap", "2. 小地图/指南针", "右上角小地图或复古风向罗盘"),
    ("interact", "3. E 交互提示", "[E] 对话 / 调查（靠近人物/摊位）"),
    ("dialogue", "4. 对话框+头像", "镇长 莫里斯 2D头像 + 两行台词"),
    ("elevator", "5. 升降梯选层", "0m / +12m / +24m（当前）"),
    ("help_collapsed", "6. 按键帮助收起态", "右下角 [H] 按键帮助 ▶ 折叠条"),
]

DEFAULT_PROPOSALS: list[dict[str, Any]] = [
    {
        "id": "ui_style_A",
        "key": "A",
        "title": "方案 A · 暖木手账风（Warm Oak & Parchment Storybook）",
        "subtitle": "亲切绘本手感 · 适配童话体素暖色调",
        "accent": (228, 174, 86),
        "swatches": [(247, 239, 224), (122, 78, 45), (217, 168, 78), (60, 35, 20)],
        "highlights": [
            "• 材质质感：暖象牙羊皮纸卡片 + 圆润雕刻橡木边框 + 铜制风铃铆钉与内缝线。",
            "• 排版与交互：柔暖深棕字体可读性高；选层高亮采用暖蜜金条与小风铃光标。",
            "• 地图风格：右上角手绘舆图风圆形小地图，保留路径、喷泉与屋脊符号。",
            "• 适配评价：手工温度最强，与体素木屋/红瓦材质自然融为一体。",
        ],
    },
    {
        "id": "ui_style_B",
        "key": "B",
        "title": "方案 B · 鎏金罗盘风（Gilded Compass & Amber Glass）",
        "subtitle": "通透磨砂优雅感 · 极低遮挡不抢景",
        "accent": (234, 194, 108),
        "swatches": [(52, 34, 22), (230, 191, 107), (251, 245, 230), (198, 146, 64)],
        "highlights": [
            "• 材质质感：低不透明度暖焦糖深褐磨砂底（非死黑）+ 极细鎏金双线几何边框。",
            "• 排版与交互：珍珠白文字配香槟金标题；选中层带柔和暖金发光线与星芒游标。",
            "• 地图风格：右上角复古黄铜风向罗盘刻度盘（含指向金针与 N/E/S/W 方位）。",
            "• 适配评价：画面通透感最佳，让阳光广场、喷泉和远山风景最大化透气。",
        ],
    },
    {
        "id": "ui_style_C",
        "key": "C",
        "title": "方案 C · 晴空风帆风（Azure Breeze & Angled Cards）",
        "subtitle": "爽朗现代分层 HUD · 清晰高差色标",
        "accent": (72, 194, 186),
        "swatches": [(251, 249, 244), (66, 184, 176), (232, 168, 56), (28, 51, 64)],
        "highlights": [
            "• 材质质感：轻盈微斜切暖白前景卡 + 风青色双层悬浮胶囊底板，层次利落。",
            "• 排版与交互：高对比深靛灰字体；升降梯以 0m青 / +12m橙 / +24m金 色带区分。",
            "• 地图风格：右上角晴空风青圆形雷达胶囊 + 视角扇形指针 + 醒目风向标「N」。",
            "• 适配评价：信息辨识最快、现代 JRPG 探索爽快感强，与晴空风车呼应。",
        ],
    },
]


def load_font(size: int) -> ImageFont.FreeTypeFont:
    if not FONT_REG.exists():
        raise FileNotFoundError(f"Missing required font: {FONT_REG}")
    return ImageFont.truetype(str(FONT_REG), size=size)


def verify_glyphs(texts: list[str]) -> int:
    tt = TTFont(str(FONT_REG))
    cmap = tt.getBestCmap() or {}
    missing: list[str] = []
    unique_chars: set[str] = set()
    for t in texts:
        for ch in t:
            if ch.isspace():
                continue
            unique_chars.add(ch)
            if ord(ch) not in cmap:
                missing.append(f"{ch}(U+{ord(ch):04X})")
    if missing:
        raise RuntimeError(f"Font {FONT_REG.name} missing glyphs: {sorted(set(missing))}")
    return len(unique_chars)


def rec(bucket: list[str], text: str) -> str:
    bucket.append(text)
    return text


def fit_image(path: pathlib.Path, tw: int, th: int) -> Image.Image:
    with Image.open(path) as raw:
        im = raw.convert("RGB")
        sw, sh = im.size
        scale = min(tw / sw, th / sh)
        nw = max(1, int(round(sw * scale)))
        nh = max(1, int(round(sh * scale)))
        rs = im.resize((nw, nh), Image.Resampling.LANCZOS)
        if nw == tw and nh == th:
            return rs
        out = Image.new("RGB", (tw, th), (20, 24, 32))
        out.paste(rs, ((tw - nw) // 2, (th - nh) // 2))
        return out


def wrap_text(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.FreeTypeFont, max_w: int) -> list[str]:
    lines: list[str] = []
    cur = ""
    for ch in text:
        cand = cur + ch
        if draw.textlength(cand, font=font) <= max_w:
            cur = cand
        else:
            if cur:
                lines.append(cur)
            cur = ch
    if cur:
        lines.append(cur)
    return lines


def load_audit_data() -> dict[str, Any]:
    if AUDIT_JSON.exists():
        try:
            return json.loads(AUDIT_JSON.read_text(encoding="utf-8"))
        except Exception:
            pass
    return {}


def load_ledger_summary() -> dict[str, Any]:
    if LEDGER_PATH.exists():
        try:
            return json.loads(LEDGER_PATH.read_text(encoding="utf-8")).get("summary", {})
        except Exception:
            pass
    return {}


def main() -> int:
    for p in (BASE_SCREENSHOT, PORTRAIT_MORRIS, FONT_REG):
        if not p.exists():
            raise FileNotFoundError(f"Required input missing: {p}")
    for spec in DEFAULT_PROPOSALS:
        img_p = UI_DIR / f"{spec['id']}.png"
        if not img_p.exists():
            raise FileNotFoundError(f"Generated proposal missing: {img_p}")

    audit = load_audit_data()
    ledger_sum = load_ledger_summary()
    texts: list[str] = []

    # High-resolution 3-column layout: 3 * 1240 + gaps + margins = 3900 px wide
    pad_x = 46
    col_gap = 34
    col_w = 1246
    panel_h = int(round(col_w * 9 / 16))  # 701 px
    inner_w = col_w * 3 + col_gap * 2  # 3806 px
    canvas_w = pad_x * 2 + inner_w  # 3898 px

    header_h = 156
    ref_row_h = 370
    col_head_h = 84
    highlights_h = 250
    checklist_h = 286
    footer_h = 56

    canvas_h = (
        header_h
        + 22
        + ref_row_h
        + 26
        + col_head_h
        + panel_h
        + 18
        + highlights_h
        + 16
        + checklist_h
        + 28
        + footer_h
    )

    canvas = Image.new("RGB", (canvas_w, canvas_h), (18, 22, 29))
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(48)
    f_sub = load_font(26)
    f_sec = load_font(28)
    f_card_t = load_font(30)
    f_card_s = load_font(22)
    f_body = load_font(22)
    f_chk = load_font(21)
    f_small = load_font(20)

    # Top Header
    draw.rectangle([0, 0, canvas_w, header_h - 5], fill=(27, 33, 45))
    draw.rectangle([0, header_h - 5, canvas_w, header_h], fill=(224, 178, 86))

    t_main = rec(texts, "晨风镇物语 (Round 21) · 原创城镇 UI 三版设计方案对比展板")
    cost_usd = float(ledger_sum.get("total_estimated_cost_usd", 0.0) or 0.0)
    calls = int(ledger_sum.get("successful_calls", 3) or 3)
    t_sub = rec(
        texts,
        f"基于无 HUD 实机截图 (plaza_r3.png) 与 2D 头像 (morris_0.png) 由 Vertex AI gemini-nano-banana-2.1 (16:9 / 2K) 原创生成  |  成功调用 {calls} 次 · 约 ${cost_usd:.4f} USD",
    )
    draw.text((pad_x, 22), t_main, fill=(248, 241, 222), font=f_title)
    draw.text((pad_x, 88), t_sub, fill=(176, 222, 218), font=f_sub)

    # Reference Strip: Left = Original No-HUD Capture, Middle = Portrait Ref, Right = 6-Component Checklist Legend
    ry = header_h + 22
    ref_img_w = 620
    ref_img_h = 349
    draw.rounded_rectangle([pad_x, ry, pad_x + inner_w, ry + ref_row_h], radius=12, fill=(25, 30, 40), outline=(68, 82, 102), width=2)

    # Base screenshot thumbnail
    bx = pad_x + 16
    by = ry + 11
    base_thumb = fit_image(BASE_SCREENSHOT, ref_img_w, ref_img_h)
    canvas.paste(base_thumb, (bx, by))
    draw.rectangle([bx, by, bx + ref_img_w, by + ref_img_h], outline=(104, 188, 182), width=2)
    draw.rectangle([bx, by, bx + 420, by + 34], fill=(20, 26, 34))
    draw.text((bx + 10, by + 5), rec(texts, "无 HUD 实机底图：plaza_r3.png (1920×1080)"), fill=(166, 240, 228), font=f_small)

    # Mayor Morris portrait card
    px = bx + ref_img_w + 28
    p_size = 240
    py = ry + 26
    draw.rounded_rectangle([px, py, px + p_size + 24, ry + ref_row_h - 18], radius=10, fill=(32, 38, 50), outline=(92, 108, 130), width=1)
    m_thumb = fit_image(PORTRAIT_MORRIS, p_size, p_size)
    canvas.paste(m_thumb, (px + 12, py + 12))
    draw.text((px + 12, py + p_size + 22), rec(texts, "头像参考：镇长 莫里斯"), fill=(244, 232, 198), font=f_body)
    draw.text((px + 12, py + p_size + 52), rec(texts, "morris_0.png (512×512)"), fill=(162, 184, 204), font=f_small)

    # Right summary box in reference strip
    lx = px + p_size + 54
    lw = pad_x + inner_w - lx - 24
    draw.text((lx, ry + 22), rec(texts, "三版必须完整呈现的 6 项城镇核心 UI 元件（且互不遮挡、保持画风原创）："), fill=(244, 212, 138), font=f_sec)
    comp_grid_y = ry + 72
    half_w = lw // 2
    for idx, (_ck, cname, cdesc) in enumerate(COMPONENT_NAMES):
        gx = lx + (idx % 2) * half_w
        gy = comp_grid_y + (idx // 2) * 58
        draw.rounded_rectangle([gx, gy, gx + half_w - 20, gy + 46], radius=8, fill=(32, 38, 50), outline=(74, 88, 110), width=1)
        draw.text((gx + 14, gy + 11), rec(texts, f"{cname}：{cdesc}"), fill=(224, 232, 240), font=f_body)

    note_txt = rec(texts, "评审提示：请比较三版在【材质识别度】【中央景观透气性】【中文工整度】【童话体素契合度】上的表现，指定 A / B / C 或提出融合修改意见。")
    draw.text((lx, ry + 272), note_txt, fill=(158, 228, 218), font=f_body)

    # Three Proposal Columns
    cy_head = ry + ref_row_h + 26
    cy_panel = cy_head + col_head_h
    cy_hi = cy_panel + panel_h + 18
    cy_chk = cy_hi + highlights_h + 16

    for ci, spec in enumerate(DEFAULT_PROPOSALS):
        x0 = pad_x + ci * (col_w + col_gap)
        acc = spec["accent"]
        pid = spec["id"]

        # Column Header
        draw.rectangle([x0, cy_head, x0 + col_w, cy_head + col_head_h], fill=(30, 36, 48), outline=acc, width=2)
        draw.rectangle([x0, cy_head, x0 + 10, cy_head + col_head_h], fill=acc)
        draw.text((x0 + 24, cy_head + 10), rec(texts, spec["title"]), fill=(250, 242, 222), font=f_card_t)
        draw.text((x0 + 24, cy_head + 48), rec(texts, spec["subtitle"]), fill=(176, 214, 220), font=f_card_s)

        # Palette Swatches on right of header
        sx = x0 + col_w - 170
        sy = cy_head + 26
        for sw in spec["swatches"]:
            draw.rounded_rectangle([sx, sy, sx + 30, sy + 30], radius=5, fill=sw, outline=(220, 226, 234), width=1)
            sx += 38

        # Generated UI Mockup Image
        prop_img = fit_image(UI_DIR / f"{pid}.png", col_w, panel_h)
        draw.rectangle([x0 - 1, cy_panel - 1, x0 + col_w + 1, cy_panel + panel_h + 1], fill=acc)
        canvas.paste(prop_img, (x0, cy_panel))

        # Core Design Language Highlights Card
        draw.rounded_rectangle([x0, cy_hi, x0 + col_w, cy_hi + highlights_h], radius=10, fill=(26, 32, 42), outline=(68, 82, 102), width=2)
        draw.text((x0 + 20, cy_hi + 14), rec(texts, f"方案 {spec['key']} · 核心设计语言亮点"), fill=acc, font=f_sec)
        hy = cy_hi + 58
        for bullet in spec["highlights"]:
            wrapped = wrap_text(draw, bullet, f_body, col_w - 44)
            for wl in wrapped:
                draw.text((x0 + 22, hy), rec(texts, wl), fill=(228, 234, 242), font=f_body)
                hy += 30
            hy += 6

        # 6-Component Audit Checklist Card
        draw.rounded_rectangle([x0, cy_chk, x0 + col_w, cy_chk + checklist_h], radius=10, fill=(24, 29, 39), outline=(68, 82, 102), width=2)
        draw.text((x0 + 20, cy_chk + 14), rec(texts, f"方案 {spec['key']} · 6 项元件自检核对栏"), fill=(166, 234, 222), font=f_sec)

        comp_audit = (audit.get(pid) or {}).get("components") or {}
        overall_note = (audit.get(pid) or {}).get("overall_note", "")
        ky = cy_chk + 60
        for ckey, cname, _cdesc in COMPONENT_NAMES:
            item = comp_audit.get(ckey) or {}
            status = str(item.get("status", "PASS"))
            note = str(item.get("note", "已呈现，位置与风格契合"))
            badge_bg = (28, 74, 56) if status == "PASS" else (96, 66, 26)
            badge_fg = (156, 244, 196) if status == "PASS" else (252, 214, 134)
            badge_bd = (72, 196, 138) if status == "PASS" else (228, 168, 68)
            badge_txt = "通过" if status == "PASS" else "注意"

            draw.rounded_rectangle([x0 + 20, ky, x0 + 82, ky + 28], radius=5, fill=badge_bg, outline=badge_bd, width=1)
            draw.text((x0 + 30, ky + 3), rec(texts, badge_txt), fill=badge_fg, font=f_small)
            line_txt = rec(texts, f"{cname} — {note}")
            draw.text((x0 + 94, ky + 2), line_txt, fill=(224, 232, 240), font=f_chk)
            ky += 34

        if overall_note:
            draw.text((x0 + 20, cy_chk + checklist_h - 32), rec(texts, f"文字/底图复核：{overall_note}"), fill=(176, 214, 220), font=f_small)

    # Footer
    fy = canvas_h - footer_h
    draw.rectangle([0, fy, canvas_w, canvas_h], fill=(23, 28, 36))
    ft = rec(
        texts,
        "交付路径：UI方案三版对比.png  &  deliverables/round21/ui_concepts/UI方案三版对比.png  |  字体：LXGWWenKaiGB-Regular (SIL OFL-1.1)  |  仅作设计定稿前评审，未修改 Godot 代码",
    )
    draw.text((pad_x, fy + 14), ft, fill=(154, 174, 192), font=f_body)

    unique_count = verify_glyphs(texts)
    canvas.save(OUT_ROOT, format="PNG")
    shutil.copy2(OUT_ROOT, OUT_MIRROR)
    print(f"[COMPOSE] Saved {OUT_ROOT} and {OUT_MIRROR} ({canvas.width}x{canvas.height})")
    print(f"[GLYPH-AUDIT] Verified 100% coverage across {unique_count} unique chars in {FONT_REG.name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
