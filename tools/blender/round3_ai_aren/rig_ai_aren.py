"""Round 3 Section 3: High-poly AI Aren rigging (15k-20k tris, native 2048x2048 texture)
onto KayKit 41-bone Rig_Medium + 1H_Sword + 7 KayKit actions (14 tracks with aliases).

STRICT RULE:
  Preserves native hy3dpaint/TRELLIS.2 2048x2048 UV layout and image untouched
  (no Blender 2D concept projection, no UV re-unwrapping).

Usage:
  E:/Blender/blender-5.2.1-windows-x64/blender.exe --background --python \
    tools/blender/round3_ai_aren/rig_ai_aren.py -- \
    [--input third_party_packs/round3_ai_raw/<raw>.glb] \
    [--out godot_project/assets/chars_v3/v3_aren_ai.glb] \
    [--yaw auto] [--sword-scale 0.85] [--shadow-lift 0.0] \
    [--report docs/metrics_r3_ai_aren.json]
"""

from __future__ import annotations

import argparse
import glob
import json
import math
import os
import struct
import sys
import time
from typing import Any, Dict, List, Optional, Tuple

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(THIS_DIR, "..", "..", ".."))

RAW_DIR_DEFAULT = os.path.join(PROJECT_ROOT, "third_party_packs", "round3_ai_raw")
OUT_GLB_DEFAULT = os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_aren_ai.glb")
REPORT_DEFAULT = os.path.join(PROJECT_ROOT, "docs", "metrics_r3_ai_aren.json")

KAYKIT_KNIGHT_CANDIDATES = [
    os.path.join(
        PROJECT_ROOT, "third_party_packs", "kaykit", "extracted",
        "KayKit-Character-Pack-Adventures-1.0", "KayKit-Character-Pack-Adventures-1.0-main",
        "addons", "kaykit_character_pack_adventures", "Characters", "gltf", "Knight.glb",
    ),
    os.path.join(PROJECT_ROOT, "godot_project", "assets", "pack_compare", "kaykit", "characters", "Knight.glb"),
]

KAYKIT_SWORD_CANDIDATES = [
    os.path.join(PROJECT_ROOT, "godot_project", "assets", "kaykit_library", "weapons_tools", "adv_sword_1handed.glb"),
]

TARGET_HEIGHT_M = 2.357  # Matches KayKit v2_aren.glb exact height (0.74x in town = 1.744m)
TRI_MIN_TOTAL = 15000
TRI_MAX_TOTAL = 20000
SWORD_TRIS_ESTIMATE = 300
MAX_ANIM_BBOX_RATIO = 1.55

FK_DEFORM_BONES = [
    "hips", "spine", "chest", "head",
    "upperarm.l", "lowerarm.l", "wrist.l", "hand.l",
    "upperarm.r", "lowerarm.r", "wrist.r", "hand.r",
    "upperleg.l", "lowerleg.l", "foot.l", "toes.l",
    "upperleg.r", "lowerleg.r", "foot.r", "toes.r",
]

RETARGET_BONES = FK_DEFORM_BONES + ["handslot.l", "handslot.r"]

HUMANOID_ANIM_MAP = [
    ("Idle", ["Idle", "idle"]),
    ("Walking_A", ["Walking_A", "walk"]),
    ("Running_A", ["Running_A", "run"]),
    ("1H_Melee_Attack_Chop", ["1H_Melee_Attack_Chop", "attack"]),
    ("Spellcast_Shoot", ["Spellcast_Shoot", "cast"]),
    ("Hit_A", ["Hit_A", "hit"]),
    ("Death_A", ["Death_A", "death"]),
]


def _first_existing(paths: List[str]) -> Optional[str]:
    for p in paths:
        if os.path.exists(p):
            return p
    return None


def find_raw_aren_glb(raw_dir: str) -> Optional[str]:
    """Find newest textured raw AI Aren .glb inside third_party_packs/round3_ai_raw/."""
    if not os.path.isdir(raw_dir):
        return None
    glbs = glob.glob(os.path.join(raw_dir, "**", "*.glb"), recursive=True)
    if not glbs:
        return None
    # Prefer filenames mentioning aren/hy3dpaint/trellis/textured, tie-break newest mtime
    def _rank(p: str) -> Tuple[int, float]:
        bn = os.path.basename(p).lower()
        score = 0
        if "aren" in bn:
            score += 4
        if "hy3dpaint" in bn or "paint" in bn or "textured" in bn:
            score += 3
        if "trellis" in bn:
            score += 2
        if "shape_only" in bn or "white" in bn:
            score -= 5
        return (score, os.path.getmtime(p))

    return max(glbs, key=_rank)


def _import_glb_clean(filepath: str) -> List[bpy.types.Object]:
    pre = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=filepath, disable_bone_shape=True)
    return [o for o in bpy.data.objects if o not in pre]


def _prepare_raw_body_mesh(
    raw_glb: str,
    obj_name: str = "Aren_AI",
    mesh_name: str = "Aren_AI_Mesh",
    img_name: str = "Aren_AI_Albedo_Native",
) -> Tuple[bpy.types.Object, Dict[str, Any]]:
    """Import raw AI .glb, merge sub-meshes cleanly while keeping native UVMap & 2048x2048 texture."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 60

    imported = _import_glb_clean(raw_glb)
    mesh_objs = [o for o in imported if o.type == "MESH"]
    non_meshes = [o for o in imported if o.type != "MESH"]
    for nm in non_meshes:
        bpy.data.objects.remove(nm, do_unlink=True)

    if not mesh_objs:
        raise RuntimeError(f"No MESH objects found in raw GLB: {raw_glb}")

    # Normalize active UV layer name before joining so multi-part meshes never split UV maps
    for m_obj in mesh_objs:
        if len(m_obj.data.uv_layers) > 0:
            m_obj.data.uv_layers.active.name = "UVMap"
            for uv_lay in list(m_obj.data.uv_layers):
                if uv_lay.name != "UVMap":
                    m_obj.data.uv_layers.remove(uv_lay)

    bpy.ops.object.select_all(action="DESELECT")
    for m_obj in mesh_objs:
        m_obj.parent = None
        m_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(mesh_objs) > 1:
        bpy.ops.object.join()

    body_obj = bpy.context.view_layer.objects.active
    body_obj.name = obj_name
    body_obj.data.name = mesh_name
    body_obj.modifiers.clear()
    body_obj.vertex_groups.clear()
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)

    if not body_obj.data.uv_layers:
        raise RuntimeError(f"Raw GLB {raw_glb} has NO UV coordinates! Cannot preserve native hy3dpaint/TRELLIS.2 texture.")

    # Locate native embedded Base Color image specifically (NOT metallic/roughness texture!)
    base_color_images: List[bpy.types.Image] = []
    fallback_srgb_images: List[bpy.types.Image] = []
    for mat in body_obj.data.materials:
        nt = getattr(mat, "node_tree", None) if mat else None
        if not nt:
            continue
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is not None and bsdf.inputs.get("Base Color") and bsdf.inputs["Base Color"].is_linked:
            src_node = bsdf.inputs["Base Color"].links[0].from_node
            if src_node.type == "TEX_IMAGE" and src_node.image is not None and src_node.image.size[0] > 0:
                base_color_images.append(src_node.image)
        for node in nt.nodes:
            if node.type == "TEX_IMAGE" and node.image is not None and node.image.size[0] > 0:
                im = node.image
                if im.colorspace_settings.name == "sRGB" and "metallic" not in im.name.lower() and "roughness" not in im.name.lower():
                    fallback_srgb_images.append(im)

    candidate_imgs = base_color_images or fallback_srgb_images or [
        im for im in bpy.data.images
        if im.size[0] >= 512 and im.size[1] >= 512 and "metallic" not in im.name.lower() and "roughness" not in im.name.lower()
    ]
    if not candidate_imgs:
        raise RuntimeError(f"Raw GLB {raw_glb} has NO embedded Base Color texture image! Expected native 2048x2048 texture.")

    # Pick highest-resolution Base Color sRGB texture (prefer 2048x2048)
    main_img = max(candidate_imgs, key=lambda im: im.size[0] * im.size[1])
    img_w, img_h = int(main_img.size[0]), int(main_img.size[1])
    main_img.name = img_name
    main_img.colorspace_settings.name = "sRGB"

    tex_info = {
        "native_image_width": img_w,
        "native_image_height": img_h,
        "is_2048x2048": (img_w == 2048 and img_h == 2048),
        "uv_layer_count": len(body_obj.data.uv_layers),
        "shadow_lifted": False,
    }
    return body_obj, tex_info


def _apply_optional_shadow_lift(img: bpy.types.Image, lift_strength: float) -> bool:
    """Optionally apply a gentle hue-preserving sRGB shadow toe lift while keeping 2048x2048 resolution & UV layout."""
    if lift_strength <= 1e-4:
        return False
    w, h = int(img.size[0]), int(img.size[1])
    # Note: Blender img.pixels stores linear float values even for sRGB images
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    lin = np.clip(px[..., :3], 0.0, 1.0)
    srgb = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * np.power(np.maximum(lin, 1e-6), 1.0 / 2.4) - 0.055)
    # Gentle hue-preserving mid/shadow gamma lift (preserves dark pupils <0.06 and white highlights)
    gamma = 1.0 - 0.18 * min(1.0, lift_strength)
    lifted_srgb = np.where(srgb < 0.06, srgb, np.power(srgb, gamma))
    # Preserve exact original hue ratios while keeping highlights smooth
    srgb_out = np.clip(srgb * (1.0 - 0.85 * min(1.0, lift_strength)) + lifted_srgb * (0.85 * min(1.0, lift_strength)), 0.0, 1.0)
    lin_out = np.where(srgb_out <= 0.04045, srgb_out / 12.92, np.power((srgb_out + 0.055) / 1.055, 2.4))
    px[..., :3] = np.clip(lin_out, 0.0, 1.0)
    img.pixels.foreach_set(px.ravel())
    return True


def _configure_clean_material(body_obj: bpy.types.Object, main_img: bpy.types.Image, mat_name: str = "Aren_AI_Mat") -> None:
    """Assign unified PBR toon-compatible material referencing the preserved 2048x2048 native texture."""
    main_img.pack()
    mat = bpy.data.materials.new(mat_name)
    nt = mat.node_tree
    if nt is None:
        mat.use_nodes = True
        nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.90
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.12

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = main_img
    tex.extension = "EXTEND"

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    body_obj.data.materials.clear()
    body_obj.data.materials.append(mat)
    for poly in body_obj.data.polygons:
        poly.material_index = 0
        poly.use_smooth = True


def _detect_front_yaw_deg(body_obj: bpy.types.Object) -> Tuple[float, Dict[str, float]]:
    """Infer Z rotation (deg) needed so an A-pose humanoid faces -Y in Blender (+Z in Godot)."""
    verts = [v.co.copy() for v in body_obj.data.vertices]
    xs = [v.x for v in verts]
    ys = [v.y for v in verts]
    zs = [v.z for v in verts]
    span_x = max(xs) - min(xs)
    span_y = max(ys) - min(ys)
    min_z, max_z = min(zs), max(zs)
    h = max(1e-4, max_z - min_z)

    # 1. Align lateral arm span along X if character came in sideways (facing +/-X)
    yaw_align = 0.0
    if span_y > span_x * 1.15:
        yaw_align = 90.0

    rot_m = Euler((0.0, 0.0, math.radians(yaw_align)), "XYZ").to_matrix()
    aligned = [rot_m @ v for v in verts]
    ax_cx = 0.5 * (min(v.x for v in aligned) + max(v.x for v in aligned))
    ay_cy = 0.5 * (min(v.y for v in aligned) + max(v.y for v in aligned))
    normed = [Vector((v.x - ax_cx, v.y - ay_cy, (v.z - min_z) / h)) for v in aligned]

    # 2. Check -Y vs +Y asymmetry: toes at bottom & nose/face at head protrude forward
    foot_pts = [v for v in normed if v.z <= 0.09]
    foot_neg_y = abs(min((v.y for v in foot_pts), default=0.0))
    foot_pos_y = abs(max((v.y for v in foot_pts), default=0.0))

    face_pts = [v for v in normed if 0.72 <= v.z <= 0.90 and abs(v.x) <= 0.10]
    face_neg_y = abs(min((v.y for v in face_pts), default=0.0))
    face_pos_y = abs(max((v.y for v in face_pts), default=0.0))

    # Front should have stronger forward toe protrusion and facial protrusion
    score_neg_y = foot_neg_y * 1.5 + face_neg_y
    score_pos_y = foot_pos_y * 1.5 + face_pos_y
    flip_180 = 180.0 if score_pos_y > score_neg_y + 1e-4 else 0.0
    total_yaw = (yaw_align + flip_180) % 360.0
    if total_yaw > 180.0:
        total_yaw -= 360.0

    diag = {
        "span_x_raw": round(span_x, 4),
        "span_y_raw": round(span_y, 4),
        "foot_neg_y": round(foot_neg_y, 4),
        "foot_pos_y": round(foot_pos_y, 4),
        "face_neg_y": round(face_neg_y, 4),
        "face_pos_y": round(face_pos_y, 4),
        "chosen_yaw_deg": round(total_yaw, 1),
    }
    return total_yaw, diag


def _orient_ground_and_scale(
    body_obj: bpy.types.Object,
    yaw_deg: float,
    target_height: float,
    center_y_by_body: bool = False,
) -> None:
    """Rotate front to -Y (Godot +Z), center XY, ground min_z = 0.0, scale height to target_height."""
    if abs(yaw_deg) > 1e-3:
        rot_m = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ").to_matrix().to_4x4()
        bm_rot = bmesh.new()
        bm_rot.from_mesh(body_obj.data)
        bmesh.ops.transform(bm_rot, matrix=rot_m, verts=bm_rot.verts)
        bm_rot.to_mesh(body_obj.data)
        bm_rot.free()

    bm = bmesh.new()
    bm.from_mesh(body_obj.data)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.normal_update()

    # Check outward face winding against a temporary welded closed manifold so open UV islands
    # (like eyeballs/gauntlets split by glTF UV seams) are NEVER accidentally flipped inside-out!
    def _face_pos_key(face: bmesh.types.BMFace) -> Tuple[Tuple[float, float, float], ...]:
        return tuple(sorted((round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4)) for v in face.verts))

    bm_welded = bm.copy()
    bmesh.ops.remove_doubles(bm_welded, verts=bm_welded.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm_welded, faces=bm_welded.faces)
    bm_welded.normal_update()

    # Signed-volume sanity check on welded closed components
    bm_welded.faces.ensure_lookup_table()
    visited = set()
    for seed in bm_welded.faces:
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
                bmesh.ops.reverse_faces(bm_welded, faces=comp)
    bm_welded.normal_update()

    ref_normals = {_face_pos_key(f): f.normal.copy() for f in bm_welded.faces}
    to_flip = []
    for f in bm.faces:
        rn = ref_normals.get(_face_pos_key(f))
        if rn is not None and f.normal.dot(rn) < -1e-4:
            to_flip.append(f)
    if to_flip:
        bmesh.ops.reverse_faces(bm, faces=to_flip)
    bm_welded.free()

    coords = [v.co for v in bm.verts]
    min_x, max_x = min(c.x for c in coords), max(c.x for c in coords)
    min_y, max_y = min(c.y for c in coords), max(c.y for c in coords)
    min_z, max_z = min(c.z for c in coords), max(c.z for c in coords)
    cur_h = max(1e-5, max_z - min_z)
    scale_factor = target_height / cur_h
    mid_x = 0.5 * (min_x + max_x)
    mid_y = 0.5 * (min_y + max_y)
    # Only for hooded/caped humanoids where trailing cape/hat shifts bbox >14cm behind front legs/shoulders
    if center_y_by_body:
        foot_pts = [c for c in coords if (c.z - min_z) <= 0.07 * cur_h]
        sh_pts = [c for c in coords if 0.50 * cur_h <= (c.z - min_z) <= 0.62 * cur_h and abs(c.x - mid_x) >= 0.08 * cur_h]
        if foot_pts and sh_pts:
            body_y_raw = 0.5 * (sum(c.y for c in foot_pts) / len(foot_pts) + sum(c.y for c in sh_pts) / len(sh_pts))
            if abs((body_y_raw - mid_y) * scale_factor) > 0.14:
                mid_y = body_y_raw
    origin_shift = Vector((mid_x, mid_y, min_z))
    for v in bm.verts:
        v.co = (v.co - origin_shift) * scale_factor

    bm.normal_update()
    bm.to_mesh(body_obj.data)
    bm.free()
    body_obj.data.update()


def _enforce_triangle_budget(body_obj: bpy.types.Object, sword_tris: int) -> Tuple[int, int]:
    """Ensure total tris (body + sword) stays strictly inside [15000, 20000] while preserving UVs."""
    raw_tris = sum(max(0, len(p.vertices) - 2) for p in body_obj.data.polygons)
    min_body = TRI_MIN_TOTAL - sword_tris
    max_body = TRI_MAX_TOTAL - sword_tris
    target_body = int(0.5 * (min_body + max_body)) + 700  # ~17900 for ~18200 total

    cur_tris = raw_tris
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj

    if cur_tris < min_body:
        sub = body_obj.modifiers.new(name="SubdivideSimple", type="SUBSURF")
        sub.subdivision_type = "SIMPLE"
        sub.levels = 1
        sub.render_levels = 1
        bpy.ops.object.modifier_apply(modifier=sub.name)
        cur_tris = sum(max(0, len(p.vertices) - 2) for p in body_obj.data.polygons)

    attempt = 0
    while cur_tris > max_body and attempt < 5:
        goal = target_body if attempt == 0 else int(0.95 * max_body)
        ratio = max(0.002, min(0.99, goal / float(cur_tris)))
        mod = body_obj.modifiers.new(name=f"Decimate_{attempt}", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        cur_tris = sum(max(0, len(p.vertices) - 2) for p in body_obj.data.polygons)
        attempt += 1

    # Triangulate cleanly without touching UVs
    bm = bmesh.new()
    bm.from_mesh(body_obj.data)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.normal_update()
    bm.to_mesh(body_obj.data)
    final_tris = len(bm.faces)
    bm.free()

    for p in body_obj.data.polygons:
        p.use_smooth = True
    body_obj.data.update()
    return raw_tris, final_tris


def _analyze_aren_landmarks(mesh_obj: bpy.types.Object, neck_override: Optional[float] = None) -> Dict[str, Any]:
    """Infer anatomical joint landmarks for 2.5-head to 4.5-head anime A-pose humanoid (facing -Y, Z-up)."""
    verts = [v.co.copy() for v in mesh_obj.data.vertices]
    zs = [v.z for v in verts]
    xs = [v.x for v in verts]
    min_z, max_z = min(zs), max(zs)
    h = max(0.5, max_z - min_z)
    max_abs_x = max(abs(min(xs)), abs(max(xs)))

    # 1. Head peak X-span and neck Z (use height-normalized core |x| < 0.36*h so broad pauldrons/arms never hijack head scan)
    head_peak_z = 0.82 * h
    max_head_span = -1.0
    for step in range(70, 94):
        z_lo, z_hi = (step / 100.0) * h, ((step + 3) / 100.0) * h
        band = [v for v in verts if z_lo <= v.z <= z_hi and abs(v.x) < 0.36 * h]
        if len(band) < 12:
            band = [v for v in verts if z_lo <= v.z <= z_hi and abs(v.x) < 0.65 * max_abs_x]
        if len(band) >= 12:
            span = max(v.x for v in band) - min(v.x for v in band)
            if span > max_head_span:
                max_head_span = span
                head_peak_z = 0.5 * (z_lo + z_hi)

    head_half_x = max(0.12 * h, 0.5 * max_head_span)
    neck_z = 0.62 * h
    min_neck_span = 1e9
    scan_hi = min(68, max(58, int(round((head_peak_z / h) * 100.0)) - 3))
    scan_lo = max(57, scan_hi - 14)
    core_lim = min(head_half_x * 0.72, 0.24 * h)
    for step in range(scan_hi, scan_lo - 1, -1):
        z_lo, z_hi = (step / 100.0) * h, ((step + 2.5) / 100.0) * h
        core = [v for v in verts if z_lo <= v.z <= z_hi and abs(v.x) < core_lim and v.y < 0.14 * h]
        if len(core) >= 8:
            span = max(v.x for v in core) - min(v.x for v in core)
            if span < min_neck_span:
                min_neck_span = span
                neck_z = 0.5 * (z_lo + z_hi)
    neck_z = max(0.56 * h, min(0.70 * h, neck_z))
    if neck_override is not None and neck_override > 0.1:
        neck_z = neck_override

    # 2. Leg X centers at shin/ankle band (excluding wide boots rim if needed)
    leg_pts_l = [v for v in verts if 0.03 * h <= v.z <= 0.18 * h and v.x > 0.025 * h]
    leg_pts_r = [v for v in verts if 0.03 * h <= v.z <= 0.18 * h and v.x < -0.025 * h]
    leg_x = 0.12 * h
    if leg_pts_l and leg_pts_r:
        lx = sorted(v.x for v in leg_pts_l)[len(leg_pts_l) // 2]
        rx = sorted(abs(v.x) for v in leg_pts_r)[len(leg_pts_r) // 2]
        leg_x = 0.5 * (lx + rx)
    leg_x = max(0.065 * h, min(0.22 * h, leg_x))

    # 3. Crotch / tunic hem Z (highest gap before center bridges, clamped cleanly for leg pivot)
    skirt_z = 0.30 * h
    for step in range(12, 46):
        z_lo, z_hi = (step / 100.0) * h, ((step + 2.5) / 100.0) * h
        mid_band = [v for v in verts if z_lo <= v.z <= z_hi and abs(v.x) < 0.032 * h]
        if len(mid_band) >= 6:
            skirt_z = z_lo
            break
    skirt_z = max(0.20 * h, min(0.42 * h, skirt_z))
    crotch_z = max(skirt_z, 0.28 * h)

    # 4. Torso vs A-pose arm separation X (`torso_half_x` & `arm_split_x`)
    shoulder_z = neck_z - 0.065 * h
    waist_lo = max(crotch_z + 0.07 * h, 0.35 * h)
    waist_hi = max(waist_lo + 0.05 * h, shoulder_z - 0.06 * h)
    waist_band = [v for v in verts if waist_lo <= v.z <= waist_hi]
    torso_half_x = 0.14 * h
    arm_split_x = 0.20 * h
    if waist_band:
        # Look for gap in |x| histogram between torso/tunic and arms around [0.10*h .. 0.34*h]
        abs_xs = sorted(abs(v.x) for v in waist_band if abs(v.x) < 0.45 * max_abs_x)
        if abs_xs:
            best_gap = 0.0
            best_mid = 0.18 * h
            # Scan dense samples for largest horizontal gap between torso and A-pose arms
            lo_i = int(len(abs_xs) * 0.35)
            hi_i = int(len(abs_xs) * 0.94)
            for idx in range(max(1, lo_i), max(2, hi_i)):
                gap = abs_xs[idx] - abs_xs[idx - 1]
                if gap > best_gap and 0.10 * h <= abs_xs[idx] <= 0.34 * h:
                    best_gap = gap
                    best_mid = 0.5 * (abs_xs[idx] + abs_xs[idx - 1])
            if best_gap > 0.014 * h:
                arm_split_x = best_mid
                torso_half_x = best_mid * 0.88
            else:
                torso_half_x = max(0.11 * h, min(0.22 * h, abs_xs[int(len(abs_xs) * 0.68)]))
                arm_split_x = torso_half_x * 1.18

    shoulder_x = max(0.10 * h, min(0.20 * h, torso_half_x * 0.92))

    # 5. Distal arm trajectory: shoulder -> elbow -> wrist -> palm (NOT mean of whole arm!)
    def _trace_arm(side_sign: float) -> Tuple[Vector, Vector, Vector, Vector]:
        sh = Vector((side_sign * shoulder_x, 0.0, shoulder_z))
        arm_pts = [
            v for v in verts
            if (v.x * side_sign) > arm_split_x
            and (shoulder_z - 0.34 * h) <= v.z <= (shoulder_z + 0.03 * h)
        ]
        if len(arm_pts) < 10:
            hand = Vector((side_sign * 0.34 * h, -0.02 * h, shoulder_z - 0.25 * h))
            arm_v = hand - sh
            return sh, sh + arm_v * 0.45, sh + arm_v * 0.78, hand

        # Project along dominant outward-downward arm direction from shoulder
        mean_dir = (sum((p - sh for p in arm_pts), Vector()) / len(arm_pts)).normalized()
        projs = sorted((p - sh).dot(mean_dir) for p in arm_pts)
        max_reach = projs[int(len(projs) * 0.98)]

        def _slice_center(frac_lo: float, frac_hi: float, fallback_frac: float) -> Vector:
            d_lo, d_hi = frac_lo * max_reach, frac_hi * max_reach
            pts = [p for p in arm_pts if d_lo <= (p - sh).dot(mean_dir) <= d_hi]
            if not pts:
                return sh + mean_dir * (fallback_frac * max_reach)
            return sum(pts, Vector()) / len(pts)

        el = _slice_center(0.40, 0.54, 0.46)
        wr = _slice_center(0.68, 0.79, 0.74)
        palm = _slice_center(0.80, 0.91, 0.85)
        # Update shoulder Y cleanly to match upper arm root Y
        root_pts = [p for p in arm_pts if (p - sh).dot(mean_dir) <= 0.22 * max_reach]
        if root_pts:
            sh.y = sum(p.y for p in root_pts) / len(root_pts)
        return sh, el, wr, palm

    sh_l, el_l, wr_l, hand_l = _trace_arm(1.0)
    sh_r, el_r, wr_r, hand_r = _trace_arm(-1.0)

    # 6. Foot & toe landmarks
    foot_pts = [v for v in verts if v.z <= 0.07 * h]
    foot_y = (sum(v.y for v in foot_pts) / len(foot_pts)) if foot_pts else 0.0
    toe_y = min((v.y for v in foot_pts), default=-0.10 * h)

    return {
        "height": h,
        "head_peak_z": head_peak_z,
        "neck_z": neck_z,
        "shoulder_z": shoulder_z,
        "shoulder_x": shoulder_x,
        "torso_half_x": torso_half_x,
        "arm_split_x": arm_split_x,
        "skirt_z": skirt_z,
        "crotch_z": crotch_z,
        "leg_x": leg_x,
        "sh_l": sh_l, "el_l": el_l, "wr_l": wr_l, "hand_l": hand_l,
        "sh_r": sh_r, "el_r": el_r, "wr_r": wr_r, "hand_r": hand_r,
        "foot_y": foot_y,
        "toe_y": toe_y,
    }


def _point_segment_dist(p: Vector, a: Vector, b: Vector) -> float:
    ab = b - a
    len2 = ab.length_squared
    if len2 < 1e-8:
        return (p - a).length
    t = max(0.0, min(1.0, (p - a).dot(ab) / len2))
    return (p - (a + ab * t)).length


def _repair_humanoid_weights(mesh_obj: bpy.types.Object, arm_obj: bpy.types.Object, lm: Dict[str, Any]) -> Dict[str, Any]:
    """Enforce strict zone guards + manifold edge smoothing (100% head+hair lock, smooth joints, synced UV seams)."""
    bone_segs: Dict[str, Tuple[Vector, Vector]] = {}
    for bn in FK_DEFORM_BONES:
        b = arm_obj.data.bones.get(bn)
        if b is not None:
            bone_segs[bn] = (b.head_local.copy(), b.tail_local.copy())

    for bn in FK_DEFORM_BONES:
        if bn not in mesh_obj.vertex_groups:
            mesh_obj.vertex_groups.new(name=bn)

    h = float(lm["height"])
    neck_z = float(lm["neck_z"])
    shoulder_z = float(lm["shoulder_z"])
    crotch_z = float(lm["crotch_z"])
    skirt_z = float(lm["skirt_z"])
    arm_split_x = float(lm["arm_split_x"])
    torso_half_x = float(lm["torso_half_x"])
    arm_floor_z = min(float(lm["hand_l"].z), float(lm["hand_r"].z)) - 0.065 * h

    vg_by_idx = {vg.index: vg.name for vg in mesh_obj.vertex_groups}

    head_locked_verts = 0
    repaired_verts = 0
    zero_weight_after = 0

    head_lock_z = neck_z + 0.015 * h
    neck_band_lo = neck_z - 0.025 * h

    # Step 1: Zone-guard vertex weights (never strip valid Bone Heat weights just because of tiny spill)
    vert_weights: List[Dict[str, float]] = []
    locked_mask: List[bool] = []
    leg_side_mask: List[str] = []

    for v in mesh_obj.data.vertices:
        p = v.co
        if p.z >= head_lock_z:
            vert_weights.append({"head": 1.0})
            locked_mask.append(True)
            leg_side_mask.append("")
            head_locked_verts += 1
            continue

        if p.z >= neck_band_lo and abs(p.x) <= torso_half_x * 0.92:
            t = max(0.0, min(1.0, (p.z - neck_band_lo) / max(1e-4, head_lock_z - neck_band_lo)))
            vert_weights.append({"head": t, "chest": 1.0 - t})
            locked_mask.append(True)
            leg_side_mask.append("")
            continue

        locked_mask.append(False)
        # Strict side/region allowed bones (boots below arm_floor_z can NEVER touch hand/arm bones!)
        if p.x > arm_split_x and p.z >= arm_floor_z:
            allowed = ["upperarm.l", "lowerarm.l", "wrist.l", "hand.l"]
            if p.z >= shoulder_z - 0.08 * h and p.x < arm_split_x * 1.35:
                allowed.append("chest")
            leg_side_mask.append("")
        elif p.x < -arm_split_x and p.z >= arm_floor_z:
            allowed = ["upperarm.r", "lowerarm.r", "wrist.r", "hand.r"]
            if p.z >= shoulder_z - 0.08 * h and p.x > -arm_split_x * 1.35:
                allowed.append("chest")
            leg_side_mask.append("")
        elif p.z <= skirt_z + 0.02 * h:
            if p.z >= skirt_z - 0.02 * h and abs(p.x) < 0.055 * h:
                allowed = ["hips", "upperleg.l", "upperleg.r", "lowerleg.l", "lowerleg.r"]
                leg_side_mask.append("")
            else:
                side = "l" if p.x >= 0.0 else "r"
                allowed = [f"upperleg.{side}", f"lowerleg.{side}", f"foot.{side}", f"toes.{side}"]
                if p.z >= skirt_z - 0.03 * h:
                    allowed.append("hips")
                leg_side_mask.append(side)
        elif p.z <= crotch_z + 0.06 * h:
            if abs(p.x) < 0.035 * h:
                allowed = ["hips", "upperleg.l", "upperleg.r", "spine"]
                leg_side_mask.append("")
            else:
                side = "l" if p.x >= 0.0 else "r"
                allowed = ["hips", "spine", f"upperleg.{side}"]
                leg_side_mask.append(side)
        else:
            allowed = ["hips", "spine", "chest"]
            if p.x > torso_half_x * 0.68 and p.z >= shoulder_z - 0.10 * h:
                allowed.append("upperarm.l")
            elif p.x < -torso_half_x * 0.68 and p.z >= shoulder_z - 0.10 * h:
                allowed.append("upperarm.r")
            leg_side_mask.append("")

        kept: Dict[str, float] = {}
        for g in v.groups:
            bname = vg_by_idx.get(g.group, "")
            if bname in allowed and g.weight > 1e-4:
                kept[bname] = g.weight

        # Keep existing smooth Bone Heat weights whenever >= 0.15 valid weight exists!
        if sum(kept.values()) < 0.15:
            repaired_verts += 1
            kept = {}
            for bn in allowed:
                if bn not in bone_segs:
                    continue
                a, b = bone_segs[bn]
                d = _point_segment_dist(p, a, b)
                kept[bn] = 1.0 / ((d + 0.024 * h) ** 4)

        tot = sum(kept.values())
        if tot <= 1e-6:
            kept = {"chest": 1.0}
            tot = 1.0
        vert_weights.append({k: v_w / tot for k, v_w in kept.items()})

    # Step 2: Build adjacency across mesh edges (including coincident UV seam vertices!) and smooth 4 passes
    def _vkey(co: Vector) -> Tuple[float, float, float]:
        return (round(co.x, 4), round(co.y, 4), round(co.z, 4))

    pos_groups: Dict[Tuple[float, float, float], List[int]] = {}
    for v in mesh_obj.data.vertices:
        pos_groups.setdefault(_vkey(v.co), []).append(v.index)

    adj: List[set[int]] = [set() for _ in range(len(mesh_obj.data.vertices))]
    for e in mesh_obj.data.edges:
        a, b = e.vertices[0], e.vertices[1]
        for va in pos_groups[_vkey(mesh_obj.data.vertices[a].co)]:
            for vb in pos_groups[_vkey(mesh_obj.data.vertices[b].co)]:
                if va != vb:
                    adj[va].add(vb)
                    adj[vb].add(va)

    for _it in range(4):
        next_weights: List[Dict[str, float]] = [dict(w) for w in vert_weights]
        for idx in range(len(vert_weights)):
            if locked_mask[idx] or not adj[idx]:
                continue
            accum: Dict[str, float] = {}
            for k, val in vert_weights[idx].items():
                accum[k] = accum.get(k, 0.0) + val * 0.55
            n_share = 0.45 / float(len(adj[idx]))
            side = leg_side_mask[idx]
            for nb in adj[idx]:
                # Never smooth opposite leg across inner thigh gap!
                if side and leg_side_mask[nb] and leg_side_mask[nb] != side:
                    for k, val in vert_weights[idx].items():
                        accum[k] = accum.get(k, 0.0) + val * n_share
                    continue
                for k, val in vert_weights[nb].items():
                    if k == "head":
                        continue
                    if side and (("." in k) and (not k.endswith(f".{side}"))):
                        continue
                    accum[k] = accum.get(k, 0.0) + val * n_share
            tot = sum(accum.values())
            if tot > 1e-6:
                next_weights[idx] = {k: val / tot for k, val in accum.items()}
        vert_weights = next_weights

    # Step 3: Synchronize identical weights across coincident UV-seam vertices & write top-4 normalized weights
    for _, grp in pos_groups.items():
        if len(grp) <= 1:
            continue
        merged: Dict[str, float] = {}
        for vi in grp:
            for k, val in vert_weights[vi].items():
                merged[k] = merged.get(k, 0.0) + val
        tot = sum(merged.values())
        if tot > 1e-6:
            merged = {k: val / tot for k, val in merged.items()}
            for vi in grp:
                vert_weights[vi] = dict(merged)

    for vg in mesh_obj.vertex_groups:
        vg.remove(list(range(len(mesh_obj.data.vertices))))

    for idx, wdict in enumerate(vert_weights):
        top_items = sorted(wdict.items(), key=lambda kv: kv[1], reverse=True)[:4]
        total = sum(w for _, w in top_items)
        if total <= 1e-6:
            top_items = [("chest", 1.0)]
            total = 1.0
        for bn, w in top_items:
            mesh_obj.vertex_groups[bn].add([idx], w / total, "REPLACE")

    for v in mesh_obj.data.vertices:
        if sum(g.weight for g in v.groups) < 0.99:
            zero_weight_after += 1

    return {
        "total_verts": len(mesh_obj.data.vertices),
        "head_locked_verts": head_locked_verts,
        "zone_repaired_verts": repaired_verts,
        "zero_weight_verts": zero_weight_after,
    }


def _mount_single_kaykit_weapon(
    ai_arm: bpy.types.Object,
    glb_path: str,
    bone_name: str = "handslot.r",
    name: str = "Weapon",
    scale: float = 0.82,
    kind: str = "1h_melee",
    pitch_deg: float = 0.0,
) -> bpy.types.Object:
    """Mount a KayKit weapon/staff/shield cleanly onto handslot.r or handslot.l."""
    imported = _import_glb_clean(glb_path)
    meshes = [o for o in imported if o.type == "MESH"]
    for nm in imported:
        if nm.type != "MESH":
            bpy.data.objects.remove(nm, do_unlink=True)
    if not meshes:
        raise RuntimeError(f"No mesh in weapon GLB: {glb_path}")

    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.parent = None
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    w_obj = bpy.context.view_layer.objects.active
    w_obj.name = name

    for mat in w_obj.data.materials:
        nt = getattr(mat, "node_tree", None) if mat else None
        if nt:
            for node in nt.nodes:
                if node.type == "BSDF_PRINCIPLED":
                    node.inputs["Metallic"].default_value = 0.0
                    node.inputs["Roughness"].default_value = 0.90
                    if "Specular IOR Level" in node.inputs:
                        node.inputs["Specular IOR Level"].default_value = 0.12
                elif node.type == "TEX_IMAGE" and node.image is not None:
                    node.image.pack()

    if abs(scale - 1.0) > 1e-4:
        bm_s = bmesh.new()
        bm_s.from_mesh(w_obj.data)
        for v in bm_s.verts:
            v.co *= scale
        bm_s.normal_update()
        bm_s.to_mesh(w_obj.data)
        bm_s.free()
        w_obj.data.update()

    w_obj.parent = ai_arm
    w_obj.parent_type = "BONE"
    w_obj.parent_bone = bone_name
    w_obj.matrix_parent_inverse = Matrix.Identity(4)

    bone = ai_arm.data.bones[bone_name]
    bone_len = (bone.tail_local - bone.head_local).length
    w_obj.rotation_mode = "QUATERNION"
    w_obj.scale = (1.0, 1.0, 1.0)

    if kind == "shield":
        # Match Knight.glb / Barbarian.glb Round_Shield exact handslot.l attachment
        w_obj.location = (0.0, -0.095, 0.1559 * max(0.75, scale))
        w_obj.rotation_quaternion = Quaternion((0.7071068, -0.7071068, 0.0, 0.0))
    elif kind == "staff":
        # In Idle, handslot.r has bone_X ~ world -Z (down), bone_Y ~ world -Y (forward), bone_Z ~ world -X (right).
        # Rotate around bone_Z by +pitch_deg to tilt staff tip UP (+Z) and forward (-Y)!
        w_obj.location = (0.0, -bone_len * 0.85, 0.0)
        base_m = Matrix(((-1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0)))
        tilt_m = Euler((0.0, 0.0, math.radians(pitch_deg)), "XYZ").to_matrix()
        w_obj.rotation_quaternion = (tilt_m @ base_m).to_quaternion()
    elif kind == "1h_axe":
        # +local_Z maps to +bone_Y (-Y forward), pitched UP around bone_Z; blade (-local_X) faces +bone_X (down-forward strike)!
        w_obj.location = (0.0, -bone_len * 0.70, 0.0)
        base_m = Matrix(((-1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0)))
        tilt_m = Euler((0.0, 0.0, math.radians(pitch_deg)), "XYZ").to_matrix()
        w_obj.rotation_quaternion = (tilt_m @ base_m).to_quaternion()
    else:
        # 1H Sword / Blade matching Knight.glb 1H_Sword exact grip matrix (optional upward pitch around bone_Z)
        w_obj.location = (0.0, -bone_len * 0.70, 0.0)
        base_m = Matrix(((-1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0)))
        if abs(pitch_deg) > 1e-3:
            tilt_m = Euler((0.0, 0.0, math.radians(pitch_deg)), "XYZ").to_matrix()
            w_obj.rotation_quaternion = (tilt_m @ base_m).to_quaternion()
        else:
            w_obj.rotation_quaternion = base_m.to_quaternion()

    return w_obj


def _mount_kaykit_sword(ai_arm: bpy.types.Object, sword_glb: Optional[str], knight_sword_fallback: Optional[bpy.types.Object], sword_scale: float) -> bpy.types.Object:
    """Mount KayKit 1H_Sword onto handslot.r matching Knight.glb's exact grip matrix."""
    sword_obj: Optional[bpy.types.Object] = None
    if sword_glb and os.path.exists(sword_glb):
        imported = _import_glb_clean(sword_glb)
        meshes = [o for o in imported if o.type == "MESH"]
        for nm in imported:
            if nm.type != "MESH":
                bpy.data.objects.remove(nm, do_unlink=True)
        if meshes:
            bpy.ops.object.select_all(action="DESELECT")
            for m in meshes:
                m.parent = None
                m.select_set(True)
            bpy.context.view_layer.objects.active = meshes[0]
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            if len(meshes) > 1:
                bpy.ops.object.join()
            sword_obj = bpy.context.view_layer.objects.active
            sword_obj.name = "1H_Sword"
            if knight_sword_fallback is not None:
                bpy.data.objects.remove(knight_sword_fallback, do_unlink=True)

    if sword_obj is None:
        if knight_sword_fallback is None:
            raise RuntimeError("Neither adv_sword_1handed.glb nor Knight 1H_Sword found!")
        sword_obj = knight_sword_fallback
        sword_obj.name = "1H_Sword"
        sword_obj.parent = None

    # Clean PBR settings on sword material without replacing its texture
    for mat in sword_obj.data.materials:
        nt = getattr(mat, "node_tree", None) if mat else None
        if nt:
            for node in nt.nodes:
                if node.type == "BSDF_PRINCIPLED":
                    node.inputs["Metallic"].default_value = 0.0
                    node.inputs["Roughness"].default_value = 0.90
                    if "Specular IOR Level" in node.inputs:
                        node.inputs["Specular IOR Level"].default_value = 0.12
                elif node.type == "TEX_IMAGE" and node.image is not None:
                    node.image.pack()

    # Scale sword cleanly in local space before bone-parenting
    if abs(sword_scale - 1.0) > 1e-4:
        bm_s = bmesh.new()
        bm_s.from_mesh(sword_obj.data)
        for v in bm_s.verts:
            v.co *= sword_scale
        bm_s.normal_update()
        bm_s.to_mesh(sword_obj.data)
        bm_s.free()
        sword_obj.data.update()

    # Attach to handslot.r using Knight.glb's exact BONE parent transform (blade +Z -> bone +Y forward -Y)
    sword_obj.parent = ai_arm
    sword_obj.parent_type = "BONE"
    sword_obj.parent_bone = "handslot.r"
    sword_obj.matrix_parent_inverse = Matrix.Identity(4)

    bone = ai_arm.data.bones["handslot.r"]
    bone_len = (bone.tail_local - bone.head_local).length
    # Place sword grip right at palm center (bone head, offset back by ~0.70 * bone_len from tail)
    sword_obj.location = (0.0, -bone_len * 0.70, 0.0)
    sword_obj.rotation_mode = "QUATERNION"
    # Match Knight.glb matrix_basis: local +X -> -X, local +Y -> +Z, local +Z (blade) -> +Y (bone tail direction)
    rot_m = Matrix(((-1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0)))
    sword_obj.rotation_quaternion = rot_m.to_quaternion()
    sword_obj.scale = (1.0, 1.0, 1.0)
    return sword_obj


def rig_and_animate_humanoid(
    body_obj: bpy.types.Object,
    knight_glb: str,
    weapon_specs: Optional[List[Dict[str, Any]]] = None,
    neck_override: Optional[float] = None,
    knight_sword_fallback_enable: bool = False,
) -> Tuple[bpy.types.Object, List[bpy.types.Object], Dict[str, Any]]:
    """Fit KayKit 41-bone Rig_Medium, skin with zone guard, retarget 7 KayKit clips + aliases, and mount 0..N weapons."""
    bpy.context.scene.render.fps = 60

    knight_objs = _import_glb_clean(knight_glb)
    ref_arm = next((o for o in knight_objs if o.type == "ARMATURE"), None)
    if ref_arm is None:
        raise RuntimeError(f"No armature in {knight_glb}")
    ref_arm.name = "KayKitRefRig"

    # Clear custom bone shapes on ref_arm and preserve 1H_Sword only as fallback
    for pb in ref_arm.pose.bones:
        pb.custom_shape = None
    knight_sword = None
    for o in knight_objs:
        if o == ref_arm:
            continue
        if o.name.split(".")[0] == "1H_Sword" and o.type == "MESH" and knight_sword is None:
            knight_sword = o
            knight_sword.parent = None
        else:
            bpy.data.objects.remove(o, do_unlink=True)

    # Clear active action on ref_arm so rest pose & edit bones are clean
    if ref_arm.animation_data:
        ref_arm.animation_data.action = None
    for pb in ref_arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)

    lm = _analyze_aren_landmarks(body_obj, neck_override=neck_override)
    h = float(lm["height"])
    neck_z = float(lm["neck_z"])
    shoulder_z = float(lm["shoulder_z"])
    crotch_z = float(lm["crotch_z"])
    leg_x = float(lm["leg_x"])
    foot_y = float(lm["foot_y"])
    toe_y = float(lm["toe_y"])

    ai_arm_data = ref_arm.data.copy()
    ai_arm_data.name = "Rig_Medium_ArenAI"
    ai_arm = bpy.data.objects.new("Rig", ai_arm_data)
    bpy.context.scene.collection.objects.link(ai_arm)

    ref_hips_z = ref_arm.data.bones["hips"].head_local.z

    bpy.context.view_layer.objects.active = ai_arm
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = ai_arm_data.edit_bones

    hips_z = crotch_z * 1.02
    spine_z = hips_z + (shoulder_z - hips_z) * 0.38
    chest_z = shoulder_z * 0.90

    ebs["root"].head = Vector((0.0, 0.0, 0.0))
    ebs["root"].tail = Vector((0.0, 0.0, 0.14 * h))
    ebs["root"].align_roll(Vector((0.0, -1.0, 0.0)))

    ebs["hips"].head = Vector((0.0, 0.0, hips_z))
    ebs["hips"].tail = Vector((0.0, 0.0, spine_z))
    ebs["hips"].align_roll(Vector((0.0, -1.0, 0.0)))

    ebs["spine"].head = Vector((0.0, 0.0, spine_z))
    ebs["spine"].tail = Vector((0.0, 0.0, chest_z))
    ebs["spine"].align_roll(Vector((0.0, -1.0, 0.0)))

    ebs["chest"].head = Vector((0.0, 0.0, chest_z))
    ebs["chest"].tail = Vector((0.0, 0.0, neck_z))
    ebs["chest"].align_roll(Vector((0.0, -1.0, 0.0)))

    ebs["head"].head = Vector((0.0, 0.0, neck_z))
    ebs["head"].tail = Vector((0.0, 0.0, neck_z + 0.16 * h))
    ebs["head"].align_roll(Vector((0.0, -1.0, 0.0)))

    for side, sx, sh_pt, el_pt, wr_pt, hand_pt in (
        ("l", 1.0, lm["sh_l"], lm["el_l"], lm["wr_l"], lm["hand_l"]),
        ("r", -1.0, lm["sh_r"], lm["el_r"], lm["wr_r"], lm["hand_r"]),
    ):
        arm_dir = (hand_pt - sh_pt).normalized()
        tip_pt = hand_pt + arm_dir * (0.065 * h)

        ebs[f"upperarm.{side}"].head = sh_pt
        ebs[f"upperarm.{side}"].tail = el_pt
        ebs[f"upperarm.{side}"].align_roll(Vector((0.0, 0.0, 1.0)))

        ebs[f"lowerarm.{side}"].head = el_pt
        ebs[f"lowerarm.{side}"].tail = wr_pt
        ebs[f"lowerarm.{side}"].align_roll(Vector((0.0, 0.0, 1.0)))

        ebs[f"wrist.{side}"].head = wr_pt
        ebs[f"wrist.{side}"].tail = hand_pt
        ebs[f"wrist.{side}"].align_roll(Vector((0.0, 0.0, 1.0)))

        ebs[f"hand.{side}"].head = hand_pt
        ebs[f"hand.{side}"].tail = tip_pt
        ebs[f"hand.{side}"].align_roll(Vector((0.0, 0.0, 1.0)))

        # Match Knight.glb handslot roll (points -Y forward, Z-axis UP) placed right in palm center
        ebs[f"handslot.{side}"].head = hand_pt.copy()
        ebs[f"handslot.{side}"].tail = hand_pt - Vector((0.0, 0.112, 0.0))
        ebs[f"handslot.{side}"].align_roll(Vector((0.0, 0.0, 1.0)))

        # Legs aligned cleanly to KayKit leg roll (+Y backward)
        hip_leg = Vector((sx * leg_x, foot_y * 0.35, crotch_z * 1.02))
        knee_pt = Vector((sx * leg_x, foot_y * 0.65 - 0.008 * h, crotch_z * 0.54))
        ankle_pt = Vector((sx * leg_x, foot_y, 0.055 * h))
        ball_pt = Vector((sx * leg_x, 0.5 * (foot_y + toe_y), 0.015 * h))
        toe_pt = Vector((sx * leg_x, toe_y, 0.015 * h))

        ebs[f"upperleg.{side}"].head = hip_leg
        ebs[f"upperleg.{side}"].tail = knee_pt
        ebs[f"upperleg.{side}"].align_roll(Vector((0.0, 1.0, 0.0)))

        ebs[f"lowerleg.{side}"].head = knee_pt
        ebs[f"lowerleg.{side}"].tail = ankle_pt
        ebs[f"lowerleg.{side}"].align_roll(Vector((0.0, 1.0, 0.0)))

        ebs[f"foot.{side}"].head = ankle_pt
        ebs[f"foot.{side}"].tail = ball_pt
        ebs[f"foot.{side}"].align_roll(Vector((0.0, 0.65, -0.75)))

        ebs[f"toes.{side}"].head = ball_pt
        ebs[f"toes.{side}"].tail = toe_pt
        ebs[f"toes.{side}"].align_roll(Vector((0.0, 0.0, 1.0)))

    # Mark ONLY 20 FK bones as deform during ARMATURE_AUTO so IK helpers & handslots never steal weights
    for eb in ebs:
        eb.use_deform = (eb.name in FK_DEFORM_BONES)

    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in ai_arm.pose.bones:
        pb.custom_shape = None
        pb.rotation_mode = "QUATERNION"

    # Bone Heat on a temporary watertight welded copy (so UV-seam splits never distort Bone Heat!),
    # then zone-repair + edge-smooth + transfer synced weights back to body_obj.
    bm_skin = bmesh.new()
    bm_skin.from_mesh(body_obj.data)
    bmesh.ops.remove_doubles(bm_skin, verts=bm_skin.verts, dist=1e-4)
    welded_mesh = bpy.data.meshes.new("_tmp_welded_skin")
    bm_skin.to_mesh(welded_mesh)
    bm_skin.free()
    welded_obj = bpy.data.objects.new("_tmp_welded_skin", welded_mesh)
    bpy.context.scene.collection.objects.link(welded_obj)

    bpy.ops.object.select_all(action="DESELECT")
    welded_obj.select_set(True)
    ai_arm.select_set(True)
    bpy.context.view_layer.objects.active = ai_arm
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    except Exception as exc:
        print(f"[AREN_AI_RIG] ARMATURE_AUTO warning ({exc}), falling back to zonal capsule weights")
        welded_obj.parent = ai_arm
        mod = welded_obj.modifiers.new("Armature", "ARMATURE")
        mod.object = ai_arm

    weight_stats = _repair_humanoid_weights(welded_obj, ai_arm, lm)

    # Copy synced clean weights from watertight welded_obj onto body_obj by spatial coordinate
    body_obj.parent = ai_arm
    arm_mod = body_obj.modifiers.new("Armature", "ARMATURE")
    arm_mod.object = ai_arm
    w_vg_names = {vg.index: vg.name for vg in welded_obj.vertex_groups}
    for bn in FK_DEFORM_BONES:
        if bn not in body_obj.vertex_groups:
            body_obj.vertex_groups.new(name=bn)
    w_by_pos: Dict[Tuple[float, float, float], List[Tuple[str, float]]] = {}
    for wv in welded_obj.data.vertices:
        pk = (round(wv.co.x, 4), round(wv.co.y, 4), round(wv.co.z, 4))
        w_by_pos[pk] = [(w_vg_names[g.group], g.weight) for g in wv.groups if g.weight > 1e-5]
    for bv in body_obj.data.vertices:
        pk = (round(bv.co.x, 4), round(bv.co.y, 4), round(bv.co.z, 4))
        for bn, w in w_by_pos.get(pk, [("chest", 1.0)]):
            body_obj.vertex_groups[bn].add([bv.index], w, "REPLACE")

    bpy.data.objects.remove(welded_obj, do_unlink=True)
    bpy.data.meshes.remove(welded_mesh)

    # Restore use_deform=True across all 41 bones to preserve KayKit Rig_Medium joint table
    for b in ai_arm.data.bones:
        b.use_deform = True

    # World-space Copy Rotation constraints (including handslot.l/r so sword angle matches Knight.glb!)
    for pb in ai_arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        if pb.name in RETARGET_BONES:
            c = pb.constraints.new("COPY_ROTATION")
            c.target = ref_arm
            c.subtarget = pb.name
            c.target_space = "WORLD"
            c.owner_space = "WORLD"
            c.mix_mode = "REPLACE"

    ref_arm.animation_data_create()
    ai_arm.animation_data_create()
    hips_scale = hips_z / max(ref_hips_z, 0.1)
    ref_hips_rest = ref_arm.data.bones["hips"].head_local.copy()
    ai_hips_rest_local = ai_arm.data.bones["hips"].matrix_local.to_3x3()

    source_actions_to_remove = set(bpy.data.actions)
    created_tracks: List[str] = []

    for src_name, dst_names in HUMANOID_ANIM_MAP:
        src_act = bpy.data.actions.get(src_name)
        if src_act is None:
            raise RuntimeError(f"Required KayKit action '{src_name}' missing from {knight_glb}")

        f_start = int(round(src_act.frame_range[0]))
        f_end = max(f_start + 1, int(round(src_act.frame_range[1])))
        ref_arm.animation_data.action = src_act
        if hasattr(ref_arm.animation_data, "action_slot") and hasattr(src_act, "slots") and len(src_act.slots) > 0:
            ref_arm.animation_data.action_slot = src_act.slots[0]

        baked_act = bpy.data.actions.new(f"_tmp_baked_{dst_names[0]}")
        baked_act.use_fake_user = True
        ai_arm.animation_data.action = baked_act

        bpy.context.view_layer.objects.active = ai_arm
        for fr in range(f_start, f_end + 1):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()

            # Pass 1: snapshot constrained world matrices cleanly before writing local rotations
            ref_hips_pb = ref_arm.pose.bones["hips"]
            ref_delta = (ref_arm.matrix_world @ ref_hips_pb.head) - ref_hips_rest
            hips_loc = ai_hips_rest_local.inverted() @ (ref_delta * hips_scale)

            eval_mats = {bn: ai_arm.pose.bones[bn].matrix.copy() for bn in RETARGET_BONES}

            # Pass 2: decompose & keyframe local quaternions relative to parent
            ai_arm.pose.bones["hips"].location = hips_loc
            ai_arm.pose.bones["hips"].keyframe_insert("location", frame=fr)

            for bn in RETARGET_BONES:
                pb = ai_arm.pose.bones[bn]
                eval_mat = eval_mats[bn]
                if pb.parent:
                    parent_eval = eval_mats.get(pb.parent.name, pb.parent.matrix)
                    parent_rest = pb.parent.bone.matrix_local
                    rel_rest = parent_rest.inverted() @ pb.bone.matrix_local
                    local_mat = (parent_eval @ rel_rest).inverted() @ eval_mat
                else:
                    local_mat = pb.bone.matrix_local.inverted() @ eval_mat
                pb.rotation_quaternion = local_mat.to_quaternion()
                pb.keyframe_insert("rotation_quaternion", frame=fr)

        ai_arm.animation_data.action = None
        for alias in dst_names:
            act_copy = baked_act.copy()
            act_copy.name = alias
            act_copy.use_fake_user = True
            trk = ai_arm.animation_data.nla_tracks.new()
            trk.name = alias
            st = trk.strips.new(alias, f_start, act_copy)
            st.name = alias
            st.frame_start = f_start
            st.frame_end = f_end
            st.action_frame_start = f_start
            st.action_frame_end = f_end
            if hasattr(st, "action_slot") and hasattr(act_copy, "slots") and len(act_copy.slots) > 0:
                st.action_slot = act_copy.slots[0]
            created_tracks.append(alias)

        bpy.data.actions.remove(baked_act)

    # Remove Copy Rotation constraints & clean unused source Knight actions/armature
    for pb in ai_arm.pose.bones:
        for c in list(pb.constraints):
            pb.constraints.remove(c)
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)

    bpy.data.objects.remove(ref_arm, do_unlink=True)
    for sa in source_actions_to_remove:
        if sa.name in bpy.data.actions and sa.name not in created_tracks:
            bpy.data.actions.remove(sa)

    # Set idle as active preview action at frame 0 (safe clean rest pose)
    if "idle" in bpy.data.actions:
        ai_arm.animation_data.action = bpy.data.actions["idle"]
        if hasattr(ai_arm.animation_data, "action_slot") and len(bpy.data.actions["idle"].slots) > 0:
            ai_arm.animation_data.action_slot = bpy.data.actions["idle"].slots[0]

    # Mount 0..N weapons onto handslot.r / handslot.l
    weapon_objs: List[bpy.types.Object] = []
    if weapon_specs is None:
        if knight_sword_fallback_enable and knight_sword is not None:
            weapon_objs.append(_mount_kaykit_sword(ai_arm, None, knight_sword, sword_scale=0.85))
        elif knight_sword is not None:
            bpy.data.objects.remove(knight_sword, do_unlink=True)
    else:
        used_fallback = False
        for wspec in weapon_specs:
            glb_p = wspec.get("glb")
            if glb_p and os.path.exists(glb_p):
                weapon_objs.append(
                    _mount_single_kaykit_weapon(
                        ai_arm,
                        glb_p,
                        bone_name=wspec.get("bone", "handslot.r"),
                        name=wspec.get("name", "Weapon"),
                        scale=float(wspec.get("scale", 0.82)),
                        kind=wspec.get("kind", "1h_melee"),
                        pitch_deg=float(wspec.get("pitch_deg", 0.0)),
                    )
                )
            elif wspec.get("fallback_knight_sword") and knight_sword is not None and not used_fallback:
                weapon_objs.append(_mount_kaykit_sword(ai_arm, None, knight_sword, sword_scale=float(wspec.get("scale", 0.85))))
                used_fallback = True
        if not used_fallback and knight_sword is not None:
            bpy.data.objects.remove(knight_sword, do_unlink=True)

    # Animated anti-explosion bounding-box audit across all 7 primary animations (5 frames each)
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()
    rest_pts = [v.co.copy() for v in body_obj.data.vertices]
    rest_h = max(p.z for p in rest_pts) - min(p.z for p in rest_pts)
    max_body_ratio = 1.0
    max_full_ratio = 1.0
    depsgraph = bpy.context.evaluated_depsgraph_get()

    saved_act = ai_arm.animation_data.action
    saved_slot = getattr(ai_arm.animation_data, "action_slot", None)
    for _, dst_names in HUMANOID_ANIM_MAP:
        act = bpy.data.actions.get(dst_names[0])
        if act is None:
            continue
        ai_arm.animation_data.action = act
        if hasattr(ai_arm.animation_data, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
            ai_arm.animation_data.action_slot = act.slots[0]
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        samples = sorted({f0 + int(round((f1 - f0) * k / 4.0)) for k in range(5)})
        for fr in samples:
            bpy.context.scene.frame_set(fr)
            depsgraph.update()
            ev_body = body_obj.evaluated_get(depsgraph)
            ev_bm = ev_body.to_mesh()
            b_pts = [ev_body.matrix_world @ v.co for v in ev_bm.vertices]
            b_span = max(
                max(p.z for p in b_pts) - min(p.z for p in b_pts),
                max(p.x for p in b_pts) - min(p.x for p in b_pts),
                max(p.y for p in b_pts) - min(p.y for p in b_pts),
            )
            max_body_ratio = max(max_body_ratio, b_span / max(rest_h, 0.1))
            ev_body.to_mesh_clear()

            all_pts = list(b_pts)
            for w_obj in weapon_objs:
                ev_w = w_obj.evaluated_get(depsgraph)
                all_pts.extend(ev_w.matrix_world @ v.co for v in ev_w.data.vertices)
            f_span = max(
                max(p.z for p in all_pts) - min(p.z for p in all_pts),
                max(p.x for p in all_pts) - min(p.x for p in all_pts),
                max(p.y for p in all_pts) - min(p.y for p in all_pts),
            )
            max_full_ratio = max(max_full_ratio, f_span / max(rest_h, 0.1))

    ai_arm.animation_data.action = saved_act
    if saved_slot is not None and hasattr(ai_arm.animation_data, "action_slot"):
        ai_arm.animation_data.action_slot = saved_slot
    for pb in ai_arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()

    rig_metrics = {
        "bone_count": len(ai_arm.data.bones),
        "landmarks_m": {
            "height": round(h, 4),
            "neck_z": round(neck_z, 4),
            "shoulder_z": round(shoulder_z, 4),
            "crotch_z": round(crotch_z, 4),
            "skirt_z": round(float(lm["skirt_z"]), 4),
            "leg_x": round(leg_x, 4),
            "hand_r": [round(float(x), 4) for x in lm["hand_r"]],
            "hand_l": [round(float(x), 4) for x in lm["hand_l"]],
        },
        "weight_stats": weight_stats,
        "max_anim_bbox_ratio": round(max_body_ratio, 4),
        "max_anim_bbox_with_sword_ratio": round(max_full_ratio, 4),
        "exploded": max_body_ratio >= MAX_ANIM_BBOX_RATIO,
        "tracks": created_tracks,
    }
    return ai_arm, weapon_objs, rig_metrics


def rig_and_animate_aren(
    body_obj: bpy.types.Object,
    knight_glb: str,
    sword_glb: Optional[str],
    sword_scale: float = 0.85,
    neck_override: Optional[float] = None,
) -> Tuple[bpy.types.Object, bpy.types.Object, Dict[str, Any]]:
    """Backwards-compatible Aren wrapper returning (ai_arm, sword_obj, rig_metrics)."""
    wspecs = [
        {
            "glb": sword_glb,
            "bone": "handslot.r",
            "name": "1H_Sword",
            "scale": sword_scale,
            "kind": "1h_melee",
            "fallback_knight_sword": True,
        }
    ]
    ai_arm, weapon_objs, rig_metrics = rig_and_animate_humanoid(
        body_obj,
        knight_glb=knight_glb,
        weapon_specs=wspecs,
        neck_override=neck_override,
        knight_sword_fallback_enable=True,
    )
    return ai_arm, weapon_objs[0], rig_metrics


def audit_exported_glb(glb_path: str) -> Dict[str, Any]:
    """Audit exported GLB binary chunk + re-import texture check."""
    with open(glb_path, "rb") as f:
        data = f.read()
    magic, _ver, _tot = struct.unpack("<3I", data[:12])
    if magic != 0x46546C67:
        raise RuntimeError(f"Invalid GLB header in {glb_path}")
    chunk_len, _chunk_type = struct.unpack("<2I", data[12:20])
    gltf = json.loads(data[20 : 20 + chunk_len].decode("utf-8"))

    accessors = gltf.get("accessors", [])
    meshes = gltf.get("meshes", [])
    images = gltf.get("images", [])
    skins = gltf.get("skins", [])
    anims = [a.get("name", "") for a in gltf.get("animations", [])]

    total_tris = 0
    min_xyz = [1e9, 1e9, 1e9]
    max_xyz = [-1e9, -1e9, -1e9]
    body_min_xyz = [1e9, 1e9, 1e9]
    body_max_xyz = [-1e9, -1e9, -1e9]
    for mesh in meshes:
        m_low = mesh.get("name", "").lower()
        is_body = ("_ai" in m_low) or ("body" in m_low)
        for prim in mesh.get("primitives", []):
            attrs = prim.get("attributes", {})
            if "indices" in prim:
                total_tris += accessors[prim["indices"]]["count"] // 3
            elif "POSITION" in attrs:
                total_tris += accessors[attrs["POSITION"]]["count"] // 3
            if "POSITION" in attrs:
                acc = accessors[attrs["POSITION"]]
                pmin = acc.get("min", [0, 0, 0])
                pmax = acc.get("max", [0, 0, 0])
                for i in range(3):
                    min_xyz[i] = min(min_xyz[i], pmin[i])
                    max_xyz[i] = max(max_xyz[i], pmax[i])
                    if is_body:
                        body_min_xyz[i] = min(body_min_xyz[i], pmin[i])
                        body_max_xyz[i] = max(body_max_xyz[i], pmax[i])

    external_uris = [im.get("uri") for im in images if "uri" in im and not im["uri"].startswith("data:")]
    bone_count = len(skins[0].get("joints", [])) if skins else 0

    required_anims = [alias for _, aliases in HUMANOID_ANIM_MAP for alias in aliases]
    missing_anims = [a for a in required_anims if a not in anims]

    # Re-import GLB in clean Blender scene to verify packed image dimensions & world-space grounded idle height
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path, disable_bone_shape=True)
    reimported_imgs = [
        {"name": im.name, "width": int(im.size[0]), "height": int(im.size[1])}
        for im in bpy.data.images
        if im.size[0] > 0 and im.size[1] > 0
    ]
    has_2048 = any(im["width"] == 2048 and im["height"] == 2048 for im in reimported_imgs)

    if body_min_xyz[0] > 1e8:
        body_min_xyz, body_max_xyz = min_xyz, max_xyz

    return {
        "file": os.path.relpath(glb_path, PROJECT_ROOT).replace("\\", "/"),
        "file_bytes": len(data),
        "total_tris": total_tris,
        "within_tri_budget_15k_20k": TRI_MIN_TOTAL <= total_tris <= TRI_MAX_TOTAL,
        "bones": bone_count,
        "animations": anims,
        "missing_required_anims": missing_anims,
        "embedded_images": reimported_imgs,
        "has_2048x2048_embedded": has_2048,
        "external_uris": external_uris,
        "body_bbox_godot_m": [round(body_max_xyz[i] - body_min_xyz[i], 4) for i in range(3)],
        "body_min_y_godot_m": round(body_min_xyz[1], 4),
    }


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Rig Round 3 high-poly AI Aren onto KayKit 41-bone Rig_Medium.")
    parser.add_argument("--input", default="", help="Raw textured AI Aren .glb (auto-discovers in third_party_packs/round3_ai_raw/ if empty)")
    parser.add_argument("--out", default=OUT_GLB_DEFAULT, help="Output GLB path")
    parser.add_argument("--yaw", default="auto", help="Yaw in deg or 'auto' to face -Y in Blender (+Z in Godot)")
    parser.add_argument("--sword-scale", type=float, default=0.85, help="Scale multiplier for KayKit 1H_Sword")
    parser.add_argument("--shadow-lift", type=float, default=0.0, help="Optional gentle dark shadow toe lift [0..1] (0=untouched)")
    parser.add_argument("--neck-z", type=float, default=0.0, help="Optional neck Z override in normalized 2.357m space")
    parser.add_argument("--report", default=REPORT_DEFAULT, help="Path to write JSON metrics (partial/blender section)")
    args = parser.parse_args(argv)

    t0 = time.time()
    raw_glb = args.input or find_raw_aren_glb(RAW_DIR_DEFAULT)
    if not raw_glb or not os.path.exists(raw_glb):
        print(f"[AREN_AI_RIG] ERROR: No raw AI Aren .glb found in {RAW_DIR_DEFAULT} (or --input missing)")
        return 2

    knight_glb = _first_existing(KAYKIT_KNIGHT_CANDIDATES)
    if not knight_glb:
        raise RuntimeError(f"Knight.glb not found in candidates: {KAYKIT_KNIGHT_CANDIDATES}")
    sword_glb = _first_existing(KAYKIT_SWORD_CANDIDATES)

    body_obj, tex_info = _prepare_raw_body_mesh(raw_glb)
    main_img = bpy.data.images.get("Aren_AI_Albedo_Native")
    if main_img is None:
        raise RuntimeError("Missing Aren_AI_Albedo_Native image")

    if args.shadow_lift > 1e-4:
        tex_info["shadow_lifted"] = _apply_optional_shadow_lift(main_img, args.shadow_lift)
    _configure_clean_material(body_obj, main_img)

    if str(args.yaw).lower() == "auto":
        yaw_deg, orient_diag = _detect_front_yaw_deg(body_obj)
    else:
        yaw_deg = float(args.yaw)
        orient_diag = {"chosen_yaw_deg": yaw_deg, "manual_override": True}

    _orient_ground_and_scale(body_obj, yaw_deg=yaw_deg, target_height=TARGET_HEIGHT_M)

    # Check exact sword triangle count for budget math
    sword_tris = SWORD_TRIS_ESTIMATE
    if sword_glb and os.path.exists(sword_glb):
        tmp_objs = _import_glb_clean(sword_glb)
        sword_tris = sum(max(0, len(p.vertices) - 2) for o in tmp_objs if o.type == "MESH" for p in o.data.polygons)
        for o in tmp_objs:
            bpy.data.objects.remove(o, do_unlink=True)

    raw_body_tris, final_body_tris = _enforce_triangle_budget(body_obj, sword_tris=sword_tris)

    neck_ov = args.neck_z if args.neck_z > 0.1 else None
    ai_arm, sword_obj, rig_metrics = rig_and_animate_aren(
        body_obj,
        knight_glb=knight_glb,
        sword_glb=sword_glb,
        sword_scale=args.sword_scale,
        neck_override=neck_ov,
    )

    body_obj.data.validate(verbose=False)
    sword_obj.data.validate(verbose=False)

    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    sword_obj.select_set(True)
    ai_arm.select_set(True)
    bpy.context.view_layer.objects.active = ai_arm

    bpy.ops.export_scene.gltf(
        filepath=args.out,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="NONE",
        export_extras=False,
        export_skins=True,
        export_def_bones=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_anim_slide_to_zero=True,
        export_optimize_animation_size=True,
        export_rest_position_armature=True,
    )

    elapsed = round(time.time() - t0, 2)
    glb_audit = audit_exported_glb(args.out)

    passed = (
        glb_audit["within_tri_budget_15k_20k"]
        and glb_audit["bones"] == 41
        and len(glb_audit["missing_required_anims"]) == 0
        and len(glb_audit["external_uris"]) == 0
        and not rig_metrics["exploded"]
        and rig_metrics["weight_stats"]["zero_weight_verts"] == 0
    )

    summary = {
        "raw_input_glb": os.path.relpath(raw_glb, PROJECT_ROOT).replace("\\", "/"),
        "output_glb": os.path.relpath(args.out, PROJECT_ROOT).replace("\\", "/"),
        "elapsed_sec": elapsed,
        "orientation_diagnostics": orient_diag,
        "texture_preservation": tex_info,
        "raw_body_tris": raw_body_tris,
        "final_body_tris": final_body_tris,
        "sword_tris": sword_tris,
        "total_tris": final_body_tris + sword_tris,
        "rig_metrics": rig_metrics,
        "glb_audit": glb_audit,
        "blender_rig_passed": passed,
    }

    if args.report and args.report.lower() != "none":
        os.makedirs(os.path.dirname(os.path.abspath(args.report)), exist_ok=True)
        existing = {}
        if os.path.exists(args.report):
            try:
                with open(args.report, "r", encoding="utf-8") as fr:
                    existing = json.load(fr)
            except Exception:
                existing = {}
        existing["blender_rigging"] = summary
        with open(args.report, "w", encoding="utf-8") as fw:
            json.dump(existing, fw, ensure_ascii=False, indent=2)

    print(
        f"[AREN_AI_RIG] {'PASS' if passed else 'FAIL'} | tris={glb_audit['total_tris']} "
        f"(body={final_body_tris}+sword={sword_tris}) | bones={glb_audit['bones']} | "
        f"anims={len(glb_audit['animations'])} | max_bbox_ratio={rig_metrics['max_anim_bbox_ratio']} | "
        f"imgs={glb_audit['embedded_images']} | time={elapsed}s -> {args.out}"
    )
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
