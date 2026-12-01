#!/usr/bin/env python3
"""Render 4-side + 2-isometric 6-view inspection sheets for all 12 Route B buildings in Blender
so every exterior staircase, stoop, balcony, and 2F door can be visually inventoried."""

import json
import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Vector

PROJECT_ROOT = Path(r"C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice")
VOX_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round21_expanded" / "buildings_vox"
OUT_DIR = PROJECT_ROOT / "deliverables" / "round22" / "stair_audit_renders"
OUT_DIR.mkdir(parents=True, exist_ok=True)

BUILDINGS = [
    "b_house_01", "b_house_02", "b_house_03", "b_house_04", "b_house_05", "b_house_06",
    "b_cliff_stilt_a", "b_cliff_carved_b", "b_cliff_gatehouse_c",
    "b_mill_house", "b_harbor_warehouse", "b_chapel_summit",
]

# Angles in Godot yaw around Y (+Z front, +X right, -Z back, -X left) -> Blender Z-up
VIEWS = [
    ("front_pZ", 0.0, 20.0),
    ("right_pX", 90.0, 20.0),
    ("back_nZ", 180.0, 20.0),
    ("left_nX", 270.0, 20.0),
    ("iso_FR", 40.0, 32.0),
    ("iso_BL", 220.0, 32.0),
]

def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("AuditWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.86, 0.89, 0.94, 1.0)
        bg.inputs[1].default_value = 0.85

    # Two directional sun lights for even shadow-free inspection
    for name, rot_deg, energy, col in [
        ("SunKey", (45, 0, 35), 2.2, (1.0, 0.96, 0.90)),
        ("SunFill", (45, 0, 215), 1.4, (0.88, 0.93, 1.0)),
    ]:
        ldata = bpy.data.lights.new(name, type="SUN")
        ldata.energy = energy
        ldata.color = col
        lobj = bpy.data.objects.new(name, ldata)
        lobj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        scene.collection.objects.link(lobj)

    cam_data = bpy.data.cameras.new("AuditCam")
    cam_data.lens = 42.0
    cam_obj = bpy.data.objects.new("AuditCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    return scene, cam_obj

def point_camera(cam_obj, target: Vector, yaw_deg: float, elev_deg: float, dist: float):
    # Godot +Z (front) maps to Blender -Y; Godot +X (right) maps to Blender +X; Godot +Y (up) maps to Blender +Z
    yr = math.radians(yaw_deg)
    er = math.radians(elev_deg)
    # In Godot: dir = (sin(yr), 0, cos(yr)) -> in Blender: (sin(yr), -cos(yr), 0)
    horiz = math.cos(er)
    dx = math.sin(yr) * horiz
    dy = -math.cos(yr) * horiz
    dz = math.sin(er)
    cam_obj.location = target + Vector((dx, dy, dz)) * dist
    direction = (target - cam_obj.location).normalized()
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

def main():
    scene, cam_obj = setup_scene()
    manifest = {}
    for bid in BUILDINGS:
        glb = VOX_DIR / f"{bid}_r21_vox.glb"
        if not glb.exists():
            print(f"[MISS] {glb}")
            continue
        # Remove previous mesh objects
        for o in list(bpy.data.objects):
            if o.type == "MESH" or o.type == "EMPTY":
                bpy.data.objects.remove(o, do_unlink=True)
        bpy.ops.import_scene.gltf(filepath=str(glb))
        meshes = [o for o in bpy.data.objects if o.type == "MESH"]
        # Compute world bbox
        mins = Vector((1e9, 1e9, 1e9))
        maxs = Vector((-1e9, -1e9, -1e9))
        for o in meshes:
            for c in o.bound_box:
                wc = o.matrix_world @ Vector(c)
                mins.x = min(mins.x, wc.x); mins.y = min(mins.y, wc.y); mins.z = min(mins.z, wc.z)
                maxs.x = max(maxs.x, wc.x); maxs.y = max(maxs.y, wc.y); maxs.z = max(maxs.z, wc.z)
        center = (mins + maxs) * 0.5
        size = maxs - mins
        radius = max(size.x, size.y, size.z) * 0.5
        dist = radius * 2.85
        manifest[bid] = {
            "blender_min": [round(mins.x, 3), round(mins.y, 3), round(mins.z, 3)],
            "blender_max": [round(maxs.x, 3), round(maxs.y, 3), round(maxs.z, 3)],
            "godot_whd": [round(size.x, 3), round(size.z, 3), round(size.y, 3)],
            "views": [],
        }
        bdir = OUT_DIR / bid
        bdir.mkdir(parents=True, exist_ok=True)
        for vname, yaw, elev in VIEWS:
            point_camera(cam_obj, center, yaw, elev, dist)
            out_png = bdir / f"{bid}_{vname}.png"
            scene.render.filepath = str(out_png)
            bpy.ops.render.render(write_still=True)
            manifest[bid]["views"].append(str(out_png))
        print(f"[RENDERED] {bid} ({size.x:.2f}x{size.z:.2f}x{size.y:.2f}m)")
    (OUT_DIR / "render_manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print("[DONE] Rendered all 12 buildings 6 views each.")

if __name__ == "__main__":
    main()
