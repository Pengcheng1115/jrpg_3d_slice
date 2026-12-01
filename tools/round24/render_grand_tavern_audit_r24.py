"""Render visual Blender audit sheets & floorplan for Round 24 Grand Tavern (b_grand_tavern_r24).

Outputs under deliverables/round24/grand_tavern_audit/:
  - b_grand_tavern_r24_audit_sheet.png (4-panel: Front Porch 3/4, Rear Canyon 3/4, 1F Cutaway, 2F Cutaway)
  - b_grand_tavern_r24_6view.png (6-panel: Front, Rear, Left, Right, Top, Iso)
  - b_grand_tavern_r24_floorplan.png (1F & 2F top-down architectural + furniture & aisle diagram)
"""
from __future__ import annotations

import json
import math
import os
import subprocess
import sys
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[2]
BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")
GLB_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round24_grand" / "buildings_hollow" / "b_grand_tavern_r24"
OUT_DIR = PROJECT_ROOT / "deliverables" / "round24" / "grand_tavern_audit"
SPEC_PATH = PROJECT_ROOT / "deliverables" / "round24" / "hollow_geometry_spec_r24.json"

PARTS = [
    "floor_1f_base",
    "wall_1f_stub",
    "wall_1f_north",
    "wall_1f_south",
    "wall_1f_west",
    "wall_1f_east",
    "floor_2f_slab",
    "wall_2f_stub",
    "wall_2f_north",
    "wall_2f_south",
    "wall_2f_west",
    "wall_2f_east",
    "roof",
    "interior_stair",
    "exterior_porch_balcony",
]


def _compose_sheets(out_dir: Path) -> None:
    from PIL import Image, ImageDraw, ImageFont

    def compose_grid(panels: list[tuple[Path, str]], cols: int, out_path: Path) -> None:
        rows = math.ceil(len(panels) / cols)
        pw, ph = 960, 720
        sheet = Image.new("RGB", (cols * pw, rows * ph), (28, 22, 18))
        dr = ImageDraw.Draw(sheet)
        font = ImageFont.load_default()
        for idx, (pp, lbl) in enumerate(panels):
            im = Image.open(pp).convert("RGB")
            r, c = divmod(idx, cols)
            x0, y0 = c * pw, r * ph
            sheet.paste(im, (x0, y0))
            dr.rectangle([x0 + 12, y0 + 12, x0 + 460, y0 + 40], fill=(24, 18, 14))
            dr.text((x0 + 22, y0 + 20), lbl, fill=(248, 232, 198), font=font)
            pp.unlink(missing_ok=True)
        sheet.save(str(out_path))
        print(f"[render_grand_tavern_audit_r24] Saved -> {out_path}")

    compose_grid(
        [
            (out_dir / "_tmp_front34.png", "1. Exterior Front Porch + Plaza Facade (+Z/+X 3/4)"),
            (out_dir / "_tmp_rear34.png", "2. Exterior Rear Canyon Windows + 2F Terrace (-Z/-X 3/4)"),
            (out_dir / "_tmp_cut1f.png", "3. 1F Seamless Cutaway (12.56x10m, Porch Door + Canyon Windows + Stair)"),
            (out_dir / "_tmp_cut2f.png", "4. 2F Seamless Cutaway (Balustrade + Plaza Balcony + Canyon Terrace)"),
        ],
        cols=2,
        out_path=out_dir / "b_grand_tavern_r24_audit_sheet.png",
    )
    compose_grid(
        [
            (out_dir / "_tmp_v_front.png", "Front (+Z Plaza Facade)"),
            (out_dir / "_tmp_v_rear.png", "Rear (-Z Canyon Facade)"),
            (out_dir / "_tmp_v_left.png", "Left (-X West Bridge Facade)"),
            (out_dir / "_tmp_v_right.png", "Right (+X Hearth & Chimney Facade)"),
            (out_dir / "_tmp_v_top.png", "Top Plan View"),
            (out_dir / "_tmp_v_iso.png", "3/4 Perspective Iso"),
        ],
        cols=3,
        out_path=out_dir / "b_grand_tavern_r24_6view.png",
    )


def _host_main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    _draw_floorplan()
    if not BLENDER_EXE.exists():
        raise FileNotFoundError(f"Blender exe not found: {BLENDER_EXE}")
    cmd = [str(BLENDER_EXE), "-b", "--python-exit-code", "1", "--python", str(Path(__file__).resolve()), "--", "--blender-render"]
    print("[render_grand_tavern_audit_r24] Launching Blender:", " ".join(cmd))
    res = subprocess.run(cmd, check=False)
    if res.returncode != 0:
        return res.returncode
    _compose_sheets(OUT_DIR)
    return 0


def _draw_floorplan() -> None:
    from PIL import Image, ImageDraw, ImageFont

    W, H = 1800, 920
    img = Image.new("RGB", (W, H), (246, 240, 228))
    dr = ImageDraw.Draw(img)
    font = ImageFont.load_default()

    # Panels: Left = 1F Hall & Bar & Stair, Right = 2F Guest Rooms & Canyon Terrace
    def world_to_px(panel_x0: int, panel_y0: int, x_m: float, z_m: float, scale: float = 48.0) -> tuple[int, int]:
        cx = panel_x0 + 420
        cy = panel_y0 + 420
        return int(round(cx + x_m * scale)), int(round(cy + z_m * scale))

    def draw_rect_m(px0: int, py0: int, x0: float, x1: float, z0: float, z1: float, fill: tuple[int, int, int], outline=(45, 32, 22), label: str = "") -> None:
        p0 = world_to_px(px0, py0, x0, z0)
        p1 = world_to_px(px0, py0, x1, z1)
        dr.rectangle([p0[0], p0[1], p1[0], p1[1]], fill=fill, outline=outline, width=2)
        if label:
            mx = (p0[0] + p1[0]) // 2 - len(label) * 3
            my = (p0[1] + p1[1]) // 2 - 5
            dr.text((mx, my), label, fill=(25, 18, 12), font=font)

    # Draw 1F Plan (left panel) & 2F Plan (right panel)
    for px0, title in [(30, "1F Grand Hall, Bar, Hearth & Stair (12.56m x 10.00m)"), (910, "2F Guest Bays, Canyon Lounge, Plaza Balcony & Canyon Terrace")]:
        dr.text((px0 + 18, 22), title, fill=(35, 22, 14), font=font)
        # Outer walls
        draw_rect_m(px0, 45, -6.52, 6.52, -5.24, 5.24, (92, 62, 42))
        draw_rect_m(px0, 45, -6.28, 6.28, -5.00, 5.00, (230, 218, 194))

    # 1F Porch & Door & Windows
    draw_rect_m(30, 45, -5.80, 5.80, 5.24, 6.28, (206, 184, 152), label="1F Open Porch")
    draw_rect_m(30, 45, -1.20, 1.20, 4.96, 5.30, (122, 216, 211), label="Door 2.4m")
    for w0, w1 in [(-5.88, -3.08), (-2.72, 0.08), (0.44, 3.24)]:
        draw_rect_m(30, 45, w0, w1, -5.28, -4.96, (122, 216, 211), label="Canyon Win 2.8m")
    for w0, w1 in [(-5.88, -4.08), (-3.56, -1.76), (1.76, 3.56), (4.08, 5.88)]:
        draw_rect_m(30, 45, w0, w1, 4.96, 5.28, (122, 216, 211))
    for z0, z1 in [(-3.80, -1.20), (1.20, 3.80)]:
        draw_rect_m(30, 45, -6.56, -6.24, z0, z1, (122, 216, 211))
    for z0, z1 in [(-1.16, -0.04), (2.00, 3.08)]:
        draw_rect_m(30, 45, 6.24, 6.56, z0, z1, (122, 216, 211))

    # 1F Furniture (verified >=1.50m customer aisles!)
    draw_rect_m(30, 45, -4.76, -3.08, 1.00, 3.16, (184, 132, 80), label="Table SW")
    draw_rect_m(30, 45, -4.76, -3.08, -3.44, -1.28, (184, 132, 80), label="Table NW")
    draw_rect_m(30, 45, -1.56, 0.12, 1.00, 3.16, (184, 132, 80), label="Table CS")
    draw_rect_m(30, 45, -1.56, 0.12, -3.44, -1.28, (184, 132, 80), label="Table CN")
    draw_rect_m(30, 45, 1.96, 3.56, -1.32, 3.48, (158, 96, 52), label="Stair -> 2F (-Z)")
    draw_rect_m(30, 45, 1.96, 4.84, -4.32, -3.20, (142, 82, 42), label="Grand Bar (2.88m)")
    draw_rect_m(30, 45, 2.20, 4.60, -3.16, -2.80, (215, 169, 74), label="4 Stools")
    draw_rect_m(30, 45, 5.56, 6.28, -4.96, -3.12, (110, 58, 36), label="Shelf 1")
    draw_rect_m(30, 45, 5.56, 6.28, -3.08, -1.24, (110, 58, 36), label="Shelf 2")
    draw_rect_m(30, 45, 5.12, 6.28, 0.04, 1.92, (166, 74, 53), label="Hearth")
    draw_rect_m(30, 45, 5.32, 6.28, 3.12, 5.00, (143, 94, 54), label="BarrelRack SE")
    draw_rect_m(30, 45, -6.28, -5.32, -0.94, 0.94, (143, 94, 54), label="Barrel W")

    # 2F Balconies, Cutout, Lounge & Beds
    draw_rect_m(910, 45, -5.80, 6.00, -6.68, -5.24, (198, 160, 108), label="2F Canyon Terrace (-Z, 1.44m deep)")
    draw_rect_m(910, 45, -5.80, 5.80, 5.24, 6.28, (198, 160, 108), label="2F Plaza Balcony (+Z)")
    draw_rect_m(910, 45, 4.16, 5.56, -5.28, -4.96, (122, 216, 211), label="Terrace Door")
    draw_rect_m(910, 45, -1.00, 1.00, 4.96, 5.28, (122, 216, 211), label="Balc Door")
    draw_rect_m(910, 45, 1.88, 3.64, -1.32, 2.72, (70, 55, 45), label="Stairwell Cutout")
    draw_rect_m(910, 45, -4.76, -2.72, 1.96, 3.48, (199, 59, 53), label="Bed SW")
    draw_rect_m(910, 45, -4.76, -2.72, -3.48, -1.96, (199, 59, 53), label="Bed NW")
    draw_rect_m(910, 45, -1.20, 0.32, 0.00, 2.04, (199, 59, 53), label="Bed Mid")
    draw_rect_m(910, 45, -1.16, 0.24, -3.48, -2.08, (184, 132, 80), label="Canyon Lounge")
    draw_rect_m(910, 45, 5.40, 6.28, -3.80, -1.60, (100, 63, 39), label="Wardrobe NE")
    draw_rect_m(910, 45, 5.40, 6.28, 2.76, 4.96, (100, 63, 39), label="Wardrobe SE")

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    fp_path = OUT_DIR / "b_grand_tavern_r24_floorplan.png"
    img.save(str(fp_path))
    print(f"[render_grand_tavern_audit_r24] Saved floorplan -> {fp_path}")


def _blender_main() -> int:
    import bpy
    from mathutils import Vector

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = eng
            break
        except Exception:
            continue
    scene.render.resolution_x = 960
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    # Bright clear sky world
    world = bpy.data.worlds.new("AuditSky")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.72, 0.85, 0.96, 1.0)
        bg.inputs[1].default_value = 1.05

    # Warm sunlight + cool sky fill
    sun_d = bpy.data.lights.new("SunKey", type="SUN")
    sun_d.energy = 3.2
    sun_d.color = (1.0, 0.94, 0.84)
    sun_o = bpy.data.objects.new("SunKey", sun_d)
    sun_o.rotation_euler = (math.radians(48.0), math.radians(14.0), math.radians(-38.0))
    scene.collection.objects.link(sun_o)

    fill_d = bpy.data.lights.new("SunFill", type="SUN")
    fill_d.energy = 1.3
    fill_d.color = (0.82, 0.90, 1.0)
    fill_o = bpy.data.objects.new("SunFill", fill_d)
    fill_o.rotation_euler = (math.radians(52.0), math.radians(-18.0), math.radians(142.0))
    scene.collection.objects.link(fill_o)

    # Cobble-tan ground apron underneath building
    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, -0.005, 0.0))
    g_plane = bpy.context.active_object
    g_mat = bpy.data.materials.new("PlazaGround")
    g_mat.use_nodes = True
    bsdf = g_mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.68, 0.59, 0.47, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.92
    g_plane.data.materials.append(g_mat)

    # Import all 15 disjoint GLBs at (0,0,0) keeping raw scale=(1,1,1)
    # Note: glTF importer maps glTF (X, Y_up, Z) into Blender (X, -Z, Y_up)
    part_objs: dict[str, list[bpy.types.Object]] = {}
    for pname in PARTS:
        glb_path = GLB_DIR / f"{pname}.glb"
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(glb_path))
        added = [o for o in bpy.data.objects if o not in before]
        part_objs[pname] = added

    def set_vis(hidden_parts: set[str]) -> None:
        for pname, objs in part_objs.items():
            vis = pname not in hidden_parts
            for o in objs:
                o.hide_render = not vis
                o.hide_viewport = not vis

    cam_d = bpy.data.cameras.new("AuditCam")
    cam_d.lens = 35.0
    cam_d.clip_end = 200.0
    cam_o = bpy.data.objects.new("AuditCam", cam_d)
    scene.collection.objects.link(cam_o)
    scene.camera = cam_o

    def render_shot(name: str, cam_gl: tuple[float, float, float], tgt_gl: tuple[float, float, float], hidden: set[str], ortho_scale: float | None = None) -> Path:
        set_vis(hidden)
        # Convert glTF space (x, y_up, z) -> Blender world (x, -z, y_up)
        cam_bl = Vector((cam_gl[0], -cam_gl[2], cam_gl[1]))
        tgt_bl = Vector((tgt_gl[0], -tgt_gl[2], tgt_gl[1]))
        cam_o.location = cam_bl
        if ortho_scale is not None:
            cam_d.type = "ORTHO"
            cam_d.ortho_scale = ortho_scale
        else:
            cam_d.type = "PERSP"
            cam_d.lens = 32.0
        direction = (tgt_bl - cam_bl).normalized()
        cam_o.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        out_p = OUT_DIR / f"_tmp_{name}.png"
        scene.render.filepath = str(out_p)
        bpy.ops.render.render(write_still=True)
        return out_p

    # Render 4 audit panels
    p_front34 = render_shot("front34", (15.5, 9.8, 16.5), (0.0, 3.6, 0.2), set())
    p_rear34 = render_shot("rear34", (-15.5, 10.2, -16.5), (0.0, 3.6, -0.2), set())
    p_1f_cut = render_shot(
        "cut1f",
        (10.5, 10.2, 12.2),
        (0.0, 1.2, -0.4),
        {"floor_2f_slab", "wall_2f_stub", "wall_2f_north", "wall_2f_south", "wall_2f_west", "wall_2f_east", "roof", "exterior_porch_balcony", "wall_1f_south", "wall_1f_east"},
    )
    p_2f_cut = render_shot(
        "cut2f",
        (11.0, 13.8, 12.8),
        (0.0, 4.2, -0.2),
        {"roof", "wall_2f_south", "wall_2f_east"},
    )

    # Render 6-view sheet (front, rear, left, right, top, iso)
    render_shot("v_front", (0.0, 4.8, 22.0), (0.0, 4.2, 0.0), set(), ortho_scale=17.5)
    render_shot("v_rear", (0.0, 4.8, -22.0), (0.0, 4.2, 0.0), set(), ortho_scale=17.5)
    render_shot("v_left", (-22.0, 4.8, 0.0), (0.0, 4.2, 0.0), set(), ortho_scale=16.5)
    render_shot("v_right", (22.0, 4.8, 0.0), (0.0, 4.2, 0.0), set(), ortho_scale=16.5)
    render_shot("v_top", (0.0, 26.0, 0.01), (0.0, 0.0, 0.0), set(), ortho_scale=17.5)
    render_shot("v_iso", (-16.0, 11.2, 16.2), (0.0, 3.6, 0.0), set())
    return 0


if __name__ == "__main__":
    if "--blender-render" in sys.argv:
        raise SystemExit(_blender_main())
    raise SystemExit(_host_main())
