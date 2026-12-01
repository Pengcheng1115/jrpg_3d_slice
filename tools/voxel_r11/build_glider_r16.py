#!/usr/bin/env python3
"""Procedural Windbell Hamlet Wind Glider Builder (Round 16).

Generates godot_project/assets/voxel_r11/props/voxel_windbell_glider.glb
and voxel_windbell_glider.meta.json at unified VOXEL_SIZE_M = 0.04m using
voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO + 56-color Palette v5).

Coordinate & Origin Convention:
  - Direct glTF / Godot Y-up space (+X left, +Y up, +Z front/prow, -Z rear/tail)
    -> In Blender after glTF import: front faces -Y, tail faces +Y, up is +Z.
  - Origin (0, 0, 0) is placed at the exact center of the under-wing horizontal
    hand-grip bar so the controller script can attach the glider directly to
    Aren's raised hands with clean head clearance underneath the cambered canopy.

Usage:
    python tools/voxel_r11/build_glider_r16.py
"""

from __future__ import annotations

import argparse
import json
import math
import subprocess
import sys
import time
from collections import deque
from pathlib import Path
from typing import TYPE_CHECKING, Any

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

if TYPE_CHECKING:
    from build_town_expansion_props import VoxelCanvas  # noqa: E402
    from voxel_mesh_core import PaletteV5  # noqa: E402


VOXEL_SIZE_M = 0.04
SRGB_CAP_MAX = 230
PALETTE_JSON_PATH = TOOLS_DIR / "palette_v5.json"
PROPS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "props"
CHARS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "chars"
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round16_free_cam_mondstadt" / "r16_aren_anims_glider_audit.png"
DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")
GLIDER_ID = "voxel_windbell_glider"


def _check_single_6_connected_component(grid: np.ndarray) -> tuple[int, int]:
    """Return (num_components, total_voxels) under 6-neighborhood connectivity."""
    occ = grid >= 0
    total = int(np.sum(occ))
    if total == 0:
        return 0, 0
    w, h, d = occ.shape
    visited = np.zeros_like(occ, dtype=bool)
    xs, ys, zs = np.where(occ)
    components = 0
    for sx, sy, sz in zip(xs.tolist(), ys.tolist(), zs.tolist()):
        if visited[sx, sy, sz]:
            continue
        components += 1
        q = deque([(sx, sy, sz)])
        visited[sx, sy, sz] = True
        while q:
            cx, cy, cz = q.popleft()
            for dx, dy, dz in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
                nx, ny, nz = cx + dx, cy + dy, cz + dz
                if 0 <= nx < w and 0 <= ny < h and 0 <= nz < d and occ[nx, ny, nz] and not visited[nx, ny, nz]:
                    visited[nx, ny, nz] = True
                    q.append((nx, ny, nz))
    return components, total


def _draw_line_6conn(
    vc: VoxelCanvas,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    color: str | int,
    *,
    thick_xz: bool = False,
) -> None:
    """Draw a guaranteed 6-connected voxel line (via Manhattan axis stepping) from p0 to p1."""
    pid = vc.c(color) if isinstance(color, str) else int(color)
    x0, y0, z0 = int(round(p0[0])), int(round(p0[1])), int(round(p0[2]))
    x1, y1, z1 = int(round(p1[0])), int(round(p1[1])), int(round(p1[2]))
    steps = max(abs(x1 - x0), abs(y1 - y0), abs(z1 - z0), 1) * 2
    cx, cy, cz = x0, y0, z0
    vc.set_vox(cx, cy, cz, pid)
    if thick_xz:
        vc.set_vox(cx + (1 if cx < vc.w // 2 else -1), cy, cz, pid)

    for s in range(1, steps + 1):
        t = s / steps
        tx = int(round(x0 + (x1 - x0) * t))
        ty = int(round(y0 + (y1 - y0) * t))
        tz = int(round(z0 + (z1 - z0) * t))
        while cx != tx or cy != ty or cz != tz:
            if cx != tx:
                cx += 1 if tx > cx else -1
            elif cy != ty:
                cy += 1 if ty > cy else -1
            else:
                cz += 1 if tz > cz else -1
            vc.set_vox(cx, cy, cz, pid)
            if thick_xz:
                vc.set_vox(cx, cy, cz + 1 if cz + 1 < vc.d else cz - 1, pid)


def _wing_bounds_at_x(ix: int, w: int) -> tuple[int, int, int]:
    """Return (z_back, z_front, y_wing_base) for wing column ix across 56-voxel span."""
    cx_center = (w - 1) * 0.5  # 27.5
    dx = abs(ix - cx_center)
    u = min(1.0, dx / 27.5)  # 0 at center keel, 1 at outer wingtip

    # Leading edge sweeps gracefully back from z=24 at center root to z=12 at tips
    zf = 24.0 - 11.5 * (u ** 1.18)

    # Trailing edge: swallowtail center notch + curved mid-wing + 3 avian pinion scallops at outer third
    if dx < 2.0:
        zb = 8.0
    elif u < 0.70:
        # Smooth backward sweep from z=9 down to z=3
        t_mid = (u - 0.07) / 0.63
        zb = 9.0 - 6.0 * max(0.0, t_mid)
    else:
        # 3-feather trailing scallop silhouette near wingtips
        u_tip = (u - 0.70) / 0.30
        scallop = 2.0 * abs(math.sin(u_tip * math.pi * 2.5))
        zb = 2.0 + 4.5 * (u_tip ** 1.35) - scallop * 0.65
        zf = max(zf, zb + 3.0)

    z_back = max(1, int(round(zb)))
    z_front = min(25, int(round(zf)))
    if z_front < z_back + 2:
        z_front = z_back + 2

    # Gull-wing arch: starts at y=13 (0.52m above grip bar), arches to y=15 mid-span, tapers to y=14 at tips
    y_base = int(round(13.0 + 2.2 * math.sin(u * math.pi * 0.85) - 0.5 * (u ** 2)))
    return z_back, z_front, y_base


def build_windbell_glider(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    """Construct the Mondstadt / Windbell Hamlet wooden-ribbed canvas glider."""
    from build_town_expansion_props import VoxelCanvas  # noqa: E402

    # 56 x 19 x 27 voxels = 2.24m span x 0.76m height x 1.08m chord
    w, h, d = 56, 19, 27
    grip_z_vox = 16  # z_m = [-0.02, +0.02] centered at 0.0; prow extends to +0.42m, tail to -0.66m
    origin_voxel = (w * 0.5, 0.5, grip_z_vox + 0.5)
    vc = VoxelCanvas(w, h, d, palette, seed=1601, origin_voxel=origin_voxel)

    # 1. Swept Canvas Wing Surfaces + Leading Spar + Emerald/Gold Trim
    for ix in range(w):
        dx = abs(ix - (w - 1) * 0.5)
        u = min(1.0, dx / 27.5)
        z_back, z_front, y_base = _wing_bounds_at_x(ix, w)
        chord_len = max(1, z_front - z_back)

        for iz in range(z_back, z_front + 1):
            c_frac = (iz - z_back) / chord_len  # 0 at trailing edge, 1 at leading edge
            camber = 1 if (0.22 <= c_frac <= 0.82 and u < 0.86) else 0
            ysurf = y_base + camber

            # Color assignment by anatomical wing zone
            if iz >= z_front - 1:
                # Wooden leading-edge spar with brass joints
                if abs(dx - 9.5) <= 0.6 or abs(dx - 18.5) <= 0.6 or dx < 1.5:
                    col = "brass_gold"
                else:
                    col = "walnut_timber" if iz == z_front else "oak_mid"
                vc.set_vox(ix, ysurf, iz, col)
                vc.set_vox(ix, ysurf - 1, iz, "walnut_timber")
            elif iz == z_front - 2 and u < 0.90:
                # Windbell emerald-teal ribbon inside leading spar
                col = "wind_cyan_bright" if (int(dx) % 4 == 0) else "slime_teal"
                vc.set_vox(ix, ysurf, iz, col)
            elif iz == z_back:
                # Scalloped trailing border (emerald + cyan feathers at tips)
                if u >= 0.72:
                    col = "wind_cyan_bright" if (int(dx) % 2 == 0) else "slime_teal"
                else:
                    col = "slime_teal_dark" if (int(dx) % 3 == 0) else "slime_teal"
                vc.set_vox(ix, ysurf, iz, col)
            elif u >= 0.88:
                # Swept wingtip pinion feathers
                col = "wind_cyan_bright" if (iz - z_back) % 2 == 0 else "slime_teal"
                vc.set_vox(ix, ysurf, iz, col)
            else:
                # Warm cream / ivory sail canvas with subtle panel rib shading
                if 2.0 <= dx <= 6.5 and (z_back + 4) <= iz <= (z_front - 4):
                    # Inner Windbell crest chevron motif on upper canopy
                    if abs((iz - (z_back + 6)) - (dx - 2.0) * 0.6) < 0.9:
                        col = "wind_cyan_bright" if dx < 4.5 else "brass_gold"
                    else:
                        col = "ivory_bone"
                elif (int(dx) in (8, 9, 16, 17, 23)) or (iz == z_back + 1):
                    col = "plaster_warm"
                elif (int(dx) + iz) % 7 == 0:
                    col = "plaster_cream"
                else:
                    col = "ivory_bone"
                vc.set_vox(ix, ysurf, iz, col)

        # Exposed wooden wing ribs on the underside at 3 stations per wing
        if int(round(dx - 0.5)) in (8, 15, 22):
            for iz in range(z_back + 1, z_front):
                c_frac = (iz - z_back) / chord_len
                camber = 1 if (0.22 <= c_frac <= 0.82 and u < 0.86) else 0
                ysurf = y_base + camber
                vc.set_vox(ix, ysurf - 1, iz, "oak_mid" if iz % 2 == 0 else "oak_light")

    # 2. Central Wooden Keel Spine, Prow Wind-Gem Crest & Rear Swallowtail Fin (x = 27, 28)
    for ix in (27, 28):
        # Keel spine running from z=4 (rear tail) to z=26 (front prow)
        for iz in range(7, 26):
            vc.set_vox(ix, 13, iz, "walnut_timber")
            vc.set_vox(ix, 14, iz, "oak_mid")
            if 11 <= iz <= 22:
                vc.set_vox(ix, 15, iz, "oak_light" if iz % 2 == 0 else "oak_mid")
        # Front prow beak + Windbell cyan gem + brass mount
        vc.set_vox(ix, 13, 25, "brass_gold")
        vc.set_vox(ix, 14, 25, "brass_gold")
        vc.set_vox(ix, 14, 26, "wind_cyan_bright")
        vc.set_vox(ix, 15, 24, "brass_gold")

        # Rear dorsal rudder / swallowtail fin (z=4..9)
        vc.set_vox(ix, 14, 6, "walnut_timber")
        vc.set_vox(ix, 14, 5, "slime_teal")
        vc.set_vox(ix, 15, 6, "slime_teal")
        vc.set_vox(ix, 15, 5, "wind_cyan_bright")
        vc.set_vox(ix, 16, 5, "brass_gold")
        vc.set_vox(ix, 15, 4, "wind_cyan_bright")

    # Rear swallowtail horizontal stabilizer V-vanes (z=4..8, x=24..31)
    for side in (-1, 1):
        for step in range(4):
            sx = 27 + side * (step + 1) if side < 0 else 28 + side * (step + 1)
            sz = 7 - step
            vc.set_vox(sx, 14, sz, "oak_mid" if step < 2 else "slime_teal")
            vc.set_vox(sx, 14, sz + 1, "slime_teal" if step < 3 else "wind_cyan_bright")

    # 3. Twin Miniature Hanging Copper/Brass Windbells on Wing Trailing Edge (x = 15, x = 40)
    bell_xs = (15, 40)
    for bx in bell_xs:
        zb, _, yb = _wing_bounds_at_x(bx, w)
        bz = zb + 1
        # Brass eyelet on trailing rib
        vc.set_vox(bx, yb - 1, bz, "brass_gold")
        # Cord dropping 2 voxels
        vc.set_vox(bx, yb - 2, bz, "walnut_timber")
        vc.set_vox(bx, yb - 3, bz, "walnut_timber")
        # Bell crown & flared cup (3 voxels tall, 3x3 cross footprint)
        vc.set_vox(bx, yb - 4, bz, "bakery_amber")
        vc.set_vox(bx, yb - 5, bz, "brass_gold")
        for ox_b, oz_b in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            vc.set_vox(bx + ox_b, yb - 5, bz + oz_b, "brass_gold")
            vc.set_vox(bx + ox_b, yb - 6, bz + oz_b, "sunflower_yellow")
        vc.set_vox(bx, yb - 6, bz, "umber_shadow")
        # Clapper + wind-catcher ribbon tag dangling below
        vc.set_vox(bx, yb - 7, bz, "wind_cyan_bright")
        vc.set_vox(bx, yb - 8, bz, "crimson_ribbon")

    # 4. Under-Wing Grip Bar at Origin (y=0, z=16, x=17..38) + Diagonal A-Frame Trapeze Struts
    # Left & Right hand-grip positions sit around x = 18..19 (-0.36m) and x = 36..37 (+0.36m)
    bar_x0, bar_x1 = 17, 39  # 22 voxels = 0.88m wide bar (x_m = -0.44 .. +0.44)
    for ix in range(bar_x0, bar_x1):
        if ix in (17, 38):
            col = "brass_gold"
        elif 18 <= ix <= 21 or 34 <= ix <= 37:
            col = "walnut_timber"  # dark leather-wrapped hand grips
        else:
            col = "oak_mid"
        vc.set_vox(ix, 0, grip_z_vox, col)

    # Front A-frame trapeze struts rising from outer grip bar up to central keel spar (frames face cleanly)
    _draw_line_6conn(vc, (18, 0, grip_z_vox), (27, 13, grip_z_vox + 1), "walnut_timber")
    _draw_line_6conn(vc, (37, 0, grip_z_vox), (28, 13, grip_z_vox + 1), "walnut_timber")
    # Brass collar joints at top & bottom of trapeze
    vc.set_vox(18, 1, grip_z_vox, "brass_gold")
    vc.set_vox(37, 1, grip_z_vox, "brass_gold")
    vc.set_vox(27, 12, grip_z_vox + 1, "brass_gold")
    vc.set_vox(28, 12, grip_z_vox + 1, "brass_gold")

    # Outer rigging braces from bar ends up & outward to outer wing spars (outside head & arm clearance)
    _draw_line_6conn(vc, (17, 0, grip_z_vox), (12, 13, grip_z_vox - 3), "oak_light")
    _draw_line_6conn(vc, (38, 0, grip_z_vox), (43, 13, grip_z_vox - 3), "oak_light")

    n_comp, n_vox = _check_single_6_connected_component(vc.grid)
    if n_comp != 1:
        raise RuntimeError(f"Glider voxel grid must be 1 connected component, got {n_comp} (voxels={n_vox})")

    extra_meta: dict[str, Any] = {
        "name": "风铃镇木骨帆布滑翔翼",
        "display_name": "风铃镇木骨帆布滑翔翼",
        "grip_origin": "bar_center_at_0_0_0",
        "grip_bar_span_m": round((bar_x1 - bar_x0) * VOXEL_SIZE_M, 4),
        "grip_hand_x_offsets_m": [-0.36, 0.36],
        "wing_underside_min_y_m": round(12 * VOXEL_SIZE_M, 4),
        "wing_span_m": round(w * VOXEL_SIZE_M, 4),
        "wing_chord_m": round(d * VOXEL_SIZE_M, 4),
        "front_axis": "+Z (Godot) / -Y (Blender)",
        "tail_axis": "-Z (Godot) / +Y (Blender)",
        "hub_local_pos": [0.0, 0.0, 0.0],
        "chimney_top_pos": None,
        "collider_boxes": [],
    }
    return vc, extra_meta


def build_and_save_glider() -> dict[str, Any]:
    from build_town_expansion_props import verify_srgb_cap  # noqa: E402
    from voxel_mesh_core import build_and_export_voxel_glb, load_palette  # noqa: E402

    palette = load_palette(PALETTE_JSON_PATH)
    PROPS_OUT_DIR.mkdir(parents=True, exist_ok=True)
    t0 = time.perf_counter()

    vc, extra = build_windbell_glider(palette)
    out_glb = PROPS_OUT_DIR / f"{GLIDER_ID}.glb"
    res_glb_path = f"res://assets/voxel_r11/props/{GLIDER_ID}.glb"
    res_meta_path = f"res://assets/voxel_r11/props/{GLIDER_ID}.meta.json"

    meta = build_and_export_voxel_glb(
        vc.grid,
        out_glb,
        GLIDER_ID,
        palette=palette,
        voxel_size_m=VOXEL_SIZE_M,
        origin_voxel=vc.origin_voxel,
        greedy=True,
        extra_meta={
            "category": "props",
            "glb_path": res_glb_path,
            "meta_path": res_meta_path,
            **extra,
        },
    )
    elapsed = round(time.perf_counter() - t0, 4)
    max_srgb = verify_srgb_cap(meta["used_palette_indices"], palette, SRGB_CAP_MAX, GLIDER_ID)
    assert meta["mesh_stats"]["out_of_palette"] == 0, f"{GLIDER_ID}: out_of_palette != 0"
    assert abs(meta["aabb_min"][1] + 0.02) < 1e-4, f"Expected grip bar bottom at y=-0.02m, got {meta['aabb_min'][1]}"

    meta["max_srgb"] = max_srgb
    meta["build_time_s"] = elapsed
    meta["bounds_voxels"] = meta["grid_dims"]
    meta["bounds_meters"] = meta["size_m"]
    meta["triangle_count"] = meta["mesh_stats"]["triangles"]
    meta["vertex_count"] = meta["mesh_stats"]["vertices"]
    meta["out_of_palette"] = meta["mesh_stats"]["out_of_palette"]

    out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    print(
        f"[OK] {GLIDER_ID} | vox={meta['voxel_count']} | tris={meta['triangle_count']} | "
        f"size_m={meta['size_m']} | aabb_min={meta['aabb_min']} aabb_max={meta['aabb_max']} | "
        f"srgb<={max_srgb} | out_of_palette={meta['out_of_palette']} | {elapsed:.3f}s"
    )
    return meta


# ---------------------------------------------------------------------------
# Blender 5.2.1 Multi-Pose & Glider Audit Renderer
# ---------------------------------------------------------------------------


def _blender_audit_worker(tiles_dir: Path) -> None:
    import bpy  # type: ignore
    from mathutils import Euler, Vector  # type: ignore

    tiles_dir.mkdir(parents=True, exist_ok=True)
    aren_glb = CHARS_OUT_DIR / "voxel_aren_rigged.glb"
    aren_meta = json.loads((CHARS_OUT_DIR / "voxel_aren_rigged.meta.json").read_text(encoding="utf-8"))
    glider_glb = PROPS_OUT_DIR / f"{GLIDER_ID}.glb"
    attach_godot = aren_meta.get("glider_attach_local_pos", [0.0, 1.2889, 0.3065])

    def reset_scene(res_x: int = 680, res_y: int = 560) -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = res_x
        scene.render.resolution_y = res_y
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.exposure = 0.05

        world = bpy.data.worlds.new("AuditWorld")
        scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.88, 0.92, 0.96, 1.0)
            bg.inputs[1].default_value = 0.72

        sun_key = bpy.data.lights.new("WarmSunKey", type="SUN")
        sun_key.energy = 2.6
        sun_key.color = (1.0, 0.96, 0.89)
        sun_key.angle = math.radians(3.0)
        key_obj = bpy.data.objects.new("WarmSunKey", sun_key)
        scene.collection.objects.link(key_obj)
        key_obj.rotation_euler = Euler((math.radians(44.0), math.radians(10.0), math.radians(-30.0)), "XYZ")

        sun_fill = bpy.data.lights.new("SkyFill", type="SUN")
        sun_fill.energy = 1.05
        sun_fill.color = (0.82, 0.90, 1.0)
        fill_obj = bpy.data.objects.new("SkyFill", sun_fill)
        scene.collection.objects.link(fill_obj)
        fill_obj.rotation_euler = Euler((math.radians(-28.0), 0.0, math.radians(145.0)), "XYZ")

        sun_rim = bpy.data.lights.new("UnderFill", type="SUN")
        sun_rim.energy = 0.55
        sun_rim.color = (0.96, 0.94, 0.88)
        rim_obj = bpy.data.objects.new("UnderFill", sun_rim)
        scene.collection.objects.link(rim_obj)
        rim_obj.rotation_euler = Euler((math.radians(125.0), 0.0, math.radians(20.0)), "XYZ")

    def fix_materials() -> None:
        for mat in bpy.data.materials:
            if not mat.use_nodes:
                continue
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE":
                    node.interpolation = "Closest"
                    node.extension = "EXTEND"
                elif node.type == "BSDF_PRINCIPLED":
                    if "Roughness" in node.inputs:
                        node.inputs["Roughness"].default_value = 0.88
                    if "Specular IOR Level" in node.inputs:
                        node.inputs["Specular IOR Level"].default_value = 0.15

    def add_checker_floor(z_level: float = -0.002, span: float = 4.0) -> None:
        bpy.ops.mesh.primitive_plane_add(size=span, location=(0.0, 0.0, z_level))
        plane = bpy.context.active_object
        plane.name = "AuditGridFloor"
        mat = bpy.data.materials.new("AuditGridMat")
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Roughness"].default_value = 0.95
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.05
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        checker = nt.nodes.new("ShaderNodeTexChecker")
        checker.inputs["Scale"].default_value = span * 5.0  # 0.20m per checker square
        checker.inputs["Color1"].default_value = (0.76, 0.78, 0.80, 1.0)
        checker.inputs["Color2"].default_value = (0.64, 0.67, 0.71, 1.0)
        nt.links.new(tex_coord.outputs["Object"], checker.inputs["Vector"])
        nt.links.new(checker.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        plane.data.materials.append(mat)

    def add_climb_wall(y_wall: float = -0.45) -> None:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, y_wall - 0.14, 1.05))
        wall = bpy.context.active_object
        wall.name = "AuditClimbWall"
        wall.scale = (1.5, 0.28, 2.10)
        mat = bpy.data.materials.new("AuditClimbWallMat")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (0.64, 0.58, 0.50, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.95
        wall.data.materials.append(mat)

    def import_aren_pose(anim_name: str, frame_pick: int) -> None:
        bpy.ops.import_scene.gltf(filepath=str(aren_glb), disable_bone_shape=True)
        arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        arm.data.pose_position = "POSE"
        if arm.animation_data:
            arm.animation_data.use_nla = False
        act = bpy.data.actions.get(anim_name)
        if act is None and arm.animation_data and arm.animation_data.nla_tracks:
            for tr in arm.animation_data.nla_tracks:
                if tr.name == anim_name and tr.strips:
                    act = tr.strips[0].action
                    break
        if act is None:
            raise RuntimeError(f"Action '{anim_name}' not found in {aren_glb}")
        arm.animation_data.action = act
        if hasattr(arm.animation_data, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
            arm.animation_data.action_slot = act.slots[0]
        bpy.context.scene.frame_set(frame_pick)
        bpy.context.view_layer.update()

    def import_glider(loc_bl: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> None:
        pre = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(glider_glb), disable_bone_shape=True)
        for obj in bpy.data.objects:
            if obj not in pre and obj.parent is None:
                obj.location = Vector(loc_bl)
        bpy.context.view_layer.update()

    def eval_subject_bbox() -> tuple[Vector, Vector]:
        bpy.context.view_layer.update()
        deps = bpy.context.evaluated_depsgraph_get()
        bmin = Vector((1e9, 1e9, 1e9))
        bmax = Vector((-1e9, -1e9, -1e9))
        for obj in bpy.data.objects:
            if obj.type != "MESH" or obj.name.startswith("Audit"):
                continue
            eo = obj.evaluated_get(deps)
            me = eo.to_mesh()
            mw = eo.matrix_world
            for v in me.vertices:
                wp = mw @ v.co
                bmin.x = min(bmin.x, wp.x)
                bmin.y = min(bmin.y, wp.y)
                bmin.z = min(bmin.z, wp.z)
                bmax.x = max(bmax.x, wp.x)
                bmax.y = max(bmax.y, wp.y)
                bmax.z = max(bmax.z, wp.z)
            eo.to_mesh_clear()
        return bmin, bmax

    def snap(cam_dir: Vector, out_png: Path, zoom: float = 1.15, target_offset: Vector | None = None) -> None:
        bmin, bmax = eval_subject_bbox()
        center = 0.5 * (bmin + bmax)
        if target_offset is not None:
            center = center + target_offset
        ext = bmax - bmin
        radius = max(0.35, ext.length * 0.5)
        cam_data = bpy.data.cameras.new("AuditCam")
        cam_data.lens = 48.0
        cam_data.clip_start = 0.02
        cam_data.clip_end = 200.0
        cam_obj = bpy.data.objects.new("AuditCam", cam_data)
        bpy.context.scene.collection.objects.link(cam_obj)
        bpy.context.scene.camera = cam_obj

        dist = radius / math.sin(math.radians(17.5)) * zoom
        cam_obj.location = center + cam_dir.normalized() * dist
        direction = center - cam_obj.location
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)

    glider_loc_bl = (float(attach_godot[0]), -float(attach_godot[2]), float(attach_godot[1]))

    # 1. idle reference (1.60m baseline)
    reset_scene()
    import_aren_pose("idle", 0)
    fix_materials()
    add_checker_floor(-0.002, 4.0)
    snap(Vector((0.55, -1.0, 0.25)), tiles_dir / "00_idle_ref.png", zoom=1.12)

    # 2. jump peak (frame 10 of 20)
    reset_scene()
    import_aren_pose("jump", 10)
    fix_materials()
    add_checker_floor(-0.002, 4.0)
    snap(Vector((0.68, -0.95, 0.24)), tiles_dir / "01_jump_peak.png", zoom=1.14)

    # 3. climb 3/4 rear-side view with wall reference (so camera is on climber's side, never blocked by wall)
    reset_scene()
    import_aren_pose("climb", 6)
    fix_materials()
    add_checker_floor(-0.002, 4.0)
    add_climb_wall(-0.45)
    snap(Vector((0.92, 0.42, 0.26)), tiles_dir / "02_climb_34.png", zoom=1.18, target_offset=Vector((0.0, -0.05, 0.0)))

    # 4. climb strict +90 deg side profile (wall clearance verification)
    reset_scene()
    import_aren_pose("climb", 6)
    fix_materials()
    add_checker_floor(-0.002, 4.0)
    add_climb_wall(-0.45)
    snap(Vector((1.0, 0.0, 0.06)), tiles_dir / "03_climb_side.png", zoom=1.22, target_offset=Vector((0.0, -0.06, 0.0)))

    # 5. glide + glider 3/4 front view
    reset_scene()
    import_aren_pose("glide", 0)
    import_glider(glider_loc_bl)
    fix_materials()
    add_checker_floor(-0.002, 5.0)
    snap(Vector((0.72, -1.0, 0.22)), tiles_dir / "04_glide_34.png", zoom=1.08)

    # 6. glide + glider strict +90 deg side profile (head clearance + bar grip verification)
    reset_scene()
    import_aren_pose("glide", 0)
    import_glider(glider_loc_bl)
    fix_materials()
    add_checker_floor(-0.002, 5.0)
    snap(Vector((1.0, 0.0, 0.05)), tiles_dir / "05_glide_side.png", zoom=1.20)

    # 7. glider standalone top 3/4 view
    reset_scene()
    import_glider((0.0, 0.0, 0.0))
    fix_materials()
    add_checker_floor(-0.18, 4.5)
    snap(Vector((0.55, -0.85, 0.92)), tiles_dir / "06_glider_top.png", zoom=1.02)

    # 8. glider standalone underside 3/4 view (trapeze, grip bar, ribs, hanging windbells)
    reset_scene()
    import_glider((0.0, 0.0, 0.0))
    fix_materials()
    snap(Vector((0.68, -0.95, -0.45)), tiles_dir / "07_glider_under.png", zoom=1.06)


def _load_cjk_font(size: int) -> Any:
    from PIL import ImageFont  # type: ignore

    for fp in (
        PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Medium.ttf",
        Path(r"C:\Windows\Fonts\msyhbd.ttc"),
        Path(r"C:\Windows\Fonts\msyh.ttc"),
        Path(r"C:\Windows\Fonts\simhei.ttf"),
    ):
        if fp.exists():
            try:
                return ImageFont.truetype(str(fp), size)
            except OSError:
                continue
    return ImageFont.load_default()


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    tiles_dir = AUDIT_PNG_PATH.parent / "_tmp_r16_audit"
    tiles_dir.mkdir(parents=True, exist_ok=True)

    cmd = [
        str(blender_exe),
        "-b",
        "--python-exit-code",
        "1",
        "--python",
        str(Path(__file__).resolve()),
        "--",
        "--blender-audit-worker",
        "--tiles-dir",
        str(tiles_dir),
    ]
    print("Launching Blender Round 16 Aren + Glider audit render:", " ".join(cmd))
    subprocess.run(cmd, check=True)

    aren_meta = json.loads((CHARS_OUT_DIR / "voxel_aren_rigged.meta.json").read_text(encoding="utf-8"))
    glider_meta = json.loads((PROPS_OUT_DIR / f"{GLIDER_ID}.meta.json").read_text(encoding="utf-8"))

    cols, rows = 4, 2
    tw, th = 680, 560
    header_h = 86
    sheet = Image.new("RGB", (cols * tw, header_h + rows * th), (242, 238, 230))
    draw = ImageDraw.Draw(sheet)

    f_title = _load_cjk_font(28)
    f_sub = _load_cjk_font(16)
    f_card = _load_cjk_font(19)
    f_small = _load_cjk_font(15)

    draw.rectangle([0, 0, cols * tw, header_h], fill=(34, 38, 44))
    title_txt = (
        f"Round 16 艾伦 7动作骨骼扩展 & 风铃滑翔翼联审 | Aren tris={aren_meta['mesh_stats']['triangles']:,} "
        f"| Glider tris={glider_meta['triangle_count']:,} | VOXEL_SIZE=0.04m"
    )
    sub_txt = (
        f"Animations={aren_meta['animations']} | "
        f"Climb振幅(手/脚)={aren_meta.get('climb_hand_vertical_amplitude_m', 0):.2f}m / {aren_meta.get('climb_foot_vertical_amplitude_m', 0):.2f}m (>=0.35m) | "
        f"Glide握把挂点={aren_meta.get('glider_attach_local_pos')} | out_of_palette=0"
    )
    draw.text((24, 12), title_txt, fill=(248, 240, 224), font=f_title)
    draw.text((24, 50), sub_txt, fill=(186, 222, 212), font=f_sub)

    panels = [
        ("00_idle_ref.png", "1. idle 参照身高 (1.60m / 1.07s)", "原有 4 动作完整保留 · 正面朝向 Godot +Z"),
        ("01_jump_peak.png", "2. jump 最高点 (0.67s / 20f)", "微倾躯干 · 左膝高提 · 右腿后曲 · 左臂上举右臂持剑平衡"),
        ("02_climb_34.png", "3. climb 爬墙瞬间 3/4 (0.80s / 24f)", "左右手与对侧膝交替攀爬 · 长剑背负不挡手"),
        ("03_climb_side.png", "4. climb 贴墙侧面轮廓验证", "验证头/躯/膝贴墙面 (-Y) 无穿模 · 手脚上下起伏 >=0.35m"),
        ("04_glide_34.png", "5. glide + 风铃滑翔翼 3/4 正面 (1.00s)", "前倾 21° · 双手抓牢横杆 · 双腿后屈微摆"),
        ("05_glide_side.png", "6. glide + 滑翔翼侧面轮廓验证", "验证头顶与翼腹净空安全 · 握杆居中对齐 · 长剑背负"),
        ("06_glider_top.png", "7. voxel_windbell_glider 俯视 3/4 特写", f"翼展 {glider_meta['wing_span_m']:.2f}m × 弦深 {glider_meta['wing_chord_m']:.2f}m · 木脊帆布翠青金镶边"),
        ("07_glider_under.png", "8. voxel_windbell_glider 仰视 3/4 特写", "翼肋龙骨 · V型吊架与原点握杆 (0,0,0) · 双尾缘铜铃吊坠"),
    ]

    for idx, (fname, lbl, sub) in enumerate(panels):
        r = idx // cols
        c = idx % cols
        x0 = c * tw
        y0 = header_h + r * th
        tile_path = tiles_dir / fname
        if tile_path.exists():
            im = Image.open(tile_path).convert("RGB")
            sheet.paste(im, (x0, y0))
        draw.rectangle([x0, y0, x0 + tw - 1, y0 + th - 1], outline=(82, 88, 96), width=2)
        draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 58], fill=(32, 36, 42))
        draw.text((x0 + 12, y0 + 7), lbl, fill=(250, 226, 154), font=f_card)
        draw.text((x0 + 12, y0 + 34), sub, fill=(214, 224, 232), font=f_small)

    sheet.save(AUDIT_PNG_PATH, "PNG")
    for p in tiles_dir.glob("*.png"):
        p.unlink()
    tiles_dir.rmdir()
    print(f"[AUDIT PNG] Saved -> {AUDIT_PNG_PATH}")
    return AUDIT_PNG_PATH


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Windbell Hamlet Wind Glider (Round 16).")
    parser.add_argument("--audit-render", action="store_true", help="Render 4x2 Blender audit sheet.")
    parser.add_argument("--render-only", action="store_true", help="Only render audit sheet.")
    parser.add_argument("--blender-exe", type=Path, default=DEFAULT_BLENDER_EXE)
    parser.add_argument("--blender-audit-worker", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("--tiles-dir", type=Path, default=None, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.blender_audit_worker:
        _blender_audit_worker(args.tiles_dir)
        return

    if not args.render_only:
        build_and_save_glider()
    if args.audit_render or args.render_only:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
