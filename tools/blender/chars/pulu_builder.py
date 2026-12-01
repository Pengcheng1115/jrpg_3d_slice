"""Non-humanoid Leaf Pulu (翠叶噗噜兽) builder with 4-bone elastic jelly rig.

Specifications (docs/风格指南.md):
- Dimensions: Height 0.85 m, Width 0.95 m
- Visuals: Teardrop mint-green jelly body (#5FD38D), big glossy eyes + blush,
  top sprout stem (#78B856) with 2 warm-gold pointed leaves (#E5AE3C)
- Polycount: 1,800 - 3,500 tris
- Rig: 4-bone elastic hierarchy (Root -> SquashBase -> BodyTop -> LeafTip)
- Animations: idle, walk, attack, hit, death
"""

import math
import bmesh
import bpy
from mathutils import Vector, Euler, Quaternion

from palette_and_textures import (
    SLOT_SKIN,
    SLOT_SECONDARY,
    SLOT_WOOD,
    CHAR_TEXTURE_SPECS,
    generate_character_texture,
    create_toon_base_material,
)
from mesh_utils import (
    ensure_slot_layer,
    tag_faces,
    add_uv_sphere_deformed,
    add_loft_tube,
    add_tapered_strand,
    unwrap_and_finalize_mesh,
)


PULU_BONE_NAMES = ["Root", "SquashBase", "BodyTop", "LeafTip"]
PULU_ANIM_NAMES = ["idle", "walk", "attack", "hit", "death"]


def _build_pulu_mesh(bm):
    """Build teardrop jelly body (width 0.95m) + top sprout & two golden leaves (total height 0.85m)."""
    # Teardrop body: height ~0.64m, max width 0.95m (rx=0.475, ry=0.460)
    def _teardrop_deform(px, py, pz, nx, ny, nz):
        # Normalized height t in [0, 1] from nz in [-1, +1]
        t = (nz + 1.0) * 0.5
        # Teardrop horizontal taper: wider plump base (peaking at t ~ 0.28), tapering to rounded tip
        if t < 0.28:
            # Flatten bottom slightly so it rests cleanly on Z=0
            width_scale = 0.72 + 0.28 * math.sin((t / 0.28) * math.pi * 0.5)
        else:
            u = (t - 0.28) / 0.72
            width_scale = math.cos(u * math.pi * 0.44) ** 1.15
        px *= width_scale
        py *= width_scale

        # Flatten very bottom gently to avoid floating rim
        pz_shifted = t * 0.64
        if t < 0.08:
            pz_shifted *= 0.65
        return px, py, pz_shifted

    # 44x28 UV sphere -> ~2,420 tris for smooth plump silhouette
    _, body_faces = add_uv_sphere_deformed(
        bm,
        center=(0.0, 0.0, 0.0),
        radii=(0.475, 0.460, 1.0),
        segs=44,
        rings=28,
        deform_fn=_teardrop_deform,
        slot_id=SLOT_SKIN,
    )

    # Tag front face area for 512x512 big cute eyes, blush & smile
    layer = ensure_slot_layer(bm)
    for f in body_faces:
        fc = f.calc_center_median()
        if fc.y > 0.14 and abs(fc.x) < 0.36 and 0.10 < fc.z < 0.56:
            f[layer] = -1

    # Green stem rising from tip of teardrop (z=0.61 -> 0.74)
    stem_rings = [
        (Vector((0.0, 0.0, 0.60)), 0.036, 0.036),
        (Vector((0.0, 0.0, 0.67)), 0.028, 0.028),
        (Vector((0.0, 0.0, 0.73)), 0.020, 0.020),
    ]
    add_loft_tube(bm, stem_rings, sides=10, cap_start=True, cap_end=True, slot_id=SLOT_WOOD)

    # Two warm-gold (#E5AE3C) sculpted pointed sprout leaves fanning left & right up to Z=0.85m
    for sx in (-1.0, 1.0):
        pts = [
            Vector((sx * 0.010, 0.0, 0.725)),
            Vector((sx * 0.085, 0.005, 0.785)),
            Vector((sx * 0.175, 0.010, 0.835)),
            Vector((sx * 0.245, 0.010, 0.850)),
        ]
        rads = [
            (0.016, 0.012),
            (0.058, 0.018),
            (0.052, 0.015),
            (0.005, 0.004),
        ]
        add_tapered_strand(bm, pts, rads, sides=8, slot_id=SLOT_SECONDARY, cross_shape="diamond")


def _create_pulu_rig(parent_root):
    arm_data = bpy.data.armatures.new("PuluRig")
    arm_obj = bpy.data.objects.new("PuluRig", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    arm_obj.parent = parent_root

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    bones_spec = [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.18), False),
        ("SquashBase", "Root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.34), True),
        ("BodyTop", "SquashBase", (0.0, 0.0, 0.34), (0.0, 0.0, 0.62), True),
        ("LeafTip", "BodyTop", (0.0, 0.0, 0.62), (0.0, 0.0, 0.85), True),
    ]
    eb_map = {}
    for bname, pname, head, tail, use_def in bones_spec:
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        eb.use_deform = use_def
        eb.align_roll(Vector((0.0, 1.0, 0.0)))
        eb_map[bname] = eb

    for bname, pname, _, _, _ in bones_spec:
        if pname:
            eb_map[bname].parent = eb_map[pname]

    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return arm_obj


def _assign_pulu_weights(mesh_obj, arm_obj):
    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    vgs = {bn: mesh_obj.vertex_groups.new(name=bn) for bn in PULU_BONE_NAMES}
    for v in mesh_obj.data.vertices:
        z = v.co.z
        if z >= 0.61:
            t = min(1.0, (z - 0.61) / 0.10)
            vgs["BodyTop"].add([v.index], 1.0 - t, "REPLACE")
            vgs["LeafTip"].add([v.index], t, "REPLACE")
        elif z >= 0.22:
            t = min(1.0, (z - 0.22) / 0.39)
            vgs["SquashBase"].add([v.index], 1.0 - 0.65 * t, "REPLACE")
            vgs["BodyTop"].add([v.index], 0.65 * t, "REPLACE")
        else:
            vgs["SquashBase"].add([v.index], 1.0, "REPLACE")


def _build_pulu_animations(arm_obj):
    """Build 5 elastic animations (idle, walk, attack, hit, death) at 60 fps."""
    bpy.context.scene.render.fps = 60

    def _reset():
        for pb in arm_obj.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
            pb.scale = (1.0, 1.0, 1.0)

    def _rot_q(bn, rx_deg, ry_deg, rz_deg):
        rest_mat = arm_obj.data.bones[bn].matrix_local.to_3x3()
        dw = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "XYZ").to_matrix()
        return (rest_mat.inverted() @ dw @ rest_mat).to_quaternion()

    def _loc_v(bn, offset_xyz):
        rest_mat = arm_obj.data.bones[bn].matrix_local.to_3x3()
        return rest_mat.inverted() @ Vector(offset_xyz)

    def _add_clip(name, keys):
        act = bpy.data.actions.new(f"Pulu_{name}")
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
                    # Blender bone local Y is world +Z, so map (sx, sy, sz)_world -> (sx, sz, sy)_bone
                    sx, sy, sz = tr["scale"]
                    pb.scale = (sx, sz, sy)
                pb.keyframe_insert("location", frame=fr)
                pb.keyframe_insert("rotation_quaternion", frame=fr)
                pb.keyframe_insert("scale", frame=fr)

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
        trk.name = name
        st = trk.strips.new(name, int(keys[0][0]), act)
        st.frame_start = keys[0][0]
        st.frame_end = keys[-1][0]
        arm_obj.animation_data.action = None
        _reset()

    # 1. idle (1.60 s = frames 1..97)
    _add_clip("idle", [
        (1, {"SquashBase": {"scale": (1.03, 1.03, 0.94)}, "LeafTip": {"rot": (4, 8, 0)}}),
        (25, {"SquashBase": {"scale": (0.97, 0.97, 1.07)}, "LeafTip": {"rot": (-8, -4, 6)}}),
        (49, {"SquashBase": {"scale": (1.04, 1.04, 0.93)}, "LeafTip": {"rot": (6, -10, 0)}}),
        (73, {"SquashBase": {"scale": (0.97, 0.97, 1.06)}, "LeafTip": {"rot": (-6, 6, -6)}}),
        (97, {"SquashBase": {"scale": (1.03, 1.03, 0.94)}, "LeafTip": {"rot": (4, 8, 0)}}),
    ])

    # 2. walk (0.75 s = frames 1..46, elastic hop cycle)
    _add_clip("walk", [
        (1, {"SquashBase": {"loc": (0, 0, 0.0), "scale": (1.10, 1.10, 0.84)}, "LeafTip": {"rot": (14, 0, 0)}}),
        (12, {"SquashBase": {"loc": (0, 0, 0.14), "scale": (0.92, 0.92, 1.18), "rot": (-10, 0, 0)}, "LeafTip": {"rot": (-18, 0, 0)}}),
        (23, {"SquashBase": {"loc": (0, 0, 0.20), "scale": (0.95, 0.95, 1.10), "rot": (0, 0, 0)}, "LeafTip": {"rot": (8, 6, 0)}}),
        (35, {"SquashBase": {"loc": (0, 0, 0.04), "scale": (1.06, 1.06, 0.90), "rot": (8, 0, 0)}, "LeafTip": {"rot": (16, -6, 0)}}),
        (46, {"SquashBase": {"loc": (0, 0, 0.0), "scale": (1.10, 1.10, 0.84)}, "LeafTip": {"rot": (14, 0, 0)}}),
    ])

    # 3. attack (0.75 s = frames 1..46, squash charge -> flying headbutt lunge)
    _add_clip("attack", [
        (1, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
        (14, {"SquashBase": {"loc": (0, -0.06, 0.0), "scale": (1.18, 1.18, 0.72), "rot": (12, 0, 0)}, "LeafTip": {"rot": (22, 0, 0)}}),
        (24, {"SquashBase": {"loc": (0, 0.34, 0.18), "scale": (0.86, 0.96, 1.24), "rot": (-28, 0, 0)}, "BodyTop": {"rot": (-12, 0, 0)}, "LeafTip": {"rot": (-28, 0, 0)}}),
        (34, {"SquashBase": {"loc": (0, 0.16, 0.0), "scale": (1.14, 1.14, 0.78), "rot": (-6, 0, 0)}, "LeafTip": {"rot": (20, 0, 0)}}),
        (46, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
    ])

    # 4. hit (0.42 s = frames 1..26, pancake squash recoil)
    _add_clip("hit", [
        (1, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
        (7, {"SquashBase": {"loc": (0, -0.14, 0.0), "scale": (1.24, 1.18, 0.66), "rot": (16, 0, 0)}, "BodyTop": {"rot": (12, 0, 0)}, "LeafTip": {"rot": (28, 10, 0)}}),
        (16, {"SquashBase": {"loc": (0, -0.04, 0.03), "scale": (0.94, 0.94, 1.10), "rot": (-6, 0, 0)}, "LeafTip": {"rot": (-16, -8, 0)}}),
        (26, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
    ])

    # 5. death (0.85 s = frames 1..52, melt puddle collapse on floor Z=0)
    _add_clip("death", [
        (1, {"SquashBase": {"scale": (1.0, 1.0, 1.0)}}),
        (16, {"SquashBase": {"scale": (1.22, 1.22, 0.62), "rot": (10, 0, 0)}, "LeafTip": {"rot": (25, 18, 0)}}),
        (36, {"SquashBase": {"scale": (1.46, 1.46, 0.26), "rot": (14, 0, 0)}, "BodyTop": {"rot": (14, 12, 0)}, "LeafTip": {"rot": (42, 30, 0)}}),
        (52, {"SquashBase": {"scale": (1.50, 1.50, 0.22), "rot": (16, 0, 0)}, "BodyTop": {"rot": (18, 16, 0)}, "LeafTip": {"rot": (48, 34, 0)}}),
    ])


def build_and_export_pulu(glb_path, tex_dir):
    """Build enemy_leaf_pulu.glb with 1024x1024 packed PNG texture & 5 animations."""
    bpy.ops.wm.read_factory_settings(use_empty=True)

    img, png_path = generate_character_texture("enemy_leaf_pulu", CHAR_TEXTURE_SPECS["enemy_leaf_pulu"], tex_dir)
    mat = create_toon_base_material("mat_enemy_leaf_pulu", img)

    char_root = bpy.data.objects.new("CharRoot", None)
    bpy.context.scene.collection.objects.link(char_root)

    bm = bmesh.new()
    _build_pulu_mesh(bm)
    mesh = bpy.data.meshes.new("enemy_leaf_pulu_Body")
    obj = bpy.data.objects.new("enemy_leaf_pulu_Body", mesh)
    bpy.context.scene.collection.objects.link(obj)

    unwrap_and_finalize_mesh(obj, bm, mat, face_z_center=0.34, face_scale_uv=0.555)

    # Ground bottom cleanly at Z=0.0
    min_z = min(v.co.z for v in mesh.vertices)
    if abs(min_z) > 1e-5:
        for v in mesh.vertices:
            v.co.z -= min_z
        mesh.update()

    # Exact scale check to guarantee 0.85m H x 0.95m W
    xs = [v.co.x for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    cur_w = max(xs) - min(xs)
    cur_h = max(zs) - min(zs)
    sx = 0.95 / max(cur_w, 0.1)
    sz = 0.85 / max(cur_h, 0.1)
    for v in mesh.vertices:
        v.co.x *= sx
        v.co.y *= sx
        v.co.z *= sz
    mesh.update()

    arm_obj = _create_pulu_rig(char_root)
    _assign_pulu_weights(obj, arm_obj)
    _build_pulu_animations(arm_obj)

    bpy.ops.object.select_all(action="DESELECT")
    char_root.select_set(True)
    arm_obj.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=True,
        export_skins=True,
        export_def_bones=False,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_anim_slide_to_zero=True,
        export_optimize_animation_size=True,
        export_rest_position_armature=True,
    )

    mesh.calc_loop_triangles()
    return {
        "char_id": "enemy_leaf_pulu",
        "glb_path": glb_path,
        "tex_path": png_path,
        "tris": len(mesh.loop_triangles),
        "target_height": 0.85,
        "target_width": 0.95,
    }
