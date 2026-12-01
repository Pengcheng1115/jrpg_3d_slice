"""Post-process high-poly AI-generated meshes (Hunyuan3D-2 / TRELLIS from Colab) into Windbell Hamlet style.

Usage:
  blender.exe --background --python tools/blender/postprocess_colab_glb.py -- \
      --input path/to/raw.glb --output godot_project/assets/models/env/prop_custom.glb \
      [--target-tris 4200] [--tex-size 1024] [--target-height 0.0] [--palette-blend 0.78]
"""

from __future__ import annotations

import argparse
import math
import os
import sys
import time
from typing import Optional

import bmesh
import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from env.mesh_utils import bake_smooth_outline_normals, reset_scene
from env.palette_and_tex import make_final_stylized_material, quantize_pixels_to_palette


def _import_any_mesh(filepath: str) -> None:
    ext = os.path.splitext(filepath)[1].lower()
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=filepath)
    elif ext == ".obj":
        bpy.ops.wm.obj_import(filepath=filepath)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=filepath)
    else:
        raise ValueError(f"Unsupported input format: {ext}")


def _prepare_bake_emit_materials(obj: bpy.types.Object, target_img: bpy.types.Image, orig_uv_name: Optional[str]) -> None:
    """Convert imported PBR/vertex-color materials into Emission+AO shaders targeting `target_img`."""
    if not obj.data.materials:
        m = bpy.data.materials.new("ColabFallbackMat")
        obj.data.materials.append(m)

    for mat in obj.data.materials:
        if mat is None:
            continue
        nt = mat.node_tree
        nodes = nt.nodes
        links = nt.links

        # Find existing base color source (image texture, vertex color, or Principled default)
        bsdf = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)
        out = next((n for n in nodes if n.type == "OUTPUT_MATERIAL"), None)
        if out is None:
            out = nodes.new("ShaderNodeOutputMaterial")

        base_socket = None
        fallback_rgba = (0.85, 0.76, 0.62, 1.0)
        if bsdf is not None:
            bc = bsdf.inputs.get("Base Color")
            if bc is not None:
                if bc.is_linked:
                    base_socket = bc.links[0].from_socket
                else:
                    fallback_rgba = tuple(bc.default_value)

        # Ensure any existing texture node reads from original UV layer before UV swap
        if orig_uv_name:
            uv_node = nodes.new("ShaderNodeUVMap")
            uv_node.uv_map = orig_uv_name
            for n in nodes:
                if n.type == "TEX_IMAGE" and n.image != target_img:
                    if not n.inputs["Vector"].is_linked:
                        links.new(uv_node.outputs["UV"], n.inputs["Vector"])

        # Build AO + Emission chain
        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 16
        ao.inputs["Distance"].default_value = 0.75

        inv_ao = nodes.new("ShaderNodeMath")
        inv_ao.operation = "SUBTRACT"
        inv_ao.inputs[0].default_value = 1.0
        links.new(ao.outputs[1], inv_ao.inputs[1])

        mul_ao = nodes.new("ShaderNodeMath")
        mul_ao.operation = "MULTIPLY"
        mul_ao.inputs[1].default_value = 0.25
        links.new(inv_ao.outputs["Value"], mul_ao.inputs[0])

        mix_ao = nodes.new("ShaderNodeMix")
        mix_ao.data_type = "RGBA"
        mix_ao.blend_type = "MIX"
        links.new(mul_ao.outputs["Value"], mix_ao.inputs[0])
        if base_socket is not None:
            links.new(base_socket, mix_ao.inputs[6])
        else:
            mix_ao.inputs[6].default_value = fallback_rgba
        # Warm umber shadow tint (#3A2923 in linear)
        mix_ao.inputs[7].default_value = (0.042, 0.022, 0.017, 1.0)

        em = nodes.new("ShaderNodeEmission")
        links.new(mix_ao.outputs[2], em.inputs["Color"])
        links.new(em.outputs["Emission"], out.inputs["Surface"])

        # Target node (selected & active) using CleanUV
        bake_tex = nodes.new("ShaderNodeTexImage")
        bake_tex.image = target_img
        for n in nodes:
            n.select = False
        bake_tex.select = True
        nodes.active = bake_tex


def postprocess_colab_asset(
    input_path: str,
    output_glb: str,
    out_tex_path: Optional[str] = None,
    target_tris: int = 4200,
    tex_size: int = 1024,
    target_height: float = 0.0,
    palette_blend: float = 0.78,
) -> dict:
    """Decimate, align, fix normals, re-UV, quantize texture to 24-color palette, and export .glb."""
    t0 = time.time()
    target_tris = min(4500, max(100, int(target_tris)))

    reset_scene()
    _import_any_mesh(input_path)

    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not mesh_objs:
        raise RuntimeError(f"No mesh objects found in {input_path}")

    # Apply transforms and join all mesh parts into one clean mesh
    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(mesh_objs) > 1:
        bpy.ops.object.join()

    obj = bpy.context.view_layer.objects.active
    obj.name = os.path.splitext(os.path.basename(output_glb))[0]

    # Clean doubles and triangulate
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    raw_tris = len(bm.faces)
    bm.free()
    obj.data.update()

    # Decimate down to <= target_tris (strictly <= 4,500 tris)
    if raw_tris > target_tris:
        mod = obj.modifiers.new(name="DecimateColab", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max(0.01, min(1.0, (target_tris * 0.96) / float(raw_tris)))
        mod.use_collapse_triangulate = True
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)

    # Enforce normals outward + align origin to bottom-center Y=0 (Blender Z=0)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    coords = [v.co for v in bm.verts]
    min_x = min(c.x for c in coords)
    max_x = max(c.x for c in coords)
    min_y = min(c.y for c in coords)
    max_y = max(c.y for c in coords)
    min_z = min(c.z for c in coords)
    max_z = max(c.z for c in coords)
    cur_h = max(1e-5, max_z - min_z)
    scale_factor = (target_height / cur_h) if target_height > 0.0 else 1.0
    center_xy = Vector((0.5 * (min_x + max_x), 0.5 * (min_y + max_y), min_z))
    for v in bm.verts:
        v.co = (v.co - center_xy) * scale_factor

    bm.normal_update()
    bm.to_mesh(obj.data)
    final_tris = len(bm.faces)
    bm.free()
    obj.data.update()

    # Preserve original UV (if present) while generating non-overlapping CleanUV
    orig_uv_name = obj.data.uv_layers[0].name if len(obj.data.uv_layers) > 0 else None
    clean_uv = obj.data.uv_layers.new(name="CleanUV")
    obj.data.uv_layers.active = clean_uv

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(
        angle_limit=math.radians(66.0),
        margin_method="SCALED",
        island_margin=0.025,
        correct_aspect=True,
        scale_to_bounds=False,
    )
    bpy.ops.object.mode_set(mode="OBJECT")

    # Bake original colors + soft AO onto CleanUV
    img_name = f"{obj.name}_palette"
    bake_img = bpy.data.images.new(img_name, width=tex_size, height=tex_size, alpha=False)
    bake_img.colorspace_settings.name = "sRGB"

    _prepare_bake_emit_materials(obj, bake_img, orig_uv_name)

    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = False
    bpy.ops.object.bake(type="EMIT", margin=6, use_clear=True)

    # Quantize baked texture pixels toward the 24 locked palette colors
    px = np.array(bake_img.pixels[:], dtype=np.float32).reshape(tex_size, tex_size, 4)
    blank = (px[..., 0] < 0.004) & (px[..., 1] < 0.004) & (px[..., 2] < 0.004)
    quant = quantize_pixels_to_palette(px, palette_blend=palette_blend)
    if np.any(blank):
        quant[blank, 0] = 0.56
        quant[blank, 1] = 0.50
        quant[blank, 2] = 0.43
        quant[blank, 3] = 1.0
    bake_img.pixels.foreach_set(quant.ravel())

    os.makedirs(os.path.dirname(os.path.abspath(output_glb)), exist_ok=True)
    if out_tex_path:
        os.makedirs(os.path.dirname(os.path.abspath(out_tex_path)), exist_ok=True)
        bake_img.filepath_raw = out_tex_path
        bake_img.file_format = "PNG"
        bake_img.save()
    bake_img.pack()

    # Drop old UV layer so only CleanUV remains
    if orig_uv_name and orig_uv_name in obj.data.uv_layers:
        obj.data.uv_layers.remove(obj.data.uv_layers[orig_uv_name])
    obj.data.uv_layers[0].name = "UVMap"

    # Assign unified stylized material + smooth outline normals
    obj.data.materials.clear()
    obj.data.materials.append(make_final_stylized_material(f"{obj.name}_Mat", bake_img, emissive=False))
    for poly in obj.data.polygons:
        poly.material_index = 0
    bake_smooth_outline_normals(obj.data)

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=output_glb,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="ACTIVE",
        export_extras=False,
    )

    result = {
        "input": input_path,
        "output": output_glb,
        "raw_tris": raw_tris,
        "final_tris": final_tris,
        "tex_size": tex_size,
        "palette_blend": palette_blend,
        "elapsed_sec": round(time.time() - t0, 2),
    }
    print("[COLAB_POSTPROCESS]", result)
    return result


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Clean and palette-quantize Colab 3D meshes into Windbell Hamlet .glb")
    parser.add_argument("--input", required=True, help="Raw .glb/.obj/.fbx from Hunyuan3D-2 or TRELLIS")
    parser.add_argument("--output", required=True, help="Destination cleaned .glb path")
    parser.add_argument("--out-tex", default="", help="Optional PNG sidecar save path")
    parser.add_argument("--target-tris", type=int, default=4200, help="Target triangle cap (<= 4500)")
    parser.add_argument("--tex-size", type=int, default=1024, help="Output baked PNG size (512 or 1024)")
    parser.add_argument("--target-height", type=float, default=0.0, help="Optional normalized model height in meters")
    parser.add_argument("--palette-blend", type=float, default=0.78, help="24-color palette quantization strength [0..1]")
    args = parser.parse_args(argv)

    postprocess_colab_asset(
        input_path=args.input,
        output_glb=args.output,
        out_tex_path=args.out_tex or None,
        target_tris=args.target_tris,
        tex_size=args.tex_size,
        target_height=args.target_height,
        palette_blend=args.palette_blend,
    )


if __name__ == "__main__":
    main()
