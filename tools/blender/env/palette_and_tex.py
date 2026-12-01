"""Locked 24-color palette and procedural stylized material/baking helpers."""

from __future__ import annotations

import math
from typing import Dict, Tuple

import bpy
import numpy as np

# Locked 24-Color Master Palette from docs/风格指南.md (v1.1)
PALETTE_HEX: Dict[str, str] = {
    "C01_CreamPlaster": "#F3E9D2",
    "C02_WarmSandstone": "#DECBB1",
    "C03_CobbleWarmGray": "#B8AFA2",
    "C04_AgedOakTimber": "#6B442A",
    "C05_HoneyPine": "#A86F43",
    "C06_TerracottaRoof": "#C85A3B",
    "C07_SlateBlueRoof": "#4A6B82",
    "C08_MeadowGrass": "#78B856",
    "C09_CanopyForest": "#468244",
    "C10_SunlitDirtPath": "#C9A477",
    "C11_FountainAqua": "#5BC0BE",
    "C12_StorybookSky": "#7EC4E8",
    "C13_WarmPeachSkin": "#FAD4B8",
    "C14_SkinShadowCoral": "#E0A387",
    "C15_HeroCobaltBlue": "#2E5EAA",
    "C16_MadderCrimson": "#C93B4B",
    "C17_WarmBrassGold": "#E5AE3C",
    "C18_ForgedSteel": "#CED6DE",
    "C19_SlimeMintLime": "#5FD38D",
    "C20_GoblinMoss": "#8AA357",
    "C21_WarmUmberInk": "#2A1E1B",
    "C22_WalnutUIPanel": "#241D1A",
    "C23_HPGreen": "#52B765",
    "C24_LimitAmber": "#FFD166",
}


def hex_to_srgb(hex_str: str) -> Tuple[float, float, float]:
    h = hex_str.lstrip("#")
    return (
        int(h[0:2], 16) / 255.0,
        int(h[2:4], 16) / 255.0,
        int(h[4:6], 16) / 255.0,
    )


def srgb_to_linear_ch(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgba(hex_str: str, alpha: float = 1.0) -> Tuple[float, float, float, float]:
    r, g, b = hex_to_srgb(hex_str)
    return (srgb_to_linear_ch(r), srgb_to_linear_ch(g), srgb_to_linear_ch(b), alpha)


def lerp_linear(c1: Tuple[float, float, float, float], c2: Tuple[float, float, float, float], t: float) -> Tuple[float, float, float, float]:
    return tuple(c1[i] * (1.0 - t) + c2[i] * t for i in range(4))


def get_palette_srgb_array() -> np.ndarray:
    """Return Nx3 float32 array of the 24 locked sRGB palette colors in [0, 1]."""
    return np.array([hex_to_srgb(hx) for hx in PALETTE_HEX.values()], dtype=np.float32)


def quantize_pixels_to_palette(rgba_srgb: np.ndarray, palette_blend: float = 0.72) -> np.ndarray:
    """Softly quantize HxWx4 sRGB float image toward the 24 locked palette colors.

    Keeps gentle AO gradients and avoids harsh posterization bands while ensuring
    AI-generated or baked textures stay locked inside the Windbell Hamlet palette.
    """
    pal = get_palette_srgb_array()  # (24, 3)
    rgb = rgba_srgb[..., :3]
    flat = rgb.reshape(-1, 3)
    # Chunked nearest-neighbor lookup to bound memory on 1024x1024 images.
    nearest = np.empty_like(flat)
    chunk = 65536
    for start in range(0, flat.shape[0], chunk):
        end = min(start + chunk, flat.shape[0])
        block = flat[start:end]
        # Perceptual weighted squared distance
        diff = block[:, None, :] - pal[None, :, :]
        weights = np.array([0.299, 0.587, 0.114], dtype=np.float32)
        dist = np.sum((diff * diff) * weights[None, None, :], axis=2)
        idx = np.argmin(dist, axis=1)
        nearest[start:end] = pal[idx]
    quant_rgb = nearest.reshape(rgb.shape)
    blended = rgb * (1.0 - palette_blend) + quant_rgb * palette_blend
    out = rgba_srgb.copy()
    out[..., :3] = np.clip(blended, 0.0, 1.0)
    return out


# Material indices aligned across all environment generators
MAT_NAMES = [
    "plaster",         # 0: C01 cream plaster
    "sandstone",       # 1: C02 warm sandstone brick
    "cobble",          # 2: C03 warm cobble / hearth stone
    "aged_oak",        # 3: C04 dark oak timber beams
    "honey_pine",      # 4: C05 doors, stalls, barrels, windmill wood
    "terracotta",      # 5: C06 terracotta shingle roof
    "slate_roof",      # 6: C07 slate blue roof
    "crimson_stripe",  # 7: C16 + C01 bakery awning stripe
    "window_dark",     # 8: C07 + C12 storybook glass
    "window_warm",     # 9: C17 + C24 warm lit glass / lantern
    "brass",           # 10: C17 warm brass hardware
    "steel",           # 11: C18 forged steel anvil/tools
    "meadow_grass",    # 12: C08 sunlit grass / upper foliage
    "canopy_dark",     # 13: C09 deeper foliage / shrub
    "dirt",            # 14: C10 dirt / soil / bread crust
    "water",           # 15: C11 fountain aqua water
    "ember",           # 16: C06 + C24 forge ember glow
    "flower_red",      # 17: C16 red blossom
    "flower_gold",     # 18: C17 gold blossom / bread / straw
    "flower_sky",      # 19: C12 sky blossom
    "sail_cloth",      # 20: C01 + C02 warm linen windmill sail
    "ink_dark",        # 21: C21 warm umber ink / flue shadow
]

MAT_INDEX = {name: idx for idx, name in enumerate(MAT_NAMES)}


def _mix_float(nt: bpy.types.NodeTree, factor_sock=None, a_sock=None, b_sock=None):
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "FLOAT"
    if factor_sock is not None:
        nt.links.new(factor_sock, mix.inputs[0])
    if a_sock is not None:
        nt.links.new(a_sock, mix.inputs[2])
    if b_sock is not None:
        nt.links.new(b_sock, mix.inputs[3])
    return mix, mix.inputs[0], mix.inputs[2], mix.inputs[3], mix.outputs[0]


def _mix_rgba(nt: bpy.types.NodeTree, blend_type: str = "MIX"):
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = blend_type
    return mix, mix.inputs[0], mix.inputs[6], mix.inputs[7], mix.outputs[2]


def _build_triplanar_coords(nt: bpy.types.NodeTree, scale_xy: float = 1.0, roof_mode: bool = False):
    """Build node chain mapping 3D object coordinates cleanly onto 2D pattern coords."""
    tc = nt.nodes.new("ShaderNodeTexCoord")
    geom = nt.nodes.new("ShaderNodeNewGeometry")

    sep_p = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep_p.inputs["Vector"])

    # abs(Normal)
    v_abs = nt.nodes.new("ShaderNodeVectorMath")
    v_abs.operation = "ABSOLUTE"
    nt.links.new(geom.outputs["Normal"], v_abs.inputs[0])

    sep_n = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(v_abs.outputs["Vector"], sep_n.inputs["Vector"])

    # Compare |Nx| > |Ny|
    cmp_xy = nt.nodes.new("ShaderNodeMath")
    cmp_xy.operation = "GREATER_THAN"
    nt.links.new(sep_n.outputs["X"], cmp_xy.inputs[0])
    nt.links.new(sep_n.outputs["Y"], cmp_xy.inputs[1])

    # Horizontal span = mix(Px, Py, cmp_xy)
    _, _, _, _, mix_u_out = _mix_float(nt, cmp_xy.outputs["Value"], sep_p.outputs["X"], sep_p.outputs["Y"])

    if roof_mode:
        # Roof shingles always run horizontally along eaves and step upward with Z
        mul_z = nt.nodes.new("ShaderNodeMath")
        mul_z.operation = "MULTIPLY"
        mul_z.inputs[1].default_value = 1.45
        nt.links.new(sep_p.outputs["Z"], mul_z.inputs[0])

        comb = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(mix_u_out, comb.inputs["X"])
        nt.links.new(mul_z.outputs["Value"], comb.inputs["Y"])
    else:
        # Compare |Nz| > 0.68 for top/bottom faces
        cmp_z = nt.nodes.new("ShaderNodeMath")
        cmp_z.operation = "GREATER_THAN"
        nt.links.new(sep_n.outputs["Z"], cmp_z.inputs[0])
        cmp_z.inputs[1].default_value = 0.68

        # U = mix(mix_u, Px, cmp_z)
        _, _, _, _, mix_top_u_out = _mix_float(nt, cmp_z.outputs["Value"], mix_u_out, sep_p.outputs["X"])
        # V = mix(Pz, Py, cmp_z)
        _, _, _, _, mix_top_v_out = _mix_float(nt, cmp_z.outputs["Value"], sep_p.outputs["Z"], sep_p.outputs["Y"])

        comb = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(mix_top_u_out, comb.inputs["X"])
        nt.links.new(mix_top_v_out, comb.inputs["Y"])

    if abs(scale_xy - 1.0) > 1e-5:
        v_scale = nt.nodes.new("ShaderNodeVectorMath")
        v_scale.operation = "SCALE"
        v_scale.inputs[3].default_value = scale_xy
        nt.links.new(comb.outputs["Vector"], v_scale.inputs[0])
        return v_scale.outputs["Vector"], tc.outputs["Object"]

    return comb.outputs["Vector"], tc.outputs["Object"]


def _attach_ao_and_emit(
    nt: bpy.types.NodeTree,
    base_color_socket,
    obj_coord_socket,
    bake_image: bpy.types.Image,
    ao_strength: float = 0.28,
    height_darken: float = 0.10,
) -> None:
    """Add soft vertical gradient + warm umber AO + bake emission target node."""
    ink_col = hex_to_linear_rgba(PALETTE_HEX["C21_WarmUmberInk"])
    warm_shadow = lerp_linear(ink_col, hex_to_linear_rgba(PALETTE_HEX["C04_AgedOakTimber"]), 0.40)

    # Subtle vertical grounding gradient near z = 0..1.0m
    sep_z = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(obj_coord_socket, sep_z.inputs["Vector"])

    map_r = nt.nodes.new("ShaderNodeMapRange")
    map_r.inputs["From Min"].default_value = 0.0
    map_r.inputs["From Max"].default_value = 1.2
    map_r.inputs["To Min"].default_value = height_darken
    map_r.inputs["To Max"].default_value = 0.0
    map_r.clamp = True
    nt.links.new(sep_z.outputs["Z"], map_r.inputs["Value"])

    _, mg_fac, mg_a, mg_b, mg_out = _mix_rgba(nt, "MIX")
    nt.links.new(map_r.outputs["Result"], mg_fac)
    nt.links.new(base_color_socket, mg_a)
    mg_b.default_value = warm_shadow

    # Ambient Occlusion node for gentle crevice shading
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.inputs["Distance"].default_value = 0.85

    # Invert AO -> shadow factor = (1 - ao) * ao_strength
    inv_ao = nt.nodes.new("ShaderNodeMath")
    inv_ao.operation = "SUBTRACT"
    inv_ao.inputs[0].default_value = 1.0
    nt.links.new(ao.outputs[1], inv_ao.inputs[1])

    mul_ao = nt.nodes.new("ShaderNodeMath")
    mul_ao.operation = "MULTIPLY"
    nt.links.new(inv_ao.outputs["Value"], mul_ao.inputs[0])
    mul_ao.inputs[1].default_value = ao_strength

    _, mao_fac, mao_a, mao_b, mao_out = _mix_rgba(nt, "MIX")
    nt.links.new(mul_ao.outputs["Value"], mao_fac)
    nt.links.new(mg_out, mao_a)
    mao_b.default_value = warm_shadow

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(mao_out, em.inputs["Color"])

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])

    # Active texture node for Cycles bake target
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bake_image
    tex.select = True
    nt.nodes.active = tex


def create_bake_materials(bake_image: bpy.types.Image) -> list[bpy.types.Material]:
    """Create the complete set of stylized procedural materials ready for EMIT baking."""
    mats: list[bpy.types.Material] = []

    c01 = hex_to_linear_rgba(PALETTE_HEX["C01_CreamPlaster"])
    c02 = hex_to_linear_rgba(PALETTE_HEX["C02_WarmSandstone"])
    c03 = hex_to_linear_rgba(PALETTE_HEX["C03_CobbleWarmGray"])
    c04 = hex_to_linear_rgba(PALETTE_HEX["C04_AgedOakTimber"])
    c05 = hex_to_linear_rgba(PALETTE_HEX["C05_HoneyPine"])
    c06 = hex_to_linear_rgba(PALETTE_HEX["C06_TerracottaRoof"])
    c07 = hex_to_linear_rgba(PALETTE_HEX["C07_SlateBlueRoof"])
    c08 = hex_to_linear_rgba(PALETTE_HEX["C08_MeadowGrass"])
    c09 = hex_to_linear_rgba(PALETTE_HEX["C09_CanopyForest"])
    c10 = hex_to_linear_rgba(PALETTE_HEX["C10_SunlitDirtPath"])
    c11 = hex_to_linear_rgba(PALETTE_HEX["C11_FountainAqua"])
    c12 = hex_to_linear_rgba(PALETTE_HEX["C12_StorybookSky"])
    c16 = hex_to_linear_rgba(PALETTE_HEX["C16_MadderCrimson"])
    c17 = hex_to_linear_rgba(PALETTE_HEX["C17_WarmBrassGold"])
    c18 = hex_to_linear_rgba(PALETTE_HEX["C18_ForgedSteel"])
    c21 = hex_to_linear_rgba(PALETTE_HEX["C21_WarmUmberInk"])
    c24 = hex_to_linear_rgba(PALETTE_HEX["C24_LimitAmber"])

    for mat_name in MAT_NAMES:
        mat = bpy.data.materials.new(name=f"Bake_{mat_name}")
        nt = mat.node_tree
        nt.nodes.clear()

        if mat_name == "plaster":
            uv2d, obj_vec = _build_triplanar_coords(nt, scale_xy=1.0)
            noise = nt.nodes.new("ShaderNodeTexNoise")
            noise.inputs["Scale"].default_value = 3.2
            noise.inputs["Detail"].default_value = 2.0
            nt.links.new(obj_vec, noise.inputs["Vector"])
            _, m_fac, m_a, m_b, m_out = _mix_rgba(nt, "MIX")
            m_a.default_value = c01
            m_b.default_value = lerp_linear(c01, c02, 0.35)
            nt.links.new(noise.outputs["Fac"], m_fac)
            _attach_ao_and_emit(nt, m_out, obj_vec, bake_image, ao_strength=0.26, height_darken=0.06)

        elif mat_name == "sandstone":
            uv2d, obj_vec = _build_triplanar_coords(nt, scale_xy=1.2)
            brick = nt.nodes.new("ShaderNodeTexBrick")
            brick.offset = 0.5
            brick.inputs["Color1"].default_value = c02
            brick.inputs["Color2"].default_value = lerp_linear(c02, c03, 0.45)
            brick.inputs["Mortar"].default_value = lerp_linear(c04, c03, 0.55)
            brick.inputs["Scale"].default_value = 2.6
            brick.inputs["Mortar Size"].default_value = 0.032
            brick.inputs["Mortar Smooth"].default_value = 0.25
            brick.inputs["Brick Width"].default_value = 0.72
            brick.inputs["Row Height"].default_value = 0.34
            nt.links.new(uv2d, brick.inputs["Vector"])
            _attach_ao_and_emit(nt, brick.outputs["Color"], obj_vec, bake_image, ao_strength=0.28, height_darken=0.10)

        elif mat_name == "cobble":
            uv2d, obj_vec = _build_triplanar_coords(nt, scale_xy=1.35)
            brick = nt.nodes.new("ShaderNodeTexBrick")
            brick.offset = 0.5
            brick.inputs["Color1"].default_value = c03
            brick.inputs["Color2"].default_value = lerp_linear(c03, c02, 0.42)
            brick.inputs["Mortar"].default_value = lerp_linear(c21, c03, 0.45)
            brick.inputs["Scale"].default_value = 2.9
            brick.inputs["Mortar Size"].default_value = 0.035
            brick.inputs["Mortar Smooth"].default_value = 0.3
            brick.inputs["Brick Width"].default_value = 0.55
            brick.inputs["Row Height"].default_value = 0.30
            nt.links.new(uv2d, brick.inputs["Vector"])
            _attach_ao_and_emit(nt, brick.outputs["Color"], obj_vec, bake_image, ao_strength=0.28, height_darken=0.08)

        elif mat_name in ("aged_oak", "honey_pine"):
            uv2d, obj_vec = _build_triplanar_coords(nt, scale_xy=1.4)
            base_c = c04 if mat_name == "aged_oak" else c05
            grain_c = lerp_linear(c21, c04, 0.35) if mat_name == "aged_oak" else lerp_linear(c04, c05, 0.35)
            wave = nt.nodes.new("ShaderNodeTexWave")
            wave.wave_type = "BANDS"
            wave.bands_direction = "X"
            wave.inputs["Scale"].default_value = 4.2 if mat_name == "honey_pine" else 3.0
            wave.inputs["Distortion"].default_value = 2.4
            wave.inputs["Detail"].default_value = 2.0
            nt.links.new(uv2d, wave.inputs["Vector"])

            ramp = nt.nodes.new("ShaderNodeValToRGB")
            ramp.color_ramp.elements[0].position = 0.12
            ramp.color_ramp.elements[0].color = grain_c
            ramp.color_ramp.elements[1].position = 0.42
            ramp.color_ramp.elements[1].color = base_c
            nt.links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
            _attach_ao_and_emit(nt, ramp.outputs["Color"], obj_vec, bake_image, ao_strength=0.26, height_darken=0.06)

        elif mat_name in ("terracotta", "slate_roof"):
            uv2d, obj_vec = _build_triplanar_coords(nt, scale_xy=1.35, roof_mode=True)
            c_main = c06 if mat_name == "terracotta" else c07
            c_alt = lerp_linear(c06, c16, 0.30) if mat_name == "terracotta" else lerp_linear(c07, c12, 0.18)
            c_seam = lerp_linear(c04, c21, 0.35) if mat_name == "terracotta" else lerp_linear(c21, c07, 0.35)
            brick = nt.nodes.new("ShaderNodeTexBrick")
            brick.offset = 0.5
            brick.inputs["Color1"].default_value = c_main
            brick.inputs["Color2"].default_value = c_alt
            brick.inputs["Mortar"].default_value = c_seam
            brick.inputs["Scale"].default_value = 3.2
            brick.inputs["Mortar Size"].default_value = 0.030
            brick.inputs["Mortar Smooth"].default_value = 0.22
            brick.inputs["Brick Width"].default_value = 0.42
            brick.inputs["Row Height"].default_value = 0.28
            nt.links.new(uv2d, brick.inputs["Vector"])
            _attach_ao_and_emit(nt, brick.outputs["Color"], obj_vec, bake_image, ao_strength=0.25, height_darken=0.0)

        elif mat_name == "crimson_stripe":
            uv2d, obj_vec = _build_triplanar_coords(nt, scale_xy=1.0)
            wave = nt.nodes.new("ShaderNodeTexWave")
            wave.wave_type = "BANDS"
            wave.bands_direction = "X"
            wave.wave_profile = "SAW"
            wave.inputs["Scale"].default_value = 1.85
            wave.inputs["Distortion"].default_value = 0.0
            nt.links.new(obj_vec, wave.inputs["Vector"])

            cmp_s = nt.nodes.new("ShaderNodeMath")
            cmp_s.operation = "GREATER_THAN"
            cmp_s.inputs[1].default_value = 0.5
            nt.links.new(wave.outputs["Fac"], cmp_s.inputs[0])

            _, m_fac, m_a, m_b, m_out = _mix_rgba(nt, "MIX")
            m_a.default_value = c01
            m_b.default_value = c16
            nt.links.new(cmp_s.outputs["Value"], m_fac)
            _attach_ao_and_emit(nt, m_out, obj_vec, bake_image, ao_strength=0.22, height_darken=0.0)

        elif mat_name == "window_dark":
            uv2d, obj_vec = _build_triplanar_coords(nt, scale_xy=1.0)
            _, m_fac, m_a, m_b, m_out = _mix_rgba(nt, "MIX")
            m_a.default_value = lerp_linear(c07, c21, 0.35)
            m_b.default_value = lerp_linear(c07, c12, 0.45)
            wave = nt.nodes.new("ShaderNodeTexWave")
            wave.inputs["Scale"].default_value = 2.0
            nt.links.new(uv2d, wave.inputs["Vector"])
            nt.links.new(wave.outputs["Fac"], m_fac)
            _attach_ao_and_emit(nt, m_out, obj_vec, bake_image, ao_strength=0.15, height_darken=0.0)

        elif mat_name == "window_warm":
            _, obj_vec = _build_triplanar_coords(nt, scale_xy=1.0)
            noise = nt.nodes.new("ShaderNodeTexNoise")
            noise.inputs["Scale"].default_value = 3.0
            nt.links.new(obj_vec, noise.inputs["Vector"])
            _, m_fac, m_a, m_b, m_out = _mix_rgba(nt, "MIX")
            m_a.default_value = c17
            m_b.default_value = c24
            nt.links.new(noise.outputs["Fac"], m_fac)
            _attach_ao_and_emit(nt, m_out, obj_vec, bake_image, ao_strength=0.05, height_darken=0.0)

        elif mat_name == "water":
            _, obj_vec = _build_triplanar_coords(nt, scale_xy=1.0)
            wave = nt.nodes.new("ShaderNodeTexWave")
            wave.wave_type = "RINGS"
            wave.rings_direction = "Z"
            wave.inputs["Scale"].default_value = 3.6
            wave.inputs["Distortion"].default_value = 1.6
            nt.links.new(obj_vec, wave.inputs["Vector"])
            ramp = nt.nodes.new("ShaderNodeValToRGB")
            ramp.color_ramp.elements[0].position = 0.72
            ramp.color_ramp.elements[0].color = c11
            ramp.color_ramp.elements[1].position = 0.90
            ramp.color_ramp.elements[1].color = lerp_linear(c12, c01, 0.45)
            nt.links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
            _attach_ao_and_emit(nt, ramp.outputs["Color"], obj_vec, bake_image, ao_strength=0.12, height_darken=0.0)

        elif mat_name in ("meadow_grass", "canopy_dark"):
            _, obj_vec = _build_triplanar_coords(nt, scale_xy=1.0)
            geom = nt.nodes.new("ShaderNodeNewGeometry")
            sep_n = nt.nodes.new("ShaderNodeSeparateXYZ")
            nt.links.new(geom.outputs["Normal"], sep_n.inputs["Vector"])
            map_n = nt.nodes.new("ShaderNodeMapRange")
            map_n.inputs["From Min"].default_value = -0.6
            map_n.inputs["From Max"].default_value = 0.8
            map_n.clamp = True
            nt.links.new(sep_n.outputs["Z"], map_n.inputs["Value"])

            c_low = c09
            c_hi = c08 if mat_name == "meadow_grass" else lerp_linear(c09, c08, 0.45)
            _, m_fac, m_a, m_b, m_out = _mix_rgba(nt, "MIX")
            m_a.default_value = c_low
            m_b.default_value = c_hi
            nt.links.new(map_n.outputs["Result"], m_fac)
            _attach_ao_and_emit(nt, m_out, obj_vec, bake_image, ao_strength=0.28, height_darken=0.0)

        else:
            # Clean solid palette colors with gentle AO + subtle noise variation
            solid_map = {
                "brass": c17,
                "steel": c18,
                "dirt": c10,
                "ember": lerp_linear(c06, c24, 0.55),
                "flower_red": c16,
                "flower_gold": c17,
                "flower_sky": c12,
                "sail_cloth": lerp_linear(c01, c02, 0.20),
                "ink_dark": c21,
            }
            col = solid_map.get(mat_name, c01)
            _, obj_vec = _build_triplanar_coords(nt, scale_xy=1.0)
            rgb = nt.nodes.new("ShaderNodeRGB")
            rgb.outputs["Color"].default_value = col
            _attach_ao_and_emit(
                nt,
                rgb.outputs["Color"],
                obj_vec,
                bake_image,
                ao_strength=0.10 if mat_name == "ember" else 0.25,
                height_darken=0.0 if mat_name in ("ember", "brass", "flower_red", "flower_gold", "flower_sky") else 0.05,
            )

        mats.append(mat)
    return mats


def make_final_stylized_material(
    name: str,
    image: bpy.types.Image,
    emissive: bool = False,
    emission_strength: float = 1.15,
) -> bpy.types.Material:
    """Create unified Godot-ready Principled BSDF material adhering to 风格指南.md."""
    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.90
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.12

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    if emissive and "Emission Color" in bsdf.inputs:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat
