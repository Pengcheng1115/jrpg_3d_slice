extends Node
class_name C3QAVerifier

## Round 20 Stage 3: Section 4 Full Runtime, Collision, Smoothness & Demo Verifiers

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_NPC := 4
const LAYER_GUARDRAIL := 32

var _town_builder: Node = null
var _lighting_rig: Node = null
var _hero_cam: Camera3D = null
var _root_dir: String = ""
var _errors: Array[String] = []
var _wireframe_root: Node3D = null
var _demo_frame_idx: int = 0


func setup(town_builder: Node, lighting_rig: Node, hero_cam: Camera3D, root_dir: String) -> void:
	_town_builder = town_builder
	_lighting_rig = lighting_rig
	_hero_cam = hero_cam
	_root_dir = root_dir


func take_errors() -> Array[String]:
	var copy: Array[String] = _errors.duplicate()
	_errors.clear()
	return copy


func _ensure_dir(rel_dir: String) -> String:
	var full := _root_dir.path_join(rel_dir)
	DirAccess.make_dir_recursive_absolute(full)
	return full


func _write_json(path: String, payload: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_errors.append("Failed writing JSON: " + path)
		return
	f.store_string(JSON.stringify(payload, "  "))


func _save_viewport_png(path: String) -> bool:
	var vp := get_viewport()
	if vp == null:
		_errors.append("Null viewport saving " + path)
		return false
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		_errors.append("Empty viewport image for " + path)
		return false
	var err := img.save_png(path)
	if err != OK:
		_errors.append("save_png err=%d path=%s" % [err, path])
		return false
	print("[R20-S3][QA] Saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
	return true


func _save_viewport_jpg(path: String, quality: float = 0.92) -> bool:
	var vp := get_viewport()
	if vp == null:
		_errors.append("Null viewport saving " + path)
		return false
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		_errors.append("Empty viewport image for " + path)
		return false
	var err := img.save_jpg(path, quality)
	if err != OK:
		_errors.append("save_jpg err=%d path=%s" % [err, path])
		return false
	return true


func _probe_down_layer(world_pt: Vector3, max_dist: float, mask: int) -> Dictionary:
	var tc_v: Variant = _town_builder.get("traversal_controller")
	var tc := tc_v as Node3D
	if tc == null or not tc.is_inside_tree() or tc.get_world_3d() == null:
		return {}
	var space := tc.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		world_pt + Vector3(0.0, 0.55, 0.0),
		world_pt + Vector3(0.0, -max_dist, 0.0),
		mask
	)
	return space.intersect_ray(q)


func _check_core_solid_clip(body: CharacterBody3D, radius: float = 0.18) -> Array[String]:
	var out: Array[String] = []
	if body == null or not body.is_inside_tree() or body.get_world_3d() == null:
		return out
	var space := body.get_world_3d().direct_space_state
	var shp := SphereShape3D.new()
	shp.radius = radius
	var qp := PhysicsShapeQueryParameters3D.new()
	qp.shape = shp
	qp.transform = Transform3D(Basis.IDENTITY, body.global_position + Vector3(0.0, 0.72, 0.0))
	qp.collision_mask = LAYER_SOLID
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


# ---------------------------------------------------------------------------
# 1. verify_random_walk: 10,800 ticks/tier (3 min) across all 5 tiers
# ---------------------------------------------------------------------------
func run_verify_random_walk(win_info: Dictionary) -> void:
	var out_dir := _ensure_dir("deliverables/round20_stage3_fix")
	var tc_v: Variant = _town_builder.get("traversal_controller")
	var cb_v: Variant = _town_builder.get("collision_builder")
	var sb_v: Variant = _town_builder.get("summit_builder")
	var pb_v: Variant = _town_builder.get("plaza_builder")
	if not (tc_v is Node) or cb_v == null or sb_v == null:
		_errors.append("[verify_random_walk] Missing town controllers")
		return

	var tc := tc_v as Node
	var player_body: CharacterBody3D = tc.get("player_body") as CharacterBody3D
	var comps: Dictionary = tc.get("companions") as Dictionary
	tc.call("set_interactive_enabled", false)
	tc.call("set_actors_visible", true)
	tc.call("set_play_hud_visible", false)
	if sb_v.has_method("set_elevator_target_y"):
		sb_v.call("set_elevator_target_y", 12.56, true)

	var tier_spawns: Array[Dictionary] = [
		{"tier": "0m",   "pos": Vector3(-4.0, 0.25, 17.5)},
		{"tier": "+12m", "pos": Vector3(2.0,  12.50, 11.5)},
		{"tier": "+24m", "pos": Vector3(2.0,  24.00, -2.5)},
		{"tier": "+34m", "pos": Vector3(14.0, 34.00, -30.8)},
		{"tier": "+46m", "pos": Vector3(5.6,  46.00, -33.6)},
	]

	const TICKS_PER_TIER := 10800
	const DT := 1.0 / 60.0
	var charge_dirs: Array[Vector3] = [
		Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1),
		Vector3(0.707, 0, 0.707), Vector3(-0.707, 0, 0.707), Vector3(0.707, 0, -0.707), Vector3(-0.707, 0, -0.707),
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261123

	var total_falls := 0
	var total_stuck := 0
	var total_clips := 0
	var total_comp_roof_clip := 0
	var total_comp_overlap := 0
	var tier_reports: Array[Dictionary] = []

	for ts in tier_spawns:
		var tname := str(ts["tier"])
		var spawn: Vector3 = ts["pos"] as Vector3
		tc.call("teleport_trio", spawn, 15.0)
		await get_tree().physics_frame

		var falls := 0
		var stuck := 0
		var clips := 0
		var comp_rc := 0
		var comp_ov := 0
		var fall_samples: Array[Dictionary] = []
		var cur_dir := Vector3(1.0, 0.0, 0.0)
		var dir_ticks_left := 45
		var no_progress_ticks := 0
		var prev_pos := player_body.global_position
		var charge_phase_end := int(TICKS_PER_TIER * 0.35)

		for tick in range(TICKS_PER_TIER):
			var is_charging := (tick < charge_phase_end)
			var spd := 7.2
			var jump := false
			if is_charging:
				var c_idx := (tick / 90) % charge_dirs.size()
				cur_dir = charge_dirs[c_idx]
				if tick % 90 == 45:
					jump = true
			else:
				if dir_ticks_left <= 0:
					var ang := rng.randf_range(0.0, TAU)
					cur_dir = Vector3(cos(ang), 0.0, sin(ang))
					dir_ticks_left = rng.randi_range(35, 95)
				dir_ticks_left -= 1
				if rng.randf() < 0.008:
					jump = true

			_town_builder.call("step_physics_animations", DT)
			tc.call("step_qa_frame", cur_dir, spd, jump, DT)
			if tick % 30 == 0:
				await get_tree().physics_frame

			var ap := player_body.global_position
			var floor_hit := _probe_down_layer(ap, 6.0, LAYER_WALKABLE)
			if ap.y < -0.45 or floor_hit.is_empty():
				falls += 1
				if fall_samples.size() < 8:
					fall_samples.append({"tick": tick, "pos": [snappedf(ap.x, 0.01), snappedf(ap.y, 0.01), snappedf(ap.z, 0.01)], "vel_y": snappedf(player_body.velocity.y, 0.01)})
				print("[RANDOM_WALK][%s][FALL] tick=%d pos=%s vel=%s" % [tname, tick, str(ap), str(player_body.velocity)])
				tc.call("teleport_trio", spawn, 15.0)
				await get_tree().physics_frame
				prev_pos = player_body.global_position
				continue

			var clip_hits := _check_core_solid_clip(player_body, 0.17)
			if not clip_hits.is_empty():
				clips += 1
				print("[RANDOM_WALK][%s][CLIP] tick=%d pos=%s solid=%s" % [tname, tick, str(ap), str(clip_hits)])
				tc.call("teleport_trio", spawn, 15.0)
				await get_tree().physics_frame
				prev_pos = player_body.global_position
				continue

			# Stuck monitor ONLY outside intentional outward barrier charging
			if not is_charging:
				if ap.distance_to(prev_pos) < 0.015:
					no_progress_ticks += 1
					if no_progress_ticks >= 90:
						if player_body.is_on_wall():
							# Pushing into a valid wall or railing: steer cleanly away, not geometry trap
							cur_dir = -cur_dir.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
							dir_ticks_left = 40
							no_progress_ticks = 0
						else:
							stuck += 1
							print("[RANDOM_WALK][%s][STUCK] tick=%d pos=%s dir=%s" % [tname, tick, str(ap), str(cur_dir)])
							cur_dir = -cur_dir
							no_progress_ticks = 0
				else:
					no_progress_ticks = 0
			prev_pos = ap

			# Companions: roof/solid clip & inter-actor overlap
			var actor_pts: Array[Vector3] = [ap]
			for cid in comps.keys():
				var cd := comps[cid] as Dictionary
				var ch := cd.get("holder", null) as CharacterBody3D
				if ch == null:
					continue
				var cp := ch.global_position
				actor_pts.append(cp)
				var c_clips := _check_core_solid_clip(ch, 0.16)
				if not c_clips.is_empty() or cp.y < -0.45:
					comp_rc += 1
					print("[RANDOM_WALK][%s][COMP_CLIP] %s tick=%d pos=%s solid=%s" % [tname, str(cid), tick, str(cp), str(c_clips)])
					ch.global_position = ap
					ch.reset_physics_interpolation()
				elif cp.y > ap.y + 4.8:
					var c_floor := _probe_down_layer(cp, 1.8, LAYER_WALKABLE)
					var c_roof := _probe_down_layer(cp, 1.8, LAYER_SOLID)
					if c_floor.is_empty() and not c_roof.is_empty():
						comp_rc += 1
						print("[RANDOM_WALK][%s][COMP_ROOF] %s tick=%d pos=%s ap=%s" % [tname, str(cid), tick, str(cp), str(ap)])

			for ai in range(actor_pts.size()):
				for aj in range(ai + 1, actor_pts.size()):
					var pa := actor_pts[ai]
					var pb := actor_pts[aj]
					if Vector2(pa.x - pb.x, pa.z - pb.z).length() < 0.36 and absf(pa.y - pb.y) < 0.85:
						comp_ov += 1

		total_falls += falls
		total_stuck += stuck
		total_clips += clips
		total_comp_roof_clip += comp_rc
		total_comp_overlap += comp_ov
		tier_reports.append({
			"tier": tname,
			"ticks": TICKS_PER_TIER,
			"sim_minutes": 3.0,
			"falls": falls,
			"stuck": stuck,
			"clips": clips,
			"companion_roof_or_clip": comp_rc,
			"companion_overlap": comp_ov,
			"fall_samples": fall_samples,
		})
		print("[RANDOM_WALK][%s] falls=%d stuck=%d clips=%d comp_rc=%d comp_ov=%d" % [tname, falls, stuck, clips, comp_rc, comp_ov])

	var clearance: Dictionary = sb_v.call("compute_windmill_blade_min_clearance", pb_v) as Dictionary
	var min_clear := float(clearance.get("min_clearance_m", 0.0))
	var passed := (total_falls == 0 and total_stuck == 0 and total_clips == 0 and total_comp_roof_clip == 0 and total_comp_overlap == 0 and min_clear > 0.35)
	var report := {
		"mode": "verify_random_walk",
		"passed": passed,
		"ticks_per_tier": TICKS_PER_TIER,
		"total_ticks": TICKS_PER_TIER * tier_spawns.size(),
		"falls": total_falls,
		"stuck": total_stuck,
		"clips": total_clips,
		"companion_roof_or_clip": total_comp_roof_clip,
		"companion_overlap": total_comp_overlap,
		"windmill_blade_clearance": clearance,
		"tiers": tier_reports,
		"window": win_info,
	}
	_write_json(out_dir.path_join("random_walk_report.json"), report)
	print("[R20-S3][VERIFY_RANDOM_WALK] passed=%s falls=%d stuck=%d clips=%d comp_rc=%d comp_ov=%d blade_clear=%.2fm" % [
		str(passed), total_falls, total_stuck, total_clips, total_comp_roof_clip, total_comp_overlap, min_clear
	])
	if not passed:
		_errors.append("[verify_random_walk] Failed gate: falls=%d stuck=%d clips=%d comp_rc=%d comp_ov=%d blade=%.2f" % [
			total_falls, total_stuck, total_clips, total_comp_roof_clip, total_comp_overlap, min_clear
		])


# ---------------------------------------------------------------------------
# 2. verify_wall_ram: 4-dir 6.8m/s x 45 ticks on ALL solid entities + 8 NPCs
# ---------------------------------------------------------------------------
func run_verify_wall_ram(win_info: Dictionary) -> void:
	var out_dir := _ensure_dir("deliverables/round20_stage3_fix")
	var tc_v: Variant = _town_builder.get("traversal_controller")
	var cb_v: Variant = _town_builder.get("collision_builder")
	var im_v: Variant = _town_builder.get("interaction_manager")
	if not (tc_v is Node) or cb_v == null:
		_errors.append("[verify_wall_ram] Missing traversal_controller or collision_builder")
		return
	var tc := tc_v as Node
	var player_body: CharacterBody3D = tc.get("player_body") as CharacterBody3D
	tc.call("set_interactive_enabled", false)
	tc.call("set_actors_visible", true)
	tc.call("set_companions_visible", false)
	tc.call("set_play_hud_visible", false)

	var entities: Array[Dictionary] = []
	var reg_v: Variant = cb_v.get("registered_solid_entities")
	if reg_v is Array:
		for e_v in (reg_v as Array):
			if e_v is Dictionary:
				entities.append((e_v as Dictionary).duplicate())
	if im_v != null:
		var npcs_v: Variant = im_v.get("interactive_npcs")
		if npcs_v is Array:
			for n_v in (npcs_v as Array):
				if n_v is Dictionary:
					var nd := n_v as Dictionary
					entities.append({
						"id": "InteractiveNPC_" + str(nd.get("id", "npc")),
						"tier": str(nd.get("tier", "+24m")),
						"shape": "cylinder",
						"pos": (nd["pos"] as Vector3) + Vector3(0.0, 0.78, 0.0),
						"radius": float(nd.get("radius", 0.36)),
						"height": float(nd.get("height", 1.56)),
						"yaw": 0.0,
					})

	const DT := 1.0 / 60.0
	const RAM_TICKS := 45
	const RAM_SPEED := 6.8
	var dirs: Array[Dictionary] = [
		{"name": "+X", "dir": Vector3(1, 0, 0)},
		{"name": "-X", "dir": Vector3(-1, 0, 0)},
		{"name": "+Z", "dir": Vector3(0, 0, 1)},
		{"name": "-Z", "dir": Vector3(0, 0, -1)},
	]

	var total_clips := 0
	var total_dirs_tested := 0
	var results: Array[Dictionary] = []
	var md_lines: Array[String] = [
		"# 晨风镇全实体 4 方向碰撞冲撞验收清单 (verify_wall_ram)",
		"",
		"| # | 实体 ID | 层级 | 形状 | 实测方向 | 悬崖侧跳过 | 最大中心侵入 (m) | 结果 |",
		"| :--- | :--- | :--- | :--- | :--- | :--- | ---: | :--- |",
	]

	for ei in range(entities.size()):
		var ent := entities[ei]
		var eid := str(ent.get("id", "Entity_%d" % ei))
		var etier := str(ent.get("tier", "?"))
		var eshape := str(ent.get("shape", "box"))
		var epos: Vector3 = ent["pos"] as Vector3
		var eyaw := float(ent.get("yaw", 0.0))
		var yaw_rad := deg_to_rad(eyaw)

		var hx_raw := 0.5
		var hz_raw := 0.5
		var h_half_y := 1.0
		if eshape == "box":
			var sz: Vector3 = ent["size"] as Vector3
			hx_raw = sz.x * 0.5
			hz_raw = sz.z * 0.5
			h_half_y = sz.y * 0.5
		else:
			var rad := float(ent.get("radius", 0.4))
			hx_raw = rad
			hz_raw = rad
			h_half_y = float(ent.get("height", 1.6)) * 0.5

		var proj_hx := absf(cos(yaw_rad)) * hx_raw + absf(sin(yaw_rad)) * hz_raw
		var proj_hz := absf(sin(yaw_rad)) * hx_raw + absf(cos(yaw_rad)) * hz_raw
		var base_y := maxf(0.25, epos.y - h_half_y + 0.15)
		if eid.begins_with("PlazaHouse_") or eid == "CliffsideWindbellChapel":
			base_y = 24.05
		elif eid.begins_with("Harbor"):
			base_y = 0.25

		var tested_names: Array[String] = []
		var skipped_names: Array[String] = []
		var max_pen := 0.0
		var ent_clips := 0

		for ds in dirs:
			var dname := str(ds["name"])
			var dvec: Vector3 = ds["dir"] as Vector3
			var offset_dist := (proj_hx if absf(dvec.x) > 0.5 else proj_hz) + 0.78
			var probe_start := Vector3(epos.x - dvec.x * offset_dist, base_y, epos.z - dvec.z * offset_dist)
			var fl_hit := _probe_down_layer(probe_start, 3.2, LAYER_WALKABLE)
			if fl_hit.is_empty():
				skipped_names.append(dname)
				continue

			var hit_p := fl_hit["position"] as Vector3
			# Ensure entity vertically overlaps player capsule height at start floor
			var ent_bot := epos.y - h_half_y
			var ent_top := epos.y + h_half_y
			if hit_p.y + 1.4 < ent_bot or hit_p.y > ent_top + 0.2:
				skipped_names.append(dname)
				continue

			tested_names.append(dname)
			total_dirs_tested += 1
			player_body.global_position = hit_p + Vector3(0.0, 0.03, 0.0)
			player_body.velocity = Vector3.ZERO
			player_body.reset_physics_interpolation()
			await get_tree().physics_frame

			for tk in range(RAM_TICKS):
				tc.call("step_player_move", dvec, RAM_SPEED, false, DT)

				var ap := player_body.global_position
				if ap.y > ent_top - 0.15 or ap.y + 1.4 < ent_bot + 0.15:
					continue
				var rel := Vector2(ap.x - epos.x, ap.z - epos.z)
				var pen := 0.0
				if eshape == "box":
					var c := cos(-yaw_rad)
					var s := sin(-yaw_rad)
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
		var status_str := "PASS" if ent_clips == 0 else "CLIP(%d)" % ent_clips
		results.append({
			"id": eid,
			"tier": etier,
			"shape": eshape,
			"tested_dirs": tested_names,
			"skipped_dirs": skipped_names,
			"max_center_penetration_m": snappedf(max_pen, 0.001),
			"clips": ent_clips,
			"passed": ent_clips == 0,
		})
		md_lines.append("| %d | `%s` | %s | %s | %s | %s | %.3f | %s |" % [
			ei + 1, eid, etier, eshape,
			", ".join(tested_names) if not tested_names.is_empty() else "-",
			", ".join(skipped_names) if not skipped_names.is_empty() else "-",
			maxf(0.0, max_pen), status_str,
		])

	tc.call("set_companions_visible", true)
	var passed := (total_clips == 0 and entities.size() >= 10)
	_write_json(out_dir.path_join("wall_ram_report.json"), {
		"mode": "verify_wall_ram",
		"passed": passed,
		"total_entities": entities.size(),
		"total_dirs_tested": total_dirs_tested,
		"total_clips": total_clips,
		"entities": results,
		"window": win_info,
	})
	var f_md := FileAccess.open(out_dir.path_join("wall_ram_inventory.md"), FileAccess.WRITE)
	if f_md != null:
		f_md.store_string("\n".join(md_lines) + "\n")
	print("[R20-S3][VERIFY_WALL_RAM] passed=%s entities=%d dirs_tested=%d total_clips=%d" % [
		str(passed), entities.size(), total_dirs_tested, total_clips
	])
	if not passed:
		_errors.append("[verify_wall_ram] Failed: total_clips=%d" % total_clips)


# ---------------------------------------------------------------------------
# 3. capture_collision_wireframes (real GPU: 5 collider views + 2 beauty shots)
# ---------------------------------------------------------------------------
func _add_wire_box(im: ImmediateMesh, xf: Transform3D, half_ext: Vector3, col: Color) -> void:
	var pts: Array[Vector3] = [
		Vector3(-half_ext.x, -half_ext.y, -half_ext.z),
		Vector3( half_ext.x, -half_ext.y, -half_ext.z),
		Vector3( half_ext.x, -half_ext.y,  half_ext.z),
		Vector3(-half_ext.x, -half_ext.y,  half_ext.z),
		Vector3(-half_ext.x,  half_ext.y, -half_ext.z),
		Vector3( half_ext.x,  half_ext.y, -half_ext.z),
		Vector3( half_ext.x,  half_ext.y,  half_ext.z),
		Vector3(-half_ext.x,  half_ext.y,  half_ext.z),
	]
	for i in range(8):
		pts[i] = xf * pts[i]
	var edges: Array[Vector2i] = [
		Vector2i(0,1), Vector2i(1,2), Vector2i(2,3), Vector2i(3,0),
		Vector2i(4,5), Vector2i(5,6), Vector2i(6,7), Vector2i(7,4),
		Vector2i(0,4), Vector2i(1,5), Vector2i(2,6), Vector2i(3,7),
	]
	for e in edges:
		im.surface_set_color(col)
		im.surface_add_vertex(pts[e.x])
		im.surface_set_color(col)
		im.surface_add_vertex(pts[e.y])


func _add_wire_cyl(im: ImmediateMesh, xf: Transform3D, rad: float, half_h: float, col: Color) -> void:
	const SEGS := 12
	for i in range(SEGS):
		var a0 := float(i) / float(SEGS) * TAU
		var a1 := float(i + 1) / float(SEGS) * TAU
		var p0b := xf * Vector3(cos(a0) * rad, -half_h, sin(a0) * rad)
		var p1b := xf * Vector3(cos(a1) * rad, -half_h, sin(a1) * rad)
		var p0t := xf * Vector3(cos(a0) * rad,  half_h, sin(a0) * rad)
		var p1t := xf * Vector3(cos(a1) * rad,  half_h, sin(a1) * rad)
		for seg in [[p0b, p1b], [p0t, p1t]]:
			im.surface_set_color(col)
			im.surface_add_vertex(seg[0] as Vector3)
			im.surface_set_color(col)
			im.surface_add_vertex(seg[1] as Vector3)
		if i % 3 == 0:
			im.surface_set_color(col)
			im.surface_add_vertex(p0b)
			im.surface_set_color(col)
			im.surface_add_vertex(p0t)


func _build_collision_wireframe_overlay() -> Node3D:
	if _wireframe_root != null and is_instance_valid(_wireframe_root):
		_wireframe_root.queue_free()
	_wireframe_root = Node3D.new()
	_wireframe_root.name = "DebugCollisionWireframeOverlay"
	_town_builder.add_child(_wireframe_root)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = false

	var cb_v: Variant = _town_builder.get("collision_builder")
	var sb_v: Variant = _town_builder.get("summit_builder")
	var im_v: Variant = _town_builder.get("interaction_manager")
	var groups: Array[Dictionary] = []
	if cb_v != null:
		groups.append({"body": cb_v.get("walkable_body"), "col": Color(0.18, 0.96, 0.36, 0.85)})
		groups.append({"body": cb_v.get("solid_body"), "col": Color(1.0, 0.22, 0.22, 0.85)})
		groups.append({"body": cb_v.get("guardrail_body"), "col": Color(1.0, 0.88, 0.14, 0.85)})
		groups.append({"body": cb_v.get("villager_body"), "col": Color(0.24, 0.64, 1.0, 0.90)})
	if sb_v != null:
		groups.append({"body": sb_v.get("elevator_platform_body"), "col": Color(0.18, 0.96, 0.36, 0.95)})
		groups.append({"body": sb_v.get("_elevator_guard_body"), "col": Color(1.0, 0.88, 0.14, 0.90)})
		groups.append({"body": sb_v.get("_shaft_gates_body"), "col": Color(1.0, 0.88, 0.14, 0.90)})

	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for grp in groups:
		var root_node: Variant = grp["body"]
		var col: Color = grp["col"] as Color
		if not (root_node is Node3D):
			continue
		for ch in (root_node as Node3D).get_children():
			if ch is CollisionShape3D:
				var cs := ch as CollisionShape3D
				var shp := cs.shape
				if shp is BoxShape3D:
					_add_wire_box(mesh, cs.global_transform, (shp as BoxShape3D).size * 0.5, col)
				elif shp is CylinderShape3D:
					var cy := shp as CylinderShape3D
					_add_wire_cyl(mesh, cs.global_transform, cy.radius, cy.height * 0.5, col)
				elif shp is CapsuleShape3D:
					var cap := shp as CapsuleShape3D
					_add_wire_cyl(mesh, cs.global_transform, cap.radius, cap.height * 0.5, col)

	if im_v != null:
		var npcs_v: Variant = im_v.get("interactive_npcs")
		if npcs_v is Array:
			for n_v in (npcs_v as Array):
				var nd := n_v as Dictionary
				var np_pos := (nd["pos"] as Vector3) + Vector3(0.0, 0.78, 0.0)
				_add_wire_cyl(mesh, Transform3D(Basis.IDENTITY, np_pos), float(nd.get("radius", 0.36)), float(nd.get("height", 1.56)) * 0.5, Color(0.24, 0.64, 1.0, 0.95))
	mesh.surface_end()

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wireframe_root.add_child(mi)
	return _wireframe_root


func run_capture_collision_wireframes(win_info: Dictionary) -> void:
	var out_dir := _ensure_dir("deliverables/round20_stage3_fix")
	_town_builder.call("set_world_visible", true)
	_lighting_rig.call("apply_lighting_mode", "s3_golden_hour_3c")
	var sb_v: Variant = _town_builder.get("summit_builder")
	if sb_v != null:
		sb_v.call("set_elevator_target_y", 12.56, true)

	_build_collision_wireframe_overlay()

	var wf_shots: Array[Dictionary] = [
		{"file": "collision_0m.png",  "preset": "3c_harbor_closeup", "pos": Vector3(-5.0, 9.5, 31.0),  "tgt": Vector3(2.0, 2.2, 13.5),   "fov": 56.0},
		{"file": "collision_12m.png", "preset": "3b_cliff",          "pos": Vector3(-17.5, 22.0, 12.0), "tgt": Vector3(-6.0, 12.5, 1.5),  "fov": 58.0},
		{"file": "collision_24m.png", "preset": "3a_plaza",          "pos": Vector3(-12.8, 34.5, 15.5), "tgt": Vector3(1.5, 24.5, -5.0),  "fov": 55.0},
		{"file": "collision_34m.png", "preset": "3d_summit_closeup", "pos": Vector3(23.5, 37.5, -4.0),  "tgt": Vector3(13.5, 29.5, -24.0),"fov": 54.0},
		{"file": "collision_46m.png", "preset": "3d_summit_links",   "pos": Vector3(12.0, 50.0, -21.5), "tgt": Vector3(2.0, 42.5, -33.8), "fov": 55.0},
	]
	for ws in wf_shots:
		_lighting_rig.call("apply_camera_preset", str(ws["preset"]))
		_town_builder.call("set_horizon_for_preset", str(ws["preset"]))
		_hero_cam.global_position = ws["pos"] as Vector3
		_hero_cam.look_at(ws["tgt"] as Vector3, Vector3.UP)
		_hero_cam.fov = float(ws["fov"])
		_hero_cam.current = true
		for _i in range(12):
			_town_builder.call("update_animations", 1.0 / 60.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save_viewport_png(out_dir.path_join(str(ws["file"])))

	# Remove wireframe overlay for normal beauty visual shots
	if _wireframe_root != null and is_instance_valid(_wireframe_root):
		_wireframe_root.queue_free()
		_wireframe_root = null
	await get_tree().process_frame

	var beauty_shots: Array[Dictionary] = [
		{"file": "visual_cliffs_waterfall.png", "preset": "3b_cliff",        "pos": Vector3(16.5, 14.2, 27.5), "tgt": Vector3(15.5, 9.2, 6.5),   "fov": 54.0},
		{"file": "visual_summit_tower.png",     "preset": "3d_summit_links", "pos": Vector3(18.5, 42.0, -10.5),"tgt": Vector3(3.5, 34.5, -29.5), "fov": 55.0},
	]
	for bs in beauty_shots:
		_lighting_rig.call("apply_camera_preset", str(bs["preset"]))
		_town_builder.call("set_horizon_for_preset", str(bs["preset"]))
		_hero_cam.global_position = bs["pos"] as Vector3
		_hero_cam.look_at(bs["tgt"] as Vector3, Vector3.UP)
		_hero_cam.fov = float(bs["fov"])
		_hero_cam.current = true
		for _i in range(20):
			_town_builder.call("update_animations", 1.0 / 60.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save_viewport_png(out_dir.path_join(str(bs["file"])))

	_write_json(out_dir.path_join("wireframe_capture_meta.json"), {"mode": "capture_collision_wireframes", "window": win_info})


# ---------------------------------------------------------------------------
# 4. profile_smoothness_60s & record_smoothness_60s (real GPU, warmed up!)
# ---------------------------------------------------------------------------
func _build_smoothness_tour_route() -> Array[Dictionary]:
	# Continuous full-city traversal segments + real elevator rides covering 0m -> +46m -> +12m cleanly with zero teleports!
	return [
		{"kind": "walk", "speed": 4.8, "pts": [
			Vector3(-4.0, 0.25, 17.5), Vector3(5.6, 0.25, 15.2), Vector3(11.8, 0.25, 13.8),
			Vector3(16.8, 0.28, 12.2), Vector3(22.9, 0.28, 10.0),
		]},
		{"kind": "elev", "target_y": 12.56},
		{"kind": "walk", "speed": 4.8, "pts": [
			Vector3(20.6, 12.65, 10.6), Vector3(15.2, 12.60, 11.8), Vector3(0.0, 12.50, 11.6),
			Vector3(-8.2, 12.50, 11.4), Vector3(-11.4, 12.40, -1.0), Vector3(-12.2, 12.20, -7.8),
			Vector3(-10.2, 12.35, -11.1), Vector3(-13.0, 12.25, -9.3), Vector3(-26.0, 11.95, -0.8),
			Vector3(-13.0, 12.25, -9.3), Vector3(-10.2, 12.35, -11.1), Vector3(-11.8, 12.35, -12.4),
			Vector3(-11.6, 15.20, -17.0), Vector3(-11.4, 18.20, -22.0), Vector3(-9.6, 18.20, -22.2),
			Vector3(-8.2, 18.20, -22.0), Vector3(-7.8, 24.00, -15.6), Vector3(-5.2, 24.00, -13.2),
			Vector3(-3.6, 24.00, -8.0), Vector3(-3.0, 24.00, 0.2), Vector3(2.0, 24.00, 2.4),
			Vector3(2.0, 24.00, -2.5), Vector3(4.8, 24.00, -11.2), Vector3(11.6, 24.00, -12.6),
			Vector3(14.2, 26.10, -14.9), Vector3(15.0, 28.00, -20.0), Vector3(15.2, 30.00, -23.6),
			Vector3(14.2, 34.00, -29.2), Vector3(14.0, 34.00, -30.8), Vector3(7.6, 37.60, -32.8),
			Vector3(4.0, 37.60, -33.0), Vector3(-1.7, 41.80, -33.0), Vector3(-1.7, 41.80, -35.3),
			Vector3(4.2, 46.00, -35.3), Vector3(5.6, 46.00, -33.6),
			# Reverse loop back down to +24m Plaza and +12m Bridge so 60s never needs mid-tour teleport
			Vector3(4.2, 46.00, -35.3), Vector3(-1.7, 41.80, -35.3), Vector3(-1.7, 41.80, -33.0),
			Vector3(4.0, 37.60, -33.0), Vector3(7.6, 37.60, -32.8), Vector3(14.0, 34.00, -30.8),
			Vector3(14.2, 34.00, -29.2), Vector3(15.2, 30.00, -23.6), Vector3(15.0, 28.00, -20.0),
			Vector3(14.2, 26.10, -14.9), Vector3(11.6, 24.00, -12.6), Vector3(4.8, 24.00, -11.2),
			Vector3(2.0, 24.00, -2.5), Vector3(2.0, 24.00, 2.4), Vector3(-3.0, 24.00, 0.2),
			Vector3(-3.6, 24.00, -8.0), Vector3(-5.2, 24.00, -13.2), Vector3(-7.8, 24.00, -15.6),
			Vector3(-8.2, 18.20, -22.0), Vector3(-9.6, 18.20, -22.2), Vector3(-11.4, 18.20, -22.0),
			Vector3(-11.6, 15.20, -17.0), Vector3(-11.8, 12.35, -12.4), Vector3(-10.2, 12.35, -11.1),
			Vector3(-8.2, 12.50, 11.4), Vector3(15.2, 12.60, 11.8), Vector3(20.6, 12.65, 10.6),
		]},
	]


func _warmup_shaders_and_sdfgi(tc: Node, sb: Node) -> void:
	tc.call("set_movement_locked", true)
	var sweep_pts: Array[Vector3] = [
		Vector3(-4.0, 0.25, 17.5),
		Vector3(22.9, 12.56, 10.0),
		Vector3(-24.0, 12.0, -2.0),
		Vector3(0.0, 24.0, 2.0),
		Vector3(5.6, 46.0, -33.6),
	]
	if sb != null and sb.has_method("set_elevator_target_y"):
		sb.call("set_elevator_target_y", 0.28, true)
	for sp in sweep_pts:
		tc.call("teleport_trio", sp, 25.0, 0.0)
		for _f in range(18):
			_town_builder.call("update_animations", 1.0 / 60.0)
			await get_tree().process_frame
	tc.call("teleport_trio", Vector3(-4.0, 0.25, 17.5), 90.0, -75.0)
	for _f2 in range(15):
		await get_tree().process_frame
	tc.call("set_movement_locked", false)


func run_profile_smoothness_60s(win_info: Dictionary) -> void:
	var out_dir := _ensure_dir("deliverables/round20_stage3_fix")
	var tc_v: Variant = _town_builder.get("traversal_controller")
	var sb_v: Variant = _town_builder.get("summit_builder")
	var im_v: Variant = _town_builder.get("interaction_manager")
	var tc := tc_v as Node
	var player_body: CharacterBody3D = tc.get("player_body") as CharacterBody3D

	_town_builder.call("set_world_visible", true)
	_lighting_rig.call("apply_lighting_mode", "s3_golden_hour_3c")
	_town_builder.call("set_horizon_for_preset", "3e_aerial")
	tc.call("enable_play_mode", _hero_cam)
	tc.call("set_play_hud_visible", false)
	if im_v != null:
		im_v.call("set_ui_visible", false)

	await _warmup_shaders_and_sdfgi(tc, sb_v as Node)

	var route := _build_smoothness_tour_route()
	var seg_idx := 0
	var wp_idx := 0
	var frame_times_ms: Array[float] = []
	var elapsed_sec := 0.0
	var prev_us := Time.get_ticks_usec()
	var start_us := prev_us

	while elapsed_sec < 60.0:
		var seg := route[seg_idx % route.size()]
		var skind := str(seg["kind"])
		if skind == "walk":
			var pts := seg["pts"] as Array
			if wp_idx >= pts.size():
				seg_idx += 1
				wp_idx = 0
				if seg_idx >= route.size():
					tc.call("set_scripted_input", false)
					seg_idx = 0
					tc.call("teleport_trio", Vector3(-4.0, 0.25, 17.5), 90.0, -75.0)
					if sb_v != null:
						sb_v.call("set_elevator_target_y", 0.28, true)
				continue
			var tgt := pts[wp_idx] as Vector3
			var ap := player_body.global_position
			var horiz := Vector2(tgt.x - ap.x, tgt.z - ap.z)
			if horiz.length() < 0.72 and absf(tgt.y - ap.y) < 2.0:
				wp_idx += 1
				continue
			var d3 := Vector3(horiz.x, 0.0, horiz.y).normalized()
			tc.call("set_scripted_input", true, d3, float(seg["speed"]), false)
			if d3.length_squared() > 0.01 and tc.has_method("steer_camera_yaw"):
				var travel_yaw := rad_to_deg(atan2(-d3.x, -d3.z))
				tc.call("steer_camera_yaw", travel_yaw, 1.0 / 60.0, 2.0)
		elif skind == "elev":
			tc.call("set_scripted_input", true, Vector3.ZERO, 0.0, false)
			var ty := float(seg["target_y"])
			if sb_v != null:
				sb_v.call("set_elevator_target_y", ty, false)
				var ey := float(sb_v.call("get_elevator_y"))
				if absf(ey - ty) < 0.04:
					seg_idx += 1
					wp_idx = 0

		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt_ms := float(now_us - prev_us) / 1000.0
		prev_us = now_us
		elapsed_sec = float(now_us - start_us) / 1000000.0
		frame_times_ms.append(dt_ms)

	tc.call("set_scripted_input", false)

	var sorted := frame_times_ms.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total_ms := 0.0
	var spikes_33 := 0
	var spikes_50 := 0
	for v in frame_times_ms:
		total_ms += v
		if v > 33.33:
			spikes_33 += 1
		if v > 50.0:
			spikes_50 += 1

	var avg_ms := total_ms / maxf(1.0, float(n))
	var p95 := float(sorted[mini(n - 1, int(float(n) * 0.95))]) if n > 0 else 0.0
	var p99 := float(sorted[mini(n - 1, int(float(n) * 0.99))]) if n > 0 else 0.0
	var max_ms := float(sorted[n - 1]) if n > 0 else 0.0
	var avg_fps := 1000.0 / maxf(0.01, avg_ms)

	var csv_lines: Array[String] = ["frame,frame_ms"]
	for i in range(frame_times_ms.size()):
		csv_lines.append("%d,%.3f" % [i, frame_times_ms[i]])
	var f_csv := FileAccess.open(out_dir.path_join("smoothness_frame_times_60s.csv"), FileAccess.WRITE)
	if f_csv != null:
		f_csv.store_string("\n".join(csv_lines) + "\n")

	var summary := {
		"mode": "profile_smoothness_60s",
		"frames": n,
		"duration_sec": snappedf(elapsed_sec, 0.01),
		"avg_fps": snappedf(avg_fps, 0.1),
		"avg_frame_ms": snappedf(avg_ms, 0.01),
		"p95_frame_ms": snappedf(p95, 0.01),
		"p99_frame_ms": snappedf(p99, 0.01),
		"max_frame_ms": snappedf(max_ms, 0.01),
		"spikes_over_33ms": spikes_33,
		"spikes_over_50ms": spikes_50,
		"window": win_info,
	}
	_write_json(out_dir.path_join("smoothness_profile_60s.json"), summary)
	print("[R20-S3][PROFILE_60S] frames=%d avg_fps=%.1f avg=%.2fms p95=%.2fms p99=%.2fms max=%.2fms >33ms=%d >50ms=%d" % [
		n, avg_fps, avg_ms, p95, p99, max_ms, spikes_33, spikes_50
	])


func run_record_smoothness_60s(win_info: Dictionary) -> void:
	var out_dir := _ensure_dir("deliverables/round20_stage3_fix")
	var frames_dir := _ensure_dir("scratch/r20_s3_smooth_frames")
	var tc_v: Variant = _town_builder.get("traversal_controller")
	var sb_v: Variant = _town_builder.get("summit_builder")
	var im_v: Variant = _town_builder.get("interaction_manager")
	var tc := tc_v as Node
	var player_body: CharacterBody3D = tc.get("player_body") as CharacterBody3D

	_town_builder.call("set_world_visible", true)
	_lighting_rig.call("apply_lighting_mode", "s3_golden_hour_3c")
	_town_builder.call("set_horizon_for_preset", "3e_aerial")
	tc.call("enable_play_mode", _hero_cam)
	tc.call("set_play_hud_visible", true)
	if im_v != null:
		im_v.call("set_ui_visible", false)

	await _warmup_shaders_and_sdfgi(tc, sb_v as Node)
	tc.call("set_scripted_input", false)
	tc.call("set_interactive_enabled", false)

	const VIDEO_FPS := 30
	const TOTAL_FRAMES := 1800 # Exact 60.0s @ 30fps!
	const STEP_DT := 1.0 / 60.0

	var route := _build_smoothness_tour_route()
	var seg_idx := 0
	var wp_idx := 0

	for fi in range(TOTAL_FRAMES):
		# Run 2 physics substeps per captured video frame for exact 60Hz motion synced to 30fps!
		for _sub in range(2):
			var seg := route[seg_idx % route.size()]
			var skind := str(seg["kind"])
			var move_d := Vector3.ZERO
			var mspd := 0.0
			if skind == "walk":
				var pts := seg["pts"] as Array
				if wp_idx >= pts.size():
					seg_idx += 1
					wp_idx = 0
					if seg_idx >= route.size():
						seg_idx = 0
						tc.call("teleport_trio", Vector3(-4.0, 0.25, 17.5), 90.0, -75.0)
						if sb_v != null:
							sb_v.call("set_elevator_target_y", 0.28, true)
					continue
				var tgt := pts[wp_idx] as Vector3
				var ap := player_body.global_position
				var horiz := Vector2(tgt.x - ap.x, tgt.z - ap.z)
				if horiz.length() < 0.72 and absf(tgt.y - ap.y) < 2.0:
					wp_idx += 1
				else:
					move_d = Vector3(horiz.x, 0.0, horiz.y).normalized()
					mspd = float(seg["speed"])
			elif skind == "elev":
				var ty := float(seg["target_y"])
				if sb_v != null:
					sb_v.call("set_elevator_target_y", ty, false)
					if absf(float(sb_v.call("get_elevator_y")) - ty) < 0.04:
						seg_idx += 1
						wp_idx = 0
			_town_builder.call("step_physics_animations", STEP_DT)
			tc.call("step_qa_frame", move_d, mspd, false, STEP_DT)
			if move_d.length_squared() > 0.01 and tc.has_method("steer_camera_yaw"):
				var travel_yaw := rad_to_deg(atan2(-move_d.x, -move_d.z))
				tc.call("steer_camera_yaw", travel_yaw, STEP_DT, 2.2)
			if tc.has_method("update_play_camera_manual"):
				tc.call("update_play_camera_manual", STEP_DT)

		_town_builder.call("update_animations", 1.0 / 30.0)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save_viewport_jpg(frames_dir.path_join("frame_%04d.jpg" % fi), 0.92)

	_write_json(out_dir.path_join("smoothness_record_meta.json"), {
		"mode": "record_smoothness_60s",
		"fps": VIDEO_FPS,
		"total_frames": TOTAL_FRAMES,
		"frame_ext": "jpg",
		"frames_dir": frames_dir,
		"window": win_info,
	})
	print("[R20-S3][RECORD_60S] Saved %d frames to %s" % [TOTAL_FRAMES, frames_dir])


# ---------------------------------------------------------------------------
# 5. record_interaction_demo (real GPU continuous ~26s E2E gameplay demo)
# ---------------------------------------------------------------------------
func _demo_capture_frames(
	frames_dir: String,
	tc: Node,
	im: Node,
	count: int,
	move_dir: Vector3,
	spd: float,
	fps: int,
	substeps: int = 2,
	yaw_delta_per_frame: float = 0.0
) -> void:
	const STEP_DT := 1.0 / 60.0
	for _c in range(count):
		for _s in range(substeps):
			_town_builder.call("step_physics_animations", STEP_DT)
			tc.call("step_qa_frame", move_dir, spd, false, STEP_DT)
		if absf(yaw_delta_per_frame) > 0.001 and tc.has_method("add_camera_yaw"):
			tc.call("add_camera_yaw", yaw_delta_per_frame)
		if tc.has_method("update_play_camera_manual"):
			tc.call("update_play_camera_manual", 1.0 / float(fps))
		_town_builder.call("update_animations", 1.0 / float(fps))
		if im != null and im.has_method("update_visual"):
			im.call("update_visual", 1.0 / float(fps))
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save_viewport_jpg(frames_dir.path_join("frame_%04d.jpg" % _demo_frame_idx), 0.92)
		_demo_frame_idx += 1


func _demo_walk_to(
	frames_dir: String,
	tc: Node,
	im: Node,
	player_body: CharacterBody3D,
	target: Vector3,
	max_frames: int,
	spd: float,
	fps: int
) -> void:
	for _k in range(max_frames):
		var ap := player_body.global_position
		var h := Vector2(target.x - ap.x, target.z - ap.z)
		if h.length() < 0.48:
			break
		var md := Vector3(h.x, 0.0, h.y).normalized()
		await _demo_capture_frames(frames_dir, tc, im, 1, md, spd, fps, 2, 0.0)


func run_record_interaction_demo(win_info: Dictionary) -> void:
	var out_dir := _ensure_dir("deliverables/round20_stage3_fix")
	var frames_dir := _ensure_dir("scratch/r20_s3_interact_frames")
	var tc_v: Variant = _town_builder.get("traversal_controller")
	var sb_v: Variant = _town_builder.get("summit_builder")
	var im_v: Variant = _town_builder.get("interaction_manager")
	var tc := tc_v as Node
	var im := im_v as Node
	var player_body: CharacterBody3D = tc.get("player_body") as CharacterBody3D

	_town_builder.call("set_world_visible", true)
	_lighting_rig.call("apply_lighting_mode", "s3_golden_hour_3c")
	_town_builder.call("set_horizon_for_preset", "3e_aerial")
	tc.call("enable_play_mode", _hero_cam)
	tc.call("set_play_hud_visible", true)
	im.call("set_ui_visible", true)

	await _warmup_shaders_and_sdfgi(tc, sb_v as Node)
	tc.call("set_interactive_enabled", false)
	if sb_v != null:
		sb_v.set("_elevator_auto_cycle", false)
		sb_v.call("set_elevator_target_y", 24.00, false)
		sb_v.set("_elevator_y", 24.00)
		sb_v.call("step_elevator", 0.016)

	const FPS := 24
	_demo_frame_idx = 0
	var kf_frames: Dictionary = {}

	# Beat 1: Talk to Mayor Morris (R19 portrait DialogueRunner)
	tc.call("teleport_trio", Vector3(-1.4, 24.0, -1.6), 140.0, 15.0)
	await _demo_capture_frames(frames_dir, tc, im, 16, Vector3.ZERO, 0.0, FPS)
	await _demo_walk_to(frames_dir, tc, im, player_body, Vector3(-0.3, 24.0, -2.5), 40, 5.2, FPS)
	await _demo_capture_frames(frames_dir, tc, im, 10, Vector3.ZERO, 0.0, FPS)
	var b1_res: Dictionary = im.call("trigger_interact") as Dictionary
	if str(b1_res.get("action", "")) != "npc":
		_errors.append("[record_interaction_demo] Beat 1 NPC dialogue failed: %s" % str(b1_res))
	# Advance past narrator P0_S01_001 stage line onto P0_S01_002 (Morris portrait frame)
	await _demo_capture_frames(frames_dir, tc, im, 10, Vector3.ZERO, 0.0, FPS)
	im.call("advance_dialogue")
	await _demo_capture_frames(frames_dir, tc, im, 28, Vector3.ZERO, 0.0, FPS)
	kf_frames["dialogue_morris"] = _demo_frame_idx - 8
	await _demo_capture_frames(frames_dir, tc, im, 12, Vector3.ZERO, 0.0, FPS)
	im.call("close_active_ui")
	await _demo_capture_frames(frames_dir, tc, im, 10, Vector3.ZERO, 0.0, FPS)

	# Beat 2: Walk North Plaza promenade passing Guard Rain smoothly (<1.8m yield)
	tc.call("teleport_trio", Vector3(-1.8, 24.0, -10.8), 90.0, -90.0)
	await _demo_capture_frames(frames_dir, tc, im, 12, Vector3.ZERO, 0.0, FPS)
	await _demo_walk_to(frames_dir, tc, im, player_body, Vector3(2.8, 24.0, -10.8), 60, 3.8, FPS)
	kf_frames["guard_yield"] = _demo_frame_idx - 15
	await _demo_capture_frames(frames_dir, tc, im, 18, Vector3.ZERO, 0.0, FPS)

	# Beat 3: Plaza Cart7 shop purchase + [B] Bag modal
	tc.call("teleport_trio", Vector3(1.5, 24.0, 4.4), 0.0, 180.0)
	await _demo_walk_to(frames_dir, tc, im, player_body, Vector3(1.6, 24.0, 5.4), 35, 5.0, FPS)
	await _demo_capture_frames(frames_dir, tc, im, 12, Vector3.ZERO, 0.0, FPS)
	var b3_res: Dictionary = im.call("trigger_interact") as Dictionary
	if str(b3_res.get("action", "")) != "shop":
		_errors.append("[record_interaction_demo] Beat 3 Shop open failed: %s" % str(b3_res))
	await _demo_capture_frames(frames_dir, tc, im, 22, Vector3.ZERO, 0.0, FPS)
	var buy_res: Dictionary = im.call("buy_first_shop_item") as Dictionary
	if not bool(buy_res.get("ok", false)):
		_errors.append("[record_interaction_demo] Beat 3 Buy failed: %s" % str(buy_res))
	await _demo_capture_frames(frames_dir, tc, im, 24, Vector3.ZERO, 0.0, FPS)
	kf_frames["shop_buy"] = _demo_frame_idx - 8
	im.call("close_active_ui")
	await _demo_capture_frames(frames_dir, tc, im, 8, Vector3.ZERO, 0.0, FPS)
	im.call("open_bag_menu")
	await _demo_capture_frames(frames_dir, tc, im, 24, Vector3.ZERO, 0.0, FPS)
	im.call("close_active_ui")
	await _demo_capture_frames(frames_dir, tc, im, 8, Vector3.ZERO, 0.0, FPS)

	# Beat 4: Enter Weapon Smith Shop Interior, orbit camera for cutaway walls, exit back outside
	tc.call("teleport_trio", Vector3(3.2, 24.0, -10.4), 180.0, 0.0)
	await _demo_walk_to(frames_dir, tc, im, player_body, Vector3(3.2, 24.0, -11.9), 36, 5.0, FPS)
	await _demo_capture_frames(frames_dir, tc, im, 12, Vector3.ZERO, 0.0, FPS)
	var b4_res: Dictionary = im.call("trigger_interact") as Dictionary
	if str(b4_res.get("action", "")) != "enter_interior":
		_errors.append("[record_interaction_demo] Beat 4 Interior enter failed: %s" % str(b4_res))
	await _demo_capture_frames(frames_dir, tc, im, 18, Vector3.ZERO, 0.0, FPS)
	await _demo_walk_to(frames_dir, tc, im, player_body, Vector3(0.0, -80.0, 1.8), 32, 4.2, FPS)
	# Sweep camera yaw cleanly so wall cutaway hides occluding interior wall
	await _demo_capture_frames(frames_dir, tc, im, 24, Vector3.ZERO, 0.0, FPS, 2, 1.8)
	kf_frames["interior_cutaway"] = _demo_frame_idx - 6
	await _demo_walk_to(frames_dir, tc, im, player_body, Vector3(0.0, -80.0, 5.5), 40, 4.8, FPS)
	im.call("trigger_interact")
	if bool((im.call("get_interaction_state") as Dictionary).get("in_interior", false)):
		im.call("exit_interior")
	await _demo_capture_frames(frames_dir, tc, im, 18, Vector3.ZERO, 0.0, FPS)

	# Beat 5: Ride Real AnimatableBody3D Elevator +24m -> +12m -> +24m via [E] Floor Picker UI
	if sb_v != null:
		sb_v.set("_elevator_auto_cycle", false)
		sb_v.call("set_elevator_target_y", 24.00, false)
		sb_v.set("_elevator_y", 24.00)
		sb_v.call("step_elevator", 0.016)
	tc.call("teleport_trio", Vector3(21.6, 24.0, 9.6), -90.0, -15.0)
	await _demo_capture_frames(frames_dir, tc, im, 14, Vector3.ZERO, 0.0, FPS)
	var b5_res: Dictionary = im.call("trigger_interact") as Dictionary
	if str(b5_res.get("action", "")) != "open_elevator_picker":
		_errors.append("[record_interaction_demo] Beat 5 Elevator picker failed: %s" % str(b5_res))
	await _demo_capture_frames(frames_dir, tc, im, 26, Vector3.ZERO, 0.0, FPS)
	kf_frames["elevator_picker"] = _demo_frame_idx - 8
	tc.call("teleport_trio", Vector3(22.9, 24.0, 10.0), -90.0, -15.0)
	tc.call("set_camera_distance", 9.6, -15.0)
	im.call("select_elevator_floor", 1) # +12m
	var ride_start_frame := _demo_frame_idx
	for _el in range(120):
		await _demo_capture_frames(frames_dir, tc, im, 1, Vector3.ZERO, 0.0, FPS, 2)
		if absf(float(sb_v.call("get_elevator_y")) - 12.56) < 0.05:
			break
	kf_frames["elevator_ride"] = ride_start_frame + maxi(8, (_demo_frame_idx - ride_start_frame) / 2)
	await _demo_capture_frames(frames_dir, tc, im, 14, Vector3.ZERO, 0.0, FPS)
	im.call("select_elevator_floor", 2) # back +24m
	for _el2 in range(120):
		await _demo_capture_frames(frames_dir, tc, im, 1, Vector3.ZERO, 0.0, FPS, 2)
		if absf(float(sb_v.call("get_elevator_y")) - 24.00) < 0.05:
			break
	tc.call("set_camera_distance", 8.8)
	await _demo_capture_frames(frames_dir, tc, im, 12, Vector3.ZERO, 0.0, FPS)

	_write_json(out_dir.path_join("interaction_demo_meta.json"), {
		"mode": "record_interaction_demo",
		"fps": FPS,
		"total_frames": _demo_frame_idx,
		"frame_ext": "jpg",
		"frames_dir": frames_dir,
		"keyframe_indices": kf_frames,
		"state": im.call("get_interaction_state"),
		"window": win_info,
	})
	print("[R20-S3][INTERACT_DEMO] Saved %d frames keyframes=%s" % [_demo_frame_idx, str(kf_frames)])
