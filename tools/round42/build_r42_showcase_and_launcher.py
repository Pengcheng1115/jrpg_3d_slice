#!/usr/bin/env python3
"""Round 42 Showcase Board & Launcher Builder.

1. Generates pure-ASCII CRLF launcher `启动第四十二轮UI换皮与野外精修.bat` at repo root
   (pointing to `res://scenes/round41/r41_windbell_city.tscn`) and validates it with `--check`.
2. When `deliverables/round42/` screenshots exist (or unless `--skip-board`), composes
   `第四十二轮验收展板.png` at repo root comparing R41 vs R42 side-by-side across:
     - `cam01`..`cam08` (8 canonical fixed cameras)
     - `e2e_04`..`e2e_07` (Boss combat start/mid, Wind Seal awakening, Equip tab)
     - Live R42 Dialogue / Shop / Items / Combat 4-screen UI showcase strip
   rendered with `LXGWWenKaiGB-Medium.ttf` and verified 0 missing glyphs.
"""

from __future__ import annotations

import argparse
import datetime as dt
import pathlib
import subprocess
from typing import Dict, List, Tuple

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
GODOT_DIR = REPO_ROOT / "godot_project"
DELIV_R41 = REPO_ROOT / "deliverables" / "round41"
DELIV_R42 = REPO_ROOT / "deliverables" / "round42"
LAUNCHER_NAME = "启动第四十二轮UI换皮与野外精修.bat"
LAUNCHER_PATH = REPO_ROOT / LAUNCHER_NAME
BOARD_PATH = REPO_ROOT / "第四十二轮验收展板.png"
FONT_MAIN_PATH = GODOT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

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

BOARD_PAIRS: List[Tuple[str, str, str]] = [
    ("01 · 晨风镇喷泉广场", "固定机位 01（太阳阴影统一 / 砖缝柔化）", "fixed_cams/cam01_town_plaza.png"),
    ("02 · 主角与镇民近景", "固定机位 02（喷泉水波 / 顶冠石雕 / 描边方案2）", "fixed_cams/cam02_hero_npc_lineup.png"),
    ("03 · 海港拱廊大市集", "固定机位 03（长栈桥防闪烁 / 晴日氛围）", "fixed_cams/cam03_harbor_market.png"),
    ("04 · 北郊旷野出城通道", "固定机位 04（门楼完整取景 / 草地起伏与多树种）", "fixed_cams/cam04_north_outskirts.png"),
    ("05 · 东境商道与营地篝火", "固定机位 05（原木接地 / 像素篝火与暖光 / 远景分层）", "fixed_cams/cam05_east_road_camp.png"),
    ("06 · 西境古磨坊门户", "固定机位 06（像素岩山远景 / 自然松柏群落）", "fixed_cams/cam06_west_gate_mill.png"),
    ("07 · 五管风琴古碑 (Shot09)", "固定机位 07（无接缝地砖 / 蚀刻铜管 / 风脉灵光）", "fixed_cams/cam07_organ_stele_shot09.png"),
    ("08 · 汲风魔像决战广场 (Shot10)", "固定机位 08（英雄对峙距离 / 风坛石柱与法阵）", "fixed_cams/cam08_boss_clearing_shot10.png"),
    ("09 · 首领战斗开局 (E2E 04)", "实机 E2E 04（顶条瘦身防遮脸 / 浅光手札战斗 HUD）", "e2e/e2e_04_boss_combat_start.png"),
    ("10 · 首领受击中盘 (E2E 05)", "实机 E2E 05（Boss 头部露空 / 深描边跳字对比度）", "e2e/e2e_05_boss_combat_mid.png"),
    ("11 · 风印一阶觉醒 (E2E 06)", "实机 E2E 06（战意凌厉艾伦立绘 / 暗金觉醒横幅）", "e2e/e2e_06_wind_seal_awakening_banner.png"),
    ("12 · 养成装备页签 (E2E 07)", "实机 E2E 07（晴日浅光手札 / 排版重构 / 武器独立图标）", "e2e/e2e_07_equip_tab_icons.png"),
]

LIVE_UI_STRIP: List[Tuple[str, str, str]] = [
    ("实机对话界面 · 晴日浅光手札", "居中宽幅手札对白框 · 镇长莫里斯 (e2e_11)", "e2e/e2e_11_dialogue_ui.png"),
    ("实机商店界面 · 海港拱廊市集", "双键精简卡片 · 紧凑属性对比条 (e2e_12)", "e2e/e2e_12_shop_ui.png"),
    ("实机行囊道具 · 干粮盒左下收束", "行囊双列减负 · 晴日浅光主次页签 (e2e_13)", "e2e/e2e_13_items_tab_ui.png"),
    ("实机探索+战斗四屏统一收口", "无深海军蓝割裂 · 零调试词零缺字 (e2e_04)", "e2e/e2e_04_boss_combat_start.png"),
]


def write_and_validate_launcher() -> str:
    content = "\r\n".join(BATCH_CONTENT_LINES)
    raw_bytes = content.encode("ascii")
    with open(LAUNCHER_PATH, "wb") as f:
        f.write(raw_bytes)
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

    loaded_pairs: List[Tuple[str, str, Image.Image, Image.Image]] = []
    for title, subtitle, rel_img in BOARD_PAIRS:
        p_old = DELIV_R41 / rel_img
        p_new = DELIV_R42 / rel_img
        if not p_old.exists():
            raise FileNotFoundError(f"Missing R41 baseline screenshot: {p_old}")
        if not p_new.exists():
            raise FileNotFoundError(f"Missing R42 screenshot: {p_new}")
        loaded_pairs.append((title, subtitle, Image.open(p_old).convert("RGB"), Image.open(p_new).convert("RGB")))

    loaded_ui: List[Tuple[str, str, Image.Image]] = []
    for title, subtitle, rel_img in LIVE_UI_STRIP:
        p_ui = DELIV_R42 / rel_img
        if not p_ui.exists():
            raise FileNotFoundError(f"Missing R42 live UI screenshot: {p_ui}")
        loaded_ui.append((title, subtitle, Image.open(p_ui).convert("RGB")))

    thumb_w, thumb_h = 760, 428
    pair_gap_x = 18
    pair_w = thumb_w * 2 + pair_gap_x  # 1538
    outer_pad = 44
    col_gap = 46
    board_w = outer_pad * 2 + pair_w * 2 + col_gap  # 3210
    header_h = 136
    card_pad_top = 64
    card_pad_bot = 16
    row_gap_y = 26
    card_h = card_pad_top + thumb_h + card_pad_bot  # 508
    rows = 6

    ui_section_header_h = 68
    ui_gap_x = 24
    ui_card_w = (board_w - outer_pad * 2 - ui_gap_x * 3) // 4  # 762
    ui_thumb_w = ui_card_w - 20
    ui_thumb_h = int(round(ui_thumb_w * 9.0 / 16.0))
    ui_card_h = 62 + ui_thumb_h + 16
    footer_h = 56

    pairs_total_h = rows * card_h + (rows - 1) * row_gap_y
    ui_section_top = header_h + pairs_total_h + 26
    board_h = ui_section_top + ui_section_header_h + ui_card_h + footer_h

    board = Image.new("RGB", (board_w, board_h), (249, 243, 231))
    d = ImageDraw.Draw(board)

    # Top warm sunlit parchment + sea-celadon accent banner
    d.rectangle((0, 0, board_w, 118), fill=(35, 68, 78))
    d.rectangle((0, 114, board_w, 118), fill=(216, 173, 90))
    txt(d, (outer_pad, 24), "晨风镇物语 · 第四十二轮 UI 换皮与野外精修验收展板（R41 基线 vs R42 实机）", 34, (255, 250, 238))
    txt(
        d,
        (outer_pad, 72),
        "晴日浅光手札 UI 四屏统一 · 方案 2 衣色柔化描边 · 5 处野外场景全精修 · Boss 头部零遮挡 · 42 分钟零卡穿游走 · 多项目 GPU 安全门禁",
        21,
        (221, 242, 244),
    )

    pill_old_x = board_w - outer_pad - 390
    pill_new_x = board_w - outer_pad - 186
    d.rounded_rectangle((pill_old_x, 34, pill_old_x + 178, 82), radius=10, fill=(104, 86, 68), outline=(196, 178, 152), width=2)
    txt(d, (pill_old_x + 89, 58), "左：R41 基线", 21, (248, 242, 232), anchor="mm")
    d.rounded_rectangle((pill_new_x, 34, pill_new_x + 186, 82), radius=10, fill=(38, 128, 140), outline=(238, 200, 110), width=2)
    txt(d, (pill_new_x + 93, 58), "右：R42 新版", 21, (255, 252, 242), anchor="mm")

    for idx, (title, subtitle, im_old, im_new) in enumerate(loaded_pairs):
        row = idx // 2
        col = idx % 2
        cx = outer_pad + col * (pair_w + col_gap)
        cy = header_h + row * (card_h + row_gap_y)

        d.rounded_rectangle(
            (cx - 10, cy - 4, cx + pair_w + 10, cy + card_h),
            radius=12,
            fill=(255, 252, 245),
            outline=(194, 166, 115),
            width=2,
        )
        txt(d, (cx + 6, cy + 8), title, 23, (58, 43, 31))
        txt(d, (cx + 380, cy + 12), subtitle, 18, (107, 83, 61))

        d.rounded_rectangle((cx, cy + 38, cx + thumb_w, cy + card_pad_top + thumb_h), radius=6, fill=(72, 64, 56))
        d.rounded_rectangle((cx, cy + 38, cx + 118, cy + 62), radius=5, fill=(108, 88, 68))
        txt(d, (cx + 59, cy + 50), "R41 基线", 15, (252, 246, 236), anchor="mm")

        nx = cx + thumb_w + pair_gap_x
        d.rounded_rectangle((nx, cy + 38, nx + thumb_w, cy + card_pad_top + thumb_h), radius=6, fill=(34, 82, 92))
        d.rounded_rectangle((nx, cy + 38, nx + 118, cy + 62), radius=5, fill=(38, 128, 140))
        txt(d, (nx + 59, cy + 50), "R42 精修", 15, (255, 252, 242), anchor="mm")

        board.paste(im_old.resize((thumb_w, thumb_h), Image.Resampling.LANCZOS), (cx, cy + card_pad_top))
        board.paste(im_new.resize((thumb_w, thumb_h), Image.Resampling.LANCZOS), (nx, cy + card_pad_top))

    # Live 4-Screen UI Strip
    d.rounded_rectangle(
        (outer_pad - 10, ui_section_top, board_w - outer_pad + 10, ui_section_top + 54),
        radius=10,
        fill=(221, 242, 244),
        outline=(94, 170, 182),
        width=2,
    )
    txt(
        d,
        (outer_pad + 12, ui_section_top + 13),
        "R42 实机四大 UI 全景联检（对话 · 商店 · 行囊 · 战斗）— 方案 A 晴日浅光手札实装实拍",
        24,
        (27, 74, 84),
    )

    ui_y = ui_section_top + ui_section_header_h
    for idx, (title, subtitle, im_ui) in enumerate(loaded_ui):
        ux = outer_pad + idx * (ui_card_w + ui_gap_x)
        d.rounded_rectangle(
            (ux, ui_y, ux + ui_card_w, ui_y + ui_card_h),
            radius=12,
            fill=(255, 252, 245),
            outline=(216, 173, 90),
            width=2,
        )
        txt(d, (ux + 12, ui_y + 10), title, 21, (58, 43, 31))
        txt(d, (ux + 12, ui_y + 37), subtitle, 16, (107, 83, 61))
        board.paste(im_ui.resize((ui_thumb_w, ui_thumb_h), Image.Resampling.LANCZOS), (ux + 10, ui_y + 62))

    txt(
        d,
        (board_w * 0.5, board_h - 26),
        f"晨风镇物语 R42 真机验收对比总板 · 生成时间 {dt.datetime.now().strftime('%Y-%m-%d %H:%M')} · 12 组 R41/R42 对比 + 4 屏实机新 UI",
        18,
        (107, 83, 61),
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
    parser = argparse.ArgumentParser(description="Build R42 launcher and R41 vs R42 verification showcase board.")
    parser.add_argument("--skip-board", action="store_true", help="Write and validate launcher only.")
    args = parser.parse_args()

    check_out = write_and_validate_launcher()
    print(f"[LAUNCHER] {LAUNCHER_PATH.name} written (ASCII+CRLF) and verified: {check_out}")

    if not args.skip_board:
        bchars, _ = compose_showcase_board()
        sz_mb = BOARD_PATH.stat().st_size / (1024.0 * 1024.0)
        print(f"[BOARD] Wrote {BOARD_PATH} ({sz_mb:.2f} MB, {bchars} distinct label chars verified, 0 missing)")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
