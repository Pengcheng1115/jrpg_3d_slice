#!/usr/bin/env python3
"""Render top-down world trajectory & collision defect heatmap PNG from R41 wander telemetry."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any, Dict, List, Tuple

from PIL import Image, ImageDraw, ImageFont

WORLD_MIN_X = -355.0
WORLD_MAX_X = 265.0
WORLD_MIN_Z = -550.0
WORLD_MAX_Z = 330.0

CANVAS_W = 2200
CANVAS_H = 2600
HEADER_H = 120
FOOTER_H = 110
PAD = 60

BOT_COLORS = [
    (74, 198, 255),   # Bot 0: City + Harbor (sky blue)
    (102, 230, 138),  # Bot 1: North Outskirts + Highlands (emerald)
    (255, 206, 86),   # Bot 2: South Bay (amber gold)
    (232, 132, 255),  # Bot 3: East/West/North Roads + Old Mill (violet)
]


def _load_font(size: int) -> ImageFont.FreeTypeFont:
    repo_root = Path(__file__).resolve().parents[2]
    for p in (
        repo_root / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
        Path(r"C:\Windows\Fonts\msyh.ttc"),
        Path(r"C:\Windows\Fonts\simhei.ttf"),
    ):
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size)
            except Exception:
                pass
    return ImageFont.load_default()


def _world_to_px(x: float, z: float) -> Tuple[int, int]:
    map_w = CANVAS_W - 2 * PAD
    map_h = CANVAS_H - HEADER_H - FOOTER_H - 2 * PAD
    scale = min(map_w / (WORLD_MAX_X - WORLD_MIN_X), map_h / (WORLD_MAX_Z - WORLD_MIN_Z))
    ox = PAD + (map_w - (WORLD_MAX_X - WORLD_MIN_X) * scale) * 0.5
    oy = HEADER_H + PAD + (map_h - (WORLD_MAX_Z - WORLD_MIN_Z) * scale) * 0.5
    px = int(round(ox + (x - WORLD_MIN_X) * scale))
    py = int(round(oy + (z - WORLD_MIN_Z) * scale))
    return px, py


def _draw_world_rect(draw: ImageDraw.ImageDraw, x0: float, z0: float, x1: float, z1: float, fill: Tuple[int, int, int], outline: Tuple[int, int, int], label: str, font: ImageFont.FreeTypeFont) -> None:
    p0 = _world_to_px(x0, z0)
    p1 = _world_to_px(x1, z1)
    draw.rectangle([p0[0], p0[1], p1[0], p1[1]], fill=fill, outline=outline, width=2)
    if label:
        draw.text((p0[0] + 8, p0[1] + 6), label, fill=(215, 232, 248), font=font)


def render_heatmap(report_path: Path, out_png: Path) -> Dict[str, Any]:
    data = json.loads(report_path.read_text(encoding="utf-8"))
    img = Image.new("RGB", (CANVAS_W, CANVAS_H), (14, 21, 32))
    draw = ImageDraw.Draw(img, "RGBA")

    f_title = _load_font(34)
    f_sub = _load_font(22)
    f_lbl = _load_font(18)

    # Region footprints
    _draw_world_rect(draw, -92.0, -458.0, 92.0, -290.0, (22, 46, 40), (68, 132, 108), "North Highlands", f_lbl)
    _draw_world_rect(draw, -26.0, -524.0, 26.0, -458.0, (32, 48, 68), (94, 146, 198), "North Gate", f_lbl)
    _draw_world_rect(draw, -66.0, -290.0, 66.0, -91.5, (28, 48, 36), (82, 136, 94), "North Outskirts", f_lbl)
    _draw_world_rect(draw, 91.5, -37.2, 244.5, 37.2, (46, 42, 28), (168, 146, 78), "East Royal Road", f_lbl)
    _draw_world_rect(draw, -242.0, -37.2, -91.5, 37.2, (24, 46, 38), (82, 152, 118), "West Forest Ave", f_lbl)
    _draw_world_rect(draw, -336.0, -44.0, -242.08, 44.0, (22, 52, 56), (72, 192, 198), "D1 Old Windmill", f_lbl)
    _draw_world_rect(draw, -85.0, 121.0, 85.0, 312.0, (20, 44, 68), (64, 144, 206), "South Bay Archipelago", f_lbl)

    # Windbell City circles (R=29, 60, 92, 112)
    c_px = _world_to_px(0.0, 0.0)
    r_px_edge = _world_to_px(112.0, 0.0)[0] - c_px[0]
    for r_m, col in [(112.0, (58, 108, 148)), (92.0, (74, 132, 168)), (60.0, (92, 156, 192)), (29.0, (124, 188, 224))]:
        rr = _world_to_px(r_m, 0.0)[0] - c_px[0]
        draw.ellipse([c_px[0] - rr, c_px[1] - rr, c_px[0] + rr, c_px[1] + rr], outline=col, width=2)
    draw.text((c_px[0] - r_px_edge + 12, c_px[1] - r_px_edge + 8), "Windbell City (0..24m)", fill=(220, 238, 255), font=f_lbl)

    # Density grid + bot paths
    cell_counts: Dict[Tuple[int, int], int] = {}
    bots: List[Dict[str, Any]] = data.get("bots", [])
    for b in bots:
        bid = int(b.get("bot_id", 0))
        col = BOT_COLORS[bid % len(BOT_COLORS)]
        traj = b.get("trajectory", [])
        pts: List[Tuple[int, int]] = []
        for pt in traj:
            if len(pt) >= 3:
                px, py = _world_to_px(float(pt[0]), float(pt[2]))
                pts.append((px, py))
                cell = (px // 12, py // 12)
                cell_counts[cell] = cell_counts.get(cell, 0) + 1
        if len(pts) >= 2:
            draw.line(pts, fill=(col[0], col[1], col[2], 165), width=3)

    # Overlay semi-transparent density hot cells
    max_cnt = max(cell_counts.values()) if cell_counts else 1
    for (cx, cy), cnt in cell_counts.items():
        alpha = int(min(180, 35 + 145 * (cnt / max(1, max_cnt))))
        draw.rectangle([cx * 12, cy * 12, cx * 12 + 11, cy * 12 + 11], fill=(255, 130, 40, alpha))

    # Defect markers
    for b in bots:
        for ev in b.get("stuck_over_3s", []):
            p = ev.get("pos", [0, 0, 0])
            px, py = _world_to_px(float(p[0]), float(p[2]))
            draw.rectangle([px - 9, py - 9, px + 9, py + 9], fill=(255, 48, 48, 235), outline=(255, 255, 255), width=2)
        for ev in b.get("fell_below_ground", []):
            p = ev.get("pos", [0, 0, 0])
            px, py = _world_to_px(float(p[0]), float(p[2]))
            draw.line([(px - 10, py - 10), (px + 10, py + 10)], fill=(255, 64, 224), width=4)
            draw.line([(px - 10, py + 10), (px + 10, py - 10)], fill=(255, 64, 224), width=4)
        for ev in b.get("wall_clip", []):
            p = ev.get("pos", [0, 0, 0])
            px, py = _world_to_px(float(p[0]), float(p[2]))
            draw.polygon([(px, py - 11), (px - 10, py + 9), (px + 10, py + 9)], fill=(255, 232, 42, 235), outline=(30, 30, 30))

    # Header & Footer
    draw.rectangle([0, 0, CANVAS_W, HEADER_H], fill=(22, 34, 52))
    sim_min = float(data.get("total_sim_minutes", 0.0))
    n_stuck = int(data.get("stuck_over_3s_count", 0))
    n_fall = int(data.get("fell_below_ground_count", 0))
    n_clip = int(data.get("wall_clip_count", 0))
    scene_nm = str(data.get("target_scene", ""))
    draw.text((28, 18), f"R41 4-Bot Collision Random Wander Heatmap ({sim_min:.1f} Simulated Minutes)", fill=(255, 230, 155), font=f_title)
    draw.text((28, 70), f"Scene: {scene_nm}  |  stuck>3s: {n_stuck}  |  fell_below_ground: {n_fall}  |  wall_clip: {n_clip}  |  PASS={bool(data.get('all_pass', False))}", fill=(186, 224, 250), font=f_sub)

    draw.rectangle([0, CANVAS_H - FOOTER_H, CANVAS_W, CANVAS_H], fill=(20, 30, 46))
    lx = 32
    ly = CANVAS_H - FOOTER_H + 20
    for idx, b in enumerate(bots):
        col = BOT_COLORS[int(b.get("bot_id", idx)) % len(BOT_COLORS)]
        draw.rectangle([lx, ly + 4, lx + 20, ly + 22], fill=col)
        draw.text((lx + 28, ly), f"Bot{b.get('bot_id', idx)} {b.get('region', '')} ({b.get('sim_minutes', 0):.1f}m)", fill=(230, 240, 250), font=f_lbl)
        lx += 520
    ly2 = CANVAS_H - 46
    draw.rectangle([32, ly2, 50, ly2 + 18], fill=(255, 48, 48), outline=(255, 255, 255))
    draw.text((60, ly2 - 2), f"stuck > 3s ({n_stuck})", fill=(255, 190, 190), font=f_lbl)
    draw.text((310, ly2 - 2), f"X = fell_below_ground ({n_fall})", fill=(255, 180, 245), font=f_lbl)
    draw.text((640, ly2 - 2), f"Triangle = wall_clip ({n_clip})", fill=(255, 242, 150), font=f_lbl)

    out_png.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out_png, optimize=True)
    return {
        "ok": out_png.exists() and out_png.stat().st_size > 10000,
        "heatmap_png": str(out_png),
        "total_sim_minutes": sim_min,
        "stuck_over_3s_count": n_stuck,
        "fell_below_ground_count": n_fall,
        "wall_clip_count": n_clip,
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", required=True)
    ap.add_argument("--output", required=True)
    args = ap.parse_args()
    res = render_heatmap(Path(args.input), Path(args.output))
    print(json.dumps(res, ensure_ascii=False, indent=2))
    return 0 if res.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
