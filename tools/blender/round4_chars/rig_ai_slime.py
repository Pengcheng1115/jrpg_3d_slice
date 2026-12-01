"""Round 4 Part 2: AI Slime De-lighting, 4-Bone Elastic Jelly Rigging & 5-Anim Baking.

Takes the refreshed upright 2048x2048 Hunyuan3D-2.1 slime GLB:
  third_party_packs/round4_ai_raw/hunyuan21_slime_2048_raw.glb
Applies uniform domain-masked Retinex de-lighting (preserving eyes, blush, and leaf sprout),
normalizes to TARGET_HEIGHT_M = 0.92m (-Y front, min_z = 0.0), binds a 4-bone elastic jelly
rig (Root -> SquashBase -> BodyTop -> LeafTip) with UV-seam synced weights, bakes
5 animations (idle, walk, attack, hit, death), and exports:
  godot_project/assets/monsters_v3/v3_slime_ai.glb

Usage:
  E:/Blender/blender-5.2.1-windows-x64/blender.exe --background --python \
    tools/blender/round4_chars/rig_ai_slime.py -- \
    [--input third_party_packs/round4_ai_raw/hunyuan21_slime_2048_raw.glb] \
    [--out godot_project/assets/monsters_v3/v3_slime_ai.glb] \
    [--render deliverables/round4_part2/r4_p2_slime_5anims.png] \
    [--report docs/metrics_r4_part2_slime.json]
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import sys
import time
from typing import Any, Dict, List, Tuple

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Quaternion, Vector

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(THIS_DIR, "..", "..", ".."))
ROUND3_AREN_DIR = os.path.join(PROJECT_ROOT, "tools", "blender", "round3_ai_aren")
for p in (THIS_DIR, ROUND3_AREN_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

import rig_ai_aren as r3  # noqa: E402
import delight_and_skin_fix as r4  # noqa: E402

RAW_SLIME_DEFAULT = os.path.join(PROJECT_ROOT, "third_party_packs", "round4_ai_raw", "hunyuan21_slime_2048_raw.glb")
OUT_GLB_DEFAULT = os.path.join(PROJECT_ROOT, "godot_project", "assets", "monsters_v3", "v3_slime_ai.glb")
REPORT_DEFAULT = os.path.join(PROJECT_ROOT, "docs", "metrics_r4_part2_slime.json")
RENDER_DEFAULT = os.path.join(PROJECT_ROOT, "deliverables", "round4_part2", "r4_p2_slime_5anims.png")

TARGET_HEIGHT_M = 0.92
SLIME_BONE_NAMES = ["Root", "SquashBase", "BodyTop", "LeafTip"]
SLIME_ANIM_NAMES = ["idle", "walk", "attack", "hit", "death"]


def _detect_slime_front_yaw_deg(body_obj: bpy.types.Object) -> Tuple[float, Dict[str, Any]]:
    """Infer yaw so slime faces -Y in Blender (+Z in Godot); checks eyes/dark face pixels on front."""
    # Check raw texture distribution across 4 cardinal directions in 256x256 UV raster
    main_img = bpy.data.images.get("Slime_AI_Albedo_Native")
    if main_img is None:
        return 0.0, {"chosen_yaw_deg": 0.0, "method": "fallback"}

    cov, pos, _ = r4.rasterize_uv_to_3d(body_obj, 256, 256)
    im_cp = main_img.copy()
    im_cp.scale(256, 256)
    px = np.array(im_cp.pixels[:], dtype=np.float32).reshape(256, 256, 4)[..., :3]
    bpy.data.images.remove(im_cp)
    _, s_sat, v_val = r4.rgb_to_hsv_np(px)

    # Eyes / mouth sit in lower-mid body (20%-68% Z) as high-contrast dark/white clusters
    zmin, zmax = float(pos[cov, 2].min()), float(pos[cov, 2].max())
    zh = max(1e-4, zmax - zmin)
    eye_band = cov & (pos[..., 2] >= zmin + 0.18 * zh) & (pos[..., 2] <= zmin + 0.72 * zh)
    eye_feat = eye_band & ((v_val < 0.25) | ((s_sat < 0.20) & (v_val > 0.72)))

    scores = {}
    for deg in (0.0, 90.0, 180.0, -90.0):
        rad = math.radians(deg)
        c, s = math.cos(rad), math.sin(rad)
        yr = pos[..., 0] * s + pos[..., 1] * c
        xr = pos[..., 0] * c - pos[..., 1] * s
        # Facing -Y means rotated eye pixels concentrate at yr < -0.10 and |xr| moderate
        front_eye = eye_feat & (yr < -0.05)
        scores[deg] = int(front_eye.sum())

    best_deg = max(scores, key=lambda k: scores[k])
    return best_deg, {"chosen_yaw_deg": best_deg, "eye_feature_scores": scores}


def _delight_slime_texture(
    srgb_orig: np.ndarray,
    cov_map: np.ndarray,
    pos_map: np.ndarray,
    height_m: float,
) -> Tuple[np.ndarray, Dict[str, Any]]:
    """Uniform domain-masked Retinex de-lighting on slime jelly & leaves while protecting glossy eyes."""
    h_deg, s_sat, v_val = r4.rgb_to_hsv_np(srgb_orig)
    X, Y, Z = pos_map[..., 0], pos_map[..., 1], pos_map[..., 2]
    zn = Z / max(1e-4, height_m)

    # Protect dark/blue/white glossy eye pixels and mouth line on front face
    front_face = cov_map & (Y < -0.05) & (np.abs(X) <= 0.36) & (zn >= 0.18) & (zn <= 0.74)
    eye_dark = front_face & (v_val < 0.32)
    eye_white = front_face & (s_sat < 0.24) & (v_val > 0.68)
    protect_feat = eye_dark | eye_white

    # Separate mint-green/teal jelly body from top sprout/leaf
    jelly_mask = cov_map & (~protect_feat) & (zn < 0.76)
    leaf_mask = cov_map & (~protect_feat) & (zn >= 0.76)

    out_srgb = srgb_orig.copy()
    if np.any(jelly_mask):
        jf = jelly_mask.astype(np.float32)
        i_blur = r4.gaussian_blur_2d_separable(srgb_orig * jf[..., None], sigma=36.0)
        m_blur = r4.gaussian_blur_2d_separable(jf, sigma=36.0)
        l_local = i_blur / np.maximum(m_blur[..., None], 1e-4)
        l_mean = np.mean(srgb_orig[jelly_mask], axis=0)
        ratio = srgb_orig / np.maximum(l_local, 0.08)
        ratio_clamped = np.clip(ratio, 0.86, 1.10)
        detail = 1.0 + 0.55 * (ratio_clamped - 1.0)
        # Gently lift dark ground-contact underside while preserving original vibrant turquoise-mint hue ratio
        target_base = np.clip(l_mean * 1.08, 0.0, 1.0)
        delighted_jelly = np.clip(target_base[None, None, :] * detail, 0.0, 1.0)
        # Blend 65% delighted + 35% hue-preserved original to keep natural translucent rim shading
        blended = np.clip(srgb_orig * 0.35 + delighted_jelly * 0.65, 0.0, 1.0)
        out_srgb[jelly_mask] = blended[jelly_mask]

    if np.any(leaf_mask):
        v_safe = np.maximum(v_val, 1e-4)
        v_lift = np.where(v_val < 0.16, 0.18 + v_val * 0.72, np.where(v_val < 0.45, v_val + (0.45 - v_val) * 0.25, v_val))
        sc = np.clip(v_lift / v_safe, 1.0, 2.4)
        out_srgb[leaf_mask] = np.clip(srgb_orig[leaf_mask] * sc[leaf_mask, None], 0.0, 1.0)

    out_srgb[protect_feat] = srgb_orig[protect_feat]
    out_srgb = r4.dilate_uv_islands(out_srgb, cov_map, passes=16)

    before_j = (srgb_orig[jelly_mask] * 255.0) if np.any(jelly_mask) else np.zeros((1, 3))
    after_j = (out_srgb[jelly_mask] * 255.0) if np.any(jelly_mask) else np.zeros((1, 3))
    stats = {
        "jelly_px": int(jelly_mask.sum()),
        "leaf_px": int(leaf_mask.sum()),
        "protected_eye_px": int(protect_feat.sum()),
        "jelly_before_srgb_mean": [round(float(x), 1) for x in before_j.mean(axis=0)],
        "jelly_after_srgb_mean": [round(float(x), 1) for x in after_j.mean(axis=0)],
    }
    return out_srgb, stats


def _set_channelbag_bezier(act: bpy.types.Action, slot) -> None:
    if slot and act.layers:
        cb = act.layers[0].strips[0].channelbag(slot)
        if cb:
            for fc in cb.fcurves:
                for kp in fc.keyframe_points:
                    kp.interpolation = "BEZIER"
                    kp.handle_left_type = "AUTO_CLAMPED"
                    kp.handle_right_type = "AUTO_CLAMPED"


def rig_and_animate_slime(mesh_obj: bpy.types.Object) -> Tuple[bpy.types.Object, Dict[str, Any]]:
    """Attach 4-bone elastic jelly rig (Root -> SquashBase -> BodyTop -> LeafTip) & bake 5 clips."""
    bpy.context.scene.render.fps = 60
    zs = [v.co.z for v in mesh_obj.data.vertices]
    h = max(0.2, max(zs) - min(zs))

    arm_data = bpy.data.armatures.new("SlimeRig")
    arm_obj = bpy.data.objects.new("SlimeRig", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    specs = [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.20 * h), False),
        ("SquashBase", "Root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.40 * h), True),
        ("BodyTop", "SquashBase", (0.0, 0.0, 0.40 * h), (0.0, 0.0, 0.74 * h), True),
        ("LeafTip", "BodyTop", (0.0, 0.0, 0.74 * h), (0.0, 0.0, h), True),
    ]
    ebs = {}
    for bname, pname, head, tail, use_def in specs:
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        eb.use_deform = use_def
        eb.align_roll(Vector((0.0, 1.0, 0.0)))
        ebs[bname] = eb
    for bname, pname, _, _, _ in specs:
        if pname:
            ebs[bname].parent = ebs[pname]
    bpy.ops.object.mode_set(mode="OBJECT")

    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"

    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    # Smooth height-based elastic jelly weights + UV-seam sync
    vgs = {bn: mesh_obj.vertex_groups.new(name=bn) for bn, _, _, _, _ in specs}
    pos_groups: Dict[Tuple[float, float, float], List[int]] = {}
    vert_weights: List[Dict[str, float]] = []
    for v in mesh_obj.data.vertices:
        pk = (round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4))
        pos_groups.setdefault(pk, []).append(v.index)
        zn = max(0.0, min(1.0, v.co.z / h))
        if zn >= 0.70:
            t = min(1.0, (zn - 0.70) / 0.16)
            w = {"BodyTop": 1.0 - t, "LeafTip": t}
        elif zn >= 0.24:
            t = min(1.0, (zn - 0.24) / 0.46)
            w = {"SquashBase": 1.0 - 0.65 * t, "BodyTop": 0.65 * t}
        else:
            w = {"SquashBase": 1.0}
        vert_weights.append(w)

    for _, grp in pos_groups.items():
        if len(grp) > 1:
            merged: Dict[str, float] = {}
            for vi in grp:
                for k, val in vert_weights[vi].items():
                    merged[k] = merged.get(k, 0.0) + val
            tot = sum(merged.values())
            merged = {k: val / tot for k, val in merged.items()}
            for vi in grp:
                vert_weights[vi] = dict(merged)

    for idx, w in enumerate(vert_weights):
        for bn, val in w.items():
            if val > 1e-5:
                vgs[bn].add([idx], val, "REPLACE")

    zero_w = sum(1 for v in mesh_obj.data.vertices if sum(g.weight for g in v.groups) < 0.99)

    def _reset():
        for pb in arm_obj.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
            pb.scale = (1.0, 1.0, 1.0)

    def _rot_q(bn: str, rx_deg: float, ry_deg: float, rz_deg: float) -> Quaternion:
        rest_mat = arm_obj.data.bones[bn].matrix_local.to_3x3()
        dw = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "XYZ").to_matrix()
        return (rest_mat.inverted() @ dw @ rest_mat).to_quaternion()

    def _loc_v(bn: str, offset_xyz: Tuple[float, float, float]) -> Vector:
        rest_mat = arm_obj.data.bones[bn].matrix_local.to_3x3()
        return rest_mat.inverted() @ Vector(offset_xyz)

    arm_obj.animation_data_create()

    def _add_clip(name: str, keys: List[Tuple[int, Dict[str, dict]]]) -> None:
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        arm_obj.animation_data.action = act
        for fr, pose in keys:
            _reset()
            for bn, tr in pose.items():
                pb = arm_obj.pose.bones[bn]
                if "loc" in tr:
                    pb.location = _loc_v(bn, tr["loc"])
                if "rot" in tr:
                    pb.rotation_quaternion = _rot_q(bn, *tr["rot"])
                if "scale" in tr:
                    sx, sy, sz = tr["scale"]
                    pb.scale = (sx, sz, sy)  # world Z maps to bone Y
                pb.keyframe_insert("location", frame=fr)
                pb.keyframe_insert("rotation_quaternion", frame=fr)
                pb.keyframe_insert("scale", frame=fr)
        _set_channelbag_bezier(act, getattr(arm_obj.animation_data, "action_slot", None))
        trk = arm_obj.animation_data.nla_tracks.new()
        trk.name = name
        st = trk.strips.new(name, int(keys[0][0]), act)
        st.frame_start = keys[0][0]
        st.frame_end = keys[-1][0]
        if hasattr(st, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
            st.action_slot = act.slots[0]
        arm_obj.animation_data.action = None
        _reset()

    # Note: -Y is forward in Blender! Forward lean = -rot_x, backward = +rot_x
    _add_clip("idle", [
        (1, {"SquashBase": {"scale": (1.03, 1.03, 0.94)}, "LeafTip": {"rot": (4, 8, 0)}}),
        (25, {"SquashBase": {"scale": (0.97, 0.97, 1.07)}, "LeafTip": {"rot": (-8, -4, 6)}}),
        (49, {"SquashBase": {"scale": (1.04, 1.04, 0.93)}, "LeafTip": {"rot": (6, -10, 0)}}),
        (73, {"SquashBase": {"scale": (0.97, 0.97, 1.06)}, "LeafTip": {"rot": (-6, 6, -6)}}),
        (97, {"SquashBase": {"scale": (1.03, 1.03, 0.94)}, "LeafTip": {"rot": (4, 8, 0)}}),
    ])
    _add_clip("walk", [
        (1, {"SquashBase": {"loc": (0, 0, 0.0), "scale": (1.10, 1.10, 0.84)}, "LeafTip": {"rot": (-12, 0, 0)}}),
        (12, {"SquashBase": {"loc": (0, 0, 0.14 * h), "scale": (0.92, 0.92, 1.16), "rot": (10, 0, 0)}, "LeafTip": {"rot": (16, 0, 0)}}),
        (23, {"SquashBase": {"loc": (0, 0, 0.22 * h), "scale": (0.95, 0.95, 1.10), "rot": (0, 0, 0)}, "LeafTip": {"rot": (-8, 6, 0)}}),
        (35, {"SquashBase": {"loc": (0, 0, 0.04 * h), "scale": (1.06, 1.06, 0.90), "rot": (-8, 0, 0)}, "LeafTip": {"rot": (-14, -6, 0)}}),
        (46, {"SquashBase": {"loc": (0, 0, 0.0), "scale": (1.10, 1.10, 0.84)}, "LeafTip": {"rot": (-12, 0, 0)}}),
    ])
    _add_clip("attack", [
        (1, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
        (14, {"SquashBase": {"loc": (0, 0.08 * h, 0.0), "scale": (1.16, 1.16, 0.74), "rot": (12, 0, 0)}, "LeafTip": {"rot": (20, 0, 0)}}),
        (24, {"SquashBase": {"loc": (0, -0.36 * h, 0.18 * h), "scale": (0.88, 0.96, 1.22), "rot": (-26, 0, 0)}, "BodyTop": {"rot": (-12, 0, 0)}, "LeafTip": {"rot": (-24, 0, 0)}}),
        (34, {"SquashBase": {"loc": (0, -0.15 * h, 0.0), "scale": (1.12, 1.12, 0.80), "rot": (-6, 0, 0)}, "LeafTip": {"rot": (18, 0, 0)}}),
        (46, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
    ])
    _add_clip("hit", [
        (1, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
        (7, {"SquashBase": {"loc": (0, 0.15 * h, 0.0), "scale": (1.22, 1.18, 0.68), "rot": (16, 0, 0)}, "BodyTop": {"rot": (12, 0, 0)}, "LeafTip": {"rot": (24, 10, 0)}}),
        (16, {"SquashBase": {"loc": (0, 0.04 * h, 0.03 * h), "scale": (0.94, 0.94, 1.08), "rot": (-6, 0, 0)}, "LeafTip": {"rot": (-14, -8, 0)}}),
        (26, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
    ])
    _add_clip("death", [
        (1, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
        (16, {"SquashBase": {"scale": (1.22, 1.22, 0.62), "rot": (10, 0, 0)}, "LeafTip": {"rot": (22, 16, 0)}}),
        (36, {"SquashBase": {"scale": (1.44, 1.44, 0.26), "rot": (14, 0, 0)}, "BodyTop": {"rot": (12, 12, 0)}, "LeafTip": {"rot": (36, 26, 0)}}),
        (52, {"SquashBase": {"scale": (1.48, 1.48, 0.22), "rot": (16, 0, 0)}, "BodyTop": {"rot": (16, 14, 0)}, "LeafTip": {"rot": (42, 30, 0)}}),
    ])

    if "idle" in bpy.data.actions:
        arm_obj.animation_data.action = bpy.data.actions["idle"]
        if hasattr(arm_obj.animation_data, "action_slot") and len(bpy.data.actions["idle"].slots) > 0:
            arm_obj.animation_data.action_slot = bpy.data.actions["idle"].slots[0]

    # Measure animated anti-explosion bbox ratio across all 5 animations
    rest_pts = [v.co.copy() for v in mesh_obj.data.vertices]
    rest_h = max(max(p.z for p in rest_pts) - min(p.z for p in rest_pts), 0.1)
    max_ratio = 1.0
    depsgraph = bpy.context.evaluated_depsgraph_get()
    prev_use_nla = arm_obj.animation_data.use_nla
    arm_obj.animation_data.use_nla = False
    for aname in SLIME_ANIM_NAMES:
        act = bpy.data.actions.get(aname)
        if not act:
            continue
        arm_obj.animation_data.action = act
        if hasattr(arm_obj.animation_data, "action_slot") and len(act.slots) > 0:
            arm_obj.animation_data.action_slot = act.slots[0]
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        for k in range(5):
            fr = f0 + int(round((f1 - f0) * k / 4.0))
            bpy.context.scene.frame_set(fr)
            depsgraph.update()
            ev = mesh_obj.evaluated_get(depsgraph)
            ev_bm = ev.to_mesh()
            pts = [ev.matrix_world @ v.co for v in ev_bm.vertices]
            span = max(
                max(p.z for p in pts) - min(p.z for p in pts),
                max(p.x for p in pts) - min(p.x for p in pts),
                max(p.y for p in pts) - min(p.y for p in pts),
            )
            max_ratio = max(max_ratio, span / rest_h)
            ev.to_mesh_clear()

    _reset()
    arm_obj.animation_data.action = None
    arm_obj.animation_data.use_nla = prev_use_nla
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()
    return arm_obj, {
        "bones": len(arm_obj.data.bones),
        "zero_weight_verts": zero_w,
        "max_anim_bbox_ratio": round(max_ratio, 4),
        "anims": list(SLIME_ANIM_NAMES),
    }


def _render_slime_5anims(arm_obj: bpy.types.Object, mesh_obj: bpy.types.Object, out_png: str) -> None:
    import subprocess
    tmp_dir = os.path.join(PROJECT_ROOT, "scratch", "r4_p2_slime_tiles")
    os.makedirs(tmp_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 480
    scene.render.resolution_y = 480
    scene.view_settings.view_transform = "Standard"

    world = bpy.data.worlds.new("SlimeWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.90, 0.90, 0.87, 1.0)
        bg.inputs[1].default_value = 0.9

    sun = bpy.data.lights.new("KeySun", type="SUN")
    sun.energy = 2.6
    so = bpy.data.objects.new("KeySun", sun)
    scene.collection.objects.link(so)
    so.rotation_euler = Euler((math.radians(52), 0, math.radians(-35)), "XYZ")

    tgt = bpy.data.objects.new("Tgt", None)
    tgt.location = (0.0, 0.0, 0.45)
    scene.collection.objects.link(tgt)
    cd = bpy.data.cameras.new("Cam")
    cd.lens = 50.0
    co = bpy.data.objects.new("Cam", cd)
    scene.collection.objects.link(co)
    cns = co.constraints.new("TRACK_TO")
    cns.target = tgt
    cns.track_axis = "TRACK_NEGATIVE_Z"
    cns.up_axis = "UP_Y"
    co.location = (1.6, -2.0, 0.95)
    scene.camera = co

    key_frames = [
        ("idle (f25)", "idle", 25),
        ("walk (f23)", "walk", 23),
        ("attack (f24)", "attack", 24),
        ("hit (f7)", "hit", 7),
        ("death (f52)", "death", 52),
    ]
    tiles = []
    for label, aname, fr in key_frames:
        arm_obj.animation_data.use_nla = False
        act = bpy.data.actions.get(aname)
        arm_obj.animation_data.action = act
        if hasattr(arm_obj.animation_data, "action_slot") and len(act.slots) > 0:
            arm_obj.animation_data.action_slot = act.slots[0]
        scene.frame_set(fr)
        bpy.context.view_layer.update()
        tp = os.path.join(tmp_dir, f"{aname}.png")
        scene.render.filepath = tp
        bpy.ops.render.render(write_still=True)
        tiles.append((label, tp))

    os.makedirs(os.path.dirname(os.path.abspath(out_png)), exist_ok=True)
    meta_json = os.path.join(tmp_dir, "slime_tiles.json")
    with open(meta_json, "w", encoding="utf-8") as fw:
        json.dump({"tiles": tiles, "out_png": os.path.abspath(out_png)}, fw)
    stitch_code = """
import json
from PIL import Image, ImageDraw
with open(r'%s', 'r', encoding='utf-8') as f:
    m = json.load(f)
tiles = m['tiles']
canvas = Image.new('RGB', (480 * len(tiles), 520), (242, 240, 235))
draw = ImageDraw.Draw(canvas)
for i, (label, tp) in enumerate(tiles):
    canvas.paste(Image.open(tp).convert('RGB'), (i * 480, 40))
    draw.text((i * 480 + 16, 12), label, fill=(20, 20, 20))
canvas.save(m['out_png'])
""" % meta_json.replace("\\", "\\\\")
    subprocess.run(["python", "-c", stitch_code], check=True)


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Round 4 Part 2 AI Slime de-lighting & 4-bone elastic jelly rigging.")
    parser.add_argument("--input", default=RAW_SLIME_DEFAULT)
    parser.add_argument("--out", default=OUT_GLB_DEFAULT)
    parser.add_argument("--render", default=RENDER_DEFAULT)
    parser.add_argument("--report", default=REPORT_DEFAULT)
    parser.add_argument("--allow-elongated", action="store_true", help="Allow running even if raw mesh depth/height > 1.8x")
    args = parser.parse_args(argv)

    t0 = time.time()
    in_abs = os.path.abspath(args.input)
    out_abs = os.path.abspath(args.out)
    if not os.path.exists(in_abs):
        print(f"[SLIME_RIG] ERROR: Input raw GLB missing: {in_abs}")
        return 2

    body_obj, tex_info = r3._prepare_raw_body_mesh(
        in_abs, obj_name="Slime_AI", mesh_name="Slime_AI_Mesh", img_name="Slime_AI_Albedo_Native"
    )
    main_img = bpy.data.images.get("Slime_AI_Albedo_Native")
    w, h = int(main_img.size[0]), int(main_img.size[1])
    if w != 2048 or h != 2048:
        raise RuntimeError(f"Expected 2048x2048 slime texture, got {w}x{h}")

    yaw_deg, orient_diag = _detect_slime_front_yaw_deg(body_obj)
    r3._orient_ground_and_scale(body_obj, yaw_deg=yaw_deg, target_height=TARGET_HEIGHT_M)

    verts = [v.co for v in body_obj.data.vertices]
    spans = [
        max(v.x for v in verts) - min(v.x for v in verts),
        max(v.y for v in verts) - min(v.y for v in verts),
        max(v.z for v in verts) - min(v.z for v in verts),
    ]
    depth_to_height = round(spans[1] / max(spans[2], 1e-4), 3)
    if depth_to_height > 1.8 and not args.allow_elongated:
        print(
            f"[SLIME_RIG] ABORT: Raw slime still horizontally elongated (depth/height={depth_to_height}x, spans={spans}). "
            f"Waiting for refreshed upright Colab slime GLB (pass --allow-elongated to override)."
        )
        return 3

    cov_map, pos_map, _ = r4.rasterize_uv_to_3d(body_obj, w, h)
    px = np.array(main_img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    srgb_orig = np.clip(px[..., :3], 0.0, 1.0)
    out_srgb, delight_stats = _delight_slime_texture(srgb_orig, cov_map, pos_map, TARGET_HEIGHT_M)
    px_out = np.ones((h, w, 4), dtype=np.float32)
    px_out[..., :3] = np.clip(out_srgb, 0.0, 1.0)
    main_img.colorspace_settings.name = "sRGB"
    main_img.pixels.foreach_set(px_out.ravel())
    main_img.pack()
    r3._configure_clean_material(body_obj, main_img, mat_name="Slime_AI_Mat")

    arm_obj, rig_stats = rig_and_animate_slime(body_obj)
    body_obj.data.validate(verbose=False)

    os.makedirs(os.path.dirname(out_abs), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.export_scene.gltf(
        filepath=out_abs,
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

    if args.render:
        _render_slime_5anims(arm_obj, body_obj, os.path.abspath(args.render))

    with open(out_abs, "rb") as f:
        glb_bytes = f.read()
    chunk_len = struct.unpack("<I", glb_bytes[12:16])[0]
    gltf = json.loads(glb_bytes[20 : 20 + chunk_len].decode("utf-8"))
    tris = sum(
        gltf["accessors"][prim["indices"]]["count"] // 3
        for m in gltf.get("meshes", [])
        for prim in m.get("primitives", [])
    )
    anims = [a.get("name", "") for a in gltf.get("animations", [])]
    ext_uris = [im.get("uri") for im in gltf.get("images", []) if "uri" in im and not im["uri"].startswith("data:")]

    elapsed = round(time.time() - t0, 2)
    report = {
        "module": "rig-delight-r4",
        "asset": "v3_slime_ai",
        "passed": (
            rig_stats["zero_weight_verts"] == 0
            and set(SLIME_ANIM_NAMES).issubset(anims)
            and tex_info["is_2048x2048"]
            and len(ext_uris) == 0
        ),
        "elapsed_sec": elapsed,
        "tris": tris,
        "bones": rig_stats["bones"],
        "animations": anims,
        "height_m": TARGET_HEIGHT_M,
        "shadow_lift_cli_arg": 0.0,
        "is_2048x2048": tex_info["is_2048x2048"],
        "external_uris": ext_uris,
        "depth_to_height_ratio": depth_to_height,
        "delight_stats": delight_stats,
        "rig_stats": rig_stats,
        "output_glb": os.path.relpath(out_abs, PROJECT_ROOT).replace("\\", "/"),
    }
    if args.report:
        os.makedirs(os.path.dirname(os.path.abspath(args.report)), exist_ok=True)
        with open(args.report, "w", encoding="utf-8") as fw:
            json.dump(report, fw, ensure_ascii=False, indent=2)
    print(f"[SLIME_RIG] PASS={report['passed']} | tris={tris} | bones={rig_stats['bones']} | anims={anims} | t={elapsed}s")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
