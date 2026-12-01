extends Node

## Stage 2 Round 18 Full 1920x1080 VSync-OFF E2E QA Verifier & Visual Curator
## Validates:
##   1) Xenoblade-style 5-tier 0 -> +22m vertical city, jump-free modular stairs, dual outdoor lifts & +22m Windbell Glider
##   2) 4 square outer districts (East Farm +5m, West Ruins/Waterfall +6m, South Harbor, North Highland +8/+11.5m)
##   3) Dual anti-occlusion (Aren X-ray silhouette + occluder fade) & soft 4-split shadows
##   4) 6 layered floor-sliced interiors (B1/1F/2F/3F), zero neon-green & zero black borders, cutaway Q/E, 3-stop clocktower lift & 2x gears, cathedral crypt lever & free blessing
##   5) Complete RPG closure: weapon/armor buy+equip ATK/DEF/HP deltas, item buy & 2F alchemy synthesis, tavern 30G full party restore, guild bounties, >=4 chests + anti-dupe, seats, [B] bag UI
##   6) Outdoor/indoor 1080p >= 60 FPS & DrawCalls, 30 outdoor + 12 indoor living NPCs, P0_S01/P0_S02 zero regression, [F9] ash-snow preservation

const TARGET_RES := Vector2i(1920, 1080)
const INTERIOR_STAGE_Y := -80.0
const REQUIRED_AREN_CLIPS: Array[String] = ["idle", "walk", "attack", "hit", "jump", "glide"]
const EXPECTED_OUTDOOR_NPCS := 30
const EXPECTED_INDOOR_TOTAL_NPCS := 12

const OUTPUT_DIR := "deliverables/round18_xc2_vertical_city"
const METRICS_FILE := "deliverables/round18_xc2_vertical_city/qa_metrics.json"

const INTERIOR_VISIT_ORDER: Array[String] = [
	"weapon_smith_shop",
	"item_alchemy_shop",
	"tavern_inn",
	"adventurer_guild_hq",
	"grand_cathedral",
	"manor_clocktower",
]

var _skip_screenshots: bool = false
var _out_dir: String = ""
var _metrics_path: String = ""
var _errors: Array[String] = []
var _placeholder_hits: Array[Dictionary] = []
var _missing_exact_portraits: Array[Dictionary] = []
var _bubble_overlap_hits: Array[Dictionary] = []
var _bubble_oob_hits: Array[Dictionary] = []
var _visited_scenes: Dictionary = {}
var _visited_cgs: Dictionary = {}
var _zones_observed: Dictionary = {}
var _captured_shots: Dictionary = {}
var _shot_edge_audits: Dictionary = {}
var _interior_edge_audits: Dictionary = {}
var _connected_runners: Dictionary = {}
var _runner_last_placeholder_counts: Dictionary = {}

var _window_metrics: Dictionary = {}
var _ui_copy_audit: Dictionary = {}
var _aren_anim_metrics: Dictionary = {}
var _camera_metrics: Dictionary = {}
var _occlusion_metrics: Dictionary = {}
var _shadow_metrics: Dictionary = {}
var _outdoor_perf_metrics: Dictionary = {}
var _outdoor_rotators_metrics: Dictionary = {}
var _outdoor_npc_metrics: Dictionary = {}
var _movement_metrics: Dictionary = {}
var _stair_climb_metrics: Dictionary = {}
var _outdoor_lifts_metrics: Dictionary = {}
var _glider_metrics: Dictionary = {}
var _outer_districts_metrics: Dictionary = {}
var _morris_metrics: Dictionary = {}
var _mia_metrics: Dictionary = {}
var _north_gate_metrics: Dictionary = {}
var _outdoor_chests_metrics: Dictionary = {}
var _rpg_closure_metrics: Dictionary = {}
var _interior_metrics: Dictionary = {}
var _f9_metrics: Dictionary = {}

var _cg01_verified: bool = false
var _started: bool = false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--skip-screenshots":
			_skip_screenshots = true
		elif a.begins_with("--r18-out-dir="):
			var custom_dir := a.substr("--r18-out-dir=".length()).strip_edges()
			if not custom_dir.is_empty():
				_out_dir = custom_dir


func start() -> void:
	if _started:
		return
	_started = true
	var root_dir := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	if _out_dir.is_empty():
		_out_dir = root_dir.path_join(OUTPUT_DIR)
	_metrics_path = _out_dir.path_join("qa_metrics.json")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run_all")


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


func _run_all() -> void:
	print("[VOXEL-R18-QA] Starting Round 18 1920x1080 XC2 Vertical City + RPG Closure E2E...")
	var town := await _wait_for_voxel_town(14.0)
	if town == null:
		_fail_and_quit("morningwind_plaza_voxel.tscn did not load within 14s")
		return

	if not _is_headless():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(TARGET_RES)

	await _wait_rt_seconds(0.35)
	await _dismiss_title_overlay_if_visible(town)
	await _wait_rt_seconds(0.30)

	var win_sz := DisplayServer.window_get_size()
	var vsync_mode := DisplayServer.window_get_vsync_mode()
	_window_metrics = {
		"width": win_sz.x,
		"height": win_sz.y,
		"vsync_disabled": vsync_mode == DisplayServer.VSYNC_DISABLED,
		"headless": _is_headless(),
	}
	if not _is_headless():
		if win_sz != TARGET_RES:
			_errors.append("Window resolution mismatch: got %dx%d expected 1920x1080" % [win_sz.x, win_sz.y])
		if vsync_mode != DisplayServer.VSYNC_DISABLED:
			_errors.append("VSync must be DISABLED for 1080p perf verification (mode=%d)" % int(vsync_mode))

	var player := town.get("player") as CharacterBody3D
	if player == null:
		_fail_and_quit("Player CharacterBody3D missing in morningwind_plaza_voxel")
		return

	# Reset camera to default follow yaw=0, -38deg pitch
	town.call("set_qa_camera_preset", "follow")
	town.call("reset_camera_view")
	await _wait_rt_seconds(0.40)

	# Run E2E suites sequentially
	await _run_r18_e2e(town, player)

	# Ensure clean final camera state and exit
	_finalize_and_quit()


func _run_r18_e2e(town: Node, player: CharacterBody3D) -> void:
	# 1. Baseline: UI copy, Aren 6 clips, rotating nodes, 30 living outdoor NPCs, soft shadows
	print("[R18-SEC] 1. Baseline & rig")
	_verify_ui_copy_clean(town)
	_verify_aren_animations(town)
	_verify_shadow_and_rig_config(town)
	await _verify_outdoor_rotating_nodes(town)
	await _verify_living_outdoor_npcs(town)

	# 2. Top-down camera (-38deg, Q/E 45deg, WASD dot >= 0.95, wheel, [R]/[C], [Tab], [V] 285m)
	print("[R18-SEC] 2. Top-down camera & WASD")
	await _verify_topdown_camera_and_wasd(town, player)

	# 3. Outdoor 2.5s sprint perf + jump >= 1.1m + wall non-climb + sunny zero-false-rim
	print("[R18-SEC] 3. Outdoor sprint perf & jump")
	await _verify_outdoor_sprint_and_jump(town, player)

	# 4. Vaulted T0 arcade underpass + dual anti-occlusion (behind tall Tavern building & skybridge)
	print("[R18-SEC] 4. Arcade & dual occlusion")
	await _verify_arcade_and_dual_occlusion(town, player)

	# 5. Street NPC chat, open workshops, outdoor chests (>= 2) & outdoor bench [F] sit/stand
	print("[R18-SEC] 5. Street NPC, workshops, bench & T1 chest")
	await _verify_street_npcs_workshops_and_outdoor_chests(town, player)

	# 6. XC2 5-tier 0 -> +22m modular stair climb (with Morris P0_S01 Beat 1 on T2 +10m) + Windbell Glider >= 40m
	print("[R18-SEC] 6. XC2 0->+22m stairs, Morris & glider")
	await _verify_xc2_stairs_morris_and_glide(town, player)

	# 7. Dual outdoor lifts: city_lift_lower (0->5->10m) and city_lift_upper (10->16->22m)
	print("[R18-SEC] 7. Dual outdoor lifts")
	await _verify_dual_outdoor_lifts(town, player)

	# 8. Mia P0_S01 Beat 2 (+ cg_p0_01_mia_charm) + Baron/Lina North Gate P0_S02
	print("[R18-SEC] 8. Mia & North Gate story")
	await _verify_mia_and_north_gate_story(town, player)

	# 9. 4 square outer districts walk & 1080p capture (East, West, South, North)
	print("[R18-SEC] 9. 4 outer districts")
	await _verify_four_outer_districts(town, player)

	# 10. All 6 layered floor-sliced zero-green interiors + complete RPG functional loop
	print("[R18-SEC] 10. All 6 layered interiors & RPG closure")
	await _verify_all_6_interiors_and_rpg_closure(town, player)

	# 11. [F9] ash-snow wind-stop & cross-interior preservation
	print("[R18-SEC] 11. [F9] ash-snow cross-transition")
	await _verify_f9_ash_snow_cross_transition(town, player)


# ---------------------------------------------------------------------------
# 1. Baseline & Rig Audits
# ---------------------------------------------------------------------------
func _verify_ui_copy_clean(town: Node) -> void:
	var banned: Array[String] = ["[E] 交互", "[E] ", "攀爬", "自由视角", "[M] 小地图"]
	var hits: Array[Dictionary] = []
	var queue: Array[Node] = [town]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is Label or cur is RichTextLabel or cur is Button:
			var visible_self := true
			if cur is CanvasItem:
				visible_self = (cur as CanvasItem).visible
			if visible_self:
				var txt := ""
				if cur is Label:
					txt = (cur as Label).text
				elif cur is RichTextLabel:
					txt = (cur as RichTextLabel).text
				elif cur is Button:
					txt = (cur as Button).text
				for b in banned:
					if txt.contains(b):
						hits.append({"node": cur.name, "banned": b, "text": txt.left(120)})
		for ch in cur.get_children():
			queue.append(ch)
	_ui_copy_audit = {"banned_hits": hits, "clean": hits.is_empty()}
	if not hits.is_empty():
		_errors.append("Found banned UI copy (%s)" % str(hits[0]))


func _verify_aren_animations(town: Node) -> void:
	var ms := town.call("get_movement_state") as Dictionary
	var loaded: Array = ms.get("loaded_clips", []) as Array
	var missing: Array[String] = []
	for req in REQUIRED_AREN_CLIPS:
		if not (req in loaded):
			missing.append(req)
	var climb_removed := bool(ms.get("climbing_removed", false))
	_aren_anim_metrics = {
		"loaded_clips": loaded,
		"missing_clips": missing,
		"climbing_removed": climb_removed,
	}
	if not missing.is_empty():
		_errors.append("Missing Aren animation clips: %s" % str(missing))
	if not climb_removed:
		_errors.append("climbing_removed is false")


func _verify_shadow_and_rig_config(town: Node) -> void:
	var rig := town.call("get_environment_rig") as Node
	if rig == null:
		_errors.append("EnvironmentRig missing from town controller")
		return
	var sun := rig.get("sun_light") as DirectionalLight3D
	if sun == null:
		sun = rig.get_node_or_null("SunLight") as DirectionalLight3D
	var split_mode := int(sun.directional_shadow_mode) if sun != null else -1
	var shadow_opacity := float(sun.shadow_opacity) if sun != null else 1.0
	var shadow_blur := float(sun.shadow_blur) if sun != null else 0.0
	var splits_ok := split_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	var opacity_ok := shadow_opacity <= 0.65 and shadow_opacity >= 0.40
	_shadow_metrics = {
		"directional_shadow_mode": split_mode,
		"is_parallel_4_splits": splits_ok,
		"shadow_opacity": snappedf(shadow_opacity, 0.01),
		"shadow_blur": snappedf(shadow_blur, 0.01),
		"soft_shadow_ok": splits_ok and opacity_ok,
	}
	if not splits_ok:
		_errors.append("Expected SHADOW_PARALLEL_4_SPLITS (%d), got %d" % [DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, split_mode])
	if not opacity_ok:
		_errors.append("Sun shadow_opacity %.2f out of [0.40, 0.65] soft range" % shadow_opacity)


func _verify_outdoor_rotating_nodes(town: Node) -> void:
	var blades := town.call("get_all_windmill_blades_nodes") as Array
	var wheels := town.call("get_all_waterwheel_nodes") as Array
	var rot := await _measure_outdoor_rotators(town, 0.45)
	var wm_deltas: Array = rot.get("windmill_deltas_deg", []) as Array
	var ww_deltas: Array = rot.get("waterwheel_deltas_deg", []) as Array
	var wm_moving := 0
	for d in wm_deltas:
		if float(d) > 2.0:
			wm_moving += 1
	var ww_moving := 0
	for d in ww_deltas:
		if float(d) > 2.0:
			ww_moving += 1
	_outdoor_rotators_metrics = {
		"windmill_count": blades.size(),
		"windmill_moving_count": wm_moving,
		"waterwheel_count": wheels.size(),
		"waterwheel_moving_count": ww_moving,
		"windmill_deltas_deg": wm_deltas,
		"waterwheel_deltas_deg": ww_deltas,
	}
	if blades.size() < 6 or wm_moving < 6:
		_errors.append("Expected >= 6 rotating outdoor windmills, got %d/%d moving" % [wm_moving, blades.size()])
	if wheels.size() < 3 or ww_moving < 3:
		_errors.append("Expected >= 3 rotating outdoor waterwheels, got %d/%d moving" % [ww_moving, wheels.size()])


func _verify_living_outdoor_npcs(town: Node) -> void:
	var total_n := int(town.call("get_outdoor_npc_count"))
	var declared_moving := int(town.call("get_moving_outdoor_npc_count"))
	var recs_v: Variant = town.get("_outdoor_npc_records")
	var recs: Array = recs_v as Array if recs_v is Array else []
	var pos0: Array[Vector3] = []
	var models := {}
	var grounded_bad := 0
	var w3 := (town as Node3D).get_world_3d()
	for r_v in recs:
		var rd := r_v as Dictionary
		var nn := rd.get("node", null) as Node3D
		pos0.append(nn.global_position if (nn != null and is_instance_valid(nn)) else Vector3.ZERO)
		models[str(rd.get("model_id", ""))] = true
		if nn != null and is_instance_valid(nn) and w3 != null and w3.direct_space_state != null:
			var q := PhysicsRayQueryParameters3D.create(nn.global_position + Vector3(0.0, 0.55, 0.0), nn.global_position + Vector3(0.0, -0.55, 0.0), 1)
			var hit := w3.direct_space_state.intersect_ray(q)
			if hit.is_empty() or absf(nn.global_position.y - (hit["position"] as Vector3).y) > 0.14:
				grounded_bad += 1
	await _wait_rt_seconds(1.05)
	var moved_count := 0
	for i in range(recs.size()):
		var rd := recs[i] as Dictionary
		var nn := rd.get("node", null) as Node3D
		if nn != null and is_instance_valid(nn) and i < pos0.size():
			if nn.global_position.distance_to(pos0[i]) >= 0.35:
				moved_count += 1
	_outdoor_npc_metrics = {
		"total_count": total_n,
		"declared_moving": declared_moving,
		"actual_moved_1s": moved_count,
		"unique_models": models.keys(),
		"grounded_bad_count": grounded_bad,
	}
	if total_n < EXPECTED_OUTDOOR_NPCS:
		_errors.append("Expected >= %d outdoor NPCs, got %d" % [EXPECTED_OUTDOOR_NPCS, total_n])
	if moved_count < 22:
		_errors.append("Expected >= 22 outdoor NPCs patrolling in 1s, got %d" % moved_count)
	if grounded_bad > 0:
		_errors.append("%d outdoor NPCs failed ground raycast check" % grounded_bad)


# ---------------------------------------------------------------------------
# 2. Top-Down Camera & [V] 285m Overview & [Tab] Square Minimap
# ---------------------------------------------------------------------------
func _verify_topdown_camera_and_wasd(town: Node, player: CharacterBody3D) -> void:
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 44.0)], false)
	town.call("reset_camera_view")
	await _wait_rt_seconds(0.55)

	var st0 := town.call("get_camera_state") as Dictionary
	var def_pitch := float(st0.get("pitch_deg", 0.0))
	var def_fov := float(st0.get("fov", 0.0))
	var def_dist := float(st0.get("cur_dist", 0.0))
	var def_yaw := float(st0.get("cur_yaw_deg", 999.0))
	var def_ok := absf(def_pitch - (-38.0)) < 0.25 and absf(def_fov - 36.0) < 0.25 and absf(def_dist - 17.5) < 0.40 and absf(def_yaw) < 0.40
	if not def_ok:
		_errors.append("Default topdown cam mismatch: %s" % str(st0))

	# Sunny open plaza shot: must show clean top-down framing AND zero false white silhouette!
	var occ_sunny := town.call("get_occlusion_audit") as Dictionary
	if bool(occ_sunny.get("occlusion_silhouette_active", true)) or int(occ_sunny.get("faded_occluder_count", 1)) > 0:
		_errors.append("Sunny open plaza false occlusion trigger: %s" % str(occ_sunny))
	await _capture_milestone("ext_01_topdown_south_gate_yaw0.png", true, false)

	# Wheel zoom + [R] & [C] reset
	for _w in range(8):
		await _send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP)
	await _wait_rt_seconds(0.28)
	var zoom_in_dist := float((town.call("get_camera_state") as Dictionary).get("cur_dist", 0.0))
	for _w2 in range(14):
		await _send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await _wait_rt_seconds(0.28)
	var zoom_out_dist := float((town.call("get_camera_state") as Dictionary).get("cur_dist", 0.0))
	if zoom_in_dist > 14.2 or zoom_out_dist < 22.0:
		_errors.append("Camera zoom range unexpected: min=%.2f max=%.2f" % [zoom_in_dist, zoom_out_dist])

	await _send_key_tap(KEY_R)
	await _wait_rt_seconds(0.55)
	var r_ok := absf(float((town.call("get_camera_state") as Dictionary).get("cur_dist", 0.0)) - 17.5) < 0.45
	await _send_key_tap(KEY_E)
	await _wait_rt_seconds(0.45)
	await _send_key_tap(KEY_C)
	await _wait_rt_seconds(0.55)
	var c_st := town.call("get_camera_state") as Dictionary
	var c_ok := absf(float(c_st.get("cur_yaw_deg", 99.0))) < 0.45
	if not r_ok or not c_ok:
		_errors.append("[R]/[C] camera reset failed: r_ok=%s c_ok=%s" % [str(r_ok), str(c_ok)])

	# 8-step [E] 45deg full orbit + 1 [Q] -45deg, assert pitch wobble == 0.0 (<= 0.08deg)
	var step_yaws: Array[float] = []
	var max_pitch_err := 0.0
	var max_fov_err := 0.0
	for _step in range(8):
		await _send_key_tap(KEY_E)
		await _wait_rt_seconds(0.52)
		var st_e := town.call("get_camera_state") as Dictionary
		step_yaws.append(snappedf(float(st_e.get("cur_yaw_deg", 0.0)), 0.1))
		max_pitch_err = maxf(max_pitch_err, absf(float(st_e.get("pitch_deg", 0.0)) - (-38.0)))
		max_fov_err = maxf(max_fov_err, absf(float(st_e.get("fov", 0.0)) - 36.0))
	await _send_key_tap(KEY_Q)
	await _wait_rt_seconds(0.52)
	var q_yaw := float((town.call("get_camera_state") as Dictionary).get("cur_yaw_deg", 0.0))
	var q_ok := absf(wrapf(q_yaw - 315.0, -180.0, 180.0)) < 1.5
	if not q_ok:
		_errors.append("[Q] -45deg failed: got %.1f" % q_yaw)
	if max_pitch_err > 0.08 or max_fov_err > 0.08:
		_errors.append("Camera pitch/FOV wobbled during Q/E: pitch_err=%.4f fov_err=%.4f" % [max_pitch_err, max_fov_err])
	await _send_key_tap(KEY_R)
	await _wait_rt_seconds(0.55)

	# Camera-relative WASD dot >= 0.95 at yaw 0 / 90 / 135
	var wasd_dots := {}
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 39.0)], false)
	for yi in range(3):
		var tyaw := float([0.0, 90.0, 135.0][yi])
		if yi == 1:
			await _send_key_tap(KEY_E)
			await _send_key_tap(KEY_E)
		elif yi == 2:
			await _send_key_tap(KEY_E)
		await _wait_rt_seconds(0.60)
		var cur_y := float((town.call("get_camera_state") as Dictionary).get("cur_yaw_deg", 0.0))
		var p0 := player.global_position
		Input.action_press("move_up")
		await _wait_rt_seconds(0.32)
		Input.action_release("move_up")
		await _wait_rt_seconds(0.08)
		var p1 := player.global_position
		var md := Vector2(p1.x - p0.x, p1.z - p0.z)
		var cam_fwd := Vector2(-sin(deg_to_rad(cur_y)), -cos(deg_to_rad(cur_y))).normalized()
		var dot_v := md.normalized().dot(cam_fwd) if md.length() > 0.20 else -1.0
		wasd_dots[str(int(tyaw))] = snappedf(dot_v, 0.0005)
		if dot_v < 0.95:
			_errors.append("WASD camera-relative dot %.3f < 0.95 at yaw=%.0f" % [dot_v, tyaw])
		await _move_waypoints(town, player, [Vector3(0.0, 0.0, 39.0)], false)
	await _send_key_tap(KEY_R)
	await _wait_rt_seconds(0.55)

	# [Tab] square minimap toggle
	var mm0 := bool(town.call("is_minimap_visible"))
	await _send_key_tap(KEY_TAB)
	await _wait_rt_seconds(0.14)
	var mm1 := bool(town.call("is_minimap_visible"))
	await _send_key_tap(KEY_TAB)
	await _wait_rt_seconds(0.14)
	var mm2 := bool(town.call("is_minimap_visible"))
	var tab_ok := (mm0 == true and mm1 == false and mm2 == true)
	if not tab_ok:
		_errors.append("[Tab] minimap toggle failed: %s -> %s -> %s" % [str(mm0), str(mm1), str(mm2)])

	# [V] 285.0m 5-district square overview
	await _send_key_tap(KEY_V)
	await _wait_rt_seconds(1.55)
	var ov_on := bool(town.call("is_overview_camera"))
	var ov_dist := float((town.call("get_camera_state") as Dictionary).get("cur_dist", 0.0))
	if not ov_on or ov_dist < 275.0:
		_errors.append("[V] 285m overview failed: ov=%s dist=%.1f" % [str(ov_on), ov_dist])
	await _capture_milestone("ext_08_overview_285m_sunny.png", true, false)
	await _send_key_tap(KEY_V)
	await _wait_rt_seconds(1.25)

	_camera_metrics = {
		"default_ok": def_ok,
		"pitch_deg": snappedf(def_pitch, 0.05),
		"fov": snappedf(def_fov, 0.05),
		"default_dist_m": snappedf(def_dist, 0.05),
		"zoom_min_m": snappedf(zoom_in_dist, 0.02),
		"zoom_max_m": snappedf(zoom_out_dist, 0.02),
		"reset_r_ok": r_ok,
		"reset_c_ok": c_ok,
		"qe_yaws_deg": step_yaws,
		"q_minus45_ok": q_ok,
		"max_pitch_wobble_deg": snappedf(max_pitch_err, 0.0005),
		"max_fov_drift_deg": snappedf(max_fov_err, 0.0005),
		"wasd_dots": wasd_dots,
		"tab_minimap_ok": tab_ok,
		"overview_dist_m": snappedf(ov_dist, 0.1),
		"sunny_open_plaza_no_false_occlusion": not bool(occ_sunny.get("occlusion_silhouette_active", true)),
	}


# ---------------------------------------------------------------------------
# 3. Outdoor 2.5s Sprint Perf, Ground Jump >= 1.1m & Non-Climb
# ---------------------------------------------------------------------------
func _verify_outdoor_sprint_and_jump(town: Node, player: CharacterBody3D) -> void:
	_outdoor_perf_metrics = await _sample_town_sprint_fps(town, player, 2.5, 0.0)

	# Ground Jump >= 1.1m
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 35.0)], false)
	await _wait_rt_seconds(0.18)
	var base_y := player.global_position.y
	var max_y := base_y
	var saw_jump_anim := false
	town.call("trigger_jump")
	var j_ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - j_ms < 1400:
		await get_tree().process_frame
		max_y = maxf(max_y, player.global_position.y)
		var ms := town.call("get_movement_state") as Dictionary
		if str(ms.get("current_anim", "")) == "jump":
			saw_jump_anim = true
		if Time.get_ticks_msec() - j_ms > 220 and player.is_on_floor():
			break
	var jump_height_m := max_y - base_y
	if jump_height_m < 1.10:
		_errors.append("Ground jump height %.2fm < 1.10m" % jump_height_m)

	# Wall push non-climb proof
	await _move_waypoints(town, player, [Vector3(-12.0, 0.0, 26.0)], true)
	var w0 := player.global_position.y
	var w_max := w0
	var w_ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - w_ms < 550:
		town.call("set_demo_input", Vector2(-1.0, 0.0), true)
		await get_tree().process_frame
		w_max = maxf(w_max, player.global_position.y)
	town.call("set_demo_input", Vector2.ZERO, false)
	var wall_delta_y := w_max - w0
	var non_climb_ok := wall_delta_y <= 0.15
	if not non_climb_ok:
		_errors.append("Player climbed wall unexpectedly (delta_y=%.2fm)" % wall_delta_y)

	_movement_metrics = {
		"climbing_removed": true,
		"jump_height_m": snappedf(jump_height_m, 0.01),
		"saw_jump_anim": saw_jump_anim,
		"wall_push_delta_y_m": snappedf(wall_delta_y, 0.01),
		"wall_non_climb_ok": non_climb_ok,
	}


# ---------------------------------------------------------------------------
# 4. Vaulted Arcade Underpass + Dual Anti-Occlusion (Behind Building & Arch)
# ---------------------------------------------------------------------------
func _verify_arcade_and_dual_occlusion(town: Node, player: CharacterBody3D) -> void:
	var scw := town.call("get_stair_climb_waypoints") as Dictionary
	var arcade_wps: Array = scw.get("vaulted_arcade_route", []) as Array
	var arcade_vecs: Array[Vector3] = []
	for d_v in arcade_wps:
		if d_v is Dictionary and (d_v as Dictionary).has("pos"):
			arcade_vecs.append((d_v as Dictionary)["pos"] as Vector3)

	var arcade_ok := true
	if arcade_vecs.is_empty():
		_errors.append("vaulted_arcade_route missing")
		arcade_ok = false
	else:
		await _move_waypoints(town, player, arcade_vecs, true)
		await _move_waypoints(town, player, [Vector3(0.0, 0.0, -2.5)], false)
		await _wait_rt_seconds(0.55)
		if not player.is_on_floor() or absf(player.global_position.y) > 0.25:
			arcade_ok = false
			_errors.append("Player not on floor inside vaulted arcade: %s" % str(player.global_position))
		await _capture_milestone("ext_02_arcade_underpass.png", false, false)

	var arch_occ := town.call("get_occlusion_audit") as Dictionary
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 20.5)], true)

	# Climb T0 -> T1 West Wing cleanly around stalls (-18.5, 5, -10.5) behind MorningwindTavernInn (-26.5, 5.0, -3.0)
	var west_t1: Array[Vector3] = [
		Vector3(-7.6, 0.0, 20.5),
		Vector3(-15.5, 2.5, 20.5),
		Vector3(-15.5, 5.0, 12.6),
		Vector3(-15.5, 5.0, -12.5),
		Vector3(-22.0, 5.0, -12.5),
		Vector3(-26.5, 5.0, -9.2),
	]
	await _move_waypoints(town, player, west_t1, true, false)
	town.call("reset_camera_view")
	await _wait_rt_seconds(0.65)

	var bldg_occ := town.call("get_occlusion_audit") as Dictionary
	var bldg_sil := bool(bldg_occ.get("occlusion_silhouette_active", false))
	var bldg_faded := int(bldg_occ.get("faded_occluder_count", 0))
	var bldg_shader := bool(bldg_occ.get("silhouette_shader_mounted", false))
	await _capture_milestone("ext_03_occlusion_behind_building.png", false, false)

	_occlusion_metrics = {
		"vaulted_arcade_on_floor": arcade_ok,
		"arcade_audit": arch_occ,
		"behind_building_audit": bldg_occ,
		"silhouette_shader_mounted": bldg_shader,
		"behind_building_silhouette_active": bldg_sil,
		"behind_building_faded_count": bldg_faded,
		"behind_building_faded_names": bldg_occ.get("faded_names", []),
	}
	if not bldg_shader or not bldg_sil or bldg_faded < 1:
		_errors.append("Dual anti-occlusion check failed behind Tavern: %s" % str(bldg_occ))

	# Return cleanly down West stair back to T0 South (no dodge on stair!)
	await _move_waypoints(town, player, [
		Vector3(-22.0, 5.0, -12.5),
		Vector3(-15.5, 5.0, -12.5),
		Vector3(-15.5, 5.0, 12.6),
		Vector3(-15.5, 2.5, 20.5),
		Vector3(-7.6, 0.0, 20.5),
		Vector3(0.0, 0.0, 20.5),
		Vector3(0.0, 0.0, 26.0),
	], true, false)


# ---------------------------------------------------------------------------
# 5. Living Street NPC Chat, Open Workshops, >=2 Outdoor Chests & Bench [F]
# ---------------------------------------------------------------------------
func _verify_street_npcs_workshops_and_outdoor_chests(town: Node, player: CharacterBody3D) -> void:
	# Walk to an unobstructed T0 outdoor living NPC far from doors/workshops/benches
	var living_recs: Variant = town.get("_outdoor_npc_records")
	var chat_ok := false
	if living_recs is Array and not (living_recs as Array).is_empty():
		var target_npc: Node3D = null
		var preferred_ids := ["merchant_south_market", "guard_south_gate_patrol", "guard_vault_arcade"]
		for pid in preferred_ids:
			for rv in (living_recs as Array):
				var rd := rv as Dictionary
				if str(rd.get("id", "")) == pid:
					var nn := rd.get("node", null) as Node3D
					if nn != null and is_instance_valid(nn):
						target_npc = nn
						break
			if target_npc != null:
				break
		if target_npc == null:
			var min_d := INF
			for rv in (living_recs as Array):
				var rd := rv as Dictionary
				var nn := rd.get("node", null) as Node3D
				if nn != null and is_instance_valid(nn) and absf(nn.global_position.y) < 0.35:
					var d := nn.global_position.distance_to(player.global_position)
					if d < min_d:
						min_d = d
						target_npc = nn
		if target_npc != null:
			for _attempt in range(3):
				await _walk_near_node_xz(town, player, target_npc, 1.25, 6.0)
				_face_player_toward_pos(town, player, target_npc.global_position)
				await _wait_rt_seconds(0.14)
				if _is_prompt_visible(town) and _get_prompt_text(town).contains("交谈"):
					break
			await _send_key_tap(KEY_F)
			await _wait_rt_seconds(0.32)
			if bool(town.call("is_dialogue_active")):
				_audit_speech_bubble_layout(town, "street_living_npc")
				chat_ok = true
				while bool(town.call("is_dialogue_active")):
					await _send_key_tap(KEY_F)
					await _wait_rt_seconds(0.18)
			elif bool(town.call("is_inspect_popup_open")):
				await _send_key_tap(KEY_F)
				await _wait_rt_seconds(0.15)
	if not chat_ok:
		_errors.append("Failed to converse with outdoor living NPC (at %s, prompt='%s')" % [str(player.global_position), _get_prompt_text(town)])

	# Verify 5 open workshops present & inspect T0 open_bakery_courtyard ((25.6, 0.0, 22.8))
	var workshops := town.call("get_open_workshops") as Array
	if workshops.size() < 5:
		_errors.append("Expected >= 5 open workshops, got %d" % workshops.size())

	# Route South of T0_T1_East stair (z=18.6..22.4) & clear of Mia (21.8, 26.0) and Bakery building (28.2, 25.5)
	await _move_waypoints(town, player, [
		Vector3(0.0, 0.0, 27.8),
		Vector3(16.5, 0.0, 27.8),
		Vector3(24.0, 0.0, 24.5),
		Vector3(25.2, 0.0, 22.8),
	], true)
	await _wait_rt_seconds(0.18)
	if not _get_prompt_text(town).contains("参观"):
		await _move_waypoints(town, player, [Vector3(25.6, 0.0, 22.8)], false)
		await _wait_rt_seconds(0.14)
	await _send_key_tap(KEY_F)
	await _wait_rt_seconds(0.28)
	var insp_ok := bool(town.call("is_inspect_popup_open"))
	if insp_ok:
		await _send_key_tap(KEY_F)
		await _wait_rt_seconds(0.16)
	while bool(town.call("is_dialogue_active")):
		await _send_key_tap(KEY_F)
		await _wait_rt_seconds(0.16)
	if not insp_ok:
		_errors.append("Open workshop inspect popup failed at open_bakery_courtyard (at %s, prompt='%s')" % [str(player.global_position), _get_prompt_text(town)])

	# Test outdoor bench sit & stand via trigger_nearest_seat() / [F] from front (+X) of seat_t0_south_avenue (-6.8, 0, 38)
	var seats := town.call("get_interactive_seats") as Array
	var seat_ok := false
	for sv in seats:
		var sd := sv as Dictionary
		var spos := sd.get("sit_pos", sd.get("pos", Vector3.ZERO)) as Vector3
		if absf(spos.y) < 0.40:
			var yaw_r := deg_to_rad(float(sd.get("facing_yaw_deg", 0.0)))
			var approach_pt := spos + Vector3(sin(yaw_r), 0.0, cos(yaw_r)) * 1.15
			await _move_waypoints(town, player, [Vector3(24.0, 0.0, 28.0), Vector3(0.0, 0.0, 36.0), approach_pt], true)
			await _wait_rt_seconds(0.15)
			seat_ok = bool(town.call("trigger_nearest_seat"))
			await _wait_rt_seconds(0.25)
			await _send_key_tap(KEY_F) # Stand up via [F]
			await _wait_rt_seconds(0.18)
			break
	if not seat_ok:
		_errors.append("Outdoor bench sit/stand check failed (at %s)" % str(player.global_position))

	# Open first outdoor chest on T1 East alcove (31.5, 5.0, -11.5) routing North of blue_stalls ((18.5, 5, -10.5))
	var outdoor_chests := town.call("get_outdoor_chests") as Array
	var opened_outdoor: Array[String] = []
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 20.5)], true, true)
	await _move_waypoints(town, player, [
		Vector3(7.6, 0.0, 20.5),
		Vector3(15.5, 2.5, 20.5),
		Vector3(15.5, 5.0, 12.6),
		Vector3(15.5, 5.0, 4.0),
		Vector3(15.5, 5.0, -12.8),
		Vector3(30.2, 5.0, -12.8),
		Vector3(30.2, 5.0, -11.5),
	], true, false)
	var g0 := int(GameState.gold)
	var ch1_res := town.call("trigger_nearest_chest") as Dictionary
	await _wait_rt_seconds(0.42)
	var anti_dupe_ok := false
	if not bool(ch1_res.get("ok", false)):
		_errors.append("Failed to open outdoor chest 1 (chest_city_t1_alcove): %s" % str(ch1_res))
	else:
		opened_outdoor.append(str(ch1_res.get("chest_id", "chest_city_t1_alcove")))
		var dup_res := GameState.claim_treasure_chest("chest_city_t1_alcove", 100, "honey_bread", "蜂蜜烤面包", 2)
		anti_dupe_ok = (not bool(dup_res.get("ok", true))) and int(GameState.gold) == g0 + 100
		if not anti_dupe_ok:
			_errors.append("Outdoor chest anti-duplicate check failed: %s" % str(dup_res))
	await _capture_milestone("ext_16_living_npcs_and_chest.png", false, false)

	_outdoor_chests_metrics = {
		"opened_ids": opened_outdoor,
		"anti_duplicate_ok": anti_dupe_ok,
		"outdoor_total_chests": outdoor_chests.size(),
		"outdoor_bench_sit_stand_ok": seat_ok,
		"open_workshop_count": workshops.size(),
		"open_workshop_inspect_ok": insp_ok,
	}

	# Return down East stair via center avenue (0, 0, 20.5) to T0 south spawn ready for full 0 -> +22m climb
	await _move_waypoints(town, player, [
		Vector3(30.2, 5.0, -12.8),
		Vector3(15.5, 5.0, -12.8),
		Vector3(15.5, 5.0, 4.0),
		Vector3(15.5, 5.0, 12.6),
		Vector3(15.5, 2.5, 20.5),
		Vector3(7.6, 0.0, 20.5),
		Vector3(0.0, 0.0, 20.5),
		Vector3(0.0, 0.0, 47.0),
	], true, false)


# ---------------------------------------------------------------------------
# 6. XC2 5-Tier 0 -> +22m Modular Stairs + Morris P0_S01 + +22m Glider >= 40m
# ---------------------------------------------------------------------------
func _verify_xc2_stairs_morris_and_glide(town: Node, player: CharacterBody3D) -> void:
	var scw := town.call("get_stair_climb_waypoints") as Dictionary
	var route: Array = scw.get("route", []) as Array
	if route.is_empty():
		_errors.append("stair_climb_waypoints.route empty")
		return

	var step_logs: Array[Dictionary] = []
	var reached_elevs := {"0": false, "5": false, "10": false, "16": false, "22": false}
	var all_on_floor := true
	var morris_done := false
	var stairs_shot_taken := false

	for wp_v in route:
		var wd := wp_v as Dictionary
		var sname := str(wd.get("step_name", ""))
		var elev := float(wd.get("elevation_m", 0.0))
		var pos := wd.get("pos", Vector3.ZERO) as Vector3
		if sname == "t0_t1_east_foot":
			await _move_player_3d_to(town, player, Vector3(0.0, 0.0, 20.5), true, 12.0, false)
		await _move_player_3d_to(town, player, pos, true, 12.0, false)
		await get_tree().process_frame
		var on_fl := player.is_on_floor()
		print("[R18-STEP] %s pos=%s exp_y=%.2f on_floor=%s" % [sname, str(player.global_position), elev, str(on_fl)])
		var y_err := absf(player.global_position.y - elev)
		if not on_fl or y_err > 0.45:
			all_on_floor = false
			_errors.append("Stair waypoint '%s' failed: on_floor=%s y=%.2f expected=%.2f" % [sname, str(on_fl), player.global_position.y, elev])
		step_logs.append({
			"step": sname,
			"expected_y": snappedf(elev, 0.01),
			"actual_y": snappedf(player.global_position.y, 0.02),
			"on_floor": on_fl,
		})
		for key_y in reached_elevs.keys():
			if absf(player.global_position.y - float(key_y)) <= 0.35 and on_fl:
				reached_elevs[key_y] = true

		# On T2 (+10m) central plaza, talk to Morris (P0_S01 Beat 1)
		if sname == "t2_central_plaza" and not morris_done:
			await _verify_morris_p0_s01_on_t2(town, player)
			morris_done = true
			await _move_player_3d_to(town, player, pos, true, 8.0)

		# Capture clean view of monumental stairs climbing toward T3/T4
		if sname == "t3_sacred_arrival" and not stairs_shot_taken:
			await _send_key_tap(KEY_E)
			await _wait_rt_seconds(0.50)
			await _capture_milestone("ext_05_modular_stairs_t3_t4.png", false, false)
			await _send_key_tap(KEY_R)
			await _wait_rt_seconds(0.45)
			stairs_shot_taken = true

	# Also verify second outdoor chest on T4 crown (-39.5, 22.0, -39.5) before gliding
	await _move_waypoints(town, player, [
		Vector3(-31.2, 22.0, -33.0),
		Vector3(-38.0, 22.0, -39.0),
	], true)
	var ch4_res := town.call("trigger_nearest_chest") as Dictionary
	await _wait_rt_seconds(0.35)
	if bool(ch4_res.get("ok", false)):
		(_outdoor_chests_metrics["opened_ids"] as Array).append(str(ch4_res.get("chest_id", "chest_city_t4_crown")))
	else:
		_errors.append("Failed to open T4 crown outdoor chest: %s" % str(ch4_res))

	# Move back onto +22m glide launch pad (-26.2, 22.0, -18.0)
	await _move_waypoints(town, player, [
		Vector3(-31.2, 22.0, -33.0),
		Vector3(-31.2, 22.0, -23.5),
		Vector3(-26.2, 22.0, -23.5),
		Vector3(-26.2, 22.0, -18.0),
	], true)
	await _wait_rt_seconds(0.25)

	# Verify high-deck patrol bounty registered
	var b_patrol := GameState.get_bounty_status("bounty_patrol_decks")
	if int(b_patrol.get("progress", 0)) < 1:
		_errors.append("High-deck patrol bounty event did not trigger on +22m terrace")

	for ek in reached_elevs.keys():
		if not bool(reached_elevs[ek]):
			_errors.append("Stair climb missed elevation +%sm" % ek)

	_stair_climb_metrics = {
		"jump_free_all_on_floor": all_on_floor,
		"reached_elevations_m": reached_elevs,
		"waypoint_count": step_logs.size(),
		"waypoints": step_logs,
	}

	# Launch Windbell Glider from +22m launch pad toward target (21.0, 5.0, 11.5)
	var gr := town.call("get_glide_route") as Dictionary
	var g_launch := gr.get("launch_pos", Vector3(-26.2, 22.0, -18.0)) as Vector3
	var g_target := gr.get("target_pos", Vector3(21.0, 5.0, 11.5)) as Vector3
	var p_start := player.global_position
	var saw_glider_vis := false
	var glide_shot := false
	var stamina_min := 999.0

	var dir_to_tgt := Vector2(g_target.x - p_start.x, g_target.z - p_start.z).normalized()
	town.call("set_demo_input", dir_to_tgt, false)
	await _wait_rt_seconds(0.08)
	var glide_ok := bool(town.call("trigger_glide"))
	if not glide_ok:
		_errors.append("trigger_glide() returned false at +22m launch pad")

	var g_ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - g_ms < 14000:
		var dx := g_target.x - player.global_position.x
		var dz := g_target.z - player.global_position.z
		var rem := Vector2(dx, dz).length()
		if rem > 0.6:
			town.call("set_demo_input", Vector2(dx, dz).normalized(), false)
		else:
			town.call("set_demo_input", Vector2.ZERO, false)
		await get_tree().process_frame
		var ms := town.call("get_movement_state") as Dictionary
		if bool(ms.get("glider_visible", false)):
			saw_glider_vis = true
		stamina_min = minf(stamina_min, float(ms.get("stamina", 100.0)))
		if saw_glider_vis and not glide_shot and (Time.get_ticks_msec() - g_ms) > 1800:
			await _capture_milestone("ext_07_glide_22m_overpass.png", false, false)
			glide_shot = true
		if (Time.get_ticks_msec() - g_ms) > 500 and player.is_on_floor() and str(ms.get("state", "")) == "ground":
			break
	town.call("set_demo_input", Vector2.ZERO, false)
	await _wait_rt_seconds(0.25)

	var p_land := player.global_position
	var horiz_dist := Vector2(p_land.x - g_launch.x, p_land.z - g_launch.z).length()
	var b_glide := GameState.get_bounty_status("bounty_sky_glide")
	if not saw_glider_vis or horiz_dist < 40.0 or not player.is_on_floor():
		_errors.append("Glider test failed: visible=%s horiz_dist=%.2fm on_floor=%s" % [str(saw_glider_vis), horiz_dist, str(player.is_on_floor())])
	_glider_metrics = {
		"glider_visible": saw_glider_vis,
		"launch_pos": _vec3_arr(g_launch),
		"land_pos": _vec3_arr(p_land),
		"horizontal_dist_m": snappedf(horiz_dist, 0.02),
		"min_stamina": snappedf(stamina_min, 0.1),
		"land_on_floor": player.is_on_floor(),
		"sky_glide_bounty_progress": int(b_glide.get("progress", 0)),
	}

	# Walk from T1 landing zone down East stair to T0
	await _move_waypoints(town, player, [
		Vector3(15.5, 5.0, 12.6),
		Vector3(15.5, 2.5, 20.5),
		Vector3(7.6, 0.0, 20.5),
		Vector3(0.0, 0.0, 20.5),
	], true, false)


func _verify_morris_p0_s01_on_t2(town: Node, player: CharacterBody3D) -> void:
	var morris_pos := town.call("get_npc_position", "morris") as Vector3
	var approach := morris_pos + Vector3(-1.05, 0.0, 0.15)
	await _move_player_3d_to(town, player, approach, false, 8.0)
	await _wait_rt_seconds(0.14)
	await _send_key_tap(KEY_E)
	await _wait_rt_seconds(0.50)

	var pre_m := Vector2(player.global_position.x - morris_pos.x, player.global_position.z - morris_pos.z).length()
	await _send_key_tap(KEY_F)
	var runner := await _wait_for_active_dialogue_runner(town, 4.0)
	if runner == null:
		_errors.append("P0_S01 Beat 1 (Morris on T2) failed to activate on [F]")
		await _send_key_tap(KEY_R)
		return
	await _wait_rt_seconds(0.32)
	var post_m := Vector2(player.global_position.x - morris_pos.x, player.global_position.z - morris_pos.z).length()
	var sp: Dictionary = town.call("get_last_dialogue_spacing") as Dictionary
	var stepped := bool(sp.get("stepped_back", false))
	await _drive_dialogue_with_keys(runner, {}, func(nid: String, _cg_id: String):
		if nid == "P0_S01_002":
			await _wait_rt_seconds(0.25)
			_audit_speech_bubble_layout(town, "P0_S01_002")
			await _capture_milestone("ext_04_t2_plaza_morris_p0_s01.png", false, false)
	)
	await _send_key_tap(KEY_R)
	await _wait_rt_seconds(0.50)
	_morris_metrics = {
		"pos": _vec3_arr(morris_pos),
		"pre_m": snappedf(pre_m, 0.002),
		"post_m": snappedf(post_m, 0.002),
		"stepped_back": stepped,
		"stage_after": str(GameState.prologue_stage),
	}
	if post_m < 1.35 or str(GameState.prologue_stage) != "p0_s01_mia":
		_errors.append("Morris P0_S01 check failed: post_m=%.2f stage=%s" % [post_m, str(GameState.prologue_stage)])


# ---------------------------------------------------------------------------
# 7. Dual Outdoor Lifts: city_lift_lower & city_lift_upper
# ---------------------------------------------------------------------------
func _verify_dual_outdoor_lifts(town: Node, player: CharacterBody3D) -> void:
	var lifts := town.call("get_outdoor_lifts") as Array
	var lift_logs := {}

	# Walk through T0 central arcade to city_lift_lower (11.8, 0.0, -5.5)
	await _move_waypoints(town, player, [
		Vector3(7.6, 0.0, 20.5),
		Vector3(0.0, 0.0, 20.5),
		Vector3(0.0, 0.0, -14.0),
		Vector3(11.8, 0.0, -14.0),
		Vector3(11.8, 0.0, -7.75),
		Vector3(11.8, 0.0, -5.5),
	], true)
	var low_stops: Array[Dictionary] = []
	for s_idx in [1, 2]:
		var act := bool(town.call("activate_nearest_lift", s_idx))
		if not act:
			_errors.append("city_lift_lower failed to activate stop %d" % s_idx)
		var l_ms := Time.get_ticks_msec()
		while Time.get_ticks_msec() - l_ms < 5000 and bool(town.call("is_lift_active")):
			await get_tree().process_frame
		await _wait_rt_seconds(0.18)
		var exp_y := 5.0 if s_idx == 1 else 10.0
		var on_fl := player.is_on_floor()
		if not on_fl or absf(player.global_position.y - exp_y) > 0.30:
			_errors.append("city_lift_lower stop %d mismatch: y=%.2f on_floor=%s" % [s_idx, player.global_position.y, str(on_fl)])
		low_stops.append({"stop_idx": s_idx, "y": snappedf(player.global_position.y, 0.02), "on_floor": on_fl})
	lift_logs["city_lift_lower"] = low_stops

	# Step off city_lift_lower at T2 (+10.0m) -> South lane z=+1.05 (clear of Fountain & guard_west_skybridge) -> NW Lift Spur -> city_lift_upper (-22, 10, -21)
	await _move_waypoints(town, player, [
		Vector3(9.5, 10.0, -5.5),
		Vector3(7.0, 10.0, 1.05),
		Vector3(-12.0, 10.0, 1.05),
		Vector3(-22.0, 10.0, 1.05),
		Vector3(-22.0, 10.0, -18.75),
		Vector3(-22.0, 10.0, -21.0),
	], true)
	var up_stops: Array[Dictionary] = []
	for s_idx in [1, 2]:
		var act := bool(town.call("activate_nearest_lift", s_idx))
		if not act:
			_errors.append("city_lift_upper failed to activate stop %d" % s_idx)
		var l_ms := Time.get_ticks_msec()
		while Time.get_ticks_msec() - l_ms < 5000 and bool(town.call("is_lift_active")):
			await get_tree().process_frame
		await _wait_rt_seconds(0.18)
		var exp_y := 16.0 if s_idx == 1 else 22.0
		var on_fl := player.is_on_floor()
		if not on_fl or absf(player.global_position.y - exp_y) > 0.30:
			_errors.append("city_lift_upper stop %d mismatch: y=%.2f on_floor=%s" % [s_idx, player.global_position.y, str(on_fl)])
		if s_idx == 1:
			await _capture_milestone("ext_06_outdoor_lifts.png", false, false)
		up_stops.append({"stop_idx": s_idx, "y": snappedf(player.global_position.y, 0.02), "on_floor": on_fl})
	lift_logs["city_lift_upper"] = up_stops
	_outdoor_lifts_metrics = {"lift_count": lifts.size(), "stops": lift_logs}

	# Ride city_lift_upper back down to T2 (stop 0) -> T2 East -> T1 -> T0
	town.call("activate_nearest_lift", 0)
	var r_ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - r_ms < 5000 and bool(town.call("is_lift_active")):
		await get_tree().process_frame
	await _wait_rt_seconds(0.15)
	await _move_waypoints(town, player, [
		Vector3(-22.0, 10.0, -18.75),
		Vector3(-22.0, 10.0, 1.05),
		Vector3(-18.6, 10.0, 1.05),
		Vector3(-18.6, 7.5, 9.1),
		Vector3(-26.0, 5.0, 9.1),
		Vector3(-27.5, 5.0, 11.6),
		Vector3(-15.5, 5.0, 12.6),
		Vector3(-15.5, 2.5, 20.5),
		Vector3(-7.6, 0.0, 20.5),
		Vector3(0.0, 0.0, 20.5),
		Vector3(0.0, 0.0, 26.0),
	], true, false)


# ---------------------------------------------------------------------------
# 8. Mia P0_S01 Beat 2 + CG + North Gate P0_S02
# ---------------------------------------------------------------------------
func _verify_mia_and_north_gate_story(town: Node, player: CharacterBody3D) -> void:
	var mia_pos := town.call("get_npc_position", "mia") as Vector3
	var mia_app := mia_pos + Vector3(-1.05, 0.0, 0.14)
	await _move_waypoints(town, player, [Vector3(16.0, 0.0, 26.0), mia_app], true)
	await _wait_rt_seconds(0.15)

	var p_txt := _get_prompt_text(town)
	var prio_ok := _is_prompt_visible(town) and p_txt.begins_with("[F]") and p_txt.contains("米娅")
	var mia_pre := Vector2(player.global_position.x - mia_pos.x, player.global_position.z - mia_pos.z).length()
	await _send_key_tap(KEY_F)
	var runner := await _wait_for_active_dialogue_runner(town, 4.0)
	var no_hijack := not bool(town.call("is_in_interior"))
	if runner == null or not no_hijack:
		_errors.append("P0_S01 Beat 2 (Mia) failed or interior hijacked")
		return
	await _wait_rt_seconds(0.32)
	var mia_post := Vector2(player.global_position.x - mia_pos.x, player.global_position.z - mia_pos.z).length()
	var cg_shot_taken := false
	await _drive_dialogue_with_keys(runner, {"P0_S01_018": 1}, func(nid: String, cg_id: String):
		if nid == "P0_S01_010":
			await _wait_rt_seconds(0.25)
			_audit_speech_bubble_layout(town, "P0_S01_010")
			await _capture_milestone("ext_13_mia_bakery_p0_s01.png", false, false)
		elif cg_id == "cg_p0_01_mia_charm" and not _cg01_verified:
			if nid == "P0_S01_020a" or nid == "P0_S01_020b":
				await _wait_rt_seconds(0.30)
				_audit_cg_overlay_not_fallback(town, cg_id)
				if not cg_shot_taken:
					await _capture_milestone("ext_14_mia_cg_p0_01.png", false, false)
					cg_shot_taken = true
				_cg01_verified = true
	)
	_mia_metrics = {
		"prompt_priority_ok": prio_ok,
		"pre_m": snappedf(mia_pre, 0.002),
		"post_m": snappedf(mia_post, 0.002),
		"no_interior_hijack": no_hijack,
		"cg01_verified": _cg01_verified,
		"stage_after": str(GameState.prologue_stage),
	}
	if not prio_ok or not _cg01_verified or str(GameState.prologue_stage) != "p0_s02_north_gate":
		_errors.append("Mia P0_S01 verification incomplete: %s" % str(_mia_metrics))

	# North Gate P0_S02 (Baron & Lina)
	await _move_waypoints(town, player, [
		Vector3(16.0, 0.0, 26.0),
		Vector3(0.0, 0.0, 26.0),
		Vector3(0.0, 0.0, -26.0),
		Vector3(0.0, 0.0, -44.2),
	], true)
	var r2 := await _wait_for_active_dialogue_runner(town, 3.0)
	if r2 == null:
		await _send_key_tap(KEY_F)
		r2 = await _wait_for_active_dialogue_runner(town, 3.0)
	if r2 == null:
		_errors.append("P0_S02 North Gate DialogueRunner did not activate")
	else:
		await _drive_dialogue_with_keys(r2, {"P0_S02_012": 0}, func(nid: String, _cg_id: String):
			if nid == "P0_S02_003":
				await _wait_rt_seconds(0.25)
				_audit_speech_bubble_layout(town, "P0_S02_003")
				await _capture_milestone("ext_15_north_gate_p0_s02.png", false, false)
		)
	var stage_free := str(GameState.prologue_stage)
	_north_gate_metrics = {"stage_after": stage_free, "slice_free_roam_ok": stage_free == "slice_free_roam"}
	if stage_free != "slice_free_roam":
		_errors.append("Expected prologue_stage='slice_free_roam' after P0_S02, got '%s'" % stage_free)


# ---------------------------------------------------------------------------
# 9. Four Square Outer Districts (East / West / South / North)
# ---------------------------------------------------------------------------
func _verify_four_outer_districts(town: Node, player: CharacterBody3D) -> void:
	var odw := town.call("get_outer_district_waypoints") as Dictionary
	var dist_logs := {}

	# A) North Highland Pasture & Watchpost (0 -> 4 -> 8 -> +11.5m)
	await _walk_district(town, player, odw.get("north_highland_watchpost", []) as Array, "north_highland_watchpost", "ext_12_district_north_watchpost.png", dist_logs)
	await _move_waypoints(town, player, [Vector3(13.4, 8.0, -114.5), Vector3(15.4, 8.0, -106.5), Vector3(0.0, 8.0, -104.5), Vector3(0.0, 4.0, -83.5), Vector3(0.0, 0.0, -54.0)], true)

	# Cross through T0 vaulted arcade North->East -> East Terraced Farmland (0 -> 2.5 -> 5.0m)
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 0.0), Vector3(54.0, 0.0, 0.0)], true)
	await _walk_district(town, player, odw.get("east_farmland", []) as Array, "east_farmland", "ext_09_district_east_farm.png", dist_logs)
	await _move_waypoints(town, player, [Vector3(107.5, 5.0, 0.0), Vector3(81.5, 2.5, 0.0), Vector3(54.0, 0.0, 0.0)], true)

	# Cross through T0 arcade East->South -> South Merchant Road & Stone Harbor Pier
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 54.0)], true)
	await _walk_district(town, player, odw.get("south_harbor", []) as Array, "south_harbor", "ext_11_district_south_harbor.png", dist_logs)
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 96.0), Vector3(22.0, 0.0, 96.0), Vector3(22.0, 0.04, 117.0), Vector3(0.0, 0.0, 96.0), Vector3(0.0, 0.0, 54.0)], true)

	# Cross through T0 arcade South->West -> West Ancient Forest, Waterfall Bridge & Moss Ruins (0 -> 3 -> 6m)
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 0.0), Vector3(-54.0, 0.0, 0.0)], true)
	await _walk_district(town, player, odw.get("west_forest_ruins", []) as Array, "west_forest_ruins", "ext_10_district_west_ruins.png", dist_logs)
	await _move_waypoints(town, player, [Vector3(-108.5, 6.0, 6.0), Vector3(-82.5, 3.0, 0.0), Vector3(-54.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 31.0), Vector3(-12.0, 0.0, 31.0)], true)

	_outer_districts_metrics = dist_logs


func _walk_district(town: Node, player: CharacterBody3D, wps: Array, key_name: String, shot_name: String, logs: Dictionary) -> void:
	if wps.is_empty():
		_errors.append("Outer district waypoints empty: %s" % key_name)
		return
	var all_on := true
	var last_elev := 0.0
	for wp_v in wps:
		var wd := wp_v as Dictionary
		var pos := wd.get("pos", Vector3.ZERO) as Vector3
		last_elev = float(wd.get("elevation_m", 0.0))
		await _move_player_3d_to(town, player, pos, true, 12.0, false)
		await get_tree().process_frame
		if not player.is_on_floor() or absf(player.global_position.y - last_elev) > 0.45:
			all_on = false
			_errors.append("Outer district '%s' step '%s' off floor (y=%.2f exp=%.2f)" % [key_name, str(wd.get("step_name", "")), player.global_position.y, last_elev])
	await _wait_rt_seconds(0.22)
	await _capture_milestone(shot_name, true, false)
	logs[key_name] = {
		"waypoints_count": wps.size(),
		"final_elevation_m": snappedf(player.global_position.y, 0.02),
		"all_on_floor": all_on,
	}


# ---------------------------------------------------------------------------
# 10. All 6 Layered Sliced Interiors + Full RPG Closure + Dual Pixel Border Audit
# ---------------------------------------------------------------------------
func _verify_all_6_interiors_and_rpg_closure(town: Node, player: CharacterBody3D) -> void:
	var doors := town.call("get_interior_doors") as Array
	var door_map := {}
	for d_v in doors:
		var dd := d_v as Dictionary
		door_map[str(dd.get("interior_id", ""))] = dd

	var shop_ui := town.call("get_shop_ui") as Node
	if shop_ui == null:
		_errors.append("TownShopUI missing from controller")
		return

	var total_indoor_npc_chats := 0
	var room_reports := {}

	for rid in INTERIOR_VISIT_ORDER:
		if not door_map.has(rid):
			_errors.append("Missing town door for interior '%s'" % rid)
			continue
		var door := door_map[rid] as Dictionary
		var door_pos := door.get("door_pos", Vector3.ZERO) as Vector3
		var approach_pos := door.get("return_pos", door_pos + Vector3(0.0, 0.0, 2.2)) as Vector3

		# Walk to building entrance in town (routing via safe tier approaches)
		await _walk_to_town_door(town, player, rid, approach_pos, door_pos)
		var out_pre := player.global_position

		# Enter via real [F]
		await _send_key_tap(KEY_F)
		var entered := await _wait_until_interior_state(town, true, 5.0)
		if not entered:
			_errors.append("Failed to enter interior '%s' via [F] at %s" % [rid, str(player.global_position)])
			continue
		await _wait_rt_seconds(0.25)

		print("[R18-ROOM] Entering ", rid)
		var room_info := town.call("get_current_room_info") as Dictionary
		var res := await _verify_single_interior_r18(town, player, shop_ui, rid, room_info)
		total_indoor_npc_chats += int(res.get("npcs_chatted", 0))
		room_reports[rid] = res
		print("[R18-ROOM] Finished ", rid, " min_fps=", res.get("min_fps"), " avg_fps=", res.get("avg_fps"), " dc=", res.get("draw_calls"), " chats=", res.get("npcs_chatted"))

		# Walk to exit mat & exit via [F]
		var exit_pos := _get_interior_exit_world_pos(town, room_info)
		await _move_player_3d_to(town, player, exit_pos + Vector3(0.0, 0.0, -0.55), true, 10.0)
		await _move_player_3d_to(town, player, exit_pos, false, 6.0)
		await _wait_rt_seconds(0.15)
		await _send_key_tap(KEY_F)
		var exited := await _wait_until_interior_state(town, false, 5.0)
		if not exited:
			_errors.append("Failed to exit interior '%s' via [F]" % rid)
			break
		await _wait_rt_seconds(0.20)
		var out_post := player.global_position
		var exit_err := Vector2(out_post.x - out_pre.x, out_post.z - out_pre.z).length()
		res["exit_error_m"] = snappedf(exit_err, 0.005)
		if exit_err > 0.85:
			_errors.append("Exit mismatch for '%s': %.2fm" % [rid, exit_err])

	if total_indoor_npc_chats < EXPECTED_INDOOR_TOTAL_NPCS:
		_errors.append("Expected %d indoor NPC dialogues, completed %d" % [EXPECTED_INDOOR_TOTAL_NPCS, total_indoor_npc_chats])

	_interior_metrics = {
		"rooms_verified": room_reports.size(),
		"total_indoor_npc_chats": total_indoor_npc_chats,
		"rooms": room_reports,
		"edge_audits": _interior_edge_audits,
	}


func _walk_to_town_door(town: Node, player: CharacterBody3D, rid: String, approach_pos: Vector3, door_pos: Vector3) -> void:
	var cur_y := player.global_position.y
	if rid == "weapon_smith_shop":
		await _move_waypoints(town, player, [Vector3(-18.0, 0.0, 30.5), approach_pos, door_pos], true)
	elif rid == "item_alchemy_shop":
		# From WeaponSmithShop South avenue (z=35.0, clear of blue_stalls (-9.5,32) & amber_stalls (-9.5,38)) -> T0->T1 East stair -> ItemAlchemyShop (28, 5, -4)
		await _move_waypoints(town, player, [
			Vector3(-19.5, 0.0, 35.0),
			Vector3(0.0, 0.0, 35.0),
			Vector3(0.0, 0.0, 20.5),
			Vector3(7.6, 0.0, 20.5),
			Vector3(15.5, 2.5, 20.5),
			Vector3(15.5, 5.0, 12.6),
			Vector3(15.5, 5.0, 4.0),
			Vector3(22.5, 5.0, -2.5),
			approach_pos,
			door_pos,
		], true, false)
	elif rid == "tavern_inn":
		# From T1 East across centered T1 South Promenade Bridge (z=10.5) to T1 West Tavern (-26.5, 5, -3)
		await _move_waypoints(town, player, [
			Vector3(22.5, 5.0, -2.5),
			Vector3(15.5, 5.0, 4.0),
			Vector3(15.5, 5.0, 10.5),
			Vector3(-15.5, 5.0, 10.5),
			Vector3(-15.5, 5.0, 4.0),
			Vector3(-21.5, 5.0, 0.5),
			approach_pos,
			door_pos,
		], true)
	elif rid == "adventurer_guild_hq":
		# From T1 West North of T1_T2_West_F2 (z=2.0) -> East aisle x=-15.5 -> South of mid-landing z=11.8 -> exact T1->T2 West stair -> Guild HQ (43, 10, -0.5)
		await _move_waypoints(town, player, [
			Vector3(-21.5, 5.0, 0.5),
			Vector3(-15.5, 5.0, 0.5),
			Vector3(-15.5, 5.0, 11.8),
			Vector3(-27.5, 5.0, 11.8),
			Vector3(-26.0, 5.0, 9.1),
			Vector3(-18.6, 7.5, 9.1),
			Vector3(-18.6, 10.0, 1.05),
			Vector3(0.0, 10.0, 1.5),
			Vector3(12.0, 10.0, 1.05),
			Vector3(34.0, 10.0, 1.05),
			approach_pos,
			door_pos,
		], true, false)
	elif rid == "grand_cathedral":
		# From T2 East (south lane z=+1.05 clear of guard_east_skybridge at z=-0.5) -> West clear lane (-4.5) around Fountain & NPC -> T3 -> Grand Cathedral (9.5, 16, -32.5)
		await _move_waypoints(town, player, [
			Vector3(34.0, 10.0, 1.05),
			Vector3(12.0, 10.0, 1.05),
			Vector3(6.5, 10.0, 0.25),
			Vector3(0.0, 10.0, 1.5),
			Vector3(-4.5, 10.0, 1.5),
			Vector3(-4.5, 10.0, -7.2),
			Vector3(0.0, 10.0, -10.1),
			Vector3(0.0, 13.0, -16.8),
			Vector3(0.0, 16.0, -23.5),
			Vector3(8.2, 16.0, -24.5),
			approach_pos,
			door_pos,
		], true, false)
	elif rid == "manor_clocktower":
		# From T3 -> down Triumphal stair to T2 -> around Fountain -> West Skybridge south lane z=+1.05 (clear of guard_west_skybridge z=-0.5) -> ManorClocktower (-43, 10, -2.5)
		await _move_waypoints(town, player, [
			Vector3(8.2, 16.0, -24.5),
			Vector3(0.0, 16.0, -23.5),
			Vector3(0.0, 13.0, -16.8),
			Vector3(0.0, 10.0, -10.1),
			Vector3(-4.5, 10.0, -7.2),
			Vector3(-4.5, 10.0, 1.5),
			Vector3(-12.0, 10.0, 1.05),
			Vector3(-34.0, 10.0, 1.05),
			approach_pos,
			door_pos,
		], true, false)
	else:
		await _move_waypoints(town, player, [approach_pos, door_pos], true)
	var _unused := cur_y


func _verify_single_interior_r18(town: Node, player: CharacterBody3D, shop_ui: Node, rid: String, room_info: Dictionary) -> Dictionary:
	var npcs_grounded := _check_indoor_npcs_grounded(town)
	if not npcs_grounded:
		_errors.append("Indoor NPC(s) ungrounded in '%s'" % rid)

	var z_targets: Array = room_info.get("zone_targets", []) as Array
	var zt_verified := {}
	var floor_slices_seen := {}
	var min_fps := 99999.0
	var sum_dc := 0.0
	var frames := 0
	var sum_us := 0

	# Check floor slicing & HUD floor pill right on entry (1F)
	_assert_floor_slice_and_pill(town, shop_ui, rid, "1F", floor_slices_seen)

	# Explore waypoints with live FPS/DrawCall profiling + slice checks
	var exp_wps: Array = room_info.get("explore_waypoints_world", []) as Array
	for wi in range(exp_wps.size()):
		var wp := exp_wps[wi] as Vector3
		var seg := await _walk_interior_segment_profiled(town, player, wp, z_targets, zt_verified, 3 if wi == 0 else 0)
		min_fps = minf(min_fps, float(seg["min_fps"]))
		sum_dc += float(seg["sum_dc"])
		frames += int(seg["frames"])
		sum_us += int(seg["us"])
		var cur_fl := town.call("get_active_floor_state") as Dictionary
		var cur_fid := str(cur_fl.get("floor_id", ""))
		if not cur_fid.is_empty():
			_assert_floor_slice_and_pill(town, shop_ui, rid, cur_fid, floor_slices_seen)

	# Room-specific functional interactions, RPG closure & milestone captures!
	var svc_list: Array = room_info.get("service_points", []) as Array
	var chatted_set := {}
	var functional_res := {}
	if rid == "weapon_smith_shop":
		functional_res = await _run_weapon_smith_checks(town, player, shop_ui, room_info, svc_list, chatted_set)
	elif rid == "item_alchemy_shop":
		functional_res = await _run_item_alchemy_checks(town, player, shop_ui, room_info, svc_list, chatted_set)
	elif rid == "tavern_inn":
		functional_res = await _run_tavern_inn_checks(town, player, shop_ui, room_info)
	elif rid == "adventurer_guild_hq":
		functional_res = await _run_guild_and_bag_checks(town, player, shop_ui, room_info, svc_list, chatted_set)
	elif rid == "grand_cathedral":
		functional_res = await _run_cathedral_checks(town, player, shop_ui, room_info, svc_list, chatted_set)
	elif rid == "manor_clocktower":
		functional_res = await _run_clocktower_checks(town, player, shop_ui, room_info, svc_list, chatted_set)

	# Talk to any remaining indoor NPCs on 1F (grounded 12/12) using proximity + [F]
	var npc_list: Array = room_info.get("indoor_npcs", []) as Array
	for n_v in npc_list:
		var nd := n_v as Dictionary
		var nid := str(nd.get("id", ""))
		if chatted_set.has(nid):
			continue
		if await _talk_to_indoor_npc_by_id(town, player, nid, rid, svc_list):
			chatted_set[nid] = true
	var chatted := chatted_set.size()

	var avg_fps := (float(frames) * 1000000.0) / float(maxi(1, sum_us))
	if min_fps > 90000.0:
		min_fps = avg_fps
	var avg_dc := int(round(sum_dc / float(maxi(1, frames))))

	if not _is_headless():
		if min_fps < 60.0:
			_errors.append("Interior '%s' min_fps %.1f < 60.0" % [rid, min_fps])
		if avg_dc >= 220:
			_errors.append("Interior '%s' avg draw_calls %d >= 220" % [rid, avg_dc])

	if zt_verified.size() < z_targets.size():
		_errors.append("Interior '%s' missed zone_targets: %d/%d" % [rid, zt_verified.size(), z_targets.size()])

	return {
		"min_fps": snappedf(min_fps, 0.1),
		"avg_fps": snappedf(avg_fps, 0.1),
		"draw_calls": avg_dc,
		"npcs_grounded": npcs_grounded,
		"npcs_chatted": chatted,
		"zones_verified": zt_verified,
		"floor_slices_verified": floor_slices_seen,
		"functional": functional_res,
	}


func _assert_floor_slice_and_pill(town: Node, shop_ui: Node, rid: String, expected_fid: String, seen_dict: Dictionary) -> void:
	var fl_st := town.call("get_active_floor_state") as Dictionary
	var active_fid := str(fl_st.get("floor_id", ""))
	var active_y := float(fl_st.get("y_base", 0.0))
	var active_idx := int(fl_st.get("active_idx", -1))
	var fl_layers_v: Variant = town.get("_active_floor_layers")
	var upper_hidden_ok := true
	if fl_layers_v is Array:
		for fl_v in (fl_layers_v as Array):
			var fl := fl_v as Dictionary
			var yb := float(fl.get("y_base", 0.0))
			var vroot := fl.get("visual_root", null) as Node3D
			if vroot != null and is_instance_valid(vroot):
				if yb > active_y + 0.50 and vroot.visible:
					upper_hidden_ok = false
					_errors.append("Interior '%s' upper floor '%s' stayed visible when on '%s'" % [rid, str(fl.get("floor_id", "")), active_fid])
	var ui_snap := shop_ui.call("get_ui_snapshot") as Dictionary
	var pill_ok := bool(ui_snap.get("floor_visible", false)) and int(ui_snap.get("floor_active_idx", -99)) == active_idx
	if not pill_ok:
		_errors.append("HUD floor pill mismatch in '%s': pill=%s active_idx=%d" % [rid, str(ui_snap), active_idx])
	seen_dict[active_fid] = {"upper_hidden_ok": upper_hidden_ok, "pill_ok": pill_ok, "y_base": active_y}
	var _u := expected_fid


# --- 10a. Weapon Smith Shop (1F Weapon/Armor Buy+Equip + 2F Armory Chest + Bench) ---
func _run_weapon_smith_checks(town: Node, player: CharacterBody3D, shop_ui: Node, room_info: Dictionary, svc_list: Array, chatted_set: Dictionary) -> Dictionary:
	await _move_player_3d_to(town, player, Vector3(0.10, INTERIOR_STAGE_Y, -2.00), true, 8.0)
	await _capture_milestone("int_01_weapon_smith_1f.png", false, true)

	var aren_idx := GameState.get_member_index_by_id("aren")
	var st_before := GameState.get_member_effective_stats(aren_idx)
	var gold_before := int(GameState.gold)

	town.call("open_shop_service", "weapon_shop")
	await _wait_rt_seconds(0.22)
	var buy_sw := shop_ui.call("qa_click_buy_gear", "windsteel_sword", aren_idx) as Dictionary
	var buy_ar := shop_ui.call("qa_click_buy_gear", "nightwatch_leather", aren_idx) as Dictionary
	await _wait_rt_seconds(0.20)
	await _capture_milestone("ui_01_weapon_shop.png", false, true)
	shop_ui.call("close_menu")
	await _wait_rt_seconds(0.15)

	var st_after := GameState.get_member_effective_stats(aren_idx)
	var gold_after := int(GameState.gold)
	var atk_delta := int(st_after.get("atk", 0)) - int(st_before.get("atk", 0))
	var def_delta := int(st_after.get("def", 0)) - int(st_before.get("def", 0))
	var hp_delta := int(st_after.get("max_hp", 0)) - int(st_before.get("max_hp", 0))
	if not bool(buy_sw.get("ok", false)) or not bool(buy_ar.get("ok", false)) or atk_delta <= 0 or def_delta <= 0 or (gold_before - gold_after) != 250:
		_errors.append("Weapon/Armor shop buy+equip failed: gold %d->%d atk+%d def+%d" % [gold_before, gold_after, atk_delta, def_delta])

	# Climb stair waypoints to 2F -> open chest_weapon_smith_2f + sit bench + chat smith_apprentice
	var st_wps: Array = room_info.get("stair_waypoints_world", []) as Array
	await _move_waypoints(town, player, st_wps, true)
	await _move_waypoints(town, player, [Vector3(-4.2, INTERIOR_STAGE_Y + 3.6, 5.2), Vector3(-5.0, INTERIOR_STAGE_Y + 3.6, 5.2)], true)
	var ch_res := town.call("trigger_nearest_chest") as Dictionary
	await _wait_rt_seconds(0.35)
	if not bool(ch_res.get("ok", false)):
		_errors.append("Failed to open weapon_smith_shop 2F chest: %s" % str(ch_res))
	await _capture_milestone("int_02_weapon_smith_2f.png", false, true)

	await _move_waypoints(town, player, [Vector3(1.60, INTERIOR_STAGE_Y + 3.6, 4.45)], true)
	var sit_ok := bool(town.call("trigger_nearest_seat"))
	await _wait_rt_seconds(0.18)
	await _send_key_tap(KEY_F)
	await _wait_rt_seconds(0.12)
	if not sit_ok:
		_errors.append("Weapon smith 2F bench sit failed")
	if await _talk_to_indoor_npc_by_id(town, player, "smith_apprentice", "weapon_smith_shop", svc_list):
		chatted_set["smith_apprentice"] = true

	# Return down stairs to 1F
	var rev := st_wps.duplicate()
	rev.reverse()
	await _move_waypoints(town, player, rev, true)

	_rpg_closure_metrics["weapon_shop"] = {
		"gold_spent": gold_before - gold_after,
		"aren_atk_before": int(st_before.get("atk", 0)),
		"aren_atk_after": int(st_after.get("atk", 0)),
		"aren_def_before": int(st_before.get("def", 0)),
		"aren_def_after": int(st_after.get("def", 0)),
		"aren_max_hp_delta": hp_delta,
		"chest_2f_opened": bool(ch_res.get("ok", false)),
		"bench_sit_ok": sit_ok,
	}
	return _rpg_closure_metrics["weapon_shop"]


# --- 10b. Item & Alchemy Shop (1F Item Buy + 2F Rotators + Alchemy Synth + Chest) ---
func _run_item_alchemy_checks(town: Node, player: CharacterBody3D, shop_ui: Node, room_info: Dictionary, svc_list: Array, chatted_set: Dictionary) -> Dictionary:
	await _move_player_3d_to(town, player, Vector3(-1.40, INTERIOR_STAGE_Y, -2.05), true, 8.0)
	await _capture_milestone("int_03_item_shop_1f.png", false, true)

	var herb0 := GameState.get_item_count("herb")
	var gold0 := int(GameState.gold)
	town.call("open_shop_service", "item_shop")
	await _wait_rt_seconds(0.20)
	var buy_it := shop_ui.call("qa_click_buy_item", "herb", 2) as Dictionary
	await _wait_rt_seconds(0.18)
	await _capture_milestone("ui_02_item_shop.png", false, true)
	shop_ui.call("close_menu")
	await _wait_rt_seconds(0.12)
	var herb1 := GameState.get_item_count("herb")
	if not bool(buy_it.get("ok", false)) or herb1 != herb0 + 2 or (gold0 - int(GameState.gold)) != 80:
		_errors.append("Item shop buy failed: herb %d->%d res=%s" % [herb0, herb1, str(buy_it)])

	# Climb to 2F Alchemy Lab
	var st_wps: Array = room_info.get("stair_waypoints_world", []) as Array
	await _move_waypoints(town, player, st_wps, true)
	await _move_waypoints(town, player, [Vector3(-3.55, INTERIOR_STAGE_Y + 3.6, -2.55)], true)
	var rot_m := await _measure_interior_rotators(town, 0.50)
	var rots_ok := int(rot_m.get("count", 0)) >= 4
	for d in (rot_m.get("deltas_deg", []) as Array):
		if float(d) < 5.0:
			rots_ok = false
	if not rots_ok:
		_errors.append("Alchemy lab 2F 4 rotators failed: %s" % str(rot_m))

	# Synthesize recipe_wind_elixir
	var elix0 := GameState.get_item_count("wind_elixir")
	var synth0 := int(GameState.total_syntheses)
	town.call("open_shop_service", "alchemy_synth")
	await _wait_rt_seconds(0.20)
	var synth_res := shop_ui.call("qa_click_synthesize", "recipe_wind_elixir") as Dictionary
	await _wait_rt_seconds(0.20)
	await _capture_milestone("ui_03_alchemy_synth.png", false, true)
	shop_ui.call("close_menu")
	await _wait_rt_seconds(0.12)
	if not bool(synth_res.get("ok", false)) or GameState.get_item_count("wind_elixir") != elix0 + 1 or int(GameState.total_syntheses) < synth0 + 1:
		_errors.append("Alchemy synthesis failed: %s" % str(synth_res))

	# Open 2F chest_alchemy_lab_2f + chat alchemy_master
	await _move_waypoints(town, player, [Vector3(-5.0, INTERIOR_STAGE_Y + 3.6, 4.8)], true)
	var ch_res := town.call("trigger_nearest_chest") as Dictionary
	await _wait_rt_seconds(0.32)
	if not bool(ch_res.get("ok", false)):
		_errors.append("Alchemy lab 2F chest failed: %s" % str(ch_res))
	await _capture_milestone("int_04_alchemy_lab_2f.png", false, true)
	if await _talk_to_indoor_npc_by_id(town, player, "alchemy_master", "item_alchemy_shop", svc_list):
		chatted_set["alchemy_master"] = true

	var rev := st_wps.duplicate()
	rev.reverse()
	await _move_waypoints(town, player, rev, true)

	_rpg_closure_metrics["item_and_alchemy"] = {
		"herb_bought": herb1 - herb0,
		"total_syntheses": int(GameState.total_syntheses),
		"wind_elixir_after_synth": GameState.get_item_count("wind_elixir"),
		"rotators_2f": rot_m,
		"chest_2f_opened": bool(ch_res.get("ok", false)),
	}
	return _rpg_closure_metrics["item_and_alchemy"]


# --- 10c. Tavern & Inn (B1 Cellar Slice+Chest, 1F 30G Party 100% Restore + Chair, 2F Guestrooms) ---
func _run_tavern_inn_checks(town: Node, player: CharacterBody3D, shop_ui: Node, room_info: Dictionary) -> Dictionary:
	# Walk down B1 wine cellar via stair waypoints
	var st_wps: Array = room_info.get("stair_waypoints_world", []) as Array
	# First segment (index 0..5) enters B1 (-3.2m)
	var to_b1: Array = []
	for i in range(mini(6, st_wps.size())):
		to_b1.append(st_wps[i])
	await _move_waypoints(town, player, to_b1, true)
	await _move_waypoints(town, player, [Vector3(6.8, INTERIOR_STAGE_Y - 3.2, 5.95), Vector3(3.2, INTERIOR_STAGE_Y - 3.2, 5.95), Vector3(0.4, INTERIOR_STAGE_Y - 3.2, -1.6), Vector3(-1.4, INTERIOR_STAGE_Y - 3.2, -4.6)], true)
	await _wait_rt_seconds(0.15)
	var b1_slice := town.call("get_active_floor_state") as Dictionary
	var ch_b1 := town.call("trigger_nearest_chest") as Dictionary
	await _wait_rt_seconds(0.32)
	if str(b1_slice.get("floor_id", "")) != "B1" or not bool(ch_b1.get("ok", false)):
		_errors.append("Tavern B1 cellar check failed: slice=%s chest=%s" % [str(b1_slice), str(ch_b1)])
	await _capture_milestone("int_05_tavern_cellar_b1.png", false, true)

	# Return to 1F
	await _move_waypoints(town, player, [Vector3(3.2, INTERIOR_STAGE_Y - 3.2, 5.95), Vector3(6.8, INTERIOR_STAGE_Y - 3.2, 5.0), Vector3(6.8, INTERIOR_STAGE_Y, 0.2), Vector3(4.2, INTERIOR_STAGE_Y, -1.2), Vector3(-0.2, INTERIOR_STAGE_Y, -2.85)], true)
	await _capture_milestone("int_06_tavern_1f.png", false, true)

	# Damage all 3 party members HP/MP, then rest at 30G Tavern Inn -> assert all 3 restored to 100%!
	for m in GameState.party:
		m["hp"] = maxi(1, int(m.get("max_hp", 100)) / 3)
		m["mp"] = maxi(0, int(m.get("max_mp", 50)) / 4)
	var gold0 := int(GameState.gold)
	town.call("open_shop_service", "inn_service")
	await _wait_rt_seconds(0.20)
	var inn_res := shop_ui.call("qa_click_inn_rest") as Dictionary
	await _wait_rt_seconds(0.20)
	await _capture_milestone("ui_04_tavern_inn.png", false, true)
	shop_ui.call("close_menu")
	await _wait_rt_seconds(0.12)

	var all_restored := true
	for m in GameState.party:
		if int(m.get("hp", -1)) != int(m.get("max_hp", 0)) or int(m.get("mp", -1)) != int(m.get("max_mp", 0)):
			all_restored = false
	if not bool(inn_res.get("ok", false)) or not all_restored or (gold0 - int(GameState.gold)) != 30:
		_errors.append("Tavern 30G Inn restore failed: gold=%d->%d restored=%s" % [gold0, int(GameState.gold), str(all_restored)])

	# Dining chair [F] sit/stand
	await _move_waypoints(town, player, [Vector3(-3.45, INTERIOR_STAGE_Y, -1.80)], true)
	var chair_ok := bool(town.call("trigger_nearest_seat"))
	await _wait_rt_seconds(0.18)
	await _send_key_tap(KEY_F)
	await _wait_rt_seconds(0.12)

	# Climb to 2F guestrooms and capture, then return cleanly via exact explore_waypoints (no dodge off stair!)
	await _move_waypoints(town, player, [
		Vector3(4.2, INTERIOR_STAGE_Y, -1.2),
		Vector3(6.8, INTERIOR_STAGE_Y, -1.2),
		Vector3(8.1, INTERIOR_STAGE_Y, -3.6),
		Vector3(8.1, INTERIOR_STAGE_Y, -5.6),
		Vector3(4.7, INTERIOR_STAGE_Y + 1.8, -5.6),
		Vector3(2.0, INTERIOR_STAGE_Y + 3.6, -5.6),
		Vector3(0.4, INTERIOR_STAGE_Y + 3.6, -5.6),
		Vector3(0.0, INTERIOR_STAGE_Y + 3.6, -2.4),
		Vector3(4.4, INTERIOR_STAGE_Y + 3.6, -2.4),
		Vector3(4.4, INTERIOR_STAGE_Y + 3.6, 2.6),
	], true, false)
	await _capture_milestone("int_07_tavern_rooms_2f.png", false, true)
	await _move_waypoints(town, player, [
		Vector3(4.4, INTERIOR_STAGE_Y + 3.6, -2.4),
		Vector3(0.4, INTERIOR_STAGE_Y + 3.6, -5.6),
		Vector3(2.0, INTERIOR_STAGE_Y + 3.6, -5.6),
		Vector3(4.7, INTERIOR_STAGE_Y + 1.8, -5.6),
		Vector3(7.4, INTERIOR_STAGE_Y, -5.6),
		Vector3(8.1, INTERIOR_STAGE_Y, -5.6),
		Vector3(8.1, INTERIOR_STAGE_Y, -2.4),
		Vector3(4.2, INTERIOR_STAGE_Y, -1.2),
		Vector3(-1.2, INTERIOR_STAGE_Y, 5.45),
	], true, false)
	if absf(player.global_position.y - INTERIOR_STAGE_Y) > 0.45:
		_errors.append("Tavern 2F->1F stair descent remained at y=%.2f (expected %.2f)" % [player.global_position.y, INTERIOR_STAGE_Y])

	_rpg_closure_metrics["tavern_inn"] = {
		"inn_rest_cost": gold0 - int(GameState.gold),
		"all_party_100pct_restored": all_restored,
		"b1_chest_opened": bool(ch_b1.get("ok", false)),
		"dining_chair_sit_ok": chair_ok,
	}
	return _rpg_closure_metrics["tavern_inn"]


# --- 10d. Adventurer Guild HQ + Bounties Turn-In + 2F Chest + [B] Bag/Equip UI ---
func _run_guild_and_bag_checks(town: Node, player: CharacterBody3D, shop_ui: Node, room_info: Dictionary, svc_list: Array, chatted_set: Dictionary) -> Dictionary:
	await _move_player_3d_to(town, player, Vector3(-1.20, INTERIOR_STAGE_Y, -2.75), true, 8.0)
	await _capture_milestone("int_08_guild_hall_1f.png", false, true)

	var gold0 := int(GameState.gold)
	town.call("open_shop_service", "guild_bounties")
	await _wait_rt_seconds(0.20)
	var b1_acc := shop_ui.call("qa_click_bounty_action", "bounty_patrol_decks") as Dictionary
	var b1_done := shop_ui.call("qa_click_bounty_action", "bounty_patrol_decks") as Dictionary
	var b2_acc := shop_ui.call("qa_click_bounty_action", "bounty_sky_glide") as Dictionary
	var b2_done := shop_ui.call("qa_click_bounty_action", "bounty_sky_glide") as Dictionary
	var b3_acc := shop_ui.call("qa_click_bounty_action", "bounty_open_chests") as Dictionary
	var b3_done := shop_ui.call("qa_click_bounty_action", "bounty_open_chests") as Dictionary
	await _wait_rt_seconds(0.22)
	await _capture_milestone("ui_05_guild_bounties.png", false, true)
	shop_ui.call("close_menu")
	await _wait_rt_seconds(0.14)

	var bounty_gold := int(GameState.gold) - gold0
	if not bool(b1_done.get("ok", false)) or not bool(b2_done.get("ok", false)) or bounty_gold < 270:
		_errors.append("Guild bounties turn-in failed: gold_delta=%d b1=%s b2=%s b3=%s" % [bounty_gold, str(b1_done), str(b2_done), str(b3_done)])
	var _unused_acc := [b1_acc, b2_acc, b3_acc]

	# Test [B] Bag & Equipment modal + use_item!
	await _send_key_tap(KEY_B)
	await _wait_rt_seconds(0.24)
	var bag_snap := shop_ui.call("get_ui_snapshot") as Dictionary
	if not bool(bag_snap.get("menu_open", false)) or str(bag_snap.get("active_service", "")) != "bag_equip":
		_errors.append("[B] failed to open bag_equip UI: %s" % str(bag_snap))
	GameState.party[1]["hp"] = maxi(1, int(GameState.party[1].get("max_hp", 200)) - 40)
	var use_res := shop_ui.call("qa_click_use_item", "mint_salve", 1) as Dictionary
	if not bool(use_res.get("ok", false)):
		use_res = shop_ui.call("qa_click_use_item", "herb", 1) as Dictionary
	await _capture_milestone("ui_06_bag_equip.png", false, true)
	await _send_key_tap(KEY_B)
	await _wait_rt_seconds(0.16)

	# Climb 2F sandtable & chest_guild_hq_2f + chat guild_elder
	var st_wps: Array = room_info.get("stair_waypoints_world", []) as Array
	await _move_waypoints(town, player, st_wps, true)
	await _move_waypoints(town, player, [Vector3(2.4, INTERIOR_STAGE_Y + 3.6, -3.2), Vector3(-0.8, INTERIOR_STAGE_Y + 3.6, 2.0), Vector3(-5.8, INTERIOR_STAGE_Y + 3.6, 5.2)], true)
	var ch_res := town.call("trigger_nearest_chest") as Dictionary
	await _wait_rt_seconds(0.32)
	await _capture_milestone("int_09_guild_council_2f.png", false, true)
	if await _talk_to_indoor_npc_by_id(town, player, "guild_elder", "adventurer_guild_hq", svc_list):
		chatted_set["guild_elder"] = true
	var rev := st_wps.duplicate()
	rev.reverse()
	await _move_waypoints(town, player, rev, true)

	_rpg_closure_metrics["guild_and_bag"] = {
		"bounty_gold_earned": bounty_gold,
		"completed_bounties": GameState.completed_bounties.duplicate(),
		"bag_ui_opened_via_B": str(bag_snap.get("active_service", "")) == "bag_equip",
		"bag_use_item_ok": bool(use_res.get("ok", false)),
		"chest_2f_opened": bool(ch_res.get("ok", false)),
	}
	return _rpg_closure_metrics["guild_and_bag"]


# --- 10e. Grand Cathedral (B1 Lever+Gate+Chest, 1F Free Blessing & Cutaway Q/E, 2F Organ) ---
func _run_cathedral_checks(town: Node, player: CharacterBody3D, shop_ui: Node, _room_info: Dictionary, svc_list: Array, chatted_set: Dictionary) -> Dictionary:
	# Walk down B1 via East stair (disable dodge so player never sidesteps stair railings)
	await _move_waypoints(town, player, [
		Vector3(0.0, INTERIOR_STAGE_Y, 4.4),
		Vector3(2.6, INTERIOR_STAGE_Y, 4.4),
		Vector3(2.6, INTERIOR_STAGE_Y, 3.6),
		Vector3(2.6, INTERIOR_STAGE_Y - 3.2, -2.8),
		Vector3(2.6, INTERIOR_STAGE_Y - 3.2, -3.55),
		Vector3(3.1, INTERIOR_STAGE_Y - 3.2, -3.55),
	], true, false)
	var b1_slice := town.call("get_active_floor_state") as Dictionary
	# Verify chest locked BEFORE lever pull
	var pre_chest := town.call("trigger_nearest_chest") as Dictionary
	if not bool(pre_chest.get("locked", false)):
		_errors.append("Cathedral B1 chest was not locked before lever pull: %s" % str(pre_chest))

	# Pull cathedral_crypt_lever at (-3.30, -3.20, -3.80)
	await _move_waypoints(town, player, [Vector3(0.0, INTERIOR_STAGE_Y - 3.2, -2.5), Vector3(-2.5, INTERIOR_STAGE_Y - 3.2, -3.8)], true, false)
	var lv_res := town.call("trigger_nearest_lever") as Dictionary
	await _wait_rt_seconds(0.58)
	if not bool(lv_res.get("ok", false)):
		_errors.append("Cathedral B1 lever pull failed: %s" % str(lv_res))

	# Walk through raised crypt gate and open chest_cathedral_crypt_b1 + chat cathedral_warden on B1
	await _move_waypoints(town, player, [Vector3(0.0, INTERIOR_STAGE_Y - 3.2, -2.5), Vector3(3.1, INTERIOR_STAGE_Y - 3.2, -3.6), Vector3(3.1, INTERIOR_STAGE_Y - 3.2, -5.0)], true, false)
	var post_chest := town.call("trigger_nearest_chest") as Dictionary
	await _wait_rt_seconds(0.35)
	if not bool(post_chest.get("ok", false)):
		_errors.append("Cathedral B1 crypt chest failed after lever pull: %s" % str(post_chest))
	await _capture_milestone("int_10_cathedral_crypt_b1.png", false, true)
	await _move_waypoints(town, player, [
		Vector3(2.60, INTERIOR_STAGE_Y - 3.2, -3.55),
		Vector3(0.80, INTERIOR_STAGE_Y - 3.2, -3.55),
		Vector3(0.80, INTERIOR_STAGE_Y - 3.2, -2.0),
	], true, false)
	if await _talk_to_indoor_npc_by_id(town, player, "cathedral_warden", "grand_cathedral", svc_list):
		chatted_set["cathedral_warden"] = true

	# Return around sarcophagus via West stair to 1F Altar
	await _move_waypoints(town, player, [
		Vector3(0.0, INTERIOR_STAGE_Y - 3.2, -2.50),
		Vector3(-2.50, INTERIOR_STAGE_Y - 3.2, -3.60),
		Vector3(-2.60, INTERIOR_STAGE_Y - 3.2, -3.60),
		Vector3(-2.60, INTERIOR_STAGE_Y - 3.2, -2.80),
		Vector3(-2.60, INTERIOR_STAGE_Y, 3.60),
		Vector3(-4.80, INTERIOR_STAGE_Y, 4.40),
		Vector3(-4.80, INTERIOR_STAGE_Y, -4.80),
		Vector3(0.0, INTERIOR_STAGE_Y, -5.60),
		Vector3(0.0, INTERIOR_STAGE_Y + 0.48, -7.75),
	], true, false)

	# Free cathedral blessing check
	GameState.party[1]["hp"] = 50
	GameState.party[1]["mp"] = 5
	var g0 := int(GameState.gold)
	town.call("open_shop_service", "cathedral_blessing")
	await _wait_rt_seconds(0.18)
	var bl_res := shop_ui.call("qa_click_cathedral_bless") as Dictionary
	await _wait_rt_seconds(0.16)
	shop_ui.call("close_menu")
	var blessed_full := int(GameState.party[1]["hp"]) == int(GameState.party[1]["max_hp"]) and int(GameState.gold) == g0
	if not bool(bl_res.get("ok", false)) or not blessed_full:
		_errors.append("Cathedral free blessing check failed: %s" % str(bl_res))

	# Cutaway walls Q/E swap verification & 1F capture
	await _capture_milestone("int_11_cathedral_1f.png", false, true)
	var cw_before := town.call("get_cutaway_wall_states") as Array
	await _send_key_tap(KEY_E)
	await _send_key_tap(KEY_E)
	await _wait_rt_seconds(0.62)
	var cw_after := town.call("get_cutaway_wall_states") as Array
	await _capture_milestone("int_11b_cathedral_cutaway_qe.png", false, true)
	await _send_key_tap(KEY_R)
	await _wait_rt_seconds(0.45)

	var cw_changed := false
	for i in range(mini(cw_before.size(), cw_after.size())):
		if bool((cw_before[i] as Dictionary).get("visible", true)) != bool((cw_after[i] as Dictionary).get("visible", true)):
			cw_changed = true
			break
	if not cw_changed:
		_errors.append("Cutaway walls did not adapt across Q/E rotation in grand_cathedral")

	# 2F Organ loft capture (around pews via west aisle) + 1F pew sit
	await _move_waypoints(town, player, [
		Vector3(0.0, INTERIOR_STAGE_Y, -5.60),
		Vector3(-4.80, INTERIOR_STAGE_Y, -4.80),
		Vector3(-4.80, INTERIOR_STAGE_Y, 4.40),
		Vector3(-7.40, INTERIOR_STAGE_Y, 4.40),
		Vector3(-7.40, INTERIOR_STAGE_Y, 3.40),
		Vector3(-7.40, INTERIOR_STAGE_Y + 3.8, -2.40),
		Vector3(-7.40, INTERIOR_STAGE_Y + 3.8, -4.20),
		Vector3(0.0, INTERIOR_STAGE_Y + 3.8, -4.40),
	], true, false)
	await _capture_milestone("int_12_cathedral_organ_2f.png", false, true)
	await _move_waypoints(town, player, [
		Vector3(7.40, INTERIOR_STAGE_Y + 3.8, -4.20),
		Vector3(7.40, INTERIOR_STAGE_Y + 3.8, -2.40),
		Vector3(7.40, INTERIOR_STAGE_Y, 3.40),
		Vector3(7.40, INTERIOR_STAGE_Y, 6.35),
		Vector3(4.0, INTERIOR_STAGE_Y, 6.35),
		Vector3(4.0, INTERIOR_STAGE_Y, 6.18),
	], true, false)
	town.call("trigger_nearest_seat")
	await _wait_rt_seconds(0.16)
	await _send_key_tap(KEY_F)
	await _wait_rt_seconds(0.12)
	# Walk via center carpet aisle & z=+4.40 (clear of pews & B1 stairwell) to chat cathedral_sister & return near exit
	await _move_waypoints(town, player, [
		Vector3(4.0, INTERIOR_STAGE_Y, 6.35),
		Vector3(0.0, INTERIOR_STAGE_Y, 6.35),
		Vector3(0.0, INTERIOR_STAGE_Y, 4.40),
		Vector3(-4.80, INTERIOR_STAGE_Y, 4.40),
		Vector3(-4.80, INTERIOR_STAGE_Y, -4.80),
	], true, false)
	if await _talk_to_indoor_npc_by_id(town, player, "cathedral_sister", "grand_cathedral", svc_list):
		chatted_set["cathedral_sister"] = true
	await _move_waypoints(town, player, [
		Vector3(-4.80, INTERIOR_STAGE_Y, 4.40),
		Vector3(0.0, INTERIOR_STAGE_Y, 4.40),
		Vector3(0.0, INTERIOR_STAGE_Y, 8.20),
	], true, false)

	_rpg_closure_metrics["cathedral"] = {
		"b1_slice_floor": str(b1_slice.get("floor_id", "")),
		"crypt_chest_locked_pre_lever": bool(pre_chest.get("locked", false)),
		"crypt_lever_pulled": bool(lv_res.get("ok", false)),
		"crypt_chest_opened_post_lever": bool(post_chest.get("ok", false)),
		"free_blessing_ok": blessed_full,
		"cutaway_walls_qe_adapted": cw_changed,
	}
	return _rpg_closure_metrics["cathedral"]


# --- 10f. Manor & Clocktower (3-Stop Indoor Lift + 4 Gears 2x Speed + 3F Belfry Chest) ---
func _run_clocktower_checks(town: Node, player: CharacterBody3D, _shop_ui: Node, _room_info: Dictionary, svc_list: Array, chatted_set: Dictionary) -> Dictionary:
	await _move_waypoints(town, player, [Vector3(0.0, INTERIOR_STAGE_Y, 3.4)], true)
	await _capture_milestone("int_13_manor_lobby_1f.png", false, true)

	# Ride 3-stop indoor lift: 1F (0m) -> 2F (+3.6m) -> 3F (+7.2m)
	await _move_waypoints(town, player, [Vector3(-3.6, INTERIOR_STAGE_Y, -4.4), Vector3(-5.8, INTERIOR_STAGE_Y, -4.4)], true)
	var lift_stops: Array[Dictionary] = []
	for s_idx in [1, 2]:
		var act := bool(town.call("activate_nearest_lift", s_idx))
		if not act:
			_errors.append("manor_clocktower indoor lift failed at stop %d" % s_idx)
		var l_ms := Time.get_ticks_msec()
		while Time.get_ticks_msec() - l_ms < 5000 and bool(town.call("is_lift_active")):
			await get_tree().process_frame
		await _wait_rt_seconds(0.20)
		var fl := town.call("get_active_floor_state") as Dictionary
		var exp_y := INTERIOR_STAGE_Y + (3.6 if s_idx == 1 else 7.2)
		var on_fl := player.is_on_floor()
		if not on_fl or absf(player.global_position.y - exp_y) > 0.30:
			_errors.append("manor_clocktower lift stop %d off-floor/y: y=%.2f on_floor=%s" % [s_idx, player.global_position.y, str(on_fl)])
		lift_stops.append({"stop_idx": s_idx, "floor_id": str(fl.get("floor_id", "")), "on_floor": on_fl})

	# On 3F (+7.2m): open chest_manor_belfry_3f & capture 3F belfry
	await _move_waypoints(town, player, [Vector3(-4.8, INTERIOR_STAGE_Y + 7.2, -2.0), Vector3(-5.6, INTERIOR_STAGE_Y + 7.2, 5.2)], true, false)
	var ch3_res := town.call("trigger_nearest_chest") as Dictionary
	await _wait_rt_seconds(0.32)
	if not bool(ch3_res.get("ok", false)):
		_errors.append("Clocktower 3F belfry chest failed: %s" % str(ch3_res))
	await _capture_milestone("int_15_clocktower_belfry_3f.png", false, true)

	# Ride indoor lift down from 3F to 2F (stop 1) -> measure 4 meshing gears 1x vs 2x lever!
	await _move_waypoints(town, player, [Vector3(-4.8, INTERIOR_STAGE_Y + 7.2, -2.0), Vector3(-5.8, INTERIOR_STAGE_Y + 7.2, -4.4)], true, false)
	town.call("activate_nearest_lift", 1)
	var d_ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - d_ms < 5000 and bool(town.call("is_lift_active")):
		await get_tree().process_frame
	await _wait_rt_seconds(0.20)

	await _move_waypoints(town, player, [Vector3(-3.2, INTERIOR_STAGE_Y + 3.6, -4.4), Vector3(0.0, INTERIOR_STAGE_Y + 3.6, -2.8)], true)
	var gears_1x := await _measure_interior_rotators(town, 0.50)
	var deltas_1x_all: Array = gears_1x.get("deltas_deg", []) as Array
	var deltas_1x: Array = deltas_1x_all.slice(0, mini(4, deltas_1x_all.size()))
	var min_1x := 999.0
	for d in deltas_1x:
		min_1x = minf(min_1x, float(d))
	if deltas_1x.size() < 4 or min_1x < 5.0:
		_errors.append("Clocktower 2F 4 gears base rotation < 5deg in 0.5s: %s" % str(gears_1x))

	# Pull clocktower_gear_lever -> assert 4 clocktower_gears each >= 10deg in 0.5s (2x speed!)
	var lv2_res := town.call("trigger_nearest_lever") as Dictionary
	await _wait_rt_seconds(0.15)
	var gears_2x := await _measure_interior_rotators(town, 0.50)
	var deltas_2x_all: Array = gears_2x.get("deltas_deg", []) as Array
	var deltas_2x: Array = deltas_2x_all.slice(0, mini(4, deltas_2x_all.size()))
	var min_2x := 999.0
	for d in deltas_2x:
		min_2x = minf(min_2x, float(d))
	if not bool(lv2_res.get("ok", false)) or deltas_2x.size() < 4 or min_2x < 10.0:
		_errors.append("Clocktower 2F gear lever 2x speed failed (min_2x=%.2f): %s" % [min_2x, str(gears_2x)])
	await _send_key_tap(KEY_Q)
	await _wait_rt_seconds(0.50)
	await _capture_milestone("int_14_clocktower_gears_2f.png", false, true)
	await _send_key_tap(KEY_R)
	await _wait_rt_seconds(0.45)
	if await _talk_to_indoor_npc_by_id(town, player, "clock_master", "manor_clocktower", svc_list):
		chatted_set["clock_master"] = true

	# Ride lift down to 1F (stop 0) -> ready to walk to NPCs/exit
	await _move_waypoints(town, player, [Vector3(-3.5, INTERIOR_STAGE_Y + 3.6, -4.4), Vector3(-5.8, INTERIOR_STAGE_Y + 3.6, -4.4)], true, false)
	town.call("activate_nearest_lift", 0)
	var f_ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - f_ms < 5000 and bool(town.call("is_lift_active")):
		await get_tree().process_frame
	await _wait_rt_seconds(0.18)
	await _move_waypoints(town, player, [Vector3(-3.6, INTERIOR_STAGE_Y, -4.4), Vector3(-4.2, INTERIOR_STAGE_Y, -1.2)], true, false)

	_rpg_closure_metrics["clocktower"] = {
		"indoor_lift_stops": lift_stops,
		"gears_count": deltas_1x.size(),
		"gears_1x_min_deg_0_5s": snappedf(min_1x, 0.02),
		"gears_2x_min_deg_0_5s": snappedf(min_2x, 0.02),
		"belfry_chest_3f_opened": bool(ch3_res.get("ok", false)),
	}
	return _rpg_closure_metrics["clocktower"]


# ---------------------------------------------------------------------------
# 11. [F9] Ash-Snow Wind-Stop & Cross-Transition Preservation
# ---------------------------------------------------------------------------
func _verify_f9_ash_snow_cross_transition(town: Node, player: CharacterBody3D) -> void:
	# Walk back down T2 (south lane z=+1.05 clear of guard_west_skybridge) -> T1 -> T0 to plaza South
	await _move_waypoints(town, player, [
		Vector3(-34.0, 10.0, 1.05),
		Vector3(-18.6, 10.0, 1.05),
		Vector3(-18.6, 7.5, 9.1),
		Vector3(-26.0, 5.0, 9.1),
		Vector3(-27.5, 5.0, 11.6),
		Vector3(-15.5, 5.0, 12.6),
		Vector3(-15.5, 2.5, 20.5),
		Vector3(-7.6, 0.0, 20.5),
		Vector3(0.0, 0.0, 20.5),
		Vector3(0.0, 0.0, 32.0),
	], true, false)
	town.call("reset_camera_view")
	await _wait_rt_seconds(0.45)

	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(4.15)
	var rot_stop := await _measure_outdoor_rotators(town, 0.45)
	var wm_max := _max_arr(rot_stop.get("windmill_deltas_deg", []) as Array)
	var ww_max := _max_arr(rot_stop.get("waterwheel_deltas_deg", []) as Array)
	var stopped_ok := wm_max <= 0.05 and ww_max <= 0.05
	if not stopped_ok:
		_errors.append("[F9] failed to stop all windmills/waterwheels: wm_max=%.3f ww_max=%.3f" % [wm_max, ww_max])
	await _capture_milestone("ext_17_ash_snow_overview.png", false, false)

	# Cross-transition: enter weapon_smith_shop via exact door coords and exit, verify ash-snow stopped state persists!
	var doors := town.call("get_interior_doors") as Array
	var smith_ret := Vector3(-18.0, 0.0, 28.5)
	var smith_door := Vector3(-20.6, 0.0, 27.8)
	for d_v in doors:
		var dd := d_v as Dictionary
		if str(dd.get("interior_id", "")) == "weapon_smith_shop":
			smith_door = dd.get("door_pos", smith_door) as Vector3
			smith_ret = dd.get("return_pos", smith_ret) as Vector3
			break
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 35.0), Vector3(-19.5, 0.0, 35.0), Vector3(-18.0, 0.0, 30.5), smith_ret, smith_door], true)
	await _send_key_tap(KEY_F)
	await _wait_until_interior_state(town, true, 5.0)
	await _wait_rt_seconds(0.25)
	var rig := town.call("get_environment_rig") as Node
	var ash_in_preserved := rig != null and bool(rig.call("is_ash_snow_mode"))
	var exit_pos := _get_interior_exit_world_pos(town, town.call("get_current_room_info") as Dictionary)
	await _move_player_3d_to(town, player, exit_pos, false, 6.0)
	await _send_key_tap(KEY_F)
	await _wait_until_interior_state(town, false, 5.0)
	await _wait_rt_seconds(0.25)
	var rot_after_exit := await _measure_outdoor_rotators(town, 0.35)
	var preserved_ok := ash_in_preserved and _max_arr(rot_after_exit.get("windmill_deltas_deg", []) as Array) <= 0.05
	if not preserved_ok:
		_errors.append("[F9] stopped state did not persist across interior transition")

	# Toggle [F9] off and verify wheels resume rotation
	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(0.35)
	var rot_resume := await _measure_outdoor_rotators(town, 0.45)
	var resumed_ok := _min_arr(rot_resume.get("windmill_deltas_deg", []) as Array) > 2.0
	if not resumed_ok:
		_errors.append("[F9] windmills did not resume after un-toggling")

	_f9_metrics = {
		"windmill_max_deg_stopped": wm_max,
		"waterwheel_max_deg_stopped": ww_max,
		"stopped_ok": stopped_ok,
		"preserved_across_interior_ok": preserved_ok,
		"resumed_after_untoggle_ok": resumed_ok,
	}


# ---------------------------------------------------------------------------
# Helpers: Pixel Border Audit (Zero-Black AND Zero-Neon-Green!), Profiling, Input
# ---------------------------------------------------------------------------
func _audit_image_borders(img: Image, _check_green: bool) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return {"max_edge_black_ratio": 1.0, "max_edge_neon_green_ratio": 1.0}
	var strip := 24
	var strips := {
		"top": [0, w, 0, mini(strip, h)],
		"bottom": [0, w, maxi(0, h - strip), h],
		"left": [0, mini(strip, w), 0, h],
		"right": [maxi(0, w - strip), w, 0, h],
		"corner_tl": [0, mini(64, w), 0, mini(64, h)],
		"corner_tr": [maxi(0, w - 64), w, 0, mini(64, h)],
		"corner_bl": [0, mini(64, w), maxi(0, h - 64), h],
		"corner_br": [maxi(0, w - 64), w, maxi(0, h - 64), h],
	}
	var max_blk := 0.0
	var max_grn := 0.0
	for k in strips.keys():
		var r: Array = strips[k] as Array
		var x0: int = r[0]
		var x1: int = r[1]
		var y0: int = r[2]
		var y1: int = r[3]
		var tot := 0
		var blk := 0
		var grn := 0
		var y := y0
		while y < y1:
			var x := x0
			while x < x1:
				var c := img.get_pixel(x, y)
				if c.r8 < 10 and c.g8 < 10 and c.b8 < 10:
					blk += 1
				if c.g8 > 115 and c.g8 > c.r8 + 25 and c.g8 > c.b8 + 25:
					grn += 1
				tot += 1
				x += 2
			y += 2
		max_blk = maxf(max_blk, float(blk) / float(maxi(1, tot)))
		max_grn = maxf(max_grn, float(grn) / float(maxi(1, tot)))

	return {
		"max_edge_black_ratio": snappedf(max_blk, 0.0002),
		"max_edge_neon_green_ratio": snappedf(max_grn, 0.0002),
	}


func _capture_milestone(filename: String, check_edge_black: bool = false, is_interior_shot: bool = false) -> void:
	if _skip_screenshots or filename.is_empty():
		return
	_captured_shots[filename] = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		return
	var img := vp.get_texture().get_image()
	if img != null:
		var out_path := _out_dir.path_join(filename)
		img.save_png(out_path)
		if check_edge_black or is_interior_shot:
			var audit := _audit_image_borders(img, is_interior_shot)
			_shot_edge_audits[filename] = audit
			if is_interior_shot:
				_interior_edge_audits[filename] = audit
				if float(audit.get("max_edge_black_ratio", 0.0)) >= 0.02:
					_errors.append("Interior black border >= 0.02 in %s (%s)" % [filename, str(audit)])
				if float(audit.get("max_edge_neon_green_ratio", 0.0)) >= 0.02:
					_errors.append("Interior NEON-GREEN border >= 0.02 in %s (%s)" % [filename, str(audit)])
		print("[VOXEL-R18-QA] Saved %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])


func _sample_town_sprint_fps(town: Node, player: CharacterBody3D, duration_sec: float, expected_y: float) -> Dictionary:
	await _move_waypoints(town, player, [Vector3(-2.8, expected_y, 38.0), Vector3(-2.8, expected_y, 32.0)], true)
	await _wait_rt_seconds(0.18)
	var waypoints := [
		Vector3(-2.8, expected_y, 32.0),
		Vector3(-2.8, expected_y, 40.0),
		Vector3(2.8, expected_y, 40.0),
		Vector3(2.8, expected_y, 32.0),
	]
	var wp_idx := 0
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us
	var elapsed := 0.0
	var frame_count := 0
	var min_fps := 99999.0
	var max_fps := 0.0
	var sum_dc := 0.0
	var max_y_drift := 0.0
	var hitches: Array[String] = []
	while elapsed < duration_sec:
		var tgt: Vector3 = waypoints[wp_idx % waypoints.size()]
		var dx := tgt.x - player.global_position.x
		var dz := tgt.z - player.global_position.z
		if Vector2(dx, dz).length() < 0.35:
			wp_idx += 1
			tgt = waypoints[wp_idx % waypoints.size()]
			dx = tgt.x - player.global_position.x
			dz = tgt.z - player.global_position.z
		town.call("set_demo_input", Vector2(dx, dz).normalized(), true)
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt := float(now_us - prev_us) / 1000000.0
		prev_us = now_us
		elapsed = float(now_us - start_us) / 1000000.0
		if dt > 0.0001 and frame_count > 5:
			var inst := 1.0 / dt
			if inst < 60.0:
				hitches.append("f%d=%.1fms@(%.1f,%.1f)" % [frame_count, dt * 1000.0, player.global_position.x, player.global_position.z])
			min_fps = minf(min_fps, inst)
			max_fps = maxf(max_fps, inst)
		frame_count += 1
		sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		max_y_drift = maxf(max_y_drift, absf(player.global_position.y - expected_y))
	town.call("set_demo_input", Vector2.ZERO, false)
	if not hitches.is_empty():
		print("[VOXEL-R18-PERF] Outdoor sprint hitches (<60fps): ", hitches)
	var avg_fps := float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps
	var avg_dc := int(round(sum_dc / float(maxi(1, frame_count))))
	var grounded_ok := max_y_drift < 0.15
	if not grounded_ok:
		_errors.append("Outdoor sprint drifted Y by %.3fm" % max_y_drift)
	if not _is_headless():
		if min_fps < 60.0:
			_errors.append("Outdoor 2.5s sprint min_fps %.1f < 60.0 (hitches=%s)" % [min_fps, str(hitches)])
		if avg_dc >= 350:
			_errors.append("Outdoor 2.5s sprint draw_calls %d >= 350" % avg_dc)
	return {
		"min_fps": snappedf(min_fps, 0.1),
		"avg_fps": snappedf(avg_fps, 0.1),
		"draw_calls": avg_dc,
		"grounded_ok": grounded_ok,
		"hitches": hitches,
	}


func _walk_interior_segment_profiled(town: Node, player: CharacterBody3D, tgt: Vector3, z_targets: Array, zt_verified: Dictionary, warmup_frames: int) -> Dictionary:
	var min_fps := 99999.0
	var sum_dc := 0.0
	var frame_count := 0
	var sum_us := 0
	var rem_warmup := warmup_frames
	var wp_ms := Time.get_ticks_msec()
	var stall_ms := wp_ms
	var stall_pos := player.global_position
	var prev_us := Time.get_ticks_usec()
	while Time.get_ticks_msec() - wp_ms < 9000:
		_check_zone_targets_near_player(player, z_targets, zt_verified)
		var dx := tgt.x - player.global_position.x
		var dz := tgt.z - player.global_position.z
		var dist := Vector2(dx, dz).length()
		if dist <= 0.22:
			break
		var now_ms := Time.get_ticks_msec()
		if now_ms - stall_ms >= 500:
			if player.global_position.distance_to(stall_pos) < 0.04:
				if dist <= 0.55:
					break
				_errors.append("Interior player stalled reaching %s at %s" % [str(tgt), str(player.global_position)])
				break
			stall_ms = now_ms
			stall_pos = player.global_position
		town.call("set_demo_input", Vector2(dx, dz).normalized(), true)
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var du := now_us - prev_us
		prev_us = now_us
		if rem_warmup > 0:
			rem_warmup -= 1
		elif du > 100 and du < 250000:
			var inst_f := 1.0 / (float(du) / 1000000.0)
			if inst_f < 60.0:
				print("[VOXEL-R18-PERF] Interior hitch: %.1fms (%.1ffps) at %s" % [float(du) / 1000.0, inst_f, str(player.global_position)])
			min_fps = minf(min_fps, inst_f)
			frame_count += 1
			sum_us += du
			sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	town.call("set_demo_input", Vector2.ZERO, false)
	_check_zone_targets_near_player(player, z_targets, zt_verified)
	return {"min_fps": min_fps, "sum_dc": sum_dc, "frames": frame_count, "us": sum_us}


func _check_zone_targets_near_player(player: CharacterBody3D, z_targets: Array, zt_verified: Dictionary) -> void:
	for zt_v in z_targets:
		var ztd := zt_v as Dictionary
		var zlabel := str(ztd.get("zone_label", ztd.get("floor_label", "")))
		var zpos := ztd.get("pos_world", Vector3.ZERO) as Vector3
		if Vector2(player.global_position.x - zpos.x, player.global_position.z - zpos.z).length() <= 0.85 and absf(player.global_position.y - zpos.y) <= 0.50:
			var on_fl := player.is_on_floor()
			if not zt_verified.has(zlabel) or on_fl:
				zt_verified[zlabel] = {"y_local": snappedf(player.global_position.y - INTERIOR_STAGE_Y, 0.01), "on_floor": on_fl}


func _check_indoor_npcs_grounded(town: Node) -> bool:
	var w3 := (town as Node3D).get_world_3d()
	var inpcs_v: Variant = town.get("_active_interior_npcs")
	if w3 == null or w3.direct_space_state == null or not (inpcs_v is Array):
		return false
	for iv in (inpcs_v as Array):
		var id := iv as Dictionary
		var nn := id.get("node", null) as Node3D
		if nn == null or not is_instance_valid(nn):
			return false
		var excl: Array[RID] = []
		var crid: Variant = id.get("collider_rid", RID())
		if crid is RID and (crid as RID).is_valid():
			excl.append(crid as RID)
		var q := PhysicsRayQueryParameters3D.create(nn.global_position + Vector3(0.0, 0.50, 0.0), nn.global_position + Vector3(0.0, -0.50, 0.0), 1, excl)
		var hit := w3.direct_space_state.intersect_ray(q)
		if hit.is_empty() or absf(nn.global_position.y - (hit["position"] as Vector3).y) > 0.14:
			return false
	return true


func _talk_to_indoor_npc_by_id(town: Node, player: CharacterBody3D, npc_id: String, rid: String, svc_list: Array = []) -> bool:
	var inpcs_v: Variant = town.get("_active_interior_npcs")
	if not (inpcs_v is Array):
		_errors.append("Missing _active_interior_npcs in '%s'" % rid)
		return false
	var target_node: Node3D = null
	var target_y := INTERIOR_STAGE_Y
	for iv in (inpcs_v as Array):
		var ind := iv as Dictionary
		if str(ind.get("id", "")) == npc_id:
			target_node = ind.get("node") as Node3D
			target_y = float(ind.get("floor_y", INTERIOR_STAGE_Y))
			break
	if target_node == null or not is_instance_valid(target_node):
		_errors.append("Indoor NPC '%s' node missing in '%s'" % [npc_id, rid])
		return false

	# If NPC is on B1/2F/3F, walk stair/lift level cleanly first if far in Y
	var room_info := town.call("get_current_room_info") as Dictionary
	var npos := target_node.global_position
	if absf(player.global_position.y - npos.y) > 1.5:
		var st_wps: Array = room_info.get("stair_waypoints_world", []) as Array
		await _move_waypoints(town, player, st_wps, true)

	# Compute an approach point 1.35m from NPC biased away from any nearby service counter so [F] hits NPC, not shop
	var bias := Vector3(0.0, 0.0, 1.35)
	for sv_v in svc_list:
		var sv := sv_v as Dictionary
		var spos := sv.get("world_pos", Vector3.ZERO) as Vector3
		if absf(spos.y - npos.y) < 1.2 and Vector2(npos.x - spos.x, npos.z - spos.z).length() < 3.5:
			var away := Vector2(npos.x - spos.x, npos.z - spos.z).normalized()
			bias = Vector3(away.x * 1.40, 0.0, away.y * 1.40)
			break
	await _move_player_3d_to(town, player, Vector3(npos.x + bias.x, target_y, npos.z + bias.z), true, 8.0)
	await _walk_near_node_xz(town, player, target_node, 1.65, 5.0)
	_face_player_toward_pos(town, player, target_node.global_position)
	await _wait_rt_seconds(0.16)
	await _send_key_tap(KEY_F)
	await _wait_rt_seconds(0.30)
	var shop_ui := town.call("get_shop_ui") as Node
	if shop_ui != null and bool(shop_ui.call("is_menu_open")):
		shop_ui.call("close_menu")
		await _wait_rt_seconds(0.12)
	if not bool(town.call("is_dialogue_active")):
		_errors.append("Indoor NPC dialogue failed: %s/%s (at %s npc=%s)" % [rid, npc_id, str(player.global_position), str(npos)])
		return false
	_audit_speech_bubble_layout(town, "%s/%s" % [rid, npc_id])
	while bool(town.call("is_dialogue_active")):
		await _send_key_tap(KEY_F)
		await _wait_rt_seconds(0.16)
	return true


func _measure_outdoor_rotators(town: Node, wait_s: float) -> Dictionary:
	var blades_arr := town.call("get_all_windmill_blades_nodes") as Array
	var wheels_arr := town.call("get_all_waterwheel_nodes") as Array
	var wm_q0: Array[Quaternion] = []
	for b in blades_arr:
		wm_q0.append((b as Node3D).quaternion if (b is Node3D and is_instance_valid(b)) else Quaternion.IDENTITY)
	var ww_q0: Array[Quaternion] = []
	for w in wheels_arr:
		ww_q0.append((w as Node3D).quaternion if (w is Node3D and is_instance_valid(w)) else Quaternion.IDENTITY)
	await _wait_rt_seconds(wait_s)
	var wm_d: Array[float] = []
	for i in range(blades_arr.size()):
		var b := blades_arr[i] as Node3D
		wm_d.append(snappedf(absf(rad_to_deg(wm_q0[i].angle_to(b.quaternion))), 0.02) if (b != null and is_instance_valid(b) and not wm_q0[i].is_equal_approx(b.quaternion)) else 0.0)
	var ww_d: Array[float] = []
	for i in range(wheels_arr.size()):
		var w := wheels_arr[i] as Node3D
		ww_d.append(snappedf(absf(rad_to_deg(ww_q0[i].angle_to(w.quaternion))), 0.02) if (w != null and is_instance_valid(w) and not ww_q0[i].is_equal_approx(w.quaternion)) else 0.0)
	return {"windmill_deltas_deg": wm_d, "waterwheel_deltas_deg": ww_d}


func _measure_interior_rotators(town: Node, wait_s: float) -> Dictionary:
	var r0 := town.call("get_interior_animated_rotators") as Array
	var acc0: Array[float] = []
	for e in r0:
		acc0.append(float((e as Dictionary).get("accum_deg", 0.0)))
	await _wait_rt_seconds(wait_s)
	var r1 := town.call("get_interior_animated_rotators") as Array
	var deltas: Array[float] = []
	for i in range(r1.size()):
		deltas.append(snappedf(absf(float((r1[i] as Dictionary).get("accum_deg", 0.0)) - (acc0[i] if i < acc0.size() else 0.0)), 0.02))
	return {"count": deltas.size(), "deltas_deg": deltas}


func _get_interior_exit_world_pos(town: Node, room_info: Dictionary) -> Vector3:
	var meta_v: Variant = town.get("_current_interior_meta")
	if meta_v is Dictionary and (meta_v as Dictionary).has("exit_world_pos"):
		return (meta_v as Dictionary)["exit_world_pos"] as Vector3
	var rsz := room_info.get("size", Vector2(12.0, 12.0)) as Vector2
	return Vector3(0.0, INTERIOR_STAGE_Y, rsz.y * 0.5 - 0.5)


func _move_waypoints(town: Node, player: CharacterBody3D, waypoints: Array, sprint: bool, allow_dodge: bool = true) -> void:
	for wp in waypoints:
		if wp is Vector3:
			await _move_player_3d_to(town, player, wp as Vector3, sprint, 12.0, allow_dodge)


func _move_player_3d_to(town: Node, player: CharacterBody3D, target: Vector3, sprint: bool, max_time_s: float, allow_dodge: bool = true) -> void:
	var start_ms := Time.get_ticks_msec()
	var start_pos := player.global_position
	var max_ms := int(max_time_s * 1000.0)
	var stall_ms := start_ms
	var stall_pos := player.global_position
	var dodge_tries := 0
	var stall_thresh_ms := 380 if allow_dodge else 650
	var reason := "reached"
	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(town) and is_instance_valid(player):
		var runner := _find_dialogue_runner(town)
		if runner != null and bool(runner.call("is_active")):
			reason = "dialogue_break"
			break
		var dx := target.x - player.global_position.x
		var dz := target.z - player.global_position.z
		var dist := Vector2(dx, dz).length()
		if dist <= 0.18:
			break
		var now_ms := Time.get_ticks_msec()
		if now_ms - stall_ms >= stall_thresh_ms:
			if player.global_position.distance_to(stall_pos) < 0.05:
				if dist <= 0.45:
					reason = "near_break"
					break
				if allow_dodge and dodge_tries < 2:
					var bd := Vector2(dx, dz).normalized()
					var sd := Vector2(-bd.y, bd.x) if (dodge_tries % 2 == 0) else Vector2(bd.y, -bd.x)
					var dt0 := Time.get_ticks_msec()
					while Time.get_ticks_msec() - dt0 < 340 and is_instance_valid(town):
						town.call("set_demo_input", sd, sprint)
						await get_tree().process_frame
					dodge_tries += 1
					stall_ms = Time.get_ticks_msec()
					stall_pos = player.global_position
					continue
				reason = "stalled"
				_errors.append("Player stalled reaching %s at %s (dist=%.2fm)" % [str(target), str(player.global_position), dist])
				break
			dodge_tries = 0
			stall_ms = now_ms
			stall_pos = player.global_position
		town.call("set_demo_input", Vector2(dx, dz).normalized(), sprint and dist > 0.70)
		await get_tree().process_frame
	if is_instance_valid(town) and town.has_method("set_demo_input"):
		town.call("set_demo_input", Vector2.ZERO, false)
	var el_ms := Time.get_ticks_msec() - start_ms
	if reason != "reached" or el_ms > 4500:
		print("[R18-NAV] %s target=%s start=%s end=%s elapsed=%.2fs" % [reason, str(target), str(start_pos), str(player.global_position), float(el_ms) / 1000.0])


func _walk_near_node_xz(town: Node, player: CharacterBody3D, node: Node3D, stop_dist_m: float, max_time_s: float) -> void:
	var start_ms := Time.get_ticks_msec()
	var max_ms := int(max_time_s * 1000.0)
	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(node) and is_instance_valid(player):
		var dx := node.global_position.x - player.global_position.x
		var dz := node.global_position.z - player.global_position.z
		var d := Vector2(dx, dz).length()
		if d <= stop_dist_m:
			break
		town.call("set_demo_input", Vector2(dx, dz).normalized(), d > 2.2)
		await get_tree().process_frame
	town.call("set_demo_input", Vector2.ZERO, false)


func _send_mouse_wheel(btn: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = true
	ev.position = Vector2(960.0, 540.0)
	Input.parse_input_event(ev)
	await get_tree().process_frame


func _send_key_tap(keycode: Key) -> void:
	var ev_d := InputEventKey.new()
	ev_d.keycode = keycode
	ev_d.physical_keycode = keycode
	ev_d.pressed = true
	Input.parse_input_event(ev_d)
	await get_tree().process_frame
	var ev_u := InputEventKey.new()
	ev_u.keycode = keycode
	ev_u.physical_keycode = keycode
	ev_u.pressed = false
	Input.parse_input_event(ev_u)
	await get_tree().process_frame


func _wait_until_interior_state(town: Node, expect_in: bool, timeout_s: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline and is_instance_valid(town):
		if bool(town.call("is_in_interior")) == expect_in and town.get("_interior_transitioning") != true:
			return true
		await get_tree().process_frame
	return bool(town.call("is_in_interior")) == expect_in


func _face_player_toward_pos(town: Node, player: CharacterBody3D, target: Vector3) -> void:
	var vis := town.get("_player_visual") as Node3D
	if vis == null or player == null:
		return
	var d := target - player.global_position
	d.y = 0.0
	if d.length_squared() > 0.0004:
		vis.rotation.y = atan2(d.x, d.z)


func _is_prompt_visible(town: Node) -> bool:
	var p := town.get("_prompt_panel") as Control
	return p != null and p.visible


func _get_prompt_text(town: Node) -> String:
	var l := town.get("_prompt_lbl") as Label
	return l.text.strip_edges() if l != null else ""


func _dismiss_title_overlay_if_visible(town: Node) -> void:
	var ov := town.get("_title_overlay") as Node
	if ov != null and ov.get("visible") == true:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 2500 and is_instance_valid(ov):
			if ov.get("_accept_input") == true:
				break
			await get_tree().process_frame
		await _wait_rt_seconds(0.16)
		if ov.has_method("_trigger_start"):
			ov.call("_trigger_start")
		elif ov.has_method("close_title_immediate"):
			ov.call("close_title_immediate")
		var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < 2500 and is_instance_valid(ov) and ov.get("visible") == true:
			await get_tree().process_frame


func _wait_for_voxel_town(timeout_s: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var cur := get_tree().current_scene
		if cur != null and is_instance_valid(cur):
			var is_town := str(cur.scene_file_path).ends_with("morningwind_plaza_voxel.tscn")
			var scr := cur.get_script() as Script
			if not is_town and scr != null:
				is_town = scr.resource_path.contains("morningwind_plaza_voxel_controller")
			if is_town and cur.get("player") != null:
				return cur
		await get_tree().process_frame
	return null


func _find_dialogue_runner(root: Node) -> Node:
	if root != null and root.has_method("get_dialogue_runner"):
		return root.call("get_dialogue_runner") as Node
	return null


func _find_cg_overlay(root: Node) -> Node:
	var r := _find_dialogue_runner(root)
	if r != null and r.has_method("get_cg_overlay"):
		return r.call("get_cg_overlay") as Node
	return null


func _find_speech_bubble(root: Node) -> Node:
	if root != null and root.has_method("get_speech_bubble"):
		return root.call("get_speech_bubble") as Node
	return null


func _connect_runner_signals(runner: Node) -> void:
	if runner == null or _connected_runners.has(runner.get_instance_id()):
		return
	_connected_runners[runner.get_instance_id()] = true
	if runner.has_signal("scene_started"):
		runner.connect("scene_started", func(sid: String): _visited_scenes[sid] = true)
	if runner.has_signal("node_displayed"):
		runner.connect("node_displayed", func(sid: String, nd: Dictionary):
			_visited_scenes[sid] = true
			_audit_active_placeholders(runner, str(nd.get("id", "")), str(nd.get("speaker_id", "")), int(nd.get("expr_idx", -1)))
		)


func _audit_active_placeholders(runner: Node, nid: String, speaker_id: String, expr_idx: int) -> void:
	if not speaker_id.is_empty() and speaker_id != "narrator" and expr_idx >= 0:
		var exact_p := "res://assets/portraits/%s_%d.png" % [speaker_id, clampi(expr_idx, 0, 7)]
		if not FileAccess.file_exists(ProjectSettings.globalize_path(exact_p)) and not ResourceLoader.exists(exact_p):
			_missing_exact_portraits.append({"node_id": nid, "speaker_id": speaker_id, "expr_idx": expr_idx})
	if runner != null and runner.has_method("get_debug_snapshot"):
		var sd := runner.call("get_debug_snapshot") as Dictionary
		var rid := runner.get_instance_id()
		var prev := int(_runner_last_placeholder_counts.get(rid, 0))
		var cur := int(sd.get("placeholder_hits", sd.get("placeholder_count", 0)))
		_runner_last_placeholder_counts[rid] = cur
		if cur > prev:
			_placeholder_hits.append({"source": "DialogueRunner", "node_id": nid})


func _audit_cg_overlay_not_fallback(scene_root: Node, context_id: String) -> void:
	var cg := _find_cg_overlay(scene_root)
	if cg != null and cg.has_method("get_debug_snapshot"):
		var snap := cg.call("get_debug_snapshot") as Dictionary
		if bool(snap.get("cg_visible", false)) and bool(snap.get("last_used_fallback", false)):
			_placeholder_hits.append({"source": "EventCgOverlay", "context": context_id})


func _audit_speech_bubble_layout(scene_root: Node, nid: String) -> void:
	var bubble := _find_speech_bubble(scene_root)
	if bubble == null or bubble.get("visible") != true:
		_errors.append("Speech bubble not visible at %s" % nid)
		return
	if bubble.get("last_used_placeholder") == true:
		_errors.append("Speech bubble used placeholder at %s" % nid)
	if bubble.has_method("get_bubble_debug_rects"):
		var rd := bubble.call("get_bubble_debug_rects") as Dictionary
		var p_rect: Rect2 = rd.get("panel_rect", Rect2())
		var vp_rect := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
		if bool(rd.get("overlaps_speaker", false)) or bool(rd.get("overlaps_player", false)):
			_bubble_overlap_hits.append({"node_id": nid, "panel_rect": str(p_rect)})
		if p_rect.has_area() and not vp_rect.encloses(p_rect):
			_bubble_oob_hits.append({"node_id": nid, "panel_rect": str(p_rect)})


func _wait_for_active_dialogue_runner(root: Node, timeout_s: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var r := _find_dialogue_runner(root)
		if r != null:
			_connect_runner_signals(r)
			if bool(r.call("is_active")):
				return r
		await get_tree().process_frame
	return null


func _drive_dialogue_with_keys(runner: Node, choice_map: Dictionary, on_node_cb: Callable = Callable()) -> void:
	_connect_runner_signals(runner)
	var guard := 0
	var last_nid := ""
	var stall_count := 0
	while is_instance_valid(runner) and bool(runner.call("is_active")) and guard < 160:
		guard += 1
		var nid := str(runner.call("get_current_node_id")) if runner.has_method("get_current_node_id") else ""
		var cg_id := str(runner.call("get_active_cg_id")) if runner.has_method("get_active_cg_id") else ""
		var waiting_choice := bool(runner.call("is_waiting_choice")) if runner.has_method("is_waiting_choice") else false
		if not cg_id.is_empty():
			_visited_cgs[cg_id] = true
		if nid == last_nid and not nid.is_empty():
			stall_count += 1
			if stall_count > 12:
				_errors.append("DialogueRunner stalled on '%s'" % nid)
				break
		else:
			stall_count = 0
			last_nid = nid
		await _wait_rt_seconds(0.16 if (waiting_choice or not cg_id.is_empty()) else 0.08)
		if on_node_cb.is_valid():
			await on_node_cb.call(nid, cg_id)
		if not is_instance_valid(runner) or not bool(runner.call("is_active")):
			break
		if waiting_choice:
			var c_idx := int(choice_map.get(nid, 0))
			for _ci in range(c_idx):
				await _send_key_tap(KEY_S)
			await _send_key_tap(KEY_F)
		else:
			await _send_key_tap(KEY_F if (guard % 2 == 1) else KEY_SPACE)
		await get_tree().process_frame


func _wait_rt_seconds(sec: float) -> void:
	var target_ms := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < target_ms:
		await get_tree().process_frame


func _vec3_arr(v: Vector3) -> Array[float]:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


func _min_arr(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var mv := float(arr[0])
	for v in arr:
		mv = minf(mv, float(v))
	return mv


func _max_arr(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var mv := float(arr[0])
	for v in arr:
		mv = maxf(mv, float(v))
	return mv


func _finalize_and_quit() -> void:
	var max_blk := 0.0
	var max_grn := 0.0
	var min_int_fps := 99999.0
	var max_int_dc := 0
	for k in _shot_edge_audits.keys():
		max_blk = maxf(max_blk, float((_shot_edge_audits[k] as Dictionary).get("max_edge_black_ratio", 0.0)))
	for k in _interior_edge_audits.keys():
		max_grn = maxf(max_grn, float((_interior_edge_audits[k] as Dictionary).get("max_edge_neon_green_ratio", 0.0)))
	var rooms_d := _interior_metrics.get("rooms", {}) as Dictionary
	for rid in rooms_d.keys():
		var rd := rooms_d[rid] as Dictionary
		min_int_fps = minf(min_int_fps, float(rd.get("min_fps", 99999.0)))
		max_int_dc = maxi(max_int_dc, int(rd.get("draw_calls", 0)))
	if min_int_fps > 90000.0:
		min_int_fps = 0.0

	if not _placeholder_hits.is_empty():
		_errors.append("placeholder_hits_count=%d" % _placeholder_hits.size())
	if not _missing_exact_portraits.is_empty():
		_errors.append("missing_exact_portraits=%d" % _missing_exact_portraits.size())
	if not _bubble_overlap_hits.is_empty() or not _bubble_oob_hits.is_empty():
		_errors.append("Speech bubble overlap=%d oob=%d" % [_bubble_overlap_hits.size(), _bubble_oob_hits.size()])

	var passed := _errors.is_empty()
	var report := {
		"overall_status": "PASS" if passed else "FAIL",
		"errors": _errors,
		"window": _window_metrics,
		"ui_copy_audit": _ui_copy_audit,
		"aren_animations": _aren_anim_metrics,
		"shadows": _shadow_metrics,
		"camera": _camera_metrics,
		"occlusion": _occlusion_metrics,
		"outdoor_perf": _outdoor_perf_metrics,
		"outdoor_rotators": _outdoor_rotators_metrics,
		"outdoor_npcs": _outdoor_npc_metrics,
		"movement": _movement_metrics,
		"stair_climb": _stair_climb_metrics,
		"outdoor_lifts": _outdoor_lifts_metrics,
		"glider": _glider_metrics,
		"outer_districts": _outer_districts_metrics,
		"outdoor_chests_and_workshops": _outdoor_chests_metrics,
		"morris_p0_s01": _morris_metrics,
		"mia_p0_s01": _mia_metrics,
		"north_gate_p0_s02": _north_gate_metrics,
		"rpg_closure": _rpg_closure_metrics,
		"interiors": _interior_metrics,
		"f9_ash_snow": _f9_metrics,
		"placeholder_hits_count": _placeholder_hits.size(),
		"bubble_overlap_count": _bubble_overlap_hits.size(),
		"bubble_oob_count": _bubble_oob_hits.size(),
		"max_edge_black_ratio": snappedf(max_blk, 0.0002),
		"max_edge_neon_green_ratio": snappedf(max_grn, 0.0002),
		"min_interior_fps": snappedf(min_int_fps, 0.1),
		"max_interior_draw_calls": max_int_dc,
		"final_rpg_snapshot": GameState.get_rpg_debug_snapshot(),
		"captured_screenshots": _captured_shots.keys(),
	}

	var f := FileAccess.open(_metrics_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	print("[VOXEL-R18-QA] Wrote %s | overall_status=%s | errors=%d" % [_metrics_path, report["overall_status"], _errors.size()])
	if not passed:
		for e in _errors:
			printerr("[VOXEL-R18-QA][ERROR] ", e)
	get_tree().quit(0 if passed else 1)


func _fail_and_quit(reason: String) -> void:
	_errors.append(reason)
	_finalize_and_quit()
