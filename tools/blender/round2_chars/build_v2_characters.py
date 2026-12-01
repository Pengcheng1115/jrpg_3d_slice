"""Build all 5 distinct Round 2 characters (v2_aren, v2_lina, v2_baron, v2_npc_morris, v2_npc_mia).

Combines all 3 KayKit character expansion methods:
1. Texture repainting + high-res painted anime/JRPG faces on Row 3 atlas
2. Blender-scripted KayKit-style rounded beveled hairstyles, beards, aprons, and props
3. Cross-character kitbashing (Knight armor/pauldrons/cape/open helm + Barbarian body/head/shield)

Preserves all 76 KayKit Adventurers actions AND adds lowercase aliases:
  idle <- Idle, walk <- Walking_A, run <- Running_A,
  attack <- 1H_Melee_Attack_Chop, cast <- Spellcast_Shoot, hit <- Hit_A, death <- Death_A
"""

import math
import os
import time
import bmesh
import bpy

from tex_palette_utils import PALETTE, build_and_bind_character_texture, create_kaykit_toon_material
from hair_and_props_geo import (
    attach_prop_to_handslot,
    build_aren_hair,
    build_baron_warhammer,
    build_bread_basket_prop,
    build_lina_hair,
    build_mia_hair_and_apron,
    build_morris_hair_and_beard,
    build_wooden_cane,
)
from anim_and_export_utils import (
    add_lowercase_nla_aliases,
    audit_glb,
    ensure_consistent_normals_and_ground,
    export_clean_glb,
    strip_head_and_map_face_uv,
)


ADVENTURERS_DIR = os.path.join(
    "third_party_packs", "kaykit", "extracted",
    "KayKit-Character-Pack-Adventures-1.0", "KayKit-Character-Pack-Adventures-1.0-main",
    "addons", "kaykit_character_pack_adventures", "Characters", "gltf"
)


def _delete_objects(names_to_delete):
    bpy.ops.object.select_all(action="DESELECT")
    for name in names_to_delete:
        obj = bpy.data.objects.get(name)
        if obj is not None:
            bpy.data.objects.remove(obj, do_unlink=True)


def _assign_single_material(objs, mat):
    for obj in objs:
        if obj.type != "MESH":
            continue
        obj.data.materials.clear()
        obj.data.materials.append(mat)


def _import_free_pack_prop_if_available(project_root, candidate_rel_paths, prop_name):
    """Check if @free-packs placed a matching .glb in kaykit_library; return imported mesh or None."""
    for rel in candidate_rel_paths:
        full = os.path.join(project_root, rel)
        if os.path.exists(full):
            before = set(bpy.data.objects.keys())
            bpy.ops.import_scene.gltf(filepath=full)
            added = [bpy.data.objects[k] for k in bpy.data.objects.keys() if k not in before]
            meshes = [o for o in added if o.type == "MESH"]
            empties = [o for o in added if o.type != "MESH"]
            if meshes:
                # Join into a single mesh object if multiple
                bpy.ops.object.select_all(action="DESELECT")
                for m in meshes:
                    m.parent = None
                    m.select_set(True)
                bpy.context.view_layer.objects.active = meshes[0]
                if len(meshes) > 1:
                    bpy.ops.object.join()
                joined = bpy.context.view_layer.objects.active
                joined.name = prop_name
                for e in empties:
                    bpy.data.objects.remove(e, do_unlink=True)
                return joined
    return None


def _trim_knight_helmet_open_face(helmet_obj):
    """Remove lower front visor polygons from Knight_Helmet so Baron's determined bearded face shows."""
    me = helmet_obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    to_del = []
    for f in bm.faces:
        c = f.calc_center_median()
        # Keep crown, top crest, back & side cheek guards; cut open visor front (y < -0.10, z < 0.42)
        if c.y < -0.10 and c.z < 0.42:
            to_del.append(f)
    if to_del:
        bmesh.ops.delete(bm, geom=to_del, context="FACES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.update()


# ---------------------------------------------------------------------------
# 1. Aren (v2_aren.glb) - Knight base + all 3 methods
# ---------------------------------------------------------------------------
def build_v2_aren(project_root, out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    knight_glb = os.path.join(project_root, ADVENTURERS_DIR, "Knight.glb")
    knight_tex = os.path.join(project_root, ADVENTURERS_DIR, "knight_texture.png")
    bpy.ops.import_scene.gltf(filepath=knight_glb)

    rig = bpy.data.objects["Rig"]
    _delete_objects([
        "Icosphere", "Knight_Helmet",
        "1H_Sword_Offhand", "2H_Sword",
        "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield",
    ])

    face_cfg = {
        "skin_color": PALETTE["SKIN"],
        "shadow_color": PALETTE["SKIN_SHADOW"],
        "iris_color": (196, 122, 42),
        "brow_color": PALETTE["OAK"],
        "brow_tilt": -0.08,
        "brow_thick": 0.015,
        "mouth_style": "determined",
        "mouth_w": 0.058,
        "z_center": 1.56,
        "eye_z": 1.615,
        "eye_x": 0.188,
        "eye_rx": 0.070,
        "eye_ry": 0.084,
        "blush_strength": 0.30,
    }
    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN_SHADOW"], False),
        (1, 0): (PALETTE["AMBER_HAIR"], (210, 140, 82), PALETTE["OAK"], True),
        (0, 1): ((54, 114, 212), (82, 142, 232), (34, 74, 148), True),                  # Hero cobalt cape & chest tabard
        (1, 1): (PALETTE["GOLD"], (244, 200, 96), (182, 132, 34), True),                # Gold collar & crest clasp
        (2, 1): ((54, 114, 212), (82, 142, 232), (34, 74, 148), True),                  # Cobalt waist sash & shoulder trim
        (3, 0): ((226, 224, 218), (240, 238, 234), (168, 174, 184), True),              # Warm silver-white armor plates
        (7, 0): ((54, 114, 212), (82, 142, 232), (34, 74, 148), True),                  # Cobalt blue shoulder/knee/chest trim!
        (4, 0): (PALETTE["DEEP_NAVY"], (58, 80, 126), (28, 40, 68), False),             # Joint padding
        (6, 0): (PALETTE["OAK"], (132, 86, 54), PALETTE["DARK_OAK"], True),            # Belts & straps
        (7, 1): (PALETTE["SLATE"], (94, 126, 152), (48, 68, 86), True),               # Trousers & boot dark
        (3, 1): ((192, 202, 214), (214, 222, 232), (138, 150, 166), True),              # 1H sword forged steel blade (non-blown-out)
        (5, 1): (PALETTE["OAK"], PALETTE["GOLD"], PALETTE["DARK_OAK"], True),          # Sword hilt/guard
    }
    img, tex_path = build_and_bind_character_texture("v2_aren", knight_tex, cell_overrides, face_cfg, tex_out_dir)
    mat = create_kaykit_toon_material("mat_v2_aren", img)

    head_obj = bpy.data.objects["Knight_Head"]
    strip_head_and_map_face_uv(
        head_obj,
        remove_hair=True,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        face_uv_cfg=face_cfg,
    )
    build_aren_hair(rig, mat, hair_cell=(1, 0))

    _assign_single_material([o for o in bpy.data.objects if o.type == "MESH"], mat)
    ensure_consistent_normals_and_ground(rig)
    add_lowercase_nla_aliases(rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["method"] = "all_3_methods (Knight base + remove helmet + scripted amber hair + painted determined big-eye face + cobalt/silver repaint + 1H_Sword)"
    audit["texture_png"] = tex_path.replace("\\", "/")
    return audit


# ---------------------------------------------------------------------------
# 2. Lina (v2_lina.glb) - Mage base + twin-tails + smile + cream/crimson + staff & open book
# ---------------------------------------------------------------------------
def build_v2_lina(project_root, out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mage_glb = os.path.join(project_root, ADVENTURERS_DIR, "Mage.glb")
    mage_tex = os.path.join(project_root, ADVENTURERS_DIR, "mage_texture.png")
    bpy.ops.import_scene.gltf(filepath=mage_glb)

    rig = bpy.data.objects["Rig"]
    _delete_objects(["Icosphere", "Mage_Hat", "1H_Wand", "Spellbook"])

    # Keep 2H_Staff in right hand tilted cleanly upright (orb is at -Z; in handslot.r -Y rot lifts -Z toward -X = WORLD UP!)
    staff = bpy.data.objects.get("2H_Staff")
    if staff is not None:
        staff.location = (0.0, -0.04, 0.0)
        staff.rotation_mode = "XYZ"
        staff.rotation_euler = (0.0, math.radians(-72.0), 0.0)

    face_cfg = {
        "skin_color": PALETTE["SKIN"],
        "shadow_color": PALETTE["SKIN_SHADOW"],
        "iris_color": (68, 154, 142),    # Gentle bright teal-emerald anime eyes
        "brow_color": PALETTE["PINE"],
        "brow_tilt": 0.08,
        "brow_thick": 0.012,
        "mouth_style": "smile",
        "mouth_z": 1.405,
        "mouth_w": 0.060,
        "z_center": 1.56,
        "eye_z": 1.612,
        "eye_x": 0.186,
        "eye_rx": 0.072,
        "eye_ry": 0.086,
        "blush_strength": 0.50,
    }
    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN_SHADOW"], False),
        (7, 2): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN_SHADOW"], False),  # Mage hands
        (1, 0): (PALETTE["BLONDE_HAIR"], (248, 224, 146), (202, 162, 84), True),    # Light blonde twin-tails
        (0, 1): ((238, 228, 212), (246, 238, 226), (206, 190, 170), True),              # Warm cream-white robe (non-blooming)
        (2, 1): ((210, 56, 74), (228, 76, 94), (152, 34, 50), True),                  # Madder crimson cape & hair ribbons
        (5, 0): ((210, 56, 74), (228, 76, 94), (152, 34, 50), True),                  # Madder crimson robe trim
        (3, 0): (PALETTE["GOLD"], (244, 200, 94), (186, 134, 38), True),              # Gold clasps & belt trim
        (4, 0): ((238, 228, 212), (246, 238, 226), (206, 190, 170), True),            # Sleeve cuff warm white
        (7, 1): (PALETTE["CRIMSON"], (176, 48, 64), (122, 28, 42), True),             # Inner skirt accent
        (3, 2): (PALETTE["OAK"], (132, 86, 54), PALETTE["DARK_OAK"], True),           # Boots
        (5, 1): (PALETTE["PINE"], (192, 132, 84), PALETTE["OAK"], True),              # Wooden staff shaft & book spine
        (3, 1): (PALETTE["PINE"], (188, 128, 82), PALETTE["OAK"], True),              # Wooden staff details
        (2, 2): (PALETTE["GOLD"], (244, 202, 96), (188, 136, 38), True),              # Star finial brass cradle
        (6, 2): ((246, 206, 86), (255, 228, 126), (206, 152, 42), True),              # Warm gold star crystal orb
        (1, 2): (PALETTE["CRIMSON"], (218, 72, 88), (152, 36, 50), True),             # Open spellbook cover
        (0, 2): ((218, 204, 178), (228, 216, 192), (188, 172, 146), False),           # Warm parchment book pages (non-blown-out)
    }
    img, tex_path = build_and_bind_character_texture("v2_lina", mage_tex, cell_overrides, face_cfg, tex_out_dir)
    mat = create_kaykit_toon_material("mat_v2_lina", img)

    head_obj = bpy.data.objects["Mage_Head"]
    strip_head_and_map_face_uv(
        head_obj,
        remove_hair=True,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        soften_nose=True,
        face_uv_cfg=face_cfg,
    )
    build_lina_hair(rig, mat, hair_cell=(1, 0), ribbon_cell=(2, 1))

    _assign_single_material([o for o in bpy.data.objects if o.type == "MESH"], mat)
    ensure_consistent_normals_and_ground(rig)
    add_lowercase_nla_aliases(rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["method"] = "recolor + scripted_hair + face_repaint + weapon_swap (Mage base + blonde twin-tails/crimson ribbons + gentle smile + warm white/crimson robe + wooden star staff & open spellbook)"
    audit["texture_png"] = tex_path.replace("\\", "/")
    return audit


# ---------------------------------------------------------------------------
# 3. Baron (v2_baron.glb) - Cross-character kitbash (Barbarian + Knight) + Forest Green & Antique Bronze
# ---------------------------------------------------------------------------
def build_v2_baron(project_root, out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    barb_glb = os.path.join(project_root, ADVENTURERS_DIR, "Barbarian.glb")
    barb_tex = os.path.join(project_root, ADVENTURERS_DIR, "barbarian_texture.png")
    knight_glb = os.path.join(project_root, ADVENTURERS_DIR, "Knight.glb")

    # Import Barbarian as primary rig & body/head/legs/shield
    bpy.ops.import_scene.gltf(filepath=barb_glb)
    main_rig = bpy.data.objects["Rig"]
    _delete_objects(["Icosphere", "1H_Axe", "1H_Axe_Offhand", "2H_Axe", "Mug", "Barbarian_Hat", "Barbarian_Cape", "Barbarian_ArmLeft", "Barbarian_ArmRight"])

    # Import Knight into same scene to harvest heavy knight pauldrons/arms, cape, and open-face helmet
    before_objs = set(bpy.data.objects.keys())
    before_acts = set(bpy.data.actions.keys())
    bpy.ops.import_scene.gltf(filepath=knight_glb)
    knight_objs = [bpy.data.objects[k] for k in bpy.data.objects.keys() if k not in before_objs]

    keep_knight_names = {"Knight_ArmLeft", "Knight_ArmRight", "Knight_Cape", "Knight_Helmet"}
    adopted = []
    for kobj in knight_objs:
        # Check prefix or base name in case Blender appended .001
        base_name = kobj.name.split(".")[0]
        if base_name in keep_knight_names and kobj.type == "MESH":
            kobj.name = "Baron_" + base_name
            if kobj.parent_type == "BONE" and kobj.parent_bone:
                pbone = kobj.parent_bone
                loc = kobj.location.copy()
                rot = kobj.rotation_euler.copy()
                kobj.parent = main_rig
                kobj.parent_type = "BONE"
                kobj.parent_bone = pbone
                kobj.location = loc
                kobj.rotation_euler = rot
            else:
                kobj.parent = main_rig
                kobj.parent_type = "OBJECT"
                for mod in kobj.modifiers:
                    if mod.type == "ARMATURE":
                        mod.object = main_rig
            if base_name == "Knight_Helmet":
                _trim_knight_helmet_open_face(kobj)
            adopted.append(kobj)
        else:
            bpy.data.objects.remove(kobj, do_unlink=True)

    # Clean up duplicate actions imported from Knight.glb
    for aname in list(bpy.data.actions.keys()):
        if aname not in before_acts:
            bpy.data.actions.remove(bpy.data.actions[aname])

    face_cfg = {
        "skin_color": PALETTE["SKIN"],
        "shadow_color": PALETTE["SKIN_SHADOW"],
        "iris_color": (118, 72, 38),
        "brow_color": PALETTE["CHESTNUT"],
        "brow_tilt": -0.18,
        "brow_thick": 0.018,
        "show_mouth": False,           # Barbarian 3D beard & mustache already frame lower face cleanly
        "z_center": 1.56,
        "eye_z": 1.622,
        "eye_x": 0.190,
        "eye_rx": 0.066,
        "eye_ry": 0.078,
        "proj_z_min": 1.46,
        "proj_z_max": 1.90,
        "blush_strength": 0.22,
    }
    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN_SHADOW"], False),
        (1, 0): ((142, 88, 52), (170, 112, 68), (94, 54, 30), True),                  # Rich readable chestnut hair & beard
        (0, 1): (PALETTE["FOREST"], (92, 152, 86), (48, 96, 48), True),             # Forest green chest & Knight cape!
        (2, 1): (PALETTE["FOREST"], (86, 146, 80), (44, 88, 44), True),             # Forest green war kilt & trim
        (3, 0): ((196, 140, 70), (220, 168, 96), (138, 92, 42), True),                # Warmer antique bronze Knight arms & open helm!
        (7, 0): (PALETTE["GOLD"], (242, 196, 92), (168, 118, 42), True),            # Antique bronze/gold armor trim & fur collar
        (4, 0): (PALETTE["BRONZE_DARK"], (136, 94, 48), (82, 54, 24), False),       # Arm joint bronze dark
        (6, 0): (PALETTE["OAK"], (132, 86, 54), PALETTE["DARK_OAK"], True),         # Leather straps & tunic base
        (7, 1): (PALETTE["BRONZE_DARK"], (142, 98, 52), (86, 58, 28), True),        # Leg plates/straps
        (3, 2): (PALETTE["DARK_OAK"], (102, 66, 42), (52, 32, 18), True),           # Heavy boots
        # Round shield cells
        (4, 1): (PALETTE["FOREST"], (90, 150, 84), (48, 96, 48), True),             # Shield wood body
        (6, 1): (PALETTE["BRONZE"], (204, 148, 78), PALETTE["BRONZE_DARK"], True),  # Shield bronze rim
        (3, 1): (PALETTE["BRONZE"], (208, 154, 84), PALETTE["BRONZE_DARK"], True),  # Shield boss / warhammer head
        (2, 2): (PALETTE["GOLD"], (242, 198, 92), (176, 126, 40), True),            # Shield & weapon gold rivets
        (0, 2): (PALETTE["CREAM"], PALETTE["WARM_WHITE"], PALETTE["SANDSTONE"], True),
        (5, 1): (PALETTE["PINE"], (192, 132, 84), PALETTE["OAK"], True),            # Warhammer oak shaft
    }
    img, tex_path = build_and_bind_character_texture("v2_baron", barb_tex, cell_overrides, face_cfg, tex_out_dir)
    mat = create_kaykit_toon_material("mat_v2_baron", img)

    head_obj = bpy.data.objects["Barbarian_Head"]
    strip_head_and_map_face_uv(
        head_obj,
        remove_hair=False,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        remove_beard=False,
        face_uv_cfg=face_cfg,
    )

    # Mount Warhammer in handslot.r (prefer @free-packs Fantasy Weapons Bits hammer_A.glb, else procedural KayKit warhammer)
    ext_hammer = _import_free_pack_prop_if_available(
        project_root,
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

    # Color only non-external meshes with mat_v2_baron (external library GLBs keep their own embedded texture if used)
    baron_meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Baron_Warhammer_Lib"]
    _assign_single_material(baron_meshes, mat)

    ensure_consistent_normals_and_ground(main_rig)
    add_lowercase_nla_aliases(main_rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["method"] = "cross_character_kitbash + recolor (Barbarian body/head/round_shield + Knight arms/pauldrons/cape/open_helm + Bronze/ForestGreen palette + 1H Warhammer)"
    audit["texture_png"] = tex_path.replace("\\", "/")
    return audit


# ---------------------------------------------------------------------------
# 4. Mayor Morris (v2_npc_morris.glb) - Mage base + white hair/brows/beard + olive robe + wooden cane
# ---------------------------------------------------------------------------
def build_v2_npc_morris(project_root, out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mage_glb = os.path.join(project_root, ADVENTURERS_DIR, "Mage.glb")
    mage_tex = os.path.join(project_root, ADVENTURERS_DIR, "mage_texture.png")
    bpy.ops.import_scene.gltf(filepath=mage_glb)

    rig = bpy.data.objects["Rig"]
    _delete_objects(["Icosphere", "Mage_Hat", "Mage_Cape", "1H_Wand", "2H_Staff", "Spellbook", "Spellbook_open"])

    face_cfg = {
        "skin_color": PALETTE["SKIN"],
        "shadow_color": PALETTE["SKIN_SHADOW"],
        "iris_color": (106, 72, 46),
        "eye_style": "gentle_crescent",
        "show_brows": False,           # Morris uses chunky 3D white eyebrows!
        "elder_lines": True,
        "mouth_style": "smile",
        "z_center": 1.56,
        "eye_z": 1.618,
        "eye_x": 0.188,
        "eye_rx": 0.068,
        "eye_ry": 0.072,
        "mouth_z": 1.375,
        "mouth_w": 0.068,
        "blush_strength": 0.36,
    }
    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN_SHADOW"], False),
        (7, 2): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN_SHADOW"], False),
        (1, 0): (PALETTE["WHITE_HAIR"], (250, 248, 242), (204, 198, 188), True),    # White hair, brows, mustache, beard
        (0, 1): (PALETTE["OLIVE"], (152, 178, 98), (94, 118, 56), True),           # Warm olive green mayor robe
        (5, 0): (PALETTE["CREAM"], (250, 244, 232), PALETTE["SANDSTONE"], True),    # Cream lapel & cuff trim
        (3, 0): (PALETTE["GOLD"], (244, 196, 86), (182, 132, 36), True),            # Brass gold buttons/cane knob
        (4, 0): (PALETTE["CREAM"], (248, 242, 230), PALETTE["SANDSTONE"], True),    # Inner sleeve shirt
        (7, 1): (PALETTE["OAK"], (126, 84, 54), PALETTE["DARK_OAK"], True),          # Lower trousers
        (3, 2): (PALETTE["DARK_OAK"], (102, 66, 42), (52, 32, 18), True),           # Mayor leather shoes
        (5, 1): (PALETTE["PINE"], (192, 134, 86), PALETTE["OAK"], True),            # Wooden walking cane shaft
        (3, 1): (PALETTE["GOLD"], (246, 200, 92), (184, 134, 38), True),            # Cane brass knob
    }
    img, tex_path = build_and_bind_character_texture("v2_npc_morris", mage_tex, cell_overrides, face_cfg, tex_out_dir)
    mat = create_kaykit_toon_material("mat_v2_npc_morris", img)

    head_obj = bpy.data.objects["Mage_Head"]
    strip_head_and_map_face_uv(
        head_obj,
        remove_hair=True,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        face_uv_cfg=face_cfg,
    )
    build_morris_hair_and_beard(rig, mat, hair_cell=(1, 0))
    build_wooden_cane(rig, mat, wood_cell=(5, 1), gold_cell=(3, 1))

    _assign_single_material([o for o in bpy.data.objects if o.type == "MESH"], mat)
    ensure_consistent_normals_and_ground(rig)
    add_lowercase_nla_aliases(rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["method"] = "scripted_hair_beard + face_repaint + prop_swap + recolor (Mage coat base + white hair/brows/beard + kindly elder face + warm olive mayor coat + wooden cane)"
    audit["texture_png"] = tex_path.replace("\\", "/")
    return audit


# ---------------------------------------------------------------------------
# 5. Baker Girl Mia (v2_npc_mia.glb) - Mage flared dress + double-bun hair + apricot apron + bread basket
# ---------------------------------------------------------------------------
def build_v2_npc_mia(project_root, out_glb_path, tex_out_dir):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mage_glb = os.path.join(project_root, ADVENTURERS_DIR, "Mage.glb")
    mage_tex = os.path.join(project_root, ADVENTURERS_DIR, "mage_texture.png")
    bpy.ops.import_scene.gltf(filepath=mage_glb)

    rig = bpy.data.objects["Rig"]
    _delete_objects(["Icosphere", "Mage_Hat", "Mage_Cape", "1H_Wand", "2H_Staff", "Spellbook", "Spellbook_open"])

    face_cfg = {
        "skin_color": PALETTE["SKIN"],
        "shadow_color": PALETTE["SKIN_SHADOW"],
        "iris_color": (204, 114, 48),    # Cheerful warm amber-hazel eyes
        "brow_color": PALETTE["TERRACOTTA"],
        "brow_tilt": 0.06,
        "brow_thick": 0.012,
        "mouth_style": "open_smile",     # Cheerful energetic smile
        "mouth_z": 1.402,
        "mouth_w": 0.062,
        "z_center": 1.56,
        "eye_z": 1.612,
        "eye_x": 0.186,
        "eye_rx": 0.072,
        "eye_ry": 0.088,
        "mouth_z": 1.375,
        "mouth_w": 0.074,
        "blush_strength": 0.56,
    }
    cell_overrides = {
        (0, 0): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN_SHADOW"], False),
        (7, 2): (PALETTE["SKIN"], PALETTE["SKIN"], PALETTE["SKIN_SHADOW"], False),
        (1, 0): (PALETTE["ORANGE_HAIR"], (230, 126, 76), (156, 66, 36), True),      # Orange-brown double buns
        (0, 1): (PALETTE["SKY"], (156, 214, 244), (92, 162, 206), True),            # Sky-blue dress & hair bands
        (5, 0): (PALETTE["APRICOT"], (252, 214, 108), (206, 152, 44), True),        # Apricot-yellow apron & trim
        (3, 0): (PALETTE["CREAM"], (252, 248, 240), PALETTE["SANDSTONE"], True),    # Cream blouse collar/trim
        (4, 0): (PALETTE["CREAM"], (252, 248, 240), PALETTE["SANDSTONE"], True),    # Cream sleeve cuffs
        (7, 1): (PALETTE["SKY"], (122, 184, 222), (76, 134, 178), True),            # Underskirt sky-blue
        (3, 2): (PALETTE["OAK"], (136, 90, 58), PALETTE["DARK_OAK"], True),         # Bakery boots
        (5, 1): (PALETTE["PINE"], (198, 146, 94), (138, 92, 52), True),            # Woven bread basket
        (3, 1): (PALETTE["GOLD"], (242, 194, 92), (192, 128, 46), True),            # Golden-brown baked baguettes
    }
    img, tex_path = build_and_bind_character_texture("v2_npc_mia", mage_tex, cell_overrides, face_cfg, tex_out_dir)
    mat = create_kaykit_toon_material("mat_v2_npc_mia", img)

    head_obj = bpy.data.objects["Mage_Head"]
    strip_head_and_map_face_uv(
        head_obj,
        remove_hair=True,
        remove_eyes=True,
        remove_brows=True,
        remove_mouth_strip=False,
        soften_nose=True,
        face_uv_cfg=face_cfg,
    )
    body_obj = bpy.data.objects["Mage_Body"]
    build_mia_hair_and_apron(
        rig, body_obj, mat,
        hair_cell=(1, 0), band_cell=(0, 1), apron_cell=(5, 0), trim_cell=(3, 0),
    )

    # Mount official Tiny Treats Baked Goods basket + baguettes in handslot.l if available
    ext_basket = _import_free_pack_prop_if_available(
        project_root,
        ["godot_project/assets/kaykit_library/weapons_tools/held_basket_A.glb"],
        "Mia_BreadBasket_Lib",
    )
    ext_bag1 = _import_free_pack_prop_if_available(
        project_root,
        ["godot_project/assets/kaykit_library/weapons_tools/held_baguette.glb"],
        "Mia_Baguette1_Lib",
    )
    ext_bag2 = _import_free_pack_prop_if_available(
        project_root,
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
        # In handslot.l during Idle, local +X points WORLD UP (+Z), so +90 deg around Y points basket +Z -> +X (cup UP)!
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
    audit["method"] = "scripted_double_bun_hair + scripted_apron + bread_basket + face_repaint + recolor (Sky-blue dress + apricot apron + cheerful open smile)"
    audit["texture_png"] = tex_path.replace("\\", "/")
    return audit
