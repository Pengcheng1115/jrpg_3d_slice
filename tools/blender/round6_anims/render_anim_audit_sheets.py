"""Round 6 Visual Self-Audit Renderer: Hero Exclusive Animations Contact Sheets.

Mounts all 9 actions from `godot_project/assets/anims_round6/r6_hero_exclusive_anims.glb`
onto the real production heroes (`v3_aren_ai.glb`, `v3_baron_ai.glb`, `v3_lina_ai.glb`)
and renders keyframe contact sheets (Start, Windup, Peak/Strike, Follow-through, End/Hold)
from BOTH Front and Right-Side views with a grounded `z = 0` reference plane.

Can be executed either via system Python (runs Blender headless + stitches labeled
contact sheets via Pillow) or directly via Blender Python.

Usage:
  python tools/blender/round6_anims/render_anim_audit_sheets.py
"""

from __future__ import annotations

import json
import math
import os
import subprocess
import sys
from typing import Any, Dict, List, Tuple

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(THIS_DIR, "..", "..", ".."))
BLENDER_EXE = r"E:\Blender\blender-5.2.1-windows-x64\blender.exe"

R6_LIB_GLB = os.path.join(
    PROJECT_ROOT, "godot_project", "assets", "anims_round6", "r6_hero_exclusive_anims.glb"
)
AUDIT_DIR = os.path.join(PROJECT_ROOT, "scratch", "round6_anim_audit")
TILE_DIR = os.path.join(AUDIT_DIR, "tiles")

HERO_GLBS = {
    "aren": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_aren_ai.glb"),
    "baron": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_baron_ai.glb"),
    "lina": os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v3", "v3_lina_ai.glb"),
}

# Exact semantic frame indices (at 60fps) to audit every critical phase of each animation
AUDIT_SPECS: Dict[str, List[Dict[str, Any]]] = {
    "aren": [
        {
            "action": "aren_attack",
            "title": "aren_attack (1H Sword 2-Hit Combo)",
            "samples": [
                ("01 Start", 0),
                ("02 Windup", 10),
                ("03 Hit1 Diag", 18),
                ("04 Hit2 Horiz", 34),
                ("05 Recover", 65),
            ],
        },
        {
            "action": "aren_skill",
            "title": "aren_skill (Gale Whirlwind + Leap Cleave)",
            "samples": [
                ("01 Coil", 8),
                ("02 Spin1", 18),
                ("03 Leap Apex", 48),
                ("04 Gale Hit", 57),
                ("05 Land", 68),
            ],
        },
        {
            "action": "aren_victory",
            "title": "aren_victory (Flourish + Chest Salute)",
            "samples": [
                ("01 Start", 0),
                ("02 Flourish", 18),
                ("03 Draw In", 30),
                ("04 Salute", 48),
                ("05 Hold", 89),
            ],
        },
    ],
    "baron": [
        {
            "action": "baron_attack",
            "title": "baron_attack (Heavy Axe Cleave)",
            "samples": [
                ("01 Start", 0),
                ("02 Windup High", 22),
                ("03 Cleave Hit", 32),
                ("04 Follow-Thru", 40),
                ("05 Recover", 69),
            ],
        },
        {
            "action": "baron_skill",
            "title": "baron_skill (Iron Guard Quake + Shield)",
            "samples": [
                ("01 Leap Apex", 26),
                ("02 Quake Slam", 39),
                ("03 Guard Snap", 54),
                ("04 Shield Hold", 66),
                ("05 Recover", 81),
            ],
        },
        {
            "action": "baron_victory",
            "title": "baron_victory (Axe & Shield Warcry)",
            "samples": [
                ("01 Gather", 12),
                ("02 Thrust Up", 22),
                ("03 Warcry Peak", 32),
                ("04 Cheer2", 44),
                ("05 Hold", 89),
            ],
        },
    ],
    "lina": [
        {
            "action": "lina_attack",
            "title": "lina_attack (Arcane Staff Cast - No Club)",
            "samples": [
                ("01 Start", 0),
                ("02 Cast Prep", 16),
                ("03 Bolt Release", 27),
                ("04 Flutter", 34),
                ("05 Recover", 63),
            ],
        },
        {
            "action": "lina_skill",
            "title": "lina_skill (Starlight Heal Prayer)",
            "samples": [
                ("01 Start", 0),
                ("02 Raise Staff", 20),
                ("03 Sway Left", 30),
                ("04 Sway Right", 52),
                ("05 Recover", 83),
            ],
        },
        {
            "action": "lina_victory",
            "title": "lina_victory (Staff Hold + Cheerful Wave)",
            "samples": [
                ("01 Hop", 9),
                ("02 Wave A", 28),
                ("03 Wave B", 48),
                ("04 Settle", 66),
                ("05 Hold", 89),
            ],
        },
    ],
}

RETARGET_BONES = [
    "hips", "spine", "chest", "head",
    "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l",
    "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r",
    "upperleg.l", "lowerleg.l", "foot.l", "toes.l",
    "upperleg.r", "lowerleg.r", "foot.r", "toes.r",
]


def _run_blender_render() -> None:
    import bpy
    import bmesh
    from mathutils import Euler, Matrix, Quaternion, Vector

    os.makedirs(TILE_DIR, exist_ok=True)
    render_log: Dict[str, Any] = {"heroes": {}}

    def _import_glb(path: str) -> List[bpy.types.Object]:
        pre = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path, disable_bone_shape=True)
        return [o for o in bpy.data.objects if o not in pre]

    def _setup_lighting_and_ground(scene: bpy.types.Scene) -> Tuple[bpy.types.Object, bpy.types.Object]:
        scene.render.engine = "BLENDER_EEVEE"
        if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
            scene.eevee.taa_render_samples = 8
        scene.render.resolution_x = 384
        scene.render.resolution_y = 384
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGB"
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.exposure = 0.05

        world = bpy.data.worlds.new("AuditWorld")
        scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.87, 0.90, 0.88, 1.0)
            bg.inputs[1].default_value = 0.85

        sun = bpy.data.lights.new("KeySun", type="SUN")
        sun.energy = 2.6
        sun.color = (1.0, 0.97, 0.92)
        sun_obj = bpy.data.objects.new("KeySun", sun)
        scene.collection.objects.link(sun_obj)
        sun_obj.rotation_euler = Euler((math.radians(46), 0.0, math.radians(-32)), "XYZ")

        fill = bpy.data.lights.new("FillSun", type="SUN")
        fill.energy = 1.15
        fill.color = (0.88, 0.93, 1.0)
        fill_obj = bpy.data.objects.new("FillSun", fill)
        scene.collection.objects.link(fill_obj)
        fill_obj.rotation_euler = Euler((math.radians(-30), 0.0, math.radians(140)), "XYZ")

        # Ground reference disc at z = 0.0 with grid ring contrast
        me_g = bpy.data.meshes.new("GroundPlaneMesh")
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=8, y_segments=8, size=1.4)
        bm.to_mesh(me_g)
        bm.free()
        g_obj = bpy.data.objects.new("GroundPlane", me_g)
        scene.collection.objects.link(g_obj)
        mat_g = bpy.data.materials.new("GroundMat")
        mat_g.use_nodes = True
        nt = mat_g.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (0.58, 0.67, 0.49, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.95
        g_obj.data.materials.append(mat_g)

        # Front camera (looks along +Y at character facing -Y)
        cam_front_d = bpy.data.cameras.new("CamFront")
        cam_front_d.lens = 42.0
        cam_front = bpy.data.objects.new("CamFront", cam_front_d)
        scene.collection.objects.link(cam_front)
        cam_front.location = Vector((0.0, -4.6, 1.28))
        direction = Vector((0.0, 0.0, 1.18)) - cam_front.location
        cam_front.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

        # Right-side profile camera (looks from -X toward +X so right weapon & front-to-back stance are clear)
        cam_side_d = bpy.data.cameras.new("CamSide")
        cam_side_d.lens = 42.0
        cam_side = bpy.data.objects.new("CamSide", cam_side_d)
        scene.collection.objects.link(cam_side)
        cam_side.location = Vector((-4.6, -0.25, 1.28))
        dir_s = Vector((0.0, -0.15, 1.18)) - cam_side.location
        cam_side.rotation_euler = dir_s.to_track_quat("-Z", "Y").to_euler()

        return cam_front, cam_side

    for cid, specs in AUDIT_SPECS.items():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.fps = 60
        cam_front, cam_side = _setup_lighting_and_ground(scene)

        # 1. Import target hero GLB
        hero_objs = _import_glb(HERO_GLBS[cid])
        hero_arm = next(o for o in hero_objs if o.type == "ARMATURE")
        hero_arm.name = f"HeroRig_{cid}"
        body_mesh = next(o for o in hero_objs if o.type == "MESH" and ("_AI" in o.name or "Mesh" in o.name))
        if hero_arm.animation_data:
            hero_arm.animation_data_clear()
        for a in list(bpy.data.actions):
            bpy.data.actions.remove(a, do_unlink=True)

        # 2. Import standalone R6 animation library GLB
        r6_objs = _import_glb(R6_LIB_GLB)
        r6_arm = next(o for o in r6_objs if o.type == "ARMATURE")
        r6_arm.name = "R6AnimRig"
        for o in r6_objs:
            if o != r6_arm:
                bpy.data.objects.remove(o, do_unlink=True)
        if r6_arm.animation_data is None:
            r6_arm.animation_data_create()
        r6_arm.animation_data.use_nla = False
        for tr in list(r6_arm.animation_data.nla_tracks):
            r6_arm.animation_data.nla_tracks.remove(tr)

        # 3. Mount R6 Rig onto hero Rig via World-Space Copy Rotation (simulates Godot Skeleton3D playback)
        for pb in hero_arm.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
            if pb.name in RETARGET_BONES:
                c = pb.constraints.new("COPY_ROTATION")
                c.target = r6_arm
                c.subtarget = pb.name
                c.target_space = "WORLD"
                c.owner_space = "WORLD"
                c.mix_mode = "REPLACE"

        hero_hips_rest_head = hero_arm.data.bones["hips"].head_local.copy()
        hero_hips_rest_rot = hero_arm.data.bones["hips"].matrix_local.to_3x3().copy()
        deps = bpy.context.evaluated_depsgraph_get()

        hero_log: List[Dict[str, Any]] = []
        for spec in specs:
            act_name = spec["action"]
            act = bpy.data.actions.get(act_name)
            if act is None:
                raise RuntimeError(f"Action '{act_name}' missing from {R6_LIB_GLB}!")

            r6_arm.animation_data.action = act
            if hasattr(r6_arm.animation_data, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
                r6_arm.animation_data.action_slot = act.slots[0]

            for label, fr in spec["samples"]:
                scene.frame_set(fr)
                bpy.context.view_layer.update()

                # Apply R6 hips world position directly onto hero hips bone (matching Godot position_3d track)
                r6_hips_world = (r6_arm.matrix_world @ r6_arm.pose.bones["hips"].head).copy()
                hero_arm.pose.bones["hips"].location = hero_hips_rest_rot.inverted() @ (
                    r6_hips_world - hero_hips_rest_head
                )
                deps.update()

                ev_body = body_mesh.evaluated_get(deps)
                ev_m = ev_body.to_mesh()
                zs = [(ev_body.matrix_world @ v.co).z for v in ev_m.vertices]
                min_z, max_z = round(min(zs), 4), round(max(zs), 4)
                ev_body.to_mesh_clear()

                safe_lbl = label.replace(" ", "_").replace("/", "_")
                front_png = os.path.join(TILE_DIR, f"{cid}_{act_name}_{safe_lbl}_front.png")
                side_png = os.path.join(TILE_DIR, f"{cid}_{act_name}_{safe_lbl}_side.png")

                scene.camera = cam_front
                scene.render.filepath = front_png
                bpy.ops.render.render(write_still=True)

                scene.camera = cam_side
                scene.render.filepath = side_png
                bpy.ops.render.render(write_still=True)

                hero_log.append({
                    "action": act_name,
                    "label": label,
                    "frame": fr,
                    "min_z": min_z,
                    "max_z": max_z,
                    "front_png": front_png,
                    "side_png": side_png,
                })

        render_log["heroes"][cid] = hero_log

    os.makedirs(AUDIT_DIR, exist_ok=True)
    with open(os.path.join(AUDIT_DIR, "render_tiles_manifest.json"), "w", encoding="utf-8") as f:
        json.dump(render_log, f, ensure_ascii=False, indent=2)


def _stitch_contact_sheets() -> List[str]:
    from PIL import Image, ImageDraw, ImageFont

    manifest_path = os.path.join(AUDIT_DIR, "render_tiles_manifest.json")
    with open(manifest_path, "r", encoding="utf-8") as f:
        render_log = json.load(f)

    try:
        font_title = ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc", 22)
        font_sub = ImageFont.truetype(r"C:\Windows\Fonts\msyh.ttc", 16)
    except Exception:
        font_title = ImageFont.load_default()
        font_sub = ImageFont.load_default()

    tile_w, tile_h = 384, 384
    pad_x, pad_y = 10, 10
    header_h = 42
    row_lbl_h = 28
    cols = 5

    out_paths: List[str] = []
    for cid, specs in AUDIT_SPECS.items():
        items_by_key = {
            (it["action"], it["label"]): it for it in render_log["heroes"][cid]
        }
        rows_per_anim = 2  # front + side
        sheet_w = cols * tile_w + (cols + 1) * pad_x
        block_h = header_h + rows_per_anim * (tile_h + row_lbl_h + pad_y) + 12
        sheet_h = len(specs) * block_h + pad_y

        canvas = Image.new("RGB", (sheet_w, sheet_h), (28, 25, 24))
        draw = ImageDraw.Draw(canvas)

        y_cursor = pad_y
        for spec in specs:
            act_name = spec["action"]
            draw.rectangle([pad_x, y_cursor, sheet_w - pad_x, y_cursor + header_h - 4], fill=(56, 44, 34))
            draw.text((pad_x + 12, y_cursor + 8), f"[{cid.upper()}] {spec['title']}", fill=(255, 224, 148), font=font_title)
            y_cursor += header_h

            for view_name, key_field in [("FRONT", "front_png"), ("SIDE (-X weapon profile)", "side_png")]:
                draw.text((pad_x + 4, y_cursor + 2), f"View: {view_name}", fill=(195, 215, 200), font=font_sub)
                y_cursor += row_lbl_h
                for col_i, (lbl, fr) in enumerate(spec["samples"]):
                    it = items_by_key[(act_name, lbl)]
                    im = Image.open(it[key_field]).convert("RGB")
                    x0 = pad_x + col_i * (tile_w + pad_x)
                    canvas.paste(im, (x0, y_cursor))
                    # Label overlay pill
                    pill_txt = f"{lbl} (f{fr}) | minZ={it['min_z']:+.3f}m"
                    draw.rectangle([x0, y_cursor, x0 + tile_w, y_cursor + 24], fill=(20, 18, 17))
                    z_col = (140, 235, 160) if it["min_z"] >= -0.015 else (255, 105, 105)
                    draw.text((x0 + 6, y_cursor + 3), pill_txt, fill=z_col, font=font_sub)
                y_cursor += tile_h + pad_y
            y_cursor += 12

        out_png = os.path.join(AUDIT_DIR, f"audit_sheet_{cid}.png")
        canvas.save(out_png)
        out_paths.append(out_png)
        print(f"[R6_AUDIT] Saved contact sheet -> {out_png} ({sheet_w}x{sheet_h})")
    return out_paths


def main() -> int:
    in_blender = False
    try:
        import bpy  # noqa: F401
        in_blender = True
    except ImportError:
        in_blender = False

    if in_blender:
        _run_blender_render()
        if "--render-only" not in sys.argv:
            # Invoke system python for Pillow stitching
            subprocess.run(
                ["python", os.path.abspath(__file__), "--stitch-only"],
                check=True,
            )
        return 0

    if "--stitch-only" in sys.argv:
        _stitch_contact_sheets()
        return 0

    subprocess.run(
        [BLENDER_EXE, "--background", "--python", os.path.abspath(__file__), "--", "--render-only"],
        check=True,
    )
    _stitch_contact_sheets()
    return 0


if __name__ == "__main__":
    sys.exit(main())
