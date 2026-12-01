extends Node
class_name R29InnerBuildingsBuilder

## Round 29 Circular Windbell Town — 5 Flagship Inner-Ring Enterable Buildings Builder.
## Builds:
##   1. grand_tavern  (晨风老酒馆, 2-floor 18x7.6x13m, 4 load-bearing columns, 2F bedrooms)
##   2. mia_bakery    (米娅蜂蜜面包坊, vaulted brick oven, display counter, tea cafe)
##   3. hawk_smithy   (霍克风钢锻造工坊, stone forge, bellows, anvil, weapon/armor racks)
##   4. guild_hall    (晨风冒险者行会与图书馆, circular sand-table diorama, bounty board, library)
##   5. alchemy_shop  (星露炼金药草铺, brass distillation bench, floating crystals, apothecary shelves)

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R29Kit := preload("res://scripts/round29_circular_city/r29_building_kit.gd")

const LAYER_WALKABLE := R29Kit.LAYER_WALKABLE
const LAYER_SOLID := R29Kit.LAYER_SOLID
const LAYER_GUARDRAIL := R29Kit.LAYER_GUARDRAIL

var _mats: R29Materials = null
var _root: Node3D = null
var _buildings: Array[Dictionary] = []

var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []

var _anim_t: float = 0.0
var _pulse_lights: Array[Dictionary] = []
var _flame_plumes: Array[Node3D] = []
var _floating_crystals: Array[Dictionary] = []


func build(world_root: Node3D, mats: R29Materials, contract: Dictionary) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "R29InnerBuildings"
	world_root.add_child(_root)

	var contract_map := _index_contract_buildings(contract)

	_build_grand_tavern(contract_map)
	_build_mia_bakery(contract_map)
	_build_hawk_smithy(contract_map)
	_build_guild_hall(contract_map)
	_build_alchemy_shop(contract_map)


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_buildings.clear()
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_anim_t = 0.0
	_pulse_lights.clear()
	_flame_plumes.clear()
	_floating_crystals.clear()


func step_animations(dt: float) -> void:
	var step_dt := clampf(dt, 0.0, 0.1)
	_anim_t += step_dt

	for fl in _pulse_lights:
		var ol := fl.get("light", null) as OmniLight3D
		if ol != null and is_instance_valid(ol):
			var base_e := float(fl.get("base", 2.0))
			var ph := float(fl.get("phase", 0.0))
			var spd := float(fl.get("speed", 7.4))
			var amp := float(fl.get("amp", 0.10))
			ol.light_energy = base_e * (1.0 + amp * sin(_anim_t * spd + ph) + amp * 0.45 * cos(_anim_t * (spd * 1.7) + ph))

	for fp in _flame_plumes:
		if fp != null and is_instance_valid(fp):
			fp.scale = Vector3(
				1.0 + 0.05 * sin(_anim_t * 8.6),
				0.94 + 0.12 * sin(_anim_t * 12.2 + 0.5),
				1.0 + 0.05 * cos(_anim_t * 9.8)
			)

	for fc in _floating_crystals:
		var node := fc.get("node", null) as Node3D
		if node != null and is_instance_valid(node):
			var base_y := float(fc.get("base_y", 0.0))
			var ph := float(fc.get("phase", 0.0))
			node.position.y = base_y + sin(_anim_t * 2.2 + ph) * 0.042
			node.rotation_degrees.y = wrapf(node.rotation_degrees.y + step_dt * 34.0, 0.0, 360.0)


func get_buildings() -> Array[Dictionary]:
	return _buildings.duplicate()


func update_buildings_state(
	player_pos: Vector3,
	party_pos: Array[Vector3],
	cam_pos: Vector3,
	dt: float
) -> Dictionary:
	var active_state: Dictionary = {}
	var max_blend := 0.0
	var any_near := false

	for b in _buildings:
		var st := R29Kit.update_building_state(b, player_pos, party_pos, cam_pos, dt)
		max_blend = maxf(max_blend, float(st.get("indoor_blend", 0.0)))
		if bool(st.get("any_near_door", false)):
			any_near = true
		if bool(st.get("in_seamless_interior", false)) and active_state.is_empty():
			active_state = st

	if not active_state.is_empty():
		return active_state

	return {
		"in_seamless_interior": false,
		"building_id": "",
		"room_title": "",
		"floor_idx": 0,
		"recommended_cam_dist": 8.0,
		"recommended_cam_pitch": -21.0,
		"recommended_cam_fov": 50.0,
		"indoor_blend": max_blend,
		"any_near_door": any_near,
		"active_cam_blocker_rid": RID(),
	}


func get_camera_exclude_rids() -> Array[RID]:
	var out: Array[RID] = []
	for b in _buildings:
		var cbody := b.get("cam_blocker_body", null) as StaticBody3D
		if cbody != null and is_instance_valid(cbody):
			out.append(cbody.get_rid())
	return out


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


# ---------------------------------------------------------------------------
# Shared Helpers
# ---------------------------------------------------------------------------
func _index_contract_buildings(contract: Dictionary) -> Dictionary:
	var out := {}
	var arr := contract.get("buildings", []) as Array
	for item in arr:
		if item is Dictionary:
			var d := item as Dictionary
			var bid := str(d.get("id", ""))
			if not bid.is_empty():
				out[bid] = d
	return out


func _build_cfg(contract_map: Dictionary, bid: String, defaults: Dictionary) -> Dictionary:
	var cfg := defaults.duplicate(true)
	if contract_map.has(bid):
		var c := contract_map[bid] as Dictionary
		if c.has("name_zh"):
			cfg["name_zh"] = str(c["name_zh"])
		if c.has("center"):
			var ca := c["center"] as Array
			if ca.size() >= 3:
				cfg["center"] = Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
		if c.has("face_target_xz"):
			var fa := c["face_target_xz"] as Array
			if fa.size() >= 2:
				cfg["face_target_xz"] = Vector2(float(fa[0]), float(fa[1]))
		if c.has("size"):
			var sa := c["size"] as Array
			if sa.size() >= 3:
				cfg["width"] = float(sa[0])
				cfg["wall_h"] = float(sa[1])
				cfg["depth"] = float(sa[2])
		if c.has("cam_dist"):
			cfg["cam_dist"] = float(c["cam_dist"])
		if c.has("cam_pitch_deg"):
			cfg["cam_pitch_deg"] = float(c["cam_pitch_deg"])
		if c.has("cam_fov"):
			cfg["cam_fov"] = float(c["cam_fov"])
	return cfg


func _create_and_register(cfg: Dictionary) -> Dictionary:
	var b := R29Kit.create_building(_root, _mats, cfg)
	b["size"] = Vector3(float(b["width"]), float(b["wall_h"]), float(b["depth"]))
	_buildings.append(b)
	_record_audit(b, "bld_" + str(b["id"]), "building", Vector3.ZERO, b["size"] as Vector3, 0.0, b["root"] as Node3D)
	return b


func _wpos(b: Dictionary, local_pos: Vector3) -> Vector3:
	return (b["local_to_world"] as Callable).call(local_pos) as Vector3


func _wyaw(b: Dictionary, local_yaw_deg: float) -> float:
	return wrapf(float(b["yaw_deg"]) + local_yaw_deg, -180.0, 180.0)


func _record_audit(
	b: Dictionary,
	id_str: String,
	cat: String,
	local_base_pos: Vector3,
	size: Vector3,
	local_floor_y: float,
	node: Node3D = null
) -> void:
	var w_floor := _wpos(b, Vector3(local_base_pos.x, local_floor_y, local_base_pos.z))
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": _wpos(b, local_base_pos),
		"size": size,
		"floor_y": w_floor.y,
		"yaw": node.rotation_degrees.y if node != null else float(b["yaw_deg"]),
		"node": node,
	})


func _add_box_col(
	b: Dictionary,
	cname: String,
	local_center: Vector3,
	size: Vector3,
	rot_y_deg: float = 0.0,
	col_layer: int = LAYER_SOLID
) -> void:
	var body := R29Kit._get_col_body_for_layer(b, col_layer)
	R29Kit._add_col_shape(body, cname, local_center, size, Vector3(0.0, rot_y_deg, 0.0))


func _add_cyl_col(
	b: Dictionary,
	cname: String,
	local_center: Vector3,
	radius: float,
	height: float,
	col_layer: int = LAYER_SOLID
) -> void:
	var body := R29Kit._get_col_body_for_layer(b, col_layer)
	R29Kit._add_cyl_col_shape(body, cname, local_center, radius, height)


func _add_potted_plant(
	b: Dictionary,
	pname: String,
	local_pos: Vector3,
	scale_m: float = 0.80,
	yaw_deg: float = 0.0
) -> void:
	var int_root := b["interior_root"] as Node3D
	R27Props3D.add_3d_potted_plant(int_root, _mats, pname, local_pos, scale_m, yaw_deg)
	_add_cyl_col(b, pname + "_Col", local_pos + Vector3(0.0, 0.44 * scale_m, 0.0), 0.30 * scale_m, 0.88 * scale_m)


func _add_wheat_sheaf(
	b: Dictionary,
	wname: String,
	local_pos: Vector3,
	scale_m: float = 0.92,
	yaw_deg: float = 0.0
) -> void:
	var int_root := b["interior_root"] as Node3D
	R27Props3D.add_3d_wheat_sheaf(int_root, _mats, wname, local_pos, scale_m, yaw_deg)
	_add_cyl_col(b, wname + "_Col", local_pos + Vector3(0.0, 0.58 * scale_m, 0.0), 0.38 * scale_m, 1.16 * scale_m)


func _add_wall_hanging_herbs(
	b: Dictionary,
	wall_side: String,
	hname: String,
	local_pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float
) -> void:
	var wgroups := b["wall_groups"] as Dictionary
	var parent_grp: Node3D = wgroups.get(wall_side, b["interior_root"]) as Node3D
	var herb := R27Props3D.add_3d_hanging_herbs(parent_grp, _mats, hname, local_pos, width_m, height_m, yaw_deg)
	if herb != null:
		_mats.mark_no_batch(herb)


func _add_quench_tub(
	b: Dictionary,
	tname: String,
	local_pos: Vector3,
	yaw_deg: float = 0.0
) -> void:
	# Iron-banded oak smithy quench tub with dark water fill (zero floating fish/ice props)
	R29Kit.add_furniture_box(b, _mats, tname + "_Body", local_pos + Vector3(0.0, 0.42, 0.0), Vector3(0.76, 0.84, 0.76), "wood_oak_furniture", 1.5, Color(0.84, 0.74, 0.62), yaw_deg, false)
	R29Kit.add_furniture_box(b, _mats, tname + "_HoopLo", local_pos + Vector3(0.0, 0.22, 0.0), Vector3(0.82, 0.08, 0.82), "curb_stone", 1.0, Color(0.30, 0.32, 0.36), yaw_deg, false)
	R29Kit.add_furniture_box(b, _mats, tname + "_HoopHi", local_pos + Vector3(0.0, 0.68, 0.0), Vector3(0.82, 0.08, 0.82), "curb_stone", 1.0, Color(0.30, 0.32, 0.36), yaw_deg, false)
	R29Kit.add_furniture_box(b, _mats, tname + "_Water", local_pos + Vector3(0.0, 0.86, 0.0), Vector3(0.64, 0.04, 0.64), "water_stone_moss", 1.0, Color(0.28, 0.68, 0.74), yaw_deg, false)
	_add_box_col(b, tname + "_Col", local_pos + Vector3(0.0, 0.44, 0.0), Vector3(0.82, 0.88, 0.82), yaw_deg, LAYER_SOLID)


func _add_bottle_cabinet(
	b: Dictionary,
	cname: String,
	local_base: Vector3,
	length_z: float,
	height: float,
	yaw_deg: float,
	tints_mode: String = "tavern"
) -> void:
	var int_root := b["interior_root"] as Node3D
	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw_deg))

	var g := Node3D.new()
	g.name = cname
	g.position = local_base
	g.rotation_degrees.y = yaw_deg
	int_root.add_child(g)

	# Cabinet body + dark back panel + cornice inside local frame (facing -X)
	R29Kit._add_vis_box(g, _mats, "CabBody", Vector3(0.22, height * 0.5, 0.0), Vector3(0.44, height, length_z), "wood_oak_furniture", 2.8)
	R29Kit._add_vis_box(g, _mats, "CabBack", Vector3(-0.02, height * 0.5, 0.0), Vector3(0.04, height - 0.14, length_z - 0.14), "wood_planks_oak", 2.5, Color(0.55, 0.44, 0.34))
	R29Kit._add_vis_box(g, _mats, "CabCornice", Vector3(0.02, height + 0.10, 0.0), Vector3(0.92, 0.20, length_z + 0.16), "timber_beam_dark", 2.5)

	var display := R27Props3D.add_3d_bar_bottles_cabinet(g, _mats, Vector3(-0.04, 0.0, 0.0), maxf(1.2, length_z - 0.30), -1.0)
	if tints_mode == "alchemy" and display != null:
		# Recolor a subset of bottles with glowing emerald/gold alchemy aura jars
		var idx := 0
		for ch in display.get_children():
			if ch is MeshInstance3D and String(ch.name).begins_with("Bot_"):
				if idx % 3 == 0:
					(ch as MeshInstance3D).material_override = _mats.get_world_mat(
						"plaster_sage_trim", Vector2.ONE, Color(0.40, 1.05, 0.72), false, false, 0.85, Color(0.35, 1.0, 0.72)
					)
				elif idx % 5 == 0:
					(ch as MeshInstance3D).material_override = _mats.get_world_mat(
						"plaster_warm_ochre", Vector2.ONE, Color(1.12, 0.92, 0.36), false, false, 0.75, Color(1.0, 0.82, 0.36)
					)
				idx += 1

	# Unified collider covering BOTH cabinet body AND protruding shelf planks
	_add_box_col(
		b, cname + "_Col",
		local_base + basis_y * Vector3(0.0, height * 0.5, 0.0),
		Vector3(0.94, height + 0.16, length_z + 0.12),
		yaw_deg, LAYER_SOLID
	)


func _add_pulse_light(
	b: Dictionary,
	lname: String,
	local_pos: Vector3,
	col: Color,
	energy: float,
	range_m: float,
	amp: float = 0.08,
	speed: float = 7.5
) -> OmniLight3D:
	var int_root := b["interior_root"] as Node3D
	var ol := OmniLight3D.new()
	ol.name = lname
	ol.position = local_pos
	ol.light_color = col
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	int_root.add_child(ol)
	_pulse_lights.append({
		"light": ol,
		"base": energy,
		"phase": local_pos.x * 0.7 + local_pos.z * 0.9,
		"amp": amp,
		"speed": speed,
	})
	return ol


func _add_balustrade_run(
	b: Dictionary,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	height_m: float = 1.00
) -> void:
	var int_root := b["interior_root"] as Node3D
	var delta := p1 - p0
	var run_len := Vector2(delta.x, delta.z).length()
	if run_len < 0.25:
		return
	var yaw_deg := rad_to_deg(atan2(delta.x, delta.z))
	var mid := (p0 + p1) * 0.5

	# Posts along run (non-overlapping top/mid rails sit strictly between post top and floor)
	var n_posts := maxi(2, int(round(run_len / 1.50)) + 1)
	var post_h := height_m - 0.12
	for i in range(n_posts):
		var t := float(i) / float(n_posts - 1)
		var pt := p0.lerp(p1, t)
		R29Kit._add_vis_box(int_root, _mats, "%s_Post_%d" % [rname, i], pt + Vector3(0.0, post_h * 0.5, 0.0), Vector3(0.10, post_h, 0.10), "timber_beam_dark", 1.2, Color.WHITE, yaw_deg, true)

	R29Kit._add_vis_box(int_root, _mats, rname + "_TopRail", mid + Vector3(0.0, height_m - 0.05, 0.0), Vector3(0.12, 0.10, run_len), "wood_oak_furniture", 2.0, Color.WHITE, yaw_deg, true)
	R29Kit._add_vis_box(int_root, _mats, rname + "_MidRail", mid + Vector3(0.0, height_m * 0.48, 0.0), Vector3(0.07, 0.07, maxf(0.20, run_len - 0.14)), "timber_beam_dark", 1.8, Color.WHITE, yaw_deg, true)
	_add_box_col(b, rname + "_Col", mid + Vector3(0.0, height_m * 0.54, 0.0), Vector3(0.18, height_m + 0.08, run_len), yaw_deg, LAYER_GUARDRAIL)


func _add_npc(
	b: Dictionary,
	nid: String,
	char_key: String,
	name_zh: String,
	local_pos: Vector3,
	local_yaw_deg: float,
	role: String,
	service: String = "",
	shop_id: String = "",
	dialogue_id: String = "",
	lines: Array[String] = []
) -> void:
	var d := {
		"id": nid,
		"char_key": char_key,
		"name": name_zh,
		"name_zh": name_zh,
		"kind": "resident",
		"role": role,
		"service": service,
		"shop_id": shop_id,
		"dialogue_id": dialogue_id,
		"pos": _wpos(b, local_pos),
		"yaw_deg": _wyaw(b, local_yaw_deg),
		"tier": "0m",
	}
	if not lines.is_empty():
		d["lines"] = lines
	_npc_anchors.append(d)


# ---------------------------------------------------------------------------
# 1. grand_tavern — 晨风老酒馆 (18.0 x 7.6 x 13.0, 2 Floors)
# ---------------------------------------------------------------------------
func _build_grand_tavern(contract_map: Dictionary) -> void:
	var cfg := _build_cfg(contract_map, "grand_tavern", {
		"id": "grand_tavern",
		"name_zh": "晨风老酒馆",
		"center": Vector3(-26.0, 0.0, 24.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 18.0,
		"wall_h": 7.6,
		"depth": 13.0,
		"roof_h": 3.0,
		"has_second_floor": true,
		"floor_2f_y": 3.9,
		"roof_tex": "roof_terracotta",
		"wall_tex": "plaster_timber_cream",
		"floor_tex": "wood_planks_oak",
		"plinth_tex": "stone_foundation",
		"door_width": 2.6,
		"door_height": 2.9,
		"door_x": 0.0,
		"sign_kind": "tavern",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-8.08, 2.8),
		"has_dormers": true,
		"cam_dist": 9.8,
		"cam_pitch_deg": -20.0,
		"cam_fov": 50.0,
		"windows": [
			{"wall": "front", "offset": -5.2, "y": 1.85, "w": 1.9, "h": 1.55},
			{"wall": "front", "offset": 5.2, "y": 1.85, "w": 1.9, "h": 1.55},
			{"wall": "front", "offset": -5.2, "y": 5.35, "w": 1.65, "h": 1.40},
			{"wall": "front", "offset": 0.0, "y": 5.35, "w": 1.75, "h": 1.40},
			{"wall": "front", "offset": 5.2, "y": 5.35, "w": 1.65, "h": 1.40},
			{"wall": "back", "offset": -4.6, "y": 1.90, "w": 1.85, "h": 1.55},
			{"wall": "back", "offset": 0.0, "y": 1.90, "w": 1.85, "h": 1.55},
			{"wall": "back", "offset": 4.6, "y": 1.90, "w": 1.85, "h": 1.55},
			{"wall": "back", "offset": -4.6, "y": 5.35, "w": 1.65, "h": 1.40},
			{"wall": "back", "offset": 0.0, "y": 5.35, "w": 1.65, "h": 1.40},
			{"wall": "back", "offset": 4.6, "y": 5.35, "w": 1.65, "h": 1.40},
			{"wall": "left", "offset": -1.70, "y": 1.90, "w": 1.60, "h": 1.50},
			{"wall": "left", "offset": -3.70, "y": 5.35, "w": 1.50, "h": 1.35},
			{"wall": "left", "offset": 0.25, "y": 5.35, "w": 1.50, "h": 1.35},
			{"wall": "right", "offset": -3.2, "y": 5.35, "w": 1.65, "h": 1.40},
			{"wall": "right", "offset": 3.2, "y": 5.35, "w": 1.65, "h": 1.40},
		],
	})
	var b := _create_and_register(cfg)
	var int_root := b["interior_root"] as Node3D

	# 1F Center Carpet & wide clear entry aisle (z in [-3.4, +6.1], x in [-1.6, +1.6])
	R29Kit.add_rug(b, _mats, "TavernCenterCarpet", Vector3(0.0, 0.0, 0.90), Vector2(3.10, 7.60), 0.0, Color(0.76, 0.24, 0.20))

	# East Wall Bar Wing (x = +5.5 bar counter, bottle cabinet against east wall x = +8.10)
	_add_bottle_cabinet(b, "TavernBottleCabinet", Vector3(8.10, 0.0, 0.0), 6.80, 3.00, 0.0, "tavern")
	_add_pulse_light(b, "TavernBarWarmLight", Vector3(7.10, 2.50, 0.0), Color("#FFCD74"), 1.65, 9.0, 0.05, 4.2)

	R29Kit.add_counter(b, _mats, "TavernBarCounter", Vector3(5.55, 0.0, -0.20), 6.20, 0.80, 1.06, 90.0, "wood_oak_furniture")
	_record_audit(b, "tavern_bar_counter", "furniture", Vector3(5.55, 0.0, -0.20), Vector3(0.94, 1.06, 6.34), 0.0, int_root)

	# Bar Mugs & Feast Platter on counter top (y = 1.06)
	for mz in [-2.1, -0.1, 1.7]:
		R27Props3D.add_3d_beer_mugs(int_root, _mats, "BarCounterMugs_%.1f" % mz, Vector3(5.55, 1.06, mz), 0.95, 15.0)
	R27Props3D.add_3d_food_feast(int_root, _mats, "BarCounterFeast", Vector3(5.55, 1.06, -1.10), 0.85, 90.0)

	# 4 Oak Bar Stools along customer side of bar (x = +4.45)
	for sz in [-2.2, -0.8, 0.6, 2.0]:
		R29Kit.add_furniture_box(b, _mats, "BarStoolSeat_%.1f" % sz, Vector3(4.45, 0.64, sz), Vector3(0.42, 0.08, 0.42), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, false)
		R29Kit.add_furniture_box(b, _mats, "BarStoolLeg_%.1f" % sz, Vector3(4.45, 0.30, sz), Vector3(0.20, 0.60, 0.20), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
		_add_cyl_col(b, "BarStoolCol_%.1f" % sz, Vector3(4.45, 0.34, sz), 0.24, 0.68, LAYER_SOLID)
		_record_audit(b, "tavern_stool_%.1f" % sz, "furniture", Vector3(4.45, 0.0, sz), Vector3(0.42, 0.68, 0.42), 0.0, int_root)

	# SE Ale Barrel Cluster
	R29Kit.add_barrel_cluster(b, _mats, "TavernBarrelsSE", Vector3(7.15, 0.0, 4.70), 3, 25.0)

	# West Stone Hearth Fireplace (opening +X at x = -7.95, z = +2.80)
	var h_omni := R29Kit.add_hearth_fireplace(b, _mats, "TavernWestHearth", Vector3(-7.95, 0.0, 2.80), 90.0, 1.05)
	if h_omni != null:
		h_omni.omni_range = 13.0
	R27Props3D.add_3d_hearth_kettle(int_root, _mats, "TavernHearthKettle", Vector3(-7.68, 0.14, 2.80), true)
	R29Kit.add_wall_shield(int_root, _mats, "TavernHearthShield", Vector3(-7.40, 2.55, 2.80), 0.95, 1.10, 90.0)
	_record_audit(b, "tavern_hearth", "furniture", Vector3(-7.95, 0.0, 2.80), Vector3(1.75, 3.0, 2.30), 0.0, int_root)

	# Cozy Bard Performance Platform in NW Corner (clear of staircase foot (-5.5, 0, -3.5)!)
	R29Kit.add_walkable_deck(b, _mats, "BardStageDeck", Vector3(-7.35, 0.12, -4.80), Vector3(2.15, 0.24, 2.05), "wood_oak_furniture", 2.5)
	R29Kit.add_rug(b, _mats, "BardStageRug", Vector3(-7.35, 0.24, -4.80), Vector2(1.75, 1.65), 0.0, Color(0.76, 0.24, 0.20))
	R29Kit.add_furniture_box(b, _mats, "BardStageTapestry", Vector3(-7.35, 1.95, -6.02), Vector3(1.80, 1.85, 0.08), "tapestry_windbell", 1.8, Color.WHITE, 0.0, true, LAYER_SOLID)
	_record_audit(b, "tavern_bard_stage", "furniture", Vector3(-7.35, 0.0, -4.80), Vector3(2.15, 0.24, 2.05), 0.0, int_root)

	# 4 Oak Dining Table Sets (arranged so central aisle AND path (0,1.4)->(-5.5,-3.5) are 100% clear!)
	var tables := [
		["TavernTable_SW", Vector3(-2.85, 0.0, 3.70)],
		["TavernTable_NWC", Vector3(-2.55, 0.0, -4.40)],
		["TavernTable_NE", Vector3(2.35, 0.0, -3.90)],
		["TavernTable_SE", Vector3(2.35, 0.0, 3.70)],
	]
	for tb in tables:
		var tname := str(tb[0])
		var tpos := tb[1] as Vector3
		R29Kit.add_table_set(b, _mats, tname, tpos, Vector2(1.70, 0.92), 0.0, true, true)
		_record_audit(b, tname, "furniture", tpos, Vector3(1.70, 0.80, 0.92), 0.0, int_root)

	# Solid Wide Interior Staircase (matches G1 waypoints: (-5.5,0,-3.5) -> (-5.5,2.0,-0.5) -> (-5.5,3.9,2.2))
	R29Kit.add_interior_stair(b, _mats, "TavernMainStair", Vector3(-5.5, 0.0, -3.30), Vector3(-5.5, 3.90, 1.85), 1.80, 12)

	# 2F Mezzanine Gallery (y = 3.90m, slab thickness 0.24m -> center y = 3.78m, non-overlapping slabs clearing Belt2F_Beam_+-1!)
	R29Kit.add_walkable_deck(b, _mats, "Mezz2F_SWLanding", Vector3(-4.55, 3.78, 3.93), Vector3(4.40, 0.24, 4.06), "wood_planks_oak", 3.5)
	R29Kit.add_walkable_deck(b, _mats, "Mezz2F_WestBridge", Vector3(-3.40, 3.78, -0.29), Vector3(2.10, 0.24, 4.38), "wood_planks_oak", 3.5)
	R29Kit.add_walkable_deck(b, _mats, "Mezz2F_NorthWing", Vector3(0.0, 3.78, -4.22), Vector3(16.94, 0.24, 3.48), "wood_planks_oak", 3.5)

	# 4 Solid Timber Load-Bearing Columns (y in [0.0, 3.44]) + 2 Cross-Beams (y in [3.44, 3.66]) supporting 2F (y in [3.66, 3.90])
	var col_pts: Array[Vector3] = [
		Vector3(-2.52, 1.72, -2.68),
		Vector3(3.50, 1.72, -2.68),
		Vector3(-2.52, 1.72, 1.90),
		Vector3(-2.52, 1.72, 5.85),
	]
	for ci in range(col_pts.size()):
		var cp: Vector3 = col_pts[ci]
		R29Kit.add_furniture_box(b, _mats, "TavernLoadCol_%d" % ci, cp, Vector3(0.28, 3.44, 0.28), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
		_record_audit(b, "tavern_col_%d" % ci, "furniture", Vector3(cp.x, 0.0, cp.z), Vector3(0.28, 3.44, 0.28), 0.0, int_root)

	# Non-overlapping structural cross-beams directly beneath 2F mezzanine edges
	R29Kit.add_furniture_box(b, _mats, "TavernCrossBeam_N", Vector3(0.0, 3.55, -2.68), Vector3(17.0, 0.22, 0.20), "timber_beam_dark", 3.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29Kit.add_furniture_box(b, _mats, "TavernCrossBeam_W", Vector3(-2.52, 3.55, 1.70), Vector3(0.20, 0.22, 8.30), "timber_beam_dark", 3.0, Color.WHITE, 0.0, true, LAYER_SOLID)

	# 2F Timber Railings (LAYER_GUARDRAIL = 32, leaving stair landing x in [-6.47,-4.53] at z=1.90 open!)
	_add_balustrade_run(b, "MezzRail_NorthMain", Vector3(-2.35, 3.90, -2.58), Vector3(8.45, 3.90, -2.58), 1.00)
	_add_balustrade_run(b, "MezzRail_NorthWestLip", Vector3(-8.45, 3.90, -2.58), Vector3(-6.55, 3.90, -2.58), 1.00)
	_add_balustrade_run(b, "MezzRail_BridgeEast", Vector3(-2.43, 3.90, -2.42), Vector3(-2.43, 3.90, 5.92), 1.00)
	_add_balustrade_run(b, "MezzRail_BridgeWest", Vector3(-4.37, 3.90, -2.42), Vector3(-4.37, 3.90, 1.88), 1.00)
	_add_balustrade_run(b, "MezzRail_LandingNorth", Vector3(-4.26, 3.90, 1.98), Vector3(-2.54, 3.90, 1.98), 1.00)
	_add_balustrade_run(b, "MezzRail_LandingWest", Vector3(-6.68, 3.90, 1.98), Vector3(-6.68, 3.90, 5.92), 1.00)

	# 2F Cozy Guest Bedroom Alcove 1 (NW Wing)
	R29Kit.add_rug(b, _mats, "Alcove2F_NW_Rug", Vector3(-6.35, 3.90, -4.35), Vector2(2.60, 2.40), 0.0, Color(0.76, 0.24, 0.20))
	R29Kit.add_bed(b, _mats, "Alcove2F_NW_Bed", Vector3(-6.80, 3.90, -4.85), 0.0, Color(0.98, 0.90, 0.80))
	R29Kit.add_furniture_box(b, _mats, "Alcove2F_NW_Nightstand", Vector3(-5.45, 3.90 + 0.28, -5.55), Vector3(0.56, 0.56, 0.56), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "Alcove2F_NW_Lamp", Vector3(-5.45, 3.90 + 0.56, -5.55), 0.34, 0.42, 1.55, true)
	R29Kit.add_bookshelf(b, _mats, "Alcove2F_NW_Shelf", Vector3(-8.15, 3.90, -5.30), 1.10, 1.95, 90.0)
	_record_audit(b, "tavern_2f_bed_nw", "furniture", Vector3(-6.80, 3.90, -4.85), Vector3(1.32, 0.65, 1.94), 3.90, int_root)

	# 2F Cozy Guest Bedroom Alcove 2 (NE Wing)
	R29Kit.add_rug(b, _mats, "Alcove2F_NE_Rug", Vector3(6.35, 3.90, -4.35), Vector2(2.60, 2.40), 0.0, Color(0.24, 0.56, 0.62))
	R29Kit.add_bed(b, _mats, "Alcove2F_NE_Bed", Vector3(6.80, 3.90, -4.85), 0.0, Color(0.78, 0.88, 0.98))
	R29Kit.add_furniture_box(b, _mats, "Alcove2F_NE_Nightstand", Vector3(5.45, 3.90 + 0.28, -5.55), Vector3(0.56, 0.56, 0.56), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "Alcove2F_NE_Lamp", Vector3(5.45, 3.90 + 0.56, -5.55), 0.34, 0.42, 1.55, true)
	R29Kit.add_bookshelf(b, _mats, "Alcove2F_NE_Shelf", Vector3(8.15, 3.90, -5.30), 1.10, 1.95, -90.0)
	_record_audit(b, "tavern_2f_bed_ne", "furniture", Vector3(6.80, 3.90, -4.85), Vector3(1.32, 0.65, 1.94), 3.90, int_root)

	# 2F Central Library Lounge & SW Landing Plant
	R29Kit.add_bookshelf(b, _mats, "Lounge2F_ShelfL", Vector3(-1.80, 3.90, -5.70), 1.25, 2.05, 0.0)
	R29Kit.add_bookshelf(b, _mats, "Lounge2F_ShelfR", Vector3(1.80, 3.90, -5.70), 1.25, 2.05, 0.0)
	R29Kit.add_table_set(b, _mats, "Lounge2F_TeaTable", Vector3(0.0, 3.90, -4.20), Vector2(1.35, 0.82), 0.0, false, true)
	_add_potted_plant(b, "Landing2F_Plant", Vector3(-6.05, 3.90, 5.45), 0.80, 20.0)
	R29Kit.add_furniture_box(b, _mats, "Landing2F_Bench", Vector3(-3.65, 3.90 + 0.24, 5.55), Vector3(1.35, 0.48, 0.52), "wood_oak_furniture", 1.8, Color.WHITE, 0.0, true, LAYER_SOLID)

	# 2F Warm Bounce Lights (keeps 2F bright >= 0.34 luma!)
	_add_pulse_light(b, "Tavern2F_WarmNW", Vector3(-5.8, 5.9, -3.5), Color("#FFE0A4"), 1.65, 10.5, 0.04, 3.5)
	_add_pulse_light(b, "Tavern2F_WarmNE", Vector3(5.8, 5.9, -3.5), Color("#FFE0A4"), 1.65, 10.5, 0.04, 3.8)
	_add_pulse_light(b, "Tavern2F_WarmSW", Vector3(-4.5, 5.8, 3.5), Color("#FFE0A4"), 1.55, 9.5, 0.04, 3.2)

	# Tavern Banners hung high overhead (clear of Lounge2F bookshelves & back windows)
	R29Kit.add_pennant_banner(int_root, _mats, "TavernBanner_W", Vector3(-3.10, 4.90, -5.96), 0.72, 1.35, 0.0, "crimson_gold", true)
	R29Kit.add_pennant_banner(int_root, _mats, "TavernBanner_E", Vector3(3.10, 4.90, -5.96), 0.72, 1.35, 0.0, "crimson_gold", true)

	# NPCs & Inn Rest Interaction Anchor
	_add_npc(b, "marta", "marta", "掌柜 玛尔塔", Vector3(6.85, 0.0, -0.20), -90.0, "innkeeper", "inn_rest", "", "", [
		"欢迎来到晨风老酒馆！环城大道的暖风从大窗吹进来，刚出炉的麦酒与炙肉正冒着香气呢。",
		"想在二楼客房美美歇一晚吗？只要 30G 就能让全队恢复全部生命与魔力。",
	])
	_add_npc(b, "tavern_bard", "bard", "吟游诗人 布林", Vector3(-7.35, 0.24, -4.80), 135.0, "bard", "", "", "", [
		"♪ 喷泉的风铃映着金黄晚霞，双环大道连起四方旅人的家～",
		"走上木梯穿过二楼回廊，就能俯瞰整座大厅的壁炉暖火和欢笑声！",
	])
	_add_npc(b, "tavern_patron_a", "patron_a", "老水手 格雷", Vector3(-1.50, 0.0, 3.70), -90.0, "patron", "", "", "", [
		"刚才在南半月翡翠港湾系好帆船，顺着石阶走两步就闻到老酒馆的麦酒香啦！",
	])
	_add_npc(b, "tavern_patron_b", "patron_b", "石匠 托马斯", Vector3(0.98, 0.0, -3.90), 90.0, "patron", "", "", "", [
		"四根实木承重柱托起整片二楼客房回廊，这手艺在全镇也是顶呱呱的。",
	])

	_interact_anchors.append({
		"id": "tavern_inn_rest",
		"kind": "tavern_inn_rest",
		"name": "晨风旅馆休息",
		"label": "[E] 晨风旅馆休息（30G · 回复全队 HP/MP）",
		"pos": _wpos(b, Vector3(4.30, 0.0, -0.10)),
		"radius": 2.6,
		"cost_gold": 30,
		"floor_idx": 0,
	})


# ---------------------------------------------------------------------------
# 2. mia_bakery — 米娅蜂蜜面包坊 (12.0 x 4.4 x 9.5)
# ---------------------------------------------------------------------------
func _build_mia_bakery(contract_map: Dictionary) -> void:
	var cfg := _build_cfg(contract_map, "mia_bakery", {
		"id": "mia_bakery",
		"name_zh": "米娅蜂蜜面包坊",
		"center": Vector3(26.0, 0.0, 23.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 12.0,
		"wall_h": 4.4,
		"depth": 9.5,
		"roof_h": 2.6,
		"has_second_floor": false,
		"roof_tex": "roof_slate_blue",
		"wall_tex": "plaster_warm_ochre",
		"floor_tex": "wood_planks_oak",
		"plinth_tex": "stone_foundation",
		"door_width": 2.3,
		"door_height": 2.7,
		"door_x": 0.0,
		"sign_kind": "bakery",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-0.5, -3.5),
		"has_dormers": false,
		"cam_dist": 7.6,
		"cam_pitch_deg": -22.0,
		"cam_fov": 50.0,
		"windows": [
			{"wall": "front", "offset": -3.4, "y": 1.85, "w": 1.75, "h": 1.55},
			{"wall": "front", "offset": 3.4, "y": 1.85, "w": 1.75, "h": 1.55},
			{"wall": "back", "offset": -3.7, "y": 1.90, "w": 1.50, "h": 1.45},
			{"wall": "back", "offset": 3.7, "y": 1.90, "w": 1.50, "h": 1.45},
			{"wall": "left", "offset": 0.0, "y": 1.85, "w": 1.85, "h": 1.55},
			{"wall": "right", "offset": 1.8, "y": 1.85, "w": 1.65, "h": 1.50},
		],
	})
	var b := _create_and_register(cfg)
	var int_root := b["interior_root"] as Node3D

	# Checkered Warm Rug
	R29Kit.add_rug(b, _mats, "BakeryCheckeredRug", Vector3(-0.40, 0.0, 0.90), Vector2(3.50, 4.20), 0.0, Color(0.86, 0.62, 0.28))

	# Large Brick Vaulted Baking Oven along Back Wall (z = -3.4)
	var oven_omni := R29Kit.add_hearth_fireplace(b, _mats, "BakeryBrickOven", Vector3(-0.60, 0.0, -3.55), 0.0, 1.02)
	if oven_omni != null:
		oven_omni.omni_range = 10.5
	var oven_flame := int_root.get_node_or_null("BakeryBrickOven/HearthFire3D/FlamePlumes3D") as Node3D
	if oven_flame != null:
		_flame_plumes.append(oven_flame)
	R29Kit.add_furniture_box(b, _mats, "BakeryOvenVaultCrown", Vector3(-0.60, 2.72, -3.20), Vector3(2.04, 0.56, 0.96), "hearth_brick_stone", 2.4, Color.WHITE, 0.0, true, LAYER_SOLID)
	_record_audit(b, "bakery_brick_oven", "furniture", Vector3(-0.60, 0.0, -3.55), Vector3(2.20, 2.50, 1.50), 0.0, int_root)

	# Long Oak Bakery Display Counter (x = +2.2) loaded with loaves, honey cakes & fruit crates
	R29Kit.add_counter(b, _mats, "BakeryDisplayCounter", Vector3(2.35, 0.0, -0.35), 4.60, 0.85, 1.02, 90.0, "wood_oak_furniture")
	_record_audit(b, "bakery_counter", "furniture", Vector3(2.35, 0.0, -0.35), Vector3(0.99, 1.02, 4.74), 0.0, int_root)

	R27Props3D.add_3d_food_feast(int_root, _mats, "BakeryLoavesFeastA", Vector3(2.35, 1.02, -1.45), 0.84, 90.0)
	R27Props3D.add_3d_food_feast(int_root, _mats, "BakeryLoavesFeastB", Vector3(2.35, 1.02, 0.45), 0.84, 90.0)
	# Small honey cakes & pastry crate trays (<0.36m, centered cleanly on counter top)
	R29Kit.add_furniture_box(b, _mats, "BakeryHoneyCakeTray", Vector3(2.35, 1.08, -0.50), Vector3(0.36, 0.12, 0.34), "plaster_warm_ochre", 1.0, Color(1.12, 0.84, 0.36), 8.0, false)
	R29Kit.add_furniture_box(b, _mats, "BakeryFruitCrateTop", Vector3(2.35, 1.15, 1.45), Vector3(0.36, 0.26, 0.36), "market_fruit_crates", 1.2, Color.WHITE, -6.0, false)

	# Back Bread Rack & Fruit Crates against East Wall (x = +4.90)
	R29Kit.add_furniture_box(b, _mats, "BakeryWallRack", Vector3(4.95, 1.05, -0.60), Vector3(0.68, 2.10, 3.60), "wood_oak_furniture", 2.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29Kit.add_crate_stack(b, _mats, "BakeryFruitCratesSE", Vector3(4.55, 0.0, 2.55), -15.0)

	# Flour Sacks, Wheat Sheaves & Kneading Table
	R29Kit.add_table_set(b, _mats, "BakeryKneadingTable", Vector3(-3.35, 0.0, -2.45), Vector2(1.55, 0.88), 0.0, false, false)
	R29Kit.add_furniture_box(b, _mats, "BakeryDoughLoaf", Vector3(-3.35, 0.86, -2.45), Vector3(0.34, 0.12, 0.26), "plaster_warm_ochre", 0.8, Color(1.06, 0.94, 0.68), 10.0, false)
	R29Kit.add_furniture_box(b, _mats, "BakeryFlourSackA", Vector3(-4.85, 0.32, -2.80), Vector3(0.58, 0.64, 0.56), "sail_cloth_cream", 1.5, Color(0.98, 0.94, 0.84), 12.0, true, LAYER_SOLID)
	R29Kit.add_furniture_box(b, _mats, "BakeryFlourSackB", Vector3(-4.85, 0.28, -2.05), Vector3(0.54, 0.56, 0.52), "sail_cloth_cream", 1.5, Color(0.95, 0.90, 0.78), -18.0, true, LAYER_SOLID)
	_add_wheat_sheaf(b, "BakeryWheatSheaf", Vector3(-4.85, 0.0, -3.65), 0.92, 15.0)

	# 2 Cozy Tea-Cafe Table Sets near Sunny Front-Left Window (pastry plates, no beer mugs)
	R29Kit.add_table_set(b, _mats, "BakeryCafeTable_Front", Vector3(-3.45, 0.0, 2.45), Vector2(1.22, 0.88), 0.0, true, false)
	R29Kit.add_table_set(b, _mats, "BakeryCafeTable_Mid", Vector3(-3.45, 0.0, -0.15), Vector2(1.22, 0.88), 0.0, true, false)
	R29Kit.add_furniture_box(b, _mats, "BakeryCafePlate_Front", Vector3(-3.32, 0.82, 2.45), Vector3(0.26, 0.04, 0.24), "sail_cloth_cream", 0.8, Color(1.0, 0.98, 0.92), 12.0, false)
	R29Kit.add_furniture_box(b, _mats, "BakeryCafeBun_Front", Vector3(-3.32, 0.875, 2.45), Vector3(0.15, 0.07, 0.14), "plaster_warm_ochre", 0.6, Color(1.15, 0.86, 0.34), -8.0, false)
	R29Kit.add_furniture_box(b, _mats, "BakeryCafePlate_Mid", Vector3(-3.55, 0.82, -0.15), Vector3(0.26, 0.04, 0.24), "sail_cloth_cream", 0.8, Color(1.0, 0.98, 0.92), -10.0, false)
	R29Kit.add_furniture_box(b, _mats, "BakeryCafeBun_Mid", Vector3(-3.55, 0.875, -0.15), Vector3(0.15, 0.07, 0.14), "plaster_warm_ochre", 0.6, Color(1.15, 0.86, 0.34), 14.0, false)
	_record_audit(b, "bakery_cafe_front", "furniture", Vector3(-3.45, 0.0, 2.45), Vector3(1.22, 0.80, 0.88), 0.0, int_root)

	# Hanging Dried Wheat & Herb Bundles mounted to Cutaway Back/Right walls (never float on cutaway!)
	_add_wall_hanging_herbs(b, "back", "BakeryHerbs_L", Vector3(-2.25, 2.95, -4.10), 0.95, 0.72, 0.0)
	_add_wall_hanging_herbs(b, "right", "BakeryHerbs_R", Vector3(5.15, 2.95, -1.60), 0.95, 0.72, 90.0)
	_add_potted_plant(b, "BakeryPlantSW", Vector3(-5.00, 0.0, 3.65), 0.78, 25.0)

	# Mia NPC + Bakery Shop Anchor
	_add_npc(b, "mia", "mia", "面包师米娅", Vector3(3.55, 0.0, 0.10), -90.0, "晨风面包坊店主", "", "mia_bakery", "mia_locked")
	_shop_anchors.append({
		"id": "mia_bakery",
		"name": "米娅蜂蜜面包坊",
		"title": "米娅蜂蜜面包坊",
		"service": "item_shop",
		"shop_type": "bakery",
		"pos": _wpos(b, Vector3(1.30, 0.0, 0.10)),
		"yaw_deg": _wyaw(b, 90.0),
		"npc_id": "mia",
		"radius": 2.8,
		"label": "[E] 米娅蜂蜜面包坊 · 蜂蜜面包与补给",
		"prompt": "[E] 米娅蜂蜜面包坊 · 蜂蜜面包与补给",
	})


# ---------------------------------------------------------------------------
# 3. hawk_smithy — 霍克风钢锻造工坊 (13.0 x 4.6 x 9.5)
# ---------------------------------------------------------------------------
func _build_hawk_smithy(contract_map: Dictionary) -> void:
	var cfg := _build_cfg(contract_map, "hawk_smithy", {
		"id": "hawk_smithy",
		"name_zh": "霍克风钢锻造工坊",
		"center": Vector3(-35.0, 0.0, -2.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 13.0,
		"wall_h": 4.6,
		"depth": 9.5,
		"roof_h": 2.7,
		"has_second_floor": false,
		"roof_tex": "roof_slate_blue",
		"wall_tex": "stone_foundation",
		"floor_tex": "plaza_flagstone",
		"plinth_tex": "stone_foundation",
		"door_width": 2.4,
		"door_height": 2.8,
		"door_x": 0.0,
		"sign_kind": "smithy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-4.0, -3.4),
		"has_dormers": false,
		"cam_dist": 7.8,
		"cam_pitch_deg": -22.0,
		"cam_fov": 50.0,
		"windows": [
			{"wall": "front", "offset": -3.8, "y": 1.90, "w": 1.75, "h": 1.50},
			{"wall": "front", "offset": 3.8, "y": 1.90, "w": 1.75, "h": 1.50},
			{"wall": "back", "offset": 0.4, "y": 1.95, "w": 1.70, "h": 1.45},
			{"wall": "back", "offset": 3.8, "y": 1.95, "w": 1.70, "h": 1.45},
			{"wall": "left", "offset": 1.0, "y": 1.90, "w": 1.70, "h": 1.50},
			{"wall": "right", "offset": 2.8, "y": 1.95, "w": 1.45, "h": 1.40},
		],
	})
	var b := _create_and_register(cfg)
	var int_root := b["interior_root"] as Node3D

	# Stone Forge Hearth & Chimney Hood at Back-Left (x = -3.8, z = -3.2)
	var forge_omni := R29Kit.add_hearth_fireplace(b, _mats, "HawkForgeHearth", Vector3(-3.90, 0.0, -3.40), 20.0, 1.08)
	if forge_omni != null:
		forge_omni.light_color = Color("#FF7D2A")
		forge_omni.omni_range = 12.0
	var forge_flame := int_root.get_node_or_null("HawkForgeHearth/HearthFire3D/FlamePlumes3D") as Node3D
	if forge_flame != null:
		_flame_plumes.append(forge_flame)
	_record_audit(b, "smithy_forge_hearth", "furniture", Vector3(-3.90, 0.0, -3.40), Vector3(2.20, 3.0, 1.60), 0.0, int_root)

	# Wooden Bellows beside Forge (-5.30, 0, -1.70)
	R29Kit.add_furniture_box(b, _mats, "ForgeBellowsFrame", Vector3(-5.30, 0.36, -1.70), Vector3(0.76, 0.72, 0.96), "timber_beam_dark", 1.8, Color.WHITE, 18.0, true, LAYER_SOLID)
	R29Kit.add_furniture_box(b, _mats, "ForgeBellowsBag", Vector3(-5.28, 0.84, -1.70), Vector3(0.62, 0.24, 0.82), "tavern_wood_wainscot", 1.5, Color(0.84, 0.56, 0.36), 18.0, true, LAYER_SOLID)

	# Heavy Iron Anvil on Oak Stump + Water Quench Tub (x = -1.6, z = -1.5)
	R29Kit.add_furniture_box(b, _mats, "AnvilOakStump", Vector3(-1.65, 0.28, -1.55), Vector3(0.66, 0.56, 0.66), "timber_beam_dark", 1.6, Color.WHITE, 12.0, true, LAYER_SOLID)
	R29Kit.add_furniture_box(b, _mats, "AnvilIronBody", Vector3(-1.65, 0.76, -1.55), Vector3(0.86, 0.40, 0.44), "curb_stone", 1.4, Color(0.32, 0.35, 0.40), 12.0, true, LAYER_SOLID)
	var anvil_horn_off := Basis(Vector3.UP, deg_to_rad(12.0)) * Vector3(0.58, 0.0, 0.0)
	R29Kit.add_furniture_box(b, _mats, "AnvilHorn", Vector3(-1.65, 0.81, -1.55) + anvil_horn_off, Vector3(0.28, 0.18, 0.24), "curb_stone", 1.2, Color(0.38, 0.42, 0.48), 12.0, false)
	_record_audit(b, "smithy_anvil", "furniture", Vector3(-1.65, 0.0, -1.55), Vector3(0.86, 0.96, 0.66), 0.0, int_root)

	_add_quench_tub(b, "QuenchWaterTub", Vector3(-2.90, 0.0, -1.35), 8.0)
	R29Kit.add_barrel_cluster(b, _mats, "QuenchBarrelOak", Vector3(-3.00, 0.0, -0.15), 1, 15.0)

	# Weapon & Armor Display Racks along Right & Back Walls (open timber rack + unified collider)
	R29Kit.add_furniture_box(b, _mats, "SmithyWeaponRackBase", Vector3(5.35, 0.14, -1.20), Vector3(0.56, 0.28, 3.40), "timber_beam_dark", 2.2, Color.WHITE, 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "SmithyWeaponRackPostN", Vector3(5.48, 1.22, -2.75), Vector3(0.18, 1.88, 0.18), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "SmithyWeaponRackPostS", Vector3(5.48, 1.22, 0.35), Vector3(0.18, 1.88, 0.18), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "SmithyWeaponRackCross", Vector3(5.48, 1.66, -1.20), Vector3(0.14, 0.16, 2.90), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "SmithyWeaponRackTop", Vector3(5.35, 2.24, -1.20), Vector3(0.56, 0.16, 3.44), "timber_beam_dark", 2.2, Color.WHITE, 0.0, false)
	_add_box_col(b, "SmithyWeaponRackE_Col", Vector3(5.35, 1.15, -1.20), Vector3(0.68, 2.30, 3.46), 0.0, LAYER_SOLID)
	for wz in [-2.20, -1.55, -0.90, -0.25]:
		R29Kit.add_furniture_box(b, _mats, "RackSwordBlade_%.2f" % wz, Vector3(5.24, 1.05, wz), Vector3(0.06, 1.16, 0.12), "curb_stone", 0.8, Color(0.92, 0.96, 1.04), 0.0, false)
		R29Kit.add_furniture_box(b, _mats, "RackSwordGuard_%.2f" % wz, Vector3(5.24, 1.46, wz), Vector3(0.11, 0.07, 0.34), "wood_oak_furniture", 0.6, Color(1.22, 1.00, 0.48), 0.0, false)
	R29Kit.add_wall_shield(int_root, _mats, "SmithyShieldE1", Vector3(5.78, 2.25, -2.00), 0.95, 1.12, -90.0)
	R29Kit.add_wall_shield(int_root, _mats, "SmithyShieldE2", Vector3(5.78, 2.25, -0.40), 0.95, 1.12, -90.0)

	# Back-Right Armor Display Pedestal & Steel Cuirass (grounded stand pole -> zero floating!)
	R29Kit.add_furniture_box(b, _mats, "ArmorStandPedestal", Vector3(2.35, 0.30, -3.55), Vector3(0.84, 0.60, 0.84), "wood_oak_furniture", 1.8, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29Kit.add_furniture_box(b, _mats, "ArmorStandPole", Vector3(2.35, 1.06, -3.55), Vector3(0.14, 0.92, 0.14), "timber_beam_dark", 1.2, Color.WHITE, 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "ArmorStandTorso", Vector3(2.35, 1.12, -3.55), Vector3(0.62, 0.68, 0.34), "curb_stone", 1.2, Color(0.82, 0.88, 0.95), 0.0, true, LAYER_SOLID)
	R29Kit.add_furniture_box(b, _mats, "ArmorStandHelm", Vector3(2.35, 1.69, -3.55), Vector3(0.32, 0.34, 0.32), "curb_stone", 1.0, Color(0.88, 0.92, 0.98), 0.0, false)

	# Coal Crates, Iron Ingot Stacks & Sales Counter near Entrance (dark charcoal/ore crates, no fruit!)
	R29Kit.add_crate_stack(b, _mats, "SmithyCoalCrates", Vector3(-5.05, 0.0, 2.55), 14.0, "timber_beam_dark", Color(0.42, 0.40, 0.42))
	R29Kit.add_furniture_box(b, _mats, "SmithyIngotPallet", Vector3(-4.95, 0.14, 0.85), Vector3(0.95, 0.28, 0.85), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	for ii in range(3):
		R29Kit.add_furniture_box(b, _mats, "IronIngot_%d" % ii, Vector3(-4.95, 0.37, 0.60 + float(ii) * 0.24), Vector3(0.68, 0.18, 0.16), "curb_stone", 0.8, Color(0.45, 0.50, 0.58), 0.0, true, LAYER_SOLID)

	R29Kit.add_counter(b, _mats, "SmithySalesCounter", Vector3(3.25, 0.0, 1.55), 2.80, 0.80, 1.00, 90.0, "wood_oak_furniture")
	R29Kit.add_furniture_box(b, _mats, "SmithyCounterDagger", Vector3(3.25, 1.05, 1.55), Vector3(0.14, 0.08, 0.56), "curb_stone", 0.6, Color(0.95, 0.98, 1.04), 20.0, false)
	_record_audit(b, "smithy_sales_counter", "furniture", Vector3(3.25, 0.0, 1.55), Vector3(0.94, 1.00, 2.94), 0.0, int_root)

	# Hawk NPC & Weapon Shop Anchor
	_add_npc(b, "hawk", "hawk", "铁匠霍克", Vector3(1.65, 0.0, 0.25), -145.0, "武器店老板", "weapon_shop", "hawk_forge", "hawk_forge_talk")
	_shop_anchors.append({
		"id": "hawk_forge",
		"name": "霍克风钢锻造工坊",
		"title": "霍克风钢锻造工坊",
		"service": "weapon_shop",
		"shop_type": "weapon",
		"pos": _wpos(b, Vector3(1.90, 0.0, 1.35)),
		"yaw_deg": _wyaw(b, 90.0),
		"npc_id": "hawk",
		"radius": 2.8,
		"label": "[E] 霍克风钢工坊 · 武器与防具锻造",
		"prompt": "[E] 霍克风钢工坊 · 武器与防具锻造",
	})


# ---------------------------------------------------------------------------
# 4. guild_hall — 晨风冒险者行会与图书馆 (15.0 x 5.0 x 11.0)
# ---------------------------------------------------------------------------
func _build_guild_hall(contract_map: Dictionary) -> void:
	var cfg := _build_cfg(contract_map, "guild_hall", {
		"id": "guild_hall",
		"name_zh": "晨风冒险者行会",
		"center": Vector3(36.0, 0.0, -2.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 15.0,
		"wall_h": 5.0,
		"depth": 11.0,
		"roof_h": 2.8,
		"has_second_floor": false,
		"roof_tex": "roof_terracotta",
		"wall_tex": "plaster_timber_cream",
		"floor_tex": "wood_planks_oak",
		"plinth_tex": "stone_foundation",
		"door_width": 2.5,
		"door_height": 2.85,
		"door_x": 0.0,
		"sign_kind": "guild",
		"has_chimney": true,
		"chimney_local_xz": Vector2(0.0, -4.6),
		"has_dormers": true,
		"cam_dist": 8.6,
		"cam_pitch_deg": -21.0,
		"cam_fov": 50.0,
		"windows": [
			{"wall": "front", "offset": -4.5, "y": 2.00, "w": 1.95, "h": 1.65},
			{"wall": "front", "offset": 4.5, "y": 2.00, "w": 1.95, "h": 1.65},
			{"wall": "back", "offset": -2.1, "y": 2.15, "w": 1.55, "h": 1.65},
			{"wall": "back", "offset": 2.1, "y": 2.15, "w": 1.55, "h": 1.65},
			{"wall": "left", "offset": 0.0, "y": 2.05, "w": 1.70, "h": 1.60},
			{"wall": "right", "offset": -2.8, "y": 2.05, "w": 1.65, "h": 1.60},
			{"wall": "right", "offset": 2.8, "y": 2.05, "w": 1.65, "h": 1.60},
		],
	})
	var b := _create_and_register(cfg)
	var int_root := b["interior_root"] as Node3D

	# Center Rug + Centerpiece Windbell Circular Map Sand-Table at (0, 0, 0)
	R29Kit.add_rug(b, _mats, "GuildHallCenterRug", Vector3(0.0, 0.0, 0.0), Vector2(5.20, 4.60), 0.0, Color(0.24, 0.56, 0.62))

	R29Kit.add_furniture_box(b, _mats, "GuildSandTableTop", Vector3(0.0, 0.76, 0.0), Vector3(2.20, 0.08, 1.80), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, false)
	for sx: float in [-0.90, 0.90]:
		for sz: float in [-0.70, 0.70]:
			R29Kit.add_furniture_box(b, _mats, "SandTableLeg_%d_%d" % [int(sx * 10), int(sz * 10)], Vector3(sx, 0.36, sz), Vector3(0.14, 0.72, 0.14), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	_add_box_col(b, "GuildSandTable_Col", Vector3(0.0, 0.42, 0.0), Vector3(2.24, 0.84, 1.84), 0.0, LAYER_SOLID)
	_record_audit(b, "guild_sand_table", "furniture", Vector3(0.0, 0.0, 0.0), Vector3(2.20, 0.84, 1.80), 0.0, int_root)

	# Miniature Windbell Circular Town Relief Diorama on Sand-Table (y >= 0.80, small pieces <= 0.34m)
	R29Kit.add_furniture_box(b, _mats, "DioramaDisc", Vector3(0.0, 0.835, 0.0), Vector3(1.56, 0.07, 1.56), "grass_terrace_wheat", 1.5, Color(0.84, 0.94, 0.72), 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "DioramaPlazaRing", Vector3(0.0, 0.885, 0.0), Vector3(0.76, 0.035, 0.76), "plaza_flagstone", 1.2, Color.WHITE, 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "DioramaFountainSpire", Vector3(0.0, 0.955, 0.0), Vector3(0.12, 0.14, 0.12), "curb_stone", 0.6, Color(0.95, 0.98, 1.05), 45.0, false)
	R29Kit.add_furniture_box(b, _mats, "DioramaHarborBay", Vector3(0.0, 0.885, 0.56), Vector3(0.68, 0.035, 0.28), "water_stone_moss", 1.0, Color(0.32, 0.86, 0.88), 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "DioramaNorthTerrace", Vector3(0.0, 0.90, -0.54), Vector3(0.82, 0.06, 0.30), "curb_stone", 1.2, Color.WHITE, 0.0, false)
	var mini_angs := [-20.0, 0.0, 22.0, 158.0, 180.0, -158.0]
	for mb_i in range(mini_angs.size()):
		var ma := deg_to_rad(float(mini_angs[mb_i]))
		var mtex := "roof_terracotta" if (mb_i % 2 == 0) else "roof_slate_blue"
		R29Kit.add_furniture_box(b, _mats, "DioramaBldg_%d" % mb_i, Vector3(cos(ma) * 0.56, 0.92, sin(ma) * 0.52), Vector3(0.14, 0.10, 0.12), mtex, 0.5, Color.WHITE, rad_to_deg(-ma), false)

	# Cozy Hearth Fireplace on Back-Center Wall
	var gh_omni := R29Kit.add_hearth_fireplace(b, _mats, "GuildBackHearth", Vector3(0.0, 0.0, -4.55), 0.0, 0.98)
	if gh_omni != null:
		gh_omni.omni_range = 11.0
	R29Kit.add_wall_shield(int_root, _mats, "GuildHearthShield", Vector3(0.0, 2.50, -4.03), 0.95, 1.12, 0.0)

	# Floor-to-Ceiling Scroll & Tome Library Bookshelves along Back & Left Walls
	R29Kit.add_bookshelf(b, _mats, "GuildShelf_BackL", Vector3(-4.65, 0.0, -4.72), 2.50, 2.80, 0.0)
	R29Kit.add_bookshelf(b, _mats, "GuildShelf_BackR", Vector3(4.65, 0.0, -4.72), 2.50, 2.80, 0.0)
	R29Kit.add_bookshelf(b, _mats, "GuildShelf_LeftN", Vector3(-6.72, 0.0, -2.55), 2.40, 2.80, 90.0)
	R29Kit.add_bookshelf(b, _mats, "GuildShelf_LeftS", Vector3(-6.72, 0.0, 2.55), 2.40, 2.80, 90.0)
	_record_audit(b, "guild_shelf_backl", "furniture", Vector3(-4.65, 0.0, -4.72), Vector3(2.50, 2.80, 0.56), 0.0, int_root)

	# 2 Reading Study Tables
	R29Kit.add_table_set(b, _mats, "GuildStudyTable_NW", Vector3(-3.85, 0.0, -1.85), Vector2(1.50, 0.88), 0.0, true, false)
	R29Kit.add_table_set(b, _mats, "GuildStudyTable_SE", Vector3(3.85, 0.0, -1.85), Vector2(1.50, 0.88), 0.0, true, false)
	R27Props3D.add_3d_lantern(int_root, _mats, "GuildStudyLamp_NW", Vector3(-3.85, 0.80, -1.85), 0.30, 0.38, 1.45, true)
	R27Props3D.add_3d_lantern(int_root, _mats, "GuildStudyLamp_SE", Vector3(3.85, 0.80, -1.85), 0.30, 0.38, 1.45, true)

	# Grand Parchment Bounty Notice Board on Right Wall (x = +7.00, z = 0.0, non-overlapping frame+parchment)
	R29Kit.add_furniture_box(b, _mats, "GuildBountyFrame", Vector3(7.00, 1.55, 0.0), Vector3(0.14, 1.45, 2.30), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29Kit.add_furniture_box(b, _mats, "GuildBountyParchment", Vector3(6.88, 1.55, 0.0), Vector3(0.06, 1.22, 2.02), "bounty_board_parchment", 2.0, Color(1.04, 1.00, 0.92), 0.0, true, LAYER_SOLID)
	_record_audit(b, "guild_bounty_board_prop", "furniture", Vector3(6.95, 0.0, 0.0), Vector3(0.24, 2.25, 2.30), 0.0, int_root)

	# Reception Counter near Entrance (right-front, clear of entry corridor x in [-2.0,+2.0])
	R29Kit.add_counter(b, _mats, "GuildReceptionCounter", Vector3(3.65, 0.0, 3.65), 2.30, 0.78, 1.00, 0.0, "wood_oak_furniture")
	R29Kit.add_furniture_box(b, _mats, "GuildReceptionLedger", Vector3(3.65, 1.03, 3.65), Vector3(0.36, 0.06, 0.28), "bounty_board_parchment", 0.8, Color.WHITE, -8.0, false)

	# Overhead Guild Banners above Library Bookshelves (clear of back windows offset = +-2.10) & Potted Plants
	R29Kit.add_pennant_banner(int_root, _mats, "GuildBannerL", Vector3(-4.55, 3.22, -4.96), 0.78, 1.30, 0.0, "chapel_blue", true)
	R29Kit.add_pennant_banner(int_root, _mats, "GuildBannerR", Vector3(4.55, 3.22, -4.96), 0.78, 1.30, 0.0, "crimson_gold", true)
	_add_potted_plant(b, "GuildPlantSW", Vector3(-6.20, 0.0, 4.45), 0.80, 15.0)
	_add_potted_plant(b, "GuildPlantSE", Vector3(6.20, 0.0, 4.45), 0.80, -25.0)

	# Guild Clerk, Scholar, Adventurer NPCs + Bounty Board & Map Interactions
	_add_npc(b, "guild_clerk", "guild_clerk", "行会书记官 菲娜", Vector3(3.65, 0.0, 2.55), 180.0, "行会书记官", "guild_bounties")
	_add_npc(b, "guild_scholar", "patron_a", "行会学者 艾德里安", Vector3(-4.20, 0.0, -0.35), 45.0, "学者", "", "", "", [
		"这座晨风环形沙盘详细标注了中心广场、双环工坊街、北半月高台和南半月海港的每一条捷径。",
	])
	_add_npc(b, "guild_adventurer", "patron_b", "冒险者 罗兰", Vector3(5.30, 0.0, -1.20), -110.0, "冒险者", "", "", "", [
		"委托板上的赏金任务报酬可真丰厚，出门巡逻前记得先在书记官这儿登记一下！",
	])

	_interact_anchors.append({
		"id": "guild_bounty_board",
		"kind": "bounty",
		"service": "guild_bounties",
		"name": "冒险者行会委托板",
		"label": "[E] 冒险者行会委托板 · 接取悬赏",
		"pos": _wpos(b, Vector3(5.70, 0.0, 0.0)),
		"radius": 2.8,
	})
	_interact_anchors.append({
		"id": "guild_tactical_map",
		"kind": "guild_lore",
		"name": "晨风环形规划沙盘",
		"label": "[E] 查看晨风环形大城镇沙盘",
		"pos": _wpos(b, Vector3(-1.55, 0.0, 0.0)),
		"radius": 2.4,
		"line": "雕花沙盘上以中央风铃喷泉为圆心：内环分布老酒馆、面包坊、铁匠铺、行会与炼金铺，北上高台见圣堂与巨风车，南下石阶直抵翡翠海湾！",
	})


# ---------------------------------------------------------------------------
# 5. alchemy_shop — 星露炼金药草铺 (12.0 x 4.4 x 9.5)
# ---------------------------------------------------------------------------
func _build_alchemy_shop(contract_map: Dictionary) -> void:
	var cfg := _build_cfg(contract_map, "alchemy_shop", {
		"id": "alchemy_shop",
		"name_zh": "星露炼金药草铺",
		"center": Vector3(-26.0, 0.0, -23.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 12.0,
		"wall_h": 4.4,
		"depth": 9.5,
		"roof_h": 2.6,
		"has_second_floor": false,
		"roof_tex": "roof_slate_blue",
		"wall_tex": "plaster_sage_trim",
		"floor_tex": "wood_planks_oak",
		"plinth_tex": "stone_foundation",
		"door_width": 2.3,
		"door_height": 2.7,
		"door_x": 0.0,
		"sign_kind": "alchemy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-4.4, -3.2),
		"has_dormers": false,
		"cam_dist": 7.6,
		"cam_pitch_deg": -22.0,
		"cam_fov": 50.0,
		"windows": [
			{"wall": "front", "offset": -3.4, "y": 1.85, "w": 1.75, "h": 1.55},
			{"wall": "front", "offset": 3.4, "y": 1.85, "w": 1.75, "h": 1.55},
			{"wall": "back", "offset": -3.6, "y": 1.90, "w": 1.60, "h": 1.50},
			{"wall": "back", "offset": 3.6, "y": 1.90, "w": 1.60, "h": 1.50},
			{"wall": "left", "offset": 0.0, "y": 1.85, "w": 1.75, "h": 1.55},
			{"wall": "right", "offset": 0.0, "y": 1.85, "w": 1.75, "h": 1.55},
		],
	})
	var b := _create_and_register(cfg)
	var int_root := b["interior_root"] as Node3D

	# Indigo-Trimmed Woven Carpet
	R29Kit.add_rug(b, _mats, "AlchemyIndigoRug", Vector3(0.0, 0.0, 0.35), Vector2(3.80, 4.40), 0.0, Color(0.22, 0.44, 0.62))

	# Apothecary Potion Bottle Cabinet along Back-Center Wall (z = -3.86, facing +Z via yaw=90)
	_add_bottle_cabinet(b, "AlchemyBottleCabinet", Vector3(0.0, 0.0, -3.86), 3.00, 2.60, 90.0, "alchemy")

	# Brass & Glass Distillation Bench at Back-Center (z = -2.65)
	R29Kit.add_counter(b, _mats, "AlchemyDistillBench", Vector3(0.0, 0.0, -2.55), 3.30, 0.88, 0.92, 0.0, "wood_oak_furniture")
	_record_audit(b, "alchemy_distill_bench", "furniture", Vector3(0.0, 0.0, -2.55), Vector3(3.44, 0.92, 1.02), 0.0, int_root)

	# Glowing Emerald & Gold Elixir Crystal Jars + Brass Alembic on Distillation Bench (y = 0.92)
	# (Small <= 0.34m crystal props + floating animation in step_animations!)
	R29Kit.add_furniture_box(b, _mats, "AlembicBrassBase", Vector3(-0.75, 1.04, -2.55), Vector3(0.32, 0.24, 0.32), "wood_oak_furniture", 1.0, Color(1.22, 0.98, 0.44), 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "AlembicCoilStem", Vector3(-0.75, 1.30, -2.55), Vector3(0.10, 0.28, 0.10), "wood_oak_furniture", 0.6, Color(1.26, 1.04, 0.50), 25.0, false)

	var crystal_specs := [
		["CrystalJar_EmeraldL", Vector3(-0.15, 1.12, -2.50), Color(0.36, 1.08, 0.74), "plaster_sage_trim", 0.0],
		["CrystalJar_GoldC", Vector3(0.45, 1.15, -2.58), Color(1.18, 0.92, 0.34), "plaster_warm_ochre", 1.6],
		["CrystalJar_TealR", Vector3(1.05, 1.12, -2.48), Color(0.42, 0.95, 1.12), "rug_teal_cream", 3.1],
	]
	for cs in crystal_specs:
		var cname := str(cs[0])
		var cpos := cs[1] as Vector3
		var ccol := cs[2] as Color
		var ctex := str(cs[3])
		var cph := float(cs[4])
		var c_mi := MeshInstance3D.new()
		c_mi.name = cname
		c_mi.mesh = _mats._build_uv_box_mesh(
			Vector3(0.18, 0.28, 0.18), 0.6, 0.6,
			_mats.get_world_mat(ctex, Vector2.ONE, ccol, false, false, 1.45, ccol)
		)
		c_mi.position = cpos
		c_mi.rotation_degrees = Vector3(0.0, cph * 30.0, 0.0)
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		int_root.add_child(c_mi)
		_mats.mark_no_batch(c_mi)
		_floating_crystals.append({"node": c_mi, "base_y": cpos.y, "phase": cph})

	_add_pulse_light(b, "AlchemyEmeraldGlow", Vector3(-0.10, 1.65, -2.25), Color("#4BF0B4"), 1.75, 8.5, 0.12, 3.2)
	_add_pulse_light(b, "AlchemyGoldGlow", Vector3(0.90, 1.60, -2.25), Color("#FFD274"), 1.55, 8.5, 0.10, 4.1)

	# Apothecary Shelves Stacked with Tomes & Potion Scrolls on Left & Right Back Walls
	R29Kit.add_bookshelf(b, _mats, "AlchemyShelf_L", Vector3(-5.25, 0.0, -2.50), 2.15, 2.50, 90.0)
	R29Kit.add_bookshelf(b, _mats, "AlchemyShelf_R", Vector3(5.25, 0.0, -2.50), 2.15, 2.50, -90.0)
	R29Kit.add_crate_stack(b, _mats, "AlchemyHerbCrates", Vector3(-4.65, 0.0, 2.10), 10.0, "wood_oak_furniture", Color(0.84, 0.92, 0.80))

	# Hanging Dried Herb Bundles mounted cleanly on standing Back wall piers flanking BottleCabinet
	_add_wall_hanging_herbs(b, "back", "AlchemyHerbs_BL", Vector3(-2.15, 2.85, -3.95), 0.95, 0.72, 0.0)
	_add_wall_hanging_herbs(b, "back", "AlchemyHerbs_BR", Vector3(2.15, 2.85, -3.95), 0.95, 0.72, 0.0)

	# Mortar & Herbalist Sales Counter near Front-Right
	R29Kit.add_counter(b, _mats, "AlchemyHerbalistCounter", Vector3(2.85, 0.0, 1.60), 2.40, 0.78, 0.98, 90.0, "wood_oak_furniture")
	R29Kit.add_furniture_box(b, _mats, "AlchemyMortarBowl", Vector3(2.85, 1.06, 1.25), Vector3(0.28, 0.16, 0.28), "curb_stone", 0.6, Color(0.88, 0.88, 0.86), 0.0, false)
	R29Kit.add_furniture_box(b, _mats, "AlchemyPestle", Vector3(2.90, 1.17, 1.28), Vector3(0.07, 0.20, 0.07), "wood_oak_furniture", 0.5, Color.WHITE, 24.0, false)
	_record_audit(b, "alchemy_counter", "furniture", Vector3(2.85, 0.0, 1.60), Vector3(0.92, 0.98, 2.54), 0.0, int_root)

	# Potted Botanical Plants in Corners
	_add_potted_plant(b, "AlchemyPlant_SW", Vector3(-4.85, 0.0, 3.45), 0.80, 15.0)
	_add_potted_plant(b, "AlchemyPlant_SE", Vector3(4.85, 0.0, 3.45), 0.80, -30.0)
	_add_potted_plant(b, "AlchemyPlant_NE", Vector3(4.85, 0.0, -0.75), 0.78, -60.0)

	# Alchemist NPC & Item Shop Anchor
	_add_npc(b, "alchemy_master", "merchant", "星露药师 赛琳", Vector3(1.55, 0.0, -0.80), -145.0, "道具店老板", "item_shop", "item_alchemy", "alchemy_talk", [
		"翡翠以太露与星辉愈疗草刚刚蒸馏提纯好啦，空气里是不是飘着清凉的草药香？",
		"出北门迎战魔物之前，别忘了备足治疗药水和魔力以太哦！",
	])
	_shop_anchors.append({
		"id": "item_alchemy",
		"name": "星露炼金药草铺",
		"title": "星露炼金药草铺",
		"service": "item_shop",
		"shop_type": "item",
		"pos": _wpos(b, Vector3(1.70, 0.0, 1.45)),
		"yaw_deg": _wyaw(b, 90.0),
		"npc_id": "alchemy_master",
		"radius": 2.8,
		"label": "[E] 星露炼金铺 · 药草以太与调和",
		"prompt": "[E] 星露炼金铺 · 药草以太与调和",
	})
