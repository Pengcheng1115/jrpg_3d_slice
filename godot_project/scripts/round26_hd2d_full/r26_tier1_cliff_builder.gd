extends Node3D
class_name R26Tier1CliffBuilder

## Round 26 Tier 1 (+12m Cliffside Mid-Town, Monumental 7-Arch Stone Viaduct Bridge,
## West Cliff Gatehouse, 6 Stilted Hanging Cliff Houses, Cascading Waterfall,
## Central Ceremonial Double-Flight Grand Stairway +12m -> +18m -> +24m,
## Interactive AnimatableBody3D Windbell Mechanical Elevator 0m <-> +12m <-> +24m,
## and +24m East Cliff Elevator Walkway connecting cleanly to East Market Arcade).
## Strictly honors r26_city_contract.json -> tiers.tier1_mid_cliff & elevator_shaft.

const R26Mats := preload("res://scripts/round26_hd2d_full/r26_hd2d_materials.gd")
const R26Props3D := preload("res://scripts/round26_hd2d_full/r26_prop_3d_library.gd")

const ELEV_X := 22.0
const ELEV_Z := 46.0
const ELEV_STOPS := [
	{"idx": 0, "y": 0.0,  "label": "0m 河港商业码头",  "exit_pos": Vector3(18.5, 0.0,  46.0)},
	{"idx": 1, "y": 12.0, "label": "+12m 崖壁中城栈道", "exit_pos": Vector3(18.5, 12.0, 46.0)},
	{"idx": 2, "y": 24.0, "label": "+24m 台地拱廊主城", "exit_pos": Vector3(18.5, 24.0, 46.0)},
]
const ELEV_SPEED_MPS := 5.6

var _mats: R26Mats = null
var _root: Node3D = null
var _water_mats: Array[ShaderMaterial] = []
var _windbell_pivots: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []
var _mist_puffs: Array[Dictionary] = []
var _anim_t: float = 0.0

# Mechanical Elevator state
var _elev_body: AnimatableBody3D = null
var _elev_gears: Array[Node3D] = []
var _elev_car_gate: Node3D = null
var _elev_stop_gates: Array[Node3D] = []
var _elev_current_stop: int = 0
var _elev_target_stop: int = 0
var _elev_y: float = 0.0
var _elev_moving: bool = false
var _elev_progress: float = 1.0
var _elev_call_anchors: Array[Dictionary] = []

var _shop_anchors: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []


func build(parent: Node3D, mats: R26Mats) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "Tier1_CliffMidTownAndElevator"
	parent.add_child(_root)

	_build_terraced_cliff_massif()
	_build_tier1_cliff_decks_and_promenade()
	_build_7arch_viaduct_and_gatehouse()
	_build_6_hanging_cliff_houses()
	_build_cascading_waterfall()
	_build_central_ceremonial_stairs()
	_build_mechanical_elevator_and_east_skywalk()
	_register_anchors()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_water_mats.clear()
	_windbell_pivots.clear()
	_lantern_lights.clear()
	_mist_puffs.clear()
	_elev_body = null
	_elev_gears.clear()
	_elev_car_gate = null
	_elev_stop_gates.clear()
	_elev_current_stop = 0
	_elev_target_stop = 0
	_elev_y = 0.0
	_elev_moving = false
	_elev_progress = 1.0
	_elev_call_anchors.clear()
	_shop_anchors.clear()
	_npc_anchors.clear()
	_audit_items.clear()
	_anim_t = 0.0


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return []


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_elevator_call_anchors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in _elev_call_anchors:
		var d := (a as Dictionary).duplicate(true)
		if str(d.get("kind", "")) == "elevator_panel":
			d["pos"] = Vector3(ELEV_X + 1.15, _elev_y, ELEV_Z - 1.25)
		out.append(d)
	return out


func call_elevator_to_stop(stop_idx: int) -> void:
	var clamped := clampi(stop_idx, 0, ELEV_STOPS.size() - 1)
	if clamped == _elev_current_stop and not _elev_moving:
		return
	_elev_target_stop = clamped
	_elev_moving = true
	_elev_progress = 0.0


func get_elevator_state() -> Dictionary:
	var cpos := Vector3(ELEV_X, _elev_y, ELEV_Z)
	return {
		"current_stop": _elev_current_stop,
		"current_stop_idx": _elev_current_stop,
		"target_stop": _elev_target_stop,
		"target_stop_idx": _elev_target_stop,
		"moving": _elev_moving,
		"is_moving": _elev_moving,
		"platform_y": _elev_y,
		"car_y": _elev_y,
		"platform_pos": cpos,
		"car_center": cpos,
		"platform_body": _elev_body,
		"car_body": _elev_body,
		"stops": ELEV_STOPS,
		"progress": _elev_progress,
	}


func is_pos_on_elevator(pos: Vector3) -> bool:
	return (
		absf(pos.x - ELEV_X) <= 1.95
		and absf(pos.z - ELEV_Z) <= 1.95
		and absf(pos.y - _elev_y) <= 1.45
	)


func step_animations(dt: float) -> void:
	_anim_t += dt
	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("u_anim_time", _anim_t)

	for wb in _windbell_pivots:
		var node := wb["node"] as Node3D
		if node != null and is_instance_valid(node):
			var ph := float(wb["phase"])
			node.rotation.z = sin(_anim_t * 2.2 + ph) * 0.08
			node.rotation.x = cos(_anim_t * 1.7 + ph * 1.3) * 0.04

	for ll in _lantern_lights:
		var ol := ll["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			var base_e := float(ll["base_energy"])
			var ph := float(ll["phase"])
			ol.light_energy = base_e * (0.94 + 0.06 * sin(_anim_t * 4.4 + ph))

	for mp in _mist_puffs:
		var node := mp["node"] as Node3D
		if node != null and is_instance_valid(node):
			var bp := mp["base_pos"] as Vector3
			var ph := float(mp["phase"])
			node.position = bp + Vector3(
				sin(_anim_t * 0.9 + ph) * 0.30,
				absf(sin(_anim_t * 0.75 + ph)) * 0.40,
				cos(_anim_t * 0.8 + ph) * 0.22
			)

	_step_elevator(dt)


func _step_elevator(dt: float) -> void:
	if _elev_body == null or not is_instance_valid(_elev_body):
		return

	var target_y := float((ELEV_STOPS[_elev_target_stop] as Dictionary)["y"])
	var start_y := float((ELEV_STOPS[_elev_current_stop] as Dictionary)["y"])
	if _elev_moving:
		var dy := target_y - _elev_y
		var step := ELEV_SPEED_MPS * dt
		if absf(dy) <= maxf(0.02, step):
			_elev_y = target_y
			_elev_current_stop = _elev_target_stop
			_elev_moving = false
			_elev_progress = 1.0
		else:
			_elev_y += signf(dy) * step
			var span := maxf(0.1, absf(target_y - start_y))
			_elev_progress = clampf(absf(_elev_y - start_y) / span, 0.0, 1.0)
	else:
		_elev_y = target_y

	_elev_body.position = Vector3(ELEV_X, _elev_y, ELEV_Z)

	# Spin brass elevator gears (faster while lifting, gentle idle clockwork spin)
	var gear_spd := 72.0 if _elev_moving else 10.0
	for gi in range(_elev_gears.size()):
		var gnode := _elev_gears[gi]
		if gnode != null and is_instance_valid(gnode):
			var dir_s := 1.0 if (gi % 2 == 0) else -1.0
			gnode.rotate_z(deg_to_rad(gear_spd * dir_s) * dt)

	# Safety gates: open cleanly at docked stop so player walks straight on/off, closed while moving!
	if _elev_car_gate != null and is_instance_valid(_elev_car_gate):
		var want_car_y := 1.92 if not _elev_moving else 0.0
		_elev_car_gate.position.y = lerpf(_elev_car_gate.position.y, want_car_y, clampf(dt * 12.0, 0.0, 1.0))

	for si in range(_elev_stop_gates.size()):
		var sg := _elev_stop_gates[si]
		if sg != null and is_instance_valid(sg):
			var stop_y := float((ELEV_STOPS[si] as Dictionary)["y"])
			var open_here := (not _elev_moving) and (_elev_current_stop == si)
			var want_y := stop_y + (2.05 if open_here else 0.0)
			sg.position.y = lerpf(sg.position.y, want_y, clampf(dt * 12.0, 0.0, 1.0))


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


func _make_group(gname: String) -> Node3D:
	var n := Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


func _add_water_quad(
	parent: Node3D,
	w_name: String,
	center_pos: Vector3,
	size_xz: Vector2,
	radial: bool,
	flow_dir: Vector2,
	px_density: float,
	foam_w: float,
	alpha: float = 0.90
) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size_xz
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	var mat := _mats.get_water_mat(radial, flow_dir, px_density, foam_w, not radial, alpha)
	_water_mats.append(mat)

	var mi := MeshInstance3D.new()
	mi.name = w_name
	mi.mesh = pm
	mi.material_override = mat
	mi.position = center_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


func _add_lantern(parent: Node3D, l_name: String, base_pos: Vector3, energy: float = 1.35, range_m: float = 9.0, phase: float = 0.0, audit_it: bool = true) -> void:
	var g := Node3D.new()
	g.name = l_name
	g.position = base_pos
	parent.add_child(g)

	_mats.add_textured_box(g, "Plinth", Vector3(0.0, 0.22, 0.0), Vector3(0.38, 0.44, 0.38), "stone_foundation", 2.0, Color.WHITE, true, 2)
	_mats.add_cylinder_pillar(g, "Post", Vector3(0.0, 0.44, 0.0), 0.09, 2.65, "timber_beam_dark", 8, 2.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "Arm", Vector3(0.0, 3.00, 0.0), Vector3(0.46, 0.12, 0.14), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
	R26Props3D.add_3d_lantern(g, _mats, "Lantern3D", Vector3(0.0, 2.45, 0.0), 0.46, 0.56, 1.45, true)

	var ol := OmniLight3D.new()
	ol.name = "WarmLampLight"
	ol.position = Vector3(0.0, 2.75, 0.0)
	ol.light_color = Color("#FFD288")
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	g.add_child(ol)
	_lantern_lights.append({"light": ol, "base_energy": energy, "phase": phase})
	if audit_it:
		_record_audit(l_name, "prop", base_pos, Vector3(0.42, 3.1, 0.42), base_pos.y, g)


func _add_hanging_windbell(parent: Node3D, b_name: String, pivot_pos: Vector3, phase: float) -> void:
	var pivot := Node3D.new()
	pivot.name = b_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_mats.mark_no_batch(pivot)
	var c := _mats.add_textured_box(pivot, "Cord", Vector3(0.0, -0.14, 0.0), Vector3(0.04, 0.28, 0.04), "timber_beam_dark", 2.0, Color.WHITE, false, 2, false)
	var b := _mats.add_textured_box(pivot, "BellBody", Vector3(0.0, -0.34, 0.0), Vector3(0.18, 0.20, 0.18), "wood_oak_furniture", 1.0, Color(1.18, 0.92, 0.44), false, 2, false)
	var t := _mats.add_textured_box(pivot, "Tag", Vector3(0.0, -0.56, 0.0), Vector3(0.09, 0.24, 0.02), "awning_red_cream", 1.0, Color.WHITE, false, 2, false)
	_mats.set_node_cast_shadow(c, false)
	_mats.set_node_cast_shadow(b, false)
	_mats.set_node_cast_shadow(t, false)
	_mats.consolidate_rigid_group(pivot)
	_windbell_pivots.append({"node": pivot, "phase": phase})


func _build_terraced_cliff_massif() -> void:
	var g := _make_group("Tier1_TerracedSandstoneCliff")

	# Lower Cliff Strata (0m -> +11.0m) strictly UNDER +12m deck bottom (11.3m) and recessed at Z<=42.5
	# so 0m Elevator Alcove (16..20, 42.5..44) is carved cleanly and ZERO rock pokes above +12m floor!
	_mats.add_textured_box(g, "LowerCliffCore", Vector3(0.0, 5.5, 31.25), Vector3(39.0, 11.0, 22.5), "cliff_rock_strata", 6.0, Color.WHITE, true, 2)
	# Grounded 0m -> +11.85m North Mountain Base beneath Tier 2/3 (Z <= 19.8, strictly North of +12m decks!)
	_mats.add_textured_box(g, "MountainBaseCliff_North", Vector3(1.15, 4.925, -23.35), Vector3(72.7, 13.85, 86.3), "cliff_rock_strata", 8.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "LowerCliffWestFlank", Vector3(-27.0, 4.5, 23.0), Vector3(15.2, 13.0, 6.4), "cliff_rock_strata", 6.0, Color.WHITE, true, 2)
	var west_buttresses := [
		[Vector3(-35.6, 4.6,  14.0), Vector3(4.6, 13.2, 14.0),  4.0, "cliff_rock_strata"],
		[Vector3(-35.4, 5.6,  -3.0), Vector3(4.8, 15.2, 16.0), -3.0, "water_stone_moss"],
		[Vector3(-35.2, 5.8, -21.0), Vector3(5.0, 15.6, 18.0),  5.0, "cliff_rock_strata"],
		[Vector3(-34.8, 5.4, -38.0), Vector3(5.2, 14.8, 16.0), -4.0, "water_stone_moss"],
	]
	for wbi in range(west_buttresses.size()):
		var wb: Array = west_buttresses[wbi]
		_mats.add_rotated_textured_box(g, "WestCanyonButtress_%d" % wbi, wb[0] as Vector3, wb[1] as Vector3, float(wb[2]), str(wb[3]), 6.0, Color(0.95, 0.93, 0.90), true, 2)

	# Rugged stepped rocky outcrops strictly clamped <= 9.2m under the +12m deck (ZERO grass caps or shrubs under deck!)
	var lower_outcrops := [
		[Vector3(-15.5, 4.2, 43.2), Vector3(7.5,  8.4, 3.8),  6.0, "cliff_rock_strata"],
		[Vector3(-8.5,  4.4, 42.6), Vector3(7.0,  8.8, 4.2), -4.0, "water_stone_moss"],
		[Vector3(-1.5,  4.5, 43.5), Vector3(7.2,  9.0, 3.6),  3.0, "cliff_rock_strata"],
		[Vector3(6.2,   4.4, 42.8), Vector3(8.0,  8.8, 4.0), -5.0, "cliff_rock_strata"],
		[Vector3(13.2,  4.6, 43.0), Vector3(5.8,  9.2, 3.6),  4.0, "water_stone_moss"],
		[Vector3(29.0,  4.5, 43.5), Vector3(10.0, 9.0, 6.0), -6.0, "cliff_rock_strata"],
		[Vector3(43.2,  4.6, 47.0), Vector3(7.0,  9.2, 12.0), 4.0, "water_stone_moss"],
		[Vector3(-38.5, 4.5, 23.0), Vector3(9.0,  9.0, 9.0),  8.0, "cliff_rock_strata"],
	]
	# Solid mossy cliff backing behind the multi-tier waterfall (X = 36.2)
	_mats.add_textured_box(g, "WaterfallBackRockLower", Vector3(36.2, 5.6, 45.0), Vector3(6.8, 11.2, 3.6), "water_stone_moss", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "WaterfallBackRockUpper", Vector3(36.2, 17.6, 43.4), Vector3(6.8, 12.0, 4.0), "water_stone_moss", 4.0, Color.WHITE, true, 2)
	for oi in range(lower_outcrops.size()):
		var oc := lower_outcrops[oi] as Array
		_mats.add_rotated_textured_box(g, "LowerRockOutcrop_%d" % oi, oc[0] as Vector3, oc[1] as Vector3, float(oc[2]), str(oc[3]), 5.0, Color.WHITE, true, 2)

	# Upper Cliff Face (+12m -> +24m) at Z in [13.5, 20.4], split cleanly around Central Grand Stairway (X in [-3.4, +3.4])
	# and East Cliff Elevator Walkway (X in [14.0, 20.0])
	_mats.add_textured_box(g, "UpperCliffWallW", Vector3(-19.5, 17.8, 17.6), Vector3(31.0, 11.8, 6.8), "cliff_rock_strata", 6.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "UpperCliffWallE1", Vector3(8.8, 17.8, 17.6), Vector3(10.0, 11.8, 6.8), "cliff_rock_strata", 6.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "UpperCliffWallE2", Vector3(31.5, 17.8, 17.6), Vector3(22.0, 11.8, 6.8), "cliff_rock_strata", 6.0, Color.WHITE, true, 2)
	# Rugged rocky strata ribs along Upper Cliff Face
	var rib_xs: Array[float] = [-31.0, -21.0, -10.5, 8.5, 26.0, 36.5]
	for ri in range(6):
		var rx: float = rib_xs[ri]
		_mats.add_rotated_textured_box(g, "UpperRockRib_%d" % ri, Vector3(rx, 17.6, 20.6), Vector3(6.2, 11.2, 2.8), float((ri % 2) * 2 - 1) * 7.0, "cliff_rock_strata", 5.0, Color(0.96, 0.94, 0.92), true, 2)


func _build_tier1_cliff_decks_and_promenade() -> void:
	var g := _make_group("Tier1_CliffPromenadeDecks")

	# Main Tier 1 Mid-Town Deck (Y_top = 12.0, X in [-34.0, +35.0], Z in [20.0, 36.5])
	_mats.add_textured_box(g, "Tier1MidTownDeck", Vector3(0.5, 11.50, 28.25), Vector3(69.0, 1.00, 16.5), "plaza_flagstone", 4.0, Color.WHITE, true, 1)

	# Wide Uninterrupted Cantilevered Cliff Promenade (Y_top = 12.0, X in [-34.0, +20.0], Z in [36.5, 46.0])
	_mats.add_textured_box(g, "Tier1PromenadeMain", Vector3(-7.0, 11.65, 41.25), Vector3(54.0, 0.70, 9.5), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	# Elevator Boarding Apron at +12m (X in [16.0, 20.0], Z in [46.0, 47.9], flush Y_top = 12.0) covering full 3.6m elevator door
	_mats.add_textured_box(g, "Tier1ElevBoardingApron", Vector3(18.0, 11.65, 46.95), Vector3(4.0, 0.70, 1.90), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	# Extension North of Elevator Shaft linking to East Waterfall Overlook (X in [20.0, 34.5], Z in [36.5, 44.0])
	_mats.add_textured_box(g, "Tier1PromenadeEastNorth", Vector3(27.25, 11.65, 40.25), Vector3(14.5, 0.70, 7.5), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	# East Waterfall Overlook Balcony South of Shaft East (X in [24.0, 34.5], Z in [44.0, 45.8])
	_mats.add_textured_box(g, "Tier1WaterfallOverlookDeck", Vector3(29.25, 11.65, 44.9), Vector3(10.5, 0.70, 1.8), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)

	# Heavy Diagonal Dark-Walnut Cantilever Struts under the Cliff Promenade
	for sx in [-30.0, -24.0, -18.0, -10.0, -2.0, 6.0, 14.0, 27.5, 32.5]:
		var strut := _mats.add_rotated_textured_box(g, "PromenadeStrut_%.0f" % sx, Vector3(sx, 9.85, 44.3), Vector3(0.42, 4.4, 0.42), 0.0, "timber_beam_dark", 3.0, Color.WHITE, false, 2)
		strut.rotation_degrees.x = -34.0

	# Clean 6+m Unobstructed Main Cobble Boulevard along Z=39.8 (X in [-32.0, +32.0], Y_top = 12.012m)
	var mid_road := _mats.add_textured_box(g, "Tier1MidTownCobble", Vector3(0.0, 12.006, 39.8), Vector3(64.0, 0.012, 5.0), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, 1)
	_mats.set_node_cast_shadow(mid_road, false)
	# Clean West Gatehouse Cobble Connector (X in [-34.0, -24.0], Z in [29.6, 37.3], Y_top = 12.012m, zero overlap)
	var gate_road := _mats.add_textured_box(g, "Tier1GateCobble", Vector3(-29.0, 12.006, 33.45), Vector3(10.0, 0.012, 7.7), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, 1)
	_mats.set_node_cast_shadow(gate_road, false)
	# House-Front Flagstone Apron (X in [-24.0, +34.0], Z in [28.4, 36.2], Y_top = 12.008m)
	var house_pave := _mats.add_textured_box(g, "Tier1HouseFlagstone", Vector3(5.0, 12.004, 32.3), Vector3(58.0, 0.008, 7.8), "plaza_flagstone", 4.0, Color(1.03, 1.01, 0.97), false, 1)
	_mats.set_node_cast_shadow(house_pave, false)

	# Perimeter Safety Balustrades on Tier 1 (col_layer = 32), splitting S_Main cleanly around West Stair Arrival [-20.4, -15.6]
	_add_balustrade(g, "Tier1PromRail_S_West", Vector3(-33.8, 12.0, 45.85), Vector3(-20.4, 12.0, 45.85), 1.05)
	_add_balustrade(g, "Tier1PromRail_S_East", Vector3(-15.6, 12.0, 45.85), Vector3(16.15, 12.0, 45.85), 1.05)
	_add_balustrade(g, "Tier1ElevApronRail_W", Vector3(16.15, 12.0, 45.85), Vector3(16.15, 12.0, 47.80), 1.05)
	_add_balustrade(g, "Tier1ElevApronRail_S", Vector3(16.15, 12.0, 47.80), Vector3(19.90, 12.0, 47.80), 1.05)
	_add_balustrade(g, "Tier1PromRail_W", Vector3(-33.8, 12.0, 38.80), Vector3(-33.8, 12.0, 45.85), 1.05)
	_add_balustrade(g, "Tier1EastOverlook_S", Vector3(24.1, 12.0, 45.65), Vector3(34.3, 12.0, 45.65), 1.05)
	_add_balustrade(g, "Tier1EastOverlook_E", Vector3(34.3, 12.0, 36.20), Vector3(34.3, 12.0, 45.65), 1.05)

	# West-Stair Gateway Arch + Twin Lanterns welcoming arrivals from 0m -> +6m -> +12m at X in [-20.4, -15.6]
	_mats.add_arch_opening(g, "WestStairGatewayArch", Vector3(-18.0, 12.0, 45.85), 4.6, 3.6, 0.65, 0.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	R26Props3D.add_3d_windbell_arch_garland(g, _mats, "WestStairArchGarland3D", Vector3(-18.0, 14.45, 46.15), 3.9, 1.15, 0.0)
	_add_lantern(g, "WestStairLampL", Vector3(-20.6, 12.0, 45.55), 1.35, 9.5, 0.3)
	_add_lantern(g, "WestStairLampR", Vector3(-15.4, 12.0, 45.55), 1.35, 9.5, 1.1)

	# Promenade Lamps tucked flush along South railing (NEVER inside walking path or elevator boarding!)
	for lx in [-28.0, -9.0, 4.5, 14.5]:
		_add_lantern(g, "Tier1PromLamp_%.1f" % lx, Vector3(lx, 12.0, 45.55), 1.35, 9.5, lx * 0.25)
	_add_lantern(g, "Tier1PromLamp_33.8", Vector3(33.8, 12.0, 45.20), 1.35, 9.5, 2.4)


func _add_balustrade(parent: Node3D, b_name: String, p0: Vector3, p1: Vector3, height: float = 1.05) -> void:
	var span := p1 - p0
	var length := span.length()
	if length < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-span.z, span.x))

	_mats.add_rotated_textured_box(parent, b_name + "_Base", mid + Vector3(0.0, 0.14, 0.0), Vector3(length, 0.28, 0.34), yaw, "stone_foundation", 3.0, Color.WHITE, false, 32)
	_mats.add_rotated_textured_box(parent, b_name + "_Rail", mid + Vector3(0.0, height - 0.09, 0.0), Vector3(length, 0.18, 0.38), yaw, "plaza_flagstone", 3.0, Color(1.05, 1.03, 1.0), false, 32)
	var n_posts := maxi(2, int(ceil(length / 2.6)) + 1)
	for i in range(n_posts):
		var t := float(i) / float(n_posts - 1)
		var pp := p0.lerp(p1, t)
		_mats.add_rotated_textured_box(parent, "%s_Post_%d" % [b_name, i], pp + Vector3(0.0, height * 0.5, 0.0), Vector3(0.28, height, 0.30), yaw, "stone_foundation", 2.0, Color.WHITE, false, 32)
	_mats.add_world_collider_box(parent, b_name + "_Col", mid + Vector3(0.0, 1.15, 0.0), Vector3(length + 0.25, 2.3, 0.45), yaw, 32)


func _build_7arch_viaduct_and_gatehouse() -> void:
	var g := _make_group("Tier1_7ArchViaductAndGatehouse")
	# Contract: viaduct_bridge {"x_start": -92.0, "x_end": -34.0, "z_center": 32.0, "width": 6.4, "arches": 7}
	var x0 := -92.0
	var x1 := -34.0
	var zc := 32.0
	var w := 6.4
	var n_arches := 7
	var total_span := x1 - x0 # 58.0m
	var bay_span := total_span / float(n_arches) # 8.2857m

	# Walkable Bridge Deck (Y_top = 12.0) + Cobble Road + Parapets (col_layer = 32)
	_mats.add_textured_box(g, "ViaductRoadDeck", Vector3((x0 + x1) * 0.5, 11.65, zc), Vector3(total_span, 0.70, w), "cobble_street", 4.0, Color.WHITE, true, 1)
	var curb_n := _mats.add_textured_box(g, "ViaductCurbN", Vector3((x0 + x1) * 0.5, 12.03, zc - w * 0.43), Vector3(total_span, 0.06, 0.58), "curb_stone", 3.5, Color.WHITE, false, 1)
	_mats.set_node_cast_shadow(curb_n, false)
	var curb_s := _mats.add_textured_box(g, "ViaductCurbS", Vector3((x0 + x1) * 0.5, 12.03, zc + w * 0.43), Vector3(total_span, 0.06, 0.58), "curb_stone", 3.5, Color.WHITE, false, 1)
	_mats.set_node_cast_shadow(curb_s, false)

	_add_balustrade(g, "ViaductParapetN", Vector3(x0 + 0.2, 12.0, zc - w * 0.46), Vector3(x1 - 0.2, 12.0, zc - w * 0.46), 1.05)
	_add_balustrade(g, "ViaductParapetS", Vector3(x0 + 0.2, 12.0, zc + w * 0.46), Vector3(x1 - 0.2, 12.0, zc + w * 0.46), 1.05)
	# West End Canyon Gate Stopper at X=-92.0 so player cannot run off into deep canyon
	_mats.add_textured_box(g, "ViaductWestEndBarrier", Vector3(x0, 12.65, zc), Vector3(0.65, 1.30, w), "stone_foundation", 3.0, Color.WHITE, true, 32)

	# 8 Monumental Stone Piers descending cleanly to Riverbed (-2.4m) + 7 True Semicircular Arches
	var pier_w := 1.88
	var arch_clear := bay_span - pier_w # ~6.405m
	var arch_r := arch_clear * 0.5 # ~3.20m
	var spring_y := 8.10 # crown = 8.10 + 3.20 = 11.30m (flush under deck bottom 11.30m!)
	for pi in range(n_arches + 1):
		var px := x0 + float(pi) * bay_span
		# Pier shaft from Y=-2.4 up to Y=11.30
		_mats.add_textured_box(g, "ViaductPier_%d" % pi, Vector3(px, 4.45, zc), Vector3(pier_w, 13.70, w + 0.35), "stone_foundation", 4.5, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "ViaductPierFoot_%d" % pi, Vector3(px, -0.60, zc), Vector3(pier_w + 0.55, 3.60, w + 0.85), "water_stone_moss", 4.0, Color.WHITE, false, 2)
		# Bridge Lamp Piers & 3D Pennants on every other pier
		if pi > 0 and pi < n_arches:
			_add_lantern(g, "ViaductLampN_%d" % pi, Vector3(px, 12.0, zc - w * 0.44), 1.25, 10.0, float(pi) * 0.6, false)
			_add_lantern(g, "ViaductLampS_%d" % pi, Vector3(px, 12.0, zc + w * 0.44), 1.25, 10.0, float(pi) * 0.6 + 1.0, false)
			if pi % 2 == 1:
				_mats.add_textured_box(g, "ViaductPennantPole_%d" % pi, Vector3(px, 13.72, zc + w * 0.48), Vector3(0.10, 1.44, 0.10), "timber_beam_dark", 1.5, Color.WHITE, false, 2)
				R26Props3D.add_3d_pennant_banner(g, _mats, "ViaductPennant3D_%d" % pi, Vector3(px, 13.05, zc + w * 0.50), 0.78, 1.35, 0.0, "crimson_gold", true)

		if pi < n_arches:
			var ax := px + bay_span * 0.5
			# Clean semicircular arch ring (10 flush stone voussoirs) + tight spandrel masonry
			var n_vous := 10
			for vi in range(n_vous):
				var t := (float(vi) + 0.5) / float(n_vous)
				var ang := lerpf(0.08, PI - 0.08, t)
				var vx := ax - cos(ang) * (arch_r + 0.16)
				var vy := spring_y + sin(ang) * (arch_r + 0.16)
				var vb := _mats.add_textured_box(g, "ArchVous_%d_%d" % [pi, vi], Vector3(vx, vy, zc), Vector3(0.46, 0.88, w + 0.06), "curb_stone", 2.5, Color(0.96, 0.94, 0.90), false, 2)
				vb.rotation.z = ang - PI * 0.5
			# Two-tier spandrel infill filling haunches cleanly up to deck underside (Y=11.30m)
			for sgn in [-1.0, 1.0]:
				_mats.add_textured_box(g, "ArchSpandrelLow_%d_%.0f" % [pi, sgn], Vector3(ax + sgn * (arch_r * 0.78), 9.85, zc), Vector3(arch_r * 0.46, 2.90, w - 0.06), "stone_foundation", 4.0, Color.WHITE, false, 2)
				_mats.add_textured_box(g, "ArchSpandrelTop_%d_%.0f" % [pi, sgn], Vector3(ax + sgn * (arch_r * 0.48), 10.90, zc), Vector3(arch_r * 0.60, 0.82, w - 0.06), "stone_foundation", 4.0, Color.WHITE, false, 2)

	# Widened West Cliff Gatehouse at (-34.0, 12.0, 32.0): towers at Z=26.9 & Z=37.1 (6.8m clear opening > 6.4m bridge!)
	var gp := Vector3(-34.0, 12.0, zc)
	_mats.add_textured_box(g, "GateButtressN", gp + Vector3(-0.2, -7.2, -5.1), Vector3(4.2, 14.4, 3.4), "cliff_rock_strata", 4.5, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "GateButtressS", gp + Vector3(-0.2, -7.2,  5.1), Vector3(4.2, 14.4, 3.4), "cliff_rock_strata", 4.5, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "GateTowerN", gp + Vector3(0.0, 3.6, -5.1), Vector3(4.2, 7.2, 3.4), "stone_foundation", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "GateTowerS", gp + Vector3(0.0, 3.6,  5.1), Vector3(4.2, 7.2, 3.4), "stone_foundation", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "GateBridgeChamber", gp + Vector3(0.0, 6.2, 0.0), Vector3(4.0, 3.2, 13.6), "plaster_timber_cream", 4.0, Color.WHITE, true, 2)
	_mats.add_sloped_roof(g, "GatehouseRoof", gp + Vector3(0.0, 7.8, 0.0), 4.8, 14.2, 2.2, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_mats.add_panel_box(g, "GatehouseWinE", gp + Vector3(2.02, 6.1, 0.0), Vector3(0.18, 1.65, 2.2), "window_warm_leaded", 2.2, 1.65, Color(1.06, 1.0, 0.92), 0.28, false, 2)
	_mats.add_panel_box(g, "GatehouseWinW", gp + Vector3(-2.02, 6.1, 0.0), Vector3(0.18, 1.65, 2.2), "window_warm_leaded", 2.2, 1.65, Color(1.06, 1.0, 0.92), 0.28, false, 2)
	R26Props3D.add_3d_pennant_banner(g, _mats, "GatehouseBannerN3D", gp + Vector3(2.16, 4.4, -5.1), 0.85, 1.55, -90.0, "crimson_gold", true)
	R26Props3D.add_3d_pennant_banner(g, _mats, "GatehouseBannerS3D", gp + Vector3(2.16, 4.4,  5.1), 0.85, 1.55, -90.0, "crimson_gold", true)
	_add_lantern(g, "GateLantern_E", gp + Vector3(2.4, 0.0, -5.2), 1.45, 9.5, 0.7)
	_add_lantern(g, "GateLantern_ES", gp + Vector3(2.4, 0.0, 4.4), 1.45, 9.5, 1.5)
	_record_audit("bld_west_cliff_gatehouse", "building", gp, Vector3(4.2, 10.0, 13.6), 12.0, g)


func _build_6_hanging_cliff_houses() -> void:
	var g := _make_group("Tier1_6HangingCliffHouses")

	# 6 Authentic C2 Cliff-Carved & Stilted Hanging Houses tucked cleanly at Z=24.4 (E3 at 26.8)
	# so Z >= 30.5 is 100% unobstructed, keeping Central Stair [-4.5..+4.5] and Skywalk [14.0..20.5] clear!
	var house_specs := [
		{"name": "CliffHouse_W1", "pos": Vector3(-26.5, 12.0, 24.4), "sz": Vector3(6.8, 5.4, 5.8), "wall": "plaster_warm_ochre",  "roof": "roof_terracotta", "stilt_h": 4.2},
		{"name": "CliffHouse_W2", "pos": Vector3(-18.0, 12.0, 24.4), "sz": Vector3(7.0, 5.8, 5.8), "wall": "plaster_sage_trim",   "roof": "roof_slate_blue", "stilt_h": 4.2},
		{"name": "CliffHouse_W3", "pos": Vector3( -9.5, 12.0, 24.4), "sz": Vector3(6.6, 5.2, 5.6), "wall": "plaster_timber_cream","roof": "roof_terracotta", "stilt_h": 4.0},
		{"name": "CliffHouse_E1", "pos": Vector3(  9.2, 12.0, 24.4), "sz": Vector3(6.4, 5.2, 5.6), "wall": "plaster_timber_cream","roof": "roof_slate_blue", "stilt_h": 4.0},
		{"name": "CliffHouse_E2", "pos": Vector3( 24.5, 12.0, 24.4), "sz": Vector3(6.8, 5.6, 5.8), "wall": "plaster_warm_ochre",  "roof": "roof_terracotta", "stilt_h": 4.2},
		{"name": "CliffHouse_E3", "pos": Vector3( 31.8, 12.0, 26.8), "sz": Vector3(5.8, 5.0, 5.6), "wall": "plaster_sage_trim",   "roof": "roof_slate_blue", "stilt_h": 4.8},
	]

	for hi in range(house_specs.size()):
		var hs := house_specs[hi] as Dictionary
		var hname := str(hs["name"])
		var hp := hs["pos"] as Vector3
		var hsz := hs["sz"] as Vector3
		var wall_tex := str(hs["wall"])
		var roof_tex := str(hs["roof"])

		# Stone plinth base + Upper cantilevered half-timber overhang + Pitched roof
		_mats.add_textured_box(g, hname + "_Base", hp + Vector3(0.0, 1.35, 0.0), Vector3(hsz.x * 0.94, 2.70, hsz.z * 0.92), "stone_foundation", 4.0, Color.WHITE, true, 2)
		_mats.add_textured_box(g, hname + "_Upper", hp + Vector3(0.0, 4.05, 0.22), Vector3(hsz.x, 2.70, hsz.z), wall_tex, 4.0, Color.WHITE, true, 2)
		_mats.add_sloped_roof(g, hname + "_Roof", hp + Vector3(0.0, 5.40, 0.22), hsz.x + 0.8, hsz.z + 0.8, 2.0, 0.0, roof_tex, 2.0, Color.WHITE, true, false, wall_tex)

		# Diagonal dark-walnut timber stilts gripping the cliff below
		for sgn_x in [-1.0, 1.0]:
			var stilt := _mats.add_rotated_textured_box(
				g, "%s_Stilt_%.0f" % [hname, sgn_x],
				hp + Vector3(sgn_x * hsz.x * 0.36, 1.85, hsz.z * 0.45),
				Vector3(0.24, 2.6, 0.24), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, 2
			)
			stilt.rotation_degrees.x = 32.0

		# Door, Glowing Bay Window & True 3D Flower Box facing South (+Z)
		_mats.add_panel_box(g, hname + "_Door", hp + Vector3(-hsz.x * 0.22, 1.15, hsz.z * 0.47), Vector3(1.35, 2.30, 0.16), "door_oak_arched", 1.35, 2.30, Color.WHITE, 0.0, false, 2)
		_mats.add_panel_box(g, hname + "_Win1F", hp + Vector3(hsz.x * 0.20, 1.45, hsz.z * 0.47), Vector3(1.55, 1.35, 0.16), "window_warm_leaded", 1.55, 1.35, Color(1.06, 1.0, 0.92), 0.25, false, 2)
		_mats.add_panel_box(g, hname + "_Bay2F", hp + Vector3(0.0, 4.00, hsz.z * 0.56), Vector3(2.2, 1.65, 0.45), "window_warm_leaded", 2.2, 1.65, Color(1.06, 1.0, 0.92), 0.28, false, 2)
		R26Props3D.add_3d_flower_box(g, _mats, hname + "_Flowers3D", hp + Vector3(0.0, 3.05, hsz.z * 0.56 + 0.14), 1.45, 0.62, 0.0, true)
		_record_audit("bld_" + hname.to_lower(), "building", hp, hsz, 12.0, g)

	# Mid-Town Cliffside Open Tea & Herb Stall in front of CliffHouse_W2 (X=-18.0, Y=12.0, Z=29.2 -> Z>=30.5 clean!)
	var tp := Vector3(-18.0, 12.0, 29.2)
	_mats.add_textured_box(g, "CliffTeaCounter", tp + Vector3(0.0, 0.45, 0.0), Vector3(3.4, 0.90, 0.95), "wood_oak_furniture", 2.2, Color.WHITE, true, 2)
	R26Props3D.add_3d_food_feast(g, _mats, "CliffTeaFood3D", tp + Vector3(-0.6, 0.90, 0.0), 0.95, 0.0)
	R26Props3D.add_3d_beer_mugs(g, _mats, "CliffTeaMugs3D", tp + Vector3(0.7, 0.90, 0.0), 0.95, 0.0)
	R26Props3D.add_3d_hanging_herbs(g, _mats, "CliffTeaHerbs3D", tp + Vector3(0.0, 2.35, 0.55), 1.2, 0.85, 0.0)
	var tea_awn := _mats.add_rotated_textured_box(g, "CliffTeaAwning", tp + Vector3(0.0, 3.05, 0.6), Vector3(4.2, 0.08, 1.7), 0.0, "awning_teal_gold", 2.0, Color.WHITE, false, 2, true)
	tea_awn.rotation_degrees.x = 22.0
	_record_audit("stall_cliff_tea", "stall", tp, Vector3(3.6, 3.0, 1.8), 12.0, g)

	# Overhead Festival Clothesline / 3D Pennant Ropes connecting West Mid-Town houses
	for rz in [29.6, 34.4]:
		_mats.add_textured_box(g, "CliffPennantRopeW_%.1f" % rz, Vector3(-18.0, 16.4, rz), Vector3(22.0, 0.05, 0.05), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
		for bi in range(6):
			var bx := -26.5 + float(bi) * 3.4
			var bstyle := "teal_festival" if (bi % 2 == 1) else "crimson_gold"
			R26Props3D.add_3d_pennant_banner(g, _mats, "CliffPennant3D_%.1f_%d" % [rz, bi], Vector3(bx, 15.10, rz), 0.72, 1.35, 0.0, bstyle, true)
			if bi % 2 == 0:
				_add_hanging_windbell(g, "CliffBell_%.1f_%d" % [rz, bi], Vector3(bx + 1.5, 16.35, rz), float(bi) * 0.9 + rz)


func _build_cascading_waterfall() -> void:
	var g := _make_group("Tier1_MultiTierWaterfall")
	# Multi-Tier Cascading Waterfall at X = +36.0, dropping +24.0 -> +12.0 (ledge) -> -0.55m (Harbor plunge pool)
	# Upper Spillway Rock Framing (+24m)
	_mats.add_textured_box(g, "WaterfallUpperChuteL", Vector3(32.8, 22.8, 45.0), Vector3(1.6, 3.4, 5.2), "water_stone_moss", 3.5, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "WaterfallUpperChuteR", Vector3(40.2, 22.8, 45.0), Vector3(2.4, 3.4, 5.2), "water_stone_moss", 3.5, Color.WHITE, true, 2)

	# Upper Waterfall Sheet (+24m -> +12m, X = 36.2, Z = 46.8..49.2)
	var upper_fall := _add_water_quad(g, "WaterfallUpperSheet", Vector3(36.2, 18.0, 47.6), Vector2(5.2, 12.6), false, Vector2(0.0, 1.0), 22.0, 0.14, 0.90)
	upper_fall.rotation_degrees.x = 78.0

	# +12m Mid-Cliff Splash Ledge Pool (X = 36.2, Y = 11.9, Z = 49.5)
	_mats.add_textured_box(g, "WaterfallMidLedgeRock", Vector3(36.5, 11.2, 49.5), Vector3(7.6, 1.6, 4.6), "water_stone_moss", 4.0, Color.WHITE, true, 2)
	_add_water_quad(g, "WaterfallMidSplashPool", Vector3(36.4, 12.05, 49.5), Vector2(6.2, 3.8), true, Vector2(0.0, 1.0), 26.0, 0.18, 0.92)

	# Lower Waterfall Sheet (+12m -> -0.55m, dropping into 0m Plunge Pool at Z = 53..57)
	var lower_fall := _add_water_quad(g, "WaterfallLowerSheet", Vector3(36.2, 5.8, 53.2), Vector2(6.0, 13.4), false, Vector2(0.0, 1.0), 22.0, 0.15, 0.90)
	lower_fall.rotation_degrees.x = 74.0

	# True 3D Volumetric Mist Clusters at +12m Mid Ledge
	for mi in range(3):
		var mp := Vector3(34.8 + float(mi) * 1.4, 12.3, 49.8 + float(mi % 2) * 0.6)
		var puff := R26Props3D.add_3d_mist_cluster(g, _mats, "MidFallMist3D_%d" % mi, mp, 1.0)
		_mist_puffs.append({"node": puff, "base_pos": mp, "phase": float(mi) * 1.4})


func _build_central_ceremonial_stairs() -> void:
	var g := _make_group("Tier1_CentralCeremonialStairs")
	# Pulled North so Z in [36.2, 45.6] (9.4m wide!) is 100% OPEN south of Central Stairs:
	#   Flight 1: (0, 12.0, 35.8) -> (0, 17.985, 28.2) (run=7.6m, rise=5.985m, slope=38.2 deg, width=5.2m)
	_mats.add_stair_flight(g, "CeremonialFlight1", Vector3(0.0, 12.0, 35.8), Vector3(0.0, 17.985, 28.2), 5.2, 18, "plaza_flagstone", "stone_foundation", 4.0, true)

	# +18m Halfway Arched Overlook Terrace (X in [-5.4, +5.4], Z in [26.0, 28.2], Y_top = 18.0)
	_mats.add_textured_box(g, "CeremonialMidLanding", Vector3(0.0, 14.99, 27.1), Vector3(10.8, 6.0, 2.2), "stone_foundation", 4.0, Color.WHITE, true, 1)
	var mid_pave := _mats.add_textured_box(g, "CeremonialMidPave", Vector3(0.0, 17.995, 27.1), Vector3(10.6, 0.010, 2.08), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), false, 1)
	_mats.set_node_cast_shadow(mid_pave, false)
	# Flanking Overlook Balustrades on East & West wings of +18m Terrace
	_add_balustrade(g, "MidTerraceBal_W_S", Vector3(-5.3, 18.0, 28.1), Vector3(-2.7, 18.0, 28.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_W_W", Vector3(-5.3, 18.0, 26.1), Vector3(-5.3, 18.0, 28.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_W_N", Vector3(-5.3, 18.0, 26.1), Vector3(-2.7, 18.0, 26.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_E_S", Vector3(2.7, 18.0, 28.1), Vector3(5.3, 18.0, 28.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_E_E", Vector3(5.3, 18.0, 26.1), Vector3(5.3, 18.0, 28.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_E_N", Vector3(2.7, 18.0, 26.1), Vector3(5.3, 18.0, 26.1), 1.05)

	# Ceremonial Stone Archway framing +18m Overlook Landing (5.4m clear opening > 5.2m stair width!)
	_mats.add_arch_opening(g, "CeremonialMidArch", Vector3(0.0, 18.0, 26.15), 5.4, 4.0, 0.95, 0.0, "stone_foundation", "timber_beam_dark", 4.0, true)
	R26Props3D.add_3d_windbell_arch_garland(g, _mats, "MidArchWindbell3D", Vector3(0.0, 20.85, 26.62), 4.6, 1.15, 0.0)
	_add_hanging_windbell(g, "MidArchCenterBell", Vector3(0.0, 21.95, 26.15), 0.7)

	# Flight 2: (0, 18.0, 26.0) -> (0, 23.985, 19.8) (run=6.2m, rise=5.985m, slope=44.0 deg, width=5.2m)
	_mats.add_stair_flight(g, "CeremonialFlight2", Vector3(0.0, 18.0, 26.0), Vector3(0.0, 23.985, 19.8), 5.2, 18, "plaza_flagstone", "stone_foundation", 4.0, true)

	# Continuous Stair Cheek Walls & Guardrails (X = +/- 2.82, col_layer=32) + Lanterns
	for sgn in [-1.0, 1.0]:
		var sx: float = sgn * 2.82
		var c1 := _mats.add_textured_box(g, "CeremCheek1_%.0f" % sgn, Vector3(sx, 15.48, 32.0), Vector3(0.46, 1.25, 9.5), "stone_foundation", 3.5, Color.WHITE, true, 32)
		c1.rotation.x = atan2(5.985, 7.6)
		var c2 := _mats.add_textured_box(g, "CeremCheek2_%.0f" % sgn, Vector3(sx, 21.48, 22.9), Vector3(0.46, 1.25, 8.4), "stone_foundation", 3.5, Color.WHITE, true, 32)
		c2.rotation.x = atan2(5.985, 6.2)
		_add_lantern(g, "CeremBotLamp_%.0f" % sgn, Vector3(sgn * 3.2, 12.0, 35.8), 1.40, 9.5, sgn * 0.5)
		_add_lantern(g, "CeremMidLamp_%.0f" % sgn, Vector3(sgn * 4.2, 18.0, 27.1), 1.40, 9.5, sgn * 1.1)


func _build_mechanical_elevator_and_east_skywalk() -> void:
	var g := _make_group("Tier1_MechanicalElevatorAndSkywalk")

	# 1. Tall Timber-and-Stone Mechanical Elevator Shaft Tower at (22.0, Z = 46.0) spanning 0m -> +28.0m
	# 4 Corner Columns placed cleanly outside the 3.6m x 3.6m car (clear X in [20.1, 23.9], Z in [44.1, 47.9])
	var corners := [
		Vector2(ELEV_X - 2.15, ELEV_Z - 2.15),
		Vector2(ELEV_X + 2.15, ELEV_Z - 2.15),
		Vector2(ELEV_X - 2.15, ELEV_Z + 2.15),
		Vector2(ELEV_X + 2.15, ELEV_Z + 2.15),
	]
	for ci in range(corners.size()):
		var cp := corners[ci] as Vector2
		_mats.add_textured_box(g, "ElevCornerPlinth_%d" % ci, Vector3(cp.x, 0.35, cp.y), Vector3(0.55, 0.70, 0.55), "stone_foundation", 2.0, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "ElevShaftColumn_%d" % ci, Vector3(cp.x, 14.0, cp.y), Vector3(0.42, 28.0, 0.42), "timber_beam_dark", 4.0, Color.WHITE, true, 2)

	# Horizontal Shaft Ring Braces on N, E, S sides at Y = 6, 12, 18, 24, 28 (keeping West entry X=20.0 clear at 0, 12, 24!)
	for ry in [6.0, 12.0, 18.0, 24.0, 27.6]:
		_mats.add_textured_box(g, "ElevBraceN_%.0f" % ry, Vector3(ELEV_X, ry, ELEV_Z - 2.15), Vector3(4.3, 0.32, 0.30), "timber_beam_dark", 3.0, Color.WHITE, false, 2)
		_mats.add_textured_box(g, "ElevBraceS_%.0f" % ry, Vector3(ELEV_X, ry, ELEV_Z + 2.15), Vector3(4.3, 0.32, 0.30), "timber_beam_dark", 3.0, Color.WHITE, false, 2)
		_mats.add_textured_box(g, "ElevBraceE_%.0f" % ry, Vector3(ELEV_X + 2.15, ry, ELEV_Z), Vector3(0.30, 0.32, 4.3), "timber_beam_dark", 3.0, Color.WHITE, false, 2)

	# Tower Pulley Crown House at Y = 28.0 + Real 3D Toothed Brass Mechanical Cogwheels!
	_mats.add_sloped_roof(g, "ElevCrownRoof", Vector3(ELEV_X, 27.9, ELEV_Z), 5.2, 5.2, 2.1, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "timber_beam_dark")
	for gi in range(2):
		var gear_s := R26Props3D.add_3d_elevator_gear(
			g, _mats, "ElevGearPivot_%d" % gi,
			Vector3(ELEV_X - 0.8 + float(gi) * 1.6, 25.85 - float(gi) * 0.45, ELEV_Z + 2.38),
			0.92, 0.16, 0.0, false
		)
		_elev_gears.append(gear_s)
		var gear_w := R26Props3D.add_3d_elevator_gear(
			g, _mats, "ElevGearPivotW_%d" % gi,
			Vector3(ELEV_X - 2.38, 25.85 - float(gi) * 0.50, ELEV_Z - 0.5 + float(gi) * 1.1),
			0.82, 0.15, -90.0, false
		)
		_elev_gears.append(gear_w)

	# 2. Moving AnimatableBody3D Platform (3.6m x 3.6m, top flush at platform_y, sync_to_physics=false for deterministic _process/_physics tracking)
	_elev_body = AnimatableBody3D.new()
	_elev_body.name = "WindbellMechanicalElevatorCar"
	_elev_body.sync_to_physics = false
	_elev_body.collision_layer = 1
	_elev_body.collision_mask = 0
	_elev_body.position = Vector3(ELEV_X, _elev_y, ELEV_Z)
	g.add_child(_elev_body)
	_mats.mark_no_batch(_elev_body)

	var deck_col := CollisionShape3D.new()
	deck_col.name = "PlatformFloorCol"
	var deck_bx := BoxShape3D.new()
	deck_bx.size = Vector3(3.6, 0.36, 3.6)
	deck_col.shape = deck_bx
	deck_col.position = Vector3(0.0, -0.18, 0.0)
	_elev_body.add_child(deck_col)

	_mats.add_textured_box(_elev_body, "CarFloor", Vector3(0.0, -0.18, 0.0), Vector3(3.6, 0.36, 3.6), "harbor_wood_pier", 2.5, Color.WHITE, false, 1, false)
	_mats.add_textured_box(_elev_body, "CarTrimN", Vector3(0.0, 0.52, -1.72), Vector3(3.6, 1.04, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, 32, false)
	_mats.add_textured_box(_elev_body, "CarTrimS", Vector3(0.0, 0.52,  1.72), Vector3(3.6, 1.04, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, 32, false)
	_mats.add_textured_box(_elev_body, "CarTrimE", Vector3(1.72, 0.52, 0.0), Vector3(0.16, 1.04, 3.6), "timber_beam_dark", 2.0, Color.WHITE, true, 32, false)
	# Overhead car frame & glowing 3D lantern
	for cx in [-1.66, 1.66]:
		for cz in [-1.66, 1.66]:
			_mats.add_cylinder_pillar(_elev_body, "CarPost_%.1f_%.1f" % [cx, cz], Vector3(cx, 0.0, cz), 0.09, 2.75, "timber_beam_dark", 6, 2.0, Color.WHITE, false, 2, false)
	_mats.add_textured_box(_elev_body, "CarRoofBeam", Vector3(0.0, 2.80, 0.0), Vector3(3.6, 0.18, 3.6), "wood_oak_furniture", 2.5, Color.WHITE, false, 2, false)
	R26Props3D.add_3d_lantern(_elev_body, _mats, "CarLantern3D", Vector3(0.0, 2.16, 0.0), 0.46, 0.56, 1.45, false)

	# On-platform brass control lever post + 3D brass cogwheel (East-North corner inside car)
	_mats.add_textured_box(_elev_body, "CarLeverBox", Vector3(1.25, 0.52, -1.25), Vector3(0.45, 1.04, 0.45), "wood_oak_furniture", 1.5, Color.WHITE, true, 2, false)
	R26Props3D.add_3d_elevator_gear(_elev_body, _mats, "CarLeverGear3D", Vector3(1.25, 1.30, -1.25), 0.28, 0.10, 0.0, false)

	# Moving Car West Safety Gate (raises when docked, closes during lift)
	_elev_car_gate = Node3D.new()
	_elev_car_gate.name = "CarWestSafetyGate"
	_elev_car_gate.position = Vector3(-1.74, 1.92, 0.0)
	_elev_body.add_child(_elev_car_gate)
	_mats.add_textured_box(_elev_car_gate, "GateBar", Vector3(0.0, 0.39, 0.0), Vector3(0.14, 0.78, 3.2), "wood_oak_furniture", 2.0, Color(1.18, 0.92, 0.44), true, 32, false)
	_mats.consolidate_rigid_group(_elev_body, [_elev_car_gate])

	# 3. Stop Safety Gates & Tucked Call Posts at 0m, +12m, +24m (keeping Z=40..46.8 walking & boarding lane 100% clear!)
	for si in range(ELEV_STOPS.size()):
		var sd := ELEV_STOPS[si] as Dictionary
		var sy := float(sd["y"])
		var sg := Node3D.new()
		sg.name = "ElevStopGate_%d" % si
		sg.position = Vector3(ELEV_X - 2.02, sy + (2.05 if si == 0 else 0.0), ELEV_Z)
		g.add_child(sg)
		_mats.mark_no_batch(sg)
		_mats.add_textured_box(sg, "StopBar", Vector3(0.0, 0.42, 0.0), Vector3(0.14, 0.84, 3.3), "timber_beam_dark", 2.0, Color.WHITE, true, 32, false)
		_elev_stop_gates.append(sg)

		# Elevator Call Post & Stop Lamp tucked flush along South edge of boarding apron (0m / +12m / +24m)
		var cp := Vector3(18.4, sy, 47.35)
		_mats.add_textured_box(g, "ElevCallPost_%d" % si, cp + Vector3(0.0, 0.62, 0.0), Vector3(0.46, 1.24, 0.46), "stone_foundation", 1.8, Color.WHITE, true, 2)
		R26Props3D.add_3d_elevator_gear(g, _mats, "ElevCallGear3D_%d" % si, cp + Vector3(0.0, 1.46, 0.0), 0.30, 0.10, 0.0, true)
		_add_lantern(g, "ElevStopLamp_%d" % si, Vector3(16.55, sy, 47.35), 1.35, 8.5, float(si) * 0.9)
		_record_audit("prop_elev_call_%d" % si, "prop", cp, Vector3(0.48, 1.8, 0.48), sy, g)

	# 4. Walkable +24m East Cliff Elevator Walkway connecting (18.5, 24.0, 46.0) North along X in [14.0, 20.0], Z in [19.8, 48.0]
	#    flush into +24m East Market Arcade (Z <= 20.0)!
	_mats.add_textured_box(g, "EastElevatorSkywalkDeck", Vector3(17.0, 23.65, 33.9), Vector3(6.0, 0.70, 28.2), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	var sky_pave := _mats.add_textured_box(g, "EastElevatorSkywalkCurb", Vector3(17.0, 24.01, 33.9), Vector3(4.6, 0.02, 27.6), "plaza_flagstone", 3.5, Color(1.02, 1.0, 0.96), false, 1)
	_mats.set_node_cast_shadow(sky_pave, false)

	# Supporting Piers ONLY at rear cliff (pz=21.0) and far-south shaft (pz=47.7) — ZERO pillars in +12m courtyard!
	for px in [14.35, 19.65]:
		_mats.add_textured_box(g, "SkywalkPierN_%.0f" % px, Vector3(px, 17.65, 21.0), Vector3(0.55, 11.3, 0.55), "stone_foundation", 4.0, Color.WHITE, true, 2)
		if px < 17.0:
			# Grounded to 0m QuayDeckCenter outside +12m Apron
			_mats.add_textured_box(g, "SkywalkPierS_%.0f" % px, Vector3(px, 11.65, 47.7), Vector3(0.55, 23.3, 0.55), "stone_foundation", 4.0, Color.WHITE, true, 2)
		else:
			# Seated cleanly on +12m ElevBoardingApron corner (X in [16,20], Z in [46,47.9])
			_mats.add_textured_box(g, "SkywalkPierS_%.0f" % px, Vector3(px, 17.65, 47.7), Vector3(0.55, 11.3, 0.55), "stone_foundation", 4.0, Color.WHITE, true, 2)
		# Continuous dark-walnut under-girder & diagonal trusses strictly at Y=20.4..23.3 (8.4m+ above +12m floor!)
		_mats.add_textured_box(g, "SkywalkGirder_%.0f" % px, Vector3(px, 22.95, 34.35), Vector3(0.38, 0.70, 26.7), "timber_beam_dark", 3.5, Color.WHITE, false, 2)
		var br_n := _mats.add_rotated_textured_box(g, "SkywalkTrussN_%.0f" % px, Vector3(px, 21.85, 23.2), Vector3(0.30, 0.30, 5.2), 0.0, "timber_beam_dark", 2.5, Color.WHITE, false, 2)
		br_n.rotation_degrees.x = -34.0
		var br_s := _mats.add_rotated_textured_box(g, "SkywalkTrussS_%.0f" % px, Vector3(px, 21.85, 45.5), Vector3(0.30, 0.30, 5.2), 0.0, "timber_beam_dark", 2.5, Color.WHITE, false, 2)
		br_s.rotation_degrees.x = 34.0
		for tz in [29.0, 35.0, 41.0]:
			var br_a := _mats.add_rotated_textured_box(g, "SkywalkTrussV1_%.0f_%.0f" % [px, tz], Vector3(px, 22.05, tz - 1.2), Vector3(0.24, 0.24, 3.0), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, 2)
			br_a.rotation_degrees.x = -38.0
			var br_b := _mats.add_rotated_textured_box(g, "SkywalkTrussV2_%.0f_%.0f" % [px, tz], Vector3(px, 22.05, tz + 1.2), Vector3(0.24, 0.24, 3.0), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, 2)
			br_b.rotation_degrees.x = 38.0

	# Guardrails on +24m East Cliff Elevator Walkway (leaving Z=44.1..47.9 on East X=19.85 OPEN for Elevator entry & Z=19.8 North OPEN into Tier 2!)
	_add_balustrade(g, "SkywalkRail_W", Vector3(14.15, 24.0, 20.0), Vector3(14.15, 24.0, 47.85), 1.05)
	_add_balustrade(g, "SkywalkRail_S", Vector3(14.15, 24.0, 47.85), Vector3(19.85, 24.0, 47.85), 1.05)
	_add_balustrade(g, "SkywalkRail_E", Vector3(19.85, 24.0, 20.0), Vector3(19.85, 24.0, 44.05), 1.05)

	# 3 Real 3D Timber Cross-Arches carrying 3D Windbell Garlands & Swinging Windbells
	for az in [25.0, 33.0, 41.0]:
		_mats.add_textured_box(g, "SkywalkArchPostW_%.0f" % az, Vector3(14.25, 25.60, az), Vector3(0.28, 3.20, 0.28), "timber_beam_dark", 2.5, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "SkywalkArchPostE_%.0f" % az, Vector3(19.75, 25.60, az), Vector3(0.28, 3.20, 0.28), "timber_beam_dark", 2.5, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "SkywalkArchBeam_%.0f" % az, Vector3(17.00, 27.20, az), Vector3(6.10, 0.28, 0.32), "timber_beam_dark", 2.5, Color.WHITE, false, 2)
		for ksgn in [-1.0, 1.0]:
			var kb := _mats.add_rotated_textured_box(g, "SkywalkArchKnee_%.0f_%.0f" % [az, ksgn], Vector3(17.0 + ksgn * 2.25, 26.72, az), Vector3(0.95, 0.20, 0.22), 0.0, "timber_beam_dark", 1.8, Color.WHITE, false, 2)
			kb.rotation_degrees.z = ksgn * 40.0
		R26Props3D.add_3d_windbell_arch_garland(g, _mats, "SkywalkGarland3D_%.0f" % az, Vector3(17.0, 25.95, az + 0.16), 5.0, 1.15, 0.0)
		_add_hanging_windbell(g, "SkywalkBell_%.0f" % az, Vector3(17.0, 27.06, az), az * 0.3)
		_add_lantern(g, "SkywalkLamp_%.0f" % az, Vector3(14.55, 24.0, az + 2.2), 1.35, 9.0, az * 0.2)


func _register_anchors() -> void:
	_elev_call_anchors = [
		{
			"id": "elevator_call_0",
			"kind": "elevator_call",
			"stop_idx": 0,
			"pos": Vector3(18.4, 0.0, 47.35),
			"radius": 2.8,
			"label": "[E] 呼唤风铃机械升降机（0m 码头站）",
			"prompt": "[E] 升降机控制台（0m / +12m / +24m）",
		},
		{
			"id": "elevator_call_1",
			"kind": "elevator_call",
			"stop_idx": 1,
			"pos": Vector3(18.4, 12.0, 47.35),
			"radius": 2.8,
			"label": "[E] 呼唤风铃机械升降机（+12m 崖壁站）",
			"prompt": "[E] 升降机控制台（0m / +12m / +24m）",
		},
		{
			"id": "elevator_call_2",
			"kind": "elevator_call",
			"stop_idx": 2,
			"pos": Vector3(18.4, 24.0, 47.35),
			"radius": 2.8,
			"label": "[E] 呼唤风铃机械升降机（+24m 主城站）",
			"prompt": "[E] 升降机控制台（0m / +12m / +24m）",
		},
		{
			"id": "elevator_car_panel",
			"kind": "elevator_panel",
			"stop_idx": -1,
			"pos": Vector3(ELEV_X + 1.15, _elev_y, ELEV_Z - 1.25),
			"radius": 2.8,
			"label": "[E] 操作机械升降机（选择楼层 0m / +12m / +24m）",
			"prompt": "[E] 升降机楼层选择",
		},
	]

	_shop_anchors = [
		{
			"id": "cliff_tea_stall",
			"name": "崖壁草药茶摊",
			"title": "崖壁草药茶摊",
			"service": "tea",
			"shop_type": "tea",
			"pos": Vector3(-18.0, 12.0, 30.8),
			"yaw_deg": 0.0,
			"npc_id": "cliff_tea_keeper",
			"radius": 2.7,
			"label": "[E] 崖壁草药茶摊（山风清茶）",
			"prompt": "[E] 崖壁草药茶摊 · 小憩品茶",
			"line": "爬完西侧大阶梯喝一杯晨风薄荷草药茶吧，看着七孔石桥和河港可解乏啦！",
		},
	]

	_npc_anchors = [
		{
			"id": "guard_rain",
			"char_key": "guard_rain",
			"name": "城门卫兵雷恩",
			"name_zh": "城门卫兵雷恩",
			"role": "七孔桥关卡卫兵",
			"service": "",
			"pos": Vector3(-31.0, 12.0, 28.4),
			"yaw_deg": -55.0,
			"shop_id": "",
			"dialogue_id": "guard_rain_talk",
			"line": "七孔古石桥通往西境麦田大道，今天商旅安稳，崖壁中城和瀑布栈道也一切平安！",
		},
		{
			"id": "cliff_tea_keeper",
			"char_key": "villager_f",
			"name": "崖壁茶摊老板娘",
			"name_zh": "崖壁茶摊老板娘",
			"role": "草药茶摊主",
			"service": "",
			"pos": Vector3(-18.0, 12.0, 28.1),
			"yaw_deg": 0.0,
			"shop_id": "cliff_tea_stall",
			"dialogue_id": "cliff_tea_talk",
			"line": "我们这些悬空吊脚屋可是用百年胡桃木斜撑在崖壁上的，推开窗就是瀑布和河港风景！",
		},
		{
			"id": "bridge_traveler",
			"char_key": "patron_b",
			"name": "石桥行商",
			"name_zh": "石桥行商",
			"role": "往来旅人",
			"service": "",
			"pos": Vector3(-55.0, 12.0, 31.2),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "bridge_traveler_talk",
			"line": "站在七孔石桥中央往下看，绿金色的峡谷河水、0m 河港水车和整座四层山城尽收眼底！",
		},
		{
			"id": "waterfall_watcher",
			"char_key": "patron_a",
			"name": "观瀑游人",
			"name_zh": "观瀑游人",
			"role": "崖壁栈道游客",
			"service": "",
			"pos": Vector3(31.8, 12.0, 41.8),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "waterfall_watcher_talk",
			"line": "瀑布从 +24m 东侧广场轰鸣而下，溅起的水雾在夕阳里像金碎玉一样亮！",
		},
	]
