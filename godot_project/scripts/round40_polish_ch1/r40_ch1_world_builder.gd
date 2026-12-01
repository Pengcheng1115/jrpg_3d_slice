extends Node3D
class_name R40Ch1WorldBuilder

## Round 40 Chapter 1 World Builder:
##   1. Module 1 — Seamless Extension West of West Forest Gate:
##      「D1 西境古磨坊风脉遗迹」(`x = -242.08..-336.0m`, `z = -44.0..+44.0m`, `Y = 9.0m`)
##      * Opens R39's West Gate center passage (`open_west_gate_passage`) while keeping
##        flanking walls intact, and cleanly replaces R39's `x <= -242.04` placeholder
##        extension so zero Z-fighting and zero dangling audit probes occur.
##      * Disjoint meadow plateau (`Y = 9.0m`), cobble approach path (`Y = 9.025m`),
##        circular stone ruins plaza (`center = (-304.0, 9.028, 0.0)`, `radius = 18.0m`),
##        rotating 4-blade Ancient Old Windmill Tower at `(-322.0, 9.0, -14.0)`,
##        glowing cyan wind-vein conduits & Federation brass siphon pipes at `(-312, 9.0, +13.0)`,
##        inspectable `Orph-...` Five-Pipe Organ Stone Relief at `(-284.0, 9.0, -13.5)`,
##        perimeter trees, stone ruin walls, and continuous `LAYER_GUARDRAIL` boundaries.
##   2. Module 2 — East Royal Trade Road (`x = +120..+232`) & West Forest/Old Mill
##      Interactive RPG Content:
##      * 8 Grounded 3D Flip-Lid Treasure Chests (`r40_east_chest_01..04`, `r40_west_chest_01..04`)
##      * 2 Cozy Field Campfire Rest Points (`r40_east_campfire`, `r40_west_campfire`)
##      * 2 Waystone Fast-Travel Monoliths (`waystone_east_gate`, `waystone_west_mill`)
##      * 6 Extra Gather Node Specs (`get_extra_gather_specs()`)

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")
const R30Kit := preload("res://scripts/round30_tiered_circular_city/r30_building_kit.gd")

const MID_Y: float = 9.0
const SKIRT_BOT_Y: float = -4.15
const COBBLE_TOP_Y: float = 9.025
const PLAZA_TOP_Y: float = 9.028

const D1_MIN_X: float = -336.0
const D1_MAX_X: float = -242.08
const D1_MIN_Z: float = -44.0
const D1_MAX_Z: float = 44.0
const PLAZA_CENTER: Vector2 = Vector2(-304.0, 0.0)
const PLAZA_RADIUS: float = 18.0

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32

var _root: Node3D = null
var _ch1_root: Node3D = null
var _mats: R34Materials = null
var _contract: Dictionary = {}
var _r29_foliage_sh: Shader = null
var _foliage_mat_cache: Dictionary = {}

var _d1_group: Node3D = null
var _mod2_group: Node3D = null
var _windmill_rotor: Node3D = null

var _anim_t: float = 0.0
var _all_lights: Array[OmniLight3D] = []
var _flicker_lights: Array[Dictionary] = []
var _flame_plumes: Array[Dictionary] = []
var _waystone_crystals: Array[Dictionary] = []
var _siphon_glow_nodes: Array[Dictionary] = []
var _distant_detail_nodes: Array[Node3D] = []

var _chests: Array[Dictionary] = []
var _chest_by_id: Dictionary = {}
var _chest_anim_entries: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _extra_gather_specs: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []

var _tree_count: int = 0
var _west_gate_opened_count: int = 0
var _r39_ext_cleaned_count: int = 0
var _opened_roads_ids: Dictionary = {}


func setup(root: Node3D, mats: R34Materials, contract: Dictionary) -> void:
	_root = root
	_mats = mats
	_contract = contract
	_clear_state()


func build_all() -> void:
	if _root == null or _mats == null:
		return
	_clear_state()

	_ch1_root = Node3D.new()
	_ch1_root.name = "R40Ch1World"
	_root.add_child(_ch1_root)
	_r29_foliage_sh = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader

	var r39_roads: Node = _find_r39_roads_node()
	if r39_roads != null:
		open_west_gate_passage(r39_roads)

	_build_module1_d1_old_windmill_ruins()
	_build_module2_ch1_interactive_rpg_content()
	_register_ch1_anchors_and_gather_specs()


func _clear_state() -> void:
	if _ch1_root != null and is_instance_valid(_ch1_root):
		_ch1_root.queue_free()
	_ch1_root = null
	_d1_group = null
	_mod2_group = null
	_windmill_rotor = null
	_anim_t = 0.0
	_all_lights.clear()
	_flicker_lights.clear()
	_flame_plumes.clear()
	_waystone_crystals.clear()
	_siphon_glow_nodes.clear()
	_distant_detail_nodes.clear()
	_foliage_mat_cache.clear()
	_chests.clear()
	_chest_by_id.clear()
	_chest_anim_entries.clear()
	_interact_anchors.clear()
	_extra_gather_specs.clear()
	_audit_items.clear()
	_tree_count = 0
	_west_gate_opened_count = 0
	_r39_ext_cleaned_count = 0
	_opened_roads_ids.clear()


func open_west_gate_passage(roads_root: Node) -> int:
	if roads_root == null:
		roads_root = _find_r39_roads_node()
	if roads_root == null:
		return 0

	var target_root: Node = _resolve_roads_container(roads_root)
	var roads_builder: Node = _find_r39_roads_builder_node()
	var rid: int = target_root.get_instance_id()
	if _opened_roads_ids.has(rid) and _west_gate_opened_count > 0:
		return _west_gate_opened_count

	var mod4: Node = target_root.get_node_or_null("Module4_WestForestAvenue")
	var scan_root: Node = mod4 if mod4 != null else target_root

	var passage_removed: int = 0
	var ext_removed: Array[Node] = []
	var freed_ids: Dictionary = {}

	var st: Array[Node] = [scan_root]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		var nm: String = String(cur.name)
		var pos_x: float = (cur as Node3D).position.x if (cur is Node3D) else 0.0
		var pos_z: float = (cur as Node3D).position.z if (cur is Node3D) else 0.0

		# 1. Remove center road passage blocker at West Gate (|z| <= 7.5, x around -242..-245)
		var is_center_blocker: bool = false
		if cur != scan_root:
			if nm == "WestRoad_WorldExit_Guard22":
				is_center_blocker = true
			elif ("WorldExit" in nm or "Guard" in nm or "GateBarrier" in nm) and cur is Node3D:
				if pos_x >= -247.5 and pos_x <= -237.5 and absf(pos_z) <= 7.5:
					is_center_blocker = true
			elif cur is StaticBody3D and cur.get_parent() == scan_root:
				if pos_x >= -247.5 and pos_x <= -237.5 and absf(pos_z) <= 7.5:
					is_center_blocker = true

		if is_center_blocker:
			_disable_subtree(cur)
			freed_ids[cur.get_instance_id()] = true
			if cur.get_parent() != null:
				cur.get_parent().remove_child(cur)
			cur.queue_free()
			passage_removed += 1
			continue

		# 2. Clean R39's placeholder West Extension slabs/props/trees at x <= -242.02
		#    while preserving WestRoad_PerimW_N/S and WestRoad_WorldExit_CheekN/S flanking walls!
		var is_ext_overlap: bool = false
		if cur != scan_root:
			if nm.begins_with("WestRoad_Ext"):
				is_ext_overlap = true
			elif nm.begins_with("R39RoadTree_") and cur is Node3D and pos_x <= -244.0:
				is_ext_overlap = true

		if is_ext_overlap:
			_disable_subtree(cur)
			freed_ids[cur.get_instance_id()] = true
			ext_removed.append(cur)
			continue

		for ch: Node in cur.get_children():
			st.append(ch)

	for rm: Node in ext_removed:
		if rm.get_parent() != null:
			rm.get_parent().remove_child(rm)
		rm.queue_free()
		_r39_ext_cleaned_count += 1

	if roads_builder != null and not freed_ids.is_empty():
		_prune_r39_freed_references(roads_builder, freed_ids)

	_opened_roads_ids[rid] = true
	_west_gate_opened_count += passage_removed
	return passage_removed


func _resolve_roads_container(roads_root: Node) -> Node:
	if roads_root.get_node_or_null("Module4_WestForestAvenue") != null:
		return roads_root
	var sub_r39: Node = roads_root.get_node_or_null("R39WorldRoads")
	if sub_r39 != null:
		return sub_r39
	var raw_rr: Variant = roads_root.get("_roads_root")
	if raw_rr is Node and is_instance_valid(raw_rr as Node):
		return raw_rr as Node
	if roads_root.get_parent() != null:
		var sib: Node = roads_root.get_parent().get_node_or_null("R39WorldRoads")
		if sib != null:
			return sib
	return roads_root


func _find_r39_roads_node() -> Node:
	if _root == null:
		return null
	var hit: Node = _root.get_node_or_null("R39WorldRoads")
	if hit != null:
		return hit
	if _root.get_parent() != null:
		hit = _root.get_parent().get_node_or_null("R39WorldRoads")
	return hit


func _find_r39_roads_builder_node() -> Node:
	if _root == null:
		return null
	var hit: Node = _root.get_node_or_null("R39WorldRoadsBuilder")
	if hit != null:
		return hit
	if _root.get_parent() != null:
		hit = _root.get_parent().get_node_or_null("R39WorldRoadsBuilder")
	return hit


func _prune_r39_freed_references(roads_builder: Node, freed_ids: Dictionary) -> void:
	var audit_v: Variant = roads_builder.get("_audit_items")
	if audit_v is Array:
		var audit_arr: Array = audit_v as Array
		var kept_audit: Array[Dictionary] = []
		for it_v: Variant in audit_arr:
			if not (it_v is Dictionary):
				continue
			var it: Dictionary = it_v as Dictionary
			var nr: Variant = it.get("node", null)
			var drop_it: bool = false
			if nr is Node:
				if not is_instance_valid(nr as Node) or freed_ids.has((nr as Node).get_instance_id()):
					drop_it = true
			var p: Vector3 = it.get("pos", Vector3.ZERO) as Vector3
			var iid: String = str(it.get("id", ""))
			if p.x <= -244.0 and ("westroad_ext" in iid or iid.begins_with("tree_r39roadtree_")):
				drop_it = true
			if not drop_it:
				kept_audit.append(it)
		audit_arr.clear()
		for k_it: Dictionary in kept_audit:
			audit_arr.append(k_it)

	var det_v: Variant = roads_builder.get("_distant_detail_nodes")
	if det_v is Array:
		var det_arr: Array = det_v as Array
		var kept_det: Array[Node3D] = []
		for dn_v: Variant in det_arr:
			if dn_v is Node3D and is_instance_valid(dn_v as Node3D):
				if not freed_ids.has((dn_v as Node3D).get_instance_id()):
					kept_det.append(dn_v as Node3D)
		det_arr.clear()
		for dn_k: Node3D in kept_det:
			det_arr.append(dn_k)


func _disable_subtree(node: Node) -> void:
	var st: Array[Node] = [node]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		if _mats != null:
			_mats.mark_no_batch(cur)
		if cur is Node3D:
			(cur as Node3D).visible = false
		if cur is CollisionObject3D:
			var co: CollisionObject3D = cur as CollisionObject3D
			co.collision_layer = 0
			co.collision_mask = 0
		if cur is CollisionShape3D:
			(cur as CollisionShape3D).disabled = true
		for ch: Node in cur.get_children():
			st.append(ch)


func step_animations(dt: float, elapsed: float = 0.0) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_anim_t = elapsed if elapsed > 0.0 else (_anim_t + step_dt)

	if _windmill_rotor != null and is_instance_valid(_windmill_rotor):
		if not _windmill_rotor.is_inside_tree() or _windmill_rotor.is_visible_in_tree():
			_windmill_rotor.rotate_z(deg_to_rad(-24.0) * step_dt)

	for fl: Dictionary in _flicker_lights:
		var raw_ol: Variant = fl.get("light", null)
		if raw_ol != null and is_instance_valid(raw_ol):
			var ol: OmniLight3D = raw_ol as OmniLight3D
			if ol.is_inside_tree() and not ol.is_visible_in_tree():
				continue
			var base_e: float = float(fl.get("base_energy", 2.0))
			var amp: float = float(fl.get("amp", 0.10))
			var ph: float = float(fl.get("phase", 0.0))
			ol.light_energy = base_e * ((1.0 - amp) + amp * sin(_anim_t * 5.2 + ph))

	for fp: Dictionary in _flame_plumes:
		var raw_mi: Variant = fp.get("node", null)
		if raw_mi != null and is_instance_valid(raw_mi):
			var mi: MeshInstance3D = raw_mi as MeshInstance3D
			if mi.is_inside_tree() and not mi.is_visible_in_tree():
				continue
			var ph: float = float(fp.get("phase", 0.0))
			var sxz: float = 0.88 + 0.16 * sin(_anim_t * 7.4 + ph)
			var sy: float = 0.90 + 0.24 * cos(_anim_t * 9.6 + ph * 1.3)
			mi.scale = Vector3(sxz, sy, sxz)

	for wc: Dictionary in _waystone_crystals:
		var raw_c: Variant = wc.get("node", null)
		if raw_c != null and is_instance_valid(raw_c):
			var cn: Node3D = raw_c as Node3D
			if cn.is_inside_tree() and not cn.is_visible_in_tree():
				continue
			var base_y: float = float(wc.get("base_y", 2.85))
			var ph: float = float(wc.get("phase", 0.0))
			cn.position.y = base_y + sin(_anim_t * 2.5 + ph) * 0.075
			cn.rotation_degrees.y = wrapf(cn.rotation_degrees.y + 42.0 * step_dt, 0.0, 360.0)

	for sg: Dictionary in _siphon_glow_nodes:
		var raw_sm: Variant = sg.get("mat", null)
		if raw_sm is ShaderMaterial:
			var ph: float = float(sg.get("phase", 0.0))
			var pulse: float = 1.65 + 0.45 * sin(_anim_t * 3.2 + ph)
			(raw_sm as ShaderMaterial).set_shader_parameter("emissive_strength", pulse)

	for ae: Dictionary in _chest_anim_entries:
		var raw_piv: Variant = ae.get("lid_pivot", null)
		var target_deg: float = float(ae.get("target_deg", 0.0))
		var cur_deg: float = float(ae.get("cur_deg", 0.0))
		if absf(cur_deg - target_deg) > 0.25 and raw_piv != null and is_instance_valid(raw_piv):
			cur_deg = lerpf(cur_deg, target_deg, clampf(step_dt * 11.0, 0.0, 1.0))
			ae["cur_deg"] = cur_deg
			(raw_piv as Node3D).rotation_degrees.x = cur_deg
		var is_open: bool = bool(ae.get("opened", false))
		var cph: float = float(ae.get("phase", 0.0))
		var raw_gl: Variant = ae.get("light", null)
		if raw_gl != null and is_instance_valid(raw_gl):
			var gl: OmniLight3D = raw_gl as OmniLight3D
			var base_ce: float = 3.10 if is_open else 0.72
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


func _xz_box_dist_sq(p: Vector3, xmin: float, xmax: float, zmin: float, zmax: float) -> float:
	var dx: float = 0.0
	if p.x < xmin:
		dx = xmin - p.x
	elif p.x > xmax:
		dx = p.x - xmax
	var dz: float = 0.0
	if p.z < zmin:
		dz = zmin - p.z
	elif p.z > zmax:
		dz = p.z - zmax
	return dx * dx + dz * dz


func update_distance_culling(player_pos: Vector3) -> void:
	const D1_CUT_SQ: float = 170.0 * 170.0
	if _d1_group != null and is_instance_valid(_d1_group):
		var vd1: bool = _xz_box_dist_sq(player_pos, D1_MIN_X, D1_MAX_X, D1_MIN_Z, D1_MAX_Z) <= D1_CUT_SQ
		if _d1_group.visible != vd1:
			_d1_group.visible = vd1

	const DETAIL_CUT_SQ: float = 175.0 * 175.0
	for dn: Node3D in _distant_detail_nodes:
		if dn == null or not is_instance_valid(dn):
			continue
		var show_node: bool = dn.position.distance_squared_to(player_pos) <= DETAIL_CUT_SQ
		if dn.visible != show_node:
			dn.visible = show_node


func sample_ground_y(x: float, z: float) -> float:
	if x < -340.0 or x > -241.5 or absf(z) > 48.0:
		return NAN
	if Vector2(x - PLAZA_CENTER.x, z - PLAZA_CENTER.y).length() <= PLAZA_RADIUS + 0.08:
		return PLAZA_TOP_Y
	if x >= -287.0 and x <= -242.04 and absf(z) <= 5.52:
		return COBBLE_TOP_Y
	if x >= D1_MIN_X - 0.15 and x <= -242.02 and absf(z) <= D1_MAX_Z + 0.15:
		return MID_Y
	return NAN


func get_chests() -> Array[Dictionary]:
	return _chests.duplicate()


func get_treasure_chests() -> Array[Dictionary]:
	return _chests.duplicate()


func open_chest(chest_id: String) -> Dictionary:
	return open_treasure_chest(chest_id)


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
				(raw_piv as Node3D).rotation_degrees.x = -105.0
			_reveal_chest_visuals(ae, true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_extra_gather_specs() -> Array[Dictionary]:
	return _extra_gather_specs.duplicate(true)


func get_all_lights() -> Array[OmniLight3D]:
	return _all_lights.duplicate()


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_ch1_world_stats() -> Dictionary:
	return {
		"zone_id": "d1_west_old_windmill",
		"x_range": [D1_MIN_X, D1_MAX_X],
		"z_range": [D1_MIN_Z, D1_MAX_Z],
		"plaza_center": PLAZA_CENTER,
		"plaza_radius": PLAZA_RADIUS,
		"chests": _chests.size(),
		"campfires": 2,
		"waystones": 2,
		"interacts": _interact_anchors.size(),
		"extra_gather_nodes": _extra_gather_specs.size(),
		"trees": _tree_count,
		"lights": _all_lights.size(),
		"west_gate_opened_count": _west_gate_opened_count,
		"r39_ext_cleaned_count": _r39_ext_cleaned_count,
		"windmill_rotor_ok": _windmill_rotor != null and is_instance_valid(_windmill_rotor),
		"has_contract": not _contract.is_empty(),
	}


# ---------------------------------------------------------------------------
# Module 1: D1 西境古磨坊风脉遗迹 (`x = -242.08..-336.0m`, `z = -44..+44m`)
# ---------------------------------------------------------------------------
func _build_module1_d1_old_windmill_ruins() -> void:
	var g: Node3D = _make_group("D1_WestOldWindmillRuins")
	_d1_group = g

	var meadow_tint: Color = Color(0.93, 1.00, 0.89)
	var cobble_tint: Color = Color(0.98, 0.99, 0.94)
	var plaza_tint: Color = Color(0.98, 0.97, 0.92)

	# 0. Recessed seam threshold bridges across [-242.075..-242.005] so capsule never hits 0.08m gap (0 ZF2 >= 0.025m!)
	_add_box_slab(
		g, "D1_GateSeam_BridgeSlab",
		-242.075, -242.005, -8.60, 8.60,
		MID_Y - 0.42, MID_Y - 0.025,
		"r36_outskirts_cobble_road", 3.8, cobble_tint, LAYER_WALKABLE
	)
	_add_box_slab(
		g, "D1_GateSeam_MeadowN",
		-242.075, -242.005, -38.00, -8.64,
		MID_Y - 0.42, MID_Y - 0.025,
		"grass_terrace_wheat", 4.8, meadow_tint, LAYER_WALKABLE
	)
	_add_box_slab(
		g, "D1_GateSeam_MeadowS",
		-242.075, -242.005, 8.64, 38.00,
		MID_Y - 0.42, MID_Y - 0.025,
		"grass_terrace_wheat", 4.8, meadow_tint, LAYER_WALKABLE
	)

	# 1. Disjoint Meadow Plateau Slabs (Y = 9.000m, strictly outside [-322.06..-285.84] x [-18.04..+18.04] & cobble!)
	_add_grass_cliff_box(g, "D1_Meadow_E_N", -285.80, D1_MAX_X, D1_MIN_Z, -5.54, SKIRT_BOT_Y, MID_Y, meadow_tint)
	_add_grass_cliff_box(g, "D1_Meadow_E_S", -285.80, D1_MAX_X, 5.54, D1_MAX_Z, SKIRT_BOT_Y, MID_Y, meadow_tint)
	_add_grass_cliff_box(g, "D1_Meadow_Center_N", -322.06, -285.84, D1_MIN_Z, -18.04, SKIRT_BOT_Y, MID_Y, meadow_tint)
	_add_grass_cliff_box(g, "D1_Meadow_Center_S", -322.06, -285.84, 18.04, D1_MAX_Z, SKIRT_BOT_Y, MID_Y, meadow_tint)
	_add_grass_cliff_box(g, "D1_Meadow_West", D1_MIN_X, -322.10, D1_MIN_Z, D1_MAX_Z, SKIRT_BOT_Y, MID_Y, meadow_tint)

	# 2. Cobble Approach Path (Y = 9.025m, x = -285.80..-242.08, z = -5.50..+5.50)
	_add_road_cliff_box(
		g, "D1_CobbleApproach_Road",
		-285.80, D1_MAX_X, -5.50, 5.50,
		SKIRT_BOT_Y, COBBLE_TOP_Y,
		"r36_outskirts_cobble_road", 3.8, cobble_tint
	)

	# 3. Circular Stone Ruins Plaza (center = (-304.0, 9.028, 0.0), radius = 18.0m) + Spandrel Fillers
	_build_circular_stone_plaza(g, Vector3(PLAZA_CENTER.x, PLAZA_TOP_Y, PLAZA_CENTER.y), PLAZA_RADIUS, 32, plaza_tint)
	_build_plaza_spandrel_meadow_fillers(g, meadow_tint)
	_build_cobble_plaza_join_wedges(g, cobble_tint)

	# 4. Weathered Ruin Stone Rim Columns & Fallen Slabs around Plaza Edge (clear of East Road, Stele & Siphon Pipes)
	for r_ang: float in [-142.0, -92.0, 146.0, 32.0, -34.0]:
		var ar: float = deg_to_rad(r_ang)
		var rp: Vector3 = Vector3(PLAZA_CENTER.x + cos(ar) * 17.5, PLAZA_TOP_Y, PLAZA_CENTER.y + sin(ar) * 17.5)
		_add_ruined_stone_column(g, "D1_PlazaRuinCol_%d" % int(round(r_ang + 180.0)), rp, -r_ang)

	# 5. Iconic Ancient Old Windmill Tower at (-322.0, 9.0, -14.0) facing SE toward Ruins Plaza
	_build_old_windmill_tower(g, Vector3(-322.0, MID_Y, -14.0), 52.0)

	# 6. Glowing Cyan Wind-Vein Conduits & Federation Illegal Brass Siphon Pipes at (-312.0, 9.0, +13.0)
	_build_wind_vein_and_siphon_pipes(g, Vector3(-312.0, sample_ground_y(-312.0, 13.0), 13.0))

	# 7. Inspectable `Orph-...` Five-Pipe Organ Stone Relief Stele at (-284.0, 9.0, -13.5)
	_build_orph_organ_relief_stele(g, Vector3(-284.0, MID_Y, -13.5), -24.0)

	# 8. Perimeter Roadside Lanterns, Forest Trees, Ruin Wall Segments & Continuous LAYER_GUARDRAIL
	for lx: float in [-258.0, -278.0]:
		for lz: float in [-6.35, 6.35]:
			_add_road_lantern_post(
				g, "D1_ApproachLamp_%d_%s" % [int(absf(lx)), "N" if lz < 0.0 else "S"],
				Vector3(lx, MID_Y, lz), 0.0 if lz < 0.0 else 180.0,
				false, 1.45, 13.5, absf(lx) * 0.09
			)

	var d1_trees: Array = [
		# North forest fringe (z <= -29)
		["pine", -256.0, -35.0, 1.15],
		["pine_c", -274.0, -35.5, 1.10],
		["cypress", -294.0, -34.5, 1.12],
		["pine", -312.0, -35.5, 1.18],
		["pine_c", -329.0, -35.0, 1.12],
		["oak", -262.0, -28.5, 1.06],
		["pine", -284.0, -29.5, 1.12],
		["cypress", -308.0, -29.0, 1.10],
		# South forest fringe (z >= +29)
		["pine_c", -256.0, 35.0, 1.12],
		["pine", -276.0, 35.5, 1.16],
		["oak", -296.0, 35.0, 1.08],
		["pine_c", -316.0, 35.5, 1.14],
		["pine", -330.0, 34.5, 1.15],
		["cypress", -284.0, 29.5, 1.08],
		["pine", -308.0, 29.5, 1.10],
		# West rim (x <= -329)
		["pine", -330.0, -24.0, 1.16],
		["pine_c", -330.0, 18.0, 1.12],
		["cypress", -330.0, 27.0, 1.10],
	]
	for tspec: Variant in d1_trees:
		var ta: Array = tspec as Array
		_spawn_ch1_tree(g, str(ta[0]), Vector3(float(ta[1]), MID_Y, float(ta[2])), float(ta[3]), float(ta[1]) * 1.3)

	# Continuous Perimeter Guardrail & Stone Wall Barriers (x = -335.5, z = +-43.5, and East flank connectors)
	_add_split_rail_guard_line(g, "D1_PerimN", Vector3(-335.5, MID_Y, -43.5), Vector3(-242.6, MID_Y, -43.5))
	_add_split_rail_guard_line(g, "D1_PerimS", Vector3(-335.5, MID_Y,  43.5), Vector3(-242.6, MID_Y,  43.5))
	_add_split_rail_guard_line(g, "D1_PerimW", Vector3(-335.5, MID_Y, -43.5), Vector3(-335.5, MID_Y,  43.5), true, true)
	# Close gap between R39's WestRoad_PerimW_N/S (z = +-37.2) and D1's z = +-43.5
	_add_split_rail_guard_line(g, "D1_PerimE_N", Vector3(-242.6, MID_Y, -43.5), Vector3(-242.6, MID_Y, -37.2), true, false)
	_add_split_rail_guard_line(g, "D1_PerimE_S", Vector3(-242.6, MID_Y,  37.2), Vector3(-242.6, MID_Y,  43.5), false, true)
	# Connect R39 PerimW ends (x = -240.5, z = +-37.2) across to D1 PerimE ends (x = -242.6, z = +-37.2)
	_add_split_rail_guard_line(g, "D1_PerimWingN", Vector3(-242.6, MID_Y, -37.2), Vector3(-240.5, MID_Y, -37.2), true, true)
	_add_split_rail_guard_line(g, "D1_PerimWingS", Vector3(-242.6, MID_Y,  37.2), Vector3(-240.5, MID_Y,  37.2), true, true)

	# Low weathered mossy stone perimeter ruin walls behind West & North-West edges
	for wx: float in [-322.0, -304.0, -286.0]:
		_add_mossy_ruin_wall(g, "D1_RuinWallN_%.0f" % absf(wx), Vector3(wx, MID_Y, -40.8), 0.0)
	for wz: float in [-18.0, 0.0, 14.0]:
		_add_mossy_ruin_wall(g, "D1_RuinWallW_%d" % int(wz + 50.0), Vector3(-333.2, MID_Y, wz), 90.0)


func _build_circular_stone_plaza(
	parent: Node3D, center_top: Vector3, radius: float, segs: int, tint: Color
) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_top: float = center_top.y
	var y_bot: float = y_top - 0.50
	var tile_m: float = 4.0

	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var c0: Vector3 = Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var c1: Vector3 = Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var t_ctr: Vector3 = Vector3(0.0, 0.0, 0.0)
		var t0: Vector3 = Vector3(c0.x, 0.0, c0.z)
		var t1: Vector3 = Vector3(c1.x, 0.0, c1.z)
		var b_ctr: Vector3 = Vector3(0.0, y_bot - y_top, 0.0)
		var b0: Vector3 = Vector3(c0.x, y_bot - y_top, c0.z)
		var b1: Vector3 = Vector3(c1.x, y_bot - y_top, c1.z)

		# Top cap
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(t_ctr)
		st.set_uv(Vector2(t0.x / tile_m, t0.z / tile_m)); st.add_vertex(t0)
		st.set_uv(Vector2(t1.x / tile_m, t1.z / tile_m)); st.add_vertex(t1)

		# Bottom cap
		st.set_normal(Vector3.DOWN)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(b_ctr)
		st.set_uv(Vector2(b1.x / tile_m, b1.z / tile_m)); st.add_vertex(b1)
		st.set_uv(Vector2(b0.x / tile_m, b0.z / tile_m)); st.add_vertex(b0)

		# Outer curb side face
		var n_side: Vector3 = Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5)).normalized()
		_mats._emit_quad_uv(
			st, b0, t0, t1, b1, n_side,
			Vector2(float(i), 0.0), Vector2(float(i), 0.25),
			Vector2(float(i + 1), 0.25), Vector2(float(i + 1), 0.0)
		)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat("r36_ruins_flagstone_weathered", Vector2.ONE, tint, false, false))

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "D1_RuinsPlaza_Slab"
	mi.mesh = mesh
	mi.position = center_top
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, true)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "D1_RuinsPlaza_Slab_Col"
	sb.collision_layer = LAYER_WALKABLE
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "CylCol"
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = radius
	cy.height = 0.50
	cs.shape = cy
	cs.position = Vector3(0.0, -0.25, 0.0)
	sb.add_child(cs)
	mi.add_child(sb)
	_mats._register_collider_for_batch(sb, true)

	# Solid cliff foundation underneath circular plaza (0 ZF2)
	_mats.add_solid_cylinder(
		parent, "D1_RuinsPlaza_CliffUnder",
		Vector3(center_top.x, SKIRT_BOT_Y, center_top.z),
		radius - 0.08, y_bot - 0.04 - SKIRT_BOT_Y,
		"r36_outskirts_cliff_rock", 16, 5.0, Color(0.85, 0.87, 0.84), LAYER_SOLID, true
	)


func _add_z_band_quad_prism(
	parent: Node3D, node_name: String,
	za: float, zb: float, x_w_a: float, x_e_a: float, x_w_b: float, x_e_b: float,
	y_bot: float, y_top: float, tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> void:
	if zb - za < 0.04 or x_e_a - x_w_a < 0.04 or x_e_b - x_w_b < 0.04:
		return
	var pts: Array[Vector3] = [
		Vector3(x_w_a, y_bot, za),
		Vector3(x_e_a, y_bot, za),
		Vector3(x_e_a, y_top, za),
		Vector3(x_w_a, y_top, za),
		Vector3(x_w_b, y_bot, zb),
		Vector3(x_e_b, y_bot, zb),
		Vector3(x_e_b, y_top, zb),
		Vector3(x_w_b, y_top, zb),
	]
	_build_convex_prism(parent, node_name, pts, tex_key, tile_m, tint, col_layer)


func _build_plaza_spandrel_meadow_fillers(parent: Node3D, meadow_tint: Color) -> void:
	# Canonical outward-facing Z-band spandrels filling corners outside radius 18.12m (safe chord sagitta!)
	var r_in: float = PLAZA_RADIUS + 0.12
	var y_top: float = MID_Y
	var y_bot: float = y_top - 0.50

	# East NE & SE corners (outside cobble approach |z| >= 5.56)
	var east_bands: Array = [
		["NE", -17.98, -5.56, 6],
		["SE",   5.56, 17.98, 6],
	]
	for eb_v: Variant in east_bands:
		var eb: Array = eb_v as Array
		var tag: String = str(eb[0])
		var z0: float = float(eb[1])
		var z1: float = float(eb[2])
		var segs: int = int(eb[3])
		var x_e: float = -285.84
		for si: int in range(segs):
			var za: float = lerpf(z0, z1, float(si) / float(segs))
			var zb: float = lerpf(z0, z1, float(si + 1) / float(segs))
			var xa_w: float = PLAZA_CENTER.x + sqrt(maxf(0.0, r_in * r_in - za * za))
			var xb_w: float = PLAZA_CENTER.x + sqrt(maxf(0.0, r_in * r_in - zb * zb))
			_add_z_band_quad_prism(
				parent, "D1_SpandrelMeadow_%s_%d_Deck" % [tag, si],
				za, zb, xa_w, x_e, xb_w, x_e,
				y_bot, y_top, "grass_terrace_wheat", 4.8, meadow_tint, LAYER_WALKABLE
			)

	# West NW & SW corners (between x = -322.06 and circle west edge)
	var west_segs: int = 12
	var x_w: float = -322.06
	for si: int in range(west_segs):
		var za: float = lerpf(-17.98, 17.98, float(si) / float(west_segs))
		var zb: float = lerpf(-17.98, 17.98, float(si + 1) / float(west_segs))
		var xa_e: float = PLAZA_CENTER.x - sqrt(maxf(0.0, r_in * r_in - za * za))
		var xb_e: float = PLAZA_CENTER.x - sqrt(maxf(0.0, r_in * r_in - zb * zb))
		if xa_e <= x_w + 0.06 or xb_e <= x_w + 0.06:
			continue
		_add_z_band_quad_prism(
			parent, "D1_SpandrelMeadow_W_%d_Deck" % si,
			za, zb, x_w, xa_e, x_w, xb_e,
			y_bot, y_top, "grass_terrace_wheat", 4.8, meadow_tint, LAYER_WALKABLE
		)


func _build_cobble_plaza_join_wedges(parent: Node3D, cobble_tint: Color) -> void:
	# Bridges the crescent between circular plaza edge and D1_CobbleApproach_Road (x = -285.80)
	# with zero chord overlap (outer wings >= 2.2m) + sunken threshold sub-slab (disjoint from Plaza rim & decks -> 0 ZF2!)
	_add_box_slab(
		parent, "D1_PlazaThreshold_SubSlab",
		-287.20, -285.89, -5.44, 5.44,
		8.57, 8.975,
		"r36_outskirts_cobble_road", 3.8, cobble_tint, LAYER_WALKABLE
	)
	var y_top: float = COBBLE_TOP_Y
	var y_bot: float = y_top - 0.50
	var x_e: float = -285.84
	var r_in: float = PLAZA_RADIUS + 0.12
	for band: Array in [[-5.48, -3.70, 0], [-3.70, -2.20, 1], [2.20, 3.70, 2], [3.70, 5.48, 3]]:
		var za: float = float(band[0])
		var zb: float = float(band[1])
		var bi: int = int(band[2])
		var xa_w: float = PLAZA_CENTER.x + sqrt(maxf(0.0, r_in * r_in - za * za))
		var xb_w: float = PLAZA_CENTER.x + sqrt(maxf(0.0, r_in * r_in - zb * zb))
		if xa_w >= x_e - 0.04 and xb_w >= x_e - 0.04:
			continue
		_add_z_band_quad_prism(
			parent, "D1_CobblePlazaJoin_%d_Deck" % bi,
			za, zb, xa_w, x_e, xb_w, x_e,
			y_bot, y_top, "r36_outskirts_cobble_road", 3.8, cobble_tint, LAYER_WALKABLE
		)


func _build_old_windmill_tower(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var m: Node3D = Node3D.new()
	m.name = "D1_AncientOldWindmill"
	m.position = pos
	m.rotation_degrees.y = yaw_deg
	parent.add_child(m)

	# Heavy mossy stone plinth & cylindrical tower base (top y=0.54, >= 0.09m clear of StoneJamb plinth cap y=0.63 -> 0 ZF2!)
	_mats.add_solid_cylinder(m, "MillPlinth", Vector3(0.0, -0.04, 0.0), 3.15, 0.58, "curb_stone", 12, 3.0, Color(0.90, 0.92, 0.87), LAYER_SOLID, true)
	_mats.add_solid_cylinder(m, "MillStoneTower", Vector3(0.0, 0.54, 0.0), 2.65, 4.50, "r36_ruins_carved_stone", 12, 3.4, Color(0.89, 0.91, 0.86), LAYER_SOLID, true)
	_mats.add_solid_cylinder(m, "MillCorbelRing", Vector3(0.0, 5.04, 0.0), 2.84, 0.42, "curb_stone", 12, 2.8, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)

	# Timber-framed upper millhouse
	_mats.add_solid_prop_box(m, "MillUpperLoft", Vector3(0.0, 7.18, 0.0), Vector3(4.50, 3.86, 4.50), Vector3.ZERO, "plaster_timber_cream", 3.2, Color(0.96, 0.94, 0.89), LAYER_SOLID, true)
	for cx_s: float in [-2.22, 2.22]:
		for cz_s: float in [-2.22, 2.22]:
			_mats.add_solid_prop_box(m, "MillTimberPost_%.0f_%.0f" % [cx_s * 10.0, cz_s * 10.0], Vector3(cx_s, 7.18, cz_s), Vector3(0.30, 3.94, 0.30), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)

	# Conical weathered slate turret roof
	var cr: int = m.get_child_count()
	R27Props3D.add_3d_conical_turret(m, _mats, "MillConicalRoof", Vector3(0.0, 9.15, 0.0), Vector3(1.36, 1.24, 1.36), 24.0, "roof_slate_blue", Color(0.88, 0.94, 0.98))
	for ci: int in range(cr, m.get_child_count()):
		_rename_prefix(m.get_child(ci), "Roof_")

	# Porch deck & authentic 3D arched doorway facing the plaza (+Z local)
	# Porch roof soffit at y=3.40 sits >= 0.06m above StoneArchTop max y=3.34 and >= 0.55m above arch bottom y=2.85 (0 ZF2!)
	_mats.add_solid_prop_box(m, "MillPorchSlab", Vector3(0.0, 0.14, 3.24), Vector3(3.10, 0.28, 1.48), Vector3.ZERO, "wood_planks_oak", 1.8, Color(0.94, 0.90, 0.84), LAYER_WALKABLE, true)
	for px: float in [-1.32, 1.32]:
		_mats.add_solid_prop_box(m, "MillPorchPost_%.1f" % px, Vector3(px, 1.84, 3.74), Vector3(0.24, 3.20, 0.24), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(m, "MillPorchRoof", Vector3(0.0, 3.40, 3.24), 3.40, 1.66, 0.72, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "timber_beam_dark", true)
	R30Kit.build_3d_static_door(m, _mats, "Mill3DDoor", Vector3(0.0, 0.31, 2.68), 1.86, 2.48, 0.0, "cottage", true)

	# Glowing leaded mill windows
	for wy_i: int in range(2):
		var wy: float = 2.65 if wy_i == 0 else 7.10
		var wx: float = 2.68 if wy_i == 0 else 2.28
		_mats.add_solid_prop_box(m, "MillWinE_%d" % wy_i, Vector3(wx, wy, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)
		_mats.add_solid_prop_box(m, "MillWinW_%d" % wy_i, Vector3(-wx, wy, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)

	# Warm exterior mill lantern light (range <= 14m, no shadow)
	var cl: int = m.get_child_count()
	R27Props3D.add_3d_lantern(m, _mats, "MillPorchLantern", Vector3(1.55, 2.45, 3.85), 0.44, 0.54, 1.55, true)
	for ci: int in range(cl, m.get_child_count()):
		_rename_prefix(m.get_child(ci), "Lantern_")
	var mol: OmniLight3D = OmniLight3D.new()
	mol.name = "OldMillLight"
	mol.position = Vector3(0.0, 3.25, 4.35)
	mol.light_color = Color("#FFD48E")
	mol.light_energy = 1.95
	mol.omni_range = 14.0
	mol.shadow_enabled = false
	m.add_child(mol)
	_register_light(mol, true, 0.08, 1.4)

	# Rotating 4-Blade Timber-and-Canvas Sails
	_windmill_rotor = Node3D.new()
	_windmill_rotor.name = "D1_OldWindmillRotor"
	_windmill_rotor.position = Vector3(0.0, 8.20, 2.75)
	_windmill_rotor.rotation_degrees.z = 22.0
	_windmill_rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.add_child(_windmill_rotor)
	_mats.mark_no_batch(_windmill_rotor)

	var hub: MeshInstance3D = MeshInstance3D.new()
	hub.name = "MillRotorHub"
	hub.mesh = _mats.make_box_mesh(Vector3(0.68, 0.68, 1.10), "timber_beam_dark", 1.4, Color.WHITE)
	_windmill_rotor.add_child(hub)

	for bi: int in range(4):
		var blade: Node3D = Node3D.new()
		blade.name = "OldMillBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_windmill_rotor.add_child(blade)
		var spar: MeshInstance3D = MeshInstance3D.new()
		spar.name = "BladeSpar"
		spar.mesh = _mats.make_box_mesh(Vector3(0.20, 3.75, 0.20), "timber_beam_dark", 2.0, Color.WHITE)
		spar.position = Vector3(0.0, 2.12, 0.18)
		blade.add_child(spar)
		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.name = "BladeSail"
		sail.mesh = _mats.make_box_mesh(Vector3(1.08, 2.95, 0.05), "sail_cloth_cream", 2.0, Color(0.98, 0.94, 0.85))
		sail.material_override = _mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(0.98, 0.94, 0.85), false, true)
		sail.position = Vector3(0.46, 2.34, 0.26)
		sail.rotation_degrees.y = 8.0
		blade.add_child(sail)

	_record_audit("d1_ancient_old_windmill", "landmark", pos, Vector3(6.4, 11.5, 6.8), pos.y, m)


func _build_wind_vein_and_siphon_pipes(parent: Node3D, base_pos: Vector3) -> void:
	var g: Node3D = Node3D.new()
	g.name = "D1_WindVeinSiphonComplex"
	g.position = base_pos
	parent.add_child(g)

	var cyan_mat: ShaderMaterial = _mats.get_world_mat(
		"window_warm_leaded", Vector2.ONE, Color(0.28, 1.38, 1.52),
		false, false, 1.95, Color(0.20, 0.94, 1.00)
	)
	_siphon_glow_nodes.append({"mat": cyan_mat, "phase": 0.4})

	# Central Illegal Federation Weathered Bronze Siphon Manifold Drum (at (-312, 9.028, +13))
	_mats.add_solid_prop_box(g, "SiphonPlinth", Vector3(0.0, 0.18, 0.0), Vector3(2.40, 0.40, 1.70), Vector3.ZERO, "curb_stone", 1.8, Color(0.84, 0.84, 0.82), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "SiphonBrassTank", Vector3(0.0, 0.38, 0.0), 0.72, 1.55, "stone_foundation", 12, 1.4, Color(0.68, 0.58, 0.40), LAYER_SOLID, true)
	for bi: int in range(3):
		var by: float = 0.52 + float(bi) * 0.58
		_mats.add_solid_cylinder(g, "SiphonIronBand_%d" % bi, Vector3(0.0, by, 0.0), 0.75, 0.11, "timber_beam_dark", 12, 1.2, Color(0.36, 0.38, 0.42), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "SiphonTankCap", Vector3(0.0, 1.93, 0.0), 0.78, 0.22, "timber_beam_dark", 12, 1.2, Color(0.40, 0.42, 0.45), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "SiphonBrassDome", Vector3(0.0, 2.15, 0.0), 0.56, 0.22, "stone_foundation", 10, 1.2, Color(0.62, 0.54, 0.38), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "SiphonGaugeValve", Vector3(0.84, 1.28, 0.0), 0.20, 0.16, "timber_beam_dark", 8, 0.8, Color(0.45, 0.47, 0.50), LAYER_SOLID, true)

	# Glowing cyan wind-vein crystal core inside manifold window
	var core_mi: MeshInstance3D = MeshInstance3D.new()
	core_mi.name = "SiphonWindVeinCore"
	core_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.46, 0.82, 0.46), 0.8, 0.8, cyan_mat)
	core_mi.position = Vector3(0.0, 1.22, 0.56)
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(core_mi)
	_mats.mark_no_batch(core_mi)

	# Snaking Weathered Bronze Pipes + Glowing Cyan Conduit Trench along southern plaza edge (clear of central SiphonPlinth)
	var conduit_nodes: Array = [
		[Vector3(-3.8, 0.0, -2.2), -24.0, 4.4],
		[Vector3( 3.8, 0.0,  2.2),  22.0, 4.6],
		[Vector3( 8.8, 0.0,  3.2),   8.0, 4.8],
		[Vector3(13.8, 0.0,  2.4), -12.0, 4.6],
	]
	for ci: int in range(conduit_nodes.size()):
		var ca: Array = conduit_nodes[ci] as Array
		var cp: Vector3 = ca[0] as Vector3
		var cyaw: float = float(ca[1])
		var clen: float = float(ca[2])
		var world_x: float = base_pos.x + cp.x
		var world_z: float = base_pos.z + cp.z
		var local_y: float = sample_ground_y(world_x, world_z) - base_pos.y
		if not is_finite(local_y):
			local_y = 0.0

		# Stone wind-vein channel trough + cyan glowing crystal vein
		_mats.add_solid_prop_box(
			g, "WindVeinTrough_%d" % ci,
			Vector3(cp.x, local_y + 0.10, cp.z), Vector3(clen, 0.24, 0.72),
			Vector3(0.0, cyaw, 0.0), "r36_ruins_carved_stone", 2.0, Color(0.86, 0.90, 0.88), LAYER_SOLID, true
		)
		var vein_mi: MeshInstance3D = MeshInstance3D.new()
		vein_mi.name = "WindVeinCyanBeam_%d" % ci
		vein_mi.mesh = _mats._build_uv_box_mesh(Vector3(clen - 0.16, 0.12, 0.28), 1.0, 1.0, cyan_mat)
		vein_mi.position = Vector3(cp.x, local_y + 0.26, cp.z)
		vein_mi.rotation_degrees = Vector3(0.0, cyaw, 0.0)
		vein_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(vein_mi)
		_mats.mark_no_batch(vein_mi)

		# Elevated Federation weathered antique-bronze siphon pipe clamped onto channel
		_mats.add_solid_prop_box(
			g, "FederationBrassPipe_%d" % ci,
			Vector3(cp.x, local_y + 0.56, cp.z + 0.22), Vector3(clen, 0.24, 0.24),
			Vector3(0.0, cyaw, 0.0), "stone_foundation", 1.2, Color(0.64, 0.55, 0.38), LAYER_SOLID, true
		)
		_mats.add_solid_prop_box(
			g, "PipeClamp_%d" % ci,
			Vector3(cp.x, local_y + 0.40, cp.z + 0.18), Vector3(0.32, 0.62, 0.44),
			Vector3(0.0, cyaw, 0.0), "timber_beam_dark", 1.0, Color(0.36, 0.38, 0.42), LAYER_SOLID, true
		)

	_record_audit("d1_wind_vein_siphon_complex", "landmark", base_pos, Vector3(2.4, 2.1, 1.7), base_pos.y, g)


func _build_orph_organ_relief_stele(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = "D1_OrphOrganReliefStele"
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var cyan_rune_mat: ShaderMaterial = _mats.get_world_mat(
		"window_warm_leaded", Vector2.ONE, Color(0.32, 1.34, 1.48),
		false, false, 1.80, Color(0.24, 0.92, 1.00)
	)
	_siphon_glow_nodes.append({"mat": cyan_rune_mat, "phase": 1.7})

	# Stepped carved mossy stone plinth & backing slab (LAYER_SOLID, >= 0.03m clear of flanking pillars!)
	_mats.add_solid_prop_box(g, "StelePlinth", Vector3(0.0, 0.24, 0.0), Vector3(3.60, 0.52, 1.55), Vector3.ZERO, "curb_stone", 2.2, Color(0.88, 0.91, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "SteleBackWall", Vector3(0.0, 2.02, -0.26), Vector3(2.34, 3.10, 0.48), Vector3.ZERO, "r36_ruins_carved_stone", 2.6, Color(0.85, 0.88, 0.84), LAYER_SOLID, true)

	# Flanking mossy arch pillars + arch lintel
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "L" if sgn < 0.0 else "R"
		_mats.add_solid_prop_box(g, "ArchPillar_%s" % tag, Vector3(sgn * 1.44, 2.05, 0.10), Vector3(0.46, 3.14, 0.58), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.84, 0.89, 0.82), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "ArchLintel", Vector3(0.0, 3.82, 0.06), Vector3(3.52, 0.48, 0.72), Vector3.ZERO, "curb_stone", 2.4, Color(0.88, 0.90, 0.85), LAYER_SOLID, true)

	# 5 Vertical Fluted Stone & Weathered Bronze Organ Pipes in Stele Niche
	var pipe_heights: Array[float] = [2.05, 2.50, 2.95, 2.50, 2.05]
	for pi: int in range(5):
		var px: float = lerpf(-0.92, 0.92, float(pi) / 4.0)
		var ph: float = pipe_heights[pi]
		_mats.add_solid_cylinder(
			g, "OrganPipe_%d" % pi,
			Vector3(px, 0.48, 0.14), 0.17, ph,
			"plaster_warm_ochre", 8, 1.4, Color(0.92, 0.82, 0.54), LAYER_SOLID, true
		)
		var rune_ring: MeshInstance3D = MeshInstance3D.new()
		rune_ring.name = "OrganPipeRune_%d" % pi
		rune_ring.mesh = _mats._build_uv_box_mesh(Vector3(0.36, 0.09, 0.36), 0.6, 0.6, cyan_rune_mat)
		rune_ring.position = Vector3(px, 0.48 + ph * 0.62, 0.14)
		rune_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(rune_ring)
		_mats.mark_no_batch(rune_ring)

	# Glowing Cyan Rune Trim + Carved "Orph-..." Inscription Plaque
	var rune_bar: MeshInstance3D = MeshInstance3D.new()
	rune_bar.name = "SteleRuneTrim"
	rune_bar.mesh = _mats._build_uv_box_mesh(Vector3(2.40, 0.10, 0.12), 1.0, 1.0, cyan_rune_mat)
	rune_bar.position = Vector3(0.0, 0.56, 0.48)
	rune_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(rune_bar)
	_mats.mark_no_batch(rune_bar)

	var plaque_lbl: Label3D = Label3D.new()
	plaque_lbl.name = "OrphInscriptionLabel"
	plaque_lbl.text = "Orph-..."
	plaque_lbl.font_size = 34
	plaque_lbl.pixel_size = 0.011
	plaque_lbl.modulate = Color("#7AF2FF")
	plaque_lbl.outline_modulate = Color("#0D2636")
	plaque_lbl.outline_size = 8
	plaque_lbl.position = Vector3(0.0, 3.74, 0.45)
	plaque_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(plaque_lbl)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = "OrphSteleCyanLight"
	ol.position = Vector3(0.0, 2.25, 1.15)
	ol.light_color = Color("#5AE8FF")
	ol.light_energy = 1.65
	ol.omni_range = 10.5
	ol.shadow_enabled = false
	g.add_child(ol)
	_register_light(ol, true, 0.09, 2.1)

	_record_audit("d1_orph_organ_relief_stele", "landmark", pos, Vector3(3.6, 4.0, 1.6), pos.y, g)


func _add_ruined_stone_column(parent: Node3D, cname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "ColPlinth", Vector3(0.0, -0.02, 0.0), 0.72, 0.46, "curb_stone", 8, 1.8, Color(0.88, 0.89, 0.84), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "ColShaft", Vector3(0.0, 0.44, 0.0), 0.48, 2.10, "r36_ruins_carved_stone", 8, 2.0, Color(0.86, 0.88, 0.82), LAYER_SOLID, true)
	_distant_detail_nodes.append(g)
	_record_audit(cname.to_lower(), "prop", pos, Vector3(1.5, 2.6, 1.5), pos.y, g)


func _add_mossy_ruin_wall(parent: Node3D, wname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = wname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "WallBase", Vector3(0.0, 0.65, 0.0), Vector3(6.80, 1.36, 0.82), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, Color(0.85, 0.89, 0.82), LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(g, "WallCrestA", Vector3(-1.80, 1.54, 0.0), Vector3(2.20, 0.44, 0.76), Vector3.ZERO, "curb_stone", 2.0, Color(0.88, 0.90, 0.84), LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(g, "WallCrestB", Vector3( 1.95, 1.62, 0.0), Vector3(1.85, 0.58, 0.76), Vector3.ZERO, "curb_stone", 2.0, Color(0.88, 0.90, 0.84), LAYER_SOLID | LAYER_GUARDRAIL, true)
	_distant_detail_nodes.append(g)
	_record_audit(wname.to_lower(), "prop", pos, Vector3(6.8, 1.9, 0.9), pos.y, g)


# ---------------------------------------------------------------------------
# Module 2: East & West 8 Chests, 2 Campfires, 2 Waystones
# ---------------------------------------------------------------------------
func _build_module2_ch1_interactive_rpg_content() -> void:
	var g: Node3D = _make_group("Module2_Ch1InteractiveContent")
	_mod2_group = g

	# 1. 8 Grounded 3D Flip-Lid Treasure Chests
	var chest_specs: Array[Dictionary] = [
		{
			"id": "r40_east_chest_01", "name_zh": "东境商道补给箱",
			"pos": Vector3(132.0, MID_Y, -14.5), "yaw": -25.0,
			"gold": 300, "item_id": "item_hi_potion", "item_name": "高效回复药水",
		},
		{
			"id": "r40_east_chest_02", "name_zh": "东境驿坡秘宝箱",
			"pos": Vector3(166.0, MID_Y, 16.0), "yaw": 155.0,
			"gold": 340, "item_id": "item_wind_tonic", "item_name": "疾风舒缓药剂",
		},
		{
			"id": "r40_east_chest_03", "name_zh": "果园北篱珍藏箱",
			"pos": Vector3(198.0, MID_Y, -18.0), "yaw": -15.0,
			"gold": 380, "item_id": "item_mat_wind_crystal", "item_name": "风鸣原石",
		},
		{
			"id": "r40_east_chest_04", "name_zh": "东关战备铁箱",
			"pos": Vector3(224.0, MID_Y, 15.0), "yaw": 140.0,
			"gold": 460, "item_id": "item_hi_potion", "item_name": "高效回复药水",
		},
		{
			"id": "r40_west_chest_01", "name_zh": "林道伐木补给箱",
			"pos": Vector3(-134.0, MID_Y, 15.5), "yaw": 165.0,
			"gold": 320, "item_id": "item_mat_star_mint", "item_name": "星辉薄荷草",
		},
		{
			"id": "r40_west_chest_02", "name_zh": "林亭青苔秘宝箱",
			"pos": Vector3(-188.0, MID_Y, -16.5), "yaw": 25.0,
			"gold": 380, "item_id": "item_wind_tonic", "item_name": "疾风舒缓药剂",
		},
		{
			"id": "r40_west_chest_03", "name_zh": "磨坊前坪遗物箱",
			"pos": Vector3(-268.0, MID_Y, 19.5), "yaw": 150.0,
			"gold": 450, "item_id": "item_mat_sky_amber", "item_name": "天穹琥珀矿",
		},
		{
			"id": "r40_west_chest_04", "name_zh": "汲风管旁封印宝箱",
			"pos": Vector3(-318.0, MID_Y, 17.5), "yaw": 120.0,
			"gold": 620, "item_id": "item_hi_potion", "item_name": "高效回复药水",
		},
	]
	_build_ch1_chests(g, chest_specs)

	# 2. 2 Cozy Field Campfire Rest Points
	_build_field_campfire(g, "R40_EastCampfire", Vector3(172.0, MID_Y, 10.5), 0.4)
	_build_field_campfire(g, "R40_WestCampfire", Vector3(-252.0, MID_Y, 11.0), 1.6)

	# 3. 2 Waystone Fast-Travel Monoliths
	_build_waystone_monolith(g, "R40_Waystone_EastGate", Vector3(172.0, MID_Y, -9.5), 0.0, 0.5)
	_build_waystone_monolith(g, "R40_Waystone_WestMill", Vector3(-248.0, MID_Y, -9.5), 0.0, 1.9)


func _build_ch1_chests(parent: Node3D, specs: Array[Dictionary]) -> void:
	var gold_pile_mat: ShaderMaterial = _mats.get_world_mat(
		"plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.12, 0.34),
		false, false, 1.45, Color(1.0, 0.84, 0.22)
	)
	var wind_gem_mat: ShaderMaterial = _mats.get_world_mat(
		"plaster_warm_ochre", Vector2.ONE, Color(0.28, 1.28, 1.38),
		false, false, 1.75, Color(0.22, 0.96, 1.00)
	)
	var sparkle_mat: ShaderMaterial = _mats.get_world_mat(
		"plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.28, 0.55),
		false, false, 1.90, Color(1.0, 0.92, 0.45)
	)

	for si: int in range(specs.size()):
		var sp: Dictionary = specs[si]
		var cid: String = str(sp["id"])
		var cname: String = str(sp["name_zh"])
		var cpos: Vector3 = sp["pos"] as Vector3

		var root: Node3D = Node3D.new()
		root.name = cid
		root.position = cpos
		root.rotation_degrees.y = float(sp["yaw"])
		parent.add_child(root)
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
			["WindGem", Vector3(0.0, 0.54, 0.02), Vector3(0.12, 0.12, 0.12), Vector3(22.0, 35.0, 14.0), true],
		]:
			var g_mi: MeshInstance3D = MeshInstance3D.new()
			g_mi.name = str(gp_spec[0])
			g_mi.mesh = _mats._build_uv_box_mesh(gp_spec[2] as Vector3, 0.5, 0.5, wind_gem_mat if bool(gp_spec[4]) else gold_pile_mat)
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
			"glow_light": null,
			"glow_node": null,
		}
		_chests.append(entry)
		_chest_by_id[cid] = entry
		_chest_anim_entries.append({
			"id": cid,
			"lid_pivot": lid_piv,
			"light": null,
			"gem": gem_mi,
			"gold_interior": gold_int,
			"sparkles": sparkles,
			"cur_deg": 0.0,
			"target_deg": 0.0,
			"opened": false,
			"phase": float(si + 1) * 0.65,
		})
		_record_audit("treasure_" + cid, "prop", cpos, Vector3(1.0, 0.62, 0.66), cpos.y, root)


func _build_field_campfire(parent: Node3D, cname: String, pos: Vector3, phase: float) -> void:
	var cf: Node3D = Node3D.new()
	cf.name = cname
	cf.position = pos
	parent.add_child(cf)

	for si: int in range(8):
		var ang: float = float(si) * TAU / 8.0
		var sp: Vector3 = Vector3(cos(ang) * 0.82, 0.16, sin(ang) * 0.82)
		_mats.add_solid_prop_box(
			cf, "CampStone_%d" % si, sp, Vector3(0.40, 0.34, 0.34),
			Vector3(0.0, -rad_to_deg(ang), 0.0), "r36_ruins_carved_stone", 1.4,
			Color(0.86, 0.84, 0.78), LAYER_SOLID, true
		)

	for li: int in range(3):
		var la: float = float(li) * 60.0 + 18.0
		_mats.add_solid_prop_box(
			cf, "CampLog_%d" % li, Vector3(0.0, 0.16 + float(li) * 0.055, 0.0),
			Vector3(1.02, 0.18, 0.18), Vector3(8.0, la, 0.0), "timber_beam_dark", 1.2,
			Color(0.56, 0.42, 0.34), LAYER_SOLID, true
		)

	var ember_mat: ShaderMaterial = _mats.get_world_mat(
		"r36_ruins_carved_stone", Vector2.ONE, Color(1.00, 0.38, 0.08),
		false, false, 1.85, Color(0.95, 0.34, 0.05)
	)
	var emb_mi: MeshInstance3D = MeshInstance3D.new()
	emb_mi.name = "CampfireEmberGlow"
	emb_mi.mesh = _build_disc_mesh(0.48, 0.10, 8, ember_mat)
	emb_mi.position = Vector3(0.0, 0.12, 0.0)
	emb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emb_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(emb_mi)
	_mats.mark_no_batch(emb_mi)

	var outer_flame_mat: StandardMaterial3D = _make_flame_mat(
		Color(1.0, 0.45, 0.08, 0.90),
		Color(1.0, 0.42, 0.06),
		2.0
	)
	var fl_outer: MeshInstance3D = MeshInstance3D.new()
	fl_outer.name = "CampfireFlameOuter"
	fl_outer.mesh = _build_flame_cone_mesh(0.32, 0.88, outer_flame_mat)
	fl_outer.position = Vector3(0.0, 0.18, 0.0)
	fl_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl_outer.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(fl_outer)
	_mats.mark_no_batch(fl_outer)
	_flame_plumes.append({"node": fl_outer, "phase": phase})

	var inner_flame_mat: StandardMaterial3D = _make_flame_mat(
		Color(1.0, 0.80, 0.22, 0.95),
		Color(1.0, 0.80, 0.22),
		2.4
	)
	var fl_inner: MeshInstance3D = MeshInstance3D.new()
	fl_inner.name = "CampfireFlameInner"
	fl_inner.mesh = _build_flame_cone_mesh(0.19, 0.62, inner_flame_mat)
	fl_inner.position = Vector3(0.0, 0.20, 0.0)
	fl_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl_inner.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(fl_inner)
	_mats.mark_no_batch(fl_inner)
	_flame_plumes.append({"node": fl_inner, "phase": phase + 1.15})

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = "CampfireWarmLight"
	ol.position = Vector3(0.0, 1.20, 0.0)
	ol.light_color = Color("#FFA44C")
	ol.light_energy = 2.35
	ol.omni_range = 13.5
	ol.omni_attenuation = 1.20
	ol.shadow_enabled = false
	cf.add_child(ol)
	_register_light(ol, true, 0.14, phase)

	# 2 cozy timber sit-log benches flanking fire pit (kept within <= 2.2m radius)
	_mats.add_solid_prop_box(cf, "SitLog_E", Vector3(1.95, 0.24, 0.0), Vector3(0.44, 0.48, 1.75), Vector3(0.0, 8.0, 0.0), "wood_oak_furniture", 1.5, Color(0.88, 0.78, 0.66), LAYER_SOLID, true)
	_mats.add_solid_prop_box(cf, "SitLog_S", Vector3(-0.10, 0.24, 2.00), Vector3(1.75, 0.48, 0.44), Vector3(0.0, -8.0, 0.0), "wood_oak_furniture", 1.5, Color(0.88, 0.78, 0.66), LAYER_SOLID, true)

	# Central solid pit collider
	var pit_body: StaticBody3D = StaticBody3D.new()
	pit_body.name = cname + "_PitCol"
	pit_body.collision_layer = LAYER_SOLID
	pit_body.collision_mask = 0
	var pit_cs: CollisionShape3D = CollisionShape3D.new()
	var pit_cy: CylinderShape3D = CylinderShape3D.new()
	pit_cy.radius = 0.74
	pit_cy.height = 0.62
	pit_cs.shape = pit_cy
	pit_cs.position = Vector3(0.0, 0.31, 0.0)
	pit_body.add_child(pit_cs)
	cf.add_child(pit_body)

	_record_audit(cname.to_lower(), "prop", pos, Vector3(4.5, 1.2, 4.5), pos.y, cf)


func _build_waystone_monolith(
	parent: Node3D, wname: String, pos: Vector3, yaw_deg: float, phase: float
) -> void:
	var ws: Node3D = Node3D.new()
	ws.name = wname
	ws.position = pos
	ws.rotation_degrees.y = yaw_deg
	parent.add_child(ws)

	_mats.add_solid_prop_box(ws, "WaystonePlinth", Vector3(0.0, 0.21, 0.0), Vector3(1.10, 0.44, 1.10), Vector3.ZERO, "curb_stone", 1.8, Color(0.95, 0.94, 0.90), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ws, "WaystoneShaft", Vector3(0.0, 1.48, 0.0), Vector3(0.68, 2.15, 0.54), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.91, 0.93, 0.95), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ws, "WaystoneGoldTrim", Vector3(0.0, 2.38, 0.0), Vector3(0.76, 0.16, 0.62), Vector3.ZERO, "plaster_warm_ochre", 1.2, Color(1.22, 1.02, 0.48), LAYER_SOLID, true)

	var crystal_mat: ShaderMaterial = _mats.get_world_mat(
		"window_warm_leaded", Vector2.ONE, Color(0.40, 1.38, 1.60),
		false, false, 2.10, Color(0.32, 0.90, 1.00)
	)
	var cry_mi: MeshInstance3D = MeshInstance3D.new()
	cry_mi.name = "WaystoneCrystal"
	cry_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.34, 0.52, 0.34), 0.7, 0.7, crystal_mat)
	cry_mi.position = Vector3(0.0, 2.94, 0.0)
	cry_mi.rotation_degrees = Vector3(22.0, 45.0, 22.0)
	cry_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cry_mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ws.add_child(cry_mi)
	_mats.mark_no_batch(cry_mi)
	_waystone_crystals.append({"node": cry_mi, "base_y": 2.94, "phase": phase})

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = "WaystoneSkyLight"
	ol.position = Vector3(0.0, 3.05, 0.0)
	ol.light_color = Color("#6BE8FF")
	ol.light_energy = 1.65
	ol.omni_range = 10.5
	ol.shadow_enabled = false
	ws.add_child(ol)
	_register_light(ol, true, 0.09, phase)

	_record_audit(wname.to_lower(), "prop", pos, Vector3(1.15, 3.4, 1.15), pos.y, ws)


func _register_ch1_anchors_and_gather_specs() -> void:
	_interact_anchors = [
		{
			"id": "r40_orph_organ_relief",
			"kind": "summit_lore",
			"name": "古磨坊残雕「Orph-...」五管风琴石碑",
			"zone_zh": "D1 西境古磨坊风脉遗迹",
			"pos": Vector3(-284.0, MID_Y, -13.5),
			"radius": 3.4,
			"label": "[E] 调查古磨坊残雕「Orph-...」五管风琴石碑",
			"prompt": "[E] 调查古磨坊残雕「Orph-...」五管风琴石碑",
			"line": "青苔石拱下镌刻着半截古代铭文「Orph-...」，五根石铜音管正随着风脉流淌低鸣——与广场南侧被联邦非法架设的黄铜汲风管产生着微弱而警觉的共振。",
		},
		{
			"id": "r40_east_campfire",
			"kind": "camp_rest",
			"name": "东境商道营地篝火",
			"zone_zh": "东境商旅王道",
			"pos": Vector3(172.0, MID_Y, 10.5),
			"radius": 3.2,
			"label": "[E] 东境商道营地篝火 · 免费休整与宿营升级",
			"prompt": "[E] 东境商道营地篝火 · 免费休整与宿营升级",
			"line": "东境商道旁的篝火驱散了长途跋涉的疲倦——全队生命、状态与灵韵已完全恢复！",
		},
		{
			"id": "r40_west_campfire",
			"kind": "camp_rest",
			"name": "古磨坊营地篝火",
			"zone_zh": "D1 西境古磨坊风脉遗迹",
			"pos": Vector3(-252.0, MID_Y, 11.0),
			"radius": 3.2,
			"label": "[E] 古磨坊营地篝火 · 免费休整与宿营升级",
			"prompt": "[E] 古磨坊营地篝火 · 免费休整与宿营升级",
			"line": "古磨坊外林营地的暖橙篝火跃动着松香——全队生命、状态与灵韵已完全恢复！",
		},
		{
			"id": "waystone_east_gate",
			"kind": "waystone",
			"waystone_id": "waystone_east_gate",
			"name": "东境传世路碑",
			"zone_zh": "东境商旅王道",
			"pos": Vector3(172.0, MID_Y, -9.5),
			"radius": 3.2,
			"label": "[E] 东境传世路碑 · 快速传送",
			"prompt": "[E] 东境传世路碑 · 快速传送",
			"line": "东境商道传世路碑泛起澄蓝微光，已接入晨风风脉快速传送网络。",
		},
		{
			"id": "waystone_west_mill",
			"kind": "waystone",
			"waystone_id": "waystone_west_mill",
			"name": "古磨坊传世路碑",
			"zone_zh": "D1 西境古磨坊风脉遗迹",
			"pos": Vector3(-248.0, MID_Y, -9.5),
			"radius": 3.2,
			"label": "[E] 古磨坊传世路碑 · 快速传送",
			"prompt": "[E] 古磨坊传世路碑 · 快速传送",
			"line": "古磨坊风脉遗迹路碑共鸣清响，已接入晨风风脉快速传送网络。",
		},
	]

	_extra_gather_specs = [
		# East Royal Trade Road (3 ore/crop)
		{
			"id": "gather_r40_east_ore_01",
			"kind": "ore",
			"pos": Vector3(142.0, MID_Y, 15.0),
			"item_id": "item_mat_iron_ore",
			"item_name_zh": "晨风精铁矿",
			"name_zh": "东道精铁矿脉",
			"qty_min": 2,
			"qty_max": 3,
		},
		{
			"id": "gather_r40_east_crop_01",
			"kind": "crop",
			"pos": Vector3(158.0, MID_Y, -24.5),
			"item_id": "item_mat_sun_wheat",
			"item_name_zh": "黄金晨麦穗",
			"name_zh": "东道野麦簇",
			"qty_min": 2,
			"qty_max": 3,
		},
		{
			"id": "gather_r40_east_ore_02",
			"kind": "ore",
			"pos": Vector3(216.0, MID_Y, -14.5),
			"item_id": "item_mat_wind_crystal",
			"item_name_zh": "风鸣原石",
			"name_zh": "东关风鸣晶簇",
			"qty_min": 1,
			"qty_max": 3,
		},
		# West Old Windmill Clearing (3 herb/ore)
		{
			"id": "gather_r40_mill_herb_01",
			"kind": "herb",
			"pos": Vector3(-266.0, MID_Y, -18.0),
			"item_id": "item_mat_star_mint",
			"item_name_zh": "星辉薄荷草",
			"name_zh": "古磨坊星辉薄荷簇",
			"qty_min": 2,
			"qty_max": 3,
		},
		{
			"id": "gather_r40_mill_ore_01",
			"kind": "ore",
			"pos": Vector3(-296.0, MID_Y, 24.5),
			"item_id": "item_mat_wind_crystal",
			"item_name_zh": "风鸣原石",
			"name_zh": "风脉外环风鸣晶簇",
			"qty_min": 1,
			"qty_max": 3,
		},
		{
			"id": "gather_r40_mill_herb_02",
			"kind": "herb",
			"pos": Vector3(-326.0, MID_Y, 5.0),
			"item_id": "item_mat_wind_herb",
			"item_name_zh": "风铃香草",
			"name_zh": "古磨坊风铃香草丛",
			"qty_min": 2,
			"qty_max": 3,
		},
	]


# ---------------------------------------------------------------------------
# Internal Helpers (Zero Z-Fighting & Full Collision)
# ---------------------------------------------------------------------------
func _make_group(gname: String) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = gname
	_ch1_root.add_child(g)
	return g


func _register_light(ol: OmniLight3D, flickers: bool = false, amp: float = 0.08, phase: float = 0.0) -> void:
	_all_lights.append(ol)
	if flickers:
		_flicker_lights.append({"light": ol, "base_energy": ol.light_energy, "amp": amp, "phase": phase})


func _record_audit(id_str: String, cat_str: String, pos: Vector3, size_v: Vector3, floor_y: float, node_ref: Node = null) -> void:
	_audit_items.append({
		"id": id_str,
		"category": cat_str,
		"kind": cat_str,
		"pos": pos,
		"size": size_v,
		"floor_y": floor_y,
		"node": node_ref,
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
		gl.light_energy = 3.10
		gl.omni_range = 6.5


func _add_box_slab(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tex_key: String, tile_m: float = 4.2, tint: Color = Color.WHITE, col_layer: int = LAYER_WALKABLE
) -> MeshInstance3D:
	var w: float = absf(x1 - x0)
	var d: float = absf(z1 - z0)
	var h: float = absf(y_top - y_bot)
	var ctr: Vector3 = Vector3((x0 + x1) * 0.5, (y_bot + y_top) * 0.5, (z0 + z1) * 0.5)
	return _mats.add_solid_prop_box(parent, node_name, ctr, Vector3(w, h, d), Vector3.ZERO, tex_key, tile_m, tint, col_layer, true)


func _add_grass_cliff_box(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	grass_tint: Color
) -> void:
	var cap_bot: float = y_top - 0.50
	_add_box_slab(parent, node_name + "_Deck", x0, x1, z0, z1, cap_bot, y_top, "grass_terrace_wheat", 4.8, grass_tint, LAYER_WALKABLE)
	if cap_bot - y_bot > 0.30:
		_add_box_slab(
			parent, node_name + "_CliffUnder",
			minf(x0, x1) + 0.04, maxf(x0, x1) - 0.04,
			minf(z0, z1) + 0.04, maxf(z0, z1) - 0.04,
			y_bot, cap_bot - 0.04,
			"r36_outskirts_cliff_rock", 5.0, Color(0.86, 0.88, 0.85), LAYER_SOLID
		)


func _add_road_cliff_box(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tex_key: String, tile_m: float = 3.8, tint: Color = Color.WHITE
) -> void:
	var cap_bot: float = y_top - 0.50
	_add_box_slab(parent, node_name + "_Deck", x0, x1, z0, z1, cap_bot, y_top, tex_key, tile_m, tint, LAYER_WALKABLE)
	if cap_bot - y_bot > 0.30:
		_add_box_slab(
			parent, node_name + "_CliffUnder",
			minf(x0, x1) + 0.04, maxf(x0, x1) - 0.04,
			minf(z0, z1) + 0.04, maxf(z0, z1) - 0.04,
			y_bot, cap_bot - 0.04,
			"r36_outskirts_cliff_rock", 5.0, Color(0.85, 0.87, 0.84), LAYER_SOLID
		)


func _build_convex_prism(
	parent: Node3D, node_name: String, pts: Array[Vector3],
	tex_key: String, tile_m: float, tint: Color, col_layer: int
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
	_mats._register_mesh_for_batch(mi, true)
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
		_mats._register_collider_for_batch(sb, true)
	return mi


func _add_road_lantern_post(
	parent: Node3D, lname: String, pos: Vector3, yaw_deg: float,
	add_light: bool, energy: float = 1.45, range_m: float = 13.5, phase: float = 0.0
) -> void:
	var g: Node3D = Node3D.new()
	g.name = lname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "LampBase", Vector3(0.0, -0.02, 0.0), 0.34, 0.34, "curb_stone", 8, 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LampPost", Vector3(0.0, 0.30, 0.0), 0.10, 2.52, "timber_beam_dark", 6, 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "LampArm", Vector3(0.0, 2.78, 0.24), Vector3(0.10, 0.10, 0.56), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, 0, true)
	var cl: int = g.get_child_count()
	R27Props3D.add_3d_lantern(g, _mats, "LampHead", Vector3(0.0, 2.40, 0.44), 0.36, 0.44, 1.40, true)
	for ci: int in range(cl, g.get_child_count()):
		_rename_prefix(g.get_child(ci), "Lantern_")
	if add_light:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "LampLight"
		ol.position = Vector3(0.0, 2.42, 0.44)
		ol.light_color = Color("#FFD48C")
		ol.light_energy = energy
		ol.omni_range = range_m
		ol.omni_attenuation = 1.2
		ol.shadow_enabled = false
		g.add_child(ol)
		_register_light(ol, true, 0.07, phase)
	_record_audit(lname.to_lower(), "prop", pos, Vector3(0.7, 2.9, 0.8), pos.y, g)


func _add_split_rail_fence_plain(
	parent: Node3D, prefix: String, p0: Vector3, p1: Vector3,
	skip_start_post: bool = false, skip_end_post: bool = false
) -> void:
	var delta: Vector3 = p1 - p0
	var length: float = Vector2(delta.x, delta.z).length()
	if length < 0.4:
		return
	var yaw: float = rad_to_deg(atan2(-delta.z, delta.x))
	var n_posts: int = maxi(2, int(ceil(length / 3.4)) + 1)
	for pi: int in range(n_posts):
		if pi == 0 and skip_start_post:
			continue
		if pi == n_posts - 1 and skip_end_post:
			continue
		var pp: Vector3 = p0.lerp(p1, float(pi) / float(n_posts - 1))
		_mats.add_solid_prop_box(parent, "%s_Post_%d" % [prefix, pi], Vector3(pp.x, pp.y + 0.50, pp.z), Vector3(0.20, 1.06, 0.20), Vector3(0.0, yaw, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
	for si: int in range(n_posts - 1):
		var pa: Vector3 = p0.lerp(p1, float(si) / float(n_posts - 1))
		var pb: Vector3 = p0.lerp(p1, float(si + 1) / float(n_posts - 1))
		var smid: Vector3 = (pa + pb) * 0.5
		var slen: float = Vector2(pb.x - pa.x, pb.z - pa.z).length()
		var rail_len: float = maxf(0.18, slen - 0.26)
		for ry_off: float in [0.46, 0.88]:
			_mats.add_solid_prop_box(parent, "%s_Rail_%d_%d" % [prefix, si, int(ry_off * 100.0)], Vector3(smid.x, smid.y + ry_off, smid.z), Vector3(rail_len, 0.14, 0.14), Vector3(0.0, yaw, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), LAYER_SOLID | LAYER_GUARDRAIL, true)


func _add_split_rail_guard_line(
	parent: Node3D, prefix: String, p0: Vector3, p1: Vector3,
	skip_start_post: bool = false, skip_end_post: bool = false
) -> void:
	_add_split_rail_fence_plain(parent, prefix, p0, p1, skip_start_post, skip_end_post)
	var delta: Vector3 = p1 - p0
	var length: float = Vector2(delta.x, delta.z).length()
	if length < 0.4:
		return
	var yaw: float = rad_to_deg(atan2(-delta.z, delta.x))
	var mid: Vector3 = (p0 + p1) * 0.5
	_mats.add_world_collider_box(parent, prefix + "_Guard22", Vector3(mid.x, mid.y + 1.10, mid.z), Vector3(length, 2.20, 0.38), yaw, LAYER_GUARDRAIL, true)


func _spawn_ch1_tree(
	parent: Node3D, kind: String, pos: Vector3, scale_f: float, yaw_deg: float, tint: Color = Color(0.94, 1.00, 0.91)
) -> void:
	var tname: String = "R40Ch1Tree_%d_%s" % [_tree_count, kind]
	_tree_count += 1
	var tnode: Node3D = null
	if kind == "oak":
		tnode = R28Trees.add_3d_oak_organic(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	elif kind == "pine_c":
		tnode = R28Trees.add_3d_pine_cluster(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	elif kind == "cypress":
		tnode = R28Trees.add_3d_cypress(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	else:
		tnode = R28Trees.add_3d_pine_tall(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	if tnode != null:
		_upgrade_foliage_to_r29_low_sway(tnode)
	_record_audit("tree_" + tname.to_lower(), "prop", pos, Vector3(1.6, 5.2, 1.6), pos.y, tnode)


func _upgrade_foliage_to_r29_low_sway(root: Node) -> void:
	if root == null:
		return
	var st: Array[Node] = [root]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		for ch: Node in cur.get_children():
			st.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mi.visibility_range_end = 0.0
			mi.visibility_range_end_margin = 0.0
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
							_foliage_mat_cache[rid_k] = dup
						mi.set_surface_override_material(si, _foliage_mat_cache[rid_k] as Material)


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


func _make_flame_mat(albedo: Color, emission_col: Color, emission_energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.albedo_color = albedo
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = emission_energy
	return mat


func _build_flame_cone_mesh(radius: float, height: float, mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 8
	var mid_r: float = radius * 0.56
	var mid_y: float = height * 0.48
	var tip: Vector3 = Vector3(0.0, height, 0.0)
	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var r0_jit: float = 1.0 + 0.14 * sin(float(i) * 2.1)
		var r1_jit: float = 1.0 + 0.14 * sin(float(i + 1) * 2.1)
		var b0: Vector3 = Vector3(cos(a0) * radius * r0_jit, 0.0, sin(a0) * radius * r0_jit)
		var b1: Vector3 = Vector3(cos(a1) * radius * r1_jit, 0.0, sin(a1) * radius * r1_jit)
		var m0: Vector3 = Vector3(cos(a0 + 0.14) * mid_r, mid_y, sin(a0 + 0.14) * mid_r)
		var m1: Vector3 = Vector3(cos(a1 + 0.14) * mid_r, mid_y, sin(a1 + 0.14) * mid_r)
		var n_mid: Vector3 = Vector3(cos((a0 + a1) * 0.5), 0.35, sin((a0 + a1) * 0.5)).normalized()
		st.set_normal(n_mid); st.add_vertex(b0)
		st.set_normal(n_mid); st.add_vertex(b1)
		st.set_normal(n_mid); st.add_vertex(m1)
		st.set_normal(n_mid); st.add_vertex(b0)
		st.set_normal(n_mid); st.add_vertex(m1)
		st.set_normal(n_mid); st.add_vertex(m0)
		st.set_normal(n_mid); st.add_vertex(m0)
		st.set_normal(n_mid); st.add_vertex(m1)
		st.set_normal(n_mid); st.add_vertex(tip)
	var m: ArrayMesh = st.commit()
	if m != null and m.get_surface_count() > 0 and mat != null:
		m.surface_set_material(0, mat)
	return m


func _rename_prefix(node: Node, prefix: String) -> void:
	if node == null:
		return
	for ch: Node in node.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			if not String(mi.name).begins_with(prefix):
				mi.name = prefix + String(mi.name)
		_rename_prefix(ch, prefix)
