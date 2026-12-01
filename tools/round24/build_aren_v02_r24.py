#!/usr/bin/env python3
"""Build Round 24 High-Detail 0.02m Modular Volumetric Voxel Aren (Scheme A).

Preserves 100% compatibility with Godot VoxelProceduralRig:
  - Part_torso, Part_head, Part_upper_arm_l/r, Part_lower_arm_l/r,
    Part_upper_leg_l/r, Part_lower_leg_l/r, Part_weapon_r
  - 4 flush carved swappable facial expression layers inside Part_head:
    Part_face_normal (default visible), Part_face_happy, Part_face_surprised, Part_face_angry
  - Exact 0.02m voxel resolution (78 voxels tall = 1.56m, 2.60 head-body ratio, ~30x28x26 head dome)
  - 100% palette_v5.json conformance (out_of_palette == 0)
  - Smoothed corner extrusion normals baked into glTF TANGENT (VEC4) for crack-free 0.0085m outlines
  - 7 GLTF node animations: idle, walk, run, attack, hit, jump, glide

Outputs:
  - godot_project/assets/round24_grand/chars/voxel_aren_02m_rigged.glb
  - godot_project/assets/round24_grand/chars/voxel_aren_02m_rigged.meta.json
  - godot_project/assets/round24_grand/chars/voxel_aren_02m_rigged_palette_v5_8x8.png
"""

from __future__ import annotations

import argparse
import json
import math
import struct
import sys
import time
from pathlib import Path
from typing import Any

import numpy as np

TOOLS_R24_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_R24_DIR.parent.parent
TOOLS_R11_DIR = PROJECT_ROOT / "tools" / "voxel_r11"
if str(TOOLS_R11_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_R11_DIR))

from modular_voxel_builder import (  # noqa: E402
    VoxelPart,
    _extract_part_mesh_with_plug,
    _inspect_hierarchical_glb,
    _quat_from_euler_xyz,
    check_6_connected_dict,
    write_magica_vox,
)
from voxel_mesh_core import PaletteV5, load_palette  # noqa: E402

VOXEL_SIZE_M_02 = 0.02
DEFAULT_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round24_grand" / "chars"
SPEC_OUT_DIR = PROJECT_ROOT / "assets" / "voxel_r11_specs" / "aren_02m_r24"

CHIBI_STRIDE_SPEC_02M: dict[str, Any] = {
    "step_length_m": 0.44,
    "run_step_length_m": 0.56,
    "step_height_m": 0.10,
    "run_step_height_m": 0.15,
    "stance_half_width_m": 0.12,
    "rest_hip_y_m": 0.38,
}

REQUIRED_HUMANOID_PARTS = [
    "Part_torso",
    "Part_head",
    "Part_upper_arm_l",
    "Part_lower_arm_l",
    "Part_upper_arm_r",
    "Part_lower_arm_r",
    "Part_upper_leg_l",
    "Part_lower_leg_l",
    "Part_upper_leg_r",
    "Part_lower_leg_r",
    "Part_weapon_r",
]
FACE_EXPR_PARTS = [
    ("Part_face_normal", "normal", True),
    ("Part_face_happy", "happy", False),
    ("Part_face_surprised", "surprised", False),
    ("Part_face_angry", "angry", False),
]
REQUIRED_ANIMS_R24 = ["idle", "walk", "run", "attack", "hit", "jump", "glide"]

# Facial mask bounds on front of Part_head (z = +12, 21w x 18h flush sheet)
FACE_X0, FACE_X1 = -10, 10
FACE_Y0, FACE_Y1 = 42, 59
FACE_Z = 12


def _compute_smooth_tangents(positions: np.ndarray, normals: np.ndarray, indices: np.ndarray) -> np.ndarray:
    """Compute area-averaged smooth corner normals per unique 3D vertex coordinate and pack as VEC4 TANGENT."""
    quant = np.rint(positions * 10000.0).astype(np.int64)
    tris = indices.reshape(-1, 3)
    v0 = positions[tris[:, 0]]
    v1 = positions[tris[:, 1]]
    v2 = positions[tris[:, 2]]
    face_vec = np.cross(v1 - v0, v2 - v0)  # area-weighted normal

    accum: dict[tuple[int, int, int], np.ndarray] = {}
    for ti in range(tris.shape[0]):
        fv = face_vec[ti]
        for ci in range(3):
            vi = int(tris[ti, ci])
            key = (int(quant[vi, 0]), int(quant[vi, 1]), int(quant[vi, 2]))
            prev = accum.get(key)
            if prev is None:
                accum[key] = fv.copy()
            else:
                prev += fv

    tangents = np.empty((positions.shape[0], 4), dtype=np.float32)
    for vi in range(positions.shape[0]):
        key = (int(quant[vi, 0]), int(quant[vi, 1]), int(quant[vi, 2]))
        sm = accum.get(key)
        if sm is not None:
            ln = float(np.linalg.norm(sm))
            if ln > 1e-8:
                nrm = sm / ln
                # Guarantee smooth vector lies in same hemisphere as face normal
                if float(np.dot(nrm, normals[vi])) > 0.20:
                    tangents[vi, :3] = nrm
                    tangents[vi, 3] = 1.0
                    continue
        tangents[vi, :3] = normals[vi]
        tangents[vi, 3] = 1.0
    return tangents


class ArenV02Character:
    """Self-contained 0.02m modular voxel builder supporting expression child nodes & smooth TANGENT."""

    def __init__(self, pal: PaletteV5) -> None:
        self.asset_id = "aren_02m"
        self.rig_type = "humanoid"
        self.palette = pal
        self.voxel_size_m = VOXEL_SIZE_M_02
        self.root_node_name = "voxel_aren_02m_rigged"
        self.stride_spec = dict(CHIBI_STRIDE_SPEC_02M)
        self.glider_grip = {
            "attach_local_pos": [0.0, 0.95, 0.22],
            "hand_targets_local": [[-0.30, 0.95, 0.22], [0.30, 0.95, 0.22]],
        }
        self.parts: dict[str, VoxelPart] = {}
        self.part_order: list[str] = []
        self.default_visible: dict[str, bool] = {}
        self.animations: list[dict[str, Any]] = []

    def add_part(
        self,
        name: str,
        parent: str | None,
        pivot_vox: tuple[float, float, float],
        *,
        role: str = "body",
        tip_vox: tuple[float, float, float] | None = None,
        visible: bool = True,
    ) -> VoxelPart:
        if name in self.parts:
            raise ValueError(f"Duplicate part '{name}'")
        if parent is not None and parent not in self.parts:
            raise ValueError(f"Missing parent '{parent}' for '{name}'")
        p = VoxelPart(
            name=name,
            parent=parent,
            pivot_vox=pivot_vox,
            palette=self.palette,
            role=role,
            tip_vox=tip_vox,
        )
        self.parts[name] = p
        self.part_order.append(name)
        self.default_visible[name] = visible
        return p

    def assembled_default_voxels(self) -> dict[tuple[int, int, int], int]:
        combined: dict[tuple[int, int, int], int] = {}
        for pname in self.part_order:
            if not self.default_visible.get(pname, True):
                continue
            combined.update(self.parts[pname].voxels)
        return combined

    def build_modular_rig_meta(self, part_meshes: dict[str, dict[str, Any]]) -> dict[str, Any]:
        vs = self.voxel_size_m
        parts_meta: dict[str, Any] = {}
        for pname in self.part_order:
            p = self.parts[pname]
            m = part_meshes[pname]
            pos = m["positions"]
            pmin = [round(float(x), 4) for x in pos.min(axis=0).tolist()]
            pmax = [round(float(x), 4) for x in pos.max(axis=0).tolist()]
            if p.parent is None:
                rel_vox = p.pivot_vox
            else:
                pp = self.parts[p.parent].pivot_vox
                rel_vox = (p.pivot_vox[0] - pp[0], p.pivot_vox[1] - pp[1], p.pivot_vox[2] - pp[2])
            entry: dict[str, Any] = {
                "parent": p.parent,
                "role": p.role,
                "pivot_vox": list(p.pivot_vox),
                "pivot_rel_m": [round(rel_vox[0] * vs, 5), round(rel_vox[1] * vs, 5), round(rel_vox[2] * vs, 5)],
                "rest_world_pivot_m": [round(p.pivot_vox[0] * vs, 5), round(p.pivot_vox[1] * vs, 5), round(p.pivot_vox[2] * vs, 5)],
                "aabb_local_m": [pmin, pmax],
                "voxels": len(p.voxels),
                "plug_voxels": len(p.plug_voxels),
            }
            if pname.startswith("Part_face_"):
                entry["default_visible"] = self.default_visible.get(pname, True)
            parts_meta[pname] = entry

        def chain_info(upper_name: str, lower_name: str) -> dict[str, Any]:
            up = self.parts[upper_name]
            lo = self.parts[lower_name]
            up_len = math.dist(up.pivot_vox, lo.pivot_vox) * vs
            if lo.tip_vox is not None:
                lo_len = math.dist(lo.pivot_vox, lo.tip_vox) * vs
                tip_rel = [round((lo.tip_vox[i] - lo.pivot_vox[i]) * vs, 5) for i in range(3)]
            else:
                lo_len = lo.pivot_vox[1] * vs
                tip_rel = [0.0, round(-lo_len, 5), 0.0]
            return {
                "upper": upper_name,
                "lower": lower_name,
                "upper_len_m": round(up_len, 5),
                "lower_len_m": round(lo_len, 5),
                "tip_local_m": tip_rel,
            }

        ik_chains = {
            "leg_l": chain_info("Part_upper_leg_l", "Part_lower_leg_l"),
            "leg_r": chain_info("Part_upper_leg_r", "Part_lower_leg_r"),
            "arm_l": chain_info("Part_upper_arm_l", "Part_lower_arm_l"),
            "arm_r": chain_info("Part_upper_arm_r", "Part_lower_arm_r"),
        }

        return {
            "archetype": self.asset_id,
            "rig_type": self.rig_type,
            "voxel_size_m": vs,
            "parts": parts_meta,
            "ik_chains": ik_chains,
            "stride": self.stride_spec,
            "glider_grip": self.glider_grip,
        }

    def export(self, out_glb_path: Path, *, spec_dir: Path | None = None) -> dict[str, Any]:
        # 1. Verify connectivity and non-overlap of facial layers with head
        head_vox = self.parts["Part_head"].voxels
        part_connectivity: dict[str, Any] = {}
        for pname in self.part_order:
            p = self.parts[pname]
            n_comp, comp_sizes = check_6_connected_dict(p.voxels)
            if n_comp != 1 and not pname.startswith("Part_weapon"):
                raise RuntimeError(f"Part '{pname}' has {n_comp} components ({comp_sizes}); expected 1!")
            part_connectivity[pname] = {"components": n_comp, "sizes": comp_sizes}
            if pname.startswith("Part_face_"):
                overlap = set(p.voxels.keys()) & set(head_vox.keys())
                if overlap:
                    raise RuntimeError(f"Facial mask '{pname}' overlaps Part_head at {len(overlap)} voxels!")

        # 2. Extract greedy meshes + plugs + smooth TANGENT corner normals
        part_meshes: dict[str, dict[str, Any]] = {}
        used_ids: set[int] = set()
        total_voxels = 0
        total_quads = 0
        for pname in self.part_order:
            pm = _extract_part_mesh_with_plug(self.parts[pname], self.voxel_size_m)
            pm["tangents"] = _compute_smooth_tangents(pm["positions"], pm["normals"], pm["indices"])
            part_meshes[pname] = pm
            used_ids.update(int(pid) for pid in pm["used_palette_indices"])
            if self.default_visible.get(pname, True):
                total_voxels += int(pm["voxel_count"])
                total_quads += int(pm["quad_count"])

        combined_vox = self.assembled_default_voxels()
        xs = [k[0] for k in combined_vox]
        ys = [k[1] for k in combined_vox]
        zs = [k[2] for k in combined_vox]
        grid_dims = [max(xs) - min(xs) + 1, max(ys) - min(ys) + 1, max(zs) - min(zs) + 1]
        if min(ys) != 0:
            raise RuntimeError(f"Aren min_y={min(ys)} != 0")

        modular_rig_meta = self.build_modular_rig_meta(part_meshes)
        if spec_dir is not None:
            spec_dir.mkdir(parents=True, exist_ok=True)
            vox_info = write_magica_vox(combined_vox, self.palette, spec_dir / f"{self.asset_id}.vox")
            rig_spec_doc = {
                "id": self.asset_id,
                "vox_file": f"{self.asset_id}.vox",
                "vox_info": vox_info,
                "grid_dims": grid_dims,
                "connectivity": part_connectivity,
                "modular_rig": modular_rig_meta,
            }
            (spec_dir / "rig_spec.json").write_text(json.dumps(rig_spec_doc, indent=2, ensure_ascii=False), encoding="utf-8")

        # 3. Assemble binary glTF 2.0 (.glb)
        bin_chunks = bytearray()
        bv_defs: list[dict[str, Any]] = []
        acc_defs: list[dict[str, Any]] = []

        def append_bv(data: bytes, target: int | None) -> int:
            offset = len(bin_chunks)
            bin_chunks.extend(data)
            pad = (-len(bin_chunks)) % 4
            if pad:
                bin_chunks.extend(b"\x00" * pad)
            bv_idx = len(bv_defs)
            entry: dict[str, Any] = {"buffer": 0, "byteOffset": offset, "byteLength": len(data)}
            if target is not None:
                entry["target"] = target
            bv_defs.append(entry)
            return bv_idx

        def add_accessor(
            arr: np.ndarray,
            comp_type: int,
            acc_type: str,
            target: int | None,
            *,
            include_minmax: bool = False,
        ) -> int:
            arr_c = np.ascontiguousarray(arr)
            bv_idx = append_bv(arr_c.tobytes(), target)
            acc: dict[str, Any] = {
                "bufferView": bv_idx,
                "componentType": comp_type,
                "count": int(arr_c.shape[0]),
                "type": acc_type,
            }
            if include_minmax:
                if arr_c.ndim == 1:
                    acc["min"] = [round(float(arr_c.min()), 6)]
                    acc["max"] = [round(float(arr_c.max()), 6)]
                else:
                    acc["min"] = [round(float(v), 6) for v in arr_c.min(axis=0).tolist()]
                    acc["max"] = [round(float(v), 6) for v in arr_c.max(axis=0).tolist()]
            idx_a = len(acc_defs)
            acc_defs.append(acc)
            return idx_a

        gltf_meshes: list[dict[str, Any]] = []
        part_mesh_idx: dict[str, int] = {}
        for pname in self.part_order:
            pm = part_meshes[pname]
            acc_pos = add_accessor(pm["positions"].astype("<f4"), 5126, "VEC3", 34962, include_minmax=True)
            acc_nrm = add_accessor(pm["normals"].astype("<f4"), 5126, "VEC3", 34962)
            acc_tan = add_accessor(pm["tangents"].astype("<f4"), 5126, "VEC4", 34962)
            acc_uv = add_accessor(pm["uvs"].astype("<f4"), 5126, "VEC2", 34962)
            acc_col = add_accessor(pm["colors"].astype("<f4"), 5126, "VEC4", 34962)
            acc_idx = add_accessor(pm["indices"].astype("<u4"), 5125, "SCALAR", 34963)
            part_mesh_idx[pname] = len(gltf_meshes)
            gltf_meshes.append(
                {
                    "name": pname,
                    "primitives": [
                        {
                            "attributes": {
                                "POSITION": acc_pos,
                                "NORMAL": acc_nrm,
                                "TANGENT": acc_tan,
                                "TEXCOORD_0": acc_uv,
                                "COLOR_0": acc_col,
                            },
                            "indices": acc_idx,
                            "material": 0,
                            "mode": 4,
                        }
                    ],
                }
            )

        png_bytes = self.palette.get_png_bytes()
        bv_img = append_bv(png_bytes, None)

        # Save external palette texture alongside GLB as required by Round 24
        pal_png_path = out_glb_path.parent / f"{out_glb_path.stem}_palette_v5_8x8.png"
        pal_png_path.parent.mkdir(parents=True, exist_ok=True)
        pal_png_path.write_bytes(png_bytes)

        part_node_idx: dict[str, int] = {pname: 1 + i for i, pname in enumerate(self.part_order)}
        children_map: dict[int, list[int]] = {0: []}
        for pname in self.part_order:
            ni = part_node_idx[pname]
            children_map[ni] = []
            parent_name = self.parts[pname].parent
            p_idx = 0 if parent_name is None else part_node_idx[parent_name]
            children_map[p_idx].append(ni)

        gltf_nodes: list[dict[str, Any]] = [
            {
                "name": self.root_node_name,
                "translation": [0.0, 0.0, 0.0],
                "children": children_map[0],
                "extras": {"modular_rig": modular_rig_meta, "expressions": [e[1] for e in FACE_EXPR_PARTS]},
            }
        ]
        for pname in self.part_order:
            p = self.parts[pname]
            ni = part_node_idx[pname]
            if p.parent is None:
                rel_m = [round(c * self.voxel_size_m, 6) for c in p.pivot_vox]
            else:
                pp = self.parts[p.parent].pivot_vox
                rel_m = [round((p.pivot_vox[i] - pp[i]) * self.voxel_size_m, 6) for i in range(3)]
            vis = self.default_visible.get(pname, True)
            nd: dict[str, Any] = {
                "name": pname,
                "mesh": part_mesh_idx[pname],
                "translation": rel_m,
                "rotation": [0.0, 0.0, 0.0, 1.0],
                "scale": [1.0, 1.0, 1.0],
            }
            if pname.startswith("Part_face_"):
                nd["extras"] = {"default_visible": vis, "expression": pname.replace("Part_face_", "")}
                nd["extensions"] = {"KHR_node_visibility": {"visible": vis}}
            if children_map[ni]:
                nd["children"] = children_map[ni]
            gltf_nodes.append(nd)

        gltf_anims: list[dict[str, Any]] = []
        for anim_spec in self.animations:
            aname = str(anim_spec["name"])
            channels: list[dict[str, Any]] = []
            samplers: list[dict[str, Any]] = []
            for track in anim_spec["tracks"]:
                tname = str(track["part"])
                if tname not in part_node_idx:
                    continue
                target_ni = part_node_idx[tname]
                path_kind = str(track["path"])
                times = np.asarray(track["times"], dtype="<f4")
                vals = np.asarray(track["values"], dtype="<f4")
                in_acc = add_accessor(times, 5126, "SCALAR", None, include_minmax=True)
                v_type = "VEC4" if path_kind == "rotation" else "VEC3"
                out_acc = add_accessor(vals, 5126, v_type, None)
                smp_idx = len(samplers)
                samplers.append({"input": in_acc, "interpolation": "LINEAR", "output": out_acc})
                channels.append({"sampler": smp_idx, "target": {"node": target_ni, "path": path_kind}})
            if channels:
                gltf_anims.append({"name": aname, "channels": channels, "samplers": samplers})

        gltf_doc: dict[str, Any] = {
            "asset": {"version": "2.0", "generator": "build_aren_v02_r24.py (Windbell R24 0.02m v5)"},
            "extensionsUsed": ["KHR_node_visibility"],
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": gltf_nodes,
            "meshes": gltf_meshes,
            "samplers": [
                {
                    "magFilter": 9728,
                    "minFilter": 9728,
                    "wrapS": 33071,
                    "wrapT": 33071,
                }
            ],
            "images": [
                {
                    "name": "palette_v5_8x8",
                    "mimeType": "image/png",
                    "bufferView": bv_img,
                }
            ],
            "textures": [{"sampler": 0, "source": 0}],
            "materials": [
                {
                    "name": "VoxelPaletteV5Mat",
                    "pbrMetallicRoughness": {
                        "baseColorTexture": {"index": 0},
                        "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
                        "metallicFactor": 0.0,
                        "roughnessFactor": 0.86,
                    },
                    "doubleSided": False,
                }
            ],
            "buffers": [{"byteLength": len(bin_chunks)}],
            "bufferViews": bv_defs,
            "accessors": acc_defs,
        }
        if gltf_anims:
            gltf_doc["animations"] = gltf_anims

        json_bytes = json.dumps(gltf_doc, separators=(",", ":"), ensure_ascii=True).encode("utf-8")
        json_pad = (-len(json_bytes)) % 4
        if json_pad:
            json_bytes += b" " * json_pad

        total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
        out_glb_path.parent.mkdir(parents=True, exist_ok=True)
        with out_glb_path.open("wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_len))
            f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
            f.write(json_bytes)
            f.write(struct.pack("<II", len(bin_chunks), 0x004E4942))
            f.write(bin_chunks)

        stats = _inspect_hierarchical_glb(out_glb_path, self.palette)
        meta: dict[str, Any] = {
            "id": "aren_02m",
            "glb_file": out_glb_path.name,
            "palette_texture": pal_png_path.name,
            "voxel_size_m": self.voxel_size_m,
            "grid_dims": grid_dims,
            "voxel_count": total_voxels,
            "quad_count": total_quads,
            "used_palette_indices": sorted(used_ids),
            "mesh_stats": {
                "vertices": stats["vertices"],
                "triangles": stats["triangles"],
                "min": stats["min"],
                "max": stats["max"],
                "out_of_palette": stats["out_of_palette"],
            },
            "aabb_min": stats["min"],
            "aabb_max": stats["max"],
            "size_m": [
                round(stats["max"][0] - stats["min"][0], 4),
                round(stats["max"][1] - stats["min"][1], 4),
                round(stats["max"][2] - stats["min"][2], 4),
            ],
            "rigged": True,
            "expressions": [e[1] for e in FACE_EXPR_PARTS],
            "face_expression_nodes": [e[0] for e in FACE_EXPR_PARTS],
            "head_height_vox": 30,
            "head_body_ratio": round(grid_dims[1] / 30.0, 3),
            "glider_attach_local_pos": [0.0, 0.95, 0.22],
            "glider_grip_height_m": 0.95,
            "category": "chars_chibi",
            "build_pipeline": "round24_aren_v02_r24",
            "modular_rig": modular_rig_meta,
        }
        if stats["animations"]:
            meta["animations"] = list(stats["animations"].keys())
            meta["animation_details"] = stats["animations"]

        meta_path = out_glb_path.with_suffix(".meta.json")
        meta_path.write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
        return meta


def _sculpt_legs_02m(
    upper_l: VoxelPart,
    lower_l: VoxelPart,
    upper_r: VoxelPart,
    lower_r: VoxelPart,
) -> None:
    """Sculpt 0.02m chibi legs + cuffed chestnut leather boots with dark treaded soles & brass clasps."""
    # Left leg centered around x = 6 (0.12m), hip_y = 19, knee_y = 10, sole_y = 0
    # 1. Lower leg + Cuffed Leather Boot (y = 0 .. 9)
    lower_l.add_plug_sphere(6.0, 10.0, 0.0, 2.25, "skin_warm")

    # Treaded dark sole (y = 0..1)
    lower_l.fill_chamfer_box(4, 8, 0, 0, -2, 4, "umber_shadow", bevel_xz=True)
    for tx in (4, 6, 8):
        lower_l.set(tx, 0, -2, "roast_ink")
        lower_l.set(tx, 0, 4, "roast_ink")
    lower_l.fill_chamfer_box(3, 9, 1, 1, -3, 4, "umber_shadow", bevel_xz=True)
    lower_l.fill_box(4, 1, -2, 8, 1, 3, "umber_shadow")

    # Boot vamp & shaft (y = 2..6)
    lower_l.fill_chamfer_box(3, 9, 2, 3, -3, 4, "oak_mid", bevel_xz=True)
    lower_l.fill_box(4, 2, -2, 8, 3, 3, "oak_mid")
    # Rounded toe highlight & dark heel counter
    lower_l.fill_box(5, 3, 2, 7, 3, 4, "oak_light")
    lower_l.fill_box(4, 2, -3, 8, 3, -2, "walnut_timber")

    # Boot upper shaft & shin buckle strap (y = 4..6)
    lower_l.fill_chamfer_box(4, 8, 4, 6, -2, 2, "oak_mid", bevel_xz=True)
    # Shin strap band (y = 4..5) + outer brass clasp
    for x in range(4, 9):
        for z in (-2, 2):
            lower_l.set(x, 4, z, "walnut_timber")
    for z in (-1, 0, 1):
        lower_l.set(3, 4, z, "walnut_timber")
        lower_l.set(9, 4, z, "walnut_timber")
    lower_l.set(9, 4, 0, "brass_gold")
    lower_l.set(9, 5, 0, "brass_gold")
    lower_l.set(9, 4, 1, "brass_gold")

    # Folded chunky leather ankle cuff (y = 7..9)
    lower_l.fill_chamfer_box(3, 9, 7, 9, -3, 3, "oak_light", bevel_xz=True)
    for x in range(4, 9):
        lower_l.set(x, 7, 3, "oak_mid")
        lower_l.set(x, 7, -3, "walnut_timber")
    for z in (-2, -1, 0, 1, 2):
        lower_l.set(9, 7, z, "oak_mid")
        lower_l.set(3, 7, z, "oak_mid")
    # Top cuff bevel highlight
    lower_l.fill_chamfer_box(4, 8, 9, 9, -2, 2, "oak_light", bevel_xz=True)
    # Recessed sock / top boot interior lip at y=9
    lower_l.fill_box(5, 9, -1, 7, 9, 1, "walnut_timber")

    # 2. Upper leg: bare knee/thigh (y = 10..13) + slate-blue adventurer shorts (y = 14..19)
    upper_l.add_plug_sphere(6.0, 19.0, 0.0, 2.75, "royal_navy")
    upper_l.add_plug_sphere(6.0, 10.0, 0.0, 2.15, "skin_warm")

    upper_l.fill_chamfer_box(4, 8, 10, 13, -2, 2, "skin_warm", bevel_xz=True)
    upper_l.fill_box(5, 11, 2, 7, 12, 2, "skin_base")  # kneecap highlight
    upper_l.fill_box(5, 10, -2, 7, 12, -2, "skin_shadow")  # back knee fold

    # Slate-blue shorts legs (y = 14..19)
    upper_l.fill_chamfer_box(3, 9, 14, 19, -3, 3, "royal_navy", bevel_xz=True)
    # Rolled shorts cuff trim at y = 14..15
    for x in range(4, 9):
        upper_l.set(x, 14, 3, "slate_charcoal")
        upper_l.set(x, 14, -3, "slate_charcoal")
    for z in (-2, -1, 0, 1, 2):
        upper_l.set(3, 14, z, "slate_charcoal")
        upper_l.set(9, 14, z, "slate_charcoal")
    # Subtle fabric highlight along outer front thigh
    upper_l.fill_box(7, 16, 3, 8, 18, 3, "sky_dress_blue")
    upper_l.fill_box(9, 16, -1, 9, 18, 1, "sky_dress_blue")

    upper_r.mirror_part_from(upper_l)
    lower_r.mirror_part_from(lower_l)


def _sculpt_torso_02m(torso: VoxelPart) -> None:
    """Sculpt 0.02m wind-teal adventurer tunic, pleats, brass hem, leather cross-strap, belt buckle, pouch & scarf."""
    # 1. Pelvis / Shorts bridge (y = 18..20)
    torso.fill_chamfer_box(-7, 7, 18, 20, -4, 4, "royal_navy", bevel_xz=True)
    torso.fill_box(-2, 18, -3, 2, 19, 3, "slate_charcoal")

    # 2. Flared wind-teal lower tunic skirt (y = 20..23) with sculpted pleats & brass hem piping
    for y in range(20, 24):
        hw = 9 if y <= 21 else 8
        torso.fill_chamfer_box(-hw, hw, y, y, -4, 4, "slime_teal", bevel_xz=True)

    # Vertical fabric pleats along front & back of tunic skirt
    for px in (-6, -3, 3, 6):
        for y in range(21, 24):
            torso.set(px, y, 4, "slime_teal_dark")
            torso.set(px, y, -4, "slime_teal_dark")
            if px in (-3, 3):
                torso.set(px + (1 if px > 0 else -1), y, 4, "wind_cyan_bright")

    # Brass-gold hem piping around bottom edge (y = 20)
    for x in range(-8, 9):
        torso.set(x, 20, 4, "brass_gold")
        torso.set(x, 20, -4, "brass_gold")
    for z in range(-3, 4):
        torso.set(-9, 20, z, "brass_gold")
        torso.set(9, 20, z, "brass_gold")

    # Center-front tunic split (x = -1..+1, y = 20..22) showing shorts underneath + brass trim edges
    torso.fill_box(-1, 20, 4, 1, 21, 4, "slate_charcoal")
    torso.set(0, 22, 4, "slime_teal_dark")
    for y in range(21, 24):
        torso.set_sym(2, y, 4, "brass_gold")

    # 3. Waist Belt + Raised 3D Brass Buckle + Right-Hip Leather Pouch (y = 24..26)
    torso.fill_chamfer_box(-8, 8, 24, 26, -4, 4, "walnut_timber", bevel_xz=True)
    for x in range(-7, 8):
        torso.set(x, 25, 4, "oak_mid")
        torso.set(x, 25, -4, "oak_mid")
    for z in range(-3, 4):
        torso.set(-8, 25, z, "oak_mid")
        torso.set(8, 25, z, "oak_mid")

    # Raised 3D Burnished Gold Belt Buckle (clean open frame around leather strap)
    torso.fill_box(-2, 23, 5, 2, 26, 5, "brass_gold")
    torso.fill_box(-1, 24, 5, 1, 25, 5, "walnut_timber")
    torso.set(-2, 24, 6, "brass_gold")
    torso.set(-2, 25, 6, "brass_gold")
    torso.set(2, 24, 6, "brass_gold")
    torso.set(2, 25, 6, "brass_gold")
    torso.fill_box(-1, 26, 5, 1, 26, 5, "bakery_amber")
    torso.set(-1, 24, 5, "brass_gold")  # subtle single prong on left inside frame

    # Right-hip brown leather pouch (-X side: clearly readable 3D pouch with flap, highlight & brass stud)
    torso.fill_box(-10, 19, -2, -8, 24, 2, "oak_mid")
    torso.fill_box(-10, 19, -1, -10, 20, 1, "oak_light")  # rounded bottom highlight
    torso.fill_box(-10, 22, -2, -9, 24, 2, "walnut_timber")  # overhanging leather flap
    torso.set(-10, 21, 0, "brass_gold")
    torso.set(-10, 22, 0, "brass_gold")
    torso.set(-10, 21, 1, "brass_gold")

    # 4. Upper chest wind-teal adventurer tunic vest (y = 27..36) + cream linen shirt front
    for y in range(27, 36):
        hw = 8 if 30 <= y <= 34 else 7
        torso.fill_chamfer_box(-hw, hw, y, y, -4, 4, "slime_teal", bevel_xz=True)

    # Vertical chest pleats & fabric shading
    for y in range(27, 34):
        for px in (-5, 5):
            torso.set(px, y, 4, "slime_teal_dark")
            torso.set(px, y, -4, "slime_teal_dark")
        torso.set_sym(3, y, 4, "wind_cyan_bright")
        torso.set_sym(2, y, 4, "brass_gold" if y <= 30 else "slime_teal")

    # Cream linen collared shirt visible in front V-neck (y = 30..38)
    for y in range(30, 38):
        w_v = 1 if y <= 32 else (2 if y <= 35 else 3)
        torso.fill_box(-w_v, y, 4, w_v, y, 4, "plaster_cream")
    torso.fill_box(-2, 36, -3, 2, 38, 3, "plaster_cream")
    torso.fill_box(-1, 36, 4, 1, 37, 4, "ivory_bone")
    # Turned shirt collar flaps
    torso.set_sym(3, 36, 4, "ivory_bone")
    torso.set_sym(3, 37, 3, "ivory_bone")
    torso.set_sym(2, 35, 4, "plaster_warm")

    # 5. Diagonal Brown Leather Cross-Strap (continuous front, shoulder ridge & back!)
    front_strap = [
        (-6, 35), (-5, 34), (-4, 33), (-3, 32), (-2, 31),
        (-1, 30), (0, 29), (1, 28), (2, 28), (3, 27), (4, 27), (5, 26), (6, 26),
    ]
    for sx, sy in front_strap:
        torso.fill_box(sx, sy, 4, sx + 1, sy + 1, 5, "walnut_timber")
        torso.set(sx, sy + 1, 5, "oak_mid")
    torso.fill_box(-2, 31, 5, -1, 32, 5, "brass_gold")

    # Back cross-strap running continuously from right shoulder (-6, 36) down to left belt (+6, 26)
    for sx, sy in front_strap:
        torso.fill_box(sx, sy, -5, sx + 1, sy + 1, -4, "walnut_timber")
        torso.set(sx, sy + 1, -5, "oak_mid")
    # Shoulder strap bridge across top of right shoulder (-6..-4, y=36..37)
    torso.fill_box(-6, 36, -4, -4, 37, 4, "walnut_timber")
    torso.fill_box(-6, 37, -2, -5, 37, 2, "oak_mid")

    # 6. Signature Wind-Teal Layered Shoulder Scarf / Capelet (front cowl + arched V-capelet letting back strap stay connected)
    torso.fill_chamfer_box(-9, 9, 35, 36, -5, 4, "slime_teal", bevel_xz=True)
    # Keep front V-shirt peeking at top center
    torso.fill_box(-2, 35, 4, 2, 37, 4, "plaster_cream")
    torso.fill_box(-1, 34, 4, 1, 34, 4, "ivory_bone")
    # Re-expose diagonal leather strap over right shoulder (-6..-4) cleanly above scarf shoulder wrap
    torso.fill_box(-6, 36, -4, -4, 37, 4, "walnut_timber")
    torso.fill_box(-6, 37, -2, -5, 37, 2, "oak_mid")
    # Plush layered wind-teal neck scarf cowl across front & sides (y = 33..37, z = +4..+5)
    for x in range(-6, 7):
        dy = 34 if abs(x) <= 2 else 35
        torso.set(x, dy, 5, "wind_cyan_bright" if abs(x) <= 3 else "slime_teal")
        torso.set(x, dy - 1, 5, "slime_teal_dark")
        if abs(x) >= 3:
            torso.set(x, 36, 4, "wind_cyan_bright")
    # Scarf cowl collar ring flanking neck (clear of head rotation)
    for x in range(-5, 6):
        if abs(x) >= 2:
            torso.set(x, 37, 3, "slime_teal")
            torso.set(x, 37, -3, "slime_teal_dark")
    torso.fill_box(-5, 36, -4, 5, 37, -3, "slime_teal")

    # Layered back V-capelet draping cleanly at z = -5..-6, tapering smoothly into mid-back so diagonal strap stays continuous!
    for y in range(32, 37):
        hw = 8 if y >= 35 else (6 if y == 34 else (4 if y == 33 else 2))
        col = "wind_cyan_bright" if y == 36 else ("slime_teal" if y >= 33 else "slime_teal_dark")
        torso.fill_box(-hw, y, -5, hw, y, -5, col)
        if y >= 33:
            torso.fill_box(-max(1, hw - 1), y, -6, max(1, hw - 1), y, -6, "slime_teal" if y >= 34 else "slime_teal_dark")
    # Re-stamp visible diagonal strap emerging cleanly from right shoulder beneath/beside capelet
    for sx, sy in front_strap:
        if sy <= 33 or sx <= -4:
            torso.fill_box(sx, sy, -5, sx + 1, sy + 1, -4, "walnut_timber")
            torso.set(sx, sy + 1, -5, "oak_mid")
    torso.fill_box(-2, 37, -2, 2, 38, 2, "plaster_cream")


def _sculpt_arms_02m(
    upper_l: VoxelPart,
    lower_l: VoxelPart,
    upper_r: VoxelPart,
    lower_r: VoxelPart,
) -> None:
    """Sculpt 0.02m rolled-sleeve arms, spherical shoulder/elbow plugs, leather cuffs & articulated hands."""
    ax = 11.0
    upper_l.add_plug_sphere(ax, 35.0, 0.0, 2.35, "slime_teal")
    upper_l.add_plug_sphere(ax, 27.0, 0.0, 1.95, "plaster_cream")

    # Rounded shoulder teal cap trim (y = 34..36) without square outer corner
    upper_l.fill_chamfer_box(9, 13, 34, 35, -2, 2, "slime_teal", bevel_xz=True)
    upper_l.fill_chamfer_box(9, 12, 36, 36, -1, 1, "wind_cyan_bright", bevel_xz=True)
    upper_l.fill_box(10, 35, -1, 12, 35, 1, "wind_cyan_bright")

    upper_l.fill_chamfer_box(10, 13, 30, 33, -2, 2, "plaster_cream", bevel_xz=True)
    upper_l.fill_box(10, 31, -1, 12, 33, 1, "ivory_bone")
    # Rolled sleeve cuff at elbow (y = 27..29)
    upper_l.fill_chamfer_box(9, 13, 27, 29, -2, 2, "plaster_cream", bevel_xz=True)
    upper_l.fill_box(10, 27, -2, 13, 27, 2, "plaster_warm")
    upper_l.fill_box(10, 29, -2, 13, 29, 2, "ivory_bone")

    # Lower arm: elbow plug + bare forearm (y=23..27) + rolled wrist trim (y=22) + articulated hand (y=19..21)
    lower_l.add_plug_sphere(ax, 27.0, 0.0, 1.95, "skin_warm")
    lower_l.fill_chamfer_box(10, 12, 23, 27, -1, 1, "skin_warm", bevel_xz=False)
    lower_l.fill_box(10, 24, 1, 12, 26, 1, "skin_base")

    # Wrist band (y = 22)
    lower_l.fill_box(10, 22, -1, 12, 22, 1, "plaster_warm")
    lower_l.set(12, 22, 1, "ivory_bone")

    # Sculpted hand & forward thumb (y = 19..21)
    lower_l.fill_box(10, 19, -1, 12, 21, 1, "skin_warm")
    lower_l.fill_box(11, 20, -1, 12, 21, 1, "skin_base")
    lower_l.set(10, 20, 2, "skin_base")
    lower_l.set(10, 21, 2, "skin_warm")
    lower_l.set(11, 19, 1, "skin_shadow")

    upper_r.mirror_part_from(upper_l)
    lower_r.mirror_part_from(lower_l)


def _sculpt_sword_02m(sw: VoxelPart) -> None:
    """Sculpt crisp 0.02m wind-crest short sword on Part_weapon_r (-X right hand) without lateral X zigzag."""
    # Pivot (-12.0, 19.0, 2.0) -> (-0.24, 0.38, 0.04)m
    sw.fill_box(-13, 18, -1, -12, 19, 0, "brass_gold")
    sw.fill_box(-13, 19, 0, -12, 20, 3, "slime_teal_dark")
    sw.set(-12, 20, 1, "slime_teal")
    sw.set(-13, 20, 2, "slime_teal")

    # Sculpted winged brass-gold crossguard with wind-cyan crest gem
    sw.fill_box(-16, 19, 3, -9, 21, 4, "brass_gold")
    sw.set(-16, 21, 4, "bakery_amber")
    sw.set(-9, 21, 4, "bakery_amber")
    sw.fill_box(-13, 20, 3, -12, 21, 5, "wind_cyan_bright")

    # Crisp double-edged metallic blade in X = -13..-12 (high contrast steel_dark spine + steel_mid fuller + silver_steel_hi edge)
    for step in range(15):
        z = 5 + step
        y_lo = 20 + int(round(step * 0.65))
        if step < 12:
            sw.set(-13, y_lo, z, "steel_dark")
            sw.set(-12, y_lo, z, "steel_mid" if step < 10 else "silver_steel_hi")
            sw.set(-13, y_lo + 1, z, "steel_mid")
            sw.set(-12, y_lo + 1, z, "silver_steel_hi")
        else:
            sw.set(-13, y_lo, z, "steel_mid")
            sw.set(-12, y_lo, z, "silver_steel_hi")
    # Wind-crest rune accent at base of blade
    sw.set(-12, 21, 6, "wind_cyan_bright")
    sw.set(-12, 22, 7, "slime_teal")


def _sculpt_head_and_faces_02m(
    head: VoxelPart,
    face_parts: dict[str, VoxelPart],
) -> None:
    """Sculpt 0.02m ~30x28x26 chibi head, lush multi-layered wind-swept hair, and 4 flush face layers."""
    # 1. Neck & spherical socket plug (y = 37..40)
    head.fill_chamfer_box(-3, 3, 38, 41, -3, 3, "skin_shadow", bevel_xz=True)
    head.add_plug_sphere(0.0, 37.5, 0.0, 3.3, "skin_shadow")

    # 2. Smooth rounded chibi skull dome (y = 41..68 -> 28 vox tall, half_w=14 -> 29w, z=[-13..+12] -> 26d)
    head.fill_ellipsoid(0.0, 54.5, -0.5, 14.4, 14.2, 12.8, "skin_warm", y_min_clip=41, y_max_clip=68)

    # Contoured chin-to-cheek front profile
    head.carve_box(-14, 41, -13, 14, 43, 12)
    head.fill_chamfer_box(-6, 6, 41, 41, -4, 8, "skin_shadow", bevel_xz=True)
    head.fill_box(-4, 41, -2, 4, 41, 8, "skin_warm")
    head.fill_chamfer_box(-10, 10, 42, 42, -7, 10, "skin_warm", bevel_xz=True)
    head.fill_chamfer_box(-12, 12, 43, 43, -9, 11, "skin_warm", bevel_xz=True)

    # Plump cheeks around facial zone (y = 43..59) ensuring z=+12 at x=+/-11 blends flush with face mask
    for y in range(43, 60):
        head.fill_chamfer_box(-14, 14, y, y, -11, 10, "skin_warm", bevel_xz=True)
        head.fill_chamfer_box(-11, 11, y, y, -10, 12, "skin_warm", bevel_xz=True)
        head.fill_box(-9, y, -12, 9, y, 10, "skin_warm")

    # Recess upper forehead (y >= 60) behind layered bangs
    for y in range(60, 69):
        head.carve_box(-14, y, 10, 14, y, 13)
        if y <= 65:
            head.fill_box(-11, y, 8, 11, y, 10, "skin_warm")

    # 3. Layered Sculpted Chestnut Hair (`chestnut_dark` / `chestnut_mid` / `chestnut_bright`)
    # 3a. Fluffy rounded rear & crown hair dome wrapping temples seamlessly
    head.fill_ellipsoid(0.0, 57.0, -3.5, 15.6, 14.2, 11.4, "chestnut_dark", y_min_clip=42, y_max_clip=70)
    head.fill_ellipsoid(0.0, 58.0, -2.5, 15.2, 13.2, 10.6, "chestnut_mid", y_min_clip=45, y_max_clip=70)
    head.fill_ellipsoid(0.0, 64.8, -0.8, 15.6, 6.8, 13.2, "chestnut_mid", y_min_clip=60, y_max_clip=71)

    # Clear lower ear/jaw cavity ONLY around ear placement (y = 44..54, z = -2..+2)
    head.carve_box(-17, 43, -2, -13, 54, 2)
    head.carve_box(13, 43, -2, 17, 54, 2)

    # Cute rounded ears at x = +/-15..16, y = 46..52
    for ey in range(46, 53):
        for ez in (-2, -1, 0):
            col = "skin_shadow" if (ey == 46 or (ez == 0 and 47 <= ey <= 50)) else "skin_warm"
            head.set_sym(15, ey, ez, col)
        if 47 <= ey <= 51:
            head.set_sym(16, ey, -1, "skin_warm")

    # 3b. Lush full temple hair & cheek-framing forward side locks (eliminates flat side skin rectangle!)
    for side in (-1, 1):
        # Full side temple hair wrapping z = -2..+10 down to y = 50 (above & around ear)
        head.fill_box(side * 13, 52, -2, side * 15, 65, 6, "chestnut_mid")
        head.fill_box(side * 12, 52, 6, side * 14, 65, 10, "chestnut_mid")
        head.fill_box(side * 14, 54, 2, side * 15, 63, 7, "chestnut_bright")
        # Forward cheek-framing layered sideburns curving across cheekbone (z = +4..+10, y = 44..54)
        head.fill_box(side * 14, 49, 2, side * 15, 53, 5, "chestnut_mid")
        head.fill_box(side * 13, 47, 4, side * 14, 53, 8, "chestnut_mid")
        head.draw_line_6conn((side * 13.5, 58.0, 8.0), (side * 13.0, 45.5, 7.2), "chestnut_mid", radius=1.45)
        head.draw_line_6conn((side * 13.0, 45.5, 7.2), (side * 11.8, 43.0, 8.5), "chestnut_bright", radius=0.75)
        # Tapered inner cheekbone wisp (z = +8..+10, y = 47..55)
        head.draw_line_6conn((side * 12.2, 59.0, 10.0), (side * 11.8, 48.0, 9.8), "chestnut_mid", radius=1.0)
        # Lush hair behind ear connecting smoothly into back hair dome (z = -10..-1, y = 43..55)
        head.fill_box(side * 12, 45, -10, side * 15, 55, -2, "chestnut_dark")
        head.fill_box(side * 13, 46, -8, side * 15, 54, -2, "chestnut_mid")
        head.draw_line_6conn((side * 14.0, 56.0, -2.5), (side * 15.2, 46.0, -4.0), "chestnut_mid", radius=1.45)

    # Restore clean cute ears peeking cleanly out from layered side hair
    head.carve_box(-17, 45, -2, -14, 52, 1)
    head.carve_box(14, 45, -2, 17, 52, 1)
    for ey in range(46, 52):
        for ez in (-2, -1, 0):
            col = "skin_shadow" if (ey == 46 or (ez == 0 and 47 <= ey <= 50)) else "skin_warm"
            head.set_sym(15, ey, ez, col)
        if 47 <= ey <= 50:
            head.set_sym(16, ey, -1, "skin_warm")

    # 3c. Soft arched multi-layered bangs (arching cleanly above brows at y>=60 while locks sweep between/outside!)
    # Sculpt arched brow-window forehead band (y=60..70)
    for x in range(-11, 12):
        # Arch slightly higher directly above left/right brow zones (|x| in 3..8) so Surprised brows at y=58 never clip
        y_bot = 61 if (3 <= abs(x) <= 8) else 60
        head.fill_box(x, y_bot, 9, x, 68, 12, "chestnut_mid")
        head.set(x, y_bot - 1, 11, "chestnut_dark")
    head.fill_box(-9, 64, 12, 9, 69, 13, "chestnut_mid")

    # Swept layered bang locks (central lock, mid-temple curves, outer cheek sweeps)
    bang_locks = [
        # Center swept lock dipping smoothly between eyes (x = -1..+1)
        ((-1.2, 66.0, 13.0), (0.0, 57.5, 13.0), 1.2, "chestnut_mid"),
        ((0.0, 57.5, 13.0), (0.8, 55.2, 13.0), 0.5, "chestnut_bright"),
        # Inner-left / inner-right bangs (clear of brows)
        ((-2.8, 65.0, 13.0), (-2.2, 59.0, 13.0), 0.9, "chestnut_mid"),
        ((2.8, 65.0, 13.0), (2.2, 59.5, 13.0), 0.9, "chestnut_mid"),
        # Outer brow-framing side bangs sweeping out to x = +/-10..12
        ((-8.5, 64.0, 12.5), (-11.0, 55.5, 12.0), 1.3, "chestnut_mid"),
        ((-11.0, 55.5, 12.0), (-11.8, 51.0, 10.5), 0.7, "chestnut_bright"),
        ((8.5, 64.0, 12.5), (11.0, 55.5, 12.0), 1.3, "chestnut_mid"),
        ((11.0, 55.5, 12.0), (11.8, 51.0, 10.5), 0.7, "chestnut_bright"),
    ]
    for p0, p1, rad, col in bang_locks:
        head.draw_line_6conn(p0, p1, col, radius=rad)

    # Crown specular highlight halo (`chestnut_bright`)
    for x in range(-10, 11):
        for z in (6, 7, 8, 9):
            if head.has(x, 66, z):
                head.set(x, 66, z, "chestnut_bright")
        if abs(x) <= 8:
            head.set(x, 67, 4, "chestnut_bright")
            head.set(x, 67, 5, "chestnut_bright")

    # 3d. Lush curved feathered wing locks & cohesive fluffy layered back short hair (zero bare nape gaps!)
    # Cohesive rear nape bob shell filling lower rear skull seamlessly (y = 42..56, z = -14..-9)
    head.fill_ellipsoid(0.0, 49.0, -10.5, 14.6, 7.2, 4.4, "chestnut_dark", y_min_clip=42, y_max_clip=56)
    head.fill_ellipsoid(0.0, 50.0, -11.2, 13.6, 6.4, 3.8, "chestnut_mid", y_min_clip=43, y_max_clip=56)

    wing_tufts = [
        # Upper outer curved locks (arching out then softening down!)
        ((-12.0, 62.0, 0.0), (-16.8, 63.2, -1.5), 1.9, "chestnut_mid"),
        ((-16.8, 63.2, -1.5), (-18.6, 61.5, -2.5), 0.9, "chestnut_bright"),
        ((12.0, 62.0, 0.0), (16.8, 63.2, -1.5), 1.9, "chestnut_mid"),
        ((16.8, 63.2, -1.5), (18.6, 61.5, -2.5), 0.9, "chestnut_bright"),
        # Mid outer curved locks flaring around ear-level then dipping slightly
        ((-12.5, 56.5, -2.5), (-17.2, 56.8, -3.5), 1.7, "chestnut_mid"),
        ((-17.2, 56.8, -3.5), (-18.5, 55.0, -4.5), 0.8, "chestnut_dark"),
        ((12.5, 56.5, -2.5), (17.2, 56.8, -3.5), 1.7, "chestnut_mid"),
        ((17.2, 56.8, -3.5), (18.5, 55.0, -4.5), 0.8, "chestnut_dark"),
        # Layered sculpted back hair curls flaring smoothly outward at nape (blended into cohesive nape shell!)
        ((-8.0, 55.0, -11.0), (-12.5, 43.0, -13.5), 2.3, "chestnut_dark"),
        ((-3.5, 55.0, -11.8), (-4.5, 41.5, -14.8), 2.4, "chestnut_mid"),
        ((0.0, 54.0, -12.2), (0.0, 41.5, -15.2), 2.4, "chestnut_mid"),
        ((3.5, 55.0, -11.8), (4.5, 41.5, -14.8), 2.4, "chestnut_mid"),
        ((8.0, 55.0, -11.0), (12.5, 43.0, -13.5), 2.3, "chestnut_dark"),
        # Outward flipped nape tips matching aren_3view_concept.png Back silhouette
        ((-10.5, 44.5, -12.5), (-14.0, 42.5, -13.0), 1.4, "chestnut_bright"),
        ((10.5, 44.5, -12.5), (14.0, 42.5, -13.0), 1.4, "chestnut_bright"),
        # Upper back layered curls
        ((-4.5, 64.0, -9.5), (-7.8, 58.0, -15.5), 2.1, "chestnut_mid"),
        ((4.5, 64.0, -9.5), (7.8, 58.0, -15.5), 2.1, "chestnut_mid"),
        ((0.0, 66.0, -9.0), (0.0, 61.5, -16.0), 2.3, "chestnut_bright"),
    ]
    for p0, p1, rad, col in wing_tufts:
        head.draw_line_6conn(p0, p1, col, radius=rad)

    # 3e. Signature gracefully curved crescent ahoge (cowlick) reaching y = 77 -> total height = 78 vox = 1.56m!
    head.fill_ellipsoid(0.0, 69.5, -0.5, 8.2, 2.6, 7.0, "chestnut_mid", y_min_clip=68, y_max_clip=71)
    head.draw_line_6conn((0.0, 70.5, 0.5), (-0.8, 74.2, 0.5), "chestnut_mid", radius=1.35)
    head.draw_line_6conn((-0.8, 74.2, 0.5), (-2.8, 76.5, 0.5), "chestnut_bright", radius=0.85)
    head.draw_line_6conn((-2.8, 76.5, 0.5), (-5.0, 77.0, 0.5), "chestnut_bright", radius=0.0)
    head.set(-5, 76, 0, "chestnut_bright")

    # 4. Carve clean flush facial mask recess on Part_head (`[-10..+10] x [42..59] x [12..14]`)
    head.fill_box(FACE_X0, FACE_Y0, FACE_Z - 1, FACE_X1, FACE_Y1, FACE_Z - 1, "skin_warm")
    head.carve_box(FACE_X0, FACE_Y0, FACE_Z, FACE_X1, FACE_Y1, FACE_Z + 3)

    # 5. Build the 4 swappable expression face plates filling the EXACT same flush slot
    def init_face_canvas(fp: VoxelPart, *, show_nose_hi: bool = True) -> None:
        fp.fill_box(FACE_X0, FACE_Y0, FACE_Z, FACE_X1, FACE_Y1, FACE_Z, "skin_warm")
        if show_nose_hi:
            fp.set(0, 46, FACE_Z, "skin_base")
        fp.fill_box(-2, 42, FACE_Z, 2, 42, FACE_Z, "skin_shadow")

    def stamp_blush(fp: VoxelPart, extra: bool = False) -> None:
        for sx in (7, 8, 9):
            fp.set_sym(sx, 46, FACE_Z, "cheek_blush")
            if extra or sx in (8, 9):
                fp.set_sym(sx, 47, FACE_Z, "cheek_blush")
        if extra:
            fp.set_sym(6, 46, FACE_Z, "cheek_blush")
            fp.set_sym(7, 45, FACE_Z, "cheek_blush")

    def stamp_open_eye(fp: VoxelPart, *, tall_surprised: bool = False, angry_hooded: bool = False) -> None:
        # 7-col x 8-row glossy round anime eyes (wider 5-col iris + curved upper lash + crisp outer sclera)
        # Inner col u=0 at x=+/-3, outer col u=6 at x=+/-9
        for side in (-1, 1):
            for u in range(7):
                vx = side * (3 + u)
                top_y = 55 if tall_surprised else (52 if angry_hooded else 54)
                if not angry_hooded:
                    if u in (1, 2, 3, 4, 5):
                        fp.set(vx, top_y, FACE_Z, "roast_ink")
                    elif u == 6:
                        fp.set(vx, top_y - 1, FACE_Z, "roast_ink")
                else:
                    fp.set(vx, top_y, FACE_Z, "roast_ink")

                y_lo = 47
                y_hi = top_y - 1
                for vy in range(y_lo, y_hi + 1):
                    # Outer col u=6: clean white sclera on mid rows (48..52) + curved upper lash at top
                    if u == 6:
                        if y_lo + 1 <= vy <= y_hi - 1:
                            fp.set(vx, vy, FACE_Z, "ivory_bone")
                        elif vy == y_hi:
                            fp.set(vx, vy, FACE_Z, "roast_ink")
                        continue
                    # Inner col u=0: soft sclera highlight on mid rows (48..51) + dark lash corner at top
                    if u == 0:
                        if vy == y_hi:
                            fp.set(vx, vy, FACE_Z, "roast_ink")
                        elif y_lo + 1 <= vy <= y_hi - 1:
                            fp.set(vx, vy, FACE_Z, "ivory_bone")
                        continue

                    # Rich circular 5-col iris (u in 1..5)
                    if vy == y_lo:
                        if u in (2, 3, 4):
                            fp.set(vx, vy, FACE_Z, "chestnut_dark")
                    elif vy == y_lo + 1:
                        fp.set(vx, vy, FACE_Z, "brass_gold" if u in (2, 3, 4) else "chestnut_mid")
                    elif vy == y_lo + 2:
                        fp.set(vx, vy, FACE_Z, "brass_gold" if u in (2, 3, 4) else "bakery_amber")
                    elif vy == y_lo + 3:
                        if u == 3:
                            fp.set(vx, vy, FACE_Z, "roast_ink")
                        elif u in (2, 4):
                            fp.set(vx, vy, FACE_Z, "chestnut_dark")
                        else:
                            fp.set(vx, vy, FACE_Z, "bakery_amber")
                    elif vy == y_lo + 4:
                        if u in (2, 3, 4):
                            fp.set(vx, vy, FACE_Z, "roast_ink")
                        else:
                            fp.set(vx, vy, FACE_Z, "chestnut_dark")
                    else:
                        fp.set(vx, vy, FACE_Z, "chestnut_dark")

            # Specular catchlights in VIEWER space (-X = top-left, +X = bottom-right)
            if side < 0:
                fp.fill_box(-7, top_y - 3, FACE_Z, -6, top_y - 2, FACE_Z, "ivory_bone")
                fp.set(-5, 49, FACE_Z, "ivory_bone")
            else:
                fp.fill_box(4, top_y - 3, FACE_Z, 5, top_y - 2, FACE_Z, "ivory_bone")
                fp.set(7, 49, FACE_Z, "ivory_bone")

    # 5a. Normal
    f_norm = face_parts["Part_face_normal"]
    init_face_canvas(f_norm)
    stamp_open_eye(f_norm)
    stamp_blush(f_norm, extra=False)
    for bx in (4, 5, 6):
        f_norm.set_sym(bx, 57, FACE_Z, "chestnut_dark")
    f_norm.set_sym(7, 56, FACE_Z, "chestnut_dark")
    f_norm.fill_box(-1, 44, FACE_Z, 1, 44, FACE_Z, "umber_shadow")
    f_norm.set_sym(2, 45, FACE_Z, "skin_shadow")

    # 5b. Happy (^_^ squinting cheerful eyes + rounded smooth open smile + extra blush)
    f_hap = face_parts["Part_face_happy"]
    init_face_canvas(f_hap, show_nose_hi=False)
    stamp_blush(f_hap, extra=True)
    for bx in (4, 5, 6):
        f_hap.set_sym(bx, 58, FACE_Z, "chestnut_dark")
    f_hap.set_sym(7, 57, FACE_Z, "chestnut_dark")
    for hx, hy in ((4, 51), (5, 52), (6, 52), (7, 52), (8, 51), (9, 50)):
        f_hap.set_sym(hx, hy, FACE_Z, "roast_ink")
    for hx in (5, 6, 7):
        f_hap.set_sym(hx, 51, FACE_Z, "umber_shadow")
    # Smooth rounded open beaming smile (clean corners without isolated brown dots!)
    f_hap.fill_box(-2, 44, FACE_Z, 2, 44, FACE_Z, "ivory_bone")
    f_hap.fill_box(-2, 43, FACE_Z, 2, 43, FACE_Z, "terracotta_bright")
    f_hap.set_sym(2, 43, FACE_Z, "cheek_blush")
    f_hap.fill_box(-1, 42, FACE_Z, 1, 42, FACE_Z, "cheek_blush")

    # 5c. Surprised (extra wide sparkling eyes + crisp arched brows at y=57..58 clear of bangs + O mouth)
    f_sur = face_parts["Part_face_surprised"]
    init_face_canvas(f_sur)
    stamp_open_eye(f_sur, tall_surprised=True)
    stamp_blush(f_sur, extra=False)
    for bx in (4, 5, 6):
        f_sur.set_sym(bx, 58, FACE_Z, "chestnut_dark")
    f_sur.set_sym(7, 57, FACE_Z, "chestnut_dark")
    f_sur.set_sym(3, 57, FACE_Z, "chestnut_dark")
    f_sur.set(-5, 48, FACE_Z, "ivory_bone")
    f_sur.set(7, 48, FACE_Z, "ivory_bone")
    f_sur.fill_box(-1, 43, FACE_Z, 1, 45, FACE_Z, "umber_shadow")
    f_sur.set(0, 44, FACE_Z, "terracotta_bright")

    # 5d. Angry (sharp diagonal V-furrowed brows + fierce V-angled open eyes + clean forehead + determined frown)
    f_ang = face_parts["Part_face_angry"]
    init_face_canvas(f_ang)
    stamp_blush(f_ang, extra=False)
    # Custom fierce V-angled eye contour (tall outer y=54 sloping down toward inner nose corner y=51)
    angry_top_by_u = {0: 51, 1: 51, 2: 52, 3: 52, 4: 53, 5: 54, 6: 54}
    for side in (-1, 1):
        for u in range(7):
            vx = side * (3 + u)
            top_y = angry_top_by_u[u]
            f_ang.set(vx, top_y, FACE_Z, "roast_ink")
            y_lo = 47
            y_hi = top_y - 1
            for vy in range(y_lo, y_hi + 1):
                if u == 6:
                    if vy >= y_lo + 1:
                        f_ang.set(vx, vy, FACE_Z, "ivory_bone")
                    continue
                if u == 0:
                    if y_lo + 1 <= vy <= y_hi:
                        f_ang.set(vx, vy, FACE_Z, "ivory_bone")
                    continue
                # Sharp iris inside sloped eye
                if vy == y_lo:
                    if u in (2, 3, 4):
                        f_ang.set(vx, vy, FACE_Z, "chestnut_dark")
                elif vy == y_lo + 1:
                    f_ang.set(vx, vy, FACE_Z, "brass_gold" if u in (2, 3, 4) else "chestnut_mid")
                elif vy == y_lo + 2:
                    f_ang.set(vx, vy, FACE_Z, "brass_gold" if u in (2, 3, 4) else "bakery_amber")
                elif vy == y_lo + 3:
                    if u == 3:
                        f_ang.set(vx, vy, FACE_Z, "roast_ink")
                    elif u in (2, 4):
                        f_ang.set(vx, vy, FACE_Z, "chestnut_dark")
                    else:
                        f_ang.set(vx, vy, FACE_Z, "bakery_amber")
                elif vy == y_lo + 4:
                    if u in (2, 3, 4):
                        f_ang.set(vx, vy, FACE_Z, "roast_ink")
                    else:
                        f_ang.set(vx, vy, FACE_Z, "chestnut_dark")
                else:
                    f_ang.set(vx, vy, FACE_Z, "chestnut_dark")
        # Crisp dual catchlights in VIEWER space strictly BELOW the sloped upper lash (no lash overwrite!)
        if side < 0:
            f_ang.set(-7, 50, FACE_Z, "ivory_bone")
            f_ang.set(-6, 50, FACE_Z, "ivory_bone")
            f_ang.set(-7, 49, FACE_Z, "ivory_bone")
            f_ang.set(-5, 48, FACE_Z, "ivory_bone")
        else:
            f_ang.set(4, 49, FACE_Z, "ivory_bone")
            f_ang.set(5, 50, FACE_Z, "ivory_bone")
            f_ang.set(5, 49, FACE_Z, "ivory_bone")
            f_ang.set(7, 48, FACE_Z, "ivory_bone")
    # Crisp 1px-sharp V-furrowed brows cleanly above the diagonal upper lash (zero stray center dot!)
    for bx, by in ((9, 57), (8, 57), (7, 56), (6, 55), (5, 54), (4, 54), (3, 53)):
        f_ang.set_sym(bx, by, FACE_Z, "chestnut_dark")
    f_ang.set_sym(3, 53, FACE_Z, "roast_ink")
    f_ang.set_sym(4, 53, FACE_Z, "roast_ink")
    # Firm downward frown
    f_ang.fill_box(-1, 45, FACE_Z, 1, 45, FACE_Z, "umber_shadow")
    f_ang.set_sym(2, 44, FACE_Z, "umber_shadow")


def _build_aren_02m_animations(char: ArenV02Character) -> list[dict[str, Any]]:
    """Build all 7 clean glTF node animations: idle, walk, run, attack, hit, jump, glide."""

    def q(rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> list[float]:
        return _quat_from_euler_xyz(rx, ry, rz)

    torso_base_y = char.parts["Part_torso"].pivot_vox[1] * char.voxel_size_m

    def t_off(dy: float = 0.0, dz: float = 0.0) -> list[float]:
        return [0.0, round(torso_base_y + dy, 6), round(dz, 6)]

    def make_anim(
        name: str,
        times: list[float],
        keyframes: dict[str, list[list[float]]],
        translation_keys: list[list[float]] | None = None,
    ) -> dict[str, Any]:
        tracks: list[dict[str, Any]] = []
        for pname, rots in keyframes.items():
            tracks.append({"part": pname, "path": "rotation", "times": times, "values": rots})
        if translation_keys is not None:
            tracks.append({"part": "Part_torso", "path": "translation", "times": times, "values": translation_keys})
        return {"name": name, "tracks": tracks}

    idle = make_anim(
        "idle",
        [0.0, 0.50, 1.00],
        {
            "Part_torso": [q(2, 0, 0), q(4, 0, 0), q(2, 0, 0)],
            "Part_head": [q(-2, 0, 0), q(1, 0, 0), q(-2, 0, 0)],
            "Part_upper_arm_l": [q(4, 0, 10), q(8, 0, 12), q(4, 0, 10)],
            "Part_lower_arm_l": [q(-16, 0, 0), q(-22, 0, 0), q(-16, 0, 0)],
            "Part_upper_arm_r": [q(-10, 0, -10), q(-6, 0, -12), q(-10, 0, -10)],
            "Part_lower_arm_r": [q(-26, 0, 0), q(-32, 0, 0), q(-26, 0, 0)],
            "Part_upper_leg_l": [q(-2, 0, 0), q(-2, 0, 0), q(-2, 0, 0)],
            "Part_lower_leg_l": [q(4, 0, 0), q(4, 0, 0), q(4, 0, 0)],
            "Part_upper_leg_r": [q(2, 0, 0), q(2, 0, 0), q(2, 0, 0)],
            "Part_lower_leg_r": [q(4, 0, 0), q(4, 0, 0), q(4, 0, 0)],
        },
        [t_off(0.0), t_off(0.012), t_off(0.0)],
    )

    walk = make_anim(
        "walk",
        [0.0, 0.25, 0.50, 0.75, 1.00],
        {
            "Part_torso": [q(6, -4, 0), q(7, 0, 0), q(6, 4, 0), q(7, 0, 0), q(6, -4, 0)],
            "Part_head": [q(-4, 4, 0), q(-4, 0, 0), q(-4, -4, 0), q(-4, 0, 0), q(-4, 4, 0)],
            "Part_upper_leg_l": [q(-30, 0, 0), q(0, 0, 0), q(26, 0, 0), q(-16, 0, 0), q(-30, 0, 0)],
            "Part_lower_leg_l": [q(16, 0, 0), q(8, 0, 0), q(22, 0, 0), q(52, 0, 0), q(16, 0, 0)],
            "Part_upper_leg_r": [q(26, 0, 0), q(-16, 0, 0), q(-30, 0, 0), q(0, 0, 0), q(26, 0, 0)],
            "Part_lower_leg_r": [q(22, 0, 0), q(52, 0, 0), q(16, 0, 0), q(8, 0, 0), q(22, 0, 0)],
            "Part_upper_arm_l": [q(26, 0, 10), q(0, 0, 10), q(-28, 0, 10), q(0, 0, 10), q(26, 0, 10)],
            "Part_lower_arm_l": [q(-22, 0, 0), q(-32, 0, 0), q(-46, 0, 0), q(-32, 0, 0), q(-22, 0, 0)],
            "Part_upper_arm_r": [q(-28, 0, -10), q(0, 0, -10), q(26, 0, -10), q(0, 0, -10), q(-28, 0, -10)],
            "Part_lower_arm_r": [q(-46, 0, 0), q(-32, 0, 0), q(-22, 0, 0), q(-32, 0, 0), q(-46, 0, 0)],
        },
        [t_off(-0.018), t_off(0.018), t_off(-0.018), t_off(0.018), t_off(-0.018)],
    )

    run = make_anim(
        "run",
        [0.0, 0.16, 0.32, 0.48, 0.64],
        {
            "Part_torso": [q(14, -7, 0), q(15, 0, 0), q(14, 7, 0), q(15, 0, 0), q(14, -7, 0)],
            "Part_head": [q(-10, 6, 0), q(-11, 0, 0), q(-10, -6, 0), q(-11, 0, 0), q(-10, 6, 0)],
            "Part_upper_leg_l": [q(-46, 0, 0), q(2, 0, 0), q(38, 0, 0), q(-26, 0, 0), q(-46, 0, 0)],
            "Part_lower_leg_l": [q(22, 0, 0), q(14, 0, 0), q(36, 0, 0), q(76, 0, 0), q(22, 0, 0)],
            "Part_upper_leg_r": [q(38, 0, 0), q(-26, 0, 0), q(-46, 0, 0), q(2, 0, 0), q(38, 0, 0)],
            "Part_lower_leg_r": [q(36, 0, 0), q(76, 0, 0), q(22, 0, 0), q(14, 0, 0), q(36, 0, 0)],
            "Part_upper_arm_l": [q(38, 0, 14), q(0, 0, 14), q(-44, 0, 14), q(0, 0, 14), q(38, 0, 14)],
            "Part_lower_arm_l": [q(-32, 0, 0), q(-46, 0, 0), q(-64, 0, 0), q(-46, 0, 0), q(-32, 0, 0)],
            "Part_upper_arm_r": [q(-44, 0, -14), q(0, 0, -14), q(38, 0, -14), q(0, 0, -14), q(-44, 0, -14)],
            "Part_lower_arm_r": [q(-64, 0, 0), q(-46, 0, 0), q(-32, 0, 0), q(-46, 0, 0), q(-64, 0, 0)],
        },
        [t_off(-0.028), t_off(0.026), t_off(-0.028), t_off(0.026), t_off(-0.028)],
    )

    attack = make_anim(
        "attack",
        [0.0, 0.22, 0.45, 0.85],
        {
            "Part_torso": [q(4, 0, 0), q(-8, -26, 0), q(20, 24, 0), q(4, 0, 0)],
            "Part_head": [q(0, 0, 0), q(4, 16, 0), q(-10, -14, 0), q(0, 0, 0)],
            "Part_upper_arm_r": [q(-15, 0, -12), q(-122, -18, -20), q(30, 22, -12), q(-15, 0, -12)],
            "Part_lower_arm_r": [q(-28, 0, 0), q(-46, 0, 0), q(-12, 0, 0), q(-28, 0, 0)],
            "Part_weapon_r": [q(0, 0, 0), q(-18, 0, 0), q(40, 0, 0), q(0, 0, 0)],
            "Part_upper_arm_l": [q(8, 0, 12), q(24, 0, 22), q(-26, 0, 16), q(8, 0, 12)],
            "Part_lower_arm_l": [q(-20, 0, 0), q(-44, 0, 0), q(-34, 0, 0), q(-20, 0, 0)],
            "Part_upper_leg_l": [q(-6, 0, 0), q(-14, 0, 0), q(-34, 0, 0), q(-6, 0, 0)],
            "Part_lower_leg_l": [q(12, 0, 0), q(24, 0, 0), q(46, 0, 0), q(12, 0, 0)],
            "Part_upper_leg_r": [q(6, 0, 0), q(16, 0, 0), q(26, 0, 0), q(6, 0, 0)],
            "Part_lower_leg_r": [q(10, 0, 0), q(18, 0, 0), q(22, 0, 0), q(10, 0, 0)],
        },
        [t_off(0.0, 0.0), t_off(-0.02, -0.04), t_off(-0.035, 0.12), t_off(0.0, 0.0)],
    )

    hit = make_anim(
        "hit",
        [0.0, 0.16, 0.55],
        {
            "Part_torso": [q(0, 0, 0), q(-20, 10, -8), q(0, 0, 0)],
            "Part_head": [q(0, 0, 0), q(-16, -8, 6), q(0, 0, 0)],
            "Part_upper_arm_l": [q(6, 0, 10), q(-34, 0, 32), q(6, 0, 10)],
            "Part_lower_arm_l": [q(-20, 0, 0), q(-52, 0, 0), q(-20, 0, 0)],
            "Part_upper_arm_r": [q(-8, 0, -10), q(28, 12, -38), q(-8, 0, -10)],
            "Part_lower_arm_r": [q(-24, 0, 0), q(-10, 0, -18), q(-24, 0, 0)],
            "Part_weapon_r": [q(0, 0, 0), q(26, 0, -28), q(0, 0, 0)],
        },
        [t_off(0.0, 0.0), t_off(-0.025, -0.07), t_off(0.0, 0.0)],
    )

    jump = make_anim(
        "jump",
        [0.0, 0.30, 0.65],
        {
            "Part_torso": [q(14, 0, 0), q(10, 0, -5), q(6, 0, 0)],
            "Part_head": [q(-10, 0, 0), q(-8, 0, 4), q(-5, 0, 0)],
            "Part_upper_leg_l": [q(-32, 0, 0), q(-74, 0, 0), q(-38, 0, 0)],
            "Part_lower_leg_l": [q(58, 0, 0), q(96, 0, 0), q(52, 0, 0)],
            "Part_upper_leg_r": [q(-26, 0, 0), q(24, 0, 0), q(10, 0, 0)],
            "Part_lower_leg_r": [q(50, 0, 0), q(46, 0, 0), q(30, 0, 0)],
            "Part_upper_arm_l": [q(20, 0, 14), q(-120, 0, 22), q(-72, 0, 18)],
            "Part_lower_arm_l": [q(-30, 0, 0), q(-24, 0, 0), q(-28, 0, 0)],
            "Part_upper_arm_r": [q(22, 0, -14), q(44, 0, -24), q(26, 0, -16)],
            "Part_lower_arm_r": [q(-28, 0, 0), q(-22, 0, 0), q(-24, 0, 0)],
        },
        [t_off(-0.05, 0.0), t_off(0.08, 0.0), t_off(0.02, 0.0)],
    )

    glide = make_anim(
        "glide",
        [0.0, 0.50, 1.00],
        {
            "Part_torso": [q(18, 0, 0), q(20, 0, 0), q(18, 0, 0)],
            "Part_head": [q(-13, 0, 0), q(-15, 0, 0), q(-13, 0, 0)],
            "Part_upper_arm_l": [q(-132, 0, 18), q(-134, 0, 20), q(-132, 0, 18)],
            "Part_lower_arm_l": [q(-24, 0, 0), q(-24, 0, 0), q(-24, 0, 0)],
            "Part_upper_arm_r": [q(-132, 0, -18), q(-134, 0, -20), q(-132, 0, -18)],
            "Part_lower_arm_r": [q(-24, 0, 0), q(-24, 0, 0), q(-24, 0, 0)],
            "Part_upper_leg_l": [q(22, 0, 0), q(30, 0, 0), q(22, 0, 0)],
            "Part_lower_leg_l": [q(36, 0, 0), q(48, 0, 0), q(36, 0, 0)],
            "Part_upper_leg_r": [q(30, 0, 0), q(22, 0, 0), q(30, 0, 0)],
            "Part_lower_leg_r": [q(48, 0, 0), q(36, 0, 0), q(48, 0, 0)],
        },
        [t_off(0.0, 0.0), t_off(0.01, 0.0), t_off(0.0, 0.0)],
    )

    return [idle, walk, run, attack, hit, jump, glide]


def build_aren_02m(pal: PaletteV5) -> ArenV02Character:
    char = ArenV02Character(pal)
    torso = char.add_part("Part_torso", None, (0.0, 19.0, 0.0), role="torso")
    head = char.add_part("Part_head", "Part_torso", (0.0, 38.0, 0.0), role="head")

    face_parts: dict[str, VoxelPart] = {}
    for fname, expr_name, def_vis in FACE_EXPR_PARTS:
        face_parts[fname] = char.add_part(
            fname,
            "Part_head",
            (0.0, 38.0, 0.0),
            role=f"face_{expr_name}",
            visible=def_vis,
        )

    upper_arm_l = char.add_part("Part_upper_arm_l", "Part_torso", (11.0, 35.0, 0.0), role="upper_arm_l")
    lower_arm_l = char.add_part(
        "Part_lower_arm_l",
        "Part_upper_arm_l",
        (11.0, 27.0, 0.0),
        role="lower_arm_l",
        tip_vox=(11.0, 19.0, 0.0),
    )
    upper_arm_r = char.add_part("Part_upper_arm_r", "Part_torso", (-11.0, 35.0, 0.0), role="upper_arm_r")
    lower_arm_r = char.add_part(
        "Part_lower_arm_r",
        "Part_upper_arm_r",
        (-11.0, 27.0, 0.0),
        role="lower_arm_r",
        tip_vox=(-11.0, 19.0, 0.0),
    )

    upper_leg_l = char.add_part("Part_upper_leg_l", "Part_torso", (6.0, 19.0, 0.0), role="upper_leg_l")
    lower_leg_l = char.add_part(
        "Part_lower_leg_l",
        "Part_upper_leg_l",
        (6.0, 10.0, 0.0),
        role="lower_leg_l",
        tip_vox=(6.0, 0.0, 0.0),
    )
    upper_leg_r = char.add_part("Part_upper_leg_r", "Part_torso", (-6.0, 19.0, 0.0), role="upper_leg_r")
    lower_leg_r = char.add_part(
        "Part_lower_leg_r",
        "Part_upper_leg_r",
        (-6.0, 10.0, 0.0),
        role="lower_leg_r",
        tip_vox=(-6.0, 0.0, 0.0),
    )

    weapon_r = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-12.0, 19.0, 2.0), role="weapon_r")

    _sculpt_legs_02m(upper_leg_l, lower_leg_l, upper_leg_r, lower_leg_r)
    _sculpt_torso_02m(torso)
    _sculpt_arms_02m(upper_arm_l, lower_arm_l, upper_arm_r, lower_arm_r)
    _sculpt_sword_02m(weapon_r)
    _sculpt_head_and_faces_02m(head, face_parts)

    char.animations = _build_aren_02m_animations(char)
    return char


def validate_aren_02m(char: ArenV02Character, meta: dict[str, Any]) -> None:
    if abs(float(meta["voxel_size_m"]) - 0.02) > 1e-6:
        raise RuntimeError(f"Expected voxel_size_m=0.02, got {meta['voxel_size_m']}")
    total_h_vox = int(meta["grid_dims"][1])
    if total_h_vox != 78:
        raise RuntimeError(f"Expected total height 78 voxels (1.56m), got {total_h_vox}")
    if int(meta["mesh_stats"]["out_of_palette"]) != 0:
        raise RuntimeError(f"out_of_palette={meta['mesh_stats']['out_of_palette']} != 0")
    if abs(float(meta["aabb_min"][1])) > 1e-4:
        raise RuntimeError(f"Not grounded at y=0: min_y={meta['aabb_min'][1]}")
    parts = meta["modular_rig"]["parts"]
    for req in REQUIRED_HUMANOID_PARTS:
        if req not in parts:
            raise RuntimeError(f"Missing required humanoid part '{req}'")
    for fn, _, _ in FACE_EXPR_PARTS:
        if fn not in parts:
            raise RuntimeError(f"Missing facial expression node '{fn}'")
    anims = meta.get("animations", [])
    if anims != REQUIRED_ANIMS_R24:
        raise RuntimeError(f"Expected animations {REQUIRED_ANIMS_R24}, got {anims}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Round 24 0.02m High-Detail Modular Rigged Aren.")
    parser.add_argument("--out-dir", type=str, default=str(DEFAULT_OUT_DIR))
    args = parser.parse_args()

    out_dir = Path(args.out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    pal = load_palette()

    t0 = time.perf_counter()
    char = build_aren_02m(pal)
    out_glb = out_dir / "voxel_aren_02m_rigged.glb"
    meta = char.export(out_glb, spec_dir=None)
    validate_aren_02m(char, meta)
    dt = time.perf_counter() - t0
    print(
        f"[AREN-0.02M] grid={meta['grid_dims']} | size_m={meta['size_m']} | voxels={meta['voxel_count']} "
        f"| tris={meta['mesh_stats']['triangles']} | oop={meta['mesh_stats']['out_of_palette']} "
        f"| anims={meta['animations']} | {dt:.2f}s -> {out_glb.relative_to(PROJECT_ROOT)}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
