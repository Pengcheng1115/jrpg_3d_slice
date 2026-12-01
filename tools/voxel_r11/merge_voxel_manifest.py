#!/usr/bin/env python3
"""Merge Round 11, Round 12, Round 13 & Round 14 voxel architecture, prop, and interior metadata into voxel_manifest.json.

Scans:
  - godot_project/assets/voxel_r11/buildings/*.meta.json
  - godot_project/assets/voxel_r11/props/*.meta.json
  - godot_project/assets/voxel_r11/interiors/*.meta.json

Preserves build_time_s from existing voxel_manifest.json when absent in .meta.json,
computes max_srgb strictly against tools/voxel_r11/palette_v5.json, preserves all
custom placement/collision/animation anchors (e.g. fire_local_pos), and writes:
  godot_project/assets/voxel_r11/voxel_manifest.json

Usage:
    python tools/voxel_r11/merge_voxel_manifest.py
    python tools/voxel_r11/merge_voxel_manifest.py --expected-count 55
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
VOXEL_ROOT = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11"
MANIFEST_PATH = VOXEL_ROOT / "voxel_manifest.json"
PALETTE_PATH = TOOLS_DIR / "palette_v5.json"

CORE_META_KEYS_SKIP = {
    "id",
    "glb_file",
    "voxel_size_m",
    "grid_dims",
    "voxel_count",
    "quad_count",
    "used_palette_indices",
    "mesh_stats",
    "aabb_min",
    "aabb_max",
    "size_m",
    "category",
    "display_name",
    "glb_path",
    "meta_path",
    "max_srgb",
    "build_time_s",
}

EXPECTED_BUILDING_IDS = [
    "windmill_tower_vox",
    "windmill_blades_vox",
    "bakery_vox",
    "west_house_vox",
    "bg_cottage_vox",
    "north_gate_vox",
    "fountain_vox",
    "tavern_inn_vox",
    "blacksmith_forge_vox",
    "mayor_manor_vox",
    "herbalist_shop_vox",
    "south_gate_vox",
    "city_wall_seg_vox",
    "corner_watchtower_vox",
    "clock_tower_vox",
    "windbell_chapel_vox",
    "guild_hall_vox",
    "garrison_barracks_vox",
    "granary_mill_vox",
    "townhouse_tall_vox",
    "grand_cathedral_vox",
    "windbell_monument_vox",
    "knights_library_hq_vox",
    "alchemy_observatory_vox",
]

EXPECTED_PROP_IDS = [
    "oak_tree_vox",
    "pine_tree_vox",
    "street_lamp_vox",
    "bench_vox",
    "bakery_sign_vox",
    "barrel_flowers_vox",
    "stone_balustrade_vox",
    "wood_fence_vox",
    "plaza_paver_tile_vox",
    "grass_patch_vox",
    "market_stall_blue_vox",
    "market_stall_amber_vox",
    "merchant_wagon_vox",
    "stone_bridge_vox",
    "waterwheel_vox",
    "stone_well_vox",
    "tavern_table_set_vox",
    "wheat_field_vox",
    "banner_arch_vox",
    "voxel_windbell_glider",
]

EXPECTED_INTERIOR_IDS = [
    "int_hearth_fireplace_vox",
    "int_tavern_bar_vox",
    "int_bakery_oven_vox",
    "int_display_counter_vox",
    "int_alchemy_shelf_vox",
    "int_wooden_bed_vox",
    "int_bookshelf_vox",
    "int_study_desk_vox",
    "int_forge_hearth_anvil_vox",
    "int_weapon_rack_vox",
    "int_quest_board_vox",
    "int_chapel_altar_vox",
    "int_chapel_pew_vox",
    "int_tactical_table_vox",
    "int_millstone_gear_vox",
    "int_grain_sacks_crates_vox",
    "int_chandelier_vox",
    "int_wine_rack_casks_vox",
    "int_armor_stand_vox",
    "int_alchemy_cauldron_orrery_vox",
    "int_pipe_organ_vox",
    "int_pastry_table_vox",
    "int_herb_drying_planter_vox",
    "int_stone_pillar_arch_vox",
    "int_clockwork_gear_vox",
    "int_grandfather_clock_vox",
    "int_kitchen_hutch_vox",
    "int_guild_counter_vox",
]


def _load_palette_max_rgb(palette_path: Path) -> dict[int, int]:
    doc = json.loads(palette_path.read_text(encoding="utf-8"))
    return {int(e["id"]): int(max(e["rgb"])) for e in doc["colors"]}


def merge_manifest(expected_count: int | None = 72, srgb_cap: int = 230) -> dict[str, Any]:
    pal_max_rgb = _load_palette_max_rgb(PALETTE_PATH)

    existing_assets: dict[str, Any] = {}
    if MANIFEST_PATH.exists():
        try:
            existing_assets = json.loads(MANIFEST_PATH.read_text(encoding="utf-8")).get("assets", {})
        except json.JSONDecodeError:
            existing_assets = {}

    ordered_ids = EXPECTED_BUILDING_IDS + EXPECTED_PROP_IDS + EXPECTED_INTERIOR_IDS
    order_rank = {aid: idx for idx, aid in enumerate(ordered_ids)}

    discovered: list[tuple[str, Path]] = []
    for category in ("buildings", "props", "interiors"):
        cat_dir = VOXEL_ROOT / category
        if not cat_dir.exists():
            continue
        for mp in sorted(cat_dir.glob("*.meta.json")):
            discovered.append((category, mp))

    discovered.sort(key=lambda item: (order_rank.get(item[1].with_suffix("").stem, 9999), item[0], item[1].name))

    assets_out: dict[str, Any] = {}
    total_tris = 0
    total_vox = 0
    total_time = 0.0

    for category, mp in discovered:
        meta = json.loads(mp.read_text(encoding="utf-8"))
        aid = str(meta.get("id", mp.with_suffix("").stem))
        prev = existing_assets.get(aid, {})

        glb_file = str(meta.get("glb_file", f"{aid}.glb"))
        glb_abs = mp.parent / glb_file
        if not glb_abs.exists():
            raise FileNotFoundError(f"Missing companion GLB for {mp}: {glb_abs}")

        mesh_stats = meta.get("mesh_stats", {})
        oop = int(mesh_stats.get("out_of_palette", -1))
        if oop != 0:
            raise ValueError(f"{aid}: out_of_palette={oop} != 0")

        vs = float(meta.get("voxel_size_m", -1.0))
        if abs(vs - 0.04) > 1e-6:
            raise ValueError(f"{aid}: voxel_size_m={vs} != 0.04")

        used_ids = [int(pid) for pid in meta.get("used_palette_indices", [])]
        computed_max_srgb = max((pal_max_rgb.get(pid, 255) for pid in used_ids), default=0)
        max_srgb = int(meta.get("max_srgb", prev.get("max_srgb", computed_max_srgb)))
        if max_srgb > srgb_cap:
            raise ValueError(f"{aid}: max_srgb={max_srgb} > {srgb_cap}")

        tris = int(mesh_stats.get("triangles", prev.get("triangles", 0)))
        verts = int(mesh_stats.get("vertices", prev.get("vertices", 0)))
        vox = int(meta.get("voxel_count", prev.get("voxel_count", 0)))
        quads = int(meta.get("quad_count", prev.get("quad_count", 0)))
        build_time = float(meta.get("build_time_s", prev.get("build_time_s", 0.0)))

        entry: dict[str, Any] = {
            "id": aid,
            "category": category,
            "display_name": str(meta.get("display_name", prev.get("display_name", aid))),
            "glb_path": f"res://assets/voxel_r11/{category}/{glb_file}",
            "meta_path": f"res://assets/voxel_r11/{category}/{mp.name}",
            "size_m": meta["size_m"],
            "aabb_min": meta["aabb_min"],
            "aabb_max": meta["aabb_max"],
            "triangles": tris,
            "vertices": verts,
            "voxel_count": vox,
            "quad_count": quads,
            "voxel_size_m": vs,
            "max_srgb": max_srgb,
            "collider_boxes": meta.get("collider_boxes", prev.get("collider_boxes", [])),
            "hub_local_pos": meta.get("hub_local_pos", prev.get("hub_local_pos")),
            "chimney_top_pos": meta.get("chimney_top_pos", prev.get("chimney_top_pos")),
            "build_time_s": round(build_time, 4),
        }

        # Preserve all extra anchor / span / axis fields from .meta.json
        for k, v in meta.items():
            if k not in CORE_META_KEYS_SKIP and k not in entry:
                entry[k] = v

        assets_out[aid] = entry
        total_tris += tris
        total_vox += vox
        total_time += build_time

    missing_buildings = [bid for bid in EXPECTED_BUILDING_IDS if bid not in assets_out]
    missing_props = [pid for pid in EXPECTED_PROP_IDS if pid not in assets_out]
    missing_interiors = [iid for iid in EXPECTED_INTERIOR_IDS if iid not in assets_out]
    if missing_buildings or missing_props or missing_interiors:
        print(
            f"[WARN] Missing assets -> buildings={missing_buildings}, props={missing_props}, interiors={missing_interiors}",
            file=sys.stderr,
        )

    if expected_count is not None and len(assets_out) != expected_count:
        raise RuntimeError(
            f"Expected {expected_count} assets in merged manifest, found {len(assets_out)} "
            f"(missing buildings={missing_buildings}, props={missing_props}, interiors={missing_interiors})"
        )

    manifest_doc = {
        "version": 1,
        "palette_path": "res://assets/voxel_r11/palette_v5_8x8.png",
        "voxel_size_m": 0.04,
        "asset_count": len(assets_out),
        "total_build_time_s": round(total_time, 3),
        "total_triangles": total_tris,
        "total_voxels": total_vox,
        "assets": assets_out,
    }
    MANIFEST_PATH.write_text(json.dumps(manifest_doc, indent=2, ensure_ascii=False), encoding="utf-8")
    print(
        f"[OK] Merged voxel_manifest.json -> {len(assets_out)} assets "
        f"({sum(1 for a in assets_out.values() if a['category'] == 'buildings')} buildings, "
        f"{sum(1 for a in assets_out.values() if a['category'] == 'props')} props, "
        f"{sum(1 for a in assets_out.values() if a['category'] == 'interiors')} interiors), "
        f"{total_tris:,} tris, {total_vox:,} voxels"
    )
    return manifest_doc


def main() -> None:
    parser = argparse.ArgumentParser(description="Merge all building, prop & interior .meta.json into voxel_manifest.json")
    parser.add_argument(
        "--expected-count",
        type=int,
        default=72,
        help="Fail unless exact asset count matches (default: 72; pass 0 to skip count check).",
    )
    parser.add_argument("--srgb-cap", type=int, default=230)
    args = parser.parse_args()
    exp = None if args.expected_count <= 0 else args.expected_count
    merge_manifest(expected_count=exp, srgb_cap=args.srgb_cap)


if __name__ == "__main__":
    main()
