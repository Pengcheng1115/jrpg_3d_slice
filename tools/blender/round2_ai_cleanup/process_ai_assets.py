"""Automated Blender 5.2.1 cleanup, de-lighting, 32-color KayKit palette quantization, and rigging pipeline for AI 3D assets.

Usage:
  E:/Blender/blender-5.2.1-windows-x64/blender.exe --background --python tools/blender/round2_ai_cleanup/process_ai_assets.py
"""

from __future__ import annotations

import argparse
import glob
import json
import math
import os
import sys
import time
from typing import Any, Dict, List, Optional, Tuple

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(THIS_DIR, "..", "..", ".."))
BLENDER_TOOLS_DIR = os.path.abspath(os.path.join(THIS_DIR, ".."))

for p in (THIS_DIR, BLENDER_TOOLS_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

from env.mesh_utils import bake_smooth_outline_normals, reset_scene
from env.palette_and_tex import make_final_stylized_material
from concept_projection import project_concept_onto_untextured_mesh
from palette_delight import delight_and_quantize_srgb, extract_kaykit_palette_32
from rigging_ai import rig_and_animate_humanoid_kaykit, rig_and_animate_slime

RAW_DIR_DEFAULT = os.path.join(PROJECT_ROOT, "third_party_packs", "ai_generated_raw")
OUT_DIR_DEFAULT = os.path.join(PROJECT_ROOT, "godot_project", "assets", "ai_v2")
TEX_BACKUP_DIR = os.path.join(THIS_DIR, "cleaned_textures")
PALETTE_CACHE = os.path.join(THIS_DIR, "kaykit_palette_32.json")
KAYKIT_KNIGHT_GLB = os.path.join(
    PROJECT_ROOT, "godot_project", "assets", "pack_compare", "kaykit", "characters", "Knight.glb"
)

ASSET_SPECS: Dict[str, Dict[str, Any]] = {
    "building": {
        "patterns": ["*building*.glb", "*01_building*.glb", "*house*.glb"],
        "output_name": "ai_building_clean.glb",
        "max_tris": 4500,
        "target_tris": 4200,
        "target_height": 4.60,
        "rig": "none",
        "tex_size": 1024,
        "palette_blend": 0.48,
    },
    "tree": {
        "patterns": ["*tree*.glb", "*02_tree*.glb"],
        "output_name": "ai_tree_clean.glb",
        "max_tris": 2800,
        "target_tris": 2550,
        "target_height": 4.16,
        "rig": "none",
        "tex_size": 1024,
        "palette_blend": 0.68,
    },
    "slime": {
        "patterns": ["*slime*.glb", "*03_slime*.glb"],
        "output_name": "ai_slime_clean.glb",
        "max_tris": 2800,
        "target_tris": 2550,
        "target_height": 0.90,
        "rig": "slime_4bone",
        "tex_size": 1024,
        "palette_blend": 0.66,
    },
    "humanoid": {
        "patterns": ["*humanoid*.glb", "*04_humanoid*.glb", "*hero*.glb"],
        "output_name": "ai_humanoid_clean.glb",
        "max_tris": 5800,
        "target_tris": 5300,
        "target_height": 2.28,
        "rig": "kaykit_41bone",
        "tex_size": 1024,
        "palette_blend": 0.46,
    },
}


def _find_best_raw_glb(raw_dir: str, category: str, engine_pref: str = "trellis2") -> Optional[str]:
    spec = ASSET_SPECS[category]
    candidates: List[str] = []
    for pat in spec["patterns"]:
        candidates.extend(glob.glob(os.path.join(raw_dir, "**", pat), recursive=True))
    candidates = sorted(set(candidates))
    if not candidates:
        return None
    preferred = [c for c in candidates if engine_pref.lower() in os.path.basename(c).lower()]
    return preferred[0] if preferred else candidates[0]


def _import_mesh_file(filepath: str) -> None:
    ext = os.path.splitext(filepath)[1].lower()
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=filepath)
    elif ext == ".obj":
        bpy.ops.wm.obj_import(filepath=filepath)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=filepath)
    else:
        raise ValueError(f"Unsupported mesh extension: {ext}")


def _enforce_outward_normals_and_manifold_orientation(obj: bpy.types.Object) -> int:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    # Double-check closed connected components via signed volume
    bm.faces.ensure_lookup_table()
    visited = set()
    for seed in bm.faces:
        if seed.index in visited:
            continue
        stack = [seed]
        comp = []
        visited.add(seed.index)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.edges:
                for lf in e.link_faces:
                    if lf.index not in visited:
                        visited.add(lf.index)
                        stack.append(lf)
        if all(len(e.link_faces) == 2 for f in comp for e in f.edges):
            vol = 0.0
            for f in comp:
                if len(f.verts) >= 3:
                    v0, v1, v2 = f.verts[0].co, f.verts[1].co, f.verts[2].co
                    vol += v0.dot(v1.cross(v2)) / 6.0
            if vol < -1e-6:
                bmesh.ops.reverse_faces(bm, faces=comp)

    bm.normal_update()
    bm.to_mesh(obj.data)
    tris = len(bm.faces)
    bm.free()
    obj.data.update()
    return tris


def _decimate_to_cap(obj: bpy.types.Object, target_tris: int, max_tris: int) -> int:
    cur_tris = len(obj.data.polygons)
    attempt = 0
    while cur_tris > max_tris and attempt < 4:
        goal = target_tris if attempt == 0 else int(max_tris * 0.92)
        ratio = max(0.001, min(0.98, goal / float(cur_tris)))
        mod = obj.modifiers.new(name=f"Decimate_{attempt}", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        cur_tris = _enforce_outward_normals_and_manifold_orientation(obj)
        attempt += 1
    return cur_tris


def _setup_bake_nodes_for_mask_or_albedo(
    obj: bpy.types.Object,
    target_img: bpy.types.Image,
    orig_uv_name: Optional[str],
    mask_mode: bool,
) -> List[Tuple[bpy.types.NodeTree, bpy.types.Node, bpy.types.NodeSocket]]:
    """Configure pure Emission bake materials (without adding extra AO shadows)."""
    if not obj.data.materials:
        m = bpy.data.materials.new("AIFallbackMat")
        obj.data.materials.append(m)

    saved = []
    for mat in obj.data.materials:
        if mat is None:
            continue
        nt = mat.node_tree
        if nt is None:
            continue
        nodes = nt.nodes
        links = nt.links

        out = next((n for n in nodes if n.type == "OUTPUT_MATERIAL"), None)
        if out is None:
            out = nodes.new("ShaderNodeOutputMaterial")

        orig_surface_sock = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].is_linked else None
        bsdf = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)

        # Force original texture nodes to read from original UV (avoiding active CleanUV swap)
        if orig_uv_name:
            uv_node = next((n for n in nodes if n.type == "UVMAP" and n.label == "OrigUVRef"), None)
            if uv_node is None:
                uv_node = nodes.new("ShaderNodeUVMap")
                uv_node.label = "OrigUVRef"
                uv_node.uv_map = orig_uv_name
            for n in nodes:
                if n.type == "TEX_IMAGE" and n.label != "CleanBakeTarget":
                    for lk in list(n.inputs["Vector"].links):
                        links.remove(lk)
                    links.new(uv_node.outputs["UV"], n.inputs["Vector"])

        em = next((n for n in nodes if n.type == "EMISSION" and n.label == "BakeEmit"), None)
        if em is None:
            em = nodes.new("ShaderNodeEmission")
            em.label = "BakeEmit"

        if mask_mode:
            for lk in list(em.inputs["Color"].links):
                links.remove(lk)
            em.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
        else:
            for lk in list(em.inputs["Color"].links):
                links.remove(lk)
            base_sock = None
            fallback_rgba = (0.78, 0.72, 0.64, 1.0)
            if bsdf is not None:
                bc = bsdf.inputs.get("Base Color")
                if bc is not None:
                    if bc.is_linked:
                        base_sock = bc.links[0].from_socket
                    else:
                        fallback_rgba = tuple(bc.default_value)
            elif len(obj.data.color_attributes) > 0:
                vc = nodes.new("ShaderNodeAttribute")
                vc.attribute_name = obj.data.color_attributes[0].name
                base_sock = vc.outputs["Color"]

            if base_sock is not None:
                links.new(base_sock, em.inputs["Color"])
            else:
                em.inputs["Color"].default_value = fallback_rgba

        links.new(em.outputs["Emission"], out.inputs["Surface"])

        bake_tex = next((n for n in nodes if n.type == "TEX_IMAGE" and n.label == "CleanBakeTarget"), None)
        if bake_tex is None:
            bake_tex = nodes.new("ShaderNodeTexImage")
            bake_tex.label = "CleanBakeTarget"
        bake_tex.image = target_img
        for n in nodes:
            n.select = False
        bake_tex.select = True
        nodes.active = bake_tex
        if orig_surface_sock is not None:
            saved.append((nt, out, orig_surface_sock))
    return saved


def process_single_ai_asset(
    category: str,
    raw_path: str,
    output_glb: str,
    palette_32: np.ndarray,
    yaw_deg: float = 0.0,
) -> Dict[str, Any]:
    t0 = time.time()
    spec = ASSET_SPECS[category]
    asset_name = os.path.splitext(os.path.basename(output_glb))[0]
    tex_size = int(spec["tex_size"])

    reset_scene()
    _import_mesh_file(raw_path)

    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not mesh_objs:
        raise RuntimeError(f"No meshes in raw GLB: {raw_path}")

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(mesh_objs) > 1:
        bpy.ops.object.join()

    obj = bpy.context.view_layer.objects.active
    obj.name = asset_name

    # Optional yaw alignment before normalization
    if abs(yaw_deg) > 1e-3:
        obj.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ")
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

    # 1. Clean raw mesh & measure raw triangle count
    raw_tris = _enforce_outward_normals_and_manifold_orientation(obj)

    # 2. Decimate to strict polycount budget
    final_tris = _decimate_to_cap(obj, int(spec["target_tris"]), int(spec["max_tris"]))

    # 3. Ground bottom min_z = 0, center X/Y at 0, scale height to KayKit metric spec
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    coords = [v.co for v in bm.verts]
    min_x, max_x = min(c.x for c in coords), max(c.x for c in coords)
    min_y, max_y = min(c.y for c in coords), max(c.y for c in coords)
    min_z, max_z = min(c.z for c in coords), max(c.z for c in coords)
    cur_h = max(1e-5, max_z - min_z)
    scale_factor = float(spec["target_height"]) / cur_h
    center_xy = Vector((0.5 * (min_x + max_x), 0.5 * (min_y + max_y), min_z))
    for v in bm.verts:
        v.co = (v.co - center_xy) * scale_factor
    bm.normal_update()
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()

    # 3b. If raw mesh is untextured (e.g. Hunyuan3D-2.1 partial_shape_only), project 2D concept art onto OrigUV
    concept_projected = project_concept_onto_untextured_mesh(obj, category, PROJECT_ROOT)

    # 4. Generate clean non-overlapping CleanUV while preserving OrigUV for texture baking
    orig_uv_name = obj.data.uv_layers[0].name if len(obj.data.uv_layers) > 0 else None
    clean_uv = obj.data.uv_layers.new(name="CleanUV")
    obj.data.uv_layers.active = clean_uv

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(
        angle_limit=math.radians(80.0),
        margin_method="SCALED",
        island_margin=0.02,
        correct_aspect=False,
        scale_to_bounds=True,
    )
    bpy.ops.object.mode_set(mode="OBJECT")

    # 5. Bake UV island mask & pure unlit base color onto CleanUV
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 8
    sc.cycles.use_denoising = False

    mask_img = bpy.data.images.new(f"{asset_name}_mask", width=tex_size, height=tex_size, alpha=False)
    mask_img.colorspace_settings.name = "Non-Color"
    mask_img.generated_color = (0.0, 0.0, 0.0, 1.0)
    _setup_bake_nodes_for_mask_or_albedo(obj, mask_img, orig_uv_name, mask_mode=True)
    bpy.ops.object.bake(type="EMIT", margin=0, use_clear=True)
    mask_px = np.array(mask_img.pixels[:], dtype=np.float32).reshape(tex_size, tex_size, 4)
    valid_mask = mask_px[..., 0] > 0.4

    bake_img = bpy.data.images.new(f"{asset_name}_albedo", width=tex_size, height=tex_size, alpha=False)
    bake_img.colorspace_settings.name = "sRGB"
    _setup_bake_nodes_for_mask_or_albedo(obj, bake_img, orig_uv_name, mask_mode=False)
    bpy.ops.object.bake(type="EMIT", margin=2, use_clear=True)

    # 6. De-light baked shadows/highlights + softly quantize onto 32-color KayKit palette
    raw_px = np.array(bake_img.pixels[:], dtype=np.float32).reshape(tex_size, tex_size, 4)
    clean_px, delight_metrics = delight_and_quantize_srgb(
        raw_px,
        valid_mask=valid_mask,
        palette_srgb=palette_32,
        palette_blend=float(spec["palette_blend"]),
    )
    bake_img.pixels.foreach_set(clean_px.ravel())

    os.makedirs(TEX_BACKUP_DIR, exist_ok=True)
    tex_png = os.path.join(TEX_BACKUP_DIR, f"{asset_name}.png")
    bake_img.filepath_raw = tex_png
    bake_img.file_format = "PNG"
    bake_img.save()
    bake_img.pack()

    # Drop old UV layer so only CleanUV -> UVMap remains
    if orig_uv_name and orig_uv_name in obj.data.uv_layers:
        obj.data.uv_layers.remove(obj.data.uv_layers[orig_uv_name])
    obj.data.uv_layers[0].name = "UVMap"

    # Assign unified stylized material + smooth outline normals
    obj.data.materials.clear()
    obj.data.materials.append(make_final_stylized_material(f"{asset_name}_Mat", bake_img, emissive=False))
    for poly in obj.data.polygons:
        poly.material_index = 0
    bake_smooth_outline_normals(obj.data)

    # 7. Auto-rigging & animation baking where required
    rig_metrics: Dict[str, Any] = {"rig_type": spec["rig"]}
    arm_obj: Optional[bpy.types.Object] = None
    if spec["rig"] == "slime_4bone":
        arm_obj = rig_and_animate_slime(obj)
        rig_metrics["bones"] = [b.name for b in arm_obj.data.bones]
        rig_metrics["animations"] = [t.name for t in arm_obj.animation_data.nla_tracks]
    elif spec["rig"] == "kaykit_41bone":
        arm_obj, h_metrics = rig_and_animate_humanoid_kaykit(obj, KAYKIT_KNIGHT_GLB)
        rig_metrics.update(h_metrics)

    # 8. Validate mesh integrity, measure final bounds & export self-contained .glb
    obj.data.validate(verbose=False)
    bpy.context.view_layer.update()
    pts = [obj.matrix_world @ v.co for v in obj.data.vertices]
    dims_godot = {
        "width_x": round(max(p.x for p in pts) - min(p.x for p in pts), 3),
        "depth_z": round(max(p.y for p in pts) - min(p.y for p in pts), 3),
        "height_y": round(max(p.z for p in pts) - min(p.z for p in pts), 3),
        "min_y": round(min(p.z for p in pts), 4),
    }

    os.makedirs(os.path.dirname(os.path.abspath(output_glb)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    if arm_obj is not None:
        arm_obj.select_set(True)
        bpy.context.view_layer.objects.active = arm_obj
    else:
        bpy.context.view_layer.objects.active = obj

    export_kwargs = dict(
        filepath=output_glb,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=(arm_obj is None),
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=True,
        export_extras=False,
    )
    if arm_obj is not None:
        export_kwargs.update(
            export_skins=True,
            export_def_bones=False,
            export_animation_mode="NLA_TRACKS",
            export_nla_strips=True,
            export_anim_slide_to_zero=True,
            export_optimize_animation_size=True,
            export_rest_position_armature=True,
        )
    bpy.ops.export_scene.gltf(**export_kwargs)

    elapsed_sec = round(time.time() - t0, 2)
    return {
        "category": category,
        "raw_input": os.path.relpath(raw_path, PROJECT_ROOT).replace("\\", "/"),
        "output_glb": os.path.relpath(output_glb, PROJECT_ROOT).replace("\\", "/"),
        "clean_texture_png": os.path.relpath(tex_png, PROJECT_ROOT).replace("\\", "/"),
        "raw_tris": raw_tris,
        "final_tris": final_tris,
        "max_tris_budget": int(spec["max_tris"]),
        "within_tri_budget": final_tris <= int(spec["max_tris"]),
        "dimensions_godot_m": dims_godot,
        "concept_projected": concept_projected,
        "delight_metrics": delight_metrics,
        "rig_metrics": rig_metrics,
        "cleanup_rig_sec": elapsed_sec,
        "file_bytes": os.path.getsize(output_glb),
    }


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Clean, de-light, palette-quantize, and rig AI-generated GLBs.")
    parser.add_argument("--raw-dir", default=RAW_DIR_DEFAULT)
    parser.add_argument("--out-dir", default=OUT_DIR_DEFAULT)
    parser.add_argument("--engine-pref", default="trellis2", help="Preferred raw filename substring (trellis2 or hunyuan21)")
    parser.add_argument("--assets", default="building,tree,slime,humanoid", help="Comma-separated categories")
    parser.add_argument("--yaw-humanoid", type=float, default=0.0, help="Yaw adjustment (deg) before humanoid rig alignment")
    parser.add_argument("--yaw-slime", type=float, default=0.0, help="Yaw adjustment (deg) for slime front facing")
    args = parser.parse_args(argv)

    palette_32 = extract_kaykit_palette_32(PROJECT_ROOT, PALETTE_CACHE)
    selected = [a.strip() for a in args.assets.split(",") if a.strip()]

    results = []
    missing = []
    for cat in selected:
        if cat not in ASSET_SPECS:
            raise ValueError(f"Unknown category: {cat}")
        raw_p = _find_best_raw_glb(args.raw_dir, cat, engine_pref=args.engine_pref)
        if raw_p is None:
            missing.append(cat)
            print(f"[AI_CLEANUP] MISSING raw GLB for category '{cat}' under {args.raw_dir}")
            continue
        out_p = os.path.join(args.out_dir, ASSET_SPECS[cat]["output_name"])
        yaw = args.yaw_humanoid if cat == "humanoid" else (args.yaw_slime if cat == "slime" else 0.0)
        res = process_single_ai_asset(cat, raw_p, out_p, palette_32, yaw_deg=yaw)
        results.append(res)
        print(f"[AI_CLEANUP] OK {cat}: {res['raw_tris']} -> {res['final_tris']} tris in {res['cleanup_rig_sec']}s -> {out_p}")

    report_path = os.path.join(THIS_DIR, "cleanup_report.json")
    if len(selected) < len(ASSET_SPECS) and os.path.exists(report_path):
        try:
            with open(report_path, "r", encoding="utf-8") as f_old:
                old_data = json.load(f_old)
            by_cat = {r["category"]: r for r in old_data.get("processed", [])}
            for r in results:
                by_cat[r["category"]] = r
            results = [by_cat[k] for k in ASSET_SPECS if k in by_cat]
        except Exception:
            pass
    with open(report_path, "w", encoding="utf-8") as f:
        json.dump(
            {
                "palette_cache": os.path.relpath(PALETTE_CACHE, PROJECT_ROOT).replace("\\", "/"),
                "processed": results,
                "missing_categories": missing,
            },
            f,
            ensure_ascii=False,
            indent=2,
        )
    print(f"[AI_CLEANUP] Report saved -> {report_path}")
    return 0 if not missing else 2


if __name__ == "__main__":
    sys.exit(main())
