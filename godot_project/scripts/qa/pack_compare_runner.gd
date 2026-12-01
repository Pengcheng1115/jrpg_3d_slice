extends Node3D
class_name PackCompareRunner

## Locked Camera & Reference Constants (strictly identical across all 3 packs)
const OVERVIEW_POS := Vector3(0.0, 8.5, 17.5)
const OVERVIEW_TARGET := Vector3(0.0, 2.2, -2.5)
const OVERVIEW_FOV := 46.0

const CLOSEUP_POS := Vector3(0.0, 1.30, 10.6)
const CLOSEUP_TARGET := Vector3(0.0, 0.88, 2.2)
const CLOSEUP_FOV := 35.0

const TARGET_HUMANOID_HEIGHT := 1.65
const MAX_MONSTER_WIDTH := 1.48
const TARGET_BUILDING_AVG_HEIGHT := 5.20
const TARGET_TREE_HEIGHT := 4.30
const TARGET_ARCH_MAX_DIM := 2.75
const TARGET_CHEST_HEIGHT := 0.80

const OUTPUT_RES_DIR := "res://../deliverables/round2_compare"

const FRONT_ROW_Z := 2.2
const FRONT_ROW_XS := [-3.3, -1.65, 0.0, 1.65, 3.3]
const BUILDING_Z := -6.2
const BUILDING_XS := [-8.2, 0.0, 8.2]

var _stage_root: Node3D = null
var _pack_root: Node3D = null
var _cam: Camera3D = null
var _hud_layer: CanvasLayer = null
var _badge_title: Label = null
var _badge_sub: Label = null

var _only_pack: String = ""
var _only_view: String = ""
var _interactive_mode: bool = false


func _ready() -> void:
	_parse_args()
	_ensure_1080p_window()
	_build_environment_and_lighting()
	_build_reference_stage()
	_build_locked_camera()
	_build_badge_hud()

	_pack_root = Node3D.new()
	_pack_root.name = "ActivePackRoot"
	add_child(_pack_root)

	if _interactive_mode:
		var start_pack := _only_pack if not _only_pack.is_empty() else "kaykit"
		var start_view := _only_view if not _only_view.is_empty() else "overview"
		_load_and_display_pack.call_deferred(start_pack, start_view)
	else:
		_run_capture_sequence.call_deferred()


func _parse_args() -> void:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for arg in all_args:
		if arg == "--interactive":
			_interactive_mode = true
		elif arg.begins_with("--pack="):
			_only_pack = arg.substr("--pack=".length()).strip_edges().to_lower()
		elif arg.begins_with("--view="):
			_only_view = arg.substr("--view=".length()).strip_edges().to_lower()


func _ensure_1080p_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_size() != Vector2i(1920, 1080):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))


func _build_environment_and_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "CompareSunLight"
	sun.rotation_degrees = Vector3(-46.0, 30.0, 0.0)
	sun.light_color = Color("#FFF4E0")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 65.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.8
	sun.shadow_blur = 1.4
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "CompareFillLight"
	fill.rotation_degrees = Vector3(-30.0, -145.0, 0.0)
	fill.light_color = Color("#DDEEFF")
	fill.light_energy = 0.28
	fill.shadow_enabled = false
	add_child(fill)

	var world_env := WorldEnvironment.new()
	world_env.name = "CompareWorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#7CC2E8")
	sky_mat.sky_horizon_color = Color("#EBF5F7")
	sky_mat.sky_curve = 0.14
	sky_mat.ground_bottom_color = Color("#6AA54C")
	sky_mat.ground_horizon_color = Color("#D6EAD8")
	sky_mat.ground_curve = 0.12
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.50
	env.ambient_light_color = Color("#7CC2E8")
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.ssao_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	world_env.environment = env
	add_child(world_env)


func _build_reference_stage() -> void:
	_stage_root = Node3D.new()
	_stage_root.name = "ReferenceStage"
	add_child(_stage_root)

	# 1. Surrounding meadow grass lawn (260m x 260m, top at y = -0.025 so horizon has no floating square edge)
	var grass_mi := MeshInstance3D.new()
	grass_mi.name = "GrassLawn"
	var grass_plane := PlaneMesh.new()
	grass_plane.size = Vector2(260.0, 260.0)
	grass_mi.mesh = grass_plane
	grass_mi.position = Vector3(0.0, -0.025, -20.0)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_texture = _make_grass_texture()
	grass_mat.uv1_scale = Vector3(65.0, 65.0, 1.0)
	grass_mat.roughness = 0.94
	grass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	grass_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	grass_mi.material_override = grass_mat
	grass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage_root.add_child(grass_mi)

	# 2. Central flagstone plaza (26m x 18m, top strictly at y = 0.0)
	var plaza_mi := MeshInstance3D.new()
	plaza_mi.name = "StonePlaza"
	var plaza_box := BoxMesh.new()
	plaza_box.size = Vector3(26.0, 0.05, 18.0)
	plaza_mi.mesh = plaza_box
	plaza_mi.position = Vector3(0.0, -0.025, -2.0)
	var plaza_mat := StandardMaterial3D.new()
	plaza_mat.albedo_texture = _make_flagstone_texture()
	plaza_mat.uv1_scale = Vector3(8.5, 6.0, 1.0)
	plaza_mat.roughness = 0.90
	plaza_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	plaza_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plaza_mi.material_override = plaza_mat
	plaza_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage_root.add_child(plaza_mi)

	# 3. Clean stone border curbs around plaza perimeter
	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color("#A59C8C")
	curb_mat.roughness = 0.90
	curb_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var curbs := [
		{"pos": Vector3(0.0, 0.04, -11.0), "size": Vector3(26.5, 0.08, 0.4)},
		{"pos": Vector3(-13.05, 0.04, -2.0), "size": Vector3(0.4, 0.08, 18.4)},
		{"pos": Vector3(13.05, 0.04, -2.0), "size": Vector3(0.4, 0.08, 18.4)},
		{"pos": Vector3(0.0, 0.02, 7.0), "size": Vector3(26.5, 0.04, 0.35)},
	]
	for i in range(curbs.size()):
		var c := MeshInstance3D.new()
		c.name = "PlazaCurb_%d" % i
		var b := BoxMesh.new()
		b.size = curbs[i]["size"]
		c.mesh = b
		c.position = curbs[i]["pos"]
		c.material_override = curb_mat
		_stage_root.add_child(c)


func _make_grass_texture() -> ImageTexture:
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var c0 := Color("#74B254")
	var c1 := Color("#6CA84D")
	var c2 := Color("#7EBC5D")
	for y in range(h):
		for x in range(w):
			var hash_v := ((x * 73856093) ^ (y * 19349663)) & 255
			var col := c0
			if hash_v < 65:
				col = c1
			elif hash_v > 205:
				col = c2
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_flagstone_texture() -> ImageTexture:
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var tones := [Color("#C7BFB1"), Color("#BEB6A7"), Color("#CFC8BB"), Color("#C3BBAE")]
	var mortar := Color("#9E9587")
	var rows := 4
	var cols := 4
	var rh := h / rows
	var cw := w / cols
	for y in range(h):
		var r := y / rh
		var offset := (cw / 2) if (r % 2 == 1) else 0
		var in_y := y % rh
		for x in range(w):
			var lx := (x + offset) % w
			var c := lx / cw
			var in_x := lx % cw
			if in_y < 2 or in_x < 2:
				img.set_pixel(x, y, mortar)
			else:
				var idx := (r * 7 + c * 11) % tones.size()
				img.set_pixel(x, y, tones[idx])
	return ImageTexture.create_from_image(img)


func _build_locked_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "LockedCompareCamera"
	_cam.current = true
	_cam.near = 0.1
	_cam.far = 200.0
	add_child(_cam)
	_apply_camera_mode("overview")


func _apply_camera_mode(view_mode: String) -> void:
	if view_mode == "closeup":
		_cam.fov = CLOSEUP_FOV
		_cam.look_at_from_position(CLOSEUP_POS, CLOSEUP_TARGET, Vector3.UP)
	else:
		_cam.fov = OVERVIEW_FOV
		_cam.look_at_from_position(OVERVIEW_POS, OVERVIEW_TARGET, Vector3.UP)


func _build_badge_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "BadgeHUD"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	_hud_layer.add_child(margin)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.14, 0.84)
	sb.border_color = Color(0.88, 0.72, 0.34, 0.90)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	_badge_title = Label.new()
	_badge_title.add_theme_font_size_override("font_size", 28)
	_badge_title.add_theme_color_override("font_color", Color("#F8F2E4"))
	if GameState != null and GameState.ui_theme != null:
		_badge_title.theme = GameState.ui_theme
	vbox.add_child(_badge_title)

	_badge_sub = Label.new()
	_badge_sub.add_theme_font_size_override("font_size", 18)
	_badge_sub.add_theme_color_override("font_color", Color("#D2C7B0"))
	if GameState != null and GameState.ui_theme != null:
		_badge_sub.theme = GameState.ui_theme
	vbox.add_child(_badge_sub)


func _run_capture_sequence() -> void:
	var out_dir := ProjectSettings.globalize_path(OUTPUT_RES_DIR)
	DirAccess.make_dir_recursive_absolute(out_dir)

	var jobs := [
		{"pack": "kaykit", "prefix": "01_kaykit"},
		{"pack": "quaternius", "prefix": "02_quaternius"},
		{"pack": "kenney", "prefix": "03_kenney"},
	]

	for job in jobs:
		var pack_id: String = job["pack"]
		if not _only_pack.is_empty() and pack_id != _only_pack:
			continue
		var prefix: String = job["prefix"]
		if _only_view.is_empty() or _only_view == "overview":
			await _load_and_display_pack(pack_id, "overview")
			await _capture_png(out_dir.path_join(prefix + "_overview.png"))
		else:
			await _load_and_display_pack(pack_id, "closeup")

		if _only_view.is_empty() or _only_view == "closeup":
			_apply_camera_mode("closeup")
			_update_badge_for_view(pack_id, "closeup")
			await _wait_render_frames(6)
			await _capture_png(out_dir.path_join(prefix + "_closeup.png"))

	print("[PACK-COMPARE] All requested captures complete -> ", out_dir)
	get_tree().quit(0)


func _wait_render_frames(count: int = 3) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _capture_png(abs_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		push_error("[PACK-COMPARE] Null viewport image for " + abs_path)
		return
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("[PACK-COMPARE] Failed saving PNG: %s (err=%d)" % [abs_path, err])
		return
	print("[PACK-COMPARE] Saved %dx%d -> %s" % [img.get_width(), img.get_height(), abs_path])


func _clear_pack_root() -> void:
	for child in _pack_root.get_children():
		_pack_root.remove_child(child)
		child.queue_free()
	await _wait_render_frames(2)


func _load_and_display_pack(pack_id: String, view_mode: String) -> void:
	await _clear_pack_root()
	_apply_camera_mode(view_mode)
	var cfg := _get_pack_config(pack_id)
	var summary := _populate_pack(pack_id, cfg)
	_badge_title.set_meta("anim_note", summary.get("anim_note", ""))
	_badge_title.set_meta("scale_note", summary.get("scale_note", ""))
	_update_badge_for_view(pack_id, view_mode)
	await _wait_render_frames(10)
	await get_tree().create_timer(0.35).timeout


func _update_badge_for_view(pack_id: String, view_mode: String) -> void:
	var cfg := _get_pack_config(pack_id)
	var anim_note := String(_badge_title.get_meta("anim_note", ""))
	var scale_note := String(_badge_title.get_meta("scale_note", ""))
	_badge_title.text = cfg.get("display_name", pack_id.capitalize())
	if view_mode == "overview":
		_badge_sub.text = "Overview (Locked Cam) | 3 Buildings + 3 Heroes + 2 Monsters"
	else:
		_badge_sub.text = "Close-up (Locked Cam, ~%.2fm) | %s | %s" % [TARGET_HUMANOID_HEIGHT, scale_note, anim_note]


func _get_pack_config(pack_id: String) -> Dictionary:
	match pack_id:
		"kaykit":
			return {
				"display_name": "KayKit (CC0 1.0)",
				"characters": [
					{"name": "Knight", "path": "res://assets/pack_compare/kaykit/characters/Knight.glb", "yaw": 0.0},
					{"name": "Mage", "path": "res://assets/pack_compare/kaykit/characters/Mage.glb", "yaw": 0.0},
					{"name": "Rogue_Hooded", "path": "res://assets/pack_compare/kaykit/characters/Rogue_Hooded.glb", "yaw": 0.0},
				],
				"monsters": [
					{"name": "Skeleton_Warrior", "path": "res://assets/pack_compare/kaykit/monsters/Skeleton_Warrior.glb", "yaw": 0.0},
					{"name": "Skeleton_Mage", "path": "res://assets/pack_compare/kaykit/monsters/Skeleton_Mage.glb", "yaw": 0.0},
				],
				"buildings": [
					{"name": "Blacksmith", "path": "res://assets/pack_compare/kaykit/buildings/building_blacksmith_blue.glb", "yaw": 12.0},
					{"name": "Tavern", "path": "res://assets/pack_compare/kaykit/buildings/building_tavern_blue.glb", "yaw": 0.0},
					{"name": "Windmill", "path": "res://assets/pack_compare/kaykit/buildings/building_windmill_blue.glb", "yaw": -12.0},
				],
				"dungeon": {
					"arch": "res://assets/pack_compare/kaykit/dungeon/dungeon_wall_arched.glb",
					"chest": "res://assets/pack_compare/kaykit/dungeon/dungeon_chest_gold.glb",
					"prop": "res://assets/pack_compare/kaykit/dungeon/dungeon_pillar_decorated.glb",
				},
				"nature": {
					"tree_a": "res://assets/pack_compare/kaykit/nature/Tree_1_A_Color1.glb",
					"tree_b": "res://assets/pack_compare/kaykit/nature/Tree_3_A_Color1.glb",
					"rock": "res://assets/pack_compare/kaykit/nature/Rock_3_A_Color1.glb",
					"bush": "res://assets/pack_compare/kaykit/nature/Bush_3_A_Color1.glb",
					"flower": "res://assets/pack_compare/kaykit/nature/Bush_1_A_Color1.glb",
					"grass": "res://assets/pack_compare/kaykit/nature/Grass_1_A_Color1.glb",
				}
			}
		"quaternius":
			return {
				"display_name": "Quaternius (CC0 + QAL)",
				"characters": [
					{"name": "Human_Ranger", "path": "res://assets/pack_compare/quaternius/characters/char_human_ranger.glb", "yaw": 0.0},
					{"name": "Elf_Female", "path": "res://assets/pack_compare/quaternius/characters/char_elf_female.glb", "yaw": 0.0},
					{"name": "Orc_Male", "path": "res://assets/pack_compare/quaternius/characters/char_orc_male.glb", "yaw": 0.0},
				],
				"monsters": [
					{"name": "Imp", "path": "res://assets/pack_compare/quaternius/monsters/monster_imp.glb", "yaw": 0.0},
					{"name": "Slime", "path": "res://assets/pack_compare/quaternius/monsters/monster_slime.glb", "yaw": 0.0},
				],
				"buildings": [
					{"name": "Cottage", "path": "res://assets/pack_compare/quaternius/buildings/village_cottage.glb", "yaw": 12.0},
					{"name": "Tavern", "path": "res://assets/pack_compare/quaternius/buildings/village_tavern.glb", "yaw": 0.0},
					{"name": "Watchtower", "path": "res://assets/pack_compare/quaternius/buildings/village_watchtower.glb", "yaw": -12.0},
				],
				"dungeon": {},
				"nature": {
					"tree_a": "res://assets/pack_compare/quaternius/nature/tree_common.glb",
					"tree_b": "res://assets/pack_compare/quaternius/nature/tree_pine.glb",
					"rock": "res://assets/pack_compare/quaternius/nature/rock_medium.glb",
					"bush": "res://assets/pack_compare/quaternius/nature/bush_flowers.glb",
					"flower": "res://assets/pack_compare/quaternius/nature/flower_cluster.glb",
					"grass": "res://assets/pack_compare/quaternius/nature/grass_clump.glb",
				}
			}
		"kenney":
			return {
				"display_name": "Kenney (CC0 1.0)",
				"characters": [
					{"name": "Knight", "path": "res://assets/pack_compare/kenney/characters/char_knight.glb", "yaw": 0.0},
					{"name": "Female_C", "path": "res://assets/pack_compare/kenney/characters/char_female_c.glb", "yaw": 0.0},
					{"name": "Raider", "path": "res://assets/pack_compare/kenney/characters/char_raider.glb", "yaw": 0.0},
				],
				"monsters": [
					{"name": "Orc", "path": "res://assets/pack_compare/kenney/monsters/monster_orc.glb", "yaw": 0.0},
					{"name": "Skeleton", "path": "res://assets/pack_compare/kenney/monsters/monster_skeleton.glb", "yaw": 0.0},
				],
				"buildings": [
					{"name": "Cottage", "path": "res://assets/pack_compare/kenney/buildings/building_cottage.glb", "yaw": 12.0},
					{"name": "Tavern_Mill", "path": "res://assets/pack_compare/kenney/buildings/building_tavern_mill.glb", "yaw": 0.0},
					{"name": "Windmill", "path": "res://assets/pack_compare/kenney/buildings/building_windmill.glb", "yaw": -12.0},
				],
				"dungeon": {
					"arch": "res://assets/pack_compare/kenney/dungeon/dungeon_arch_gate.glb",
					"chest": "res://assets/pack_compare/kenney/dungeon/dungeon_chest.glb",
					"prop": "res://assets/pack_compare/kenney/dungeon/dungeon_barrel.glb",
				},
				"nature": {
					"tree_a": "res://assets/pack_compare/kenney/nature/tree_oak.glb",
					"tree_b": "res://assets/pack_compare/kenney/nature/tree_pine.glb",
					"rock": "res://assets/pack_compare/kenney/nature/rock_large.glb",
					"bush": "res://assets/pack_compare/kenney/nature/bush_detailed.glb",
					"flower": "res://assets/pack_compare/kenney/nature/flower_red.glb",
					"grass": "res://assets/pack_compare/kenney/nature/grass_large.glb",
				}
			}
	return {}


func _populate_pack(pack_id: String, cfg: Dictionary) -> Dictionary:
	print("============================================================")
	print("[PACK-COMPARE] Populating pack: ", pack_id)

	# 1. Measure raw humanoid heights & compute uniform humanoid scale
	var chars: Array = cfg.get("characters", [])
	var char_raw_data: Array[Dictionary] = []
	var sum_char_h := 0.0
	for c in chars:
		var inst := _instantiate_glb(c["path"])
		if inst == null:
			continue
		var box := compute_hierarchy_aabb(inst)
		var h := maxf(box.size.y, 0.05)
		sum_char_h += h
		char_raw_data.append({"cfg": c, "inst": inst, "aabb": box, "raw_h": h})

	var avg_char_h := sum_char_h / maxf(float(char_raw_data.size()), 1.0)
	var char_scale := TARGET_HUMANOID_HEIGHT / avg_char_h
	print("[PACK-COMPARE] [%s] Avg raw humanoid height = %.3fm -> unified char_scale = %.3fx (target %.2fm)" % [
		pack_id, avg_char_h, char_scale, TARGET_HUMANOID_HEIGHT
	])

	# Place 3 humanoids at slots 0, 1, 2
	var animated_count := 0
	var total_actors := 0
	for i in range(char_raw_data.size()):
		var item: Dictionary = char_raw_data[i]
		var c: Dictionary = item["cfg"]
		var inst: Node3D = item["inst"]
		var box: AABB = item["aabb"]
		var raw_h: float = item["raw_h"]
		var pos := Vector3(FRONT_ROW_XS[i], 0.0, FRONT_ROW_Z)
		var clip := _mount_normalized_unit(inst, box, char_scale, pos, float(c.get("yaw", 0.0)), true)
		total_actors += 1
		if not clip.is_empty():
			animated_count += 1
		print("  [Char %d] %s | raw_h=%.3fm | scale=%.3fx -> final_h=%.3fm | anim=%s" % [
			i, c["name"], raw_h, char_scale, raw_h * char_scale, ("NONE" if clip.is_empty() else clip)
		])

	# 2. Place 2 monsters at slots 3, 4 (apply pack char_scale unless excessively wide)
	var monsters: Array = cfg.get("monsters", [])
	for j in range(monsters.size()):
		var m: Dictionary = monsters[j]
		var inst := _instantiate_glb(m["path"])
		if inst == null:
			continue
		var box := compute_hierarchy_aabb(inst)
		var m_scale := char_scale
		var scaled_w := box.size.x * m_scale
		var clamp_note := ""
		if scaled_w > MAX_MONSTER_WIDTH:
			m_scale = MAX_MONSTER_WIDTH / maxf(box.size.x, 0.05)
			clamp_note = " (width-clamped from %.3fx)" % char_scale
		var slot_idx := mini(3 + j, FRONT_ROW_XS.size() - 1)
		var pos := Vector3(FRONT_ROW_XS[slot_idx], 0.0, FRONT_ROW_Z)
		var clip := _mount_normalized_unit(inst, box, m_scale, pos, float(m.get("yaw", 0.0)), true)
		total_actors += 1
		if not clip.is_empty():
			animated_count += 1
		print("  [Monster %d] %s | raw_xyz=(%.2f, %.2f, %.2f)m | scale=%.3fx%s -> final_h=%.3fm | anim=%s" % [
			j, m["name"], box.size.x, box.size.y, box.size.z, m_scale, clamp_note, box.size.y * m_scale,
			("NONE" if clip.is_empty() else clip)
		])

	# 3. Measure & place 3 representative buildings at Z = BUILDING_Z
	var buildings: Array = cfg.get("buildings", [])
	var bldg_data: Array[Dictionary] = []
	var sum_bldg_h := 0.0
	for b in buildings:
		var inst := _instantiate_glb(b["path"])
		if inst == null:
			continue
		var box := compute_hierarchy_aabb(inst)
		sum_bldg_h += maxf(box.size.y, 0.1)
		bldg_data.append({"cfg": b, "inst": inst, "aabb": box})

	var avg_bldg_h := sum_bldg_h / maxf(float(bldg_data.size()), 1.0)
	var bldg_scale := TARGET_BUILDING_AVG_HEIGHT / avg_bldg_h
	print("[PACK-COMPARE] [%s] Avg raw building height = %.3fm -> unified bldg_scale = %.3fx" % [
		pack_id, avg_bldg_h, bldg_scale
	])
	for i in range(bldg_data.size()):
		var item: Dictionary = bldg_data[i]
		var b: Dictionary = item["cfg"]
		var inst: Node3D = item["inst"]
		var box: AABB = item["aabb"]
		var pos := Vector3(BUILDING_XS[mini(i, BUILDING_XS.size() - 1)], 0.0, BUILDING_Z)
		_mount_normalized_unit(inst, box, bldg_scale, pos, float(b.get("yaw", 0.0)), false)
		print("  [Bldg %d] %s | raw_xyz=(%.2f, %.2f, %.2f)m | scale=%.3fx -> final_h=%.2fm" % [
			i, b["name"], box.size.x, box.size.y, box.size.z, bldg_scale, box.size.y * bldg_scale
		])

	# 4. Place flanking nature & dungeon props
	var nature: Dictionary = cfg.get("nature", {})
	_place_nature_flanks(nature)
	var dungeon: Dictionary = cfg.get("dungeon", {})
	_place_dungeon_accents(dungeon)

	var anim_note := "Idle Anim: %d/%d" % [animated_count, total_actors]
	if animated_count == 0:
		anim_note = "Anim: None (Static)"
	var scale_note := "CharScale %.2fx (RawAvg %.2fm)" % [char_scale, avg_char_h]
	return {"anim_note": anim_note, "scale_note": scale_note}


func _place_nature_flanks(nature: Dictionary) -> void:
	if nature.is_empty():
		return
	var tree_spots := [
		{"key": "tree_a", "pos": Vector3(-13.8, 0.0, -4.6), "yaw": 18.0, "target_h": TARGET_TREE_HEIGHT},
		{"key": "tree_b", "pos": Vector3(13.8, 0.0, -4.6), "yaw": -24.0, "target_h": TARGET_TREE_HEIGHT * 0.94},
		{"key": "tree_b", "pos": Vector3(-13.6, 0.0, 1.4), "yaw": 42.0, "target_h": TARGET_TREE_HEIGHT * 0.85},
		{"key": "tree_a", "pos": Vector3(13.6, 0.0, 1.4), "yaw": -35.0, "target_h": TARGET_TREE_HEIGHT * 0.88},
	]
	for t in tree_spots:
		var path := String(nature.get(t["key"], ""))
		if path.is_empty():
			continue
		var inst := _instantiate_glb(path)
		if inst != null:
			var box := compute_hierarchy_aabb(inst)
			var s := float(t["target_h"]) / maxf(box.size.y, 0.1)
			_mount_normalized_unit(inst, box, s, t["pos"], float(t["yaw"]), false)

	var small_props := [
		{"key": "rock", "pos": Vector3(-10.8, 0.0, 3.2), "yaw": 25.0, "max_dim": 1.35},
		{"key": "rock", "pos": Vector3(10.8, 0.0, 3.0), "yaw": -40.0, "max_dim": 1.35},
		{"key": "bush", "pos": Vector3(-9.2, 0.0, 1.6), "yaw": 10.0, "max_dim": 1.15},
		{"key": "bush", "pos": Vector3(9.2, 0.0, 1.8), "yaw": -15.0, "max_dim": 1.15},
		{"key": "flower", "pos": Vector3(-6.4, 0.0, 4.0), "yaw": 0.0, "max_dim": 0.55},
		{"key": "flower", "pos": Vector3(6.4, 0.0, 4.0), "yaw": 30.0, "max_dim": 0.55},
		{"key": "grass", "pos": Vector3(-7.6, 0.0, 3.8), "yaw": 12.0, "max_dim": 0.55},
		{"key": "grass", "pos": Vector3(7.6, 0.0, 3.7), "yaw": -20.0, "max_dim": 0.55},
	]
	for p in small_props:
		var path := String(nature.get(p["key"], ""))
		if path.is_empty():
			continue
		var inst := _instantiate_glb(path)
		if inst != null:
			var box := compute_hierarchy_aabb(inst)
			var max_axis := maxf(box.size.x, maxf(box.size.y, box.size.z))
			var s := float(p["max_dim"]) / maxf(max_axis, 0.05)
			_mount_normalized_unit(inst, box, s, p["pos"], float(p["yaw"]), false)


func _place_dungeon_accents(dungeon: Dictionary) -> void:
	if dungeon.is_empty():
		return
	var arch_path := String(dungeon.get("arch", ""))
	if not arch_path.is_empty():
		var arch_inst := _instantiate_glb(arch_path)
		if arch_inst != null:
			var box := compute_hierarchy_aabb(arch_inst)
			var max_axis := maxf(box.size.x, maxf(box.size.y, box.size.z))
			var s := TARGET_ARCH_MAX_DIM / maxf(max_axis, 0.1)
			_mount_normalized_unit(arch_inst, box, s, Vector3(-11.4, 0.0, -1.2), 52.0, false)

	var chest_path := String(dungeon.get("chest", ""))
	if not chest_path.is_empty():
		var chest_inst := _instantiate_glb(chest_path)
		if chest_inst != null:
			var box := compute_hierarchy_aabb(chest_inst)
			var s := TARGET_CHEST_HEIGHT / maxf(box.size.y, 0.05)
			_mount_normalized_unit(chest_inst, box, s, Vector3(6.8, 0.0, 0.6), -25.0, false)

	var prop_path := String(dungeon.get("prop", ""))
	if not prop_path.is_empty():
		var prop_inst := _instantiate_glb(prop_path)
		if prop_inst != null:
			var box := compute_hierarchy_aabb(prop_inst)
			var target_h := 1.00 if box.size.y < 1.5 else 2.20
			var s := target_h / maxf(box.size.y, 0.05)
			_mount_normalized_unit(prop_inst, box, s, Vector3(8.2, 0.0, -0.4), -15.0, false)


func _instantiate_glb(res_path: String) -> Node3D:
	if not ResourceLoader.exists(res_path):
		push_warning("[PACK-COMPARE] Missing asset: " + res_path)
		return null
	var res := ResourceLoader.load(res_path)
	if res is PackedScene:
		var inst := (res as PackedScene).instantiate()
		if inst is Node3D:
			return inst as Node3D
	push_warning("[PACK-COMPARE] Failed to instantiate PackedScene: " + res_path)
	return null


func _mount_normalized_unit(inst: Node3D, raw_aabb: AABB, scale_factor: float, world_pos: Vector3, yaw_deg: float, try_idle: bool) -> String:
	var slot := Node3D.new()
	slot.position = world_pos
	slot.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	_pack_root.add_child(slot)

	var holder := Node3D.new()
	holder.scale = Vector3.ONE * scale_factor
	var cx := raw_aabb.position.x + raw_aabb.size.x * 0.5
	var cz := raw_aabb.position.z + raw_aabb.size.z * 0.5
	var min_y := raw_aabb.position.y
	holder.position = Vector3(-cx * scale_factor, -min_y * scale_factor, -cz * scale_factor)
	slot.add_child(holder)
	holder.add_child(inst)

	if try_idle:
		return _play_best_idle_animation(inst)
	return ""


func _play_best_idle_animation(root: Node) -> String:
	var players: Array[AnimationPlayer] = []
	_collect_anim_players(root, players)
	if players.is_empty():
		return ""

	for ap in players:
		var clips := ap.get_animation_list()
		if clips.is_empty():
			continue
		var chosen := _pick_idle_clip(clips)
		if chosen.is_empty():
			continue
		var anim := ap.get_animation(chosen)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
		ap.play(chosen)
		ap.seek(0.35, true)
		return String(chosen)
	return ""


static func _pick_idle_clip(clips: PackedStringArray) -> StringName:
	var exact_candidates := ["Idle", "idle", "Idle_Loop", "Idle_A", "Standing_Idle", "General/Idle"]
	for cand in exact_candidates:
		for c in clips:
			if String(c) == cand:
				return StringName(c)
	for c in clips:
		var lower := String(c).to_lower()
		if "idle" in lower and not ("sit" in lower or "lie" in lower or "chair" in lower or "floor" in lower or "sleep" in lower or "torch" in lower):
			return StringName(c)
	for c in clips:
		if "idle" in String(c).to_lower():
			return StringName(c)
	return StringName()


static func _collect_anim_players(node: Node, out: Array[AnimationPlayer]) -> void:
	if node is AnimationPlayer:
		out.append(node as AnimationPlayer)
	for child in node.get_children():
		_collect_anim_players(child, out)


## Computes exact local AABB in root's coordinate frame across all MeshInstance3D descendants
static func compute_hierarchy_aabb(root: Node3D) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	if meshes.is_empty():
		return AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.8, 1.0, 0.8))

	var has_bounds := false
	var min_pt := Vector3.ZERO
	var max_pt := Vector3.ZERO

	for mi in meshes:
		var local_box := mi.get_aabb()
		if local_box.size.length_squared() <= 0.000001:
			continue
		var rel_xf := _get_relative_transform(root, mi)
		for corner_idx in range(8):
			var c := local_box.get_endpoint(corner_idx)
			var p := rel_xf * c
			if not has_bounds:
				min_pt = p
				max_pt = p
				has_bounds = true
			else:
				min_pt = min_pt.min(p)
				max_pt = max_pt.max(p)

	if not has_bounds:
		return AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.8, 1.0, 0.8))
	return AABB(min_pt, max_pt - min_pt)


static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)


static func _get_relative_transform(ancestor: Node3D, descendant: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = descendant
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
