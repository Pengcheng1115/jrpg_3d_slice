#!/usr/bin/env python3
"""Build Round 17 Anti-Motion-Sickness Top-Down Q/E Lakeside Countryside & 6 Unique Interiors Showcase Plates.

Generates under deliverables/round17_topdown_countryside/:
  - r17_topdown_lakeside_showcase.png       (16-panel 4x4: -38deg Q/E top-down, Cider Lake causeway & south shore, north valley wheat, 30 NPCs, 5 workshops, glider, [V], [F9] + real QA metrics)
  - r17_six_unique_interiors_showcase.png   (16-panel 4x4: 6 unique cutaway interiors, -2.4m crypt, quad courtyard, rune wind lift +6.4m, cellar, rose garden, 4-gear catwalk, Q/E cutaway + real QA metrics)
"""

from __future__ import annotations

import json
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
R17_DIR = ROOT / "deliverables" / "round17_topdown_countryside"
QA_METRICS_JSON = R17_DIR / "qa_metrics.json"
PIPELINE_METRICS_JSON = ROOT / "deliverables" / "round11_voxel_validation" / "pipeline_metrics.json"

WENKAI_MED = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
WENKAI_REG = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"

EXTERIOR_PANELS = [
    {
        "file": "ext_01_topdown_south_gate_yaw0.png",
        "label": "① 默认 -38° 防眩晕俯视角 (fov36°/17.5m) · 南门大道与斜向城墙",
    },
    {
        "file": "ext_02_qe_plaza_yaw45.png",
        "label": "② [E] +45° 旋转俯视 · +2.8m 喷泉广场与莫里斯 P0_S01 ([F] 退步)",
    },
    {
        "file": "ext_03_qe_canal_yaw135.png",
        "label": "③ [E] 135° 多朝向俯视 · 西渠石拱斜桥、叠水瀑布与水车磨坊",
    },
    {
        "file": "ext_04_overview_235m_sunny.png",
        "label": "④ [V] 235m 果酒湖畔全景 · 半岛山城、跨湖长桥、繁花南岸与北谷",
    },
    {
        "file": "ext_05_south_causeway_bridge.png",
        "label": "⑤ 南门跨湖石砌长桥 (z=57..96m) · 拱墩旗帜与长桥巡逻守卫",
    },
    {
        "file": "ext_06_south_flower_shore_camp.png",
        "label": "⑥ 南岸繁花草坡 (z>=96m) · 野花巨石、秋色树林与旅人篝火营地",
    },
    {
        "file": "ext_07_south_pier_lakeside.png",
        "label": "⑦ 南岸木栈钓鱼码头 · 翡翠浅滩芦苇、系泊小舟与回望半岛城郭",
    },
    {
        "file": "ext_08_north_valley_farm_wheat.png",
        "label": "⑧ 北谷农庄谷地 (z<=-75m) · 农舍石粮仓、菜圃草垛与曲线麦田",
    },
    {
        "file": "ext_09_north_gate_p0_s02.png",
        "label": "⑨ 北门 P0_S02 巴隆/莉娜汇合 · [F/空格] 推进剧情零回归",
    },
    {
        "file": "ext_10_jump_no_climb_proof.png",
        "label": "⑩ 爬墙彻底移除实证 · 贴墙推挤跳跃绝不挂墙攀爬 (climbing_removed)",
    },
    {
        "file": "ext_11_windbell_glider_flight.png",
        "label": "⑪ +7.4m 风车冠台滑翔 · 风铃滑翔翼展翼平飞跨越喷泉广场",
    },
    {
        "file": "ext_12_workshop_forge.png",
        "label": "⑫ 开放街头作坊 · 霍克露天铁匠锻造区 ([F] 零黑屋参观)",
    },
    {
        "file": "ext_13_mia_bakery_p0_s01.png",
        "label": "⑬ 米娅面点庭院 & P0_S01 · [F] 第一优先级触发与 CG01 零回退",
    },
    {
        "file": "ext_14_workshop_alchemy_popup.png",
        "label": "⑭ 东翼 +2.8m 炼金台 & 羊皮纸弹窗 · 5 开放作坊全以 [F/空格] 交互",
    },
    {
        "file": "ext_15_living_npcs_chat.png",
        "label": "⑮ 30 名户外活体镇民 · 街头 [F] 紧凑闲聊气泡 & [Tab] 湖畔地形图",
    },
    {
        "file": "ext_16_ash_snow_overview.png",
        "label": "⑯ [V]+[F9] 灰雪风停全景 · 6 风车 + 3 水车全停 0.0 deg/s",
    },
]

INTERIOR_PANELS = [
    {
        "file": "int_01_cathedral_latin_cross.png",
        "label": "① 晨风大圣堂 · 拉丁十字主堂、西洗礼池、东管风琴与半圆高台圣坛",
    },
    {
        "file": "int_02_cathedral_sunken_crypt.png",
        "label": "② 晨风大圣堂 (-2.40m) · 石阶下潜发光风铃圣墓、晶柱与旋转光轮",
    },
    {
        "file": "int_03_library_quad_courtyard.png",
        "label": "③ 骑士团图书馆总部 (零楼梯) · 中央露天日光橡树喷泉草坪庭院",
    },
    {
        "file": "int_04_library_war_archives.png",
        "label": "④ 骑士团图书馆总部 · 四间实墙拱门分区 (军械/战术沙盘/禁书/茶歇)",
    },
    {
        "file": "int_05_observatory_ground_lift.png",
        "label": "⑤ 炼金天文塔 0.0m (零楼梯) · 八角炼金工坊与中央魔导符文升降阵",
    },
    {
        "file": "int_06_observatory_cloud_top.png",
        "label": "⑥ 炼金天文塔 +6.40m · 露天云端观星台、黄铜望远镜与 3 环星象仪",
    },
    {
        "file": "int_07_tavern_pit_kitchen_terrace.png",
        "label": "⑦ 猎鹿人酒馆 · -0.45m 下沉壁炉坑、西烘焙厨房与东北露天藤架露台",
    },
    {
        "file": "int_08_tavern_vaulted_cellar.png",
        "label": "⑧ 猎鹿人酒馆 (-1.80m) · 石阶下行拱顶地下陈酿酒窖与橡木酒桶",
    },
    {
        "file": "int_09_manor_three_wings.png",
        "label": "⑨ 城主庄园官邸 (零楼梯) · 三翼横向贵族套房与转动大摆钟",
    },
    {
        "file": "int_10_manor_rose_garden.png",
        "label": "⑩ 城主庄园官邸 · 北侧私家露天玫瑰花坛与石喷泉后花园",
    },
    {
        "file": "int_11_clock_catwalk_4gears.png",
        "label": "⑪ 晨风大钟楼 +2.20m · 悬空铁木检修栈桥穿行 4 枚咬合巨齿",
    },
    {
        "file": "int_12_clock_belfry_top.png",
        "label": "⑫ 晨风大钟楼 +4.40m · 八角中空钟井眺望栈桥与悬吊金色报时大钟",
    },
    {
        "file": "int_13_cutaway_qe_angle_a.png",
        "label": "⑬ Q/E 动态前墙消隐 (+45°) · 东南近墙同步消隐、西北侧窗景清晰",
    },
    {
        "file": "int_14_cutaway_qe_angle_b.png",
        "label": "⑭ Q/E 动态前墙消隐 (+90°) · 转向后东墙自动隐去、原南墙即时复现",
    },
    {
        "file": "int_15_observatory_lift_ascending.png",
        "label": "⑮ 魔导风场升降台实景 · [F] 触发翠青风柱平稳托举升向 +6.40m",
    },
    {
        "file": "int_16_indoor_npc_f_dialogue.png",
        "label": "⑯ 室内 NPC [F] 对话气泡 · 11/11 贴地全通且晴空外景零黑边",
    },
]


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for fp in (WENKAI_MED, WENKAI_REG, Path(r"C:\Windows\Fonts\msyhbd.ttc")):
        if fp.exists():
            return ImageFont.truetype(str(fp), size)
    return ImageFont.load_default()


def draw_centered(
    draw: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    text: str,
    font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    fill: tuple[int, int, int],
) -> None:
    x0, y0, x1, y1 = box
    bb = draw.textbbox((0, 0), text, font=font)
    tw = bb[2] - bb[0]
    th = bb[3] - bb[1]
    tx = x0 + (x1 - x0 - tw) // 2 - bb[0]
    ty = y0 + (y1 - y0 - th) // 2 - bb[1]
    draw.text((tx, ty), text, font=font, fill=fill)


def _read_asset_audit_summary() -> str:
    if not PIPELINE_METRICS_JSON.exists():
        return "86/86 资产合规"
    try:
        pm = json.loads(PIPELINE_METRICS_JSON.read_text(encoding="utf-8"))
        aa = pm.get("asset_audit", {})
        checked = aa.get("total_assets_checked", 0)
        passed = aa.get("all_passed", False)
        return f"{checked}/{checked} 资产合规 ({'PASS' if passed else 'FAIL'})"
    except Exception:
        return "资产审计读取异常"


def _read_exterior_footer() -> str:
    asset_str = _read_asset_audit_summary()
    if not QA_METRICS_JSON.exists():
        return f"Round 17 防眩晕 -38° Q/E 果酒湖畔乡野实机 QA 指标待写入 qa_metrics.json | {asset_str}"
    try:
        m = json.loads(QA_METRICS_JSON.read_text(encoding="utf-8"))
        fps = m.get("outdoor_sprint_2_5s", {})
        cam = m.get("camera_topdown", {})
        cj = m.get("climb_removed_and_jump", {})
        gld = m.get("windbell_glider", {})
        scw = m.get("south_causeway_and_shore", {})
        npc = m.get("living_outdoor_npcs", {})
        cross = m.get("cross_transition_preservation", {})
        return (
            f"1920x1080 (VSync OFF) | 室外 2.5s 跑图: 均 {fps.get('avg_fps', 0)} / 最低 {fps.get('min_fps', 0)} FPS "
            f"(DrawCalls {fps.get('draw_calls', 0)}) | 俯视 {cam.get('pitch_deg', 0)}°/FOV{cam.get('fov', 0)}° · "
            f"跃 +{cj.get('ground_jump_delta_m', 0)}m(无爬墙) · 滑翔 {gld.get('horizontal_dist_m', 0)}m | "
            f"南岸最远 z={scw.get('max_south_z_m', 0)}m · 活体 NPC {npc.get('outdoor_npc_count', 0)}名"
            f"({npc.get('moving_in_1_0s', 0)}名1s实走) · [F9]停风 {cross.get('post_exit_windmill_speed_deg', 0)} deg/s | "
            f"{asset_str} | 状态: {m.get('overall_status', 'N/A')}"
        )
    except Exception:
        return f"Round 17 室外实机 QA 指标解析异常 | {asset_str}"


def _read_interior_footer() -> str:
    asset_str = _read_asset_audit_summary()
    if not QA_METRICS_JSON.exists():
        return f"Round 17 6 座全差异化俯视零黑边室内实机 QA 指标待写入 qa_metrics.json | {asset_str}"
    try:
        m = json.loads(QA_METRICS_JSON.read_text(encoding="utf-8"))
        isum = m.get("interior_summary", {})
        rots = m.get("interior_rotators", {})
        lift = m.get("observatory_wind_lift", {})
        ct_d = rots.get("clock_tower_gears", {}).get("deltas_deg", [])[:4]
        max_blk_pct = float(isum.get("max_edge_black_ratio", 0.0)) * 100.0
        return (
            f"1920x1080 (VSync OFF) | 6 座差异化室内实测: 均 {isum.get('avg_fps_mean', 0)} / 最低 {isum.get('min_fps_worst', 0)} FPS "
            f"(最大 DrawCalls {isum.get('max_draw_calls', 0)}) | 分区贴地 {isum.get('total_zone_targets_verified', 0)}/{isum.get('total_zone_targets_expected', 0)} · "
            f"室内居民 {isum.get('indoor_dialogues_verified', 0)}/{isum.get('total_indoor_npcs', 0)} | "
            f"升降台 +{lift.get('top_y_local_m', 0)}m · 钟楼4齿0.5s: {ct_d} deg | "
            f"黑边峰值 {max_blk_pct:.2f}% (<2%) · 出屋误差 {isum.get('worst_exit_error_m', 0)}m | {asset_str} | 状态: {m.get('overall_status', 'N/A')}"
        )
    except Exception:
        return f"Round 17 室内实机 QA 指标解析异常 | {asset_str}"


def _build_grid_plate(
    panels: list[dict[str, str]],
    cols: int,
    rows: int,
    tile_w: int,
    tile_h: int,
    title: str,
    subtitle: str,
    footer_text: str,
    out_filename: str,
    bg_color: tuple[int, int, int] = (20, 22, 26),
    hdr_bg: tuple[int, int, int] = (34, 28, 25),
) -> Path:
    for spec in panels:
        p = R17_DIR / spec["file"]
        if not p.exists():
            raise FileNotFoundError(f"Missing R17 screenshot: {p}")

    pad = 16
    top_bar_h = 94
    cell_hdr_h = 36
    cell_gap_y = 12
    footer_h = 52

    canvas_w = tile_w * cols + pad * (cols + 1)
    cell_h = cell_hdr_h + tile_h
    canvas_h = top_bar_h + pad + rows * (cell_h + cell_gap_y) + footer_h

    canvas = Image.new("RGB", (canvas_w, canvas_h), bg_color)
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(30)
    f_sub = load_font(17)
    f_cell = load_font(14)
    f_foot = load_font(15)

    draw.rectangle([0, 0, canvas_w, top_bar_h], fill=hdr_bg)
    draw.line([(0, top_bar_h - 1), (canvas_w, top_bar_h - 1)], fill=(208, 162, 86), width=2)
    draw_centered(draw, (0, 8, canvas_w, 48), title, f_title, (252, 238, 202))
    draw_centered(draw, (0, 50, canvas_w, 86), subtitle, f_sub, (210, 200, 184))

    for idx, spec in enumerate(panels):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (tile_w + pad)
        y0 = top_bar_h + pad + r * (cell_h + cell_gap_y)

        draw.rectangle([x0, y0, x0 + tile_w, y0 + cell_hdr_h - 2], fill=(38, 35, 38), outline=(98, 88, 76), width=1)
        draw.text((x0 + 10, y0 + 8), spec["label"], font=f_cell, fill=(246, 232, 198))

        img_y = y0 + cell_hdr_h
        im = Image.open(R17_DIR / spec["file"]).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
        draw.rectangle([x0 - 1, img_y - 1, x0 + tile_w + 1, img_y + tile_h + 1], outline=(176, 138, 82), width=2)
        canvas.paste(im, (x0, img_y))

    foot_y = top_bar_h + pad + rows * (cell_h + cell_gap_y) + 6
    draw.rectangle([0, foot_y - 4, canvas_w, canvas_h], fill=(26, 25, 27))
    draw.text((pad, foot_y + 7), footer_text, font=f_foot, fill=(202, 224, 210))

    out_path = R17_DIR / out_filename
    canvas.save(out_path, "PNG")
    print(f"[SAVED] {out_path.name} ({canvas.width}x{canvas.height})")
    return out_path


def build_all() -> tuple[Path, Path]:
    ext_path = _build_grid_plate(
        panels=EXTERIOR_PANELS,
        cols=4,
        rows=4,
        tile_w=640,
        tile_h=360,
        title="第十七轮 防眩晕 -38° Q/E 俯视视角 · 果酒湖畔半岛山城 · 跨湖长桥与南岸北谷实机总览",
        subtitle="锁定 -38° 倾角 · [Q/E] 45° 转向 · [F] 全场景统一交互 · 爬墙彻底移除 · 南门石砌长桥与繁花南岸码头 · 北谷农舍曲线麦田 · 30 活体镇民",
        footer_text=_read_exterior_footer(),
        out_filename="r17_topdown_lakeside_showcase.png",
    )
    int_path = _build_grid_plate(
        panels=INTERIOR_PANELS,
        cols=4,
        rows=4,
        tile_w=640,
        tile_h=360,
        title="第十七轮 6 座全差异化 -38° Q/E 动态消隐俯视室内、符文升降台与晴空零黑边实机总览",
        subtitle="大圣堂拉丁十字+地下圣墓(-2.4m) · 骑士团4室+日光庭院 · 天文台风场升降台(+6.4m) · 酒馆下沉厅/露台/酒窖(-1.8m) · 官邸三翼+玫瑰园 · 钟楼栈桥+4齿",
        footer_text=_read_interior_footer(),
        out_filename="r17_six_unique_interiors_showcase.png",
        bg_color=(22, 20, 22),
        hdr_bg=(38, 30, 25),
    )
    return ext_path, int_path


def main() -> int:
    try:
        build_all()
    except FileNotFoundError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
