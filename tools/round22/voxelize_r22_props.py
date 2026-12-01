#!/usr/bin/env python3
"""Round 22 Route B Props Pipeline: Raw/De-lit GLB Inspection, 0.04m Voxelization & Visual Audit Sheets.

Processes all 16 Route B props (8 tavern furniture + 8 +24m plaza props):
  1. Reads de-lit GLBs (`scratch/round22_colab_raw/delit/hy3d_<id>_delit.glb`) in Blender 5.2.1.
  2. Applies optional `yaw_fix_deg` around vertical axis, scales to exact target W x H x D
     (all multiples of VOXEL_SIZE_M = 0.04m), centers horizontally on XZ=(0, 0) with min_y == 0.0.
  3. Runs vectorized SAT triangle-AABB surface voxelization + per-Y-slice 2D interior flood-fill
     (with `fill_bottom=False` for all 3 stalls and open-legged props so post gaps stay clear).
  4. Runs gentle prop-safe geometry cleanup (preserving thin legs/spokes/handles) + BVHTree UV
     sampling + 3D bilateral RGB smoothing + 26-neighbor Gauss-Seidel PaletteV5 despeckling.
  5. Exports greedy-meshed GLB (`scale=(1,1,1)`, `min_y=0.0`, `out_of_palette=0`) + `.meta.json` to:
       - `godot_project/assets/round22_polish/tavern_vox/<id>_vox.glb`
       - `godot_project/assets/round22_polish/plaza_vox/<id>_vox.glb`
  6. Renders Blender EEVEE front (+Z) and side (+X) views for every voxelized prop and composes:
       - `deliverables/round22/route_b_visual_audit/tavern_props_audit_grid.png`
       - `deliverables/round22/route_b_visual_audit/plaza_props_audit_grid.png`

Usage:
    python tools/round22/voxelize_r22_props.py [--workers 4] [--only id1,id2] [--skip-render]
    python tools/round22/voxelize_r22_props.py --inspect-raw
    python tools/round22/voxelize_r22_props.py --render-audit-only
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import math
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

import numpy as np

DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent.parent
TOOLS_R11 = PROJECT_ROOT / "tools" / "voxel_r11"
TOOLS_R21 = PROJECT_ROOT / "tools" / "round21"
PALETTE_JSON = TOOLS_R11 / "palette_v5.json"

for _p in (TOOLS_R11, TOOLS_R21):
    if str(_p) not in sys.path:
        sys.path.insert(0, str(_p))

import revoxelize_buildings_r21 as r21  # noqa: E402

RAW_DIR = PROJECT_ROOT / "scratch" / "round22_colab_raw"
DELIT_DIR = RAW_DIR / "delit"
SCRATCH_WORK_DIR = PROJECT_ROOT / "scratch" / "r22_vox_work"
SCRATCH_RAW_INSPECT = SCRATCH_WORK_DIR / "raw_inspect"
SCRATCH_RENDER_DIR = SCRATCH_WORK_DIR / "renders"

OUT_TAVERN_VOX = PROJECT_ROOT / "godot_project" / "assets" / "round22_polish" / "tavern_vox"
OUT_PLAZA_VOX = PROJECT_ROOT / "godot_project" / "assets" / "round22_polish" / "plaza_vox"
OUT_AUDIT_DIR = PROJECT_ROOT / "deliverables" / "round22" / "route_b_visual_audit"
OUT_SUMMARY_JSON = OUT_AUDIT_DIR / "r22_props_vox_summary.json"

FONT_REG = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MED = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

VOXEL_SIZE_M = 0.04

PROP_SPECS: list[dict[str, Any]] = [
    # --- Tavern Route B Furniture (8) ---
    {
        "id": "r22_tav_bar_counter",
        "group": "tavern",
        "zh_name": "橡木雕刻吧台",
        "target_whd": [2.88, 1.52, 1.12],
        "fill_bottom": True,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/tavern_props_concepts/r22_tav_bar_counter.png",
    },
    {
        "id": "r22_tav_barrel_rack",
        "group": "tavern",
        "zh_name": "三层橡木酒桶架",
        "target_whd": [1.88, 2.04, 0.96],
        "fill_bottom": False,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/tavern_props_concepts/r22_tav_barrel_rack.png",
    },
    {
        "id": "r22_tav_banquet_table",
        "group": "tavern",
        "zh_name": "乡村橡木长餐桌配长椅",
        "target_whd": [2.16, 1.04, 1.68],
        "fill_bottom": False,
        "yaw_fix_deg": 90.0,
        "concept_png": "deliverables/round22/tavern_props_concepts/r22_tav_banquet_table.png",
    },
    {
        "id": "r22_tav_fireplace",
        "group": "tavern",
        "zh_name": "暖砂岩石砌壁炉与炖锅",
        "target_whd": [1.88, 2.60, 1.16],
        "fill_bottom": True,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/tavern_props_concepts/r22_tav_fireplace.png",
    },
    {
        "id": "r22_tav_bottle_shelf",
        "group": "tavern",
        "zh_name": "高大橡木后吧酒瓶柜架",
        "target_whd": [1.84, 2.40, 0.72],
        "fill_bottom": True,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/tavern_props_concepts/r22_tav_bottle_shelf.png",
    },
    {
        "id": "r22_tav_guest_bed",
        "group": "tavern",
        "zh_name": "温馨橡木旅馆床铺",
        "target_whd": [1.52, 1.24, 2.04],
        "fill_bottom": False,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/tavern_props_concepts/r22_tav_guest_bed.png",
    },
    {
        "id": "r22_tav_nightstand_desk",
        "group": "tavern",
        "zh_name": "橡木写字台与烛台账本",
        "target_whd": [0.96, 1.16, 0.84],
        "fill_bottom": False,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/tavern_props_concepts/r22_tav_nightstand_desk.png",
    },
    {
        "id": "r22_tav_wardrobe_chest",
        "group": "tavern",
        "zh_name": "雕刻橡木衣柜与旅行箱",
        "target_whd": [2.20, 2.00, 0.88],
        "fill_bottom": True,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/tavern_props_concepts/r22_tav_wardrobe_chest.png",
    },
    # --- +24m Main Plaza Route B Props (8) ---
    {
        "id": "r22_plaza_stall_conical",
        "group": "plaza",
        "zh_name": "C2_03 四色圆锥彩棚大摊",
        "target_whd": [3.20, 3.40, 3.20],
        "fill_bottom": False,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/plaza_props_concepts/r22_plaza_stall_conical.png",
    },
    {
        "id": "r22_plaza_stall_striped_item",
        "group": "plaza",
        "zh_name": "红白条纹杂货道具摊",
        "target_whd": [3.40, 3.20, 2.80],
        "fill_bottom": False,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/plaza_props_concepts/r22_plaza_stall_striped_item.png",
    },
    {
        "id": "r22_plaza_stall_weapon",
        "group": "plaza",
        "zh_name": "青绿米白武器防具摊",
        "target_whd": [3.32, 2.92, 2.36],
        "fill_bottom": False,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/plaza_props_concepts/r22_plaza_stall_weapon.png",
    },
    {
        "id": "r22_plaza_barrel_crate_a",
        "group": "plaza",
        "zh_name": "酒桶果箱面粉袋堆叠组",
        "target_whd": [1.68, 0.96, 1.72],
        "fill_bottom": True,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/plaza_props_concepts/r22_plaza_barrel_crate_a.png",
    },
    {
        "id": "r22_plaza_cargo_cart",
        "group": "plaza",
        "zh_name": "双轮木质商队手推货车",
        "target_whd": [2.40, 1.48, 1.40],
        "fill_bottom": False,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/plaza_props_concepts/r22_plaza_cargo_cart.png",
    },
    {
        "id": "r22_plaza_stone_flowerbed",
        "group": "plaza",
        "zh_name": "雕花暖砂岩石砌花坛",
        "target_whd": [2.08, 1.00, 1.76],
        "fill_bottom": True,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/plaza_props_concepts/r22_plaza_stone_flowerbed.png",
    },
    {
        "id": "r22_plaza_park_bench",
        "group": "plaza",
        "zh_name": "雕花橡木广场长椅",
        "target_whd": [1.84, 1.12, 0.92],
        "fill_bottom": False,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/plaza_props_concepts/r22_plaza_park_bench.png",
    },
    {
        "id": "r22_plaza_notice_board",
        "group": "plaza",
        "zh_name": "红瓦顶城镇告示牌亭",
        "target_whd": [1.92, 2.48, 0.96],
        "fill_bottom": False,
        "yaw_fix_deg": 0.0,
        "concept_png": "deliverables/round22/plaza_props_concepts/r22_plaza_notice_board.png",
    },
]
SPEC_BY_ID: dict[str, dict[str, Any]] = {s["id"]: s for s in PROP_SPECS}


def _out_glb_for_spec(spec: dict[str, Any]) -> Path:
    out_dir = OUT_TAVERN_VOX if spec["group"] == "tavern" else OUT_PLAZA_VOX
    return out_dir / f"{spec['id']}_vox.glb"


def _delit_glb_for_spec(spec: dict[str, Any]) -> Path:
    p = DELIT_DIR / f"hy3d_{spec['id']}_delit.glb"
    if p.exists():
        return p
    return RAW_DIR / f"hy3d_{spec['id']}_raw.glb"


def _load_and_scale_prop_in_blender(
    input_glb: Path,
    target_whd: list[float],
    yaw_fix_deg: float = 0.0,
) -> dict[str, Any]:
    """Import de-lit GLB into Blender, apply yaw fix, scale to target_whd, ground at Y=0 & center XZ=(0,0)."""
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(input_glb))

    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH"]
    if not mesh_objs:
        raise RuntimeError(f"No MESH objects found in {input_glb}")

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active

    if abs(yaw_fix_deg) > 1e-4:
        obj.rotation_mode = "XYZ"
        obj.rotation_euler = (0.0, 0.0, math.radians(yaw_fix_deg))
        bpy.ops.object.transform_apply(rotation=True)

    coords = np.array([v.co[:] for v in obj.data.vertices], dtype=np.float32)
    mn = coords.min(axis=0)
    mx = coords.max(axis=0)
    sz = mx - mn

    inset = 0.002
    tw, th, td = float(target_whd[0]), float(target_whd[1]), float(target_whd[2])
    obj.scale = (
        (tw - 2.0 * inset) / max(float(sz[0]), 1e-6),
        (td - 2.0 * inset) / max(float(sz[1]), 1e-6),
        (th - 2.0 * inset) / max(float(sz[2]), 1e-6),
    )
    bpy.ops.object.transform_apply(scale=True)

    coords = np.array([v.co[:] for v in obj.data.vertices], dtype=np.float32)
    mn = coords.min(axis=0)
    mx = coords.max(axis=0)
    obj.location = (-0.5 * (mn[0] + mx[0]), -0.5 * (mn[1] + mx[1]), -mn[2] + inset)
    bpy.ops.object.transform_apply(location=True)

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
        "raw_blender_whd": [round(float(sz[0]), 4), round(float(sz[2]), 4), round(float(sz[1]), 4)],
    }


def _geo_clean_prop(occ: np.ndarray, passes: int = 1) -> np.ndarray:
    """Gentle prop-safe voxel cleanup: strips isolated <=1-neighbor dust while keeping thin handles/spokes/posts."""
    g = occ.copy()
    for _ in range(passes):
        p = np.pad(g, 1, mode="constant", constant_values=False)
        nbr = (
            p[:-2, 1:-1, 1:-1].astype(np.uint8)
            + p[2:, 1:-1, 1:-1].astype(np.uint8)
            + p[1:-1, :-2, 1:-1].astype(np.uint8)
            + p[1:-1, 2:, 1:-1].astype(np.uint8)
            + p[1:-1, 1:-1, :-2].astype(np.uint8)
            + p[1:-1, 1:-1, 2:].astype(np.uint8)
        )
        trim = g & (nbr <= 1)
        trim[:, 0, :] = False
        fill = (~g) & (nbr >= 5)
        g = (g & (~trim)) | fill
    return g


def process_single_prop(spec: dict[str, Any], yaw_override: float | None = None) -> dict[str, Any]:
    r21._install_pil_shim_if_needed()
    import voxel_mesh_core

    t0 = time.perf_counter()
    pid = str(spec["id"])
    src_glb = _delit_glb_for_spec(spec)
    if not src_glb.exists():
        raise FileNotFoundError(f"Missing source GLB for {pid}: {src_glb}")

    tgt = list(spec["target_whd"])
    yaw_fix = float(yaw_override if yaw_override is not None else spec.get("yaw_fix_deg", 0.0))
    gw, gh, gd = round(tgt[0] / VOXEL_SIZE_M), round(tgt[1] / VOXEL_SIZE_M), round(tgt[2] / VOXEL_SIZE_M)
    origin_voxel = (gw * 0.5, 0.0, gd * 0.5)

    scene_data = _load_and_scale_prop_in_blender(src_glb, tgt, yaw_fix_deg=yaw_fix)
    occ_surf = r21._voxelize_surface_sat(scene_data["verts_godot"], scene_data["tris"], (gw, gh, gd))
    occ = r21._flood_2d_slices(occ_surf)

    if spec.get("fill_bottom", False):
        occ[:, 0, :] |= occ[:, 1, :]

    occ = _geo_clean_prop(occ, passes=1)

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

    palette = voxel_mesh_core.load_palette(PALETTE_JSON)
    pids = palette.quantize_rgb(rgb_sm, preserve_dark_threshold=68.0)

    vox_idx = np.full((gw, gh, gd), -1, dtype=np.int16)
    vox_idx[occ] = 0
    vox_idx[ex, ey, ez] = pids
    vox_clean = r21._gauss_seidel_palette_despeckle(vox_idx, ex, ey, ez, exposed, palette, max_de=24.0, passes=3)

    out_glb = _out_glb_for_spec(spec)
    out_glb.parent.mkdir(parents=True, exist_ok=True)
    meta = voxel_mesh_core.build_and_export_voxel_glb(
        vox_idx=vox_clean,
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
            "source_glb": str(src_glb.relative_to(PROJECT_ROOT)).replace("\\", "/"),
            "yaw_fix_deg": yaw_fix,
            "fill_bottom": bool(spec.get("fill_bottom", False)),
            "target_size_m": tgt,
            "exposed_voxels": int(len(ex)),
        },
    )

    sz_m = meta["size_m"]
    w_m, h_m, d_m = float(sz_m[0]), float(sz_m[1]), float(sz_m[2])
    min_y = float(meta["aabb_min"][1])
    oop = int(meta["mesh_stats"]["out_of_palette"])
    cx_off = abs(float(meta["aabb_min"][0]) + float(meta["aabb_max"][0]))
    cz_off = abs(float(meta["aabb_min"][2]) + float(meta["aabb_max"][2]))

    if abs(min_y) > 1e-4 or oop != 0:
        raise RuntimeError(f"Spec assertion failed for {pid}: min_y={min_y}, oop={oop}")
    if any(abs(sz_m[i] - tgt[i]) > 0.121 for i in range(3)):
        raise RuntimeError(f"Target size mismatch for {pid}: got {sz_m}, expected {tgt}")

    elapsed = round(time.perf_counter() - t0, 3)
    row = {
        "id": pid,
        "group": spec["group"],
        "zh_name": spec["zh_name"],
        "glb_path": str(out_glb.relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "meta_path": str(out_glb.with_suffix(".meta.json").relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "glb_bytes": int(out_glb.stat().st_size),
        "voxel_size_m": VOXEL_SIZE_M,
        "grid_dims": meta["grid_dims"],
        "voxel_count": int(meta["voxel_count"]),
        "exposed_voxels": int(len(ex)),
        "triangles": int(meta["mesh_stats"]["triangles"]),
        "vertices": int(meta["mesh_stats"]["vertices"]),
        "raw_blender_whd": scene_data["raw_blender_whd"],
        "yaw_fix_deg": yaw_fix,
        "target_size_m": tgt,
        "size_m": sz_m,
        "w_m": w_m,
        "h_m": h_m,
        "d_m": d_m,
        "min_y": min_y,
        "center_offset_xz_m": [round(cx_off, 5), round(cz_off, 5)],
        "out_of_palette": oop,
        "fill_bottom": bool(spec.get("fill_bottom", False)),
        "elapsed_sec": elapsed,
        "passed": True,
    }
    print(
        f"[VOX DONE] {pid:28s} | size={sz_m} | tris={row['triangles']:6d} "
        f"| oop={oop} | min_y={min_y:.4f} | {elapsed:.2f}s"
    )
    return row


def _setup_audit_studio(res_x: int = 512, res_y: int = 512) -> tuple[Any, Any, Any]:
    import bpy
    from mathutils import Euler

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0.05

    world = bpy.data.worlds.new("R22PropAuditWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.91, 0.92, 0.94, 1.0)
        bg.inputs[1].default_value = 0.88

    for name, rot_deg, energy, col in [
        ("SunKey", (42, 0, 32), 2.4, (1.0, 0.96, 0.90)),
        ("SunFill", (42, 0, 212), 1.4, (0.88, 0.93, 1.0)),
    ]:
        ldata = bpy.data.lights.new(name, type="SUN")
        ldata.energy = energy
        ldata.color = col
        lobj = bpy.data.objects.new(name, ldata)
        lobj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        scene.collection.objects.link(lobj)

    target = bpy.data.objects.new("CamTarget", None)
    scene.collection.objects.link(target)
    cam_data = bpy.data.cameras.new("AuditCam")
    cam_data.lens = 45.0
    cam_data.clip_start = 0.05
    cam_data.clip_end = 200.0
    cam_obj = bpy.data.objects.new("AuditCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cns = cam_obj.constraints.new(type="TRACK_TO")
    cns.target = target
    cns.track_axis = "TRACK_NEGATIVE_Z"
    cns.up_axis = "UP_Y"
    scene.camera = cam_obj
    return scene, cam_obj, target


def _render_prop_views(glb_path: Path, out_front: Path, out_side: Path, out_iso: Path | None = None, nearest: bool = True) -> dict[str, Any]:
    import bpy
    from mathutils import Vector

    scene, cam_obj, target = _setup_audit_studio(512, 512)
    bpy.ops.import_scene.gltf(filepath=str(glb_path))
    if nearest:
        r21._force_nearest_materials()

    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for o in meshes:
        for c in o.bound_box:
            wc = o.matrix_world @ Vector(c)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)

    center = (mins + maxs) * 0.5
    size = maxs - mins
    radius = max(size.x, size.y, size.z) * 0.5
    dist = max(1.2, radius * 2.85)
    target.location = center

    def render_angle(yaw_deg: float, elev_deg: float, dest: Path) -> None:
        yr, er = math.radians(yaw_deg), math.radians(elev_deg)
        horiz = math.cos(er)
        dx = math.sin(yr) * horiz
        dy = -math.cos(yr) * horiz
        dz = math.sin(er)
        cam_obj.location = center + Vector((dx, dy, dz)) * dist
        bpy.context.view_layer.update()
        dest.parent.mkdir(parents=True, exist_ok=True)
        scene.render.filepath = str(dest)
        bpy.ops.render.render(write_still=True)

    render_angle(0.0, 14.0, out_front)
    render_angle(90.0, 14.0, out_side)
    if out_iso is not None:
        render_angle(32.0, 20.0, out_iso)

    return {
        "godot_whd": [round(float(size.x), 4), round(float(size.z), 4), round(float(size.y), 4)],
        "blender_min_z": round(float(mins.z), 4),
    }


def _inspect_raw_in_blender(selected: list[dict[str, Any]]) -> None:
    SCRATCH_RAW_INSPECT.mkdir(parents=True, exist_ok=True)
    report: dict[str, Any] = {}
    for spec in selected:
        pid = spec["id"]
        src_glb = _delit_glb_for_spec(spec)
        if not src_glb.exists():
            print(f"[RAW MISS] {src_glb}")
            continue
        info = _render_prop_views(
            src_glb,
            SCRATCH_RAW_INSPECT / f"{pid}_raw_front.png",
            SCRATCH_RAW_INSPECT / f"{pid}_raw_side.png",
            SCRATCH_RAW_INSPECT / f"{pid}_raw_iso.png",
            nearest=False,
        )
        info["target_whd"] = spec["target_whd"]
        report[pid] = info
        print(f"[RAW] {pid:28s} | raw_whd={info['godot_whd']} | target={spec['target_whd']}")
    (SCRATCH_RAW_INSPECT / "raw_inspect_report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")


def _render_all_vox_in_blender(selected: list[dict[str, Any]]) -> dict[str, dict[str, str]]:
    SCRATCH_RENDER_DIR.mkdir(parents=True, exist_ok=True)
    mpath = SCRATCH_RENDER_DIR / "vox_render_manifest.json"
    manifest: dict[str, dict[str, str]] = json.loads(mpath.read_text(encoding="utf-8")) if mpath.exists() else {}
    for spec in selected:
        pid = spec["id"]
        vox_glb = _out_glb_for_spec(spec)
        if not vox_glb.exists():
            print(f"[RENDER MISS] {vox_glb}")
            continue
        f_png = SCRATCH_RENDER_DIR / f"{pid}_front.png"
        s_png = SCRATCH_RENDER_DIR / f"{pid}_side.png"
        _render_prop_views(vox_glb, f_png, s_png, nearest=True)
        manifest[pid] = {"front": str(f_png), "side": str(s_png)}
        print(f"[RENDERED] {pid} front + side")
    mpath.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    return manifest


def _compose_audit_grid(
    group: str,
    out_path: Path,
    title_zh: str,
    subtitle_zh: str,
    summary_by_id: dict[str, dict[str, Any]],
    render_manifest: dict[str, dict[str, str]],
) -> None:
    from fontTools.ttLib import TTFont
    from PIL import Image, ImageDraw, ImageFont

    def load_font(sz: int, med: bool = False) -> ImageFont.FreeTypeFont:
        fp = FONT_MED if (med and FONT_MED.exists()) else FONT_REG
        return ImageFont.truetype(str(fp), size=sz)

    specs = [s for s in PROP_SPECS if s["group"] == group]
    cols, rows = 2, 4
    pad = 28
    gap_x, gap_y = 24, 20
    panel_s = 380
    panel_gap = 4
    card_w = panel_s * 3 + panel_gap * 2
    cap_h = 62
    card_h = panel_s + cap_h
    hdr_h = 104

    cw = pad * 2 + cols * card_w + (cols - 1) * gap_x
    ch = hdr_h + 22 + rows * card_h + (rows - 1) * gap_y + 24
    canvas = Image.new("RGB", (cw, ch), (18, 22, 30))
    d = ImageDraw.Draw(canvas)
    rec: list[str] = []

    f_title = load_font(32, med=True)
    f_sub = load_font(18)
    f_pill = load_font(13, med=True)
    f_c1 = load_font(18, med=True)
    f_c2 = load_font(15)

    def txt(pos: tuple[int, int], s: str, font: Any, fill: tuple[int, int, int]) -> None:
        rec.append(s)
        d.text(pos, s, font=font, fill=fill)

    d.rectangle([0, 0, cw, hdr_h], fill=(24, 30, 42))
    d.line([(0, hdr_h), (cw, hdr_h)], fill=(76, 96, 122), width=2)
    txt((pad, 16), title_zh, f_title, (244, 212, 134))
    txt((pad, 60), subtitle_zh, f_sub, (180, 204, 224))

    y0 = hdr_h + 22
    for idx, spec in enumerate(specs):
        pid = spec["id"]
        r_i, c_i = divmod(idx, cols)
        x = pad + c_i * (card_w + gap_x)
        y = y0 + r_i * (card_h + gap_y)

        concept_p = PROJECT_ROOT / str(spec["concept_png"])
        rm = render_manifest.get(pid, {})
        front_p = Path(rm["front"]) if rm.get("front") else Path("__missing__")
        side_p = Path(rm["side"]) if rm.get("side") else Path("__missing__")

        panels = [
            (concept_p, "2D 原概念图"),
            (front_p, "0.04m 体素正面 (+Z)"),
            (side_p, "0.04m 体素侧面 (+X)"),
        ]
        for pi, (pp, plabel) in enumerate(panels):
            px = x + pi * (panel_s + panel_gap)
            if pp.is_file():
                im = Image.open(pp).convert("RGB").resize((panel_s, panel_s), Image.Resampling.LANCZOS)
                canvas.paste(im, (px, y))
            else:
                d.rectangle([px, y, px + panel_s, y + panel_s], fill=(40, 44, 54))
            tw = int(d.textlength(plabel, font=f_pill)) + 14
            d.rounded_rectangle([px + 8, y + 8, px + 8 + tw, y + 30], radius=5, fill=(18, 24, 34), outline=(88, 168, 164), width=1)
            txt((px + 15, y + 11), plabel, f_pill, (240, 224, 160) if pi == 0 else (150, 232, 220))

        d.rectangle([x, y + panel_s, x + card_w, y + card_h], fill=(24, 30, 42))
        d.line([(x, y + panel_s), (x + card_w, y + panel_s)], fill=(76, 96, 122), width=1)
        d.rectangle([x, y, x + card_w - 1, y + card_h - 1], outline=(88, 168, 164), width=2)

        m = summary_by_id.get(pid, {})
        l1 = f"#{idx + 1} {pid} · {spec['zh_name']}"
        if m:
            l2 = (
                f"实寸 {m['w_m']:.2f}×{m['h_m']:.2f}×{m['d_m']:.2f}m | "
                f"{m['triangles']:,} tris | vox={m['voxel_count']:,} | min_y={m['min_y']:.2f} | oop={m['out_of_palette']}"
            )
        else:
            l2 = f"目标尺寸 {spec['target_whd']}m"
        txt((x + 12, y + panel_s + 7), l1, f_c1, (144, 230, 216))
        txt((x + 12, y + panel_s + 33), l2, f_c2, (234, 236, 242))

    for fp in (FONT_REG, FONT_MED):
        if fp.exists():
            cmap = TTFont(str(fp)).getBestCmap() or {}
            missing = [ch for s in rec for ch in s if not ch.isspace() and ord(ch) not in cmap]
            if missing:
                raise RuntimeError(f"Font {fp.name} missing glyphs: {missing[:12]}")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG", optimize=True)
    print(f"[AUDIT GRID] Saved {out_path} ({canvas.width}x{canvas.height})")


def _run_blender_worker_subprocess(pid: str, yaw_override: float | None = None) -> dict[str, Any]:
    cmd = [
        str(DEFAULT_BLENDER_EXE),
        "--background",
        "--python-exit-code",
        "1",
        "--python",
        str(Path(__file__).resolve()),
        "--",
        "--worker-id",
        pid,
    ]
    if yaw_override is not None:
        cmd.extend(["--yaw", str(yaw_override)])
    res = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if res.returncode != 0:
        raise RuntimeError(f"Blender worker failed for {pid}:\n{res.stdout}\n{res.stderr}")
    part_path = SCRATCH_WORK_DIR / f"{pid}_result.json"
    return json.loads(part_path.read_text(encoding="utf-8"))


def main() -> int:
    parser = argparse.ArgumentParser(description="Round 22 Route B Props Voxelization & Visual Audit Pipeline")
    parser.add_argument("--workers", type=int, default=4, help="Parallel Blender worker count")
    parser.add_argument("--only", type=str, default="", help="Comma-separated prop IDs")
    parser.add_argument("--yaw-overrides", type=str, default="", help="e.g. id1:90,id2:-90")
    parser.add_argument("--yaw", type=float, default=None, help=argparse.SUPPRESS)
    parser.add_argument("--skip-render", action="store_true")
    parser.add_argument("--inspect-raw", action="store_true", help="Render raw GLBs for orientation QC")
    parser.add_argument("--render-audit-only", action="store_true", help="Re-render audit views and grids only")
    parser.add_argument("--worker-id", type=str, default="", help=argparse.SUPPRESS)
    parser.add_argument("--render-vox-only", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args(r21._extract_argv_after_dash())

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    selected = [s for s in PROP_SPECS if (not only_set or s["id"] in only_set)]

    try:
        import bpy  # noqa: F401
        in_blender = True
    except ImportError:
        in_blender = False

    if in_blender:
        if args.inspect_raw:
            _inspect_raw_in_blender(selected)
            return 0
        if args.render_vox_only:
            _render_all_vox_in_blender(selected)
            return 0
        if args.worker_id:
            spec = SPEC_BY_ID[args.worker_id]
            row = process_single_prop(spec, yaw_override=args.yaw)
            SCRATCH_WORK_DIR.mkdir(parents=True, exist_ok=True)
            (SCRATCH_WORK_DIR / f"{args.worker_id}_result.json").write_text(
                json.dumps(row, indent=2, ensure_ascii=False),
                encoding="utf-8",
            )
            return 0
        for s in selected:
            process_single_prop(s, yaw_override=args.yaw)
        return 0

    if not DEFAULT_BLENDER_EXE.exists():
        raise FileNotFoundError(f"Blender executable not found: {DEFAULT_BLENDER_EXE}")

    if args.inspect_raw:
        cmd = [str(DEFAULT_BLENDER_EXE), "--background", "--python-exit-code", "1", "--python", str(Path(__file__).resolve()), "--", "--inspect-raw"]
        if args.only:
            cmd.extend(["--only", args.only])
        subprocess.run(cmd, check=True)
        return 0

    if args.render_audit_only:
        cmd = [str(DEFAULT_BLENDER_EXE), "--background", "--python-exit-code", "1", "--python", str(Path(__file__).resolve()), "--", "--render-vox-only"]
        if args.only:
            cmd.extend(["--only", args.only])
        subprocess.run(cmd, check=True)
        manifest = json.loads((SCRATCH_RENDER_DIR / "vox_render_manifest.json").read_text(encoding="utf-8"))
        summary_doc = json.loads(OUT_SUMMARY_JSON.read_text(encoding="utf-8")) if OUT_SUMMARY_JSON.exists() else {"props": []}
        by_id = {p["id"]: p for p in summary_doc.get("props", [])}
        _compose_audit_grid(
            "tavern",
            OUT_AUDIT_DIR / "tavern_props_audit_grid.png",
            "第二十二轮 · 酒馆 Route B 精细体素家具视觉核验总览（8 件）",
            "每行对比：原 2D 白底概念图 | 0.04m 体素正面 (+Z) | 0.04m 体素侧面 (+X) · PaletteV5 (out_of_palette=0) · min_y=0.0",
            by_id,
            manifest,
        )
        _compose_audit_grid(
            "plaza",
            OUT_AUDIT_DIR / "plaza_props_audit_grid.png",
            "第二十二轮 · +24m 主广场 Route B 精细体素道具视觉核验总览（8 件）",
            "每行对比：原 2D 白底概念图 | 0.04m 体素正面 (+Z) | 0.04m 体素侧面 (+X) · 三大摊位柱间通透 (fill_bottom=False) · min_y=0.0",
            by_id,
            manifest,
        )
        return 0

    yaw_map: dict[str, float] = {}
    if args.yaw_overrides:
        for item in args.yaw_overrides.split(","):
            if ":" in item:
                k, v = item.split(":", 1)
                yaw_map[k.strip()] = float(v.strip())

    t_start = time.perf_counter()
    SCRATCH_WORK_DIR.mkdir(parents=True, exist_ok=True)
    OUT_TAVERN_VOX.mkdir(parents=True, exist_ok=True)
    OUT_PLAZA_VOX.mkdir(parents=True, exist_ok=True)
    OUT_AUDIT_DIR.mkdir(parents=True, exist_ok=True)

    results_map: dict[str, dict[str, Any]] = {}
    max_w = max(1, min(int(args.workers), len(selected)))
    with concurrent.futures.ThreadPoolExecutor(max_workers=max_w) as pool:
        futs = {pool.submit(_run_blender_worker_subprocess, s["id"], yaw_map.get(s["id"])): s["id"] for s in selected}
        for fut in concurrent.futures.as_completed(futs):
            pid = futs[fut]
            results_map[pid] = fut.result()

    ordered = [results_map[s["id"]] for s in selected]
    if only_set and OUT_SUMMARY_JSON.exists():
        old = {p["id"]: p for p in json.loads(OUT_SUMMARY_JSON.read_text(encoding="utf-8")).get("props", [])}
        for r in ordered:
            old[r["id"]] = r
        ordered = [old[s["id"]] for s in PROP_SPECS if s["id"] in old]

    total_sec = round(time.perf_counter() - t_start, 3)
    summary_doc = {
        "voxel_size_m": VOXEL_SIZE_M,
        "palette_json": str(PALETTE_JSON.relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "all_passed": all(p.get("passed", False) for p in ordered) and len(ordered) == len(PROP_SPECS),
        "count": len(ordered),
        "total_wall_sec": total_sec,
        "total_triangles": sum(p["triangles"] for p in ordered),
        "props": ordered,
    }
    OUT_SUMMARY_JSON.write_text(json.dumps(summary_doc, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[JSON] Wrote {OUT_SUMMARY_JSON} ({len(ordered)} props, {total_sec:.2f}s)")

    if not args.skip_render:
        subprocess.run(
            [str(DEFAULT_BLENDER_EXE), "--background", "--python-exit-code", "1", "--python", str(Path(__file__).resolve()), "--", "--render-vox-only"],
            check=True,
        )
        manifest = json.loads((SCRATCH_RENDER_DIR / "vox_render_manifest.json").read_text(encoding="utf-8"))
        by_id = {p["id"]: p for p in ordered}
        _compose_audit_grid(
            "tavern",
            OUT_AUDIT_DIR / "tavern_props_audit_grid.png",
            "第二十二轮 · 酒馆 Route B 精细体素家具视觉核验总览（8 件）",
            "每行对比：原 2D 白底概念图 | 0.04m 体素正面 (+Z) | 0.04m 体素侧面 (+X) · PaletteV5 (out_of_palette=0) · min_y=0.0",
            by_id,
            manifest,
        )
        _compose_audit_grid(
            "plaza",
            OUT_AUDIT_DIR / "plaza_props_audit_grid.png",
            "第二十二轮 · +24m 主广场 Route B 精细体素道具视觉核验总览（8 件）",
            "每行对比：原 2D 白底概念图 | 0.04m 体素正面 (+Z) | 0.04m 体素侧面 (+X) · 三大摊位柱间通透 (fill_bottom=False) · min_y=0.0",
            by_id,
            manifest,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
