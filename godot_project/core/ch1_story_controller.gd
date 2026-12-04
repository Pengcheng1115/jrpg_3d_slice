extends Node
class_name Ch1StoryController

## Chapter 1 Story Controller for R43 (Proposal X + Warm-Night/Dawn Lighting).
## Drives all 8 Chapter 1 scenes (C1_S01..C1_S08) from `res://data/round43/act1_chapter1.json`
## with real spatial anchors, 3 color-coded valve levers, staged NPC actors,
## dialogue choices, C1_S02 Kai Boss combat hook, C1_S05 Wind Seal Awakening,
## C1_S06 bronze key + Kai companion enablement, and atmosphere transitions.

const STORY_JSON_PATH: String = "res://data/round43/act1_chapter1.json"
const FALLBACK_JSON_PATH: String = "res://data/dialogue/act1_chapter1.json"
const R43_CHARS_DIR: String = "res://assets/round43/sprites/chars"
const R41_SPRITE_SHADER_PATH: String = "res://shaders/round41/r41_hd2d_sprite.gdshader"
const R39_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"

const STAGED_CHAR_HEIGHTS_M: Dictionary = {
	"kai": 1.72,
	"vera": 1.68,
	"lorne": 1.76,
	"inspector": 1.72,
	"church_inspector": 1.72,
	"morris": 1.66,
	"mia": 1.56,
}

const VALVE_SPECS: Array[Dictionary] = [
	{"id": "red", "name": "ValveRed", "x": -256.8, "z": -4.65, "color": Color(0.48, 0.22, 0.20)},
	{"id": "blue", "name": "ValveBlue", "x": -259.0, "z": -4.65, "color": Color(0.22, 0.36, 0.50)},
	{"id": "yellow", "name": "ValveYellow", "x": -261.2, "z": -4.65, "color": Color(0.56, 0.42, 0.20)},
]

var _scene_host: Node = null
var _rpg_state: Object = null
var _ui_hud: Node = null
var _lighting_rig: Node = null
var _combat_engine: Node = null
var _interaction_mgr: Node = null
var _party_visuals: Object = null
var _player_ctrl: Node = null
var _mats: Object = null
var _combat_vfx: Node = null
var _monster_mgr: Node = null

var _scenes_by_id: Dictionary = {}
var _scene_nodes_by_id: Dictionary = {}
var _scene_order: Array[String] = []

var _story_props_root: Node3D = null
var _staged_actors_root: Node3D = null
var _staged_actors: Dictionary = {} # char_key -> {body/root, actor, pos}
var _cutscene_lights: Array[OmniLight3D] = []
var _valve_levers: Array[Dictionary] = []
var _valves_unlocked: bool = false

var _story_active: bool = false
var _active_scene_id: String = ""
var _current_node_id: String = ""
var _pending_combat_scene_id: String = ""
var _pending_combat_resume_node_id: String = ""
var _waiting_for_awakening_dismiss: bool = false
var _awakening_resume_node_id: String = ""
var _awakening_wait_elapsed: float = 0.0
var _vfx_pulse_timer: float = 0.0
var _c1_s02_auto_armed: bool = true
var _c1_s02_rearm_on_exit: bool = false
var _cutscene_froze_companions: bool = false
var _story_locked_input: bool = false
var _completed_scenes: Array[String] = []
var _sprite_shader_cache: Shader = null


func setup(
	scene_host: Node,
	rpg_state: Object,
	ui_hud: Node,
	lighting_rig: Node,
	combat_engine: Node,
	interaction_mgr: Node,
	party_visuals: Object
) -> void:
	_scene_host = scene_host
	_rpg_state = rpg_state
	_ui_hud = ui_hud
	_lighting_rig = lighting_rig
	_combat_engine = combat_engine
	_interaction_mgr = interaction_mgr
	_party_visuals = party_visuals

	_player_ctrl = _resolve_player_ctrl()
	_mats = _resolve_mats()
	_combat_vfx = _scene_host.get("combat_vfx") as Node if _scene_host != null else null
	_monster_mgr = _scene_host.get("monster_mgr") as Node if _scene_host != null else null

	_load_story_data()
	_ensure_world_containers()
	_build_c1_s01_valve_levers()
	_bind_hud_and_signals()
	_sync_persisted_state_on_setup()


func _resolve_player_ctrl() -> Node:
	if _party_visuals is Node:
		var pv_node: Node = _party_visuals as Node
		if pv_node.get("player_body") != null or pv_node.has_method("set_input_locked"):
			return pv_node
	if _scene_host != null:
		var pc_v: Variant = _scene_host.get("player_ctrl")
		if pc_v is Node:
			return pc_v as Node
	return null


func _resolve_mats() -> Object:
	if _scene_host != null:
		var m_v: Variant = _scene_host.get("mats")
		if m_v != null:
			return m_v
	if _player_ctrl != null:
		var pm_v: Variant = _player_ctrl.get("_mats")
		if pm_v != null:
			return pm_v
	return null


func _load_story_data() -> void:
	_scenes_by_id.clear()
	_scene_nodes_by_id.clear()
	_scene_order.clear()

	var raw_json: String = ""
	for cand_p: String in [STORY_JSON_PATH, FALLBACK_JSON_PATH]:
		var abs_p: String = ProjectSettings.globalize_path(cand_p)
		if FileAccess.file_exists(abs_p):
			raw_json = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(cand_p):
			raw_json = FileAccess.get_file_as_string(cand_p)
		if not raw_json.is_empty():
			break

	if raw_json.is_empty():
		push_error("Ch1StoryController: failed to locate act1_chapter1.json")
		return

	var parsed: Variant = JSON.parse_string(raw_json)
	if not (parsed is Dictionary):
		push_error("Ch1StoryController: invalid JSON root in act1_chapter1.json")
		return

	var root_d: Dictionary = parsed as Dictionary
	var scenes_v: Variant = root_d.get("scenes", [])
	if not (scenes_v is Array):
		return

	for sc_v: Variant in (scenes_v as Array):
		if not (sc_v is Dictionary):
			continue
		var sc: Dictionary = sc_v as Dictionary
		var sid: String = String(sc.get("scene_id", "")).strip_edges()
		if sid.is_empty():
			continue
		_scenes_by_id[sid] = sc
		_scene_order.append(sid)
		var nmap: Dictionary = {}
		var nodes_v: Variant = sc.get("nodes", [])
		if nodes_v is Array:
			for nv: Variant in (nodes_v as Array):
				if nv is Dictionary:
					var nd: Dictionary = nv as Dictionary
					var nid: String = String(nd.get("id", ""))
					if not nid.is_empty():
						nmap[nid] = nd
		_scene_nodes_by_id[sid] = nmap


func _ensure_world_containers() -> void:
	var parent_3d: Node = _scene_host if _scene_host != null else self
	if _story_props_root == null or not is_instance_valid(_story_props_root):
		_story_props_root = Node3D.new()
		_story_props_root.name = "Ch1StoryPropsRoot"
		parent_3d.add_child(_story_props_root)
	if _staged_actors_root == null or not is_instance_valid(_staged_actors_root):
		_staged_actors_root = Node3D.new()
		_staged_actors_root.name = "Ch1StagedActorsRoot"
		parent_3d.add_child(_staged_actors_root)


func _bind_hud_and_signals() -> void:
	if _ui_hud != null and is_instance_valid(_ui_hud):
		if _ui_hud.has_method("bind_story_controller"):
			_ui_hud.call("bind_story_controller", self)
		if _ui_hud.has_signal("dialogue_advance_requested"):
			var cb: Callable = Callable(self, "_on_hud_dialogue_advance_requested")
			if not _ui_hud.is_connected("dialogue_advance_requested", cb):
				_ui_hud.connect("dialogue_advance_requested", cb)
	if _rpg_state != null and (_rpg_state is Object):
		if _rpg_state.has_signal("state_changed"):
			var sc_cb: Callable = Callable(self, "_on_rpg_state_changed")
			if not _rpg_state.is_connected("state_changed", sc_cb):
				_rpg_state.connect("state_changed", sc_cb)


func _sync_persisted_state_on_setup() -> void:
	sync_from_state()


func sync_from_state() -> void:
	_story_active = false
	_active_scene_id = ""
	_current_node_id = ""
	_pending_combat_scene_id = ""
	_pending_combat_resume_node_id = ""
	_waiting_for_awakening_dismiss = false
	_awakening_resume_node_id = ""
	_awakening_wait_elapsed = 0.0
	_vfx_pulse_timer = 0.0
	_c1_s02_rearm_on_exit = false
	_clear_staged_actors()
	_restore_party_after_cutscene()

	if _ui_hud != null and is_instance_valid(_ui_hud):
		_ui_hud.set_meta("ch1_story_active", false)
		if _ui_hud.has_method("is_choice_menu_open") and bool(_ui_hud.call("is_choice_menu_open")):
			if _ui_hud.has_method("hide_dialogue_choices"):
				_ui_hud.call("hide_dialogue_choices")
		if _ui_hud.has_method("is_dialogue_visible") and bool(_ui_hud.call("is_dialogue_visible")):
			if _ui_hud.has_method("hide_dialogue"):
				_ui_hud.call("hide_dialogue")
		if _ui_hud.has_method("hide_wind_seal_banner"):
			_ui_hud.call("hide_wind_seal_banner")

	if _rpg_state == null:
		_c1_s02_auto_armed = false
		_completed_scenes.clear()
		if _lighting_rig != null and _lighting_rig.has_method("set_story_atmosphere"):
			_lighting_rig.call("set_story_atmosphere", "day", 0.0)
		return

	var stage: int = _get_ch1_stage()
	_completed_scenes.clear()
	for si: int in range(1, 9):
		var sid_k: String = "C1_S0%d" % si
		if stage >= si or bool(_get_ch1_flag("%s_COMPLETED" % sid_k)):
			_completed_scenes.append(sid_k)

	_c1_s02_auto_armed = (stage == 1)

	var atmo: String = _get_saved_atmosphere_override()
	if atmo.is_empty():
		if stage >= 4 and stage <= 7:
			atmo = "warm_night"
		elif stage >= 8:
			atmo = "dawn_mist"
		else:
			atmo = "day"
	if _lighting_rig != null and _lighting_rig.has_method("set_story_atmosphere"):
		_lighting_rig.call("set_story_atmosphere", atmo, 0.0)

	_sync_valves_and_kai_from_state()


func _sync_valves_and_kai_from_state() -> void:
	if _rpg_state == null:
		return
	var stage: int = _get_ch1_stage()
	if stage >= 1 or bool(_get_ch1_flag("C1_S01_COMPLETED")):
		_set_valves_unlocked(true)
	else:
		_set_valves_unlocked(false)

	var kai_on: bool = _is_kai_companion_active()
	if _combat_engine != null and _combat_engine.has_method("set_guest_ally_enabled"):
		_combat_engine.call("set_guest_ally_enabled", "kai", kai_on)


func _on_rpg_state_changed(section: String) -> void:
	if section in ["save", "reset"]:
		sync_from_state()
	elif section == "ch1_story":
		_sync_valves_and_kai_from_state()
		if not _story_active and _pending_combat_scene_id.is_empty() and not _waiting_for_awakening_dismiss:
			var st: int = _get_ch1_stage()
			_c1_s02_auto_armed = (st == 1)
			_completed_scenes.clear()
			for si: int in range(1, 9):
				var sid_k: String = "C1_S0%d" % si
				if st >= si or bool(_get_ch1_flag("%s_COMPLETED" % sid_k)):
					_completed_scenes.append(sid_k)


func _on_hud_dialogue_advance_requested() -> void:
	if is_story_dialogue_active():
		handle_story_input(KEY_E)


func _make_lever_world_mat(tex_key: String, tint: Color, roughness: float, metallic: float) -> Material:
	if _mats != null and _mats.has_method("get_world_mat"):
		var wmat_v: Variant = _mats.call("get_world_mat", tex_key, Vector2.ONE, tint, false, false, 0.0, Color.BLACK)
		if wmat_v is Material:
			return wmat_v as Material
	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = tint
	fallback.roughness = roughness
	fallback.metallic = metallic
	return fallback


func _make_lever_bronze_mat(dark_patina: bool = false) -> Material:
	if _mats != null and _mats.has_method("get_highlands_bronze_mat"):
		var bmat_v: Variant = _mats.call("get_highlands_bronze_mat", dark_patina)
		if bmat_v is Material:
			return bmat_v as Material
	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = Color(0.36, 0.31, 0.24) if dark_patina else Color(0.60, 0.47, 0.28)
	fallback.roughness = 0.44
	fallback.metallic = 0.62
	return fallback


func _register_lever_mesh(parent: Node, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 75.0
	parent.add_child(mi)
	return mi


func _build_c1_s01_valve_levers() -> void:
	if _story_props_root == null or not _valve_levers.is_empty():
		return

	var stone_mat: Material = _make_lever_world_mat("curb_stone", Color(0.76, 0.75, 0.72), 0.85, 0.05)
	var iron_mat: Material = _make_lever_bronze_mat(true)

	for spec: Dictionary in VALVE_SPECS:
		var holder: Node3D = Node3D.new()
		holder.name = String(spec["name"])
		holder.position = Vector3(float(spec["x"]), 9.03, float(spec["z"]))
		_story_props_root.add_child(holder)

		# 1. Weathered carved stone block base
		var ped_mesh: BoxMesh = BoxMesh.new()
		ped_mesh.size = Vector3(0.50, 0.44, 0.50)
		_register_lever_mesh(holder, ped_mesh, stone_mat, Vector3(0.0, 0.22, 0.0))

		var pivot: Node3D = Node3D.new()
		pivot.name = "LeverPivot"
		pivot.position = Vector3(0.0, 0.44, 0.0)
		pivot.rotation_degrees = Vector3(24.0, 0.0, 0.0)
		holder.add_child(pivot)

		# 2. Forged iron lever shaft
		var shaft_mesh: CylinderMesh = CylinderMesh.new()
		shaft_mesh.top_radius = 0.036
		shaft_mesh.bottom_radius = 0.048
		shaft_mesh.height = 0.68
		shaft_mesh.radial_segments = 6
		_register_lever_mesh(pivot, shaft_mesh, iron_mat, Vector3(0.0, 0.34, 0.0))

		# 3. Small recessed muted ruby/sapphire/amber iron-rimmed rune cap on stone housing
		var col_v: Color = spec["color"] as Color
		var rune_mat: StandardMaterial3D = StandardMaterial3D.new()
		rune_mat.albedo_color = col_v
		rune_mat.roughness = 0.42
		rune_mat.metallic = 0.25
		rune_mat.emission_enabled = true
		rune_mat.emission = col_v
		rune_mat.emission_energy_multiplier = 0.28

		var cap_mesh: CylinderMesh = CylinderMesh.new()
		cap_mesh.top_radius = 0.072
		cap_mesh.bottom_radius = 0.088
		cap_mesh.height = 0.05
		cap_mesh.radial_segments = 8
		_register_lever_mesh(holder, cap_mesh, rune_mat, Vector3(0.0, 0.45, 0.0))

		_valve_levers.append({
			"id": String(spec["id"]),
			"holder": holder,
			"pivot": pivot,
			"orb_mat": rune_mat,
			"base_color": col_v,
		})


func _set_valves_unlocked(unlocked: bool) -> void:
	_valves_unlocked = unlocked
	for v: Dictionary in _valve_levers:
		var piv: Node3D = v.get("pivot", null) as Node3D
		if piv != null and is_instance_valid(piv):
			piv.rotation_degrees.x = -34.0 if unlocked else 24.0
		var omat: StandardMaterial3D = v.get("orb_mat", null) as StandardMaterial3D
		if omat != null:
			var col: Color = Color(0.28, 0.56, 0.48) if unlocked else (v.get("base_color", Color.WHITE) as Color)
			omat.albedo_color = col
			omat.emission = col
			omat.emission_energy_multiplier = 0.55 if unlocked else 0.28


# ============================================================================
# Public API (Contract for @kai-combat-world-hooks & @r43-art-and-gate)
# ============================================================================

func is_story_dialogue_active() -> bool:
	return _story_active or _waiting_for_awakening_dismiss


func is_active() -> bool:
	return is_story_dialogue_active()


func advance() -> bool:
	return handle_story_input(KEY_E)


func is_actor_staged(char_key: String) -> bool:
	var k: String = _normalize_char_key(char_key)
	return _staged_actors.has(k)


func is_deferring_golem_awakening() -> bool:
	if _pending_combat_scene_id == "C1_S02":
		return true
	if _rpg_state != null:
		var stage: int = _get_ch1_stage()
		if bool(_get_ch1_flag("C1_S01_COMPLETED")) and stage < 5:
			return true
	return false


func handle_story_input(physical_keycode: int) -> bool:
	if _waiting_for_awakening_dismiss:
		if physical_keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
			if _ui_hud != null and _ui_hud.has_method("is_wind_seal_cutscene_active") and bool(_ui_hud.call("is_wind_seal_cutscene_active")):
				if _ui_hud.has_method("dismiss_wind_seal_cutscene"):
					_ui_hud.call("dismiss_wind_seal_cutscene")
			_finish_awakening_wait_and_resume()
			return true
		return true

	if not _story_active:
		return false

	if _ui_hud != null and _ui_hud.has_method("is_choice_menu_open") and bool(_ui_hud.call("is_choice_menu_open")):
		if _ui_hud.has_method("handle_choice_key_input"):
			_ui_hud.call("handle_choice_key_input", physical_keycode)
		return true

	if physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_advance_current_node()
		return true

	return true


func get_nearby_story_prompt(player_pos: Vector3) -> String:
	if is_story_dialogue_active() or _is_in_combat():
		return ""
	var hit: Dictionary = _find_matching_trigger(player_pos)
	if hit.is_empty():
		return ""
	return String(hit.get("prompt", ""))


func try_interact_near_player(player_pos: Vector3) -> bool:
	if is_story_dialogue_active() or _is_in_combat():
		return false
	var hit: Dictionary = _find_matching_trigger(player_pos)
	if hit.is_empty():
		return false
	var sid: String = String(hit.get("scene_id", ""))
	if sid.is_empty():
		return false
	return trigger_scene(sid)


func trigger_scene(scene_id: String) -> bool:
	var sid: String = scene_id.strip_edges()
	if not _scenes_by_id.has(sid):
		push_warning("Ch1StoryController: unknown scene_id '%s'" % sid)
		return false

	var sc: Dictionary = _scenes_by_id[sid] as Dictionary
	var nodes: Array = sc.get("nodes", []) as Array
	if nodes.is_empty():
		return false

	_close_conflicting_menus()
	_clear_staged_actors()
	_pending_combat_scene_id = ""
	_pending_combat_resume_node_id = ""
	_waiting_for_awakening_dismiss = false
	_awakening_resume_node_id = ""
	_awakening_wait_elapsed = 0.0

	_active_scene_id = sid
	_current_node_id = String((nodes[0] as Dictionary).get("id", ""))
	_story_active = true

	if _player_ctrl != null and _player_ctrl.has_method("set_input_locked"):
		_player_ctrl.call("set_input_locked", true)
		_story_locked_input = true
	if _ui_hud != null:
		_ui_hud.set_meta("ch1_story_active", true)
		if _ui_hud.has_method("hide_interact_prompt"):
			_ui_hud.call("hide_interact_prompt")

	_prepare_scene_staging(sid)
	_present_current_node()
	return true


func on_combat_ended(victory: bool, enemy_ids: Array) -> void:
	var was_c1_s02_pending: bool = (_pending_combat_scene_id == "C1_S02")
	var resume_nid: String = _pending_combat_resume_node_id if was_c1_s02_pending else "C1_S02_020"
	var matched_boss: bool = enemy_ids.is_empty() and was_c1_s02_pending
	for eid_v: Variant in enemy_ids:
		var eid_s: String = String(eid_v).to_lower()
		if "siphon_golem" in eid_s or "mon_siphon_golem" in eid_s:
			matched_boss = true
			break

	var stage: int = _get_ch1_stage()
	var s02_pending_by_stage: bool = (stage == 1 and not bool(_get_ch1_flag("C1_S02_COMPLETED")))
	if not was_c1_s02_pending and not (s02_pending_by_stage and matched_boss):
		return

	_pending_combat_scene_id = ""
	_pending_combat_resume_node_id = ""

	if not victory:
		if not _is_kai_companion_active() and _combat_engine != null and _combat_engine.has_method("set_guest_ally_enabled"):
			_combat_engine.call("set_guest_ally_enabled", "kai", false)
		if stage == 1:
			_c1_s02_auto_armed = false
			_c1_s02_rearm_on_exit = true
			_show_toast("未能击破汲风魔像，重整后靠近井口按 [E] 可再次迎战！", 3.2)
		return

	if not matched_boss:
		return

	_active_scene_id = "C1_S02"
	_current_node_id = resume_nid if not resume_nid.is_empty() else "C1_S02_020"
	_story_active = true
	_c1_s02_auto_armed = false
	_c1_s02_rearm_on_exit = false
	if _ui_hud != null:
		if _ui_hud.has_method("hide_victory_modal"):
			_ui_hud.call("hide_victory_modal")
		_ui_hud.set_meta("ch1_story_active", true)
	if _player_ctrl != null and _player_ctrl.has_method("set_input_locked"):
		_player_ctrl.call("set_input_locked", true)
		_story_locked_input = true
	_spawn_staged_actor("kai", Vector3(-306.0, 9.03, -2.0), 40.0)
	_present_current_node()


func step(dt: float, player_pos: Vector3) -> void:
	if _vfx_pulse_timer > 0.0:
		_vfx_pulse_timer = maxf(0.0, _vfx_pulse_timer - dt)
		if _combat_vfx != null and is_instance_valid(_combat_vfx):
			_combat_vfx.visible = true
			if _combat_vfx.has_method("step"):
				_combat_vfx.call("step", dt)
			if _vfx_pulse_timer <= 0.0 and not _is_in_combat():
				_combat_vfx.visible = false

	if _waiting_for_awakening_dismiss:
		_awakening_wait_elapsed += dt
		var cutscene_on: bool = (
			_ui_hud != null
			and _ui_hud.has_method("is_wind_seal_cutscene_active")
			and bool(_ui_hud.call("is_wind_seal_cutscene_active"))
		)
		if (not cutscene_on and _awakening_wait_elapsed >= 0.25) or _awakening_wait_elapsed >= 4.2:
			_finish_awakening_wait_and_resume()
		return

	# After defeat/retreat, only re-arm proximity auto-trigger once player steps > 14m outside clearing (manual [E] always available)
	var d_boss_sq: float = Vector2(player_pos.x - (-304.0), player_pos.z - 0.0).length_squared()
	if _c1_s02_rearm_on_exit and d_boss_sq > 14.0 * 14.0:
		_c1_s02_rearm_on_exit = false
		_c1_s02_auto_armed = true

	# Auto-trigger C1_S02 Boss confrontation when entering West Mill clearing at stage == 1
	if not _story_active and _pending_combat_scene_id.is_empty() and not _is_in_combat():
		if _get_ch1_stage() == 1 and _c1_s02_auto_armed and _can_auto_trigger_in_scene():
			if d_boss_sq <= 8.5 * 8.5 and absf(player_pos.y - 9.03) <= 3.0:
				_c1_s02_auto_armed = false
				trigger_scene("C1_S02")


func get_story_diagnostics() -> Dictionary:
	return {
		"loaded_scenes": _scenes_by_id.size(),
		"ch1_stage": _get_ch1_stage(),
		"ch1_completed": _is_ch1_completed(),
		"kai_companion_active": _is_kai_companion_active(),
		"story_dialogue_active": is_story_dialogue_active(),
		"active_scene_id": _active_scene_id,
		"current_node_id": _current_node_id,
		"waiting_combat_scene": _pending_combat_scene_id,
		"waiting_awakening": _waiting_for_awakening_dismiss,
		"staged_actors": _staged_actors.keys(),
		"valve_levers_built": _valve_levers.size(),
		"valve_levers_unlocked": _valves_unlocked,
		"atmosphere": _get_current_atmosphere(),
		"flags": _rpg_state.call("get_ch1_flags") if (_rpg_state != null and _rpg_state.has_method("get_ch1_flags")) else {},
		"choices": _rpg_state.call("get_ch1_choices") if (_rpg_state != null and _rpg_state.has_method("get_ch1_choices")) else {},
		"completed_scenes": _completed_scenes.duplicate(),
	}


# ============================================================================
# Internal Scene Trigger Matching & Spatial Staging
# ============================================================================

func _can_auto_trigger_in_scene() -> bool:
	if _scene_host == null:
		return false
	var mode_v: Variant = _scene_host.get("_mode")
	var active_v: Variant = _scene_host.get("_playable_active")
	if mode_v != null and String(mode_v) != "play":
		return false
	if active_v != null and not bool(active_v):
		return false
	return true


func _find_matching_trigger(player_pos: Vector3) -> Dictionary:
	var stage: int = _get_ch1_stage()
	if _is_ch1_completed():
		return {}

	match stage:
		0:
			var d_s01: float = Vector2(player_pos.x - (-259.0), player_pos.z - 0.0).length()
			if d_s01 <= 6.2 and absf(player_pos.y - 9.03) <= 3.5:
				return {"scene_id": "C1_S01", "prompt": "[E] 调查三色风道拉杆与联邦焊口"}
		1:
			var d_s02: float = Vector2(player_pos.x - (-304.0), player_pos.z - 0.0).length()
			if d_s02 <= 9.5 and absf(player_pos.y - 9.03) <= 3.5:
				return {"scene_id": "C1_S02", "prompt": "[E] 阻止井口撬阀的北境青年"}
		2:
			var d_s03: float = Vector2(player_pos.x - (-284.0), player_pos.z - (-13.5)).length()
			if d_s03 <= 4.8 and absf(player_pos.y - 9.0) <= 3.5:
				return {"scene_id": "C1_S03", "prompt": "[E] 调查古磨坊五管风琴石碑"}
		3:
			var d_east_quay: float = Vector2(player_pos.x - 81.5, player_pos.z - 63.5).length()
			var d_harbor: float = Vector2(player_pos.x - 0.0, player_pos.z - 104.0).length()
			var d_gate_alt: float = Vector2(player_pos.x - 0.0, player_pos.z - 84.0).length()
			if (d_east_quay <= 11.0 and absf(player_pos.y - 0.05) <= 3.5) or (d_harbor <= 9.5 and absf(player_pos.y - 0.05) <= 3.5) or (d_gate_alt <= 8.5 and player_pos.y <= 10.5):
				return {"scene_id": "C1_S04", "prompt": "[E] 夜返海港关卡 · 联邦与教国对峙"}
		4:
			var d_alley: float = Vector2(player_pos.x - (-64.2), player_pos.z - (-19.5)).length()
			var d_alley_alt: float = Vector2(player_pos.x - (-61.5), player_pos.z - (-17.5)).length()
			var d_smithy: float = Vector2(player_pos.x - (-74.0), player_pos.z - (-25.0)).length()
			if (d_alley <= 12.0 or d_alley_alt <= 10.0 or d_smithy <= 21.0) and absf(player_pos.y - 9.0) <= 3.5:
				return {"scene_id": "C1_S05", "prompt": "[E] 探查铁匠铺暗巷动静"}
		5:
			var d_manor: float = Vector2(player_pos.x - (-45.0), player_pos.z - 12.0).length()
			if d_manor <= 11.5 and absf(player_pos.y - 18.0) <= 3.5:
				return {"scene_id": "C1_S06", "prompt": "[E] 官邸夜议 · 商讨西山旧水渠暗道"}
		6:
			var d_camp: float = Vector2(player_pos.x - (-252.0), player_pos.z - 11.0).length()
			if d_camp <= 5.5 and absf(player_pos.y - 9.03) <= 3.5:
				return {"scene_id": "C1_S07", "prompt": "[E] 西山渠口营火 · 夜营休整"}
		7:
			var d_cliff: float = Vector2(player_pos.x - (-270.0), player_pos.z - (-22.0)).length()
			if d_cliff <= 11.0 and absf(player_pos.y - 9.03) <= 3.5:
				return {"scene_id": "C1_S08", "prompt": "[E] 登上西山崖口 · 黎明启程"}

	return {}


func _prepare_scene_staging(sid: String) -> void:
	_clear_cutscene_lights()
	var ppos: Vector3 = _get_player_pos()
	match sid:
		"C1_S01":
			_set_valves_unlocked(false)
		"C1_S02":
			_spawn_staged_actor("kai", Vector3(-306.5, 9.03, -2.2), 35.0)
		"C1_S03":
			_spawn_staged_actor("kai", Vector3(-281.5, 9.0, -11.4), -35.0)
		"C1_S04":
			_apply_atmosphere("warm_night", 0.7)
			var base_gate: Vector3 = Vector3(81.5, 0.05, 63.5)
			if ppos.x < 30.0 and ppos.z >= 92.0:
				base_gate = Vector3(0.0, 0.05, 104.0)
			elif ppos.x < 30.0 and Vector2(ppos.x, ppos.z - 84.0).length() <= 14.0:
				base_gate = Vector3(0.0, ppos.y, 84.0)
			_spawn_staged_actor("inspector", base_gate + Vector3(-1.15, 0.0, 2.25), 162.0)
			_spawn_staged_actor("vera", base_gate + Vector3(1.15, 0.0, 2.25), -162.0)
			_spawn_staged_actor("morris", base_gate + Vector3(-2.10, 0.0, 0.90), 140.0)
			_spawn_staged_actor("kai", base_gate + Vector3(2.10, 0.0, 0.90), -140.0)
			_stage_party_cutscene_formation(0.0, {
				"baron": {"pos": base_gate + Vector3(-2.70, 0.0, -0.90), "yaw": 15.0},
				"lina": {"pos": base_gate + Vector3(2.70, 0.0, -0.90), "yaw": -15.0},
				"mia": {"pos": base_gate + Vector3(-1.35, 0.0, -1.85), "yaw": 8.0},
			})
			_spawn_cutscene_light(base_gate + Vector3(0.0, 2.55, 1.50), Color("#FFAE58"), 2.4, 13.0)
		"C1_S05":
			_apply_atmosphere("warm_night", 0.5)
			var smithy_l2w: Variant = _find_building_l2w("hawk_smithy")
			var lorne_pos: Vector3 = Vector3(-65.4, 9.03, -21.0)
			var kai_pos_s05: Vector3 = Vector3(-62.2, 9.03, -21.4)
			var light_pos_s05: Vector3 = Vector3(-63.8, 11.65, -21.0)
			var s05_comp_spots: Dictionary = {
				"baron": {"pos": Vector3(-66.6, 9.03, -18.5), "yaw": 155.0},
				"lina": {"pos": Vector3(-61.6, 9.03, -18.5), "yaw": -155.0},
				"mia": {"pos": Vector3(-62.8, 9.03, -17.2), "yaw": -165.0},
			}
			var aren_yaw_s05: float = 170.0
			if smithy_l2w is Callable and (smithy_l2w as Callable).is_valid():
				var sm_cb: Callable = smithy_l2w as Callable
				if ppos.z < -26.0:
					lorne_pos = sm_cb.call(Vector3(12.2, 0.0, -1.2)) as Vector3
					kai_pos_s05 = sm_cb.call(Vector3(13.2, 0.0, 3.8)) as Vector3
					light_pos_s05 = sm_cb.call(Vector3(12.2, 2.75, 1.5)) as Vector3
					aren_yaw_s05 = 115.0
					s05_comp_spots = {
						"baron": {"pos": sm_cb.call(Vector3(14.6, 0.0, -2.0)) as Vector3, "yaw": -65.0},
						"lina": {"pos": sm_cb.call(Vector3(14.8, 0.0, 2.0)) as Vector3, "yaw": -100.0},
						"mia": {"pos": sm_cb.call(Vector3(14.4, 0.0, 4.0)) as Vector3, "yaw": -115.0},
					}
				else:
					lorne_pos = sm_cb.call(Vector3(-1.2, 0.0, 9.6)) as Vector3
					kai_pos_s05 = sm_cb.call(Vector3(3.6, 0.0, 10.6)) as Vector3
					light_pos_s05 = sm_cb.call(Vector3(1.2, 2.75, 10.2)) as Vector3
			_spawn_staged_actor("lorne", lorne_pos, 140.0 if ppos.z >= -26.0 else 45.0)
			_spawn_staged_actor("kai", kai_pos_s05, -140.0 if ppos.z >= -26.0 else -45.0)
			_stage_party_cutscene_formation(aren_yaw_s05, s05_comp_spots)
			_spawn_cutscene_light(light_pos_s05, Color("#FFA44C"), 2.6, 12.0)
		"C1_S06":
			_apply_atmosphere("warm_night", 0.5)
			var morris_pos: Vector3 = Vector3(-45.5, 18.0, 10.2)
			var kai_pos: Vector3 = Vector3(-42.5, 18.0, 11.4)
			var table_light_pos: Vector3 = Vector3(-44.0, 20.35, 10.6)
			var manor_l2w: Variant = _find_building_l2w("mayor_manor")
			var comp_spots: Dictionary = {
				"baron": {"pos": ppos + Vector3(-2.2, 0.0, 0.4), "yaw": 155.0},
				"lina": {"pos": ppos + Vector3(2.1, 0.0, 0.4), "yaw": -155.0},
				"mia": {"pos": ppos + Vector3(-1.5, 0.0, 1.8), "yaw": 168.0},
			}
			if manor_l2w is Callable and (manor_l2w as Callable).is_valid():
				var l2w_cb: Callable = manor_l2w as Callable
				morris_pos = l2w_cb.call(Vector3(-2.3, 0.0, -2.2)) as Vector3
				kai_pos = l2w_cb.call(Vector3(2.3, 0.0, -2.0)) as Vector3
				table_light_pos = l2w_cb.call(Vector3(0.0, 2.35, -2.5)) as Vector3
				comp_spots = {
					"baron": {"pos": l2w_cb.call(Vector3(-2.5, 0.0, 0.8)) as Vector3, "yaw": 155.0},
					"lina": {"pos": l2w_cb.call(Vector3(2.4, 0.0, 0.8)) as Vector3, "yaw": -155.0},
					"mia": {"pos": l2w_cb.call(Vector3(-1.4, 0.0, 2.2)) as Vector3, "yaw": 170.0},
				}
			_spawn_staged_actor("morris", morris_pos, 22.0)
			_spawn_staged_actor("kai", kai_pos, -22.0)
			_stage_party_cutscene_formation(180.0, comp_spots)
			_spawn_cutscene_light(table_light_pos, Color("#FFB35C"), 2.8, 11.0)
		"C1_S07":
			_apply_atmosphere("warm_night", 0.5)
			_spawn_staged_actor("kai", Vector3(-253.8, 9.03, 9.2), 62.0)
			if not _is_hero_in_active_party("mia"):
				_spawn_staged_actor("mia", Vector3(-254.0, 9.03, 12.9), 115.0)
			_stage_party_cutscene_formation(-90.0, {
				"baron": {"pos": Vector3(-250.8, 9.03, 7.2), "yaw": -35.0},
				"mia": {"pos": Vector3(-254.0, 9.03, 12.9), "yaw": 115.0},
				"lina": {"pos": Vector3(-250.5, 9.03, 14.8), "yaw": -135.0},
			})
			_spawn_cutscene_light(Vector3(-252.0, 10.68, 11.0), Color("#FF9438"), 3.2, 12.0)
			_spawn_cutscene_light(Vector3(-256.0, 16.5, 9.0), Color("#6E8AC4"), 0.95, 32.0)
			_spawn_cutscene_light(Vector3(-286.0, 22.0, -4.0), Color("#5E7EC0"), 1.35, 65.0)
		"C1_S08":
			_apply_atmosphere("dawn_mist", 0.8)
			_spawn_staged_actor("kai", Vector3(-272.4, 9.03, -22.2), 122.0)
			_stage_party_cutscene_formation(-48.0, {
				"baron": {"pos": Vector3(-271.8, 9.03, -25.8), "yaw": 42.0},
				"mia": {"pos": Vector3(-272.8, 9.03, -24.0), "yaw": 68.0},
				"lina": {"pos": Vector3(-269.4, 9.03, -18.4), "yaw": -38.0},
			})


func _stage_party_cutscene_formation(aren_yaw_deg: float, comp_offsets: Dictionary) -> void:
	if _player_ctrl == null:
		return
	var sf_v: Variant = _player_ctrl.get("showcase_freeze_companions")
	if sf_v is bool and not (sf_v as bool):
		_player_ctrl.set("showcase_freeze_companions", true)
		_cutscene_froze_companions = true
	var aren_v: Variant = _player_ctrl.get("aren_actor")
	if aren_v != null and is_instance_valid(aren_v):
		if (aren_v as Object).has_method("set_facing_yaw_deg"):
			(aren_v as Object).call("set_facing_yaw_deg", aren_yaw_deg)
		if (aren_v as Object).has_method("set_motion_state"):
			(aren_v as Object).call("set_motion_state", "idle", Vector3.ZERO)

	var comps_v: Variant = _player_ctrl.get("companions")
	if not (comps_v is Array):
		return
	for item_v: Variant in (comps_v as Array):
		if not (item_v is Dictionary):
			continue
		var comp: Dictionary = item_v as Dictionary
		var ckey: String = String(comp.get("key", "")).strip_edges().to_lower()
		if not comp_offsets.has(ckey):
			continue
		var tgt: Dictionary = comp_offsets[ckey] as Dictionary
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb):
			var snapped: Vector3 = _snap_ground_y(tgt.get("pos", cb.global_position) as Vector3)
			cb.velocity = Vector3.ZERO
			cb.global_position = snapped
			cb.reset_physics_interpolation()
		var cactor: Variant = comp.get("actor", null)
		if cactor != null and is_instance_valid(cactor):
			if (cactor as Object).has_method("set_facing_yaw_deg"):
				(cactor as Object).call("set_facing_yaw_deg", float(tgt.get("yaw", aren_yaw_deg)))
			if (cactor as Object).has_method("set_motion_state"):
				(cactor as Object).call("set_motion_state", "idle", Vector3.ZERO)


func _restore_party_after_cutscene() -> void:
	if _cutscene_froze_companions:
		_cutscene_froze_companions = false
		if _player_ctrl != null and is_instance_valid(_player_ctrl):
			_player_ctrl.set("showcase_freeze_companions", false)
	if _story_locked_input:
		_story_locked_input = false
		if _player_ctrl != null and is_instance_valid(_player_ctrl) and _player_ctrl.has_method("set_input_locked"):
			_player_ctrl.call("set_input_locked", false)


func _find_building_l2w(bid: String) -> Variant:
	if _scene_host == null:
		return null
	var bmap_v: Variant = _scene_host.get("_buildings_by_id")
	if bmap_v is Dictionary and (bmap_v as Dictionary).has(bid):
		var bd: Dictionary = (bmap_v as Dictionary)[bid] as Dictionary
		return bd.get("local_to_world", null)
	return null


# ============================================================================
# Dialogue Graph Stepping, Choices, Combat & Awakening Transitions
# ============================================================================

func _get_current_node() -> Dictionary:
	if _active_scene_id.is_empty() or _current_node_id.is_empty():
		return {}
	var nmap: Dictionary = _scene_nodes_by_id.get(_active_scene_id, {}) as Dictionary
	return nmap.get(_current_node_id, {}) as Dictionary


func _present_current_node() -> void:
	var nd: Dictionary = _get_current_node()
	if nd.is_empty():
		_finish_current_scene()
		return

	var ntype: String = String(nd.get("type", "line"))
	var nid: String = String(nd.get("id", ""))
	var spk_id: String = String(nd.get("speaker_id", "narrator"))
	var spk_name: String = String(nd.get("speaker_name", ""))
	var expr_idx: int = int(nd.get("expr_idx", 0))
	var text: String = String(nd.get("text", ""))

	if _active_scene_id == "C1_S01" and nid in ["C1_S01_012", "C1_S01_015"]:
		_set_valves_unlocked(true)

	if ntype == "choice":
		var choices: Array = nd.get("choices", []) as Array
		if _ui_hud != null and _ui_hud.has_method("show_dialogue_choices"):
			_ui_hud.call(
				"show_dialogue_choices",
				text,
				spk_name,
				spk_id,
				expr_idx,
				choices,
				Callable(self, "_on_dialogue_choice_selected")
			)
		else:
			_on_dialogue_choice_selected(0)
		return

	if ntype == "battle_trigger":
		_trigger_c1_s02_boss_combat(nd)
		return

	if ntype == "awaken_trigger":
		_trigger_c1_s05_awakening(nd)
		return

	var next_id: String = String(nd.get("next_id", "END_SCENE"))
	var hint_txt: String = "[点击 / E / 空格] 结束" if next_id == "END_SCENE" else "[点击 / E / 空格] 继续"
	if _ui_hud != null and _ui_hud.has_method("show_dialogue"):
		_ui_hud.call("show_dialogue", spk_name, spk_id, expr_idx, text, hint_txt)


func _advance_current_node() -> void:
	var nd: Dictionary = _get_current_node()
	if nd.is_empty():
		_finish_current_scene()
		return
	var next_id: String = String(nd.get("next_id", "END_SCENE"))
	if next_id.is_empty() or next_id == "END_SCENE":
		_finish_current_scene()
	else:
		_current_node_id = next_id
		_present_current_node()


func _on_dialogue_choice_selected(choice_idx: int) -> void:
	var nd: Dictionary = _get_current_node()
	if nd.is_empty():
		_finish_current_scene()
		return
	var choices: Array = nd.get("choices", []) as Array
	if choices.is_empty():
		_advance_current_node()
		return
	var safe_idx: int = clampi(choice_idx, 0, choices.size() - 1)
	var chosen: Dictionary = choices[safe_idx] as Dictionary if (choices[safe_idx] is Dictionary) else {}
	var flag_name: String = String(chosen.get("set_flag", ""))
	var next_id: String = String(chosen.get("next_id", nd.get("next_id", "END_SCENE")))

	if _rpg_state != null and _rpg_state.has_method("set_ch1_choice"):
		_rpg_state.call("set_ch1_choice", _active_scene_id, safe_idx, flag_name)

	if _active_scene_id == "C1_S01":
		_set_valves_unlocked(true)

	if next_id.is_empty() or next_id == "END_SCENE":
		_finish_current_scene()
	else:
		_current_node_id = next_id
		_present_current_node()


func _trigger_c1_s02_boss_combat(nd: Dictionary) -> void:
	_pending_combat_scene_id = "C1_S02"
	_pending_combat_resume_node_id = String(nd.get("next_id", "C1_S02_020"))
	_story_active = false

	if _ui_hud != null:
		_ui_hud.set_meta("ch1_story_active", false)
		if _ui_hud.has_method("hide_dialogue"):
			_ui_hud.call("hide_dialogue")
		if _ui_hud.has_method("show_toast"):
			_ui_hud.call("show_toast", String(nd.get("text", "失控汲风魔像逼近！凯伊以雷弩加入援护！")), 3.2)

	if _player_ctrl != null and _player_ctrl.has_method("set_input_locked"):
		_player_ctrl.call("set_input_locked", false)
	_story_locked_input = false
	_restore_party_after_cutscene()

	_clear_staged_actors()

	if _combat_engine != null and _combat_engine.has_method("set_guest_ally_enabled"):
		_combat_engine.call("set_guest_ally_enabled", "kai", true)

	if not _is_in_combat():
		if _monster_mgr != null and _monster_mgr.has_method("has_monster") and bool(_monster_mgr.call("has_monster", "siphon_golem_boss_1")):
			if _monster_mgr.has_method("trigger_outskirts_encounter"):
				_monster_mgr.call("trigger_outskirts_encounter", "siphon_golem_boss_1", "story_c1_s02")

	if not _is_in_combat() and _combat_engine != null and _combat_engine.has_method("start_encounter"):
		var boss_pos: Vector3 = Vector3(-304.0, 9.028, 0.0)
		var spec: Dictionary = {
			"species_id": "mon_siphon_golem",
			"world_monster_id": "siphon_golem_boss_1",
			"level": 12,
			"pos": boss_pos,
			"name_zh": "失控汲风魔像·零号试作",
			"is_unique": true,
		}
		var specs: Array[Dictionary] = [spec]
		_combat_engine.call("start_encounter", specs, boss_pos, "siphon_golem_boss_1")


func _trigger_c1_s05_awakening(nd: Dictionary) -> void:
	_awakening_resume_node_id = String(nd.get("next_id", "C1_S05_021"))
	_waiting_for_awakening_dismiss = true
	_awakening_wait_elapsed = 0.0

	if _ui_hud != null and _ui_hud.has_method("hide_dialogue"):
		_ui_hud.call("hide_dialogue")

	var info: Dictionary = {}
	if _rpg_state != null:
		if _rpg_state.has_method("awaken_wind_seal_stage_1"):
			var r_v: Variant = _rpg_state.call("awaken_wind_seal_stage_1")
			if r_v is Dictionary:
				info = r_v as Dictionary
		elif _rpg_state.has_method("unlock_wind_seal_stage"):
			var r_v2: Variant = _rpg_state.call("unlock_wind_seal_stage", 1)
			if r_v2 is Dictionary:
				info = r_v2 as Dictionary

	if not bool(info.get("newly_unlocked", false)):
		if _scene_host != null and _scene_host.has_method("_on_r40_wind_seal_awakened"):
			_scene_host.call("_on_r40_wind_seal_awakened", 1, info)
		elif _ui_hud != null and _ui_hud.has_method("show_wind_seal_awakening_banner"):
			_ui_hud.call(
				"show_wind_seal_awakening_banner",
				"源初风印 · 一阶：听风之纹",
				"艾伦永久暴击 +8%、敏捷 +6，解锁专属风印战技【朔风一闪】"
			)

	_spawn_kai_thunder_flare_vfx()


func _finish_awakening_wait_and_resume() -> void:
	if not _waiting_for_awakening_dismiss:
		return
	_waiting_for_awakening_dismiss = false
	_awakening_wait_elapsed = 0.0
	var next_id: String = _awakening_resume_node_id
	_awakening_resume_node_id = ""
	if next_id.is_empty() or next_id == "END_SCENE":
		_finish_current_scene()
	else:
		_current_node_id = next_id
		_present_current_node()


func _spawn_kai_thunder_flare_vfx() -> void:
	if _combat_vfx == null or not is_instance_valid(_combat_vfx):
		return
	var from_pos: Vector3 = _get_player_pos() + Vector3(1.8, 1.0, 1.0)
	var to_pos: Vector3 = _get_player_pos() + Vector3(-2.4, 1.0, -2.0)
	if _staged_actors.has("kai"):
		from_pos = ((_staged_actors["kai"] as Dictionary).get("pos", from_pos) as Vector3) + Vector3(0.0, 1.05, 0.0)
	if _staged_actors.has("lorne"):
		to_pos = ((_staged_actors["lorne"] as Dictionary).get("pos", to_pos) as Vector3) + Vector3(0.0, 1.05, 0.0)

	_combat_vfx.visible = true
	if _combat_vfx.has_method("spawn_kai_thunder_bolt"):
		_combat_vfx.call("spawn_kai_thunder_bolt", from_pos, to_pos)
	else:
		if _combat_vfx.has_method("spawn_pierce_lance"):
			_combat_vfx.call("spawn_pierce_lance", from_pos, to_pos, Color(0.45, 0.92, 1.0), 1.3)
		if _combat_vfx.has_method("spawn_hit_burst"):
			_combat_vfx.call("spawn_hit_burst", to_pos, Color(1.0, 0.88, 0.34), 1.35)
		if _combat_vfx.has_method("spawn_battle_light"):
			_combat_vfx.call("spawn_battle_light", to_pos, Color(0.48, 0.90, 1.0), 2.8, 8.5, 0.55)
	_vfx_pulse_timer = 1.6


func _finish_current_scene() -> void:
	var finished_sid: String = _active_scene_id
	_story_active = false
	_waiting_for_awakening_dismiss = false
	_active_scene_id = ""
	_current_node_id = ""

	if not finished_sid.is_empty() and not _completed_scenes.has(finished_sid):
		_completed_scenes.append(finished_sid)

	_clear_staged_actors()

	if _ui_hud != null:
		_ui_hud.set_meta("ch1_story_active", false)
		if _ui_hud.has_method("hide_dialogue_choices"):
			_ui_hud.call("hide_dialogue_choices")
		if _ui_hud.has_method("hide_dialogue"):
			_ui_hud.call("hide_dialogue")

	if _player_ctrl != null and _player_ctrl.has_method("set_input_locked"):
		_player_ctrl.call("set_input_locked", false)
	_story_locked_input = false
	_restore_party_after_cutscene()

	_apply_scene_rewards_and_advance(finished_sid)


func _apply_scene_rewards_and_advance(sid: String) -> void:
	if _rpg_state == null or sid.is_empty():
		return

	var cur_stage: int = _get_ch1_stage()
	match sid:
		"C1_S01":
			_set_valves_unlocked(true)
			_c1_s02_auto_armed = true
			_c1_s02_rearm_on_exit = false
			_set_ch1_flag("C1_S01_COMPLETED", true)
			if not bool(_get_ch1_flag("REWARD_PRESSURE_GAUGE")):
				_set_ch1_flag("REWARD_PRESSURE_GAUGE", true)
				if _rpg_state.has_method("add_item"):
					_rpg_state.call("add_item", "item_key_pressure_gauge", 1)
				_show_toast("获得重要物品【破损联邦压力表】！", 3.0)
			_set_ch1_stage(maxi(cur_stage, 1))
		"C1_S02":
			_set_ch1_flag("C1_S02_COMPLETED", true)
			if not _is_kai_companion_active() and _combat_engine != null and _combat_engine.has_method("set_guest_ally_enabled"):
				_combat_engine.call("set_guest_ally_enabled", "kai", false)
			_set_ch1_stage(maxi(cur_stage, 2))
		"C1_S03":
			_set_ch1_flag("C1_S03_COMPLETED", true)
			if _rpg_state.has_method("inspect_landmark"):
				_rpg_state.call("inspect_landmark", "r40_orph_organ_relief")
			_set_ch1_stage(maxi(cur_stage, 3))
		"C1_S04":
			_set_ch1_flag("C1_S04_COMPLETED", true)
			_set_ch1_stage(maxi(cur_stage, 4))
		"C1_S05":
			_set_ch1_flag("C1_S05_COMPLETED", true)
			_set_ch1_stage(maxi(cur_stage, 5))
		"C1_S06":
			_set_ch1_flag("C1_S06_COMPLETED", true)
			if not bool(_get_ch1_flag("REWARD_CANAL_BRONZE")):
				_set_ch1_flag("REWARD_CANAL_BRONZE", true)
				if _rpg_state.has_method("add_item"):
					_rpg_state.call("add_item", "item_key_canal_bronze", 1)
				_show_toast("获得重要物品【旧水渠铜匙】！凯伊将作为同行游骑随队援护！", 3.4)
			if _rpg_state.has_method("set_kai_companion_active"):
				_rpg_state.call("set_kai_companion_active", true)
			if _combat_engine != null and _combat_engine.has_method("set_guest_ally_enabled"):
				_combat_engine.call("set_guest_ally_enabled", "kai", true)
			_set_ch1_stage(maxi(cur_stage, 6))
		"C1_S07":
			_set_ch1_flag("C1_S07_COMPLETED", true)
			if _rpg_state.has_method("full_restore_party"):
				_rpg_state.call("full_restore_party")
			_set_ch1_stage(maxi(cur_stage, 7))
		"C1_S08":
			_set_ch1_flag("C1_S08_COMPLETED", true)
			if _rpg_state.has_method("set_ch1_completed"):
				_rpg_state.call("set_ch1_completed", true)
			_set_ch1_stage(8)
			_show_toast("第一章完结！迈向铁砧关市（按 [F7] 可随时切换天光昼夜）", 4.0)

	if _ui_hud != null and _ui_hud.has_method("refresh_party_stats"):
		_ui_hud.call("refresh_party_stats")
	if _ui_hud != null and _ui_hud.has_method("refresh_tracked_quest_from_rpg"):
		_ui_hud.call("refresh_tracked_quest_from_rpg")


# ============================================================================
# Staged Story Actors & Grounding Helpers
# ============================================================================

func _normalize_char_key(raw: String) -> String:
	var k: String = raw.strip_edges().to_lower()
	if k == "church_inspector":
		return "inspector"
	return k


func _spawn_staged_actor(char_key_raw: String, world_pos: Vector3, yaw_deg: float) -> void:
	if _staged_actors_root == null:
		return
	var ck: String = _normalize_char_key(char_key_raw)
	if _staged_actors.has(ck):
		_despawn_staged_actor(ck)

	var grounded_pos: Vector3 = _snap_ground_y(world_pos)
	var holder: Node3D = Node3D.new()
	holder.name = "StagedStoryActor_%s" % ck
	holder.position = grounded_pos
	_staged_actors_root.add_child(holder)

	var tex: Texture2D = _resolve_story_char_tex(ck)
	var span: Dictionary = _measure_sheet_span(tex, 108)
	var cell_h: int = int(span.get("cell_h", 128))
	var cols: int = int(span.get("cols", 8))
	var px_h: int = int(span.get("px_h", 108))
	var foot_y: float = float(span.get("foot_y", float(cell_h - 4)))
	var target_h: float = float(STAGED_CHAR_HEIGHTS_M.get(ck, 1.70))
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.008, 0.032)

	var mat: ShaderMaterial = null
	if _mats != null and _mats.has_method("get_battle_sprite_mat"):
		var bm_v: Variant = _mats.call("get_battle_sprite_mat", tex, cols, 4, 0.0)
		if bm_v is ShaderMaterial:
			mat = bm_v as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
	var sh: Shader = _ensure_sprite_shader()
	if sh != null and mat.shader != sh:
		mat.shader = sh
	if tex != null:
		mat.set_shader_parameter("sprite_tex", tex)

	var actor: BattleSpriteActor = BattleSpriteActor.new()
	actor.name = "SpriteActor_%s" % ck
	actor.setup_character(ck, tex, mat, {
		"cols": cols,
		"rows": 4,
		"cell_px": Vector2i(cell_h, cell_h),
		"foot_anchor_y_px": foot_y,
		"world_pixel_size_m": px_size_m,
		"shadow_radius": 0.45,
		"auto_ground_foot": true,
		"enable_prompt_badge": false,
		"r40_is_hero": false,
		"r40_force_npc": true,
	})
	if int(actor.get("_cols")) != cols:
		actor.set("_cols", cols)
		var amat_v: Variant = actor.get("_mat")
		if amat_v is ShaderMaterial:
			(amat_v as ShaderMaterial).set_shader_parameter("hframes", cols)
		actor.invalidate_r40_sync()
		if actor.has_method("_sync_r36_shader_uniforms"):
			actor.call("_sync_r36_shader_uniforms")
	actor.scale = Vector3.ONE
	actor.set_facing_yaw_deg(yaw_deg)
	actor.set_relief_depth_enabled(false)
	actor.set_outline_unify_mode(2)
	actor.set_silhouette_config(false, Color(0.32, 0.84, 1.0, 0.0), Color(0.32, 0.84, 1.0, 0.0))
	actor.set_silhouette_suppressed(true)
	actor.apply_r39_contact_shadow()
	holder.add_child(actor)

	_staged_actors[ck] = {
		"holder": holder,
		"actor": actor,
		"pos": grounded_pos,
	}


func _despawn_staged_actor(ck: String) -> void:
	if not _staged_actors.has(ck):
		return
	var entry: Dictionary = _staged_actors[ck] as Dictionary
	var h: Node3D = entry.get("holder", null) as Node3D
	if h != null and is_instance_valid(h):
		h.queue_free()
	_staged_actors.erase(ck)


func _clear_staged_actors() -> void:
	_clear_cutscene_lights()
	var keys: Array = _staged_actors.keys()
	for kv: Variant in keys:
		_despawn_staged_actor(String(kv))
	_staged_actors.clear()


func _spawn_cutscene_light(world_pos: Vector3, light_col: Color, energy: float, range_m: float) -> void:
	if _staged_actors_root == null or not is_instance_valid(_staged_actors_root):
		return
	var ol := OmniLight3D.new()
	ol.name = "Ch1CutsceneWarmLight_%d" % _cutscene_lights.size()
	ol.position = world_pos
	ol.light_color = light_col
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.15
	ol.shadow_enabled = false
	_staged_actors_root.add_child(ol)
	_cutscene_lights.append(ol)


func _clear_cutscene_lights() -> void:
	for ol: OmniLight3D in _cutscene_lights:
		if ol != null and is_instance_valid(ol):
			ol.queue_free()
	_cutscene_lights.clear()


func _is_hero_in_active_party(hero_id: String) -> bool:
	var target: String = hero_id.strip_edges().to_lower()
	if _player_ctrl == null:
		return false
	var aren_v: Variant = _player_ctrl.get("aren_actor")
	if aren_v != null and is_instance_valid(aren_v):
		var ck_v: Variant = (aren_v as Object).get("char_key")
		if ck_v != null and String(ck_v).strip_edges().to_lower() == target:
			return true
	var comps_v: Variant = _player_ctrl.get("companions")
	if comps_v is Array:
		for item_v: Variant in (comps_v as Array):
			if item_v is Dictionary and String((item_v as Dictionary).get("key", "")).strip_edges().to_lower() == target:
				return true
	return false


func _resolve_story_char_tex(ck: String) -> Texture2D:
	if _player_ctrl != null and _player_ctrl.get("_r38_tex_cache") is Dictionary:
		var pv_script: Variant = load("res://core/player_party_visuals.gd")
		if pv_script != null and pv_script.has_method("resolve_char_sheet_tex"):
			var t_pv: Variant = pv_script.call("resolve_char_sheet_tex", _player_ctrl, ck)
			if t_pv is Texture2D:
				return t_pv as Texture2D

	var candidate_paths: Array[String] = [
		R43_CHARS_DIR.path_join(ck + "_sheet.png"),
		"res://assets/round40_polish_ch1/sprites/chars/%s_sheet.png" % ck,
		"res://assets/round38_heroes/sprites/chars/%s_sheet.png" % ck,
		"res://assets/round25_hd2d_xc2/sprites/chars/%s_sheet.png" % ck,
	]
	if ck in ["kai", "vera", "lorne", "inspector"]:
		candidate_paths.append("res://assets/round40_polish_ch1/sprites/chars/guard_rain_sheet.png")
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_mat: Variant = _mats.call("get_char_sheet_texture", ck)
		if t_mat is Texture2D and not candidate_paths.is_empty():
			if not FileAccess.file_exists(ProjectSettings.globalize_path(candidate_paths[0])):
				return t_mat as Texture2D

	for rp: String in candidate_paths:
		var abs_p: String = ProjectSettings.globalize_path(rp)
		if FileAccess.file_exists(abs_p):
			var img: Image = Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				if img.has_mipmaps():
					img.clear_mipmaps()
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				return ImageTexture.create_from_image(img)
		elif ResourceLoader.exists(rp):
			var res: Resource = ResourceLoader.load(rp)
			if res is Texture2D:
				return res as Texture2D
	return null


func _measure_sheet_span(tex: Texture2D, fallback_px_h: int) -> Dictionary:
	var cell_h: int = 128
	var cols: int = 8
	var px_h: int = fallback_px_h
	var foot_y: float = 123.0
	if tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			if img.get_height() >= 192:
				cell_h = maxi(48, int(round(float(img.get_height()) / 4.0)))
			else:
				cell_h = mini(128, maxi(16, img.get_height()))
			cols = maxi(1, int(round(float(img.get_width()) / float(maxi(1, cell_h)))))
			foot_y = float(cell_h - 4)
			var cw: int = mini(cell_h, img.get_width())
			var ch: int = mini(cell_h, img.get_height())
			var min_y: int = ch
			var max_y: int = -1
			for py: int in range(ch):
				for px: int in range(cw):
					if img.get_pixel(px, py).a > 0.5:
						if py < min_y:
							min_y = py
						if py > max_y:
							max_y = py
						break
			if max_y >= min_y and (max_y - min_y + 1) >= 16:
				px_h = max_y - min_y + 1
				foot_y = float(max_y + 1)
	return {"cell_h": cell_h, "cols": cols, "px_h": px_h, "foot_y": foot_y}


func _ensure_sprite_shader() -> Shader:
	if _sprite_shader_cache != null:
		return _sprite_shader_cache
	for sp: String in [R41_SPRITE_SHADER_PATH, R39_SPRITE_SHADER_PATH]:
		if ResourceLoader.exists(sp):
			_sprite_shader_cache = ResourceLoader.load(sp) as Shader
			if _sprite_shader_cache != null:
				return _sprite_shader_cache
	return null


func _snap_ground_y(pos: Vector3) -> Vector3:
	if _staged_actors_root == null or not _staged_actors_root.is_inside_tree():
		return pos
	var world: World3D = _staged_actors_root.get_world_3d()
	if world == null or world.direct_space_state == null:
		return pos
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(pos.x, pos.y + 1.6, pos.z),
		Vector3(pos.x, pos.y - 6.0, pos.z),
		1
	)
	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	if not hit.is_empty():
		var hp: Vector3 = hit.get("position", pos) as Vector3
		return Vector3(pos.x, hp.y, pos.z)
	return pos


# ============================================================================
# Convenience & State Helpers
# ============================================================================

func _close_conflicting_menus() -> void:
	if _ui_hud != null and is_instance_valid(_ui_hud):
		if _ui_hud.has_method("hide_wind_seal_banner"):
			_ui_hud.call("hide_wind_seal_banner")
	if _interaction_mgr != null and _interaction_mgr.has_method("close_active_ui"):
		_interaction_mgr.call("close_active_ui")
	if _scene_host != null:
		if _scene_host.has_method("_is_growth_menu_open") and bool(_scene_host.call("_is_growth_menu_open")):
			if _scene_host.has_method("close_growth_menu"):
				_scene_host.call("close_growth_menu")
		if _scene_host.has_method("_is_town_service_open") and bool(_scene_host.call("_is_town_service_open")):
			if _scene_host.has_method("close_town_service"):
				_scene_host.call("close_town_service")


func _apply_atmosphere(preset: String, duration: float) -> void:
	if _rpg_state != null and _rpg_state.has_method("set_ch1_atmosphere_override"):
		_rpg_state.call("set_ch1_atmosphere_override", preset)
	if _lighting_rig != null and _lighting_rig.has_method("set_story_atmosphere"):
		_lighting_rig.call("set_story_atmosphere", preset, duration)


func _get_current_atmosphere() -> String:
	if _lighting_rig != null and _lighting_rig.has_method("get_story_atmosphere"):
		return String(_lighting_rig.call("get_story_atmosphere"))
	return _get_saved_atmosphere_override()


func _get_saved_atmosphere_override() -> String:
	if _rpg_state != null and _rpg_state.has_method("get_ch1_atmosphere_override"):
		return String(_rpg_state.call("get_ch1_atmosphere_override"))
	return ""


func _get_player_pos() -> Vector3:
	if _player_ctrl != null:
		var pb: Variant = _player_ctrl.get("player_body")
		if pb is Node3D and is_instance_valid(pb as Node3D):
			return (pb as Node3D).global_position
	return Vector3.ZERO


func _is_in_combat() -> bool:
	return _combat_engine != null and _combat_engine.has_method("is_in_combat") and bool(_combat_engine.call("is_in_combat"))


func _get_ch1_stage() -> int:
	if _rpg_state != null and _rpg_state.has_method("get_ch1_stage"):
		return int(_rpg_state.call("get_ch1_stage"))
	return 0


func _set_ch1_stage(s: int) -> void:
	if _rpg_state != null and _rpg_state.has_method("set_ch1_stage"):
		_rpg_state.call("set_ch1_stage", s)


func _get_ch1_flag(k: String) -> Variant:
	if _rpg_state != null and _rpg_state.has_method("get_ch1_flag"):
		return _rpg_state.call("get_ch1_flag", k)
	return false


func _set_ch1_flag(k: String, v: Variant = true) -> void:
	if _rpg_state != null and _rpg_state.has_method("set_ch1_flag"):
		_rpg_state.call("set_ch1_flag", k, v)


func _is_ch1_completed() -> bool:
	if _rpg_state != null and _rpg_state.has_method("is_ch1_completed"):
		return bool(_rpg_state.call("is_ch1_completed"))
	return false


func _is_kai_companion_active() -> bool:
	if _rpg_state != null and _rpg_state.has_method("is_kai_companion_active"):
		return bool(_rpg_state.call("is_kai_companion_active"))
	return false


func _show_toast(msg: String, dur: float = 2.8) -> void:
	if _ui_hud != null and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", msg, dur)
