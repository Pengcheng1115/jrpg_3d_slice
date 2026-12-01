"""Automated rigging & animation baking for AI-generated slime (4-bone) and humanoid (KayKit 41-bone Rig_Medium)."""

from __future__ import annotations

import math
from typing import Dict, List, Optional, Tuple

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

FK_DEFORM_BONES = [
    "hips", "spine", "chest", "head",
    "upperarm.l", "lowerarm.l", "wrist.l", "hand.l",
    "upperarm.r", "lowerarm.r", "wrist.r", "hand.r",
    "upperleg.l", "lowerleg.l", "foot.l", "toes.l",
    "upperleg.r", "lowerleg.r", "foot.r", "toes.r",
]

HUMANOID_ANIM_MAP = [
    ("Idle", ["Idle", "idle"]),
    ("Walking_A", ["Walking_A", "walk"]),
    ("1H_Melee_Attack_Chop", ["1H_Melee_Attack_Chop", "attack"]),
    ("Hit_A", ["Hit_A", "hit"]),
    ("Death_A", ["Death_A", "death"]),
]


def _set_channelbag_bezier(act: bpy.types.Action, slot) -> None:
    if slot and act.layers:
        cb = act.layers[0].strips[0].channelbag(slot)
        if cb:
            for fc in cb.fcurves:
                for kp in fc.keyframe_points:
                    kp.interpolation = "BEZIER"
                    kp.handle_left_type = "AUTO_CLAMPED"
                    kp.handle_right_type = "AUTO_CLAMPED"


def rig_and_animate_slime(mesh_obj: bpy.types.Object) -> bpy.types.Object:
    """Attach a 4-bone elastic jelly rig (Root->SquashBase->BodyTop->LeafTip) & bake 5 animations."""
    bpy.context.scene.render.fps = 60
    zs = [v.co.z for v in mesh_obj.data.vertices]
    h = max(0.2, max(zs) - min(zs))

    arm_data = bpy.data.armatures.new("AISlimeRig")
    arm_obj = bpy.data.objects.new("AISlimeRig", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    specs = [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.20 * h), False),
        ("SquashBase", "Root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.40 * h), True),
        ("BodyTop", "SquashBase", (0.0, 0.0, 0.40 * h), (0.0, 0.0, 0.72 * h), True),
        ("LeafTip", "BodyTop", (0.0, 0.0, 0.72 * h), (0.0, 0.0, h), True),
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

    vgs = {bn: mesh_obj.vertex_groups.new(name=bn) for bn, _, _, _, _ in specs}
    for v in mesh_obj.data.vertices:
        zn = max(0.0, min(1.0, v.co.z / h))
        if zn >= 0.70:
            t = min(1.0, (zn - 0.70) / 0.16)
            vgs["BodyTop"].add([v.index], 1.0 - t, "REPLACE")
            vgs["LeafTip"].add([v.index], t, "REPLACE")
        elif zn >= 0.26:
            t = min(1.0, (zn - 0.26) / 0.44)
            vgs["SquashBase"].add([v.index], 1.0 - 0.65 * t, "REPLACE")
            vgs["BodyTop"].add([v.index], 0.65 * t, "REPLACE")
        else:
            vgs["SquashBase"].add([v.index], 1.0, "REPLACE")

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

    def _add_clip(name: str, keys: List[Tuple[int, Dict[str, dict]]]) -> None:
        act = bpy.data.actions.new(f"AISlime_{name}")
        act.use_fake_user = True
        arm_obj.animation_data_create()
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
                    pb.scale = (sx, sz, sy)
                pb.keyframe_insert("location", frame=fr)
                pb.keyframe_insert("rotation_quaternion", frame=fr)
                pb.keyframe_insert("scale", frame=fr)
        _set_channelbag_bezier(act, arm_obj.animation_data.action_slot)
        trk = arm_obj.animation_data.nla_tracks.new()
        trk.name = name
        st = trk.strips.new(name, int(keys[0][0]), act)
        st.frame_start = keys[0][0]
        st.frame_end = keys[-1][0]
        arm_obj.animation_data.action = None
        _reset()

    _add_clip("idle", [
        (1, {"SquashBase": {"scale": (1.03, 1.03, 0.94)}, "LeafTip": {"rot": (4, 8, 0)}}),
        (25, {"SquashBase": {"scale": (0.97, 0.97, 1.07)}, "LeafTip": {"rot": (-8, -4, 6)}}),
        (49, {"SquashBase": {"scale": (1.04, 1.04, 0.93)}, "LeafTip": {"rot": (6, -10, 0)}}),
        (73, {"SquashBase": {"scale": (0.97, 0.97, 1.06)}, "LeafTip": {"rot": (-6, 6, -6)}}),
        (97, {"SquashBase": {"scale": (1.03, 1.03, 0.94)}, "LeafTip": {"rot": (4, 8, 0)}}),
    ])
    _add_clip("walk", [
        (1, {"SquashBase": {"loc": (0, 0, 0.0), "scale": (1.10, 1.10, 0.85)}, "LeafTip": {"rot": (12, 0, 0)}}),
        (12, {"SquashBase": {"loc": (0, 0, 0.14 * h), "scale": (0.92, 0.92, 1.16), "rot": (-10, 0, 0)}, "LeafTip": {"rot": (-16, 0, 0)}}),
        (23, {"SquashBase": {"loc": (0, 0, 0.20 * h), "scale": (0.95, 0.95, 1.10), "rot": (0, 0, 0)}, "LeafTip": {"rot": (8, 6, 0)}}),
        (35, {"SquashBase": {"loc": (0, 0, 0.04 * h), "scale": (1.06, 1.06, 0.90), "rot": (8, 0, 0)}, "LeafTip": {"rot": (14, -6, 0)}}),
        (46, {"SquashBase": {"loc": (0, 0, 0.0), "scale": (1.10, 1.10, 0.85)}, "LeafTip": {"rot": (12, 0, 0)}}),
    ])
    _add_clip("attack", [
        (1, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
        (14, {"SquashBase": {"loc": (0, 0.06 * h, 0.0), "scale": (1.16, 1.16, 0.74), "rot": (-12, 0, 0)}, "LeafTip": {"rot": (-20, 0, 0)}}),
        (24, {"SquashBase": {"loc": (0, -0.34 * h, 0.18 * h), "scale": (0.88, 0.96, 1.22), "rot": (26, 0, 0)}, "BodyTop": {"rot": (12, 0, 0)}, "LeafTip": {"rot": (24, 0, 0)}}),
        (34, {"SquashBase": {"loc": (0, -0.15 * h, 0.0), "scale": (1.12, 1.12, 0.80), "rot": (6, 0, 0)}, "LeafTip": {"rot": (-18, 0, 0)}}),
        (46, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
    ])
    _add_clip("hit", [
        (1, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
        (7, {"SquashBase": {"loc": (0, 0.14 * h, 0.0), "scale": (1.22, 1.18, 0.68), "rot": (-16, 0, 0)}, "BodyTop": {"rot": (-12, 0, 0)}, "LeafTip": {"rot": (-24, 10, 0)}}),
        (16, {"SquashBase": {"loc": (0, 0.04 * h, 0.03 * h), "scale": (0.94, 0.94, 1.08), "rot": (6, 0, 0)}, "LeafTip": {"rot": (14, -8, 0)}}),
        (26, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
    ])
    _add_clip("death", [
        (1, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
        (16, {"SquashBase": {"scale": (1.22, 1.22, 0.62), "rot": (-10, 0, 0)}, "LeafTip": {"rot": (-22, 16, 0)}}),
        (36, {"SquashBase": {"scale": (1.44, 1.44, 0.26), "rot": (-14, 0, 0)}, "BodyTop": {"rot": (-12, 12, 0)}, "LeafTip": {"rot": (-36, 26, 0)}}),
        (52, {"SquashBase": {"scale": (1.48, 1.48, 0.22), "rot": (-16, 0, 0)}, "BodyTop": {"rot": (-16, 14, 0)}, "LeafTip": {"rot": (-42, 30, 0)}}),
    ])
    return arm_obj


def _point_segment_dist(p: Vector, a: Vector, b: Vector) -> float:
    ab = b - a
    len2 = ab.length_squared
    if len2 < 1e-8:
        return (p - a).length
    t = max(0.0, min(1.0, (p - a).dot(ab) / len2))
    proj = a + ab * t
    return (p - proj).length


def _analyze_humanoid_landmarks(mesh_obj: bpy.types.Object) -> Dict[str, object]:
    """Infer anatomical joint landmarks from an A-pose chibi humanoid mesh (facing -Y, Z-up)."""
    verts = [v.co.copy() for v in mesh_obj.data.vertices]
    zs = [v.z for v in verts]
    xs = [v.x for v in verts]
    min_z, max_z = min(zs), max(zs)
    h = max(0.5, max_z - min_z)
    max_abs_x = max(abs(min(xs)), abs(max(xs)))

    # 1. Find leg separation X at ankle/shin band
    leg_pts_l = [v for v in verts if 0.02 * h <= v.z <= 0.16 * h and v.x > 0.03 * h]
    leg_pts_r = [v for v in verts if 0.02 * h <= v.z <= 0.16 * h and v.x < -0.03 * h]
    leg_x = 0.15 * h
    if leg_pts_l and leg_pts_r:
        lx = sorted(v.x for v in leg_pts_l)[len(leg_pts_l) // 2]
        rx = sorted(abs(v.x) for v in leg_pts_r)[len(leg_pts_r) // 2]
        leg_x = 0.5 * (lx + rx)
    leg_x = max(0.07 * h, min(0.24 * h, leg_x))

    # 2. Estimate crotch height (where medial gap between left/right legs closes)
    crotch_z = 0.25 * h
    for step in range(12, 36):
        z_lo = (step / 100.0) * h
        z_hi = ((step + 3) / 100.0) * h
        band = [v for v in verts if z_lo <= v.z <= z_hi and abs(v.x) < 0.035 * h]
        if len(band) >= 6:
            crotch_z = z_lo
            break
    crotch_z = max(0.18 * h, min(0.32 * h, crotch_z))

    # 3. Estimate neck Z (narrowest core width between torso top and head bottom)
    neck_z = 0.56 * h
    min_span = 1e9
    for step in range(48, 68):
        z_lo = (step / 100.0) * h
        z_hi = ((step + 3) / 100.0) * h
        core = [v for v in verts if z_lo <= v.z <= z_hi and abs(v.x) < 0.45 * max_abs_x]
        if len(core) >= 8:
            span = max(v.x for v in core) - min(v.x for v in core)
            if span < min_span:
                min_span = span
                neck_z = 0.5 * (z_lo + z_hi)
    neck_z = max(0.48 * h, min(0.64 * h, neck_z))

    # 4. Torso core radius near shoulder level
    shoulder_z = 0.87 * neck_z
    torso_band = [v for v in verts if (shoulder_z - 0.05 * h) <= v.z <= (shoulder_z + 0.05 * h) and abs(v.x) < 0.48 * max_abs_x]
    torso_half_x = 0.14 * h
    if torso_band:
        # Look for waist/chest core width around lower torso where arms detach
        waist_band = [v for v in verts if (crotch_z + 0.03 * h) <= v.z <= (crotch_z + 0.14 * h)]
        if waist_band:
            abs_wx = sorted(abs(v.x) for v in waist_band)
            torso_half_x = max(0.11 * h, min(0.24 * h, abs_wx[int(len(abs_wx) * 0.72)]))

    # 5. Outer hand extremities (A-pose arms)
    arm_l_pts = [v for v in verts if v.x > max(torso_half_x * 1.15, 0.58 * max_abs_x) and 0.18 * h <= v.z <= neck_z]
    arm_r_pts = [v for v in verts if v.x < -max(torso_half_x * 1.15, 0.58 * max_abs_x) and 0.18 * h <= v.z <= neck_z]
    if arm_l_pts:
        hand_lx = sum(v.x for v in arm_l_pts) / len(arm_l_pts)
        hand_ly = sum(v.y for v in arm_l_pts) / len(arm_l_pts)
        hand_lz = sum(v.z for v in arm_l_pts) / len(arm_l_pts)
    else:
        hand_lx, hand_ly, hand_lz = 0.36 * h, 0.0, 0.32 * h
    if arm_r_pts:
        hand_rx = sum(v.x for v in arm_r_pts) / len(arm_r_pts)
        hand_ry = sum(v.y for v in arm_r_pts) / len(arm_r_pts)
        hand_rz = sum(v.z for v in arm_r_pts) / len(arm_r_pts)
    else:
        hand_rx, hand_ry, hand_rz = -0.36 * h, 0.0, 0.32 * h

    hand_x = 0.5 * (abs(hand_lx) + abs(hand_rx))
    hand_y = 0.5 * (hand_ly + hand_ry)
    hand_z = 0.5 * (hand_lz + hand_rz)

    # Foot Y center
    foot_pts = [v for v in verts if v.z <= 0.10 * h]
    foot_y = (sum(v.y for v in foot_pts) / len(foot_pts)) if foot_pts else 0.0
    toe_y = min((v.y for v in foot_pts), default=-0.12 * h)

    return {
        "height": h,
        "leg_x": leg_x,
        "crotch_z": crotch_z,
        "neck_z": neck_z,
        "shoulder_z": shoulder_z,
        "shoulder_x": torso_half_x * 0.92,
        "hand_pos_l": Vector((hand_x, hand_y, hand_z)),
        "hand_pos_r": Vector((-hand_x, hand_y, hand_z)),
        "foot_y": foot_y,
        "toe_y": toe_y,
        "torso_half_x": torso_half_x,
    }


def _repair_humanoid_weights(mesh_obj: bpy.types.Object, arm_obj: bpy.types.Object, lm: Dict[str, object]) -> None:
    """Enforce anatomical zone guards & fill any zero-weight vertices so animations never explode."""
    bone_segs: Dict[str, Tuple[Vector, Vector]] = {}
    for bn in FK_DEFORM_BONES:
        b = arm_obj.data.bones.get(bn)
        if b is not None:
            bone_segs[bn] = (b.head_local.copy(), b.tail_local.copy())

    for bn in FK_DEFORM_BONES:
        if bn not in mesh_obj.vertex_groups:
            mesh_obj.vertex_groups.new(name=bn)

    neck_z = float(lm["neck_z"])
    crotch_z = float(lm["crotch_z"])
    shoulder_x = float(lm["shoulder_x"])
    h = float(lm["height"])

    vg_by_idx = {vg.index: vg.name for vg in mesh_obj.vertex_groups}

    for v in mesh_obj.data.vertices:
        p = v.co
        # Determine strictly allowed FK bones by anatomical zone
        if p.z >= neck_z + 0.04 * h:
            allowed = ["head"]
        elif p.z >= neck_z - 0.03 * h and abs(p.x) <= shoulder_x * 1.15:
            allowed = ["head", "chest"]
        elif p.x > shoulder_x * 0.95 and p.z >= crotch_z * 0.85:
            allowed = ["upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "chest"]
        elif p.x < -shoulder_x * 0.95 and p.z >= crotch_z * 0.85:
            allowed = ["upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "chest"]
        elif p.z <= crotch_z + 0.03 * h:
            side = "l" if p.x >= 0.0 else "r"
            allowed = [f"upperleg.{side}", f"lowerleg.{side}", f"foot.{side}", f"toes.{side}"]
            if p.z >= crotch_z - 0.04 * h:
                allowed.append("hips")
        else:
            allowed = ["hips", "spine", "chest"]
            if p.x > shoulder_x * 0.72:
                allowed.append("upperarm.l")
            elif p.x < -shoulder_x * 0.72:
                allowed.append("upperarm.r")

        # Keep existing Bone Heat weights that lie inside allowed zone
        kept: Dict[str, float] = {}
        bad_w = 0.0
        for g in v.groups:
            bname = vg_by_idx.get(g.group, "")
            if bname in allowed and g.weight > 1e-4:
                kept[bname] = g.weight
            else:
                bad_w += g.weight

        if sum(kept.values()) < 0.55 or bad_w > 0.25:
            # Smooth inverse-squared capsule distance weighting over allowed bones
            kept = {}
            for bn in allowed:
                if bn not in bone_segs:
                    continue
                a, b = bone_segs[bn]
                d = _point_segment_dist(p, a, b)
                kept[bn] = 1.0 / ((d + 0.035 * h) ** 3)

        # Keep top 4 influences max for clean glTF skinning and normalize to 1.0
        top_items = sorted(kept.items(), key=lambda kv: kv[1], reverse=True)[:4]
        total = sum(w for _, w in top_items)
        if total <= 1e-6:
            top_items = [("chest", 1.0)]
            total = 1.0

        # Clear all groups on vertex then write clean normalized weights
        for vg in mesh_obj.vertex_groups:
            vg.remove([v.index])
        for bn, w in top_items:
            mesh_obj.vertex_groups[bn].add([v.index], w / total, "REPLACE")


def rig_and_animate_humanoid_kaykit(mesh_obj: bpy.types.Object, kaykit_knight_glb: str) -> Tuple[bpy.types.Object, Dict[str, float]]:
    """Bind AI humanoid mesh onto KayKit 41-bone Rig_Medium and retarget Idle/Walking_A/1H_Melee_Attack_Chop."""
    bpy.context.scene.render.fps = 60

    # 1. Import KayKit Knight into temp scene objects to extract Rig + animations
    pre_objs = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=kaykit_knight_glb, disable_bone_shape=True)
    new_objs = [o for o in bpy.data.objects if o not in pre_objs]

    ref_arm = next((o for o in new_objs if o.type == "ARMATURE"), None)
    if ref_arm is None:
        raise RuntimeError(f"No armature found in {kaykit_knight_glb}")
    ref_arm.name = "KayKitRefRig"

    # Keep ref_arm in clean rest pose and remove imported Knight meshes
    for o in new_objs:
        if o != ref_arm:
            bpy.data.objects.remove(o, do_unlink=True)

    # 2. Measure AI humanoid landmarks and adjust cloned 41-bone Rig
    lm = _analyze_humanoid_landmarks(mesh_obj)
    h = float(lm["height"])
    leg_x = float(lm["leg_x"])
    crotch_z = float(lm["crotch_z"])
    neck_z = float(lm["neck_z"])
    shoulder_z = float(lm["shoulder_z"])
    shoulder_x = float(lm["shoulder_x"])
    hand_l: Vector = lm["hand_pos_l"]  # type: ignore[assignment]
    hand_r: Vector = lm["hand_pos_r"]  # type: ignore[assignment]
    foot_y = float(lm["foot_y"])
    toe_y = float(lm["toe_y"])

    ai_arm_data = ref_arm.data.copy()
    ai_arm_data.name = "Rig_Medium_AI"
    ai_arm = bpy.data.objects.new("Rig", ai_arm_data)
    bpy.context.scene.collection.objects.link(ai_arm)

    # Measure KayKit ref height for proportional hip bounce
    ref_head_top = 2.315
    ref_hips_z = ref_arm.data.bones["hips"].head_local.z

    bpy.context.view_layer.objects.active = ai_arm
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = ai_arm_data.edit_bones

    # Adjust core FK bones to fit AI humanoid anatomy while preserving KayKit roll axes
    hips_z = crotch_z * 0.92
    spine_z = crotch_z + (shoulder_z - crotch_z) * 0.35
    chest_z = shoulder_z * 0.90

    ebs["root"].head = Vector((0.0, 0.0, 0.0))
    ebs["root"].tail = Vector((0.0, 0.0, 0.14 * h))
    ebs["hips"].head = Vector((0.0, 0.0, hips_z))
    ebs["hips"].tail = Vector((0.0, 0.0, spine_z))
    ebs["spine"].head = Vector((0.0, 0.0, spine_z))
    ebs["spine"].tail = Vector((0.0, 0.0, chest_z))
    ebs["chest"].head = Vector((0.0, 0.0, chest_z))
    ebs["chest"].tail = Vector((0.0, 0.0, neck_z))
    ebs["head"].head = Vector((0.0, 0.0, neck_z))
    ebs["head"].tail = Vector((0.0, 0.0, neck_z + 0.18 * h))

    # A-pose arms matched directly to AI mesh outer arm vectors
    for side, sx, hand_pt in (("l", 1.0, hand_l), ("r", -1.0, hand_r)):
        sh_pt = Vector((sx * shoulder_x, hand_pt.y * 0.35, shoulder_z))
        arm_vec = hand_pt - sh_pt
        el_pt = sh_pt + arm_vec * 0.45
        wr_pt = sh_pt + arm_vec * 0.85
        tip_pt = sh_pt + arm_vec * 1.08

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

        ebs[f"handslot.{side}"].head = hand_pt - Vector((0.0, 0.0, 0.04 * h))
        ebs[f"handslot.{side}"].tail = hand_pt - Vector((0.0, 0.09 * h, 0.04 * h))

        # Legs matched to foot/knee positions
        hip_leg = Vector((sx * leg_x, foot_y * 0.4, crotch_z * 1.02))
        knee_pt = Vector((sx * leg_x, foot_y * 0.7 - 0.01 * h, crotch_z * 0.56))
        ankle_pt = Vector((sx * leg_x, foot_y, 0.06 * h))
        ball_pt = Vector((sx * leg_x, 0.5 * (foot_y + toe_y), 0.015 * h))
        toe_pt = Vector((sx * leg_x, toe_y, 0.015 * h))

        ebs[f"upperleg.{side}"].head = hip_leg
        ebs[f"upperleg.{side}"].tail = knee_pt
        ebs[f"lowerleg.{side}"].head = knee_pt
        ebs[f"lowerleg.{side}"].tail = ankle_pt
        ebs[f"foot.{side}"].head = ankle_pt
        ebs[f"foot.{side}"].tail = ball_pt
        ebs[f"toes.{side}"].head = ball_pt
        ebs[f"toes.{side}"].tail = toe_pt

    # Mark ONLY 21 FK bones as deform during ARMATURE_AUTO so IK helper bones don't steal mesh
    for eb in ebs:
        eb.use_deform = (eb.name in FK_DEFORM_BONES)

    bpy.ops.object.mode_set(mode="OBJECT")

    # 3. Auto-skin with Bone Heat + deterministic anatomical repair pass
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    ai_arm.select_set(True)
    bpy.context.view_layer.objects.active = ai_arm
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    except Exception as exc:
        print(f"[AI_RIG] ARMATURE_AUTO warning ({exc}), applying zonal capsule weights")
        mesh_obj.parent = ai_arm
        mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
        mod.object = ai_arm

    _repair_humanoid_weights(mesh_obj, ai_arm, lm)

    # Restore deform flags to match KayKit glTF joint table cleanly
    for b in ai_arm.data.bones:
        b.use_deform = True

    # 4. Retarget KayKit Idle, Walking_A, 1H_Melee_Attack_Chop (+ Hit_A, Death_A) via world-space Copy Rotation
    for pb in ai_arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        if pb.name in FK_DEFORM_BONES:
            c = pb.constraints.new("COPY_ROTATION")
            c.target = ref_arm
            c.subtarget = pb.name
            c.target_space = "WORLD"
            c.owner_space = "WORLD"
            c.mix_mode = "REPLACE"

    ref_arm.animation_data_create()
    ai_arm.animation_data_create()
    hips_scale = hips_z / max(ref_hips_z, 0.1)

    for src_name, dst_names in HUMANOID_ANIM_MAP:
        src_act = bpy.data.actions.get(src_name)
        if src_act is None:
            print(f"[AI_RIG] WARNING: KayKit action {src_name} not found!")
            continue
        f_start = int(round(src_act.frame_range[0]))
        f_end = max(f_start + 1, int(round(src_act.frame_range[1])))
        ref_arm.animation_data.action = src_act

        # Bake pose per frame cleanly
        baked_act = bpy.data.actions.new(f"AI_{dst_names[0]}")
        baked_act.use_fake_user = True
        ai_arm.animation_data.action = baked_act

        ref_hips_rest = ref_arm.data.bones["hips"].head_local.copy()
        ai_hips_rest_local = ai_arm.data.bones["hips"].matrix_local.to_3x3()

        bpy.context.view_layer.objects.active = ai_arm
        for fr in range(f_start, f_end + 1):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()

            # Transfer scaled hips vertical/horizontal bounce cleanly
            ref_hips_pb = ref_arm.pose.bones["hips"]
            ref_delta = (ref_arm.matrix_world @ ref_hips_pb.head) - ref_hips_rest
            ai_hips_pb = ai_arm.pose.bones["hips"]
            ai_hips_pb.location = ai_hips_rest_local.inverted() @ (ref_delta * hips_scale)

            # Bake world-space Copy Rotation into bone local rotation_quaternion
            for bn in FK_DEFORM_BONES:
                pb = ai_arm.pose.bones[bn]
                # Read evaluated matrix after constraint and decompose relative to rest
                eval_mat = pb.matrix.copy()
                if pb.parent:
                    parent_eval = pb.parent.matrix.copy()
                    parent_rest = pb.parent.bone.matrix_local
                    rel_rest = parent_rest.inverted() @ pb.bone.matrix_local
                    local_mat = (parent_eval @ rel_rest).inverted() @ eval_mat
                else:
                    local_mat = pb.bone.matrix_local.inverted() @ eval_mat
                pb.rotation_quaternion = local_mat.to_quaternion()
                pb.keyframe_insert("rotation_quaternion", frame=fr)
                if bn == "hips":
                    pb.keyframe_insert("location", frame=fr)

        # Remove constraints temporarily? No, keep baked_act clean without constraints after loop
        for alias in dst_names:
            trk = ai_arm.animation_data.nla_tracks.new()
            trk.name = alias
            st = trk.strips.new(alias, f_start, baked_act)
            st.frame_start = f_start
            st.frame_end = f_end
        ai_arm.animation_data.action = None

    # Remove Copy Rotation constraints now that all keyframes are baked directly onto bones
    for pb in ai_arm.pose.bones:
        for c in list(pb.constraints):
            pb.constraints.remove(c)
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)

    # Remove temp KayKit RefRig & source actions
    bpy.data.objects.remove(ref_arm, do_unlink=True)
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()

    # 5. Automated anti-explosion animation sanity test across all baked NLA tracks
    rest_pts = [v.co.copy() for v in mesh_obj.data.vertices]
    rest_h = max(p.z for p in rest_pts) - min(p.z for p in rest_pts)
    max_ratio = 1.0
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for trk in ai_arm.animation_data.nla_tracks:
        if not trk.strips:
            continue
        act = trk.strips[0].action
        ai_arm.animation_data.action = act
        for fr in (int(act.frame_range[0]), int(0.5 * (act.frame_range[0] + act.frame_range[1]))):
            bpy.context.scene.frame_set(fr)
            depsgraph.update()
            eval_obj = mesh_obj.evaluated_get(depsgraph)
            ev_mesh = eval_obj.to_mesh()
            ev_zs = [v.co.z for v in ev_mesh.vertices]
            ev_xs = [v.co.x for v in ev_mesh.vertices]
            span = max(max(ev_zs) - min(ev_zs), max(ev_xs) - min(ev_xs))
            max_ratio = max(max_ratio, span / max(rest_h, 0.1))
            eval_obj.to_mesh_clear()
        ai_arm.animation_data.action = None

    for pb in ai_arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))

    return ai_arm, {
        "bone_count": len(ai_arm.data.bones),
        "landmarks_h": round(h, 3),
        "max_anim_bbox_ratio": round(max_ratio, 3),
        "exploded": max_ratio > 1.65,
        "tracks": [t.name for t in ai_arm.animation_data.nla_tracks],
    }
