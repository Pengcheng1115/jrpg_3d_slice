#!/usr/bin/env python3
"""Surgical 0.04m Local Repair for the 4 Flagged Round 22 Route B Props (NO Colab needed).

Repairs:
  1. `r22_plaza_barrel_crate_a`: Handcrafted ultra-detailed 0.04m voxel composition
     (2 curved-stave oak barrels w/ dual hoops + 2 hollow open-slatted wooden crates
     heaped with layered red apples & golden oranges + 2 plump tied burlap flour sacks,
     with clean 1-2 voxel separation between every item).
  2. `r22_plaza_park_bench`: Uses 3D exterior flood-fill (eliminates fake 2D under-seat
     slab) and strips dark underside bridge clutter between front/back legs.
  3. `r22_tav_banquet_table`: Uses 3D exterior flood-fill (eliminates fake 2D floor pancake
     at y=0.08..0.12m) and clears stray dark bridge blobs between table trestle and benches.
  4. `r22_plaza_stone_flowerbed`: Remaps harsh neon cyan/teal blossom clusters (y >= 0.44m)
     to warm fairytale crimson/coral, sunflower gold, soft rose pink & meadow green.

Also renders `deliverables/round22/route_b_visual_audit/repaired_4props_audit.png`
and updates `r22_props_vox_summary.json`, `plaza_props_audit_grid.png`, and `tavern_props_audit_grid.png`.
"""

from __future__ import annotations

import json
import math
import shutil
import subprocess
import sys
import time
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parent.parent.parent
TOOLS_R11 = PROJECT_ROOT / "tools" / "voxel_r11"
TOOLS_R21 = PROJECT_ROOT / "tools" / "round21"
TOOLS_R22 = PROJECT_ROOT / "tools" / "round22"

for _p in (TOOLS_R11, TOOLS_R21, TOOLS_R22):
    if str(_p) not in sys.path:
        sys.path.insert(0, str(_p))

import revoxelize_buildings_r21 as r21  # noqa: E402
import voxelize_r22_props as vp  # noqa: E402

VOXEL_SIZE_M = 0.04
PALETTE_JSON = TOOLS_R11 / "palette_v5.json"
BEFORE_RENDER_DIR = vp.SCRATCH_WORK_DIR / "renders_before_r22_fix"
REPAIRED_RENDER_DIR = vp.SCRATCH_WORK_DIR / "renders_repaired"
REPAIRED_AUDIT_PNG = vp.OUT_AUDIT_DIR / "repaired_4props_audit.png"


def _flood_3d_exterior(occ_surf: np.ndarray) -> np.ndarray:
    """Fill only truly 3D-enclosed interior cavities, keeping open under-seat/under-table voids open."""
    gw, gh, gd = occ_surf.shape
    air = np.zeros((gw + 2, gh + 2, gd + 2), dtype=bool)
    free = np.ones((gw + 2, gh + 2, gd + 2), dtype=bool)
    free[1:-1, 1:-1, 1:-1] = ~occ_surf
    q = deque([(0, 0, 0)])
    air[0, 0, 0] = True
    while q:
        x, y, z = q.popleft()
        for dx, dy, dz in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
            nx, ny, nz = x + dx, y + dy, z + dz
            if 0 <= nx < gw + 2 and 0 <= ny < gh + 2 and 0 <= nz < gd + 2:
                if free[nx, ny, nz] and not air[nx, ny, nz]:
                    air[nx, ny, nz] = True
                    q.append((nx, ny, nz))
    return ~air[1:-1, 1:-1, 1:-1]


def _build_handcrafted_barrel_crate_a(palette: Any) -> tuple[np.ndarray, dict[str, Any]]:
    """Build ultra-detailed 0.04m voxel cluster: 2 barrels + 2 hollow slatted crates w/ fruit + 2 flour sacks."""
    gw, gh, gd = 42, 24, 42  # 1.68m x 0.96m x 1.68m
    vox = np.full((gw, gh, gd), -1, dtype=np.int16)

    # Palette IDs
    INK = palette.id_of("roast_ink")
    UMBER = palette.id_of("umber_shadow")
    ESPRESSO = palette.id_of("deep_espresso")
    CHARCOAL = palette.id_of("slate_charcoal")
    OAK_L = palette.id_of("oak_light")
    OAK_M = palette.id_of("oak_mid")
    WALNUT = palette.id_of("walnut_timber")
    BRASS = palette.id_of("brass_gold")
    CRIMSON = palette.id_of("crimson_ribbon")
    TERRA_B = palette.id_of("terracotta_bright")
    TERRA_D = palette.id_of("terracotta_dark")
    AMBER = palette.id_of("bakery_amber")
    GOLD_Y = palette.id_of("sunflower_yellow")
    LEAF_M = palette.id_of("meadow_mid")
    LEAF_F = palette.id_of("leaf_forest")
    CREAM_L = palette.id_of("plaster_cream")
    CREAM_W = palette.id_of("plaster_warm")
    PAVER_L = palette.id_of("paver_light")
    PAVER_M = palette.id_of("paver_mid")
    STEEL_D = palette.id_of("steel_dark")

    def add_barrel(cx: float, cz: float, h_vox: int, r_mid: float, r_end: float) -> None:
        for iy in range(h_vox):
            t = (iy / max(1, h_vox - 1)) * 2.0 - 1.0  # [-1, +1]
            r_y = r_end + (r_mid - r_end) * (1.0 - t * t)
            is_hoop_main = iy in (2, 3, h_vox - 4, h_vox - 3)
            is_hoop_mid = iy in (h_vox // 2 - 1, h_vox // 2)
            for ix in range(gw):
                for iz in range(gd):
                    dx = (ix + 0.5) - cx
                    dz = (iz + 0.5) - cz
                    dist = math.hypot(dx, dz)
                    if dist > r_y:
                        continue
                    # Recessed top lid cavity (1 voxel deep at top)
                    if iy == h_vox - 1 and dist < r_y - 1.1:
                        continue
                    ang = math.atan2(dz, dx)
                    stave_idx = int(math.floor((ang + math.pi) / (math.pi / 6.0)))  # 12 staves
                    stave_seam = abs(((ang + math.pi) % (math.pi / 6.0)) - (math.pi / 12.0)) > (math.pi / 12.0 - 0.08)

                    if iy >= h_vox - 2 and dist < r_y - 1.1:
                        # Recessed wooden barrel lid
                        col = OAK_M if stave_idx % 2 == 0 else OAK_L
                        if stave_seam:
                            col = WALNUT
                        if abs(dx) < 0.8 and abs(dz) < 0.8 and iy == h_vox - 2:
                            col = ESPRESSO  # wooden bung plug
                    elif (is_hoop_main or is_hoop_mid) and dist >= r_y - 1.25:
                        # Dual iron/brass hoops protruding visually cleanly along outer rim
                        col = BRASS if (is_hoop_main and (stave_idx % 3 == 0)) else (STEEL_D if is_hoop_main else CHARCOAL)
                    else:
                        if stave_seam:
                            col = WALNUT
                        elif stave_idx % 2 == 0:
                            col = OAK_M
                        else:
                            col = OAK_L
                        if iy == 0:
                            col = WALNUT
                    vox[ix, iy, iz] = col

    def add_slatted_fruit_crate(
        x0: int,
        x1: int,
        z0: int,
        z1: int,
        h_vox: int,
        fruit_mode: str,
        seed_offset: int,
    ) -> None:
        # 1. Solid plank base floor (iy=0..1)
        for ix in range(x0, x1 + 1):
            for iz in range(z0, z1 + 1):
                vox[ix, 0, iz] = WALNUT
                vox[ix, 1, iz] = ESPRESSO if (ix == x0 or ix == x1 or iz == z0 or iz == z1) else UMBER

        # 2. 4 sturdy corner posts (2x2 footprint each)
        corners = [
            (x0, x0 + 1, z0, z0 + 1),
            (x1 - 1, x1, z0, z0 + 1),
            (x0, x0 + 1, z1 - 1, z1),
            (x1 - 1, x1, z1 - 1, z1),
        ]
        for cx0, cx1, cz0, cz1 in corners:
            for ix in range(cx0, cx1 + 1):
                for iz in range(cz0, cz1 + 1):
                    for iy in range(1, h_vox):
                        vox[ix, iy, iz] = WALNUT if iy < h_vox - 1 else OAK_M

        # 3. 3 Horizontal slat bands on all 4 side walls with REAL 1-voxel air gaps between them!
        #    Band 1: iy=1..3, Gap: iy=4, Band 2: iy=5..7, Gap: iy=8, Band 3: iy=9..11 (h_vox=12)
        slat_ys = [1, 2, 3, 5, 6, 7, h_vox - 3, h_vox - 2, h_vox - 1]
        for iy in slat_ys:
            if iy < 1 or iy >= h_vox:
                continue
            band_col = OAK_L if iy >= h_vox - 2 else (OAK_M if iy in (2, 6, h_vox - 3) else OAK_L)
            # Front & back slats (z=z0 and z=z1)
            for ix in range(x0 + 1, x1):
                for iz in (z0, z1):
                    vox[ix, iy, iz] = band_col if (ix % 4 != 0) else OAK_M
            # Left & right slats (x=x0 and x=x1)
            for iz in range(z0 + 1, z1):
                for ix in (x0, x1):
                    vox[ix, iy, iz] = band_col if (iz % 4 != 0) else OAK_M

        # 4. Recessed dark inner liner ONLY inside [x0+1..x1-1, z0+1..z1-1] below iy=5 so hollow slats stay see-through
        for ix in range(x0 + 2, x1 - 1):
            for iz in range(z0 + 2, z1 - 1):
                for iy in range(2, h_vox - 4):
                    vox[ix, iy, iz] = UMBER

        # 5. Mounded individual spherical fruits heaped cleanly inside & rising above rim!
        rng = np.random.default_rng(2200 + seed_offset)
        inner_x0, inner_x1 = x0 + 2.0, x1 - 1.0
        inner_z0, inner_z1 = z0 + 2.0, z1 - 1.0
        mid_x = 0.5 * (inner_x0 + inner_x1)
        mid_z = 0.5 * (inner_z0 + inner_z1)

        fruit_centers: list[tuple[float, float, float, float, str]] = []
        for layer_y, shrink in ((h_vox - 4.0, 0.2), (h_vox - 1.8, 0.9), (h_vox + 0.2, 2.2)):
            xs = np.arange(inner_x0 + shrink, inner_x1 - shrink + 0.1, 2.6)
            zs = np.arange(inner_z0 + shrink, inner_z1 - shrink + 0.1, 2.6)
            for fx in xs:
                for fz in zs:
                    jx = float(fx + rng.uniform(-0.35, 0.35))
                    jz = float(fz + rng.uniform(-0.35, 0.35))
                    jy = float(layer_y + rng.uniform(-0.25, 0.45))
                    rad = float(rng.uniform(1.65, 2.05))
                    if fruit_mode == "apples":
                        fkind = "red_apple" if rng.random() > 0.22 else "gold_apple"
                    else:
                        fkind = "orange" if rng.random() > 0.28 else ("red_apple" if rng.random() > 0.4 else "gold_orange")
                    fruit_centers.append((jx, jy, jz, rad, fkind))

        for fx, fy, fz, rad, fkind in fruit_centers:
            ix_lo = max(x0 + 1, int(math.floor(fx - rad)))
            ix_hi = min(x1 - 1, int(math.ceil(fx + rad)))
            iy_lo = max(2, int(math.floor(fy - rad)))
            iy_hi = min(gh - 1, int(math.ceil(fy + rad)))
            iz_lo = max(z0 + 1, int(math.floor(fz - rad)))
            iz_hi = min(z1 - 1, int(math.ceil(fz + rad)))
            for ix in range(ix_lo, ix_hi + 1):
                for iy in range(iy_lo, iy_hi + 1):
                    for iz in range(iz_lo, iz_hi + 1):
                        d = math.sqrt((ix + 0.5 - fx) ** 2 + (iy + 0.5 - fy) ** 2 + (iz + 0.5 - fz) ** 2)
                        if d <= rad:
                            if fkind == "red_apple":
                                col = CRIMSON if (iy + 0.5 >= fy - 0.3) else TERRA_D
                                if (ix + 0.5 - fx) < -0.5 and (iy + 0.5 - fy) > 0.4:
                                    col = TERRA_B
                            elif fkind == "gold_apple":
                                col = GOLD_Y if (iy + 0.5 >= fy - 0.2) else AMBER
                            elif fkind == "orange":
                                col = TERRA_B if (iy + 0.5 >= fy) else AMBER
                            else:
                                col = GOLD_Y
                            vox[ix, iy, iz] = col
            # Crisp 1-voxel stem/leaf crown on top layer fruits
            if fy >= h_vox - 1.5:
                sx, sy, sz = int(round(fx)), min(gh - 1, int(math.ceil(fy + rad * 0.65))), int(round(fz))
                if x0 < sx < x1 and z0 < sz < z1:
                    vox[sx, sy, sz] = LEAF_M if (seed_offset + sx) % 2 == 0 else LEAF_F

        # Suppress unused warning
        _ = (mid_x, mid_z)

    def add_flour_sack(cx: float, cz: float, h_vox: int, rx: float, rz: float) -> None:
        rope_y = h_vox - 3
        for iy in range(h_vox):
            if iy <= rope_y:
                # Bulbous lower belly tapering to tied waist at rope_y
                t = iy / float(max(1, rope_y))
                profile = 0.78 + 0.28 * math.sin(t * math.pi * 0.78) - 0.55 * (t ** 2.6)
            else:
                # Flared pinched burlap collar above tie
                t2 = (iy - rope_y) / float(max(1, h_vox - 1 - rope_y))
                profile = 0.44 + 0.24 * t2
            rx_y = rx * profile
            rz_y = rz * profile
            for ix in range(gw):
                for iz in range(gd):
                    dx = (ix + 0.5) - cx
                    dz = (iz + 0.5) - cz
                    ang = math.atan2(dz, dx)
                    # Subtle organic fold ripple on burlap sack
                    ripple = 1.0 + (0.09 if iy > rope_y else 0.04) * math.cos(ang * 5.0 + iy * 0.35)
                    nd = math.sqrt((dx / max(0.5, rx_y * ripple)) ** 2 + (dz / max(0.5, rz_y * ripple)) ** 2)
                    if nd <= 1.0:
                        if iy in (rope_y, rope_y - 1) and nd >= 0.68:
                            col = WALNUT if iy == rope_y else OAK_M  # tied twine rope around neck
                        elif iy == 0:
                            col = PAVER_M
                        elif iy > rope_y:
                            col = CREAM_W if nd > 0.55 else PAVER_M  # darker inner fold at top opening
                        else:
                            # Soft warm shading on burlap belly
                            col = CREAM_L if (iy >= 3 and dz > 0 and dx < 1.5) else (CREAM_W if iy >= 2 else PAVER_L)
                            if nd > 0.85 and iy <= 2:
                                col = PAVER_M
                        vox[ix, iy, iz] = col

    # --- Place 6 cleanly separated items inside 42 x 24 x 42 (1.68m x 0.96m x 1.68m) ---
    # 1 & 2: Two curved-stave oak barrels at back (z in 1..15) with 3-voxel gap between them
    add_barrel(cx=11.0, cz=8.0, h_vox=23, r_mid=6.9, r_end=5.7)
    add_barrel(cx=29.0, cz=8.0, h_vox=22, r_mid=6.6, r_end=5.5)

    # 3 & 4: Two hollow slatted wooden crates (z in 18..30) with >=2-voxel gap from barrels & each other
    add_slatted_fruit_crate(x0=2, x1=17, z0=18, z1=30, h_vox=12, fruit_mode="apples", seed_offset=1)
    add_slatted_fruit_crate(x0=20, x1=34, z0=17, z1=29, h_vox=11, fruit_mode="citrus", seed_offset=2)

    # 5 & 6: Two plump tied burlap flour sacks in front & right flank with >=2-voxel gap from crates
    add_flour_sack(cx=10.5, cz=36.5, h_vox=13, rx=4.2, rz=3.6)
    add_flour_sack(cx=37.0, cz=34.5, h_vox=12, rx=4.0, rz=4.2)

    out_glb = vp.OUT_PLAZA_VOX / "r22_plaza_barrel_crate_a_vox.glb"
    meta = _export_and_verify(
        vox_idx=vox,
        pid="r22_plaza_barrel_crate_a",
        spec=vp.SPEC_BY_ID["r22_plaza_barrel_crate_a"],
        out_glb=out_glb,
        palette=palette,
        note="handcrafted_0.04m_open_slatted_crates_barrels_sacks",
    )
    return vox, meta


def _export_and_verify(
    vox_idx: np.ndarray,
    pid: str,
    spec: dict[str, Any],
    out_glb: Path,
    palette: Any,
    note: str = "",
) -> dict[str, Any]:
    import voxel_mesh_core

    gw, gh, gd = vox_idx.shape
    origin_voxel = (gw * 0.5, 0.0, gd * 0.5)
    meta = voxel_mesh_core.build_and_export_voxel_glb(
        vox_idx=vox_idx,
        out_glb_path=out_glb,
        node_name=f"voxel_{pid}",
        palette=palette,
        voxel_size_m=VOXEL_SIZE_M,
        origin_voxel=origin_voxel,
        greedy=True,
        extra_meta={
            "id": pid,
            "group": spec["group"],
            "zh_name": spec["zh_name"],
            "repair_note": note,
            "target_size_m": [round(gw * VOXEL_SIZE_M, 4), round(gh * VOXEL_SIZE_M, 4), round(gd * VOXEL_SIZE_M, 4)],
        },
    )
    min_y = float(meta["aabb_min"][1])
    oop = int(meta["mesh_stats"]["out_of_palette"])
    if abs(min_y) > 1e-4 or oop != 0:
        raise RuntimeError(f"Repair assertion failed for {pid}: min_y={min_y}, oop={oop}")
    return meta


def _repair_blender_prop(pid: str, palette: Any) -> dict[str, Any]:
    spec = vp.SPEC_BY_ID[pid]
    src_glb = vp._delit_glb_for_spec(spec)
    tgt = list(spec["target_whd"])
    gw, gh, gd = round(tgt[0] / VOXEL_SIZE_M), round(tgt[1] / VOXEL_SIZE_M), round(tgt[2] / VOXEL_SIZE_M)
    yaw_fix = float(spec.get("yaw_fix_deg", 0.0))

    scene_data = vp._load_and_scale_prop_in_blender(src_glb, tgt, yaw_fix_deg=yaw_fix)
    occ_surf = r21._voxelize_surface_sat(scene_data["verts_godot"], scene_data["tris"], (gw, gh, gd))

    if pid in ("r22_plaza_park_bench", "r22_tav_banquet_table"):
        occ = _flood_3d_exterior(occ_surf)
    else:
        occ = r21._flood_2d_slices(occ_surf)
        if spec.get("fill_bottom", False):
            occ[:, 0, :] |= occ[:, 1, :]

    # Targeted geometric cleanup BEFORE sampling colors so exposed faces reflect clean silhouette
    if pid == "r22_plaza_park_bench":
        # Keep left/right legs cleanly separated and open underneath seat (iy < 9, y < 0.36m):
        # 1) Clear middle under-seat span x in [5..40], iy in [0..8] except a clean 2x2 wooden stretcher at z in [11..12], iy in [2..3]
        occ[5:41, 0:9, :] = False
        occ[5:41, 2:4, 11:13] = True
        # 2) Clear any stray blobs between front legs (z <= 8) and back legs (z >= 16) on side frames iy >= 4..8,
        #    leaving clean front/back legs and low side stretcher (iy in [1..3], z in [8..16])
        occ[:, 4:9, 9:16] = False
        occ[:, 0:2, 9:16] = False
        # Clean stray floating artifacts under center front/back edges
        occ = vp._geo_clean_prop(occ, passes=1)

    elif pid == "r22_tav_banquet_table":
        # Clear underside between central trestle (z in [14..27]) and benches (z <= 8 or z >= 33):
        # Keep end trestle floor stretchers ONLY at x in [2..8] and x in [45..51] for iy in [0..2],
        # and central table longitudinal stretcher at z in [19..22] for iy in [0..2].
        # Clear everything else in the middle aisle gaps z in [9..14] & [27..33] for iy in [0..8]!
        occ[:, 3:9, 9:15] = False
        occ[:, 3:9, 27:33] = False
        occ[9:45, 0:9, 9:15] = False
        occ[9:45, 0:9, 27:33] = False
        # Also clear under the two benches in the middle span x in [9..45], iy in [0..8]
        occ[9:45, 0:9, 0:9] = False
        occ[9:45, 0:9, 33:42] = False
        occ = vp._geo_clean_prop(occ, passes=1)
    else:
        occ = vp._geo_clean_prop(occ, passes=1)

    occ_p = np.pad(occ, 1, mode="constant", constant_values=False)
    exposed = occ & (
        (~occ_p[:-2, 1:-1, 1:-1])
        | (~occ_p[2:, 1:-1, 1:-1])
        | (~occ_p[1:-1, :-2, 1:-1])
        | (~occ_p[1:-1, 2:, 1:-1])
        | (~occ_p[1:-1, 1:-1, :-2])
        | (~occ_p[1:-1, 1:-1, 2:])
    )

    ex, ey, ez, rgb_raw = r21._sample_exposed_rgb(exposed, scene_data, (gw, gh, gd))
    rgb_sm = r21._bilateral_rgb_smooth(rgb_raw, ex, ey, ez, exposed, passes=4, max_rgb_dist=52.0)
    pids = palette.quantize_rgb(rgb_sm, preserve_dark_threshold=68.0)

    vox_idx = np.full((gw, gh, gd), -1, dtype=np.int16)
    vox_idx[occ] = 0
    vox_idx[ex, ey, ez] = pids
    vox_clean = r21._gauss_seidel_palette_despeckle(vox_idx, ex, ey, ez, exposed, palette, max_de=24.0, passes=3)

    # Ensure clean oak color on reconstructed bench stretcher rail
    if pid == "r22_plaza_park_bench":
        OAK_M = palette.id_of("oak_mid")
        WALNUT = palette.id_of("walnut_timber")
        vox_clean[5:41, 2:4, 11:13] = np.where(vox_clean[5:41, 2:4, 11:13] >= 0, WALNUT, -1)
        vox_clean[5:41, 3:4, 11:13] = np.where(vox_clean[5:41, 3:4, 11:13] >= 0, OAK_M, -1)

    # Harmonize stone flowerbed blossoms: replace harsh neon cyan/teal/blue with warm fairytale blossoms + soft meadow green
    if pid == "r22_plaza_stone_flowerbed":
        CYAN_IDS = {
            palette.id_of("wind_cyan_bright"),
            palette.id_of("slime_teal"),
            palette.id_of("slime_teal_dark"),
            palette.id_of("sky_dress_blue"),
        }
        WARM_BLOSSOMS = [
            palette.id_of("crimson_ribbon"),
            palette.id_of("flower_pink"),
            palette.id_of("sunflower_yellow"),
            palette.id_of("terracotta_bright"),
            palette.id_of("meadow_light"),
            palette.id_of("meadow_mid"),
        ]
        # Above planter rim (iy >= 10 -> y >= 0.40m), replace harsh cyan/teal clumps by coherent flower clusters
        for idx_i in range(len(ex)):
            ix, iy, iz = int(ex[idx_i]), int(ey[idx_i]), int(ez[idx_i])
            if iy >= 10 and int(vox_clean[ix, iy, iz]) in CYAN_IDS:
                # 2x2x2 cluster hashing keeps flowers naturally clumped instead of noisy 1-voxel salt-and-pepper
                bucket = ((ix // 2) * 73856093 ^ (iy // 2) * 19349663 ^ (iz // 2) * 83492791) % len(WARM_BLOSSOMS)
                vox_clean[ix, iy, iz] = WARM_BLOSSOMS[bucket]

    out_glb = vp._out_glb_for_spec(spec)
    meta = _export_and_verify(
        vox_idx=vox_clean,
        pid=pid,
        spec=spec,
        out_glb=out_glb,
        palette=palette,
        note=f"repaired_{pid}",
    )
    return {
        "meta": meta,
        "scene_raw_whd": scene_data["raw_blender_whd"],
        "exposed_voxels": int(len(ex)),
        "vox_clean": vox_clean,
    }


def _build_summary_row(pid: str, meta: dict[str, Any], raw_whd: list[float], exposed_n: int, elapsed: float) -> dict[str, Any]:
    spec = vp.SPEC_BY_ID[pid]
    out_glb = vp._out_glb_for_spec(spec)
    sz_m = meta["size_m"]
    cx_off = abs(float(meta["aabb_min"][0]) + float(meta["aabb_max"][0]))
    cz_off = abs(float(meta["aabb_min"][2]) + float(meta["aabb_max"][2]))
    return {
        "id": pid,
        "group": spec["group"],
        "zh_name": spec["zh_name"],
        "glb_path": str(out_glb.relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "meta_path": str(out_glb.with_suffix(".meta.json").relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "glb_bytes": int(out_glb.stat().st_size),
        "voxel_size_m": VOXEL_SIZE_M,
        "grid_dims": meta["grid_dims"],
        "voxel_count": int(meta["voxel_count"]),
        "exposed_voxels": exposed_n,
        "triangles": int(meta["mesh_stats"]["triangles"]),
        "vertices": int(meta["mesh_stats"]["vertices"]),
        "raw_blender_whd": raw_whd,
        "yaw_fix_deg": float(spec.get("yaw_fix_deg", 0.0)),
        "target_size_m": list(spec["target_whd"]),
        "size_m": sz_m,
        "w_m": float(sz_m[0]),
        "h_m": float(sz_m[1]),
        "d_m": float(sz_m[2]),
        "min_y": float(meta["aabb_min"][1]),
        "center_offset_xz_m": [round(cx_off, 5), round(cz_off, 5)],
        "out_of_palette": int(meta["mesh_stats"]["out_of_palette"]),
        "fill_bottom": bool(spec.get("fill_bottom", False)),
        "elapsed_sec": round(elapsed, 3),
        "passed": True,
    }


def _render_repaired_4_views() -> dict[str, dict[str, str]]:
    REPAIRED_RENDER_DIR.mkdir(parents=True, exist_ok=True)
    vp.SCRATCH_RENDER_DIR.mkdir(parents=True, exist_ok=True)
    mpath = vp.SCRATCH_RENDER_DIR / "vox_render_manifest.json"
    manifest: dict[str, dict[str, str]] = json.loads(mpath.read_text(encoding="utf-8")) if mpath.exists() else {}
    rep_manifest: dict[str, dict[str, str]] = {}

    repaired_ids = [
        "r22_plaza_barrel_crate_a",
        "r22_plaza_park_bench",
        "r22_tav_banquet_table",
        "r22_plaza_stone_flowerbed",
    ]
    for pid in repaired_ids:
        spec = vp.SPEC_BY_ID[pid]
        vox_glb = vp._out_glb_for_spec(spec)
        f_png = vp.SCRATCH_RENDER_DIR / f"{pid}_front.png"
        s_png = vp.SCRATCH_RENDER_DIR / f"{pid}_side.png"
        i_png = REPAIRED_RENDER_DIR / f"{pid}_iso.png"
        vp._render_prop_views(vox_glb, f_png, s_png, out_iso=i_png, nearest=True)
        manifest[pid] = {"front": str(f_png), "side": str(s_png)}
        rep_manifest[pid] = {"front": str(f_png), "side": str(s_png), "iso": str(i_png)}
        print(f"[RENDERED REPAIRED] {pid} front + side + iso")

    mpath.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    (REPAIRED_RENDER_DIR / "repaired_manifest.json").write_text(json.dumps(rep_manifest, indent=2), encoding="utf-8")
    return rep_manifest


def _compose_repaired_4props_audit(summary_by_id: dict[str, dict[str, Any]], rep_manifest: dict[str, dict[str, str]]) -> None:
    from fontTools.ttLib import TTFont
    from PIL import Image, ImageDraw, ImageFont

    def load_font(sz: int, med: bool = False) -> ImageFont.FreeTypeFont:
        fp = vp.FONT_MED if (med and vp.FONT_MED.exists()) else vp.FONT_REG
        return ImageFont.truetype(str(fp), size=sz)

    repaired_ids = [
        ("r22_plaza_barrel_crate_a", "返修 1 · 全新 0.04m 精雕桶箱面粉袋（镂空板条箱 + 独立苹果柑橘 + 双箍橡木桶 + 扎口面粉袋）"),
        ("r22_plaza_park_bench", "返修 2 · 广场长椅（3D 外流场防封底 + 清理前后腿之间椅底杂块）"),
        ("r22_tav_banquet_table", "返修 3 · 酒馆餐桌长椅（3D 外流场消除底部实心整板 + 清理桌腿与长椅腿桥接杂块）"),
        ("r22_plaza_stone_flowerbed", "返修 4 · 砂岩花坛（消除刺眼亮青蓝块，调和为暖红/明黄/柔粉/柔绿童话花簇）"),
    ]

    pad = 28
    gap_y = 22
    panel_s = 380
    panel_gap = 6
    cols = 5  # Concept | Before Front | Repaired Front | Repaired Side | Repaired Iso
    card_w = cols * panel_s + (cols - 1) * panel_gap
    cap_h = 62
    card_h = panel_s + cap_h
    hdr_h = 104

    cw = pad * 2 + card_w
    ch = hdr_h + 22 + len(repaired_ids) * card_h + (len(repaired_ids) - 1) * gap_y + 24
    canvas = Image.new("RGB", (cw, ch), (18, 22, 30))
    d = ImageDraw.Draw(canvas)
    rec: list[str] = []

    f_title = load_font(30, med=True)
    f_sub = load_font(17)
    f_pill = load_font(13, med=True)
    f_c1 = load_font(18, med=True)
    f_c2 = load_font(15)

    def txt(pos: tuple[int, int], s: str, font: Any, fill: tuple[int, int, int]) -> None:
        rec.append(s)
        d.text(pos, s, font=font, fill=fill)

    d.rectangle([0, 0, cw, hdr_h], fill=(24, 30, 42))
    d.line([(0, hdr_h), (cw, hdr_h)], fill=(76, 96, 122), width=2)
    txt((pad, 16), "第二十二轮 · 4 件局部体素返修资产前后对比审图板（纯本地 0.04m 修复）", f_title, (244, 212, 134))
    txt((pad, 58), "列对比：原 2D 概念图 | 修复前体素正面 | 修复后体素正面 (+Z) | 修复后体素侧面 (+X) | 修复后 3/4 轴测视角", f_sub, (180, 204, 224))

    y = hdr_h + 22
    for pid, desc in repaired_ids:
        spec = vp.SPEC_BY_ID[pid]
        concept_p = PROJECT_ROOT / str(spec["concept_png"])
        before_p = BEFORE_RENDER_DIR / f"{pid}_front.png"
        rm = rep_manifest[pid]
        panels = [
            (concept_p, "2D 原概念图", (240, 224, 160)),
            (before_p, "修复前正面", (240, 148, 138)),
            (Path(rm["front"]), "修复后正面 (+Z)", (150, 232, 220)),
            (Path(rm["side"]), "修复后侧面 (+X)", (150, 232, 220)),
            (Path(rm["iso"]), "修复后 3/4 视角", (150, 232, 220)),
        ]
        for pi, (pp, plabel, pcol) in enumerate(panels):
            px = pad + pi * (panel_s + panel_gap)
            if pp.is_file():
                im = Image.open(pp).convert("RGB").resize((panel_s, panel_s), Image.Resampling.LANCZOS)
                canvas.paste(im, (px, y))
            else:
                d.rectangle([px, y, px + panel_s, y + panel_s], fill=(40, 44, 54))
            tw = int(d.textlength(plabel, font=f_pill)) + 14
            d.rounded_rectangle([px + 8, y + 8, px + 8 + tw, y + 30], radius=5, fill=(18, 24, 34), outline=(88, 168, 164), width=1)
            txt((px + 15, y + 11), plabel, f_pill, pcol)

        d.rectangle([pad, y + panel_s, pad + card_w, y + card_h], fill=(24, 30, 42))
        d.line([(pad, y + panel_s), (pad + card_w, y + panel_s)], fill=(76, 96, 122), width=1)
        d.rectangle([pad, y, pad + card_w - 1, y + card_h - 1], outline=(88, 168, 164), width=2)

        m = summary_by_id.get(pid, {})
        l2 = (
            f"实寸 {m['w_m']:.2f}×{m['h_m']:.2f}×{m['d_m']:.2f}m | {m['triangles']:,} tris | vox={m['voxel_count']:,} | min_y={m['min_y']:.2f} | oop={m['out_of_palette']}"
            if m
            else ""
        )
        txt((pad + 12, y + panel_s + 7), desc, f_c1, (144, 230, 216))
        txt((pad + 12, y + panel_s + 33), l2, f_c2, (234, 236, 242))
        y += card_h + gap_y

    for fp in (vp.FONT_REG, vp.FONT_MED):
        if fp.exists():
            cmap = TTFont(str(fp)).getBestCmap() or {}
            missing = [ch for s in rec for ch in s if not ch.isspace() and ord(ch) not in cmap]
            if missing:
                raise RuntimeError(f"Font {fp.name} missing glyphs: {missing[:12]}")

    REPAIRED_AUDIT_PNG.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(REPAIRED_AUDIT_PNG, format="PNG", optimize=True)
    print(f"[REPAIRED AUDIT] Saved {REPAIRED_AUDIT_PNG} ({canvas.width}x{canvas.height})")


def main() -> int:
    try:
        import bpy  # noqa: F401
        in_blender = True
    except ImportError:
        in_blender = False

    if not in_blender:
        # Backup old front renders for side-by-side before/after audit
        BEFORE_RENDER_DIR.mkdir(parents=True, exist_ok=True)
        for pid in ("r22_plaza_barrel_crate_a", "r22_plaza_park_bench", "r22_tav_banquet_table", "r22_plaza_stone_flowerbed"):
            src_f = vp.SCRATCH_RENDER_DIR / f"{pid}_front.png"
            dst_f = BEFORE_RENDER_DIR / f"{pid}_front.png"
            if src_f.is_file() and not dst_f.is_file():
                shutil.copy2(src_f, dst_f)

        cmd = [
            str(vp.DEFAULT_BLENDER_EXE),
            "--background",
            "--python-exit-code",
            "1",
            "--python",
            str(Path(__file__).resolve()),
        ]
        subprocess.run(cmd, check=True)

        summary_doc = json.loads(vp.OUT_SUMMARY_JSON.read_text(encoding="utf-8"))
        by_id = {p["id"]: p for p in summary_doc["props"]}
        manifest = json.loads((vp.SCRATCH_RENDER_DIR / "vox_render_manifest.json").read_text(encoding="utf-8"))
        rep_manifest = json.loads((REPAIRED_RENDER_DIR / "repaired_manifest.json").read_text(encoding="utf-8"))

        _compose_repaired_4props_audit(by_id, rep_manifest)
        vp._compose_audit_grid(
            "tavern",
            vp.OUT_AUDIT_DIR / "tavern_props_audit_grid.png",
            "第二十二轮 · 酒馆 Route B 精细体素家具视觉核验总览（8 件 · 已返修）",
            "每行对比：原 2D 白底概念图 | 0.04m 体素正面 (+Z) | 0.04m 体素侧面 (+X) · PaletteV5 (out_of_palette=0) · min_y=0.0",
            by_id,
            manifest,
        )
        vp._compose_audit_grid(
            "plaza",
            vp.OUT_AUDIT_DIR / "plaza_props_audit_grid.png",
            "第二十二轮 · +24m 主广场 Route B 精细体素道具视觉核验总览（8 件 · 已返修）",
            "每行对比：原 2D 白底概念图 | 0.04m 体素正面 (+Z) | 0.04m 体素侧面 (+X) · 三大摊位柱间通透 (fill_bottom=False) · min_y=0.0",
            by_id,
            manifest,
        )
        return 0

    r21._install_pil_shim_if_needed()
    import voxel_mesh_core

    palette = voxel_mesh_core.load_palette(PALETTE_JSON)
    summary_doc = json.loads(vp.OUT_SUMMARY_JSON.read_text(encoding="utf-8"))
    by_id = {p["id"]: p for p in summary_doc["props"]}

    # 1. Handcrafted ultra-detailed barrel_crate_a
    t0 = time.perf_counter()
    vox_bc, meta_bc = _build_handcrafted_barrel_crate_a(palette)
    el_bc = time.perf_counter() - t0
    by_id["r22_plaza_barrel_crate_a"] = _build_summary_row(
        "r22_plaza_barrel_crate_a",
        meta_bc,
        by_id["r22_plaza_barrel_crate_a"]["raw_blender_whd"],
        int(meta_bc["voxel_count"]),
        el_bc,
    )
    print(f"[REPAIRED] r22_plaza_barrel_crate_a | size={meta_bc['size_m']} tris={meta_bc['mesh_stats']['triangles']}")

    # 2, 3, 4. Repair bench, banquet table, and stone flowerbed
    for pid in ("r22_plaza_park_bench", "r22_tav_banquet_table", "r22_plaza_stone_flowerbed"):
        t1 = time.perf_counter()
        res = _repair_blender_prop(pid, palette)
        el = time.perf_counter() - t1
        meta = res["meta"]
        by_id[pid] = _build_summary_row(pid, meta, res["scene_raw_whd"], res["exposed_voxels"], el)
        print(f"[REPAIRED] {pid} | size={meta['size_m']} tris={meta['mesh_stats']['triangles']}")

    ordered = [by_id[s["id"]] for s in vp.PROP_SPECS]
    summary_doc["props"] = ordered
    summary_doc["total_triangles"] = sum(p["triangles"] for p in ordered)
    summary_doc["all_passed"] = all(p.get("passed", False) for p in ordered) and len(ordered) == len(vp.PROP_SPECS)
    vp.OUT_SUMMARY_JSON.write_text(json.dumps(summary_doc, indent=2, ensure_ascii=False), encoding="utf-8")

    _render_repaired_4_views()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
