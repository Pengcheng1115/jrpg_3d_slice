extends Node3D
class_name SouthBayBuilder

## South Bay Archipelago & Coral Reefs Builder (migrated from R38SouthBayBuilder).
## - Opens Harbor CargoPier_West & CargoPier_East south tips without clipping.
## - Builds Artery 1 South Sea Bridge, Artery 2 Low-Tide Sandbar Causeway, and Zone S1.
## - Delegates Zones S2..S4, coastal flora/trees, chests & coastal props to SouthBayProps.

const _Props3D := preload("res://core/world/prop_3d_library.gd")
const _Trees3D := preload("res://core/world/tree_3d_library.gd")
const _Kit30 := preload("res://core/world/building_kit_r30.gd")
const _PropsHelper := preload("res://core/world/south_bay_props.gd")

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
const BRIDGE_P0: Vector3 = Vector3(-13.28, 0.06, 126.30)
const BRIDGE_PC: Vector3 = Vector3(-8.36, 4.0275, 146.62)
const BRIDGE_P1: Vector3 = Vector3(-4.00, 0.885, 166.46)
const BRIDGE_WIDTH: float = 5.60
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
var _mats: Materials = null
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
var _props: RefCounted = null


func setup(root: Node3D, mats: Materials, contract: Dictionary) -> void:
	_root = root
	_mats = mats
	_contract = contract
	if _props == null:
		_props = _PropsHelper.new(self)
	_clear_state()


func build_all() -> void:
	if _root == null or _mats == null:
		return
	if _props == null:
		_props = _PropsHelper.new(self)
	_clear_state()

	_sb_root = Node3D.new()
	_sb_root.name = "R38SouthBayArchipelago"
	_root.add_child(_sb_root)
	_r29_foliage_sh = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader

	_open_harbor_pier_tips()
	_build_artery1_south_sea_bridge()
	_build_artery2_low_tide_sandbar_causeway()
	_build_zone_s1_white_sand_bay()
	_props._build_zone_s2_fishing_village_and_overlook()
	_props._build_zone_s3_coral_cliff_and_lighthouse()
	_props._build_zone_s4_tidal_sanctuary_ring()
	_props._build_coastal_trees_and_flora()
	_props._build_treasure_chests_npcs_and_anchors()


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
		var seg_mid: Vector3 = pa.lerp(pb, 0.5)
		var seg_fwd: Vector3 = Vector3(pb.x - pa.x, 0.0, pb.z - pa.z)
		var seg_len: float = Vector2(seg_fwd.x, seg_fwd.z).length()
		var seg_yaw: float = rad_to_deg(atan2(seg_fwd.x, seg_fwd.z)) if seg_len > 0.05 else 0.0
		var seg_r: Vector3 = (ra + rb).normalized()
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
			var g_pos: Vector3 = seg_mid + seg_r * (sgn * ((hwa + hwb) * 0.5 + 0.14))
			_mats.add_world_collider_box(
				g, "SouthBridge_Guard22_%s_%d" % [tag, si],
				Vector3(g_pos.x, g_pos.y + 1.25, g_pos.z),
				Vector3(0.58, 2.80, seg_len + 0.44), seg_yaw, LAYER_GUARDRAIL, true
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

		# Continuous 2.2m LAYER_GUARDRAIL + driftwood bollards along sandbar boardwalk flanks (0 water dropoffs!)
		var cw_mid: Vector3 = pa.lerp(pb, 0.5)
		var cw_fwd: Vector3 = Vector3(pb.x - pa.x, 0.0, pb.z - pa.z)
		var cw_len: float = Vector2(cw_fwd.x, cw_fwd.z).length()
		var cw_yaw: float = rad_to_deg(atan2(cw_fwd.x, cw_fwd.z)) if cw_len > 0.05 else 0.0
		var rm: Vector3 = (ra + rb).normalized()
		for sgn_g: float in [-1.0, 1.0]:
			var gp: Vector3 = cw_mid + rm * (sgn_g * (deck_half_w + 0.14))
			_mats.add_world_collider_box(
				g, "Causeway_Guard22_%d_%s" % [si, "W" if sgn_g < 0.0 else "E"],
				Vector3(gp.x, gp.y + 1.25, gp.z),
				Vector3(0.56, 2.80, cw_len + 0.44), cw_yaw, LAYER_GUARDRAIL, true
			)
		if si >= 1 and si <= n_segs - 1:
			var pm: Vector3 = cw_mid
			for sgn_b: float in [-1.0, 1.0]:
				var bp: Vector3 = pm + rm * (sgn_b * (deck_half_w + 0.24))
				_mats.add_solid_cylinder(
					g, "Causeway_Guardrail_Bollard_%d_%s" % [si, "W" if sgn_b < 0.0 else "E"],
					Vector3(bp.x, bp.y - 0.14, bp.z), 0.14, 0.88,
					"timber_beam_dark", 8, 1.5, Color(0.82, 0.76, 0.68), LAYER_SOLID | LAYER_GUARDRAIL, true
				)
				var rail_mi: MeshInstance3D = _mats.add_solid_prop_box(
					g, "Causeway_GuardCord_%d_%s" % [si, "W" if sgn_b < 0.0 else "E"],
					Vector3(bp.x, bp.y + 0.54, bp.z), Vector3(0.10, 0.10, cw_len + 0.12), Vector3(0.0, cw_yaw, 0.0),
					"wood_oak_furniture", 1.6, Color(0.90, 0.84, 0.72), 0, true
				)
				rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Glowing coral clusters nestled along shallow tide edges (strictly outside 4.4m boardwalk!)
		if si in [2, 4, 6, 8, 10]:
			var sgn_c: float = 1.0 if (si % 4 == 2) else -1.0
			var cpos: Vector3 = pa.lerp(pb, 0.5) + ra * (sgn_c * 3.55) + Vector3(0.0, -0.06, 0.0)
			_props._add_coral_cluster(g, "Causeway_Coral_%d" % si, cpos, 0.85 + 0.10 * float(si % 3), float(si) * 47.0, (si % 4 == 2))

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

	# Continuous 2.2m shoreline guardrails along S1 open water edges (spares Artery1/2 & CentralCauseway & S2/S3 ramps)
	for sg_s1: Array in [
		["S1_WaterGuard_NW",    Vector3(-45.80, S1_BEACH_Y, 168.15), Vector3(-12.10, S1_BEACH_Y, 168.15)],
		["S1_WaterGuard_NW2",   Vector3(-12.10, S1_BEACH_Y, 168.15), Vector3(-12.10, S1_BEACH_Y, 166.65)],
		["S1_WaterGuard_NW3",   Vector3(-12.10, S1_BEACH_Y, 166.65), Vector3( -6.80, S1_BEACH_Y, 166.65)],
		["S1_WaterGuard_NMid",  Vector3( -1.00, S1_BEACH_Y, 166.65), Vector3( 17.95, S1_BEACH_Y, 166.65)],
		["S1_WaterGuard_NMid2", Vector3( 17.95, S1_BEACH_Y, 166.65), Vector3( 17.95, S1_BEACH_Y, 171.10)],
		["S1_WaterGuard_NE1",   Vector3( 17.95, S1_BEACH_Y, 171.10), Vector3( 30.20, S1_BEACH_Y, 171.10)],
		["S1_WaterGuard_NE2",   Vector3( 35.80, S1_BEACH_Y, 171.10), Vector3( 45.80, S1_BEACH_Y, 171.10)],
		["S1_WaterGuard_SW",    Vector3(-45.80, S1_BEACH_Y, 213.85), Vector3( -5.75, S1_BEACH_Y, 213.85)],
		["S1_WaterGuard_SE",    Vector3(  5.75, S1_BEACH_Y, 213.85), Vector3( 45.80, S1_BEACH_Y, 213.85)],
		["S1_WaterGuard_WN",    Vector3(-45.80, S1_BEACH_Y, 168.15), Vector3(-45.80, S1_BEACH_Y, 198.90)],
		["S1_WaterGuard_WS",    Vector3(-45.80, S1_BEACH_Y, 207.10), Vector3(-45.80, S1_BEACH_Y, 213.85)],
		["S1_WaterGuard_EN",    Vector3( 45.80, S1_BEACH_Y, 171.05), Vector3( 45.80, S1_BEACH_Y, 199.20)],
		["S1_WaterGuard_ES",    Vector3( 45.80, S1_BEACH_Y, 206.80), Vector3( 45.80, S1_BEACH_Y, 213.95)],
	]:
		_add_guard_line_22(g, str(sg_s1[0]), sg_s1[1] as Vector3, sg_s1[2] as Vector3)

	# Coastal boulders framing beach coves (strictly >= 5m clear of all waypoints!)
	for b_sp: Array in [
		["S1_CoveBoulder_NW", Vector3(-42.0, S1_BEACH_Y - 0.15, 171.2), Vector3(1.15, 1.05, 1.10), 22.0, true],
		["S1_CoveBoulder_NE", Vector3( 40.8, S1_BEACH_Y - 0.15, 174.6), Vector3(1.10, 1.00, 1.05), -34.0, false],
		["S1_CoveBoulder_SE", Vector3( 39.5, S1_BEACH_Y - 0.15, 211.8), Vector3(1.05, 0.95, 1.05), 48.0, false],
	]:
		_props._add_coastal_boulder(g, str(b_sp[0]), b_sp[1] as Vector3, b_sp[2] as Vector3, float(b_sp[3]), bool(b_sp[4]), S1_BEACH_Y)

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
	_props._add_collided_anchor_rope(parent, "Ship_AnchorRope", pos + Vector3(-4.10, 0.0, 2.90), 1.25, 42.0)
	_props._add_collided_fish_barrel(parent, "Ship_Barrel_A", pos + Vector3(-2.60, 0.0, 4.30), 1.00, 18.0)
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
	emb_mi.mesh = _props._build_disc_mesh(0.48, 0.10, 8, ember_mat)
	emb_mi.position = Vector3(0.0, 0.12, 0.0)
	emb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emb_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(emb_mi)
	_mats.mark_no_batch(emb_mi)

	var fl_mi: MeshInstance3D = MeshInstance3D.new()
	fl_mi.name = "CampfireFlame"
	fl_mi.mesh = _props._build_crossed_flame_mesh(_props._make_flame_mat())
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


func _add_guard_line_22(parent: Node3D, prefix: String, p0: Vector3, p1: Vector3) -> void:
	var delta: Vector3 = p1 - p0
	var length: float = Vector2(delta.x, delta.z).length()
	if length < 0.35:
		return
	var yaw: float = rad_to_deg(atan2(-delta.z, delta.x))
	var mid: Vector3 = (p0 + p1) * 0.5
	_mats.add_world_collider_box(
		parent, prefix + "_Guard22",
		Vector3(mid.x, mid.y + 1.70, mid.z), Vector3(length + 0.35, 3.40, 0.54),
		yaw, LAYER_GUARDRAIL, true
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
	if (col_layer & LAYER_GUARDRAIL) != 0:
		_mats.add_world_collider_box(
			parent, prefix + "_Guard22",
			Vector3(mid.x, mid.y + 1.70, mid.z), Vector3(length + 0.35, 3.40, 0.54),
			yaw, LAYER_GUARDRAIL, true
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
	_Props3D.add_3d_lantern(g, _mats, "Lantern3D", Vector3(0.0, post_h - 0.22, 0.34), 0.44, 0.54, 1.50, true)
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
