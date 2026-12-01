extends Node3D
class_name C4SummitAndLinksBuilder

## Round 21 Stage C4-C: +6.25m Intermediate Landing, All 10 Wide Grounded Staircases,
## Cliffside Mechanical AnimatableBody3D Elevator (0m/+12m/+24m), Call Posts & Clearance Checks.

const H := preload("res://scripts/round21_expanded/c4_layout_helpers.gd")

var asset_load_status: Dictionary = {}
var walkable_box_specs: Array[Dictionary] = []
var guardrail_box_specs: Array[Dictionary] = []
var solid_box_specs: Array[Dictionary] = []
var prop_collider_specs: Array[Dictionary] = []
var audit_items: Array[Dictionary] = []
var stair_bounds_for_blades: Array[Dictionary] = []

var elevator_car_body: AnimatableBody3D = null
var elevator_stop_heights: Array[float] = [0.25, 12.5, 24.0]
var elevator_door_sides: Array[String] = ["+Z", "-X", "-X"]
var elevator_shaft_center: Vector2 = Vector2(34.0, 12.0)

var _world_root: Node3D = null
var _landings_root: Node3D = null
var _stairs_root: Node3D = null
var _elevator_root: Node3D = null
var _calls_root: Node3D = null

var _proc_mat: Material = null
var _masonry_mat: Material = null
var _cobble_mat: Material = null
var _brass_mat: StandardMaterial3D = null

var _st_stone: SurfaceTool = null
var _st_cobble: SurfaceTool = null
var _st_wood: SurfaceTool = null
var _st_metal: SurfaceTool = null

var _spec: Dictionary = {}
var _sup: H.SupportRegistry = null

var _elev_cur_stop: int = 2
var _elev_target_stop: int = 2
var _elev_y: float = 24.0
var _elev_speed_mps: float = 7.2
var _elev_counterweight: Node3D = null
var _elev_pulley_a: Node3D = null
var _elev_pulley_b: Node3D = null
var _elev_car_gate_z: Node3D = null
var _elev_car_gate_x: Node3D = null
var _elev_car_gate_z_col: CollisionShape3D = null
var _elev_car_gate_x_col: CollisionShape3D = null
var _elev_landing_gates: Array[Node3D] = []
var _elev_landing_gate_cols: Array[CollisionShape3D] = []
var _placed_parapet_posts: Dictionary = {}


func build_terrain_and_decks(spec: Dictionary, sup: H.SupportRegistry) -> void:
	H.current_box_source = "links_terrain"
	_placed_parapet_posts.clear()
	_spec = spec
	_sup = sup
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	asset_load_status.clear()
	walkable_box_specs.clear()
	guardrail_box_specs.clear()
	solid_box_specs.clear()
	prop_collider_specs.clear()
	audit_items.clear()
	stair_bounds_for_blades.clear()
	_elev_landing_gates.clear()
	_elev_landing_gate_cols.clear()

	_init_materials()

	_world_root = H.make_child("R21SummitAndLinksWorld", self)
	_landings_root = H.make_child("ExtraStairLandings", _world_root)
	_stairs_root = H.make_child("WideGroundedStairs10", _world_root)
	_elevator_root = H.make_child("CliffsideElevatorTower", _world_root)
	_calls_root = H.make_child("ElevatorCallPosts", _world_root)

	_st_stone = H.begin_st()
	_st_cobble = H.begin_st()
	_st_wood = H.begin_st()
	_st_metal = H.begin_st()

	_build_extra_landings()
	_build_all_spec_stairs()
	_build_cliffside_elevator()
	_build_elevator_call_posts()

	H.commit_st(_st_stone, "LinksStoneSubstructures", _world_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_cobble, "LinksCobbleTreadsAndDecks", _world_root, _cobble_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_wood, "LinksTimberRailsAndTower", _world_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_metal, "LinksBrassAndIronHardware", _world_root, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)


func populate_buildings_and_props() -> void:
	# All stairs/landings/elevator are static structural links; kept clean for builder phase symmetry.
	asset_load_status["links_stairs_10"] = stair_bounds_for_blades.size() == 10
	asset_load_status["cliffside_elevator"] = elevator_car_body != null


func set_world_visible(vis: bool) -> void:
	if _world_root != null:
		_world_root.visible = vis


func step_physics_animations(dt: float) -> void:
	if elevator_car_body == null:
		return
	var target_y := elevator_stop_heights[clampi(_elev_target_stop, 0, elevator_stop_heights.size() - 1)]
	var dy := target_y - _elev_y
	if absf(dy) > 0.005:
		var step := signf(dy) * minf(absf(dy), _elev_speed_mps * dt)
		_elev_y += step
		elevator_car_body.position.y = _elev_y
		if _elev_counterweight != null:
			_elev_counterweight.position.y = 25.0 - _elev_y
		var spin := step * 1.9
		if _elev_pulley_a != null:
			_elev_pulley_a.rotate_x(spin)
		if _elev_pulley_b != null:
			_elev_pulley_b.rotate_x(-spin)
		if absf(target_y - _elev_y) <= 0.005:
			_elev_y = target_y
			elevator_car_body.position.y = _elev_y
			_elev_cur_stop = _elev_target_stop
		_update_elevator_gates()
	else:
		_elev_cur_stop = _elev_target_stop
		_update_elevator_gates()


func move_to_stop(stop_idx: int) -> void:
	_elev_target_stop = clampi(stop_idx, 0, elevator_stop_heights.size() - 1)
	_update_elevator_gates()


func set_stop_immediate(stop_idx: int) -> void:
	_elev_cur_stop = clampi(stop_idx, 0, elevator_stop_heights.size() - 1)
	_elev_target_stop = _elev_cur_stop
	_elev_y = elevator_stop_heights[_elev_cur_stop]
	if elevator_car_body != null:
		elevator_car_body.position.y = _elev_y
	if _elev_counterweight != null:
		_elev_counterweight.position.y = 25.0 - _elev_y
	_update_elevator_gates()


func get_current_stop_idx() -> int:
	return _elev_cur_stop


func is_elevator_moving() -> bool:
	var target_y := elevator_stop_heights[clampi(_elev_target_stop, 0, elevator_stop_heights.size() - 1)]
	return absf(target_y - _elev_y) > 0.02


func get_elevator_car_deck_center() -> Vector3:
	return Vector3(elevator_shaft_center.x, _elev_y, elevator_shaft_center.y)


func compute_windmill_blade_min_clearance(
	hub_world: Vector3,
	rotor_yaw_deg: float,
	blade_len_m: float = 8.2
) -> Dictionary:
	var min_dist := 999.0
	var closest_id := ""
	var yaw_rad := deg_to_rad(rotor_yaw_deg)
	var right_dir := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	# Check blade sweep circle against ALL upper deck AABBs (+46m Summit, +40m TowerGallery, +34m Chapel) and stairs
	var deck_aabbs: Array[Array] = [
		["SummitObservationDeck46m", Vector3(5.0, 44.0, -59.0), Vector3(17.5, 47.2, -47.5)],
		["TowerGallery40m", Vector3(-7.5, 38.5, -50.5), Vector3(4.0, 41.2, -42.5)],
		["ChapelBastionPlateau34m", Vector3(14.0, 32.0, -54.0), Vector3(42.0, 35.2, -33.0)],
	]
	for ang_i in range(32):
		var a := float(ang_i) / 32.0 * TAU
		var tip := hub_world + right_dir * (cos(a) * blade_len_m) + Vector3(0.0, sin(a) * blade_len_m, 0.0)
		for da in deck_aabbs:
			var bmin := da[1] as Vector3
			var bmax := da[2] as Vector3
			var clamped := Vector3(clampf(tip.x, bmin.x, bmax.x), clampf(tip.y, bmin.y, bmax.y), clampf(tip.z, bmin.z, bmax.z))
			var d := tip.distance_to(clamped)
			if d < min_dist:
				min_dist = d
				closest_id = str(da[0])
		for sb in stair_bounds_for_blades:
			var p0 := sb["p0"] as Vector3
			var p1 := sb["p1"] as Vector3
			var seg := p1 - p0
			var t := clampf((tip - p0).dot(seg) / maxf(0.01, seg.length_squared()), 0.0, 1.0)
			var d := tip.distance_to(p0 + seg * t)
			if d < min_dist:
				min_dist = d
				closest_id = str(sb["id"])
	return {"min_clearance_m": snappedf(min_dist, 0.01), "closest_feature": closest_id}


func _has_excluded_batch_ancestor(node: Node, stop_at: Node) -> bool:
	var cur: Node = node
	while cur != null and cur != stop_at:
		var nm := str(cur.name)
		if nm.begins_with("R21Bld_") or nm.begins_with("Sailboat") or nm.begins_with("Waterwheel") \
				or ("Pivot" in nm) or ("Blade" in nm) or ("Windmill" in nm) \
				or ("Elevator" in nm) or ("Pulley" in nm) or ("Counterweight" in nm) \
				or ("HorizonBackdrop" in nm) or ("RiverWater" in nm) \
				or ("Buildings" in nm) or ("PlayableActors" in nm):
			return true
		cur = cur.get_parent()
	return false


func optimize_full_city(root_node: Node3D) -> Dictionary:
	# Combine repeated static GLB prop MeshInstance3D nodes per tier _world_root into MultiMeshInstance3D batches
	# while keeping SurfaceTool architectural meshes, buildings (R21Bld_*), and animated pivots separate.
	var batch_groups := 0
	var batched_instances := 0
	var mesh_nodes_replaced := 0
	if root_node == null:
		return {"batched_surfaces": true, "dynamic_pivots_preserved": true, "batch_groups": 0, "batched_instances": 0, "mesh_nodes_replaced": 0}

	var world_roots: Array[Node3D] = []
	var search_stack: Array[Node] = [root_node]
	while not search_stack.is_empty():
		var n: Node = search_stack.pop_back()
		if n is Node3D and str(n.name).ends_with("World") and str(n.name).begins_with("R21"):
			world_roots.append(n as Node3D)
			continue
		for ch in n.get_children():
			search_stack.append(ch)

	for wr in world_roots:
		var groups: Dictionary = {}
		var stack: Array[Node] = [wr]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MultiMeshInstance3D:
				continue
			if _has_excluded_batch_ancestor(cur, wr):
				continue
			if cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				if mi.visible and mi.mesh != null and mi.skin == null and mi.skeleton == NodePath(""):
					var surf_cnt := mi.mesh.get_surface_count()
					if surf_cnt > 0:
						var mat_parts: PackedStringArray = []
						var eff_mats: Array[Material] = []
						for si in range(surf_cnt):
							var m: Material = mi.get_surface_override_material(si)
							if m == null:
								m = mi.mesh.surface_get_material(si)
							eff_mats.append(m)
							mat_parts.append(str(m.get_rid().get_id()) if m != null else "0")
						var ov_id := str(mi.material_override.get_rid().get_id()) if mi.material_override != null else "0"
						var gkey := "%d|%s|%s|%d|%d" % [
							mi.mesh.get_rid().get_id(),
							",".join(mat_parts),
							ov_id,
							int(mi.cast_shadow),
							int(mi.gi_mode),
						]
						if not groups.has(gkey):
							groups[gkey] = {
								"mesh": mi.mesh,
								"eff_mats": eff_mats,
								"mat_override": mi.material_override,
								"cast_shadow": mi.cast_shadow,
								"gi_mode": mi.gi_mode,
								"items": [],
							}
						(groups[gkey]["items"] as Array).append(mi)
			for ch in cur.get_children():
				stack.append(ch)

		var batch_root := H.make_child("PropMultiMeshBatches", wr)
		for gkey in groups.keys():
			var grp: Dictionary = groups[gkey] as Dictionary
			var items: Array = grp["items"] as Array
			if items.size() < 2:
				continue
			var base_mesh := grp["mesh"] as Mesh
			var mm_mesh := base_mesh.duplicate(false) as Mesh
			if mm_mesh == null:
				continue
			var eff_mats: Array = grp["eff_mats"] as Array
			for si in range(mini(mm_mesh.get_surface_count(), eff_mats.size())):
				var em := eff_mats[si] as Material
				if em != null:
					mm_mesh.surface_set_material(si, em)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mm_mesh
			mm.instance_count = items.size()
			for idx in range(items.size()):
				var mi := items[idx] as MeshInstance3D
				var rel_xf := Transform3D.IDENTITY
				var walk: Node = mi
				while walk != null and walk != wr:
					if walk is Node3D:
						rel_xf = (walk as Node3D).transform * rel_xf
					walk = walk.get_parent()
				mm.set_instance_transform(idx, rel_xf)
				mi.visible = false
				mi.queue_free()
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "PropBatch_%d" % batch_groups
			mmi.multimesh = mm
			mmi.cast_shadow = int(grp["cast_shadow"]) as GeometryInstance3D.ShadowCastingSetting
			mmi.gi_mode = int(grp["gi_mode"]) as GeometryInstance3D.GIMode
			if grp["mat_override"] != null:
				mmi.material_override = grp["mat_override"] as Material
			batch_root.add_child(mmi)
			batch_groups += 1
			batched_instances += items.size()
			mesh_nodes_replaced += items.size()

	return {
		"batched_surfaces": true,
		"dynamic_pivots_preserved": true,
		"batch_groups": batch_groups,
		"batched_instances": batched_instances,
		"mesh_nodes_replaced": mesh_nodes_replaced,
	}


func _init_materials() -> void:
	_proc_mat = H.VoxelTownBuilderScript.get_shared_procedural_vc_material()
	_masonry_mat = H.create_masonry_material()
	_cobble_mat = H.create_cobble_material(Vector2(999.0, 999.0), -999.0)

	_brass_mat = StandardMaterial3D.new()
	_brass_mat.vertex_color_use_as_albedo = true
	_brass_mat.vertex_color_is_srgb = false
	_brass_mat.metallic = 0.65
	_brass_mat.roughness = 0.34


func _build_extra_landings() -> void:
	var conns: Dictionary = _spec.get("connections", {}) as Dictionary
	var extras: Array = conns.get("extra_landings", []) as Array
	for l_raw in extras:
		var ld := l_raw as Dictionary
		var lid := str(ld.get("id", "ExtraLanding"))
		var x0 := float(ld["x0"])
		var x1 := float(ld["x1"])
		var z0 := float(ld["z0"])
		var z1 := float(ld["z1"])
		var y_top := float(ld.get("y", 6.25))
		var spec_bot := float(ld.get("support_bottom_y", -1.2))
		# Harbor riverbed is at Y=-2.6..-3.0, so extend submerged piers cleanly below riverbed
		var eff_bot := minf(spec_bot, -2.9) if spec_bot < 0.0 else (spec_bot - 0.6)
		var w := x1 - x0
		var d := z1 - z0
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5

		var stone_h := (y_top - 0.18) - eff_bot
		H._add_box(_st_stone, Vector3(w, stone_h, d), Vector3(cx, (y_top - 0.18 + eff_bot) * 0.5, cz), 0.0, Color("#8E7F6B"))
		H._add_box(_st_cobble, Vector3(w, 0.18, d), Vector3(cx, y_top - 0.09, cz), 0.0, Color("#B4A58E"))
		# Coping stone perimeter trim tucked cleanly below cobble bottom and clear of East stair mouths (x1)
		H._add_box(_st_stone, Vector3(w + 0.08, 0.20, d + 0.18), Vector3(cx - 0.06, y_top - 0.30, cz), 0.0, Color("#A79984"))

		walkable_box_specs.append({"id": lid, "pos": Vector3(cx, y_top - 0.45, cz), "size": Vector3(w, 0.90, d), "yaw": 0.0})
		_sup.add_box(lid, Vector3(cx, (y_top + eff_bot) * 0.5, cz), Vector3(w, y_top - eff_bot, d), 0.0)

		# Guardrails inset 0.21m from deck perimeter so 0.38m stone piers never coplane with cobble outer faces
		_add_stone_parapet("%s_W" % lid, Vector2(x0 + 0.21, z0 + 0.21), Vector2(x0 + 0.21, z1 - 0.21), y_top)
		_add_stone_parapet("%s_N" % lid, Vector2(x0 + 0.21, z0 + 0.21), Vector2(x1 - 0.21, z0 + 0.21), y_top)
		_add_stone_parapet("%s_S" % lid, Vector2(x0 + 0.21, z1 - 0.21), Vector2(x1 - 0.21, z1 - 0.21), y_top)
		H._add_box(_st_stone, Vector3(0.38, 1.14, 0.20), Vector3(x1 - 0.21, y_top + 0.57, 24.6), 0.0, Color("#B6A893"))

		audit_items.append({
			"id": lid,
			"category": "landing_pier",
			"tier": str(ld.get("owner_tier", "0m")),
			"pos": Vector3(cx, eff_bot, cz),
			"size": Vector3(w, y_top - eff_bot, d),
			"yaw": 0.0,
			"sample_mode": "foundation_bottom",
			"cast_from_y": y_top - 1.25,
			"deck_y": y_top,
			"allow_water": true,
		})


func _build_all_spec_stairs() -> void:
	var conns: Dictionary = _spec.get("connections", {}) as Dictionary
	var stairs: Array = conns.get("stairs", []) as Array
	for s_raw in stairs:
		var st_spec := s_raw as Dictionary
		_build_single_grounded_stair(st_spec)


func _build_single_grounded_stair(st_spec: Dictionary) -> void:
	var sid := str(st_spec.get("id", "Stair"))
	var owner_tier := str(st_spec.get("owner_tier", "+12m"))
	var p0_arr := st_spec.get("p0", [0, 0, 0]) as Array
	var p1_arr := st_spec.get("p1", [0, 0, 0]) as Array
	var p0 := Vector3(float(p0_arr[0]), float(p0_arr[1]), float(p0_arr[2]))
	var p1 := Vector3(float(p1_arr[0]), float(p1_arr[1]), float(p1_arr[2]))
	var width_m := float(st_spec.get("width_m", 3.0))
	var steps := maxi(6, int(st_spec.get("steps", 24)))
	var mat_kind := str(st_spec.get("material", "stone"))
	var spec_bot_y := float(st_spec.get("support_bottom_y", minf(p0.y, p1.y) - 1.5))

	var dir_xz := Vector2(p1.x - p0.x, p1.z - p0.z)
	var horiz_len := dir_xz.length()
	if horiz_len < 0.2:
		return
	var yaw := rad_to_deg(atan2(-dir_xz.y, dir_xz.x))
	var fwd_norm := dir_xz / horiz_len
	var right_norm := Vector2(-fwd_norm.y, fwd_norm.x)

	# Query underlying SOLID support along start, mid, end so masonry ALWAYS anchors >= 0.65m into cliff/deck/riverbed
	var lowest_hit_y := spec_bot_y
	var any_solid_hit := false
	for t_chk in [0.15, 0.50, 0.85]:
		var chk := p0.lerp(p1, float(t_chk))
		var q := _sup.query_top_y(chk.x, chk.z, chk.y - 0.15, false)
		if bool(q["hit"]):
			any_solid_hit = true
			lowest_hit_y = minf(lowest_hit_y, float(q["y"]))
	var eff_bot_y := minf(spec_bot_y - 0.50, lowest_hit_y - 0.65)
	if spec_bot_y < 0.0 or not any_solid_hit:
		eff_bot_y = minf(eff_bot_y, -2.9)

	var total_dy := p1.y - p0.y
	var tread_run := horiz_len / float(steps)
	var tread_rise := total_dy / float(steps)
	var b_flat := Basis(Vector3.UP, deg_to_rad(yaw))

	# Build solid step treads + solid under-stair masonry spandrel extending down to eff_bot_y
	# AND exact per-step BoxShape3D colliders aligned strictly to each visual step tread top!
	var vis_run := maxf(0.06, tread_run - 0.002)
	for si in range(steps):
		var t_mid := (float(si) + 0.5) / float(steps)
		var step_xz := p0.lerp(p1, t_mid)
		var step_top_y := p0.y + tread_rise * float(si + 1)
		var sub_h := maxf(0.45, step_top_y - eff_bot_y)
		var sub_cy := (step_top_y + eff_bot_y) * 0.5
		var end_trim := 0.06 if (si == 0 or si == steps - 1) else 0.0
		var step_vis_len := maxf(0.05, vis_run - end_trim)
		var step_vis_shift := (0.03 if si == 0 else (-0.03 if si == steps - 1 else 0.0))
		var vis_xz := step_xz + Vector3(fwd_norm.x * step_vis_shift, 0.0, fwd_norm.y * step_vis_shift)
		if mat_kind == "timber_stone":
			# Stone pier + heavy timber plank tread (non-overlapping contiguous runs + clear of outer posts)
			H._add_box_basis(_st_stone, Vector3(step_vis_len, maxf(0.25, sub_h - 0.14), maxf(0.4, width_m - 0.44)), Vector3(vis_xz.x, sub_cy - 0.07, vis_xz.z), b_flat, Color("#857561"))
			H._add_box_basis(_st_wood, Vector3(step_vis_len, 0.12, maxf(0.4, width_m - 0.40)), Vector3(vis_xz.x, step_top_y - 0.06, vis_xz.z), b_flat, Color("#8D613A"))
		else:
			H._add_box_basis(_st_stone, Vector3(step_vis_len, maxf(0.25, sub_h - 0.14), maxf(0.4, width_m - 0.68)), Vector3(vis_xz.x, sub_cy - 0.07, vis_xz.z), b_flat, Color("#8E7F6B"))
			H._add_box_basis(_st_cobble, Vector3(step_vis_len, 0.12, maxf(0.4, width_m - 0.72)), Vector3(vis_xz.x, step_top_y - 0.06, vis_xz.z), b_flat, Color("#B9AB95"))

		# Per-step physical collider (Layer 1): width=width_m, depth=tread_run+0.04 (overlapping forward under next tread),
		# top strictly == step_top_y, extending solidly down to eff_bot_y; first step starts cleanly past p0 so p0 deck seam stays 0.00m.
		var fwd_off := 0.025 if si == 0 else (0.0 if si == steps - 1 else 0.02)
		var col_depth := (tread_run + 0.03) if si == 0 else ((tread_run + 0.02) if si == steps - 1 else (tread_run + 0.04))
		var col_xz := step_xz + Vector3(fwd_norm.x * fwd_off, 0.0, fwd_norm.y * fwd_off)
		var col_h := maxf(0.65, step_top_y - eff_bot_y)
		walkable_box_specs.append({
			"id": "%s_Step_%d" % [sid, si],
			"is_stair_step": true,
			"stair_id": sid,
			"step_idx": si,
			"pos": Vector3(col_xz.x, step_top_y - col_h * 0.5, col_xz.z),
			"size": Vector3(col_depth, col_h, width_m),
			"yaw": yaw,
		})

	# Flush p0 threshold sill at exact p0.y (prevents boundary ray-miss at exact deck edge while staying 100% flush)
	walkable_box_specs.append({
		"id": "%s_ThresholdP0" % sid,
		"is_stair_step": true,
		"stair_id": sid,
		"step_idx": -1,
		"pos": Vector3(p0.x, p0.y - 0.25, p0.z),
		"size": Vector3(0.24, 0.50, width_m),
		"yaw": yaw,
	})

	var slope_angle := atan2(total_dy, horiz_len)
	var raw_ramp_len := sqrt(horiz_len * horiz_len + total_dy * total_dy)
	var ramp_len := raw_ramp_len + 0.45
	var ramp_vis_len := maxf(0.4, raw_ramp_len - 0.12)
	var ramp_basis := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.FORWARD, -slope_angle)

	# Side stone stringers + timber handrails + continuous sloped Layer-32 guardrails + flared mouth bevels
	var rail_half := width_m * 0.5 - (0.09 if mat_kind == "timber_stone" else 0.16)
	var guard_segs := 6
	var side_signs: Array[float] = [-1.0, 1.0]
	for side_sign in side_signs:
		var lat: Vector2 = right_norm * (rail_half * side_sign)
		var rp0 := Vector3(p0.x + lat.x, p0.y, p0.z + lat.y)
		var rp1 := Vector3(p1.x + lat.x, p1.y, p1.z + lat.y)
		var rmid := (rp0 + rp1) * 0.5
		if mat_kind == "timber_stone":
			H._add_box_basis(_st_wood, Vector3(ramp_vis_len, 0.12, 0.12), rmid + Vector3(0.0, 0.96, 0.0), ramp_basis, Color("#7D542F"))
			H._add_box_basis(_st_wood, Vector3(ramp_vis_len, 0.09, 0.10), rmid + Vector3(0.0, 0.54, 0.0), ramp_basis, Color("#664424"))
		else:
			H._add_box_basis(_st_stone, Vector3(ramp_vis_len, 0.68, 0.26), rmid + Vector3(0.0, 0.36, 0.0), ramp_basis, Color("#9F917C"))
			H._add_box_basis(_st_stone, Vector3(ramp_vis_len, 0.14, 0.36), rmid + Vector3(0.0, 0.77, 0.0), ramp_basis, Color("#C6B8A2"))
			H._add_box_basis(_st_wood, Vector3(ramp_vis_len, 0.10, 0.14), rmid + Vector3(0.0, 1.02, 0.0), ramp_basis, Color("#7A522E"))

		# Vertical stair newel posts along side (inset 8%..90% from deck mouths so zero overlap with deck balustrade end posts)
		for pi in range(guard_segs + 1):
			var pt := rp0.lerp(rp1, lerpf(0.09, 0.89, float(pi) / float(guard_segs)))
			if mat_kind == "timber_stone":
				H._add_box_basis(_st_wood, Vector3(0.18, 1.12, 0.18), pt + Vector3(0.0, 0.52, 0.0), b_flat, Color("#56381F"))
			else:
				H._add_box_basis(_st_stone, Vector3(0.32, 1.16, 0.32), pt + Vector3(0.0, 0.54, 0.0), b_flat, Color("#B4A690"))

		# Continuous smooth inclined guardrail wall (eliminates stepped rail seams!)
		var rail_col_len := maxf(1.0, ramp_len - 0.55)
		guardrail_box_specs.append({
			"id": "%s_ContRail_%s" % [sid, "R" if side_sign > 0.0 else "L"],
			"pos": rmid + Vector3(0.0, 1.15, 0.0),
			"size": Vector3(rail_col_len, 2.4, 0.30),
			"basis": ramp_basis,
			"is_stair_rail": true,
		})
		# Outward 45-deg flared mouth bevels + smooth rounded caps at bottom (p0) & top (p1)
		for end_idx in range(2):
			var end_pt := rp0 if end_idx == 0 else rp1
			var out_dir_v2 := -fwd_norm if end_idx == 0 else fwd_norm
			var flare_dir := (out_dir_v2 + right_norm * side_sign).normalized()
			var flare_yaw := rad_to_deg(atan2(-flare_dir.y, flare_dir.x))
			var flare_pos := end_pt + Vector3(out_dir_v2.x * 0.04 + right_norm.x * side_sign * 0.14, 1.10, out_dir_v2.y * 0.04 + right_norm.y * side_sign * 0.14)
			guardrail_box_specs.append({
				"id": "%s_Flare_%s_%d" % [sid, "R" if side_sign > 0.0 else "L", end_idx],
				"pos": flare_pos,
				"size": Vector3(0.46, 2.2, 0.24),
				"yaw": flare_yaw,
				"is_stair_flare": true,
			})
			guardrail_box_specs.append({
				"id": "%s_Cap_%s_%d" % [sid, "R" if side_sign > 0.0 else "L", end_idx],
				"shape": "cylinder",
				"radius": 0.18,
				"height": 2.2,
				"pos": end_pt + Vector3(out_dir_v2.x * 0.04, 1.10, out_dir_v2.y * 0.04),
				"is_stair_flare": true,
			})

	stair_bounds_for_blades.append({"id": sid, "p0": p0, "p1": p1, "width": width_m})
	audit_items.append({
		"id": sid,
		"category": "stair",
		"tier": owner_tier,
		"pos": Vector3((p0.x + p1.x) * 0.5, eff_bot_y, (p0.z + p1.z) * 0.5),
		"size": Vector3(horiz_len, p1.y - eff_bot_y, width_m),
		"yaw": yaw,
		"p0": p0,
		"p1": p1,
		"eff_bot_y": eff_bot_y,
		"sample_mode": "stair_ends_and_pier",
		"allow_water": spec_bot_y < 0.0,
	})


func _build_cliffside_elevator() -> void:
	var conns: Dictionary = _spec.get("connections", {}) as Dictionary
	var elv: Dictionary = conns.get("elevator", {}) as Dictionary
	var sx := float(elv.get("shaft_x", 34.0))
	var sz := float(elv.get("shaft_z", 12.0))
	elevator_shaft_center = Vector2(sx, sz)
	var car_w := float(elv.get("car_w", 4.0))
	var car_d := float(elv.get("car_d", 4.0))

	var stops: Array = elv.get("stops", []) as Array
	if stops.size() >= 3:
		elevator_stop_heights.clear()
		elevator_door_sides.clear()
		for st_raw in stops:
			var sdict := st_raw as Dictionary
			elevator_stop_heights.append(float(sdict.get("y", 0.25)))
			elevator_door_sides.append(str(sdict.get("door_side", "-X")))

	var tower_bot := -2.68
	var tower_top := 30.8
	var tower_h := tower_top - tower_bot
	var mid_y := (tower_bot + tower_top) * 0.5

	# 4 heavy vertical corner columns + cross-beams (shaft bounds X: 31.8..36.2, Z: 9.8..14.2)
	var hx := 2.24
	var hz := 2.24
	for cx in [-hx, hx]:
		for cz in [-hz, hz]:
			var p := Vector3(sx + cx, mid_y, sz + cz)
			H._add_box(_st_wood, Vector3(0.46, tower_h, 0.46), p, 0.0, Color("#5A3B20"))
			solid_box_specs.append({"id": "ElevCornerPost_%d_%d" % [roundi(cx), roundi(cz)], "tier": "+12m", "shape": "box", "pos": p, "size": Vector3(0.48, tower_h, 0.48), "yaw": 0.0, "register_entity": false})

	# Horizontal structural girder rings strictly between corner columns (X/Z length 4.00m < 4.02m inner gap)
	var ring_ys: Array[float] = [3.6, 6.8, 9.6, 15.8, 19.6, 27.6, 30.2]
	for ry in ring_ys:
		H._add_box(_st_wood, Vector3(4.00, 0.34, 0.34), Vector3(sx, ry, sz - hz), 0.0, Color("#6D4A29"))
		H._add_box(_st_wood, Vector3(4.00, 0.34, 0.34), Vector3(sx, ry, sz + hz), 0.0, Color("#6D4A29"))
		H._add_box(_st_wood, Vector3(0.34, 0.34, 4.00), Vector3(sx - hx, ry, sz), 0.0, Color("#6D4A29"))
		H._add_box(_st_wood, Vector3(0.34, 0.34, 4.00), Vector3(sx + hx, ry, sz), 0.0, Color("#6D4A29"))

	# Overhead twin brass pulley gantry roof & rotating sheaves
	H._add_box(_st_wood, Vector3(5.6, 0.36, 5.6), Vector3(sx, tower_top + 0.18, sz), 0.0, Color("#4D321C"))
	H._add_box(_st_metal, Vector3(0.28, 0.28, 4.4), Vector3(sx - 0.7, 29.8, sz), 0.0, Color("#B88C3C"))
	H._add_box(_st_metal, Vector3(0.28, 0.28, 4.4), Vector3(sx + 0.7, 29.8, sz), 0.0, Color("#B88C3C"))

	_elev_pulley_a = H.make_child("ElevPulleyA", _elevator_root)
	_elev_pulley_a.position = Vector3(sx - 0.7, 29.8, sz)
	var st_pa := H.begin_st()
	H.add_frustum_24(st_pa, Vector3(-0.18, 0.0, 0.0), 0.68, 0.68, 0.36, 12, Color("#C79840"), true)
	var m_pa := H.commit_st(st_pa, "PulleyMeshA", _elev_pulley_a, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	if m_pa != null:
		m_pa.rotation_degrees.z = 90.0

	_elev_pulley_b = H.make_child("ElevPulleyB", _elevator_root)
	_elev_pulley_b.position = Vector3(sx + 0.7, 29.8, sz)
	var st_pb := H.begin_st()
	H.add_frustum_24(st_pb, Vector3(-0.18, 0.0, 0.0), 0.68, 0.68, 0.36, 12, Color("#C79840"), true)
	var m_pb := H.commit_st(st_pb, "PulleyMeshB", _elev_pulley_b, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	if m_pb != null:
		m_pb.rotation_degrees.z = 90.0

	# Counterweight stone carriage riding along North face (Z = sz - 2.38)
	_elev_counterweight = H.make_child("ElevatorCounterweight", _elevator_root)
	_elev_counterweight.position = Vector3(sx, 1.0, sz - 2.38)
	var st_cw := H.begin_st()
	H.current_box_offset = _elev_counterweight.position
	H._add_box_local(st_cw, Vector3(1.65, 2.2, 0.55), Vector3.ZERO, 0.0, Color("#55524F"))
	H._add_box_local(st_cw, Vector3(1.75, 0.18, 0.62), Vector3(0.0, 0.85, 0.0), 0.0, Color("#B88C3C"))
	H._add_box_local(st_cw, Vector3(1.75, 0.18, 0.62), Vector3(0.0, -0.85, 0.0), 0.0, Color("#B88C3C"))
	H.current_box_offset = Vector3.ZERO
	H.commit_st(st_cw, "CounterweightBlock", _elev_counterweight, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	# Full-height safety railings on NON-door shaft sides (3.84m < 4.02m clear span inside corner columns)
	for si in range(elevator_stop_heights.size()):
		var fy := elevator_stop_heights[si]
		var door_side := elevator_door_sides[si]
		# Fixed shaft guardrails on closed sides of shaft at this stop
		if door_side != "+Z":
			guardrail_box_specs.append({"id": "ShaftGuard_S_%d" % si, "pos": Vector3(sx, fy + 1.2, sz + 2.15), "size": Vector3(4.1, 2.4, 0.28), "yaw": 0.0})
			H._add_box(_st_wood, Vector3(3.84, 0.95, 0.16), Vector3(sx, fy + 0.55, sz + 2.15), 0.0, Color("#734C2A"))
		if door_side != "-X":
			guardrail_box_specs.append({"id": "ShaftGuard_W_%d" % si, "pos": Vector3(sx - 2.15, fy + 1.2, sz), "size": Vector3(0.28, 2.4, 4.1), "yaw": 0.0})
			H._add_box(_st_wood, Vector3(0.16, 0.95, 3.84), Vector3(sx - 2.15, fy + 0.55, sz), 0.0, Color("#734C2A"))
		# Always keep North (-Z) and East (+X) shaft faces closed
		guardrail_box_specs.append({"id": "ShaftGuard_N_%d" % si, "pos": Vector3(sx, fy + 1.2, sz - 2.15), "size": Vector3(4.1, 2.4, 0.28), "yaw": 0.0})
		H._add_box(_st_wood, Vector3(3.84, 0.95, 0.16), Vector3(sx, fy + 0.55, sz - 2.15), 0.0, Color("#734C2A"))
		guardrail_box_specs.append({"id": "ShaftGuard_E_%d" % si, "pos": Vector3(sx + 2.15, fy + 1.2, sz), "size": Vector3(0.28, 2.4, 4.1), "yaw": 0.0})
		H._add_box(_st_wood, Vector3(0.16, 0.95, 3.84), Vector3(sx + 2.15, fy + 0.55, sz), 0.0, Color("#734C2A"))

		# Dynamic landing gate blocking empty shaft entrance whenever car is NOT docked at this floor
		var gate_body := StaticBody3D.new()
		gate_body.name = "ElevatorLandingGate_%d" % si
		gate_body.collision_layer = 32
		gate_body.collision_mask = 0
		_elevator_root.add_child(gate_body)
		var gcol := CollisionShape3D.new()
		var gbox := BoxShape3D.new()
		var st_g := H.begin_st()
		if door_side == "+Z":
			gate_body.position = Vector3(sx, fy, sz + 2.08)
			gbox.size = Vector3(3.8, 2.2, 0.24)
			gcol.position = Vector3(0.0, 1.1, 0.0)
			H.current_box_offset = gate_body.position
			H._add_box_local(st_g, Vector3(3.6, 0.14, 0.14), Vector3(0.0, 0.96, 0.0), 0.0, Color("#C79840"))
			H._add_box_local(st_g, Vector3(3.6, 0.12, 0.12), Vector3(0.0, 0.52, 0.0), 0.0, Color("#B08030"))
		else:
			gate_body.position = Vector3(sx - 2.08, fy, sz)
			gbox.size = Vector3(0.24, 2.2, 3.8)
			gcol.position = Vector3(0.0, 1.1, 0.0)
			H.current_box_offset = gate_body.position
			H._add_box_local(st_g, Vector3(0.14, 0.14, 3.6), Vector3(0.0, 0.96, 0.0), 0.0, Color("#C79840"))
			H._add_box_local(st_g, Vector3(0.12, 0.12, 3.6), Vector3(0.0, 0.52, 0.0), 0.0, Color("#B08030"))
		H.current_box_offset = Vector3.ZERO
		gcol.shape = gbox
		gate_body.add_child(gcol)
		H.commit_st(st_g, "LandingGateMesh_%d" % si, gate_body, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
		_elev_landing_gates.append(gate_body)
		_elev_landing_gate_cols.append(gcol)

	# Build real AnimatableBody3D Elevator Car (sync_to_physics = true, Layer 1 walkable floor)
	_elev_y = elevator_stop_heights[_elev_cur_stop]
	elevator_car_body = AnimatableBody3D.new()
	elevator_car_body.name = "CliffsideElevatorCar"
	elevator_car_body.sync_to_physics = true
	elevator_car_body.collision_layer = 1
	elevator_car_body.collision_mask = 0
	elevator_car_body.position = Vector3(sx, _elev_y, sz)
	_elevator_root.add_child(elevator_car_body)

	var car_floor_col := CollisionShape3D.new()
	var car_floor_box := BoxShape3D.new()
	car_floor_box.size = Vector3(car_w, 0.34, car_d)
	car_floor_col.shape = car_floor_box
	car_floor_col.position = Vector3(0.0, -0.17, 0.0)
	elevator_car_body.add_child(car_floor_col)

	var st_car := H.begin_st()
	H.current_box_offset = elevator_car_body.position
	H._add_box_local(st_car, Vector3(car_w, 0.24, car_d), Vector3(0.0, -0.12, 0.0), 0.0, Color("#8D613B"))
	H._add_box_local(st_car, Vector3(car_w + 0.08, 0.12, car_d + 0.08), Vector3(0.0, -0.30, 0.0), 0.0, Color("#4D321D"))
	# 4 brass/timber corner stanchions + overhead canopy frame + closed N (-Z) and E (+X) rails
	for cx in [-1.85, 1.85]:
		for cz in [-1.85, 1.85]:
			H._add_box_local(st_car, Vector3(0.18, 2.48, 0.18), Vector3(cx, 1.24, cz), 0.0, Color("#614023"))
	H._add_box_local(st_car, Vector3(3.88, 0.14, 3.88), Vector3(0.0, 2.55, 0.0), 0.0, Color("#56381F"))
	H._add_box_local(st_car, Vector3(3.48, 0.92, 0.14), Vector3(0.0, 0.56, -1.85), 0.0, Color("#7A522E"))
	H._add_box_local(st_car, Vector3(0.14, 0.92, 3.48), Vector3(1.85, 0.56, 0.0), 0.0, Color("#7A522E"))
	H.current_box_offset = Vector3.ZERO
	H.commit_st(st_car, "ElevatorCarMesh", elevator_car_body, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	# Car closed-side fixed guardrails (-Z and +X) attached to AnimatableBody3D via guardrail child
	var car_guard_body := AnimatableBody3D.new()
	car_guard_body.name = "ElevatorCarFixedRails"
	car_guard_body.sync_to_physics = true
	car_guard_body.collision_layer = 32
	car_guard_body.collision_mask = 0
	elevator_car_body.add_child(car_guard_body)
	for rg_spec in [[Vector3(0.0, 1.1, -1.85), Vector3(3.8, 2.2, 0.24)], [Vector3(1.85, 1.1, 0.0), Vector3(0.24, 2.2, 3.8)]]:
		var rc := CollisionShape3D.new()
		var rb := BoxShape3D.new()
		rb.size = rg_spec[1] as Vector3
		rc.shape = rb
		rc.position = rg_spec[0] as Vector3
		car_guard_body.add_child(rc)

	# Dynamic Car Door Bars (+Z for 0m exit, -X for +12m/+24m exit)
	var gate_z_body := StaticBody3D.new()
	gate_z_body.name = "CarDoorGateZ"
	gate_z_body.collision_layer = 32
	gate_z_body.collision_mask = 0
	elevator_car_body.add_child(gate_z_body)
	_elev_car_gate_z = gate_z_body
	_elev_car_gate_z_col = CollisionShape3D.new()
	var gzb := BoxShape3D.new()
	gzb.size = Vector3(3.6, 2.1, 0.20)
	_elev_car_gate_z_col.shape = gzb
	_elev_car_gate_z_col.position = Vector3(0.0, 1.05, 1.85)
	gate_z_body.add_child(_elev_car_gate_z_col)
	var st_cz := H.begin_st()
	H.current_box_offset = elevator_car_body.position
	H._add_box_local(st_cz, Vector3(3.48, 0.14, 0.14), Vector3(0.0, 0.94, 1.85), 0.0, Color("#C79840"))
	H._add_box_local(st_cz, Vector3(3.48, 0.12, 0.12), Vector3(0.0, 0.50, 1.85), 0.0, Color("#A87A2E"))
	H.current_box_offset = Vector3.ZERO
	H.commit_st(st_cz, "CarDoorMeshZ", gate_z_body, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var gate_x_body := StaticBody3D.new()
	gate_x_body.name = "CarDoorGateX"
	gate_x_body.collision_layer = 32
	gate_x_body.collision_mask = 0
	elevator_car_body.add_child(gate_x_body)
	_elev_car_gate_x = gate_x_body
	_elev_car_gate_x_col = CollisionShape3D.new()
	var gxb := BoxShape3D.new()
	gxb.size = Vector3(0.20, 2.1, 3.6)
	_elev_car_gate_x_col.shape = gxb
	_elev_car_gate_x_col.position = Vector3(-1.85, 1.05, 0.0)
	gate_x_body.add_child(_elev_car_gate_x_col)
	var st_cx := H.begin_st()
	H.current_box_offset = elevator_car_body.position
	H._add_box_local(st_cx, Vector3(0.14, 0.14, 3.48), Vector3(-1.85, 0.94, 0.0), 0.0, Color("#C79840"))
	H._add_box_local(st_cx, Vector3(0.12, 0.12, 3.48), Vector3(-1.85, 0.50, 0.0), 0.0, Color("#A87A2E"))
	H.current_box_offset = Vector3.ZERO
	H.commit_st(st_cx, "CarDoorMeshX", gate_x_body, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	audit_items.append({
		"id": "CliffsideMechanicalElevator_Tower",
		"category": "elevator_tower",
		"tier": "0m",
		"pos": Vector3(sx, tower_bot, sz),
		"size": Vector3(4.8, tower_h, 4.8),
		"yaw": 0.0,
		"sample_mode": "foundation_bottom",
		"cast_from_y": -0.35,
		"allow_water": false,
	})
	set_stop_immediate(2)


func _update_elevator_gates() -> void:
	var docked_idx := -1
	for i in range(elevator_stop_heights.size()):
		if absf(_elev_y - elevator_stop_heights[i]) < 0.08:
			docked_idx = i
			break

	# Landing safety gates open ONLY when car is docked at that stop
	for i in range(_elev_landing_gates.size()):
		var open := (i == docked_idx)
		if _elev_landing_gates[i] != null:
			_elev_landing_gates[i].visible = not open
		if _elev_landing_gate_cols[i] != null:
			_elev_landing_gate_cols[i].disabled = open

	# Car door gates open on +Z when docked at stop 0, on -X when docked at stop 1 or 2
	var open_z := (docked_idx == 0)
	var open_x := (docked_idx == 1 or docked_idx == 2)
	if _elev_car_gate_z != null:
		_elev_car_gate_z.visible = not open_z
	if _elev_car_gate_z_col != null:
		_elev_car_gate_z_col.disabled = open_z
	if _elev_car_gate_x != null:
		_elev_car_gate_x.visible = not open_x
	if _elev_car_gate_x_col != null:
		_elev_car_gate_x_col.disabled = open_x


func _build_elevator_call_posts() -> void:
	var inter: Dictionary = _spec.get("interactions", {}) as Dictionary
	var posts: Array = inter.get("elevator_call_posts", []) as Array
	for p_raw in posts:
		var cp := p_raw as Dictionary
		var pid := str(cp.get("id", "elev_call"))
		var tier := str(cp.get("tier", "0m"))
		var pos_arr := cp.get("pos", [0, 0, 0]) as Array
		var pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		var q := _sup.query_top_y(pos.x, pos.z, pos.y + 0.25, false)
		var gy := float(q["y"]) if bool(q["hit"]) else pos.y
		var gp := Vector3(pos.x, gy, pos.z)

		# Stone plinth base + timber post + brass bell lever call box
		H._add_box(_st_stone, Vector3(0.46, 0.22, 0.46), gp + Vector3(0.0, 0.11, 0.0), 0.0, Color("#B4A690"))
		H._add_box(_st_wood, Vector3(0.22, 1.35, 0.22), gp + Vector3(0.0, 0.85, 0.0), 0.0, Color("#634123"))
		H._add_box(_st_metal, Vector3(0.32, 0.34, 0.28), gp + Vector3(0.0, 1.32, 0.0), 0.0, Color("#C99A3E"))
		prop_collider_specs.append({"id": pid, "tier": tier, "shape": "box", "pos": gp + Vector3(0.0, 0.75, 0.0), "size": Vector3(0.46, 1.5, 0.46), "yaw": 0.0})
		audit_items.append({"id": pid, "category": "elevator_call_post", "tier": tier, "pos": gp, "size": Vector3(0.46, 1.5, 0.46), "yaw": 0.0, "sample_mode": "center", "allow_water": false})


func _add_stone_parapet(rid: String, a: Vector2, b: Vector2, y_base: float) -> void:
	var seg := b - a
	var slen := seg.length()
	if slen < 0.2:
		return
	var yaw := rad_to_deg(atan2(-seg.y, seg.x))
	var mid := (a + b) * 0.5
	var wall_len := maxf(0.10, slen - 0.38)
	H._add_box_local(_st_stone, Vector3(wall_len, 0.90, 0.32), Vector3(mid.x, y_base + 0.45, mid.y), yaw, Color("#9F917C"))
	H._add_box_local(_st_stone, Vector3(wall_len, 0.14, 0.40), Vector3(mid.x, y_base + 0.97, mid.y), yaw, Color("#C6B8A2"))
	for pp in [a, b]:
		var pkey := "%d_%d_%d" % [roundi(pp.x * 10.0), roundi(y_base * 10.0), roundi(pp.y * 10.0)]
		if not _placed_parapet_posts.has(pkey):
			_placed_parapet_posts[pkey] = true
			H._add_box_local(_st_stone, Vector3(0.38, 1.08, 0.38), Vector3(pp.x, y_base + 0.51, pp.y), yaw, Color("#B4A690"))
			H._add_box_local(_st_stone, Vector3(0.46, 0.12, 0.46), Vector3(pp.x, y_base + 1.11, pp.y), yaw, Color("#D1C4B0"))
	guardrail_box_specs.append({"id": rid, "pos": Vector3(mid.x, y_base + 1.1, mid.y), "size": Vector3(slen + 0.24, 2.2, 0.38), "yaw": yaw})
