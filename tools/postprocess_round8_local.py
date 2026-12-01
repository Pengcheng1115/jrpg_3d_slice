#!/usr/bin/env python3
"""Local Round 8 Prologue Post-Processing & Visual Audit Tool.

Steps once Colab /content/round8_ai_outputs.zip is downloaded:
  1. Extract raw Colab outputs into scratch/round8_colab_raw/.
  2. Copy raw Hunyuan3D-2.1 GLBs -> third_party_packs/round8_ai_raw/.
  3. Copy 3D concept front refs -> assets/concept_art/round8_prologue/{kai_front,ranger_captain_front}.png.
  4. Composite 17 512x512 portraits onto warm parchment backdrop (make_warm_parchment_backdrop(512))
     while protecting dark outlines & #F6D5BC warm skin -> godot_project/assets/portraits/.
  5. Upscale 6 Event CGs via tools/upscale_realesrgan.py (realesrgan-x4plus-anime -> 2560x1440 lossless PNG)
     -> godot_project/assets/cg/prologue/.
  6. Clean minor artifacts (2 tiny blue dots on bread crust of cg_p0_03_rock_bread_slime.png) and
     composite crisp weathered stone carving "Orph-..." on cg_p0_04_orpheus_mural.png and crisp industrial
     stamp "4-09" (+ subtle redline/glass detail) on cg_p0_05_federal_gauge.png via PIL.
  7. Run Blender delight_and_skin_fix.py on kai & ranger_captain -> v3_kai_ai.glb & v3_ranger_captain_ai.glb.
  8. Build 128x128 circle turn portraits kai.png & ranger_captain.png -> godot_project/assets/ui_round5/portraits_turn/.
  9. Render 2D Concept vs 3D Front & Side (+90 deg) visual audit sheet
     -> deliverables/round8_prologue/concept_vs_3d_prologue_audit.png
     and write docs/metrics_round8_colab_assets.json.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import zipfile
from collections import deque
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

PROJECT_ROOT = Path(r"C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice")
BLENDER_EXE = r"E:\Blender\blender-5.2.1-windows-x64\blender.exe"

sys.path.insert(0, str(PROJECT_ROOT / "tools"))
sys.path.insert(0, str(PROJECT_ROOT / "tools" / "ui_round5"))

import build_portraits_and_theme as bp  # noqa: E402
import upscale_realesrgan as ur  # noqa: E402

RAW_EXTRACT_DIR = PROJECT_ROOT / "scratch" / "round8_colab_raw"
CONCEPT_OUT_DIR = PROJECT_ROOT / "assets" / "concept_art" / "round8_prologue"
RAW_3D_OUT_DIR = PROJECT_ROOT / "third_party_packs" / "round8_ai_raw"
CG_FINAL_DIR = PROJECT_ROOT / "godot_project" / "assets" / "cg" / "prologue"
PORTRAITS_FINAL_DIR = PROJECT_ROOT / "godot_project" / "assets" / "portraits"
TURN_PORTRAITS_DIR = PROJECT_ROOT / "godot_project" / "assets" / "ui_round5" / "portraits_turn"
AUDIT_PNG = PROJECT_ROOT / "deliverables" / "round8_prologue" / "concept_vs_3d_prologue_audit.png"
AUDIT_TILES_DIR = PROJECT_ROOT / "scratch" / "round8_audit_tiles"
METRICS_OUT = PROJECT_ROOT / "docs" / "metrics_round8_colab_assets.json"

ALL_17_PORTRAITS = [
    "aren_5", "aren_6", "aren_7",
    "baron_5", "baron_6", "baron_7",
    "lina_5", "lina_6", "lina_7",
    "mia_7", "morris_6",
    "kai_0", "kai_1", "kai_2", "kai_3", "kai_5", "kai_6",
]

ALL_6_CGS = [
    "cg_p0_01_mia_charm",
    "cg_p0_02_wind_resonance",
    "cg_p0_03_rock_bread_slime",
    "cg_p0_04_orpheus_mural",
    "cg_p0_05_federal_gauge",
    "cg_p0_06_kai_lightning_ambush",
]


def key_parchment_portrait(src_path: Path, dst_path: Path) -> Dict[str, Any]:
    """Key exterior cream/parchment background cleanly via border flood-fill (dist <= 36.0)
    and composite onto make_warm_parchment_backdrop(512), preserving dark outlines and warm #F6D5BC skin."""
    im = Image.open(src_path).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
    arr = np.asarray(im, dtype=np.float32)
    h, w, _ = arr.shape

    border_px = np.concatenate([
        arr[:3, :, :].reshape(-1, 3),
        arr[:, :3, :].reshape(-1, 3),
        arr[:, -3:, :].reshape(-1, 3),
    ], axis=0)
    bg_med = np.median(border_px, axis=0)

    dist = np.linalg.norm(arr - bg_med[None, None, :], axis=2)
    luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    cand = (dist <= 36.0) & (luma >= 180.0)

    p_cand = np.pad(cand, 1, mode="constant", constant_values=True)
    ph, pw = p_cand.shape
    ext_bg = np.zeros((ph, pw), dtype=bool)
    q: deque[tuple[int, int]] = deque([(0, 0)])
    ext_bg[0, 0] = True
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < ph and 0 <= nx < pw and p_cand[ny, nx] and not ext_bg[ny, nx]:
                ext_bg[ny, nx] = True
                q.append((ny, nx))
    bg_mask = ext_bg[1:-1, 1:-1]

    alpha = np.where(bg_mask, 0.0, 1.0).astype(np.float32)
    pad_bg = np.pad(bg_mask, 1, mode="constant", constant_values=True)
    dil1 = (
        pad_bg[0:-2, 0:-2] | pad_bg[0:-2, 1:-1] | pad_bg[0:-2, 2:]
        | pad_bg[1:-1, 0:-2] | pad_bg[1:-1, 1:-1] | pad_bg[1:-1, 2:]
        | pad_bg[2:, 0:-2] | pad_bg[2:, 1:-1] | pad_bg[2:, 2:]
    )
    aa_band = dil1 & (~bg_mask)
    aa_cream = aa_band & (dist < 46.0) & (luma > 170.0)
    alpha[aa_cream] = np.clip((dist[aa_cream] - 18.0) / 28.0, 0.0, 1.0)

    fg_rgba = np.zeros((h, w, 4), dtype=np.uint8)
    fg_rgba[:, :, :3] = np.clip(np.rint(arr), 0, 255).astype(np.uint8)
    fg_rgba[:, :, 3] = np.clip(np.rint(alpha * 255.0), 0, 255).astype(np.uint8)
    fg_pil = Image.fromarray(fg_rgba, mode="RGBA")

    backdrop = bp.make_warm_parchment_backdrop(512)
    backdrop.alpha_composite(fg_pil, (0, 0))
    out_rgb = backdrop.convert("RGB")
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    out_rgb.save(dst_path, format="PNG")
    return {
        "file": str(dst_path.relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "size": list(out_rgb.size),
        "bg_pct": round(float(bg_mask.mean() * 100.0), 2),
    }


def clean_bread_blue_dots(cg_path: Path, roi: Tuple[int, int, int, int] = (1090, 515, 1250, 575)) -> Dict[str, Any]:
    """Remove accidental cool blue-grey droplet eyes (+ dark rims) on the bread crust in cg_p0_03_rock_bread_slime.png."""
    im = Image.open(cg_path).convert("RGB")
    arr = np.asarray(im, dtype=np.float32).copy()
    x0, y0, x1, y1 = roi
    sub = arr[y0:y1, x0:x1]
    r, g, b = sub[..., 0], sub[..., 1], sub[..., 2]
    # Cool blue/slate droplets OR tiny pink/coral mouth triangle on bright golden bread (golden bread has g>150, b<75; dark rim has r<165)
    spot_cand = (b >= r - 12.0) | ((r > 190.0) & (g < 148.0) & (b > 75.0))

    h_s, w_s = spot_cand.shape
    visited = np.zeros((h_s, w_s), dtype=bool)
    replace_mask = np.zeros((h_s, w_s), dtype=bool)
    cleaned_components: List[Dict[str, Any]] = []
    ys_c, xs_c = np.where(spot_cand)
    for sy, sx in zip(ys_c.tolist(), xs_c.tolist()):
        if visited[sy, sx]:
            continue
        comp = []
        q: deque[tuple[int, int]] = deque([(sy, sx)])
        visited[sy, sx] = True
        while q:
            cy, cx = q.popleft()
            comp.append((cy, cx))
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < h_s and 0 <= nx < w_s and spot_cand[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))
        if len(comp) > 2000:
            continue
        c_ys = [p[0] for p in comp]
        c_xs = [p[1] for p in comp]
        by0, by1 = max(0, min(c_ys) - 12), min(h_s, max(c_ys) + 13)
        bx0, bx1 = max(0, min(c_xs) - 12), min(w_s, max(c_xs) + 13)
        ring = ~spot_cand[by0:by1, bx0:bx1]
        ring_px = sub[by0:by1, bx0:bx1][ring]
        if len(ring_px) == 0:
            continue
        ring_med = np.median(ring_px, axis=0)
        if ring_med[0] > ring_med[2] + 25.0:
            for cy, cx in comp:
                # Expand by 4px to also absorb dark anti-aliased rim around the droplet
                dy0, dy1 = max(0, cy - 4), min(h_s, cy + 5)
                dx0, dx1 = max(0, cx - 4), min(w_s, cx + 5)
                replace_mask[dy0:dy1, dx0:dx1] = True
            cleaned_components.append({
                "pixels": len(comp),
                "center_xy": [int(x0 + np.mean(c_xs)), int(y0 + np.mean(c_ys))],
                "ring_med_rgb": [round(float(v), 1) for v in ring_med],
            })

    if np.any(replace_mask):
        clean_src = ~replace_mask
        ry_list, rx_list = np.where(replace_mask)
        sub_out = sub.copy()
        for cy, cx in zip(ry_list.tolist(), rx_list.tolist()):
            ly0, ly1 = max(0, cy - 16), min(h_s, cy + 17)
            lx0, lx1 = max(0, cx - 16), min(w_s, cx + 17)
            lring = sub[ly0:ly1, lx0:lx1][clean_src[ly0:ly1, lx0:lx1]]
            if len(lring) > 0:
                sub_out[cy, cx] = np.median(lring, axis=0)
        sub_img = Image.fromarray(np.clip(np.rint(sub_out), 0, 255).astype(np.uint8), mode="RGB")
        blurred = np.asarray(sub_img.filter(ImageFilter.GaussianBlur(radius=1.4)), dtype=np.float32)
        sub_out[replace_mask] = blurred[replace_mask]
        arr[y0:y1, x0:x1] = sub_out

    Image.fromarray(np.clip(np.rint(arr), 0, 255).astype(np.uint8), mode="RGB").save(cg_path, format="PNG")
    return {"cleaned_dots": cleaned_components, "replaced_pixels": int(replace_mask.sum()), "roi": list(roi)}


def composite_orpheus_inscription(
    cg_path: Path,
    pos_xy: Tuple[int, int] = (1260, 1138),
    font_size: int = 38,
    angle_deg: float = 0.0,
) -> Dict[str, Any]:
    """Composite weathered stone-carved 'Orph-...' onto cg_p0_04_orpheus_mural.png via PIL."""
    im = Image.open(cg_path).convert("RGBA")
    w, h = im.size
    txt_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    font = None
    for fp in (r"C:\Windows\Fonts\georgia.ttf", r"C:\Windows\Fonts\timesbd.ttf", r"C:\Windows\Fonts\palab.ttf"):
        if os.path.exists(fp):
            font = ImageFont.truetype(fp, font_size)
            break
    if font is None:
        font = ImageFont.load_default()

    text = "Orph-..."
    patch = Image.new("RGBA", (520, 160), (0, 0, 0, 0))
    pd = ImageDraw.Draw(patch)
    cx_p, cy_p = patch.width // 2, patch.height // 2
    # Lower-right stone catchlight edge + recessed carved shadow for dark teal-slate legibility
    pd.text((cx_p + 2, cy_p + 2), text, font=font, fill=(168, 198, 192, 130), anchor="mm")
    pd.text((cx_p, cy_p), text, font=font, fill=(12, 20, 24, 195), anchor="mm")

    rng = np.random.default_rng(8404)
    p_arr = np.asarray(patch, dtype=np.uint8).copy()
    noise = rng.random((p_arr.shape[0], p_arr.shape[1]))
    x_grad = np.linspace(0.0, 1.0, p_arr.shape[1])[None, :]
    erode = noise < (0.06 + 0.25 * np.clip((x_grad - 0.58) / 0.42, 0.0, 1.0))
    p_arr[erode, 3] = (p_arr[erode, 3].astype(np.float32) * 0.40).astype(np.uint8)
    patch = Image.fromarray(p_arr, mode="RGBA").filter(ImageFilter.GaussianBlur(radius=0.35))
    if abs(angle_deg) > 0.05:
        patch = patch.rotate(angle_deg, resample=Image.Resampling.BICUBIC, expand=True)

    cx, cy = pos_xy
    txt_layer.alpha_composite(patch, (cx - patch.width // 2, cy - patch.height // 2))
    out = Image.alpha_composite(im, txt_layer).convert("RGB")
    out.save(cg_path, format="PNG")
    return {"text": text, "pos_xy": list(pos_xy), "font_size": font_size, "angle_deg": angle_deg}


def composite_federal_stamp(
    cg_path: Path,
    pos_xy: Tuple[int, int] = (1475, 1192),
    font_size: int = 50,
    angle_deg: float = -2.0,
    add_crack: bool = False,
    dial_center_xy: Tuple[int, int] = (0, 0),
) -> Dict[str, Any]:
    """Composite weathered industrial steel stamp '4-09' (+ optional subtle upper-right glass crack without touching needle)."""
    im = Image.open(cg_path).convert("RGBA")
    w, h = im.size
    font = None
    for fp in (r"C:\Windows\Fonts\consolab.ttf", r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\impact.ttf"):
        if os.path.exists(fp):
            font = ImageFont.truetype(fp, font_size)
            break
    if font is None:
        font = ImageFont.load_default()

    text = "4-09"
    patch = Image.new("RGBA", (340, 130), (0, 0, 0, 0))
    pd = ImageDraw.Draw(patch)
    cx_p, cy_p = patch.width // 2, patch.height // 2
    pd.text((cx_p + 2, cy_p + 2), text, font=font, fill=(242, 212, 146, 135), anchor="mm")
    pd.text((cx_p, cy_p), text, font=font, fill=(22, 16, 10, 238), anchor="mm")
    if abs(angle_deg) > 0.05:
        patch = patch.rotate(angle_deg, resample=Image.Resampling.BICUBIC, expand=True)

    txt_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cx, cy = pos_xy
    txt_layer.alpha_composite(patch, (cx - patch.width // 2, cy - patch.height // 2))

    if add_crack and dial_center_xy[0] > 0:
        dcx, dcy = dial_center_xy
        cd = ImageDraw.Draw(txt_layer)
        # Subtle hairline glass stress crack in upper-right rim (far away from 2:15 pointer needle)
        pts = [(dcx + 215, dcy - 275), (dcx + 165, dcy - 220), (dcx + 178, dcy - 180), (dcx + 125, dcy - 145)]
        cd.line(pts, fill=(245, 240, 225, 110), width=2)
        cd.line([(p[0] + 1, p[1] + 1) for p in pts], fill=(30, 24, 18, 135), width=2)

    out = Image.alpha_composite(im, txt_layer).convert("RGB")
    out.save(cg_path, format="PNG")
    return {"text": text, "pos_xy": list(pos_xy), "font_size": font_size, "angle_deg": angle_deg, "add_crack": add_crack}


def build_prologue_3d_audit() -> Dict[str, Any]:
    """Render 3D front & side (+90 deg) views for kai & ranger_captain vs 2D concept refs into
    deliverables/round8_prologue/concept_vs_3d_prologue_audit.png."""
    AUDIT_TILES_DIR.mkdir(parents=True, exist_ok=True)
    AUDIT_PNG.parent.mkdir(parents=True, exist_ok=True)

    specs = [
        {
            "name": "kai",
            "label": "凯伊 Kai (v3_kai_ai.glb)",
            "concept": str(CONCEPT_OUT_DIR / "kai_front.png"),
            "glb": str(PROJECT_ROOT / "godot_project" / "assets" / "chars_v3" / "v3_kai_ai.glb"),
        },
        {
            "name": "ranger_captain",
            "label": "骸化巡林队长 Ranger Captain (v3_ranger_captain_ai.glb)",
            "concept": str(CONCEPT_OUT_DIR / "ranger_captain_front.png"),
            "glb": str(PROJECT_ROOT / "godot_project" / "assets" / "monsters_v3" / "v3_ranger_captain_ai.glb"),
        },
    ]

    render_script = r"""
import bpy, json, math, os, sys
from mathutils import Euler, Vector

args = json.loads(open(sys.argv[sys.argv.index('--') + 1], 'r', encoding='utf-8').read())
out_stats = {}

def setup_scene(res=512):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.exposure = 0.08
    w = bpy.data.worlds.new('AuditWorld')
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get('Background')
    if bg:
        bg.inputs[0].default_value = (0.95, 0.94, 0.91, 1.0)
        bg.inputs[1].default_value = 0.90
    s1 = bpy.data.lights.new('KeySun', type='SUN'); s1.energy = 2.4; s1.color = (1.0, 0.97, 0.93)
    o1 = bpy.data.objects.new('KeySun', s1); sc.collection.objects.link(o1)
    o1.rotation_euler = Euler((math.radians(48), 0.0, math.radians(-30)), 'XYZ')
    s2 = bpy.data.lights.new('FillSun', type='SUN'); s2.energy = 1.0; s2.color = (0.90, 0.94, 1.0)
    o2 = bpy.data.objects.new('FillSun', s2); sc.collection.objects.link(o2)
    o2.rotation_euler = Euler((math.radians(-35), 0.0, math.radians(145)), 'XYZ')
    tgt = bpy.data.objects.new('CamTarget', None); sc.collection.objects.link(tgt)
    cd = bpy.data.cameras.new('AuditCam'); cd.lens = 50.0; cd.sensor_width = 36.0
    co = bpy.data.objects.new('AuditCam', cd); sc.collection.objects.link(co)
    cns = co.constraints.new(type='TRACK_TO'); cns.target = tgt; cns.track_axis = 'TRACK_NEGATIVE_Z'; cns.up_axis = 'UP_Y'
    sc.camera = co
    return co, tgt

def render_view(cam, tgt, bmin, bmax, yaw_deg, elev_deg, out_png):
    center = 0.5 * (bmin + bmax)
    spans = bmax - bmin
    tgt.location = center
    tan_half = 18.0 / 50.0
    yr = math.radians(yaw_deg); er = math.radians(elev_deg)
    proj_w = abs(spans.x * math.cos(yr)) + abs(spans.y * math.sin(yr))
    proj_h = max(spans.z, 0.1)
    depth = abs(spans.y * math.cos(yr)) + abs(spans.x * math.sin(yr))
    dist = max(1.8, max(proj_w, proj_h) / (2.0 * tan_half * 0.76) + 0.52 * depth)
    horiz = dist * math.cos(er)
    cam.location = (center.x + horiz * math.sin(yr), center.y - horiz * math.cos(yr), center.z + dist * math.sin(er))
    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

for item in args['specs']:
    name = item['name']
    cam, tgt = setup_scene(512)
    bpy.ops.import_scene.gltf(filepath=item['glb'], disable_bone_shape=True)
    for arm in [o for o in bpy.data.objects if o.type == 'ARMATURE']:
        act = bpy.data.actions.get('Idle') or bpy.data.actions.get('idle')
        if act is None and arm.animation_data and arm.animation_data.nla_tracks:
            for tr in arm.animation_data.nla_tracks:
                if tr.name.lower() == 'idle' and tr.strips:
                    act = tr.strips[0].action; break
        if act is not None:
            if not arm.animation_data: arm.animation_data_create()
            arm.animation_data.action = act
            bpy.context.scene.frame_set(int(act.frame_range[0]))
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    bmin = Vector((1e9, 1e9, 1e9)); bmax = Vector((-1e9, -1e9, -1e9)); tris = 0
    for obj in bpy.data.objects:
        if obj.type != 'MESH': continue
        ev = obj.evaluated_get(dg); me = ev.to_mesh(); me.calc_loop_triangles(); tris += len(me.loop_triangles)
        mw = ev.matrix_world
        for v in me.vertices:
            wp = mw @ v.co
            bmin.x = min(bmin.x, wp.x); bmin.y = min(bmin.y, wp.y); bmin.z = min(bmin.z, wp.z)
            bmax.x = max(bmax.x, wp.x); bmax.y = max(bmax.y, wp.y); bmax.z = max(bmax.z, wp.z)
        ev.to_mesh_clear()
    f_png = os.path.join(args['tiles_dir'], f"{name}_front.png")
    s_png = os.path.join(args['tiles_dir'], f"{name}_side90.png")
    render_view(cam, tgt, bmin, bmax, 0.0, 5.0, f_png)
    render_view(cam, tgt, bmin, bmax, 90.0, 5.0, s_png)
    out_stats[name] = {'tris': int(tris), 'spans': [round(float(x),4) for x in (bmax - bmin)], 'front_png': f_png, 'side_png': s_png}

open(args['stats_out'], 'w', encoding='utf-8').write(json.dumps(out_stats, indent=2))
"""
    cfg_json = AUDIT_TILES_DIR / "render_cfg.json"
    stats_json = AUDIT_TILES_DIR / "render_stats.json"
    script_py = AUDIT_TILES_DIR / "render_audit.py"
    cfg_json.write_text(json.dumps({"specs": specs, "tiles_dir": str(AUDIT_TILES_DIR), "stats_out": str(stats_json)}), encoding="utf-8")
    script_py.write_text(render_script, encoding="utf-8")

    subprocess.run([BLENDER_EXE, "--background", "--python", str(script_py), "--", str(cfg_json)], check=True)
    rstats = json.loads(stats_json.read_text(encoding="utf-8"))

    TILE = 400
    GAP = 16
    PAD = 28
    HDR = 70
    LBL = 52
    W = PAD * 2 + TILE * 3 + GAP * 2
    H = HDR + len(specs) * (TILE + LBL + 24) + 20
    canvas = Image.new("RGB", (W, H), (242, 239, 232))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, W, 58], fill=(32, 38, 48))

    def gfont(sz: int):
        for fp in (r"C:\Windows\Fonts\msyhbd.ttc", r"C:\Windows\Fonts\arialbd.ttf"):
            if os.path.exists(fp):
                return ImageFont.truetype(fp, sz)
        return ImageFont.load_default()

    draw.text((PAD, 14), "Round 8 Prologue: Rule 3 Concept-vs-3D Visual Audit (Kai & Ranger Captain)", fill=(250, 246, 238), font=gfont(24))

    def fit(p: str) -> Image.Image:
        im = Image.open(p).convert("RGBA")
        bg = Image.new("RGBA", im.size, (250, 249, 246, 255))
        return Image.alpha_composite(bg, im).convert("RGB").resize((TILE, TILE), Image.Resampling.LANCZOS)

    for row_i, sp in enumerate(specs):
        name = sp["name"]
        st = rstats[name]
        y0 = HDR + row_i * (TILE + LBL + 24)
        draw.rectangle([PAD - 4, y0 - 4, W - PAD + 4, y0 + LBL + TILE + 4], fill=(255, 255, 255), outline=(65, 140, 90), width=3)
        draw.text((PAD + 8, y0 + 4), f"{sp['label']} | tris={st['tris']} | spans={st['spans']}", fill=(25, 100, 55), font=gfont(18))
        panels = [
            (sp["concept"], "2D Concept Front (A-pose)"),
            (st["front_png"], "3D Idle Front (0 deg)"),
            (st["side_png"], "3D Idle Side (+90 deg)"),
        ]
        for ci, (pp, cap) in enumerate(panels):
            px = PAD + ci * (TILE + GAP)
            draw.text((px + 6, y0 + 28), cap, fill=(75, 80, 90), font=gfont(14))
            canvas.paste(fit(pp), (px, y0 + LBL))

    canvas.save(AUDIT_PNG, format="PNG")
    return {"audit_png": str(AUDIT_PNG.relative_to(PROJECT_ROOT)).replace("\\", "/"), "renders": rstats}


def main() -> int:
    parser = argparse.ArgumentParser(description="Post-process Round 8 Colab outputs locally")
    parser.add_argument("--zip", type=Path, default=RAW_3D_OUT_DIR / "round8_ai_outputs.zip")
    parser.add_argument("--stage", default="all", choices=["extract", "upscale-2d", "rig-3d", "composite-text", "all"])
    parser.add_argument("--orph-xy", default="1280,1140", help="x,y center for 'Orph-...' on 2560x1440 cg_p0_04")
    parser.add_argument("--orph-size", type=int, default=58)
    parser.add_argument("--orph-angle", type=float, default=-1.5)
    parser.add_argument("--gauge-xy", default="1280,1080", help="x,y center for '4-09' on 2560x1440 cg_p0_05")
    parser.add_argument("--gauge-size", type=int, default=56)
    parser.add_argument("--gauge-angle", type=float, default=-4.0)
    parser.add_argument("--dial-center", default="0,0", help="optional x,y dial center for subtle glass crack")
    parser.add_argument("--rc-crop", default="260,36,764,540", help="x0,y0,x1,y1 square crop for ranger_captain turn portrait")
    args = parser.parse_args()

    metrics: Dict[str, Any] = {}
    if METRICS_OUT.exists():
        try:
            metrics = json.loads(METRICS_OUT.read_text(encoding="utf-8"))
        except Exception:
            metrics = {}

    if args.stage in ("extract", "all"):
        if not args.zip.exists():
            raise FileNotFoundError(f"Colab output zip not found: {args.zip}")
        RAW_EXTRACT_DIR.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(args.zip, "r") as zf:
            zf.extractall(RAW_EXTRACT_DIR)
        CONCEPT_OUT_DIR.mkdir(parents=True, exist_ok=True)
        RAW_3D_OUT_DIR.mkdir(parents=True, exist_ok=True)
        for cid in ("kai_front.png", "ranger_captain_front.png"):
            src = RAW_EXTRACT_DIR / "concepts" / cid
            if src.exists():
                shutil.copy2(src, CONCEPT_OUT_DIR / cid)
        for mid in ("hunyuan21_kai_2048_raw.glb", "hunyuan21_ranger_captain_2048_raw.glb"):
            src = RAW_EXTRACT_DIR / "models_raw" / mid
            if src.exists():
                shutil.copy2(src, RAW_3D_OUT_DIR / mid)
        colab_m = RAW_EXTRACT_DIR / "metrics_round8_colab.json"
        if colab_m.exists():
            metrics["colab_metrics"] = json.loads(colab_m.read_text(encoding="utf-8"))

    if args.stage in ("upscale-2d", "all"):
        CG_FINAL_DIR.mkdir(parents=True, exist_ok=True)
        PORTRAITS_FINAL_DIR.mkdir(parents=True, exist_ok=True)

        cg_res = {}
        for cg_id in ALL_6_CGS:
            src = RAW_EXTRACT_DIR / "cgs_raw" / f"{cg_id}.png"
            dst = CG_FINAL_DIR / f"{cg_id}.png"
            if src.exists():
                cg_res[cg_id] = ur.upscale_one(
                    src,
                    dst,
                    model="realesrgan-x4plus-anime",
                    target_width=2560,
                    target_height=1440,
                )
        cg03 = CG_FINAL_DIR / "cg_p0_03_rock_bread_slime.png"
        if cg03.exists():
            metrics["cg03_bread_dot_clean"] = clean_bread_blue_dots(cg03)
        metrics["cgs_upscaled"] = cg_res

        p_res = {}
        for pid in ALL_17_PORTRAITS:
            src = RAW_EXTRACT_DIR / "portraits" / f"{pid}.png"
            dst = PORTRAITS_FINAL_DIR / f"{pid}.png"
            if src.exists():
                p_res[pid] = key_parchment_portrait(src, dst)
        metrics["portraits_512"] = p_res

    if args.stage in ("composite-text", "all"):
        clean_bak_dir = RAW_EXTRACT_DIR / "cgs_upscaled_clean"
        clean_bak_dir.mkdir(parents=True, exist_ok=True)
        for cg_name in ("cg_p0_03_rock_bread_slime.png", "cg_p0_04_orpheus_mural.png", "cg_p0_05_federal_gauge.png"):
            cur_p = CG_FINAL_DIR / cg_name
            bak_p = clean_bak_dir / cg_name
            if bak_p.exists():
                shutil.copy2(bak_p, cur_p)
            elif cur_p.exists():
                shutil.copy2(cur_p, bak_p)

        cg03 = CG_FINAL_DIR / "cg_p0_03_rock_bread_slime.png"
        if cg03.exists():
            metrics["cg03_bread_dot_clean"] = clean_bread_blue_dots(cg03)

        ox, oy = (int(v) for v in args.orph_xy.split(","))
        gx, gy = (int(v) for v in args.gauge_xy.split(","))
        dx, dy = (int(v) for v in args.dial_center.split(","))
        cg04 = CG_FINAL_DIR / "cg_p0_04_orpheus_mural.png"
        cg05 = CG_FINAL_DIR / "cg_p0_05_federal_gauge.png"
        comp_res = {}
        if cg04.exists():
            comp_res["cg_p0_04_orpheus_mural"] = composite_orpheus_inscription(
                cg04, pos_xy=(ox, oy), font_size=args.orph_size, angle_deg=args.orph_angle
            )
        if cg05.exists():
            comp_res["cg_p0_05_federal_gauge"] = composite_federal_stamp(
                cg05, pos_xy=(gx, gy), font_size=args.gauge_size, angle_deg=args.gauge_angle,
                add_crack=(dx > 0), dial_center_xy=(dx, dy)
            )
        metrics["cg_text_composites"] = comp_res

    if args.stage in ("rig-3d", "all"):
        delight_script = PROJECT_ROOT / "tools" / "blender" / "round4_chars" / "delight_and_skin_fix.py"
        rig_res = {}
        for cid in ("kai", "ranger_captain"):
            rep_p = PROJECT_ROOT / "scratch" / f"metrics_r8_{cid}.json"
            subprocess.run([
                BLENDER_EXE, "--background", "--python", str(delight_script),
                "--", "--char", cid, "--report", str(rep_p),
            ], check=True)
            rig_res[cid] = json.loads(rep_p.read_text(encoding="utf-8"))
        metrics["blender_rigging"] = rig_res

        TURN_PORTRAITS_DIR.mkdir(parents=True, exist_ok=True)
        rc_box = tuple(int(v) for v in args.rc_crop.split(","))
        turn_res = {}
        kai0 = PORTRAITS_FINAL_DIR / "kai_0.png"
        if kai0.exists():
            k_turn = bp.prepare_human_portrait(kai0, 22, 30, 22, 14)
            k_turn.save(TURN_PORTRAITS_DIR / "kai.png", format="PNG")
            turn_res["kai"] = {"path": "godot_project/assets/ui_round5/portraits_turn/kai.png", "size": list(k_turn.size)}
        rc_front = CONCEPT_OUT_DIR / "ranger_captain_front.png"
        if rc_front.exists():
            rc_turn = bp.prepare_monster_portrait(rc_front, rc_box)
            rc_turn.save(TURN_PORTRAITS_DIR / "ranger_captain.png", format="PNG")
            turn_res["ranger_captain"] = {"path": "godot_project/assets/ui_round5/portraits_turn/ranger_captain.png", "size": list(rc_turn.size), "crop_box": list(rc_box)}
        metrics["turn_portraits"] = turn_res

        metrics["visual_audit"] = build_prologue_3d_audit()

    METRICS_OUT.parent.mkdir(parents=True, exist_ok=True)
    METRICS_OUT.write_text(json.dumps(metrics, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[POSTPROCESS_R8] Saved {METRICS_OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
