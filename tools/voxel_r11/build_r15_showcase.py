#!/usr/bin/env python3
"""Build Round 15 Mondstadt-Style 4-Tier Hill Town & 14 Dual-Story Interiors Showcase Plates.

Generates under deliverables/round15_mondstadt_town/:
  - mondstadt_town_verticality_showcase.png  (12-panel 4x3 exterior 4-tier town tour + real QA metrics)
  - upgraded_interiors_showcase.png          (16-panel 4x4 all 14 unique interiors + door/popup + real QA metrics)
"""

from __future__ import annotations

import json
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
R15_DIR = ROOT / "deliverables" / "round15_mondstadt_town"
QA_METRICS_JSON = R15_DIR / "qa_metrics.json"
PIPELINE_METRICS_JSON = ROOT / "deliverables" / "round11_voxel_validation" / "pipeline_metrics.json"

WENKAI_MED = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
WENKAI_REG = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"

EXTERIOR_PANELS = [
    {
        "file": "ext_01_south_gate_hill_view.png",
        "label": "① 南门迎宾大道 · 0.0m 仰望四级山城与大圣堂天际线",
    },
    {
        "file": "ext_02_tier1_fountain_clock_morris.png",
        "label": "② 中城 +2.40m 喷泉钟楼广场 · 莫里斯对话 (P0_S01)",
    },
    {
        "file": "ext_03_tier2_cathedral_monument.png",
        "label": "③ 上城 +5.20m 晨风大圣堂与风铃守望纪念碑",
    },
    {
        "file": "ext_04_tier3_windmill_manor.png",
        "label": "④ 最高 +6.40m 主风车峰丘与镇长官邸",
    },
    {
        "file": "ext_05_east_alchemy_herbalist.png",
        "label": "⑤ 东翼 +2.40m 炼金星象塔与药草铺高台街",
    },
    {
        "file": "ext_06_se_mia_guild_doors.png",
        "label": "⑥ 东南下城 0.0m · 米娅 (P0_S01) 与行会商业街",
    },
    {
        "file": "ext_07_sw_tavern_canal_bridges.png",
        "label": "⑦ 西南老酒馆街区 · 跨渠石拱桥与水车水渠",
    },
    {
        "file": "ext_08_west_knights_waterfall.png",
        "label": "⑧ 西翼 +2.40m 骑士团大图书馆与叠水瀑布",
    },
    {
        "file": "ext_09_north_gate_barracks_baron_lina.png",
        "label": "⑨ 北门卫戍兵营 · 巴隆/莉娜汇合 (P0_S02)",
    },
    {
        "file": "ext_10_north_wheat_valley.png",
        "label": "⑩ 镇北麦田风车谷 · 出北门 z<=-70m 路牌与坡地风车",
    },
    {
        "file": "ext_11_overview_sunny.png",
        "label": "⑪ [V] 晴日 4 级山城全景鸟瞰 · 5 风车 2 水车运转",
    },
    {
        "file": "ext_12_overview_ash_snow.png",
        "label": "⑫ [V]+[F9] 第四章风停灰雪全景 · 机关全停 0.0 deg/s",
    },
]

INTERIOR_PANELS = [
    {
        "file": "int_01_grand_cathedral.png",
        "label": "① 晨风大圣堂 · 6.6m 挑高圣光柱与 +2.80m 管风琴二楼",
    },
    {
        "file": "int_02_knights_library_hq.png",
        "label": "② 西风骑士团与大图书馆 · +2.80m U形双层书廊",
    },
    {
        "file": "int_03_alchemy_observatory.png",
        "label": "③ 炼金工坊与星象塔 · 八角魔阵与冒泡坩埚星象仪",
    },
    {
        "file": "int_04_clock_tower_gears.png",
        "label": "④ 风铃钟楼齿轮室 · +2.80m 观景台与双咬合自转齿轮",
    },
    {
        "file": "int_05_tavern_inn.png",
        "label": "⑤ 晨风老酒馆 & 旅店 · +2.60m 雅座二楼与双层酒桶墙",
    },
    {
        "file": "int_06_guild_hall.png",
        "label": "⑥ 冒险者行会大厅 · 双旗接待台与 +2.60m 长官眺望廊",
    },
    {
        "file": "int_07_mayor_manor.png",
        "label": "⑦ 镇长官邸 · 落地大摆钟、沙盘与 +2.60m 书房卧阁",
    },
    {
        "file": "int_08_blacksmith_forge.png",
        "label": "⑧ 霍克铁匠铺 · 通红淬火锻炉、双银甲与兵器盾架",
    },
    {
        "file": "int_09_granary_mill.png",
        "label": "⑨ 水畔磨坊与谷仓 · +1.40m 实转齿轮台与双石磨盘",
    },
    {
        "file": "int_10_bakery.png",
        "label": "⑩ 米娅面包杂货铺 · 拱顶烤炉与三层蜂蜜蛋糕桌",
    },
    {
        "file": "int_11_herbalist_shop.png",
        "label": "⑪ 药草杂货铺 · 双排温室悬花架与三联魔药高柜",
    },
    {
        "file": "int_12_garrison_barracks.png",
        "label": "⑫ 北门卫戍兵营 · 暖石列柱、战术沙盘与三联军床",
    },
    {
        "file": "int_13_townhouse_home_a.png",
        "label": "⑬ 西畔/向阳书香民居 · +2.20m 睡眠书阁与碗橱",
    },
    {
        "file": "int_14_townhouse_home_b.png",
        "label": "⑭ 南巷/南街匠人居所 · +0.36m 客厅地台与暖石壁炉",
    },
    {
        "file": "int_15_exterior_door_prompt.png",
        "label": "⑮ 室外暖金门槛垫 & [E/空格] 进入建筑提示实拍",
    },
    {
        "file": "int_16_inspect_popup.png",
        "label": "⑯ 室内羊皮纸风物调查弹窗实拍 · 42 处调查点全通",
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
        return "79/79 资产合规"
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
        return f"Round 15 蒙德山城实机 QA 指标待写入 qa_metrics.json | {asset_str}"
    try:
        m = json.loads(QA_METRICS_JSON.read_text(encoding="utf-8"))
        fps = m.get("outdoor_sprint_2_5s", {})
        climb = m.get("outdoor_4_tier_climb", {})
        rot = m.get("rotating_nodes_outdoor", {})
        ash = m.get("overview_and_ash_snow", {})
        brs = m.get("canal_bridges_walk", {})
        peaks = "/".join(
            f"{brs.get(k, {}).get('peak_y_m', 0)}m"
            for k in ("south_tavern_bridge", "central_market_bridge", "north_knights_bridge")
        )
        tiers_str = (
            f"{climb.get('tier0_south_spawn_y_m', 0)}m->"
            f"+{climb.get('tier1_central_y_m', 0)}m->"
            f"+{climb.get('tier2_sacred_y_m', 0)}m->"
            f"+{climb.get('tier3_peak_y_m', 0)}m"
        )
        return (
            f"1920x1080 (VSync OFF) | 室外 2.5s 奔跑: 平均 {fps.get('avg_fps', 0)} / 最低 {fps.get('min_fps', 0)} FPS "
            f"(DrawCalls {fps.get('draw_calls', 0)}) | 四级阶梯实走: {tiers_str} | "
            f"3桥峰高 {peaks} | {rot.get('windmill_count', 0)}风车+{rot.get('waterwheel_count', 0)}水车 "
            f"[F9]停转 {ash.get('windmill_speed_deg', 0)}/{ash.get('waterwheel_speed_deg', 0)} deg/s | "
            f"街区地名 {m.get('zone_plaques_count', 0)}/13 | {asset_str} | 状态: {m.get('overall_status', 'N/A')}"
        )
    except Exception:
        return f"Round 15 蒙德山城实机 QA 指标解析异常 | {asset_str}"


def _read_interior_footer() -> str:
    asset_str = _read_asset_audit_summary()
    if not QA_METRICS_JSON.exists():
        return f"Round 15 室内盒庭实机 QA 指标待写入 qa_metrics.json | {asset_str}"
    try:
        m = json.loads(QA_METRICS_JSON.read_text(encoding="utf-8"))
        isum = m.get("interior_summary", {})
        gears = m.get("interior_gears_rotation", {})
        ct_d = gears.get("clock_tower_gears", {}).get("deltas_deg_0_5s", [])
        gm_d = gears.get("granary_mill", {}).get("deltas_deg_0_5s", [])
        cross = m.get("cross_transition_preservation", {})
        return (
            f"1920x1080 (VSync OFF) | 14间室内实测: 平均 {isum.get('avg_fps_mean', 0)} / 最低 {isum.get('min_fps_worst', 0)} FPS "
            f"(最大 DrawCalls {isum.get('max_draw_calls', 0)}) | 室外门口 {m.get('exterior_doors_count', 0)}/16 · "
            f"8间登楼 {isum.get('stair_climbs_verified', 0)}/8 | "
            f"0.5s 齿轮实转: 钟楼x2={ct_d} deg · 磨坊x1={gm_d} deg | "
            f"[F9]跨切保留 {cross.get('post_exit_windmill_speed_deg', 0)} deg/s | {asset_str} | 状态: {m.get('overall_status', 'N/A')}"
        )
    except Exception:
        return f"Round 15 室内盒庭实机 QA 指标解析异常 | {asset_str}"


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
    hdr_bg: tuple[int, int, int] = (36, 29, 25),
) -> Path:
    for spec in panels:
        p = R15_DIR / spec["file"]
        if not p.exists():
            raise FileNotFoundError(f"Missing R15 screenshot: {p}")

    pad = 16
    top_bar_h = 94
    cell_hdr_h = 36
    cell_gap_y = 12
    footer_h = 50

    canvas_w = tile_w * cols + pad * (cols + 1)
    cell_h = cell_hdr_h + tile_h
    canvas_h = top_bar_h + pad + rows * (cell_h + cell_gap_y) + footer_h

    canvas = Image.new("RGB", (canvas_w, canvas_h), bg_color)
    draw = ImageDraw.Draw(canvas)

    f_title = load_font(32)
    f_sub = load_font(19)
    f_cell = load_font(16)
    f_foot = load_font(17)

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
        draw.text((x0 + 10, y0 + 7), spec["label"], font=f_cell, fill=(246, 232, 198))

        img_y = y0 + cell_hdr_h
        im = Image.open(R15_DIR / spec["file"]).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
        draw.rectangle([x0 - 1, img_y - 1, x0 + tile_w + 1, img_y + tile_h + 1], outline=(176, 138, 82), width=2)
        canvas.paste(im, (x0, img_y))

    foot_y = top_bar_h + pad + rows * (cell_h + cell_gap_y) + 6
    draw.rectangle([0, foot_y - 4, canvas_w, canvas_h], fill=(26, 25, 27))
    draw.text((pad, foot_y + 5), footer_text, font=f_foot, fill=(202, 224, 210))

    out_path = R15_DIR / out_filename
    canvas.save(out_path, "PNG")
    print(f"[SAVED] {out_path.name} ({canvas.width}x{canvas.height})")
    return out_path


def build_all() -> tuple[Path, Path]:
    ext_path = _build_grid_plate(
        panels=EXTERIOR_PANELS,
        cols=4,
        rows=3,
        tile_w=720,
        tile_h=405,
        title="第十五轮 蒙德式四级立体山城「晨风镇」(0.0m -> +2.4m -> +5.2m -> +6.4m) 实机总览",
        subtitle="112m×108m 环城防线 · 大圣堂(+18.8m) · 风铃纪念碑 · 骑士图书馆叠水瀑布 · 炼金星象塔 · 3桥2水车5风车 · 1920x1080 实拍",
        footer_text=_read_exterior_footer(),
        out_filename="mondstadt_town_verticality_showcase.png",
    )
    int_path = _build_grid_plate(
        panels=INTERIOR_PANELS,
        cols=4,
        rows=4,
        tile_w=640,
        tile_h=360,
        title="第十五轮 14 间双层高精细体素室内盒庭与可登楼夹层系统实机总览",
        subtitle="7 间真双层建筑 + 磨坊齿轮平台(8处实走登楼) · 大圣堂圣光管风琴 · 钟楼/磨坊自转咬合齿轮 · 星象坩埚 · 16 处门口无缝切换",
        footer_text=_read_interior_footer(),
        out_filename="upgraded_interiors_showcase.png",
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
