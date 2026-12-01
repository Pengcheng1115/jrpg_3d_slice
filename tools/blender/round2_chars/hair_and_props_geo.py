"""KayKit-style rounded beveled procedural hair, beards, aprons, and props in Blender 5.2.1.

All coordinates are in KayKit native character space (1.0x):
- Front of character faces -Y in Blender (which exports to +Z in Godot).
- Left of character is +X, Right of character is -X.
- Base head sphere spans roughly x=[-0.45, 0.45], y=[-0.46, 0.44], z=[1.23, 2.00].
- Ears sit at x=+-0.46, y=[-0.04, 0.08], z=[1.36, 1.66].
- Eyes sit around x=+-0.19, y=-0.45, z=[1.55, 1.69]; eyebrows around z=1.74.
- Nose protrudes to y=-0.53 at z=[1.46, 1.72].
"""

import math
import bmesh
import bpy
import mathutils


def _uv_bounds_for_cell(cx, cy, margin=0.14):
    """Return (u0, v0, u1, v1) inside cell (cx in 0..7, cy in 0..3 top-down)."""
    cu0 = cx / 8.0
    cu1 = (cx + 1) / 8.0
    cv1 = 1.0 - (cy / 4.0)
    cv0 = 1.0 - ((cy + 1) / 4.0)
    du = (cu1 - cu0) * margin
    dv = (cv1 - cv0) * margin
    return (cu0 + du, cv0 + dv, cu1 - du, cv1 - dv)


def map_mesh_uv_to_cell(obj, cx, cy, z_range=None):
    """Map all faces of obj into swatch cell (cx, cy) with subtle vertical V gradient."""
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv_lay = me.uv_layers.active
    u0, v0, u1, v1 = _uv_bounds_for_cell(cx, cy, margin=0.15)
    u_mid = 0.5 * (u0 + u1)
    zs = [v.co.z for v in me.vertices] if me.vertices else [0.0, 1.0]
    zmin = z_range[0] if z_range else min(zs)
    zmax = z_range[1] if z_range else max(zs)
    span = max(zmax - zmin, 1e-4)

    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            z = me.vertices[vi].co.z
            t = max(0.0, min(1.0, (z - zmin) / span))
            uv_lay.data[li].uv = (u_mid, v0 + t * (v1 - v0))


def _new_mesh_obj(name, bm, material, cx, cy, smooth=True, bevel_width=0.0, bevel_segs=2, subsurf_lvl=0):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()

    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)

    if bevel_width > 0.0:
        bev = obj.modifiers.new(name="Bevel", type="BEVEL")
        bev.width = bevel_width
        bev.segments = bevel_segs
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(32.0)

    if subsurf_lvl > 0:
        sub = obj.modifiers.new(name="Subsurf", type="SUBSURF")
        sub.levels = subsurf_lvl
        sub.render_levels = subsurf_lvl

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.select_set(False)

    # Consistent outward normals & smooth shading matching KayKit rounded aesthetic
    bm2 = bmesh.new()
    bm2.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces)
    bm2.to_mesh(obj.data)
    bm2.free()

    for p in obj.data.polygons:
        p.use_smooth = smooth

    if material is not None:
        obj.data.materials.append(material)
    map_mesh_uv_to_cell(obj, cx, cy)
    return obj


def _add_ellipsoid(bm, center, radii, rot_euler=(0.0, 0.0, 0.0), u_segs=16, v_segs=10):
    """Add a smooth UV-sphere scaled to ellipsoid radii at center."""
    mat = mathutils.Matrix.Translation(center) @ mathutils.Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    scale_mat = mathutils.Matrix.Diagonal((radii[0], radii[1], radii[2], 1.0))
    bmesh.ops.create_uvsphere(
        bm,
        u_segments=u_segs,
        v_segments=v_segs,
        radius=1.0,
        matrix=mat @ scale_mat,
    )


def _add_tapered_strand(bm, points_radii, segs=10, cap_ends=True):
    """Create a smooth rounded tapered hair/beard strand along a 3D polyline [(pos, rx, ry), ...]."""
    rings = []
    n = len(points_radii)
    for i, (pt, rx, ry) in enumerate(points_radii):
        p = mathutils.Vector(pt)
        if i == 0:
            tangent = (mathutils.Vector(points_radii[1][0]) - p).normalized()
        elif i == n - 1:
            tangent = (p - mathutils.Vector(points_radii[i - 1][0])).normalized()
        else:
            tangent = (mathutils.Vector(points_radii[i + 1][0]) - mathutils.Vector(points_radii[i - 1][0])).normalized()

        if tangent.length < 1e-6:
            tangent = mathutils.Vector((0.0, 0.0, -1.0))
        up_ref = mathutils.Vector((0.0, -1.0, 0.0)) if abs(tangent.y) < 0.9 else mathutils.Vector((1.0, 0.0, 0.0))
        side_x = tangent.cross(up_ref).normalized()
        side_y = side_x.cross(tangent).normalized()

        ring_verts = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            offset = side_x * (math.cos(ang) * rx) + side_y * (math.sin(ang) * ry)
            v = bm.verts.new(p + offset)
            ring_verts.append(v)
        rings.append(ring_verts)

    for i in range(n - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    if cap_ends and len(rings) >= 2:
        # Tapered tip caps
        p_start = mathutils.Vector(points_radii[0][0])
        t0 = (mathutils.Vector(points_radii[1][0]) - p_start).normalized()
        v_cap0 = bm.verts.new(p_start - t0 * (points_radii[0][1] * 0.5))
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rings[0][sn], rings[0][s], v_cap0))

        p_end = mathutils.Vector(points_radii[-1][0])
        t1 = (p_end - mathutils.Vector(points_radii[-2][0])).normalized()
        v_cap1 = bm.verts.new(p_end + t1 * (points_radii[-1][1] * 0.7))
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rings[-1][s], rings[-1][sn], v_cap1))


def bind_rigid_to_bone(obj, rig, bone_name):
    """Parent obj to rig with Armature modifier and 1.0 vertex weight on bone_name."""
    obj.parent = rig
    obj.parent_type = "OBJECT"
    vg = obj.vertex_groups.new(name=bone_name)
    all_idx = [v.index for v in obj.data.vertices]
    if all_idx:
        vg.add(all_idx, 1.0, "REPLACE")
    arm_mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    arm_mod.object = rig
    return obj


def copy_nearest_weights_from_mesh(obj, ref_mesh_obj, rig):
    """Bind obj to rig by copying nearest-vertex weights from ref_mesh_obj."""
    obj.parent = rig
    obj.parent_type = "OBJECT"
    ref_verts = ref_mesh_obj.data.vertices
    ref_vgs = ref_mesh_obj.vertex_groups
    vg_map = {}

    for v in obj.data.vertices:
        best_dist = 1e9
        best_rv = None
        for rv in ref_verts:
            d = (v.co - rv.co).length_squared
            if d < best_dist:
                best_dist = d
                best_rv = rv
        if best_rv is None:
            continue
        for g in best_rv.groups:
            if g.weight < 0.01:
                continue
            gname = ref_vgs[g.group].name
            if gname not in vg_map:
                vg_map[gname] = obj.vertex_groups.new(name=gname)
            vg_map[gname].add([v.index], g.weight, "REPLACE")

    arm_mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    arm_mod.object = rig
    return obj


def attach_prop_to_handslot(obj, rig, bone_name, local_offset=(0.0, 0.0, 0.0), local_euler=(0.0, 0.0, 0.0)):
    """Parent a rigid weapon/prop mesh directly to handslot.l or handslot.r (KayKit convention)."""
    obj.parent = rig
    obj.parent_type = "BONE"
    obj.parent_bone = bone_name
    # In Blender, bone-parented objects sit relative to bone tail unless adjusted;
    # KayKit offsets handslot props from bone tail -> match KayKit weapon offset convention.
    bone = rig.data.bones[bone_name]
    bone_len = (bone.tail_local - bone.head_local).length
    obj.location = (local_offset[0], local_offset[1] - bone_len, local_offset[2])
    obj.rotation_mode = "XYZ"
    obj.rotation_euler = local_euler
    return obj


# ---------------------------------------------------------------------------
# 1. Aren: Fluffy Amber-Brown Protagonist Short Hair
# ---------------------------------------------------------------------------
def build_aren_hair(rig, mat, hair_cell=(1, 0)):
    """Rounded KayKit-style fluffy amber-brown short boy hair bound to 'head'."""
    bm = bmesh.new()

    # Main smooth skull hair cap (sits snugly over upper head above z=1.68)
    _add_ellipsoid(bm, (0.0, 0.02, 1.84), (0.485, 0.495, 0.34), u_segs=20, v_segs=12)

    # Back & nape fluffy volume (stops cleanly above collar z=1.35)
    _add_ellipsoid(bm, (0.0, 0.25, 1.62), (0.44, 0.27, 0.29), u_segs=18, v_segs=10)
    for sx in (-1.0, 1.0):
        _add_ellipsoid(bm, (sx * 0.36, 0.16, 1.63), (0.16, 0.21, 0.25), rot_euler=(0.1, 0.0, sx * 0.25), u_segs=14, v_segs=8)

    # Sideburns framing ears cleanly (in front of ears y=-0.16..-0.05)
    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.44, -0.08, 1.82), 0.10, 0.09),
            ((sx * 0.45, -0.14, 1.65), 0.09, 0.08),
            ((sx * 0.43, -0.16, 1.48), 0.06, 0.06),
            ((sx * 0.40, -0.16, 1.38), 0.02, 0.03),
        ], segs=10)

    # Swept layered hero bangs (high enough at z >= 1.79 to show big eyes & eyebrows clearly!)
    bangs = [
        # Center-left sweeping tuft
        [((-0.05, -0.43, 1.98), 0.13, 0.09), ((-0.14, -0.48, 1.88), 0.12, 0.08), ((-0.22, -0.46, 1.78), 0.06, 0.05)],
        # Center hero cowlick / parted lock
        [((0.05, -0.43, 1.99), 0.12, 0.09), ((0.02, -0.50, 1.90), 0.10, 0.07), ((-0.04, -0.49, 1.80), 0.04, 0.04)],
        # Right sweeping lock
        [((0.16, -0.41, 1.96), 0.13, 0.09), ((0.27, -0.44, 1.86), 0.11, 0.08), ((0.35, -0.39, 1.76), 0.05, 0.04)],
        # Outer left temple lock
        [((-0.26, -0.36, 1.93), 0.12, 0.09), ((-0.37, -0.34, 1.82), 0.10, 0.07), ((-0.42, -0.27, 1.70), 0.05, 0.04)],
        # Outer right temple lock
        [((0.28, -0.35, 1.93), 0.11, 0.08), ((0.39, -0.32, 1.82), 0.09, 0.07), ((0.43, -0.25, 1.70), 0.04, 0.04)],
    ]
    for pts in bangs:
        _add_tapered_strand(bm, pts, segs=10)

    # Fluffy spiky crown tufts (rounded boyish hero silhouette at top/back)
    tufts = [
        [((0.0, -0.10, 2.13), 0.14, 0.11), ((0.04, -0.18, 2.25), 0.09, 0.08), ((0.06, -0.24, 2.34), 0.03, 0.03)],
        [((-0.18, 0.04, 2.10), 0.14, 0.11), ((-0.26, 0.12, 2.22), 0.09, 0.08), ((-0.31, 0.18, 2.30), 0.03, 0.03)],
        [((0.18, 0.04, 2.10), 0.14, 0.11), ((0.26, 0.12, 2.22), 0.09, 0.08), ((0.31, 0.18, 2.30), 0.03, 0.03)],
        [((0.0, 0.24, 2.04), 0.16, 0.12), ((0.0, 0.36, 2.12), 0.10, 0.08), ((0.0, 0.44, 2.18), 0.03, 0.03)],
    ]
    for pts in tufts:
        _add_tapered_strand(bm, pts, segs=10)

    obj = _new_mesh_obj("Aren_Hair", bm, mat, hair_cell[0], hair_cell[1], smooth=True)
    return bind_rigid_to_bone(obj, rig, "head")


# ---------------------------------------------------------------------------
# 2. Lina: Light Blonde Twin-Tails + Madder Crimson Hair Ribbons
# ---------------------------------------------------------------------------
def build_lina_hair(rig, mat, hair_cell=(1, 0), ribbon_cell=(2, 1)):
    """Rounded KayKit-style light-blonde twin-tails + crimson ribbons bound to 'head'."""
    bm = bmesh.new()

    # Smooth hair crown cap
    _add_ellipsoid(bm, (0.0, 0.02, 1.85), (0.475, 0.485, 0.33), u_segs=20, v_segs=12)
    # Soft back bob covering nape
    _add_ellipsoid(bm, (0.0, 0.26, 1.56), (0.43, 0.25, 0.31), u_segs=18, v_segs=10)

    # Gently parted maiden bangs + cute cheek-framing side locks
    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.06, -0.43, 1.98), 0.13, 0.08),
            ((sx * 0.19, -0.45, 1.88), 0.12, 0.07),
            ((sx * 0.31, -0.40, 1.77), 0.08, 0.06),
            ((sx * 0.36, -0.34, 1.66), 0.03, 0.03),
        ], segs=10)
        # Side curls in front of ears
        _add_tapered_strand(bm, [
            ((sx * 0.40, -0.14, 1.84), 0.09, 0.09),
            ((sx * 0.43, -0.20, 1.63), 0.09, 0.08),
            ((sx * 0.42, -0.21, 1.43), 0.07, 0.07),
            ((sx * 0.38, -0.20, 1.30), 0.03, 0.03),
        ], segs=10)

    # Voluminous twin-tails sweeping down left & right
    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.44, 0.08, 1.84), 0.12, 0.12),
            ((sx * 0.56, 0.13, 1.70), 0.15, 0.14),
            ((sx * 0.61, 0.16, 1.48), 0.16, 0.15),
            ((sx * 0.60, 0.18, 1.24), 0.13, 0.13),
            ((sx * 0.54, 0.20, 1.06), 0.07, 0.07),
            ((sx * 0.49, 0.21, 0.96), 0.02, 0.02),
        ], segs=12)

    hair_obj = _new_mesh_obj("Lina_Hair", bm, mat, hair_cell[0], hair_cell[1], smooth=True)
    bind_rigid_to_bone(hair_obj, rig, "head")

    # Crimson hair ribbons tied around twin-tail bases
    bm_r = bmesh.new()
    for sx in (-1.0, 1.0):
        center = (sx * 0.47, 0.09, 1.83)
        _add_ellipsoid(bm_r, center, (0.09, 0.13, 0.13), rot_euler=(0.0, sx * 0.4, 0.0), u_segs=14, v_segs=8)
        # Twin bow loops
        _add_ellipsoid(bm_r, (sx * 0.50, 0.00, 1.91), (0.06, 0.08, 0.055), rot_euler=(0.4, sx * 0.3, -sx * 0.3), u_segs=12, v_segs=8)
        _add_ellipsoid(bm_r, (sx * 0.50, 0.18, 1.91), (0.06, 0.08, 0.055), rot_euler=(-0.4, sx * 0.3, sx * 0.3), u_segs=12, v_segs=8)
    rib_obj = _new_mesh_obj("Lina_HairRibbons", bm_r, mat, ribbon_cell[0], ribbon_cell[1], smooth=True)
    bind_rigid_to_bone(rib_obj, rig, "head")
    return [hair_obj, rib_obj]


# ---------------------------------------------------------------------------
# 3. Morris: Fluffy White Hair, Bushy White Eyebrows, Mustache, Beard & Cane
# ---------------------------------------------------------------------------
def build_morris_hair_and_beard(rig, mat, hair_cell=(1, 0)):
    """Rounded KayKit-style white hair, bushy eyebrows, mustache & beard bound to 'head'."""
    bm = bmesh.new()

    # Dignified silver-white side & back hair (slightly higher forehead hairline)
    _add_ellipsoid(bm, (0.0, 0.07, 1.88), (0.475, 0.455, 0.30), u_segs=20, v_segs=12)
    _add_ellipsoid(bm, (0.0, 0.25, 1.62), (0.44, 0.26, 0.28), u_segs=16, v_segs=10)
    # Soft side hair puffs above ears
    for sx in (-1.0, 1.0):
        _add_ellipsoid(bm, (sx * 0.43, -0.02, 1.72), (0.12, 0.20, 0.16), u_segs=14, v_segs=8)
        _add_ellipsoid(bm, (sx * 0.20, -0.35, 1.93), (0.16, 0.11, 0.09), rot_euler=(0.0, 0.0, -sx * 0.35), u_segs=12, v_segs=8)

    # Bushy kindly white eyebrows (sitting right above his smiling crescent eyes at z=1.74)
    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.09, -0.45, 1.72), 0.042, 0.036),
            ((sx * 0.19, -0.45, 1.755), 0.048, 0.042),
            ((sx * 0.30, -0.40, 1.725), 0.038, 0.032),
        ], segs=10)

    # Fluffy handlebar/walrus white mustache (cleanly below nose at y=-0.47, z=1.44..1.49)
    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((0.0, -0.47, 1.455), 0.058, 0.052),
            ((sx * 0.10, -0.47, 1.465), 0.068, 0.058),
            ((sx * 0.21, -0.43, 1.435), 0.062, 0.052),
            ((sx * 0.29, -0.37, 1.385), 0.038, 0.035),
        ], segs=10)

    # Full rounded fluffy white beard covering chin/jaw cleanly without hiding smiling mouth center
    _add_ellipsoid(bm, (0.0, -0.35, 1.24), (0.25, 0.17, 0.17), u_segs=16, v_segs=10)
    _add_ellipsoid(bm, (0.0, -0.37, 1.13), (0.16, 0.13, 0.13), u_segs=14, v_segs=8)
    for sx in (-1.0, 1.0):
        _add_ellipsoid(bm, (sx * 0.25, -0.29, 1.31), (0.11, 0.13, 0.13), u_segs=12, v_segs=8)

    obj = _new_mesh_obj("Morris_HairAndBeard", bm, mat, hair_cell[0], hair_cell[1], smooth=True)
    return bind_rigid_to_bone(obj, rig, "head")


def build_wooden_cane(rig, mat, wood_cell=(5, 1), gold_cell=(3, 1)):
    """KayKit-style beveled wooden walking cane with brass knob mounted to handslot.r."""
    bm_w = bmesh.new()
    # Shaft oriented along Z like KayKit weapons (grip at origin, tip down, knob up)
    bmesh.ops.create_cone(
        bm_w, cap_ends=True, cap_tris=False, segments=12,
        radius1=0.042, radius2=0.052, depth=1.18,
        matrix=mathutils.Matrix.Translation((0.0, 0.0, -0.46)),
    )
    # Curved crook / collar under knob
    bmesh.ops.create_cone(
        bm_w, cap_ends=True, cap_tris=False, segments=12,
        radius1=0.058, radius2=0.066, depth=0.10,
        matrix=mathutils.Matrix.Translation((0.0, 0.0, 0.15)),
    )
    shaft = _new_mesh_obj("Morris_CaneShaft", bm_w, mat, wood_cell[0], wood_cell[1], smooth=True, bevel_width=0.008)

    bm_g = bmesh.new()
    _add_ellipsoid(bm_g, (0.0, 0.0, 0.24), (0.088, 0.088, 0.082), u_segs=14, v_segs=10)
    knob = _new_mesh_obj("Morris_CaneKnob", bm_g, mat, gold_cell[0], gold_cell[1], smooth=True)

    # Join knob into shaft object preserving per-face UVs
    bpy.ops.object.select_all(action="DESELECT")
    shaft.select_set(True)
    knob.select_set(True)
    bpy.context.view_layer.objects.active = shaft
    bpy.ops.object.join()

    # In handslot.r during Idle, local +X points WORLD DOWN (-Z), so +90 deg around Y points shaft +Z -> +X (straight down)!
    return attach_prop_to_handslot(shaft, rig, "handslot.r", local_offset=(0.0, 0.0, 0.02), local_euler=(0.0, math.radians(90.0), 0.0))


# ---------------------------------------------------------------------------
# 4. Mia: Orange-Brown Double-Bun Hair + Sky-Blue Bands + Apricot Apron + Bread Basket
# ---------------------------------------------------------------------------
def build_mia_hair_and_apron(rig, ref_body_obj, mat, hair_cell=(1, 0), band_cell=(0, 1), apron_cell=(5, 0), trim_cell=(3, 0)):
    """Double-bun orange-brown hair bound to 'head', plus tailored apron bound to body bones."""
    # 1) Hair
    bm = bmesh.new()
    _add_ellipsoid(bm, (0.0, 0.02, 1.84), (0.475, 0.485, 0.33), u_segs=20, v_segs=12)
    _add_ellipsoid(bm, (0.0, 0.23, 1.62), (0.42, 0.24, 0.25), u_segs=16, v_segs=10)

    # Cute arched bangs + energetic side curls
    bangs = [
        [((-0.02, -0.44, 1.98), 0.13, 0.08), ((-0.12, -0.47, 1.88), 0.11, 0.07), ((-0.19, -0.45, 1.79), 0.05, 0.04)],
        [((0.05, -0.44, 1.98), 0.13, 0.08), ((0.16, -0.46, 1.88), 0.11, 0.07), ((0.24, -0.43, 1.79), 0.05, 0.04)],
        [((-0.24, -0.37, 1.93), 0.11, 0.08), ((-0.34, -0.36, 1.82), 0.09, 0.06), ((-0.38, -0.31, 1.72), 0.04, 0.04)],
        [((0.25, -0.37, 1.93), 0.11, 0.08), ((0.35, -0.35, 1.82), 0.09, 0.06), ((0.39, -0.30, 1.72), 0.04, 0.04)],
    ]
    for pts in bangs:
        _add_tapered_strand(bm, pts, segs=10)

    for sx in (-1.0, 1.0):
        # Cute side locks in front of ears
        _add_tapered_strand(bm, [
            ((sx * 0.41, -0.14, 1.82), 0.08, 0.08),
            ((sx * 0.43, -0.18, 1.62), 0.08, 0.07),
            ((sx * 0.40, -0.18, 1.46), 0.04, 0.04),
        ], segs=10)
        # Double Buns (双丸子头)
        _add_ellipsoid(bm, (sx * 0.44, 0.02, 2.09), (0.21, 0.21, 0.20), u_segs=16, v_segs=10)
        # Little cute stray bun loop
        _add_ellipsoid(bm, (sx * 0.52, 0.04, 2.18), (0.09, 0.09, 0.08), u_segs=10, v_segs=8)

    hair_obj = _new_mesh_obj("Mia_DoubleBunHair", bm, mat, hair_cell[0], hair_cell[1], smooth=True)
    bind_rigid_to_bone(hair_obj, rig, "head")

    # Sky-blue hair bands around double buns
    bm_b = bmesh.new()
    for sx in (-1.0, 1.0):
        mat_t = mathutils.Matrix.Translation((sx * 0.36, 0.02, 2.00)) @ mathutils.Euler((0.0, sx * 0.65, 0.0), "XYZ").to_matrix().to_4x4()
        bmesh.ops.create_cone(bm_b, cap_ends=True, cap_tris=False, segments=14, radius1=0.145, radius2=0.145, depth=0.075, matrix=mat_t)
    bands_obj = _new_mesh_obj("Mia_HairBands", bm_b, mat, band_cell[0], band_cell[1], smooth=True)
    bind_rigid_to_bone(bands_obj, rig, "head")

    # 2) Little Apron wrapping Mage_Body cleanly
    bm_a = bmesh.new()
    # Skirt apron grid: curved front wrap from z=0.38..0.73, x spanning ~+-0.30
    cols = 10
    rows = 5
    zs_skirt = [0.38, 0.47, 0.56, 0.65, 0.74]
    radii_x = [0.37, 0.36, 0.35, 0.34, 0.33]
    radii_y = [0.39, 0.415, 0.425, 0.425, 0.41]
    thick = 0.022

    # Build front & inner surface as solid slab for clean normals & outline
    front_grid = []
    back_grid = []
    for r_i, (z, rx, ry) in enumerate(zip(zs_skirt, radii_x, radii_y)):
        f_row = []
        b_row = []
        for c_i in range(cols + 1):
            ang = -0.38 * math.pi + (0.76 * math.pi) * (c_i / cols)
            x = math.sin(ang) * rx
            y = -math.cos(ang) * ry
            f_row.append(bm_a.verts.new((x, y - thick, z)))
            b_row.append(bm_a.verts.new((x, y, z)))
        front_grid.append(f_row)
        back_grid.append(b_row)

    for r_i in range(rows - 1):
        for c_i in range(cols):
            bm_a.faces.new((front_grid[r_i][c_i], front_grid[r_i][c_i + 1], front_grid[r_i + 1][c_i + 1], front_grid[r_i + 1][c_i]))
            bm_a.faces.new((back_grid[r_i][c_i + 1], back_grid[r_i][c_i], back_grid[r_i + 1][c_i], back_grid[r_i + 1][c_i + 1]))
    # Cap skirt apron edges
    for c_i in range(cols):
        bm_a.faces.new((back_grid[0][c_i], back_grid[0][c_i + 1], front_grid[0][c_i + 1], front_grid[0][c_i]))
        bm_a.faces.new((front_grid[-1][c_i], front_grid[-1][c_i + 1], back_grid[-1][c_i + 1], back_grid[-1][c_i]))
    for r_i in range(rows - 1):
        bm_a.faces.new((back_grid[r_i][0], front_grid[r_i][0], front_grid[r_i + 1][0], back_grid[r_i + 1][0]))
        bm_a.faces.new((front_grid[r_i][-1], back_grid[r_i][-1], back_grid[r_i + 1][-1], front_grid[r_i + 1][-1]))

    # Chest bib (z=0.73..1.07, narrower x in [-0.21, +0.21])
    bib_zs = [0.73, 0.84, 0.96, 1.07]
    bib_w = [0.22, 0.21, 0.19, 0.18]
    bib_y = [-0.415, -0.375, -0.355, -0.340]
    bf_grid = []
    bb_grid = []
    for z, bw, by in zip(bib_zs, bib_w, bib_y):
        f_row = []
        b_row = []
        for c_i in range(5):
            tx = -1.0 + 2.0 * (c_i / 4.0)
            x = tx * bw
            curve_y = by + 0.04 * (tx ** 2)
            f_row.append(bm_a.verts.new((x, curve_y - thick, z)))
            b_row.append(bm_a.verts.new((x, curve_y, z)))
        bf_grid.append(f_row)
        bb_grid.append(b_row)

    for r_i in range(3):
        for c_i in range(4):
            bm_a.faces.new((bf_grid[r_i][c_i], bf_grid[r_i][c_i + 1], bf_grid[r_i + 1][c_i + 1], bf_grid[r_i + 1][c_i]))
            bm_a.faces.new((bb_grid[r_i][c_i + 1], bb_grid[r_i][c_i], bb_grid[r_i + 1][c_i], bb_grid[r_i + 1][c_i + 1]))
    for c_i in range(4):
        bm_a.faces.new((bf_grid[-1][c_i], bf_grid[-1][c_i + 1], bb_grid[-1][c_i + 1], bb_grid[-1][c_i]))
    for r_i in range(3):
        bm_a.faces.new((bb_grid[r_i][0], bf_grid[r_i][0], bf_grid[r_i + 1][0], bb_grid[r_i + 1][0]))
        bm_a.faces.new((bf_grid[r_i][-1], bb_grid[r_i][-1], bb_grid[r_i + 1][-1], bf_grid[r_i + 1][-1]))

    # Waist sash band + cute back bow
    sash_segs = 18
    sash_f = []
    sash_b = []
    for s in range(sash_segs):
        ang = 2.0 * math.pi * s / sash_segs
        sx_w = math.sin(ang) * 0.405
        sy_w = -math.cos(ang) * 0.395
        sash_f.append(bm_a.verts.new((sx_w, sy_w, 0.72)))
        sash_b.append(bm_a.verts.new((sx_w, sy_w, 0.78)))
    for s in range(sash_segs):
        sn = (s + 1) % sash_segs
        bm_a.faces.new((sash_f[s], sash_f[sn], sash_b[sn], sash_b[s]))
    # Back bow puffs
    for sx in (-1.0, 1.0):
        _add_ellipsoid(bm_a, (sx * 0.11, 0.41, 0.75), (0.10, 0.06, 0.06), rot_euler=(0.0, sx * 0.25, 0.0), u_segs=10, v_segs=8)
    _add_ellipsoid(bm_a, (0.0, 0.41, 0.75), (0.05, 0.05, 0.05), u_segs=10, v_segs=6)

    apron_obj = _new_mesh_obj("Mia_Apron", bm_a, mat, apron_cell[0], apron_cell[1], smooth=True)
    copy_nearest_weights_from_mesh(apron_obj, ref_body_obj, rig)
    return [hair_obj, bands_obj, apron_obj]


def build_bread_basket_prop(rig, mat, basket_cell=(5, 1), bread_cell=(3, 1)):
    """KayKit-style woven bread basket holding two golden baguettes for Mia's left hand."""
    bm_b = bmesh.new()
    # Rounded tapered woven basket bowl
    bmesh.ops.create_cone(
        bm_b, cap_ends=True, cap_tris=False, segments=14,
        radius1=0.16, radius2=0.22, depth=0.18,
        matrix=mathutils.Matrix.Translation((0.0, 0.0, 0.0)),
    )
    # Basket rim ring
    bmesh.ops.create_cone(
        bm_b, cap_ends=True, cap_tris=False, segments=14,
        radius1=0.235, radius2=0.235, depth=0.04,
        matrix=mathutils.Matrix.Translation((0.0, 0.0, 0.08)),
    )
    basket = _new_mesh_obj("Mia_BreadBasket", bm_b, mat, basket_cell[0], basket_cell[1], smooth=True, bevel_width=0.01)

    bm_br = bmesh.new()
    # Two plump crusty golden baguettes/loaves nestled inside basket
    _add_ellipsoid(bm_br, (-0.06, 0.02, 0.14), (0.08, 0.16, 0.075), rot_euler=(0.25, 0.15, 0.35), u_segs=12, v_segs=8)
    _add_ellipsoid(bm_br, (0.07, -0.02, 0.15), (0.08, 0.17, 0.075), rot_euler=(-0.2, -0.1, -0.25), u_segs=12, v_segs=8)
    _add_ellipsoid(bm_br, (0.0, -0.05, 0.11), (0.09, 0.09, 0.07), u_segs=10, v_segs=8)
    loaves = _new_mesh_obj("Mia_BreadLoaves", bm_br, mat, bread_cell[0], bread_cell[1], smooth=True)

    bpy.ops.object.select_all(action="DESELECT")
    basket.select_set(True)
    loaves.select_set(True)
    bpy.context.view_layer.objects.active = basket
    bpy.ops.object.join()

    return attach_prop_to_handslot(basket, rig, "handslot.l", local_offset=(0.06, 0.08, 0.06), local_euler=(math.radians(15.0), 0.0, math.radians(-10.0)))


# ---------------------------------------------------------------------------
# 5. Baron: Heavy Bronze 1H Warhammer Prop
# ---------------------------------------------------------------------------
def build_baron_warhammer(rig, mat, wood_cell=(5, 1), bronze_cell=(3, 1), gold_cell=(2, 1)):
    """Chunky KayKit-style bronze 1H warhammer mounted cleanly to handslot.r."""
    bm_h = bmesh.new()
    # Oak grip shaft
    bmesh.ops.create_cone(
        bm_h, cap_ends=True, cap_tris=False, segments=10,
        radius1=0.05, radius2=0.055, depth=1.05,
        matrix=mathutils.Matrix.Translation((0.0, 0.0, 0.34)),
    )
    shaft = _new_mesh_obj("Baron_HammerShaft", bm_h, mat, wood_cell[0], wood_cell[1], smooth=True)

    bm_head = bmesh.new()
    # Heavy octagonal hammer head at z=0.80
    mat_head = mathutils.Matrix.Translation((0.0, 0.0, 0.80)) @ mathutils.Euler((0.0, math.radians(90.0), 0.0), "XYZ").to_matrix().to_4x4()
    bmesh.ops.create_cone(bm_head, cap_ends=True, cap_tris=False, segments=8, radius1=0.19, radius2=0.19, depth=0.52, matrix=mat_head)
    # Striking caps at left/right faces
    for sx in (-1.0, 1.0):
        m_cap = mathutils.Matrix.Translation((sx * 0.28, 0.0, 0.80)) @ mathutils.Euler((0.0, math.radians(90.0), 0.0), "XYZ").to_matrix().to_4x4()
        bmesh.ops.create_cone(bm_head, cap_ends=True, cap_tris=False, segments=8, radius1=0.22, radius2=0.20, depth=0.08, matrix=m_cap)
    head_obj = _new_mesh_obj("Baron_HammerHead", bm_head, mat, bronze_cell[0], bronze_cell[1], smooth=False, bevel_width=0.015)

    bm_pom = bmesh.new()
    _add_ellipsoid(bm_pom, (0.0, 0.0, -0.20), (0.075, 0.075, 0.065), u_segs=10, v_segs=8)
    _add_ellipsoid(bm_pom, (0.0, 0.0, 0.99), (0.08, 0.08, 0.07), u_segs=10, v_segs=8)
    pom_obj = _new_mesh_obj("Baron_HammerTrim", bm_pom, mat, gold_cell[0], gold_cell[1], smooth=True)

    bpy.ops.object.select_all(action="DESELECT")
    shaft.select_set(True)
    head_obj.select_set(True)
    pom_obj.select_set(True)
    bpy.context.view_layer.objects.active = shaft
    bpy.ops.object.join()

    return attach_prop_to_handslot(shaft, rig, "handslot.r", local_offset=(0.0, -0.08, 0.0), local_euler=(0.0, 0.0, 0.0))
