extends Node3D
class_name Ch1WorldBuilder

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
##        inspectable Carved Wind-Rune Five-Pipe Organ Stone Relief at `(-284.0, 9.0, -13.5)`,
##        perimeter trees, stone ruin walls, and continuous `LAYER_GUARDRAIL` boundaries.
##   2. Module 2 — East Royal Trade Road (`x = +120..+232`) & West Forest/Old Mill
##      Interactive RPG Content:
##      * 8 Grounded 3D Flip-Lid Treasure Chests (`r40_east_chest_01..04`, `r40_west_chest_01..04`)
##      * 2 Cozy Field Campfire Rest Points (`r40_east_campfire`, `r40_west_campfire`)
##      * 2 Waystone Fast-Travel Monoliths (`waystone_east_gate`, `waystone_west_mill`)
##      * 6 Extra Gather Node Specs (`get_extra_gather_specs()`)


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
var _mats: Materials = null
var _contract: Dictionary = {}
var _r29_foliage_sh: Shader = null
var _foliage_mat_cache: Dictionary = {}
var _r41_d1_terrain_mat: ShaderMaterial = null
var _r42_flagstone_mat: ShaderMaterial = null
var _r42_cliff_ridge_mat: ShaderMaterial = null
var _r42_tex_cache: Dictionary = {}

var _d1_group: Node3D = null
var _mod2_group: Node3D = null
var _windmill_rotor: Node3D = null

var _anim_t: float = 0.0
var _all_lights: Array[OmniLight3D] = []
var _flicker_lights: Array[Dictionary] = []
var _flame_plumes: Array[Dictionary] = []
var _waystone_crystals: Array[Dictionary] = []
var _fire_glow_tex: Texture2D = null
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


func setup(root: Node3D, mats: Materials, contract: Dictionary) -> void:
	_root = root
	_mats = mats
	_contract = contract
	_clear_state()


func build_all() -> void:
	if _root == null or _mats == null:
		return
	_clear_state()

	_ch1_root = Node3D.new()
	_ch1_root.name = "Ch1World"
	_root.add_child(_ch1_root)
	_r29_foliage_sh = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader

	var r39_roads: Node = _find_r39_roads_node()
	if r39_roads != null:
		open_west_gate_passage(r39_roads)
		_polish_east_road_p2(r39_roads)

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
	_r41_d1_terrain_mat = null
	_r42_flagstone_mat = null
	_r42_cliff_ridge_mat = null
	_r42_tex_cache.clear()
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


func _polish_east_road_p2(roads_root: Node) -> void:
	var target_root: Node = _resolve_roads_container(roads_root)
	if target_root == null:
		return
	var mod3: Node = target_root.get_node_or_null("Module3_EastRoyalRoad")
	if mod3 == null:
		mod3 = target_root
	var tufts: MultiMeshInstance3D = mod3.get_node_or_null("EastRoad_BorderTuftsMMI") as MultiMeshInstance3D
	if tufts == null or tufts.multimesh == null:
		return
	var mm: MultiMesh = tufts.multimesh
	var cnt: int = mm.instance_count
	for ii: int in range(cnt):
		var xf: Transform3D = mm.get_instance_transform(ii)
		if absf(xf.origin.z) < 6.26:
			var sgn: float = 1.0 if xf.origin.z >= 0.0 else -1.0
			xf.origin.z = sgn * (6.34 + 0.35 * float(ii % 4))
			mm.set_instance_transform(ii, xf)


func _find_named_in_root_or_parent(names: Array[String]) -> Node:
	if _root == null:
		return null
	for nm: String in names:
		var hit: Node = _root.get_node_or_null(nm)
		if hit != null:
			return hit
	if _root.get_parent() != null:
		for nm: String in names:
			var p_hit: Node = _root.get_parent().get_node_or_null(nm)
			if p_hit != null:
				return p_hit
	return null


func _resolve_roads_container(roads_root: Node) -> Node:
	if roads_root.get_node_or_null("Module4_WestForestAvenue") != null:
		return roads_root
	for nm: String in ["WorldRoads", "R39WorldRoads"]:
		var sub: Node = roads_root.get_node_or_null(nm)
		if sub != null:
			return sub
	var raw_rr: Variant = roads_root.get("_roads_root")
	if raw_rr is Node and is_instance_valid(raw_rr as Node):
		return raw_rr as Node
	if roads_root.get_parent() != null:
		for nm: String in ["WorldRoads", "R39WorldRoads"]:
			var sib: Node = roads_root.get_parent().get_node_or_null(nm)
			if sib != null:
				return sib
	return roads_root


func _find_r39_roads_node() -> Node:
	return _find_named_in_root_or_parent(["WorldRoads", "R39WorldRoads"])


func _find_r39_roads_builder_node() -> Node:
	return _find_named_in_root_or_parent(["WorldRoadsBuilder", "R39WorldRoadsBuilder"])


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
			var base_e: float = float(sg.get("base", 0.56))
			var amp_e: float = float(sg.get("amp", 0.12))
			var pulse: float = base_e + amp_e * sin(_anim_t * 3.2 + ph)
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
		"r36_ruins_flagstone_weathered", 4.0, plaza_tint, LAYER_WALKABLE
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

	# 1. Disjoint Meadow Plateau Slabs (Y = 9.000m <= COBBLE_TOP_Y 9.025m -> overlap seam cleanly under cobble/plaza with 0 Z-fighting!)
	_add_grass_cliff_box(g, "D1_Meadow_E_N", -286.10, D1_MAX_X, D1_MIN_Z, -5.15, SKIRT_BOT_Y, MID_Y, meadow_tint)
	_add_grass_cliff_box(g, "D1_Meadow_E_S", -286.10, D1_MAX_X, 5.15, D1_MAX_Z, SKIRT_BOT_Y, MID_Y, meadow_tint)
	_add_grass_cliff_box(g, "D1_Meadow_Center_N", -322.06, -285.84, D1_MIN_Z, -18.04, SKIRT_BOT_Y, MID_Y, meadow_tint)
	_add_grass_cliff_box(g, "D1_Meadow_Center_S", -322.06, -285.84, 18.04, D1_MAX_Z, SKIRT_BOT_Y, MID_Y, meadow_tint)
	_add_grass_cliff_box(g, "D1_Meadow_West", D1_MIN_X, -322.10, D1_MIN_Z, D1_MAX_Z, SKIRT_BOT_Y, MID_Y, meadow_tint)

	# 2. Weathered Flagstone Approach Path (Y = 9.025m, x = -285.80..-242.08, z = -5.50..+5.50) matching CircularPlaza via world-XZ UVs
	var road_mi: MeshInstance3D = _add_road_cliff_box(
		g, "D1_CobbleApproach_Road",
		-285.80, D1_MAX_X, -5.50, 5.50,
		SKIRT_BOT_Y, COBBLE_TOP_Y,
		"r36_ruins_flagstone_weathered", 4.0, plaza_tint
	)
	if road_mi != null:
		_mats.mark_no_batch(road_mi)
		road_mi.material_override = _get_r42_d1_world_flagstone_mat()

	# 3. Circular Stone Ruins Plaza (center = (-304.0, 9.028, 0.0), radius = 18.0m) + Spandrel Fillers + Ancient Wind-Altar Arena
	_build_circular_stone_plaza(g, Vector3(PLAZA_CENTER.x, PLAZA_TOP_Y, PLAZA_CENTER.y), PLAZA_RADIUS, 32, plaza_tint)
	_build_plaza_spandrel_meadow_fillers(g, meadow_tint)
	_build_cobble_plaza_join_wedges(g, plaza_tint)

	# 4. Chapter 1 Ancient Wind-Altar Colonnade, Carved Balustrades, Wind-Seal Mandala & Bronze Turbine Wreckage (cam08)
	_build_wind_altar_arena_ring(g)
	_build_d1_distant_pixel_ridges(g)

	# 5. Iconic Ancient Old Windmill Tower at (-322.0, 9.0, -14.0) facing SE toward Ruins Plaza
	_build_old_windmill_tower(g, Vector3(-322.0, MID_Y, -14.0), 52.0)

	# 6. Glowing Cyan Wind-Vein Conduits & Federation Illegal Brass Siphon Pipes at (-312.0, 9.0, +13.0)
	_build_wind_vein_and_siphon_pipes(g, Vector3(-312.0, sample_ground_y(-312.0, 13.0), 13.0))

	# 7. Inspectable Carved Wind-Rune Five-Pipe Organ Stone Relief Stele at (-284.0, 9.0, -13.5)
	_build_orph_organ_relief_stele(g, Vector3(-284.0, MID_Y, -13.5), -24.0)

	# 7b. Smuggler Shaft Entrance at (-275.0, 9.0, -25.5) facing SE toward C1_S08 dawn farewell party
	_build_d2_smuggler_shaft_entrance(g, Vector3(-275.0, MID_Y, -25.5), 45.0)

	# 8. Perimeter Roadside Cairns & Asymmetric Caravan Supplies (nudge 254_N cleanly into cam06 frame, 0 corner crop)
	for ac_v: Variant in [
		[-264.2, -8.10, 0.86,  28.0, true,  "254_N"],
		[-273.5, -7.80, 0.76, -36.0, false, "272_N"],
		[-278.5,  8.10, 0.98, 138.0, true,  "280_S"],
	]:
		var ac: Array = ac_v as Array
		_add_d1_stone_cairn(g, "D1_ApproachCairn_%s" % str(ac[5]), Vector3(float(ac[0]), MID_Y, float(ac[1])), float(ac[2]), float(ac[3]), bool(ac[4]))
	# Embedded weathered mossy boundary marker replacing isolated left-grass crates in cam06
	_mats.add_solid_prop_box(g, "D1_ApproachBoundaryStone_262_S", Vector3(-265.2, MID_Y + 0.14, 7.65), Vector3(0.96, 0.36, 0.74), Vector3(2.0, 18.0, -3.0), "water_stone_moss", 1.8, Color(0.78, 0.88, 0.74), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "D1_ApproachBoundaryCap_262_S", Vector3(-265.35, MID_Y + 0.38, 7.55), Vector3(0.52, 0.24, 0.48), Vector3(-3.0, -14.0, 2.0), "r36_ruins_carved_stone", 1.4, Color(0.86, 0.89, 0.82), LAYER_SOLID, true)
	_scatter_d1_wilderness_dressings(g)
	# Bridge 0.04m meadow crevice + staggered weathered stepping flagstones spanning cam07 x = -287.6..-282.0, z = -14.2..-4.7 (0 ZF2)
	for mj_spec: Variant in [
		["D1_MeadowJoinFiller_N", -37.80, -5.15],
		["D1_MeadowJoinFiller_S",   5.15, 37.80],
	]:
		var mja: Array = mj_spec as Array
		var mj_mi: MeshInstance3D = _add_box_slab(
			g, str(mja[0]), -286.10, -285.65, float(mja[1]), float(mja[2]),
			MID_Y - 0.14, MID_Y - 0.008, "grass_terrace_wheat", 4.8, meadow_tint, LAYER_WALKABLE
		)
		if mj_mi != null:
			mj_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mats.mark_no_batch(mj_mi)
			mj_mi.material_override = _get_r41_d1_terrain_mat()
	var tint_olive: Color = Color(0.76, 0.84, 0.72)
	var tint_cedar: Color = Color(0.70, 0.78, 0.67)
	var tint_cypress: Color = Color(0.74, 0.82, 0.70)
	var tint_ochre: Color = Color(0.96, 0.88, 0.68)
	var d1_trees: Array = [
		# Organic multi-species Mediterranean groves with wide scale variance (0.68..1.38) breaking clone rows in cam06/07
		["pine", -251.5, -36.5, 1.32, tint_olive], ["oak", -259.0, -31.0, 0.86, tint_ochre],
		["cypress", -267.5, -38.0, 1.36, tint_cypress], ["pine_c", -274.0, -29.5, 0.70, tint_cedar],
		["oak", -281.5, -37.2, 1.24, tint_ochre], ["cypress", -289.0, -32.8, 0.96, tint_cypress],
		["pine", -296.5, -38.4, 1.38, tint_olive], ["pine_c", -302.5, -29.8, 0.76, tint_cedar],
		["oak", -309.5, -37.8, 1.22, tint_ochre], ["pine", -316.0, -31.5, 0.84, tint_olive],
		["cypress", -324.5, -38.2, 1.34, tint_cypress], ["pine_c", -331.2, -34.0, 1.18, tint_cedar],
		["oak", -257.2, -26.8, 0.92, tint_ochre], ["pine_c", -293.8, -26.5, 0.72, tint_cedar], ["cypress", -313.5, -27.2, 1.14, tint_cypress],
		# South forest fringe (z >= +28)
		["pine_c", -255.5, 34.5, 0.88, tint_cedar], ["oak", -265.0, 30.8, 1.06, tint_ochre], ["pine", -275.5, 36.2, 1.32, tint_olive],
		["oak", -291.0, 35.0, 1.18, tint_ochre], ["cypress", -302.0, 30.6, 1.26, tint_cypress], ["pine_c", -315.5, 35.8, 0.78, tint_cedar],
		["pine", -329.5, 34.6, 1.34, tint_olive], ["cypress", -283.5, 29.2, 0.92, tint_cypress], ["oak", -309.5, 29.0, 1.12, tint_ochre],
		# West rim behind Boss & Windmill
		["pine", -331.2, -24.8, 1.36, tint_olive], ["cypress", -328.2, -18.2, 1.20, tint_cypress],
		["pine_c", -332.2, -8.2, 0.84, tint_cedar], ["pine", -330.0, -1.2, 1.28, tint_olive],
		["oak", -331.4, 11.4, 1.24, tint_ochre], ["pine_c", -330.5, 19.6, 0.94, tint_cedar], ["cypress", -329.8, 27.6, 1.22, tint_cypress],
	]
	for tspec: Variant in d1_trees:
		var ta: Array = tspec as Array
		_spawn_ch1_tree(g, str(ta[0]), Vector3(float(ta[1]), MID_Y, float(ta[2])), float(ta[3]), float(ta[1]) * 1.3, ta[4] as Color)
	_build_nw_backdrop_trees_mmi(g, tint_olive, tint_cypress)
	for er_v: Variant in [
		[-320.0, -39.5, 3.2, 0.88, 1.6, 12.0], [-306.0, -39.2, 3.6, 0.96, 1.8, -18.0],
		[-291.0, -39.6, 3.0, 0.84, 1.5, 22.0], [-275.0, -39.4, 3.4, 0.92, 1.7, -14.0],
		[-258.0, -39.5, 3.2, 0.86, 1.6, 16.0], [-332.8, -12.0, 1.7, 0.94, 3.6, 8.0],
		[-332.6,   0.5, 1.8, 1.02, 3.8, -6.0], [-332.8,  14.0, 1.7, 0.90, 3.4, 11.0],
	]:
		var er: Array = er_v as Array
		var er_mi: MeshInstance3D = _mats.add_solid_prop_box(
			g, "D1_EdgeRockOutcrop_%d_%d" % [int(absf(float(er[0]))), int(absf(float(er[1]) * 10.0))],
			Vector3(float(er[0]), MID_Y + float(er[3]) * 0.36, float(er[1])),
			Vector3(float(er[2]), float(er[3]), float(er[4])), Vector3(0.0, float(er[5]), 0.0),
			"r36_outskirts_cliff_rock", 2.2, Color(0.76, 0.75, 0.68), 0, false
		)
		er_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		er_mi.visibility_range_end = 115.0

	# Continuous Perimeter Guardrail & Ancient Stone Boundary Walls (x = -335.5 replaced w/ stone wall behind Boss -> zero wooden farm fence in cam08!)
	_add_split_rail_guard_line(g, "D1_PerimN", Vector3(-335.5, MID_Y, -43.5), Vector3(-242.6, MID_Y, -43.5))
	_add_split_rail_guard_line(g, "D1_PerimS", Vector3(-335.5, MID_Y,  43.5), Vector3(-242.6, MID_Y,  43.5))
	_mats.add_world_collider_box(g, "D1_PerimW_Guard22", Vector3(-335.5, MID_Y + 1.60, 0.0), Vector3(0.55, 3.20, 87.2), 0.0, LAYER_GUARDRAIL, true)
	# Close gap between R39's WestRoad_PerimW_N/S (z = +-37.2) and D1's z = +-43.5
	_add_split_rail_guard_line(g, "D1_PerimE_N", Vector3(-242.6, MID_Y, -43.5), Vector3(-242.6, MID_Y, -37.2), true, false)
	_add_split_rail_guard_line(g, "D1_PerimE_S", Vector3(-242.6, MID_Y,  37.2), Vector3(-242.6, MID_Y,  43.5), false, true)
	# Connect R39 PerimW ends (x = -240.5, z = +-37.2) across to D1 PerimE ends (x = -242.6, z = +-37.2)
	_add_split_rail_guard_line(g, "D1_PerimWingN", Vector3(-242.6, MID_Y, -37.2), Vector3(-240.5, MID_Y, -37.2), true, true)
	_add_split_rail_guard_line(g, "D1_PerimWingS", Vector3(-242.6, MID_Y,  37.2), Vector3(-240.5, MID_Y,  37.2), true, true)

	# Low weathered mossy stone perimeter ruin walls behind West & North-West edges
	for wx: float in [-326.0, -318.0, -310.0, -302.0, -294.0, -286.0]:
		_add_mossy_ruin_wall(g, "D1_RuinWallN_%.0f" % absf(wx), Vector3(wx, MID_Y, -40.8), 0.0)
	for wz: float in [-36.0, -28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0, 36.0]:
		_add_mossy_ruin_wall(g, "D1_RuinWallW_%d" % int(wz + 50.0), Vector3(-333.8, MID_Y, wz), 90.0)
	for bt: Array in [
		["pine_c", -332.0, -41.8, 0.92, tint_cedar], ["pine", -319.0, -42.0, 1.38, tint_olive], ["cypress", -306.0, -41.6, 1.26, tint_cypress],
		["pine", -293.0, -41.9, 1.34, tint_olive], ["oak", -280.0, -41.7, 1.10, tint_ochre], ["pine_c", -268.0, -41.9, 0.78, tint_cedar],
		["cypress", -327.0, -29.0, 1.28, tint_cypress], ["pine", -286.0, -30.5, 0.88, tint_olive], ["oak", -269.0, -26.5, 1.04, tint_ochre],
		# Staggered silhouette groves screening mountain foothills (cam06/cam07/cam08)
		["cypress", -341.0, -37.0, 1.36, tint_cypress], ["pine_c", -343.0, -22.5, 0.96, tint_cedar], ["oak", -342.0, -10.5, 1.22, tint_ochre],
		["pine", -344.0, -1.5, 1.38, tint_olive], ["cypress", -342.5, 9.5, 1.28, tint_cypress], ["pine_c", -343.0, 22.0, 0.88, tint_cedar], ["oak", -341.5, 35.0, 1.24, tint_ochre],
		["pine", -326.0, -47.5, 1.36, tint_cedar], ["oak", -312.0, -48.5, 1.18, tint_ochre], ["cypress", -298.0, -47.0, 1.34, tint_cypress],
		["pine_c", -284.0, -48.0, 0.94, tint_olive], ["pine", -270.0, -47.5, 1.32, tint_cedar], ["cypress", -254.0, -48.0, 1.26, tint_cypress],
	]:
		_spawn_ch1_tree(g, str(bt[0]), Vector3(float(bt[1]), MID_Y, float(bt[2])), float(bt[3]), float(bt[1]) * 1.9, bt[4] as Color)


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
	mi.material_override = _get_r42_boss_sanctum_slate_mat()
	mi.position = center_top
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats.mark_no_batch(mi)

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
	var cliff_mi: MeshInstance3D = _mats.add_solid_cylinder(
		parent, "D1_RuinsPlaza_CliffUnder",
		Vector3(center_top.x, SKIRT_BOT_Y, center_top.z),
		radius - 0.08, y_bot - 0.04 - SKIRT_BOT_Y,
		"r36_outskirts_cliff_rock", 16, 5.0, Color(0.85, 0.87, 0.84), LAYER_SOLID, true
	)
	if cliff_mi != null:
		cliff_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_z_band_quad_prism(
	parent: Node3D, node_name: String,
	za: float, zb: float, x_w_a: float, x_e_a: float, x_w_b: float, x_e_b: float,
	y_bot: float, y_top: float, tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> MeshInstance3D:
	if zb - za < 0.04 or x_e_a - x_w_a < 0.04 or x_e_b - x_w_b < 0.04:
		return null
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
	return _build_convex_prism(parent, node_name, pts, tex_key, tile_m, tint, col_layer)


func _build_plaza_spandrel_meadow_fillers(parent: Node3D, meadow_tint: Color) -> void:
	# Canonical outward-facing Z-band spandrels tucked cleanly 0.028m beneath CircularPlaza lip (0 jagged chords!)
	var r_in: float = PLAZA_RADIUS - 0.16
	var y_top: float = MID_Y
	var y_bot: float = y_top - 0.50

	# East NE & SE corners (high 14-seg arc smoothly sliding beneath cobble & plaza edges)
	var east_bands: Array = [
		["NE", -18.08, -5.15, 14],
		["SE",   5.15, 18.08, 14],
	]
	for eb_v: Variant in east_bands:
		var eb: Array = eb_v as Array
		var tag: String = str(eb[0])
		var z0: float = float(eb[1])
		var z1: float = float(eb[2])
		var segs: int = int(eb[3])
		var x_e: float = -285.55
		for si: int in range(segs):
			var za: float = lerpf(z0, z1, float(si) / float(segs))
			var zb: float = lerpf(z0, z1, float(si + 1) / float(segs))
			var xa_w: float = PLAZA_CENTER.x + sqrt(maxf(0.0, r_in * r_in - za * za))
			var xb_w: float = PLAZA_CENTER.x + sqrt(maxf(0.0, r_in * r_in - zb * zb))
			var sp_ns: MeshInstance3D = _add_z_band_quad_prism(
				parent, "D1_SpandrelMeadow_%s_%d_Deck" % [tag, si],
				za, zb, xa_w, x_e, xb_w, x_e,
				y_bot, y_top, "grass_terrace_wheat", 4.8, meadow_tint, LAYER_WALKABLE
			)
			if sp_ns != null:
				_mats.mark_no_batch(sp_ns)
				sp_ns.material_override = _get_r41_d1_terrain_mat()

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
		var sp_w: MeshInstance3D = _add_z_band_quad_prism(
			parent, "D1_SpandrelMeadow_W_%d_Deck" % si,
			za, zb, x_w, xa_e, x_w, xb_e,
			y_bot, y_top, "grass_terrace_wheat", 4.8, meadow_tint, LAYER_WALKABLE
		)
		if sp_w != null:
			_mats.mark_no_batch(sp_w)
			sp_w.material_override = _get_r41_d1_terrain_mat()


func _build_cobble_plaza_join_wedges(parent: Node3D, cobble_tint: Color) -> void:
	# Bridges the crescent between circular plaza edge and D1_CobbleApproach_Road (x = -285.80)
	# with zero chord overlap (outer wings >= 2.2m) + sunken threshold sub-slab (disjoint from Plaza rim & decks -> 0 ZF2!)
	var flag_mat: ShaderMaterial = _get_r42_d1_world_flagstone_mat()
	var sub_mi: MeshInstance3D = _add_box_slab(
		parent, "D1_PlazaThreshold_SubSlab",
		-287.20, -285.89, -5.44, 5.44,
		8.57, 8.975,
		"r36_ruins_flagstone_weathered", 4.0, cobble_tint, LAYER_WALKABLE
	)
	if sub_mi != null:
		_mats.mark_no_batch(sub_mi)
		sub_mi.material_override = flag_mat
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
		var join_mi: MeshInstance3D = _add_z_band_quad_prism(
			parent, "D1_CobblePlazaJoin_%d_Deck" % bi,
			za, zb, xa_w, x_e, xb_w, x_e,
			y_bot, y_top, "r36_ruins_flagstone_weathered", 4.0, cobble_tint, LAYER_WALKABLE
		)
		if join_mi != null:
			_mats.mark_no_batch(join_mi)
			join_mi.material_override = flag_mat
	# Smooth curved world-XZ-UV weathered flagstone threshold apron tapering cleanly onto the cobble road (cam07)
	var apr_st: SurfaceTool = SurfaceTool.new()
	apr_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_a_n: int = 14
	var tile_f: float = 4.0
	for ai_p: int in range(seg_a_n):
		var z_a: float = lerpf(-5.52, 5.52, float(ai_p) / float(seg_a_n))
		var z_b: float = lerpf(-5.52, 5.52, float(ai_p + 1) / float(seg_a_n))
		var x_in_a: float = PLAZA_CENTER.x + sqrt(maxf(0.0, 17.40 * 17.40 - z_a * z_a))
		var x_in_b: float = PLAZA_CENTER.x + sqrt(maxf(0.0, 17.40 * 17.40 - z_b * z_b))
		var x_out_a: float = -285.82 + 0.56 * cos((z_a / 5.52) * PI * 0.5)
		var x_out_b: float = -285.82 + 0.56 * cos((z_b / 5.52) * PI * 0.5)
		var tl: Vector3 = Vector3(x_in_a, PLAZA_TOP_Y + 0.002, z_a)
		var tr: Vector3 = Vector3(x_out_a, COBBLE_TOP_Y + 0.001, z_a)
		var br: Vector3 = Vector3(x_out_b, COBBLE_TOP_Y + 0.001, z_b)
		var bl: Vector3 = Vector3(x_in_b, PLAZA_TOP_Y + 0.002, z_b)
		_mats._emit_quad_uv(
			apr_st, tl, tr, br, bl, Vector3.UP,
			Vector2(tl.x / tile_f, tl.z / tile_f),
			Vector2(tr.x / tile_f, tr.z / tile_f),
			Vector2(br.x / tile_f, br.z / tile_f),
			Vector2(bl.x / tile_f, bl.z / tile_f)
		)
	apr_st.generate_tangents()
	var apr_mesh: ArrayMesh = apr_st.commit()
	var apr_mi: MeshInstance3D = MeshInstance3D.new()
	apr_mi.name = "D1_PlazaCurvedThresholdApron"
	apr_mi.mesh = apr_mesh
	apr_mi.material_override = flag_mat
	apr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	apr_mi.visibility_range_end = 78.0
	parent.add_child(apr_mi)
	_mats.mark_no_batch(apr_mi)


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
	Prop3DLibrary.add_3d_conical_turret(m, _mats, "MillConicalRoof", Vector3(0.0, 9.15, 0.0), Vector3(1.36, 1.24, 1.36), 24.0, "roof_slate_blue", Color(0.88, 0.94, 0.98))
	for ci: int in range(cr, m.get_child_count()):
		_rename_prefix(m.get_child(ci), "Roof_")

	# Porch deck & authentic 3D arched doorway facing the plaza (+Z local)
	# Porch roof soffit at y=3.40 sits >= 0.06m above StoneArchTop max y=3.34 and >= 0.55m above arch bottom y=2.85 (0 ZF2!)
	_mats.add_solid_prop_box(m, "MillPorchSlab", Vector3(0.0, 0.14, 3.24), Vector3(3.10, 0.28, 1.48), Vector3.ZERO, "wood_planks_oak", 1.8, Color(0.94, 0.90, 0.84), LAYER_WALKABLE, true)
	for px: float in [-1.32, 1.32]:
		_mats.add_solid_prop_box(m, "MillPorchPost_%.1f" % px, Vector3(px, 1.84, 3.74), Vector3(0.24, 3.20, 0.24), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(m, "MillPorchRoof", Vector3(0.0, 3.40, 3.24), 3.40, 1.66, 0.72, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "timber_beam_dark", true)
	BuildingKitR30.build_3d_static_door(m, _mats, "Mill3DDoor", Vector3(0.0, 0.31, 2.68), 1.86, 2.48, 0.0, "cottage", true)

	# Glowing leaded mill windows
	for wy_i: int in range(2):
		var wy: float = 2.65 if wy_i == 0 else 7.10
		var wx: float = 2.68 if wy_i == 0 else 2.28
		_mats.add_solid_prop_box(m, "MillWinE_%d" % wy_i, Vector3(wx, wy, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)
		_mats.add_solid_prop_box(m, "MillWinW_%d" % wy_i, Vector3(-wx, wy, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)

	# Warm exterior mill lantern light (range <= 14m, no shadow)
	var cl: int = m.get_child_count()
	Prop3DLibrary.add_3d_lantern(m, _mats, "MillPorchLantern", Vector3(1.55, 2.45, 3.85), 0.44, 0.54, 1.55, true)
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
		"window_warm_leaded", Vector2.ONE, Color(0.32, 0.72, 0.76),
		false, false, 0.50, Color(0.22, 0.56, 0.62)
	)
	_siphon_glow_nodes.append({"mat": cyan_mat, "phase": 0.4, "base": 0.48, "amp": 0.10})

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

	# Snaking Weathered Bronze Pipes + Glowing Cyan Conduit Trench along southern plaza edge (clear of central SiphonPlinth & SW Colonnade!)
	var conduit_nodes: Array = [
		[Vector3(-1.8, 0.0, -1.7), -28.0, 2.2],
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
		"window_warm_leaded", Vector2.ONE, Color(0.36, 0.78, 0.84),
		false, false, 0.65, Color(0.24, 0.62, 0.68)
	)
	_siphon_glow_nodes.append({"mat": cyan_rune_mat, "phase": 1.7, "base": 0.62, "amp": 0.12})

	# Soft circular-elliptical feathered warm-stone AO contact shadow under the stele plinth (zero dark-green rectangle!)
	var ao_sh := Shader.new()
	ao_sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix, specular_disabled;
uniform vec3 ao_col : source_color = vec3(0.24, 0.21, 0.17);
void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r2 = dot(d, d);
	float r = sqrt(r2);
	float fade = exp(-r2 * 3.4) * (1.0 - smoothstep(0.58, 0.98, r));
	ALBEDO = ao_col;
	ROUGHNESS = 0.98;
	SPECULAR = 0.0;
	ALPHA = clamp(fade * 0.44, 0.0, 0.48);
}
"""
	var ao_mat := ShaderMaterial.new()
	ao_mat.shader = ao_sh
	var ao_pm := PlaneMesh.new()
	ao_pm.size = Vector2(5.1, 2.75)
	var ao_mi := MeshInstance3D.new()
	ao_mi.name = "SteleGroundAO"
	ao_mi.mesh = ao_pm
	ao_mi.material_override = ao_mat
	ao_mi.position = Vector3(0.0, 0.020, 0.06)
	ao_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ao_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ao_mi.visibility_range_end = 75.0
	g.add_child(ao_mi)
	_mats.mark_no_batch(ao_mi)
	# Multi-octave fBM world-XZ ground transition dissolving z=-5.54 seam & stele clearing seamlessly across cam07/06
	var pad_sh: Shader = ResourceLoader.load("res://shaders/round43/r43_stele_ground_blend.gdshader") as Shader
	if pad_sh == null:
		pad_sh = ResourceLoader.load("res://shaders/round42/r42_stele_ground_blend.gdshader") as Shader
	if pad_sh == null:
		pad_sh = Shader.new()
		pad_sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix, diffuse_burley, specular_disabled;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = texture(dirt_tex, UV * 3.0).rgb * 0.9;
	ALPHA = smoothstep(0.18, 0.36, r) * (1.0 - smoothstep(0.36, 0.92, r)) * 0.65;
}
"""
	var pad_mat := ShaderMaterial.new()
	pad_mat.shader = pad_sh
	var d_src: Material = _mats.get_world_mat("r36_outskirts_dirt_edge", Vector2.ONE, Color.WHITE, false, false)
	if d_src is ShaderMaterial:
		pad_mat.set_shader_parameter("dirt_tex", (d_src as ShaderMaterial).get_shader_parameter("albedo_tex"))
	var m_src: Material = _mats.get_world_mat("water_stone_moss", Vector2.ONE, Color.WHITE, false, false)
	if m_src is ShaderMaterial:
		pad_mat.set_shader_parameter("moss_tex", (m_src as ShaderMaterial).get_shader_parameter("albedo_tex"))
	var f_src: Material = _mats.get_world_mat("r36_ruins_flagstone_weathered", Vector2.ONE, Color.WHITE, false, false)
	if f_src is ShaderMaterial:
		pad_mat.set_shader_parameter("flagstone_tex", (f_src as ShaderMaterial).get_shader_parameter("albedo_tex"))
	var g_tex: Texture2D = ResourceLoader.load("res://assets/round36_battle_cinema/textures/r36_outskirts_meadow_grass.png") as Texture2D
	if g_tex != null:
		pad_mat.set_shader_parameter("grass_tex", g_tex)
	var pad_pm := PlaneMesh.new(); pad_pm.size = Vector2(38.0, 18.0)
	var pad_mi := MeshInstance3D.new()
	pad_mi.name = "D1_SteleTransitionPad"
	pad_mi.mesh = pad_pm
	pad_mi.material_override = pad_mat
	pad_mi.position = Vector3(-282.5, pos.y + 0.031, -8.5)
	pad_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad_mi.visibility_range_end = 90.0
	parent.add_child(pad_mi)
	_mats.mark_no_batch(pad_mi)

	# Remove per-node SteleTransitionStone boxes (replaced by batched MultiMesh pebbles/tufts in _scatter_d1_wilderness_dressings for 0 extra DC!)
	for ri: int in range(3):
		var rx: float = lerpf(-1.05, 1.05, float(ri) * 0.5)
		var rz: float = 1.92 + (0.28 if ri == 1 else 0.0)
		_mats.add_solid_prop_box(g, "SteleRuneSlab_%d" % ri, Vector3(rx, 0.032, rz), Vector3(0.68, 0.028, 0.52), Vector3(0.0, float(ri - 1) * 14.0, 0.0), "r36_ruins_carved_stone", 1.2, Color(0.76, 0.82, 0.78), 0, false)
		var gr_mi := MeshInstance3D.new()
		gr_mi.name = "SteleGroundRune_%d" % ri
		gr_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.38 if ri != 1 else 0.46, 0.008, 0.16), 1.0, 1.0, cyan_rune_mat)
		gr_mi.position = Vector3(rx, 0.052, rz)
		gr_mi.rotation_degrees.y = float(ri - 1) * 14.0
		gr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(gr_mi)
		_mats.mark_no_batch(gr_mi)
	_mats.add_solid_prop_box(g, "StelePlinth", Vector3(0.0, 0.24, 0.0), Vector3(3.60, 0.52, 1.55), Vector3.ZERO, "curb_stone", 2.2, Color(0.84, 0.87, 0.82), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "SteleBackWall", Vector3(0.0, 2.02, -0.26), Vector3(2.34, 3.10, 0.48), Vector3.ZERO, "r36_ruins_carved_stone", 2.6, Color(0.82, 0.85, 0.81), LAYER_SOLID, true)

	# Flanking mossy arch pillars + arch lintel + glowing carved Wind-Vein vertical channels
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "L" if sgn < 0.0 else "R"
		_mats.add_solid_prop_box(g, "ArchPillar_%s" % tag, Vector3(sgn * 1.44, 2.05, 0.10), Vector3(0.46, 3.14, 0.58), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.82, 0.87, 0.80), LAYER_SOLID, true)
		var p_rune := MeshInstance3D.new()
		p_rune.name = "ArchPillarRune_%s" % tag
		p_rune.mesh = _mats._build_uv_box_mesh(Vector3(0.08, 2.15, 0.04), 0.5, 2.0, cyan_rune_mat)
		p_rune.position = Vector3(sgn * 1.44, 2.08, 0.395)
		p_rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(p_rune)
		_mats.mark_no_batch(p_rune)
	_mats.add_solid_prop_box(g, "ArchLintel", Vector3(0.0, 3.82, 0.06), Vector3(3.52, 0.48, 0.72), Vector3.ZERO, "curb_stone", 2.4, Color(0.86, 0.88, 0.83), LAYER_SOLID, true)
	var lintel_rune := MeshInstance3D.new()
	lintel_rune.name = "ArchLintelRuneTrim"
	lintel_rune.mesh = _mats._build_uv_box_mesh(Vector3(3.05, 0.07, 0.04), 1.5, 0.5, cyan_rune_mat)
	lintel_rune.position = Vector3(0.0, 3.60, 0.43)
	lintel_rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(lintel_rune)
	_mats.mark_no_batch(lintel_rune)

	# 5 Vertical Burnished Tarnished-Bronze Organ Pipes with Bright Specular Flutes, Rivets & Verdigris Accents
	var pipe_mat: StandardMaterial3D = StandardMaterial3D.new()
	var pipe_tex: Texture2D = _load_r42_tex("bronze_organ_pipe_pixel.png")
	if pipe_tex != null:
		pipe_mat.albedo_texture = pipe_tex
	else:
		var ochre_src: Material = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color.WHITE, false, false)
		if ochre_src is ShaderMaterial:
			pipe_mat.albedo_texture = (ochre_src as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
	pipe_mat.albedo_color = Color(1.0, 0.96, 0.86)
	pipe_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pipe_mat.metallic = 0.68
	pipe_mat.roughness = 0.32
	var pipe_heights: Array[float] = [2.05, 2.50, 2.95, 2.50, 2.05]
	for pi: int in range(5):
		var px: float = lerpf(-0.92, 0.92, float(pi) / 4.0)
		var ph: float = pipe_heights[pi]
		var pm := CylinderMesh.new()
		pm.top_radius = 0.155
		pm.bottom_radius = 0.175
		pm.height = ph
		pm.radial_segments = 12
		pm.material = pipe_mat
		var p_mi := MeshInstance3D.new()
		p_mi.name = "OrganPipe_%d" % pi
		p_mi.mesh = pm
		p_mi.position = Vector3(px, 0.48 + ph * 0.5, 0.14)
		g.add_child(p_mi)
		_mats._register_mesh_for_batch(p_mi, true)
		var rune_ring: MeshInstance3D = MeshInstance3D.new()
		rune_ring.name = "OrganPipeRune_%d" % pi
		rune_ring.mesh = _mats._build_uv_box_mesh(Vector3(0.36, 0.09, 0.36), 0.6, 0.6, cyan_rune_mat)
		rune_ring.position = Vector3(px, 0.48 + ph * 0.62, 0.14)
		rune_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(rune_ring)
		_mats.mark_no_batch(rune_ring)

	# Glowing Cyan Rune Trim + Carved Wind-Rune Limestone Tablet
	var rune_bar: MeshInstance3D = MeshInstance3D.new()
	rune_bar.name = "SteleRuneTrim"
	rune_bar.mesh = _mats._build_uv_box_mesh(Vector3(2.40, 0.10, 0.12), 1.0, 1.0, cyan_rune_mat)
	rune_bar.position = Vector3(0.0, 0.56, 0.48)
	rune_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(rune_bar)
	_mats.mark_no_batch(rune_bar)

	_mats.add_solid_prop_box(
		g, "OrganTabletBezel",
		Vector3(0.0, 3.74, 0.422), Vector3(1.14, 0.60, 0.06), Vector3.ZERO,
		"r36_ruins_carved_stone", 1.6, Color(0.86, 0.84, 0.78), 0, true
	).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tablet_mat: StandardMaterial3D = StandardMaterial3D.new()
	tablet_mat.albedo_color = Color(0.76, 0.71, 0.62)
	tablet_mat.albedo_texture = ResourceLoader.load("res://assets/round41/textures/organ_stele_weathered_carving.png") as Texture2D
	tablet_mat.normal_enabled = true
	tablet_mat.normal_scale = 1.45
	tablet_mat.normal_texture = ResourceLoader.load("res://assets/round41/textures/organ_stele_weathered_carving_normal.png") as Texture2D
	tablet_mat.roughness = 0.88
	tablet_mat.metallic = 0.0
	var tablet_qm: QuadMesh = QuadMesh.new()
	tablet_qm.size = Vector2(1.04, 0.52)
	tablet_qm.material = tablet_mat
	var tablet_mi: MeshInstance3D = MeshInstance3D.new()
	tablet_mi.name = "OrganWeatheredCarvingTablet"
	tablet_mi.mesh = tablet_qm
	tablet_mi.position = Vector3(0.0, 3.74, 0.456)
	tablet_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(tablet_mi)
	_mats.mark_no_batch(tablet_mi)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = "OrphSteleCyanLight"
	ol.position = Vector3(0.0, 2.25, 1.05)
	ol.light_color = Color("#74F0DF")
	ol.light_energy = 2.40
	ol.omni_range = 11.5
	ol.shadow_enabled = false
	g.add_child(ol)
	_register_light(ol, true, 0.12, 2.1)

	# Luminous cyan-gold swirling Wind-Ribbon arcs wrapping the stele + 20 glowing soft wind-orb motes (cam07)
	_add_wind_ribbon_arcs(g, "SteleWindRibbons", Vector3(0.0, 0.75, 0.14), 1.85, 3.15, 0.32, 2)
	_add_wind_motes_particles(g, "SteleWindMotesGP", Vector3(0.0, 0.65, 0.36), Vector3(1.85, 0.55, 0.85), 20, 2.9, Color(0.45, 0.96, 0.94, 0.95), Color(0.98, 0.86, 0.42, 0.95), 0.20)

	var sl: OmniLight3D = OmniLight3D.new()
	sl.name = "OrphSteleSunFill"
	sl.position = Vector3(0.4, 4.4, 2.4)
	sl.light_color = Color("#FFE4B2")
	sl.light_energy = 1.15
	sl.omni_range = 9.0
	sl.shadow_enabled = false
	g.add_child(sl)
	_register_light(sl, false)

	_record_audit("d1_orph_organ_relief_stele", "landmark", pos, Vector3(3.6, 4.0, 1.6), pos.y, g)


func _add_ruined_stone_column(parent: Node3D, cname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "ColPlinth", Vector3(0.0, -0.02, 0.0), 0.72, 0.46, "curb_stone", 8, 1.8, Color(0.88, 0.89, 0.84), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "ColShaft", Vector3(0.0, 0.44, 0.0), 0.48, 2.10, "r36_ruins_carved_stone", 8, 2.0, Color(0.86, 0.88, 0.82), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "ColCapRing", Vector3(0.0, 2.48, 0.0), 0.62, 0.24, "curb_stone", 8, 1.8, Color(0.90, 0.91, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "ColCrownChip", Vector3(0.14, 2.70, -0.08), Vector3(0.42, 0.24, 0.38), Vector3(4.0, 28.0, -6.0), "r36_ruins_carved_stone", 1.6, Color(0.86, 0.88, 0.82), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "ColBaseRubbleA", Vector3(-0.56, 0.08, 0.34), Vector3(0.44, 0.16, 0.38), Vector3(3.0, 32.0, -4.0), "curb_stone", 1.8, Color(0.88, 0.87, 0.82), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "ColBaseRubbleB", Vector3(0.54, 0.08, -0.32), Vector3(0.40, 0.16, 0.36), Vector3(-4.0, -24.0, 5.0), "r36_ruins_carved_stone", 1.6, Color(0.86, 0.85, 0.80), LAYER_SOLID, true)
	_distant_detail_nodes.append(g)
	_record_audit(cname.to_lower(), "prop", pos, Vector3(1.5, 2.6, 1.5), pos.y, g)


func _add_mossy_ruin_wall(parent: Node3D, wname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = wname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "WallBase", Vector3(0.0, 0.65, 0.0), Vector3(6.80, 1.36, 0.82), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, Color(0.85, 0.89, 0.82), LAYER_SOLID | LAYER_GUARDRAIL, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mats.add_solid_prop_box(g, "WallCrestA", Vector3(-1.80, 1.54, 0.0), Vector3(2.20, 0.44, 0.76), Vector3.ZERO, "curb_stone", 2.0, Color(0.88, 0.90, 0.84), LAYER_SOLID | LAYER_GUARDRAIL, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mats.add_solid_prop_box(g, "WallCrestB", Vector3( 1.95, 1.62, 0.0), Vector3(1.85, 0.58, 0.76), Vector3.ZERO, "curb_stone", 2.0, Color(0.88, 0.90, 0.84), LAYER_SOLID | LAYER_GUARDRAIL, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
			"pos": Vector3(174.8, MID_Y, 14.4), "yaw": 158.0,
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
			"pos": Vector3(-269.0, MID_Y, 13.8), "yaw": 152.0,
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

	var ember_rock_mat := StandardMaterial3D.new()
	ember_rock_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_rock_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ember_rock_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ember_rock_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ember_rock_mat.albedo_color = Color(1.0, 0.48, 0.14, 0.45)

	for si: int in range(8):
		var ang: float = float(si) * TAU / 8.0
		var sp: Vector3 = Vector3(cos(ang) * 0.82, 0.16, sin(ang) * 0.82)
		_mats.add_solid_prop_box(
			cf, "CampStone_%d" % si, sp, Vector3(0.40, 0.34, 0.34),
			Vector3(0.0, -rad_to_deg(ang), 0.0), "r36_ruins_carved_stone", 1.4,
			Color(1.04, 0.84, 0.62), LAYER_SOLID, true
		)
		var rim_mi := MeshInstance3D.new()
		rim_mi.name = "CampStoneEmberFace_%d" % si
		var rqm := QuadMesh.new(); rqm.size = Vector2(0.32, 0.24)
		rim_mi.mesh = rqm
		rim_mi.material_override = ember_rock_mat
		rim_mi.position = Vector3(cos(ang) * 0.64, 0.17, sin(ang) * 0.64)
		rim_mi.rotation_degrees.y = rad_to_deg(atan2(cos(ang), sin(ang))) + 180.0
		rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cf.add_child(rim_mi)
		_mats.mark_no_batch(rim_mi)

	for li: int in range(3):
		var la: float = float(li) * 60.0 + 18.0
		_mats.add_solid_prop_box(
			cf, "CampLog_%d" % li, Vector3(0.0, 0.16 + float(li) * 0.055, 0.0),
			Vector3(1.02, 0.18, 0.18), Vector3(8.0, la, 0.0), "timber_beam_dark", 1.2,
			Color(0.56, 0.42, 0.34), LAYER_SOLID, true
		)

	var char_mat: StandardMaterial3D = StandardMaterial3D.new()
	char_mat.albedo_color = Color(0.14, 0.11, 0.09, 1.0)
	char_mat.roughness = 0.96
	char_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var char_mi := MeshInstance3D.new()
	char_mi.name = "CampfireCharPad"
	char_mi.mesh = _build_disc_mesh(0.76, 0.032, 14, char_mat)
	char_mi.material_override = char_mat
	char_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cf.add_child(char_mi)
	_mats.mark_no_batch(char_mi)

	var ember_mat: StandardMaterial3D = StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.albedo_color = Color(1.0, 0.44, 0.09)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.36, 0.06)
	ember_mat.emission_energy_multiplier = 2.40
	var emb_mi: MeshInstance3D = MeshInstance3D.new()
	emb_mi.name = "CampfireEmberGlow"
	emb_mi.mesh = _build_disc_mesh(0.52, 0.14, 10, ember_mat)
	emb_mi.material_override = ember_mat
	emb_mi.position = Vector3(0.0, 0.16, 0.0)
	emb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emb_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(emb_mi)
	_mats.mark_no_batch(emb_mi)
	for ei: int in range(5):
		var ea: float = float(ei) * (TAU / 5.0) + 0.4
		var er_d: float = 0.22 + 0.08 * float(ei % 2)
		var coal_mi := MeshInstance3D.new()
		coal_mi.name = "CampEmberCoal_%d" % ei
		coal_mi.mesh = _build_disc_mesh(0.14, 0.10, 6, ember_mat)
		coal_mi.material_override = ember_mat
		coal_mi.position = Vector3(cos(ea) * er_d, 0.24, sin(ea) * er_d)
		coal_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cf.add_child(coal_mi)
		_mats.mark_no_batch(coal_mi)

	# Multi-crossed crisp HD-2D pixel-art flame quads (yellow-gold core + orange tongues, zero blurry blob)
	var flame_tex: Texture2D = _load_r42_tex("pixel_campfire_flame.png")
	var flame_quad_mat := StandardMaterial3D.new()
	flame_quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	flame_quad_mat.alpha_scissor_threshold = 0.25
	flame_quad_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flame_quad_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if flame_tex != null:
		flame_quad_mat.albedo_texture = flame_tex
		flame_quad_mat.emission_enabled = true
		flame_quad_mat.emission = Color(1.0, 0.68, 0.24)
		flame_quad_mat.emission_energy_multiplier = 2.35
		flame_quad_mat.emission_texture = flame_tex
	var fq_mesh := QuadMesh.new()
	fq_mesh.size = Vector2(0.84, 0.96)
	fq_mesh.material = flame_quad_mat
	for fqi: int in range(3):
		var fl_q := MeshInstance3D.new()
		fl_q.name = "CampfirePixelFlame_%d" % fqi
		fl_q.mesh = fq_mesh
		fl_q.material_override = flame_quad_mat
		fl_q.position = Vector3(0.0, 0.62, 0.0)
		fl_q.rotation_degrees.y = float(fqi) * 60.0 + 14.0
		fl_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl_q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		cf.add_child(fl_q)
		_mats.mark_no_batch(fl_q)
		_flame_plumes.append({"node": fl_q, "phase": phase + float(fqi) * 0.9})
	_add_fire_gpu_particles(cf, Vector3(0.0, 0.34, 0.0), 1.0, 14, 18)

	for bi_rk: int in range(3):
		var ba_r: float = float(bi_rk) * 2.1 + 0.65
		var rk_p: Vector3 = Vector3(cos(ba_r) * 2.85, 0.14, sin(ba_r) * 2.75)
		var rk_m: MeshInstance3D = _mats.add_solid_prop_box(
			cf, "CampBorderStone_%d" % bi_rk, rk_p, Vector3(0.72, 0.28, 0.56),
			Vector3(0.0, rad_to_deg(ba_r), 0.0), "r36_outskirts_cliff_rock", 1.4,
			Color(0.78, 0.77, 0.70), 0, false
		)
		rk_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rk_m.visibility_range_end = 74.0

	var is_west_cf: bool = (cname == "R40_WestCampfire")
	var is_east_cf: bool = (cname == "R40_EastCampfire")
	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = "CampfireWarmLight"
	ol.position = Vector3(0.0, 0.78, 0.0)
	ol.light_color = Color("#FF7D1E")
	ol.light_energy = 10.50 if is_west_cf else 14.80
	ol.omni_range = 6.20 if is_west_cf else 15.50
	ol.omni_attenuation = 1.45 if is_west_cf else 0.40
	ol.shadow_enabled = false
	cf.add_child(ol)
	_register_light(ol, true, 0.14, phase)

	if is_east_cf:
		var rim_ol := OmniLight3D.new()
		rim_ol.name = "CampfireMerchantRimFill"
		rim_ol.position = Vector3(6.5, 2.2, 2.2)
		rim_ol.light_color = Color("#FF9D42")
		rim_ol.light_energy = 4.20
		rim_ol.omni_range = 14.50
		rim_ol.omni_attenuation = 0.85
		rim_ol.shadow_enabled = false
		cf.add_child(rim_ol)
		_register_light(rim_ol, true, 0.08, phase + 0.7)

	# 2 grounded pixel-bark sit logs (sunk 0.05m into earth + strong elliptical contact shadow ovals under logs & stones)
	var bark_mat := StandardMaterial3D.new()
	var bark_tex: Texture2D = _load_r42_tex("pixel_log_bark.png")
	if bark_tex != null:
		bark_mat.albedo_texture = bark_tex
	bark_mat.albedo_color = Color(0.90, 0.84, 0.76)
	bark_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bark_mat.roughness = 0.90
	bark_mat.uv1_scale = Vector3(2.2, 1.4, 1.0)

	var endgrain_mat := StandardMaterial3D.new()
	var endgrain_tex: Texture2D = _load_r42_tex("pixel_log_endgrain.png")
	if endgrain_tex != null:
		endgrain_mat.albedo_texture = endgrain_tex
	endgrain_mat.albedo_color = Color(0.95, 0.90, 0.82)
	endgrain_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	endgrain_mat.roughness = 0.88

	var log_shadow_mat := StandardMaterial3D.new()
	log_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	log_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	log_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	log_shadow_mat.albedo_texture = _load_r42_tex("pixel_ground_shadow_oval.png")
	log_shadow_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.94)
	log_shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	log_shadow_mat.render_priority = 2

	for si_st: int in range(8):
		var ang_st: float = float(si_st) * TAU / 8.0
		var st_sh := MeshInstance3D.new()
		st_sh.name = "CampStoneShadow_%d" % si_st
		var st_pm := PlaneMesh.new(); st_pm.size = Vector2(0.68, 0.64)
		st_sh.mesh = st_pm
		st_sh.material_override = log_shadow_mat
		st_sh.position = Vector3(cos(ang_st) * 0.84 + 0.04, 0.028, sin(ang_st) * 0.84 - 0.04)
		st_sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cf.add_child(st_sh)
		_mats.mark_no_batch(st_sh)

	for sl_spec: Array in [
		["SitLog_E", Vector3(1.95, 0.0, 0.0), 8.0],
		["SitLog_S", Vector3(-0.10, 0.0, 2.00), 82.0],
	]:
		var lg: Node3D = Node3D.new()
		lg.name = str(sl_spec[0])
		lg.position = sl_spec[1] as Vector3
		lg.rotation_degrees.y = float(sl_spec[2])
		cf.add_child(lg)
		for sz_ch: float in [-0.58, 0.58]:
			_mats.add_solid_prop_box(
				lg, "Saddle_%.0f" % (sz_ch * 100.0), Vector3(0.0, 0.045, sz_ch), Vector3(0.42, 0.12, 0.20),
				Vector3(0.0, 4.0 * signf(sz_ch), 0.0), "curb_stone", 1.2, Color(0.66, 0.64, 0.58), LAYER_SOLID, true
			)
		var sh_plane := PlaneMesh.new()
		sh_plane.size = Vector2(0.94, 2.22)
		var sh_mi := MeshInstance3D.new()
		sh_mi.name = "LogContactShadow"
		sh_mi.mesh = sh_plane
		sh_mi.material_override = log_shadow_mat
		sh_mi.position = Vector3(0.06, 0.036, 0.0)
		sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sh_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		lg.add_child(sh_mi)
		_mats.mark_no_batch(sh_mi)

		var log_mesh := CylinderMesh.new()
		log_mesh.top_radius = 0.205
		log_mesh.bottom_radius = 0.215
		log_mesh.height = 1.82
		log_mesh.radial_segments = 12
		log_mesh.rings = 1
		var log_mi := MeshInstance3D.new()
		log_mi.name = "PeeledLogBark"
		log_mi.mesh = log_mesh
		log_mi.material_override = bark_mat
		log_mi.position = Vector3(0.0, 0.150, 0.0)
		log_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		log_mi.visibility_range_end = 74.0
		lg.add_child(log_mi)
		_mats.mark_no_batch(log_mi)

		for end_idx: int in [0, 1]:
			var z_sign: float = 1.0 if end_idx == 0 else -1.0
			var cap_r: float = 0.202 if end_idx == 0 else 0.194
			var cap_mi := MeshInstance3D.new()
			cap_mi.name = "LogCutEnd_%d" % end_idx
			cap_mi.mesh = _build_disc_mesh(cap_r, 0.0, 12, endgrain_mat)
			cap_mi.material_override = endgrain_mat
			cap_mi.position = Vector3(0.0, 0.150, z_sign * 0.914)
			cap_mi.rotation_degrees = Vector3(90.0 * z_sign, 0.0, 0.0)
			cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cap_mi.visibility_range_end = 74.0
			lg.add_child(cap_mi)
			_mats.mark_no_batch(cap_mi)
		_mats.add_world_collider_box(lg, "Col", Vector3(0.0, 0.20, 0.0), Vector3(0.46, 0.44, 1.84), 0.0, LAYER_SOLID, true)

	# Dedicated additive radial warm-amber firelight glow pool strictly above CampfireCharPad (visible in bright daylight)
	var fg_sh: Shader = ResourceLoader.load("res://shaders/round42/r42_campfire_ground_glow.gdshader") as Shader
	var fg_mat := ShaderMaterial.new()
	if fg_sh != null:
		fg_mat.shader = fg_sh
		fg_mat.set_shader_parameter("ember_core", Color(1.00, 0.50, 0.14))
		fg_mat.set_shader_parameter("warm_halo", Color(0.96, 0.34, 0.06))
		fg_mat.set_shader_parameter("intensity", 0.90 if is_west_cf else 1.18)
	fg_mat.render_priority = 4
	var fg_pm := PlaneMesh.new()
	fg_pm.size = Vector2(4.2, 4.2) if is_west_cf else Vector2(8.4, 8.4)
	var fg_mi := MeshInstance3D.new()
	fg_mi.name = cname + "_FireGroundGlow"
	fg_mi.mesh = fg_pm
	fg_mi.material_override = fg_mat
	fg_mi.position = Vector3(0.0, 0.044, 0.0)
	fg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fg_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(fg_mi)
	_mats.mark_no_batch(fg_mi)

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

	_mats.add_solid_prop_box(ws, "WaystonePlinth", Vector3(0.0, 0.21, 0.0), Vector3(1.10, 0.44, 1.10), Vector3.ZERO, "curb_stone", 1.8, Color(0.90, 0.90, 0.84), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ws, "WaystoneShaft", Vector3(0.0, 1.48, 0.0), Vector3(0.68, 2.15, 0.54), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.84, 0.87, 0.80), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ws, "WaystoneStoneCap", Vector3(0.0, 2.66, 0.0), Vector3(0.78, 0.24, 0.64), Vector3.ZERO, "r36_ruins_flagstone_weathered", 1.4, Color(0.82, 0.85, 0.77), LAYER_SOLID, true)

	var crystal_mat: ShaderMaterial = _mats.get_world_mat(
		"window_warm_leaded", Vector2.ONE, Color(0.28, 0.72, 0.76),
		false, false, 0.55, Color(0.22, 0.62, 0.70)
	)
	var cry_mesh := CylinderMesh.new()
	cry_mesh.top_radius = 0.03
	cry_mesh.bottom_radius = 0.14
	cry_mesh.height = 0.44
	cry_mesh.radial_segments = 6
	var cry_mi: MeshInstance3D = MeshInstance3D.new()
	cry_mi.name = "WaystoneCrystal"
	cry_mi.mesh = cry_mesh
	cry_mi.material_override = crystal_mat
	cry_mi.position = Vector3(0.0, 2.98, 0.0)
	cry_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cry_mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ws.add_child(cry_mi)
	_mats.mark_no_batch(cry_mi)
	_waystone_crystals.append({"node": cry_mi, "base_y": 2.98, "phase": phase})

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = "WaystoneSkyLight"
	ol.position = Vector3(0.0, 3.05, 0.0)
	ol.light_color = Color("#7AD0DF")
	ol.light_energy = 0.90
	ol.omni_range = 7.5
	ol.shadow_enabled = false
	ws.add_child(ol)
	_register_light(ol, true, 0.06, phase)

	_record_audit(wname.to_lower(), "prop", pos, Vector3(1.15, 3.4, 1.15), pos.y, ws)


func _register_ch1_anchors_and_gather_specs() -> void:
	_interact_anchors = [
		{
			"id": "r40_orph_organ_relief",
			"kind": "summit_lore",
			"name": "古磨坊风篆五管风琴石碑",
			"zone_zh": "D1 西境古磨坊风脉遗迹",
			"pos": Vector3(-284.0, MID_Y, -13.5),
			"radius": 3.4,
			"label": "[E] 调查古磨坊风篆五管风琴石碑",
			"prompt": "[E] 调查古磨坊风篆五管风琴石碑",
			"line": "青苔石拱下镌刻着风化古代风篆铭文，五根石铜音管正随着风脉流淌低鸣——与广场南侧被联邦非法架设的黄铜汲风管产生着微弱而警觉的共振。",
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
			"pos": Vector3(-254.0, MID_Y, -24.5),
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
	var top_mi: MeshInstance3D = _add_box_slab(parent, node_name + "_Deck", x0, x1, z0, z1, cap_bot, y_top, "grass_terrace_wheat", 4.8, grass_tint, LAYER_WALKABLE)
	if top_mi != null:
		top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mats.mark_no_batch(top_mi)
		top_mi.material_override = _get_r41_d1_terrain_mat()
	if cap_bot - y_bot > 0.30:
		var under_mi: MeshInstance3D = _add_box_slab(
			parent, node_name + "_CliffUnder",
			minf(x0, x1) + 0.04, maxf(x0, x1) - 0.04,
			minf(z0, z1) + 0.04, maxf(z0, z1) - 0.04,
			y_bot, cap_bot - 0.04,
			"r36_outskirts_cliff_rock", 5.0, Color(0.86, 0.88, 0.85), LAYER_SOLID
		)
		if under_mi != null:
			under_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _get_r41_d1_terrain_mat() -> Material:
	if _r41_d1_terrain_mat != null:
		return _r41_d1_terrain_mat
	var sh: Shader = ResourceLoader.load("res://shaders/round41/r41_wilderness_terrain_blend.gdshader") as Shader
	if sh == null:
		return _mats.get_world_mat("grass_terrace_wheat", Vector2.ONE, Color.WHITE, false, false)
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	var base_p: String = "res://assets/round36_battle_cinema/textures/r36_outskirts_"
	for slot: Array in [["grass", "meadow_grass"], ["dirt", "dirt_edge"], ["gravel", "cobble_road"], ["rock", "cliff_rock"]]:
		var u: String = str(slot[0])
		var f: String = str(slot[1])
		sm.set_shader_parameter("%s_albedo" % u, ResourceLoader.load(base_p + f + ".png") as Texture2D)
		sm.set_shader_parameter("%s_normal" % u, ResourceLoader.load(base_p + f + "_normal.png") as Texture2D)
		sm.set_shader_parameter("%s_rough" % u, ResourceLoader.load(base_p + f + "_rough.png") as Texture2D)
	sm.set_shader_parameter("world_uv_scale", 0.20)
	sm.set_shader_parameter("normal_strength", 0.70)
	sm.set_shader_parameter("specular_strength", 0.07)
	sm.set_shader_parameter("road_segment_a", Vector4(-242.0, 0.0, -304.0, 0.0))
	sm.set_shader_parameter("road_segment_b", Vector4(-9999.0, -9999.0, -9999.0, -9999.0))
	sm.set_shader_parameter("road_half_width", 4.0)
	sm.set_shader_parameter("road_shoulder_width", 4.2)
	sm.set_shader_parameter("road_noise_warp", 3.40)
	sm.set_shader_parameter("road_blend_enabled", 1.0)
	_r41_d1_terrain_mat = sm
	return sm


func _add_d1_stone_cairn(
	parent: Node3D, cname: String, pos: Vector3, sc: float = 1.0, yaw_deg: float = 0.0, with_post: bool = false
) -> void:
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "CairnBase", Vector3(0.0, 0.19 * sc, 0.0), Vector3(0.84 * sc, 0.38 * sc, 0.76 * sc), Vector3(0.0, 14.0, 0.0), "r36_outskirts_cliff_rock", 1.8, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CairnMid", Vector3(0.04 * sc, 0.48 * sc, -0.02 * sc), Vector3(0.54 * sc, 0.28 * sc, 0.50 * sc), Vector3(4.0, -24.0, 2.0), "r36_ruins_carved_stone", 1.5, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CairnCap", Vector3(-0.02 * sc, 0.72 * sc, 0.02 * sc), Vector3(0.32 * sc, 0.22 * sc, 0.30 * sc), Vector3(-3.0, 32.0, 0.0), "curb_stone", 1.2, Color(0.98, 0.96, 0.90), LAYER_SOLID, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if with_post:
		_mats.add_solid_cylinder(g, "MilePost", Vector3(0.28 * sc, 0.0, 0.0), 0.08 * sc, 1.48 * sc, "timber_beam_dark", 7, 1.6, Color(0.94, 0.88, 0.78), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "MileSign", Vector3(0.52 * sc, 1.24 * sc, 0.0), Vector3(0.60 * sc, 0.19 * sc, 0.08 * sc), Vector3(0.0, -10.0, 0.0), "wood_oak_furniture", 1.2, Color(0.98, 0.90, 0.74), 0, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _scatter_d1_wilderness_dressings(parent: Node3D) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 400913
	var add_dome_lobe := func(
		st: SurfaceTool, ctr: Vector3, rx: float, ry: float, rz: float,
		rings: int, segs: int, col_bot: Color, col_top: Color, up_bias: float,
		crag_amp: float = 0.14, phase_seed: float = 0.0
	) -> void:
		for r: int in range(rings):
			var v0: float = float(r) / float(rings)
			var v1: float = float(r + 1) / float(rings)
			var phi0: float = v0 * PI * 0.56
			var phi1: float = v1 * PI * 0.56
			var y0: float = cos(phi0)
			var y1: float = cos(phi1)
			var r0: float = sin(phi0)
			var r1: float = sin(phi1)
			var c0: Color = col_top.lerp(col_bot, v0)
			var c1: Color = col_top.lerp(col_bot, v1)
			for s: int in range(segs):
				var u0: float = float(s) / float(segs)
				var u1: float = float(s + 1) / float(segs)
				var th0: float = u0 * TAU
				var th1: float = u1 * TAU
				var j00: float = 1.0 + crag_amp * sin(th0 * 5.0 + float(r) * 1.4 + phase_seed) * cos(th0 * 2.0 - phase_seed * 0.7)
				var j10: float = 1.0 + crag_amp * sin(th1 * 5.0 + float(r) * 1.4 + phase_seed) * cos(th1 * 2.0 - phase_seed * 0.7)
				var j01: float = 1.0 + crag_amp * sin(th0 * 5.0 + float(r + 1) * 1.4 + phase_seed) * cos(th0 * 2.0 - phase_seed * 0.7)
				var j11: float = 1.0 + crag_amp * sin(th1 * 5.0 + float(r + 1) * 1.4 + phase_seed) * cos(th1 * 2.0 - phase_seed * 0.7)
				var n00: Vector3 = Vector3(r0 * cos(th0), y0, r0 * sin(th0)).lerp(Vector3.UP, up_bias).normalized()
				var n10: Vector3 = Vector3(r0 * cos(th1), y0, r0 * sin(th1)).lerp(Vector3.UP, up_bias).normalized()
				var n01: Vector3 = Vector3(r1 * cos(th0), y1, r1 * sin(th0)).lerp(Vector3.UP, up_bias).normalized()
				var n11: Vector3 = Vector3(r1 * cos(th1), y1, r1 * sin(th1)).lerp(Vector3.UP, up_bias).normalized()
				var p00: Vector3 = ctr + Vector3(r0 * cos(th0) * rx * j00, y0 * ry, r0 * sin(th0) * rz * j00)
				var p10: Vector3 = ctr + Vector3(r0 * cos(th1) * rx * j10, y0 * ry, r0 * sin(th1) * rz * j10)
				var p01: Vector3 = ctr + Vector3(r1 * cos(th0) * rx * j01, y1 * ry, r1 * sin(th0) * rz * j01)
				var p11: Vector3 = ctr + Vector3(r1 * cos(th1) * rx * j11, y1 * ry, r1 * sin(th1) * rz * j11)
				st.set_color(c0); st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
				st.set_color(c1); st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
				st.set_color(c1); st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
				if r > 0:
					st.set_color(c0); st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
					st.set_color(c1); st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
					st.set_color(c0); st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)

	# Smooth 2-lobe craggy weathered limestone boulders (natural Mediterranean stone shading, zero mud blobs)
	var st_r: SurfaceTool = SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_dome_lobe.call(st_r, Vector3(-0.04, -0.02, 0.0), 0.44, 0.22, 0.36, 4, 8, Color(0.84, 0.83, 0.77), Color(1.0, 0.98, 0.92), 0.24, 0.16, 0.4)
	add_dome_lobe.call(st_r, Vector3(0.22, -0.03, 0.12), 0.29, 0.16, 0.26, 4, 7, Color(0.82, 0.81, 0.75), Color(0.98, 0.96, 0.90), 0.24, 0.18, 1.9)
	var rock_mesh: ArrayMesh = st_r.commit()
	var rock_mat: StandardMaterial3D = StandardMaterial3D.new()
	var rock_src: Material = _mats.get_world_mat("r36_outskirts_cliff_rock", Vector2.ONE, Color.WHITE, false, false)
	if rock_src is ShaderMaterial:
		rock_mat.albedo_texture = (rock_src as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
	elif rock_src is StandardMaterial3D:
		rock_mat.albedo_texture = (rock_src as StandardMaterial3D).albedo_texture
	rock_mat.albedo_color = Color(0.96, 0.94, 0.88)
	rock_mat.roughness = 0.94
	rock_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	rock_mat.vertex_color_use_as_albedo = true
	rock_mat.uv1_scale = Vector3(1.8, 1.8, 1.0)

	# Crossed arched fern/rosemary grass-shrub tufts + pale-gold wildflower tips (cull_disabled, zero mud-blobs)
	var st_s: SurfaceTool = SurfaceTool.new()
	st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi: int in range(9):
		var ba: float = float(bi) / 9.0 * TAU + (0.28 if (bi % 2 == 1) else 0.0)
		var ring_r: float = 0.06 if bi < 3 else 0.15
		var lean: float = 0.22 if bi < 3 else (0.40 if bi < 6 else 0.52)
		var bh: float = 0.68 if bi < 3 else (0.54 if bi < 6 else 0.40)
		var w0: float = 0.072 if bi < 3 else 0.062
		var dir: Vector3 = Vector3(cos(ba), 0.0, sin(ba))
		var side: Vector3 = Vector3(-sin(ba), 0.0, cos(ba))
		var p_b0: Vector3 = dir * ring_r - side * w0
		var p_b1: Vector3 = dir * ring_r + side * w0
		var p_m0: Vector3 = dir * (ring_r + lean * 0.46) - side * (w0 * 0.52) + Vector3(0.0, bh * 0.55, 0.0)
		var p_m1: Vector3 = dir * (ring_r + lean * 0.46) + side * (w0 * 0.52) + Vector3(0.0, bh * 0.55, 0.0)
		var p_tip: Vector3 = dir * (ring_r + lean) + Vector3(0.0, bh, 0.0)
		var bn: Vector3 = (dir * 0.30 + Vector3.UP).lerp(Vector3.UP, 0.72).normalized()
		var cb: Color = Color(0.56, 0.72, 0.34)
		var cm: Color = Color(0.84, 0.94, 0.48)
		var ct: Color = Color(1.00, 1.02, 0.66) if (bi % 3 != 0) else Color(1.10, 1.02, 0.68)
		st_s.set_color(cb); st_s.set_normal(bn); st_s.set_uv(Vector2(0.0, 1.0)); st_s.add_vertex(p_b0)
		st_s.set_color(cb); st_s.set_normal(bn); st_s.set_uv(Vector2(1.0, 1.0)); st_s.add_vertex(p_b1)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.8, 0.5)); st_s.add_vertex(p_m1)
		st_s.set_color(cb); st_s.set_normal(bn); st_s.set_uv(Vector2(0.0, 1.0)); st_s.add_vertex(p_b0)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.8, 0.5)); st_s.add_vertex(p_m1)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.2, 0.5)); st_s.add_vertex(p_m0)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.2, 0.5)); st_s.add_vertex(p_m0)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.8, 0.5)); st_s.add_vertex(p_m1)
		st_s.set_color(ct); st_s.set_normal(Vector3.UP); st_s.set_uv(Vector2(0.5, 0.0)); st_s.add_vertex(p_tip)
	var shrub_mesh: ArrayMesh = st_s.commit()
	var shrub_mat: StandardMaterial3D = StandardMaterial3D.new()
	shrub_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shrub_mat.albedo_color = Color(0.84, 0.88, 0.74)
	shrub_mat.roughness = 0.90
	shrub_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	shrub_mat.vertex_color_use_as_albedo = true

	# Slender curved tapered green grass tufts & small warm wildflower buds
	var st_f: SurfaceTool = SurfaceTool.new()
	st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi: int in range(5):
		var byaw: float = float(bi) / 5.0 * TAU + 0.22
		var dir_xz := Vector3(cos(byaw), 0.0, sin(byaw))
		var side := Vector3(-dir_xz.z, 0.0, dir_xz.x)
		var base_c: Vector3 = dir_xz * 0.06
		var lean: float = 0.18 + 0.03 * float(bi % 2)
		var h_b: float = 0.42 + 0.08 * float(bi % 3)
		var p_b0: Vector3 = base_c - side * 0.032
		var p_b1: Vector3 = base_c + side * 0.032
		var p_m0: Vector3 = base_c + dir_xz * (lean * 0.45) - side * 0.018 + Vector3(0.0, h_b * 0.52, 0.0)
		var p_m1: Vector3 = base_c + dir_xz * (lean * 0.45) + side * 0.018 + Vector3(0.0, h_b * 0.52, 0.0)
		var p_tip: Vector3 = base_c + dir_xz * lean + Vector3(0.0, h_b, 0.0)
		var cb := Color(0.24, 0.40, 0.14)
		var cm := Color(0.46, 0.66, 0.26)
		var ct := Color(0.68, 0.84, 0.38)
		var bn := Vector3.UP
		var uv_b0 := Vector2(0.0, 1.0)
		var uv_b1 := Vector2(1.0, 1.0)
		var uv_m0 := Vector2(0.2, 0.48)
		var uv_m1 := Vector2(0.8, 0.48)
		var uv_tip := Vector2(0.5, 0.0)
		st_f.set_color(cb); st_f.set_normal(bn); st_f.set_uv(uv_b0);  st_f.add_vertex(p_b0)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m0);  st_f.add_vertex(p_m0)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m1);  st_f.add_vertex(p_m1)
		st_f.set_color(cb); st_f.set_normal(bn); st_f.set_uv(uv_b0);  st_f.add_vertex(p_b0)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m1);  st_f.add_vertex(p_m1)
		st_f.set_color(cb); st_f.set_normal(bn); st_f.set_uv(uv_b1);  st_f.add_vertex(p_b1)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m0);  st_f.add_vertex(p_m0)
		st_f.set_color(ct); st_f.set_normal(bn); st_f.set_uv(uv_tip); st_f.add_vertex(p_tip)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m1);  st_f.add_vertex(p_m1)
		if bi < 2:
			add_dome_lobe.call(
				st_f, p_tip + Vector3(0.0, -0.02, 0.0), 0.068, 0.050, 0.068,
				2, 5, Color(1.00, 0.72, 0.24), Color(1.18, 0.94, 0.44), 0.75, 0.08, 0.0
			)
	var flower_mesh: ArrayMesh = st_f.commit()
	var flower_mat: StandardMaterial3D = StandardMaterial3D.new()
	flower_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flower_mat.albedo_color = Color(0.84, 0.92, 0.72)
	flower_mat.roughness = 0.90
	flower_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	flower_mat.vertex_color_use_as_albedo = true

	var rects: Array[Array] = [
		[-282.0, -246.0, -39.0, -7.2],
		[-282.0, -246.0,   7.2, 39.0],
		[-320.0, -287.0, -39.0, -22.2],
		[-320.0, -288.0, -34.0, -22.8],
		[-320.0, -287.0,  20.0, 39.0],
		[-332.0, -323.0, -36.0, 36.0],
		[-293.0, -288.2, -12.0, -6.2],
		[-292.0, -283.5,   6.4,  9.6],
		[-287.6, -283.2, -10.8, -6.4],
	]
	var bush_pal: Array[Color] = [
		Color(0.68, 0.80, 0.52, 1.0),
		Color(0.76, 0.84, 0.56, 1.0),
		Color(0.62, 0.74, 0.48, 1.0),
	]
	var flower_pal: Array[Color] = [Color(0.68, 0.80, 0.46, 1.0), Color(0.58, 0.74, 0.40, 1.0), Color(0.76, 0.82, 0.50, 1.0)]
	var rock_pal: Array[Color] = [Color(0.88, 0.84, 0.76, 1.0), Color(0.82, 0.83, 0.74, 1.0), Color(0.85, 0.81, 0.74, 1.0)]
	var specs: Array[Array] = [
		["D1_WildernessRocks_MMI", rock_mesh, rock_mat, 132, 0.44, 0.92, 0.32, 0.62, 74.0, "rock"],
		["D1_WildernessShrubs_MMI", shrub_mesh, shrub_mat, 180, 0.76, 1.24, 0.66, 1.08, 76.0, "bush"],
		["D1_WildernessFlowers_MMI", flower_mesh, flower_mat, 130, 0.68, 1.14, 0.62, 1.08, 70.0, "flower"],
	]
	for sp: Array in specs:
		var count_n: int = int(sp[3])
		var kind_tag: String = str(sp[9])
		var min_plaza_r: float = PLAZA_RADIUS + (0.95 if kind_tag == "flower" else 1.75)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.instance_count = count_n
		mm.mesh = sp[1] as Mesh
		for ii: int in range(count_n):
			if kind_tag == "rock" and ii >= 108:
				if ii < 112:
					var nw_outcrops: Array[Array] = [
						[-295.0, MID_Y + 0.10, -23.8, 2.35, 0.88, 1.55],
						[-304.2, MID_Y + 0.12, -24.4, 2.55, 0.95, 1.70],
						[-313.6, MID_Y + 0.10, -23.6, 2.25, 0.82, 1.48],
						[-321.5, MID_Y + 0.14, -25.0, 2.60, 0.96, 1.72],
					]
					var oc: Array = nw_outcrops[ii - 108]
					var oc_bs := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
					mm.set_instance_transform(
						ii,
						Transform3D(oc_bs.scaled(Vector3(float(oc[3]), float(oc[4]), float(oc[5]))), Vector3(float(oc[0]), float(oc[1]), float(oc[2])))
					)
					mm.set_instance_color(ii, rock_pal[ii % rock_pal.size()])
				else:
					var px: float = rng.randf_range(-289.2, -281.4)
					var pz: float = rng.randf_range(-11.2, -5.2)
					if Vector2(px - (-284.0), pz - (-13.5)).length() < 4.4:
						pz = rng.randf_range(-6.6, -5.2)
					var py: float = (COBBLE_TOP_Y - 0.01) if pz >= -5.65 else (MID_Y - 0.01)
					var pb_bs := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
					var psx: float = rng.randf_range(0.34, 0.58)
					var psy: float = rng.randf_range(0.08, 0.14)
					var psz: float = psx * rng.randf_range(0.75, 1.15)
					mm.set_instance_transform(ii, Transform3D(pb_bs.scaled(Vector3(psx, psy, psz)), Vector3(px, py, pz)))
					var limestone_shade: float = rng.randf_range(0.92, 1.0)
					mm.set_instance_color(ii, Color(0.95 * limestone_shade, 0.93 * limestone_shade, 0.86 * limestone_shade))
				continue
			var rc: Array = rects[ii % rects.size()]
			var rx: float = rng.randf_range(float(rc[0]), float(rc[1]))
			var rz: float = rng.randf_range(float(rc[2]), float(rc[3]))
			for _attempt: int in range(10):
				var bad_plaza: bool = Vector2(rx - PLAZA_CENTER.x, rz - PLAZA_CENTER.y).length() < min_plaza_r
				var bad_stele: bool = Vector2(rx - (-284.0), rz - (-13.5)).length() < 4.5 or Vector2(rx - (-284.0), rz - (-6.2)).length() < 2.2 or (rx >= -285.8 and rx <= -280.4 and rz >= -15.4 and rz <= -10.8)
				var bad_mill: bool = Vector2(rx - (-322.0), rz - (-14.0)).length() < 5.6
				var bad_siphon: bool = Vector2(rx - (-312.0), rz - 13.0).length() < 4.4
				if not bad_plaza and not bad_stele and not bad_mill and not bad_siphon:
					break
				rc = rects[(ii + _attempt) % rects.size()]
				rx = rng.randf_range(float(rc[0]), float(rc[1]))
				rz = rng.randf_range(float(rc[2]), float(rc[3]))
			if Vector2(rx - PLAZA_CENTER.x, rz - PLAZA_CENTER.y).length() < min_plaza_r or Vector2(rx - (-284.0), rz - (-13.5)).length() < 4.5 or (rx >= -285.8 and rx <= -280.4 and rz >= -15.4 and rz <= -10.8):
				rx = rng.randf_range(-280.0, -248.0)
				rz = rng.randf_range(8.5, 36.0) if (ii % 2 == 0) else rng.randf_range(-36.0, -8.5)
			var bs: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			var sxz: float = rng.randf_range(float(sp[4]), float(sp[5]))
			var sy: float = rng.randf_range(float(sp[6]), float(sp[7]))
			mm.set_instance_transform(ii, Transform3D(bs.scaled(Vector3(sxz, sy, sxz)), Vector3(rx, MID_Y, rz)))
			if kind_tag == "flower":
				mm.set_instance_color(ii, flower_pal[ii % flower_pal.size()])
			elif kind_tag == "bush":
				mm.set_instance_color(ii, bush_pal[ii % bush_pal.size()])
			else:
				mm.set_instance_color(ii, rock_pal[ii % rock_pal.size()])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = str(sp[0])
		mmi.multimesh = mm
		mmi.material_override = sp[2] as Material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mmi.visibility_range_end = float(sp[8])
		mmi.visibility_range_end_margin = 4.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		parent.add_child(mmi)
		_mats.mark_no_batch(mmi)
	var cam07_rects: Array[Array] = [
		[-292.5, -288.0, -15.5, -5.8],
		[-288.8, -280.2,  -6.9, -5.15],
		[-280.6, -256.0,  -5.85, -5.10],
		[-280.6, -256.0,   5.10,  5.85],
	]
	var seam_mm: MultiMesh = MultiMesh.new()
	seam_mm.transform_format = MultiMesh.TRANSFORM_3D
	seam_mm.use_colors = true
	seam_mm.instance_count = 140
	seam_mm.mesh = shrub_mesh
	for si_c: int in range(140):
		var src_r: Array = cam07_rects[si_c % cam07_rects.size()]
		var srx: float = rng.randf_range(float(src_r[0]), float(src_r[1]))
		var srz: float = rng.randf_range(float(src_r[2]), float(src_r[3]))
		var s_plaza_d: float = Vector2(srx - PLAZA_CENTER.x, srz - PLAZA_CENTER.y).length()
		var s_boot_d: float = minf(Vector2(srx - (-285.0), srz - (-9.0)).length(), Vector2(srx - (-284.0), srz - (-6.5)).length())
		var s_in_stele: bool = Vector2(srx - (-284.0), srz - (-13.5)).length() < 4.4 or (srx >= -285.8 and srx <= -280.6 and srz >= -15.4 and srz <= -9.8)
		if (s_plaza_d < PLAZA_RADIUS + 0.55 and srz > -6.5 and srz < 6.5) or s_boot_d < 1.2 or s_in_stele:
			srx = rng.randf_range(-278.5, -254.0)
			srz = rng.randf_range(-5.85, -5.20) if (si_c % 2 == 0) else rng.randf_range(5.20, 5.85)
		var s_bs: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var s_xz: float = rng.randf_range(0.46, 0.76)
		var s_y: float = rng.randf_range(0.38, 0.64)
		var sy_base: float = (COBBLE_TOP_Y - 0.01) if (srz >= -5.55 and srz <= 5.55) else (MID_Y - 0.01)
		seam_mm.set_instance_transform(si_c, Transform3D(s_bs.scaled(Vector3(s_xz, s_y, s_xz)), Vector3(srx, sy_base, srz)))
		seam_mm.set_instance_color(si_c, bush_pal[si_c % bush_pal.size()])
	var seam_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	seam_mmi.name = "D1_Cam07SeamTufts_MMI"
	seam_mmi.multimesh = seam_mm
	seam_mmi.material_override = shrub_mat
	seam_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seam_mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	seam_mmi.visibility_range_end = 78.0
	seam_mmi.visibility_range_end_margin = 4.0
	seam_mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	parent.add_child(seam_mmi)
	_mats.mark_no_batch(seam_mmi)


func _add_road_cliff_box(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tex_key: String, tile_m: float = 3.8, tint: Color = Color.WHITE
) -> MeshInstance3D:
	var cap_bot: float = y_top - 0.50
	var top_mi: MeshInstance3D = _add_box_slab(parent, node_name + "_Deck", x0, x1, z0, z1, cap_bot, y_top, tex_key, tile_m, tint, LAYER_WALKABLE)
	if top_mi != null:
		top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if cap_bot - y_bot > 0.30:
		var under_mi: MeshInstance3D = _add_box_slab(
			parent, node_name + "_CliffUnder",
			minf(x0, x1) + 0.04, maxf(x0, x1) - 0.04,
			minf(z0, z1) + 0.04, maxf(z0, z1) - 0.04,
			y_bot, cap_bot - 0.04,
			"r36_outskirts_cliff_rock", 5.0, Color(0.85, 0.87, 0.84), LAYER_SOLID
		)
		if under_mi != null:
			under_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return top_mi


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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	Prop3DLibrary.add_3d_lantern(g, _mats, "LampHead", Vector3(0.0, 2.40, 0.44), 0.36, 0.44, 1.40, true)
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
		tnode = Tree3DLibrary.add_3d_oak_organic(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	elif kind == "pine_c":
		tnode = Tree3DLibrary.add_3d_pine_cluster(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	elif kind == "cypress":
		tnode = Tree3DLibrary.add_3d_cypress(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	else:
		tnode = Tree3DLibrary.add_3d_pine_tall(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	if tnode != null:
		_upgrade_foliage_to_r29_low_sway(tnode)
	_record_audit("tree_" + tname.to_lower(), "prop", pos, Vector3(1.6, 5.2, 1.6), pos.y, tnode)


func _collect_tree_meshes_recursive(node: Node, root: Node3D, acc: Array) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var rel_xf: Transform3D = Transform3D.IDENTITY
			var cur: Node = mi
			while cur != null and cur != root:
				if cur is Node3D:
					rel_xf = (cur as Node3D).transform * rel_xf
				cur = cur.get_parent()
			acc.append({"mi": mi, "xf": rel_xf})
	for ch: Node in node.get_children():
		_collect_tree_meshes_recursive(ch, root, acc)


func _extract_batched_tree_mesh(glb_path: String, tex_stem: String, tint: Color, core_mul: Color) -> ArrayMesh:
	var tmp_root := Node3D.new()
	var tpl: Node3D = Tree3DLibrary._spawn_tree_common(
		tmp_root, _mats, "BatchTpl", Vector3.ZERO, 1.0, 0.0,
		glb_path, tex_stem, tint, 0.0, 0.010, core_mul
	)
	if tpl == null:
		tmp_root.free()
		return null
	_upgrade_foliage_to_r29_low_sway(tpl)
	var items: Array = []
	_collect_tree_meshes_recursive(tpl, tpl, items)
	var combined := ArrayMesh.new()
	for entry: Dictionary in items:
		var mi: MeshInstance3D = entry["mi"] as MeshInstance3D
		var rel_xf: Transform3D = entry["xf"] as Transform3D
		var src_mesh: Mesh = mi.mesh
		for si: int in range(src_mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(si)
			var st := SurfaceTool.new()
			st.append_from(src_mesh, si, rel_xf)
			var before_cnt: int = combined.get_surface_count()
			st.commit(combined)
			if combined.get_surface_count() > before_cnt and mat != null:
				combined.surface_set_material(before_cnt, mat)
	tmp_root.free()
	return combined if combined.get_surface_count() > 0 else null


func _build_nw_backdrop_trees_mmi(parent: Node3D, tint_olive: Color, tint_cypress: Color) -> void:
	var cypress_mesh: ArrayMesh = _extract_batched_tree_mesh(
		Tree3DLibrary.GLB_CYPRESS, "r28_cypress_leaves", tint_cypress, Color(0.86, 0.90, 0.84, 1.0)
	)
	var pine_mesh: ArrayMesh = _extract_batched_tree_mesh(
		Tree3DLibrary.GLB_PINE_TALL, "r28_pine_needles", tint_olive, Color(0.88, 0.91, 0.86, 1.0)
	)
	var rng := RandomNumberGenerator.new()
	rng.seed = 43071

	# Midground + far NW horizon cypresses (keeps exact Round-1 midground placements + adds horizon silhouette)
	var cypress_specs: Array[Array] = [
		[-290.5, MID_Y - 0.1, -23.2, 1.16],
		[-306.8, MID_Y - 0.1, -23.6, 1.24],
		[-322.5, MID_Y - 0.1, -26.0, 1.28],
		[-308.0, MID_Y - 0.1, -33.2, 1.34],
		[-338.0, MID_Y + 0.45, -49.5, 1.38],
		[-325.5, MID_Y + 0.85, -53.0, 1.46],
		[-312.0, MID_Y + 1.10, -56.5, 1.50],
		[-297.5, MID_Y + 0.95, -54.0, 1.44],
		[-285.0, MID_Y + 0.65, -50.5, 1.36],
		[-273.5, MID_Y + 0.45, -47.5, 1.30],
		[-319.0, MID_Y + 1.45, -62.0, 1.56],
		[-291.0, MID_Y + 1.25, -61.0, 1.48],
	]
	if cypress_mesh != null:
		var c_mm := MultiMesh.new()
		c_mm.transform_format = MultiMesh.TRANSFORM_3D
		c_mm.instance_count = cypress_specs.size()
		c_mm.mesh = cypress_mesh
		for ci: int in range(cypress_specs.size()):
			var cs: Array = cypress_specs[ci]
			var yaw: float = rng.randf_range(0.0, TAU)
			var sc: float = float(cs[3])
			var c_xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(float(cs[0]), float(cs[1]), float(cs[2])))
			c_mm.set_instance_transform(ci, c_xf)
		var c_mmi := MultiMeshInstance3D.new()
		c_mmi.name = "D1_NWCypressRidge_MMI"
		c_mmi.multimesh = c_mm
		c_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c_mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		c_mmi.visibility_range_end = 195.0
		parent.add_child(c_mmi)

	# Midground + far NW horizon tall pines filling the upper-left meadow sky gap in cam07
	var pine_specs: Array[Array] = [
		[-296.8, MID_Y - 0.1, -24.5, 1.02],
		[-301.5, MID_Y - 0.1, -25.2, 0.96],
		[-311.2, MID_Y - 0.1, -23.4, 0.94],
		[-317.8, MID_Y - 0.1, -24.6, 1.08],
		[-327.0, MID_Y - 0.1, -24.8, 1.12],
		[-299.2, MID_Y - 0.1, -33.6, 1.22],
		[-319.5, MID_Y - 0.1, -34.2, 1.16],
		[-342.0, MID_Y + 0.40, -46.5, 1.28],
		[-333.5, MID_Y + 0.75, -51.5, 1.38],
		[-329.0, MID_Y + 1.20, -58.5, 1.52],
		[-321.5, MID_Y + 0.95, -48.5, 1.34],
		[-315.5, MID_Y + 1.35, -54.5, 1.48],
		[-308.5, MID_Y + 1.55, -60.5, 1.58],
		[-303.0, MID_Y + 1.05, -49.0, 1.36],
		[-295.0, MID_Y + 1.40, -57.5, 1.50],
		[-289.5, MID_Y + 0.85, -47.0, 1.32],
		[-282.5, MID_Y + 1.25, -55.0, 1.44],
		[-276.0, MID_Y + 0.90, -52.0, 1.36],
		[-268.5, MID_Y + 0.55, -48.0, 1.28],
		[-262.0, MID_Y + 0.45, -51.5, 1.26],
		[-301.5, MID_Y + 1.65, -64.0, 1.62],
	]
	if pine_mesh != null:
		var p_mm := MultiMesh.new()
		p_mm.transform_format = MultiMesh.TRANSFORM_3D
		p_mm.instance_count = pine_specs.size()
		p_mm.mesh = pine_mesh
		for pi: int in range(pine_specs.size()):
			var ps: Array = pine_specs[pi]
			var yaw: float = rng.randf_range(0.0, TAU)
			var sc: float = float(ps[3])
			var p_xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(float(ps[0]), float(ps[1]), float(ps[2])))
			p_mm.set_instance_transform(pi, p_xf)
		var p_mmi := MultiMeshInstance3D.new()
		p_mmi.name = "D1_NWPineRidge_MMI"
		p_mmi.multimesh = p_mm
		p_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p_mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		p_mmi.visibility_range_end = 195.0
		parent.add_child(p_mmi)


func _append_shaft_box(st: SurfaceTool, ctr: Vector3, sz: Vector3, uv_scale: float = 0.72) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var x0: float = ctr.x - hx
	var x1: float = ctr.x + hx
	var y0: float = ctr.y - hy
	var y1: float = ctr.y + hy
	var z0: float = ctr.z - hz
	var z1: float = ctr.z + hz
	var emit_quad := func(n: Vector3, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
		st.set_normal(n); st.set_uv(u0); st.add_vertex(p0)
		st.set_normal(n); st.set_uv(u1); st.add_vertex(p1)
		st.set_normal(n); st.set_uv(u2); st.add_vertex(p2)
		st.set_normal(n); st.set_uv(u0); st.add_vertex(p0)
		st.set_normal(n); st.set_uv(u2); st.add_vertex(p2)
		st.set_normal(n); st.set_uv(u3); st.add_vertex(p3)
	# +Z front
	emit_quad.call(Vector3(0, 0, 1), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1),
		Vector2(0, sz.y) * uv_scale, Vector2(0, 0), Vector2(sz.x, 0) * uv_scale, Vector2(sz.x, sz.y) * uv_scale)
	# -Z back
	emit_quad.call(Vector3(0, 0, -1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0),
		Vector2(0, sz.y) * uv_scale, Vector2(0, 0), Vector2(sz.x, 0) * uv_scale, Vector2(sz.x, sz.y) * uv_scale)
	# +X right
	emit_quad.call(Vector3(1, 0, 0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0),
		Vector2(0, sz.y) * uv_scale, Vector2(0, 0), Vector2(sz.z, 0) * uv_scale, Vector2(sz.z, sz.y) * uv_scale)
	# -X left
	emit_quad.call(Vector3(-1, 0, 0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1),
		Vector2(0, sz.y) * uv_scale, Vector2(0, 0), Vector2(sz.z, 0) * uv_scale, Vector2(sz.z, sz.y) * uv_scale)
	# +Y top
	emit_quad.call(Vector3(0, 1, 0), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1),
		Vector2(0, sz.z) * uv_scale, Vector2(0, 0), Vector2(sz.x, 0) * uv_scale, Vector2(sz.x, sz.z) * uv_scale)
	# -Y bottom
	emit_quad.call(Vector3(0, -1, 0), Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0),
		Vector2(0, sz.z) * uv_scale, Vector2(0, 0), Vector2(sz.x, 0) * uv_scale, Vector2(sz.x, sz.z) * uv_scale)


func _build_d2_smuggler_shaft_entrance(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.name = "D2_SmugglerShaftEntrance"
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	# 1. Weathered carved stone arch, buttresses, keystone & stone mound housing (1 draw call)
	var st_stone := SurfaceTool.new()
	st_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s_box: Array in [
		[Vector3(-1.22, 1.08, 0.05), Vector3(0.74, 2.16, 1.48)],   # left pilaster
		[Vector3( 1.22, 1.08, 0.05), Vector3(0.74, 2.16, 1.48)],   # right pilaster
		[Vector3(-1.86, 0.66, -0.25), Vector3(0.86, 1.32, 1.65)],  # left stepped cheek
		[Vector3( 1.86, 0.66, -0.25), Vector3(0.86, 1.32, 1.65)],  # right stepped cheek
		[Vector3(-2.46, 0.30, -0.45), Vector3(0.68, 0.60, 1.40)],  # left low curb buttress
		[Vector3( 2.46, 0.30, -0.45), Vector3(0.68, 0.60, 1.40)],  # right low curb buttress
		[Vector3( 0.0,  2.40, 0.05), Vector3(3.18, 0.50, 1.50)],   # stepped arch lintel
		[Vector3( 0.0,  2.78, 0.06), Vector3(3.46, 0.28, 1.64)],   # upper brow cornice
		[Vector3( 0.0,  2.44, 0.72), Vector3(0.52, 0.62, 0.26)],   # projecting keystone
		[Vector3( 0.0,  1.26, -0.78), Vector3(3.62, 2.52, 1.05)],  # rear masonry block
		[Vector3( 0.0,  0.88, -1.26), Vector3(4.80, 1.76, 1.12)],  # earthen rock backing
		[Vector3( 0.0,  0.07, 0.44), Vector3(2.68, 0.14, 1.56)],   # stone entrance sill
	]:
		_append_shaft_box(st_stone, s_box[0] as Vector3, s_box[1] as Vector3, 0.65)
	var stone_mesh: ArrayMesh = st_stone.commit()
	if stone_mesh != null and stone_mesh.get_surface_count() > 0:
		stone_mesh.surface_set_material(0, _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.82, 0.85, 0.79), false, false))
		var stone_mi := MeshInstance3D.new()
		stone_mi.name = "D2_SmugglerShaftStone_Mesh"
		stone_mi.mesh = stone_mesh
		stone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stone_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		stone_mi.visibility_range_end = 85.0
		root.add_child(stone_mi)
		_mats.mark_no_batch(stone_mi)

	# 2. Deep shadow recess inside tunnel mouth (1 draw call)
	var st_void := SurfaceTool.new()
	st_void.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_shaft_box(st_void, Vector3(0.0, 1.14, -0.18), Vector3(1.72, 2.02, 0.22), 1.0)
	var void_mesh: ArrayMesh = st_void.commit()
	if void_mesh != null and void_mesh.get_surface_count() > 0:
		var void_mat := StandardMaterial3D.new()
		void_mat.albedo_color = Color(0.020, 0.024, 0.036, 1.0)
		void_mat.roughness = 0.98
		void_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		void_mesh.surface_set_material(0, void_mat)
		var void_mi := MeshInstance3D.new()
		void_mi.name = "D2_SmugglerShaftVoid_Mesh"
		void_mi.mesh = void_mesh
		void_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		void_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		void_mi.visibility_range_end = 85.0
		root.add_child(void_mi)
		_mats.mark_no_batch(void_mi)

	# 3. Wrought-iron barred gate + riveted crossbars + brow timber brace (1 draw call)
	var st_grate := SurfaceTool.new()
	st_grate.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gx: float in [-0.64, -0.32, 0.0, 0.32, 0.64]:
		_append_shaft_box(st_grate, Vector3(gx, 1.08, 0.26), Vector3(0.075, 1.88, 0.075), 1.4)
	for gy: float in [0.56, 1.66]:
		_append_shaft_box(st_grate, Vector3(0.0, gy, 0.26), Vector3(1.70, 0.095, 0.095), 1.4)
	_append_shaft_box(st_grate, Vector3(0.0, 2.04, 0.32), Vector3(1.86, 0.16, 0.20), 1.2)
	_append_shaft_box(st_grate, Vector3(0.36, 1.12, 0.32), Vector3(0.22, 0.30, 0.06), 1.4)
	var grate_mesh: ArrayMesh = st_grate.commit()
	if grate_mesh != null and grate_mesh.get_surface_count() > 0:
		grate_mesh.surface_set_material(0, _mats.get_world_mat("curb_stone", Vector2.ONE, Color(0.18, 0.20, 0.24), false, false))
		var grate_mi := MeshInstance3D.new()
		grate_mi.name = "D2_SmugglerShaftGrate_Mesh"
		grate_mi.mesh = grate_mesh
		grate_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grate_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		grate_mi.visibility_range_end = 85.0
		root.add_child(grate_mi)
		_mats.mark_no_batch(grate_mi)

	var col_b := StaticBody3D.new()
	col_b.name = "D2_SmugglerShaft_Col"
	col_b.collision_layer = LAYER_SOLID
	col_b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.8, 2.7, 2.5)
	cs.shape = bx
	cs.position = Vector3(0.0, 1.35, -0.35)
	col_b.add_child(cs)
	root.add_child(col_b)
	_record_audit("d2_smuggler_shaft_entrance", "prop", pos, Vector3(4.8, 3.0, 2.8), pos.y, root)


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
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mi.visibility_range_end = 130.0
			mi.visibility_range_end_margin = 8.0
			if _r29_foliage_sh == null or mi.mesh == null:
				continue
			for si: int in range(mi.mesh.get_surface_count()):
				var sm: Material = mi.get_surface_override_material(si)
				if sm == null:
					sm = mi.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var shm: ShaderMaterial = sm as ShaderMaterial
					if shm.shader != null and ("r28_foliage_3d" in shm.shader.resource_path or "r29_foliage_3d" in shm.shader.resource_path):
						mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						var rid_k: int = shm.get_rid().get_id()
						if not _foliage_mat_cache.has(rid_k):
							var dup: ShaderMaterial = shm.duplicate() as ShaderMaterial
							dup.shader = _r29_foliage_sh
							dup.set_shader_parameter(&"wind_sway", minf(float(dup.get_shader_parameter(&"wind_sway")), 0.010))
							dup.set_shader_parameter(&"wind_speed", 0.85)
							var atex: Variant = dup.get_shader_parameter(&"albedo_tex")
							if atex is Texture2D and "pine" in (atex as Texture2D).resource_path:
								dup.set_shader_parameter(&"rim_strength", 0.04)
								dup.set_shader_parameter(&"backlight_strength", 0.20)
								dup.set_shader_parameter(&"roughness_base", 0.90)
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


func _make_flame_mat(albedo: Color, emission_col: Color, emission_energy: float, additive: bool = false) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED if additive else BaseMaterial3D.DEPTH_DRAW_ALWAYS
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
		var r0_jit: float = 1.0 + 0.16 * sin(float(i) * 2.1)
		var r1_jit: float = 1.0 + 0.16 * sin(float(i + 1) * 2.1)
		var b0: Vector3 = Vector3(cos(a0) * radius * r0_jit, 0.0, sin(a0) * radius * r0_jit)
		var b1: Vector3 = Vector3(cos(a1) * radius * r1_jit, 0.0, sin(a1) * radius * r1_jit)
		var m0: Vector3 = Vector3(cos(a0 + 0.14) * mid_r, mid_y, sin(a0 + 0.14) * mid_r)
		var m1: Vector3 = Vector3(cos(a1 + 0.14) * mid_r, mid_y, sin(a1 + 0.14) * mid_r)
		var n_mid: Vector3 = Vector3(cos((a0 + a1) * 0.5), 0.35, sin((a0 + a1) * 0.5)).normalized()
		st.set_normal(n_mid); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
		st.set_normal(n_mid); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(b1)
		st.set_normal(n_mid); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(m1)
		st.set_normal(n_mid); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
		st.set_normal(n_mid); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(m1)
		st.set_normal(n_mid); st.set_uv(Vector2(0.0, 0.5)); st.add_vertex(m0)
		st.set_normal(n_mid); st.set_uv(Vector2(0.0, 0.5)); st.add_vertex(m0)
		st.set_normal(n_mid); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(m1)
		st.set_normal(n_mid); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tip)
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


func _add_fire_gpu_particles(parent: Node3D, local_pos: Vector3, scale_f: float, flame_n: int, spark_n: int) -> void:
	if _fire_glow_tex == null:
		var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		for py: int in range(8):
			for px: int in range(8):
				var in_core: bool = px >= 2 and px <= 5 and py >= 2 and py <= 5
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, 1.0 if in_core else 0.0))
		_fire_glow_tex = ImageTexture.create_from_image(img)
	var px_flame_tex: Texture2D = _load_r42_tex("pixel_campfire_flame.png")
	var crv := Curve.new()
	crv.add_point(Vector2(0.0, 0.65)); crv.add_point(Vector2(0.28, 1.0)); crv.add_point(Vector2(1.0, 0.0))
	var crv_tex := CurveTexture.new(); crv_tex.curve = crv
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.94, 0.55, 0.0), Color(1.0, 0.78, 0.22, 0.95), Color(1.0, 0.42, 0.06, 0.78), Color(0.50, 0.12, 0.02, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.14, 0.62, 1.0])
	var grad_tex := GradientTexture1D.new(); grad_tex.gradient = grad
	for spec: Array in [
		[flame_n, 0.62, 0.16, 12.0, 0.75, 1.25, Vector2(0.32, 0.36) * scale_f, "CampfireFlameGP", px_flame_tex if px_flame_tex != null else _fire_glow_tex, false],
		[spark_n, 1.45, 0.26, 26.0, 1.25, 2.30, Vector2(0.065, 0.065) * scale_f, "CampfireEmberGP", _fire_glow_tex, true]
	]:
		var gp := GPUParticles3D.new()
		gp.name = str(spec[7]); gp.position = local_pos
		gp.amount = int(spec[0]); gp.lifetime = float(spec[1]); gp.preprocess = 1.6
		gp.emitting = true; gp.one_shot = false; gp.local_coords = true
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		gp.visibility_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5.0, 4.5, 5.0))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = float(spec[2]) * scale_f
		pm.direction = Vector3.UP; pm.spread = float(spec[3])
		pm.initial_velocity_min = float(spec[4]); pm.initial_velocity_max = float(spec[5])
		pm.gravity = Vector3(0.0, 0.38, 0.0)
		pm.scale_curve = crv_tex; pm.color_ramp = grad_tex
		var qm := QuadMesh.new(); qm.size = spec[6] as Vector2
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if bool(spec[9]) else BaseMaterial3D.BLEND_MODE_MIX
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = spec[8] as Texture2D
		qm.material = mat; gp.draw_pass_1 = qm; gp.process_material = pm
		parent.add_child(gp); _mats.mark_no_batch(gp)


func _load_r42_tex(fname: String) -> Texture2D:
	if _r42_tex_cache.has(fname):
		return _r42_tex_cache[fname] as Texture2D
	var res_p: String = "res://assets/round42/textures/" + fname
	var abs_p: String = ProjectSettings.globalize_path(res_p)
	var tex: Texture2D = null
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(res_p):
		tex = ResourceLoader.load(res_p) as Texture2D
	_r42_tex_cache[fname] = tex
	return tex


func _get_r42_d1_world_flagstone_mat() -> ShaderMaterial:
	if _r42_flagstone_mat != null:
		return _r42_flagstone_mat
	var ref_mat: Material = _mats.get_world_mat("r36_ruins_flagstone_weathered", Vector2.ONE, Color(0.98, 0.97, 0.92), false, false)
	var alb: Texture2D = null
	var nrm: Texture2D = null
	var rgh: Texture2D = null
	if ref_mat is ShaderMaterial:
		var sm_ref: ShaderMaterial = ref_mat as ShaderMaterial
		alb = sm_ref.get_shader_parameter("albedo_tex") as Texture2D
		nrm = sm_ref.get_shader_parameter("normal_tex") as Texture2D
		rgh = sm_ref.get_shader_parameter("rough_tex") as Texture2D
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.98, 0.97, 0.92);
varying vec3 v_world_pos;
varying vec3 v_world_normal;
void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 wuv = (abs(v_world_normal.y) > 0.55) ? (v_world_pos.xz * 0.25) : UV;
	vec3 col = texture(albedo_tex, wuv).rgb * tint;
	float wave = sin(v_world_pos.x * 0.13 + sin(v_world_pos.z * 0.11) * 1.4) * 0.5 + 0.5;
	col *= mix(vec3(0.95, 0.96, 0.93), vec3(1.03, 1.01, 0.97), wave);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, wuv).rgb;
	NORMAL_MAP_DEPTH = 0.65;
	ROUGHNESS = clamp(texture(rough_tex, wuv).r * 0.94, 0.42, 0.98);
	SPECULAR = 0.14;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if alb != null:
		sm.set_shader_parameter("albedo_tex", alb)
	if nrm != null:
		sm.set_shader_parameter("normal_tex", nrm)
	if rgh != null:
		sm.set_shader_parameter("rough_tex", rgh)
	_r42_flagstone_mat = sm
	return sm


func _get_r42_boss_sanctum_slate_mat() -> ShaderMaterial:
	var ref_mat: Material = _mats.get_world_mat("r36_ruins_flagstone_weathered", Vector2.ONE, Color(0.58, 0.63, 0.68), false, false)
	var alb: Texture2D = null
	var nrm: Texture2D = null
	var rgh: Texture2D = null
	if ref_mat is ShaderMaterial:
		var sm_ref: ShaderMaterial = ref_mat as ShaderMaterial
		alb = sm_ref.get_shader_parameter("albedo_tex") as Texture2D
		nrm = sm_ref.get_shader_parameter("normal_tex") as Texture2D
		rgh = sm_ref.get_shader_parameter("rough_tex") as Texture2D
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 v_world_pos;
varying vec3 v_world_normal;
void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 wuv = (abs(v_world_normal.y) > 0.55) ? (v_world_pos.xz * 0.25) : UV;
	vec3 raw = texture(albedo_tex, wuv).rgb;
	float luma = dot(raw, vec3(0.299, 0.587, 0.114));
	vec3 cool_slate = mix(vec3(luma), raw, 0.36) * vec3(0.52, 0.58, 0.66);
	float wave = sin(v_world_pos.x * 0.16 + cos(v_world_pos.z * 0.14) * 1.5) * 0.5 + 0.5;
	cool_slate *= mix(0.92, 1.06, wave);
	float ctr_d = length(v_world_pos.xz - vec2(-304.0, 0.0));
	float sanctum_vignette = mix(0.84, 1.0, smoothstep(4.0, 14.0, ctr_d));
	cool_slate *= sanctum_vignette;
	vec3 warm_flag = raw * vec3(0.98, 0.97, 0.92);
	float warm_wave = sin(v_world_pos.x * 0.13 + sin(v_world_pos.z * 0.11) * 1.4) * 0.5 + 0.5;
	warm_flag *= mix(vec3(0.95, 0.96, 0.93), vec3(1.03, 1.01, 0.97), warm_wave);
	float d_altar = length(v_world_pos.xz - vec2(-307.0, 0.0));
	float edge_warp = sin(v_world_pos.x * 0.43 + v_world_pos.z * 0.37) * 0.85 + cos(v_world_pos.x * 0.71 - v_world_pos.z * 0.63) * 0.45;
	float slate_w = 1.0 - smoothstep(10.8, 16.4, d_altar + edge_warp);
	ALBEDO = mix(warm_flag, cool_slate, slate_w);
	NORMAL_MAP = texture(normal_tex, wuv).rgb;
	NORMAL_MAP_DEPTH = mix(0.65, 0.70, slate_w);
	float r_base = texture(rough_tex, wuv).r;
	ROUGHNESS = clamp(mix(r_base * 0.94, r_base * 0.92, slate_w), 0.42, 0.98);
	SPECULAR = mix(0.14, 0.18, slate_w);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if alb != null:
		sm.set_shader_parameter("albedo_tex", alb)
	if nrm != null:
		sm.set_shader_parameter("normal_tex", nrm)
	if rgh != null:
		sm.set_shader_parameter("rough_tex", rgh)
	return sm


func _add_wind_motes_particles(
	parent: Node3D, node_name: String, local_pos: Vector3, extents: Vector3,
	amount: int, lifetime_s: float, col_a: Color, col_b: Color, orb_size: float = 0.18
) -> void:
	var orb_tex: Texture2D = _load_r42_tex("soft_wind_orb.png")
	if orb_tex == null:
		var mote_img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		mote_img.fill(Color(1.0, 1.0, 1.0, 1.0))
		orb_tex = ImageTexture.create_from_image(mote_img)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(col_a.r, col_a.g, col_a.b, 0.0),
		col_a,
		col_b,
		Color(col_b.r, col_b.g, col_b.b, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.18, 0.72, 1.0])
	var grad_tex := GradientTexture1D.new(); grad_tex.gradient = grad
	var gp := GPUParticles3D.new()
	gp.name = node_name
	gp.position = local_pos
	gp.amount = amount
	gp.lifetime = lifetime_s
	gp.preprocess = 2.4
	gp.emitting = true
	gp.one_shot = false
	gp.local_coords = true
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	gp.visibility_aabb = AABB(-extents - Vector3(1.0, 1.0, 1.0), extents * 2.0 + Vector3(2.0, 5.0, 2.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.22, 1.0, -0.12).normalized()
	pm.spread = 28.0
	pm.initial_velocity_min = 0.50
	pm.initial_velocity_max = 1.10
	pm.gravity = Vector3(0.0, 0.16, 0.0)
	pm.color_ramp = grad_tex
	var qm := QuadMesh.new()
	qm.size = Vector2(orb_size, orb_size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = orb_tex
	qm.material = mat
	gp.draw_pass_1 = qm
	gp.process_material = pm
	parent.add_child(gp)
	_mats.mark_no_batch(gp)


func _add_wind_ribbon_arcs(
	parent: Node3D, node_name: String, center_pos: Vector3, radius_m: float,
	height_span: float, width_m: float, count: int = 2
) -> void:
	var rib_tex: Texture2D = _load_r42_tex("wind_ribbon_arc.png")
	if rib_tex == null:
		return
	var r_mat := StandardMaterial3D.new()
	r_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	r_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	r_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	r_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	r_mat.albedo_texture = rib_tex
	r_mat.albedo_color = Color(0.88, 0.98, 1.0, 0.50)
	r_mat.emission_enabled = true
	r_mat.emission = Color(0.45, 0.92, 0.90)
	r_mat.emission_energy_multiplier = 0.95
	r_mat.emission_texture = rib_tex

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 24
	for ri: int in range(count):
		var a_start: float = float(ri) * (TAU / float(count)) - 0.55
		var a_end: float = a_start + PI * 1.15
		var r_cur: float = radius_m + (0.22 if ri % 2 == 1 else 0.0)
		for si: int in range(segs):
			var u0: float = float(si) / float(segs)
			var u1: float = float(si + 1) / float(segs)
			var a0: float = lerpf(a_start, a_end, u0)
			var a1: float = lerpf(a_start, a_end, u1)
			var y0: float = height_span * (0.12 + 0.85 * u0 + 0.08 * sin(u0 * PI * 2.0))
			var y1: float = height_span * (0.12 + 0.85 * u1 + 0.08 * sin(u1 * PI * 2.0))
			var b0 := Vector3(cos(a0) * r_cur, y0 - width_m * 0.5, sin(a0) * r_cur)
			var t0 := Vector3(cos(a0) * r_cur, y0 + width_m * 0.5, sin(a0) * r_cur)
			var b1 := Vector3(cos(a1) * r_cur, y1 - width_m * 0.5, sin(a1) * r_cur)
			var t1 := Vector3(cos(a1) * r_cur, y1 + width_m * 0.5, sin(a1) * r_cur)
			var n_mid := Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5)).normalized()
			_mats._emit_quad_uv(st, b0, t0, t1, b1, n_mid, Vector2(u0, 1.0), Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0))
	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = r_mat
	mi.position = center_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	_mats.mark_no_batch(mi)


func _build_wind_altar_arena_ring(parent: Node3D) -> void:
	# 1. Analytical GLSL Wind-Seal Altar Floor Mandala (infinite sharpness smoothstep rings, zero pixelation!)
	var m_sh: Shader = ResourceLoader.load("res://shaders/round42/r42_wind_mandala.gdshader") as Shader
	var m_mat := ShaderMaterial.new()
	if m_sh != null:
		m_mat.shader = m_sh
		m_mat.set_shader_parameter("cyan_glow", Color(0.36, 0.94, 0.96))
		m_mat.set_shader_parameter("bronze_inlay", Color(0.92, 0.76, 0.38))
		m_mat.set_shader_parameter("slate_aura", Color(0.10, 0.34, 0.42))
		m_mat.set_shader_parameter("anim_speed", 0.22)
		m_mat.set_shader_parameter("overall_alpha", 0.92)
	m_mat.render_priority = 1
	var m_plane := PlaneMesh.new()
	m_plane.size = Vector2(15.8, 15.8)
	var m_mi := MeshInstance3D.new()
	m_mi.name = "D1_WindAltarMandala"
	m_mi.mesh = m_plane
	m_mi.material_override = m_mat
	m_mi.position = Vector3(PLAZA_CENTER.x, PLAZA_TOP_Y + 0.015, PLAZA_CENTER.y)
	m_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m_mi.visibility_range_end = 95.0
	parent.add_child(m_mi)
	_mats.mark_no_batch(m_mi)

	# 2. Towering Ancient Weathered Slate Colonnade Pillars & Rear Sanctuary Walls around r = 17.55m (screens farm & cottage behind Boss!)
	var rune_mat: ShaderMaterial = _mats.get_world_mat(
		"window_warm_leaded", Vector2.ONE, Color(0.38, 0.90, 0.92),
		false, false, 0.62, Color(0.28, 0.78, 0.82)
	)
	_siphon_glow_nodes.append({"mat": rune_mat, "phase": 1.1, "base": 0.56, "amp": 0.14})
	var pillar_specs: Array[Array] = [
		[-44.0,  true,  3.25],
		[-70.0,  false, 2.05],
		[-98.0,  true,  3.60],
		[-124.0, true,  4.45],
		[-148.0, true,  4.65],
		[-168.0, true,  4.85],
		[162.0,  true,  4.60],
		[136.0,  true,  4.25],
		[112.0,  false, 2.55],
		[92.0,   true,  3.35],
		[66.0,   false, 2.00],
		[40.0,   true,  3.25],
	]
	var slate_stone_tint := Color(0.66, 0.71, 0.76)
	var slate_cap_tint := Color(0.72, 0.76, 0.80)
	var r_rim: float = 17.55
	for pi: int in range(pillar_specs.size()):
		var ps: Array = pillar_specs[pi]
		var ang_deg: float = float(ps[0])
		var tall: bool = bool(ps[1])
		var h_sh: float = float(ps[2])
		var ar: float = deg_to_rad(ang_deg)
		var rp: Vector3 = Vector3(PLAZA_CENTER.x + cos(ar) * r_rim, PLAZA_TOP_Y, PLAZA_CENTER.y + sin(ar) * r_rim)
		var col_n: Node3D = Node3D.new()
		col_n.name = "D1_ArenaColonnade_%d" % pi
		col_n.position = rp
		col_n.rotation_degrees.y = -ang_deg
		parent.add_child(col_n)
		_mats.add_solid_cylinder(col_n, "Plinth", Vector3(0.0, -0.02, 0.0), 0.78, 0.44, "curb_stone", 8, 1.8, slate_cap_tint, LAYER_SOLID, true)
		_mats.add_solid_cylinder(col_n, "Shaft", Vector3(0.0, 0.42, 0.0), 0.48, h_sh, "r36_ruins_carved_stone", 10, 2.0, slate_stone_tint, LAYER_SOLID, true)
		var band_mi := MeshInstance3D.new()
		band_mi.name = "RuneCollar"
		band_mi.mesh = _mats._build_uv_box_mesh(Vector3(1.02, 0.12, 1.02), 1.0, 1.0, rune_mat)
		band_mi.position = Vector3(0.0, 0.42 + h_sh * 0.56, 0.0)
		band_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		col_n.add_child(band_mi)
		_mats.mark_no_batch(band_mi)
		if tall:
			_mats.add_solid_cylinder(col_n, "Capital", Vector3(0.0, 0.42 + h_sh, 0.0), 0.68, 0.30, "curb_stone", 8, 1.8, slate_cap_tint, LAYER_SOLID, true)
			_mats.add_solid_prop_box(col_n, "ArchitraveStub", Vector3(0.0, 0.42 + h_sh + 0.42, 0.0), Vector3(1.24, 0.38, 1.95), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, slate_stone_tint, 0, true)
		else:
			_mats.add_solid_prop_box(col_n, "BrokenMossCrown", Vector3(0.08, 0.42 + h_sh + 0.12, -0.06), Vector3(0.74, 0.24, 0.68), Vector3(5.0, 22.0, -7.0), "water_stone_moss", 1.6, Color(0.62, 0.72, 0.64), 0, true)

	# Carved stone balustrades & taller rear sanctuary colonnade wall panels (keeps east & side passages wide open!)
	for seg_spec: Array in [
		[-44.0, -70.0, 0.68], [-70.0, -98.0, 0.68],
		[92.0, 66.0, 0.68], [66.0, 40.0, 0.68],
		[-124.0, -148.0, 2.45], [-148.0, -168.0, 2.75], [-168.0, 162.0, 2.85], [162.0, 136.0, 2.55], [136.0, 112.0, 1.65],
	]:
		var a0: float = deg_to_rad(float(seg_spec[0]))
		var a1: float = deg_to_rad(float(seg_spec[1]))
		var wall_h: float = float(seg_spec[2])
		var p0: Vector3 = Vector3(PLAZA_CENTER.x + cos(a0) * r_rim, PLAZA_TOP_Y, PLAZA_CENTER.y + sin(a0) * r_rim)
		var p1: Vector3 = Vector3(PLAZA_CENTER.x + cos(a1) * r_rim, PLAZA_TOP_Y, PLAZA_CENTER.y + sin(a1) * r_rim)
		var dvec: Vector3 = p1 - p0
		var span: float = Vector2(dvec.x, dvec.z).length()
		var mid: Vector3 = (p0 + p1) * 0.5
		var byaw: float = rad_to_deg(atan2(-dvec.z, dvec.x))
		_mats.add_solid_prop_box(parent, "D1_ArenaBalustrade_%d" % int(absf(float(seg_spec[0]))), mid + Vector3(0.0, wall_h * 0.5, 0.0), Vector3(maxf(0.8, span - 1.25), wall_h, 0.54), Vector3(0.0, byaw, 0.0), "r36_ruins_carved_stone", 2.4, slate_stone_tint, LAYER_SOLID, true)
		_mats.add_solid_prop_box(parent, "D1_ArenaBalustradeCap_%d" % int(absf(float(seg_spec[0]))), mid + Vector3(0.0, wall_h + 0.11, 0.0), Vector3(maxf(0.9, span - 1.10), 0.22, 0.68), Vector3(0.0, byaw, 0.0), "curb_stone", 2.0, slate_cap_tint, 0, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Dense dark cypress screen strictly outside r >= 19.6m colonnade wall (blocks cottage wall behind Boss while keeping Mill loft/sails visible in cam06!)
	var screen_xfs: Array[Transform3D] = []
	var screen_cols: Array[Color] = []
	for scr_pt: Array in [
		[Vector3(-321.4, MID_Y, -9.2), 1.24], [Vector3(-322.8, MID_Y, -5.6), 1.34],
		[Vector3(-324.0, MID_Y, -1.8), 1.44], [Vector3(-323.8, MID_Y,  2.8), 1.38],
		[Vector3(-322.2, MID_Y,  7.4), 1.28], [Vector3(-326.8, MID_Y, -7.8), 1.46],
		[Vector3(-327.6, MID_Y, -3.2), 1.52], [Vector3(-327.6, MID_Y,  1.6), 1.54],
		[Vector3(-326.4, MID_Y,  6.2), 1.42], [Vector3(-315.8, MID_Y, -17.2), 1.18],
	]:
		var bs := Basis(Vector3.UP, (scr_pt[0] as Vector3).z * 0.9).scaled(Vector3.ONE * float(scr_pt[1]))
		screen_xfs.append(Transform3D(bs, scr_pt[0] as Vector3))
		screen_cols.append(Color(0.58, 0.68, 0.58))
	Tree3DLibrary.add_3d_grove_multimesh(parent, _mats, "D1_SanctumCypressScreen_MMI", "cypress", screen_xfs, screen_cols, 110.0, false)

	# 3. Overturned Ancient Bronze Turbine & Gear Wreckage raised onto weathered slate plinth bases (cam08)
	var bronze_tex: Texture2D = _load_r42_tex("bronze_organ_pipe_pixel.png")
	var bronze_mat := StandardMaterial3D.new()
	if bronze_tex != null:
		bronze_mat.albedo_texture = bronze_tex
	bronze_mat.albedo_color = Color(0.96, 0.92, 0.82)
	bronze_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bronze_mat.metallic = 0.65
	bronze_mat.roughness = 0.34
	for w_spec: Array in [
		["D1_TurbineWreck_NW", Vector3(-316.2, PLAZA_TOP_Y, -9.6), Vector3(14.0, 32.0, -24.0), 1.15],
		["D1_TurbineWreck_SW", Vector3(-313.0, PLAZA_TOP_Y,  8.1), Vector3(-16.0, -44.0, 18.0), 0.95],
	]:
		var base_p: Vector3 = w_spec[1] as Vector3
		var sc_w: float = float(w_spec[3])
		_mats.add_solid_prop_box(
			parent, str(w_spec[0]) + "_StonePlinth",
			base_p + Vector3(0.0, 0.14, 0.0), Vector3(2.45 * sc_w, 0.30, 2.45 * sc_w),
			Vector3(0.0, float((w_spec[2] as Vector3).y) * 0.5, 0.0), "curb_stone", 1.8,
			slate_cap_tint, LAYER_SOLID, true
		)
		var wn := Node3D.new()
		wn.name = str(w_spec[0])
		wn.position = base_p + Vector3(0.0, 0.44, 0.0)
		wn.rotation_degrees = w_spec[2] as Vector3
		parent.add_child(wn)
		var gear_mesh := CylinderMesh.new()
		gear_mesh.top_radius = 1.08 * sc_w
		gear_mesh.bottom_radius = 1.16 * sc_w
		gear_mesh.height = 0.34 * sc_w
		gear_mesh.radial_segments = 12
		var gear_mi := MeshInstance3D.new()
		gear_mi.name = "BronzeGearRim"
		gear_mi.mesh = gear_mesh
		gear_mi.material_override = bronze_mat
		gear_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		wn.add_child(gear_mi)
		_mats.mark_no_batch(gear_mi)
		var hub_mesh := CylinderMesh.new()
		hub_mesh.top_radius = 0.36 * sc_w
		hub_mesh.bottom_radius = 0.42 * sc_w
		hub_mesh.height = 1.25 * sc_w
		hub_mesh.radial_segments = 10
		var hub_mi := MeshInstance3D.new()
		hub_mi.name = "BrokenTurbineAxle"
		hub_mi.mesh = hub_mesh
		hub_mi.material_override = bronze_mat
		hub_mi.position = Vector3(0.0, 0.35 * sc_w, 0.0)
		wn.add_child(hub_mi)
		_mats.mark_no_batch(hub_mi)
		_mats.add_world_collider_box(wn, "Col", Vector3(0.0, 0.30, 0.0), Vector3(2.2 * sc_w, 0.85, 2.2 * sc_w), 0.0, LAYER_SOLID, true)

	# 4. Dramatic Altar Rim Lighting + Descending Cyan-Gold Wind-Vein Vertical Light Shaft + Swirling Wind Ribbons
	for al_spec: Array in [
		["ArenaRimLight_Cyan", Vector3(PLAZA_CENTER.x - 6.8, PLAZA_TOP_Y + 3.2, -4.4), Color("#46ECEC"), 4.20, 15.0],
		["ArenaRimLight_Gold", Vector3(PLAZA_CENTER.x - 6.4, PLAZA_TOP_Y + 3.6,  4.4), Color("#FFB048"), 4.40, 15.0],
	]:
		var al := OmniLight3D.new()
		al.name = str(al_spec[0])
		al.position = al_spec[1] as Vector3
		al.light_color = al_spec[2] as Color
		al.light_energy = float(al_spec[3])
		al.omni_range = float(al_spec[4])
		al.omni_attenuation = 1.05
		al.shadow_enabled = false
		parent.add_child(al)
		_register_light(al, true, 0.10, (al_spec[1] as Vector3).z)
	var sh_beam: Shader = ResourceLoader.load("res://shaders/round41/r41_sunbeam_shaft.gdshader") as Shader
	if sh_beam != null:
		for sb_spec: Array in [
			["ArenaWindVeinShaft_Backlight", 1.55, 4.60, 13.5, Color(0.54, 0.94, 0.92), 0.09, Vector3(PLAZA_CENTER.x - 5.8, PLAZA_TOP_Y + 6.6, 0.0)],
		]:
			var sb_mat := ShaderMaterial.new()
			sb_mat.shader = sh_beam
			sb_mat.set_shader_parameter("ray_color", sb_spec[4] as Color)
			sb_mat.set_shader_parameter("intensity", float(sb_spec[5]))
			sb_mat.set_shader_parameter("dust_shimmer", 0.42)
			sb_mat.set_shader_parameter("near_fade_start", 1.5)
			sb_mat.set_shader_parameter("near_fade_end", 4.5)
			var sb_cyl := CylinderMesh.new()
			sb_cyl.top_radius = float(sb_spec[1])
			sb_cyl.bottom_radius = float(sb_spec[2])
			sb_cyl.height = float(sb_spec[3])
			sb_cyl.radial_segments = 18
			sb_cyl.cap_top = false
			sb_cyl.cap_bottom = false
			var sb_mi := MeshInstance3D.new()
			sb_mi.name = str(sb_spec[0])
			sb_mi.mesh = sb_cyl
			sb_mi.material_override = sb_mat
			sb_mi.position = sb_spec[6] as Vector3
			sb_mi.rotation_degrees = Vector3(0.0, 0.0, -7.5)
			sb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sb_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			sb_mi.visibility_range_end = 110.0
			parent.add_child(sb_mi)
			_mats.mark_no_batch(sb_mi)
	_add_wind_ribbon_arcs(parent, "ArenaWindRibbons", Vector3(PLAZA_CENTER.x, PLAZA_TOP_Y + 0.14, PLAZA_CENTER.y), 9.2, 1.55, 0.30, 3)
	_add_wind_motes_particles(parent, "ArenaWindDustGP", Vector3(PLAZA_CENTER.x, PLAZA_TOP_Y + 1.0, PLAZA_CENTER.y), Vector3(11.5, 0.9, 11.0), 22, 3.6, Color(0.56, 0.96, 0.95, 0.82), Color(0.98, 0.86, 0.44, 0.86), 0.22)


func _build_d1_distant_pixel_ridges(parent: Node3D) -> void:
	# Soft low rolling meadow mounds + dense multi-layered Mediterranean tree groves & hedgerows (ZERO angular pyramid cones!)
	var mound_mat: Material = _get_r41_d1_terrain_mat()
	var mound_mesh := SphereMesh.new()
	mound_mesh.radius = 0.5
	mound_mesh.height = 1.0
	mound_mesh.radial_segments = 14
	mound_mesh.rings = 8
	for hm: Array in [
		["D1_RollingMeadowHill_SW1", Vector3(-268.0, MID_Y - 1.2,  52.0), Vector3(38.0, 4.8, 24.0), -12.0],
		["D1_RollingMeadowHill_SW2", Vector3(-308.0, MID_Y - 1.1,  54.0), Vector3(44.0, 5.6, 28.0),  10.0],
		["D1_RollingMeadowHill_SW3", Vector3(-344.0, MID_Y - 1.1,  48.0), Vector3(40.0, 5.4, 28.0), -16.0],
		["D1_RollingMeadowHill_NW1", Vector3(-262.0, MID_Y - 1.2, -52.0), Vector3(38.0, 4.6, 24.0),  14.0],
		["D1_RollingMeadowHill_NW2", Vector3(-302.0, MID_Y - 1.1, -55.0), Vector3(46.0, 5.8, 28.0),  -8.0],
		["D1_RollingMeadowHill_NW3", Vector3(-342.0, MID_Y - 1.1, -50.0), Vector3(42.0, 5.4, 26.0),  18.0],
		["D1_RollingMeadowHill_W1",  Vector3(-350.0, MID_Y - 1.0, -20.0), Vector3(28.0, 5.2, 32.0),   6.0],
		["D1_RollingMeadowHill_W2",  Vector3(-350.0, MID_Y - 1.0,  18.0), Vector3(28.0, 5.0, 32.0),  -8.0],
	]:
		var hm_mi := MeshInstance3D.new()
		hm_mi.name = str(hm[0])
		hm_mi.mesh = mound_mesh
		hm_mi.position = hm[1] as Vector3
		hm_mi.scale = hm[2] as Vector3
		hm_mi.rotation_degrees.y = float(hm[3])
		hm_mi.material_override = mound_mat
		hm_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hm_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		hm_mi.visibility_range_end = 240.0
		parent.add_child(hm_mi)
		_mats.mark_no_batch(hm_mi)

	# Dense batched MultiMesh Mediterranean groves & shrub hedgerows closing cam06 left-fence void + cam07/cam08 horizons!
	var rng := RandomNumberGenerator.new()
	rng.seed = 42608
	var forest_bands: Array[Array] = [
		# South-West & South outside fence (closes empty flat grass void at cam06 x=0..380, y=280..380!)
		[-354.0, -252.0,  28.0,  56.0],
		[-348.0, -276.0,  22.0,  36.0],
		# North outside fence behind Stele & Mill (cam06 right + cam07 background)
		[-354.0, -248.0, -58.0, -34.0],
		# Upper-right meadow slope behind Organ Stele (fills bare green cam07 top-right slope)
		[-276.0, -248.0, -44.0, -27.5],
		# West horizon forest screen behind Boss clearing (cam08)
		[-356.0, -335.0, -44.0,  44.0],
	]
	var pal: Array[Color] = [
		Color(0.74, 0.82, 0.70),
		Color(0.69, 0.78, 0.67),
		Color(0.77, 0.85, 0.72),
		Color(0.94, 0.87, 0.68),
	]
	for sp_spec: Array in [
		["cypress", 30, 0.96, 1.56],
		["pine",    26, 0.88, 1.44],
		["pine_c",  22, 0.78, 1.28],
		["oak",     22, 0.84, 1.32],
		["shrub",   38, 0.95, 1.65],
	]:
		var kind_k: String = str(sp_spec[0])
		var cnt_k: int = int(sp_spec[1])
		var xfs: Array[Transform3D] = []
		var cols: Array[Color] = []
		for ti: int in range(cnt_k):
			var b: Array = forest_bands[ti % forest_bands.size()]
			var tx: float = rng.randf_range(float(b[0]), float(b[1]))
			var tz: float = rng.randf_range(float(b[2]), float(b[3]))
			# Keep inner Siphon, Chest_03/04, and circular plaza clear
			if Vector2(tx - PLAZA_CENTER.x, tz - PLAZA_CENTER.y).length() < 20.5:
				tz += (16.0 if tz >= 0.0 else -16.0)
			if Vector2(tx - (-312.0), tz - 13.0).length() < 9.5 or Vector2(tx - (-318.0), tz - 17.5).length() < 6.5:
				tz = rng.randf_range(29.0, 52.0)
			var sc: float = rng.randf_range(float(sp_spec[2]), float(sp_spec[3]))
			var bs := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc)
			xfs.append(Transform3D(bs, Vector3(tx, MID_Y - 0.06, tz)))
			cols.append(pal[3] if (kind_k == "oak" and ti % 2 == 0) else pal[ti % 3])
		Tree3DLibrary.add_3d_grove_multimesh(parent, _mats, "D1_Grove_%s_MMI" % kind_k, kind_k, xfs, cols, 145.0, false)
