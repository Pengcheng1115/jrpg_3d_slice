extends Node

## Stage A Round 19 Deterministic 1920x1080 VSync-OFF Art Audit Capture Runner.
## Captures 10 representative real gameplay shots + same_category_10_buildings.png
## into --r19-out-dir (default: deliverables/round19_art_audit/before),
## and writes exact coordinates/camera/audit metadata into capture_meta.json
## so Stage C can re-shoot identical viewpoints.

const TARGET_RES := Vector2i(1920, 1080)
const DEFAULT_OUT_DIR := "deliverables/round19_art_audit/before"
const INTERIOR_STAGE_Y := -80.0

const STUDIO_BUILDING_IDS: Array[String] = [
	"bakery_vox",
	"west_house_vox",
	"herbalist_shop_vox",
	"blacksmith_forge_vox",
	"tavern_inn_vox",
	"mayor_manor_vox",
	"guild_hall_vox",
	"windmill_tower_vox",
	"clock_tower_vox",
	"grand_cathedral_vox",
]

var _out_dir: String = ""
var _started: bool = false
var _errors: Array[String] = []
var _shots_meta: Array[Dictionary] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--r19-out-dir="):
			var d := a.substr("--r19-out-dir=".length()).strip_edges()
			if not d.is_empty():
				_out_dir = d
	if _out_dir.is_empty():
		var gs := get_node_or_null("/root/GameState")
		if gs != null and not str(gs.get("r19_out_dir")).is_empty():
			_out_dir = str(gs.get("r19_out_dir"))


func start() -> void:
	if _started:
		return
	_started = true
	var root_dir := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	if _out_dir.is_empty():
		_out_dir = root_dir.path_join(DEFAULT_OUT_DIR)
	elif not _out_dir.is_absolute_path():
		_out_dir = root_dir.path_join(_out_dir).simplify_path()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run_all")


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


func _run_all() -> void:
	print("[VOXEL-R19-CAPTURE] Starting Stage A 1920x1080 VSync-OFF Art Audit Capture -> ", _out_dir)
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

	var win_sz := DisplayServer.window_get_size()
	var vsync_mode := DisplayServer.window_get_vsync_mode()
	if not _is_headless():
		if win_sz != TARGET_RES:
			_errors.append("Window size mismatch: got %dx%d expected 1920x1080" % [win_sz.x, win_sz.y])
		if vsync_mode != DisplayServer.VSYNC_DISABLED:
			_errors.append("VSync not disabled (mode=%d)" % int(vsync_mode))

	var player := town.get("player") as CharacterBody3D
	if player == null:
		_fail_and_quit("Player CharacterBody3D missing in morningwind_plaza_voxel")
		return

	# Ensure default outdoor follow camera state & daytime mode
	if town.has_method("set_time_of_day"):
		town.call("set_time_of_day", "day")
	town.call("set_qa_camera_preset", "follow")
	town.call("reset_camera_view")
	await _wait_rt_seconds(0.35)

	# Freeze ambient NPC wandering slightly? No, let living world render naturally, just wait for camera & fade stabilization.
	var outdoor_specs: Array[Dictionary] = [
		{
			"shot_id": "shot_01",
			"filename": "shot_01_main_plaza.png",
			"desc": "T2 +10m central plaza, Morris & fountain",
			"pos": Vector3(-1.2, 10.0, 2.2),
			"player_yaw_rad": 2.35,
			"cam_yaw_deg": 0.0,
			"cam_dist": 17.5,
		},
		{
			"shot_id": "shot_02",
			"filename": "shot_02_arcade_underpass.png",
			"desc": "T0 vaulted arcade underpass around (0,0,-2.5)",
			"pos": Vector3(0.0, 0.0, -2.5),
			"player_yaw_rad": PI,
			"cam_yaw_deg": 0.0,
			"cam_dist": 17.5,
		},
		{
			"shot_id": "shot_03",
			"filename": "shot_03_modular_stairs.png",
			"desc": "Modular stairs mid/close shot (T2->T3 triumphal stairs alignment)",
			"pos": Vector3(0.0, 16.0, -23.4),
			"player_yaw_rad": PI,
			"cam_yaw_deg": 45.0,
			"cam_dist": 13.5,
		},
		{
			"shot_id": "shot_04",
			"filename": "shot_04_occlusion_cutaway.png",
			"desc": "Player behind MorningwindTavernInn at (-26.5,5.0,-9.2) showing silhouette/fade",
			"pos": Vector3(-26.5, 5.0, -9.2),
			"player_yaw_rad": PI,
			"cam_yaw_deg": 0.0,
			"cam_dist": 17.5,
			"is_occlusion_shot": true,
		},
		{
			"shot_id": "shot_05",
			"filename": "shot_05_district_east_farm.png",
			"desc": "East terraced farmland & windmill",
			"pos": Vector3(113.0, 5.00, -5.0),
			"player_yaw_rad": 2.75,
			"cam_yaw_deg": 0.0,
			"cam_dist": 24.0,
		},
		{
			"shot_id": "shot_06",
			"filename": "shot_06_district_west_ruins.png",
			"desc": "West ancient forest waterfall & ruins",
			"pos": Vector3(-113.0, 6.00, -2.5),
			"player_yaw_rad": 2.40,
			"cam_yaw_deg": 45.0,
			"cam_dist": 23.5,
		},
		{
			"shot_id": "shot_07",
			"filename": "shot_07_district_south_harbor.png",
			"desc": "South merchant road & stone harbor pier",
			"pos": Vector3(0.0, 0.0, 94.0),
			"player_yaw_rad": 0.25,
			"cam_yaw_deg": 135.0,
			"cam_dist": 23.0,
		},
		{
			"shot_id": "shot_08",
			"filename": "shot_08_district_north_watchpost.png",
			"desc": "North highland pasture & watchpost tower",
			"pos": Vector3(3.5, 8.00, -108.5),
			"player_yaw_rad": PI,
			"cam_yaw_deg": 0.0,
			"cam_dist": 24.0,
		},
	]

	for spec in outdoor_specs:
		await _capture_outdoor_shot(town, player, spec)

	# Shot 09: tavern_inn 1F cutaway
	await _capture_interior_shot(
		town, player,
		"shot_09", "shot_09_interior_tavern_1f.png",
		"tavern_inn 1F cutaway",
		"tavern_inn",
		Vector3(-0.5, INTERIOR_STAGE_Y, 1.8),
		PI, 0.0, 16.8
	)

	# Shot 10: grand_cathedral 1F cutaway
	await _capture_interior_shot(
		town, player,
		"shot_10", "shot_10_interior_cathedral_1f.png",
		"grand_cathedral 1F cutaway",
		"grand_cathedral",
		Vector3(0.0, INTERIOR_STAGE_Y, -5.6),
		PI, 0.0, 17.2
	)

	# Studio shot: line up 10 representative building GLBs on temporary studio stage, then clean up
	await _capture_10_buildings_studio(town)

	# Bonus Stage C night verification shot (only when set_time_of_day exists)
	if town.has_method("set_time_of_day"):
		await _capture_bonus_night_shot(town, player)

	_write_meta_and_quit(win_sz, vsync_mode)


func _place_player_and_camera(
	town: Node,
	player: CharacterBody3D,
	pos: Vector3,
	player_yaw_rad: float,
	cam_yaw_deg: float,
	cam_dist: float
) -> void:
	player.velocity = Vector3.ZERO
	player.floor_snap_length = 0.60
	player.global_position = pos
	town.set("_prev_phys_pos", pos)
	town.set("_curr_phys_pos", pos)
	town.set("_phys_pos_initialized", true)
	town.set("_move_state", 0)
	var vis := town.get("_player_visual") as Node3D
	if vis != null and is_instance_valid(vis):
		vis.position = Vector3.ZERO
		vis.rotation.y = player_yaw_rad
	if town.has_method("play_player_anim"):
		town.call("play_player_anim", "idle", 0.02)
	town.call("set_camera_orbit", cam_yaw_deg, -38.0, cam_dist)
	if town.has_method("_refresh_zone_plaque"):
		town.call("_refresh_zone_plaque", true)
	if town.has_method("_update_nearby_interactables"):
		town.call("_update_nearby_interactables")


func _capture_outdoor_shot(town: Node, player: CharacterBody3D, spec: Dictionary) -> void:
	var pos: Vector3 = spec["pos"] as Vector3
	var pyaw: float = float(spec["player_yaw_rad"])
	var cyaw: float = float(spec["cam_yaw_deg"])
	var cdist: float = float(spec["cam_dist"])
	_place_player_and_camera(town, player, pos, pyaw, cyaw, cdist)

	# Wait long enough for physics ground snap, occluder fade (0.62 transparency), and frame settle
	await _wait_rt_seconds(0.55)
	if town.has_method("_refresh_zone_plaque"):
		town.call("_refresh_zone_plaque", true)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var fname := str(spec["filename"])
	var out_path := _out_dir.path_join(fname)
	var img := await _save_viewport_png(out_path)
	var edge_audit := _audit_image_borders(img) if img != null else {}
	var cam_st := town.call("get_camera_state") as Dictionary
	var occ_st := town.call("get_occlusion_audit") as Dictionary

	if bool(spec.get("is_occlusion_shot", false)):
		if not bool(occ_st.get("occlusion_silhouette_active", false)) or int(occ_st.get("faded_occluder_count", 0)) < 1:
			_errors.append("shot_04 occlusion check unexpected: %s" % str(occ_st))

	_shots_meta.append({
		"shot_id": str(spec["shot_id"]),
		"filename": fname,
		"description": str(spec["desc"]),
		"mode": "outdoor",
		"requested_player_pos": _vec3_arr(pos),
		"actual_player_pos": _vec3_arr(player.global_position),
		"player_on_floor": player.is_on_floor(),
		"player_yaw_rad": snappedf(pyaw, 0.001),
		"cam_yaw_deg": snappedf(float(cam_st.get("cur_yaw_deg", cyaw)), 0.01),
		"cam_pitch_deg": snappedf(float(cam_st.get("cur_pitch_deg", -38.0)), 0.01),
		"cam_dist": snappedf(float(cam_st.get("cur_dist", cdist)), 0.02),
		"cam_fov": snappedf(float(cam_st.get("cur_fov", 36.0)), 0.02),
		"cam_global_pos": _vec3_arr(cam_st.get("cam_pos", Vector3.ZERO) as Vector3),
		"cam_focus_pos": _vec3_arr(cam_st.get("focus_pos", Vector3.ZERO) as Vector3),
		"occlusion_audit": occ_st,
		"edge_audit": edge_audit,
	})


func _capture_interior_shot(
	town: Node,
	player: CharacterBody3D,
	shot_id: String,
	filename: String,
	desc: String,
	interior_id: String,
	player_pos: Vector3,
	player_yaw_rad: float,
	cam_yaw_deg: float,
	cam_dist: float
) -> void:
	var entered := bool(town.call("enter_interior_by_id", interior_id, false))
	if not entered:
		_errors.append("Failed to enter interior '%s' for %s" % [interior_id, shot_id])
		return
	await _wait_rt_seconds(0.30)

	_place_player_and_camera(town, player, player_pos, player_yaw_rad, cam_yaw_deg, cam_dist)
	if town.has_method("_update_interior_floor_slicing"):
		town.call("_update_interior_floor_slicing", true)
	if town.has_method("_update_interior_cutaway_walls"):
		town.call("_update_interior_cutaway_walls")
	await _wait_rt_seconds(0.45)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var out_path := _out_dir.path_join(filename)
	var img := await _save_viewport_png(out_path)
	var edge_audit := _audit_image_borders(img) if img != null else {}
	var cam_st := town.call("get_camera_state") as Dictionary
	var fl_st := town.call("get_active_floor_state") as Dictionary

	_shots_meta.append({
		"shot_id": shot_id,
		"filename": filename,
		"description": desc,
		"mode": "interior",
		"interior_id": interior_id,
		"requested_player_pos": _vec3_arr(player_pos),
		"actual_player_pos": _vec3_arr(player.global_position),
		"player_on_floor": player.is_on_floor(),
		"player_yaw_rad": snappedf(player_yaw_rad, 0.001),
		"cam_yaw_deg": snappedf(float(cam_st.get("cur_yaw_deg", cam_yaw_deg)), 0.01),
		"cam_pitch_deg": snappedf(float(cam_st.get("cur_pitch_deg", -38.0)), 0.01),
		"cam_dist": snappedf(float(cam_st.get("cur_dist", cam_dist)), 0.02),
		"cam_fov": snappedf(float(cam_st.get("cur_fov", 36.0)), 0.02),
		"cam_global_pos": _vec3_arr(cam_st.get("cam_pos", Vector3.ZERO) as Vector3),
		"cam_focus_pos": _vec3_arr(cam_st.get("focus_pos", Vector3.ZERO) as Vector3),
		"floor_state": fl_st,
		"edge_audit": edge_audit,
	})

	town.call("exit_interior", false)
	await _wait_rt_seconds(0.25)


func _capture_10_buildings_studio(town: Node) -> void:
	# Hide town & HUD overlays temporarily for a clean 2x5 studio comparison of 10 building GLBs
	var town_root := town.get("_town_root") as Node3D
	var prev_town_vis := town_root.visible if town_root != null else true
	if town_root != null:
		town_root.visible = false

	var hud_hidden: Array[Dictionary] = []
	var cl_queue: Array[Node] = [town]
	while not cl_queue.is_empty():
		var cur_n: Node = cl_queue.pop_front()
		if cur_n is CanvasLayer:
			var cl := cur_n as CanvasLayer
			hud_hidden.append({"node": cl, "visible": cl.visible})
			cl.visible = false
		for ch in cur_n.get_children():
			cl_queue.append(ch)
	var mm := town.call("get_minimap_overlay") as Control
	if mm != null and mm.has_method("set_interior_suppressed"):
		mm.call("set_interior_suppressed", true)
	var shop_ui := town.call("get_shop_ui") as CanvasLayer
	var shop_sub_layer: CanvasLayer = null
	if shop_ui != null:
		shop_ui.set_process(false)
		shop_ui.visible = false
		shop_sub_layer = shop_ui.get("_hud_sub_layer") as CanvasLayer
		if shop_sub_layer != null:
			shop_sub_layer.visible = false

	var rig := town.call("get_environment_rig") as Node
	var prev_cam := town.get("follow_cam") as Camera3D

	var studio_root := Node3D.new()
	studio_root.name = "TempBuildingLineupStudio"
	studio_root.position = Vector3(0.0, 220.0, 0.0)
	town.add_child(studio_root)

	# Warm neutral studio backdrop floor
	var floor_mi := MeshInstance3D.new()
	var floor_box := BoxMesh.new()
	floor_box.size = Vector3(84.0, 0.4, 48.0)
	floor_mi.mesh = floor_box
	floor_mi.position = Vector3(0.0, -0.2, 0.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#CFC6B4")
	floor_mat.roughness = 0.92
	floor_mat.metallic = 0.0
	floor_mat.metallic_specular = 0.12
	floor_mi.material_override = floor_mat
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	studio_root.add_child(floor_mi)

	# 2 rows x 5 columns staggered layout (front: smaller shops/houses, back: taller landmarks)
	var placed_items: Array[Dictionary] = []
	var col_xs: Array[float] = [-20.5, -10.3, 0.0, 10.3, 20.5]
	var row_zs: Array[float] = [9.8, -8.4]
	var shared_voxel_mat := preload("res://scripts/voxel_r11/voxel_town_builder.gd").get_shared_voxel_material()

	for idx in range(STUDIO_BUILDING_IDS.size()):
		var bid := STUDIO_BUILDING_IDS[idx]
		var r := idx / 5
		var c := idx % 5
		var pos_local := Vector3(col_xs[c], 0.0, row_zs[r])
		var glb_path := "res://assets/voxel_r11/buildings/%s.glb" % bid
		var packed := ResourceLoader.load(glb_path) as PackedScene
		if packed == null:
			_errors.append("Studio failed loading building GLB: %s" % glb_path)
			continue
		var inst := packed.instantiate() as Node3D
		if inst == null:
			continue
		inst.name = "Studio_%02d_%s" % [idx + 1, bid]
		inst.position = pos_local
		inst.rotation_degrees = Vector3(0.0, -14.0 if r == 0 else -10.0, 0.0)
		studio_root.add_child(inst)

		# Apply exact shared voxel material & compute AABB to snap base flush onto y=0
		var stack: Array[Node] = [inst]
		var min_y := INF
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				if mi.mesh != null:
					for s_idx in range(mi.mesh.get_surface_count()):
						mi.set_surface_override_material(s_idx, shared_voxel_mat)
					var xf := inst.global_transform.affine_inverse() * mi.global_transform
					var box := mi.mesh.get_aabb()
					for ci in range(8):
						var pt := xf * box.get_endpoint(ci)
						min_y = minf(min_y, pt.y)
			for ch in cur.get_children():
				stack.append(ch)
		if min_y < INF and absf(min_y) > 0.002:
			inst.position.y -= min_y

		# Crisp floor label in front of each building
		var lbl := Label3D.new()
		lbl.text = "%02d %s" % [idx + 1, bid.trim_suffix("_vox")]
		lbl.font_size = 54
		lbl.pixel_size = 0.012
		lbl.modulate = Color("#241B14")
		lbl.outline_modulate = Color("#F5EBD6")
		lbl.outline_size = 8
		lbl.position = Vector3(pos_local.x, 0.30, pos_local.z + (5.2 if r == 0 else 5.6))
		lbl.rotation_degrees = Vector3(-40.0, 0.0, 0.0)
		studio_root.add_child(lbl)

		placed_items.append({
			"slot": idx + 1,
			"asset_id": bid,
			"glb_path": glb_path,
			"row": r,
			"col": c,
			"local_pos": _vec3_arr(inst.position),
		})

	var studio_cam := Camera3D.new()
	studio_cam.name = "TempStudioCamera"
	studio_cam.fov = 34.0
	studio_cam.near = 0.2
	studio_cam.far = 350.0
	studio_root.add_child(studio_cam)
	var cam_target := Vector3(0.4, 3.2, 0.8)
	var cam_pos := Vector3(0.4, 28.0, 56.5)
	studio_cam.global_position = studio_root.global_position + cam_pos
	studio_cam.look_at(studio_root.global_position + cam_target, Vector3.UP)
	studio_cam.current = true

	# Disable Tilt-Shift DoF blur temporarily so all 10 buildings are crystal-sharp
	var cam_attrs: CameraAttributesPractical = rig.get("camera_attrs") as CameraAttributesPractical if rig != null else null
	var prev_far_dof := true
	var prev_near_dof := true
	if cam_attrs != null:
		prev_far_dof = cam_attrs.dof_blur_far_enabled
		prev_near_dof = cam_attrs.dof_blur_near_enabled
		cam_attrs.dof_blur_far_enabled = false
		cam_attrs.dof_blur_near_enabled = false

	await _wait_rt_seconds(0.35)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var out_path := _out_dir.path_join("same_category_10_buildings.png")
	await _save_viewport_png(out_path)

	_shots_meta.append({
		"shot_id": "same_category_10_buildings",
		"filename": "same_category_10_buildings.png",
		"description": "2x5 studio lineup of 10 representative building GLBs from assets/voxel_r11/buildings/",
		"mode": "studio",
		"buildings": placed_items,
	})

	# Clean up temporary studio stage & restore town visibility/HUD/camera
	if cam_attrs != null:
		cam_attrs.dof_blur_far_enabled = prev_far_dof
		cam_attrs.dof_blur_near_enabled = prev_near_dof
	if prev_cam != null and is_instance_valid(prev_cam):
		prev_cam.current = true
	studio_root.queue_free()
	if town_root != null:
		town_root.visible = prev_town_vis
	for hd in hud_hidden:
		var cl := hd["node"] as CanvasLayer
		if cl != null and is_instance_valid(cl):
			cl.visible = bool(hd["visible"])
	if mm != null and mm.has_method("set_interior_suppressed"):
		mm.call("set_interior_suppressed", false)
	if shop_ui != null:
		shop_ui.visible = true
		shop_ui.set_process(true)
	if shop_sub_layer != null:
		shop_sub_layer.visible = true
	await get_tree().process_frame


func _capture_bonus_night_shot(town: Node, player: CharacterBody3D) -> void:
	town.call("set_time_of_day", "night")
	var pos := Vector3(0.0, 0.0, 15.5)
	_place_player_and_camera(town, player, pos, PI, 0.0, 24.0)
	await _wait_rt_seconds(0.55)
	if town.has_method("_refresh_zone_plaque"):
		town.call("_refresh_zone_plaque", true)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var fname := "bonus_night_plaza_arcade.png"
	var out_path := _out_dir.path_join(fname)
	var img := await _save_viewport_png(out_path)
	var edge_audit := _audit_image_borders(img) if img != null else {}
	var cam_st := town.call("get_camera_state") as Dictionary

	_shots_meta.append({
		"shot_id": "bonus_night_plaza_arcade",
		"filename": fname,
		"description": "Night mode verification showing T0 arcade & T2 plaza GrimKill point lights",
		"mode": "outdoor_night",
		"requested_player_pos": _vec3_arr(pos),
		"actual_player_pos": _vec3_arr(player.global_position),
		"player_on_floor": player.is_on_floor(),
		"player_yaw_rad": snappedf(PI, 0.001),
		"cam_yaw_deg": snappedf(float(cam_st.get("cur_yaw_deg", 0.0)), 0.01),
		"cam_pitch_deg": snappedf(float(cam_st.get("cur_pitch_deg", -38.0)), 0.01),
		"cam_dist": snappedf(float(cam_st.get("cur_dist", 24.0)), 0.02),
		"cam_fov": snappedf(float(cam_st.get("cur_fov", 36.0)), 0.02),
		"cam_global_pos": _vec3_arr(cam_st.get("cam_pos", Vector3.ZERO) as Vector3),
		"cam_focus_pos": _vec3_arr(cam_st.get("focus_pos", Vector3.ZERO) as Vector3),
		"edge_audit": edge_audit,
	})

	town.call("set_time_of_day", "day")
	await _wait_rt_seconds(0.25)


func _save_viewport_png(out_path: String) -> Image:
	var vp := get_viewport()
	if vp == null:
		_errors.append("Null viewport for " + out_path)
		return null
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		_errors.append("Empty viewport image for " + out_path)
		return null
	var err := img.save_png(out_path)
	if err != OK:
		_errors.append("Failed saving %s (err=%d)" % [out_path, err])
		return null
	print("[VOXEL-R19-CAPTURE] Saved %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])
	return img


func _audit_image_borders(img: Image) -> Dictionary:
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


func _wait_rt_seconds(sec: float) -> void:
	var target_ms := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < target_ms:
		await get_tree().process_frame


func _vec3_arr(v: Vector3) -> Array[float]:
	return [snappedf(v.x, 0.002), snappedf(v.y, 0.002), snappedf(v.z, 0.002)]


func _write_meta_and_quit(win_sz: Vector2i, vsync_mode: int) -> void:
	var meta_path := _out_dir.path_join("capture_meta.json")
	var payload := {
		"round": 19,
		"stage": "A",
		"out_dir": _out_dir,
		"window": {
			"width": win_sz.x,
			"height": win_sz.y,
			"vsync_disabled": vsync_mode == DisplayServer.VSYNC_DISABLED,
			"headless": _is_headless(),
		},
		"shots_count": _shots_meta.size(),
		"shots": _shots_meta,
		"errors": _errors,
	}
	var f := FileAccess.open(meta_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()
	print("[VOXEL-R19-CAPTURE] Wrote %s | shots=%d | errors=%d" % [meta_path, _shots_meta.size(), _errors.size()])
	if not _errors.is_empty():
		for e in _errors:
			printerr("[VOXEL-R19-CAPTURE][ERROR] ", e)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	_errors.append(reason)
	_write_meta_and_quit(DisplayServer.window_get_size(), int(DisplayServer.window_get_vsync_mode()))
