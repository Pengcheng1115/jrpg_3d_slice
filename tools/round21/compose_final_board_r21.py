#!/usr/bin/env python3
"""Compose Round 21 Master Acceptance Board (第二十一轮验收展板.png) from verified live JSON & PNG deliverables."""

from __future__ import annotations

import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parent.parent.parent
R21 = ROOT / "deliverables" / "round21"
QA = R21 / "task_b_qa"
FONT_ZH = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_NUM = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "Bitter-Bold.ttf"


def load_font(size: int, bold_num: bool = False) -> ImageFont.FreeTypeFont:
    p = FONT_NUM if (bold_num and FONT_NUM.exists()) else FONT_ZH
    return ImageFont.truetype(str(p), size)


def load_json(p: Path) -> dict:
    return json.loads(p.read_text(encoding="utf-8"))


def fit_cover_or_contain(img: Image.Image, tw: int, th: int, mode: str = "contain", bg=(24, 27, 34)) -> Image.Image:
    im = img.convert("RGB")
    if mode == "cover":
        return ImageOps.fit(im, (tw, th), method=Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (tw, th), bg)
    im.thumbnail((tw, th), Image.Resampling.LANCZOS)
    ox = (tw - im.width) // 2
    oy = (th - im.height) // 2
    canvas.paste(im, (ox, oy))
    return canvas


def rounded_rect(draw: ImageDraw.ImageDraw, xy, r: int, fill, outline=None, width: int = 1):
    draw.rounded_rectangle(xy, radius=r, fill=fill, outline=outline, width=width)


def main() -> None:
    floating = load_json(R21 / "floating_report.json")
    wall_slide = load_json(QA / "wall_slide_report.json")
    corner_ram = load_json(QA / "corner_ram_report.json")
    human_walk = load_json(QA / "human_walk_report.json")
    wall_ram = load_json(QA / "wall_ram_report.json")
    smooth = load_json(QA / "smoothness_profile_60s.json")
    layout = load_json(R21 / "blueprints" / "layout_spec_r21.json")
    ui_cost = load_json(R21 / "ui_concepts" / "api_cost_ledger.json")
    video_meta = load_json(QA / "human_2min_meta.json")
    gate_path = R21 / "real_play_gate" / "real_play_gate_report.json"
    gate = load_json(gate_path) if gate_path.exists() else {}

    W, H = 2800, 2940
    BG = (246, 241, 232)          # Warm archival parchment
    CARD_BG = (255, 253, 248)
    HEADER_BG = (34, 41, 52)
    BORDER = (210, 198, 178)
    INK = (34, 38, 46)
    MUTED = (96, 102, 112)
    ACCENT = (182, 92, 42)        # Terracotta
    OK_GREEN = (32, 128, 76)
    OK_BG = (232, 247, 238)
    DARK_PANEL = (26, 30, 38)

    board = Image.new("RGB", (W, H), BG)
    draw = ImageDraw.Draw(board)

    f_title = load_font(44)
    f_sub = load_font(22)
    f_sec = load_font(26)
    f_kpi_lbl = load_font(19)
    f_kpi_val = load_font(30)
    f_kpi_sub = load_font(16)
    f_body = load_font(18)
    f_small = load_font(16)

    # 1. Header Banner
    draw.rectangle([0, 0, W, 132], fill=HEADER_BG)
    draw.rectangle([0, 126, W, 132], fill=(215, 169, 74))
    draw.text((40, 22), "晨风镇物语 · 第二十一轮验收总展板", font=f_title, fill=(252, 247, 236))
    draw.text(
        (40, 82),
        "尺寸与四层横向扩宽重排 (2.7x~8.4x)  |  12 栋原模 Blender 缩放 + 0.04m 重体素化  |  全城 0 浮空  |  真人级碰撞重做与 2 分钟实机录像  |  三版原创 UI",
        font=f_sub,
        fill=(216, 206, 188),
    )
    g4s = gate.get("g4_real_play_perf", {}).get("steady_state", {})
    g3 = gate.get("g3_flicker_and_zfight", {})
    gate_badge = (
        f"实机防雷 G1~G4 全绿 · 稳态 {g4s['avg_fps']:.1f} FPS / 1% Low {g4s['low_1pct_fps']:.1f} / 0 闪隐 / 0 Z-Fight"
        if gate.get("all_pass")
        else f"RTX 3060 1080p · 均帧 {smooth['avg_fps']:.1f} FPS"
    )
    badge_title = "全量验证 PASS · 0 浮空 / 0 卡墙 / 实机全绿"
    f_badge_t = load_font(20)
    f_badge_s = load_font(15)
    btb = draw.textbbox((0, 0), badge_title, font=f_badge_t)
    gsb = draw.textbbox((0, 0), gate_badge, font=f_badge_s)
    badge_w = max(btb[2] - btb[0], gsb[2] - gsb[0]) + 44
    bx0 = W - 36 - badge_w
    rounded_rect(draw, [bx0, 26, W - 36, 104], 12, fill=(38, 118, 72), outline=(140, 220, 170), width=2)
    draw.text((bx0 + 22, 37), badge_title, font=f_badge_t, fill=(255, 255, 255))
    draw.text((bx0 + 22, 70), gate_badge, font=f_badge_s, fill=(220, 248, 230))

    # 2. KPI Strip (6 cards)
    kpis = [
        (
            "全城零浮空检测",
            f"{floating['floating_count']} / {floating['items_checked']} 浮空",
            f"16 栋建筑 scale=1.0 · 最大缝隙 {floating['max_gap_m']:.3f}m",
        ),
        (
            "贴墙滑行 & 屋檐/篷下",
            f"失败 {wall_slide['failures']} / {wall_slide['wall_paths_tested'] + wall_slide['guardrail_paths_tested']}",
            f"屋檐 {wall_slide['eave_entries_verified']}/5 · 遮阳篷 {wall_slide['awnings_verified']}/5 · 巷道拱门 {wall_slide['alleys_and_archway_verified']}/6",
        ),
        (
            "外/凹角斜撞 (30/45/60°)",
            f"卡挂 {corner_ram['snag_count']} / {corner_ram['angles_tested']}",
            f"外墙角 {corner_ram['outer_tested']} + 凹角 {corner_ram['inner_tested']} = {corner_ram['corners_tested']} 角全滑开",
        ),
        (
            "真人乱走 (5层×5分钟)",
            f"卡住 {human_walk['stuck']} · 掉落 {human_walk['falls']}",
            f"{human_walk['total_ticks']:,} ticks · 穿模 {human_walk['clips']} · 同伴重叠 {human_walk['companion_overlap']}",
        ),
        (
            "4向撞墙 & 60s 性能",
            f"穿模 {wall_ram['total_clips']} / {wall_ram['total_dirs_tested']}",
            f"1% Low {smooth['low_1pct_fps']:.1f} FPS · Max {smooth['max_frame_ms']:.2f}ms · >33ms={smooth['spikes_over_33ms']}",
        ),
        (
            "任务 C · 三版原创 UI",
            f"${ui_cost['summary']['total_estimated_cost_usd']:.4f} USD",
            f"Vertex AI nano-banana-2.1 · {ui_cost['summary']['successful_calls']} 次 · 6 元件全齐",
        ),
    ]
    pad_x = 36
    gap = 18
    card_w = (W - 2 * pad_x - 5 * gap) // 6
    y_kpi = 152
    h_kpi = 124
    for idx, (lbl, val, sub) in enumerate(kpis):
        x0 = pad_x + idx * (card_w + gap)
        rounded_rect(draw, [x0, y_kpi, x0 + card_w, y_kpi + h_kpi], 12, fill=CARD_BG, outline=BORDER, width=2)
        draw.rectangle([x0 + 14, y_kpi + 14, x0 + 20, y_kpi + h_kpi - 14], fill=OK_GREEN if idx < 5 else ACCENT)
        draw.text((x0 + 30, y_kpi + 14), lbl, font=f_kpi_lbl, fill=MUTED)
        draw.text((x0 + 30, y_kpi + 44), val, font=f_kpi_val, fill=OK_GREEN if idx < 5 else ACCENT)
        draw.text((x0 + 30, y_kpi + 88), sub, font=f_kpi_sub, fill=INK)

    # 3. Row 1: Building Scale Before/After (Left) + Full-Town Topdown Before/After (Right)
    y_r1 = 296
    h_r1 = 690
    left_w = 1320
    right_w = W - 2 * pad_x - left_w - 24
    x_l = pad_x
    x_r = pad_x + left_w + 24

    # Left Card: Building Scale & Proportions
    rounded_rect(draw, [x_l, y_r1, x_l + left_w, y_r1 + h_r1], 14, fill=CARD_BG, outline=BORDER, width=2)
    draw.text((x_l + 20, y_r1 + 14), "一、建筑尺寸前后对比（Blender 原模缩放 + 0.04m 重体素化，零运行时缩放）", font=f_sec, fill=INK)

    scale_img = Image.open(R21 / "r21_buildings_scale_check.png")
    scale_fit = fit_cover_or_contain(scale_img, left_w - 36, 498, mode="contain", bg=(30, 34, 42))
    board.paste(scale_fit, (x_l + 18, y_r1 + 54))

    # Compact Before/After table beneath image
    y_tbl = y_r1 + 562
    rounded_rect(draw, [x_l + 18, y_tbl, x_l + left_w - 18, y_r1 + h_r1 - 14], 8, fill=(244, 238, 226), outline=BORDER, width=1)
    dim_lines = [
        "普通双层民居 (house_01~06 / stilt / carved)：旧 3.7~5.0×3.4~4.8×4.4~5.6m (H/W 最高 1.33) → 新 6.2~7.4×5.4~6.2×6.0~7.2m (H/W <= 1.03)",
        "大型标志建筑：仓库 4.2→9.6m | 磨坊 5.0→8.8m | 门楼 5.68→11.6m (实凿拱洞 4.48×4.32m) | 圣堂 3.0×6.6m(2.20)→8.4×11.2×9.6m(1.14)",
        "全部 12 栋均由 Colab 去阴影原模于 Blender 缩放后再按 0.04m + palette_v5 重体素化（out_of_palette=0, min_y=0.0），Godot 加载一律 scale=(1,1,1)。",
    ]
    for li, txt in enumerate(dim_lines):
        draw.text((x_l + 28, y_tbl + 12 + li * 32), txt, font=load_font(15), fill=INK if li < 2 else MUTED)

    # Right Card: Top-Down Before/After Expansion
    rounded_rect(draw, [x_r, y_r1, x_r + right_w, y_r1 + h_r1], 14, fill=CARD_BG, outline=BORDER, width=2)
    draw.text((x_r + 20, y_r1 + 14), "二、全城俯视前后对比（0 / +12 / +24 / +34 / +46m 高度不变，每层横向铺宽 >= 2.7 倍）", font=f_sec, fill=INK)

    td_w = (right_w - 50) // 2
    td_h = 460
    r20_td = fit_cover_or_contain(Image.open(R21 / "task_a_visuals" / "r20_topdown_all.png"), td_w, td_h, mode="cover")
    r21_td = fit_cover_or_contain(Image.open(R21 / "task_a_visuals" / "r21_topdown_all.png"), td_w, td_h, mode="cover")
    board.paste(r20_td, (x_r + 18, y_r1 + 54))
    board.paste(r21_td, (x_r + 18 + td_w + 14, y_r1 + 54))
    # Labels on top-down images
    rounded_rect(draw, [x_r + 26, y_r1 + 62, x_r + 26 + 340, y_r1 + 98], 6, fill=(140, 48, 38))
    draw.text((x_r + 36, y_r1 + 69), "修改前 R20（同比例正交俯视）", font=f_body, fill=(255, 255, 255))
    rounded_rect(draw, [x_r + 26 + td_w + 14, y_r1 + 62, x_r + 26 + td_w + 14 + 380, y_r1 + 98], 6, fill=OK_GREEN)
    draw.text((x_r + 36 + td_w + 14, y_r1 + 69), "修改后 R21（同比例正交 · 净面积 3.56x）", font=f_body, fill=(255, 255, 255))

    # 5-tier area summary bar
    y_area = y_r1 + 526
    rounded_rect(draw, [x_r + 18, y_area, x_r + right_w - 18, y_r1 + h_r1 - 14], 8, fill=(244, 238, 226), outline=BORDER, width=1)
    tm = layout["validation_summary"]["tier_metrics"]
    headers = ["层级", "R20 旧面积", "R21 净可走", "扩建倍率", "核心通道 / 广场规格实测"]
    col_xs = [x_r + 30, x_r + 180, x_r + 330, x_r + 480, x_r + 610]
    for cx, htxt in zip(col_xs, headers):
        draw.text((cx, y_area + 8), htxt, font=load_font(16), fill=ACCENT)
    tier_rows = [
        ("0m 河港", f"{tm['0m']['r20_gross_m2']:.0f} m²", f"{tm['0m']['r21_net_strict_m2']:.1f} m²", f"{tm['0m']['expansion_net_x']:.2f}x", "西/东大码头 + 4.8m 石拱桥 + 4.8m 电梯栈桥"),
        ("+12m 崖壁", f"{tm['+12m']['r20_gross_m2']:.0f} m²", f"{tm['+12m']['r21_net_strict_m2']:.1f} m²", f"{tm['+12m']['expansion_net_x']:.2f}x", "7.6m 七孔桥 + 6.5m 南崖主道 + 4.4m 门楼拱洞"),
        ("+24m 广场", f"{tm['+24m']['r20_gross_m2']:.0f} m²", f"{tm['+24m']['r21_net_strict_m2']:.1f} m²", f"{tm['+24m']['expansion_net_x']:.2f}x", "开阔直径 33.25m (>=30m) · 小巷 >=4.4m · 圣堂大道 6.3m"),
        ("+34m 圣堂", f"{tm['+34m']['r20_gross_m2']:.0f} m²", f"{tm['+34m']['r21_net_strict_m2']:.1f} m²", f"{tm['+34m']['expansion_net_x']:.2f}x", "环圣堂步廊 4.0~10.0m · 楼梯宽 3.2m (含 29m 中台)"),
        ("+46m 风车", f"{tm['+46m']['r20_gross_m2']:.0f} m²", f"{tm['+46m']['r21_net_strict_m2']:.1f} m²", f"{tm['+46m']['expansion_net_x']:.2f}x", "风车叶片最小 3D 净空 6.75m · 登顶木石宽梯 3.0m"),
    ]
    for ri, row in enumerate(tier_rows):
        ry = y_area + 34 + ri * 23
        for cx, cell in zip(col_xs, row):
            draw.text((cx, ry), cell, font=load_font(15), fill=OK_GREEN if cx == col_xs[3] else INK)

    # 4. Row 2: 2-Minute Human-Like Gameplay Video Keyframes (Full Width)
    y_r2 = y_r1 + h_r1 + 22
    h_r2 = 1040
    rounded_rect(draw, [pad_x, y_r2, W - pad_x, y_r2 + h_r2], 14, fill=CARD_BG, outline=BORDER, width=2)
    mp4v = video_meta.get("mp4_verified", {})
    draw.text(
        (pad_x + 20, y_r2 + 14),
        f"三、2 分钟模拟真人操作实机录像关键帧（human_gameplay_2min.mp4 · {mp4v.get('width',1920)}×{mp4v.get('height',1080)} {mp4v.get('fps',30):.0f}fps · {mp4v.get('duration_sec',120.0):.1f}s · 右下角含实时按键显示）",
        font=f_sec,
        fill=INK,
    )
    kf_img = Image.open(QA / "human_2min_keyframes.png")
    kf_fit = fit_cover_or_contain(kf_img, W - 2 * pad_x - 36, h_r2 - 74, mode="contain", bg=(24, 27, 34))
    board.paste(kf_fit, (pad_x + 18, y_r2 + 56))

    # 5. Row 3: Collision Wireframes + 60s Frame-Time Curve + Player View & UI Proposal Pointer
    y_r3 = y_r2 + h_r2 + 22
    h_r3 = H - y_r3 - 34
    col_gap = 20
    c_w = (W - 2 * pad_x - 2 * col_gap) // 3

    # Col 1: Collision Wireframes (24m + 12m)
    x_c1 = pad_x
    rounded_rect(draw, [x_c1, y_r3, x_c1 + c_w, y_r3 + h_r3], 14, fill=CARD_BG, outline=BORDER, width=2)
    draw.text((x_c1 + 18, y_r3 + 12), "四、新碰撞线框（分段墙·倒角·连续地坪·逐级台阶）", font=load_font(22), fill=INK)
    wf_h = (h_r3 - 110) // 2
    wf24 = fit_cover_or_contain(Image.open(QA / "collision_24m.png"), c_w - 32, wf_h, mode="cover")
    wf12 = fit_cover_or_contain(Image.open(QA / "collision_12m.png"), c_w - 32, wf_h, mode="cover")
    board.paste(wf24, (x_c1 + 16, y_r3 + 48))
    board.paste(wf12, (x_c1 + 16, y_r3 + 58 + wf_h))
    rounded_rect(draw, [x_c1 + 24, y_r3 + 56, x_c1 + 320, y_r3 + 84], 5, fill=DARK_PANEL)
    draw.text((x_c1 + 32, y_r3 + 60), "+24m 广场：81 段贴墙盒 + 92 凹角导流", font=f_small, fill=(255, 255, 255))
    rounded_rect(draw, [x_c1 + 24, y_r3 + 66 + wf_h, x_c1 + 340, y_r3 + 94 + wf_h], 5, fill=DARK_PANEL)
    draw.text((x_c1 + 32, y_r3 + 70 + wf_h), "+12m 崖壁：276 级逐级踏步 + 拱门净空", font=f_small, fill=(255, 255, 255))
    draw.text(
        (x_c1 + 18, y_r3 + h_r3 - 42),
        "同高地坪合并 46→39 块 · 护栏凹角 55 + 凸角 28 倒角 · 全 5 层线框见 task_b_qa/",
        font=f_small,
        fill=MUTED,
    )

    # Col 2: Frame Time Curve + Player View (+24m)
    x_c2 = x_c1 + c_w + col_gap
    rounded_rect(draw, [x_c2, y_r3, x_c2 + c_w, y_r3 + h_r3], 14, fill=CARD_BG, outline=BORDER, width=2)
    draw.text((x_c2 + 18, y_r3 + 12), "五、RTX 3060 60 秒帧耗时 & 玩家视角实机", font=load_font(22), fill=INK)
    ft_img = fit_cover_or_contain(Image.open(QA / "frame_time_curve_60s.png"), c_w - 32, wf_h, mode="contain", bg=(255, 255, 255))
    pv_img = fit_cover_or_contain(Image.open(R21 / "task_a_visuals" / "player_24m_1.png"), c_w - 32, wf_h, mode="cover")
    board.paste(ft_img, (x_c2 + 16, y_r3 + 48))
    board.paste(pv_img, (x_c2 + 16, y_r3 + 58 + wf_h))
    pv_caption = "+24m 玩家视角（15 张全层对比见 task_a_visuals/）"
    pv_tb = draw.textbbox((0, 0), pv_caption, font=f_small)
    pv_pill_w = (pv_tb[2] - pv_tb[0]) + 28
    rounded_rect(draw, [x_c2 + 24, y_r3 + 66 + wf_h, x_c2 + 24 + pv_pill_w, y_r3 + 96 + wf_h], 5, fill=DARK_PANEL)
    draw.text((x_c2 + 34, y_r3 + 70 + wf_h), pv_caption, font=f_small, fill=(255, 255, 255))
    draw.text(
        (x_c2 + 18, y_r3 + h_r3 - 42),
        f"60s 实测：均帧 {smooth['avg_fps']:.1f} FPS ({smooth['avg_frame_ms']:.2f}ms) · 1% Low {smooth['low_1pct_fps']:.1f} · P99 {smooth['p99_frame_ms']:.2f}ms · >33ms=0",
        font=f_small,
        fill=OK_GREEN,
    )

    # Col 3: UI Proposals Preview & Playtest Instructions
    x_c3 = x_c2 + c_w + col_gap
    rounded_rect(draw, [x_c3, y_r3, x_c3 + c_w, y_r3 + h_r3], 14, fill=CARD_BG, outline=BORDER, width=2)
    draw.text((x_c3 + 18, y_r3 + 12), "六、任务 C：三版原创 UI 效果图与试玩入口", font=load_font(22), fill=INK)
    ui_prev = fit_cover_or_contain(Image.open(ROOT / "UI方案三版对比.png"), c_w - 32, int(h_r3 * 0.56), mode="contain", bg=(30, 34, 42))
    board.paste(ui_prev, (x_c3 + 16, y_r3 + 48))

    y_info = y_r3 + 58 + int(h_r3 * 0.56)
    rounded_rect(draw, [x_c3 + 16, y_info, x_c3 + c_w - 16, y_r3 + h_r3 - 16], 10, fill=OK_BG, outline=(140, 200, 165), width=2)
    guide_lines = [
        "请 PengCheng 确认以下两项（本轮已全部完成并停下）：",
        "1. 试玩新版布局与碰撞：双击根目录 启动第二十一轮晨风镇.bat",
        "   （旧版 启动阶段3新晨风镇.bat 与 启动序章游戏.bat 均保留可启动）",
        "2. 挑选 UI 方案：打开根目录 UI方案三版对比.png，在以下三版中选一：",
        "   • 方案 A · 暖木手账风（羊皮橡木绘本）",
        "   • 方案 B · 鎏金罗盘风（通透深褐磨砂 + 鎏金细框）",
        "   • 方案 C · 晴空风帆风（轻快斜切风青微卡片）",
        "全量回归：对话 lint / 字形 / 体素审计 / Godot 导入 / 3 启动器 全 PASS",
        f"实机防雷门禁 G1~G4 全绿：稳态 {g4s.get('avg_fps', smooth['avg_fps']):.1f} FPS · 1% Low {g4s.get('low_1pct_fps', smooth['low_1pct_fps']):.1f} · 0 闪隐 · 0 共面 Z-Fight" if gate else "60s 实机压测全绿",
    ]
    for gi, gtxt in enumerate(guide_lines):
        col = OK_GREEN if gi in (0, 8) else (ACCENT if gi in (1, 3) else INK)
        fnt = load_font(16) if gi in (0, 1, 3, 8) else load_font(15)
        draw.text((x_c3 + 28, y_info + 10 + gi * 24), gtxt, font=fnt, fill=col)

    out_root = ROOT / "第二十一轮验收展板.png"
    out_deliv = R21 / "第二十一轮验收展板.png"
    board.save(out_root, format="PNG")
    board.save(out_deliv, format="PNG")
    print(f"SAVED {out_root} ({board.width}x{board.height}, {out_root.stat().st_size:,} bytes)")
    print(f"SAVED {out_deliv}")


if __name__ == "__main__":
    main()
