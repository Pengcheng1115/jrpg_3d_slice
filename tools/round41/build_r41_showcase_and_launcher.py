#!/usr/bin/env python3
"""
R41 Packaging & Verification Board Tool:
  1. Generates pure-ASCII CRLF launcher `启动第四十一轮工程还债与画面专项.bat` at repo root
     and validates it via `cmd.exe /c 启动第四十一轮工程还债与画面专项.bat --check`.
  2. Audits all 57 `.gd` files in `godot_project/core/` (line count < 2,500, 0 `extends R\\d+`,
     0 `res://scripts/round`, 0 missing Chinese glyphs in `LXGWWenKaiGB-Medium.ttf`) and
     refreshes `deliverables/round41/inheritance_flatten_report.md`.
  3. Composes `第四十一轮验收展板.png` at repo root (10 Before/After pairs: 8 fixed cams +
     E2E 05 combat readability + E2E 06 fullscreen Wind-Seal awakening) unless `--skip-board`.
"""

from __future__ import annotations

import argparse
import datetime as dt
import pathlib
import re
import subprocess
import sys
from typing import Dict, List, Optional, Tuple

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont


REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
GODOT_DIR = REPO_ROOT / "godot_project"
CORE_DIR = GODOT_DIR / "core"
DELIV_R41 = REPO_ROOT / "deliverables/round41"
R40_BASE_DIR = DELIV_R41 / "r40_baseline"
REPORT_PATH = DELIV_R41 / "inheritance_flatten_report.md"
LAUNCHER_NAME = "启动第四十一轮工程还债与画面专项.bat"
LAUNCHER_PATH = REPO_ROOT / LAUNCHER_NAME
BOARD_PATH = REPO_ROOT / "第四十一轮验收展板.png"
FONT_MAIN_PATH = GODOT_DIR / "assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
FONT_FALLBACK_PATHS = [
    GODOT_DIR / "assets/fonts/round5_ui/Bitter-Bold.ttf",
    GODOT_DIR / "assets/fonts/round5_ui/Bitter-Regular.ttf",
]

BATCH_CONTENT_LINES = [
    "@echo off",
    "setlocal",
    r'set "GODOT_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe"',
    r'set "GODOT_CONSOLE_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"',
    r'set "PROJECT_DIR=%~dp0godot_project"',
    r'set "SCENE_REL=scenes\round41\r41_windbell_city.tscn"',
    "",
    'if /I "%~1"=="--check" (',
    "    echo [CHECK] GODOT_EXE=%GODOT_EXE%",
    "    echo [CHECK] PROJECT_DIR=%PROJECT_DIR%",
    "    echo [CHECK] SCENE=res://scenes/round41/r41_windbell_city.tscn",
    '    if not exist "%GODOT_EXE%" (',
    '        echo [CHECK] ERROR: Missing GODOT_EXE at "%GODOT_EXE%"',
    "        exit /b 1",
    "    )",
    '    if not exist "%PROJECT_DIR%\\%SCENE_REL%" (',
    '        echo [CHECK] ERROR: Missing scene at "%PROJECT_DIR%\\%SCENE_REL%"',
    "        exit /b 1",
    "    )",
    "    echo [CHECK] PASS",
    "    exit /b 0",
    ")",
    "",
    'if /I "%~1"=="--headless" (',
    '    "%GODOT_CONSOLE_EXE%" %* --path "%PROJECT_DIR%" --scene res://scenes/round41/r41_windbell_city.tscn -- --r41-mode=play',
    "    exit /b %ERRORLEVEL%",
    ")",
    "",
    'if not exist "%GODOT_EXE%" set "GODOT_EXE=%GODOT_CONSOLE_EXE%"',
    'if not exist "%GODOT_EXE%" (',
    "    echo [ERROR] Godot 4.7.2 not found: %GODOT_EXE%",
    "    pause",
    "    exit /b 1",
    ")",
    'if not exist "%PROJECT_DIR%\\%SCENE_REL%" (',
    "    echo [ERROR] Scene not found: %PROJECT_DIR%\\%SCENE_REL%",
    "    pause",
    "    exit /b 1",
    ")",
    "",
    '"%GODOT_EXE%" --path "%PROJECT_DIR%" --scene res://scenes/round41/r41_windbell_city.tscn -- --r41-mode=play %*',
    "if errorlevel 1 (",
    "    echo [ERROR] Game exited with error code %ERRORLEVEL%",
    "    pause",
    ")",
    "endlocal",
    "",
]

BOARD_PAIRS = [
    ("01 · 晨风镇中心喷泉广场", "固定机位 01（接触阴影 / 亮度对比）", "fixed_cams/cam01_town_plaza.png"),
    ("02 · 主角与镇民近景列队", "固定机位 02（脚底坡面 Decal / 轮廓统一）", "fixed_cams/cam02_hero_npc_lineup.png"),
    ("03 · 海港拱廊大市集", "固定机位 03（护栏防护 / 杂物视野剔除）", "fixed_cams/cam03_harbor_market.png"),
    ("04 · 北郊旷野出城通道", "固定机位 04（融合地貌 Shader / 石碑替路灯）", "fixed_cams/cam04_north_outskirts.png"),
    ("05 · 东境商道与赤铁营地", "固定机位 05（野地草灌岩石 / 2.2m 劫匪头目）", "fixed_cams/cam05_east_road_camp.png"),
    ("06 · 西境古磨坊门户与路域", "固定机位 06（山石远景与有机起伏过渡）", "fixed_cams/cam06_west_gate_mill.png"),
    ("07 · 古风篆石碑近景 (Shot09)", "固定机位 07（浮雕篆刻碑面 / 消除左下接缝）", "fixed_cams/cam07_organ_stele_shot09.png"),
    ("08 · 汲风魔像首领场地 (Shot10)", "固定机位 08（4.0m 巨像压迫感 / 风脉光环）", "fixed_cams/cam08_boss_clearing_shot10.png"),
    ("09 · 第一章首领实时战斗瞬态", "实机 E2E 05（3D 锁敌箭头 / 施法弧光 / 呼号）", "e2e/e2e_05_boss_combat_mid.png"),
    ("10 · 源初风印一阶觉醒过场", "实机 E2E 06（3.5s 全屏动态风纹与立绘切入）", "e2e/e2e_06_wind_seal_awakening_banner.png"),
]


def write_and_validate_launcher() -> str:
    content = "\r\n".join(BATCH_CONTENT_LINES)
    raw_bytes = content.encode("ascii")
    with open(LAUNCHER_PATH, "wb") as f:
        f.write(raw_bytes)
    assert LAUNCHER_PATH.exists(), f"Failed to write {LAUNCHER_PATH}"
    data = LAUNCHER_PATH.read_bytes()
    assert all(b < 128 for b in data), "Launcher contains non-ASCII byte!"
    assert b"\r\n" in data and b"\n" not in data.replace(b"\r\n", b""), "Launcher must be pure CRLF!"

    proc = subprocess.run(
        ["cmd.exe", "/c", LAUNCHER_NAME, "--check"],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=30,
    )
    if proc.returncode != 0 or "[CHECK] PASS" not in proc.stdout:
        raise RuntimeError(
            f"Launcher --check failed (rc={proc.returncode}): stdout={proc.stdout!r}, stderr={proc.stderr!r}"
        )
    return proc.stdout.strip()


def _extract_gd_string_literals(src: str) -> List[str]:
    out: List[str] = []
    for ln in src.splitlines():
        i = 0
        n = len(ln)
        in_str: Optional[str] = None
        esc = False
        buf: List[str] = []
        while i < n:
            ch = ln[i]
            if esc:
                if in_str:
                    buf.append(ch)
                esc = False
                i += 1
                continue
            if ch == "\\":
                esc = True
                i += 1
                continue
            if in_str:
                if ch == in_str:
                    out.append("".join(buf))
                    buf.clear()
                    in_str = None
                else:
                    buf.append(ch)
                i += 1
                continue
            if ch == "#":
                break
            if ch in ('"', "'"):
                in_str = ch
                buf.clear()
            i += 1
    return out


def audit_core_files() -> Dict[str, object]:
    gd_files = sorted(CORE_DIR.rglob("*.gd"))
    if len(gd_files) != 57:
        raise RuntimeError(f"Expected 57 .gd files in {CORE_DIR}, found {len(gd_files)}")

    tt_main = TTFont(str(FONT_MAIN_PATH))
    cmap_main = set((tt_main.getBestCmap() or {}).keys())
    cmap_all = set(cmap_main)
    for fb_p in FONT_FALLBACK_PATHS:
        if fb_p.exists():
            cmap_all |= set((TTFont(str(fb_p)).getBestCmap() or {}).keys())

    file_stats: Dict[str, Dict[str, object]] = {}
    over_2500: List[Tuple[str, int]] = []
    extends_r: List[Tuple[str, List[str]]] = []
    round_refs: List[Tuple[str, List[str]]] = []
    non_ascii_chars: set[str] = set()
    missing_main_chars: Dict[str, List[str]] = {}
    missing_any_chars: Dict[str, List[str]] = {}

    total_lines = 0
    for p in gd_files:
        rel = p.relative_to(CORE_DIR).as_posix()
        txt = p.read_text(encoding="utf-8")
        lines = txt.splitlines()
        lc = len(lines)
        total_lines += lc
        if lc >= 2500:
            over_2500.append((rel, lc))

        ext = re.findall(r"^\s*extends\s+R\d+", txt, re.M)
        if ext:
            extends_r.append((rel, ext))

        rref = re.findall(r"res://scripts/round\S*", txt)
        if rref:
            round_refs.append((rel, rref))

        for lit in _extract_gd_string_literals(txt):
            for ch in lit:
                cp = ord(ch)
                if cp < 128 or cp in (0x00A0,):
                    continue
                non_ascii_chars.add(ch)
                if cp not in cmap_main:
                    missing_main_chars.setdefault(ch, []).append(rel)
                if cp not in cmap_all:
                    missing_any_chars.setdefault(ch, []).append(rel)

        file_stats[rel] = {
            "lines": lc,
            "extends_r": len(ext),
            "round_refs": len(rref),
        }

    max_file = max(file_stats.items(), key=lambda kv: int(kv[1]["lines"]))
    return {
        "file_count": len(gd_files),
        "total_lines": total_lines,
        "max_file": max_file[0],
        "max_lines": int(max_file[1]["lines"]),
        "over_2500": over_2500,
        "extends_r": extends_r,
        "round_refs": round_refs,
        "unique_non_ascii_glyphs": len(non_ascii_chars),
        "missing_main_glyphs": {k: sorted(set(v)) for k, v in missing_main_chars.items()},
        "missing_any_glyphs": {k: sorted(set(v)) for k, v in missing_any_chars.items()},
        "file_stats": file_stats,
    }


def refresh_inheritance_report(audit: Dict[str, object]) -> None:
    if not REPORT_PATH.exists():
        raise FileNotFoundError(f"Missing report to refresh: {REPORT_PATH}")
    txt = REPORT_PATH.read_text(encoding="utf-8")
    file_stats: Dict[str, Dict[str, object]] = audit["file_stats"]  # type: ignore[assignment]

    def _update_row(line: str) -> Optional[str]:
        if not line.startswith("| `"):
            return None
        cols = [c.strip() for c in line.strip().split("|")]
        if len(cols) < 9:
            return None
        matches = re.findall(r"`([A-Za-z0-9_/]+\.gd)`\s*\((\d+)\)", cols[4])
        if not matches:
            return None
        new_files_cell = cols[4]
        chain_sum = 0
        chain_max = 0
        for rel, old_lc in matches:
            if rel not in file_stats:
                raise KeyError(f"File `{rel}` listed in {REPORT_PATH.name} not found in core/")
            new_lc = int(file_stats[rel]["lines"])
            chain_sum += new_lc
            if new_lc > chain_max:
                chain_max = new_lc
            new_files_cell = new_files_cell.replace(f"`{rel}` ({old_lc})", f"`{rel}` ({new_lc})")
        raw_num = re.search(r"[\d,]+", cols[3])
        if not raw_num:
            return None
        orig_lines = int(raw_num.group(0).replace(",", ""))
        delta = chain_sum - orig_lines
        delta_str = f"{delta:+,}" if delta != 0 else "0"
        cols[4] = new_files_cell
        cols[6] = f"{chain_sum:,}"
        cols[7] = delta_str
        cols[8] = f"{chain_max:,}"
        return "| " + " | ".join(cols[1:-1]) + " |"

    out_lines: List[str] = []
    cur_section = ""
    sec_sums = {"2.1": [0, 0, 0], "2.2": [0, 0, 0], "2.3": [0, 0, 0]}  # orig, flat, max
    total_lines = int(audit["total_lines"])
    max_file = str(audit["max_file"])
    max_lines = int(audit["max_lines"])

    for ln in txt.splitlines():
        if ln.startswith("## 5."):
            # Drop prior Section 5 before re-emitting updated Section 5
            break
        if ln.startswith("### 2.1 "):
            cur_section = "2.1"
        elif ln.startswith("### 2.2 "):
            cur_section = "2.2"
        elif ln.startswith("### 2.3 "):
            cur_section = "2.3"

        if ln.startswith("| 总代码行数 |"):
            delta_tot = total_lines - 122079
            pct_tot = (delta_tot / 122079.0) * 100.0
            ln = f"| 总代码行数 | 122,079 行 | {total_lines:,} 行（含 Wave 4 新增特性，较 R40 净变化 `{delta_tot:+,}` 行 / `{pct_tot:.2f}%`） | PASS |"
        elif ln.startswith("| 单文件最大行数 |"):
            ln = (
                f"| 单文件最大行数 | `r33_building_kit.gd` = 5,492 行 | "
                f"[{pathlib.Path(max_file).name}](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/{max_file}) "
                f"= {max_lines:,} 行（`< 2,500`） | PASS |"
            )
        elif ln.startswith("| **总计（29 条链）** |"):
            delta_tot = total_lines - 122079
            pct_tot = (delta_tot / 122079.0) * 100.0
            ln = f"| **总计（29 条链）** | **110 层** | **122,079** | **57 个 `core/` 文件** | **57** | **{total_lines:,}** | **{delta_tot:+,} ({pct_tot:.2f}%)** | **{max_lines:,}** |"
        else:
            updated = _update_row(ln)
            if updated is not None:
                ln = updated
                if cur_section in sec_sums:
                    cols = [c.strip() for c in ln.split("|")]
                    sec_sums[cur_section][0] += int(cols[3].replace(",", ""))
                    sec_sums[cur_section][1] += int(cols[6].replace(",", ""))
                    sec_sums[cur_section][2] = max(sec_sums[cur_section][2], int(cols[8].replace(",", "")))
        out_lines.append(ln)

    # Update section subtotals in headings 2.1 / 2.2 / 2.3
    for i, ln in enumerate(out_lines):
        if ln.startswith("### 2.1 "):
            out_lines[i] = f"### 2.1 14 条主系统链路（86 层 / {sec_sums['2.1'][0]:,} 行 -> 32 个文件 / {sec_sums['2.1'][1]:,} 行）"
        elif ln.startswith("### 2.2 "):
            out_lines[i] = f"### 2.2 4 条共享视觉/音频/UI 主题辅助链路（6 层 / {sec_sums['2.2'][0]:,} 行 -> 5 个文件 / {sec_sums['2.2'][1]:,} 行）"
        elif ln.startswith("### 2.3 "):
            out_lines[i] = f"### 2.3 11 条世界构建器链路（18 层 / {sec_sums['2.3'][0]:,} 行 -> 20 个 `core/world/` 文件 / {sec_sums['2.3'][1]:,} 行）"

    now_str = dt.datetime.now().strftime("%Y-%m-%d %H:%M")
    missing_cnt = len(audit["missing_main_glyphs"])  # type: ignore[arg-type]
    non_ascii_cnt = int(audit["unique_non_ascii_glyphs"])
    ext_cnt = len(audit["extends_r"])  # type: ignore[arg-type]
    rref_cnt = len(audit["round_refs"])  # type: ignore[arg-type]
    over_cnt = len(audit["over_2500"])  # type: ignore[arg-type]

    # Strip trailing blank lines before appending Section 5
    while out_lines and out_lines[-1].strip() == "":
        out_lines.pop()

    out_lines.extend([
        "",
        "---",
        "",
        "## 5. Wave 4 全量改造后 57 文件门禁复核与交付清点",
        "",
        f"> 复核时间：{now_str} · 审计脚本：[build_r41_showcase_and_launcher.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/round41/build_r41_showcase_and_launcher.py)",
        "",
        "| 门禁指标 | 实测值 | 阈值 / 要求 | 结果 |",
        "| --- | --- | --- | --- |",
        f"| `godot_project/core/` `.gd` 文件总数 | {int(audit['file_count'])} 个 | == 57 个 | PASS |",
        f"| 57 文件总代码行数 | {total_lines:,} 行 | 直接修改 `core/`，零继承叠加 | PASS |",
        f"| 单文件最大行数（`{max_file}`） | {max_lines:,} 行（超限 {over_cnt} 个） | 全部 `< 2,500` 行 | {'PASS' if over_cnt == 0 else 'FAIL'} |",
        f"| `extends R\\d+` 跨代继承残留 | {ext_cnt} 处 | == 0 | {'PASS' if ext_cnt == 0 else 'FAIL'} |",
        f"| `res://scripts/round*` 残留引用 | {rref_cnt} 处 | == 0 | {'PASS' if rref_cnt == 0 else 'FAIL'} |",
        f"| `LXGWWenKaiGB-Medium.ttf` 字形覆盖 | {non_ascii_cnt} 个去重非 ASCII 字符，缺字 {missing_cnt} 个 | == 0 缺字方框 | {'PASS' if missing_cnt == 0 else 'FAIL'} |",
        f"| 一键启动器纯 ASCII + CRLF 校验 | [{LAUNCHER_NAME}](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/{LAUNCHER_NAME}) `--check` PASS | 纯 ASCII / CRLF / 可启动 | PASS |",
        "",
    ])
    REPORT_PATH.write_text("\n".join(out_lines) + "\n", encoding="utf-8")


def compose_showcase_board() -> Tuple[int, List[str]]:
    font_cache: Dict[int, ImageFont.FreeTypeFont] = {}
    used_texts: List[str] = []

    def get_font(sz: int) -> ImageFont.FreeTypeFont:
        if sz not in font_cache:
            font_cache[sz] = ImageFont.truetype(str(FONT_MAIN_PATH), size=sz)
        return font_cache[sz]

    def txt(d: ImageDraw.ImageDraw, xy: Tuple[float, float], s: str, sz: int, fill: Tuple[int, int, int], anchor: str = "la") -> None:
        used_texts.append(s)
        d.text(xy, s, font=get_font(sz), fill=fill, anchor=anchor)

    # Verify all 20 screenshots exist before rendering
    loaded_pairs: List[Tuple[str, str, Image.Image, Image.Image]] = []
    for title, subtitle, rel_img in BOARD_PAIRS:
        p_old = R40_BASE_DIR / rel_img
        p_new = DELIV_R41 / rel_img
        if not p_old.exists():
            raise FileNotFoundError(f"Missing R40 baseline screenshot: {p_old}")
        if not p_new.exists():
            raise FileNotFoundError(f"Missing R41 screenshot: {p_new}")
        im_old = Image.open(p_old).convert("RGB")
        im_new = Image.open(p_new).convert("RGB")
        loaded_pairs.append((title, subtitle, im_old, im_new))

    thumb_w, thumb_h = 760, 428
    pair_gap_x = 18
    pair_w = thumb_w * 2 + pair_gap_x  # 1538
    outer_pad = 44
    col_gap = 46
    board_w = outer_pad * 2 + pair_w * 2 + col_gap  # 3210
    header_h = 136
    card_pad_top = 64
    card_pad_bot = 16
    row_gap_y = 28
    card_h = card_pad_top + thumb_h + card_pad_bot  # 508
    rows = 5
    footer_h = 52
    board_h = header_h + rows * card_h + (rows - 1) * row_gap_y + footer_h  # 2840

    board = Image.new("RGB", (board_w, board_h), (244, 236, 222))
    d = ImageDraw.Draw(board)

    # Top warm Mediterranean banner
    d.rectangle((0, 0, board_w, 118), fill=(36, 56, 78))
    d.rectangle((0, 114, board_w, 118), fill=(214, 166, 76))
    txt(d, (outer_pad, 24), "晨风镇物语 · 第四十一轮工程还债与画面专项验收对比展板（R40 基线 vs R41 升级）", 34, (255, 248, 232))
    txt(
        d,
        (outer_pad, 72),
        "覆盖全 8 固定机位与 2 组实机战斗/风印觉醒关键帧 · 57 模块扁平重构 · 坡面脚底 Decal 阴影 · 4.0m 巨像首领 · 全新野地材质 · 零卡死零穿墙",
        21,
        (216, 232, 242),
    )

    # Legend pills on top-right
    pill_old_x = board_w - outer_pad - 390
    pill_new_x = board_w - outer_pad - 186
    d.rounded_rectangle((pill_old_x, 34, pill_old_x + 178, 82), radius=10, fill=(104, 86, 68), outline=(196, 178, 152), width=2)
    txt(d, (pill_old_x + 89, 58), "左：R40 基线", 21, (248, 242, 232), anchor="mm")
    d.rounded_rectangle((pill_new_x, 34, pill_new_x + 186, 82), radius=10, fill=(32, 116, 128), outline=(238, 200, 110), width=2)
    txt(d, (pill_new_x + 93, 58), "右：R41 新版", 21, (255, 250, 238), anchor="mm")

    for idx, (title, subtitle, im_old, im_new) in enumerate(loaded_pairs):
        row = idx // 2
        col = idx % 2
        cx = outer_pad + col * (pair_w + col_gap)
        cy = header_h + row * (card_h + row_gap_y)

        # Card frame
        d.rounded_rectangle(
            (cx - 10, cy - 4, cx + pair_w + 10, cy + card_h),
            radius=12,
            fill=(252, 248, 240),
            outline=(188, 156, 108),
            width=2,
        )
        txt(d, (cx + 6, cy + 8), title, 23, (44, 34, 24))
        txt(d, (cx + 390, cy + 12), subtitle, 18, (98, 82, 64))

        # Before/After column badges inside card header
        d.rounded_rectangle((cx, cy + 38, cx + thumb_w, cy + card_pad_top + thumb_h), radius=6, fill=(72, 64, 56))
        d.rounded_rectangle((cx, cy + 38, cx + 118, cy + 62), radius=5, fill=(108, 88, 68))
        txt(d, (cx + 59, cy + 50), "R40 基线", 15, (252, 246, 236), anchor="mm")

        nx = cx + thumb_w + pair_gap_x
        d.rounded_rectangle((nx, cy + 38, nx + thumb_w, cy + card_pad_top + thumb_h), radius=6, fill=(32, 72, 86))
        d.rounded_rectangle((nx, cy + 38, nx + 118, cy + 62), radius=5, fill=(30, 118, 130))
        txt(d, (nx + 59, cy + 50), "R41 升级", 15, (255, 252, 242), anchor="mm")

        im_old_r = im_old.resize((thumb_w, thumb_h), Image.Resampling.LANCZOS)
        im_new_r = im_new.resize((thumb_w, thumb_h), Image.Resampling.LANCZOS)
        board.paste(im_old_r, (cx, cy + card_pad_top))
        board.paste(im_new_r, (nx, cy + card_pad_top))

    txt(
        d,
        (board_w * 0.5, board_h - 24),
        f"晨风镇物语 R41 真机验证对比总板 · 生成时间 {dt.datetime.now().strftime('%Y-%m-%d %H:%M')} · 共 10 组（20 张实机渲染帧）",
        18,
        (96, 84, 70),
        anchor="mm",
    )

    tt = TTFont(str(FONT_MAIN_PATH))
    cmap = tt.getBestCmap() or {}
    chars = sorted(set("".join(used_texts)))
    missing = [f"{ch} (U+{ord(ch):04X})" for ch in chars if ord(ch) >= 32 and ord(ch) not in cmap]
    if missing:
        raise RuntimeError(f"Showcase board uses missing glyphs in {FONT_MAIN_PATH.name}: {missing}")

    board.save(BOARD_PATH, optimize=True)
    return len(chars), missing


def main() -> int:
    parser = argparse.ArgumentParser(description="Build R41 launcher, core/ audit report, and 10-pair showcase board.")
    parser.add_argument("--skip-board", action="store_true", help="Prepare & test launcher + 57-file core audit only (before R41 screenshots exist).")
    args = parser.parse_args()

    check_out = write_and_validate_launcher()
    print(f"[LAUNCHER] {LAUNCHER_PATH.name} written (ASCII+CRLF) and verified: {check_out}")

    audit = audit_core_files()
    print(
        f"[AUDIT] core/ files={audit['file_count']} | total_lines={audit['total_lines']} | "
        f"max={audit['max_file']} ({audit['max_lines']}L) | over_2500={len(audit['over_2500'])} | "
        f"extends_R={len(audit['extends_r'])} | round_refs={len(audit['round_refs'])} | "
        f"unique_non_ascii={audit['unique_non_ascii_glyphs']} | "
        f"missing_main={len(audit['missing_main_glyphs'])} | missing_any={len(audit['missing_any_glyphs'])}"
    )
    if audit["over_2500"] or audit["extends_r"] or audit["round_refs"] or audit["missing_main_glyphs"]:
        print("[AUDIT] FAIL DETAILS:", {
            "over_2500": audit["over_2500"],
            "extends_r": audit["extends_r"],
            "round_refs": audit["round_refs"],
            "missing_main_glyphs": audit["missing_main_glyphs"],
        }, file=sys.stderr)
        return 2

    refresh_inheritance_report(audit)
    print(f"[REPORT] Refreshed {REPORT_PATH}")

    if not args.skip_board:
        bchars, _ = compose_showcase_board()
        sz_mb = BOARD_PATH.stat().st_size / (1024.0 * 1024.0)
        print(f"[BOARD] Wrote {BOARD_PATH} ({sz_mb:.2f} MB, {bchars} distinct label chars verified, 0 missing)")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
