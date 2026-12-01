"""Round 6 Hero-Exclusive Animations Builder (9 Actions on 41-Bone KayKit Rig).

Generates `godot_project/assets/anims_round6/r6_hero_exclusive_anims.glb` containing
9 distinct, grounded, non-destructive hero animations for Windbell Hamlet:
  - aren_attack  : 1H sword 2-hit combo slash (UAL1 Sword_Attack + KayKit horizontal slash)
  - aren_skill   : Gale Triple Whirlwind Slash + aerial leap finisher (UAL1 + KayKit spin/jump)
  - aren_victory : Sword arc flourish into proud horizontal chest salute hold
  - baron_attack : Heavy overhead battleaxe cleave with weighty follow-through inertia
  - baron_skill  : Iron Guard Quake (leap ground slam -> instant left-shield defensive stance)
  - baron_victory: Raised battleaxe & round shield warcry cheer hold
  - lina_attack  : Graceful staff sweep & arcane bolt release (mirrored UAL1 Spell_Simple + KayKit)
  - lina_skill   : Starlight Heal (two-handed raised staff prayer + gentle orb-gathering sway)
  - lina_victory : Cheerful upright staff hold & lighthearted left-hand wave hold

Source Priority (100% CC0):
  1. Quaternius Universal Animation Library [Standard] (UAL1_Standard.glb, CC0 1.0)
     Retargeted in world space via M_dst_pose = (M_src_pose @ M_src_rest^-1) @ B_dst_rest
     with optional sagittal X-mirroring and hero-height hips scaling + mesh ground clamping.
  2. KayKit Character Animations 1.1 (Rig_Medium & Rig_Large CombatMelee/CombatRanged/Simulation, CC0 1.0)
  3. Procedural Blender Python world-space pose layers & smooth SLERP transitions.

Usage:
  E:/Blender/blender-5.2.1-windows-x64/blender.exe --background --python \
    tools/blender/round6_anims/build_r6_hero_anims.py
"""

from __future__ import annotations

import json
import math
import os
import sys
import time
from typing import Any, Callable, Dict, List, Optional, Tuple

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(THIS_DIR, "..", "..", ".."))

OUT_GLB = os.path.join(
    PROJECT_ROOT, "godot_project", "assets", "anims_round6", "r6_hero_exclusive_anims.glb"
)
METRICS_JSON = os.path.join(
    PROJECT_ROOT, "scratch", "round6_anim_audit", "r6_build_metrics.json"
)

UAL1_GLB = os.path.join(
    PROJECT_ROOT,
    "third_party_packs",
    "quaternius",
    "extracted",
    "universal-animation-library",
    "Universal Animation Library[Standard]",
    "Unreal-Godot",
    "UAL1_Standard.glb",
)

KAYKIT_ANIM_DIR = os.path.join(
    PROJECT_ROOT,
    "third_party_packs",
    "itch_free_kaykit",
    "extracted",
    "kaykit-character-animations",
    "KayKit_Character_Animations_1.1",
    "Animations",
    "gltf",
)
KAYKIT_MED_MELEE = os.path.join(KAYKIT_ANIM_DIR, "Rig_Medium", "Rig_Medium_CombatMelee.glb")
KAYKIT_MED_RANGED = os.path.join(KAYKIT_ANIM_DIR, "Rig_Medium", "Rig_Medium_CombatRanged.glb")
KAYKIT_MED_SIM = os.path.join(KAYKIT_ANIM_DIR, "Rig_Medium", "Rig_Medium_Simulation.glb")
KAYKIT_LRG_MELEE = os.path.join(KAYKIT_ANIM_DIR, "Rig_Large", "Rig_Large_CombatMelee.glb")
KAYKIT_LRG_SIM = os.path.join(KAYKIT_ANIM_DIR, "Rig_Large", "Rig_Large_Simulation.glb")

KAYKIT_KNIGHT_GLB = os.path.join(
    PROJECT_ROOT,
    "third_party_packs",
    "kaykit",
    "extracted",
    "KayKit-Character-Pack-Adventures-1.0",
    "KayKit-Character-Pack-Adventures-1.0-main",
    "addons",
    "kaykit_character_pack_adventures",
    "Characters",
    "gltf",
    "Knight.glb",
)

HERO_GLBS = {
    "aren": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_aren_ai.glb"),
    "baron": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_baron_ai.glb"),
    "lina": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_lina_ai.glb"),
}

FPS = 60

FK_DEFORM_BONES = [
    "hips",
    "spine",
    "chest",
    "head",
    "upperarm.l",
    "lowerarm.l",
    "wrist.l",
    "hand.l",
    "upperarm.r",
    "lowerarm.r",
    "wrist.r",
    "hand.r",
    "upperleg.l",
    "lowerleg.l",
    "foot.l",
    "toes.l",
    "upperleg.r",
    "lowerleg.r",
    "foot.r",
    "toes.r",
]
ANIM_BONES = FK_DEFORM_BONES + ["handslot.l", "handslot.r"]

BONE_PARENTS: Dict[str, Optional[str]] = {
    "hips": None,
    "spine": "hips",
    "chest": "spine",
    "head": "chest",
    "upperarm.l": "chest",
    "lowerarm.l": "upperarm.l",
    "wrist.l": "lowerarm.l",
    "hand.l": "wrist.l",
    "handslot.l": "hand.l",
    "upperarm.r": "chest",
    "lowerarm.r": "upperarm.r",
    "wrist.r": "lowerarm.r",
    "hand.r": "wrist.r",
    "handslot.r": "hand.r",
    "upperleg.l": "hips",
    "lowerleg.l": "upperleg.l",
    "foot.l": "lowerleg.l",
    "toes.l": "foot.l",
    "upperleg.r": "hips",
    "lowerleg.r": "upperleg.r",
    "foot.r": "lowerleg.r",
    "toes.r": "foot.r",
}

BONE_CHILDREN: Dict[str, List[str]] = {bn: [] for bn in ANIM_BONES}
for _bn, _par in BONE_PARENTS.items():
    if _par is not None:
        BONE_CHILDREN[_par].append(_bn)

UAL1_TO_KAYKIT: Dict[str, str] = {
    "hips": "pelvis",
    "spine": "spine_02",
    "chest": "spine_03",
    "head": "Head",
    "upperarm.l": "upperarm_l",
    "lowerarm.l": "lowerarm_l",
    "wrist.l": "lowerarm_l",
    "hand.l": "hand_l",
    "handslot.l": "hand_l",
    "upperarm.r": "upperarm_r",
    "lowerarm.r": "lowerarm_r",
    "wrist.r": "lowerarm_r",
    "hand.r": "hand_r",
    "handslot.r": "hand_r",
    "upperleg.l": "thigh_l",
    "lowerleg.l": "calf_l",
    "foot.l": "foot_l",
    "toes.l": "ball_l",
    "upperleg.r": "thigh_r",
    "lowerleg.r": "calf_r",
    "foot.r": "foot_r",
    "toes.r": "ball_r",
}

MIRROR_X_MAT = Matrix.Diagonal((-1.0, 1.0, 1.0))


def _swap_lr_name(name: str) -> str:
    if name.endswith("_l"):
        return name[:-2] + "_r"
    if name.endswith("_r"):
        return name[:-2] + "_l"
    if name.endswith(".l"):
        return name[:-2] + ".r"
    if name.endswith(".r"):
        return name[:-2] + ".l"
    return name


def _smoothstep(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def _ease_out(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 1.0 - (1.0 - t) ** 3


def _ease_in(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t ** 2.4


def _import_glb_clean(filepath: str) -> List[bpy.types.Object]:
    pre = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=filepath, disable_bone_shape=True)
    return [o for o in bpy.data.objects if o not in pre]


def _set_action(arm: bpy.types.Object, act: bpy.types.Action) -> None:
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
        arm.animation_data.action_slot = act.slots[0]


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def _load_canonical_rest_matrices() -> Tuple[Dict[str, Matrix], float]:
    """Load Knight.glb 41-bone T-pose rest matrices (3x3 world) and Knight hips Z."""
    _clear_scene()
    objs = _import_glb_clean(KAYKIT_KNIGHT_GLB)
    arm = next(o for o in objs if o.type == "ARMATURE")
    rest_mats = {bn: arm.data.bones[bn].matrix_local.to_3x3().copy() for bn in ANIM_BONES}
    knight_hips_z = float(arm.data.bones["hips"].head_local.z)
    return rest_mats, knight_hips_z


def _measure_hero_hips_and_idle() -> Tuple[Dict[str, float], List[Dict[str, Any]]]:
    """Measure exact hero hips rest Z and extract Knight Idle pose frames."""
    hero_hips_z: Dict[str, float] = {}
    for cid, glb in HERO_GLBS.items():
        _clear_scene()
        objs = _import_glb_clean(glb)
        arm = next(o for o in objs if o.type == "ARMATURE")
        hero_hips_z[cid] = float(arm.data.bones["hips"].head_local.z)
    return hero_hips_z, []


def _extract_kaykit_clips_batch(
    glb_path: str,
    clip_specs: List[Tuple[str, str, bool]],
    dst_rest_mats: Dict[str, Matrix],
) -> Dict[str, List[Dict[str, Any]]]:
    """Import a KayKit GLB once and sample all requested clips into normalized PoseFrames."""
    _clear_scene()
    objs = _import_glb_clean(glb_path)
    arm = next(o for o in objs if o.type == "ARMATURE")
    if arm.animation_data:
        arm.animation_data.use_nla = False
        for tr in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(tr)

    src_hips_rest = arm.data.bones["hips"].head_local.copy()
    src_hips_z = max(0.1, float(src_hips_rest.z))
    src_rest = {
        bn: arm.data.bones[bn].matrix_local.to_3x3().copy()
        for bn in ANIM_BONES
        if bn in arm.data.bones
    }

    out: Dict[str, List[Dict[str, Any]]] = {}
    for key, clip_name, mirror_x in clip_specs:
        act = bpy.data.actions.get(clip_name)
        if act is None:
            raise RuntimeError(f"KayKit clip '{clip_name}' not found in {glb_path}")
        _set_action(arm, act)
        f0 = int(round(act.frame_range[0]))
        f1 = max(f0 + 1, int(round(act.frame_range[1])))

        frames: List[Dict[str, Any]] = []
        for fr in range(f0, f1 + 1):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()
            hp = (arm.matrix_world @ arm.pose.bones["hips"].head) - src_hips_rest
            if mirror_x:
                hp = Vector((-hp.x, hp.y, hp.z))
            hips_norm = hp / src_hips_z

            rot_world: Dict[str, Matrix] = {}
            for dst_bn in ANIM_BONES:
                src_bn = _swap_lr_name(dst_bn) if mirror_x else dst_bn
                if src_bn not in arm.pose.bones and src_bn.startswith("wrist."):
                    src_bn = src_bn.replace("wrist.", "lowerarm.")
                if src_bn not in arm.pose.bones and src_bn.startswith("handslot."):
                    src_bn = src_bn.replace("handslot.", "hand.")
                m_pose = (arm.matrix_world @ arm.pose.bones[src_bn].matrix).to_3x3()
                m_rest = src_rest[src_bn]
                m_delta = m_pose @ m_rest.inverted()
                if mirror_x:
                    m_delta = MIRROR_X_MAT @ m_delta @ MIRROR_X_MAT
                rot_world[dst_bn] = (m_delta @ dst_rest_mats[dst_bn]).copy()

            frames.append({"hips_norm": hips_norm, "rot_world": rot_world})
        out[key] = frames
    return out


def _extract_ual1_clips_batch(
    clip_specs: List[Tuple[str, str, bool]],
    dst_rest_mats: Dict[str, Matrix],
) -> Dict[str, List[Dict[str, Any]]]:
    """Import UAL1_Standard.glb once and retarget requested clips into KayKit PoseFrames."""
    _clear_scene()
    objs = _import_glb_clean(UAL1_GLB)
    arm = next(o for o in objs if o.type == "ARMATURE")
    if arm.animation_data:
        arm.animation_data.use_nla = False
        for tr in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(tr)

    src_hips_rest = arm.data.bones["pelvis"].head_local.copy()
    src_hips_z = max(0.1, float(src_hips_rest.z))
    src_rest = {b.name: b.matrix_local.to_3x3().copy() for b in arm.data.bones}

    out: Dict[str, List[Dict[str, Any]]] = {}
    for key, clip_name, mirror_x in clip_specs:
        act = bpy.data.actions.get(clip_name)
        if act is None:
            raise RuntimeError(f"UAL1 clip '{clip_name}' not found in {UAL1_GLB}")
        _set_action(arm, act)
        f0 = int(round(act.frame_range[0]))
        f1 = max(f0 + 1, int(round(act.frame_range[1])))

        frames: List[Dict[str, Any]] = []
        for fr in range(f0, f1 + 1):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()
            hp = (arm.matrix_world @ arm.pose.bones["pelvis"].head) - src_hips_rest
            if mirror_x:
                hp = Vector((-hp.x, hp.y, hp.z))
            hips_norm = hp / src_hips_z

            rot_world: Dict[str, Matrix] = {}
            for dst_bn in ANIM_BONES:
                src_bn = UAL1_TO_KAYKIT[dst_bn]
                if mirror_x:
                    src_bn = _swap_lr_name(src_bn)
                m_pose = (arm.matrix_world @ arm.pose.bones[src_bn].matrix).to_3x3()
                m_rest = src_rest[src_bn]
                m_delta = m_pose @ m_rest.inverted()
                if mirror_x:
                    m_delta = MIRROR_X_MAT @ m_delta @ MIRROR_X_MAT
                rot_world[dst_bn] = (m_delta @ dst_rest_mats[dst_bn]).copy()

            frames.append({"hips_norm": hips_norm, "rot_world": rot_world})
        out[key] = frames
    return out


def _sample_clip(frames: List[Dict[str, Any]], u: float) -> Dict[str, Any]:
    """Sample a PoseFrame list at normalized time u in [0, 1] with smooth SLERP."""
    u = max(0.0, min(1.0, u))
    n = len(frames)
    if n == 1:
        return {
            "hips_norm": frames[0]["hips_norm"].copy(),
            "rot_world": {k: v.copy() for k, v in frames[0]["rot_world"].items()},
        }
    f_pos = u * (n - 1)
    i0 = int(math.floor(f_pos))
    i1 = min(n - 1, i0 + 1)
    a = f_pos - i0
    return _blend_poses(frames[i0], frames[i1], a)


def _clone_pose(pose: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "hips_norm": pose["hips_norm"].copy(),
        "rot_world": {k: v.copy() for k, v in pose["rot_world"].items()},
    }


def _blend_poses(p0: Dict[str, Any], p1: Dict[str, Any], t: float) -> Dict[str, Any]:
    t = max(0.0, min(1.0, t))
    hips_norm = p0["hips_norm"].lerp(p1["hips_norm"], t)
    rot_world: Dict[str, Matrix] = {}
    for bn in ANIM_BONES:
        q0 = p0["rot_world"][bn].to_quaternion()
        q1 = p1["rot_world"][bn].to_quaternion()
        rot_world[bn] = q0.slerp(q1, t).to_matrix()
    return {"hips_norm": hips_norm, "rot_world": rot_world}


def _rotate_chain_world(
    pose: Dict[str, Any],
    root_bone: str,
    rx_deg: float = 0.0,
    ry_deg: float = 0.0,
    rz_deg: float = 0.0,
    include_children: bool = True,
) -> None:
    """Apply world-space Euler (X=pitch toward +Y/-Y, Y=roll, Z=yaw) to root_bone (+ descendants).

    Convention in Blender (character faces -Y, left = +X, right = -X, up = +Z):
      - +rx_deg tilts upper body BACK (+Y) or swings downward-pointing limbs BACK; -rx_deg pitches FORWARD (-Y)
      - +rz_deg turns LEFT (CCW around +Z from top)
      - +ry_deg rolls RIGHT shoulder down / tilts right
    """
    delta_m = Euler(
        (math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "XYZ"
    ).to_matrix()
    stack = [root_bone]
    while stack:
        cur = stack.pop()
        pose["rot_world"][cur] = delta_m @ pose["rot_world"][cur]
        if include_children:
            stack.extend(BONE_CHILDREN.get(cur, []))


def _reaim_bone_chain_world(
    pose: Dict[str, Any],
    root_bone: str,
    rx_deg: float,
    ry_deg: float,
    rz_deg: float,
    dst_rest_mats: Dict[str, Matrix],
) -> None:
    """Set bone chain from rest pose using clean world Euler rotation on root_bone."""
    delta_m = Euler(
        (math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "XYZ"
    ).to_matrix()
    pose["rot_world"][root_bone] = delta_m @ dst_rest_mats[root_bone]


def _set_limb_aim_world(
    pose: Dict[str, Any],
    bone_name: str,
    aim_dir: Vector,
    up_hint: Vector = Vector((0.0, 0.0, 1.0)),
    twist_deg: float = 0.0,
    propagate_children: bool = False,
) -> None:
    """Orient a bone's world +Y axis along `aim_dir` with bone +Z aligned toward `up_hint`."""
    y_ax = aim_dir.normalized()
    # Orthonormalize up_hint into Z, compute X = Y x Z
    z_proj = up_hint - y_ax * up_hint.dot(y_ax)
    if z_proj.length < 1e-4:
        fallback = Vector((0.0, -1.0, 0.0)) if abs(y_ax.y) < 0.9 else Vector((1.0, 0.0, 0.0))
        z_proj = fallback - y_ax * fallback.dot(y_ax)
    z_ax = z_proj.normalized()
    x_ax = y_ax.cross(z_ax).normalized()
    z_ax = x_ax.cross(y_ax).normalized()

    new_m = Matrix((x_ax, y_ax, z_ax)).transposed()
    if abs(twist_deg) > 1e-4:
        twist_m = Matrix.Rotation(math.radians(twist_deg), 3, y_ax)
        new_m = twist_m @ new_m

    old_m = pose["rot_world"][bone_name]
    delta_m = new_m @ old_m.inverted()
    pose["rot_world"][bone_name] = new_m
    if propagate_children:
        stack = list(BONE_CHILDREN.get(bone_name, []))
        while stack:
            ch = stack.pop()
            pose["rot_world"][ch] = delta_m @ pose["rot_world"][ch]
            stack.extend(BONE_CHILDREN.get(ch, []))


def _set_arm_pose_world(
    pose: Dict[str, Any],
    side: str,
    upper_dir: Vector,
    lower_dir: Vector,
    up_hint_upper: Vector = Vector((0.0, 0.0, 1.0)),
    up_hint_lower: Vector = Vector((0.0, 0.0, 1.0)),
    hand_twist_deg: float = 0.0,
    handslot_pitch_deg: float = 0.0,
    handslot_roll_deg: float = 0.0,
    handslot_yaw_deg: float = 0.0,
    dst_rest_mats: Optional[Dict[str, Matrix]] = None,
) -> None:
    """Explicitly aim upperarm -> lowerarm -> wrist/hand -> handslot in character world space."""
    _set_limb_aim_world(pose, f"upperarm.{side}", upper_dir, up_hint=up_hint_upper, propagate_children=False)
    _set_limb_aim_world(pose, f"lowerarm.{side}", lower_dir, up_hint=up_hint_lower, propagate_children=False)
    _set_limb_aim_world(pose, f"wrist.{side}", lower_dir, up_hint=up_hint_lower, propagate_children=False)
    _set_limb_aim_world(
        pose, f"hand.{side}", lower_dir, up_hint=up_hint_lower, twist_deg=hand_twist_deg, propagate_children=False
    )
    if dst_rest_mats is not None:
        # Preserve Knight.glb hand->handslot 90deg forward grip relationship + custom grip tilt
        hand_delta = pose["rot_world"][f"hand.{side}"] @ dst_rest_mats[f"hand.{side}"].inverted()
        extra = Euler(
            (math.radians(handslot_pitch_deg), math.radians(handslot_roll_deg), math.radians(handslot_yaw_deg)),
            "XYZ",
        ).to_matrix()
        pose["rot_world"][f"handslot.{side}"] = hand_delta @ dst_rest_mats[f"handslot.{side}"] @ extra


# Weapon local axes measured directly on v3_*_ai.glb handslot bone frames
_SWORD_LOCAL_TIP = Vector((0.0, 1.0, 0.0))       # 1H_Sword.001 pommel -> tip (+boneY)
_SWORD_LOCAL_FLAT = Vector((0.0, 0.0, 1.0))      # 1H_Sword.001 blade flat normal (+boneZ)
_AXE_LOCAL_HEAD = Vector((0.0, 1.0, 0.0))        # Baron_1H_Axe handle -> head (+boneY)
_AXE_LOCAL_EDGE = Vector((-1.0, 0.0, 0.0))       # Baron_1H_Axe primary wide blade edge (-boneX)
_SHIELD_LOCAL_FRONT = Vector((0.0, 0.0, 1.0))    # Baron_Round_Shield painted front face (+boneZ)
_SHIELD_LOCAL_UP = Vector((1.0, 0.0, 0.0))       # Baron_Round_Shield upright edge (+boneX)
_STAFF_LOCAL_ORB = Vector((-0.8290, 0.5592, 0.0)).normalized()  # Lina_Staff grip -> crystal orb
_STAFF_LOCAL_SIDE = Vector((0.0, 0.0, 1.0))      # Lina_Staff lateral wing axis (+boneZ)


def _aim_handslot_by_local_basis(
    pose: Dict[str, Any],
    bone_name: str,
    local_primary: Vector,
    local_secondary: Vector,
    world_primary: Vector,
    world_secondary: Vector,
) -> None:
    """Solve exact SO(3) rotation for a handslot so two weapon-local axes match world target dirs."""
    u_l = local_primary.normalized()
    v_l = (local_secondary - u_l * local_secondary.dot(u_l))
    if v_l.length < 1e-4:
        fallback = Vector((0.0, 0.0, 1.0)) if abs(u_l.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        v_l = fallback - u_l * fallback.dot(u_l)
    v_l.normalize()
    w_l = u_l.cross(v_l).normalized()

    u_w = world_primary.normalized()
    v_w = (world_secondary - u_w * world_secondary.dot(u_w))
    if v_w.length < 1e-4:
        fallback_w = Vector((0.0, 0.0, 1.0)) if abs(u_w.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        v_w = fallback_w - u_w * fallback_w.dot(u_w)
    v_w.normalize()
    w_w = u_w.cross(v_w).normalized()

    m_local = Matrix((u_l, v_l, w_l)).transposed()
    m_world = Matrix((u_w, v_w, w_w)).transposed()
    pose["rot_world"][bone_name] = m_world @ m_local.transposed()


def _aim_handslot_sword(pose: Dict[str, Any], blade_dir: Vector, flat_normal_hint: Vector = Vector((0.0, 0.0, 1.0))) -> None:
    """Aim Aren's 1H_Sword blade tip (`+boneY`) and blade flat face (`+boneZ`) in world space."""
    _aim_handslot_by_local_basis(pose, "handslot.r", _SWORD_LOCAL_TIP, _SWORD_LOCAL_FLAT, blade_dir, flat_normal_hint)


def _aim_handslot_axe(pose: Dict[str, Any], handle_dir: Vector, edge_dir_hint: Vector) -> None:
    """Aim Baron's Baron_1H_Axe handle (`+boneY`) and cutting blade edge (`-boneX`) in world space."""
    _aim_handslot_by_local_basis(pose, "handslot.r", _AXE_LOCAL_HEAD, _AXE_LOCAL_EDGE, handle_dir, edge_dir_hint)


def _aim_handslot_shield_face(pose: Dict[str, Any], face_normal_dir: Vector, up_hint: Vector = Vector((0.0, 0.0, 1.0))) -> None:
    """Aim Baron_Round_Shield's painted outer front face (`+boneZ`) and top edge (`+boneX`) in world space."""
    _aim_handslot_by_local_basis(pose, "handslot.l", _SHIELD_LOCAL_FRONT, _SHIELD_LOCAL_UP, face_normal_dir, up_hint)


def _aim_handslot_staff_orb(pose: Dict[str, Any], orb_dir: Vector, side_hint: Vector = Vector((-1.0, 0.0, 0.0))) -> None:
    """Aim Lina_Staff's crystal orb tip (`(-0.829, 0.559, 0)` local) exactly along `orb_dir` in world space."""
    _aim_handslot_by_local_basis(pose, "handslot.r", _STAFF_LOCAL_ORB, _STAFF_LOCAL_SIDE, orb_dir, side_hint)


# ---------------------------------------------------------------------------
# 9 Hero-Exclusive Animation Sequences (all @ 60 FPS)
# ---------------------------------------------------------------------------

def build_aren_attack(clips: Dict[str, List[Dict[str, Any]]], dst_rest: Dict[str, Matrix]) -> Tuple[List[Dict[str, Any]], List[float], Dict[str, Any]]:
    """aren_attack: 1H Sword 2-hit combo (UAL1 Sword_Attack diagonal slash + KayKit horizontal reverse slash)."""
    idle0 = clips["kaykit_idle"][0]
    ual_atk = clips["ual_sword_atk"]
    kk_horiz = clips["kk_1h_horiz"]
    kk_diag = clips["kk_1h_diag"]

    # Trim UAL1 Sword_Attack to the active windup->diagonal-slash window [0.10 .. 0.62]
    n_frames = 66  # 1.10s @ 60fps
    seq: List[Dict[str, Any]] = []
    jump_lifts: List[float] = []

    for i in range(n_frames):
        fr = i
        if fr <= 6:
            # Blend smoothly from idle -> UAL1 sword windup start
            t = _smoothstep(fr / 6.0)
            p_target = _sample_clip(ual_atk, 0.14)
            p = _blend_poses(idle0, p_target, t)
        elif fr <= 22:
            # Windup -> Hit 1 Diagonal Slash (peak contact around fr=18, 0.30s)
            t = (fr - 6) / 16.0
            u = 0.14 + (0.54 - 0.14) * _ease_in(min(1.0, t * 1.15))
            p = _sample_clip(ual_atk, u)
            # Crisp 1H sword forward lunge & ensure blade clears body cleanly
            _rotate_chain_world(p, "upperarm.r", rx_deg=-6.0, ry_deg=0.0, rz_deg=8.0 * _smoothstep(t))
        elif fr <= 42:
            # Hit 2 Horizontal Reverse Sweep (KayKit footwork/torso + explicit forward-across horizontal blade arc)
            t = (fr - 22) / 20.0
            u_kk = 0.25 + 0.55 * t
            p_kk = _sample_clip(kk_horiz, u_kk)
            arc_s = _smoothstep(min(1.0, max(0.0, (fr - 25) / 17.0)))
            # Sweep horizontally from low-left (-42 deg) across center-front (+12 deg @ fr=34) to wide-right (+68 deg)
            theta = math.radians(-42.0 + 110.0 * arc_s)
            fwd_sweep = Vector((-math.sin(theta), -math.cos(theta), 0.04 * (2.0 * arc_s - 1.0))).normalized()
            blade_sweep = Vector((-math.sin(theta + 0.22), -math.cos(theta + 0.22), 0.08 * arc_s)).normalized()
            _rotate_chain_world(p_kk, "chest", rz_deg=-18.0 + 34.0 * (1.0 - arc_s), include_children=True)
            _rotate_chain_world(p_kk, "head", rz_deg=12.0 - 20.0 * (1.0 - arc_s), include_children=True)
            _set_arm_pose_world(
                p_kk, "r",
                upper_dir=Vector((-0.55 * arc_s + 0.25 * (1.0 - arc_s), -0.86, -0.10)).normalized(),
                lower_dir=fwd_sweep,
                up_hint_upper=Vector((0.0, 0.0, 1.0)),
                up_hint_lower=Vector((0.0, 0.0, 1.0)),
                dst_rest_mats=dst_rest,
            )
            _aim_handslot_sword(p_kk, blade_dir=blade_sweep, flat_normal_hint=Vector((0.0, 0.0, 1.0)))
            p_kk["hips_norm"].y -= 0.14 * math.sin(math.pi * t)
            if t < 0.25:
                p = _blend_poses(_sample_clip(ual_atk, 0.54), p_kk, _smoothstep(t / 0.25))
            else:
                p = p_kk
        else:
            # Smooth recovery back to idle combat stance
            t = _smoothstep((fr - 42) / float(n_frames - 1 - 42))
            p_end_slash = _sample_clip(kk_horiz, 0.80)
            _set_arm_pose_world(
                p_end_slash, "r",
                upper_dir=Vector((-0.60, -0.78, -0.15)),
                lower_dir=Vector((-0.88, -0.45, 0.10)),
                dst_rest_mats=dst_rest,
            )
            _aim_handslot_sword(
                p_end_slash,
                blade_dir=Vector((-0.94, -0.32, 0.10)).normalized(),
                flat_normal_hint=Vector((0.0, 0.0, 1.0)),
            )
            p = _blend_poses(p_end_slash, idle0, t)

        # Keep feet planted, remove unwanted backward UAL1 drift
        p["hips_norm"].y = min(p["hips_norm"].y, 0.04)
        seq.append(p)
        jump_lifts.append(0.0)

    meta = {
        "duration_sec": round((n_frames - 1) / FPS, 3),
        "frames": n_frames,
        "hit_times_sec": [round(18 / FPS, 3), round(34 / FPS, 3)],
        "sources": [
            "UAL1_Standard.glb::Sword_Attack (windup + diagonal slash 1)",
            "Rig_Medium_CombatMelee.glb::Melee_1H_Attack_Slice_Horizontal (horizontal slash 2)",
        ],
    }
    return seq, jump_lifts, meta


def build_aren_skill(clips: Dict[str, List[Dict[str, Any]]], dst_rest: Dict[str, Matrix]) -> Tuple[List[Dict[str, Any]], List[float], Dict[str, Any]]:
    """aren_skill: 烈风斩 — Gale Triple Whirlwind Slash + Aerial Leap Cleave Finisher."""
    idle0 = clips["kaykit_idle"][0]
    ual_atk = clips["ual_sword_atk"]
    ual_jstart = clips["ual_jump_start"]
    ual_jland = clips["ual_jump_land"]
    kk_jump_chop = clips["kk_1h_jump_chop"]
    kk_horiz = clips["kk_1h_horiz"]

    def _gale_impact_pose() -> Dict[str, Any]:
        p_hit = _clone_pose(_sample_clip(kk_jump_chop, 0.85))
        _reaim_bone_chain_world(p_hit, "hips", rx_deg=-10.0, ry_deg=0.0, rz_deg=14.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p_hit, "chest", rx_deg=-12.0, ry_deg=0.0, rz_deg=16.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p_hit, "head", rx_deg=18.0, ry_deg=0.0, rz_deg=-14.0, dst_rest_mats=dst_rest)
        _set_arm_pose_world(
            p_hit, "r",
            upper_dir=Vector((-0.28, -0.84, -0.46)),
            lower_dir=Vector((0.06, -0.95, -0.30)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_sword(p_hit, blade_dir=Vector((0.12, -0.89, -0.44)), flat_normal_hint=Vector((-1.0, 0.0, 0.0)))
        _set_arm_pose_world(
            p_hit, "l",
            upper_dir=Vector((0.76, 0.45, -0.46)),
            lower_dir=Vector((0.68, 0.56, -0.48)),
            dst_rest_mats=dst_rest,
        )
        p_hit["hips_norm"].y = -0.15
        return p_hit

    def _land_recover_pose() -> Dict[str, Any]:
        p_land = _clone_pose(_sample_clip(ual_jland, 0.48))
        _set_arm_pose_world(
            p_land, "r",
            upper_dir=Vector((-0.55, -0.74, -0.38)),
            lower_dir=Vector((-0.44, -0.86, -0.25)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_sword(p_land, blade_dir=Vector((-0.40, -0.88, -0.25)), flat_normal_hint=Vector((-0.8, 0.2, 0.5)))
        p_land["hips_norm"].y = -0.06
        return p_land

    p_gale_hit = _gale_impact_pose()
    p_land_pose = _land_recover_pose()

    n_frames = 82  # 1.35s @ 60fps
    seq: List[Dict[str, Any]] = []
    jump_lifts: List[float] = []

    for fr in range(n_frames):
        lift_z = 0.0
        if fr <= 8:
            # Coiled windup from idle
            t = _smoothstep(fr / 8.0)
            p_coil = _sample_clip(ual_atk, 0.16)
            _rotate_chain_world(p_coil, "hips", rz_deg=-35.0, include_children=True)
            _rotate_chain_world(p_coil, "head", rz_deg=25.0, include_children=True)
            p = _blend_poses(idle0, p_coil, t)
        elif fr <= 40:
            # Fast whirlwind spin slashes (0 -> 720 deg around +Z, horizontal blade extended)
            t = (fr - 8) / 32.0
            base_slash = _sample_clip(kk_horiz, 0.25 + 0.45 * ((t * 2.0) % 1.0))
            p = _clone_pose(base_slash)
            _set_arm_pose_world(
                p, "r",
                upper_dir=Vector((-0.82, -0.55, 0.05)),
                lower_dir=Vector((-0.42, -0.90, 0.08)),
                up_hint_upper=Vector((0.0, 0.0, 1.0)),
                up_hint_lower=Vector((0.0, 0.0, 1.0)),
                dst_rest_mats=dst_rest,
            )
            _aim_handslot_sword(
                p,
                blade_dir=Vector((-0.55, -0.83, 0.06)).normalized(),
                flat_normal_hint=Vector((0.0, 0.0, 1.0)),
            )
            _set_arm_pose_world(
                p, "l",
                upper_dir=Vector((0.75, 0.45, -0.25)),
                lower_dir=Vector((0.55, -0.35, 0.40)),
                dst_rest_mats=dst_rest,
            )
            spin_deg = -35.0 + 755.0 * _smoothstep(t)
            _rotate_chain_world(p, "hips", rz_deg=spin_deg, include_children=True)
            p["hips_norm"].y = -0.18 * math.sin(math.pi * t)
        elif fr <= 55:
            # Aerial Leap -> Overhead Gale Cleave Descent (peak @ fr=48, landed by fr=55!)
            t_air = (fr - 41) / 14.0
            if t_air < 0.58:
                u = t_air / 0.58
                p_leap = _sample_clip(ual_jstart, 0.30 + 0.25 * u)
                p_chop = _sample_clip(kk_jump_chop, 0.35 + 0.20 * u)
                p = _blend_poses(p_leap, p_chop, 0.65)
                _set_arm_pose_world(
                    p, "r",
                    upper_dir=Vector((-0.35, 0.15, 0.92)),
                    lower_dir=Vector((-0.12, 0.18, 0.97)),
                    up_hint_upper=Vector((0.0, -1.0, 0.0)),
                    up_hint_lower=Vector((0.0, -1.0, 0.0)),
                    dst_rest_mats=dst_rest,
                )
                _aim_handslot_sword(p, blade_dir=Vector((0.0, 0.35, 0.94)), flat_normal_hint=Vector((-1.0, 0.0, 0.0)))
            else:
                u = (t_air - 0.58) / 0.42
                p_mid_swing = _clone_pose(_sample_clip(kk_jump_chop, 0.65))
                _set_arm_pose_world(
                    p_mid_swing, "r",
                    upper_dir=Vector((-0.35, 0.15, 0.92)),
                    lower_dir=Vector((-0.12, 0.18, 0.97)),
                    dst_rest_mats=dst_rest,
                )
                _aim_handslot_sword(p_mid_swing, blade_dir=Vector((0.0, 0.35, 0.94)), flat_normal_hint=Vector((-1.0, 0.0, 0.0)))
                p = _blend_poses(p_mid_swing, p_gale_hit, _ease_in(u))
            lift_z = 0.42 * math.sin(math.pi * t_air)
            p["hips_norm"].y = -0.20 * (1.0 - 0.3 * t_air)
        elif fr <= 59:
            # Grounded explosive Gale Cleave Impact (Hit 3 @ fr=56..57, minZ = 0.000m!)
            p = _clone_pose(p_gale_hit)
        elif fr <= 69:
            # Crisp landing absorb with sword held cleanly out-forward (clears legs!)
            t = _smoothstep((fr - 59) / 10.0)
            p = _blend_poses(p_gale_hit, p_land_pose, t)
        else:
            # Rise smoothly to idle ready stance
            t = _smoothstep((fr - 69) / float(n_frames - 1 - 69))
            p = _blend_poses(p_land_pose, idle0, t)

        seq.append(p)
        jump_lifts.append(lift_z)

    meta = {
        "duration_sec": round((n_frames - 1) / FPS, 3),
        "frames": n_frames,
        "hit_times_sec": [round(16 / FPS, 3), round(32 / FPS, 3), round(56 / FPS, 3)],
        "sources": [
            "UAL1_Standard.glb::Sword_Attack, Jump_Start, Jump_Land",
            "Rig_Medium_CombatMelee.glb::Melee_1H_Attack_Slice_Horizontal, Melee_1H_Attack_Jump_Chop",
            "Procedural Blender 720-deg whirlwind + grounded gale cleave impact",
        ],
    }
    return seq, jump_lifts, meta


def build_aren_victory(clips: Dict[str, List[Dict[str, Any]]], dst_rest: Dict[str, Matrix]) -> Tuple[List[Dict[str, Any]], List[float], Dict[str, Any]]:
    """aren_victory: Sword arc flourish -> proud single-hand chest-level salute hold (chin/face clear)."""
    idle0 = clips["kaykit_idle"][0]
    ual_sw_idle = clips["ual_sword_idle"]
    kk_horiz = clips["kk_1h_horiz"]

    def _salute_pose(breath: float = 0.0) -> Dict[str, Any]:
        p = _clone_pose(_sample_clip(ual_sw_idle, 0.25))
        # Upright confident heroic stance facing slightly 3/4 left, chin up
        _reaim_bone_chain_world(p, "hips", rx_deg=0.0, ry_deg=0.0, rz_deg=12.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "spine", rx_deg=2.0, ry_deg=0.0, rz_deg=10.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=5.0 + 1.5 * breath, ry_deg=0.0, rz_deg=8.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=-4.0 - 1.0 * breath, ry_deg=0.0, rz_deg=0.0, dst_rest_mats=dst_rest)
        # Grounded athletic legs
        _set_limb_aim_world(p, "upperleg.l", Vector((0.18, -0.06, -0.98)), up_hint=Vector((0.0, 1.0, 0.0)))
        _set_limb_aim_world(p, "lowerleg.l", Vector((0.10, 0.04, -0.99)), up_hint=Vector((0.0, 1.0, 0.0)))
        p["rot_world"]["foot.l"] = dst_rest["foot.l"].copy()
        p["rot_world"]["toes.l"] = dst_rest["toes.l"].copy()
        _set_limb_aim_world(p, "upperleg.r", Vector((-0.18, 0.06, -0.98)), up_hint=Vector((0.0, 1.0, 0.0)))
        _set_limb_aim_world(p, "lowerleg.r", Vector((-0.10, 0.12, -0.99)), up_hint=Vector((0.0, 1.0, 0.0)))
        p["rot_world"]["foot.r"] = dst_rest["foot.r"].copy()
        p["rot_world"]["toes.r"] = dst_rest["toes.r"].copy()
        # Left hand resting confidently near left hip
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.46, 0.18, -0.87)),
            lower_dir=Vector((-0.30, -0.35, -0.88)),
            dst_rest_mats=dst_rest,
        )
        # Right hand held cleanly out in front of right pectoral (upright-diagonal forward salute, 100% clear of chin!)
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.62, -0.45, -0.64 + 0.015 * breath)),
            lower_dir=Vector((-0.16, -0.82, 0.55 + 0.015 * breath)),
            up_hint_upper=Vector((0.0, 0.0, 1.0)),
            up_hint_lower=Vector((0.0, 0.0, 1.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_sword(
            p,
            blade_dir=Vector((-0.26, -0.58, 0.77 + 0.02 * breath)).normalized(),
            flat_normal_hint=Vector((-0.45, -0.82, 0.35)),
        )
        p["hips_norm"] = Vector((0.0, 0.0, 0.0))
        return p

    n_frames = 90  # 1.50s @ 60fps
    seq: List[Dict[str, Any]] = []
    jump_lifts: List[float] = []

    p_fl = _clone_pose(_sample_clip(kk_horiz, 0.22))
    _set_arm_pose_world(
        p_fl, "r",
        upper_dir=Vector((-0.78, -0.45, 0.42)),
        lower_dir=Vector((-0.52, -0.68, 0.52)),
        dst_rest_mats=dst_rest,
    )
    _aim_handslot_sword(
        p_fl,
        blade_dir=Vector((-0.48, -0.62, 0.62)).normalized(),
        flat_normal_hint=Vector((0.0, -0.50, 0.86)),
    )

    for fr in range(n_frames):
        if fr <= 18:
            t = _smoothstep(fr / 18.0)
            p = _blend_poses(idle0, p_fl, t)
        elif fr <= 42:
            t = _smoothstep((fr - 18) / 24.0)
            p = _blend_poses(p_fl, _salute_pose(0.0), t)
        else:
            t = (fr - 42) / float(n_frames - 1 - 42)
            breath = math.sin(2.0 * math.pi * t)
            p = _salute_pose(breath)

        seq.append(p)
        jump_lifts.append(0.0)

    meta = {
        "duration_sec": round((n_frames - 1) / FPS, 3),
        "frames": n_frames,
        "peak_pose_sec": round(45 / FPS, 3),
        "sources": [
            "UAL1_Standard.glb::Sword_Idle (base heroic stance)",
            "Rig_Medium_CombatMelee.glb::Melee_1H_Attack_Slice_Horizontal (flourish arc)",
            "Procedural Blender forward chest-level salute pose & breathing hold",
        ],
    }
    return seq, jump_lifts, meta


def build_baron_attack(clips: Dict[str, List[Dict[str, Any]]], dst_rest: Dict[str, Matrix]) -> Tuple[List[Dict[str, Any]], List[float], Dict[str, Any]]:
    """baron_attack: Heavy overhead battleaxe cleave with weighty follow-through inertia."""
    idle0 = clips["kaykit_idle"][0]
    ual_atk = clips["ual_sword_atk"]
    kk_lrg_slam = clips["kk_lrg_2h_slam"]

    n_frames = 70  # 1.15s @ 60fps

    def _windup_pose() -> Dict[str, Any]:
        p = _clone_pose(_sample_clip(ual_atk, 0.22))
        # Twist torso back-right, plant heavy wide legs, raise right axe arm HIGH overhead-right
        _reaim_bone_chain_world(p, "hips", rx_deg=4.0, ry_deg=0.0, rz_deg=-18.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "spine", rx_deg=10.0, ry_deg=0.0, rz_deg=-24.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=14.0, ry_deg=-6.0, rz_deg=-28.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=-12.0, ry_deg=0.0, rz_deg=22.0, dst_rest_mats=dst_rest)
        # Right axe raised high behind-right shoulder (clears helmet & fits full axe head inside frame!)
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.68, 0.15, 0.72)),
            lower_dir=Vector((-0.38, 0.38, 0.84)),
            up_hint_upper=Vector((0.0, -1.0, 0.0)),
            up_hint_lower=Vector((0.0, -1.0, 0.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_axe(p, handle_dir=Vector((-0.44, 0.45, 0.77)), edge_dir_hint=Vector((-0.20, -0.78, 0.59)))
        # Left shield held low-forward counterbalance
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.68, -0.55, -0.48)),
            lower_dir=Vector((0.45, -0.78, -0.42)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_shield_face(p, face_normal_dir=Vector((0.86, -0.48, 0.15)), up_hint=Vector((0.0, 0.0, 1.0)))
        p["hips_norm"] = Vector((0.0, 0.05, 0.02))
        return p

    def _cleave_impact_pose() -> Dict[str, Any]:
        p = _clone_pose(_sample_clip(kk_lrg_slam, 0.48))
        # Deep grounded squat lunge forward (-Y), torso crunched forward-left
        _reaim_bone_chain_world(p, "hips", rx_deg=-10.0, ry_deg=0.0, rz_deg=16.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "spine", rx_deg=-12.0, ry_deg=0.0, rz_deg=18.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=-14.0, ry_deg=6.0, rz_deg=22.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=22.0, ry_deg=0.0, rz_deg=-16.0, dst_rest_mats=dst_rest)
        # Heavy diagonal forward-across axe cleave clear of legs, angled so axe head reads cleanly in Front & Side!
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.20, -0.84, -0.50)),
            lower_dir=Vector((0.12, -0.95, -0.26)),
            up_hint_upper=Vector((0.0, 0.0, 1.0)),
            up_hint_lower=Vector((0.0, 0.0, 1.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_axe(p, handle_dir=Vector((0.26, -0.84, -0.47)), edge_dir_hint=Vector((-0.22, -0.46, -0.86)))
        # Shield swings outward-back for heavy follow-through inertia
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.82, 0.48, -0.30)),
            lower_dir=Vector((0.72, 0.58, -0.38)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_shield_face(p, face_normal_dir=Vector((0.92, 0.35, 0.16)), up_hint=Vector((0.0, 0.0, 1.0)))
        p["hips_norm"] = Vector((0.0, -0.14, -0.10))
        return p

    p_wind = _windup_pose()
    p_hit = _cleave_impact_pose()
    p_rebound = _clone_pose(p_hit)
    _rotate_chain_world(p_rebound, "chest", rx_deg=8.0, include_children=True)
    _set_arm_pose_world(
        p_rebound, "r",
        upper_dir=Vector((-0.22, -0.88, -0.42)),
        lower_dir=Vector((0.14, -0.97, 0.16)),
        dst_rest_mats=dst_rest,
    )
    _aim_handslot_axe(p_rebound, handle_dir=Vector((0.24, -0.88, -0.40)), edge_dir_hint=Vector((-0.22, -0.42, -0.88)))

    seq: List[Dict[str, Any]] = []
    jump_lifts: List[float] = []
    for fr in range(n_frames):
        if fr <= 22:
            # Heavy windup anticipation
            t = _smoothstep(fr / 22.0)
            p = _blend_poses(idle0, p_wind, t)
        elif fr <= 33:
            # Explosive heavy cleave strike (contact @ fr=32, 0.53s)
            t = _ease_in((fr - 22) / 11.0)
            p = _blend_poses(p_wind, p_hit, t)
        elif fr <= 45:
            # Weighty impact rebound inertia (axe rebounds forward-clear of knees!)
            t = math.sin(math.pi * ((fr - 33) / 12.0))
            p = _blend_poses(p_hit, p_rebound, t)
        else:
            # Muscular pull-up back to idle combat stance
            t = _smoothstep((fr - 45) / float(n_frames - 1 - 45))
            p = _blend_poses(p_hit, idle0, t)

        seq.append(p)
        jump_lifts.append(0.0)

    meta = {
        "duration_sec": round((n_frames - 1) / FPS, 3),
        "frames": n_frames,
        "hit_times_sec": [round(32 / FPS, 3)],
        "sources": [
            "UAL1_Standard.glb::Sword_Attack (heavy footwork & torso twist)",
            "Rig_Large_CombatMelee.glb::Melee_2H_Slam (heavy cleave inertia)",
            "Procedural Blender high-overhead axe raise & forward knee-clear cleave",
        ],
    }
    return seq, jump_lifts, meta


def build_baron_skill(clips: Dict[str, List[Dict[str, Any]]], dst_rest: Dict[str, Matrix]) -> Tuple[List[Dict[str, Any]], List[float], Dict[str, Any]]:
    """baron_skill: 铁卫震击 — Leap Ground Slam -> Instant Upright Left-Shield Iron Guard Stance."""
    idle0 = clips["kaykit_idle"][0]
    ual_jstart = clips["ual_jump_start"]
    ual_jland = clips["ual_jump_land"]
    kk_lrg_block = clips["kk_lrg_block"]

    def _leap_apex_pose() -> Dict[str, Any]:
        p = _clone_pose(_sample_clip(ual_jstart, 0.35))
        _reaim_bone_chain_world(p, "chest", rx_deg=12.0, ry_deg=0.0, rz_deg=-10.0, dst_rest_mats=dst_rest)
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.42, 0.12, 0.90)),
            lower_dir=Vector((-0.18, 0.25, 0.95)),
            up_hint_upper=Vector((0.0, -1.0, 0.0)),
            up_hint_lower=Vector((0.0, -1.0, 0.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_axe(p, handle_dir=Vector((-0.18, 0.48, 0.86)), edge_dir_hint=Vector((0.0, -0.85, 0.52)))
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.68, -0.45, 0.58)),
            lower_dir=Vector((0.45, -0.70, 0.55)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_shield_face(p, face_normal_dir=Vector((0.48, -0.84, 0.25)), up_hint=Vector((0.0, 0.0, 1.0)))
        return p

    def _quake_slam_pose() -> Dict[str, Any]:
        p = _clone_pose(_sample_clip(ual_jland, 0.25))
        _reaim_bone_chain_world(p, "hips", rx_deg=-12.0, ry_deg=0.0, rz_deg=12.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "spine", rx_deg=-14.0, ry_deg=0.0, rz_deg=12.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=-16.0, ry_deg=0.0, rz_deg=14.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=26.0, ry_deg=0.0, rz_deg=-12.0, dst_rest_mats=dst_rest)
        # Axe slams straight forward-down in front of Baron (-Y, -Z), well ahead of knees
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.22, -0.84, -0.49)),
            lower_dir=Vector((-0.06, -0.96, -0.26)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_axe(p, handle_dir=Vector((0.06, -0.84, -0.54)), edge_dir_hint=Vector((0.0, -0.50, -0.86)))
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.78, -0.25, -0.57)),
            lower_dir=Vector((0.68, -0.45, -0.58)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_shield_face(p, face_normal_dir=Vector((0.86, -0.48, 0.16)), up_hint=Vector((0.0, 0.0, 1.0)))
        p["hips_norm"] = Vector((0.0, -0.15, -0.14))
        return p

    def _shield_guard_pose() -> Dict[str, Any]:
        p = _clone_pose(_sample_clip(kk_lrg_block, 0.55))
        # Braced Iron Guard bastion stance: left round shield raised UPRIGHT facing -Y enemies!
        _reaim_bone_chain_world(p, "hips", rx_deg=-4.0, ry_deg=0.0, rz_deg=-16.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=-6.0, ry_deg=0.0, rz_deg=-18.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=8.0, ry_deg=0.0, rz_deg=24.0, dst_rest_mats=dst_rest)
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.36, -0.78, -0.51)),
            lower_dir=Vector((-0.56, -0.80, 0.20)),
            up_hint_upper=Vector((0.0, 0.0, 1.0)),
            up_hint_lower=Vector((0.0, 0.0, 1.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_shield_face(p, face_normal_dir=Vector((-0.14, -0.99, 0.08)), up_hint=Vector((0.0, 0.0, 1.0)))
        # Right axe poised defensively behind right flank (handle upright-forward, edge out)
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.78, 0.20, -0.59)),
            lower_dir=Vector((-0.56, -0.68, -0.48)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_axe(p, handle_dir=Vector((-0.58, -0.66, 0.48)), edge_dir_hint=Vector((-0.65, 0.65, -0.38)))
        p["hips_norm"] = Vector((0.0, -0.05, -0.04))
        return p

    p_crouch = _clone_pose(_sample_clip(ual_jstart, 0.05))
    p_apex = _leap_apex_pose()
    p_slam = _quake_slam_pose()
    p_guard = _shield_guard_pose()

    n_frames = 82  # 1.35s @ 60fps
    seq: List[Dict[str, Any]] = []
    jump_lifts: List[float] = []

    for fr in range(n_frames):
        lift_z = 0.0
        if fr <= 10:
            p = _blend_poses(idle0, p_crouch, _smoothstep(fr / 10.0))
        elif fr <= 26:
            # Ascent to Leap Apex @ fr=26
            t = (fr - 10) / 16.0
            p = _blend_poses(p_crouch, p_apex, _ease_out(t))
            lift_z = 0.40 * math.sin(math.pi * 0.5 * t)
        elif fr <= 38:
            # Fast crashing descent landing solidly at fr=38 (`lift_z == 0.0` for fr >= 38!)
            t = (fr - 26) / 12.0
            p = _blend_poses(p_apex, p_slam, _ease_in(t))
            lift_z = 0.40 * math.cos(math.pi * 0.5 * t)
        elif fr <= 42:
            # Grounded Quake Slam impact hold (Hit @ fr=39, minZ = 0.000m!)
            p = _clone_pose(p_slam)
        elif fr <= 54:
            # Snap immediately into upright left-shield Iron Guard stance!
            t = _smoothstep((fr - 42) / 12.0)
            p = _blend_poses(p_slam, p_guard, t)
        elif fr <= 70:
            # Firmly hold Iron Guard stance
            p = _clone_pose(p_guard)
        else:
            # Smooth transition back toward combat idle
            t = _smoothstep((fr - 70) / float(n_frames - 1 - 70))
            p = _blend_poses(p_guard, idle0, t)

        seq.append(p)
        jump_lifts.append(lift_z)

    meta = {
        "duration_sec": round((n_frames - 1) / FPS, 3),
        "frames": n_frames,
        "hit_times_sec": [round(39 / FPS, 3)],
        "guard_pose_sec": round(56 / FPS, 3),
        "sources": [
            "UAL1_Standard.glb::Jump_Start, Jump_Land (leap & grounded heavy landing)",
            "Rig_Large_CombatMelee.glb::Melee_Block (upright left-shield Iron Guard stance)",
            "Procedural Blender overhead quake slam & vertical shield bastion snap",
        ],
    }
    return seq, jump_lifts, meta


def build_baron_victory(clips: Dict[str, List[Dict[str, Any]]], dst_rest: Dict[str, Matrix]) -> Tuple[List[Dict[str, Any]], List[float], Dict[str, Any]]:
    """baron_victory: Raised battleaxe & round shield warcry cheer hold."""
    idle0 = clips["kaykit_idle"][0]
    p_flex = _sample_clip(clips["kk_lrg_flex"], 0.25)

    def _warcry_pose(pump: float = 0.0) -> Dict[str, Any]:
        p = _clone_pose(p_flex)
        _reaim_bone_chain_world(p, "hips", rx_deg=2.0, ry_deg=0.0, rz_deg=0.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "spine", rx_deg=8.0, ry_deg=0.0, rz_deg=0.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=12.0 + 3.0 * pump, ry_deg=0.0, rz_deg=0.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=16.0 + 4.0 * pump, ry_deg=0.0, rz_deg=0.0, dst_rest_mats=dst_rest)
        # Wide rooted warrior stance
        _set_limb_aim_world(p, "upperleg.l", Vector((0.24, -0.05, -0.97)), up_hint=Vector((0.0, 1.0, 0.0)))
        _set_limb_aim_world(p, "lowerleg.l", Vector((0.12, 0.08, -0.99)), up_hint=Vector((0.0, 1.0, 0.0)))
        p["rot_world"]["foot.l"] = dst_rest["foot.l"].copy()
        p["rot_world"]["toes.l"] = dst_rest["toes.l"].copy()
        _set_limb_aim_world(p, "upperleg.r", Vector((-0.24, -0.05, -0.97)), up_hint=Vector((0.0, 1.0, 0.0)))
        _set_limb_aim_world(p, "lowerleg.r", Vector((-0.12, 0.08, -0.99)), up_hint=Vector((0.0, 1.0, 0.0)))
        p["rot_world"]["foot.r"] = dst_rest["foot.r"].copy()
        p["rot_world"]["toes.r"] = dst_rest["toes.r"].copy()
        # Right arm thrusts battleaxe outward-up (wide V so broad axe head stays 100% inside frame & reads from both views!)
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.78, -0.22, 0.58 + 0.05 * pump)),
            lower_dir=Vector((-0.48, -0.34, 0.81 + 0.04 * pump)),
            up_hint_upper=Vector((0.0, -1.0, 0.0)),
            up_hint_lower=Vector((0.0, -1.0, 0.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_axe(p, handle_dir=Vector((-0.44, -0.42, 0.79)), edge_dir_hint=Vector((-0.42, -0.88, -0.18)))
        # Left arm raises round shield proudly outward-high with red-white emblem facing forward-left
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.72, -0.30, 0.62 + 0.06 * pump)),
            lower_dir=Vector((0.46, -0.38, 0.80 + 0.04 * pump)),
            up_hint_upper=Vector((0.0, -1.0, 0.0)),
            up_hint_lower=Vector((0.0, -1.0, 0.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_shield_face(p, face_normal_dir=Vector((0.52, -0.82, 0.24)), up_hint=Vector((0.0, 0.0, 1.0)))
        p["hips_norm"] = Vector((0.0, 0.0, -0.03 * max(0.0, -pump)))
        return p

    n_frames = 90  # 1.50s @ 60fps
    seq: List[Dict[str, Any]] = []
    jump_lifts: List[float] = []
    p_gather = _clone_pose(idle0)
    _rotate_chain_world(p_gather, "chest", rx_deg=-10.0, include_children=True)
    p_gather["hips_norm"] = Vector((0.0, 0.0, -0.06))
    p_peak = _warcry_pose(1.0)
    p_hold = _warcry_pose(0.35)

    for fr in range(n_frames):
        if fr <= 12:
            p = _blend_poses(idle0, p_gather, _smoothstep(fr / 12.0))
        elif fr <= 32:
            p = _blend_poses(p_gather, p_peak, _ease_out((fr - 12) / 20.0))
        elif fr <= 54:
            # Second warcry pump
            t = (fr - 32) / 22.0
            p = _warcry_pose(0.4 + 0.6 * math.cos(2.0 * math.pi * t))
        else:
            t = _smoothstep((fr - 54) / float(n_frames - 1 - 54))
            p = _blend_poses(_warcry_pose(1.0), p_hold, t)
        seq.append(p)
        jump_lifts.append(0.0)

    meta = {
        "duration_sec": round((n_frames - 1) / FPS, 3),
        "frames": n_frames,
        "peak_pose_sec": round(32 / FPS, 3),
        "sources": [
            "Rig_Large_Simulation.glb::Flexing (heroic upper-chest power posture)",
            "UAL1_Standard.glb::Idle_Loop (grounded footing base)",
            "Procedural Blender warcry axe & shield skyward raise",
        ],
    }
    return seq, jump_lifts, meta


def build_lina_attack(clips: Dict[str, List[Dict[str, Any]]], dst_rest: Dict[str, Matrix]) -> Tuple[List[Dict[str, Any]], List[float], Dict[str, Any]]:
    """lina_attack: Graceful staff sweep & forward arcane bolt cast (NO melee clubbing!)."""
    idle0 = clips["kaykit_idle"][0]
    # Mirrored UAL1 Spell_Simple_Enter & Shoot so the RIGHT hand (holding Lina_Staff) performs the cast!
    ual_enter = clips["ual_spell_enter_mir"]
    ual_shoot = clips["ual_spell_shoot_mir"]
    kk_magic_shoot = clips["kk_magic_shoot"]

    def _ready_cast_pose() -> Dict[str, Any]:
        p = _clone_pose(_sample_clip(ual_enter, 0.85))
        _reaim_bone_chain_world(p, "hips", rx_deg=0.0, ry_deg=0.0, rz_deg=-12.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=4.0, ry_deg=0.0, rz_deg=-16.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=0.0, ry_deg=0.0, rz_deg=24.0, dst_rest_mats=dst_rest)
        # Right hand draws staff cleanly high-right beside shoulder (slight +X orb tilt pushes butt OUTWARD clear of skirt!)
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.78, -0.10, 0.62)),
            lower_dir=Vector((-0.38, -0.35, 0.86)),
            up_hint_upper=Vector((0.0, 0.0, 1.0)),
            up_hint_lower=Vector((0.0, 0.0, 1.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_staff_orb(p, orb_dir=Vector((0.08, 0.08, 0.99)), side_hint=Vector((-1.0, 0.0, 0.0)))
        # Left palm opens forward-low gathering mana
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.55, -0.45, -0.70)),
            lower_dir=Vector((0.25, -0.88, -0.40)),
            dst_rest_mats=dst_rest,
        )
        p["hips_norm"] = Vector((0.0, 0.03, 0.0))
        return p

    def _release_bolt_pose(recoil: float = 0.0) -> Dict[str, Any]:
        p = _blend_poses(_sample_clip(ual_shoot, 0.45), _sample_clip(kk_magic_shoot, 0.38), 0.45)
        _reaim_bone_chain_world(p, "hips", rx_deg=-4.0, ry_deg=0.0, rz_deg=10.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=-6.0, ry_deg=0.0, rz_deg=14.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=6.0, ry_deg=0.0, rz_deg=-18.0, dst_rest_mats=dst_rest)
        # Graceful forward cast: orb aims straight center-forward (+0.14 X, -0.93 Y, +0.34 Z), tail flares wide outside right skirt!
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.46, -0.82, -0.34 + 0.05 * recoil)),
            lower_dir=Vector((-0.18, -0.96, 0.20 + 0.08 * recoil)),
            up_hint_upper=Vector((0.0, 0.0, 1.0)),
            up_hint_lower=Vector((0.0, 0.0, 1.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_staff_orb(
            p,
            orb_dir=Vector((0.14, -0.93, 0.34 + 0.08 * recoil)).normalized(),
            side_hint=Vector((-1.0, 0.0, 0.0)),
        )
        # Left hand sweeps gracefully out to side for mage poise balance
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.76, 0.25, -0.60)),
            lower_dir=Vector((0.82, 0.20, -0.54)),
            dst_rest_mats=dst_rest,
        )
        p["hips_norm"] = Vector((0.0, -0.05, -0.02))
        return p

    p_prep = _ready_cast_pose()
    p_rel = _release_bolt_pose(0.0)

    n_frames = 64  # 1.05s @ 60fps
    seq: List[Dict[str, Any]] = []
    jump_lifts: List[float] = []

    for fr in range(n_frames):
        if fr <= 16:
            t = _smoothstep(fr / 16.0)
            p = _blend_poses(idle0, p_prep, t)
        elif fr <= 28:
            # Smooth forward flick releasing arcane bolt (release @ fr=27, 0.45s)
            t = _ease_out((fr - 16) / 12.0)
            p = _blend_poses(p_prep, p_rel, t)
        elif fr <= 40:
            # Delicate arcane recoil flutter without dropping staff butt into body
            t = (fr - 28) / 12.0
            p = _release_bolt_pose(math.sin(math.pi * t))
        else:
            t = _smoothstep((fr - 40) / float(n_frames - 1 - 40))
            p = _blend_poses(p_rel, idle0, t)

        seq.append(p)
        jump_lifts.append(0.0)

    meta = {
        "duration_sec": round((n_frames - 1) / FPS, 3),
        "frames": n_frames,
        "cast_release_sec": round(27 / FPS, 3),
        "sources": [
            "UAL1_Standard.glb::Spell_Simple_Enter, Spell_Simple_Shoot (X-mirrored to right staff hand)",
            "Rig_Medium_CombatRanged.glb::Ranged_Magic_Shoot (cast timing & poise)",
            "Procedural Blender forward-aimed mage staff orb & hip-clear cast arc",
        ],
    }
    return seq, jump_lifts, meta


def build_lina_skill(clips: Dict[str, List[Dict[str, Any]]], dst_rest: Dict[str, Matrix]) -> Tuple[List[Dict[str, Any]], List[float], Dict[str, Any]]:
    """lina_skill: 星辉愈疗 — High skyward staff prayer + lower-chest prayer hand (100% open face)."""
    idle0 = clips["kaykit_idle"][0]
    ual_spell_loop = clips["ual_spell_idle"]
    kk_raise = clips["kk_magic_raise"]

    def _prayer_pose(sway: float = 0.0) -> Dict[str, Any]:
        p = _blend_poses(_sample_clip(ual_spell_loop, 0.5), _sample_clip(kk_raise, 0.45), 0.5)
        # Graceful serene posture, head lifted slightly toward starlight orb, face 100% clear!
        _reaim_bone_chain_world(p, "hips", rx_deg=0.0, ry_deg=2.0 * sway, rz_deg=4.0 * sway, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "spine", rx_deg=4.0, ry_deg=3.0 * sway, rz_deg=4.0 * sway, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=6.0, ry_deg=4.0 * sway, rz_deg=5.0 * sway, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=10.0, ry_deg=-3.0 * sway, rz_deg=-4.0 * sway, dst_rest_mats=dst_rest)
        # Right hand held wider-right at shoulder-crown level (clear of cheek/twin-tail & top orb stays in frame!)
        sx = 0.05 * sway
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.84 + sx, -0.36, 0.41)),
            lower_dir=Vector((-0.26 + sx, -0.42, 0.87)),
            up_hint_upper=Vector((0.0, 0.0, 1.0)),
            up_hint_lower=Vector((0.0, 0.0, 1.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_staff_orb(
            p,
            orb_dir=Vector((0.06 + 0.10 * sway, -0.22, 0.97)).normalized(),
            side_hint=Vector((-1.0, 0.0, 0.0)),
        )
        # Left hand rests gracefully in serene blessing position over heart BELOW chin!
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.46 + sx, -0.62, -0.63)),
            lower_dir=Vector((-0.22 + sx, -0.86, 0.46)),
            up_hint_upper=Vector((0.0, 0.0, 1.0)),
            up_hint_lower=Vector((0.0, 0.0, 1.0)),
            dst_rest_mats=dst_rest,
        )
        p["hips_norm"] = Vector((0.0, 0.0, 0.015 * abs(sway)))
        return p

    n_frames = 84  # 1.40s @ 60fps
    seq: List[Dict[str, Any]] = []
    jump_lifts: List[float] = []

    p_pray0 = _prayer_pose(0.0)
    for fr in range(n_frames):
        if fr <= 20:
            p = _blend_poses(idle0, p_pray0, _smoothstep(fr / 20.0))
        elif fr <= 62:
            # Gentle starlight gathering figure-8 sway (heal burst peak around fr=42, 0.70s)
            t = (fr - 20) / 42.0
            sway = math.sin(2.0 * math.pi * t)
            p = _prayer_pose(sway)
        else:
            t = _smoothstep((fr - 62) / float(n_frames - 1 - 62))
            p = _blend_poses(p_pray0, idle0, t)

        seq.append(p)
        jump_lifts.append(0.0)

    meta = {
        "duration_sec": round((n_frames - 1) / FPS, 3),
        "frames": n_frames,
        "heal_peak_sec": round(42 / FPS, 3),
        "sources": [
            "UAL1_Standard.glb::Spell_Simple_Idle_Loop (serene channeling posture)",
            "Rig_Medium_CombatRanged.glb::Ranged_Magic_Raise (skyward staff prayer)",
            "Procedural Blender high-overhead staff + lower-chest prayer palm (face unobstructed)",
        ],
    }
    return seq, jump_lifts, meta


def build_lina_victory(clips: Dict[str, List[Dict[str, Any]]], dst_rest: Dict[str, Matrix]) -> Tuple[List[Dict[str, Any]], List[float], Dict[str, Any]]:
    """lina_victory: Lighthearted upright staff banner hold & cheerful left-hand wave hold."""
    idle0 = clips["kaykit_idle"][0]
    ual_interact = clips["ual_interact"]
    kk_wave_mir = clips["kk_wave_mir"]  # mirrored so left hand waves while right holds Lina_Staff!

    def _cheer_pose(wave_phase: float = 0.0, final_hold: bool = False) -> Dict[str, Any]:
        p = _blend_poses(_sample_clip(ual_interact, 0.5), _sample_clip(kk_wave_mir, 0.35), 0.55)
        _reaim_bone_chain_world(p, "hips", rx_deg=0.0, ry_deg=3.0, rz_deg=6.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "spine", rx_deg=2.0, ry_deg=-2.0, rz_deg=4.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "chest", rx_deg=4.0, ry_deg=-4.0, rz_deg=4.0, dst_rest_mats=dst_rest)
        _reaim_bone_chain_world(p, "head", rx_deg=4.0, ry_deg=-6.0, rz_deg=-4.0, dst_rest_mats=dst_rest)
        # Cute balanced stance (left foot forward-light, knees soft)
        _set_limb_aim_world(p, "upperleg.l", Vector((0.14, -0.10, -0.98)), up_hint=Vector((0.0, 1.0, 0.0)))
        _set_limb_aim_world(p, "lowerleg.l", Vector((0.08, 0.02, -1.0)), up_hint=Vector((0.0, 1.0, 0.0)))
        p["rot_world"]["foot.l"] = dst_rest["foot.l"].copy()
        p["rot_world"]["toes.l"] = dst_rest["toes.l"].copy()
        _set_limb_aim_world(p, "upperleg.r", Vector((-0.16, 0.08, -0.98)), up_hint=Vector((0.0, 1.0, 0.0)))
        _set_limb_aim_world(p, "lowerleg.r", Vector((-0.08, 0.14, -0.99)), up_hint=Vector((0.0, 1.0, 0.0)))
        p["rot_world"]["foot.r"] = dst_rest["foot.r"].copy()
        p["rot_world"]["toes.r"] = dst_rest["toes.r"].copy()

        # Right hand holds Lina_Staff UPRIGHT beside right shoulder/twin-tail (slight +X tilt keeps bottom shaft completely outside skirt!)
        _set_arm_pose_world(
            p, "r",
            upper_dir=Vector((-0.82, -0.20, -0.54)),
            lower_dir=Vector((-0.44, -0.58, 0.68)),
            up_hint_upper=Vector((0.0, 0.0, 1.0)),
            up_hint_lower=Vector((0.0, 0.0, 1.0)),
            dst_rest_mats=dst_rest,
        )
        _aim_handslot_staff_orb(p, orb_dir=Vector((0.08, -0.18, 0.98)), side_hint=Vector((-1.0, 0.0, 0.0)))
        # Left hand waves cheerfully wide beside left side (clearly frames outside left twin-tail!)
        wave_x = 0.0 if final_hold else 0.22 * math.sin(2.0 * math.pi * wave_phase)
        _set_arm_pose_world(
            p, "l",
            upper_dir=Vector((0.86, -0.25, 0.44)),
            lower_dir=Vector((0.62 + wave_x, -0.26, 0.74)),
            up_hint_upper=Vector((0.0, -1.0, 0.0)),
            up_hint_lower=Vector((0.0, -1.0, 0.0)),
            dst_rest_mats=dst_rest,
        )
        p["hips_norm"] = Vector((0.0, 0.0, 0.0))
        return p

    n_frames = 90  # 1.50s @ 60fps
    seq: List[Dict[str, Any]] = []
    jump_lifts: List[float] = []
    p_wave_start = _cheer_pose(0.0, final_hold=False)
    p_hold = _cheer_pose(0.0, final_hold=True)
    # Outward-right midpoint waypoint so staff swings WIDE OUTSIDE during cute hop (never across face or skirt!)
    p_hop_mid = _blend_poses(idle0, p_wave_start, 0.5)
    _set_arm_pose_world(
        p_hop_mid, "r",
        upper_dir=Vector((-0.86, -0.30, -0.41)),
        lower_dir=Vector((-0.58, -0.62, 0.53)),
        dst_rest_mats=dst_rest,
    )
    _aim_handslot_staff_orb(p_hop_mid, orb_dir=Vector((0.04, -0.38, 0.92)), side_hint=Vector((-1.0, 0.0, 0.0)))

    for fr in range(n_frames):
        lift_z = 0.0
        if fr <= 9:
            t = _smoothstep(fr / 9.0)
            p = _blend_poses(idle0, p_hop_mid, t)
            lift_z = 0.06 * math.sin(math.pi * 0.5 * (fr / 9.0))
        elif fr <= 18:
            t = _smoothstep((fr - 9) / 9.0)
            p = _blend_poses(p_hop_mid, p_wave_start, t)
            lift_z = 0.06 * math.cos(math.pi * 0.5 * ((fr - 9) / 9.0))
        elif fr <= 58:
            t = (fr - 18) / 40.0
            p = _cheer_pose(wave_phase=t * 2.0, final_hold=False)
        elif fr <= 72:
            t = _smoothstep((fr - 58) / 14.0)
            p = _blend_poses(_cheer_pose(wave_phase=0.0, final_hold=False), p_hold, t)
        else:
            p = _clone_pose(p_hold)
        seq.append(p)
        jump_lifts.append(lift_z)

    meta = {
        "duration_sec": round((n_frames - 1) / FPS, 3),
        "frames": n_frames,
        "peak_pose_sec": round(72 / FPS, 3),
        "sources": [
            "UAL1_Standard.glb::Interact (friendly greeting posture)",
            "Rig_Medium_Simulation.glb::Waving (X-mirrored cheerful left-hand wave)",
            "Procedural Blender upright right-hand staff banner hold & cute hop",
        ],
    }
    return seq, jump_lifts, meta


# ---------------------------------------------------------------------------
# Hero Ground-Clamping + Bake onto 41-Bone Rig
# ---------------------------------------------------------------------------

def _apply_pose_to_rig(
    arm: bpy.types.Object,
    pose: Dict[str, Any],
    hips_world_pos: Vector,
) -> None:
    """Apply world-space PoseFrame rotations + hips world position onto arm's pose bones."""
    hips_rest_head = arm.data.bones["hips"].head_local
    hips_rest_rot = arm.data.bones["hips"].matrix_local.to_3x3()
    arm.pose.bones["hips"].location = hips_rest_rot.inverted() @ (hips_world_pos - hips_rest_head)

    eval_mats: Dict[str, Matrix] = {}
    for bn in ANIM_BONES:
        pb = arm.pose.bones[bn]
        m3 = pose["rot_world"][bn]
        eval_mats[bn] = m3
        par = BONE_PARENTS[bn]
        if par is not None:
            parent_eval = eval_mats[par]
            parent_rest = pb.parent.bone.matrix_local.to_3x3()
            rel_rest = parent_rest.inverted() @ pb.bone.matrix_local.to_3x3()
            local_m = (parent_eval @ rel_rest).inverted() @ m3
        else:
            local_m = pb.bone.matrix_local.to_3x3().inverted() @ m3
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = local_m.to_quaternion()


def _ground_clamp_sequence_on_real_hero(
    cid: str,
    seq: List[Dict[str, Any]],
    jump_lifts: List[float],
    hero_hips_z: float,
) -> Tuple[List[Vector], Dict[str, Any]]:
    """Load the actual v3_{cid}_ai.glb mesh and clamp every frame's hips Z so feet rest on Z >= 0.0."""
    _clear_scene()
    objs = _import_glb_clean(HERO_GLBS[cid])
    arm = next(o for o in objs if o.type == "ARMATURE")
    if arm.animation_data:
        arm.animation_data.action = None
    body_obj = next(o for o in objs if o.type == "MESH" and ("_AI" in o.name or "Mesh" in o.name))
    weapons = [o for o in objs if o.type == "MESH" and o != body_obj]

    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))

    deps = bpy.context.evaluated_depsgraph_get()
    hips_positions: List[Vector] = []
    min_foot_zs: List[float] = []
    max_body_zs: List[float] = []
    rest_pts = [v.co.copy() for v in body_obj.data.vertices]
    rest_h = max(p.z for p in rest_pts) - min(p.z for p in rest_pts)
    max_span_ratio = 1.0

    for idx, pose in enumerate(seq):
        lift_z = jump_lifts[idx]
        # Initial guess for hips world position scaled to hero's actual hip height
        hp_guess = Vector((
            pose["hips_norm"].x * hero_hips_z,
            pose["hips_norm"].y * hero_hips_z,
            hero_hips_z + pose["hips_norm"].z * hero_hips_z + lift_z,
        ))
        _apply_pose_to_rig(arm, pose, hp_guess)
        deps.update()
        ev = body_obj.evaluated_get(deps)
        em = ev.to_mesh()
        zs = [(ev.matrix_world @ v.co).z for v in em.vertices]
        min_z = min(zs)
        ev.to_mesh_clear()

        # Ground clamp:
        # - Grounded frames (lift_z <= 1e-4): shift hips Z so lowest foot/shoe vertex lands on z = 0.000
        # - Airborne jump frames (lift_z > 1e-4): shift only if lowest vertex would dip below lift_z * 0.55
        if lift_z <= 1e-4:
            hp_final = Vector((hp_guess.x, hp_guess.y, hp_guess.z - min_z))
        else:
            desired_floor = max(0.0, lift_z * 0.65)
            dz = max(0.0, desired_floor - min_z)
            hp_final = Vector((hp_guess.x, hp_guess.y, hp_guess.z + dz))

        _apply_pose_to_rig(arm, pose, hp_final)
        deps.update()
        ev2 = body_obj.evaluated_get(deps)
        em2 = ev2.to_mesh()
        pts2 = [ev2.matrix_world @ v.co for v in em2.vertices]
        ev2.to_mesh_clear()

        z_lo = min(p.z for p in pts2)
        z_hi = max(p.z for p in pts2)
        b_span = max(
            z_hi - z_lo,
            max(p.x for p in pts2) - min(p.x for p in pts2),
            max(p.y for p in pts2) - min(p.y for p in pts2),
        )
        max_span_ratio = max(max_span_ratio, b_span / max(rest_h, 0.1))

        # Also check weapons don't clip underground
        for w_obj in weapons:
            evw = w_obj.evaluated_get(deps)
            w_min_z = min((evw.matrix_world @ v.co).z for v in evw.data.vertices)
            if w_min_z < -0.15:
                print(f"[R6_ANIM WARN] {cid} fr={idx} weapon {w_obj.name} low z={w_min_z:.3f}")

        hips_positions.append(hp_final)
        min_foot_zs.append(round(z_lo, 4))
        max_body_zs.append(round(z_hi, 4))

    grounded_zs = [z for z, lz in zip(min_foot_zs, jump_lifts) if lz <= 1e-4]
    audit = {
        "grounded_min_z": min(grounded_zs) if grounded_zs else min(min_foot_zs),
        "grounded_max_z": max(grounded_zs) if grounded_zs else max(min_foot_zs),
        "overall_min_z": min(min_foot_zs),
        "max_jump_foot_z": max(min_foot_zs),
        "max_body_span_ratio": round(max_span_ratio, 4),
    }
    return hips_positions, audit


def _bake_actions_and_export(
    built_anims: Dict[str, Tuple[List[Dict[str, Any]], List[Vector]]],
    out_glb_path: str,
) -> None:
    """Create a clean 41-bone Rig armature and export ONLY the 9 R6 NLA actions to GLB."""
    _clear_scene()
    objs = _import_glb_clean(KAYKIT_KNIGHT_GLB)
    ref_arm = next(o for o in objs if o.type == "ARMATURE")
    arm_data = ref_arm.data.copy()
    arm_data.name = "Rig_Medium_R6"
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.update()

    # Remove ref_arm, all Knight meshes, and ALL pre-existing Knight actions
    for o in list(bpy.data.objects):
        if o != arm:
            bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a, do_unlink=True)

    arm.animation_data_create()
    arm.animation_data.use_nla = False
    for pb in arm.pose.bones:
        pb.custom_shape = None
        pb.rotation_mode = "QUATERNION"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)

    hips_rest_head = arm.data.bones["hips"].head_local.copy()
    hips_rest_rot = arm.data.bones["hips"].matrix_local.to_3x3().copy()

    created_tracks: List[Any] = []
    for anim_name, (seq, hips_positions) in built_anims.items():
        act = bpy.data.actions.new(anim_name)
        act.use_fake_user = True
        arm.animation_data.action = act

        f_start = 0
        f_end = len(seq) - 1

        for fr, (pose, hp_world) in enumerate(zip(seq, hips_positions)):
            arm.pose.bones["hips"].location = hips_rest_rot.inverted() @ (hp_world - hips_rest_head)
            arm.pose.bones["hips"].keyframe_insert("location", frame=fr)

            eval_mats: Dict[str, Matrix] = {}
            for bn in ANIM_BONES:
                pb = arm.pose.bones[bn]
                m3 = pose["rot_world"][bn]
                eval_mats[bn] = m3
                par = BONE_PARENTS[bn]
                if par is not None:
                    parent_eval = eval_mats[par]
                    parent_rest = pb.parent.bone.matrix_local.to_3x3()
                    rel_rest = parent_rest.inverted() @ pb.bone.matrix_local.to_3x3()
                    local_m = (parent_eval @ rel_rest).inverted() @ m3
                else:
                    local_m = pb.bone.matrix_local.to_3x3().inverted() @ m3
                pb.rotation_quaternion = local_m.to_quaternion()
                pb.keyframe_insert("rotation_quaternion", frame=fr)

        slot = getattr(arm.animation_data, "action_slot", None)
        if slot and act.layers:
            cb = act.layers[0].strips[0].channelbag(slot)
            if cb:
                for fc in cb.fcurves:
                    for kp in fc.keyframe_points:
                        kp.interpolation = "LINEAR"

        arm.animation_data.action = None
        trk = arm.animation_data.nla_tracks.new()
        trk.name = anim_name
        trk.mute = False
        st = trk.strips.new(anim_name, f_start, act)
        st.name = anim_name
        st.frame_start = f_start
        st.frame_end = f_end
        st.action_frame_start = f_start
        st.action_frame_end = f_end
        st.extrapolation = "NOTHING"
        if hasattr(st, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
            st.action_slot = act.slots[0]
        created_tracks.append(trk)

    arm.animation_data.use_nla = True
    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)

    os.makedirs(os.path.dirname(out_glb_path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm

    bpy.ops.export_scene.gltf(
        filepath=out_glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_skins=True,
        export_def_bones=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_anim_slide_to_zero=True,
        export_optimize_animation_size=False,
        export_rest_position_armature=True,
    )

    # Re-import verification: assert ONLY the 9 R6 actions exist and are non-trivial!
    _clear_scene()
    _import_glb_clean(out_glb_path)
    exported_names = sorted(a.name for a in bpy.data.actions)
    expected_names = sorted(built_anims.keys())
    if exported_names != expected_names:
        raise RuntimeError(f"Exported actions mismatch! got={exported_names}, expected={expected_names}")
    re_arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    re_arm.animation_data.use_nla = False
    for tr in list(re_arm.animation_data.nla_tracks):
        re_arm.animation_data.nla_tracks.remove(tr)
    for anim_name in expected_names:
        act = bpy.data.actions[anim_name]
        _set_action(re_arm, act)
        bpy.context.scene.frame_set(int(round(act.frame_range[1] * 0.35)))
        bpy.context.view_layer.update()
        ur = re_arm.pose.bones["upperarm.r"].rotation_quaternion
        ul = re_arm.pose.bones["upperarm.l"].rotation_quaternion
        if abs(ur.w - 1.0) < 1e-4 and abs(ul.w - 1.0) < 1e-4:
            raise RuntimeError(f"Action '{anim_name}' evaluated to identity T-pose on re-import!")


def main() -> int:
    t0 = time.time()
    dst_rest, _ = _load_canonical_rest_matrices()
    hero_hips_z, _ = _measure_hero_hips_and_idle()
    print(f"[R6_ANIM] Hero hips rest Z: {hero_hips_z}")

    # Extract CC0 source clips in batched GLB imports (Quaternius UAL1 first, KayKit second)
    clips: Dict[str, List[Dict[str, Any]]] = {}
    clips.update(_extract_ual1_clips_batch([
        ("ual_sword_atk", "Sword_Attack", False),
        ("ual_sword_idle", "Sword_Idle", False),
        ("ual_spell_enter_mir", "Spell_Simple_Enter", True),
        ("ual_spell_shoot_mir", "Spell_Simple_Shoot", True),
        ("ual_spell_idle", "Spell_Simple_Idle_Loop", False),
        ("ual_interact", "Interact", False),
        ("ual_jump_start", "Jump_Start", False),
        ("ual_jump_land", "Jump_Land", False),
    ], dst_rest))
    clips.update(_extract_kaykit_clips_batch(KAYKIT_KNIGHT_GLB, [
        ("kaykit_idle", "Idle", False),
    ], dst_rest))
    clips.update(_extract_kaykit_clips_batch(KAYKIT_MED_MELEE, [
        ("kk_1h_horiz", "Melee_1H_Attack_Slice_Horizontal", False),
        ("kk_1h_diag", "Melee_1H_Attack_Slice_Diagonal", False),
        ("kk_1h_jump_chop", "Melee_1H_Attack_Jump_Chop", False),
    ], dst_rest))
    clips.update(_extract_kaykit_clips_batch(KAYKIT_MED_RANGED, [
        ("kk_magic_shoot", "Ranged_Magic_Shoot", False),
        ("kk_magic_raise", "Ranged_Magic_Raise", False),
    ], dst_rest))
    clips.update(_extract_kaykit_clips_batch(KAYKIT_MED_SIM, [
        ("kk_wave_mir", "Waving", True),
    ], dst_rest))
    clips.update(_extract_kaykit_clips_batch(KAYKIT_LRG_MELEE, [
        ("kk_lrg_2h_slam", "Melee_2H_Slam", False),
        ("kk_lrg_block", "Melee_Block", False),
    ], dst_rest))
    clips.update(_extract_kaykit_clips_batch(KAYKIT_LRG_SIM, [
        ("kk_lrg_flex", "Flexing", False),
    ], dst_rest))

    builders: List[Tuple[str, str, Callable]] = [
        ("aren", "aren_attack", build_aren_attack),
        ("aren", "aren_skill", build_aren_skill),
        ("aren", "aren_victory", build_aren_victory),
        ("baron", "baron_attack", build_baron_attack),
        ("baron", "baron_skill", build_baron_skill),
        ("baron", "baron_victory", build_baron_victory),
        ("lina", "lina_attack", build_lina_attack),
        ("lina", "lina_skill", build_lina_skill),
        ("lina", "lina_victory", build_lina_victory),
    ]

    built_anims: Dict[str, Tuple[List[Dict[str, Any]], List[Vector]]] = {}
    metrics: Dict[str, Any] = {"fps": FPS, "animations": {}}

    for cid, anim_name, fn in builders:
        seq, jump_lifts, meta = fn(clips, dst_rest)
        hips_positions, ground_audit = _ground_clamp_sequence_on_real_hero(
            cid, seq, jump_lifts, hero_hips_z[cid]
        )
        built_anims[anim_name] = (seq, hips_positions)
        metrics["animations"][anim_name] = {
            "hero": cid,
            **meta,
            "ground_audit": ground_audit,
        }
        print(
            f"[R6_ANIM] {anim_name:14s} | dur={meta['duration_sec']:.3f}s ({meta['frames']}f) | "
            f"groundZ=[{ground_audit['grounded_min_z']:.4f}, {ground_audit['grounded_max_z']:.4f}] | "
            f"span_ratio={ground_audit['max_body_span_ratio']}"
        )

    _bake_actions_and_export(built_anims, OUT_GLB)
    elapsed = round(time.time() - t0, 2)
    metrics["output_glb"] = os.path.relpath(OUT_GLB, PROJECT_ROOT).replace("\\", "/")
    metrics["file_bytes"] = os.path.getsize(OUT_GLB)
    metrics["elapsed_sec"] = elapsed

    os.makedirs(os.path.dirname(METRICS_JSON), exist_ok=True)
    with open(METRICS_JSON, "w", encoding="utf-8") as f:
        json.dump(metrics, f, ensure_ascii=False, indent=2)

    print(f"[R6_ANIM] Exported 9 actions -> {OUT_GLB} ({metrics['file_bytes']} bytes, {elapsed}s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
