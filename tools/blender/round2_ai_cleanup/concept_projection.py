"""Auto-project 2D white-background concept art onto untextured AI 3D meshes before palette baking."""

from __future__ import annotations

import math
import os
from typing import Dict, Tuple

import bpy
import numpy as np
from mathutils import Vector

from palette_delight import dilate_gutter_numpy

CONCEPT_IMAGE_MAP: Dict[str, str] = {
    "building": "01_concept_building.png",
    "tree": "02_concept_tree.png",
    "slime": "03_concept_slime.png",
    "humanoid": "04_concept_humanoid.png",
}


def mesh_has_albedo_source(obj: bpy.types.Object) -> bool:
    """Return True if mesh already has an image texture or non-empty vertex color attribute."""
    if len(obj.data.color_attributes) > 0:
        return True
    for mat in obj.data.materials:
        if mat and mat.node_tree:
            bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf:
                bc = bsdf.inputs.get("Base Color")
                if bc and bc.is_linked:
                    return True
            for n in mat.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image is not None:
                    return True
    return False


def _erode_mask(mask: np.ndarray, iters: int = 2) -> np.ndarray:
    """Erode foreground mask inward to discard anti-aliased white halo pixels."""
    out = mask.copy()
    h, w = out.shape
    for _ in range(iters):
        er = out.copy()
        er[1:, :] &= out[:-1, :]
        er[:-1, :] &= out[1:, :]
        er[:, 1:] &= out[:, :-1]
        er[:, :-1] &= out[:, 1:]
        er[0, :] = False
        er[-1, :] = False
        er[:, 0] = False
        er[:, -1] = False
        out = er
    return out


def _load_concept_rgba_and_mask(png_path: str) -> Tuple[np.ndarray, np.ndarray]:
    """Load PNG via Blender Image into (H, W, 4) sRGB [0..1] + eroded tight foreground mask."""
    img = bpy.data.images.load(png_path, check_existing=True)
    img.colorspace_settings.name = "sRGB"
    w, h = img.size[0], img.size[1]
    arr = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)

    rgb = arr[..., :3]
    min_c = rgb.min(axis=-1)
    max_c = rgb.max(axis=-1)
    # Remove both exterior white background AND interior neutral white sky holes (e.g. between tree branches)
    is_neutral_white = (min_c >= 0.87) & ((max_c - min_c) <= 0.065)

    is_border_white = (rgb[..., 0] >= 0.92) & (rgb[..., 1] >= 0.92) & (rgb[..., 2] >= 0.92)
    visited = np.zeros((h, w), dtype=bool)
    stack = []
    for x in range(w):
        if is_border_white[0, x]:
            stack.append((0, x))
        if is_border_white[h - 1, x]:
            stack.append((h - 1, x))
    for y in range(h):
        if is_border_white[y, 0]:
            stack.append((y, 0))
        if is_border_white[y, w - 1]:
            stack.append((y, w - 1))
    while stack:
        cy, cx = stack.pop()
        if visited[cy, cx]:
            continue
        visited[cy, cx] = True
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_border_white[ny, nx]:
                stack.append((ny, nx))

    fg_mask = (~visited) & (~is_neutral_white)
    ys, xs = np.where(fg_mask)
    if len(ys) == 0:
        return arr, np.ones((h, w), dtype=bool)

    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    crop_rgba = arr[y0:y1, x0:x1].copy()
    crop_fg = _erode_mask(fg_mask[y0:y1, x0:x1].copy(), iters=2)
    return crop_rgba, crop_fg


def _resize_bilinear(arr: np.ndarray, out_h: int, out_w: int) -> np.ndarray:
    in_h, in_w = arr.shape[:2]
    ys = np.linspace(0, in_h - 1, out_h)
    xs = np.linspace(0, in_w - 1, out_w)
    y0 = np.floor(ys).astype(np.int32)
    x0 = np.floor(xs).astype(np.int32)
    y1 = np.minimum(in_h - 1, y0 + 1)
    x1 = np.minimum(in_w - 1, x0 + 1)
    wy = (ys - y0)[:, None, None]
    wx = (xs - x0)[None, :, None]
    c00 = arr[y0[:, None], x0[None, :]]
    c01 = arr[y0[:, None], x1[None, :]]
    c10 = arr[y1[:, None], x0[None, :]]
    c11 = arr[y1[:, None], x1[None, :]]
    return (c00 * (1 - wy) * (1 - wx) + c01 * (1 - wy) * wx + c10 * wy * (1 - wx) + c11 * wy * wx).astype(np.float32)


def _resize_mask(mask: np.ndarray, out_h: int, out_w: int) -> np.ndarray:
    in_h, in_w = mask.shape
    ys = np.round(np.linspace(0, in_h - 1, out_h)).astype(np.int32)
    xs = np.round(np.linspace(0, in_w - 1, out_w)).astype(np.int32)
    return mask[ys[:, None], xs[None, :]]


def _find_best_cam_yaw_pitch(
    verts_np: np.ndarray,
    fg_mask_512: np.ndarray,
    yaw_candidates_deg: Tuple[float, ...],
    pitch_candidates_deg: Tuple[float, ...],
) -> Tuple[float, float]:
    step = max(1, len(verts_np) // 3500)
    pts = verts_np[::step]
    best_iou = -1.0
    best_angles = (yaw_candidates_deg[0], pitch_candidates_deg[0])

    gh, gw = 96, 96
    target_coarse = _resize_mask(fg_mask_512, gh, gw)

    for yaw in yaw_candidates_deg:
        cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        rx = pts[:, 0] * cy - pts[:, 1] * sy
        ry = pts[:, 0] * sy + pts[:, 1] * cy
        rz = pts[:, 2]
        for pitch in pitch_candidates_deg:
            cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
            px = rx
            pz = rz * cp + ry * sp
            x0, x1 = px.min(), px.max()
            z0, z1 = pz.min(), pz.max()
            u = np.clip(((px - x0) / max(1e-5, x1 - x0) * (gw - 1)).astype(np.int32), 0, gw - 1)
            v = np.clip(((pz - z0) / max(1e-5, z1 - z0) * (gh - 1)).astype(np.int32), 0, gh - 1)
            occ = np.zeros((gh, gw), dtype=bool)
            occ[v, u] = True
            occ_d = occ.copy()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dy == 0 and dx == 0:
                        continue
                    occ_d[max(0, dy):gh + min(0, dy), max(0, dx):gw + min(0, dx)] |= occ[
                        max(0, -dy):gh + min(0, -dy), max(0, -dx):gw + min(0, -dx)
                    ]
            inter = np.sum(occ_d & target_coarse)
            union = np.sum(occ_d | target_coarse)
            iou = float(inter) / max(1.0, float(union))
            if iou > best_iou:
                best_iou = iou
                best_angles = (yaw, pitch)
    return best_angles


def _build_slime_back_tile(front_tile: np.ndarray, fg_mask: np.ndarray) -> np.ndarray:
    h, w, _ = front_tile.shape
    back = front_tile.copy()
    y_lo, y_hi = int(0.56 * h), int(0.68 * h)
    sample_band = front_tile[y_lo:y_hi, int(0.25 * w):int(0.75 * w), :3]
    mask_band = fg_mask[y_lo:y_hi, int(0.25 * w):int(0.75 * w)]
    green_med = np.median(sample_band[mask_band], axis=0) if np.any(mask_band) else np.array([0.37, 0.82, 0.55], dtype=np.float32)

    crown_cut = int(0.72 * h)
    for row in range(crown_cut):
        t = row / max(1.0, float(crown_cut))
        back[row, :, :3] = np.clip(green_med * (0.92 + 0.12 * t), 0.0, 1.0)
    back[..., 3] = 1.0
    return back


def _build_humanoid_back_tile(front_tile: np.ndarray, fg_mask: np.ndarray) -> np.ndarray:
    h, w, _ = front_tile.shape
    back = front_tile[:, ::-1, :].copy()

    def _med_color(v0: float, v1: float, u0: float, u1: float, fallback: Tuple[float, float, float]) -> np.ndarray:
        sub = front_tile[int(v0 * h):int(v1 * h), int(u0 * w):int(u1 * w), :3]
        msub = fg_mask[int(v0 * h):int(v1 * h), int(u0 * w):int(u1 * w)]
        return np.median(sub[msub], axis=0) if np.any(msub) else np.array(fallback, dtype=np.float32)

    hair_col = _med_color(0.84, 0.96, 0.32, 0.65, (0.42, 0.27, 0.18))
    band_col = _med_color(0.75, 0.82, 0.35, 0.65, (0.74, 0.34, 0.22))
    tunic_col = _med_color(0.38, 0.50, 0.38, 0.62, (0.16, 0.45, 0.78))
    belt_col = _med_color(0.28, 0.34, 0.36, 0.43, (0.55, 0.34, 0.20))
    pack_col = _med_color(0.42, 0.54, 0.61, 0.67, (0.66, 0.44, 0.30))
    boot_col = _med_color(0.04, 0.15, 0.36, 0.48, (0.52, 0.31, 0.22))
    pants_col = _med_color(0.16, 0.22, 0.36, 0.46, (0.24, 0.28, 0.40))

    r_neck = int(0.56 * h)
    r_band_lo = int(0.74 * h)
    r_band_hi = int(0.82 * h)
    back[r_neck:r_band_lo, int(0.24 * w):int(0.76 * w), :3] = hair_col
    back[r_band_lo:r_band_hi, int(0.22 * w):int(0.78 * w), :3] = band_col
    back[r_band_hi:int(0.99 * h), int(0.24 * w):int(0.76 * w), :3] = hair_col

    r_hip = int(0.22 * h)
    back[r_hip:r_neck, int(0.32 * w):int(0.68 * w), :3] = tunic_col
    back[int(0.28 * h):int(0.34 * h), int(0.32 * w):int(0.68 * w), :3] = belt_col
    back[int(0.29 * h):int(0.54 * h), int(0.35 * w):int(0.65 * w), :3] = pack_col
    back[int(0.48 * h):int(0.54 * h), int(0.34 * w):int(0.66 * w), :3] = np.clip(pack_col * 1.12, 0.0, 1.0)
    back[int(0.15 * h):r_hip, int(0.32 * w):int(0.68 * w), :3] = pants_col
    back[0:int(0.16 * h), int(0.30 * w):int(0.70 * w), :3] = boot_col
    back[..., 3] = 1.0
    return back


def _build_building_back_tile(front_tile: np.ndarray, fg_mask: np.ndarray) -> np.ndarray:
    """Clean 6-band architectural swatch tile extracted from 01_concept_building.png (stone/plaster/oak/roof/chimney/dark)."""
    h, w, _ = front_tile.shape
    back = np.zeros_like(front_tile)

    rgb = front_tile[..., :3][fg_mask] if np.any(fg_mask) else front_tile[..., :3].reshape(-1, 3)

    def _pick(mask: np.ndarray, fallback: Tuple[float, float, float]) -> np.ndarray:
        return np.median(rgb[mask], axis=0) if np.any(mask) else np.array(fallback, dtype=np.float32)

    stone_col = _pick((rgb.max(axis=1) - rgb.min(axis=1) < 0.10) & (rgb[:, 0] > 0.38) & (rgb[:, 0] < 0.70), (0.52, 0.55, 0.56))
    plaster_col = _pick((rgb[:, 0] > 0.74) & (rgb[:, 1] > 0.68) & (rgb[:, 2] > 0.54) & ((rgb[:, 0] - rgb[:, 2]) < 0.28), (0.88, 0.84, 0.78))
    oak_col = _pick((rgb[:, 0] > rgb[:, 1]) & (rgb[:, 1] > rgb[:, 2]) & (rgb[:, 0] > 0.36) & (rgb[:, 0] < 0.72) & ((rgb[:, 0] - rgb[:, 2]) > 0.14), (0.56, 0.38, 0.27))
    roof_col = _pick((rgb[:, 2] > rgb[:, 0] + 0.12) & (rgb[:, 2] > 0.45), (0.28, 0.50, 0.75))
    chimney_col = np.clip(oak_col * np.array([1.15, 0.96, 0.92], dtype=np.float32), 0.0, 1.0)
    dark_oak_col = np.clip(oak_col * 0.72, 0.0, 1.0)

    # Clean horizontal swatch bands across back_tile (no perspective bleed)
    bands = [
        (0.00, 0.18, stone_col),
        (0.18, 0.38, plaster_col),
        (0.38, 0.56, oak_col),
        (0.56, 0.76, roof_col),
        (0.76, 0.90, chimney_col),
        (0.90, 1.00, dark_oak_col),
    ]
    for v0, v1, col in bands:
        r0, r1 = int(v0 * h), int(v1 * h)
        back[r0:r1, :, :3] = col
    back[..., 3] = 1.0
    return back


def project_concept_onto_untextured_mesh(
    obj: bpy.types.Object,
    category: str,
    project_root: str,
) -> bool:
    """If mesh lacks texture/vertex colors, project 2D concept art onto temporary OrigUV & Principled BSDF."""
    if mesh_has_albedo_source(obj):
        return False

    cname = CONCEPT_IMAGE_MAP.get(category)
    if not cname:
        return False
    concept_path = os.path.join(project_root, "assets", "concept_art", "round2_ai", cname)
    if not os.path.exists(concept_path):
        print(f"[AI_PROJ] Concept art not found: {concept_path}")
        return False

    crop_rgba, crop_fg = _load_concept_rgba_and_mask(concept_path)
    tile_sz = 512
    resized_rgba = _resize_bilinear(crop_rgba, tile_sz, tile_sz)
    resized_fg = _resize_mask(crop_fg, tile_sz, tile_sz)
    front_tile = dilate_gutter_numpy(resized_rgba, resized_fg, passes=42)

    if category == "slime":
        back_tile = _build_slime_back_tile(front_tile, resized_fg)
    elif category == "humanoid":
        back_tile = _build_humanoid_back_tile(front_tile, resized_fg)
    elif category == "building":
        back_tile = _build_building_back_tile(front_tile, resized_fg)
    else:
        back_tile = front_tile[:, ::-1, :].copy()

    atlas = np.concatenate([front_tile, back_tile], axis=1)
    atlas_img = bpy.data.images.new(f"{obj.name}_ConceptProj", width=tile_sz * 2, height=tile_sz, alpha=False)
    atlas_img.colorspace_settings.name = "sRGB"
    atlas_img.pixels.foreach_set(atlas.ravel())

    mesh = obj.data
    verts_np = np.array([[v.co.x, v.co.y, v.co.z] for v in mesh.vertices], dtype=np.float32)

    if category == "building":
        yaw_deg, pitch_deg = _find_best_cam_yaw_pitch(
            verts_np,
            resized_fg,
            yaw_candidates_deg=tuple(range(30, 48, 3)),
            pitch_candidates_deg=tuple(range(10, 22, 2)),
        )
    elif category == "tree":
        yaw_deg, pitch_deg = _find_best_cam_yaw_pitch(
            verts_np,
            resized_fg,
            yaw_candidates_deg=tuple(range(-12, 13, 3)),
            pitch_candidates_deg=tuple(range(0, 15, 3)),
        )
    elif category == "slime":
        # Keep slime centered on front eye spheres (yaw 0, slight pitch 4 deg)
        yaw_deg, pitch_deg = 0.0, 4.0
    else:
        yaw_deg, pitch_deg = 0.0, 0.0

    print(f"[AI_PROJ] {category}: matched projection yaw={yaw_deg} deg, pitch={pitch_deg} deg from {cname}")

    cy, sy = math.cos(math.radians(yaw_deg)), math.sin(math.radians(yaw_deg))
    cp, sp = math.cos(math.radians(pitch_deg)), math.sin(math.radians(pitch_deg))

    rx = verts_np[:, 0] * cy - verts_np[:, 1] * sy
    ry = verts_np[:, 0] * sy + verts_np[:, 1] * cy
    rz = verts_np[:, 2]
    px = rx
    pz = rz * cp + ry * sp

    cam_dir_rot = Vector((0.0, -cp, sp))
    cam_dir = Vector((
        cam_dir_rot.x * cy + cam_dir_rot.y * sy,
        -cam_dir_rot.x * sy + cam_dir_rot.y * cy,
        cam_dir_rot.z,
    )).normalized()

    x0, x1 = float(px.min()), float(px.max())
    z0, z1 = float(pz.min()), float(pz.max())
    span_x = max(1e-5, x1 - x0)
    span_z = max(1e-5, z1 - z0)

    bx0, bx1 = float(verts_np[:, 0].min()), float(verts_np[:, 0].max())
    bz0, bz1 = float(verts_np[:, 2].min()), float(verts_np[:, 2].max())
    by0, by1 = float(verts_np[:, 1].min()), float(verts_np[:, 1].max())
    bspan_x = max(1e-5, bx1 - bx0)
    bspan_z = max(1e-5, bz1 - bz0)
    max_abs_y = max(abs(by0), abs(by1), 1e-4)

    if not mesh.uv_layers:
        mesh.uv_layers.new(name="OrigProjUV")
    uv_layer = mesh.uv_layers[0]
    mesh.uv_layers.active = uv_layer

    for poly in mesh.polygons:
        n = poly.normal
        c = poly.center
        if category == "building":
            # Clean 3D architectural region mapping onto extracted KayKit-style swatches (eliminates perspective roof bleed)
            zn = (c.z - bz0) / bspan_z
            yn = (c.y - by0) / max(1e-5, by1 - by0)
            in_door_arch = (
                (yn < 0.28)
                and (0.19 < zn < 0.43)
                and (((c.x / (0.125 * bspan_x)) ** 2 + (max(0.0, zn - 0.28) / 0.15) ** 2) < 1.0)
            )
            if in_door_arch:
                v_band = 0.95 if yn > 0.20 else 0.47  # recessed arched front oak door
            elif zn < 0.23:
                v_band = 0.09  # stone foundation & front steps
            elif c.x > bx0 + 0.87 * bspan_x and 0.28 < zn < 0.68:
                v_band = 0.47  # hanging potion sign & bracket (oak)
            elif zn > 0.84 and c.x > 0.15 and c.y > -0.35:
                v_band = 0.83  # brick chimney stack
            elif zn > 0.49 and n.z > 0.30 and (yn > 0.16 or abs(c.x) > 0.15 * bspan_x):
                v_band = 0.66  # blue roof shingles & dormer roof
            elif zn > 0.48 and (n.z < -0.15 or (abs(c.y) > max_abs_y * 0.68 and abs(n.x) > 0.35)):
                v_band = 0.47  # oak roof bargeboards / eaves trim
            elif 0.30 < zn < 0.52 and c.x > bx0 + 0.72 * bspan_x and abs(n.x) > 0.45:
                v_band = 0.47  # right wall shuttered window / shelf trim
            else:
                v_band = 0.28  # clean cream plaster walls & front gable
            for li in poly.loop_indices:
                uv_layer.data[li].uv = (0.75, v_band)
            continue
        elif category == "humanoid":
            # Split head strictly at ear midline Y so curved cheeks/temples never sample back hair_col
            zn = (c.z - bz0) / bspan_z
            if zn > 0.56:
                facing_cam = (c.y < 0.04 * max_abs_y)
            else:
                facing_cam = (c.y < 0.08 * max_abs_y) and (n.y < 0.55)
        elif category == "slime":
            facing_cam = (c.y < 0.04 * max_abs_y) and (n.y < 0.15)
        else:
            facing_cam = (n.dot(cam_dir) >= -0.05)

        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            if facing_cam:
                u_loc = max(0.01, min(0.99, (px[vi] - x0) / span_x))
                v_loc = max(0.01, min(0.99, (pz[vi] - z0) / span_z))
                uv_layer.data[li].uv = (0.5 * u_loc, v_loc)
            else:
                u_loc = max(0.01, min(0.99, (verts_np[vi, 0] - bx0) / bspan_x))
                v_loc = max(0.01, min(0.99, (verts_np[vi, 2] - bz0) / bspan_z))
                uv_layer.data[li].uv = (0.5 + 0.5 * u_loc, v_loc)

    mesh.materials.clear()
    mat = bpy.data.materials.new(f"{obj.name}_ProjMat")
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = atlas_img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mesh.materials.append(mat)
    for poly in mesh.polygons:
        poly.material_index = 0
    return True
