#!/usr/bin/env python3
"""Round 23 Seamless Interiors — Multi-Part Hollow Voxel Building Generator & Geometry Contract.

Builds two multi-part disjoint 0.04m voxel buildings from Route B raw Hunyuan3D GLBs:
  1. b_house_02_r23 (plaza_house_02, Morningwind Tavern)
  2. b_house_04_r23 (plaza_house_04, East Plaza 2F-Balcony Residential House)

Pipeline:
  1. Import raw Route B GLB in Blender 5.2.1, center/align horizontally, apply smooth
     piecewise vertical Z-remap BEFORE voxelization so 1F=0.12m, 2F=3.08m, eave=5.68/5.64m,
     and awning/balconies land at exact playable elevations.
  2. Run SAT surface voxelization (0.04m) + 2D flood closure + bilateral RGB smoothing +
     PaletteV5 quantization + 26-neighbor Gauss-Seidel despeckling (reusing r21 & r11 cores).
  3. Carve exact 0.24m (6-voxel) watertight hollow 1F/2F rooms + 5-voxel open gable roof shell,
     cut all-the-way-through doors & see-through windows with walnut frames & 0.04m mullions,
     paint interior plaster/wainscoting/flagstone/oak plank floors/ceiling joists, build
     interior open-stringer oak staircases with stairwell cutouts & balustrades, and sculpt
     crisp exterior balconies/stairs/ramps.
  4. Partition EVERY occupied voxel into strictly disjoint parts (sum(parts) == union),
     export individual GLB + .meta.json sharing local origin (0,0,0) with out_of_palette == 0.
  5. Export deliverables/round23/hollow_geometry_spec.json and assert all geometry invariants.

Usage:
    python tools/round23/build_hollow_buildings_r23.py
    E:/Blender/blender-5.2.1-windows-x64/blender.exe --background --factory-startup --python tools/round23/build_hollow_buildings_r23.py
"""

from __future__ import annotations

import json
import math
import os
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np

DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent.parent
TOOLS_R11 = PROJECT_ROOT / "tools" / "voxel_r11"
TOOLS_R21 = PROJECT_ROOT / "tools" / "round21"
PALETTE_JSON = TOOLS_R11 / "palette_v5.json"

OUT_ASSETS_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round23_seamless" / "buildings_hollow"
OUT_SPEC_JSON = PROJECT_ROOT / "deliverables" / "round23" / "hollow_geometry_spec.json"
LAYOUT_SPEC_JSON = PROJECT_ROOT / "godot_project" / "data" / "round21" / "layout_spec_r21.json"
R22_FOOTPRINTS_JSON = PROJECT_ROOT / "deliverables" / "round22" / "building_wall_footprints_r22.json"

VOX = 0.04

# Verified palette_v5.json IDs
PID_INK = 0
PID_UMBER = 1
PID_ESPRESSO = 2
PID_CHESTNUT_DARK = 9
PID_CHESTNUT_MID = 10
PID_CHESTNUT_BRIGHT = 11
PID_PLASTER_CREAM = 17
PID_PLASTER_WARM = 18
PID_PAVER_LIGHT = 19
PID_PAVER_MID = 20
PID_SANDSTONE_WARM = 21
PID_STONE_MID = 22
PID_STONE_DARK = 23
PID_IVORY = 24
PID_OAK_LIGHT = 26
PID_OAK_MID = 27
PID_WALNUT = 28
PID_DIRT_WARM = 29
PID_DIRT_SHADOW = 30
PID_TERRA_BRIGHT = 31
PID_TERRA_MID = 32
PID_TERRA_DARK = 33
PID_CRIMSON_RIBBON = 34
PID_BAKERY_AMBER = 35
PID_LEAF_FOREST = 39
PID_PINE_DEEP = 40
PID_FLOWER_PINK = 54
PID_SUNFLOWER_YELLOW = 55


def _ensure_blender_relaunch() -> None:
    try:
        import bpy  # noqa: F401
        return
    except ImportError:
        pass
    blender_exe = DEFAULT_BLENDER_EXE
    if not blender_exe.exists():
        raise RuntimeError(f"Blender executable not found at {blender_exe}")
    cmd = [
        str(blender_exe),
        "--background",
        "--factory-startup",
        "--python-exit-code",
        "1",
        "--python",
        str(Path(__file__).resolve()),
        "--",
        *sys.argv[1:],
    ]
    proc = subprocess.run(cmd, check=False)
    raise SystemExit(proc.returncode)


_ensure_blender_relaunch()

sys.path.insert(0, str(TOOLS_R11))
sys.path.insert(0, str(TOOLS_R21))

import bpy  # type: ignore  # noqa: E402
from mathutils import Vector  # type: ignore  # noqa: E402
from mathutils.bvhtree import BVHTree  # type: ignore  # noqa: E402

import revoxelize_buildings_r21 as r21  # noqa: E402

r21._install_pil_shim_if_needed()

import voxel_mesh_core as vmc  # noqa: E402


# ---------------------------------------------------------------------------
# Building Architectural Specifications (all coordinates strictly 0.04m grid)
# ---------------------------------------------------------------------------
SPECS: dict[str, dict[str, Any]] = {
    "b_house_02_r23": {
        "building_id": "plaza_house_02",
        "asset_id": "b_house_02_r23",
        "zh_name": "晨风酒馆（两层无缝镂空原型）",
        "room_title_1f": "晨风酒馆 · 1F 大堂",
        "room_title_2f": "晨风酒馆 · 2F 客房",
        "source_glb": "scratch/round20_stage25_colab_raw/hy3d_house_02_delit.glb",
        "world_pose": {"x": -1.0, "y": 24.0, "z": -25.4, "yaw_deg": 6.0},
        # Grid envelope (X: [-4.48..+4.48]=8.96m, Y: [0..8.80], Z: [-3.84..+4.08]=7.92m -> H/W=0.98<=1.05, alleys>=3.5m)
        "grid_whd": [8.96, 8.80, 7.92],
        # Raw import scale before centering/cropping dead left stair
        "raw_scale_whd": [9.60, 8.80, 8.00],
        "raw_shift_xz": [-0.29, -0.06],
        "raw_extra_scale_xz": [1.04, 1.00],
        # Piecewise normalized Z_raw -> target Y_local (m)
        "z_remap_knots": [
            (0.0000, 0.00),
            (0.0212, 0.12),   # stone apron top -> floor_1f_y_local
            (0.3000, 2.88),   # 2F balcony slab bottom
            (0.3212, 3.08),   # 2F balcony deck top -> floor_2f_y_local
            (0.4152, 3.88),   # 2F balcony railing top
            (0.5667, 5.68),   # roof eave -> eave_y_local
            (1.0000, 8.80),   # chimney/roof peak
        ],
        "floor_1f_y_local": 0.12,
        "floor_2f_slab_bot": 2.88,
        "floor_2f_y_local": 3.08,
        "eave_y_local": 5.68,
        "wall_thickness_m": 0.24,
        # Clear interior 6.64m x 5.40m
        "inner_bounds_local": {"x0": -3.32, "x1": 3.32, "z0": -2.72, "z1": 2.68},
        "outer_wall_bounds_local": {"x0": -3.56, "x1": 3.56, "z0": -2.96, "z1": 2.92},
        "apron_bounds_local": {"x0": -4.44, "x1": 4.44, "z0": -3.68, "z1": 3.76},
        "doors": [
            {
                "id": "door_1f_front",
                "floor_idx": 0,
                "side": "+Z",
                "x_center": 0.00,
                "width_m": 1.60,
                "y0": 0.12,
                "y1": 2.44,
                "swing_deg": 95.0,
            },
            {
                "id": "door_2f_balcony",
                "floor_idx": 1,
                "side": "+Z",
                "x_center": 0.00,
                "width_m": 1.28,
                "y0": 3.08,
                "y1": 5.32,
                "swing_deg": 95.0,
            },
        ],
        "windows": [
            {"id": "win_1f_front_L", "floor_idx": 0, "side": "+Z", "u_center": -1.96, "y0": 0.96, "y1": 2.12, "width_m": 1.04},
            {"id": "win_1f_front_R", "floor_idx": 0, "side": "+Z", "u_center": 1.96, "y0": 0.96, "y1": 2.12, "width_m": 1.04},
            {"id": "win_1f_east_1", "floor_idx": 0, "side": "+X", "u_center": -1.36, "y0": 0.96, "y1": 2.12, "width_m": 1.04},
            {"id": "win_1f_east_2", "floor_idx": 0, "side": "+X", "u_center": 1.52, "y0": 0.96, "y1": 2.12, "width_m": 1.04},
            {"id": "win_1f_west_1", "floor_idx": 0, "side": "-X", "u_center": 0.00, "y0": 0.96, "y1": 2.12, "width_m": 1.04},
            {"id": "win_2f_front_L", "floor_idx": 1, "side": "+Z", "u_center": -1.96, "y0": 3.88, "y1": 5.00, "width_m": 1.04},
            {"id": "win_2f_front_R", "floor_idx": 1, "side": "+Z", "u_center": 1.96, "y0": 3.88, "y1": 5.00, "width_m": 1.04},
            {"id": "win_2f_east_1", "floor_idx": 1, "side": "+X", "u_center": -1.36, "y0": 3.88, "y1": 5.00, "width_m": 1.04},
            {"id": "win_2f_east_2", "floor_idx": 1, "side": "+X", "u_center": 1.52, "y0": 3.88, "y1": 5.00, "width_m": 1.04},
            {"id": "win_2f_west_1", "floor_idx": 1, "side": "-X", "u_center": -1.36, "y0": 3.88, "y1": 5.00, "width_m": 1.04},
            {"id": "win_2f_west_2", "floor_idx": 1, "side": "-X", "u_center": 1.00, "y0": 3.88, "y1": 5.00, "width_m": 1.04},
        ],
        "stairwell_cutout_local": {"x0": 1.96, "x1": 3.32, "z0": -1.88, "z1": 1.64},
        "interior_stair": {
            "x0": 2.04,
            "x1": 3.32,
            "z_start": 1.96,
            "z_end": -1.88,
            "axis": "Z",
            "y0": 0.12,
            "y1": 3.08,
            "n_steps": 16,
            "width_m": 1.28,
            "rail_side": "-X",
        },
        "split_exterior": False,
    },
    "b_house_04_r23": {
        "building_id": "plaza_house_04",
        "asset_id": "b_house_04_r23",
        "zh_name": "东侧民居（外楼梯+环绕阳台无缝镂空原型）",
        "room_title_1f": "东侧民居 · 1F 起居室",
        "room_title_2f": "东侧民居 · 2F 卧室",
        "source_glb": "scratch/round20_stage25_colab_raw/hy3d_house_04_delit.glb",
        "world_pose": {"x": 23.8, "y": 24.0, "z": -11.6, "yaw_deg": -82.0},
        "grid_whd": [8.40, 7.80, 7.44],
        "raw_scale_whd": [8.40, 7.80, 7.40],
        "raw_shift_xz": [0.0, 0.0],
        "raw_extra_scale_xz": [1.0, 1.0],
        "z_remap_knots": [
            (0.0000, 0.00),
            (0.0257, 0.12),   # stone apron top -> floor_1f_y_local
            (0.2314, 2.44),   # awning bottom lip >= 2.44m (clears 1F front door y=0.12..2.40m!)
            (0.2943, 2.76),   # awning top edge
            (0.3629, 2.88),   # 2F balcony slab bottom
            (0.3971, 3.08),   # 2F balcony deck top -> floor_2f_y_local
            (0.6714, 5.64),   # roof eave -> eave_y_local
            (1.0000, 7.80),   # chimney/roof peak
        ],
        "floor_1f_y_local": 0.12,
        "floor_2f_slab_bot": 2.88,
        "floor_2f_y_local": 3.08,
        "eave_y_local": 5.64,
        "wall_thickness_m": 0.24,
        # Clear interior 5.20m x 4.56m
        "inner_bounds_local": {"x0": -3.16, "x1": 2.04, "z0": -2.36, "z1": 2.20},
        "outer_wall_bounds_local": {"x0": -3.40, "x1": 2.28, "z0": -2.60, "z1": 2.44},
        "apron_bounds_local": {"x0": -4.16, "x1": 4.16, "z0": -3.68, "z1": 3.68},
        "doors": [
            {
                "id": "door_1f_front",
                "floor_idx": 0,
                "side": "+Z",
                "x_center": -0.56,
                "width_m": 1.44,
                "y0": 0.12,
                "y1": 2.40,
                "swing_deg": 95.0,
            },
            {
                "id": "door_2f_balcony",
                "floor_idx": 1,
                "side": "+Z",
                "x_center": -1.76,
                "width_m": 1.28,
                "y0": 3.08,
                "y1": 5.32,
                "swing_deg": 95.0,
            },
        ],
        "windows": [
            {"id": "win_1f_front_L", "floor_idx": 0, "side": "+Z", "u_center": -2.20, "y0": 0.96, "y1": 2.08, "width_m": 0.96},
            {"id": "win_1f_front_R", "floor_idx": 0, "side": "+Z", "u_center": 1.08, "y0": 0.96, "y1": 2.08, "width_m": 0.96},
            {"id": "win_1f_west_1", "floor_idx": 0, "side": "-X", "u_center": -0.08, "y0": 0.96, "y1": 2.08, "width_m": 1.12},
            {"id": "win_1f_north_1", "floor_idx": 0, "side": "-Z", "u_center": 0.96, "y0": 0.96, "y1": 2.08, "width_m": 1.12},
            {"id": "win_2f_front_R", "floor_idx": 1, "side": "+Z", "u_center": 0.76, "y0": 3.88, "y1": 5.00, "width_m": 1.12},
            {"id": "win_2f_west_1", "floor_idx": 1, "side": "-X", "u_center": -1.20, "y0": 3.88, "y1": 5.00, "width_m": 1.04},
            {"id": "win_2f_west_2", "floor_idx": 1, "side": "-X", "u_center": 1.04, "y0": 3.88, "y1": 5.00, "width_m": 1.04},
            {"id": "win_2f_east_1", "floor_idx": 1, "side": "+X", "u_center": -0.04, "y0": 3.88, "y1": 5.00, "width_m": 1.12},
        ],
        "stairwell_cutout_local": {"x0": -2.24, "x1": 0.92, "z0": -2.36, "z1": -1.12},
        "interior_stair": {
            "z0": -2.36,
            "z1": -1.20,
            "x_start": 1.20,
            "x_end": -2.24,
            "axis": "X",
            "y0": 0.12,
            "y1": 3.08,
            "n_steps": 16,
            "width_m": 1.16,
            "rail_side": "+Z",
        },
        "split_exterior": True,
    },
}


# ---------------------------------------------------------------------------
# Grid Helpers
# ---------------------------------------------------------------------------
def grid_coords(shape: tuple[int, int, int]) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    gw, gh, gd = shape
    xs = (np.arange(gw, dtype=np.float32) + 0.5 - gw * 0.5) * VOX
    ys = (np.arange(gh, dtype=np.float32) + 0.5) * VOX
    zs = (np.arange(gd, dtype=np.float32) + 0.5 - gd * 0.5) * VOX
    return xs, ys, zs


def set_box(
    occ: np.ndarray,
    paint: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    x0: float,
    x1: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    solid: bool,
    pid: int = -1,
    only_mask: np.ndarray | None = None,
) -> None:
    mx = (xs >= x0 - 1e-5) & (xs < x1 - 1e-5)
    my = (ys >= y0 - 1e-5) & (ys < y1 - 1e-5)
    mz = (zs >= z0 - 1e-5) & (zs < z1 - 1e-5)
    if not (np.any(mx) and np.any(my) and np.any(mz)):
        return
    if only_mask is None:
        occ[np.ix_(mx, my, mz)] = solid
        if solid and pid >= 0:
            paint[np.ix_(mx, my, mz)] = np.int16(pid)
        elif not solid:
            paint[np.ix_(mx, my, mz)] = np.int16(-1)
    else:
        sub = only_mask[np.ix_(mx, my, mz)]
        o_sub = occ[np.ix_(mx, my, mz)]
        o_sub[sub] = solid
        occ[np.ix_(mx, my, mz)] = o_sub
        p_sub = paint[np.ix_(mx, my, mz)]
        if solid and pid >= 0:
            p_sub[sub] = np.int16(pid)
        elif not solid:
            p_sub[sub] = np.int16(-1)
        paint[np.ix_(mx, my, mz)] = p_sub


def exposed_mask(occ: np.ndarray) -> np.ndarray:
    p = np.pad(occ, 1, mode="constant", constant_values=False)
    buried = (
        p[:-2, 1:-1, 1:-1]
        & p[2:, 1:-1, 1:-1]
        & p[1:-1, :-2, 1:-1]
        & p[1:-1, 2:, 1:-1]
        & p[1:-1, 1:-1, :-2]
        & p[1:-1, 1:-1, 2:]
    )
    return occ & (~buried)


def propagate_valid_colors(occ: np.ndarray, paint: np.ndarray, *, passes: int = 36, fallback_pid: int = PID_PLASTER_WARM) -> np.ndarray:
    """Ensure EVERY occupied voxel has a non-ink valid palette ID (> 0 unless intentionally dark wood/trim)."""
    gw, gh, gd = occ.shape
    vox = np.where(occ, paint, np.int16(-1)).astype(np.int16)
    need = occ & (vox <= 0)
    src = occ & (vox > 0)
    for _ in range(passes):
        if not np.any(need):
            break
        any_hit = False
        # Horizontal propagation first keeps wall bands/plinths crisp
        for axis, d in ((0, -1), (0, 1), (2, -1), (2, 1), (1, -1), (1, 1)):
            sv = np.roll(vox, shift=d, axis=axis)
            sok = np.roll(src, shift=d, axis=axis)
            if axis == 0:
                if d == 1:
                    sok[0, :, :] = False
                else:
                    sok[-1, :, :] = False
            elif axis == 1:
                if d == 1:
                    sok[:, 0, :] = False
                else:
                    sok[:, -1, :] = False
            else:
                if d == 1:
                    sok[:, :, 0] = False
                else:
                    sok[:, :, -1] = False
            take = need & sok
            if np.any(take):
                vox[take] = sv[take]
                src[take] = True
                need[take] = False
                any_hit = True
        if not any_hit:
            break
    still = occ & (vox <= 0)
    if np.any(still):
        vox[still] = np.int16(fallback_pid)
    vox[~occ] = np.int16(-1)
    return vox


# ---------------------------------------------------------------------------
# Stage 1: Blender Import, Alignment & Piecewise Z-Remap
# ---------------------------------------------------------------------------
def load_and_remap_in_blender(spec: dict[str, Any]) -> dict[str, Any]:
    input_glb = PROJECT_ROOT / str(spec["source_glb"])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(input_glb))

    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH"]
    if not mesh_objs:
        raise RuntimeError(f"No MESH objects in {input_glb}")

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active

    coords = np.array([v.co[:] for v in obj.data.vertices], dtype=np.float32)
    mn, mx = coords.min(axis=0), coords.max(axis=0)
    sz = mx - mn

    rw, rh, rd = [float(x) for x in spec["raw_scale_whd"]]
    ex_sx, ex_sz = [float(x) for x in spec["raw_extra_scale_xz"]]
    sh_x, sh_z = [float(x) for x in spec["raw_shift_xz"]]

    # Blender Z-up: X=W, Y=D (negative Godot Z), Z=H
    sx_b = (rw / max(float(sz[0]), 1e-6)) * ex_sx
    sy_b = (rd / max(float(sz[1]), 1e-6)) * ex_sz
    sz_b = rh / max(float(sz[2]), 1e-6)

    cx_raw = 0.5 * (mn[0] + mx[0])
    cy_raw = 0.5 * (mn[1] + mx[1])
    z_min_raw = mn[2]
    z_max_raw = mx[2]
    z_span_raw = max(float(z_max_raw - z_min_raw), 1e-6)

    knots = spec["z_remap_knots"]
    kp_src = np.array([k[0] for k in knots], dtype=np.float32)
    kp_dst = np.array([k[1] for k in knots], dtype=np.float32)

    # Apply horizontal alignment and smooth piecewise Z-remap directly on Blender mesh vertices
    for v in obj.data.vertices:
        vx = (v.co.x - cx_raw) * sx_b + sh_x
        # Note Godot Z = -Blender Y, so shifting Godot Z by +sh_z means shifting Blender Y by -sh_z
        vy = (v.co.y - cy_raw) * sy_b - sh_z
        zn = (v.co.z - z_min_raw) / z_span_raw
        vz = float(np.interp(zn, kp_src, kp_dst))
        v.co.x = vx
        v.co.y = vy
        v.co.z = vz

    obj.data.update()
    me = obj.data
    me.calc_loop_triangles()

    vs_b = np.array([v.co[:] for v in me.vertices], dtype=np.float32)
    vg = np.column_stack([vs_b[:, 0], vs_b[:, 2], -vs_b[:, 1]]).astype(np.float32)
    tris = np.array([lt.vertices[:] for lt in me.loop_triangles], dtype=np.int32)
    tri_mats = np.array([me.polygons[lt.polygon_index].material_index for lt in me.loop_triangles], dtype=np.int32)

    uv_layer = me.uv_layers.active
    if uv_layer is not None:
        loop_uvs = np.array([d.uv[:] for d in uv_layer.data], dtype=np.float32)
        tri_uvs = loop_uvs[np.array([lt.loops[:] for lt in me.loop_triangles], dtype=np.int32)]
    else:
        tri_uvs = np.zeros((len(tris), 3, 2), dtype=np.float32)

    mat_sources = r21._extract_material_sources(obj, {})
    bvh = BVHTree.FromPolygons([Vector(p) for p in vg.tolist()], tris.tolist())
    return {
        "verts_godot": vg,
        "tris": tris,
        "tri_mats": tri_mats,
        "tri_uvs": tri_uvs,
        "mat_sources": mat_sources,
        "bvh": bvh,
    }


def voxelize_and_paint_raw(spec: dict[str, Any], scene_data: dict[str, Any], palette: vmc.PaletteV5) -> tuple[np.ndarray, np.ndarray, tuple[int, int, int]]:
    tw, th, td = [float(x) for x in spec["grid_whd"]]
    gw, gh, gd = round(tw / VOX), round(th / VOX), round(td / VOX)
    occ_surf = r21._voxelize_surface_sat(scene_data["verts_godot"], scene_data["tris"], (gw, gh, gd))
    occ = r21._flood_2d_slices(occ_surf)
    occ[:, 0, :] |= occ[:, 1, :]
    occ = r21._geo_clean(occ, spec["asset_id"], passes=3)

    exp = exposed_mask(occ)
    ex, ey, ez, rgb_raw = r21._sample_exposed_rgb(exp, scene_data, (gw, gh, gd))
    rgb_sm = r21._bilateral_rgb_smooth(rgb_raw, ex, ey, ez, exp, passes=4, max_rgb_dist=56.0)
    pids = palette.quantize_rgb(rgb_sm, preserve_dark_threshold=68.0)

    vox_idx = np.full((gw, gh, gd), -1, dtype=np.int16)
    vox_idx[occ] = 0
    vox_idx[ex, ey, ez] = pids
    vox_clean = r21._gauss_seidel_palette_despeckle(vox_idx, ex, ey, ez, exp, palette, max_de=26.0, passes=4)
    return occ, vox_clean, (gw, gh, gd)


# ---------------------------------------------------------------------------
# Stage 2: Architectural Hollow Shell Sculpting & Interior/Exterior Polish
# ---------------------------------------------------------------------------
def _apply_interior_wall_paint(
    occ: np.ndarray,
    paint: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    spec: dict[str, Any],
) -> None:
    """Paint inner 4 voxels of 0.24m walls with warm plaster + dark walnut wainscoting + trim,
    and clean outer 2 voxels where any old dark fake-window stain existed."""
    in_b = spec["inner_bounds_local"]
    out_b = spec["outer_wall_bounds_local"]
    x0_i, x1_i, z0_i, z1_i = in_b["x0"], in_b["x1"], in_b["z0"], in_b["z1"]
    x0_o, x1_o, z0_o, z1_o = out_b["x0"], out_b["x1"], out_b["z0"], out_b["z1"]
    y1f = spec["floor_1f_y_local"]
    y2f = spec["floor_2f_y_local"]
    y2_bot = spec["floor_2f_slab_bot"]
    eave_y = spec["eave_y_local"]

    X, Y, Z = xs[:, None, None], ys[None, :, None], zs[None, None, :]

    in_rect = (X >= x0_i - 1e-5) & (X < x1_i - 1e-5) & (Z >= z0_i - 1e-5) & (Z < z1_i - 1e-5)
    wall_box = (X >= x0_o - 1e-5) & (X < x1_o - 1e-5) & (Z >= z0_o - 1e-5) & (Z < z1_o - 1e-5) & (~in_rect)

    # First ensure entire 0.24m wall box from y=0.12 to eave_y is 100% solid
    wall_y_mask = wall_box & (Y >= y1f - 1e-5) & (Y < eave_y - 1e-5)
    occ[wall_y_mask] = True

    # Propagate exterior facade colors across newly filled outer wall voxels (outer 2 voxels = 0.08m)
    inner_4_mask = (
        (X >= x0_i - 0.16 - 1e-5)
        & (X < x1_i + 0.16 - 1e-5)
        & (Z >= z0_i - 0.16 - 1e-5)
        & (Z < z1_i + 0.16 - 1e-5)
        & (~in_rect)
    )
    outer_shell_wall = wall_y_mask & (~inner_4_mask)
    # Clean any dark ink/ember fake-window blotches inside outer wall shell -> warm plaster
    bad_outer = outer_shell_wall & np.isin(paint, [-1, PID_INK, PID_UMBER, PID_ESPRESSO])
    paint[bad_outer] = -1
    # Clean stray roof terracotta/dark specks on upper 2F wall band below eave_y
    bad_roof_speck = outer_shell_wall & (Y >= eave_y - 0.36 - 1e-5) & np.isin(
        paint, [PID_TERRA_BRIGHT, PID_TERRA_MID, PID_TERRA_DARK, PID_INK, PID_UMBER, PID_ESPRESSO]
    )
    paint[bad_roof_speck] = np.int16(PID_WALNUT)
    # Clean cutaway stubs (1F 0.12..0.44m plinth and 2F 3.08..3.40m belt/wainscot) across ALL 6 wall voxels
    # so cutaway view top-cut rims show zero raw terracotta/salmon/oak blotches!
    outer_1f_stub = outer_shell_wall & (Y >= y1f - 1e-5) & (Y < 0.44 - 1e-5)
    paint[outer_1f_stub] = np.int16(PID_CHESTNUT_DARK)
    outer_2f_stub_belt = outer_shell_wall & (Y >= y2f - 1e-5) & (Y < y2f + 0.16 - 1e-5)
    paint[outer_2f_stub_belt] = np.int16(PID_WALNUT)
    outer_2f_stub_top = outer_shell_wall & (Y >= y2f + 0.16 - 1e-5) & (Y < 3.40 - 1e-5)
    paint[outer_2f_stub_top] = np.int16(PID_PLASTER_WARM)
    # Clean top 2F plate (eave_y-0.12 .. eave_y) across FULL 0.24m wall thickness
    top_plate_mask = wall_y_mask & (Y >= eave_y - 0.12 - 1e-5)
    paint[top_plate_mask] = np.int16(PID_WALNUT)
    # Clean all 4 full 0.24m x 0.24m exterior wall corner columns so 45-degree cutaway miters show uniform walnut
    is_x_corner = (X < x0_i - 1e-5) | (X >= x1_i - 1e-5)
    is_z_corner = (Z < z0_i - 1e-5) | (Z >= z1_i - 1e-5)
    corner_col = wall_y_mask & is_x_corner & is_z_corner
    paint[corner_col & (Y < 0.44 - 1e-5)] = np.int16(PID_CHESTNUT_DARK)
    paint[corner_col & (Y >= 0.44 - 1e-5)] = np.int16(PID_WALNUT)

    # Inner 4 voxels (0.16m): crisp interior finish (never dark ink!)
    inner_wall_voxels = wall_y_mask & inner_4_mask
    # Base cream plaster
    paint[inner_wall_voxels] = np.int16(PID_PLASTER_WARM)

    # 1F Wainscoting (0.12..1.08m): base plinth + vertical walnut/chestnut panelling + chair rail
    w1_lo = inner_wall_voxels & (Y >= y1f - 1e-5) & (Y < 1.08 - 1e-5)
    # Alternating chestnut_dark / walnut planks every 0.16m
    ix_g = np.arange(occ.shape[0])[:, None, None]
    iz_g = np.arange(occ.shape[2])[None, None, :]
    plank_alt = (((ix_g // 4) + (iz_g // 4)) % 2 == 0)
    wainscot_cols = np.broadcast_to(np.where(plank_alt, PID_CHESTNUT_DARK, PID_WALNUT).astype(np.int16), occ.shape)
    paint[w1_lo] = wainscot_cols[w1_lo]
    set_box(occ, paint, xs, ys, zs, x0_o, x1_o, y1f, y1f + 0.08, z0_o, z1_o, True, PID_WALNUT, only_mask=inner_wall_voxels)
    set_box(occ, paint, xs, ys, zs, x0_o, x1_o, 1.00, 1.08, z0_o, z1_o, True, PID_WALNUT, only_mask=inner_wall_voxels)

    # 1F Top Cornice Beam (2.76..2.88m)
    set_box(occ, paint, xs, ys, zs, x0_o, x1_o, y2_bot - 0.12, y2_bot, z0_o, z1_o, True, PID_WALNUT, only_mask=inner_wall_voxels)

    # 2F Wainscoting (3.08..3.92m) + Top Beam (eave_y-0.12 .. eave_y)
    w2_lo = inner_wall_voxels & (Y >= y2f - 1e-5) & (Y < 3.92 - 1e-5)
    paint[w2_lo] = wainscot_cols[w2_lo]
    set_box(occ, paint, xs, ys, zs, x0_o, x1_o, y2f, y2f + 0.08, z0_o, z1_o, True, PID_WALNUT, only_mask=inner_wall_voxels)
    set_box(occ, paint, xs, ys, zs, x0_o, x1_o, 3.84, 3.92, z0_o, z1_o, True, PID_WALNUT, only_mask=inner_wall_voxels)
    set_box(occ, paint, xs, ys, zs, x0_o, x1_o, eave_y - 0.12, eave_y, z0_o, z1_o, True, PID_WALNUT, only_mask=inner_wall_voxels)

    # Corner vertical timber posts inside all 4 interior corners (0.12m wide)
    for cx0, cx1 in ((x0_i - 0.16, x0_i + 0.12), (x1_i - 0.12, x1_i + 0.16)):
        for cz0, cz1 in ((z0_i - 0.16, z0_i + 0.12), (z1_i - 0.12, z1_i + 0.16)):
            set_box(occ, paint, xs, ys, zs, cx0, cx1, y1f, eave_y, cz0, cz1, True, PID_WALNUT, only_mask=inner_wall_voxels)


def _carve_hollow_interior_and_open_gable(
    occ: np.ndarray,
    paint: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    spec: dict[str, Any],
) -> None:
    """Carve 1F/2F room volumes and hollow the gable attic to a 5-voxel (0.20m) watertight roof shell."""
    in_b = spec["inner_bounds_local"]
    out_b = spec["outer_wall_bounds_local"]
    x0_i, x1_i, z0_i, z1_i = in_b["x0"], in_b["x1"], in_b["z0"], in_b["z1"]
    x0_o, x1_o, z0_o, z1_o = out_b["x0"], out_b["x1"], out_b["z0"], out_b["z1"]
    y1f = spec["floor_1f_y_local"]
    eave_y = spec["eave_y_local"]

    gw, gh, gd = occ.shape
    X, Y, Z = xs[:, None, None], ys[None, :, None], zs[None, None, :]
    in_rect = (X >= x0_i - 1e-5) & (X < x1_i - 1e-5) & (Z >= z0_i - 1e-5) & (Z < z1_i - 1e-5)

    # 1. Carve 1F & 2F rooms below eave_y completely open
    carve_rooms = in_rect & (Y >= y1f - 1e-5) & (Y < eave_y - 1e-5)
    occ[carve_rooms] = False
    paint[carve_rooms] = -1

    # 2. Hollow attic inside in_rect for y >= eave_y: keep ONLY a 5-voxel (0.20m) shell beneath exterior roof air!
    #    Use iterative 6-neighbor distance transform from exterior air (~occ)
    iy_eave = int(round(eave_y / VOX))
    air = ~occ
    # Treat outside-of-roof-envelope above eave_y as air
    shell = np.zeros_like(occ)
    frontier = air.copy()
    # Pad edges of grid as air
    for step in range(5):
        p = np.pad(frontier, 1, mode="constant", constant_values=True)
        nbr = (
            p[:-2, 1:-1, 1:-1] | p[2:, 1:-1, 1:-1]
            | p[1:-1, :-2, 1:-1] | p[1:-1, 2:, 1:-1]
            | p[1:-1, 1:-1, :-2] | p[1:-1, 1:-1, 2:]
        )
        new_layer = occ & nbr & (~shell)
        shell |= new_layer
        frontier = new_layer

    # Inside in_rect & y >= eave_y: keep only shell voxels (plus gable end walls outside in_rect stay solid)
    attic_carve = in_rect & (Y >= eave_y - 1e-5) & (~shell)
    occ[attic_carve] = False
    paint[attic_carve] = -1

    # Ensure only the innermost 0.08m of gable end walls are painted warm plaster (preserving exterior half-timbering!)
    gable_inner = (
        occ
        & (Y >= eave_y - 1e-5)
        & (X >= x0_i - 1e-5) & (X < x1_i - 1e-5)
        & (((Z >= z0_i - 0.08 - 1e-5) & (Z < z0_i - 1e-5)) | ((Z >= z1_i - 1e-5) & (Z < z1_i + 0.08 - 1e-5)))
    )
    paint[gable_inner] = np.int16(PID_PLASTER_WARM)

    # Paint exposed interior attic roof underside with oak sheathing + walnut rafters every 0.96m along Z
    attic_shell_in = occ & in_rect & (Y >= eave_y - 1e-5)
    # Only repaint faces that weren't exterior roof tiles (i.e. 2..4 voxels deep or facing downward/inward)
    occ_p = np.pad(occ, 1, mode="constant", constant_values=False)
    faces_down_or_in = occ_p[1:-1, :-2, 1:-1] == False  # empty directly below!
    rafter_z = np.isin(np.round((zs - z0_i) / 0.96, 2) % 1.0, [0.0]) | (np.abs(((zs - z0_i) % 0.96) - 0.04) < 0.06)
    rafter_mask = attic_shell_in & faces_down_or_in & rafter_z[None, None, :]
    sheath_mask = attic_shell_in & faces_down_or_in & (~rafter_z[None, None, :])
    paint[sheath_mask] = np.int16(PID_OAK_MID)
    paint[rafter_mask] = np.int16(PID_WALNUT)


def _build_floors_and_stairwell_cutout(
    occ: np.ndarray,
    paint: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    spec: dict[str, Any],
) -> None:
    """Build 1F flagstone slab (0.00..0.12m) and 2F oak-plank slab (2.88..3.08m) with stairwell cutout & railing."""
    in_b = spec["inner_bounds_local"]
    out_b = spec["outer_wall_bounds_local"]
    ap_b = spec["apron_bounds_local"]
    x0_i, x1_i, z0_i, z1_i = in_b["x0"], in_b["x1"], in_b["z0"], in_b["z1"]
    x0_o, x1_o, z0_o, z1_o = out_b["x0"], out_b["x1"], out_b["z0"], out_b["z1"]
    y1f = spec["floor_1f_y_local"]
    y2_bot = spec["floor_2f_slab_bot"]
    y2f = spec["floor_2f_y_local"]
    cut = spec["stairwell_cutout_local"]

    X, Y, Z = xs[:, None, None], ys[None, :, None], zs[None, None, :]

    # 1. Clean exterior stone cobble apron (0.00..0.08m) outside outer_wall_bounds
    #    First clear any messy tall apron blobs >= 0.12m outside outer_wall_bounds (excluding stairs/balcony/awning)
    #    Keep apron crisp at 0.00..0.08m in sandstone/paver
    set_box(occ, paint, xs, ys, zs, ap_b["x0"], ap_b["x1"], 0.00, 0.08, ap_b["z0"], ap_b["z1"], True, PID_PAVER_MID)
    # Subtle stone flagstone variation on apron
    ap_mask = occ & (Y < 0.08 - 1e-5) & (~((X >= x0_o) & (X < x1_o) & (Z >= z0_o) & (Z < z1_o)))
    ix_g = np.arange(occ.shape[0])[:, None, None]
    iz_g = np.arange(occ.shape[2])[None, None, :]
    ap_tile = ((ix_g // 6) + (iz_g // 6)) % 3
    ap_cols = np.broadcast_to(np.where(ap_tile == 0, PID_PAVER_MID, np.where(ap_tile == 1, PID_SANDSTONE_WARM, PID_STONE_MID)).astype(np.int16), occ.shape)
    paint[ap_mask] = ap_cols[ap_mask]

    # 2. 1F Interior & Wall Base Floor Slab (0.00..0.12m) — grey-warm cut flagstone checkered pattern
    set_box(occ, paint, xs, ys, zs, x0_o, x1_o, 0.00, y1f, z0_o, z1_o, True, PID_PAVER_MID)
    f1_mask = occ & (Y < y1f - 1e-5) & (X >= x0_o - 1e-5) & (X < x1_o - 1e-5) & (Z >= z0_o - 1e-5) & (Z < z1_o - 1e-5)
    f1_tile = ((ix_g // 10) + (iz_g // 10)) % 3
    f1_cols = np.broadcast_to(np.where(f1_tile == 0, PID_PAVER_LIGHT, np.where(f1_tile == 1, PID_PAVER_MID, PID_STONE_MID)).astype(np.int16), occ.shape)
    paint[f1_mask] = f1_cols[f1_mask]

    # 3. 2F Floor Slab (2.88..3.08m) strictly inside inner_bounds_local MINUS stairwell_cutout_local
    set_box(occ, paint, xs, ys, zs, x0_i, x1_i, y2_bot, y2f, z0_i, z1_i, True, PID_OAK_LIGHT)
    # Carve stairwell cutout cleanly through slab (and clear above up to eave_y)
    set_box(occ, paint, xs, ys, zs, cut["x0"], cut["x1"], y2_bot, y2f + 0.04, cut["z0"], cut["z1"], False)

    # Bottom layer of 2F slab (2.88..2.96m): warm plaster ceiling + dark walnut timber joists along X
    joist_x = (np.abs(((xs - x0_i) % 1.12) - 0.56) < 0.07)
    ceil_mask = occ & (Y >= y2_bot - 1e-5) & (Y < y2_bot + 0.08 - 1e-5) & (X >= x0_i - 1e-5) & (X < x1_i - 1e-5) & (Z >= z0_i - 1e-5) & (Z < z1_i - 1e-5)
    ceil_cols = np.broadcast_to(np.where(joist_x[:, None, None], PID_WALNUT, PID_PLASTER_CREAM).astype(np.int16), occ.shape)
    paint[ceil_mask] = ceil_cols[ceil_mask]

    # Top walkable layers of 2F slab (2.96..3.08m): honey oak plank pattern
    plank_alt = ((iz_g // 5) % 2 == 0) ^ (((ix_g // 18) % 2 == 0) & ((iz_g % 5) == 0))
    oak_cols = np.broadcast_to(np.where(plank_alt, PID_OAK_LIGHT, PID_OAK_MID).astype(np.int16), occ.shape)
    top2_mask = occ & (Y >= y2_bot + 0.08 - 1e-5) & (Y < y2f - 1e-5) & (X >= x0_i - 1e-5) & (X < x1_i - 1e-5) & (Z >= z0_i - 1e-5) & (Z < z1_i - 1e-5)
    paint[top2_mask] = oak_cols[top2_mask]

    # Replace exposed white ceiling plaster along stairwell cutout perimeter with warm walnut trim,
    # and add an 0.08m walnut/oak rim trim closing the 8cm slot next to the stair handrail
    rim_x0, rim_x1 = cut["x0"] - 0.08, cut["x1"] + 0.08
    rim_z0, rim_z1 = cut["z0"] - 0.08, cut["z1"] + 0.08
    in_rim = (
        occ
        & (Y >= y2_bot - 1e-5) & (Y < y2f - 1e-5)
        & (X >= rim_x0 - 1e-5) & (X < rim_x1 - 1e-5)
        & (Z >= rim_z0 - 1e-5) & (Z < rim_z1 - 1e-5)
    )
    paint[in_rim & (Y < y2f - 0.04 - 1e-5)] = np.int16(PID_WALNUT)
    if spec["asset_id"] == "b_house_02_r23":
        set_box(occ, paint, xs, ys, zs, cut["x0"], cut["x0"] + 0.08, y2_bot, y2f - 0.04, cut["z0"], cut["z1"], True, PID_WALNUT)
        set_box(occ, paint, xs, ys, zs, cut["x0"], cut["x0"] + 0.08, y2f - 0.04, y2f, cut["z0"], cut["z1"], True, PID_OAK_MID)
    else:
        set_box(occ, paint, xs, ys, zs, cut["x0"], cut["x1"], y2_bot, y2f - 0.04, cut["z1"] - 0.08, cut["z1"], True, PID_WALNUT)
        set_box(occ, paint, xs, ys, zs, cut["x0"], cut["x1"], y2f - 0.04, y2f, cut["z1"] - 0.08, cut["z1"], True, PID_OAK_MID)

    # 4. 2F Stairwell Balustrade around open edges of stairwell_cutout_local (y=3.08..3.88m)
    #    Leave the top landing arrival edge open!
    if spec["asset_id"] == "b_house_02_r23":
        # Cutout is East (+X) side: protect West edge x in [cut.x0-0.08, cut.x0] for z in [cut.z0, cut.z1+0.08]
        # and South edge z in [cut.z1, cut.z1+0.08] for x in [cut.x0-0.08, cut.x1]
        # North edge (z=cut.z0=-1.88) is OPEN for 2F stair arrival!
        rx0, rx1 = cut["x0"] - 0.08, cut["x0"]
        rz0, rz1 = cut["z0"], cut["z1"] + 0.08
        set_box(occ, paint, xs, ys, zs, rx0, rx1, y2f, y2f + 0.12, rz0, rz1, True, PID_CHESTNUT_DARK)
        set_box(occ, paint, xs, ys, zs, rx0, rx1, y2f + 0.72, y2f + 0.80, rz0, rz1, True, PID_CHESTNUT_MID)
        pz = rz0 + 0.04
        while pz <= rz1 - 0.04:
            set_box(occ, paint, xs, ys, zs, rx0, rx1, y2f + 0.12, y2f + 0.72, pz - 0.04, pz + 0.04, True, PID_WALNUT)
            pz += 0.32
        # South rail closing the front of the cutout
        sx0, sx1 = cut["x0"] - 0.08, cut["x1"]
        sz0, sz1 = cut["z1"], cut["z1"] + 0.08
        set_box(occ, paint, xs, ys, zs, sx0, sx1, y2f, y2f + 0.12, sz0, sz1, True, PID_CHESTNUT_DARK)
        set_box(occ, paint, xs, ys, zs, sx0, sx1, y2f + 0.72, y2f + 0.80, sz0, sz1, True, PID_CHESTNUT_MID)
        px = sx0 + 0.04
        while px <= sx1 - 0.04:
            set_box(occ, paint, xs, ys, zs, px - 0.04, px + 0.04, y2f + 0.12, y2f + 0.72, sz0, sz1, True, PID_WALNUT)
            px += 0.32
        # Corner newel post
        set_box(occ, paint, xs, ys, zs, rx0, rx1, y2f, y2f + 0.88, cut["z1"], cut["z1"] + 0.08, True, PID_WALNUT)
    else:
        # b_house_04_r23: cutout is North (-Z) side, arrival is West (x=cut.x0=-2.24) -> OPEN at x=cut.x0!
        # Protect South edge z in [cut.z1, cut.z1+0.08] for x in [cut.x0, cut.x1+0.08]
        # and East edge x in [cut.x1, cut.x1+0.08] for z in [cut.z0, cut.z1+0.08]
        sx0, sx1 = cut["x0"], cut["x1"] + 0.08
        sz0, sz1 = cut["z1"], cut["z1"] + 0.08
        set_box(occ, paint, xs, ys, zs, sx0, sx1, y2f, y2f + 0.12, sz0, sz1, True, PID_CHESTNUT_DARK)
        set_box(occ, paint, xs, ys, zs, sx0, sx1, y2f + 0.72, y2f + 0.80, sz0, sz1, True, PID_CHESTNUT_MID)
        px = sx0 + 0.04
        while px <= sx1 - 0.04:
            set_box(occ, paint, xs, ys, zs, px - 0.04, px + 0.04, y2f + 0.12, y2f + 0.72, sz0, sz1, True, PID_WALNUT)
            px += 0.32
        ex0, ex1 = cut["x1"], cut["x1"] + 0.08
        ez0, ez1 = cut["z0"], cut["z1"] + 0.08
        set_box(occ, paint, xs, ys, zs, ex0, ex1, y2f, y2f + 0.12, ez0, ez1, True, PID_CHESTNUT_DARK)
        set_box(occ, paint, xs, ys, zs, ex0, ex1, y2f + 0.72, y2f + 0.80, ez0, ez1, True, PID_CHESTNUT_MID)
        pz = ez0 + 0.04
        while pz <= ez1 - 0.04:
            set_box(occ, paint, xs, ys, zs, ex0, ex1, y2f + 0.12, y2f + 0.72, pz - 0.04, pz + 0.04, True, PID_WALNUT)
            pz += 0.32
        set_box(occ, paint, xs, ys, zs, ex0, ex1, y2f, y2f + 0.88, sz0, sz1, True, PID_WALNUT)


def _carve_doors_and_windows(
    occ: np.ndarray,
    paint: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    spec: dict[str, Any],
) -> None:
    """Cut all doors and windows ALL THE WAY through the 0.24m walls + outer trim,
    add crisp walnut frames, and add thin 0.04m cross mullions on windows."""
    in_b = spec["inner_bounds_local"]
    out_b = spec["outer_wall_bounds_local"]
    x0_i, x1_i, z0_i, z1_i = in_b["x0"], in_b["x1"], in_b["z0"], in_b["z1"]
    x0_o, x1_o, z0_o, z1_o = out_b["x0"], out_b["x1"], out_b["z0"], out_b["z1"]

    # 1. Doors (+Z front wall)
    for d in spec["doors"]:
        xc = float(d["x_center"])
        hw = float(d["width_m"]) * 0.5
        y0, y1 = float(d["y0"]), float(d["y1"])
        # Cut through wall + outer facade overhang up to +0.36m past outer_wall (still clear of balcony outer rail!)
        z_lo = z1_i - 0.12
        z_hi = z1_o + 0.36
        # Frame (0.08m jambs & lintel) in outer wall thickness [z1_i, z1_o+0.04]
        fz0, fz1 = z1_i, z1_o + 0.04
        set_box(occ, paint, xs, ys, zs, xc - hw - 0.08, xc - hw, y0, y1 + 0.08, fz0, fz1, True, PID_WALNUT)
        set_box(occ, paint, xs, ys, zs, xc + hw, xc + hw + 0.08, y0, y1 + 0.08, fz0, fz1, True, PID_WALNUT)
        set_box(occ, paint, xs, ys, zs, xc - hw - 0.08, xc + hw + 0.08, y1, y1 + 0.08, fz0, fz1, True, PID_CHESTNUT_DARK)
        # Cut net opening 100% air!
        set_box(occ, paint, xs, ys, zs, xc - hw, xc + hw, y0, y1, z_lo, z_hi, False)

    # Flush front 1F doorstep ramp (0.00 -> 0.12m, z outward 0.32m)
    d1 = spec["doors"][0]
    xc = float(d1["x_center"])
    hw = float(d1["width_m"]) * 0.5 + 0.12
    # Clear any protruding threshold blobs above ramp slope
    set_box(occ, paint, xs, ys, zs, xc - hw, xc + hw, 0.12, d1["y1"], z1_o, z1_o + 0.40, False)
    # 3 crisp stone threshold steps from z1_o+0.32 -> z1_o (0.04 -> 0.08 -> 0.12m)
    set_box(occ, paint, xs, ys, zs, xc - hw, xc + hw, 0.00, 0.04, z1_o + 0.20, z1_o + 0.32, True, PID_PAVER_MID)
    set_box(occ, paint, xs, ys, zs, xc - hw, xc + hw, 0.00, 0.08, z1_o + 0.10, z1_o + 0.20, True, PID_PAVER_LIGHT)
    set_box(occ, paint, xs, ys, zs, xc - hw, xc + hw, 0.00, 0.12, z1_o, z1_o + 0.10, True, PID_PAVER_LIGHT)

    # 2. See-through Windows (+Z, -Z, -X, +X)
    for w in spec["windows"]:
        side = w["side"]
        uc = float(w["u_center"])
        hw = float(w["width_m"]) * 0.5
        y0, y1 = float(w["y0"]), float(w["y1"])
        ym = round(0.5 * (y0 + y1) / VOX) * VOX
        um = round(uc / VOX) * VOX

        if side == "+Z":
            cz0, cz1 = z1_i - 0.12, z1_o + 0.36
            fz0, fz1 = z1_i, z1_o + 0.04
            mz0, mz1 = z1_i + 0.08, z1_i + 0.16  # 0.08m deep mullion inside wall midplane
            # Outer 0.08m walnut frame
            set_box(occ, paint, xs, ys, zs, uc - hw - 0.08, uc + hw + 0.08, y0 - 0.08, y1 + 0.08, fz0, fz1, True, PID_WALNUT)
            # Clear pass-through aperture
            set_box(occ, paint, xs, ys, zs, uc - hw, uc + hw, y0, y1, cz0, cz1, False)
            # Thin 0.04m cross mullion
            set_box(occ, paint, xs, ys, zs, um - 0.02, um + 0.02, y0, y1, mz0, mz1, True, PID_WALNUT)
            set_box(occ, paint, xs, ys, zs, uc - hw, uc + hw, ym - 0.02, ym + 0.02, mz0, mz1, True, PID_WALNUT)
        elif side == "-Z":
            cz0, cz1 = z0_o - 0.36, z0_i + 0.12
            fz0, fz1 = z0_o - 0.04, z0_i
            mz0, mz1 = z0_i - 0.16, z0_i - 0.08
            set_box(occ, paint, xs, ys, zs, uc - hw - 0.08, uc + hw + 0.08, y0 - 0.08, y1 + 0.08, fz0, fz1, True, PID_WALNUT)
            set_box(occ, paint, xs, ys, zs, uc - hw, uc + hw, y0, y1, cz0, cz1, False)
            set_box(occ, paint, xs, ys, zs, um - 0.02, um + 0.02, y0, y1, mz0, mz1, True, PID_WALNUT)
            set_box(occ, paint, xs, ys, zs, uc - hw, uc + hw, ym - 0.02, ym + 0.02, mz0, mz1, True, PID_WALNUT)
        elif side == "+X":
            cx0, cx1 = x1_i - 0.12, x1_o + 0.36
            fx0, fx1 = x1_i, x1_o + 0.04
            mx0, mx1 = x1_i + 0.08, x1_i + 0.16
            set_box(occ, paint, xs, ys, zs, fx0, fx1, y0 - 0.08, y1 + 0.08, uc - hw - 0.08, uc + hw + 0.08, True, PID_WALNUT)
            set_box(occ, paint, xs, ys, zs, cx0, cx1, y0, y1, uc - hw, uc + hw, False)
            set_box(occ, paint, xs, ys, zs, mx0, mx1, y0, y1, um - 0.02, um + 0.02, True, PID_WALNUT)
            set_box(occ, paint, xs, ys, zs, mx0, mx1, ym - 0.02, ym + 0.02, uc - hw, uc + hw, True, PID_WALNUT)
        elif side == "-X":
            cx0, cx1 = x0_o - 0.36, x0_i + 0.12
            fx0, fx1 = x0_o - 0.04, x0_i
            mx0, mx1 = x0_i - 0.16, x0_i - 0.08
            set_box(occ, paint, xs, ys, zs, fx0, fx1, y0 - 0.08, y1 + 0.08, uc - hw - 0.08, uc + hw + 0.08, True, PID_WALNUT)
            set_box(occ, paint, xs, ys, zs, cx0, cx1, y0, y1, uc - hw, uc + hw, False)
            set_box(occ, paint, xs, ys, zs, mx0, mx1, y0, y1, um - 0.02, um + 0.02, True, PID_WALNUT)
            set_box(occ, paint, xs, ys, zs, mx0, mx1, ym - 0.02, ym + 0.02, uc - hw, uc + hw, True, PID_WALNUT)


def _build_interior_stair(
    occ: np.ndarray,
    paint: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    spec: dict[str, Any],
) -> np.ndarray:
    """Build crisp open-stringer oak interior staircase and return boolean mask of stair voxels."""
    st = spec["interior_stair"]
    n_steps = int(st["n_steps"])
    y0, y1 = float(st["y0"]), float(st["y1"])
    stair_mask = np.zeros_like(occ)

    def add_stair_box(bx0: float, bx1: float, by0: float, by1: float, bz0: float, bz1: float, pid: int) -> None:
        mx = (xs >= bx0 - 1e-5) & (xs < bx1 - 1e-5)
        my = (ys >= by0 - 1e-5) & (ys < by1 - 1e-5)
        mz = (zs >= bz0 - 1e-5) & (zs < bz1 - 1e-5)
        if not (np.any(mx) and np.any(my) and np.any(mz)):
            return
        occ[np.ix_(mx, my, mz)] = True
        paint[np.ix_(mx, my, mz)] = np.int16(pid)
        stair_mask[np.ix_(mx, my, mz)] = True

    if st["axis"] == "Z":
        x0, x1 = float(st["x0"]), float(st["x1"])
        z_s, z_e = float(st["z_start"]), float(st["z_end"])
        dz = (z_s - z_e) / n_steps
        for i in range(n_steps):
            sz1 = z_s - i * dz
            sz0 = z_s - (i + 1) * dz
            sy_top = min(y1, round((y0 + (i + 1) * (y1 - y0) / n_steps) / VOX) * VOX)
            sy_str = max(y0, sy_top - 0.16)
            # Walnut carriage stringers along left & right edges + solid step core
            add_stair_box(x0, x1, sy_str, max(sy_str, sy_top - 0.08), sz0, sz1, PID_WALNUT)
            # Honey oak tread top
            tread_pid = PID_OAK_LIGHT if (i % 2 == 0) else PID_OAK_MID
            add_stair_box(x0, x1, max(y0, sy_top - 0.08), sy_top, sz0, sz1, tread_pid)
            # Inner sloped oak handrail & balusters on -X edge [x0, x0+0.08]
            add_stair_box(x0, x0 + 0.08, sy_top + 0.68, sy_top + 0.76, sz0, sz1, PID_CHESTNUT_MID)
            if i % 2 == 0 or i == n_steps - 1:
                add_stair_box(x0, x0 + 0.08, sy_top, sy_top + 0.68, sz0 + 0.06, sz0 + 0.14, PID_WALNUT)
        # Support newel posts at bottom (front) & mid-span
        add_stair_box(x0, x0 + 0.08, y0, y0 + 0.96, z_s - 0.12, z_s, PID_WALNUT)
        add_stair_box(x0, x0 + 0.08, y0, y0 + 1.60, 0.5 * (z_s + z_e) - 0.06, 0.5 * (z_s + z_e) + 0.06, PID_CHESTNUT_DARK)
    else:
        z0, z1 = float(st["z0"]), float(st["z1"])
        x_s, x_e = float(st["x_start"]), float(st["x_end"])
        dx = (x_s - x_e) / n_steps
        for i in range(n_steps):
            sx1 = x_s - i * dx
            sx0 = x_s - (i + 1) * dx
            sy_top = min(y1, round((y0 + (i + 1) * (y1 - y0) / n_steps) / VOX) * VOX)
            sy_str = max(y0, sy_top - 0.16)
            add_stair_box(sx0, sx1, sy_str, max(sy_str, sy_top - 0.08), z0, z1, PID_WALNUT)
            tread_pid = PID_OAK_LIGHT if (i % 2 == 0) else PID_OAK_MID
            add_stair_box(sx0, sx1, max(y0, sy_top - 0.08), sy_top, z0, z1, tread_pid)
            # Inner sloped oak handrail & balusters on +Z edge [z1-0.08, z1]
            add_stair_box(sx0, sx1, sy_top + 0.68, sy_top + 0.76, z1 - 0.08, z1, PID_CHESTNUT_MID)
            if i % 2 == 0 or i == n_steps - 1:
                add_stair_box(sx0 + 0.06, sx0 + 0.14, sy_top, sy_top + 0.68, z1 - 0.08, z1, PID_WALNUT)
        add_stair_box(x_s - 0.12, x_s, y0, y0 + 0.96, z1 - 0.08, z1, PID_WALNUT)
        add_stair_box(0.5 * (x_s + x_e) - 0.06, 0.5 * (x_s + x_e) + 0.06, y0, y0 + 1.60, z1 - 0.08, z1, PID_CHESTNUT_DARK)

    return stair_mask


def _polish_exterior_house_02(
    occ: np.ndarray,
    paint: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    spec: dict[str, Any],
) -> np.ndarray:
    """Remove dead -X stair, trim excess apron, and sculpt crisp walkable 2F front balcony on b_house_02_r23.
    Returns boolean mask for exterior_stair_balcony.glb."""
    out_b = spec["outer_wall_bounds_local"]
    ap_b = spec["apron_bounds_local"]
    y1f = spec["floor_1f_y_local"]
    y2_bot = spec["floor_2f_slab_bot"]
    y2f = spec["floor_2f_y_local"]
    eave_y = spec["eave_y_local"]

    # 1. Remove dead -X decorative stair cleanly flush to out_b["x0"] on 1F (keep 2F jetty above 2.88m!),
    #    clear stray apron blobs >= 0.08m, and back/front raw facade crust outside outer_wall_bounds
    set_box(occ, paint, xs, ys, zs, -9.0, out_b["x0"], 0.08, 2.88, -9.0, 9.0, False)
    set_box(occ, paint, xs, ys, zs, out_b["x1"] + 0.12, 9.0, 0.08, 5.04, -9.0, 9.0, False)
    set_box(occ, paint, xs, ys, zs, -9.0, 9.0, 0.08, 5.04, -9.0, out_b["z0"] - 0.12, False)
    set_box(occ, paint, xs, ys, zs, -9.0, 9.0, 0.08, 2.52, out_b["z1"], 9.0, False)
    set_box(occ, paint, xs, ys, zs, -9.0, out_b["x0"] - 0.12, 2.88, 5.04, -9.0, 9.0, False)
    set_box(occ, paint, xs, ys, zs, -9.0, ap_b["x0"], 0.00, 9.0, -9.0, 9.0, False)
    set_box(occ, paint, xs, ys, zs, ap_b["x1"], 9.0, 0.00, 9.0, -9.0, 9.0, False)
    set_box(occ, paint, xs, ys, zs, -9.0, 9.0, 0.00, 9.0, -9.0, ap_b["z0"], False)
    set_box(occ, paint, xs, ys, zs, -9.0, 9.0, 0.00, 9.0, ap_b["z1"], 9.0, False)

    # Clear messy raw balcony & ragged shutter/flower crust flush at +Z before rebuilding crisp balcony & shutters
    # Preserve roof overhang above y=5.32m!
    set_box(occ, paint, xs, ys, zs, -3.72, 3.72, 2.40, 5.32, out_b["z1"], 4.20, False)

    ext_mask = np.zeros_like(occ)

    def add_ext(bx0: float, bx1: float, by0: float, by1: float, bz0: float, bz1: float, pid: int) -> None:
        mx = (xs >= bx0 - 1e-5) & (xs < bx1 - 1e-5)
        my = (ys >= by0 - 1e-5) & (ys < by1 - 1e-5)
        mz = (zs >= bz0 - 1e-5) & (zs < bz1 - 1e-5)
        if not (np.any(mx) and np.any(my) and np.any(mz)):
            return
        occ[np.ix_(mx, my, mz)] = True
        paint[np.ix_(mx, my, mz)] = np.int16(pid)
        ext_mask[np.ix_(mx, my, mz)] = True

    # 2. Walkable 2F front balcony deck (y = 2.88..3.08m, z = 2.92..3.80 -> 0.88m clear depth >= 0.76m!)
    bx0, bx1 = -3.40, 3.40
    bz0, bz1 = out_b["z1"], 3.80
    add_ext(bx0, bx1, y2_bot, y2f - 0.04, bz0, bz1, PID_CHESTNUT_DARK)
    add_ext(bx0, bx1, y2f - 0.04, y2f, bz0, bz1, PID_OAK_MID)

    # Support corbel brackets underneath balcony
    for cx in (-3.20, -1.60, 0.00, 1.60, 3.20):
        add_ext(cx - 0.08, cx + 0.08, y2_bot - 0.32, y2_bot, bz0, bz1 - 0.16, PID_WALNUT)

    # Perimeter railings (y = 3.08..3.88m)
    # Front rail z in [3.80, 3.92]
    add_ext(bx0 - 0.12, bx1 + 0.12, y2_bot, y2f + 0.16, bz1, bz1 + 0.12, PID_CHESTNUT_DARK)
    add_ext(bx0 - 0.12, bx1 + 0.12, y2f + 0.68, y2f + 0.80, bz1, bz1 + 0.12, PID_CHESTNUT_MID)
    px = bx0 - 0.08
    while px <= bx1 + 0.04:
        add_ext(px - 0.04, px + 0.04, y2f + 0.16, y2f + 0.68, bz1, bz1 + 0.12, PID_WALNUT)
        px += 0.36
    # Left & Right side rails
    for rx0, rx1 in ((bx0 - 0.12, bx0), (bx1, bx1 + 0.12)):
        add_ext(rx0, rx1, y2_bot, y2f + 0.16, bz0, bz1 + 0.12, PID_CHESTNUT_DARK)
        add_ext(rx0, rx1, y2f + 0.68, y2f + 0.80, bz0, bz1 + 0.12, PID_CHESTNUT_MID)
        pz = bz0 + 0.16
        while pz <= bz1:
            add_ext(rx0, rx1, y2f + 0.16, y2f + 0.68, pz - 0.04, pz + 0.04, PID_WALNUT)
            pz += 0.36

    # Preserve charming exterior flower boxes mounted on OUTSIDE of front balcony rail (z in [3.92, 4.08])
    for fx0, fx1 in ((-2.68, -1.24), (1.24, 2.68)):
        add_ext(fx0, fx1, y2f + 0.44, y2f + 0.68, bz1 + 0.12, bz1 + 0.24, PID_CHESTNUT_DARK)
        add_ext(fx0 + 0.04, fx1 - 0.04, y2f + 0.68, y2f + 0.76, bz1 + 0.12, bz1 + 0.24, PID_LEAF_FOREST)
        fx = fx0 + 0.12
        idx_f = 0
        while fx <= fx1 - 0.12:
            fcol = PID_FLOWER_PINK if (idx_f % 2 == 0) else PID_SUNFLOWER_YELLOW
            add_ext(fx - 0.04, fx + 0.04, y2f + 0.76, y2f + 0.84, bz1 + 0.14, bz1 + 0.22, fcol)
            fx += 0.24
            idx_f += 1

    # Also keep exterior window sill flower boxes under 2F East & West windows cleanly in ext_mask or wall_2f
    # Keep them strictly outside walls below window sills (y=3.64..3.84) in wall_2f_* by not adding to ext_mask
    for zc in (-1.36, 1.52):
        set_box(occ, paint, xs, ys, zs, out_b["x1"] + 0.04, out_b["x1"] + 0.16, 3.64, 3.80, zc - 0.48, zc + 0.48, True, PID_CHESTNUT_DARK)
        set_box(occ, paint, xs, ys, zs, out_b["x1"] + 0.04, out_b["x1"] + 0.16, 3.80, 3.88, zc - 0.44, zc + 0.44, True, PID_LEAF_FOREST)
    for zc in (-1.36, 1.00):
        set_box(occ, paint, xs, ys, zs, out_b["x0"] - 0.16, out_b["x0"] - 0.04, 3.64, 3.80, zc - 0.48, zc + 0.48, True, PID_CHESTNUT_DARK)
        set_box(occ, paint, xs, ys, zs, out_b["x0"] - 0.16, out_b["x0"] - 0.04, 3.80, 3.88, zc - 0.44, zc + 0.44, True, PID_LEAF_FOREST)

    # Rebuild crisp exterior paneled shutters flanking 2F front windows (completely clear of 0.08m window frames!)
    # Stay in wall_2f_south (not ext_mask) so 2F front shutters belong to the 2F South wall part
    for uc in (-1.96, 1.96):
        for sx0, sx1 in ((uc - 0.96, uc - 0.60), (uc + 0.60, uc + 0.96)):
            set_box(occ, paint, xs, ys, zs, sx0, sx1, 3.88, 5.00, out_b["z1"], out_b["z1"] + 0.04, True, PID_CHESTNUT_DARK)
            set_box(occ, paint, xs, ys, zs, sx0 + 0.04, sx1 - 0.04, 3.96, 4.92, out_b["z1"], out_b["z1"] + 0.04, True, PID_CHESTNUT_MID)
            set_box(occ, paint, xs, ys, zs, sx0, sx1, 4.40, 4.48, out_b["z1"], out_b["z1"] + 0.04, True, PID_WALNUT)

    return ext_mask


def _polish_exterior_house_04(
    occ: np.ndarray,
    paint: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    spec: dict[str, Any],
) -> tuple[np.ndarray, np.ndarray]:
    """Clean awning ground stain, rebuild right exterior stair + rear landing + wrap-around 2F balcony,
    and ensure >=1.96m headroom on all 4 sides. Returns (ext_stair_mask, ext_balcony_mask)."""
    out_b = spec["outer_wall_bounds_local"]
    y1f = spec["floor_1f_y_local"]
    y2_bot = spec["floor_2f_slab_bot"]
    y2f = spec["floor_2f_y_local"]

    # 1. Clean red-and-white awning ground projection stain off ground apron (y < 0.24m)
    X, Y, Z = xs[:, None, None], ys[None, :, None], zs[None, None, :]
    stain_floor = occ & (Y < 0.24 - 1e-5) & (Z >= out_b["z1"] - 1e-5) & np.isin(paint, [PID_CRIMSON_RIBBON, PID_TERRA_BRIGHT, PID_TERRA_MID, PID_TERRA_DARK, 4, 5, 6, 7, 8])
    paint[stain_floor] = np.int16(PID_PAVER_MID)
    # Clean stray awning drips hanging below y=2.44m in front of 1F door/windows
    set_box(occ, paint, xs, ys, zs, out_b["x0"], out_b["x1"], 0.12, 2.44, out_b["z1"] + 0.08, 3.72, False)

    # 2. Trim overhanging roof eave tips outside main walls below y=5.04m (guarantees >= 1.96m headroom above y=3.08m!)
    set_box(occ, paint, xs, ys, zs, out_b["x1"] + 0.04, 4.30, 3.88, 5.04, -3.70, 3.70, False)
    set_box(occ, paint, xs, ys, zs, -4.30, out_b["x0"] - 0.04, 3.88, 5.04, -3.70, 3.70, False)
    set_box(occ, paint, xs, ys, zs, -4.30, 4.30, 3.88, 5.04, -3.70, out_b["z0"] - 0.04, False)
    set_box(occ, paint, xs, ys, zs, -4.30, 4.30, 3.88, 5.04, out_b["z1"] + 0.04, 3.70, False)

    # 3. Clear ALL old raw exterior blobs outside outer_wall_bounds in [0.08, 5.04m) BEFORE rebuilding crisp stair & balcony,
    #    while preserving ONLY the iconic +Z red-and-white awning at y in [2.44, 2.88m]!
    set_box(occ, paint, xs, ys, zs, out_b["x1"], 9.0, 0.08, 5.04, -9.0, 9.0, False)     # right side (+X)
    set_box(occ, paint, xs, ys, zs, -9.0, 9.0, 0.08, 5.04, -9.0, out_b["z0"], False)    # back (-Z)
    set_box(occ, paint, xs, ys, zs, -9.0, out_b["x0"], 0.08, 5.04, -9.0, 9.0, False)    # left (-X)
    # Front (+Z): keep awning band [2.44, 2.88) intact; clear below 2.44 and above 2.88 outside wall
    set_box(occ, paint, xs, ys, zs, -9.0, 9.0, 0.08, 2.44, out_b["z1"], 9.0, False)
    set_box(occ, paint, xs, ys, zs, -9.0, 9.0, 2.88, 5.04, out_b["z1"], 9.0, False)
    # Clean any dark blotch around 2F front right window on +Z wall, and old stair scar on 1F East (+X) plaster
    front2_stain = (
        occ
        & (Z >= out_b["z1"] - 0.12 - 1e-5) & (Z < out_b["z1"] + 0.12 - 1e-5)
        & (Y >= 3.20 - 1e-5) & (Y < 5.44 - 1e-5)
        & (X >= -0.80 - 1e-5) & (X < out_b["x1"] - 0.12 - 1e-5)
        & np.isin(paint, [PID_INK, PID_UMBER, PID_ESPRESSO, PID_DIRT_SHADOW])
    )
    paint[front2_stain] = np.int16(PID_PLASTER_WARM)
    east1_scar = (
        occ
        & (X >= out_b["x1"] - 0.08 - 1e-5) & (X < out_b["x1"] + 0.04 - 1e-5)
        & (Y >= 0.44 - 1e-5) & (Y < 2.64 - 1e-5)
        & (Z >= out_b["z0"] + 0.24 - 1e-5) & (Z < out_b["z1"] - 0.24 - 1e-5)
    )
    paint[east1_scar] = np.int16(PID_PLASTER_WARM)

    stair_mask = np.zeros_like(occ)
    balc_mask = np.zeros_like(occ)

    def add_to(mask: np.ndarray, bx0: float, bx1: float, by0: float, by1: float, bz0: float, bz1: float, pid: int) -> None:
        mx = (xs >= bx0 - 1e-5) & (xs < bx1 - 1e-5)
        my = (ys >= by0 - 1e-5) & (ys < by1 - 1e-5)
        mz = (zs >= bz0 - 1e-5) & (zs < bz1 - 1e-5)
        if not (np.any(mx) and np.any(my) and np.any(mz)):
            return
        occ[np.ix_(mx, my, mz)] = True
        paint[np.ix_(mx, my, mz)] = np.int16(pid)
        mask[np.ix_(mx, my, mz)] = True

    # --- EXTERIOR STAIR (right_pX: x in [3.08, 4.04] clear 0.96m + outer rail [4.04, 4.16]) ---
    # Entry apron ramp y=0.00 -> 0.24 over z=[2.64 -> 2.28]
    add_to(stair_mask, 3.08, 4.04, 0.00, 0.12, 2.44, 2.64, PID_PAVER_MID)
    add_to(stair_mask, 3.08, 4.04, 0.00, 0.24, 2.28, 2.44, PID_OAK_MID)
    add_to(stair_mask, 4.04, 4.16, 0.08, 1.12, 2.24, 2.44, PID_CHESTNUT_DARK)  # foot rail post

    n_steps = 14
    z_s, z_e = 2.28, -1.64
    y_s, y_e = 0.24, 2.48
    dz = (z_s - z_e) / n_steps
    for i in range(n_steps):
        sz1 = z_s - i * dz
        sz0 = z_s - (i + 1) * dz
        sy = min(y_e, round((y_s + (i + 1) * (y_e - y_s) / n_steps) / VOX) * VOX)
        if sy > 0.44:
            add_to(stair_mask, 3.08, 3.96, 0.08, max(0.08, sy - 0.16), sz0, sz1, PID_OAK_LIGHT)
        add_to(stair_mask, 3.08, 4.04, max(0.08, sy - 0.20), max(0.08, sy - 0.08), sz0, sz1, PID_CHESTNUT_DARK)
        add_to(stair_mask, 3.08, 4.04, max(0.08, sy - 0.08), sy, sz0, sz1, PID_OAK_MID)
        # Outer sloped rail [4.04, 4.16]
        add_to(stair_mask, 4.04, 4.16, max(0.08, sy - 0.20), sy + 0.04, sz0, sz1, PID_CHESTNUT_DARK)
        add_to(stair_mask, 4.04, 4.16, sy + 0.68, sy + 0.80, sz0, sz1, PID_CHESTNUT_MID)
        if i % 2 == 0 or i == n_steps - 1:
            add_to(stair_mask, 4.04, 4.16, sy + 0.04, sy + 0.68, sz0 + 0.08, sz0 + 0.16, PID_WALNUT)
        if i in (4, 9, 13):
            add_to(stair_mask, 4.00, 4.16, 0.08, sy, sz0, sz0 + 0.12, PID_CHESTNUT_DARK)

    # Rear-right landing (y = 2.48m, x in [2.28, 4.04], z in [-3.56, -1.64])
    add_to(stair_mask, 2.28, 4.04, 2.28, 2.48, -3.56, -1.64, PID_OAK_MID)
    # Landing right outer rail [4.04, 4.16], z in [-3.68, -1.64]
    add_to(stair_mask, 4.04, 4.16, 2.28, 2.60, -3.68, -1.64, PID_CHESTNUT_DARK)
    add_to(stair_mask, 4.04, 4.16, 3.16, 3.28, -3.68, -1.64, PID_CHESTNUT_MID)
    for pz in (-3.60, -3.12, -2.64, -2.16, -1.68):
        add_to(stair_mask, 4.04, 4.16, 2.60, 3.16, pz - 0.04, pz + 0.04, PID_WALNUT)
    # Landing back outer rail [2.28, 4.16], z in [-3.68, -3.56]
    add_to(stair_mask, 2.28, 4.16, 2.28, 2.60, -3.68, -3.56, PID_CHESTNUT_DARK)
    add_to(stair_mask, 2.28, 4.16, 3.16, 3.28, -3.68, -3.56, PID_CHESTNUT_MID)
    for px in (2.36, 2.84, 3.36, 3.88, 4.08):
        add_to(stair_mask, px - 0.04, px + 0.04, 2.60, 3.16, -3.68, -3.56, PID_WALNUT)
    # Support columns under landing down to ground plinth y=0.08m
    for (px, pz) in ((4.00, -3.56), (4.00, -1.72), (2.36, -3.56)):
        add_to(stair_mask, px - 0.08, px + 0.08, 0.08, 2.28, pz - 0.08, pz + 0.08, PID_CHESTNUT_DARK)

    # 3 wide steps from landing (y=2.48) -> back (-Z) 2F balcony (y=3.08, z in [-3.56, -2.60])
    for sx0, sx1, sy in ((2.04, 2.28, 2.68), (1.80, 2.04, 2.88), (1.56, 1.80, 3.08)):
        add_to(stair_mask, sx0, sx1, 2.28, sy, -3.56, -2.60, PID_OAK_MID)
        add_to(stair_mask, sx0, sx1, 2.28, sy + 0.12, -3.68, -3.56, PID_CHESTNUT_DARK)
        add_to(stair_mask, sx0, sx1, sy + 0.68, sy + 0.80, -3.68, -3.56, PID_CHESTNUT_MID)
        add_to(stair_mask, sx0 + 0.08, sx0 + 0.16, sy + 0.12, sy + 0.68, -3.68, -3.56, PID_WALNUT)

    # 3 wide steps from landing (y=2.48) -> right (+X) 2F balcony (y=3.08, x in [2.28, 3.00])
    for sz0, sz1, sy in ((-1.64, -1.40, 2.68), (-1.40, -1.16, 2.88), (-1.16, -0.92, 3.08)):
        add_to(stair_mask, 2.28, 3.00, 2.28, sy, sz0, sz1, PID_OAK_MID)

    # --- WRAP-AROUND 2F BALCONY (y = 2.88..3.08m, rails 3.08..3.88m) ---
    # Back (-Z): x in [-4.12, 1.56], z in [-3.56, -2.60] (0.96m clear!)
    add_to(balc_mask, -4.12, 1.56, y2_bot, y2f, -3.56, -2.60, PID_OAK_MID)
    # Left (-X): x in [-4.12, -3.40], z in [-3.56, 3.28] (0.72m clear!)
    add_to(balc_mask, -4.12, -3.40, y2_bot, y2f, -3.56, 3.28, PID_OAK_MID)
    # Front (+Z): x in [-4.12, 3.00], z in [2.44, 3.28] (0.84m clear!)
    add_to(balc_mask, -4.12, 3.00, y2_bot, y2f, 2.44, 3.28, PID_OAK_MID)
    # Right (+X): x in [2.28, 3.00], z in [-0.92, 3.28] (0.72m clear!)
    add_to(balc_mask, 2.28, 3.00, y2_bot, y2f, -0.92, 3.28, PID_OAK_MID)

    # Perimeter guardrails
    def rail_x(rx0: float, rx1: float, rz0: float, rz1: float) -> None:
        add_to(balc_mask, rx0, rx1, y2_bot, y2f + 0.12, rz0, rz1, PID_CHESTNUT_DARK)
        add_to(balc_mask, rx0, rx1, y2f + 0.68, y2f + 0.80, rz0, rz1, PID_CHESTNUT_MID)
        px = rx0 + 0.08
        while px <= rx1 - 0.04:
            add_to(balc_mask, px - 0.04, px + 0.04, y2f + 0.12, y2f + 0.68, rz0, rz1, PID_WALNUT)
            px += 0.36

    def rail_z(rx0: float, rx1: float, rz0: float, rz1: float) -> None:
        add_to(balc_mask, rx0, rx1, y2_bot, y2f + 0.12, rz0, rz1, PID_CHESTNUT_DARK)
        add_to(balc_mask, rx0, rx1, y2f + 0.68, y2f + 0.80, rz0, rz1, PID_CHESTNUT_MID)
        pz = rz0 + 0.08
        while pz <= rz1 - 0.04:
            add_to(balc_mask, rx0, rx1, y2f + 0.12, y2f + 0.68, pz - 0.04, pz + 0.04, PID_WALNUT)
            pz += 0.36

    rail_x(-4.20, 1.56, -3.68, -3.56)   # back outer rail
    rail_z(-4.20, -4.12, -3.68, 3.40)   # left outer rail
    rail_x(-4.20, 3.08, 3.28, 3.40)     # front outer rail
    rail_z(3.00, 3.08, -0.92, 3.40)     # right divider rail separating right balcony from stair

    # Support corbels under balconies + rear-left corner timber post down to y=0.08m
    for bx in (-3.60, -2.00, -0.40, 1.00):
        add_to(balc_mask, bx - 0.08, bx + 0.08, y2_bot - 0.28, y2_bot, -3.20, -2.60, PID_CHESTNUT_DARK)
    for bx in (-3.60, -2.00, -0.40, 1.00, 2.40):
        add_to(balc_mask, bx - 0.08, bx + 0.08, y2_bot - 0.24, y2_bot, 2.44, 3.04, PID_CHESTNUT_DARK)
    for bz in (-2.00, 0.00, 1.80):
        add_to(balc_mask, -3.96, -3.40, y2_bot - 0.28, y2_bot, bz - 0.08, bz + 0.08, PID_CHESTNUT_DARK)
    # Corner support columns (ground plinth y=0.08 -> balcony slab bottom)
    add_to(balc_mask, -4.16, -4.00, 0.08, y2_bot, -3.64, -3.48, PID_CHESTNUT_DARK)
    add_to(balc_mask, -4.16, -4.00, 0.08, y2_bot, 3.16, 3.32, PID_CHESTNUT_DARK)

    return stair_mask, balc_mask


# ---------------------------------------------------------------------------
# Stage 3: Strictly Disjoint Multi-Part Partitioning
# ---------------------------------------------------------------------------
def partition_building_voxels(
    occ: np.ndarray,
    vox_full: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    spec: dict[str, Any],
    interior_stair_mask: np.ndarray,
    ext_masks: dict[str, np.ndarray],
) -> dict[str, np.ndarray]:
    """Assign EVERY occupied voxel to EXACTLY ONE named part (sum(parts) == union)."""
    in_b = spec["inner_bounds_local"]
    x0_i, x1_i, z0_i, z1_i = in_b["x0"], in_b["x1"], in_b["z0"], in_b["z1"]
    y1f = spec["floor_1f_y_local"]
    y2_bot = spec["floor_2f_slab_bot"]
    y2f = spec["floor_2f_y_local"]
    eave_y = spec["eave_y_local"]

    X, Y, Z = xs[:, None, None], ys[None, :, None], zs[None, None, :]
    in_rect = (X >= x0_i - 1e-5) & (X < x1_i - 1e-5) & (Z >= z0_i - 1e-5) & (Z < z1_i - 1e-5)

    # 45-degree corner miter offsets from inner_bounds rectangle (robust even if voxel center lies on boundary)
    ox = np.where(X >= x1_i - 1e-5, (X - x1_i) + 1e-4, np.where(X < x0_i - 1e-5, (X - x0_i) - 1e-4, 0.0))
    oz = np.where(Z >= z1_i - 1e-5, (Z - z1_i) + 1e-4, np.where(Z < z0_i - 1e-5, (Z - z0_i) - 1e-4, 0.0))
    is_ns = np.abs(oz) >= np.abs(ox)
    is_south = is_ns & (oz > 0.0)
    is_north = is_ns & (oz < 0.0)
    is_east = (~is_ns) & (ox >= 0.0)
    is_west = (~is_ns) & (ox < 0.0)

    parts: dict[str, np.ndarray] = {}
    claimed = np.zeros_like(occ)

    def claim(name: str, mask: np.ndarray) -> None:
        m = occ & mask & (~claimed)
        parts[name] = np.where(m, vox_full, np.int16(-1)).astype(np.int16)
        claimed[m] = True

    # 1. Exterior stairs / balconies (explicitly sculpted masks)
    for ename, emask in ext_masks.items():
        claim(ename, emask)

    # 2. Interior staircase
    claim("interior_stair", interior_stair_mask)

    # 3. 1F Base & Plinth Apron (0.00..0.12m everywhere + exterior apron stone molding < 0.16m outside walls)
    claim("floor_1f_base", Y < y1f - 1e-5)

    # 4. 2F Floor Slab (2.88..3.08m inside inner_bounds + 2F stairwell balustrade 3.08..3.96m inside inner_bounds)
    claim("floor_2f_slab", in_rect & (Y >= y2_bot - 1e-5) & (Y < 3.96 - 1e-5))

    # 5. Roof (everything >= eave_y, PLUS overhanging roof eaves outside walls in [5.04..eave_y))
    out_b = spec["outer_wall_bounds_local"]
    outside_walls_exact = (X < out_b["x0"] - 1e-5) | (X >= out_b["x1"] - 1e-5) | (Z < out_b["z0"] - 1e-5) | (Z >= out_b["z1"] - 1e-5)
    outside_walls_04 = (X < out_b["x0"] - 0.04 - 1e-5) | (X >= out_b["x1"] + 0.04 - 1e-5) | (Z < out_b["z0"] - 0.04 - 1e-5) | (Z >= out_b["z1"] + 0.04 - 1e-5)
    roof_eave_dip = (outside_walls_exact & (Y >= 5.20 - 1e-5)) | (outside_walls_04 & (Y >= 5.04 - 1e-5))
    claim("roof", (Y >= eave_y - 1e-5) | roof_eave_dip)

    # 6. 1F Stub (0.12..0.44m)
    claim("wall_1f_stub", (Y >= y1f - 1e-5) & (Y < 0.44 - 1e-5))

    # 7. 1F Cardinal Walls (0.44..3.08m) split at 45-degree corners
    w1_band = (Y >= 0.44 - 1e-5) & (Y < y2f - 1e-5)
    claim("wall_1f_north", w1_band & is_north)
    claim("wall_1f_south", w1_band & is_south)
    claim("wall_1f_west", w1_band & is_west)
    claim("wall_1f_east", w1_band & is_east)

    # 8. 2F Stub (3.08..3.40m)
    claim("wall_2f_stub", (Y >= y2f - 1e-5) & (Y < 3.40 - 1e-5))

    # 9. 2F Cardinal Walls (3.40..eave_y) split at 45-degree corners
    w2_band = (Y >= 3.40 - 1e-5) & (Y < eave_y - 1e-5)
    claim("wall_2f_north", w2_band & is_north)
    claim("wall_2f_south", w2_band & is_south)
    claim("wall_2f_west", w2_band & is_west)
    claim("wall_2f_east", w2_band & is_east)

    # Assert 100% disjoint union!
    unclaimed = int(np.sum(occ & (~claimed)))
    if unclaimed != 0:
        ux, uy, uz = np.where(occ & (~claimed))
        raise RuntimeError(
            f"{spec['asset_id']}: {unclaimed} unclaimed voxels! Sample pos=({xs[ux[0]]:.2f}, {ys[uy[0]]:.2f}, {zs[uz[0]]:.2f})"
        )
    part_sum = sum(int(np.sum(v >= 0)) for v in parts.values())
    if part_sum != int(np.sum(occ)):
        raise RuntimeError(f"{spec['asset_id']}: part_sum={part_sum} != occ_sum={int(np.sum(occ))}")
    return parts


# ---------------------------------------------------------------------------
# Stage 4: Verification & Machine-Readable Geometry Contract Builder
# ---------------------------------------------------------------------------
def verify_building_invariants(
    occ: np.ndarray,
    parts: dict[str, np.ndarray],
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
    spec: dict[str, Any],
) -> dict[str, Any]:
    gw, gh, gd = occ.shape
    in_b = spec["inner_bounds_local"]
    out_b = spec["outer_wall_bounds_local"]

    # 1. Verify doors are 100% air across entire wall thickness
    for d in spec["doors"]:
        xc = float(d["x_center"])
        hw = float(d["width_m"]) * 0.5 - 0.02
        y0, y1 = float(d["y0"]) + 0.02, float(d["y1"]) - 0.02
        mx = (xs >= xc - hw) & (xs <= xc + hw)
        my = (ys >= y0) & (ys <= y1)
        mz = (zs >= (out_b["z0"] if d["side"] == "-Z" else in_b["z1"] - 0.04)) & (zs <= out_b["z1"] + 0.24)
        solid_cnt = int(np.sum(occ[np.ix_(mx, my, mz)]))
        assert solid_cnt == 0, f"{spec['asset_id']} door {d['id']} blocked by {solid_cnt} voxels!"

    # 2. Verify windows are 100% pass-through air (except 0.04m cross mullion)
    for w in spec["windows"]:
        side = w["side"]
        uc = float(w["u_center"])
        hw = float(w["width_m"]) * 0.5 - 0.02
        y0, y1 = float(w["y0"]) + 0.02, float(w["y1"]) - 0.02
        ym = round(0.5 * (float(w["y0"]) + float(w["y1"])) / VOX) * VOX
        um = round(uc / VOX) * VOX
        my = (ys >= y0) & (ys <= y1) & (np.abs(ys - ym) > 0.03)
        if side in ("+Z", "-Z"):
            mx = (xs >= uc - hw) & (xs <= uc + hw) & (np.abs(xs - um) > 0.03)
            mz = (zs >= in_b["z1"] - 0.04) & (zs <= out_b["z1"] + 0.24) if side == "+Z" else (zs >= out_b["z0"] - 0.24) & (zs <= in_b["z0"] + 0.04)
        else:
            mz = (zs >= uc - hw) & (zs <= uc + hw) & (np.abs(zs - um) > 0.03)
            mx = (xs >= in_b["x1"] - 0.04) & (xs <= out_b["x1"] + 0.24) if side == "+X" else (xs >= out_b["x0"] - 0.24) & (xs <= in_b["x0"] + 0.04)
        solid_cnt = int(np.sum(occ[np.ix_(mx, my, mz)]))
        assert solid_cnt == 0, f"{spec['asset_id']} window {w['id']} blocked by {solid_cnt} voxels!"

    # 3. Verify interior stair headroom >= 2.15m
    # 3. Verify interior stair headroom >= 2.15m
    st = spec["interior_stair"]
    cut = spec["stairwell_cutout_local"]
    iy_2f_bot = int(round(spec["floor_2f_slab_bot"] / VOX))
    iy_2f_top = int(round((spec["floor_2f_y_local"] + 0.08) / VOX))
    min_int_headroom = 9.9
    if st["axis"] == "Z":
        for xm in np.arange(st["x0"] + 0.16, st["x1"] - 0.12, 0.12):
            ix = int(round(xm / VOX + gw * 0.5))
            for zm in np.arange(st["z_end"] + 0.08, st["z_start"] - 0.08, 0.12):
                iz = int(round(zm / VOX + gd * 0.5))
                in_cut = (cut["x0"] <= xm < cut["x1"]) and (cut["z0"] <= zm < cut["z1"])
                iy_cap = iy_2f_top if in_cut else iy_2f_bot
                tops = np.where(occ[ix, :iy_cap, iz])[0]
                if len(tops):
                    iy_t = int(tops.max())
                    above = np.where(occ[ix, iy_t + 1 :, iz])[0]
                    clr = (int(above[0]) * VOX) if len(above) else 9.9
                    min_int_headroom = min(min_int_headroom, clr)
    else:
        for zm in np.arange(st["z0"] + 0.16, st["z1"] - 0.12, 0.12):
            iz = int(round(zm / VOX + gd * 0.5))
            for xm in np.arange(st["x_end"] + 0.08, st["x_start"] - 0.08, 0.12):
                ix = int(round(xm / VOX + gw * 0.5))
                in_cut = (cut["x0"] <= xm < cut["x1"]) and (cut["z0"] <= zm < cut["z1"])
                iy_cap = iy_2f_top if in_cut else iy_2f_bot
                tops = np.where(occ[ix, :iy_cap, iz])[0]
                if len(tops):
                    iy_t = int(tops.max())
                    above = np.where(occ[ix, iy_t + 1 :, iz])[0]
                    clr = (int(above[0]) * VOX) if len(above) else 9.9
                    min_int_headroom = min(min_int_headroom, clr)
    assert min_int_headroom >= 2.15, f"{spec['asset_id']} interior stair headroom {min_int_headroom:.2f}m < 2.15m!"

    # 4. Verify balcony headroom >= 1.90m (and exterior stair >= 1.90m for house_04)
    min_balc_headroom = 9.9
    y2f = spec["floor_2f_y_local"]
    iy_balc = int(round(y2f / VOX)) - 1
    if spec["asset_id"] == "b_house_02_r23":
        b_zones = [("front", np.arange(-3.20, 3.20, 0.16), np.arange(out_b["z1"] + 0.08, 3.72, 0.08))]
    else:
        b_zones = [
            ("front", np.arange(-3.96, 2.88, 0.16), np.arange(out_b["z1"] + 0.08, 3.20, 0.08)),
            ("left", np.arange(-4.04, -3.48, 0.08), np.arange(-3.44, 3.16, 0.16)),
            ("back", np.arange(-4.00, 1.48, 0.16), np.arange(-3.48, out_b["z0"] - 0.08, 0.08)),
            ("right", np.arange(2.36, 2.92, 0.08), np.arange(-0.84, 3.16, 0.16)),
        ]
    for zname, xr, zr in b_zones:
        for xm in xr:
            ix = int(round(xm / VOX + gw * 0.5))
            for zm in zr:
                iz = int(round(zm / VOX + gd * 0.5))
                assert occ[ix, iy_balc, iz], f"{spec['asset_id']} missing balcony deck at {zname} ({xm:.2f},{zm:.2f})"
                above = np.where(occ[ix, iy_balc + 1 :, iz])[0]
                clr = (int(above[0]) * VOX) if len(above) else 9.9
                min_balc_headroom = min(min_balc_headroom, clr)
    assert min_balc_headroom >= 1.90, f"{spec['asset_id']} balcony headroom {min_balc_headroom:.2f}m < 1.90m!"

    min_ext_stair_headroom = 9.9
    if spec["asset_id"] == "b_house_04_r23":
        for xm in np.arange(3.20, 3.92, 0.12):
            ix = int(round(xm / VOX + gw * 0.5))
            for zm in np.arange(-1.56, 2.20, 0.16):
                iz = int(round(zm / VOX + gd * 0.5))
                tops = np.where(occ[ix, : int(2.60 / VOX), iz])[0]
                if len(tops):
                    above = np.where(occ[ix, int(tops.max()) + 1 :, iz])[0]
                    clr = (int(above[0]) * VOX) if len(above) else 9.9
                    min_ext_stair_headroom = min(min_ext_stair_headroom, clr)
        assert min_ext_stair_headroom >= 1.90, f"b_house_04 ext stair headroom {min_ext_stair_headroom:.2f}m < 1.90m!"

    return {
        "interior_stair_min_headroom_m": round(min_int_headroom, 3),
        "balcony_min_headroom_m": round(min_balc_headroom, 3),
        "exterior_stair_min_headroom_m": round(min_ext_stair_headroom, 3) if min_ext_stair_headroom < 9.0 else None,
        "doors_verified_air": len(spec["doors"]),
        "windows_verified_air": len(spec["windows"]),
    }


def _box_entry(bid: str, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, extra: dict[str, Any] | None = None) -> dict[str, Any]:
    out: dict[str, Any] = {
        "id": bid,
        "center": [round(0.5 * (x0 + x1), 4), round(0.5 * (y0 + y1), 4), round(0.5 * (z0 + z1), 4)],
        "size": [round(x1 - x0, 4), round(y1 - y0, 4), round(z1 - z0, 4)],
        "min": [round(x0, 4), round(y0, 4), round(z0, 4)],
        "max": [round(x1, 4), round(y1, 4), round(z1, 4)],
    }
    if extra:
        out.update(extra)
    return out


def build_contract_entry(
    spec: dict[str, Any],
    parts_meta: dict[str, dict[str, Any]],
    union_aabb_min: list[float],
    union_aabb_max: list[float],
    invariants: dict[str, Any],
) -> dict[str, Any]:
    in_b = spec["inner_bounds_local"]
    out_b = spec["outer_wall_bounds_local"]
    x0_i, x1_i, z0_i, z1_i = in_b["x0"], in_b["x1"], in_b["z0"], in_b["z1"]
    x0_o, x1_o, z0_o, z1_o = out_b["x0"], out_b["x1"], out_b["z0"], out_b["z1"]
    y1f = spec["floor_1f_y_local"]
    y2_bot = spec["floor_2f_slab_bot"]
    y2f = spec["floor_2f_y_local"]
    eave_y = spec["eave_y_local"]
    cut = spec["stairwell_cutout_local"]
    st = spec["interior_stair"]

    outer_size = [round(union_aabb_max[i] - union_aabb_min[i], 4) for i in range(3)]
    cx_i = 0.5 * (x0_i + x1_i)
    cz_i = 0.5 * (z0_i + z1_i)
    w_i = x1_i - x0_i
    d_i = z1_i - z0_i

    # Doors contract
    doors_out: list[dict[str, Any]] = []
    for d in spec["doors"]:
        xc = float(d["x_center"])
        w_d = float(d["width_m"])
        y0, y1 = float(d["y0"]), float(d["y1"])
        z_mid = round(0.5 * (z1_i + z1_o), 4)
        doors_out.append({
            "id": d["id"],
            "floor_idx": d["floor_idx"],
            "side": d["side"],
            "hinge_local": [round(xc - w_d * 0.5, 4), round(y0, 4), z_mid],
            "leaf_size": [round(w_d, 4), round(y1 - y0, 4), 0.08],
            "swing_deg": float(d["swing_deg"]),
            "trigger_center_local": [round(xc, 4), round(0.5 * (y0 + y1), 4), z_mid],
            "trigger_size_local": [round(w_d + 0.80, 4), round(y1 - y0 + 0.20, 4), 2.20],
            "outside_pt_local": [round(xc, 4), round(y0, 4), round(z1_o + 0.68, 4)],
            "inside_pt_local": [round(xc, 4), round(y0, 4), round(z1_i - 0.68, 4)],
        })

    # Windows contract
    windows_out: list[dict[str, Any]] = []
    for w in spec["windows"]:
        side = w["side"]
        uc = float(w["u_center"])
        y0, y1 = float(w["y0"]), float(w["y1"])
        ym = round(0.5 * (y0 + y1), 4)
        if side == "+Z":
            c_loc = [round(uc, 4), ym, round(0.5 * (z1_i + z1_o), 4)]
        elif side == "-Z":
            c_loc = [round(uc, 4), ym, round(0.5 * (z0_o + z0_i), 4)]
        elif side == "+X":
            c_loc = [round(0.5 * (x1_i + x1_o), 4), ym, round(uc, 4)]
        else:
            c_loc = [round(0.5 * (x0_o + x0_i), 4), ym, round(uc, 4)]
        windows_out.append({
            "id": w["id"],
            "floor_idx": w["floor_idx"],
            "side": side,
            "center_local": c_loc,
            "width_m": float(w["width_m"]),
            "height_m": round(y1 - y0, 4),
        })

    # Wall colliders ALREADY split around doorways on both 1F and 2F
    wall_colliders: list[dict[str, Any]] = []
    for floor_idx, fy0, fy1, door_spec in (
        (0, y1f, y2_bot, spec["doors"][0]),
        (1, y2f, eave_y, spec["doors"][1]),
    ):
        tag = "1f" if floor_idx == 0 else "2f"
        wall_colliders.append(_box_entry(f"wall_{tag}_north", x0_o, x1_o, fy0, fy1, z0_o, z0_i, {"floor_idx": floor_idx, "side": "-Z"}))
        wall_colliders.append(_box_entry(f"wall_{tag}_west", x0_o, x0_i, fy0, fy1, z0_i, z1_i, {"floor_idx": floor_idx, "side": "-X"}))
        wall_colliders.append(_box_entry(f"wall_{tag}_east", x1_i, x1_o, fy0, fy1, z0_i, z1_i, {"floor_idx": floor_idx, "side": "+X"}))
        dx0 = float(door_spec["x_center"]) - float(door_spec["width_m"]) * 0.5
        dx1 = float(door_spec["x_center"]) + float(door_spec["width_m"]) * 0.5
        dy1 = float(door_spec["y1"])
        wall_colliders.append(_box_entry(f"wall_{tag}_south_L", x0_o, dx0, fy0, fy1, z1_i, z1_o, {"floor_idx": floor_idx, "side": "+Z"}))
        wall_colliders.append(_box_entry(f"wall_{tag}_south_R", dx1, x1_o, fy0, fy1, z1_i, z1_o, {"floor_idx": floor_idx, "side": "+Z"}))
        if fy1 - dy1 > 0.05:
            wall_colliders.append(_box_entry(f"wall_{tag}_south_lintel", dx0, dx1, dy1, fy1, z1_i, z1_o, {"floor_idx": floor_idx, "side": "+Z"}))

    # Floor colliders (1F full slab + 2F slab split cleanly around stairwell cutout)
    floor_colliders: list[dict[str, Any]] = [
        _box_entry("floor_1f_slab", x0_o, x1_o, 0.00, y1f, z0_o, z1_o, {"floor_idx": 0}),
    ]
    if spec["asset_id"] == "b_house_02_r23":
        floor_colliders.extend([
            _box_entry("floor_2f_main_W", x0_i, cut["x0"], y2_bot, y2f, z0_i, z1_i, {"floor_idx": 1}),
            _box_entry("floor_2f_landing_NE", cut["x0"], x1_i, y2_bot, y2f, z0_i, cut["z0"], {"floor_idx": 1}),
            _box_entry("floor_2f_strip_SE", cut["x0"], x1_i, y2_bot, y2f, cut["z1"], z1_i, {"floor_idx": 1}),
        ])
        int_guardrails = [
            _box_entry("gr_int_stair_W", cut["x0"] - 0.08, cut["x0"], y2f, y2f + 0.90, cut["z0"], cut["z1"] + 0.08),
            _box_entry("gr_int_stair_S", cut["x0"] - 0.08, x1_i, y2f, y2f + 0.90, cut["z1"], cut["z1"] + 0.08),
        ]
        ext_ramps = [
            {"id": "front_doorstep_ramp", "p0": [0.0, 0.0, round(z1_o + 0.34, 4)], "p1": [0.0, y1f, round(z1_o - 0.02, 4)], "width_m": 1.84, "p0_lip": 0.14, "p1_lip": 0.14},
        ]
        balc_pads = [
            _box_entry("balc_2f_front", -3.40, 3.40, y2_bot, y2f, z1_o, 3.80),
        ]
        balc_rails = [
            _box_entry("gr_balc_front", -3.52, 3.52, y2f, y2f + 0.95, 3.80, 3.92),
            _box_entry("gr_balc_left", -3.52, -3.40, y2f, y2f + 0.95, z1_o, 3.92),
            _box_entry("gr_balc_right", 3.40, 3.52, y2f, y2f + 0.95, z1_o, 3.92),
        ]
    else:
        floor_colliders.extend([
            _box_entry("floor_2f_main_S", x0_i, x1_i, y2_bot, y2f, cut["z1"], z1_i, {"floor_idx": 1}),
            _box_entry("floor_2f_landing_NW", x0_i, cut["x0"], y2_bot, y2f, z0_i, cut["z1"], {"floor_idx": 1}),
            _box_entry("floor_2f_strip_NE", cut["x1"], x1_i, y2_bot, y2f, z0_i, cut["z1"], {"floor_idx": 1}),
        ])
        int_guardrails = [
            _box_entry("gr_int_stair_S", cut["x0"], cut["x1"] + 0.08, y2f, y2f + 0.90, cut["z1"], cut["z1"] + 0.08),
            _box_entry("gr_int_stair_E", cut["x1"], cut["x1"] + 0.08, y2f, y2f + 0.90, cut["z0"], cut["z1"] + 0.08),
        ]
        ext_ramps = [
            {"id": "front_doorstep_ramp", "p0": [-0.56, 0.0, round(z1_o + 0.34, 4)], "p1": [-0.56, y1f, round(z1_o - 0.02, 4)], "width_m": 1.68, "p0_lip": 0.14, "p1_lip": 0.14},
            {"id": "ext_entry_apron", "p0": [3.56, 0.0, 2.64], "p1": [3.56, 0.24, 2.28], "width_m": 0.96, "p0_lip": 0.18, "p1_lip": 0.16},
            {"id": "ext_right_main_stair", "p0": [3.56, 0.24, 2.28], "p1": [3.56, 2.48, -1.64], "width_m": 0.96, "p0_lip": 0.18, "p1_lip": 0.22},
            {"id": "ext_turn_back_balc", "p0": [2.36, 2.48, -3.08], "p1": [1.52, 3.08, -3.08], "width_m": 0.96, "p0_lip": 0.18, "p1_lip": 0.20},
            {"id": "ext_turn_right_balc", "p0": [2.64, 2.48, -1.68], "p1": [2.64, 3.08, -0.88], "width_m": 0.72, "p0_lip": 0.18, "p1_lip": 0.20},
        ]
        balc_pads = [
            _box_entry("landing_rr", 2.28, 4.04, 2.28, 2.48, -3.56, -1.64),
            _box_entry("balc_2f_back", -4.12, 1.56, y2_bot, y2f, -3.56, -2.60),
            _box_entry("balc_2f_left", -4.12, -3.40, y2_bot, y2f, -3.56, 3.28),
            _box_entry("balc_2f_front", -4.12, 3.00, y2_bot, y2f, 2.44, 3.28),
            _box_entry("balc_2f_right", 2.28, 3.00, y2_bot, y2f, -0.92, 3.28),
        ]
        balc_rails = [
            _box_entry("gr_ext_stair_outer", 4.04, 4.18, 0.08, 3.32, -1.64, 2.44),
            _box_entry("gr_land_E", 4.04, 4.18, 2.28, 3.40, -3.68, -1.64),
            _box_entry("gr_land_N", 2.28, 4.18, 2.28, 3.40, -3.68, -3.56),
            _box_entry("gr_balc_back", -4.20, 1.56, y2f, y2f + 1.00, -3.68, -3.56),
            _box_entry("gr_balc_left", -4.20, -4.12, y2f, y2f + 1.00, -3.68, 3.40),
            _box_entry("gr_balc_front", -4.20, 3.08, y2f, y2f + 1.00, 3.28, 3.40),
            _box_entry("gr_balc_right_div", 3.00, 3.10, 1.80, y2f + 1.00, -0.92, 3.40),
            _box_entry("gr_under_land", 2.36, 4.08, 0.08, 2.20, -3.60, -1.68),
        ]

    # Interior stair contract
    if st["axis"] == "Z":
        scx = round(0.5 * (st["x0"] + st["x1"]), 4)
        int_stair_obj = {
            "p0_local": [scx, round(st["y0"], 4), round(st["z_start"], 4)],
            "p1_local": [scx, round(st["y1"], 4), round(st["z_end"], 4)],
            "width_m": float(st["width_m"]),
            "p0_lip": 0.16,
            "p1_lip": 0.16,
            "guardrails_local": int_guardrails,
        }
    else:
        scz = round(0.5 * (st["z0"] + st["z1"]), 4)
        int_stair_obj = {
            "p0_local": [round(st["x_start"], 4), round(st["y0"], 4), scz],
            "p1_local": [round(st["x_end"], 4), round(st["y1"], 4), scz],
            "width_m": float(st["width_m"]),
            "p0_lip": 0.16,
            "p1_lip": 0.16,
            "guardrails_local": int_guardrails,
        }

    # Camera blocker box (excluded via RID when player is seamlessly inside!)
    cam_blockers = [
        _box_entry(
            f"cam_blocker_{spec['asset_id']}",
            x0_o, x1_o, 0.00, float(union_aabb_max[1]), z0_o, z1_o,
        )
    ]

    return {
        "building_id": spec["building_id"],
        "asset_id": spec["asset_id"],
        "zh_name": spec["zh_name"],
        "room_titles": {
            "floor_1f": spec["room_title_1f"],
            "floor_2f": spec["room_title_2f"],
        },
        "world_pose": spec["world_pose"],
        "outer_size_m": outer_size,
        "aabb_min_local": union_aabb_min,
        "aabb_max_local": union_aabb_max,
        "floor_1f_y_local": y1f,
        "floor_2f_y_local": y2f,
        "eave_y_local": eave_y,
        "wall_thickness_m": spec["wall_thickness_m"],
        "inner_bounds_local": in_b,
        "outer_wall_bounds_local": out_b,
        "parts": parts_meta,
        "zones_local": {
            "floor_1f": {
                "center": [round(cx_i, 4), round(0.5 * (y1f + y2_bot), 4), round(cz_i, 4)],
                "size": [round(w_i, 4), round(y2_bot - y1f, 4), round(d_i, 4)],
            },
            "floor_2f": {
                "center": [round(cx_i, 4), round(0.5 * (y2f + eave_y), 4), round(cz_i, 4)],
                "size": [round(w_i, 4), round(eave_y - y2f, 4), round(d_i, 4)],
            },
        },
        "doors": doors_out,
        "windows": windows_out,
        "wall_colliders_local": wall_colliders,
        "floor_colliders_local": floor_colliders,
        "stairwell_cutout_local": cut,
        "interior_stair": int_stair_obj,
        "exterior_ramps_local": ext_ramps,
        "balcony_pads_local": balc_pads,
        "balcony_guardrails_local": balc_rails,
        "camera_blocker_boxes_local": cam_blockers,
        "verified_invariants": invariants,
    }


def check_neighbor_alleys_and_deck(spec: dict[str, Any], aabb_min: list[float], aabb_max: list[float]) -> dict[str, Any]:
    layout = json.loads(LAYOUT_SPEC_JSON.read_text(encoding="utf-8"))
    fp22 = json.loads(R22_FOOTPRINTS_JSON.read_text(encoding="utf-8"))["buildings"]
    b_map = {b["id"]: b for b in layout["buildings"]}

    def loop_quad(x: float, z: float, yaw_deg: float, x0: float, x1: float, z0: float, z1: float) -> list[tuple[float, float]]:
        y = math.radians(yaw_deg)
        c, s = math.cos(y), math.sin(y)
        return [(x + lx * c + lz * s, z - lx * s + lz * c) for lx, lz in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))]

    def poly_dist(p1: list[tuple[float, float]], p2: list[tuple[float, float]]) -> float:
        def pt_seg(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> float:
            vx, vz = bx - ax, bz - az
            wx, wz = px - ax, pz - az
            l2 = vx * vx + vz * vz
            t = max(0.0, min(1.0, (wx * vx + wz * vz) / l2)) if l2 > 1e-12 else 0.0
            return math.hypot(px - (ax + t * vx), pz - (az + t * vz))
        md = 999.0
        for p in p1:
            for i in range(4):
                q1, q2 = p2[i], p2[(i + 1) % 4]
                md = min(md, pt_seg(p[0], p[1], q1[0], q1[1], q2[0], q2[1]))
        for p in p2:
            for i in range(4):
                q1, q2 = p1[i], p1[(i + 1) % 4]
                md = min(md, pt_seg(p[0], p[1], q1[0], q1[1], q2[0], q2[1]))
        return md

    wp = spec["world_pose"]
    my_full = loop_quad(wp["x"], wp["z"], wp["yaw_deg"], aabb_min[0], aabb_max[0], aabb_min[2], aabb_max[2])
    ob = spec["outer_wall_bounds_local"]
    my_wall = loop_quad(wp["x"], wp["z"], wp["yaw_deg"], ob["x0"], ob["x1"], ob["z0"], ob["z1"])

    neighbors = ["plaza_house_01", "plaza_house_03"] if spec["building_id"] == "plaza_house_02" else ["plaza_house_05", "plaza_house_06"]
    alleys: dict[str, dict[str, float]] = {}
    for nid in neighbors:
        nb = b_map[nid]
        aa = fp22[nb["asset_id"]]["full_aabb"]
        nf = loop_quad(nb["x"], nb["z"], nb["yaw_deg"], aa["min"][0], aa["max"][0], aa["min"][2], aa["max"][2])
        segs = fp22[nb["asset_id"]]["wall_segments"]
        nw = loop_quad(
            nb["x"], nb["z"], nb["yaw_deg"],
            min(s["cx"] - s["sx"] * 0.5 for s in segs),
            max(s["cx"] + s["sx"] * 0.5 for s in segs),
            min(s["cz"] - s["sz"] * 0.5 for s in segs),
            max(s["cz"] + s["sz"] * 0.5 for s in segs),
        )
        df = round(poly_dist(my_full, nf), 3)
        dw = round(poly_dist(my_wall, nw), 3)
        assert df >= 3.50, f"{spec['building_id']} -> {nid} full alley {df:.3f}m < 3.50m!"
        alleys[nid] = {"full_aabb_alley_m": df, "wall_to_wall_alley_m": dw}

    # Check +24m deck polygon / bounds containment
    if spec["building_id"] == "plaza_house_02":
        poly = layout["tiers"]["+24m"]["walkable_decks"][0]["points"]
        for px, pz in my_full:
            assert -21.0 <= px <= 19.0 and -30.5 <= pz <= 12.5, f"h02 corner ({px:.2f},{pz:.2f}) outside MainPlazaWestPolygon!"
    else:
        for px, pz in my_full:
            assert 19.0 <= px <= 31.0 and -30.5 <= pz <= 7.5, f"h04 corner ({px:.2f},{pz:.2f}) outside MainPlazaEastDistrict!"

    return alleys


# ---------------------------------------------------------------------------
# Main Build Pipeline
# ---------------------------------------------------------------------------
def build_one(asset_id: str, palette: vmc.PaletteV5) -> dict[str, Any]:
    spec = SPECS[asset_id]
    print(f"\n[R23 HOLLOW] Building {asset_id} ({spec['building_id']})...")

    scene_data = load_and_remap_in_blender(spec)
    occ, vox_raw, dims = voxelize_and_paint_raw(spec, scene_data, palette)
    gw, gh, gd = dims
    xs, ys, zs = grid_coords(dims)
    origin_voxel = (gw * 0.5, 0.0, gd * 0.5)

    # Start with despeckled raw exterior colors, then sculpt & paint architectural interior/exterior
    paint = np.where(occ, vox_raw, np.int16(-1)).astype(np.int16)

    if asset_id == "b_house_02_r23":
        ext_masks = {"exterior_stair_balcony": _polish_exterior_house_02(occ, paint, xs, ys, zs, spec)}
    else:
        stair_m, balc_m = _polish_exterior_house_04(occ, paint, xs, ys, zs, spec)
        ext_masks = {"exterior_stair": stair_m, "exterior_balcony_2f": balc_m}

    _carve_hollow_interior_and_open_gable(occ, paint, xs, ys, zs, spec)
    _apply_interior_wall_paint(occ, paint, xs, ys, zs, spec)

    # Clean exterior wall scars AFTER wall_box solid fill so newly added wall voxels get uniform plaster/plinth
    out_b = spec["outer_wall_bounds_local"]
    in_b = spec["inner_bounds_local"]
    X, Y, Z = xs[:, None, None], ys[None, :, None], zs[None, None, :]
    bad_facade_pids = [
        PID_BAKERY_AMBER, 12, 13, PID_TERRA_BRIGHT, PID_TERRA_MID, PID_TERRA_DARK,
        PID_CRIMSON_RIBBON, PID_SANDSTONE_WARM, PID_OAK_LIGHT, PID_OAK_MID,
        PID_DIRT_WARM, PID_DIRT_SHADOW, PID_CHESTNUT_BRIGHT, PID_INK, PID_UMBER, PID_ESPRESSO,
        PID_PAVER_LIGHT, PID_PAVER_MID, PID_STONE_MID, PID_STONE_DARK, PID_IVORY, PID_PLASTER_CREAM,
    ]
    if asset_id == "b_house_02_r23":
        w_plaster = (
            occ
            & (X >= out_b["x0"] - 0.08 - 1e-5) & (X < out_b["x0"] + 0.08 - 1e-5)
            & (Y >= 0.44 - 1e-5) & (Y < 2.64 - 1e-5)
            & (Z >= out_b["z0"] + 0.24 - 1e-5) & (Z < out_b["z1"] - 0.24 - 1e-5)
        )
        paint[w_plaster] = np.int16(PID_PLASTER_WARM)
        w_plinth = (
            occ
            & (X >= out_b["x0"] - 0.08 - 1e-5) & (X < out_b["x0"] + 0.08 - 1e-5)
            & (Y >= 0.12 - 1e-5) & (Y < 0.44 - 1e-5)
            & (Z >= out_b["z0"] - 1e-5) & (Z < out_b["z1"] - 1e-5)
        )
        paint[w_plinth] = np.int16(PID_CHESTNUT_DARK)
        # Scrub +Z front outer wall blotches on 1F (left door jamb, right wainscoting/panel) and 2F plaster
        s1_outer = (
            occ
            & (Z >= out_b["z1"] - 0.08 - 1e-5) & (Z < out_b["z1"] + 0.04 - 1e-5)
            & (X >= out_b["x0"] + 0.24 - 1e-5) & (X < out_b["x1"] - 0.24 - 1e-5)
            & np.isin(paint, bad_facade_pids)
        )
        paint[s1_outer & (Y >= 0.12 - 1e-5) & (Y < 1.08 - 1e-5)] = np.int16(PID_CHESTNUT_DARK)
        paint[s1_outer & (Y >= 1.08 - 1e-5) & (Y < 2.64 - 1e-5)] = np.int16(PID_PLASTER_WARM)
        paint[s1_outer & (Y >= 3.24 - 1e-5) & (Y < 5.32 - 1e-5)] = np.int16(PID_PLASTER_WARM)
    else:
        e_plaster = (
            occ
            & (X >= out_b["x1"] - 0.08 - 1e-5) & (X < out_b["x1"] + 0.04 - 1e-5)
            & (Y >= 0.44 - 1e-5) & (Y < 2.64 - 1e-5)
            & (Z >= out_b["z0"] + 0.24 - 1e-5) & (Z < out_b["z1"] - 0.24 - 1e-5)
        )
        paint[e_plaster] = np.int16(PID_PLASTER_WARM)
        # Clean stray red/terracotta awning specks on 1F +Z front wall around windows/door (y < 2.44m, inside out_b["z1"])
        s1_red = (
            occ
            & (Z >= out_b["z1"] - 0.12 - 1e-5) & (Z < out_b["z1"] + 0.02 - 1e-5)
            & (Y >= 0.12 - 1e-5) & (Y < 2.44 - 1e-5)
            & np.isin(paint, [PID_TERRA_BRIGHT, PID_TERRA_MID, PID_TERRA_DARK, PID_CRIMSON_RIBBON, PID_BAKERY_AMBER, PID_INK, PID_UMBER])
        )
        paint[s1_red & (Y < 1.08 - 1e-5)] = np.int16(PID_CHESTNUT_DARK)
        paint[s1_red & (Y >= 1.08 - 1e-5)] = np.int16(PID_PLASTER_WARM)

    _build_floors_and_stairwell_cutout(occ, paint, xs, ys, zs, spec)
    _carve_doors_and_windows(occ, paint, xs, ys, zs, spec)
    int_stair_mask = _build_interior_stair(occ, paint, xs, ys, zs, spec)

    # Final innermost 2-voxel (0.08m) interior wall guardrail: zero non-interior colors on 1F/2F inner wall surfaces
    in_rect = (X >= in_b["x0"] - 1e-5) & (X < in_b["x1"] - 1e-5) & (Z >= in_b["z0"] - 1e-5) & (Z < in_b["z1"] - 1e-5)
    inner_2_band = (
        occ
        & (X >= in_b["x0"] - 0.08 - 1e-5) & (X < in_b["x1"] + 0.08 - 1e-5)
        & (Z >= in_b["z0"] - 0.08 - 1e-5) & (Z < in_b["z1"] + 0.08 - 1e-5)
        & (~in_rect)
        & (Y >= spec["floor_1f_y_local"] - 1e-5) & (Y < spec["eave_y_local"] - 1e-5)
    )
    allowed_inner = [PID_PLASTER_WARM, PID_WALNUT, PID_CHESTNUT_DARK]
    bad_inner = inner_2_band & (~np.isin(paint, allowed_inner))
    paint[bad_inner & ((Y < 1.08 - 1e-5) | ((Y >= spec["floor_2f_y_local"] - 1e-5) & (Y < 3.92 - 1e-5)))] = np.int16(PID_CHESTNUT_DARK)
    paint[bad_inner & (~((Y < 1.08 - 1e-5) | ((Y >= spec["floor_2f_y_local"] - 1e-5) & (Y < 3.92 - 1e-5))))] = np.int16(PID_PLASTER_WARM)

    # Propagate valid non-ink palette colors across all remaining solid wall cores / seams
    vox_full = propagate_valid_colors(occ, paint, passes=36, fallback_pid=PID_PLASTER_WARM)

    parts = partition_building_voxels(occ, vox_full, xs, ys, zs, spec, int_stair_mask, ext_masks)
    invariants = verify_building_invariants(occ, parts, xs, ys, zs, spec)

    out_dir = OUT_ASSETS_DIR / asset_id
    out_dir.mkdir(parents=True, exist_ok=True)
    # Clean stale glb/meta files in target folder so no orphaned parts remain
    for old in out_dir.glob("*.glb"):
        old.unlink()
    for old in out_dir.glob("*.meta.json"):
        old.unlink()

    parts_meta: dict[str, dict[str, Any]] = {}
    u_min = [1e9, 1e9, 1e9]
    u_max = [-1e9, -1e9, -1e9]

    for pname, pvox in parts.items():
        vcnt = int(np.sum(pvox >= 0))
        if vcnt == 0:
            raise RuntimeError(f"{asset_id} part {pname} is empty (0 voxels)!")
        out_glb = out_dir / f"{pname}.glb"
        meta = vmc.build_and_export_voxel_glb(
            pvox,
            out_glb,
            node_name=f"{asset_id}_{pname}",
            palette=palette,
            voxel_size_m=VOX,
            origin_voxel=origin_voxel,
            greedy=True,
            extra_meta={"building_id": spec["building_id"], "part_name": pname},
        )
        oop = int(meta["mesh_stats"]["out_of_palette"])
        assert oop == 0, f"{asset_id}/{pname} out_of_palette={oop}!"
        rel_res = f"res://assets/round23_seamless/buildings_hollow/{asset_id}/{pname}.glb"
        parts_meta[pname] = {
            "glb_path": rel_res,
            "voxel_count": int(meta["voxel_count"]),
            "triangles": int(meta["mesh_stats"]["triangles"]),
            "out_of_palette": oop,
            "aabb_min": meta["aabb_min"],
            "aabb_max": meta["aabb_max"],
        }
        for i in range(3):
            u_min[i] = min(u_min[i], float(meta["aabb_min"][i]))
            u_max[i] = max(u_max[i], float(meta["aabb_max"][i]))

    u_min = [round(v, 4) for v in u_min]
    u_max = [round(v, 4) for v in u_max]
    assert abs(u_min[1]) < 1e-4, f"{asset_id} union min_y={u_min[1]} != 0!"
    hw_ratio = round((u_max[1] - u_min[1]) / max(u_max[0] - u_min[0], 1e-4), 4)
    assert hw_ratio <= 1.05, f"{asset_id} H/W={hw_ratio} > 1.05!"

    alleys = check_neighbor_alleys_and_deck(spec, u_min, u_max)
    invariants["alleys"] = alleys
    invariants["union_voxels"] = int(occ.sum())
    invariants["sum_part_voxels"] = sum(p["voxel_count"] for p in parts_meta.values())
    assert invariants["union_voxels"] == invariants["sum_part_voxels"]
    invariants["h_over_w"] = hw_ratio

    print(
        f"[R23 HOLLOW OK] {asset_id}: parts={len(parts_meta)} | voxels={invariants['union_voxels']} "
        f"| size={[round(u_max[i]-u_min[i], 3) for i in range(3)]} (H/W={hw_ratio}) "
        f"| int_stair_clr={invariants['interior_stair_min_headroom_m']}m "
        f"| balc_clr={invariants['balcony_min_headroom_m']}m | alleys={alleys}"
    )
    return build_contract_entry(spec, parts_meta, u_min, u_max, invariants)


def main() -> int:
    palette = vmc.load_palette(PALETTE_JSON)
    buildings_out: dict[str, Any] = {}
    for aid in ("b_house_02_r23", "b_house_04_r23"):
        buildings_out[aid] = build_one(aid, palette)

    doc = {
        "schema": "round23_hollow_geometry_spec_v1",
        "voxel_size_m": VOX,
        "buildings": buildings_out,
        "by_building_id": {v["building_id"]: k for k, v in buildings_out.items()},
    }
    OUT_SPEC_JSON.parent.mkdir(parents=True, exist_ok=True)
    OUT_SPEC_JSON.write_text(json.dumps(doc, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"\n[R23 HOLLOW] Wrote geometry contract: {OUT_SPEC_JSON}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
