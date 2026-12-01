#!/usr/bin/env python3
"""Verify 100% glyph coverage for Act 0 Prologue (act0_prologue.json + Prologue UI/CG/title/boss/location strings)
against LXGWWenKaiGB-Regular.ttf and MaShanZheng-Regular.ttf.

Usage:
    python tools/verify_prologue_glyphs.py
    python tools/verify_prologue_glyphs.py --json-out scratch/prologue_glyphs.json
"""

from __future__ import annotations

import argparse
import json
import pathlib
import re
import sys
from typing import Any

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA_PROLOGUE = ROOT / "data" / "dialogue" / "act0_prologue.json"
GODOT_DATA_PROLOGUE = ROOT / "godot_project" / "data" / "dialogue" / "act0_prologue.json"
FONTS_DIR = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui"
WENKAI_TTF = FONTS_DIR / "LXGWWenKaiGB-Regular.ttf"
MSZ_TTF = FONTS_DIR / "MaShanZheng-Regular.ttf"

PROLOGUE_SCRIPT_PATHS = [
    ROOT / "godot_project" / "scripts" / "ui" / "ff9_speech_bubble.gd",
    ROOT / "godot_project" / "scripts" / "ui" / "event_cg_overlay.gd",
    ROOT / "godot_project" / "scripts" / "ui" / "prologue_complete_overlay.gd",
    ROOT / "godot_project" / "scripts" / "ui" / "title_overlay.gd",
    ROOT / "godot_project" / "scripts" / "dialogue" / "dialogue_runner.gd",
    ROOT / "godot_project" / "scripts" / "autoload" / "game_state.gd",
    ROOT / "godot_project" / "scripts" / "town" / "ff9_plaza_controller.gd",
    ROOT / "godot_project" / "scripts" / "town" / "morningwind_town_3d_builder.gd",
    ROOT / "godot_project" / "scripts" / "dungeon" / "d1_old_mill_controller.gd",
    ROOT / "godot_project" / "scripts" / "battle" / "battle_controller.gd",
    ROOT / "godot_project" / "scripts" / "qa" / "r9_scene_verifier.gd",
]

# Explicit Prologue UI, CG, title, boss, key-item, expression, and location strings
PROLOGUE_KNOWN_UI_STRINGS = [
    # Title & completion overlays
    "晨风镇物语",
    "MORNINGWIND CHRONICLES",
    "序章完 · 风车照常运转之日",
    "序章完 • 风车照常运转之日",
    "返回晨风镇",
    "返回标题画面",
    "已解锁事件 CG",
    "关键线索与道具",
    "剧情选择回顾",
    # CG titles
    "防风护符与蜜饼",
    "源初共鸣·晨风合击",
    "坚果岩盐包一击必杀",
    "五管风琴古雕 Orph-...",
    "联邦爆表压力表 4-09",
    "竖井雷矢·北境游骑",
    "[Tab] 隐藏界面欣赏 CG",
    # 8 expression labels
    "普通",
    "微笑",
    "惊讶",
    "生气",
    "悲伤",
    "坚定",
    "思考",
    "窘迫",
    # Boss & battle messages
    "骸化巡林队长",
    "破盾失衡！",
    "骸化巡林队长剑刃黑雾凝聚，准备重劈！",
    "重盾防御",
    "烈风斩",
    "铁卫震击",
    "星辉愈疗",
    "晨风合击",
    # Locations & D1 Old Mill prompts
    "T1 晨风镇(晴昼) · 镇公所广场与米娅面包铺",
    "T1 晨风镇(晴昼) · 北门石阶哨位",
    "T1 晨风镇(晴昼)外围 · 晨风北门草原",
    "D1 北风古磨坊 · 浅层厅堂",
    "D1 北风古磨坊 · 浅层齿轮厅",
    "D1 北风古磨坊 · 竖井口通道",
    # Key items
    "防风护符",
    "软白蜜饼",
    "坚果岩盐蜂蜜包",
    "风琴残雕拓片 Orph-...",
    "联邦爆表压力表 4-09",
    # Dialogue / interaction hints
    "按 [E / 空格] 继续",
    "按 [E / 空格] 结束对话",
    "[W/S] 选择  [E/空格] 确认",
    # Round 9 3D Look-Dev preset toggle & town HUD strings
    "1A 暖阳卡通",
    "1B 微缩箱庭",
    "画风",
    "[V]",
    "晨风镇3D",
    "主广场喷泉",
]

STRING_LITERAL_RE = re.compile(r'"([^"\\]*(?:\\.[^"\\]*)*)"')


def is_cjk(ch: str) -> bool:
    cp = ord(ch)
    return (0x4E00 <= cp <= 0x9FFF) or (0x3400 <= cp <= 0x4DBF) or (0xF900 <= cp <= 0xFAFF)


def is_ascii_printable(ch: str) -> bool:
    cp = ord(ch)
    return 0x21 <= cp <= 0x7E


def collect_dialogue_strings(json_path: pathlib.Path) -> list[str]:
    if not json_path.exists():
        raise FileNotFoundError(f"Missing dialogue file: {json_path}")
    data = json.loads(json_path.read_text(encoding="utf-8"))
    texts: list[str] = [str(data.get("act_title", ""))]
    for sc in data.get("scenes", []):
        texts.append(str(sc.get("location", "")))
        texts.append(str(sc.get("scene_title", "")))
        for node in sc.get("nodes", []):
            texts.append(str(node.get("speaker_name", "")))
            texts.append(str(node.get("text", "")))
            texts.append(str(node.get("expr_label", "")))
            for ch in node.get("choices", []):
                texts.append(str(ch.get("label", "")))
    return [t for t in texts if t]


def collect_gd_ui_strings() -> tuple[list[str], list[str]]:
    """Extract string literals containing CJK from Prologue GDScripts, plus report scripts missing WenKai fallback on MaShanZheng."""
    extracted: list[str] = []
    files_scanned: list[str] = []
    for p in PROLOGUE_SCRIPT_PATHS:
        if not p.exists():
            continue
        files_scanned.append(str(p.relative_to(ROOT).as_posix()))
        for raw_line in p.read_text(encoding="utf-8", errors="ignore").splitlines():
            line = raw_line.split("#", 1)[0]
            if not line.strip():
                continue
            for m in STRING_LITERAL_RE.finditer(line):
                s = m.group(1)
                if s.startswith("res://") or s.startswith("user://"):
                    continue
                if any(is_cjk(c) for c in s):
                    # Strip printf placeholders (%s, %d, %.1f, etc.)
                    cleaned = re.sub(r"%(?:\d+\$)?[+\-#0 ]*\d*(?:\.\d+)?[sdifuxX%]", "", s)
                    extracted.append(cleaned)
    return extracted, files_scanned


def audit_font(
    ttf_path: pathlib.Path,
    chars: list[str],
    raster_check: bool = True,
    fallback_cmap: dict[int, str] | None = None,
) -> dict[str, Any]:
    if not ttf_path.exists():
        raise FileNotFoundError(f"Missing font file: {ttf_path}")
    tt = TTFont(str(ttf_path))
    cmap = tt.getBestCmap() or {}
    glyf = tt["glyf"] if "glyf" in tt else None
    pil_font = ImageFont.truetype(str(ttf_path), 44) if raster_check else None

    missing: list[dict[str, str]] = []
    empty_outline: list[dict[str, str]] = []
    blank_raster: list[dict[str, str]] = []
    fallback_covered: list[dict[str, str]] = []

    for ch in chars:
        cp = ord(ch)
        if cp not in cmap:
            if fallback_cmap is not None and cp in fallback_cmap:
                fallback_covered.append({"char": ch, "codepoint": f"U+{cp:04X}"})
            else:
                missing.append({"char": ch, "codepoint": f"U+{cp:04X}"})
            continue
        if glyf is not None:
            g = glyf[cmap[cp]]
            if g.numberOfContours == 0 and not g.isComposite():
                empty_outline.append({"char": ch, "codepoint": f"U+{cp:04X}"})
                continue
        if pil_font is not None:
            im = Image.new("L", (64, 64), 0)
            ImageDraw.Draw(im).text((6, 6), ch, font=pil_font, fill=255)
            if int(np.max(np.array(im))) < 64:
                blank_raster.append({"char": ch, "codepoint": f"U+{cp:04X}"})

    total = len(chars)
    missing_total = len(missing) + len(empty_outline) + len(blank_raster)
    return {
        "font": ttf_path.name,
        "total_chars_checked": total,
        "covered_native": total - missing_total - len(fallback_covered),
        "fallback_covered_count": len(fallback_covered),
        "fallback_covered": fallback_covered,
        "missing_glyphs": missing_total,
        "missing_cmap": missing,
        "empty_outline": empty_outline,
        "blank_raster": blank_raster,
        "status": "PASS" if missing_total == 0 else "FAIL",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify Prologue Chinese/ASCII glyph coverage")
    parser.add_argument("--json-out", type=pathlib.Path, default=None, help="Optional output path for JSON report")
    args = parser.parse_args()

    dialogue_texts = collect_dialogue_strings(DATA_PROLOGUE)
    godot_mirror_texts = collect_dialogue_strings(GODOT_DATA_PROLOGUE) if GODOT_DATA_PROLOGUE.exists() else []
    gd_texts, gd_files_scanned = collect_gd_ui_strings()

    all_texts = dialogue_texts + godot_mirror_texts + PROLOGUE_KNOWN_UI_STRINGS + gd_texts
    all_nonspace = sorted(set(ch for t in all_texts for ch in t if not ch.isspace()))
    cjk_and_ascii = sorted(set(ch for ch in all_nonspace if is_cjk(ch) or is_ascii_printable(ch)))
    cjk_only = [ch for ch in all_nonspace if is_cjk(ch)]
    ascii_only = [ch for ch in all_nonspace if is_ascii_printable(ch)]
    other_punct = [ch for ch in all_nonspace if not is_cjk(ch) and not is_ascii_printable(ch)]

    wk_tt = TTFont(str(WENKAI_TTF))
    wk_cmap = wk_tt.getBestCmap() or {}

    wenkai_all_audit = audit_font(WENKAI_TTF, all_nonspace, raster_check=True)
    msz_cjk_ascii_audit = audit_font(MSZ_TTF, cjk_and_ascii, raster_check=True)
    msz_all_with_wk_fallback = audit_font(MSZ_TTF, all_nonspace, raster_check=True, fallback_cmap=wk_cmap)

    total_missing = wenkai_all_audit["missing_glyphs"] + msz_cjk_ascii_audit["missing_glyphs"]
    overall_pass = (
        wenkai_all_audit["missing_glyphs"] == 0
        and msz_cjk_ascii_audit["missing_glyphs"] == 0
        and msz_all_with_wk_fallback["missing_glyphs"] == 0
    )

    godot_mirror_matches = None
    if GODOT_DATA_PROLOGUE.exists():
        godot_mirror_matches = (
            DATA_PROLOGUE.read_text(encoding="utf-8") == GODOT_DATA_PROLOGUE.read_text(encoding="utf-8")
        )

    report = {
        "overall_status": "PASS" if overall_pass else "FAIL",
        "missing_glyphs": total_missing,
        "sources": {
            "act0_prologue_json": str(DATA_PROLOGUE.relative_to(ROOT).as_posix()),
            "godot_mirror_exists": GODOT_DATA_PROLOGUE.exists(),
            "godot_mirror_exact_match": godot_mirror_matches,
            "gd_scripts_scanned": gd_files_scanned,
        },
        "char_counts": {
            "total_unique_nonspace": len(all_nonspace),
            "cjk_and_ascii": len(cjk_and_ascii),
            "cjk": len(cjk_only),
            "ascii_printable": len(ascii_only),
            "cjk_and_latin_punctuation": len(other_punct),
        },
        "audits": {
            "lxgw_wenkai_gb_regular_all": wenkai_all_audit,
            "mashanzheng_regular_cjk_ascii": msz_cjk_ascii_audit,
            "mashanzheng_with_wenkai_fallback_all": msz_all_with_wk_fallback,
        },
    }

    payload = json.dumps(report, ensure_ascii=False, indent=2)
    print(payload)
    if args.json_out is not None:
        args.json_out.parent.mkdir(parents=True, exist_ok=True)
        args.json_out.write_text(payload, encoding="utf-8")

    return 0 if overall_pass else 1


if __name__ == "__main__":
    raise SystemExit(main())
