#!/usr/bin/env python3
"""Verify 100% glyph coverage for c5_ui_style_a_hud.gd against LXGWWenKaiGB-Medium.ttf,
LXGWWenKaiGB-Regular.ttf, and Bitter-Bold.ttf, and verify all 13 Style A UI textures.
"""

from __future__ import annotations

import json
import pathlib
import re
import sys
from typing import Any

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
HUD_SCRIPT = ROOT / "godot_project" / "scripts" / "round22_polish" / "c5_ui_style_a_hud.gd"
FONTS_DIR = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui"
WENKAI_MED = FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"
WENKAI_REG = FONTS_DIR / "LXGWWenKaiGB-Regular.ttf"
BITTER_BOLD = FONTS_DIR / "Bitter-Bold.ttf"
TEX_DIR = ROOT / "godot_project" / "assets" / "round22_ui"
SHEET_PATH = ROOT / "deliverables" / "round22" / "ui_style_a" / "ui_textures_sheet.png"

EXPECTED_TEXTURES = {
    "parchment_banner_scroll.png": (360, 88),
    "oak_parchment_panel_9p.png": (256, 256),
    "oak_portrait_frame_9p.png": (256, 256),
    "walnut_pill_ears_9p.png": (280, 64),
    "walnut_tab_folded_9p.png": (256, 64),
    "elevator_row_active_9p.png": (256, 60),
    "minimap_oak_bezel.png": (512, 512),
    "minimap_plaza_parchment.png": (512, 512),
    "icon_windbell.png": (64, 64),
    "icon_gold_coin.png": (64, 64),
    "bar_track_9p.png": (128, 28),
    "bar_hp_fill_9p.png": (128, 28),
    "bar_mp_fill_9p.png": (128, 28),
}

STRING_LITERAL_RE = re.compile(r'"([^"\\]*(?:\\.[^"\\]*)*)"')

EXTRA_RUNTIME_TEXTS = [
    "晨风镇 · 黄金主广场  +24m",
    "晨风镇 · 河港下城  0m",
    "晨风镇 · 崖壁中城  +12m",
    "晨风镇 · 圣堂高台  +34m",
    "晨风镇 · 巨风车顶层  +46m",
    "晨风镇 · 晨风酒馆 1F",
    "晨风镇 · 晨风酒馆 2F",
    "升降梯楼层",
    "+24m 台地主城（当前）",
    "+12m 崖壁中城",
    "0m 河港下城",
    "[E] 对话 / 调查",
    "[E] 进入 晨风酒馆与旅馆",
    "镇长 莫里斯",
    "欢迎来到晨风镇，今天广场的风真暖和！",
    "想游览上下城区，乘升降梯就能轻松直达。",
    "[H] 按键帮助 ▶",
    "[H] 收起帮助 ▼",
    "[B] 行囊 / 装备",
    "320G HP 180/180 MP 45/45",
    "WASD 移动 / Shift 冲刺 / Space 跳跃 / 右键或 Q·R 转视角 / E 交互 / B 行囊 / 1-5 切层 / H 收起帮助",
]


def is_cjk_or_cjk_punct(ch: str) -> bool:
    cp = ord(ch)
    return (
        (0x4E00 <= cp <= 0x9FFF)
        or (0x3400 <= cp <= 0x4DBF)
        or (0xF900 <= cp <= 0xFAFF)
        or (0x3000 <= cp <= 0x303F)
        or (0xFF00 <= cp <= 0xFFEF)
        or ch in "·▶▼—…"
    )


def extract_strings_from_gd(gd_path: pathlib.Path) -> tuple[list[str], list[str]]:
    if not gd_path.exists():
        raise FileNotFoundError(f"Missing GDScript: {gd_path}")
    all_literals: list[str] = []
    cjk_literals: list[str] = []
    for raw_line in gd_path.read_text(encoding="utf-8").splitlines():
        code = raw_line.split("#", 1)[0]
        if not code.strip():
            continue
        for m in STRING_LITERAL_RE.finditer(code):
            s = m.group(1)
            if s.startswith("res://") or s.startswith("user://") or s.startswith("&"):
                continue
            cleaned = re.sub(r"%(?:\d+\$)?[+\-#0 ]*\d*(?:\.\d+)?[sdifuxX%]", "", s)
            all_literals.append(cleaned)
            if any(is_cjk_or_cjk_punct(ch) for ch in cleaned):
                cjk_literals.append(cleaned)
    return all_literals, cjk_literals


def check_font_chars(ttf_path: pathlib.Path, chars: list[str]) -> dict[str, Any]:
    tt = TTFont(str(ttf_path))
    cmap = tt.getBestCmap() or {}
    glyf = tt["glyf"] if "glyf" in tt else None
    pil_font = ImageFont.truetype(str(ttf_path), 44)

    missing: list[dict[str, str]] = []
    empty_outline: list[dict[str, str]] = []
    blank_raster: list[dict[str, str]] = []

    for ch in chars:
        cp = ord(ch)
        if cp not in cmap:
            missing.append({"char": ch, "codepoint": f"U+{cp:04X}"})
            continue
        if glyf is not None:
            g = glyf[cmap[cp]]
            if g.numberOfContours == 0 and not g.isComposite():
                empty_outline.append({"char": ch, "codepoint": f"U+{cp:04X}"})
                continue
        im = Image.new("L", (64, 64), 0)
        ImageDraw.Draw(im).text((6, 6), ch, font=pil_font, fill=255)
        if int(np.max(np.array(im))) < 40:
            blank_raster.append({"char": ch, "codepoint": f"U+{cp:04X}"})

    miss_cnt = len(missing) + len(empty_outline) + len(blank_raster)
    return {
        "font": ttf_path.name,
        "checked_chars": len(chars),
        "missing_count": miss_cnt,
        "missing_cmap": missing,
        "empty_outline": empty_outline,
        "blank_raster": blank_raster,
        "status": "PASS" if miss_cnt == 0 else "FAIL",
    }


def check_textures() -> dict[str, Any]:
    problems: list[str] = []
    details: dict[str, Any] = {}
    for fname, exp_size in EXPECTED_TEXTURES.items():
        p = TEX_DIR / fname
        if not p.exists():
            problems.append(f"missing:{fname}")
            continue
        im = Image.open(p)
        details[fname] = {"size": list(im.size), "mode": im.mode}
        if im.size != exp_size:
            problems.append(f"size_mismatch:{fname}:{im.size}!={exp_size}")
        if im.mode != "RGBA":
            problems.append(f"mode_mismatch:{fname}:{im.mode}!=RGBA")
    sheet_ok = SHEET_PATH.exists() and SHEET_PATH.stat().st_size > 10000
    if not sheet_ok:
        problems.append(f"missing_or_empty_sheet:{SHEET_PATH}")
    return {
        "textures_checked": len(EXPECTED_TEXTURES),
        "sheet_exists": sheet_ok,
        "problems": problems,
        "details": details,
        "status": "PASS" if not problems else "FAIL",
    }


def main() -> int:
    all_literals, cjk_literals = extract_strings_from_gd(HUD_SCRIPT)
    combined = cjk_literals + EXTRA_RUNTIME_TEXTS
    unique_cjk_and_punct = sorted(set(ch for s in combined for ch in s if not ch.isspace() and not ch.isascii()))
    unique_all_nonspace = sorted(set(ch for s in combined for ch in s if not ch.isspace()))

    wenkai_med_cjk = check_font_chars(WENKAI_MED, unique_cjk_and_punct)
    wenkai_med_all = check_font_chars(WENKAI_MED, unique_all_nonspace)
    wenkai_reg_all = check_font_chars(WENKAI_REG, unique_all_nonspace)

    numeric_chars = sorted(set("0123456789+-/.%mGNESW:[] "))
    numeric_nonspace = [c for c in numeric_chars if not c.isspace()]
    bitter_num = check_font_chars(BITTER_BOLD, numeric_nonspace)

    tex_audit = check_textures()

    overall_ok = (
        wenkai_med_cjk["missing_count"] == 0
        and wenkai_med_all["missing_count"] == 0
        and wenkai_reg_all["missing_count"] == 0
        and bitter_num["missing_count"] == 0
        and tex_audit["status"] == "PASS"
    )

    report = {
        "overall_status": "PASS" if overall_ok else "FAIL",
        "hud_script": str(HUD_SCRIPT.relative_to(ROOT).as_posix()),
        "cjk_string_literals_found": len(cjk_literals),
        "unique_cjk_chars_checked": len(unique_cjk_and_punct),
        "unique_all_chars_checked": len(unique_all_nonspace),
        "audits": {
            "lxgw_wenkai_medium_cjk": wenkai_med_cjk,
            "lxgw_wenkai_medium_all": wenkai_med_all,
            "lxgw_wenkai_regular_all": wenkai_reg_all,
            "bitter_bold_numeric": bitter_num,
            "textures": tex_audit,
        },
    }
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if overall_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
