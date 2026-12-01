extends Node3D
class_name TownController

# Round 3 Semi-Fixed Follow Camera (8.0m distance, yaw locked 0) + Smooth Dialogue Push-in
const CAM_PITCH_DEG := -28.0
const CAM_FOV := 40.0
const CAM_DISTANCE := 8.0
const CAM_LERP_SPEED := 8.0
const DIALOGUE_CAM_FOV := 34.0
const DIALOGUE_CAM_FWD := 1.58
const DIALOGUE_CAM_SIDE := 1.82
const DIALOGUE_CAM_HEIGHT := 1.35
const DIALOGUE_LOOK_HEIGHT := 1.02

# 6 Buildings rebuilt with KayKit (Medieval Hexagon / Medieval Builder) + Tiny Treats (Homely House / Bakery)
# Note: KayKit & Tiny Treats exterior buildings face +Z by default, so yaw_deg orients +Z toward plaza center.
const BUILDINGS := [
	{
		"id": "inn",
		"label": "晨风旅店酒馆",
		"path": "res://assets/kaykit_library/hexagon_buildings/building_tavern_red.glb",
		"pos": Vector3(-17.5, 0.0, 10.5),
		"yaw_deg": 122.0,
		"scale": 4.4,
		"pad_radius": 7.6,
		"col_size": Vector3(6.0, 6.2, 5.8)
	},
	{
		"id": "blacksmith",
		"label": "铁匠工坊",
		"path": "res://assets/kaykit_library/hexagon_buildings/building_blacksmith_blue.glb",
		"pos": Vector3(-15.8, 0.0, -14.0),
		"yaw_deg": 48.0,
		"scale": 4.5,
		"pad_radius": 7.2,
		"col_size": Vector3(6.0, 4.6, 5.6)
	},
	{
		"id": "cottage",
		"label": "山墙民居小屋",
		"path": "res://assets/kaykit_library/hexagon_buildings/building_home_B_red.glb",
		"pos": Vector3(-25.5, 0.0, -1.5),
		"yaw_deg": 86.0,
		"scale": 4.3,
		"pad_radius": 6.8,
		"col_size": Vector3(4.2, 5.5, 4.8)
	},
	{
		"id": "bakery",
		"label": "面包杂货铺",
		"path": "res://assets/kaykit_library/hexagon_buildings/building_market_yellow.glb",
		"pos": Vector3(16.0, 0.0, 8.8),
		"yaw_deg": -118.0,
		"scale": 4.2,
		"pad_radius": 7.6,
		"col_size": Vector3(7.2, 4.4, 5.6)
	},
	{
		"id": "mayor_house",
		"label": "镇长石木官邸",
		"path": "res://assets/kaykit_library/tinytreats_props/homely_house.glb",
		"pos": Vector3(15.6, 0.6, -20.2),
		"yaw_deg": -28.0,
		"scale": 1.08,
		"pad_radius": 7.5,
		"col_size": Vector3(6.4, 7.0, 6.8)
	},
	{
		"id": "windmill",
		"label": "小风车磨坊",
		"path": "res://assets/kaykit_library/hexagon_buildings/building_windmill_red.glb",
		"pos": Vector3(24.5, 0.6, -14.5),
		"yaw_deg": -42.0,
		"scale": 5.3,
		"pad_radius": 6.2,
		"col_size": Vector3(5.6, 7.8, 4.4)
	}
]

const NPC_DEFS := [
	{
		"id": "morris",
		"name": "镇长莫里斯",
		"title": "晨风镇镇长",
		"model": "res://assets/chars_v3/v3_morris_ai.glb",
		"fallback_model": "res://assets/models/chars/npc_morris.glb",
		"pos": Vector3(2.8, 0.0, 6.6),
		"yaw_deg": 160.0,
		"expressions": [1, 0, 2, 1],
		"lines": [
			"欢迎回到晨风镇，艾伦！最近北门外聚集了不少魔物，镇里的商队都暂时停下来了。",
			"你看广场周围——西南边是老酒馆，东北石阶高台上的镇长官邸与风车磨坊今天也在迎风运转呢。",
			"你的同伴莉娜和巴隆已经在北门外先一步侦察了，出发前可以去东南角的面包杂货铺找米娅问问补给。",
			"沿着中央喷泉往北直走穿过石城门就能迎战魔物，祝你们凯旋！"
		]
	},
	{
		"id": "mia",
		"name": "少女米娅",
		"title": "面包杂货铺",
		"model": "res://assets/chars_v3/v3_mia_ai.glb",
		"fallback_model": "res://assets/models/chars/npc_mia.glb",
		"pos": Vector3(12.0, 0.0, 12.8),
		"yaw_deg": 135.0,
		"expressions": [1, 0, 2, 3],
		"lines": [
			"早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
			"我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
			"还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
			"巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！"
		]
	}
]

var player: TownPlayer = null
var follow_cam: Camera3D = null
var demo_camera_override: bool = false

var _buildings_root: Node3D = null
var _props_root: Node3D = null
var _npcs_root: Node3D = null
var _windmill_blades: Node3D = null
var _npc_records: Array[Dictionary] = []
var _grass_mgr: GrassFieldManager = null
var _building_pads: Array[Dictionary] = []
var _grass_exclusions: Array[Dictionary] = []

const DIALOGUE_MIN_DIST := 1.22
const DIALOGUE_SAFE_DIST := 1.38

var _dialogue_active: bool = false
var _dialogue_starting: bool = false
var _dialogue_session_id: int = 0
var _npc_turn_tween: Tween = null
var _active_npc: Dictionary = {}
var _dialogue_idx: int = 0
var _nearby_npc: Dictionary = {}
var _exit_triggered: bool = false

# UI nodes
var _hud_layer: CanvasLayer = null
var _top_panel: PanelContainer = null
var _top_vbox: VBoxContainer = null
var _title_lbl: Label = null
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null
var _dialogue_panel: PanelContainer = null
var _d_vbox: VBoxContainer = null
var _speaker_label: Label = null
var _dialogue_text: Label = null
var _dialogue_hint: Label = null
var _status_label: Label = null


func _ready() -> void:
	SceneEnvironmentHelper.configure_lighting_and_sky(self, false)
	_prepare_pads_and_exclusions()
	_spawn_player()
	_setup_camera()
	_build_terrain_and_terrace()
	_build_perimeter_and_exit()
	_mount_buildings()
	_mount_props_and_trees()
	_mount_npcs()
	_build_grass_sea()
	_build_hud()
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))
	_snap_actors_to_ground()
	_check_capture_after_cmdline()


func _check_capture_after_cmdline() -> void:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	if "--capture-after" in all_args:
		if DisplayServer.window_get_size() != Vector2i(1920, 1080):
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_position(Vector2i(0, 0))
			DisplayServer.window_set_size(Vector2i(1920, 1080))
		if get_tree().root.find_child("AutoDemoRunner", true, false) == null:
			var runner := AutoDemoRunner.new()
			runner.name = "AutoDemoRunner"
			GameState.add_child(runner)
			runner.start()


func _prepare_pads_and_exclusions() -> void:
	_building_pads.clear()
	_grass_exclusions.clear()
	for bdef in BUILDINGS:
		var bp: Vector3 = bdef["pos"]
		var pr: float = float(bdef.get("pad_radius", 7.0))
		_building_pads.append({"pos": bp, "pad_radius": pr})
		var ex_r := maxf(float(bdef["col_size"].x), float(bdef["col_size"].z)) * 0.68
		_grass_exclusions.append({"pos2": Vector2(bp.x, bp.z), "radius": ex_r})
	# Fountain & NPCs & Bakery plaza props exclusions
	_grass_exclusions.append({"pos2": Vector2(0.0, 0.0), "radius": 4.2})
	_grass_exclusions.append({"pos2": Vector2(12.0, 12.8), "radius": 2.2})
	_grass_exclusions.append({"pos2": Vector2(14.5, 11.2), "radius": 2.8})


func get_terrain_height(x: float, z: float) -> float:
	return TerrainBuilder.get_height_at(x, z, 0, _building_pads)


func _build_terrain_and_terrace() -> void:
	var t_res := TerrainBuilder.build_terrain(self, 0, follow_cam, _building_pads)
	set_meta("terrain_data", t_res)

	# Fallback physics plane if Terrain3D unavailable (never active when Terrain3D v1.1.0 is loaded)
	if not bool(t_res.get("using_terrain3d", false)):
		var ground_body := StaticBody3D.new()
		ground_body.name = "FallbackGroundBody"
		add_child(ground_body)
		var ground_col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(220.0, 1.0, 220.0)
		ground_col.shape = box
		ground_col.position = Vector3(0.0, -0.5, 0.0)
		ground_body.add_child(ground_col)

	# Northeast +0.6m Stone Terrace Platform (X: +9.8..+31.8 -> center 20.8, Z: -29.0..-7.0 -> center -18.0)
	var terrace_body := StaticBody3D.new()
	terrace_body.name = "NortheastTerrace"
	add_child(terrace_body)

	var t_col := CollisionShape3D.new()
	var t_box := BoxShape3D.new()
	t_box.size = Vector3(22.0, 0.6, 22.0)
	t_col.shape = t_box
	t_col.position = Vector3(20.8, 0.3, -18.0)
	terrace_body.add_child(t_col)

	var brick_tex := SceneEnvironmentHelper.create_sandstone_brick_texture()
	var t_mesh := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(22.0, 0.6, 22.0)
	t_mesh.mesh = tm
	t_mesh.position = Vector3(20.8, 0.3, -18.0)
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_texture = brick_tex
	t_mat.uv1_scale = Vector3(6.0, 0.5, 6.0)
	t_mat.roughness = 0.92
	t_mesh.set_surface_override_material(0, t_mat)
	terrace_body.add_child(t_mesh)
	MaterialStylizer.stylize_node(t_mesh, "prop", true)

	# Terrace top cobble deck
	var deck_mi := MeshInstance3D.new()
	var deck_bm := BoxMesh.new()
	deck_bm.size = Vector3(21.4, 0.04, 21.4)
	deck_mi.mesh = deck_bm
	deck_mi.position = Vector3(20.8, 0.605, -18.0)
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_texture = t_res["textures"]["stone"]
	d_mat.uv1_scale = Vector3(6.0, 6.0, 1.0)
	d_mat.roughness = 0.92
	deck_mi.set_surface_override_material(0, d_mat)
	terrace_body.add_child(deck_mi)
	MaterialStylizer.stylize_node(deck_mi, "ground", false)

	# Walkable stone stairs & ramp onto Northeast Terrace (X=13.5, Z=-6.5)
	for s in range(4):
		var step_h := 0.15 * float(s + 1)
		var step_z := -6.3 - float(s) * 0.45
		var s_col := CollisionShape3D.new()
		var s_box := BoxShape3D.new()
		s_box.size = Vector3(4.4, step_h, 0.55)
		s_col.shape = s_box
		s_col.position = Vector3(13.5, step_h * 0.5, step_z)
		terrace_body.add_child(s_col)

		var step_vis := MeshInstance3D.new()
		var step_bm := BoxMesh.new()
		step_bm.size = Vector3(4.2, step_h, 0.50)
		step_vis.mesh = step_bm
		step_vis.position = Vector3(13.5, step_h * 0.5, step_z)
		var st_m := StandardMaterial3D.new()
		st_m.albedo_color = Color("#C2B5A3")
		st_m.roughness = 0.92
		step_vis.set_surface_override_material(0, st_m)
		terrace_body.add_child(step_vis)
		MaterialStylizer.stylize_node(step_vis, "prop", true)


func _build_perimeter_and_exit() -> void:
	var bounds_body := StaticBody3D.new()
	bounds_body.name = "TownBounds"
	add_child(bounds_body)

	var wall_defs := [
		{"pos": Vector3(-42.5, 1.5, 0.0), "size": Vector3(1.0, 4.0, 80.0)},
		{"pos": Vector3(42.5, 1.5, 0.0), "size": Vector3(1.0, 4.0, 80.0)},
		{"pos": Vector3(0.0, 1.5, 39.5), "size": Vector3(86.0, 4.0, 1.0)},
		{"pos": Vector3(-22.5, 1.5, -34.2), "size": Vector3(40.6, 4.0, 1.4)},
		{"pos": Vector3(22.5, 1.5, -34.2), "size": Vector3(40.6, 4.0, 1.4)},
		{"pos": Vector3(0.0, 1.5, -38.5), "size": Vector3(10.0, 4.0, 1.0)}
	]
	for wd in wall_defs:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = wd["size"]
		cs.shape = bs
		cs.position = wd["pos"]
		bounds_body.add_child(cs)

	# North Stone Gate Archway using KayKit Medieval Builder open stone gateway + Dungeon flanking walls/pillars/banners
	var gate_path := "res://assets/kaykit_library/medieval_builder/mod_stone_wall_door.glb"
	if ResourceLoader.exists(gate_path):
		_mount_single_prop(gate_path, Vector3(0.0, 0.0, -33.5), 0.0, Vector3(1.38, 1.25, 1.25), false, 0.0, "building")
		for x_off in [-3.1, 3.1]:
			var p_col := CollisionShape3D.new()
			var p_box := BoxShape3D.new()
			p_box.size = Vector3(1.5, 4.6, 2.0)
			p_col.shape = p_box
			p_col.position = Vector3(x_off, 2.3, -33.5)
			bounds_body.add_child(p_col)

	# Flanking Dungeon Stone Walls + Pillars + Lit Torches + Banners + Gold Chest
	var wall_mod := "res://assets/kaykit_library/dungeon/wall.glb"
	if ResourceLoader.exists(wall_mod):
		for wx in [-6.0, -10.0, -14.0, -18.0, -22.0, -26.0, 6.0, 10.0, 14.0, 18.0, 22.0, 26.0]:
			var wy := get_terrain_height(wx, -33.8)
			_mount_single_prop(wall_mod, Vector3(wx, wy, -33.8), 0.0, Vector3(1.0, 0.72, 1.0), false, 0.0, "building")

	_mount_single_prop("res://assets/kaykit_library/dungeon/pillar_decorated.glb", Vector3(-3.8, 0.0, -32.6), 0.0, Vector3(0.95, 1.05, 0.95), true, 0.85, "building")
	_mount_single_prop("res://assets/kaykit_library/dungeon/pillar_decorated.glb", Vector3(3.8, 0.0, -32.6), 0.0, Vector3(0.95, 1.05, 0.95), true, 0.85, "building")
	_mount_single_prop("res://assets/kaykit_library/dungeon/torch_lit.glb", Vector3(-3.1, 0.0, -31.8), 0.0, Vector3(1.15, 1.15, 1.15), false, 0.0, "prop")
	_mount_single_prop("res://assets/kaykit_library/dungeon/torch_lit.glb", Vector3(3.1, 0.0, -31.8), 0.0, Vector3(1.15, 1.15, 1.15), false, 0.0, "prop")
	_mount_single_prop("res://assets/kaykit_library/dungeon/banner_blue.glb", Vector3(-5.2, 0.0, -33.1), 0.0, Vector3(0.9, 0.9, 0.9), false, 0.0, "prop")
	_mount_single_prop("res://assets/kaykit_library/dungeon/banner_red.glb", Vector3(5.2, 0.0, -33.1), 0.0, Vector3(0.9, 0.9, 0.9), false, 0.0, "prop")
	_mount_single_prop("res://assets/kaykit_library/dungeon/chest_gold.glb", Vector3(5.6, 0.0, -31.2), -35.0, Vector3(0.85, 0.85, 0.85), true, 0.75, "prop")
	_mount_single_prop("res://assets/kaykit_library/dungeon/barrier.glb", Vector3(-7.4, 0.0, -31.4), 15.0, Vector3(0.9, 0.9, 0.9), true, 0.9, "prop")

	# North Exit Area3D trigger
	var exit_area := Area3D.new()
	exit_area.name = "NorthExitTrigger"
	exit_area.position = Vector3(0.0, 1.2, -33.8)
	var ex_col := CollisionShape3D.new()
	var ex_box := BoxShape3D.new()
	ex_box.size = Vector3(3.8, 2.4, 2.2)
	ex_col.shape = ex_box
	exit_area.add_child(ex_col)
	exit_area.body_entered.connect(_on_north_exit_entered)
	add_child(exit_area)


func _mount_buildings() -> void:
	_buildings_root = get_node_or_null("BuildingsRoot") as Node3D
	if _buildings_root == null:
		_buildings_root = Node3D.new()
		_buildings_root.name = "BuildingsRoot"
		add_child(_buildings_root)

	var col_body := StaticBody3D.new()
	col_body.name = "BuildingColliders"
	_buildings_root.add_child(col_body)

	for bdef in BUILDINGS:
		var b_path: String = bdef["path"]
		var b_pos: Vector3 = bdef["pos"]
		var b_yaw: float = bdef["yaw_deg"]
		var b_scale: float = float(bdef.get("scale", 1.0))
		var b_col_size: Vector3 = bdef["col_size"]

		if ResourceLoader.exists(b_path):
			var packed := ResourceLoader.load(b_path) as PackedScene
			if packed != null:
				var inst := packed.instantiate() as Node3D
				inst.name = "Building_" + bdef["id"]
				inst.position = b_pos
				inst.rotation_degrees.y = b_yaw
				inst.scale = Vector3.ONE * b_scale
				_buildings_root.add_child(inst)
				var tone := "tinytreats" if "tinytreats" in b_path else "default"
				MaterialStylizer.stylize_node(inst, "building", true, tone)

				if bdef["id"] == "windmill":
					_windmill_blades = _find_node_recursive(inst, "WindmillBlades")

				var aabb := _compute_mesh_aabb(inst)
				if aabb.size.x > 0.5 and aabb.size.z > 0.5:
					# Ground bottom strictly to b_pos.y
					inst.position.y = b_pos.y - aabb.position.y * b_scale
					b_col_size = Vector3(aabb.size.x * b_scale * 0.86, maxf(aabb.size.y * b_scale, 3.0), aabb.size.z * b_scale * 0.86)
		else:
			push_warning("[TownController] Missing building .glb: " + b_path)

		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b_col_size
		cs.shape = bs
		cs.position = b_pos + Vector3(0.0, b_col_size.y * 0.5, 0.0)
		cs.rotation_degrees.y = b_yaw
		col_body.add_child(cs)


func _mount_props_and_trees() -> void:
	_props_root = get_node_or_null("PropsRoot") as Node3D
	if _props_root == null:
		_props_root = Node3D.new()
		_props_root.name = "PropsRoot"
		add_child(_props_root)

	# 1. Central Plaza Fountain (Tiny Treats park_fountain scaled 1.3x -> 5.2m) + Aqua Water Disc
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/park_fountain.glb", Vector3(0.0, 0.0, 0.0), 0.0, Vector3.ONE * 1.3, true, 2.6, "prop", "tinytreats")
	var water_disc := MeshInstance3D.new()
	water_disc.name = "FountainWaterSurface"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.68
	cyl.bottom_radius = 1.68
	cyl.height = 0.06
	water_disc.mesh = cyl
	water_disc.position = Vector3(0.0, 0.56, 0.0)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.357, 0.753, 0.745, 0.86)
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_disc.material_override = wmat
	_props_root.add_child(water_disc)

	# 2. 4 Park Benches + Flower clusters + Potted Plants around Central Plaza
	var bench_angles := [45.0, 135.0, 225.0, 315.0]
	for ang_deg in bench_angles:
		var rad := deg_to_rad(ang_deg)
		var b_pos := Vector3(cos(rad) * 5.4, 0.0, sin(rad) * 5.4)
		var face_yaw := rad_to_deg(atan2(-b_pos.x, -b_pos.z))
		_mount_single_prop("res://assets/kaykit_library/tinytreats_props/park_bench.glb", b_pos, face_yaw, Vector3.ONE * 0.88, true, 0.9, "prop", "tinytreats")

	for x_side in [-9.6, 9.6]:
		_mount_single_prop("res://assets/kaykit_library/tinytreats_props/park_hedge_straight_long.glb", Vector3(x_side, 0.0, 0.0), 90.0, Vector3.ONE * 0.78, true, 1.1, "prop", "tinytreats")
		_mount_single_prop("res://assets/kaykit_library/tinytreats_props/park_flower_A.glb", Vector3(x_side - 0.8, 0.0, 2.2), 15.0, Vector3.ONE * 1.4, false, 0.0, "prop", "tinytreats")
		_mount_single_prop("res://assets/kaykit_library/tinytreats_props/park_flower_B.glb", Vector3(x_side + 0.8, 0.0, -2.2), -25.0, Vector3.ONE * 1.4, false, 0.0, "prop", "tinytreats")

	# 3. Park Street Lanterns along South Ave, Plaza corners & North Ave
	var lamp_positions := [
		Vector3(-4.2, 0.0, 28.0), Vector3(4.2, 0.0, 28.0),
		Vector3(-4.2, 0.0, 17.5), Vector3(4.2, 0.0, 17.5),
		Vector3(-8.5, 0.0, 8.0), Vector3(8.5, 0.0, 8.0),
		Vector3(-8.5, 0.0, -8.0), Vector3(8.5, 0.0, -8.0),
		Vector3(-4.2, 0.0, -21.0), Vector3(4.2, 0.0, -21.0)
	]
	for lp in lamp_positions:
		var yaw := 90.0 if lp.x < 0.0 else -90.0
		_mount_single_prop("res://assets/kaykit_library/tinytreats_props/park_street_lantern.glb", lp, yaw, Vector3.ONE * 0.78, true, 0.35, "prop", "tinytreats")

	# 4. Bakery & Market Stall Props near Mia (SE) + Inn Picnic Tables (SW) + Blacksmith Forge Props (NW) + Mayor Terrace Props (NE)
	# SE Bakery Corner (Tiny Treats cozy bakery stands, tables & baskets)
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/bakery_display_case_long.glb", Vector3(13.6, 0.0, 11.4), -120.0, Vector3.ONE * 0.88, true, 0.85, "prop", "tinytreats")
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/bakery_pastry_stand_A_decorated.glb", Vector3(11.4, 0.0, 10.6), -110.0, Vector3.ONE * 1.15, true, 0.45, "prop", "tinytreats")
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/bakery_pastry_stand_B_decorated.glb", Vector3(15.2, 0.0, 12.6), -125.0, Vector3.ONE * 1.15, true, 0.45, "prop", "tinytreats")
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/bakery_basket_A.glb", Vector3(13.8, 0.0, 13.4), 25.0, Vector3.ONE * 1.1, false, 0.0, "prop", "tinytreats")
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/playground_picnic_table.glb", Vector3(10.5, 0.0, 15.8), 35.0, Vector3.ONE * 0.88, true, 0.95, "prop", "tinytreats")

	# SW Inn Outdoor Seating & Barrels
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/playground_picnic_table.glb", Vector3(-13.2, 0.0, 13.8), -30.0, Vector3.ONE * 0.88, true, 0.95, "prop", "tinytreats")
	_mount_single_prop("res://assets/kaykit_library/medieval_builder/mod_barrel.glb", Vector3(-14.2, 0.0, 8.2), 18.0, Vector3.ONE * 0.9, true, 0.48, "prop")
	_mount_single_prop("res://assets/kaykit_library/medieval_builder/mod_crate.glb", Vector3(-13.5, 0.0, 16.4), 20.0, Vector3.ONE * 0.72, true, 0.7, "prop")

	# NW Blacksmith Anvil, Weapon Rack, Cart & Barrels
	_mount_single_prop("res://assets/kaykit_library/weapons_tools/tool_anvil.glb", Vector3(-12.6, 0.0, -10.8), 40.0, Vector3.ONE * 1.25, true, 0.55, "prop")
	_mount_single_prop("res://assets/kaykit_library/medieval_builder/mod_weaponrack.glb", Vector3(-18.2, 0.0, -10.2), 35.0, Vector3.ONE * 0.72, true, 0.65, "prop")
	_mount_single_prop("res://assets/kaykit_library/medieval_builder/mod_cart.glb", Vector3(-19.5, 0.0, -16.2), -25.0, Vector3.ONE * 0.9, true, 0.95, "prop")

	# NE Mayor Terrace Potted Plants, Fence & Benches
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/plant_monstera_plant_large_potted.glb", Vector3(11.8, 0.6, -15.6), 0.0, Vector3.ONE * 0.42, true, 0.45, "prop", "tinytreats")
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/plant_pothos_plant_large_potted.glb", Vector3(19.6, 0.6, -15.6), 45.0, Vector3.ONE * 0.42, true, 0.45, "prop", "tinytreats")
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/homely_fence_straight_long.glb", Vector3(24.0, 0.6, -7.4), 0.0, Vector3.ONE * 1.1, true, 1.0, "prop", "tinytreats")
	_mount_single_prop("res://assets/kaykit_library/tinytreats_props/homely_fence_straight_long.glb", Vector3(27.0, 0.6, -7.4), 0.0, Vector3.ONE * 1.1, true, 1.0, "prop", "tinytreats")
	_mount_single_prop("res://assets/kaykit_library/medieval_builder/mod_barrel.glb", Vector3(23.5, 0.6, -20.5), 12.0, Vector3.ONE * 0.95, true, 0.5, "prop")

	# Decorative Wooden Fences framing avenues
	var fence_spots := [
		{"pos": Vector3(-8.2, 0.0, 12.2), "yaw": 0.0},
		{"pos": Vector3(8.2, 0.0, 12.2), "yaw": 0.0},
		{"pos": Vector3(-9.2, 0.0, -12.0), "yaw": 0.0},
		{"pos": Vector3(9.2, 0.0, -12.0), "yaw": 0.0},
	]
	for fs in fence_spots:
		var fp: Vector3 = fs["pos"]
		fp.y = get_terrain_height(fp.x, fp.z)
		_mount_single_prop("res://assets/kaykit_library/tinytreats_props/homely_fence_straight_long.glb", fp, fs["yaw"], Vector3.ONE * 1.1, true, 1.0, "prop", "tinytreats")

	# 5. KayKit Forest Nature Trees, Bushes, Rocks & Flowers grounded accurately on Terrain3D slopes!
	var tree_spots := [
		# South entrance tree boulevard (note: (-7.5, 17.5) grass close-up remains unobstructed!)
		{"path": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": -6.0, "z": 32.0, "scale": 1.05, "col": true},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "x": 6.0, "z": 32.0, "scale": 1.12, "col": true},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": -6.2, "z": 24.5, "scale": 1.02, "col": true},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": 6.2, "z": 24.5, "scale": 1.05, "col": true},
		{"path": "res://assets/kaykit_library/tinytreats_props/park_tree_large.glb", "x": 6.0, "z": 17.0, "scale": 0.95, "col": true},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "x": -11.5, "z": 19.5, "scale": 1.0, "col": true},
		# Inner lane accents
		{"path": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": -11.0, "z": -25.0, "scale": 1.1, "col": true},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_4_A_Color1.glb", "x": 8.0, "z": -27.0, "scale": 1.0, "col": true},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": -28.0, "z": 22.0, "scale": 1.18, "col": true},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": 28.0, "z": 22.0, "scale": 1.15, "col": true},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": 33.5, "z": 3.0, "scale": 1.2, "col": true},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "x": -34.0, "z": -14.0, "scale": 1.2, "col": true},
		# Rolling perimeter groves resting cleanly on Terrain3D hills
		{"path": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": -44.0, "z": -30.0, "scale": 1.35, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_4_A_Color1.glb", "x": -45.0, "z": -12.0, "scale": 1.3, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": -44.0, "z": 8.0, "scale": 1.4, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "x": -43.0, "z": 28.0, "scale": 1.3, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": 44.0, "z": -28.0, "scale": 1.35, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_4_A_Color1.glb", "x": 45.0, "z": -8.0, "scale": 1.3, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": 44.0, "z": 12.0, "scale": 1.4, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "x": 43.0, "z": 30.0, "scale": 1.3, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": -22.0, "z": -42.0, "scale": 1.35, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": 22.0, "z": -42.0, "scale": 1.35, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_4_A_Color1.glb", "x": -34.0, "z": -48.0, "scale": 1.45, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": 34.0, "z": -48.0, "scale": 1.45, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": -24.0, "z": 41.0, "scale": 1.3, "col": false},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "x": 24.0, "z": 41.0, "scale": 1.3, "col": false}
	]
	for i in range(tree_spots.size()):
		var ts: Dictionary = tree_spots[i]
		var tx: float = ts["x"]
		var tz: float = ts["z"]
		var ty := get_terrain_height(tx, tz)
		var sc: float = ts["scale"]
		var tone := "tinytreats" if "tinytreats" in ts["path"] else "default"
		_mount_single_prop(ts["path"], Vector3(tx, ty - 0.08, tz), float((i * 47) % 360), Vector3.ONE * sc, ts["col"], 0.65 * sc, "prop", tone)
		_grass_exclusions.append({"pos2": Vector2(tx, tz), "radius": 0.95})

	# Rocks, Bushes & Wildflowers scattered naturally on grass lawns
	var nature_accents := [
		{"p": "res://assets/kaykit_library/forest_nature/Rock_3_A_Color1.glb", "x": -11.5, "z": 22.0, "s": 1.3},
		{"p": "res://assets/kaykit_library/forest_nature/Rock_1_A_Color1.glb", "x": 11.2, "z": 23.0, "s": 1.5},
		{"p": "res://assets/kaykit_library/forest_nature/Rock_3_A_Color1.glb", "x": -24.5, "z": -22.0, "s": 1.6},
		{"p": "res://assets/kaykit_library/forest_nature/Rock_1_A_Color1.glb", "x": 31.0, "z": -26.0, "s": 1.4},
		{"p": "res://assets/kaykit_library/forest_nature/Bush_3_A_Color1.glb", "x": -9.8, "z": 16.0, "s": 1.05},
		{"p": "res://assets/kaykit_library/forest_nature/Bush_3_A_Color1.glb", "x": 8.5, "z": 21.0, "s": 1.15},
		{"p": "res://assets/kaykit_library/forest_nature/Bush_3_A_Color1.glb", "x": -10.2, "z": -19.0, "s": 1.2},
		{"p": "res://assets/kaykit_library/forest_nature/flax_flower_A.glb", "x": -5.6, "z": 19.2, "s": 0.85},
		{"p": "res://assets/kaykit_library/forest_nature/flax_flower_B.glb", "x": -9.4, "z": 18.8, "s": 0.85},
		{"p": "res://assets/kaykit_library/tinytreats_props/park_flower_A.glb", "x": -6.2, "z": 16.1, "s": 1.45},
		{"p": "res://assets/kaykit_library/tinytreats_props/park_flower_B.glb", "x": -8.8, "z": 16.4, "s": 1.45},
	]
	for idx in range(nature_accents.size()):
		var na: Dictionary = nature_accents[idx]
		var nx: float = na["x"]
		var nz: float = na["z"]
		var ny := get_terrain_height(nx, nz)
		var ns: float = na["s"]
		_mount_single_prop(na["p"], Vector3(nx, ny - 0.03, nz), float((idx * 67) % 360), Vector3.ONE * ns, false, 0.0, "prop")


func _mount_single_prop(path: String, pos: Vector3, yaw_deg: float, scl: Vector3, add_collider: bool, col_radius: float = 0.8, preset: String = "prop", tone: String = "default") -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = scl
	if _props_root != null:
		_props_root.add_child(inst)
	else:
		add_child(inst)
	MaterialStylizer.stylize_node(inst, preset, true, tone)

	if add_collider and col_radius > 0.05:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = col_radius
		cyl.height = 2.4
		cs.shape = cyl
		cs.position = Vector3(0.0, 1.2, 0.0)
		sb.add_child(cs)
		inst.add_child(sb)
	return inst


func _mount_npcs() -> void:
	_npcs_root = get_node_or_null("NPCsRoot") as Node3D
	if _npcs_root == null:
		_npcs_root = Node3D.new()
		_npcs_root.name = "NPCsRoot"
		add_child(_npcs_root)

	_npc_records.clear()
	for ndef in NPC_DEFS:
		var npc_node := Node3D.new()
		npc_node.name = "NPC_" + ndef["id"]
		var np: Vector3 = ndef["pos"]
		np.y = get_terrain_height(np.x, np.z)
		npc_node.position = np
		npc_node.rotation_degrees.y = ndef["yaw_deg"]
		_npcs_root.add_child(npc_node)

		var ap: AnimationPlayer = null
		var model_path: String = ndef["model"]
		var using_v3_ai := ResourceLoader.exists(model_path)
		if not using_v3_ai:
			model_path = ndef.get("fallback_model", "")
		if not model_path.is_empty() and ResourceLoader.exists(model_path):
			var packed := ResourceLoader.load(model_path) as PackedScene
			if packed != null:
				var inst := packed.instantiate() as Node3D
				var pivot := Node3D.new()
				pivot.name = "ModelPivot"
				# AI Rig_Medium NPCs face +Z; flip 180 inside pivot so NPC node -Z matches dialogue look yaw
				if using_v3_ai:
					pivot.rotation_degrees.y = 180.0
				pivot.add_child(inst)
				npc_node.add_child(pivot)

				var aabb := _compute_mesh_aabb(inst)
				if aabb.size.y > 0.2:
					var s := 0.74 if (using_v3_ai and aabb.size.y > 1.95) else 1.0
					inst.scale = Vector3.ONE * s
					inst.position.y = -aabb.position.y * s

				MaterialStylizer.stylize_node(inst, "character", true)
				if using_v3_ai:
					MaterialStylizer.enable_face_atlas(inst, false)
				ap = MaterialStylizer.setup_character_animations(inst, true)
				MaterialStylizer.play_anim(ap, "idle")

		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45
		cyl.height = 1.65
		cs.shape = cyl
		cs.position = Vector3(0.0, 0.82, 0.0)
		sb.add_child(cs)
		npc_node.add_child(sb)

		var rec: Dictionary = ndef.duplicate(true)
		rec["node"] = npc_node
		rec["anim_player"] = ap
		rec["collider_rid"] = sb.get_rid()
		_npc_records.append(rec)


func _build_grass_sea() -> void:
	_grass_mgr = GrassFieldManager.new()
	_grass_mgr.name = "GrassFieldManager"
	add_child(_grass_mgr)

	var t_res: Dictionary = get_meta("terrain_data")
	var tufts := _grass_mgr.populate_grass(
		0,
		t_res["textures"],
		t_res["splat_tex"],
		_building_pads,
		_grass_exclusions,
		42.0,
		0.40,
		1.0
	)
	var actors: Array[Node3D] = []
	if player != null:
		actors.append(player)
	for rec in _npc_records:
		var n := rec.get("node") as Node3D
		if n != null:
			actors.append(n)
	_grass_mgr.set_tracked_actors(actors)
	set_meta("grass_tufts", tufts)


func _spawn_player() -> void:
	player = get_node_or_null("Player") as TownPlayer
	if player == null:
		player = TownPlayer.new()
		player.name = "Player"
		add_child(player)

	if GameState.town_spawn_mode == "north_return":
		player.global_position = Vector3(0.0, get_terrain_height(0.0, -27.0), -27.0)
		player.set_facing_yaw(PI)
	else:
		player.global_position = Vector3(0.0, get_terrain_height(0.0, 26.0), 26.0)
		player.set_facing_yaw(0.0)


func _snap_actors_to_ground() -> void:
	if player != null:
		var p := player.global_position
		player.global_position = Vector3(p.x, get_terrain_height(p.x, p.z), p.z)


func _setup_camera() -> void:
	follow_cam = get_node_or_null("FollowCamera") as Camera3D
	if follow_cam == null:
		follow_cam = Camera3D.new()
		follow_cam.name = "FollowCamera"
		add_child(follow_cam)
	follow_cam.fov = CAM_FOV
	follow_cam.near = 0.2
	follow_cam.far = 220.0
	follow_cam.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)
	follow_cam.current = true
	follow_cam.global_position = _desired_camera_pos()


func _desired_camera_pos() -> Vector3:
	if player == null:
		return Vector3(0.0, 4.0, 31.5)
	var pitch_rad := deg_to_rad(-CAM_PITCH_DEG)
	var offset := Vector3(0.0, sin(pitch_rad) * CAM_DISTANCE, cos(pitch_rad) * CAM_DISTANCE)
	return player.global_position + Vector3(0.0, 1.05, 0.0) + offset


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		return clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return 1.25


func _on_ui_scale_changed(_new_scale: float) -> void:
	_apply_hud_ui_scale()


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "TownHUD"
	add_child(_hud_layer)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.theme = GameState.ui_theme
	_hud_layer.add_child(root_ctrl)

	_top_panel = PanelContainer.new()
	_top_panel.name = "LocationPanel"
	_top_panel.theme_type_variation = &"LocationPanel"
	_top_panel.position = Vector2(28, 22)
	root_ctrl.add_child(_top_panel)

	_top_vbox = VBoxContainer.new()
	_top_panel.add_child(_top_vbox)

	_title_lbl = Label.new()
	_title_lbl.theme_type_variation = &"TitleLabel"
	_title_lbl.text = "晨风镇  ·  Windbell Hamlet"
	_top_vbox.add_child(_title_lbl)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Color("#2A1E1B"))
	_top_vbox.add_child(_status_label)
	_refresh_status_text()

	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractPromptPanel"
	_prompt_panel.theme_type_variation = &"ParchmentCompact"
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.visible = false
	root_ctrl.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.theme_type_variation = &"TitleLabel"
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", Color("#5E3415"))
	_prompt_panel.add_child(_prompt_label)

	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "DialogueBubblePanel"
	_dialogue_panel.theme_type_variation = &"DialogueBubblePanel"
	_dialogue_panel.anchor_left = 0.5
	_dialogue_panel.anchor_right = 0.5
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.visible = false
	root_ctrl.add_child(_dialogue_panel)

	_d_vbox = VBoxContainer.new()
	_dialogue_panel.add_child(_d_vbox)

	_speaker_label = Label.new()
	_speaker_label.theme_type_variation = &"TitleLabel"
	_speaker_label.add_theme_color_override("font_color", Color("#8A4B16"))
	_d_vbox.add_child(_speaker_label)

	_dialogue_text = Label.new()
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.add_theme_color_override("font_color", Color("#2A1E1B"))
	_d_vbox.add_child(_dialogue_text)

	_dialogue_hint = Label.new()
	_dialogue_hint.theme_type_variation = &"HintLabel"
	_dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dialogue_hint.add_theme_color_override("font_color", Color("#6E553D"))
	_d_vbox.add_child(_dialogue_hint)

	_apply_hud_ui_scale()


func _apply_hud_ui_scale() -> void:
	var sc := _get_ui_scale()
	if _top_panel != null:
		_top_panel.position = Vector2(28.0, 22.0)
		_top_panel.custom_minimum_size = Vector2(560.0 * sc, 0.0)
	if _top_vbox != null:
		_top_vbox.add_theme_constant_override("separation", roundi(4.0 * sc))
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", roundi(24.0 * sc))
	if _status_label != null:
		_status_label.add_theme_font_size_override("font_size", roundi(18.0 * sc))
	if _prompt_panel != null:
		var p_hw := 220.0 * sc
		var p_bgap := 64.0 * sc
		var p_h := 68.0 * sc
		_prompt_panel.offset_left = -p_hw
		_prompt_panel.offset_right = p_hw
		_prompt_panel.offset_bottom = -p_bgap
		_prompt_panel.offset_top = -(p_bgap + p_h)
	if _prompt_label != null:
		_prompt_label.add_theme_font_size_override("font_size", roundi(21.0 * sc))
	if _dialogue_panel != null:
		var d_hw := minf(520.0 * sc, 880.0)
		var d_bgap := 36.0 * sc
		var d_h := 219.0 * sc
		_dialogue_panel.offset_left = -d_hw
		_dialogue_panel.offset_right = d_hw
		_dialogue_panel.offset_bottom = -d_bgap
		_dialogue_panel.offset_top = -(d_bgap + d_h)
	if _d_vbox != null:
		_d_vbox.add_theme_constant_override("separation", roundi(10.0 * sc))
	if _speaker_label != null:
		_speaker_label.add_theme_font_size_override("font_size", roundi(24.0 * sc))
	if _dialogue_text != null:
		_dialogue_text.custom_minimum_size = Vector2(minf(960.0 * sc, 1620.0), 88.0 * sc)
		_dialogue_text.add_theme_font_size_override("font_size", roundi(23.0 * sc))
	if _dialogue_hint != null:
		_dialogue_hint.add_theme_font_size_override("font_size", roundi(18.0 * sc))


func _refresh_status_text() -> void:
	if _status_label == null:
		return
	if GameState.battles_won > 0:
		_status_label.text = "北门魔物已击退（胜场：%d） · [WASD] 移动  [Shift] 奔跑  [E/空格] 对话" % GameState.battles_won
	else:
		_status_label.text = "目标：与镇长莫里斯、少女米娅交谈，前往北侧石城门出镇迎战 · [WASD/Shift/E]"


func _process(delta: float) -> void:
	if _windmill_blades != null:
		_windmill_blades.rotate_z(deg_to_rad(38.0) * delta)

	if follow_cam != null and player != null and not demo_camera_override:
		var w := clampf(CAM_LERP_SPEED * delta, 0.0, 1.0)
		if _dialogue_active and not _active_npc.is_empty():
			var d_xf := _desired_dialogue_camera_xform()
			follow_cam.global_position = follow_cam.global_position.lerp(d_xf.origin, w)
			follow_cam.global_basis = follow_cam.global_basis.orthonormalized().slerp(d_xf.basis, w)
			follow_cam.fov = lerpf(follow_cam.fov, DIALOGUE_CAM_FOV, w)
		else:
			follow_cam.global_position = follow_cam.global_position.lerp(_desired_camera_pos(), w)
			var target_basis := Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH_DEG), 0.0, 0.0))
			follow_cam.global_basis = follow_cam.global_basis.orthonormalized().slerp(target_basis, w)
			if absf(follow_cam.rotation_degrees.y) < 0.08 and absf(follow_cam.rotation_degrees.x - CAM_PITCH_DEG) < 0.08:
				follow_cam.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0) # Yaw strictly locked to 0
			follow_cam.fov = lerpf(follow_cam.fov, CAM_FOV, w)

	_update_nearby_npc()


func _desired_dialogue_camera_xform() -> Transform3D:
	var npc_node := _active_npc.get("node") as Node3D
	if npc_node == null or player == null:
		return Transform3D(Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH_DEG), 0.0, 0.0)), _desired_camera_pos())

	var npc_pos := npc_node.global_position
	var p_pos := player.global_position
	var to_player := p_pos - npc_pos
	to_player.y = 0.0
	if to_player.length_squared() < 0.001:
		to_player = Vector3(0.0, 0.0, 1.0)
	else:
		to_player = to_player.normalized()

	var right := Vector3(to_player.z, 0.0, -to_player.x)
	var look_pt := npc_pos.lerp(p_pos, 0.28) + Vector3(0.0, DIALOGUE_LOOK_HEIGHT, 0.0)
	var cand_a := npc_pos + to_player * DIALOGUE_CAM_FWD + right * DIALOGUE_CAM_SIDE + Vector3(0.0, DIALOGUE_CAM_HEIGHT, 0.0)
	var cand_b := npc_pos + to_player * DIALOGUE_CAM_FWD - right * DIALOGUE_CAM_SIDE + Vector3(0.0, DIALOGUE_CAM_HEIGHT, 0.0)

	var a_ok := _is_dialogue_cam_clear(look_pt, cand_a)
	var b_ok := _is_dialogue_cam_clear(look_pt, cand_b)
	var chosen := cand_a
	if a_ok and not b_ok:
		chosen = cand_a
	elif b_ok and not a_ok:
		chosen = cand_b
	else:
		chosen = cand_a if cand_a.z >= cand_b.z else cand_b

	var forward_dir := (look_pt - chosen).normalized()
	var cam_basis := Basis.looking_at(forward_dir, Vector3.UP)
	return Transform3D(cam_basis, chosen)


func _is_dialogue_cam_clear(from_pt: Vector3, to_pt: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var start_pt := from_pt.lerp(to_pt, 0.30)
	var query := PhysicsRayQueryParameters3D.create(start_pt, to_pt)
	if player != null:
		query.exclude = [player.get_rid()]
	var hit := space.intersect_ray(query)
	return hit.is_empty()


func _update_nearby_npc() -> void:
	if player == null or _dialogue_active:
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return

	var best_npc: Dictionary = {}
	var best_dist := 3.35
	for rec in _npc_records:
		var npc_node: Node3D = rec["node"]
		var d := player.global_position.distance_to(npc_node.global_position)
		if d < best_dist:
			best_dist = d
			best_npc = rec

	_nearby_npc = best_npc
	if _prompt_panel != null:
		if not best_npc.is_empty():
			_prompt_label.text = "[E / 空格] 与 %s 对话" % best_npc["name"]
			_prompt_panel.visible = true
		else:
			_prompt_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		trigger_interact()


func trigger_interact() -> void:
	if _exit_triggered:
		return
	if _dialogue_active:
		advance_dialogue()
	elif not _nearby_npc.is_empty():
		start_dialogue(_nearby_npc)


func start_dialogue_by_id(npc_id: String) -> bool:
	for rec in _npc_records:
		if rec["id"] == npc_id:
			start_dialogue(rec)
			return true
	return false


func _play_town_sfx(sfx_key: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_key)


func start_dialogue(npc_rec: Dictionary) -> void:
	if _exit_triggered:
		return
	_dialogue_session_id += 1
	var my_session := _dialogue_session_id

	_active_npc = npc_rec
	_dialogue_idx = 0
	_dialogue_active = true
	_dialogue_starting = true

	if npc_rec["id"] == "morris":
		GameState.talked_morris = true
	elif npc_rec["id"] == "mia":
		GameState.talked_mia = true

	if _prompt_panel != null:
		_prompt_panel.visible = false

	var npc_node := npc_rec.get("node") as Node3D
	var npc_rid: RID = npc_rec.get("collider_rid", RID())
	if player == null or npc_node == null:
		_dialogue_starting = false
		_play_town_sfx("dialogue_pop")
		_show_dialogue_line()
		return

	player.input_locked = true
	player.demo_move_dir = Vector2.ZERO
	player.demo_sprint = false

	var p_xz := Vector2(player.global_position.x, player.global_position.z)
	var n_xz := Vector2(npc_node.global_position.x, npc_node.global_position.z)
	var dist_before := p_xz.distance_to(n_xz)

	var target_spot := player.global_position
	var needs_step_back := dist_before < DIALOGUE_MIN_DIST
	if needs_step_back:
		target_spot = _find_safe_dialogue_spot(npc_node, npc_rid, player)

	var dir_to_p := target_spot - npc_node.global_position
	dir_to_p.y = 0.0
	if dir_to_p.length_squared() > 0.0004:
		var start_yaw := npc_node.rotation.y
		var target_yaw := atan2(-dir_to_p.x, -dir_to_p.z)
		if _npc_turn_tween != null and _npc_turn_tween.is_valid():
			_npc_turn_tween.kill()
		_npc_turn_tween = create_tween()
		_npc_turn_tween.tween_method(
			func(t: float):
				if is_instance_valid(npc_node):
					npc_node.rotation.y = lerp_angle(start_yaw, target_yaw, t),
			0.0, 1.0, 0.18
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if needs_step_back:
		player.start_scripted_dialogue_step(target_spot, npc_node.global_position, 0.26)
		var wait_s := 0.0
		while player.is_scripted_move_active() and wait_s < 0.42:
			if my_session != _dialogue_session_id or not is_inside_tree() or not _dialogue_active:
				return
			await get_tree().physics_frame
			wait_s += get_physics_process_delta_time()
		if _npc_turn_tween != null and _npc_turn_tween.is_valid() and _npc_turn_tween.is_running():
			await _npc_turn_tween.finished
	else:
		player.face_toward_point(npc_node.global_position)
		if _npc_turn_tween != null and _npc_turn_tween.is_valid() and _npc_turn_tween.is_running():
			await _npc_turn_tween.finished

	if my_session != _dialogue_session_id or not is_inside_tree() or not _dialogue_active:
		return

	player.face_toward_point(npc_node.global_position)
	var final_dir := player.global_position - npc_node.global_position
	final_dir.y = 0.0
	if final_dir.length_squared() > 0.0004:
		npc_node.rotation.y = atan2(-final_dir.x, -final_dir.z)

	var dist_after := Vector2(player.global_position.x, player.global_position.z).distance_to(
		Vector2(npc_node.global_position.x, npc_node.global_position.z)
	)
	print("[DIALOGUE-SPACING] before=%.3fm after=%.3fm (npc=%s)" % [dist_before, dist_after, str(npc_rec.get("id", ""))])

	_dialogue_starting = false
	_play_town_sfx("dialogue_pop")
	_show_dialogue_line()


func _find_safe_dialogue_spot(npc_node: Node3D, npc_rid: RID, p_node: TownPlayer) -> Vector3:
	var npc_pos := npc_node.global_position
	var p_pos := p_node.global_position
	var base_dir := Vector3(p_pos.x - npc_pos.x, 0.0, p_pos.z - npc_pos.z)
	if base_dir.length_squared() < 0.0004:
		base_dir = Vector3(-npc_node.global_basis.z.x, 0.0, -npc_node.global_basis.z.z)
	if base_dir.length_squared() < 0.0004:
		base_dir = Vector3(0.0, 0.0, 1.0)
	base_dir = base_dir.normalized()

	var world_3d := get_world_3d()
	if world_3d == null or world_3d.direct_space_state == null:
		return Vector3(npc_pos.x + base_dir.x * DIALOGUE_SAFE_DIST, p_pos.y, npc_pos.z + base_dir.z * DIALOGUE_SAFE_DIST)
	var space := world_3d.direct_space_state

	var test_cyl := CylinderShape3D.new()
	test_cyl.radius = 0.39
	test_cyl.height = 1.25

	var shape_exclude: Array[RID] = [p_node.get_rid()]
	var ray_exclude: Array[RID] = [p_node.get_rid()]
	if npc_rid.is_valid():
		ray_exclude.append(npc_rid)

	var angle_offsets_deg := [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]
	for target_dist in [DIALOGUE_SAFE_DIST, 1.28, 1.22]:
		for ang_deg in angle_offsets_deg:
			var cand_dir := base_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
			var cand_xz := Vector3(npc_pos.x + cand_dir.x * target_dist, p_pos.y, npc_pos.z + cand_dir.z * target_dist)

			var floor_q := PhysicsRayQueryParameters3D.create(cand_xz + Vector3(0.0, 1.2, 0.0), cand_xz + Vector3(0.0, -0.8, 0.0))
			floor_q.exclude = shape_exclude
			var floor_hit := space.intersect_ray(floor_q)
			if floor_hit.is_empty():
				continue
			var hit_y: float = (floor_hit["position"] as Vector3).y
			if absf(hit_y - npc_pos.y) > 0.35:
				continue
			var cand_pos := Vector3(cand_xz.x, hit_y, cand_xz.z)

			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = test_cyl
			sq.transform = Transform3D(Basis.IDENTITY, cand_pos + Vector3(0.0, 0.90, 0.0))
			sq.exclude = shape_exclude
			if not space.intersect_shape(sq, 4).is_empty():
				continue

			var path_q := PhysicsRayQueryParameters3D.create(p_pos + Vector3(0.0, 0.85, 0.0), cand_pos + Vector3(0.0, 0.85, 0.0))
			path_q.exclude = ray_exclude
			if not space.intersect_ray(path_q).is_empty():
				continue

			return cand_pos

	return Vector3(npc_pos.x + base_dir.x * DIALOGUE_SAFE_DIST, p_pos.y, npc_pos.z + base_dir.z * DIALOGUE_SAFE_DIST)


func _show_dialogue_line() -> void:
	if _dialogue_panel == null or _active_npc.is_empty():
		return
	var lines: Array = _active_npc["lines"]
	if _dialogue_idx >= lines.size():
		close_dialogue()
		return
	var exprs: Array = _active_npc.get("expressions", [])
	var expr_idx: int = int(exprs[_dialogue_idx]) if _dialogue_idx < exprs.size() else 0
	MaterialStylizer.set_face_expression(_active_npc.get("node") as Node, expr_idx)
	_speaker_label.text = "%s（%s）" % [_active_npc["name"], _active_npc["title"]]
	_dialogue_text.text = lines[_dialogue_idx]
	_dialogue_hint.text = "第 %d / %d 句  ·  按 [E / 空格] 继续" % [_dialogue_idx + 1, lines.size()]
	_dialogue_panel.visible = true


func advance_dialogue() -> void:
	if not _dialogue_active or _dialogue_starting:
		return
	_dialogue_idx += 1
	var lines: Array = _active_npc.get("lines", [])
	if _dialogue_idx >= lines.size():
		close_dialogue()
	else:
		_play_town_sfx("dialogue_pop")
		_show_dialogue_line()


func close_dialogue() -> void:
	_dialogue_session_id += 1
	_dialogue_starting = false
	if _npc_turn_tween != null and _npc_turn_tween.is_valid():
		_npc_turn_tween.kill()
	if player != null and player.has_method("cancel_scripted_dialogue_step"):
		player.cancel_scripted_dialogue_step()
	if not _active_npc.is_empty():
		MaterialStylizer.set_face_expression(_active_npc.get("node") as Node, 0)
	_dialogue_active = false
	_active_npc = {}
	if _dialogue_panel != null:
		_dialogue_panel.visible = false
	if player != null and not _exit_triggered:
		player.input_locked = false


func is_dialogue_active() -> bool:
	return _dialogue_active


func is_dialogue_ready() -> bool:
	return _dialogue_active and not _dialogue_starting


func _on_north_exit_entered(body: Node3D) -> void:
	if _exit_triggered or body != player:
		return
	_exit_triggered = true
	if player != null:
		player.input_locked = true
		player.demo_move_dir = Vector2.ZERO
	_play_town_sfx("door_open")
	print("[TownController] North Gate exit triggered -> entering Grassland Battle Scene")
	GameState.transition_to_battle(GameState.BATTLE_SCENE_PATH)


func _find_node_recursive(root: Node, target_name: String) -> Node3D:
	if root.name.to_lower().contains(target_name.to_lower()) and root is Node3D:
		return root as Node3D
	for ch in root.get_children():
		var found := _find_node_recursive(ch, target_name)
		if found != null:
			return found
	return null


func _compute_mesh_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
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
		for c in cur.get_children():
			stack.append(c)
	return result
