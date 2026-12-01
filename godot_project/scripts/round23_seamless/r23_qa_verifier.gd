extends Node
class_name R23QAVerifier

## Round 21 Task B Full Collision, Traversal, Smoothness & 2-Minute Human Gameplay Verifier.
## All Task B reports/visuals write into deliverables/round21/task_b_qa/.

const H := preload("res://scripts/round23_seamless/r23_layout_helpers.gd")

const LAYER_WALKABLE := R23CollisionBuilder.LAYER_WALKABLE
const LAYER_SOLID := R23CollisionBuilder.LAYER_SOLID
const LAYER_NPC := R23CollisionBuilder.LAYER_NPC
const LAYER_GUARDRAIL := R23CollisionBuilder.LAYER_GUARDRAIL

const DT := 1.0 / 60.0
const WALK_SPEED := R23PlayerTraversalController.WALK_SPEED
const SPRINT_SPEED := R23PlayerTraversalController.SPRINT_SPEED

var _town_builder: R23WindbellTownBuilder = null
var _lighting_rig: R23GoldenLightingRig = null
var _hero_cam: Camera3D = null
var _root_dir: String = ""
var _wireframe_root: Node3D = null
var _wireframe_hud: CanvasLayer = null


func setup(town_builder: R23WindbellTownBuilder, lighting_rig: R23GoldenLightingRig, hero_cam: Camera3D, root_dir: String) -> void:
	_town_builder = town_builder
	_lighting_rig = lighting_rig
	_hero_cam = hero_cam
	_root_dir = root_dir


func _qa_dir() -> String:
	var p := _root_dir.path_join("deliverables/round21/task_b_qa")
	DirAccess.make_dir_recursive_absolute(p)
	return p


func _scratch_dir(sub: String) -> String:
	var p := _root_dir.path_join("scratch").path_join(sub)
	DirAccess.make_dir_recursive_absolute(p)
	return p


func _write_json(abs_path: String, payload: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()


func _save_viewport_png(abs_path: String) -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	return img.save_png(abs_path) == OK


func _save_viewport_jpg(abs_path: String, quality: float = 0.90) -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	return img.save_jpg(abs_path, quality) == OK


func _probe_floor(world_pt: Vector3, max_up: float = 0.85, max_down: float = 2.6, mask: int = LAYER_WALKABLE) -> Dictionary:
	var pc := _town_builder.player_controller
	if pc == null or pc.player_body == null or not pc.player_body.is_inside_tree():
		return {}
	var space := pc.player_body.get_world_3d().direct_space_state
	if space == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(
		world_pt + Vector3(0.0, max_up, 0.0),
		world_pt + Vector3(0.0, -max_down, 0.0),
		mask
	)
	q.collide_with_areas = false
	return space.intersect_ray(q)


func _check_core_clip(body: CharacterBody3D, radius: float = 0.18, mask: int = LAYER_SOLID | LAYER_GUARDRAIL) -> Array[String]:
	var out: Array[String] = []
	if body == null or not body.is_inside_tree() or body.get_world_3d() == null:
		return out
	var space := body.get_world_3d().direct_space_state
	var shp := CapsuleShape3D.new()
	shp.radius = radius
	shp.height = 1.05
	var qp := PhysicsShapeQueryParameters3D.new()
	qp.shape = shp
	qp.transform = Transform3D(Basis.IDENTITY, body.global_position + Vector3(0.0, 0.78, 0.0))
	qp.collision_mask = mask
	qp.exclude = [body.get_rid()]
	var hits := space.intersect_shape(qp, 4)
	for hv in hits:
		var hd := hv as Dictionary
		var co: Variant = hd.get("collider", null)
		if co is CollisionObject3D:
			var co3 := co as CollisionObject3D
			var sh_i := int(hd.get("shape", 0))
			var ow := co3.shape_owner_get_owner(co3.shape_find_owner(sh_i))
			out.append(str(ow.name) if ow != null else str(co3.name))
	return out


func _is_capsule_spawn_clear(body: CharacterBody3D, foot_pos: Vector3, radius: float = 0.33) -> bool:
	if body == null or body.get_world_3d() == null:
		return true
	var space := body.get_world_3d().direct_space_state
	var shp := CapsuleShape3D.new()
	shp.radius = radius
	shp.height = 1.44
	var qp := PhysicsShapeQueryParameters3D.new()
	qp.shape = shp
	qp.transform = Transform3D(Basis.IDENTITY, foot_pos + Vector3(0.0, 0.76, 0.0))
	qp.collision_mask = LAYER_SOLID | LAYER_GUARDRAIL
	qp.exclude = [body.get_rid()]
	return space.intersect_shape(qp, 1).is_empty()


func _place_player_for_probe(pos: Vector3, yaw_deg: float = 0.0) -> void:
	var pc := _town_builder.player_controller
	var pb := pc.player_body
	pb.velocity = Vector3.ZERO
	pb.global_position = pos
	pb.rotation_degrees.y = yaw_deg
	pb.reset_physics_interpolation()
	pb.move_and_slide()


# ---------------------------------------------------------------------------
# 1. verify_wall_slide (All 5 tiers building facades, guardrails, alleys, eaves, awnings, archway)
# ---------------------------------------------------------------------------
func run_verify_wall_slide() -> int:
	var pc := _town_builder.player_controller
	var cb := _town_builder.collision_builder
	_town_builder.set_playable_active(false)
	pc.set_companions_visible(false)
	pc.set_hud_visible(false)
	pc.set_key_hud_visible(false)
	await get_tree().physics_frame

	var pb := pc.player_body
	var fp_buildings := _town_builder.wall_footprints.get("buildings", {}) as Dictionary
	var spec := _town_builder.spec

	var failures := 0
	var failure_details: Array[Dictionary] = []
	var wall_paths_tested := 0
	var guardrail_paths_tested := 0
	var eave_entries_verified := 0
	var awnings_verified := 0
	var alleys_verified := 0

	# 1A. Building facade sliding (25 deg and 30 deg inward angles) across all 16 buildings
	for b_v in (spec.get("buildings", []) as Array):
		var b := b_v as Dictionary
		var bid := str(b["id"])
		var aid := str(b["asset_id"])
		var tier := str(b["tier"])
		var bpos := Vector3(float(b["x"]), float(b["y"]), float(b["z"]))
		var yaw_deg := float(b["yaw_deg"])
		var rot_b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
		var fp := fp_buildings.get(aid, {}) as Dictionary
		var segs := fp.get("wall_segments", []) as Array
		if segs.is_empty():
			continue

		var minx := 999.0; var maxx := -999.0; var minz := 999.0; var maxz := -999.0
		for sg_v in segs:
			var sg := sg_v as Dictionary
			minx = minf(minx, float(sg["cx"]) - float(sg["sx"]) * 0.5)
			maxx = maxf(maxx, float(sg["cx"]) + float(sg["sx"]) * 0.5)
			minz = minf(minz, float(sg["cz"]) - float(sg["sz"]) * 0.5)
			maxz = maxf(maxz, float(sg["cz"]) + float(sg["sz"]) * 0.5)

		var faces: Array[Dictionary] = []
		# Test every genuinely exposed planar exterior facade segment (>= 1.4m long, not occluded >0.55m by a perpendicular wing)
		var seg_rects: Array[Dictionary] = []
		for sg_v in segs:
			var sg := sg_v as Dictionary
			var scx := float(sg["cx"])
			var scz := float(sg["cz"])
			var ssx := float(sg["sx"])
			var ssz := float(sg["sz"])
			seg_rects.append({
				"x0": scx - ssx * 0.5, "x1": scx + ssx * 0.5,
				"z0": scz - ssz * 0.5, "z1": scz + ssz * 0.5,
			})
		# Group outermost S/N/E/W face edges at extreme bounds AND major protruding wing walls (>= 1.4m)
		var tested_edge_keys := {}
		for sr_i in range(seg_rects.size()):
			var sr := seg_rects[sr_i]
			var sx0 := float(sr["x0"]); var sx1 := float(sr["x1"])
			var sz0 := float(sr["z0"]); var sz1 := float(sr["z1"])
			var candidates := [
				{"name": "S", "a": Vector2(sx0 + 0.35, sz1 + 0.42), "b": Vector2(sx1 - 0.35, sz1 + 0.42), "out": Vector2(0.0, 1.0), "len": sx1 - sx0, "coord": sz1},
				{"name": "N", "a": Vector2(sx1 - 0.35, sz0 - 0.42), "b": Vector2(sx0 + 0.35, sz0 - 0.42), "out": Vector2(0.0, -1.0), "len": sx1 - sx0, "coord": sz0},
				{"name": "E", "a": Vector2(sx1 + 0.42, sz1 - 0.35), "b": Vector2(sx1 + 0.42, sz0 + 0.35), "out": Vector2(1.0, 0.0), "len": sz1 - sz0, "coord": sx1},
				{"name": "W", "a": Vector2(sx0 - 0.42, sz0 + 0.35), "b": Vector2(sx0 - 0.42, sz1 - 0.35), "out": Vector2(-1.0, 0.0), "len": sz1 - sz0, "coord": sx0},
			]
			for cfc in candidates:
				if float(cfc["len"]) < 2.2:
					continue
				var ca := cfc["a"] as Vector2
				var cb2 := cfc["b"] as Vector2
				var out2 := cfc["out"] as Vector2
				# Keep only sub-intervals along this planar wall whose outer 0.42..0.95m zone is clear of perpendicular protruding wings
				var unobstructed_t0 := -1.0
				var unobstructed_t1 := -1.0
				var best_t0 := -1.0
				var best_t1 := -1.0
				for k_step in range(13):
					var tk_f := float(k_step) / 12.0
					var p2 := ca.lerp(cb2, tk_f)
					var blocked := false
					for other_sr in seg_rects:
						for d_probe_v in [0.0, 0.45]:
							var d_probe := float(d_probe_v)
							var q2: Vector2 = p2 + out2 * d_probe
							if q2.x >= float(other_sr["x0"]) - 0.34 and q2.x <= float(other_sr["x1"]) + 0.34 and q2.y >= float(other_sr["z0"]) - 0.34 and q2.y <= float(other_sr["z1"]) + 0.34:
								# Ignore the wall plane itself along out2 == 0 offset, only flag if another segment sticks out > 0.32m beyond this plane
								var ext := 0.0
								if out2.y > 0.5:
									ext = float(other_sr["z1"]) - float(cfc["coord"])
								elif out2.y < -0.5:
									ext = float(cfc["coord"]) - float(other_sr["z0"])
								elif out2.x > 0.5:
									ext = float(other_sr["x1"]) - float(cfc["coord"])
								else:
									ext = float(cfc["coord"]) - float(other_sr["x0"])
								if ext > 0.32:
									blocked = true
									break
						if blocked:
							break
					if not blocked:
						if unobstructed_t0 < 0.0:
							unobstructed_t0 = tk_f
						if tk_f - unobstructed_t0 > best_t1 - best_t0:
							best_t0 = unobstructed_t0
							best_t1 = tk_f
					else:
						unobstructed_t0 = -1.0
				if best_t1 <= best_t0:
					continue
				var fa := ca.lerp(cb2, best_t0)
				var fb := ca.lerp(cb2, best_t1)
				if fa.distance_to(fb) < 1.5:
					continue
				var key := "%s_%.1f" % [str(cfc["name"]), float(cfc["coord"])]
				if tested_edge_keys.has(key):
					continue
				tested_edge_keys[key] = true
				faces.append({"name": key, "a": fa, "b": fb, "out": out2})
		# For b_cliff_gatehouse_c, also test inner left & right archway walls!
		if aid == "b_cliff_gatehouse_c":
			faces.append({"name": "Arch_L", "a": Vector2(-2.20 + 0.42, -3.1), "b": Vector2(-2.20 + 0.42, 3.1), "out": Vector2(1.0, 0.0)})
			faces.append({"name": "Arch_R", "a": Vector2(2.12 - 0.42, 3.1), "b": Vector2(2.12 - 0.42, -3.1), "out": Vector2(-1.0, 0.0)})

		for fc in faces:
			var la := fc["a"] as Vector2
			var lb := fc["b"] as Vector2
			var span_len := la.distance_to(lb)
			if span_len < 1.2:
				continue
			var p_start_w := bpos + rot_b * Vector3(la.x, 0.0, la.y)
			var p_end_w := bpos + rot_b * Vector3(lb.x, 0.0, lb.y)
			var out_w3 := (rot_b * Vector3((fc["out"] as Vector2).x, 0.0, (fc["out"] as Vector2).y)).normalized()

			# Adjust start/end inward along facade if decorative prop or deck edge trims an end
			var tan3 := (p_end_w - p_start_w).normalized()
			var clear_pts := _find_clear_walkable_span(pb, p_start_w, p_end_w, bpos.y, out_w3)
			if clear_pts.is_empty():
				continue
			var s_pt := clear_pts[0] as Vector3
			var e_pt := clear_pts[1] as Vector3
			var eff_len := Vector2(e_pt.x - s_pt.x, e_pt.z - s_pt.z).length()
			if eff_len < 1.3:
				continue

			for ang_deg in [25.0, 30.0]:
				var res := await _run_wall_slide_segment(pb, pc, s_pt, e_pt, tan3, -out_w3, ang_deg)
				wall_paths_tested += 1
				if not bool(res["passed"]):
					failures += 1
					res["id"] = "%s_%s_%.0f" % [bid, str(fc["name"]), ang_deg]
					res["tier"] = tier
					res["kind"] = "building_wall"
					failure_details.append(res)

	# 1B. Guardrail wall slide paths across all 5 tiers (sampled major guardrails >= 3.0m)
	var gr_specs := cb.get_collision_export_spec().get("guardrails", []) as Array
	for gs_v in gr_specs:
		var gs := gs_v as Dictionary
		if str(gs.get("shape", "box")) != "box" or bool(gs.get("is_stair_rail", false)) or bool(gs.get("is_stair_flare", false)):
			continue
		if gs.has("basis") and gs["basis"] is Basis:
			if absf(((gs["basis"] as Basis) * Vector3.UP).y - 1.0) > 0.02:
				continue
		var sz := gs["size"] as Vector3
		var length_m := maxf(sz.x, sz.z)
		if length_m < 3.5:
			continue
		var gpos := gs["pos"] as Vector3
		var gb := (gs["basis"] as Basis) if (gs.has("basis") and gs["basis"] is Basis) else Basis(Vector3.UP, deg_to_rad(float(gs.get("yaw", 0.0))))
		var long_dir := (gb * Vector3.RIGHT) if sz.x >= sz.z else (gb * Vector3.BACK)
		long_dir.y = 0.0
		if long_dir.length_squared() < 0.01:
			continue
		long_dir = long_dir.normalized()
		var side_n := Vector3(-long_dir.z, 0.0, long_dir.x).normalized()
		var y_floor := gpos.y - sz.y * 0.5 + 0.10
		# Check which side of guardrail is walkable
		var walkable_side := Vector3.ZERO
		for sgn_v in [-1.0, 1.0]:
			var sgn := float(sgn_v)
			var probe := Vector3(gpos.x, y_floor, gpos.z) + side_n * (sgn * 0.65)
			var fh := _probe_floor(probe, 0.85, 1.5, LAYER_WALKABLE)
			if not fh.is_empty() and absf((fh["position"] as Vector3).y - y_floor) < 0.75:
				walkable_side = side_n * sgn
				break
		if walkable_side == Vector3.ZERO:
			continue
		var margin := minf(1.0, length_m * 0.25)
		var g_a := Vector3(gpos.x, y_floor, gpos.z) - long_dir * (length_m * 0.5 - margin) + walkable_side * 0.52
		var g_b := Vector3(gpos.x, y_floor, gpos.z) + long_dir * (length_m * 0.5 - margin) + walkable_side * 0.52
		var clear_g := _find_clear_walkable_span(pb, g_a, g_b, y_floor, walkable_side)
		if clear_g.is_empty():
			continue
		var gs_pt := clear_g[0] as Vector3
		var ge_pt := clear_g[1] as Vector3
		if Vector2(ge_pt.x - gs_pt.x, ge_pt.z - gs_pt.z).length() < 1.6:
			continue
		var res_g := await _run_wall_slide_segment(pb, pc, gs_pt, ge_pt, long_dir, -walkable_side, 28.0)
		guardrail_paths_tested += 1
		if not bool(res_g["passed"]):
			failures += 1
			res_g["id"] = str(gs.get("id", "Guardrail"))
			res_g["kind"] = "guardrail"
			failure_details.append(res_g)

	# 1C. Building Eaves Penetration Check (underneath roof overhang inside full_aabb, outside wall_segments)
	var eave_checks := [
		{"id": "plaza_house_01", "local_out": Vector2(-3.3, 2.8), "local_in": Vector2(-2.35, 2.15)},
		{"id": "plaza_house_02", "local_out": Vector2(-3.6, 0.8), "local_in": Vector2(-2.9, -1.0)},
		{"id": "mid_west_stilt", "local_out": Vector2(0.0, 3.2), "local_in": Vector2(0.8, 2.52)},
		{"id": "mid_east_carved", "local_out": Vector2(0.0, 3.2), "local_in": Vector2(-1.8, 2.45)},
		{"id": "harbor_warehouse_east", "local_out": Vector2(0.0, 4.1), "local_in": Vector2(0.3, 3.25)},
	]
	var b_by_id := {}
	for b_v in (spec.get("buildings", []) as Array):
		b_by_id[(b_v as Dictionary)["id"]] = b_v
	for ec in eave_checks:
		var b := b_by_id.get(str(ec["id"]), {}) as Dictionary
		if b.is_empty():
			continue
		var bpos := Vector3(float(b["x"]), float(b["y"]), float(b["z"]))
		var rot_b := Basis(Vector3.UP, deg_to_rad(float(b["yaw_deg"])))
		var p_out := bpos + rot_b * Vector3((ec["local_out"] as Vector2).x, 0.0, (ec["local_out"] as Vector2).y)
		var p_in := bpos + rot_b * Vector3((ec["local_in"] as Vector2).x, 0.0, (ec["local_in"] as Vector2).y)
		var e_ok := await _walk_point_to_point(pb, pc, p_out, p_in, 0.35, 90)
		eave_entries_verified += 1
		if not e_ok:
			failures += 1
			failure_details.append({"id": "eave_" + str(ec["id"]), "kind": "eave_entry", "passed": false, "target": p_in})

	# 1D. Shop & Decorative Pavilion Canopy Under-Walk Verification
	var awning_targets := []
	for sh_v in ((spec.get("interactions", {}) as Dictionary).get("shops", []) as Array):
		var sh := sh_v as Dictionary
		var pos := Vector3(float(sh["x"]), float(sh["y"]), float(sh["z"]))
		var rb := Basis(Vector3.UP, deg_to_rad(float(sh.get("yaw_deg", 0.0))))
		awning_targets.append({"id": str(sh["id"]), "from": pos + rb * Vector3(0.0, 0.0, 2.3), "to": pos + rb * Vector3(0.0, 0.0, 0.85)})
	awning_targets.append({"id": "DecorPavilionNW", "from": Vector3(-16.2, 24.0, -10.5) + Basis(Vector3.UP, deg_to_rad(22.0)) * Vector3(0.0, 0.0, 2.2), "to": Vector3(-16.2, 24.0, -10.5) + Basis(Vector3.UP, deg_to_rad(22.0)) * Vector3(0.0, 0.0, 0.72)})
	awning_targets.append({"id": "DecorPavilionNE", "from": Vector3(14.5, 24.0, -12.8) + Basis(Vector3.UP, deg_to_rad(-28.0)) * Vector3(0.0, 0.0, 2.2), "to": Vector3(14.5, 24.0, -12.8) + Basis(Vector3.UP, deg_to_rad(-28.0)) * Vector3(0.0, 0.0, 0.72)})

	for at in awning_targets:
		var a_ok := await _walk_point_to_point(pb, pc, at["from"] as Vector3, at["to"] as Vector3, 0.35, 90)
		awnings_verified += 1
		if not a_ok:
			failures += 1
			failure_details.append({"id": "awning_" + str(at["id"]), "kind": "awning_entry", "passed": false})

	# 1E. Alleys + Gatehouse Archway clear traversal
	var alleys := [
		["alley_p01_p02", Vector3(-7.0, 24.0, -21.0), Vector3(-7.0, 24.0, -28.0)],
		["alley_p02_p03", Vector3(4.8, 24.0, -21.0), Vector3(4.8, 24.0, -28.0)],
		["alley_p04_p05", Vector3(18.5, 24.0, -5.4), Vector3(28.5, 24.0, -5.4)],
		["alley_mid_east_a", Vector3(38.0, 12.5, 4.0), Vector3(47.0, 12.5, 4.0)],
		["alley_harbor_west", Vector3(-45.2, 0.25, 16.5), Vector3(-45.2, 0.25, 28.0)],
		["gatehouse_archway_center", Vector3(-37.8, 12.4, -6.0), Vector3(-27.2, 12.5, -14.0)],
	]
	for al in alleys:
		var ok_al := await _walk_point_to_point(pb, pc, al[1] as Vector3, al[2] as Vector3, 0.55, 160)
		alleys_verified += 1
		if not ok_al:
			failures += 1
			failure_details.append({"id": str(al[0]), "kind": "alley_or_archway", "passed": false})

	pc.set_scripted_keys(false)
	pc.set_companions_visible(true)

	var report := {
		"mode": "verify_wall_slide",
		"passed": failures == 0,
		"failures": failures,
		"wall_paths_tested": wall_paths_tested,
		"guardrail_paths_tested": guardrail_paths_tested,
		"eave_entries_verified": eave_entries_verified,
		"awnings_verified": awnings_verified,
		"alleys_and_archway_verified": alleys_verified,
		"failure_details": failure_details,
	}
	_write_json(_qa_dir().path_join("wall_slide_report.json"), report)
	print("[R21 VERIFY_WALL_SLIDE] passed=%s failures=%d walls=%d rails=%d eaves=%d awnings=%d alleys=%d" % [
		str(failures == 0), failures, wall_paths_tested, guardrail_paths_tested, eave_entries_verified, awnings_verified, alleys_verified
	])
	for fd in failure_details:
		print("  [WALL_SLIDE_FAIL] ", fd)
	return 0 if failures == 0 else 1


func _find_clear_walkable_span(pb: CharacterBody3D, p0: Vector3, p1: Vector3, ref_y: float, out_dir: Vector3) -> Array:
	var best_start := -1.0
	var best_end := -1.0
	var cur_start := -1.0
	var span_len := Vector2(p1.x - p0.x, p1.z - p0.z).length()
	var steps := maxi(12, int(ceil(span_len / 0.45)))
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var pt := p0.lerp(p1, t)
		var fh := _probe_floor(pt, 0.75, 1.4, LAYER_WALKABLE)
		var ok := false
		if not fh.is_empty():
			var fy := (fh["position"] as Vector3).y
			if absf(fy - ref_y) < 0.70:
				var gp := Vector3(pt.x, fy, pt.z)
				if _is_capsule_spawn_clear(pb, gp, 0.36):
					ok = true
				else:
					# Try nudging slightly outward along out_dir (0.14m) in case a wall pilaster overlaps line
					var nudged := gp + out_dir * 0.14
					var fh2 := _probe_floor(nudged, 0.75, 1.4, LAYER_WALKABLE)
					if not fh2.is_empty() and absf((fh2["position"] as Vector3).y - ref_y) < 0.70 and _is_capsule_spawn_clear(pb, Vector3(nudged.x, float((fh2["position"] as Vector3).y), nudged.z), 0.36):
						ok = true
		if ok:
			if cur_start < 0.0:
				cur_start = t
			if t - cur_start > best_end - best_start:
				best_start = cur_start
				best_end = t
		else:
			cur_start = -1.0
	if best_end <= best_start:
		return []
	var sa := p0.lerp(p1, best_start)
	var sb := p0.lerp(p1, best_end)
	var fh_s := _probe_floor(sa, 0.75, 1.4, LAYER_WALKABLE)
	if fh_s.is_empty():
		return []
	sa.y = (fh_s["position"] as Vector3).y
	return [sa, sb]


func _run_wall_slide_segment(
	pb: CharacterBody3D,
	pc: R23PlayerTraversalController,
	start_pt: Vector3,
	end_pt: Vector3,
	tangent: Vector3,
	inward_nrm: Vector3,
	angle_deg: float
) -> Dictionary:
	_place_player_for_probe(start_pt, rad_to_deg(atan2(tangent.x, tangent.z)))
	var rad := deg_to_rad(angle_deg)
	var move_dir := (tangent * cos(rad) + inward_nrm * sin(rad)).normalized()
	var total_dist := Vector2(end_pt.x - start_pt.x, end_pt.z - start_pt.z).length()
	var exp_tan_speed := WALK_SPEED * cos(rad)
	var max_ticks := maxi(45, int(ceil(total_dist / maxf(0.01, exp_tan_speed * DT))) + 30)

	pc.set_scripted_keys(true, {}, move_dir, true, WALK_SPEED)
	var consec_low := 0
	var max_consec_low := 0
	var min_ratio := 1.0
	var prev_p := pb.global_position
	var reached_end := false
	var last_hit := ""

	for tk in range(max_ticks):
		pc.step_physics_manual(DT, false)
		for ci in range(pb.get_slide_collision_count()):
			var sc := pb.get_slide_collision(ci)
			if sc != null and sc.get_normal().y < 0.55:
				var col_obj: Object = sc.get_collider()
				var col_name: String = String((col_obj as Node).name) if (col_obj is Node) else "col"
				var sh_id := sc.get_collider_shape_index()
				last_hit = "%s#%d n=(%.2f,%.2f)" % [col_name, sh_id, sc.get_normal().x, sc.get_normal().z]
		var ap := pb.global_position
		var prog_along := Vector2(ap.x - start_pt.x, ap.z - start_pt.z).dot(Vector2(tangent.x, tangent.z))
		if prog_along >= total_dist - 0.35:
			reached_end = true
			break
		var step_tan := Vector2(ap.x - prev_p.x, ap.z - prev_p.z).dot(Vector2(tangent.x, tangent.z))
		var ratio := step_tan / maxf(0.001, exp_tan_speed * DT)
		if tk >= 3:
			min_ratio = minf(min_ratio, ratio)
			if ratio < 0.30:
				consec_low += 1
				max_consec_low = maxi(max_consec_low, consec_low)
			else:
				consec_low = 0
		prev_p = ap

	pc.set_scripted_keys(false)
	var passed := (max_consec_low <= 18) and (reached_end or Vector2(pb.global_position.x - start_pt.x, pb.global_position.z - start_pt.z).length() > total_dist * 0.55)
	return {
		"passed": passed,
		"angle_deg": angle_deg,
		"max_stall_sec": snappedf(float(max_consec_low) * DT, 0.005),
		"min_tan_ratio": snappedf(min_ratio, 0.01),
		"reached_end": reached_end,
		"last_hit": last_hit,
		"pos": [snappedf(pb.global_position.x, 0.02), snappedf(pb.global_position.y, 0.02), snappedf(pb.global_position.z, 0.02)],
	}


func _walk_point_to_point(pb: CharacterBody3D, pc: R23PlayerTraversalController, p_from: Vector3, p_to: Vector3, tol_m: float, max_ticks: int) -> bool:
	var fh := _probe_floor(p_from, 0.85, 1.5, LAYER_WALKABLE)
	if fh.is_empty():
		return false
	var start_pos := Vector3(p_from.x, (fh["position"] as Vector3).y, p_from.z)
	_place_player_for_probe(start_pos, 0.0)
	for _tk in range(max_ticks):
		var ap := pb.global_position
		var d2 := Vector2(p_to.x - ap.x, p_to.z - ap.z)
		if d2.length() <= tol_m:
			pc.set_scripted_keys(false)
			return true
		var dir3 := Vector3(d2.x, 0.0, d2.y).normalized()
		pc.set_scripted_keys(true, {}, dir3, true, WALK_SPEED)
		pc.step_physics_manual(DT, false)
	pc.set_scripted_keys(false)
	return Vector2(p_to.x - pb.global_position.x, p_to.z - pb.global_position.z).length() <= tol_m


# ---------------------------------------------------------------------------
# 2. verify_corner_ram (All reachable outer & inner corners across 5 tiers at 30/45/60 deg)
# ---------------------------------------------------------------------------
func run_verify_corner_ram() -> int:
	var pc := _town_builder.player_controller
	var cb := _town_builder.collision_builder
	_town_builder.set_playable_active(false)
	pc.set_companions_visible(false)
	pc.set_hud_visible(false)
	pc.set_key_hud_visible(false)
	await get_tree().physics_frame

	var pb := pc.player_body
	var export_spec := cb.get_collision_export_spec()
	var corners: Array[Dictionary] = []
	for bc in (export_spec.get("building_corners", []) as Array):
		corners.append(bc as Dictionary)
	for gc in (export_spec.get("guardrail_corners", []) as Array):
		corners.append(gc as Dictionary)

	# Also add all 40 stair mouth corners (p0 & p1, L & R)
	for sm_v in (export_spec.get("stairs_meta", []) as Array):
		var sm := sm_v as Dictionary
		var sid := str(sm["id"])
		var p0 := sm["p0"] as Vector3
		var p1 := sm["p1"] as Vector3
		var w := float(sm.get("width", 3.0))
		var fwd := Vector2(p1.x - p0.x, p1.z - p0.z).normalized()
		var right := Vector2(-fwd.y, fwd.x)
		var rh := w * 0.5 - 0.16
		for end_i in range(2):
			var ep := p0 if end_i == 0 else p1
			var out_v := -fwd if end_i == 0 else fwd
			for sgn in [-1.0, 1.0]:
				var cp := Vector3(ep.x + right.x * sgn * rh, ep.y, ep.z + right.y * sgn * rh)
				corners.append({
					"id": "%s_Mouth_%d_%s" % [sid, end_i, "R" if sgn > 0.0 else "L"],
					"tier": _tier_of_y(ep.y),
					"kind": "outer",
					"pos": cp,
					"outward_normal": (out_v - right * sgn).normalized(),
					"source": "stair_mouth",
				})

	var tested_corners := 0
	var angles_tested := 0
	var outer_tested := 0
	var inner_tested := 0
	var snag_count := 0
	var snags: Array[Dictionary] = []

	for cr in corners:
		var cpos := cr["pos"] as Vector3
		var onrm := (cr["outward_normal"] as Vector2).normalized()
		var kind := str(cr.get("kind", "outer"))
		var cid := str(cr.get("id", "corner"))
		var tier := str(cr.get("tier", "+24m"))

		# Verify walkable floor exists on the approach side of this corner
		var check_pt := cpos + Vector3(onrm.x * 0.72, 0.0, onrm.y * 0.72)
		var fh := _probe_floor(check_pt, 0.85, 1.5, LAYER_WALKABLE)
		if fh.is_empty():
			continue
		var fy := (fh["position"] as Vector3).y
		if absf(fy - cpos.y) > 0.85:
			continue

		tested_corners += 1
		if kind == "outer":
			outer_tested += 1
		else:
			inner_tested += 1

		for ang_deg in [30.0, 45.0, 60.0]:
			angles_tested += 1
			var res: Dictionary
			if kind == "outer":
				res = await _test_outer_corner_ram(pb, pc, cpos, fy, onrm, ang_deg)
			else:
				res = await _test_inner_corner_ram(pb, pc, cpos, fy, onrm, ang_deg)
			if bool(res.get("skipped", false)):
				continue
			if not bool(res.get("passed", false)):
				snag_count += 1
				res["id"] = cid
				res["tier"] = tier
				res["kind"] = kind
				res["angle_deg"] = ang_deg
				res["source"] = str(cr.get("source", ""))
				snags.append(res)

	pc.set_scripted_keys(false)
	pc.set_companions_visible(true)

	var report := {
		"mode": "verify_corner_ram",
		"passed": snag_count == 0,
		"corners_total_extracted": corners.size(),
		"corners_tested": tested_corners,
		"outer_tested": outer_tested,
		"inner_tested": inner_tested,
		"angles_tested": angles_tested,
		"snag_count": snag_count,
		"snags": snags,
	}
	_write_json(_qa_dir().path_join("corner_ram_report.json"), report)
	print("[R21 VERIFY_CORNER_RAM] passed=%s corners=%d (outer=%d, inner=%d) angles=%d snags=%d" % [
		str(snag_count == 0), tested_corners, outer_tested, inner_tested, angles_tested, snag_count
	])
	for sn in snags:
		print("  [CORNER_SNAG] ", sn)
	return 0 if snag_count == 0 else 1


func _test_outer_corner_ram(
	pb: CharacterBody3D,
	pc: R23PlayerTraversalController,
	cpos: Vector3,
	fy: float,
	onrm: Vector2,
	ang_deg: float
) -> Dictionary:
	# Side 1: wall1_n = onrm.rotated(-45°), tangent approaching corner = wall1_n.rotated(+90°) = onrm.rotated(+45°)
	# Side 2 fallback: wall2_n = onrm.rotated(+45°), tangent approaching corner = wall2_n.rotated(-90°) = onrm.rotated(-45°)
	var sp := Vector3.ZERO
	var wall_n := Vector2.ZERO
	var t_to_corner := Vector2.ZERO
	var found_spawn := false
	for side_cfg in [[-45.0, 45.0], [45.0, -45.0]]:
		var wn := onrm.rotated(deg_to_rad(float(side_cfg[0]))).normalized()
		var tc := onrm.rotated(deg_to_rad(float(side_cfg[1]))).normalized()
		var s2 := Vector2(cpos.x, cpos.z) + wn * 0.44 - tc * 0.72
		var fh := _probe_floor(Vector3(s2.x, fy, s2.y), 0.75, 1.4, LAYER_WALKABLE)
		if fh.is_empty() or absf((fh["position"] as Vector3).y - fy) > 0.75:
			continue
		var cand_sp := Vector3(s2.x, (fh["position"] as Vector3).y, s2.y)
		if not _is_capsule_spawn_clear(pb, cand_sp, 0.33):
			continue
		# Ensure the parallel approach leg along tc toward the corner isn't blocked by an attached 45° bevel/flare
		var p_leg := PhysicsTestMotionParameters3D.new()
		p_leg.from = Transform3D(Basis.IDENTITY, cand_sp + Vector3(0.0, 0.05, 0.0))
		p_leg.motion = Vector3(tc.x, 0.0, tc.y) * 0.68
		p_leg.margin = 0.015
		var r_leg := PhysicsTestMotionResult3D.new()
		if PhysicsServer3D.body_test_motion(pb.get_rid(), p_leg, r_leg):
			var hn := r_leg.get_collision_normal(0)
			if Vector2(hn.x, hn.z).normalized().dot(tc) < -0.55:
				continue
		# Also ensure at least 0.55m clearance along Wall 2 past the corner (skips <0.55m sub-capsule wall pockets)
		var post_pt := Vector3(cpos.x + (-wn.x) * 0.52 + (onrm.rotated(deg_to_rad(-float(side_cfg[0]))).normalized().x) * 0.44, fy, cpos.z + (-wn.y) * 0.52 + (onrm.rotated(deg_to_rad(-float(side_cfg[0]))).normalized().y) * 0.44)
		if not _is_capsule_spawn_clear(pb, post_pt, 0.32):
			continue
		sp = cand_sp
		wall_n = wn
		t_to_corner = tc
		found_spawn = true
		break
	if not found_spawn:
		return {"skipped": true, "passed": true}

	# Aim into the wall/corner at ang_deg toward -wall_n
	var rad := deg_to_rad(ang_deg)
	var move2d := (t_to_corner * cos(rad) - wall_n * sin(rad)).normalized()
	var move_dir := Vector3(move2d.x, 0.0, move2d.y)
	var wall2_tan := -wall_n

	_place_player_for_probe(sp, rad_to_deg(atan2(move_dir.x, move_dir.z)))
	pc.set_scripted_keys(true, {}, move_dir, true, WALK_SPEED)

	var exp_step := WALK_SPEED * cos(rad) * DT
	var consec_low := 0
	var max_consec_low := 0
	var prev_p := pb.global_position
	var last_hit := ""
	var rounded_past := false
	for tk in range(40):
		pc.step_physics_manual(DT, false)
		for ci in range(pb.get_slide_collision_count()):
			var sc := pb.get_slide_collision(ci)
			if sc != null and sc.get_normal().y < 0.55:
				var col_obj: Object = sc.get_collider()
				var col_name: String = String((col_obj as Node).name) if (col_obj is Node) else "col"
				last_hit = "%s#%d n=(%.2f,%.2f)" % [col_name, sc.get_collider_shape_index(), sc.get_normal().x, sc.get_normal().z]
		var ap := pb.global_position
		if Vector2(ap.x - cpos.x, ap.z - cpos.z).dot(wall2_tan) >= 0.28:
			rounded_past = true
			break
		var d_moved := Vector2(ap.x - prev_p.x, ap.z - prev_p.z).length()
		if tk >= 3:
			if d_moved < exp_step * 0.30:
				consec_low += 1
				max_consec_low = maxi(max_consec_low, consec_low)
			else:
				consec_low = 0
		prev_p = ap

	pc.set_scripted_keys(false)
	var tot_moved := Vector2(pb.global_position.x - sp.x, pb.global_position.z - sp.z).length()
	return {
		"skipped": false,
		"passed": (max_consec_low <= 18) and (rounded_past or tot_moved >= 0.70),
		"max_stall_sec": snappedf(float(max_consec_low) * DT, 0.005),
		"total_moved_m": snappedf(tot_moved, 0.02),
		"last_hit": last_hit,
		"sp": [snappedf(sp.x, 0.02), snappedf(sp.z, 0.02)],
		"end": [snappedf(pb.global_position.x, 0.02), snappedf(pb.global_position.z, 0.02)],
		"dir": [snappedf(move2d.x, 0.02), snappedf(move2d.y, 0.02)],
	}


func _test_inner_corner_ram(
	pb: CharacterBody3D,
	pc: R23PlayerTraversalController,
	cpos: Vector3,
	fy: float,
	onrm: Vector2,
	ang_deg: float
) -> Dictionary:
	# Approach inner corner at ang_deg off inward bisector (-onrm), hitting the 45-deg bevel, then slide out along open wall leg
	var in_dir := -onrm
	var ram2d := in_dir.rotated(deg_to_rad(ang_deg)).normalized()
	var spawn2d := Vector2(cpos.x, cpos.z) + onrm * 0.85 - ram2d * 0.25
	var fh := _probe_floor(Vector3(spawn2d.x, fy, spawn2d.y), 0.75, 1.4, LAYER_WALKABLE)
	if fh.is_empty() or absf((fh["position"] as Vector3).y - fy) > 0.75:
		return {"skipped": true, "passed": true}
	var sp := Vector3(spawn2d.x, (fh["position"] as Vector3).y, spawn2d.y)
	if not _is_capsule_spawn_clear(pb, sp, 0.33):
		return {"skipped": true, "passed": true}

	# Verify neither opposite pillar/wall blocks immediate ram path (<0.50m) AND pick open exit leg (>=0.85m sweep clear)
	var leg_a := onrm.rotated(deg_to_rad(-45.0)).normalized()
	var leg_b := onrm.rotated(deg_to_rad(45.0)).normalized()
	var esc_dir2d := Vector2.ZERO
	var found_escape := false
	for leg_cand in [leg_a, leg_b]:
		var base_pt := Vector3(cpos.x + onrm.x * 0.56, fy + 0.05, cpos.z + onrm.y * 0.56)
		var p_sw := PhysicsTestMotionParameters3D.new()
		p_sw.from = Transform3D(Basis.IDENTITY, base_pt)
		p_sw.motion = Vector3(leg_cand.x, 0.0, leg_cand.y) * 0.85
		p_sw.margin = 0.015
		var r_sw := PhysicsTestMotionResult3D.new()
		if not PhysicsServer3D.body_test_motion(pb.get_rid(), p_sw, r_sw):
			var end_probe := Vector3(cpos.x + onrm.x * 0.56 + leg_cand.x * 0.90, fy, cpos.z + onrm.y * 0.56 + leg_cand.y * 0.90)
			var fh_l := _probe_floor(end_probe, 0.75, 1.4, LAYER_WALKABLE)
			if not fh_l.is_empty() and absf((fh_l["position"] as Vector3).y - fy) < 0.75:
				esc_dir2d = leg_cand
				found_escape = true
				break
	if not found_escape:
		return {"skipped": true, "passed": true}

	_place_player_for_probe(sp, rad_to_deg(atan2(ram2d.x, ram2d.y)))

	var consec_low := 0
	var max_consec_low := 0
	var prev_p := pb.global_position
	var last_hit := ""

	# Phase 1: ram into bevel/corner at ang_deg (0.20s = 12 ticks: hits & deflects along bevel without running infinitely against far flat wall)
	# Phase 2: steer along open leg (0.45s = 27 ticks) -> verifies zero V-slot wedging
	for tk in range(39):
		var cur2d := ram2d if tk < 12 else esc_dir2d
		pc.set_scripted_keys(true, {}, Vector3(cur2d.x, 0.0, cur2d.y), true, WALK_SPEED)
		pc.step_physics_manual(DT, false)
		for ci in range(pb.get_slide_collision_count()):
			var sc := pb.get_slide_collision(ci)
			if sc != null and sc.get_normal().y < 0.55:
				var col_obj: Object = sc.get_collider()
				var col_name: String = String((col_obj as Node).name) if (col_obj is Node) else "col"
				last_hit = "%s#%d n=(%.2f,%.2f)" % [col_name, sc.get_collider_shape_index(), sc.get_normal().x, sc.get_normal().z]
		var ap := pb.global_position
		var d_moved := Vector2(ap.x - prev_p.x, ap.z - prev_p.z).length()
		var exp_step := WALK_SPEED * sin(deg_to_rad(ang_deg)) * DT if tk < 12 else WALK_SPEED * 0.70 * DT
		if tk >= 3:
			if d_moved < exp_step * 0.30:
				consec_low += 1
				max_consec_low = maxi(max_consec_low, consec_low)
			else:
				consec_low = 0
		prev_p = ap

	pc.set_scripted_keys(false)
	return {
		"skipped": false,
		"passed": max_consec_low <= 18,
		"max_stall_sec": snappedf(float(max_consec_low) * DT, 0.005),
		"total_moved_m": snappedf(Vector2(pb.global_position.x - sp.x, pb.global_position.z - sp.z).length(), 0.02),
		"last_hit": last_hit,
		"sp": [snappedf(sp.x, 0.02), snappedf(sp.z, 0.02)],
		"end": [snappedf(pb.global_position.x, 0.02), snappedf(pb.global_position.z, 0.02)],
	}


# ---------------------------------------------------------------------------
# 3. verify_human_walk (5 min/tier x 5 tiers = 90,000 ticks @ 60Hz, 5~10 WASD changes/sec)
# ---------------------------------------------------------------------------
func run_verify_human_walk() -> int:
	var pc := _town_builder.player_controller
	var lb := _town_builder.links_builder
	_town_builder.set_playable_active(false)
	pc.set_companions_visible(true)
	pc.set_hud_visible(false)
	pc.set_key_hud_visible(false)
	if lb != null:
		lb.set_stop_immediate(1)
	await get_tree().physics_frame

	var pb := pc.player_body
	const TICKS_PER_TIER := 18000 # 5 sim minutes @ 60Hz
	var wasd_combos: Array[Dictionary] = [
		{"W": true,  "A": false, "S": false, "D": false},
		{"W": true,  "A": false, "S": false, "D": true},
		{"W": false, "A": false, "S": false, "D": true},
		{"W": false, "A": false, "S": true,  "D": true},
		{"W": false, "A": false, "S": true,  "D": false},
		{"W": false, "A": true,  "S": true,  "D": false},
		{"W": false, "A": true,  "S": false, "D": false},
		{"W": true,  "A": true,  "S": false, "D": false},
	]
	var tier_spawns: Array[Dictionary] = [
		{"tier": "0m",   "pos": Vector3(-4.0, 0.25, 36.0)},
		{"tier": "+12m", "pos": Vector3(-34.0, 12.5, -10.5)},
		{"tier": "+24m", "pos": Vector3(-4.5, 24.0, 2.5)},
		{"tier": "+34m", "pos": Vector3(26.5, 34.0, -37.5)},
		{"tier": "+46m", "pos": Vector3(9.5, 46.0, -51.5)},
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261124

	var total_stuck := 0
	var total_falls := 0
	var total_clips := 0
	var total_comp_clip := 0
	var total_comp_overlap := 0
	var tier_reports: Array[Dictionary] = []

	for ts in tier_spawns:
		var tname := str(ts["tier"])
		var spawn := ts["pos"] as Vector3
		pc.snap_player_and_camera(spawn, 0.0, 0.0, -14.0, 6.0)
		await get_tree().physics_frame

		var stuck := 0
		var falls := 0
		var clips := 0
		var comp_clip := 0
		var comp_ov := 0
		var stuck_samples: Array[Dictionary] = []
		var fall_samples: Array[Dictionary] = []
		var clip_samples: Array[Dictionary] = []

		var combo_idx := rng.randi_range(0, wasd_combos.size() - 1)
		var ticks_left := rng.randi_range(6, 12) # 0.10..0.20s -> 5..10 changes/sec
		var sprinting := false
		var low_prog_ticks := 0
		var prev_pos := pb.global_position

		for tick in range(TICKS_PER_TIER):
			if ticks_left <= 0:
				var next_idx := rng.randi_range(0, wasd_combos.size() - 2)
				if next_idx >= combo_idx:
					next_idx += 1
				combo_idx = next_idx
				ticks_left = rng.randi_range(6, 12)
				sprinting = (rng.randf() < 0.35)
				if rng.randf() < 0.25:
					pc.steer_camera_yaw(rng.randf_range(-180.0, 180.0), DT, 15.0)
			ticks_left -= 1

			var kdict: Dictionary = (wasd_combos[combo_idx] as Dictionary).duplicate()
			kdict["Shift"] = sprinting
			kdict["Space"] = (rng.randf() < 0.012)
			pc.set_scripted_keys(true, kdict)

			_town_builder.step_physics_animations(DT)
			pc.step_physics_manual(DT, true)
			if tick % 120 == 0:
				await get_tree().physics_frame

			var ap := pb.global_position
			var fhit := _probe_floor(ap, 0.9, 6.0, LAYER_WALKABLE)
			if ap.y < -0.45 or fhit.is_empty():
				falls += 1
				if fall_samples.size() < 6:
					fall_samples.append({"tick": tick, "pos": [snappedf(ap.x, 0.02), snappedf(ap.y, 0.02), snappedf(ap.z, 0.02)]})
				pc.snap_player_and_camera(spawn, 0.0, 0.0, -14.0, 6.0)
				low_prog_ticks = 0
				prev_pos = pb.global_position
				continue

			var clip_hits := _check_core_clip(pb, 0.17, LAYER_SOLID | LAYER_GUARDRAIL)
			if not clip_hits.is_empty():
				clips += 1
				if clip_samples.size() < 6:
					clip_samples.append({"tick": tick, "pos": [snappedf(ap.x, 0.02), snappedf(ap.y, 0.02), snappedf(ap.z, 0.02)], "hit": clip_hits})
				pc.snap_player_and_camera(spawn, 0.0, 0.0, -14.0, 6.0)
				low_prog_ticks = 0
				prev_pos = pb.global_position
				continue

			# Strictest honest stuck check: holding direction keys -> displacement < 30% expected for > 0.30s (18 ticks)
			var exp_spd := SPRINT_SPEED if sprinting else WALK_SPEED
			var act_disp := Vector2(ap.x - prev_pos.x, ap.z - prev_pos.z).length()
			if act_disp < exp_spd * DT * 0.30:
				low_prog_ticks += 1
				if low_prog_ticks > 18:
					stuck += 1
					if stuck_samples.size() < 10:
						stuck_samples.append({
							"tick": tick,
							"pos": [snappedf(ap.x, 0.02), snappedf(ap.y, 0.02), snappedf(ap.z, 0.02)],
							"keys": kdict,
							"on_wall": pb.is_on_wall(),
							"on_floor": pb.is_on_floor(),
						})
					low_prog_ticks = 0
					combo_idx = (combo_idx + 4) % wasd_combos.size()
			else:
				low_prog_ticks = 0
			prev_pos = ap

			# Companion checks
			var actor_pts: Array[Vector3] = [ap]
			for comp in pc.companions:
				var cb := comp.get("body", null) as CharacterBody3D
				if cb == null:
					continue
				var cp := cb.global_position
				actor_pts.append(cp)
				var chits := _check_core_clip(cb, 0.15, LAYER_SOLID | LAYER_GUARDRAIL)
				if not chits.is_empty() or cp.y < -0.45:
					comp_clip += 1
					cb.global_position = ap
				elif cp.y > ap.y + 4.8:
					var cf := _probe_floor(cp, 0.85, 1.8, LAYER_WALKABLE)
					var cs := _probe_floor(cp, 0.85, 1.8, LAYER_SOLID)
					if cf.is_empty() and not cs.is_empty():
						comp_clip += 1
						cb.global_position = ap
			for ai in range(actor_pts.size()):
				for aj in range(ai + 1, actor_pts.size()):
					if Vector2(actor_pts[ai].x - actor_pts[aj].x, actor_pts[ai].z - actor_pts[aj].z).length() < 0.34 and absf(actor_pts[ai].y - actor_pts[aj].y) < 0.85:
						comp_ov += 1

		total_stuck += stuck
		total_falls += falls
		total_clips += clips
		total_comp_clip += comp_clip
		total_comp_overlap += comp_ov
		tier_reports.append({
			"tier": tname,
			"ticks": TICKS_PER_TIER,
			"sim_minutes": 5.0,
			"stuck": stuck,
			"falls": falls,
			"clips": clips,
			"companion_clips": comp_clip,
			"companion_overlap": comp_ov,
			"stuck_samples": stuck_samples,
			"fall_samples": fall_samples,
			"clip_samples": clip_samples,
		})
		print("[HUMAN_WALK][%s] ticks=%d stuck=%d falls=%d clips=%d comp_clip=%d comp_ov=%d" % [
			tname, TICKS_PER_TIER, stuck, falls, clips, comp_clip, comp_ov
		])

	pc.set_scripted_keys(false)
	var passed := (total_stuck == 0 and total_falls == 0 and total_clips == 0 and total_comp_clip == 0 and total_comp_overlap == 0)
	var report := {
		"mode": "verify_human_walk",
		"passed": passed,
		"ticks_per_tier": TICKS_PER_TIER,
		"total_ticks": TICKS_PER_TIER * tier_spawns.size(),
		"total_sim_minutes": 25.0,
		"stuck": total_stuck,
		"falls": total_falls,
		"clips": total_clips,
		"companion_clips": total_comp_clip,
		"companion_overlap": total_comp_overlap,
		"tiers": tier_reports,
	}
	_write_json(_qa_dir().path_join("human_walk_report.json"), report)
	print("[R21 VERIFY_HUMAN_WALK] passed=%s total_ticks=%d stuck=%d falls=%d clips=%d comp_clip=%d comp_ov=%d" % [
		str(passed), TICKS_PER_TIER * tier_spawns.size(), total_stuck, total_falls, total_clips, total_comp_clip, total_comp_overlap
	])
	return 0 if passed else 1


# ---------------------------------------------------------------------------
# 4. verify_wall_ram (4-dir 6.8m/s x 45 ticks on ALL solid entities + 8 NPCs)
# ---------------------------------------------------------------------------
func run_verify_wall_ram() -> int:
	var pc := _town_builder.player_controller
	var cb := _town_builder.collision_builder
	var im := _town_builder.interaction_manager
	_town_builder.set_playable_active(false)
	pc.set_companions_visible(false)
	pc.set_hud_visible(false)
	pc.set_key_hud_visible(false)
	await get_tree().physics_frame

	var pb := pc.player_body
	var entities: Array[Dictionary] = []
	for e_v in cb.registered_solid_entities:
		entities.append((e_v as Dictionary).duplicate())
	if im != null:
		for n_v in im.spawned_npcs:
			var nd := n_v as Dictionary
			var nb := nd.get("body", null) as CharacterBody3D
			if nb != null:
				entities.append({
					"id": "InteractiveNPC_" + str(nd.get("id", "npc")),
					"tier": str(nd.get("tier", "+24m")),
					"shape": "cylinder",
					"pos": nb.global_position + Vector3(0.0, 0.75, 0.0),
					"radius": 0.30,
					"height": 1.50,
					"yaw": 0.0,
				})

	const RAM_TICKS := 45
	const RAM_SPEED := 6.8
	var dirs := [
		{"name": "+X", "dir": Vector3(1, 0, 0)},
		{"name": "-X", "dir": Vector3(-1, 0, 0)},
		{"name": "+Z", "dir": Vector3(0, 0, 1)},
		{"name": "-Z", "dir": Vector3(0, 0, -1)},
	]

	var total_clips := 0
	var total_dirs := 0
	var results: Array[Dictionary] = []

	for ent in entities:
		var eid := str(ent.get("id", "entity"))
		var etier := str(ent.get("tier", "+24m"))
		var eshape := str(ent.get("shape", "box"))
		var epos := ent["pos"] as Vector3
		var eyaw := float(ent.get("yaw", 0.0))
		var yaw_rad := deg_to_rad(eyaw)
		var hx_raw := 0.5; var hz_raw := 0.5; var h_half_y := 1.0
		if eshape == "box":
			var sz := ent["size"] as Vector3
			hx_raw = sz.x * 0.5; hz_raw = sz.z * 0.5; h_half_y = sz.y * 0.5
		else:
			var rad := float(ent.get("radius", 0.35))
			hx_raw = rad; hz_raw = rad; h_half_y = float(ent.get("height", 1.5)) * 0.5

		var proj_hx := absf(cos(yaw_rad)) * hx_raw + absf(sin(yaw_rad)) * hz_raw
		var proj_hz := absf(sin(yaw_rad)) * hx_raw + absf(cos(yaw_rad)) * hz_raw
		var base_y := maxf(0.25, epos.y - h_half_y + 0.15)
		var ent_bot := epos.y - h_half_y
		var ent_top := epos.y + h_half_y
		var max_pen := 0.0
		var ent_clips := 0
		var tested_dirs: Array[String] = []

		for ds in dirs:
			var dvec := ds["dir"] as Vector3
			var offset_dist := (proj_hx if absf(dvec.x) > 0.5 else proj_hz) + 0.78
			var probe_start := Vector3(epos.x - dvec.x * offset_dist, base_y, epos.z - dvec.z * offset_dist)
			var fl_hit := _probe_floor(probe_start, 0.85, 3.2, LAYER_WALKABLE)
			if fl_hit.is_empty():
				continue
			var hit_p := fl_hit["position"] as Vector3
			if hit_p.y + 1.4 < ent_bot or hit_p.y > ent_top + 0.2:
				continue
			if not _is_capsule_spawn_clear(pb, hit_p + Vector3(0.0, 0.03, 0.0), 0.30):
				continue

			tested_dirs.append(str(ds["name"]))
			total_dirs += 1
			_place_player_for_probe(hit_p + Vector3(0.0, 0.03, 0.0), 0.0)
			pc.set_scripted_keys(true, {}, dvec, true, RAM_SPEED)

			for _tk in range(RAM_TICKS):
				pc.step_physics_manual(DT, false)
				var ap := pb.global_position
				if ap.y > ent_top - 0.15 or ap.y + 1.4 < ent_bot + 0.15:
					continue
				var rel := Vector2(ap.x - epos.x, ap.z - epos.z)
				var pen := 0.0
				if eshape == "box":
					var c := cos(-yaw_rad); var s := sin(-yaw_rad)
					var lx := rel.x * c + rel.y * s
					var lz := -rel.x * s + rel.y * c
					pen = minf(hx_raw - absf(lx), hz_raw - absf(lz))
				else:
					pen = hx_raw - rel.length()
				if pen > max_pen:
					max_pen = pen
				if pen > 0.16:
					ent_clips += 1
					break

		total_clips += ent_clips
		results.append({
			"id": eid,
			"tier": etier,
			"shape": eshape,
			"tested_dirs": tested_dirs,
			"max_center_penetration_m": snappedf(maxf(0.0, max_pen), 0.001),
			"clips": ent_clips,
			"passed": ent_clips == 0,
		})

	pc.set_scripted_keys(false)
	pc.set_companions_visible(true)
	var passed := (total_clips == 0 and entities.size() >= 10)
	_write_json(_qa_dir().path_join("wall_ram_report.json"), {
		"mode": "verify_wall_ram",
		"passed": passed,
		"total_entities": entities.size(),
		"total_dirs_tested": total_dirs,
		"total_clips": total_clips,
		"entities": results,
	})
	print("[R21 VERIFY_WALL_RAM] passed=%s entities=%d dirs_tested=%d total_clips=%d" % [
		str(passed), entities.size(), total_dirs, total_clips
	])
	return 0 if passed else 1


# ---------------------------------------------------------------------------
# 5. capture_collision_wireframes (Color-coded 5-tier collision wireframes)
# ---------------------------------------------------------------------------
func run_capture_collision_wireframes() -> int:
	_town_builder.set_playable_active(false)
	_town_builder.set_world_visible(true)
	_lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	_town_builder.links_builder.set_stop_immediate(1)
	_town_builder.player_controller.set_hud_visible(false)
	_town_builder.player_controller.set_key_hud_visible(false)
	if _town_builder.interaction_manager != null:
		_town_builder.interaction_manager.hide_all_interaction_ui()

	_build_wireframe_overlay()
	_build_wireframe_legend_hud()

	var shots := [
		{"file": "collision_0m.png",  "pos": Vector3(-16.0, 14.5, 56.0), "tgt": Vector3(-12.0, 1.5, 29.0),  "fov": 56.0},
		{"file": "collision_12m.png", "pos": Vector3(-52.0, 26.5, 22.0), "tgt": Vector3(-22.0, 12.5, -2.0), "fov": 58.0},
		{"file": "collision_24m.png", "pos": Vector3(-14.0, 41.0, 22.0), "tgt": Vector3(2.0, 24.0, -10.0),  "fov": 56.0},
		{"file": "collision_34m.png", "pos": Vector3(46.0, 46.0, -18.0), "tgt": Vector3(26.5, 34.0, -40.0), "fov": 54.0},
		{"file": "collision_46m.png", "pos": Vector3(24.0, 56.0, -34.0), "tgt": Vector3(4.0, 43.0, -50.0),  "fov": 55.0},
	]
	var saved := 0
	for sh in shots:
		_hero_cam.global_position = sh["pos"] as Vector3
		_hero_cam.look_at(sh["tgt"] as Vector3, Vector3.UP)
		_hero_cam.fov = float(sh["fov"])
		_hero_cam.current = true
		_lighting_rig.sync_sky_camera_dir(_hero_cam.global_position, sh["tgt"] as Vector3)
		for _i in range(6):
			_town_builder.update_animations(DT)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if _save_viewport_png(_qa_dir().path_join(str(sh["file"]))):
			saved += 1

	_cleanup_wireframe_overlay()
	print("[R21 WIREFRAMES] saved=%d/5 -> %s" % [saved, _qa_dir()])
	return 0 if saved == 5 else 1


func _build_wireframe_overlay() -> void:
	_cleanup_wireframe_overlay()
	_wireframe_root = Node3D.new()
	_wireframe_root.name = "R21CollisionWireframeOverlay"
	_town_builder.add_child(_wireframe_root)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var cb := _town_builder.collision_builder
	var lb := _town_builder.links_builder
	var im := _town_builder.interaction_manager

	var col_walk := Color(0.16, 0.96, 0.36, 0.85)
	var col_step := Color(0.16, 0.88, 1.00, 0.92)
	var col_bld := Color(1.00, 0.24, 0.20, 0.88)
	var col_bevel := Color(1.00, 0.34, 0.95, 0.96)
	var col_rail := Color(1.00, 0.88, 0.14, 0.86)
	var col_prop := Color(1.00, 0.56, 0.16, 0.88)
	var col_npc := Color(0.32, 0.65, 1.00, 0.95)

	var imesh := ImmediateMesh.new()
	imesh.surface_begin(Mesh.PRIMITIVE_LINES)

	var draw_body := func(body: Node3D, base_col: Color, skip_terrain: bool):
		if body == null:
			return
		for ch in body.get_children():
			if not (ch is CollisionShape3D):
				continue
			var cs := ch as CollisionShape3D
			var cname := str(cs.name)
			if skip_terrain and (cname.begins_with("RockCore") or cname.begins_with("CliffBox") or cname.begins_with("HarborRiverbed") or cname.begins_with("Fnd_")):
				continue
			var col := base_col
			if "Bevel" in cname or "Flare" in cname or "Cap" in cname:
				col = col_bevel
			_draw_wire_shape(imesh, cs.shape, cs.global_transform, col)

	draw_body.call(cb.get_walkable_body(), col_walk, false)
	draw_body.call(cb.get_stair_ramps_body(), col_step, false)
	draw_body.call(cb.get_buildings_body(), col_bld, true)
	draw_body.call(cb.get_guardrail_body(), col_rail, false)
	draw_body.call(cb.get_solid_body(), col_prop, true)
	if lb != null and lb.elevator_car_body != null:
		for ch in lb.elevator_car_body.get_children():
			if ch is CollisionShape3D:
				_draw_wire_shape(imesh, (ch as CollisionShape3D).shape, (ch as CollisionShape3D).global_transform, col_walk)
	if im != null:
		for nd_v in im.spawned_npcs:
			var nb := (nd_v as Dictionary).get("body", null) as CharacterBody3D
			if nb != null:
				_add_wire_cyl(imesh, Transform3D(Basis.IDENTITY, nb.global_position + Vector3(0.0, 0.75, 0.0)), 0.30, 0.75, col_npc)

	imesh.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = imesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wireframe_root.add_child(mi)


func _draw_wire_shape(imesh: ImmediateMesh, shp: Shape3D, xf: Transform3D, col: Color) -> void:
	if shp is BoxShape3D:
		_add_wire_box(imesh, xf, (shp as BoxShape3D).size * 0.5, col)
	elif shp is CylinderShape3D:
		var cy := shp as CylinderShape3D
		_add_wire_cyl(imesh, xf, cy.radius, cy.height * 0.5, col)
	elif shp is CapsuleShape3D:
		var cap := shp as CapsuleShape3D
		_add_wire_cyl(imesh, xf, cap.radius, cap.height * 0.5, col)
	elif shp is ConvexPolygonShape3D:
		_add_wire_convex_prism(imesh, xf, (shp as ConvexPolygonShape3D).points, col)


func _add_wire_box(im: ImmediateMesh, xf: Transform3D, he: Vector3, col: Color) -> void:
	var pts: Array[Vector3] = [
		xf * Vector3(-he.x, -he.y, -he.z), xf * Vector3(he.x, -he.y, -he.z),
		xf * Vector3(he.x, -he.y, he.z),   xf * Vector3(-he.x, -he.y, he.z),
		xf * Vector3(-he.x, he.y, -he.z),  xf * Vector3(he.x, he.y, -he.z),
		xf * Vector3(he.x, he.y, he.z),    xf * Vector3(-he.x, he.y, he.z),
	]
	for e in [[0,1],[1,2],[2,3],[3,0],[4,5],[5,6],[6,7],[7,4],[0,4],[1,5],[2,6],[3,7]]:
		im.surface_set_color(col); im.surface_add_vertex(pts[int(e[0])])
		im.surface_set_color(col); im.surface_add_vertex(pts[int(e[1])])


func _add_wire_cyl(im: ImmediateMesh, xf: Transform3D, rad: float, half_h: float, col: Color) -> void:
	const SEGS := 12
	for i in range(SEGS):
		var a0 := float(i) / float(SEGS) * TAU
		var a1 := float(i + 1) / float(SEGS) * TAU
		var p0b := xf * Vector3(cos(a0) * rad, -half_h, sin(a0) * rad)
		var p1b := xf * Vector3(cos(a1) * rad, -half_h, sin(a1) * rad)
		var p0t := xf * Vector3(cos(a0) * rad, half_h, sin(a0) * rad)
		var p1t := xf * Vector3(cos(a1) * rad, half_h, sin(a1) * rad)
		im.surface_set_color(col); im.surface_add_vertex(p0b)
		im.surface_set_color(col); im.surface_add_vertex(p1b)
		im.surface_set_color(col); im.surface_add_vertex(p0t)
		im.surface_set_color(col); im.surface_add_vertex(p1t)
		if i % 3 == 0:
			im.surface_set_color(col); im.surface_add_vertex(p0b)
			im.surface_set_color(col); im.surface_add_vertex(p0t)


func _add_wire_convex_prism(im: ImmediateMesh, xf: Transform3D, pts: PackedVector3Array, col: Color) -> void:
	var n2 := pts.size() / 2
	if n2 < 3:
		return
	for i in range(n2):
		var j := (i + 1) % n2
		var b0 := xf * pts[i * 2]
		var t0 := xf * pts[i * 2 + 1]
		var b1 := xf * pts[j * 2]
		var t1 := xf * pts[j * 2 + 1]
		im.surface_set_color(col); im.surface_add_vertex(b0)
		im.surface_set_color(col); im.surface_add_vertex(b1)
		im.surface_set_color(col); im.surface_add_vertex(t0)
		im.surface_set_color(col); im.surface_add_vertex(t1)
		im.surface_set_color(col); im.surface_add_vertex(b0)
		im.surface_set_color(col); im.surface_add_vertex(t0)


func _build_wireframe_legend_hud() -> void:
	_wireframe_hud = CanvasLayer.new()
	_wireframe_hud.layer = 18
	_town_builder.add_child(_wireframe_hud)
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, 0.85)
	sb.border_color = Color("#E0BD68")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	_wireframe_hud.add_child(panel)
	var lbl := Label.new()
	lbl.text = "绿: 合并连续地面 | 青: 逐级台阶 | 红: 建筑墙段(避开屋檐)\n洋红: 圆角倒角/凹角导流/八字口 | 黄: 连续护栏 | 橙: 道具与细柱 | 蓝: NPC"
	lbl.add_theme_color_override("font_color", Color("#F8F0DE"))
	lbl.add_theme_font_size_override("font_size", 14)
	panel.add_child(lbl)


func _cleanup_wireframe_overlay() -> void:
	if _wireframe_root != null and is_instance_valid(_wireframe_root):
		_wireframe_root.queue_free()
	_wireframe_root = null
	if _wireframe_hud != null and is_instance_valid(_wireframe_hud):
		_wireframe_hud.queue_free()
	_wireframe_hud = null


# ---------------------------------------------------------------------------
# 6. profile_smoothness_60s (Real GPU 1920x1080 60s full-city frame time profiling)
# ---------------------------------------------------------------------------
func _build_smoothness_waypoints() -> Array[Dictionary]:
	return [
		{"kind": "walk", "speed": 6.2, "pts": [
			Vector3(-4.0, 0.25, 36.0), Vector3(-14.0, 0.25, 35.0), Vector3(-28.0, 0.25, 35.0),
			Vector3(-34.0, 0.25, 29.0), Vector3(-28.0, 0.25, 35.0), Vector3(-14.0, 0.25, 35.0),
			Vector3(4.0, 0.25, 38.0), Vector3(24.0, 0.25, 26.0), Vector3(34.0, 0.25, 19.0),
			Vector3(34.0, 0.25, 12.0),
		]},
		{"kind": "elev", "stop_idx": 2},
		{"kind": "walk", "speed": 6.4, "pts": [
			Vector3(28.0, 24.0, 12.0), Vector3(16.0, 24.0, 8.0), Vector3(-2.0, 24.0, 2.0),
			Vector3(-15.0, 24.0, -10.0), Vector3(-24.5, 24.0, -18.0),
			Vector3(-24.5, 18.25, -32.0), Vector3(-29.0, 18.25, -32.0), Vector3(-29.0, 12.5, -18.0),
			Vector3(-27.0, 12.5, -14.2), Vector3(-32.5, 12.5, -10.0), Vector3(-50.0, 12.2, 4.0), Vector3(-32.5, 12.5, -10.0),
			Vector3(-27.0, 12.5, -14.2), Vector3(-29.0, 12.5, -18.0), Vector3(-29.0, 18.25, -32.0), Vector3(-24.5, 18.25, -32.0),
			Vector3(-24.5, 24.0, -18.0), Vector3(19.2, 24.0, -18.0), Vector3(19.2, 24.0, -31.0),
			Vector3(29.5, 29.0, -31.0), Vector3(41.2, 34.0, -31.0), Vector3(34.5, 34.0, -35.8),
			Vector3(16.5, 34.0, -35.8), Vector3(16.0, 34.0, -45.0), Vector3(2.0, 40.0, -45.0), Vector3(-6.0, 40.0, -52.2),
			Vector3(10.0, 46.0, -52.2),
		]},
	]


func _warmup_gpu(pc: R23PlayerTraversalController, lb: R23SummitAndLinksBuilder) -> void:
	pc.set_input_locked(true)
	lb.set_stop_immediate(0)
	for tk in ["0m", "+12m", "+24m", "+34m", "+46m"]:
		pc.teleport_to_tier(tk)
		for _f in range(14):
			_town_builder.update_animations(DT)
			await get_tree().process_frame
	pc.snap_player_and_camera(Vector3(-4.0, 0.25, 36.0), 180.0, 180.0, -14.0, 6.2)
	for _f2 in range(10):
		await get_tree().process_frame
	pc.set_input_locked(false)


func run_profile_smoothness_60s() -> int:
	var pc := _town_builder.player_controller
	var lb := _town_builder.links_builder
	_town_builder.set_world_visible(true)
	_lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	pc.set_active(true)
	pc.set_hud_visible(false)
	pc.set_key_hud_visible(false)
	if _town_builder.interaction_manager != null:
		_town_builder.interaction_manager.hide_all_interaction_ui()

	await _warmup_gpu(pc, lb)

	var route := _build_smoothness_waypoints()
	var seg_idx := 0
	var wp_idx := 0
	var frame_ms_list: Array[float] = []
	var elapsed := 0.0
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us

	while elapsed < 60.0:
		var seg := route[seg_idx % route.size()]
		var skind := str(seg["kind"])
		if skind == "walk":
			var pts := seg["pts"] as Array
			if wp_idx >= pts.size():
				seg_idx += 1
				wp_idx = 0
				if seg_idx >= route.size():
					seg_idx = 0
					lb.set_stop_immediate(0)
					pc.snap_player_and_camera(Vector3(-4.0, 0.25, 36.0), 180.0, 180.0, -14.0, 6.2)
				continue
			var tgt := pts[wp_idx] as Vector3
			var ap := pc.player_body.global_position
			var horiz := Vector2(tgt.x - ap.x, tgt.z - ap.z)
			if horiz.length() < 0.70 and absf(tgt.y - ap.y) < 1.8:
				wp_idx += 1
			else:
				var d3 := Vector3(horiz.x, 0.0, horiz.y).normalized()
				pc.set_scripted_keys(true, {"Shift": float(seg["speed"]) > 6.5}, d3, true, float(seg["speed"]))
				pc.steer_camera_yaw(rad_to_deg(atan2(-d3.x, -d3.z)), DT, 2.5)
		elif skind == "elev":
			pc.set_scripted_keys(true, {}, Vector3.ZERO, true, 0.0)
			var s_idx := int(seg["stop_idx"])
			lb.move_to_stop(s_idx)
			if not lb.is_elevator_moving() and lb.get_current_stop_idx() == s_idx:
				seg_idx += 1
				wp_idx = 0

		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt_ms := float(now_us - prev_us) / 1000.0
		prev_us = now_us
		elapsed = float(now_us - start_us) / 1000000.0
		frame_ms_list.append(dt_ms)

	pc.set_scripted_keys(false)

	var sorted := frame_ms_list.duplicate()
	sorted.sort()
	var n := sorted.size()
	var sum_ms := 0.0
	var spikes_33 := 0
	var spikes_50 := 0
	for v in frame_ms_list:
		sum_ms += v
		if v > 33.33:
			spikes_33 += 1
		if v > 50.0:
			spikes_50 += 1

	var avg_ms := sum_ms / maxf(1.0, float(n))
	var avg_fps := 1000.0 / maxf(0.01, avg_ms)
	var low_1pct_count := maxi(1, int(ceil(float(n) * 0.01)))
	var low_1pct_sum := 0.0
	for i in range(n - low_1pct_count, n):
		low_1pct_sum += float(sorted[i])
	var low_1pct_ms := low_1pct_sum / float(low_1pct_count)
	var low_1pct_fps := 1000.0 / maxf(0.01, low_1pct_ms)
	var p95 := float(sorted[mini(n - 1, int(float(n) * 0.95))]) if n > 0 else 0.0
	var p99 := float(sorted[mini(n - 1, int(float(n) * 0.99))]) if n > 0 else 0.0
	var max_ms := float(sorted[n - 1]) if n > 0 else 0.0

	var csv_lines: Array[String] = ["frame,frame_ms"]
	for i in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f" % [i, frame_ms_list[i]])
	var f_csv := FileAccess.open(_qa_dir().path_join("smoothness_frame_times_60s.csv"), FileAccess.WRITE)
	if f_csv != null:
		f_csv.store_string("\n".join(csv_lines) + "\n")
		f_csv.close()

	var summary := {
		"mode": "profile_smoothness_60s",
		"resolution": "1920x1080",
		"frames": n,
		"duration_sec": snappedf(elapsed, 0.01),
		"avg_fps": snappedf(avg_fps, 0.1),
		"low_1pct_fps": snappedf(low_1pct_fps, 0.1),
		"avg_frame_ms": snappedf(avg_ms, 0.01),
		"p95_frame_ms": snappedf(p95, 0.01),
		"p99_frame_ms": snappedf(p99, 0.01),
		"max_frame_ms": snappedf(max_ms, 0.01),
		"spikes_over_33ms": spikes_33,
		"spikes_over_50ms": spikes_50,
	}
	_write_json(_qa_dir().path_join("smoothness_profile_60s.json"), summary)
	print("[R21 PROFILE_60S] frames=%d avg_fps=%.1f 1pct_low=%.1f avg=%.2fms p95=%.2fms p99=%.2fms max=%.2fms >33ms=%d" % [
		n, avg_fps, low_1pct_fps, avg_ms, p95, p99, max_ms, spikes_33
	])
	return 0


# ---------------------------------------------------------------------------
# 7. record_human_2min (Exact 120.0s @ 30fps = 3,600 frames continuous gameplay)
# ---------------------------------------------------------------------------
func run_record_human_2min() -> int:
	var pc := _town_builder.player_controller
	var lb := _town_builder.links_builder
	var im := _town_builder.interaction_manager
	var frames_dir := _scratch_dir("r21_human_2min_frames")

	_town_builder.set_world_visible(true)
	_lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	pc.set_active(true)
	pc.set_hud_visible(true)
	pc.set_key_hud_visible(true)

	await _warmup_gpu(pc, lb)

	# Pre-position elevator at 0m ready for our arrival from the harbor!
	# Enable deterministic 1.0x 60Hz manual physics (2 substeps per 30fps video frame) without duplicate wall-clock physics_process ticks
	pc.set_manual_physics_only(true)
	_town_builder.set_physics_process(false)
	lb.set_stop_immediate(0)
	pc.snap_player_and_camera(Vector3(-9.5, 24.0, 5.0), 140.0, 140.0, -14.5, 6.2)

	const VIDEO_FPS := 30
	const TOTAL_FRAMES := 3600 # exact 120.00 seconds!
	var state := {
		"frames_dir": frames_dir,
		"fidx": 0,
		"total_frames": TOTAL_FRAMES,
		"keyframes": [],
		"pc": pc,
		"lb": lb,
		"im": im,
	}

	# --- ACT I (0s..13s): +24m Plaza Awning, Wall Slide, Pavilion, Eaves, Alley, Jump ---
	pc.set_key_hud_action("广场遮阳篷下穿行 & 护栏贴墙滑行")
	await _rec_walk_to(state, Vector3(-14.8, 24.0, 9.5), false, 95, 0.55)
	await _rec_walk_to(state, Vector3(-14.3, 24.0, 8.2), false, 60, 0.45) # right under red-white awning canopy
	await _rec_idle_wait(state, 25, "+24m 市场遮阳篷下方无阻穿行")
	_mark_kf(state, "01_awning_canopy", "+24m 市场遮阳篷下方穿梭")
	await _rec_walk_to(state, Vector3(-10.5, 24.0, 11.9), false, 90, 0.55)
	await _rec_wall_slide_demo(state, Vector3(-2.5, 24.0, 11.9), Vector3(0.89, 0.0, 0.45), 85, "30° 贴合护栏墙面滑行")
	_mark_kf(state, "02_wall_slide", "+24m 护栏贴墙滑行 & 斜撞拐角")

	pc.set_key_hud_action("穿行凉亭与钻入屋檐阴影 + 穿行建筑小巷")
	await _rec_walk_to(state, Vector3(-11.0, 24.0, 4.0), true, 95, 0.70)
	await _rec_jump_move(state, Vector3(-0.3, 0.0, -0.95).normalized(), 20, "+24m 广场跳跃验证台阶抬步安全")
	await _rec_walk_to(state, Vector3(-15.5, 24.0, -9.2), true, 100, 0.55) # under DecorPavilionNW
	await _rec_walk_to(state, Vector3(-16.2, 24.0, -10.8), false, 45, 0.45)
	await _rec_walk_to(state, Vector3(-14.6, 24.0, -23.6), true, 95, 0.50) # under b_house_01 SW eave overhang!
	await _rec_idle_wait(state, 20, "屋檐下方顺畅站立不卡顶")
	await _rec_walk_to(state, Vector3(-10.5, 24.0, -22.2), false, 65, 0.45) # slide along b_house_01 wall & corner
	_mark_kf(state, "03_eaves_alley", "+24m 钻入屋檐下 & 贴建筑墙角滑过")
	await _rec_walk_to(state, Vector3(-7.0, 24.0, -26.5), true, 65, 0.55)  # through alley between house 01 & 02
	await _rec_walk_to(state, Vector3(-6.2, 24.0, -20.5), true, 65, 0.55)
	print("  [2MIN_ACT I done] frame=%d pos=%s" % [int(state["fidx"]), str(pc.player_body.global_position)])

	# --- ACT II (13s..30s): Interior Cutaway Door -> Weapon Shop -> Mayor Morris Dialogue ---
	pc.set_key_hud_action("按 [E] 进入酒馆室内展示切墙视角")
	await _rec_walk_to(state, Vector3(-0.65, 24.0, -21.5), false, 75, 0.65)
	await _rec_press_e(state, 18) # enter tavern interior
	await _rec_walk_to(state, Vector3(0.0, -80.0, 1.5), false, 65, 0.55)
	await _rec_orbit_wait(state, 65, 2.2, "室内视角旋转：墙体自动切墙透视")
	_mark_kf(state, "04_interior_cutaway", "酒馆切墙室内探索")
	await _rec_walk_to(state, Vector3(-1.20, -80.0, 5.5), false, 65, 0.65)
	await _rec_press_e(state, 18) # exit interior back to +24m plaza

	pc.set_key_hud_action("按 [E] 打开广场露台商店并浏览")
	await _rec_walk_to(state, Vector3(15.2, 24.0, 3.2), true, 145, 0.65)
	await _rec_press_e(state, 18) # open shop UI
	await _rec_idle_wait(state, 55, "打开商店面板购买补给")
	_mark_kf(state, "05_shop_ui", "商店界面交互")
	im.close_active_ui()
	await _rec_idle_wait(state, 12, "关闭商店前往喷泉广场")

	pc.set_key_hud_action("按 [E] 与莫里斯镇长对话")
	await _rec_walk_to(state, Vector3(-2.6, 24.0, 0.8), true, 105, 0.65)
	await _rec_press_e(state, 18) # trigger Morris dialogue
	await _rec_idle_wait(state, 24, "莫里斯对话")
	im.advance_dialogue() # advance to Morris portrait frame
	await _rec_idle_wait(state, 55, "莫里斯剧情对话头像窗口")
	_mark_kf(state, "06_morris_dialogue", "与镇长莫里斯对话")
	im.close_active_ui()
	await _rec_idle_wait(state, 12, "结束对话准备下山")
	print("  [2MIN_ACT II done] frame=%d pos=%s" % [int(state["fidx"]), str(pc.player_body.global_position)])

	# --- ACT III (30s..51s): Walk down stairs +24m->+12m -> +12m Gatehouse Archway -> 7-Arch Bridge -> Back out Archway ---
	pc.set_key_hud_action("步行走下逐级台阶 (+24m -> +18m -> +12m)")
	await _rec_walk_to(state, Vector3(-15.0, 24.0, -8.0), true, 95, 0.70)
	await _rec_walk_to(state, Vector3(-23.5, 24.0, -18.5), true, 90, 0.65)
	await _rec_walk_to(state, Vector3(-24.5, 24.0, -20.0), false, 45, 0.55)
	await _rec_walk_to(state, Vector3(-24.5, 18.25, -31.8), false, 120, 0.60)
	_mark_kf(state, "07_stairs_descent", "逐级踏步走下石阶 (+24m->+12m)")
	await _rec_walk_to(state, Vector3(-29.0, 18.25, -31.8), false, 65, 0.55)
	await _rec_walk_to(state, Vector3(-29.0, 12.5, -19.5), false, 125, 0.60)

	pc.set_key_hud_action("穿行 +12m 山门石拱门洞 & 七孔长桥中央大道")
	await _rec_walk_to(state, Vector3(-27.0, 12.5, -14.2), true, 55, 0.65) # East forecourt mouth of archway!
	await _rec_walk_to(state, Vector3(-32.5, 12.5, -10.0), true, 60, 0.65) # Dead-center of gatehouse arch!
	await _rec_walk_to(state, Vector3(-46.5, 12.3, 0.6), true, 105, 0.75)   # Bridge centerline clear of wagons!
	await _rec_idle_wait(state, 25, "+12m 七孔石拱长桥观山谷瀑布")
	_mark_kf(state, "08_gatehouse_bridge", "穿行七孔长桥与山门石拱门洞")
	await _rec_walk_to(state, Vector3(-32.5, 12.5, -10.0), true, 105, 0.65) # Return straight through archway!
	await _rec_walk_to(state, Vector3(-27.0, 12.5, -14.2), true, 60, 0.65)  # Clear East side of archway!
	await _rec_walk_to(state, Vector3(-27.0, 12.5, 18.0), true, 155, 0.75)  # Straight down WestPromenade
	await _rec_walk_to(state, Vector3(-11.5, 12.5, 18.0), true, 95, 0.70)  # North of SouthTerr_S_StairN & MidCrate_3
	await _rec_walk_to(state, Vector3(-11.5, 12.5, 22.8), false, 55, 0.55)
	print("  [2MIN_ACT III done] frame=%d pos=%s" % [int(state["fidx"]), str(pc.player_body.global_position)])

	# --- ACT IV (51s..74s): Stairs +12m->0m -> ArchBridge0m -> Waterwheel -> 0m Elevator ---
	pc.set_key_hud_action("步行走下逐级石阶到达 0m 河港码头")
	await _rec_walk_to(state, Vector3(-14.0, 12.5, 23.0), false, 45, 0.55)
	await _rec_walk_to(state, Vector3(-25.5, 6.25, 23.0), false, 125, 0.60)
	await _rec_walk_to(state, Vector3(-25.5, 6.25, 26.2), false, 55, 0.55)
	await _rec_walk_to(state, Vector3(-13.5, 0.25, 26.2), false, 125, 0.60)

	pc.set_key_hud_action("跨过 0m 单孔石拱桥看 16 叶水车")
	await _rec_walk_to(state, Vector3(-12.0, 0.25, 35.0), true, 65, 0.65)
	await _rec_walk_to(state, Vector3(-28.5, 0.25, 35.0), true, 95, 0.70) # over 0m arch bridge!
	await _rec_walk_to(state, Vector3(-32.6, 0.25, 35.0), false, 55, 0.65)  # west of WestMill canal rail!
	await _rec_walk_to(state, Vector3(-32.6, 0.25, 24.5), true, 75, 0.65)  # overlook spinning waterwheel!
	await _rec_idle_wait(state, 40, "0m 河港水车与磨坊")
	_mark_kf(state, "09_harbor_waterwheel", "0m 河港跨拱桥观旋转水车")

	pc.set_key_hud_action("返回东码头走向 0m 崖壁升降梯")
	await _rec_walk_to(state, Vector3(-32.6, 0.25, 35.0), true, 75, 0.65)
	await _rec_walk_to(state, Vector3(-12.0, 0.25, 35.0), true, 110, 0.70)
	await _rec_walk_to(state, Vector3(18.0, 0.25, 37.2), true, 145, 0.80) # clear south of harbor_warehouse_east!
	await _rec_walk_to(state, Vector3(22.0, 0.25, 30.5), true, 60, 0.75)
	await _rec_walk_to(state, Vector3(34.0, 0.25, 26.0), true, 80, 0.75)
	await _rec_walk_to(state, Vector3(34.0, 0.25, 20.0), true, 55, 0.65)
	await _rec_walk_to(state, Vector3(34.0, 0.25, 12.2), false, 85, 0.45)
	print("  [2MIN_ACT IV done] frame=%d pos=%s" % [int(state["fidx"]), str(pc.player_body.global_position)])

	# --- ACT V (74s..81s): Ride real Elevator 0m -> +24m ---
	pc.set_key_hud_action("按 [E] 选层乘坐机械升降梯 0m -> +24m")
	await _rec_press_e(state, 18) # opens floor picker!
	await _rec_idle_wait(state, 24, "升降梯选层菜单：选择前往 +24m")
	im.select_elevator_stop(2) # +24m!
	for _el in range(300):
		await _rec_capture_step(state, {}, Vector3.ZERO, false, true, 0.0)
		pc.steer_camera_yaw(pc._cam_yaw_deg + 0.55, 1.0 / float(VIDEO_FPS), 30.0)
		if not lb.is_elevator_moving() and lb.get_current_stop_idx() == 2:
			break
	_mark_kf(state, "10_elevator_ride", "乘坐机械升降梯回到 +24m")
	await _rec_idle_wait(state, 18, "抵达 +24m 主广场")
	print("  [2MIN_ACT V done] frame=%d pos=%s" % [int(state["fidx"]), str(pc.player_body.global_position)])

	# --- ACT VI (81s..120s): Walk +24m -> +29m -> +34m Chapel -> +40m -> +46m Summit Windmill ---
	pc.set_key_hud_action("登阶前往 +34m 风铃圣堂与 +46m 巨风车观景台")
	await _run_act6_climb(state)
	var summit_pos := pc.player_body.global_position
	var act6_summit_ok := (summit_pos.y >= 45.5)
	_mark_kf(state, "11_summit_windmill_46m", "登顶 +46m 观景台仰望巨风车")
	print("  [2MIN_ACT VI done] frame=%d pos=%s summit_ok=%s" % [int(state["fidx"]), str(summit_pos), str(act6_summit_ok)])

	# Pad remaining frames cleanly up to exact 3,600 frames (120.0s) with scenic camera orbit at +46m summit!
	var rem := TOTAL_FRAMES - int(state["fidx"])
	if rem > 0:
		await _rec_orbit_wait(state, rem, 0.72, "+46m 山顶观景台全景环视")

	pc.set_manual_physics_only(false)
	_town_builder.set_physics_process(true)
	pc.set_scripted_keys(false)
	var total_recorded := int(state["fidx"])
	_write_json(_qa_dir().path_join("human_2min_meta.json"), {
		"mode": "record_human_2min",
		"fps": VIDEO_FPS,
		"total_frames": total_recorded,
		"duration_sec": snappedf(float(total_recorded) / float(VIDEO_FPS), 0.01),
		"frames_dir": frames_dir,
		"act6_summit_pos": [snappedf(summit_pos.x, 0.02), snappedf(summit_pos.y, 0.02), snappedf(summit_pos.z, 0.02)],
		"act6_summit_ok": act6_summit_ok,
		"keyframes": state["keyframes"],
	})
	print("[R21 RECORD_2MIN] frames=%d (%.2fs) keyframes=%d summit_y=%.2f ok=%s -> %s" % [
		total_recorded, float(total_recorded) / float(VIDEO_FPS), (state["keyframes"] as Array).size(),
		summit_pos.y, str(act6_summit_ok), frames_dir
	])
	return 0 if (total_recorded == TOTAL_FRAMES and act6_summit_ok) else 1


func _run_act6_climb(state: Dictionary) -> void:
	var pc := state["pc"] as R23PlayerTraversalController
	var wps: Array[Array] = [
		["east_elev_exit", Vector3(26.0, 24.0, 12.0), true, 65, 0.65],
		["plaza_center", Vector3(11.5, 24.0, 6.0), true, 105, 0.70],
		["plaza_north", Vector3(11.5, 24.0, -18.0), true, 150, 0.75],
		["east_lane_entry", Vector3(18.6, 24.0, -18.5), true, 60, 0.70],
		["oak_clear", Vector3(18.6, 24.0, -27.5), true, 75, 0.65],
		["chapel_approach_mid", Vector3(17.4, 24.0, -31.0), true, 50, 0.55],
		["stair_24_29_mouth", Vector3(20.5, 24.0, -31.0), false, 45, 0.55],
		["terrace_29m", Vector3(29.8, 29.0, -31.0), false, 125, 0.55],
		["apron_34m", Vector3(41.4, 34.0, -31.0), false, 140, 0.35],
		["chapel_plateau_e", Vector3(41.3, 34.0, -35.8), true, 55, 0.55],
		["chapel_front_e", Vector3(34.5, 34.0, -35.8), true, 60, 0.65],
		["chapel_front", Vector3(25.5, 34.0, -35.8), true, 70, 0.60],
	]
	for w in wps:
		await _rec_walk_to(state, w[1] as Vector3, bool(w[2]), int(w[3]), float(w[4]))
		print("    [ACT6_WP] %s f=%d pos=%s" % [str(w[0]), int(state["fidx"]), str(pc.player_body.global_position)])
	await _rec_idle_wait(state, 30, "+34m 风铃圣堂正门前驻足观赏")
	var wps2: Array[Array] = [
		["chapel_w_clear", Vector3(15.2, 34.0, -35.8), true, 75, 0.55],
		["stair_34_40_mouth", Vector3(15.2, 34.0, -45.0), true, 70, 0.50],
		["gallery_40m", Vector3(3.0, 40.0, -45.0), false, 135, 0.50],
		["gallery_nw", Vector3(-5.8, 40.0, -45.5), true, 65, 0.50],
		["stair_40_46_mouth", Vector3(-6.0, 40.0, -52.2), true, 55, 0.45],
		["summit_top", Vector3(6.0, 46.0, -52.2), false, 135, 0.45],
		["summit_deck_mid", Vector3(9.5, 46.0, -52.2), false, 50, 0.55],
		["summit_lookout", Vector3(11.8, 46.0, -53.8), false, 55, 0.55],
		["summit_windmill_view", Vector3(9.5, 46.0, -51.8), false, 50, 0.55],
	]
	for w in wps2:
		await _rec_walk_to(state, w[1] as Vector3, bool(w[2]), int(w[3]), float(w[4]))
		print("    [ACT6_WP] %s f=%d pos=%s" % [str(w[0]), int(state["fidx"]), str(pc.player_body.global_position)])
	# Face southwest toward Giant Windmill (-0.8, 41.0, -31.8) for open scenic summit shot
	pc.steer_camera_yaw(152.0, 1.0, 20.0)
	pc.player_body.rotation_degrees.y = -28.0
	await _rec_idle_wait(state, 18, "+46m 观景台仰望巨风车")


func run_verify_act6_climb() -> int:
	var pc := _town_builder.player_controller
	var lb := _town_builder.links_builder
	_town_builder.set_playable_active(false)
	pc.set_companions_visible(true)
	pc.set_hud_visible(false)
	pc.set_key_hud_visible(false)
	pc.set_manual_physics_only(true)
	_town_builder.set_physics_process(false)
	if lb != null:
		lb.set_stop_immediate(2)
	pc.snap_player_and_camera(Vector3(34.0, 24.0, 12.58), 180.0, 0.0, -14.0, 6.2)
	await get_tree().physics_frame

	var state := {
		"pc": pc,
		"im": _town_builder.interaction_manager,
		"fidx": 2413,
		"total_frames": 3600,
		"frames_dir": "",
		"save_frames": false,
		"keyframes": [],
	}
	await _run_act6_climb(state)
	pc.set_manual_physics_only(false)
	_town_builder.set_physics_process(true)
	pc.set_scripted_keys(false)
	var pos := pc.player_body.global_position
	var ok := (pos.y >= 45.5 and int(state["fidx"]) < 3600)
	print("[VERIFY_ACT6_CLIMB] ok=%s end_f=%d pos=%s" % [str(ok), int(state["fidx"]), str(pos)])
	return 0 if ok else 1


func _mark_kf(state: Dictionary, tag: String, desc: String) -> void:
	var pc := state["pc"] as R23PlayerTraversalController
	var fidx := maxi(0, int(state["fidx"]) - 1)
	var ks := pc.get_active_key_states()
	var active_keys: Array[String] = []
	for k in ["W", "A", "S", "D", "Shift", "Space", "E"]:
		if bool(ks.get(k, false)):
			active_keys.append(k)
	(state["keyframes"] as Array).append({
		"tag": tag,
		"desc": desc,
		"frame": fidx,
		"sec": snappedf(float(fidx) / 30.0, 0.1),
		"keys": "+".join(active_keys) if not active_keys.is_empty() else "IDLE",
		"tier": pc.get_tier_label(pc.player_body.global_position.y),
		"speed_mps": snappedf(pc.get_current_speed_mps(), 0.2),
	})


func _rec_capture_step(state: Dictionary, keys: Dictionary, wdir: Vector3, use_wdir: bool, lock_check: bool, spd_override: float = -1.0) -> void:
	if int(state["fidx"]) >= int(state["total_frames"]):
		return
	var pc := state["pc"] as R23PlayerTraversalController
	pc.set_scripted_keys(true, keys, wdir, use_wdir, spd_override)
	var save_f := bool(state.get("save_frames", true))
	var fidx := int(state["fidx"])
	if save_f:
		pc.queue_manual_physics_step(_town_builder, 2)
		var guard := 0
		while pc.has_pending_manual_physics_ticks() and guard < 24:
			guard += 1
			await get_tree().physics_frame
		_town_builder.update_animations(1.0 / 30.0)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save_viewport_jpg((state["frames_dir"] as String).path_join("frame_%04d.jpg" % fidx), 0.90)
	else:
		for _sub in range(2):
			_town_builder.step_physics_animations(1.0 / 60.0)
			pc.step_physics_manual(1.0 / 60.0, true)
		_town_builder.update_animations(1.0 / 30.0)
		if fidx % 60 == 0:
			await get_tree().physics_frame
	state["fidx"] = fidx + 1


func _rec_walk_to(state: Dictionary, target: Vector3, sprint: bool, max_frames: int, tol: float) -> void:
	var pc := state["pc"] as R23PlayerTraversalController
	var pb := pc.player_body
	for _k in range(max_frames):
		if int(state["fidx"]) >= int(state["total_frames"]):
			return
		var ap := pb.global_position
		var h := Vector2(target.x - ap.x, target.z - ap.z)
		if h.length() <= tol and absf(target.y - ap.y) < 1.8:
			return
		var d3 := Vector3(h.x, 0.0, h.y).normalized()
		var target_cam_yaw := rad_to_deg(atan2(-d3.x, -d3.z))
		pc.steer_camera_yaw(target_cam_yaw, 1.0 / 30.0, 2.8)
		await _rec_capture_step(state, {"Shift": sprint}, d3, true, true)


func _rec_wall_slide_demo(state: Dictionary, target: Vector3, fixed_dir: Vector3, frames_cnt: int, label_str: String) -> void:
	var pc := state["pc"] as R23PlayerTraversalController
	pc.set_key_hud_action(label_str)
	for _k in range(frames_cnt):
		if int(state["fidx"]) >= int(state["total_frames"]):
			return
		pc.steer_camera_yaw(rad_to_deg(atan2(-fixed_dir.x, -fixed_dir.z)), 1.0 / 30.0, 2.2)
		await _rec_capture_step(state, {"W": true, "D": true}, fixed_dir, true, true, WALK_SPEED)
		if pc.player_body.global_position.distance_to(target) < 0.6:
			break


func _rec_press_e(state: Dictionary, hold_frames: int) -> void:
	var im := state["im"] as R23TownInteractionManager
	for fi in range(hold_frames):
		if int(state["fidx"]) >= int(state["total_frames"]):
			return
		if fi == 3 and im != null:
			im.trigger_interact()
		await _rec_capture_step(state, {"E": fi < 10}, Vector3.ZERO, false, false)


func _rec_idle_wait(state: Dictionary, frames_cnt: int, label_str: String) -> void:
	var pc := state["pc"] as R23PlayerTraversalController
	pc.set_key_hud_action(label_str)
	for _k in range(frames_cnt):
		if int(state["fidx"]) >= int(state["total_frames"]):
			return
		await _rec_capture_step(state, {}, Vector3.ZERO, false, false)


func _rec_orbit_wait(state: Dictionary, frames_cnt: int, yaw_step_deg: float, label_str: String) -> void:
	var pc := state["pc"] as R23PlayerTraversalController
	pc.set_key_hud_action(label_str)
	for _k in range(frames_cnt):
		if int(state["fidx"]) >= int(state["total_frames"]):
			return
		pc.steer_camera_yaw(pc._cam_yaw_deg + yaw_step_deg, 1.0 / 30.0, 30.0)
		await _rec_capture_step(state, {}, Vector3.ZERO, false, false)


func _rec_jump_move(state: Dictionary, dir: Vector3, frames_cnt: int, label_str: String) -> void:
	var pc := state["pc"] as R23PlayerTraversalController
	pc.set_key_hud_action(label_str)
	var d3 := Vector3(dir.x, 0.0, dir.z).normalized()
	for fi in range(frames_cnt):
		if int(state["fidx"]) >= int(state["total_frames"]):
			return
		pc.steer_camera_yaw(rad_to_deg(atan2(-d3.x, -d3.z)), 1.0 / 30.0, 2.8)
		await _rec_capture_step(state, {"Space": fi < 5, "W": true}, d3, true, true)


func _tier_of_y(y: float) -> String:
	if y < 6.0: return "0m"
	elif y < 18.0: return "+12m"
	elif y < 29.5: return "+24m"
	elif y < 40.5: return "+34m"
	return "+46m"
