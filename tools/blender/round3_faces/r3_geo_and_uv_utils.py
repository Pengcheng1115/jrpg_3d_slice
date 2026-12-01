"""Round 3 head stripping, Tile 0 UV mapping, boundary verification, and hair/beard/helmet geometry."""

import math
import os
import sys
import bmesh
import bpy
import mathutils

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
ROUND2_DIR = os.path.abspath(os.path.join(THIS_DIR, "..", "round2_chars"))
if ROUND2_DIR not in sys.path:
    sys.path.insert(0, ROUND2_DIR)

from anim_and_export_utils import find_connected_components, _dominant_uv_cell
from hair_and_props_geo import (
    _add_ellipsoid,
    _add_tapered_strand,
    _new_mesh_obj,
    bind_rigid_to_bone,
    copy_nearest_weights_from_mesh,
)


def find_front_face_true_boundary_edges(head_obj, x_lim=0.35, y_lim=-0.24, z_min=1.28, z_max=1.72):
    """Return list of true topological open boundary edges in the front facial region (ignoring UV seams)."""
    bm = bmesh.new()
    bm.from_mesh(head_obj.data)

    def _vkey(co):
        return (round(co.x, 4), round(co.y, 4), round(co.z, 4))

    pos_counts = {}
    for f in bm.faces:
        for e in f.edges:
            k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
            ek = (k0, k1) if k0 <= k1 else (k1, k0)
            pos_counts[ek] = pos_counts.get(ek, 0) + 1

    bad = []
    for e in bm.edges:
        if not e.is_boundary:
            continue
        k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
        ek = (k0, k1) if k0 <= k1 else (k1, k0)
        if pos_counts.get(ek, 0) != 1:
            continue
        mx = 0.5 * (e.verts[0].co.x + e.verts[1].co.x)
        my = 0.5 * (e.verts[0].co.y + e.verts[1].co.y)
        mz = 0.5 * (e.verts[0].co.z + e.verts[1].co.z)
        if abs(mx) < x_lim and my < y_lim and z_min <= mz <= z_max:
            bad.append([
                [round(e.verts[0].co.x, 4), round(e.verts[0].co.y, 4), round(e.verts[0].co.z, 4)],
                [round(e.verts[1].co.x, 4), round(e.verts[1].co.y, 4), round(e.verts[1].co.z, 4)],
            ])
    bm.free()
    return bad


def strip_head_and_map_face_uv_r3(
    head_obj,
    remove_hair=True,
    remove_eyes=True,
    remove_brows=True,
    remove_mouth_strip=False,
    remove_beard=False,
    soften_nose=True,
    nose_tuck=None,
    face_uv_cfg=None,
):
    """Strip unwanted KayKit head parts, soften boxy noses, weld face seams, and map front face onto Tile 0.

    Tile 0 occupies Blender UV u in [0.0, 0.25], v in [0.0, 0.25] (clamped safely to [0.015, 0.235]).
    """
    me = head_obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv_lay = bm.loops.layers.uv.active
    comps = find_connected_components(bm)

    faces_to_delete = []
    face_project_comps = []

    tuck = {
        "x_scale": 0.74,
        "y_anchor": -0.425,
        "y_scale": 0.44,
        "z_anchor": 1.54,
        "z_scale": 0.56,
    }
    if nose_tuck:
        tuck.update(nose_tuck)

    for comp in comps:
        vs = {v for f in comp for v in f.verts}
        xs = [v.co.x for v in vs]
        ys = [v.co.y for v in vs]
        zs = [v.co.z for v in vs]
        xmin, xmax = min(xs), max(xs)
        ymin, ymax = min(ys), max(ys)
        zmin, zmax = min(zs), max(zs)
        cell = _dominant_uv_cell(comp, uv_lay)

        if cell == (2, 0):
            if remove_eyes:
                faces_to_delete.extend(comp)
            continue

        if cell == (1, 1):
            if remove_hair:
                faces_to_delete.extend(comp)
            continue

        if cell == (1, 0):
            is_brow = (ymax < -0.20 and zmin > 1.63 and zmax < 1.85 and (xmax - xmin) < 0.36)
            # Only classify front lower-face hair (ymin < -0.10) as beard so Mage back hair bun (+Y) is cleanly stripped
            is_beard = (ymin < -0.10 and zmax < 1.57 and zmin < 1.48)
            if is_brow:
                if remove_brows:
                    faces_to_delete.extend(comp)
            elif is_beard:
                if remove_beard:
                    faces_to_delete.extend(comp)
            else:
                if remove_hair:
                    faces_to_delete.extend(comp)
            continue

        if cell == (0, 0):
            is_mouth_strip = (len(comp) <= 12 and ymax < -0.34 and zmax < 1.45 and zmin > 1.33)
            if is_mouth_strip:
                if remove_mouth_strip:
                    faces_to_delete.extend(comp)
                else:
                    face_project_comps.append(comp)
                continue

            is_nose = (ymin < -0.47 and xmin > -0.16 and xmax < 0.16)
            if is_nose:
                if soften_nose:
                    nose_vs = {v for f in comp for v in f.verts}
                    for nv in nose_vs:
                        nv.co.x *= tuck["x_scale"]
                        nv.co.y = tuck["y_anchor"] + (nv.co.y - tuck["y_anchor"]) * tuck["y_scale"]
                        nv.co.z = tuck["z_anchor"] + (nv.co.z - tuck["z_anchor"]) * tuck["z_scale"]
                continue

            is_chin_pad = (len(comp) >= 16 and xmin < -0.20 and xmax > 0.20 and ymax < -0.25 and zmax <= 1.54 and zmin >= 1.25)
            if len(comp) >= 100 or is_chin_pad:
                face_project_comps.append(comp)

    if face_uv_cfg is not None:
        face_w = float(face_uv_cfg.get("face_w", 0.68))
        face_h = float(face_uv_cfg.get("face_h", 0.52))
        z_center = float(face_uv_cfg.get("z_center", 1.56))
        proj_z_min = float(face_uv_cfg.get("proj_z_min", 1.24))
        proj_z_max = float(face_uv_cfg.get("proj_z_max", 1.92))
        u_span = float(face_uv_cfg.get("u_span", 0.215))
        v_span = float(face_uv_cfg.get("v_span", 0.215))

        for comp in face_project_comps:
            for f in comp:
                f.normal_update()
                c = f.calc_center_median()
                if f.normal.y < -0.22 and c.y < -0.14 and proj_z_min <= c.z <= proj_z_max and abs(c.x) < 0.42:
                    for loop in f.loops:
                        co = loop.vert.co
                        u = 0.125 + (co.x / face_w) * u_span
                        v = 0.125 + ((co.z - z_center) / face_h) * v_span
                        u = max(0.015, min(0.235, u))
                        v = max(0.015, min(0.235, v))
                        loop[uv_lay].uv = (u, v)

    if faces_to_delete:
        bmesh.ops.delete(bm, geom=list(set(faces_to_delete)), context="FACES")

    # Seal any true topological open loops on nose back (ignoring UV-seam split edges)
    def _vkey(co):
        return (round(co.x, 4), round(co.y, 4), round(co.z, 4))

    pos_edge_face_counts = {}
    for f in bm.faces:
        for e in f.edges:
            k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
            ek = (k0, k1) if k0 <= k1 else (k1, k0)
            pos_edge_face_counts[ek] = pos_edge_face_counts.get(ek, 0) + 1

    front_small_boundary = []
    for e in bm.edges:
        if not e.is_boundary:
            continue
        k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
        ek = (k0, k1) if k0 <= k1 else (k1, k0)
        if pos_edge_face_counts.get(ek, 0) != 1:
            continue
        mx = 0.5 * (e.verts[0].co.x + e.verts[1].co.x)
        my = 0.5 * (e.verts[0].co.y + e.verts[1].co.y)
        mz = 0.5 * (e.verts[0].co.z + e.verts[1].co.z)
        if abs(mx) < 0.14 and my < -0.22 and 1.42 < mz < 1.75:
            front_small_boundary.append(e)

    if front_small_boundary:
        front_verts = list({v for e in front_small_boundary for v in e.verts})
        bmesh.ops.remove_doubles(bm, verts=front_verts, dist=5e-4)
        bm.edges.ensure_lookup_table()
        pos_edge_face_counts = {}
        for f in bm.faces:
            for e in f.edges:
                k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
                ek = (k0, k1) if k0 <= k1 else (k1, k0)
                pos_edge_face_counts[ek] = pos_edge_face_counts.get(ek, 0) + 1
        welded_edges = []
        for e in bm.edges:
            if not e.is_boundary:
                continue
            k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
            ek = (k0, k1) if k0 <= k1 else (k1, k0)
            if pos_edge_face_counts.get(ek, 0) != 1:
                continue
            mx = 0.5 * (e.verts[0].co.x + e.verts[1].co.x)
            my = 0.5 * (e.verts[0].co.y + e.verts[1].co.y)
            mz = 0.5 * (e.verts[0].co.z + e.verts[1].co.z)
            if abs(mx) < 0.14 and my < -0.22 and 1.42 < mz < 1.75:
                welded_edges.append(e)
        if welded_edges:
            filled = bmesh.ops.holes_fill(bm, edges=welded_edges, sides=16)
            filled_faces = filled.get("faces", [])
            for f in filled_faces:
                f.normal_update()
                if f.normal.y < 0.0:
                    f.normal_flip()
                for loop in f.loops:
                    loop[uv_lay].uv = (0.06, 0.88)
            if filled_faces:
                tri_res = bmesh.ops.triangulate(bm, faces=filled_faces)
                for f in tri_res.get("faces", []):
                    f.normal_update()
                    if f.normal.y < 0.0:
                        f.normal_flip()
                    for loop in f.loops:
                        loop[uv_lay].uv = (0.06, 0.88)

    bm.to_mesh(me)
    bm.free()
    me.update()
    return find_front_face_true_boundary_edges(head_obj)


# ---------------------------------------------------------------------------
# Round 3 Character Hair / Beard / Helmet Builders (clear of 4-expression zones)
# ---------------------------------------------------------------------------
def build_aren_hair_r3(rig, mat, hair_cell=(1, 0)):
    """Aren fluffy amber-brown hair with bangs gently lifted so Surprised/Angry eyebrows show 100% clearly."""
    bm = bmesh.new()
    _add_ellipsoid(bm, (0.0, 0.02, 1.855), (0.485, 0.495, 0.335), u_segs=20, v_segs=12)
    _add_ellipsoid(bm, (0.0, 0.25, 1.62), (0.44, 0.27, 0.29), u_segs=18, v_segs=10)
    for sx in (-1.0, 1.0):
        _add_ellipsoid(bm, (sx * 0.36, 0.16, 1.63), (0.16, 0.21, 0.25), rot_euler=(0.1, 0.0, sx * 0.25), u_segs=14, v_segs=8)

    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.44, -0.08, 1.82), 0.10, 0.09),
            ((sx * 0.45, -0.14, 1.65), 0.09, 0.08),
            ((sx * 0.43, -0.16, 1.48), 0.06, 0.06),
            ((sx * 0.40, -0.16, 1.38), 0.02, 0.03),
        ], segs=10)

    # Bangs lifted slightly (+0.035m) so raised Surprised brows at z~1.73 stay unobstructed
    bangs = [
        [((-0.05, -0.43, 1.99), 0.13, 0.085), ((-0.14, -0.47, 1.905), 0.11, 0.075), ((-0.22, -0.44, 1.82), 0.05, 0.045)],
        [((0.05, -0.43, 2.00), 0.12, 0.085), ((0.02, -0.49, 1.92), 0.095, 0.065), ((-0.04, -0.47, 1.835), 0.04, 0.035)],
        [((0.16, -0.41, 1.97), 0.13, 0.085), ((0.27, -0.43, 1.885), 0.105, 0.075), ((0.35, -0.38, 1.795), 0.045, 0.04)],
        [((-0.26, -0.36, 1.94), 0.12, 0.085), ((-0.37, -0.34, 1.84), 0.095, 0.07), ((-0.42, -0.26, 1.73), 0.045, 0.04)],
        [((0.28, -0.35, 1.94), 0.11, 0.08), ((0.39, -0.32, 1.84), 0.09, 0.065), ((0.43, -0.24, 1.73), 0.04, 0.04)],
    ]
    for pts in bangs:
        _add_tapered_strand(bm, pts, segs=10)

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


def build_lina_hair_r3(rig, mat, hair_cell=(1, 0), ribbon_cell=(2, 1)):
    """Lina twin-tails with bangs slightly arched so eyebrows across all 4 expressions remain cleanly visible."""
    bm = bmesh.new()
    _add_ellipsoid(bm, (0.0, 0.02, 1.86), (0.475, 0.485, 0.325), u_segs=20, v_segs=12)
    _add_ellipsoid(bm, (0.0, 0.26, 1.56), (0.43, 0.25, 0.31), u_segs=18, v_segs=10)

    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.06, -0.43, 1.99), 0.125, 0.075),
            ((sx * 0.20, -0.44, 1.90), 0.115, 0.068),
            ((sx * 0.33, -0.38, 1.80), 0.075, 0.055),
            ((sx * 0.38, -0.31, 1.70), 0.03, 0.03),
        ], segs=10)
        _add_tapered_strand(bm, [
            ((sx * 0.40, -0.14, 1.84), 0.09, 0.09),
            ((sx * 0.43, -0.20, 1.63), 0.09, 0.08),
            ((sx * 0.42, -0.21, 1.43), 0.07, 0.07),
            ((sx * 0.38, -0.20, 1.30), 0.03, 0.03),
        ], segs=10)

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

    bm_r = bmesh.new()
    for sx in (-1.0, 1.0):
        center = (sx * 0.47, 0.09, 1.83)
        _add_ellipsoid(bm_r, center, (0.09, 0.13, 0.13), rot_euler=(0.0, sx * 0.4, 0.0), u_segs=14, v_segs=8)
        _add_ellipsoid(bm_r, (sx * 0.50, 0.00, 1.91), (0.06, 0.08, 0.055), rot_euler=(0.4, sx * 0.3, -sx * 0.3), u_segs=12, v_segs=8)
        _add_ellipsoid(bm_r, (sx * 0.50, 0.18, 1.91), (0.06, 0.08, 0.055), rot_euler=(-0.4, sx * 0.3, sx * 0.3), u_segs=12, v_segs=8)
    rib_obj = _new_mesh_obj("Lina_HairRibbons", bm_r, mat, ribbon_cell[0], ribbon_cell[1], smooth=True)
    bind_rigid_to_bone(rib_obj, rig, "head")
    return [hair_obj, rib_obj]


def build_mia_hair_and_apron_r3(rig, ref_body_obj, mat, hair_cell=(1, 0), band_cell=(0, 1), apron_cell=(5, 0), trim_cell=(3, 0)):
    """Mia double-bun hair with slightly lifted bangs + Round 2 apron."""
    bm = bmesh.new()
    _add_ellipsoid(bm, (0.0, 0.02, 1.855), (0.475, 0.485, 0.325), u_segs=20, v_segs=12)
    _add_ellipsoid(bm, (0.0, 0.23, 1.62), (0.42, 0.24, 0.25), u_segs=16, v_segs=10)

    bangs = [
        [((-0.02, -0.44, 1.99), 0.125, 0.075), ((-0.12, -0.46, 1.905), 0.105, 0.065), ((-0.19, -0.43, 1.825), 0.045, 0.038)],
        [((0.05, -0.44, 1.99), 0.125, 0.075), ((0.16, -0.45, 1.905), 0.105, 0.065), ((0.24, -0.41, 1.825), 0.045, 0.038)],
        [((-0.24, -0.37, 1.94), 0.11, 0.075), ((-0.34, -0.35, 1.84), 0.085, 0.06), ((-0.38, -0.29, 1.75), 0.04, 0.035)],
        [((0.25, -0.37, 1.94), 0.11, 0.075), ((0.35, -0.34, 1.84), 0.085, 0.06), ((0.39, -0.28, 1.75), 0.04, 0.035)],
    ]
    for pts in bangs:
        _add_tapered_strand(bm, pts, segs=10)

    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.41, -0.14, 1.82), 0.08, 0.08),
            ((sx * 0.43, -0.18, 1.62), 0.08, 0.07),
            ((sx * 0.40, -0.18, 1.46), 0.04, 0.04),
        ], segs=10)
        _add_ellipsoid(bm, (sx * 0.44, 0.02, 2.09), (0.21, 0.21, 0.20), u_segs=16, v_segs=10)
        _add_ellipsoid(bm, (sx * 0.52, 0.04, 2.18), (0.09, 0.09, 0.08), u_segs=10, v_segs=8)

    hair_obj = _new_mesh_obj("Mia_DoubleBunHair", bm, mat, hair_cell[0], hair_cell[1], smooth=True)
    bind_rigid_to_bone(hair_obj, rig, "head")

    bm_b = bmesh.new()
    for sx in (-1.0, 1.0):
        mat_t = mathutils.Matrix.Translation((sx * 0.36, 0.02, 2.00)) @ mathutils.Euler((0.0, sx * 0.65, 0.0), "XYZ").to_matrix().to_4x4()
        bmesh.ops.create_cone(bm_b, cap_ends=True, cap_tris=False, segments=14, radius1=0.145, radius2=0.145, depth=0.075, matrix=mat_t)
    bands_obj = _new_mesh_obj("Mia_HairBands", bm_b, mat, band_cell[0], band_cell[1], smooth=True)
    bind_rigid_to_bone(bands_obj, rig, "head")

    # Apron (identical to Round 2)
    bm_a = bmesh.new()
    cols, rows = 10, 5
    zs_skirt = [0.38, 0.47, 0.56, 0.65, 0.74]
    radii_x = [0.37, 0.36, 0.35, 0.34, 0.33]
    radii_y = [0.39, 0.415, 0.425, 0.425, 0.41]
    thick = 0.022
    front_grid, back_grid = [], []
    for z, rx, ry in zip(zs_skirt, radii_x, radii_y):
        f_row, b_row = [], []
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
    for c_i in range(cols):
        bm_a.faces.new((back_grid[0][c_i], back_grid[0][c_i + 1], front_grid[0][c_i + 1], front_grid[0][c_i]))
        bm_a.faces.new((front_grid[-1][c_i], front_grid[-1][c_i + 1], back_grid[-1][c_i + 1], back_grid[-1][c_i]))
    for r_i in range(rows - 1):
        bm_a.faces.new((back_grid[r_i][0], front_grid[r_i][0], front_grid[r_i + 1][0], back_grid[r_i + 1][0]))
        bm_a.faces.new((front_grid[r_i][-1], back_grid[r_i][-1], back_grid[r_i + 1][-1], front_grid[r_i + 1][-1]))

    bib_zs = [0.73, 0.84, 0.96, 1.07]
    bib_w = [0.22, 0.21, 0.19, 0.18]
    bib_y = [-0.415, -0.375, -0.355, -0.340]
    bf_grid, bb_grid = [], []
    for z, bw, by in zip(bib_zs, bib_w, bib_y):
        f_row, b_row = [], []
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

    sash_segs = 18
    sash_f, sash_b = [], []
    for s in range(sash_segs):
        ang = 2.0 * math.pi * s / sash_segs
        sx_w = math.sin(ang) * 0.405
        sy_w = -math.cos(ang) * 0.395
        sash_f.append(bm_a.verts.new((sx_w, sy_w, 0.72)))
        sash_b.append(bm_a.verts.new((sx_w, sy_w, 0.78)))
    for s in range(sash_segs):
        sn = (s + 1) % sash_segs
        bm_a.faces.new((sash_f[s], sash_f[sn], sash_b[sn], sash_b[s]))
    for sx in (-1.0, 1.0):
        _add_ellipsoid(bm_a, (sx * 0.11, 0.41, 0.75), (0.10, 0.06, 0.06), rot_euler=(0.0, sx * 0.25, 0.0), u_segs=10, v_segs=8)
    _add_ellipsoid(bm_a, (0.0, 0.41, 0.75), (0.05, 0.05, 0.05), u_segs=10, v_segs=6)

    apron_obj = _new_mesh_obj("Mia_Apron", bm_a, mat, apron_cell[0], apron_cell[1], smooth=True)
    copy_nearest_weights_from_mesh(apron_obj, ref_body_obj, rig)
    return [hair_obj, bands_obj, apron_obj]


def build_morris_hair_and_beard_r3(rig, mat, hair_cell=(1, 0)):
    """Morris white hair, tucked forehead brow puffs, parted mustache, and dipped chin beard.

    Keeps the entire 4-expression facial zone (eyes, painted dynamic eyebrows, and mouth
    at z in [1.33, 1.44]) completely unobstructed from front & 3/4 camera angles.
    """
    bm = bmesh.new()

    # Dignified silver-white side & back hair
    _add_ellipsoid(bm, (0.0, 0.07, 1.88), (0.475, 0.455, 0.30), u_segs=20, v_segs=12)
    _add_ellipsoid(bm, (0.0, 0.25, 1.62), (0.44, 0.26, 0.28), u_segs=16, v_segs=10)
    for sx in (-1.0, 1.0):
        _add_ellipsoid(bm, (sx * 0.43, -0.02, 1.72), (0.12, 0.20, 0.16), u_segs=14, v_segs=8)
        _add_ellipsoid(bm, (sx * 0.20, -0.35, 1.93), (0.16, 0.11, 0.09), rot_euler=(0.0, 0.0, -sx * 0.35), u_segs=12, v_segs=8)

    # Tucked subtle forehead brow wisps well ABOVE painted Tile 0..3 eyebrows (z >= 1.77, y ~ -0.40)
    # so painted eyebrows (Normal/Happy/Surprised/Angry) read cleanly without double-brow clipping
    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.13, -0.405, 1.78), 0.022, 0.020),
            ((sx * 0.23, -0.395, 1.80), 0.026, 0.022),
            ((sx * 0.33, -0.345, 1.775), 0.020, 0.018),
        ], segs=10)

    # Parted fluffy white handlebar mustache tucked cleanly around mouth sides (center mouth completely clear!)
    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.105, -0.415, 1.445), 0.022, 0.020),
            ((sx * 0.175, -0.42, 1.435), 0.038, 0.032),
            ((sx * 0.255, -0.385, 1.395), 0.042, 0.038),
            ((sx * 0.315, -0.335, 1.335), 0.028, 0.026),
        ], segs=10)

    # Full fluffy white beard dipped cleanly below mouth window (center top z <= 1.29)
    _add_ellipsoid(bm, (0.0, -0.32, 1.175), (0.23, 0.15, 0.115), u_segs=16, v_segs=10)
    _add_ellipsoid(bm, (0.0, -0.35, 1.105), (0.155, 0.125, 0.11), u_segs=14, v_segs=8)
    for sx in (-1.0, 1.0):
        _add_ellipsoid(bm, (sx * 0.26, -0.27, 1.30), (0.105, 0.125, 0.13), u_segs=12, v_segs=8)

    obj = _new_mesh_obj("Morris_HairAndBeard", bm, mat, hair_cell[0], hair_cell[1], smooth=True)
    return bind_rigid_to_bone(obj, rig, "head")


def trim_knight_helmet_open_face_r3(helmet_obj):
    """Open Knight_Helmet front visor cleanly up to brow clearance while preserving crown, crest, and cheek guards."""
    me = helmet_obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    to_del = []
    for f in bm.faces:
        c = f.calc_center_median()
        # Local z=0.58 ~ world z=1.78; remove front visor cleanly above Angry/Surprised eyebrows while keeping cheek guards
        if c.y < -0.10 and c.z < 0.58:
            to_del.append(f)
    if to_del:
        bmesh.ops.delete(bm, geom=to_del, context="FACES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.update()


def build_baron_beard_r3(rig, mat, hair_cell=(1, 0)):
    """Rugged chestnut chin, jaw, temple hair-fill, and cheek-framing beard for Baron."""
    bm = bmesh.new()

    # Tucked chestnut hairline & temple sideburns inside helmet so zero dark gap appears at temples
    _add_ellipsoid(bm, (0.0, 0.02, 1.88), (0.455, 0.445, 0.24), u_segs=16, v_segs=10)
    for sx in (-1.0, 1.0):
        _add_ellipsoid(bm, (sx * 0.39, -0.16, 1.71), (0.075, 0.15, 0.14), u_segs=12, v_segs=8)

    # Central chin beard tucked strictly below Tile 0..3 mouth window (top z <= 1.305)
    _add_ellipsoid(bm, (0.0, -0.33, 1.20), (0.22, 0.14, 0.105), u_segs=16, v_segs=10)
    _add_ellipsoid(bm, (0.0, -0.36, 1.125), (0.15, 0.12, 0.10), u_segs=14, v_segs=8)

    # Jawline & sideburn beard framing lower cheeks and meeting Knight_Helmet cheek guards
    for sx in (-1.0, 1.0):
        _add_tapered_strand(bm, [
            ((sx * 0.42, -0.10, 1.56), 0.085, 0.085),
            ((sx * 0.40, -0.20, 1.41), 0.095, 0.090),
            ((sx * 0.30, -0.31, 1.27), 0.095, 0.090),
            ((sx * 0.14, -0.38, 1.21), 0.080, 0.075),
        ], segs=10)
        # Short outer cheek-corner mustache framing mouth corners (leaves |x| < 0.14 completely clear!)
        _add_tapered_strand(bm, [
            ((sx * 0.15, -0.405, 1.405), 0.030, 0.025),
            ((sx * 0.23, -0.375, 1.375), 0.042, 0.036),
            ((sx * 0.31, -0.315, 1.335), 0.040, 0.036),
        ], segs=10)

    obj = _new_mesh_obj("Baron_Beard", bm, mat, hair_cell[0], hair_cell[1], smooth=True)
    return bind_rigid_to_bone(obj, rig, "head")
