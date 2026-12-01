extends Node

## Stage B Round 19 Modular Character & Procedural Rig Showcase Capture Runner.
## Runs under --voxel-r19-char-showcase [--r19-char-out-dir=<dir>]:
##   1. Verifies loaded_clips compatibility & captures r19_town_walking_live.png (1920x1080 real town mid-stride)
##   2. Switches to a bright studio stage with 0.50m gridded floor and captures:
##      - Isolated front & +90 deg side renders for all 9 modular assets
##      - 4-angle & 360-deg turntable frames for the 7 core cast
##      - Distance-driven walk, run, and jump animation frame sequences + contact frames (plus glide pose)
##   3. Runs strict quantitative checks:
##      - Zero phase drift when stationary (ds == 0 -> d_phase == 0.0000)
##      - Zero planted-foot XZ drift during walk & run
##      - Non-trivial 2-bone IK knee & elbow flexion angles
##   4. Writes char_showcase_metrics.json for compose_r19_char_deliverables.py

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")

const TARGET_RES := Vector2i(1920, 1080)
const STUDIO_FRAME_RES := Vector2i(1280, 720)
const TURNTABLE_RES := Vector2i(1600, 560)
const ISO_RES := Vector2i(512, 512)
const DEFAULT_OUT_DIR := "deliverables/round19_chars"
const GLIDER_GLB_PATH := "res://assets/voxel_r11/props/voxel_windbell_glider.glb"
const GLIDER_ATTACH_POS := Vector3(0.0, 1.2539, 0.3065)

const ALL_NINE_CAST: Array[Dictionary] = [
	{"id": "aren", "path": "res://assets/voxel_r11/chars/voxel_aren_rigged.glb", "core7": true, "x": -2.95},
	{"id": "baron", "path": "res://assets/voxel_r11/chars/voxel_baron.glb", "core7": true, "x": -2.00},
	{"id": "lina", "path": "res://assets/voxel_r11/chars/voxel_lina.glb", "core7": true, "x": -1.08},
	{"id": "kai", "path": "res://assets/voxel_r11/chars/voxel_kai.glb", "core7": true, "x": -0.18},
	{"id": "slime", "path": "res://assets/voxel_r11/monsters/voxel_slime.glb", "core7": true, "x": 0.66},
	{"id": "skeleton_warrior", "path": "res://assets/voxel_r11/monsters/voxel_skeleton_warrior.glb", "core7": true, "x": 1.48},
	{"id": "wolf", "path": "res://assets/voxel_r11/monsters/voxel_wolf.glb", "core7": true, "x": 2.95},
	{"id": "mia", "path": "res://assets/voxel_r11/chars/voxel_mia.glb", "core7": false, "x": 0.0},
	{"id": "morris", "path": "res://assets/voxel_r11/chars/voxel_morris.glb", "core7": false, "x": 0.0},
]

var _out_dir: String = ""
var _frames_dir: String = ""
var _started: bool = false
var _errors: Array[String] = []
var _metrics: Dictionary = {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--r19-char-out-dir="):
			var d := a.substr("--r19-char-out-dir=".length()).strip_edges()
			if not d.is_empty():
				_out_dir = d
	if _out_dir.is_empty():
		var gs := get_node_or_null("/root/GameState")
		if gs != null and not str(gs.get("r19_char_out_dir")).is_empty():
			_out_dir = str(gs.get("r19_char_out_dir"))


func start() -> void:
	if _started:
		return
	_started = true
	var root_dir := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	if _out_dir.is_empty():
		_out_dir = root_dir.path_join(DEFAULT_OUT_DIR)
	elif not _out_dir.is_absolute_path():
		_out_dir = root_dir.path_join(_out_dir).simplify_path()
	_frames_dir = root_dir.path_join("scratch/r19_chars_frames")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DirAccess.make_dir_recursive_absolute(_frames_dir)
	call_deferred("_run_all")


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


func _run_all() -> void:
	print("[VOXEL-R19-CHARS] Starting Stage B Char Showcase Capture -> ", _out_dir)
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
	await _wait_rt_seconds(0.35)

	# 1. Verify Aren get_movement_state loaded_clips preservation
	if town.has_method("get_movement_state"):
		var ms := town.call("get_movement_state") as Dictionary
		var loaded: Array = ms.get("loaded_clips", []) as Array
		_metrics["town_loaded_clips"] = loaded
		for req in ["idle", "walk", "attack", "hit", "jump", "glide"]:
			if not (req in loaded):
				_errors.append("Missing required Aren clip in get_movement_state(): " + req)

	# 2. Capture r19_town_walking_live.png (real 1920x1080 town shot with characters mid-stride)
	await _capture_town_walking_live(town)

	# 3. Switch to clean Studio Stage for turntable, concept audit, walk/run/jump GIF/MP4 & contact strip
	_hide_town_for_studio(town)
	var studio := _create_studio_root(town)
	await _render_isolated_views(studio)
	await _render_turntable_7chars(studio)
	await _render_anim_showcases(studio)

	_metrics["errors"] = _errors
	_metrics["all_passed"] = _errors.is_empty()
	var mpath := _out_dir.path_join("char_showcase_metrics.json")
	var fa := FileAccess.open(mpath, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(_metrics, "  "))
		fa.close()

	print("[VOXEL-R19-CHARS] Done. errors=%d metrics=%s" % [_errors.size(), mpath])
	if not _errors.is_empty():
		push_error("[VOXEL-R19-CHARS] Failures: " + str(_errors))
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _capture_town_walking_live(town: Node) -> void:
	var player := town.get("player") as CharacterBody3D
	if player == null:
		_errors.append("Missing player in town")
		return

	# Walk Aren, Baron, and Lina diagonally toward camera (+X, +Z) so front-3/4 faces & IK strides show clearly!
	town.call("set_qa_camera_preset", "follow")
	town.call("reset_camera_view")
	player.global_position = Vector3(-2.1, 10.0, 1.7)
	player.velocity = Vector3.ZERO
	town.set("_prev_phys_pos", player.global_position)
	town.set("_curr_phys_pos", player.global_position)
	var rig: VoxelProceduralRig = town.call("get_player_procedural_rig") as VoxelProceduralRig
	if rig != null:
		rig.reset_foot_locks(player.global_position)

	# Bring Baron & Lina temporarily to plaza sidewalks walking alongside for a lively town shot
	var baron_node := town.get("_baron_node") as Node3D
	var lina_node := town.get("_lina_node") as Node3D
	var baron_rig: VoxelProceduralRig = baron_node.get_meta("proc_rig", null) as VoxelProceduralRig if baron_node != null else null
	var lina_rig: VoxelProceduralRig = lina_node.get_meta("proc_rig", null) as VoxelProceduralRig if lina_node != null else null
	if baron_node != null:
		baron_node.global_position = Vector3(-4.4, 10.0, 2.3)
		baron_node.rotation.y = deg_to_rad(32.0)
		if baron_rig != null:
			baron_rig.reset_foot_locks(baron_node.global_position)
	if lina_node != null:
		lina_node.global_position = Vector3(0.3, 10.0, 2.4)
		lina_node.rotation.y = deg_to_rad(25.0)
		if lina_rig != null:
			lina_rig.reset_foot_locks(lina_node.global_position)

	town.set("_free_yaw_deg", -14.0)
	town.set("_free_dist", 11.2)
	town.call("_snap_camera_immediate")
	await _wait_rt_seconds(0.15)

	# Walk Aren, Baron, and Lina smoothly across the sunlit T2 plaza pavers for 0.58s so all are mid-stride!
	town.set("demo_move_dir", Vector2(0.55, 0.82).normalized())
	town.set("demo_sprint", false)
	var t_elapsed := 0.0
	while t_elapsed < 0.58:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t_elapsed += dt
		if baron_node != null:
			baron_node.global_position += Vector3(0.85, 0.0, 1.35) * dt
			if baron_rig != null:
				baron_rig.set_motion_state("walk")
				baron_rig.update_rig(dt, baron_node.global_position, baron_node.rotation.y)
		if lina_node != null:
			lina_node.global_position += Vector3(0.75, 0.0, 1.40) * dt
			if lina_rig != null:
				lina_rig.set_motion_state("walk")
				lina_rig.update_rig(dt, lina_node.global_position, lina_node.rotation.y)

	await RenderingServer.frame_post_draw
	var live_path := _out_dir.path_join("r19_town_walking_live.png")
	_save_viewport_png(live_path)
	if rig != null:
		_metrics["town_walk_debug"] = rig.get_foot_debug_state()
	town.set("demo_move_dir", Vector2.ZERO)
	print("[VOXEL-R19-CHARS] Captured ", live_path)


func _hide_town_for_studio(town: Node) -> void:
	town.set_process(false)
	town.set_physics_process(false)
	if town.has_method("_set_main_hud_visible"):
		town.call("_set_main_hud_visible", false)
	for nname in ["TownRoot", "ActorsRoot", "InteriorStageRoot", "TownHUD"]:
		var nd := town.get_node_or_null(nname)
		if nd is Node3D:
			(nd as Node3D).visible = false
		elif nd is CanvasLayer:
			(nd as CanvasLayer).visible = false
	var shop_ui: Variant = town.get("_shop_ui")
	if shop_ui != null and shop_ui is Node:
		if (shop_ui as Node) is CanvasLayer:
			((shop_ui as Node) as CanvasLayer).visible = false
		elif (shop_ui as Node).has_method("set_hud_visible"):
			(shop_ui as Node).call("set_hud_visible", false)
	# Recursively hide EVERY CanvasLayer in SceneTree (root + autoloads + town HUD) and town Controls
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is CanvasLayer:
			(cur as CanvasLayer).visible = false
		elif cur is Control and (cur == town or town.is_ancestor_of(cur)):
			(cur as Control).visible = false
		for ch in cur.get_children():
			stack.append(ch)
	var env_rig := town.get_node_or_null("VoxelEnvironmentRig")
	if env_rig != null:
		env_rig.set_process(false)
		if env_rig is Node3D:
			(env_rig as Node3D).visible = false
		var we := env_rig.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we != null:
			we.environment = null
		for ch in env_rig.get_children():
			if ch is DirectionalLight3D or ch is OmniLight3D:
				(ch as Light3D).visible = false
	var fcam := town.get_node_or_null("FollowCamera") as Camera3D
	if fcam != null:
		fcam.current = false
		fcam.attributes = null


func _create_studio_root(town: Node) -> Node3D:
	var studio := Node3D.new()
	studio.name = "CharShowcaseStudio"
	studio.position = Vector3(0.0, 200.0, 0.0)
	town.add_child(studio)

	# Clean warm studio lighting + crisp ACES environment without fog, green ground horizon, or DoF blur
	var s_env := Environment.new()
	s_env.background_mode = Environment.BG_COLOR
	s_env.background_color = Color("#EFE9DD")
	s_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	s_env.ambient_light_color = Color("#F8F2E8")
	s_env.ambient_light_energy = 0.72
	s_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	s_env.tonemap_exposure = 1.02
	s_env.tonemap_white = 1.30
	s_env.ssao_enabled = true
	s_env.ssao_radius = 0.45
	s_env.ssao_intensity = 1.15
	s_env.fog_enabled = false

	var we := WorldEnvironment.new()
	we.name = "StudioWorldEnv"
	we.environment = s_env
	studio.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "StudioKeyLight"
	sun.light_color = Color("#FFF4E2")
	sun.light_energy = 1.38
	sun.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.45
	sun.shadow_blur = 1.6
	studio.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "StudioFillLight"
	fill.light_color = Color("#DCE8FA")
	fill.light_energy = 0.58
	fill.rotation_degrees = Vector3(-22.0, -142.0, 0.0)
	fill.shadow_enabled = false
	studio.add_child(fill)

	var cam := Camera3D.new()
	cam.name = "StudioCamera"
	cam.fov = 28.0
	cam.near = 0.1
	cam.far = 100.0
	cam.current = true
	studio.add_child(cam)
	studio.set_meta("cam", cam)
	return studio


func _spawn_studio_char(parent: Node3D, spec: Dictionary, local_pos: Vector3, yaw_deg: float = 0.0) -> Dictionary:
	var path := str(spec["path"])
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		_errors.append("Failed to load GLB: " + path)
		return {}
	var holder := Node3D.new()
	holder.name = "Holder_" + str(spec["id"])
	holder.position = local_pos
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)

	var inst := packed.instantiate() as Node3D
	holder.add_child(inst)
	VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

	var ap := _find_ap_recursive(inst)
	if ap != null:
		ap.stop()

	var rig := VoxelProceduralRigScript.new()
	inst.add_child(rig)
	rig.setup(inst, _load_rig_meta(path))
	rig.reset_foot_locks(holder.global_position)
	return {"holder": holder, "model": inst, "rig": rig, "id": str(spec["id"])}


func _render_isolated_views(studio: Node3D) -> void:
	var cam := studio.get_meta("cam") as Camera3D
	cam.fov = 24.0
	var stage := Node3D.new()
	stage.name = "IsoStage"
	studio.add_child(stage)

	for spec in ALL_NINE_CAST:
		for ch in stage.get_children():
			ch.queue_free()
		await get_tree().process_frame
		var rec := _spawn_studio_char(stage, spec, Vector3.ZERO, 0.0)
		if rec.is_empty():
			continue
		var aid := str(spec["id"])
		var rig := rec["rig"] as VoxelProceduralRig
		var holder := rec["holder"] as Node3D
		rig.set_motion_state("idle")
		rig.update_rig(0.016, holder.global_position, 0.0)

		var aabb := _compute_aabb(holder)
		var center := aabb.position + aabb.size * 0.5
		var half_tan := tan(deg_to_rad(cam.fov * 0.5))

		# Front view (+Z) zoomed to fill ~85% of center square
		var span_f := maxf(aabb.size.y / 0.85, aabb.size.x / 0.85)
		var dist_f := maxf(1.05, (0.5 * span_f) / half_tan + 0.5 * aabb.size.z)
		cam.global_position = studio.global_position + center + Vector3(0.0, 0.02, dist_f)
		cam.look_at(studio.global_position + center, Vector3.UP)
		await _wait_frames(3)
		_save_viewport_png(_frames_dir.path_join("iso_%s_front.png" % aid))

		# +90 deg side view (+X looking toward -X)
		var span_s := maxf(aabb.size.y / 0.85, aabb.size.z / 0.85)
		var dist_s := maxf(1.05, (0.5 * span_s) / half_tan + 0.5 * aabb.size.x)
		cam.global_position = studio.global_position + center + Vector3(dist_s, 0.02, 0.0)
		cam.look_at(studio.global_position + center, Vector3.UP)
		await _wait_frames(3)
		_save_viewport_png(_frames_dir.path_join("iso_%s_side90.png" % aid))

	stage.queue_free()
	await get_tree().process_frame


func _render_turntable_7chars(studio: Node3D) -> void:
	var cam := studio.get_meta("cam") as Camera3D
	cam.fov = 22.0

	var stage := Node3D.new()
	stage.name = "TurntableStage"
	studio.add_child(stage)

	# Warm subtle studio floor plinth (wide enough for well-spaced 7 core cast incl. 1.68m wolf)
	var floor_mi := MeshInstance3D.new()
	var pl := BoxMesh.new()
	pl.size = Vector3(8.6, 0.08, 2.6)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#D8CCB8")
	fmat.roughness = 0.92
	pl.material = fmat
	floor_mi.mesh = pl
	floor_mi.position = Vector3(0.10, -0.04, 0.0)
	stage.add_child(floor_mi)

	var actors: Array[Dictionary] = []
	for spec in ALL_NINE_CAST:
		if not bool(spec["core7"]):
			continue
		var rec := _spawn_studio_char(stage, spec, Vector3(float(spec["x"]), 0.0, 0.0), 0.0)
		if not rec.is_empty():
			actors.append(rec)

	cam.global_position = studio.global_position + Vector3(0.15, 1.55, 11.40)
	cam.look_at(studio.global_position + Vector3(0.15, 0.78, 0.0), Vector3.UP)

	# 1. 4-angle sheet frames (0, 45, 90, 180) - reset foot locks on turntable angle snap
	for angle_deg in [0.0, 45.0, 90.0, 180.0]:
		for rec in actors:
			var holder := rec["holder"] as Node3D
			var rig := rec["rig"] as VoxelProceduralRig
			holder.rotation_degrees.y = angle_deg
			rig.reset_foot_locks(holder.global_position)
			rig.set_motion_state("idle")
			rig.update_rig(0.016, holder.global_position, holder.rotation.y)
		await _wait_frames(3)
		_save_viewport_png(_frames_dir.path_join("tt_angle_%03d.png" % int(angle_deg)))

	# 2. 360-deg smooth turntable animation (48 frames = 3.0s @ 16fps)
	var total_tt := 48
	for fi in range(total_tt):
		var ang := 360.0 * (float(fi) / float(total_tt))
		for rec in actors:
			var holder := rec["holder"] as Node3D
			var rig := rec["rig"] as VoxelProceduralRig
			holder.rotation_degrees.y = ang
			rig.reset_foot_locks(holder.global_position)
			rig.set_motion_state("idle")
			rig.update_rig(1.0 / 16.0, holder.global_position, holder.rotation.y)
		await _wait_frames(2)
		_save_viewport_png(_frames_dir.path_join("tt_spin_%03d.png" % fi))

	stage.queue_free()
	await get_tree().process_frame


func _render_anim_showcases(studio: Node3D) -> void:
	var cam := studio.get_meta("cam") as Camera3D
	cam.fov = 26.0

	var stage := Node3D.new()
	stage.name = "AnimGridStage"
	studio.add_child(stage)

	# Build crisp 0.50m gridded checkerboard floor so any foot-sliding is immediately visible!
	var grid_root := _build_checker_grid_floor(16, 10, 0.50)
	stage.add_child(grid_root)

	var aren_spec := ALL_NINE_CAST[0]
	var aren_rec := _spawn_studio_char(stage, aren_spec, Vector3(0.0, 0.0, -1.5), 0.0)
	var aren_holder := aren_rec["holder"] as Node3D
	var aren_rig := aren_rec["rig"] as VoxelProceduralRig

	# Attach Windbell Glider (hidden until glide contact strip frame)
	var glider_node: Node3D = null
	if ResourceLoader.exists(GLIDER_GLB_PATH):
		var gp := ResourceLoader.load(GLIDER_GLB_PATH) as PackedScene
		if gp != null:
			glider_node = gp.instantiate() as Node3D
			glider_node.position = GLIDER_ATTACH_POS
			glider_node.visible = false
			aren_holder.add_child(glider_node)
			VoxelTownBuilderScript.apply_voxel_material_standards(glider_node)

	# Fixed oblique side-3/4 studio camera at low-angle height to inspect boot-to-grid contact + IK knees/elbows
	cam.global_position = studio.global_position + Vector3(4.35, 1.48, 2.05)
	cam.look_at(studio.global_position + Vector3(0.0, 0.72, 0.0), Vector3.UP)

	# A. Stationary zero-time-drift proof test: idle/walk with ds == 0 for 10 steps + IDLE reference capture
	aren_holder.position = Vector3(0.0, 0.0, 0.0)
	aren_rig.reset_foot_locks(aren_holder.global_position)
	aren_rig.set_motion_state("idle")
	for _k in range(4):
		aren_rig.update_rig(0.05, aren_holder.global_position, 0.0, Vector3.ZERO, true)
	await _wait_frames(3)
	_save_viewport_png(_frames_dir.path_join("strip_idle_pose.png"))

	aren_rig.set_motion_state("walk")
	var phase_before := float(aren_rig.get_foot_debug_state().get("stride_phase", 0.0))
	for _k in range(10):
		aren_rig.update_rig(0.05, aren_holder.global_position, 0.0, Vector3.ZERO, true)
	var phase_after := float(aren_rig.get_foot_debug_state().get("stride_phase", 0.0))
	var stationary_drift := absf(phase_after - phase_before)
	if stationary_drift > 1e-5:
		_errors.append("Distance-driven stride violated: phase drifted %.5f while ds==0" % stationary_drift)

	# B. WALK sequence (40 frames across z=-1.5 .. +1.5 at 24fps, speed=1.80 m/s)
	var walk_audit := await _record_locomotion_seq(
		"walk",
		40,
		24.0,
		Vector3(0.0, 0.0, -1.50),
		Vector3(0.0, 0.0, 1.80),
		aren_holder,
		aren_rig,
		[6, 14, 22, 30]
	)
	_metrics["walk_audit"] = walk_audit
	if float(walk_audit["max_planted_xz_drift_m"]) > 0.002:
		_errors.append("Walk foot-sliding detected: max_planted_xz_drift=%.5fm" % float(walk_audit["max_planted_xz_drift_m"]))
	if float(walk_audit["max_knee_deg"]) < 20.0 or float(walk_audit["max_elbow_deg"]) < 18.0:
		_errors.append("Walk IK bend too weak: knee=%.1f elbow=%.1f" % [float(walk_audit["max_knee_deg"]), float(walk_audit["max_elbow_deg"])])

	# C. RUN sequence (32 frames across z=-1.75 .. +1.75 at 24fps, speed=3.60 m/s)
	var run_audit := await _record_locomotion_seq(
		"run",
		32,
		24.0,
		Vector3(0.0, 0.0, -1.75),
		Vector3(0.0, 0.0, 3.60),
		aren_holder,
		aren_rig,
		[5, 9, 13]
	)
	_metrics["run_audit"] = run_audit
	if float(run_audit["max_planted_xz_drift_m"]) > 0.002:
		_errors.append("Run foot-sliding detected: max_planted_xz_drift=%.5fm" % float(run_audit["max_planted_xz_drift_m"]))

	# D. JUMP sequence (36 frames: approach run -> takeoff -> apex -> landing) with generous vertical headroom
	cam.global_position = studio.global_position + Vector3(5.35, 1.82, 2.65)
	cam.look_at(studio.global_position + Vector3(0.0, 1.08, 0.0), Vector3.UP)
	var jump_frames := 36
	var dt_j := 1.0 / 24.0
	aren_holder.position = Vector3(0.0, 0.0, -1.55)
	aren_rig.reset_foot_locks(aren_holder.global_position)
	var max_jump_y := 0.0
	var max_jump_knee := 0.0
	for fi in range(jump_frames):
		var t := float(fi) / float(jump_frames - 1)
		var z_pos := lerpf(-1.55, 1.55, t)
		var y_pos := 0.0
		var vy := 0.0
		var st := "run"
		var grounded := true
		if t >= 0.25 and t <= 0.78:
			var u := (t - 0.25) / 0.53
			y_pos = 0.72 * 4.0 * u * (1.0 - u)
			vy = 3.2 * (1.0 - 2.0 * u)
			st = "jump"
			grounded = false
		max_jump_y = maxf(max_jump_y, y_pos)
		aren_holder.position = Vector3(0.0, y_pos, z_pos)
		aren_rig.set_motion_state(st, Vector3(0.0, vy, 2.5), grounded)
		aren_rig.update_rig(dt_j, aren_holder.global_position, 0.0, Vector3(0.0, vy, 2.5), grounded)
		var dbg := aren_rig.get_foot_debug_state()
		for ft in (dbg["feet"] as Array):
			max_jump_knee = maxf(max_jump_knee, float((ft as Dictionary)["knee_angle_deg"]))
		await _wait_frames(2)
		_save_viewport_png(_frames_dir.path_join("anim_jump_%03d.png" % fi))
		if fi in [18]:
			_save_viewport_png(_frames_dir.path_join("strip_jump_apex.png"))

	_metrics["jump_audit"] = {
		"max_jump_height_m": snappedf(max_jump_y, 0.001),
		"max_knee_deg": snappedf(max_jump_knee, 0.01),
	}

	# E. GLIDE contact frame (hands gripping glider handlebars via 2-bone IK, full glider wing visible)
	cam.global_position = studio.global_position + Vector3(4.75, 1.95, 2.95)
	cam.look_at(studio.global_position + Vector3(0.0, 1.25, 0.15), Vector3.UP)
	if glider_node != null:
		glider_node.visible = true
	aren_holder.position = Vector3(0.0, 0.35, 0.0)
	aren_rig.reset_foot_locks(aren_holder.global_position)
	aren_rig.set_motion_state("glide", Vector3(0.0, -1.0, 4.0), false)
	aren_rig.update_rig(0.03, aren_holder.global_position, 0.0, Vector3(0.0, -1.0, 4.0), false)
	await _wait_frames(3)
	_save_viewport_png(_frames_dir.path_join("strip_glide_pose.png"))

	_metrics["stationary_phase_drift"] = stationary_drift
	stage.queue_free()
	await get_tree().process_frame


func _record_locomotion_seq(
	mode_name: String,
	num_frames: int,
	fps: float,
	start_pos: Vector3,
	vel: Vector3,
	holder: Node3D,
	rig: VoxelProceduralRig,
	strip_picks: Array[int]
) -> Dictionary:
	var dt := 1.0 / fps
	holder.position = start_pos
	rig.reset_foot_locks(holder.global_position)
	rig.set_motion_state(mode_name, vel, true)

	var prev_planted: Dictionary = {}
	var max_drift := 0.0
	var max_knee := 0.0
	var max_elbow := 0.0
	var strip_logs: Array[Dictionary] = []

	for fi in range(num_frames):
		holder.position += vel * dt
		rig.set_motion_state(mode_name, vel, true)
		rig.update_rig(dt, holder.global_position, 0.0, vel, true)
		var dbg := rig.get_foot_debug_state()

		max_elbow = maxf(max_elbow, maxf(float(dbg["elbow_l_deg"]), float(dbg["elbow_r_deg"])))
		for ft_v in (dbg["feet"] as Array):
			var ft := ft_v as Dictionary
			var fk := str(ft["key"])
			var fstate := str(ft["state"])
			var wpos: Vector3 = ft["world_pos"] as Vector3
			max_knee = maxf(max_knee, float(ft["knee_angle_deg"]))
			if fstate == "PLANTED":
				if prev_planted.has(fk):
					var pold: Vector3 = prev_planted[fk] as Vector3
					var xz_drift := Vector2(wpos.x - pold.x, wpos.z - pold.z).length()
					max_drift = maxf(max_drift, xz_drift)
				prev_planted[fk] = wpos
			else:
				prev_planted.erase(fk)

		await _wait_frames(2)
		_save_viewport_png(_frames_dir.path_join("anim_%s_%03d.png" % [mode_name, fi]))
		if fi in strip_picks:
			var sname := "strip_%s_%02d.png" % [mode_name, fi]
			_save_viewport_png(_frames_dir.path_join(sname))
			strip_logs.append({
				"file": sname,
				"frame": fi,
				"stride_phase": dbg["stride_phase"],
				"distance_m": dbg["total_distance_m"],
				"feet": [
					{"key": dbg["feet"][0]["key"], "state": dbg["feet"][0]["state"], "knee_deg": dbg["feet"][0]["knee_angle_deg"]},
					{"key": dbg["feet"][1]["key"], "state": dbg["feet"][1]["state"], "knee_deg": dbg["feet"][1]["knee_angle_deg"]},
				],
				"elbow_l_deg": dbg["elbow_l_deg"],
				"elbow_r_deg": dbg["elbow_r_deg"],
			})

	return {
		"frames": num_frames,
		"total_distance_m": rig.get_foot_debug_state()["total_distance_m"],
		"max_planted_xz_drift_m": snappedf(max_drift, 0.00001),
		"max_knee_deg": snappedf(max_knee, 0.01),
		"max_elbow_deg": snappedf(max_elbow, 0.01),
		"strip_logs": strip_logs,
	}


func _build_checker_grid_floor(nx: int, nz: int, cell_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "CheckerGridFloor"

	var mat_a := StandardMaterial3D.new()
	mat_a.albedo_color = Color("#DFD1B8")
	mat_a.roughness = 0.90
	var mat_b := StandardMaterial3D.new()
	mat_b.albedo_color = Color("#BFA988")
	mat_b.roughness = 0.90
	var mat_line := StandardMaterial3D.new()
	mat_line.albedo_color = Color("#6A5948")
	mat_line.roughness = 0.95

	var tile_mesh_a := BoxMesh.new()
	tile_mesh_a.size = Vector3(cell_m - 0.02, 0.04, cell_m - 0.02)
	tile_mesh_a.material = mat_a
	var tile_mesh_b := BoxMesh.new()
	tile_mesh_b.size = Vector3(cell_m - 0.02, 0.04, cell_m - 0.02)
	tile_mesh_b.material = mat_b

	var half_x := float(nx) * 0.5
	var half_z := float(nz) * 0.5
	for ix in range(nx):
		for iz in range(nz):
			var mi := MeshInstance3D.new()
			mi.mesh = tile_mesh_a if ((ix + iz) % 2 == 0) else tile_mesh_b
			mi.position = Vector3((float(ix) + 0.5 - half_x) * cell_m, -0.02, (float(iz) + 0.5 - half_z) * cell_m)
			root.add_child(mi)

	# Underlay dark grout base slab
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(float(nx) * cell_m + 0.2, 0.03, float(nz) * cell_m + 0.2)
	bm.material = mat_line
	base.mesh = bm
	base.position = Vector3(0.0, -0.025, 0.0)
	root.add_child(base)
	return root


func _load_rig_meta(model_path: String) -> Dictionary:
	var meta_path := ProjectSettings.globalize_path(model_path.get_basename() + ".meta.json")
	if not FileAccess.file_exists(meta_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if parsed is Dictionary:
		var mr: Variant = (parsed as Dictionary).get("modular_rig", {})
		if mr is Dictionary:
			return mr as Dictionary
	return {}


func _find_ap_recursive(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for ch in root.get_children():
		var found := _find_ap_recursive(ch)
		if found != null:
			return found
	return null


func _compute_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var aabb := mi.mesh.get_aabb()
				var xf := Transform3D.IDENTITY
				var p: Node = mi
				while p != null and p != root:
					if p is Node3D:
						xf = (p as Node3D).transform * xf
					p = p.get_parent()
				for i in range(8):
					var pt := xf * aabb.get_endpoint(i)
					if not has_any:
						result = AABB(pt, Vector3.ZERO)
						has_any = true
					else:
						result = result.expand(pt)
		for ch in cur.get_children():
			stack.append(ch)
	return result


func _save_viewport_png(abs_path: String) -> void:
	if _is_headless():
		return
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png(abs_path)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
	if not _is_headless():
		await RenderingServer.frame_post_draw


func _wait_rt_seconds(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()


func _wait_for_voxel_town(timeout_sec: float) -> Node:
	var elapsed := 0.0
	while elapsed < timeout_sec:
		var cs := get_tree().current_scene
		if cs != null and cs.get("player") != null:
			return cs
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	return null


func _dismiss_title_overlay_if_visible(town: Node) -> void:
	var to: Variant = town.get("_title_overlay")
	if to != null and to is CanvasItem and (to as CanvasItem).visible:
		if to.has_method("close_title_immediate"):
			to.call("close_title_immediate")
	town.set("_title_active", false)
	town.set("input_locked", false)
	if town.has_method("_set_main_hud_visible"):
		town.call("_set_main_hud_visible", true)


func _fail_and_quit(msg: String) -> void:
	push_error("[VOXEL-R19-CHARS] " + msg)
	get_tree().quit(1)
