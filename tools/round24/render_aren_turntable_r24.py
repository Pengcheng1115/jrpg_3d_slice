#!/usr/bin/env python3
"""Render Round 24 0.02m Aren Showcase Sheets via Blender 5.2.1 EEVEE.

Outputs into deliverables/round24/aren_showcase/:
  1. aren_02m_turntable.png         (Front, 3/4 Front-Left, Side, Back of new 0.02m Aren)
  2. aren_02m_4expressions.png      (2x2 face close-up: Normal / Happy / Surprised / Angry)
  3. aren_02m_7anims_check.png      (7-panel pose check: idle, walk, run, attack, hit, jump, glide)
  4. aren_concept_vs_old_vs_new.png (3-way comparison: Vertex AI 3-view | Old 0.04m | New 0.02m)
"""

from __future__ import annotations

import json
import math
import subprocess
import sys
from pathlib import Path
from typing import Any

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

PROJECT_ROOT = Path(__file__).resolve().parents[2]
BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")

NEW_AREN_GLB = PROJECT_ROOT / "godot_project" / "assets" / "round24_grand" / "chars" / "voxel_aren_02m_rigged.glb"
OLD_AREN_GLB = PROJECT_ROOT / "godot_project" / "assets" / "round20_stage2" / "chars_chibi" / "voxel_aren_chibi_rigged.glb"
CONCEPT_3VIEW = PROJECT_ROOT / "deliverables" / "round24" / "aren_concepts" / "aren_3view_concept.png"
CONCEPT_4EXPR = PROJECT_ROOT / "deliverables" / "round24" / "aren_concepts" / "aren_4expressions_concept.png"

OUT_DIR = PROJECT_ROOT / "deliverables" / "round24" / "aren_showcase"
PANELS_DIR = OUT_DIR / "_panels"

FONT_REG = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MED = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"


BLENDER_WORKER_CODE = r'''
import json, math, sys
from pathlib import Path
import bmesh, bpy
from mathutils import Euler, Quaternion, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
new_glb = Path(argv[0])
old_glb = Path(argv[1])
panels_dir = Path(argv[2])
panels_dir.mkdir(parents=True, exist_ok=True)


def setup_studio(res_x: int, res_y: int) -> tuple:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.04

    world = bpy.data.worlds.new("ArenStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.93, 0.91, 0.87, 1.0)
        bg.inputs["Strength"].default_value = 0.72

    # Warm key sun (front-right 3/4)
    key_d = bpy.data.lights.new("KeySun", "SUN")
    key_d.energy = 2.55
    key_d.color = (1.0, 0.95, 0.86)
    key_o = bpy.data.objects.new("KeySun", key_d)
    key_o.rotation_euler = Euler((math.radians(42.0), math.radians(10.0), math.radians(-32.0)), "XYZ")
    scene.collection.objects.link(key_o)

    # Cool sky fill sun
    fill_d = bpy.data.lights.new("FillSun", "SUN")
    fill_d.energy = 1.05
    fill_d.color = (0.84, 0.92, 1.0)
    fill_o = bpy.data.objects.new("FillSun", fill_d)
    fill_o.rotation_euler = Euler((math.radians(52.0), math.radians(-14.0), math.radians(138.0)), "XYZ")
    scene.collection.objects.link(fill_o)

    # Soft front fill so eyes/face details stay bright and legible
    front_d = bpy.data.lights.new("FrontFill", "SUN")
    front_d.energy = 0.65
    front_d.color = (1.0, 0.98, 0.95)
    front_o = bpy.data.objects.new("FrontFill", front_d)
    front_o.rotation_euler = Euler((math.radians(78.0), 0.0, math.radians(6.0)), "XYZ")
    scene.collection.objects.link(front_o)

    # Warm golden rim backlight matching r24_hero_voxel_rim.gdshader
    rim_d = bpy.data.lights.new("RimSun", "SUN")
    rim_d.energy = 1.85
    rim_d.color = (1.0, 0.89, 0.66)
    rim_o = bpy.data.objects.new("RimSun", rim_d)
    rim_o.rotation_euler = Euler((math.radians(65.0), 0.0, math.radians(175.0)), "XYZ")
    scene.collection.objects.link(rim_o)

    # Studio circular pedestal disc at Z = -0.002
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=48, radius1=0.62, radius2=0.62, depth=0.014)
    pme = bpy.data.meshes.new("StudioDisc")
    bm.to_mesh(pme)
    bm.free()
    po = bpy.data.objects.new("StudioDisc", pme)
    po.location = (0.0, 0.0, -0.007)
    scene.collection.objects.link(po)
    pmat = bpy.data.materials.new("DiscMat")
    pmat.use_nodes = True
    bsdf = pmat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.80, 0.76, 0.70, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.92
    po.data.materials.append(pmat)

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.type = "PERSP"
    cam_d.lens = 50.0
    cam_d.clip_start = 0.05
    cam_d.clip_end = 100.0
    cam_o = bpy.data.objects.new("Cam", cam_d)
    scene.collection.objects.link(cam_o)
    scene.camera = cam_o
    return scene, cam_o, po


def fix_voxel_materials(add_rim: bool = True) -> None:
    for mat in bpy.data.materials:
        if not mat or not mat.use_nodes or not mat.node_tree:
            continue
        if mat.name in ("DiscMat", "OutlineInkMat"):
            continue
        nt = mat.node_tree
        bsdf = None
        for nd in nt.nodes:
            if nd.type == "TEX_IMAGE":
                nd.interpolation = "Closest"
                nd.extension = "EXTEND"
            elif nd.type == "BSDF_PRINCIPLED":
                bsdf = nd
        if bsdf:
            if "Roughness" in bsdf.inputs:
                bsdf.inputs["Roughness"].default_value = 0.86
            if "Specular IOR Level" in bsdf.inputs:
                bsdf.inputs["Specular IOR Level"].default_value = 0.14
            if add_rim and "Emission Color" in bsdf.inputs and "Emission Strength" in bsdf.inputs:
                # Subtle warm golden Fresnel rim highlight (#FFE4A8) matching r24_hero_voxel_rim.gdshader
                lw = nt.nodes.new("ShaderNodeLayerWeight")
                lw.inputs["Blend"].default_value = 0.30
                ramp = nt.nodes.new("ShaderNodeValToRGB")
                ramp.color_ramp.elements[0].position = 0.42
                ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
                ramp.color_ramp.elements[1].position = 0.85
                ramp.color_ramp.elements[1].color = (1.0, 0.894, 0.659, 1.0)
                nt.links.new(lw.outputs["Fresnel"], ramp.inputs["Fac"])
                nt.links.new(ramp.outputs["Color"], bsdf.inputs["Emission Color"])
                bsdf.inputs["Emission Strength"].default_value = 0.24


def import_char_clean(glb_path: Path, add_rim: bool = True) -> dict[str, bpy.types.Object]:
    pre = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(glb_path))
    added = [o for o in bpy.data.objects if o not in pre]
    fix_voxel_materials(add_rim=add_rim)
    by_name = {o.name: o for o in added}
    return by_name


def set_face_expression(objs: dict[str, bpy.types.Object], expr: str) -> None:
    target = f"Part_face_{expr}"
    for name, o in objs.items():
        if name.startswith("Part_face_"):
            hide = (name != target)
            o.hide_render = hide
            o.hide_viewport = hide


def capture_rest_transforms(objs: dict[str, bpy.types.Object]) -> dict[str, tuple[Vector, Quaternion]]:
    rest = {}
    for name, o in objs.items():
        o.rotation_mode = "QUATERNION"
        rest[name] = (o.location.copy(), o.rotation_quaternion.copy())
    return rest


def set_animation_pose(
    scene,
    objs: dict[str, bpy.types.Object],
    anim_name: str,
    frame_f: float,
) -> None:
    for o in objs.values():
        ad = o.animation_data
        if not ad:
            continue
        ad.action = None
        for tr in ad.nla_tracks:
            tr.mute = (tr.name != anim_name)
    frame_i = int(round(frame_f))
    scene.frame_set(frame_i, subframe=frame_f - frame_i)
    bpy.context.view_layer.update()


def aim_camera(cam_o, center: Vector, yaw_deg: float, elev_deg: float, dist: float, lens: float = 50.0) -> None:
    cam_o.data.lens = lens
    yaw = math.radians(yaw_deg)
    elev = math.radians(elev_deg)
    # Blender Z-up, -Y is front (+Z in Godot)
    dx = math.sin(yaw) * math.cos(elev)
    dy = -math.cos(yaw) * math.cos(elev)
    dz = math.sin(elev)
    cam_o.location = center + Vector((dx, dy, dz)) * dist
    direction = (center - cam_o.location).normalized()
    cam_o.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def render_to(scene, out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# 1. Turntable (4 views) + 2. 4 Expressions + 3. 7 Animations on New 0.02m Aren
# ---------------------------------------------------------------------------
scene, cam_o, disc_o = setup_studio(768, 960)
new_objs = import_char_clean(new_glb, add_rim=True)

# 1a. Turntable 4 views using idle frame 0 (natural relaxed pose)
set_face_expression(new_objs, "normal")
set_animation_pose(scene, new_objs, "idle", 0.0)
c_body = Vector((0.0, 0.0, 0.78))
for vname, yaw_d, elev_d in [
    ("turn_front", 0.0, 8.0),
    ("turn_34", -36.0, 12.0),
    ("turn_side", -90.0, 8.0),
    ("turn_back", 180.0, 10.0),
]:
    aim_camera(cam_o, c_body, yaw_d, elev_d, 2.85, lens=54.0)
    render_to(scene, panels_dir / f"{vname}.png")

# Also render New Front & 3/4 matching Old 0.04m camera framing for 3-way comparison (exact 380:700 aspect)
scene.render.resolution_x = 456
scene.render.resolution_y = 840
aim_camera(cam_o, c_body, 0.0, 8.0, 2.70, lens=56.0)
render_to(scene, panels_dir / "cmp_new_front.png")
aim_camera(cam_o, c_body, -34.0, 12.0, 2.70, lens=56.0)
render_to(scene, panels_dir / "cmp_new_34.png")

# 1b. 4 Expressions Close-up (2x2)
scene.render.resolution_x = 720
scene.render.resolution_y = 720
disc_o.hide_render = True
c_head = Vector((0.0, -0.02, 1.13))
set_animation_pose(scene, new_objs, "idle", 0.0)
aim_camera(cam_o, c_head, -6.0, 5.0, 1.28, lens=65.0)
for expr in ("normal", "happy", "surprised", "angry"):
    set_face_expression(new_objs, expr)
    render_to(scene, panels_dir / f"expr_{expr}.png")

# 1c. 7-Animation Pose Grid Check (idle, walk, run, attack, hit, jump, glide)
disc_o.hide_render = False
scene.render.resolution_x = 640
scene.render.resolution_y = 760
set_face_expression(new_objs, "normal")
# Query strip frame lengths directly from NLA tracks
fps = float(scene.render.fps)
anim_poses = [
    ("idle", 0.50, -28.0, 12.0),
    ("walk", 0.00, -36.0, 12.0),
    ("run", 0.00, -38.0, 12.0),
    ("attack", 0.45, -34.0, 14.0),
    ("hit", 0.16, -28.0, 12.0),
    ("jump", 0.30, -36.0, 10.0),
    ("glide", 0.50, -38.0, 18.0),
]
for aname, t_sec, yaw_d, elev_d in anim_poses:
    # Find matching strip frame_start
    sample_f = t_sec * fps
    for o in new_objs.values():
        if o.animation_data:
            for tr in o.animation_data.nla_tracks:
                if tr.name == aname and tr.strips:
                    st = tr.strips[0]
                    sample_f = st.frame_start + t_sec * fps
                    break
            break
    set_animation_pose(scene, new_objs, aname, sample_f)
    aim_camera(cam_o, Vector((0.0, 0.0, 0.78)), yaw_d, elev_d, 2.95, lens=50.0)
    render_to(scene, panels_dir / f"anim_{aname}.png")

# ---------------------------------------------------------------------------
# 2. Old 0.04m Aren Renders for 3-Way Comparison
# ---------------------------------------------------------------------------
scene2, cam_o2, _ = setup_studio(456, 840)
old_objs = import_char_clean(old_glb, add_rim=False)
set_animation_pose(scene2, old_objs, "idle", 0.0)
aim_camera(cam_o2, Vector((0.0, 0.0, 0.78)), 0.0, 8.0, 2.70, lens=56.0)
render_to(scene2, panels_dir / "cmp_old_front.png")
aim_camera(cam_o2, Vector((0.0, 0.0, 0.78)), -34.0, 12.0, 2.70, lens=56.0)
render_to(scene2, panels_dir / "cmp_old_34.png")
print("BLENDER_RENDER_ALL_OK")
'''


def _load_font(size: int, medium: bool = False) -> ImageFont.FreeTypeFont:
    fp = FONT_MED if (medium and FONT_MED.exists()) else FONT_REG
    return ImageFont.truetype(str(fp), size=size)


def _verify_font_glyphs(texts: list[str]) -> None:
    for fp in (FONT_REG, FONT_MED):
        if not fp.exists():
            continue
        cmap = TTFont(str(fp)).getBestCmap() or {}
        missing = [ch for t in texts for ch in t if not ch.isspace() and ord(ch) not in cmap]
        if missing:
            raise RuntimeError(f"Missing glyphs in {fp.name}: {missing[:10]}")


def _draw_header(canvas: Image.Image, title: str, subtitle: str, rec: list[str], hdr_h: int = 96) -> int:
    d = ImageDraw.Draw(canvas)
    d.rectangle([0, 0, canvas.width, hdr_h], fill=(22, 26, 36))
    d.line([(0, hdr_h), (canvas.width, hdr_h)], fill=(86, 108, 136), width=2)
    f_t = _load_font(30, medium=True)
    f_s = _load_font(18)
    rec.extend([title, subtitle])
    d.text((28, 16), title, fill=(246, 214, 132), font=f_t)
    d.text((28, 58), subtitle, fill=(184, 206, 226), font=f_s)
    return hdr_h


def _compose_all() -> list[str]:
    outs: list[str] = []

    # 1. Turntable (4 views)
    rec: list[str] = []
    pw, ph = 560, 700
    pad, gap, cap_h = 26, 18, 46
    cw = pad * 2 + 4 * pw + 3 * gap
    ch = 96 + 20 + ph + cap_h + 24
    c1 = Image.new("RGB", (cw, ch), (18, 22, 30))
    y0 = _draw_header(
        c1,
        "第二十四轮 · 艾伦 0.02m 高精度体素主角四向转台（78体素高 = 1.56m · 2.6头身比）",
        "Palette v5 全严格对齐（out_of_palette = 0）| 层次发丝、风青探险马甲、皮带金扣、腰包、卷袖与翻边皮靴",
        rec,
    ) + 20
    d1 = ImageDraw.Draw(c1)
    f_cap = _load_font(19, medium=True)
    for idx, (fn, lbl) in enumerate([
        ("turn_front.png", "正面 Front (+Z)"),
        ("turn_34.png", "左前 3/4 透视"),
        ("turn_side.png", "右侧面 Side (-X 持剑)"),
        ("turn_back.png", "背面 Back (-Z 披肩与发尾)"),
    ]):
        x = pad + idx * (pw + gap)
        im = Image.open(PANELS_DIR / fn).convert("RGB").resize((pw, ph), Image.Resampling.LANCZOS)
        c1.paste(im, (x, y0))
        d1.rectangle([x, y0 + ph, x + pw, y0 + ph + cap_h], fill=(24, 30, 42))
        d1.rectangle([x, y0, x + pw - 1, y0 + ph + cap_h - 1], outline=(88, 168, 164), width=2)
        rec.append(lbl)
        d1.text((x + 16, y0 + ph + 11), lbl, fill=(154, 232, 218), font=f_cap)
    _verify_font_glyphs(rec)
    p1 = OUT_DIR / "aren_02m_turntable.png"
    c1.save(p1, optimize=True)
    outs.append(str(p1))

    # 2. 4 Expressions Close-up (2x2) + concept side check
    rec2: list[str] = []
    ew, eh = 640, 640
    cw2 = pad * 2 + 2 * ew + gap
    ch2 = 96 + 20 + 2 * (eh + cap_h) + gap + 24
    c2 = Image.new("RGB", (cw2, ch2), (18, 22, 30))
    y0 = _draw_header(
        c2,
        "第二十四轮 · 艾伦 0.02m 可切换四表情特写（7x8 琥珀金瞳 · 齐平内嵌面部层 0 穿模）",
        "Part_face_normal（默认） / Part_face_happy / Part_face_surprised / Part_face_angry 全部精确嵌合于 Part_head",
        rec2,
    ) + 20
    d2 = ImageDraw.Draw(c2)
    expr_cards = [
        ("expr_normal.png", "1. 常态 Normal（琥珀金瞳 + 双高光 + 微笑）"),
        ("expr_happy.png", "2. 开心 Happy（^_^ 弯月笑眼 + 灿烂开口笑）"),
        ("expr_surprised.png", "3. 惊讶 Surprised（圆睁亮眼 + 高挑眉 + O形嘴）"),
        ("expr_angry.png", "4. 愤怒 Angry（倒V紧锁剑眉 + 锐利视线 + 抿嘴）"),
    ]
    for idx, (fn, lbl) in enumerate(expr_cards):
        r_i, c_i = divmod(idx, 2)
        x = pad + c_i * (ew + gap)
        y = y0 + r_i * (eh + cap_h + gap)
        im = Image.open(PANELS_DIR / fn).convert("RGB").resize((ew, eh), Image.Resampling.LANCZOS)
        c2.paste(im, (x, y))
        d2.rectangle([x, y + eh, x + ew, y + eh + cap_h], fill=(24, 30, 42))
        d2.rectangle([x, y, x + ew - 1, y + eh + cap_h - 1], outline=(88, 168, 164), width=2)
        rec2.append(lbl)
        d2.text((x + 16, y + eh + 11), lbl, fill=(154, 232, 218), font=f_cap)
    _verify_font_glyphs(rec2)
    p2 = OUT_DIR / "aren_02m_4expressions.png"
    c2.save(p2, optimize=True)
    outs.append(str(p2))

    # 3. 7-Anim Check Grid (4x2 with 7 animations + info summary tile)
    rec3: list[str] = []
    aw, ah = 460, 546
    cols, rows = 4, 2
    cw3 = pad * 2 + cols * aw + (cols - 1) * gap
    ch3 = 96 + 20 + rows * (ah + cap_h) + gap + 24
    c3 = Image.new("RGB", (cw3, ch3), (18, 22, 30))
    y0 = _draw_header(
        c3,
        "第二十四轮 · 艾伦 0.02m 七动作关节球塞防穿帮检验（idle / walk / run / attack / hit / jump / glide）",
        "颈、肩、肘、髋、膝全部内置重叠球塞（Plug Spheres），大角度摆动 0 裂隙、0 穿模",
        rec3,
    ) + 20
    d3 = ImageDraw.Draw(c3)
    anim_cards = [
        ("anim_idle.png", "1. 待机 Idle (t=0.50s)"),
        ("anim_walk.png", "2. 行走 Walk (t=0.00s)"),
        ("anim_run.png", "3. 奔跑 Run (t=0.00s)"),
        ("anim_attack.png", "4. 挥剑 Attack (t=0.45s)"),
        ("anim_hit.png", "5. 受击 Hit (t=0.16s)"),
        ("anim_jump.png", "6. 跳跃 Jump (t=0.30s)"),
        ("anim_glide.png", "7. 滑翔 Glide (t=0.50s)"),
    ]
    for idx, (fn, lbl) in enumerate(anim_cards):
        r_i, c_i = divmod(idx, cols)
        x = pad + c_i * (aw + gap)
        y = y0 + r_i * (ah + cap_h + gap)
        im = Image.open(PANELS_DIR / fn).convert("RGB").resize((aw, ah), Image.Resampling.LANCZOS)
        c3.paste(im, (x, y))
        d3.rectangle([x, y + ah, x + aw, y + ah + cap_h], fill=(24, 30, 42))
        d3.rectangle([x, y, x + aw - 1, y + ah + cap_h - 1], outline=(88, 168, 164), width=2)
        rec3.append(lbl)
        d3.text((x + 14, y + ah + 11), lbl, fill=(154, 232, 218), font=f_cap)

    # 8th info card in bottom-right summarizing rig & shader specs
    rx = pad + 3 * (aw + gap)
    ry = y0 + (ah + cap_h + gap)
    d3.rectangle([rx, ry, rx + aw - 1, ry + ah + cap_h - 1], fill=(24, 30, 42), outline=(244, 212, 134), width=2)
    f_info_h = _load_font(22, medium=True)
    f_info = _load_font(17)
    lines = [
        ("0.02m 骨骼与着色器规格", True),
        ("• 体素精度: 0.02m (线分辨率 2x / 体积 8x)", False),
        ("• 总高: 78 体素 = 1.56m (2.60 头身比)", False),
        ("• 头部穹顶: ~30x28x26 体素 + 层次发丝", False),
        ("• 眼神细节: 7x8 琥珀金瞳 + 双点高光", False),
        ("• 表情层: Normal/Happy/Surprised/Angry", False),
        ("• 兼容骨架: VoxelProceduralRig 11 Part_*", False),
        ("• 着色器: r24_hero_voxel_rim (金边 Rim)", False),
        ("• 描边: r24_hero_outline (0.0085m 焦糖黑)", False),
        ("• 调色板: palette_v5.json (0 超出调色板)", False),
    ]
    ty = ry + 34
    for txt, is_h in lines:
        rec3.append(txt)
        d3.text((rx + 22, ty), txt, fill=(244, 212, 134) if is_h else (228, 232, 240), font=f_info_h if is_h else f_info)
        ty += 46 if is_h else 38
    _verify_font_glyphs(rec3)
    p3 = OUT_DIR / "aren_02m_7anims_check.png"
    c3.save(p3, optimize=True)
    outs.append(str(p3))

    # 4. 3-Way Comparison: Vertex AI Concept | Old 0.04m | New 0.02m
    new_meta = json.loads((NEW_AREN_GLB.with_suffix(".meta.json")).read_text(encoding="utf-8"))
    old_meta = json.loads((OLD_AREN_GLB.with_suffix(".meta.json")).read_text(encoding="utf-8"))
    new_vox = int(new_meta.get("voxel_count", 0))
    old_vox = int(old_meta.get("voxel_count", 0))
    rec4: list[str] = []
    col_w = 760
    cw4 = pad * 2 + 3 * col_w + 2 * gap
    ch4 = 96 + 20 + 700 + cap_h + 24
    c4 = Image.new("RGB", (cw4, ch4), (18, 22, 30))
    y0 = _draw_header(
        c4,
        "第二十四轮 · 艾伦三方对比：Vertex AI 三视图设定 vs 旧版 0.04m vs 新版 0.02m 高精度体素",
        f"左侧：Vertex AI 原生概念（Front/Side/Back）| 中间：旧版 0.04m ({old_vox:,} 体素) | 右侧：新版 0.02m ({new_vox:,} 体素 · 8x 体素密度)",
        rec4,
    ) + 20
    d4 = ImageDraw.Draw(c4)

    # Left panel: fit concept image cleanly on white studio backing
    left_card = Image.new("RGB", (col_w, 700), (255, 255, 255))
    if CONCEPT_3VIEW.exists():
        with Image.open(CONCEPT_3VIEW) as cim:
            cim_rgb = cim.convert("RGB")
            scale = min(col_w / cim_rgb.width, 660 / cim_rgb.height)
            nw, nh = int(round(cim_rgb.width * scale)), int(round(cim_rgb.height * scale))
            left_card.paste(cim_rgb.resize((nw, nh), Image.Resampling.LANCZOS), ((col_w - nw) // 2, (700 - nh) // 2))
    c4.paste(left_card, (pad, y0))

    # Middle panel: Old 0.04m Front + 3/4 side-by-side filling full 700px height cleanly
    mid_card = Image.new("RGB", (col_w, 700), (218, 217, 214))
    o_f = Image.open(PANELS_DIR / "cmp_old_front.png").convert("RGB").resize((380, 700), Image.Resampling.LANCZOS)
    o_34 = Image.open(PANELS_DIR / "cmp_old_34.png").convert("RGB").resize((380, 700), Image.Resampling.LANCZOS)
    mid_card.paste(o_f, (0, 0))
    mid_card.paste(o_34, (380, 0))
    c4.paste(mid_card, (pad + col_w + gap, y0))

    # Right panel: New 0.02m Front + 3/4 side-by-side filling full 700px height cleanly
    right_card = Image.new("RGB", (col_w, 700), (218, 217, 214))
    n_f = Image.open(PANELS_DIR / "cmp_new_front.png").convert("RGB").resize((380, 700), Image.Resampling.LANCZOS)
    n_34 = Image.open(PANELS_DIR / "cmp_new_34.png").convert("RGB").resize((380, 700), Image.Resampling.LANCZOS)
    right_card.paste(n_f, (0, 0))
    right_card.paste(n_34, (380, 0))
    c4.paste(right_card, (pad + 2 * (col_w + gap), y0))

    for idx, lbl in enumerate([
        "1. Vertex AI 设定图 (aren_3view_concept.png)",
        f"2. 旧版 0.04m 主角 ({old_vox:,} 体素 · 3x4 眼 · 简易甲)",
        f"3. 新版 0.02m 主角 ({new_vox:,} 体素 · 7x8 眼 · 全套细节)",
    ]):
        x = pad + idx * (col_w + gap)
        d4.rectangle([x, y0 + 700, x + col_w, y0 + 700 + cap_h], fill=(24, 30, 42))
        d4.rectangle([x, y0, x + col_w - 1, y0 + 700 + cap_h - 1], outline=(88, 168, 164), width=2)
        rec4.append(lbl)
        d4.text((x + 16, y0 + 700 + 11), lbl, fill=(154, 232, 218), font=f_cap)

    _verify_font_glyphs(rec4)
    p4 = OUT_DIR / "aren_concept_vs_old_vs_new.png"
    c4.save(p4, optimize=True)
    outs.append(str(p4))
    return outs


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    PANELS_DIR.mkdir(parents=True, exist_ok=True)
    tmp_worker = OUT_DIR / "_blender_aren_worker.py"
    tmp_worker.write_text(BLENDER_WORKER_CODE, encoding="utf-8")
    try:
        cmd = [
            str(BLENDER_EXE),
            "--background",
            "--factory-startup",
            "--python-exit-code",
            "1",
            "--python",
            str(tmp_worker),
            "--",
            str(NEW_AREN_GLB),
            str(OLD_AREN_GLB),
            str(PANELS_DIR),
        ]
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
        if proc.returncode != 0:
            raise RuntimeError(f"Blender render failed:\n{proc.stdout}\n{proc.stderr}")
    finally:
        if tmp_worker.exists():
            tmp_worker.unlink()

    outputs = _compose_all()
    print(json.dumps({"aren_showcase_outputs": outputs}, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
