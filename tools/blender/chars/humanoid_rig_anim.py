"""Universal 24-bone Humanoid Skeleton & 7 Shared Animations for all humanoid characters.

Follows docs/风格指南.md Section 6 strictly:
- Exact 24-node skeleton (Root + 5 torso/head + 5 left arm + 5 right arm + 4 left leg + 4 right leg)
  matching all required bone names:
  Root, Hips, Spine, Chest, Neck, Head,
  Shoulder_L, UpperArm_L, LowerArm_L, Hand_L, ShieldSocket_L,
  Shoulder_R, UpperArm_R, LowerArm_R, Hand_R, WeaponSocket_R,
  Thigh_L, Shin_L, Foot_L, Toe_L,
  Thigh_R, Shin_R, Foot_R, Toe_R
- Produces 7 shared animations once (at 60 fps):
  idle (2.00s), walk (0.90s), run (0.56s), attack (0.75s), cast (0.95s), hit (0.42s), death (0.85s)
"""

import math
import bpy
from mathutils import Vector, Euler, Matrix, Quaternion


HUMANOID_BONE_NAMES = [
    "Root", "Hips", "Spine", "Chest", "Neck", "Head",
    "Shoulder_L", "UpperArm_L", "LowerArm_L", "Hand_L", "ShieldSocket_L",
    "Shoulder_R", "UpperArm_R", "LowerArm_R", "Hand_R", "WeaponSocket_R",
    "Thigh_L", "Shin_L", "Foot_L", "Toe_L",
    "Thigh_R", "Shin_R", "Foot_R", "Toe_R",
]

ANIM_CLIP_NAMES = ["idle", "walk", "run", "attack", "cast", "hit", "death"]

# Canonical 1.00x skeleton coordinates (meters, Blender Z-up, facing +Y, feet at Z=0.0)
BONE_DEFS = [
    # (name, parent, head, tail, use_deform)
    ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.25), False),
    ("Hips", "Root", (0.0, 0.0, 0.62), (0.0, 0.0, 0.76), True),
    ("Spine", "Hips", (0.0, 0.0, 0.76), (0.0, 0.0, 0.92), True),
    ("Chest", "Spine", (0.0, 0.0, 0.92), (0.0, 0.0, 1.08), True),
    ("Neck", "Chest", (0.0, 0.0, 1.08), (0.0, 0.0, 1.15), True),
    ("Head", "Neck", (0.0, 0.0, 1.15), (0.0, 0.0, 1.50), True),

    # Left Arm (-X side)
    ("Shoulder_L", "Chest", (-0.04, 0.0, 1.02), (-0.145, 0.0, 1.03), True),
    ("UpperArm_L", "Shoulder_L", (-0.145, 0.0, 1.03), (-0.30, 0.015, 0.89), True),
    ("LowerArm_L", "UpperArm_L", (-0.30, 0.015, 0.89), (-0.43, 0.050, 0.74), True),
    ("Hand_L", "LowerArm_L", (-0.43, 0.050, 0.74), (-0.50, 0.070, 0.67), True),
    ("ShieldSocket_L", "Hand_L", (-0.45, 0.045, 0.74), (-0.57, 0.045, 0.74), True),

    # Right Arm (+X side)
    ("Shoulder_R", "Chest", (0.04, 0.0, 1.02), (0.145, 0.0, 1.03), True),
    ("UpperArm_R", "Shoulder_R", (0.145, 0.0, 1.03), (0.30, 0.015, 0.89), True),
    ("LowerArm_R", "UpperArm_R", (0.30, 0.015, 0.89), (0.43, 0.050, 0.74), True),
    ("Hand_R", "LowerArm_R", (0.43, 0.050, 0.74), (0.50, 0.070, 0.67), True),
    ("WeaponSocket_R", "Hand_R", (0.46, 0.060, 0.71), (0.46, 0.240, 0.71), True),

    # Left Leg (-X side)
    ("Thigh_L", "Hips", (-0.095, 0.0, 0.61), (-0.095, 0.020, 0.34), True),
    ("Shin_L", "Thigh_L", (-0.095, 0.020, 0.34), (-0.095, -0.010, 0.08), True),
    ("Foot_L", "Shin_L", (-0.095, -0.010, 0.08), (-0.095, 0.090, 0.02), True),
    ("Toe_L", "Foot_L", (-0.095, 0.090, 0.02), (-0.095, 0.160, 0.02), True),

    # Right Leg (+X side)
    ("Thigh_R", "Hips", (0.095, 0.0, 0.61), (0.095, 0.020, 0.34), True),
    ("Shin_R", "Thigh_R", (0.095, 0.020, 0.34), (0.095, -0.010, 0.08), True),
    ("Foot_R", "Shin_R", (0.095, -0.010, 0.08), (0.095, 0.090, 0.02), True),
    ("Toe_R", "Foot_R", (0.095, 0.090, 0.02), (0.095, 0.160, 0.02), True),
]


def create_humanoid_rig(rig_name="HumanoidRig", scale_factor=1.0, parent_root=None):
    """Build canonical 24-bone Armature inside a clean CharRoot wrapper."""
    arm_data = bpy.data.armatures.new(rig_name)
    arm_obj = bpy.data.objects.new(rig_name, arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    if parent_root is not None:
        arm_obj.parent = parent_root
    arm_obj.scale = (scale_factor, scale_factor, scale_factor)

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    edit_bones = {}
    for bname, pname, head, tail, use_def in BONE_DEFS:
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        eb.use_deform = use_def
        eb.use_connect = False
        # Align roll consistently toward +Y (or +Z for horizontal arms/sockets)
        vec = eb.tail - eb.head
        if abs(vec.y) < 0.85:
            eb.align_roll(Vector((0.0, 1.0, 0.0)))
        else:
            eb.align_roll(Vector((0.0, 0.0, 1.0)))
        edit_bones[bname] = eb

    for bname, pname, _, _, _ in BONE_DEFS:
        if pname is not None:
            edit_bones[bname].parent = edit_bones[pname]

    bpy.ops.object.mode_set(mode="OBJECT")

    # Set all pose bones to QUATERNION rotation mode and cache rest matrices
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"

    return arm_obj


def _dist_point_segment(p, a, b):
    ab = b - a
    len_sq = ab.length_squared
    if len_sq < 1e-8:
        return (p - a).length, 0.0
    t = max(0.0, min(1.0, (p - a).dot(ab) / len_sq))
    proj = a + ab * t
    return (p - proj).length, t


def assign_humanoid_weights(mesh_obj, arm_obj, rigid_head_verts=None,
                            skirt_verts=None, cloak_verts=None,
                            weapon_socket=None):
    """Assign smooth, artifact-free skinning weights in canonical 1.0x space."""
    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    # Ensure vertex groups exist for all deform bones
    vgroups = {}
    for bname in HUMANOID_BONE_NAMES:
        vg = mesh_obj.vertex_groups.new(name=bname)
        vgroups[bname] = vg

    if weapon_socket is not None:
        all_vi = [v.index for v in mesh_obj.data.vertices]
        vgroups[weapon_socket].add(all_vi, 1.0, "REPLACE")
        return

    rigid_head_set = set(rigid_head_verts) if rigid_head_verts else set()
    skirt_set = set(skirt_verts) if skirt_verts else set()
    cloak_set = set(cloak_verts) if cloak_verts else set()

    # Build canonical bone capsule segments for geometric falloff
    bone_segs = {}
    for bname, _, head, tail, use_def in BONE_DEFS:
        if use_def:
            bone_segs[bname] = (Vector(head), Vector(tail))

    torso_chain = ["Hips", "Spine", "Chest", "Neck", "Head"]
    arm_bones_l = ["Shoulder_L", "UpperArm_L", "LowerArm_L", "Hand_L"]
    arm_bones_r = ["Shoulder_R", "UpperArm_R", "LowerArm_R", "Hand_R"]
    leg_bones_l = ["Thigh_L", "Shin_L", "Foot_L", "Toe_L"]
    leg_bones_r = ["Thigh_R", "Shin_R", "Foot_R", "Toe_R"]

    for v in mesh_obj.data.vertices:
        vi = v.index
        co = v.co
        weights = {}

        if vi in rigid_head_set or co.z >= 1.155:
            weights["Head"] = 1.0
        elif vi in cloak_set:
            # Cloak drapes over Chest/Spine with gentle shoulder spread
            if co.z > 0.98 and abs(co.x) > 0.135:
                side = "L" if co.x < 0 else "R"
                t_arm = min(1.0, (abs(co.x) - 0.135) / 0.14)
                weights["Chest"] = 1.0 - 0.55 * t_arm
                weights[f"UpperArm_{side}"] = 0.55 * t_arm
            elif co.z >= 0.88:
                weights["Chest"] = 0.82
                weights["Spine"] = 0.18
            else:
                t_sp = max(0.0, min(1.0, (co.z - 0.72) / 0.16))
                weights["Chest"] = 0.25 + 0.55 * t_sp
                weights["Spine"] = 0.75 - 0.55 * t_sp
        elif vi in skirt_set:
            # Skirt / battle kilt flares smoothly with thighs while anchored to Hips
            t_hip = max(0.0, min(1.0, (0.64 - co.z) / 0.36))
            if co.x < -0.035:
                side_mix = min(1.0, (-co.x - 0.035) / 0.10) * 0.58 * t_hip
                weights["Hips"] = 1.0 - side_mix
                weights["Thigh_L"] = side_mix
            elif co.x > 0.035:
                side_mix = min(1.0, (co.x - 0.035) / 0.10) * 0.58 * t_hip
                weights["Hips"] = 1.0 - side_mix
                weights["Thigh_R"] = side_mix
            else:
                weights["Hips"] = 1.0
        else:
            # Axial chain weighting so concentric shells (skin + sleeve + bracer) share identical weights
            in_arm_z = 0.58 <= co.z <= 1.12
            if in_arm_z and co.x < -0.135:
                # Left arm axial projection along Shoulder_L -> UpperArm_L -> LowerArm_L -> Hand_L
                sx = -co.x
                sh = Vector((0.145, 0.0, 1.03))
                el = Vector((0.300, 0.015, 0.89))
                wr = Vector((0.430, 0.050, 0.74))
                p_abs = Vector((sx, co.y, co.z))
                if sx < 0.165:
                    t = max(0.0, min(1.0, (sx - 0.11) / 0.055))
                    weights["Chest"] = 1.0 - t
                    weights["UpperArm_L"] = t
                elif (p_abs - sh).dot((el - sh).normalized()) < (el - sh).length - 0.035:
                    weights["UpperArm_L"] = 1.0
                else:
                    # Elbow transition -> forearm -> wrist transition
                    ua_dir = (el - sh).normalized()
                    fa_dir = (wr - el).normalized()
                    d_el = (p_abs - el).dot(fa_dir)
                    fa_len = (wr - el).length
                    if d_el < 0.035:
                        t = max(0.0, min(1.0, (d_el + 0.035) / 0.070))
                        weights["UpperArm_L"] = 1.0 - t
                        weights["LowerArm_L"] = t
                    elif d_el < fa_len - 0.025:
                        weights["LowerArm_L"] = 1.0
                    else:
                        t = max(0.0, min(1.0, (d_el - (fa_len - 0.025)) / 0.045))
                        weights["LowerArm_L"] = 1.0 - t
                        weights["Hand_L"] = t
            elif in_arm_z and co.x > 0.135:
                sx = co.x
                sh = Vector((0.145, 0.0, 1.03))
                el = Vector((0.300, 0.015, 0.89))
                wr = Vector((0.430, 0.050, 0.74))
                p_abs = Vector((sx, co.y, co.z))
                if sx < 0.165:
                    t = max(0.0, min(1.0, (sx - 0.11) / 0.055))
                    weights["Chest"] = 1.0 - t
                    weights["UpperArm_R"] = t
                elif (p_abs - sh).dot((el - sh).normalized()) < (el - sh).length - 0.035:
                    weights["UpperArm_R"] = 1.0
                else:
                    fa_dir = (wr - el).normalized()
                    d_el = (p_abs - el).dot(fa_dir)
                    fa_len = (wr - el).length
                    if d_el < 0.035:
                        t = max(0.0, min(1.0, (d_el + 0.035) / 0.070))
                        weights["UpperArm_R"] = 1.0 - t
                        weights["LowerArm_R"] = t
                    elif d_el < fa_len - 0.025:
                        weights["LowerArm_R"] = 1.0
                    else:
                        t = max(0.0, min(1.0, (d_el - (fa_len - 0.025)) / 0.045))
                        weights["LowerArm_R"] = 1.0 - t
                        weights["Hand_R"] = t
            elif co.z < 0.625 and co.x < -0.015:
                cand = leg_bones_l + ["Hips"]
                sigma = 0.055
                for bn in cand:
                    a, b = bone_segs[bn]
                    d, _ = _dist_point_segment(co, a, b)
                    w = math.exp(-((d / sigma) ** 2))
                    if w > 0.01:
                        weights[bn] = w
            elif co.z < 0.625 and co.x > 0.015:
                cand = leg_bones_r + ["Hips"]
                sigma = 0.055
                for bn in cand:
                    a, b = bone_segs[bn]
                    d, _ = _dist_point_segment(co, a, b)
                    w = math.exp(-((d / sigma) ** 2))
                    if w > 0.01:
                        weights[bn] = w
            else:
                cand = torso_chain
                sigma = 0.065
                for bn in cand:
                    a, b = bone_segs[bn]
                    d, _ = _dist_point_segment(co, a, b)
                    w = math.exp(-((d / sigma) ** 2))
                    if w > 0.01:
                        weights[bn] = w

            if not weights:
                weights["Hips"] = 1.0

        # Keep top 4 weights & normalize
        top = sorted(weights.items(), key=lambda kv: kv[1], reverse=True)[:4]
        tot = sum(w for _, w in top)
        if tot < 1e-8:
            vgroups["Hips"].add([vi], 1.0, "REPLACE")
        else:
            for bn, w in top:
                vgroups[bn].add([vi], w / tot, "REPLACE")


# ---------------------------------------------------------------------------
# World-space rotation -> bone-local quaternion & NLA Animation Library
# ---------------------------------------------------------------------------
def _world_euler_to_bone_quat(arm_obj, bone_name, rx_deg=0.0, ry_deg=0.0, rz_deg=0.0):
    """Convert intuitive character-space Euler (X=pitch forward/back, Y=roll, Z=yaw)
    into pose_bone.rotation_quaternion using the bone's rest matrix.
    """
    rest_mat = arm_obj.data.bones[bone_name].matrix_local.to_3x3()
    delta_world = Euler(
        (math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)),
        "XYZ",
    ).to_matrix()
    local_mat = rest_mat.inverted() @ delta_world @ rest_mat
    return local_mat.to_quaternion()


def _world_offset_to_bone_loc(arm_obj, bone_name, offset_xyz):
    rest_mat = arm_obj.data.bones[bone_name].matrix_local.to_3x3()
    return rest_mat.inverted() @ Vector(offset_xyz)


def _reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)


def _key_pose(arm_obj, frame, pose_dict, hips_offset=(0.0, 0.0, 0.0)):
    """Apply pose_dict ({bone_name: (rx, ry, rz)}) and insert keyframes for all 24 deform/pose bones."""
    _reset_pose(arm_obj)
    pb_hips = arm_obj.pose.bones["Hips"]
    pb_hips.location = _world_offset_to_bone_loc(arm_obj, "Hips", hips_offset)
    pb_hips.keyframe_insert(data_path="location", frame=frame)

    for bname, _, _, _, _ in BONE_DEFS:
        if bname == "Root":
            continue
        pb = arm_obj.pose.bones[bname]
        rx, ry, rz = pose_dict.get(bname, (0.0, 0.0, 0.0))
        pb.rotation_quaternion = _world_euler_to_bone_quat(arm_obj, bname, rx, ry, rz)
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)


def _ready_stance(breath=0.0):
    """Natural relaxed JRPG ready stance shared as base for idle/hit/attack.

    Sign conventions (Blender Z-up, facing +Y, right = +X):
    - Spine/Chest/Head (+Z bones): -rx pitches forward (+Y), +rx pitches back (-Y)
    - UpperArm/LowerArm/Thigh/Shin (-Z bones): +rx swings forward (+Y), -rx swings back (-Y)
      * Elbow bends forward = +rx on LowerArm; Knee bends back = -rx on Shin
    - Arms tuck down: Left = -ry, Right = +ry; Arms raise out/up: Left = +ry, Right = -ry
    """
    return {
        "Spine": (-3.0 - 1.8 * breath, 0.0, 0.0),
        "Chest": (-2.0 + 2.5 * breath, 0.0, 0.0),
        "Head": (4.0 - 1.5 * breath, 0.0, 0.0),
        "Shoulder_L": (0.0, -4.0 + 2.5 * breath, 0.0),
        "UpperArm_L": (10.0, -24.0 + 2.0 * breath, 6.0),
        "LowerArm_L": (28.0 + 3.0 * breath, 0.0, 12.0),
        "Hand_L": (0.0, -8.0, 0.0),
        "Shoulder_R": (0.0, 4.0 - 2.5 * breath, 0.0),
        "UpperArm_R": (14.0, 24.0 - 2.0 * breath, -8.0),
        "LowerArm_R": (34.0 + 3.0 * breath, 0.0, -10.0),
        "Hand_R": (8.0, 8.0, 0.0),
        "Thigh_L": (4.0, -4.0, 4.0),
        "Shin_L": (-8.0, 0.0, 0.0),
        "Foot_L": (4.0, 0.0, 0.0),
        "Thigh_R": (4.0, 4.0, -4.0),
        "Shin_R": (-8.0, 0.0, 0.0),
        "Foot_R": (4.0, 0.0, 0.0),
    }


def _build_action(arm_obj, clip_name, key_list, fps=60):
    """Create a Blender 5.2 layered Action and push it to an NLA track named clip_name."""
    bpy.context.scene.render.fps = fps
    act = bpy.data.actions.new(f"{arm_obj.name}_{clip_name}")
    act.use_fake_user = True
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = act

    for frame, hips_off, pose_dict in key_list:
        _key_pose(arm_obj, frame, pose_dict, hips_off)

    # Set smooth Bezier interpolation on all fcurves inside Blender 5.2 Action channelbag
    slot = arm_obj.animation_data.action_slot
    if slot and act.layers:
        cb = act.layers[0].strips[0].channelbag(slot)
        if cb:
            for fc in cb.fcurves:
                for kp in fc.keyframe_points:
                    kp.interpolation = "BEZIER"
                    kp.handle_left_type = "AUTO_CLAMPED"
                    kp.handle_right_type = "AUTO_CLAMPED"

    trk = arm_obj.animation_data.nla_tracks.new()
    trk.name = clip_name
    st = trk.strips.new(clip_name, int(key_list[0][0]), act)
    st.frame_start = key_list[0][0]
    st.frame_end = key_list[-1][0]
    arm_obj.animation_data.action = None
    _reset_pose(arm_obj)
    return act


def build_humanoid_animations(arm_obj):
    """Build all 7 shared animations onto arm_obj (at 60 fps) matching docs/风格指南.md 6.2."""
    # 1. idle (2.00 s = frames 1..121)
    idle_keys = [
        (1, (0.0, 0.0, -0.008), _ready_stance(0.0)),
        (31, (-0.006, 0.0, 0.004), _ready_stance(0.8)),
        (61, (0.0, 0.0, 0.010), _ready_stance(1.0)),
        (91, (0.006, 0.0, 0.002), _ready_stance(0.4)),
        (121, (0.0, 0.0, -0.008), _ready_stance(0.0)),
    ]
    _build_action(arm_obj, "idle", idle_keys, fps=60)

    # 2. walk (0.90 s = frames 1..55, 54 frames @ 60fps = 0.90s)
    def _walk_pose(phase):
        # phase in [0, 1): 0=L leg forward contact, 0.5=R leg forward contact
        s = math.sin(2.0 * math.pi * phase)
        c = math.cos(2.0 * math.pi * phase)
        l_swing = 28.0 * c
        r_swing = -28.0 * c
        l_knee = -max(4.0, 38.0 * max(0.0, -s) + 10.0)
        r_knee = -max(4.0, 38.0 * max(0.0, s) + 10.0)
        return {
            "Hips": (0.0, 3.5 * c, 4.0 * s),
            "Spine": (-5.0, -2.0 * c, -5.0 * c),
            "Chest": (-3.0, 0.0, -6.0 * c),
            "Head": (5.0, 0.0, 4.0 * c),
            "UpperArm_L": (4.0 - 24.0 * c, -24.0, 4.0),
            "LowerArm_L": (26.0 + 10.0 * max(0.0, -c), 0.0, 8.0),
            "UpperArm_R": (4.0 + 24.0 * c, 24.0, -4.0),
            "LowerArm_R": (26.0 + 10.0 * max(0.0, c), 0.0, -8.0),
            "Thigh_L": (l_swing, 0.0, 0.0),
            "Shin_L": (l_knee, 0.0, 0.0),
            "Foot_L": (-l_knee * 0.45 - 10.0 * s, 0.0, 0.0),
            "Toe_L": (-max(0.0, -14.0 * s), 0.0, 0.0),
            "Thigh_R": (r_swing, 0.0, 0.0),
            "Shin_R": (r_knee, 0.0, 0.0),
            "Foot_R": (-r_knee * 0.45 + 10.0 * s, 0.0, 0.0),
            "Toe_R": (-max(0.0, 14.0 * s), 0.0, 0.0),
        }

    walk_keys = []
    for k in range(9):
        ph = k / 8.0
        fr = 1 + round(ph * 54)
        dz = -0.024 + 0.026 * abs(math.sin(2.0 * math.pi * ph))
        walk_keys.append((fr, (0.0, 0.0, dz), _walk_pose(ph)))
    _build_action(arm_obj, "walk", walk_keys, fps=60)

    # 3. run (0.56 s ~ 34 frames @ 60fps = 0.567s, 12 deg forward lean per style guide)
    def _run_pose(phase):
        s = math.sin(2.0 * math.pi * phase)
        c = math.cos(2.0 * math.pi * phase)
        l_swing = 44.0 * c
        r_swing = -44.0 * c
        l_knee = -max(8.0, 62.0 * max(0.0, -s) + 14.0)
        r_knee = -max(8.0, 62.0 * max(0.0, s) + 14.0)
        return {
            "Hips": (-4.0, 4.5 * c, 6.0 * s),
            "Spine": (-7.0, -3.0 * c, -8.0 * c),
            "Chest": (-5.0, 0.0, -9.0 * c),
            "Head": (10.0, 0.0, 6.0 * c),
            "UpperArm_L": (10.0 - 42.0 * c, -22.0, 6.0),
            "LowerArm_L": (58.0, 0.0, 10.0),
            "UpperArm_R": (10.0 + 42.0 * c, 22.0, -6.0),
            "LowerArm_R": (58.0, 0.0, -10.0),
            "Thigh_L": (l_swing + 6.0, 0.0, 0.0),
            "Shin_L": (l_knee, 0.0, 0.0),
            "Foot_L": (-l_knee * 0.4 - 14.0 * s, 0.0, 0.0),
            "Thigh_R": (r_swing + 6.0, 0.0, 0.0),
            "Shin_R": (r_knee, 0.0, 0.0),
            "Foot_R": (-r_knee * 0.4 + 14.0 * s, 0.0, 0.0),
        }

    run_keys = []
    for k in range(9):
        ph = k / 8.0
        fr = 1 + round(ph * 34)
        dz = -0.042 + 0.042 * abs(math.sin(2.0 * math.pi * ph))
        run_keys.append((fr, (0.0, 0.0, dz), _run_pose(ph)))
    _build_action(arm_obj, "run", run_keys, fps=60)

    # 4. attack (0.75 s = frames 1..46, hit contact at 0.36 s = frame 23)
    atk_windup = {
        "Hips": (-5.0, 0.0, -18.0),
        "Spine": (4.0, 0.0, -14.0),
        "Chest": (6.0, 0.0, -18.0),
        "Head": (-4.0, 0.0, 22.0),
        "Shoulder_R": (0.0, -14.0, -10.0),
        "UpperArm_R": (95.0, -75.0, -25.0),
        "LowerArm_R": (42.0, 0.0, -12.0),
        "Hand_R": (15.0, 0.0, -10.0),
        "UpperArm_L": (36.0, -24.0, 18.0),
        "LowerArm_L": (48.0, 0.0, 22.0),
        "Thigh_L": (24.0, -6.0, 8.0),
        "Shin_L": (-34.0, 0.0, 0.0),
        "Foot_L": (10.0, 0.0, 0.0),
        "Thigh_R": (-16.0, 6.0, -12.0),
        "Shin_R": (-22.0, 0.0, 0.0),
        "Foot_R": (18.0, 0.0, 0.0),
    }
    atk_strike = {
        "Hips": (-10.0, 0.0, 18.0),
        "Spine": (-10.0, 0.0, 16.0),
        "Chest": (-10.0, 0.0, 20.0),
        "Head": (24.0, 0.0, -24.0),
        "Shoulder_R": (10.0, 4.0, 16.0),
        "UpperArm_R": (72.0, 8.0, 32.0),
        "LowerArm_R": (16.0, 0.0, 14.0),
        "WeaponSocket_R": (24.0, 0.0, 0.0),
        "UpperArm_L": (-22.0, -34.0, -18.0),
        "LowerArm_L": (34.0, 0.0, 12.0),
        "Thigh_L": (34.0, -6.0, 12.0),
        "Shin_L": (-46.0, 0.0, 0.0),
        "Foot_L": (12.0, 0.0, 0.0),
        "Thigh_R": (-26.0, 6.0, -10.0),
        "Shin_R": (-18.0, 0.0, 0.0),
        "Foot_R": (14.0, 0.0, 0.0),
    }
    attack_keys = [
        (1, (0.0, 0.0, -0.01), _ready_stance(0.0)),
        (13, (0.0, -0.05, -0.03), atk_windup),
        (23, (0.0, 0.14, -0.055), atk_strike),  # 0.367s hit frame!
        (31, (0.0, 0.12, -0.045), atk_strike),
        (46, (0.0, 0.0, -0.01), _ready_stance(0.0)),
    ]
    _build_action(arm_obj, "attack", attack_keys, fps=60)

    # 5. cast (0.95 s = frames 1..58)
    cast_charge = {
        "Hips": (0.0, 0.0, 0.0),
        "Spine": (2.0, 0.0, 0.0),
        "Chest": (4.0, 0.0, 0.0),
        "Head": (8.0, 0.0, 0.0),
        "Shoulder_L": (0.0, 12.0, 0.0),
        "UpperArm_L": (78.0, 18.0, 22.0),
        "LowerArm_L": (48.0, 0.0, 32.0),
        "Shoulder_R": (0.0, -14.0, 0.0),
        "UpperArm_R": (118.0, -48.0, -14.0),
        "LowerArm_R": (26.0, 0.0, -10.0),
        "Thigh_L": (12.0, -5.0, 5.0),
        "Shin_L": (-20.0, 0.0, 0.0),
        "Foot_L": (8.0, 0.0, 0.0),
        "Thigh_R": (12.0, 5.0, -5.0),
        "Shin_R": (-20.0, 0.0, 0.0),
        "Foot_R": (8.0, 0.0, 0.0),
    }
    cast_release = {
        "Hips": (-6.0, 0.0, 8.0),
        "Spine": (-8.0, 0.0, 8.0),
        "Chest": (-6.0, 0.0, 12.0),
        "Head": (12.0, 0.0, -10.0),
        "UpperArm_L": (28.0, -24.0, 12.0),
        "LowerArm_L": (42.0, 0.0, 16.0),
        "UpperArm_R": (88.0, 6.0, 10.0),
        "LowerArm_R": (12.0, 0.0, 8.0),
        "Thigh_L": (18.0, -5.0, 6.0),
        "Shin_L": (-26.0, 0.0, 0.0),
        "Foot_L": (8.0, 0.0, 0.0),
        "Thigh_R": (-10.0, 5.0, -6.0),
        "Shin_R": (-14.0, 0.0, 0.0),
        "Foot_R": (10.0, 0.0, 0.0),
    }
    cast_keys = [
        (1, (0.0, 0.0, -0.008), _ready_stance(0.0)),
        (18, (0.0, -0.02, -0.015), cast_charge),
        (30, (0.0, -0.02, 0.008), cast_charge),
        (41, (0.0, 0.08, -0.025), cast_release),
        (58, (0.0, 0.0, -0.008), _ready_stance(0.0)),
    ]
    _build_action(arm_obj, "cast", cast_keys, fps=60)

    # 6. hit (0.42 s = frames 1..26)
    hit_recoil = {
        "Hips": (6.0, 0.0, -5.0),
        "Spine": (8.0, 0.0, -6.0),
        "Chest": (8.0, 0.0, -5.0),
        "Head": (10.0, 4.0, 6.0),
        "UpperArm_L": (-14.0, 12.0, -16.0),
        "LowerArm_L": (26.0, 0.0, 10.0),
        "UpperArm_R": (-14.0, -12.0, 16.0),
        "LowerArm_R": (26.0, 0.0, -10.0),
        "Thigh_L": (18.0, -4.0, 6.0),
        "Shin_L": (-28.0, 0.0, 0.0),
        "Foot_L": (10.0, 0.0, 0.0),
        "Thigh_R": (14.0, 4.0, -6.0),
        "Shin_R": (-24.0, 0.0, 0.0),
        "Foot_R": (10.0, 0.0, 0.0),
    }
    hit_keys = [
        (1, (0.0, 0.0, -0.008), _ready_stance(0.0)),
        (7, (0.0, -0.06, -0.022), hit_recoil),
        (15, (0.0, -0.03, -0.015), hit_recoil),
        (26, (0.0, 0.0, -0.008), _ready_stance(0.0)),
    ]
    _build_action(arm_obj, "hit", hit_keys, fps=60)

    # 7. death (0.85 s = frames 1..52, non-looping collapse cleanly onto ground Z >= 0.06)
    death_kneel = {
        "Hips": (-16.0, 0.0, 0.0),
        "Spine": (-16.0, 0.0, 0.0),
        "Chest": (-12.0, 0.0, 0.0),
        "Head": (-8.0, 6.0, 0.0),
        "UpperArm_L": (15.0, -18.0, 12.0),
        "LowerArm_L": (22.0, 0.0, 10.0),
        "UpperArm_R": (15.0, 18.0, -12.0),
        "LowerArm_R": (22.0, 0.0, -10.0),
        "Thigh_L": (55.0, -8.0, 10.0),
        "Shin_L": (-102.0, 0.0, 0.0),
        "Foot_L": (36.0, 0.0, 0.0),
        "Thigh_R": (55.0, 8.0, -10.0),
        "Shin_R": (-102.0, 0.0, 0.0),
        "Foot_R": (36.0, 0.0, 0.0),
    }
    death_fallen = {
        "Hips": (-82.0, 8.0, 4.0),
        "Spine": (-4.0, 0.0, 0.0),
        "Chest": (-2.0, 0.0, 0.0),
        "Head": (8.0, 14.0, -10.0),
        "UpperArm_L": (-18.0, -12.0, -12.0),
        "LowerArm_L": (14.0, 0.0, 10.0),
        "UpperArm_R": (-18.0, 12.0, 12.0),
        "LowerArm_R": (14.0, 0.0, -10.0),
        "Thigh_L": (-6.0, -6.0, 8.0),
        "Shin_L": (-12.0, 0.0, 0.0),
        "Foot_L": (-16.0, 0.0, 0.0),
        "Thigh_R": (-8.0, 6.0, -8.0),
        "Shin_R": (-14.0, 0.0, 0.0),
        "Foot_R": (-16.0, 0.0, 0.0),
    }
    death_keys = [
        (1, (0.0, 0.0, -0.008), _ready_stance(0.0)),
        (16, (0.0, -0.03, -0.22), death_kneel),
        (38, (0.0, -0.18, -0.44), death_fallen),
        (52, (0.0, -0.18, -0.45), death_fallen),
    ]
    _build_action(arm_obj, "death", death_keys, fps=60)
