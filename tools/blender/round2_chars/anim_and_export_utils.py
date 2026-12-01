"""Head-component stripping, face UV projection, NLA action aliasing, and GLB export/audit."""

import json
import os
import struct
import bmesh
import bpy


KAYKIT_ANIM_ALIASES = {
    "idle": "Idle",
    "walk": "Walking_A",
    "run": "Running_A",
    "attack": "1H_Melee_Attack_Chop",
    "cast": "Spellcast_Shoot",
    "hit": "Hit_A",
    "death": "Death_A",
}


def find_connected_components(bm):
    """Return list of face-lists representing 3D connected mesh components."""
    visited = set()
    comps = []
    for f in bm.faces:
        if f.index in visited:
            continue
        stack = [f]
        comp = []
        visited.add(f.index)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.edges:
                for lf in e.link_faces:
                    if lf.index not in visited:
                        visited.add(lf.index)
                        stack.append(lf)
        comps.append(comp)
    return comps


def _dominant_uv_cell(comp, uv_lay):
    counts = {}
    for f in comp:
        u = sum(l[uv_lay].uv.x for l in f.loops) / len(f.loops)
        v = sum(l[uv_lay].uv.y for l in f.loops) / len(f.loops)
        cx = min(7, max(0, int(u * 8)))
        cy = min(3, max(0, int((1.0 - v) * 4)))
        counts[(cx, cy)] = counts.get((cx, cy), 0) + 1
    return max(counts.items(), key=lambda kv: kv[1])[0]


def strip_head_and_map_face_uv(
    head_obj,
    remove_hair=True,
    remove_eyes=True,
    remove_brows=True,
    remove_mouth_strip=True,
    remove_beard=False,
    soften_nose=False,
    face_uv_cfg=None,
):
    """Cleanly remove unwanted KayKit head sub-components and project front face UVs onto Row 3 atlas."""
    me = head_obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv_lay = bm.loops.layers.uv.active
    comps = find_connected_components(bm)

    faces_to_delete = []
    face_project_comps = []

    for comp in comps:
        vs = {v for f in comp for v in f.verts}
        xs = [v.co.x for v in vs]
        ys = [v.co.y for v in vs]
        zs = [v.co.z for v in vs]
        xmin, xmax = min(xs), max(xs)
        ymin, ymax = min(ys), max(ys)
        zmin, zmax = min(zs), max(zs)
        cell = _dominant_uv_cell(comp, uv_lay)

        # 1. Original tiny black eyes (cell (2, 0))
        if cell == (2, 0):
            if remove_eyes:
                faces_to_delete.extend(comp)
            continue

        # 2. Mage back hair band (cell (1, 1))
        if cell == (1, 1):
            if remove_hair:
                faces_to_delete.extend(comp)
            continue

        # 3. Hair / Eyebrows / Beard (cell (1, 0))
        if cell == (1, 0):
            # Eyebrows sit strictly in front (ymax < -0.20) at z in [1.63, 1.84] and x <= 0.38
            is_brow = (ymax < -0.20 and zmin > 1.63 and zmax < 1.85 and xmax - xmin < 0.36)
            # Beard sits lower at zmax < 1.56
            is_beard = (zmax < 1.57 and zmin < 1.48)
            if is_brow:
                if remove_brows:
                    faces_to_delete.extend(comp)
            elif is_beard:
                if remove_beard:
                    faces_to_delete.extend(comp)
            else:
                if remove_hair:
                    faces_to_delete.extend(comp)
            continue

        # 4. Skin / Nose / Ears / Mouth strip (cell (0, 0))
        if cell == (0, 0):
            # Small 6-face mouth panel sitting at y < -0.34, z < 1.45 (do not delete on Mage_Head where it fills mesh!)
            is_mouth_strip = (len(comp) <= 12 and ymax < -0.34 and zmax < 1.45 and zmin > 1.33)
            if is_mouth_strip:
                if remove_mouth_strip:
                    faces_to_delete.extend(comp)
                else:
                    face_project_comps.append(comp)
                continue
            # 3D nose protrudes to ymin < -0.47 while staying narrow |x| < 0.15
            is_nose = (ymin < -0.47 and xmin > -0.16 and xmax < 0.16)
            if is_nose:
                if soften_nose:
                    nose_vs = {v for f in comp for v in f.verts}
                    for nv in nose_vs:
                        # Gently tuck sharp nose tip back & lift underside so it forms a cute petite button nose
                        nv.co.x *= 0.80
                        nv.co.y = -0.42 + (nv.co.y + 0.42) * 0.52
                        nv.co.z = 1.55 + (nv.co.z - 1.55) * 0.65
                continue
            # Base head sphere (faces >= 100) or lower chin/cheek front pad (comp 13)
            is_chin_pad = (len(comp) >= 16 and xmin < -0.20 and xmax > 0.20 and ymax < -0.25 and zmax <= 1.54 and zmin >= 1.25)
            if len(comp) >= 100 or is_chin_pad:
                face_project_comps.append(comp)

    if face_uv_cfg is not None:
        face_w = face_uv_cfg.get("face_w", 0.86)
        face_h = face_uv_cfg.get("face_h", 0.72)
        z_center = face_uv_cfg.get("z_center", 1.56)
        proj_z_min = face_uv_cfg.get("proj_z_min", 1.24)
        proj_z_max = face_uv_cfg.get("proj_z_max", 1.92)

        for comp in face_project_comps:
            for f in comp:
                f.normal_update()
                c = f.calc_center_median()
                if f.normal.y < -0.22 and c.y < -0.14 and proj_z_min <= c.z <= proj_z_max and abs(c.x) < 0.42:
                    for loop in f.loops:
                        co = loop.vert.co
                        u = max(0.015, min(0.485, 0.25 + (co.x / face_w) * 0.44))
                        v = max(0.012, min(0.238, 0.125 + ((co.z - z_center) / face_h) * 0.21))
                        loop[uv_lay].uv = (u, v)

    if faces_to_delete:
        bmesh.ops.delete(bm, geom=list(set(faces_to_delete)), context="FACES")

    # Seal any true topological open loops on nose back (ignoring UV-seam split edges!)
    def _vkey(co):
        return (round(co.x, 4), round(co.y, 4), round(co.z, 4))

    pos_edge_face_counts = {}
    for f in bm.faces:
        for e in f.edges:
            k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
            ek = (k0, k1) if k0 <= k1 else (k1, k0)
            pos_edge_face_counts[ek] = pos_edge_face_counts.get(ek, 0) + 1

    front_small_boundary = []
    for e in bm.edges:
        if not e.is_boundary:
            continue
        k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
        ek = (k0, k1) if k0 <= k1 else (k1, k0)
        if pos_edge_face_counts.get(ek, 0) != 1:
            continue
        mx = 0.5 * (e.verts[0].co.x + e.verts[1].co.x)
        my = 0.5 * (e.verts[0].co.y + e.verts[1].co.y)
        mz = 0.5 * (e.verts[0].co.z + e.verts[1].co.z)
        if abs(mx) < 0.14 and my < -0.22 and 1.42 < mz < 1.75:
            front_small_boundary.append(e)

    if front_small_boundary:
        front_verts = list({v for e in front_small_boundary for v in e.verts})
        bmesh.ops.remove_doubles(bm, verts=front_verts, dist=5e-4)
        bm.edges.ensure_lookup_table()
        # Re-collect welded boundary edges forming the small nose-back loop
        pos_edge_face_counts = {}
        for f in bm.faces:
            for e in f.edges:
                k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
                ek = (k0, k1) if k0 <= k1 else (k1, k0)
                pos_edge_face_counts[ek] = pos_edge_face_counts.get(ek, 0) + 1
        welded_edges = []
        for e in bm.edges:
            if not e.is_boundary:
                continue
            k0, k1 = _vkey(e.verts[0].co), _vkey(e.verts[1].co)
            ek = (k0, k1) if k0 <= k1 else (k1, k0)
            if pos_edge_face_counts.get(ek, 0) != 1:
                continue
            mx = 0.5 * (e.verts[0].co.x + e.verts[1].co.x)
            my = 0.5 * (e.verts[0].co.y + e.verts[1].co.y)
            mz = 0.5 * (e.verts[0].co.z + e.verts[1].co.z)
            if abs(mx) < 0.14 and my < -0.22 and 1.42 < mz < 1.75:
                welded_edges.append(e)
        if welded_edges:
            filled = bmesh.ops.holes_fill(bm, edges=welded_edges, sides=16)
            filled_faces = filled.get("faces", [])
            for f in filled_faces:
                f.normal_update()
                if f.normal.y < 0.0:
                    f.normal_flip()
                for loop in f.loops:
                    loop[uv_lay].uv = (0.06, 0.88)
            if filled_faces:
                tri_res = bmesh.ops.triangulate(bm, faces=filled_faces)
                for f in tri_res.get("faces", []):
                    f.normal_update()
                    if f.normal.y < 0.0:
                        f.normal_flip()
                    for loop in f.loops:
                        loop[uv_lay].uv = (0.06, 0.88)

    bm.to_mesh(me)
    bm.free()
    me.update()


def remap_uv_cells(mesh_obj, cell_mapping):
    """Move UV coordinates from old (cx, cy) cell to new (nx, ny) cell preserving relative offset."""
    me = mesh_obj.data
    if not me.uv_layers:
        return
    uv_lay = me.uv_layers.active
    for poly in me.polygons:
        u_avg = sum(uv_lay.data[li].uv.x for li in poly.loop_indices) / len(poly.loop_indices)
        v_avg = sum(uv_lay.data[li].uv.y for li in poly.loop_indices) / len(poly.loop_indices)
        cx = min(7, max(0, int(u_avg * 8)))
        cy = min(3, max(0, int((1.0 - v_avg) * 4)))
        if (cx, cy) in cell_mapping:
            nx, ny = cell_mapping[(cx, cy)]
            du = (nx - cx) / 8.0
            dv = -(ny - cy) / 4.0
            for li in poly.loop_indices:
                uv_lay.data[li].uv = (uv_lay.data[li].uv.x + du, uv_lay.data[li].uv.y + dv)


def add_lowercase_nla_aliases(rig, alias_map=None):
    """Duplicate named Blender 5.2 actions into lowercase aliases on Rig NLA tracks without removing originals."""
    if alias_map is None:
        alias_map = KAYKIT_ANIM_ALIASES
    if not rig.animation_data:
        rig.animation_data_create()

    added = []
    for alias, src_name in alias_map.items():
        if src_name not in bpy.data.actions:
            continue
        if alias in bpy.data.actions:
            bpy.data.actions.remove(bpy.data.actions[alias])
        src_act = bpy.data.actions[src_name]
        new_act = src_act.copy()
        new_act.name = alias

        track = rig.animation_data.nla_tracks.new()
        track.name = alias
        fr = new_act.frame_range
        strip = track.strips.new(alias, int(round(fr[0])), new_act)
        strip.name = alias
        strip.action_frame_start = fr[0]
        strip.action_frame_end = fr[1]
        if hasattr(strip, "action_slot") and hasattr(new_act, "slots") and len(new_act.slots) > 0:
            strip.action_slot = new_act.slots[0]
        added.append(alias)

    # Set active action to 'idle' (or 'Idle') so frame 0 preview looks clean
    if "idle" in bpy.data.actions:
        rig.animation_data.action = bpy.data.actions["idle"]
        if hasattr(rig.animation_data, "action_slot") and len(bpy.data.actions["idle"].slots) > 0:
            rig.animation_data.action_slot = bpy.data.actions["idle"].slots[0]
    return added


def ensure_consistent_normals_and_ground(rig, extra_mesh_objs=()):
    """Keep KayKit author-verified face normals intact (open shells must not be auto-flipped)."""
    # Note: Newly built closed procedural meshes already run recalc_face_normals in hair_and_props_geo.py.
    for obj in list(bpy.data.objects):
        if obj.type == "MESH":
            obj.data.update()


def export_clean_glb(out_glb_path):
    """Select active scene objects and export self-contained binary GLB with NLA animations."""
    os.makedirs(os.path.dirname(out_glb_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_glb_path,
        export_format="GLB",
        export_animations=True,
        export_nla_strips=True,
        export_image_format="AUTO",
        export_yup=True,
        export_apply=False,
    )


def audit_glb(glb_path, required_anims=None, expected_forward_godot="+Z"):
    """Parse GLB JSON chunk & inspect size, tris, nodes/bones, images, external URIs, bounds, and anims."""
    size_bytes = os.path.getsize(glb_path)
    with open(glb_path, "rb") as f:
        data = f.read()
    magic, _ver, _tot = struct.unpack("<3I", data[:12])
    assert magic == 0x46546C67, f"Invalid GLB header in {glb_path}"
    chunk_len, _chunk_type = struct.unpack("<2I", data[12:20])
    gltf = json.loads(data[20:20 + chunk_len].decode("utf-8"))

    accessors = gltf.get("accessors", [])
    nodes = gltf.get("nodes", [])
    meshes = gltf.get("meshes", [])
    images = gltf.get("images", [])
    anims = [a.get("name", "") for a in gltf.get("animations", [])]

    total_tris = 0
    min_xyz = [1e9, 1e9, 1e9]
    max_xyz = [-1e9, -1e9, -1e9]

    # Check if there is a root scale or skeleton scale
    root_scale = [1.0, 1.0, 1.0]
    for n in nodes:
        if n.get("name") in ("Rig", "Armature", "BatArmature") and "scale" in n:
            root_scale = n["scale"]

    for mesh in meshes:
        for prim in mesh.get("primitives", []):
            attrs = prim.get("attributes", {})
            if "indices" in prim:
                total_tris += accessors[prim["indices"]]["count"] // 3
            elif "POSITION" in attrs:
                total_tris += accessors[attrs["POSITION"]]["count"] // 3
            if "POSITION" in attrs:
                acc = accessors[attrs["POSITION"]]
                pmin = acc.get("min", [0, 0, 0])
                pmax = acc.get("max", [0, 0, 0])
                for i in range(3):
                    min_xyz[i] = min(min_xyz[i], pmin[i] * root_scale[i])
                    max_xyz[i] = max(max_xyz[i], pmax[i] * root_scale[i])

    external_uris = [img.get("uri") for img in images if "uri" in img and not img["uri"].startswith("data:")]
    skins = gltf.get("skins", [])
    bone_count = len(skins[0].get("joints", [])) if skins else 0
    missing_anims = [a for a in (required_anims or []) if a not in anims]

    return {
        "file": glb_path.replace("\\", "/"),
        "size_bytes": size_bytes,
        "tris": total_tris,
        "bones": bone_count,
        "animation_count": len(anims),
        "missing_required_anims": missing_anims,
        "sample_anims": anims[:12],
        "embedded_images": len(images),
        "external_uris": external_uris,
        "bbox_xyz_godot": [round(max_xyz[i] - min_xyz[i], 4) for i in range(3)],
        "min_y_godot": round(min_xyz[1], 4),
        "max_y_godot": round(max_xyz[1], 4),
        "forward_godot": expected_forward_godot,
        "passed": len(missing_anims) == 0 and len(external_uris) == 0 and total_tris > 0,
    }
