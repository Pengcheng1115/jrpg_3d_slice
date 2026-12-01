#!/usr/bin/env python3
"""Render Blender EEVEE Visual Audit Sheets (6-view exterior + cutaway 1F/2F + floorplans) for Round 23 hollow buildings.

Usage:
    python tools/round23/render_hollow_audit_r23.py
"""

from __future__ import annotations

import json
import math
import subprocess
import sys
from pathlib import Path
from typing import Any

PROJECT_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")
SPEC_JSON = PROJECT_ROOT / "deliverables" / "round23" / "hollow_geometry_spec.json"
OUT_DIR = PROJECT_ROOT / "deliverables" / "round23" / "hollow_audit"
SCRATCH_PANELS = OUT_DIR / "_panels"


BLENDER_WORKER_CODE = r'''
import json, math, sys
from pathlib import Path
import bmesh, bpy
from mathutils import Euler, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
spec_path = Path(argv[0])
panels_dir = Path(argv[1])
project_root = Path(argv[2])

spec_doc = json.loads(spec_path.read_text(encoding="utf-8"))


def res_to_path(res_str: str) -> Path:
    assert res_str.startswith("res://")
    return project_root / "godot_project" / res_str[len("res://"):]


def setup_scene(res_x: int, res_y: int, ortho: bool = False) -> tuple:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.08

    world = bpy.data.worlds.new("AuditWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.82, 0.85, 0.90, 1.0)
        bg.inputs["Strength"].default_value = 0.78

    key_d = bpy.data.lights.new("KeySun", "SUN")
    key_d.energy = 2.6
    key_d.color = (1.0, 0.96, 0.88)
    key_o = bpy.data.objects.new("KeySun", key_d)
    key_o.rotation_euler = Euler((math.radians(48.0), math.radians(12.0), math.radians(-38.0)), "XYZ")
    scene.collection.objects.link(key_o)

    fill_d = bpy.data.lights.new("FillSun", "SUN")
    fill_d.energy = 1.15
    fill_d.color = (0.86, 0.92, 1.0)
    fill_o = bpy.data.objects.new("FillSun", fill_d)
    fill_o.rotation_euler = Euler((math.radians(58.0), math.radians(-12.0), math.radians(142.0)), "XYZ")
    scene.collection.objects.link(fill_o)

    # Soft upward interior bounce light so interior cutaway wainscoting & joists stay readable
    bounce_d = bpy.data.lights.new("BounceLight", "SUN")
    bounce_d.energy = 0.45
    bounce_d.color = (1.0, 0.95, 0.86)
    bounce_o = bpy.data.objects.new("BounceLight", bounce_d)
    bounce_o.rotation_euler = Euler((math.radians(160.0), 0.0, 0.0), "XYZ")
    scene.collection.objects.link(bounce_o)

    # Studio ground plane at Z=-0.004
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=14.0)
    fme = bpy.data.meshes.new("StudioFloor")
    bm.to_mesh(fme)
    bm.free()
    fo = bpy.data.objects.new("StudioFloor", fme)
    fo.location = (0.0, 0.0, -0.004)
    scene.collection.objects.link(fo)
    fmat = bpy.data.materials.new("FloorMat")
    fmat.use_nodes = True
    bsdf = fmat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.64, 0.60, 0.53, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.95
    fo.data.materials.append(fmat)

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.type = "ORTHO" if ortho else "PERSP"
    cam_d.lens = 42.0
    cam_d.clip_start = 0.1
    cam_d.clip_end = 400.0
    cam_o = bpy.data.objects.new("Cam", cam_d)
    scene.collection.objects.link(cam_o)
    scene.camera = cam_o
    return scene, cam_o


def load_parts(bentry: dict) -> dict[str, list]:
    part_objs = {}
    for pname, pinfo in bentry["parts"].items():
        glb = res_to_path(pinfo["glb_path"])
        pre = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(glb))
        added = [o for o in bpy.data.objects if o not in pre and o.type == "MESH"]
        part_objs[pname] = added
    for mat in bpy.data.materials:
        if mat and mat.use_nodes and mat.node_tree:
            for nd in mat.node_tree.nodes:
                if nd.type == "TEX_IMAGE":
                    nd.interpolation = "Closest"
                    nd.extension = "EXTEND"
    return part_objs


def set_hidden(part_objs: dict[str, list], hide_names: set[str]) -> None:
    for pname, objs in part_objs.items():
        h = pname in hide_names
        for o in objs:
            o.hide_render = h
            o.hide_viewport = h


def render_cam(scene, cam_o, center: Vector, yaw_d: float, elev_d: float, dist: float, out_png: Path, ortho_scale: float | None = None) -> None:
    if ortho_scale is not None:
        cam_o.data.ortho_scale = ortho_scale
    yaw = math.radians(yaw_d)
    elev = math.radians(elev_d)
    dx = math.sin(yaw) * math.cos(elev)
    dy = -math.cos(yaw) * math.cos(elev)
    dz = math.sin(elev)
    cam_o.location = center + Vector((dx, dy, dz)) * dist
    direction = (center - cam_o.location).normalized()
    up_hint = Vector((0.0, 1.0, 0.0)) if elev_d >= 89.0 else Vector((0.0, 0.0, 1.0))
    # For vertical top-down view, build rotation so -Y Blender (+Z Godot front) points DOWN in image
    if elev_d >= 89.0:
        cam_o.rotation_euler = (0.0, 0.0, 0.0)
    else:
        cam_o.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    out_png.parent.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(out_png)
    bpy.ops.render.render(write_still=True)


for aid, bentry in spec_doc["buildings"].items():
    bdir = panels_dir / aid
    bdir.mkdir(parents=True, exist_ok=True)
    mn = bentry["aabb_min_local"]
    mx = bentry["aabb_max_local"]
    # Convert Godot (x,y,z) -> Blender (x, -z, y)
    c_ext = Vector((0.5 * (mn[0] + mx[0]), -0.5 * (mn[2] + mx[2]), 0.5 * (mn[1] + mx[1])))
    sz_ext = Vector((mx[0] - mn[0], mx[2] - mn[2], mx[1] - mn[1]))
    rad = max(1.0, sz_ext.length * 0.5)

    # 1. Perspective views (6 exterior + 2 cutaway interiors)
    scene, cam_o = setup_scene(768, 640, ortho=False)
    part_objs = load_parts(bentry)
    in_b = bentry["inner_bounds_local"]
    c_1f = Vector((0.5 * (in_b["x0"] + in_b["x1"]), -0.5 * (in_b["z0"] + in_b["z1"]), 1.45))
    c_2f = Vector((0.5 * (in_b["x0"] + in_b["x1"]), -0.5 * (in_b["z0"] + in_b["z1"]), 4.10))

    # Warm interior fill point lights so real open windows & doorways clearly showcase lit interiors from outside
    int_lights = []
    for lname, loc_z in (("IntLight1F", 2.25), ("IntLight2F", 5.05)):
        ld = bpy.data.lights.new(lname, "POINT")
        ld.energy = 180.0
        ld.color = (1.0, 0.90, 0.72)
        ld.shadow_soft_size = 0.35
        lo = bpy.data.objects.new(lname, ld)
        lo.location = (c_1f.x, c_1f.y, loc_z)
        scene.collection.objects.link(lo)
        int_lights.append(lo)

    # 6-view exterior (eye-level 6 deg elevation on cardinal views so see-through windows look across lit rooms)
    set_hidden(part_objs, set())
    for vname, yaw_d, elev_d in [
        ("front_pZ", 0.0, 6.0),
        ("right_pX", 90.0, 6.0),
        ("back_nZ", 180.0, 6.0),
        ("left_nX", 270.0, 6.0),
        ("iso_FR", 44.0, 28.0),
        ("iso_BL", 222.0, 28.0),
    ]:
        render_cam(scene, cam_o, c_ext, yaw_d, elev_d, rad * 2.55, bdir / f"{vname}.png")

    for lo in int_lights:
        lo.hide_render = True

    # 1F cutaway interior
    hide_1f = {"roof", "floor_2f_slab", "wall_2f_stub", "wall_2f_north", "wall_2f_south", "wall_2f_west", "wall_2f_east", "wall_1f_south", "wall_1f_west"}
    if "exterior_stair_balcony" in part_objs:
        hide_1f.add("exterior_stair_balcony")
    if "exterior_balcony_2f" in part_objs:
        hide_1f.add("exterior_balcony_2f")
    set_hidden(part_objs, hide_1f)
    render_cam(scene, cam_o, c_1f, -38.0, 38.0, rad * 1.75, bdir / "cutaway_1f.png")

    # 2F cutaway interior
    hide_2f = {"roof", "wall_2f_south", "wall_2f_west"}
    set_hidden(part_objs, hide_2f)
    render_cam(scene, cam_o, c_2f, -38.0, 40.0, rad * 1.85, bdir / "cutaway_2f.png")

    # 2. Top-down orthographic floorplans (1F & 2F)
    scene_o, cam_oo = setup_scene(768, 768, ortho=True)
    part_objs_o = load_parts(bentry)
    ortho_w = max(sz_ext.x, sz_ext.y) + 1.2
    c_plan = Vector((0.5 * (mn[0] + mx[0]), -0.5 * (mn[2] + mx[2]), 0.0))

    set_hidden(part_objs_o, hide_1f)
    render_cam(scene_o, cam_oo, c_plan, 0.0, 90.0, 20.0, bdir / "plan_1f.png", ortho_scale=ortho_w)

    set_hidden(part_objs_o, hide_2f)
    render_cam(scene_o, cam_oo, c_plan, 0.0, 90.0, 20.0, bdir / "plan_2f.png", ortho_scale=ortho_w)
'''


def compose_sheets(spec_doc: dict[str, Any]) -> list[str]:
    from PIL import Image, ImageDraw

    outputs: list[str] = []
    for aid, bentry in spec_doc["buildings"].items():
        bdir = SCRATCH_PANELS / aid
        inv = bentry["verified_invariants"]

        # 1. Primary 2x2 Audit Sheet (front, iso exterior, 1F cutaway, 2F cutaway)
        pw, ph = 768, 640
        sheet = Image.new("RGB", (pw * 2, ph * 2), (24, 25, 29))
        draw = ImageDraw.Draw(sheet)
        panels_4 = [
            ("front_pZ", f"{aid} | Front (+Z) Exterior"),
            ("iso_FR", f"{aid} | Iso Front-Right Exterior"),
            ("cutaway_1f", f"{aid} | 1F Cutaway Interior (H_stair={inv['interior_stair_min_headroom_m']}m)"),
            ("cutaway_2f", f"{aid} | 2F Cutaway Interior (H_balc={inv['balcony_min_headroom_m']}m)"),
        ]
        for idx, (fname, title) in enumerate(panels_4):
            im = Image.open(bdir / f"{fname}.png").convert("RGB")
            gx, gy = (idx % 2) * pw, (idx // 2) * ph
            sheet.paste(im, (gx, gy))
            draw.rectangle([gx, gy, gx + 480, gy + 28], fill=(20, 22, 26))
            draw.text((gx + 10, gy + 7), title, fill=(246, 244, 238))
        out_audit = OUT_DIR / f"{aid}_audit_sheet.png"
        sheet.save(out_audit)
        outputs.append(str(out_audit))

        # 2. 6-View Exterior Sheet
        sheet6 = Image.new("RGB", (pw * 3, ph * 2), (24, 25, 29))
        draw6 = ImageDraw.Draw(sheet6)
        for idx, vname in enumerate(["front_pZ", "right_pX", "back_nZ", "left_nX", "iso_FR", "iso_BL"]):
            im = Image.open(bdir / f"{vname}.png").convert("RGB")
            gx, gy = (idx % 3) * pw, (idx // 3) * ph
            sheet6.paste(im, (gx, gy))
            draw6.rectangle([gx, gy, gx + 280, gy + 28], fill=(20, 22, 26))
            draw6.text((gx + 10, gy + 7), f"{aid} | {vname}", fill=(246, 244, 238))
        out_6 = OUT_DIR / f"{aid}_6view.png"
        sheet6.save(out_6)
        outputs.append(str(out_6))

        # 3. 1F / 2F Top-Down Ortho Floorplan Sheet
        fw, fh = 768, 768
        plan = Image.new("RGB", (fw * 2, fh), (24, 25, 29))
        drawp = ImageDraw.Draw(plan)
        for idx, (fname, title) in enumerate([
            ("plan_1f", f"{aid} | 1F Top-Down Floorplan"),
            ("plan_2f", f"{aid} | 2F Top-Down Floorplan"),
        ]):
            im = Image.open(bdir / f"{fname}.png").convert("RGB")
            gx = idx * fw
            plan.paste(im, (gx, 0))
            drawp.rectangle([gx, 0, gx + 360, 28], fill=(20, 22, 26))
            drawp.text((gx + 10, 7), title, fill=(246, 244, 238))
        out_plan = OUT_DIR / f"{aid}_floorplan.png"
        plan.save(out_plan)
        outputs.append(str(out_plan))

    return outputs


def main() -> int:
    if not SPEC_JSON.exists():
        raise FileNotFoundError(f"Missing {SPEC_JSON}; run build_hollow_buildings_r23.py first.")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    tmp_py = OUT_DIR / "_blender_render_worker.py"
    tmp_py.write_text(BLENDER_WORKER_CODE, encoding="utf-8")
    try:
        cmd = [
            str(DEFAULT_BLENDER_EXE),
            "--background",
            "--factory-startup",
            "--python-exit-code",
            "1",
            "--python",
            str(tmp_py),
            "--",
            str(SPEC_JSON),
            str(SCRATCH_PANELS),
            str(PROJECT_ROOT),
        ]
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
        if proc.returncode != 0:
            raise RuntimeError(f"Blender render failed:\n{proc.stdout}\n{proc.stderr}")
    finally:
        if tmp_py.exists():
            tmp_py.unlink()

    spec_doc = json.loads(SPEC_JSON.read_text(encoding="utf-8"))
    sheets = compose_sheets(spec_doc)
    print(json.dumps({"audit_sheets": sheets}, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
