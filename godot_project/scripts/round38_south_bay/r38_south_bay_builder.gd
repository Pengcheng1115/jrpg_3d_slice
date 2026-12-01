extends Node3D
class_name R38SouthBayBuilder

## Round 38 Phase 3 South Bay Archipelago & Sea God Lighthouse Cape Builder
## (`z = +121..+312m`, `x = -92..+92m`, 0-loading seamless extension off South Harbor).
##
## Architecture:
##   0. Runtime Pier Tip Opening (`_open_harbor_pier_tips`):
##      - Removes `RailTip*` (visual + collider) on `CargoPier_Center` and `CargoPier_East` only.
##      - Preserves `CargoPier_West`, Captain Vance `(-11.75, 0.06, 121.35)`, and Voyage Signpost.
##   1. Two Seamless South Sea Arteries (>= 15m clear of all docked harbor boats):
##      - Artery 1 (`SouthSeaBridge_Main`): 14-segment arched stone & timber cross-sea bridge
##        from `CargoPier_Center` tip `(-13.28, 0.06, 126.30)` over crest `(-8.50, 2.25, 146.50)`
##        to Zone S1 landing `(-4.00, 0.885, 166.50)`, with 3 seabed piers, guardrails, 6 lanterns, banners.
##      - Artery 2 (`LowTide_SandbarCauseway`): 12-segment curved golden sandbar + 4.4m boardwalk
##        from `CargoPier_East` tip `(+32.48, 0.06, 121.22)` via `(+36.5, 0.30, 138)` & `(+37.5, 0.52, 154)`
##        to Zone S1 East landing `(+33.0, 0.85, 171.0)`, with driftwood bollards & glowing coral.
##   2. Four Distinct Playable Coastal Zones forming a full coastal ring:
##      - Zone S1 (`Y = 0.85m`): 「潮汐白沙湾与沉船浅滩」 — sunlit sand beach, cobble crossroads,
##        `AncientShipwreck_Hull`, Campfire Rest Outpost, Waypost Sign, Chests 01 & 02.
##      - Zone S2 (`Y = 3.60m -> 7.20m`): 「翠屿渔村与观海栈台」 — west ramp, 3 Mediterranean fishing
##        cottages (TRUE 3D doors), fish racks, jetty, +7.2m Overlook Deck, Elder Barto NPC, Chests 03 & 04.
##      - Zone S3 (`Y = 4.80m -> 8.40m -> 12.00m`): 「珊瑚礁崖与海神灯塔堡」 — multi-tier coral cliff
##        ramps, towering 19m `SouthBay_SeaGodLighthouse` with dual rotating golden volumetric beams,
##        overlook telescope, glowing coral clusters, Chests 05 & 06.
##      - Zone S4 (`Y = 2.40m`): 「深礁潮汐圣殿环」 — central coral sea-arch causeway, west/east loop
##        bridges, open 27.6m circular Boss Arena with glowing tidal rune ring, 8 perimeter fluted
##        columns, monumental `SouthBay_TidalSeaArch`, Chests 07 & 08.
##   3. 28 spaced coastal `R28Trees` + ~1,200 MultiMesh coastal grass & sea-flower tufts with
##      distance culling (`player_pos.z >= 48.0`), exact analytic `sample_ground_y`, and 0 Z-fighting.

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")
const R30Kit := preload("res://scripts/round30_tiered_circular_city/r30_building_kit.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const WATER_Y: float = -0.70
const SEABED_Y: float = -4.00
const FOUNDATION_Y: float = -4.15
const HARBOR_Y: float = 0.00
const PIER_TOP_Y: float = 0.06

const S1_BEACH_Y: float = 0.85
const S1_COBBLE_Y: float = 0.885
const S2_VILLAGE_Y: float = 3.60
const S2_OVERLOOK_Y: float = 7.20
const S3_LOWER_Y: float = 4.80
const S3_MID_Y: float = 8.40
const S3_LIGHTHOUSE_Y: float = 12.00
const S4_SANCTUARY_Y: float = 2.40
const S4_MOSAIC_Y: float = 2.435
const S4_RUNE_Y: float = 2.460

# Artery 1 quadratic Bezier: P0 -> crest(-8.50, 2.25, 146.50) -> P1(-4.00, 0.885, 166.46)
const BRIDGE_P0: Vector3 = Vector3(-13.28, 0.06, 126.30)
const BRIDGE_PC: Vector3 = Vector3(-8.36, 4.0275, 146.62)
const BRIDGE_P1: Vector3 = Vector3(-4.00, 0.885, 166.46)
const BRIDGE_WIDTH: float = 5.60

# Artery 2 cubic-like smooth waypoints: CargoPier_East tip -> East S1 Landing (strictly north of z=171.00)
const CAUSEWAY_Q0: Vector3 = Vector3(32.49, 0.06, 121.26)
const CAUSEWAY_Q1: Vector3 = Vector3(36.50, 0.30, 138.00)
const CAUSEWAY_Q2: Vector3 = Vector3(37.50, 0.52, 154.00)
const CAUSEWAY_Q3: Vector3 = Vector3(33.00, 0.85, 170.72)

const LIGHTHOUSE_POS: Vector3 = Vector3(74.0, 12.00, 247.0)
const LIGHTHOUSE_BEAM_WORLD_POS: Vector3 = Vector3(74.0, 26.80, 247.0)
const BOSS_ARENA_CENTER: Vector3 = Vector3(0.0, 2.40, 284.0)
const BOSS_ARENA_RADIUS: float = 27.60

const WEST_LOOP_P0: Vector3 = Vector3(-45.94, 3.60, 242.50)
const WEST_LOOP_P1: Vector3 = Vector3(-27.45, 2.40, 280.20)
const EAST_LOOP_P0: Vector3 = Vector3(45.94, 4.80, 231.00)
const EAST_LOOP_P1: Vector3 = Vector3(27.45, 2.40, 280.20)

var _root: Node3D = null
var _sb_root: Node3D = null
var _mats: R34Materials = null
var _contract: Dictionary = {}
var _r29_foliage_sh: Shader = null
var _foliage_mat_cache: Dictionary = {}

var _anim_t: float = 0.0
var _lighthouse_beam_pivot: Node3D = null
var _tidal_rune_mat: ShaderMaterial = null
var _flame_plumes: Array[Dictionary] = []
var _flicker_lights: Array[Dictionary] = []
var _all_lights: Array[Light3D] = []
var _r38_foliage_chunks: Array[MultiMeshInstance3D] = []
var _r38_foliage_visible: bool = true

var _npc_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []
var _treasure_chests: Array[Dictionary] = []
var _chest_by_id: Dictionary = {}
var _chest_anim_entries: Array[Dictionary] = []

var _piers_opened: Array[String] = []
var _tree_count: int = 0
var _grass_count: int = 0
var _flower_count: int = 0
var _bridge_count: int = 0


func setup(root: Node3D, mats: R34Materials, contract: Dictionary) -> void:
	_root = root
	_mats = mats
	_contract = contract
	_clear_state()


func build_all() -> void:
	if _root == null or _mats == null:
		return
	_clear_state()

	_sb_root = Node3D.new()
	_sb_root.name = "R38SouthBayArchipelago"
	_root.add_child(_sb_root)
	_r29_foliage_sh = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader

	_open_harbor_pier_tips()
	_build_artery1_south_sea_bridge()
	_build_artery2_low_tide_sandbar_causeway()
	_build_zone_s1_white_sand_bay()
	_build_zone_s2_fishing_village_and_overlook()
	_build_zone_s3_coral_cliff_and_lighthouse()
	_build_zone_s4_tidal_sanctuary_ring()
	_build_coastal_trees_and_flora()
	_build_treasure_chests_npcs_and_anchors()


func _clear_state() -> void:
	if _sb_root != null and is_instance_valid(_sb_root):
		_sb_root.queue_free()
	_sb_root = null
	_anim_t = 0.0
	_lighthouse_beam_pivot = null
	_tidal_rune_mat = null
	_flame_plumes.clear()
	_flicker_lights.clear()
	_all_lights.clear()
	_r38_foliage_chunks.clear()
	_foliage_mat_cache.clear()
	_r38_foliage_visible = true
	_npc_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_treasure_chests.clear()
	_chest_by_id.clear()
	_chest_anim_entries.clear()
	_piers_opened.clear()
	_tree_count = 0
	_grass_count = 0
	_flower_count = 0
	_bridge_count = 0


# ---------------------------------------------------------------------------
# Public Runtime & Query Interface
# ---------------------------------------------------------------------------
func step_animations(dt: float, elapsed: float = 0.0) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_anim_t = elapsed if elapsed > 0.0 else (_anim_t + step_dt)

	if _lighthouse_beam_pivot != null and is_instance_valid(_lighthouse_beam_pivot):
		_lighthouse_beam_pivot.rotate_y(deg_to_rad(26.0) * step_dt)

	if _tidal_rune_mat != null:
		_tidal_rune_mat.set_shader_parameter("emissive_strength", 1.15 + 0.35 * sin(_anim_t * 1.8))

	for fp: Dictionary in _flame_plumes:
		var raw_mi: Variant = fp.get("node", null)
		if raw_mi != null and is_instance_valid(raw_mi):
			var mi: MeshInstance3D = raw_mi as MeshInstance3D
			var ph: float = float(fp["phase"])
			var sy: float = 0.86 + 0.28 * sin(_anim_t * 8.4 + ph)
			var sxz: float = 0.90 + 0.15 * cos(_anim_t * 6.7 + ph * 1.25)
			mi.scale = Vector3(sxz, sy, sxz)
			mi.position = (fp["base_pos"] as Vector3) + Vector3(0.0, (sy - 1.0) * 0.11, 0.0)

	for fl: Dictionary in _flicker_lights:
		var raw_ol: Variant = fl.get("light", null)
		if raw_ol != null and is_instance_valid(raw_ol):
			var ol: OmniLight3D = raw_ol as OmniLight3D
			var base_e: float = float(fl["base_energy"])
			var ph: float = float(fl["phase"])
			var amp: float = float(fl.get("amp", 0.10))
			ol.light_energy = base_e * ((1.0 - amp) + amp * sin(_anim_t * 5.0 + ph))

	for ae: Dictionary in _chest_anim_entries:
		var is_open: bool = bool(ae.get("opened", false))
		var raw_piv: Variant = ae.get("lid_pivot", null)
		var cur_deg: float = float(ae.get("cur_deg", 0.0))
		var tgt_deg: float = float(ae.get("target_deg", 0.0))
		if raw_piv != null and is_instance_valid(raw_piv) and absf(cur_deg - tgt_deg) > 0.05:
			var piv: Node3D = raw_piv as Node3D
			cur_deg = move_toward(cur_deg, tgt_deg, 240.0 * step_dt)
			ae["cur_deg"] = cur_deg
			piv.rotation_degrees.x = cur_deg
		var cph: float = float(ae.get("phase", 0.0))
		var raw_gl: Variant = ae.get("light", null)
		if raw_gl != null and is_instance_valid(raw_gl):
			var gl: OmniLight3D = raw_gl as OmniLight3D
			var base_ce: float = 3.20 if is_open else 0.72
			gl.light_energy = base_ce * (0.88 + 0.12 * sin(_anim_t * 3.8 + cph))
		var raw_gem: Variant = ae.get("gem", null)
		if is_open and raw_gem != null and is_instance_valid(raw_gem):
			var gem: MeshInstance3D = raw_gem as MeshInstance3D
			gem.position.y = 0.62 + sin(_anim_t * 2.8 + cph) * 0.035
			gem.rotation_degrees.y = wrapf(gem.rotation_degrees.y + 55.0 * step_dt, 0.0, 360.0)
		if is_open:
			var sparkles: Array = ae.get("sparkles", []) as Array
			for si: int in range(sparkles.size()):
				var raw_sp: Variant = sparkles[si]
				if raw_sp != null and is_instance_valid(raw_sp):
					var sp: MeshInstance3D = raw_sp as MeshInstance3D
					var ft: float = fposmod(_anim_t * 0.65 + float(si) * 0.25 + cph * 0.1, 1.0)
					var ang: float = _anim_t * 2.1 + float(si) * 1.57 + cph
					sp.position = Vector3(cos(ang) * 0.25, 0.50 + ft * 0.72, sin(ang) * 0.17)
					sp.rotation_degrees.y = wrapf(sp.rotation_degrees.y + 110.0 * step_dt, 0.0, 360.0)
					sp.scale = Vector3.ONE * (0.65 + 0.55 * sin(ft * PI))


func update_distance_culling(player_pos: Vector3) -> void:
	var want_vis: bool = (player_pos.z >= 48.0)
	if want_vis == _r38_foliage_visible:
		return
	_r38_foliage_visible = want_vis
	for mmi: MultiMeshInstance3D in _r38_foliage_chunks:
		if mmi != null and is_instance_valid(mmi):
			mmi.visible = want_vis


func sample_ground_y(x: float, z: float) -> float:
	# 1. Artery 1: SouthSeaBridge_Main (CargoPier_Center -> Zone S1)
	if z >= 125.60 and z <= 166.60 and x >= -17.50 and x <= 0.50:
		var br_hit: Vector2 = _nearest_bridge_main_t_and_dist(x, z)
		if br_hit.y <= BRIDGE_WIDTH * 0.5 + 0.28:
			return _bridge_main_point(br_hit.x).y

	# 2. Artery 2: LowTide_SandbarCauseway (CargoPier_East -> Zone S1 East)
	if z >= 120.40 and z <= 171.10 and x >= 27.00 and x <= 43.00:
		var cw_hit: Vector2 = _nearest_causeway_t_and_dist(x, z)
		if cw_hit.y <= 4.30:
			var cp: Vector3 = _causeway_point(cw_hit.x)
			return cp.y if cw_hit.y <= 2.25 else (cp.y - 0.048)

	# 3. Zone S4: Grand Circular Boss Arena, Central Coral Causeway & Flanking Loop Bridges
	var arena_r: float = Vector2(x - BOSS_ARENA_CENTER.x, z - BOSS_ARENA_CENTER.z).length()
	if arena_r <= BOSS_ARENA_RADIUS + 0.15:
		return S4_MOSAIC_Y if arena_r <= 16.50 else S4_SANCTUARY_Y

	if absf(x) <= 5.65 and z >= 214.00 and z <= 257.60:
		var tc: float = clampf((z - 214.04) / (256.34 - 214.04), 0.0, 1.0)
		return lerpf(S1_COBBLE_Y, S4_SANCTUARY_Y, tc)

	var wl_hit: Vector2 = _segment_t_and_dist_xz(x, z, WEST_LOOP_P0, WEST_LOOP_P1)
	if wl_hit.y <= 2.75 and wl_hit.x >= -0.02 and wl_hit.x <= 1.02:
		return lerpf(WEST_LOOP_P0.y, WEST_LOOP_P1.y, clampf(wl_hit.x, 0.0, 1.0))

	var el_hit: Vector2 = _segment_t_and_dist_xz(x, z, EAST_LOOP_P0, EAST_LOOP_P1)
	if el_hit.y <= 2.75 and el_hit.x >= -0.02 and el_hit.x <= 1.02:
		return lerpf(EAST_LOOP_P0.y, EAST_LOOP_P1.y, clampf(el_hit.x, 0.0, 1.0))

	# 4. Zone S2: Fishing Village (+3.60m), Overlook Stairs & Overlook Terrace (+7.20m)
	if x >= -84.00 and x <= -74.50 and z >= 232.00 and z <= 239.50:
		return S2_OVERLOOK_Y + 0.035
	if x >= -88.00 and x <= -66.00 and z >= 234.00 and z <= 254.00:
		return S2_OVERLOOK_Y
	if x >= -74.00 and x <= -66.50 and z >= 224.00 and z <= 234.00:
		var ts2: float = clampf((z - 224.00) / 10.00, 0.0, 1.0)
		return lerpf(S2_VILLAGE_Y, S2_OVERLOOK_Y, ts2)
	if x >= -48.00 and x <= -36.00 and z >= 199.00 and z <= 207.00:
		var tr2: float = clampf((-36.00 - x) / 12.00, 0.0, 1.0)
		return lerpf(S1_COBBLE_Y, S2_VILLAGE_Y, tr2)
	if (x >= -80.00 and x <= -46.00 and z >= 194.00 and z <= 246.00) or (x >= -87.00 and x <= -80.00 and z >= 208.00 and z <= 212.00):
		return S2_VILLAGE_Y

	# 5. Zone S3: Coral Reef Cliffs (+4.80 -> +8.40 -> +12.00m) & Sea God Lighthouse Promontory
	if x >= 56.00 and x <= 88.00 and z >= 240.00 and z <= 258.00:
		return S3_LIGHTHOUSE_Y
	if x >= 69.00 and x <= 78.00 and z >= 231.00 and z <= 240.00:
		var tr3u: float = clampf((z - 231.00) / 9.00, 0.0, 1.0)
		return lerpf(S3_MID_Y, S3_LIGHTHOUSE_Y, tr3u)
	if x >= 66.00 and x <= 86.00 and z >= 214.00 and z <= 237.00:
		return S3_MID_Y
	if x >= 56.00 and x <= 66.00 and z >= 216.00 and z <= 224.00:
		var tr3m: float = clampf((x - 56.00) / 10.00, 0.0, 1.0)
		return lerpf(S3_LOWER_Y, S3_MID_Y, tr3m)
	if x >= 36.00 and x <= 48.00 and z >= 199.00 and z <= 207.00:
		var tr3l: float = clampf((x - 36.00) / 12.00, 0.0, 1.0)
		return lerpf(S1_COBBLE_Y, S3_LOWER_Y, tr3l)
	if x >= 46.00 and x <= 82.00 and z >= 194.00 and z <= 234.00:
		return S3_LOWER_Y

	# 6. Zone S1: Sunlit White Sand Beach & Cobble Crossroads (+0.85m / +0.885m)
	if x >= -3.80 and x <= 4.60 and z >= 166.50 and z <= 214.00:
		return S1_COBBLE_Y
	if x >= -36.00 and x <= 36.00 and z >= 199.00 and z <= 207.00:
		return S1_COBBLE_Y
	if x >= -46.00 and x <= -12.00 and z >= 168.00 and z <= 214.00:
		return S1_BEACH_Y
	if x >= -12.00 and x <= 18.00 and z >= 166.50 and z <= 214.00:
		return S1_BEACH_Y
	if x >= 18.00 and x <= 46.00 and z >= 171.00 and z <= 214.00:
		return S1_BEACH_Y

	if z <= 127.20:
		return PIER_TOP_Y
	return WATER_Y


func get_treasure_chests() -> Array[Dictionary]:
	return _treasure_chests.duplicate()


func open_treasure_chest(chest_id: String) -> Dictionary:
	if not _chest_by_id.has(chest_id):
		return {}
	var cd: Dictionary = _chest_by_id[chest_id] as Dictionary
	var already_open: bool = bool(cd.get("opened", false))
	cd["opened"] = true
	for ae: Dictionary in _chest_anim_entries:
		if str(ae.get("id", "")) == chest_id:
			ae["target_deg"] = -105.0
			ae["opened"] = true
			_reveal_chest_visuals(ae, false)
	var out: Dictionary = cd.duplicate()
	out["already_opened"] = already_open
	return out


func force_open_instant(chest_id: String) -> void:
	var res: Dictionary = open_treasure_chest(chest_id)
	if res.is_empty():
		return
	for ae: Dictionary in _chest_anim_entries:
		if str(ae.get("id", "")) == chest_id:
			ae["cur_deg"] = -105.0
			ae["target_deg"] = -105.0
			var raw_piv: Variant = ae.get("lid_pivot", null)
			if raw_piv != null and is_instance_valid(raw_piv):
				var piv: Node3D = raw_piv as Node3D
				piv.rotation_degrees.x = -105.0
			_reveal_chest_visuals(ae, true)


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_all_lights() -> Array[Light3D]:
	return _all_lights.duplicate()


func get_south_bay_stats() -> Dictionary:
	return {
		"zones": 4,
		"chests": _treasure_chests.size(),
		"trees": _tree_count,
		"foliage": _grass_count + _flower_count,
		"grass_tufts": _grass_count,
		"flower_tufts": _flower_count,
		"piers_opened": _piers_opened.duplicate(),
		"bridges": _bridge_count,
		"lighthouse_pos": LIGHTHOUSE_POS,
		"boss_arena_pos": BOSS_ARENA_CENTER,
		"npcs": _npc_anchors.size(),
		"interacts": _interact_anchors.size(),
		"lights": _all_lights.size(),
		"has_contract": not _contract.is_empty(),
	}


# ---------------------------------------------------------------------------
# 0. Runtime Pier Tip Opening (`CargoPier_Center` & `CargoPier_East`)
# ---------------------------------------------------------------------------
func _open_harbor_pier_tips() -> void:
	if _root == null:
		return
	var target_piers: Array[String] = ["CargoPier_Center", "CargoPier_East"]
	var stack: Array[Node] = [_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		var nm: String = String(cur.name)
		if nm in target_piers:
			var removed_any: bool = false
			var to_remove: Array[Node] = []
			for ch: Node in cur.get_children():
				if String(ch.name).begins_with("RailTip"):
					to_remove.append(ch)
			for rm: Node in to_remove:
				_disable_subtree_collision_and_batch(rm)
				cur.remove_child(rm)
				rm.queue_free()
				removed_any = true
			if removed_any and not (nm in _piers_opened):
				_piers_opened.append(nm)
			continue
		for ch2: Node in cur.get_children():
			if ch2 != _sb_root:
				stack.append(ch2)


func _disable_subtree_collision_and_batch(node: Node) -> void:
	if node == null:
		return
	var st: Array[Node] = [node]
	while not st.is_empty():
		var c: Node = st.pop_back() as Node
		if _mats != null:
			_mats.mark_no_batch(c)
		if c is Node3D:
			(c as Node3D).visible = false
		if c is CollisionObject3D:
			var co: CollisionObject3D = c as CollisionObject3D
			co.collision_layer = 0
			co.collision_mask = 0
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = true
		for ch: Node in c.get_children():
			st.append(ch)


# ---------------------------------------------------------------------------
# Parametric Curve Helpers (Arteries 1 & 2 + Loop Bridges)
# ---------------------------------------------------------------------------
func _bridge_main_point(t: float) -> Vector3:
	var u: float = clampf(t, 0.0, 1.0)
	var omt: float = 1.0 - u
	return omt * omt * BRIDGE_P0 + 2.0 * omt * u * BRIDGE_PC + u * u * BRIDGE_P1


func _bridge_main_tangent_xz(t: float) -> Vector3:
	var u: float = clampf(t, 0.0, 1.0)
	var d: Vector3 = 2.0 * (1.0 - u) * (BRIDGE_PC - BRIDGE_P0) + 2.0 * u * (BRIDGE_P1 - BRIDGE_PC)
	d.y = 0.0
	return d.normalized() if d.length_squared() > 1e-6 else Vector3(0.0, 0.0, 1.0)


func _nearest_bridge_main_t_and_dist(x: float, z: float) -> Vector2:
	var best_t: float = 0.0
	var best_d2: float = 1e12
	var steps: int = 16
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var p: Vector3 = _bridge_main_point(t)
		var d2: float = (x - p.x) * (x - p.x) + (z - p.z) * (z - p.z)
		if d2 < best_d2:
			best_d2 = d2
			best_t = t
	var t_lo: float = maxf(0.0, best_t - 0.07)
	var t_hi: float = minf(1.0, best_t + 0.07)
	for j: int in range(13):
		var t2: float = lerpf(t_lo, t_hi, float(j) / 12.0)
		var p2: Vector3 = _bridge_main_point(t2)
		var d2: float = (x - p2.x) * (x - p2.x) + (z - p2.z) * (z - p2.z)
		if d2 < best_d2:
			best_d2 = d2
			best_t = t2
	return Vector2(best_t, sqrt(best_d2))


func _causeway_point(t: float) -> Vector3:
	var u: float = clampf(t, 0.0, 1.0)
	var omt: float = 1.0 - u
	var omt2: float = omt * omt
	var u2: float = u * u
	# Cubic Bezier passing cleanly through Q0 -> Q3 with mid bend near Q1/Q2
	var c1: Vector3 = CAUSEWAY_Q0 + (CAUSEWAY_Q1 - CAUSEWAY_Q0) * 1.15
	var c2: Vector3 = CAUSEWAY_Q3 + (CAUSEWAY_Q2 - CAUSEWAY_Q3) * 1.15
	var p: Vector3 = omt2 * omt * CAUSEWAY_Q0 + 3.0 * omt2 * u * c1 + 3.0 * omt * u2 * c2 + u2 * u * CAUSEWAY_Q3
	# Monotonic smooth elevation from 0.06 -> 0.85
	var sm: float = u * u * (3.0 - 2.0 * u)
	p.y = lerpf(CAUSEWAY_Q0.y, CAUSEWAY_Q3.y, 0.65 * u + 0.35 * sm)
	return p


func _causeway_tangent_xz(t: float) -> Vector3:
	var dt: float = 0.005
	var p0: Vector3 = _causeway_point(maxf(0.0, t - dt))
	var p1: Vector3 = _causeway_point(minf(1.0, t + dt))
	var d: Vector3 = Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	return d.normalized() if d.length_squared() > 1e-6 else Vector3(0.0, 0.0, 1.0)


func _nearest_causeway_t_and_dist(x: float, z: float) -> Vector2:
	var best_t: float = 0.0
	var best_d2: float = 1e12
	var steps: int = 16
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var p: Vector3 = _causeway_point(t)
		var d2: float = (x - p.x) * (x - p.x) + (z - p.z) * (z - p.z)
		if d2 < best_d2:
			best_d2 = d2
			best_t = t
	var t_lo: float = maxf(0.0, best_t - 0.07)
	var t_hi: float = minf(1.0, best_t + 0.07)
	for j: int in range(13):
		var t2: float = lerpf(t_lo, t_hi, float(j) / 12.0)
		var p2: Vector3 = _causeway_point(t2)
		var d2: float = (x - p2.x) * (x - p2.x) + (z - p2.z) * (z - p2.z)
		if d2 < best_d2:
			best_d2 = d2
			best_t = t2
	return Vector2(best_t, sqrt(best_d2))


func _segment_t_and_dist_xz(x: float, z: float, p0: Vector3, p1: Vector3) -> Vector2:
	var a: Vector2 = Vector2(p0.x, p0.z)
	var b: Vector2 = Vector2(p1.x, p1.z)
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 1e-6:
		return Vector2(0.0, Vector2(x, z).distance_to(a))
	var t: float = (Vector2(x, z) - a).dot(ab) / l2
	var proj: Vector2 = a + ab * clampf(t, 0.0, 1.0)
	return Vector2(t, Vector2(x, z).distance_to(proj))


# ---------------------------------------------------------------------------
# 1. Artery 1 — `SouthSeaBridge_Main` (14-Segment Arched Stone & Timber Bridge)
# ---------------------------------------------------------------------------
func _build_artery1_south_sea_bridge() -> void:
	var g: Node3D = _make_group("SouthSeaBridge_Main")
	var n_segs: int = 14
	var half_w: float = BRIDGE_WIDTH * 0.5
	var deck_thick: float = 0.44

	# CargoPier_Center tip axis (ang = 96 deg -> local +Z = (-0.1045, 0, +0.9945), right = (+0.9945, 0, +0.1045))
	var pier_ang_rad: float = deg_to_rad(96.0)
	var pier_fwd: Vector3 = Vector3(cos(pier_ang_rad), 0.0, sin(pier_ang_rad))
	var pier_right: Vector3 = Vector3(sin(pier_ang_rad), 0.0, -cos(pier_ang_rad))
	var pier_tip_ctr: Vector3 = pier_fwd * 127.04
	pier_tip_ctr.y = PIER_TOP_Y

	# Recessed timber transition beam strictly 0.030m below pier & deck top -> 0 Z-fighting!
	_mats.add_solid_prop_box(
		g, "SouthBridge_PierSeamBeam",
		Vector3(pier_tip_ctr.x, PIER_TOP_Y - 0.14, pier_tip_ctr.z),
		Vector3(5.05, 0.22, 0.64), Vector3(0.0, -6.0, 0.0),
		"timber_beam_dark", 2.0, Color(0.86, 0.80, 0.72), 0, true
	)

	for si: int in range(n_segs):
		var t0: float = float(si) / float(n_segs)
		var t1: float = float(si + 1) / float(n_segs)
		var gap_t: float = 0.00018
		var ta: float = t0 if si == 0 else (t0 + gap_t)
		var tb: float = t1 if si == n_segs - 1 else (t1 - gap_t)

		var pa: Vector3 = pier_tip_ctr if si == 0 else _bridge_main_point(ta)
		var pb: Vector3 = _bridge_main_point(tb)
		var ra: Vector3 = pier_right if si == 0 else Vector3.UP.cross(_bridge_main_tangent_xz(ta)).normalized()
		var rb: Vector3 = Vector3(1.0, 0.0, 0.0) if si == n_segs - 1 else Vector3.UP.cross(_bridge_main_tangent_xz(tb)).normalized()
		var hwa: float = 2.48 if si == 0 else half_w
		var hwb: float = half_w

		# Main walkable stone & timber deck prism (LAYER_WALKABLE)
		_add_oriented_deck_prism(
			g, "SouthBridge_BridgeDeck_%d" % si,
			pa, pb, ra, rb, -hwa, hwa, -hwb, hwb,
			0.0, -deck_thick,
			"r36_outskirts_cobble_road", 3.6, Color(1.02, 1.00, 0.95), LAYER_WALKABLE
		)

		# Side stone curbs & parapet guardrails (strictly outside deck width -> 0 ZF!)
		for sgn: float in [-1.0, 1.0]:
			var tag: String = "W" if sgn < 0.0 else "E"
			var in_a: float = sgn * (hwa + 0.03)
			var out_a: float = sgn * (hwa + 0.35)
			var in_b: float = sgn * (hwb + 0.03)
			var out_b: float = sgn * (hwb + 0.35)
			var l0a: float = minf(in_a, out_a)
			var r0a: float = maxf(in_a, out_a)
			var l0b: float = minf(in_b, out_b)
			var r0b: float = maxf(in_b, out_b)
			_add_oriented_deck_prism(
				g, "SouthBridge_Guardrail_%s_%d" % [tag, si],
				pa, pb, ra, rb, l0a, r0a, l0b, r0b,
				0.84, -0.52,
				"r36_ruins_carved_stone", 2.8, Color(0.95, 0.93, 0.88), LAYER_SOLID | LAYER_GUARDRAIL
			)

	# 3 Massive Stone Masonry Piers at t = 0.25, 0.50, 0.75 descending to FOUNDATION_Y (-4.15m)
	var pier_ts: Array[float] = [0.25, 0.50, 0.75]
	for pi: int in range(pier_ts.size()):
		var pt: float = pier_ts[pi]
		var pp: Vector3 = _bridge_main_point(pt)
		var pfwd: Vector3 = _bridge_main_tangent_xz(pt)
		var pyaw: float = rad_to_deg(atan2(pfwd.x, pfwd.z))
		var top_y: float = pp.y - deck_thick - 0.04
		var pier_h: float = maxf(1.2, top_y - FOUNDATION_Y)
		_mats.add_solid_prop_box(
			g, "SouthBridge_StonePier_%d" % pi,
			Vector3(pp.x, FOUNDATION_Y + pier_h * 0.5, pp.z),
			Vector3(BRIDGE_WIDTH + 1.20, pier_h, 2.15),
			Vector3(0.0, pyaw, 0.0), "r36_ruins_carved_stone", 3.4, Color(0.88, 0.87, 0.84), LAYER_SOLID, true
		)
		# Pointed cutwater caps on east & west pier flanks (y_bot offset +0.04m from FOUNDATION_Y -> 0 ZF!)
		var pright: Vector3 = Vector3.UP.cross(pfwd).normalized()
		for sgn_cw: float in [-1.0, 1.0]:
			var cw_pos: Vector3 = Vector3(pp.x, FOUNDATION_Y + 0.04, pp.z) + pright * (sgn_cw * (half_w + 0.78))
			_mats.add_solid_cylinder(
				g, "SouthBridge_Cutwater_%d_%s" % [pi, "W" if sgn_cw < 0.0 else "E"],
				cw_pos, 0.92, maxf(1.0, WATER_Y + 0.95 - (FOUNDATION_Y + 0.04)),
				"water_stone_moss", 8, 2.8, Color(0.76, 0.80, 0.78), LAYER_SOLID, true
			)
		_record_audit("r38_south_bridge_pier_%d" % pi, "landmark", Vector3(pp.x, pp.y, pp.z), Vector3(6.8, pier_h, 2.2), FOUNDATION_Y, g)

	# 6 Warm Lantern Posts + Coastal Teal-Gold Banners (3 sparse OmniLight3Ds!)
	var lamp_ts: Array[float] = [0.22, 0.50, 0.78]
	for li: int in range(lamp_ts.size()):
		var lt: float = lamp_ts[li]
		var lp: Vector3 = _bridge_main_point(lt)
		var lfwd: Vector3 = _bridge_main_tangent_xz(lt)
		var lright: Vector3 = Vector3.UP.cross(lfwd).normalized()
		var lyaw: float = rad_to_deg(atan2(lfwd.x, lfwd.z))
		for side_idx: int in range(2):
			var sgn_l: float = -1.0 if side_idx == 0 else 1.0
			var lpos: Vector3 = lp + lright * (sgn_l * (half_w + 0.22)) + Vector3(0.0, 0.84, 0.0)
			var give_light: bool = (side_idx == (li % 2))
			_add_coastal_lantern_post(
				g, "SouthBridge_LanternPost_%d_%s" % [li, "W" if sgn_l < 0.0 else "E"],
				lpos, lyaw + (-90.0 if sgn_l > 0.0 else 90.0),
				give_light, 1.55, 14.0, float(li) * 1.1 + float(side_idx) * 0.4, 2.25
			)
			# Clean 3-piece non-coplanar coastal teal-gold banner hung outward from parapet pillar (0 ZF!)
			var bpos: Vector3 = lp + lright * (sgn_l * (half_w + 0.54)) + Vector3(0.0, 1.25, 0.0)
			var bn: Node3D = Node3D.new()
			bn.name = "SouthBridge_Banner_%d_%d" % [li, side_idx]
			bn.position = bpos
			bn.rotation_degrees.y = lyaw + (90.0 if sgn_l > 0.0 else -90.0)
			g.add_child(bn)
			_mats.add_solid_prop_box(bn, "Banner_Crossbar", Vector3(0.0, 0.62, 0.0), Vector3(0.76, 0.08, 0.08), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, 0, true)
			_mats.add_solid_prop_box(bn, "Banner_Cloth", Vector3(0.0, -0.08, 0.0), Vector3(0.64, 1.28, 0.05), Vector3.ZERO, "awning_teal_gold", 1.6, Color(0.98, 1.03, 0.98), 0, true)
			_mats.add_solid_prop_box(bn, "Banner_CrestF", Vector3(0.0, 0.04, 0.052), Vector3(0.22, 0.22, 0.03), Vector3(0.0, 0.0, 45.0), "plaster_warm_ochre", 0.6, Color(1.30, 1.08, 0.44), 0, true)
			_mats.add_solid_prop_box(bn, "Banner_CrestB", Vector3(0.0, 0.04, -0.052), Vector3(0.22, 0.22, 0.03), Vector3(0.0, 0.0, 45.0), "plaster_warm_ochre", 0.6, Color(1.30, 1.08, 0.44), 0, true)

	_bridge_count += 1


# ---------------------------------------------------------------------------
# 2. Artery 2 — `LowTide_SandbarCauseway` (Golden Sandbar + 4.4m Timber Boardwalk)
# ---------------------------------------------------------------------------
func _build_artery2_low_tide_sandbar_causeway() -> void:
	var g: Node3D = _make_group("LowTide_SandbarCauseway")
	var n_segs: int = 12
	var sand_half_w: float = 4.20
	var deck_half_w: float = 2.20

	# CargoPier_East tip axis (ang = 75 deg -> fwd = (cos75, 0, sin75), right = (sin75, 0, -cos75))
	var east_rad: float = deg_to_rad(75.0)
	var east_fwd: Vector3 = Vector3(cos(east_rad), 0.0, sin(east_rad))
	var east_right: Vector3 = Vector3(sin(east_rad), 0.0, -cos(east_rad))
	var east_tip_ctr: Vector3 = east_fwd * 125.54
	east_tip_ctr.y = PIER_TOP_Y

	# Recessed timber seam beam beneath CargoPier_East tip (0.030m below deck -> 0 ZF!)
	_mats.add_solid_prop_box(
		g, "Causeway_PierSeamBeam",
		Vector3(east_tip_ctr.x, PIER_TOP_Y - 0.14, east_tip_ctr.z),
		Vector3(4.55, 0.22, 0.60), Vector3(0.0, 15.0, 0.0),
		"timber_beam_dark", 2.0, Color(0.86, 0.80, 0.72), 0, true
	)

	# 13 Golden Sandbar Embankment segments (offset count vs 12 boardwalk segments so end-caps NEVER align -> 0 ZF!)
	var n_sand: int = 13
	for ssi: int in range(n_sand):
		var st0: float = float(ssi) / float(n_sand)
		var st1: float = float(ssi + 1) / float(n_sand)
		var sta: float = (st0 + 0.002) if ssi == 0 else (st0 + 0.0003)
		var stb: float = (st1 - 0.008) if ssi == n_sand - 1 else (st1 - 0.0003)
		var spa: Vector3 = east_tip_ctr if ssi == 0 else _causeway_point(sta)
		var spb: Vector3 = _causeway_point(stb)
		var sra: Vector3 = east_right if ssi == 0 else Vector3.UP.cross(_causeway_tangent_xz(sta)).normalized()
		var srb: Vector3 = Vector3.UP.cross(_causeway_tangent_xz(stb)).normalized()
		var s_hwa: float = 3.20 if ssi == 0 else sand_half_w
		var sand_pa: Vector3 = Vector3(spa.x, spa.y - 0.052, spa.z)
		var sand_pb: Vector3 = Vector3(spb.x, spb.y - 0.052, spb.z)
		_add_oriented_grounded_prism(
			g, "Causeway_Sandbar_Slab_%d" % ssi,
			sand_pa, sand_pb, sra, srb, -s_hwa, s_hwa, -sand_half_w, sand_half_w,
			FOUNDATION_Y + 0.04,
			"r36_outskirts_dirt_edge", 4.2, Color(1.24, 1.15, 0.91), LAYER_WALKABLE
		)

	for si: int in range(n_segs):
		var t0: float = float(si) / float(n_segs)
		var t1: float = float(si + 1) / float(n_segs)
		var gap_t: float = 0.00030
		var ta: float = t0 if si == 0 else (t0 + gap_t)
		var tb: float = (t1 - 0.004) if si == n_segs - 1 else (t1 - gap_t)

		var pa: Vector3 = east_tip_ctr if si == 0 else _causeway_point(ta)
		var pb: Vector3 = _causeway_point(tb)
		var ra: Vector3 = east_right if si == 0 else Vector3.UP.cross(_causeway_tangent_xz(ta)).normalized()
		var rb: Vector3 = Vector3(1.0, 0.0, 0.0) if si == n_segs - 1 else Vector3.UP.cross(_causeway_tangent_xz(tb)).normalized()
		var d_hwa: float = 2.18 if si == 0 else deck_half_w

		# 4.4m-wide weathered timber boardwalk deck (top at pa.y..pb.y, bottom 0.048m below top -> strictly above sandbar -0.052m -> 0 ZF!)
		_add_oriented_deck_prism(
			g, "Causeway_Boardwalk_BridgeDeck_%d" % si,
			pa, pb, ra, rb, -d_hwa, d_hwa, -deck_half_w, deck_half_w,
			0.0, -0.048,
			"harbor_wood_pier", 3.0, Color(0.98, 0.92, 0.84), LAYER_WALKABLE
		)

		# Low driftwood bollards & rope rails along boardwalk flanks
		if si >= 1 and si <= n_segs - 1:
			var pm: Vector3 = pa.lerp(pb, 0.5)
			var rm: Vector3 = (ra + rb).normalized()
			for sgn_b: float in [-1.0, 1.0]:
				var bp: Vector3 = pm + rm * (sgn_b * (deck_half_w + 0.24))
				_mats.add_solid_cylinder(
					g, "Causeway_Guardrail_Bollard_%d_%s" % [si, "W" if sgn_b < 0.0 else "E"],
					Vector3(bp.x, bp.y - 0.14, bp.z), 0.14, 0.88,
					"timber_beam_dark", 8, 1.5, Color(0.82, 0.76, 0.68), LAYER_SOLID | LAYER_GUARDRAIL, true
				)

		# Glowing coral clusters nestled along shallow tide edges (strictly outside 4.4m boardwalk!)
		if si in [2, 4, 6, 8, 10]:
			var sgn_c: float = 1.0 if (si % 4 == 2) else -1.0
			var cpos: Vector3 = pa.lerp(pb, 0.5) + ra * (sgn_c * 3.55) + Vector3(0.0, -0.06, 0.0)
			_add_coral_cluster(g, "Causeway_Coral_%d" % si, cpos, 0.85 + 0.10 * float(si % 3), float(si) * 47.0, (si % 4 == 2))

	# 2 warm driftwood lantern posts lighting the sandbar curve
	for l_idx: int in range(2):
		var lt: float = 0.34 if l_idx == 0 else 0.72
		var lp: Vector3 = _causeway_point(lt)
		var lfwd: Vector3 = _causeway_tangent_xz(lt)
		var lright: Vector3 = Vector3.UP.cross(lfwd).normalized()
		var lyaw: float = rad_to_deg(atan2(lfwd.x, lfwd.z))
		var sgn_cl: float = 1.0 if l_idx == 0 else -1.0
		_add_coastal_lantern_post(
			g, "Causeway_LanternPost_%d" % l_idx,
			lp + lright * (sgn_cl * (deck_half_w + 0.48)) + Vector3(0.0, -0.04, 0.0),
			lyaw + (-90.0 if sgn_cl > 0.0 else 90.0),
			true, 1.45, 13.5, 0.6 + float(l_idx) * 1.4, 2.35
		)

	_bridge_count += 1


# ---------------------------------------------------------------------------
# 3. Zone S1 — 「潮汐白沙湾与沉船浅滩」 (`z = +166.5..+214, x = -46..+46, Y = 0.85m`)
# ---------------------------------------------------------------------------
func _build_zone_s1_white_sand_bay() -> void:
	var g: Node3D = _make_group("ZoneS1_WhiteSandBay")
	var sand_tint: Color = Color(1.26, 1.18, 0.96)

	# Disjoint sunlit sand slabs + recessed coastal stone retaining base (0 ZF!)
	_add_coastal_terrace_box(g, "S1_WestBeachNorth_TerraceGround", -45.96, -12.04, 168.00, 198.96, FOUNDATION_Y, S1_BEACH_Y, "r36_outskirts_dirt_edge", sand_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S1_WestBeachMid_TerraceGround",   -35.96, -12.04, 199.00, 214.00, FOUNDATION_Y, S1_BEACH_Y, "r36_outskirts_dirt_edge", sand_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S1_WestBeachSouth_TerraceGround", -45.96, -36.00, 207.04, 214.00, FOUNDATION_Y, S1_BEACH_Y, "r36_outskirts_dirt_edge", sand_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S1_CenterBeach_TerraceGround",    -12.00,  18.00, 166.50, 214.00, FOUNDATION_Y, S1_BEACH_Y, "r36_outskirts_dirt_edge", sand_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S1_EastBeachNorth_TerraceGround",  18.04,  45.96, 171.00, 198.96, FOUNDATION_Y, S1_BEACH_Y, "r36_outskirts_dirt_edge", sand_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S1_EastBeachMid_TerraceGround",    18.04,  35.96, 199.00, 214.00, FOUNDATION_Y, S1_BEACH_Y, "r36_outskirts_dirt_edge", sand_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S1_EastBeachSouth_TerraceGround",  36.00,  45.96, 207.04, 214.00, FOUNDATION_Y, S1_BEACH_Y, "r36_outskirts_dirt_edge", sand_tint, LAYER_WALKABLE)

	# Recessed sand seam fillers (0.030m below S1_BEACH_Y -> 0 ZF!)
	for sp: Array in [
		["S1_SeamW", -12.06, -11.98, 168.10, 213.90],
		["S1_SeamE",  17.98,  18.06, 171.10, 213.90],
		["S1_SeamWM", -35.90, -12.10, 198.94, 199.02],
		["S1_SeamEM",  18.10,  35.90, 198.94, 199.02],
	]:
		var smi: MeshInstance3D = _add_uv_box(
			g, str(sp[0]), float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]),
			S1_BEACH_Y - 0.16, S1_BEACH_Y - 0.030, "r36_outskirts_dirt_edge", 4.4, sand_tint, 0, true
		)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Central Cobble Crossroads (sits cleanly ON TOP of beach y = S1_BEACH_Y..S1_COBBLE_Y -> 0 vertical & 0 horizontal ZF!)
	_add_uv_box(g, "S1_MainRoad_CobblePath",  -3.80,  4.60, 166.50, 213.96, S1_BEACH_Y, S1_COBBLE_Y, "r36_outskirts_cobble_road", 3.8, Color(1.02, 1.00, 0.94), LAYER_WALKABLE, true)
	_add_uv_box(g, "S1_WestRoad_CobblePath", -35.96, -3.84, 199.00, 207.00, S1_BEACH_Y, S1_COBBLE_Y, "r36_outskirts_cobble_road", 3.8, Color(1.02, 1.00, 0.94), LAYER_WALKABLE, true)
	_add_uv_box(g, "S1_EastRoad_CobblePath",   4.64, 35.96, 199.00, 207.00, S1_BEACH_Y, S1_COBBLE_Y, "r36_outskirts_cobble_road", 3.8, Color(1.02, 1.00, 0.94), LAYER_WALKABLE, true)

	# Natural coastal seawall rock ledges strictly 0.04m OUTSIDE beach rims & y_bot offset +0.04m -> 0 ZF!
	for sw: Array in [
		["S1_Seawall_NW",   -45.60, -12.40, 167.26, 167.94, FOUNDATION_Y + 0.04, 0.72],
		["S1_Seawall_NMid",   5.20,  17.80, 165.76, 166.44, FOUNDATION_Y + 0.04, 0.72],
		["S1_Seawall_NE",    38.20,  45.60, 170.26, 170.94, FOUNDATION_Y + 0.04, 0.72],
		["S1_Seawall_SW",   -45.60,  -6.20, 214.06, 214.74, FOUNDATION_Y + 0.04, 0.74],
		["S1_Seawall_SE",     6.20,  45.60, 214.06, 214.74, FOUNDATION_Y + 0.04, 0.74],
	]:
		_add_uv_box(g, str(sw[0]), float(sw[1]), float(sw[2]), float(sw[3]), float(sw[4]), float(sw[5]), float(sw[6]), "r36_outskirts_cliff_rock", 4.0, Color(0.88, 0.87, 0.82), LAYER_SOLID, true)

	# Coastal boulders framing beach coves (strictly >= 5m clear of all waypoints!)
	for b_sp: Array in [
		["S1_CoveBoulder_NW", Vector3(-43.2, S1_BEACH_Y - 0.15, 170.2), Vector3(1.15, 1.05, 1.10), 22.0, true],
		["S1_CoveBoulder_NE", Vector3( 43.2, S1_BEACH_Y - 0.15, 173.2), Vector3(1.10, 1.00, 1.05), -34.0, false],
		["S1_CoveBoulder_SE", Vector3( 39.5, S1_BEACH_Y - 0.15, 211.8), Vector3(1.05, 0.95, 1.05), 48.0, false],
	]:
		_add_coastal_boulder(g, str(b_sp[0]), b_sp[1] as Vector3, b_sp[2] as Vector3, float(b_sp[3]), bool(b_sp[4]), S1_BEACH_Y)

	# Landmark: AncientShipwreck_Hull at (+16.0, 0.85, +187.0), yaw = -28 deg, pitch = 6 deg
	_build_ancient_shipwreck(g, Vector3(16.0, S1_BEACH_Y, 187.0))

	# Campfire Rest Outpost at (-15.0, 0.85, +177.5)
	_build_s1_campfire_outpost(g, Vector3(-15.0, S1_BEACH_Y, 177.5))

	# Waypost Sign at (-4.35, 0.85, +171.5) (west road edge, clear of bridge mouth)
	_build_waypost_sign(g, "S1_SouthBay_Waypost", Vector3(-4.35, S1_BEACH_Y, 171.5), 18.0)


func _build_ancient_shipwreck(parent: Node3D, pos: Vector3) -> void:
	var ship: Node3D = Node3D.new()
	ship.name = "AncientShipwreck_Hull"
	ship.position = pos
	ship.rotation_degrees = Vector3(6.0, -28.0, -7.0)
	parent.add_child(ship)

	# Timber keel, wide weathered hull sides, sunken deck, raised stern cabin, bow prow
	_mats.add_solid_prop_box(ship, "Ship_Keel", Vector3(0.0, 0.10, 0.0), Vector3(2.20, 0.65, 9.40), Vector3.ZERO, "timber_beam_dark", 2.4, Color(0.76, 0.68, 0.60), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ship, "Ship_HullSideL", Vector3(-1.55, 1.15, 0.0), Vector3(0.36, 1.55, 8.60), Vector3(0.0, 0.0, 12.0), "harbor_wood_pier", 2.4, Color(0.84, 0.76, 0.66), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ship, "Ship_HullSideR", Vector3( 1.55, 1.15, 0.0), Vector3(0.36, 1.55, 8.60), Vector3(0.0, 0.0, -12.0), "harbor_wood_pier", 2.4, Color(0.84, 0.76, 0.66), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ship, "Ship_HullDeck", Vector3(0.0, 1.05, 0.20), Vector3(2.70, 0.24, 7.60), Vector3.ZERO, "wood_planks_oak", 2.2, Color(0.88, 0.80, 0.68), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ship, "Ship_Prow", Vector3(0.0, 1.35, 4.75), Vector3(1.25, 1.55, 1.65), Vector3(0.0, 0.0, 0.0), "timber_beam_dark", 2.0, Color(0.78, 0.70, 0.62), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ship, "Ship_Bowsprit", Vector3(0.0, 2.30, 6.20), Vector3(0.22, 0.22, 3.10), Vector3(-16.0, 0.0, 0.0), "timber_beam_dark", 1.8, Color(0.78, 0.72, 0.64), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ship, "Ship_SternCabin", Vector3(0.0, 2.05, -2.95), Vector3(2.65, 1.65, 2.45), Vector3.ZERO, "wood_oak_furniture", 2.2, Color(0.86, 0.76, 0.64), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ship, "Ship_SternRoof", Vector3(0.0, 2.98, -2.95), Vector3(2.90, 0.20, 2.70), Vector3.ZERO, "timber_beam_dark", 2.0, Color(0.76, 0.68, 0.60), LAYER_SOLID, true)

	# Snapped mainmast + tilted yardarm + tattered cream canvas sail (*Sail*)
	_mats.add_solid_cylinder(ship, "Ship_BrokenMast", Vector3(0.0, 1.12, 0.75), 0.20, 5.40, "timber_beam_dark", 8, 2.2, Color(0.74, 0.66, 0.58), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ship, "Ship_YardArm", Vector3(0.15, 5.45, 0.95), Vector3(4.20, 0.16, 0.16), Vector3(0.0, 8.0, -14.0), "timber_beam_dark", 1.8, Color(0.76, 0.68, 0.60), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ship, "Ship_TatteredSail", Vector3(0.20, 3.85, 1.10), Vector3(3.60, 2.80, 0.08), Vector3(6.0, 8.0, -14.0), "plaster_warm_ochre", 2.0, Color(1.06, 1.00, 0.88), 0, true)

	# Grounded fallen upper spar, ship anchor & maritime supply barrels/crates beside the hull
	_mats.add_solid_prop_box(parent, "Ship_FallenSpar", pos + Vector3(-3.80, 0.20, -2.80), Vector3(0.24, 0.24, 4.40), Vector3(0.0, 34.0, 0.0), "timber_beam_dark", 1.8, Color(0.76, 0.68, 0.60), LAYER_SOLID, true)
	_add_collided_anchor_rope(parent, "Ship_AnchorRope", pos + Vector3(-4.10, 0.0, 2.90), 1.25, 42.0)
	_add_collided_fish_barrel(parent, "Ship_Barrel_A", pos + Vector3(-2.60, 0.0, 4.30), 1.00, 18.0)
	_mats.add_solid_prop_box(parent, "Ship_CargoCrate_A", pos + Vector3(-1.35, 0.44, 4.80), Vector3(0.92, 0.88, 0.92), Vector3(0.0, 24.0, 0.0), "market_fruit_crates", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(parent, "Ship_CargoCrate_B", pos + Vector3(-1.45, 1.18, 4.75), Vector3(0.62, 0.60, 0.62), Vector3(0.0, -16.0, 0.0), "market_fruit_crates", 1.4, Color(0.96, 0.92, 0.86), LAYER_SOLID, true)

	_record_audit("r38_ancient_shipwreck", "landmark", pos, Vector3(4.5, 6.5, 10.5), pos.y, ship)


func _build_s1_campfire_outpost(parent: Node3D, camp_pos: Vector3) -> void:
	var cf: Node3D = Node3D.new()
	cf.name = "S1_CampfireOutpost"
	cf.position = camp_pos
	parent.add_child(cf)

	for si: int in range(8):
		var ang: float = float(si) * TAU / 8.0
		var sp: Vector3 = Vector3(cos(ang) * 0.84, 0.16, sin(ang) * 0.84)
		_mats.add_solid_prop_box(cf, "CampStone_%d" % si, sp, Vector3(0.42, 0.34, 0.36), Vector3(0.0, -rad_to_deg(ang), 0.0), "r36_ruins_carved_stone", 1.4, Color(0.86, 0.84, 0.78), LAYER_SOLID, true)

	for li: int in range(3):
		var la: float = float(li) * 60.0 + 18.0
		_mats.add_solid_prop_box(cf, "CampLog_%d" % li, Vector3(0.0, 0.16 + float(li) * 0.055, 0.0), Vector3(1.04, 0.18, 0.18), Vector3(8.0, la, 0.0), "timber_beam_dark", 1.2, Color(0.56, 0.42, 0.34), LAYER_SOLID, true)

	var ember_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(1.52, 0.56, 0.14), false, false, 2.25, Color(1.0, 0.42, 0.08))
	var emb_mi: MeshInstance3D = MeshInstance3D.new()
	emb_mi.name = "CampfireEmberGlow"
	emb_mi.mesh = _build_disc_mesh(0.48, 0.10, 8, ember_mat)
	emb_mi.position = Vector3(0.0, 0.12, 0.0)
	emb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emb_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(emb_mi)
	_mats.mark_no_batch(emb_mi)

	var fl_mi: MeshInstance3D = MeshInstance3D.new()
	fl_mi.name = "CampfireFlame"
	fl_mi.mesh = _build_crossed_flame_mesh(_make_flame_mat())
	fl_mi.position = Vector3(0.0, 0.18, 0.0)
	fl_mi.scale = Vector3(0.88, 0.86, 0.88)
	fl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(fl_mi)
	_mats.mark_no_batch(fl_mi)
	_flame_plumes.append({"node": fl_mi, "base_pos": fl_mi.position, "phase": 0.38})

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = "CampfireWarmLight"
	ol.position = Vector3(0.0, 1.20, 0.0)
	ol.light_color = Color("#FFA44C")
	ol.light_energy = 2.40
	ol.omni_range = 13.5
	ol.omni_attenuation = 1.20
	ol.shadow_enabled = false
	cf.add_child(ol)
	_register_light(ol, true, 0.14, 0.5)

	# 2 timber log benches
	_mats.add_solid_prop_box(cf, "LogBench_East", Vector3(2.35, 0.24, 0.0), Vector3(0.46, 0.48, 1.85), Vector3(0.0, 8.0, 0.0), "wood_oak_furniture", 1.5, Color(0.88, 0.78, 0.66), LAYER_SOLID, true)
	_mats.add_solid_prop_box(cf, "LogBench_South", Vector3(-0.15, 0.24, 2.40), Vector3(1.85, 0.48, 0.46), Vector3(0.0, -10.0, 0.0), "wood_oak_furniture", 1.5, Color(0.88, 0.78, 0.66), LAYER_SOLID, true)

	# Striped blue-cream beach sun-canopy west-north of campfire
	var can_ctr: Vector3 = Vector3(-3.30, 0.0, -1.65)
	for px: float in [-1.55, 1.55]:
		for pz: float in [-1.25, 1.25]:
			var ph: float = 2.55 if pz < 0.0 else 2.25
			_mats.add_solid_cylinder(cf, "BeachCanopy_Post_%.0f_%.0f" % [px * 10.0, pz * 10.0], can_ctr + Vector3(px, 0.0, pz), 0.09, ph, "timber_beam_dark", 8, 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(cf, "BeachSun_Canopy", can_ctr + Vector3(0.0, 2.48, 0.0), Vector3(3.65, 0.12, 3.05), Vector3(7.0, 0.0, 0.0), "awning_blue_cream", 1.8, Color(1.04, 1.04, 1.02), 0, true)

	# Supply crates under canopy
	_mats.add_solid_prop_box(cf, "CampCrate_A", can_ctr + Vector3(-0.75, 0.40, -0.35), Vector3(0.82, 0.80, 0.82), Vector3(0.0, 14.0, 0.0), "market_fruit_crates", 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(cf, "CampCrate_B", can_ctr + Vector3( 0.25, 0.34, -0.55), Vector3(0.68, 0.68, 0.68), Vector3(0.0, -22.0, 0.0), "market_fruit_crates", 1.4, Color(0.95, 0.92, 0.86), LAYER_SOLID, true)

	# Central solid stone fire-pit core collider (prevents walking inside campfire & satisfies G_COLLISION_V2)
	var pit_body: StaticBody3D = StaticBody3D.new()
	pit_body.name = "CampfirePit_Col"
	pit_body.collision_layer = LAYER_SOLID
	pit_body.collision_mask = 0
	var pit_cs: CollisionShape3D = CollisionShape3D.new()
	var pit_cy: CylinderShape3D = CylinderShape3D.new()
	pit_cy.radius = 0.72
	pit_cy.height = 0.56
	pit_cs.shape = pit_cy
	pit_cs.position = Vector3(0.0, 0.28, 0.0)
	pit_body.add_child(pit_cs)
	cf.add_child(pit_body)

	_record_audit("r38_s1_campfire_outpost", "landmark", camp_pos, Vector3(6.8, 2.7, 5.2), camp_pos.y, cf)


func _build_waypost_sign(parent: Node3D, sname: String, pos: Vector3, yaw_deg: float) -> void:
	var wp: Node3D = Node3D.new()
	wp.name = sname
	wp.position = pos
	wp.rotation_degrees.y = yaw_deg
	parent.add_child(wp)
	_mats.add_solid_prop_box(wp, "WaypostPlinth", Vector3(0.0, 0.18, 0.0), Vector3(0.56, 0.36, 0.56), Vector3.ZERO, "curb_stone", 1.6, Color(0.94, 0.92, 0.86), LAYER_SOLID, true)
	_mats.add_solid_cylinder(wp, "WaypostPost", Vector3(0.0, 0.34, 0.0), 0.09, 2.35, "timber_beam_dark", 8, 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(wp, "Waypost_SignBoardA", Vector3(0.42, 2.24, 0.0), Vector3(1.12, 0.34, 0.08), Vector3(0.0, 12.0, 0.0), "wood_oak_furniture", 1.2, Color(1.02, 0.94, 0.78), 0, true)
	_mats.add_solid_prop_box(wp, "Waypost_SignBoardB", Vector3(-0.38, 1.84, 0.0), Vector3(1.06, 0.32, 0.08), Vector3(0.0, -14.0, 0.0), "wood_oak_furniture", 1.2, Color(0.96, 0.88, 0.74), 0, true)
	_record_audit("r38_waypost_sign", "prop", pos, Vector3(1.2, 2.7, 0.6), pos.y, wp)


# ---------------------------------------------------------------------------
# 4. Zone S2 — 「翠屿渔村与观海栈台」 (`Y = 3.60m` village & `7.20m` overlook)
# ---------------------------------------------------------------------------
func _build_zone_s2_fishing_village_and_overlook() -> void:
	var g: Node3D = _make_group("ZoneS2_FishingVillageOverlook")
	var grass_tint: Color = Color(0.95, 1.03, 0.92)

	# Smooth S1 -> S2 Stone Ramp (x = -36..-48, z = 199..207, Y = 0.885 -> 3.60m, width 8.0m)
	_add_sloped_x_slab(
		g, "S2_Access_Ramp",
		-47.96, -36.04, 199.00, 207.00, S2_VILLAGE_Y, S1_COBBLE_Y, FOUNDATION_Y + 0.04, FOUNDATION_Y + 0.04,
		"r36_outskirts_cobble_road", 3.6, Color(1.01, 0.99, 0.94), LAYER_WALKABLE
	)
	for sgn_r: float in [-1.0, 1.0]:
		var rz0: float = 199.04 if sgn_r < 0.0 else 206.64
		var rz1: float = 199.36 if sgn_r < 0.0 else 206.96
		_add_sloped_x_slab(
			g, "S2_AccessRamp_Guardrail_%s" % ("N" if sgn_r < 0.0 else "S"),
			-47.92, -36.08, rz0, rz1,
			S2_VILLAGE_Y + 0.82, S1_COBBLE_Y + 0.82, S2_VILLAGE_Y + 0.002, S1_COBBLE_Y + 0.002,
			"r36_ruins_carved_stone", 2.8, Color(0.92, 0.90, 0.86), LAYER_SOLID | LAYER_GUARDRAIL
		)

	# Disjoint emerald village terrace slabs (Y = 3.60m, cliff base to -4.15m)
	_add_coastal_terrace_box(g, "S2_VillageEastN_TerraceGround", -47.96, -46.00, 194.00, 198.96, FOUNDATION_Y, S2_VILLAGE_Y, "r36_outskirts_meadow_grass", grass_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S2_VillageEastS_TerraceGround", -47.96, -46.00, 207.04, 246.00, FOUNDATION_Y, S2_VILLAGE_Y, "r36_outskirts_meadow_grass", grass_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S2_VillageMain_TerraceGround",  -80.00, -48.00, 194.00, 233.96, FOUNDATION_Y, S2_VILLAGE_Y, "r36_outskirts_meadow_grass", grass_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S2_VillageSouth_TerraceGround", -65.96, -48.00, 234.00, 246.00, FOUNDATION_Y, S2_VILLAGE_Y, "r36_outskirts_meadow_grass", grass_tint, LAYER_WALKABLE)

	# Recessed grass seam fillers (0.030m below S2_VILLAGE_Y -> 0 ZF!)
	for sp: Array in [
		["S2_Seam_EastS", -48.04, -47.94, 207.10, 245.90],
		["S2_Seam_South", -65.90, -48.10, 233.94, 234.04],
	]:
		var smi: MeshInstance3D = _add_uv_box(
			g, str(sp[0]), float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]),
			S2_VILLAGE_Y - 0.16, S2_VILLAGE_Y - 0.030, "r36_outskirts_meadow_grass", 4.4, grass_tint, 0, true
		)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Wide Stone Stairs climbing Y = 3.60 -> 7.20m (`x = -74.0..-66.5, z = 224.0..234.0`)
	_build_stepped_stone_staircase(
		g, "S2_OverlookStairs", -74.00, -66.50, 224.00, 234.00,
		S2_VILLAGE_Y, S2_OVERLOOK_Y, 12
	)

	# Upper Sea-Overlook Terrace (`x = -88..-66, z = 234.04..254.00, Y = 7.20m`)
	_add_coastal_terrace_box(g, "S2_Overlook_TerraceGround", -88.00, -66.00, 234.04, 254.00, FOUNDATION_Y, S2_OVERLOOK_Y, "r36_outskirts_meadow_grass", Color(0.97, 1.04, 0.93), LAYER_WALKABLE)

	# Open North-Facing Timber Sea-Overlook Deck (`(-79.25, 7.235, 235.75)`, framing Windbell City!)
	_add_uv_box(g, "S2_OverlookDeck_BridgeDeck", -84.00, -74.50, 232.00, 239.50, S2_OVERLOOK_Y - 0.22, S2_OVERLOOK_Y + 0.035, "harbor_wood_pier", 3.0, Color(1.02, 0.96, 0.88), LAYER_WALKABLE, true)
	for px: float in [-83.50, -79.25, -75.00]:
		_mats.add_solid_cylinder(g, "S2_OverlookDeck_Pile_%.0f" % absf(px), Vector3(px, S2_VILLAGE_Y - 0.06, 232.35), 0.18, S2_OVERLOOK_Y - S2_VILLAGE_Y - 0.14, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_add_split_rail_fence(g, "S2_OverlookDeck_GuardrailN", Vector3(-83.85, S2_OVERLOOK_Y + 0.035, 232.18), Vector3(-74.65, S2_OVERLOOK_Y + 0.035, 232.18))
	_add_split_rail_fence(g, "S2_OverlookDeck_GuardrailW", Vector3(-83.85, S2_OVERLOOK_Y + 0.035, 232.55), Vector3(-83.85, S2_OVERLOOK_Y + 0.035, 239.35))
	_add_split_rail_fence(g, "S2_OverlookTerrace_GuardrailW", Vector3(-87.60, S2_OVERLOOK_Y, 234.40), Vector3(-87.60, S2_OVERLOOK_Y, 253.20))
	_add_split_rail_fence(g, "S2_OverlookTerrace_GuardrailS", Vector3(-87.20, S2_OVERLOOK_Y, 253.60), Vector3(-66.40, S2_OVERLOOK_Y, 253.60))

	# 3 Mediterranean Fishing Cottages (all >= 5m clear of ramps, chests, NPC & jelly_village_1!)
	_build_mediterranean_cottage(g, "S2_FishingCottage_North", Vector3(-57.5, S2_VILLAGE_Y, 200.5), 0.0,   7.4, 6.2, 3.6)
	_build_mediterranean_cottage(g, "S2_FishingCottage_West",  Vector3(-73.0, S2_VILLAGE_Y, 208.5), 90.0,  7.0, 6.0, 3.5)
	_build_mediterranean_cottage(g, "S2_FishingCottage_South", Vector3(-54.5, S2_VILLAGE_Y, 234.5), 180.0, 7.2, 6.0, 3.6)

	# Village life props: 2 wooden fish-drying racks, coiled nets/anchor, stacked fish barrels, small fishing jetty
	_build_fish_drying_rack(g, "S2_FishRack_East", Vector3(-50.5, S2_VILLAGE_Y, 209.0), 82.0)
	_build_fish_drying_rack(g, "S2_FishRack_West", Vector3(-75.2, S2_VILLAGE_Y, 217.5), -18.0)
	_add_collided_anchor_rope(g, "S2_VillageAnchorRope", Vector3(-50.8, S2_VILLAGE_Y, 216.2), 1.05, 28.0)
	_add_collided_fish_barrel(g, "S2_FishBarrel_A", Vector3(-53.2, S2_VILLAGE_Y, 204.6), 0.96, 15.0)
	_add_collided_fish_barrel(g, "S2_FishBarrel_B", Vector3(-52.2, S2_VILLAGE_Y, 205.2), 0.92, -32.0)
	_add_collided_fish_barrel(g, "S2_FishBarrel_C", Vector3(-68.6, S2_VILLAGE_Y, 211.8), 0.98, 44.0)

	# Small Timber Fishing Jetty jutting off West Edge (`x = -87.0..-80.04, z = 208.0..212.0, Y = 3.60m`)
	_add_uv_box(g, "S2_FishingJetty_BridgeDeck", -87.00, -80.04, 208.00, 212.00, S2_VILLAGE_Y - 0.28, S2_VILLAGE_Y, "harbor_wood_pier", 2.8, Color(0.98, 0.92, 0.84), LAYER_WALKABLE, true)
	for jx: float in [-86.60, -83.40]:
		for jz: float in [208.35, 211.65]:
			_mats.add_solid_cylinder(g, "S2_JettyPile_%.0f_%.0f" % [absf(jx), jz], Vector3(jx, FOUNDATION_Y, jz), 0.18, S2_VILLAGE_Y - 0.28 - FOUNDATION_Y, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_add_split_rail_fence(g, "S2_Jetty_GuardrailN", Vector3(-86.80, S2_VILLAGE_Y, 208.16), Vector3(-80.20, S2_VILLAGE_Y, 208.16))
	_add_split_rail_fence(g, "S2_Jetty_GuardrailS", Vector3(-86.80, S2_VILLAGE_Y, 211.84), Vector3(-80.20, S2_VILLAGE_Y, 211.84))

	# Warm village lantern posts (2 sparse OmniLight3Ds)
	_add_coastal_lantern_post(g, "S2_VillageLamp_Plaza", Vector3(-50.4, S2_VILLAGE_Y, 212.2), -90.0, true, 1.55, 13.5, 0.3, 2.50)
	_add_coastal_lantern_post(g, "S2_VillageLamp_Stairs", Vector3(-65.5, S2_VILLAGE_Y, 224.2), -45.0, true, 1.45, 12.5, 1.7, 2.50)
	_add_coastal_lantern_post(g, "S2_OverlookLamp", Vector3(-73.8, S2_OVERLOOK_Y, 236.5), 180.0, false, 1.30, 10.0, 2.4, 2.40)


func _build_mediterranean_cottage(
	parent: Node3D, cname: String, base_pos: Vector3, yaw_deg: float,
	w_m: float, d_m: float, wall_h: float
) -> void:
	var c: Node3D = Node3D.new()
	c.name = cname
	c.position = base_pos
	c.rotation_degrees.y = yaw_deg
	parent.add_child(c)

	var plinth_h: float = 0.44
	var body_h: float = wall_h - plinth_h
	var hw: float = w_m * 0.5
	var hd: float = d_m * 0.5

	# Stone plinth + crisp whitewashed plaster walls (LAYER_SOLID)
	_mats.add_solid_prop_box(c, "CottagePlinth", Vector3(0.0, plinth_h * 0.5, 0.0), Vector3(w_m + 0.16, plinth_h, d_m + 0.16), Vector3.ZERO, "r36_ruins_carved_stone", 2.6, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "CottageBody", Vector3(0.0, plinth_h + body_h * 0.5, 0.0), Vector3(w_m, body_h, d_m), Vector3.ZERO, "plaster_warm_ochre", 3.2, Color(1.15, 1.13, 1.08), LAYER_SOLID, true)

	# TRUE 3D Arched Door on front (+Z) wall via R30Kit (+0.065m Y lift so ThresholdSill bottom stays >=0.025m clear -> 0 ZF!)
	R30Kit.build_3d_static_door(c, _mats, "Cottage3DDoor", Vector3(0.0, plinth_h + 0.065, hd + 0.02), 1.48, 2.24, 0.0, "cottage", true)
	_mats.add_solid_prop_box(c, "Cottage_PorchStep", Vector3(0.0, 0.22, hd + 0.52), Vector3(1.88, 0.44, 0.88), Vector3.ZERO, "curb_stone", 2.0, Color(0.95, 0.93, 0.88), LAYER_WALKABLE, true)

	# Warm leaded windows + Mediterranean sea-blue wooden shutters on front and side walls
	var shutter_tint: Color = Color(0.46, 0.74, 1.08)
	for wx: float in [-hw * 0.54, hw * 0.54]:
		_mats.add_solid_prop_box(c, "Cottage_WindowGlass_F_%.0f" % (wx * 10.0), Vector3(wx, plinth_h + 1.55, hd + 0.05), Vector3(0.84, 1.02, 0.08), Vector3.ZERO, "window_warm_leaded", 1.0, Color(1.15, 1.04, 0.82), 0, true)
		_mats.add_solid_prop_box(c, "Cottage_ShutterFL_%.0f" % (wx * 10.0), Vector3(wx - 0.56, plinth_h + 1.55, hd + 0.07), Vector3(0.24, 1.04, 0.06), Vector3.ZERO, "roof_slate_blue", 1.2, shutter_tint, LAYER_SOLID, true)
		_mats.add_solid_prop_box(c, "Cottage_ShutterFR_%.0f" % (wx * 10.0), Vector3(wx + 0.56, plinth_h + 1.55, hd + 0.07), Vector3(0.24, 1.04, 0.06), Vector3.ZERO, "roof_slate_blue", 1.2, shutter_tint, LAYER_SOLID, true)

	for side_s: float in [-1.0, 1.0]:
		var sx: float = side_s * (hw + 0.05)
		_mats.add_solid_prop_box(c, "Cottage_WindowGlass_S_%d" % int(side_s), Vector3(sx, plinth_h + 1.55, 0.0), Vector3(0.08, 1.02, 0.92), Vector3.ZERO, "window_warm_leaded", 1.0, Color(1.15, 1.04, 0.82), 0, true)

	# Pitched Terracotta Roof (*Roof*, 2 sloped planes + ridge beam + stone chimney, 0 ZF!)
	var ridge_h: float = 1.65
	var slope_len: float = sqrt((hd + 0.58) * (hd + 0.58) + ridge_h * ridge_h)
	var pitch_deg: float = rad_to_deg(atan2(ridge_h, hd + 0.58))
	var roof_y_mid: float = wall_h + ridge_h * 0.5 + 0.14
	var roof_z_mid: float = (hd + 0.58) * 0.5
	_mats.add_solid_prop_box(c, "Cottage_RoofSlopeS", Vector3(0.0, roof_y_mid,  roof_z_mid), Vector3(w_m + 0.88, 0.18, slope_len), Vector3( pitch_deg, 0.0, 0.0), "roof_terracotta", 2.6, Color(1.06, 0.94, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "Cottage_RoofSlopeN", Vector3(0.0, roof_y_mid, -roof_z_mid), Vector3(w_m + 0.88, 0.18, slope_len), Vector3(-pitch_deg, 0.0, 0.0), "roof_terracotta", 2.6, Color(1.06, 0.94, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "Cottage_RoofRidge", Vector3(0.0, wall_h + ridge_h + 0.22, 0.0), Vector3(w_m + 0.96, 0.24, 0.30), Vector3.ZERO, "roof_terracotta", 1.8, Color(0.96, 0.82, 0.72), LAYER_SOLID, true)

	# Gable infill triangles on east & west walls (recessed slightly so 0 ZF with walls/roof!)
	for g_sgn: float in [-1.0, 1.0]:
		var gx: float = g_sgn * (hw - 0.10)
		var g_mi: MeshInstance3D = MeshInstance3D.new()
		g_mi.name = "Cottage_Gable_%s" % ("W" if g_sgn < 0.0 else "E")
		g_mi.mesh = _build_gable_prism_mesh(d_m - 0.08, ridge_h, 0.18, _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.12, 1.10, 1.05), false, false))
		g_mi.position = Vector3(gx, wall_h + 0.02, 0.0)
		g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		c.add_child(g_mi)
		_mats._register_mesh_for_batch(g_mi, true)

	# Stone chimney & wooden front sun pergola (*Pergola*)
	_mats.add_solid_prop_box(c, "Cottage_RoofChimney", Vector3(hw * 0.56, wall_h + 1.35, -hd * 0.34), Vector3(0.76, 1.90, 0.76), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.92, 0.89, 0.84), LAYER_SOLID, true)
	for px: float in [-hw * 0.42, hw * 0.42]:
		_mats.add_solid_cylinder(c, "Cottage_PergolaPost_%.0f" % (px * 10.0), Vector3(px, 0.0, hd + 1.65), 0.10, 3.06, "timber_beam_dark", 8, 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "Cottage_PergolaBeam", Vector3(0.0, 3.08, hd + 1.65), Vector3(w_m * 0.90, 0.14, 0.14), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, 0, true)
	for ri: int in range(5):
		var rx: float = lerpf(-hw * 0.40, hw * 0.40, float(ri) / 4.0)
		_mats.add_solid_prop_box(c, "Cottage_PergolaRafter_%d" % ri, Vector3(rx, 3.18, hd + 1.02), Vector3(0.10, 0.10, 1.48), Vector3.ZERO, "wood_oak_furniture", 1.4, Color(0.92, 0.84, 0.72), 0, true)

	_record_audit("r38_cottage_" + cname.to_lower(), "building", base_pos, Vector3(w_m, wall_h + ridge_h, d_m + 1.8), base_pos.y, c)


func _build_fish_drying_rack(parent: Node3D, rname: String, pos: Vector3, yaw_deg: float) -> void:
	var r: Node3D = Node3D.new()
	r.name = rname
	r.position = pos
	r.rotation_degrees.y = yaw_deg
	parent.add_child(r)
	for sx: float in [-1.10, 1.10]:
		_mats.add_solid_cylinder(r, "RackPost_%.0f" % (sx * 10.0), Vector3(sx, 0.0, 0.0), 0.08, 1.85, "timber_beam_dark", 8, 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(r, "Rack_Crossbeam", Vector3(0.0, 1.68, 0.0), Vector3(2.42, 0.10, 0.10), Vector3.ZERO, "wood_oak_furniture", 1.4, Color(0.90, 0.82, 0.70), 0, true)
	for fi: int in range(5):
		var fx: float = lerpf(-0.82, 0.82, float(fi) / 4.0)
		_mats.add_solid_prop_box(r, "Rack_SignFish_%d" % fi, Vector3(fx, 1.30, 0.02), Vector3(0.14, 0.46, 0.06), Vector3(0.0, 0.0, float(fi % 2) * 8.0 - 4.0), "roof_slate_blue", 0.8, Color(0.84, 0.96, 1.12), 0, true)
	var rack_body: StaticBody3D = StaticBody3D.new()
	rack_body.name = "FishRackBody_Col"
	rack_body.collision_layer = LAYER_SOLID
	rack_body.collision_mask = 0
	var rack_cs: CollisionShape3D = CollisionShape3D.new()
	var rack_bx: BoxShape3D = BoxShape3D.new()
	rack_bx.size = Vector3(2.26, 1.72, 0.36)
	rack_cs.shape = rack_bx
	rack_cs.position = Vector3(0.0, 0.86, 0.0)
	rack_body.add_child(rack_cs)
	r.add_child(rack_body)
	_record_audit("r38_" + rname.to_lower(), "prop", pos, Vector3(2.4, 1.9, 0.5), pos.y, r)


# ---------------------------------------------------------------------------
# 5. Zone S3 — 「珊瑚礁崖与海神灯塔堡」 (`Y = 4.80 -> 8.40 -> 12.00m`)
# ---------------------------------------------------------------------------
func _build_zone_s3_coral_cliff_and_lighthouse() -> void:
	var g: Node3D = _make_group("ZoneS3_CoralCliffLighthouse")
	var reef_tint: Color = Color(0.96, 1.00, 0.92)
	var coral_stone_tint: Color = Color(1.06, 0.95, 0.88)

	# S1 -> S3 Lower Coral-Stone Ramp (x = +36..+48, z = 199..207, Y = 0.885 -> 4.80m, width 8.0m)
	_add_sloped_x_slab(
		g, "S3_LowerAccess_Ramp",
		36.04, 47.96, 199.00, 207.00, S1_COBBLE_Y, S3_LOWER_Y, FOUNDATION_Y + 0.04, FOUNDATION_Y + 0.04,
		"r36_outskirts_cobble_road", 3.6, coral_stone_tint, LAYER_WALKABLE
	)
	for sgn_r: float in [-1.0, 1.0]:
		var rz0: float = 199.04 if sgn_r < 0.0 else 206.64
		var rz1: float = 199.36 if sgn_r < 0.0 else 206.96
		_add_sloped_x_slab(
			g, "S3_LowerRamp_Guardrail_%s" % ("N" if sgn_r < 0.0 else "S"),
			36.08, 47.92, rz0, rz1,
			S1_COBBLE_Y + 0.82, S3_LOWER_Y + 0.82, S1_COBBLE_Y + 0.002, S3_LOWER_Y + 0.002,
			"r36_ruins_carved_stone", 2.8, coral_stone_tint, LAYER_SOLID | LAYER_GUARDRAIL
		)

	# Disjoint Lower Reef Terrace slabs (Y = 4.80m)
	_add_coastal_terrace_box(g, "S3_LowerEntryN_TerraceGround",   46.00, 47.96, 194.00, 198.96, FOUNDATION_Y, S3_LOWER_Y, "r36_outskirts_meadow_grass", reef_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S3_LowerEntryS_TerraceGround",   46.00, 47.96, 207.04, 234.00, FOUNDATION_Y, S3_LOWER_Y, "r36_outskirts_meadow_grass", reef_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S3_LowerNorth_TerraceGround",    48.00, 82.00, 194.00, 213.96, FOUNDATION_Y, S3_LOWER_Y, "r36_outskirts_meadow_grass", reef_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S3_LowerWest_TerraceGround",     48.00, 55.96, 214.00, 234.00, FOUNDATION_Y, S3_LOWER_Y, "r36_outskirts_meadow_grass", reef_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S3_LowerNorthPkt_TerraceGround", 56.00, 65.96, 214.00, 215.96, FOUNDATION_Y, S3_LOWER_Y, "r36_outskirts_meadow_grass", reef_tint, LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S3_LowerSouthPkt_TerraceGround", 56.00, 65.96, 224.04, 234.00, FOUNDATION_Y, S3_LOWER_Y, "r36_outskirts_meadow_grass", reef_tint, LAYER_WALKABLE)

	# Mid Switchback Ramp (x = +56..+66, z = 216..224, Y = 4.80 -> 8.40m)
	_add_sloped_x_slab(
		g, "S3_MidSwitchback_Ramp",
		56.00, 65.96, 216.00, 224.00, S3_LOWER_Y, S3_MID_Y, FOUNDATION_Y + 0.04, FOUNDATION_Y + 0.04,
		"r36_outskirts_cobble_road", 3.6, coral_stone_tint, LAYER_WALKABLE
	)
	for sgn_m: float in [-1.0, 1.0]:
		var mz0: float = 216.04 if sgn_m < 0.0 else 223.64
		var mz1: float = 216.36 if sgn_m < 0.0 else 223.96
		_add_sloped_x_slab(
			g, "S3_MidRamp_Guardrail_%s" % ("N" if sgn_m < 0.0 else "S"),
			56.04, 65.92, mz0, mz1,
			S3_LOWER_Y + 0.80, S3_MID_Y + 0.80, S3_LOWER_Y + 0.002, S3_MID_Y + 0.002,
			"r36_ruins_carved_stone", 2.8, coral_stone_tint, LAYER_SOLID | LAYER_GUARDRAIL
		)

	# Mid Terrace (Y = 8.40m, disjoint around South Ramp)
	_add_coastal_terrace_box(g, "S3_MidMain_TerraceGround", 66.00, 86.00, 214.00, 230.96, FOUNDATION_Y, S3_MID_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.01, 0.90), LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S3_MidWest_TerraceGround", 66.00, 68.96, 231.00, 236.96, FOUNDATION_Y, S3_MID_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.01, 0.90), LAYER_WALKABLE)
	_add_coastal_terrace_box(g, "S3_MidEast_TerraceGround", 78.04, 86.00, 231.00, 236.96, FOUNDATION_Y, S3_MID_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.01, 0.90), LAYER_WALKABLE)

	# South Ascent Ramp (x = +69..+78, z = 231..240, Y = 8.40 -> 12.00m)
	_add_sloped_z_slab(
		g, "S3_LighthouseAscent_Ramp",
		69.00, 78.00, 239.96, 231.00, S3_LIGHTHOUSE_Y, S3_MID_Y, FOUNDATION_Y + 0.04, FOUNDATION_Y + 0.04,
		"r36_outskirts_cobble_road", 3.6, coral_stone_tint, LAYER_WALKABLE
	)
	for sgn_u: float in [-1.0, 1.0]:
		var ux0: float = 69.04 if sgn_u < 0.0 else 77.64
		var ux1: float = 69.36 if sgn_u < 0.0 else 77.96
		_add_sloped_z_slab(
			g, "S3_UpperRamp_Guardrail_%s" % ("W" if sgn_u < 0.0 else "E"),
			ux0, ux1, 239.92, 231.04,
			S3_LIGHTHOUSE_Y + 0.80, S3_MID_Y + 0.80, S3_LIGHTHOUSE_Y + 0.002, S3_MID_Y + 0.002,
			"r36_ruins_carved_stone", 2.8, coral_stone_tint, LAYER_SOLID | LAYER_GUARDRAIL
		)

	# Lighthouse Fortress Promontory (`x = +56..+88, z = +240..+258, Y = 12.00m`)
	_add_coastal_terrace_box(g, "S3_LighthousePromontory_Plaza", 56.00, 88.00, 240.00, 258.00, FOUNDATION_Y, S3_LIGHTHOUSE_Y, "r36_ruins_flagstone_weathered", Color(1.03, 1.00, 0.94), LAYER_WALKABLE)

	# Recessed seam fillers on S3 Lower & Mid terraces (0.030m below -> 0 ZF!)
	for sp3: Array in [
		["S3_Seam_Lower", 48.06, 55.90, 213.94, 214.04, S3_LOWER_Y],
		["S3_Seam_LowerE", 47.94, 48.04, 207.10, 233.90, S3_LOWER_Y],
	]:
		var sy3: float = float(sp3[5])
		var smi3: MeshInstance3D = _add_uv_box(
			g, str(sp3[0]), float(sp3[1]), float(sp3[2]), float(sp3[3]), float(sp3[4]),
			sy3 - 0.16, sy3 - 0.030, "r36_outskirts_meadow_grass", 4.4, reef_tint, 0, true
		)
		smi3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Promontory low stone fortress parapets along cliff edges (disjoint corner joints -> 0 ZF!)
	_mats.add_solid_prop_box(g, "S3_FortParapet_GuardrailNW", Vector3(62.60, S3_LIGHTHOUSE_Y + 0.48, 240.35), Vector3(11.80, 0.96, 0.50), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, Color(0.94, 0.91, 0.86), LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(g, "S3_FortParapet_GuardrailW",  Vector3(56.35, S3_LIGHTHOUSE_Y + 0.48, 249.00), Vector3(0.50, 0.96, 16.60), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, Color(0.94, 0.91, 0.86), LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(g, "S3_FortParapet_GuardrailS",  Vector3(72.00, S3_LIGHTHOUSE_Y + 0.48, 257.65), Vector3(30.60, 0.96, 0.50), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, Color(0.94, 0.91, 0.86), LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(g, "S3_FortParapet_GuardrailE",  Vector3(87.65, S3_LIGHTHOUSE_Y + 0.48, 249.00), Vector3(0.50, 0.96, 16.60), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, Color(0.94, 0.91, 0.86), LAYER_SOLID | LAYER_GUARDRAIL, true)

	# Landmark: Towering Sea God Lighthouse at (+74.0, 12.00, +247.0)
	_build_sea_god_lighthouse(g, LIGHTHOUSE_POS)

	# Brass Overlook Telescope at (+62.5, 12.00, +244.0) pointing NW toward Windbell City
	_build_overlook_telescope(g, "S3_LighthouseTelescope", Vector3(62.5, S3_LIGHTHOUSE_Y, 244.0), -145.0)

	# Vibrant Coral-Pink & Glowing Aquamarine Rock Clusters along S3 cliff edges (>= 4m clear of all waypoints!)
	var coral_specs: Array[Array] = [
		[Vector3(49.5, S3_LOWER_Y, 199.5), 1.25,  15.0, true],
		[Vector3(76.5, S3_LOWER_Y, 202.0), 1.35, -35.0, false],
		[Vector3(62.0, S3_LOWER_Y, 230.5), 1.20,  48.0, true],
		[Vector3(84.2, S3_MID_Y,   229.2), 1.25, -20.0, false],
		[Vector3(67.2, S3_MID_Y,   234.5), 1.10,  72.0, true],
		[Vector3(59.0, S3_LIGHTHOUSE_Y, 254.0), 1.25, 30.0, false],
		[Vector3(84.2, S3_LIGHTHOUSE_Y, 248.5), 1.35, -52.0, true],
	]
	for ci: int in range(coral_specs.size()):
		var cs: Array = coral_specs[ci]
		_add_coral_cluster(g, "S3_CoralCluster_%d" % ci, cs[0] as Vector3, float(cs[1]), float(cs[2]), bool(cs[3]))

	# Reef lantern post guiding switchback climb
	_add_coastal_lantern_post(g, "S3_ReefLamp_Mid", Vector3(67.6, S3_MID_Y, 215.2), 180.0, true, 1.50, 14.0, 0.9, 2.55)


func _build_sea_god_lighthouse(parent: Node3D, base_pos: Vector3) -> void:
	var lh: Node3D = Node3D.new()
	lh.name = "SouthBay_SeaGodLighthouse"
	lh.position = base_pos
	parent.add_child(lh)

	# Tiered octagonal stone plinth (0.0 -> 0.90m)
	_mats.add_solid_cylinder(lh, "LH_PlinthBot", Vector3(0.0, 0.0, 0.0), 4.55, 0.48, "curb_stone", 8, 3.4, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
	_mats.add_solid_cylinder(lh, "LH_PlinthTop", Vector3(0.0, 0.48, 0.0), 4.28, 0.42, "r36_ruins_carved_stone", 8, 3.2, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)

	# Alternating whitewashed plaster & terracotta-red banded tapering cylinder (y = 0.90..13.40m)
	var white_tint: Color = Color(1.15, 1.13, 1.08)
	var red_tint: Color = Color(1.06, 0.36, 0.24)
	var bands: Array[Array] = [
		[0.90, 2.20, 4.02, white_tint],
		[3.10, 2.10, 3.76, red_tint],
		[5.20, 2.10, 3.50, white_tint],
		[7.30, 2.10, 3.24, red_tint],
		[9.40, 2.05, 3.00, white_tint],
		[11.45, 1.95, 2.80, red_tint],
	]
	for bi: int in range(bands.size()):
		var bd: Array = bands[bi]
		_mats.add_solid_cylinder(
			lh, "LH_TowerBand_%d" % bi,
			Vector3(0.0, float(bd[0]), 0.0), float(bd[2]), float(bd[1]),
			"plaster_warm_ochre", 12, 3.2, bd[3] as Color, LAYER_SOLID, true
		)

	# 4 stone corner buttresses stabilizing lower tower
	for bti: int in range(4):
		var ba: float = deg_to_rad(45.0 + float(bti) * 90.0)
		var bpos: Vector3 = Vector3(cos(ba) * 3.92, 2.90, sin(ba) * 3.92)
		_mats.add_solid_prop_box(lh, "LH_Buttress_%d" % bti, bpos, Vector3(0.92, 4.90, 1.20), Vector3(0.0, -rad_to_deg(ba) + 90.0, 0.0), "r36_ruins_carved_stone", 2.6, Color(0.90, 0.88, 0.83), LAYER_SOLID, true)

	# TRUE 3D Arched Entry Door facing west (-X) onto the promontory plaza (+0.065m Y lift + stone arch collider -> 0 ZF & 0 uncollided!)
	R30Kit.build_3d_static_door(lh, _mats, "LH_Entry3DDoor", Vector3(-4.04, 0.965, 0.0), 1.72, 2.55, -90.0, "tavern", true)
	_mats.add_world_collider_box(lh, "LH_EntryArchTop_Col", Vector3(-4.04, 3.74, 0.0), Vector3(0.85, 0.65, 1.90), 0.0, LAYER_SOLID, true)
	_mats.add_solid_prop_box(lh, "LH_PorchStepA", Vector3(-4.84, 0.46, 0.0), Vector3(0.72, 0.88, 2.30), Vector3.ZERO, "curb_stone", 2.2, Color(0.95, 0.93, 0.88), LAYER_WALKABLE, true)
	_mats.add_solid_prop_box(lh, "LH_PorchStepB", Vector3(-5.60, 0.22, 0.0), Vector3(0.72, 0.44, 2.30), Vector3.ZERO, "curb_stone", 2.2, Color(0.95, 0.93, 0.88), LAYER_WALKABLE, true)

	# Upper stone corbel collar + iron gallery railing (y = 13.40..14.95m)
	_mats.add_solid_cylinder(lh, "LH_RoofCorbel", Vector3(0.0, 13.40, 0.0), 3.48, 0.52, "curb_stone", 12, 2.8, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
	for gi: int in range(12):
		var ga0: float = float(gi) * TAU / 12.0
		var ga_mid: float = (float(gi) + 0.5) * TAU / 12.0
		_mats.add_solid_prop_box(lh, "LH_GuardrailPost_%d" % gi, Vector3(cos(ga0) * 3.30, 14.42, sin(ga0) * 3.30), Vector3(0.12, 1.00, 0.12), Vector3(0.0, -rad_to_deg(ga0), 0.0), "timber_beam_dark", 1.5, Color(0.26, 0.30, 0.34), LAYER_SOLID | LAYER_GUARDRAIL, true)
		var seg_l: float = (TAU * 3.30 / 12.0) * 1.02
		_mats.add_solid_prop_box(lh, "LH_GuardrailRail_%d" % gi, Vector3(cos(ga_mid) * 3.30, 14.88, sin(ga_mid) * 3.30), Vector3(0.12, 0.12, seg_l), Vector3(0.0, -rad_to_deg(ga_mid), 0.0), "timber_beam_dark", 1.5, Color(0.26, 0.30, 0.34), LAYER_SOLID | LAYER_GUARDRAIL, true)

	# Glowing Golden Glass Lantern Room (y = 13.92..15.92m -> center at local y = 14.80 == world Y 26.80m!)
	var lantern_glass: MeshInstance3D = _mats.add_solid_cylinder(lh, "LH_LanternRoomGlass", Vector3(0.0, 13.92, 0.0), 2.02, 2.00, "window_warm_leaded", 12, 2.0, Color(1.24, 1.04, 0.62), LAYER_SOLID, false)
	lantern_glass.material_override = _mats.get_world_mat("window_warm_leaded", Vector2(2.0, 1.0), Color(1.25, 1.06, 0.62), false, false, 1.85, Color(1.0, 0.84, 0.36))
	for mi: int in range(8):
		var ma: float = float(mi) * TAU / 8.0
		_mats.add_solid_prop_box(lh, "LH_GlassMullion_%d" % mi, Vector3(cos(ma) * 2.08, 14.92, sin(ma) * 2.08), Vector3(0.14, 1.98, 0.14), Vector3(0.0, -rad_to_deg(ma), 0.0), "timber_beam_dark", 1.4, Color(0.24, 0.28, 0.32), 0, true)

	# Teal-Copper Conical Spire Roof (y = 15.92..19.5m, *Spire*)
	var sp_c0: int = lh.get_child_count()
	R27Props3D.add_3d_conical_turret(lh, _mats, "LH_CopperSpire", Vector3(0.0, 15.94, 0.0), Vector3(1.28, 1.18, 1.28), 15.0, "roof_slate_blue", Color(0.38, 0.86, 0.80))
	for ci: int in range(sp_c0, lh.get_child_count()):
		_rename_child_meshes_prefix(lh.get_child(ci), "Spire_")

	# Animated Rotating Golden Volumetric Light Beam Pivot at exact world (+74.0, 26.80, +247.0)!
	_lighthouse_beam_pivot = Node3D.new()
	_lighthouse_beam_pivot.name = "LighthouseBeaconPivot"
	_lighthouse_beam_pivot.position = Vector3(0.0, LIGHTHOUSE_BEAM_WORLD_POS.y - base_pos.y, 0.0)
	_lighthouse_beam_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lh.add_child(_lighthouse_beam_pivot)
	_mats.mark_no_batch(_lighthouse_beam_pivot)

	var lens_mi: MeshInstance3D = MeshInstance3D.new()
	lens_mi.name = "BeaconLens_Glow"
	lens_mi.mesh = _mats.make_box_mesh(Vector3(0.70, 0.90, 1.55), "plaster_warm_ochre", 0.8, Color(1.45, 1.22, 0.58))
	lens_mi.material_override = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.22, 0.58), false, false, 2.60, Color(1.0, 0.88, 0.44))
	lens_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lighthouse_beam_pivot.add_child(lens_mi)

	var beam_mat: StandardMaterial3D = _make_lighthouse_beam_mat()
	var beam_mesh: ArrayMesh = _build_volumetric_beam_cone_mesh(0.68, 5.20, 36.0, 14, beam_mat)
	for b_dir: int in range(2):
		var ray_mi: MeshInstance3D = MeshInstance3D.new()
		ray_mi.name = "Lighthouse_BeaconRay_%s" % ("A" if b_dir == 0 else "B")
		ray_mi.mesh = beam_mesh
		ray_mi.rotation_degrees.y = 0.0 if b_dir == 0 else 180.0
		ray_mi.position = Vector3(0.0, 0.0, 1.10 if b_dir == 0 else -1.10)
		ray_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_lighthouse_beam_pivot.add_child(ray_mi)

	var beacon_ol: OmniLight3D = OmniLight3D.new()
	beacon_ol.name = "LighthouseBeaconOmni"
	beacon_ol.light_color = Color("#FFD47A")
	beacon_ol.light_energy = 3.80
	beacon_ol.omni_range = 34.0
	beacon_ol.omni_attenuation = 1.12
	beacon_ol.shadow_enabled = false
	_lighthouse_beam_pivot.add_child(beacon_ol)
	_register_light(beacon_ol, true, 0.06, 0.2)

	_record_audit("r38_sea_god_lighthouse", "landmark", base_pos, Vector3(9.1, 19.5, 9.1), base_pos.y, lh)


func _build_overlook_telescope(parent: Node3D, tname: String, pos: Vector3, yaw_deg: float) -> void:
	var tp: Node3D = Node3D.new()
	tp.name = tname
	tp.position = pos
	tp.rotation_degrees.y = yaw_deg
	parent.add_child(tp)
	_mats.add_solid_cylinder(tp, "TelescopeBase", Vector3(0.0, 0.0, 0.0), 0.34, 0.16, "curb_stone", 8, 1.2, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)
	_mats.add_solid_cylinder(tp, "TelescopeStand", Vector3(0.0, 0.16, 0.0), 0.09, 1.18, "timber_beam_dark", 8, 1.4, Color(0.45, 0.38, 0.26), LAYER_SOLID, true)
	_mats.add_solid_prop_box(tp, "TelescopeTube_Sign", Vector3(0.0, 1.40, 0.10), Vector3(0.22, 0.22, 1.12), Vector3(-12.0, 0.0, 0.0), "plaster_warm_ochre", 0.8, Color(1.26, 1.02, 0.44), 0, true)
	_record_audit("r38_lighthouse_telescope", "prop", pos, Vector3(0.8, 1.6, 1.2), pos.y, tp)


# ---------------------------------------------------------------------------
# 6. Zone S4 — 「深礁潮汐圣殿环」 (`z = +252..+310, x = -34..+34, Y = 2.40m`)
# ---------------------------------------------------------------------------
func _build_zone_s4_tidal_sanctuary_ring() -> void:
	var g: Node3D = _make_group("ZoneS4_TidalSanctuaryRing")

	# 1. Central Coral Sea-Arch Causeway (`x in [-5.5, +5.5], z = 214.04..256.32`, stops strictly outside arena rim r=27.60 -> 0 ZF!)
	_add_sloped_z_slab(
		g, "S4_CentralCauseway_Ramp",
		-5.50, 5.50, 256.32, 214.04, S4_SANCTUARY_Y, S1_COBBLE_Y, FOUNDATION_Y + 0.04, FOUNDATION_Y + 0.04,
		"r36_ruins_flagstone_weathered", 4.0, Color(1.03, 1.00, 0.95), LAYER_WALKABLE
	)
	# Recessed threshold stone plate bridging the tiny curved arc gap into S4 arena (0.032m below top -> 0 ZF!)
	_add_uv_box(g, "S4_CausewayThreshold_Slab", -5.40, 5.40, 256.24, 257.10, S4_SANCTUARY_Y - 0.26, S4_SANCTUARY_Y - 0.032, "r36_ruins_flagstone_weathered", 3.6, Color(1.00, 0.98, 0.92), LAYER_WALKABLE, true)
	for sgn_cc: float in [-1.0, 1.0]:
		var cx0: float = -5.88 if sgn_cc < 0.0 else 5.54
		var cx1: float = -5.54 if sgn_cc < 0.0 else 5.88
		_add_sloped_z_slab(
			g, "S4_CentralCauseway_Guardrail_%s" % ("W" if sgn_cc < 0.0 else "E"),
			cx0, cx1, 256.32, 214.04,
			S4_SANCTUARY_Y + 0.78, S1_COBBLE_Y + 0.78, S4_SANCTUARY_Y - 0.35, S1_COBBLE_Y - 0.35,
			"r36_ruins_carved_stone", 2.8, Color(0.96, 0.92, 0.88), LAYER_SOLID | LAYER_GUARDRAIL
		)

	# 3 pairs of carved coral-stone colonnade pillars with glowing turquoise lanterns along causeway
	var col_zs: Array[float] = [224.0, 236.0, 248.0]
	var aqua_glow_mat: ShaderMaterial = _mats.get_world_mat("window_warm_leaded", Vector2.ONE, Color(0.38, 1.24, 1.18), false, false, 1.95, Color(0.24, 0.96, 0.92))
	for ci: int in range(col_zs.size()):
		var cz: float = col_zs[ci]
		var tc: float = clampf((cz - 214.04) / (257.50 - 214.04), 0.0, 1.0)
		var cy: float = lerpf(S1_COBBLE_Y, S4_SANCTUARY_Y, tc)
		for side_i: int in range(2):
			var sgn_p: float = -1.0 if side_i == 0 else 1.0
			var px: float = sgn_p * 6.45
			var ph: float = 4.65
			_mats.add_solid_prop_box(g, "S4_CausewayPlinth_%d_%d" % [ci, side_i], Vector3(px, FOUNDATION_Y + (cy - FOUNDATION_Y + 0.45) * 0.5, cz), Vector3(1.55, cy - FOUNDATION_Y + 0.45, 1.55), Vector3.ZERO, "r36_ruins_carved_stone", 2.6, Color(0.95, 0.91, 0.86), LAYER_SOLID, true)
			_mats.add_solid_cylinder(g, "S4_CausewayPillar_%d_%d" % [ci, side_i], Vector3(px, cy + 0.45, cz), 0.56, ph, "r36_ruins_carved_stone", 10, 2.4, Color(0.98, 0.94, 0.89), LAYER_SOLID, true)
			_mats.add_solid_prop_box(g, "S4_CausewayCap_%d_%d" % [ci, side_i], Vector3(px, cy + 0.45 + ph + 0.16, cz), Vector3(1.42, 0.32, 1.42), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(1.02, 0.97, 0.91), LAYER_SOLID, true)
			# Glowing turquoise lantern orb atop each colonnade pillar
			var orb_mi: MeshInstance3D = MeshInstance3D.new()
			orb_mi.name = "S4_CausewayLantern_Glow_%d_%d" % [ci, side_i]
			orb_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.46, 0.58, 0.46), 0.6, 0.6, aqua_glow_mat)
			orb_mi.position = Vector3(px, cy + 0.45 + ph + 0.64, cz)
			orb_mi.rotation_degrees = Vector3(0.0, 45.0, 0.0)
			orb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(orb_mi)
			_mats.mark_no_batch(orb_mi)
			if side_i == (ci % 2):
				var cl: OmniLight3D = OmniLight3D.new()
				cl.name = "S4_CausewayLight_%d" % ci
				cl.position = Vector3(px, cy + 0.45 + ph + 0.80, cz)
				cl.light_color = Color("#74F0E4")
				cl.light_energy = 1.65
				cl.omni_range = 15.0
				cl.omni_attenuation = 1.18
				cl.shadow_enabled = false
				g.add_child(cl)
				_register_light(cl, true, 0.08, float(ci) * 1.1)

	# 2. Flanking Loop Stone Bridges forming a full playable coastal ring (S2 <-> S4 & S3 <-> S4)
	_build_linear_stone_loop_bridge(g, "S2_to_S4_LoopBridge", WEST_LOOP_P0, WEST_LOOP_P1, 5.20, 8, 2, Vector3(0.0, 0.0, -1.0))
	_build_linear_stone_loop_bridge(g, "S3_to_S4_LoopBridge", EAST_LOOP_P0, EAST_LOOP_P1, 5.20, 10, 2, Vector3(0.0, 0.0, 1.0))
	_bridge_count += 2

	# 3. Grand Circular Boss Arena (`center = (0.0, 2.40, 284.0)`, radius `27.6m`, grounded to `-4.15m`)
	var arena_h: float = S4_SANCTUARY_Y - FOUNDATION_Y
	var arena_mi: MeshInstance3D = _mats.add_solid_cylinder(
		g, "S4_BossArena_Plaza",
		Vector3(BOSS_ARENA_CENTER.x, FOUNDATION_Y, BOSS_ARENA_CENTER.z),
		BOSS_ARENA_RADIUS, arena_h,
		"r36_ruins_flagstone_weathered", 24, 4.2, Color(1.01, 0.99, 0.95), LAYER_WALKABLE, true
	)
	_remap_mesh_world_uv(arena_mi, 4.2)

	# Decorative Inner Stone Mosaic Ring (`Y = 2.435m`, `+0.035m` above plaza -> 0 ZF!)
	var mosaic_mi: MeshInstance3D = _mats.add_solid_cylinder(
		g, "S4_ArenaMosaic_Slab",
		Vector3(BOSS_ARENA_CENTER.x, S4_SANCTUARY_Y + 0.005, BOSS_ARENA_CENTER.z),
		16.50, S4_MOSAIC_Y - (S4_SANCTUARY_Y + 0.005),
		"r36_ruins_carved_stone", 24, 3.8, Color(1.06, 1.04, 0.98), LAYER_WALKABLE, true
	)
	_remap_mesh_world_uv(mosaic_mi, 3.8)

	# Faint Glowing Aquamarine Tidal Rune Ring (`Y = 2.460m`, `+0.025m` above mosaic -> 0 ZF!)
	_tidal_rune_mat = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.36, 1.15, 1.12), false, false, 1.25, Color(0.20, 0.94, 0.92))
	var rune_mi: MeshInstance3D = MeshInstance3D.new()
	rune_mi.name = "S4_TidalRuneRing_Glow"
	rune_mi.mesh = _build_flat_ring_mesh(11.15, 12.15, 0.020, 32, _tidal_rune_mat)
	rune_mi.position = Vector3(BOSS_ARENA_CENTER.x, S4_RUNE_Y - 0.010, BOSS_ARENA_CENTER.z)
	rune_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rune_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.add_child(rune_mi)
	_mats.mark_no_batch(rune_mi)

	# 8 Weathered Classical Sea-Temple Fluted Columns strictly outside r = 23.5m AND clear of sirens/bridges/chests!
	var col_positions: Array[Vector2] = [
		Vector2(-10.2, 262.0), Vector2( 10.2, 262.0),
		Vector2(-24.2, 283.5), Vector2( 24.2, 283.5),
		Vector2(-21.2, 294.5), Vector2( 21.2, 294.5),
		Vector2(-13.8, 303.2), Vector2( 13.8, 303.2),
	]
	for pi: int in range(col_positions.size()):
		var cp: Vector2 = col_positions[pi]
		var col_h: float = 7.40 if (pi % 2 == 0) else 6.80
		var bp: Vector3 = Vector3(cp.x, S4_SANCTUARY_Y, cp.y)
		_mats.add_solid_prop_box(g, "S4_TempleColPlinth_%d" % pi, bp + Vector3(0.0, 0.28, 0.0), Vector3(2.15, 0.56, 2.15), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, "S4_TempleColShaft_%d" % pi, bp + Vector3(0.0, 0.56, 0.0), 0.74, col_h, "r36_ruins_carved_stone", 12, 2.6, Color(0.98, 0.96, 0.91), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "S4_TempleColCap_%d" % pi, bp + Vector3(0.0, 0.56 + col_h + 0.20, 0.0), Vector3(2.05, 0.40, 2.05), Vector3.ZERO, "r36_ruins_carved_stone", 2.2, Color(1.02, 0.99, 0.93), LAYER_SOLID, true)
		_record_audit("r38_s4_temple_col_%d" % pi, "landmark", bp, Vector3(2.15, col_h + 1.0, 2.15), S4_SANCTUARY_Y, g)

	# 4. Monumental Tidal Sea-Arch Gate (`SouthBay_TidalSeaArch`) at `(0.0, 2.40, +305.5)` framing southern ocean!
	_build_tidal_sea_arch_gate(g, Vector3(0.0, S4_SANCTUARY_Y, 305.5))


func _build_linear_stone_loop_bridge(
	parent: Node3D, bname: String, p0: Vector3, p1: Vector3,
	width_m: float, n_segs: int, n_piers: int, start_right_override: Vector3 = Vector3.ZERO
) -> void:
	var bg: Node3D = Node3D.new()
	bg.name = bname
	parent.add_child(bg)

	var fwd: Vector3 = Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
	var right: Vector3 = Vector3.UP.cross(fwd).normalized()
	var ra0: Vector3 = start_right_override.normalized() if start_right_override.length_squared() > 0.1 else right
	if ra0.dot(right) < 0.0:
		ra0 = -ra0
	var yaw_deg: float = rad_to_deg(atan2(fwd.x, fwd.z))
	var half_w: float = width_m * 0.5
	var deck_thick: float = 0.44

	for si: int in range(n_segs):
		var t0: float = float(si) / float(n_segs)
		var t1: float = float(si + 1) / float(n_segs)
		var ta: float = t0 if si == 0 else (t0 + 0.0005)
		var tb: float = (t1 - 0.032) if si == n_segs - 1 else (t1 - 0.0005)
		var pa: Vector3 = p0.lerp(p1, ta)
		var pb: Vector3 = p0.lerp(p1, tb)
		var seg_ra: Vector3 = ra0 if si == 0 else right

		_add_oriented_deck_prism(
			bg, "%s_BridgeDeck_%d" % [bname, si],
			pa, pb, seg_ra, right, -half_w, half_w, -half_w, half_w,
			0.0, -deck_thick,
			"r36_outskirts_cobble_road", 3.6, Color(1.01, 0.99, 0.94), LAYER_WALKABLE
		)
		for sgn: float in [-1.0, 1.0]:
			var tag: String = "L" if sgn < 0.0 else "R"
			var in_s: float = sgn * (half_w + 0.03)
			var out_s: float = sgn * (half_w + 0.34)
			var ga: Vector3 = p0.lerp(p1, ta + 0.008) if si == 0 else pa
			var gra: Vector3 = right if si == 0 else seg_ra
			_add_oriented_deck_prism(
				bg, "%s_Guardrail_%s_%d" % [bname, tag, si],
				ga, pb, gra, right, minf(in_s, out_s), maxf(in_s, out_s), minf(in_s, out_s), maxf(in_s, out_s),
				0.82, -0.50,
				"r36_ruins_carved_stone", 2.8, Color(0.94, 0.92, 0.87), LAYER_SOLID | LAYER_GUARDRAIL
			)

	# Flat recessed stone bridgehead apron at S4 arena landing (strictly disjoint after tb=0.968 -> 0 ZF, 0 stumble!)
	var ep0: Vector3 = p0.lerp(p1, 0.971)
	ep0.y = p1.y
	_add_oriented_deck_prism(
		bg, "%s_Apron_Slab_End" % bname,
		ep0, p1, right, right, -half_w + 0.08, half_w - 0.08, -half_w + 0.08, half_w - 0.08,
		-0.035, -0.34,
		"r36_outskirts_cobble_road", 3.6, Color(0.98, 0.96, 0.92), LAYER_WALKABLE
	)

	for pi: int in range(n_piers):
		var pt: float = float(pi + 1) / float(n_piers + 1)
		var pp: Vector3 = p0.lerp(p1, pt)
		var top_y: float = pp.y - deck_thick - 0.04
		var ph: float = maxf(1.2, top_y - FOUNDATION_Y)
		_mats.add_solid_prop_box(
			bg, "%s_Pier_%d" % [bname, pi],
			Vector3(pp.x, FOUNDATION_Y + ph * 0.5, pp.z),
			Vector3(width_m + 0.95, ph, 1.85),
			Vector3(0.0, yaw_deg, 0.0), "r36_ruins_carved_stone", 3.2, Color(0.88, 0.87, 0.83), LAYER_SOLID, true
		)


func _build_tidal_sea_arch_gate(parent: Node3D, base_pos: Vector3) -> void:
	var arch: Node3D = Node3D.new()
	arch.name = "SouthBay_TidalSeaArch"
	arch.position = base_pos
	parent.add_child(arch)

	var span_half: float = 6.80
	var pylon_h: float = 9.40
	var aqua_mat: ShaderMaterial = _mats.get_world_mat("window_warm_leaded", Vector2.ONE, Color(0.42, 1.32, 1.26), false, false, 2.30, Color(0.22, 0.98, 0.94))

	for side_i: int in range(2):
		var sgn: float = -1.0 if side_i == 0 else 1.0
		var tag: String = "W" if sgn < 0.0 else "E"
		var px: float = sgn * span_half
		_mats.add_solid_prop_box(arch, "TidalArch_Plinth_%s" % tag, Vector3(px, 0.45, 0.0), Vector3(3.30, 0.90, 3.30), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, Color(0.94, 0.92, 0.87), LAYER_SOLID, true)
		_mats.add_solid_prop_box(arch, "TidalArch_Pylon_%s" % tag, Vector3(px, 0.90 + pylon_h * 0.5, 0.0), Vector3(2.55, pylon_h, 2.55), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
		_mats.add_solid_prop_box(arch, "TidalArch_Cap_%s" % tag, Vector3(px, 0.90 + pylon_h + 0.30, 0.0), Vector3(3.15, 0.60, 3.15), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, Color(1.02, 0.99, 0.94), LAYER_SOLID, true)

		# Flanking glowing turquoise brazier bowls + sparse OmniLight3D
		var br_pos: Vector3 = Vector3(px - sgn * 2.25, 0.0, -1.65)
		_mats.add_solid_cylinder(arch, "TidalBrazier_Ped_%s" % tag, br_pos, 0.58, 1.25, "r36_ruins_carved_stone", 8, 1.8, Color(0.94, 0.91, 0.86), LAYER_SOLID, true)
		var br_orb: MeshInstance3D = MeshInstance3D.new()
		br_orb.name = "TidalBrazier_Glow_%s" % tag
		br_orb.mesh = _mats._build_uv_box_mesh(Vector3(0.58, 0.58, 0.58), 0.6, 0.6, aqua_mat)
		br_orb.position = br_pos + Vector3(0.0, 1.62, 0.0)
		br_orb.rotation_degrees = Vector3(22.0, 45.0, 22.0)
		br_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arch.add_child(br_orb)
		_mats.mark_no_batch(br_orb)

		var bl: OmniLight3D = OmniLight3D.new()
		bl.name = "TidalArchLight_%s" % tag
		bl.position = br_pos + Vector3(0.0, 2.15, 0.0)
		bl.light_color = Color("#6CEFE4")
		bl.light_energy = 1.95
		bl.omni_range = 17.0
		bl.omni_attenuation = 1.15
		bl.shadow_enabled = false
		arch.add_child(bl)
		_register_light(bl, true, 0.10, 0.5 + float(side_i) * 1.4)

		# Coastal teal-gold banner hanging cleanly on inner north face of each pylon (*Banner*, 0.025m relief -> 0 ZF!)
		_mats.add_solid_prop_box(arch, "TidalArch_BannerBar_%s" % tag, Vector3(px, 7.65, -1.42), Vector3(1.18, 0.10, 0.10), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, 0, true)
		_mats.add_solid_prop_box(arch, "TidalArch_BannerCloth_%s" % tag, Vector3(px, 6.25, -1.42), Vector3(1.02, 2.55, 0.05), Vector3.ZERO, "awning_teal_gold", 1.8, Color(0.98, 1.02, 0.98), 0, true)
		_mats.add_solid_prop_box(arch, "TidalArch_BannerCrest_%s" % tag, Vector3(px, 6.45, -1.46), Vector3(0.32, 0.32, 0.04), Vector3(0.0, 0.0, 45.0), "plaster_warm_ochre", 0.6, Color(1.30, 1.08, 0.44), 0, true)

	# Sweeping overhead stone arch lintel & crest (*Lintel* / *ArchBeam* -> overhead tokens!)
	_mats.add_solid_prop_box(arch, "TidalArch_LintelMain", Vector3(0.0, 11.40, 0.0), Vector3(17.20, 1.18, 2.50), Vector3.ZERO, "r36_ruins_carved_stone", 3.4, Color(0.98, 0.96, 0.91), LAYER_SOLID, true)
	_mats.add_solid_prop_box(arch, "TidalArch_LintelCrown", Vector3(0.0, 12.48, 0.0), Vector3(11.40, 0.92, 2.15), Vector3.ZERO, "r36_ruins_carved_stone", 3.0, Color(1.03, 1.00, 0.94), LAYER_SOLID, true)
	_mats.add_solid_prop_box(arch, "TidalArch_ArchBeamW", Vector3(-4.15, 9.85, 0.0), Vector3(3.10, 0.90, 2.20), Vector3(0.0, 0.0, 32.0), "r36_ruins_carved_stone", 2.6, Color(0.95, 0.92, 0.87), LAYER_SOLID, true)
	_mats.add_solid_prop_box(arch, "TidalArch_ArchBeamE", Vector3( 4.15, 9.85, 0.0), Vector3(3.10, 0.90, 2.20), Vector3(0.0, 0.0, -32.0), "r36_ruins_carved_stone", 2.6, Color(0.95, 0.92, 0.87), LAYER_SOLID, true)

	# Glowing Aquamarine Tide-Crystal Keystone at Arch Apex
	var ks_mi: MeshInstance3D = MeshInstance3D.new()
	ks_mi.name = "TidalArchKeystone_Glow"
	ks_mi.mesh = _mats._build_uv_box_mesh(Vector3(1.15, 1.55, 1.15), 0.8, 0.8, aqua_mat)
	ks_mi.position = Vector3(0.0, 13.75, 0.0)
	ks_mi.rotation_degrees = Vector3(0.0, 45.0, 0.0)
	ks_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arch.add_child(ks_mi)
	_mats.mark_no_batch(ks_mi)

	_record_audit("r38_tidal_sea_arch_pylon_w", "landmark", base_pos + Vector3(-span_half, 0.0, 0.0), Vector3(3.3, 14.5, 3.3), base_pos.y, arch)
	_record_audit("r38_tidal_sea_arch_pylon_e", "landmark", base_pos + Vector3( span_half, 0.0, 0.0), Vector3(3.3, 14.5, 3.3), base_pos.y, arch)


# ---------------------------------------------------------------------------
# 7. Coastal Trees (~28 via R28Trees) & MultiMesh Beach Flora (~1,200 instances)
# ---------------------------------------------------------------------------
func _build_coastal_trees_and_flora() -> void:
	var g: Node3D = _make_group("R38_CoastalTreesAndFlora")

	# 28 spaced coastal trees strictly on solid terraces (S1/S2/S3), >= 4m clear of all waypoints/chests/NPCs/roads!
	var tree_specs: Array[Array] = [
		# Zone S1 Sunlit Dunes & Coves (8 trees)
		["oak_organic",  Vector3(-39.5, S1_BEACH_Y, 173.5), 1.08,  22.0, Color(0.97, 1.01, 0.89)],
		["cypress",      Vector3(-32.0, S1_BEACH_Y, 172.0), 1.18, -14.0, Color(0.92, 0.99, 0.91)],
		["pine_cluster", Vector3(-23.5, S1_BEACH_Y, 171.5), 1.12,  36.0, Color(0.94, 1.00, 0.90)],
		["cypress",      Vector3(-41.5, S1_BEACH_Y, 184.0), 1.16,  52.0, Color(0.92, 0.99, 0.91)],
		["cypress",      Vector3( 25.5, S1_BEACH_Y, 174.5), 1.16, -24.0, Color(0.92, 0.99, 0.91)],
		["oak_organic",  Vector3( 42.0, S1_BEACH_Y, 177.0), 1.06,  68.0, Color(0.98, 1.01, 0.88)],
		["pine_cluster", Vector3( 41.5, S1_BEACH_Y, 192.5), 1.14, -44.0, Color(0.94, 1.00, 0.91)],
		["cypress",      Vector3( 29.5, S1_BEACH_Y, 211.0), 1.14,  18.0, Color(0.92, 0.99, 0.91)],

		# Zone S2 Emerald Fishing Village & +7.2m Sea-Overlook Terrace (11 trees)
		["cypress",      Vector3(-49.5, S2_VILLAGE_Y, 196.2), 1.20,  15.0, Color(0.91, 0.99, 0.91)],
		["oak_organic",  Vector3(-66.0, S2_VILLAGE_Y, 196.8), 1.12, -32.0, Color(0.97, 1.01, 0.89)],
		["cypress",      Vector3(-77.5, S2_VILLAGE_Y, 197.5), 1.22,  40.0, Color(0.91, 0.99, 0.91)],
		["pine_cluster", Vector3(-77.5, S2_VILLAGE_Y, 223.0), 1.16, -26.0, Color(0.94, 1.00, 0.91)],
		["cypress",      Vector3(-50.0, S2_VILLAGE_Y, 223.5), 1.18,  28.0, Color(0.92, 0.99, 0.91)],
		["oak_organic",  Vector3(-62.0, S2_VILLAGE_Y, 241.5), 1.10,  76.0, Color(0.98, 1.01, 0.89)],
		["cypress",      Vector3(-50.5, S2_VILLAGE_Y, 243.5), 1.16, -18.0, Color(0.92, 0.99, 0.91)],
		["cypress",      Vector3(-85.5, S2_OVERLOOK_Y, 237.5), 1.22,  12.0, Color(0.91, 0.99, 0.91)],
		["pine_tall",    Vector3(-85.5, S2_OVERLOOK_Y, 250.5), 1.24, -48.0, Color(0.94, 0.99, 0.91)],
		["cypress",      Vector3(-69.5, S2_OVERLOOK_Y, 250.5), 1.20,  34.0, Color(0.91, 0.99, 0.91)],
		["oak_organic",  Vector3(-77.5, S2_OVERLOOK_Y, 252.2), 1.12, -62.0, Color(0.98, 1.01, 0.89)],

		# Zone S3 Coral Reef Cliffs & Lighthouse Cape (9 trees)
		["cypress",      Vector3( 50.5, S3_LOWER_Y, 196.5), 1.18,  20.0, Color(0.92, 0.99, 0.91)],
		["pine_cluster", Vector3( 65.0, S3_LOWER_Y, 196.5), 1.14, -36.0, Color(0.94, 1.00, 0.91)],
		["cypress",      Vector3( 78.5, S3_LOWER_Y, 197.5), 1.20,  46.0, Color(0.92, 0.99, 0.91)],
		["oak_organic",  Vector3( 78.5, S3_LOWER_Y, 208.5), 1.10, -28.0, Color(0.98, 1.01, 0.88)],
		["cypress",      Vector3( 50.0, S3_LOWER_Y, 217.5), 1.16,  14.0, Color(0.92, 0.99, 0.91)],
		["cypress",      Vector3( 83.5, S3_MID_Y,   216.5), 1.22, -22.0, Color(0.91, 0.99, 0.91)],
		["pine_tall",    Vector3( 83.5, S3_MID_Y,   233.5), 1.20,  58.0, Color(0.94, 0.99, 0.91)],
		["cypress",      Vector3( 84.5, S3_LIGHTHOUSE_Y, 242.5), 1.24, -16.0, Color(0.91, 0.99, 0.91)],
		["pine_cluster", Vector3( 84.5, S3_LIGHTHOUSE_Y, 254.5), 1.18,  32.0, Color(0.94, 1.00, 0.91)],
	]
	_tree_count = 0
	for ti: int in range(tree_specs.size()):
		var ts: Array = tree_specs[ti]
		var kind: String = str(ts[0])
		var tp: Vector3 = ts[1] as Vector3
		var sc: float = float(ts[2])
		var yaw: float = float(ts[3])
		var tint: Color = ts[4] as Color
		var tn: Node3D
		if kind == "pine_tall":
			tn = R28Trees.add_3d_pine_tall(g, _mats, "R38_CoastalTree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "pine_cluster":
			tn = R28Trees.add_3d_pine_cluster(g, _mats, "R38_CoastalTree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "cypress":
			tn = R28Trees.add_3d_cypress(g, _mats, "R38_CoastalTree_%d" % ti, tp, sc, yaw, tint)
		else:
			tn = R28Trees.add_3d_oak_organic(g, _mats, "R38_CoastalTree_%d" % ti, tp, sc, yaw, tint)
		_upgrade_foliage_to_r29_low_sway(tn)
		_record_audit("r38_coastal_tree_%d" % ti, "tree", tp, Vector3(1.2, 5.2, 1.2), tp.y, tn)
		_tree_count += 1

	# MultiMesh Coastal Beach Grass (~720) & Glowing Turquoise/Coral Sea-Flowers (~480) = ~1,200 instances
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 380917
	var sea_flower_palette: Array[Color] = [
		Color(0.06, 0.78, 0.86, 1.0), # turquoise sea-blossom
		Color(0.14, 0.92, 0.84, 1.0), # glowing aquamarine
		Color(0.96, 0.34, 0.42, 1.0), # vibrant coral-pink
		Color(1.00, 0.56, 0.36, 1.0), # sunlit warm coral
	]
	var flora_zones: Array[Dictionary] = [
		{"x0": -44.0, "x1": -13.5, "z0": 170.0, "z1": 197.5, "y": S1_BEACH_Y,    "wg": 0.16, "wf": 0.16},
		{"x0":  19.5, "x1":  44.0, "z0": 173.0, "z1": 197.5, "y": S1_BEACH_Y,    "wg": 0.12, "wf": 0.14},
		{"x0": -78.5, "x1": -49.0, "z0": 195.5, "z1": 232.0, "y": S2_VILLAGE_Y,  "wg": 0.24, "wf": 0.22},
		{"x0": -64.5, "x1": -49.0, "z0": 235.0, "z1": 244.5, "y": S2_VILLAGE_Y,  "wg": 0.08, "wf": 0.08},
		{"x0": -86.5, "x1": -67.5, "z0": 240.5, "z1": 252.5, "y": S2_OVERLOOK_Y, "wg": 0.12, "wf": 0.12},
		{"x0":  49.0, "x1":  80.5, "z0": 195.5, "z1": 212.5, "y": S3_LOWER_Y,    "wg": 0.14, "wf": 0.14},
		{"x0":  67.5, "x1":  84.5, "z0": 215.5, "z1": 229.5, "y": S3_MID_Y,      "wg": 0.14, "wf": 0.14},
	]
	var grass_xfs: Array[Transform3D] = []
	var grass_cust: Array[Color] = []
	var flower_xfs: Array[Transform3D] = []
	var flower_cust: Array[Color] = []

	for zd: Dictionary in flora_zones:
		var qg: int = int(round(720.0 * float(zd["wg"])))
		var qf: int = int(round(480.0 * float(zd["wf"])))
		_scatter_coastal_tufts(rng, zd, qg, grass_xfs, grass_cust, 0.96, 1.34, 0.92, 1.32, false, [])
		_scatter_coastal_tufts(rng, zd, qf, flower_xfs, flower_cust, 1.00, 1.34, 1.04, 1.38, true, sea_flower_palette)

	var grass_mesh: ArrayMesh = _build_coastal_grass_mesh()
	var flower_mesh: ArrayMesh = _build_coastal_flower_mesh()
	var grass_mat: Material = _mats.get_grass_blades_3d_mat(false) if _mats.has_method("get_grass_blades_3d_mat") else _mats.get_world_mat("r36_outskirts_meadow_grass", Vector2.ONE, Color(0.84, 1.02, 0.86), false, true)
	var flower_mat: Material = _mats.get_grass_blades_3d_mat(true) if _mats.has_method("get_grass_blades_3d_mat") else _mats.get_world_mat("r36_outskirts_meadow_grass", Vector2.ONE, Color(0.74, 1.06, 1.02), false, true)

	_spawn_chunked_multimeshes(g, "R38_CoastalGrass3D_MMI", grass_mesh, grass_mat, grass_xfs, grass_cust, 48.0, 96.0)
	_spawn_chunked_multimeshes(g, "R38_CoastalSeaFlowers3D_MMI", flower_mesh, flower_mat, flower_xfs, flower_cust, 48.0, 96.0)
	_grass_count = grass_xfs.size()
	_flower_count = flower_xfs.size()


func _is_coastal_flora_excluded(x: float, z: float) -> bool:
	# Exclude roads, shipwreck, campfire, cottages, stairs, ramps, chests & NPC footprints
	if x >= -5.2 and x <= 5.6 and z >= 166.0 and z <= 258.0:
		return true
	if z >= 198.2 and z <= 207.8 and x >= -48.5 and x <= 48.5:
		return true
	if x >= 9.0 and x <= 23.0 and z >= 180.5 and z <= 194.5:
		return true
	if x >= -21.5 and x <= -11.0 and z >= 172.5 and z <= 182.0:
		return true
	# Zone S2 cottages & overlook stairs
	if x >= -62.5 and x <= -52.5 and z >= 196.5 and z <= 206.0:
		return true
	if x >= -78.0 and x <= -68.0 and z >= 204.0 and z <= 213.5:
		return true
	if x >= -59.5 and x <= -49.5 and z >= 230.0 and z <= 239.5:
		return true
	if x >= -75.0 and x <= -65.5 and z >= 223.0 and z <= 235.0:
		return true
	if x >= -84.5 and x <= -74.0 and z >= 231.5 and z <= 240.0:
		return true
	# Zone S3 switchback & lighthouse ramps
	if x >= 55.0 and x <= 67.0 and z >= 215.0 and z <= 225.0:
		return true
	if x >= 68.0 and x <= 79.0 and z >= 230.0 and z <= 241.0:
		return true
	return false


func _scatter_coastal_tufts(
	rng: RandomNumberGenerator, zd: Dictionary, quota: int,
	xfs: Array[Transform3D], customs: Array[Color],
	sxz_min: float, sxz_max: float, sy_min: float, sy_max: float,
	use_pal: bool, palette: Array[Color]
) -> void:
	var placed: int = 0
	var tries: int = 0
	var x0: float = float(zd["x0"])
	var x1: float = float(zd["x1"])
	var z0: float = float(zd["z0"])
	var z1: float = float(zd["z1"])
	var py: float = float(zd["y"])
	while placed < quota and tries < quota * 6:
		tries += 1
		var px: float = rng.randf_range(x0, x1)
		var pz: float = rng.randf_range(z0, z1)
		if _is_coastal_flora_excluded(px, pz):
			continue
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-7.0, 7.0)))
		var sxz: float = rng.randf_range(sxz_min, sxz_max)
		var sy: float = rng.randf_range(sy_min, sy_max)
		b = b.scaled(Vector3(sxz, sy, sxz))
		xfs.append(Transform3D(b, Vector3(px, py, pz)))
		if use_pal and not palette.is_empty():
			var fc: Color = palette[rng.randi() % palette.size()]
			customs.append(Color(fc.r, fc.g, fc.b, rng.randf()))
		else:
			customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
		placed += 1


# ---------------------------------------------------------------------------
# 8. 8 Interactive Hinged Chests (`r38_south_chest_01..08`), Elder NPC & Anchors
# ---------------------------------------------------------------------------
func _build_treasure_chests_npcs_and_anchors() -> void:
	var g: Node3D = _make_group("R38_SouthBayTreasureChests")
	var specs: Array[Dictionary] = [
		{
			"id": "r38_south_chest_01", "name_zh": "沉船浅滩补给箱",
			"pos": Vector3(9.5, S1_BEACH_Y, 193.0), "yaw": -140.0,
			"gold": 280, "item_id": "south_coral_salve", "item_name": "珊瑚舒缓药膏",
		},
		{
			"id": "r38_south_chest_02", "name_zh": "潮汐沙洲远航箱",
			"pos": Vector3(35.5, S1_BEACH_Y, 178.0), "yaw": -60.0,
			"gold": 320, "item_id": "tidal_salt_biscuit", "item_name": "海盐干粮盒",
		},
		{
			"id": "r38_south_chest_03", "name_zh": "翠屿渔村栈台箱",
			"pos": Vector3(-63.5, S2_VILLAGE_Y, 220.0), "yaw": 35.0,
			"gold": 360, "item_id": "sea_breeze_elixir", "item_name": "海风清露圣药",
		},
		{
			"id": "r38_south_chest_04", "name_zh": "观海悬台秘宝箱",
			"pos": Vector3(-77.5, S2_OVERLOOK_Y, 246.0), "yaw": 155.0,
			"gold": 400, "item_id": "pearl_flash_orb", "item_name": "明珠震潮弹",
		},
		{
			"id": "r38_south_chest_05", "name_zh": "珊瑚礁崖半坡箱",
			"pos": Vector3(53.0, S3_LOWER_Y, 225.0), "yaw": -25.0,
			"gold": 420, "item_id": "coral_shard_mat", "item_name": "赤珊瑚矿晶",
		},
		{
			"id": "r38_south_chest_06", "name_zh": "海神灯塔塔基箱",
			"pos": Vector3(65.0, S3_LIGHTHOUSE_Y, 252.0), "yaw": -15.0,
			"gold": 480, "item_id": "lighthouse_oil_charm", "item_name": "灯塔明火护符",
		},
		{
			"id": "r38_south_chest_07", "name_zh": "深礁圣殿侧环箱",
			"pos": Vector3(-20.5, S4_SANCTUARY_Y, 278.0), "yaw": 65.0,
			"gold": 540, "item_id": "abyss_kelp_brew", "item_name": "深海昆布滋补饮",
		},
		{
			"id": "r38_south_chest_08", "name_zh": "潮汐巨兽镇守秘宝箱",
			"pos": Vector3(0.0, S4_SANCTUARY_Y, 301.0), "yaw": 180.0,
			"gold": 800, "item_id": "tide_crown_seal", "item_name": "海神潮汐圣印",
		},
	]

	var gold_pile_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.12, 0.34), false, false, 1.45, Color(1.0, 0.84, 0.22))
	var aqua_gem_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(0.28, 1.24, 1.32), false, false, 1.75, Color(0.22, 0.96, 1.00))
	var sparkle_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.28, 0.55), false, false, 1.90, Color(1.0, 0.92, 0.45))

	for si: int in range(specs.size()):
		var sp: Dictionary = specs[si]
		var cid: String = str(sp["id"])
		var cname: String = str(sp["name_zh"])
		var cpos: Vector3 = sp["pos"] as Vector3

		var root: Node3D = Node3D.new()
		root.name = cid
		root.position = cpos
		root.rotation_degrees.y = float(sp["yaw"])
		g.add_child(root)
		_mats.mark_no_batch(root)

		_mats.add_solid_prop_box(root, "ChestBase", Vector3(0.0, 0.17, 0.0), Vector3(0.96, 0.34, 0.62), Vector3.ZERO, "wood_oak_furniture", 1.2, Color(0.84, 0.62, 0.40), LAYER_SOLID, false)
		for bx: float in [-0.36, 0.36]:
			_mats.add_solid_prop_box(root, "BrassBand_%.2f" % bx, Vector3(bx, 0.20, 0.0), Vector3(0.08, 0.34, 0.66), Vector3.ZERO, "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42), LAYER_SOLID, false)
		_mats.add_solid_prop_box(root, "BrassLock", Vector3(0.0, 0.28, 0.33), Vector3(0.16, 0.16, 0.05), Vector3.ZERO, "plaster_warm_ochre", 0.5, Color(1.32, 1.08, 0.46), LAYER_SOLID, false)

		var lid_piv: Node3D = Node3D.new()
		lid_piv.name = "LidPivot"
		lid_piv.position = Vector3(0.0, 0.37, -0.31)
		root.add_child(lid_piv)
		_mats.mark_no_batch(lid_piv)

		var lid_mi: MeshInstance3D = MeshInstance3D.new()
		lid_mi.name = "ChestLid"
		lid_mi.mesh = _mats.make_box_mesh(Vector3(0.98, 0.22, 0.64), "wood_oak_furniture", 1.2, Color(0.90, 0.68, 0.44))
		lid_mi.position = Vector3(0.0, 0.11, 0.31)
		lid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		lid_piv.add_child(lid_mi)

		for lbx: float in [-0.36, 0.36]:
			var band_mi: MeshInstance3D = MeshInstance3D.new()
			band_mi.name = "LidBrass_%.2f" % lbx
			band_mi.mesh = _mats.make_box_mesh(Vector3(0.08, 0.22, 0.68), "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42))
			band_mi.position = Vector3(lbx, 0.14, 0.31)
			lid_piv.add_child(band_mi)

		var gold_int: Node3D = Node3D.new()
		gold_int.name = "GoldInterior"
		gold_int.visible = false
		root.add_child(gold_int)
		for gp_spec: Array in [
			["GoldCoinBed", Vector3(0.0, 0.452, 0.0), Vector3(0.74, 0.06, 0.38), Vector3.ZERO, false],
			["SeaGem", Vector3(0.0, 0.54, 0.02), Vector3(0.12, 0.12, 0.12), Vector3(22.0, 35.0, 14.0), true],
		]:
			var g_mi: MeshInstance3D = MeshInstance3D.new()
			g_mi.name = str(gp_spec[0])
			g_mi.mesh = _mats._build_uv_box_mesh(gp_spec[2] as Vector3, 0.5, 0.5, aqua_gem_mat if bool(gp_spec[4]) else gold_pile_mat)
			g_mi.position = gp_spec[1] as Vector3
			g_mi.rotation_degrees = gp_spec[3] as Vector3
			g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gold_int.add_child(g_mi)

		var gem_mi: MeshInstance3D = MeshInstance3D.new()
		gem_mi.name = "TreasureGem"
		gem_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.20, 0.20, 0.20), 0.5, 0.5, gold_pile_mat)
		gem_mi.position = Vector3(0.0, 0.62, 0.0)
		gem_mi.rotation_degrees = Vector3(15.0, 45.0, 15.0)
		gem_mi.visible = false
		gem_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(gem_mi)

		var sparkles: Array[MeshInstance3D] = []
		for spi: int in range(4):
			var sp_mi: MeshInstance3D = MeshInstance3D.new()
			sp_mi.name = "Sparkle_%d" % spi
			sp_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.075, 0.075, 0.075), 0.5, 0.5, sparkle_mat)
			sp_mi.rotation_degrees = Vector3(45.0, 45.0, 0.0)
			sp_mi.position = Vector3(0.0, 0.60, 0.0)
			sp_mi.visible = false
			sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sp_mi)
			sparkles.append(sp_mi)

		var gl: OmniLight3D = OmniLight3D.new()
		gl.name = "ChestGlowLight"
		gl.position = Vector3(0.0, 0.72, 0.10)
		gl.light_color = Color("#FFE078")
		gl.light_energy = 0.72
		gl.omni_range = 3.8
		gl.shadow_enabled = false
		root.add_child(gl)
		_all_lights.append(gl)

		var col_b: StaticBody3D = StaticBody3D.new()
		col_b.name = cid + "_Col"
		col_b.collision_layer = LAYER_SOLID
		col_b.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "CylCol"
		var cy: CylinderShape3D = CylinderShape3D.new()
		cy.radius = 0.62
		cy.height = 0.64
		cs.shape = cy
		cs.position = Vector3(0.0, 0.32, 0.0)
		col_b.add_child(cs)
		root.add_child(col_b)

		var entry: Dictionary = {
			"id": cid,
			"name_zh": cname,
			"pos": cpos,
			"space": "exterior",
			"floor_idx": 0,
			"attached_building_id": "",
			"attached_floor_idx": -99,
			"root_node": root,
			"reward_gold": int(sp["gold"]),
			"reward_item_id": str(sp["item_id"]),
			"reward_item_name": str(sp["item_name"]),
			"gold": int(sp["gold"]),
			"item": str(sp["item_name"]),
			"opened": false,
			"lid_pivot": lid_piv,
			"lid_node": lid_piv,
			"glow_light": gl,
			"glow_node": gl,
		}
		_treasure_chests.append(entry)
		_chest_by_id[cid] = entry
		_chest_anim_entries.append({
			"id": cid, "lid_pivot": lid_piv, "light": gl, "gem": gem_mi,
			"gold_interior": gold_int, "sparkles": sparkles,
			"cur_deg": 0.0, "target_deg": 0.0, "opened": false, "phase": float(si + 1) * 0.65,
		})
		_record_audit("treasure_" + cid, "prop", cpos, Vector3(1.0, 0.62, 0.66), cpos.y, root)

	# Zone S2 NPC: Fisherman Elder 老渔夫 巴托
	_npc_anchors.append({
		"id": "npc_south_bay_elder", "char_key": "morris",
		"name": "老渔夫 巴托", "name_zh": "老渔夫 巴托",
		"role": "翠屿渔村老渔夫", "service": "", "tier": "南湾群岛",
		"pos": Vector3(-52.5, S2_VILLAGE_Y, 214.0), "yaw_deg": 65.0,
		"shop_id": "", "dialogue_id": "r38_south_bay_elder_talk",
		"lines": [
			"从南港跨过石桥或退潮沙堤就能直达我们南湾群岛啦！爬上村后的观海栈台，还能一眼望见整座晨风王都的港湾天际线。",
			"东面珊瑚崖顶的海神灯塔常年旋转着金色光柱指引航船，但最南端的深礁潮汐圣殿环近来盘踞着一头凶猛的潮汐巨兽，踏入圣殿环前记得先在白沙湾营火旁整备好队伍！",
		],
	})

	# Interactive Anchors (Waypost, Campfire Rest, Lighthouse Overlook Telescope)
	_interact_anchors.append({
		"id": "south_bay_waypost", "kind": "chapel_lore", "name": "南湾群岛海堤路标",
		"label": "[E] 南湾路标 · 查看群岛四区航路指引",
		"pos": Vector3(-4.0, S1_BEACH_Y, 171.5), "radius": 3.0,
		"line": "风化木牌上刻着南湾四区航标：西行上坡为「翠屿渔村与 +7.2m 观海栈台」，东行登崖为「珊瑚礁崖与 +12m 海神灯塔堡」，正南珊瑚拱道直通「深礁潮汐圣殿环」。",
	})
	_interact_anchors.append({
		"id": "south_bay_campfire_rest", "kind": "camp_rest", "name": "白沙湾海滨营地篝火",
		"label": "[E] 海滨营地篝火 · 整备并恢复全队体力",
		"pos": Vector3(-15.0, S1_BEACH_Y, 177.5), "radius": 3.0,
		"line": "带着海风咸香的暖橙篝火驱散了旅途疲惫——队员们在沙滩遮阳棚下整备行囊，体力与灵韵焕然充盈。",
	})
	_interact_anchors.append({
		"id": "south_bay_lighthouse_overlook", "kind": "summit_lore", "name": "海神灯塔堡远眺望远镜",
		"label": "[E] 海神灯塔望远镜 · 极目远眺南湾与晨风王都",
		"pos": Vector3(62.5, S3_LIGHTHOUSE_Y, 244.0), "radius": 3.1,
		"line": "立于 +12m 珊瑚礁崖举镜北望：旋转的灯塔金光扫过白沙湾沉船、退潮沙堤与双拱跨海石桥，远方南港风帆与层叠的晨风王都大圣堂在碧海之上熠熠生辉！",
	})


func _reveal_chest_visuals(ae: Dictionary, snap_instant: bool) -> void:
	var raw_gem: Variant = ae.get("gem", null)
	if raw_gem != null and is_instance_valid(raw_gem):
		var gem: MeshInstance3D = raw_gem as MeshInstance3D
		gem.visible = true
		if snap_instant:
			gem.position.y = 0.62
	var raw_gold: Variant = ae.get("gold_interior", null)
	if raw_gold != null and is_instance_valid(raw_gold):
		(raw_gold as Node3D).visible = true
	var sparkles: Array = ae.get("sparkles", []) as Array
	for si: int in range(sparkles.size()):
		var raw_sp: Variant = sparkles[si]
		if raw_sp != null and is_instance_valid(raw_sp):
			var sp: MeshInstance3D = raw_sp as MeshInstance3D
			sp.visible = true
			if snap_instant:
				var ft: float = 0.18 + float(si) * 0.21
				var ph: float = float(si) * 1.57
				sp.position = Vector3(cos(ph) * 0.24, 0.52 + ft * 0.68, sin(ph) * 0.16)
				sp.scale = Vector3.ONE * (0.75 + 0.45 * sin(ft * PI))
	var raw_gl: Variant = ae.get("light", null)
	if raw_gl != null and is_instance_valid(raw_gl):
		var gl: OmniLight3D = raw_gl as OmniLight3D
		gl.light_energy = 3.20
		gl.omni_range = 6.5


# ---------------------------------------------------------------------------
# Internal Geometry, Material & Prop Helpers (Zero Z-Fighting & Full Collision)
# ---------------------------------------------------------------------------
func _make_group(gname: String) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = gname
	_sb_root.add_child(n)
	return n


func _record_audit(id_str: String, cat: String, pos: Vector3, size: Vector3, floor_y: float, node: Node3D = null) -> void:
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": pos,
		"size": size,
		"floor_y": floor_y,
		"yaw": node.rotation_degrees.y if node != null else 0.0,
		"node": node,
	})


func _register_light(ol: OmniLight3D, flickers: bool = false, amp: float = 0.08, phase: float = 0.0) -> void:
	_all_lights.append(ol)
	if flickers:
		_flicker_lights.append({"light": ol, "base_energy": ol.light_energy, "amp": amp, "phase": phase})


func _rename_child_meshes_prefix(node: Node, prefix: String) -> void:
	if node == null:
		return
	for ch: Node in node.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			if not String(mi.name).begins_with(prefix):
				mi.name = prefix + String(mi.name)
		_rename_child_meshes_prefix(ch, prefix)


func _remap_mesh_world_uv(mi: MeshInstance3D, tile_m: float) -> void:
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() <= 0:
		return
	var arr: Array = mi.mesh.surface_get_arrays(0)
	if arr.size() <= Mesh.ARRAY_TEX_UV:
		return
	var verts_v: Variant = arr[Mesh.ARRAY_VERTEX]
	var norms_v: Variant = arr[Mesh.ARRAY_NORMAL]
	var uvs_v: Variant = arr[Mesh.ARRAY_TEX_UV]
	if not (verts_v is PackedVector3Array) or not (norms_v is PackedVector3Array) or not (uvs_v is PackedVector2Array):
		return
	var verts: PackedVector3Array = verts_v as PackedVector3Array
	var norms: PackedVector3Array = norms_v as PackedVector3Array
	var uvs: PackedVector2Array = (uvs_v as PackedVector2Array).duplicate()
	var rel_xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = mi
	while cur != null and cur != _sb_root:
		if cur is Node3D:
			rel_xf = (cur as Node3D).transform * rel_xf
		cur = cur.get_parent()
	var safe_tile: float = maxf(0.5, tile_m)
	for vi: int in range(verts.size()):
		var wp: Vector3 = rel_xf * verts[vi]
		var wn: Vector3 = rel_xf.basis * norms[vi]
		if absf(wn.y) >= 0.72:
			uvs[vi] = Vector2(wp.x / safe_tile, wp.z / safe_tile)
		elif absf(wn.x) >= 0.72:
			uvs[vi] = Vector2(wp.z / safe_tile, -wp.y / safe_tile)
		else:
			uvs[vi] = Vector2(wp.x / safe_tile, -wp.y / safe_tile)
	var new_arr: Array = arr.duplicate()
	new_arr[Mesh.ARRAY_TEX_UV] = uvs
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arr)
	var orig_mat: Material = mi.mesh.surface_get_material(0)
	if orig_mat != null:
		am.surface_set_material(0, orig_mat)
	mi.mesh = am


func _add_uv_box(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int, world_uv: bool = true
) -> MeshInstance3D:
	var w: float = absf(x1 - x0)
	var d: float = absf(z1 - z0)
	var h: float = absf(y_top - y_bot)
	var ctr: Vector3 = Vector3((x0 + x1) * 0.5, (y_bot + y_top) * 0.5, (z0 + z1) * 0.5)
	var mi: MeshInstance3D = _mats.add_solid_prop_box(
		parent, node_name, ctr, Vector3(w, h, d), Vector3.ZERO,
		tex_key, tile_m, tint, col_layer, true
	)
	if world_uv:
		_remap_mesh_world_uv(mi, tile_m)
	return mi


func _add_coastal_terrace_box(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	top_tex: String, tint: Color, col_layer: int = LAYER_WALKABLE,
	rock_tex: String = "r36_outskirts_cliff_rock"
) -> void:
	var crown_bot: float = maxf(y_bot, y_top - 0.36)
	_add_uv_box(parent, node_name, x0, x1, z0, z1, crown_bot, y_top, top_tex, 4.4, tint, col_layer, true)
	if y_top - y_bot > 0.48 and (x1 - x0) > 0.24 and (z1 - z0) > 0.24:
		_add_uv_box(
			parent, node_name + "_RockMass",
			x0 + 0.04, x1 - 0.04, z0 + 0.04, z1 - 0.04,
			y_bot, y_top - 0.04, rock_tex, 4.6, Color(0.90, 0.89, 0.85), LAYER_SOLID, true
		)


func _build_convex_8pt_prism(
	parent: Node3D, node_name: String, pts: Array[Vector3],
	tex_key: String, tile_m: float, tint: Color, col_layer: int, static_batch: bool = true
) -> MeshInstance3D:
	var center: Vector3 = Vector3.ZERO
	for pt: Vector3 in pts:
		center += pt
	if not pts.is_empty():
		center /= float(pts.size())
	var local_pts: Array[Vector3] = []
	for pt: Vector3 in pts:
		local_pts.append(pt - center)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var safe_tile: float = maxf(0.25, tile_m)
	var faces: Array[Array] = [
		[pts[5], pts[6], pts[2], pts[1]],
		[pts[0], pts[3], pts[7], pts[4]],
		[pts[3], pts[2], pts[6], pts[7]],
		[pts[4], pts[5], pts[1], pts[0]],
		[pts[4], pts[7], pts[6], pts[5]],
		[pts[1], pts[2], pts[3], pts[0]],
	]
	for f: Array in faces:
		var p0: Vector3 = f[0] as Vector3
		var p1: Vector3 = f[1] as Vector3
		var p2: Vector3 = f[2] as Vector3
		var p3: Vector3 = f[3] as Vector3
		var nrm: Vector3 = (p2 - p0).cross(p1 - p0)
		if nrm.length_squared() < 1e-8:
			continue
		nrm = nrm.normalized()
		var uv0: Vector2
		var uv1: Vector2
		var uv2: Vector2
		var uv3: Vector2
		if absf(nrm.y) >= 0.72:
			uv0 = Vector2(p0.x / safe_tile, p0.z / safe_tile)
			uv1 = Vector2(p1.x / safe_tile, p1.z / safe_tile)
			uv2 = Vector2(p2.x / safe_tile, p2.z / safe_tile)
			uv3 = Vector2(p3.x / safe_tile, p3.z / safe_tile)
		elif absf(nrm.x) >= 0.72:
			uv0 = Vector2(p0.z / safe_tile, -p0.y / safe_tile)
			uv1 = Vector2(p1.z / safe_tile, -p1.y / safe_tile)
			uv2 = Vector2(p2.z / safe_tile, -p2.y / safe_tile)
			uv3 = Vector2(p3.z / safe_tile, -p3.y / safe_tile)
		else:
			uv0 = Vector2(p0.x / safe_tile, -p0.y / safe_tile)
			uv1 = Vector2(p1.x / safe_tile, -p1.y / safe_tile)
			uv2 = Vector2(p2.x / safe_tile, -p2.y / safe_tile)
			uv3 = Vector2(p3.x / safe_tile, -p3.y / safe_tile)
		_mats._emit_quad_uv(st, p0 - center, p1 - center, p2 - center, p3 - center, nrm, uv0, uv1, uv2, uv3)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false))

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, static_batch)

	if col_layer != 0:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.collision_layer = col_layer
		sb.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "Shape"
		var shp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		shp.points = PackedVector3Array(local_pts)
		cs.shape = shp
		sb.add_child(cs)
		mi.add_child(sb)
		_mats._register_collider_for_batch(sb, static_batch)
	return mi


func _add_oriented_deck_prism(
	parent: Node3D, node_name: String,
	pa: Vector3, pb: Vector3, ra: Vector3, rb: Vector3,
	left_a: float, right_a: float, left_b: float, right_b: float,
	top_off: float, bot_off: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> MeshInstance3D:
	var pts: Array[Vector3] = [
		pa + ra * left_a  + Vector3(0.0, bot_off, 0.0),
		pa + ra * right_a + Vector3(0.0, bot_off, 0.0),
		pa + ra * right_a + Vector3(0.0, top_off, 0.0),
		pa + ra * left_a  + Vector3(0.0, top_off, 0.0),
		pb + rb * left_b  + Vector3(0.0, bot_off, 0.0),
		pb + rb * right_b + Vector3(0.0, bot_off, 0.0),
		pb + rb * right_b + Vector3(0.0, top_off, 0.0),
		pb + rb * left_b  + Vector3(0.0, top_off, 0.0),
	]
	return _build_convex_8pt_prism(parent, node_name, pts, tex_key, tile_m, tint, col_layer, true)


func _add_oriented_grounded_prism(
	parent: Node3D, node_name: String,
	pa: Vector3, pb: Vector3, ra: Vector3, rb: Vector3,
	left_a: float, right_a: float, left_b: float, right_b: float,
	y_bot: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> MeshInstance3D:
	var a_l: Vector3 = pa + ra * left_a
	var a_r: Vector3 = pa + ra * right_a
	var b_l: Vector3 = pb + rb * left_b
	var b_r: Vector3 = pb + rb * right_b
	var pts: Array[Vector3] = [
		Vector3(a_l.x, y_bot, a_l.z),
		Vector3(a_r.x, y_bot, a_r.z),
		a_r,
		a_l,
		Vector3(b_l.x, y_bot, b_l.z),
		Vector3(b_r.x, y_bot, b_r.z),
		b_r,
		b_l,
	]
	return _build_convex_8pt_prism(parent, node_name, pts, tex_key, tile_m, tint, col_layer, true)


func _add_sloped_z_slab(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z_south: float, z_north: float,
	y_top_s: float, y_top_n: float, y_bot_s: float, y_bot_n: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> MeshInstance3D:
	var pts: Array[Vector3] = [
		Vector3(x0, y_bot_n, z_north),
		Vector3(x1, y_bot_n, z_north),
		Vector3(x1, y_top_n, z_north),
		Vector3(x0, y_top_n, z_north),
		Vector3(x0, y_bot_s, z_south),
		Vector3(x1, y_bot_s, z_south),
		Vector3(x1, y_top_s, z_south),
		Vector3(x0, y_top_s, z_south),
	]
	return _build_convex_8pt_prism(parent, node_name, pts, tex_key, tile_m, tint, col_layer, true)


func _add_sloped_x_slab(
	parent: Node3D, node_name: String,
	x_west: float, x_east: float, z_north: float, z_south: float,
	y_top_w: float, y_top_e: float, y_bot_w: float, y_bot_e: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> MeshInstance3D:
	var pts: Array[Vector3] = [
		Vector3(x_west, y_bot_w, z_north),
		Vector3(x_east, y_bot_e, z_north),
		Vector3(x_east, y_top_e, z_north),
		Vector3(x_west, y_top_w, z_north),
		Vector3(x_west, y_bot_w, z_south),
		Vector3(x_east, y_bot_e, z_south),
		Vector3(x_east, y_top_e, z_south),
		Vector3(x_west, y_top_w, z_south),
	]
	return _build_convex_8pt_prism(parent, node_name, pts, tex_key, tile_m, tint, col_layer, true)


func _build_stepped_stone_staircase(
	parent: Node3D, sname: String,
	x0: float, x1: float, z_start: float, z_end: float,
	y_start: float, y_end: float, n_steps: int
) -> void:
	# Visual disjoint stone treads (*Treads*, 0.004m Z gap -> 0 Z-fight!) + smooth walkable ramp collider
	var dz: float = (z_end - z_start) / float(n_steps)
	for i: int in range(n_steps):
		var za: float = z_start + float(i) * dz + (0.002 if i > 0 else 0.0)
		var zb: float = z_start + float(i + 1) * dz - (0.002 if i < n_steps - 1 else 0.0)
		var yt: float = lerpf(y_start, y_end, float(i + 1) / float(n_steps))
		_add_uv_box(parent, "%s_Treads_%d" % [sname, i], x0, x1, za, zb, y_start - 0.25, yt, "r36_ruins_flagstone_weathered", 3.2, Color(1.01, 0.99, 0.94), 0, true)

	# Smooth invisible sloped walkable ramp collider matching exact stair slope (zero stair-stumble!)
	var ramp_pts: Array[Vector3] = [
		Vector3(x0, y_start - 0.30, z_start),
		Vector3(x1, y_start - 0.30, z_start),
		Vector3(x1, y_start, z_start),
		Vector3(x0, y_start, z_start),
		Vector3(x0, y_end - 0.30, z_end),
		Vector3(x1, y_end - 0.30, z_end),
		Vector3(x1, y_end, z_end),
		Vector3(x0, y_end, z_end),
	]
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = sname + "_WalkRamp_Col"
	sb.collision_layer = LAYER_WALKABLE
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	var shp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shp.points = PackedVector3Array(ramp_pts)
	cs.shape = shp
	sb.add_child(cs)
	parent.add_child(sb)
	_mats._register_collider_for_batch(sb, true)

	# Flank stone cheek balustrades (*Guardrail*, outside stair X bounds -> 0 ZF!)
	for sgn: float in [-1.0, 1.0]:
		var cx0: float = (x0 - 0.38) if sgn < 0.0 else (x1 + 0.04)
		var cx1: float = (x0 - 0.04) if sgn < 0.0 else (x1 + 0.38)
		_add_sloped_z_slab(
			parent, "%s_Guardrail_%s" % [sname, "W" if sgn < 0.0 else "E"],
			cx0, cx1, z_end, z_start,
			y_end + 0.85, y_start + 0.85, y_start - 0.25, y_start - 0.25,
			"r36_ruins_carved_stone", 2.6, Color(0.93, 0.91, 0.86), LAYER_SOLID | LAYER_GUARDRAIL
		)


func _add_split_rail_fence(
	parent: Node3D, prefix: String, p0: Vector3, p1: Vector3,
	col_layer: int = LAYER_SOLID | LAYER_GUARDRAIL
) -> void:
	var delta: Vector3 = p1 - p0
	var length: float = Vector2(delta.x, delta.z).length()
	if length < 0.4:
		return
	var yaw: float = rad_to_deg(atan2(-delta.z, delta.x))
	var mid: Vector3 = (p0 + p1) * 0.5
	var n_posts: int = maxi(2, int(ceil(length / 2.6)) + 1)
	for pi: int in range(n_posts):
		var pp: Vector3 = p0.lerp(p1, float(pi) / float(n_posts - 1))
		_mats.add_solid_prop_box(
			parent, "%s_GuardrailPost_%d" % [prefix, pi],
			Vector3(pp.x, pp.y + 0.48, pp.z), Vector3(0.18, 1.00, 0.18),
			Vector3(0.0, yaw, 0.0), "timber_beam_dark", 1.8, Color.WHITE, col_layer, true
		)
	for ry_off: float in [0.44, 0.84]:
		_mats.add_solid_prop_box(
			parent, "%s_GuardrailRail_%d" % [prefix, int(ry_off * 100.0)],
			Vector3(mid.x, mid.y + ry_off, mid.z), Vector3(maxf(0.2, length - 0.14), 0.12, 0.12),
			Vector3(0.0, yaw, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), col_layer, true
		)


func _add_coastal_lantern_post(
	parent: Node3D, lname: String, base_pos: Vector3, yaw_deg: float = 0.0,
	add_light: bool = true, energy: float = 1.45, range_m: float = 13.0,
	phase: float = 0.0, post_h: float = 2.55
) -> void:
	var g: Node3D = Node3D.new()
	g.name = lname
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	_mats.add_solid_prop_box(g, "LanternPlinth", Vector3(0.0, 0.24, 0.0), Vector3(0.42, 0.48, 0.42), Vector3.ZERO, "curb_stone", 1.8, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LanternPost", Vector3(0.0, 0.44, 0.0), 0.10, post_h, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "LanternArm", Vector3(0.0, post_h + 0.36, 0.16), Vector3(0.12, 0.12, 0.50), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	var c0: int = g.get_child_count()
	R27Props3D.add_3d_lantern(g, _mats, "Lantern3D", Vector3(0.0, post_h - 0.22, 0.34), 0.44, 0.54, 1.50, true)
	for ci: int in range(c0, g.get_child_count()):
		_rename_child_meshes_prefix(g.get_child(ci), "Lantern_")

	if add_light:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "LampLight"
		ol.position = Vector3(0.0, post_h + 0.06, 0.34)
		ol.light_color = Color("#FFD48A")
		ol.light_energy = energy
		ol.omni_range = range_m
		ol.omni_attenuation = 1.22
		ol.shadow_enabled = false
		g.add_child(ol)
		_register_light(ol, true, 0.07, phase)


func _add_coral_cluster(parent: Node3D, cname: String, pos: Vector3, sc: float, yaw_deg: float, aqua_accent: bool) -> void:
	var cg: Node3D = Node3D.new()
	cg.name = cname
	cg.position = pos
	cg.rotation_degrees.y = yaw_deg
	parent.add_child(cg)

	var coral_rose: Color = Color(1.18, 0.46, 0.54) if not aqua_accent else Color(1.20, 0.58, 0.42)
	var coral_warm: Color = Color(1.24, 0.64, 0.44)
	_mats.add_solid_cylinder(cg, "CoralReefBase", Vector3(0.0, -0.14, 0.0), 0.78 * sc, 0.44 * sc, "water_stone_moss", 8, 2.2, Color(0.76, 0.78, 0.74), LAYER_SOLID, true)
	_mats.add_solid_cylinder(cg, "CoralBranch_A", Vector3(-0.24 * sc, 0.14 * sc, 0.10 * sc), 0.15 * sc, 0.96 * sc, "plaster_warm_ochre", 7, 1.4, coral_rose, LAYER_SOLID, true)
	_mats.add_solid_cylinder(cg, "CoralBranch_B", Vector3( 0.24 * sc, 0.12 * sc, -0.14 * sc), 0.13 * sc, 0.78 * sc, "plaster_warm_ochre", 7, 1.4, coral_warm, LAYER_SOLID, true)
	_mats.add_solid_cylinder(cg, "CoralBranch_C", Vector3(-0.04 * sc, 0.16 * sc, -0.26 * sc), 0.11 * sc, 0.64 * sc, "plaster_warm_ochre", 7, 1.2, Color(1.24, 0.52, 0.60), LAYER_SOLID, true)
	_mats.add_solid_cylinder(cg, "CoralBranch_D", Vector3( 0.30 * sc, 0.10 * sc,  0.22 * sc), 0.10 * sc, 0.56 * sc, "plaster_warm_ochre", 7, 1.2, coral_rose, LAYER_SOLID, true)

	if aqua_accent:
		var glow_mat: ShaderMaterial = _mats.get_world_mat("window_warm_leaded", Vector2.ONE, Color(0.32, 1.26, 1.24), false, false, 1.85, Color(0.20, 0.96, 0.94))
		var gmi: MeshInstance3D = MeshInstance3D.new()
		gmi.name = "CoralCrystal_Glow"
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.03 * sc
		cyl.bottom_radius = 0.14 * sc
		cyl.height = 0.86 * sc
		cyl.radial_segments = 6
		cyl.material = glow_mat
		gmi.mesh = cyl
		gmi.position = Vector3(0.06 * sc, 0.58 * sc, 0.16 * sc)
		gmi.rotation_degrees = Vector3(14.0, 28.0, -10.0)
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cg.add_child(gmi)
		_mats.mark_no_batch(gmi)


func _add_coastal_boulder(
	parent: Node3D, bname: String, pos: Vector3, scale_v: Vector3, yaw_deg: float,
	large: bool, floor_y: float
) -> void:
	var tri: ShaderMaterial = _mats.get_triplanar_cliff_mat(
		0.64, Color(0.88, 0.87, 0.83), Color(0.62, 0.76, 0.52),
		floor_y + 0.35, 0.0, Color(0.45, 0.62, 0.72), 0.24
	)
	var b_inst: Node3D = _mats.add_r27_glb_instance(
		parent, bname, "river_boulder_b.glb" if large else "river_boulder_a.glb",
		pos, scale_v, yaw_deg, {"_all": tri}, true, true
	)
	_mats.add_world_collider_box(
		parent, bname + "_Col", pos + Vector3(0.0, scale_v.y * 0.95, 0.0),
		Vector3(3.4 * scale_v.x, 2.4 * scale_v.y, 3.4 * scale_v.z), yaw_deg, LAYER_SOLID, true
	)
	_record_audit("boulder_" + bname.to_lower(), "prop", Vector3(pos.x, floor_y, pos.z), Vector3(2.2 * scale_v.x, 1.6 * scale_v.y, 2.2 * scale_v.z), floor_y, b_inst)


func _add_collided_fish_barrel(parent: Node3D, bname: String, pos: Vector3, sc: float, yaw_deg: float) -> void:
	var bn: Node3D = R27Props3D.add_3d_fish_barrel(parent, _mats, bname, pos, sc, yaw_deg, true)
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = bname + "_Col"
	sb.position = pos + Vector3(0.0, 0.52 * sc, 0.0)
	sb.collision_layer = LAYER_SOLID
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "CylCol"
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = 0.44 * sc
	cy.height = 1.04 * sc
	cs.shape = cy
	sb.add_child(cs)
	parent.add_child(sb)
	_mats._register_collider_for_batch(sb, true)
	_record_audit("r38_" + bname.to_lower(), "prop", pos, Vector3(0.88 * sc, 1.04 * sc, 0.88 * sc), pos.y, bn)


func _add_collided_anchor_rope(parent: Node3D, aname: String, pos: Vector3, sc: float, yaw_deg: float) -> void:
	var an: Node3D = R27Props3D.add_3d_anchor_rope(parent, _mats, aname, pos, sc, yaw_deg)
	_mats.add_world_collider_box(
		parent, aname + "_Col", pos + Vector3(0.0, 0.52 * sc, 0.0),
		Vector3(1.10 * sc, 1.05 * sc, 1.10 * sc), yaw_deg, LAYER_SOLID, true
	)
	_record_audit("r38_" + aname.to_lower(), "prop", pos, Vector3(1.10 * sc, 1.05 * sc, 1.10 * sc), pos.y, an)


func _build_gable_prism_mesh(depth_z: float, peak_h: float, thick_x: float, mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz: float = depth_z * 0.5
	var hx: float = thick_x * 0.5
	var p0_l: Vector3 = Vector3(-hx, 0.0, -hz)
	var p1_l: Vector3 = Vector3(-hx, 0.0,  hz)
	var pt_l: Vector3 = Vector3(-hx, peak_h, 0.0)
	var p0_r: Vector3 = Vector3( hx, 0.0, -hz)
	var p1_r: Vector3 = Vector3( hx, 0.0,  hz)
	var pt_r: Vector3 = Vector3( hx, peak_h, 0.0)
	st.set_normal(Vector3.LEFT); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0_l)
	st.set_normal(Vector3.LEFT); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(pt_l)
	st.set_normal(Vector3.LEFT); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1_l)
	st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p1_r)
	st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(pt_r)
	st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p0_r)
	st.generate_tangents()
	var m: ArrayMesh = st.commit()
	if m != null and m.get_surface_count() > 0 and mat != null:
		m.surface_set_material(0, mat)
	return m


func _build_disc_mesh(radius: float, height: float, segs: int, mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var p0: Vector3 = Vector3(cos(a0) * radius, height, sin(a0) * radius)
		var p1: Vector3 = Vector3(cos(a1) * radius, height, sin(a1) * radius)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(Vector3(0.0, height, 0.0))
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)); st.add_vertex(p0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)); st.add_vertex(p1)
	var m: ArrayMesh = st.commit()
	if m != null and m.get_surface_count() > 0 and mat != null:
		m.surface_set_material(0, mat)
	return m


func _build_flat_ring_mesh(r_in: float, r_out: float, thick: float, segs: int, mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hy: float = thick * 0.5
	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var u0: float = float(i) / float(segs) * 8.0
		var u1: float = float(i + 1) / float(segs) * 8.0
		_mats._emit_quad_uv(
			st,
			d0 * r_in + Vector3(0.0, hy, 0.0), d0 * r_out + Vector3(0.0, hy, 0.0),
			d1 * r_out + Vector3(0.0, hy, 0.0), d1 * r_in + Vector3(0.0, hy, 0.0),
			Vector3.UP, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0)
		)
	st.generate_tangents()
	var m: ArrayMesh = st.commit()
	if m != null and m.get_surface_count() > 0 and mat != null:
		m.surface_set_material(0, mat)
	return m


func _make_lighthouse_beam_mat() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	return mat


func _build_volumetric_beam_cone_mesh(r_near: float, r_far: float, length_m: float, segs: int, mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_near: Color = Color(1.0, 0.88, 0.46, 0.34)
	var c_mid: Color = Color(1.0, 0.84, 0.40, 0.14)
	var c_far: Color = Color(1.0, 0.80, 0.34, 0.0)
	var z_mid: float = length_m * 0.42
	var r_mid: float = lerpf(r_near, r_far, 0.42)

	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var x0: float = cos(a0)
		var y0: float = sin(a0)
		var x1: float = cos(a1)
		var y1: float = sin(a1)
		var n0: Vector3 = Vector3(x0, y0, 0.0)
		var n1: Vector3 = Vector3(x1, y1, 0.0)
		var p_n0: Vector3 = Vector3(x0 * r_near, y0 * r_near, 0.0)
		var p_n1: Vector3 = Vector3(x1 * r_near, y1 * r_near, 0.0)
		var p_m0: Vector3 = Vector3(x0 * r_mid,  y0 * r_mid,  z_mid)
		var p_m1: Vector3 = Vector3(x1 * r_mid,  y1 * r_mid,  z_mid)
		var p_f0: Vector3 = Vector3(x0 * r_far,  y0 * r_far,  length_m)
		var p_f1: Vector3 = Vector3(x1 * r_far,  y1 * r_far,  length_m)

		# Near -> Mid band
		st.set_normal(n0); st.set_color(c_near); st.add_vertex(p_n0)
		st.set_normal(n1); st.set_color(c_near); st.add_vertex(p_n1)
		st.set_normal(n1); st.set_color(c_mid);  st.add_vertex(p_m1)
		st.set_normal(n0); st.set_color(c_near); st.add_vertex(p_n0)
		st.set_normal(n1); st.set_color(c_mid);  st.add_vertex(p_m1)
		st.set_normal(n0); st.set_color(c_mid);  st.add_vertex(p_m0)

		# Mid -> Far band
		st.set_normal(n0); st.set_color(c_mid);  st.add_vertex(p_m0)
		st.set_normal(n1); st.set_color(c_mid);  st.add_vertex(p_m1)
		st.set_normal(n1); st.set_color(c_far);  st.add_vertex(p_f1)
		st.set_normal(n0); st.set_color(c_mid);  st.add_vertex(p_m0)
		st.set_normal(n1); st.set_color(c_far);  st.add_vertex(p_f1)
		st.set_normal(n0); st.set_color(c_far);  st.add_vertex(p_f0)

	var m: ArrayMesh = st.commit()
	if m != null and m.get_surface_count() > 0 and mat != null:
		m.surface_set_material(0, mat)
	return m


func _make_flame_mat() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	return mat


func _build_crossed_flame_mesh(mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_bot: Color = Color(1.0, 0.45, 0.08, 0.92)
	var c_mid: Color = Color(1.0, 0.78, 0.22, 0.85)
	var c_tip: Color = Color(1.0, 0.96, 0.65, 0.05)
	for qi: int in range(3):
		var a: float = deg_to_rad(float(qi) * 60.0)
		var dx: float = cos(a)
		var dz: float = sin(a)
		var bl: Vector3 = Vector3(-dx * 0.28, 0.0, -dz * 0.28)
		var br: Vector3 = Vector3( dx * 0.28, 0.0,  dz * 0.28)
		var ml: Vector3 = Vector3(-dx * 0.16, 0.44, -dz * 0.16)
		var mr: Vector3 = Vector3( dx * 0.16, 0.44,  dz * 0.16)
		var tip: Vector3 = Vector3(0.0, 0.94, 0.0)
		st.set_normal(Vector3.UP); st.set_color(c_bot); st.add_vertex(bl)
		st.set_normal(Vector3.UP); st.set_color(c_bot); st.add_vertex(br)
		st.set_normal(Vector3.UP); st.set_color(c_mid); st.add_vertex(mr)
		st.set_normal(Vector3.UP); st.set_color(c_bot); st.add_vertex(bl)
		st.set_normal(Vector3.UP); st.set_color(c_mid); st.add_vertex(mr)
		st.set_normal(Vector3.UP); st.set_color(c_mid); st.add_vertex(ml)
		st.set_normal(Vector3.UP); st.set_color(c_mid); st.add_vertex(ml)
		st.set_normal(Vector3.UP); st.set_color(c_mid); st.add_vertex(mr)
		st.set_normal(Vector3.UP); st.set_color(c_tip); st.add_vertex(tip)
	var m: ArrayMesh = st.commit()
	if m != null and m.get_surface_count() > 0 and mat != null:
		m.surface_set_material(0, mat)
	return m


func _build_coastal_grass_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_angles: Array[float] = [0.0, 120.0, 240.0]
	var blade_leans: Array[float] = [0.13, 0.15, 0.12]
	var blade_heights: Array[float] = [0.38, 0.34, 0.40]
	var base_half_w: float = 0.088
	var t_steps: Array[float] = [0.0, 0.46, 1.0]
	for bi: int in range(3):
		var a_rad: float = deg_to_rad(blade_angles[bi])
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		for si: int in range(2):
			var t0: float = t_steps[si]
			var t1: float = t_steps[si + 1]
			var w0: float = base_half_w * (1.0 - t0 * 0.78)
			var w1: float = 0.0 if si == 1 else base_half_w * (1.0 - t1 * 0.78)
			var c0: Vector3 = Vector3(dx * (0.042 + blade_leans[bi] * t0 * t0), lerpf(-0.015, blade_heights[bi], t0), dz * (0.042 + blade_leans[bi] * t0 * t0))
			var c1: Vector3 = Vector3(dx * (0.042 + blade_leans[bi] * t1 * t1), lerpf(-0.015, blade_heights[bi], t1), dz * (0.042 + blade_leans[bi] * t1 * t1))
			var nrm: Vector3 = Vector3(dx * 0.22, 0.96, dz * 0.22).normalized()
			var l0: Vector3 = c0 - Vector3(tx * w0, 0.0, tz * w0)
			var r0: Vector3 = c0 + Vector3(tx * w0, 0.0, tz * w0)
			var col0: Color = Color(t0, t0, t0, 1.0)
			var col1: Color = Color(t1, t1, t1, 1.0)
			if si == 1:
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.5, t1)); st.add_vertex(c1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
			else:
				var l1: Vector3 = c1 - Vector3(tx * w1, 0.0, tz * w1)
				var r1: Vector3 = c1 + Vector3(tx * w1, 0.0, tz * w1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.0, t1)); st.add_vertex(l1)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
	return st.commit()


func _build_coastal_flower_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li: int in range(3):
		var a_rad: float = deg_to_rad(float(li) * 120.0 + 18.0)
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var nrm: Vector3 = Vector3(dx * 0.28, 0.94, dz * 0.28).normalized()
		var p_base: Vector3 = Vector3(dx * 0.01, -0.01, dz * 0.01)
		var p_ml: Vector3 = Vector3(dx * 0.085 - tx * 0.050, 0.082, dz * 0.085 - tz * 0.050)
		var p_mr: Vector3 = Vector3(dx * 0.085 + tx * 0.050, 0.082, dz * 0.085 + tz * 0.050)
		var p_tip: Vector3 = Vector3(dx * 0.16, 0.13, dz * 0.16)
		st.set_normal(nrm); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.26, 0.26, 0.26, 1)); st.set_uv(Vector2(0.0, 0.5)); st.add_vertex(p_ml)
		st.set_normal(nrm); st.set_color(Color(0.42, 0.42, 0.42, 1)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.42, 0.42, 0.42, 1)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0.26, 0.26, 0.26, 1)); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(p_mr)
	for ss: Array in [[40.0, 0.33, 0.080], [160.0, 0.29, 0.090], [280.0, 0.35, 0.075]]:
		var a_r: float = deg_to_rad(float(ss[0]))
		var dx: float = cos(a_r)
		var dz: float = sin(a_r)
		var tx: float = -dz
		var tz: float = dx
		var top_c: Vector3 = Vector3(dx * float(ss[2]), float(ss[1]), dz * float(ss[2]))
		var stem_n: Vector3 = Vector3(dx * 0.20, 0.96, dz * 0.20).normalized()
		st.set_normal(stem_n); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-tx * 0.017, 0.0, -tz * 0.017))
		st.set_normal(stem_n); st.set_color(Color(0.46, 0.46, 0.46, 1)); st.set_uv(Vector2(0.5, 0.8)); st.add_vertex(top_c + Vector3(0.0, 0.008, 0.0))
		st.set_normal(stem_n); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(tx * 0.017, 0.0, tz * 0.017))
		for pi: int in range(4):
			var pa0: float = a_r + float(pi) * (TAU / 4.0)
			st.set_normal(Vector3.UP); st.set_color(Color(0.88, 0.88, 0.88, 1)); st.set_uv(Vector2(0.5, 0.88)); st.add_vertex(top_c + Vector3(0.0, -0.006, 0.0))
			st.set_normal(Vector3.UP); st.set_color(Color(1, 1, 1, 1)); st.set_uv(Vector2(0.2, 1.0)); st.add_vertex(top_c + Vector3(cos(pa0 - 0.42) * 0.088, 0.030, sin(pa0 - 0.42) * 0.088))
			st.set_normal(Vector3.UP); st.set_color(Color(1, 1, 1, 1)); st.set_uv(Vector2(0.8, 1.0)); st.add_vertex(top_c + Vector3(cos(pa0 + 0.42) * 0.088, 0.030, sin(pa0 + 0.42) * 0.088))
	return st.commit()


func _spawn_chunked_multimeshes(
	parent: Node3D, base_name: String, mesh: ArrayMesh, mat: Material,
	xfs: Array[Transform3D], customs: Array[Color], cell_size_m: float, fade_end_m: float
) -> void:
	if xfs.is_empty() or mesh == null:
		return
	var mm_mesh: ArrayMesh = mesh.duplicate() as ArrayMesh
	if mat != null and mm_mesh.get_surface_count() > 0:
		mm_mesh.surface_set_material(0, mat)

	var cells: Dictionary = {}
	for i: int in range(xfs.size()):
		var xf: Transform3D = xfs[i]
		var p: Vector3 = xf.origin
		var key: String = "%d,%d" % [int(floor(p.x / cell_size_m)), int(floor(p.z / cell_size_m))]
		if not cells.has(key):
			cells[key] = {"xfs": [] as Array[Transform3D], "cust": [] as Array[Color], "min": p, "max": p}
		var cd: Dictionary = cells[key] as Dictionary
		(cd["xfs"] as Array[Transform3D]).append(xf)
		(cd["cust"] as Array[Color]).append(customs[i])
		cd["min"] = (cd["min"] as Vector3).min(p)
		cd["max"] = (cd["max"] as Vector3).max(p)

	var keys: Array = cells.keys()
	keys.sort()
	var chunk_idx: int = 0
	for k_v: Variant in keys:
		var cd: Dictionary = cells[k_v] as Dictionary
		var cxfs: Array[Transform3D] = cd["xfs"] as Array[Transform3D]
		var ccust: Array[Color] = cd["cust"] as Array[Color]
		if cxfs.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.use_custom_data = true
		mm.instance_count = cxfs.size()
		mm.mesh = mm_mesh
		for ci: int in range(cxfs.size()):
			mm.set_instance_transform(ci, cxfs[ci])
			mm.set_instance_custom_data(ci, ccust[ci])
		var cell_aabb: AABB = AABB((cd["min"] as Vector3) - Vector3(0.5, 0.1, 0.5), ((cd["max"] as Vector3) - (cd["min"] as Vector3)) + Vector3(1.0, 1.0, 1.0))
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "%s_%d" % [base_name, chunk_idx]
		mmi.multimesh = mm
		mmi.custom_aabb = cell_aabb
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mmi.visibility_range_end = fade_end_m + cell_aabb.size.length() * 0.5 + 3.0
		mmi.visibility_range_end_margin = 3.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		parent.add_child(mmi)
		_mats.mark_no_batch(mmi)
		_r38_foliage_chunks.append(mmi)
		chunk_idx += 1


func _upgrade_foliage_to_r29_low_sway(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mi.visibility_range_end = 0.0
			mi.visibility_range_end_margin = 0.0
			mi.visibility_range_begin = 0.0
			mi.visibility_range_begin_margin = 0.0
			if _r29_foliage_sh == null or mi.mesh == null:
				continue
			for si: int in range(mi.mesh.get_surface_count()):
				var sm: Material = mi.get_surface_override_material(si)
				if sm == null:
					sm = mi.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var shm: ShaderMaterial = sm as ShaderMaterial
					if shm.shader != null and ("r28_foliage_3d" in shm.shader.resource_path or "r29_foliage_3d" in shm.shader.resource_path):
						var rid_k: int = shm.get_rid().get_id()
						if not _foliage_mat_cache.has(rid_k):
							var dup: ShaderMaterial = shm.duplicate() as ShaderMaterial
							dup.shader = _r29_foliage_sh
							dup.set_shader_parameter(&"wind_sway", minf(float(dup.get_shader_parameter(&"wind_sway")), 0.010))
							dup.set_shader_parameter(&"wind_speed", 0.85)
							dup.set_shader_parameter(&"normal_strength", minf(float(dup.get_shader_parameter(&"normal_strength")), 0.46))
							dup.set_shader_parameter(&"roughness_base", maxf(float(dup.get_shader_parameter(&"roughness_base")), 0.48))
							_foliage_mat_cache[rid_k] = dup
						mi.set_surface_override_material(si, _foliage_mat_cache[rid_k] as Material)
