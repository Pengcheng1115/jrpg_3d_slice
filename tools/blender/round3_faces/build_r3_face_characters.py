"""Build Round 3 2048x2048 Nano Banana 4-expression face characters (v2_aren, v2_lina, v2_baron, v2_npc_morris, v2_npc_mia).

Usage:
  E:/Blender/blender-5.2.1-windows-x64/blender.exe --background --python tools/blender/round3_faces/build_r3_face_characters.py -- --out-dir=godot_project/assets/chars_v2_staged
"""

import json
import math
import os
import sys
import time
from datetime import datetime, timezone
import bmesh
import bpy

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
ROUND2_DIR = os.path.abspath(os.path.join(THIS_DIR, "..", "round2_chars"))
PROJECT_ROOT = os.path.abspath(os.path.join(THIS_DIR, "..", "..", ".."))
for d in (THIS_DIR, ROUND2_DIR):
    if d not in sys.path:
        sys.path.insert(0, d)

from tex_palette_utils import PALETTE, create_kaykit_toon_material
from hair_and_props_geo import attach_prop_to_handslot, build_baron_warhammer, build_bread_basket_prop, build_wooden_cane
from anim_and_export_utils import add_lowercase_nla_aliases, audit_glb, ensure_consistent_normals_and_ground, export_clean_glb
from build_v2_characters import ADVENTURERS_DIR, _assign_single_material, _delete_objects, _import_free_pack_prop_if_available

from face_atlas_utils import build_and_bind_character_texture_2k
from r3_geo_and_uv_utils import (
    build_aren_hair_r3,
    build_baron_beard_r3,
    build_lina_hair_r3,
    build_mia_hair_and_apron_r3,
    build_morris_hair_and_beard_r3,
    strip_head_and_map_face_uv_r3,
    trim_knight_helmet_open_face_r3,
)

FACE_SHEETS_DIR = os.path.join(PROJECT_ROOT, "assets", "concept_art", "round3_faces")


def _verify_tile0_uv_bounds(head_obj):
    me = head_obj.data
    uv = me.uv_layers.active
    us, vs = [], []
    for p in me.polygons:
        p_vs = [uv.data[li].uv.y for li in p.loop_indices]
        if all(v < 0.25 for v in p_vs):
            for li in p.loop_indices:
                us.append(uv.data[li].uv.x)
                vs.append(uv.data[li].uv.y)
    return {
        "face_uv_verts": len(us),
        "u_range": [round(min(us), 4), round(max(us), 4)] if us else [],
        "v_range": [round(min(vs), 4), round(max(vs), 4)] if vs else [],
    }


def _adopt_obj_to_rig(obj, rig):
    if obj.parent_type == "BONE" and obj.parent_bone:
        pbone = obj.parent_bone
        loc = obj.location.copy()
        rot = obj.rotation_euler.copy()
        obj.parent = rig
        obj.parent_type = "BONE"
        obj.parent_bone = pbone
        obj.location = loc
        obj.rotation_euler = rot
    else:
        obj.parent = rig
        obj.parent_type = "OBJECT"
        for mod in obj.modifiers:
            if mod.type == "ARMATURE":
                mod.object = rig


# ---------------------------------------------------------------------------
# 1. Aren (v2_aren.glb)
# ---------------------------------------------------------------------------
def build_r3_aren(out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    knight_glb = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "Knight.glb")
    knight_tex = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "knight_texture.png")
    bpy.ops.import_scene.gltf(filepath=knight_glb)

    rig = bpy.data.objects["Rig"]
    _delete_objects([
        "Icosphere", "Knight_Helmet",
        "1H_Sword_Offhand", "2H_Sword",
        "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield",
    ])

    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN"], False),
        (1, 0): (PALETTE["AMBER_HAIR"], (210, 140, 82), PALETTE["OAK"], True),
        (0, 1): ((54, 114, 212), (82, 142, 232), (34, 74, 148), True),
        (1, 1): (PALETTE["GOLD"], (244, 200, 96), (182, 132, 34), True),
        (2, 1): ((54, 114, 212), (82, 142, 232), (34, 74, 148), True),
        (3, 0): ((226, 224, 218), (240, 238, 234), (168, 174, 184), True),
        (7, 0): ((54, 114, 212), (82, 142, 232), (34, 74, 148), True),
        (4, 0): (PALETTE["DEEP_NAVY"], (58, 80, 126), (28, 40, 68), False),
        (6, 0): (PALETTE["OAK"], (132, 86, 54), PALETTE["DARK_OAK"], True),
        (7, 1): (PALETTE["SLATE"], (94, 126, 152), (48, 68, 86), True),
        (3, 1): ((192, 202, 214), (214, 222, 232), (138, 150, 166), True),
        (5, 1): (PALETTE["OAK"], PALETTE["GOLD"], PALETTE["DARK_OAK"], True),
    }
    sheet_path = os.path.join(FACE_SHEETS_DIR, "face_sheet_aren.png")
    tile_fit = {"fit_scale": 0.96, "pivot": (0.5, 0.52), "shift_y": 0.0}
    img, tex_path, tile_stats = build_and_bind_character_texture_2k(
        "v2_aren", knight_tex, cell_overrides, sheet_path, tex_out_dir, tile_fit_cfg=tile_fit
    )
    mat = create_kaykit_toon_material("mat_v2_aren", img)

    head_obj = bpy.data.objects["Knight_Head"]
    face_uv_cfg = {"face_w": 0.66, "face_h": 0.52, "z_center": 1.56, "proj_z_min": 1.26, "proj_z_max": 1.90}
    front_be = strip_head_and_map_face_uv_r3(
        head_obj,
        remove_hair=True,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        soften_nose=True,
        nose_tuck={"x_scale": 0.72, "y_anchor": -0.425, "y_scale": 0.42, "z_anchor": 1.54, "z_scale": 0.54},
        face_uv_cfg=face_uv_cfg,
    )
    uv_info = _verify_tile0_uv_bounds(head_obj)
    build_aren_hair_r3(rig, mat, hair_cell=(1, 0))

    _assign_single_material([o for o in bpy.data.objects if o.type == "MESH"], mat)
    ensure_consistent_normals_and_ground(rig)
    add_lowercase_nla_aliases(rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["texture_res"] = "2048x2048"
    audit["texture_png"] = tex_path.replace("\\", "/")
    audit["front_face_true_boundary_edges"] = front_be
    audit["tile0_uv_info"] = uv_info
    audit["tile_skin_blend"] = tile_stats
    audit["passed"] = audit["passed"] and len(front_be) == 0
    return audit


# ---------------------------------------------------------------------------
# 2. Lina (v2_lina.glb)
# ---------------------------------------------------------------------------
def build_r3_lina(out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mage_glb = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "Mage.glb")
    mage_tex = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "mage_texture.png")
    bpy.ops.import_scene.gltf(filepath=mage_glb)

    rig = bpy.data.objects["Rig"]
    _delete_objects(["Icosphere", "Mage_Hat", "1H_Wand", "Spellbook"])

    staff = bpy.data.objects.get("2H_Staff")
    if staff is not None:
        staff.location = (0.0, -0.04, 0.0)
        staff.rotation_mode = "XYZ"
        staff.rotation_euler = (0.0, math.radians(-72.0), 0.0)

    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN"], False),
        (7, 2): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN"], False),
        (1, 0): (PALETTE["BLONDE_HAIR"], (248, 224, 146), (202, 162, 84), True),
        (0, 1): ((238, 228, 212), (246, 238, 226), (206, 190, 170), True),
        (2, 1): ((210, 56, 74), (228, 76, 94), (152, 34, 50), True),
        (5, 0): ((210, 56, 74), (228, 76, 94), (152, 34, 50), True),
        (3, 0): (PALETTE["GOLD"], (244, 200, 94), (186, 134, 38), True),
        (4, 0): ((238, 228, 212), (246, 238, 226), (206, 190, 170), True),
        (7, 1): (PALETTE["CRIMSON"], (176, 48, 64), (122, 28, 42), True),
        (3, 2): (PALETTE["OAK"], (132, 86, 54), PALETTE["DARK_OAK"], True),
        (5, 1): (PALETTE["PINE"], (192, 132, 84), PALETTE["OAK"], True),
        (3, 1): (PALETTE["PINE"], (188, 128, 82), PALETTE["OAK"], True),
        (2, 2): (PALETTE["GOLD"], (244, 202, 96), (188, 136, 38), True),
        (6, 2): ((246, 206, 86), (255, 228, 126), (206, 152, 42), True),
        (1, 2): (PALETTE["CRIMSON"], (218, 72, 88), (152, 36, 50), True),
        (0, 2): ((218, 204, 178), (228, 216, 192), (188, 172, 146), False),
    }
    sheet_path = os.path.join(FACE_SHEETS_DIR, "face_sheet_lina.png")
    tile_fit = {"fit_scale": 0.90, "pivot": (0.5, 0.52), "shift_y": 0.0}
    img, tex_path, tile_stats = build_and_bind_character_texture_2k(
        "v2_lina", mage_tex, cell_overrides, sheet_path, tex_out_dir, tile_fit_cfg=tile_fit
    )
    mat = create_kaykit_toon_material("mat_v2_lina", img)

    head_obj = bpy.data.objects["Mage_Head"]
    face_uv_cfg = {"face_w": 0.66, "face_h": 0.50, "z_center": 1.56, "proj_z_min": 1.26, "proj_z_max": 1.88}
    front_be = strip_head_and_map_face_uv_r3(
        head_obj,
        remove_hair=True,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        soften_nose=True,
        nose_tuck={"x_scale": 0.78, "y_anchor": -0.42, "y_scale": 0.48, "z_anchor": 1.54, "z_scale": 0.62},
        face_uv_cfg=face_uv_cfg,
    )
    uv_info = _verify_tile0_uv_bounds(head_obj)
    build_lina_hair_r3(rig, mat, hair_cell=(1, 0), ribbon_cell=(2, 1))

    _assign_single_material([o for o in bpy.data.objects if o.type == "MESH"], mat)
    ensure_consistent_normals_and_ground(rig)
    add_lowercase_nla_aliases(rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["texture_res"] = "2048x2048"
    audit["texture_png"] = tex_path.replace("\\", "/")
    audit["front_face_true_boundary_edges"] = front_be
    audit["tile0_uv_info"] = uv_info
    audit["tile_skin_blend"] = tile_stats
    audit["passed"] = audit["passed"] and len(front_be) == 0
    return audit


# ---------------------------------------------------------------------------
# 3. Baron (v2_baron.glb) - Barbarian body/shield + Knight arms/cape/open_helm/smooth_head + sculpted beard
# ---------------------------------------------------------------------------
def build_r3_baron(out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    barb_glb = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "Barbarian.glb")
    barb_tex = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "barbarian_texture.png")
    knight_glb = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "Knight.glb")

    bpy.ops.import_scene.gltf(filepath=barb_glb)
    main_rig = bpy.data.objects["Rig"]
    _delete_objects([
        "Icosphere", "1H_Axe", "1H_Axe_Offhand", "2H_Axe", "Mug",
        "Barbarian_Hat", "Barbarian_Cape", "Barbarian_ArmLeft", "Barbarian_ArmRight",
        "Barbarian_Head",  # Replace with closed-chin Knight_Head + sculpted chin/jaw beard so all 4 mouths read cleanly
    ])

    before_objs = set(bpy.data.objects.keys())
    before_acts = set(bpy.data.actions.keys())
    bpy.ops.import_scene.gltf(filepath=knight_glb)
    knight_objs = [bpy.data.objects[k] for k in bpy.data.objects.keys() if k not in before_objs]

    keep_knight_names = {"Knight_ArmLeft", "Knight_ArmRight", "Knight_Cape", "Knight_Helmet", "Knight_Head"}
    head_obj = None
    for kobj in knight_objs:
        base_name = kobj.name.split(".")[0]
        if base_name in keep_knight_names and kobj.type == "MESH":
            kobj.name = "Baron_" + base_name
            _adopt_obj_to_rig(kobj, main_rig)
            if base_name == "Knight_Helmet":
                trim_knight_helmet_open_face_r3(kobj)
            elif base_name == "Knight_Head":
                head_obj = kobj
        else:
            bpy.data.objects.remove(kobj, do_unlink=True)

    for aname in list(bpy.data.actions.keys()):
        if aname not in before_acts:
            bpy.data.actions.remove(bpy.data.actions[aname])

    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN"], False),
        (1, 0): ((142, 88, 52), (170, 112, 68), (94, 54, 30), True),
        (0, 1): (PALETTE["FOREST"], (92, 152, 86), (48, 96, 48), True),
        (2, 1): (PALETTE["FOREST"], (86, 146, 80), (44, 88, 44), True),
        (3, 0): ((196, 140, 70), (220, 168, 96), (138, 92, 42), True),
        (7, 0): (PALETTE["GOLD"], (242, 196, 92), (168, 118, 42), True),
        (4, 0): (PALETTE["BRONZE_DARK"], (136, 94, 48), (82, 54, 24), False),
        (6, 0): (PALETTE["OAK"], (132, 86, 54), PALETTE["DARK_OAK"], True),
        (7, 1): (PALETTE["BRONZE_DARK"], (142, 98, 52), (86, 58, 28), True),
        (3, 2): (PALETTE["DARK_OAK"], (102, 66, 42), (52, 32, 18), True),
        (4, 1): (PALETTE["FOREST"], (90, 150, 84), (48, 96, 48), True),
        (6, 1): (PALETTE["BRONZE"], (204, 148, 78), PALETTE["BRONZE_DARK"], True),
        (3, 1): (PALETTE["BRONZE"], (208, 154, 84), PALETTE["BRONZE_DARK"], True),
        (2, 2): (PALETTE["GOLD"], (242, 198, 92), (176, 126, 40), True),
        (0, 2): (PALETTE["CREAM"], PALETTE["WARM_WHITE"], PALETTE["SANDSTONE"], True),
        (5, 1): (PALETTE["PINE"], (192, 132, 84), PALETTE["OAK"], True),
    }
    sheet_path = os.path.join(FACE_SHEETS_DIR, "face_sheet_baron.png")
    tile_fit = {"fit_scale": 0.88, "pivot": (0.5, 0.54), "shift_y": -0.02}
    img, tex_path, tile_stats = build_and_bind_character_texture_2k(
        "v2_baron", barb_tex, cell_overrides, sheet_path, tex_out_dir, tile_fit_cfg=tile_fit
    )
    mat = create_kaykit_toon_material("mat_v2_baron", img)

    face_uv_cfg = {"face_w": 0.68, "face_h": 0.49, "z_center": 1.555, "proj_z_min": 1.26, "proj_z_max": 1.88}
    front_be = strip_head_and_map_face_uv_r3(
        head_obj,
        remove_hair=True,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        soften_nose=True,
        nose_tuck={"x_scale": 0.76, "y_anchor": -0.425, "y_scale": 0.44, "z_anchor": 1.54, "z_scale": 0.56},
        face_uv_cfg=face_uv_cfg,
    )
    uv_info = _verify_tile0_uv_bounds(head_obj)
    build_baron_beard_r3(main_rig, mat, hair_cell=(1, 0))

    ext_hammer = _import_free_pack_prop_if_available(
        PROJECT_ROOT,
        [
            "godot_project/assets/kaykit_library/weapons_tools/hammer_A.glb",
            "godot_project/assets/kaykit_library/weapons_tools/hammer_B.glb",
            "godot_project/assets/kaykit_library/weapons_tools/warhammer.glb",
        ],
        "Baron_Warhammer_Lib",
    )
    if ext_hammer is not None:
        ext_hammer.scale = (0.84, 0.84, 0.84)
        bpy.ops.object.select_all(action="DESELECT")
        ext_hammer.select_set(True)
        bpy.context.view_layer.objects.active = ext_hammer
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        attach_prop_to_handslot(ext_hammer, main_rig, "handslot.r", local_offset=(0.0, -0.05, 0.05))
    else:
        build_baron_warhammer(main_rig, mat, wood_cell=(5, 1), bronze_cell=(3, 1), gold_cell=(2, 1))

    baron_meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Baron_Warhammer_Lib"]
    _assign_single_material(baron_meshes, mat)

    ensure_consistent_normals_and_ground(main_rig)
    add_lowercase_nla_aliases(main_rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["texture_res"] = "2048x2048"
    audit["texture_png"] = tex_path.replace("\\", "/")
    audit["front_face_true_boundary_edges"] = front_be
    audit["tile0_uv_info"] = uv_info
    audit["tile_skin_blend"] = tile_stats
    audit["passed"] = audit["passed"] and len(front_be) == 0
    return audit


# ---------------------------------------------------------------------------
# 4. Mayor Morris (v2_npc_morris.glb)
# ---------------------------------------------------------------------------
def build_r3_npc_morris(out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mage_glb = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "Mage.glb")
    mage_tex = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "mage_texture.png")
    bpy.ops.import_scene.gltf(filepath=mage_glb)

    rig = bpy.data.objects["Rig"]
    _delete_objects(["Icosphere", "Mage_Hat", "Mage_Cape", "1H_Wand", "2H_Staff", "Spellbook", "Spellbook_open"])

    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN"], False),
        (7, 2): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN"], False),
        (1, 0): (PALETTE["WHITE_HAIR"], (250, 248, 242), (204, 198, 188), True),
        (0, 1): (PALETTE["OLIVE"], (152, 178, 98), (94, 118, 56), True),
        (5, 0): (PALETTE["CREAM"], (250, 244, 232), PALETTE["SANDSTONE"], True),
        (3, 0): (PALETTE["GOLD"], (244, 196, 86), (182, 132, 36), True),
        (4, 0): (PALETTE["CREAM"], (248, 242, 230), PALETTE["SANDSTONE"], True),
        (7, 1): (PALETTE["OAK"], (126, 84, 54), PALETTE["DARK_OAK"], True),
        (3, 2): (PALETTE["DARK_OAK"], (102, 66, 42), (52, 32, 18), True),
        (5, 1): (PALETTE["PINE"], (192, 134, 86), PALETTE["OAK"], True),
        (3, 1): (PALETTE["GOLD"], (246, 200, 92), (184, 134, 38), True),
    }
    sheet_path = os.path.join(FACE_SHEETS_DIR, "face_sheet_morris.png")
    tile_fit = {"fit_scale": 0.96, "pivot": (0.5, 0.50), "shift_y": 0.02}
    img, tex_path, tile_stats = build_and_bind_character_texture_2k(
        "v2_npc_morris", mage_tex, cell_overrides, sheet_path, tex_out_dir, tile_fit_cfg=tile_fit
    )
    mat = create_kaykit_toon_material("mat_v2_npc_morris", img)

    head_obj = bpy.data.objects["Mage_Head"]
    face_uv_cfg = {"face_w": 0.72, "face_h": 0.52, "z_center": 1.56, "proj_z_min": 1.26, "proj_z_max": 1.88}
    front_be = strip_head_and_map_face_uv_r3(
        head_obj,
        remove_hair=True,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        soften_nose=True,
        nose_tuck={"x_scale": 0.78, "y_anchor": -0.42, "y_scale": 0.46, "z_anchor": 1.545, "z_scale": 0.60},
        face_uv_cfg=face_uv_cfg,
    )
    uv_info = _verify_tile0_uv_bounds(head_obj)
    build_morris_hair_and_beard_r3(rig, mat, hair_cell=(1, 0))
    build_wooden_cane(rig, mat, wood_cell=(5, 1), gold_cell=(3, 1))

    _assign_single_material([o for o in bpy.data.objects if o.type == "MESH"], mat)
    ensure_consistent_normals_and_ground(rig)
    add_lowercase_nla_aliases(rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["texture_res"] = "2048x2048"
    audit["texture_png"] = tex_path.replace("\\", "/")
    audit["front_face_true_boundary_edges"] = front_be
    audit["tile0_uv_info"] = uv_info
    audit["tile_skin_blend"] = tile_stats
    audit["passed"] = audit["passed"] and len(front_be) == 0
    return audit


# ---------------------------------------------------------------------------
# 5. Baker Girl Mia (v2_npc_mia.glb)
# ---------------------------------------------------------------------------
def build_r3_npc_mia(out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mage_glb = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "Mage.glb")
    mage_tex = os.path.join(PROJECT_ROOT, ADVENTURERS_DIR, "mage_texture.png")
    bpy.ops.import_scene.gltf(filepath=mage_glb)

    rig = bpy.data.objects["Rig"]
    _delete_objects(["Icosphere", "Mage_Hat", "Mage_Cape", "1H_Wand", "2H_Staff", "Spellbook", "Spellbook_open"])

    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN"], False),
        (7, 2): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN"], False),
        (1, 0): (PALETTE["ORANGE_HAIR"], (230, 126, 76), (156, 66, 36), True),
        (0, 1): (PALETTE["SKY"], (156, 214, 244), (92, 162, 206), True),
        (5, 0): (PALETTE["APRICOT"], (252, 214, 108), (206, 152, 44), True),
        (3, 0): (PALETTE["CREAM"], (252, 248, 240), PALETTE["SANDSTONE"], True),
        (4, 0): (PALETTE["CREAM"], (252, 248, 240), PALETTE["SANDSTONE"], True),
        (7, 1): (PALETTE["SKY"], (122, 184, 222), (76, 134, 178), True),
        (3, 2): (PALETTE["OAK"], (136, 90, 58), PALETTE["DARK_OAK"], True),
        (5, 1): (PALETTE["PINE"], (198, 146, 94), (138, 92, 52), True),
        (3, 1): (PALETTE["GOLD"], (242, 194, 92), (192, 128, 46), True),
    }
    sheet_path = os.path.join(FACE_SHEETS_DIR, "face_sheet_mia.png")
    tile_fit = {"fit_scale": 0.94, "pivot": (0.5, 0.50), "shift_y": 0.0}
    img, tex_path, tile_stats = build_and_bind_character_texture_2k(
        "v2_npc_mia", mage_tex, cell_overrides, sheet_path, tex_out_dir, tile_fit_cfg=tile_fit
    )
    mat = create_kaykit_toon_material("mat_v2_npc_mia", img)

    head_obj = bpy.data.objects["Mage_Head"]
    face_uv_cfg = {"face_w": 0.66, "face_h": 0.50, "z_center": 1.56, "proj_z_min": 1.26, "proj_z_max": 1.88}
    front_be = strip_head_and_map_face_uv_r3(
        head_obj,
        remove_hair=True,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        soften_nose=True,
        nose_tuck={"x_scale": 0.78, "y_anchor": -0.42, "y_scale": 0.48, "z_anchor": 1.54, "z_scale": 0.62},
        face_uv_cfg=face_uv_cfg,
    )
    uv_info = _verify_tile0_uv_bounds(head_obj)
    body_obj = bpy.data.objects["Mage_Body"]
    build_mia_hair_and_apron_r3(
        rig, body_obj, mat,
        hair_cell=(1, 0), band_cell=(0, 1), apron_cell=(5, 0), trim_cell=(3, 0),
    )

    ext_basket = _import_free_pack_prop_if_available(
        PROJECT_ROOT,
        ["godot_project/assets/kaykit_library/weapons_tools/held_basket_A.glb"],
        "Mia_BreadBasket_Lib",
    )
    ext_bag1 = _import_free_pack_prop_if_available(
        PROJECT_ROOT,
        ["godot_project/assets/kaykit_library/weapons_tools/held_baguette.glb"],
        "Mia_Baguette1_Lib",
    )
    ext_bag2 = _import_free_pack_prop_if_available(
        PROJECT_ROOT,
        ["godot_project/assets/kaykit_library/weapons_tools/held_croissant.glb"],
        "Mia_Croissant_Lib",
    )
    if ext_basket is not None:
        base_basket_mat = ext_basket.data.materials[0] if ext_basket.data.materials else None
        parts = [ext_basket]
        if ext_bag1 is not None:
            ext_bag1.location = (-0.08, 0.0, 0.14)
            ext_bag1.rotation_euler = (math.radians(32.0), math.radians(15.0), math.radians(22.0))
            if base_basket_mat is not None:
                ext_bag1.data.materials.clear()
                ext_bag1.data.materials.append(base_basket_mat)
            parts.append(ext_bag1)
        if ext_bag2 is not None:
            ext_bag2.location = (0.12, 0.02, 0.16)
            ext_bag2.rotation_euler = (math.radians(-18.0), math.radians(-12.0), math.radians(-20.0))
            if base_basket_mat is not None:
                ext_bag2.data.materials.clear()
                ext_bag2.data.materials.append(base_basket_mat)
            parts.append(ext_bag2)
        bpy.ops.object.select_all(action="DESELECT")
        for p in parts:
            p.select_set(True)
        bpy.context.view_layer.objects.active = ext_basket
        if len(parts) > 1:
            bpy.ops.object.join()
        ext_basket.name = "Mia_Bread_Lib"
        ext_basket.scale = (0.68, 0.68, 0.68)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        attach_prop_to_handslot(ext_basket, rig, "handslot.l", local_offset=(0.06, -0.02, 0.04), local_euler=(0.0, math.radians(90.0), 0.0))
    else:
        build_bread_basket_prop(rig, mat, basket_cell=(5, 1), bread_cell=(3, 1))

    mia_meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Mia_Bread_Lib"]
    _assign_single_material(mia_meshes, mat)

    ensure_consistent_normals_and_ground(rig)
    add_lowercase_nla_aliases(rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["texture_res"] = "2048x2048"
    audit["texture_png"] = tex_path.replace("\\", "/")
    audit["front_face_true_boundary_edges"] = front_be
    audit["tile0_uv_info"] = uv_info
    audit["tile_skin_blend"] = tile_stats
    audit["passed"] = audit["passed"] and len(front_be) == 0
    return audit


def main():
    t_start = time.time()
    # Default strictly to staged folder to avoid colliding with @render-cam Section 1 captures!
    out_dir_rel = os.path.join("godot_project", "assets", "chars_v2_staged")
    only_filter = None

    user_args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    for arg in user_args:
        if arg.startswith("--out-dir="):
            out_dir_rel = arg.split("=", 1)[1].strip()
        elif arg.startswith("--only="):
            only_filter = arg.split("=", 1)[1].strip()

    out_dir = out_dir_rel if os.path.isabs(out_dir_rel) else os.path.join(PROJECT_ROOT, out_dir_rel)
    tex_dir = os.path.join(out_dir, "textures")
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(tex_dir, exist_ok=True)

    jobs = [
        ("v2_aren", lambda: build_r3_aren(os.path.join(out_dir, "v2_aren.glb"), tex_dir)),
        ("v2_lina", lambda: build_r3_lina(os.path.join(out_dir, "v2_lina.glb"), tex_dir)),
        ("v2_baron", lambda: build_r3_baron(os.path.join(out_dir, "v2_baron.glb"), tex_dir)),
        ("v2_npc_morris", lambda: build_r3_npc_morris(os.path.join(out_dir, "v2_npc_morris.glb"), tex_dir)),
        ("v2_npc_mia", lambda: build_r3_npc_mia(os.path.join(out_dir, "v2_npc_mia.glb"), tex_dir)),
    ]

    results = []
    for cid, fn in jobs:
        if only_filter and only_filter != cid:
            continue
        print(f"=== [R3-FACES] Building {cid} -> {out_dir} ===")
        audit = fn()
        audit["id"] = cid
        results.append(audit)
        print(
            f"[R3-AUDIT] {cid:14s} pass={audit['passed']} tris={audit['tris']} bones={audit['bones']} "
            f"anims={audit['animation_count']} front_be={len(audit['front_face_true_boundary_edges'])} "
            f"uv_t0={audit['tile0_uv_info']} sec={audit['build_sec']}s"
        )

    total_sec = round(time.time() - t_start, 2)
    audit_path = os.path.join(out_dir, "r3_faces_build_audit.json")
    with open(audit_path, "w", encoding="utf-8") as f:
        json.dump({
            "generated_at_utc": datetime.now(timezone.utc).isoformat(),
            "out_dir": out_dir.replace("\\", "/"),
            "total_build_sec": total_sec,
            "all_passed": all(r["passed"] for r in results),
            "characters": results,
        }, f, ensure_ascii=False, indent=2)
    print(f"[R3-FACES] Done in {total_sec}s | all_passed={all(r['passed'] for r in results)} -> {audit_path}")
    if not all(r["passed"] for r in results):
        sys.exit(1)


if __name__ == "__main__":
    main()
