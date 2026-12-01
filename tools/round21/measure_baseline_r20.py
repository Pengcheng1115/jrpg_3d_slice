#!/usr/bin/env python3
"""Measure exact Round 20 Stage 3 building GLBs & walkable tier areas for Round 21 baseline."""
import glob
import json
import math
import os
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent


def glb_bounds(path: str) -> dict:
    with open(path, "rb") as f:
        f.read(12)
        l0, _ = struct.unpack("<II", f.read(8))
        js = json.loads(f.read(l0).decode("utf-8"))
    mn = [1e9, 1e9, 1e9]
    mx = [-1e9, -1e9, -1e9]
    pos_accessors = set()
    for mesh in js.get("meshes", []):
        for prim in mesh.get("primitives", []):
            if "POSITION" in prim.get("attributes", {}):
                pos_accessors.add(prim["attributes"]["POSITION"])
    for idx in pos_accessors:
        acc = js["accessors"][idx]
        if "min" in acc and "max" in acc:
            for i in range(3):
                mn[i] = min(mn[i], float(acc["min"][i]))
                mx[i] = max(mx[i], float(acc["max"][i]))
    sz = [round(mx[i] - mn[i], 3) for i in range(3)]
    return {
        "file": os.path.basename(path),
        "rel_path": os.path.relpath(path, ROOT).replace("\\", "/"),
        "size_m": sz,
        "w": sz[0],
        "h": sz[1],
        "d": sz[2],
        "footprint_m2": round(sz[0] * sz[2], 2),
        "h_over_w": round(sz[1] / max(sz[0], 1e-4), 2),
        "min_y": round(mn[1], 3),
        "bytes": os.path.getsize(path),
    }


def compute_current_walkable_areas() -> dict:
    # Exact areas from c3_collision_builder.gd & c3_summit_and_links_builder.gd
    # 0m Harbor:
    #   WestQuayMain (15.2 x 12.0 = 182.4), WestQuayMill (12.2 x 6.8 = 82.96, overlap ~0)
    #   Arch0mBridge (12.0 x 3.4 = 40.8) + aprons
    #   EastQuayMain (25.5 x 13.6 = 346.8)
    #   Causeway0m (10.0 x 2.8 = 28.0) + Elev0mDock (4.0 x 3.0 = 12.0)
    #   Subtract approximate building/warehouse footprints (~50 m2) -> gross vs net
    a_0m_gross = 15.2 * 12.0 + 12.2 * 6.8 + 12.0 * 3.4 + 25.5 * 13.6 + 10.0 * 2.8 + 4.0 * 3.0

    # +12m Mid-Cliff:
    #   Main boardwalk polyline (~74.5m length x 3.8m width = ~283 m2)
    #   7-Arch Bridge (40.3m x 6.0m = 241.8 m2) + WestBridgehead (14.0 x 7.4 = 103.6 m2)
    #   GatehouseCourtyard (8.8 x 10.0 = 88.0 m2)
    #   Elev12mDock (~20 m2) + intermediate landings (Landing_6m 17.0, Landing_18m_S 18.7, Landing_18m_N 16.2)
    pts_12 = [
        (-12.2, -7.8), (-11.4, -1.0), (-11.0, 5.4), (-8.2, 11.4),
        (0.0, 11.6), (9.5, 11.4), (15.2, 11.8), (22.4, 11.2),
        (21.4, 18.0), (21.4, 28.5),
    ]
    bw_len = sum(math.hypot(pts_12[i+1][0]-pts_12[i][0], pts_12[i+1][1]-pts_12[i][1]) for i in range(len(pts_12)-1))
    bridge_len = math.hypot(-12.6 - (-46.0), -9.6 - 12.0)
    a_12m_gross = bw_len * 3.8 + bridge_len * 6.0 + 14.0 * 7.4 + 8.8 * 10.0 + 20.0

    # +24m Main Plaza:
    #   Trapezoid west_poly to east_x=18.0, Z from -18.5 to +7.6 (26.1m deep), avg width ~26.6m -> ~695 m2
    west_poly = [(-11.8, 7.6), (-11.8, 4.4), (-11.0, 3.2), (-9.5, -2.6), (-7.4, -8.2), (-6.2, -13.8), (-5.4, -18.5)]
    east_x = 18.0
    plaza_poly_area = 0.0
    for i in range(len(west_poly) - 1):
        x0, z0 = west_poly[i]
        x1, z1 = west_poly[i + 1]
        avg_w = east_x - 0.5 * (x0 + x1)
        dz = abs(z0 - z1)
        plaza_poly_area += avg_w * dz
    # + SE Apron (3.8*3.8=14.4) + Skybridge24m (5.6*2.8=15.7) + SouthBridge (3.2*4.3=13.8) + NWBridge (4.6*2.0=9.2) + ChapelFore (26m: 4.0*3.0+4.8*3.0=26.4)
    a_24m_gross = plaza_poly_area + 14.4 + 15.7 + 13.8 + 9.2 + 26.4

    # +34m Chapel High Bastion & Galleries:
    #   Terrace_30m_Mid (3.6*3.25 = 11.7) + Terrace_34m_ChapelHigh (5.0*3.4 = 17.0) + Terrace_37m_Gallery (3.6*4.0 = 14.4)
    #   + Stair_26m_30m (4.1*2.2=9.0) + Stair_30m_34m (4.1*2.2=9.0) + Stair_34m_37m (4.5*2.2=9.9)
    a_34m_gross = 11.7 + 17.0 + 14.4 + 9.0 + 9.0 + 9.9

    # +46m Summit Observation Deck & Tower Upper:
    #   Landing_41m_Tower (2.4*4.8 = 11.5) + Summit_46m_ObservationDeck (4.4*5.0 = 22.0)
    #   + Stair_37m_41m (4.5*2.0=9.0) + Stair_41m_46m (3.9*1.85=7.2)
    a_46m_gross = 11.5 + 22.0 + 9.0 + 7.2

    return {
        "0m": {"gross_m2": round(a_0m_gross, 1), "target_min_2x_m2": round(a_0m_gross * 2.0, 1)},
        "+12m": {"gross_m2": round(a_12m_gross, 1), "target_min_2x_m2": round(a_12m_gross * 2.0, 1), "boardwalk_len_m": round(bw_len, 1), "boardwalk_w_m": 3.8},
        "+24m": {"gross_m2": round(a_24m_gross, 1), "plaza_deck_m2": round(plaza_poly_area, 1), "plaza_equiv_diam_m": round(2.0 * math.sqrt(plaza_poly_area / math.pi), 1), "target_min_2x_m2": round(a_24m_gross * 2.0, 1)},
        "+34m": {"gross_m2": round(a_34m_gross, 1), "target_min_2x_m2": round(a_34m_gross * 2.0, 1)},
        "+46m": {"gross_m2": round(a_46m_gross, 1), "target_min_2x_m2": round(a_46m_gross * 2.0, 1)},
    }


def main():
    groups = {
        "r20_vox_houses": "godot_project/assets/round20_stage25/route_b_houses/*.glb",
        "r20_vox_stage3": "godot_project/assets/round20_stage3/route_b_buildings/*.glb",
        "colab_raw_s2": "scratch/round20_stage2_colab_raw/*.glb",
        "colab_delit_s25": "scratch/round20_stage25_colab_raw/*_delit.glb",
        "colab_delit_s3": "scratch/round20_stage3_colab_raw/delit/*.glb",
    }
    report = {"glbs": {}, "walkable_areas": compute_current_walkable_areas()}
    for k, pat in groups.items():
        items = [glb_bounds(p) for p in sorted(glob.glob(str(ROOT / pat)))]
        report["glbs"][k] = items
    out_p = ROOT / "deliverables" / "round21" / "baseline_r20_measurements.json"
    out_p.parent.mkdir(parents=True, exist_ok=True)
    out_p.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(report["walkable_areas"], indent=2, ensure_ascii=False))
    print("\n--- Current R20 Voxelized Buildings ---")
    for g in ("r20_vox_houses", "r20_vox_stage3"):
        for it in report["glbs"][g]:
            print(f"{it['file']:36s} W={it['w']:5.2f} H={it['h']:5.2f} D={it['d']:5.2f}  FP={it['footprint_m2']:5.1f}m2  H/W={it['h_over_w']:.2f}")
    print("\n--- Colab Delit Meshes (raw proportions) ---")
    for g in ("colab_delit_s25", "colab_delit_s3"):
        for it in report["glbs"][g]:
            print(f"{it['file']:36s} W={it['w']:5.2f} H={it['h']:5.2f} D={it['d']:5.2f}  H/W={it['h_over_w']:.2f}")


if __name__ == "__main__":
    main()
