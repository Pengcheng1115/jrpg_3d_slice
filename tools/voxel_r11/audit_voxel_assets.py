#!/usr/bin/env python3
"""Round 11 Voxel Asset Audit & Visual Lineup Renderer.

1. Recursively scans godot_project/assets/voxel_r11/ for all *.meta.json files
   (chars/, monsters/, buildings/, props/ if present) and validates companion .glb binaries:
     - voxel_size_m == 0.04
     - out_of_palette == 0 (all TEXCOORD_0 map strictly within palette_v5.json)
     - aabb_min[1] == 0.0 (grounded at y=0, except centered windmill_blades_vox hub)
     - voxel_aren_rigged.glb contains non-empty idle, walk, attack, hit animations
2. Invokes Blender 5.2.1 EEVEE to render:
     - deliverables/round11_voxel_validation/voxel_lineup_and_concept_audit.png
       (Left: 2D concept art | Mid: 3D voxel front | Right: +90 deg side for slime & wolf)
     - deliverables/round11_voxel_validation/voxel_cast_lineup.png
       (All 5 characters + 3 monsters lined up side-by-side at true 1:1 0.04m scale)
3. Writes/merges the audit summary JSON into deliverables/round11_voxel_validation/pipeline_metrics.json.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import subprocess
import sys
from pathlib import Path
from typing import Any


DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent.parent
VOXEL_ASSETS_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11"
PALETTE_JSON = SCRIPT_DIR / "palette_v5.json"
DELIVERABLES_DIR = PROJECT_ROOT / "deliverables" / "round11_voxel_validation"
SCRATCH_RENDER_DIR = PROJECT_ROOT / "scratch" / "r11_voxel_audit_renders"
OUT_CONCEPT_AUDIT_PNG = DELIVERABLES_DIR / "voxel_lineup_and_concept_audit.png"
OUT_CAST_LINEUP_PNG = DELIVERABLES_DIR / "voxel_cast_lineup.png"
OUT_METRICS_JSON = DELIVERABLES_DIR / "pipeline_metrics.json"

CAST_SPECS: list[dict[str, Any]] = [
    {
        "id": "aren",
        "zh_name": "艾伦",
        "en_name": "Aren",
        "role": "主角剑士 (11骨+4动作)",
        "glb_rel": "godot_project/assets/voxel_r11/chars/voxel_aren_rigged.glb",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_aren_rigged.meta.json",
        "concept_candidates": ["assets/concept_art/round3_aren_3view/aren_front.png"],
        "extra_side": False,
        "lineup_x": -3.30,
    },
    {
        "id": "baron",
        "zh_name": "巴隆",
        "en_name": "Baron",
        "role": "重装铁卫",
        "glb_rel": "godot_project/assets/voxel_r11/chars/voxel_baron.glb",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_baron.meta.json",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/baron_front.png"],
        "extra_side": False,
        "lineup_x": -1.80,
    },
    {
        "id": "morris",
        "zh_name": "莫里斯",
        "en_name": "Morris",
        "role": "晨风镇长",
        "glb_rel": "godot_project/assets/voxel_r11/chars/voxel_morris.glb",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_morris.meta.json",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/morris_front.png"],
        "extra_side": False,
        "lineup_x": -0.55,
    },
    {
        "id": "lina",
        "zh_name": "莉娜",
        "en_name": "Lina",
        "role": "白魔导士",
        "glb_rel": "godot_project/assets/voxel_r11/chars/voxel_lina.glb",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_lina.meta.json",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/lina_front.png"],
        "extra_side": False,
        "lineup_x": 0.60,
    },
    {
        "id": "mia",
        "zh_name": "米娅",
        "en_name": "Mia",
        "role": "面包少女",
        "glb_rel": "godot_project/assets/voxel_r11/chars/voxel_mia.glb",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_mia.meta.json",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/mia_front.png"],
        "extra_side": False,
        "lineup_x": 1.65,
    },
    {
        "id": "slime",
        "zh_name": "逆流史莱姆",
        "en_name": "Slime",
        "role": "双芽史莱姆",
        "glb_rel": "godot_project/assets/voxel_r11/monsters/voxel_slime.glb",
        "meta_rel": "godot_project/assets/voxel_r11/monsters/voxel_slime.meta.json",
        "concept_candidates": [
            "assets/concept_art/round4_part2/3d_refs/slime_front_ortho.png",
            "assets/concept_art/round4_part2/3d_refs/slime_front.png",
        ],
        "extra_side": True,
        "lineup_x": 2.60,
    },
    {
        "id": "skeleton_warrior",
        "zh_name": "骸骨战士",
        "en_name": "Skeleton",
        "role": "镂空肋骨+剑盾",
        "glb_rel": "godot_project/assets/voxel_r11/monsters/voxel_skeleton_warrior.glb",
        "meta_rel": "godot_project/assets/voxel_r11/monsters/voxel_skeleton_warrior.meta.json",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/skeleton_warrior_front.png"],
        "extra_side": False,
        "lineup_x": 3.70,
    },
    {
        "id": "wolf",
        "zh_name": "狂化灰狼",
        "en_name": "Wolf",
        "role": "四足荒原狼",
        "glb_rel": "godot_project/assets/voxel_r11/monsters/voxel_wolf.glb",
        "meta_rel": "godot_project/assets/voxel_r11/monsters/voxel_wolf.meta.json",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/wolf_front.png"],
        "extra_side": True,
        "lineup_x": 4.90,
    },
]

HUB_CENTERED_IDS = {
    "windmill_blades_vox",
    "windmill_blades",
    "waterwheel_vox",
    "int_clockwork_gear_vox",
    "voxel_windbell_glider",
}
REQUIRED_AREN_ANIMS = ["idle", "walk", "attack", "hit", "jump", "climb", "glide"]
NPC_MAX_TRIS = 6500
SRGB_CAP_STRICT = 230


def _extract_argv_after_dash() -> list[str]:
    if "--" in sys.argv:
        return sys.argv[sys.argv.index("--") + 1 :]
    return sys.argv[1:]


def _inspect_glb_binary(glb_path: Path, palette_count: int) -> dict[str, Any]:
    """Directly parse any glTF 2.0 .glb to verify palette UVs, Y-bottom AABB, triangles, and animations."""
    import numpy as np

    raw = glb_path.read_bytes()
    magic, version, total_len = struct.unpack("<III", raw[:12])
    if magic != 0x46546C67 or version != 2 or total_len != len(raw):
        raise ValueError(f"Invalid GLB header: {glb_path}")
    j_len, j_type = struct.unpack("<II", raw[12:20])
    if j_type != 0x4E4F534A:
        raise ValueError(f"Missing JSON chunk: {glb_path}")
    doc = json.loads(raw[20 : 20 + j_len].decode("utf-8"))
    b_off = 20 + j_len
    b_len, b_type = struct.unpack("<II", raw[b_off : b_off + 8])
    if b_type != 0x004E4942:
        raise ValueError(f"Missing BIN chunk: {glb_path}")
    buf = raw[b_off + 8 : b_off + 8 + b_len]

    bvs = doc["bufferViews"]
    accs = doc["accessors"]
    nodes = doc.get("nodes", [])
    parent_of: dict[int, int] = {}
    for ni, nd in enumerate(nodes):
        for ch in nd.get("children", []):
            parent_of[ch] = ni

    def node_local_mat(nd: dict[str, Any]) -> Any:
        if "matrix" in nd:
            return np.array(nd["matrix"], dtype=np.float64).reshape(4, 4).T
        t = nd.get("translation", [0.0, 0.0, 0.0])
        r = nd.get("rotation", [0.0, 0.0, 0.0, 1.0])
        s = nd.get("scale", [1.0, 1.0, 1.0])
        x, y, z, w = r
        rm = np.array(
            [
                [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 0],
                [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 0],
                [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y), 0],
                [0, 0, 0, 1],
            ],
            dtype=np.float64,
        )
        rm = rm @ np.diag([s[0], s[1], s[2], 1.0])
        rm[:3, 3] = t
        return rm

    def node_world_mat(ni: int) -> Any:
        m = node_local_mat(nodes[ni])
        cur = ni
        while cur in parent_of:
            cur = parent_of[cur]
            m = node_local_mat(nodes[cur]) @ m
        return m

    world_pts = []
    total_verts = 0
    total_tris = 0
    out_of_palette = 0

    for ni, nd in enumerate(nodes):
        if "mesh" not in nd:
            continue
        wm = node_world_mat(ni)
        mesh = doc["meshes"][nd["mesh"]]
        for prim in mesh["primitives"]:
            attrs = prim["attributes"]
            a_pos = accs[attrs["POSITION"]]
            bv_pos = bvs[a_pos["bufferView"]]
            pos = np.frombuffer(
                buf,
                dtype="<f4",
                count=a_pos["count"] * 3,
                offset=bv_pos["byteOffset"] + a_pos.get("byteOffset", 0),
            ).reshape(-1, 3)
            hom = np.concatenate([pos, np.ones((pos.shape[0], 1), dtype=np.float32)], axis=1)
            world_pts.append((hom @ wm.T)[:, :3])
            total_verts += int(pos.shape[0])

            a_idx = accs[prim["indices"]]
            bv_idx = bvs[a_idx["bufferView"]]
            idx_dt = {5123: "<u2", 5125: "<u4"}[a_idx["componentType"]]
            idx = np.frombuffer(
                buf,
                dtype=idx_dt,
                count=a_idx["count"],
                offset=bv_idx["byteOffset"] + a_idx.get("byteOffset", 0),
            )
            total_tris += int(idx.shape[0]) // 3

            if "TEXCOORD_0" in attrs:
                a_uv = accs[attrs["TEXCOORD_0"]]
                bv_uv = bvs[a_uv["bufferView"]]
                uv = np.frombuffer(
                    buf,
                    dtype="<f4",
                    count=a_uv["count"] * 2,
                    offset=bv_uv["byteOffset"] + a_uv.get("byteOffset", 0),
                ).reshape(-1, 2)
                cols = np.rint(uv[:, 0] * 8.0 - 0.5).astype(np.int32)
                rows = np.rint(uv[:, 1] * 8.0 - 0.5).astype(np.int32)
                pids = rows * 8 + cols
                bad = (cols < 0) | (cols >= 8) | (rows < 0) | (rows >= 8) | (pids < 0) | (pids >= palette_count)
                out_of_palette += int(np.sum(bad))

    all_wp = np.concatenate(world_pts, axis=0)
    anims: dict[str, dict[str, Any]] = {}
    for anim in doc.get("animations", []):
        aname = anim.get("name", "")
        max_t = 0.0
        for smp in anim.get("samplers", []):
            t_acc = accs[smp["input"]]
            if "max" in t_acc and t_acc["max"]:
                max_t = max(max_t, float(t_acc["max"][0]))
        anims[aname] = {
            "channels": len(anim.get("channels", [])),
            "samplers": len(anim.get("samplers", [])),
            "duration_sec": round(max_t, 4),
        }

    return {
        "vertices": total_verts,
        "triangles": total_tris,
        "aabb_min": [round(float(x), 4) for x in all_wp.min(axis=0).tolist()],
        "aabb_max": [round(float(x), 4) for x in all_wp.max(axis=0).tolist()],
        "out_of_palette": out_of_palette,
        "animations": anims,
    }


def audit_all_meta_files() -> dict[str, Any]:
    """Scan all *.meta.json under godot_project/assets/voxel_r11/ and validate every GLB."""
    pal_doc = json.loads(PALETTE_JSON.read_text(encoding="utf-8"))
    palette_count = len(pal_doc["colors"])
    pal_max_rgb = {int(e["id"]): int(max(e["rgb"])) for e in pal_doc["colors"]}

    meta_paths = sorted(VOXEL_ASSETS_DIR.rglob("*.meta.json"))
    entries: list[dict[str, Any]] = []
    all_passed = True

    for mp in meta_paths:
        meta = json.loads(mp.read_text(encoding="utf-8"))
        asset_id = str(meta.get("id", mp.stem))
        glb_name = str(meta.get("glb_file", mp.with_suffix("").stem + ".glb"))
        glb_path = mp.parent / glb_name
        rel_dir = str(mp.parent.relative_to(VOXEL_ASSETS_DIR)).replace("\\", "/")
        is_npc = rel_dir == "npcs" or meta.get("category") == "npcs"

        errors: list[str] = []
        vs = float(meta.get("voxel_size_m", -1.0))
        if abs(vs - 0.04) > 1e-6:
            errors.append(f"voxel_size_m={vs} != 0.04")

        aabb_min = meta.get("aabb_min", [None, None, None])
        is_hub_centered = asset_id in HUB_CENTERED_IDS or glb_name.startswith("windmill_blades")
        if not is_hub_centered:
            if aabb_min[1] is None or abs(float(aabb_min[1])) > 1e-4:
                errors.append(f"meta aabb_min[1]={aabb_min[1]} != 0.0")

        meta_oop = int(meta.get("mesh_stats", {}).get("out_of_palette", -1))
        if meta_oop != 0:
            errors.append(f"meta out_of_palette={meta_oop} != 0")

        used_ids = [int(pid) for pid in meta.get("used_palette_indices", [])]
        computed_max_srgb = max((pal_max_rgb.get(pid, 255) for pid in used_ids), default=0)
        if is_npc:
            if meta.get("category") != "npcs":
                errors.append(f"npc category={meta.get('category')} != 'npcs'")
            meta_srgb = int(meta.get("max_srgb", computed_max_srgb))
            if computed_max_srgb > SRGB_CAP_STRICT or meta_srgb > SRGB_CAP_STRICT:
                errors.append(f"npc max_srgb={max(computed_max_srgb, meta_srgb)} > {SRGB_CAP_STRICT}")

        glb_check: dict[str, Any] = {}
        if not glb_path.exists():
            errors.append(f"missing glb: {glb_path.name}")
        else:
            glb_check = _inspect_glb_binary(glb_path, palette_count)
            if glb_check["out_of_palette"] != 0:
                errors.append(f"glb out_of_palette={glb_check['out_of_palette']} != 0")
            if not is_hub_centered and abs(float(glb_check["aabb_min"][1])) > 1e-4:
                errors.append(f"glb aabb_min[1]={glb_check['aabb_min'][1]} != 0.0")
            if is_npc and int(glb_check.get("triangles", 0)) > NPC_MAX_TRIS:
                errors.append(f"npc triangles={glb_check['triangles']} > {NPC_MAX_TRIS}")

            if glb_name == "voxel_aren_rigged.glb":
                anims = glb_check.get("animations", {})
                for req in REQUIRED_AREN_ANIMS:
                    if req not in anims:
                        errors.append(f"missing required animation '{req}'")
                    elif anims[req]["duration_sec"] <= 0.0 or anims[req]["samplers"] <= 0:
                        errors.append(f"empty animation '{req}'")

        passed = len(errors) == 0
        if not passed:
            all_passed = False

        entries.append(
            {
                "id": asset_id,
                "folder": rel_dir,
                "meta_rel": str(mp.relative_to(PROJECT_ROOT)).replace("\\", "/"),
                "glb_rel": str(glb_path.relative_to(PROJECT_ROOT)).replace("\\", "/"),
                "voxel_size_m": vs,
                "grid_dims": meta.get("grid_dims"),
                "voxel_count": meta.get("voxel_count"),
                "triangles": glb_check.get("triangles", meta.get("mesh_stats", {}).get("triangles")),
                "aabb_min": glb_check.get("aabb_min", aabb_min),
                "aabb_max": glb_check.get("aabb_max", meta.get("aabb_max")),
                "size_m": meta.get("size_m"),
                "out_of_palette": glb_check.get("out_of_palette", meta_oop),
                "animations": list(glb_check.get("animations", {}).keys()),
                "hub_centered_exempt": is_hub_centered,
                "passed": passed,
                "errors": errors,
            }
        )

    folders_present = sorted({e["folder"] for e in entries})
    return {
        "all_passed": all_passed,
        "total_assets_checked": len(entries),
        "folders_present": folders_present,
        "aren_rigged_animations_verified": all(
            e["passed"] for e in entries if e["glb_rel"].endswith("voxel_aren_rigged.glb")
        ),
        "assets": entries,
    }


def _blender_setup_studio_scene(res_x: int, res_y: int) -> tuple[Any, Any]:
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

    world = bpy.data.worlds.new("VoxelAuditWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.94, 0.92, 0.88, 1.0)
        bg.inputs[1].default_value = 0.85

    sun_key = bpy.data.lights.new("WarmSunKey", type="SUN")
    sun_key.energy = 2.6
    sun_key.color = (1.0, 0.96, 0.90)
    sun_key.angle = math.radians(3.5)
    key_obj = bpy.data.objects.new("WarmSunKey", sun_key)
    scene.collection.objects.link(key_obj)
    key_obj.rotation_euler = Euler((math.radians(46), 0.0, math.radians(-32)), "XYZ")

    sun_fill = bpy.data.lights.new("SkyFill", type="SUN")
    sun_fill.energy = 1.05
    sun_fill.color = (0.86, 0.92, 1.0)
    fill_obj = bpy.data.objects.new("SkyFill", sun_fill)
    scene.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = Euler((math.radians(-30), 0.0, math.radians(145)), "XYZ")

    target = bpy.data.objects.new("CamTarget", None)
    scene.collection.objects.link(target)

    cam_data = bpy.data.cameras.new("AuditCam")
    cam_data.lens = 50.0
    cam_data.sensor_width = 36.0
    cam_obj = bpy.data.objects.new("AuditCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cns = cam_obj.constraints.new(type="TRACK_TO")
    cns.target = target
    cns.track_axis = "TRACK_NEGATIVE_Z"
    cns.up_axis = "UP_Y"
    scene.camera = cam_obj
    return cam_obj, target


def _blender_force_nearest_textures() -> None:
    import bpy

    for mat in bpy.data.materials:
        if mat and mat.use_nodes and mat.node_tree:
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE":
                    node.interpolation = "Closest"
                    node.extension = "EXTEND"


def _blender_eval_bounds() -> tuple[Any, Any]:
    import bpy
    from mathutils import Vector

    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    bmin = Vector((1e9, 1e9, 1e9))
    bmax = Vector((-1e9, -1e9, -1e9))
    for obj in bpy.data.objects:
        if obj.type != "MESH" or obj.name.startswith("StudioFloor"):
            continue
        eo = obj.evaluated_get(deps)
        me = eo.to_mesh()
        mw = eo.matrix_world
        for v in me.vertices:
            wp = mw @ v.co
            bmin.x = min(bmin.x, wp.x)
            bmin.y = min(bmin.y, wp.y)
            bmin.z = min(bmin.z, wp.z)
            bmax.x = max(bmax.x, wp.x)
            bmax.y = max(bmax.y, wp.y)
            bmax.z = max(bmax.z, wp.z)
        eo.to_mesh_clear()
    return bmin, bmax


def _blender_render_isolated_views() -> dict[str, dict[str, str]]:
    """Render front (and +90 deg side for slime & wolf) views of each voxel GLB."""
    import bpy

    SCRATCH_RENDER_DIR.mkdir(parents=True, exist_ok=True)
    rendered: dict[str, dict[str, str]] = {}

    for spec in CAST_SPECS:
        aid = spec["id"]
        glb_abs = PROJECT_ROOT / spec["glb_rel"]
        if not glb_abs.exists():
            continue

        cam_obj, target = _blender_setup_studio_scene(512, 512)
        bpy.ops.import_scene.gltf(filepath=str(glb_abs), disable_bone_shape=True)
        _blender_force_nearest_textures()

        # Keep Aren in Rest Pose for crisp A-pose 1:1 comparison with aren_front.png
        for arm in [o for o in bpy.data.objects if o.type == "ARMATURE"]:
            arm.data.pose_position = "REST"

        bmin, bmax = _blender_eval_bounds()
        center = 0.5 * (bmin + bmax)
        spans = bmax - bmin
        target.location = center

        def snap_view(yaw_deg: float, elev_deg: float, out_path: Path) -> None:
            tan_half = 18.0 / 50.0
            yr = math.radians(yaw_deg)
            er = math.radians(elev_deg)
            proj_w = abs(spans.x * math.cos(yr)) + abs(spans.y * math.sin(yr))
            proj_h = max(spans.z, 0.1)
            depth = abs(spans.y * math.cos(yr)) + abs(spans.x * math.sin(yr))
            dist = max(1.3, max(proj_w, proj_h) / (2.0 * tan_half * 0.78) + 0.50 * depth)
            horiz = dist * math.cos(er)
            cam_obj.location = (
                center.x + horiz * math.sin(yr),
                center.y - horiz * math.cos(yr),
                center.z + dist * math.sin(er),
            )
            bpy.context.scene.render.filepath = str(out_path)
            bpy.ops.render.render(write_still=True)

        front_png = SCRATCH_RENDER_DIR / f"{aid}_vox_front.png"
        snap_view(0.0, 6.0, front_png)
        paths = {"front": str(front_png)}

        if spec["extra_side"]:
            side_png = SCRATCH_RENDER_DIR / f"{aid}_vox_side90.png"
            snap_view(90.0, 6.0, side_png)
            paths["side90"] = str(side_png)

        # Also render Aren's 4 animation key poses (idle, walk, attack, hit) into scratch for QA
        if aid == "aren":
            for arm in [o for o in bpy.data.objects if o.type == "ARMATURE"]:
                arm.data.pose_position = "POSE"
                for aname, fr_pick in [("idle", 15), ("walk", 15), ("attack", 16), ("hit", 5)]:
                    act = bpy.data.actions.get(aname)
                    if act is None and arm.animation_data and arm.animation_data.nla_tracks:
                        for tr in arm.animation_data.nla_tracks:
                            if tr.name == aname and tr.strips:
                                act = tr.strips[0].action
                                break
                    if act is not None:
                        arm.animation_data.action = act
                        if hasattr(arm.animation_data, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
                            arm.animation_data.action_slot = act.slots[0]
                        bpy.context.scene.frame_set(fr_pick)
                        bpy.context.view_layer.update()
                        snap_view(22.0, 10.0, SCRATCH_RENDER_DIR / f"aren_anim_{aname}.png")

        rendered[aid] = paths

    return rendered


def _blender_render_cast_lineup() -> tuple[Path, dict[str, float]]:
    """Render all 5 characters + 3 monsters side-by-side at true 1:1 scale on a warm studio stage."""
    import bmesh
    import bpy
    from bpy_extras.object_utils import world_to_camera_view
    from mathutils import Vector

    SCRATCH_RENDER_DIR.mkdir(parents=True, exist_ok=True)
    cam_obj, target = _blender_setup_studio_scene(1920, 760)
    cam_obj.data.lens = 58.0

    # Add subtle warm matte ground plinth (kept below ACES blowout)
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=10.0)
    floor_me = bpy.data.meshes.new("StudioFloorMesh")
    bm.to_mesh(floor_me)
    bm.free()
    floor_obj = bpy.data.objects.new("StudioFloor", floor_me)
    floor_obj.location = (0.85, 0.0, -0.001)
    bpy.context.scene.collection.objects.link(floor_obj)
    fmat = bpy.data.materials.new("StudioFloorMat")
    fmat.use_nodes = True
    bsdf = fmat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.58, 0.54, 0.48, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.95
    floor_obj.data.materials.append(fmat)

    for spec in CAST_SPECS:
        aid = spec["id"]
        glb_abs = PROJECT_ROOT / spec["glb_rel"]
        if not glb_abs.exists():
            continue
        pre = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(glb_abs), disable_bone_shape=True)
        new_objs = [o for o in bpy.data.objects if o not in pre]
        roots = [o for o in new_objs if o.parent is None]
        for r in roots:
            r.location.x += float(spec["lineup_x"])
        for o in new_objs:
            if o.type == "ARMATURE":
                o.data.pose_position = "REST"
                # Set Aren to idle frame 0 in lineup so he stands cleanly grounded with sword ready
                if aid == "aren" and o.animation_data:
                    act = bpy.data.actions.get("idle")
                    if act:
                        o.data.pose_position = "POSE"
                        o.animation_data.action = act
                        if hasattr(o.animation_data, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
                            o.animation_data.action_slot = act.slots[0]
                        bpy.context.scene.frame_set(0)

    _blender_force_nearest_textures()
    bmin, bmax = _blender_eval_bounds()
    center = Vector((0.5 * (bmin.x + bmax.x), 0.5 * (bmin.y + bmax.y), 0.48 * (bmin.z + bmax.z)))
    span_x = max(2.0, bmax.x - bmin.x)
    target.location = center
    dist = (span_x * 0.56) / (18.0 / 58.0) + 1.2
    elev = math.radians(8.5)
    yaw = math.radians(2.0)
    horiz = dist * math.cos(elev)
    cam_obj.location = (
        center.x + horiz * math.sin(yaw),
        center.y - horiz * math.cos(yaw),
        center.z + dist * math.sin(elev),
    )
    bpy.context.view_layer.update()

    screen_x_fracs: dict[str, float] = {}
    for spec in CAST_SPECS:
        uv = world_to_camera_view(bpy.context.scene, cam_obj, Vector((float(spec["lineup_x"]), 0.0, 0.0)))
        screen_x_fracs[spec["id"]] = float(uv.x)

    out_raw = SCRATCH_RENDER_DIR / "cast_lineup_raw.png"
    bpy.context.scene.render.filepath = str(out_raw)
    bpy.ops.render.render(write_still=True)
    return out_raw, screen_x_fracs


def _load_cjk_font(size: int) -> Any:
    from PIL import ImageFont

    candidates = [
        PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Medium.ttf",
        Path(r"C:\Windows\Fonts\msyhbd.ttc"),
        Path(r"C:\Windows\Fonts\msyh.ttc"),
        Path(r"C:\Windows\Fonts\simhei.ttf"),
    ]
    for fp in candidates:
        if fp.exists():
            try:
                return ImageFont.truetype(str(fp), size)
            except OSError:
                continue
    return ImageFont.load_default()


def _compose_outputs(
    rendered_views: dict[str, dict[str, str]],
    raw_lineup: Path,
    screen_x_fracs: dict[str, float],
    audit_summary: dict[str, Any],
) -> None:
    from PIL import Image, ImageDraw

    DELIVERABLES_DIR.mkdir(parents=True, exist_ok=True)
    meta_by_id = {e["id"]: e for e in audit_summary["assets"]}

    f_title = _load_cjk_font(30)
    f_sub = _load_cjk_font(18)
    f_card = _load_cjk_font(20)
    f_small = _load_cjk_font(15)

    # 1. Compose voxel_lineup_and_concept_audit.png
    tile = 320
    gap = 10
    card_pad = 14
    card_hdr = 56
    col_gap = 26
    margin_x = 28
    header_h = 84

    two_col_specs = [s for s in CAST_SPECS if not s["extra_side"]]
    three_col_specs = [s for s in CAST_SPECS if s["extra_side"]]

    two_card_w = tile * 2 + gap + card_pad * 2
    three_card_w = tile * 3 + gap * 2 + card_pad * 2
    canvas_w = max(margin_x * 2 + two_card_w * 2 + col_gap, margin_x * 2 + three_card_w)
    row_h = tile + card_hdr + card_pad * 2 + 18
    two_rows = (len(two_col_specs) + 1) // 2
    canvas_h = header_h + two_rows * row_h + len(three_col_specs) * row_h + 24

    canvas = Image.new("RGB", (canvas_w, canvas_h), (244, 239, 230))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, canvas_w, 72], fill=(38, 34, 32))
    draw.text(
        (margin_x, 12),
        "第十一轮 精细体素 (0.04m / 56色) 角色与怪物视觉辨识门禁审计",
        fill=(250, 244, 232),
        font=f_title,
    )
    draw.text(
        (margin_x, 46),
        "左列: 2D 原画参考 | 中列: 体素正面渲染 | 史莱姆与灰狼右列附 +90° 侧面渲染 | 全部量化至 palette_v5.json (out_of_palette=0)",
        fill=(216, 206, 190),
        font=f_small,
    )

    def fit_sq(img_path: Path, bg=(250, 248, 244)) -> Image.Image:
        im = Image.open(img_path).convert("RGBA")
        # Preserve aspect ratio inside square tile
        scale = min((tile - 12) / max(1, im.width), (tile - 12) / max(1, im.height))
        nw = max(1, int(round(im.width * scale)))
        nh = max(1, int(round(im.height * scale)))
        rs = im.resize((nw, nh), Image.Resampling.LANCZOS)
        out = Image.new("RGBA", (tile, tile), bg + (255,))
        out.paste(rs, ((tile - nw) // 2, (tile - nh) // 2), rs)
        return out.convert("RGB")

    def draw_card(spec: dict[str, Any], x0: int, y0: int, card_w: int) -> None:
        aid = spec["id"]
        m = meta_by_id.get(aid, {})
        dims = m.get("grid_dims", [0, 0, 0])
        tris = m.get("triangles", 0)
        vox = m.get("voxel_count", 0)
        sz = m.get("size_m", [0, 0, 0])
        passed = m.get("passed", False)
        outline = (62, 138, 84) if passed else (188, 64, 54)
        draw.rectangle([x0, y0, x0 + card_w, y0 + tile + card_hdr + card_pad * 2], fill=(255, 253, 249), outline=outline, width=3)

        title = f"{spec['zh_name']} ({spec['en_name']}) · {spec['role']}"
        sub = f"体素 {dims[0]}×{dims[1]}×{dims[2]} ({sz[0]:.2f}×{sz[1]:.2f}×{sz[2]:.2f}m) | {vox} 体素 | {tris} 三角面 | {'PASS' if passed else 'FAIL'}"
        draw.text((x0 + card_pad, y0 + 8), title, fill=(42, 34, 28), font=f_card)
        draw.text((x0 + card_pad, y0 + 34), sub, fill=(88, 76, 64), font=f_small)

        c_rel = next((c for c in spec["concept_candidates"] if (PROJECT_ROOT / c).exists()), None)
        imgs: list[tuple[str, Path]] = []
        if c_rel:
            imgs.append(("2D 原画参考", PROJECT_ROOT / c_rel))
        vpaths = rendered_views.get(aid, {})
        if "front" in vpaths:
            imgs.append(("体素正面 (+Z)", Path(vpaths["front"])))
        if spec["extra_side"] and "side90" in vpaths:
            imgs.append(("体素侧面 (+90°)", Path(vpaths["side90"])))

        iy = y0 + card_hdr + card_pad
        for idx_p, (cap, ipath) in enumerate(imgs):
            ix = x0 + card_pad + idx_p * (tile + gap)
            canvas.paste(fit_sq(ipath), (ix, iy))
            draw.rectangle([ix, iy, ix + tile, iy + tile], outline=(218, 210, 196), width=1)
            draw.rectangle([ix + 6, iy + tile - 26, ix + 132, iy + tile - 6], fill=(42, 36, 32))
            draw.text((ix + 12, iy + tile - 24), cap, fill=(248, 242, 232), font=f_small)

    for idx, spec in enumerate(two_col_specs):
        col = idx % 2
        row = idx // 2
        x0 = margin_x + col * (two_card_w + col_gap)
        y0 = header_h + row * row_h
        draw_card(spec, x0, y0, two_card_w)

    for idx, spec in enumerate(three_col_specs):
        x0 = (canvas_w - three_card_w) // 2
        y0 = header_h + two_rows * row_h + idx * row_h
        draw_card(spec, x0, y0, three_card_w)

    canvas.save(OUT_CONCEPT_AUDIT_PNG, "PNG")
    print(f"[AUDIT PNG] Wrote {OUT_CONCEPT_AUDIT_PNG}")

    # 2. Compose voxel_cast_lineup.png with crisp header + bottom height ruler labels
    raw_im = Image.open(raw_lineup).convert("RGB")
    lh_top = 74
    lh_bot = 82
    l_canvas = Image.new("RGB", (raw_im.width, raw_im.height + lh_top + lh_bot), (242, 236, 224))
    ldraw = ImageDraw.Draw(l_canvas)
    ldraw.rectangle([0, 0, raw_im.width, lh_top], fill=(38, 34, 32))
    ldraw.text(
        (28, 12),
        "第十一轮 精细体素全员同比例一字排开对比 (统一尺度 VOXEL_SIZE = 0.04m)",
        fill=(250, 244, 232),
        font=f_title,
    )
    ldraw.text(
        (28, 46),
        "从左至右: 艾伦(40体素/1.60m) · 巴隆(44体素/1.76m) · 莫里斯(42体素/1.68m) · 莉娜(38体素/1.52m) · 米娅(38体素/1.52m) · 史莱姆(23体素/0.92m) · 骸骨战士(42体素/1.68m) · 狂化灰狼(26体素/1.04m)",
        fill=(216, 206, 190),
        font=f_small,
    )
    l_canvas.paste(raw_im, (0, lh_top))

    # Draw bottom ruler tags aligned with exact 3D camera projection
    for spec in CAST_SPECS:
        aid = spec["id"]
        m = meta_by_id.get(aid, {})
        dims = m.get("grid_dims", [0, 0, 0])
        sz = m.get("size_m", [0, 0, 0])
        frac = screen_x_fracs.get(aid, 0.5)
        px = int(round(frac * raw_im.width))
        py = lh_top + raw_im.height + 10
        lbl1 = f"{spec['zh_name']}"
        lbl2 = f"{dims[1]}体素 ({sz[1]:.2f}m)"
        w1 = ldraw.textlength(lbl1, font=f_sub)
        w2 = ldraw.textlength(lbl2, font=f_small)
        ldraw.text((px - int(w1 * 0.5), py), lbl1, fill=(38, 32, 28), font=f_sub)
        ldraw.text((px - int(w2 * 0.5), py + 28), lbl2, fill=(96, 82, 68), font=f_small)

    l_canvas.save(OUT_CAST_LINEUP_PNG, "PNG")
    print(f"[LINEUP PNG] Wrote {OUT_CAST_LINEUP_PNG}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Audit Round 11 voxel assets & render visual lineup")
    parser.add_argument("--render-only", action="store_true", help="Internal Blender rendering pass")
    parser.add_argument("--skip-render", action="store_true", help="Skip Blender rendering and only run JSON audit")
    parser.add_argument("--out-json", type=str, default=str(OUT_METRICS_JSON), help="Summary JSON output path")
    args = parser.parse_args(_extract_argv_after_dash())

    try:
        import bpy  # noqa: F401
        in_blender = True
    except ImportError:
        in_blender = False

    if in_blender:
        rendered = _blender_render_isolated_views()
        raw_lineup, screen_x_fracs = _blender_render_cast_lineup()
        SCRATCH_RENDER_DIR.mkdir(parents=True, exist_ok=True)
        (SCRATCH_RENDER_DIR / "render_manifest.json").write_text(
            json.dumps({"views": rendered, "lineup_raw": str(raw_lineup), "screen_x_fracs": screen_x_fracs}, indent=2),
            encoding="utf-8",
        )
        return

    audit_summary = audit_all_meta_files()
    out_json = Path(args.out_json).resolve()
    out_json.parent.mkdir(parents=True, exist_ok=True)
    existing: dict[str, Any] = {}
    if out_json.exists():
        try:
            existing = json.loads(out_json.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            existing = {}
    existing["asset_audit"] = audit_summary
    out_json.write_text(json.dumps(existing, indent=2, ensure_ascii=False), encoding="utf-8")
    print(
        f"[AUDIT JSON] checked={audit_summary['total_assets_checked']} "
        f"all_passed={audit_summary['all_passed']} folders={audit_summary['folders_present']}"
    )

    if not args.skip_render:
        if not DEFAULT_BLENDER_EXE.exists():
            raise FileNotFoundError(f"Blender executable not found: {DEFAULT_BLENDER_EXE}")
        subprocess.run(
            [str(DEFAULT_BLENDER_EXE), "--background", "--python", str(Path(__file__).resolve()), "--", "--render-only"],
            check=True,
        )
        rm = json.loads((SCRATCH_RENDER_DIR / "render_manifest.json").read_text(encoding="utf-8"))
        _compose_outputs(rm["views"], Path(rm["lineup_raw"]), rm.get("screen_x_fracs", {}), audit_summary)

    if not audit_summary["all_passed"]:
        failed = [e for e in audit_summary["assets"] if not e["passed"]]
        print("[AUDIT FAILURES]", json.dumps(failed, indent=2, ensure_ascii=False))
        sys.exit(1)


if __name__ == "__main__":
    main()
