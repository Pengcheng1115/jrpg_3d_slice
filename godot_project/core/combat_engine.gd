extends Node
class_name CombatEngine

## Flattened Windbell Resonance Real-Time Action-RPG Combat Engine.
## Combines R35..R40 combat mechanics:
## - 3-hit auto-attack cycle + Front/Flank/Rear positional checks + Wind-Cancel
## - [Space] Dodge-Roll / Perfect Evasion & [F] Guard / Perfect Parry
## - 3-Stage Wind-Pressure Combo (break -> topple -> gale_shatter) + Elemental Windbursts
## - 3-Bar Concert Gauge + Movie-grade Chain Attack Cinema & Cut-ins
## - Dynamic Aggro Decay + Taunt Lock + 22m/28m Field Leash + Safe-Zone Retreat
## - Full Chapter 1 / Highlands / South Bay monster species, >= 35% post-combat revive
##   & SFX/BGM hooks via CombatAudio.

const ActionsHelper := preload("res://core/combat_actions.gd")
const EnemiesHelper := preload("res://core/combat_enemies.gd")

signal combat_started(snapshot: Dictionary)
signal combat_ended(result: Dictionary)
signal combat_callout(event: Dictionary)
signal chain_attack_state_changed(active: bool, state: Dictionary)
signal cinema_cutin_triggered(hero_id: String, art_name: String, step_idx: int, mult: float, elem_hex: String)
signal cinema_state_changed(active: bool, focus_world_pos: Vector3)
signal combat_audio_event(event_key: String)

const CONCERT_MAX: float = 300.0
const CONCERT_BAR_COST: float = 100.0
const DODGE_INVULN_SEC: float = 0.34
const DODGE_DASH_SEC: float = 0.24
const DODGE_CD_SEC: float = 1.20
const DODGE_SPEED_MPS: float = 13.5
const ACTION_GCD_SEC: float = 0.68
const GUARD_DURATION_SEC: float = 0.58
const GUARD_PARRY_WINDOW_SEC: float = 0.28
const GUARD_CD_SEC: float = 1.45
const NORMAL_WINDUP_SEC: float = 0.55
const GUARD_STANCE_DURATION_SEC: float = 4.5
const GUARD_STANCE_CD_SEC: float = 13.5
const INTERRUPT_VULN_SEC: float = 4.5
const GUARD_BREAK_VULN_SEC: float = 4.0
const INTERRUPT_DMG_MULT: float = 1.40
const CHAIN_STEP_MULTS: Array[float] = [1.5, 2.3, 3.4]

const MIN_ALLY_SEP_M: float = 1.95
const HITSTOP_HEAVY_SEC: float = 0.048
const HITSTOP_CRIT_SEC: float = 0.085
const R38_HITSTOP_ART_SEC: float = 0.055
const R38_HITSTOP_ART_SCALE: float = 0.16
const R38_HITSTOP_PEAK_SEC: float = 0.095
const R38_HITSTOP_PEAK_SCALE: float = 0.10

const R38_NORMAL_LEASH_M: float = 22.0
const R38_BOSS_LEASH_M: float = 28.0
const R38_LEASH_WARN_RATIO: float = 0.82
const R38_LEASH_DISENGAGE_SEC: float = 2.0
const R38_SAFE_ZONE_Z: float = -152.0
const R38_SOUTH_SAFE_ZONE_Z: float = 127.0
const R38_SAFE_ZONE_DISENGAGE_SEC: float = 0.6

const R38_AGGRO_FLOOR: float = 5.0
const R38_AGGRO_BASE_DECAY: float = 0.07
const R38_AGGRO_IDLE_SEC: float = 2.2
const R38_AGGRO_IDLE_DECAY: float = 0.16
const R38_AGGRO_FAR_DIST_M: float = 8.0
const R38_AGGRO_FAR_DECAY_ADD: float = 0.06
const R38_TAUNT_LOCK_SEC: float = 6.0
const R38_TAUNT_DECAY_MULT: float = 0.45
const R38_AGGRO_HYSTERESIS: float = 1.06

const R38_ALLY_LAST_ART_SEC: float = 2.6
const R38_ALLY_EVENT_LIFETIME_SEC: float = 4.5
const R38_ALLY_EVENT_MAX: int = 3

const R40_POST_COMBAT_REVIVE_PCT: float = 0.35

const R38_SOUTH_SPECIES_HEIGHT_M: Dictionary = {
	"mon_coral_crab": 1.05,
	"mon_tide_jelly": 1.38,
	"mon_reef_siren": 1.72,
	"mon_tide_leviathan": 3.15,
}

const R40_CH1_VISUAL_HEIGHTS: Dictionary = {
	"mon_road_bandit": 1.74,
	"mon_road_bandit_boss": 1.92,
	"mon_moss_stalker": 1.58,
	"mon_siphon_golem": 2.48,
}

const R40_CH1_WEAKNESS: Dictionary = {
	"mon_road_bandit": {"elem": "wind", "zh": "风系弱点"},
	"mon_road_bandit_boss": {"elem": "wind", "zh": "风系弱点"},
	"mon_moss_stalker": {"elem": "flame", "zh": "火系弱点"},
	"mon_siphon_golem": {"elem": "wind", "zh": "风系弱点"},
}

const DEFAULT_SPECIES_FALLBACK: Dictionary = {
	"mon_slime": {
		"id": "mon_slime", "name_zh": "草原绿芽史莱姆", "title_zh": "北郊初阶魔物", "is_unique": false,
		"sprite_key": "mon_slime", "base_level": 2,
		"base_stats": {"max_hp": 820, "atk": 30, "mag": 18, "def": 22, "agi": 10},
		"per_level": {"max_hp": 185, "atk": 7, "mag": 5, "def": 4},
		"exp_reward": 42, "bonus_exp_reward": 18, "wp_reward": 10, "sp_reward": 8, "gold_reward": 28,
		"attack_interval_sec": 3.1, "attack_range_m": 2.1,
		"telegraph_interval_sec": 9.0, "telegraph_cast_sec": 1.95, "telegraph_radius_m": 2.8,
		"telegraph_mult": 1.45, "telegraph_name_zh": "嫩芽弹跳撞击",
		"loot_table": [], "equip_drops": [],
	},
	"mon_wolf": {
		"id": "mon_wolf", "name_zh": "晨风灰鬃野狼", "title_zh": "翠溪林地巡猎者", "is_unique": false,
		"sprite_key": "mon_wolf", "base_level": 4,
		"base_stats": {"max_hp": 1850, "atk": 56, "mag": 18, "def": 40, "agi": 18},
		"per_level": {"max_hp": 310, "atk": 11, "mag": 4, "def": 6},
		"exp_reward": 84, "bonus_exp_reward": 32, "wp_reward": 16, "sp_reward": 14, "gold_reward": 54,
		"attack_interval_sec": 2.8, "attack_range_m": 2.4,
		"telegraph_interval_sec": 8.5, "telegraph_cast_sec": 1.90, "telegraph_radius_m": 3.2,
		"telegraph_mult": 1.60, "telegraph_name_zh": "狂风扑袭撕咬",
		"loot_table": [], "equip_drops": [],
	},
	"mon_skeleton": {
		"id": "mon_skeleton", "name_zh": "古遗迹哨兵骷髅", "title_zh": "石环旧卫士", "is_unique": false,
		"sprite_key": "mon_skeleton", "base_level": 6,
		"base_stats": {"max_hp": 3600, "atk": 90, "mag": 28, "def": 64, "agi": 16},
		"per_level": {"max_hp": 520, "atk": 18, "mag": 6, "def": 10},
		"exp_reward": 155, "bonus_exp_reward": 58, "wp_reward": 24, "sp_reward": 22, "gold_reward": 96,
		"attack_interval_sec": 3.0, "attack_range_m": 2.6,
		"telegraph_interval_sec": 8.5, "telegraph_cast_sec": 2.00, "telegraph_radius_m": 3.4,
		"telegraph_mult": 1.65, "telegraph_name_zh": "哨兵重剑横扫",
		"loot_table": [], "equip_drops": [],
	},
	"mon_ruin_knight": {
		"id": "mon_ruin_knight", "name_zh": "古碑疾风骑士 · 阿尔瓦", "title_zh": "冠名精英", "is_unique": true,
		"sprite_key": "mon_ruin_knight", "base_level": 9,
		"base_stats": {"max_hp": 10800, "atk": 160, "mag": 75, "def": 96, "agi": 22},
		"per_level": {"max_hp": 980, "atk": 22, "mag": 10, "def": 12},
		"exp_reward": 380, "bonus_exp_reward": 170, "wp_reward": 65, "sp_reward": 60, "gold_reward": 320,
		"attack_interval_sec": 2.75, "attack_range_m": 3.2,
		"telegraph_interval_sec": 8.0, "telegraph_cast_sec": 2.20, "telegraph_radius_m": 4.5,
		"telegraph_mult": 1.75, "telegraph_name_zh": "古碑狂岚断罪斩",
		"loot_table": [], "equip_drops": [],
	},
}

var _actions: RefCounted = null
var _enemies_helper: RefCounted = null

var _rpg_state: RPGState = null
var _player_ctrl: Node = null
var _vfx: CombatVfx = null
var _world_root: Node3D = null
var _monster_mgr: Node = null
var _combat_audio: Node = null
var _combat_actors_root: Node3D = null
var _fallback_db: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _in_combat: bool = false
var _source_monster_id: String = ""
var _encounter_anchor: Vector3 = Vector3.ZERO
var _combat_time_sec: float = 0.0

var _allies: Array[Dictionary] = []
var _enemies: Array[Dictionary] = []
var _leader_slot: int = 0
var _locked_target_idx: int = 0

var _concert_gauge: float = 0.0
var _dodge_cd: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_vel: Vector3 = Vector3.ZERO

var _slowmo_id: int = 0
var _slowmo_active: bool = false
var _slowmo_remaining_real: float = 0.0

var _chain_attack_active: bool = false
var _chain_order: Array[int] = []
var _chain_step_idx: int = 0
var _chain_total_damage: int = 0
var _chain_history: Array[Dictionary] = []

var _resonance_last_burst_zh: String = ""
var _resonance_burst_count: int = 0
var _ending_guard: bool = false

var _cinema_focus_world_pos: Vector3 = Vector3.ZERO
var _impact_flash: float = 0.0
var _was_cinema_active: bool = false

var _override_dmg_callout_pos: bool = false
var _dmg_callout_pos_override: Vector3 = Vector3.ZERO
var _dmg_callout_promote_chain: bool = false
var _hero_regen_cache: Dictionary = {}
var _regen_cache_rpg_ref: Object = null

var _combat_has_boss: bool = false
var _leash_radius_m: float = R38_NORMAL_LEASH_M
var _leash_dist_m: float = 0.0
var _leash_enemy_dist_m: float = 0.0
var _leash_out_timer: float = 0.0
var _safe_zone_timer: float = 0.0
var _leash_warning: bool = false
var _leash_in_safe_zone: bool = false
var _leash_warn_callout_cd: float = 0.0

var _recent_ally_events: Array[Dictionary] = []

var _in_auto_attack_context: bool = false
var _auto_attack_step_idx: int = 0
var _art_exec_non_leader: bool = false
var _art_exec_ally_name: String = ""
var _callout_dmg_ctx_active: bool = false
var _callout_is_weakness: bool = false
var _callout_sector: String = "front"
var _callout_is_art: bool = false

var _last_outcome: String = ""
var _last_defeated_species: Array[String] = []
var _revive_exit_count: int = 0

# R43 Proposal X Guest Combat AI Ally (e.g. Kai thunder crossbow flank assist)
var _guest_ally_requested_id: String = ""
var _guest_ally_requested: bool = false
var _guest_ally_id: String = ""
var _guest_ally_active: bool = false
var _guest_ally_actor: BattleSpriteActor = null
var _guest_ally_pos: Vector3 = Vector3.ZERO
var _guest_ally_forward: Vector3 = Vector3(0.0, 0.0, 1.0)
var _guest_ally_timer: float = 1.8
var _guest_ally_firing_timer: float = 0.0
var _guest_ally_last_shot_time_sec: float = -1.0
var _guest_ally_shots_fired: int = 0
var _guest_ally_total_damage: int = 0
var _guest_ally_last_telemetry: Dictionary = {
	"guest_id": "",
	"active": false,
	"shots_fired": 0,
	"total_damage": 0,
	"kai_assist_shots_fired": 0,
	"kai_firing_now": false,
	"last_kai_shot_time_sec": -1.0,
}


func _init() -> void:
	_rng.randomize()
	_ensure_helpers()


func _ensure_helpers() -> void:
	if _actions == null:
		_actions = ActionsHelper.new(self)
	if _enemies_helper == null:
		_enemies_helper = EnemiesHelper.new(self)


func _exit_tree() -> void:
	if _slowmo_active or Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
	_slowmo_active = false
	_free_combat_actors_root()


func setup(rpg_state: RPGState, player_ctrl: Node, vfx: CombatVfx, world_root: Node3D) -> void:
	_ensure_helpers()
	_rpg_state = rpg_state
	_player_ctrl = player_ctrl
	_vfx = vfx
	_world_root = world_root


func set_monster_manager(mgr: Node) -> void:
	_monster_mgr = mgr


func bind_combat_audio(audio_node: Node) -> void:
	_combat_audio = audio_node


func is_audio_muted() -> bool:
	if _combat_audio != null and is_instance_valid(_combat_audio) and _combat_audio.has_method("is_muted"):
		return bool(_combat_audio.call("is_muted"))
	return false


func set_guest_ally_enabled(guest_id: String, enabled: bool) -> void:
	var clean_id: String = guest_id.strip_edges().to_lower()
	if clean_id.is_empty():
		clean_id = "kai"
	_guest_ally_requested_id = clean_id if enabled else ""
	_guest_ally_requested = enabled
	if _in_combat:
		if enabled:
			_guest_ally_id = clean_id
			_guest_ally_active = true
			if _guest_ally_actor == null or not is_instance_valid(_guest_ally_actor):
				_spawn_guest_ally_actor(clean_id)
		else:
			_free_guest_ally_actor()
			_guest_ally_active = false
	_sync_guest_telemetry_snapshot()


func is_guest_ally_active() -> bool:
	return _in_combat and _guest_ally_active and (not _guest_ally_id.is_empty())


func get_guest_ally_telemetry() -> Dictionary:
	_sync_guest_telemetry_snapshot()
	return _guest_ally_last_telemetry.duplicate(true)


func _sync_guest_telemetry_snapshot() -> void:
	var active_now: bool = is_guest_ally_active()
	var gid_out: String = _guest_ally_id if not _guest_ally_id.is_empty() else _guest_ally_requested_id
	_guest_ally_last_telemetry = {
		"guest_id": gid_out,
		"active": active_now,
		"shots_fired": _guest_ally_shots_fired,
		"total_damage": _guest_ally_total_damage,
		"kai_assist_shots_fired": _guest_ally_shots_fired if gid_out == "kai" else 0,
		"kai_firing_now": active_now and (gid_out == "kai") and (_guest_ally_firing_timer > 0.0),
		"last_kai_shot_time_sec": snappedf(_guest_ally_last_shot_time_sec, 0.01) if _guest_ally_last_shot_time_sec >= 0.0 else -1.0,
	}


func _resolve_guest_ally_texture(guest_id: String) -> Texture2D:
	if _player_ctrl != null and is_instance_valid(_player_ctrl) and _player_ctrl.has_method("_resolve_char_sheet_tex"):
		var tv: Variant = _player_ctrl.call("_resolve_char_sheet_tex", guest_id)
		if tv is Texture2D:
			return tv as Texture2D
	for cand_p: String in [
		"res://assets/round43/sprites/chars/%s_sheet.png" % guest_id,
		"res://assets/round40_polish_ch1/sprites/chars/guard_rain_sheet.png",
	]:
		var abs_p: String = ProjectSettings.globalize_path(cand_p)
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
		elif ResourceLoader.exists(cand_p):
			var res: Resource = ResourceLoader.load(cand_p)
			if res is Texture2D:
				return res as Texture2D
	return null


func _compute_guest_ally_desired_pos(tgt_e: Dictionary) -> Vector3:
	if tgt_e.is_empty():
		return _guest_ally_pos
	var epos: Vector3 = tgt_e["pos"] as Vector3
	var efwd_raw: Vector3 = tgt_e.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3
	var cam_f: Vector3 = Vector3(-efwd_raw.x, 0.0, -efwd_raw.z)
	if cam_f.length_squared() < 0.001:
		cam_f = Vector3(0.0, 0.0, -1.0)
	else:
		cam_f = cam_f.normalized()
	if _is_live_3d() and _player_ctrl != null and _player_ctrl.has_method("get_camera_forward_xz"):
		var cf: Vector3 = _player_ctrl.call("get_camera_forward_xz") as Vector3
		cf.y = 0.0
		if cf.length_squared() > 0.001:
			cam_f = cf.normalized()
	var cam_r: Vector3 = cam_f.cross(Vector3.UP).normalized()
	if cam_r.length_squared() < 0.001:
		cam_r = Vector3(1.0, 0.0, 0.0)

	# Camera-left / upper-left flank so Kai stays between left HUD (<350px) and right skill HUD (>1350px),
	# with strong lateral component (ar >= 0.84) so ROW_RIGHT crossbow aim pose renders cleanly.
	var candidate_dirs: Array[Vector3] = [
		(-cam_r * 0.84 + cam_f * 0.54).normalized(),
		(-cam_r * 0.90 + cam_f * 0.43).normalized(),
		(-cam_r * 0.72 + cam_f * 0.69).normalized(),
		(-cam_r * 0.80 - cam_f * 0.36).normalized(),
	]
	var radii: Array[float] = [4.9, 4.3, 3.8]
	var desired: Vector3 = epos + candidate_dirs[0] * 4.9
	var picked_valid: bool = false

	for rad: float in radii:
		for cdir: Vector3 in candidate_dirs:
			var cand: Vector3 = epos + cdir * rad
			for _pass_i: int in range(3):
				for ally: Dictionary in _allies:
					if not bool(ally.get("alive", false)):
						continue
					var ap: Vector3 = ally.get("pos", Vector3.ZERO) as Vector3
					var d_xz := Vector2(cand.x - ap.x, cand.z - ap.z)
					if d_xz.length() < 2.0:
						cand += (-cam_r * 0.75 + cam_f * 0.66).normalized() * 1.1
			if _monster_mgr != null and _monster_mgr.has_method("resolve_combat_ground_y"):
				var gy: float = float(_monster_mgr.call("resolve_combat_ground_y", cand.x, cand.z, epos.y))
				if absf(gy - epos.y) <= 2.2:
					cand.y = gy
					desired = cand
					picked_valid = true
					break
			else:
				cand.y = epos.y
				desired = cand
				picked_valid = true
				break
		if picked_valid:
			break
	if not picked_valid:
		desired.y = epos.y
	return desired


func _spawn_guest_ally_actor(guest_id: String) -> void:
	_free_guest_ally_actor()
	var tgt_e: Dictionary = _get_locked_enemy()
	_guest_ally_pos = _compute_guest_ally_desired_pos(tgt_e) if not tgt_e.is_empty() else (_encounter_anchor + Vector3(-3.6, 0.0, -3.4))
	var to_t: Vector3 = ((tgt_e["pos"] as Vector3) - _guest_ally_pos) if not tgt_e.is_empty() else Vector3(0.0, 0.0, -1.0)
	to_t.y = 0.0
	_guest_ally_forward = to_t.normalized() if to_t.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)

	if not _is_live_3d() or _combat_actors_root == null or not is_instance_valid(_combat_actors_root):
		return

	var actor := BattleSpriteActor.new()
	actor.name = "CombatGuest_%s" % guest_id
	var tex: Texture2D = _resolve_guest_ally_texture(guest_id)
	var cell_h: int = 128
	var cols: int = 8
	var px_h: int = 111
	var foot_y: float = 124.0
	if tex != null:
		if tex.get_height() >= 192:
			cell_h = maxi(48, int(round(float(tex.get_height()) / 4.0)))
		cols = maxi(1, int(round(float(tex.get_width()) / float(maxi(1, cell_h)))))
		foot_y = float(cell_h - 4)
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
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

	var target_h: float = 1.72 if guest_id == "kai" else 1.68
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.008, 0.032)
	var mat: ShaderMaterial = null
	var mats_obj: Variant = _player_ctrl.get("_mats") if _player_ctrl != null else null
	if mats_obj is Object and (mats_obj as Object).has_method("get_battle_sprite_mat"):
		mat = (mats_obj as Object).call("get_battle_sprite_mat", tex, cols, 4, 0.0) as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
	if ResourceLoader.exists("res://shaders/round41/r41_hd2d_sprite.gdshader"):
		var sh41: Shader = ResourceLoader.load("res://shaders/round41/r41_hd2d_sprite.gdshader") as Shader
		if sh41 != null:
			mat.shader = sh41
	if tex != null:
		mat.set_shader_parameter("sprite_tex", tex)

	actor.setup_character(guest_id, tex, mat, {
		"cols": cols,
		"rows": 4,
		"cell_px": Vector2i(cell_h, cell_h),
		"foot_anchor_y_px": foot_y,
		"world_pixel_size_m": px_size_m,
		"shadow_radius": 0.44,
		"auto_ground_foot": true,
		"enable_prompt_badge": false,
		"r40_is_hero": false,
	})
	if int(actor.get("_cols")) != cols:
		actor.set("_cols", cols)
		var amat_v: Variant = actor.get("_mat")
		if amat_v is ShaderMaterial:
			(amat_v as ShaderMaterial).set_shader_parameter("hframes", cols)
		var smat_v: Variant = actor.get("_silhouette_mat")
		if smat_v is ShaderMaterial:
			(smat_v as ShaderMaterial).set_shader_parameter("hframes", cols)
		actor.invalidate_r40_sync()
		if actor.has_method("_sync_r36_shader_uniforms"):
			actor.call("_sync_r36_shader_uniforms")
	actor.set_outline_unify_mode(2)
	actor.apply_r39_contact_shadow()
	actor.set_silhouette_config(false, Color(0.26, 0.72, 0.96, 0.24), Color(0.70, 0.94, 1.0, 0.80))
	actor.set_silhouette_suppressed(true)
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", float(px_h) * px_size_m)
	_set_n3d_pos(actor, _guest_ally_pos)
	actor.set_facing_dir(_guest_ally_forward)
	actor.set_motion_state("idle", Vector3.ZERO)
	_combat_actors_root.add_child(actor)
	if _player_ctrl != null and _player_ctrl.has_method("register_external_tilt_actor"):
		_player_ctrl.call("register_external_tilt_actor", actor)
	_guest_ally_actor = actor


func _free_guest_ally_actor() -> void:
	if _guest_ally_actor != null:
		if _player_ctrl != null and is_instance_valid(_player_ctrl):
			if _player_ctrl.has_method("unregister_external_tilt_actor"):
				_player_ctrl.call("unregister_external_tilt_actor", _guest_ally_actor)
			else:
				var ext_v: Variant = _player_ctrl.get("_external_tilt_actors")
				if ext_v is Array:
					(ext_v as Array).erase(_guest_ally_actor)
		if is_instance_valid(_guest_ally_actor):
			_guest_ally_actor.queue_free()
	_guest_ally_actor = null


func is_in_combat() -> bool:
	return _in_combat


func _play_audio_event(event_key: String, pitch_jitter: float = 0.06, vol_db: float = 0.0) -> void:
	if event_key.is_empty():
		return
	combat_audio_event.emit(event_key)
	if _combat_audio != null and is_instance_valid(_combat_audio) and _combat_audio.has_method("play_sfx"):
		_combat_audio.call("play_sfx", event_key, pitch_jitter, vol_db)


func _set_bgm_state_safe(state_name: String) -> void:
	if _combat_audio != null and is_instance_valid(_combat_audio) and _combat_audio.has_method("set_bgm_state"):
		_combat_audio.call("set_bgm_state", state_name)


func _add_camera_trauma(amount: float) -> void:
	if amount <= 0.0:
		return
	if _player_ctrl != null and is_instance_valid(_player_ctrl) and _player_ctrl.has_method("add_combat_trauma"):
		_player_ctrl.call("add_combat_trauma", amount)


func _invalidate_regen_cache_on_state(section: String) -> void:
	_actions.invalidate_regen_cache_on_state(section)


func _get_enemy_visual_h(enemy: Dictionary) -> float:
	_ensure_helpers()
	return _enemies_helper.get_enemy_visual_h(enemy)


func _get_db() -> Dictionary:
	if _rpg_state != null:
		if _rpg_state.has_method("get_database"):
			var db_v: Variant = _rpg_state.call("get_database")
			if db_v is Dictionary and not (db_v as Dictionary).is_empty():
				return db_v as Dictionary
		var prop_v: Variant = _rpg_state.get("_db")
		if prop_v is Dictionary and not (prop_v as Dictionary).is_empty():
			return prop_v as Dictionary

	if _fallback_db.is_empty():
		var path_try: String = "res://data/round40/r40_rpg_database.json"
		var abs_p: String = ProjectSettings.globalize_path(path_try)
		var raw: String = ""
		if FileAccess.file_exists(abs_p):
			raw = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(path_try):
			raw = FileAccess.get_file_as_string(path_try)
		if not raw.is_empty():
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				_fallback_db = parsed as Dictionary
	return _fallback_db


func _get_combat_cfg() -> Dictionary:
	var cfg: Dictionary = {
		"def_k": 100.0,
		"variance": 0.08,
		"base_crit_mult": 1.60,
		"wind_cancel_window_sec": 0.55,
		"wind_cancel_dmg_mult": 1.35,
		"wind_cancel_concert_bonus": 14.0,
		"perfect_dodge_window_sec": 0.34,
		"perfect_dodge_slowmo_sec": 0.42,
		"perfect_dodge_concert_bonus": 30.0,
		"action_gcd_sec": ACTION_GCD_SEC,
		"guard_duration_sec": GUARD_DURATION_SEC,
		"perfect_parry_window_sec": GUARD_PARRY_WINDOW_SEC,
		"guard_cd_sec": GUARD_CD_SEC,
		"interrupt_vuln_sec": INTERRUPT_VULN_SEC,
		"interrupt_dmg_mult": INTERRUPT_DMG_MULT,
		"flank_dmg_mult": 1.25,
		"rear_dmg_mult": 1.35,
		"combo_stage_durations": {"break": 8.0, "topple": 5.5, "gale_shatter": 2.0},
		"leash_radius_m": 18.0,
		"respawn_sec": 120.0,
	}
	if _rpg_state != null and _rpg_state.has_method("get_combat_config"):
		var ov_v: Variant = _rpg_state.call("get_combat_config")
		if ov_v is Dictionary:
			for k: Variant in (ov_v as Dictionary).keys():
				cfg[k] = (ov_v as Dictionary)[k]
			return cfg
	var db_cfg_v: Variant = _get_db().get("combat_config", {})
	if db_cfg_v is Dictionary:
		for k: Variant in (db_cfg_v as Dictionary).keys():
			cfg[k] = (db_cfg_v as Dictionary)[k]
	return cfg


func _get_enemy_def(species_id: String) -> Dictionary:
	if _rpg_state != null and _rpg_state.has_method("get_enemy_def"):
		var ev: Variant = _rpg_state.call("get_enemy_def", species_id)
		if ev is Dictionary and not (ev as Dictionary).is_empty():
			return ev as Dictionary
	var enemies_v: Variant = _get_db().get("enemies", {})
	if enemies_v is Dictionary and (enemies_v as Dictionary).has(species_id):
		var d: Variant = (enemies_v as Dictionary)[species_id]
		if d is Dictionary:
			return d as Dictionary
	return (DEFAULT_SPECIES_FALLBACK.get(species_id, DEFAULT_SPECIES_FALLBACK["mon_slime"]) as Dictionary).duplicate(true)


func _get_item_def(item_id: String) -> Dictionary:
	if _rpg_state != null and _rpg_state.has_method("get_item_def"):
		var iv: Variant = _rpg_state.call("get_item_def", item_id)
		if iv is Dictionary and not (iv as Dictionary).is_empty():
			return iv as Dictionary
	var items_v: Variant = _get_db().get("items", {})
	if items_v is Dictionary and (items_v as Dictionary).has(item_id):
		var d: Variant = (items_v as Dictionary)[item_id]
		if d is Dictionary:
			return d as Dictionary
	return {}


func _extract_combat_effects(stats: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var raw: Variant = stats.get("combat_effects", {})
	if raw is Dictionary:
		for k: Variant in (raw as Dictionary).keys():
			out[str(k)] = (raw as Dictionary)[k]
	elif raw is Array:
		for entry_v: Variant in (raw as Array):
			if entry_v is Dictionary:
				var ed: Dictionary = entry_v as Dictionary
				var k_str: String = str(ed.get("kind", ed.get("effect", ed.get("id", ""))))
				if not k_str.is_empty():
					var prev_v: float = float(out.get(k_str, 0.0))
					out[k_str] = prev_v + float(ed.get("value", 0.0))
	return out


func _effect_val(fx: Dictionary, keys: Array, default_val: float = 0.0) -> float:
	for k_v: Variant in keys:
		var k: String = str(k_v)
		if fx.has(k):
			return float(fx[k])
	return default_val


func _get_n3d_pos(n: Node3D) -> Vector3:
	if n == null:
		return Vector3.ZERO
	return n.global_position if n.is_inside_tree() else n.position


func _set_n3d_pos(n: Node3D, p: Vector3) -> void:
	if n == null:
		return
	if n.is_inside_tree():
		n.global_position = p
	else:
		n.position = p


func _is_live_3d() -> bool:
	if _player_ctrl == null or not is_instance_valid(_player_ctrl):
		return false
	var pb: Variant = _player_ctrl.get("player_body")
	return pb is CharacterBody3D and is_instance_valid(pb as Object)


# ============================================================================
# Encounter Lifecycle
# ============================================================================

func start_encounter(enemy_specs: Array, anchor_pos: Vector3, source_monster_id: String = "") -> bool:
	_ensure_helpers()
	if _in_combat or _rpg_state == null or enemy_specs.is_empty():
		return false

	Engine.time_scale = 1.0
	_slowmo_active = false
	_slowmo_remaining_real = 0.0
	_chain_attack_active = false
	_chain_order.clear()
	_chain_history.clear()
	_chain_step_idx = 0
	_chain_total_damage = 0
	_dodge_cd = 0.0
	_dodge_timer = 0.0
	_dodge_vel = Vector3.ZERO
	_combat_time_sec = 0.0
	_resonance_last_burst_zh = ""
	_resonance_burst_count = 0
	_ending_guard = false

	_impact_flash = 0.0
	_was_cinema_active = false
	_cinema_focus_world_pos = anchor_pos
	_hero_regen_cache.clear()
	_actions.ensure_regen_cache_signal()

	_recent_ally_events.clear()
	_leash_out_timer = 0.0
	_safe_zone_timer = 0.0
	_leash_dist_m = 0.0
	_leash_enemy_dist_m = 0.0
	_leash_warning = false
	_leash_in_safe_zone = false
	_leash_warn_callout_cd = 0.0
	_combat_has_boss = false
	_in_auto_attack_context = false
	_art_exec_non_leader = false
	_callout_dmg_ctx_active = false

	_source_monster_id = source_monster_id
	_encounter_anchor = anchor_pos

	var squad: Array[String] = _rpg_state.get_active_squad()
	if squad.is_empty():
		squad = ["aren", "baron", "lina"]
	var leader_id: String = _rpg_state.get_leader_id()
	_leader_slot = squad.find(leader_id)
	if _leader_slot < 0:
		_leader_slot = 0
		leader_id = squad[0]
		_rpg_state.set_leader(leader_id)

	var live_3d: bool = _is_live_3d()
	var comp_ids: Array[String] = []
	for si: int in range(squad.size()):
		if si != _leader_slot:
			comp_ids.append(squad[si])

	if _player_ctrl != null and _player_ctrl.has_method("sync_active_party_visuals"):
		_player_ctrl.call("sync_active_party_visuals", leader_id, comp_ids)
	if live_3d and _player_ctrl.has_method("set_combat_companion_override"):
		_player_ctrl.call("set_combat_companion_override", true)

	_allies.clear()
	var start_concert_bonus: float = 0.0
	var comp_cursor: int = 0
	for si: int in range(squad.size()):
		var hid: String = squad[si]
		var rec: Dictionary = _rpg_state.get_hero_record(hid)
		var stats: Dictionary = _rpg_state.get_hero_stats(hid)
		var max_hp: int = maxi(1, int(stats.get("max_hp", 180)))
		var hp_now: int = clampi(int(stats.get("hp", max_hp)), 0, max_hp)
		if si == _leader_slot and hp_now <= 0:
			hp_now = maxi(1, int(round(float(max_hp) * 0.25)))
			_rpg_state.set_hero_hp(hid, hp_now)

		var fx: Dictionary = _extract_combat_effects(stats)
		start_concert_bonus += _effect_val(fx, ["start_concert", "start_concert_bonus"], 0.0)

		var pos: Vector3 = anchor_pos + Vector3(0.0, 0.0, 3.0)
		var comp_idx: int = -1
		if si == _leader_slot:
			if live_3d:
				var pb: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
				pos = _get_n3d_pos(pb)
		else:
			comp_idx = comp_cursor
			comp_cursor += 1
			if live_3d and _player_ctrl.has_method("get_companion_world_pos"):
				var cpos: Vector3 = _player_ctrl.call("get_companion_world_pos", comp_idx) as Vector3
				if cpos != Vector3.ZERO:
					pos = cpos
			else:
				var x_off: float = -2.1 if comp_idx == 0 else 2.1
				pos = anchor_pos + Vector3(x_off, 0.0, 3.3)

		var role: String = str(stats.get("role", rec.get("role", "attacker")))
		if live_3d and pos.distance_to(anchor_pos) > 10.0:
			if si == _leader_slot:
				pos = anchor_pos + Vector3(0.0, 0.0, 2.4)
				var pb_snap: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
				_set_n3d_pos(pb_snap, pos)
				pb_snap.reset_physics_interpolation()
			else:
				var x_off: float = -1.9 if comp_idx == 0 else 1.9
				pos = anchor_pos + Vector3(x_off, 0.0, 2.6)
				var comps_arr: Variant = _player_ctrl.get("companions")
				if comps_arr is Array and comp_idx >= 0 and comp_idx < (comps_arr as Array).size():
					var cd_v: Variant = (comps_arr as Array)[comp_idx]
					if cd_v is Dictionary:
						var cb_snap: CharacterBody3D = (cd_v as Dictionary).get("body", null) as CharacterBody3D
						if cb_snap != null:
							_set_n3d_pos(cb_snap, pos)
							cb_snap.reset_physics_interpolation()

		var fwd_v: Vector3 = anchor_pos - pos
		fwd_v.y = 0.0
		var fwd_n: Vector3 = fwd_v.normalized() if fwd_v.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)

		var ally_rec: Dictionary = {
			"slot": si,
			"comp_ctrl_idx": comp_idx,
			"hero_id": hid,
			"name_zh": str(stats.get("name_zh", rec.get("name_zh", hid))),
			"role": role,
			"pos": pos,
			"forward": fwd_n,
			"hp": hp_now,
			"max_hp": max_hp,
			"alive": hp_now > 0,
			"aggro": 15.0 if role == "defender" else 8.0,
			"auto_timer": 0.45 + 0.18 * float(si),
			"auto_step": 0,
			"wind_cancel_timer": 0.0,
			"art_cds": [0.0, 0.0, 0.0, 0.0],
			"art_max_cds": [1.0, 1.0, 1.0, 1.0],
			"talent_charge": 0.0,
			"ai_art_cooldown": 1.4 + 0.5 * float(si),
			"action_lock_timer": 0.0,
			"guard_cd": 0.0,
			"guard_timer": 0.0,
			"parry_timer": 0.0,
			"buffs": [],
			"invuln_timer": 0.0,
			"hit_flash_timer": 0.0,
		}
		_init_ally_telemetry_fields(ally_rec)
		_allies.append(ally_rec)

	_concert_gauge = clampf(start_concert_bonus, 0.0, CONCERT_MAX)

	_enemies.clear()
	_free_combat_actors_root()
	if _world_root != null and is_instance_valid(_world_root):
		_combat_actors_root = Node3D.new()
		_combat_actors_root.name = "CombatEnemyActors"
		_world_root.add_child(_combat_actors_root)

	var leader_pos: Vector3 = _allies[_leader_slot]["pos"] as Vector3
	var n_en: int = enemy_specs.size()
	var engaged_world_ids: Array[String] = []
	for ei: int in range(n_en):
		var spec: Dictionary = enemy_specs[ei] as Dictionary if enemy_specs[ei] is Dictionary else {}
		var sp_id: String = str(spec.get("species_id", spec.get("kind", "mon_slime")))
		var edef: Dictionary = _get_enemy_def(sp_id)
		var base_lv: int = maxi(1, int(edef.get("base_level", 2)))
		var lv: int = maxi(1, int(spec.get("level", base_lv)))
		var lv_diff: int = maxi(0, lv - base_lv)

		var bs: Dictionary = edef.get("base_stats", {}) as Dictionary
		var pl: Dictionary = edef.get("per_level", {}) as Dictionary
		var max_hp: int = maxi(30, int(round(float(bs.get("max_hp", 180)) + float(pl.get("max_hp", 40)) * float(lv_diff))))
		var atk: int = maxi(5, int(round(float(bs.get("atk", 18)) + float(pl.get("atk", 4)) * float(lv_diff))))
		var mag: int = maxi(5, int(round(float(bs.get("mag", 12)) + float(pl.get("mag", 3)) * float(lv_diff))))
		var edef_stat: int = maxi(1, int(round(float(bs.get("def", 10)) + float(pl.get("def", 2)) * float(lv_diff))))
		var agi: int = maxi(4, int(bs.get("agi", 10)))

		var world_mon_id: String = str(spec.get("world_monster_id", spec.get("monster_id", "")))
		if world_mon_id.is_empty() and ei == 0 and not source_monster_id.is_empty() and _monster_mgr != null:
			if _monster_mgr.has_method("has_monster") and bool(_monster_mgr.call("has_monster", source_monster_id)):
				world_mon_id = source_monster_id

		var use_world_monster: bool = false
		if not world_mon_id.is_empty() and _monster_mgr != null and _monster_mgr.has_method("set_monster_combat_pose"):
			if _monster_mgr.has_method("has_monster") and bool(_monster_mgr.call("has_monster", world_mon_id)):
				use_world_monster = true
			elif _monster_mgr.has_method("get_monster_node_pos"):
				var check_p: Vector3 = _monster_mgr.call("get_monster_node_pos", world_mon_id) as Vector3
				if check_p != Vector3.ZERO:
					use_world_monster = true

		var epos: Vector3 = anchor_pos
		if spec.has("pos") and spec["pos"] is Vector3:
			epos = spec["pos"] as Vector3
		elif use_world_monster and _monster_mgr.has_method("get_monster_node_pos"):
			epos = _monster_mgr.call("get_monster_node_pos", world_mon_id) as Vector3
		elif n_en > 1:
			var spread: float = (float(ei) - float(n_en - 1) * 0.5) * 2.6
			epos = anchor_pos + Vector3(spread, 0.0, -0.4 * absf(spread))

		var to_l: Vector3 = leader_pos - epos
		to_l.y = 0.0
		var efwd: Vector3 = to_l.normalized() if to_l.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
		var is_unique: bool = bool(spec.get("is_unique", edef.get("is_unique", false)))
		var w_info: Dictionary = _enemies_helper.resolve_enemy_weakness(sp_id, edef)

		var enemy_actor: BattleSpriteActor = null
		if use_world_monster:
			engaged_world_ids.append(world_mon_id)
		else:
			world_mon_id = ""
			enemy_actor = _enemies_helper.spawn_enemy_sprite_actor(sp_id, epos, efwd)
			if enemy_actor != null and sp_id == "mon_siphon_golem":
				enemy_actor.set("_shadow_radius_cfg", 1.85)
				if enemy_actor.has_method("apply_r39_contact_shadow"):
					enemy_actor.call("apply_r39_contact_shadow")

		var ring_r: float = 1.55 if is_unique else 1.15
		var gs_enabled: bool = (sp_id in ["mon_wolf", "mon_skeleton", "mon_ruin_knight"])
		match sp_id:
			"mon_cliff_golem":
				gs_enabled = true
				ring_r = 1.68
			"mon_boar":
				gs_enabled = true
				ring_r = 1.25
			"mon_wind_hawk":
				ring_r = 1.20
			"mon_tide_leviathan":
				gs_enabled = true
				ring_r = 1.95
			"mon_coral_crab":
				gs_enabled = true
				ring_r = 1.26
			"mon_tide_jelly":
				ring_r = 1.22
			"mon_reef_siren":
				ring_r = 1.28
			"mon_siphon_golem":
				gs_enabled = true
				ring_r = 1.72
			"mon_road_bandit_boss":
				gs_enabled = true
				ring_r = 1.48
			"mon_road_bandit":
				ring_r = 1.24
			"mon_moss_stalker":
				ring_r = 1.26

		if is_unique:
			_combat_has_boss = true

		var enemy_rec: Dictionary = {
			"idx": ei,
			"world_monster_id": world_mon_id,
			"species_id": sp_id,
			"name_zh": str(spec.get("name_zh", edef.get("name_zh", sp_id))),
			"title_zh": str(spec.get("title_zh", edef.get("title_zh", ""))),
			"is_unique": is_unique,
			"weakness_zh": str(w_info["zh"]),
			"weakness_elem": str(w_info["elem"]),
			"no_escape": bool(spec.get("no_escape", false)),
			"level": lv,
			"pos": epos,
			"forward": efwd,
			"hp": max_hp,
			"max_hp": max_hp,
			"atk": atk,
			"mag": mag,
			"def": edef_stat,
			"agi": agi,
			"alive": true,
			"defeated_notified": false,
			"combo_stage": "",
			"combo_timer": 0.0,
			"combo_max_timer": 1.0,
			"element_prime": "",
			"element_prime_timer": 0.0,
			"quake_cd": 0.0,
			"aggro_target_slot": _leader_slot,
			"attack_timer": 1.4 + 0.35 * float(ei),
			"attack_interval": float(edef.get("attack_interval_sec", 2.8)),
			"attack_range": float(edef.get("attack_range_m", 2.6)),
			"normal_windup_active": false,
			"normal_windup_elapsed": 0.0,
			"normal_windup_duration": NORMAL_WINDUP_SEC,
			"normal_windup_target_slot": _leader_slot,
			"telegraph_timer": float(edef.get("telegraph_interval_sec", 8.0)) * 0.48 + 1.0 * float(ei),
			"telegraph_interval": float(edef.get("telegraph_interval_sec", 8.0)),
			"telegraph_cast_sec": float(edef.get("telegraph_cast_sec", 1.95)),
			"telegraph_radius": float(edef.get("telegraph_radius_m", 3.8)),
			"telegraph_mult": float(edef.get("telegraph_mult", 1.8)),
			"telegraph_name_zh": str(edef.get("telegraph_name_zh", "强袭蓄力")),
			"telegraph_active": false,
			"telegraph_elapsed": 0.0,
			"telegraph_wind_cancel_granted": false,
			"telegraph_dodged": false,
			"guard_stance_enabled": gs_enabled,
			"guard_stance_active": false,
			"guard_stance_timer": 0.0,
			"guard_stance_cd": 9.5 + 1.5 * float(ei),
			"guard_stance_hp_triggered": false,
			"vuln_timer": 0.0,
			"hit_flash_timer": 0.0,
			"ring_radius": ring_r,
			"actor": enemy_actor,
			"_prev_tel_active": false,
			"_prev_nw_active": false,
			"_prev_guard_stance": false,
		}
		_enemies.append(enemy_rec)

	if _monster_mgr != null and not engaged_world_ids.is_empty() and _monster_mgr.has_method("set_combat_engaged_monsters"):
		_monster_mgr.call("set_combat_engaged_monsters", engaged_world_ids)
	for e_init: Dictionary in _enemies:
		_enemies_helper.sync_enemy_actor_visual(e_init, false)

	_locked_target_idx = 0
	_in_combat = true
	_set_hero_silhouettes_suppressed(true)

	var tgt_e: Dictionary = _get_locked_enemy()
	if not tgt_e.is_empty():
		var e_boss_p: Vector3 = tgt_e["pos"] as Vector3
		var e_ring_r: float = float(tgt_e.get("ring_radius", 1.2))
		if e_ring_r >= 1.6 and _leader_slot >= 0 and _leader_slot < _allies.size() and bool(_allies[_leader_slot].get("alive", false)):
			var leader_a0: Dictionary = _allies[_leader_slot]
			var lp0: Vector3 = leader_a0["pos"] as Vector3
			var d_xz := Vector2(lp0.x - e_boss_p.x, lp0.z - e_boss_p.z)
			if d_xz.length_squared() < 0.01:
				var ef0: Vector3 = tgt_e.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3
				d_xz = Vector2(ef0.x, ef0.z).normalized()
			var cur_d: float = d_xz.length()
			var want_d: float = clampf(cur_d + 0.95, e_ring_r + 1.45, e_ring_r + 1.95)
			if cur_d < want_d - 0.05:
				var dir_n: Vector2 = d_xz.normalized()
				var pushed_p := Vector3(e_boss_p.x + dir_n.x * want_d, lp0.y, e_boss_p.z + dir_n.y * want_d)
				if _monster_mgr != null and _monster_mgr.has_method("resolve_combat_ground_y"):
					pushed_p.y = float(_monster_mgr.call("resolve_combat_ground_y", pushed_p.x, pushed_p.z, pushed_p.y))
				leader_a0["pos"] = pushed_p
				leader_a0["forward"] = Vector3(-dir_n.x, 0.0, -dir_n.y)
				if live_3d:
					var pb0: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
					if pb0 != null and is_instance_valid(pb0):
						_set_n3d_pos(pb0, pushed_p)
						pb0.velocity = Vector3.ZERO
						pb0.reset_physics_interpolation()

	if _player_ctrl != null and _player_ctrl.has_method("enter_combat_camera"):
		_player_ctrl.call("enter_combat_camera", _enemies[0]["pos"] as Vector3, false)

	if not tgt_e.is_empty():
		if not live_3d and _leader_slot >= 0 and _leader_slot < _allies.size() and bool(_allies[_leader_slot].get("alive", false)):
			var leader_a: Dictionary = _allies[_leader_slot]
			var lead_p: Vector3 = _actions.compute_companion_desired_pos(leader_a, tgt_e)
			if _monster_mgr != null and _monster_mgr.has_method("resolve_combat_ground_y"):
				lead_p.y = float(_monster_mgr.call("resolve_combat_ground_y", lead_p.x, lead_p.z, lead_p.y))
			leader_a["pos"] = lead_p
		for _form_pass: int in range(2):
			for ally: Dictionary in _allies:
				if int(ally["slot"]) == _leader_slot or not bool(ally["alive"]):
					continue
				var desired_p: Vector3 = _adjust_companion_combat_pos(ally, _actions.compute_companion_desired_pos(ally, tgt_e), tgt_e)
				if _monster_mgr != null and _monster_mgr.has_method("resolve_combat_ground_y"):
					desired_p.y = float(_monster_mgr.call("resolve_combat_ground_y", desired_p.x, desired_p.z, desired_p.y))
				ally["pos"] = desired_p
				var fdir: Vector3 = (tgt_e["pos"] as Vector3) - desired_p
				fdir.y = 0.0
				if fdir.length_squared() > 0.001:
					ally["forward"] = fdir.normalized()
				if _form_pass == 1 and live_3d:
					var cidx: int = int(ally.get("comp_ctrl_idx", -1))
					var comps_v: Variant = _player_ctrl.get("companions")
					if comps_v is Array and cidx >= 0 and cidx < (comps_v as Array).size():
						var cd: Variant = (comps_v as Array)[cidx]
						if cd is Dictionary:
							var cb: CharacterBody3D = (cd as Dictionary).get("body", null) as CharacterBody3D
							if cb != null and is_instance_valid(cb):
								_set_n3d_pos(cb, desired_p)
								cb.velocity = Vector3.ZERO
								cb.reset_physics_interpolation()
		_cinema_focus_world_pos = (_allies[_leader_slot]["pos"] as Vector3).lerp(tgt_e["pos"] as Vector3, 0.42)

	_leash_radius_m = R38_BOSS_LEASH_M if _combat_has_boss else R38_NORMAL_LEASH_M
	_guest_ally_shots_fired = 0
	_guest_ally_total_damage = 0
	_guest_ally_firing_timer = 0.0
	_guest_ally_last_shot_time_sec = -1.0
	_guest_ally_timer = _rng.randf_range(1.6, 2.2)
	var want_guest_kai: bool = _guest_ally_requested and (_guest_ally_requested_id == "kai")
	if not want_guest_kai and _rpg_state != null:
		var kai_comp: bool = _rpg_state.has_method("is_kai_companion_active") and bool(_rpg_state.call("is_kai_companion_active"))
		var src_low: String = source_monster_id.to_lower()
		var is_ch1_or_west_fight: bool = (anchor_pos.x <= -220.0) or ("siphon_golem" in src_low) or ("moss_stalker" in src_low) or ("lorne" in src_low) or ("c1_" in src_low)
		var has_siphon_boss: bool = ("siphon_golem" in src_low)
		for e_chk: Dictionary in _enemies:
			var sp_chk: String = str(e_chk.get("species_id", ""))
			if sp_chk == "mon_siphon_golem":
				has_siphon_boss = true
				is_ch1_or_west_fight = true
			elif sp_chk == "mon_moss_stalker":
				is_ch1_or_west_fight = true
		if (kai_comp and is_ch1_or_west_fight) or has_siphon_boss:
			want_guest_kai = true
	if want_guest_kai:
		_guest_ally_id = "kai"
		_guest_ally_active = true
		_spawn_guest_ally_actor("kai")
	else:
		_guest_ally_id = ""
		_guest_ally_active = false
		_free_guest_ally_actor()
	_sync_guest_telemetry_snapshot()

	_enemies_helper.update_vfx_rings()
	_play_audio_event("battle_start", 0.02, 0.0)
	_set_bgm_state_safe("boss" if _combat_has_boss else "battle")

	var snap: Dictionary = get_combat_hud_snapshot()
	combat_started.emit(snap)
	return true


func _init_ally_telemetry_fields(ally: Dictionary) -> void:
	ally["last_aggro_gain_time"] = _combat_time_sec
	ally["taunt_lock_timer"] = 0.0
	ally["aggro_decaying"] = false
	ally["last_art_id"] = ""
	ally["last_art_name_zh"] = ""
	ally["last_art_effect_zh"] = ""
	ally["last_art_kind"] = ""
	ally["last_art_elem"] = "phys"
	ally["last_art_timer"] = 0.0
	ally["last_art_max"] = R38_ALLY_LAST_ART_SEC


func _free_combat_actors_root() -> void:
	_free_guest_ally_actor()
	if _combat_actors_root != null and is_instance_valid(_combat_actors_root):
		_combat_actors_root.queue_free()
	_combat_actors_root = null


# ============================================================================
# Simulation Step, Leash & Squad Sync
# ============================================================================

func step(dt: float) -> void:
	if not _in_combat or _ending_guard:
		return

	var safe_dt: float = clampf(dt, 0.0, 0.1)
	var real_dt: float = clampf(safe_dt / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)
	var flash_dt: float = clampf(safe_dt / maxf(Engine.time_scale, 0.05), 0.0, 0.1)
	_impact_flash = maxf(0.0, _impact_flash - flash_dt * 3.8)

	if _chain_attack_active and _vfx != null and _vfx.has_method("set_cinema_clean_ground"):
		_vfx.call("set_cinema_clean_ground", true)

	if _slowmo_active:
		_slowmo_remaining_real -= real_dt
		if _slowmo_remaining_real <= 0.0:
			_slowmo_active = false
			_slowmo_remaining_real = 0.0
			Engine.time_scale = 1.0

	if _vfx != null:
		_vfx.step(real_dt)

	if _chain_attack_active:
		_enemies_helper.update_vfx_rings()
		if _vfx != null and _vfx.has_method("update_target_overhead_arrow"):
			_vfx.call("update_target_overhead_arrow", Vector3.ZERO, 1.6, false)
		return

	_combat_time_sec += safe_dt
	if _rpg_state != null:
		_rpg_state.tick_pouch_buffs(safe_dt)

	_dodge_cd = maxf(0.0, _dodge_cd - safe_dt)
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - safe_dt)
		if _dodge_timer <= 0.0:
			if _player_ctrl != null and _player_ctrl.has_method("set_combat_movement_override"):
				_player_ctrl.call("set_combat_movement_override", false, Vector3.ZERO)
		elif not _is_live_3d():
			var l_ally: Dictionary = _allies[_leader_slot]
			l_ally["pos"] = (l_ally["pos"] as Vector3) + _dodge_vel * safe_dt

	_sync_squad_roster_with_rpg_state()
	_sync_leader_and_party_positions(safe_dt)
	_ensure_valid_locked_target()

	for ally: Dictionary in _allies:
		_actions.step_ally_timers(ally, safe_dt)

	for ally: Dictionary in _allies:
		if not bool(ally["alive"]):
			continue
		_actions.step_ally_auto_attack(ally, safe_dt)

	_actions.step_companion_ai(safe_dt)
	_actions.step_guest_ally(safe_dt)
	_enemies_helper.step_enemies(safe_dt)
	_enemies_helper.update_vfx_rings()

	var tgt_e: Dictionary = _get_locked_enemy()
	if _vfx != null and _vfx.has_method("update_target_overhead_arrow"):
		if not tgt_e.is_empty() and not _chain_attack_active:
			_vfx.call("update_target_overhead_arrow", tgt_e["pos"] as Vector3, _get_enemy_visual_h(tgt_e), true)
		else:
			_vfx.call("update_target_overhead_arrow", Vector3.ZERO, 1.6, false)
	if _player_ctrl != null and _player_ctrl.has_method("update_combat_camera_target") and not tgt_e.is_empty():
		_player_ctrl.call("update_combat_camera_target", tgt_e["pos"] as Vector3, safe_dt)

	if _all_enemies_dead():
		_finish_victory()
		return
	if _all_allies_dead():
		_finish_defeat()
		return

	if not tgt_e.is_empty() and _leader_slot >= 0 and _leader_slot < _allies.size():
		_cinema_focus_world_pos = (_allies[_leader_slot]["pos"] as Vector3).lerp(tgt_e["pos"] as Vector3, 0.36)

	_step_recent_ally_events(safe_dt)
	_step_leash_and_safe_zone(safe_dt)


func _sync_leader_and_party_positions(dt: float) -> void:
	_set_hero_silhouettes_suppressed(true)
	var live_3d: bool = _is_live_3d()
	var tgt_e: Dictionary = _get_locked_enemy()
	var target_pos: Vector3 = tgt_e.get("pos", _encounter_anchor) as Vector3
	var min_sep: float = maxf(MIN_ALLY_SEP_M, 1.95)

	if _leader_slot >= 0 and _leader_slot < _allies.size():
		var leader_a: Dictionary = _allies[_leader_slot]
		if live_3d:
			var pb: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
			leader_a["pos"] = _get_n3d_pos(pb)
			var aa: Variant = _player_ctrl.get("aren_actor")
			if aa is BattleSpriteActor:
				leader_a["forward"] = (aa as BattleSpriteActor).facing_dir
		elif _dodge_timer <= 0.0 and bool(leader_a["alive"]) and not tgt_e.is_empty():
			var cur_p: Vector3 = leader_a["pos"] as Vector3
			var lead_goal: Vector3 = _actions.compute_companion_desired_pos(leader_a, tgt_e)
			var next_lp: Vector3 = cur_p.move_toward(lead_goal, 5.8 * dt)
			leader_a["pos"] = next_lp
			var to_e: Vector3 = target_pos - next_lp
			to_e.y = 0.0
			if to_e.length_squared() > 0.001:
				leader_a["forward"] = to_e.normalized()

	for ally: Dictionary in _allies:
		var slot: int = int(ally["slot"])
		if slot == _leader_slot or not bool(ally["alive"]):
			continue
		var desired_pos: Vector3 = _adjust_companion_combat_pos(ally, _actions.compute_companion_desired_pos(ally, tgt_e), tgt_e)
		var cur_pos: Vector3 = ally["pos"] as Vector3
		var too_close: bool = false
		for oa: Dictionary in _allies:
			if int(oa["slot"]) == slot or not bool(oa.get("alive", false)):
				continue
			var op: Vector3 = oa["pos"] as Vector3
			if Vector2(cur_pos.x - op.x, cur_pos.z - op.z).length() < min_sep:
				too_close = true
				break
		if live_3d:
			var comp_idx: int = int(ally["comp_ctrl_idx"])
			if _player_ctrl.has_method("steer_companion_to"):
				_player_ctrl.call("steer_companion_to", comp_idx, desired_pos, 8.4 if too_close else 5.8, target_pos, dt)
			if _player_ctrl.has_method("get_companion_world_pos"):
				var cpos: Vector3 = _player_ctrl.call("get_companion_world_pos", comp_idx) as Vector3
				if cpos != Vector3.ZERO:
					ally["pos"] = cpos
		else:
			var next_cp: Vector3 = cur_pos.move_toward(desired_pos, (7.6 if too_close else 5.4) * dt)
			ally["pos"] = next_cp
			var fdir: Vector3 = target_pos - next_cp
			fdir.y = 0.0
			if fdir.length_squared() > 0.001:
				ally["forward"] = fdir.normalized()


func _adjust_companion_combat_pos(ally: Dictionary, desired_pos: Vector3, tgt_e: Dictionary) -> Vector3:
	var role: String = str(ally.get("role", ""))
	if role == "healer":
		return _adjust_healer_midfield_pos(ally, desired_pos, tgt_e)
	if role == "defender":
		return _adjust_defender_flank_pos(ally, desired_pos, tgt_e)
	return desired_pos


func _compute_combat_cam_basis(e_pos: Vector3) -> Array[Vector3]:
	var cam_fwd := Vector3.ZERO
	if _player_ctrl != null and is_instance_valid(_player_ctrl):
		var cam_v: Variant = _player_ctrl.get("player_cam")
		if cam_v is Camera3D and is_instance_valid(cam_v as Camera3D):
			cam_fwd = -((cam_v as Camera3D).global_transform.basis.z)
			cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.001 and _leader_slot >= 0 and _leader_slot < _allies.size():
		cam_fwd = e_pos - (_allies[_leader_slot]["pos"] as Vector3)
		cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.001:
		cam_fwd = Vector3(0.0, 0.0, -1.0)
	cam_fwd = cam_fwd.normalized()
	var cam_right: Vector3 = cam_fwd.cross(Vector3.UP).normalized()
	var cam_back: Vector3 = -cam_fwd
	var basis: Array[Vector3] = [cam_fwd, cam_right, cam_back]
	return basis


func _combat_cam_offset_pos(e_pos: Vector3, cam_right: Vector3, cam_back: Vector3, lat_x: float, fwd_z: float, base_y: float) -> Vector3:
	return Vector3(e_pos.x + cam_right.x * lat_x + cam_back.x * fwd_z, base_y, e_pos.z + cam_right.z * lat_x + cam_back.z * fwd_z)


func _adjust_healer_midfield_pos(ally: Dictionary, desired_pos: Vector3, tgt_e: Dictionary) -> Vector3:
	if str(ally.get("role", "")) != "healer" or tgt_e.is_empty():
		return desired_pos
	var e_pos: Vector3 = tgt_e.get("pos", _encounter_anchor) as Vector3
	var basis: Array[Vector3] = _compute_combat_cam_basis(e_pos)
	var cam_right: Vector3 = basis[1]
	var cam_back: Vector3 = basis[2]
	var rel := Vector3(desired_pos.x - e_pos.x, 0.0, desired_pos.z - e_pos.z)
	var lat_x: float = rel.dot(cam_right)
	var fwd_z: float = rel.dot(cam_back)
	# Pull Lina +1.15m toward arena center axis so e2e_05 never crops her at bottom-left, while staying clear of Boss silhouette
	if lat_x < -1.75:
		lat_x = clampf(lat_x + 1.15, -2.35, -1.55)
	fwd_z = clampf(fwd_z, 2.25, 3.15)
	return _combat_cam_offset_pos(e_pos, cam_right, cam_back, lat_x, fwd_z, desired_pos.y)


func _adjust_defender_flank_pos(ally: Dictionary, desired_pos: Vector3, tgt_e: Dictionary) -> Vector3:
	if str(ally.get("role", "")) != "defender" or tgt_e.is_empty():
		return desired_pos
	var e_pos: Vector3 = tgt_e.get("pos", _encounter_anchor) as Vector3
	var e_ring_r: float = float(tgt_e.get("ring_radius", 1.2))
	var basis: Array[Vector3] = _compute_combat_cam_basis(e_pos)
	var cam_right: Vector3 = basis[1]
	var cam_back: Vector3 = basis[2]

	var has_lead: bool = false
	var lead_pos := Vector3.ZERO
	var lead_lat: float = 0.0
	if _leader_slot >= 0 and _leader_slot < _allies.size() and bool(_allies[_leader_slot].get("alive", false)):
		lead_pos = _allies[_leader_slot]["pos"] as Vector3
		lead_lat = Vector3(lead_pos.x - e_pos.x, 0.0, lead_pos.z - e_pos.z).dot(cam_right)
		has_lead = true

	# Place Baron on the camera-right melee flank (opposite Lina) with hysteresis so leader strafing does not jitter sides
	var cur_pos: Vector3 = ally.get("pos", desired_pos) as Vector3
	var cur_lat: float = Vector3(cur_pos.x - e_pos.x, 0.0, cur_pos.z - e_pos.z).dot(cam_right)
	var side_sign: float = 1.0
	if has_lead:
		if cur_lat < -0.5:
			side_sign = -1.0 if lead_lat > 1.25 else 1.0
		elif lead_lat > 1.65:
			side_sign = -1.0

	var min_side_x: float = maxf(1.85, e_ring_r + 0.50)
	var rel := Vector3(desired_pos.x - e_pos.x, 0.0, desired_pos.z - e_pos.z)
	var fwd_z: float = clampf(rel.dot(cam_back), 0.90 if side_sign < 0.0 else 1.15, 1.35 if side_sign < 0.0 else 1.68)
	var lat_x: float = side_sign * min_side_x
	if has_lead:
		if side_sign > 0.0 and lead_lat > lat_x - 1.85:
			lat_x = clampf(maxf(min_side_x, lead_lat + 1.85), min_side_x, min_side_x + 1.05)
		elif side_sign < 0.0 and lead_lat < lat_x + 1.85:
			lat_x = -clampf(maxf(min_side_x, -lead_lat + 1.85), min_side_x, min_side_x + 0.90)

	var cand: Vector3 = _combat_cam_offset_pos(e_pos, cam_right, cam_back, lat_x, fwd_z, desired_pos.y)
	var sep_lead_min: float = maxf(MIN_ALLY_SEP_M, 2.20)
	if has_lead and Vector2(cand.x - lead_pos.x, cand.z - lead_pos.z).length() < sep_lead_min:
		lat_x = clampf(lat_x + side_sign * 0.48, -3.65, 3.65)
		cand = _combat_cam_offset_pos(e_pos, cam_right, cam_back, lat_x, fwd_z, desired_pos.y)

	var my_slot: int = int(ally.get("slot", -1))
	var min_sep: float = maxf(MIN_ALLY_SEP_M, 1.95)
	for oa: Dictionary in _allies:
		var o_slot: int = int(oa.get("slot", -1))
		if o_slot == my_slot or o_slot == _leader_slot or not bool(oa.get("alive", false)):
			continue
		var op: Vector3 = oa["pos"] as Vector3
		if Vector2(cand.x - op.x, cand.z - op.z).length() < min_sep:
			var o_rel := Vector3(op.x - e_pos.x, 0.0, op.z - e_pos.z)
			var o_fwd: float = o_rel.dot(cam_back)
			fwd_z = clampf(fwd_z + (-0.55 if o_fwd >= fwd_z else 0.42), 0.60, 1.68)
			cand = _combat_cam_offset_pos(e_pos, cam_right, cam_back, lat_x, fwd_z, desired_pos.y)
			if Vector2(cand.x - op.x, cand.z - op.z).length() < min_sep:
				lat_x = clampf(lat_x + side_sign * 0.42, -3.65, 3.65)
				cand = _combat_cam_offset_pos(e_pos, cam_right, cam_back, lat_x, fwd_z, desired_pos.y)
	return cand


func _sync_squad_roster_with_rpg_state() -> void:
	if _rpg_state == null or _allies.is_empty():
		return
	var squad: Array[String] = _rpg_state.get_active_squad()
	var changed: bool = false
	for si: int in range(mini(squad.size(), _allies.size())):
		var want_hid: String = squad[si]
		var ally: Dictionary = _allies[si]
		if str(ally["hero_id"]) == want_hid:
			if not ally.has("last_aggro_gain_time"):
				_init_ally_telemetry_fields(ally)
			continue
		changed = true
		var rec: Dictionary = _rpg_state.get_hero_record(want_hid)
		var stats: Dictionary = _rpg_state.get_hero_stats(want_hid)
		var max_hp: int = maxi(1, int(stats.get("max_hp", 180)))
		var hp_now: int = clampi(int(stats.get("hp", max_hp)), 0, max_hp)
		ally["hero_id"] = want_hid
		ally["name_zh"] = str(stats.get("name_zh", rec.get("name_zh", want_hid)))
		ally["role"] = str(stats.get("role", rec.get("role", "attacker")))
		ally["max_hp"] = max_hp
		ally["hp"] = hp_now
		ally["alive"] = hp_now > 0
		ally["art_cds"] = [0.0, 0.0, 0.0, 0.0]
		ally["art_max_cds"] = [1.0, 1.0, 1.0, 1.0]
		ally["ai_art_cooldown"] = 1.4 + 0.5 * float(si)
		ally["action_lock_timer"] = 0.0
		ally["guard_cd"] = 0.0
		ally["guard_timer"] = 0.0
		ally["parry_timer"] = 0.0
		ally["buffs"] = []
		_init_ally_telemetry_fields(ally)
	if changed and _player_ctrl != null and _player_ctrl.has_method("sync_active_party_visuals"):
		var leader_hid: String = str(_allies[_leader_slot]["hero_id"])
		var comp_ids: Array[String] = ["", ""]
		for a_rec: Dictionary in _allies:
			var cidx: int = int(a_rec["comp_ctrl_idx"])
			if cidx >= 0 and cidx < 2:
				comp_ids[cidx] = str(a_rec["hero_id"])
		_player_ctrl.call("sync_active_party_visuals", leader_hid, comp_ids)


func _step_recent_ally_events(dt: float) -> void:
	for i: int in range(_recent_ally_events.size() - 1, -1, -1):
		var ev: Dictionary = _recent_ally_events[i]
		var rem: float = float(ev.get("remaining_sec", 0.0)) - dt
		if rem <= 0.0:
			_recent_ally_events.remove_at(i)
		else:
			ev["remaining_sec"] = rem


func _step_leash_and_safe_zone(dt: float) -> void:
	if _allies.is_empty() or _leader_slot < 0 or _leader_slot >= _allies.size():
		return

	var leader: Dictionary = _allies[_leader_slot]
	var lpos: Vector3 = leader.get("pos", Vector3.ZERO) as Vector3
	var tgt_e: Dictionary = _get_locked_enemy()
	var epos: Vector3 = (tgt_e["pos"] as Vector3) if not tgt_e.is_empty() else _encounter_anchor

	var dist_anchor: float = Vector2(lpos.x - _encounter_anchor.x, lpos.z - _encounter_anchor.z).length()
	var dist_enemy: float = Vector2(lpos.x - epos.x, lpos.z - epos.z).length()
	_leash_dist_m = dist_anchor
	_leash_enemy_dist_m = dist_enemy

	var crossed_north_safe: bool = (_encounter_anchor.z < R38_SAFE_ZONE_Z) and (lpos.z > R38_SAFE_ZONE_Z)
	var crossed_south_safe: bool = (_encounter_anchor.z > 132.0) and (lpos.z < R38_SOUTH_SAFE_ZONE_Z)
	var crossed_safe_zone: bool = crossed_north_safe or crossed_south_safe
	_leash_in_safe_zone = crossed_safe_zone
	_leash_warning = (dist_anchor >= _leash_radius_m * R38_LEASH_WARN_RATIO) or crossed_safe_zone
	_leash_warn_callout_cd = maxf(0.0, _leash_warn_callout_cd - dt)

	if crossed_safe_zone:
		_safe_zone_timer += dt
		if _safe_zone_timer >= R38_SAFE_ZONE_DISENGAGE_SEC:
			var safe_msg: String = "退回南港码头安全区，海怪已放弃追击" if crossed_south_safe else "退入城镇安全区，敌人已放弃追击"
			_auto_disengage_leash(safe_msg)
			return
	else:
		_safe_zone_timer = maxf(0.0, _safe_zone_timer - dt * 2.0)

	if dist_anchor >= _leash_radius_m:
		_leash_out_timer += dt
		if _leash_out_timer >= R38_LEASH_DISENGAGE_SEC:
			_auto_disengage_leash("超出警戒范围，已脱离战斗")
			return
	else:
		_leash_out_timer = maxf(0.0, _leash_out_timer - dt * 2.0)


# ============================================================================
# Player Commands & Combat Exits
# ============================================================================

func trigger_art(slot_idx: int) -> Dictionary:
	if not _in_combat or _chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	_sync_squad_roster_with_rpg_state()
	if slot_idx < 0 or slot_idx > 4:
		return {"ok": false, "reason": "bad_slot"}

	var leader: Dictionary = _allies[_leader_slot]
	if not bool(leader["alive"]):
		return {"ok": false, "reason": "leader_down"}

	var gcd_rem: float = float(leader.get("action_lock_timer", 0.0))
	if _combat_time_sec > 0.08 and gcd_rem > 0.0:
		return {"ok": false, "reason": "action_gcd", "cd_remaining": gcd_rem}

	var hid: String = str(leader["hero_id"])
	var arts_state: Dictionary = _rpg_state.get_hero_arts_state(hid)
	var art_id: String = ""
	if slot_idx == 4:
		if float(leader["talent_charge"]) < 99.9:
			return {"ok": false, "reason": "talent_not_charged"}
		art_id = str(arts_state.get("talent_art", ""))
	else:
		var active_slots: Array = arts_state.get("active_slots", []) as Array
		if slot_idx >= active_slots.size():
			return {"ok": false, "reason": "empty_slot"}
		art_id = str(active_slots[slot_idx])
		var cds: Array = leader["art_cds"] as Array
		if float(cds[slot_idx]) > 0.0:
			return {"ok": false, "reason": "cooldown"}

	if art_id.is_empty():
		return {"ok": false, "reason": "empty_art"}

	return _actions.execute_art_for_ally(leader, slot_idx, art_id, false, 1.0)


func trigger_dodge() -> Dictionary:
	return _actions.trigger_dodge()


func trigger_guard() -> Dictionary:
	return _actions.trigger_guard()


func trigger_assist_or_revive(ally_slot: int) -> Dictionary:
	return _actions.trigger_assist_or_revive(ally_slot)


func trigger_concert_chain_attack() -> Dictionary:
	return _actions.trigger_concert_chain_attack()


func select_chain_attack_art(art_slot_idx: int) -> Dictionary:
	return _actions.select_chain_attack_art(art_slot_idx)


func use_combat_quick_item(quick_slot: int) -> Dictionary:
	return _actions.use_combat_quick_item(quick_slot)


func switch_leader_slot(slot_idx: int) -> bool:
	if not _in_combat or _chain_attack_active:
		return false
	_sync_squad_roster_with_rpg_state()
	if slot_idx < 0 or slot_idx >= _allies.size():
		return false
	if not bool(_allies[slot_idx]["alive"]):
		return false
	if slot_idx == _leader_slot:
		return true

	var prev_slot: int = _leader_slot
	_allies[prev_slot]["ai_art_cooldown"] = maxf(float(_allies[prev_slot]["ai_art_cooldown"]), 1.4)
	var new_leader_id: String = str(_allies[slot_idx]["hero_id"])
	var swapped_comp_idx: int = int(_allies[slot_idx]["comp_ctrl_idx"])

	_allies[prev_slot]["comp_ctrl_idx"] = swapped_comp_idx
	_allies[slot_idx]["comp_ctrl_idx"] = -1
	_leader_slot = slot_idx
	_dodge_timer = 0.0
	_dodge_vel = Vector3.ZERO
	if _rpg_state != null:
		_rpg_state.set_leader(new_leader_id)

	var new_comp_ids: Array[String] = ["", ""]
	for a_rec: Dictionary in _allies:
		var cidx: int = int(a_rec["comp_ctrl_idx"])
		if cidx >= 0 and cidx < 2:
			new_comp_ids[cidx] = str(a_rec["hero_id"])

	if _player_ctrl != null:
		if _player_ctrl.has_method("set_combat_movement_override"):
			_player_ctrl.call("set_combat_movement_override", false, Vector3.ZERO)
		if _player_ctrl.has_method("swap_live_leader_with_companion_slot") and swapped_comp_idx >= 0:
			_player_ctrl.call("swap_live_leader_with_companion_slot", swapped_comp_idx, new_leader_id, new_comp_ids)
		elif _player_ctrl.has_method("sync_active_party_visuals"):
			_player_ctrl.call("sync_active_party_visuals", new_leader_id, new_comp_ids)

	_emit_callout((_allies[_leader_slot]["pos"] as Vector3) + Vector3(0.0, 1.5, 0.0), "切换主控: %s" % str(_allies[_leader_slot]["name_zh"]), "cancel", "#8CE0FF")
	_play_audio_event("ui_click", 0.04, -1.5)
	return true


func cycle_target() -> void:
	if not _in_combat or _enemies.is_empty():
		return
	var n: int = _enemies.size()
	for offset: int in range(1, n + 1):
		var cand: int = (_locked_target_idx + offset) % n
		if bool(_enemies[cand]["alive"]):
			_locked_target_idx = cand
			return


func attempt_escape() -> Dictionary:
	return _auto_disengage_leash("已成功脱离战斗")


func _get_post_combat_revive_pct() -> float:
	var cfg: Dictionary = _get_combat_cfg()
	return clampf(float(cfg.get("post_combat_revive_hp_pct", R40_POST_COMBAT_REVIVE_PCT)), 0.05, 1.0)


func _revive_downed_allies_on_exit(force_all_min_pct: bool = false) -> int:
	var min_pct: float = _get_post_combat_revive_pct()
	var revived: int = 0
	for a_rec: Dictionary in _allies:
		var hid: String = str(a_rec.get("hero_id", ""))
		var cur_hp: int = int(a_rec.get("hp", 0))
		var max_hp: int = maxi(1, int(a_rec.get("max_hp", 100)))
		var min_hp: int = clampi(int(ceil(float(max_hp) * min_pct)), 1, max_hp)
		var is_down: bool = (cur_hp <= 0) or (not bool(a_rec.get("alive", false)))
		if is_down or (force_all_min_pct and cur_hp < min_hp):
			a_rec["hp"] = min_hp
			a_rec["alive"] = true
			if _rpg_state != null and not hid.is_empty():
				_rpg_state.set_hero_hp(hid, 0 if is_down else min_hp)
			revived += 1

	if _rpg_state != null:
		if _rpg_state.has_method("ensure_post_combat_revive"):
			var st_rev: int = int(_rpg_state.call("ensure_post_combat_revive", min_pct))
			revived = maxi(revived, st_rev)
		else:
			for a_rec: Dictionary in _allies:
				var hid: String = str(a_rec.get("hero_id", ""))
				if not hid.is_empty():
					var max_hp: int = maxi(1, int(a_rec.get("max_hp", 100)))
					var min_hp: int = clampi(int(ceil(float(max_hp) * min_pct)), 1, max_hp)
					if int(a_rec.get("hp", 0)) >= min_hp:
						_rpg_state.set_hero_hp(hid, int(a_rec.get("hp", min_hp)))

	_revive_exit_count += revived
	return revived


func _auto_disengage_leash(reason_zh: String) -> Dictionary:
	if not _in_combat or _ending_guard:
		return {"ok": false, "reason": "not_in_combat"}
	_ending_guard = true

	_revive_downed_allies_on_exit(false)
	_last_outcome = "escape"
	_last_defeated_species.clear()

	var leader_pos: Vector3 = _encounter_anchor
	if _leader_slot >= 0 and _leader_slot < _allies.size():
		leader_pos = _allies[_leader_slot].get("pos", _encounter_anchor) as Vector3

	var src_id: String = _source_monster_id
	var engaged_ids: Array[String] = []
	if not src_id.is_empty():
		engaged_ids.append(src_id)
	for e_rec: Dictionary in _enemies:
		var wmid: String = str(e_rec.get("world_monster_id", ""))
		if not wmid.is_empty() and not (wmid in engaged_ids):
			engaged_ids.append(wmid)

	if _monster_mgr != null and is_instance_valid(_monster_mgr):
		if _monster_mgr.has_method("reset_monster_after_escape"):
			if engaged_ids.is_empty():
				_monster_mgr.call("reset_monster_after_escape", "")
			else:
				for eid: String in engaged_ids:
					_monster_mgr.call("reset_monster_after_escape", eid)
		elif _monster_mgr.has_method("clear_combat_engaged_monsters"):
			_monster_mgr.call("clear_combat_engaged_monsters")

	_play_audio_event("escape", 0.03, 0.0)
	_emit_callout(leader_pos + Vector3(0.0, 1.85, 0.0), reason_zh, "cancel", "#9BE8FF")
	_teardown_combat()
	_set_bgm_state_safe("town" if (leader_pos.z > R38_SAFE_ZONE_Z and leader_pos.z < 132.0) else "field")

	combat_ended.emit({
		"outcome": "escape",
		"reason": reason_zh,
		"source_monster_id": src_id,
		"rewards": {},
		"level_ups": [],
	})
	return {"ok": true, "outcome": "escape", "reason": reason_zh}


func _finish_victory() -> void:
	if _ending_guard:
		return
	_ending_guard = true

	var prev_levels: Dictionary = {}
	if _rpg_state != null:
		for a_rec: Dictionary in _allies:
			var hid: String = str(a_rec.get("hero_id", ""))
			if not hid.is_empty():
				var hrec: Dictionary = _rpg_state.get_hero_record(hid)
				prev_levels[hid] = int(hrec.get("level", 1))

	var exp_sum: int = 0
	var bonus_exp_sum: int = 0
	var wp_sum: int = 0
	var sp_sum: int = 0
	var gold_sum: int = 0
	var loot_map: Dictionary = {}
	var equip_ids: Array[String] = []
	var defeated_species: Array[String] = []

	for e_rec: Dictionary in _enemies:
		var sp_id: String = str(e_rec.get("species_id", ""))
		if not sp_id.is_empty():
			defeated_species.append(sp_id)
		var edef: Dictionary = _get_enemy_def(sp_id)
		exp_sum += maxi(1, int(edef.get("exp_reward", 36)))
		bonus_exp_sum += maxi(0, int(edef.get("bonus_exp_reward", 18)))
		wp_sum += maxi(1, int(edef.get("wp_reward", 16)))
		sp_sum += maxi(1, int(edef.get("sp_reward", 12)))
		gold_sum += maxi(1, int(edef.get("gold_reward", 24)))

		var lt_v: Variant = edef.get("loot_table", [])
		if lt_v is Array:
			for drop_v: Variant in (lt_v as Array):
				if drop_v is Dictionary:
					var dd: Dictionary = drop_v as Dictionary
					if _rng.randf() <= float(dd.get("chance", 0.0)):
						var iid: String = str(dd.get("item_id", ""))
						if not iid.is_empty():
							var q_min: int = maxi(1, int(dd.get("min_qty", 1)))
							var q_max: int = maxi(q_min, int(dd.get("max_qty", q_min)))
							var qty: int = _rng.randi_range(q_min, q_max)
							loot_map[iid] = int(loot_map.get(iid, 0)) + qty

		var eq_v: Variant = edef.get("equip_drops", [])
		if eq_v is Array:
			for edrop_v: Variant in (eq_v as Array):
				if edrop_v is Dictionary:
					var edd: Dictionary = edrop_v as Dictionary
					if _rng.randf() <= float(edd.get("chance", 0.0)):
						var eq_id: String = str(edd.get("eq_id", ""))
						if not eq_id.is_empty():
							equip_ids.append(eq_id)

	var loot_items: Array[Dictionary] = []
	for k_v: Variant in loot_map.keys():
		loot_items.append({"item_id": str(k_v), "qty": int(loot_map[k_v])})

	_revive_downed_allies_on_exit(false)

	var reward_res: Dictionary = {}
	if _rpg_state != null:
		reward_res = _rpg_state.add_battle_rewards(exp_sum, bonus_exp_sum, wp_sum, sp_sum, gold_sum, loot_items, equip_ids)

	if _monster_mgr != null and _monster_mgr.has_method("mark_monster_defeated"):
		var resp_sec: float = float(_get_combat_cfg().get("respawn_sec", 120.0))
		for e_def: Dictionary in _enemies:
			var wmid: String = str(e_def.get("world_monster_id", ""))
			if wmid.is_empty() and int(e_def.get("idx", 0)) == 0 and not _source_monster_id.is_empty():
				if _monster_mgr.has_method("has_monster") and bool(_monster_mgr.call("has_monster", _source_monster_id)):
					wmid = _source_monster_id
			if not wmid.is_empty() and not bool(e_def.get("defeated_notified", false)):
				e_def["defeated_notified"] = true
				_monster_mgr.call("mark_monster_defeated", wmid, resp_sec)

	_teardown_combat()
	_set_bgm_state_safe("victory")

	if _rpg_state != null:
		var any_lv_up: bool = false
		for hid_k: Variant in prev_levels.keys():
			var hid_s: String = str(hid_k)
			var hrec_after: Dictionary = _rpg_state.get_hero_record(hid_s)
			if int(hrec_after.get("level", 1)) > int(prev_levels[hid_s]):
				any_lv_up = true
				break
		if any_lv_up:
			_play_audio_event("level_up", 0.02, 0.5)

	_last_outcome = "victory"
	_last_defeated_species = defeated_species.duplicate()
	var guest_snap: Dictionary = get_guest_ally_telemetry()

	combat_ended.emit({
		"outcome": "victory",
		"source_monster_id": _source_monster_id,
		"defeated_species": defeated_species,
		"exp": exp_sum,
		"bonus_exp": bonus_exp_sum,
		"wp": wp_sum,
		"sp": sp_sum,
		"gold": gold_sum,
		"loot_items": loot_items,
		"equip_ids": equip_ids,
		"rewards": reward_res,
		"level_ups": reward_res.get("level_ups", []),
		"guest_ally": guest_snap,
		"kai_assist_shots_fired": int(guest_snap.get("kai_assist_shots_fired", 0)),
	})


func _finish_defeat() -> void:
	if _ending_guard:
		return
	_ending_guard = true
	_revive_downed_allies_on_exit(true)
	_teardown_combat()
	_set_bgm_state_safe("field")
	_last_outcome = "defeat"
	_last_defeated_species.clear()
	var guest_snap: Dictionary = get_guest_ally_telemetry()
	combat_ended.emit({
		"outcome": "defeat",
		"source_monster_id": _source_monster_id,
		"defeated_species": [],
		"rewards": {},
		"level_ups": [],
		"guest_ally": guest_snap,
		"kai_assist_shots_fired": int(guest_snap.get("kai_assist_shots_fired", 0)),
	})


func _set_hero_silhouettes_suppressed(suppressed: bool) -> void:
	if _player_ctrl != null and is_instance_valid(_player_ctrl):
		var aa: Variant = _player_ctrl.get("aren_actor")
		if aa is Object and is_instance_valid(aa as Object) and (aa as Object).has_method("set_silhouette_suppressed"):
			(aa as Object).call("set_silhouette_suppressed", suppressed)
		var comps_v: Variant = _player_ctrl.get("companions")
		if comps_v is Array:
			for c_v: Variant in (comps_v as Array):
				if c_v is Dictionary:
					var ca: Variant = (c_v as Dictionary).get("actor", null)
					if ca is Object and is_instance_valid(ca as Object) and (ca as Object).has_method("set_silhouette_suppressed"):
						(ca as Object).call("set_silhouette_suppressed", suppressed)
	for ally: Dictionary in _allies:
		var act: BattleSpriteActor = _enemies_helper.get_ally_actor(ally)
		if act != null and is_instance_valid(act) and act.has_method("set_silhouette_suppressed"):
			act.set_silhouette_suppressed(suppressed)


func _teardown_combat() -> void:
	for e_rec: Dictionary in _enemies:
		_enemies_helper.set_enemy_charge_aura(e_rec, false)
	_actions.end_cinema_state()
	_impact_flash = 0.0
	_override_dmg_callout_pos = false
	_dmg_callout_promote_chain = false
	_leash_out_timer = 0.0
	_safe_zone_timer = 0.0
	_leash_dist_m = 0.0
	_leash_enemy_dist_m = 0.0
	_leash_warning = false
	_leash_in_safe_zone = false
	_leash_warn_callout_cd = 0.0
	_recent_ally_events.clear()
	_in_auto_attack_context = false
	_art_exec_non_leader = false
	_callout_dmg_ctx_active = false
	_in_combat = false
	_chain_attack_active = false
	_slowmo_active = false
	_slowmo_remaining_real = 0.0
	Engine.time_scale = 1.0
	_set_hero_silhouettes_suppressed(false)

	if _player_ctrl != null and is_instance_valid(_player_ctrl):
		if _player_ctrl.has_method("set_combat_movement_override"):
			_player_ctrl.call("set_combat_movement_override", false, Vector3.ZERO)
		if _player_ctrl.has_method("set_combat_companion_override"):
			_player_ctrl.call("set_combat_companion_override", false)
		if _player_ctrl.has_method("set_input_locked"):
			_player_ctrl.call("set_input_locked", false)
		if _player_ctrl.has_method("exit_combat_camera"):
			_player_ctrl.call("exit_combat_camera", false)

	if _vfx != null:
		_vfx.clear_all()
	if _monster_mgr != null and _monster_mgr.has_method("clear_combat_engaged_monsters"):
		_monster_mgr.call("clear_combat_engaged_monsters")
	_free_guest_ally_actor()
	_guest_ally_active = false
	_guest_ally_requested = false
	_guest_ally_requested_id = ""
	_guest_ally_firing_timer = 0.0
	_guest_ally_last_shot_time_sec = -1.0
	_sync_guest_telemetry_snapshot()
	_free_combat_actors_root()


# ============================================================================
# Shared Queries, Callouts, Hit-Stop & Diagnostics
# ============================================================================

func _start_hit_stop(duration_real_sec: float, scale_val: float) -> void:
	var prev_active: bool = _slowmo_active
	var prev_scale: float = Engine.time_scale
	_slowmo_id += 1
	_slowmo_active = true
	_slowmo_remaining_real = maxf(_slowmo_remaining_real, duration_real_sec)
	var target_scale: float = clampf(scale_val, 0.05, 1.0)
	if prev_active and prev_scale < target_scale:
		Engine.time_scale = clampf(prev_scale, 0.05, 1.0)
	else:
		Engine.time_scale = target_scale


func _trigger_ally_speech_bounce(ally: Dictionary) -> void:
	var actor: BattleSpriteActor = _enemies_helper.get_ally_actor(ally)
	if actor != null:
		actor.trigger_speech_bounce()


func _compute_positional_sector(attacker_pos: Vector3, enemy: Dictionary) -> String:
	var epos: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var efwd: Vector3 = enemy.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3
	var to_att: Vector3 = attacker_pos - epos
	to_att.y = 0.0
	if to_att.length_squared() < 0.0001:
		return "front"
	var dir: Vector3 = to_att.normalized()
	var fwd_xz: Vector3 = Vector3(efwd.x, 0.0, efwd.z).normalized()
	if fwd_xz.length_squared() < 0.0001:
		fwd_xz = Vector3(0.0, 0.0, 1.0)
	var d: float = dir.dot(fwd_xz)
	if d >= 0.5:
		return "front"
	if d <= -0.5:
		return "rear"
	return "flank"


func _add_concert_gauge(ally: Dictionary, base_amount: float) -> void:
	if base_amount <= 0.0:
		return
	var stats: Dictionary = _rpg_state.get_hero_stats(str(ally["hero_id"]))
	var fx: Dictionary = _extract_combat_effects(stats)
	var mult: float = 1.0 + _effect_val(fx, ["concert_gain_mult", "concert_mult"], 0.0)
	_concert_gauge = clampf(_concert_gauge + base_amount * mult, 0.0, CONCERT_MAX)


func _ensure_valid_locked_target() -> void:
	if _enemies.is_empty():
		_locked_target_idx = -1
		return
	if _locked_target_idx >= 0 and _locked_target_idx < _enemies.size() and bool(_enemies[_locked_target_idx]["alive"]):
		return
	for i: int in range(_enemies.size()):
		if bool(_enemies[i]["alive"]):
			_locked_target_idx = i
			return
	_locked_target_idx = -1


func _get_locked_enemy() -> Dictionary:
	if _locked_target_idx < 0 or _locked_target_idx >= _enemies.size():
		return {}
	var e: Dictionary = _enemies[_locked_target_idx]
	if bool(e["alive"]):
		return e
	return {}


func _all_enemies_dead() -> bool:
	for e: Dictionary in _enemies:
		if bool(e["alive"]):
			return false
	return true


func _all_allies_dead() -> bool:
	for a: Dictionary in _allies:
		if bool(a["alive"]):
			return false
	return true


func _emit_callout(world_pos: Vector3, text: String, kind: String, color_hex: String, elem: String = "", skill_kind: String = "") -> void:
	var out_pos: Vector3 = world_pos
	var out_text: String = text
	var out_kind: String = kind
	var out_col: String = color_hex

	if out_text.begins_with("嘲讽护盾!"):
		out_text = out_text.replace("嘲讽护盾! ", "嘲讽护盾 · ").replace("嘲讽护盾!", "嘲讽护盾 · ")

	if kind == "skill" and not out_text.begins_with("⚠") and not _art_exec_ally_name.is_empty():
		out_kind = "ally_skill"
		out_text = "%s ▶ %s" % [_art_exec_ally_name, out_text]
		out_pos = world_pos + Vector3(0.0, 0.22 if _art_exec_non_leader else 0.36, 0.0)
	elif _callout_dmg_ctx_active and (kind == "damage" or kind == "crit"):
		if _callout_is_weakness and out_text.find("弱点") < 0:
			out_text = "弱点 %s" % out_text
			if out_kind == "damage":
				out_col = "#FFE67A"
		elif _callout_is_art and _callout_sector == "rear" and out_text.find("背击") < 0:
			out_text = "背击 %s" % out_text
		elif _callout_is_art and _callout_sector == "flank" and out_text.find("侧击") < 0:
			out_text = "侧击 %s" % out_text

	if _override_dmg_callout_pos and (out_kind == "damage" or out_kind == "crit"):
		out_pos = _dmg_callout_pos_override
		if _dmg_callout_promote_chain:
			out_kind = "chain"

	combat_callout.emit({
		"world_pos": out_pos,
		"text": out_text,
		"kind": out_kind,
		"color_hex": out_col,
		"element": elem,
		"skill_kind": skill_kind,
	})


func _element_color(elem: String) -> Color:
	match elem:
		"wind":
			return Color(0.32, 0.96, 0.78)
		"flame":
			return Color(1.0, 0.48, 0.20)
		"holy":
			return Color(1.0, 0.94, 0.56)
		"earth":
			return Color(0.90, 0.72, 0.30)
		_:
			return Color(1.0, 0.96, 0.84)


func _element_hex(elem: String) -> String:
	match elem:
		"wind":
			return "#64F5C8"
		"flame":
			return "#FF8B42"
		"holy":
			return "#FFE97A"
		"earth":
			return "#E8C054"
		_:
			return "#F2F7FF"


func get_ally_min_separation_m() -> float:
	var min_d: float = 999.0
	var count: int = 0
	for i: int in range(_allies.size()):
		if not bool(_allies[i].get("alive", false)):
			continue
		count += 1
		var pi: Vector3 = _allies[i]["pos"] as Vector3
		for j: int in range(i + 1, _allies.size()):
			if not bool(_allies[j].get("alive", false)):
				continue
			var pj: Vector3 = _allies[j]["pos"] as Vector3
			var d: float = Vector2(pi.x - pj.x, pi.z - pj.z).length()
			min_d = minf(min_d, d)
	return min_d if count >= 2 else 0.0


func get_leader_positional_sector() -> String:
	if not _in_combat or _leader_slot < 0 or _leader_slot >= _allies.size():
		return "front"
	var tgt_e: Dictionary = _get_locked_enemy()
	if tgt_e.is_empty():
		return "front"
	return _compute_positional_sector(_allies[_leader_slot]["pos"] as Vector3, tgt_e)


func set_leader_world_pos(pos: Vector3) -> void:
	if not _in_combat or _leader_slot < 0 or _leader_slot >= _allies.size():
		return
	_allies[_leader_slot]["pos"] = pos
	if _is_live_3d():
		var pb: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
		_set_n3d_pos(pb, pos)
		pb.reset_physics_interpolation()


func get_atmosphere_targets() -> Dictionary:
	return {
		"combat_t": 1.0 if _in_combat else 0.0,
		"cinema_t": 1.0 if _chain_attack_active else 0.0,
		"focus_world_pos": _cinema_focus_world_pos,
		"impact_flash": _impact_flash,
	}


func get_combat_hud_snapshot() -> Dictionary:
	if not _in_combat:
		return {
			"in_combat": false,
			"chain_attack_active": false,
			"chain_attack": {"active": false},
			"audio_muted": is_audio_muted(),
		}
	_sync_squad_roster_with_rpg_state()

	var leader: Dictionary = _allies[_leader_slot]
	var tgt_e: Dictionary = _get_locked_enemy()
	var leader_sector: String = _compute_positional_sector(leader["pos"] as Vector3, tgt_e) if not tgt_e.is_empty() else "front"
	var wc_rem: float = float(leader["wind_cancel_timer"])

	var target_snap: Dictionary = {}
	var aggro_holder_id_top: String = ""
	if not tgt_e.is_empty():
		var ag_slot: int = int(tgt_e.get("aggro_target_slot", -1))
		var ag_name: String = str(_allies[ag_slot]["name_zh"]) if (ag_slot >= 0 and ag_slot < _allies.size()) else ""
		aggro_holder_id_top = str(_allies[ag_slot]["hero_id"]) if (ag_slot >= 0 and ag_slot < _allies.size()) else ""
		var t_active: bool = bool(tgt_e.get("telegraph_active", false))
		var t_prog: float = (float(tgt_e["telegraph_elapsed"]) / maxf(0.1, float(tgt_e["telegraph_cast_sec"]))) if t_active else 0.0
		var nw_active: bool = bool(tgt_e.get("normal_windup_active", false))
		var nw_prog: float = (float(tgt_e.get("normal_windup_elapsed", 0.0)) / maxf(0.1, float(tgt_e.get("normal_windup_duration", NORMAL_WINDUP_SEC)))) if nw_active else 0.0
		var v_timer: float = float(tgt_e.get("vuln_timer", 0.0))
		target_snap = {
			"idx": int(tgt_e["idx"]),
			"world_monster_id": str(tgt_e.get("world_monster_id", "")),
			"species_id": str(tgt_e["species_id"]),
			"name_zh": str(tgt_e["name_zh"]),
			"title_zh": str(tgt_e["title_zh"]),
			"level": int(tgt_e["level"]),
			"is_unique": bool(tgt_e["is_unique"]),
			"weakness_zh": str(tgt_e.get("weakness_zh", "风系弱点")),
			"weakness_elem": str(tgt_e.get("weakness_elem", "wind")),
			"hp": int(tgt_e["hp"]),
			"max_hp": int(tgt_e["max_hp"]),
			"hp_ratio": clampf(float(tgt_e["hp"]) / float(maxi(1, int(tgt_e["max_hp"]))), 0.0, 1.0),
			"combo_stage": str(tgt_e["combo_stage"]),
			"combo_timer": float(tgt_e["combo_timer"]),
			"combo_max_timer": float(tgt_e["combo_max_timer"]),
			"element_prime": str(tgt_e["element_prime"]),
			"element_prime_timer": float(tgt_e["element_prime_timer"]),
			"aggro_target_slot": ag_slot,
			"aggro_holder_id": aggro_holder_id_top,
			"aggro_holder_name_zh": ag_name,
			"telegraph_active": t_active,
			"telegraph_name_zh": str(tgt_e["telegraph_name_zh"]),
			"telegraph_progress": clampf(t_prog, 0.0, 1.0),
			"telegraph_radius": float(tgt_e["telegraph_radius"]),
			"telegraph_interruptible": true,
			"guard_stance_active": bool(tgt_e.get("guard_stance_active", false)),
			"guard_stance_timer": float(tgt_e.get("guard_stance_timer", 0.0)),
			"vuln_active": v_timer > 0.0,
			"vuln_timer": v_timer,
			"normal_windup_active": nw_active,
			"normal_windup_progress": clampf(nw_prog, 0.0, 1.0),
			"pos": tgt_e["pos"] as Vector3,
			"world_pos": tgt_e["pos"] as Vector3,
			"visual_height": _get_enemy_visual_h(tgt_e),
			"forward": tgt_e["forward"] as Vector3,
		}

	var enemies_arr: Array[Dictionary] = []
	for e_rec: Dictionary in _enemies:
		enemies_arr.append({
			"idx": int(e_rec["idx"]),
			"world_monster_id": str(e_rec.get("world_monster_id", "")),
			"species_id": str(e_rec["species_id"]),
			"name_zh": str(e_rec["name_zh"]),
			"title_zh": str(e_rec["title_zh"]),
			"is_unique": bool(e_rec["is_unique"]),
			"weakness_zh": str(e_rec.get("weakness_zh", "风系弱点")),
			"weakness_elem": str(e_rec.get("weakness_elem", "wind")),
			"level": int(e_rec["level"]),
			"hp": int(e_rec["hp"]),
			"max_hp": int(e_rec["max_hp"]),
			"alive": bool(e_rec["alive"]),
			"combo_stage": str(e_rec["combo_stage"]),
			"element_prime": str(e_rec["element_prime"]),
			"pos": e_rec["pos"] as Vector3,
			"world_pos": e_rec["pos"] as Vector3,
		})

	var max_aggro: float = 1.0
	for a_rec: Dictionary in _allies:
		if bool(a_rec.get("alive", false)):
			max_aggro = maxf(max_aggro, float(a_rec.get("aggro", 0.0)))

	var locked_aggro_slot: int = int(tgt_e.get("aggro_target_slot", -1)) if not tgt_e.is_empty() else -1
	var party_arr: Array[Dictionary] = []
	for a_rec: Dictionary in _allies:
		var s_idx: int = int(a_rec["slot"])
		var cds_copy: Array[float] = []
		for c_v: Variant in (a_rec["art_cds"] as Array):
			cds_copy.append(float(c_v))
		var alive_a: bool = bool(a_rec["alive"])
		var ag_ratio: float = clampf(float(a_rec.get("aggro", 0.0)) / max_aggro, 0.0, 1.0) if alive_a else 0.0
		var last_t: float = float(a_rec.get("last_art_timer", 0.0))
		var last_elem: String = str(a_rec.get("last_art_elem", "phys"))
		party_arr.append({
			"slot": s_idx,
			"hero_id": str(a_rec["hero_id"]),
			"name_zh": str(a_rec["name_zh"]),
			"role": str(a_rec["role"]),
			"hp": int(a_rec["hp"]),
			"max_hp": int(a_rec["max_hp"]),
			"hp_ratio": clampf(float(a_rec["hp"]) / float(maxi(1, int(a_rec["max_hp"]))), 0.0, 1.0),
			"alive": alive_a,
			"is_leader": s_idx == _leader_slot,
			"has_aggro": s_idx == locked_aggro_slot,
			"aggro": float(a_rec["aggro"]),
			"aggro_ratio": snappedf(ag_ratio, 0.01),
			"aggro_decaying": bool(a_rec.get("aggro_decaying", false)),
			"taunt_lock_timer": snappedf(float(a_rec.get("taunt_lock_timer", 0.0)), 0.05),
			"art_cds": cds_copy,
			"talent_charge": float(a_rec["talent_charge"]),
			"pos": a_rec["pos"] as Vector3,
			"world_pos": a_rec["pos"] as Vector3,
			"last_art": {
				"active": last_t > 0.0,
				"art_id": str(a_rec.get("last_art_id", "")),
				"name_zh": str(a_rec.get("last_art_name_zh", "")),
				"effect_zh": str(a_rec.get("last_art_effect_zh", "")),
				"kind": str(a_rec.get("last_art_kind", "")),
				"element": last_elem,
				"color_hex": _element_hex(last_elem),
				"timer": snappedf(last_t, 0.05),
				"max_timer": snappedf(float(a_rec.get("last_art_max", R38_ALLY_LAST_ART_SEC)), 0.05),
			},
			"tactical_readiness": _actions.build_ally_tactical_readiness(a_rec),
			"active_buffs": _actions.build_ally_active_buffs(a_rec),
		})

	var l_hid: String = str(leader["hero_id"])
	var l_arts_state: Dictionary = _rpg_state.get_hero_arts_state(l_hid)
	var active_slots: Array = l_arts_state.get("active_slots", []) as Array
	var l_cds: Array = leader["art_cds"] as Array
	var l_max_cds: Array = leader["art_max_cds"] as Array
	var leader_arts_arr: Array[Dictionary] = []

	for idx: int in range(4):
		var aid: String = str(active_slots[idx]) if idx < active_slots.size() else ""
		var adef: Dictionary = _rpg_state.get_art_effective_data(l_hid, aid) if not aid.is_empty() else {}
		var cd_r: float = float(l_cds[idx]) if idx < l_cds.size() else 0.0
		var cd_m: float = float(l_max_cds[idx]) if idx < l_max_cds.size() else 1.0
		var pos_req: String = str(adef.get("positional", "any"))
		var is_ready: bool = (not aid.is_empty()) and cd_r <= 0.0 and bool(leader["alive"])
		var la_item: Dictionary = {
			"slot_idx": idx,
			"art_id": aid,
			"name_zh": str(adef.get("name_zh", "")),
			"is_talent": false,
			"element": str(adef.get("element", "phys")),
			"kind": str(adef.get("kind", "attack")),
			"positional": pos_req,
			"positional_match": (pos_req != "any" and pos_req == leader_sector),
			"combo_apply": str(adef.get("combo_apply", "")),
			"cd_remaining": cd_r,
			"cd_max": cd_m,
			"ready": is_ready,
			"wind_cancel_lit": wc_rem > 0.0 and cd_r <= 0.0,
			"desc_zh": str(adef.get("desc_zh", "")),
		}
		var syn_tag: String = _actions.evaluate_leader_art_synergy(la_item, tgt_e)
		la_item["synergy_recommended"] = is_ready and (not syn_tag.is_empty())
		la_item["synergy_tag"] = syn_tag if (is_ready and not syn_tag.is_empty()) else ""
		leader_arts_arr.append(la_item)

	var t_aid: String = str(l_arts_state.get("talent_art", ""))
	var t_def: Dictionary = _rpg_state.get_art_effective_data(l_hid, t_aid) if not t_aid.is_empty() else {}
	var t_pos_req: String = str(t_def.get("positional", "any"))
	var t_ready: bool = float(leader["talent_charge"]) >= 99.9 and bool(leader["alive"])
	var t_item: Dictionary = {
		"slot_idx": 4,
		"art_id": t_aid,
		"name_zh": str(t_def.get("name_zh", "")),
		"is_talent": true,
		"element": str(t_def.get("element", "wind")),
		"kind": str(t_def.get("kind", "attack")),
		"positional": t_pos_req,
		"positional_match": (t_pos_req != "any" and t_pos_req == leader_sector),
		"combo_apply": str(t_def.get("combo_apply", "")),
		"cd_remaining": maxf(0.0, 100.0 - float(leader["talent_charge"])),
		"cd_max": 100.0,
		"ready": t_ready,
		"wind_cancel_lit": wc_rem > 0.0 and float(leader["talent_charge"]) >= 99.9,
		"desc_zh": str(t_def.get("desc_zh", "")),
	}
	var t_syn_tag: String = _actions.evaluate_leader_art_synergy(t_item, tgt_e)
	t_item["synergy_recommended"] = t_ready and (not t_syn_tag.is_empty())
	t_item["synergy_tag"] = t_syn_tag if (t_ready and not t_syn_tag.is_empty()) else ""
	leader_arts_arr.append(t_item)

	var q_snaps: Array[Dictionary] = []
	var q_ids: Array[String] = _rpg_state.get_quick_items()
	for qi: int in range(q_ids.size()):
		var qid: String = q_ids[qi]
		var idef: Dictionary = _get_item_def(qid) if not qid.is_empty() else {}
		var cnt: int = _rpg_state.get_item_count(qid) if not qid.is_empty() else 0
		q_snaps.append({
			"slot_idx": qi,
			"item_id": qid,
			"name_zh": str(idef.get("name_zh", qid)),
			"count": cnt,
			"category": str(idef.get("category", "")),
			"usable_now": (not qid.is_empty()) and cnt > 0 and bool(idef.get("usable_in_combat", true)),
		})

	var leash_prog: float = 0.0
	var leash_status_zh: String = ""
	if _leash_in_safe_zone:
		leash_prog = clampf(_safe_zone_timer / R38_SAFE_ZONE_DISENGAGE_SEC, 0.0, 1.0)
		leash_status_zh = "城镇安全区 · 即将脱战"
	elif _leash_dist_m >= _leash_radius_m:
		leash_prog = clampf(_leash_out_timer / R38_LEASH_DISENGAGE_SEC, 0.0, 1.0)
		leash_status_zh = "超出警戒范围 · 脱离战斗中"
	elif _leash_warning:
		leash_status_zh = "接近警戒边界 · 继续远离将脱战"

	var recent_copy: Array[Dictionary] = []
	for ev: Dictionary in _recent_ally_events:
		recent_copy.append(ev.duplicate())

	var cfg_snap: Dictionary = _get_combat_cfg()
	var g_cd_val: float = float(leader.get("guard_cd", 0.0))
	var g_max_cd_val: float = float(cfg_snap.get("guard_cd_sec", GUARD_CD_SEC))
	return {
		"in_combat": true,
		"audio_muted": is_audio_muted(),
		"source_monster_id": _source_monster_id,
		"combat_time_sec": _combat_time_sec,
		"leader_slot": _leader_slot,
		"leader_id": l_hid,
		"leader_sector": leader_sector,
		"player_sector": leader_sector,
		"aggro_holder_id": aggro_holder_id_top,
		"wind_cancel_active": wc_rem > 0.0,
		"wind_cancel_ready": wc_rem > 0.0,
		"wind_cancel_remaining": wc_rem,
		"dodge_cd": _dodge_cd,
		"dodge_max_cd": DODGE_CD_SEC,
		"dodge_ready": _dodge_cd <= 0.0 and bool(leader["alive"]),
		"guard_cd": g_cd_val,
		"guard_max_cd": g_max_cd_val,
		"guard_ready": g_cd_val <= 0.0 and bool(leader["alive"]),
		"guard_active": float(leader.get("guard_timer", 0.0)) > 0.0,
		"action_gcd": float(leader.get("action_lock_timer", 0.0)),
		"concert_gauge": _concert_gauge,
		"concert_bars": int(floor(_concert_gauge / CONCERT_BAR_COST)),
		"chain_attack_active": _chain_attack_active,
		"chain_attack": _actions.build_chain_state(),
		"target": target_snap,
		"enemies": enemies_arr,
		"party": party_arr,
		"leader_arts": leader_arts_arr,
		"resonance": {
			"last_burst_zh": _resonance_last_burst_zh,
			"active_prime": str(tgt_e.get("element_prime", "")) if not tgt_e.is_empty() else "",
			"burst_count": _resonance_burst_count,
		},
		"quick_items": q_snaps,
		"leash": {
			"dist_m": snappedf(_leash_dist_m, 0.1),
			"enemy_dist_m": snappedf(_leash_enemy_dist_m, 0.1),
			"radius_m": snappedf(_leash_radius_m, 0.1),
			"warning": _leash_warning,
			"in_safe_zone": _leash_in_safe_zone,
			"out_timer": snappedf(_leash_out_timer, 0.05),
			"out_max_sec": R38_LEASH_DISENGAGE_SEC,
			"safe_zone_timer": snappedf(_safe_zone_timer, 0.05),
			"safe_zone_max_sec": R38_SAFE_ZONE_DISENGAGE_SEC,
			"progress": snappedf(leash_prog, 0.02),
			"status_zh": leash_status_zh,
		},
		"recent_ally_events": recent_copy,
		"guest_ally": get_guest_ally_telemetry(),
	}


func get_r40_combat_diagnostics() -> Dictionary:
	return {
		"ch1_species": R40_CH1_VISUAL_HEIGHTS.keys(),
		"ch1_visual_heights_m": R40_CH1_VISUAL_HEIGHTS.duplicate(),
		"ch1_weaknesses": R40_CH1_WEAKNESS.duplicate(true),
		"post_combat_revive_hp_pct": _get_post_combat_revive_pct(),
		"in_combat": _in_combat,
		"last_outcome": _last_outcome,
		"last_defeated_species": _last_defeated_species.duplicate(),
		"revive_exit_count": _revive_exit_count,
		"ooc_regen_supported": (_rpg_state != null and _rpg_state.has_method("step_out_of_combat_recovery")),
		"guest_ally": get_guest_ally_telemetry(),
	}
