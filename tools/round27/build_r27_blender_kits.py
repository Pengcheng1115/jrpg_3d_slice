"""Build and export 16 sculpted Next-Gen HD-2D Blender 5.2.1 GLB kits for Round 27 Windbell Hamlet.

Run via Blender 5.2.1 LTS:
  E:\\Blender\\blender-5.2.1-windows-x64\\blender.exe --background --python tools/round27/build_r27_blender_kits.py

Outputs:
  godot_project/assets/round27_nextgen/meshes/*.glb (16 meshes, each < 2,600 tris)
  godot_project/assets/round27_nextgen/meshes/r27_mesh_manifest.json
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import sys
import time
from typing import Callable, Dict, Iterable, List, Optional, Sequence, Tuple

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "godot_project", "assets", "round27_nextgen", "meshes")
MANIFEST_PATH = os.path.join(OUT_DIR, "r27_mesh_manifest.json")

MAX_TRIANGLES_PER_MESH = 2600


# ---------------------------------------------------------------------------
# Coordinate, Color, and Deterministic Procedural Math Helpers
# ---------------------------------------------------------------------------
def clamp(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    if abs(edge1 - edge0) < 1e-6:
        return 1.0 if x >= edge1 else 0.0
    t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp3(a: Tuple[float, float, float], b: Tuple[float, float, float], t: float) -> Tuple[float, float, float]:
    return (lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t))


def srgb_to_linear_channel(c: float) -> float:
    c = clamp(c, 0.0, 1.0)
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear(hex_str: str) -> Tuple[float, float, float]:
    s = hex_str.lstrip("#")
    r = int(s[0:2], 16) / 255.0
    g = int(s[2:4], 16) / 255.0
    b = int(s[4:6], 16) / 255.0
    return (srgb_to_linear_channel(r), srgb_to_linear_channel(g), srgb_to_linear_channel(b))


def g2b(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot Y-up (X, Y, Z) to Blender Z-up (X, -Z, Y) so export_yup=True restores (gx, gy, gz)."""
    return Vector((gx, -gz, gy))


def b2g(bv: Vector) -> Tuple[float, float, float]:
    """Convert Blender Z-up vector back to Godot Y-up (X, Z, -Y)."""
    return (bv.x, bv.z, -bv.y)


def hash2(ix: int, iz: int, seed: int = 0) -> float:
    n = math.sin(ix * 127.1 + iz * 311.7 + seed * 74.7) * 43758.5453123
    return n - math.floor(n)


def value_noise2(x: float, z: float, seed: int = 0) -> float:
    ix = math.floor(x)
    iz = math.floor(z)
    fx = x - ix
    fz = z - iz
    ux = fx * fx * (3.0 - 2.0 * fx)
    uz = fz * fz * (3.0 - 2.0 * fz)
    a = hash2(ix, iz, seed)
    b = hash2(ix + 1, iz, seed)
    c = hash2(ix, iz + 1, seed)
    d = hash2(ix + 1, iz + 1, seed)
    return lerp(lerp(a, b, ux), lerp(c, d, ux), uz)


def fbm2(x: float, z: float, octaves: int = 4, seed: int = 0) -> float:
    val = 0.0
    amp = 0.5
    freq = 1.0
    norm = 0.0
    for i in range(octaves):
        val += amp * (value_noise2(x * freq, z * freq, seed + i * 19) * 2.0 - 1.0)
        norm += amp
        amp *= 0.5
        freq *= 2.07
    return val / max(1e-6, norm)


def ridged_fbm2(x: float, z: float, octaves: int = 4, seed: int = 0) -> float:
    val = 0.0
    amp = 0.55
    freq = 1.0
    norm = 0.0
    for i in range(octaves):
        n = 1.0 - abs(value_noise2(x * freq, z * freq, seed + i * 31) * 2.0 - 1.0)
        val += amp * (n * n)
        norm += amp
        amp *= 0.5
        freq *= 2.13
    return val / max(1e-6, norm)


def dist_point_segment_2d(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> float:
    dx = bx - ax
    dz = bz - az
    len2 = dx * dx + dz * dz
    if len2 < 1e-8:
        return math.hypot(px - ax, pz - az)
    t = clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0.0, 1.0)
    cx = ax + t * dx
    cz = az + t * dz
    return math.hypot(px - cx, pz - cz)


# ---------------------------------------------------------------------------
# Blender Scene & Material Setup
# ---------------------------------------------------------------------------
MATERIAL_SPECS: Dict[str, Dict[str, object]] = {
    "mat_cliff_rock": {
        "color": hex_to_linear("#D6C7B2"),
        "roughness": 0.90,
        "metallic": 0.0,
        "double_sided": False,
    },
    "mat_pine_bark": {
        "color": (1.0, 1.0, 1.0),
        "roughness": 0.92,
        "metallic": 0.0,
        "double_sided": False,
    },
    "mat_pine_foliage": {
        "color": (1.0, 1.0, 1.0),
        "roughness": 0.86,
        "metallic": 0.0,
        "double_sided": False,
    },
    "mat_oak_foliage": {
        "color": (1.0, 1.0, 1.0),
        "roughness": 0.84,
        "metallic": 0.0,
        "double_sided": False,
    },
    "mat_vine_leaf": {
        "color": (1.0, 1.0, 1.0),
        "roughness": 0.80,
        "metallic": 0.0,
        "double_sided": True,
    },
    "mat_waterfall": {
        "color": (1.0, 1.0, 1.0),
        "roughness": 0.20,
        "metallic": 0.0,
        "double_sided": True,
    },
    "mat_dormer_wall": {
        "color": (1.0, 1.0, 1.0),
        "roughness": 0.88,
        "metallic": 0.0,
        "double_sided": False,
    },
    "mat_dormer_roof": {
        "color": (1.0, 1.0, 1.0),
        "roughness": 0.82,
        "metallic": 0.0,
        "double_sided": False,
    },
    "mat_dormer_glass": {
        "color": (1.0, 1.0, 1.0),
        "roughness": 0.16,
        "metallic": 0.05,
        "emission": hex_to_linear("#FFBD59"),
        "emission_strength": 0.45,
        "double_sided": False,
    },
    "mat_turret_roof": {
        "color": (1.0, 1.0, 1.0),
        "roughness": 0.78,
        "metallic": 0.05,
        "double_sided": False,
    },
    "mat_turret_finial": {
        "color": hex_to_linear("#E2B659"),
        "roughness": 0.28,
        "metallic": 0.88,
        "double_sided": False,
    },
}


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def create_material(name: str) -> bpy.types.Material:
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    spec = MATERIAL_SPECS[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_backface_culling = not bool(spec.get("double_sided", False))
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"

    base_col = spec["color"]
    if base_col == (1.0, 1.0, 1.0):
        nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        mix.inputs[7].default_value = (base_col[0], base_col[1], base_col[2], 1.0)
        nt.links.new(vc.outputs["Color"], mix.inputs[6])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])

    bsdf.inputs["Roughness"].default_value = float(spec.get("roughness", 0.85))
    bsdf.inputs["Metallic"].default_value = float(spec.get("metallic", 0.0))
    if "emission" in spec:
        ec = spec["emission"]
        bsdf.inputs["Emission Color"].default_value = (ec[0], ec[1], ec[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = float(spec.get("emission_strength", 0.35))
    return mat


# ---------------------------------------------------------------------------
# BMesh Finalization: Outward Normals, Box/Preserved UVs, AO & Edge Splitting
# ---------------------------------------------------------------------------
def ensure_outward_normals(bm: bmesh.types.BMesh, is_closed: bool = True) -> None:
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.normal_update()
    if is_closed:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        # Verify positive signed volume
        vol = 0.0
        for f in bm.faces:
            if len(f.verts) < 3:
                continue
            v0 = f.verts[0].co
            for i in range(1, len(f.verts) - 1):
                v1 = f.verts[i].co
                v2 = f.verts[i + 1].co
                vol += v0.dot(v1.cross(v2))
        if vol < 0.0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
            bm.normal_update()


def assign_triplanar_uvs_if_missing(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    uv_scale: float = 0.25,
    preserve_faces: Optional[set] = None,
) -> None:
    for f in bm.faces:
        if preserve_faces is not None and f in preserve_faces:
            continue
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            gx, gy, gz = b2g(loop.vert.co)
            if az >= ax and az >= ay:
                # Top/bottom horizontal projection in Godot (Y normal = Blender Z normal)
                u, v = gx * uv_scale, gz * uv_scale
            elif ax >= ay:
                # Left/right wall
                u, v = gz * uv_scale, gy * uv_scale
            else:
                # Front/back wall
                u, v = gx * uv_scale, gy * uv_scale
            loop[uv_layer].uv = (u, 1.0 - v)


def compute_vertex_concavity(bm: bmesh.types.BMesh) -> Dict[bmesh.types.BMVert, float]:
    """Positive concavity -> vertex sits inside a crevice/valley; negative -> convex ridge."""
    bm.normal_update()
    concavity: Dict[bmesh.types.BMVert, float] = {}
    for v in bm.verts:
        if not v.link_edges:
            concavity[v] = 0.0
            continue
        avg_delta = Vector((0.0, 0.0, 0.0))
        avg_dist = 0.0
        cnt = 0
        for e in v.link_edges:
            other = e.other_vert(v)
            d = other.co - v.co
            dl = d.length
            if dl > 1e-5:
                avg_delta += d
                avg_dist += dl
                cnt += 1
        if cnt == 0 or avg_dist < 1e-5:
            concavity[v] = 0.0
            continue
        avg_delta /= cnt
        avg_dist /= cnt
        concavity[v] = clamp(avg_delta.dot(v.normal) / avg_dist, -1.0, 1.0)
    return concavity


def finalize_bmesh_to_object(
    bm: bmesh.types.BMesh,
    name: str,
    mat_names: Sequence[str],
    split_angle_deg: Optional[float] = 48.0,
    is_closed: bool = True,
    uv_scale: float = 0.25,
    preserve_uv_faces: Optional[set] = None,
) -> bpy.types.Object:
    ensure_outward_normals(bm, is_closed=is_closed)
    uv_layer = bm.loops.layers.uv.verify()
    assign_triplanar_uvs_if_missing(bm, uv_layer, uv_scale=uv_scale, preserve_faces=preserve_uv_faces)

    if split_angle_deg is not None:
        thresh = math.radians(split_angle_deg)
        sharp_edges = [
            e for e in bm.edges
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > thresh
        ]
        if sharp_edges:
            bmesh.ops.split_edges(bm, edges=sharp_edges)

    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.normal_update()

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

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# Shared Closed Primitive Helpers (in Godot Coordinates)
# ---------------------------------------------------------------------------
def add_godot_box(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    center: Tuple[float, float, float],
    size: Tuple[float, float, float],
    color_rgb: Tuple[float, float, float],
    mat_idx: int = 0,
    rot_godot_deg: Tuple[float, float, float] = (0.0, 0.0, 0.0),
    top_bright: float = 1.0,
    bot_dark: float = 0.85,
) -> List[bmesh.types.BMFace]:
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    rot_m = Euler((
        math.radians(rot_godot_deg[0]),
        math.radians(rot_godot_deg[1]),
        math.radians(rot_godot_deg[2]),
    ), "YXZ").to_matrix()
    for v in verts:
        local = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        world_g = rot_m @ local + Vector(center)
        v.co = g2b(world_g.x, world_g.y, world_g.z)
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
        for l in f.loops:
            gy = l.vert.co.z
            t = clamp((gy - (center[1] - 0.5 * size[1])) / max(1e-4, size[1]), 0.0, 1.0)
            shade = lerp(bot_dark, top_bright, t)
            l[col_layer] = (
                clamp(color_rgb[0] * shade, 0.0, 1.0),
                clamp(color_rgb[1] * shade, 0.0, 1.0),
                clamp(color_rgb[2] * shade, 0.0, 1.0),
                1.0,
            )
    return faces


def add_godot_loft_tube(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    rings: Sequence[Tuple[Vector, float, Tuple[float, float, float]]],
    sides: int,
    mat_idx: int,
    cap_start: bool = True,
    cap_end: bool = True,
    fluting_amp: float = 0.0,
    seed: int = 1,
) -> List[bmesh.types.BMFace]:
    """Loft a closed organic tube along Godot-space stations: (center_g, radius, color_rgb)."""
    n_rings = len(rings)
    ring_verts: List[List[bmesh.types.BMVert]] = []
    ring_cols: List[Tuple[float, float, float]] = []

    prev_tan = Vector((0.0, 1.0, 0.0))
    for i, (center, rad, col) in enumerate(rings):
        if i == 0:
            tan = (rings[1][0] - center).normalized() if n_rings > 1 else Vector((0.0, 1.0, 0.0))
        elif i == n_rings - 1:
            tan = (center - rings[i - 1][0]).normalized()
        else:
            tan = (rings[i + 1][0] - rings[i - 1][0]).normalized()
        if tan.length < 1e-5:
            tan = prev_tan
        prev_tan = tan

        ref = Vector((0.0, 0.0, 1.0)) if abs(tan.z) < 0.85 else Vector((1.0, 0.0, 0.0))
        u_ax = tan.cross(ref).normalized()
        v_ax = tan.cross(u_ax).normalized()

        row: List[bmesh.types.BMVert] = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides + i * 0.14
            flute = 1.0 + fluting_amp * math.cos(ang * 3.0 + seed * 1.7 + i * 0.4)
            r = rad * flute
            p_g = center + u_ax * (r * math.cos(ang)) + v_ax * (r * math.sin(ang))
            row.append(bm.verts.new(g2b(p_g.x, p_g.y, p_g.z)))
        ring_verts.append(row)
        ring_cols.append(col)

    faces: List[bmesh.types.BMFace] = []
    for i in range(n_rings - 1):
        r0 = ring_verts[i]
        r1 = ring_verts[i + 1]
        c0 = ring_cols[i]
        c1 = ring_cols[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx
            cols = [c0, c0, c1, c1]
            for l, c in zip(f.loops, cols):
                l[col_layer] = (c[0], c[1], c[2], 1.0)
            faces.append(f)

    if cap_start:
        f_bot = bm.faces.new(tuple(reversed(ring_verts[0])))
        f_bot.material_index = mat_idx
        c0 = ring_cols[0]
        for l in f_bot.loops:
            l[col_layer] = (c0[0], c0[1], c0[2], 1.0)
        faces.append(f_bot)

    if cap_end:
        f_top = bm.faces.new(tuple(ring_verts[-1]))
        f_top.material_index = mat_idx
        c1 = ring_cols[-1]
        for l in f_top.loops:
            l[col_layer] = (c1[0], c1[1], c1[2], 1.0)
        faces.append(f_top)

    return faces


# ---------------------------------------------------------------------------
# 1. Sedimentary Stratified Cliff Modules (3 variants)
# ---------------------------------------------------------------------------
def build_cliff_strata(variant: str) -> bpy.types.Object:
    """Y in [0, 12], X in [-10, +10], Z in [-3, +3]. Flat-ish back Z=-3, sculpted rock +Z."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    nx = 25
    # 20 vertical rings forming irregular natural geological sedimentary rock steps & blocks
    y_rings_base = [
        0.00, 0.70, 1.55, 2.35, 3.05,
        3.55, 4.35, 5.20, 6.00, 6.65,
        7.15, 7.95, 8.80, 9.55, 10.15,
        10.75, 11.28, 11.68, 11.90, 12.00,
    ]
    step_undercuts = {4, 9, 14}
    step_shelves = {5, 10, 15, 17}
    ny = len(y_rings_base)
    seed_map = {"a": 11, "b": 37, "c": 73}
    seed = seed_map[variant]

    front_verts: List[List[bmesh.types.BMVert]] = []
    ring_role_ao: Dict[bmesh.types.BMVert, float] = {}

    for j, y_base in enumerate(y_rings_base):
        row: List[bmesh.types.BMVert] = []
        for i in range(nx):
            u = i / (nx - 1)
            x = lerp(-10.0, 10.0, u)

            # Natural bedding dip & vertical block fault offsets across X
            if variant == "a":
                dip = 0.42 * math.sin(u * math.pi * 1.15) + (0.35 if x > 1.5 else -0.15)
            elif variant == "b":
                dip = -0.38 * math.cos(u * math.pi * 1.35) - (0.30 if abs(x) < 3.0 else 0.0)
            else:
                dip = 0.65 * (0.5 - u) + 0.25 * math.sin(u * math.pi * 2.0)

            if j == 0:
                y = 0.0
            elif j == ny - 1:
                y = 12.0
            else:
                y = clamp(y_base + dip + 0.28 * fbm2(x * 0.20, y_base * 0.24, 2, seed), 0.18, 11.86)

            # Bold stepped sedimentary massifs & vertical fissure gullies
            if variant == "a":
                buttress = (
                    2.05 * math.exp(-((x + 0.8) / 3.6) ** 2)
                    + 1.35 * math.exp(-((x + 7.0) / 2.6) ** 2)
                    + 1.45 * math.exp(-((x - 6.6) / 2.8) ** 2)
                )
                gully = -1.10 * math.exp(-((x - 3.3 - 0.14 * y) / 1.7) ** 2)
            elif variant == "b":
                buttress = (
                    2.10 * math.exp(-((x + 5.6) / 3.0) ** 2)
                    + 2.00 * math.exp(-((x - 5.4) / 3.1) ** 2)
                )
                gully = -1.45 * math.exp(-(x / 2.5) ** 2)
            else:
                buttress = (
                    2.15 * math.exp(-((x + 5.0) / 4.2) ** 2)
                    + 1.50 * math.exp(-((x - 3.2 - 0.15 * (12.0 - y)) / 3.1) ** 2)
                )
                gully = -0.95 * math.exp(-((x - 7.8) / 2.5) ** 2)

            # Natural uneven stepped rock blocks (big height-based strata blocks rather than thin horizontal lines)
            strata_step_val = (
                0.36 * (1.0 - smoothstep(0.0, 3.6, y))
                + 0.30 * smoothstep(3.4, 4.1, y) * (1.0 - smoothstep(5.8, 6.8, y))
                + 0.34 * smoothstep(6.6, 7.3, y) * (1.0 - smoothstep(9.2, 10.2, y))
                + 0.38 * smoothstep(9.8, 10.8, y)
            )
            shelf_breakup = 0.22 + 0.78 * smoothstep(0.22, 0.72, value_noise2(x * 0.22, y * 0.18, seed + 23))
            strata_off = strata_step_val * shelf_breakup
            role_ao = 0.94
            if j in step_undercuts:
                strata_off -= 0.28 * shelf_breakup
                role_ao = lerp(0.90, 0.74, shelf_breakup)
            elif j in step_shelves:
                strata_off += 0.32 * shelf_breakup
                role_ao = 1.00

            # Angular chiseled rock crags & vertical stone column fractures
            crag = 0.95 * (ridged_fbm2(x * 0.22, y * 0.24, 3, seed + 17) - 0.38)
            crag += 0.42 * fbm2(x * 0.48, y * 0.10, 2, seed + 41)
            end_taper = smoothstep(0.0, 0.14, u) * smoothstep(1.0, 0.86, u)
            top_taper = 1.0 - 0.40 * smoothstep(11.3, 12.0, y)
            base_skirt = 0.42 * (1.0 - smoothstep(0.0, 2.0, y))

            z_raw = 0.62 + (0.50 + buttress + gully + crag) * (0.42 + 0.58 * end_taper) * top_taper + strata_off + base_skirt
            z = clamp(z_raw, 0.05, 2.98)

            v = bm.verts.new(g2b(x, y, z))
            row.append(v)
            ring_role_ao[v] = role_ao
        front_verts.append(row)

    # Back grid corners & perimeter loop at Z = -3.0
    back_verts: List[List[bmesh.types.BMVert]] = []
    for j in range(ny):
        row_b: List[bmesh.types.BMVert] = []
        for i in range(nx):
            # Only create perimeter vertices on back face + 1 interior center grid column to stay super low poly
            if j == 0 or j == ny - 1 or i == 0 or i == nx - 1:
                fg = b2g(front_verts[j][i].co)
                vb = bm.verts.new(g2b(fg[0], fg[1], -3.0))
                row_b.append(vb)
                ring_role_ao[vb] = 0.62
            else:
                row_b.append(None)  # type: ignore[arg-type]
        back_verts.append(row_b)

    # Front rock faces
    for j in range(ny - 1):
        for i in range(nx - 1):
            f = bm.faces.new((
                front_verts[j][i],
                front_verts[j][i + 1],
                front_verts[j + 1][i + 1],
                front_verts[j + 1][i],
            ))
            f.material_index = 0

    # Left & Right side walls (closing X=-10 and X=+10 to Z=-3)
    for j in range(ny - 1):
        # Left (i=0)
        bm.faces.new((back_verts[j][0], front_verts[j][0], front_verts[j + 1][0], back_verts[j + 1][0])).material_index = 0
        # Right (i=nx-1)
        bm.faces.new((front_verts[j][nx - 1], back_verts[j][nx - 1], back_verts[j + 1][nx - 1], front_verts[j + 1][nx - 1])).material_index = 0

    # Top (j=ny-1) & Bottom (j=0) caps
    for i in range(nx - 1):
        bm.faces.new((front_verts[ny - 1][i], front_verts[ny - 1][i + 1], back_verts[ny - 1][i + 1], back_verts[ny - 1][i])).material_index = 0
        bm.faces.new((back_verts[0][i], back_verts[0][i + 1], front_verts[0][i + 1], front_verts[0][i])).material_index = 0

    # Back face fan around central vertex (0, 6.0, -3.0) so back stays clean & low-poly
    v_back_center = bm.verts.new(g2b(0.0, 6.0, -3.0))
    ring_role_ao[v_back_center] = 0.60
    back_ring: List[bmesh.types.BMVert] = []
    for i in range(nx - 1):
        back_ring.append(back_verts[0][i])
    for j in range(ny - 1):
        back_ring.append(back_verts[j][nx - 1])
    for i in range(nx - 1, 0, -1):
        back_ring.append(back_verts[ny - 1][i])
    for j in range(ny - 1, 0, -1):
        back_ring.append(back_verts[j][0])

    for k in range(len(back_ring)):
        va = back_ring[k]
        vb = back_ring[(k + 1) % len(back_ring)]
        f = bm.faces.new((v_back_center, vb, va))
        f.material_index = 0

    ensure_outward_normals(bm, is_closed=True)
    concavity = compute_vertex_concavity(bm)

    # Bake organic vertex-color AO in COLOR_0: crevices ~0.52, base ~0.60, sunlit shelves 1.0
    for f in bm.faces:
        fn = b2g(f.normal)
        for loop in f.loops:
            v = loop.vert
            gx, gy, gz = b2g(v.co)
            base_ao = lerp(0.60, 0.96, smoothstep(0.0, 2.4, gy))
            role_ao = ring_role_ao.get(v, 0.90)
            conc = concavity.get(v, 0.0)
            crevice_mul = lerp(1.06, 0.68, clamp((conc + 0.10) * 1.15, 0.0, 1.0))
            shelf_boost = 0.12 * clamp(fn[1], 0.0, 1.0)
            ao = clamp(base_ao * role_ao * crevice_mul + shelf_boost, 0.52, 1.0)
            if gz < -2.5:
                ao = clamp(ao * 0.85, 0.52, 0.78)
            loop[col_layer] = (ao, ao, ao, 1.0)

    return finalize_bmesh_to_object(
        bm,
        f"cliff_strata_{variant}",
        ["mat_cliff_rock"],
        split_angle_deg=28.0,
        is_closed=True,
        uv_scale=0.18,
    )


# ---------------------------------------------------------------------------
# 2. Craggy Tapered Alpine Mountain Peaks & Ridges (3 variants)
# ---------------------------------------------------------------------------
def _mountain_height(variant: str, x: float, z: float) -> float:
    # Normalized elliptical radius with rugged spur modulation so bases never look like round tents
    rx = x / 30.0
    rz = z / 22.5
    r = math.hypot(rx, rz)
    if r >= 1.0:
        return 0.0
    ang = math.atan2(rz, rx)
    spur_mod = 0.08 * math.sin(ang * 5.0 + 1.1) + 0.05 * math.cos(ang * 7.0 - 0.6)
    r_eff = clamp(r - spur_mod * smoothstep(0.20, 0.85, r), 0.0, 1.0)
    skirt = smoothstep(1.0, 0.18, r_eff)
    if skirt <= 1e-4:
        return 0.0

    # Broad terraced rock shelves & eroded glacial valley gullies shared across all peaks
    gully_noise = ridged_fbm2(x * 0.11 + 1.3, z * 0.12 - 0.7, 3, 401)
    rock_detail = fbm2(x * 0.16, z * 0.17, 3, 419)

    if variant == "peak_a":
        # Asymmetric twin-crest massif with broad terraced center shoulder & deep front cirque valley
        d_w = dist_point_segment_2d(x, z, -24.0, 4.0, -11.5, -5.0) / 11.5
        d_c = dist_point_segment_2d(x, z, -11.5, -5.0, 4.0, -1.5) / 12.0
        d_e = dist_point_segment_2d(x, z, 4.0, -1.5, 16.5, 4.5) / 11.0
        d_spur_sw = dist_point_segment_2d(x, z, -14.0, 2.0, -24.0, 13.0) / 8.5
        d_spur_ne = dist_point_segment_2d(x, z, 11.0, -2.0, 23.0, -12.0) / 8.5

        crest_w = 43.0 * max(0.0, 1.0 - math.hypot((x + 12.0) / 16.0, (z + 5.0) / 14.0) * 0.72) ** 1.10
        crest_e = 36.5 * max(0.0, 1.0 - math.hypot((x - 14.5) / 15.5, (z - 4.0) / 13.5) * 0.74) ** 1.12
        shoulder_mid = 30.0 * math.exp(-d_c * d_c * 0.95)
        ridge_w = 27.0 * math.exp(-d_w * d_w * 0.90)
        ridge_e = 26.0 * math.exp(-d_e * d_e * 0.95)
        spurs = max(21.0 * math.exp(-d_spur_sw * d_spur_sw), 22.0 * math.exp(-d_spur_ne * d_spur_ne))

        # Deep eroded front cirque carve so front slope isn't a smooth pyramid wall
        cirque = -10.5 * math.exp(-(((x - 1.5) / 8.5) ** 2 + ((z - 10.5) / 7.5) ** 2))
        base_h = max(crest_w, crest_e, shoulder_mid, ridge_w, ridge_e, spurs) + cirque
        crag = 9.5 * ridged_fbm2(x * 0.085, z * 0.095, 4, 101) - 4.8 * abs(rock_detail)
        h = max(0.0, base_h + crag * smoothstep(2.0, 20.0, base_h))
    elif variant == "peak_b":
        # Sweeping asymmetric escarpment rising across stepped western plateau shoulders to craggy East summit
        d_spine = min(
            dist_point_segment_2d(x, z, -26.0, 6.0, -11.0, 1.5),
            dist_point_segment_2d(x, z, -11.0, 1.5, 9.5, -4.5),
            dist_point_segment_2d(x, z, 9.5, -4.5, 24.5, 4.0),
        ) / 12.5
        plateau_w = 26.5 * max(0.0, 1.0 - math.hypot((x + 15.5) / 15.0, (z - 2.0) / 14.0) * 0.72) ** 0.95
        terrace_c = 33.0 * max(0.0, 1.0 - math.hypot((x + 2.5) / 14.5, (z + 1.0) / 13.0) * 0.75) ** 1.05
        summit_e = 44.0 * max(0.0, 1.0 - math.hypot((x - 10.5) / 15.5, (z + 4.0) / 13.5) * 0.74) ** 1.12
        shoulder_se = 27.5 * max(0.0, 1.0 - math.hypot((x - 21.0) / 11.5, (z - 6.0) / 11.5) * 0.78) ** 1.05
        gully_cut = -8.5 * math.exp(-(((x + 4.0) / 6.5) ** 2 + ((z - 9.0) / 7.5) ** 2))
        base_h = max(plateau_w, terrace_c, summit_e, shoulder_se, 28.0 * math.exp(-d_spine * d_spine * 0.90)) + gully_cut
        crag = 9.0 * ridged_fbm2(x * 0.08 + 1.7, z * 0.09, 4, 207) - 4.2 * abs(rock_detail)
        h = max(0.0, base_h + crag * smoothstep(2.0, 19.0, base_h))
    else:
        # ridge_c: Broad 4-peak serrated alpine range wall spanning full width with high saddles & spurs
        d_wall = min(
            dist_point_segment_2d(x, z, -27.5, 3.0, -19.0, -2.5),
            dist_point_segment_2d(x, z, -19.0, -2.5, -4.5, 0.5),
            dist_point_segment_2d(x, z, -4.5, 0.5, 9.5, -2.0),
            dist_point_segment_2d(x, z, 9.5, -2.0, 23.0, 3.5),
        ) / 13.0
        p1 = 34.0 * max(0.0, 1.0 - math.hypot((x + 20.0) / 12.5, (z + 2.0) / 13.0) * 0.75) ** 1.08
        p2 = 41.5 * max(0.0, 1.0 - math.hypot((x + 5.5) / 13.5, (z - 0.5) / 13.5) * 0.74) ** 1.10
        p3 = 44.0 * max(0.0, 1.0 - math.hypot((x - 9.5) / 13.5, (z + 2.0) / 13.5) * 0.74) ** 1.10
        p4 = 32.0 * max(0.0, 1.0 - math.hypot((x - 21.5) / 12.0, (z - 3.0) / 12.5) * 0.78) ** 1.08
        spur_f1 = 23.0 * math.exp(-dist_point_segment_2d(x, z, -6.0, 0.5, -10.5, 15.0) ** 2 / 48.0)
        spur_f2 = 22.0 * math.exp(-dist_point_segment_2d(x, z, 9.5, -2.0, 14.0, 14.0) ** 2 / 48.0)
        base_h = max(p1, p2, p3, p4, spur_f1, spur_f2, 29.0 * math.exp(-d_wall * d_wall * 0.92))
        crag = 9.0 * ridged_fbm2(x * 0.09, z * 0.10, 4, 319) - 4.4 * abs(rock_detail)
        h = max(0.0, base_h + crag * smoothstep(2.0, 19.0, base_h))

    # Add geological terraced rock benches & eroded couloir notches
    strata_terrace = 1.65 * math.sin(h * 0.38 + rock_detail * 2.2) * smoothstep(4.0, 16.0, h)
    couloir = -2.4 * (1.0 - gully_noise) * smoothstep(6.0, 26.0, h)
    return max(0.0, (h + strata_terrace + couloir) * skirt)


def _disk_grid_xz(u: float, v: float, half_x: float, half_z: float) -> Tuple[float, float]:
    """Smoothly map square grid [-1, 1]^2 onto an elliptical disk so perimeter is the exact base toe."""
    sx = u * math.sqrt(max(0.0, 1.0 - 0.5 * v * v))
    sz = v * math.sqrt(max(0.0, 1.0 - 0.5 * u * u))
    return sx * half_x, sz * half_z


def build_mountain_peak(variant: str) -> bpy.types.Object:
    """Y_base = 0, ~60m W x 45m H x 45m D, broad asymmetric multi-crested craggy alpine massifs."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    nx, nz = 36, 27
    coords = [[(0.0, 0.0)] * nx for _ in range(nz)]
    heights = [[0.0] * nx for _ in range(nz)]
    max_h = 1e-4
    for j in range(nz):
        v_sq = lerp(-1.0, 1.0, j / (nz - 1))
        for i in range(nx):
            u_sq = lerp(-1.0, 1.0, i / (nx - 1))
            x, z = _disk_grid_xz(u_sq, v_sq, 30.0, 22.5)
            coords[j][i] = (x, z)
            if i == 0 or i == nx - 1 or j == 0 or j == nz - 1:
                h = 0.0
            else:
                h = _mountain_height(variant, x, z)
            heights[j][i] = h
            if h > max_h:
                max_h = h

    scale_h = 45.0 / max_h
    grid_v: List[List[bmesh.types.BMVert]] = []
    for j in range(nz):
        row: List[bmesh.types.BMVert] = []
        for i in range(nx):
            x, z = coords[j][i]
            y = heights[j][i] * scale_h
            row.append(bm.verts.new(g2b(x, y, z)))
        grid_v.append(row)

    for j in range(nz - 1):
        for i in range(nx - 1):
            f = bm.faces.new((grid_v[j][i], grid_v[j + 1][i], grid_v[j + 1][i + 1], grid_v[j][i + 1]))
            f.material_index = 0

    # Watertight bottom cap anchored at Y=0
    v_bot = bm.verts.new(g2b(0.0, 0.0, 0.0))
    perim: List[bmesh.types.BMVert] = []
    for i in range(nx - 1):
        perim.append(grid_v[0][i])
    for j in range(nz - 1):
        perim.append(grid_v[j][nx - 1])
    for i in range(nx - 1, 0, -1):
        perim.append(grid_v[nz - 1][i])
    for j in range(nz - 1, 0, -1):
        perim.append(grid_v[j][0])
    for k in range(len(perim)):
        va = perim[k]
        vb = perim[(k + 1) % len(perim)]
        bm.faces.new((v_bot, va, vb)).material_index = 0

    ensure_outward_normals(bm, is_closed=True)
    concavity = compute_vertex_concavity(bm)

    # Bake vertex-color AO: dark valleys 0.48, mid-slopes 0.78, sunlit ridges 1.0
    for f in bm.faces:
        fn = b2g(f.normal)
        for loop in f.loops:
            v = loop.vert
            _, gy, _ = b2g(v.co)
            h_frac = clamp(gy / 45.0, 0.0, 1.0)
            conc = concavity.get(v, 0.0)
            valley_factor = clamp((conc + 0.08) * 1.4, 0.0, 1.0)
            ridge_boost = clamp((-conc) * 0.85, 0.0, 0.25)
            slope_ao = lerp(0.56, 0.92, math.sqrt(h_frac))
            ao = slope_ao * lerp(1.0, 0.72, valley_factor) + ridge_boost + 0.06 * clamp(fn[1], 0.0, 1.0)
            if gy < 0.15:
                ao = 0.48
            ao = clamp(ao, 0.48, 1.0)
            loop[col_layer] = (ao, ao, ao, 1.0)

    return finalize_bmesh_to_object(
        bm,
        f"mountain_{variant}",
        ["mat_cliff_rock"],
        split_angle_deg=18.0,
        is_closed=True,
        uv_scale=0.06,
    )


# ---------------------------------------------------------------------------
# 3. Rolling Terraced Wheat Hillside & Mossy Canyon Boulders (3 meshes)
# ---------------------------------------------------------------------------
def build_wheat_hill_slope() -> bpy.types.Object:
    """36m W x 14m H x 24m D, Y_base = 0, 3 organic curved agricultural steps."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    nx, nz = 29, 21
    coords = [[(0.0, 0.0)] * nx for _ in range(nz)]
    heights = [[0.0] * nx for _ in range(nz)]
    step_ao_map = [[0.85] * nx for _ in range(nz)]
    max_h = 1e-4

    for j in range(nz):
        v_sq = lerp(-1.0, 1.0, j / (nz - 1))
        for i in range(nx):
            u_sq = lerp(-1.0, 1.0, i / (nx - 1))
            x, z = _disk_grid_xz(u_sq, v_sq, 18.0, 12.0)
            coords[j][i] = (x, z)
            if i == 0 or i == nx - 1 or j == 0 or j == nz - 1:
                heights[j][i] = 0.0
                step_ao_map[j][i] = 0.62
                continue

            # Rise asymmetrically from +Z front toward -Z rolling ridge, curving smoothly to oval toe
            r_ell = math.hypot(x / 18.0, z / 12.0)
            toe_skirt = max(0.0, 1.0 - r_ell * r_ell) ** 0.80 * smoothstep(1.0, 0.62, r_ell)
            front_prog = clamp((11.5 - z) / 18.0, 0.0, 1.0)
            asym_slope = lerp(1.12, 0.78, smoothstep(-15.0, 15.0, x))

            # Strong meandering organic curved agricultural contour across X
            contour = front_prog + 0.13 * math.sin(x * 0.20 + 0.5) + 0.07 * math.cos(x * 0.09 - 0.3)
            contour = clamp(contour, 0.0, 1.12)

            # 3 organic curved agricultural steps + gentle rolling hilltop
            s1 = smoothstep(0.14, 0.27, contour)
            s2 = smoothstep(0.42, 0.55, contour)
            s3 = smoothstep(0.70, 0.83, contour)
            terraced = 0.25 * s1 + 0.27 * s2 + 0.27 * s3 + 0.21 * contour
            micro = 0.42 * fbm2(x * 0.15, z * 0.15, 3, 41)
            h = max(0.0, (terraced * 13.5 * asym_slope + micro + 1.2) * toe_skirt)

            riser_near = (
                math.exp(-((contour - 0.15) / 0.05) ** 2)
                + math.exp(-((contour - 0.43) / 0.05) ** 2)
                + math.exp(-((contour - 0.71) / 0.05) ** 2)
            )
            step_ao_map[j][i] = clamp(0.96 - 0.26 * riser_near - 0.20 * (1.0 - smoothstep(0.0, 1.5, h)), 0.62, 1.0)
            heights[j][i] = h
            if h > max_h:
                max_h = h

    scale_h = 14.0 / max_h
    grid_v: List[List[bmesh.types.BMVert]] = []
    for j in range(nz):
        row: List[bmesh.types.BMVert] = []
        for i in range(nx):
            x, z = coords[j][i]
            row.append(bm.verts.new(g2b(x, heights[j][i] * scale_h, z)))
        grid_v.append(row)

    for j in range(nz - 1):
        for i in range(nx - 1):
            bm.faces.new((grid_v[j][i], grid_v[j + 1][i], grid_v[j + 1][i + 1], grid_v[j][i + 1])).material_index = 0

    v_bot = bm.verts.new(g2b(0.0, 0.0, 0.0))
    perim: List[bmesh.types.BMVert] = []
    for i in range(nx - 1):
        perim.append(grid_v[0][i])
    for j in range(nz - 1):
        perim.append(grid_v[j][nx - 1])
    for i in range(nx - 1, 0, -1):
        perim.append(grid_v[nz - 1][i])
    for j in range(nz - 1, 0, -1):
        perim.append(grid_v[j][0])
    for k in range(len(perim)):
        bm.faces.new((v_bot, perim[k], perim[(k + 1) % len(perim)])).material_index = 0

    ensure_outward_normals(bm, is_closed=True)
    # Build lookup from vertex to grid AO
    vert_ao: Dict[bmesh.types.BMVert, float] = {v_bot: 0.62}
    for j in range(nz):
        for i in range(nx):
            vert_ao[grid_v[j][i]] = step_ao_map[j][i]

    for f in bm.faces:
        fn = b2g(f.normal)
        for loop in f.loops:
            ao = clamp(vert_ao.get(loop.vert, 0.85) + 0.06 * clamp(fn[1], 0.0, 1.0), 0.60, 1.0)
            loop[col_layer] = (ao, ao, ao, 1.0)

    return finalize_bmesh_to_object(
        bm,
        "wheat_hill_slope",
        ["mat_cliff_rock"],
        split_angle_deg=58.0,
        is_closed=True,
        uv_scale=0.10,
    )


def build_river_boulder(variant: str) -> bpy.types.Object:
    """Sculpted angular mossy riverbed & plunge-pool boulders (~3.5m & ~5.0m diameter, Y_base = 0)."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    ret = bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    verts = ret["verts"]

    if variant == "a":
        rx, ry, rz = 1.75, 1.25, 1.62
        seed = 51
        cleaves = [
            (Vector((0.68, 0.55, 0.48)).normalized(), 0.72),
            (Vector((-0.72, 0.48, 0.50)).normalized(), 0.74),
            (Vector((0.10, 0.78, -0.62)).normalized(), 0.76),
            (Vector((-0.25, 0.86, 0.44)).normalized(), 0.82),
            (Vector((0.88, -0.25, -0.40)).normalized(), 0.78),
        ]
    else:
        rx, ry, rz = 2.50, 1.75, 2.25
        seed = 89
        cleaves = [
            (Vector((0.62, 0.62, 0.48)).normalized(), 0.74),
            (Vector((-0.75, 0.40, 0.52)).normalized(), 0.72),
            (Vector((0.15, 0.82, -0.55)).normalized(), 0.70),
            (Vector((-0.45, 0.72, -0.52)).normalized(), 0.76),
            (Vector((0.85, 0.10, -0.52)).normalized(), 0.80),
            (Vector((-0.20, 0.35, 0.91)).normalized(), 0.78),
        ]

    for v in verts:
        # Work in Godot space first
        p = Vector((v.co.x, v.co.z, -v.co.y))
        if variant == "b":
            # Secondary stepped rock shoulder on -X/+Z
            shoulder = 0.28 * math.exp(-((p.x + 0.55) ** 2 + (p.z - 0.35) ** 2) * 1.8)
            p *= 1.0 + shoulder

        # Planar chiseled rock cleaves (crisp angular canyon facets)
        for cn, cd in cleaves:
            proj = p.dot(cn)
            if proj > cd:
                p -= cn * ((proj - cd) * 0.88)

        # Subtle crag noise
        n_disp = 0.17 * fbm2(p.x * 2.4 + p.y * 1.3, p.z * 2.4 - p.y * 1.1, 3, seed)
        p *= 1.0 + n_disp

        # Scale to exact target diameter and ground cleanly on Y=0
        gx = p.x * rx
        gy = p.y * ry + ry * 0.68
        gz = p.z * rz
        if gy < 0.0:
            gy = 0.0
        # Slight flared riverbed contact skirt near bottom
        if gy < 0.25 * ry:
            skirt_widen = 1.0 + 0.12 * (1.0 - gy / (0.25 * ry))
            gx *= skirt_widen
            gz *= skirt_widen
        v.co = g2b(gx, gy, gz)

    ensure_outward_normals(bm, is_closed=True)
    concavity = compute_vertex_concavity(bm)

    # Shift exact min Y to 0.0
    min_y = min(b2g(v.co)[1] for v in bm.verts)
    for v in bm.verts:
        v.co.z -= min_y

    for f in bm.faces:
        fn = b2g(f.normal)
        for loop in f.loops:
            v = loop.vert
            _, gy, _ = b2g(v.co)
            wet = smoothstep(0.0, 0.85, gy)
            conc = concavity.get(v, 0.0)
            crevice = lerp(1.04, 0.74, clamp((conc + 0.12) * 1.2, 0.0, 1.0))
            ao = clamp(lerp(0.45, 0.94, wet) * crevice + 0.08 * clamp(fn[1], 0.0, 1.0), 0.45, 1.0)
            loop[col_layer] = (ao, ao, ao, 1.0)

    return finalize_bmesh_to_object(
        bm,
        f"river_boulder_{variant}",
        ["mat_cliff_rock"],
        split_angle_deg=20.0,
        is_closed=True,
        uv_scale=0.35,
    )


# ---------------------------------------------------------------------------
# 4. European Alpine Conifer Pines, Sculpted Oak & Draped Cliff Vines (4 meshes)
# ---------------------------------------------------------------------------
def _add_pine_bough_frond(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    origin_g: Vector,
    yaw_rad: float,
    length: float,
    width: float,
    thickness: float,
    droop_rad: float,
    col_under: Tuple[float, float, float],
    col_mid: Tuple[float, float, float],
    col_tip: Tuple[float, float, float],
    mat_idx: int,
    seed: int,
) -> None:
    """Create one sculpted 3D drooping evergreen bough frond with notched side wings & V-ridge."""
    # Local frond space: +Z = outward along branch, +Y = up, +X = across width
    w_mid = width * 0.52
    w_tip = width * 0.22
    sag = -length * math.sin(droop_rad)
    # 10 vertices forming a closed sculpted chiseled diamond-notched bough cluster
    local_pts = [
        (0.0, thickness * 0.45, 0.0),                         # 0: inner top root
        (0.0, -thickness * 0.55, 0.0),                        # 1: inner bottom root
        (-w_mid, thickness * 0.05, length * 0.36),            # 2: left shoulder
        (0.0, thickness * 0.55, length * 0.42),               # 3: mid top ridge
        (0.0, -thickness * 0.40, length * 0.42),              # 4: mid under keel
        (+w_mid, thickness * 0.05, length * 0.36),            # 5: right shoulder
        (-w_tip, sag * 0.45 + thickness * 0.02, length * 0.74),  # 6: left outer wing
        (0.0, sag * 0.55 + thickness * 0.32, length * 0.72),     # 7: outer top ridge
        (+w_tip, sag * 0.45 + thickness * 0.02, length * 0.74),  # 8: right outer wing
        (0.0, sag - thickness * 0.08, length),                # 9: drooping tip
    ]
    local_cols = [
        col_mid, col_under, col_mid, col_tip, col_under,
        col_mid, col_tip, col_tip, col_tip, col_tip,
    ]

    rot_y = Matrix.Rotation(yaw_rad, 3, "Y")
    jitter_z = 0.05 * (hash2(seed, int(length * 10), 17) - 0.5)
    bverts: List[bmesh.types.BMVert] = []
    for px, py, pz in local_pts:
        lp = Vector((px, py + pz * jitter_z, pz))
        wp = rot_y @ lp + origin_g
        bverts.append(bm.verts.new(g2b(wp.x, wp.y, wp.z)))

    tris = [
        # Top sunlit faces
        (0, 2, 3), (0, 3, 5),
        (3, 2, 6), (3, 6, 7),
        (3, 7, 8), (3, 8, 5),
        (7, 6, 9), (7, 9, 8),
        # Under-bough shaded faces
        (1, 4, 2), (1, 5, 4),
        (4, 6, 2), (4, 9, 6),
        (4, 8, 5), (4, 9, 8),
    ]
    for a, b, c in tris:
        f = bm.faces.new((bverts[a], bverts[b], bverts[c]))
        f.material_index = mat_idx
        for l, idx in zip(f.loops, (a, b, c)):
            # Darken under-bough faces explicitly
            is_under = (a in (1, 4) or b in (1, 4) or c in (1, 4))
            cc = col_under if is_under else local_cols[idx]
            l[col_layer] = (cc[0], cc[1], cc[2], 1.0)


def _add_alpine_pine(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    base_pos: Vector,
    height: float,
    max_radius: float,
    num_whorls: int,
    seed: int,
    lean_xz: Tuple[float, float] = (0.0, 0.0),
) -> None:
    col_bark_dark = tuple(c * 0.52 for c in hex_to_linear("#4B3526"))
    col_bark_mid = hex_to_linear("#5B402D")
    col_under = hex_to_linear("#203E2E")
    col_mid = hex_to_linear("#2F5C3B")
    col_tip = hex_to_linear("#4D7D44")

    # 1. Tapered bark trunk with flared roots (mat_idx = 0)
    trunk_h = height * 0.88
    rings = []
    for k in range(6):
        t = k / 5.0
        y = t * trunk_h
        r = max_radius * (0.17 * (1.0 - t) ** 1.15 + 0.025)
        if k == 0:
            r *= 1.45
        cx = base_pos.x + lean_xz[0] * (t * t)
        cz = base_pos.z + lean_xz[1] * (t * t)
        col = lerp3(col_bark_dark, col_bark_mid, smoothstep(0.1, 0.85, t))
        rings.append((Vector((cx, base_pos.y + y, cz)), r, col))
    add_godot_loft_tube(bm, col_layer, rings, sides=7, mat_idx=0, fluting_amp=0.14, seed=seed)

    # 2. Tiered lush overlapping drooping bough whorls (mat_idx = 1)
    for w in range(num_whorls):
        wt = w / max(1, num_whorls - 1)
        wy = lerp(height * 0.18, height * 0.83, wt)
        w_rad = max_radius * lerp(1.02, 0.28, wt ** 0.88)
        n_fronds = 7 if w < 2 else (6 if w < num_whorls - 1 else 5)
        t_trunk = clamp(wy / trunk_h, 0.0, 1.0)
        cx = base_pos.x + lean_xz[0] * (t_trunk * t_trunk)
        cz = base_pos.z + lean_xz[1] * (t_trunk * t_trunk)

        for f_idx in range(n_fronds):
            ang = (2.0 * math.pi * f_idx / n_fronds) + w * 0.62 + 0.25 * (hash2(w, f_idx, seed) - 0.5)
            f_len = w_rad * (0.90 + 0.24 * hash2(f_idx, w, seed + 3))
            f_wid = f_len * lerp(0.86, 0.98, wt)
            f_thick = lerp(0.68, 0.34, wt)
            droop = lerp(0.36, 0.18, wt) + 0.06 * hash2(w, f_idx, seed + 11)
            y_jit = 0.16 * (hash2(f_idx, w, seed + 7) - 0.5)
            origin = Vector((cx, base_pos.y + wy + y_jit, cz))
            tier_tip = lerp3(col_mid, col_tip, clamp(0.45 + 0.55 * wt, 0.0, 1.0))
            _add_pine_bough_frond(
                bm, col_layer, origin, ang, f_len, f_wid, f_thick, droop,
                col_under, col_mid, tier_tip, mat_idx=1, seed=seed + w * 13 + f_idx,
            )

    # 3. Crisp sculpted spire crown tip (mat_idx = 1) overlapping top whorls seamlessly
    spire_base_y = base_pos.y + height * 0.75
    spire_top_y = base_pos.y + height
    cx = base_pos.x + lean_xz[0]
    cz = base_pos.z + lean_xz[1]
    for f_idx in range(4):
        ang = f_idx * (math.pi * 0.5) + 0.35
        _add_pine_bough_frond(
            bm, col_layer, Vector((cx, base_pos.y + height * 0.87, cz)), ang,
            max_radius * 0.24, max_radius * 0.22, 0.24, 0.16,
            col_under, col_mid, col_tip, mat_idx=1, seed=seed + 170 + f_idx,
        )
    spire_rings = [
        (Vector((cx, spire_base_y, cz)), max_radius * 0.24, col_under),
        (Vector((cx, lerp(spire_base_y, spire_top_y, 0.42), cz)), max_radius * 0.15, col_mid),
        (Vector((cx, lerp(spire_base_y, spire_top_y, 0.76), cz)), max_radius * 0.07, col_tip),
        (Vector((cx, spire_top_y, cz)), 0.015, col_tip),
    ]
    add_godot_loft_tube(bm, col_layer, spire_rings, sides=6, mat_idx=1, fluting_amp=0.22, seed=seed + 99)


def _snap_min_godot_y(bm: bmesh.types.BMesh, target_min_y: float = 0.0) -> None:
    if not bm.verts:
        return
    min_y = min(v.co.z for v in bm.verts)
    dz = target_min_y - min_y
    if abs(dz) > 1e-6:
        for v in bm.verts:
            v.co.z += dz


def build_pine_tree_tall() -> bpy.types.Object:
    """H ~ 8.5m, R ~ 2.4m, Y_base = 0."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    _add_alpine_pine(bm, col_layer, Vector((0.0, 0.0, 0.0)), height=8.5, max_radius=2.4, num_whorls=7, seed=107, lean_xz=(0.10, -0.06))
    _snap_min_godot_y(bm, 0.0)
    return finalize_bmesh_to_object(
        bm,
        "pine_tree_tall",
        ["mat_pine_bark", "mat_pine_foliage"],
        split_angle_deg=42.0,
        is_closed=True,
        uv_scale=0.45,
    )


def build_pine_tree_cluster() -> bpy.types.Object:
    """H ~ 7.5m, W ~ 5.2m, Y_base = 0, natural 3-tree alpine pine cluster."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    _add_alpine_pine(bm, col_layer, Vector((-0.65, 0.0, -0.35)), height=7.5, max_radius=1.90, num_whorls=6, seed=211, lean_xz=(-0.12, -0.08))
    _add_alpine_pine(bm, col_layer, Vector((1.20, 0.0, 0.40)), height=5.4, max_radius=1.40, num_whorls=5, seed=233, lean_xz=(0.16, 0.10))
    _add_alpine_pine(bm, col_layer, Vector((-1.55, 0.0, 0.92)), height=3.6, max_radius=1.02, num_whorls=4, seed=257, lean_xz=(-0.14, 0.12))
    _snap_min_godot_y(bm, 0.0)
    return finalize_bmesh_to_object(
        bm,
        "pine_tree_cluster",
        ["mat_pine_bark", "mat_pine_foliage"],
        split_angle_deg=42.0,
        is_closed=True,
        uv_scale=0.45,
    )


def build_oak_tree_organic() -> bpy.types.Object:
    """H ~ 6.2m, W ~ 4.8m, Y_base = 0, gnarled flared-root trunk + 4 limbs + scalloped multi-tier canopy."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    bark_dark = tuple(c * 0.46 for c in hex_to_linear("#4E3727"))
    bark_mid = hex_to_linear("#684B35")
    leaf_shade = hex_to_linear("#21431E")
    leaf_mid = hex_to_linear("#3F7334")
    leaf_sun = hex_to_linear("#82B848")

    # 1. Gnarled flared-root main trunk (Y = 0 -> 2.35m)
    trunk_rings = [
        (Vector((0.00, 0.00, 0.00)), 0.46, bark_dark),
        (Vector((-0.03, 0.55, 0.02)), 0.34, bark_dark),
        (Vector((-0.06, 1.25, -0.04)), 0.29, bark_mid),
        (Vector((-0.02, 2.25, 0.02)), 0.25, bark_mid),
    ]
    add_godot_loft_tube(bm, col_layer, trunk_rings, sides=8, mat_idx=0, fluting_amp=0.18, seed=31)

    # 4 gnarled root buttresses anchoring to Y=0
    for r_idx in range(4):
        ang = r_idx * (math.pi * 0.5) + 0.35
        dx, dz = math.cos(ang), math.sin(ang)
        root_rings = [
            (Vector((dx * 0.62, 0.00, dz * 0.62)), 0.13, bark_dark),
            (Vector((dx * 0.42, 0.22, dz * 0.42)), 0.16, bark_dark),
            (Vector((dx * 0.16, 0.68, dz * 0.16)), 0.14, bark_mid),
        ]
        add_godot_loft_tube(bm, col_layer, root_rings, sides=5, mat_idx=0, fluting_amp=0.05, seed=35 + r_idx)

    # 4 visible spreading main limbs + secondary branch forks creating airy natural sub-crowns
    limb_targets = [
        (Vector((-1.32, 3.65, 0.78)), 0.13),
        (Vector((1.38, 4.10, 0.56)), 0.13),
        (Vector((-0.72, 4.75, -1.12)), 0.12),
        (Vector((0.98, 3.45, -1.02)), 0.12),
    ]
    fork = Vector((-0.02, 2.10, 0.02))
    for l_idx, (tip, tip_r) in enumerate(limb_targets):
        mid1 = fork.lerp(tip, 0.48) + Vector((0.0, 0.32, 0.0))
        l_rings = [
            (fork, 0.21, bark_dark),
            (mid1, 0.15, bark_mid),
            (tip, tip_r, bark_mid),
        ]
        add_godot_loft_tube(bm, col_layer, l_rings, sides=6, mat_idx=0, fluting_amp=0.08, seed=50 + l_idx)
        # Secondary upward/outward fork twig
        twig_tip = tip + Vector((tip.x * 0.25, 0.65, tip.z * 0.22))
        add_godot_loft_tube(bm, col_layer, [(mid1, 0.10, bark_mid), (twig_tip, 0.06, bark_mid)], sides=5, mat_idx=0, seed=70 + l_idx)

    # 2. Separated asymmetric craggy multi-tuft foliage sub-crowns (20 chiseled clusters, < 2,200 tris)
    # Distinct sub-crowns leave airy silhouette notches & branch-peeks (NO smooth clay mushroom cap!)
    lobes = [
        # Left lower-mid sub-crown (supported by limb 0)
        (Vector((-1.55, 3.55, 0.85)), (0.72, 0.56, 0.68), 1),
        (Vector((-1.15, 4.18, 0.98)), (0.64, 0.54, 0.62), 2),
        (Vector((-1.72, 3.92, 0.12)), (0.58, 0.52, 0.56), 3),
        # Right upper-mid sub-crown (supported by limb 1)
        (Vector((1.48, 3.98, 0.66)), (0.70, 0.58, 0.66), 4),
        (Vector((1.12, 4.62, 0.48)), (0.64, 0.54, 0.62), 5),
        (Vector((1.76, 4.35, -0.05)), (0.54, 0.48, 0.54), 6),
        # Rear-west tall asymmetric sub-crown (limb 2)
        (Vector((-0.82, 4.78, -1.12)), (0.74, 0.64, 0.70), 7),
        (Vector((-0.28, 5.42, -0.78)), (0.68, 0.58, 0.64), 8),
        (Vector((-1.28, 4.48, -0.68)), (0.56, 0.50, 0.56), 9),
        # Rear-east lower drooping sub-crown (limb 3)
        (Vector((1.08, 3.35, -1.08)), (0.68, 0.54, 0.64), 10),
        (Vector((1.42, 3.78, -0.62)), (0.58, 0.48, 0.56), 11),
        (Vector((0.56, 3.72, -1.32)), (0.56, 0.48, 0.54), 12),
        # Front-center & upper sunlit spire crown tufts (staggered heights for craggy botanical outline!)
        (Vector((0.08, 3.85, 1.32)), (0.66, 0.52, 0.60), 13),
        (Vector((-0.42, 4.42, 1.02)), (0.60, 0.50, 0.58), 14),
        (Vector((0.46, 4.55, 0.88)), (0.58, 0.50, 0.56), 15),
        (Vector((-0.48, 5.18, 0.16)), (0.70, 0.58, 0.66), 16),
        (Vector((0.44, 5.12, -0.14)), (0.66, 0.56, 0.62), 17),
        (Vector((-0.08, 5.72, -0.22)), (0.64, 0.56, 0.60), 18),
        (Vector((0.26, 5.56, 0.34)), (0.52, 0.46, 0.50), 19),
        (Vector((-0.58, 5.55, -0.52)), (0.50, 0.44, 0.48), 20),
    ]
    for center, scale_xyz, l_seed in lobes:
        ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        l_verts = ret["verts"]
        for idx, v in enumerate(l_verts):
            p = Vector((v.co.x, v.co.z, -v.co.y))
            # Craggy 3D multi-tuft botanical leaf clusters (no smooth lollipop spheres)
            az = math.atan2(p.z, p.x)
            el = math.asin(clamp(p.y, -1.0, 1.0))
            tuft = (
                1.0
                + 0.24 * math.cos(az * 4.0 + l_seed * 1.3) * math.cos(el * 2.5)
                + 0.16 * ridged_fbm2(p.x * 2.6 + l_seed, p.z * 2.6 - l_seed, 2, l_seed)
                - 0.10
            )
            gp = Vector((
                clamp(center.x + p.x * scale_xyz[0] * tuft, -2.42, 2.42),
                clamp(center.y + p.y * scale_xyz[1] * tuft, 2.45, 6.24),
                clamp(center.z + p.z * scale_xyz[2] * tuft, -2.42, 2.42),
            ))
            v.co = g2b(gp.x, gp.y, gp.z)
        l_faces = list({f for v in l_verts for f in v.link_faces})
        for f in l_faces:
            f.material_index = 1
            fn = b2g(f.normal)
            for l in f.loops:
                gx, gy, gz = b2g(l.vert.co)
                h_t = smoothstep(3.1, 5.9, gy)
                up_t = clamp(fn[1] * 0.5 + 0.5, 0.0, 1.0)
                outer_t = smoothstep(0.4, 2.1, math.hypot(gx, gz))
                t_shade = clamp(h_t * 0.52 + up_t * 0.36 + outer_t * 0.12, 0.0, 1.0)
                if t_shade < 0.44:
                    cc = lerp3(leaf_shade, leaf_mid, t_shade / 0.44)
                else:
                    cc = lerp3(leaf_mid, leaf_sun, (t_shade - 0.44) / 0.56)
                l[col_layer] = (cc[0], cc[1], cc[2], 1.0)

    _snap_min_godot_y(bm, 0.0)
    return finalize_bmesh_to_object(
        bm,
        "oak_tree_organic",
        ["mat_pine_bark", "mat_oak_foliage"],
        split_angle_deg=24.0,
        is_closed=True,
        uv_scale=0.50,
    )


def build_cliff_vine_drape() -> bpy.types.Object:
    """W ~ 2.6m, H ~ 4.5m, top at Y = 0 hanging down to Y = -4.5m."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    vine_dark = hex_to_linear("#224224")
    vine_mid = hex_to_linear("#3C7037")
    vine_sun = hex_to_linear("#689E4A")

    # 5 organic wavy hanging vine strands
    strands = [
        (-1.05, 2.75, 11),
        (-0.52, 3.95, 23),
        (0.04, 4.50, 37),
        (0.58, 3.45, 53),
        (1.08, 2.35, 67),
    ]
    for base_x, length, seed in strands:
        segs = 9
        rings = []
        for s in range(segs + 1):
            t = s / segs
            y = -t * length
            x = clamp(base_x + 0.14 * math.sin(t * math.pi * 2.2 + seed) * t, -1.30, 1.30)
            z = 0.06 + 0.16 * math.sin(t * math.pi * 1.6 + seed * 0.3)
            rad = lerp(0.065, 0.016, t)
            col = lerp3(vine_dark, vine_mid, smoothstep(0.0, 0.7, t))
            rings.append((Vector((x, y, z)), rad, col))
        add_godot_loft_tube(bm, col_layer, rings, sides=4, mat_idx=0, cap_start=True, cap_end=True, seed=seed)

        # Hanging cupped 3D ivy leaves clustered along each strand
        num_leaves = int(length * 2.2) + 2
        for k in range(num_leaves):
            lt = (k + 0.4) / num_leaves
            ly = -lt * length
            lx = clamp(base_x + 0.14 * math.sin(lt * math.pi * 2.2 + seed) * lt, -1.22, 1.22)
            lz = 0.08 + 0.16 * math.sin(lt * math.pi * 1.6 + seed * 0.3)
            side = -1.0 if (k % 2 == 0) else 1.0
            yaw = side * (0.45 + 0.35 * hash2(k, seed, 9))
            pitch = 0.45 + 0.40 * hash2(seed, k, 13)
            l_len = lerp(0.32, 0.20, lt)
            l_wid = l_len * 0.78

            # 5-vert cupped diamond leaf (2 tris folded along midrib)
            rot = Euler((-pitch, yaw, side * 0.25), "YXZ").to_matrix()
            center = Vector((lx + side * 0.06, ly, lz + 0.05))
            pts_l = [
                Vector((0.0, 0.0, 0.0)),
                Vector((-l_wid * 0.5, -l_len * 0.45, 0.05)),
                Vector((0.0, -l_len * 0.48, 0.11)),
                Vector((l_wid * 0.5, -l_len * 0.45, 0.05)),
                Vector((0.0, -l_len, 0.02)),
            ]
            lverts = []
            for pl in pts_l:
                wp = rot @ pl + center
                wp.x = clamp(wp.x, -1.30, 1.30)
                wp.y = clamp(wp.y, -4.50, 0.0)
                lverts.append(bm.verts.new(g2b(wp.x, wp.y, wp.z)))

            leaf_c = lerp3(vine_mid, vine_sun, 0.35 + 0.65 * hash2(k, seed, 29))
            for a, b, c in ((0, 1, 2), (0, 2, 3), (1, 4, 2), (2, 4, 3)):
                f = bm.faces.new((lverts[a], lverts[b], lverts[c]))
                f.material_index = 0
                for loop, idx in zip(f.loops, (a, b, c)):
                    cc = vine_dark if idx == 0 else leaf_c
                    loop[col_layer] = (cc[0], cc[1], cc[2], 1.0)

    # Organic irregular leafy moss header ribbon at top Y in [-0.36, 0.0] (no evenly-spaced spheres!)
    top_leaves = 14
    for m in range(top_leaves):
        mx = lerp(-1.18, 1.18, m / (top_leaves - 1)) + 0.08 * (hash2(m, 3, 71) - 0.5)
        my = -0.04 - 0.08 * hash2(m, 5, 73)
        mz = 0.06 + 0.12 * hash2(m, 7, 79)
        l_wid = 0.34 + 0.14 * hash2(m, 11, 83)
        l_len = 0.38 + 0.16 * hash2(m, 13, 89)
        rot = Euler((-0.35 - 0.35 * hash2(m, 17, 97), 0.5 * (hash2(m, 19, 101) - 0.5), 0.35 * (hash2(m, 23, 103) - 0.5)), "YXZ").to_matrix()
        pts_h = [
            Vector((0.0, 0.0, 0.0)),
            Vector((-l_wid * 0.5, -l_len * 0.45, 0.06)),
            Vector((0.0, -l_len * 0.50, 0.13)),
            Vector((l_wid * 0.5, -l_len * 0.45, 0.06)),
            Vector((0.0, -l_len, 0.02)),
        ]
        hverts = []
        for ph in pts_h:
            wp = rot @ ph + Vector((mx, my, mz))
            hverts.append(bm.verts.new(g2b(clamp(wp.x, -1.30, 1.30), clamp(wp.y, -4.50, 0.0), wp.z)))
        hc = lerp3(vine_dark, vine_mid, 0.35 + 0.65 * hash2(m, 29, 107))
        for a, b, c in ((0, 1, 2), (0, 2, 3), (1, 4, 2), (2, 4, 3)):
            f = bm.faces.new((hverts[a], hverts[b], hverts[c]))
            f.material_index = 0
            for l in f.loops:
                l[col_layer] = (hc[0], hc[1], hc[2], 1.0)

    for v in bm.verts:
        v.co.z = clamp(v.co.z, -4.50, 0.0)

    return finalize_bmesh_to_object(
        bm,
        "cliff_vine_drape",
        ["mat_vine_leaf"],
        split_angle_deg=None,
        is_closed=False,
        uv_scale=0.65,
    )


# ---------------------------------------------------------------------------
# 5. Hero Architectural Accents & Curved Waterfall Mesh (3 meshes)
# ---------------------------------------------------------------------------
def build_curved_waterfall_sheet() -> bpy.types.Object:
    """W = 5.6m, H = 12.5m, top at (0,0,0) curving forward +Z by 2.6m down to (0,-12.5,+2.6)."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    uv_layer = bm.loops.layers.uv.verify()

    nu, nv = 21, 29
    grid_v: List[List[bmesh.types.BMVert]] = []
    u_coords: List[float] = []
    v_coords: List[float] = []

    for j in range(nv):
        tv = j / (nv - 1)
        v_coords.append(tv)
        y = -12.5 * (tv ** 1.42)
        z_arc = 2.6 * math.sin(tv * math.pi * 0.5)
        row: List[bmesh.types.BMVert] = []
        for i in range(nu):
            tu = i / (nu - 1)
            if j == 0:
                u_coords.append(tu)
            x = (tu - 0.5) * 5.6
            # Subtle organic longitudinal water-ribbon ripples inside [0, 2.6]
            ripple = 0.11 * math.sin(tv * math.pi) * (0.5 - 0.5 * math.cos(tu * math.pi * 4.0))
            z = clamp(z_arc - ripple if tv > 0.04 and tv < 0.96 else z_arc, 0.0, 2.6)
            row.append(bm.verts.new(g2b(x, y, z)))
        grid_v.append(row)

    preserved: set = set()
    for j in range(nv - 1):
        tv0, tv1 = v_coords[j], v_coords[j + 1]
        for i in range(nu - 1):
            tu0, tu1 = u_coords[i], u_coords[i + 1]
            # Order CCW looking at +Z front face in Godot
            f = bm.faces.new((grid_v[j][i], grid_v[j + 1][i], grid_v[j + 1][i + 1], grid_v[j][i + 1]))
            f.material_index = 0
            preserved.add(f)
            uvs = [(tu0, 1.0 - tv0), (tu0, 1.0 - tv1), (tu1, 1.0 - tv1), (tu1, 1.0 - tv0)]
            ts = [(tu0, tv0), (tu0, tv1), (tu1, tv1), (tu1, tv0)]
            for loop, uv, (uu, vv) in zip(f.loops, uvs, ts):
                loop[uv_layer].uv = uv
                # Bright crest at top lip & plunge bottom spray; slightly softer lateral edges
                crest = max(smoothstep(0.14, 0.0, vv), smoothstep(0.84, 1.0, vv))
                edge_fade = 0.84 + 0.16 * math.sin(uu * math.pi)
                shade = clamp((0.82 + 0.18 * crest) * edge_fade, 0.72, 1.0)
                loop[col_layer] = (shade, shade, shade, 1.0)

    return finalize_bmesh_to_object(
        bm,
        "curved_waterfall_sheet",
        ["mat_waterfall"],
        split_angle_deg=None,
        is_closed=False,
        uv_scale=1.0,
        preserve_uv_faces=preserved,
    )


def build_roof_dormer_euro() -> bpy.types.Object:
    """W = 1.9m, H = 2.2m, D = 1.8m, origin bottom-back: X in [-0.95,+0.95], Y in [0,2.2], Z in [0,1.8]."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    col_plaster = hex_to_linear("#E4D5BA")
    col_timber = hex_to_linear("#3C2719")
    col_roof = hex_to_linear("#7E4234")
    col_roof_trim = hex_to_linear("#4B2E20")
    col_glass = hex_to_linear("#FFCD74")

    # Materials: 0 = mat_dormer_wall, 1 = mat_dormer_roof, 2 = mat_dormer_glass
    # 1. Dormer plastered body box (X in [-0.72, 0.72], Y in [0.0, 1.32], Z in [0.0, 1.50])
    add_godot_box(bm, col_layer, (0.0, 0.66, 0.75), (1.44, 1.32, 1.50), col_plaster, mat_idx=0, top_bright=0.95, bot_dark=0.80)

    # 2. Triangular gable attic prism (Y from 1.32 up to 2.02, Z from 0.0 to 1.50)
    gx_h = 0.72
    pts_g = [
        g2b(-gx_h, 1.32, 0.0), g2b(gx_h, 1.32, 0.0), g2b(0.0, 2.02, 0.0),
        g2b(-gx_h, 1.32, 1.50), g2b(gx_h, 1.32, 1.50), g2b(0.0, 2.02, 1.50),
    ]
    gverts = [bm.verts.new(p) for p in pts_g]
    g_faces = [
        bm.faces.new((gverts[0], gverts[2], gverts[1])),
        bm.faces.new((gverts[3], gverts[4], gverts[5])),
        bm.faces.new((gverts[0], gverts[1], gverts[4], gverts[3])),
        bm.faces.new((gverts[1], gverts[2], gverts[5], gverts[4])),
        bm.faces.new((gverts[2], gverts[0], gverts[3], gverts[5])),
    ]
    for f in g_faces:
        f.material_index = 0
        for l in f.loops:
            l[col_layer] = (col_plaster[0], col_plaster[1], col_plaster[2], 1.0)

    # 3. Proud dark half-timber posts, beams, gable braces & window casing (mat_idx=0)
    add_godot_box(bm, col_layer, (-0.67, 0.68, 1.51), (0.12, 1.36, 0.08), col_timber, mat_idx=0)
    add_godot_box(bm, col_layer, (0.67, 0.68, 1.51), (0.12, 1.36, 0.08), col_timber, mat_idx=0)
    add_godot_box(bm, col_layer, (0.0, 0.16, 1.51), (1.46, 0.12, 0.09), col_timber, mat_idx=0)
    add_godot_box(bm, col_layer, (0.0, 1.30, 1.52), (1.48, 0.12, 0.10), col_timber, mat_idx=0)
    # Window sill & side frame
    add_godot_box(bm, col_layer, (0.0, 0.34, 1.55), (0.86, 0.09, 0.16), col_timber, mat_idx=0)
    add_godot_box(bm, col_layer, (-0.36, 0.77, 1.51), (0.09, 0.80, 0.09), col_timber, mat_idx=0)
    add_godot_box(bm, col_layer, (0.36, 0.77, 1.51), (0.09, 0.80, 0.09), col_timber, mat_idx=0)
    add_godot_box(bm, col_layer, (0.0, 1.15, 1.51), (0.80, 0.09, 0.09), col_timber, mat_idx=0)
    # Crossed wooden window mullions
    add_godot_box(bm, col_layer, (0.0, 0.76, 1.50), (0.05, 0.74, 0.05), col_timber, mat_idx=0)
    add_godot_box(bm, col_layer, (0.0, 0.76, 1.50), (0.66, 0.05, 0.05), col_timber, mat_idx=0)
    # Gable vertical king-post & angled timber braces
    add_godot_box(bm, col_layer, (0.0, 1.66, 1.52), (0.09, 0.62, 0.08), col_timber, mat_idx=0)
    add_godot_box(bm, col_layer, (-0.28, 1.58, 1.51), (0.48, 0.08, 0.07), col_timber, mat_idx=0, rot_godot_deg=(0.0, 0.0, 42.0))
    add_godot_box(bm, col_layer, (0.28, 1.58, 1.51), (0.48, 0.08, 0.07), col_timber, mat_idx=0, rot_godot_deg=(0.0, 0.0, -42.0))

    # 4. Recessed warm glowing leaded window pane (mat_idx=2 -> mat_dormer_glass)
    add_godot_box(bm, col_layer, (0.0, 0.75, 1.47), (0.64, 0.72, 0.05), col_glass, mat_idx=2, top_bright=1.0, bot_dark=0.88)

    # 5. Projecting gabled roof slabs + ridge cap + finial peg (mat_idx=1 -> mat_dormer_roof)
    # Eaves span X in [-0.95, 0.95] (W=1.9m), peak Y=2.20, Z in [0.0, 1.80]
    # Left & Right sloped roof planes built cleanly with thickness
    thick = 0.14
    eave_y = 1.24
    peak_y = 2.20
    # Slope angle: rise = 0.96, run = 0.95 -> ~45.3 deg
    slope_len = math.hypot(0.95, peak_y - eave_y) + 0.06
    slope_deg = math.degrees(math.atan2(peak_y - eave_y, 0.95))
    mid_y = 0.5 * (eave_y + peak_y) - 0.05
    add_godot_box(bm, col_layer, (-0.475, mid_y, 0.90), (slope_len, thick, 1.80), col_roof, mat_idx=1, rot_godot_deg=(0.0, 0.0, slope_deg), top_bright=1.0, bot_dark=0.72)
    add_godot_box(bm, col_layer, (0.475, mid_y, 0.90), (slope_len, thick, 1.80), col_roof, mat_idx=1, rot_godot_deg=(0.0, 0.0, -slope_deg), top_bright=1.0, bot_dark=0.72)
    # Ridge cap & carved eave finial spike at front apex
    add_godot_box(bm, col_layer, (0.0, 2.13, 0.90), (0.18, 0.14, 1.80), col_roof_trim, mat_idx=1)
    add_godot_box(bm, col_layer, (0.0, 2.04, 1.77), (0.09, 0.30, 0.06), col_timber, mat_idx=0)

    # Clamp strictly within exact [min, max] box while keeping bottom-back origin exact
    ensure_outward_normals(bm, is_closed=False)
    for v in bm.verts:
        gx, gy, gz = b2g(v.co)
        v.co = g2b(clamp(gx, -0.95, 0.95), clamp(gy, 0.0, 2.20), clamp(gz, 0.0, 1.80))

    return finalize_bmesh_to_object(
        bm,
        "roof_dormer_euro",
        ["mat_dormer_wall", "mat_dormer_roof", "mat_dormer_glass"],
        split_angle_deg=35.0,
        is_closed=False,
        uv_scale=0.60,
    )


def build_conical_turret_roof() -> bpy.types.Object:
    """R = 2.4m, H = 4.2m, Y_base = 0. Flared octagonal medieval turret roof + brass finial spire."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    roof_dark = hex_to_linear("#29394B")
    roof_mid = hex_to_linear("#3A526B")
    roof_light = hex_to_linear("#51708E")
    eave_wood = hex_to_linear("#3E291B")
    finial_col = (1.0, 1.0, 1.0)

    sides = 8
    # Octagonal flare profile (Y, radius, color) from Y=0 to Y=3.45
    outer_profile = [
        (0.00, 2.40, roof_dark),
        (0.14, 2.36, roof_mid),
        (0.65, 1.72, roof_mid),
        (1.30, 1.18, lerp3(roof_mid, roof_light, 0.45)),
        (2.05, 0.72, lerp3(roof_mid, roof_light, 0.75)),
        (2.80, 0.36, roof_light),
        (3.45, 0.14, roof_light),
    ]

    # Build thick overhanging bell-cast octagonal cone + closed soffit underside
    ring_verts: List[List[bmesh.types.BMVert]] = []
    ring_cols: List[Tuple[float, float, float]] = []
    for idx, (y, r, col) in enumerate(outer_profile):
        row = []
        # Shingle course micro-step alternation
        step_r = r + (0.04 if idx in (2, 4) else 0.0)
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            row.append(bm.verts.new(g2b(step_r * math.cos(ang), y, step_r * math.sin(ang))))
        ring_verts.append(row)
        ring_cols.append(col)

    # Inner recessed soffit ring (Y = 0.12, R = 1.65) so underside is solid & shaded when viewed from below
    inner_soffit = []
    for s in range(sides):
        ang = 2.0 * math.pi * s / sides
        inner_soffit.append(bm.verts.new(g2b(1.65 * math.cos(ang), 0.12, 1.65 * math.sin(ang))))

    # Outer roof slope faces
    for k in range(len(outer_profile) - 1):
        r0 = ring_verts[k]
        r1 = ring_verts[k + 1]
        c0 = ring_cols[k]
        c1 = ring_cols[k + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = 0
            for l, c in zip(f.loops, (c0, c0, c1, c1)):
                l[col_layer] = (c[0], c[1], c[2], 1.0)

    # Underside eave soffit ring & flat inner ceiling cap
    for s in range(sides):
        sn = (s + 1) % sides
        f = bm.faces.new((inner_soffit[s], inner_soffit[sn], ring_verts[0][sn], ring_verts[0][s]))
        f.material_index = 0
        for l in f.loops:
            l[col_layer] = (eave_wood[0], eave_wood[1], eave_wood[2], 1.0)
    f_ceil = bm.faces.new(tuple(reversed(inner_soffit)))
    f_ceil.material_index = 0
    for l in f_ceil.loops:
        l[col_layer] = (eave_wood[0], eave_wood[1], eave_wood[2], 1.0)
    f_top = bm.faces.new(tuple(ring_verts[-1]))
    f_top.material_index = 0
    for l in f_top.loops:
        l[col_layer] = (roof_light[0], roof_light[1], roof_light[2], 1.0)

    # 8 raised octagonal hip ridge ribs running up the cone seams
    for s in range(sides):
        ang = 2.0 * math.pi * s / sides
        dx, dz = math.cos(ang), math.sin(ang)
        rib_rings = []
        for y, r, col in outer_profile[:-1]:
            rib_r = min(2.38, r + 0.025) if y < 0.05 else (r + 0.03)
            rib_rings.append((Vector((dx * rib_r, y + 0.03, dz * rib_r)), 0.04, col))
        rib_rings.append((Vector((dx * 0.16, 3.45, dz * 0.16)), 0.035, roof_light))
        add_godot_loft_tube(bm, col_layer, rib_rings, sides=4, mat_idx=0, cap_start=True, cap_end=True)

    # Turned brass finial spire (mat_idx = 1 -> mat_turret_finial, Y = 3.38 .. 4.20)
    finial_rings = [
        (Vector((0.0, 3.38, 0.0)), 0.16, (0.78, 0.74, 0.68)),
        (Vector((0.0, 3.48, 0.0)), 0.10, (0.95, 0.92, 0.86)),
        (Vector((0.0, 3.58, 0.0)), 0.15, (1.00, 1.00, 1.00)),
        (Vector((0.0, 3.70, 0.0)), 0.08, (0.96, 0.94, 0.88)),
        (Vector((0.0, 3.84, 0.0)), 0.045, (1.00, 1.00, 1.00)),
        (Vector((0.0, 4.20, 0.0)), 0.008, finial_col),
    ]
    add_godot_loft_tube(bm, col_layer, finial_rings, sides=8, mat_idx=1, cap_start=True, cap_end=True)

    return finalize_bmesh_to_object(
        bm,
        "conical_turret_roof",
        ["mat_turret_roof", "mat_turret_finial"],
        split_angle_deg=36.0,
        is_closed=False,
        uv_scale=0.35,
    )


# ---------------------------------------------------------------------------
# Export & Binary GLB Inspection / Manifest Generation
# ---------------------------------------------------------------------------
def inspect_glb(glb_path: str) -> Dict[str, object]:
    with open(glb_path, "rb") as f:
        magic, version, total_len = struct.unpack("<III", f.read(12))
        if magic != 0x46546C67:
            raise ValueError(f"Invalid GLB magic in {glb_path}: {hex(magic)}")
        chunk_len, chunk_type = struct.unpack("<II", f.read(8))
        if chunk_type != 0x4E4F534A:
            raise ValueError(f"Missing JSON chunk in {glb_path}")
        gltf = json.loads(f.read(chunk_len).decode("utf-8"))

    accessors = gltf.get("accessors", [])
    min_xyz = [float("inf"), float("inf"), float("inf")]
    max_xyz = [float("-inf"), float("-inf"), float("-inf")]
    tri_count = 0
    vert_count = 0
    has_color_0 = True
    has_uvs = True
    has_normals = True

    meshes = gltf.get("meshes", [])
    if not meshes:
        raise ValueError(f"No meshes in {glb_path}")

    for m in meshes:
        for prim in m.get("primitives", []):
            attrs = prim.get("attributes", {})
            if "COLOR_0" not in attrs:
                has_color_0 = False
            if "TEXCOORD_0" not in attrs:
                has_uvs = False
            if "NORMAL" not in attrs:
                has_normals = False
            if "POSITION" in attrs:
                p_acc = accessors[attrs["POSITION"]]
                vert_count += int(p_acc.get("count", 0))
                pmin = p_acc.get("min", [0.0, 0.0, 0.0])
                pmax = p_acc.get("max", [0.0, 0.0, 0.0])
                for axis in range(3):
                    min_xyz[axis] = min(min_xyz[axis], float(pmin[axis]))
                    max_xyz[axis] = max(max_xyz[axis], float(pmax[axis]))
            if "indices" in prim:
                i_acc = accessors[prim["indices"]]
                tri_count += int(i_acc.get("count", 0)) // 3
            elif "POSITION" in attrs:
                tri_count += int(accessors[attrs["POSITION"]].get("count", 0)) // 3

    mat_names = [m.get("name", "") for m in gltf.get("materials", [])]
    return {
        "filename": os.path.basename(glb_path),
        "bbox": [
            [round(v, 4) for v in min_xyz],
            [round(v, 4) for v in max_xyz],
        ],
        "dimensions_m": [round(max_xyz[a] - min_xyz[a], 4) for a in range(3)],
        "triangle_count": tri_count,
        "vertex_count": vert_count,
        "has_color_0": has_color_0,
        "has_uvs": has_uvs,
        "has_normals": has_normals,
        "materials": mat_names,
        "file_size_bytes": os.path.getsize(glb_path),
    }


ASSET_BUILDERS: List[Tuple[str, Callable[[], bpy.types.Object]]] = [
    ("cliff_strata_a.glb", lambda: build_cliff_strata("a")),
    ("cliff_strata_b.glb", lambda: build_cliff_strata("b")),
    ("cliff_strata_c.glb", lambda: build_cliff_strata("c")),
    ("mountain_peak_a.glb", lambda: build_mountain_peak("peak_a")),
    ("mountain_peak_b.glb", lambda: build_mountain_peak("peak_b")),
    ("mountain_ridge_c.glb", lambda: build_mountain_peak("ridge_c")),
    ("wheat_hill_slope.glb", build_wheat_hill_slope),
    ("river_boulder_a.glb", lambda: build_river_boulder("a")),
    ("river_boulder_b.glb", lambda: build_river_boulder("b")),
    ("pine_tree_tall.glb", build_pine_tree_tall),
    ("pine_tree_cluster.glb", build_pine_tree_cluster),
    ("oak_tree_organic.glb", build_oak_tree_organic),
    ("cliff_vine_drape.glb", build_cliff_vine_drape),
    ("curved_waterfall_sheet.glb", build_curved_waterfall_sheet),
    ("roof_dormer_euro.glb", build_roof_dormer_euro),
    ("conical_turret_roof.glb", build_conical_turret_roof),
]


def _validate_mesh_contract(info: Dict[str, object]) -> None:
    fname = str(info["filename"])
    bmin, bmax = info["bbox"]  # type: ignore[misc]
    dx, dy, dz = info["dimensions_m"]  # type: ignore[misc]
    assert dy > 0.5 and dx > 0.5 and dz > 0.05, f"Degenerate dims on {fname}: {info['dimensions_m']}"
    if fname.startswith("cliff_strata_"):
        assert bmin[0] >= -10.01 and bmax[0] <= 10.01
        assert abs(bmin[1] - 0.0) < 0.01 and abs(bmax[1] - 12.0) < 0.01
        assert bmin[2] >= -3.01 and bmax[2] <= 3.01
    elif fname.startswith("mountain_"):
        assert abs(bmin[1] - 0.0) < 0.01 and abs(bmax[1] - 45.0) < 0.05, f"{fname} height={bmax[1]}"
    elif fname == "wheat_hill_slope.glb":
        assert abs(bmin[1] - 0.0) < 0.01 and abs(bmax[1] - 14.0) < 0.05, f"{fname} height={bmax[1]}"
    elif fname.startswith("river_boulder_") or fname.startswith("pine_tree_") or fname == "oak_tree_organic.glb" or fname == "conical_turret_roof.glb":
        assert abs(bmin[1] - 0.0) < 0.01, f"{fname} min_y={bmin[1]}"
    elif fname == "cliff_vine_drape.glb":
        assert bmax[1] <= 0.01 and bmin[1] >= -4.51, f"{fname} y={bmin[1]}..{bmax[1]}"
    elif fname == "curved_waterfall_sheet.glb":
        assert abs(dx - 5.6) < 0.01 and abs(dy - 12.5) < 0.01 and abs(dz - 2.6) < 0.01
    elif fname == "roof_dormer_euro.glb":
        assert abs(dx - 1.9) < 0.01 and abs(dy - 2.2) < 0.01 and abs(dz - 1.8) < 0.01 and abs(bmin[1]) < 0.01 and abs(bmin[2]) < 0.01


def _render_preview_sheet(glb_paths: Sequence[str], out_png: str) -> None:
    """Import all 16 GLBs into a 4x4 normalized studio grid and render a crisp preview sheet."""
    reset_scene()
    cols = 4
    spacing = 3.2
    for idx, glb_path in enumerate(glb_paths):
        bpy.ops.import_scene.gltf(filepath=glb_path)
        imported = [o for o in bpy.context.selected_objects if o.type == "MESH"]
        if not imported:
            continue
        obj = imported[0]
        # Compute world bbox in Blender Z-up space
        pts = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
        bmin = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        bmax = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        dims = bmax - bmin
        max_dim = max(dims.x, dims.y, dims.z, 1e-4)
        scale_f = 2.2 / max_dim
        center_xy = Vector((0.5 * (bmin.x + bmax.x), 0.5 * (bmin.y + bmax.y), 0.5 * (bmin.z + bmax.z)))

        col = idx % cols
        row = idx // cols
        slot_x = (col - 1.5) * spacing
        slot_z = (1.5 - row) * spacing
        obj.scale = (obj.scale.x * scale_f, obj.scale.y * scale_f, obj.scale.z * scale_f)
        bpy.context.view_layer.update()
        # Re-center in slot and orient in 3/4 oblique studio angle to inspect 3D depth
        obj.rotation_mode = "XYZ"
        obj.rotation_euler = (math.radians(-16.0), 0.0, math.radians(-38.0))
        bpy.context.view_layer.update()
        pts2 = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
        c2 = Vector((
            0.5 * (min(p.x for p in pts2) + max(p.x for p in pts2)),
            0.5 * (min(p.y for p in pts2) + max(p.y for p in pts2)),
            0.5 * (min(p.z for p in pts2) + max(p.z for p in pts2)),
        ))
        obj.location += Vector((slot_x, 0.0, slot_z)) - c2

    # Add golden-hour sun & cool fill light + orthographic front camera
    sun_data = bpy.data.lights.new("PreviewSun", type="SUN")
    sun_data.energy = 3.0
    sun_data.color = (1.0, 0.88, 0.72)
    sun_obj = bpy.data.objects.new("PreviewSun", sun_data)
    sun_obj.rotation_euler = (math.radians(52.0), math.radians(-18.0), math.radians(-35.0))
    bpy.context.collection.objects.link(sun_obj)

    fill_data = bpy.data.lights.new("PreviewFill", type="SUN")
    fill_data.energy = 0.85
    fill_data.color = (0.55, 0.72, 1.0)
    fill_obj = bpy.data.objects.new("PreviewFill", fill_data)
    fill_obj.rotation_euler = (math.radians(65.0), math.radians(25.0), math.radians(145.0))
    bpy.context.collection.objects.link(fill_obj)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 13.8
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    cam_obj.location = (0.0, -18.0, 0.0)
    cam_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.collection.objects.link(cam_obj)

    sc = bpy.context.scene
    sc.camera = cam_obj
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "VERTEX"
    sc.render.resolution_x = 1600
    sc.render.resolution_y = 1400
    sc.render.filepath = out_png
    if sc.world is None:
        sc.world = bpy.data.worlds.new("PreviewWorld")
    sc.world.color = (0.14, 0.16, 0.21)
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print(f"[R27-KIT] Rendered 4x4 kit contact sheet -> {out_png}")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--render-preview", default="", help="Optional PNG path for 4x4 contact sheet render")
    args = parser.parse_args(argv)

    t_start = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    manifest_entries: List[Dict[str, object]] = []
    exported_paths: List[str] = []

    for filename, builder_fn in ASSET_BUILDERS:
        reset_scene()
        obj = builder_fn()

        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj

        out_path = os.path.join(OUT_DIR, filename)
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
        assert info["file_size_bytes"] > 0, f"Empty GLB: {filename}"
        assert info["has_color_0"], f"Missing COLOR_0 in {filename}"
        assert info["has_uvs"], f"Missing TEXCOORD_0 in {filename}"
        assert info["has_normals"], f"Missing NORMAL in {filename}"
        assert info["triangle_count"] < MAX_TRIANGLES_PER_MESH, (
            f"{filename} exceeded triangle cap: {info['triangle_count']} >= {MAX_TRIANGLES_PER_MESH}"
        )
        _validate_mesh_contract(info)
        manifest_entries.append(info)
        exported_paths.append(out_path)
        print(
            f"[R27-KIT] {filename:28s} tris={info['triangle_count']:4d} "
            f"bbox={info['bbox']} mats={info['materials']} bytes={info['file_size_bytes']}"
        )

    manifest = {
        "schema_version": "r27_blender_kits_v1",
        "blender_version": ".".join(str(x) for x in bpy.app.version),
        "mesh_count": len(manifest_entries),
        "max_triangle_budget": MAX_TRIANGLES_PER_MESH,
        "meshes": manifest_entries,
        "elapsed_sec": round(time.time() - t_start, 2),
    }
    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
    print(f"[R27-KIT] Wrote manifest ({len(manifest_entries)} meshes) -> {MANIFEST_PATH} in {manifest['elapsed_sec']}s")

    if args.render_preview:
        _render_preview_sheet(exported_paths, args.render_preview)


if __name__ == "__main__":
    main()
