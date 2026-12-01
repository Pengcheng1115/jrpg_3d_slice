"""Round 6 Capture, Comparison-Sheet Compositing & Audio-Synced Movie Muxer.

Usage:
    python tools/round6_capture_and_mux.py --captures-only
    python tools/round6_capture_and_mux.py --video-only
    python tools/round6_capture_and_mux.py --all
"""

from __future__ import annotations

import argparse
from fractions import Fraction
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import time

import av
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
GODOT_PROJECT = ROOT / "godot_project"
GODOT_EXE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")

RAW_DIR = ROOT / "scratch" / "r6_captures"
DELIV_DIR = ROOT / "deliverables" / "round6"
MOVIE_AVI = ROOT / "scratch" / "r6_movie.avi"
MASTER_WAV = ROOT / "scratch" / "r6_master.wav"
OUT_MP4 = DELIV_DIR / "r6_full_gameplay_60s_with_audio.mp4"

FONT_CN = GODOT_PROJECT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
FONT_EN = GODOT_PROJECT / "assets" / "fonts" / "round5_ui" / "Bitter-Bold.ttf"


def load_font(size: int, prefer_en: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    order = (FONT_EN, FONT_CN) if prefer_en else (FONT_CN, FONT_EN)
    for p in order:
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def run_cmd(cmd: list[str], label: str) -> float:
    print(f"[RUN] {label}: {' '.join(cmd)}")
    t0 = time.perf_counter()
    proc = subprocess.run(cmd, cwd=str(ROOT), capture_output=False)
    dt = time.perf_counter() - t0
    if proc.returncode != 0:
        raise RuntimeError(f"{label} failed with exit code {proc.returncode}")
    print(f"[OK] {label} finished in {dt:.2f}s")
    return dt


def run_godot_captures() -> dict:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    DELIV_DIR.mkdir(parents=True, exist_ok=True)
    cmd = [
        str(GODOT_EXE),
        "--path",
        str(GODOT_PROJECT),
        "--",
        "--capture-r6",
        "--verify-edge",
        f"--capture-dir={RAW_DIR}",
    ]
    run_cmd(cmd, "Godot --capture-r6")
    report_path = RAW_DIR / "r6_capture_report.json"
    if not report_path.exists():
        raise FileNotFoundError(f"Missing capture report: {report_path}")
    return json.loads(report_path.read_text(encoding="utf-8"))


def _draw_panel_card(
    canvas: Image.Image,
    draw: ImageDraw.ImageDraw,
    img_path: Path,
    box_x: int,
    box_y: int,
    tile_w: int,
    tile_h: int,
    caption: str,
    f_lbl: ImageFont.FreeTypeFont,
    accent: tuple[int, int, int] = (176, 132, 72),
) -> None:
    if not img_path.exists():
        raise FileNotFoundError(f"Missing raw capture image: {img_path}")
    im = Image.open(img_path).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
    draw.rectangle(
        [box_x - 3, box_y - 3, box_x + tile_w + 3, box_y + tile_h + 40],
        fill=(42, 31, 22),
        outline=accent,
        width=2,
    )
    canvas.paste(im, (box_x, box_y))
    draw.text((box_x + 12, box_y + tile_h + 8), caption, font=f_lbl, fill=(246, 232, 200))


def build_two_panel_sheet(
    title: str,
    subtitle: str,
    left_img: Path,
    left_cap: str,
    right_img: Path,
    right_cap: str,
    out_path: Path,
    tile_w: int = 910,
    tile_h: int = 512,
) -> None:
    pad = 24
    header_h = 84
    cap_h = 44
    w = tile_w * 2 + pad * 3
    h = header_h + tile_h + cap_h + pad * 2
    canvas = Image.new("RGB", (w, h), (26, 20, 15))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(30)
    f_sub = load_font(19)
    f_lbl = load_font(20)

    draw.text((pad, 14), title, font=f_title, fill=(248, 226, 174))
    draw.text((pad, 52), subtitle, font=f_sub, fill=(208, 192, 162))

    _draw_panel_card(canvas, draw, left_img, pad, header_h, tile_w, tile_h, left_cap, f_lbl)
    _draw_panel_card(canvas, draw, right_img, pad * 2 + tile_w, header_h, tile_w, tile_h, right_cap, f_lbl)

    canvas.save(out_path)
    print(f"[SAVED] {out_path} ({canvas.size[0]}x{canvas.size[1]})")


def build_1080p_vs_1440p_sheet(report: dict) -> None:
    p1080 = RAW_DIR / "battle_scale_125.png"
    p1440 = RAW_DIR / "battle_1440p_125.png"
    im1080 = Image.open(p1080).convert("RGB")
    im1440 = Image.open(p1440).convert("RGB")

    pad = 24
    header_h = 86
    thumb_w, thumb_h = 912, 513
    crop_w, crop_h = 446, 298
    w = thumb_w * 2 + pad * 3
    h = header_h + thumb_h + 44 + crop_h + 48 + pad

    canvas = Image.new("RGB", (w, h), (26, 20, 15))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(30)
    f_sub = load_font(19)
    f_lbl = load_font(19)

    a1080 = report.get("audit_1080p_125", {})
    a1440 = report.get("audit_1440p_125", {})
    ov1080 = int(a1080.get("overlap_count", -1))
    ov1440 = int(a1440.get("overlap_count", -1))
    clr1080 = float(a1080.get("min_party_panel_clearance_px", 0.0))
    clr1440 = float(a1440.get("min_party_panel_clearance_px", 0.0))

    draw.text((pad, 14), "1.25x 全局 UI 多分辨率零重叠实机验证 (1920x1080 vs 2560x1440)", font=f_title, fill=(248, 226, 174))
    draw.text(
        (pad, 52),
        f"角色-UI 重叠计数: 1080p = {ov1080} | 1440p = {ov1440} | 状态栏最小净空: 1080p {clr1080:.1f}px / 1440p {clr1440:.1f}px",
        font=f_sub,
        fill=(146, 232, 168) if (ov1080 == 0 and ov1440 == 0) else (255, 130, 110),
    )

    _draw_panel_card(
        canvas,
        draw,
        p1080,
        pad,
        header_h,
        thumb_w,
        thumb_h,
        f"1920x1080 @ 1.25x UI Scale (Overlap={ov1080})",
        f_lbl,
    )
    _draw_panel_card(
        canvas,
        draw,
        p1440,
        pad * 2 + thumb_w,
        header_h,
        thumb_w,
        thumb_h,
        f"2560x1440 SubViewport @ 1.25x UI Scale (Overlap={ov1440})",
        f_lbl,
    )

    # 2x pixel crops around Bottom-Right PartyStatusPanel (scaled 1.25x anchor pivot)
    sx = im1440.width / 1920.0
    sy = im1440.height / 1080.0
    crop_box_1080 = (1130, 620, 1353, 769)  # 223x149 -> 2x = 446x298
    crop_box_1440 = (
        int(1130 * sx),
        int(620 * sy),
        int(1353 * sx),
        int(769 * sy),
    )
    z1080 = im1080.crop(crop_box_1080).resize((crop_w, crop_h), Image.Resampling.NEAREST)
    z1440 = im1440.crop(crop_box_1440).resize((crop_w, crop_h), Image.Resampling.LANCZOS)

    y_crop = header_h + thumb_h + 52
    for idx, (zimg, cap) in enumerate([
        (z1080, "1080p 状态面板与艾伦脚底净空 2x 局部对比"),
        (z1440, "1440p 高分抗锯齿边缘与汉字字号清晰度局部对比"),
    ]):
        cx = pad + idx * (pad + thumb_w)
        draw.rectangle([cx - 3, y_crop - 3, cx + crop_w + 3, y_crop + crop_h + 36], fill=(42, 31, 22), outline=(146, 108, 62), width=2)
        canvas.paste(zimg, (cx, y_crop))
        draw.text((cx + 10, y_crop + crop_h + 6), cap, font=f_lbl, fill=(238, 220, 184))

    out_path = DELIV_DIR / "r6_01b_ui_scale_1080p_vs_1440p.png"
    canvas.save(out_path)
    print(f"[SAVED] {out_path} ({canvas.size[0]}x{canvas.size[1]})")


def build_5elements_grid() -> None:
    tiles = [
        (DELIV_DIR / "r6_08a_wind.png", "风属性 Wind · 烈风斩青碧风旋与切割刃"),
        (DELIV_DIR / "r6_08b_fire.png", "火属性 Fire · 铁卫震击焰柱与火星飞溅"),
        (DELIV_DIR / "r6_08c_ice.png", "冰属性 Ice · 骸骨法师寒冰晶簇与霜雾"),
        (DELIV_DIR / "r6_08d_lightning.png", "雷属性 Lightning · 高亮电弧分叉雷击"),
        (DELIV_DIR / "r6_08e_light.png", "光属性 Light + Healing Motes · 莉娜星辉愈疗"),
    ]
    tw, th = 620, 349
    pad = 22
    header_h = 84
    cap_h = 42
    w = tw * 3 + pad * 4
    h = header_h + (th + cap_h + pad) * 2 + 8

    canvas = Image.new("RGB", (w, h), (26, 20, 15))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(30)
    f_sub = load_font(19)
    f_lbl = load_font(19)
    f_card = load_font(21)

    draw.text((pad, 14), "Round 6 · 5 大元素 3D 特效与地面法阵实机合集 (Wind / Fire / Ice / Lightning / Light)", font=f_title, fill=(248, 226, 174))
    draw.text((pad, 52), "自定义 Add/Mix Shader · 3D 程序化网格 (风旋漏斗 / 焰柱 / 冰晶簇 / 分叉闪电 / 光柱治疗微粒) · 全 5 属性实机触发", font=f_sub, fill=(208, 192, 162))

    for i, (img_p, cap) in enumerate(tiles):
        r = i // 3
        c = i % 3
        x = pad + c * (tw + pad)
        y = header_h + r * (th + cap_h + pad)
        _draw_panel_card(canvas, draw, img_p, x, y, tw, th, cap, f_lbl)

    # 6th summary card filling bottom-right slot neatly
    sx = pad + 2 * (tw + pad)
    sy = header_h + (th + cap_h + pad)
    draw.rectangle([sx - 3, sy - 3, sx + tw + 3, sy + th + 40], fill=(38, 28, 20), outline=(212, 166, 90), width=2)
    summary_lines = [
        ("实机调用路由清单", (248, 224, 164)),
        ("• Wind: 艾伦【烈风斩】 + 极限合击", (150, 240, 190)),
        ("• Fire: 巴隆【铁卫震击】 + 极限合击", (255, 170, 110)),
        ("• Ice: 骸骨法师【冰晶箭】奇数回合", (150, 225, 255)),
        ("• Lightning: 骸骨法师【雷霆落击】偶数回合", (196, 185, 255)),
        ("• Light: 莉娜【星辉愈疗】 + 治疗微粒", (255, 232, 148)),
        ("• Warm-up: _ready() 预热避免首帧掉帧", (215, 204, 182)),
    ]
    for li, (txt, col) in enumerate(summary_lines):
        draw.text((sx + 28, sy + 32 + li * 44), txt, font=f_card, fill=col)

    out_path = DELIV_DIR / "r6_08_element_vfx_all5_grid.png"
    canvas.save(out_path)
    print(f"[SAVED] {out_path} ({canvas.size[0]}x{canvas.size[1]})")


def build_limit_4panel_sheet() -> None:
    tiles = [
        (RAW_DIR / "limit_01_cutin.png", "Stage 1 · 极限必杀切入 + 裂帛金印【晨风合击】"),
        (RAW_DIR / "limit_02_orbit.png", "Stage 2 · 三人协同三系法阵 + 弧线环绕运镜"),
        (RAW_DIR / "limit_03_impact.png", "Stage 3 · 广角爆发轰击 + 风火光特效 + 屏震/顿帧"),
        (RAW_DIR / "limit_04_dissolve.png", "Stage 4 · 敌人死亡金边像素化消散 (Dissolve Shader)"),
    ]
    tw, th = 910, 512
    pad = 24
    header_h = 84
    cap_h = 44
    w = tw * 2 + pad * 3
    h = header_h + (th + cap_h + pad) * 2 + 8

    canvas = Image.new("RGB", (w, h), (26, 20, 15))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(30)
    f_sub = load_font(19)
    f_lbl = load_font(20)

    draw.text((pad, 14), "Round 6 · 极限必杀【晨风合击】多机位运镜 + 屏震顿帧 + 魔物金边消散", font=f_title, fill=(248, 226, 174))
    draw.text((pad, 52), "BattleCameraDirector 3 段运镜 (Pre-Cutin -> Orbit -> Impact Wide) + Hitstop + Monster Dissolve Shader", font=f_sub, fill=(208, 192, 162))

    for i, (img_p, cap) in enumerate(tiles):
        r = i // 2
        c = i % 2
        x = pad + c * (tw + pad)
        y = header_h + r * (th + cap_h + pad)
        _draw_panel_card(canvas, draw, img_p, x, y, tw, th, cap, f_lbl)

    out_path = DELIV_DIR / "r6_09_limit_camera_sequence.png"
    canvas.save(out_path)
    print(f"[SAVED] {out_path} ({canvas.size[0]}x{canvas.size[1]})")


def composite_all_deliverables(report: dict) -> None:
    DELIV_DIR.mkdir(parents=True, exist_ok=True)
    # 1. r6_01_ui_scale_compare_battle.png
    build_two_panel_sheet(
        "Battle HUD 1.0x vs 1.25x 全局缩放实机对比 (1920x1080)",
        "围绕各角锚点 Pivot 缩放 · 指令/子菜单/回合条/状态栏字号与间距放大 25%，全角色无遮挡",
        RAW_DIR / "battle_scale_100.png",
        "Before: 1.00x UI Scale (默认尺寸)",
        RAW_DIR / "battle_scale_125.png",
        "After: 1.25x UI Scale (Round 6 默认清晰缩放)",
        DELIV_DIR / "r6_01_ui_scale_compare_battle.png",
    )
    # 1b. r6_01b_ui_scale_1080p_vs_1440p.png
    build_1080p_vs_1440p_sheet(report)

    # 2. r6_02_dialogue_spacing_compare.png
    ds = report.get("dialogue_spacing", {})
    bd = float(ds.get("before_dist_m", 0.0))
    ad = float(ds.get("after_dist_m", 0.0))
    build_two_panel_sheet(
        "城镇 NPC 对话防穿模自动退步机制 + 1.25x 羊皮纸气泡对比",
        f"近距离 (<0.70m, 实测 {bd:.2f}m) 触发交互时自动平滑退步至安全距离 (>=1.20m, 实测 {ad:.2f}m) 并面向 NPC",
        RAW_DIR / "dialogue_before.png",
        f"Before: 近距重叠贴脸触发 ({bd:.2f}m < 0.70m)",
        RAW_DIR / "dialogue_after.png",
        f"After: 自动退步至 {ad:.2f}m + 1.25x 清晰气泡",
        DELIV_DIR / "r6_02_dialogue_spacing_compare.png",
    )

    # 5, 6, 7: Hero-exclusive normal attack vs skill
    build_two_panel_sheet(
        "主角 艾伦 (Aren) · 专属普攻二连斩 vs 【烈风斩】动作与特效",
        "独立 Round 6 自定义骨骼动作 (aren_attack / aren_skill) + 多段刀光弧面 + 风属性法阵与爆破",
        RAW_DIR / "hero_aren_attack.png",
        "Normal Attack: aren_attack 双段迅捷剑斩与命中火花",
        RAW_DIR / "hero_aren_skill.png",
        "Skill (烈风斩): aren_skill 青碧风阵与飓风斩击",
        DELIV_DIR / "r6_05_hero_exclusive_actions_aren.png",
    )
    build_two_panel_sheet(
        "重装铁卫 巴隆 (Baron) · 专属重劈 vs 【铁卫震击】动作与特效",
        "独立 Round 6 自定义骨骼动作 (baron_attack / baron_skill) + 重型斩击弧光 + 炎爆与守护姿态",
        RAW_DIR / "hero_baron_attack.png",
        "Normal Attack: baron_attack 蓄力重斩 + 高顿帧火花",
        RAW_DIR / "hero_baron_skill.png",
        "Skill (铁卫震击): baron_skill 烈焰重锤 + 护盾防御",
        DELIV_DIR / "r6_06_hero_exclusive_actions_baron.png",
    )
    build_two_panel_sheet(
        "白魔导 莉娜 (Lina) · 原地法杖施法普攻 vs 【星辉愈疗】动作与特效",
        "修复跑动近战违和感: lina_attack 原地法阵投射光球 | lina_skill 全队光之祝福与金色治疗微粒",
        RAW_DIR / "hero_lina_attack.png",
        "Normal Attack: lina_attack 原地站位咏唱奥术光弹",
        RAW_DIR / "hero_lina_skill.png",
        "Skill (星辉愈疗): lina_skill 圣光阵 + 全员上升治疗微粒",
        DELIV_DIR / "r6_07_hero_exclusive_actions_lina.png",
    )

    # 8. 5-element grid
    build_5elements_grid()

    # 9. Limit Break 4-panel sequence
    build_limit_4panel_sheet()

    # 10. Victory poses & Settlement
    build_two_panel_sheet(
        "战斗胜利演武 · 三人专属胜利定格姿势 & 结算界面",
        "全灭敌方后隐去战斗 UI 并播放 victory.wav 凯旋曲，三人同步展示胜利动作并弹出 1.25x 结算弹窗",
        RAW_DIR / "victory_01_poses.png",
        "Victory Ceremony: 巴隆/艾伦/莉娜三人胜利演武镜头",
        RAW_DIR / "victory_02_settlement.png",
        "Victory Settlement: +120 EXP / +85 G / 治疗草药 x1",
        DELIV_DIR / "r6_10_victory_poses_and_settlement.png",
    )


def record_and_mux_video() -> dict:
    DELIV_DIR.mkdir(parents=True, exist_ok=True)
    MOVIE_AVI.parent.mkdir(parents=True, exist_ok=True)
    if MOVIE_AVI.exists():
        MOVIE_AVI.unlink()
    if MASTER_WAV.exists():
        MASTER_WAV.unlink()

    cmd = [
        str(GODOT_EXE),
        "--path",
        str(GODOT_PROJECT),
        "--write-movie",
        str(MOVIE_AVI),
        "--fixed-fps",
        "30",
        "--",
        "--auto-demo",
        f"--record-master-wav={MASTER_WAV}",
    ]
    rec_wall_s = run_cmd(cmd, "Godot --write-movie 60s --auto-demo")
    if not MOVIE_AVI.exists():
        raise FileNotFoundError(f"Expected recorded AVI missing: {MOVIE_AVI}")

    in_container = av.open(str(MOVIE_AVI))
    in_v = in_container.streams.video[0]
    in_a = in_container.streams.audio[0] if len(in_container.streams.audio) > 0 else None

    use_wav_fallback = in_a is None
    wav_container = av.open(str(MASTER_WAV)) if (use_wav_fallback and MASTER_WAV.exists()) else None
    if in_a is None and (wav_container is None or len(wav_container.streams.audio) == 0):
        raise RuntimeError("Neither AVI embedded audio stream nor master WAV audio stream was found!")

    out_container = av.open(str(OUT_MP4), mode="w", options={"movflags": "+faststart"})
    out_v = out_container.add_stream("libx264", rate=30)
    out_v.width = 1920
    out_v.height = 1080
    out_v.pix_fmt = "yuv420p"
    out_v.options = {"crf": "21", "preset": "medium", "maxrate": "12M", "bufsize": "24M"}

    out_a = out_container.add_stream("aac", rate=48000)
    out_a.layout = "stereo"
    out_a.bit_rate = 192000

    resampler = av.AudioResampler(format="fltp", layout="stereo", rate=48000)

    def _encode_scaled_audio(rframe: av.AudioFrame, sample_cursor: int) -> int:
        # Apply -1.94 dB headroom (0.80) so stacked combat SFX + BGM never clip AAC
        arr = rframe.to_ndarray().astype(np.float32) * np.float32(0.80)
        arr = np.clip(arr, -0.95, 0.95)
        nf = av.AudioFrame.from_ndarray(arr, format="fltp", layout="stereo")
        nf.sample_rate = 48000
        nf.pts = sample_cursor
        nf.time_base = Fraction(1, 48000)
        for out_pkt in out_a.encode(nf):
            out_container.mux(out_pkt)
        return sample_cursor + nf.samples

    v_frames = 0
    audio_samples = 0
    if not use_wav_fallback:
        for pkt in in_container.demux(in_v, in_a):
            for frame in pkt.decode():
                if isinstance(frame, av.VideoFrame):
                    if frame.width != 1920 or frame.height != 1080:
                        frame = frame.reformat(width=1920, height=1080, format="yuv420p")
                    else:
                        frame = frame.reformat(format="yuv420p")
                    frame.pts = v_frames
                    frame.time_base = Fraction(1, 30)
                    v_frames += 1
                    for out_pkt in out_v.encode(frame):
                        out_container.mux(out_pkt)
                elif isinstance(frame, av.AudioFrame):
                    for rframe in resampler.resample(frame):
                        audio_samples = _encode_scaled_audio(rframe, audio_samples)
    else:
        for frame in in_container.decode(in_v):
            if frame.width != 1920 or frame.height != 1080:
                frame = frame.reformat(width=1920, height=1080, format="yuv420p")
            else:
                frame = frame.reformat(format="yuv420p")
            frame.pts = v_frames
            frame.time_base = Fraction(1, 30)
            v_frames += 1
            for pkt in out_v.encode(frame):
                out_container.mux(pkt)
        for aframe in wav_container.decode(wav_container.streams.audio[0]):
            for rframe in resampler.resample(aframe):
                audio_samples = _encode_scaled_audio(rframe, audio_samples)

    for rframe in resampler.resample(None):
        audio_samples = _encode_scaled_audio(rframe, audio_samples)

    for pkt in out_v.encode(None):
        out_container.mux(pkt)
    for pkt in out_a.encode(None):
        out_container.mux(pkt)

    out_container.close()
    in_container.close()
    if wav_container is not None:
        wav_container.close()

    qa = verify_muxed_mp4(OUT_MP4, rec_wall_s, used_wav_fallback=use_wav_fallback)
    qa_path = RAW_DIR / "r6_video_qa_report.json"
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    qa_path.write_text(json.dumps(qa, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[VIDEO-QA] Saved QA report -> {qa_path}")
    return qa


def verify_muxed_mp4(mp4_path: Path, rec_wall_s: float = 0.0, used_wav_fallback: bool = False) -> dict:
    if not mp4_path.exists():
        raise FileNotFoundError(f"Output MP4 missing: {mp4_path}")

    c = av.open(str(mp4_path))
    assert len(c.streams.video) == 1, f"Expected 1 video stream, got {len(c.streams.video)}"
    assert len(c.streams.audio) == 1, f"Expected 1 audio stream, got {len(c.streams.audio)}"

    vs = c.streams.video[0]
    as_ = c.streams.audio[0]
    dur_s = float(c.duration) / av.time_base if c.duration else 0.0
    width, height = vs.width, vs.height
    assert width == 1920 and height == 1080, f"Unexpected dimensions: {width}x{height}"

    # Sample video brightness across frames
    luma_samples: list[float] = []
    v_idx = 0
    for f in c.decode(vs):
        if v_idx % 30 == 0:
            arr = f.to_ndarray(format="gray")
            luma_samples.append(float(arr.mean()))
        v_idx += 1

    c.seek(0)
    pcm_chunks: list[np.ndarray] = []
    for af in c.decode(as_):
        arr = af.to_ndarray()  # shape (channels, samples) or (samples, channels)
        if arr.ndim == 2 and arr.shape[0] <= 8:
            arr = arr.T
        pcm_chunks.append(arr.astype(np.float32))
    c.close()

    pcm = np.concatenate(pcm_chunks, axis=0) if pcm_chunks else np.zeros((0, 2), dtype=np.float32)
    max_abs = float(np.max(np.abs(pcm))) if pcm.size > 0 else 0.0
    if max_abs > 2.0:  # integer scale
        pcm = pcm / 32768.0
    global_rms = float(np.sqrt(np.mean(np.square(pcm)))) if pcm.size > 0 else 0.0
    global_peak = float(np.max(np.abs(pcm))) if pcm.size > 0 else 0.0

    # Check 6 timeline segments across the gameplay video for non-zero audio
    n_seg = 6
    seg_len = max(1, len(pcm) // n_seg)
    seg_stats = []
    phase_names = [
        "1_town_plaza_morris",
        "2_town_mia_north_gate",
        "3_vortex_opening_sweep",
        "4_battle_skills_elements",
        "5_limit_break_victory",
        "6_settlement_town_return",
    ]
    for s in range(n_seg):
        i0 = s * seg_len
        i1 = len(pcm) if s == n_seg - 1 else (s + 1) * seg_len
        chunk = pcm[i0:i1]
        s_rms = float(np.sqrt(np.mean(np.square(chunk)))) if len(chunk) > 0 else 0.0
        s_peak = float(np.max(np.abs(chunk))) if len(chunk) > 0 else 0.0
        seg_stats.append({
            "segment": phase_names[s],
            "rms": round(s_rms, 5),
            "peak": round(s_peak, 5),
            "db_rms": round(20.0 * math.log10(max(s_rms, 1e-7)), 2),
        })

    min_seg_rms = min(x["rms"] for x in seg_stats) if seg_stats else 0.0
    dark_frames = sum(1 for lm in luma_samples if lm < 6.0)

    qa = {
        "mp4_path": str(mp4_path),
        "size_bytes": mp4_path.stat().st_size,
        "size_mb": round(mp4_path.stat().st_size / (1024.0 * 1024.0), 2),
        "video_codec": vs.codec_context.name,
        "audio_codec": as_.codec_context.name,
        "resolution": f"{width}x{height}",
        "fps": round(float(vs.average_rate), 3) if vs.average_rate else 30.0,
        "video_frames": v_idx,
        "duration_s": round(dur_s, 3),
        "sample_rate_hz": as_.sample_rate,
        "channels": as_.channels,
        "audio_source": "master_wav_fallback" if used_wav_fallback else "avi_embedded_pcm",
        "global_rms": round(global_rms, 5),
        "global_peak": round(global_peak, 5),
        "min_segment_rms": round(min_seg_rms, 5),
        "segments": seg_stats,
        "min_luma_sampled": round(min(luma_samples), 2) if luma_samples else 0.0,
        "dark_sampled_seconds": dark_frames,
        "record_wall_time_s": round(rec_wall_s, 2),
        "audio_non_silent_all_segments": min_seg_rms > 0.005,
        "no_hard_clipping": global_peak < 0.995,
    }
    print(f"[VIDEO-QA] MP4={mp4_path.name} dur={qa['duration_s']}s size={qa['size_mb']}MB "
          f"frames={v_idx} global_rms={qa['global_rms']} min_seg_rms={qa['min_segment_rms']} peak={qa['global_peak']}")
    if not qa["audio_non_silent_all_segments"]:
        raise RuntimeError(f"Silent segment detected in MP4! stats={seg_stats}")
    if not qa["no_hard_clipping"]:
        raise RuntimeError(f"Audio clipping detected in MP4! peak={qa['global_peak']}")
    return qa


def main() -> int:
    parser = argparse.ArgumentParser(description="Round 6 Capture, Compositing & Mux Tool")
    parser.add_argument("--captures-only", action="store_true", help="Only run Godot captures & build 12 PNG deliverables")
    parser.add_argument("--video-only", action="store_true", help="Only record & mux 60s MP4 video with audio")
    parser.add_argument("--all", action="store_true", help="Run both captures/compositing and video muxing (default)")
    args = parser.parse_args()

    do_captures = args.captures_only or args.all or (not args.captures_only and not args.video_only)
    do_video = args.video_only or args.all or (not args.captures_only and not args.video_only)

    if do_captures:
        report = run_godot_captures()
        composite_all_deliverables(report)
        for key in ("audit_1080p_100", "audit_1080p_125", "audit_1080p_125_submenu", "audit_1440p_125"):
            aud = report.get(key, {})
            print(f"[AUDIT] {key}: overlap_count={aud.get('overlap_count')} min_party_clr={aud.get('min_party_panel_clearance_px'):.1f}px")
            if int(aud.get("overlap_count", 1)) != 0:
                raise RuntimeError(f"UI overlap detected in {key}: {aud.get('overlaps')}")
        if not bool(report.get("dialogue_spacing", {}).get("passed", False)):
            raise RuntimeError(f"Dialogue spacing check failed: {report.get('dialogue_spacing')}")

    if do_video:
        record_and_mux_video()

    print("[DONE] tools/round6_capture_and_mux.py completed cleanly!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
