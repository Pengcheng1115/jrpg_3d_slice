"""Generate all 6 stylized Windbell Hamlet buildings to godot_project/assets/models/env/."""

from __future__ import annotations

import math
import os
from typing import Dict, List, Tuple

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

from .mesh_utils import (
    _apply_xform,
    _assign_mat,
    add_box,
    add_chimney,
    add_cylinder_prism,
    add_door_assembly,
    add_gable_roof,
    add_gable_wall_wedge,
    add_icosphere_blob,
    add_tapered_prism,
    add_timber_story,
    add_window_assembly,
    finalize_and_export,
    reset_scene,
)
from .palette_and_tex import MAT_INDEX


def _add_plinth(bm: bmesh.types.BMesh, wx: float, dy: float, h: float, flare_x: float = -0.04, flare_y: float = -0.04) -> None:
    """Grounded sandstone plinth with slight upward batter and stone sill cap."""
    hx = 0.5 * wx
    hy = 0.5 * dy
    add_tapered_prism(bm, -hx, hx, -hy, hy, 0.0, h, flare_x=flare_x, flare_y=flare_y, mat_idx=MAT_INDEX["sandstone"])
    # Upper stone water-table ledge
    add_box(bm, (0.0, 0.0, h - 0.04), (wx + 2 * flare_x + 0.12, dy + 2 * flare_y + 0.12, 0.09), mat_idx=MAT_INDEX["cobble"])


def _add_corbel_row(bm: bmesh.types.BMesh, xs: List[float], y_pos: float, z_top: float, depth: float = 0.35) -> None:
    for x in xs:
        add_box(bm, (x, y_pos, z_top - 0.14), (0.14, depth, 0.28), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(math.radians(22), 0.0, 0.0))


def _add_dormer(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    z_base: float,
    width: float = 1.15,
    depth: float = 1.25,
    wall_h: float = 0.85,
    peak_h: float = 0.65,
    roof_mat: int = MAT_INDEX["terracotta"],
) -> None:
    """Front-facing (+Y_blender) pitched attic dormer window."""
    add_timber_story(
        bm,
        cx,
        cy,
        z_base,
        z_base + wall_h,
        width,
        depth,
        flare_x=0.03,
        flare_y=0.02,
        stud_panels_x=1,
        stud_panels_y=1,
        add_diagonal_braces=False,
    )
    add_gable_wall_wedge(bm, cx, cy, z_base + wall_h, width + 0.06, depth + 0.04, peak_h, ridge_along="Y", mat_idx=MAT_INDEX["plaster"])
    add_gable_roof(
        bm,
        cx,
        cy,
        z_base + wall_h - 0.05,
        width + 0.06,
        depth + 0.06,
        peak_h + 0.05,
        overhang_x=0.18,
        overhang_y=0.22,
        ridge_along="Y",
        thickness=0.10,
        sag=0.0,
        eave_kick=0.03,
        mat_roof=roof_mat,
        mat_trim=MAT_INDEX["aged_oak"],
    )
    add_window_assembly(
        bm,
        (cx, cy + 0.5 * depth + 0.02, z_base + 0.45 * wall_h),
        facing="FRONT",
        win_w=0.62,
        win_h=0.62,
        warm_lit=True,
        with_shutters=False,
    )


def _add_mini_barrel(bm: bmesh.types.BMesh, cx: float, cy: float, z0: float, r: float = 0.28, h: float = 0.72) -> None:
    add_cylinder_prism(bm, (cx, cy, z0), r * 0.88, r, 0.5 * h, segments=10, mat_idx=MAT_INDEX["honey_pine"])
    add_cylinder_prism(bm, (cx, cy, z0 + 0.5 * h), r, r * 0.88, 0.5 * h, segments=10, mat_idx=MAT_INDEX["honey_pine"])
    for hz in (0.14 * h, 0.84 * h):
        add_cylinder_prism(bm, (cx, cy, z0 + hz), r * 0.96, r * 0.96, 0.06, segments=10, mat_idx=MAT_INDEX["ink_dark"])


def _add_mini_crate(bm: bmesh.types.BMesh, cx: float, cy: float, z0: float, size: float = 0.56, rot_z: float = 0.0) -> None:
    add_box(bm, (cx, cy, z0 + 0.5 * size), (size, size, size), mat_idx=MAT_INDEX["honey_pine"], rot_euler=(0.0, 0.0, rot_z))
    # Corner trim ribs
    add_box(bm, (cx, cy, z0 + size - 0.04), (size + 0.04, size + 0.04, 0.07), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(0.0, 0.0, rot_z))
    add_box(bm, (cx, cy, z0 + 0.04), (size + 0.04, size + 0.04, 0.07), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(0.0, 0.0, rot_z))


def _add_rafter_tails(bm: bmesh.types.BMesh, xs: List[float], y_pos: float, z_pos: float, tilt_x: float = 0.55) -> None:
    for x in xs:
        add_box(bm, (x, y_pos, z_pos), (0.09, 0.34, 0.11), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(tilt_x, 0.0, 0.0))


def _add_stone_quoins(bm: bmesh.types.BMesh, cx: float, cy: float, z0: float, z1: float, wx: float, dy: float, rows: int = 4) -> None:
    """Alternating sandstone corner quoin blocks for FF9 masonry character."""
    hx = 0.5 * wx
    hy = 0.5 * dy
    dz = (z1 - z0) / rows
    for r in range(rows):
        zc = z0 + (r + 0.5) * dz
        w_x = 0.42 if (r % 2 == 0) else 0.26
        w_y = 0.26 if (r % 2 == 0) else 0.42
        for sx in (-1, 1):
            for sy in (-1, 1):
                add_box(bm, (cx + sx * (hx - 0.10), cy + sy * (hy - 0.10), zc), (w_x, w_y, dz * 0.86), mat_idx=MAT_INDEX["sandstone"])


def _add_ridge_tiles(bm: bmesh.types.BMesh, cx: float, cy: float, z_top: float, length: float, ridge_along: str = "X", mat_idx: int = MAT_INDEX["terracotta"]) -> None:
    """3D overlapping ridge cap tiles along the roof crest."""
    count = max(4, int(length / 0.62))
    step = length / count
    for i in range(count):
        t = -0.5 * length + (i + 0.5) * step
        pos = (cx + t, cy, z_top) if ridge_along == "X" else (cx, cy + t, z_top)
        rot = (0.0, math.radians(4), 0.0) if ridge_along == "X" else (math.radians(4), 0.0, 0.0)
        size = (step * 0.88, 0.26, 0.14) if ridge_along == "X" else (0.26, step * 0.88, 0.14)
        add_box(bm, pos, size, mat_idx=mat_idx, rot_euler=rot)


def _add_flour_sack(bm: bmesh.types.BMesh, cx: float, cy: float, z0: float, scale: float = 1.0) -> None:
    add_icosphere_blob(bm, (cx, cy, z0 + 0.24 * scale), (0.20 * scale, 0.16 * scale, 0.24 * scale), subdivisions=1, mat_idx=MAT_INDEX["sail_cloth"])
    add_cylinder_prism(bm, (cx, cy, z0 + 0.44 * scale), 0.09 * scale, 0.12 * scale, 0.10 * scale, segments=7, mat_idx=MAT_INDEX["sail_cloth"])


def _create_mesh_obj(name: str, bm: bmesh.types.BMesh) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# 1. bld_01_inn.glb  (Double-story Morning Breeze Inn & Tavern, Terracotta ~6.8m)
# ---------------------------------------------------------------------------
def build_bld_01_inn(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Ground plinth & first story
    _add_plinth(bm, 7.6, 5.8, 0.72)
    add_timber_story(bm, 0.0, 0.0, 0.72, 3.05, 7.4, 5.6, flare_x=0.10, flare_y=0.10, stud_panels_x=3, stud_panels_y=2)

    # Cantilevered 2nd story on oak corbels
    _add_corbel_row(bm, [-3.0, -1.5, 0.0, 1.5, 3.0], 2.95, 3.08, depth=0.45)
    _add_corbel_row(bm, [-3.0, -1.5, 0.0, 1.5, 3.0], -2.95, 3.08, depth=0.45)
    add_timber_story(bm, 0.0, 0.0, 3.05, 4.90, 8.0, 6.2, flare_x=0.14, flare_y=0.14, stud_panels_x=3, stud_panels_y=2)

    # Gable walls & terracotta roof (total peak = 6.80m)
    add_gable_wall_wedge(bm, 0.0, 0.0, 4.90, 8.28, 6.48, 1.78, ridge_along="X", mat_idx=MAT_INDEX["plaster"])
    add_gable_roof(
        bm,
        0.0,
        0.0,
        4.85,
        8.28,
        6.48,
        1.78,
        overhang_x=0.48,
        overhang_y=0.52,
        ridge_along="X",
        thickness=0.16,
        sag=0.06,
        eave_kick=0.08,
        mat_roof=MAT_INDEX["terracotta"],
    )
    _add_rafter_tails(bm, [-3.6, -2.4, -1.2, 0.0, 1.2, 2.4, 3.6], 3.55, 4.86, tilt_x=math.radians(-26))
    _add_rafter_tails(bm, [-3.6, -2.4, -1.2, 0.0, 1.2, 2.4, 3.6], -3.55, 4.86, tilt_x=math.radians(26))

    # Front dormer & side chimney
    _add_dormer(bm, -1.6, 2.55, 5.25, width=1.30, depth=1.55, wall_h=0.92, peak_h=0.65, roof_mat=MAT_INDEX["terracotta"])
    add_chimney(bm, (-2.85, -1.60), 4.70, 6.75, width=0.88, depth=0.88)

    # Front standardized door (2.20m x 1.40m) with porch canopy + hanging tavern sign
    add_door_assembly(bm, (0.0, 2.90, 0.0), facing="FRONT", door_w=1.40, door_h=2.20, add_step=True, add_porch_hood=True, roof_mat=MAT_INDEX["terracotta"])

    # Hanging tavern sign arm & plaque on front-right
    add_box(bm, (1.55, 3.35, 2.55), (0.10, 0.85, 0.10), mat_idx=MAT_INDEX["aged_oak"])
    add_box(bm, (1.55, 3.62, 2.15), (0.06, 0.65, 0.52), mat_idx=MAT_INDEX["honey_pine"])
    add_box(bm, (1.55, 3.62, 2.44), (0.08, 0.12, 0.12), mat_idx=MAT_INDEX["brass"])

    # Second-floor front wooden balcony with posts & baluster railing
    bal_w, bal_d, bal_y = 3.80, 1.25, 3.72
    add_box(bm, (0.0, bal_y, 3.06), (bal_w, bal_d, 0.14), mat_idx=MAT_INDEX["aged_oak"])
    # Support posts to ground
    for px in (-1.70, 1.70):
        add_box(bm, (px, bal_y + 0.45, 1.50), (0.16, 0.16, 3.00), mat_idx=MAT_INDEX["aged_oak"])
        add_box(bm, (px, bal_y + 0.45, 0.14), (0.28, 0.28, 0.28), mat_idx=MAT_INDEX["sandstone"])
        add_box(bm, (px, bal_y + 0.45, 3.56), (0.13, 0.13, 0.94), mat_idx=MAT_INDEX["aged_oak"])
    # Balcony front & side top rails + pickets
    add_box(bm, (0.0, bal_y + 0.52, 3.98), (bal_w, 0.12, 0.10), mat_idx=MAT_INDEX["aged_oak"])
    for sx in (-1.82, 1.82):
        add_box(bm, (sx, bal_y, 3.98), (0.12, bal_d, 0.10), mat_idx=MAT_INDEX["aged_oak"])
    for bx in [-1.45 + i * 0.48 for i in range(7)]:
        add_box(bm, (bx, bal_y + 0.52, 3.55), (0.07, 0.07, 0.78), mat_idx=MAT_INDEX["honey_pine"])

    # Windows on ground & 2nd story
    add_window_assembly(bm, (-2.25, 2.90, 1.85), facing="FRONT", warm_lit=True, with_shutters=True, with_flowerbox=True)
    add_window_assembly(bm, (2.25, 2.90, 1.85), facing="FRONT", warm_lit=True, with_shutters=True)
    add_window_assembly(bm, (0.0, 3.24, 4.02), facing="FRONT", win_w=1.20, win_h=1.10, warm_lit=True, with_shutters=True)
    add_window_assembly(bm, (2.45, 3.24, 4.02), facing="FRONT", win_w=0.95, win_h=1.00, warm_lit=True, with_shutters=False)
    for f_name, wx, wy in (("RIGHT", 3.90, 0.0), ("LEFT", -3.90, 0.0), ("BACK", 0.0, -2.90)):
        add_window_assembly(bm, (wx, wy, 1.90), facing=f_name, warm_lit=False, with_shutters=True)
    add_window_assembly(bm, (0.0, -3.24, 4.00), facing="BACK", warm_lit=True, with_shutters=True)

    # Tavern outdoor barrels & crate cluster beside porch
    _add_mini_barrel(bm, -2.45, 3.45, 0.0)
    _add_mini_barrel(bm, -3.05, 3.30, 0.0)
    _add_mini_crate(bm, 2.55, 3.42, 0.0, size=0.62, rot_z=0.18)

    obj = _create_mesh_obj("bld_01_inn", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "bld_01_inn.glb"),
        os.path.join(tex_dir, "bld_01_inn.png"),
        tex_size=1024,
        emissive_mat_names=["window_warm"],
    )


# ---------------------------------------------------------------------------
# 2. bld_02_blacksmith.glb  (Blacksmith Forge + Stone Chimney + Anvil Shed, Slate ~5.2m)
# ---------------------------------------------------------------------------
def build_bld_02_blacksmith(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Main workshop offset slightly +X so left anvil shed + hearth fit symmetrically around center
    mx = 0.85
    _add_plinth(bm, 5.4, 5.0, 0.78)
    # Shift plinth center by +0.85 along X -> build directly centered at (mx, 0)
    bm.clear()
    add_tapered_prism(bm, mx - 2.7, mx + 2.7, -2.5, 2.5, 0.0, 0.78, flare_x=-0.04, flare_y=-0.04, mat_idx=MAT_INDEX["sandstone"])
    add_timber_story(bm, mx, 0.0, 0.78, 3.05, 5.2, 4.8, flare_x=0.10, flare_y=0.10, stud_panels_x=2, stud_panels_y=2)
    add_gable_wall_wedge(bm, mx, 0.0, 3.05, 5.40, 5.00, 1.90, ridge_along="X", mat_idx=MAT_INDEX["plaster"])
    add_gable_roof(
        bm,
        mx,
        0.0,
        3.00,
        5.40,
        5.00,
        1.90,
        overhang_x=0.45,
        overhang_y=0.48,
        ridge_along="X",
        thickness=0.16,
        sag=0.06,
        eave_kick=0.08,
        mat_roof=MAT_INDEX["slate_roof"],
    )
    _add_rafter_tails(bm, [mx - 2.2, mx - 1.1, mx, mx + 1.1, mx + 2.2], 2.78, 3.02, tilt_x=math.radians(-24))
    _add_rafter_tails(bm, [mx - 2.2, mx - 1.1, mx, mx + 1.1, mx + 2.2], -2.78, 3.02, tilt_x=math.radians(24))

    # Front door (2.20m x 1.40m) + windows
    add_door_assembly(bm, (mx + 0.85, 2.48, 0.0), facing="FRONT", door_w=1.40, door_h=2.20, add_step=True, add_porch_hood=True, roof_mat=MAT_INDEX["slate_roof"])
    add_window_assembly(bm, (mx - 1.25, 2.48, 1.85), facing="FRONT", win_w=1.0, win_h=1.0, warm_lit=True, with_shutters=True)
    add_window_assembly(bm, (mx + 2.70, 0.0, 1.85), facing="RIGHT", win_w=1.0, win_h=1.0, warm_lit=False, with_shutters=True)
    add_window_assembly(bm, (mx, -2.48, 1.85), facing="BACK", win_w=1.1, win_h=1.0, warm_lit=False, with_shutters=True)

    # Massive Stone Forge Hearth & Tall Chimney on left side (-X)
    fx, fy = -2.45, -0.55
    add_tapered_prism(bm, fx - 0.95, fx + 0.95, fy - 0.95, fy + 0.95, 0.0, 1.75, flare_x=-0.06, flare_y=-0.06, mat_idx=MAT_INDEX["cobble"])
    _add_stone_quoins(bm, fx, fy, 0.0, 1.75, 1.98, 1.98, rows=5)
    add_box(bm, (fx, fy, 1.78), (2.05, 2.05, 0.14), mat_idx=MAT_INDEX["sandstone"])
    # Open hearth glowing ember pit facing front (+Y)
    add_box(bm, (fx, fy + 0.88, 1.10), (1.10, 0.35, 0.72), mat_idx=MAT_INDEX["ink_dark"])
    add_box(bm, (fx, fy + 0.94, 0.88), (0.88, 0.30, 0.24), mat_idx=MAT_INDEX["ember"])
    # Bellows beside hearth
    add_box(bm, (fx + 1.15, fy + 0.45, 0.62), (0.55, 0.72, 0.42), mat_idx=MAT_INDEX["aged_oak"])
    add_box(bm, (fx + 1.15, fy + 0.45, 0.88), (0.48, 0.65, 0.12), mat_idx=MAT_INDEX["honey_pine"], rot_euler=(math.radians(14), 0.0, 0.0))
    # Tapered chimney shaft rising to 5.20m + dormer & ridge tiles
    add_chimney(bm, (fx, fy), 1.85, 5.20, width=1.15, depth=1.15)
    _add_stone_quoins(bm, mx, 0.0, 0.0, 0.78, 5.46, 5.06, rows=3)
    _add_ridge_tiles(bm, mx, 0.0, 5.05, 6.20, ridge_along="X", mat_idx=MAT_INDEX["slate_roof"])
    _add_dormer(bm, mx - 0.9, 1.95, 3.45, width=1.10, depth=1.35, wall_h=0.82, peak_h=0.58, roof_mat=MAT_INDEX["slate_roof"])

    # Open Lean-To Anvil Shed extending forward on left side
    sx, sy = -2.45, 1.45
    add_box(bm, (sx, sy, 0.08), (2.70, 2.50, 0.16), mat_idx=MAT_INDEX["cobble"])
    for px in (sx - 1.15, sx + 0.85):
        add_box(bm, (px, sy + 1.05, 1.25), (0.16, 0.16, 2.35), mat_idx=MAT_INDEX["aged_oak"])
        add_box(bm, (px, sy + 0.80, 2.02), (0.12, 0.55, 0.12), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(math.radians(42), 0.0, 0.0))
    add_box(bm, (sx - 0.10, sy - 0.10, 2.58), (2.95, 2.85, 0.14), mat_idx=MAT_INDEX["slate_roof"], rot_euler=(math.radians(-16), 0.0, 0.0))
    add_box(bm, (sx - 0.10, sy + 1.25, 2.20), (2.90, 0.14, 0.14), mat_idx=MAT_INDEX["aged_oak"])

    # Forged Steel Anvil on Oak Stump inside shed + hammer on top
    ax, ay = sx - 0.15, sy + 0.25
    add_cylinder_prism(bm, (ax, ay, 0.16), 0.30, 0.26, 0.56, segments=10, mat_idx=MAT_INDEX["aged_oak"])
    add_box(bm, (ax, ay, 0.76), (0.46, 0.26, 0.12), mat_idx=MAT_INDEX["steel"])
    add_box(bm, (ax, ay, 0.92), (0.62, 0.28, 0.22), mat_idx=MAT_INDEX["steel"])
    add_cylinder_prism(bm, (ax + 0.30, ay, 0.96), 0.11, 0.02, 0.38, segments=8, mat_idx=MAT_INDEX["steel"], rot_euler=(0.0, math.radians(90), 0.0))
    add_box(bm, (ax - 0.08, ay + 0.02, 1.07), (0.28, 0.06, 0.06), mat_idx=MAT_INDEX["honey_pine"], rot_euler=(0.0, 0.0, 0.4))
    add_box(bm, (ax + 0.06, ay + 0.07, 1.09), (0.14, 0.18, 0.12), mat_idx=MAT_INDEX["steel"], rot_euler=(0.0, 0.0, 0.4))

    # Weapon & Tool Rack + Steel Ingots + Quench Tub
    add_box(bm, (sx + 0.92, sy + 0.45, 0.95), (0.14, 0.95, 1.55), mat_idx=MAT_INDEX["aged_oak"])
    for wz in (0.65, 1.05, 1.45):
        add_box(bm, (sx + 0.98, sy + 0.45, wz), (0.08, 0.75, 0.07), mat_idx=MAT_INDEX["steel"])
    for ix in range(3):
        add_box(bm, (sx + 0.25 + ix * 0.22, sy + 1.02, 0.24), (0.16, 0.32, 0.12), mat_idx=MAT_INDEX["steel"])
    add_cylinder_prism(bm, (sx - 0.95, sy + 0.60, 0.16), 0.34, 0.38, 0.56, segments=12, mat_idx=MAT_INDEX["honey_pine"])
    add_cylinder_prism(bm, (sx - 0.95, sy + 0.60, 0.64), 0.33, 0.33, 0.04, segments=12, mat_idx=MAT_INDEX["water"])
    _add_mini_crate(bm, mx + 2.35, 2.65, 0.0, size=0.58)
    _add_mini_barrel(bm, mx + 2.45, 1.95, 0.0)

    obj = _create_mesh_obj("bld_02_blacksmith", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "bld_02_blacksmith.glb"),
        os.path.join(tex_dir, "bld_02_blacksmith.png"),
        tex_size=1024,
        emissive_mat_names=["ember", "window_warm"],
    )


# ---------------------------------------------------------------------------
# 3. bld_03_bakery.glb  (Bakery & General Store + Striped Awning + Bread Stall, ~4.8m)
# ---------------------------------------------------------------------------
def build_bld_03_bakery(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    mx = -0.65
    # Main bakery body
    add_tapered_prism(bm, mx - 3.0, mx + 3.0, -2.4, 2.4, 0.0, 0.70, flare_x=-0.04, flare_y=-0.04, mat_idx=MAT_INDEX["sandstone"])
    add_timber_story(bm, mx, 0.0, 0.70, 2.95, 5.8, 4.6, flare_x=0.10, flare_y=0.10, stud_panels_x=3, stud_panels_y=2)
    add_gable_wall_wedge(bm, mx, 0.0, 2.95, 6.00, 4.80, 1.72, ridge_along="X", mat_idx=MAT_INDEX["plaster"])
    add_gable_roof(
        bm,
        mx,
        0.0,
        2.90,
        6.00,
        4.80,
        1.72,
        overhang_x=0.45,
        overhang_y=0.45,
        ridge_along="X",
        thickness=0.16,
        sag=0.05,
        eave_kick=0.08,
        mat_roof=MAT_INDEX["terracotta"],
    )
    add_chimney(bm, (mx - 1.9, -1.35), 2.80, 4.78, width=0.80, depth=0.80)
    _add_stone_quoins(bm, mx, 0.0, 0.0, 0.70, 6.06, 4.86, rows=3)
    _add_ridge_tiles(bm, mx, 0.0, 4.76, 6.80, ridge_along="X", mat_idx=MAT_INDEX["terracotta"])
    _add_rafter_tails(bm, [mx - 2.4, mx - 1.2, mx, mx + 1.2, mx + 2.4], 2.75, 2.92, tilt_x=math.radians(-24))
    _add_rafter_tails(bm, [mx - 2.4, mx - 1.2, mx, mx + 1.2, mx + 2.4], -2.75, 2.92, tilt_x=math.radians(24))
    _add_dormer(bm, mx + 1.2, 1.85, 3.32, width=1.10, depth=1.35, wall_h=0.82, peak_h=0.58, roof_mat=MAT_INDEX["terracotta"])

    # Small side slate-roof annex on +X (echoing concept_02_town.png bottom-right)
    ax = mx + 3.95
    add_tapered_prism(bm, ax - 1.0, ax + 1.0, -1.8, 1.8, 0.0, 0.65, flare_x=-0.03, flare_y=-0.03, mat_idx=MAT_INDEX["sandstone"])
    add_timber_story(bm, ax, 0.0, 0.65, 2.35, 1.9, 3.4, flare_x=0.05, flare_y=0.05, stud_panels_x=1, stud_panels_y=2, add_diagonal_braces=False)
    add_box(bm, (ax + 0.05, 0.0, 2.55), (2.35, 3.95, 0.14), mat_idx=MAT_INDEX["slate_roof"], rot_euler=(0.0, math.radians(18), 0.0))

    # Standardized front door (2.20m x 1.40m) on right part of main wall + large display window
    add_door_assembly(bm, (mx + 1.65, 2.38, 0.0), facing="FRONT", door_w=1.40, door_h=2.20, add_step=True, add_porch_hood=False)
    add_window_assembly(bm, (mx - 1.15, 2.38, 1.78), facing="FRONT", win_w=1.60, win_h=1.10, warm_lit=True, with_shutters=True)
    add_window_assembly(bm, (ax, 1.75, 1.55), facing="FRONT", win_w=0.85, win_h=0.90, warm_lit=True, with_shutters=False)
    add_window_assembly(bm, (mx, -2.38, 1.75), facing="BACK", win_w=1.15, win_h=1.0, warm_lit=False, with_shutters=True)
    add_window_assembly(bm, (mx - 3.00, 0.0, 1.75), facing="LEFT", win_w=1.05, win_h=1.0, warm_lit=False, with_shutters=True)

    # Red-and-Cream Striped Cloth Awning on front-left (-X side of bakery front)
    aw_cx, aw_cy = mx - 1.05, 3.25
    add_box(bm, (aw_cx, aw_cy, 2.48), (3.40, 1.85, 0.10), mat_idx=MAT_INDEX["crimson_stripe"], rot_euler=(math.radians(-22), 0.0, 0.0))
    # Scalloped valance front edge tabs
    for ti in range(9):
        tx = aw_cx - 1.48 + ti * 0.37
        t_mat = MAT_INDEX["flower_red"] if (ti % 2 == 0) else MAT_INDEX["plaster"]
        add_box(bm, (tx, aw_cy + 0.85, 2.10), (0.34, 0.06, 0.24), mat_idx=t_mat)
    # Support timber posts + crossbeam
    add_box(bm, (aw_cx, aw_cy + 0.78, 2.18), (3.30, 0.12, 0.12), mat_idx=MAT_INDEX["aged_oak"])
    for px in (aw_cx - 1.55, aw_cx + 1.55):
        add_box(bm, (px, aw_cy + 0.78, 1.10), (0.13, 0.13, 2.20), mat_idx=MAT_INDEX["aged_oak"])

    # Outdoor Wooden Bread Display Stall & Baskets under the awning
    add_box(bm, (aw_cx, aw_cy + 0.10, 0.45), (2.75, 0.90, 0.90), mat_idx=MAT_INDEX["honey_pine"])
    add_box(bm, (aw_cx, aw_cy + 0.10, 0.92), (2.90, 1.02, 0.08), mat_idx=MAT_INDEX["aged_oak"])
    # Tilted upper shelf + bread baskets & golden loaves
    add_box(bm, (aw_cx, aw_cy - 0.15, 1.24), (2.75, 0.55, 0.07), mat_idx=MAT_INDEX["honey_pine"], rot_euler=(math.radians(-18), 0.0, 0.0))
    for bx in (aw_cx - 0.85, aw_cx, aw_cx + 0.85):
        add_cylinder_prism(bm, (bx, aw_cy + 0.22, 0.96), 0.26, 0.30, 0.18, segments=10, mat_idx=MAT_INDEX["dirt"])
        for lx, ly in ((-0.08, 0.0), (0.09, 0.04), (0.0, -0.07), (0.0, 0.08)):
            add_icosphere_blob(bm, (bx + lx, aw_cy + 0.22 + ly, 1.16), (0.11, 0.08, 0.07), subdivisions=1, mat_idx=MAT_INDEX["flower_gold"])
        add_cylinder_prism(bm, (bx, aw_cy - 0.12, 1.28), 0.20, 0.24, 0.14, segments=8, mat_idx=MAT_INDEX["dirt"])
        add_icosphere_blob(bm, (bx, aw_cy - 0.12, 1.44), (0.14, 0.11, 0.08), subdivisions=1, mat_idx=MAT_INDEX["flower_gold"])

    # Hanging bakery signboard + flour sacks + barrels/crates
    add_box(bm, (mx + 2.45, 2.78, 2.45), (0.09, 0.72, 0.09), mat_idx=MAT_INDEX["aged_oak"])
    add_box(bm, (mx + 2.45, 2.98, 2.08), (0.06, 0.56, 0.44), mat_idx=MAT_INDEX["honey_pine"])
    add_icosphere_blob(bm, (mx + 2.45, 2.98, 2.08), (0.07, 0.16, 0.12), subdivisions=1, mat_idx=MAT_INDEX["flower_gold"])
    _add_flour_sack(bm, mx + 0.55, 2.70, 0.0, scale=1.0)
    _add_flour_sack(bm, mx + 0.90, 2.65, 0.0, scale=0.85)
    _add_mini_barrel(bm, mx - 3.35, 2.25, 0.0)
    _add_mini_crate(bm, ax + 1.35, 1.65, 0.0, size=0.55)

    obj = _create_mesh_obj("bld_03_bakery", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "bld_03_bakery.glb"),
        os.path.join(tex_dir, "bld_03_bakery.png"),
        tex_size=1024,
        emissive_mat_names=["window_warm"],
    )


# ---------------------------------------------------------------------------
# 4. bld_04_mayor_house.glb  (Double-story Mayor's Stone & Timber Manor, Slate ~7.1m)
# ---------------------------------------------------------------------------
def build_bld_04_mayor_house(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Tall sandstone ground base + two-story half-timbered manor
    _add_plinth(bm, 8.6, 6.0, 1.05)
    add_timber_story(bm, 0.0, 0.0, 1.05, 3.15, 8.4, 5.8, flare_x=0.10, flare_y=0.08, stud_panels_x=3, stud_panels_y=2)
    add_timber_story(bm, 0.0, 0.0, 3.15, 4.95, 8.8, 6.2, flare_x=0.14, flare_y=0.12, stud_panels_x=4, stud_panels_y=2)

    # Main steep slate-blue roof (peak reaches ~7.05m)
    add_gable_wall_wedge(bm, 0.0, 0.0, 4.95, 9.08, 6.44, 2.02, ridge_along="X", mat_idx=MAT_INDEX["plaster"])
    add_gable_roof(
        bm,
        0.0,
        0.0,
        4.90,
        9.08,
        6.44,
        2.02,
        overhang_x=0.48,
        overhang_y=0.50,
        ridge_along="X",
        thickness=0.17,
        sag=0.05,
        eave_kick=0.08,
        mat_roof=MAT_INDEX["slate_roof"],
    )
    add_chimney(bm, (2.60, -1.60), 4.70, 7.10, width=0.92, depth=0.92)

    # Center cross-gable front wing & pillared portico (echoing top-right of concept_02_town.png)
    add_timber_story(bm, 0.0, 2.85, 0.85, 3.25, 3.30, 1.75, flare_x=0.06, flare_y=0.04, stud_panels_x=2, stud_panels_y=1)
    add_gable_wall_wedge(bm, 0.0, 2.85, 3.25, 3.42, 1.83, 1.55, ridge_along="Y", mat_idx=MAT_INDEX["plaster"])
    add_gable_roof(
        bm,
        0.0,
        2.85,
        3.20,
        3.42,
        1.85,
        1.55,
        overhang_x=0.35,
        overhang_y=0.45,
        ridge_along="Y",
        thickness=0.14,
        sag=0.0,
        eave_kick=0.06,
        mat_roof=MAT_INDEX["slate_roof"],
    )

    # Grand pillared porch columns + stone steps
    add_box(bm, (0.0, 3.95, 0.16), (3.60, 1.35, 0.32), mat_idx=MAT_INDEX["sandstone"])
    add_box(bm, (0.0, 4.70, 0.08), (2.60, 0.55, 0.16), mat_idx=MAT_INDEX["cobble"])
    for px in (-1.35, 1.35):
        add_box(bm, (px, 4.30, 0.50), (0.36, 0.36, 0.44), mat_idx=MAT_INDEX["sandstone"])
        add_cylinder_prism(bm, (px, 4.30, 0.72), 0.14, 0.12, 2.38, segments=10, mat_idx=MAT_INDEX["aged_oak"])

    # Standardized front door (2.20m x 1.40m) set into portico
    add_door_assembly(bm, (0.0, 3.74, 0.32), facing="FRONT", door_w=1.40, door_h=2.20, add_step=False, add_porch_hood=False)

    # Twin attic dormer windows on front roof slope
    _add_dormer(bm, -2.55, 2.35, 5.28, width=1.22, depth=1.50, wall_h=0.95, peak_h=0.65, roof_mat=MAT_INDEX["slate_roof"])
    _add_dormer(bm, 2.55, 2.35, 5.28, width=1.22, depth=1.50, wall_h=0.95, peak_h=0.65, roof_mat=MAT_INDEX["slate_roof"])

    # Windows on ground, 2nd floor, and sides
    for wx in (-2.75, 2.75):
        add_window_assembly(bm, (wx, 2.98, 1.95), facing="FRONT", win_w=1.10, win_h=1.15, warm_lit=True, with_shutters=True, with_flowerbox=True)
        add_window_assembly(bm, (wx, 3.16, 4.05), facing="FRONT", win_w=1.10, win_h=1.10, warm_lit=True, with_shutters=True)
    add_window_assembly(bm, (0.0, 3.75, 3.85), facing="FRONT", win_w=0.90, win_h=0.95, warm_lit=True, with_shutters=False)
    for f_name, sx in (("RIGHT", 4.40), ("LEFT", -4.40)):
        add_window_assembly(bm, (sx, 0.0, 2.00), facing=f_name, warm_lit=False, with_shutters=True)
        add_window_assembly(bm, (sx, 0.0, 4.05), facing=f_name, warm_lit=False, with_shutters=True)
    add_window_assembly(bm, (0.0, -3.16, 4.00), facing="BACK", warm_lit=True, with_shutters=True)

    obj = _create_mesh_obj("bld_04_mayor_house", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "bld_04_mayor_house.glb"),
        os.path.join(tex_dir, "bld_04_mayor_house.png"),
        tex_size=1024,
        emissive_mat_names=["window_warm"],
    )


# ---------------------------------------------------------------------------
# 5. bld_05_windmill.glb  (Windmill Tower 9.2m + Rotating Child `WindmillBlades`)
# ---------------------------------------------------------------------------
def build_bld_05_windmill(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm_body = bmesh.new()

    # Tapered 20-sided stone masonry lower drum + plaster upper drum
    add_cylinder_prism(bm_body, (0.0, 0.0, 0.0), 2.38, 2.28, 0.72, segments=20, mat_idx=MAT_INDEX["cobble"])
    add_cylinder_prism(bm_body, (0.0, 0.0, 0.72), 2.22, 1.86, 2.95, segments=20, mat_idx=MAT_INDEX["sandstone"])
    add_cylinder_prism(bm_body, (0.0, 0.0, 3.67), 1.86, 1.56, 2.95, segments=20, mat_idx=MAT_INDEX["plaster"])

    # Radial stone buttresses & vertical oak wall struts
    for i in range(8):
        ang = i * (2.0 * math.pi / 8.0) + math.radians(22.5)
        bx = 2.05 * math.cos(ang)
        by = 2.05 * math.sin(ang)
        if not (by > 1.0 and abs(bx) < 1.3):
            add_box(bm_body, (bx, by, 1.35), (0.42, 0.36, 2.65), mat_idx=MAT_INDEX["sandstone"], rot_euler=(0.0, 0.0, ang))
        ux = 1.68 * math.cos(ang)
        uy = 1.68 * math.sin(ang)
        add_box(bm_body, (ux, uy, 5.10), (0.14, 0.14, 2.90), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(0.0, 0.0, ang))

    # Horizontal aged oak ring bands & eave timber collar
    for hz, hr in ((3.67, 1.94), (5.10, 1.78), (6.58, 1.68)):
        add_cylinder_prism(bm_body, (0.0, 0.0, hz), hr, hr, 0.16, segments=20, mat_idx=MAT_INDEX["aged_oak"])

    # Steep conical terracotta roof + wooden spire finial reaching 9.20m
    add_cylinder_prism(bm_body, (0.0, 0.0, 6.66), 2.22, 0.14, 2.24, segments=20, mat_idx=MAT_INDEX["terracotta"])
    p_top = Vector((0.0, 0.0, 8.90))
    for i in range(10):
        ang = i * (2.0 * math.pi / 10.0)
        p_bot = Vector((2.24 * math.cos(ang), 2.24 * math.sin(ang), 6.66))
        mid = 0.5 * (p_top + p_bot)
        seg = p_bot - p_top
        rot_e = seg.to_track_quat("Z", "Y").to_euler()
        add_box(bm_body, tuple(mid), (0.085, 0.085, seg.length), mat_idx=MAT_INDEX["aged_oak"], rot_euler=tuple(rot_e))
    add_cylinder_prism(bm_body, (0.0, 0.0, 8.90), 0.15, 0.03, 0.30, segments=10, mat_idx=MAT_INDEX["brass"])

    # Attached stone entry porch on front (+Y_blender) with standardized 2.20m x 1.40m door
    add_box(bm_body, (0.0, 2.05, 1.35), (2.25, 1.30, 2.70), mat_idx=MAT_INDEX["sandstone"])
    _add_stone_quoins(bm_body, 0.0, 2.05, 0.0, 2.65, 2.30, 1.34, rows=4)
    add_gable_wall_wedge(bm_body, 0.0, 2.05, 2.70, 2.25, 1.30, 0.75, ridge_along="Y", mat_idx=MAT_INDEX["plaster"])
    add_gable_roof(
        bm_body,
        0.0,
        2.05,
        2.68,
        2.25,
        1.30,
        0.75,
        overhang_x=0.22,
        overhang_y=0.25,
        ridge_along="Y",
        thickness=0.12,
        sag=0.0,
        eave_kick=0.04,
        mat_roof=MAT_INDEX["terracotta"],
    )
    add_door_assembly(bm_body, (0.0, 2.66, 0.0), facing="FRONT", door_w=1.40, door_h=2.20, add_step=True, add_porch_hood=False)

    # Stacked flour sacks & grain barrels beside windmill porch
    _add_flour_sack(bm_body, -1.55, 2.25, 0.0, scale=1.05)
    _add_flour_sack(bm_body, -1.95, 1.95, 0.0, scale=0.95)
    _add_mini_barrel(bm_body, 1.55, 2.25, 0.0)
    _add_mini_crate(bm_body, 1.90, 1.65, 0.0, size=0.54)

    # Small framed tower windows
    add_window_assembly(bm_body, (0.0, 1.72, 4.35), facing="FRONT", win_w=0.72, win_h=0.80, warm_lit=True, with_shutters=False)
    add_window_assembly(bm_body, (1.76, 0.0, 4.35), facing="RIGHT", win_w=0.72, win_h=0.80, warm_lit=False, with_shutters=False)
    add_window_assembly(bm_body, (-1.76, 0.0, 4.35), facing="LEFT", win_w=0.72, win_h=0.80, warm_lit=False, with_shutters=False)

    # Rotor housing nacelle protruding on front (+Y_blender) at Z = 5.95m
    hub_y, hub_z = 2.15, 5.95
    add_cylinder_prism(
        bm_body,
        (0.0, 1.30, hub_z),
        0.28,
        0.24,
        hub_y - 1.30,
        segments=12,
        mat_idx=MAT_INDEX["aged_oak"],
        rot_euler=(math.radians(-90), 0.0, 0.0),
    )

    body_obj = _create_mesh_obj("WindmillBody", bm_body)

    # Separate child object `WindmillBlades` centered at rotor hub (0, hub_y, hub_z)
    bm_blades = bmesh.new()
    add_cylinder_prism(
        bm_blades,
        (0.0, -0.18, 0.0),
        0.28,
        0.26,
        0.42,
        segments=12,
        mat_idx=MAT_INDEX["aged_oak"],
        rot_euler=(math.radians(-90), 0.0, 0.0),
    )
    add_cylinder_prism(
        bm_blades,
        (0.0, 0.24, 0.0),
        0.22,
        0.10,
        0.16,
        segments=12,
        mat_idx=MAT_INDEX["brass"],
        rot_euler=(math.radians(-90), 0.0, 0.0),
    )

    blade_len = 2.95
    for i in range(4):
        ang = math.radians(45.0 + i * 90.0)
        rot_m = Euler((0.0, ang, 0.0), "XYZ").to_matrix().to_4x4()

        def blade_box(c, s, mat_idx, r=(0.0, 0.0, 0.0)):
            faces = add_box(bm_blades, c, s, mat_idx=mat_idx, rot_euler=r)
            _apply_xform(list({v for f in faces for v in f.verts}), rot_m)

        blade_box((0.0, 0.0, 0.5 * blade_len), (0.14, 0.14, blade_len), MAT_INDEX["aged_oak"])
        blade_box((0.40, 0.02, 1.85), (0.06, 0.06, 2.25), MAT_INDEX["honey_pine"])
        blade_box((-0.14, 0.02, 1.85), (0.05, 0.05, 2.25), MAT_INDEX["honey_pine"])
        for ri in range(8):
            rz = 0.78 + ri * (2.14 / 7.0)
            blade_box((0.14, 0.02, rz), (0.62, 0.05, 0.06), MAT_INDEX["honey_pine"])
        blade_box((0.14, -0.02, 1.85), (0.52, 0.03, 2.15), MAT_INDEX["sail_cloth"])

    blades_obj = _create_mesh_obj("WindmillBlades", bm_blades)
    blades_obj.parent = body_obj
    blades_obj.location = (0.0, hub_y, hub_z)

    return finalize_and_export(
        [body_obj, blades_obj],
        os.path.join(models_dir, "bld_05_windmill.glb"),
        os.path.join(tex_dir, "bld_05_windmill.png"),
        tex_size=1024,
        emissive_mat_names=["window_warm"],
        ground_align=False,
    )


# ---------------------------------------------------------------------------
# 6. bld_06_cottage.glb  (Gabled Village Cottage, Slate Blue Roof ~4.6m)
# ---------------------------------------------------------------------------
def build_bld_06_cottage(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    _add_plinth(bm, 6.0, 5.0, 0.68)
    add_timber_story(bm, 0.0, 0.0, 0.68, 2.75, 5.8, 4.8, flare_x=0.10, flare_y=0.10, stud_panels_x=2, stud_panels_y=2)
    add_gable_wall_wedge(bm, 0.0, 0.0, 2.75, 6.00, 5.00, 1.72, ridge_along="X", mat_idx=MAT_INDEX["plaster"])
    add_gable_roof(
        bm,
        0.0,
        0.0,
        2.70,
        6.00,
        5.00,
        1.72,
        overhang_x=0.45,
        overhang_y=0.46,
        ridge_along="X",
        thickness=0.15,
        sag=0.05,
        eave_kick=0.08,
        mat_roof=MAT_INDEX["slate_roof"],
    )
    _add_rafter_tails(bm, [-2.4, -1.2, 0.0, 1.2, 2.4], 2.76, 2.72, tilt_x=math.radians(-24))
    _add_rafter_tails(bm, [-2.4, -1.2, 0.0, 1.2, 2.4], -2.76, 2.72, tilt_x=math.radians(24))
    _add_stone_quoins(bm, 0.0, 0.0, 0.0, 0.68, 6.06, 5.06, rows=3)
    _add_ridge_tiles(bm, 0.0, 0.0, 4.58, 6.80, ridge_along="X", mat_idx=MAT_INDEX["slate_roof"])
    _add_dormer(bm, 1.35, 1.85, 3.12, width=1.08, depth=1.35, wall_h=0.80, peak_h=0.56, roof_mat=MAT_INDEX["slate_roof"])

    # Front cross-gable entry vestibule (echoing mid-right cottage in concept_02_town.png)
    vx, vy = -0.85, 2.45
    add_tapered_prism(bm, vx - 1.25, vx + 1.25, vy - 0.50, vy + 0.55, 0.0, 0.65, flare_x=-0.02, flare_y=-0.02, mat_idx=MAT_INDEX["sandstone"])
    add_timber_story(bm, vx, vy, 0.65, 2.65, 2.40, 1.00, flare_x=0.04, flare_y=0.04, stud_panels_x=1, stud_panels_y=1, add_diagonal_braces=False)
    add_gable_wall_wedge(bm, vx, vy, 2.65, 2.48, 1.08, 1.25, ridge_along="Y", mat_idx=MAT_INDEX["plaster"])
    add_gable_roof(
        bm,
        vx,
        vy,
        2.62,
        2.48,
        1.08,
        1.25,
        overhang_x=0.28,
        overhang_y=0.36,
        ridge_along="Y",
        thickness=0.13,
        sag=0.0,
        eave_kick=0.05,
        mat_roof=MAT_INDEX["slate_roof"],
    )

    # Standardized front door (2.20m x 1.40m) on vestibule
    add_door_assembly(bm, (vx, vy + 0.50, 0.0), facing="FRONT", door_w=1.40, door_h=2.20, add_step=True, add_porch_hood=False)

    # Windows + flower boxes + side chimney
    add_window_assembly(bm, (1.55, 2.46, 1.70), facing="FRONT", win_w=1.05, win_h=1.05, warm_lit=True, with_shutters=True, with_flowerbox=True)
    add_window_assembly(bm, (2.96, 0.0, 1.70), facing="RIGHT", win_w=1.00, win_h=1.00, warm_lit=False, with_shutters=True, with_flowerbox=True)
    add_window_assembly(bm, (-2.96, 0.0, 1.70), facing="LEFT", win_w=1.00, win_h=1.00, warm_lit=False, with_shutters=True)
    add_window_assembly(bm, (0.0, -2.46, 1.70), facing="BACK", win_w=1.05, win_h=1.00, warm_lit=True, with_shutters=True)
    add_chimney(bm, (1.85, -1.30), 2.55, 4.58, width=0.80, depth=0.80)

    # Rustic firewood shelter, chopping block, barrels & shrubs beside cottage
    add_box(bm, (-2.35, 2.75, 0.92), (1.30, 0.55, 0.08), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(math.radians(-12), 0.0, 0.0))
    for px in (-2.88, -1.82):
        add_box(bm, (px, 2.75, 0.46), (0.09, 0.45, 0.92), mat_idx=MAT_INDEX["aged_oak"])
    for row_z in (0.14, 0.34, 0.54):
        for lx in (-2.65, -2.35, -2.05):
            add_cylinder_prism(bm, (lx, 2.65, row_z), 0.11, 0.11, 0.50, segments=7, mat_idx=MAT_INDEX["aged_oak"], rot_euler=(math.radians(90), 0.0, 0.0))
    _add_mini_barrel(bm, 2.65, 2.70, 0.0)
    _add_mini_crate(bm, 2.05, 2.85, 0.0, size=0.52)
    add_icosphere_blob(bm, (0.65, 2.78, 0.25), (0.35, 0.30, 0.28), subdivisions=1, mat_idx=MAT_INDEX["meadow_grass"])
    add_icosphere_blob(bm, (0.95, 2.72, 0.20), (0.26, 0.25, 0.22), subdivisions=1, mat_idx=MAT_INDEX["canopy_dark"])

    obj = _create_mesh_obj("bld_06_cottage", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "bld_06_cottage.glb"),
        os.path.join(tex_dir, "bld_06_cottage.png"),
        tex_size=1024,
        emissive_mat_names=["window_warm"],
    )


def build_all_buildings(project_root: str) -> List[Dict[str, object]]:
    models_dir = os.path.join(project_root, "godot_project", "assets", "models", "env")
    tex_dir = os.path.join(project_root, "godot_project", "assets", "textures", "env")
    results = []
    for fn in (
        build_bld_01_inn,
        build_bld_02_blacksmith,
        build_bld_03_bakery,
        build_bld_04_mayor_house,
        build_bld_05_windmill,
        build_bld_06_cottage,
    ):
        res = fn(models_dir, tex_dir)
        print("[ENV_BUILD]", res)
        results.append(res)
    return results


if __name__ == "__main__":
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
    build_all_buildings(root)
