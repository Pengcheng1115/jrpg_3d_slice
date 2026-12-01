"""Build and export 7 Round 28 Overnight Visual Optimization Blender 5.2.1 GLB kits.

Run via Blender 5.2.1 LTS:
  E:\\Blender\\blender-5.2.1-windows-x64\\blender.exe --background --python tools/round28/build_r28_blender_opt_kits.py

Outputs:
  godot_project/assets/round28_expanded_city/meshes/*.glb (7 meshes)
  godot_project/assets/round28_expanded_city/meshes/r28_opt_manifest.json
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
from mathutils import Euler, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "godot_project", "assets", "round28_expanded_city", "meshes")
MANIFEST_PATH = os.path.join(OUT_DIR, "r28_opt_manifest.json")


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


def _disk_grid_xz(u: float, v: float, half_x: float, half_z: float) -> Tuple[float, float]:
    """Map square [-1, 1]^2 smoothly onto an elliptical disk so perimeter is the exact base toe."""
    sx = u * math.sqrt(max(0.0, 1.0 - 0.5 * v * v))
    sz = v * math.sqrt(max(0.0, 1.0 - 0.5 * u * u))
    return sx * half_x, sz * half_z


# ---------------------------------------------------------------------------
# Blender Scene & Material Setup
# ---------------------------------------------------------------------------
MATERIAL_SPECS: Dict[str, Dict[str, object]] = {
    "mat_alpine_rock": {
        "color": hex_to_linear("#CFC7BC"),
        "roughness": 0.92,
        "metallic": 0.0,
        "double_sided": False,
    },
    "mat_buttress_stone": {
        "color": hex_to_linear("#D6CCB8"),
        "roughness": 0.88,
        "metallic": 0.0,
        "double_sided": False,
    },
    "mat_conservatory_iron": {
        "color": hex_to_linear("#78928C"),
        "roughness": 0.42,
        "metallic": 0.58,
        "double_sided": False,
    },
    "mat_conservatory_glass": {
        "color": hex_to_linear("#A6DADF"),
        "roughness": 0.14,
        "metallic": 0.06,
        "alpha": 0.72,
        "emission": hex_to_linear("#FFE3A8"),
        "emission_strength": 0.18,
        "double_sided": True,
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
    if "alpha" in spec:
        bsdf.inputs["Alpha"].default_value = float(spec["alpha"])
    if "emission" in spec:
        ec = spec["emission"]
        bsdf.inputs["Emission Color"].default_value = (ec[0], ec[1], ec[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = float(spec.get("emission_strength", 0.18))
    return mat


# ---------------------------------------------------------------------------
# BMesh Finalization: Normals, Triplanar UVs, AO & Edge Splitting
# ---------------------------------------------------------------------------
def ensure_outward_normals(bm: bmesh.types.BMesh, is_closed: bool = True) -> None:
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.normal_update()
    if is_closed:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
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
                u, v = gx * uv_scale, gz * uv_scale
            elif ax >= ay:
                u, v = gz * uv_scale, gy * uv_scale
            else:
                u, v = gx * uv_scale, gy * uv_scale
            loop[uv_layer].uv = (u, 1.0 - v)


def compute_vertex_concavity(bm: bmesh.types.BMesh) -> Dict[bmesh.types.BMVert, float]:
    """Positive concavity -> vertex inside a crevice/valley; negative -> convex ridge."""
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
    split_angle_deg: Optional[float] = 28.0,
    is_closed: bool = True,
    uv_scale: float = 0.20,
    preserve_uv_faces: Optional[set] = None,
) -> bpy.types.Object:
    ensure_outward_normals(bm, is_closed=is_closed)
    uv_layer = bm.loops.layers.uv.verify()
    assign_triplanar_uvs_if_missing(bm, uv_layer, uv_scale=uv_scale, preserve_faces=preserve_uv_faces)

    if split_angle_deg is not None:
        thresh = math.radians(split_angle_deg)
        sharp_edges = []
        for e in bm.edges:
            n_lf = len(e.link_faces)
            if n_lf > 2:
                sharp_edges.append(e)
            elif n_lf == 2 and e.calc_face_angle(0.0) > thresh:
                sharp_edges.append(e)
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
# Shared Closed Primitive Helpers (Godot Space)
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


def add_godot_extruded_beam(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    points: Sequence[Vector],
    half_w: float,
    half_h: float,
    color_rgb: Tuple[float, float, float],
    mat_idx: int = 0,
    cap_ends: bool = True,
    sides: int = 4,
    closed_loop: bool = False,
) -> List[bmesh.types.BMFace]:
    """Sweep a crisp 3- or 4-sided wrought-iron/stone rib along a Godot-space polyline."""
    n = len(points)
    if n < 2:
        return []
    rings: List[List[bmesh.types.BMVert]] = []
    prev_t = Vector((1.0, 0.0, 0.0))
    for i, p in enumerate(points):
        if closed_loop:
            tan = (points[(i + 1) % n] - points[(i - 1) % n]).normalized()
        elif i == 0:
            tan = (points[1] - points[0]).normalized()
        elif i == n - 1:
            tan = (points[-1] - points[-2]).normalized()
        else:
            tan = (points[i + 1] - points[i - 1]).normalized()
        if tan.length < 1e-5:
            tan = prev_t
        prev_t = tan

        ref = Vector((0.0, 1.0, 0.0)) if abs(tan.y) < 0.88 else Vector((0.0, 0.0, 1.0))
        side = tan.cross(ref).normalized()
        up = side.cross(tan).normalized()
        if sides == 3:
            c_pts = [
                p - side * half_w - up * half_h,
                p + side * half_w - up * half_h,
                p + up * half_h,
            ]
        else:
            c_pts = [
                p - side * half_w - up * half_h,
                p + side * half_w - up * half_h,
                p + side * half_w + up * half_h,
                p - side * half_w + up * half_h,
            ]
        rings.append([bm.verts.new(g2b(cp.x, cp.y, cp.z)) for cp in c_pts])

    faces: List[bmesh.types.BMFace] = []
    seg_count = n if closed_loop else (n - 1)
    for i in range(seg_count):
        r0 = rings[i]
        r1 = rings[(i + 1) % n]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx
            for l in f.loops:
                l[col_layer] = (color_rgb[0], color_rgb[1], color_rgb[2], 1.0)
            faces.append(f)

    if cap_ends and not closed_loop:
        f_s = bm.faces.new(tuple(reversed(rings[0])))
        f_s.material_index = mat_idx
        for l in f_s.loops:
            l[col_layer] = (color_rgb[0], color_rgb[1], color_rgb[2], 1.0)
        f_e = bm.faces.new(tuple(rings[-1]))
        f_e.material_index = mat_idx
        for l in f_e.loops:
            l[col_layer] = (color_rgb[0], color_rgb[1], color_rgb[2], 1.0)
        faces.extend([f_s, f_e])
    return faces


# ---------------------------------------------------------------------------
# 1. Multi-Tiered Craggy Alpine Massifs (110 x 82 x 85m, Y_base=0, < 2,400 tris)
# ---------------------------------------------------------------------------
def _alpine_terrace_step(h: float, step_h: float, bench_sharpness: float = 0.34) -> float:
    """Create stepped geological rock benches & sharp cliff risers rather than clay slopes."""
    if h <= 0.1:
        return h
    scaled = h / step_h
    idx = math.floor(scaled)
    frac = scaled - idx
    stepped = idx + smoothstep(0.0, bench_sharpness, frac) * 0.85 + frac * 0.15
    return stepped * step_h


def _alpine_height(variant: str, x: float, z: float) -> float:
    # Base footprint: X in [-55, 55], Z in [-42.5, 42.5]
    nx = x / 55.0
    nz = z / 42.5
    r = math.hypot(nx, nz)
    if r >= 0.999:
        return 0.0

    ang = math.atan2(nz, nx)
    # Strong asymmetric radial spurs so mountain feet sweep into jagged coastal bluffs (never round cones!)
    seed_off = {"a": 0.4, "b": 1.9, "c": 3.5}[variant]
    spur_mod = (
        0.13 * math.sin(ang * 4.0 + seed_off)
        + 0.08 * math.cos(ang * 7.0 - seed_off * 1.4)
        + 0.05 * math.sin(ang * 11.0 + 2.1)
    )
    r_eff = clamp(r - spur_mod * smoothstep(0.18, 0.85, r), 0.0, 1.0)
    # Continuous sweeping foothill skirt tapering smoothly all the way to r_eff = 1.0 (no flat brim!)
    skirt = smoothstep(1.0, 0.02, r_eff) ** 0.72
    if skirt <= 1e-4:
        return 0.0

    # Domain warp so ridges bend naturally like real folded alpine strata
    wx = x + 6.5 * fbm2(x * 0.028, z * 0.028, 2, 701)
    wz = z + 5.5 * fbm2(x * 0.028 + 3.1, z * 0.028 - 2.4, 2, 709)

    gully = ridged_fbm2(wx * 0.055 + 1.1, wz * 0.062 - 0.8, 3, 733)
    rock_macro = fbm2(wx * 0.045, wz * 0.048, 3, 751)
    sharp_rib = ridged_fbm2(wx * 0.085, wz * 0.090, 4, 773)

    if variant == "a":
        # Variant A: Matterhorn-style jagged twin-horn massif + sweeping front cirque + 3 coastal foothill spurs
        d_main_ridge = min(
            dist_point_segment_2d(wx, wz, -40.0, 10.0, -16.0, -9.0),
            dist_point_segment_2d(wx, wz, -16.0, -9.0, 10.0, -4.0),
            dist_point_segment_2d(wx, wz, 10.0, -4.0, 36.0, 9.0),
        ) / 21.0
        d_spur_sw = dist_point_segment_2d(wx, wz, -18.0, -6.0, -42.0, 26.0) / 15.5
        d_spur_se = dist_point_segment_2d(wx, wz, 12.0, -3.0, 38.0, 25.0) / 14.5
        d_spur_n = dist_point_segment_2d(wx, wz, -14.0, -9.0, -4.0, -32.0) / 14.0

        horn_w = 80.0 * max(0.0, 1.0 - math.hypot((wx + 16.0) / 26.0, (wz + 8.0) / 23.0) * 0.78) ** 1.38
        horn_e = 65.0 * max(0.0, 1.0 - math.hypot((wx - 19.0) / 25.0, (wz - 3.0) / 22.0) * 0.80) ** 1.35
        arete = 56.0 * max(0.0, 1.0 - clamp(d_main_ridge * 0.82, 0.0, 1.0)) ** 1.28
        spurs = max(
            38.0 * math.exp(-d_spur_sw * d_spur_sw * 1.15),
            36.0 * math.exp(-d_spur_se * d_spur_se * 1.15),
            42.0 * math.exp(-d_spur_n * d_spur_n * 1.10),
        )
        # Deep eroded glacial cirque bowl facing +Z valley so front slope has dramatic dark concavity
        cirque = -22.0 * math.exp(-(((wx - 2.0) / 15.5) ** 2 + ((wz - 17.0) / 13.5) ** 2))
        base_h = max(horn_w, horn_e, arete, spurs) + cirque
        crag = 16.5 * (sharp_rib - 0.36) + 7.5 * rock_macro

    elif variant == "b":
        # Variant B: Sweeping multi-tiered escarpment rising from stepped western foothills to cleaved eastern peak
        d_scarp = min(
            dist_point_segment_2d(wx, wz, -44.0, 14.0, -20.0, 4.0),
            dist_point_segment_2d(wx, wz, -20.0, 4.0, 6.0, -7.0),
            dist_point_segment_2d(wx, wz, 6.0, -7.0, 36.0, -2.0),
        ) / 22.0
        d_spur_s = dist_point_segment_2d(wx, wz, 8.0, -6.0, 22.0, 28.0) / 14.0
        d_spur_nw = dist_point_segment_2d(wx, wz, -20.0, 4.0, -34.0, -24.0) / 14.5

        step_w = 40.0 * max(0.0, 1.0 - math.hypot((wx + 26.0) / 25.0, (wz - 4.0) / 23.0) * 0.74) ** 1.10
        bench_mid = 57.0 * max(0.0, 1.0 - math.hypot((wx + 2.0) / 25.0, (wz + 3.0) / 22.0) * 0.78) ** 1.24
        summit_e = 81.0 * max(0.0, 1.0 - math.hypot((wx - 20.0) / 26.0, (wz + 6.0) / 22.0) * 0.80) ** 1.38
        sub_se = 52.0 * max(0.0, 1.0 - math.hypot((wx - 36.0) / 19.0, (wz - 12.0) / 19.0) * 0.82) ** 1.25
        ridge_line = 50.0 * max(0.0, 1.0 - clamp(d_scarp * 0.80, 0.0, 1.0)) ** 1.22
        spurs = max(35.0 * math.exp(-d_spur_s * d_spur_s * 1.1), 36.0 * math.exp(-d_spur_nw * d_spur_nw * 1.1))
        chute = -17.5 * math.exp(-(((wx + 7.0) / 11.5) ** 2 + ((wz - 15.0) / 13.0) ** 2))
        base_h = max(step_w, bench_mid, summit_e, sub_se, ridge_line, spurs) + chute
        crag = 15.5 * (sharp_rib - 0.35) + 7.2 * rock_macro

    else:
        # Variant C: Broad 4-peak serrated alpine range wall with high passes & sweeping coastal spurs
        d_wall = min(
            dist_point_segment_2d(wx, wz, -46.0, 8.0, -29.0, -5.0),
            dist_point_segment_2d(wx, wz, -29.0, -5.0, -6.0, 1.5),
            dist_point_segment_2d(wx, wz, -6.0, 1.5, 17.0, -4.5),
            dist_point_segment_2d(wx, wz, 17.0, -4.5, 42.0, 7.0),
        ) / 22.0
        p1 = 58.0 * max(0.0, 1.0 - math.hypot((wx + 34.0) / 24.0, (wz + 2.0) / 24.0) * 0.76) ** 1.24
        p2 = 75.0 * max(0.0, 1.0 - math.hypot((wx + 11.5) / 26.0, (wz - 1.5) / 25.0) * 0.75) ** 1.26
        p3 = 80.0 * max(0.0, 1.0 - math.hypot((wx - 16.5) / 26.0, (wz + 4.0) / 25.0) * 0.75) ** 1.26
        p4 = 56.0 * max(0.0, 1.0 - math.hypot((wx - 36.0) / 23.0, (wz - 5.0) / 23.0) * 0.78) ** 1.24
        spur_f1 = 42.0 * math.exp(-dist_point_segment_2d(wx, wz, -11.0, 1.0, -22.0, 31.0) ** 2 / 165.0)
        spur_f2 = 41.0 * math.exp(-dist_point_segment_2d(wx, wz, 16.0, -3.5, 26.0, 30.0) ** 2 / 165.0)
        spur_b = 40.0 * math.exp(-dist_point_segment_2d(wx, wz, 0.0, -1.0, 2.0, -32.0) ** 2 / 165.0)
        saddle_cut = -8.5 * math.exp(-(((wx - 3.0) / 11.5) ** 2 + ((wz - 16.0) / 14.0) ** 2))
        base_h = max(p1, p2, p3, p4, spur_f1, spur_f2, spur_b, 58.0 * max(0.0, 1.0 - clamp(d_wall * 0.80, 0.0, 1.0)) ** 1.15) + saddle_cut
        crag = 15.0 * (sharp_rib - 0.36) + 7.0 * rock_macro

    h = max(0.0, base_h + crag * smoothstep(3.0, 32.0, base_h))
    # Apply stepped rocky strata benches + eroded vertical couloir gullies
    terraced = _alpine_terrace_step(h, 9.5 + 2.0 * rock_macro, 0.36)
    h = lerp(h, terraced, 0.42 * smoothstep(8.0, 38.0, h))
    couloir = -6.2 * (1.0 - gully) * smoothstep(12.0, 48.0, h)
    # Sweeping lower foothill transition so coastal cliffs meet the sea cleanly
    foothill_shelf = 6.5 * smoothstep(0.88, 0.55, r_eff) * smoothstep(0.15, 0.65, gully) * (1.0 - smoothstep(18.0, 34.0, h))
    return max(0.0, (h + couloir + foothill_shelf) * skirt)


def build_mountain_alpine(variant: str) -> bpy.types.Object:
    """110 x 82 x 85m, Y_base = 0, < 2,400 tris, craggy multi-tiered alpine massif."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    # 35 x 27 odd grid -> hits exact +-55.0 & +-42.5, (34*26*2) + 120 cap tris = 1,888 tris (< 2,400 tris!)
    nx, nz = 35, 27
    coords = [[(0.0, 0.0)] * nx for _ in range(nz)]
    heights = [[0.0] * nx for _ in range(nz)]
    max_h = 1e-4

    for j in range(nz):
        v_sq = lerp(-1.0, 1.0, j / (nz - 1))
        for i in range(nx):
            u_sq = lerp(-1.0, 1.0, i / (nx - 1))
            x, z = _disk_grid_xz(u_sq, v_sq, 55.0, 42.5)
            coords[j][i] = (x, z)
            if i == 0 or i == nx - 1 or j == 0 or j == nz - 1:
                h = 0.0
            else:
                h = _alpine_height(variant, x, z)
            heights[j][i] = h
            if h > max_h:
                max_h = h

    scale_h = 82.0 / max_h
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

    # Watertight bottom cap at Y = 0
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
    concavity = compute_vertex_concavity(bm)

    # Bake rich crevice/valley AO into COLOR_0: deep valleys ~0.42, mid slopes ~0.76, sharp ridge crests 1.0
    for f in bm.faces:
        fn = b2g(f.normal)
        for loop in f.loops:
            v = loop.vert
            _, gy, _ = b2g(v.co)
            h_frac = clamp(gy / 82.0, 0.0, 1.0)
            conc = concavity.get(v, 0.0)
            valley_ao = clamp((conc + 0.07) * 1.55, 0.0, 1.0)
            ridge_boost = clamp((-conc) * 0.95, 0.0, 0.28)
            base_ao = lerp(0.54, 0.94, math.sqrt(h_frac))
            ao = base_ao * lerp(1.0, 0.64, valley_ao) + ridge_boost + 0.07 * clamp(fn[1], 0.0, 1.0)
            if gy < 0.25:
                ao = 0.44
            ao = clamp(ao, 0.42, 1.0)
            loop[col_layer] = (ao, ao, ao, 1.0)

    return finalize_bmesh_to_object(
        bm,
        f"mountain_alpine_{variant}",
        ["mat_alpine_rock"],
        split_angle_deg=17.0,
        is_closed=True,
        uv_scale=0.045,
    )


# ---------------------------------------------------------------------------
# 2. Coastal Sea-Stacks & Headlands (75 x 26 x 55m, Y_base=-4.0, < 1,600 tris)
# ---------------------------------------------------------------------------
def _coastal_island_height(variant: str, x: float, z: float) -> float:
    """Returns height above Y_base=-4.0 in [0.0, ~26.0]."""
    nx = x / 37.5
    nz = z / 27.5
    r = math.hypot(nx, nz)
    if r >= 0.999:
        return 0.0

    ang = math.atan2(nz, nx)
    seed_off = 0.8 if variant == "a" else 2.5
    spur = 0.14 * math.sin(ang * 4.0 + seed_off) + 0.08 * math.cos(ang * 6.0 - 1.1)
    r_eff = clamp(r - spur * smoothstep(0.22, 0.88, r), 0.0, 1.0)
    skirt = smoothstep(1.0, 0.04, r_eff) ** 0.72
    if skirt <= 1e-4:
        return 0.0

    crag = ridged_fbm2(x * 0.09, z * 0.10, 4, 821 if variant == "a" else 863)
    macro = fbm2(x * 0.06, z * 0.06, 3, 839 if variant == "a" else 881)

    if variant == "a":
        # Elongated stepped coastal headland bluff + detached towering sea-stack across tidal reef saddle
        d_spine = dist_point_segment_2d(x, z, -33.0, 5.0, 14.0, -4.0) / 18.0
        main_bluff = 25.5 * max(0.0, 1.0 - math.hypot((x + 13.0) / 24.5, (z + 2.0) / 21.0) * 0.72) ** 1.08
        east_stack = 20.5 * max(0.0, 1.0 - math.hypot((x - 21.5) / 15.5, (z - 4.5) / 15.5) * 0.78) ** 1.28
        reef_saddle = 9.2 * math.exp(-dist_point_segment_2d(x, z, 2.0, -2.0, 21.5, 4.5) ** 2 / 96.0)
        headland_ridge = 18.0 * math.exp(-d_spine * d_spine * 1.05)
        h = max(main_bluff, east_stack, reef_saddle, headland_ridge)
        h += (5.0 * (crag - 0.35) + 2.6 * macro) * smoothstep(2.0, 10.0, h)
    else:
        # Twin-bluff rugged coastal archipelago with wave-cut rocky shelf & sea-stack crags
        west_bluff = 25.5 * max(0.0, 1.0 - math.hypot((x + 16.5) / 21.5, (z - 4.0) / 20.5) * 0.74) ** 1.15
        east_headland = 21.0 * max(0.0, 1.0 - math.hypot((x - 18.5) / 20.0, (z + 5.0) / 19.0) * 0.74) ** 1.10
        tidal_bridge = 8.4 * math.exp(-dist_point_segment_2d(x, z, -14.0, 3.0, 16.0, -4.0) ** 2 / 115.0)
        skerry_s = 13.5 * max(0.0, 1.0 - math.hypot((x - 2.0) / 13.5, (z - 16.0) / 12.5) * 0.80) ** 1.20
        h = max(west_bluff, east_headland, tidal_bridge, skerry_s)
        h += (4.8 * (crag - 0.36) + 2.4 * macro) * smoothstep(2.0, 10.0, h)

    # Wave-cut coastal shelf terrace right around Y_world ~ +0.5..+2.0 (height above -4.0 ~ 4.5..6.0)
    coastal_bench = _alpine_terrace_step(h, 4.8 + 0.8 * macro, 0.32)
    h = lerp(h, coastal_bench, 0.45 * smoothstep(3.5, 14.0, h))
    return max(0.0, h * skirt)


def build_coastal_island(variant: str) -> bpy.types.Object:
    """75 x 26 x 55m, Y_base = -4.0 (Y in [-4, +22]), < 1,600 tris."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    # 29 x 21 odd grid -> hits exact +-37.5 & +-27.5, (28*20*2) + 96 cap tris = 1,216 tris (< 1,600 tris!)
    nx, nz = 29, 21
    coords = [[(0.0, 0.0)] * nx for _ in range(nz)]
    heights = [[0.0] * nx for _ in range(nz)]
    max_h = 1e-4

    for j in range(nz):
        v_sq = lerp(-1.0, 1.0, j / (nz - 1))
        for i in range(nx):
            u_sq = lerp(-1.0, 1.0, i / (nx - 1))
            x, z = _disk_grid_xz(u_sq, v_sq, 37.5, 27.5)
            coords[j][i] = (x, z)
            if i == 0 or i == nx - 1 or j == 0 or j == nz - 1:
                h = 0.0
            else:
                h = _coastal_island_height(variant, x, z)
            heights[j][i] = h
            if h > max_h:
                max_h = h

    y_base = -4.0
    scale_h = 26.0 / max_h
    grid_v: List[List[bmesh.types.BMVert]] = []
    for j in range(nz):
        row: List[bmesh.types.BMVert] = []
        for i in range(nx):
            x, z = coords[j][i]
            y = y_base + heights[j][i] * scale_h
            row.append(bm.verts.new(g2b(x, y, z)))
        grid_v.append(row)

    for j in range(nz - 1):
        for i in range(nx - 1):
            f = bm.faces.new((grid_v[j][i], grid_v[j + 1][i], grid_v[j + 1][i + 1], grid_v[j][i + 1]))
            f.material_index = 0

    v_bot = bm.verts.new(g2b(0.0, y_base, 0.0))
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
    concavity = compute_vertex_concavity(bm)

    for f in bm.faces:
        fn = b2g(f.normal)
        for loop in f.loops:
            v = loop.vert
            _, gy, _ = b2g(v.co)
            h_frac = clamp((gy - y_base) / 26.0, 0.0, 1.0)
            conc = concavity.get(v, 0.0)
            valley_ao = clamp((conc + 0.06) * 1.45, 0.0, 1.0)
            ridge_boost = clamp((-conc) * 0.85, 0.0, 0.22)
            # Subtle wave-zone wet darkening near waterline Y in [-4.0 .. +0.6]
            wet_band = lerp(0.56, 0.86, smoothstep(-1.8, 1.5, gy))
            ao = clamp(wet_band * lerp(0.84, 1.02, h_frac) * lerp(1.0, 0.68, valley_ao) + ridge_boost + 0.06 * clamp(fn[1], 0.0, 1.0), 0.42, 1.0)
            loop[col_layer] = (ao, ao, ao, 1.0)

    return finalize_bmesh_to_object(
        bm,
        f"coastal_island_{variant}",
        ["mat_alpine_rock"],
        split_angle_deg=20.0,
        is_closed=True,
        uv_scale=0.06,
    )


# ---------------------------------------------------------------------------
# 3. Monumental Stone Arched Retaining Buttress Vault (12 x 14.5 x 5.2m, < 900 tris)
# ---------------------------------------------------------------------------
def _add_tapered_prism(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    pts_bot: Sequence[Tuple[float, float, float]],
    pts_top: Sequence[Tuple[float, float, float]],
    col_bot: Tuple[float, float, float],
    col_top: Tuple[float, float, float],
    mat_idx: int = 0,
) -> List[bmesh.types.BMFace]:
    """Create a closed 4-sided tapered stone block / cap from 4 bottom corners & 4 top corners."""
    vb = [bm.verts.new(g2b(*p)) for p in pts_bot]
    vt = [bm.verts.new(g2b(*p)) for p in pts_top]
    faces: List[bmesh.types.BMFace] = []
    for k in range(4):
        kn = (k + 1) % 4
        f = bm.faces.new((vb[k], vb[kn], vt[kn], vt[k]))
        f.material_index = mat_idx
        for l, c in zip(f.loops, (col_bot, col_bot, col_top, col_top)):
            l[col_layer] = (c[0], c[1], c[2], 1.0)
        faces.append(f)
    fb = bm.faces.new(tuple(reversed(vb)))
    fb.material_index = mat_idx
    for l in fb.loops:
        l[col_layer] = (col_bot[0], col_bot[1], col_bot[2], 1.0)
    ft = bm.faces.new(tuple(vt))
    ft.material_index = mat_idx
    for l in ft.loops:
        l[col_layer] = (col_top[0], col_top[1], col_top[2], 1.0)
    faces.extend([fb, ft])
    return faces


def build_arch_buttress_stone() -> bpy.types.Object:
    """12 x 14.5 x 5.2m, origin bottom-back Z=0, protruding +Z, < 900 tris."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    # Neutral warm stone AO tones so BOTH native mat_buttress_stone AND texture overrides look rich
    stone_light = (0.98, 0.96, 0.92)
    stone_mid = (0.88, 0.85, 0.80)
    stone_warm = (0.94, 0.90, 0.84)
    stone_deep = (0.64, 0.62, 0.60)
    stone_base = (0.72, 0.70, 0.67)

    # 1. Solid masonry backing wall spanning full X in [-6.0, +6.0], Y in [0.0, 14.15], Z in [0.0, 1.15]
    add_godot_box(bm, col_layer, (0.0, 7.075, 0.575), (12.0, 14.15, 1.15), stone_deep, mat_idx=0, top_bright=0.95, bot_dark=0.78)

    # 2. Recessed bay inner battered plinth (X in [-3.7, +3.7], Y in [0.0, 2.15], Z out to 2.25)
    _add_tapered_prism(
        bm, col_layer,
        [(-3.70, 0.0, 1.10), (3.70, 0.0, 1.10), (3.70, 0.0, 2.25), (-3.70, 0.0, 2.25)],
        [(-3.70, 1.65, 1.10), (3.70, 1.65, 1.10), (3.70, 1.65, 2.25), (-3.70, 1.65, 2.25)],
        stone_base, stone_mid, mat_idx=0,
    )
    _add_tapered_prism(
        bm, col_layer,
        [(-3.70, 1.65, 1.10), (3.70, 1.65, 1.10), (3.70, 1.65, 2.25), (-3.70, 1.65, 2.25)],
        [(-3.70, 2.20, 1.10), (3.70, 2.20, 1.10), (3.70, 2.20, 1.30), (-3.70, 2.20, 1.30)],
        stone_mid, stone_warm, mat_idx=0,
    )

    # Central stepped masonry spur inside the niche (breaks up flat back wall below arch!)
    add_godot_box(bm, col_layer, (0.0, 4.75, 1.52), (1.35, 5.50, 0.85), stone_mid, mat_idx=0, top_bright=0.96, bot_dark=0.76)

    # 3. Twin 3-Tier Stepped Retaining Buttress Piers at X = -4.75 and X = +4.75 (half-width 1.25 -> outer X = ±6.00)
    for sign in (-1.0, 1.0):
        px = sign * 4.75
        # Tier 1 Base Pier (Y = 0.0..2.95, Z = 0.0..5.20, width 2.50 -> outer X = ±6.00)
        add_godot_box(bm, col_layer, (px, 1.475, 2.60), (2.50, 2.95, 5.20), stone_base, mat_idx=0, top_bright=1.0, bot_dark=0.82)
        # Tier 1->2 Weathered Sloped Drip Cap (Y = 2.95..3.75, tapering Z from 5.20 to 4.30)
        x0, x1 = min(px - 1.25, px + 1.25), max(px - 1.25, px + 1.25)
        _add_tapered_prism(
            bm, col_layer,
            [(x0, 2.95, 0.0), (x1, 2.95, 0.0), (x1, 2.95, 5.20), (x0, 2.95, 5.20)],
            [(x0 + 0.12, 3.75, 0.0), (x1 - 0.12, 3.75, 0.0), (x1 - 0.12, 3.75, 4.28), (x0 + 0.12, 3.75, 4.28)],
            stone_mid, stone_light, mat_idx=0,
        )

        # Tier 2 Mid Pier (Y = 3.75..8.15, Z = 0.0..4.28, width 2.26)
        add_godot_box(bm, col_layer, (px, 5.95, 2.14), (2.26, 4.40, 4.28), stone_warm, mat_idx=0, top_bright=1.0, bot_dark=0.88)
        # Belt-course collar & Tier 2->3 sloped weathered cap (Y = 8.15..8.90)
        add_godot_box(bm, col_layer, (px, 8.32, 2.22), (2.44, 0.34, 4.44), stone_light, mat_idx=0, top_bright=1.0, bot_dark=0.90)
        _add_tapered_prism(
            bm, col_layer,
            [(px - 1.15, 8.49, 0.0), (px + 1.15, 8.49, 0.0), (px + 1.15, 8.49, 4.28), (px - 1.15, 8.49, 4.28)],
            [(px - 1.00, 9.10, 0.0), (px + 1.00, 9.10, 0.0), (px + 1.00, 9.10, 3.48), (px - 1.00, 9.10, 3.48)],
            stone_mid, stone_light, mat_idx=0,
        )

        # Tier 3 Upper Pilaster Shaft (Y = 9.10..12.40, Z = 0.0..3.48, width 2.00)
        add_godot_box(bm, col_layer, (px, 10.75, 1.74), (2.00, 3.30, 3.48), stone_warm, mat_idx=0, top_bright=1.0, bot_dark=0.90)
        # Upper Pilaster Capital (Y = 12.40..12.90, Z = 0.0..3.72, width 2.34)
        add_godot_box(bm, col_layer, (px, 12.65, 1.86), (2.34, 0.50, 3.72), stone_light, mat_idx=0, top_bright=1.0, bot_dark=0.88)

    # 4. Monumental Vaulted Stone Relieving Arch (9 radial voussoirs + keystone + spandrel wall)
    arch_cx = 0.0
    arch_cy = 7.75
    r_in = 3.50
    r_out = 4.62
    n_voussoirs = 9
    ang_start = math.pi * 0.97
    ang_end = math.pi * 0.03

    for k in range(n_voussoirs):
        t0 = k / n_voussoirs
        t1 = (k + 1) / n_voussoirs
        a0 = lerp(ang_start, ang_end, t0)
        a1 = lerp(ang_start, ang_end, t1)
        is_keystone = (k == n_voussoirs // 2)
        z_front = 3.72 if is_keystone else (3.54 if k % 2 == 0 else 3.42)
        r_extra = 0.18 if is_keystone else 0.0
        z_back = 1.12

        p_i0 = (arch_cx + r_in * math.cos(a0), arch_cy + r_in * math.sin(a0))
        p_i1 = (arch_cx + r_in * math.cos(a1), arch_cy + r_in * math.sin(a1))
        p_o0 = (arch_cx + (r_out + r_extra) * math.cos(a0), arch_cy + (r_out + r_extra) * math.sin(a0))
        p_o1 = (arch_cx + (r_out + r_extra) * math.cos(a1), arch_cy + (r_out + r_extra) * math.sin(a1))

        pts_b = [(p_i0[0], p_i0[1], z_back), (p_i1[0], p_i1[1], z_back), (p_o1[0], p_o1[1], z_back), (p_o0[0], p_o0[1], z_back)]
        pts_f = [(p_i0[0], p_i0[1], z_front), (p_i1[0], p_i1[1], z_front), (p_o1[0], p_o1[1], z_front), (p_o0[0], p_o0[1], z_front)]
        vb = [bm.verts.new(g2b(*p)) for p in pts_b]
        vf = [bm.verts.new(g2b(*p)) for p in pts_f]
        vc_b = stone_deep
        vc_f = stone_light if is_keystone else stone_warm
        for s in range(4):
            sn = (s + 1) % 4
            f = bm.faces.new((vb[s], vb[sn], vf[sn], vf[s]))
            f.material_index = 0
            for l, c in zip(f.loops, (vc_b, vc_b, vc_f, vc_f)):
                l[col_layer] = (c[0], c[1], c[2], 1.0)
        ff = bm.faces.new(tuple(vf))
        ff.material_index = 0
        for l in ff.loops:
            l[col_layer] = (vc_f[0], vc_f[1], vc_f[2], 1.0)
        fb = bm.faces.new(tuple(reversed(vb)))
        fb.material_index = 0
        for l in fb.loops:
            l[col_layer] = (vc_b[0], vc_b[1], vc_b[2], 1.0)

    # Recessed spandrel infill bridging upper arch corners cleanly up to cornice (Y <= 12.90, Z = 0..3.15)
    add_godot_box(bm, col_layer, (-3.15, 11.75, 1.58), (1.80, 2.30, 3.16), stone_mid, mat_idx=0, top_bright=0.96, bot_dark=0.80)
    add_godot_box(bm, col_layer, (3.15, 11.75, 1.58), (1.80, 2.30, 3.16), stone_mid, mat_idx=0, top_bright=0.96, bot_dark=0.80)
    add_godot_box(bm, col_layer, (0.0, 12.60, 1.58), (6.40, 0.60, 3.16), stone_mid, mat_idx=0, top_bright=0.96, bot_dark=0.84)

    # 5. Crowning Corbel Cornice & Parapet Coping (Y = 12.65..14.50, full X in [-6.0, +6.0])
    for cx in (-5.2, -3.9, -2.6, -1.3, 0.0, 1.3, 2.6, 3.9, 5.2):
        _add_tapered_prism(
            bm, col_layer,
            [(cx - 0.24, 12.68, 2.80), (cx + 0.24, 12.68, 2.80), (cx + 0.24, 12.68, 3.38), (cx - 0.24, 12.68, 3.38)],
            [(cx - 0.26, 13.52, 2.80), (cx + 0.26, 13.52, 2.80), (cx + 0.26, 13.52, 4.18), (cx - 0.26, 13.52, 4.18)],
            stone_deep, stone_light, mat_idx=0,
        )
    # Main overhanging cornice slab (Y = 13.52..14.12, Z = 0.0..4.35)
    add_godot_box(bm, col_layer, (0.0, 13.82, 2.175), (12.0, 0.60, 4.35), stone_light, mat_idx=0, top_bright=1.0, bot_dark=0.82)
    # Top coping ledge (Y = 14.12..14.50, Z = 0.0..4.05) -> max Y = 14.50 exact!
    add_godot_box(bm, col_layer, (0.0, 14.31, 2.025), (12.0, 0.38, 4.05), stone_light, mat_idx=0, top_bright=1.0, bot_dark=0.90)

    ensure_outward_normals(bm, is_closed=False)
    for v in bm.verts:
        gx, gy, gz = b2g(v.co)
        v.co = g2b(clamp(gx, -6.0, 6.0), clamp(gy, 0.0, 14.5), clamp(gz, 0.0, 5.2))

    return finalize_bmesh_to_object(
        bm,
        "arch_buttress_stone",
        ["mat_buttress_stone"],
        split_angle_deg=24.0,
        is_closed=False,
        uv_scale=0.22,
    )


# ---------------------------------------------------------------------------
# 4. Victorian Botanical Conservatory Dome (12 x 7.5 x 10m, Y=0, < 1,400 tris)
# ---------------------------------------------------------------------------
def _barrel_arc_y(u_norm: float, y_eave: float, y_ridge: float) -> float:
    """Crisp Victorian curved ogee-barrel arch profile for u_norm in [-1, 1]."""
    a = clamp(abs(u_norm), 0.0, 1.0)
    # Blends elliptical arch with gentle gothic crown pitch
    ell = math.sqrt(max(0.0, 1.0 - a * a))
    arch = lerp(ell, 1.0 - a ** 1.45, 0.25)
    return lerp(y_eave, y_ridge, arch)


def build_conservatory_dome() -> bpy.types.Object:
    """12 x 7.5 x 10m, origin bottom-center Y=0, < 1,400 tris (iron + glass)."""
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    iron_dark = (0.40, 0.44, 0.42)
    iron_hi = (0.52, 0.56, 0.54)
    glass_base = (0.86, 0.96, 0.98)
    glass_crown = (1.00, 0.98, 0.90)

    MAT_IRON = 0
    MAT_GLASS = 1

    # 1. Wrought-Iron Perimeter Sill Beams & Clerestory Eave Cornice (exact X in [-6, 6], Z in [-5, 5])
    y_eave = 1.45
    nave_hz = 3.45
    transept_hx = 2.60

    # Bottom sill & top eave frames (split cleanly around transept crossing X in [-2.55, 2.55]!)
    for y_beam, h_beam, col_beam in ((0.09, 0.18, iron_dark), (y_eave, 0.16, iron_hi)):
        for sx_seg in (-4.30, 4.30):
            add_godot_box(bm, col_layer, (sx_seg, y_beam, nave_hz), (3.40, h_beam, 0.22), col_beam, MAT_IRON)
            add_godot_box(bm, col_layer, (sx_seg, y_beam, -nave_hz), (3.40, h_beam, 0.22), col_beam, MAT_IRON)
        add_godot_box(bm, col_layer, (-5.90, y_beam, 0.0), (0.20, h_beam, nave_hz * 2.0 + 0.18), col_beam, MAT_IRON)
        add_godot_box(bm, col_layer, (5.90, y_beam, 0.0), (0.20, h_beam, nave_hz * 2.0 + 0.18), col_beam, MAT_IRON)
        add_godot_box(bm, col_layer, (0.0, y_beam, 4.90), (transept_hx * 2.0 + 0.20, h_beam, 0.20), col_beam, MAT_IRON)
        add_godot_box(bm, col_layer, (0.0, y_beam, -4.90), (transept_hx * 2.0 + 0.20, h_beam, 0.20), col_beam, MAT_IRON)
        add_godot_box(bm, col_layer, (-transept_hx, y_beam, 4.18), (0.18, h_beam, 1.56), col_beam, MAT_IRON)
        add_godot_box(bm, col_layer, (transept_hx, y_beam, 4.18), (0.18, h_beam, 1.56), col_beam, MAT_IRON)
        add_godot_box(bm, col_layer, (-transept_hx, y_beam, -4.18), (0.18, h_beam, 1.56), col_beam, MAT_IRON)
        add_godot_box(bm, col_layer, (transept_hx, y_beam, -4.18), (0.18, h_beam, 1.56), col_beam, MAT_IRON)

    # Vertical iron clerestory mullions (key structural stanchions at corners & transept bays)
    mullion_pts = [
        (-5.90, -3.45), (-5.90, 0.0), (-5.90, 3.45),
        (5.90, -3.45), (5.90, 0.0), (5.90, 3.45),
        (-2.60, 3.45), (2.60, 3.45), (-2.60, -3.45), (2.60, -3.45),
        (-2.60, 4.90), (0.0, 4.90), (2.60, 4.90),
        (-2.60, -4.90), (0.0, -4.90), (2.60, -4.90),
    ]
    for mx, mz in mullion_pts:
        add_godot_box(bm, col_layer, (mx, 0.78, mz), (0.14, 1.24, 0.14), iron_dark, MAT_IRON)

    # Clerestory glass bands (MAT_GLASS, double-sided sheets)
    def _add_glass_quad(pts: Sequence[Tuple[float, float, float]], c_lo: Tuple[float, float, float], c_hi: Tuple[float, float, float]) -> None:
        verts = [bm.verts.new(g2b(*p)) for p in pts]
        f = bm.faces.new(verts)
        f.material_index = MAT_GLASS
        for idx, l in enumerate(f.loops):
            c = c_hi if idx >= 2 else c_lo
            l[col_layer] = (c[0], c[1], c[2], 1.0)

    for sx in (-5.90, 5.90):
        _add_glass_quad([(sx, 0.18, -3.40), (sx, 0.18, 3.40), (sx, 1.38, 3.40), (sx, 1.38, -3.40)], glass_base, glass_crown)
    for sz in (-3.45, 3.45):
        _add_glass_quad([(-5.86, 0.18, sz), (-2.60, 0.18, sz), (-2.60, 1.38, sz), (-5.86, 1.38, sz)], glass_base, glass_crown)
        _add_glass_quad([(2.60, 0.18, sz), (5.86, 0.18, sz), (5.86, 1.38, sz), (2.60, 1.38, sz)], glass_base, glass_crown)
    for tz in (-4.90, 4.90):
        _add_glass_quad([(-2.56, 0.18, tz), (2.56, 0.18, tz), (2.56, 1.38, tz), (-2.56, 1.38, tz)], glass_base, glass_crown)
    for tx in (-2.60, 2.60):
        _add_glass_quad([(tx, 0.18, 3.45), (tx, 0.18, 4.90), (tx, 1.38, 4.90), (tx, 1.38, 3.45)], glass_base, glass_crown)
        _add_glass_quad([(tx, 0.18, -4.90), (tx, 0.18, -3.45), (tx, 1.38, -3.45), (tx, 1.38, -4.90)], glass_base, glass_crown)

    # 2. Main Curved E-W Barrel-Vault Glass Nave & Arched Wrought-Iron Ribs (Y = 1.45 .. 4.55)
    y_ridge = 4.55
    n_arc = 4  # 4 crisp arch segments -> 5 stations
    arc_z_norms = [lerp(-1.0, 1.0, k / n_arc) for k in range(n_arc + 1)]
    x_stations = [-5.88, -4.20, -2.55, 2.55, 4.20, 5.88]

    def _build_vault_span(x_list: Sequence[float]) -> None:
        rings: List[List[bmesh.types.BMVert]] = []
        for x in x_list:
            row: List[bmesh.types.BMVert] = []
            for zn in arc_z_norms:
                z = zn * nave_hz
                y = _barrel_arc_y(zn, y_eave, y_ridge)
                row.append(bm.verts.new(g2b(x, y, z)))
            rings.append(row)
        for ix in range(len(x_list) - 1):
            for iz in range(len(arc_z_norms) - 1):
                f = bm.faces.new((rings[ix][iz], rings[ix + 1][iz], rings[ix + 1][iz + 1], rings[ix][iz + 1]))
                f.material_index = MAT_GLASS
                for l in f.loops:
                    gy = l.vert.co.z
                    c = lerp3(glass_base, glass_crown, clamp((gy - y_eave) / (y_ridge - y_eave), 0.0, 1.0))
                    l[col_layer] = (c[0], c[1], c[2], 1.0)

    _build_vault_span(x_stations[:3])
    _build_vault_span(x_stations[3:])
    _build_vault_span([-2.55, 2.55])

    # Curved 3-sided wrought-iron barrel arch ribs + E-W purlins
    for rx in (-5.88, -4.20, -2.55, 2.55, 4.20, 5.88):
        rib_pts = [Vector((rx, _barrel_arc_y(zn, y_eave, y_ridge) + 0.04, zn * nave_hz)) for zn in arc_z_norms]
        add_godot_extruded_beam(bm, col_layer, rib_pts, 0.075, 0.085, iron_hi, MAT_IRON, cap_ends=True, sides=3)

    for zn in (-0.5, 0.0, 0.5):
        z = zn * nave_hz
        y = _barrel_arc_y(zn, y_eave, y_ridge) + 0.045
        add_godot_box(bm, col_layer, (0.0, y, z), (11.88, 0.10, 0.10), iron_dark, MAT_IRON)

    # Gabled glass ends at X = -5.88 & X = +5.88 with radial iron spokes
    for sx in (-5.88, 5.88):
        v_hub = bm.verts.new(g2b(sx, y_eave + 0.15, 0.0))
        arc_vs = [bm.verts.new(g2b(sx, _barrel_arc_y(zn, y_eave, y_ridge), zn * nave_hz)) for zn in arc_z_norms]
        for iz in range(len(arc_vs) - 1):
            f = bm.faces.new((v_hub, arc_vs[iz], arc_vs[iz + 1]))
            f.material_index = MAT_GLASS
            for l in f.loops:
                l[col_layer] = (glass_crown[0], glass_crown[1], glass_crown[2], 1.0)
        for zn_spoke in (-0.5, 0.0, 0.5):
            p_end = Vector((sx, _barrel_arc_y(zn_spoke, y_eave, y_ridge), zn_spoke * nave_hz))
            add_godot_extruded_beam(bm, col_layer, [Vector((sx, y_eave, 0.0)), p_end], 0.045, 0.055, iron_dark, MAT_IRON, cap_ends=True, sides=3)

    # 3. Intersecting N-S Transept Arched Wings (X in [-2.55, +2.55], Z in [-4.95, +4.95])
    tr_x_norms = [lerp(-1.0, 1.0, k / 4) for k in range(5)]
    for z0, z1 in ((-4.95, -2.10), (2.10, 4.95)):
        r0 = [bm.verts.new(g2b(xn * transept_hx, _barrel_arc_y(xn, y_eave, 4.15), z0)) for xn in tr_x_norms]
        r1 = [bm.verts.new(g2b(xn * transept_hx, _barrel_arc_y(xn, y_eave, 4.15), z1)) for xn in tr_x_norms]
        for ix in range(len(tr_x_norms) - 1):
            f = bm.faces.new((r0[ix], r0[ix + 1], r1[ix + 1], r1[ix]))
            f.material_index = MAT_GLASS
            for l in f.loops:
                l[col_layer] = (glass_crown[0], glass_crown[1], glass_crown[2], 1.0)
        z_rib = z0 if z0 < 0.0 else z1
        t_pts = [Vector((xn * transept_hx, _barrel_arc_y(xn, y_eave, 4.15) + 0.04, z_rib)) for xn in tr_x_norms]
        add_godot_extruded_beam(bm, col_layer, t_pts, 0.075, 0.085, iron_hi, MAT_IRON, cap_ends=True, sides=3)
        v_thub = bm.verts.new(g2b(0.0, y_eave + 0.12, z_rib))
        t_arc_vs = [bm.verts.new(g2b(xn * transept_hx, _barrel_arc_y(xn, y_eave, 4.15), z_rib)) for xn in tr_x_norms]
        for ix in range(len(t_arc_vs) - 1):
            f = bm.faces.new((v_thub, t_arc_vs[ix], t_arc_vs[ix + 1]))
            f.material_index = MAT_GLASS
            for l in f.loops:
                l[col_layer] = (glass_crown[0], glass_crown[1], glass_crown[2], 1.0)
        for xn_sp in (-0.5, 0.0, 0.5):
            p_end = Vector((xn_sp * transept_hx, _barrel_arc_y(xn_sp, y_eave, 4.15), z_rib))
            add_godot_extruded_beam(bm, col_layer, [Vector((0.0, y_eave, z_rib)), p_end], 0.045, 0.055, iron_dark, MAT_IRON, cap_ends=True, sides=3)

    # 4. Crowning Octagonal Clerestory Cupola Drum + Ribbed Ogee Dome + Crest Finial (Y = 4.20 .. 7.50)
    sides = 8
    cup_r = 2.05
    y_cup_base = 4.20
    y_cup_eave = 5.25

    ring_base = []
    ring_eave = []
    ring_base_pts = []
    ring_eave_pts = []
    for s in range(sides):
        ang = 2.0 * math.pi * s / sides + math.pi / 8.0
        cx, cz = cup_r * math.cos(ang), cup_r * math.sin(ang)
        ring_base.append(bm.verts.new(g2b(cx, y_cup_base, cz)))
        ring_eave.append(bm.verts.new(g2b(cx, y_cup_eave, cz)))
        ring_base_pts.append(Vector((cx, y_cup_base, cz)))
        ring_eave_pts.append(Vector((cx, y_cup_eave, cz)))
        add_godot_box(bm, col_layer, (cx, 0.5 * (y_cup_base + y_cup_eave), cz), (0.14, y_cup_eave - y_cup_base + 0.08, 0.14), iron_hi, MAT_IRON)

    for s in range(sides):
        sn = (s + 1) % sides
        f = bm.faces.new((ring_base[s], ring_base[sn], ring_eave[sn], ring_eave[s]))
        f.material_index = MAT_GLASS
        for l in f.loops:
            l[col_layer] = (glass_base[0], glass_base[1], glass_base[2], 1.0)
    add_godot_extruded_beam(bm, col_layer, ring_base_pts, 0.08, 0.08, iron_dark, MAT_IRON, cap_ends=False, sides=3, closed_loop=True)
    add_godot_extruded_beam(bm, col_layer, ring_eave_pts, 0.09, 0.08, iron_hi, MAT_IRON, cap_ends=False, sides=3, closed_loop=True)

    # Ribbed Ogee Cupola Glass Dome (3 vertical tiers -> 48 glass tris)
    dome_profile = [
        (5.25, 2.05),
        (5.85, 1.56),
        (6.42, 0.86),
        (6.80, 0.24),
    ]
    dome_rings: List[List[bmesh.types.BMVert]] = []
    for dy, dr in dome_profile:
        row_d: List[bmesh.types.BMVert] = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides + math.pi / 8.0
            row_d.append(bm.verts.new(g2b(dr * math.cos(ang), dy, dr * math.sin(ang))))
        dome_rings.append(row_d)

    for k in range(len(dome_profile) - 1):
        r0 = dome_rings[k]
        r1 = dome_rings[k + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = MAT_GLASS
            for l in f.loops:
                l[col_layer] = (glass_crown[0], glass_crown[1], glass_crown[2], 1.0)

    # 8 Curved 3-Sided Wrought-Iron Dome Ribs + Crown Finial Spire up to Y = 7.50m
    for s in range(sides):
        ang = 2.0 * math.pi * s / sides + math.pi / 8.0
        dx, dz = math.cos(ang), math.sin(ang)
        rib_pts = [Vector(((dr + 0.04) * dx, dy + 0.02, (dr + 0.04) * dz)) for dy, dr in dome_profile]
        add_godot_extruded_beam(bm, col_layer, rib_pts, 0.055, 0.06, iron_hi, MAT_IRON, cap_ends=True, sides=3)

    add_godot_box(bm, col_layer, (0.0, 6.84, 0.0), (0.56, 0.16, 0.56), iron_hi, MAT_IRON)
    add_godot_box(bm, col_layer, (0.0, 7.04, 0.0), (0.30, 0.24, 0.30), iron_hi, MAT_IRON)
    add_godot_box(bm, col_layer, (0.0, 7.33, 0.0), (0.10, 0.34, 0.10), iron_hi, MAT_IRON)

    ensure_outward_normals(bm, is_closed=False)
    for v in bm.verts:
        gx, gy, gz = b2g(v.co)
        v.co = g2b(clamp(gx, -6.0, 6.0), clamp(gy, 0.0, 7.5), clamp(gz, -5.0, 5.0))

    return finalize_bmesh_to_object(
        bm,
        "conservatory_dome",
        ["mat_conservatory_iron", "mat_conservatory_glass"],
        split_angle_deg=32.0,
        is_closed=False,
        uv_scale=0.35,
    )


# ---------------------------------------------------------------------------
# Export, Binary GLB Verification, Manifest & Preview Sheet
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


ASSET_SPECS: List[Tuple[str, int, Callable[[], bpy.types.Object]]] = [
    ("mountain_alpine_a.glb", 2400, lambda: build_mountain_alpine("a")),
    ("mountain_alpine_b.glb", 2400, lambda: build_mountain_alpine("b")),
    ("mountain_alpine_c.glb", 2400, lambda: build_mountain_alpine("c")),
    ("coastal_island_a.glb", 1600, lambda: build_coastal_island("a")),
    ("coastal_island_b.glb", 1600, lambda: build_coastal_island("b")),
    ("arch_buttress_stone.glb", 900, build_arch_buttress_stone),
    ("conservatory_dome.glb", 1400, build_conservatory_dome),
]


def _validate_mesh_contract(info: Dict[str, object], tri_cap: int) -> None:
    fname = str(info["filename"])
    bmin, bmax = info["bbox"]  # type: ignore[misc]
    dx, dy, dz = info["dimensions_m"]  # type: ignore[misc]
    tris = int(info["triangle_count"])  # type: ignore[arg-type]
    assert tris < tri_cap, f"{fname} exceeded triangle cap: {tris} >= {tri_cap}"
    assert info["file_size_bytes"] > 0, f"Empty GLB: {fname}"
    assert info["has_color_0"], f"Missing COLOR_0 in {fname}"
    assert info["has_uvs"], f"Missing TEXCOORD_0 in {fname}"
    assert info["has_normals"], f"Missing NORMAL in {fname}"

    if fname.startswith("mountain_alpine_"):
        assert abs(dx - 110.0) < 0.05 and abs(dy - 82.0) < 0.05 and abs(dz - 85.0) < 0.05, f"{fname} dims={info['dimensions_m']}"
        assert abs(bmin[1] - 0.0) < 0.01 and abs(bmax[1] - 82.0) < 0.05, f"{fname} y={bmin[1]}..{bmax[1]}"
        assert info["materials"] == ["mat_alpine_rock"]
    elif fname.startswith("coastal_island_"):
        assert abs(dx - 75.0) < 0.05 and abs(dy - 26.0) < 0.05 and abs(dz - 55.0) < 0.05, f"{fname} dims={info['dimensions_m']}"
        assert abs(bmin[1] - (-4.0)) < 0.01 and abs(bmax[1] - 22.0) < 0.05, f"{fname} y={bmin[1]}..{bmax[1]}"
        assert info["materials"] == ["mat_alpine_rock"]
    elif fname == "arch_buttress_stone.glb":
        assert abs(dx - 12.0) < 0.05 and abs(dy - 14.5) < 0.05 and abs(dz - 5.2) < 0.05, f"{fname} dims={info['dimensions_m']}"
        assert abs(bmin[1] - 0.0) < 0.01 and abs(bmin[2] - 0.0) < 0.01 and abs(bmax[2] - 5.2) < 0.02
        assert info["materials"] == ["mat_buttress_stone"]
    elif fname == "conservatory_dome.glb":
        assert abs(dx - 12.0) < 0.05 and abs(dy - 7.5) < 0.05 and abs(dz - 10.0) < 0.05, f"{fname} dims={info['dimensions_m']}"
        assert abs(bmin[1] - 0.0) < 0.01 and abs(bmax[1] - 7.5) < 0.02
        assert info["materials"] == ["mat_conservatory_iron", "mat_conservatory_glass"]


def _render_preview_sheet(glb_paths: Sequence[str], out_png: str) -> None:
    """Import all 7 R28 GLBs into a 4x2 normalized studio grid for immediate visual inspection."""
    reset_scene()
    cols = 4
    spacing = 3.4
    for idx, glb_path in enumerate(glb_paths):
        bpy.ops.import_scene.gltf(filepath=glb_path)
        imported = [o for o in bpy.context.selected_objects if o.type == "MESH"]
        if not imported:
            continue
        obj = imported[0]
        pts = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
        bmin = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        bmax = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        dims = bmax - bmin
        scale_f = 2.4 / max(dims.x, dims.y, dims.z, 1e-4)

        col = idx % cols
        row = idx // cols
        slot_x = (col - 1.5) * spacing
        slot_z = (0.5 - row) * spacing
        obj.scale = (obj.scale.x * scale_f, obj.scale.y * scale_f, obj.scale.z * scale_f)
        bpy.context.view_layer.update()
        obj.rotation_mode = "XYZ"
        obj.rotation_euler = (math.radians(-14.0), 0.0, math.radians(-32.0))
        bpy.context.view_layer.update()
        pts2 = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
        c2 = Vector((
            0.5 * (min(p.x for p in pts2) + max(p.x for p in pts2)),
            0.5 * (min(p.y for p in pts2) + max(p.y for p in pts2)),
            0.5 * (min(p.z for p in pts2) + max(p.z for p in pts2)),
        ))
        obj.location += Vector((slot_x, 0.0, slot_z)) - c2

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
    cam_data.ortho_scale = 14.0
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
    sc.render.resolution_y = 850
    sc.render.filepath = out_png
    if sc.world is None:
        sc.world = bpy.data.worlds.new("PreviewWorld")
    sc.world.color = (0.14, 0.16, 0.21)
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print(f"[R28-OPT] Rendered 4x2 preview sheet -> {out_png}")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--render-preview", default="", help="Optional PNG path for 4x2 contact sheet render")
    args = parser.parse_args(argv)

    t_start = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    manifest_entries: List[Dict[str, object]] = []
    exported_paths: List[str] = []

    for filename, tri_cap, builder_fn in ASSET_SPECS:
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
        info["tri_budget"] = tri_cap
        _validate_mesh_contract(info, tri_cap)
        manifest_entries.append(info)
        exported_paths.append(out_path)
        print(
            f"[R28-OPT] {filename:26s} tris={info['triangle_count']:4d}/{tri_cap:4d} "
            f"dims={info['dimensions_m']} bbox={info['bbox']} mats={info['materials']} bytes={info['file_size_bytes']}"
        )

    manifest = {
        "schema_version": "r28_opt_kits_v1",
        "blender_version": ".".join(str(x) for x in bpy.app.version),
        "mesh_count": len(manifest_entries),
        "meshes": manifest_entries,
        "elapsed_sec": round(time.time() - t_start, 2),
    }
    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
    print(f"[R28-OPT] Wrote manifest ({len(manifest_entries)} meshes) -> {MANIFEST_PATH} in {manifest['elapsed_sec']}s")

    if args.render_preview:
        _render_preview_sheet(exported_paths, args.render_preview)


if __name__ == "__main__":
    main()
