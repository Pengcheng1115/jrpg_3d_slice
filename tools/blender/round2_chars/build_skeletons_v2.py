"""Build Round 2 KayKit Skeleton monsters (v2_skeleton_warrior.glb, v2_skeleton_mage.glb).

Attaches official KayKit Skeleton weapons to handslot.r/l, removes Icosphere,
keeps all 95 native animations AND adds the 7 lowercase aliases:
  idle <- Idle, walk <- Walking_A, run <- Running_A,
  attack <- 1H_Melee_Attack_Chop, cast <- Spellcast_Shoot, hit <- Hit_A, death <- Death_A
"""

import os
import time
import bpy

from anim_and_export_utils import (
    add_lowercase_nla_aliases,
    audit_glb,
    ensure_consistent_normals_and_ground,
    export_clean_glb,
)


SKELETONS_CHAR_DIR = os.path.join(
    "third_party_packs", "kaykit", "extracted",
    "KayKit-Character-Pack-Skeletons-1.0", "KayKit-Character-Pack-Skeletons-1.0-main",
    "addons", "kaykit_character_pack_skeletons", "Characters", "gltf"
)
SKELETONS_ASSET_DIR = os.path.join(
    "third_party_packs", "kaykit", "extracted",
    "KayKit-Character-Pack-Skeletons-1.0", "KayKit-Character-Pack-Skeletons-1.0-main",
    "addons", "kaykit_character_pack_skeletons", "Assets", "gltf"
)


def _attach_skeleton_weapon(rig, gltf_path, bone_name, loc_offset):
    before = set(bpy.data.objects.keys())
    bpy.ops.import_scene.gltf(filepath=gltf_path)
    added = [bpy.data.objects[k] for k in bpy.data.objects.keys() if k not in before]
    for obj in added:
        if obj.type == "MESH":
            obj.parent = rig
            obj.parent_type = "BONE"
            obj.parent_bone = bone_name
            obj.location = loc_offset
            obj.rotation_euler = (0.0, 0.0, 0.0)
            # Reuse existing skeleton material from main character if same texture name
            if "skeleton" in bpy.data.materials:
                obj.data.materials.clear()
                obj.data.materials.append(bpy.data.materials["skeleton"])
        else:
            bpy.data.objects.remove(obj, do_unlink=True)


def _ensure_packed_textures():
    for img in bpy.data.images:
        if img.source == "FILE" and not img.packed_file:
            img.pack()


def build_v2_skeleton_warrior(project_root, out_glb_path):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    skel_glb = os.path.join(project_root, SKELETONS_CHAR_DIR, "Skeleton_Warrior.glb")
    bpy.ops.import_scene.gltf(filepath=skel_glb)

    if "Icosphere" in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects["Icosphere"], do_unlink=True)

    rig = bpy.data.objects["Rig"]
    _attach_skeleton_weapon(
        rig,
        os.path.join(project_root, SKELETONS_ASSET_DIR, "Skeleton_Blade.gltf"),
        "handslot.r",
        (0.0, -0.079, 0.0),
    )
    _attach_skeleton_weapon(
        rig,
        os.path.join(project_root, SKELETONS_ASSET_DIR, "Skeleton_Shield_Large_A.gltf"),
        "handslot.l",
        (0.0, -0.095, 0.156),
    )

    _ensure_packed_textures()
    ensure_consistent_normals_and_ground(rig)
    add_lowercase_nla_aliases(rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["method"] = "KayKit Skeleton_Warrior + Skeleton_Blade (R) + Skeleton_Shield_Large_A (L) + 95 native + 7 lowercase aliases"
    return audit


def build_v2_skeleton_mage(project_root, out_glb_path):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    skel_glb = os.path.join(project_root, SKELETONS_CHAR_DIR, "Skeleton_Mage.glb")
    bpy.ops.import_scene.gltf(filepath=skel_glb)

    if "Icosphere" in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects["Icosphere"], do_unlink=True)

    rig = bpy.data.objects["Rig"]
    _attach_skeleton_weapon(
        rig,
        os.path.join(project_root, SKELETONS_ASSET_DIR, "Skeleton_Staff.gltf"),
        "handslot.r",
        (0.0, -0.112, 0.0),
    )

    _ensure_packed_textures()
    ensure_consistent_normals_and_ground(rig)
    add_lowercase_nla_aliases(rig)
    export_clean_glb(out_glb_path)

    audit = audit_glb(out_glb_path, required_anims=["idle", "walk", "run", "attack", "cast", "hit", "death"])
    audit["build_sec"] = round(time.time() - t0, 2)
    audit["method"] = "KayKit Skeleton_Mage + Skeleton_Staff (R) + 95 native + 7 lowercase aliases"
    return audit
