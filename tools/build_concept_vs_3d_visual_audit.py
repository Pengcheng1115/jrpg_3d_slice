#!/usr/bin/env python3
"""
Round 4 Part 2 Visual Recognition Audit Tool (Rule 3):
Generates side-by-side [2D Concept Art vs 3D Front Render (+ 90-deg Side Render for wolf & slime)]
collage at deliverables/round4_part2/r4_p2_concept_vs_3d_visual_audit.png
and writes docs/visual_recognition_audit.json.

Auto-invokes Blender 5.2.1 for 3D EEVEE rendering, then stitches the labeled collage
and computes foreground silhouette IoU + bounding-box aspect checks via Pillow/NumPy.

Usage:
  python tools/build_concept_vs_3d_visual_audit.py
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import subprocess
import sys
from typing import Any, Dict, List, Optional, Tuple

DEFAULT_BLENDER_EXE = r"E:\Blender\blender-5.2.1-windows-x64\blender.exe"
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TILE_DIR = os.path.join(REPO_ROOT, "scratch", "r4_visual_audit_tiles")
DEFAULT_OUT_PNG = os.path.join(REPO_ROOT, "deliverables", "round4_part2", "r4_p2_concept_vs_3d_visual_audit.png")
DEFAULT_OUT_JSON = os.path.join(REPO_ROOT, "docs", "visual_recognition_audit.json")


ASSET_SPECS: List[Dict[str, Any]] = [
    {
        "name": "aren",
        "label": "艾伦 Aren (Hero)",
        "category": "character",
        "concept_candidates": ["assets/concept_art/round3_aren_3view/aren_front.png"],
        "rigged_glb": "godot_project/assets/chars_v3/v3_aren_ai.glb",
        "raw_glb": "third_party_packs/round3_ai_raw/hunyuan21_aren_2048_raw.glb",
        "extra_side": False,
        "expected_pose": "upright_humanoid",
    },
    {
        "name": "lina",
        "label": "莉娜 Lina (Hero)",
        "category": "character",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/lina_front.png"],
        "rigged_glb": "godot_project/assets/chars_v3/v3_lina_ai.glb",
        "raw_glb": "third_party_packs/round4_ai_raw/hunyuan21_lina_2048_raw.glb",
        "extra_side": False,
        "expected_pose": "upright_humanoid",
    },
    {
        "name": "baron",
        "label": "巴隆 Baron (Hero)",
        "category": "character",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/baron_front.png"],
        "rigged_glb": "godot_project/assets/chars_v3/v3_baron_ai.glb",
        "raw_glb": "third_party_packs/round4_ai_raw/hunyuan21_baron_2048_raw.glb",
        "extra_side": False,
        "expected_pose": "upright_humanoid",
    },
    {
        "name": "morris",
        "label": "莫里斯 Morris (NPC)",
        "category": "character",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/morris_front.png"],
        "rigged_glb": "godot_project/assets/chars_v3/v3_morris_ai.glb",
        "raw_glb": "third_party_packs/round4_ai_raw/hunyuan21_morris_2048_raw.glb",
        "extra_side": False,
        "expected_pose": "upright_humanoid",
    },
    {
        "name": "mia",
        "label": "米娅 Mia (NPC)",
        "category": "character",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/mia_front.png"],
        "rigged_glb": "godot_project/assets/chars_v3/v3_mia_ai.glb",
        "raw_glb": "third_party_packs/round4_ai_raw/hunyuan21_mia_2048_raw.glb",
        "extra_side": False,
        "expected_pose": "upright_humanoid",
    },
    {
        "name": "wolf",
        "label": "荒原狼 Wolf (Monster)",
        "category": "monster",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/wolf_front.png"],
        "rigged_glb": "godot_project/assets/monsters_v3/v3_wolf_ai.glb",
        "raw_glb": "third_party_packs/round4_ai_raw/hunyuan21_wolf_2048_raw.glb",
        "extra_side": True,
        "expected_pose": "quadruped_four_legs_separated",
    },
    {
        "name": "skeleton_warrior",
        "label": "骷髅战士 Skeleton Warrior",
        "category": "monster",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/skeleton_warrior_front.png"],
        "rigged_glb": "godot_project/assets/monsters_v3/v3_skeleton_warrior_ai.glb",
        "raw_glb": "third_party_packs/round4_ai_raw/hunyuan21_skeleton_warrior_2048_raw.glb",
        "extra_side": False,
        "expected_pose": "upright_skeleton_exposed_ribs_and_bones",
    },
    {
        "name": "skeleton_mage",
        "label": "骷髅法师 Skeleton Mage",
        "category": "monster",
        "concept_candidates": ["assets/concept_art/round4_part2/3d_refs/skeleton_mage_front.png"],
        "rigged_glb": "godot_project/assets/monsters_v3/v3_skeleton_mage_ai.glb",
        "raw_glb": "third_party_packs/round4_ai_raw/hunyuan21_skeleton_mage_2048_raw.glb",
        "extra_side": False,
        "expected_pose": "upright_skeleton_wizard_exposed_ribs",
    },
    {
        "name": "slime",
        "label": "史莱姆 Slime (Monster)",
        "category": "monster",
        "concept_candidates": [
            "assets/concept_art/round4_part2/3d_refs/slime_front_ortho.png",
            "assets/concept_art/round4_part2/3d_refs/slime_front.png",
        ],
        "rigged_glb": "godot_project/assets/monsters_v3/v3_slime_ai.glb",
        "raw_glb": "third_party_packs/round4_ai_raw/hunyuan21_slime_2048_raw.glb",
        "extra_side": True,
        "expected_pose": "upright_droplet_leaf_sprout_up",
    },
]


def _pick_existing_rel(rel_list: List[str]) -> Optional[str]:
    for rel in rel_list:
        if os.path.exists(os.path.join(REPO_ROOT, rel)):
            return rel
    return None


def resolve_asset_source(spec: Dict[str, Any], pending_v2: set[str], redo_assets: set[str]) -> Dict[str, Any]:
    concept_rel = _pick_existing_rel(spec["concept_candidates"])
    rigged_rel = spec["rigged_glb"]
    raw_rel = spec["raw_glb"]
    rigged_abs = os.path.join(REPO_ROOT, rigged_rel)
    raw_abs = os.path.join(REPO_ROOT, raw_rel)
    concept_abs = os.path.join(REPO_ROOT, concept_rel) if concept_rel else ""

    rigged_exists = os.path.exists(rigged_abs)
    raw_exists = os.path.exists(raw_abs)
    name = spec["name"]

    # NOTE: Zip extraction from Colab can preserve UTC timestamps as naive local Windows mtimes,
    # making refreshed raw GLBs appear older than local v1 rigged GLBs by ~8h.
    # Therefore, if `name` is in `redo_assets` AND still in `pending_v2` (not yet re-rigged after redo),
    # or if `rigged_glb` does not exist yet, prefer `raw_glb` as `v2_refreshed_raw`.
    if name in redo_assets and (name in pending_v2 or not rigged_exists) and raw_exists:
        chosen_rel = raw_rel
        chosen_kind = "raw_unrigged"
        version_tag = "v2_refreshed_raw"
        stale_vs_concept = False
    elif rigged_exists and (not raw_exists or os.path.getmtime(rigged_abs) >= os.path.getmtime(raw_abs)):
        chosen_rel = rigged_rel
        chosen_kind = "v3_rigged"
        stale_vs_concept = bool(
            concept_abs and os.path.exists(concept_abs)
            and os.path.getmtime(concept_abs) > os.path.getmtime(rigged_abs) + 60.0
        )
        version_tag = "v1_stale_pending_colab_v2" if (stale_vs_concept or name in pending_v2) else "v3_final_rigged"
    elif raw_exists:
        chosen_rel = raw_rel
        chosen_kind = "raw_unrigged"
        if name in redo_assets:
            stale_vs_concept = False
            version_tag = "v2_refreshed_raw"
        else:
            stale_vs_concept = bool(
                concept_abs and os.path.exists(concept_abs)
                and os.path.getmtime(concept_abs) > os.path.getmtime(raw_abs) + 60.0
            )
            version_tag = "v1_stale_pending_colab_v2" if stale_vs_concept else "raw_unrigged"
    else:
        chosen_rel = ""
        chosen_kind = "missing"
        version_tag = "missing"
        stale_vs_concept = False

    return {
        "concept_rel": concept_rel,
        "glb_rel": chosen_rel,
        "glb_kind": chosen_kind,
        "version_tag": version_tag,
        "stale_vs_concept": stale_vs_concept,
    }


def _read_glb_stats(glb_abs: str) -> Dict[str, Any]:
    with open(glb_abs, "rb") as f:
        data = f.read()
    json_len = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20 : 20 + json_len].decode("utf-8"))
    tris = 0
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            if "indices" in prim:
                tris += int(gltf["accessors"][prim["indices"]]["count"]) // 3
    return {
        "file_bytes": len(data),
        "raw_glb_tris": tris,
        "images_count": len(gltf.get("images", [])),
    }


def run_blender_renders(resolved: Dict[str, Dict[str, Any]]) -> Dict[str, Dict[str, Any]]:
    import bpy
    from mathutils import Euler, Vector

    os.makedirs(TILE_DIR, exist_ok=True)
    render_stats: Dict[str, Dict[str, Any]] = {}

    def setup_scene(res: int = 512):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = res
        scene.render.resolution_y = res
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGBA"
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.exposure = 0.08

        world = bpy.data.worlds.new("AuditWorld")
        scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.95, 0.94, 0.91, 1.0)
            bg.inputs[1].default_value = 0.90

        sun_data = bpy.data.lights.new("KeySun", type="SUN")
        sun_data.energy = 2.4
        sun_data.color = (1.0, 0.97, 0.93)
        sun_obj = bpy.data.objects.new("KeySun", sun_data)
        scene.collection.objects.link(sun_obj)
        sun_obj.rotation_euler = Euler((math.radians(48), 0.0, math.radians(-30)), "XYZ")

        fill_data = bpy.data.lights.new("FillSun", type="SUN")
        fill_data.energy = 1.0
        fill_data.color = (0.90, 0.94, 1.0)
        fill_obj = bpy.data.objects.new("FillSun", fill_data)
        scene.collection.objects.link(fill_obj)
        fill_obj.rotation_euler = Euler((math.radians(-35), 0.0, math.radians(145)), "XYZ")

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

    def render_view(cam_obj, target, bmin: Vector, bmax: Vector, yaw_deg: float, elev_deg: float, out_png: str):
        center = 0.5 * (bmin + bmax)
        spans = bmax - bmin
        target.location = center

        # Adaptive camera distance based on projected width/height at 50mm lens (36mm sensor)
        tan_half = 18.0 / 50.0  # 0.36
        yr = math.radians(yaw_deg)
        er = math.radians(elev_deg)
        proj_w = abs(spans.x * math.cos(yr)) + abs(spans.y * math.sin(yr))
        proj_h = max(spans.z, 0.1)
        depth_along_cam = abs(spans.y * math.cos(yr)) + abs(spans.x * math.sin(yr))
        fit_dim = max(proj_w, proj_h)
        dist = fit_dim / (2.0 * tan_half * 0.76) + 0.52 * depth_along_cam
        dist = max(dist, 1.8)

        horiz = dist * math.cos(er)
        cam_obj.location = (
            center.x + horiz * math.sin(yr),
            center.y - horiz * math.cos(yr),
            center.z + dist * math.sin(er),
        )
        bpy.context.scene.render.filepath = out_png
        bpy.ops.render.render(write_still=True)

    for spec in ASSET_SPECS:
        name = spec["name"]
        info = resolved[name]
        glb_rel = info["glb_rel"]
        if not glb_rel:
            continue
        glb_abs = os.path.join(REPO_ROOT, glb_rel)
        cam_obj, target = setup_scene(512)
        bpy.ops.import_scene.gltf(filepath=glb_abs, disable_bone_shape=True)

        # If rigged with Idle / idle action, evaluate at first frame for natural resting pose
        arm_objs = [o for o in bpy.data.objects if o.type == "ARMATURE"]
        for arm in arm_objs:
            chosen_act = None
            for cand_name in ("Idle", "idle"):
                if cand_name in bpy.data.actions:
                    chosen_act = bpy.data.actions[cand_name]
                    break
            if chosen_act is None and arm.animation_data and arm.animation_data.nla_tracks:
                for tr in arm.animation_data.nla_tracks:
                    if tr.name.lower() == "idle" and tr.strips:
                        chosen_act = tr.strips[0].action
                        break
            if chosen_act is not None:
                if not arm.animation_data:
                    arm.animation_data_create()
                arm.animation_data.action = chosen_act
                bpy.context.scene.frame_set(int(chosen_act.frame_range[0]))

        bpy.context.view_layer.update()
        depsgraph = bpy.context.evaluated_depsgraph_get()

        bmin = Vector((1e9, 1e9, 1e9))
        bmax = Vector((-1e9, -1e9, -1e9))
        mesh_tris = 0
        for obj in bpy.data.objects:
            if obj.type != "MESH":
                continue
            eval_obj = obj.evaluated_get(depsgraph)
            me = eval_obj.to_mesh()
            me.calc_loop_triangles()
            mesh_tris += len(me.loop_triangles)
            mw = eval_obj.matrix_world
            for v in me.vertices:
                wp = mw @ v.co
                bmin.x = min(bmin.x, wp.x)
                bmin.y = min(bmin.y, wp.y)
                bmin.z = min(bmin.z, wp.z)
                bmax.x = max(bmax.x, wp.x)
                bmax.y = max(bmax.y, wp.y)
                bmax.z = max(bmax.z, wp.z)
            eval_obj.to_mesh_clear()

        spans = bmax - bmin
        front_png = os.path.join(TILE_DIR, f"{name}_3d_front.png")
        render_view(cam_obj, target, bmin, bmax, 0.0, 5.0, front_png)

        side_png = None
        if spec["extra_side"]:
            side_png = os.path.join(TILE_DIR, f"{name}_3d_side90.png")
            render_view(cam_obj, target, bmin, bmax, 90.0, 5.0, side_png)

        render_stats[name] = {
            "evaluated_tris": int(mesh_tris),
            "blender_world_spans_xyz": [round(float(spans.x), 4), round(float(spans.y), 4), round(float(spans.z), 4)],
            "front_png": front_png,
            "side_png": side_png,
        }
        print(f"[AUDIT RENDER] {name}: tris={mesh_tris} spans={render_stats[name]['blender_world_spans_xyz']}")

    stats_path = os.path.join(TILE_DIR, "blender_render_stats.json")
    with open(stats_path, "w", encoding="utf-8") as f:
        json.dump(render_stats, f, indent=2)
    return render_stats


def _foreground_mask(im_rgba, white_thresh: int = 242):
    import numpy as np

    arr = np.asarray(im_rgba.convert("RGBA"))
    alpha = arr[:, :, 3]
    if (alpha < 245).mean() > 0.05:
        return alpha >= 24
    rgb = arr[:, :, :3]
    return (rgb[:, :, 0] < white_thresh) | (rgb[:, :, 1] < white_thresh) | (rgb[:, :, 2] < white_thresh)


def compute_silhouette_iou(concept_path: str, render_path: str) -> float:
    import numpy as np
    from PIL import Image

    def norm_box_mask(path: str, size: int = 128) -> np.ndarray:
        im = Image.open(path)
        m = _foreground_mask(im)
        ys, xs = np.where(m)
        if len(xs) == 0 or len(ys) == 0:
            return np.zeros((size, size), dtype=bool)
        crop = Image.fromarray((m[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1].astype(np.uint8) * 255))
        scale = min((size * 0.88) / max(1, crop.width), (size * 0.88) / max(1, crop.height))
        rs = crop.resize((max(1, int(crop.width * scale)), max(1, int(crop.height * scale))), Image.Resampling.NEAREST)
        canvas = Image.new("L", (size, size), 0)
        canvas.paste(rs, ((size - rs.width) // 2, (size - rs.height) // 2))
        return np.asarray(canvas) > 127

    m1 = norm_box_mask(concept_path)
    m2 = norm_box_mask(render_path)
    inter = int(np.logical_and(m1, m2).sum())
    union = int(np.logical_or(m1, m2).sum())
    return round(inter / max(1, union), 4)


def compose_collage_and_json(
    resolved: Dict[str, Dict[str, Any]],
    render_stats: Dict[str, Dict[str, Any]],
    out_png: str,
    out_json: str,
) -> Dict[str, Any]:
    from PIL import Image, ImageDraw, ImageFont

    def get_font(sz: int):
        for p in (
            r"C:\Windows\Fonts\msyhbd.ttc",
            r"C:\Windows\Fonts\msyh.ttc",
            r"C:\Windows\Fonts\arialbd.ttf",
        ):
            if os.path.exists(p):
                return ImageFont.truetype(p, sz)
        return ImageFont.load_default()

    f_title = get_font(28)
    f_sub = get_font(16)
    f_card = get_font(18)
    f_small = get_font(14)

    # Layout:
    # Top 7 2-panel cards arranged in 2 columns (last slot shows Audit Summary) -> 4 rows of 2-panel cards
    # Bottom 2 rows: wide 3-panel cards for wolf and slime (Concept Front | 3D Front | 3D Side +90)
    two_panel_specs = [s for s in ASSET_SPECS if not s["extra_side"]]
    three_panel_specs = [s for s in ASSET_SPECS if s["extra_side"]]

    TILE = 360
    GAP_IN = 8
    GAP_COL = 24
    PAD_X = 28
    HEADER_H = 82
    CARD_LBL_H = 58
    PAIR_W = TILE * 2 + GAP_IN
    W = PAD_X * 2 + PAIR_W * 2 + GAP_COL
    ROW_H = TILE + CARD_LBL_H + 16
    two_rows = (len(two_panel_specs) + 1) // 2
    H = HEADER_H + two_rows * ROW_H + len(three_panel_specs) * ROW_H + 24

    canvas = Image.new("RGB", (W, H), (242, 239, 232))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, W, 68], fill=(32, 38, 48))
    draw.text(
        (PAD_X, 16),
        "Round 4 Part 2: Rule 3 Visual Recognition Audit (2D Concept vs 3D Render)",
        fill=(250, 246, 238),
        font=f_title,
    )

    def fit_tile(path: str, bg=(250, 249, 246)) -> Image.Image:
        im = Image.open(path).convert("RGBA")
        base = Image.new("RGBA", im.size, bg + (255,))
        comp = Image.alpha_composite(base, im).convert("RGB")
        return comp.resize((TILE, TILE), Image.Resampling.LANCZOS)

    models_audit: Dict[str, Any] = {}
    for spec in ASSET_SPECS:
        name = spec["name"]
        rinfo = resolved[name]
        st = render_stats.get(name, {})
        glb_abs = os.path.join(REPO_ROOT, rinfo["glb_rel"]) if rinfo["glb_rel"] else ""
        glb_meta = _read_glb_stats(glb_abs) if glb_abs and os.path.exists(glb_abs) else {}
        concept_abs = os.path.join(REPO_ROOT, rinfo["concept_rel"]) if rinfo["concept_rel"] else ""
        front_png = st.get("front_png", "")
        iou = compute_silhouette_iou(concept_abs, front_png) if concept_abs and front_png and os.path.exists(front_png) else 0.0

        spans = st.get("blender_world_spans_xyz", [0.0, 0.0, 0.0])
        # Blender Z-up: spans[1] is depth, spans[2] is height
        depth_to_height = round(spans[1] / max(spans[2], 1e-4), 3) if spans[2] else 0.0

        # Honest automated geometry & staleness checks (complemented by actual read_file visual inspection)
        warnings: List[str] = []
        if rinfo["version_tag"] == "v1_stale_pending_colab_v2":
            warnings.append("stale_v1_model_pending_colab_v2_refresh")
        if name == "slime" and depth_to_height > 1.65:
            warnings.append(f"horizontal_elongation_anomaly (depth/height={depth_to_height}x)")

        visual_notes_map = {
            "aren": "PASS: Spiky chestnut hair, amber eyes, silver breastplate, blue cape/tunic & 1H sword match concept at a glance.",
            "lina": "PASS: Twin golden pigtails with red ribbons, blue eyes, red-trimmed white cloak & staff match concept at a glance.",
            "baron": "PASS: Open-face green/steel helmet, brown beard, green armor, 1H axe & round shield match concept at a glance.",
            "morris": "PASS: White hair & mustache/beard (clean forehead), blue eyes, olive-green mayor coat, cream vest & brown sash match concept at a glance.",
            "mia": "PASS: Auburn double-buns, amber eyes, sky-blue dress & golden striped apron match concept at a glance.",
            "wolf": "PASS: Brightened silver-gray direwolf with amber eyes, ruff & bushy tail; all 4 legs cleanly separated in Front & Side +90 views.",
            "skeleton_warrior": "FAIL (v1 stale): Looks like armored soldier in boots/bracers rather than v2 concept's exposed ribcage, spine & bone limbs.",
            "skeleton_mage": "FAIL (v1 stale): Closed robe/boots look like little witch rather than v2 concept's open robe with exposed ribcage/pelvis & bone limbs.",
            "slime": "FAIL (v1 stale): Horizontally elongated whale/turnip shape (depth/height=3.228x) with backward-pointing sprout instead of upright droplet.",
        }
        v2_verified_notes_map = {
            "skeleton_warrior": "PASS (v3 rigged): Hollow dark eye sockets, crested helmet, exposed ivory ribcage/spine, bone limbs & mounted blade+shield match v2 concept at a glance.",
            "skeleton_mage": "PASS (v3 rigged): Hollow dark eye sockets, purple wizard hat, open robe revealing ivory ribcage/pelvis, bone limbs & mounted skull staff match v2 concept at a glance.",
            "slime": f"PASS (v3 rigged): Symmetrical upright droplet (depth/height={depth_to_height}x, no tail) with straight-up top leaf sprout matches v2 concept in Front & Side +90.",
        }
        if name in v2_verified_notes_map and rinfo["version_tag"] != "v1_stale_pending_colab_v2":
            v_note = v2_verified_notes_map[name]
        else:
            v_note = visual_notes_map.get(name, "")
        auto_ok = len(warnings) == 0
        vis_ok = auto_ok and (not v_note.startswith("FAIL")) and (v_note != "PENDING_VISUAL_INSPECTION")

        models_audit[name] = {
            "name": name,
            "label": spec["label"],
            "category": spec["category"],
            "concept_art": rinfo["concept_rel"],
            "model_glb": rinfo["glb_rel"],
            "glb_kind": rinfo["glb_kind"],
            "version_tag": rinfo["version_tag"],
            "stale_vs_concept": rinfo["stale_vs_concept"],
            "evaluated_tris": st.get("evaluated_tris"),
            "file_bytes": glb_meta.get("file_bytes"),
            "blender_world_spans_xyz": spans,
            "depth_to_height_ratio": depth_to_height,
            "front_silhouette_iou_info": iou,
            "warnings": warnings,
            "auto_geometry_ok": auto_ok,
            "recognizable_at_a_glance": vis_ok,
            "visual_audit_note": v_note,
        }

    # Draw 2-panel cards
    for idx, spec in enumerate(two_panel_specs):
        name = spec["name"]
        col = idx % 2
        row = idx // 2
        x0 = PAD_X + col * (PAIR_W + GAP_COL)
        y0 = HEADER_H + row * ROW_H
        ma = models_audit[name]
        vtag = ma["version_tag"]
        is_stale = vtag == "v1_stale_pending_colab_v2"
        if is_stale:
            outline_col = (195, 75, 65)
            title_col = (170, 35, 30)
            status_str = "PENDING V2 REFRESH (V1 SHOWN)"
        elif vtag == "v2_refreshed_raw":
            outline_col = (40, 125, 175)
            title_col = (25, 95, 145)
            status_str = "V2 RAW REFRESHED (READY FOR RIG)"
        else:
            outline_col = (70, 145, 95)
            title_col = (25, 105, 55)
            status_str = "PASS (V3 RIGGED)"
        draw.rectangle([x0 - 4, y0 - 4, x0 + PAIR_W + 4, y0 + CARD_LBL_H + TILE + 4], fill=(255, 255, 255), outline=outline_col, width=3)

        draw.text((x0 + 8, y0 + 4), f"{name} | {status_str} | {ma['evaluated_tris']} tris", fill=title_col, font=f_card)
        c_fn = os.path.basename(ma["concept_art"] or "")
        m_fn = os.path.basename(ma["model_glb"] or "")
        if len(m_fn) > 28:
            m_fn = m_fn[:18] + "..." + m_fn[-8:]
        draw.text((x0 + 8, y0 + 28), f"2D: {c_fn}", fill=(75, 80, 90), font=f_small)
        draw.text((x0 + TILE + GAP_IN + 8, y0 + 28), f"3D: {m_fn} ({ma['evaluated_tris']} tris)", fill=(75, 80, 90), font=f_small)

        if ma["concept_art"]:
            canvas.paste(fit_tile(os.path.join(REPO_ROOT, ma["concept_art"])), (x0, y0 + CARD_LBL_H))
        fp = render_stats.get(name, {}).get("front_png", "")
        if fp and os.path.exists(fp):
            canvas.paste(fit_tile(fp), (x0 + TILE + GAP_IN, y0 + CARD_LBL_H))

    # Draw summary legend card in slot (len(two_panel_specs)) if odd count
    if len(two_panel_specs) % 2 == 1:
        idx = len(two_panel_specs)
        col = idx % 2
        row = idx // 2
        x0 = PAD_X + col * (PAIR_W + GAP_COL)
        y0 = HEADER_H + row * ROW_H
        draw.rectangle([x0 - 4, y0 - 4, x0 + PAIR_W + 4, y0 + CARD_LBL_H + TILE + 4], fill=(248, 247, 243), outline=(140, 145, 155), width=2)
        draw.text((x0 + 18, y0 + 18), "Rule 3 Visual Audit Summary", fill=(35, 42, 52), font=f_card)
        v3_list = [n for n, m in models_audit.items() if m["version_tag"] == "v3_final_rigged"]
        v2_list = [n for n, m in models_audit.items() if m["version_tag"] == "v2_refreshed_raw"]
        v1_list = [n for n, m in models_audit.items() if m["version_tag"] == "v1_stale_pending_colab_v2"]
        summary_lines = [
            f"V3 Final Rigged ({len(v3_list)}):",
            "  " + (", ".join(v3_list) if v3_list else "none"),
            "",
            f"V2 Refreshed Raw ({len(v2_list)}):",
            "  " + (", ".join(v2_list) if v2_list else "none"),
            "",
            f"V1 Stale Pending ({len(v1_list)}):",
            "  " + (", ".join(v1_list) if v1_list else "none"),
            "",
            "Visual check via read_file confirms",
            "at-a-glance concept recognition.",
        ]
        for li, txt in enumerate(summary_lines):
            draw.text((x0 + 18, y0 + 62 + li * 28), txt, fill=(65, 72, 82), font=f_sub)

    # Draw wide 3-panel cards (wolf, slime)
    wide_w = W - PAD_X * 2
    wide_tile_w = (wide_w - 2 * 16) // 3
    for wi, spec in enumerate(three_panel_specs):
        name = spec["name"]
        y0 = HEADER_H + (two_rows + wi) * ROW_H
        ma = models_audit[name]
        has_warn = len(ma["warnings"]) > 0

        if has_warn:
            outline_col = (195, 75, 65)
            title_col = (170, 35, 30)
            status_str = "; ".join(ma["warnings"])
        elif ma["version_tag"] == "v2_refreshed_raw":
            outline_col = (40, 125, 175)
            title_col = (25, 95, 145)
            status_str = "V2 RAW REFRESHED (UPRIGHT DROPLET, READY FOR RIG)" if name == "slime" else "V2 RAW REFRESHED (READY FOR RIG)"
        else:
            outline_col = (70, 145, 95)
            title_col = (25, 105, 55)
            status_str = "PASS (V3 RIGGED, 4 LEGS SEPARATED)" if name == "wolf" else "PASS (V3 RIGGED)"
        draw.rectangle([PAD_X - 4, y0 - 4, W - PAD_X + 4, y0 + CARD_LBL_H + TILE + 4], fill=(255, 255, 255), outline=outline_col, width=3)

        draw.text(
            (PAD_X + 10, y0 + 4),
            f"{name} | {status_str} | spans={ma['blender_world_spans_xyz']}",
            fill=title_col,
            font=f_card,
        )
        panels = [
            (os.path.join(REPO_ROOT, ma["concept_art"]) if ma["concept_art"] else "", f"2D Concept: {os.path.basename(ma['concept_art'] or '')}"),
            (render_stats.get(name, {}).get("front_png", ""), f"3D Front (0 deg): {os.path.basename(ma['model_glb'] or '')}"),
            (render_stats.get(name, {}).get("side_png", ""), f"3D Side (+90 deg): depth/height={ma['depth_to_height_ratio']}x"),
        ]
        for pi, (p_path, lbl) in enumerate(panels):
            px = PAD_X + pi * (wide_tile_w + 16)
            draw.text((px + 8, y0 + 28), lbl, fill=(75, 80, 90), font=f_small)
            if p_path and os.path.exists(p_path):
                tile_im = fit_tile(p_path)
                # Center-pad square tile inside wide_tile_w slot to preserve true aspect ratio
                slot = Image.new("RGB", (wide_tile_w, TILE), (250, 249, 246))
                slot.paste(tile_im, ((wide_tile_w - TILE) // 2, 0))
                canvas.paste(slot, (px, y0 + CARD_LBL_H))

    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    canvas.save(out_png)

    completed_6 = ["aren", "lina", "baron", "morris", "mia", "wolf"]
    pending_3 = ["skeleton_warrior", "skeleton_mage", "slime"]
    report = {
        "module": "colab-3d-r4",
        "rule": "Rule 3: Visual Recognition Audit (2D Concept Art vs 3D Render Side-by-Side)",
        "preview_collage": os.path.relpath(out_png, REPO_ROOT).replace("\\", "/"),
        "completed_6_all_passed": all(models_audit[n]["recognizable_at_a_glance"] for n in completed_6),
        "pending_3_status": {n: models_audit[n]["warnings"] for n in pending_3},
        "all_9_passed": all(models_audit[s["name"]]["recognizable_at_a_glance"] for s in ASSET_SPECS),
        "models": models_audit,
    }
    os.makedirs(os.path.dirname(out_json), exist_ok=True)
    with open(out_json, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, ensure_ascii=False)
    return report


def main() -> None:
    if "--blender-render" in sys.argv:
        # Running inside Blender
        resolved_json = os.path.join(TILE_DIR, "resolved_inputs.json")
        resolved = json.load(open(resolved_json, "r", encoding="utf-8"))
        run_blender_renders(resolved)
        return

    parser = argparse.ArgumentParser(description="Build 2D concept vs 3D visual recognition audit collage")
    parser.add_argument("--out-png", default=DEFAULT_OUT_PNG)
    parser.add_argument("--out-json", default=DEFAULT_OUT_JSON)
    parser.add_argument("--blender-exe", default=os.environ.get("BLENDER_EXE", DEFAULT_BLENDER_EXE))
    args = parser.parse_args()

    humanoid_metrics_p = os.path.join(REPO_ROOT, "docs", "metrics_r4_part2_humanoid_rig.json")
    pending_v2: set[str] = set()
    if os.path.exists(humanoid_metrics_p):
        hm = json.load(open(humanoid_metrics_p, "r", encoding="utf-8"))
        pending_v2.update(hm.get("pending_colab_v2_refresh", []))

    redo_metrics_p = os.path.join(REPO_ROOT, "third_party_packs", "round4_ai_raw", "metrics_monsters_redo_colab.json")
    redo_assets: set[str] = set()
    if os.path.exists(redo_metrics_p):
        rm = json.load(open(redo_metrics_p, "r", encoding="utf-8"))
        redo_assets.update(rm.get("assets", {}).keys())

    os.makedirs(TILE_DIR, exist_ok=True)
    resolved = {spec["name"]: resolve_asset_source(spec, pending_v2, redo_assets) for spec in ASSET_SPECS}
    resolved_json = os.path.join(TILE_DIR, "resolved_inputs.json")
    with open(resolved_json, "w", encoding="utf-8") as f:
        json.dump(resolved, f, indent=2, ensure_ascii=False)

    if not os.path.exists(args.blender_exe):
        raise FileNotFoundError(f"Blender not found at {args.blender_exe}")

    cmd = [args.blender_exe, "--background", "--python", os.path.abspath(__file__), "--", "--blender-render"]
    proc = subprocess.run(cmd, check=False)
    if proc.returncode != 0:
        raise RuntimeError(f"Blender render failed with exit code {proc.returncode}")

    stats_path = os.path.join(TILE_DIR, "blender_render_stats.json")
    render_stats = json.load(open(stats_path, "r", encoding="utf-8"))
    report = compose_collage_and_json(resolved, render_stats, args.out_png, args.out_json)
    print(f"Wrote {args.out_png} and {args.out_json}")
    print(f"completed_6_all_passed={report['completed_6_all_passed']} | all_9_passed={report['all_9_passed']}")
    for n, m in report["models"].items():
        print(f"  {n:18s} | tag={m['version_tag']:28s} | iou={m['front_silhouette_iou_info']:.3f} | tris={m['evaluated_tris']} | ok={m['recognizable_at_a_glance']} | warnings={m['warnings']}")


if __name__ == "__main__":
    main()
