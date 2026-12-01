extends Node3D
class_name D1OldMillController

const TownPlayerScript := preload("res://scripts/town/town_player.gd")
const FF9SpeechBubbleScript := preload("res://scripts/ui/ff9_speech_bubble.gd")
const EVENT_CG_OVERLAY_PATH := "res://scripts/ui/event_cg_overlay.gd"
const DIALOGUE_RUNNER_PATH := "res://scripts/dialogue/dialogue_runner.gd"
const PROLOGUE_COMPLETE_OVERLAY_PATH := "res://scripts/ui/prologue_complete_overlay.gd"

const KAYKIT_DUNGEON := "res://assets/kaykit_library/dungeon/"
const KAYKIT_MEDIEVAL := "res://assets/kaykit_library/medieval_builder/"
const KAYKIT_WEAPONS := "res://assets/kaykit_library/weapons_tools/"

const V3_BARON_MODEL := "res://assets/chars_v3/v3_baron_ai.glb"
const V3_LINA_MODEL := "res://assets/chars_v3/v3_lina_ai.glb"
const V3_KAI_MODEL := "res://assets/chars_v3/v3_kai_ai.glb"
const V3_SLIME_MODEL := "res://assets/monsters_v3/v3_slime_ai.glb"
const V3_RANGER_CAPTAIN_MODEL := "res://assets/monsters_v3/v3_ranger_captain_ai.glb"

const CAM_DIST := 8.2
const CAM_PITCH_DEG := -34.0
const CAM_FOV := 40.0

const MURAL_WORLD_POS := Vector3(-3.95, 0.0, 4.60)
const MURAL_INTERACT_RADIUS := 3.6
const ZONE2_TRIGGER_Z := -4.6
const ZONE3_TRIGGER_Z := -16.5

var player: TownPlayer = null
var _cam: Camera3D = null
var _baron_actor: Node3D = null
var _baron_ap: AnimationPlayer = null
var _lina_actor: Node3D = null
var _lina_ap: AnimationPlayer = null
var _slime_actor: Node3D = null
var _thrown_bread: Node3D = null
var _mural_root: Node3D = null
var _mural_moss_overlay: Node3D = null
var _mural_pipes: Array[MeshInstance3D] = []
var _boss_guard_node: Node3D = null
var _boss_guard_collider: CollisionShape3D = null
var _broken_gauge_prop: Node3D = null
var _kai_actor: Node3D = null
var _kai_bolts_root: Node3D = null
var _kai_smoke_root: Node3D = null

var _cam_focus_cur: Vector3 = Vector3.ZERO
var _cam_initialized: bool = false
var _companion_probe_shape: SphereShape3D = null

var _zone1_gate_node: Node3D = null
var _zone1_gate_collider: CollisionShape3D = null
var _zone1_gate_open: bool = false

var _zone2_gate_node: Node3D = null
var _zone2_gate_collider: CollisionShape3D = null
var _zone2_gate_open: bool = false

var _gears_to_rotate: Array[Dictionary] = []
var _actor_map: Dictionary = {}

var _hud_layer: CanvasLayer = null
var _top_panel: PanelContainer = null
var _location_label: Label = null
var _status_label: Label = null
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null
var _speech_bubble: Control = null
var _event_cg_overlay: CanvasLayer = null
var _dialogue_runner: CanvasLayer = null
var _complete_overlay: CanvasLayer = null

var _slime_intro_started: bool = false
var _mural_dialogue_started: bool = false
var _zone2_boss_intro_started: bool = false
var _post_boss_dialogue_started: bool = false
var _zone3_kai_started: bool = false
var _transitioning: bool = false
var _slime_flattened: bool = false
var _mural_moss_hidden: bool = false
var _current_zone_idx: int = 1


func _ready() -> void:
	_configure_mill_environment()
	_build_mill_geometry()
	_build_zone1_mural_and_slime()
	_build_zone2_gears_and_boss_guard()
	_build_zone3_shaft_and_kai()
	_spawn_player_and_party()
	_setup_overhead_camera()
	_build_hud_and_overlays()
	_init_audio()
	_apply_initial_stage_state()
	_rebuild_actor_map()
	_update_camera_transform(1.0)
	_refresh_zone_hud()

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))

	_schedule_initial_story_beat.call_deferred()


func _configure_mill_environment() -> void:
	SceneEnvironmentHelper.configure_lighting_and_sky(self, false)

	var sun := get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		sun.rotation_degrees = Vector3(-44.0, 28.0, 0.0)
		sun.light_color = Color("#FFE6BA")
		sun.light_energy = 1.05
		sun.directional_shadow_max_distance = 60.0
		sun.shadow_bias = 0.024
		sun.light_cull_mask = 0xFFFFFFFF

	var fill := DirectionalLight3D.new()
	fill.name = "MillBlueFillLight"
	fill.rotation_degrees = Vector3(-28.0, -35.0, 0.0)
	fill.light_color = Color("#CBD9F2")
	fill.light_energy = 0.62
	fill.shadow_enabled = false
	fill.light_cull_mask = 0xFFFFFFFF
	add_child(fill)

	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color("#34445E")
		sky_mat.sky_horizon_color = Color("#74879E")
		sky_mat.ground_bottom_color = Color("#242934")
		sky_mat.ground_horizon_color = Color("#465063")
		sky.sky_material = sky_mat
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#9EAEC8")
		env.ambient_light_energy = 0.98
		env.fog_light_color = Color("#5A687E")
		env.fog_density = 0.008
		env.fog_depth_begin = 26.0
		env.fog_depth_end = 78.0
		env.glow_hdr_threshold = 1.25


func _build_mill_geometry() -> void:
	var arch_root := Node3D.new()
	arch_root.name = "MillArchitecture"
	add_child(arch_root)

	# Unified solid floor collider across entire 3-zone corridor (top y = 0.0)
	var floor_body := StaticBody3D.new()
	floor_body.name = "FloorCollider"
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(13.6, 0.6, 48.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector3(0.0, -0.3, -4.0)
	floor_body.add_child(floor_col)
	arch_root.add_child(floor_body)

	# Perimeter wall colliders (clean primitive boxes for high FPS & zero snagging)
	_add_static_box_collider(arch_root, "WestWallCollider", Vector3(-6.15, 2.2, -4.0), Vector3(0.7, 4.4, 48.0))
	_add_static_box_collider(arch_root, "EastWallCollider", Vector3(6.15, 2.2, -4.0), Vector3(0.7, 4.4, 48.0))
	_add_static_box_collider(arch_root, "SouthWallCollider", Vector3(0.0, 2.2, 18.6), Vector3(13.0, 4.4, 0.8))
	_add_static_box_collider(arch_root, "NorthWallCollider", Vector3(0.0, 2.2, -26.2), Vector3(13.0, 4.4, 0.8))

	# Zone 1 -> Zone 2 divider wall colliders (z = +4.0, 4.0m center archway at x in [-2.0, +2.0])
	_add_static_box_collider(arch_root, "Div1WestWallCol", Vector3(-4.2, 2.2, 4.0), Vector3(4.4, 4.4, 0.9))
	_add_static_box_collider(arch_root, "Div1EastWallCol", Vector3(4.2, 2.2, 4.0), Vector3(4.4, 4.4, 0.9))
	var z1_gate_body := StaticBody3D.new()
	z1_gate_body.name = "Zone1GateCollider"
	_zone1_gate_collider = CollisionShape3D.new()
	var z1_shape := BoxShape3D.new()
	z1_shape.size = Vector3(4.2, 4.0, 0.8)
	_zone1_gate_collider.shape = z1_shape
	_zone1_gate_collider.position = Vector3(0.0, 2.0, 4.0)
	z1_gate_body.add_child(_zone1_gate_collider)
	arch_root.add_child(z1_gate_body)

	# Zone 2 -> Zone 3 divider wall colliders (z = -12.0, 4.0m center archway at x in [-2.0, +2.0])
	_add_static_box_collider(arch_root, "Div2WestWallCol", Vector3(-4.2, 2.2, -12.0), Vector3(4.4, 4.4, 0.9))
	_add_static_box_collider(arch_root, "Div2EastWallCol", Vector3(4.2, 2.2, -12.0), Vector3(4.4, 4.4, 0.9))
	var z2_gate_body := StaticBody3D.new()
	z2_gate_body.name = "Zone2GateCollider"
	_zone2_gate_collider = CollisionShape3D.new()
	var z2_shape := BoxShape3D.new()
	z2_shape.size = Vector3(4.2, 4.0, 0.8)
	_zone2_gate_collider.shape = z2_shape
	_zone2_gate_collider.position = Vector3(0.0, 2.0, -12.0)
	z2_gate_body.add_child(_zone2_gate_collider)
	arch_root.add_child(z2_gate_body)

	# Tiled stone floor (3 columns x 11 rows of 4m x 4m flush floor_tile_large.glb -> 12m x 44m)
	for gz in range(16, -28, -4):
		for gx in [-4.0, 0.0, 4.0]:
			var tile_path := KAYKIT_DUNGEON + "floor_tile_large.glb"
			var tile := _place_stylized_prop(arch_root, tile_path, Vector3(gx, 0.0, float(gz)), Vector3.ZERO, Vector3(1.0, 1.0, 1.0), "ground", false)
			if tile == null:
				_add_fallback_mesh(arch_root, Vector3(gx, -0.08, float(gz)), Vector3(4.0, 0.16, 4.0), Color("#4A515E"))

	# Perimeter walls (open top; West/East side walls keep camera sightline crystal clear)
	for wz in range(16, -28, -4):
		var wall_w := KAYKIT_DUNGEON + ("wall_window_closed.glb" if (wz % 8 == 0) else "wall.glb")
		var wall_e := KAYKIT_DUNGEON + ("wall_broken.glb" if wz == 8 else ("wall_window_closed.glb" if (wz % 8 == 0) else "wall.glb"))
		_place_stylized_prop(arch_root, wall_w, Vector3(-6.0, 0.0, float(wz)), Vector3(0.0, 90.0, 0.0), Vector3(1.0, 1.05, 1.0), "building", true)
		_place_stylized_prop(arch_root, wall_e, Vector3(6.0, 0.0, float(wz)), Vector3(0.0, -90.0, 0.0), Vector3(1.0, 1.05, 1.0), "building", true)

	# South entry wall behind spawn (low parapet height 1.5m so overhead camera never clips!)
	for sx in [-4.0, 0.0, 4.0]:
		_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "barrier.glb", Vector3(sx, 0.0, 18.2), Vector3.ZERO, Vector3(1.25, 1.2, 1.0), "building", true)

	# Divider 1 (z = +4.0): flanking wing walls & sturdy stone pillars, NO overhead low beam over center
	for wx in [-4.0, 4.0]:
		_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "wall.glb", Vector3(wx, 0.0, 4.0), Vector3.ZERO, Vector3(1.0, 1.0, 1.0), "building", true)
	_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "pillar_decorated.glb", Vector3(-2.15, 0.0, 4.0), Vector3.ZERO, Vector3(1.05, 1.05, 1.05), "building", true)
	_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "pillar_decorated.glb", Vector3(2.15, 0.0, 4.0), Vector3.ZERO, Vector3(1.05, 1.05, 1.05), "building", true)
	_zone1_gate_node = _build_gate_bars_node("Zone1GateBars", Vector3(0.0, 0.0, 4.0))
	arch_root.add_child(_zone1_gate_node)

	# Divider 2 (z = -12.0): flanking wing walls & pillars
	for wx in [-4.0, 4.0]:
		_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "wall.glb", Vector3(wx, 0.0, -12.0), Vector3.ZERO, Vector3(1.0, 1.0, 1.0), "building", true)
	_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "pillar_decorated.glb", Vector3(-2.15, 0.0, -12.0), Vector3.ZERO, Vector3(1.05, 1.05, 1.05), "building", true)
	_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "pillar_decorated.glb", Vector3(2.15, 0.0, -12.0), Vector3.ZERO, Vector3(1.05, 1.05, 1.05), "building", true)
	_zone2_gate_node = _build_gate_bars_node("Zone2GateBars", Vector3(0.0, 0.0, -12.0))
	arch_root.add_child(_zone2_gate_node)

	# North shaft back wall (z = -26.0)
	for nx in [-4.0, 0.0, 4.0]:
		_place_stylized_prop(arch_root, KAYKIT_DUNGEON + ("wall_archedwindow_gated.glb" if is_zero_approx(nx) else "wall.glb"), Vector3(nx, 0.0, -26.0), Vector3.ZERO, Vector3(1.0, 1.15, 1.0), "building", true)

	# Zone 1 decaying wood beams (high overhead y = 4.65 at z = 11.4 so slime can drop without blocking camera)
	_place_stylized_prop(arch_root, KAYKIT_MEDIEVAL + "mod_wood_block.glb", Vector3(0.0, 4.65, 11.6), Vector3(0.0, 90.0, 0.0), Vector3(0.55, 0.45, 5.8), "building", true)
	_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "crates_stacked.glb", Vector3(-4.5, 0.0, 13.8), Vector3(0.0, 18.0, 0.0), Vector3.ONE, "prop", true)
	_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "barrel_large.glb", Vector3(4.6, 0.0, 14.2), Vector3(0.0, -25.0, 0.0), Vector3.ONE, "prop", true)
	_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "box_stacked.glb", Vector3(4.5, 0.0, 8.6), Vector3(0.0, -12.0, 0.0), Vector3.ONE, "prop", true)
	_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "box_small.glb", Vector3(-4.6, 0.0, 8.8), Vector3(0.0, 22.0, 0.0), Vector3.ONE, "prop", true)

	# Warm atmospheric torches (shadowless OmniLight3D for steady >120 FPS)
	for tpos in [
		Vector3(-5.3, 2.2, 12.0),
		Vector3(5.3, 2.2, 12.0),
		Vector3(-5.3, 2.2, 5.8),
		Vector3(5.3, 2.2, 5.8),
		Vector3(-5.3, 2.2, -3.5),
		Vector3(5.3, 2.2, -3.5),
		Vector3(-5.3, 2.2, -9.5),
		Vector3(5.3, 2.2, -9.5),
		Vector3(-5.3, 2.2, -18.5),
		Vector3(5.3, 2.2, -18.5),
	]:
		var yaw_t := 90.0 if tpos.x < 0.0 else -90.0
		_place_stylized_prop(arch_root, KAYKIT_DUNGEON + "torch_mounted.glb", tpos, Vector3(0.0, yaw_t, 0.0), Vector3(1.1, 1.1, 1.1), "prop", true)
		var omni := OmniLight3D.new()
		omni.position = tpos + Vector3(0.55 if tpos.x < 0.0 else -0.55, 0.45, 0.0)
		omni.light_color = Color("#FFB86A") if tpos.z > -12.0 else Color("#8EC8FF")
		omni.light_energy = 1.65
		omni.omni_range = 10.5
		omni.shadow_enabled = false
		arch_root.add_child(omni)


func _build_gate_bars_node(node_name: String, world_pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = world_pos

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#4B5360")
	mat.metallic = 0.65
	mat.roughness = 0.42

	for bx in [-1.5, -0.75, 0.0, 0.75, 1.5]:
		var bar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.08
		cyl.height = 3.2
		bar.mesh = cyl
		bar.material_override = mat
		bar.position = Vector3(bx, 1.6, 0.0)
		root.add_child(bar)

	var cross := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(3.8, 0.18, 0.22)
	cross.mesh = box
	cross.material_override = mat
	cross.position = Vector3(0.0, 2.1, 0.0)
	root.add_child(cross)
	return root


func _build_zone1_mural_and_slime() -> void:
	# Orpheus 5-pipe relief mural flush-mounted on Divider 1 West wing wall (clear of pillar at x = -2.15)
	_mural_root = Node3D.new()
	_mural_root.name = "OrpheusMuralWall"
	_mural_root.position = MURAL_WORLD_POS
	add_child(_mural_root)

	var relief_root := Node3D.new()
	relief_root.name = "OrpheusMuralRelief"
	_mural_root.add_child(relief_root)

	var brick_tex := SceneEnvironmentHelper.create_sandstone_brick_texture()

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_texture = brick_tex
	stone_mat.albedo_color = Color("#787166")
	stone_mat.roughness = 0.88
	stone_mat.uv1_scale = Vector3(1.5, 2.0, 1.0)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_texture = brick_tex
	frame_mat.albedo_color = Color("#5E574E")
	frame_mat.roughness = 0.90
	frame_mat.uv1_scale = Vector3(1.8, 0.8, 1.0)

	var manifold_mat := StandardMaterial3D.new()
	manifold_mat.albedo_color = Color("#7C5E34")
	manifold_mat.metallic = 0.65
	manifold_mat.roughness = 0.42

	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color("#D4A44A")
	bronze_mat.metallic = 0.72
	bronze_mat.roughness = 0.34

	var slab := MeshInstance3D.new()
	var slab_mesh := BoxMesh.new()
	slab_mesh.size = Vector3(1.26, 1.98, 0.20)
	slab.mesh = slab_mesh
	slab.material_override = stone_mat
	slab.position = Vector3(0.0, 1.18, -0.04)
	relief_root.add_child(slab)

	for fspec in [
		{"pos": Vector3(0.0, 0.11, 0.0), "size": Vector3(1.36, 0.22, 0.30)}, # plinth
		{"pos": Vector3(0.0, 2.24, 0.0), "size": Vector3(1.36, 0.20, 0.28)}, # pediment lintel
		{"pos": Vector3(-0.63, 1.18, 0.0), "size": Vector3(0.10, 1.94, 0.26)}, # left pilaster
		{"pos": Vector3(0.63, 1.18, 0.0), "size": Vector3(0.10, 1.94, 0.26)}, # right pilaster
	]:
		var fpart := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = fspec["size"]
		fpart.mesh = fm
		fpart.material_override = frame_mat
		fpart.position = fspec["pos"]
		relief_root.add_child(fpart)

	# Dark bronze lower wind-chest manifold & harmonic tie-bar
	for mspec in [
		{"pos": Vector3(0.0, 0.46, 0.08), "size": Vector3(1.02, 0.22, 0.14)},
		{"pos": Vector3(0.0, 1.14, 0.08), "size": Vector3(0.98, 0.08, 0.10)},
	]:
		var mbar := MeshInstance3D.new()
		var mbm := BoxMesh.new()
		mbm.size = mspec["size"]
		mbar.mesh = mbm
		mbar.material_override = manifold_mat
		mbar.position = mspec["pos"]
		relief_root.add_child(mbar)

	# 5 distinct brass organ pipes carved in proud relief (tall center -> shorter sides)
	var pipe_offsets := [-0.40, -0.20, 0.0, 0.20, 0.40]
	var pipe_heights := [0.84, 1.14, 1.44, 1.14, 0.84]
	var pipe_radii := [0.060, 0.068, 0.078, 0.068, 0.060]
	_mural_pipes.clear()
	for i in range(5):
		var pipe := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = pipe_radii[i]
		pm.bottom_radius = pipe_radii[i]
		pm.height = pipe_heights[i]
		pipe.mesh = pm
		pipe.material_override = bronze_mat
		pipe.position = Vector3(pipe_offsets[i], 0.56 + pipe_heights[i] * 0.5, 0.12)
		relief_root.add_child(pipe)
		_mural_pipes.append(pipe)

		var crown := MeshInstance3D.new()
		var cm_cap := CylinderMesh.new()
		cm_cap.top_radius = pipe_radii[i] * 1.24
		cm_cap.bottom_radius = pipe_radii[i] * 1.18
		cm_cap.height = 0.06
		crown.mesh = cm_cap
		crown.material_override = manifold_mat
		crown.position = Vector3(pipe_offsets[i], 0.56 + pipe_heights[i] - 0.02, 0.12)
		relief_root.add_child(crown)

	MaterialStylizer.stylize_node(relief_root, "prop", true)

	# 5 organic edge/corner moss clumps leaving >= 65% of tablet & 5 bronze pipes clearly visible until P0_S04_019
	_mural_moss_overlay = Node3D.new()
	_mural_moss_overlay.name = "OrpheusMuralMoss"
	_mural_root.add_child(_mural_moss_overlay)

	var moss_mat := StandardMaterial3D.new()
	moss_mat.albedo_color = Color("#476E3E")
	moss_mat.roughness = 0.92

	for mp in [
		{"kind": "sphere", "pos": Vector3(-0.50, 0.42, 0.18), "r": 0.22, "scl": Vector3(1.10, 0.88, 0.42), "rot": Vector3.ZERO},
		{"kind": "sphere", "pos": Vector3(-0.46, 1.84, 0.16), "r": 0.19, "scl": Vector3(1.20, 0.80, 0.40), "rot": Vector3.ZERO},
		{"kind": "sphere", "pos": Vector3(0.48, 0.44, 0.18), "r": 0.21, "scl": Vector3(1.08, 0.86, 0.42), "rot": Vector3.ZERO},
		{"kind": "box", "pos": Vector3(-0.20, 0.30, 0.19), "sz": Vector3(0.32, 0.16, 0.10), "scl": Vector3.ONE, "rot": Vector3(0.0, 0.0, 14.0)},
		{"kind": "box", "pos": Vector3(0.28, 1.78, 0.16), "sz": Vector3(0.28, 0.15, 0.09), "scl": Vector3.ONE, "rot": Vector3(0.0, 0.0, -18.0)},
	]:
		var clump := MeshInstance3D.new()
		if str(mp["kind"]) == "sphere":
			var sm := SphereMesh.new()
			sm.radius = float(mp["r"])
			sm.height = float(mp["r"]) * 2.0
			sm.radial_segments = 10
			sm.rings = 6
			clump.mesh = sm
		else:
			var bm := BoxMesh.new()
			bm.size = mp["sz"]
			clump.mesh = bm
		clump.material_override = moss_mat
		clump.position = mp["pos"]
		clump.scale = mp["scl"]
		clump.rotation_degrees = mp["rot"]
		_mural_moss_overlay.add_child(clump)

	MaterialStylizer.stylize_node(_mural_moss_overlay, "foliage", true)

	var mural_body := StaticBody3D.new()
	mural_body.name = "OrpheusMuralCollider"
	var mural_col := CollisionShape3D.new()
	var mural_shp := BoxShape3D.new()
	mural_shp.size = Vector3(1.36, 2.34, 0.44)
	mural_col.shape = mural_shp
	mural_col.position = Vector3(0.0, 1.17, -0.02)
	mural_body.add_child(mural_col)
	_mural_root.add_child(mural_body)

	# Zone 1 beam Slime + Baron thrown bread props (activated at P0_S04_007 / P0_S04_010)
	_slime_actor = Node3D.new()
	_slime_actor.name = "MillSlimeActor"
	_slime_actor.position = Vector3(0.15, 4.5, 12.2)
	_slime_actor.visible = false
	add_child(_slime_actor)
	var slime_mesh := _instantiate_character_model(V3_SLIME_MODEL, 0.92, false)
	if slime_mesh != null:
		_slime_actor.add_child(slime_mesh)
	else:
		_add_fallback_mesh(_slime_actor, Vector3(0.0, 0.45, 0.0), Vector3(0.9, 0.75, 0.9), Color("#63C96A"))

	_thrown_bread = Node3D.new()
	_thrown_bread.name = "ThrownRockBread"
	_thrown_bread.visible = false
	add_child(_thrown_bread)
	var bread_inst := _instantiate_glb(KAYKIT_WEAPONS + "held_bread.glb")
	if bread_inst != null:
		bread_inst.scale = Vector3(1.85, 1.85, 1.85)
		MaterialStylizer.stylize_node(bread_inst, "character", true)
		_thrown_bread.add_child(bread_inst)
	else:
		_add_fallback_mesh(_thrown_bread, Vector3.ZERO, Vector3(0.55, 0.30, 0.35), Color("#B87B3B"))


func _build_zone2_gears_and_boss_guard() -> void:
	var gears_root := Node3D.new()
	gears_root.name = "MillGearHallProps"
	add_child(gears_root)

	# Large bronze-iron gears flanking Zone 2 walls (rotating smoothly without blocking path)
	var gear_configs := [
		{"pos": Vector3(-5.1, 2.35, -3.5), "radius": 1.65, "speed": 0.48, "axis": "z"},
		{"pos": Vector3(5.1, 2.35, -3.5), "radius": 1.65, "speed": -0.48, "axis": "z"},
		{"pos": Vector3(-5.1, 2.25, -8.5), "radius": 1.45, "speed": -0.62, "axis": "z"},
		{"pos": Vector3(5.1, 2.25, -8.5), "radius": 1.45, "speed": 0.0, "axis": "z"}, # jammed gear near boss
	]
	for i in range(gear_configs.size()):
		var gc: Dictionary = gear_configs[i]
		var gnode := _create_gear_wheel("GiantGear_%d" % i, float(gc["radius"]), 10)
		gnode.position = gc["pos"]
		gnode.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		MaterialStylizer.stylize_node(gnode, "prop", true)
		gears_root.add_child(gnode)
		if not is_zero_approx(float(gc["speed"])):
			_gears_to_rotate.append({"node": gnode, "speed": float(gc["speed"])})

	# Decorative crates & lantern near gear hall edges
	_place_stylized_prop(gears_root, KAYKIT_MEDIEVAL + "mod_crate.glb", Vector3(-4.6, 0.0, -0.8), Vector3(0.0, 15.0, 0.0), Vector3.ONE, "prop", true)
	_place_stylized_prop(gears_root, KAYKIT_MEDIEVAL + "mod_barrel.glb", Vector3(4.6, 0.0, -1.2), Vector3.ZERO, Vector3.ONE, "prop", true)

	# Boss Guard: 骸化巡林队长 (faces +Z toward arriving player)
	_boss_guard_node = Node3D.new()
	_boss_guard_node.name = "BossGuardRangerCaptain"
	_boss_guard_node.position = Vector3(0.0, 0.0, -9.2)
	_boss_guard_node.rotation_degrees.y = 180.0 # Node forward -Z rotated 180 -> +Z toward player
	add_child(_boss_guard_node)

	var bg_body := StaticBody3D.new()
	bg_body.name = "BossGuardCollider"
	_boss_guard_collider = CollisionShape3D.new()
	var bg_cyl := CylinderShape3D.new()
	bg_cyl.radius = 0.45
	bg_cyl.height = 1.70
	_boss_guard_collider.shape = bg_cyl
	_boss_guard_collider.position = Vector3(0.0, 0.85, 0.0)
	bg_body.add_child(_boss_guard_collider)
	_boss_guard_node.add_child(bg_body)

	var rc_model := _instantiate_character_model(V3_RANGER_CAPTAIN_MODEL, 2.08, true)
	if rc_model != null:
		_boss_guard_node.add_child(rc_model)
		MaterialStylizer.enable_face_atlas(rc_model, false)
	else:
		push_error("[D1OldMill] Missing required v3_ranger_captain_ai.glb at %s" % V3_RANGER_CAPTAIN_MODEL)
	_attach_actor_contact_shadow(_boss_guard_node, 0.44, 0.36)

	# Front shadowless fill light in Zone 2 so Boss Guard green armor/cloak reads crisply
	var z2_fill := OmniLight3D.new()
	z2_fill.name = "Zone2BossFrontFill"
	z2_fill.position = Vector3(0.6, 2.4, -6.8)
	z2_fill.light_color = Color("#FFEAD0")
	z2_fill.light_energy = 1.55
	z2_fill.omni_range = 10.5
	z2_fill.shadow_enabled = false
	add_child(z2_fill)

	# Fallen pressure gauge prop (visible after Boss defeat in Zone 2)
	_broken_gauge_prop = Node3D.new()
	_broken_gauge_prop.name = "FallenFederalGauge"
	_broken_gauge_prop.position = Vector3(0.35, 0.06, -9.0)
	_broken_gauge_prop.visible = false
	add_child(_broken_gauge_prop)
	var gauge_inst := _instantiate_glb(KAYKIT_WEAPONS + "tool_lantern.glb")
	if gauge_inst != null:
		MaterialStylizer.stylize_node(gauge_inst, "character", true)
		_broken_gauge_prop.add_child(gauge_inst)
	else:
		_add_fallback_mesh(_broken_gauge_prop, Vector3(0.0, 0.14, 0.0), Vector3(0.35, 0.28, 0.35), Color("#D4AF37"))


func _build_zone3_shaft_and_kai() -> void:
	var z3_root := Node3D.new()
	z3_root.name = "MillVerticalShaftProps"
	add_child(z3_root)

	# North vertical iron gantry & ladder (z = -23.6, y = 1.65 — North of player, clears camera sightline!)
	var gantry_mat := StandardMaterial3D.new()
	gantry_mat.albedo_color = Color("#3F4754")
	gantry_mat.metallic = 0.72
	gantry_mat.roughness = 0.38

	var bridge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(11.4, 0.24, 2.0)
	bridge.mesh = bm
	bridge.material_override = gantry_mat
	bridge.position = Vector3(0.0, 1.65, -23.6)
	z3_root.add_child(bridge)

	var rail := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(11.4, 0.08, 0.08)
	rail.mesh = rm
	rail.material_override = gantry_mat
	rail.position = Vector3(0.0, 2.28, -22.65)
	z3_root.add_child(rail)

	_place_stylized_prop(z3_root, KAYKIT_MEDIEVAL + "mod_scaffold_stairs.glb", Vector3(3.6, 0.0, -23.1), Vector3(0.0, -90.0, 0.0), Vector3(0.85, 0.72, 0.85), "building", true)
	_place_stylized_prop(z3_root, KAYKIT_DUNGEON + "barrier_half.glb", Vector3(-3.8, 0.0, -20.5), Vector3.ZERO, Vector3(1.1, 1.0, 1.0), "building", true)
	_place_stylized_prop(z3_root, KAYKIT_DUNGEON + "barrier_half.glb", Vector3(3.8, 0.0, -20.5), Vector3.ZERO, Vector3(1.1, 1.0, 1.0), "building", true)

	# Flat floor grate strips at y = 0.015 (visual shaft grate detail without waist-cutting rim)
	var grate_mat := StandardMaterial3D.new()
	grate_mat.albedo_color = Color("#2C3440")
	grate_mat.metallic = 0.65
	grate_mat.roughness = 0.45
	for gs_z in [-20.2, -19.6, -19.0, -18.4, -17.8]:
		var slat := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(4.2, 0.02, 0.14)
		slat.mesh = sm
		slat.material_override = grate_mat
		slat.position = Vector3(0.0, 0.012, gs_z)
		z3_root.add_child(slat)

	# Kai perched on overhead iron gantry looking South (+Z) down at Aren
	_kai_actor = Node3D.new()
	_kai_actor.name = "KaiGantryActor"
	_kai_actor.position = Vector3(0.0, 1.78, -23.4)
	_kai_actor.rotation_degrees.y = 180.0
	add_child(_kai_actor)

	var kai_model := _instantiate_character_model(V3_KAI_MODEL, 1.82, true)
	if kai_model != null:
		_kai_actor.add_child(kai_model)
		MaterialStylizer.enable_face_atlas(kai_model, false)
	else:
		push_error("[D1OldMill] Missing required v3_kai_ai.glb at %s" % V3_KAI_MODEL)
	_attach_actor_contact_shadow(_kai_actor, 0.44, 0.36)

	var z3_fill := OmniLight3D.new()
	z3_fill.name = "Zone3KaiFrontFill"
	z3_fill.position = Vector3(0.0, 3.6, -20.6)
	z3_fill.light_color = Color("#D6EBFF")
	z3_fill.light_energy = 1.65
	z3_fill.omni_range = 11.5
	z3_fill.shadow_enabled = false
	z3_root.add_child(z3_fill)

	# 3 electrified crossbow arrows + blue-white sparks (shown at P0_S06_003)
	_kai_bolts_root = Node3D.new()
	_kai_bolts_root.name = "ElectrifiedBolts"
	_kai_bolts_root.visible = false
	add_child(_kai_bolts_root)

	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color("#B5F0FF")
	spark_mat.emission_enabled = true
	spark_mat.emission = Color("#4CD4FF")
	spark_mat.emission_energy_multiplier = 3.2

	for bpos in [Vector3(-1.15, 0.06, -18.8), Vector3(0.0, 0.06, -18.5), Vector3(1.15, 0.06, -18.8)]:
		var bolt_wrap := Node3D.new()
		bolt_wrap.position = bpos
		bolt_wrap.rotation_degrees = Vector3(-62.0, 0.0, 0.0)
		_kai_bolts_root.add_child(bolt_wrap)
		var arr := _instantiate_glb(KAYKIT_WEAPONS + "adv_arrow.glb")
		if arr != null:
			arr.scale = Vector3(1.65, 1.65, 1.65)
			bolt_wrap.add_child(arr)
		else:
			_add_fallback_mesh(bolt_wrap, Vector3.ZERO, Vector3(0.06, 0.06, 0.9), Color("#374457"))

		var arc := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.19
		sm.height = 0.36
		arc.mesh = sm
		arc.material_override = spark_mat
		arc.position = bpos + Vector3(0.0, 0.14, 0.0)
		_kai_bolts_root.add_child(arc)

	# Smoke bomb flash & cloud (shown at P0_S06_019..021)
	_kai_smoke_root = Node3D.new()
	_kai_smoke_root.name = "KaiSmokeBomb"
	_kai_smoke_root.position = Vector3(0.0, 2.25, -23.4)
	_kai_smoke_root.visible = false
	add_child(_kai_smoke_root)
	var sb_mesh := _instantiate_glb(KAYKIT_WEAPONS + "adv_smokebomb.glb")
	if sb_mesh != null:
		sb_mesh.scale = Vector3(1.8, 1.8, 1.8)
		_kai_smoke_root.add_child(sb_mesh)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.88, 0.92, 0.98, 0.82)
	smoke_mat.emission_enabled = true
	smoke_mat.emission = Color("#DDF2FF")
	smoke_mat.emission_energy_multiplier = 1.8
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for puff_off in [Vector3(0.0, 0.2, 0.0), Vector3(-0.7, 0.35, 0.25), Vector3(0.7, 0.3, 0.25)]:
		var puff := MeshInstance3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.72
		pm.height = 1.35
		puff.mesh = pm
		puff.material_override = smoke_mat
		puff.position = puff_off
		_kai_smoke_root.add_child(puff)


func _spawn_player_and_party() -> void:
	player = TownPlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = Vector3(0.0, 0.0, 15.2)
	player.set_facing_yaw(0.0)

	_baron_actor = Node3D.new()
	_baron_actor.name = "PartyBaron"
	_baron_actor.position = Vector3(-1.35, 0.0, 16.2)
	add_child(_baron_actor)
	var b_model := _instantiate_character_model(V3_BARON_MODEL, 1.86, true)
	if b_model != null:
		_baron_actor.add_child(b_model)
		_baron_ap = MaterialStylizer.setup_character_animations(_baron_actor, true)
		MaterialStylizer.enable_face_atlas(b_model, false)
		MaterialStylizer.play_anim(_baron_ap, "Idle", 0.15)
	_attach_actor_contact_shadow(_baron_actor, 0.44, 0.36)

	_lina_actor = Node3D.new()
	_lina_actor.name = "PartyLina"
	_lina_actor.position = Vector3(1.35, 0.0, 16.2)
	add_child(_lina_actor)
	var l_model := _instantiate_character_model(V3_LINA_MODEL, 1.66, true)
	if l_model != null:
		_lina_actor.add_child(l_model)
		_lina_ap = MaterialStylizer.setup_character_animations(_lina_actor, true)
		MaterialStylizer.enable_face_atlas(l_model, false)
		MaterialStylizer.play_anim(_lina_ap, "Idle", 0.15)
	_attach_actor_contact_shadow(_lina_actor, 0.44, 0.36)


func _setup_overhead_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "MillOverheadCamera"
	_cam.fov = CAM_FOV
	_cam.near = 0.15
	_cam.far = 140.0
	add_child(_cam)
	_cam.make_current()
	if player != null:
		player.set_active_camera(_cam, false)


func _build_hud_and_overlays() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "MillHudLayer"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	_top_panel = PanelContainer.new()
	_top_panel.name = "TopLocationPanel"
	_top_panel.theme_type_variation = &"ParchmentCompact"
	_top_panel.position = Vector2(24, 18)
	if GameState.ui_theme != null:
		_top_panel.theme = GameState.ui_theme
	_hud_layer.add_child(_top_panel)

	var top_pad := MarginContainer.new()
	top_pad.add_theme_constant_override("margin_left", 14)
	top_pad.add_theme_constant_override("margin_right", 20)
	top_pad.add_theme_constant_override("margin_top", 6)
	top_pad.add_theme_constant_override("margin_bottom", 8)
	_top_panel.add_child(top_pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	top_pad.add_child(vbox)

	_location_label = Label.new()
	_location_label.theme_type_variation = &"TitleLabel"
	_location_label.text = "北风古磨坊 · 朽木大堂"
	_location_label.add_theme_color_override("font_color", Color("#5E3415"))
	vbox.add_child(_location_label)

	_status_label = Label.new()
	_status_label.text = "探索北风古磨坊 · [WASD/Shift] 移动  [E/空格] 调查"
	_status_label.add_theme_color_override("font_color", Color("#4F3B27"))
	vbox.add_child(_status_label)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractPromptPanel"
	_prompt_panel.theme_type_variation = &"ParchmentCompact"
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -210
	_prompt_panel.offset_right = 210
	_prompt_panel.offset_top = -96
	_prompt_panel.offset_bottom = -42
	_prompt_panel.visible = false
	if GameState.ui_theme != null:
		_prompt_panel.theme = GameState.ui_theme
	_hud_layer.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.theme_type_variation = &"TitleLabel"
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", Color("#5E3415"))
	_prompt_panel.add_child(_prompt_label)

	_speech_bubble = FF9SpeechBubbleScript.new()
	_speech_bubble.name = "FF9SpeechBubble"
	if _speech_bubble.has_method("set_player_node"):
		_speech_bubble.set_player_node(player)
	_hud_layer.add_child(_speech_bubble)

	if ResourceLoader.exists(EVENT_CG_OVERLAY_PATH):
		var cg_scr := ResourceLoader.load(EVENT_CG_OVERLAY_PATH) as Script
		if cg_scr != null:
			var cg_inst: Variant = cg_scr.new()
			if cg_inst is CanvasLayer:
				_event_cg_overlay = cg_inst as CanvasLayer
				_event_cg_overlay.name = "EventCgOverlay"
				add_child(_event_cg_overlay)
				if _event_cg_overlay.has_signal("cg_hud_toggled"):
					_event_cg_overlay.connect("cg_hud_toggled", Callable(self, "_on_cg_hud_toggled"))

	if ResourceLoader.exists(DIALOGUE_RUNNER_PATH):
		var dr_scr := ResourceLoader.load(DIALOGUE_RUNNER_PATH) as Script
		if dr_scr != null:
			var dr_inst: Variant = dr_scr.new()
			if dr_inst is CanvasLayer:
				_dialogue_runner = dr_inst as CanvasLayer
				_dialogue_runner.name = "DialogueRunner"
				add_child(_dialogue_runner)
				if _dialogue_runner.has_method("bind_speech_bubble") and _speech_bubble != null:
					_dialogue_runner.call("bind_speech_bubble", _speech_bubble)
				if _dialogue_runner.has_method("bind_cg_overlay") and _event_cg_overlay != null:
					_dialogue_runner.call("bind_cg_overlay", _event_cg_overlay)
				if _dialogue_runner.has_signal("paused_at_stop_node"):
					_dialogue_runner.connect("paused_at_stop_node", Callable(self, "_on_dialogue_paused_at_stop_node"))
				if _dialogue_runner.has_signal("scene_completed"):
					_dialogue_runner.connect("scene_completed", Callable(self, "_on_dialogue_scene_completed"))
				if _dialogue_runner.has_signal("node_displayed"):
					_dialogue_runner.connect("node_displayed", Callable(self, "_on_dialogue_node_displayed"))
				if _dialogue_runner.has_signal("battle_triggered"):
					_dialogue_runner.connect("battle_triggered", Callable(self, "_on_dialogue_battle_triggered"))
				if _dialogue_runner.has_signal("cg_state_changed"):
					_dialogue_runner.connect("cg_state_changed", Callable(self, "_on_cg_state_changed"))

	if ResourceLoader.exists(PROLOGUE_COMPLETE_OVERLAY_PATH):
		var pc_scr := ResourceLoader.load(PROLOGUE_COMPLETE_OVERLAY_PATH) as Script
		if pc_scr != null:
			var pc_inst: Variant = pc_scr.new()
			if pc_inst is CanvasLayer:
				_complete_overlay = pc_inst as CanvasLayer
				_complete_overlay.name = "PrologueCompleteOverlay"
				add_child(_complete_overlay)
				if _complete_overlay.has_signal("return_to_town_requested"):
					_complete_overlay.connect("return_to_town_requested", Callable(self, "_on_complete_return_to_town"))
				if _complete_overlay.has_signal("return_to_title_requested"):
					_complete_overlay.connect("return_to_title_requested", Callable(self, "_on_complete_return_to_title"))

	_on_ui_scale_changed(GameState.ui_scale)


func _on_ui_scale_changed(new_scale: float) -> void:
	if _hud_layer != null:
		# Keep clean legible sizing without clipping viewport
		if _top_panel != null:
			_top_panel.scale = Vector2.ONE * clampf(new_scale * 0.84, 0.85, 1.35)


func _init_audio() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		var cur_bgm := str(am.call("get_current_bgm_key")) if am.has_method("get_current_bgm_key") else ""
		if cur_bgm != "field" and am.has_method("play_bgm"):
			am.call("play_bgm", "field", 0.70, false)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "field", 0.70)


func _apply_initial_stage_state() -> void:
	var stage := GameState.prologue_stage
	if stage == "p0_s03_grassland":
		GameState.prologue_stage = "p0_s04_mill_hall"
		stage = "p0_s04_mill_hall"

	if stage == "p0_s05_post_boss":
		GameState.set_story_flag("p0_s04_slime_done", true)
		GameState.set_story_flag("p0_s04_mural_done", true)
		GameState.set_story_flag("p0_s05_boss_defeated", true)
		_slime_intro_started = true
		_mural_dialogue_started = true
		_zone2_boss_intro_started = true
		_open_zone1_gate(true)
		_reveal_mural_moss(true)
		if _boss_guard_node != null:
			_boss_guard_node.visible = false
		if _boss_guard_collider != null:
			_boss_guard_collider.set_deferred("disabled", true)
		if _broken_gauge_prop != null:
			_broken_gauge_prop.visible = true
		if player != null:
			player.global_position = Vector3(0.0, 0.0, -7.2)
			player.set_facing_yaw(0.0)
		if _baron_actor != null:
			_baron_actor.position = Vector3(-1.35, 0.0, -5.8)
		if _lina_actor != null:
			_lina_actor.position = Vector3(1.35, 0.0, -5.8)
	elif stage == "prologue_cleared":
		_slime_intro_started = true
		_mural_dialogue_started = true
		_zone2_boss_intro_started = true
		_post_boss_dialogue_started = true
		_zone3_kai_started = true
		_open_zone1_gate(true)
		_open_zone2_gate(true)
		_reveal_mural_moss(true)
		if _boss_guard_node != null:
			_boss_guard_node.visible = false
		if _boss_guard_collider != null:
			_boss_guard_collider.set_deferred("disabled", true)
		if _kai_actor != null:
			_kai_actor.visible = false
	else:
		if bool(GameState.get_story_flag("p0_s04_mural_done", false)):
			_slime_intro_started = true
			_mural_dialogue_started = true
			_open_zone1_gate(true)
			_reveal_mural_moss(true)


func _schedule_initial_story_beat() -> void:
	await get_tree().create_timer(0.32).timeout
	if not is_inside_tree() or _dialogue_runner == null:
		return

	if GameState.prologue_stage == "p0_s05_post_boss" and not _post_boss_dialogue_started:
		_post_boss_dialogue_started = true
		_lock_player(true)
		_dialogue_runner.call("start_scene", "P0_S05", "P0_S05_014")
	elif GameState.prologue_stage == "p0_s04_mill_hall" and not bool(GameState.get_story_flag("p0_s04_slime_done", false)) and not _slime_intro_started:
		_slime_intro_started = true
		_lock_player(true)
		_dialogue_runner.call("start_scene", "P0_S04", "P0_S04_001", "P0_S04_016")


func _rebuild_actor_map() -> void:
	_actor_map.clear()
	if player != null and is_instance_valid(player):
		_actor_map["aren"] = player
	if _baron_actor != null and is_instance_valid(_baron_actor):
		_actor_map["baron"] = _baron_actor
	if _lina_actor != null and is_instance_valid(_lina_actor):
		_actor_map["lina"] = _lina_actor
	if _boss_guard_node != null and is_instance_valid(_boss_guard_node):
		_actor_map["ranger_captain"] = _boss_guard_node
	if _kai_actor != null and is_instance_valid(_kai_actor):
		_actor_map["kai"] = _kai_actor
	if _dialogue_runner != null and _dialogue_runner.has_method("bind_actors"):
		_dialogue_runner.call("bind_actors", _actor_map, _cam, player)


func _process(delta: float) -> void:
	for g in _gears_to_rotate:
		var gn := g["node"] as Node3D
		if gn != null:
			gn.rotate_object_local(Vector3.UP, float(g["speed"]) * delta)

	_update_camera_transform(delta)
	_update_party_follow(delta)
	_check_zone_triggers()
	_refresh_zone_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode in [KEY_E, KEY_SPACE, KEY_ENTER]):
		trigger_interact()


func trigger_interact() -> void:
	if _transitioning:
		return
	if _complete_overlay != null and _complete_overlay.has_method("is_open") and bool(_complete_overlay.call("is_open")):
		return
	if _dialogue_runner != null and _dialogue_runner.has_method("is_active") and bool(_dialogue_runner.call("is_active")):
		if _dialogue_runner.has_method("advance_or_confirm"):
			_dialogue_runner.call("advance_or_confirm")
		return

	if player == null:
		return
	if not bool(GameState.get_story_flag("p0_s04_mural_done", false)) and not _mural_dialogue_started:
		var dist_mural := Vector2(player.global_position.x - MURAL_WORLD_POS.x, player.global_position.z - MURAL_WORLD_POS.z).length()
		if dist_mural <= MURAL_INTERACT_RADIUS or (player.global_position.z <= 7.8 and dist_mural <= 4.4):
			_mural_dialogue_started = true
			_lock_player(true)
			player.face_toward_point(MURAL_WORLD_POS)
			_dialogue_runner.call("start_scene", "P0_S04", "P0_S04_016")


func _check_zone_triggers() -> void:
	if player == null or _transitioning or _is_dialogue_active():
		return
	var pz := player.global_position.z

	var new_zone := 1 if pz > 4.0 else (2 if pz > -12.0 else 3)
	if new_zone != _current_zone_idx:
		_current_zone_idx = new_zone

	if not _zone2_boss_intro_started and not bool(GameState.get_story_flag("p0_s05_boss_defeated", false)):
		if _zone1_gate_open and pz <= ZONE2_TRIGGER_Z:
			_zone2_boss_intro_started = true
			_lock_player(true)
			player.face_toward_point(_boss_guard_node.global_position if _boss_guard_node != null else Vector3(0.0, 0.0, -9.2))
			_dialogue_runner.call("start_scene", "P0_S05", "P0_S05_001")
			return

	if not _zone3_kai_started and not bool(GameState.get_story_flag("p0_s06_done", false)):
		if _zone2_gate_open and pz <= ZONE3_TRIGGER_Z:
			_zone3_kai_started = true
			_lock_player(true)
			player.face_toward_point(_kai_actor.global_position if _kai_actor != null else Vector3(0.0, 1.78, -23.4))
			_dialogue_runner.call("start_scene", "P0_S06", "P0_S06_001")


func _update_camera_transform(delta: float) -> void:
	if _cam == null or player == null:
		return
	var p_smooth: Vector3 = player.call("get_smooth_position") if player.has_method("get_smooth_position") else player.global_position
	var pitch_rad := deg_to_rad(absf(CAM_PITCH_DEG))
	var offset := Vector3(0.0, sin(pitch_rad) * CAM_DIST, cos(pitch_rad) * CAM_DIST)
	var follow_focus := Vector3(
		clampf(p_smooth.x * 0.42, -2.4, 2.4),
		1.10,
		clampf(p_smooth.z - 0.55, -24.2, 16.0)
	)
	var follow_pos := follow_focus + offset

	var z3_weight := 0.0
	if not bool(GameState.get_story_flag("p0_s06_done", false)):
		if _zone3_kai_started:
			z3_weight = 1.0
		elif p_smooth.z < -12.5:
			var t_z3 := clampf((-12.5 - p_smooth.z) / 4.7, 0.0, 1.0)
			z3_weight = t_z3 * t_z3 * (3.0 - 2.0 * t_z3)

	var z3_focus := Vector3(0.0, 1.85, -20.5)
	var z3_pos := Vector3(0.0, 4.95, -9.8)
	var focus := follow_focus.lerp(z3_focus, z3_weight)
	var desired_pos := follow_pos.lerp(z3_pos, z3_weight)

	if delta >= 0.99 or not _cam_initialized:
		_cam.global_position = desired_pos
		_cam_focus_cur = focus
		_cam_initialized = true
	else:
		var t := 1.0 - exp(-7.5 * delta)
		_cam.global_position = _cam.global_position.lerp(desired_pos, t)
		_cam_focus_cur = _cam_focus_cur.lerp(focus, t)
	_cam.look_at(_cam_focus_cur, Vector3.UP)


func _update_party_follow(delta: float) -> void:
	if player == null:
		return
	var exclude_rids: Array[RID] = []
	exclude_rids.append(player.get_rid())
	var follow_pairs := [
		{"node": _baron_actor, "ap": _baron_ap, "off": Vector3(-1.25, 0.0, 1.35)},
		{"node": _lina_actor, "ap": _lina_ap, "off": Vector3(1.25, 0.0, 1.35)},
	]
	for item in follow_pairs:
		var companion := item["node"] as Node3D
		var ap := item["ap"] as AnimationPlayer
		if companion == null or not companion.visible:
			continue
		var off: Vector3 = item["off"]
		var target := Vector3(
			clampf(player.global_position.x + off.x, -4.8, 4.8),
			0.0,
			clampf(player.global_position.z + off.z, -24.8, 17.2)
		)
		var funnel_div_z := 999.0
		for div_z: float in [4.0, -12.0]:
			var comp_near: bool = absf(companion.global_position.z - div_z) <= 3.2
			var player_near: bool = absf(player.global_position.z - div_z) <= 3.2
			var crosses_div: bool = (companion.global_position.z - div_z) * (target.z - div_z) < 0.0
			if comp_near or player_near or crosses_div:
				funnel_div_z = div_z
				break
		if funnel_div_z < 900.0:
			var side_sign := -1.0 if off.x < 0.0 else 1.0
			var cx := clampf(player.global_position.x, -0.5, 0.5)
			var doorway_x := clampf(cx + side_sign * 0.62, -1.15, 1.15)
			var comp_side := companion.global_position.z - funnel_div_z
			var tgt_side := target.z - funnel_div_z
			if (comp_side * tgt_side <= 0.0 or absf(comp_side) < 1.35) and absf(companion.global_position.x) > 1.12:
				var approach_z := funnel_div_z + (1.35 if comp_side >= 0.0 else -1.35)
				target = Vector3(doorway_x, 0.0, approach_z)
			else:
				target.x = doorway_x

		var diff := target - companion.global_position
		diff.y = 0.0
		var dist := diff.length()
		if dist > 0.25 and not _is_dialogue_active():
			var step := minf(dist, 5.2 * delta)
			var step_vec := diff.normalized() * step
			var prev_pos := companion.global_position
			var moved := _move_companion_with_slide(companion, step_vec, exclude_rids, funnel_div_z < 900.0)
			if moved:
				var actual_diff := companion.global_position - prev_pos
				actual_diff.y = 0.0
				var look_dir := actual_diff if actual_diff.length_squared() > 0.00001 else diff
				var desired_yaw := atan2(-look_dir.x, -look_dir.z)
				companion.rotation.y = lerp_angle(companion.rotation.y, desired_yaw, 1.0 - exp(-10.0 * delta))
				MaterialStylizer.play_anim(ap, "Walk", 0.12)
			else:
				MaterialStylizer.play_anim(ap, "Idle", 0.16)
		else:
			MaterialStylizer.play_anim(ap, "Idle", 0.16)


func _move_companion_with_slide(companion: Node3D, step_vec: Vector3, exclude_rids: Array[RID], near_divider: bool) -> bool:
	var world_3d := get_world_3d()
	if world_3d == null:
		companion.global_position += step_vec
		return true
	var space := world_3d.direct_space_state
	var from_pos := companion.global_position
	var cand_pos := from_pos + step_vec
	if _is_companion_pos_clear(space, from_pos, cand_pos, exclude_rids):
		companion.global_position = cand_pos
		return true
	# Blocked: slide along Z first (toward doorway), then X
	var cand_z := Vector3(from_pos.x, from_pos.y, cand_pos.z)
	if absf(step_vec.z) > 0.0005 and _is_companion_pos_clear(space, from_pos, cand_z, exclude_rids):
		companion.global_position = cand_z
		return true
	var cand_x := Vector3(cand_pos.x, from_pos.y, from_pos.z)
	if absf(step_vec.x) > 0.0005 and _is_companion_pos_clear(space, from_pos, cand_x, exclude_rids):
		companion.global_position = cand_x
		return true
	# Near a divider wall/pillar, gently slide laterally toward doorway center (x = 0)
	if near_divider and absf(from_pos.x) > 0.75:
		var inward_x := from_pos.x - signf(from_pos.x) * step_vec.length()
		var cand_in := Vector3(inward_x, from_pos.y, from_pos.z)
		if _is_companion_pos_clear(space, from_pos, cand_in, exclude_rids):
			companion.global_position = cand_in
			return true
	return false


func _is_companion_pos_clear(space: PhysicsDirectSpaceState3D, from_pos: Vector3, to_pos: Vector3, exclude_rids: Array[RID]) -> bool:
	var move_xz := Vector3(to_pos.x - from_pos.x, 0.0, to_pos.z - from_pos.z)
	var len_xz := move_xz.length()
	if len_xz < 0.0001:
		return true
	var dir_xz := move_xz / len_xz
	var ray_from := Vector3(from_pos.x, 0.85, from_pos.z)
	var ray_to := Vector3(to_pos.x, 0.85, to_pos.z) + dir_xz * 0.34
	var ray_q := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
	ray_q.exclude = exclude_rids
	if not space.intersect_ray(ray_q).is_empty():
		return false
	if _companion_probe_shape == null:
		_companion_probe_shape = SphereShape3D.new()
		_companion_probe_shape.radius = 0.28
	var cur_q := PhysicsShapeQueryParameters3D.new()
	cur_q.shape = _companion_probe_shape
	cur_q.transform = Transform3D(Basis.IDENTITY, Vector3(from_pos.x, 0.85, from_pos.z))
	cur_q.exclude = exclude_rids
	var cur_overlaps := not space.intersect_shape(cur_q, 1).is_empty()
	if not cur_overlaps:
		var nxt_q := PhysicsShapeQueryParameters3D.new()
		nxt_q.shape = _companion_probe_shape
		nxt_q.transform = Transform3D(Basis.IDENTITY, Vector3(to_pos.x, 0.85, to_pos.z))
		nxt_q.exclude = exclude_rids
		if not space.intersect_shape(nxt_q, 1).is_empty():
			return false
	return true


func _refresh_zone_hud() -> void:
	if _location_label == null or _status_label == null:
		return
	match _current_zone_idx:
		1:
			_location_label.text = "北风古磨坊 · 朽木大堂"
		2:
			_location_label.text = "北风古磨坊 · 齿轮大厅"
		_:
			_location_label.text = "北风古磨坊 · 竖井铁桥"

	if not bool(GameState.get_story_flag("p0_s04_mural_done", false)):
		_status_label.text = "靠近北墙青苔覆盖的浮雕壁画，按 [E/空格] 调查"
	elif not bool(GameState.get_story_flag("p0_s05_boss_defeated", false)):
		_status_label.text = "穿过开启的石门，前往齿轮大厅调查异响"
	elif not _zone2_gate_open:
		_status_label.text = "检查齿轮大厅残留的联邦压力表"
	elif not bool(GameState.get_story_flag("p0_s06_done", false)):
		_status_label.text = "穿行北侧铁门，深入竖井铁桥追踪袭击者"
	else:
		_status_label.text = "序章已通关 · 晨风镇风车已恢复正常运转"

	if _prompt_panel != null and _prompt_label != null:
		var show_mural_prompt := false
		if player != null and not _is_dialogue_active() and not bool(GameState.get_story_flag("p0_s04_mural_done", false)):
			var d := Vector2(player.global_position.x - MURAL_WORLD_POS.x, player.global_position.z - MURAL_WORLD_POS.z).length()
			if d <= MURAL_INTERACT_RADIUS:
				show_mural_prompt = true
				_prompt_label.text = "[E / 空格] 拂开青苔检查管风琴浮雕"
		_prompt_panel.visible = show_mural_prompt and (_top_panel == null or _top_panel.visible)


func _on_dialogue_node_displayed(scene_id: String, node_data: Dictionary) -> void:
	var nid := str(node_data.get("id", ""))
	var speaker_id := str(node_data.get("speaker_id", ""))
	var expr_idx := int(node_data.get("expr_idx", 0))
	if _actor_map.has(speaker_id):
		var actor := _actor_map[speaker_id] as Node3D
		if actor != null and is_instance_valid(actor):
			MaterialStylizer.set_face_expression(actor, expr_idx)

	if scene_id == "P0_S04":
		if nid == "P0_S04_007":
			_animate_slime_drop()
		elif nid == "P0_S04_009" or nid == "P0_S04_010":
			_animate_rock_bread_flatten()
		elif nid == "P0_S04_019":
			_reveal_mural_moss(false)
	elif scene_id == "P0_S06":
		if nid == "P0_S06_003":
			_trigger_kai_electrified_bolts()
		elif nid == "P0_S06_019" or nid == "P0_S06_020":
			_trigger_kai_smokebomb_escape()


func _animate_slime_drop() -> void:
	if _slime_actor == null:
		return
	_slime_actor.visible = true
	_slime_actor.scale = Vector3.ONE
	_slime_actor.position = Vector3(0.15, 4.4, 12.2)
	var tw := create_tween()
	tw.tween_property(_slime_actor, "position:y", 0.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_slime_actor, "scale", Vector3(1.25, 0.72, 1.25), 0.10)
	tw.tween_property(_slime_actor, "scale", Vector3.ONE, 0.16)
	_play_sfx("hit_heavy")


func _animate_rock_bread_flatten() -> void:
	if _thrown_bread == null or _slime_actor == null:
		return
	_thrown_bread.visible = true
	var start_pos := (_baron_actor.global_position if _baron_actor != null else Vector3(-1.3, 0.0, 15.6)) + Vector3(0.0, 1.4, 0.0)
	var end_pos := _slime_actor.global_position + Vector3(0.0, 0.25, 0.0)
	_thrown_bread.global_position = start_pos
	var tw := create_tween()
	tw.tween_property(_thrown_bread, "global_position", end_pos, 0.28).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_thrown_bread, "rotation_degrees:z", 540.0, 0.28)
	tw.tween_callback(func():
		_slime_flattened = true
		if is_instance_valid(_slime_actor):
			_slime_actor.scale = Vector3(1.65, 0.20, 1.65)
		_play_sfx("hit_heavy")
	)


func _reveal_mural_moss(instant: bool) -> void:
	_mural_moss_hidden = true
	if _mural_moss_overlay == null:
		return
	if instant:
		_mural_moss_overlay.visible = false
		return
	var tw := create_tween()
	tw.tween_property(_mural_moss_overlay, "position:y", -1.4, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if is_instance_valid(_mural_moss_overlay):
			_mural_moss_overlay.visible = false
	)


func _trigger_kai_electrified_bolts() -> void:
	if _kai_bolts_root != null:
		_kai_bolts_root.visible = true
	_play_sfx("magic_lightning")


func _trigger_kai_smokebomb_escape() -> void:
	if _kai_smoke_root != null:
		_kai_smoke_root.visible = true
		_kai_smoke_root.scale = Vector3(0.35, 0.35, 0.35)
		var tw := create_tween()
		tw.tween_property(_kai_smoke_root, "scale", Vector3(2.2, 2.2, 2.2), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			if is_instance_valid(_kai_actor):
				_kai_actor.visible = false
		)
	_play_sfx("hit_heavy")


func _on_dialogue_paused_at_stop_node(scene_id: String, stop_node_id: String) -> void:
	if scene_id == "P0_S04" and stop_node_id == "P0_S04_016":
		GameState.set_story_flag("p0_s04_slime_done", true)
		_lock_player(false)


func _on_dialogue_battle_triggered(scene_id: String, _trigger_node_id: String, _resume_node_id: String) -> void:
	if scene_id == "P0_S05" and not _transitioning:
		_transitioning = true
		_lock_player(true)
		GameState.active_encounter_id = "p0_s05_ranger_captain"
		GameState.prologue_stage = "p0_s05_gear_hall"
		GameState.transition_to_battle()


func _on_dialogue_scene_completed(scene_id: String) -> void:
	_lock_player(false)
	if scene_id == "P0_S04":
		GameState.set_story_flag("p0_s04_mural_done", true)
		GameState.add_key_item("风琴残雕拓片 Orph-...")
		_open_zone1_gate(false)
	elif scene_id == "P0_S05":
		GameState.set_story_flag("p0_s05_gauge_done", true)
		GameState.add_key_item("联邦爆表压力表 4-09")
		GameState.prologue_stage = "p0_s06_shaft"
		_open_zone2_gate(false)
	elif scene_id == "P0_S06":
		GameState.set_story_flag("p0_s06_done", true)
		GameState.prologue_stage = "prologue_cleared"
		GameState.save_prologue_clear("user://prologue_clear_save.json")
		_lock_player(true)
		if _complete_overlay != null and _complete_overlay.has_method("open_summary"):
			_complete_overlay.call("open_summary", GameState.story_flags, GameState.key_items, GameState.unlocked_cgs)


func _on_cg_state_changed(cg_id: String, active: bool) -> void:
	if active and not cg_id.is_empty():
		GameState.unlock_cg(cg_id)
	if _top_panel != null:
		_top_panel.visible = not active


func _on_cg_hud_toggled(hidden: bool) -> void:
	if _top_panel != null:
		var cg_vis := _event_cg_overlay != null and _event_cg_overlay.has_method("is_cg_visible") and bool(_event_cg_overlay.call("is_cg_visible"))
		_top_panel.visible = (not hidden) and (not cg_vis)
	if _prompt_panel != null and hidden:
		_prompt_panel.visible = false


func _on_complete_return_to_town() -> void:
	if _transitioning:
		return
	_transitioning = true
	GameState.town_spawn_mode = "south_entrance"
	GameState.transition_to_scene(GameState.TOWN_SCENE_PATH)


func _on_complete_return_to_title() -> void:
	if _transitioning:
		return
	_transitioning = true
	GameState.reset_campaign_state()
	GameState.transition_to_scene(GameState.TOWN_SCENE_PATH)


func _open_zone1_gate(instant: bool) -> void:
	_zone1_gate_open = true
	if _zone1_gate_collider != null:
		_zone1_gate_collider.set_deferred("disabled", true)
	if _zone1_gate_node != null:
		if instant:
			_zone1_gate_node.visible = false
		else:
			_play_sfx("door_open")
			var tw := create_tween()
			tw.tween_property(_zone1_gate_node, "position:y", -3.4, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func():
				if is_instance_valid(_zone1_gate_node):
					_zone1_gate_node.visible = false
			)


func _open_zone2_gate(instant: bool) -> void:
	_zone2_gate_open = true
	if _zone2_gate_collider != null:
		_zone2_gate_collider.set_deferred("disabled", true)
	if _zone2_gate_node != null:
		if instant:
			_zone2_gate_node.visible = false
		else:
			_play_sfx("door_open")
			var tw := create_tween()
			tw.tween_property(_zone2_gate_node, "position:y", -3.4, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func():
				if is_instance_valid(_zone2_gate_node):
					_zone2_gate_node.visible = false
			)


func _lock_player(locked: bool) -> void:
	if player != null:
		player.input_locked = locked
		if locked:
			player.demo_move_dir = Vector2.ZERO
			player.demo_sprint = false


func _is_dialogue_active() -> bool:
	return _dialogue_runner != null and _dialogue_runner.has_method("is_active") and bool(_dialogue_runner.call("is_active"))


func _play_sfx(sfx_key: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_key)


func _create_gear_wheel(gname: String, radius: float, teeth: int) -> Node3D:
	var root := Node3D.new()
	root.name = gname
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#6E6354")
	mat.metallic = 0.58
	mat.roughness = 0.45

	var rim := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.34
	cm.radial_segments = 18
	rim.mesh = cm
	rim.material_override = mat
	root.add_child(rim)

	for t in range(teeth):
		var ang := TAU * float(t) / float(teeth)
		var tooth := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.32, 0.38, 0.42)
		tooth.mesh = bm
		tooth.material_override = mat
		tooth.position = Vector3(cos(ang) * (radius + 0.14), 0.0, sin(ang) * (radius + 0.14))
		tooth.rotation.y = -ang
		root.add_child(tooth)
	return root


func _add_static_box_collider(parent: Node3D, col_name: String, pos: Vector3, size_v: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	var col := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = size_v
	col.shape = shp
	col.position = pos
	body.add_child(col)
	parent.add_child(body)


func _instantiate_glb(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	if res is PackedScene:
		var inst := (res as PackedScene).instantiate()
		if inst is Node3D:
			return inst as Node3D
	return null


func _place_stylized_prop(parent: Node3D, path: String, pos: Vector3, rot_deg: Vector3, scale_v: Vector3, preset: String, add_outline: bool) -> Node3D:
	var inst := _instantiate_glb(path)
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scale_v
	MaterialStylizer.stylize_node(inst, preset, add_outline)
	parent.add_child(inst)
	if _should_attach_prop_collider(path, pos):
		_attach_aabb_collider(inst, 0.06, 1.6)
	return inst


func _should_attach_prop_collider(path: String, pos: Vector3) -> bool:
	var fname := path.get_file().to_lower()
	if fname.begins_with("floor_tile_") or "torch_mounted" in fname:
		return false
	if pos.y > 1.8:
		return false
	return true


func _attach_aabb_collider(inst: Node3D, pad_shrink: float = 0.06, min_height: float = 1.6) -> void:
	if inst == null:
		return
	var full_aabb := _compute_prop_aabb(inst, 1e9)
	if full_aabb.size.x <= 0.02 or full_aabb.size.z <= 0.02:
		return
	var max_walk_local_y := 2.25 / maxf(absf(inst.scale.y), 0.25)
	var walk_aabb := _compute_prop_aabb(inst, max_walk_local_y)
	if walk_aabb.size.x <= 0.02 or walk_aabb.size.z <= 0.02:
		walk_aabb = full_aabb

	var s := Vector3(absf(inst.scale.x), absf(inst.scale.y), absf(inst.scale.z))
	var box_w := maxf(0.18, walk_aabb.size.x * s.x - pad_shrink)
	var box_d := maxf(0.18, walk_aabb.size.z * s.z - pad_shrink)
	var box_h := maxf(min_height, full_aabb.size.y * s.y)
	var center_xz := walk_aabb.get_center() * inst.scale
	var bottom_y := minf(full_aabb.position.y * inst.scale.y, full_aabb.end.y * inst.scale.y)

	var body := StaticBody3D.new()
	body.name = "%s_Collider" % inst.name
	var col := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = Vector3(box_w, box_h, box_d)
	col.shape = shp
	body.add_child(col)

	var parent := inst.get_parent()
	if parent != null:
		body.position = inst.position
		body.rotation = inst.rotation
		body.scale = Vector3.ONE
		col.position = Vector3(center_xz.x, bottom_y + box_h * 0.5, center_xz.z)
		parent.add_child(body)
	else:
		col.position = Vector3(
			center_xz.x / maxf(s.x, 0.001),
			(bottom_y + box_h * 0.5) / maxf(s.y, 0.001),
			center_xz.z / maxf(s.z, 0.001)
		)
		inst.add_child(body)


func _compute_prop_aabb(root: Node3D, max_local_y: float = 1e9) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var cur: Node = pair[0]
		var xf: Transform3D = pair[1]
		if cur != root and cur is Node3D:
			xf = xf * (cur as Node3D).transform
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				if max_local_y > 1e6:
					var taabb := xf * mi.mesh.get_aabb()
					if not has_any:
						result = taabb
						has_any = true
					else:
						result = result.merge(taabb)
				else:
					for s_idx in range(mi.mesh.get_surface_count()):
						var arrays := mi.mesh.surface_get_arrays(s_idx)
						if arrays.size() <= Mesh.ARRAY_VERTEX:
							continue
						var verts = arrays[Mesh.ARRAY_VERTEX]
						if verts is PackedVector3Array:
							for v in (verts as PackedVector3Array):
								var lv := xf * v
								if lv.y <= max_local_y:
									if not has_any:
										result = AABB(lv, Vector3.ZERO)
										has_any = true
									else:
										result = result.expand(lv)
		for ch in cur.get_children():
			stack.append([ch, xf])
	return result


func _attach_actor_contact_shadow(actor_root: Node3D, radius: float = 0.44, opacity: float = 0.36) -> void:
	if actor_root == null:
		return
	var ms_script: Script = MaterialStylizer
	if ms_script != null and ms_script.has_method("attach_contact_shadow_disc"):
		ms_script.call("attach_contact_shadow_disc", actor_root, radius, opacity)


func _instantiate_character_model(path: String, target_height: float, face_neg_z: bool) -> Node3D:
	var inst := _instantiate_glb(path)
	if inst == null:
		return null
	var pivot := Node3D.new()
	pivot.name = "ModelPivot"
	pivot.add_child(inst)
	if face_neg_z:
		inst.rotation_degrees.y = 180.0
	var aabb := _compute_aabb(inst)
	if aabb.size.y > 0.05:
		var sc := clampf(target_height / aabb.size.y, 0.25, 2.2)
		inst.scale = Vector3.ONE * sc
		inst.position.y = -aabb.position.y * sc
	MaterialStylizer.stylize_node(pivot, "character", true)
	return pivot


func _compute_aabb(root: Node3D) -> AABB:
	var combined := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var maabb := mi.get_aabb()
			if first:
				combined = maabb
				first = false
			else:
				combined = combined.merge(maabb)
		for ch in cur.get_children():
			stack.append(ch)
	return combined


func _add_fallback_mesh(parent: Node3D, pos: Vector3, size_v: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size_v
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func get_dialogue_runner() -> CanvasLayer:
	return _dialogue_runner


func get_event_cg_overlay() -> CanvasLayer:
	return _event_cg_overlay


func get_complete_overlay() -> CanvasLayer:
	return _complete_overlay


func get_verifier_actors() -> Array[Node3D]:
	var actors: Array[Node3D] = []
	if player != null and is_instance_valid(player):
		actors.append(player)
	if _baron_actor != null and is_instance_valid(_baron_actor):
		actors.append(_baron_actor)
	if _lina_actor != null and is_instance_valid(_lina_actor):
		actors.append(_lina_actor)
	return actors


func get_prologue_debug_state() -> Dictionary:
	return {
		"story_mode": GameState.story_mode,
		"prologue_stage": GameState.prologue_stage,
		"current_zone": _current_zone_idx,
		"mural_pos": MURAL_WORLD_POS,
		"zone1_gate_open": _zone1_gate_open,
		"zone2_gate_open": _zone2_gate_open,
		"slime_flattened": _slime_flattened,
		"mural_moss_hidden": _mural_moss_hidden,
		"boss_guard_visible": _boss_guard_node != null and _boss_guard_node.visible,
		"kai_visible": _kai_actor != null and _kai_actor.visible,
		"player_pos": player.global_position if player != null else Vector3.ZERO,
		"dialogue_active": _is_dialogue_active(),
		"complete_overlay_open": _complete_overlay != null and _complete_overlay.has_method("is_open") and bool(_complete_overlay.call("is_open")),
		"story_flags": GameState.story_flags.duplicate(true),
		"key_items": GameState.key_items.duplicate(),
		"unlocked_cgs": GameState.unlocked_cgs.duplicate(),
	}
