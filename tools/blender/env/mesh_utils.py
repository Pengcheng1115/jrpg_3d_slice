"""Shared bmesh architectural primitives, UV/bake pipeline, smooth outline normals, and glTF export."""

from __future__ import annotations

import math
import os
import time
from typing import Dict, Iterable, List, Optional, Sequence, Tuple

import bmesh
import bpy
import mathutils
from mathutils import Euler, Matrix, Vector

from .palette_and_tex import (
    MAT_INDEX,
    MAT_NAMES,
    create_bake_materials,
    make_final_stylized_material,
)


def reset_scene() -> None:
    """Reset Blender to a completely clean empty scene."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _apply_xform(verts: Sequence[bmesh.types.BMVert], mat: Matrix) -> None:
    for v in verts:
        v.co = mat @ v.co


def _assign_mat(faces: Iterable[bmesh.types.BMFace], mat_idx: int) -> None:
    for f in faces:
        f.material_index = mat_idx


def add_tapered_prism(
    bm: bmesh.types.BMesh,
    x0: float,
    x1: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    flare_x: float = 0.0,
    flare_y: float = 0.0,
    mat_idx: int = 0,
    bevel_width: float = 0.0,
) -> List[bmesh.types.BMFace]:
    """Create a closed trapezoidal/tapered box from z0 to z1."""
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    cx = 0.5 * (x0 + x1)
    cy = 0.5 * (y0 + y1)
    hx = 0.5 * (x1 - x0)
    hy = 0.5 * (y1 - y0)

    for v in verts:
        sx = 1.0 if v.co.x > 0 else -1.0
        sy = 1.0 if v.co.y > 0 else -1.0
        is_top = v.co.z > 0
        fx = hx + (flare_x if is_top else 0.0)
        fy = hy + (flare_y if is_top else 0.0)
        v.co.x = cx + sx * max(0.01, fx)
        v.co.y = cy + sy * max(0.01, fy)
        v.co.z = z1 if is_top else z0

    if bevel_width > 1e-4:
        edges = list({e for v in verts for e in v.link_edges})
        b_ret = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel_width,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
        faces = list({f for g in b_ret["faces"] for f in [g]} | {f for v in verts if v.is_valid for f in v.link_faces})
    else:
        faces = list({f for v in verts for f in v.link_faces})

    _assign_mat(faces, mat_idx)
    return faces


def add_box(
    bm: bmesh.types.BMesh,
    center: Tuple[float, float, float],
    size: Tuple[float, float, float],
    mat_idx: int = 0,
    rot_euler: Tuple[float, float, float] = (0.0, 0.0, 0.0),
    bevel_width: float = 0.0,
) -> List[bmesh.types.BMFace]:
    """Create an oriented closed box centered at `center`."""
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    scale_m = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    rot_m = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    trans_m = Matrix.Translation(Vector(center))
    xform = trans_m @ rot_m @ scale_m
    _apply_xform(verts, xform)

    if bevel_width > 1e-4:
        edges = list({e for v in verts for e in v.link_edges})
        b_ret = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel_width,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
        faces = list({f for f in b_ret["faces"]} | {f for v in verts if v.is_valid for f in v.link_faces})
    else:
        faces = list({f for v in verts for f in v.link_faces})

    _assign_mat(faces, mat_idx)
    return faces


def add_cylinder_prism(
    bm: bmesh.types.BMesh,
    center_base: Tuple[float, float, float],
    radius_bottom: float,
    radius_top: float,
    height: float,
    segments: int = 12,
    mat_idx: int = 0,
    rot_euler: Tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> List[bmesh.types.BMFace]:
    """Create a closed tapered cylinder whose bottom center starts at `center_base` before rotation."""
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius_bottom,
        radius2=radius_top,
        depth=height,
    )
    verts = ret["verts"]
    # Shift up by height/2 so local base is z=0, then rotate and translate
    local_shift = Matrix.Translation((0.0, 0.0, 0.5 * height))
    rot_m = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    trans_m = Matrix.Translation(Vector(center_base))
    _apply_xform(verts, trans_m @ rot_m @ local_shift)
    faces = list({f for v in verts for f in v.link_faces})
    _assign_mat(faces, mat_idx)
    return faces


def add_icosphere_blob(
    bm: bmesh.types.BMesh,
    center: Tuple[float, float, float],
    scale: Tuple[float, float, float],
    subdivisions: int = 2,
    mat_idx: int = 0,
    jitter: float = 0.0,
    seed: int = 1,
) -> List[bmesh.types.BMFace]:
    """Create a stylized faceted/rounded icosphere canopy or foliage puff."""
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=1.0)
    verts = ret["verts"]
    for idx, v in enumerate(verts):
        if jitter > 0.0:
            # Deterministic organic perturbation
            s = math.sin((idx + 1) * 12.9898 + seed * 78.233) * 43758.5453
            frac = (s - math.floor(s)) * 2.0 - 1.0
            v.co *= 1.0 + jitter * frac
        v.co.x = center[0] + v.co.x * scale[0]
        v.co.y = center[1] + v.co.y * scale[1]
        v.co.z = center[2] + v.co.z * scale[2]
    faces = list({f for v in verts for f in v.link_faces})
    _assign_mat(faces, mat_idx)
    return faces


def add_gable_wall_wedge(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    z_base: float,
    span_x: float,
    span_y: float,
    peak_h: float,
    ridge_along: str = "Y",
    mat_idx: int = 0,
) -> List[bmesh.types.BMFace]:
    """Create a closed triangular prism to fill the gable wall under a pitched roof."""
    hx = 0.5 * span_x
    hy = 0.5 * span_y
    if ridge_along == "Y":
        pts = [
            (cx - hx, cy - hy, z_base),
            (cx + hx, cy - hy, z_base),
            (cx, cy - hy, z_base + peak_h),
            (cx - hx, cy + hy, z_base),
            (cx + hx, cy + hy, z_base),
            (cx, cy + hy, z_base + peak_h),
        ]
    else:
        pts = [
            (cx - hx, cy - hy, z_base),
            (cx - hx, cy + hy, z_base),
            (cx - hx, cy, z_base + peak_h),
            (cx + hx, cy - hy, z_base),
            (cx + hx, cy + hy, z_base),
            (cx + hx, cy, z_base + peak_h),
        ]
    vs = [bm.verts.new(p) for p in pts]
    faces = [
        bm.faces.new((vs[0], vs[2], vs[1])),
        bm.faces.new((vs[3], vs[4], vs[5])),
        bm.faces.new((vs[0], vs[1], vs[4], vs[3])),
        bm.faces.new((vs[1], vs[2], vs[5], vs[4])),
        bm.faces.new((vs[2], vs[0], vs[3], vs[5])),
    ]
    _assign_mat(faces, mat_idx)
    return faces


def add_gable_roof(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    z_eave: float,
    span_x: float,
    span_y: float,
    peak_h: float,
    overhang_x: float = 0.45,
    overhang_y: float = 0.45,
    ridge_along: str = "Y",
    thickness: float = 0.16,
    sag: float = 0.08,
    eave_kick: float = 0.10,
    mat_roof: int = MAT_INDEX["terracotta"],
    mat_trim: int = MAT_INDEX["aged_oak"],
    add_ridge_cap: bool = True,
) -> None:
    """Create a thick fairytale pitched roof with subtle ridge sag, eave kick, and bargeboards."""
    total_x = span_x + 2.0 * overhang_x
    total_y = span_y + 2.0 * overhang_y
    hx = 0.5 * total_x
    hy = 0.5 * total_y

    # Build thick roof as segmented curved quad shell (left slope & right slope)
    segs_r = 4  # along ridge
    segs_s = 2  # down slope

    def make_point(u_ridge: float, v_slope: float, side: int, z_off: float) -> Vector:
        # u_ridge in [-1, 1], v_slope in [0 (ridge) .. 1 (eave)]
        sag_drop = sag * (1.0 - u_ridge * u_ridge)
        kick_up = eave_kick * (v_slope * v_slope)
        z_val = z_eave + peak_h * (1.0 - v_slope) - sag_drop * (1.0 - 0.5 * v_slope) + kick_up + z_off
        if ridge_along == "Y":
            x_val = cx + side * hx * v_slope
            y_val = cy + hy * u_ridge
        else:
            x_val = cx + hx * u_ridge
            y_val = cy + side * hy * v_slope
        return Vector((x_val, y_val, z_val))

    for side in (-1, 1):
        # Grid of top and bottom vertices: (segs_r+1) x (segs_s+1)
        top_grid = []
        bot_grid = []
        for ir in range(segs_r + 1):
            u = -1.0 + 2.0 * (ir / segs_r)
            row_t = []
            row_b = []
            for is_ in range(segs_s + 1):
                v = is_ / segs_s
                row_t.append(bm.verts.new(make_point(u, v, side, thickness)))
                row_b.append(bm.verts.new(make_point(u, v, side, 0.0)))
            top_grid.append(row_t)
            bot_grid.append(row_b)

        faces_slope = []
        for ir in range(segs_r):
            for is_ in range(segs_s):
                # Top surface
                faces_slope.append(
                    bm.faces.new((
                        top_grid[ir][is_],
                        top_grid[ir + 1][is_],
                        top_grid[ir + 1][is_ + 1],
                        top_grid[ir][is_ + 1],
                    ))
                )
                # Bottom soffit
                faces_slope.append(
                    bm.faces.new((
                        bot_grid[ir][is_],
                        bot_grid[ir][is_ + 1],
                        bot_grid[ir + 1][is_ + 1],
                        bot_grid[ir + 1][is_],
                    ))
                )

        # Eave edge cap to keep roof closed manifold (ridge welds cleanly across side -1 / +1)
        for ir in range(segs_r):
            faces_slope.append(
                bm.faces.new((
                    top_grid[ir][segs_s],
                    top_grid[ir + 1][segs_s],
                    bot_grid[ir + 1][segs_s],
                    bot_grid[ir][segs_s],
                ))
            )

        faces_trim = []
        for is_ in range(segs_s):
            # Gable front/back edge caps
            faces_trim.append(
                bm.faces.new((
                    bot_grid[0][is_],
                    top_grid[0][is_],
                    top_grid[0][is_ + 1],
                    bot_grid[0][is_ + 1],
                ))
            )
            faces_trim.append(
                bm.faces.new((
                    top_grid[segs_r][is_],
                    bot_grid[segs_r][is_],
                    bot_grid[segs_r][is_ + 1],
                    top_grid[segs_r][is_ + 1],
                ))
            )

        _assign_mat(faces_slope, mat_roof)
        _assign_mat(faces_trim, mat_trim)

    # Ridge cap timber beam
    if add_ridge_cap:
        cap_z = z_eave + peak_h + thickness * 0.85 - sag * 0.35
        if ridge_along == "Y":
            add_box(bm, (cx, cy, cap_z), (0.20, total_y + 0.08, 0.18), mat_idx=mat_trim)
        else:
            add_box(bm, (cx, cy, cap_z), (total_x + 0.08, 0.20, 0.18), mat_idx=mat_trim)


def add_timber_story(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    z0: float,
    z1: float,
    wx: float,
    dy: float,
    flare_x: float = 0.10,
    flare_y: float = 0.10,
    mat_wall: int = MAT_INDEX["plaster"],
    mat_beam: int = MAT_INDEX["aged_oak"],
    beam_t: float = 0.13,
    beam_d: float = 0.055,
    stud_panels_x: int = 2,
    stud_panels_y: int = 2,
    add_diagonal_braces: bool = True,
) -> None:
    """Create a tapered plaster story framed by 3D protruding aged oak timber posts & braces."""
    hx = 0.5 * wx
    hy = 0.5 * dy
    add_tapered_prism(
        bm,
        cx - hx,
        cx + hx,
        cy - hy,
        cy + hy,
        z0,
        z1,
        flare_x=flare_x,
        flare_y=flare_y,
        mat_idx=mat_wall,
    )

    top_hx = hx + flare_x
    top_hy = hy + flare_y
    mid_hx = hx + 0.5 * flare_x
    mid_hy = hy + 0.5 * flare_y
    h = z1 - z0
    mid_z = 0.5 * (z0 + z1)

    # Tilt angle of flared corner/stud posts
    tilt_x = math.atan2(flare_x, h)
    tilt_y = math.atan2(flare_y, h)
    post_len_x = math.hypot(h, flare_x)
    post_len_y = math.hypot(h, flare_y)

    # Corner posts
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(
                bm,
                (cx + sx * mid_hx, cy + sy * mid_hy, mid_z),
                (beam_t, beam_t, max(post_len_x, post_len_y) + 0.04),
                mat_idx=mat_beam,
                rot_euler=(-sy * tilt_y, sx * tilt_x, 0.0),
            )

    # Horizontal top & bottom timber beams
    for z_lvl, fx, fy in ((z0 + 0.5 * beam_t, hx, hy), (z1 - 0.5 * beam_t, top_hx, top_hy)):
        for sy in (-1, 1):
            add_box(bm, (cx, cy + sy * (fy + 0.5 * beam_d - 0.01), z_lvl), (2.0 * fx + beam_t, beam_t, beam_t), mat_idx=mat_beam)
        for sx in (-1, 1):
            add_box(bm, (cx + sx * (fx + 0.5 * beam_d - 0.01), cy, z_lvl), (beam_t, 2.0 * fy + beam_t, beam_t), mat_idx=mat_beam)

    # Intermediate vertical studs on X-facing and Y-facing walls
    if stud_panels_x > 1:
        for i in range(1, stud_panels_x):
            frac = -1.0 + 2.0 * (i / stud_panels_x)
            for sy in (-1, 1):
                add_box(
                    bm,
                    (cx + frac * mid_hx, cy + sy * (mid_hy + 0.5 * beam_d), mid_z),
                    (beam_t * 0.85, beam_t * 0.8, post_len_y),
                    mat_idx=mat_beam,
                    rot_euler=(-sy * tilt_y, 0.0, 0.0),
                )
    if stud_panels_y > 1:
        for i in range(1, stud_panels_y):
            frac = -1.0 + 2.0 * (i / stud_panels_y)
            for sx in (-1, 1):
                add_box(
                    bm,
                    (cx + sx * (mid_hx + 0.5 * beam_d), cy + frac * mid_hy, mid_z),
                    (beam_t * 0.8, beam_t * 0.85, post_len_x),
                    mat_idx=mat_beam,
                    rot_euler=(0.0, sx * tilt_x, 0.0),
                )

    # Subtle diagonal corner braces in upper half of bays
    if add_diagonal_braces and h >= 1.8:
        brace_h = min(0.85, h * 0.40)
        brace_len = math.hypot(brace_h, brace_h)
        for sx in (-1, 1):
            for sy in (-1, 1):
                add_box(
                    bm,
                    (cx + sx * (top_hx - brace_h * 0.55), cy + sy * (mid_hy + 0.5 * beam_d), z1 - brace_h * 0.55),
                    (beam_t * 0.72, beam_t * 0.72, brace_len),
                    mat_idx=mat_beam,
                    rot_euler=(-sy * tilt_y, sx * math.radians(45.0), 0.0),
                )
                add_box(
                    bm,
                    (cx + sx * (mid_hx + 0.5 * beam_d), cy + sy * (top_hy - brace_h * 0.55), z1 - brace_h * 0.55),
                    (beam_t * 0.72, beam_t * 0.72, brace_len),
                    mat_idx=mat_beam,
                    rot_euler=(-sy * math.radians(45.0), sx * tilt_x, 0.0),
                )


def _facing_rot_z(facing: str) -> float:
    """Return Z rotation in Blender so local +Y outward normal points along `facing`.

    Note: In Blender -> Godot glTF export (`export_yup=True`), Blender +Y maps to Godot -Z (FRONT).
    """
    return {
        "FRONT": 0.0,            # +Y in Blender -> -Z in Godot
        "BACK": math.pi,         # -Y in Blender -> +Z in Godot
        "RIGHT": -0.5 * math.pi, # +X in Blender -> +X in Godot
        "LEFT": 0.5 * math.pi,   # -X in Blender -> -X in Godot
    }[facing]


def add_door_assembly(
    bm: bmesh.types.BMesh,
    wall_pos: Tuple[float, float, float],
    facing: str = "FRONT",
    door_w: float = 1.40,
    door_h: float = 2.20,
    add_step: bool = True,
    add_porch_hood: bool = False,
    roof_mat: int = MAT_INDEX["terracotta"],
) -> None:
    """Create a standardized 2.20m x 1.40m fairytale timber door assembly protruding cleanly on the wall."""
    rot_z = _facing_rot_z(facing)
    rot_m = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()
    trans_m = Matrix.Translation(Vector(wall_pos))
    base_m = trans_m @ rot_m

    parts: List[bmesh.types.BMVert] = []

    def local_box(c, s, mat_idx, rot=(0.0, 0.0, 0.0)):
        faces = add_box(bm, c, s, mat_idx=mat_idx, rot_euler=rot)
        vs = list({v for f in faces for v in f.verts})
        _apply_xform(vs, base_m)
        parts.extend(vs)

    frame_t = 0.14
    # Door recessed slab (slightly proud of wall so it never z-fights)
    local_box((0.0, 0.06, 0.5 * door_h), (door_w, 0.08, door_h), MAT_INDEX["honey_pine"])
    # Plank rib trim
    for px in (-0.42, 0.0, 0.42):
        local_box((px, 0.105, 0.5 * door_h), (0.04, 0.025, door_h - 0.12), MAT_INDEX["aged_oak"])
    # Cross hinges & brass handle
    for hz in (0.45, 1.75):
        local_box((-0.42, 0.11, hz), (0.50, 0.025, 0.06), MAT_INDEX["ink_dark"])
    local_box((0.46, 0.13, 1.02), (0.10, 0.08, 0.12), MAT_INDEX["brass"])

    # Outer timber frame jambs + heavy lintel (bottom flush at z=0.0)
    local_box((-0.5 * door_w - 0.5 * frame_t, 0.10, 0.5 * (door_h + 0.04)), (frame_t, 0.18, door_h + 0.04), MAT_INDEX["aged_oak"])
    local_box((0.5 * door_w + 0.5 * frame_t, 0.10, 0.5 * (door_h + 0.04)), (frame_t, 0.18, door_h + 0.04), MAT_INDEX["aged_oak"])
    local_box((0.0, 0.11, door_h + 0.5 * frame_t), (door_w + 2.0 * frame_t + 0.12, 0.22, frame_t + 0.04), MAT_INDEX["aged_oak"])

    if add_step:
        local_box((0.0, 0.26, 0.09), (door_w + 0.55, 0.48, 0.18), MAT_INDEX["sandstone"])

    if add_porch_hood:
        # Timber brackets & sloped mini-awning hood
        for sx in (-0.75, 0.75):
            local_box((sx, 0.42, door_h + 0.04), (0.11, 0.72, 0.11), MAT_INDEX["aged_oak"])
            local_box((sx, 0.30, door_h - 0.22), (0.09, 0.55, 0.09), MAT_INDEX["aged_oak"], rot=(math.radians(42), 0.0, 0.0))
        local_box((0.0, 0.46, door_h + 0.24), (door_w + 0.85, 0.92, 0.12), roof_mat, rot=(math.radians(-22), 0.0, 0.0))


def add_window_assembly(
    bm: bmesh.types.BMesh,
    wall_pos: Tuple[float, float, float],
    facing: str = "FRONT",
    win_w: float = 1.05,
    win_h: float = 1.15,
    warm_lit: bool = True,
    with_shutters: bool = True,
    with_flowerbox: bool = False,
) -> None:
    """Create a storybook framed mullioned window with optional shutters and flower planter."""
    rot_z = _facing_rot_z(facing)
    base_m = Matrix.Translation(Vector(wall_pos)) @ Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()

    def local_box(c, s, mat_idx, rot=(0.0, 0.0, 0.0)):
        faces = add_box(bm, c, s, mat_idx=mat_idx, rot_euler=rot)
        vs = list({v for f in faces for v in f.verts})
        _apply_xform(vs, base_m)

    glass_mat = MAT_INDEX["window_warm"] if warm_lit else MAT_INDEX["window_dark"]
    # Glass
    local_box((0.0, 0.05, 0.0), (win_w, 0.06, win_h), glass_mat)
    # Cross mullions
    local_box((0.0, 0.085, 0.0), (0.05, 0.04, win_h), MAT_INDEX["aged_oak"])
    local_box((0.0, 0.085, 0.0), (win_w, 0.04, 0.05), MAT_INDEX["aged_oak"])
    # Frame
    ft = 0.09
    local_box((-0.5 * win_w - 0.5 * ft, 0.08, 0.0), (ft, 0.14, win_h + 2 * ft), MAT_INDEX["aged_oak"])
    local_box((0.5 * win_w + 0.5 * ft, 0.08, 0.0), (ft, 0.14, win_h + 2 * ft), MAT_INDEX["aged_oak"])
    local_box((0.0, 0.08, 0.5 * win_h + 0.5 * ft), (win_w + 2 * ft, 0.15, ft), MAT_INDEX["aged_oak"])
    # Stone sill
    local_box((0.0, 0.12, -0.5 * win_h - 0.06), (win_w + 0.30, 0.22, 0.12), MAT_INDEX["sandstone"])

    if with_shutters:
        sw = 0.34
        for sx in (-1, 1):
            local_box((sx * (0.5 * win_w + ft + 0.5 * sw + 0.02), 0.10, 0.0), (sw, 0.06, win_h), MAT_INDEX["honey_pine"])

    if with_flowerbox:
        local_box((0.0, 0.22, -0.5 * win_h - 0.02), (win_w + 0.18, 0.24, 0.18), MAT_INDEX["honey_pine"])
        local_box((0.0, 0.22, -0.5 * win_h + 0.08), (win_w + 0.06, 0.18, 0.10), MAT_INDEX["meadow_grass"])
        for fx, fmat in ((-0.28, MAT_INDEX["flower_red"]), (0.0, MAT_INDEX["flower_gold"]), (0.28, MAT_INDEX["flower_red"])):
            faces = add_icosphere_blob(bm, (fx, 0.24, -0.5 * win_h + 0.15), (0.09, 0.09, 0.08), subdivisions=1, mat_idx=fmat)
            _apply_xform(list({v for f in faces for v in f.verts}), base_m)


def add_chimney(
    bm: bmesh.types.BMesh,
    center_xy: Tuple[float, float],
    z_base: float,
    z_top: float,
    width: float = 0.85,
    depth: float = 0.85,
) -> None:
    """Create a tapered sandstone chimney with stepped crown and flue cap."""
    x, y = center_xy
    add_tapered_prism(
        bm,
        x - 0.5 * width,
        x + 0.5 * width,
        y - 0.5 * depth,
        y + 0.5 * depth,
        z_base,
        z_top - 0.25,
        flare_x=-0.08,
        flare_y=-0.08,
        mat_idx=MAT_INDEX["sandstone"],
    )
    add_box(bm, (x, y, z_top - 0.16), (width + 0.14, depth + 0.14, 0.18), mat_idx=MAT_INDEX["cobble"])
    add_box(bm, (x, y, z_top - 0.04), (width * 0.52, depth * 0.52, 0.08), mat_idx=MAT_INDEX["ink_dark"])


def bake_smooth_outline_normals(mesh: bpy.types.Mesh) -> None:
    """Bake area-weighted smoothed normals into active FLOAT_COLOR attribute `OutlineNormal`.

    Transformed to Godot Y-up local coordinates (nx, nz, -ny) and packed to [0, 1]
    so jrpg_outline.gdshader can expand vertices cleanly across hard edges without cracks.
    """
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.faces.ensure_lookup_table()

    # Accumulate area-weighted face normals keyed by quantized spatial vertex position
    pos_normals: Dict[Tuple[float, float, float], Vector] = {}
    for f in bm.faces:
        area = max(1e-6, f.calc_area())
        wn = f.normal * area
        for v in f.verts:
            key = (round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4))
            if key in pos_normals:
                pos_normals[key] += wn
            else:
                pos_normals[key] = wn.copy()

    for key, vec in pos_normals.items():
        if vec.length > 1e-6:
            vec.normalize()
        else:
            vec = Vector((0.0, 0.0, 1.0))
        pos_normals[key] = vec

    bm.free()

    # Remove existing attribute if present
    while len(mesh.color_attributes) > 0:
        mesh.color_attributes.remove(mesh.color_attributes[0])

    ca = mesh.color_attributes.new(name="OutlineNormal", type="FLOAT_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = ca
    mesh.color_attributes.render_color_index = 0

    verts = mesh.vertices
    for poly in mesh.polygons:
        for loop_idx in poly.loop_indices:
            v = verts[mesh.loops[loop_idx].vertex_index]
            key = (round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4))
            bn = pos_normals.get(key, Vector((0.0, 0.0, 1.0)))
            # Blender (x, y, z) -> Godot (x, z, -y)
            gx, gy, gz = bn.x, bn.z, -bn.y
            ca.data[loop_idx].color = (
                max(0.0, min(1.0, gx * 0.5 + 0.5)),
                max(0.0, min(1.0, gy * 0.5 + 0.5)),
                max(0.0, min(1.0, gz * 0.5 + 0.5)),
                1.0,
            )


def _clean_and_triangulate(obj: bpy.types.Object) -> int:
    """Clean doubles, fix outward normals, and triangulate mesh. Returns triangle count."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0003)
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.normal_update()
    bm.to_mesh(obj.data)
    tri_count = len(bm.faces)
    bm.free()
    obj.data.update()
    return tri_count


def finalize_and_export(
    objects: Sequence[bpy.types.Object],
    out_glb_path: str,
    out_tex_path: str,
    tex_size: int = 1024,
    emissive_mat_names: Optional[Sequence[str]] = None,
    ground_align: bool = True,
) -> Dict[str, object]:
    """Triangulate, align origin to bottom-center Y=0, Smart UV, bake AO+palette PNG, pack, bake smooth normals, and export .glb."""
    t0 = time.time()
    os.makedirs(os.path.dirname(out_glb_path), exist_ok=True)
    os.makedirs(os.path.dirname(out_tex_path), exist_ok=True)

    # 1. Clean & triangulate every object
    total_tris = 0
    for obj in objects:
        total_tris += _clean_and_triangulate(obj)

    # 2. Ground align combined bounding box (min Z -> 0.0, center XY -> 0.0 if root)
    if ground_align:
        world_pts = []
        for obj in objects:
            mw = obj.matrix_world
            for v in obj.data.vertices:
                world_pts.append(mw @ v.co)
        min_x = min(p.x for p in world_pts)
        max_x = max(p.x for p in world_pts)
        min_y = min(p.y for p in world_pts)
        max_y = max(p.y for p in world_pts)
        min_z = min(p.z for p in world_pts)
        shift = Vector((-0.5 * (min_x + max_x), -0.5 * (min_y + max_y), -min_z))
        # Bake shift into root mesh vertices so root origin stays cleanly at (0, 0, 0)
        for obj in objects:
            if obj.parent is None:
                for v in obj.data.vertices:
                    v.co += shift
                obj.data.update()
            else:
                obj.location += shift

    bpy.context.view_layer.update()

    # 3. Smart UV Project across all objects together so islands never overlap
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        if not obj.data.uv_layers:
            obj.data.uv_layers.new(name="UVMap")
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(
        angle_limit=math.radians(66.0),
        margin_method="SCALED",
        island_margin=0.025,
        area_weight=0.0,
        correct_aspect=True,
        scale_to_bounds=False,
    )
    bpy.ops.object.mode_set(mode="OBJECT")

    # 4. Prepare bake image and procedural palette materials
    img_name = os.path.splitext(os.path.basename(out_tex_path))[0]
    bake_img = bpy.data.images.new(name=img_name, width=tex_size, height=tex_size, alpha=False)
    bake_img.colorspace_settings.name = "sRGB"

    bake_mats = create_bake_materials(bake_img)
    emissive_indices = {MAT_INDEX[n] for n in (emissive_mat_names or []) if n in MAT_INDEX}

    # Preserve original material index per face before swapping to bake materials
    orig_mat_indices_per_obj: Dict[str, List[int]] = {}
    for obj in objects:
        orig_indices = [p.material_index for p in obj.data.polygons]
        orig_mat_indices_per_obj[obj.name] = orig_indices
        obj.data.materials.clear()
        for m in bake_mats:
            obj.data.materials.append(m)
        for p_idx, poly in enumerate(obj.data.polygons):
            poly.material_index = orig_indices[p_idx]
        obj.data.update()

    # 5. Cycles EMIT + AO bake
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = False

    for idx, obj in enumerate(objects):
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.bake(type="EMIT", margin=6, use_clear=(idx == 0))

    # Replace pure black unbaked UV gutter pixels with warm midtone to prevent dark mip bleeding
    import numpy as np
    px = np.array(bake_img.pixels[:], dtype=np.float32).reshape(-1, 4)
    blank = (px[:, 0] < 0.004) & (px[:, 1] < 0.004) & (px[:, 2] < 0.004)
    if np.any(blank):
        px[blank, 0] = 0.56
        px[blank, 1] = 0.50
        px[blank, 2] = 0.43
        px[blank, 3] = 1.0
        bake_img.pixels.foreach_set(px.ravel())

    # Save baked PNG to disk and reload/pack to guarantee valid PNG bytes inside GLB
    bake_img.filepath_raw = out_tex_path
    bake_img.file_format = "PNG"
    bake_img.save()
    bake_img.pack()

    # 6. Replace materials with unified Godot PBR stylized material (+ optional emissive lantern slot)
    final_main_mat = make_final_stylized_material(f"{img_name}_Mat", bake_img, emissive=False)
    final_emit_mat = (
        make_final_stylized_material(f"{img_name}_EmitMat", bake_img, emissive=True, emission_strength=1.25)
        if emissive_indices
        else None
    )

    for obj in objects:
        orig_indices = orig_mat_indices_per_obj[obj.name]
        obj.data.materials.clear()
        obj.data.materials.append(final_main_mat)
        if final_emit_mat is not None:
            obj.data.materials.append(final_emit_mat)
        for p_idx, poly in enumerate(obj.data.polygons):
            if final_emit_mat is not None and orig_indices[p_idx] in emissive_indices:
                poly.material_index = 1
            else:
                poly.material_index = 0
        obj.data.update()

    # 7. Bake smooth outline normals into Color Attribute `OutlineNormal`
    for obj in objects:
        bake_smooth_outline_normals(obj.data)

    # 8. Measure final world bounding dimensions (in Godot meters)
    bpy.context.view_layer.update()
    world_pts = [obj.matrix_world @ v.co for obj in objects for v in obj.data.vertices]
    width_x = max(p.x for p in world_pts) - min(p.x for p in world_pts)
    depth_y = max(p.y for p in world_pts) - min(p.y for p in world_pts)
    height_z = max(p.z for p in world_pts) - min(p.z for p in world_pts)
    min_z_final = min(p.z for p in world_pts)

    # 9. Export self-contained binary GLB
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]

    bpy.ops.export_scene.gltf(
        filepath=out_glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="ACTIVE",
        export_extras=False,
    )

    return {
        "file": os.path.basename(out_glb_path),
        "tris": total_tris,
        "verts": sum(len(o.data.vertices) for o in objects),
        "width_m": round(width_x, 3),
        "depth_m": round(depth_y, 3),
        "height_m": round(height_z, 3),
        "min_y_godot": round(min_z_final, 4),
        "tex_size": tex_size,
        "elapsed_sec": round(time.time() - t0, 2),
    }
