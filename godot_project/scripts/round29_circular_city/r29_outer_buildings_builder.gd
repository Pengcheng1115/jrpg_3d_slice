extends Node
class_name R29OuterBuildingsBuilder

## Round 29 Circular Windbell Town — Outer-Ring, Terrace & Harbor Flagship Buildings Builder.
## Builds the 5 remaining 100% enterable buildings using R29BuildingKit:
##   6. windbell_atelier   — 风铃奇珍工坊 (+26, 0, -23)
##   7. aren_home          — 主角艾伦的家 (-48, 0, +16)
##   8. windbell_chapel    — 晨风圣堂 (-21, +3.6, -49)
##   9. mayor_manor        — 镇长莫里斯官邸 (+21, +3.6, -49)
##  10. harbor_warehouse   — 海港商行与水车栈房 (+22, -2.4, +45)

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2

var _mats: R29Materials = null
var _root: Node3D = null
var _contract: Dictionary = {}

var _buildings: Array[Dictionary] = []
var _waterwheel_pivot: Node3D = null
var _swaying_bells: Array[Dictionary] = []
var _pulsing_flames: Array[Dictionary] = []
var _extra_flicker_lights: Array[Dictionary] = []
var _godray_mats: Array[ShaderMaterial] = []
var _water_mats: Array[ShaderMaterial] = []

var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []

var _anim_t: float = 0.0
var _last_active_bid: String = ""


func build(world_root: Node3D, mats: R29Materials, contract: Dictionary) -> void:
	_mats = mats
	_contract = contract
	_clear_state()

	_root = Node3D.new()
	_root.name = "R29OuterBuildings"
	world_root.add_child(_root)

	var contract_map := _index_contract_buildings(contract)

	_build_windbell_atelier(contract_map)
	_build_aren_home(contract_map)
	_build_windbell_chapel(contract_map)
	_build_mayor_manor(contract_map)
	_build_harbor_warehouse(contract_map)


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_buildings.clear()
	_waterwheel_pivot = null
	_swaying_bells.clear()
	_pulsing_flames.clear()
	_extra_flicker_lights.clear()
	_godray_mats.clear()
	_water_mats.clear()
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_anim_t = 0.0
	_last_active_bid = ""


func step_animations(dt: float) -> void:
	var step_dt := clampf(dt, 0.0, 0.1)
	_anim_t += step_dt

	if _waterwheel_pivot != null and is_instance_valid(_waterwheel_pivot):
		_waterwheel_pivot.rotate_x(deg_to_rad(28.0) * step_dt)

	for sb in _swaying_bells:
		var piv := sb["node"] as Node3D
		if piv != null and is_instance_valid(piv):
			var ph := float(sb["phase"])
			var amp := float(sb["amp"])
			piv.rotation.z = sin(_anim_t * 2.1 + ph) * amp
			piv.rotation.x = cos(_anim_t * 1.65 + ph * 1.3) * (amp * 0.55)

	for pf in _pulsing_flames:
		var fn := pf["node"] as Node3D
		if fn != null and is_instance_valid(fn):
			var ph := float(pf["phase"])
			fn.scale = Vector3(
				1.0 + 0.06 * sin(_anim_t * 8.5 + ph),
				0.92 + 0.14 * sin(_anim_t * 12.0 + ph * 0.8),
				1.0 + 0.06 * cos(_anim_t * 9.5 + ph)
			)

	for fl in _extra_flicker_lights:
		var ol := fl["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.light_energy = float(fl["base"]) * (0.94 + 0.06 * sin(_anim_t * 5.0 + float(fl["phase"])))

	for gm in _godray_mats:
		if gm != null:
			gm.set_shader_parameter("u_anim_time", _anim_t)
	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("u_anim_time", _anim_t)


func get_buildings() -> Array[Dictionary]:
	return _buildings


func update_buildings_state(
	player_pos: Vector3, party_pos: Array[Vector3], cam_pos: Vector3, dt: float
) -> Dictionary:
	var active_st: Dictionary = {}
	var max_blend := 0.0
	var any_door := false
	var last_title := ""

	for b in _buildings:
		var st := R29BuildingKit.update_building_state(b, player_pos, party_pos, cam_pos, dt)
		var bl := float(st.get("indoor_blend", 0.0))
		if bl > max_blend:
			max_blend = bl
		if bool(st.get("any_near_door", false)):
			any_door = true
		if bool(st.get("in_seamless_interior", false)):
			active_st = st
			_last_active_bid = str(st.get("building_id", ""))
		elif str(b.get("id", "")) == _last_active_bid and bl > 0.01:
			last_title = str(b.get("name_zh", ""))

	if not active_st.is_empty():
		return active_st

	return {
		"in_seamless_interior": false,
		"building_id": "",
		"room_title": last_title,
		"floor_idx": 0,
		"recommended_cam_dist": 8.0,
		"recommended_cam_pitch": -20.0,
		"recommended_cam_fov": 50.0,
		"indoor_blend": max_blend,
		"any_near_door": any_door,
		"active_cam_blocker_rid": RID(),
	}


func get_camera_exclude_rids() -> Array[RID]:
	var out: Array[RID] = []
	for b in _buildings:
		var cb: Variant = b.get("cam_blocker_body", null)
		if cb is CollisionObject3D and is_instance_valid(cb):
			out.append((cb as CollisionObject3D).get_rid())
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
# Shared Helpers (Local Space Conversion, Collided Props & Visual Craft)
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
	var b := R29BuildingKit.create_building(_root, _mats, cfg)
	b["size"] = Vector3(float(b["width"]), float(b["wall_h"]), float(b["depth"]))
	_buildings.append(b)
	_record_building_audit(b)
	return b


func _local_to_world(b: Dictionary, local_pos: Vector3) -> Vector3:
	return (b["local_to_world"] as Callable).call(local_pos) as Vector3


func _local_yaw_to_world(b: Dictionary, local_yaw_deg: float) -> float:
	return wrapf(float(b["yaw_deg"]) + local_yaw_deg, -180.0, 180.0)


func _bldg_floor_y(b: Dictionary) -> float:
	return float((b["center_world"] as Vector3).y)


func _record_building_audit(b: Dictionary) -> void:
	var fy := _bldg_floor_y(b)
	_audit_items.append({
		"id": "bld_" + str(b["id"]),
		"category": "building",
		"pos": b["center_world"] as Vector3,
		"size": b["size"] as Vector3,
		"floor_y": fy,
		"yaw": float(b["yaw_deg"]),
		"node": b["root"] as Node3D,
	})


func _record_audit_local(
	b: Dictionary, id_str: String, cat: String, local_base: Vector3, size: Vector3, floor_world_y: float = -9999.0
) -> void:
	var fy := _bldg_floor_y(b) if floor_world_y < -5000.0 else floor_world_y
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": _local_to_world(b, local_base),
		"size": size,
		"floor_y": fy,
		"yaw": float(b["yaw_deg"]),
		"node": b["root"] as Node3D,
	})


func _add_solid_box_col(
	b: Dictionary, cname: String, local_center: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO
) -> void:
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	R29BuildingKit._add_col_shape(solid_body, cname, local_center, size, rot_deg)


func _add_solid_cyl_col(
	b: Dictionary, cname: String, local_center: Vector3, radius: float, height: float, rot_deg: Vector3 = Vector3.ZERO
) -> void:
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var cs := CollisionShape3D.new()
	cs.name = cname
	var cy := CylinderShape3D.new()
	cy.radius = maxf(0.04, radius)
	cy.height = maxf(0.04, height)
	cs.shape = cy
	cs.position = local_center
	cs.rotation_degrees = rot_deg
	solid_body.add_child(cs)


func _add_collided_potted_plant(
	b: Dictionary, pname: String, local_base: Vector3, scale_m: float = 0.92, yaw_deg: float = 0.0
) -> void:
	var int_root := b["interior_root"] as Node3D
	R27Props3D.add_3d_potted_plant(int_root, _mats, pname, local_base, scale_m, yaw_deg)
	_add_solid_cyl_col(b, pname + "_Col", local_base + Vector3(0.0, 0.44 * scale_m, 0.0), 0.38 * scale_m, 0.88 * scale_m)


func _add_cutaway_box(
	parent: Node3D, bname: String, local_center: Vector3, size: Vector3,
	tex_key: String, tile_m: float, tint: Color, rot_y_deg: float
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = bname
	var m := _mats.get_cutaway_world_mat(tex_key, Vector2.ONE, tint, false, 0.0)
	mi.mesh = _mats._build_uv_box_mesh(size, maxf(0.25, tile_m), maxf(0.25, tile_m), m)
	mi.position = local_center
	mi.rotation_degrees.y = rot_y_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, false)
	return mi


func _add_wall_tapestry(
	b: Dictionary, tname: String, local_center: Vector3, width_m: float, height_m: float,
	yaw_deg: float, tex_key: String = "tapestry_windbell", tint: Color = Color.WHITE, wall_side: String = ""
) -> void:
	var rot_rad := deg_to_rad(yaw_deg)
	var by := Basis(Vector3.UP, rot_rad)
	var cloth_h := maxf(0.60, height_m - 0.16)
	# Crossbar sits strictly above cloth top (+0.045), bottom trim strictly below cloth bottom (-0.035) -> zero coplanar overlap!
	if wall_side != "":
		var wg := (b["wall_groups"] as Dictionary)[wall_side] as Node3D
		var pfx := "Banner_" + tname
		_add_cutaway_box(wg, pfx + "_Cloth", local_center, Vector3(width_m, cloth_h, 0.08), tex_key, maxf(width_m, cloth_h), tint, yaw_deg)
		_add_cutaway_box(wg, pfx + "_TopBar", local_center + by * Vector3(0.0, cloth_h * 0.5 + 0.045, 0.0), Vector3(width_m + 0.18, 0.09, 0.12), "timber_beam_dark", 1.2, Color.WHITE, yaw_deg)
		_add_cutaway_box(wg, pfx + "_GoldTrim", local_center + by * Vector3(0.0, -cloth_h * 0.5 - 0.035, 0.0), Vector3(width_m + 0.04, 0.07, 0.10), "wood_oak_furniture", 1.0, Color(1.25, 1.02, 0.48), yaw_deg)
		return
	R29BuildingKit.add_furniture_box(
		b, _mats, tname + "_Cloth", local_center, Vector3(width_m, cloth_h, 0.08),
		tex_key, maxf(width_m, cloth_h), tint, yaw_deg, true, LAYER_SOLID
	)
	R29BuildingKit.add_furniture_box(
		b, _mats, tname + "_TopBar", local_center + by * Vector3(0.0, cloth_h * 0.5 + 0.045, 0.0),
		Vector3(width_m + 0.18, 0.09, 0.12), "timber_beam_dark", 1.2, Color.WHITE, yaw_deg, true, LAYER_SOLID
	)
	R29BuildingKit.add_furniture_box(
		b, _mats, tname + "_GoldTrim", local_center + by * Vector3(0.0, -cloth_h * 0.5 - 0.035, 0.0),
		Vector3(width_m + 0.04, 0.07, 0.10), "wood_oak_furniture", 1.0, Color(1.25, 1.02, 0.48), yaw_deg, true, LAYER_SOLID
	)


func _add_swaying_windbell(
	b: Dictionary, bname: String, pivot_local: Vector3, scale_f: float, phase: float, chime_tint: Color
) -> void:
	var int_root := b["interior_root"] as Node3D
	var piv := Node3D.new()
	piv.name = bname
	piv.position = pivot_local
	int_root.add_child(piv)
	_mats.mark_no_batch(piv)

	var s := scale_f
	var brass := Color(1.28, 1.04, 0.50)
	R27Props3D._add_rot_box(piv, _mats, "BellCord", Vector3(0.0, -0.14 * s, 0.0), Vector3(0.035, 0.28 * s, 0.035), Vector3.ZERO, "timber_beam_dark", 0.6, Color.WHITE, 0.0, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellDome", Vector3(0.0, -0.34 * s, 0.0), Vector3(0.24 * s, 0.14 * s, 0.24 * s), Vector3.ZERO, "wood_oak_furniture", 0.6, brass, 0.20, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellSkirt", Vector3(0.0, -0.47 * s, 0.0), Vector3(0.30 * s, 0.12 * s, 0.30 * s), Vector3.ZERO, "wood_oak_furniture", 0.6, brass, 0.22, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellOrb", Vector3(0.0, -0.60 * s, 0.0), Vector3(0.11 * s, 0.14 * s, 0.11 * s), Vector3.ZERO, "plaster_timber_cream", 0.5, chime_tint, 0.95, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellTag", Vector3(0.0, -0.82 * s, 0.0), Vector3(0.10 * s, 0.28 * s, 0.025), Vector3.ZERO, "awning_red_cream", 0.6, Color.WHITE, 0.0, false, false)

	_swaying_bells.append({"node": piv, "phase": phase, "amp": 0.11})


func _add_flicker_omni(
	parent: Node3D, lname: String, pos: Vector3, col: Color, energy: float, range_m: float, phase: float
) -> OmniLight3D:
	var ol := OmniLight3D.new()
	ol.name = lname
	ol.position = pos
	ol.light_color = col
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	parent.add_child(ol)
	_extra_flicker_lights.append({"light": ol, "base": energy, "phase": phase})
	return ol


func _add_hearth_with_pulse(
	b: Dictionary, hname: String, local_base: Vector3, yaw_deg: float, scale_f: float
) -> void:
	R29BuildingKit.add_hearth_fireplace(b, _mats, hname, local_base, yaw_deg, scale_f)
	var int_root := b["interior_root"] as Node3D
	var hearth_n := int_root.get_node_or_null(hname)
	if hearth_n != null:
		var fire_n := hearth_n.get_node_or_null("HearthFire3D")
		if fire_n != null:
			var plumes := fire_n.get_node_or_null("FlamePlumes3D") as Node3D
			if plumes != null:
				_pulsing_flames.append({"node": plumes, "phase": local_base.x + local_base.z})


func _add_chair(
	b: Dictionary, cname: String, local_base: Vector3, yaw_deg: float, cushion_tint: Color = Color(0.84, 0.34, 0.28)
) -> void:
	var rot_rad := deg_to_rad(yaw_deg)
	var by := Basis(Vector3.UP, rot_rad)
	# Chair faces +Z in its local coordinates (backrest at -Z)
	R29BuildingKit.add_furniture_box(
		b, _mats, cname + "_Seat", local_base + by * Vector3(0.0, 0.24, 0.0),
		Vector3(0.50, 0.48, 0.50), "wood_oak_furniture", 1.5, Color.WHITE, yaw_deg, true, LAYER_SOLID
	)
	R29BuildingKit.add_furniture_box(
		b, _mats, cname + "_Cushion", local_base + by * Vector3(0.0, 0.515, 0.03),
		Vector3(0.44, 0.07, 0.38), "rug_crimson_gold", 1.2, cushion_tint, yaw_deg, true, LAYER_SOLID
	)
	R29BuildingKit.add_furniture_box(
		b, _mats, cname + "_Back", local_base + by * Vector3(0.0, 0.79, -0.21),
		Vector3(0.50, 0.54, 0.08), "timber_beam_dark", 1.5, Color.WHITE, yaw_deg, true, LAYER_SOLID
	)


func _add_r29_fish_barrel(
	b: Dictionary, bname: String, local_base: Vector3, scale_m: float = 1.0, yaw_deg: float = 0.0
) -> void:
	var int_root := b["interior_root"] as Node3D
	var g := Node3D.new()
	g.name = bname
	g.position = local_base
	g.rotation_degrees.y = yaw_deg
	int_root.add_child(g)

	var s := scale_m
	_mats.add_cylinder_pillar(
		g, "Staves", Vector3.ZERO, 0.355 * s, 0.90 * s,
		"wood_oak_furniture", 10, 1.4, Color(0.92, 0.82, 0.70), false, LAYER_SOLID, true
	)
	for hy_v in [0.22, 0.70]:
		var hy: float = float(hy_v)
		_mats.add_cylinder_pillar(
			g, "Hoop_%.2f" % hy, Vector3(0.0, (hy - 0.04) * s, 0.0), 0.405 * s, 0.08 * s,
			"timber_beam_dark", 10, 1.0, Color(0.34, 0.35, 0.38), false, LAYER_SOLID, true
		)
	_mats.add_cylinder_pillar(
		g, "IceBed", Vector3(0.0, 0.87 * s, 0.0), 0.31 * s, 0.08 * s,
		"plaster_timber_cream", 8, 1.0, Color(0.84, 0.96, 1.06), false, LAYER_SOLID, true
	)
	var fish_specs := [
		[Vector3(-0.10 * s, 1.01 * s,  0.05 * s), Vector3( 18.0,  25.0,  5.0), Color(0.70, 0.90, 1.08)],
		[Vector3( 0.11 * s, 1.03 * s, -0.04 * s), Vector3(-16.0, -40.0, -4.0), Color(0.64, 0.86, 1.04)],
		[Vector3( 0.00 * s, 1.05 * s, -0.10 * s), Vector3(-20.0,  75.0,  4.0), Color(0.74, 0.92, 1.10)],
	]
	for fi in range(fish_specs.size()):
		var fs := fish_specs[fi] as Array
		var fpiv := Node3D.new()
		fpiv.name = "Fish_%d" % fi
		fpiv.position = fs[0] as Vector3
		fpiv.rotation_degrees = fs[1] as Vector3
		g.add_child(fpiv)
		var fcol := fs[2] as Color
		R27Props3D._add_rot_box(
			fpiv, _mats, "Body", Vector3.ZERO,
			Vector3(0.085 * s, 0.11 * s, 0.28 * s), Vector3.ZERO,
			"roof_slate_blue", 0.6, fcol, 0.0, false, true
		)
		R27Props3D._add_rot_box(
			fpiv, _mats, "Tail", Vector3(0.0, 0.0, -0.185 * s),
			Vector3(0.035 * s, 0.14 * s, 0.09 * s), Vector3.ZERO,
			"roof_slate_blue", 0.6, fcol * 0.92, 0.0, false, true
		)


# ---------------------------------------------------------------------------
# Building 6: Windbell Atelier — 风铃奇珍工坊 (+26, 0, -23)
# ---------------------------------------------------------------------------
func _build_windbell_atelier(contract_map: Dictionary) -> void:
	var b := _create_and_register(_build_cfg(contract_map, "windbell_atelier", {
		"id": "windbell_atelier",
		"name_zh": "风铃奇珍工坊",
		"center": Vector3(26.0, 0.0, -23.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 11.5,
		"depth": 9.0,
		"wall_h": 4.4,
		"roof_h": 2.6,
		"wall_tex": "plaster_warm_ochre",
		"plinth_tex": "stone_foundation",
		"floor_tex": "wood_planks_oak",
		"roof_tex": "roof_terracotta",
		"door_width": 2.3,
		"door_height": 2.65,
		"door_x": 0.0,
		"cam_dist": 7.4,
		"cam_pitch_deg": -22.0,
		"cam_fov": 50.0,
		"sign_kind": "general",
		"has_chimney": false,
		"has_dormers": false,
		"windows": [
			{"wall": "front", "offset": -3.4, "y": 1.90, "w": 1.65, "h": 1.45},
			{"wall": "front", "offset":  3.4, "y": 1.90, "w": 1.65, "h": 1.45},
			{"wall": "back",  "offset": -1.6, "y": 2.15, "w": 1.60, "h": 1.35},
			{"wall": "back",  "offset":  1.6, "y": 2.15, "w": 1.60, "h": 1.35},
			{"wall": "left",  "offset":  0.0, "y": 1.90, "w": 1.90, "h": 1.45},
			{"wall": "right", "offset":  0.0, "y": 1.90, "w": 1.90, "h": 1.45},
		],
	}))
	var int_root := b["interior_root"] as Node3D

	# Warm woven workshop carpet in center floor
	R29BuildingKit.add_rug(b, _mats, "AtelierCenterRug", Vector3(0.0, 0.0, 0.45), Vector2(4.20, 4.00), 0.0, Color(0.86, 0.44, 0.24))

	# Overhead timber rafters (y = 3.48m, clear of central chandelier at (0,0) r=1.17m) + brass hanging rods + swaying chimes
	var brass_rod_tint := Color(1.22, 0.98, 0.48)
	var rafter_zs: Array[float] = [-1.55, 1.45]
	for bi in range(rafter_zs.size()):
		var bz: float = rafter_zs[bi]
		R29BuildingKit.add_furniture_box(
			b, _mats, "AtelierRafter_%d" % bi, Vector3(0.0, 3.48, bz),
			Vector3(9.80, 0.16, 0.16), "timber_beam_dark", 3.0, Color.WHITE, 0.0, false
		)
	# Back rafter (z=-1.55): full brass display rod suspended beneath rafter (top 3.40 -> struts -> bar y=3.13)
	for sx_v in [-2.85, 0.0, 2.85]:
		var sx: float = float(sx_v)
		R29BuildingKit.add_furniture_box(b, _mats, "AtelierRodStrutBack_%.1f" % sx, Vector3(sx, 3.28, -1.55), Vector3(0.06, 0.24, 0.06), "wood_oak_furniture", 0.6, brass_rod_tint, 0.0, false)
	R29BuildingKit.add_furniture_box(b, _mats, "AtelierBrassRodBack", Vector3(0.0, 3.13, -1.55), Vector3(6.80, 0.06, 0.06), "wood_oak_furniture", 1.2, brass_rod_tint, 0.0, false)
	# Front rafter (z=+1.45): twin side brass hanging rods clearing central chandelier cleanly
	for sgn_rv in [-1.0, 1.0]:
		var sgn_r: float = float(sgn_rv)
		var rx: float = sgn_r * 2.40
		for off_v in [-0.75, 0.75]:
			var ox: float = float(off_v)
			R29BuildingKit.add_furniture_box(b, _mats, "AtelierRodStrutFront_%d_%.1f" % [int(sgn_r), ox], Vector3(rx + ox, 3.28, 1.45), Vector3(0.06, 0.24, 0.06), "wood_oak_furniture", 0.6, brass_rod_tint, 0.0, false)
		R29BuildingKit.add_furniture_box(b, _mats, "AtelierBrassRodFront_%d" % int(sgn_r), Vector3(rx, 3.13, 1.45), Vector3(1.95, 0.06, 0.06), "wood_oak_furniture", 1.0, brass_rod_tint, 0.0, false)

	var chime_colors := [
		Color(1.18, 0.92, 0.40),
		Color(0.54, 1.08, 0.92),
		Color(1.06, 0.62, 0.72),
		Color(0.72, 0.94, 1.18),
		Color(1.22, 0.84, 0.36),
	]
	var bell_spots: Array[Vector3] = [
		Vector3(-3.05, 3.10, -1.55),
		Vector3(-1.55, 3.10, -1.55),
		Vector3( 0.00, 3.10, -1.55),
		Vector3( 1.55, 3.10, -1.55),
		Vector3( 3.05, 3.10, -1.55),
		Vector3(-2.95, 3.10,  1.45),
		Vector3(-1.85, 3.10,  1.45),
		Vector3( 1.85, 3.10,  1.45),
		Vector3( 2.95, 3.10,  1.45),
	]
	for si in range(bell_spots.size()):
		_add_swaying_windbell(b, "AtelierSwayBell_%d" % si, bell_spots[si], 0.98, float(si) * 0.95, chime_colors[si % chime_colors.size()])

	# Back wall: glass-blowing & bell-tuning workbench + glowing annealing furnace + flanking supply shelves
	R29BuildingKit.add_counter(b, _mats, "AtelierTuningBench", Vector3(-0.75, 0.0, -3.45), 4.10, 0.84, 0.88, 0.0, "wood_oak_furniture")
	_record_audit_local(b, "atelier_tuning_bench", "furniture", Vector3(-0.75, 0.0, -3.45), Vector3(4.10, 0.88, 0.84))

	# Bell-tuning rack & glass curios on workbench (top at y = 0.88)
	for ti in range(2):
		var px := -1.85 + float(ti) * 1.65
		R29BuildingKit.add_furniture_box(b, _mats, "TuningRackPostL_%d" % ti, Vector3(px - 0.36, 1.16, -3.45), Vector3(0.07, 0.56, 0.07), "timber_beam_dark", 1.0, Color.WHITE, 0.0, true, LAYER_SOLID)
		R29BuildingKit.add_furniture_box(b, _mats, "TuningRackPostR_%d" % ti, Vector3(px + 0.36, 1.16, -3.45), Vector3(0.07, 0.56, 0.07), "timber_beam_dark", 1.0, Color.WHITE, 0.0, true, LAYER_SOLID)
		R29BuildingKit.add_furniture_box(b, _mats, "TuningRackBar_%d" % ti, Vector3(px, 1.48, -3.45), Vector3(0.84, 0.08, 0.08), "wood_oak_furniture", 1.0, Color(1.2, 0.98, 0.5), 0.0, true, LAYER_SOLID)
		for b_sub in range(3):
			var bx := px - 0.22 + float(b_sub) * 0.22
			R29BuildingKit.add_furniture_box(b, _mats, "BenchChime_%d_%d" % [ti, b_sub], Vector3(bx, 1.28, -3.45), Vector3(0.11, 0.22, 0.11), "wood_oak_furniture", 0.6, Color(1.28, 1.04, 0.48), 0.0, false)
	R27Props3D.add_3d_lantern(int_root, _mats, "AtelierBenchLamp", Vector3(0.85, 0.88, -3.45), 0.34, 0.44, 1.55, true)

	# Glowing glass-blowing annealing kiln at back-right (x = +2.35, z = -3.35)
	var kiln_pos := Vector3(2.35, 0.0, -3.35)
	R29BuildingKit.add_furniture_box(b, _mats, "GlassKiln_Base", kiln_pos + Vector3(0.0, 0.46, 0.0), Vector3(1.26, 0.92, 1.04), "hearth_brick_stone", 2.4, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "GlassKiln_Dome", kiln_pos + Vector3(0.0, 1.32, 0.0), Vector3(1.06, 0.80, 0.88), "hearth_brick_stone", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "GlassKiln_Flue", kiln_pos + Vector3(0.0, 2.95, 0.0), Vector3(0.52, 2.46, 0.52), "hearth_brick_stone", 2.4, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "GlassKiln_EmberCore", kiln_pos + Vector3(0.0, 1.18, 0.46), Vector3(0.52, 0.42, 0.10), "plaster_warm_ochre", 1.0, Color(1.25, 0.58, 0.18), 0.0, true, LAYER_SOLID)
	_add_flicker_omni(int_root, "GlassKilnOmni", kiln_pos + Vector3(0.0, 1.25, 0.85), Color("#FF9442"), 2.45, 9.0, 1.2)
	_record_audit_local(b, "atelier_glass_kiln", "furniture", kiln_pos, Vector3(1.26, 2.80, 1.04))

	# Flanking supply bookshelves against solid back corners (clear of windows at +/-1.6)
	R29BuildingKit.add_bookshelf(b, _mats, "AtelierShelf_BL", Vector3(-4.20, 0.0, -3.65), 1.65, 2.15, 0.0)
	R29BuildingKit.add_bookshelf(b, _mats, "AtelierShelf_BR", Vector3( 4.20, 0.0, -3.65), 1.65, 2.15, 0.0)
	_record_audit_local(b, "atelier_shelf_bl", "furniture", Vector3(-4.20, 0.0, -3.65), Vector3(1.65, 2.15, 0.52))
	_record_audit_local(b, "atelier_shelf_br", "furniture", Vector3( 4.20, 0.0, -3.65), Vector3(1.65, 2.15, 0.52))

	# Colorful woven tapestries attached directly to left/right cutaway walls so they hide cleanly when walls reveal
	for tz_v in [-2.35, 2.35]:
		var tz: float = float(tz_v)
		_add_wall_tapestry(b, "AtelierTapestry_L_%.1f" % tz, Vector3(-5.30, 1.88, tz), 1.25, 1.85, 90.0, "tapestry_windbell", Color(1.04, 0.98, 0.94), "left")
		_add_wall_tapestry(b, "AtelierTapestry_R_%.1f" % tz, Vector3( 5.30, 1.88, tz), 1.25, 1.85, -90.0, "tapestry_windbell", Color(0.96, 1.02, 1.06), "right")

	# Display & Sales Counters (wide 5.8m central aisle completely open!)
	R29BuildingKit.add_counter(b, _mats, "AtelierSalesCounter", Vector3(3.35, 0.0, 0.85), 3.30, 0.82, 0.92, -90.0, "wood_oak_furniture")
	R29BuildingKit.add_counter(b, _mats, "AtelierCurioCounter", Vector3(-3.45, 0.0, 0.65), 3.00, 0.80, 0.84, 90.0, "wood_oak_furniture")
	_record_audit_local(b, "atelier_sales_counter", "furniture", Vector3(3.35, 0.0, 0.85), Vector3(0.82, 0.92, 3.30))
	_record_audit_local(b, "atelier_curio_counter", "furniture", Vector3(-3.45, 0.0, 0.65), Vector3(0.80, 0.84, 3.00))

	# Curios, brass chimes & charm boxes stocked atop both counters
	for ci in range(3):
		var cz := -0.15 + float(ci) * 1.00
		R29BuildingKit.add_furniture_box(b, _mats, "SalesBellCurio_%d" % ci, Vector3(3.32, 1.08, cz), Vector3(0.22, 0.30, 0.22), "wood_oak_furniture", 0.7, chime_colors[ci], 15.0 * float(ci), false)
		R29BuildingKit.add_furniture_box(b, _mats, "WestCharmBox_%d" % ci, Vector3(-3.42, 0.96, cz - 0.15), Vector3(0.28, 0.22, 0.28), "tapestry_windbell", 0.8, chime_colors[ci + 2], -12.0 * float(ci), false)
	R27Props3D.add_3d_lantern(int_root, _mats, "SalesCounterLamp", Vector3(3.35, 0.92, 2.05), 0.34, 0.44, 1.45, true)

	# Potted plants flanking entrance inside (with solid colliders!)
	_add_collided_potted_plant(b, "AtelierPlant_L", Vector3(-2.15, 0.0, 3.45), 0.94, 25.0)
	_add_collided_potted_plant(b, "AtelierPlant_R", Vector3( 2.15, 0.0, 3.45), 0.94, -25.0)

	# NPC & Shop Anchor
	_npc_anchors.append({
		"id": "bell_artisan",
		"name": "风铃匠 露娜",
		"name_zh": "风铃匠 露娜",
		"char_key": "merchant",
		"role": "风铃奇珍工坊店主",
		"service": "item_shop",
		"shop_id": "windbell_craft_shop",
		"tier": "0m",
		"pos": _local_to_world(b, Vector3(4.38, 0.0, 0.85)),
		"yaw_deg": _local_yaw_to_world(b, -90.0),
		"lines": [
			"欢迎光临风铃奇珍工坊！架上每一串黄铜风铃与星露护符，都是我在后端玻璃窑亲手吹制校音的。",
			"带上护符与旅行药草再穿过北门吧，清脆的风铃声会为你们带来好运！",
		],
	})
	_shop_anchors.append({
		"id": "windbell_craft_shop",
		"name": "风铃奇珍工坊",
		"title": "风铃奇珍工坊 · 护符与手工艺品",
		"service": "item_shop",
		"shop_type": "item",
		"npc_id": "bell_artisan",
		"pos": _local_to_world(b, Vector3(2.15, 0.0, 0.85)),
		"yaw_deg": _local_yaw_to_world(b, 90.0),
		"radius": 2.8,
		"label": "[E] 风铃奇珍工坊 · 护符与手工艺品",
		"prompt": "[E] 风铃奇珍工坊 · 护符与手工艺品",
	})


# ---------------------------------------------------------------------------
# Building 7: Aren's Home — 主角艾伦的家 (-48, 0, +16)
# ---------------------------------------------------------------------------
func _build_aren_home(contract_map: Dictionary) -> void:
	var b := _create_and_register(_build_cfg(contract_map, "aren_home", {
		"id": "aren_home",
		"name_zh": "艾伦的家",
		"center": Vector3(-48.0, 0.0, 16.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 11.0,
		"depth": 9.0,
		"wall_h": 4.2,
		"roof_h": 2.6,
		"wall_tex": "plaster_timber_cream",
		"plinth_tex": "stone_foundation",
		"floor_tex": "wood_planks_oak",
		"roof_tex": "roof_terracotta",
		"door_width": 2.25,
		"door_height": 2.65,
		"door_x": 0.0,
		"cam_dist": 7.4,
		"cam_pitch_deg": -22.0,
		"cam_fov": 50.0,
		"sign_kind": "",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-4.2, 0.0),
		"has_dormers": false,
		"windows": [
			{"wall": "front", "offset": -3.3, "y": 1.85, "w": 1.55, "h": 1.40},
			{"wall": "front", "offset":  3.3, "y": 1.85, "w": 1.55, "h": 1.40},
			{"wall": "back",  "offset": -1.6, "y": 1.95, "w": 1.50, "h": 1.35},
			{"wall": "back",  "offset":  1.6, "y": 1.95, "w": 1.50, "h": 1.35},
			{"wall": "left",  "offset": -2.4, "y": 1.90, "w": 1.40, "h": 1.30},
			{"wall": "right", "offset":  0.0, "y": 1.90, "w": 1.75, "h": 1.40},
		],
	}))
	var int_root := b["interior_root"] as Node3D
	var ext_root := b["exterior_root"] as Node3D

	# Stone hearth fireplace on west wall (x = -4.20, yaw = +90 -> opens +X east into living room)
	_add_hearth_with_pulse(b, "ArenHearth", Vector3(-4.20, 0.0, 0.0), 90.0, 0.90)
	_record_audit_local(b, "aren_home_hearth", "furniture", Vector3(-4.20, 0.0, 0.0), Vector3(1.50, 2.80, 2.00))

	# Warm woven hearth rug
	R29BuildingKit.add_rug(b, _mats, "ArenHearthRug", Vector3(-0.75, 0.0, 0.35), Vector2(3.50, 3.30), 0.0, Color(0.84, 0.44, 0.24))

	# 2 Plaid-quilt beds along back-left & back-right alcoves
	R29BuildingKit.add_bed(b, _mats, "ArenBed_West", Vector3(-3.80, 0.0, -2.90), 0.0, Color(0.95, 0.98, 1.06))
	R29BuildingKit.add_bed(b, _mats, "ArenBed_East", Vector3( 3.80, 0.0, -2.90), 0.0, Color(1.06, 0.92, 0.86))
	_record_audit_local(b, "aren_bed_west", "furniture", Vector3(-3.80, 0.0, -2.90), Vector3(1.38, 1.24, 2.05))
	_record_audit_local(b, "aren_bed_east", "furniture", Vector3( 3.80, 0.0, -2.90), Vector3(1.38, 1.24, 2.05))

	# Study bookshelf (shifted to x=+1.30 clear of back-left window & showcase sightline) & oak study desk with adventure map
	R29BuildingKit.add_bookshelf(b, _mats, "ArenStudyBookshelf", Vector3(1.30, 0.0, -3.72), 1.65, 2.20, 0.0)
	_record_audit_local(b, "aren_bookshelf", "furniture", Vector3(1.30, 0.0, -3.72), Vector3(1.65, 2.20, 0.52))

	R29BuildingKit.add_table_set(b, _mats, "ArenStudyDesk", Vector3(0.0, 0.0, -2.15), Vector2(1.55, 0.82), 0.0, false, false)
	R29BuildingKit.add_furniture_box(b, _mats, "ArenAdventureMap", Vector3(-0.12, 0.825, -2.15), Vector3(0.76, 0.05, 0.48), "bounty_board_parchment", 1.0, Color.WHITE, 6.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "ArenDeskLamp", Vector3(0.52, 0.80, -2.18), 0.30, 0.40, 1.45, true)
	_add_chair(b, "ArenStudyChair", Vector3(0.0, 0.0, -1.35), 180.0, Color(0.38, 0.56, 0.78))
	_record_audit_local(b, "aren_study_desk", "furniture", Vector3(0.0, 0.0, -2.15), Vector3(1.55, 0.80, 0.82))

	# Wooden dining table with mugs & meal centerpiece (east-center, clear of player showcase & doorway)
	R29BuildingKit.add_table_set(b, _mats, "ArenDiningTable", Vector3(2.35, 0.0, 1.35), Vector2(1.45, 1.05), 0.0, true, true)
	R27Props3D.add_3d_food_feast(int_root, _mats, "ArenDiningFeast", Vector3(2.35, 0.80, 1.35), 0.88, 0.0)
	_record_audit_local(b, "aren_dining_table", "furniture", Vector3(2.35, 0.0, 1.35), Vector3(1.45, 0.80, 1.05))

	# Wooden wardrobe against front-right wall (clear of right window at z=0 and front window at x=+3.3)
	R29BuildingKit.add_furniture_box(b, _mats, "ArenWardrobeBody", Vector3(4.72, 1.04, 2.65), Vector3(0.68, 2.08, 1.42), "wood_oak_furniture", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "ArenWardrobeCap", Vector3(4.72, 2.15, 2.65), Vector3(0.76, 0.14, 1.50), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)
	for sgn_wv in [-1.0, 1.0]:
		var sgn_w: float = float(sgn_wv)
		R29BuildingKit.add_furniture_box(b, _mats, "ArenWardrobeDoor_%d" % int(sgn_w), Vector3(4.35, 1.04, 2.65 + sgn_w * 0.34), Vector3(0.06, 1.72, 0.56), "tavern_wood_wainscot", 1.8, Color.WHITE, 0.0, true, LAYER_SOLID)
	_record_audit_local(b, "aren_wardrobe", "furniture", Vector3(4.72, 0.0, 2.65), Vector3(0.76, 2.20, 1.50))

	_add_collided_potted_plant(b, "ArenInteriorPlant", Vector3(-2.05, 0.0, 3.45), 0.90, 20.0)

	# Exterior Side Garden Flower Planters & Clothesline right outside local -X wall (world Y = 0.0 -> local y = -0.12)
	var ground_y := float((b["ground_center_world"] as Vector3).y)
	for fz_v in [-2.10, 2.10]:
		var fz: float = float(fz_v)
		var fpos := Vector3(-6.10, -R29BuildingKit.FLOOR_PLINTH_Y, fz)
		var f_trough := _mats.add_solid_prop_box(ext_root, "ArenSideFlowerTrough_%.1f" % fz, fpos + Vector3(0.0, 0.14, 0.0), Vector3(0.68, 0.38, 1.55), Vector3.ZERO, "wood_oak_furniture", 1.6, Color.WHITE, LAYER_SOLID, true)
		f_trough.visible = true
		_add_solid_box_col(b, "ArenSideFlowerCol_%.1f" % fz, fpos + Vector3(0.0, 0.16, 0.0), Vector3(0.70, 0.42, 1.58))
		var soil_mi := MeshInstance3D.new()
		soil_mi.name = "ArenSideFlowerSoil_%.1f" % fz
		soil_mi.mesh = _mats.make_box_mesh(Vector3(0.56, 0.08, 1.43), "dirt_path_moss", 1.2, Color(0.55, 0.45, 0.36))
		soil_mi.position = fpos + Vector3(0.0, 0.37, 0.0)
		ext_root.add_child(soil_mi)
		_mats._register_mesh_for_batch(soil_mi, true)
		_add_solid_box_col(b, "ArenSideFlowerSoilCol_%.1f" % fz, fpos + Vector3(0.0, 0.37, 0.0), Vector3(0.56, 0.08, 1.43))
		R28Trees.add_3d_shrub_flowers(ext_root, _mats, "ArenSideFlowerShrubA_%.1f" % fz, fpos + Vector3(0.0, 0.41, -0.35), 0.78, Color(1.08, 0.68, 0.76), fz * 14.0)
		R28Trees.add_3d_shrub_flowers(ext_root, _mats, "ArenSideFlowerShrubB_%.1f" % fz, fpos + Vector3(0.0, 0.41, 0.35), 0.74, Color(1.12, 0.96, 0.48), fz * 19.0)
		_record_audit_local(b, "aren_side_flower_%.1f" % fz, "furniture", fpos, Vector3(0.70, 0.80, 1.58), ground_y)

	# Side Garden Clothesline (posts solidly collided; rope & cloth strictly named "Clothesline*" at y >= 1.95m above ground)
	var cl_x := -6.85
	for cz_v in [-2.15, 2.15]:
		var cz: float = float(cz_v)
		var p_base := Vector3(cl_x, -R29BuildingKit.FLOOR_PLINTH_Y, cz)
		_mats.add_solid_prop_box(ext_root, "ArenClotheslinePost_%.1f" % cz, p_base + Vector3(0.0, 1.32, 0.0), Vector3(0.16, 2.76, 0.16), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
		_add_solid_box_col(b, "ArenClotheslinePostCol_%.1f" % cz, p_base + Vector3(0.0, 1.32, 0.0), Vector3(0.18, 2.76, 0.18))
	var cl_rope := MeshInstance3D.new()
	cl_rope.name = "ClotheslineMainRope"
	cl_rope.mesh = _mats.make_box_mesh(Vector3(0.04, 0.04, 4.30), "wood_planks_oak", 1.2, Color(0.68, 0.56, 0.38))
	cl_rope.position = Vector3(cl_x, 2.48, 0.0)
	ext_root.add_child(cl_rope)
	_mats._register_mesh_for_batch(cl_rope, true)

	var cloth_cols := [Color(0.96, 0.88, 0.74), Color(0.78, 0.34, 0.30), Color(0.36, 0.58, 0.84), Color(0.90, 0.74, 0.34), Color(0.46, 0.70, 0.46)]
	for ci in range(5):
		var cz := lerpf(-1.60, 1.60, float(ci) / 4.0)
		var ch := 0.52 + float(ci % 2) * 0.10
		var cmi := MeshInstance3D.new()
		cmi.name = "ClotheslineCloth_%d" % ci
		cmi.mesh = _mats.make_box_mesh(Vector3(0.04, ch, 0.48), "sail_cloth_cream", 1.2, cloth_cols[ci])
		cmi.position = Vector3(cl_x, 2.45 - ch * 0.5, cz)
		cmi.rotation_degrees.y = sin(float(ci) * 1.4) * 12.0
		ext_root.add_child(cmi)
		_mats._register_mesh_for_batch(cmi, true)

	# Interact Anchor & Cozy Neighbor Outside
	_interact_anchors.append({
		"id": "aren_home_bed",
		"kind": "tavern_inn_rest",
		"name": "艾伦的床铺",
		"label": "[E] 艾伦的家 · 稍作休整",
		"line": "在家里的暖床上安心歇了一会儿，精神饱满地准备再次出发！",
		"pos": _local_to_world(b, Vector3(-2.70, 0.0, -2.55)),
		"radius": 2.8,
	})
	_npc_anchors.append({
		"id": "aren_neighbor",
		"name": "邻家阿姨 贝拉",
		"name_zh": "邻家阿姨 贝拉",
		"char_key": "villager_f",
		"role": "西外环邻家主妇",
		"service": "",
		"tier": "0m",
		"pos": _local_to_world(b, Vector3(-3.65, -R29BuildingKit.FLOOR_PLINTH_Y, 6.20)),
		"yaw_deg": _local_yaw_to_world(b, 20.0),
		"lines": [
			"早呀艾伦！门前花圃的晨露玫瑰开得真好，院侧晾着的衣服也带着太阳香呢。",
			"听说镇长和卫兵都在北半月高台那儿守望，出门前记得回屋里暖床上歇足精神！",
		],
	})


# ---------------------------------------------------------------------------
# Building 8: Windbell Chapel — 晨风圣堂 (-21, +3.6, -49)
# ---------------------------------------------------------------------------
func _build_windbell_chapel(contract_map: Dictionary) -> void:
	var b := _create_and_register(_build_cfg(contract_map, "windbell_chapel", {
		"id": "windbell_chapel",
		"name_zh": "晨风圣堂",
		"center": Vector3(-21.0, 3.6, -49.0),
		"face_target_xz": Vector2(0.0, -34.0),
		"width": 16.0,
		"depth": 11.5,
		"wall_h": 6.2,
		"roof_h": 3.4,
		"wall_tex": "stone_foundation",
		"plinth_tex": "curb_stone",
		"floor_tex": "plaza_flagstone",
		"roof_tex": "roof_slate_blue",
		"window_tex": "stained_glass_chapel",
		"door_width": 2.8,
		"door_height": 3.4,
		"door_x": 0.0,
		"cam_dist": 9.2,
		"cam_pitch_deg": -19.0,
		"cam_fov": 50.0,
		"sign_kind": "",
		"has_chimney": false,
		"has_dormers": true,
		"windows": [
			{"wall": "front", "offset": -4.8, "y": 2.95, "w": 1.95, "h": 3.60, "tex": "stained_glass_chapel"},
			{"wall": "front", "offset":  4.8, "y": 2.95, "w": 1.95, "h": 3.60, "tex": "stained_glass_chapel"},
			{"wall": "back",  "offset": -4.6, "y": 3.05, "w": 1.95, "h": 3.60, "tex": "stained_glass_chapel"},
			{"wall": "back",  "offset":  4.6, "y": 3.05, "w": 1.95, "h": 3.60, "tex": "stained_glass_chapel"},
			{"wall": "left",  "offset": -2.8, "y": 3.05, "w": 2.05, "h": 3.80, "tex": "stained_glass_chapel"},
			{"wall": "left",  "offset":  2.8, "y": 3.05, "w": 2.05, "h": 3.80, "tex": "stained_glass_chapel"},
			{"wall": "right", "offset": -2.8, "y": 3.05, "w": 2.05, "h": 3.80, "tex": "stained_glass_chapel"},
			{"wall": "right", "offset":  2.8, "y": 3.05, "w": 2.05, "h": 3.80, "tex": "stained_glass_chapel"},
		],
	}))
	var int_root := b["interior_root"] as Node3D

	# Grand central red-carpeted nave aisle (2.8m+ clear nave from front door to altar step)
	R29BuildingKit.add_rug(b, _mats, "ChapelNaveCarpet", Vector3(0.0, 0.0, 1.48), Vector2(2.60, 6.96), 0.0, Color(0.84, 0.22, 0.20))

	# 2 symmetrical rows of 3 solid oak prayer pews (total 6 pews, leaving 3.4m wide central aisle!)
	var pew_zs := [-0.75, 0.95, 2.65]
	for pi in range(pew_zs.size()):
		var pz: float = pew_zs[pi]
		for sgn_xv in [-1.0, 1.0]:
			var sgn_x: float = float(sgn_xv)
			var px: float = sgn_x * 3.20
			var pname := "ChapelPew_%s_%d" % [("L" if sgn_x < 0.0 else "R"), pi]
			# End cheeks [y: 0..0.92], seat BETWEEN cheeks [x: +-1.36, y: 0.39..0.49], backrest [y: 0.49..1.10] -> zero overlap!
			R29BuildingKit.add_furniture_box(b, _mats, pname + "_EndL", Vector3(px - 1.43, 0.46, pz), Vector3(0.14, 0.92, 0.56), "timber_beam_dark", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
			R29BuildingKit.add_furniture_box(b, _mats, pname + "_EndR", Vector3(px + 1.43, 0.46, pz), Vector3(0.14, 0.92, 0.56), "timber_beam_dark", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
			R29BuildingKit.add_furniture_box(b, _mats, pname + "_Seat", Vector3(px, 0.44, pz), Vector3(2.72, 0.10, 0.48), "wood_oak_furniture", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
			R29BuildingKit.add_furniture_box(b, _mats, pname + "_Back", Vector3(px, 0.79, pz + 0.19), Vector3(2.72, 0.60, 0.10), "wood_oak_furniture", 2.2, Color(0.95, 0.88, 0.78), 0.0, true, LAYER_SOLID)
			_record_audit_local(b, pname, "furniture", Vector3(px, 0.0, pz), Vector3(3.00, 1.09, 0.56))

	# Raised walkable stone altar platform (z in [-5.23, -2.47], 0.16m clear of back wall/piers, y = 0.24m) & front step (z in [-2.44, -2.04], y = 0.12m)
	R29BuildingKit.add_walkable_deck(b, _mats, "ChapelAltarPlatform", Vector3(0.0, 0.12, -3.85), Vector3(7.40, 0.24, 2.76), "curb_stone", 3.2, Color(1.04, 1.01, 0.96))
	R29BuildingKit.add_walkable_deck(b, _mats, "ChapelAltarStep", Vector3(0.0, 0.06, -2.24), Vector3(4.40, 0.12, 0.40), "plaza_flagstone", 3.0, Color.WHITE)
	R29BuildingKit.add_rug(b, _mats, "ChapelAltarRug", Vector3(0.0, 0.24, -3.55), Vector2(2.60, 1.60), 0.0, Color(0.84, 0.22, 0.20))

	# Sacred stone altar table on platform (y = 0.24)
	var altar_y := 0.24
	R29BuildingKit.add_furniture_box(b, _mats, "ChapelAltarBase", Vector3(0.0, altar_y + 0.44, -3.55), Vector3(1.86, 0.88, 0.78), "stone_foundation", 2.2, Color(1.04, 1.02, 0.98), 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "ChapelAltarTop", Vector3(0.0, altar_y + 0.94, -3.55), Vector3(2.12, 0.12, 0.98), "curb_stone", 2.0, Color(1.08, 1.04, 0.96), 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "ChapelAltarCloth", Vector3(0.0, altar_y + 1.03, -3.55), Vector3(0.68, 0.06, 1.02), "awning_blue_cream", 1.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "ChapelAltarChalice", Vector3(0.0, altar_y + 1.18, -3.55), Vector3(0.20, 0.24, 0.20), "wood_oak_furniture", 0.5, Color(1.30, 1.06, 0.48), 0.0, false)
	_record_audit_local(b, "chapel_altar", "furniture", Vector3(0.0, altar_y, -3.55), Vector3(2.12, 1.10, 0.98), _bldg_floor_y(b) + altar_y)

	# Ornate golden candelabras flanking the altar
	for sgn_cv in [-1.0, 1.0]:
		var sgn_c: float = float(sgn_cv)
		var cx: float = sgn_c * 1.55
		var cz := -3.60
		var cn := "ChapelCandelabra_%s" % ("L" if sgn_c < 0.0 else "R")
		R29BuildingKit.add_furniture_box(b, _mats, cn + "_Base", Vector3(cx, altar_y + 0.09, cz), Vector3(0.46, 0.18, 0.46), "wood_oak_furniture", 1.0, Color(1.24, 1.00, 0.48), 0.0, true, LAYER_SOLID)
		R29BuildingKit.add_furniture_box(b, _mats, cn + "_Stem", Vector3(cx, altar_y + 0.78, cz), Vector3(0.14, 1.20, 0.14), "wood_oak_furniture", 1.0, Color(1.26, 1.02, 0.48), 0.0, true, LAYER_SOLID)
		R29BuildingKit.add_furniture_box(b, _mats, cn + "_Arm", Vector3(cx, altar_y + 1.42, cz), Vector3(0.64, 0.08, 0.14), "wood_oak_furniture", 1.0, Color(1.28, 1.04, 0.50), 0.0, true, LAYER_SOLID)
		for ci in range(-1, 2):
			var ccx: float = cx + float(ci) * 0.24
			R29BuildingKit.add_furniture_box(b, _mats, "%s_Wax_%d" % [cn, ci + 1], Vector3(ccx, altar_y + 1.58, cz), Vector3(0.07, 0.24, 0.07), "plaster_timber_cream", 0.5, Color(1.06, 1.00, 0.86), 0.0, false)
			R27Props3D._add_rot_box(int_root, _mats, "%s_Flame_%d" % [cn, ci + 1], Vector3(ccx, altar_y + 1.75, cz), Vector3(0.055, 0.11, 0.055), Vector3(0.0, 45.0, 0.0), "plaster_timber_cream", 0.5, Color(1.22, 0.94, 0.42), 1.80, false, true)
		_add_flicker_omni(int_root, cn + "_Light", Vector3(cx, altar_y + 1.90, cz + 0.25), Color("#FFBA62"), 2.15, 10.5, sgn_c * 0.9)
		_record_audit_local(b, cn.to_lower(), "furniture", Vector3(cx, altar_y, cz), Vector3(0.64, 1.80, 0.46), _bldg_floor_y(b) + altar_y)

	# Grand pipe organ behind the altar (z = -4.79, seated wholly on platform [-5.23, -2.47], y = 0.24)
	R29BuildingKit.add_furniture_box(b, _mats, "ChapelOrganChest", Vector3(0.0, altar_y + 0.72, -4.79), Vector3(3.80, 1.44, 0.74), "timber_beam_dark", 2.6, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "ChapelOrganCornice", Vector3(0.0, altar_y + 1.51, -4.79), Vector3(3.96, 0.14, 0.82), "wood_oak_furniture", 2.2, Color(1.16, 0.92, 0.44), 0.0, true, LAYER_SOLID)
	for pi in range(9):
		var t_sym := absf(float(pi - 4)) / 4.0
		var p_h := lerpf(3.15, 1.65, t_sym)
		var px := lerpf(-1.52, 1.52, float(pi) / 8.0)
		var pipe_y := altar_y + 1.58 + p_h * 0.5
		R29BuildingKit.add_furniture_box(b, _mats, "ChapelOrganPipe_%d" % pi, Vector3(px, pipe_y, -4.79), Vector3(0.20, p_h, 0.20), "wood_oak_furniture", 1.2, Color(1.26, 1.04, 0.52), 0.0, true, LAYER_SOLID)
	_record_audit_local(b, "chapel_pipe_organ", "furniture", Vector3(0.0, altar_y, -4.79), Vector3(3.96, 4.40, 0.82), _bldg_floor_y(b) + altar_y)

	# Stained-glass sunbeam shafts (mats.add_godray_beam, automatically classified as soft FX!)
	var ray_specs := [
		["ChapelGodRay_L1", Vector3(-7.2, 4.35, -2.8), 6.4, 0.45, 1.35, Vector3(0.68, -0.58, 0.12), 0.14],
		["ChapelGodRay_L2", Vector3(-7.2, 4.35,  2.8), 6.4, 0.45, 1.35, Vector3(0.68, -0.58, -0.10), 0.14],
		["ChapelGodRay_R1", Vector3( 7.2, 4.35, -2.8), 6.4, 0.45, 1.35, Vector3(-0.68, -0.58, 0.12), 0.14],
		["ChapelGodRay_R2", Vector3( 7.2, 4.35,  2.8), 6.4, 0.45, 1.35, Vector3(-0.68, -0.58, -0.10), 0.14],
	]
	for rs in ray_specs:
		var ra := rs as Array
		var mi := _mats.add_godray_beam(int_root, str(ra[0]), ra[1] as Vector3, float(ra[2]), float(ra[3]), float(ra[4]), ra[5] as Vector3, float(ra[6]))
		if mi != null and mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)

	# Sanctuary chapel banners attached to left/right cutaway walls so they hide cleanly on cutaway & swaying chimes overhead
	_add_wall_tapestry(b, "ChapelBanner_L", Vector3(-7.54, 2.25, 0.0), 1.15, 2.20, 90.0, "awning_blue_cream", Color(0.98, 1.02, 1.08), "left")
	_add_wall_tapestry(b, "ChapelBanner_R", Vector3( 7.54, 2.25, 0.0), 1.15, 2.20, -90.0, "awning_blue_cream", Color(0.98, 1.02, 1.08), "right")
	_add_swaying_windbell(b, "ChapelSanctuaryBell_L", Vector3(-2.4, 5.2, -2.4), 1.15, 0.4, Color(0.76, 0.94, 1.22))
	_add_swaying_windbell(b, "ChapelSanctuaryBell_R", Vector3( 2.4, 5.2, -2.4), 1.15, 1.8, Color(1.22, 0.98, 0.48))

	# NPCs & Blessing Altar Interact Anchor
	_npc_anchors.append({
		"id": "clara",
		"name": "圣堂修女 克拉拉",
		"name_zh": "圣堂修女 克拉拉",
		"char_key": "clara",
		"role": "晨风圣堂司铎",
		"service": "",
		"tier": "+3.6m",
		"pos": _local_to_world(b, Vector3(-1.95, 0.0, -1.95)),
		"yaw_deg": _local_yaw_to_world(b, 15.0),
		"lines": [
			"愿晨风的暖阳与圣堂风铃护佑你的旅途，艾伦。北半月高台的晨风圣堂永远向每位旅人敞开。",
			"彩绘玻璃窗将天光洒在管风琴与祷告长椅间——若战斗后需要疗愈，请随时在祭坛前祈福！",
		],
	})
	_npc_anchors.append({
		"id": "chapel_pilgrim_inside",
		"name": "圣堂祈祷者 艾莉",
		"name_zh": "圣堂祈祷者 艾莉",
		"char_key": "villager_f",
		"role": "巡礼祷告者",
		"service": "",
		"tier": "+3.6m",
		"pos": _local_to_world(b, Vector3(2.35, 0.0, 0.15)),
		"yaw_deg": _local_yaw_to_world(b, 170.0),
		"line": "听着祭坛后方管风琴的悠长和声，望着彩绘玻璃透进来的微光，心里一下子就安宁下来了。",
	})
	_interact_anchors.append({
		"id": "chapel_blessing_altar",
		"kind": "cathedral_blessing",
		"service": "cathedral_blessing",
		"name": "晨风圣堂祭坛",
		"label": "[E] 晨风圣堂祭坛 · 祈福祝福",
		"pos": _local_to_world(b, Vector3(0.0, 0.0, -1.95)),
		"radius": 2.8,
	})


# ---------------------------------------------------------------------------
# Building 9: Mayor Manor — 镇长莫里斯官邸 (+21, +3.6, -49)
# ---------------------------------------------------------------------------
func _build_mayor_manor(contract_map: Dictionary) -> void:
	var b := _create_and_register(_build_cfg(contract_map, "mayor_manor", {
		"id": "mayor_manor",
		"name_zh": "镇长莫里斯官邸",
		"center": Vector3(21.0, 3.6, -49.0),
		"face_target_xz": Vector2(0.0, -34.0),
		"width": 15.0,
		"depth": 10.5,
		"wall_h": 5.2,
		"roof_h": 2.9,
		"wall_tex": "plaster_timber_cream",
		"plinth_tex": "stone_foundation",
		"floor_tex": "wood_planks_oak",
		"roof_tex": "roof_terracotta",
		"door_width": 2.4,
		"door_height": 2.8,
		"door_x": 0.0,
		"cam_dist": 8.6,
		"cam_pitch_deg": -20.0,
		"cam_fov": 50.0,
		"sign_kind": "",
		"has_chimney": true,
		"chimney_local_xz": Vector2(6.2, -1.55),
		"has_dormers": true,
		"windows": [
			{"wall": "front", "offset": -4.2, "y": 2.15, "w": 1.75, "h": 1.65},
			{"wall": "front", "offset":  4.2, "y": 2.15, "w": 1.75, "h": 1.65},
			{"wall": "back",  "offset": -1.6, "y": 2.25, "w": 1.70, "h": 1.65},
			{"wall": "back",  "offset":  1.6, "y": 2.25, "w": 1.70, "h": 1.65},
			{"wall": "left",  "offset":  2.0, "y": 2.15, "w": 1.75, "h": 1.65},
			{"wall": "right", "offset":  2.0, "y": 2.15, "w": 1.75, "h": 1.65},
		],
	}))
	var int_root := b["interior_root"] as Node3D

	# Crimson-gold council rug (width 5.90 -> ends at x=+2.60, 0.15m clear of ManorReceptionRug!)
	R29BuildingKit.add_rug(b, _mats, "ManorCouncilRug", Vector3(-0.35, 0.0, -1.75), Vector2(5.90, 4.60), 0.0, Color(0.80, 0.24, 0.22))

	# Long oak council conference table in center-back + 6 chairs + rolled town-planning blueprints
	R29BuildingKit.add_table_set(b, _mats, "ManorCouncilTable", Vector3(-0.35, 0.0, -2.10), Vector2(4.60, 1.35), 0.0, false, false)
	R29BuildingKit.add_furniture_box(b, _mats, "ManorTownBlueprint", Vector3(-0.35, 0.825, -2.10), Vector3(1.55, 0.05, 0.90), "bounty_board_parchment", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "ManorScrollRollA", Vector3(-1.65, 0.85, -2.25), Vector3(0.14, 0.10, 0.56), "plaster_timber_cream", 0.8, Color(1.04, 0.96, 0.82), 18.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "ManorScrollRollB", Vector3( 1.05, 0.85, -1.95), Vector3(0.14, 0.10, 0.52), "plaster_timber_cream", 0.8, Color(1.02, 0.92, 0.78), -22.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "ManorCouncilCandleL", Vector3(-2.15, 0.80, -2.10), 0.32, 0.42, 1.50, true)
	R27Props3D.add_3d_lantern(int_root, _mats, "ManorCouncilCandleR", Vector3( 1.45, 0.80, -2.10), 0.32, 0.42, 1.50, true)
	_record_audit_local(b, "mayor_council_table", "furniture", Vector3(-0.35, 0.0, -2.10), Vector3(4.60, 0.80, 1.35))

	for ci in range(3):
		var cx := -1.75 + float(ci) * 1.40
		_add_chair(b, "ManorCouncilChairN_%d" % ci, Vector3(cx, 0.0, -3.15), 0.0, Color(0.84, 0.24, 0.24))
		_add_chair(b, "ManorCouncilChairS_%d" % ci, Vector3(cx, 0.0, -1.05), 180.0, Color(0.84, 0.24, 0.24))

	# Floor-to-ceiling chronicle bookshelves along left & back walls (clear of windows, hearth & reception)
	R29BuildingKit.add_bookshelf(b, _mats, "ManorChronicleShelf_L", Vector3(-6.60, 0.0, -2.15), 3.20, 3.40, 90.0)
	R29BuildingKit.add_bookshelf(b, _mats, "ManorChronicleShelf_BL", Vector3(-4.50, 0.0, -4.45), 2.80, 3.40, 0.0)
	R29BuildingKit.add_bookshelf(b, _mats, "ManorChronicleShelf_BR", Vector3( 5.15, 0.0, -4.45), 1.80, 3.40, 0.0)
	_record_audit_local(b, "manor_bookshelf_l", "furniture", Vector3(-6.60, 0.0, -2.15), Vector3(0.56, 3.40, 3.20))
	_record_audit_local(b, "manor_bookshelf_bl", "furniture", Vector3(-4.50, 0.0, -4.45), Vector3(2.80, 3.40, 0.56))
	_record_audit_local(b, "manor_bookshelf_br", "furniture", Vector3( 5.15, 0.0, -4.45), Vector3(1.80, 3.40, 0.56))

	# Carved stone hearth fireplace on right wall (x = +6.45, yaw = -90 -> opens -X west into manor)
	_add_hearth_with_pulse(b, "ManorHearth", Vector3(6.45, 0.0, -1.55), -90.0, 0.98)
	_record_audit_local(b, "manor_hearth", "furniture", Vector3(6.45, 0.0, -1.55), Vector3(1.60, 3.20, 2.20))

	# Cozy velvet-tinted reception seating on right (leaving center & (-1.4, 2.0) completely clear)
	R29BuildingKit.add_rug(b, _mats, "ManorReceptionRug", Vector3(4.35, 0.0, 1.35), Vector2(3.20, 3.00), 0.0, Color(0.28, 0.44, 0.64))
	R29BuildingKit.add_furniture_box(b, _mats, "ManorSetteeBase", Vector3(4.15, 0.24, 2.05), Vector3(1.85, 0.48, 0.78), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "ManorSetteeCushion", Vector3(4.15, 0.53, 1.97), Vector3(1.72, 0.10, 0.62), "rug_crimson_gold", 1.5, Color(0.86, 0.24, 0.28), 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "ManorSetteeBack", Vector3(4.15, 0.76, 2.38), Vector3(1.85, 0.56, 0.12), "wood_oak_furniture", 2.0, Color(0.86, 0.24, 0.28), 0.0, true, LAYER_SOLID)
	_add_chair(b, "ManorReceptionArmchair", Vector3(5.65, 0.0, 0.85), -90.0, Color(0.86, 0.24, 0.28))
	R29BuildingKit.add_table_set(b, _mats, "ManorReceptionTeaTable", Vector3(4.15, 0.0, 0.85), Vector2(1.05, 0.82), 0.0, false, true)
	_record_audit_local(b, "manor_reception_settee", "furniture", Vector3(4.15, 0.0, 2.05), Vector3(1.85, 1.04, 0.78))

	# Heraldic wall shields mounted high above mantel (>=0.07m clear of ChimneyHood x=6.0825) & back wall pier
	R29BuildingKit.add_wall_shield(int_root, _mats, "ManorHearthShield", Vector3(5.90, 2.75, -1.55), 1.05, 1.22, -90.0)
	R29BuildingKit.add_wall_shield(int_root, _mats, "ManorBackShield", Vector3(0.0, 2.85, -4.65), 1.15, 1.32, 0.0)
	_add_collided_potted_plant(b, "ManorEntryPlant_L", Vector3(-2.45, 0.0, 4.15), 0.94, 25.0)
	_add_collided_potted_plant(b, "ManorEntryPlant_R", Vector3( 2.45, 0.0, 4.15), 0.94, -25.0)

	# NPC & Chronicle Desk Interact Anchor
	_npc_anchors.append({
		"id": "manor_clerk",
		"name": "官邸书记官 菲奥娜",
		"name_zh": "官邸书记官 菲奥娜",
		"char_key": "villager_f",
		"role": "镇长官邸总管书记官",
		"service": "",
		"tier": "+3.6m",
		"pos": _local_to_world(b, Vector3(-3.35, 0.0, -0.45)),
		"yaw_deg": _local_yaw_to_world(b, 28.0),
		"lines": [
			"欢迎来到镇长莫里斯官邸！桌上摊开的羊皮卷正是晨风环形王都十座工坊与殿堂的全城总图。",
			"内环有酒馆、面包坊、铁匠铺、行会与炼金铺，外环是风铃工坊、艾伦之家、演武圆场与钟亭果园，南北两翼高台与翡翠海湾相望。",
			"莫里斯镇长此刻正在中央风铃喷泉广场迎候归来的冒险者，出发前不妨先查阅这里的规划卷宗！",
		],
	})
	_interact_anchors.append({
		"id": "mayor_chronicle_desk",
		"kind": "guild_lore",
		"name": "晨风环城规划图",
		"label": "[E] 查阅晨风环城规划图",
		"line": "羊皮卷上清晰绘着以风铃喷泉为圆心的双环街区、北半月圣堂高台与南半月翡翠港湾——全镇十座工坊与殿堂紧密相连。",
		"pos": _local_to_world(b, Vector3(-0.35, 0.0, -0.55)),
		"radius": 2.8,
	})


# ---------------------------------------------------------------------------
# Building 10: Harbor Warehouse & Waterwheel — 海港商行与水车栈房 (+22, -2.4, +45)
# ---------------------------------------------------------------------------
func _build_harbor_warehouse(contract_map: Dictionary) -> void:
	var b := _create_and_register(_build_cfg(contract_map, "harbor_warehouse", {
		"id": "harbor_warehouse",
		"name_zh": "海港商行与水车栈房",
		"center": Vector3(22.0, -2.4, 45.0),
		"face_target_xz": Vector2(0.0, 48.0),
		"width": 12.0,
		"depth": 9.0,
		"wall_h": 4.8,
		"roof_h": 2.6,
		"wall_tex": "plaster_warm_ochre",
		"plinth_tex": "water_stone_moss",
		"floor_tex": "harbor_wood_pier",
		"roof_tex": "roof_slate_blue",
		"door_width": 2.4,
		"door_height": 2.7,
		"door_x": 0.0,
		"cam_dist": 7.8,
		"cam_pitch_deg": -21.0,
		"cam_fov": 50.0,
		"sign_kind": "general",
		"has_chimney": false,
		"has_dormers": false,
		"windows": [
			{"wall": "front", "offset": -3.6, "y": 1.95, "w": 1.65, "h": 1.45},
			{"wall": "front", "offset":  3.6, "y": 1.95, "w": 1.65, "h": 1.45},
			{"wall": "back",  "offset": -1.45, "y": 2.15, "w": 1.45, "h": 1.40},
			{"wall": "back",  "offset":  1.45, "y": 2.15, "w": 1.45, "h": 1.40},
			{"wall": "left",  "offset":  0.0, "y": 1.95, "w": 1.90, "h": 1.45},
			{"wall": "right", "offset": -2.2, "y": 2.05, "w": 1.70, "h": 1.45},
		],
	}))
	var int_root := b["interior_root"] as Node3D

	# Interior maritime rug & central navigation sea-chart table (clear of doorway & showcase player at z=+1.6)
	R29BuildingKit.add_rug(b, _mats, "HarborChartRug", Vector3(-0.35, 0.0, -1.35), Vector2(3.40, 2.40), 0.0, Color(0.24, 0.56, 0.60))
	R29BuildingKit.add_table_set(b, _mats, "HarborChartTable", Vector3(-0.35, 0.0, -1.35), Vector2(2.30, 1.25), 0.0, false, false)
	R29BuildingKit.add_furniture_box(b, _mats, "HarborSeaChart", Vector3(-0.35, 0.825, -1.35), Vector3(1.50, 0.05, 0.85), "bounty_board_parchment", 1.4, Color.WHITE, 0.0, true, LAYER_SOLID)
	R29BuildingKit.add_furniture_box(b, _mats, "HarborCompassBrass", Vector3(0.55, 0.90, -1.45), Vector3(0.20, 0.16, 0.20), "wood_oak_furniture", 0.5, Color(1.28, 1.04, 0.48), 25.0, false)
	R27Props3D.add_3d_lantern(int_root, _mats, "HarborChartLamp", Vector3(-1.20, 0.80, -1.25), 0.32, 0.42, 1.50, true)
	_record_audit_local(b, "harbor_chart_table", "furniture", Vector3(-0.35, 0.0, -1.35), Vector3(2.30, 0.80, 1.25))

	# Maritime merchant counter near entrance-right
	R29BuildingKit.add_counter(b, _mats, "HarborMerchantCounter", Vector3(3.30, 0.0, 1.25), 3.10, 0.84, 0.94, -90.0, "wood_oak_furniture")
	R29BuildingKit.add_furniture_box(b, _mats, "HarborTradeLedger", Vector3(3.30, 0.97, 1.85), Vector3(0.36, 0.06, 0.48), "bounty_board_parchment", 0.8, Color.WHITE, -90.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "HarborCounterLamp", Vector3(3.30, 0.94, 0.35), 0.34, 0.44, 1.50, true)
	_record_audit_local(b, "harbor_merchant_counter", "furniture", Vector3(3.30, 0.0, 1.25), Vector3(0.84, 0.94, 3.10))

	# High timber storage racks along back corners (clear of back windows at +-1.45, w=1.45) & left wall
	_build_storage_rack(b, "HarborRack_BackL", Vector3(-4.55, 0.0, -3.68), 1.65, 2.70, 0.82, 0.0)
	_build_storage_rack(b, "HarborRack_BackR", Vector3( 4.55, 0.0, -3.68), 1.65, 2.70, 0.82, 0.0)
	_build_storage_rack(b, "HarborRack_LeftBack", Vector3(-5.15, 0.0, -2.10), 2.10, 2.60, 0.80, 90.0)

	# Stacked spice barrels, cargo crates & fish-barrel display
	R29BuildingKit.add_barrel_cluster(b, _mats, "HarborSpiceBarrels_L", Vector3(-4.20, 0.0, 1.80), 4, 14.0)
	R29BuildingKit.add_crate_stack(b, _mats, "HarborCargoCrates_BL", Vector3(-1.85, 0.0, -3.45), -10.0)
	R29BuildingKit.add_crate_stack(b, _mats, "HarborCargoCrates_BR", Vector3( 1.75, 0.0, -3.45), 16.0)
	_record_audit_local(b, "harbor_spice_barrels", "furniture", Vector3(-4.20, 0.0, 1.80), Vector3(1.60, 1.70, 1.40))
	_record_audit_local(b, "harbor_crates_bl", "furniture", Vector3(-1.85, 0.0, -3.45), Vector3(1.50, 1.32, 1.20))
	_record_audit_local(b, "harbor_crates_br", "furniture", Vector3( 1.75, 0.0, -3.45), Vector3(1.50, 1.32, 1.20))

	for fb_idx in range(2):
		var fpos := Vector3(-2.85 - float(fb_idx) * 0.92, 0.0, 2.75 + float(fb_idx) * 0.25)
		_add_r29_fish_barrel(b, "HarborFishBarrel_%d" % fb_idx, fpos, 1.0, 18.0 * float(fb_idx))
		_add_solid_cyl_col(b, "HarborFishBarrel_Col_%d" % fb_idx, fpos + Vector3(0.0, 0.52, 0.0), 0.44, 1.04)
		_record_audit_local(b, "harbor_fish_barrel_%d" % fb_idx, "furniture", fpos, Vector3(0.88, 1.08, 0.88))

	# Exterior Rotating 12-Paddle Oak Waterwheel + Axle + Timber Raceway Flume on +X seaside wall
	_build_exterior_seaside_waterwheel(b)

	# NPCs & Harbor Market Shop Anchor
	_npc_anchors.append({
		"id": "owen",
		"name": "海港商行掌柜 欧文",
		"name_zh": "海港商行掌柜 欧文",
		"char_key": "owen",
		"role": "海港远洋货商",
		"service": "item_shop",
		"shop_id": "harbor_market",
		"tier": "-2.4m",
		"pos": _local_to_world(b, Vector3(4.55, 0.0, 1.25)),
		"yaw_deg": _local_yaw_to_world(b, -90.0),
		"lines": [
			"欢迎来到海港商行与水车栈房！外墙那具十二叶橡木水车正随着海湾暗渠滚滚运转呢。",
			"远洋商船刚刚卸下肉桂香料、银鳞鱼干和旅途回复药剂，随时挑点趁手的补给吧！",
		],
	})
	_npc_anchors.append({
		"id": "harbor_dockhand",
		"name": "水车栈房理货员 杰克",
		"name_zh": "水车栈房理货员 杰克",
		"char_key": "patron_a",
		"role": "栈房理货员",
		"service": "",
		"tier": "-2.4m",
		"pos": _local_to_world(b, Vector3(-2.45, 0.0, 0.45)),
		"yaw_deg": _local_yaw_to_world(b, 50.0),
		"line": "货架和航海海图全都清点完毕，西边两艘白帆大船正泊在木栈桥旁等着装货呢！",
	})
	_shop_anchors.append({
		"id": "harbor_market",
		"name": "海港商行",
		"title": "海港商行 · 远洋香料与渔获补给",
		"service": "item_shop",
		"shop_type": "harbor",
		"npc_id": "owen",
		"pos": _local_to_world(b, Vector3(2.15, 0.0, 1.25)),
		"yaw_deg": _local_yaw_to_world(b, 90.0),
		"radius": 2.8,
		"label": "[E] 海港商行 · 远洋香料与渔获补给",
		"prompt": "[E] 海港商行 · 远洋香料与渔获补给",
	})


func _build_storage_rack(
	b: Dictionary, rname: String, local_base: Vector3, width_m: float, height_m: float, depth_m: float, yaw_deg: float
) -> void:
	var rot_rad := deg_to_rad(yaw_deg)
	var by := Basis(Vector3.UP, rot_rad)
	var px_off := width_m * 0.5 - 0.10
	var pz_off := depth_m * 0.5 - 0.10
	for sx_v in [-1.0, 1.0]:
		var sx: float = float(sx_v)
		for sz_v in [-1.0, 1.0]:
			var sz: float = float(sz_v)
			R29BuildingKit.add_furniture_box(
				b, _mats, "%s_Post_%d_%d" % [rname, int(sx), int(sz)],
				local_base + by * Vector3(sx * px_off, height_m * 0.5, sz * pz_off),
				Vector3(0.16, height_m, 0.16), "timber_beam_dark", 2.0, Color.WHITE, yaw_deg, true, LAYER_SOLID
			)
	var shelf_w := width_m - 0.36
	for sy_v in [0.95, 1.85, height_m - 0.08]:
		var sy: float = float(sy_v)
		R29BuildingKit.add_furniture_box(
			b, _mats, "%s_Shelf_%.2f" % [rname, sy],
			local_base + by * Vector3(0.0, sy, 0.0),
			Vector3(shelf_w, 0.08, depth_m - 0.06), "wood_oak_furniture", 2.2, Color.WHITE, yaw_deg, true, LAYER_SOLID
		)
	# Cargo crates seated cleanly atop lower and middle shelves strictly inside posts
	var box_w := minf(0.56, shelf_w * 0.36)
	var box_x := shelf_w * 0.25
	R29BuildingKit.add_furniture_box(
		b, _mats, rname + "_BoxA", local_base + by * Vector3(-box_x, 1.25, 0.0),
		Vector3(box_w, 0.52, minf(0.56, depth_m - 0.18)), "market_fruit_crates", 1.4, Color.WHITE, yaw_deg, true, LAYER_SOLID
	)
	R29BuildingKit.add_furniture_box(
		b, _mats, rname + "_BoxB", local_base + by * Vector3(box_x, 2.13, 0.0),
		Vector3(box_w, 0.48, minf(0.54, depth_m - 0.18)), "harbor_wood_pier", 1.4, Color.WHITE, yaw_deg, true, LAYER_SOLID
	)
	_record_audit_local(b, rname.to_lower(), "furniture", local_base, Vector3(width_m, height_m, depth_m))


func _build_exterior_seaside_waterwheel(b: Dictionary) -> void:
	var ext_root := b["exterior_root"] as Node3D
	var ground_local_y := -R29BuildingKit.FLOOR_PLINTH_Y
	var ground_world_y := float((b["ground_center_world"] as Vector3).y)
	var wheel_ctr := Vector3(6.48, 1.82, 1.85)

	# Stationary catch-basin trough on quay deck (strictly disjoint floor/side/end walls, 100% solid collided)
	var basin_floor_h := 0.22
	_mats.add_solid_prop_box(
		ext_root, "WaterwheelBasinFloor",
		Vector3(wheel_ctr.x, ground_local_y + basin_floor_h * 0.5 - 0.06, wheel_ctr.z),
		Vector3(0.92, basin_floor_h, 3.64), Vector3.ZERO, "water_stone_moss", 2.6, Color.WHITE, LAYER_SOLID, true
	)
	_add_solid_box_col(b, "WaterwheelBasinFloor_Col", Vector3(wheel_ctr.x, ground_local_y + basin_floor_h * 0.5 - 0.06, wheel_ctr.z), Vector3(0.92, basin_floor_h, 3.64))

	for sgn_xv in [-1.0, 1.0]:
		var sgn_x: float = float(sgn_xv)
		var wx: float = wheel_ctr.x + sgn_x * 0.53
		_mats.add_solid_prop_box(
			ext_root, "WaterwheelBasinWall_%d" % int(sgn_x),
			Vector3(wx, ground_local_y + 0.17, wheel_ctr.z),
			Vector3(0.14, 0.42, 3.64), Vector3.ZERO, "water_stone_moss", 2.4, Color.WHITE, LAYER_SOLID, true
		)
		_add_solid_box_col(b, "WaterwheelBasinWallCol_%d" % int(sgn_x), Vector3(wx, ground_local_y + 0.17, wheel_ctr.z), Vector3(0.14, 0.42, 3.64))

	for sgn_zv in [-1.0, 1.0]:
		var sgn_z: float = float(sgn_zv)
		var wz: float = wheel_ctr.z + sgn_z * 1.90
		_mats.add_solid_prop_box(
			ext_root, "WaterwheelBasinEnd_%d" % int(sgn_z),
			Vector3(wheel_ctr.x, ground_local_y + 0.14, wz),
			Vector3(1.20, 0.44, 0.16), Vector3.ZERO, "water_stone_moss", 2.0, Color.WHITE, LAYER_SOLID, true
		)
		_add_solid_box_col(b, "WaterwheelBasinEndCol_%d" % int(sgn_z), Vector3(wheel_ctr.x, ground_local_y + 0.14, wz), Vector3(1.20, 0.44, 0.16))

	# Animated emerald water inside catch-basin (strictly marked WaterDisc so excluded from Z-fight/solid checks)
	var basin_water := MeshInstance3D.new()
	basin_water.name = "WaterwheelBasinWaterDisc"
	var w_plane := PlaneMesh.new()
	w_plane.size = Vector2(0.84, 3.56)
	basin_water.mesh = w_plane
	var w_mat := _mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 18.0, 0.08, 0.92)
	_water_mats.append(w_mat)
	basin_water.material_override = w_mat
	basin_water.position = Vector3(wheel_ctr.x, ground_local_y + 0.22, wheel_ctr.z)
	basin_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ext_root.add_child(basin_water)
	_mats.mark_no_batch(basin_water)

	# Elevated timber raceway flume trough pouring water onto top paddles + 2 solid support posts (base +0.08 = 0.04m clear above WaterwheelBasinFloor top +0.04, submerged under water +0.10, top 3.61 flush to flume bed)
	for sgn_pv in [-1.0, 1.0]:
		var sgn_p: float = float(sgn_pv)
		var pz: float = wheel_ctr.z + sgn_p * 1.65
		var post_bot: float = 0.08
		var post_top: float = 3.61
		var p_h: float = post_top - post_bot
		var post_cy: float = (post_bot + post_top) * 0.5
		_mats.add_solid_prop_box(
			ext_root, "RacewayPost_%d" % int(sgn_p),
			Vector3(wheel_ctr.x, post_cy, pz),
			Vector3(0.22, p_h, 0.22), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true
		)
		_add_solid_box_col(b, "RacewayPostCol_%d" % int(sgn_p), Vector3(wheel_ctr.x, post_cy, pz), Vector3(0.22, p_h, 0.22))

	_mats.add_solid_prop_box(
		ext_root, "RacewayFlumeBed",
		Vector3(wheel_ctr.x, 3.68, wheel_ctr.z),
		Vector3(0.62, 0.14, 3.72), Vector3.ZERO, "harbor_wood_pier", 2.2, Color.WHITE, LAYER_SOLID, true
	)
	for sgn_wv2 in [-1.0, 1.0]:
		var sgn_w: float = float(sgn_wv2)
		_mats.add_solid_prop_box(
			ext_root, "RacewayFlumeSide_%d" % int(sgn_w),
			Vector3(wheel_ctr.x + sgn_w * 0.27, 3.85, wheel_ctr.z),
			Vector3(0.08, 0.20, 3.72), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true
		)

	var flume_water := MeshInstance3D.new()
	flume_water.name = "WaterwheelFlumeWaterDisc"
	var fw_plane := PlaneMesh.new()
	fw_plane.size = Vector2(0.44, 3.55)
	flume_water.mesh = fw_plane
	flume_water.material_override = w_mat
	flume_water.position = Vector3(wheel_ctr.x, 3.79, wheel_ctr.z)
	flume_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ext_root.add_child(flume_water)
	_mats.mark_no_batch(flume_water)

	# Heavy oak axle emerging from right (+X) wall
	var axle := _mats.add_solid_cylinder(
		ext_root, "WaterwheelAxle",
		Vector3(5.92, wheel_ctr.y, wheel_ctr.z),
		0.18, 1.04, "timber_beam_dark", 10, 1.6, Color.WHITE, LAYER_SOLID, true
	)
	axle.rotation_degrees.z = -90.0
	_add_solid_cyl_col(b, "WaterwheelAxle_Col", Vector3(6.44, wheel_ctr.y, wheel_ctr.z), 0.20, 1.04, Vector3(0.0, 0.0, -90.0))

	# Stationary solid disc collider covering the rotating 12-paddle wheel so player never walks through blades
	_add_solid_cyl_col(b, "WaterwheelRotor_Col", wheel_ctr, 1.78, 0.72, Vector3(0.0, 0.0, -90.0))

	# Rotating 12-paddle oak waterwheel pivot
	_waterwheel_pivot = Node3D.new()
	_waterwheel_pivot.name = "HarborWaterwheel12Paddle"
	_waterwheel_pivot.position = wheel_ctr
	ext_root.add_child(_waterwheel_pivot)
	_mats.mark_no_batch(_waterwheel_pivot)

	var hub_mi := _mats.add_cylinder_pillar(
		_waterwheel_pivot, "WaterwheelHub", Vector3(-0.24, 0.0, 0.0),
		0.36, 0.48, "wood_oak_furniture", 10, 1.5, Color.WHITE, false, LAYER_SOLID, false
	)
	hub_mi.rotation_degrees.z = -90.0

	var n_paddles := 12
	var rim_r := 1.36
	var blade_r := 1.56
	for bi in range(n_paddles):
		var a := float(bi) * TAU / float(n_paddles)
		var cy := cos(a)
		var cz := sin(a)

		var rim_mi := MeshInstance3D.new()
		rim_mi.name = "WaterwheelBladeRim_%d" % bi
		rim_mi.mesh = _mats.make_box_mesh(Vector3(0.48, 0.16, 0.65), "timber_beam_dark", 1.8, Color.WHITE)
		rim_mi.position = Vector3(0.0, cy * rim_r, cz * rim_r)
		rim_mi.rotation.x = -a
		rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_waterwheel_pivot.add_child(rim_mi)

		var blade_mi := MeshInstance3D.new()
		blade_mi.name = "WaterwheelBlade_%d" % bi
		blade_mi.mesh = _mats.make_box_mesh(Vector3(0.58, 0.42, 0.10), "harbor_wood_pier", 1.6, Color.WHITE)
		blade_mi.position = Vector3(0.0, cy * blade_r, cz * blade_r)
		blade_mi.rotation.x = -a + deg_to_rad(18.0)
		blade_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_waterwheel_pivot.add_child(blade_mi)

		if bi % 2 == 0:
			var spoke_mi := MeshInstance3D.new()
			spoke_mi.name = "WaterwheelBladeSpoke_%d" % bi
			spoke_mi.mesh = _mats.make_box_mesh(Vector3(0.14, 0.90, 0.14), "timber_beam_dark", 1.5, Color.WHITE)
			spoke_mi.position = Vector3(0.0, cy * 0.81, cz * 0.81)
			spoke_mi.rotation.x = -a
			spoke_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_waterwheel_pivot.add_child(spoke_mi)

	_mats.consolidate_rigid_group(_waterwheel_pivot)
	_record_audit_local(b, "landmark_harbor_waterwheel", "landmark", Vector3(wheel_ctr.x, ground_local_y, wheel_ctr.z), Vector3(1.20, 3.80, 3.80), ground_world_y)
