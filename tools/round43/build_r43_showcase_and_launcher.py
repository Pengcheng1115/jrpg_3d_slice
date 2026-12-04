#!/usr/bin/env python3
"""Round 43 Showcase Board & Launcher Builder.

1. Generates pure-ASCII CRLF launcher `启动第四十三轮第一章主线实装.bat` at repo root
   (pointing to `res://scenes/round41/r41_windbell_city.tscn` with R43 core) and validates
   BOTH the new R43 launcher and existing R42 / R41 / R40 launchers via `--check`.
2. When `deliverables/round43/` screenshots exist (or unless `--skip-board`), composes
   `第四十三轮验收展板.png` at repo root showing:
     - 6 side-by-side R42 vs R43 P1/P2 visual & UI fix pairs (`cam07`, `e2e_12`, `e2e_11`, `cam05`, `cam06`, `e2e_05`)
     - All 9 R43 Chapter 1 real-input E2E shots (`ch1_01`..`ch1_09`: levers, Kai AI ally, stele choice,
       warm-night harbor/alley/council/campfire, dawn-mist farewell, night UI readability)
   rendered with `LXGWWenKaiGB-Medium.ttf` and verified 0 missing glyphs.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import pathlib
import subprocess
from typing import Dict, List, Tuple

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
GODOT_DIR = REPO_ROOT / "godot_project"
DELIV_R42 = REPO_ROOT / "deliverables" / "round42"
DELIV_R43 = REPO_ROOT / "deliverables" / "round43"
LAUNCHER_NAME = "启动第四十三轮第一章主线实装.bat"
LAUNCHER_PATH = REPO_ROOT / LAUNCHER_NAME
BOARD_PATH = REPO_ROOT / "第四十三轮验收展板.png"
FONT_MAIN_PATH = GODOT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

LEGACY_LAUNCHERS = [
    "启动第四十二轮UI换皮与野外精修.bat",
    "启动第四十一轮工程还债与画面专项.bat",
    "启动第四十轮比例对话UI修复与第一章扩展.bat",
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
    '    "%GODOT_CONSOLE_EXE%" %* --path "%PROJECT_DIR%" --scene res://scenes/round41/r41_windbell_city.tscn -- --mode=play --r41-mode=play',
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
    '"%GODOT_EXE%" --path "%PROJECT_DIR%" --scene res://scenes/round41/r41_windbell_city.tscn -- --mode=play --r41-mode=play %*',
    "if errorlevel 1 (",
    "    echo [ERROR] Game exited with error code %ERRORLEVEL%",
    "    pause",
    ")",
    "endlocal",
    "",
]

R42_VS_R43_PAIRS: List[Tuple[str, str, str]] = [
    ("01 · P1 修补：风琴古碑地面融接 (cam07)", "泥地石板径向噪声羽化 · 消隐绿缝与直切边 · 远景林线遮蔽", "fixed_cams/cam07_organ_stele_shot09.png"),
    ("02 · P1 修补：海港商店饰品独立图标 (e2e_12)", "8 枚全新 64×64 手绘像素饰品图标 · 首页 6 格零图标撞车", "e2e/e2e_12_shop_ui.png"),
    ("03 · P2 修补：城镇对话安全站位 (e2e_11)", "触发莫里斯对话自动退距 >=1.35m · 角色剪影零重叠", "e2e/e2e_11_dialogue_ui.png"),
    ("04 · P2 修补：东境篝火暖边打光 (cam05)", "篝火点光源立体映照木箱摊位 · 清除石砖边缘穿草", "fixed_cams/cam05_east_road_camp.png"),
    ("05 · P2 修补：西境门户远景干净度 (cam06)", "清除左下角无源橙光斑 · 修整左侧松柏叶缘清晰度", "fixed_cams/cam06_west_gate_mill.png"),
    ("06 · P2 修补：战斗 HUD 去重与对比 (e2e_05)", "移除重复左下队友战况窗 · 清晰增益词条 · 统一魔力用词", "e2e/e2e_05_boss_combat_mid.png"),
]

CH1_SHOWCASE_SHOTS: List[Tuple[str, str, str]] = [
    ("C1_S01 · 西境古磨坊三色泄压拉杆", "红蓝黄阀门联锁与联邦焊口检查 · 获破损联邦压力表", "ch1_shots/ch1_01_levers.png"),
    ("C1_S02 · 汲风魔像激战 × 凯伊 AI 助战", "方案 X：凯伊游骑侧翼射姿实拍 · 周期发射青金雷矢援护", "ch1_shots/ch1_02_kai_combat_ally.png"),
    ("C1_S03 · 古碑深井共鸣 × 对话分支 UI", "scheme A 浅暖羊皮框内嵌原生双选分支 · 键盘数字与点击双控", "ch1_shots/ch1_03_stele_choice.png"),
    ("C1_S04 · 暖夜东港对峙与十五日之约", "LightingRig 月夜暖灯模式 · 维拉与教国督察、莫里斯对峙", "ch1_shots/ch1_04_night_harbor_vera.png"),
    ("C1_S05 · 暖夜铁匠铺暗巷三剑与觉醒", "洛恩灰银剑交锋 · 实机接续源初风印觉醒与朔风一闪", "ch1_shots/ch1_05_night_alley_lorne.png"),
    ("C1_S06 · 暖夜镇长官邸夜议与铜匙交付", "莫里斯交付旧水渠铜匙 · 凯伊正式作为同行游骑随队", "ch1_shots/ch1_06_night_council.png"),
    ("C1_S07 · 暖夜西山渠口篝火五人围坐", "营地暖光五人同框 · 串联米娅面包坊软白蜜饼温情伏笔", "ch1_shots/ch1_07_night_campfire.png"),
    ("C1_S08 · 黎明薄雾矿坑与古风车远眺", "LightingRig 黎明薄雾 · 石砌铁栅坑口四分之三景别开启下章指引", "ch1_shots/ch1_08_dawn_farewell.png"),
    ("R43 暖夜浅羊皮手札 UI 可读性实测", "warm_night 亮度 0.16–0.34 且暗区 < 0.25 · 夜间文字清晰可辨", "ch1_shots/ch1_09_night_ui_readability.png"),
]


def _validate_bat_file(bat_name: str) -> str:
    p = REPO_ROOT / bat_name
    if not p.exists():
        raise FileNotFoundError(f"Missing launcher: {p}")
    data = p.read_bytes()
    assert all(b < 128 for b in data), f"Launcher contains non-ASCII byte: {bat_name}"
    assert b"\r\n" in data and b"\n" not in data.replace(b"\r\n", b""), f"Launcher not pure CRLF: {bat_name}"
    proc = subprocess.run(
        ["cmd.exe", "/c", bat_name, "--check"],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=30,
    )
    if proc.returncode != 0 or "[CHECK] PASS" not in proc.stdout:
        raise RuntimeError(
            f"Launcher --check failed for {bat_name} (rc={proc.returncode}): stdout={proc.stdout!r}, stderr={proc.stderr!r}"
        )
    return proc.stdout.strip()


def write_and_validate_launchers() -> Dict[str, str]:
    content = "\r\n".join(BATCH_CONTENT_LINES)
    raw_bytes = content.encode("ascii")
    with open(LAUNCHER_PATH, "wb") as f:
        f.write(raw_bytes)

    checks: Dict[str, str] = {}
    checks[LAUNCHER_NAME] = _validate_bat_file(LAUNCHER_NAME)
    for leg in LEGACY_LAUNCHERS:
        if (REPO_ROOT / leg).exists():
            checks[leg] = _validate_bat_file(leg)
    return checks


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
    for title, subtitle, rel_img in R42_VS_R43_PAIRS:
        p_old = DELIV_R42 / rel_img
        p_new = DELIV_R43 / rel_img
        if not p_old.exists():
            raise FileNotFoundError(f"Missing R42 baseline screenshot: {p_old}")
        if not p_new.exists():
            raise FileNotFoundError(f"Missing R43 screenshot: {p_new}")
        loaded_pairs.append((title, subtitle, Image.open(p_old).convert("RGB"), Image.open(p_new).convert("RGB")))

    loaded_ch1: List[Tuple[str, str, Image.Image]] = []
    for title, subtitle, rel_img in CH1_SHOWCASE_SHOTS:
        p_ch1 = DELIV_R43 / rel_img
        if not p_ch1.exists():
            raise FileNotFoundError(f"Missing R43 Ch1 shot: {p_ch1}")
        loaded_ch1.append((title, subtitle, Image.open(p_ch1).convert("RGB")))

    thumb_w, thumb_h = 740, 416
    pair_gap_x = 18
    pair_w = thumb_w * 2 + pair_gap_x  # 1498
    outer_pad = 44
    col_gap = 46
    board_w = outer_pad * 2 + pair_w * 2 + col_gap  # 3130

    header_h = 134
    card_pad_top = 64
    card_pad_bot = 16
    row_gap_y = 24
    card_h = card_pad_top + thumb_h + card_pad_bot  # 496
    pair_rows = 3

    ch1_header_h = 68
    ch1_gap_x = 26
    ch1_gap_y = 22
    ch1_card_w = (board_w - outer_pad * 2 - ch1_gap_x * 2) // 3  # ~996
    ch1_thumb_w = ch1_card_w - 24
    ch1_thumb_h = int(round(ch1_thumb_w * 9.0 / 16.0))
    ch1_card_h = 68 + ch1_thumb_h + 16
    ch1_rows = 3
    footer_h = 56

    pairs_total_h = pair_rows * card_h + (pair_rows - 1) * row_gap_y
    ch1_top = header_h + pairs_total_h + 30
    ch1_total_h = ch1_rows * ch1_card_h + (ch1_rows - 1) * ch1_gap_y
    board_h = ch1_top + ch1_header_h + ch1_total_h + footer_h

    board = Image.new("RGB", (board_w, board_h), (249, 243, 231))
    d = ImageDraw.Draw(board)

    d.rectangle((0, 0, board_w, 118), fill=(35, 68, 78))
    d.rectangle((0, 114, board_w, 118), fill=(216, 173, 90))
    txt(d, (outer_pad, 24), "晨风镇物语 · 第四十三轮 第一章主线实装与 P1/P2 专项验收展板", 34, (255, 250, 238))
    txt(
        d,
        (outer_pad, 72),
        "C1_S01–C1_S08 八场主线剧情 · 方案 X 凯伊纯雷游骑 AI 助战 · 暖夜 / 黎明双大气滤镜 · cam07 融接 & 8 枚饰品独立图标 · R42 全门禁零退步",
        21,
        (221, 242, 244),
    )

    pill_old_x = board_w - outer_pad - 390
    pill_new_x = board_w - outer_pad - 186
    d.rounded_rectangle((pill_old_x, 34, pill_old_x + 178, 82), radius=10, fill=(104, 86, 68), outline=(196, 178, 152), width=2)
    txt(d, (pill_old_x + 89, 58), "左：R42 基线", 21, (248, 242, 232), anchor="mm")
    d.rounded_rectangle((pill_new_x, 34, pill_new_x + 186, 82), radius=10, fill=(38, 128, 140), outline=(238, 200, 110), width=2)
    txt(d, (pill_new_x + 93, 58), "右：R43 新版", 21, (255, 252, 242), anchor="mm")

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
        txt(d, (cx + 560, cy + 12), subtitle, 17, (107, 83, 61))

        d.rounded_rectangle((cx, cy + 38, cx + thumb_w, cy + card_pad_top + thumb_h), radius=6, fill=(72, 64, 56))
        d.rounded_rectangle((cx, cy + 38, cx + 118, cy + 62), radius=5, fill=(108, 88, 68))
        txt(d, (cx + 59, cy + 50), "R42 基线", 15, (252, 246, 236), anchor="mm")

        nx = cx + thumb_w + pair_gap_x
        d.rounded_rectangle((nx, cy + 38, nx + thumb_w, cy + card_pad_top + thumb_h), radius=6, fill=(34, 82, 92))
        d.rounded_rectangle((nx, cy + 38, nx + 118, cy + 62), radius=5, fill=(38, 128, 140))
        txt(d, (nx + 59, cy + 50), "R43 精修", 15, (255, 252, 242), anchor="mm")

        board.paste(im_old.resize((thumb_w, thumb_h), Image.Resampling.LANCZOS), (cx, cy + card_pad_top))
        board.paste(im_new.resize((thumb_w, thumb_h), Image.Resampling.LANCZOS), (nx, cy + card_pad_top))

    # Chapter 1 8-Scene + Night UI Showcase Grid
    d.rounded_rectangle(
        (outer_pad - 10, ch1_top, board_w - outer_pad + 10, ch1_top + 54),
        radius=10,
        fill=(221, 242, 244),
        outline=(94, 170, 182),
        width=2,
    )
    txt(
        d,
        (outer_pad + 12, ch1_top + 13),
        "R43 第一章《断路之税与北境灰雪》实机主线全流程实拍（C1_S01–C1_S08 + 凯伊 AI 助战 + 暖夜 / 黎明双大气）",
        24,
        (27, 74, 84),
    )

    grid_y = ch1_top + ch1_header_h
    for idx, (title, subtitle, im_shot) in enumerate(loaded_ch1):
        r = idx // 3
        c = idx % 3
        ux = outer_pad + c * (ch1_card_w + ch1_gap_x)
        uy = grid_y + r * (ch1_card_h + ch1_gap_y)
        d.rounded_rectangle(
            (ux, uy, ux + ch1_card_w, uy + ch1_card_h),
            radius=12,
            fill=(255, 252, 245),
            outline=(216, 173, 90),
            width=2,
        )
        txt(d, (ux + 14, uy + 10), title, 22, (58, 43, 31))
        txt(d, (ux + 14, uy + 39), subtitle, 16, (107, 83, 61))
        board.paste(im_shot.resize((ch1_thumb_w, ch1_thumb_h), Image.Resampling.LANCZOS), (ux + 12, uy + 68))

    txt(
        d,
        (board_w * 0.5, board_h - 26),
        f"晨风镇物语 R43 真机验收对比总板 · 生成时间 {dt.datetime.now().strftime('%Y-%m-%d %H:%M')} · 6 组 R42/R43 修复对比 + 9 屏第一章主线实拍",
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
    parser = argparse.ArgumentParser(description="Build R43 launcher and R42 vs R43 verification showcase board.")
    parser.add_argument("--skip-board", action="store_true", help="Write and validate launchers only.")
    args = parser.parse_args()

    checks = write_and_validate_launchers()
    print("[LAUNCHERS] Verified ASCII+CRLF & --check PASS:", json.dumps(checks, ensure_ascii=False))

    if not args.skip_board:
        bchars, _ = compose_showcase_board()
        sz_mb = BOARD_PATH.stat().st_size / (1024.0 * 1024.0)
        print(f"[BOARD] Wrote {BOARD_PATH} ({sz_mb:.2f} MB, {bchars} distinct label chars verified, 0 missing)")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
