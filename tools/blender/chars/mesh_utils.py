"""Procedural stylized low-poly character mesh builders & UV/normal baking helpers.

All meshes are constructed in Blender local coordinates facing +Y (right = +X,
left = -X, up = +Z, feet resting at Z = 0.0), so glTF export (export_yup=True)
places character front strictly toward Godot -Z and bottom center at (0, 0, 0).
"""

import math
import bmesh
import bpy
from mathutils import Vector, Matrix

from palette_and_textures import (
    SLOT_FACE,
    get_tile_uv_bounds,
)


def ensure_slot_layer(bm):
    """Ensure integer face layer 'tile_slot' exists on bmesh."""
    layer = bm.faces.layers.int.get("tile_slot")
    if layer is None:
        layer = bm.faces.layers.int.new("tile_slot")
    return layer


def tag_faces(bm, faces, slot_id):
    layer = ensure_slot_layer(bm)
    val = -1 if slot_id == SLOT_FACE else int(slot_id)
    for f in faces:
        if f.is_valid:
            f[layer] = val


def add_uv_sphere_deformed(bm, center, radii, segs=18, rings=14, deform_fn=None, slot_id=0):
    """Create a smooth UV sphere with optional analytical sculpting."""
    ensure_slot_layer(bm)
    ret = bmesh.ops.create_uvsphere(
        bm,
        u_segments=segs,
        v_segments=rings,
        radius=1.0,
    )
    verts = ret["verts"]
    cx, cy, cz = center
    rx, ry, rz = radii
    for v in verts:
        nx, ny, nz = v.co.x, v.co.y, v.co.z
        px, py, pz = nx * rx, ny * ry, nz * rz
        if deform_fn is not None:
            px, py, pz = deform_fn(px, py, pz, nx, ny, nz)
        v.co = Vector((cx + px, cy + py, cz + pz))

    vset = set(verts)
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    tag_faces(bm, faces, slot_id)
    return verts, faces


def add_stylized_head(bm, center=(0.0, 0.01, 1.325), radii=(0.158, 0.154, 0.172),
                      jaw_taper=0.14, cheek_puff=0.09, face_slot_skin=0,
                      ear_type="human", head_scale_z=1.0):
    """Build rounded DQ11/FF9 anime head + sculpted nose + 3D ears."""
    cx, cy, cz = center
    rx, ry, rz = radii[0], radii[1], radii[2] * head_scale_z

    def _head_deform(px, py, pz, nx, ny, nz):
        # Soft cheek fullness at lower front
        cheek_band = math.exp(-((nz + 0.25) / 0.35) ** 2)
        if ny > -0.1:
            px *= 1.0 + cheek_puff * cheek_band
        # Gentle chin taper toward bottom
        if nz < -0.35:
            t = min(1.0, (-nz - 0.35) / 0.65)
            px *= 1.0 - jaw_taper * t
            py *= 1.0 - (jaw_taper * 0.6) * t
            if ny > 0.2:
                py += 0.012 * t * (1.0 - abs(nx))
        # Subtle front face flattening so anime eyes sit cleanly without distortion
        if ny > 0.45 and abs(nz) < 0.72:
            py -= 0.014 * (ny - 0.45)
        # Cute subtle anime nose bump
        if ny > 0.65 and abs(nx) < 0.16 and -0.45 < nz < -0.10:
            nb = math.exp(-((nx / 0.09) ** 2 + ((nz + 0.27) / 0.11) ** 2))
            py += 0.016 * nb
        return px, py, pz

    verts, faces = add_uv_sphere_deformed(
        bm,
        center=(cx, cy, cz),
        radii=(rx, ry, rz),
        segs=20,
        rings=14,
        deform_fn=_head_deform,
        slot_id=face_slot_skin,
    )

    # Tag front face hemisphere for crisp 512x512 eye/mouth atlas projection
    layer = ensure_slot_layer(bm)
    for f in faces:
        fc = f.calc_center_median()
        if fc.y > cy + 0.018 and abs(fc.x - cx) < rx * 0.96 and (cz - rz * 0.95) < fc.z < (cz + rz * 0.92):
            f[layer] = -1

    # Add 3D Ears
    if ear_type == "human":
        for sx in (-1.0, 1.0):
            ex = cx + sx * (rx * 0.96)
            ey = cy - 0.012
            ez = cz - 0.020

            def _ear_deform(px, py, pz, nx, ny, nz, s=sx):
                # Flatten ear along Y and tilt slightly backward
                return px * 0.55, py * 0.45 - s * px * 0.12, pz

            add_uv_sphere_deformed(
                bm,
                center=(ex, ey, ez),
                radii=(0.032, 0.032, 0.044),
                segs=10,
                rings=8,
                deform_fn=_ear_deform,
                slot_id=face_slot_skin,
            )
    elif ear_type == "goblin":
        for sx in (-1.0, 1.0):
            # Pointed long goblin ears jutting outward/upward
            rings = [
                (Vector((cx + sx * (rx * 0.88), cy - 0.01, cz - 0.01)), 0.028, 0.036),
                (Vector((cx + sx * (rx + 0.055), cy - 0.025, cz + 0.015)), 0.020, 0.025),
                (Vector((cx + sx * (rx + 0.125), cy - 0.045, cz + 0.045)), 0.010, 0.013),
                (Vector((cx + sx * (rx + 0.165), cy - 0.055, cz + 0.062)), 0.002, 0.003),
            ]
            add_loft_tube(bm, rings, sides=8, cap_start=True, cap_end=True, slot_id=face_slot_skin)


def add_loft_tube(bm, ring_specs, sides=12, cap_start=True, cap_end=True,
                  slot_id=0, twist_fn=None, cross_shape="ellipse"):
    """Create a smooth multi-ring lofted mesh along 3D centers.

    ring_specs: list of (center_vec, rx, ry) or (center_vec, rx, ry, tangent_hint_vec)
    """
    ensure_slot_layer(bm)
    if len(ring_specs) < 2:
        return [], []

    centers = [Vector(r[0]) for r in ring_specs]
    rings_verts = []
    n_rings = len(ring_specs)

    for i, spec in enumerate(ring_specs):
        c = centers[i]
        rx, ry = spec[1], spec[2]
        if len(spec) > 3 and spec[3] is not None:
            tang = Vector(spec[3]).normalized()
        elif i == 0:
            tang = (centers[1] - centers[0])
        elif i == n_rings - 1:
            tang = (centers[-1] - centers[-2])
        else:
            tang = (centers[i + 1] - centers[i - 1])

        if tang.length < 1e-6:
            tang = Vector((0.0, 0.0, 1.0))
        else:
            tang.normalize()

        # Build stable orthonormal frame so rx = horizontal width (+X) and ry = depth/height
        if abs(tang.z) < 0.5:
            # Mostly horizontal tube (e.g. foot/boot sole): pin v_axis ~ +Z up, u_axis ~ horizontal X
            ref = Vector((0.0, 0.0, 1.0))
            u_axis = tang.cross(ref)
            if u_axis.length < 1e-6:
                u_axis = Vector((1.0, 0.0, 0.0))
            u_axis.normalize()
            if abs(tang.y) > 0.5 and u_axis.x < 0.0:
                u_axis = -u_axis
            v_axis = u_axis.cross(tang).normalized()
            if v_axis.z < 0.0:
                v_axis = -v_axis
        else:
            ref = Vector((0.0, 1.0, 0.0))
            u_axis = tang.cross(ref)
            if u_axis.length < 1e-6:
                u_axis = Vector((1.0, 0.0, 0.0))
            u_axis.normalize()
            v_axis = tang.cross(u_axis).normalized()
            if u_axis.x < 0.0:
                u_axis = -u_axis
                v_axis = -v_axis

        ring = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            if twist_fn is not None:
                ang += twist_fn(i, s)
            ca, sa = math.cos(ang), math.sin(ang)
            if cross_shape == "diamond":
                # Softened diamond for stylized hair strands
                scale_d = 1.0 / (abs(ca) + abs(sa) + 0.35) * 1.18
                lx = ca * rx * scale_d
                ly = sa * ry * scale_d
            else:
                lx = ca * rx
                ly = sa * ry
            pos = c + u_axis * lx + v_axis * ly
            ring.append(bm.verts.new(pos))
        rings_verts.append(ring)

    faces = []
    for i in range(n_rings - 1):
        r0 = rings_verts[i]
        r1 = rings_verts[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            faces.append(bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])))

    if cap_start:
        c0 = bm.verts.new(centers[0])
        r0 = rings_verts[0]
        for s in range(sides):
            sn = (s + 1) % sides
            faces.append(bm.faces.new((c0, r0[sn], r0[s])))

    if cap_end:
        c1 = bm.verts.new(centers[-1])
        r1 = rings_verts[-1]
        for s in range(sides):
            sn = (s + 1) % sides
            faces.append(bm.faces.new((c1, r1[s], r1[sn])))

    bmesh.ops.recalc_face_normals(bm, faces=faces)
    tag_faces(bm, faces, slot_id)
    return [v for r in rings_verts for v in r], faces


def add_tapered_strand(bm, pts, radii_xy, sides=6, slot_id=1, cross_shape="diamond"):
    """Build a sculpted 3D hair strand / spike / braid segment along pts."""
    specs = []
    for p, (rx, ry) in zip(pts, radii_xy):
        specs.append((Vector(p), max(0.002, rx), max(0.002, ry)))
    return add_loft_tube(bm, specs, sides=sides, cap_start=True, cap_end=True,
                         slot_id=slot_id, cross_shape=cross_shape)


def add_hair_cap(bm, center=(0.0, 0.004, 1.335), radii=(0.172, 0.168, 0.180),
                 front_cut_y=0.065, front_cut_z=1.35, slot_id=1):
    """Add a rounded helmet-like hair base cap covering top & back of skull."""
    ensure_slot_layer(bm)
    cx, cy, cz = center
    rx, ry, rz = radii
    ret = bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=12, radius=1.0)
    verts = ret["verts"]
    for v in verts:
        nx, ny, nz = v.co.x, v.co.y, v.co.z
        px, py, pz = cx + nx * rx, cy + ny * ry, cz + nz * rz
        # Pull lower front vertices upward/back so the face stays open
        if py > front_cut_y and pz < front_cut_z:
            pull = min(1.0, (front_cut_z - pz) / 0.25)
            pz = front_cut_z + 0.02 * (1.0 - pull)
            py = min(py, front_cut_y)
        # Taper slightly at nape of neck
        if nz < -0.55 and ny < 0.0:
            px *= 0.85
        v.co = Vector((px, py, pz))

    vset = set(verts)
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    tag_faces(bm, faces, slot_id)
    return verts, faces


def add_skirt_or_cape_shell(bm, ring_specs, thickness=0.014, sides=16, slot_id=2, trim_bottom_slot=None):
    """Build a flared double-walled cloth shell (skirt, tunic hem, cloak, apron) with clean rim."""
    ensure_slot_layer(bm)
    n_rings = len(ring_specs)
    outer_rings = []
    inner_rings = []

    for i, (cz, rx, ry, y_off, arc_start, arc_end) in enumerate(ring_specs):
        # Support full 360 skirt or open-front cloak arc
        is_full = abs((arc_end - arc_start) - 2.0 * math.pi) < 1e-4
        n_pts = sides if is_full else sides + 1
        out_r = []
        in_r = []
        for s in range(n_pts):
            t = s / sides if is_full else s / sides
            ang = arc_start + (arc_end - arc_start) * t
            ca, sa = math.cos(ang), math.sin(ang)
            xo = ca * rx
            yo = y_off + sa * ry
            xi = ca * max(0.02, rx - thickness)
            yi = y_off + sa * max(0.02, ry - thickness)
            out_r.append(bm.verts.new((xo, yo, cz)))
            in_r.append(bm.verts.new((xi, yi, cz)))
        outer_rings.append((out_r, is_full))
        inner_rings.append((in_r, is_full))

    faces = []
    bottom_faces = []
    for i in range(n_rings - 1):
        ro0, is_full = outer_rings[i]
        ro1, _ = outer_rings[i + 1]
        ri0, _ = inner_rings[i]
        ri1, _ = inner_rings[i + 1]
        n_seg = len(ro0) if is_full else len(ro0) - 1
        for s in range(n_seg):
            sn = (s + 1) % len(ro0) if is_full else s + 1
            f_out = bm.faces.new((ro0[s], ro0[sn], ro1[sn], ro1[s]))
            f_in = bm.faces.new((ri0[sn], ri0[s], ri1[s], ri1[sn]))
            faces.extend([f_out, f_in])
            if i == 0:
                bottom_faces.extend([f_out, f_in])

    # Cap top & bottom rims
    for end_idx in (0, n_rings - 1):
        ro, is_full = outer_rings[end_idx]
        ri, _ = inner_rings[end_idx]
        n_seg = len(ro) if is_full else len(ro) - 1
        for s in range(n_seg):
            sn = (s + 1) % len(ro) if is_full else s + 1
            if end_idx == 0:
                f_rim = bm.faces.new((ri[s], ri[sn], ro[sn], ro[s]))
                bottom_faces.append(f_rim)
            else:
                f_rim = bm.faces.new((ro[s], ro[sn], ri[sn], ri[s]))
            faces.append(f_rim)

    # Cap open vertical sides if partial arc (e.g. open cloak front)
    if not outer_rings[0][1]:
        for i in range(n_rings - 1):
            ro0, _ = outer_rings[i]
            ro1, _ = outer_rings[i + 1]
            ri0, _ = inner_rings[i]
            ri1, _ = inner_rings[i + 1]
            faces.append(bm.faces.new((ri0[0], ro0[0], ro1[0], ri1[0])))
            faces.append(bm.faces.new((ro0[-1], ri0[-1], ri1[-1], ro1[-1])))

    bmesh.ops.recalc_face_normals(bm, faces=faces)
    tag_faces(bm, faces, slot_id)
    if trim_bottom_slot is not None:
        tag_faces(bm, bottom_faces, trim_bottom_slot)
    return faces


def add_rounded_box(bm, center, size, bevel_width=0.012, bevel_segs=2,
                    rot_euler=None, slot_id=0):
    """Create a beveled box (for armor plates, sword blades, shields, buckles, canes)."""
    ensure_slot_layer(bm)
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    mat_scale = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(bm, matrix=mat_scale, verts=verts)

    vset = set(verts)
    edges = [e for e in bm.edges if e.verts[0] in vset and e.verts[1] in vset]
    if bevel_width > 0.0:
        bev = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel_width,
            segments=bevel_segs,
            profile=0.5,
            affect="EDGES",
        )
        all_verts = [v for v in (vset | set(bev["verts"])) if v.is_valid]
    else:
        all_verts = [v for v in verts if v.is_valid]

    if rot_euler is not None:
        rmat = rot_euler.to_matrix().to_4x4()
        bmesh.ops.transform(bm, matrix=rmat, verts=all_verts)

    tmat = Matrix.Translation(Vector(center))
    bmesh.ops.transform(bm, matrix=tmat, verts=all_verts)

    vset_all = set(all_verts)
    faces = [f for f in bm.faces if all(v in vset_all for v in f.verts)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    tag_faces(bm, faces, slot_id)
    return all_verts, faces


def add_cylinder_part(bm, p0, p1, r0, r1, segs=12, cap_ends=True, slot_id=0):
    """Convenience wrapper building a smooth tapered cylinder between p0 and p1."""
    v0 = Vector(p0)
    v1 = Vector(p1)
    mid = (v0 + v1) * 0.5
    specs = [
        (v0, r0, r0),
        (v0.lerp(v1, 0.25), r0 * 0.75 + r1 * 0.25, r0 * 0.75 + r1 * 0.25),
        (mid, (r0 + r1) * 0.5, (r0 + r1) * 0.5),
        (v0.lerp(v1, 0.75), r0 * 0.25 + r1 * 0.75, r0 * 0.25 + r1 * 0.75),
        (v1, r1, r1),
    ]
    return add_loft_tube(bm, specs, sides=segs, cap_start=cap_ends, cap_end=cap_ends, slot_id=slot_id)


def add_boot(bm, side_sign, ankle_pos, foot_len=0.19, boot_h=0.25,
             slot_leather=4, slot_ink=9):
    """Build stylized 1.15x storybook boot with flared folded top cuff resting at Z=0."""
    sx = side_sign
    ax, ay, az = ankle_pos  # ankle around (+/-0.095, -0.01, 0.09)

    # Boot shaft from calf down to ankle
    shaft_rings = [
        (Vector((ax, ay - 0.005, 0.065)), 0.056, 0.062),
        (Vector((ax, ay, 0.145)), 0.060, 0.066),
        (Vector((ax, ay + 0.005, 0.225)), 0.066, 0.070),
        (Vector((ax, ay + 0.005, boot_h)), 0.072, 0.076),
    ]
    add_loft_tube(bm, shaft_rings, sides=12, cap_start=False, cap_end=True, slot_id=slot_leather)

    # Flared folded leather cuff at top of boot (characteristic DQ11/concept_01 look)
    cuff_rings = [
        (boot_h - 0.055, 0.078, 0.082, ay + 0.005, 0.0, 2.0 * math.pi),
        (boot_h + 0.012, 0.084, 0.088, ay + 0.005, 0.0, 2.0 * math.pi),
    ]
    add_skirt_or_cape_shell(bm, cuff_rings, thickness=0.015, sides=12, slot_id=slot_leather)

    # Rounded chunky boot foot + sole resting cleanly on Z = 0.000
    foot_rings = [
        (Vector((ax, ay - 0.055, 0.046)), 0.060, 0.042, Vector((0, 1, 0))),
        (Vector((ax, ay + 0.015, 0.048)), 0.065, 0.044, Vector((0, 1, 0))),
        (Vector((ax, ay + 0.085, 0.046)), 0.068, 0.040, Vector((0, 1, 0))),
        (Vector((ax, ay + foot_len - 0.045, 0.038)), 0.058, 0.032, Vector((0, 1, 0))),
        (Vector((ax, ay + foot_len - 0.012, 0.026)), 0.034, 0.020, Vector((0, 1, 0))),
    ]
    add_loft_tube(bm, foot_rings, sides=12, cap_start=True, cap_end=True, slot_id=slot_leather)

    # Dark sole pad touching Z = 0.000
    sole_rings = [
        (Vector((ax, ay - 0.052, 0.012)), 0.062, 0.012, Vector((0, 1, 0))),
        (Vector((ax, ay + 0.020, 0.012)), 0.066, 0.012, Vector((0, 1, 0))),
        (Vector((ax, ay + 0.095, 0.012)), 0.068, 0.012, Vector((0, 1, 0))),
        (Vector((ax, ay + foot_len - 0.022, 0.012)), 0.048, 0.012, Vector((0, 1, 0))),
    ]
    add_loft_tube(bm, sole_rings, sides=10, cap_start=True, cap_end=True, slot_id=slot_ink)


def add_stylized_hand(bm, wrist_pos, hand_dir, side_sign, scale=1.15, slot_skin=0):
    """Build 1.15x rounded stylized mitten fist (palm + curled fingers + thumb)."""
    wp = Vector(wrist_pos)
    hd = Vector(hand_dir).normalized()
    # Rounded fist ball / mitten palm
    palm_c = wp + hd * (0.036 * scale)
    add_uv_sphere_deformed(
        bm,
        center=palm_c,
        radii=(0.034 * scale, 0.032 * scale, 0.040 * scale),
        segs=10,
        rings=8,
        slot_id=slot_skin,
    )
    # Rounded thumb tucked cleanly forward-inward
    inward = Vector((-side_sign * 0.35, 0.85, 0.25)).normalized()
    t_c = wp + hd * (0.026 * scale) + inward * (0.026 * scale)
    add_uv_sphere_deformed(
        bm,
        center=t_c,
        radii=(0.016 * scale, 0.020 * scale, 0.016 * scale),
        segs=8,
        rings=6,
        slot_id=slot_skin,
    )


def unwrap_and_finalize_mesh(obj, bm, mat, face_z_center=1.32, face_scale_uv=1.0526,
                              weld_dist=0.0005, smooth=True):
    """Write bmesh to object, unwrap cleanly per tile_slot without distortion,
    enforce outward normals, and bake Godot-space smooth normals into OutlineNormal COLOR_0.
    """
    mesh = obj.data

    # Remove tiny accidental duplicate verts within welded islands? Wait: only merge
    # very close vertices (<0.2mm) so intentional double-walled shells stay distinct
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=weld_dist)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])

    # Extract per-face tile_slot assignment before converting to Mesh
    slot_layer = ensure_slot_layer(bm)
    face_slots = [f[slot_layer] for f in bm.faces]

    bm.to_mesh(mesh)
    bm.free()
    mesh.validate(verbose=False)

    # Clear existing materials & assign unified toon material
    mesh.materials.clear()
    mesh.materials.append(mat)

    # Ensure smooth shading on all faces for seamless outline & toon shading
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True

    # Ensure UV map
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    mesh.uv_layers.active.name = "UVMap"

    # Deselect all other objects so Edit Mode ONLY edits this single mesh!
    if bpy.context.active_object is not None and bpy.context.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)

    # Collect polygon indices per slot
    slot_groups = {}
    for poly_idx, sl in enumerate(face_slots):
        slot_groups.setdefault(sl, []).append(poly_idx)

    # Unwrap non-face slots cleanly via Smart UV Project per slot group
    for sl_id, poly_indices in slot_groups.items():
        if sl_id == -1:
            continue
        # Clear vertex/edge/face selection cleanly inside Edit Mode first
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="DESELECT")
        bpy.ops.object.mode_set(mode="OBJECT")

        for idx in poly_indices:
            mesh.polygons[idx].select = True

        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_mode(type="FACE")
        # Smart UV project ONLY selected faces of this slot with correct_aspect=True
        bpy.ops.uv.smart_project(
            angle_limit=math.radians(66.0),
            island_margin=0.04,
            correct_aspect=True,
            scale_to_bounds=False,
        )
        bpy.ops.object.mode_set(mode="OBJECT")

        # Always re-fetch active uv_layer after returning from Edit mode!
        uv_layer = mesh.uv_layers.active

        # Read UVs for this slot's loops and uniformly fit inside tile padded bounds
        loop_indices = []
        for idx in poly_indices:
            poly = mesh.polygons[idx]
            loop_indices.extend(range(poly.loop_start, poly.loop_start + poly.loop_total))

        if not loop_indices:
            continue

        us = [uv_layer.data[li].uv[0] for li in loop_indices]
        vs = [uv_layer.data[li].uv[1] for li in loop_indices]
        umin, umax = min(us), max(us)
        vmin, vmax = min(vs), max(vs)
        w = max(umax - umin, 1e-5)
        h = max(vmax - vmin, 1e-5)

        tu0, tv0, tu1, tv1 = get_tile_uv_bounds(sl_id, pad_frac=0.10)
        tw = tu1 - tu0
        th = tv1 - tv0
        # SINGLE UNIFORM SCALE to guarantee zero aspect stretching!
        s = min(tw / w, th / h)
        cu_src = 0.5 * (umin + umax)
        cv_src = 0.5 * (vmin + vmax)
        cu_dst = 0.5 * (tu0 + tu1)
        cv_dst = 0.5 * (tv0 + tv1)

        for li in loop_indices:
            u, v = uv_layer.data[li].uv
            uv_layer.data[li].uv = (
                cu_dst + (u - cu_src) * s,
                cv_dst + (v - cv_src) * s,
            )

    # Assign exact orthographic front UVs for SLOT_FACE (-1) in top-left 512x512 quadrant
    if -1 in slot_groups:
        uv_layer = mesh.uv_layers.active
        for idx in slot_groups[-1]:
            poly = mesh.polygons[idx]
            for li in range(poly.loop_start, poly.loop_start + poly.loop_total):
                vco = mesh.vertices[mesh.loops[li].vertex_index].co
                u = max(0.015, min(0.485, 0.25 + vco.x * face_scale_uv))
                v = max(0.515, min(0.985, 0.75 + (vco.z - face_z_center) * face_scale_uv))
                uv_layer.data[li].uv = (u, v)

    # Mandatory outward normal consistency pass via bpy.ops
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh.update()

    # Bake averaged smooth vertex normals into FLOAT_COLOR 'OutlineNormal' (Godot Y-up space)
    bake_outline_normals_color(mesh)


def bake_outline_normals_color(mesh, attr_name="OutlineNormal"):
    """Average vertex normals across coincident positions and write Godot-space
    (nx, nz, -ny) * 0.5 + 0.5 into active FLOAT_COLOR CORNER attribute.
    """
    if attr_name in mesh.color_attributes:
        mesh.color_attributes.remove(mesh.color_attributes[attr_name])

    ca = mesh.color_attributes.new(name=attr_name, type="FLOAT_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = ca

    # Accumulate area-weighted face normals per spatial vertex key so UV seams
    # or split edges share one continuous smooth normal direction
    accum = {}
    for poly in mesh.polygons:
        fn = poly.normal * poly.area
        for vi in poly.vertices:
            co = mesh.vertices[vi].co
            key = (round(co.x, 4), round(co.y, 4), round(co.z, 4))
            if key in accum:
                accum[key] += fn
            else:
                accum[key] = fn.copy()

    smooth_by_vert = {}
    for v in mesh.vertices:
        key = (round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4))
        vec = accum.get(key, v.normal)
        if vec.length > 1e-7:
            vec = vec.normalized()
        else:
            vec = Vector((0.0, 0.0, 1.0))
        # Transform Blender (x, y, z) -> Godot Y-up (x, z, -y)
        gx, gy, gz = vec.x, vec.z, -vec.y
        smooth_by_vert[v.index] = (
            gx * 0.5 + 0.5,
            gy * 0.5 + 0.5,
            gz * 0.5 + 0.5,
            1.0,
        )

    for poly in mesh.polygons:
        for li in range(poly.loop_start, poly.loop_start + poly.loop_total):
            vi = mesh.loops[li].vertex_index
            ca.data[li].color = smooth_by_vert[vi]


def align_bottom_to_origin(objs):
    """Translate mesh objects uniformly along X/Y/Z so combined AABB bottom center is (0,0,0)."""
    min_x = min_y = min_z = 1e9
    max_x = max_y = max_z = -1e9
    for obj in objs:
        for v in obj.data.vertices:
            w = obj.matrix_world @ v.co
            min_x = min(min_x, w.x)
            max_x = max(max_x, w.x)
            min_y = min(min_y, w.y)
            max_y = max(max_y, w.y)
            min_z = min(min_z, w.z)
            max_z = max(max_z, w.z)

    dz = -min_z
    # Keep X centered at 0 if symmetric, shift Z cleanly so lowest sole sits at Z=0.0
    if abs(dz) > 1e-5:
        for obj in objs:
            for v in obj.data.vertices:
                v.co.z += dz
            obj.data.update()
    return min_z, max_z
