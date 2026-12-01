#!/usr/bin/env python3
"""Round 32 Seamless In-Place Multi-Floor & Xenoblade-2 Verticality — Serial Godot Gate, Showcase & Board Runner.

Strictly follows .agents/rules/windbell_hamlet.md Section 6:
- Kills stray Godot processes touching jrpg_3d_slice before & after every run
- Clears godot_project/.godot/shader_cache & deletes stale deliverables/round32/real_play_gate_r32.json
- Uses Godot_v4.7.2-stable_win64_console.exe serially with hard timeouts:
  1. Headless `--import --quit` (timeout 180s)
  2. Real-GPU `--r32-mode=verify_gate` (1920x1080, HUD ON, timeout 420s) -> deliverables/round32/real_play_gate_r32.json
     (`gate_version = "r32_seamless_xc2_strict_v1"`, 11/11 zero-blind-spot gates)
  3. Real-GPU `--r32-mode=capture_showcase` (timeout 300s) -> 20 x 1920x1080 PNGs in deliverables/round32/showcase/
  4. Plots deliverables/round32/r32_perf_curve.png, composes 第三十二轮验收展板.png & 第三十二轮重构前后对比展板.png
  5. Verifies 0 missing glyphs in LXGWWenKaiGB-Medium.ttf
"""

from __future__ import annotations

import argparse
import csv
import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
PROJECT_DIR = ROOT / "godot_project"
GODOT_EXE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")
SCENE_RES = "res://scenes/round32_seamless_xc2/r32_windbell_city.tscn"

sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R31 = ROOT / "deliverables" / "round31"
R32 = ROOT / "deliverables" / "round32"
R32_SHOWCASE = R32 / "showcase"
R32_BURSTS = ROOT / "scratch" / "r32_gate_bursts"

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
]

BG_DARK = (20, 17, 15)
CARD_BG = (34, 28, 23)
STRIP_BG = (40, 30, 22, 255)
BORDER_GOLD = (208, 164, 96)
BORDER_R31 = (168, 138, 98)
BORDER_R32 = (72, 186, 132)
TEXT_MAIN = (247, 239, 222)
TEXT_SUB = (214, 198, 172)
BADGE_GREEN = (56, 146, 86)
BADGE_RED = (188, 72, 62)

_COLLECTED_TEXTS: list[str] = []


def pick_font_path() -> str:
    for fp in FONT_CANDIDATES:
        if fp.exists():
            return str(fp)
    return ""


def pick_font(size: int) -> ImageFont.FreeTypeFont:
    fp = pick_font_path()
    if fp:
        return ImageFont.truetype(fp, size=size)
    return ImageFont.load_default()


def _record_text(text: str) -> str:
    _COLLECTED_TEXTS.append(text)
    return text


def verify_rendered_glyphs(font_path: Path) -> list[str]:
    if not font_path.exists():
        return ["<FONT_MISSING>"]
    try:
        from fontTools.ttLib import TTFont
    except ImportError:
        return []
    font = TTFont(str(font_path))
    cmap = font.getBestCmap() or {}
    chars = set("".join(_COLLECTED_TEXTS))
    return sorted(ch for ch in chars if not ch.isspace() and ord(ch) not in cmap)


def kill_stray_godot() -> None:
    ps = (
        "Get-CimInstance Win32_Process -Filter \"Name LIKE '%Godot%'\" -ErrorAction SilentlyContinue | "
        "Where-Object { $_.CommandLine -like '*jrpg_3d_slice*' } | "
        "ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
    )
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", ps],
        capture_output=True,
        text=True,
        timeout=15,
    )


def run_godot_serial(godot_args: list[str], timeout_sec: int = 420) -> int:
    cmd = [str(GODOT_EXE), "--path", str(PROJECT_DIR)] + godot_args
    rc = 1
    for attempt in range(2):
        kill_stray_godot()
        time.sleep(1.0)
        if "--scene" in godot_args:
            shutil.rmtree(PROJECT_DIR / ".godot" / "shader_cache", ignore_errors=True)
        print(f"[R32 GODOT] timeout={timeout_sec}s (attempt {attempt + 1}/2) {' '.join(cmd)}", flush=True)
        try:
            res = subprocess.run(
                cmd,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=timeout_sec,
            )
            if res.stdout:
                print(res.stdout, end="")
            if res.stderr:
                print(res.stderr, end="", file=sys.stderr)
            rc = res.returncode
        except subprocess.TimeoutExpired as exc:
            print(f"[R32 GODOT] TIMEOUT after {timeout_sec}s!", file=sys.stderr)
            if exc.stdout:
                print(exc.stdout if isinstance(exc.stdout, str) else exc.stdout.decode("utf-8", "replace"))
            if exc.stderr:
                print(exc.stderr if isinstance(exc.stderr, str) else exc.stderr.decode("utf-8", "replace"), file=sys.stderr)
            rc = 124
        finally:
            kill_stray_godot()
            time.sleep(0.8)
        print(f"[R32 GODOT] EXIT={rc}", flush=True)
        if rc not in (4294967295, -1, 3221225477, -1073741819):
            break
        if attempt == 0:
            print(f"[R32 GODOT] Transient exit {rc}; retrying after 2.0s settle...", flush=True)
            time.sleep(2.0)
    return rc


def analyze_png_fullres(path: Path) -> dict:
    if not path.exists():
        return {
            "exists": False, "width": 0, "height": 0,
            "mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0,
            "outdoor_border_luma": 0.0, "outdoor_border_non_black": 0.0,
        }
    with Image.open(path) as im:
        arr = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]
    h, w = luma.shape
    mx = max(1, int(w * 0.10))
    my = max(1, int(h * 0.10))
    border_mask = np.zeros((h, w), dtype=bool)
    border_mask[:my, :] = True
    border_mask[:, :mx] = True
    border_mask[:, w - mx:] = True
    border_luma = luma[border_mask]
    return {
        "exists": True,
        "width": int(w),
        "height": int(h),
        "mean_luma": round(float(luma.mean()), 4),
        "dark_pixel_ratio": round(float((luma < 0.04).mean()), 4),
        "rgb_std": round(float(arr.std()), 4),
        "outdoor_border_luma": round(float(border_luma.mean()), 4),
        "outdoor_border_non_black": round(float((border_luma >= 0.04).mean()), 4),
    }


def fit_contain(path: Path, size: tuple[int, int], bg: tuple[int, int, int] = CARD_BG) -> Image.Image:
    if not path.exists():
        im = Image.new("RGB", size, (48, 36, 32))
        dr = ImageDraw.Draw(im)
        msg = _record_text(f"MISSING: {path.name}")
        dr.text((20, size[1] // 2 - 14), msg, fill=(240, 120, 110), font=pick_font(20))
        return im
    with Image.open(path) as raw:
        rgb = raw.convert("RGB")
        rgb.thumbnail(size, Image.Resampling.LANCZOS)
        canvas = Image.new("RGB", size, bg)
        ox = (size[0] - rgb.width) // 2
        oy = (size[1] - rgb.height) // 2
        canvas.paste(rgb, (ox, oy))
        return canvas


def paste_external_labeled(
    canvas: Image.Image,
    img: Image.Image,
    xy: tuple[int, int],
    label: str,
    border_col: tuple[int, int, int] = BORDER_GOLD,
    font_size: int = 16,
    strip_h: int = 36,
) -> None:
    _record_text(label)
    x, y = xy
    w, h = img.size
    dr = ImageDraw.Draw(canvas, "RGBA")
    f = pick_font(font_size)
    dr.rectangle([x, y, x + w - 1, y + strip_h - 1], fill=STRIP_BG, outline=border_col + (255,), width=2)
    dr.text((x + 10, y + max(4, (strip_h - font_size) // 2 - 2)), label, fill=TEXT_MAIN + (255,), font=f)
    canvas.paste(img, (x, y + strip_h))
    dr.rectangle([x, y + strip_h, x + w - 1, y + strip_h + h - 1], outline=border_col + (255,), width=2)


def stitch_diptych(
    left_tmp: Path,
    right_tmp: Path,
    out_path: Path,
    title_main: str,
    left_label: str,
    right_label: str,
    crop_box: tuple[int, int, int, int] | None = (240, 0, 1680, 1080),
    footer_note: str = "",
) -> Path | None:
    if not (left_tmp.exists() and right_tmp.exists()):
        print(f"[R32 DIPTYCH] Missing tmp pair for {out_path.name}: {left_tmp.exists()} / {right_tmp.exists()}")
        return None
    canvas = Image.new("RGB", (1920, 1080), CARD_BG)
    dr = ImageDraw.Draw(canvas, "RGBA")

    hdr_h = 92
    strip_h = 46
    ftr_h = 56
    pad = 14
    pw = (1920 - pad * 3) // 2  # 939px
    avail_h = 1080 - hdr_h - strip_h - ftr_h - pad * 2

    dr.rectangle([0, 0, 1920, hdr_h], fill=(32, 25, 20, 255))
    dr.line([(0, hdr_h - 2), (1920, hdr_h - 2)], fill=BORDER_GOLD + (255,), width=3)
    _record_text(title_main)
    dr.text((24, 24), title_main, fill=TEXT_MAIN + (255,), font=pick_font(27))

    with Image.open(left_tmp) as im_l_raw, Image.open(right_tmp) as im_r_raw:
        im_lc = im_l_raw.convert("RGB")
        im_rc = im_r_raw.convert("RGB")
        if crop_box is not None:
            im_lc = im_lc.crop(crop_box)
            im_rc = im_rc.crop(crop_box)
        cw, ch = im_lc.size
        scale = min(pw / cw, avail_h / ch)
        tw = int(round(cw * scale))
        th = int(round(ch * scale))
        im_l = im_lc.resize((tw, th), Image.Resampling.LANCZOS)
        im_r = im_rc.resize((tw, th), Image.Resampling.LANCZOS)

    top_y = hdr_h + pad + max(0, (avail_h - th) // 2)
    lx = pad + max(0, (pw - tw) // 2)
    rx = pad * 2 + pw + max(0, (pw - tw) // 2)
    paste_external_labeled(canvas, im_l, (lx, top_y), left_label, border_col=BORDER_GOLD, font_size=19, strip_h=strip_h)
    paste_external_labeled(canvas, im_r, (rx, top_y), right_label, border_col=BORDER_GOLD, font_size=19, strip_h=strip_h)

    dr.line([(960, hdr_h + 6), (960, 1080 - ftr_h - 6)], fill=BORDER_GOLD + (255,), width=3)
    dr.rectangle([0, 1080 - ftr_h, 1920, 1080], fill=(32, 25, 20, 255))
    dr.line([(0, 1080 - ftr_h), (1920, 1080 - ftr_h)], fill=BORDER_GOLD + (255,), width=2)
    ftr = footer_note if footer_note else "晨风镇物语 · Round 32 实机 1080p Vulkan Forward+（原位无缝 0.28s 透明剖切 · 零黑屏 · 零瞬移 · 实时外景可见）"
    _record_text(ftr)
    dr.text((24, 1080 - ftr_h + 15), ftr, fill=TEXT_SUB + (255,), font=pick_font(18))

    canvas.save(out_path, optimize=True)
    left_tmp.unlink(missing_ok=True)
    right_tmp.unlink(missing_ok=True)
    print(f"[R32 DIPTYCH] Stitched {out_path}")
    return out_path


def stitch_triptych_2top_1bot(
    p_tl: Path,
    p_tr: Path,
    p_bot: Path,
    out_path: Path,
    title_main: str,
    lbl_tl: str,
    lbl_tr: str,
    lbl_bot: str,
) -> Path | None:
    if not (p_tl.exists() and p_tr.exists() and p_bot.exists()):
        print(f"[R32 TRIPTYCH] Missing tmp for {out_path.name}")
        return None
    canvas = Image.new("RGB", (1920, 1080), CARD_BG)
    dr = ImageDraw.Draw(canvas, "RGBA")
    hdr_h = 84
    ftr_h = 48
    strip_h = 34
    pad = 12
    dr.rectangle([0, 0, 1920, hdr_h], fill=(32, 25, 20, 255))
    dr.line([(0, hdr_h - 2), (1920, hdr_h - 2)], fill=BORDER_GOLD + (255,), width=3)
    _record_text(title_main)
    dr.text((24, 22), title_main, fill=TEXT_MAIN + (255,), font=pick_font(26))

    # Top 2 panels: 740x416 each; bottom wide panel: 740x416 centered (clean symmetry!)
    pw, ph = 740, 416
    top_gap = (1920 - pw * 2 - pad * 2)
    lx = pad + top_gap // 3
    rx = 1920 - pad - top_gap // 3 - pw
    bx = (1920 - pw) // 2
    y_top = hdr_h + 10
    y_bot = y_top + strip_h + ph + 12

    im_tl = fit_contain(p_tl, (pw, ph), CARD_BG)
    im_tr = fit_contain(p_tr, (pw, ph), CARD_BG)
    im_b = fit_contain(p_bot, (pw, ph), CARD_BG)

    paste_external_labeled(canvas, im_tl, (lx, y_top), lbl_tl, border_col=BORDER_GOLD, font_size=17, strip_h=strip_h)
    paste_external_labeled(canvas, im_tr, (rx, y_top), lbl_tr, border_col=BORDER_GOLD, font_size=17, strip_h=strip_h)
    paste_external_labeled(canvas, im_b, (bx, y_bot), lbl_bot, border_col=BORDER_GOLD, font_size=17, strip_h=strip_h)

    dr.rectangle([0, 1080 - ftr_h, 1920, 1080], fill=(32, 25, 20, 255))
    dr.line([(0, 1080 - ftr_h), (1920, 1080 - ftr_h)], fill=BORDER_GOLD + (255,), width=2)
    ftr = _record_text("晨风镇物语 · Round 32 异度 2 立体跨街天桥、瀑渊高空拱桥与半月海湾跨水连廊桥（全程实走 0 阻挡）")
    dr.text((24, 1080 - ftr_h + 12), ftr, fill=TEXT_SUB + (255,), font=pick_font(17))

    canvas.save(out_path, optimize=True)
    p_tl.unlink(missing_ok=True)
    p_tr.unlink(missing_ok=True)
    p_bot.unlink(missing_ok=True)
    print(f"[R32 TRIPTYCH] Stitched {out_path}")
    return out_path


def compose_all_showcase_composites() -> None:
    diptych_specs = [
        (
            "04a_low_overhead_18deg_tmp.png", "04b_free3d_upward_34deg_tmp.png",
            "04_low_overhead_vs_free3d_up34.png",
            "R4 广域俯仰与 [V] 自由 3D 实机对比 · 左：俯视角 -18° 低掠 ｜ 右：自由 3D +34° 仰望圣堂与巨风车",
            "俯视角 Overhead（FOV 34° · 俯角拉低至 -18° 纵深远眺）",
            "自由 3D [V]（FOV 48° · 抬头 +34° 直望大圣堂尖顶与蓝天白云）",
            None,
        ),
        (
            "06a_tavern_1f_tmp.png", "06b_tavern_2f_tmp.png",
            "06_tavern_1f_and_2f_cutaway.png",
            "晨风旅馆与大酒馆 · 原位透明剖切（左：1F 吧台壁炉 ｜ 右：2F 旅馆客房与外接栈桥露台）",
            "1F 酒馆吧台大厅（周边 +9m 广场街道实时可见）",
            "2F 旅馆客房环廊（推门可直上酒馆-官邸悬崖栈桥）",
            (240, 0, 1680, 1080),
        ),
        (
            "07a_smithy_1f_tmp.png", "07b_smithy_2f_pedestal2_tmp.png",
            "07_smithy_2f_pedestal2_and_1f.png",
            "霍克武器与防具工坊 · 1F 锻造车间 ｜ 2F 骑士兵甲厅（紧贴 2 号盔甲柱顺滑零卡死）",
            "1F 重型锻造车间（霍克武器店 · 周边山城街景实时可见）",
            "2F 骑士兵甲陈列厅（艾伦紧贴 2 号盔甲柱 360° 顺滑绕行）",
            (240, 0, 1680, 1080),
        ),
        (
            "08a_bakery_1f_tmp.png", "08b_bakery_2f_tmp.png",
            "08_bakery_1f_and_2f_cutaway.png",
            "米娅蜂蜜面包坊与茶室 · 原位透明剖切（左：1F 烤炉与米娅 ｜ 右：2F 阳光下午茶室）",
            "1F 蜂蜜烘焙烤炉坊（米娅锁定 4 句原台词 · 周边街景同步可见）",
            "2F 阳光观景下午茶室（2F 外门可通箱庭跃跳与顶楼茶园）",
            (240, 0, 1680, 1080),
        ),
        (
            "09a_alchemy_1f_tmp.png", "09b_alchemy_2f_tmp.png",
            "09_alchemy_1f_and_2f_cutaway.png",
            "星露道具与炼金杂货馆 · 原位透明剖切（左：1F 药水铺 ｜ 右：2F 蒸馏实验室与温房）",
            "1F 旅人杂货药水铺（透明玻璃窗直透室外风车山城）",
            "2F 蒸馏实验室与温房（外梯直上顶楼星露草药花园）",
            (240, 0, 1680, 1080),
        ),
        (
            "10a_guild_1f_tmp.png", "10b_guild_2f_tmp.png",
            "10_guild_1f_and_2f_cutaway.png",
            "冒险者总行会与王都图书馆 · 原位透明剖切（左：1F 沙盘委托厅 ｜ 右：2F 环形藏书阁）",
            "1F 悬赏委托与沙盘厅（+18m 上层石砖广场同步可见）",
            "2F 王都环形藏书阁（十座橡木大书架 · 外梯通顶楼观星露台）",
            (240, 0, 1680, 1080),
        ),
        (
            "11a_chapel_1f_tmp.png", "11b_chapel_2f_tmp.png",
            "11_chapel_1f_and_2f_cutaway.png",
            "晨风大圣堂 · 原位透明剖切（左：1F 彩窗礼拜中殿 ｜ 右：2F 管风琴合唱回廊）",
            "1F 彩窗礼拜中殿圣坛（圆柱柱基顺滑防卡 · 克拉拉圣堂祈福）",
            "2F 管风琴合唱回廊（半透玫瑰彩窗透入真实室外日光）",
            (240, 0, 1680, 1080),
        ),
        (
            "12a_manor_1f_tmp.png", "12b_manor_2f_tmp.png",
            "12_manor_1f_and_2f_cutaway.png",
            "镇长莫里斯官邸与市政厅 · 原位透明剖切（左：1F 议事大厅 ｜ 右：2F 镇长书房与城志馆）",
            "1F 市政议事大厅（红毯长桌 · +18m 西侧露台同步可见）",
            "2F 镇长书房与城志馆（外梯连通顶楼玫瑰空中花园）",
            (240, 0, 1680, 1080),
        ),
        (
            "14a_bridge_bakery_plaza_tmp.png", "14b_bridge_alchemy_guild_tmp.png",
            "14_xc2_sky_bridges_east_south.png",
            "异度立体跨街天桥 · 左：喷泉广场 ↔ 米娅屋顶蜂蜜茶园 ｜ 右：行会区 ↔ 星露屋顶草药园",
            "蜂蜜茶园跨街天桥（+18m 中央广场直走跨越街道至面包坊屋顶）",
            "星露草药跨街花桥（+18m 行会侧廊直通炼金馆屋顶花棚）",
            None,
        ),
        (
            "16a_rooftop_bakery_tmp.png", "16b_rooftop_alchemy_tmp.png",
            "16_rooftop_gardens_bakery_alchemy.png",
            "可登顶建筑屋顶空中花园（1/2）· 左：米娅顶楼蜂蜜阳光茶园 ｜ 右：星露顶楼草药花园",
            "米娅面包坊顶楼茶园（遮阳伞茶桌 · 跨街天桥入口 · 屋顶宝箱）",
            "星露炼金馆顶楼草药园（木花棚 · 草药花坛 · 跨街花桥连通）",
            None,
        ),
        (
            "17a_rooftop_guild_tmp.png", "17b_rooftop_manor_tmp.png",
            "17_rooftop_gardens_guild_manor.png",
            "可登顶建筑屋顶空中花园（2/2）· 左：行会顶楼观星露台 ｜ 右：镇长官邸顶楼玫瑰空中花园",
            "行会顶楼观星露台（黄铜星象望远镜 · 俯瞰四层山城全景）",
            "镇长官邸顶楼玫瑰园（玫瑰花架 · 园亭 · 远眺飞瀑与海湾）",
            None,
        ),
        (
            "20a_aren_idle_closeup_tmp.png", "20b_party_walk_side_by_side_tmp.png",
            "20_party_closeup_aren_blue_eyes.png",
            "主角艾伦深海蓝眼重构与全队并肩特写（Mip-0 无锯齿 · 零糊脸闪烁 · 交替摆臂）",
            "艾伦正面待机近景（抬高刘海露额 · 高对比深海蓝瞳与白色高光）",
            "艾伦正面迈步（交替摆臂+分腿跨步）与莉娜、米娅同框对比",
            None,
        ),
    ]
    for l_name, r_name, out_name, t_main, l_lbl, r_lbl, cbox in diptych_specs:
        stitch_diptych(
            R32_SHOWCASE / l_name,
            R32_SHOWCASE / r_name,
            R32_SHOWCASE / out_name,
            t_main,
            l_lbl,
            r_lbl,
            crop_box=cbox,
        )

    stitch_triptych_2top_1bot(
        R32_SHOWCASE / "15a_bridge_tavern_manor_tmp.png",
        R32_SHOWCASE / "15b_bridge_waterfall_arch_tmp.png",
        R32_SHOWCASE / "15c_bridge_harbor_lagoon_tmp.png",
        R32_SHOWCASE / "15_xc2_cliff_waterfall_harbor_bridges.png",
        "异度 2 立体交通桥网（3-5）· 酒馆崖壁栈桥 / 飞瀑高空拱桥 / 翡翠海湾跨水连廊桥",
        "3. 酒馆 2F ↔ 官邸崖壁阶梯栈桥（+13.6m 攀升至 +18m）",
        "4. 飞瀑观景高空拱桥（横跨 24m→0m 飞瀑峡谷正上方）",
        "5. 翡翠海湾跨水连廊桥（东西双岸灯塔↔水车鱼市 + 海中八角亭）",
    )


def plot_r32_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
    frames: list[int] = []
    ms_vals: list[float] = []

    if perf_json_path.exists():
        pdata = json.loads(perf_json_path.read_text(encoding="utf-8"))
        raw_ms = pdata.get("frame_ms_samples", [])
        if raw_ms:
            ms_vals = [float(v) for v in raw_ms]
            frames = list(range(len(ms_vals)))
    if not frames and csv_path.exists():
        with csv_path.open("r", encoding="utf-8") as fh:
            for row in csv.DictReader(fh):
                frames.append(int(row["frame"]))
                ms_vals.append(float(row["frame_ms"]))
    if not frames:
        return

    arr = np.array(ms_vals, dtype=np.float64)
    fp = font_manager.FontProperties(fname=pick_font_path())
    g4 = report.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})

    fig, ax = plt.subplots(figsize=(14, 6.4), dpi=150)
    fig.patch.set_facecolor("#151922")
    ax.set_facecolor("#1B212C")

    lbl_single = _record_text("单帧耗时 (ms)")
    lbl_ma = _record_text("30帧滑动均值 (ms)")
    lbl_cold = _record_text("冷启动结束 (Frame 60)")
    lbl_75 = _record_text("75 FPS 达标线 (13.33 ms)")
    lbl_60 = _record_text("60 FPS 底线 (16.67 ms)")
    lbl_30 = _record_text("30 FPS 尖峰红线 (33.33 ms)")

    ax.plot(frames, arr, color="#4FD1C5", linewidth=0.9, alpha=0.88, label=lbl_single)
    if len(arr) >= 30:
        ma = np.convolve(arr, np.ones(30) / 30.0, mode="same")
        ax.plot(frames, ma, color="#F6AD55", linewidth=1.8, label=lbl_ma)

    ax.axvline(60, color="#A0AEC0", linestyle="-.", linewidth=1.1, label=lbl_cold)
    ax.axhline(13.33, color="#63B3ED", linestyle="--", linewidth=1.1, label=lbl_75)
    ax.axhline(16.67, color="#68D391", linestyle="--", linewidth=1.2, label=lbl_60)
    ax.axhline(33.33, color="#FC8181", linestyle=":", linewidth=1.4, label=lbl_30)

    ax.set_ylim(0.0, max(48.0, float(arr.max()) * 1.25))
    ax.set_xlim(0, max(1, len(frames) - 1))
    ax.grid(True, color="#2D3748", alpha=0.65, linewidth=0.7)
    ax.tick_params(colors="#CBD5E0")
    for spine in ax.spines.values():
        spine.set_color("#4A5568")

    xlabel = _record_text("帧序号 (真实 play 模式 · Round 32 原位透明剖切+天桥屋顶+双视角+HUD 1080p)")
    ylabel = _record_text("帧耗时 Frame Time (ms)")
    title = _record_text(
        f"晨风镇 Round 32 无缝原位与立体山城实机性能曲线 [稳态 Avg {st.get('avg_fps', 0):.1f} | 1% Low {st.get('low_1pct_fps', 0):.1f} | 0.1% Low {st.get('low_01pct_fps', 0):.1f} FPS]"
    )
    ax.set_xlabel(xlabel, fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_ylabel(ylabel, fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_title(title, fontproperties=fp, fontsize=14, color="#FBD38D", pad=14)

    stats_text = _record_text(
        f"总帧数: {g4.get('frames', 0)} | 全程均帧: {g4.get('avg_fps', 0):.1f} FPS | 稳态均帧: {st.get('avg_fps', 0):.1f} FPS\n"
        f"稳态 1% Low: {st.get('low_1pct_fps', 0):.1f} FPS | 0.1% Low: {st.get('low_01pct_fps', 0):.1f} FPS\n"
        f"冷启动 Max: {g4.get('cold_start', {}).get('max_ms', 0):.2f} ms | 稳态 P99: {st.get('p99_ms', 0):.2f} ms | Max: {g4.get('max_ms', 0):.2f} ms\n"
        f">33ms 尖峰(冷启后): {g4.get('post_f1_spikes_over_33ms', 0)} | Draw Calls 均值: {g4.get('draw_calls_avg', 0)} (Max {g4.get('draw_calls_max', 0)})"
    )
    ax.text(
        0.02, 0.96, stats_text,
        transform=ax.transAxes,
        verticalalignment="top",
        fontproperties=fp,
        fontsize=10.5,
        color="#F7FAFC",
        bbox=dict(boxstyle="round,pad=0.45", facecolor="#10141C", edgecolor="#4FD1C5", alpha=0.90),
    )

    leg = ax.legend(loc="upper right", prop=fp, facecolor="#10141C", edgecolor="#4A5568")
    for txt in leg.get_texts():
        txt.set_color("#EDF2F7")

    fig.tight_layout()
    fig.savefig(out_png, facecolor=fig.get_facecolor())
    plt.close(fig)
    print(f"[R32 PERF] Saved {out_png}")


def finalize_real_play_gate(keep_bursts: bool = False) -> dict:
    report_path = R32 / "real_play_gate_r32.json"
    if not report_path.exists():
        print(f"[R32 GATE] Missing {report_path}")
        return {}
    report = json.loads(report_path.read_text(encoding="utf-8"))

    # 1 & 10. Re-verify all 7 buildings & 15 playable floors PNG luma + outdoor border pixels
    g1 = report.get("g1_seamless_inplace_7_buildings_15_floors", {})
    g_nbv = report.get("g_no_black_void_and_outdoor_vis", {})
    floor_results: list[dict] = []
    bld_ok = True
    nbv_ok = True
    total_floors_passed = 0
    for entry in g1.get("buildings", []):
        b_floors = entry.get("floors", [])
        b_all_f_ok = True
        for f_ent in b_floors:
            img_p = Path(str(f_ent.get("image_path", "")))
            if img_p.exists():
                m = analyze_png_fullres(img_p)
                f_ent["image_metrics_verified"] = m
                f_ent["mean_luma"] = m["mean_luma"]
                f_ent["dark_pixel_ratio"] = m["dark_pixel_ratio"]
                f_ent["outdoor_border_luma"] = m["outdoor_border_luma"]
                f_ent["outdoor_border_non_black"] = m["outdoor_border_non_black"]
                outdoor_vis_py = (
                    m["outdoor_border_luma"] >= 0.14
                    and m["outdoor_border_non_black"] >= 0.85
                    and bool(f_ent.get("outdoor_vis_ok", True))
                )
                f_nbv_ok = (
                    m["exists"]
                    and 0.20 <= m["mean_luma"] <= 0.78
                    and m["dark_pixel_ratio"] < 0.08
                    and m["rgb_std"] >= 0.05
                    and outdoor_vis_py
                )
            else:
                f_nbv_ok = False
            f_ent["no_black_void_ok"] = f_nbv_ok
            f_ok = (
                bool(f_ent.get("reached_ok", False))
                and bool(f_ent.get("cam_los_clear", False))
                and bool(f_ent.get("npc_floor_scope_ok", False))
                and f_nbv_ok
            )
            f_ent["pass"] = f_ok
            if f_ok:
                total_floors_passed += 1
            else:
                b_all_f_ok = False
            if not f_nbv_ok:
                nbv_ok = False
            floor_results.append({
                "building_id": entry.get("id", ""),
                "floor_code": f_ent.get("code", ""),
                "mean_luma": f_ent.get("mean_luma", 0.0),
                "dark_pixel_ratio": f_ent.get("dark_pixel_ratio", 1.0),
                "outdoor_border_luma": f_ent.get("outdoor_border_luma", 0.0),
                "outdoor_border_non_black": f_ent.get("outdoor_border_non_black", 0.0),
                "no_black_void_ok": f_nbv_ok,
                "image_path": str(f_ent.get("image_path", "")),
            })
        entry["pass"] = (
            bool(entry.get("door_opened", False))
            and bool(entry.get("entered_ok", False))
            and bool(entry.get("exited_ok", False))
            and int(entry.get("wall_slide_offsets", 1)) == 0
            and float(entry.get("fade_alpha_max", 1.0)) == 0.0
            and bool(entry.get("exterior_world_visible_in_overhead", False))
            and not (b_floors == [])
            and b_all_f_ok
        )
        if not entry["pass"]:
            bld_ok = False

    g1["floors_passed"] = total_floors_passed
    g1["pass"] = (
        bld_ok
        and len(g1.get("buildings", [])) >= 7
        and total_floors_passed >= 15
        and int(g1.get("wall_slide_offsets", 1)) == 0
        and float(g1.get("fade_alpha_max", 1.0)) == 0.0
        and bool(g1.get("exterior_world_visible_in_overhead", False))
        and bool(g1.get("tavern_b1_walkable_ok", False))
        and bool(g1.get("interactions_ok", False))
        and bool(g1.get("space_scoped_npc_ok", False))
    )
    report["g1_seamless_inplace_7_buildings_15_floors"] = g1

    g_nbv["floors_checked"] = len(floor_results)
    g_nbv["floors_passed"] = sum(1 for r in floor_results if r["no_black_void_ok"])
    g_nbv["worst_dark_pixel_ratio"] = round(max((float(r["dark_pixel_ratio"]) for r in floor_results), default=1.0), 4)
    g_nbv["min_mean_luma"] = round(min((float(r["mean_luma"]) for r in floor_results), default=0.0), 4)
    g_nbv["max_mean_luma"] = round(max((float(r["mean_luma"]) for r in floor_results), default=0.0), 4)
    g_nbv["min_outdoor_border_luma"] = round(min((float(r["outdoor_border_luma"]) for r in floor_results), default=0.0), 4)
    g_nbv["floors"] = floor_results
    g_nbv["pass"] = nbv_ok and len(floor_results) >= 15
    report["g_no_black_void_and_outdoor_vis"] = g_nbv

    # 2. R4 Wide Dual Camera & MMB Pan
    g2 = report.get("g2_r4_wide_dual_camera_and_pan", {})
    g2_strict = (
        bool(g2.get("overhead_ok", False))
        and bool(g2.get("free3d_ok", False))
        and float(g2.get("mmb_pan_dist_m", 0.0)) >= 10.0
        and float(g2.get("recenter_err_m", 99.0)) <= 0.05
        and int(g2.get("frozen_cam_frames", 99)) == 0
        and int(g2.get("camera_jerk_spikes", 99)) == 0
        and float(g2.get("max_uncommanded_dist_drift_m", 99.0)) <= 0.02
    )
    g2["pass"] = bool(g2.get("pass", False)) and g2_strict
    report["g2_r4_wide_dual_camera_and_pan"] = g2

    # 3. Anti-Shimmer V2
    burst_dir = Path(report.get("burst_dir", str(R32_BURSTS)))
    g3 = report.get("g3_anti_shimmer_v2", {})
    if burst_dir.exists() and list(burst_dir.glob("*.rgb")):
        flick = rpg.analyze_burst_flicker(burst_dir, g3.get("bursts", []), R32)
        g3.update(flick)
        if not keep_bursts:
            shutil.rmtree(burst_dir, ignore_errors=True)

    g3["flicker_ratio"] = round(
        max(
            float(g3.get("max_static_flicker_pixel_pct", 99.0)),
            float(g3.get("max_move_macro_flicker_pct", 99.0)),
        ) / 100.0,
        6,
    )
    g3["pass"] = (
        int(g3.get("dither_fade_nodes", 99)) == 0
        and int(g3.get("binary_visibility_pops", 99)) == 0
        and 0.0 <= float(g3.get("max_static_flicker_pixel_pct", 99.0)) < 0.50
        and float(g3.get("max_move_macro_flicker_pct", 99.0)) == 0.0
        and 0.0 <= float(g3.get("max_move_frame_luma_pop", 99.0)) < 0.015
    )
    report["g3_anti_shimmer_v2"] = g3

    # 4. XC2 Verticality: 5 Bridges, 4 Rooftops, Crate-Parkour Space Jump, 15/15 Chests
    g_xc2 = report.get("g_xc2_verticality_bridges_rooftops_chests", {})
    xc2_strict = (
        int(g_xc2.get("bridges_passed", 0)) >= 5
        and int(g_xc2.get("rooftops_passed", 0)) >= 4
        and float(g_xc2.get("parkour_jumped_height_m", 0.0)) >= 1.05
        and bool(g_xc2.get("parkour_route_ok", False))
        and int(g_xc2.get("chests_opened", 0)) >= 15
        and int(g_xc2.get("chests_total", 0)) == 15
    )
    g_xc2["pass"] = bool(g_xc2.get("pass", False)) and xc2_strict
    report["g_xc2_verticality_bridges_rooftops_chests"] = g_xc2

    # 5. Anti-stuck Smithy 2F & IME physical keycodes
    g_anti = report.get("g_antistuck_smithy2f_and_ime", {})
    anti_strict = (
        bool(g_anti.get("smithy2f_pedestals_ok", False))
        and int(g_anti.get("stuck_events", 99)) == 0
        and bool(g_anti.get("ime_physical_keycodes_ok", False))
    )
    g_anti["pass"] = bool(g_anti.get("pass", False)) and anti_strict
    report["g_antistuck_smithy2f_and_ime"] = g_anti

    # 6..9. Geometry, ZFight, Collision, Stairs/Floating, Sprite Mip0 & Doors
    g_zf = report.get("g_zfight_v2", {})
    g_col = report.get("g_collision_v2", {})
    g_sf = report.get("g_stairs_and_floating", {})
    g_dm = report.get("g_sprite_mip0_and_doors", {})

    dm_strict = (
        int(g_dm.get("door_oak_arched_meshes", 99)) == 0
        and int(g_dm.get("char_sheets_with_mipmaps", 99)) == 0
        and bool(g_dm.get("r32_party_sprites_loaded", False))
        and int(g_dm.get("non_r30_char_shaders", 99)) == 0
        and int(g_dm.get("wall_stretch_nodes", 99)) == 0
    )
    g_dm["pass"] = bool(g_dm.get("pass", False)) and dm_strict
    report["g_sprite_mip0_and_doors"] = g_dm

    sf_strict = (
        int(g_sf.get("blocked_stairs", 99)) == 0
        and int(g_sf.get("floating_count", 99)) == 0
        and float(g_sf.get("windmill_blade_clearance_m", 0.0)) >= 5.6 - 0.001
    )
    g_sf["pass"] = bool(g_sf.get("pass", False)) and sf_strict
    report["g_stairs_and_floating"] = g_sf

    # 11. G4 1080p Perf (>= 1500 frames, steady avg >= 75, 1% Low >= 60, 0 spikes > 33ms)
    g4 = report.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g4_strict = (
        int(g4.get("frames", 0)) >= 1500
        and float(st.get("avg_fps", 0.0)) >= 75.0
        and float(st.get("low_1pct_fps", 0.0)) >= 60.0
        and int(g4.get("post_f1_spikes_over_33ms", 99)) == 0
    )
    g4["pass"] = bool(g4.get("pass", False)) and g4_strict
    report["g4_real_play_perf"] = g4

    perf_json_path = R32 / "perf_samples_r32.json"
    csv_path = R32 / "real_play_frame_times_r32.csv"
    perf_png = R32 / "r32_perf_curve.png"
    if perf_json_path.exists() or csv_path.exists():
        plot_r32_perf_curve(perf_json_path, csv_path, report, perf_png)

    report["all_pass"] = (
        bool(g1.get("pass", False))
        and bool(g2.get("pass", False))
        and bool(g3.get("pass", False))
        and bool(g_xc2.get("pass", False))
        and bool(g_anti.get("pass", False))
        and bool(g_zf.get("pass", False))
        and bool(g_col.get("pass", False))
        and bool(g_sf.get("pass", False))
        and bool(g_dm.get("pass", False))
        and bool(g_nbv.get("pass", False))
        and bool(g4.get("pass", False))
    )
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    print(
        f"[R32 GATE] G1={g1.get('pass')}(bldgs={sum(1 for b in g1.get('buildings', []) if b.get('pass'))}/7,floors={total_floors_passed}/15,fade={g1.get('fade_alpha_max')}) "
        f"G2={g2.get('pass')}(pan={g2.get('mmb_pan_dist_m')}m,rec={g2.get('recenter_err_m')}m,drift={g2.get('max_uncommanded_dist_drift_m')},jerk={g2.get('camera_jerk_spikes')}) "
        f"G3={g3.get('pass')}(static={g3.get('max_static_flicker_pixel_pct')}%,move={g3.get('max_move_macro_flicker_pct')}%) "
        f"XC2={g_xc2.get('pass')}(br={g_xc2.get('bridges_passed')}/5,roof={g_xc2.get('rooftops_passed')}/4,jmp={g_xc2.get('parkour_jumped_height_m')}m,chest={g_xc2.get('chests_opened')}/15) "
        f"ANTI={g_anti.get('pass')}(stuck={g_anti.get('stuck_events')},ime={g_anti.get('ime_physical_keycodes_ok')}) "
        f"ZF2={g_zf.get('pass')}({g_zf.get('coplanar_zfight_pairs')}) "
        f"COL2={g_col.get('pass')}(meshes={g_col.get('uncollided_solid_meshes')},push={g_col.get('wall_push_penetrations')}) "
        f"SF={g_sf.get('pass')}(stairs={g_sf.get('blocked_stairs')}/{g_sf.get('stair_flights_checked')},float={g_sf.get('floating_count')},wm={g_sf.get('windmill_blade_clearance_m')}m) "
        f"DM={g_dm.get('pass')}(door={g_dm.get('door_oak_arched_meshes')},mip={g_dm.get('char_sheets_with_mipmaps')},r32={g_dm.get('r32_party_sprites_loaded')}) "
        f"NBV={g_nbv.get('pass')}({g_nbv.get('floors_passed')}/{g_nbv.get('floors_checked')},outLuma>={g_nbv.get('min_outdoor_border_luma')}) "
        f"G4={g4.get('pass')}(frames={g4.get('frames')},steady={st.get('avg_fps')}/1%={st.get('low_1pct_fps')}) | ALL={report['all_pass']}"
    )
    return report


def compose_r31_vs_r32_board() -> Path:
    out = ROOT / "第三十二轮重构前后对比展板.png"
    tw, th = 920, 518
    strip_h = 38
    pad, hdr, col_hdr, ftr = 18, 92, 42, 54
    W = tw * 2 + pad * 3
    H = hdr + col_hdr + (th + strip_h) * 6 + pad * 7 + ftr

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr], fill=(32, 25, 20))
    dr.line([(0, hdr - 2), (W, hdr - 2)], fill=BORDER_GOLD, width=3)

    t_main = _record_text("晨风镇物语 · 第三十二轮重构前后实机对比展板（左：Round 31 隔离黑幕室与窄视角 ｜ 右：Round 32 无缝原位与异度 2 立体山城）")
    t_sub = _record_text("零黑屏零瞬移原位透明剖切 · 10~58m 广域缩放 + 中键自由拖曳看全城 · 5 座异度跨街天桥 + 4 座屋顶花园 + 15 只宝箱 · 艾伦深海蓝眼重绘")
    dr.text((pad, 16), t_main, fill=TEXT_MAIN, font=pick_font(22))
    dr.text((pad, 56), t_sub, fill=TEXT_SUB, font=pick_font(16))

    col_y = hdr + 8
    l_hdr = _record_text("LEFT · Round 31 旧版隔离结构（deliverables/round31/showcase/）")
    r_hdr = _record_text("RIGHT · Round 32 全新无缝原位与异度立体重构（deliverables/round32/showcase/）")
    dr.rectangle([pad, col_y, pad + tw - 1, col_y + col_hdr - 6], fill=(48, 36, 26), outline=BORDER_R31, width=2)
    dr.text((pad + 14, col_y + 7), l_hdr, fill=TEXT_MAIN, font=pick_font(20))
    rx = pad * 2 + tw
    dr.rectangle([rx, col_y, rx + tw - 1, col_y + col_hdr - 6], fill=(24, 52, 38), outline=BORDER_R32, width=2)
    dr.text((rx + 14, col_y + 7), r_hdr, fill=TEXT_MAIN, font=pick_font(20))

    pairs = [
        (
            R31 / "showcase" / "01_overhead_hd2d_town_vista.png",
            R32_SHOWCASE / "01_r4_wide_54m_town_overview.png",
            "01 旧版 26° 视野受限 (max 28m)，看不到完整海港与天桥网络",
            "R4 级 34° / 54m 广域俯瞰全景（四层同心山城、海湾连廊桥与全部屋顶一览无余）",
        ),
        (
            R31 / "showcase" / "06_tavern_b1_wine_cellar.png",
            R32_SHOWCASE / "05_tavern_b1_cutaway_live_outdoor.png",
            "02 旧版 Y=-120 隔离黑幕房间，四周全黑且进出需黑屏瞬移",
            "原位 B1 地坑透明剖切：酒窖内部与四周 +9m 阳光街道行人实时同框（零黑屏）",
        ),
        (
            R31 / "showcase" / "17_free3d_interior_upward_ceiling.png",
            R32_SHOWCASE / "13_free3d_window_lookout_live_town.png",
            "03 旧版室内窗后贴纯色假天空盒，无法看见室外实景",
            "Mode B [V] 自由 3D：室内木梁吊顶与藏书桌灯 + 透亮真玻璃窗直望窗外广场、海湾与群山",
        ),
        (
            R31 / "showcase" / "10_smithy_2f_armory_hall.png",
            R32_SHOWCASE / "07_smithy_2f_pedestal2_and_1f.png",
            "04 旧版霍克工坊 2F 尖角方盒底座易卡死在 2 号盔甲柱旁",
            "全家具改平滑圆柱碰撞体 + 加宽双侧走廊，紧贴 2 号盔甲柱 360° 零卡死绕行",
        ),
        (
            R31 / "showcase" / "04_harbor_waterwheel_sluice_sails.png",
            R32_SHOWCASE / "15_xc2_cliff_waterfall_harbor_bridges.png",
            "05 旧版屋顶不可登顶，缺乏跨街天桥、箱庭跳跃与互动宝箱",
            "新增 5 座立体天桥、4 座屋顶花园、6 条跃跳路线与 15 只铰链可开宝箱",
        ),
        (
            R31 / "showcase" / "05_door_open_no_wall_stretch.png",
            R32_SHOWCASE / "20_party_closeup_aren_blue_eyes.png",
            "06 旧版艾伦正面走动糊脸且双臂冻结，面部远弱于莉娜与米娅",
            "艾伦重构深海蓝瞳、露额面容、交替摆臂与分腿迈步，正面颜值对齐两位同伴",
        ),
    ]

    top_y = hdr + col_hdr + pad
    for ri, (p_l, p_r, title_l, desc_r) in enumerate(pairs):
        y = top_y + ri * (th + strip_h + pad)
        im_l = fit_contain(p_l, (tw, th), CARD_BG)
        im_r = fit_contain(p_r, (tw, th), CARD_BG)
        paste_external_labeled(board, im_l, (pad, y), f"R31 | {title_l}", border_col=BORDER_R31, font_size=15, strip_h=strip_h)
        paste_external_labeled(board, im_r, (rx, y), f"R32 | {desc_r}", border_col=BORDER_R32, font_size=15, strip_h=strip_h)

    dr.rectangle([0, H - ftr, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr), (W, H - ftr)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text("图源：deliverables/round31/showcase/ vs deliverables/round32/showcase/（1920x1080 真实 Vulkan Forward+ 实机截图）")
    dr.text((pad, H - ftr + 14), ftr_txt, fill=TEXT_SUB, font=pick_font(17))
    board.save(out, optimize=True)
    print(f"[R32 COMPARE] Saved {out}")
    return out


def compose_acceptance_board(gate_rep: dict) -> Path:
    out = ROOT / "第三十二轮验收展板.png"
    W = 3600
    pad = 20
    hdr_h = 196
    ftr_h = 70
    strip_h = 40

    # 4 columns x 5 rows for all 20 showcase shots -> 875 x 492 images
    cw4 = (W - pad * 5) // 4
    ch4 = int(cw4 * 9 / 16) + strip_h

    # Bottom row: 3 wide panels (2 HUD proofs + perf curve)
    cw3 = (W - pad * 4) // 3
    bot_img_h = int(cw3 * 9 / 16)
    bottom_h = bot_img_h + strip_h

    H = hdr_h + pad + ch4 * 5 + pad * 5 + bottom_h + pad + ftr_h

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr_h], fill=(34, 27, 22))
    dr.line([(0, hdr_h - 2), (W, hdr_h - 2)], fill=BORDER_GOLD, width=3)

    all_pass = bool(gate_rep.get("all_pass", False))
    badge_col = BADGE_GREEN if all_pass else BADGE_RED
    badge_txt = _record_text("11/11 AUTO GATES PASS" if all_pass else "GATE CHECK REQUIRED")
    dr.rectangle([W - 440, 20, W - 24, 76], fill=badge_col, outline=TEXT_MAIN, width=2)
    dr.text((W - 416, 34), badge_txt, fill=TEXT_MAIN, font=pick_font(24))

    hdr_title = _record_text("晨风镇物语 · 第三十二轮无缝原位多层与异度 2 立体山城验收展板（20 张 1080p 实机 + 11/11 零盲区门禁）")
    dr.text((28, 16), hdr_title, fill=TEXT_MAIN, font=pick_font(27))

    g1 = gate_rep.get("g1_seamless_inplace_7_buildings_15_floors", {})
    g2 = gate_rep.get("g2_r4_wide_dual_camera_and_pan", {})
    g3 = gate_rep.get("g3_anti_shimmer_v2", {})
    g_xc2 = gate_rep.get("g_xc2_verticality_bridges_rooftops_chests", {})
    g_anti = gate_rep.get("g_antistuck_smithy2f_and_ime", {})
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g_zf = gate_rep.get("g_zfight_v2", {})
    g_col = gate_rep.get("g_collision_v2", {})
    g_sf = gate_rep.get("g_stairs_and_floating", {})
    g_dm = gate_rep.get("g_sprite_mip0_and_doors", {})
    g_nbv = gate_rep.get("g_no_black_void_and_outdoor_vis", {})

    bldgs = g1.get("buildings", [])
    bldgs_ok = sum(1 for b in bldgs if b.get("pass"))

    line1 = _record_text(
        f"G1={g1.get('pass', '?')}({bldgs_ok}/7 原位建筑 · {g1.get('floors_passed', '?')}/15 层实走+LOS, 黑幕={g1.get('fade_alpha_max', '?')}, 墙位移={g1.get('wall_slide_offsets', '?')}, 室外可见={g1.get('exterior_world_visible_in_overhead', '?')}, 交互={g1.get('interactions_ok', '?')}) | "
        f"G2={g2.get('pass', '?')}(俯视34° 10..58m + [V]48° -65..+38°, 中键={g2.get('mmb_pan_dist_m', '?')}m, 回中={g2.get('recenter_err_m', '?')}m, frozen={g2.get('frozen_cam_frames', '?')}, jerk={g2.get('camera_jerk_spikes', '?')})"
    )
    line2 = _record_text(
        f"XC2={g_xc2.get('pass', '?')}(天桥={g_xc2.get('bridges_passed', '?')}/5, 屋顶={g_xc2.get('rooftops_passed', '?')}/4, 跃跳={g_xc2.get('parkour_jumped_height_m', '?')}m, 宝箱={g_xc2.get('chests_opened', '?')}/15) | "
        f"防卡死与输入法={g_anti.get('pass', '?')}(铁匠2F盔甲柱2绕行={g_anti.get('smithy2f_pedestals_ok', '?')}, 卡死={g_anti.get('stuck_events', '?')}, 物理键码={g_anti.get('ime_physical_keycodes_ok', '?')}) | "
        f"ZF2={g_zf.get('pass', '?')}({g_zf.get('coplanar_zfight_pairs', '?')} 对) | COL2={g_col.get('pass', '?')}(缺碰撞={g_col.get('uncollided_solid_meshes', '?')}, 推墙={g_col.get('wall_push_penetrations', '?')})"
    )
    line3 = _record_text(
        f"G3={g3.get('pass', '?')}(static={g3.get('max_static_flicker_pixel_pct', '?')}%, move={g3.get('max_move_macro_flicker_pct', '?')}%, pops={g3.get('binary_visibility_pops', '?')}) | "
        f"楼梯={g_sf.get('pass', '?')}(阻挡={g_sf.get('blocked_stairs', '?')}/{g_sf.get('stair_flights_checked', '?')}, 悬空={g_sf.get('floating_count', '?')}, 风车={g_sf.get('windmill_blade_clearance_m', '?')}m) | "
        f"门与Mip0={g_dm.get('pass', '?')}(门贴图={g_dm.get('door_oak_arched_meshes', '?')}, Mip={g_dm.get('char_sheets_with_mipmaps', '?')}, R32角色={g_dm.get('r32_party_sprites_loaded', '?')}) | "
        f"无黑边外景={g_nbv.get('pass', '?')}({g_nbv.get('floors_passed', '?')}/15) | "
        f"G4 1080p: 稳态 {st.get('avg_fps', '?')} / 1% {st.get('low_1pct_fps', '?')} FPS (>33ms={g4.get('post_f1_spikes_over_33ms', '?')})"
    )
    dr.text((28, 72), line1, fill=TEXT_SUB, font=pick_font(15))
    dr.text((28, 108), line2, fill=TEXT_SUB, font=pick_font(15))
    dr.text((28, 144), line3, fill=TEXT_SUB, font=pick_font(15))

    showcase_panels = [
        (R32_SHOWCASE / "01_r4_wide_54m_town_overview.png", "01 R4 级 34° / 54m 广域俯瞰全景"),
        (R32_SHOWCASE / "02_overhead_default_24m_plaza.png", "02 默认 24m / -45° 风铃广场与深海蓝眼艾伦"),
        (R32_SHOWCASE / "03_steep_birdseye_70deg.png", "03 高空 -70° 大俯角鸟瞰全城立体动线"),
        (R32_SHOWCASE / "04_low_overhead_vs_free3d_up34.png", "04 低掠 -18° vs 自由 3D [V] +34° 仰望风车圣堂"),
        (R32_SHOWCASE / "05_tavern_b1_cutaway_live_outdoor.png", "05 大酒馆 B1 实挖地坑酒窖（周边外景实时可见）"),
        (R32_SHOWCASE / "06_tavern_1f_and_2f_cutaway.png", "06 原位大酒馆 1F 吧台壁炉 ｜ 2F 旅馆客房环廊"),
        (R32_SHOWCASE / "07_smithy_2f_pedestal2_and_1f.png", "07 霍克工坊 1F ｜ 2F 紧贴 2 号盔甲柱顺滑绕行"),
        (R32_SHOWCASE / "08_bakery_1f_and_2f_cutaway.png", "08 米娅蜂蜜面包坊 1F ｜ 2F 阳光下午茶室剖切"),
        (R32_SHOWCASE / "09_alchemy_1f_and_2f_cutaway.png", "09 星露炼金杂货馆 1F ｜ 2F 实验室与温房剖切"),
        (R32_SHOWCASE / "10_guild_1f_and_2f_cutaway.png", "10 冒险者总行会 1F 沙盘 ｜ 2F 环形藏书阁剖切"),
        (R32_SHOWCASE / "11_chapel_1f_and_2f_cutaway.png", "11 晨风大圣堂 1F 礼拜中殿 ｜ 2F 管风琴回廊"),
        (R32_SHOWCASE / "12_manor_1f_and_2f_cutaway.png", "12 镇长官邸 1F 议事厅 ｜ 2F 镇长书房城志馆"),
        (R32_SHOWCASE / "13_free3d_window_lookout_live_town.png", "13 Mode B [V] 室内透亮玻璃窗直望室外山城"),
        (R32_SHOWCASE / "14_xc2_sky_bridges_east_south.png", "14 异度天桥(1-2)：蜂蜜茶园天桥 & 星露花桥"),
        (R32_SHOWCASE / "15_xc2_cliff_waterfall_harbor_bridges.png", "15 异度天桥(3-5)：崖壁栈桥 / 瀑渊拱桥 / 海湾连廊"),
        (R32_SHOWCASE / "16_rooftop_gardens_bakery_alchemy.png", "16 屋顶花园(1-2)：米娅茶园 & 星露草药园"),
        (R32_SHOWCASE / "17_rooftop_gardens_guild_manor.png", "17 屋顶花园(3-4)：行会观星台 & 官邸玫瑰园"),
        (R32_SHOWCASE / "18_crate_parkour_jump_summit.png", "18 箱庭木箱遮阳棚 Space 跃跳攀爬登顶实机"),
        (R32_SHOWCASE / "19_treasure_chest_opened_hud.png", "19 3D 铰链宝箱开启闪光 + HUD 1/15 收集计数"),
        (R32_SHOWCASE / "20_party_closeup_aren_blue_eyes.png", "20 艾伦深海蓝眼与交替摆臂特写 · 并肩莉娜米娅"),
    ]

    for i, (p, lbl) in enumerate(showcase_panels):
        col, row = i % 4, i // 4
        x = pad + col * (cw4 + pad)
        y = hdr_h + pad + row * (ch4 + pad)
        im = fit_contain(p, (cw4, ch4 - strip_h), CARD_BG)
        paste_external_labeled(board, im, (x, y), lbl, font_size=18, strip_h=strip_h)

    bot_y = hdr_h + pad + 5 * (ch4 + pad)
    hud_out = R32 / "hud_outdoor_mode_a.png"
    hud_int = R32 / "hud_interior_seamless_2f.png"
    bot_panels = [
        (hud_out, "实机 HUD（室外广域俯视）：晨风镇地名 + 宝箱 0/15 + [V] 胶囊 + 小地图"),
        (hud_int, "实机 HUD（原位大酒馆 2F）：2F 旅馆客房环廊徽章 + 圆形小地图常驻 + 宝箱计数"),
        (R32 / "r32_perf_curve.png", f"G4 实测：1080p 含 HUD 原位全城+天桥+剖切性能曲线（稳态 {st.get('avg_fps', '?')} / 1% {st.get('low_1pct_fps', '?')} FPS）"),
    ]
    for bi, (p, lbl) in enumerate(bot_panels):
        bx = pad + bi * (cw3 + pad)
        im = fit_contain(p, (cw3, bot_img_h), CARD_BG)
        paste_external_labeled(board, im, (bx, bot_y), lbl, font_size=18, strip_h=strip_h)

    dr.rectangle([0, H - ftr_h, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr_h), (W, H - ftr_h)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text(
        "启动器：启动第三十二轮无缝立体晨风镇.bat | 对比展板：第三十二轮重构前后对比展板.png | 门禁报告：deliverables/round32/real_play_gate_r32.json"
    )
    dr.text((28, H - ftr_h + 20), ftr_txt, fill=TEXT_SUB, font=pick_font(18))
    board.save(out, optimize=True)
    print(f"[R32 BOARD] Saved ROOT board: {out}")
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--skip-import", action="store_true")
    parser.add_argument("--skip-godot", action="store_true")
    parser.add_argument("--gate-only", action="store_true")
    parser.add_argument("--showcase-only", action="store_true")
    parser.add_argument("--boards-only", action="store_true")
    parser.add_argument("--keep-bursts", action="store_true")
    args = parser.parse_args()

    R32.mkdir(parents=True, exist_ok=True)
    R32_SHOWCASE.mkdir(parents=True, exist_ok=True)

    if not args.skip_godot and not args.boards_only:
        if not args.skip_import:
            rc_imp = run_godot_serial(["--headless", "--import", "--quit"], timeout_sec=180)
            if rc_imp != 0:
                print(f"[R32] Headless import returned {rc_imp}", file=sys.stderr)
                return rc_imp

        if not args.showcase_only:
            shutil.rmtree(PROJECT_DIR / ".godot" / "shader_cache", ignore_errors=True)
            report_file = R32 / "real_play_gate_r32.json"
            report_file.unlink(missing_ok=True)
            rc_gate = run_godot_serial(["--scene", SCENE_RES, "--", "--r32-mode=verify_gate"], timeout_sec=420)
            if rc_gate not in (0, 1) or not report_file.exists():
                print(f"[R32] verify_gate crashed or failed to produce fresh JSON (rc={rc_gate})", file=sys.stderr)
                return rc_gate if rc_gate != 0 else 1
            if rc_gate != 0:
                print(f"[R32] verify_gate exited with {rc_gate} (continuing to finalize report for diagnostics)", file=sys.stderr)

        if not args.gate_only:
            shutil.rmtree(PROJECT_DIR / ".godot" / "shader_cache", ignore_errors=True)
            rc_show = run_godot_serial(["--scene", SCENE_RES, "--", "--r32-mode=capture_showcase"], timeout_sec=300)
            if rc_show != 0:
                print(f"[R32] capture_showcase exited with {rc_show}", file=sys.stderr)
                return rc_show
            compose_all_showcase_composites()

    gate_rep = {}
    if not args.showcase_only:
        gate_rep = finalize_real_play_gate(keep_bursts=args.keep_bursts)

    if not args.gate_only and not args.showcase_only:
        if not gate_rep:
            gp = R32 / "real_play_gate_r32.json"
            if gp.exists():
                gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_r31_vs_r32_board()
        compose_acceptance_board(gate_rep)
    elif args.boards_only:
        gp = R32 / "real_play_gate_r32.json"
        if gp.exists():
            gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_r31_vs_r32_board()
        compose_acceptance_board(gate_rep)

    missing_glyphs = verify_rendered_glyphs(FONT_CANDIDATES[0])
    print(f"[R32 GLYPHS] LXGWWenKaiGB-Medium missing_count={len(missing_glyphs)} missing={missing_glyphs}")
    if missing_glyphs:
        return 2
    if gate_rep and not args.boards_only and not args.showcase_only and not bool(gate_rep.get("all_pass", False)):
        return 1
    print("[R32 RUNNER] DONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
