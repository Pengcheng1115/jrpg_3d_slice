"""Generate all 10 stylized Windbell Hamlet environment props to godot_project/assets/models/env/."""

from __future__ import annotations

import math
import os
from typing import Dict, List

import bmesh
import bpy

from .mesh_utils import (
    _apply_xform,
    add_box,
    add_cylinder_prism,
    add_icosphere_blob,
    add_tapered_prism,
    finalize_and_export,
    reset_scene,
)
from .palette_and_tex import MAT_INDEX


def _create_mesh_obj(name: str, bm: bmesh.types.BMesh) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# 1. prop_fountain.glb  (Diameter 5.2m Double-Tier Sandstone Fountain + Aqua Water)
# ---------------------------------------------------------------------------
def build_prop_fountain(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Outer 16-sided stepped sandstone basin (diam 5.20m -> r = 2.60m)
    add_cylinder_prism(bm, (0.0, 0.0, 0.0), 2.60, 2.58, 0.16, segments=16, mat_idx=MAT_INDEX["cobble"])
    # Rim wall built from 16 segmented stone coping blocks so basin inside stays recessed
    segs = 16
    r_mid = 2.32
    seg_w = 2.0 * r_mid * math.tan(math.pi / segs) + 0.05
    for i in range(segs):
        ang = i * (2.0 * math.pi / segs)
        cx = r_mid * math.cos(ang)
        cy = r_mid * math.sin(ang)
        add_box(bm, (cx, cy, 0.38), (0.34, seg_w, 0.44), mat_idx=MAT_INDEX["sandstone"], rot_euler=(0.0, 0.0, ang))
        add_box(bm, (cx, cy, 0.62), (0.42, seg_w + 0.02, 0.12), mat_idx=MAT_INDEX["cobble"], rot_euler=(0.0, 0.0, ang))

    # Basin floor &清泉水面 (#5BC0BE)
    add_cylinder_prism(bm, (0.0, 0.0, 0.14), 2.25, 2.25, 0.10, segments=16, mat_idx=MAT_INDEX["cobble"])
    add_cylinder_prism(bm, (0.0, 0.0, 0.42), 2.22, 2.22, 0.06, segments=16, mat_idx=MAT_INDEX["water"])

    # Central stone pedestal + middle tier basin
    add_cylinder_prism(bm, (0.0, 0.0, 0.24), 0.72, 0.64, 0.35, segments=12, mat_idx=MAT_INDEX["sandstone"])
    add_cylinder_prism(bm, (0.0, 0.0, 0.58), 0.48, 0.38, 0.90, segments=12, mat_idx=MAT_INDEX["sandstone"])
    add_cylinder_prism(bm, (0.0, 0.0, 1.48), 0.56, 1.15, 0.28, segments=14, mat_idx=MAT_INDEX["sandstone"])
    add_cylinder_prism(bm, (0.0, 0.0, 1.76), 1.18, 1.14, 0.14, segments=14, mat_idx=MAT_INDEX["cobble"])
    add_cylinder_prism(bm, (0.0, 0.0, 1.75), 1.02, 1.02, 0.05, segments=14, mat_idx=MAT_INDEX["water"])

    # Upper tier column, small bowl & carved finial spout
    add_cylinder_prism(bm, (0.0, 0.0, 1.80), 0.26, 0.22, 0.68, segments=10, mat_idx=MAT_INDEX["sandstone"])
    add_cylinder_prism(bm, (0.0, 0.0, 2.48), 0.30, 0.54, 0.20, segments=12, mat_idx=MAT_INDEX["sandstone"])
    add_cylinder_prism(bm, (0.0, 0.0, 2.66), 0.50, 0.50, 0.04, segments=12, mat_idx=MAT_INDEX["water"])
    add_cylinder_prism(bm, (0.0, 0.0, 2.68), 0.16, 0.06, 0.36, segments=10, mat_idx=MAT_INDEX["brass"])

    # 4 stylized aqua water streams arcing down from middle bowl
    for i in range(4):
        ang = math.radians(45.0 + i * 90.0)
        wx = 1.16 * math.cos(ang)
        wy = 1.16 * math.sin(ang)
        add_box(bm, (wx, wy, 1.18), (0.09, 0.16, 1.25), mat_idx=MAT_INDEX["water"], rot_euler=(0.0, math.radians(-16), ang))

    obj = _create_mesh_obj("prop_fountain", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_fountain.glb"),
        os.path.join(tex_dir, "prop_fountain.png"),
        tex_size=1024,
    )


# ---------------------------------------------------------------------------
# 2. prop_north_archway.glb  (Width 6.4m Stone Gate Arch, Opening 4.2m W x 4.4m H)
# ---------------------------------------------------------------------------
def build_prop_north_archway(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Total width = 6.40m (X in [-3.2, +3.2]). Opening width = 4.20m (X in [-2.1, +2.1]).
    # Each pier is 1.10m wide (center X = +/- 2.65m), depth = 1.65m.
    for sx in (-1, 1):
        px = sx * 2.65
        # Plinth base
        add_box(bm, (px, 0.0, 0.25), (1.28, 1.85, 0.50), mat_idx=MAT_INDEX["cobble"])
        # Main stone pier shaft up to 5.45m
        add_tapered_prism(bm, px - 0.55, px + 0.55, -0.82, 0.82, 0.50, 5.45, flare_x=-0.04, flare_y=-0.04, mat_idx=MAT_INDEX["sandstone"])
        # Decorative stone belt courses
        for bz in (2.35, 4.45, 5.48):
            add_box(bm, (px, 0.0, bz), (1.26, 1.78, 0.16), mat_idx=MAT_INDEX["cobble"])
        # Tower crenellated battlement cap (up to 6.15m)
        add_box(bm, (px, 0.0, 5.68), (1.32, 1.86, 0.28), mat_idx=MAT_INDEX["sandstone"])
        for mx_off in (-0.38, 0.38):
            for my_off in (-0.65, 0.65):
                add_box(bm, (px + mx_off, my_off, 5.98), (0.36, 0.32, 0.36), mat_idx=MAT_INDEX["cobble"])
        # Front & back wrought-iron warm gate lanterns
        for sy in (-1, 1):
            add_box(bm, (px - sx * 0.15, sy * 0.94, 3.25), (0.10, 0.34, 0.10), mat_idx=MAT_INDEX["aged_oak"])
            add_box(bm, (px - sx * 0.15, sy * 1.06, 3.00), (0.24, 0.24, 0.32), mat_idx=MAT_INDEX["window_warm"])
            add_box(bm, (px - sx * 0.15, sy * 1.06, 3.20), (0.30, 0.30, 0.09), mat_idx=MAT_INDEX["aged_oak"])

    # Semicircular Stone Arch (clear opening width 4.20m, apex height 4.40m)
    # Arch ring spans from spring-line Z = 2.30m + r = 2.10m -> apex intrados = 4.40m!
    arch_r_in = 2.10
    arch_z_spring = 2.30
    arch_segs = 13
    for i in range(arch_segs):
        t0 = math.pi * (i / arch_segs)
        t1 = math.pi * ((i + 1) / arch_segs)
        tm = 0.5 * (t0 + t1)
        # Keep clear opening strictly >= 4.20m wide and apex >= 4.40m
        r_block = arch_r_in + 0.34
        vx = -r_block * math.cos(tm)
        vz = arch_z_spring + r_block * math.sin(tm)
        seg_len = ((r_block + 0.34) * math.pi / arch_segs) * 1.08
        is_keystone = (i == arch_segs // 2)
        b_mat = MAT_INDEX["cobble"] if is_keystone else MAT_INDEX["sandstone"]
        add_box(
            bm,
            (vx, 0.0, vz),
            (0.76 if is_keystone else 0.66, 1.72 if is_keystone else 1.62, seg_len),
            mat_idx=b_mat,
            rot_euler=(0.0, tm, 0.0),
        )

    # Solid spandrel bridge masonry above the arch ring (never intruding inside arch circle!)
    add_box(bm, (0.0, 0.0, 5.22), (4.35, 1.56, 0.68), mat_idx=MAT_INDEX["sandstone"])
    add_box(bm, (0.0, 0.0, 5.62), (4.45, 1.74, 0.18), mat_idx=MAT_INDEX["cobble"])
    for sx in (-1, 1):
        add_box(bm, (sx * 1.72, 0.0, 4.68), (0.95, 1.52, 1.10), mat_idx=MAT_INDEX["sandstone"])
    # Center bridge battlements
    for cx in (-1.35, -0.45, 0.45, 1.35):
        for sy in (-0.64, 0.64):
            add_box(bm, (cx, sy, 5.88), (0.52, 0.28, 0.34), mat_idx=MAT_INDEX["cobble"])

    obj = _create_mesh_obj("prop_north_archway", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_north_archway.glb"),
        os.path.join(tex_dir, "prop_north_archway.png"),
        tex_size=1024,
        emissive_mat_names=["window_warm"],
    )


# ---------------------------------------------------------------------------
# 3. prop_tree_oak.glb  (Storybook Oak Tree ~5.2m)
# ---------------------------------------------------------------------------
def build_prop_tree_oak(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Flared trunk + main fork limbs
    add_cylinder_prism(bm, (0.0, 0.0, 0.0), 0.56, 0.34, 0.85, segments=8, mat_idx=MAT_INDEX["aged_oak"])
    add_cylinder_prism(bm, (0.0, 0.0, 0.80), 0.34, 0.24, 1.85, segments=8, mat_idx=MAT_INDEX["aged_oak"])
    add_cylinder_prism(bm, (-0.10, 0.0, 2.30), 0.20, 0.11, 1.15, segments=7, mat_idx=MAT_INDEX["aged_oak"], rot_euler=(0.15, math.radians(-28), 0.0))
    add_cylinder_prism(bm, (0.10, 0.05, 2.35), 0.18, 0.10, 1.10, segments=7, mat_idx=MAT_INDEX["aged_oak"], rot_euler=(-0.18, math.radians(25), 0.0))

    # Layered storybook foliage clusters (bright sunlit top + darker canopy base)
    blobs = [
        ((0.0, 0.0, 3.85), (1.55, 1.50, 1.18), MAT_INDEX["meadow_grass"], 2, 1),
        ((-1.05, 0.35, 3.20), (1.05, 1.00, 0.85), MAT_INDEX["canopy_dark"], 2, 2),
        ((1.05, -0.25, 3.25), (1.02, 1.02, 0.85), MAT_INDEX["canopy_dark"], 2, 3),
        ((0.15, 0.95, 3.30), (0.98, 0.92, 0.82), MAT_INDEX["meadow_grass"], 2, 4),
        ((-0.25, -0.92, 3.15), (0.95, 0.90, 0.78), MAT_INDEX["canopy_dark"], 2, 5),
        ((0.0, 0.0, 4.55), (1.05, 1.00, 0.75), MAT_INDEX["meadow_grass"], 2, 6),
    ]
    for pos, scl, mat_i, subdiv, seed in blobs:
        add_icosphere_blob(bm, pos, scl, subdivisions=subdiv, mat_idx=mat_i, jitter=0.10, seed=seed)

    obj = _create_mesh_obj("prop_tree_oak", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_tree_oak.glb"),
        os.path.join(tex_dir, "prop_tree_oak.png"),
        tex_size=512,
    )


# ---------------------------------------------------------------------------
# 4. prop_tree_round.glb  (Compact Round Ornamental Tree ~3.8m)
# ---------------------------------------------------------------------------
def build_prop_tree_round(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    add_cylinder_prism(bm, (0.0, 0.0, 0.0), 0.32, 0.18, 1.75, segments=8, mat_idx=MAT_INDEX["aged_oak"])
    blobs = [
        ((0.0, 0.0, 2.35), (1.18, 1.15, 0.92), MAT_INDEX["canopy_dark"], 2, 11),
        ((-0.45, 0.35, 2.75), (0.85, 0.85, 0.75), MAT_INDEX["meadow_grass"], 2, 12),
        ((0.48, -0.25, 2.70), (0.82, 0.82, 0.72), MAT_INDEX["meadow_grass"], 2, 13),
        ((0.0, 0.0, 3.18), (0.78, 0.78, 0.65), MAT_INDEX["meadow_grass"], 2, 14),
    ]
    for pos, scl, mat_i, subdiv, seed in blobs:
        add_icosphere_blob(bm, pos, scl, subdivisions=subdiv, mat_idx=mat_i, jitter=0.08, seed=seed)

    obj = _create_mesh_obj("prop_tree_round", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_tree_round.glb"),
        os.path.join(tex_dir, "prop_tree_round.png"),
        tex_size=512,
    )


# ---------------------------------------------------------------------------
# 5. prop_streetlamp.glb  (Warm Golden Lantern Stone-and-Wood Streetlamp ~3.3m)
# ---------------------------------------------------------------------------
def build_prop_streetlamp(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Stone footing & tapered timber post
    add_box(bm, (0.0, 0.0, 0.12), (0.48, 0.48, 0.24), mat_idx=MAT_INDEX["cobble"])
    add_tapered_prism(bm, -0.17, 0.17, -0.17, 0.17, 0.24, 0.62, flare_x=-0.04, flare_y=-0.04, mat_idx=MAT_INDEX["sandstone"])
    add_cylinder_prism(bm, (0.0, 0.0, 0.62), 0.11, 0.085, 2.55, segments=8, mat_idx=MAT_INDEX["aged_oak"])

    # Front overhanging bracket arm (+Y_blender -> -Z_godot)
    add_box(bm, (0.0, 0.34, 3.06), (0.10, 0.78, 0.10), mat_idx=MAT_INDEX["aged_oak"])
    add_box(bm, (0.0, 0.22, 2.78), (0.08, 0.56, 0.08), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(math.radians(45), 0.0, 0.0))

    # Hanging lantern housing + warm glowing glass core
    lx, ly = 0.0, 0.64
    add_cylinder_prism(bm, (lx, ly, 2.86), 0.025, 0.025, 0.18, segments=6, mat_idx=MAT_INDEX["brass"])
    add_cylinder_prism(bm, (lx, ly, 2.74), 0.04, 0.22, 0.14, segments=6, mat_idx=MAT_INDEX["aged_oak"], rot_euler=(math.pi, 0.0, 0.0))
    add_cylinder_prism(bm, (lx, ly, 2.40), 0.14, 0.18, 0.34, segments=6, mat_idx=MAT_INDEX["window_warm"])
    add_cylinder_prism(bm, (lx, ly, 2.34), 0.16, 0.10, 0.08, segments=6, mat_idx=MAT_INDEX["aged_oak"])
    # 4 protective lantern cage ribs
    for ang in (0.0, 0.5 * math.pi, math.pi, 1.5 * math.pi):
        add_box(bm, (lx + 0.17 * math.cos(ang), ly + 0.17 * math.sin(ang), 2.57), (0.03, 0.03, 0.36), mat_idx=MAT_INDEX["ink_dark"])

    obj = _create_mesh_obj("prop_streetlamp", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_streetlamp.glb"),
        os.path.join(tex_dir, "prop_streetlamp.png"),
        tex_size=512,
        emissive_mat_names=["window_warm"],
    )


# ---------------------------------------------------------------------------
# 6. prop_fence_wood.glb  (Modular Country Wood Fence 2.4m W x 1.05m H)
# ---------------------------------------------------------------------------
def build_prop_fence_wood(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    for px in (-1.10, 0.0, 1.10):
        add_box(bm, (px, 0.0, 0.10), (0.22, 0.22, 0.20), mat_idx=MAT_INDEX["sandstone"])
        add_box(bm, (px, 0.0, 0.56), (0.14, 0.14, 0.92), mat_idx=MAT_INDEX["aged_oak"])
        add_box(bm, (px, 0.0, 1.04), (0.17, 0.17, 0.06), mat_idx=MAT_INDEX["aged_oak"])

    for rz in (0.38, 0.78):
        add_box(bm, (0.0, 0.0, rz), (2.36, 0.06, 0.13), mat_idx=MAT_INDEX["honey_pine"])

    obj = _create_mesh_obj("prop_fence_wood", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_fence_wood.glb"),
        os.path.join(tex_dir, "prop_fence_wood.png"),
        tex_size=512,
    )


# ---------------------------------------------------------------------------
# 7. prop_bench.glb  (Town Plaza Wooden Park Bench 1.95m W)
# ---------------------------------------------------------------------------
def build_prop_bench(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Side sculpted frames & legs
    for sx in (-0.82, 0.82):
        add_box(bm, (sx, 0.18, 0.22), (0.10, 0.10, 0.44), mat_idx=MAT_INDEX["aged_oak"])
        add_box(bm, (sx, -0.18, 0.44), (0.10, 0.10, 0.88), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(math.radians(8), 0.0, 0.0))
        add_box(bm, (sx, 0.0, 0.41), (0.10, 0.50, 0.08), mat_idx=MAT_INDEX["aged_oak"])
        add_box(bm, (sx, 0.04, 0.62), (0.11, 0.44, 0.07), mat_idx=MAT_INDEX["aged_oak"])
        add_box(bm, (sx, 0.22, 0.52), (0.09, 0.08, 0.22), mat_idx=MAT_INDEX["aged_oak"])

    # Seat planks
    for sy in (-0.12, 0.02, 0.16):
        add_box(bm, (0.0, sy, 0.46), (1.92, 0.12, 0.055), mat_idx=MAT_INDEX["honey_pine"])

    # Backrest slats
    for bz in (0.64, 0.80):
        by = -0.22 - (bz - 0.64) * 0.14
        add_box(bm, (0.0, by, bz), (1.92, 0.055, 0.13), mat_idx=MAT_INDEX["honey_pine"], rot_euler=(math.radians(8), 0.0, 0.0))

    obj = _create_mesh_obj("prop_bench", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_bench.glb"),
        os.path.join(tex_dir, "prop_bench.png"),
        tex_size=512,
    )


# ---------------------------------------------------------------------------
# 8. prop_barrel_crate.glb  (Barrel + Cross-Braced Crate Prop Cluster)
# ---------------------------------------------------------------------------
def build_prop_barrel_crate(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Coopered oak barrel
    bx, by = -0.40, 0.12
    add_cylinder_prism(bm, (bx, by, 0.0), 0.28, 0.34, 0.42, segments=12, mat_idx=MAT_INDEX["honey_pine"])
    add_cylinder_prism(bm, (bx, by, 0.42), 0.34, 0.28, 0.42, segments=12, mat_idx=MAT_INDEX["honey_pine"])
    for hz, hr in ((0.12, 0.305), (0.42, 0.35), (0.72, 0.305)):
        add_cylinder_prism(bm, (bx, by, hz - 0.025), hr, hr, 0.055, segments=12, mat_idx=MAT_INDEX["ink_dark"])

    # Main wooden crate
    cx, cy, s = 0.32, -0.08, 0.68
    add_box(bm, (cx, cy, 0.5 * s), (s, s, s), mat_idx=MAT_INDEX["honey_pine"], rot_euler=(0.0, 0.0, 0.18))
    add_box(bm, (cx, cy, s - 0.04), (s + 0.05, s + 0.05, 0.07), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(0.0, 0.0, 0.18))
    add_box(bm, (cx, cy, 0.04), (s + 0.05, s + 0.05, 0.07), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(0.0, 0.0, 0.18))
    add_box(bm, (cx, cy, 0.5 * s), (s + 0.04, 0.10, s * 1.15), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(0.0, math.radians(45), 0.18))

    # Small upper/side crate
    add_box(bm, (0.28, 0.42, 0.22), (0.44, 0.44, 0.44), mat_idx=MAT_INDEX["honey_pine"], rot_euler=(0.0, 0.0, -0.32))
    add_box(bm, (0.28, 0.42, 0.41), (0.48, 0.48, 0.06), mat_idx=MAT_INDEX["aged_oak"], rot_euler=(0.0, 0.0, -0.32))

    obj = _create_mesh_obj("prop_barrel_crate", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_barrel_crate.glb"),
        os.path.join(tex_dir, "prop_barrel_crate.png"),
        tex_size=512,
    )


# ---------------------------------------------------------------------------
# 9. prop_flowerbed.glb  (Stone-Bordered Town Flowerbed 2.8m W)
# ---------------------------------------------------------------------------
def build_prop_flowerbed(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Stone border box + coping rim
    add_box(bm, (0.0, 0.0, 0.18), (2.80, 1.10, 0.36), mat_idx=MAT_INDEX["sandstone"])
    add_box(bm, (0.0, 0.0, 0.39), (2.92, 1.22, 0.08), mat_idx=MAT_INDEX["cobble"])
    add_box(bm, (0.0, 0.0, 0.41), (2.48, 0.80, 0.06), mat_idx=MAT_INDEX["dirt"])

    # Lush green bush mounds + colorful stylized flower clusters
    for i, bx in enumerate((-0.88, -0.44, 0.0, 0.44, 0.88)):
        mat_g = MAT_INDEX["meadow_grass"] if i % 2 == 0 else MAT_INDEX["canopy_dark"]
        add_icosphere_blob(bm, (bx, 0.0, 0.55), (0.34, 0.32, 0.24), subdivisions=1, mat_idx=mat_g, jitter=0.08, seed=i + 1)

    flower_mats = (MAT_INDEX["flower_red"], MAT_INDEX["flower_gold"], MAT_INDEX["flower_sky"])
    for idx in range(9):
        fx = -0.96 + idx * 0.24
        fy = 0.16 if (idx % 2 == 0) else -0.16
        add_icosphere_blob(bm, (fx, fy, 0.72), (0.11, 0.11, 0.09), subdivisions=1, mat_idx=flower_mats[idx % 3])

    obj = _create_mesh_obj("prop_flowerbed", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_flowerbed.glb"),
        os.path.join(tex_dir, "prop_flowerbed.png"),
        tex_size=512,
    )


# ---------------------------------------------------------------------------
# 10. prop_stone_steps.glb  (0.60m Rise Terrace Stone Steps + Cheek Walls)
# ---------------------------------------------------------------------------
def build_prop_stone_steps(models_dir: str, tex_dir: str) -> Dict[str, object]:
    reset_scene()
    bm = bmesh.new()

    # Steps rise cleanly from front (+Y_blender -> -Z_godot, z=0) to back (-Y_blender -> +Z_godot, z=0.60m)
    step_count = 4
    total_rise = 0.60
    total_run = 1.80
    step_h = total_rise / step_count
    step_d = total_run / step_count
    walk_w = 4.00

    for i in range(step_count):
        h = (i + 1) * step_h
        y_center = 0.5 * total_run - (i + 0.5) * step_d
        add_box(bm, (0.0, y_center, 0.5 * h), (walk_w, step_d, h), mat_idx=MAT_INDEX["cobble"])
        # Slight sandstone tread lip
        add_box(bm, (0.0, y_center, h - 0.025), (walk_w - 0.02, step_d + 0.04, 0.05), mat_idx=MAT_INDEX["sandstone"])

    # Twin stepped sandstone cheek walls & pillar caps
    for sx in (-1, 1):
        cx = sx * (0.5 * walk_w + 0.22)
        add_box(bm, (cx, 0.0, 0.42), (0.44, total_run + 0.16, 0.84), mat_idx=MAT_INDEX["sandstone"])
        add_box(bm, (cx, 0.5 * total_run - 0.12, 0.50), (0.50, 0.48, 1.00), mat_idx=MAT_INDEX["cobble"])
        add_box(bm, (cx, -0.5 * total_run + 0.12, 0.56), (0.50, 0.48, 1.12), mat_idx=MAT_INDEX["cobble"])

    obj = _create_mesh_obj("prop_stone_steps", bm)
    return finalize_and_export(
        [obj],
        os.path.join(models_dir, "prop_stone_steps.glb"),
        os.path.join(tex_dir, "prop_stone_steps.png"),
        tex_size=512,
    )


def build_all_props(project_root: str) -> List[Dict[str, object]]:
    models_dir = os.path.join(project_root, "godot_project", "assets", "models", "env")
    tex_dir = os.path.join(project_root, "godot_project", "assets", "textures", "env")
    results = []
    for fn in (
        build_prop_fountain,
        build_prop_north_archway,
        build_prop_tree_oak,
        build_prop_tree_round,
        build_prop_streetlamp,
        build_prop_fence_wood,
        build_prop_bench,
        build_prop_barrel_crate,
        build_prop_flowerbed,
        build_prop_stone_steps,
    ):
        res = fn(models_dir, tex_dir)
        print("[ENV_PROP]", res)
        results.append(res)
    return results


if __name__ == "__main__":
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
    build_all_props(root)
