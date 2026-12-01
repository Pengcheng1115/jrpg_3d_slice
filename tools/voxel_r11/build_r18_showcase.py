#!/usr/bin/env python3
"""Build Round 18 dual 1080p visual showcase plates from qa_metrics.json and captured stills:
  1) deliverables/round18_xc2_vertical_city/r18_xc2_vertical_city_showcase.png
  2) deliverables/round18_xc2_vertical_city/r18_functional_shops_interiors_showcase.png
"""

from __future__ import annotations

import json
import pathlib
import sys
from typing import Any

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
DELIV_DIR = ROOT / "deliverables" / "round18_xc2_vertical_city"
METRICS_PATH = DELIV_DIR / "qa_metrics.json"
FONT_MEDIUM = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
FONT_REGULAR = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"


def _load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for p in (FONT_MEDIUM, FONT_REGULAR):
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size=size)
            except Exception:
                pass
    return ImageFont.load_default()


def _load_metrics() -> dict[str, Any]:
    if not METRICS_PATH.exists():
        return {}
    return json.loads(METRICS_PATH.read_text(encoding="utf-8"))


def _open_tile(filename: str, tile_w: int, tile_h: int) -> Image.Image:
    p = DELIV_DIR / filename
    if not p.exists():
        raise FileNotFoundError(f"Missing required R18 screenshot: {p}")
    with Image.open(p) as im:
        rgb = im.convert("RGB")
        return rgb.resize((tile_w, tile_h), Image.Resampling.LANCZOS)


def _render_plate(
    out_path: pathlib.Path,
    title: str,
    subtitle: str,
    tiles: list[tuple[str, str]],
    footer_lines: list[str],
    cols: int = 4,
    tile_w: int = 860,
    tile_h: int = 484,
) -> None:
    rows = (len(tiles) + cols - 1) // cols
    margin_x = 36
    gap_x = 22
    gap_y = 22
    header_h = 112
    caption_h = 38
    footer_h = 34 + 30 * len(footer_lines) + 20

    canvas_w = margin_x * 2 + cols * tile_w + (cols - 1) * gap_x
    canvas_h = header_h + rows * (tile_h + caption_h) + (rows - 1) * gap_y + footer_h + 24

    canvas = Image.new("RGB", (canvas_w, canvas_h), (24, 28, 36))
    draw = ImageDraw.Draw(canvas)

    f_title = _load_font(40)
    f_sub = _load_font(22)
    f_cap = _load_font(20)
    f_foot = _load_font(21)

    # Header bar
    draw.rectangle([0, 0, canvas_w, header_h - 8], fill=(32, 38, 49))
    draw.rectangle([0, header_h - 10, canvas_w, header_h - 6], fill=(215, 169, 74))
    draw.text((margin_x, 16), title, fill=(247, 238, 218), font=f_title)
    draw.text((margin_x, 68), subtitle, fill=(176, 206, 224), font=f_sub)

    for idx, (fname, label) in enumerate(tiles):
        r = idx // cols
        c = idx % cols
        x0 = margin_x + c * (tile_w + gap_x)
        y0 = header_h + r * (tile_h + caption_h + gap_y)

        # Card border & caption header
        draw.rectangle([x0 - 2, y0 - 2, x0 + tile_w + 2, y0 + caption_h + tile_h + 2], fill=(64, 74, 92))
        draw.rectangle([x0, y0, x0 + tile_w, y0 + caption_h], fill=(40, 48, 62))
        draw.text((x0 + 12, y0 + 7), label, fill=(246, 232, 198), font=f_cap)

        tile_img = _open_tile(fname, tile_w, tile_h)
        canvas.paste(tile_img, (x0, y0 + caption_h))

    # Footer metrics strip
    fy0 = canvas_h - footer_h
    draw.rectangle([0, fy0, canvas_w, canvas_h], fill=(28, 34, 44))
    draw.rectangle([0, fy0, canvas_w, fy0 + 4], fill=(100, 239, 224))
    for li, line in enumerate(footer_lines):
        draw.text((margin_x, fy0 + 16 + li * 30), line, fill=(224, 240, 234), font=f_foot)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG")
    print(f"[R18-SHOWCASE] Wrote {out_path} ({canvas_w}x{canvas_h})")


def main() -> int:
    metrics = _load_metrics()
    if not metrics:
        print(f"ERROR: Missing metrics JSON at {METRICS_PATH}", file=sys.stderr)
        return 1

    # 1. Plate A: XC2 5-Tier Vertical City + 4 Square Districts + Anti-Occlusion + Glide
    city_tiles = [
        ("ext_01_topdown_south_gate_yaw0.png", "01. -38deg 俯视主城 (T0->T4 0->+22m)"),
        ("ext_02_arcade_underpass.png", "02. T0 跨街拱廊底街与天桥阴影"),
        ("ext_03_occlusion_behind_building.png", "03. 背墙双保险: 角色轮廓透视 + 建筑半透"),
        ("ext_04_t2_plaza_morris_p0_s01.png", "04. T2(+10m) 风铃喷泉广场与莫里斯 (P0_S01)"),
        ("ext_05_modular_stairs_t3_t4.png", "05. 零错位模数楼梯 (0->+22m 无跳步行登顶)"),
        ("ext_06_outdoor_lifts.png", "06. 室外双机械风场升降梯 (0/5/10/16/22m)"),
        ("ext_07_glide_22m_overpass.png", "07. +22m 天空跳台风铃滑翔翼越桥斜飞"),
        ("ext_08_overview_285m_sunny.png", "08. [V] 285m 方形五大区全域俯瞰"),
        ("ext_09_district_east_farm.png", "09. 东区阶梯农庄麦田与风车 (0->+5.0m)"),
        ("ext_10_district_west_ruins.png", "10. 西区古林瀑布溪桥苔藓遗迹 (0->+6.0m)"),
        ("ext_11_district_south_harbor.png", "11. 南区商旅大道与方形石砌海港木码头"),
        ("ext_12_district_north_watchpost.png", "12. 北区高地牧场与北境哨所瞭望台 (+11.5m)"),
        ("ext_13_mia_bakery_p0_s01.png", "13. 米娅面包坊 (P0_S01 Beat 2 防抢门验证)"),
        ("ext_14_mia_cg_p0_01.png", "14. cg_p0_01_mia_charm CG 剧情演出"),
        ("ext_15_north_gate_p0_s02.png", "15. 北门 P0_S02 巴隆与莉娜"),
        ("ext_17_ash_snow_overview.png", "16. [F9] 灰雪风停实景 (风车/水车 0.0 deg/s)"),
    ]

    op = metrics.get("outdoor_perf", {})
    cam = metrics.get("camera", {})
    occ = metrics.get("occlusion", {})
    glide = metrics.get("glider", {})
    npcs = metrics.get("outdoor_npcs", {})
    f9 = metrics.get("f9_ash_snow", {})
    rot = metrics.get("outdoor_rotators", {})
    sh = metrics.get("shadows", {})

    city_footer = [
        (
            f"状态: {metrics.get('overall_status')} | 1920x1080 VSync-OFF | "
            f"室外2.5s冲刺 min_fps={op.get('min_fps')} draw_calls={op.get('draw_calls')} | "
            f"俯角={cam.get('pitch_deg')}deg 晃动={cam.get('max_pitch_wobble_deg')}deg | "
            f"4-Splits阴影 opacity={sh.get('shadow_opacity')}"
        ),
        (
            f"背墙防遮挡: silhouette={occ.get('behind_building_silhouette_active')} faded_nodes={occ.get('behind_building_faded_count')} | "
            f"+22m滑翔水平距={glide.get('horizontal_dist_m')}m (glider_visible={glide.get('glider_visible')}) | "
            f"活NPC={npcs.get('actual_moved_1s')}/{npcs.get('total_count')} | "
            f"风车={rot.get('windmill_count')} 水车={rot.get('waterwheel_count')} [F9]max={f9.get('windmill_max_deg_stopped')}deg"
        ),
    ]

    _render_plate(
        DELIV_DIR / "r18_xc2_vertical_city_showcase.png",
        "晨风镇物语 Round 18 - 《异度之刃2》5 级立体城邦与五大方形大区验收总览",
        "0->+22m 模数零错位阶梯 | 双风场升降梯 | +22m 风铃滑翔 | 东西南北方形四区 | 背墙剪影与半透防遮挡",
        city_tiles,
        city_footer,
        cols=4,
    )

    # 2. Plate B: 6 Functional Layered Sliced Zero-Green Interiors + Parchment RPG UI + Mechanisms
    int_tiles = [
        ("int_01_weapon_smith_1f.png", "01. 武器铺 1F 炽火锻台 (2F 视觉切片已隐藏)"),
        ("ui_01_weapon_shop.png", "02. 武器铺 UI 购入风钢剑/夜巡皮甲并装备艾伦"),
        ("int_02_weapon_smith_2f.png", "03. 武器铺 2F 骑士甲胄廊 (零绿边/零黑边 + 宝箱)"),
        ("int_03_item_shop_1f.png", "04. 道具坊 1F 药草补给台 (暖雾背景 #CFC8BC)"),
        ("ui_02_item_shop.png", "05. 道具店 UI 实购草药 (金币与库存实时入账)"),
        ("int_04_alchemy_lab_2f.png", "06. 炼金坊 2F 炼金阵与 4 旋转仪 + 宝箱"),
        ("ui_03_alchemy_synth.png", "07. 炼金合成 UI 调和晨风圣露 (合成次数 +1)"),
        ("int_05_tavern_cellar_b1.png", "08. 酒馆 B1(-3.2m) 地下陈酿酒窖 (1F/2F 已切片)"),
        ("int_06_tavern_1f.png", "09. 酒馆 1F 壁炉盛宴厅与吟游诗人舞台"),
        ("ui_04_tavern_inn.png", "10. 旅馆 30G 投宿 UI (全队 3 人 HP/MP 100% 恢复)"),
        ("int_07_tavern_rooms_2f.png", "11. 酒馆 2F 三间独立隔断客房"),
        ("int_08_guild_hall_1f.png", "12. 冒险者公会 1F 委托大厅"),
        ("ui_05_guild_bounties.png", "13. 公会悬赏 UI 接取与交付赏金"),
        ("int_09_guild_council_2f.png", "14. 公会 2F 五层晨风立体防务沙盘与宝箱"),
        ("ui_06_bag_equip.png", "15. [B] 羊皮纸行囊与装备总览面板"),
        ("int_10_cathedral_crypt_b1.png", "16. 圣堂 B1 圣龛拉杆降栅开宝箱 (1F/2F 已切片)"),
        ("int_11_cathedral_1f.png", "17. 大圣堂 1F 主祭坛免费祈福 (Cutaway A)"),
        ("int_12_cathedral_organ_2f.png", "18. 大圣堂 2F 金色管风琴唱诗坛"),
        ("int_14_clocktower_gears_2f.png", "19. 官邸钟楼 2F 4枚咬合巨齿 + 2x 变速拉杆"),
        ("int_15_clocktower_belfry_3f.png", "20. 官邸钟楼 3F(+7.2m) 三层升降梯直达钟室"),
    ]

    rpg = metrics.get("rpg_closure", {})
    ws = rpg.get("weapon_shop", {})
    ia = rpg.get("item_and_alchemy", {})
    ti = rpg.get("tavern_inn", {})
    gb = rpg.get("guild_and_bag", {})
    ct = rpg.get("clocktower", {})

    int_footer = [
        (
            f"6座室内全检: min_fps={metrics.get('min_interior_fps')} (>=60) | max_draw_calls={metrics.get('max_interior_draw_calls')} (<220) | "
            f"max_edge_black_ratio={metrics.get('max_edge_black_ratio')} (<0.02) | max_edge_neon_green_ratio={metrics.get('max_edge_neon_green_ratio')} (<0.02)"
        ),
        (
            f"RPG实测数值: 艾伦 ATK {ws.get('aren_atk_before')}->{ws.get('aren_atk_after')} DEF {ws.get('aren_def_before')}->{ws.get('aren_def_after')} HP+{ws.get('aren_max_hp_delta')} | "
            f"炼金={ia.get('total_syntheses')}次 旅馆恢复={ti.get('all_party_100pct_restored')} 公会赏金=+{gb.get('bounty_gold_earned')}G | "
            f"钟楼齿轮 1x={ct.get('gears_1x_min_deg_0_5s')}deg -> 2x={ct.get('gears_2x_min_deg_0_5s')}deg (0.5s)"
        ),
    ]

    _render_plate(
        DELIV_DIR / "r18_functional_shops_interiors_showcase.png",
        "晨风镇物语 Round 18 - 6 座功能分层零绿边室内与完整 RPG 玩法闭环总览",
        "逐层 visual_root 切片显隐 | 零绿边/零黑洞像素门禁 | 武器防具/炼金/旅馆/公会/行囊 UI | 圣墓机关与钟楼 3 层升降梯",
        int_tiles,
        int_footer,
        cols=4,
        tile_w=840,
        tile_h=472,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
