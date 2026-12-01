extends R34WindbellCityScene
class_name R35WindbellCityScene

## Round 35 Windbell Resonance Real-Time Combat, 8-Slot Modular Growth,
## Calibrated 3D Proportions, Non-Forced Combat Camera & Bright Sunlit B+ UI Scene.
## Supported CLI user args (`-- <args>`):
##   --r35-mode=play              Interactive playable 4-tier city + harbor bazaar + north outskirts (default)
##   --r35-mode=capture_showcase  Capture 16 x 1920x1080 real GPU showcase panels
##   --r35-mode=verify_gate       Run strict R35 1080p RTX 3060 GPU hard gates (`real_play_gate_r35.json`)

const R35_MATS_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_materials.gd"
const R35_PLAYER_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_player_controller.gd"
const R35_HUD_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_ui_hud.gd"
const R35_MONSTER_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_outskirts_monster_manager.gd"
const R35_RPG_STATE_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_rpg_state.gd"
const R35_UI_THEME_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_ui_theme.gd"
const R35_COMBAT_VFX_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_combat_vfx.gd"
const R35_COMBAT_ENGINE_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_combat_engine.gd"
const R35_GROWTH_MENU_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_growth_menu_ui.gd"
const R35_TOWN_SERVICES_SCRIPT_PATH: String = "res://scripts/round35_xc_systems/r35_town_services_ui.gd"

const R35_CHEST_ITEM_POOL: Array[String] = [
	"item_hi_potion",
	"item_flame_flask",
	"item_pouch_harbor_skewer",
	"item_mat_iron_ore",
	"item_gale_bomb",
	"item_sea_breeze_tea",
	"item_mat_wind_crystal",
	"item_gold_honey_elixir",
	"item_thunder_chime",
	"item_revive_bell",
]

const R35_CHEST_EQ_POOL: Array[String] = [
	"eq_acc_gale_feather",
	"eq_acc_ruby_brooch",
	"eq_wpn_windwatch_sword",
	"eq_off_windwatch_shield",
	"eq_acc_seabreeze_ring",
	"eq_hand_iron_vanguard",
	"eq_feet_steel_sabatons",
	"eq_acc_jade_windbell",
]

var rpg_state: R35RPGState = null
var ui_theme: RefCounted = null
var combat_vfx: R35CombatVfx = null
var combat_engine: R35CombatEngine = null
var growth_menu_ui: CanvasLayer = null
var town_services_ui: CanvasLayer = null

var _r35_prev_in_combat: bool = false
var _suppress_live_combat_triggers: bool = false
var _running_inherited_g1_gate: bool = false
var _last_combat_result: Dictionary = {}
var _combat_victory_modal_open: bool = false
var _r35_encounter_seq: int = 0


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title("晨风镇物语 · Round 35 异度共鸣实时战斗 · 8槽养成与海风琉璃界面")

	if DisplayServer.get_name() != "headless":
		if _mode in ["capture_showcase", "verify_gate", "g4_only"]:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1920, 1080))
			DisplayServer.window_set_position(Vector2i(0, 0))
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			get_window().size = Vector2i(1920, 1080)

	_build_city()

	match _mode:
		"capture_showcase":
			await _run_capture_showcase()
		"verify_gate":
			await _run_verify_gate()
		"g4_only":
			await _run_g4_only()
		_:
			_set_playable_active(true, true)
			await _wait_frames(18, 6)
			var pb_play: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
			if pb_play != null and is_instance_valid(pb_play):
				pb_play.visible = false
				pb_play.queue_free()


func _parse_args() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--r35-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r34-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r33-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()


# ---------------------------------------------------------------------------
# World + R35 Systems Construction
# ---------------------------------------------------------------------------
func _build_city() -> void:
	kit_script = ResourceLoader.load(R34_KIT_SCRIPT_PATH) as GDScript
	var mats_scr: GDScript = ResourceLoader.load(R35_MATS_SCRIPT_PATH) as GDScript
	if mats_scr == null:
		mats_scr = ResourceLoader.load(R34_MATS_SCRIPT_PATH) as GDScript
	if mats_scr != null:
		mats = mats_scr.new()

	lighting_rig = _inst_script(R34_RIG_SCRIPT_PATH, "R34LightingRig") as Node3D
	if lighting_rig != null:
		add_child(lighting_rig)
		if lighting_rig.has_method("setup_rig"):
			lighting_rig.call("setup_rig", hero_cam, mats)
		_disable_multimesh_interp(lighting_rig)
		var bird_init: Node3D = lighting_rig.get("_bird_mmi") as Node3D
		if bird_init != null and is_instance_valid(bird_init):
			bird_init.position.y += 16.0

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_exterior_root = Node3D.new()
	_exterior_root.name = "ExteriorTownRoot"
	_world_root.add_child(_exterior_root)

	_actors_root = Node3D.new()
	_actors_root.name = "ActorsRoot"
	add_child(_actors_root)

	var chunk_sz: float = maxf(120.0, float(_contract.get("batch_chunk_size_m", 120.0)))
	if mats != null and mats.has_method("begin_batch"):
		mats.call("begin_batch", _exterior_root, chunk_sz)

	terrain_builder = _inst_script(R34_TERRAIN_SCRIPT_PATH, "R34TieredTerrainBuilder") as Node
	if terrain_builder != null:
		_exterior_root.add_child(terrain_builder)
		if terrain_builder.has_method("setup"):
			terrain_builder.call("setup", _exterior_root, mats, _contract)
		if terrain_builder.has_method("build_all"):
			terrain_builder.call("build_all")
		elif terrain_builder.has_method("build"):
			terrain_builder.call("build", _exterior_root, mats, _contract)

	harbor_market_builder = _inst_script(R34_HARBOR_SCRIPT_PATH, "R34HarborMarketBuilder") as Node
	if harbor_market_builder != null:
		_exterior_root.add_child(harbor_market_builder)
		if harbor_market_builder.has_method("setup"):
			harbor_market_builder.call("setup", _exterior_root, mats, _contract)
		if harbor_market_builder.has_method("build_all"):
			harbor_market_builder.call("build_all")

	outskirts_builder = _inst_script(R34_OUTSKIRTS_SCRIPT_PATH, "R34OutskirtsBuilder") as Node
	if outskirts_builder != null:
		_exterior_root.add_child(outskirts_builder)
		if outskirts_builder.has_method("setup"):
			outskirts_builder.call("setup", _exterior_root, mats, _contract)
		if outskirts_builder.has_method("build_all"):
			outskirts_builder.call("build_all")

	mid_builder = _inst_script(R34_MID_SCRIPT_PATH, "R33MidInteriorsBuilder") as Node
	if mid_builder != null:
		_exterior_root.add_child(mid_builder)
		if mid_builder.has_method("setup"):
			mid_builder.call("setup", _exterior_root, mats, _contract)
		if mid_builder.has_method("build_all"):
			mid_builder.call("build_all")

	upper_builder = _inst_script(R34_UPPER_SCRIPT_PATH, "R33UpperInteriorsBuilder") as Node
	if upper_builder != null:
		_exterior_root.add_child(upper_builder)
		if upper_builder.has_method("setup"):
			upper_builder.call("setup", _exterior_root, mats, _contract)
		if upper_builder.has_method("build_all"):
			upper_builder.call("build_all")

	_cache_step_animation_arg_counts()
	_index_buildings_and_chests()
	_index_and_prepare_attached_skybridges()
	_prepare_foliage_no_batch(_exterior_root)

	if _mode == "verify_gate":
		_set_all_buildings_full_visibility_for_audit(true)
		if outskirts_builder != null and outskirts_builder.has_method("update_distance_culling"):
			outskirts_builder.call("update_distance_culling", Vector3(0.0, 9.0, -180.0))
		_pre_batch_audit_items_cache = _collect_builder_audit_items()
		var pre_meshes: Array[Dictionary] = _collect_pre_batch_meshes(_world_root)
		_pre_batch_door_tex_hits = _scan_pre_batch_door_oak_arched(_world_root)
		_pre_batch_wall_stretch_hits = _scan_wall_stretch_nodes()
		_pre_batch_audit_cache = _run_pre_batch_stairs_and_zfight_v2(_world_root, pre_meshes)
		_pre_batch_col_cands = _build_collision_candidates(pre_meshes)

	if mats != null and mats.has_method("flush_batch"):
		var fb: Variant = mats.call("flush_batch")
		if fb is Dictionary:
			_batch_stats = fb as Dictionary
			print("[R35 BATCH] %s" % JSON.stringify(_batch_stats))

	_batch_static_foliage_to_multimesh(_exterior_root)
	_disable_tiny_interior_prop_shadows_in_buildings()
	_batch_per_building_cutaway_groups()
	_batch_attached_skybridges()
	_enforce_zero_dither_culling(_world_root)
	_disable_multimesh_interp(_world_root)
	_setup_terrain_occlusion_culling()

	if not _contract.has("default_spawn"):
		_contract["default_spawn"] = {"pos": [2.8, 18.0, 44.5], "yaw": 180.0, "cam_yaw": 0.0}

	# --- R35 Core State & Theme ---
	var rpg_scr: GDScript = ResourceLoader.load(R35_RPG_STATE_SCRIPT_PATH) as GDScript
	if rpg_scr != null:
		rpg_state = rpg_scr.new() as R35RPGState
		if rpg_state != null:
			rpg_state.name = "R35RPGState"
			add_child(rpg_state)
			rpg_state.setup()

	var theme_scr: GDScript = ResourceLoader.load(R35_UI_THEME_SCRIPT_PATH) as GDScript
	if theme_scr != null:
		var th_v: Variant = theme_scr.new()
		if th_v is RefCounted:
			ui_theme = th_v as RefCounted

	# --- R35 Player Controller (Non-Forced Combat Camera!) ---
	player_ctrl = _inst_script(R35_PLAYER_SCRIPT_PATH, "R35PlayerController") as R30PlayerController
	if player_ctrl == null:
		player_ctrl = _inst_script(R34_PLAYER_SCRIPT_PATH, "R34PlayerController") as R30PlayerController
	if player_ctrl != null:
		_actors_root.add_child(player_ctrl)
		player_ctrl.setup(_actors_root, mats, lighting_rig, _contract)
		player_ctrl.set("force_3d_on_combat", false)
		_sync_party_visuals_from_state()

	# --- R35 Bright Sunlit B+ HUD ---
	ui_hud = _inst_script(R35_HUD_SCRIPT_PATH, "R35UIHud") as R30UIHud
	if ui_hud == null:
		ui_hud = _inst_script(R34_HUD_SCRIPT_PATH, "R34UIHud") as R30UIHud
	if ui_hud != null:
		add_child(ui_hud)

	# --- R26 Town Interaction Manager (Morris [1,0,2,1] & Mia [1,0,2,3] locked!) ---
	interaction_mgr = R26InteractionManager.new()
	interaction_mgr.name = "R26InteractionManager"
	_actors_root.add_child(interaction_mgr)
	interaction_mgr.setup(_actors_root, mats, player_ctrl, {
		"tier0": upper_builder,
		"tier1": harbor_market_builder,
		"tier2": terrain_builder,
		"tavern": mid_builder,
		"tier3": outskirts_builder,
	}, ui_hud)
	interaction_mgr.elevator_call_anchors.clear()
	_index_space_scoped_interactions()

	if player_ctrl != null:
		player_ctrl.bind_ui_hud(ui_hud)
		if interaction_mgr != null and player_ctrl.is_connected("interact_pressed", Callable(interaction_mgr, "_on_interact_pressed")):
			player_ctrl.disconnect("interact_pressed", Callable(interaction_mgr, "_on_interact_pressed"))
		if interaction_mgr != null and player_ctrl.is_connected("bag_pressed", Callable(interaction_mgr, "_on_bag_pressed")):
			player_ctrl.disconnect("bag_pressed", Callable(interaction_mgr, "_on_bag_pressed"))
		if not player_ctrl.is_connected("interact_pressed", Callable(self, "_on_scene_interact_pressed")):
			player_ctrl.connect("interact_pressed", Callable(self, "_on_scene_interact_pressed"))
		if not player_ctrl.is_connected("bag_pressed", Callable(self, "_on_r35_bag_pressed")):
			player_ctrl.connect("bag_pressed", Callable(self, "_on_r35_bag_pressed"))
		if player_ctrl.has_signal("camera_mode_changed") and not player_ctrl.is_connected("camera_mode_changed", Callable(self, "_on_camera_mode_changed")):
			player_ctrl.connect("camera_mode_changed", Callable(self, "_on_camera_mode_changed"))

	if ui_hud != null and interaction_mgr != null:
		if ui_hud.is_connected("bag_requested", Callable(interaction_mgr, "_on_bag_pressed")):
			ui_hud.disconnect("bag_requested", Callable(interaction_mgr, "_on_bag_pressed"))
		if ui_hud.has_signal("bag_requested") and not ui_hud.is_connected("bag_requested", Callable(self, "_on_r35_bag_pressed")):
			ui_hud.connect("bag_requested", Callable(self, "_on_r35_bag_pressed"))

	# --- R35 Calibrated Outskirts Monster Manager (10 monsters incl. Lv.9 Ruin Knight) ---
	monster_mgr = _inst_script(R35_MONSTER_SCRIPT_PATH, "R35OutskirtsMonsterManager") as Node
	if monster_mgr == null:
		monster_mgr = _inst_script(R34_MONSTER_SCRIPT_PATH, "R34OutskirtsMonsterManager") as Node
	if monster_mgr != null:
		_actors_root.add_child(monster_mgr)
		monster_mgr.set("r35_live_combat_bridge", true)
		if monster_mgr.has_method("setup"):
			monster_mgr.call("setup", _actors_root, mats, player_ctrl, outskirts_builder, ui_hud)
		if monster_mgr.has_signal("encounter_triggered") and not monster_mgr.is_connected("encounter_triggered", Callable(self, "_on_monster_encounter_triggered")):
			monster_mgr.connect("encounter_triggered", Callable(self, "_on_monster_encounter_triggered"))

	# --- R35 Combat VFX & Windbell Resonance Combat Engine ---
	var vfx_scr: GDScript = ResourceLoader.load(R35_COMBAT_VFX_SCRIPT_PATH) as GDScript
	if vfx_scr != null:
		combat_vfx = vfx_scr.new() as R35CombatVfx
		if combat_vfx != null:
			combat_vfx.name = "R35CombatVfx"
			combat_vfx.setup(_world_root)
			combat_vfx.visible = false

	var eng_scr: GDScript = ResourceLoader.load(R35_COMBAT_ENGINE_SCRIPT_PATH) as GDScript
	if eng_scr != null:
		combat_engine = eng_scr.new() as R35CombatEngine
		if combat_engine != null:
			combat_engine.name = "R35CombatEngine"
			add_child(combat_engine)
			combat_engine.setup(rpg_state, player_ctrl, combat_vfx, _world_root)
			if combat_engine.has_method("set_monster_manager") and monster_mgr != null:
				combat_engine.call("set_monster_manager", monster_mgr)
			_connect_combat_engine_signals()

	# --- R35 Growth Menu UI & Town Services UI ---
	var gm_scr: GDScript = ResourceLoader.load(R35_GROWTH_MENU_SCRIPT_PATH) as GDScript
	if gm_scr != null:
		growth_menu_ui = gm_scr.new() as CanvasLayer
		if growth_menu_ui != null:
			growth_menu_ui.name = "R35GrowthMenuUI"
			add_child(growth_menu_ui)
			if growth_menu_ui.has_method("setup"):
				growth_menu_ui.call("setup", rpg_state, ui_theme)
			_connect_growth_menu_signals()
			growth_menu_ui.set_process(false)

	var ts_scr: GDScript = ResourceLoader.load(R35_TOWN_SERVICES_SCRIPT_PATH) as GDScript
	if ts_scr != null:
		town_services_ui = ts_scr.new() as CanvasLayer
		if ts_scr != null and town_services_ui != null:
			town_services_ui.name = "R35TownServicesUI"
			add_child(town_services_ui)
			if town_services_ui.has_method("setup"):
				town_services_ui.call("setup", rpg_state, ui_theme)
			_connect_town_services_signals()
			town_services_ui.set_process(false)

	_connect_rpg_state_signals()
	_bind_r35_hud()

	_strengthen_actor_contact_shadows(_actors_root)
	_setup_minimap_viewport_cache()
	_init_exterior_light_cache()
	_step_seamless_buildings_and_chests(0.0, true)
	_prebind_frame0_pipelines()


func _collect_unique_vfx_pipeline_materials(root: Node, out_mats: Array[Material]) -> void:
	if root == null:
		return
	var seen_sigs: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi: MeshInstance3D = cur as MeshInstance3D
			var cands: Array[Material] = []
			if mi.material_override != null:
				cands.append(mi.material_override)
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var m_s: Material = mi.get_surface_override_material(si)
					if m_s == null:
						m_s = mi.mesh.surface_get_material(si)
					if m_s != null:
						cands.append(m_s)
			for m_cand: Material in cands:
				var sig: String = ""
				if m_cand is StandardMaterial3D:
					var sm: StandardMaterial3D = m_cand as StandardMaterial3D
					sig = "STD:%d|%d|%d|%d|%d|%d|%d|%d|%d" % [
						int(sm.blend_mode),
						sm.render_priority,
						int(sm.shading_mode),
						int(sm.transparency),
						int(sm.cull_mode),
						int(sm.depth_draw_mode),
						1 if sm.no_depth_test else 0,
						1 if sm.emission_enabled else 0,
						1 if sm.albedo_texture != null else 0,
					]
				elif m_cand is ShaderMaterial:
					var shm: ShaderMaterial = m_cand as ShaderMaterial
					var sid: int = shm.shader.get_rid().get_id() if shm.shader != null else shm.get_rid().get_id()
					sig = "SHM:%d|%d" % [sid, shm.render_priority]
				else:
					sig = "MAT:%d" % m_cand.get_rid().get_id()
				if not seen_sigs.has(sig):
					seen_sigs[sig] = true
					out_mats.append(m_cand)


func _prebind_frame0_pipelines() -> void:
	super._prebind_frame0_pipelines()
	var pb: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb == null:
		return
	var r35_mats: Array[Material] = []
	if combat_vfx != null:
		_collect_unique_vfx_pipeline_materials(combat_vfx, r35_mats)
	if not r35_mats.is_empty():
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(Vector3(-0.001, 0.0, 0.0))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(Vector3(0.001, 0.0, 0.0))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5, 0.0))
		st.add_vertex(Vector3(0.0, 0.002, 0.0))
		var micro: ArrayMesh = st.commit()
		var surf_arr: Array = micro.surface_get_arrays(0)
		var comb: ArrayMesh = ArrayMesh.new()
		for mi: int in range(r35_mats.size()):
			comb.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
			comb.surface_set_material(mi, r35_mats[mi])
		var vfx_mi: MeshInstance3D = MeshInstance3D.new()
		vfx_mi.name = "PrebindR35CombatVfx"
		vfx_mi.mesh = comb
		vfx_mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
		vfx_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		pb.add_child(vfx_mi)

	var l3d: Label3D = Label3D.new()
	l3d.name = "PrebindR35Label3D"
	l3d.text = "预"
	l3d.font_size = 24
	l3d.pixel_size = 0.0005
	l3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l3d.outline_size = 10
	l3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ui_theme != null:
		var fn: Font = ui_theme.get("font_ui") as Font
		if fn != null:
			l3d.font = fn
	pb.add_child(l3d)


func _bind_r35_hud() -> void:
	if ui_hud == null:
		return
	if ui_hud.has_method("bind_r35_systems"):
		ui_hud.call("bind_r35_systems", rpg_state, combat_engine, ui_theme)
	if ui_hud.has_method("set_chest_progress"):
		ui_hud.call("set_chest_progress", _count_opened_chests(), _chests.size())
	if ui_hud.has_method("set_chest_markers"):
		ui_hud.call("set_chest_markers", _chests)
	if ui_hud.has_method("set_monster_markers") and monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
		ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
	if ui_hud.has_method("set_auto_3d_interior_badge") and player_ctrl != null and player_ctrl.has_method("is_auto_3d_interior"):
		ui_hud.call("set_auto_3d_interior_badge", bool(player_ctrl.call("is_auto_3d_interior")))
	_connect_hud_r35_signals()


func _connect_rpg_state_signals() -> void:
	if rpg_state == null:
		return
	if rpg_state.has_signal("toast_requested") and not rpg_state.is_connected("toast_requested", Callable(self, "_on_r35_toast_requested")):
		rpg_state.connect("toast_requested", Callable(self, "_on_r35_toast_requested"))
	if rpg_state.has_signal("state_changed") and not rpg_state.is_connected("state_changed", Callable(self, "_on_r35_state_changed")):
		rpg_state.connect("state_changed", Callable(self, "_on_r35_state_changed"))
	if rpg_state.has_signal("hero_leveled_up") and not rpg_state.is_connected("hero_leveled_up", Callable(self, "_on_r35_hero_leveled_up")):
		rpg_state.connect("hero_leveled_up", Callable(self, "_on_r35_hero_leveled_up"))


func _connect_combat_engine_signals() -> void:
	if combat_engine == null:
		return
	if not combat_engine.is_connected("combat_started", Callable(self, "_on_r35_combat_started")):
		combat_engine.connect("combat_started", Callable(self, "_on_r35_combat_started"))
	if not combat_engine.is_connected("combat_ended", Callable(self, "_on_r35_combat_ended")):
		combat_engine.connect("combat_ended", Callable(self, "_on_r35_combat_ended"))
	if not combat_engine.is_connected("combat_callout", Callable(self, "_on_r35_combat_callout")):
		combat_engine.connect("combat_callout", Callable(self, "_on_r35_combat_callout"))
	if not combat_engine.is_connected("chain_attack_state_changed", Callable(self, "_on_r35_chain_attack_state_changed")):
		combat_engine.connect("chain_attack_state_changed", Callable(self, "_on_r35_chain_attack_state_changed"))


func _connect_hud_r35_signals() -> void:
	if ui_hud == null:
		return
	var sig_pairs: Array[Array] = [
		["open_growth_menu_requested", "_on_open_growth_menu_requested"],
		["quick_item_triggered", "_on_hud_quick_item_triggered"],
		["combat_art_clicked", "_on_hud_combat_art_clicked"],
		["combat_dodge_clicked", "_on_hud_combat_dodge_clicked"],
		["combat_guard_clicked", "_on_hud_combat_guard_clicked"],
		["combat_concert_clicked", "_on_hud_combat_concert_clicked"],
		["combat_assist_clicked", "_on_hud_combat_assist_clicked"],
		["combat_chain_art_selected", "_on_hud_combat_chain_art_selected"],
		["combat_leader_switch_clicked", "_on_hud_combat_leader_switch_clicked"],
		["victory_dismissed", "_on_hud_victory_dismissed"],
	]
	for sp: Array in sig_pairs:
		var sname: String = str(sp[0])
		var mname: String = str(sp[1])
		if ui_hud.has_signal(sname) and not ui_hud.is_connected(sname, Callable(self, mname)):
			ui_hud.connect(sname, Callable(self, mname))


func _connect_growth_menu_signals() -> void:
	if growth_menu_ui == null:
		return
	if growth_menu_ui.has_signal("menu_closed") and not growth_menu_ui.is_connected("menu_closed", Callable(self, "_on_r35_modal_closed")):
		growth_menu_ui.connect("menu_closed", Callable(self, "_on_r35_modal_closed"))
	if growth_menu_ui.has_signal("squad_changed") and not growth_menu_ui.is_connected("squad_changed", Callable(self, "_on_r35_squad_changed")):
		growth_menu_ui.connect("squad_changed", Callable(self, "_on_r35_squad_changed"))
	if growth_menu_ui.has_signal("save_loaded") and not growth_menu_ui.is_connected("save_loaded", Callable(self, "_on_r35_save_loaded")):
		growth_menu_ui.connect("save_loaded", Callable(self, "_on_r35_save_loaded"))


func _connect_town_services_signals() -> void:
	if town_services_ui == null:
		return
	if town_services_ui.has_signal("service_closed") and not town_services_ui.is_connected("service_closed", Callable(self, "_on_r35_modal_closed")):
		town_services_ui.connect("service_closed", Callable(self, "_on_r35_modal_closed"))
	if town_services_ui.has_signal("service_action_completed") and not town_services_ui.is_connected("service_action_completed", Callable(self, "_on_r35_service_action_completed")):
		town_services_ui.connect("service_action_completed", Callable(self, "_on_r35_service_action_completed"))


# ---------------------------------------------------------------------------
# Party Visuals, Signal Callbacks & Chest Reward Wiring
# ---------------------------------------------------------------------------
func _sync_party_visuals_from_state() -> void:
	if player_ctrl == null or rpg_state == null:
		return
	if not player_ctrl.has_method("sync_active_party_visuals"):
		return
	var squad: Array[String] = rpg_state.get_active_squad()
	var leader_id: String = rpg_state.get_leader_id()
	if not squad.has(leader_id) and not squad.is_empty():
		leader_id = squad[0]
		rpg_state.set_leader(leader_id)
	var comp_ids: Array[String] = []
	for hid: String in squad:
		if hid != leader_id:
			comp_ids.append(hid)
	player_ctrl.call("sync_active_party_visuals", leader_id, comp_ids)


func _on_r35_toast_requested(text: String, _kind: String) -> void:
	if ui_hud != null and ui_hud.has_method("show_toast") and _playable_active:
		ui_hud.call("show_toast", text, 2.6)


func _on_r35_state_changed(section: String) -> void:
	if section in ["party", "squad", "save"]:
		_sync_party_visuals_from_state()
	if ui_hud != null:
		if ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		if ui_hud.has_method("refresh_r35_explore_hud"):
			ui_hud.call("refresh_r35_explore_hud")


func _on_r35_hero_leveled_up(hero_id: String, new_level: int, _gains: Dictionary) -> void:
	if rpg_state != null and ui_hud != null and ui_hud.has_method("show_toast") and _playable_active:
		var rec: Dictionary = rpg_state.get_hero_record(hero_id)
		var nm: String = str(rec.get("name_zh", hero_id))
		ui_hud.call("show_toast", "%s 升至 Lv.%d！" % [nm, new_level], 2.8)


func _on_r35_squad_changed() -> void:
	_sync_party_visuals_from_state()
	if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")


func _on_r35_save_loaded() -> void:
	_sync_party_visuals_from_state()
	if rpg_state != null:
		var opened_map: Dictionary = rpg_state.get_opened_chests()
		for cd: Dictionary in _chests:
			var cid: String = str(cd.get("id", ""))
			if bool(opened_map.get(cid, false)) and not bool(cd.get("opened", false)):
				cd["opened"] = true
				var owner_b: Node = _chest_owner_by_id.get(cid, terrain_builder) as Node
				if owner_b != null and owner_b.has_method("force_open_instant"):
					owner_b.call("force_open_instant", cid)
		if ui_hud != null:
			if ui_hud.has_method("set_chest_progress"):
				ui_hud.call("set_chest_progress", _count_opened_chests(), _chests.size())
			if ui_hud.has_method("set_chest_markers"):
				ui_hud.call("set_chest_markers", _chests)
			_tick_minimap_viewport_cache(0.0, true)
	if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")


func _on_r35_service_action_completed(_info: Dictionary) -> void:
	if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")


func _on_r35_bag_pressed() -> void:
	if not _playable_active or _is_in_combat():
		return
	if _is_town_service_open():
		return
	if _is_growth_menu_open():
		close_growth_menu()
	else:
		open_growth_menu("items")


func _on_open_growth_menu_requested(tab_id: String = "overview") -> void:
	if not _playable_active or _is_in_combat():
		return
	open_growth_menu(tab_id)


func open_growth_menu(tab_id: String = "overview") -> void:
	if growth_menu_ui == null:
		return
	if ui_hud != null and ui_hud.has_method("hide_victory_modal"):
		ui_hud.call("hide_victory_modal")
	if _is_town_service_open() and town_services_ui != null and town_services_ui.has_method("close_service"):
		town_services_ui.call("close_service")
		town_services_ui.set_process(false)
	if player_ctrl != null and player_ctrl.has_method("set_input_locked"):
		player_ctrl.call("set_input_locked", true)
	growth_menu_ui.set_process(true)
	if growth_menu_ui.has_method("open_tab"):
		growth_menu_ui.call("open_tab", tab_id)


func close_growth_menu() -> void:
	if growth_menu_ui != null and growth_menu_ui.has_method("close_menu"):
		growth_menu_ui.call("close_menu")
	if growth_menu_ui != null:
		growth_menu_ui.set_process(false)
	_sync_input_lock_state()


func open_town_service(service_id: String, title_zh: String = "") -> void:
	if town_services_ui == null:
		return
	if ui_hud != null and ui_hud.has_method("hide_victory_modal"):
		ui_hud.call("hide_victory_modal")
	if _is_growth_menu_open() and growth_menu_ui != null and growth_menu_ui.has_method("close_menu"):
		growth_menu_ui.call("close_menu")
		growth_menu_ui.set_process(false)
	if player_ctrl != null and player_ctrl.has_method("set_input_locked"):
		player_ctrl.call("set_input_locked", true)
	town_services_ui.set_process(true)
	if town_services_ui.has_method("open_service"):
		town_services_ui.call("open_service", service_id, title_zh)


func close_town_service() -> void:
	if town_services_ui != null and town_services_ui.has_method("close_service"):
		town_services_ui.call("close_service")
	if town_services_ui != null:
		town_services_ui.set_process(false)
	_sync_input_lock_state()


func _on_r35_modal_closed() -> void:
	if growth_menu_ui != null and not _is_growth_menu_open():
		growth_menu_ui.set_process(false)
	if town_services_ui != null and not _is_town_service_open():
		town_services_ui.set_process(false)
	_sync_input_lock_state()
	if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")


func _sync_input_lock_state() -> void:
	if player_ctrl == null or not player_ctrl.has_method("set_input_locked"):
		return
	var chain_locked: bool = false
	if _is_in_combat() and combat_engine != null:
		var snap: Dictionary = combat_engine.get_combat_hud_snapshot()
		chain_locked = bool(snap.get("chain_attack_active", false))
	var locked: bool = _is_growth_menu_open() or _is_town_service_open() or _combat_victory_modal_open or chain_locked
	player_ctrl.call("set_input_locked", locked)


func _is_growth_menu_open() -> bool:
	return growth_menu_ui != null and growth_menu_ui.has_method("is_menu_open") and bool(growth_menu_ui.call("is_menu_open"))


func _is_town_service_open() -> bool:
	return town_services_ui != null and town_services_ui.has_method("is_service_open") and bool(town_services_ui.call("is_service_open"))


func _is_any_r35_modal_open() -> bool:
	return _is_growth_menu_open() or _is_town_service_open() or _combat_victory_modal_open


func _is_in_combat() -> bool:
	return combat_engine != null and combat_engine.is_in_combat()


func _resolve_r35_chest_reward(chest_id: String, c: Dictionary) -> Dictionary:
	var raw_item: String = str(c.get("reward_item_id", "item_herb"))
	var raw_eq: String = str(c.get("reward_eq_id", ""))
	var item_id: String = ""
	var eq_id: String = ""

	if rpg_state != null:
		if not raw_item.is_empty():
			if not rpg_state.get_item_def(raw_item).is_empty() or not rpg_state.get_gem_def(raw_item).is_empty():
				item_id = raw_item
		if not raw_eq.is_empty() and not rpg_state.get_equipment_def(raw_eq).is_empty():
			eq_id = raw_eq

	match raw_item:
		"wheat_amulet":
			item_id = "item_pouch_saffron_bun"
			if eq_id.is_empty():
				eq_id = "eq_acc_lucky_charm"
		"brook_elixir":
			item_id = "item_gold_honey_elixir"
			if eq_id.is_empty():
				eq_id = "eq_acc_seabreeze_ring"
		"ancient_bell_shard":
			item_id = "gem_ruin_tempest"
			if eq_id.is_empty():
				eq_id = "eq_acc_jade_windbell"
		"healing_herb", "potion":
			item_id = "item_herb"

	var idx_hash: int = absi(chest_id.hash())
	if item_id.is_empty():
		item_id = R35_CHEST_ITEM_POOL[idx_hash % R35_CHEST_ITEM_POOL.size()]
	if eq_id.is_empty() and (idx_hash % 3 == 0 or "harbor" in chest_id or "outskirts" in chest_id):
		eq_id = R35_CHEST_EQ_POOL[idx_hash % R35_CHEST_EQ_POOL.size()]

	var item_label: String = str(c.get("reward_item_name", c.get("item", item_id)))
	if rpg_state != null:
		var idef: Dictionary = rpg_state.get_item_def(item_id)
		if not idef.is_empty():
			item_label = str(idef.get("name_zh", item_label))
		else:
			var gdef: Dictionary = rpg_state.get_gem_def(item_id)
			if not gdef.is_empty():
				item_label = str(gdef.get("name_zh", item_label))

	return {
		"item_id": item_id,
		"eq_id": eq_id,
		"item_label": item_label,
	}


func _open_chest_by_id(chest_id: String) -> Dictionary:
	if chest_id.is_empty() or not _chests_by_id.has(chest_id):
		return {"ok": false, "msg": "chest_not_found"}
	var c: Dictionary = _chests_by_id[chest_id] as Dictionary
	if bool(c.get("opened", false)):
		return {"ok": false, "already_opened": true}

	var owner_b: Node = _chest_owner_by_id.get(chest_id, terrain_builder) as Node
	if owner_b != null and owner_b.has_method("open_treasure_chest"):
		owner_b.call("open_treasure_chest", chest_id)
	elif terrain_builder != null and terrain_builder.has_method("open_treasure_chest"):
		terrain_builder.call("open_treasure_chest", chest_id)
	c["opened"] = true

	var reward_gold: int = int(c.get("reward_gold", c.get("gold", 80)))
	var resolved: Dictionary = _resolve_r35_chest_reward(chest_id, c)
	var item_id: String = str(resolved["item_id"])
	var eq_id: String = str(resolved["eq_id"])
	var item_name: String = str(resolved["item_label"])

	var r35_res: Dictionary = {}
	if rpg_state != null:
		r35_res = rpg_state.claim_chest_reward(chest_id, reward_gold, item_id, eq_id)

	var gs: Node = get_node_or_null("/root/GameState")
	var claim_res: Dictionary = {}
	if gs != null and gs.has_method("claim_treasure_chest"):
		var rv: Variant = gs.call("claim_treasure_chest", chest_id, reward_gold, str(c.get("reward_item_id", item_id)), item_name, 1)
		if rv is Dictionary:
			claim_res = rv as Dictionary

	var msg: String = "开启【%s】！获得 %dG 与【%s】" % [str(c.get("name_zh", chest_id)), reward_gold, item_name]
	if not eq_id.is_empty() and rpg_state != null:
		var eqdef: Dictionary = rpg_state.get_equipment_def(eq_id)
		if not eqdef.is_empty():
			msg += " + 【%s】" % str(eqdef.get("name_zh", eq_id))

	var opened_cnt: int = _count_opened_chests()
	var total_cnt: int = _chests.size()
	if ui_hud != null:
		if ui_hud.has_method("set_chest_progress"):
			ui_hud.call("set_chest_progress", opened_cnt, total_cnt)
		if ui_hud.has_method("set_chest_markers"):
			ui_hud.call("set_chest_markers", _chests)
		_tick_minimap_viewport_cache(0.0, true)
		if ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		if ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", msg, 2.8)
		if ui_hud.has_method("set_door_prompt"):
			ui_hud.call("set_door_prompt", false, "")

	return {
		"ok": true,
		"chest_id": chest_id,
		"reward_gold": reward_gold,
		"item_id": item_id,
		"eq_id": eq_id,
		"opened_count": opened_cnt,
		"total_count": total_cnt,
		"claim_res": claim_res,
		"r35_claim_res": r35_res,
		"msg": msg,
	}


# ---------------------------------------------------------------------------
# Town Service / Monster / [E] Interaction Routing
# ---------------------------------------------------------------------------
func _map_legacy_service_to_r35(svc: String, sid: String = "") -> String:
	var s_low: String = svc.strip_edges().to_lower()
	var id_low: String = sid.strip_edges().to_lower()
	if "harbor" in id_low or "harbor" in s_low:
		return "harbor_market"
	if "bakery" in id_low or "mia_bakery" in id_low:
		return "bakery"
	if "alchemy" in id_low or "alchemy" in s_low or "craft" in id_low:
		return "alchemy"
	if s_low == "weapon_shop" or "hawk" in id_low or "forge" in id_low:
		return "weapon_shop"
	if s_low in ["inn_rest", "inn_service", "tavern_inn_rest"] or "marta" in id_low or "inn" in id_low:
		return "inn_rest"
	if s_low == "guild_bounties" or "bounty" in id_low:
		return "guild_bounties"
	if s_low in ["cathedral_blessing", "cathedral_bless", "chapel_blessing"] or "blessing" in id_low:
		return "cathedral_bless"
	if s_low == "item_shop":
		return "item_shop"
	return ""


func _try_intercept_r35_town_service_prompt() -> bool:
	if interaction_mgr == null:
		return false
	var prompt_v: Variant = interaction_mgr.get("_active_prompt")
	if not (prompt_v is Dictionary):
		return false
	var prompt: Dictionary = prompt_v as Dictionary
	if prompt.is_empty():
		return false

	var kind: String = str(prompt.get("kind", ""))
	var pid: String = str(prompt.get("id", ""))
	var data: Dictionary = prompt.get("data", {}) as Dictionary

	if kind == "npc":
		var ckey: String = str(data.get("char_key", ""))
		# Preserve Morris [1,0,2,1] and Mia [1,0,2,3] locked 8 lines strictly!
		if ckey == "morris" or pid == "morris" or ckey == "mia" or pid == "mia":
			return false
		if ckey == "hawk" or str(data.get("service", "")) == "weapon_shop":
			open_town_service("weapon_shop", "霍克锻造工坊")
			return true
		if str(data.get("shop_id", "")) == "harbor_market":
			open_town_service("harbor_market", "海港拱廊大市集")
			return true
		if str(data.get("service", "")) == "item_shop":
			open_town_service("item_shop", "星露道具与炼金馆")
			return true
		if ckey == "marta" or str(data.get("service", "")) == "inn_rest":
			open_town_service("inn_rest", "晨风旅馆与大酒馆")
			return true
		if str(data.get("service", "")) == "guild_bounties":
			open_town_service("guild_bounties", "冒险者总行会")
			return true
		return false

	if kind == "shop":
		if pid == "mia_bakery" and not bool(interaction_mgr.get("_mia_greeted_once")):
			# First visit triggers Mia's locked 4 original lines [1,0,2,3]!
			return false
		var svc: String = str(data.get("service", ""))
		var mapped: String = _map_legacy_service_to_r35(svc, pid)
		if not mapped.is_empty():
			open_town_service(mapped, str(data.get("name", "")))
			return true
		return false

	if kind in R34_SUPPORTED_ANCHOR_KINDS:
		var r34_k: String = str(data.get("r34_kind", kind))
		var mapped_e: String = _map_legacy_service_to_r35(r34_k, pid)
		if not mapped_e.is_empty():
			open_town_service(mapped_e, str(data.get("name", "")))
			return true
	return false


func _on_scene_interact_pressed() -> void:
	if _combat_victory_modal_open:
		_dismiss_victory_modal()
		return
	if not _playable_active or _is_in_combat() or _is_any_r35_modal_open():
		return
	if interaction_mgr != null:
		if bool(interaction_mgr.get("_seq_active")):
			_call_mgr_interact_with_visible_npcs()
			return
		if ui_hud != null and ui_hud.has_method("is_dialogue_visible") and bool(ui_hud.call("is_dialogue_visible")):
			if ui_hud.has_method("advance_resident_dialogue"):
				ui_hud.call("advance_resident_dialogue")
			elif ui_hud.has_method("hide_dialogue"):
				ui_hud.call("hide_dialogue")
			return
		if interaction_mgr.is_modal_busy():
			return

	if not _near_chest.is_empty():
		_open_chest_by_id(str(_near_chest.get("id", "")))
		return

	if not _near_monster.is_empty() and monster_mgr != null and monster_mgr.has_method("trigger_outskirts_encounter"):
		var mid: String = str(_near_monster.get("id", ""))
		if not mid.is_empty():
			monster_mgr.call("trigger_outskirts_encounter", mid, "interact")
			return

	if _try_intercept_r35_town_service_prompt():
		return

	if interaction_mgr != null:
		_call_mgr_interact_with_visible_npcs()


# ---------------------------------------------------------------------------
# Live Seamless Combat Integration
# ---------------------------------------------------------------------------
func _on_monster_encounter_triggered(info: Dictionary) -> void:
	super._on_monster_encounter_triggered(info)
	if _suppress_live_combat_triggers or _is_in_combat() or _is_any_r35_modal_open():
		return
	if _mode == "capture_showcase" or _mode == "verify_gate":
		# Only start when not inside unrelated capture/gate setups; explicit live starts call _start_combat_from_info directly too
		pass
	_start_combat_from_info(info)


func _start_combat_from_info(info: Dictionary) -> bool:
	if combat_engine == null or _is_in_combat():
		return false
	var sp_id: String = str(info.get("kind", info.get("species_id", "mon_slime")))
	var mid: String = str(info.get("monster_id", info.get("id", "")))
	var lv: int = maxi(1, int(info.get("level", 2)))
	var pos: Vector3 = info.get("pos", Vector3.ZERO) as Vector3
	if pos == Vector3.ZERO and monster_mgr != null and monster_mgr.has_method("get_monster_node_pos") and not mid.is_empty():
		pos = monster_mgr.call("get_monster_node_pos", mid) as Vector3
	if pos == Vector3.ZERO and player_ctrl != null and player_ctrl.player_body != null:
		pos = player_ctrl.player_body.global_position + Vector3(0.0, 0.0, -3.0)

	var is_uniq: bool = bool(info.get("is_unique", sp_id == "mon_ruin_knight"))
	var spec: Dictionary = {
		"species_id": sp_id,
		"world_monster_id": mid,
		"level": lv,
		"pos": pos,
		"name_zh": str(info.get("name_zh", sp_id)),
		"is_unique": is_uniq,
	}
	var ok: bool = combat_engine.start_encounter([spec], pos, mid)
	if ok:
		_r35_encounter_seq += 1
	return ok


func _on_r35_combat_started(snap: Dictionary) -> void:
	_combat_victory_modal_open = false
	_r35_prev_in_combat = true
	if combat_vfx != null:
		combat_vfx.visible = true
	if interaction_mgr != null:
		interaction_mgr.close_active_ui()
	if ui_hud != null:
		if ui_hud.has_method("hide_victory_modal"):
			ui_hud.call("hide_victory_modal")
		if ui_hud.has_method("clear_combat_callouts"):
			ui_hud.call("clear_combat_callouts")
		if ui_hud.has_method("hide_interact_prompt"):
			ui_hud.call("hide_interact_prompt")
		if ui_hud.has_method("update_combat_hud"):
			ui_hud.call("update_combat_hud", snap, _get_active_camera3d())


func _on_r35_combat_callout(ev: Dictionary) -> void:
	if ui_hud != null and ui_hud.has_method("push_combat_callout"):
		ui_hud.call("push_combat_callout", ev, _get_active_camera3d())


func _on_r35_chain_attack_state_changed(_active: bool, _st: Dictionary) -> void:
	_sync_input_lock_state()
	if ui_hud != null and combat_engine != null and ui_hud.has_method("update_combat_hud"):
		ui_hud.call("update_combat_hud", combat_engine.get_combat_hud_snapshot(), _get_active_camera3d())


func _on_r35_combat_ended(result: Dictionary) -> void:
	_r35_prev_in_combat = false
	if combat_vfx != null:
		combat_vfx.visible = false
	_last_combat_result = result.duplicate(true)
	var outcome: String = str(result.get("outcome", "victory"))
	var src_mid: String = str(result.get("source_monster_id", ""))

	if outcome == "victory":
		if not src_mid.is_empty() and monster_mgr != null:
			if monster_mgr.has_method("mark_monster_defeated"):
				monster_mgr.call("mark_monster_defeated", src_mid, 120.0)
			if ui_hud != null and ui_hud.has_method("set_monster_markers") and monster_mgr.has_method("get_monster_markers"):
				ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
		if "ruin_knight" in src_mid and town_services_ui != null and town_services_ui.has_method("record_bounty_progress"):
			town_services_ui.call("record_bounty_progress", "ruin_knight_defeated", 1)

	_combat_victory_modal_open = false
	if ui_hud != null:
		if ui_hud.has_method("clear_combat_callouts"):
			ui_hud.call("clear_combat_callouts")
		if ui_hud.has_method("update_combat_hud"):
			ui_hud.call("update_combat_hud", {"in_combat": false}, _get_active_camera3d())
		if ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		if ui_hud.has_method("show_victory_modal"):
			ui_hud.call("show_victory_modal", result)
	_sync_input_lock_state()


func _dismiss_victory_modal() -> void:
	_combat_victory_modal_open = false
	if ui_hud != null and ui_hud.has_method("hide_victory_modal"):
		ui_hud.call("hide_victory_modal")
	_sync_input_lock_state()


func _on_hud_victory_dismissed() -> void:
	_combat_victory_modal_open = false
	_sync_input_lock_state()


func _on_hud_quick_item_triggered(slot_idx: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.use_combat_quick_item(slot_idx)
	else:
		_use_field_quick_item(slot_idx)


func _on_hud_combat_art_clicked(slot_idx: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.trigger_art(slot_idx)


func _on_hud_combat_dodge_clicked() -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.trigger_dodge()


func _on_hud_combat_guard_clicked() -> void:
	if _is_in_combat() and combat_engine != null and combat_engine.has_method("trigger_guard"):
		combat_engine.call("trigger_guard")


func _on_hud_combat_concert_clicked() -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.trigger_concert_chain_attack()


func _on_hud_combat_assist_clicked(ally_slot: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.trigger_assist_or_revive(ally_slot)


func _on_hud_combat_chain_art_selected(art_slot: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.select_chain_attack_art(art_slot)


func _on_hud_combat_leader_switch_clicked(slot_idx: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.switch_leader_slot(slot_idx)


func _use_field_quick_item(slot_idx: int) -> void:
	if rpg_state == null:
		return
	var qitems: Array[String] = rpg_state.get_quick_items()
	if slot_idx < 0 or slot_idx >= qitems.size():
		return
	var iid: String = qitems[slot_idx]
	if iid.is_empty():
		return
	var target_hid: String = rpg_state.get_leader_id()
	var lowest_ratio: float = 2.0
	for hid: String in rpg_state.get_active_squad():
		var st: Dictionary = rpg_state.get_hero_stats(hid)
		var r: float = float(st.get("hp", 1)) / maxf(1.0, float(st.get("max_hp", 1)))
		if r < lowest_ratio:
			lowest_ratio = r
			target_hid = hid
	var res: Dictionary = rpg_state.use_item(iid, target_hid, false)
	if ui_hud != null and ui_hud.has_method("show_toast"):
		if bool(res.get("ok", false)):
			var idef: Dictionary = rpg_state.get_item_def(iid)
			ui_hud.call("show_toast", "使用【%s】！" % str(idef.get("name_zh", iid)), 2.0)
		else:
			ui_hud.call("show_toast", "该快捷道具当前无法使用", 1.8)


func _trigger_assist_smart(default_slot: int) -> void:
	if combat_engine == null:
		return
	var snap: Dictionary = combat_engine.get_combat_hud_snapshot()
	var party: Array = snap.get("party", []) as Array
	for p_v: Variant in party:
		if p_v is Dictionary and not bool((p_v as Dictionary).get("alive", true)):
			combat_engine.trigger_assist_or_revive(int((p_v as Dictionary).get("slot", default_slot)))
			return
	var leader_slot: int = int(snap.get("leader_slot", 0))
	var chosen_slot: int = default_slot
	if chosen_slot == leader_slot:
		chosen_slot = (leader_slot + 1) % maxi(1, party.size())
	combat_engine.trigger_assist_or_revive(chosen_slot)


func _get_active_camera3d() -> Camera3D:
	if hero_cam != null and hero_cam.current:
		return hero_cam
	if player_ctrl != null and player_ctrl.player_cam != null:
		return player_ctrl.player_cam
	return hero_cam


# ---------------------------------------------------------------------------
# Strict Input Routing (Explore vs Combat vs Growth/Town Modals)
# ---------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke: InputEventKey = event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
	var vp: Viewport = get_viewport()

	# 1. Victory/Defeat modal intercept
	if _combat_victory_modal_open:
		if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_dismiss_victory_modal()
		if vp != null:
			vp.set_input_as_handled()
		return

	# 2. Growth Menu / Town Services modal intercept (blocks background 5..0 / V / I / U while letting 1..4 / Q / E / Esc work in Growth Menu)
	if _is_growth_menu_open():
		if kc in [KEY_TAB, KEY_M]:
			close_growth_menu()
			if vp != null:
				vp.set_input_as_handled()
			return
		if kc == KEY_B and growth_menu_ui != null and growth_menu_ui.has_method("get_active_tab") and str(growth_menu_ui.call("get_active_tab")) == "items":
			close_growth_menu()
			if vp != null:
				vp.set_input_as_handled()
			return
		if kc in [KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_V, KEY_I, KEY_U, KEY_BACKSPACE, KEY_R, KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
			if vp != null:
				vp.set_input_as_handled()
			return
		return

	if _is_town_service_open():
		if kc in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_V, KEY_I, KEY_U, KEY_BACKSPACE, KEY_R, KEY_TAB, KEY_M, KEY_B, KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
			if vp != null:
				vp.set_input_as_handled()
			return
		return

	# 3. Legacy dialogue / elevator busy block
	if interaction_mgr != null and interaction_mgr.is_modal_busy():
		if kc in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_V, KEY_I, KEY_U, KEY_R, KEY_TAB, KEY_M, KEY_B, KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
			if vp != null:
				vp.set_input_as_handled()
		return

	if not _playable_active:
		return

	# 4. Live Combat Controls (NON-FORCED camera — [V] passes through cleanly!)
	if _is_in_combat():
		var snap: Dictionary = combat_engine.get_combat_hud_snapshot()
		var in_chain: bool = bool(snap.get("chain_attack_active", false))
		if in_chain:
			match kc:
				KEY_J:
					combat_engine.select_chain_attack_art(0)
				KEY_K:
					combat_engine.select_chain_attack_art(1)
				KEY_L:
					combat_engine.select_chain_attack_art(2)
				KEY_U:
					combat_engine.select_chain_attack_art(3)
				KEY_I:
					combat_engine.select_chain_attack_art(4)
			if vp != null:
				vp.set_input_as_handled()
			return

		match kc:
			KEY_J:
				combat_engine.trigger_art(0)
				if vp != null:
					vp.set_input_as_handled()
			KEY_K:
				combat_engine.trigger_art(1)
				if vp != null:
					vp.set_input_as_handled()
			KEY_L:
				combat_engine.trigger_art(2)
				if vp != null:
					vp.set_input_as_handled()
			KEY_U:
				combat_engine.trigger_art(3)
				if vp != null:
					vp.set_input_as_handled()
			KEY_I:
				combat_engine.trigger_art(4)
				if vp != null:
					vp.set_input_as_handled()
			KEY_SPACE:
				combat_engine.trigger_dodge()
				if vp != null:
					vp.set_input_as_handled()
			KEY_F:
				if combat_engine.has_method("trigger_guard"):
					combat_engine.call("trigger_guard")
				if vp != null:
					vp.set_input_as_handled()
			KEY_Q:
				combat_engine.trigger_concert_chain_attack()
				if vp != null:
					vp.set_input_as_handled()
			KEY_Z:
				_trigger_assist_smart(1)
				if vp != null:
					vp.set_input_as_handled()
			KEY_X:
				_trigger_assist_smart(2)
				if vp != null:
					vp.set_input_as_handled()
			KEY_5:
				combat_engine.use_combat_quick_item(0)
				if vp != null:
					vp.set_input_as_handled()
			KEY_6:
				combat_engine.use_combat_quick_item(1)
				if vp != null:
					vp.set_input_as_handled()
			KEY_7:
				combat_engine.use_combat_quick_item(2)
				if vp != null:
					vp.set_input_as_handled()
			KEY_8:
				combat_engine.use_combat_quick_item(3)
				if vp != null:
					vp.set_input_as_handled()
			KEY_1:
				combat_engine.switch_leader_slot(0)
				if vp != null:
					vp.set_input_as_handled()
			KEY_2:
				combat_engine.switch_leader_slot(1)
				if vp != null:
					vp.set_input_as_handled()
			KEY_3:
				combat_engine.switch_leader_slot(2)
				if vp != null:
					vp.set_input_as_handled()
			KEY_TAB:
				combat_engine.cycle_target()
				if vp != null:
					vp.set_input_as_handled()
			KEY_4, KEY_9, KEY_0, KEY_R, KEY_B, KEY_M, KEY_E, KEY_BACKSPACE, KEY_F1, KEY_F2, KEY_F3, KEY_F4:
				if vp != null:
					vp.set_input_as_handled()
		return

	# 5. Exploration Hotkeys (only when NOT in combat & NOT in menu)
	match kc:
		KEY_TAB, KEY_M:
			open_growth_menu("overview")
			if vp != null:
				vp.set_input_as_handled()
		KEY_B:
			open_growth_menu("items")
			if vp != null:
				vp.set_input_as_handled()
		KEY_F1:
			_use_field_quick_item(0)
			if vp != null:
				vp.set_input_as_handled()
		KEY_F2:
			_use_field_quick_item(1)
			if vp != null:
				vp.set_input_as_handled()
		KEY_F3:
			_use_field_quick_item(2)
			if vp != null:
				vp.set_input_as_handled()
		KEY_F4:
			_use_field_quick_item(3)
			if vp != null:
				vp.set_input_as_handled()
		KEY_R:
			if not _suppress_live_combat_triggers and monster_mgr != null and monster_mgr.has_method("get_nearby_lockable_monster") and player_ctrl != null and player_ctrl.player_body != null:
				var ppos: Vector3 = player_ctrl.player_body.global_position
				var lock_m_v: Variant = monster_mgr.call("get_nearby_lockable_monster", ppos, 14.0)
				if lock_m_v is Dictionary and not (lock_m_v as Dictionary).is_empty():
					var lock_m: Dictionary = lock_m_v as Dictionary
					if _start_combat_from_info(lock_m):
						if vp != null:
							vp.set_input_as_handled()


# ---------------------------------------------------------------------------
# Runtime Loop (_process)
# ---------------------------------------------------------------------------
func _process(dt: float) -> void:
	_elapsed_anim_t += clampf(dt, 0.0, 0.05)
	var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	var cam_pos: Vector3 = _get_active_cam_pos(ppos)
	var in_combat: bool = _is_in_combat()
	var modal_busy: bool = (interaction_mgr != null and interaction_mgr.is_modal_busy()) or _is_any_r35_modal_open()

	# Intercept legacy TownShopUI during interactive play so R35TownServicesUI handles all town shops cleanly
	if not _running_inherited_g1_gate and interaction_mgr != null and interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open():
		var legacy_svc: String = interaction_mgr.shop_ui.get_active_service()
		interaction_mgr.shop_ui.close_menu()
		interaction_mgr.shop_ui.visible = false
		var mapped_r35: String = _map_legacy_service_to_r35(legacy_svc)
		if not mapped_r35.is_empty():
			open_town_service(mapped_r35)
			modal_busy = true

	if in_combat:
		combat_engine.step(dt)
		if ui_hud != null and ui_hud.has_method("update_combat_hud") and combat_engine.is_in_combat():
			ui_hud.call("update_combat_hud", combat_engine.get_combat_hud_snapshot(), _get_active_camera3d())
	else:
		if rpg_state != null:
			rpg_state.tick_pouch_buffs(clampf(dt, 0.0, 0.1))
		if _r35_prev_in_combat:
			_r35_prev_in_combat = false
			if ui_hud != null and ui_hud.has_method("update_combat_hud"):
				ui_hud.call("update_combat_hud", {"in_combat": false}, _get_active_camera3d())

	_sync_r34_exterior_zone_culling(_active_building_id, _get_cam_mode(), cam_pos)
	var hm_vis: bool = true
	var osk_vis: bool = true
	if _exterior_root != null and is_instance_valid(_exterior_root):
		var zn_hm_p: Node3D = _exterior_root.get_node_or_null("R34HarborMarket") as Node3D
		if zn_hm_p != null:
			hm_vis = zn_hm_p.visible
		var zn_osk_p: Node3D = _exterior_root.get_node_or_null("R34NorthOutskirts") as Node3D
		if zn_osk_p != null:
			osk_vis = zn_osk_p.visible

	for bld_n: Node in [terrain_builder, harbor_market_builder, outskirts_builder, mid_builder, upper_builder]:
		if bld_n == null or not bld_n.has_method("step_animations"):
			continue
		if bld_n == harbor_market_builder and not hm_vis:
			continue
		if bld_n == outskirts_builder and not osk_vis:
			continue
		var argc: int = int(_step_args_cache.get(bld_n.get_instance_id(), 1))
		if argc >= 2:
			bld_n.call("step_animations", dt, _elapsed_anim_t)
		else:
			bld_n.call("step_animations", dt)

	if _playable_active and monster_mgr != null and monster_mgr.has_method("step"):
		monster_mgr.call("step", dt, _elapsed_anim_t, ppos, modal_busy or in_combat)

	var cull_ref: Vector3 = cam_pos if (hero_cam != null and hero_cam.current) else ppos
	if osk_vis and outskirts_builder != null and outskirts_builder.has_method("update_distance_culling"):
		outskirts_builder.call("update_distance_culling", cull_ref)
	_update_exterior_light_culling(cam_pos)

	var in_outskirts: bool = ppos.z <= -105.0
	if in_outskirts != _last_minimap_outskirts:
		_last_minimap_outskirts = in_outskirts
		_outskirts_minimap_tick = 0.0
		if in_outskirts and ui_hud != null and ui_hud.has_method("set_monster_markers") and monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
			ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
		_tick_minimap_viewport_cache(dt, true)
	elif in_outskirts and _playable_active:
		_outskirts_minimap_tick += clampf(dt, 0.0, 0.05)
		if _outskirts_minimap_tick >= 1.5:
			_outskirts_minimap_tick = 0.0
			if ui_hud != null and ui_hud.has_method("set_monster_markers") and monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
				ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
			_tick_minimap_viewport_cache(dt, true)
		else:
			_tick_minimap_viewport_cache(dt)
	else:
		_tick_minimap_viewport_cache(dt)

	if interaction_mgr != null:
		if not _all_spawned_npcs_r34.is_empty():
			interaction_mgr.spawned_npcs = _vis_spawned_npcs_r34
		interaction_mgr.update(dt, _playable_active and not in_combat and not _is_any_r35_modal_open())
		if not _all_spawned_npcs_r34.is_empty():
			interaction_mgr.spawned_npcs = _all_spawned_npcs_r34


# ---------------------------------------------------------------------------
# Mode 1: 16 x 1920x1080 Real-GPU R35 Showcase Captures
# ---------------------------------------------------------------------------
func _prepare_lv9_showcase_party() -> void:
	if rpg_state == null:
		return
	var db: Dictionary = rpg_state.get_database()
	var eq_map: Dictionary = db.get("equipment", {}) as Dictionary
	var eq_ids: Array[String] = []
	for k_v: Variant in eq_map.keys():
		eq_ids.append(str(k_v))
	rpg_state.add_battle_rewards(6000, 320, 800, 240, 1200, [], eq_ids)
	for hid: String in ["aren", "baron", "lina", "mia"]:
		rpg_state.auto_equip_best(hid)
	rpg_state.full_restore_party()
	_sync_party_visuals_from_state()


func _force_combat_end_quiet() -> void:
	if combat_engine != null and combat_engine.is_in_combat():
		combat_engine.call("_teardown_combat")
	if combat_vfx != null:
		combat_vfx.visible = false
	_r35_prev_in_combat = false
	_combat_victory_modal_open = false
	if ui_hud != null:
		if ui_hud.has_method("clear_combat_callouts"):
			ui_hud.call("clear_combat_callouts")
		if ui_hud.has_method("hide_victory_modal"):
			ui_hud.call("hide_victory_modal")
		if ui_hud.has_method("update_combat_hud"):
			ui_hud.call("update_combat_hud", {"in_combat": false}, _get_active_camera3d())
	_sync_input_lock_state()


func _spawn_temp_mia_actor_at(pos: Vector3) -> R25HD2DSpriteActor:
	var actor: R25HD2DSpriteActor = R25HD2DSpriteActor.new()
	actor.name = "R35ScaleLineupMia"
	if player_ctrl != null and player_ctrl.has_method("_configure_party_sprite_actor"):
		player_ctrl.call("_configure_party_sprite_actor", actor, "mia", false)
	else:
		var tex: Texture2D = null
		var mat: ShaderMaterial = null
		if mats != null and mats.has_method("get_char_sheet_texture"):
			tex = mats.call("get_char_sheet_texture", "mia") as Texture2D
		if mats != null and mats.has_method("make_sprite_shader_mat"):
			mat = mats.call("make_sprite_shader_mat", tex, 6, 4, 0.0) as ShaderMaterial
		if mat == null:
			var sh: Shader = ResourceLoader.load("res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader") as Shader
			mat = ShaderMaterial.new()
			if sh != null:
				mat.shader = sh
		actor.setup_character("mia", tex, mat, {"enable_prompt_badge": false})
	actor.set_facing_dir(Vector3(0.0, 0.0, 1.0))
	actor.set_motion_state("idle", Vector3.ZERO)
	_actors_root.add_child(actor)
	actor.global_position = pos
	return actor


func _run_capture_showcase() -> int:
	var out_dir: String = _project_root().path_join("deliverables/round35/showcase")
	_ensure_dir(out_dir)

	_suppress_live_combat_triggers = true
	_set_playable_active(false, false)
	if interaction_mgr != null:
		interaction_mgr.hide_all_interaction_ui()
	if ui_hud != null and ui_hud.has_method("set_indoor_focus_vignette"):
		ui_hud.call("set_indoor_focus_vignette", 0.0)
	await _wait_frames(6, 4)

	var pb_s: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb_s != null and is_instance_valid(pb_s):
		pb_s.visible = false
		pb_s.queue_free()

	var saved: int = 0
	if rpg_state != null:
		rpg_state.reset_new_game()
		_sync_party_visuals_from_state()

	# 01. Bright Sunlit B+ Exploration HUD in 0m Harbor Bazaar
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
		if ui_hud.has_method("set_settings_popover_open"):
			ui_hud.call("set_settings_popover_open", false)
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
		ui_hud.set_area_by_position(Vector3(24.95, 0.0, 93.12), false, "", "")
	player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.call("teleport_clean_with_party", Vector3(24.95, 0.0, 93.12), -90.0, 12.0, true)
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(12, 6)
	if await _save_viewport_png(out_dir.path_join("01_r35_explore_harbor_bright_hud.png")):
		saved += 1

	# 02. Outskirts exploration HUD (settings popover collapsed cleanly)
	player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.call("teleport_clean_with_party", Vector3(0.0, 9.0, -172.0), 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(Vector3(0.0, 9.0, -172.0), false, "", "")
		if monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
			ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
		if ui_hud.has_method("set_settings_popover_open"):
			ui_hud.call("set_settings_popover_open", false)
		ui_hud.set_controls_help_expanded(false)
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(12, 6)
	if await _save_viewport_png(out_dir.path_join("02_r35_explore_outskirts_hud.png")):
		saved += 1

	# 03. Party (Aren 1.62m + Baron 1.70m + Lina 1.62m + Mia 1.62m) & Monster Scale Lineup (0.85 / 1.05 / 1.64 / 2.05m)
	_set_playable_active(false, false)
	if ui_hud != null:
		ui_hud.set_hud_visible(false)
	var base_y_ln: float = _sample_outskirts_y(0.0, -190.0, 9.0)
	var cam03: Vector3 = Vector3(-0.1, base_y_ln + 2.35, -178.5)
	var p_mia: Vector3 = Vector3(-4.2, _sample_outskirts_y(-4.2, -190.0, base_y_ln), -190.0)
	var p_lina: Vector3 = Vector3(-3.1, _sample_outskirts_y(-3.1, -190.0, base_y_ln), -190.0)
	var p_aren: Vector3 = Vector3(-2.0, _sample_outskirts_y(-2.0, -190.0, base_y_ln), -190.0)
	var p_baron: Vector3 = Vector3(-0.8, _sample_outskirts_y(-0.8, -190.0, base_y_ln), -190.0)
	_set_party_closeup_lineup(cam03, p_aren, p_baron, p_lina, "idle", Vector3.ZERO)
	var temp_mia: R25HD2DSpriteActor = _spawn_temp_mia_actor_at(p_mia)
	var lineup_mons: Array[Array] = [
		["slime_west_2", Vector3(0.5, _sample_outskirts_y(0.5, -190.0, base_y_ln), -190.0)],
		["wolf_east_1", Vector3(1.6, _sample_outskirts_y(1.6, -190.0, base_y_ln), -190.0)],
		["skeleton_ruin_1", Vector3(2.7, _sample_outskirts_y(2.7, -190.0, base_y_ln), -190.0)],
		["ruin_knight_boss_1", Vector3(3.9, _sample_outskirts_y(3.9, -190.0, base_y_ln), -190.0)],
	]
	for lm: Array in lineup_mons:
		_set_monster_showcase_pose(str(lm[0]), lm[1] as Vector3, false, Vector3(0.0, 0.0, 1.0))
	_apply_hero_cam(cam03, Vector3(-0.1, base_y_ln + 1.0, -190.0), 34.0, "03_r35_scale_lineup")
	await _settle_cutaway_for_shot("", 0, "overhead", p_aren, cam03)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("03_r35_party_and_monster_scale_lineup.png")):
		saved += 1
	if is_instance_valid(temp_mia):
		temp_mia.queue_free()
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")

	# 04. Live Seamless HD-2D Combat vs Wolf (Aren flanking cleanly to the side, zero sprite overlap!)
	_set_playable_active(true, true)
	if rpg_state != null:
		rpg_state.set_leader("aren")
		_sync_party_visuals_from_state()
	player_ctrl.call("set_camera_mode", "overhead", true)
	var wf_pos: Vector3 = Vector3(38.0, _sample_outskirts_y(38.0, -192.0, 9.0), -192.0)
	var aren_04_pos: Vector3 = wf_pos + Vector3(-2.68, 0.0, 0.48)
	var baron_04_pos: Vector3 = Vector3(wf_pos.x + 1.25, _sample_outskirts_y(wf_pos.x + 1.25, wf_pos.z + 2.35, wf_pos.y), wf_pos.z + 2.35)
	player_ctrl.call("teleport_clean_with_party", aren_04_pos, -90.0, 0.0, true)
	if ui_hud != null:
		if ui_hud.has_method("clear_combat_callouts"):
			ui_hud.call("clear_combat_callouts")
		ui_hud.set_area_by_position(wf_pos, false, "", "")
	await _wait_frames(6, 4)
	combat_engine.start_encounter([{"species_id": "mon_wolf", "world_monster_id": "wolf_east_1", "level": 4, "pos": wf_pos, "name_zh": "晨风灰鬃野狼"}], wf_pos, "wolf_east_1")
	combat_engine.switch_leader_slot(0)
	combat_engine.set_leader_world_pos(aren_04_pos)
	for _i: int in range(12):
		await get_tree().process_frame
	combat_engine.trigger_art(1) # art_aren_break_thrust -> 破衡 active + 光矛!
	var gcd_t0: int = Time.get_ticks_usec()
	for _w04: int in range(120):
		await get_tree().process_frame
		var elapsed04: float = float(Time.get_ticks_usec() - gcd_t0) / 1000000.0
		var sn04: Dictionary = combat_engine.get_combat_hud_snapshot()
		if elapsed04 >= 0.78 and float(sn04.get("action_gcd", 0.0)) <= 0.005:
			break
	# Keep Baron clearly separated front-right of Wolf in triangle formation
	if player_ctrl != null:
		var comps_04: Variant = player_ctrl.get("companions")
		if comps_04 is Array:
			for ci_04: int in range((comps_04 as Array).size()):
				var cdict: Variant = (comps_04 as Array)[ci_04]
				if cdict is Dictionary and str((cdict as Dictionary).get("key", "")) == "baron":
					var cb04: CharacterBody3D = (cdict as Dictionary).get("body", null) as CharacterBody3D
					if cb04 != null and is_instance_valid(cb04):
						cb04.global_position = baron_04_pos
						cb04.reset_physics_interpolation()
					if player_ctrl.has_method("steer_companion_to"):
						player_ctrl.call("steer_companion_to", ci_04, baron_04_pos, 5.8, wf_pos, 0.12)
	var allies_04: Variant = combat_engine.get("_allies")
	if allies_04 is Array:
		for a04: Variant in (allies_04 as Array):
			if a04 is Dictionary and str((a04 as Dictionary).get("hero_id", "")) == "baron":
				(a04 as Dictionary)["pos"] = baron_04_pos
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	combat_engine.set_leader_world_pos(aren_04_pos)
	combat_engine.trigger_art(0) # art_aren_gale_slash -> 青翠新月剑弧!
	for _f04: int in range(9):
		await get_tree().process_frame
	if await _save_viewport_png(out_dir.path_join("04_r35_combat_wolf_hd2d_live.png")):
		saved += 1
	_force_combat_end_quiet()

	# 05. Live Seamless Combat vs Lv.9 Unique Elite Ruin Knight on clear NE ruins terrace (no obelisk occlusion!)
	_prepare_lv9_showcase_party()
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	player_ctrl.call("set_camera_mode", "overhead", true)
	var rk_pos: Vector3 = Vector3(4.8, _sample_outskirts_y(4.8, -262.0, 12.0), -262.0)
	player_ctrl.call("teleport_clean_with_party", rk_pos + Vector3(0.0, 0.0, 2.4), 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(rk_pos, false, "", "")
	await _wait_frames(6, 4)
	combat_engine.start_encounter([{"species_id": "mon_ruin_knight", "world_monster_id": "ruin_knight_boss_1", "level": 9, "pos": rk_pos, "is_unique": true, "name_zh": "古碑疾风骑士 · 阿尔瓦"}], rk_pos, "ruin_knight_boss_1")
	combat_engine.switch_leader_slot(1) # Baron
	combat_engine.trigger_art(0) # Taunt -> aggro on Baron
	combat_engine.switch_leader_slot(0) # Back to Aren
	# Step until Ruin Knight enters Telegraph + Aren has Wind-Cancel ready
	for _i: int in range(900):
		await get_tree().process_frame
		var sn: Dictionary = combat_engine.get_combat_hud_snapshot()
		var t_prog: float = float((sn.get("target", {}) as Dictionary).get("telegraph_progress", 0.0))
		if t_prog >= 0.45:
			break
	# Ensure golden Wind-Cancel rim is also clearly lit during the telegraph showcase
	for a_rec: Variant in (combat_engine.get("_allies") as Array):
		if a_rec is Dictionary and int((a_rec as Dictionary).get("slot", -1)) == 0:
			(a_rec as Dictionary)["wind_cancel_timer"] = 0.35
	await _wait_frames(2, 1)
	if await _save_viewport_png(out_dir.path_join("05_r35_combat_elite_ruin_knight_telegraph.png")):
		saved += 1

	# 06. Time-Stop「晨风合奏」Chain Attack Live Overlay
	combat_engine.set("_concert_gauge", 300.0)
	combat_engine.trigger_concert_chain_attack()
	combat_engine.select_chain_attack_art(0)
	await _wait_frames(6, 2)
	if await _save_viewport_png(out_dir.path_join("06_r35_combat_concert_chain_attack.png")):
		saved += 1

	# 07. Live Non-Blocking Auto-Fading Battle Result Banner
	for _ca_guard: int in range(20):
		if not bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
			break
		combat_engine.select_chain_attack_art(0)
		await _wait_frames(2, 1)
	for _i: int in range(2400):
		if not combat_engine.is_in_combat():
			break
		await get_tree().process_frame
		var sn_kill: Dictionary = combat_engine.get_combat_hud_snapshot()
		if bool(sn_kill.get("chain_attack_active", false)):
			combat_engine.select_chain_attack_art(0)
			continue
		if int(sn_kill.get("concert_bars", 0)) >= 3:
			combat_engine.trigger_concert_chain_attack()
			continue
		if _i % 45 == 44:
			combat_engine.switch_leader_slot((_i / 45) % 3)
		for si: int in range(5):
			combat_engine.trigger_art(si)
	await _wait_frames(6, 2)
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	await _wait_frames(2, 1)
	if await _save_viewport_png(out_dir.path_join("07_r35_combat_victory_rewards.png")):
		saved += 1
	_dismiss_victory_modal()

	# 08. Combat with [V] Manual Free 3D Camera Toggle
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if rpg_state != null:
		rpg_state.set_leader("aren")
		_sync_party_visuals_from_state()
	player_ctrl.call("set_camera_mode", "overhead", true)
	var sk_pos: Vector3 = Vector3(-11.0, _sample_outskirts_y(-11.0, -254.0, 12.0), -254.0)
	var aren_08_pos: Vector3 = sk_pos + Vector3(-2.1, 0.0, 2.0)
	player_ctrl.call("teleport_clean_with_party", aren_08_pos, 140.0, 0.0, true)
	await _wait_frames(6, 4)
	combat_engine.start_encounter([{"species_id": "mon_skeleton", "level": 6, "pos": sk_pos, "name_zh": "古遗迹哨兵骷髅"}], sk_pos, "skeleton_ruin_1")
	combat_engine.switch_leader_slot(0)
	combat_engine.set_leader_world_pos(aren_08_pos)
	await _tap_key_async(KEY_V)
	await _wait_frames(24, 10)
	combat_engine.set_leader_world_pos(aren_08_pos)
	combat_engine.trigger_art(3) # Aren slot 3 炽风旋刃 flame ring AoE!
	for _f08: int in range(4):
		await get_tree().process_frame
	if await _save_viewport_png(out_dir.path_join("08_r35_combat_manual_free3d_optional.png")):
		saved += 1
	_force_combat_end_quiet()
	player_ctrl.call("set_camera_mode", "overhead", true)

	# 09..13. Bright Sunlit B+ Growth Menu Tabs 1..5
	player_ctrl.call("teleport_clean_with_party", Vector3(2.8, 18.0, 44.5), 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(Vector3(2.8, 18.0, 44.5), false, "", "")
	if rpg_state != null:
		rpg_state.equip_pouch_item(0, "item_pouch_cinnamon_roll")
		rpg_state.equip_pouch_item(1, "item_pouch_harbor_skewer")
		rpg_state.save_atomic("user://windbell_r35_save_0.json")
	await _wait_frames(6, 3)

	var menu_shots: Array[Array] = [
		["overview", "09_r35_menu_overview_level.png"],
		["equipment", "10_r35_menu_equipment_8slots_icons.png"],
		["skills", "11_r35_menu_skills_arts_passives.png"],
		["items", "12_r35_menu_items_5cats_pouch.png"],
		["party_save", "13_r35_menu_party_save.png"],
	]
	for ms: Array in menu_shots:
		open_growth_menu(str(ms[0]))
		await _wait_frames(8, 2)
		if await _save_viewport_png(out_dir.path_join(str(ms[1]))):
			saved += 1
	close_growth_menu()

	# 14..16. Town Services UI (Hawk Smithy Forge, Alchemy Synth, Inn Bonus EXP)
	var town_shots: Array[Array] = [
		["weapon_shop", "霍克锻造工坊", "14_r35_town_hawk_smithy_forge.png"],
		["alchemy", "星露炼金工坊", "15_r35_town_alchemy_and_inn_bonus_exp.png"],
		["inn_rest", "晨风旅馆与大酒馆", "16_r35_town_inn_bonus_exp_and_bakery.png"],
	]
	for ts: Array in town_shots:
		open_town_service(str(ts[0]), str(ts[1]))
		if str(ts[0]) == "weapon_shop" and town_services_ui != null:
			if town_services_ui.has_method("set_subtab"):
				town_services_ui.call("set_subtab", "forge")
			elif town_services_ui.has_method("select_subtab"):
				town_services_ui.call("select_subtab", "forge")
		await _wait_frames(8, 2)
		if await _save_viewport_png(out_dir.path_join(str(ts[2]))):
			saved += 1
	close_town_service()

	_suppress_live_combat_triggers = false
	_set_playable_active(false, false)
	print("[R35 SHOWCASE] saved=%d/16 -> %s" % [saved, out_dir])
	get_tree().quit(0 if saved == 16 else 1)
	return 0 if saved == 16 else 1


# ---------------------------------------------------------------------------
# Mode 2: R35 1080p RTX 3060 GPU Hard Gates
# ---------------------------------------------------------------------------
func _run_verify_gate() -> int:
	var prev_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED
	if DisplayServer.get_name() != "headless":
		prev_vsync = DisplayServer.window_get_vsync_mode()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("[R35] verify_gate VSync=%d (refresh=%.1fHz)" % [int(DisplayServer.window_get_vsync_mode()), DisplayServer.screen_get_refresh_rate()])

	var deliv_dir: String = _project_root().path_join("deliverables/round35")
	var burst_dir: String = _project_root().path_join("scratch/r35_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(deliv_dir.path_join("gate_interiors"))
	_ensure_dir(deliv_dir.path_join("qa"))
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	# 1. R35 Live Perf WITH Bright B+ HUD + Live Seamless Combat
	_suppress_live_combat_triggers = true
	var g4: Dictionary = await _gate_g4_perf_r35(deliv_dir)
	_release_all_keys()
	print("[R35 GATE PROGRESS] G4=%s avg=%.1f" % [str(g4.get("pass")), float((g4.get("steady_state", {}) as Dictionary).get("avg_fps", 0.0))])

	# 2. Inherited 7-building / 15-floor + harbor + outskirts world gates
	_running_inherited_g1_gate = true
	var g1: Dictionary = await _gate_g1_seamless_inplace(deliv_dir)
	_running_inherited_g1_gate = false
	_release_all_keys()
	print("[R35 GATE PROGRESS] G1=%s blds=%s floors=%s" % [str(g1.get("pass")), str(g1.get("buildings_passed")), str(g1.get("floors_passed"))])

	var g2: Dictionary = await _gate_g2_r4_wide_dual_camera_and_pan()
	_release_all_keys()
	var g_xc2: Dictionary = await _gate_xc2_verticality_bridges_rooftops_chests()
	_release_all_keys()
	var g_anti: Dictionary = await _gate_antistuck_smithy2f_and_ime()
	_release_all_keys()
	var g_anti_r33: Dictionary = await _gate_antistuck_r33()
	_release_all_keys()
	var g_facade_r33: Dictionary = await _gate_facade_and_cutaway_r33(deliv_dir)
	_release_all_keys()
	var g_terrain_r33: Dictionary = _gate_terrain_relief_r33()
	var g_harbor_r34: Dictionary = await _gate_harbor_market_r34()
	_release_all_keys()
	var g_outskirts_r35: Dictionary = await _gate_outskirts_bridge_mon_r35()
	_release_all_keys()
	var g3: Dictionary = await _gate_g3_anti_shimmer_v2(burst_dir)
	_release_all_keys()
	var g_zf: Dictionary = _gate_zfight_v2()
	var g_col: Dictionary = await _gate_collision_v2()
	var g_sf: Dictionary = await _gate_stairs_and_floating()
	var g_dm: Dictionary = _gate_sprite_mip0_and_doors()
	var g_nbv: Dictionary = _build_no_black_void_and_outdoor_vis_summary(g1)

	# 3. R35 Specific Hard Gates
	_suppress_live_combat_triggers = false
	var g_r35_ui: Dictionary = await _gate_r35_ui_bright_b_icons()
	_release_all_keys()
	print("[R35 GATE PROGRESS] R35_UI_BRIGHT_B_ICONS=%s" % str(g_r35_ui.get("pass")))

	var g_r35_cam_scale: Dictionary = await _gate_r35_scale_and_nonforced_cam()
	_release_all_keys()
	print("[R35 GATE PROGRESS] R35_SCALE_AND_NONFORCED_CAM=%s" % str(g_r35_cam_scale.get("pass")))

	var g_r35_combat: Dictionary = await _gate_r35_live_combat_loop()
	_release_all_keys()
	print("[R35 GATE PROGRESS] R35_LIVE_COMBAT_LOOP=%s" % str(g_r35_combat.get("pass")))

	var g_r35_growth: Dictionary = await _gate_r35_growth_shop_save()
	_release_all_keys()
	print("[R35 GATE PROGRESS] R35_GROWTH_SHOP_SAVE=%s" % str(g_r35_growth.get("pass")))

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(prev_vsync)

	var all_ok: bool = (
		bool(g1.get("pass", false))
		and bool(g2.get("pass", false))
		and bool(g3.get("pass", false))
		and bool(g_xc2.get("pass", false))
		and bool(g_anti.get("pass", false))
		and bool(g_anti_r33.get("pass", false))
		and bool(g_facade_r33.get("pass", false))
		and bool(g_terrain_r33.get("pass", false))
		and bool(g_zf.get("pass", false))
		and bool(g_col.get("pass", false))
		and bool(g_sf.get("pass", false))
		and bool(g_dm.get("pass", false))
		and bool(g_nbv.get("pass", false))
		and bool(g_harbor_r34.get("pass", false))
		and bool(g_outskirts_r35.get("pass", false))
		and bool(g4.get("pass", false))
		and bool(g_r35_ui.get("pass", false))
		and bool(g_r35_cam_scale.get("pass", false))
		and bool(g_r35_combat.get("pass", false))
		and bool(g_r35_growth.get("pass", false))
	)

	var report: Dictionary = {
		"gate_version": "r35_xc_systems_strict_v1",
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_ok,
		"batch_stats": _batch_stats,
		"g1_seamless_inplace_7_buildings_15_floors": g1,
		"g2_r4_wide_dual_camera_and_pan": g2,
		"g3_anti_shimmer_v2": g3,
		"g_xc2_verticality_bridges_rooftops_chests": g_xc2,
		"g_antistuck_smithy2f_and_ime": g_anti,
		"g_antistuck_r33": g_anti_r33,
		"g_facade_and_cutaway_r33": g_facade_r33,
		"g_terrain_relief_r33": g_terrain_r33,
		"g_zfight_v2": g_zf,
		"g_collision_v2": g_col,
		"g_stairs_and_floating": g_sf,
		"g_sprite_mip0_and_doors": g_dm,
		"g_no_black_void_and_outdoor_vis": g_nbv,
		"g_harbor_market_r34": g_harbor_r34,
		"g_outskirts_bridge_mon_r35": g_outskirts_r35,
		"g4_real_play_perf": g4,
		"r35_ui_bright_b_icons": g_r35_ui,
		"r35_scale_and_nonforced_cam": g_r35_cam_scale,
		"r35_live_combat_loop": g_r35_combat,
		"r35_growth_shop_save": g_r35_growth,
		"burst_dir": burst_dir,
	}
	var out_json: String = deliv_dir.path_join("real_play_gate_r35.json")
	_write_json(out_json, report)
	print("[R35 GATE] ALL_PASS=%s -> %s" % [str(all_ok), out_json])
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


# ---------------------------------------------------------------------------
# R35 Gate Implementations
# ---------------------------------------------------------------------------
func _gate_sprite_mip0_and_doors() -> Dictionary:
	var res: Dictionary = super._gate_sprite_mip0_and_doors()
	var r35_extra_ok: bool = true
	var r35_samples: Array[String] = []
	if mats != null and mats.has_method("get_char_sheet_texture"):
		for ck: String in ["baron", "mon_ruin_knight"]:
			var t: Texture2D = mats.call("get_char_sheet_texture", ck) as Texture2D
			if t == null:
				r35_extra_ok = false
				r35_samples.append("NULL:" + ck)
				continue
			var tp: String = t.resource_path
			if tp.is_empty() and t.has_meta(R27HD2DMaterials.META_TEX_PATH):
				tp = str(t.get_meta(R27HD2DMaterials.META_TEX_PATH))
			if not ("round35_xc_systems" in tp):
				r35_extra_ok = false
				r35_samples.append("PATH_MISMATCH:" + ck + "=" + tp)
			var img: Image = t.get_image()
			if t.has_mipmaps() or (img != null and img.has_mipmaps()):
				r35_extra_ok = false
				r35_samples.append("MIPMAP:" + ck)
	res["r35_baron_and_elite_mip0_ok"] = r35_extra_ok
	res["r35_samples"] = r35_samples
	res["pass"] = bool(res.get("pass", false)) and r35_extra_ok
	return res


func _gate_outskirts_bridge_mon_r35() -> Dictionary:
	# Reuses R34 outskirts geometry/bridge/chests verification while validating 10 R35 monsters + Lv.9 Ruin Knight
	if outskirts_builder == null or not outskirts_builder.has_method("get_outskirts_stats"):
		return {"pass": false, "error": "missing_outskirts_builder"}
	var stats: Dictionary = outskirts_builder.call("get_outskirts_stats") as Dictionary
	var b_len: float = float(stats.get("bridge_length_m", 0.0))
	var b_piers: int = int(stats.get("bridge_piers", 0))
	var w_tufts: int = int(stats.get("wheat_tufts", 0))
	var g_tufts: int = int(stats.get("grass_tufts", 0))
	var trees: int = int(stats.get("trees", 0))
	var onpcs: int = int(stats.get("outskirts_npcs", 0))
	var ochests: int = int(stats.get("outskirts_chests", 0))
	var has_npass: bool = bool(stats.get("has_north_pass_exit", false))
	var zones: int = int(stats.get("zones_built", 0))

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("set_seamless_building_state"):
		player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)

	var max_fade: float = _get_fade_alpha_now()
	var min_bridge_y: float = 999.0
	player_ctrl.call("teleport_clean_with_party", Vector3(0.0, 9.05, -84.0), 180.0, 0.0, true)
	await _wait_frames(8, 5)
	var b_wps: Array[Vector3] = [
		Vector3(0.0, 9.05, -91.5),
		Vector3(0.0, 9.88, -122.0),
		Vector3(0.0, 9.05, -158.0),
	]
	var bridge_walk_ok: bool = true
	for bw: Vector3 in b_wps:
		var ok_bw: bool = await _walk_real_to(bw, 1.20, 380, true, 0.0)
		max_fade = maxf(max_fade, _get_fade_alpha_now())
		min_bridge_y = minf(min_bridge_y, player_ctrl.player_body.global_position.y)
		if not ok_bw:
			bridge_walk_ok = false
	bridge_walk_ok = bridge_walk_ok and (max_fade == 0.0) and (min_bridge_y >= 8.5)

	var poi_specs: Array[Array] = [
		["caravan_camp", Vector3(16.0, _sample_outskirts_y(16.0, -173.0, 9.0), -173.0)],
		["wheat_mill", Vector3(-50.0, _sample_outskirts_y(-50.0, -204.0, 10.8), -204.0)],
		["brook_bridge", Vector3(52.0, _sample_outskirts_y(52.0, -196.0, 9.0) + 0.3, -196.0)],
		["vista_overlook", Vector3(58.0, _sample_outskirts_y(58.0, -158.0, 10.6), -158.0)],
		["ancient_ruins", Vector3(0.0, _sample_outskirts_y(0.0, -250.0, 12.0), -250.0)],
		["north_pass", Vector3(0.0, _sample_outskirts_y(0.0, -280.0, 12.5), -280.0)],
	]
	var pois_visited: int = 0
	for ps: Array in poi_specs:
		var p_base: Vector3 = ps[1] as Vector3
		player_ctrl.call("teleport_clean_with_party", p_base + Vector3(0.0, 0.08, 0.0), 180.0, 0.0, true)
		await _wait_frames(6, 3)
		var ok_poi: bool = await _walk_real_to(p_base + Vector3(1.4, 0.08, 0.0), 0.70, 140, false, 0.0)
		if ok_poi:
			pois_visited += 1

	var npass_res: Dictionary = interaction_mgr.interact_with_id("outskirts_north_pass_exit") if interaction_mgr != null else {}
	await _wait_frames(3, 1)
	if interaction_mgr != null:
		interaction_mgr.close_active_ui()
	var npass_interact_ok: bool = bool(npass_res.get("ok", false))

	var cull_town_hidden_ok: bool = true
	var cull_outskirts_vis_ok: bool = true
	if outskirts_builder.has_method("update_distance_culling"):
		outskirts_builder.call("update_distance_culling", Vector3(2.8, 18.0, 44.5))
		for mmi_c: MultiMeshInstance3D in _find_outskirts_foliage_mmis():
			if mmi_c.visible:
				cull_town_hidden_ok = false
		outskirts_builder.call("update_distance_culling", Vector3(0.0, 9.0, -180.0))
		for mmi_c2: MultiMeshInstance3D in _find_outskirts_foliage_mmis():
			if not mmi_c2.visible:
				cull_outskirts_vis_ok = false

	var diag_m: Dictionary = monster_mgr.call("get_monster_diagnostics") as Dictionary if (monster_mgr != null and monster_mgr.has_method("get_monster_diagnostics")) else {}
	var total_mon: int = int(diag_m.get("total_monsters", 0))
	var markers: Array = monster_mgr.call("get_monster_markers") as Array if (monster_mgr != null and monster_mgr.has_method("get_monster_markers")) else []
	var species_set: Dictionary = {}
	var target_mon_id: String = ""
	var target_mon_pos: Vector3 = Vector3.ZERO
	for mv: Variant in markers:
		if mv is Dictionary:
			var md: Dictionary = mv as Dictionary
			var mk: String = str(md.get("kind", ""))
			if not mk.is_empty():
				species_set[mk] = true
			if target_mon_id.is_empty():
				target_mon_id = str(md.get("id", ""))
				target_mon_pos = md.get("pos", Vector3.ZERO) as Vector3
	var species_ok: bool = species_set.has("mon_slime") and species_set.has("mon_wolf") and species_set.has("mon_skeleton") and species_set.has("mon_ruin_knight")

	var alert_triggered_ok: bool = false
	var encounter_hook_ok: bool = false
	if not target_mon_id.is_empty() and monster_mgr != null:
		var chosen_p: Vector3 = target_mon_pos + Vector3(0.0, 0.0, 4.6)
		for off_m: Vector3 in [Vector3(0.0, 0.0, 4.6), Vector3(4.6, 0.0, 0.0), Vector3(-4.6, 0.0, 0.0), Vector3(0.0, 0.0, -4.6)]:
			var cand_m: Vector3 = target_mon_pos + off_m
			cand_m.y = _sample_outskirts_y(cand_m.x, cand_m.z, target_mon_pos.y) + 0.06
			if absf(cand_m.y - target_mon_pos.y) <= 0.8 and (not player_ctrl.has_method("_is_capsule_clear") or bool(player_ctrl.call("_is_capsule_clear", player_ctrl.player_body, cand_m))):
				chosen_p = cand_m
				break
		player_ctrl.call("teleport_clean_with_party", chosen_p, 180.0, 0.0, true)
		_set_playable_active(true, true)
		for _mf: int in range(90):
			await get_tree().process_frame
			var dm_now: Dictionary = monster_mgr.call("get_monster_diagnostics") as Dictionary
			if int(dm_now.get("alert_count", 0)) >= 1:
				alert_triggered_ok = true
				break
		var ev_before: int = _encounter_events_count
		var enc_res: Variant = monster_mgr.call("trigger_outskirts_encounter", target_mon_id, "interact")
		if enc_res is Dictionary:
			var ed: Dictionary = enc_res as Dictionary
			encounter_hook_ok = bool(ed.get("ok", false)) and bool(ed.get("battle_hook_ready", false)) and (_encounter_events_count > ev_before)
		await _wait_frames(4, 2)
		if interaction_mgr != null:
			interaction_mgr.close_active_ui()
		if ui_hud != null and ui_hud.has_method("hide_dialogue"):
			ui_hud.call("hide_dialogue")
		if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")

	var gs: Node = get_node_or_null("/root/GameState")
	var out_chests_opened: int = 0
	for cid: String in _outskirts_chest_ids:
		if _chests_by_id.has(cid):
			if await _approach_and_open_chest(_chests_by_id[cid] as Dictionary, gs):
				out_chests_opened += 1
	var total_opened: int = _count_opened_chests()
	var r35_chests_opened: int = rpg_state.get_opened_chests().size() if rpg_state != null else 0

	var ok: bool = (
		b_len >= 60.0 and b_piers >= 4 and w_tufts >= 2500 and g_tufts >= 2000
		and trees >= 20 and onpcs >= 2 and ochests == 3 and out_chests_opened == 3
		and has_npass and npass_interact_ok and bridge_walk_ok and pois_visited >= 6
		and cull_town_hidden_ok and cull_outskirts_vis_ok
		and total_mon == 10 and markers.size() == 10 and species_ok
		and alert_triggered_ok and encounter_hook_ok
		and total_opened == 20 and _chests.size() == 20 and r35_chests_opened >= 20
	)
	return {
		"pass": ok,
		"bridge_length_m": snappedf(b_len, 0.1),
		"bridge_piers": b_piers,
		"bridge_walk_ok": bridge_walk_ok,
		"wheat_tufts": w_tufts,
		"grass_tufts": g_tufts,
		"total_monsters": total_mon,
		"marker_count": markers.size(),
		"monster_species_ok": species_ok,
		"alert_triggered_ok": alert_triggered_ok,
		"encounter_hook_ok": encounter_hook_ok,
		"total_chests_opened": total_opened,
		"r35_chests_claimed": r35_chests_opened,
	}


func _gate_r35_ui_bright_b_icons() -> Dictionary:
	if rpg_state == null or ui_theme == null:
		return {"pass": false, "error": "missing_rpg_or_theme"}
	_prepare_lv9_showcase_party()
	_set_playable_active(true, true)
	player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.call("teleport_clean_with_party", Vector3(24.95, 0.0, 93.12), -90.0, 12.0, true)
	await _wait_frames(6, 3)

	var hud_diag: Dictionary = ui_hud.call("get_r35_hud_diagnostics") as Dictionary if (ui_hud != null and ui_hud.has_method("get_r35_hud_diagnostics")) else {}
	var hud_ok: bool = (
		not hud_diag.is_empty()
		and bool(hud_diag.get("legacy_clutter_hidden", false))
		and int(hud_diag.get("offscreen_controls", 0)) == 0
		and int(hud_diag.get("explore_icons_non_null", hud_diag.get("active_icons", 0))) >= 4
	)

	# Verify ALL DB entities resolve non-null Texture2D graphical icons
	var db: Dictionary = rpg_state.get_database()
	var missing_icons: Array[String] = []
	for eq_k: Variant in (db.get("equipment", {}) as Dictionary).keys():
		var tex_eq: Variant = ui_theme.call("resolve_equipment_icon", (db["equipment"] as Dictionary)[eq_k])
		if not (tex_eq is Texture2D):
			missing_icons.append("eq:" + str(eq_k))
	for gem_k: Variant in (db.get("chime_gems", {}) as Dictionary).keys():
		var tex_g: Variant = ui_theme.call("resolve_gem_icon", (db["chime_gems"] as Dictionary)[gem_k])
		if not (tex_g is Texture2D):
			missing_icons.append("gem:" + str(gem_k))
	for item_k: Variant in (db.get("items", {}) as Dictionary).keys():
		var tex_i: Variant = ui_theme.call("resolve_item_icon", (db["items"] as Dictionary)[item_k])
		if not (tex_i is Texture2D):
			missing_icons.append("item:" + str(item_k))
	for art_k: Variant in (db.get("arts", {}) as Dictionary).keys():
		var tex_a: Variant = ui_theme.call("resolve_art_icon", (db["arts"] as Dictionary)[art_k])
		if not (tex_a is Texture2D):
			missing_icons.append("art:" + str(art_k))

	# Verify all 5 Growth Menu tabs have 0 offscreen controls and Equipment tab renders 8 slot + 2 gem + picker graphical icons
	var tab_diags: Dictionary = {}
	var tabs_ok: bool = growth_menu_ui != null
	if growth_menu_ui != null:
		for tid: String in ["overview", "equipment", "skills", "items", "party_save"]:
			open_growth_menu(tid)
			await _wait_frames(4, 1)
			var td: Dictionary = growth_menu_ui.call("get_ui_diagnostics") as Dictionary if growth_menu_ui.has_method("get_ui_diagnostics") else {}
			tab_diags[tid] = td
			var off_cnt: int = int(td.get("offscreen_count", 0))
			if off_cnt != 0:
				tabs_ok = false
			if tid == "equipment":
				var eq_icons: int = int(td.get("equip_slot_icon_count", 0))
				var gem_icons: int = int(td.get("gem_slot_icon_count", 0))
				var pick_icons: int = int(td.get("picker_icon_count", 0))
				if eq_icons < 8 or gem_icons < 2 or pick_icons < 1 or not bool(td.get("all_equip_slots_have_icons", eq_icons >= 8)):
					tabs_ok = false
		close_growth_menu()

	var town_diags: Dictionary = {}
	if town_services_ui != null:
		for sv_id: String in ["weapon_shop", "alchemy", "inn_rest", "bakery"]:
			open_town_service(sv_id)
			await _wait_frames(4, 1)
			var svd: Dictionary = town_services_ui.call("get_ui_diagnostics") as Dictionary if town_services_ui.has_method("get_ui_diagnostics") else {}
			town_diags[sv_id] = svd
			if int(svd.get("offscreen_count", 0)) != 0 or int(svd.get("visible_icon_count", 0)) <= 0:
				tabs_ok = false
		close_town_service()

	var ok: bool = hud_ok and missing_icons.is_empty() and tabs_ok
	return {
		"pass": ok,
		"hud_diag": hud_diag,
		"missing_icons_count": missing_icons.size(),
		"missing_icons": missing_icons.slice(0, 20),
		"growth_tab_diags": tab_diags,
		"town_service_diags": town_diags,
	}


func _gate_r35_scale_and_nonforced_cam() -> Dictionary:
	_force_combat_end_quiet()
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")

	var heights: Dictionary = {}
	if monster_mgr != null and monster_mgr.has_method("get_calibrated_heights"):
		heights = monster_mgr.call("get_calibrated_heights") as Dictionary
	elif monster_mgr != null and monster_mgr.has_method("get_monster_diagnostics"):
		heights = (monster_mgr.call("get_monster_diagnostics") as Dictionary).get("species_heights_m", {}) as Dictionary

	var h_slime: float = float(heights.get("mon_slime", 0.0))
	var h_wolf: float = float(heights.get("mon_wolf", 0.0))
	var h_skel: float = float(heights.get("mon_skeleton", 0.0))
	var h_rk: float = float(heights.get("mon_ruin_knight", 0.0))
	var heights_ok: bool = (
		absf(h_slime - 0.85) <= 0.06
		and absf(h_wolf - 1.05) <= 0.06
		and absf(h_skel - 1.64) <= 0.06
		and absf(h_rk - 2.05) <= 0.08
	)

	var baron_scale_ok: bool = false
	var party_heights: Dictionary = {}
	if rpg_state != null:
		rpg_state.set_active_squad(["aren", "baron", "lina"])
		rpg_state.set_leader("aren")
		_sync_party_visuals_from_state()
		if player_ctrl.has_method("get_calibrated_party_heights"):
			party_heights = player_ctrl.call("get_calibrated_party_heights") as Dictionary
			var ch_map: Dictionary = party_heights.get("companion_heights_m", {}) as Dictionary
			if absf(float(ch_map.get("baron", 0.0)) - 1.70) <= 0.05:
				baron_scale_ok = true
		if not baron_scale_ok:
			for comp: Dictionary in player_ctrl.companions:
				if str(comp.get("key", "")) == "baron":
					var cact: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
					if cact != null and float(cact.get_meta("visual_h_m", 0.0)) >= 1.66:
						baron_scale_ok = true

	var force_flag_false: bool = not bool(player_ctrl.get("force_3d_on_combat"))
	player_ctrl.call("set_camera_mode", "overhead", true)
	var wf_pos: Vector3 = Vector3(38.0, _sample_outskirts_y(38.0, -192.0, 9.0), -192.0)
	player_ctrl.call("teleport_clean_with_party", wf_pos + Vector3(0.0, 0.0, 3.0), 180.0, 0.0, true)
	await _wait_frames(6, 3)

	combat_engine.start_encounter([{"species_id": "mon_wolf", "level": 4, "pos": wf_pos}], wf_pos, "wolf_east_1")
	await _wait_frames(8, 3)
	var stayed_overhead: bool = player_ctrl.call("get_camera_mode") == "overhead" and bool(player_ctrl.call("is_combat_camera_active"))

	await _tap_key_async(KEY_V)
	await _wait_frames(8, 3)
	var manual_v_to_free3d: bool = player_ctrl.call("get_camera_mode") == "free_3d"
	_force_combat_end_quiet()

	# Also verify entering from free_3d keeps free_3d!
	player_ctrl.call("set_camera_mode", "free_3d", true)
	await _wait_frames(4, 2)
	combat_engine.start_encounter([{"species_id": "mon_wolf", "level": 4, "pos": wf_pos}], wf_pos, "wolf_east_1")
	await _wait_frames(6, 2)
	var stayed_free3d: bool = player_ctrl.call("get_camera_mode") == "free_3d"
	_force_combat_end_quiet()
	player_ctrl.call("set_camera_mode", "overhead", true)

	var ok: bool = heights_ok and baron_scale_ok and force_flag_false and stayed_overhead and manual_v_to_free3d and stayed_free3d
	return {
		"pass": ok,
		"calibrated_heights_m": heights,
		"party_heights_m": party_heights,
		"heights_ok": heights_ok,
		"baron_scale_ok": baron_scale_ok,
		"force_3d_on_combat": player_ctrl.get("force_3d_on_combat"),
		"stayed_overhead_on_enter": stayed_overhead,
		"manual_v_in_combat_free3d": manual_v_to_free3d,
		"stayed_free3d_on_enter": stayed_free3d,
	}


func _gate_r35_live_combat_loop() -> Dictionary:
	_prepare_lv9_showcase_party()
	_set_playable_active(true, true)
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	player_ctrl.call("set_camera_mode", "overhead", true)
	rpg_state.add_item("item_hi_potion", 3)
	rpg_state.set_quick_item(0, "item_hi_potion")
	rpg_state.add_item("item_flame_flask", 3)
	rpg_state.set_quick_item(1, "item_flame_flask")

	var callout_counts: Dictionary = {}
	var cb: Callable = func(ev: Dictionary) -> void:
		var k: String = str(ev.get("kind", ""))
		callout_counts[k] = int(callout_counts.get(k, 0)) + 1
	combat_engine.combat_callout.connect(cb)

	var rk_pos: Vector3 = Vector3(4.8, _sample_outskirts_y(4.8, -262.0, 12.0), -262.0)
	player_ctrl.call("teleport_clean_with_party", rk_pos + Vector3(0.0, 0.0, 2.8), 180.0, 0.0, true)
	await _wait_frames(6, 4)

	var started: bool = combat_engine.start_encounter([{"species_id": "mon_ruin_knight", "level": 9, "pos": rk_pos, "is_unique": true}], rk_pos, "ruin_knight_boss_1")
	var saw_auto: bool = false
	var saw_cancel: bool = false
	var snap0: Dictionary = combat_engine.get_combat_hud_snapshot()
	var hp0: int = int((snap0.get("target", {}) as Dictionary).get("hp", 0))
	var high_hp_ok: bool = hp0 >= 9500

	for _i: int in range(260):
		await get_tree().process_frame
		var sn: Dictionary = combat_engine.get_combat_hud_snapshot()
		if int((sn.get("target", {}) as Dictionary).get("hp", hp0)) < hp0:
			saw_auto = true
		if bool(sn.get("wind_cancel_ready", false)) and not saw_cancel:
			var ar: Dictionary = combat_engine.trigger_art(0)
			if bool(ar.get("wind_cancel", false)) or int(callout_counts.get("cancel", 0)) > 0:
				saw_cancel = true
				break

	# Test Dodge + Guard/Parry + Break -> Topple -> Gale-Shatter combo + Combat Quick-Item + 3-bar Chain Attack -> Victory
	var dodge_res: Dictionary = combat_engine.trigger_dodge()
	var dodge_ok: bool = bool(dodge_res.get("ok", false))
	var guard_res: Dictionary = (combat_engine.call("trigger_guard") as Dictionary) if combat_engine.has_method("trigger_guard") else {"ok": false}
	var guard_ok: bool = bool(guard_res.get("ok", false))
	combat_engine.trigger_art(1) # aren break
	var s1: String = str((combat_engine.get_combat_hud_snapshot().get("target", {}) as Dictionary).get("combo_stage", ""))
	combat_engine.switch_leader_slot(1)
	combat_engine.trigger_art(1) # baron topple
	var s2: String = str((combat_engine.get_combat_hud_snapshot().get("target", {}) as Dictionary).get("combo_stage", ""))
	rpg_state.swap_squad_member(2, "mia")
	combat_engine.switch_leader_slot(2)
	combat_engine.trigger_art(1) # mia gale_shatter
	var s3: String = str((combat_engine.get_combat_hud_snapshot().get("target", {}) as Dictionary).get("combo_stage", ""))
	var combo_ok: bool = (s1 == "break" and s2 == "topple" and s3 == "gale_shatter")

	var qi_res: Dictionary = combat_engine.use_combat_quick_item(1)
	var qi_ok: bool = bool(qi_res.get("ok", false))

	combat_engine.set("_concert_gauge", 300.0)
	var chain_ok: bool = bool(combat_engine.trigger_concert_chain_attack().get("ok", false))
	for _ca_guard: int in range(20):
		if not bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
			break
		combat_engine.select_chain_attack_art(0)
		await _wait_frames(2, 1)

	for _i: int in range(2600):
		if not combat_engine.is_in_combat():
			break
		await get_tree().process_frame
		var sn_loop: Dictionary = combat_engine.get_combat_hud_snapshot()
		if bool(sn_loop.get("chain_attack_active", false)):
			combat_engine.select_chain_attack_art(0)
			continue
		if int(sn_loop.get("concert_bars", 0)) >= 3:
			combat_engine.trigger_concert_chain_attack()
			continue
		if _i % 45 == 44:
			combat_engine.switch_leader_slot((_i / 45) % 3)
		for si: int in range(5):
			combat_engine.trigger_art(si)

	if combat_engine.is_connected("combat_callout", cb):
		combat_engine.disconnect("combat_callout", cb)

	var banner_vis_instant: bool = ui_hud != null and ui_hud.has_method("is_result_banner_visible") and bool(ui_hud.call("is_result_banner_visible"))
	var modal_flag_unlocked: bool = not _combat_victory_modal_open
	var player_locked_now: bool = true
	if player_ctrl != null:
		player_locked_now = bool(player_ctrl.call("is_input_locked")) if player_ctrl.has_method("is_input_locked") else bool(player_ctrl.get("_input_locked"))
	await _wait_frames(2, 1)
	var post_hud_diag: Dictionary = ui_hud.call("get_r35_hud_diagnostics") as Dictionary if (ui_hud != null and ui_hud.has_method("get_r35_hud_diagnostics")) else {}
	var post_combat_nonblocking_ok: bool = (
		banner_vis_instant
		and modal_flag_unlocked
		and (not player_locked_now)
		and bool(post_hud_diag.get("result_banner_visible", false))
		and bool(post_hud_diag.get("result_banner_nonblocking", false))
		and (not bool(post_hud_diag.get("victory_modal_open", true)))
		and int(post_hud_diag.get("offscreen_controls", 0)) == 0
	)
	_dismiss_victory_modal()

	var victory_ok: bool = (not combat_engine.is_in_combat()) and str(_last_combat_result.get("outcome", "")) == "victory" and int(_last_combat_result.get("exp", 0)) > 0
	var defeated_hidden_ok: bool = false
	if monster_mgr != null and monster_mgr.has_method("get_monster_diagnostics"):
		var dm: Dictionary = monster_mgr.call("get_monster_diagnostics") as Dictionary
		var states: Dictionary = dm.get("active_states", {}) as Dictionary
		defeated_hidden_ok = str(states.get("ruin_knight_boss_1", "")) == "defeated" or not bool(monster_mgr.call("get_nearby_lockable_monster", rk_pos, 3.0).get("id", "") == "ruin_knight_boss_1")

	var time_scale_ok: bool = is_equal_approx(Engine.time_scale, 1.0)
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")

	var ok: bool = started and high_hp_ok and saw_auto and saw_cancel and dodge_ok and guard_ok and combo_ok and qi_ok and chain_ok and victory_ok and post_combat_nonblocking_ok and defeated_hidden_ok and time_scale_ok
	return {
		"pass": ok,
		"started": started,
		"enemy_hp0": hp0,
		"high_hp_ok": high_hp_ok,
		"saw_auto_attack": saw_auto,
		"saw_wind_cancel": saw_cancel,
		"dodge_ok": dodge_ok,
		"guard_ok": guard_ok,
		"combo_stages": [s1, s2, s3],
		"combo_ok": combo_ok,
		"quick_item_ok": qi_ok,
		"chain_attack_ok": chain_ok,
		"victory_ok": victory_ok,
		"post_combat_nonblocking_ok": post_combat_nonblocking_ok,
		"post_combat_hud_diag": post_hud_diag,
		"defeated_hidden_ok": defeated_hidden_ok,
		"time_scale_ok": time_scale_ok,
		"callout_counts": callout_counts,
	}


func _gate_r35_growth_shop_save() -> Dictionary:
	if rpg_state == null:
		return {"pass": false}
	rpg_state.reset_new_game()
	rpg_state.add_battle_rewards(0, 200, 120, 60, 1000, [{"item_id": "item_mat_iron_ore", "qty": 5}, {"item_id": "item_herb", "qty": 6}, {"item_id": "item_mat_slime_gel", "qty": 6}], ["eq_wpn_windwatch_sword", "eq_off_windwatch_shield", "eq_head_windwatch_circlet", "eq_body_windwatch_mail", "eq_feet_windwatch_greaves"])

	# 1. 0-drift equip/unequip across all 8 slots
	var base_st: Dictionary = rpg_state.get_hero_stats("aren")
	rpg_state.auto_equip_best("aren")
	for sl: String in ["weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"]:
		rpg_state.unequip_item("aren", sl)
	for sl2: String in ["weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"]:
		var eq_map: Dictionary = rpg_state.get_equipped_map("aren")
		if not str(eq_map.get(sl2, "")).is_empty():
			return {"pass": false, "error": "unequip_failed:" + sl2}
	# Restore starter defaults and verify 0-drift vs fresh baseline
	var orig_defaults: Dictionary = (rpg_state.get_database()["heroes"]["aren"] as Dictionary).get("default_equipment", {}) as Dictionary
	for sl3: String in orig_defaults.keys():
		rpg_state.equip_item("aren", str(sl3), str(orig_defaults[sl3]))
	var after_st: Dictionary = rpg_state.get_hero_stats("aren")
	var zero_drift: bool = int(base_st["atk"]) == int(after_st["atk"]) and int(base_st["def"]) == int(after_st["def"]) and int(base_st["max_hp"]) == int(after_st["max_hp"])

	# 2. Hawk Smithy +1 Forge & Alchemy Synth & Inn Bonus EXP Redeem
	var forge_res: Dictionary = rpg_state.enhance_equipment("eq_wpn_wind_blade")
	var forge_ok: bool = bool(forge_res.get("ok", false))

	var rec_list: Array[Dictionary] = rpg_state.get_alchemy_recipes()
	var synth_ok: bool = false
	if not rec_list.is_empty():
		var sres: Dictionary = rpg_state.synthesize_recipe(str(rec_list[0].get("id", "rec_hi_potion")))
		synth_ok = bool(sres.get("ok", false))

	var lv_before: int = int(rpg_state.get_hero_stats("aren").get("level", 1))
	var inn_res: Dictionary = rpg_state.redeem_bonus_exp("aren", 180)
	var lv_after: int = int(rpg_state.get_hero_stats("aren").get("level", 1))
	var inn_ok: bool = bool(inn_res.get("ok", false)) and (lv_after > lv_before)

	# 3. Mia active squad swap -> live sprite key == "mia"
	var swap_ok: bool = rpg_state.swap_squad_member(2, "mia")
	_sync_party_visuals_from_state()
	var mia_sprite_ok: bool = false
	for comp: Dictionary in player_ctrl.companions:
		var cact: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if cact != null and cact.char_key == "mia":
			mia_sprite_ok = true

	# 4. Atomic Save & Load roundtrip
	var save_p: String = "user://windbell_r35_gate_verify.json"
	var sv_err: Error = rpg_state.save_atomic(save_p)
	var gold_before: int = rpg_state.get_gold()
	rpg_state.reset_new_game()
	var ld_res: Dictionary = rpg_state.load_save(save_p)
	var load_ok: bool = (sv_err == OK) and bool(ld_res.get("ok", false)) and rpg_state.get_gold() == gold_before and rpg_state.get_active_squad().has("mia")

	# Clean up test save file
	for ext: String in ["", ".bak", ".tmp"]:
		var abs_f: String = ProjectSettings.globalize_path(save_p + ext)
		if FileAccess.file_exists(abs_f):
			DirAccess.remove_absolute(abs_f)

	var ok: bool = zero_drift and forge_ok and synth_ok and inn_ok and swap_ok and mia_sprite_ok and load_ok
	return {
		"pass": ok,
		"zero_drift_8slots": zero_drift,
		"forge_plus1_ok": forge_ok,
		"alchemy_synth_ok": synth_ok,
		"inn_bonus_exp_ok": inn_ok,
		"mia_swap_ok": swap_ok,
		"mia_live_sprite_ok": mia_sprite_ok,
		"atomic_save_load_ok": load_ok,
	}


func _run_g4_only() -> int:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var deliv_dir: String = _project_root().path_join("deliverables/round35")
	_ensure_dir(deliv_dir)
	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
	_suppress_live_combat_triggers = true
	var g4: Dictionary = await _gate_g4_perf_r35(deliv_dir)
	_release_all_keys()
	print("[R35 G4_ONLY] %s" % JSON.stringify(g4))
	get_tree().quit(0 if bool(g4.get("pass", false)) else 1)
	return 0 if bool(g4.get("pass", false)) else 1


func _gate_g4_perf_r35(deliv_dir: String) -> Dictionary:
	_prepare_lv9_showcase_party()
	var pb: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb != null and player_ctrl != null and player_ctrl.player_cam != null:
		pb.global_position = player_ctrl.player_cam.global_position - player_ctrl.player_cam.global_transform.basis.z * 3.5
	await _wait_frames(18, 6)

	player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")
	await _wait_frames(8, 4)

	var frame_ms_list: Array[float] = []
	var dc_list: Array[int] = []
	var obj_list: Array[int] = []
	var prim_list: Array[int] = []
	var phases: Array[String] = []
	var gpu_ms_list: Array[float] = []
	var cpu_ms_list: Array[float] = []
	var vp_rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	await _tap_key_async(KEY_1)
	_step_seamless_buildings_and_chests(0.05, true)
	await _wait_frames(3, 2)
	var prev_us: int = Time.get_ticks_usec()
	_send_key(KEY_W, true)
	_send_key(KEY_Q, true)
	var t0: int = Time.get_ticks_usec()
	var ph0_frames: int = 0
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < 1.65 or ph0_frames < 115:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "ext_plaza_overhead_orbit", frame_ms_list, dc_list, obj_list, prim_list, phases)
		gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		ph0_frames += 1
		if ph0_frames == 1:
			t0 = Time.get_ticks_usec()
			if pb != null and is_instance_valid(pb):
				pb.visible = false
				pb.queue_free()
				pb = null
	_send_key(KEY_Q, false)
	_send_key(KEY_W, false)

	await _tap_key_async(KEY_V)
	await _wait_frames(2, 2)
	for spot_pair: Array in [
		[KEY_2, "ext_crown_free3d", 1.5, KEY_D, KEY_R],
		[KEY_6, "ext_harbor_arcade_free3d", 1.55, KEY_W, KEY_Q],
		[KEY_8, "ext_north_bridge_free3d", 1.55, KEY_W, KEY_Q],
		[KEY_9, "ext_outskirts_vista_free3d", 1.55, KEY_W, KEY_Q],
	]:
		await _tap_key_async(int(spot_pair[0]) as Key)
		_step_seamless_buildings_and_chests(0.05, true)
		await _wait_frames(3, 2)
		prev_us = Time.get_ticks_usec()
		_send_key(int(spot_pair[3]) as Key, true)
		_send_key(int(spot_pair[4]) as Key, true)
		var ts: int = Time.get_ticks_usec()
		while float(Time.get_ticks_usec() - ts) / 1000000.0 < float(spot_pair[2]):
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, str(spot_pair[1]), frame_ms_list, dc_list, obj_list, prim_list, phases)
			gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		_send_key(int(spot_pair[3]) as Key, false)
		_send_key(int(spot_pair[4]) as Key, false)

	await _tap_key_async(KEY_V)
	for int_bid: String in ["mayor_manor", "guild_hall"]:
		if _buildings_by_id.has(int_bid):
			var b: Dictionary = _buildings_by_id[int_bid] as Dictionary
			var l2w: Callable = b["local_to_world"] as Callable
			player_ctrl.call("teleport_clean_with_party", l2w.call(Vector3(0.0, 0.06, 2.6)) as Vector3, 180.0, 0.0, true)
			_step_seamless_buildings_and_chests(0.45, true)
			await _wait_frames(8, 4)
			prev_us = Time.get_ticks_usec()
			_send_key(KEY_W, true)
			var ti: int = Time.get_ticks_usec()
			while float(Time.get_ticks_usec() - ti) / 1000000.0 < 1.45:
				await get_tree().process_frame
				prev_us = _record_perf(prev_us, "int_seamless_%s" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
				gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
				cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			_send_key(KEY_W, false)

	# Live R35 Seamless Combat Phase (HD-2D Overhead + Manual [V] Free 3D)
	player_ctrl.call("set_camera_mode", "overhead", true)
	var c_pos: Vector3 = Vector3(4.8, _sample_outskirts_y(4.8, -262.0, 12.0), -262.0)
	player_ctrl.call("teleport_clean_with_party", c_pos + Vector3(0.0, 0.0, 2.4), 180.0, 0.0, true)
	_step_seamless_buildings_and_chests(0.05, true)
	await _wait_frames(6, 3)
	combat_engine.start_encounter([{"species_id": "mon_ruin_knight", "world_monster_id": "ruin_knight_boss_1", "level": 9, "pos": c_pos, "is_unique": true}], c_pos, "ruin_knight_boss_1")
	await _wait_frames(2, 1)
	prev_us = Time.get_ticks_usec()
	var tc1: int = Time.get_ticks_usec()
	var art_tick: int = 0
	var c1_frames: int = 0
	while (float(Time.get_ticks_usec() - tc1) / 1000000.0 < 1.8 or c1_frames < 210) and combat_engine.is_in_combat():
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "r35_live_combat_hd2d", frame_ms_list, dc_list, obj_list, prim_list, phases)
		gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		c1_frames += 1
		art_tick += 1
		if art_tick % 65 == 20:
			combat_engine.trigger_art(0)
	if combat_engine.is_in_combat():
		await _tap_key_async(KEY_V)
		await _wait_frames(2, 1)
		prev_us = Time.get_ticks_usec()
		var tc2: int = Time.get_ticks_usec()
		var c2_frames: int = 0
		while (float(Time.get_ticks_usec() - tc2) / 1000000.0 < 1.5 or c2_frames < 180 or frame_ms_list.size() < 1620) and combat_engine.is_in_combat():
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, "r35_live_combat_free3d", frame_ms_list, dc_list, obj_list, prim_list, phases)
			gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			c2_frames += 1
	_force_combat_end_quiet()
	RenderingServer.viewport_set_measure_render_time(vp_rid, false)
	player_ctrl.call("set_camera_mode", "overhead", true)
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")

	var ph_order: Array[String] = []
	var ph_stats: Dictionary = {}
	for i_p: int in range(frame_ms_list.size()):
		var pn: String = phases[i_p]
		if not ph_stats.has(pn):
			ph_order.append(pn)
			ph_stats[pn] = {"n": 0, "ms": 0.0, "max_ms": 0.0, "gpu": 0.0, "cpu": 0.0, "dc": 0}
		var ps: Dictionary = ph_stats[pn] as Dictionary
		var fms: float = frame_ms_list[i_p]
		ps["n"] = int(ps["n"]) + 1
		ps["ms"] = float(ps["ms"]) + fms
		ps["max_ms"] = maxf(float(ps["max_ms"]), fms)
		ps["gpu"] = float(ps["gpu"]) + (gpu_ms_list[i_p] if i_p < gpu_ms_list.size() else 0.0)
		ps["cpu"] = float(ps["cpu"]) + (cpu_ms_list[i_p] if i_p < cpu_ms_list.size() else 0.0)
		ps["dc"] = int(ps["dc"]) + dc_list[i_p]
		if i_p >= 60 and fms > 16.5:
			print("[R35 G4 SPIKE] f=%d phase=%s ms=%.2f gpu=%.2f cpu=%.2f dc=%d" % [
				i_p, pn, fms,
				gpu_ms_list[i_p] if i_p < gpu_ms_list.size() else 0.0,
				cpu_ms_list[i_p] if i_p < cpu_ms_list.size() else 0.0,
				dc_list[i_p]
			])
	for pn_out: String in ph_order:
		var ps2: Dictionary = ph_stats[pn_out] as Dictionary
		var cnt: float = maxf(1.0, float(ps2["n"]))
		print("[R35 G4 PHASE] %-26s n=%3d avg=%.2f max=%.2f gpu=%.2f cpu=%.2f dc=%d" % [
			pn_out, int(ps2["n"]), float(ps2["ms"]) / cnt, float(ps2["max_ms"]),
			float(ps2["gpu"]) / cnt, float(ps2["cpu"]) / cnt, int(round(float(ps2["dc"]) / cnt))
		])

	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i: int in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], dc_list[i], obj_list[i], prim_list[i], phases[i]])
	var f_csv: FileAccess = FileAccess.open(deliv_dir.path_join("real_play_frame_times_r35.csv"), FileAccess.WRITE)
	if f_csv != null:
		f_csv.store_string("\n".join(csv_lines) + "\n")
		f_csv.close()

	var all_st: Dictionary = _compute_stats(frame_ms_list)
	var cold_slice: Array[float] = []
	var steady_slice: Array[float] = []
	for i: int in range(frame_ms_list.size()):
		if i < 60:
			cold_slice.append(frame_ms_list[i])
		else:
			steady_slice.append(frame_ms_list[i])
	var cold_st: Dictionary = _compute_stats(cold_slice)
	var steady_st: Dictionary = _compute_stats(steady_slice)
	var cold_af1: Array[float] = []
	for i: int in range(2, cold_slice.size()):
		cold_af1.append(cold_slice[i])
	var cold_af1_st: Dictionary = _compute_stats(cold_af1)

	var dc_sum: int = 0
	var dc_max: int = 0
	for dcv: int in dc_list:
		dc_sum += dcv
		dc_max = maxi(dc_max, dcv)
	var n: int = maxi(1, dc_list.size())
	var post_f1_spikes: int = int(steady_st["spikes_over_33ms"]) + int(cold_af1_st["spikes_over_33ms"])
	var pass_ok: bool = (
		frame_ms_list.size() >= 1500
		and float(steady_st["avg_fps"]) >= 60.0
		and float(steady_st["low_1pct_fps"]) >= 55.0
		and float(steady_st["low_01pct_fps"]) >= 45.0
		and post_f1_spikes == 0
	)
	var perf_summary: Dictionary = {
		"pass": pass_ok,
		"frames": frame_ms_list.size(),
		"avg_fps": all_st["avg_fps"],
		"low_1pct_fps": all_st["low_1pct_fps"],
		"low_01pct_fps": all_st["low_01pct_fps"],
		"max_ms": all_st["max_ms"],
		"spikes_over_33ms": all_st["spikes_over_33ms"],
		"post_f1_spikes_over_33ms": post_f1_spikes,
		"cold_start": cold_st,
		"steady_state": steady_st,
		"draw_calls_avg": dc_sum / n,
		"draw_calls_max": dc_max,
	}
	var perf_samples: Dictionary = perf_summary.duplicate(true)
	perf_samples["frame_ms_samples"] = frame_ms_list
	perf_samples["draw_call_samples"] = dc_list
	perf_samples["phase_labels"] = phases
	_write_json(deliv_dir.path_join("perf_samples_r35.json"), perf_samples)
	return perf_summary
