"""Process Quaternius legacy CC0 Slime and Bat for Round 2 mixed monster experiment.

Source: third_party_packs/quaternius/Monster Pack Animated by Quaternius.zip
  - Blend/Slime.blend -> godot_project/assets/monsters_v2/quat_legacy_slime.glb (~0.90m high)
  - Blend/Bat.blend   -> godot_project/assets/monsters_v2/quat_legacy_bat.glb   (~1.05m high)

Fixes:
  1. Removes legacy Blender 2.7x duplicate BSDF/Output nodes & forces OPAQUE (Alpha=1.0).
  2. Shifts colors toward KayKit palette (Slime Mint #5FD38D + Umber Ink eyes; Bat Slate-Blue #4A6B82 + Warm Sandstone belly + Madder Coral nose + Gold eyes).
  3. Unifies Bat's separate EyeArmature directly onto BatArmature 'Face' bone.
  4. Rotates Slime -90 deg Z so front faces -Y Blender (+Z Godot), matching Bat & KayKit.
  5. Scales & grounds rest pose to exact min_y_godot = 0.0 and scales bone location fcurves proportionally.
  6. Preserves original clips and adds lowercase NLA aliases: idle, walk, attack, hit, death.
"""

import math
import os
import tempfile
import time
import zipfile
import bmesh
import bpy
import mathutils

from anim_and_export_utils import add_lowercase_nla_aliases, audit_glb, export_clean_glb


def _srgb_to_linear_channel(c):
    c = c / 255.0
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def _srgb_to_linear_rgba(rgb_255):
    return (
        _srgb_to_linear_channel(rgb_255[0]),
        _srgb_to_linear_channel(rgb_255[1]),
        _srgb_to_linear_channel(rgb_255[2]),
        1.0,
    )


def _rebuild_opaque_kaykit_material(mat, rgb_255):
    if hasattr(mat, "use_nodes") and not mat.use_nodes:
        mat.use_nodes = True
    if hasattr(mat, "blend_method"):
        mat.blend_method = "OPAQUE"
    if hasattr(mat, "surface_render_method"):
        mat.surface_render_method = "DITHERED"

    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = _srgb_to_linear_rgba(rgb_255)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.90
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.12
    if "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = 1.0
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])


def _extract_blend_from_zip(project_root, inner_rel_path):
    zip_path = os.path.join(project_root, "third_party_packs", "quaternius", "Monster Pack Animated by Quaternius.zip")
    extract_dir = os.path.join(tempfile.gettempdir(), "jrpg_quaternius_monsters_cache")
    target = os.path.join(extract_dir, inner_rel_path)
    if not os.path.exists(target):
        os.makedirs(extract_dir, exist_ok=True)
        with zipfile.ZipFile(zip_path) as zf:
            zf.extract(inner_rel_path, extract_dir)
    return target


def _scale_all_action_locations(scale_factor):
    """Scale all pose bone location fcurve values by scale_factor across Blender 5.2 slotted actions."""
    for act in bpy.data.actions:
        if hasattr(act, "layers"):
            for lay in act.layers:
                for st in lay.strips:
                    for slot in act.slots:
                        cb = st.channelbag(slot)
                        if cb is None:
                            continue
                        for fc in cb.fcurves:
                            if fc.data_path.endswith("location"):
                                for kp in fc.keyframe_points:
                                    kp.co.y *= scale_factor
                                    kp.handle_left.y *= scale_factor
                                    kp.handle_right.y *= scale_factor
                                fc.update()


def _ensure_object_mode(obj=None):
    if obj is not None:
        bpy.context.view_layer.objects.active = obj
    if bpy.context.active_object is not None and bpy.context.active_object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")


def _bake_armature_scale_rot_and_ground(arm, mesh_objs, target_height_m, rot_z_deg=0.0):
    """Apply Z rotation and uniform scale cleanly, shift rest Z so min_z == 0, and scale loc curves."""
    for obj in [arm] + list(mesh_objs):
        _ensure_object_mode(obj)
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()

    # Temporarily unparent meshes keeping world transform so arm & meshes never double-apply
    for m in mesh_objs:
        mw = m.matrix_world.copy()
        m.parent = None
        m.matrix_world = mw

    if abs(rot_z_deg) > 1e-4:
        rot_mat = mathutils.Euler((0.0, 0.0, math.radians(rot_z_deg)), "XYZ").to_matrix().to_4x4()
        arm.matrix_world = rot_mat @ arm.matrix_world
        for m in mesh_objs:
            m.matrix_world = rot_mat @ m.matrix_world
        bpy.context.view_layer.update()

        for obj in [arm] + list(mesh_objs):
            bpy.ops.object.select_all(action="DESELECT")
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

    # Measure world Z bounds in REST pose
    zs = []
    for m in mesh_objs:
        for v in m.data.vertices:
            zs.append((m.matrix_world @ v.co).z)
    raw_min_z = min(zs)
    raw_h = max(zs) - raw_min_z
    s = target_height_m / max(raw_h, 1e-4)

    # Apply uniform scale cleanly to arm and meshes independently, then scale location fcurves
    for obj in [arm] + list(mesh_objs):
        obj.scale = (obj.scale.x * s, obj.scale.y * s, obj.scale.z * s)
        obj.location = (obj.location.x * s, obj.location.y * s, obj.location.z * s)
    bpy.context.view_layer.update()

    for obj in [arm] + list(mesh_objs):
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    _scale_all_action_locations(s)

    # Re-measure Z and shift meshes + edit_bones down by min_z so rest bottom sits exactly at z=0.0
    zs2 = []
    for m in mesh_objs:
        for v in m.data.vertices:
            zs2.append(v.co.z)
    shift_z = -min(zs2)

    if abs(shift_z) > 1e-5:
        for m in mesh_objs:
            for v in m.data.vertices:
                v.co.z += shift_z
            m.data.update()
        bpy.ops.object.select_all(action="DESELECT")
        arm.select_set(True)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode="EDIT")
        for eb in arm.data.edit_bones:
            eb.head.z += shift_z
            eb.tail.z += shift_z
        bpy.ops.object.mode_set(mode="OBJECT")

    # Re-parent meshes back onto arm cleanly
    for m in mesh_objs:
        m.parent = arm
        m.parent_type = "OBJECT"
        m.matrix_local = mathutils.Matrix.Identity(4)

    arm.data.pose_position = "POSE"
    bpy.context.view_layer.update()
    return s


def _ensure_all_actions_on_nla(arm):
    """Push all existing actions onto arm NLA tracks if none exist yet."""
    if not arm.animation_data:
        arm.animation_data_create()
    existing = {t.name for t in arm.animation_data.nla_tracks}
    for act in list(bpy.data.actions):
        if act.name in existing:
            continue
        t = arm.animation_data.nla_tracks.new()
        t.name = act.name
        fr = act.frame_range
        st = t.strips.new(act.name, int(round(fr[0])), act)
        st.name = act.name
        st.action_frame_start = fr[0]
        st.action_frame_end = fr[1]
        if hasattr(st, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
            st.action_slot = act.slots[0]


def _synthesize_slime_hit_action(arm):
    """Create a snappy squash-and-knockback 'hit' action for Quaternius Slime."""
    if "hit" in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions["hit"])
    act = bpy.data.actions.new(name="hit")
    arm.animation_data.action = act
    arm.animation_data.action_slot = act.slots.new(id_type="OBJECT", name=arm.name) if hasattr(act, "slots") and len(act.slots) == 0 else (act.slots[0] if hasattr(act, "slots") else None)

    pb_body = arm.pose.bones.get("Body")
    pb_head = arm.pose.bones.get("Head")
    if pb_body is None:
        return act

    def _key_pose(frame, body_loc, body_scale, head_rot_x):
        bpy.context.scene.frame_set(frame)
        pb_body.location = body_loc
        pb_body.scale = body_scale
        pb_body.keyframe_insert(data_path="location", frame=frame)
        pb_body.keyframe_insert(data_path="scale", frame=frame)
        if pb_head is not None:
            pb_head.rotation_mode = "XYZ"
            pb_head.rotation_euler = (head_rot_x, 0.0, 0.0)
            pb_head.keyframe_insert(data_path="rotation_euler", frame=frame)

    _key_pose(0, (0.0, 0.0, 0.0), (1.0, 1.0, 1.0), 0.0)
    _key_pose(4, (0.0, 0.08, -0.06), (1.22, 1.22, 0.72), math.radians(-18.0))
    _key_pose(10, (0.0, -0.02, 0.02), (0.94, 0.94, 1.08), math.radians(6.0))
    _key_pose(15, (0.0, 0.0, 0.0), (1.0, 1.0, 1.0), 0.0)
    return act


def build_quat_legacy_slime(project_root, out_glb_path):
    t0 = time.time()
    blend_path = _extract_blend_from_zip(project_root, "Blend/Slime.blend")
    bpy.ops.wm.open_mainfile(filepath=blend_path)
    _ensure_object_mode(bpy.data.objects["Armature"])

    # Remove default Light/Camera from .blend if present
    for o in list(bpy.data.objects):
        if o.type not in ("ARMATURE", "MESH"):
            bpy.data.objects.remove(o, do_unlink=True)

    arm = bpy.data.objects["Armature"]
    slime = bpy.data.objects["Slime"]

    # Recolor to KayKit Slime Mint #58C984 & Umber Ink #2A1E1B, OPAQUE
    if "Body" in bpy.data.materials:
        _rebuild_opaque_kaykit_material(bpy.data.materials["Body"], (86, 198, 130))
    if "Eyes" in bpy.data.materials:
        _rebuild_opaque_kaykit_material(bpy.data.materials["Eyes"], (42, 30, 27))

    for p in slime.data.polygons:
        p.use_smooth = True

    # Slime.blend eyes face +X -> rotate -90 deg Z so front faces -Y Blender (+Z Godot), scale to 0.90m
    scale_used = _bake_armature_scale_rot_and_ground(arm, [slime], target_height_m=0.90, rot_z_deg=-90.0)

    _ensure_all_actions_on_nla(arm)
    alias_map = {
        "idle": "Slime_Idle",
        "walk": "Slime_Walk",
        "attack": "Slime_Attack",
        "death": "Slime_Death",
    }
    add_lowercase_nla_aliases(arm, alias_map=alias_map)

    # Add synthesized 'hit' clip onto NLA
    hit_act = _synthesize_slime_hit_action(arm)
    t_hit = arm.animation_data.nla_tracks.new()
    t_hit.name = "hit"
    st_hit = t_hit.strips.new("hit", 0, hit_act)
    st_hit.name = "hit"
    st_hit.action_frame_start = 0.0
    st_hit.action_frame_end = 15.0
    if hasattr(st_hit, "action_slot") and hasattr(hit_act, "slots") and len(hit_act.slots) > 0:
        st_hit.action_slot = hit_act.slots[0]

    # Reset pose & select idle as active preview
    arm.animation_data.action = bpy.data.actions["idle"]
    if hasattr(arm.animation_data, "action_slot") and len(bpy.data.actions["idle"].slots) > 0:
        arm.animation_data.action_slot = bpy.data.actions["idle"].slots[0]
    bpy.context.scene.frame_set(0)

    export_clean_glb(out_glb_path)
    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "attack", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["scale_factor_from_blend"] = round(scale_used, 4)
    audit["method"] = "Quaternius CC0 Slime.blend -> fixed OPAQUE material + KayKit #5FD38D/#2A1E1B palette + -90Z front alignment + 0.90m scale + NLA aliases"
    return audit


def build_quat_legacy_bat(project_root, out_glb_path):
    t0 = time.time()
    blend_path = _extract_blend_from_zip(project_root, "Blend/Bat.blend")
    bpy.ops.wm.open_mainfile(filepath=blend_path)
    _ensure_object_mode(bpy.data.objects["BatArmature"])

    for o in list(bpy.data.objects):
        if o.type not in ("ARMATURE", "MESH"):
            bpy.data.objects.remove(o, do_unlink=True)

    bat_arm = bpy.data.objects["BatArmature"]
    eye_arm = bpy.data.objects.get("EyeArmature")
    bat = bpy.data.objects["Bat"]
    eyes = bpy.data.objects["Eyes"]

    # Put BatArmature in REST pose so Eyes world position aligns cleanly with Bat head/face sockets
    bat_arm.data.pose_position = "REST"
    bpy.context.view_layer.update()

    # Bake Bat & Eyes world transforms into local mesh vertices relative to BatArmature
    # First evaluate Eyes world matrix in rest pose
    eyes_world = eyes.matrix_world.copy()
    bat_arm_inv = bat_arm.matrix_world.inverted()
    eyes_rel_mat = bat_arm_inv @ eyes_world

    # Unparent Eyes from EyeArmature, apply relative transform directly to vertices, attach to BatArmature 'Face' bone
    eyes.parent = None
    for mod in list(eyes.modifiers):
        if mod.type == "ARMATURE":
            eyes.modifiers.remove(mod)
    eyes.data.transform(eyes_rel_mat)
    eyes.matrix_world = bat_arm.matrix_world.copy()
    eyes.vertex_groups.clear()
    vg_face = eyes.vertex_groups.new(name="Face")
    vg_face.add([v.index for v in eyes.data.vertices], 1.0, "REPLACE")
    eyes.parent = bat_arm
    arm_mod = eyes.modifiers.new(name="Armature", type="ARMATURE")
    arm_mod.object = bat_arm

    if eye_arm is not None:
        bpy.data.objects.remove(eye_arm, do_unlink=True)

    # Also bake Bat mesh offset (0, -0.129, 2.436) cleanly into vertices so Bat origin == BatArmature origin
    bat_rel_mat = bat_arm_inv @ bat.matrix_world.copy()
    bat.data.transform(bat_rel_mat)
    bat.matrix_world = bat_arm.matrix_world.copy()

    # Recolor Bat materials toward KayKit palette (OPAQUE, bright readable storybook tones)
    mat_colors = {
        "Main": (92, 128, 162),     # Bright KayKit Slate Blue #5C80A2
        "Black": (62, 58, 78),      # Slate Umber #3E3A4E (never dead black!)
        "Belly": (222, 203, 177),   # Warm Sandstone #DECBB1
        "Nose": (201, 59, 75),      # Madder Crimson #C93B4B
        "Eyes": (246, 204, 82),     # Warm Brass Gold #F6CC52 (readable against slate body!)
    }
    for mname, col in mat_colors.items():
        if mname in bpy.data.materials:
            _rebuild_opaque_kaykit_material(bpy.data.materials[mname], col)

    for m_obj in (bat, eyes):
        for p in m_obj.data.polygons:
            p.use_smooth = True

    # Bat already faces -Y in Blender (+Z in Godot); scale to ~1.05m height and ground rest pose min_z = 0
    scale_used = _bake_armature_scale_rot_and_ground(bat_arm, [bat, eyes], target_height_m=1.05, rot_z_deg=0.0)

    _ensure_all_actions_on_nla(bat_arm)
    alias_map = {
        "idle": "Bat_Flying",
        "walk": "Bat_Flying",
        "attack": "Bat_Attack",
        "hit": "Bat_Hit",
        "death": "Bat_Death",
    }
    add_lowercase_nla_aliases(bat_arm, alias_map=alias_map)

    bat_arm.animation_data.action = bpy.data.actions["idle"]
    if hasattr(bat_arm.animation_data, "action_slot") and len(bpy.data.actions["idle"].slots) > 0:
        bat_arm.animation_data.action_slot = bpy.data.actions["idle"].slots[0]
    bpy.context.scene.frame_set(0)

    export_clean_glb(out_glb_path)
    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "attack", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["scale_factor_from_blend"] = round(scale_used, 4)
    audit["method"] = "Quaternius CC0 Bat.blend -> merged EyeArmature onto Face bone + fixed OPAQUE material + KayKit #4A6B82/#DECBB1/#C93B4B palette + 1.05m scale + NLA aliases"
    return audit
