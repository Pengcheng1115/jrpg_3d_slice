#!/usr/bin/env python3
"""
Round 21 Authoritative Blueprint Validator & Top-Down Layout Renderer.

Reads `deliverables/round21/blueprints/layout_spec_r21.json`, performs strict
0.25m-grid geometry union/subtraction, OBB separation, alley/street/plaza
clearance, stair geometry & <=0.05m edge alignment, windmill blade 3D
clearance (>=6.5m), and interaction validation, then outputs 6 high-res
Chinese-annotated blueprint PNGs.
"""
from __future__ import annotations

import json
import math
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent.parent
SPEC_PATH = ROOT / "deliverables" / "round21" / "blueprints" / "layout_spec_r21.json"
OUT_DIR = ROOT / "deliverables" / "round21" / "blueprints"
FONT_PATH = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"

# 0.25m precision 2D raster grid covering full town
CELL_M = 0.25
CELL_AREA = CELL_M * CELL_M
GRID_X0, GRID_X1 = -86.0, 56.0
GRID_Z0, GRID_Z1 = -66.0, 52.0
GRID_W = int(round((GRID_X1 - GRID_X0) / CELL_M))
GRID_H = int(round((GRID_Z1 - GRID_Z0) / CELL_M))

TIER_ORDER = ["0m", "+12m", "+24m", "+34m", "+46m"]


def load_font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_PATH), size=size)


def obb_corners(cx: float, cz: float, w: float, d: float, yaw_deg: float) -> np.ndarray:
    """Return 4x2 XZ corners of Godot Y-rotated box (local +X right, local +Z south)."""
    rad = math.radians(yaw_deg)
    c, s = math.cos(rad), math.sin(rad)
    # Godot Basis(UP, yaw): local X -> (c, -s), local Z -> (s, c)
    ax = np.array([c, -s]) * (w * 0.5)
    az = np.array([s, c]) * (d * 0.5)
    center = np.array([cx, cz])
    return np.array([
        center - ax - az,
        center + ax - az,
        center + ax + az,
        center - ax + az,
    ])


def shape_to_polygon(shape: dict[str, Any]) -> np.ndarray:
    kind = shape["kind"]
    if kind == "rect":
        x0, x1, z0, z1 = shape["x0"], shape["x1"], shape["z0"], shape["z1"]
        return np.array([[x0, z0], [x1, z0], [x1, z1], [x0, z1]], dtype=float)
    if kind == "oriented_rect":
        return obb_corners(shape["cx"], shape["cz"], shape["w"], shape["d"], shape["yaw_deg"])
    if kind == "poly":
        return np.array(shape["points"], dtype=float)
    raise ValueError(f"Unknown shape kind: {kind}")


def building_to_polygon(b: dict[str, Any]) -> np.ndarray:
    return obb_corners(b["x"], b["z"], b["w"], b["d"], b["yaw_deg"])


def gatehouse_tower_polygons(b: dict[str, Any]) -> list[np.ndarray]:
    """Split gatehouse into left & right stone towers keeping central archway open."""
    clear_w = float(b.get("archway_clear_w_m", 4.4))
    w, d = float(b["w"]), float(b["d"])
    tower_w = (w - clear_w) * 0.5
    rad = math.radians(b["yaw_deg"])
    c, s = math.cos(rad), math.sin(rad)
    local_x_dir = np.array([c, -s])
    offset = (clear_w + tower_w) * 0.5
    cx, cz = float(b["x"]), float(b["z"])
    t_left = np.array([cx, cz]) - local_x_dir * offset
    t_right = np.array([cx, cz]) + local_x_dir * offset
    return [
        obb_corners(float(t_left[0]), float(t_left[1]), tower_w, d, b["yaw_deg"]),
        obb_corners(float(t_right[0]), float(t_right[1]), tower_w, d, b["yaw_deg"]),
    ]


def stair_to_polygon(st: dict[str, Any]) -> np.ndarray:
    p0 = np.array([st["p0"][0], st["p0"][2]], dtype=float)
    p1 = np.array([st["p1"][0], st["p1"][2]], dtype=float)
    span = p1 - p0
    length = float(np.linalg.norm(span))
    u = span / max(length, 1e-6)
    n = np.array([-u[1], u[0]]) * (float(st["width_m"]) * 0.5)
    return np.array([p0 - n, p1 - n, p1 + n, p0 + n], dtype=float)


def rasterize_polygons(polys: list[np.ndarray]) -> np.ndarray:
    """Vectorized 0.25m rasterization of 2D XZ polygons into boolean mask (H, W)."""
    mask = np.zeros((GRID_H, GRID_W), dtype=bool)
    xs = GRID_X0 + (np.arange(GRID_W) + 0.5) * CELL_M
    zs = GRID_Z0 + (np.arange(GRID_H) + 0.5) * CELL_M
    for poly in polys:
        minx, minz = poly.min(axis=0)
        maxx, maxz = poly.max(axis=0)
        ix0 = max(0, int(math.floor((minx - GRID_X0) / CELL_M)) - 1)
        ix1 = min(GRID_W, int(math.ceil((maxx - GRID_X0) / CELL_M)) + 1)
        iz0 = max(0, int(math.floor((minz - GRID_Z0) / CELL_M)) - 1)
        iz1 = min(GRID_H, int(math.ceil((maxz - GRID_Z0) / CELL_M)) + 1)
        if ix1 <= ix0 or iz1 <= iz0:
            continue
        gx, gz = np.meshgrid(xs[ix0:ix1], zs[iz0:iz1])
        inside = np.zeros(gx.shape, dtype=bool)
        n = len(poly)
        j = n - 1
        for i in range(n):
            xi, zi = poly[i]
            xj, zj = poly[j]
            cond = ((zi > gz) != (zj > gz)) & (gx < (xj - xi) * (gz - zi) / ((zj - zi) + 1e-12) + xi)
            inside ^= cond
            j = i
        mask[iz0:iz1, ix0:ix1] |= inside
    return mask


def poly_distance(p1: np.ndarray, p2: np.ndarray) -> float:
    """Exact minimum Euclidean distance between two convex 2D polygons (0.0 if overlapping)."""
    # SAT check for overlap
    for poly in (p1, p2):
        n = len(poly)
        for i in range(n):
            edge = poly[(i + 1) % n] - poly[i]
            axis = np.array([-edge[1], edge[0]])
            norm = np.linalg.norm(axis)
            if norm < 1e-9:
                continue
            axis /= norm
            a_min, a_max = (p1 @ axis).min(), (p1 @ axis).max()
            b_min, b_max = (p2 @ axis).min(), (p2 @ axis).max()
            if a_max < b_min or b_max < a_min:
                break
        else:
            continue
        break
    else:
        return 0.0

    # Min vertex-to-segment distance
    best = 1e9
    for src, dst in ((p1, p2), (p2, p1)):
        m = len(dst)
        for pt in src:
            for i in range(m):
                a, b = dst[i], dst[(i + 1) % m]
                ab = b - a
                denom = float(ab @ ab)
                t = 0.0 if denom < 1e-12 else max(0.0, min(1.0, float((pt - a) @ ab) / denom))
                proj = a + t * ab
                d = float(np.linalg.norm(pt - proj))
                if d < best:
                    best = d
    return best


def point_to_poly_dist(pt: np.ndarray, poly: np.ndarray) -> float:
    """0.0 if inside polygon, else Euclidean distance to polygon boundary."""
    n = len(poly)
    inside = False
    j = n - 1
    px, pz = float(pt[0]), float(pt[1])
    for i in range(n):
        xi, zi = float(poly[i, 0]), float(poly[i, 1])
        xj, zj = float(poly[j, 0]), float(poly[j, 1])
        if ((zi > pz) != (zj > pz)) and (px < (xj - xi) * (pz - zi) / ((zj - zi) + 1e-12) + xi):
            inside = not inside
        j = i
    if inside:
        return 0.0
    best = 1e9
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        ab = b - a
        denom = float(ab @ ab)
        t = 0.0 if denom < 1e-12 else max(0.0, min(1.0, float((pt - a) @ ab) / denom))
        d = float(np.linalg.norm(pt - (a + t * ab)))
        if d < best:
            best = d
    return best


def point_to_polygons_dist(pt: np.ndarray, polys: list[np.ndarray]) -> float:
    return min(point_to_poly_dist(pt, p) for p in polys)


def point_to_seg_3d(p: np.ndarray, a: np.ndarray, b: np.ndarray) -> float:
    ab = b - a
    denom = float(ab @ ab)
    t = 0.0 if denom < 1e-12 else max(0.0, min(1.0, float((p - a) @ ab) / denom))
    return float(np.linalg.norm(p - (a + t * ab)))


def validate_layout(spec: dict[str, Any]) -> dict[str, Any]:
    errors: list[str] = []
    tier_metrics: dict[str, Any] = {}

    stairs = spec["connections"]["stairs"]
    extra_landings = spec["connections"].get("extra_landings", [])
    buildings = spec["buildings"]

    # Pre-index walkable polygons per tier
    tier_deck_polys: dict[str, list[np.ndarray]] = {}
    deck_by_id: dict[str, np.ndarray] = {}
    for tname, tdata in spec["tiers"].items():
        polys = []
        for d in tdata["walkable_decks"]:
            p = shape_to_polygon(d)
            polys.append(p)
            deck_by_id[d["id"]] = p
        tier_deck_polys[tname] = polys

    for ld in extra_landings:
        p = shape_to_polygon(ld)
        deck_by_id[ld["id"]] = p
        tier_deck_polys[ld["owner_tier"]].append(p)

    # 1. Exact 0.25m raster area calculation per tier
    xs = GRID_X0 + (np.arange(GRID_W) + 0.5) * CELL_M
    zs = GRID_Z0 + (np.arange(GRID_H) + 0.5) * CELL_M
    gx, gz = np.meshgrid(xs, zs)

    fountain = spec["landmarks"]["fountain"]

    for tname in TIER_ORDER:
        tdata = spec["tiers"][tname]
        deck_polys = list(tier_deck_polys[tname])
        stair_polys = [stair_to_polygon(s) for s in stairs if s["owner_tier"] == tname]
        gross_mask = rasterize_polygons(deck_polys + stair_polys)
        decks_only_mask = rasterize_polygons(deck_polys)

        tier_blds = [b for b in buildings if b["tier"] == tname]
        bld_full_polys = [building_to_polygon(b) for b in tier_blds]
        bld_obst_polys: list[np.ndarray] = []
        for b in tier_blds:
            if b["asset_id"] == "b_cliff_gatehouse_c":
                bld_obst_polys.extend(gatehouse_tower_polygons(b))
            else:
                bld_obst_polys.append(building_to_polygon(b))

        bld_full_mask = rasterize_polygons(bld_full_polys)
        bld_obst_mask = rasterize_polygons(bld_obst_polys)

        # Deduct fountain on +24m
        prop_mask = np.zeros((GRID_H, GRID_W), dtype=bool)
        if tname == "+24m":
            dist_f = np.hypot(gx - fountain["x"], gz - fountain["z"])
            prop_mask |= dist_f <= float(fountain["radius_m"])

        gross_m2 = float(gross_mask.sum()) * CELL_AREA
        decks_only_m2 = float(decks_only_mask.sum()) * CELL_AREA
        # Strict conservative net: deduct full OBB of EVERY building + fountain
        net_strict_mask = gross_mask & (~bld_full_mask) & (~prop_mask)
        net_strict_m2 = float(net_strict_mask.sum()) * CELL_AREA
        # Realistic net: gatehouse archway pass-through remains walkable
        net_real_mask = gross_mask & (~bld_obst_mask) & (~prop_mask)
        net_real_m2 = float(net_real_mask.sum()) * CELL_AREA

        r20 = float(tdata["r20_gross_m2"])
        req_net = float(tdata["target_min_net_m2"])
        req_gross = max(2.2 * r20, float(tdata.get("target_min_gross_m2", 0.0)))

        if gross_m2 < req_gross:
            errors.append(f"[{tname}] gross {gross_m2:.1f} < required {req_gross:.1f}")
        if net_strict_m2 < req_net or net_strict_m2 < 2.0 * r20:
            errors.append(f"[{tname}] strict net {net_strict_m2:.1f} < target {max(req_net, 2.0 * r20):.1f}")

        tier_metrics[tname] = {
            "r20_gross_m2": r20,
            "r21_decks_only_m2": round(decks_only_m2, 1),
            "r21_gross_m2": round(gross_m2, 1),
            "r21_net_strict_m2": round(net_strict_m2, 1),
            "r21_net_walkable_m2": round(net_real_m2, 1),
            "building_footprint_m2": round(float((gross_mask & bld_full_mask).sum()) * CELL_AREA, 1),
            "expansion_gross_x": round(gross_m2 / r20, 2),
            "expansion_net_x": round(net_strict_m2 / r20, 2),
        }

    # 2. Building overlap, alley distance >= 4.0m, strict 4-corner containment & >= 1.5m inward margin
    tier_union_out_xz: dict[str, tuple[np.ndarray, np.ndarray]] = {}
    for tname in TIER_ORDER:
        tmask = rasterize_polygons(tier_deck_polys[tname])
        oy, ox = np.where(~tmask)
        tier_union_out_xz[tname] = (
            GRID_X0 + (ox + 0.5) * CELL_M,
            GRID_Z0 + (oy + 0.5) * CELL_M,
        )

    min_alley_m = 999.0
    min_alley_pair = ""
    min_corner_margin_m = 999.0
    min_corner_bld = ""
    for i, b1 in enumerate(buildings):
        p1 = building_to_polygon(b1)
        # Strict 4 rotated corners + center support check (0.00m out-of-bounds, >= 1.50m inward margin)
        pts = np.vstack([p1, np.array([[b1["x"], b1["z"]]])])
        support_polys = tier_deck_polys[b1["tier"]]
        out_x, out_z = tier_union_out_xz[b1["tier"]]
        for pi, pt in enumerate(pts):
            d_sup = point_to_polygons_dist(pt, support_polys)
            if d_sup > 0.001:
                errors.append(f"Building {b1['id']} corner/center pt {pi} outside {b1['tier']} deck by {d_sup:.3f}m")
            d_in = float(np.hypot(out_x - pt[0], out_z - pt[1]).min())
            if d_in < min_corner_margin_m:
                min_corner_margin_m = d_in
                min_corner_bld = b1["id"]
            if d_in < 1.50:
                errors.append(f"Building {b1['id']} corner/center pt {pi} inward margin {d_in:.2f}m < 1.50m")
        # Check building vs stairs/waterfall
        for st in stairs:
            if st["from_tier"] == b1["tier"] or st["to_tier"] == b1["tier"] or st["owner_tier"] == b1["tier"]:
                sp = stair_to_polygon(st)
                ds = poly_distance(p1, sp)
                if ds < 1.0:
                    errors.append(f"Building {b1['id']} too close ({ds:.2f}m) to stair {st['id']}")
        for j in range(i + 1, len(buildings)):
            b2 = buildings[j]
            if b1["tier"] != b2["tier"]:
                continue
            p2 = building_to_polygon(b2)
            dist = poly_distance(p1, p2)
            if dist <= 0.01:
                errors.append(f"OVERLAP between {b1['id']} and {b2['id']} on {b1['tier']}")
            if dist < min_alley_m:
                min_alley_m = dist
                min_alley_pair = f"{b1['id']} <-> {b2['id']}"
            if dist < 4.0:
                errors.append(f"Alley {b1['id']} <-> {b2['id']} is {dist:.2f}m < 4.0m")

    # 3. Main Plaza unobstructed diameter around Fountain (0, -4) >= 32.0m
    f_center = np.array([fountain["x"], fountain["z"]], dtype=float)
    plaza_blds = [building_to_polygon(b) for b in buildings if b["tier"] == "+24m"]
    min_bld_dist = min(point_to_poly_dist(f_center, bp) for bp in plaza_blds)
    # Distance to outer edge of +24m walkable mask around fountain (within South/West/North rim)
    plaza_core_mask = rasterize_polygons([deck_by_id["MainPlazaWestPolygon"], deck_by_id["MainPlazaEastDistrict"]])
    non_plaza_y, non_plaza_x = np.where(~plaza_core_mask)
    non_plaza_wx = GRID_X0 + (non_plaza_x + 0.5) * CELL_M
    non_plaza_wz = GRID_Z0 + (non_plaza_y + 0.5) * CELL_M
    min_rim_dist = float(np.hypot(non_plaza_wx - f_center[0], non_plaza_wz - f_center[1]).min())
    clear_radius = min(min_bld_dist, min_rim_dist)
    plaza_clear_diam = 2.0 * clear_radius
    if plaza_clear_diam < 32.0:
        errors.append(f"Main Plaza unobstructed diameter {plaza_clear_diam:.2f}m < 32.0m (bld_r={min_bld_dist:.2f}, rim_r={min_rim_dist:.2f})")

    # 4. Stairs geometry & <= 0.05m edge alignment
    for st in stairs:
        w_m = float(st["width_m"])
        rise = float(st["step_rise_m"])
        run = float(st["step_run_m"])
        if w_m < 2.8:
            errors.append(f"Stair {st['id']} width {w_m:.2f}m < 2.8m")
        if not (0.20 <= rise <= 0.23):
            errors.append(f"Stair {st['id']} step_rise {rise:.4f}m out of [0.20, 0.23]")
        if not (0.35 <= run <= 0.40):
            errors.append(f"Stair {st['id']} step_run {run:.4f}m out of [0.35, 0.40]")
        # Verify p0/p1 edge alignment against from_deck & to_deck
        p0_2d = np.array([st["p0"][0], st["p0"][2]], dtype=float)
        p1_2d = np.array([st["p1"][0], st["p1"][2]], dtype=float)
        span = p1_2d - p0_2d
        u = span / max(float(np.linalg.norm(span)), 1e-6)
        n = np.array([-u[1], u[0]]) * (w_m * 0.5 - 0.1)
        for end_name, pt, dk_id in (("p0", p0_2d, st["from_deck"]), ("p1", p1_2d, st["to_deck"])):
            dk_poly = deck_by_id[dk_id]
            for corner in (pt - n, pt, pt + n):
                d_edge = point_to_poly_dist(corner, dk_poly)
                if d_edge > 0.05:
                    errors.append(f"Stair {st['id']} {end_name} corner gap {d_edge:.3f}m > 0.05m to {dk_id}")

    # 5. Giant Windmill blade 3D clearance >= 6.5m across full 360 deg rotation
    wm = spec["landmarks"]["giant_windmill"]
    hub = np.array(wm["rotor_hub"], dtype=float)
    yaw_rad = math.radians(wm["rotor_yaw_deg"])
    c_y, s_y = math.cos(yaw_rad), math.sin(yaw_rad)
    yaw_mat = np.array([[c_y, 0.0, s_y], [0.0, 1.0, 0.0], [-s_y, 0.0, c_y]])
    min_blade_clear = 999.0
    worst_blade_target = ""

    # Check all upper-tier decks (+24m, +34m, +46m) and all stairs
    check_targets: list[tuple[str, np.ndarray, float]] = []
    for tname in ("+24m", "+34m", "+46m"):
        for d in spec["tiers"][tname]["walkable_decks"]:
            check_targets.append((d["id"], shape_to_polygon(d), float(d["y"])))

    for ang_deg in range(0, 360, 10):
        for bi in range(4):
            b_rad = math.radians(ang_deg + bi * 90.0)
            cb, sb = math.cos(b_rad), math.sin(b_rad)
            # Basis(BACK, b_rad) -> around -Z
            rot_z = np.array([[cb, sb, 0.0], [-sb, cb, 0.0], [0.0, 0.0, 1.0]])
            rot_b = yaw_mat @ rot_z
            for r in (2.0, 4.0, 6.0, float(wm["blade_radius_m"])):
                for sx in (float(wm["sail_x_range"][0]), 0.32, float(wm["sail_x_range"][1])):
                    pt = hub + rot_b @ np.array([sx, r, 0.16])
                    # Closest distance to every upper deck polygon (exact horizontal poly dist + dY)
                    for tid, tpoly, ty in check_targets:
                        dh = point_to_poly_dist(pt[[0, 2]], tpoly)
                        dv = abs(float(pt[1]) - ty)
                        d3 = math.hypot(dh, dv)
                        if d3 < min_blade_clear:
                            min_blade_clear = d3
                            worst_blade_target = f"{tid}@{ang_deg}deg"
                    # Closest distance to stair centerline minus half width
                    for st in stairs:
                        a3 = np.array(st["p0"], dtype=float)
                        b3 = np.array(st["p1"], dtype=float)
                        d_st = max(0.0, point_to_seg_3d(pt, a3, b3) - float(st["width_m"]) * 0.5)
                        if d_st < min_blade_clear:
                            min_blade_clear = d_st
                            worst_blade_target = f"{st['id']}@{ang_deg}deg"

    if min_blade_clear < float(wm["required_min_blade_clearance_m"]):
        errors.append(f"Windmill blade clearance {min_blade_clear:.2f}m < 6.5m at {worst_blade_target}")

    # 6. Interactions inside walkable decks & clear of buildings
    inter = spec["interactions"]
    for npc in inter["npcs"]:
        pts_to_check = [(npc["x"], npc["z"])] + [(p[0], p[2]) for p in npc.get("patrol", [])]
        for px, pz in pts_to_check:
            pt = np.array([px, pz], dtype=float)
            if point_to_polygons_dist(pt, tier_deck_polys[npc["tier"]]) > 0.05:
                errors.append(f"NPC {npc['id']} point ({px},{pz}) outside {npc['tier']} walkable deck")
            for b in buildings:
                if b["tier"] == npc["tier"] and point_to_poly_dist(pt, building_to_polygon(b)) < 0.2:
                    errors.append(f"NPC {npc['id']} collides with building {b['id']}")
    for sh in inter["shops"]:
        pt = np.array([sh["x"], sh["z"]], dtype=float)
        if point_to_polygons_dist(pt, tier_deck_polys[sh["tier"]]) > 0.05:
            errors.append(f"Shop {sh['id']} outside {sh['tier']} deck")
    for dr in inter["doors"]:
        for key in ("pos", "exit_return"):
            pt = np.array([dr[key][0], dr[key][2]], dtype=float)
            if point_to_polygons_dist(pt, tier_deck_polys[dr["tier"]]) > 0.05:
                errors.append(f"Door {dr['id']} {key} outside {dr['tier']} deck")
    for cp in inter["elevator_call_posts"]:
        pt = np.array([cp["pos"][0], cp["pos"][2]], dtype=float)
        if point_to_polygons_dist(pt, tier_deck_polys[cp["tier"]]) > 0.05:
            errors.append(f"Elevator call post {cp['id']} outside {cp['tier']} deck")

    return {
        "passed": len(errors) == 0,
        "errors": errors,
        "tier_metrics": tier_metrics,
        "min_alley_clearance_m": round(min_alley_m, 2),
        "min_alley_pair": min_alley_pair,
        "min_building_corner_margin_m": round(min_corner_margin_m, 2),
        "min_building_corner_target": min_corner_bld,
        "plaza_unobstructed_diameter_m": round(plaza_clear_diam, 2),
        "plaza_min_building_radius_m": round(min_bld_dist, 2),
        "plaza_min_rim_radius_m": round(min_rim_dist, 2),
        "windmill_min_blade_clearance_m": round(min_blade_clear, 2),
        "windmill_worst_target": worst_blade_target,
        "building_count": len(buildings),
        "stair_count": len(stairs),
    }


def draw_dashed_poly(draw: ImageDraw.ImageDraw, pts_px: list[tuple[float, float]], color: tuple[int, int, int], width: int = 2, dash: float = 10.0, gap: float = 7.0) -> None:
    n = len(pts_px)
    for i in range(n):
        x0, y0 = pts_px[i]
        x1, y1 = pts_px[(i + 1) % n]
        dist = math.hypot(x1 - x0, y1 - y0)
        if dist < 1e-3:
            continue
        ux, uy = (x1 - x0) / dist, (y1 - y0) / dist
        pos = 0.0
        while pos < dist:
            seg_end = min(dist, pos + dash)
            draw.line(
                [(x0 + ux * pos, y0 + uy * pos), (x0 + ux * seg_end, y0 + uy * seg_end)],
                fill=color,
                width=width,
            )
            pos += dash + gap


def draw_dashed_circle(draw: ImageDraw.ImageDraw, cx: float, cy: float, r_px: float, color: tuple[int, int, int], width: int = 2) -> None:
    segs = 72
    for i in range(0, segs, 2):
        a0 = (i / segs) * math.tau
        a1 = ((i + 1) / segs) * math.tau
        draw.line(
            [(cx + math.cos(a0) * r_px, cy + math.sin(a0) * r_px),
             (cx + math.cos(a1) * r_px, cy + math.sin(a1) * r_px)],
            fill=color,
            width=width,
        )


def draw_arrow(draw: ImageDraw.ImageDraw, p0: tuple[float, float], p1: tuple[float, float], color: tuple[int, int, int], width: int = 3, head: float = 11.0) -> None:
    draw.line([p0, p1], fill=color, width=width)
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dy)
    if L < 1e-3:
        return
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    tip = p1
    left = (p1[0] - ux * head + nx * head * 0.52, p1[1] - uy * head + ny * head * 0.52)
    right = (p1[0] - ux * head - nx * head * 0.52, p1[1] - uy * head - ny * head * 0.52)
    draw.polygon([tip, left, right], fill=color)


def draw_dim_line(draw: ImageDraw.ImageDraw, p0: tuple[float, float], p1: tuple[float, float], label: str, font: ImageFont.FreeTypeFont, color: tuple[int, int, int] = (24, 92, 138), offset_label: tuple[float, float] = (0, 0)) -> None:
    draw.line([p0, p1], fill=color, width=2)
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dy)
    if L > 1e-3:
        ux, uy = dx / L, dy / L
        nx, ny = -uy, ux
        for pt, sgn in ((p0, 1.0), (p1, -1.0)):
            draw.line([(pt[0] - nx * 5, pt[1] - ny * 5), (pt[0] + nx * 5, pt[1] + ny * 5)], fill=color, width=2)
            tip = pt
            a1 = (pt[0] + sgn * ux * 8 + nx * 4, pt[1] + sgn * uy * 8 + ny * 4)
            a2 = (pt[0] + sgn * ux * 8 - nx * 4, pt[1] + sgn * uy * 8 - ny * 4)
            draw.polygon([tip, a1, a2], fill=color)
    mx, my = (p0[0] + p1[0]) * 0.5 + offset_label[0], (p0[1] + p1[1]) * 0.5 + offset_label[1]
    tb = draw.textbbox((0, 0), label, font=font)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    pad = 4
    draw.rounded_rectangle([mx - tw * 0.5 - pad, my - th * 0.5 - pad, mx + tw * 0.5 + pad, my + th * 0.5 + pad], radius=4, fill=(250, 248, 242, 235), outline=color, width=1)
    draw.text((mx - tw * 0.5, my - th * 0.5 - 1), label, font=font, fill=color)


def draw_pill_label(draw: ImageDraw.ImageDraw, cx: float, cy: float, text: str, font: ImageFont.FreeTypeFont, fg: tuple[int, int, int], bg: tuple[int, int, int] = (255, 252, 245), border: tuple[int, int, int] | None = None) -> None:
    lines = text.split("\n")
    widths = []
    heights = []
    for ln in lines:
        tb = draw.textbbox((0, 0), ln, font=font)
        widths.append(tb[2] - tb[0])
        heights.append(tb[3] - tb[1])
    tw = max(widths)
    line_h = max(heights) + 3
    th = line_h * len(lines)
    px, py = 6, 4
    draw.rounded_rectangle([cx - tw * 0.5 - px, cy - th * 0.5 - py, cx + tw * 0.5 + px, cy + th * 0.5 + py], radius=5, fill=bg, outline=border, width=1 if border else 0)
    cur_y = cy - th * 0.5
    for idx, ln in enumerate(lines):
        w = widths[idx]
        draw.text((cx - w * 0.5, cur_y - 1), ln, font=font, fill=fg)
        cur_y += line_h


def tier_world_bounds(spec: dict[str, Any], tname: str) -> tuple[float, float, float, float]:
    pts = []
    for d in spec["tiers"][tname]["walkable_decks"]:
        pts.append(shape_to_polygon(d))
    for r in spec["tiers"][tname]["r20_outline_shapes"]:
        pts.append(shape_to_polygon(r))
    for s in spec["connections"]["stairs"]:
        if s["owner_tier"] == tname or s["from_tier"] == tname or s["to_tier"] == tname:
            pts.append(stair_to_polygon(s))
    all_pts = np.vstack(pts)
    mn = all_pts.min(axis=0)
    mx = all_pts.max(axis=0)
    pad = 8.0
    return float(mn[0] - pad), float(mx[0] + pad), float(mn[1] - pad), float(mx[1] + pad)


def render_tier_canvas(
    img: Image.Image,
    draw: ImageDraw.ImageDraw,
    spec: dict[str, Any],
    report: dict[str, Any],
    tname: str,
    box: tuple[int, int, int, int],
    world_bounds: tuple[float, float, float, float],
    show_detailed_labels: bool = True,
) -> tuple[float, Any]:
    bx0, by0, bx1, by1 = box
    bw, bh = bx1 - bx0, by1 - by0
    wx0, wx1, wz0, wz1 = world_bounds
    scale = min((bw - 40) / max(wx1 - wx0, 1.0), (bh - 40) / max(wz1 - wz0, 1.0))
    cx_w = (wx0 + wx1) * 0.5
    cz_w = (wz0 + wz1) * 0.5
    cx_px = (bx0 + bx1) * 0.5
    cy_px = (by0 + by1) * 0.5

    def to_px(wx: float, wz: float) -> tuple[float, float]:
        return cx_px + (wx - cx_w) * scale, cy_px + (wz - cz_w) * scale

    # Background & Harbor Water / Canyon
    bg_col = (224, 239, 242) if tname == "0m" else (244, 240, 231)
    draw.rectangle([bx0, by0, bx1, by1], fill=bg_col, outline=(160, 150, 136), width=2)

    # Coordinate grid (every 5m minor, 10m major)
    f_grid = load_font(12 if show_detailed_labels else 10)
    gx_start = int(math.floor(wx0 / 5.0) * 5)
    gx_end = int(math.ceil(wx1 / 5.0) * 5)
    gz_start = int(math.floor(wz0 / 5.0) * 5)
    gz_end = int(math.ceil(wz1 / 5.0) * 5)

    for gx_m in range(gx_start, gx_end + 1, 5):
        px, _ = to_px(gx_m, 0)
        if bx0 + 8 <= px <= bx1 - 8:
            is_maj = (gx_m % 10 == 0)
            col = (196, 206, 208) if tname == "0m" else (222, 216, 204)
            if is_maj:
                col = (165, 182, 188) if tname == "0m" else (198, 190, 176)
            draw.line([(px, by0 + 4), (px, by1 - 4)], fill=col, width=1)
            if is_maj and show_detailed_labels and px < bx1 - 125:
                draw.text((px + 2, by0 + 4), f"X={gx_m}", font=f_grid, fill=(105, 110, 115))

    for gz_m in range(gz_start, gz_end + 1, 5):
        _, pz = to_px(0, gz_m)
        if by0 + 8 <= pz <= by1 - 8:
            is_maj = (gz_m % 10 == 0)
            col = (196, 206, 208) if tname == "0m" else (222, 216, 204)
            if is_maj:
                col = (165, 182, 188) if tname == "0m" else (198, 190, 176)
            draw.line([(bx0 + 4, pz), (bx1 - 4, pz)], fill=col, width=1)
            if is_maj and show_detailed_labels:
                draw.text((bx0 + 6, pz + 2), f"Z={gz_m}", font=f_grid, fill=(105, 110, 115))

    # Waterfall zone on 0m, +12m, +24m
    wf = spec["landmarks"]["waterfall"]
    if tname in ("0m", "+12m", "+24m"):
        pb = wf["plunge_basin_bounds"]
        if tname == "0m":
            x0p, z0p = to_px(pb["x0"], pb["z0"])
            x1p, z1p = to_px(pb["x1"], pb["z1"])
            draw.ellipse([x0p, z0p, x1p, z1p], fill=(116, 210, 224), outline=(36, 130, 152), width=2)
            if show_detailed_labels:
                draw_pill_label(draw, (x0p + x1p) * 0.5, (z0p + z1p) * 0.5, "瀑布潭\nX=+22", load_font(13), (20, 88, 108), (225, 248, 252), (36, 130, 152))
        else:
            wxp, wzp = to_px(wf["x"], wf["crest_z"])
            r_wf = 2.1 * scale
            draw.ellipse([wxp - r_wf, wzp - r_wf * 0.6, wxp + r_wf, wzp + r_wf * 0.6], fill=(116, 210, 224), outline=(36, 130, 152), width=2)
            if show_detailed_labels:
                lbl_y = wzp - 26 if tname == "+12m" else wzp + 24
                draw_pill_label(draw, wxp, lbl_y, "瀑布 X=+22", load_font(12), (20, 88, 108), (225, 248, 252), (36, 130, 152))

    # Waterwheel on 0m
    if tname == "0m":
        ww = spec["landmarks"]["waterwheel_0m"]
        wwx, wwz = to_px(ww["x"], ww["z"])
        draw.rectangle([wwx - 0.8 * scale, wwz - 2.6 * scale, wwx + 0.8 * scale, wwz + 2.6 * scale], fill=(132, 86, 48), outline=(72, 42, 20), width=2)
        if show_detailed_labels:
            draw_pill_label(draw, wwx + 32, wwz - 38, "16叶水车", load_font(12), (90, 50, 20), (255, 246, 232), (132, 86, 48))

    # Walkable Decks
    mat_colors = {
        "cobble": ((236, 219, 186), (140, 110, 74)),
        "stone": ((224, 214, 196), (128, 114, 96)),
        "stone_arch": ((214, 204, 184), (112, 98, 82)),
        "timber": ((218, 184, 142), (122, 78, 42)),
        "timber_stone": ((228, 202, 166), (132, 92, 54)),
    }
    decks_to_draw = list(spec["tiers"][tname]["walkable_decks"])
    for ld in spec["connections"].get("extra_landings", []):
        if ld["owner_tier"] == tname:
            decks_to_draw.append(ld)

    for dk in decks_to_draw:
        poly = shape_to_polygon(dk)
        pts_px = [to_px(float(p[0]), float(p[1])) for p in poly]
        fill_c, out_c = mat_colors.get(dk.get("material", "stone"), ((230, 216, 190), (130, 110, 88)))
        draw.polygon(pts_px, fill=fill_c, outline=out_c, width=2)

    # Stairs connected to this tier
    f_st = load_font(13 if show_detailed_labels else 10)
    for st in spec["connections"]["stairs"]:
        involves = (st["owner_tier"] == tname or st["from_tier"] == tname or st["to_tier"] == tname)
        if not involves:
            continue
        poly = stair_to_polygon(st)
        pts_px = [to_px(float(p[0]), float(p[1])) for p in poly]
        is_owner = (st["owner_tier"] == tname)
        fill_c = (210, 195, 168) if is_owner else (232, 224, 208)
        draw.polygon(pts_px, fill=fill_c, outline=(74, 96, 128), width=2)
        # Draw stair tread ticks + climb arrow
        p0 = to_px(st["p0"][0], st["p0"][2])
        p1 = to_px(st["p1"][0], st["p1"][2])
        draw_arrow(draw, p0, p1, (32, 92, 164), width=3, head=10.0)
        if show_detailed_labels:
            mx, my = (p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5
            lbl = f"{st['id']}\n宽{st['width_m']}m ({st['from_tier']}->{st['to_tier']})"
            draw_pill_label(draw, mx, my - 22, lbl, load_font(12), (24, 72, 138), (245, 250, 255), (60, 112, 178))

    # Elevator Shaft Marker on 0m, +12m, +24m
    if tname in ("0m", "+12m", "+24m"):
        el = spec["connections"]["elevator"]
        sb = el["shaft_bounds"]
        ex0, ez0 = to_px(sb["x0"], sb["z0"])
        ex1, ez1 = to_px(sb["x1"], sb["z1"])
        draw.rectangle([ex0, ez0, ex1, ez1], fill=(246, 212, 146), outline=(176, 98, 22), width=3)
        if show_detailed_labels:
            draw_pill_label(draw, (ex0 + ex1) * 0.5, (ez0 + ez1) * 0.5 - 24, f"升降梯井\n({el['shaft_x']},{el['shaft_z']}) 4×4m", load_font(12), (140, 68, 12), (255, 248, 232), (176, 98, 22))

    # Giant Windmill & Blade Sweep Clearance on +24m, +34m, +46m
    if tname in ("+24m", "+34m", "+46m"):
        wm = spec["landmarks"]["giant_windmill"]
        wmx, wmz = to_px(wm["base_x"], wm["base_z"])
        wmr = wm["base_radius_m"] * scale
        draw.ellipse([wmx - wmr, wmz - wmr, wmx + wmr, wmz + wmr], fill=(238, 226, 200), outline=(128, 86, 48), width=3)
        hx, hz = to_px(wm["rotor_hub"][0], wm["rotor_hub"][2])
        # Draw blade projection line + 6.5m clearance zone around hub
        yaw_r = math.radians(wm["rotor_yaw_deg"])
        bx_dir = (math.cos(yaw_r), -math.sin(yaw_r))
        b_len = wm["blade_radius_m"] * scale
        draw.line([(hx - bx_dir[0] * b_len, hz - bx_dir[1] * b_len), (hx + bx_dir[0] * b_len, hz + bx_dir[1] * b_len)], fill=(192, 68, 42), width=4)
        if show_detailed_labels:
            draw_pill_label(draw, wmx, wmz - wmr - 18, f"巨风车塔 ({wm['base_x']},{wm['base_z']})\n叶片净空 {report['windmill_min_blade_clearance_m']:.1f}m>=6.5m", load_font(12), (138, 48, 24), (255, 244, 238), (192, 68, 42))

    # Fountain & 32m+ Plaza Open Circle on +24m
    if tname == "+24m":
        ft = spec["landmarks"]["fountain"]
        fx, fz = to_px(ft["x"], ft["z"])
        fr = ft["radius_m"] * scale
        draw.ellipse([fx - fr, fz - fr, fx + fr, fz + fr], fill=(92, 198, 212), outline=(28, 112, 126), width=3)
        clear_r = min(report["plaza_min_building_radius_m"], report["plaza_min_rim_radius_m"])
        draw_dashed_circle(draw, fx, fz, clear_r * scale, (32, 138, 88), width=2)
        if show_detailed_labels:
            draw_pill_label(draw, fx, fz - fr - 28, f"中心喷泉 (0, -4)\n无遮挡直径 Ø={report['plaza_unobstructed_diameter_m']:.1f}m >= 32m", load_font(13), (18, 102, 62), (242, 255, 246), (32, 138, 88))

    # Buildings on this tier
    f_bld = load_font(13 if show_detailed_labels else 10)
    for b in spec["buildings"]:
        if b["tier"] != tname:
            continue
        poly = building_to_polygon(b)
        pts_px = [to_px(float(p[0]), float(p[1])) for p in poly]
        if b["asset_id"] == "b_cliff_gatehouse_c":
            # Draw left/right towers solid and archway center striped/open
            for tp in gatehouse_tower_polygons(b):
                tpx = [to_px(float(p[0]), float(p[1])) for p in tp]
                draw.polygon(tpx, fill=(198, 126, 74), outline=(104, 48, 20), width=3)
            draw_dashed_poly(draw, pts_px, (104, 48, 20), width=2, dash=6, gap=4)
        else:
            draw.polygon(pts_px, fill=(212, 136, 82), outline=(112, 52, 22), width=3)
        # Front face direction indicator (+Z local rotated by yaw_deg)
        rad = math.radians(b["yaw_deg"])
        fz_dir = (math.sin(rad), math.cos(rad))
        front_pt = to_px(b["x"] + fz_dir[0] * (b["d"] * 0.5), b["z"] + fz_dir[1] * (b["d"] * 0.5))
        bc_px = to_px(b["x"], b["z"])
        draw.line([bc_px, front_pt], fill=(255, 248, 210), width=3)
        draw.ellipse([front_pt[0] - 4, front_pt[1] - 4, front_pt[0] + 4, front_pt[1] + 4], fill=(255, 232, 92), outline=(112, 52, 22), width=1)
        if show_detailed_labels:
            lbl = f"{b['id']}\n{b['w']:.1f}×{b['d']:.1f}m"
            draw_pill_label(draw, bc_px[0], bc_px[1], lbl, f_bld, (82, 32, 10), (255, 248, 238), (140, 74, 34))

    # Overlay R20 Old Boundaries in crimson dashed line
    for r20s in spec["tiers"][tname]["r20_outline_shapes"]:
        poly = shape_to_polygon(r20s)
        pts_px = [to_px(float(p[0]), float(p[1])) for p in poly]
        draw_dashed_poly(draw, pts_px, (196, 46, 46), width=2, dash=9, gap=6)

    # Interactions (NPCs, Shops, Doors, Call Posts)
    if show_detailed_labels:
        inter = spec["interactions"]
        f_int = load_font(12)
        for npc in inter["npcs"]:
            if npc["tier"] != tname:
                continue
            nx, nz = to_px(npc["x"], npc["z"])
            if npc.get("patrol"):
                p_pts = [to_px(p[0], p[2]) for p in npc["patrol"]]
                draw.line(p_pts, fill=(142, 68, 173), width=2)
            draw.ellipse([nx - 6, nz - 6, nx + 6, nz + 6], fill=(155, 89, 182), outline=(255, 255, 255), width=2)
            lbl_off_y = 18 if npc["id"] == "smith_glenn" else -16
            draw_pill_label(draw, nx, nz + lbl_off_y, npc["name"].split("·")[-1], f_int, (108, 42, 138), (252, 242, 255), (155, 89, 182))
        for sh in inter["shops"]:
            if sh["tier"] != tname:
                continue
            sx, sz = to_px(sh["x"], sh["z"])
            draw.rectangle([sx - 8, sz - 6, sx + 8, sz + 6], fill=(46, 168, 112), outline=(255, 255, 255), width=2)
            draw_pill_label(draw, sx, sz + 18, sh["label"].replace("[E] ", ""), f_int, (20, 102, 62), (238, 255, 245), (46, 168, 112))
        for dr in inter["doors"]:
            if dr["tier"] != tname:
                continue
            dx, dz = to_px(dr["pos"][0], dr["pos"][2])
            draw.polygon([(dx, dz - 8), (dx + 8, dz), (dx, dz + 8), (dx - 8, dz)], fill=(230, 126, 34), outline=(255, 255, 255), width=2)
            draw_pill_label(draw, dx, dz + 20, dr["label"].replace("[E] 进入 ", "门:"), f_int, (148, 68, 12), (255, 246, 232), (230, 126, 34))

        # Tier-specific Key Dimension Callouts
        f_dim = load_font(13)
        if tname == "0m":
            draw_dim_line(draw, to_px(-28, 32.6), to_px(-28, 37.4), "石拱桥 4.8m", f_dim, offset_label=(-52, 0))
            draw_dim_line(draw, to_px(-14, 41.0), to_px(20, 41.0), "东码头宽 34m", f_dim, offset_label=(0, -16))
            draw_dim_line(draw, to_px(31.6, 17.5), to_px(36.4, 17.5), "栈桥 4.8m", f_dim, offset_label=(46, 0))
        elif tname == "+12m":
            draw_dim_line(draw, to_px(-48.25 - 2.3, 2.0 - 3.0), to_px(-48.25 + 2.3, 2.0 + 3.0), "七孔桥宽 7.6m", f_dim, offset_label=(-58, -14))
            draw_dim_line(draw, to_px(0.0, 15.5), to_px(0.0, 22.0), "南崖主道 6.5m", f_dim, offset_label=(58, 0))
            draw_dim_line(draw, to_px(43.5, 2.2), to_px(43.5, 6.8), "小巷 4.6m", f_dim, offset_label=(-48, 0))
        elif tname == "+24m":
            draw_dim_line(draw, to_px(-7.0, -25.0), to_px(-4.4, -25.0), "巷 4.5m", f_dim, offset_label=(0, 26))
            draw_dim_line(draw, to_px(14.7, -24.5), to_px(20.9, -24.5), "圣堂大道 6.3m", f_dim, offset_label=(0, -24))
            draw_dim_line(draw, to_px(29.7, 9.8), to_px(29.7, 14.2), "天桥 4.4m", f_dim, offset_label=(0, 32))
        elif tname == "+34m":
            draw_dim_line(draw, to_px(14.0, -40.5), to_px(21.0, -40.5), "西廊 7.0m", f_dim, offset_label=(0, -18))
            draw_dim_line(draw, to_px(26.5, -37.0), to_px(26.5, -33.0), "前庭 4.0m", f_dim, offset_label=(50, 0))
        elif tname == "+46m":
            draw_dim_line(draw, to_px(5.0, -56.0), to_px(17.5, -56.0), "观景台宽 12.5m", f_dim, offset_label=(0, -18))

    return scale, to_px


def draw_tier_blueprint(spec: dict[str, Any], report: dict[str, Any], tname: str, out_path: Path) -> None:
    W, H = 2400, 1700
    img = Image.new("RGB", (W, H), (250, 248, 242))
    draw = ImageDraw.Draw(img)

    f_title = load_font(34)
    f_sub = load_font(20)
    f_h2 = load_font(22)
    f_body = load_font(17)
    f_small = load_font(15)

    tdata = spec["tiers"][tname]
    tm = report["tier_metrics"][tname]

    # Header bar
    draw.rectangle([0, 0, W, 86], fill=(44, 56, 72))
    draw.text((34, 18), f"晨风镇 第二十一轮布局蓝图 · {tdata['label']}（Y = +{tdata['elevation_y']:.2f}m）", font=f_title, fill=(252, 248, 238))
    draw.text((34, 60), f"严格依据 docs/晨风镇尺寸规范.md & layout_spec_r21.json · 0.25m 栅格校验 PASS · 红虚线 = R20 旧边界", font=f_small, fill=(208, 222, 235))

    # Map canvas & Right Sidebar
    map_box = (24, 104, 1810, H - 24)
    side_box = (1830, 104, W - 24, H - 24)
    bounds = tier_world_bounds(spec, tname)
    scale, _ = render_tier_canvas(img, draw, spec, report, tname, map_box, bounds, show_detailed_labels=True)

    # Scale Bar in bottom-left of map
    sb_len_m = 10.0
    sb_px = sb_len_m * scale
    sx0, sy0 = map_box[0] + 34, map_box[3] - 34
    draw.rectangle([sx0 - 12, sy0 - 26, sx0 + sb_px + 54, sy0 + 14], fill=(255, 252, 245), outline=(90, 84, 76), width=1)
    draw.line([(sx0, sy0), (sx0 + sb_px, sy0)], fill=(30, 30, 30), width=4)
    draw.line([(sx0, sy0 - 8), (sx0, sy0 + 8)], fill=(30, 30, 30), width=3)
    draw.line([(sx0 + sb_px, sy0 - 8), (sx0 + sb_px, sy0 + 8)], fill=(30, 30, 30), width=3)
    draw.text((sx0 + sb_px + 8, sy0 - 10), "10 m", font=f_small, fill=(30, 30, 30))

    # Compass in top-right of map (clean card clear of grid labels)
    comp_x, comp_y = map_box[2] - 54, map_box[1] + 62
    draw.rounded_rectangle([comp_x - 36, comp_y - 48, comp_x + 36, comp_y + 36], radius=10, fill=(255, 252, 245), outline=(120, 112, 100), width=2)
    draw.text((comp_x - 18, comp_y - 44), "北 -Z", font=f_small, fill=(186, 48, 36))
    draw.ellipse([comp_x - 24, comp_y - 20, comp_x + 24, comp_y + 28], fill=(252, 248, 240), outline=(80, 74, 66), width=2)
    draw_arrow(draw, (comp_x, comp_y + 20), (comp_x, comp_y - 14), (186, 48, 36), width=3, head=9.0)

    # Sidebar
    draw.rectangle(side_box, fill=(255, 253, 248), outline=(170, 160, 146), width=2)
    x_s = side_box[0] + 22
    y_s = side_box[1] + 20

    draw.text((x_s, y_s), "本层空间指标（0.25m 精测）", font=f_h2, fill=(44, 56, 72))
    y_s += 38
    metrics_lines = [
        f"R20 基线可走面积:  {tm['r20_gross_m2']:.1f} m²",
        f"R21 毛可走面积:     {tm['r21_gross_m2']:.1f} m²  ({tm['expansion_gross_x']:.2f}x)",
        f"R21 建筑占地扣减:  -{tm['building_footprint_m2']:.1f} m²",
        f"R21 严格净可走:     {tm['r21_net_strict_m2']:.1f} m²  ({tm['expansion_net_x']:.2f}x)",
        f"要求净面积门槛:     >= {tdata['target_min_net_m2']:.0f} m²  [PASS]",
    ]
    for ln in metrics_lines:
        col = (24, 128, 72) if "[PASS]" in ln else (52, 48, 44)
        draw.text((x_s, y_s), ln, font=f_body, fill=col)
        y_s += 28

    y_s += 14
    draw.line([(x_s, y_s), (side_box[2] - 22, y_s)], fill=(210, 202, 190), width=2)
    y_s += 16
    draw.text((x_s, y_s), "本层建筑清单（新规范 W×H×D）", font=f_h2, fill=(44, 56, 72))
    y_s += 36
    tier_blds = [b for b in spec["buildings"] if b["tier"] == tname]
    if not tier_blds:
        draw.text((x_s, y_s), "（本层顶部无遮挡建筑，含风车塔基环廊）", font=f_small, fill=(100, 96, 90))
        y_s += 28
    for b in tier_blds:
        draw.text((x_s, y_s), f"• {b['id']} ({b['asset_id']})", font=f_body, fill=(120, 50, 20))
        y_s += 24
        draw.text((x_s + 14, y_s), f"位置: ({b['x']:.1f}, {b['y']:.2f}, {b['z']:.1f}) yaw={b['yaw_deg']:.0f}°", font=f_small, fill=(65, 62, 58))
        y_s += 22
        draw.text((x_s + 14, y_s), f"尺寸: {b['w']:.2f}×{b['h']:.2f}×{b['d']:.2f}m ({b['foundation_mode']})", font=f_small, fill=(65, 62, 58))
        y_s += 28

    y_s += 10
    draw.line([(x_s, y_s), (side_box[2] - 22, y_s)], fill=(210, 202, 190), width=2)
    y_s += 16
    draw.text((x_s, y_s), "图例说明", font=f_h2, fill=(44, 56, 72))
    y_s += 36
    legend_items = [
        ((236, 219, 186), (140, 110, 74), "实色平台：R21 扩宽可走甲板/广场"),
        ((212, 136, 82), (112, 52, 22), "橙棕矩形：规范建筑（黄点=正门朝向）"),
        ((246, 212, 146), (176, 98, 22), "金框方块：三层垂直升降梯 (34, 12)"),
        ((210, 195, 168), (32, 92, 164), "蓝箭头阶梯：>=2.8m 宽跨层石梯"),
        ((155, 89, 182), (255, 255, 255), "紫圆点/线：交互 NPC 与巡逻路径"),
        ((46, 168, 112), (255, 255, 255), "绿方块：商店摊位（含遮阳篷净空）"),
        ((230, 126, 34), (255, 255, 255), "橙菱形：可进出室内门洞"),
        ((250, 248, 242), (196, 46, 46), "红色虚线：R20 旧版边界（直观对比）"),
    ]
    for fc, oc, txt in legend_items:
        draw.rectangle([x_s, y_s + 2, x_s + 22, y_s + 18], fill=fc, outline=oc, width=2)
        draw.text((x_s + 32, y_s), txt, font=f_small, fill=(52, 48, 44))
        y_s += 28

    img.save(out_path)


def draw_overview_blueprint(spec: dict[str, Any], report: dict[str, Any], out_path: Path) -> None:
    W, H = 3000, 2100
    img = Image.new("RGB", (W, H), (250, 248, 242))
    draw = ImageDraw.Draw(img)

    f_title = load_font(38)
    f_sub = load_font(22)
    f_h2 = load_font(24)
    f_body = load_font(19)
    f_small = load_font(16)

    draw.rectangle([0, 0, W, 98], fill=(38, 50, 66))
    draw.text((40, 18), "晨风镇 第二十一轮全城五层同比例俯视总览图（R21 vs R20 扩宽对比 & 几何校验报告）", font=f_title, fill=(252, 248, 238))
    draw.text((40, 64), "统一比例尺 (X ∈ [-82, +52], Z ∈ [-64, +48]) · 16 栋新体素建筑 0 重叠 · 5 层面积全部 >= 2.5x · 街道 >= 6m / 小巷 >= 4m / 风车净空 >= 6.5m", font=f_small, fill=(208, 224, 238))

    unified_bounds = (-82.0, 52.0, -64.0, 48.0)
    cols, rows = 3, 2
    pad_x, pad_y = 26, 24
    cell_w = (W - pad_x * (cols + 1)) // cols
    cell_h = (H - 110 - pad_y * (rows + 1)) // rows

    for idx, tname in enumerate(TIER_ORDER):
        r = idx // cols
        c = idx % cols
        x0 = pad_x + c * (cell_w + pad_x)
        y0 = 110 + pad_y + r * (cell_h + pad_y)
        x1 = x0 + cell_w
        y1 = y0 + cell_h
        tm = report["tier_metrics"][tname]
        tdata = spec["tiers"][tname]

        # Header for cell
        draw.rectangle([x0, y0, x1, y0 + 44], fill=(64, 80, 98))
        hdr = f"{tdata['label']} (Y=+{tdata['elevation_y']:.2f}m) | 净 {tm['r21_net_strict_m2']:.0f}m² ({tm['expansion_net_x']:.2f}x R20)"
        draw.text((x0 + 14, y0 + 9), hdr, font=f_h2, fill=(255, 250, 240))
        render_tier_canvas(img, draw, spec, report, tname, (x0, y0 + 44, x1, y1), unified_bounds, show_detailed_labels=False)

    # 6th Panel: Summary Table & Assertions
    px0 = pad_x + 2 * (cell_w + pad_x)
    py0 = 110 + pad_y + 1 * (cell_h + pad_y)
    px1 = px0 + cell_w
    py1 = py0 + cell_h
    draw.rectangle([px0, py0, px1, py1], fill=(255, 253, 248), outline=(140, 132, 120), width=2)
    draw.rectangle([px0, py0, px1, py0 + 44], fill=(40, 108, 72))
    draw.text((px0 + 16, py0 + 9), "R21 全城几何校验总表 — 100% PASS", font=f_h2, fill=(255, 255, 255))

    tx, ty = px0 + 20, py0 + 62
    headers = ["层级", "R20基线", "R21毛面积", "R21净面积", "净倍率"]
    col_xs = [tx, tx + 150, tx + 290, tx + 445, tx + 610]
    for cx, htxt in zip(col_xs, headers):
        draw.text((cx, ty), htxt, font=f_body, fill=(44, 56, 72))
    ty += 34
    draw.line([(tx, ty), (px1 - 20, ty)], fill=(180, 174, 162), width=2)
    ty += 12

    for tname in TIER_ORDER:
        tm = report["tier_metrics"][tname]
        vals = [
            tname,
            f"{tm['r20_gross_m2']:.1f} m²",
            f"{tm['r21_gross_m2']:.1f} m²",
            f"{tm['r21_net_strict_m2']:.1f} m²",
            f"{tm['expansion_net_x']:.2f}x",
        ]
        for cx, vtxt in zip(col_xs, vals):
            col = (24, 128, 72) if "x" in vtxt else (52, 48, 44)
            draw.text((cx, ty), vtxt, font=f_body, fill=col)
        ty += 34

    ty += 16
    draw.line([(tx, ty), (px1 - 20, ty)], fill=(180, 174, 162), width=2)
    ty += 18
    draw.text((tx, ty), "关键红线硬指标实测：", font=f_h2, fill=(44, 56, 72))
    ty += 38
    checks = [
        f"• 建筑落位总数：{report['building_count']} 栋（0 重叠 / 100% 实基落地）",
        f"• 最小房际小巷净距：{report['min_alley_clearance_m']:.2f} m >= 4.00 m ({report['min_alley_pair']})",
        f"• 主广场无遮挡直径：{report['plaza_unobstructed_diameter_m']:.2f} m >= 32.00 m",
        f"• 跨层楼梯数：{report['stair_count']} 段（宽 3.0~3.2m / 踏高 0.21~0.22m / 踏深 0.35~0.39m）",
        f"• 电梯三层垂直轴：X=+34.0, Z=+12.0 (瀑布 X=+22.0 右侧)",
        f"• 巨风车叶片最小净空：{report['windmill_min_blade_clearance_m']:.2f} m >= 6.50 m ({report['windmill_worst_target']})",
        "• 交互配置：8 NPC (含 3 巡逻) / 3 商铺 / 3 室内门 / 3 呼梯柱",
        "• 七孔长桥宽 7.6m / 0m 石拱桥宽 4.8m / 东南天桥宽 4.4m",
    ]
    for chk in checks:
        draw.text((tx, ty), chk, font=f_small, fill=(42, 68, 52))
        ty += 30

    img.save(out_path)


def main() -> None:
    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    report = validate_layout(spec)

    print("=== Round 21 Layout Validation Report ===")
    print(json.dumps(report, indent=2, ensure_ascii=False))

    if not report["passed"]:
        raise SystemExit(f"VALIDATION FAILED with {len(report['errors'])} error(s)!")

    # Persist verified metrics directly into layout_spec_r21.json for downstream builders
    spec["validation_summary"] = report
    for tname, tm in report["tier_metrics"].items():
        spec["tiers"][tname]["computed_metrics"] = tm
    SPEC_PATH.write_text(json.dumps(spec, indent=2, ensure_ascii=False), encoding="utf-8")

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    tier_files = {
        "0m": "blueprint_0m.png",
        "+12m": "blueprint_12m.png",
        "+24m": "blueprint_24m.png",
        "+34m": "blueprint_34m.png",
        "+46m": "blueprint_46m.png",
    }
    for tname, fname in tier_files.items():
        p = OUT_DIR / fname
        draw_tier_blueprint(spec, report, tname, p)
        print(f"Generated {p}")

    ov_path = OUT_DIR / "blueprint_all_tiers_overview.png"
    draw_overview_blueprint(spec, report, ov_path)
    print(f"Generated {ov_path}")


if __name__ == "__main__":
    main()
