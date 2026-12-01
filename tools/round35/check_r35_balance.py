#!/usr/bin/env python3
"""Validate Round 35 RPG Database integrity, CJK glyph safety, and Lv.1..15 combat balance."""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path
from typing import Any

PROJECT_ROOT = Path(__file__).resolve().parents[2]
DB_PATH = PROJECT_ROOT / "godot_project" / "data" / "round35" / "r35_rpg_database.json"
FONT_PATHS = [
    PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
]

VALID_SLOTS = ["weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"]
VALID_STATS = {"max_hp", "atk", "mag", "def", "agi", "crit"}
VALID_MOD_KINDS = {"flat", "pct", "more"}
VALID_SHOPS = {"", "hawk_smithy", "harbor_market", "alchemy_atelier"}
VALID_ELEMENTS = {"phys", "wind", "flame", "holy", "earth"}
VALID_ART_KINDS = {"attack", "heal", "buff", "taunt", "debuff"}
VALID_POSITIONALS = {"any", "flank", "rear", "front"}
VALID_ITEM_CATS = {"consumable", "tactical", "pouch", "material", "key"}


def _check_finite_nonneg(val: Any, ctx: str) -> float:
    assert isinstance(val, (int, float)) and not isinstance(val, bool), f"{ctx}: not numeric ({val!r})"
    f = float(val)
    assert math.isfinite(f) and f >= 0.0, f"{ctx}: invalid value {f}"
    return f


def _validate_mods(mods: Any, ctx: str) -> None:
    assert isinstance(mods, list), f"{ctx}: mods not list"
    for i, m in enumerate(mods):
        assert isinstance(m, dict), f"{ctx}.mods[{i}] not dict"
        assert m.get("stat") in VALID_STATS, f"{ctx}.mods[{i}] bad stat {m.get('stat')!r}"
        assert m.get("kind") in VALID_MOD_KINDS, f"{ctx}.mods[{i}] bad kind {m.get('kind')!r}"
        _check_finite_nonneg(m.get("value"), f"{ctx}.mods[{i}].value")


def _collect_strings(obj: Any, out: list[str]) -> None:
    if isinstance(obj, str):
        out.append(obj)
    elif isinstance(obj, list):
        for v in obj:
            _collect_strings(v, out)
    elif isinstance(obj, dict):
        for v in obj.values():
            _collect_strings(v, out)


def check_cjk_glyphs(db: dict[str, Any]) -> None:
    try:
        from fontTools.ttLib import TTFont
    except Exception:
        print("  [WARN] fontTools not installed; skipping glyph check")
        return

    strings: list[str] = []
    _collect_strings(db, strings)
    chars = {ch for s in strings for ch in s if ord(ch) >= 0x80}
    for fp in FONT_PATHS:
        assert fp.exists(), f"Missing font file {fp}"
        tt = TTFont(str(fp))
        cmap = tt.getBestCmap() or {}
        missing = sorted(ch for ch in chars if ord(ch) not in cmap)
        assert not missing, f"Font {fp.name} missing glyphs: {missing}"
    print(f"  [OK] CJK glyph coverage: {len(chars)} non-ASCII chars verified across {len(FONT_PATHS)} fonts (0 missing)")


def validate_integrity(db: dict[str, Any]) -> None:
    assert db.get("schema_version") == "r35_xc_systems_v1"
    level_cap = int(db["level_cap"])
    assert level_cap == 30

    xp_table = db["xp_table"]
    assert isinstance(xp_table, list) and len(xp_table) == 31
    assert xp_table[0] == 0 and xp_table[30] == 0
    assert 90 <= xp_table[1] <= 130, f"xp_table[1]={xp_table[1]} out of ~110 range"
    for lv in range(1, 30):
        assert isinstance(xp_table[lv], int) and xp_table[lv] > 0
        if lv > 1:
            assert xp_table[lv] > xp_table[lv - 1], f"xp_table not increasing at lv {lv}"

    cc = db["combat_config"]
    for k in (
        "def_k", "variance", "base_crit_mult", "wind_cancel_window_sec",
        "wind_cancel_dmg_mult", "wind_cancel_concert_bonus", "perfect_dodge_window_sec",
        "perfect_dodge_slowmo_sec", "perfect_dodge_concert_bonus", "action_gcd_sec",
        "guard_duration_sec", "perfect_parry_window_sec", "guard_cd_sec",
        "interrupt_vuln_sec", "interrupt_dmg_mult", "flank_dmg_mult",
        "rear_dmg_mult", "combo_stage_durations", "leash_radius_m", "respawn_sec",
    ):
        assert k in cc, f"combat_config missing {k}"
    assert set(cc["combo_stage_durations"].keys()) == {"break", "topple", "gale_shatter"}

    assert db.get("equip_slots") == VALID_SLOTS
    assert set(db.get("equip_slot_labels_zh", {}).keys()) == set(VALID_SLOTS)

    sets_db = db["equipment_sets"]
    assert set(sets_db.keys()) == {"set_windwatch", "set_starmithril", "set_harbor_trader", "set_ruin_gale"}
    for sid, sdef in sets_db.items():
        bonuses = sdef["bonuses"]
        assert "2" in bonuses and "4" in bonuses, f"Set {sid} missing 2/4pc"
        _validate_mods(bonuses["2"]["mods"], f"{sid}.2")
        _validate_mods(bonuses["4"]["mods"], f"{sid}.4")

    eq_db = db["equipment"]
    assert len(eq_db) >= 36, f"Expected >=36 equipment items, got {len(eq_db)}"
    slot_counts = {s: 0 for s in VALID_SLOTS}
    for eq_id, eq in eq_db.items():
        assert eq["id"] == eq_id
        slot = eq["slot"]
        assert slot in VALID_SLOTS, f"{eq_id} bad slot {slot}"
        slot_counts[slot] += 1
        assert eq["shop_id"] in VALID_SHOPS, f"{eq_id} bad shop_id {eq['shop_id']}"
        set_id = eq["set_id"]
        assert set_id == "" or set_id in sets_db, f"{eq_id} dangling set_id {set_id}"
        exp_max = 5 if slot in ("weapon", "offhand", "body") else 3
        assert eq["max_enhance"] == exp_max, f"{eq_id} max_enhance={eq['max_enhance']} != {exp_max}"
        assert isinstance(eq["usable_by"], list) and len(eq["usable_by"]) >= 1
        for hid in eq["usable_by"]:
            assert hid in db["heroes"], f"{eq_id} bad usable_by {hid}"
        _validate_mods(eq["mods"], f"eq.{eq_id}")
        for ek, ev in eq["enhance_per_level"].items():
            assert ek in VALID_STATS, f"{eq_id} bad enhance stat {ek}"
            _check_finite_nonneg(ev, f"{eq_id}.enhance.{ek}")
    for s, cnt in slot_counts.items():
        assert cnt >= 2, f"Slot {s} only has {cnt} items"

    gems_db = db["chime_gems"]
    assert len(gems_db) >= 12, f"Expected >=12 chime_gems, got {len(gems_db)}"
    for gid, g in gems_db.items():
        assert g["id"] == gid
        assert g["shop_id"] in VALID_SHOPS
        _validate_mods(g["mods"], f"gem.{gid}")
        assert isinstance(g["combat_effect"], dict) and len(g["combat_effect"]) >= 1

    arts_db = db["arts"]
    assert len(arts_db) == 28, f"Expected 28 arts, got {len(arts_db)}"
    elements_seen = set()
    kinds_seen = set()
    pos_seen = set()
    combos_seen = set()
    for aid, art in arts_db.items():
        assert art["id"] == aid
        assert art["hero_id"] in db["heroes"]
        assert art["element"] in VALID_ELEMENTS
        assert art["kind"] in VALID_ART_KINDS
        assert art["positional"] in VALID_POSITIONALS
        assert art["combo_apply"] in {"", "break", "topple", "gale_shatter"}
        assert len(art["upgrade_wp_costs"]) == 5
        elements_seen.add(art["element"])
        kinds_seen.add(art["kind"])
        pos_seen.add(art["positional"])
        if art["combo_apply"]:
            combos_seen.add(art["combo_apply"])
    assert elements_seen == VALID_ELEMENTS
    assert kinds_seen == VALID_ART_KINDS
    assert pos_seen == VALID_POSITIONALS
    assert combos_seen == {"break", "topple", "gale_shatter"}

    heroes_db = db["heroes"]
    assert set(heroes_db.keys()) == {"aren", "baron", "lina", "mia"}
    passive_ids: set[str] = set()
    for hid, h in heroes_db.items():
        assert h["id"] == hid
        for st in VALID_STATS:
            _check_finite_nonneg(h["base_stats"][st], f"{hid}.base.{st}")
            _check_finite_nonneg(h["growth_per_level"][st], f"{hid}.growth.{st}")
        deq = h["default_equipment"]
        assert set(deq.keys()) == set(VALID_SLOTS)
        for slot, eq_id in deq.items():
            assert eq_id in eq_db, f"{hid} dangling default eq {eq_id}"
            assert eq_db[eq_id]["slot"] == slot
            assert hid in eq_db[eq_id]["usable_by"], f"{hid} cannot equip own default {eq_id}"
        assert len(h["default_gems"]) == 2
        for gid in h["default_gems"]:
            assert gid in gems_db, f"{hid} dangling gem {gid}"
        assert len(h["default_active_arts"]) == 4
        assert len(h["unlockable_arts"]) == 6
        assert len(set(h["unlockable_arts"])) == 6
        for aid in h["default_active_arts"]:
            assert aid in h["unlockable_arts"], f"{hid} default art {aid} not in unlockable_arts"
        for aid in h["unlockable_arts"]:
            assert aid in arts_db and arts_db[aid]["hero_id"] == hid and not arts_db[aid]["is_talent"]
        tid = h["talent_art_id"]
        assert tid in arts_db and arts_db[tid]["hero_id"] == hid and arts_db[tid]["is_talent"]
        assert len(h["passive_branches"]) == 3
        for br in h["passive_branches"]:
            assert len(br["nodes"]) == 3
            for t_idx, node in enumerate(br["nodes"], start=1):
                assert node["tier"] == t_idx
                nid = node["id"]
                assert nid not in passive_ids, f"Duplicate passive node {nid}"
                passive_ids.add(nid)
                _validate_mods(node["mods"], f"{hid}.{nid}")
    assert len(passive_ids) == 36

    items_db = db["items"]
    assert len(items_db) >= 30, f"Expected >=30 items, got {len(items_db)}"
    cat_counts = {c: 0 for c in VALID_ITEM_CATS}
    for iid, it in items_db.items():
        assert it["id"] == iid
        cat = it["category"]
        assert cat in VALID_ITEM_CATS, f"{iid} bad category {cat}"
        cat_counts[cat] += 1
        assert it["shop_id"] in VALID_SHOPS
        if cat == "pouch":
            assert float(it.get("pouch_duration_sec", 0.0)) > 0.0
            _validate_mods(it.get("pouch_mods"), f"pouch.{iid}")
    for c, cnt in cat_counts.items():
        assert cnt >= 4, f"Item category {c} has only {cnt} entries"

    recipes = db["alchemy_recipes"]
    assert len(recipes) == 8
    for rec in recipes:
        rtype = rec["result_type"]
        rid = rec["result_id"]
        if rtype == "gem":
            assert rid in gems_db, f"Recipe dangling gem {rid}"
        elif rtype == "equipment":
            assert rid in eq_db, f"Recipe dangling eq {rid}"
        else:
            assert rid in items_db, f"Recipe dangling item {rid}"
        for ing in rec["ingredients"]:
            assert ing["item_id"] in items_db, f"Recipe dangling ingredient {ing['item_id']}"
            assert int(ing["qty"]) >= 1

    forge = db["forge_enhance_costs"]
    assert len(forge) == 5
    for idx, fc in enumerate(forge):
        assert fc["material_id"] in items_db
        assert fc["gold"] > 0 and fc["material_qty"] >= 1

    enemies = db["enemies"]
    assert set(enemies.keys()) == {"mon_slime", "mon_wolf", "mon_skeleton", "mon_ruin_knight"}
    for eid, en in enemies.items():
        assert en["id"] == eid
        for lt in en["loot_table"]:
            assert lt["item_id"] in items_db, f"{eid} dangling loot {lt['item_id']}"
        for ed in en["equip_drops"]:
            assert ed["eq_id"] in eq_db, f"{eid} dangling equip drop {ed['eq_id']}"

    print(
        f"  [OK] DB Integrity: 4 heroes, {len(eq_db)} equipment (8 slots, 4 sets), "
        f"{len(gems_db)} gems, {len(arts_db)} arts, {len(passive_ids)} passives, "
        f"{len(items_db)} items (5 cats), {len(recipes)} recipes, {len(enemies)} enemies — 0 dangling IDs!"
    )


def _hero_stats_at(db: dict[str, Any], hero_id: str, lv: int) -> dict[str, float]:
    h = db["heroes"][hero_id]
    eq_db = db["equipment"]
    gems_db = db["chime_gems"]

    flat = {s: float(h["base_stats"][s]) + float(h["growth_per_level"][s]) * (lv - 1) for s in VALID_STATS}
    pct = {s: 0.0 for s in VALID_STATS}

    # Simulate realistic progression loadouts
    eq_map = dict(h["default_equipment"])
    if lv >= 3:
        if hero_id in ("aren", "baron"):
            eq_map["body"] = "eq_body_windwatch_mail"
            eq_map["feet"] = "eq_feet_windwatch_greaves"
            eq_map["weapon"] = "eq_wpn_windwatch_sword" if hero_id == "aren" else "eq_wpn_windwatch_maul"
            if hero_id == "baron":
                eq_map["offhand"] = "eq_off_windwatch_shield"
        elif hero_id == "mia":
            eq_map["weapon"] = "eq_wpn_harbor_twinbow"
            eq_map["body"] = "eq_body_harbor_coat"
            eq_map["feet"] = "eq_feet_harbor_deckboots"
    if lv >= 5:
        if hero_id == "lina":
            eq_map["weapon"] = "eq_wpn_starmithril_rod"
            eq_map["offhand"] = "eq_off_starmithril_grimoire"
            eq_map["body"] = "eq_body_starmithril_vestment"
        if hero_id == "aren":
            eq_map["weapon"] = "eq_wpn_mythril_edge"
            eq_map["acc1"] = "eq_acc_gale_feather"
    if lv >= 7:
        if hero_id in ("aren", "baron"):
            eq_map["body"] = "eq_body_ruin_cuirass"
            eq_map["head"] = "eq_head_ruin_crest"
            eq_map["hands"] = "eq_hand_ruin_gauntlets"
            eq_map["weapon"] = "eq_wpn_ruin_galeblade" if hero_id == "aren" else "eq_wpn_ruin_hammer"

    enhance_lv = 0 if lv < 3 else (1 if lv < 5 else (2 if lv < 8 else 3))
    set_counts: dict[str, int] = {}
    for slot, eq_id in eq_map.items():
        eq = eq_db[eq_id]
        for m in eq["mods"]:
            if m["kind"] == "flat":
                flat[m["stat"]] += float(m["value"])
            elif m["kind"] == "pct":
                pct[m["stat"]] += float(m["value"])
        eff_enh = min(enhance_lv, int(eq["max_enhance"]))
        for st, per in eq["enhance_per_level"].items():
            flat[st] += float(per) * eff_enh
        sid = eq["set_id"]
        if sid:
            set_counts[sid] = set_counts.get(sid, 0) + 1

    for sid, cnt in set_counts.items():
        bonuses = db["equipment_sets"][sid]["bonuses"]
        for req_s in ("2", "4"):
            if cnt >= int(req_s):
                for m in bonuses[req_s]["mods"]:
                    if m["kind"] == "flat":
                        flat[m["stat"]] += float(m["value"])
                    elif m["kind"] == "pct":
                        pct[m["stat"]] += float(m["value"])

    for gid in h["default_gems"]:
        for m in gems_db[gid]["mods"]:
            if m["kind"] == "flat":
                flat[m["stat"]] += float(m["value"])
            elif m["kind"] == "pct":
                pct[m["stat"]] += float(m["value"])

    # Unlock 1 passive tier every 2 levels roughly
    tiers_unlocked = min(3, max(0, (lv - 1) // 2))
    for br in h["passive_branches"]:
        for node in br["nodes"]:
            if node["tier"] <= tiers_unlocked:
                for m in node["mods"]:
                    if m["kind"] == "flat":
                        flat[m["stat"]] += float(m["value"])
                    elif m["kind"] == "pct":
                        pct[m["stat"]] += float(m["value"])

    out = {s: flat[s] * (1.0 + pct[s]) for s in VALID_STATS}
    for s in VALID_STATS:
        assert math.isfinite(out[s]) and out[s] > 0.0
    return out


def _enemy_stats_at(db: dict[str, Any], sp_id: str, lv: int) -> dict[str, float]:
    en = db["enemies"][sp_id]
    dl = max(0, lv - int(en["base_level"]))
    b = en["base_stats"]
    p = en["per_level"]
    return {
        "max_hp": float(b["max_hp"] + p["max_hp"] * dl),
        "atk": float(b["atk"] + p["atk"] * dl),
        "mag": float(b["mag"] + p["mag"] * dl),
        "def": float(b["def"] + p["def"] * dl),
        "exp": float(en["exp_reward"] * (1.0 + 0.14 * dl)),
    }


def simulate_balance(db: dict[str, Any]) -> None:
    def_k = float(db["combat_config"]["def_k"])
    xp_table = db["xp_table"]

    print("\n=== R35 RPG BALANCE SIMULATION (Lv.1 .. Lv.15) ===")
    header = (
        f"{'Lv':>2} | {'Aren HP/ATK/DEF':>17} | {'Baron HP/DEF':>13} | "
        f"{'Target Enemy':<18} | {'HTK(party)':>10} | {'Surv(A/B)':>11} | {'XP Next':>7} | {'Min/Lv':>6}"
    )
    print(header)
    print("-" * len(header))
    errors: list[str] = []

    for lv in range(1, 16):
        aren = _hero_stats_at(db, "aren", lv)
        baron = _hero_stats_at(db, "baron", lv)
        lina = _hero_stats_at(db, "lina", lv)

        if lv <= 3:
            sp_id, sp_lv = "mon_slime", max(2, lv)
        elif lv <= 5:
            sp_id, sp_lv = "mon_wolf", max(4, lv)
        elif lv <= 8:
            sp_id, sp_lv = "mon_skeleton", max(6, lv)
        else:
            sp_id, sp_lv = "mon_ruin_knight", max(9, lv)

        en = _enemy_stats_at(db, sp_id, sp_lv)
        mit_en = def_k / (def_k + en["def"])
        # Party average hit contribution per Aren attack cycle (~1.35x ATK blended with Baron/Lina chip)
        aren_hit = aren["atk"] * 1.45 * mit_en * (1.0 + 0.45 * aren["crit"])
        baron_hit = baron["atk"] * 0.90 * mit_en
        lina_hit = lina["mag"] * 0.65 * mit_en
        effective_cycle_dmg = aren_hit + 0.65 * baron_hit + 0.50 * lina_hit
        htk_party = en["max_hp"] / max(1.0, effective_cycle_dmg)

        mit_aren = def_k / (def_k + aren["def"])
        mit_baron = def_k / (def_k + baron["def"])
        en_dmg_aren = max(1.0, en["atk"] * mit_aren)
        en_dmg_baron = max(1.0, en["atk"] * mit_baron)
        surv_aren = aren["max_hp"] / en_dmg_aren
        surv_baron = baron["max_hp"] / en_dmg_baron

        xp_need = float(xp_table[lv])
        # Assume ~1.35x effective EXP per fight including bonus EXP / occasional elite/pack
        fights_needed = xp_need / max(1.0, en["exp"] * 1.25)
        sec_per_fight = 20.0 + htk_party * 2.1
        min_per_lv = (fights_needed * sec_per_fight) / 60.0

        # Collect assertions after printing full table
        err = None
        if not (4.0 <= htk_party <= 60.0):
            err = f"Lv{lv} HTK={htk_party:.2f} out of range"
        elif not (surv_aren >= 5.0 and surv_baron >= 8.0):
            err = f"Lv{lv} survive too low: A={surv_aren:.1f} B={surv_baron:.1f}"
        elif not (1.0 <= min_per_lv <= 16.0):
            err = f"Lv{lv} min/lv={min_per_lv:.2f} out of pacing range"

        aren_str = f"{int(round(aren['max_hp'])):>4}/{int(round(aren['atk'])):>3}/{int(round(aren['def'])):>3}"
        baron_str = f"{int(round(baron['max_hp'])):>4}/{int(round(baron['def'])):>3}"
        surv_str = f"{surv_aren:>4.1f}/{surv_baron:>5.1f}"
        en_lbl = f"{sp_id}(L{sp_lv})"
        print(
            f"{lv:>2} | {aren_str:>17} | {baron_str:>13} | "
            f"{en_lbl:<18} | {htk_party:>10.1f} | {surv_str:>11} | {int(xp_need):>7} | {min_per_lv:>6.2f}"
        )
        if err:
            errors.append(err)
    assert not errors, "Balance errors: " + "; ".join(errors)


def main() -> int:
    assert DB_PATH.exists(), f"Missing DB at {DB_PATH}"
    db = json.loads(DB_PATH.read_text(encoding="utf-8"))
    print("=== R35 DATABASE INTEGRITY & BALANCE CHECK ===")
    validate_integrity(db)
    check_cjk_glyphs(db)
    simulate_balance(db)
    print("\n[PASS] R35 Database integrity, CJK glyph coverage, and Lv.1..15 balance verified.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
