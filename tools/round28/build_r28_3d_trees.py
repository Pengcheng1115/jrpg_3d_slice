#!/usr/bin/env python3
"""Build and export 5 Round 28 True-3D Volumetric Trees & Foliage GLBs in Blender 5.2.1.

Run via Blender 5.2.1 LTS:
  E:\\Blender\\blender-5.2.1-windows-x64\\blender.exe --background --python tools/round28/build_r28_3d_trees.py
  Optional preview contact sheet:
  E:\\Blender\\blender-5.2.1-windows-x64\\blender.exe --background --python tools/round28/build_r28_3d_trees.py -- --render-preview <out.png>

Outputs into godot_project/assets/round28_expanded_city/meshes/:
  - r28_oak_tree_3d.glb      (2,400 - 3,600 tris, H ~ 6.2m, R ~ 2.6m)
  - r28_pine_tall_3d.glb     (2,000 - 3,000 tris, H ~ 8.4m, R ~ 2.4m)
  - r28_pine_cluster_3d.glb  (3,000 - 4,200 tris, H ~ 7.6m)
  - r28_cypress_3d.glb       (  900 - 1,400 tris, H ~ 3.8m)
  - r28_shrub_3d.glb         (  400 -   700 tris, H ~ 1.05m)
  - r28_trees_manifest.json
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import sys
import time
from typing import Callable, Dict, List, Optional, Sequence, Tuple

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
MESH_OUT_DIR = os.path.join(REPO_ROOT, "godot_project", "assets", "round28_expanded_city", "meshes")
TEX_DIR = os.path.join(REPO_ROOT, "godot_project", "assets", "round28_expanded_city", "textures", "foliage")
MANIFEST_PATH = os.path.join(MESH_OUT_DIR, "r28_trees_manifest.json")


# ---------------------------------------------------------------------------
# Coordinate & Math Utilities (Godot Y-up <-> Blender Z-up)
# ---------------------------------------------------------------------------
def clamp(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    if abs(edge1 - edge0) < 1e-6:
        return 1.0 if x >= edge1 else 0.0
    t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def hash1(i: int, seed: int = 0) -> float:
    n = math.sin(i * 127.1 + seed * 311.7) * 43758.5453123
    return n - math.floor(n)


def hash2(ix: int, iz: int, seed: int = 0) -> float:
    n = math.sin(ix * 127.1 + iz * 311.7 + seed * 74.7) * 43758.5453123
    return n - math.floor(n)


def g2b(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot Y-up (X, Y, Z) to Blender Z-up (X, -Z, Y)."""
    return Vector((gx, -gz, gy))


def b2g(bv: Vector) -> Vector:
    """Convert Blender Z-up vector to Godot Y-up (X, Z, -Y)."""
    return Vector((bv.x, bv.z, -bv.y))


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------------------
# Lightweight GLTF Materials (Overridden by r28_foliage_3d.gdshader in Godot)
# ---------------------------------------------------------------------------
MATERIAL_SPECS: Dict[str, Dict[str, object]] = {
    "mat_r28_bark": {"color": (0.85, 0.78, 0.72), "roughness": 0.90, "double_sided": False},
    "mat_r28_oak_core": {"color": (0.76, 0.86, 0.70), "roughness": 0.86, "double_sided": False},
    "mat_r28_oak_leaves": {"color": (0.84, 0.92, 0.76), "roughness": 0.84, "double_sided": True},
    "mat_r28_pine_core": {"color": (0.68, 0.82, 0.72), "roughness": 0.86, "double_sided": False},
    "mat_r28_pine_leaves": {"color": (0.76, 0.90, 0.76), "roughness": 0.84, "double_sided": True},
    "mat_r28_cypress_core": {"color": (0.68, 0.82, 0.72), "roughness": 0.86, "double_sided": False},
    "mat_r28_cypress_leaves": {"color": (0.74, 0.88, 0.74), "roughness": 0.84, "double_sided": True},
    "mat_r28_shrub_core": {"color": (0.74, 0.86, 0.70), "roughness": 0.84, "double_sided": False},
    "mat_r28_shrub_blossoms": {"color": (0.86, 0.92, 0.80), "roughness": 0.82, "double_sided": True},
}


def create_material(name: str) -> bpy.types.Material:
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    spec = MATERIAL_SPECS[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_backface_culling = not bool(spec.get("double_sided", False))
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF") or nt.nodes.new("ShaderNodeBsdfPrincipled")
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = float(spec.get("roughness", 0.84))
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


# ---------------------------------------------------------------------------
# Geometry & Shading Helpers (Bark Lofts, Inner Cores, Curved 3D Leaf Cards)
# ---------------------------------------------------------------------------
def add_bark_tube(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    uv_layer: bmesh.types.BMLayerItem,
    rings: Sequence[Tuple[Vector, float, float]],  # (pos_godot, radius, ao_val)
    sides: int = 7,
    mat_idx: int = 0,
    uv_tile_m: float = 1.25,
    fluting_amp: float = 0.08,
    seed: int = 1,
    cap_start: bool = True,
    cap_end: bool = True,
) -> List[bmesh.types.BMFace]:
    """Build an open-UV-clean organic tapered 3D bark trunk/branch tube in Godot space."""
    if len(rings) < 2:
        return []

    ring_verts: List[List[bmesh.types.BMVert]] = []
    ring_v: List[float] = []
    ring_cols: List[float] = []
    arc_len = 0.0
    prev_pos = rings[0][0]
    avg_r = sum(r[1] for r in rings) / float(len(rings))
    u_circum = max(0.5, (2.0 * math.pi * avg_r) / uv_tile_m)

    for k, (pos_g, rad, ao) in enumerate(rings):
        if k > 0:
            arc_len += (pos_g - prev_pos).length
        prev_pos = pos_g
        ring_v.append(arc_len / uv_tile_m)
        ring_cols.append(clamp(ao, 0.70, 1.0))

        if k == 0:
            tang = (rings[1][0] - pos_g).normalized()
        elif k == len(rings) - 1:
            tang = (pos_g - rings[-2][0]).normalized()
        else:
            tang = (rings[k + 1][0] - rings[k - 1][0]).normalized()
        if tang.length_squared < 1e-6:
            tang = Vector((0.0, 1.0, 0.0))

        ref = Vector((1.0, 0.0, 0.0)) if abs(tang.x) < 0.85 else Vector((0.0, 0.0, 1.0))
        bx = tang.cross(ref).normalized()
        bz = bx.cross(tang).normalized()

        row: List[bmesh.types.BMVert] = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            flute = 1.0 + fluting_amp * math.sin(ang * 3.0 + k * 0.6 + seed * 0.7)
            r_eff = max(0.012, rad * flute)
            off_g = (bx * math.cos(ang) + bz * math.sin(ang)) * r_eff
            gp = pos_g + off_g
            row.append(bm.verts.new(g2b(gp.x, gp.y, gp.z)))
        ring_verts.append(row)

    faces: List[bmesh.types.BMFace] = []
    for k in range(len(ring_verts) - 1):
        r0 = ring_verts[k]
        r1 = ring_verts[k + 1]
        v0 = ring_v[k]
        v1 = ring_v[k + 1]
        c0 = ring_cols[k]
        c1 = ring_cols[k + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            u0 = (s / float(sides)) * u_circum
            u1 = ((s + 1) / float(sides)) * u_circum
            # Duplicate seam UVs cleanly across quads (no seam stretching)
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx
            uvs = ((u0, v0), (u1, v0), (u1, v1), (u0, v1))
            cols = (c0, c0, c1, c1)
            for l, uv, c in zip(f.loops, uvs, cols):
                l[uv_layer].uv = uv
                l[col_layer] = (c, c * 0.98, c * 0.95, 1.0)
            faces.append(f)

    if cap_start:
        f = bm.faces.new(tuple(reversed(ring_verts[0])))
        f.material_index = mat_idx
        c0 = ring_cols[0]
        for l in f.loops:
            l[uv_layer].uv = (0.5, 0.5)
            l[col_layer] = (c0, c0 * 0.98, c0 * 0.95, 1.0)
        faces.append(f)

    if cap_end:
        f = bm.faces.new(tuple(ring_verts[-1]))
        f.material_index = mat_idx
        ce = ring_cols[-1]
        for l in f.loops:
            l[uv_layer].uv = (0.5, 0.5)
            l[col_layer] = (ce, ce * 0.98, ce * 0.95, 1.0)
        faces.append(f)

    return faces


def add_foliage_core_mound(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    uv_layer: bmesh.types.BMLayerItem,
    radial_targets: Dict[bmesh.types.BMVert, Vector],
    center_g: Vector,
    radii_g: Tuple[float, float, float],
    mat_idx: int,
    subdivisions: int = 1,
    ao_min: float = 0.72,
    ao_max: float = 0.92,
    uv_center_box: Tuple[float, float, float, float] = (0.30, 0.70, 0.30, 0.70),
    seed: int = 1,
) -> List[bmesh.types.BMFace]:
    """Add an opaque sculpted organic foliage mound with dense inner-leaf UVs and radial shading."""
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=1.0)
    verts = ret["verts"]
    lobe_faces = list({f for v in verts for f in v.link_faces})

    for v in verts:
        p = b2g(v.co)
        az = math.atan2(p.z, p.x)
        el = math.asin(clamp(p.y, -1.0, 1.0))
        bump = 1.0 + 0.16 * math.cos(az * 3.0 + seed * 1.1) * math.cos(el * 2.0) + 0.08 * math.sin(az * 5.0 - seed)
        gp = Vector((
            center_g.x + p.x * radii_g[0] * bump,
            center_g.y + p.y * radii_g[1] * bump,
            center_g.z + p.z * radii_g[2] * bump,
        ))
        v.co = g2b(gp.x, gp.y, gp.z)
        # Radial + upward shading normal in Godot space
        r_dir = (gp - center_g)
        if r_dir.length_squared < 1e-6:
            r_dir = Vector((0.0, 1.0, 0.0))
        else:
            r_dir.normalize()
        target_n_g = (r_dir + Vector((0.0, 0.35, 0.0))).normalized()
        radial_targets[v] = g2b(target_n_g.x, target_n_g.y, target_n_g.z).normalized()

    u_lo, u_hi, v_lo, v_hi = uv_center_box
    u_mid = 0.5 * (u_lo + u_hi)
    v_mid = 0.5 * (v_lo + v_hi)
    u_half = 0.5 * (u_hi - u_lo)
    v_half = 0.5 * (v_hi - v_lo)

    for f in lobe_faces:
        f.material_index = mat_idx
        fn_g = b2g(f.normal)
        # Choose dominant axis for seamless local UV mapping inside solid opaque texture heart
        ax, ay, az = abs(fn_g.x), abs(fn_g.y), abs(fn_g.z)
        for l in f.loops:
            gp = b2g(l.vert.co)
            d = gp - center_g
            if ay >= ax and ay >= az:
                nu = clamp(d.x / max(0.2, radii_g[0]), -1.0, 1.0)
                nv = clamp(d.z / max(0.2, radii_g[2]), -1.0, 1.0)
            elif ax >= az:
                nu = clamp(d.z / max(0.2, radii_g[2]), -1.0, 1.0)
                nv = clamp(d.y / max(0.2, radii_g[1]), -1.0, 1.0)
            else:
                nu = clamp(d.x / max(0.2, radii_g[0]), -1.0, 1.0)
                nv = clamp(d.y / max(0.2, radii_g[1]), -1.0, 1.0)
            l[uv_layer].uv = (u_mid + nu * u_half, v_mid + nv * v_half)
            up_t = clamp((d.y / max(0.2, radii_g[1])) * 0.5 + 0.5, 0.0, 1.0)
            ao = lerp(ao_min, ao_max, up_t)
            l[col_layer] = (ao, min(1.0, ao * 1.02), ao * 0.96, 1.0)

    return lobe_faces


def add_curved_leaf_card(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    uv_layer: bmesh.types.BMLayerItem,
    radial_targets: Dict[bmesh.types.BMVert, Vector],
    center_g: Vector,
    forward_g: Vector,
    up_g: Vector,
    width: float,
    height: float,
    cup_depth: float,
    lobe_center_g: Vector,
    mat_idx: int,
    ao_base: float = 0.80,
    ao_tip: float = 1.00,
    uv_anchor_bottom: bool = False,
    grid_3x3: bool = True,
) -> List[bmesh.types.BMFace]:
    """Add a gently domed/cupped 3D sprig card (8-tri smooth 3x3 dome or 4-tri cupped patch)."""
    fwd = forward_g.normalized()
    right = up_g.cross(fwd)
    if right.length_squared < 1e-6:
        right = Vector((1.0, 0.0, 0.0))
    else:
        right.normalize()
    up = fwd.cross(right).normalized()

    hw = width * 0.5
    hh = height * 0.5
    # When uv_anchor_bottom=True (pine boughs), texture hub sits at V~0.30, so offset card -0.22*h back onto arm
    y_bot = -height * 0.22 if uv_anchor_bottom else -hh
    y_mid = height * 0.28 if uv_anchor_bottom else 0.0
    y_top = height * 0.78 if uv_anchor_bottom else hh

    if grid_3x3:
        # Smooth 3x3 parabolic dome patch (8 tris) -> curves gracefully without pyramid crease
        grid_verts: List[List[bmesh.types.BMVert]] = []
        us = (0.0, 0.5, 1.0)
        xs = (-hw, 0.0, hw)
        ys = (y_bot, y_mid, y_top)
        for iy, (y_off, v_uv) in enumerate(zip(ys, us)):
            row: List[bmesh.types.BMVert] = []
            yn = (iy - 1)  # -1, 0, +1
            for ix, (x_off, u_uv) in enumerate(zip(xs, us)):
                xn = (ix - 1)
                dome = (1.0 - 0.5 * (xn * xn + yn * yn)) * cup_depth - cup_depth * 0.25
                gp = center_g + right * x_off + up * y_off + fwd * dome
                bv = bm.verts.new(g2b(gp.x, gp.y, gp.z))
                r_dir = gp - lobe_center_g
                r_dir = fwd if r_dir.length_squared < 1e-6 else r_dir.normalized()
                t_n_g = (r_dir + Vector((0.0, 0.35, 0.0))).normalized()
                radial_targets[bv] = g2b(t_n_g.x, t_n_g.y, t_n_g.z).normalized()
                row.append(bv)
            grid_verts.append(row)

        faces: List[bmesh.types.BMFace] = []
        for iy in range(2):
            for ix in range(2):
                v00 = grid_verts[iy][ix]
                v10 = grid_verts[iy][ix + 1]
                v11 = grid_verts[iy + 1][ix + 1]
                v01 = grid_verts[iy + 1][ix]
                uv00 = (us[ix], us[iy])
                uv10 = (us[ix + 1], us[iy])
                uv11 = (us[ix + 1], us[iy + 1])
                uv01 = (us[ix], us[iy + 1])
                ao0 = lerp(ao_base, ao_tip, us[iy])
                ao1 = lerp(ao_base, ao_tip, us[iy + 1])
                for tri_v, tri_uv, tri_ao in (
                    ((v00, v10, v11), (uv00, uv10, uv11), (ao0, ao0, ao1)),
                    ((v00, v11, v01), (uv00, uv11, uv01), (ao0, ao1, ao1)),
                ):
                    f = bm.faces.new(tri_v)
                    f.material_index = mat_idx
                    for l, uv, ao in zip(f.loops, tri_uv, tri_ao):
                        l[uv_layer].uv = uv
                        c = clamp(ao, 0.72, 1.0)
                        l[col_layer] = (c, min(1.0, c * 1.02), c * 0.96, 1.0)
                    faces.append(f)
        return faces

    # Fallback compact 4-tri cupped patch
    pts_g = [
        center_g - right * hw + up * y_bot - fwd * (cup_depth * 0.35),
        center_g + right * hw + up * y_bot - fwd * (cup_depth * 0.35),
        center_g + right * hw + up * y_top - fwd * (cup_depth * 0.35),
        center_g - right * hw + up * y_top - fwd * (cup_depth * 0.35),
        center_g + up * y_mid + fwd * cup_depth,
    ]
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0), (0.5, 0.5)]
    ao_vals = [ao_base, ao_base, ao_tip, ao_tip, lerp(ao_base, ao_tip, 0.65)]

    bverts: List[bmesh.types.BMVert] = []
    for gp in pts_g:
        bv = bm.verts.new(g2b(gp.x, gp.y, gp.z))
        bverts.append(bv)
        r_dir = gp - lobe_center_g
        r_dir = fwd if r_dir.length_squared < 1e-6 else r_dir.normalized()
        t_n_g = (r_dir + Vector((0.0, 0.35, 0.0))).normalized()
        radial_targets[bv] = g2b(t_n_g.x, t_n_g.y, t_n_g.z).normalized()

    tris = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
    faces = []
    for a, b, c in tris:
        f = bm.faces.new((bverts[a], bverts[b], bverts[c]))
        f.material_index = mat_idx
        for l, idx in zip(f.loops, (a, b, c)):
            l[uv_layer].uv = uvs[idx]
            ao = clamp(ao_vals[idx], 0.72, 1.0)
            l[col_layer] = (ao, min(1.0, ao * 1.02), ao * 0.96, 1.0)
        faces.append(f)
    return faces


def add_crossed_rosette_cluster(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    uv_layer: bmesh.types.BMLayerItem,
    radial_targets: Dict[bmesh.types.BMVert, Vector],
    center_g: Vector,
    lobe_center_g: Vector,
    width: float,
    height: float,
    mat_idx: int,
    seed: int,
    ao_min: float = 0.76,
    ao_max: float = 1.00,
    double_cross: bool = True,
) -> List[bmesh.types.BMFace]:
    """Place a 3D volumetric leaf-cluster rosette (outer domed card + optional perpendicular cross card)."""
    out_dir = center_g - lobe_center_g
    if out_dir.length_squared < 1e-6:
        out_dir = Vector((0.0, 1.0, 0.0))
    else:
        out_dir.normalize()

    # Local frame on lobe surface
    ref = Vector((0.0, 1.0, 0.0)) if abs(out_dir.y) < 0.88 else Vector((1.0, 0.0, 0.0))
    tan1 = ref.cross(out_dir).normalized()
    tan2 = out_dir.cross(tan1).normalized()

    spin = hash1(seed, 17) * math.tau
    up1 = (tan1 * math.cos(spin) + tan2 * math.sin(spin)).normalized()
    tilt = (hash1(seed, 31) - 0.5) * 0.35
    fwd1 = (out_dir + tan2 * tilt).normalized()

    h_t = clamp((center_g.y - lobe_center_g.y) * 0.4 + 0.65, 0.0, 1.0)
    ao_b = lerp(ao_min, ao_max * 0.94, h_t)
    ao_t = lerp(ao_min * 1.08, ao_max, h_t)

    faces = add_curved_leaf_card(
        bm, col_layer, uv_layer, radial_targets,
        center_g, fwd1, up1, width, height, width * 0.16,
        lobe_center_g, mat_idx, ao_base=ao_b, ao_tip=ao_t,
    )

    if double_cross:
        # Crossed oblique card pitched ~68 deg from tangential so edge-on views stay lush & dense!
        rot_angle = spin + math.pi * 0.42 + (hash1(seed, 53) - 0.5) * 0.25
        axis_perp = (tan1 * math.cos(rot_angle) + tan2 * math.sin(rot_angle)).normalized()
        fwd2 = (axis_perp * 0.88 + out_dir * 0.47).normalized()
        up2 = (out_dir * 0.85 - axis_perp * 0.52).normalized()
        faces.extend(
            add_curved_leaf_card(
                bm, col_layer, uv_layer, radial_targets,
                center_g, fwd2, up2, width * 0.92, height * 0.92, width * 0.12,
                lobe_center_g, mat_idx, ao_base=ao_b * 0.97, ao_tip=ao_t,
            )
        )
    return faces


def finalize_tree_object(
    bm: bmesh.types.BMesh,
    name: str,
    mat_names: Sequence[str],
    radial_targets: Dict[bmesh.types.BMVert, Vector],
    foliage_mat_indices: Sequence[int],
    bark_mat_idx: int = 0,
    blend_weight: float = 0.78,
) -> bpy.types.Object:
    """Finalize mesh: split sharp bark edges, triangulate, and apply blended radial foliage normals."""
    bm.normal_update()

    # Keep bark sharp where > 42 deg; keep foliage cards untouched (never merge/weld double-sided vertices!)
    thresh = math.radians(42.0)
    sharp_bark_edges = [
        e for e in bm.edges
        if len(e.link_faces) == 2
        and all(f.material_index == bark_mat_idx for f in e.link_faces)
        and e.calc_face_angle(0.0) > thresh
    ]
    if sharp_bark_edges:
        bmesh.ops.split_edges(bm, edges=sharp_bark_edges)

    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.normal_update()

    # Record per-face loop target normals BEFORE freeing bm
    # Blender mesh loop order matches BMFace loop order after to_mesh()
    face_targets: List[List[Tuple[float, float, float]]] = []
    foliage_set = set(foliage_mat_indices)
    for f in bm.faces:
        f_n = f.normal.normalized() if f.normal.length_squared > 1e-8 else Vector((0.0, 0.0, 1.0))
        per_loop: List[Tuple[float, float, float]] = []
        is_foliage = f.material_index in foliage_set
        for l in f.loops:
            if is_foliage and l.vert in radial_targets:
                rad_n = radial_targets[l.vert]
                blended = f_n.lerp(rad_n, blend_weight).normalized()
                per_loop.append((blended.x, blended.y, blended.z))
            else:
                vn = l.vert.normal.normalized() if l.vert.normal.length_squared > 1e-8 else f_n
                per_loop.append((vn.x, vn.y, vn.z))
        face_targets.append(per_loop)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    for mname in mat_names:
        mesh.materials.append(create_material(mname))

    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    if len(mesh.color_attributes) > 0:
        mesh.color_attributes.active_color = mesh.color_attributes[0]
        mesh.color_attributes.render_color_index = 0
    mesh.update()

    # Apply exact blended radial foliage + smooth bark normals in Blender 5.2
    flat_normals: List[Tuple[float, float, float]] = []
    for p_idx, poly in enumerate(mesh.polygons):
        targets = face_targets[p_idx]
        if len(targets) == poly.loop_total:
            flat_normals.extend(targets)
        else:
            pn = poly.normal
            flat_normals.extend([(pn.x, pn.y, pn.z)] * poly.loop_total)
    if len(flat_normals) == len(mesh.loops):
        mesh.normals_split_custom_set(flat_normals)

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# 1. r28_oak_tree_3d.glb (~2,400-3,600 tris, H ~ 6.2m, R ~ 2.6m)
# ---------------------------------------------------------------------------
def build_oak_tree_3d() -> bpy.types.Object:
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    uv_layer = bm.loops.layers.uv.verify()
    radial_targets: Dict[bmesh.types.BMVert, Vector] = {}

    MAT_BARK, MAT_CORE, MAT_LEAVES = 0, 1, 2

    # 1. Gnarled flared-root oak trunk extending to Y = -0.25m (no slope floating!)
    trunk_rings = [
        (Vector((0.00, -0.25, 0.00)), 0.46, 0.78),
        (Vector((0.00,  0.00, 0.00)), 0.40, 0.82),
        (Vector((-0.03, 0.65, 0.02)), 0.31, 0.86),
        (Vector((-0.06, 1.45, -0.03)), 0.27, 0.90),
        (Vector((-0.02, 2.35, 0.01)), 0.24, 0.94),
        (Vector((0.00,  2.75, 0.00)), 0.19, 0.95),
    ]
    add_bark_tube(bm, col_layer, uv_layer, trunk_rings, sides=8, mat_idx=MAT_BARK, fluting_amp=0.14, seed=11)

    # 5 flared root buttresses anchoring into Y = -0.25m
    for ri in range(5):
        ang = ri * (math.tau / 5.0) + 0.28
        dx, dz = math.cos(ang), math.sin(ang)
        root_rings = [
            (Vector((dx * 0.68, -0.25, dz * 0.68)), 0.11, 0.75),
            (Vector((dx * 0.50,  0.02, dz * 0.50)), 0.15, 0.80),
            (Vector((dx * 0.30,  0.34, dz * 0.30)), 0.16, 0.85),
            (Vector((dx * 0.12,  0.82, dz * 0.12)), 0.13, 0.88),
        ]
        add_bark_tube(bm, col_layer, uv_layer, root_rings, sides=5, mat_idx=MAT_BARK, fluting_amp=0.05, seed=20 + ri)

    # 5 spreading 3D primary branches + 10 secondary branch forks
    fork_origin = Vector((-0.02, 2.28, 0.01))
    primary_specs = [
        (Vector((-1.36, 3.65,  0.86)), 0.10, Vector((-1.58, 3.92,  0.96)), (1.02, 0.86, 0.96)),
        (Vector(( 1.42, 3.92,  0.72)), 0.10, Vector(( 1.62, 4.18,  0.76)), (1.00, 0.88, 0.95)),
        (Vector((-0.92, 4.45, -1.22)), 0.09, Vector((-1.04, 4.70, -1.30)), (1.04, 0.92, 0.98)),
        (Vector(( 1.10, 3.48, -1.16)), 0.09, Vector(( 1.24, 3.74, -1.24)), (0.96, 0.84, 0.92)),
        (Vector(( 0.08, 4.68,  0.14)), 0.10, Vector(( 0.08, 5.02,  0.10)), (1.16, 0.96, 1.10)),
    ]

    lobe_defs: List[Tuple[Vector, Tuple[float, float, float], int]] = []
    for bi, (tip, tip_r, lobe_c, lobe_r) in enumerate(primary_specs):
        mid = fork_origin.lerp(tip, 0.48) + Vector((0.0, 0.28, 0.0))
        add_bark_tube(
            bm, col_layer, uv_layer,
            [(fork_origin, 0.19, 0.84), (mid, 0.14, 0.90), (tip, tip_r, 0.95)],
            sides=6, mat_idx=MAT_BARK, fluting_amp=0.06, seed=40 + bi,
        )
        # 2 visible secondary twigs per primary branch reaching toward outer leaf clusters
        out_xz = Vector((tip.x, 0.0, tip.z))
        if out_xz.length_squared < 1e-4:
            out_xz = Vector((1.0, 0.0, 0.0))
        else:
            out_xz.normalize()
        side_xz = Vector((-out_xz.z, 0.0, out_xz.x))
        for si, s_sign in enumerate((-1.0, 1.0)):
            tw_origin = mid.lerp(tip, 0.55)
            tw_tip = tip + out_xz * 0.42 + side_xz * (s_sign * 0.52) + Vector((0.0, 0.44 + 0.16 * si, 0.0))
            add_bark_tube(
                bm, col_layer, uv_layer,
                [(tw_origin, tip_r * 0.95, 0.88), (tw_tip, 0.042, 0.96)],
                sides=5, mat_idx=MAT_BARK, fluting_amp=0.04, seed=60 + bi * 2 + si,
            )
        lobe_defs.append((lobe_c, lobe_r, bi + 1))

    # Extra upper-front & back-crown sub-lobes for lush asymmetric silhouette
    lobe_defs.append((Vector((-0.55, 4.92,  0.72)), (0.92, 0.78, 0.86), 6))
    lobe_defs.append((Vector(( 0.68, 4.86, -0.58)), (0.88, 0.76, 0.84), 7))

    # 2. Sculpted asymmetric inner leaf-mound core (subdivisions=2 -> 80 tris * 7 = 560 tris)
    for lc, lr, lseed in lobe_defs:
        core_r = (lr[0] * 0.64, lr[1] * 0.64, lr[2] * 0.64)
        add_foliage_core_mound(
            bm, col_layer, uv_layer, radial_targets,
            lc, core_r, MAT_CORE, subdivisions=2,
            ao_min=0.73, ao_max=0.90, uv_center_box=(0.30, 0.70, 0.30, 0.70), seed=lseed,
        )

    # 3. ~88 angled 3D overlapping curved alpha-cutout oak leaf-cluster cards (with crossed pairs!)
    # Placed in 3D spherical shells around every sub-crown lobe
    card_idx = 0
    for l_idx, (lc, lr, lseed) in enumerate(lobe_defs):
        n_cards = 14 if l_idx == 4 else 12
        golden_angle = math.pi * (3.0 - math.sqrt(5.0))
        for ci in range(n_cards):
            t = (ci + 0.5) / float(n_cards)
            # Bias slightly upper/outer so bottom branches peek cleanly underneath!
            y_norm = lerp(-0.48, 0.95, t)
            r_horiz = math.sqrt(max(0.05, 1.0 - y_norm * y_norm))
            phi = ci * golden_angle + lseed * 1.37
            dir_v = Vector((math.cos(phi) * r_horiz, y_norm, math.sin(phi) * r_horiz))
            rad_shell = 0.84 + 0.16 * hash1(card_idx, 101)
            pos = Vector((
                clamp(lc.x + dir_v.x * lr[0] * rad_shell, -2.55, 2.55),
                clamp(lc.y + dir_v.y * lr[1] * rad_shell, 2.55, 6.20),
                clamp(lc.z + dir_v.z * lr[2] * rad_shell, -2.55, 2.55),
            ))
            sz = lerp(1.18, 1.48, hash1(card_idx, 137))
            add_crossed_rosette_cluster(
                bm, col_layer, uv_layer, radial_targets,
                pos, lc, sz, sz, MAT_LEAVES, seed=200 + card_idx,
                ao_min=0.76, ao_max=1.00, double_cross=True,
            )
            card_idx += 1

    # Add 6 sunlit crown-apex rosettes so top silhouette breaks up organically up to ~6.2m
    apex_c = Vector((0.05, 5.20, 0.05))
    for ai in range(6):
        ang = ai * (math.tau / 6.0) + 0.25
        pos = Vector((
            apex_c.x + math.cos(ang) * 0.55,
            5.55 + 0.18 * hash1(ai, 301),
            apex_c.z + math.sin(ang) * 0.55,
        ))
        add_crossed_rosette_cluster(
            bm, col_layer, uv_layer, radial_targets,
            pos, apex_c, 1.32, 1.32, MAT_LEAVES, seed=400 + ai,
            ao_min=0.86, ao_max=1.00, double_cross=True,
        )

    return finalize_tree_object(
        bm,
        "r28_oak_tree_3d",
        ["mat_r28_bark", "mat_r28_oak_core", "mat_r28_oak_leaves"],
        radial_targets,
        foliage_mat_indices=(MAT_CORE, MAT_LEAVES),
        bark_mat_idx=MAT_BARK,
        blend_weight=0.78,
    )


# ---------------------------------------------------------------------------
# 2. Shared Alpine 3D Pine Builder (Real 3D Bough Arms + Drooping Needle Fans)
# ---------------------------------------------------------------------------
def _build_single_pine_into_bmesh(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    uv_layer: bmesh.types.BMLayerItem,
    radial_targets: Dict[bmesh.types.BMVert, Vector],
    base_pos: Vector,
    height: float,
    base_radius: float,
    num_whorls: int,
    seed: int,
    lean_xz: Tuple[float, float],
    cards_per_arm: int,
    double_sided_arm_cards: bool,
    grid_3x3: bool = True,
    mat_bark: int = 0,
    mat_core: int = 1,
    mat_leaves: int = 2,
) -> None:
    # 1. Tapered cedar trunk + roots down to Y = -0.25m
    trunk_h = height * 0.94
    trunk_rings: List[Tuple[Vector, float, float]] = []
    for k in range(7):
        t = k / 6.0
        y = lerp(-0.25, trunk_h, t)
        r = base_radius * (0.145 * ((1.0 - clamp(t, 0.0, 1.0)) ** 1.10) + 0.016)
        if k == 0:
            r *= 1.35
        cx = base_pos.x + lean_xz[0] * (t * t)
        cz = base_pos.z + lean_xz[1] * (t * t)
        trunk_rings.append((Vector((cx, base_pos.y + y, cz)), r, lerp(0.76, 0.96, t)))
    add_bark_tube(bm, col_layer, uv_layer, trunk_rings, sides=7, mat_idx=mat_bark, fluting_amp=0.10, seed=seed)

    # 4 flared root buttresses at Y = -0.25 .. +0.55m
    for ri in range(4):
        ang = ri * (math.tau / 4.0) + 0.4 + hash1(seed, ri) * 0.3
        dx, dz = math.cos(ang), math.sin(ang)
        rr = base_radius * 0.24
        add_bark_tube(
            bm, col_layer, uv_layer,
            [
                (base_pos + Vector((dx * rr, -0.25, dz * rr)), 0.08, 0.74),
                (base_pos + Vector((dx * rr * 0.45, 0.14, dz * rr * 0.45)), 0.11, 0.80),
                (base_pos + Vector((dx * 0.06, 0.62, dz * 0.06)), 0.09, 0.84),
            ],
            sides=4, mat_idx=mat_bark, fluting_amp=0.04, seed=seed + 10 + ri,
        )

    # 2. Staggered overlapping 3D branch whorls (real visible brown boughs + drooping alpine spruce skirts!)
    for w in range(num_whorls):
        wt = w / max(1, num_whorls - 1)
        wy = lerp(height * 0.22, height * 0.88, wt)
        w_rad = base_radius * lerp(1.00, 0.18, wt ** 0.82)
        n_arms = 6 if w < num_whorls - 3 else (5 if w < num_whorls - 1 else 4)
        t_tr = clamp(wy / trunk_h, 0.0, 1.0)
        cx = base_pos.x + lean_xz[0] * (t_tr * t_tr)
        cz = base_pos.z + lean_xz[1] * (t_tr * t_tr)
        whorl_center = Vector((cx, base_pos.y + wy, cz))

        for ai in range(n_arms):
            ang = (math.tau * ai / n_arms) + w * 0.72 + (hash2(w, ai, seed) - 0.5) * 0.24
            dir_xz = Vector((math.cos(ang), 0.0, math.sin(ang)))
            side_xz = Vector((-dir_xz.z, 0.0, dir_xz.x))
            arm_len = w_rad * lerp(0.86, 1.12, hash2(ai, w, seed + 5))
            droop = lerp(0.32, 0.14, wt)
            arm_r0 = lerp(0.082, 0.026, wt)

            p0 = whorl_center + Vector((0.0, (hash2(w, ai, seed + 9) - 0.5) * 0.18, 0.0))
            p1 = p0 + dir_xz * (arm_len * 0.45) + Vector((0.0, -droop * arm_len * 0.36, 0.0))
            p2 = p0 + dir_xz * (arm_len * 0.84) + Vector((0.0, -droop * arm_len * 0.52 + 0.05, 0.0))

            # Real visible 3D brown bark bough arm
            if arm_len > 0.35:
                add_bark_tube(
                    bm, col_layer, uv_layer,
                    [(p0, arm_r0, 0.80), (p1, arm_r0 * 0.66, 0.86), (p2, 0.020, 0.92)],
                    sides=5 if w < 3 else 4,
                    mat_idx=mat_bark,
                    fluting_amp=0.04,
                    seed=seed + w * 19 + ai,
                )

            # Overlapping drooping spruce needle-fan cards hugging & cascading off every bough arm
            for ci in range(cards_per_arm):
                ct = (ci + 0.35) / float(cards_per_arm)
                anchor = p0.lerp(p2, clamp(ct * 0.85, 0.12, 0.90)) + Vector((0.0, 0.05, 0.0))
                card_w = max(0.66, arm_len * lerp(0.88, 0.70, ct) * lerp(1.02, 1.32, wt))
                card_h = max(0.70, arm_len * lerp(0.82, 0.66, ct) * lerp(1.02, 1.32, wt))

                # Cascade pitch downward (~28-36 deg) so tiers overlap naturally without plunging into ground!
                up_out = (dir_xz * 0.84 + Vector((0.0, -lerp(0.46, 0.30, wt), 0.0))).normalized()
                fwd_top = (Vector((0.0, 0.86, 0.0)) + dir_xz * 0.50).normalized()
                ao_b = lerp(0.75, 0.90, wt)
                ao_t = lerp(0.88, 1.00, wt)
                add_curved_leaf_card(
                    bm, col_layer, uv_layer, radial_targets,
                    anchor, fwd_top, up_out, card_w, card_h, card_w * 0.15,
                    whorl_center, mat_leaves, ao_base=ao_b, ao_tip=ao_t,
                    uv_anchor_bottom=True, grid_3x3=grid_3x3,
                )

                # Side-tilted drooping wing card for full 3D needle volume from 360 deg
                if (double_sided_arm_cards and w < num_whorls - 2) or ci == cards_per_arm - 1:
                    wing_sign = 1.0 if ((ai + ci) % 2 == 0) else -1.0
                    fwd_wing = (side_xz * wing_sign * 0.74 + Vector((0.0, 0.58, 0.0)) + dir_xz * 0.34).normalized()
                    up_wing = (dir_xz * 0.78 + side_xz * (wing_sign * 0.22) + Vector((0.0, -0.44, 0.0))).normalized()
                    add_curved_leaf_card(
                        bm, col_layer, uv_layer, radial_targets,
                        anchor + Vector((0.0, -0.04, 0.0)),
                        fwd_wing, up_wing, card_w * 0.88, card_h * 0.86, card_w * 0.12,
                        whorl_center, mat_leaves, ao_base=ao_b * 0.96, ao_tip=ao_t,
                        uv_anchor_bottom=True, grid_3x3=False,
                    )

        # Compact inner spruce pad around whorl hub so center isn't hollow
        if w < num_whorls - 1:
            pad_r = max(0.22, w_rad * 0.38)
            add_foliage_core_mound(
                bm, col_layer, uv_layer, radial_targets,
                whorl_center + Vector((0.0, 0.06, 0.0)),
                (pad_r, max(0.20, height * 0.055), pad_r),
                mat_core, subdivisions=1,
                ao_min=0.73, ao_max=0.88, uv_center_box=(0.36, 0.64, 0.30, 0.62),
                seed=seed + 100 + w,
            )

    # 3. Tapered spruce spire crown tip (conical drooping skirtlets + pointed apex)
    apex_center = base_pos + Vector((lean_xz[0] * 0.98, height * 0.92, lean_xz[1] * 0.98))
    for tier_i, (ty_f, tr_m, cw_m, ch_m) in enumerate([(0.89, 0.22, 0.72, 0.84), (0.94, 0.10, 0.48, 0.68)]):
        ty = base_pos.y + height * ty_f
        for si in range(4):
            ang = si * (math.tau / 4.0) + tier_i * 0.75
            dir_xz = Vector((math.cos(ang), 0.0, math.sin(ang)))
            up_sp = (Vector((0.0, 0.55 + tier_i * 0.28, 0.0)) + dir_xz * 0.72).normalized()
            fwd_sp = (dir_xz * 0.84 + Vector((0.0, 0.54, 0.0))).normalized()
            add_curved_leaf_card(
                bm, col_layer, uv_layer, radial_targets,
                Vector((apex_center.x + dir_xz.x * tr_m, ty, apex_center.z + dir_xz.z * tr_m)),
                fwd_sp, up_sp, cw_m, ch_m, cw_m * 0.14,
                apex_center, mat_leaves, ao_base=0.88, ao_tip=1.00,
                uv_anchor_bottom=True, grid_3x3=grid_3x3,
            )


def build_pine_tall_3d() -> bpy.types.Object:
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    uv_layer = bm.loops.layers.uv.verify()
    radial_targets: Dict[bmesh.types.BMVert, Vector] = {}

    _build_single_pine_into_bmesh(
        bm, col_layer, uv_layer, radial_targets,
        base_pos=Vector((0.0, 0.0, 0.0)),
        height=8.4,
        base_radius=2.40,
        num_whorls=9,
        seed=307,
        lean_xz=(0.10, -0.06),
        cards_per_arm=2,
        double_sided_arm_cards=True,
        grid_3x3=True,
    )

    return finalize_tree_object(
        bm,
        "r28_pine_tall_3d",
        ["mat_r28_bark", "mat_r28_pine_core", "mat_r28_pine_leaves"],
        radial_targets,
        foliage_mat_indices=(1, 2),
        bark_mat_idx=0,
        blend_weight=0.78,
    )


def build_pine_cluster_3d() -> bpy.types.Object:
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    uv_layer = bm.loops.layers.uv.verify()
    radial_targets: Dict[bmesh.types.BMVert, Vector] = {}

    # Main tall alpine pine + companion medium pine + young sapling (compact 4-tri curved fans for 3k-4.2k budget!)
    _build_single_pine_into_bmesh(
        bm, col_layer, uv_layer, radial_targets,
        base_pos=Vector((-0.34, 0.0, -0.22)),
        height=7.6,
        base_radius=1.95,
        num_whorls=7,
        seed=401,
        lean_xz=(-0.10, -0.06),
        cards_per_arm=2,
        double_sided_arm_cards=False,
        grid_3x3=False,
    )
    _build_single_pine_into_bmesh(
        bm, col_layer, uv_layer, radial_targets,
        base_pos=Vector((0.88, 0.0, 0.34)),
        height=5.5,
        base_radius=1.42,
        num_whorls=6,
        seed=433,
        lean_xz=(0.14, 0.08),
        cards_per_arm=2,
        double_sided_arm_cards=False,
        grid_3x3=False,
    )
    _build_single_pine_into_bmesh(
        bm, col_layer, uv_layer, radial_targets,
        base_pos=Vector((-0.96, 0.0, 0.66)),
        height=3.8,
        base_radius=1.02,
        num_whorls=4,
        seed=467,
        lean_xz=(-0.12, 0.10),
        cards_per_arm=2,
        double_sided_arm_cards=False,
        grid_3x3=False,
    )

    return finalize_tree_object(
        bm,
        "r28_pine_cluster_3d",
        ["mat_r28_bark", "mat_r28_pine_core", "mat_r28_pine_leaves"],
        radial_targets,
        foliage_mat_indices=(1, 2),
        bark_mat_idx=0,
        blend_weight=0.78,
    )


# ---------------------------------------------------------------------------
# 4. r28_cypress_3d.glb (~900-1,400 tris, H ~ 3.8m)
# ---------------------------------------------------------------------------
def build_cypress_3d() -> bpy.types.Object:
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    uv_layer = bm.loops.layers.uv.verify()
    radial_targets: Dict[bmesh.types.BMVert, Vector] = {}
    MAT_BARK, MAT_CORE, MAT_LEAVES = 0, 1, 2

    # 1. Slender cypress trunk (roots at Y=-0.25m, visible bare bark up to Y=0.72m)
    trunk_rings = [
        (Vector((0.0, -0.25, 0.0)), 0.22, 0.78),
        (Vector((0.0,  0.00, 0.0)), 0.17, 0.82),
        (Vector((0.0,  0.65, 0.0)), 0.13, 0.86),
        (Vector((0.0,  1.80, 0.0)), 0.09, 0.90),
        (Vector((0.0,  3.15, 0.0)), 0.03, 0.94),
    ]
    add_bark_tube(bm, col_layer, uv_layer, trunk_rings, sides=6, mat_idx=MAT_BARK, fluting_amp=0.06, seed=501)

    # 4 small upward-swept lower side twigs peeking out around Y=0.65..1.1m
    for ti in range(4):
        ang = ti * (math.tau / 4.0) + 0.35
        dx, dz = math.cos(ang), math.sin(ang)
        add_bark_tube(
            bm, col_layer, uv_layer,
            [
                (Vector((dx * 0.08, 0.62, dz * 0.08)), 0.045, 0.82),
                (Vector((dx * 0.28, 1.05, dz * 0.28)), 0.022, 0.88),
            ],
            sides=4, mat_idx=MAT_BARK, seed=510 + ti,
        )

    # 2. Compact slender flame-shaped inner core (subdivisions=2 -> 240 tris, rounder internal silhouette!)
    core_lobes = [
        (Vector((0.0, 1.25, 0.0)), (0.34, 0.56, 0.34), 1),
        (Vector((0.0, 2.15, 0.0)), (0.28, 0.62, 0.28), 2),
        (Vector((0.0, 2.95, 0.0)), (0.17, 0.48, 0.17), 3),
    ]
    for lc, lr, lseed in core_lobes:
        add_foliage_core_mound(
            bm, col_layer, uv_layer, radial_targets,
            lc, lr, MAT_CORE, subdivisions=2,
            ao_min=0.74, ao_max=0.92, uv_center_box=(0.32, 0.68, 0.30, 0.72), seed=lseed,
        )

    # 3. Spiraled staggered tiers of upright feathery cypress sprig cards (3.8m flame silhouette)
    tier_specs = [
        (0.90, 0.50, 7, 0.82, 0.96, 0.78),
        (1.30, 0.56, 8, 0.84, 1.04, 0.82),
        (1.75, 0.52, 8, 0.80, 1.02, 0.85),
        (2.20, 0.44, 7, 0.72, 0.98, 0.89),
        (2.65, 0.34, 6, 0.62, 0.90, 0.93),
        (3.05, 0.23, 5, 0.50, 0.82, 0.96),
        (3.40, 0.14, 4, 0.38, 0.72, 0.98),
    ]
    card_seed = 600
    for ti, (ty, trad, n_c, cw, ch, ao_v) in enumerate(tier_specs):
        tier_center = Vector((0.0, ty, 0.0))
        for ci in range(n_c):
            ang = (math.tau * ci / n_c) + ti * 0.55 + (hash2(ti, ci, 61) - 0.5) * 0.18
            dir_xz = Vector((math.cos(ang), 0.0, math.sin(ang)))
            side_xz = Vector((-dir_xz.z, 0.0, dir_xz.x))
            pos = Vector((dir_xz.x * trad * 0.72, ty, dir_xz.z * trad * 0.72))
            up_v = (Vector((0.0, 0.94, 0.0)) + dir_xz * 0.22).normalized()
            fwd_out = (dir_xz * 0.86 + Vector((0.0, 0.38, 0.0))).normalized()
            # Main outward-facing upright plume card
            add_curved_leaf_card(
                bm, col_layer, uv_layer, radial_targets,
                pos, fwd_out, up_v, cw, ch, cw * 0.16,
                tier_center, MAT_LEAVES, ao_base=ao_v * 0.92, ao_tip=min(1.0, ao_v * 1.04),
            )
            # Cross-angled radial feather fin for full 360-deg silhouette break-up
            fwd_side = (side_xz * (1.0 if ci % 2 == 0 else -1.0) * 0.85 + dir_xz * 0.52).normalized()
            add_curved_leaf_card(
                bm, col_layer, uv_layer, radial_targets,
                pos, fwd_side, up_v, cw * 0.82, ch * 0.92, cw * 0.12,
                tier_center, MAT_LEAVES, ao_base=ao_v * 0.90, ao_tip=min(1.0, ao_v * 1.03),
            )
            card_seed += 1

    # Pointed cypress crown flame tip reaching ~3.80m
    apex_c = Vector((0.0, 3.45, 0.0))
    for ai in range(3):
        ang = ai * (math.tau / 3.0) + 0.2
        fwd = Vector((math.cos(ang), 0.18, math.sin(ang))).normalized()
        add_curved_leaf_card(
            bm, col_layer, uv_layer, radial_targets,
            Vector((0.0, 3.48, 0.0)), fwd, Vector((0.0, 1.0, 0.0)),
            0.38, 0.64, 0.05, apex_c, MAT_LEAVES, ao_base=0.90, ao_tip=1.00,
        )

    return finalize_tree_object(
        bm,
        "r28_cypress_3d",
        ["mat_r28_bark", "mat_r28_cypress_core", "mat_r28_cypress_leaves"],
        radial_targets,
        foliage_mat_indices=(MAT_CORE, MAT_LEAVES),
        bark_mat_idx=MAT_BARK,
        blend_weight=0.78,
    )


# ---------------------------------------------------------------------------
# 5. r28_shrub_3d.glb (~400-700 tris, H ~ 1.05m)
# ---------------------------------------------------------------------------
def build_shrub_3d() -> bpy.types.Object:
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    uv_layer = bm.loops.layers.uv.verify()
    radial_targets: Dict[bmesh.types.BMVert, Vector] = {}
    MAT_BARK, MAT_CORE, MAT_LEAVES = 0, 1, 2

    # 1. Small woody basal stems tucked inside the bush skirt (-0.10m .. +0.26m)
    for si in range(3):
        ang = si * (math.tau / 3.0) + 0.4
        dx, dz = math.cos(ang), math.sin(ang)
        add_bark_tube(
            bm, col_layer, uv_layer,
            [
                (Vector((dx * 0.04, -0.10, dz * 0.04)), 0.04, 0.78),
                (Vector((dx * 0.14,  0.26, dz * 0.14)), 0.025, 0.88),
            ],
            sides=4, mat_idx=MAT_BARK, seed=700 + si,
        )

    # 2. Compact 3-lobe inner leafy core seated close to ground (Y=0.10..0.75m)
    bush_lobes = [
        (Vector(( 0.00, 0.42,  0.00)), (0.44, 0.36, 0.42), 1),
        (Vector((-0.34, 0.32,  0.14)), (0.32, 0.28, 0.32), 2),
        (Vector(( 0.34, 0.34, -0.14)), (0.32, 0.28, 0.32), 3),
    ]
    for lc, lr, lseed in bush_lobes:
        core_r = (lr[0] * 0.66, lr[1] * 0.66, lr[2] * 0.66)
        add_foliage_core_mound(
            bm, col_layer, uv_layer, radial_targets,
            lc, core_r, MAT_CORE, subdivisions=1,
            ao_min=0.76, ao_max=0.94, uv_center_box=(0.30, 0.68, 0.34, 0.72), seed=lseed,
        )

    # 3. 34 layered angled 3D blossom-leaf sprig cards grounded cleanly near Y=0.05..1.05m
    golden_angle = math.pi * (3.0 - math.sqrt(5.0))
    c_idx = 0
    for l_idx, (lc, lr, lseed) in enumerate(bush_lobes):
        n_c = 16 if l_idx == 0 else 9
        for ci in range(n_c):
            t = (ci + 0.5) / float(n_c)
            y_n = lerp(-0.42, 0.96, t)
            r_h = math.sqrt(max(0.05, 1.0 - y_n * y_n))
            phi = ci * golden_angle + lseed * 1.4
            d_v = Vector((math.cos(phi) * r_h, y_n, math.sin(phi) * r_h))
            pos = Vector((
                lc.x + d_v.x * lr[0] * 0.94,
                clamp(lc.y + d_v.y * lr[1] * 0.94, 0.25, 0.84),
                lc.z + d_v.z * lr[2] * 0.94,
            ))
            sz = lerp(0.58, 0.76, hash1(c_idx, 777))
            add_crossed_rosette_cluster(
                bm, col_layer, uv_layer, radial_targets,
                pos, lc, sz, sz, MAT_LEAVES, seed=750 + c_idx,
                ao_min=0.80, ao_max=1.00, double_cross=(ci % 2 == 0),
            )
            c_idx += 1

    return finalize_tree_object(
        bm,
        "r28_shrub_3d",
        ["mat_r28_bark", "mat_r28_shrub_core", "mat_r28_shrub_blossoms"],
        radial_targets,
        foliage_mat_indices=(MAT_CORE, MAT_LEAVES),
        bark_mat_idx=MAT_BARK,
        blend_weight=0.78,
    )


# ---------------------------------------------------------------------------
# Binary GLB Inspection (Checks Triangle Budget, BBox, Attributes & COLOR_0 Luma)
# ---------------------------------------------------------------------------
def _read_accessor_floats(gltf: dict, bin_blob: bytes, acc_idx: int) -> List[Tuple[float, ...]]:
    acc = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    comp_type = acc["componentType"]
    acc_type = acc["type"]
    count = int(acc["count"])
    normalized = bool(acc.get("normalized", False))

    n_comps = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[acc_type]
    fmt_char, byte_sz, norm_div = {
        5126: ("f", 4, 1.0),
        5121: ("B", 1, 255.0),
        5123: ("H", 2, 65535.0),
    }[comp_type]

    offset = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
    stride = int(bv.get("byteStride", n_comps * byte_sz))

    rows: List[Tuple[float, ...]] = []
    for i in range(count):
        base = offset + i * stride
        vals = struct.unpack_from(f"<{n_comps}{fmt_char}", bin_blob, base)
        if normalized and comp_type != 5126:
            vals = tuple(v / norm_div for v in vals)
        rows.append(vals)
    return rows


def inspect_glb(glb_path: str) -> Dict[str, object]:
    with open(glb_path, "rb") as f:
        magic, _version, _total_len = struct.unpack("<III", f.read(12))
        assert magic == 0x46546C67, f"Invalid GLB magic in {glb_path}"
        json_len, json_type = struct.unpack("<II", f.read(8))
        assert json_type == 0x4E4F534A
        gltf = json.loads(f.read(json_len).decode("utf-8"))
        bin_blob = b""
        hdr = f.read(8)
        if len(hdr) == 8:
            bin_len, bin_type = struct.unpack("<II", hdr)
            if bin_type == 0x004E4942:
                bin_blob = f.read(bin_len)

    accessors = gltf.get("accessors", [])
    min_xyz = [float("inf")] * 3
    max_xyz = [float("-inf")] * 3
    tri_count = 0
    vert_count = 0
    has_color_0 = True
    has_uvs = True
    has_normals = True
    min_luma = float("inf")
    max_luma = float("-inf")

    for m in gltf.get("meshes", []):
        for prim in m.get("primitives", []):
            attrs = prim.get("attributes", {})
            if "COLOR_0" not in attrs:
                has_color_0 = False
            else:
                cols = _read_accessor_floats(gltf, bin_blob, attrs["COLOR_0"])
                for c in cols:
                    lum = 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]
                    min_luma = min(min_luma, lum)
                    max_luma = max(max_luma, lum)
            if "TEXCOORD_0" not in attrs:
                has_uvs = False
            if "NORMAL" not in attrs:
                has_normals = False
            if "POSITION" in attrs:
                p_acc = accessors[attrs["POSITION"]]
                vert_count += int(p_acc.get("count", 0))
                pmin = p_acc.get("min", [0.0, 0.0, 0.0])
                pmax = p_acc.get("max", [0.0, 0.0, 0.0])
                for a in range(3):
                    min_xyz[a] = min(min_xyz[a], float(pmin[a]))
                    max_xyz[a] = max(max_xyz[a], float(pmax[a]))
            if "indices" in prim:
                tri_count += int(accessors[prim["indices"]].get("count", 0)) // 3
            elif "POSITION" in attrs:
                tri_count += int(accessors[attrs["POSITION"]].get("count", 0)) // 3

    mat_names = [m.get("name", "") for m in gltf.get("materials", [])]
    return {
        "filename": os.path.basename(glb_path),
        "bbox": [[round(v, 4) for v in min_xyz], [round(v, 4) for v in max_xyz]],
        "dimensions_m": [round(max_xyz[a] - min_xyz[a], 4) for a in range(3)],
        "triangle_count": tri_count,
        "vertex_count": vert_count,
        "has_color_0": has_color_0,
        "has_uvs": has_uvs,
        "has_normals": has_normals,
        "color0_luma_range": [round(min_luma, 4), round(max_luma, 4)],
        "materials": mat_names,
        "file_size_bytes": os.path.getsize(glb_path),
    }


ASSET_SPECS: List[Tuple[str, int, int, Callable[[], bpy.types.Object]]] = [
    ("r28_oak_tree_3d.glb", 2400, 3600, build_oak_tree_3d),
    ("r28_pine_tall_3d.glb", 2000, 3000, build_pine_tall_3d),
    ("r28_pine_cluster_3d.glb", 3000, 4200, build_pine_cluster_3d),
    ("r28_cypress_3d.glb", 900, 1400, build_cypress_3d),
    ("r28_shrub_3d.glb", 400, 700, build_shrub_3d),
]


def _validate_tree_contract(info: Dict[str, object], tri_min: int, tri_max: int) -> None:
    fname = str(info["filename"])
    tris = int(info["triangle_count"])  # type: ignore[arg-type]
    bmin, bmax = info["bbox"]  # type: ignore[misc]
    luma_lo, luma_hi = info["color0_luma_range"]  # type: ignore[misc]
    assert info["file_size_bytes"] > 0, f"Empty GLB: {fname}"
    assert info["has_color_0"], f"Missing COLOR_0: {fname}"
    assert info["has_uvs"], f"Missing TEXCOORD_0: {fname}"
    assert info["has_normals"], f"Missing NORMAL: {fname}"
    assert tri_min <= tris <= tri_max, f"{fname} tris={tris} outside [{tri_min}, {tri_max}]"
    assert luma_lo >= 0.65, f"{fname} dark vertex color min_luma={luma_lo} < 0.65!"
    assert luma_hi >= 0.85, f"{fname} dull vertex color max_luma={luma_hi}"
    assert bmin[1] <= 0.01 and bmin[1] >= -0.35, f"{fname} root pivot Y={bmin[1]}"
    assert bmax[1] > 0.8, f"{fname} max Y={bmax[1]}"


# ---------------------------------------------------------------------------
# Multi-Angle Textured Alpha-Cutout Preview Render (Front + Side + 3/4 Top)
# ---------------------------------------------------------------------------
def _apply_preview_textures(obj: bpy.types.Object) -> None:
    tex_map = {
        "mat_r28_bark": ("r28_tree_bark.png", False),
        "mat_r28_oak_core": ("r28_oak_leaves.png", False),
        "mat_r28_oak_leaves": ("r28_oak_leaves.png", True),
        "mat_r28_pine_core": ("r28_pine_needles.png", False),
        "mat_r28_pine_leaves": ("r28_pine_needles.png", True),
        "mat_r28_cypress_core": ("r28_cypress_leaves.png", False),
        "mat_r28_cypress_leaves": ("r28_cypress_leaves.png", True),
        "mat_r28_shrub_core": ("r28_shrub_blossoms.png", False),
        "mat_r28_shrub_blossoms": ("r28_shrub_blossoms.png", True),
    }
    for mat in obj.data.materials:
        if mat is None:
            continue
        base_name = mat.name.split(".")[0]
        if base_name not in tex_map:
            continue
        tex_file, is_cutout = tex_map[base_name]
        img_path = os.path.join(TEX_DIR, tex_file)
        if not os.path.exists(img_path):
            continue

        mat.use_backface_culling = not is_cutout
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(img_path, check_existing=True)
        tex.interpolation = "Closest"
        vc = nt.nodes.new("ShaderNodeVertexColor")

        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        nt.links.new(tex.outputs["Color"], mix.inputs[6])
        nt.links.new(vc.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])

        if is_cutout:
            math_gt = nt.nodes.new("ShaderNodeMath")
            math_gt.operation = "GREATER_THAN"
            math_gt.inputs[1].default_value = 0.45
            nt.links.new(tex.outputs["Alpha"], math_gt.inputs[0])
            nt.links.new(math_gt.outputs["Value"], bsdf.inputs["Alpha"])

        bsdf.inputs["Roughness"].default_value = 0.84
        # Gentle subsurface warmth on foliage so shadows never look harsh black
        if "bark" not in base_name:
            bsdf.inputs["Subsurface Weight"].default_value = 0.25
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])


def _render_preview_sheet(glb_paths: Sequence[str], out_png: str) -> None:
    """Render 3 rows x 5 cols contact sheet (Row 1: Front, Row 2: 90-deg Side, Row 3: Elevated 3/4) using EEVEE."""
    reset_scene()
    cols = len(glb_paths)
    angles = [
        (0.0, 0.0),      # Front view
        (0.0, 90.0),     # Side view (verifies 3D branching & zero flat cards!)
        (-28.0, -38.0),  # Elevated 3/4 aerial view
    ]
    col_spacing = 3.2
    row_spacing = 3.1

    for c_idx, glb_path in enumerate(glb_paths):
        for r_idx, (pitch_deg, yaw_deg) in enumerate(angles):
            bpy.ops.import_scene.gltf(filepath=glb_path)
            imported = [o for o in bpy.context.selected_objects if o.type == "MESH"]
            if not imported:
                continue
            obj = imported[0]
            _apply_preview_textures(obj)
            pts = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
            bmin = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
            bmax = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
            dims = bmax - bmin
            scale_f = 2.4 / max(dims.x, dims.y, dims.z, 1e-4)

            obj.scale = (obj.scale.x * scale_f, obj.scale.y * scale_f, obj.scale.z * scale_f)
            bpy.context.view_layer.update()
            obj.rotation_mode = "XYZ"
            obj.rotation_euler = (math.radians(pitch_deg), 0.0, math.radians(yaw_deg))
            bpy.context.view_layer.update()
            pts2 = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
            c2 = Vector((
                0.5 * (min(p.x for p in pts2) + max(p.x for p in pts2)),
                0.5 * (min(p.y for p in pts2) + max(p.y for p in pts2)),
                0.5 * (min(p.z for p in pts2) + max(p.z for p in pts2)),
            ))
            slot_x = (c_idx - 2.0) * col_spacing
            slot_z = (1.0 - r_idx) * row_spacing
            obj.location += Vector((slot_x, 0.0, slot_z)) - c2

    sun_data = bpy.data.lights.new("PreviewSun", type="SUN")
    sun_data.energy = 3.2
    sun_data.color = (1.0, 0.90, 0.76)
    sun_obj = bpy.data.objects.new("PreviewSun", sun_data)
    sun_obj.rotation_euler = (math.radians(52.0), math.radians(-18.0), math.radians(-35.0))
    bpy.context.collection.objects.link(sun_obj)

    fill_data = bpy.data.lights.new("PreviewFill", type="SUN")
    fill_data.energy = 1.25
    fill_data.color = (0.65, 0.80, 1.0)
    fill_obj = bpy.data.objects.new("PreviewFill", fill_data)
    fill_obj.rotation_euler = (math.radians(65.0), math.radians(25.0), math.radians(145.0))
    bpy.context.collection.objects.link(fill_obj)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 17.5
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    cam_obj.location = (0.0, -20.0, 0.0)
    cam_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.collection.objects.link(cam_obj)

    sc = bpy.context.scene
    sc.camera = cam_obj
    # Use BLENDER_EEVEE_NEXT (Blender 4.2+/5.2) with fallback to BLENDER_EEVEE
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = eng
            break
        except Exception:
            continue
    sc.render.resolution_x = 2000
    sc.render.resolution_y = 1200
    sc.render.filepath = out_png
    if sc.world is None:
        sc.world = bpy.data.worlds.new("PreviewWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.28, 0.42, 0.56, 1.0)
        bg.inputs["Strength"].default_value = 0.75
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print(f"[R28-TREES] Rendered 5x3 textured multi-angle preview -> {out_png}")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--render-preview", default="", help="Optional PNG path for multi-angle contact sheet render")
    args = parser.parse_args(argv)

    t0 = time.time()
    os.makedirs(MESH_OUT_DIR, exist_ok=True)
    manifest_entries: List[Dict[str, object]] = []
    exported_paths: List[str] = []

    for filename, tri_min, tri_max, builder_fn in ASSET_SPECS:
        reset_scene()
        obj = builder_fn()

        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj

        out_path = os.path.join(MESH_OUT_DIR, filename)
        bpy.ops.export_scene.gltf(
            filepath=out_path,
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_texcoords=True,
            export_normals=True,
            export_materials="EXPORT",
            export_vertex_color="ACTIVE",
            export_extras=False,
        )

        info = inspect_glb(out_path)
        info["tri_budget"] = [tri_min, tri_max]
        _validate_tree_contract(info, tri_min, tri_max)
        manifest_entries.append(info)
        exported_paths.append(out_path)
        print(
            f"[R28-TREES] {filename:24s} tris={info['triangle_count']:4d} [{tri_min}..{tri_max}] "
            f"dims={info['dimensions_m']} bbox={info['bbox']} luma={info['color0_luma_range']} "
            f"mats={info['materials']} bytes={info['file_size_bytes']}"
        )

    manifest = {
        "schema_version": "r28_3d_trees_v1",
        "blender_version": ".".join(str(x) for x in bpy.app.version),
        "mesh_count": len(manifest_entries),
        "meshes": manifest_entries,
        "elapsed_sec": round(time.time() - t0, 2),
    }
    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
    print(f"[R28-TREES] Wrote manifest -> {MANIFEST_PATH} in {manifest['elapsed_sec']}s")

    if args.render_preview:
        _render_preview_sheet(exported_paths, args.render_preview)


if __name__ == "__main__":
    main()
