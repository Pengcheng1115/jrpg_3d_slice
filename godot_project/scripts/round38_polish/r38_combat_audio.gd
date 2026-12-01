extends Node
class_name R38CombatAudio

## Round 38 Pooled Combat & Exploration Audio Manager:
## - 8-channel SFX pool reusing verified CC0 assets under `res://assets/audio/` with
##   40ms per-key throttling, alternating light-swing variants, and 0.94..1.07 pitch jitter
##   so rapid auto-attacks and arts never sound robotic or clip.
## - 2-channel equal-power BGM crossfader (`town`, `field`, `battle`, `boss`, `victory`).
## - 100% headless-safe: loads & verifies all AudioStream resources and tracks accurate
##   playback/throttle/crossfade telemetry cleanly even when running on Godot's Dummy driver.

const SFX_POOL_SIZE: int = 8
const SFX_THROTTLE_MSEC: int = 40
const BGM_FADE_SEC: float = 0.85
const BGM_TARGET_DB: float = -10.0
const SFX_BASE_DB: float = -3.0
const MUTE_DB: float = -80.0

const SFX_PATHS: Dictionary = {
	"swing_light": [
		"res://assets/audio/sfx_round6/sfx_swing_sword_1.wav",
		"res://assets/audio/sfx_round6/sfx_swing_sword_2.wav",
	],
	"swing_heavy": ["res://assets/audio/sfx_round6/sfx_swing_heavy.wav"],
	"swing_staff": ["res://assets/audio/sfx_round6/sfx_swing_staff.ogg"],
	"hit_light": ["res://assets/audio/sfx_round6/sfx_hit_slash.ogg"],
	"hit_heavy": ["res://assets/audio/sfx_round6/sfx_hit_heavy.ogg"],
	"hit_crit": ["res://assets/audio/sfx_round6/sfx_hit_crit.ogg"],
	"hit_enemy": ["res://assets/audio/sfx_round6/sfx_hit_enemy.ogg"],
	"guard": ["res://assets/audio/sfx_round6/sfx_defend_guard.wav"],
	"parry": ["res://assets/audio/sfx_round6/sfx_block_clink.ogg"],
	"dodge": ["res://assets/audio/sfx_round6/sfx_miss_whoosh.ogg"],
	"magic_wind": ["res://assets/audio/sfx_round6/sfx_magic_wind.wav"],
	"magic_flame": ["res://assets/audio/sfx_round6/sfx_magic_fire.wav"],
	"magic_holy": ["res://assets/audio/sfx_round6/sfx_magic_light.wav"],
	"magic_earth": ["res://assets/audio/sfx_round6/sfx_hit_heavy.ogg"],
	"heal": ["res://assets/audio/sfx_round6/sfx_heal_chime.wav"],
	"buff": ["res://assets/audio/sfx_round6/sfx_cast_charge.wav"],
	"combo": ["res://assets/audio/sfx_round6/sfx_turn_ready.ogg"],
	"resonance": ["res://assets/audio/sfx_round6/sfx_magic_lightning.wav"],
	"monster_die": ["res://assets/audio/sfx_round6/sfx_monster_die.ogg"],
	"battle_start": ["res://assets/audio/sfx_round6/sfx_battle_transition.ogg"],
	"limit_burst": ["res://assets/audio/ui_round5/sfx_limit_burst.ogg"],
	"level_up": ["res://assets/audio/sfx_round6/sfx_level_up.ogg"],
	"escape": ["res://assets/audio/ui_round5/sfx_cancel.ogg"],
	"ui_click": ["res://assets/audio/ui_round5/sfx_confirm.ogg"],
}

const BGM_PATHS: Dictionary = {
	"town": "res://assets/audio/bgm_round6/bgm_town.wav",
	"field": "res://assets/audio/bgm_round6/bgm_field.wav",
	"battle": "res://assets/audio/bgm_round6/bgm_battle_normal.wav",
	"boss": "res://assets/audio/bgm_round6/bgm_battle_boss.wav",
	"victory": "res://assets/audio/bgm_round6/bgm_victory.wav",
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _is_setup: bool = false
var _headless_safe: bool = false
var _muted: bool = false

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _sfx_streams: Dictionary = {}
var _variant_cursors: Dictionary = {}
var _last_play_msec: Dictionary = {}

var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_streams: Dictionary = {}
var _bgm_active_idx: int = 0
var _bgm_fading_idx: int = 1
var _bgm_state: String = ""
var _bgm_blend: float = 1.0

var _loaded_sfx_streams: int = 0
var _expected_sfx_streams: int = 0
var _loaded_bgm_streams: int = 0
var _expected_bgm_streams: int = 0
var _missing_paths: Array[String] = []

var _play_count: int = 0
var _throttled_count: int = 0
var _last_sfx_key: String = ""
var _sfx_counts_by_key: Dictionary = {}
var _bgm_switch_count: int = 0


func _init() -> void:
	_rng.randomize()


func setup(headless_safe: bool = false) -> void:
	var disp_name: String = DisplayServer.get_name().to_lower()
	var drv_name: String = AudioServer.get_driver_name().to_lower()
	_headless_safe = headless_safe or (disp_name == "headless") or (drv_name == "dummy")

	if _sfx_players.is_empty():
		for i: int in range(SFX_POOL_SIZE):
			var sp: AudioStreamPlayer = AudioStreamPlayer.new()
			sp.name = "R38SfxChannel_%d" % i
			sp.bus = "Master"
			sp.volume_db = SFX_BASE_DB
			add_child(sp)
			_sfx_players.append(sp)

	if _bgm_players.is_empty():
		for bi: int in range(2):
			var bp: AudioStreamPlayer = AudioStreamPlayer.new()
			bp.name = "R38BgmChannel_%d" % bi
			bp.bus = "Master"
			bp.volume_db = MUTE_DB
			add_child(bp)
			_bgm_players.append(bp)

	_sfx_streams.clear()
	_bgm_streams.clear()
	_missing_paths.clear()
	_loaded_sfx_streams = 0
	_expected_sfx_streams = 0
	_loaded_bgm_streams = 0
	_expected_bgm_streams = 0

	for key_v: Variant in SFX_PATHS.keys():
		var key: String = str(key_v)
		var paths_v: Variant = SFX_PATHS[key]
		var loaded_list: Array[AudioStream] = []
		if paths_v is Array:
			for p_v: Variant in (paths_v as Array):
				var p_str: String = str(p_v)
				_expected_sfx_streams += 1
				var strm: AudioStream = _load_stream_safe(p_str)
				if strm != null:
					loaded_list.append(strm)
					_loaded_sfx_streams += 1
				elif not (p_str in _missing_paths):
					_missing_paths.append(p_str)
		_sfx_streams[key] = loaded_list

	for bgm_k_v: Variant in BGM_PATHS.keys():
		var bgm_k: String = str(bgm_k_v)
		var bp_str: String = str(BGM_PATHS[bgm_k])
		_expected_bgm_streams += 1
		var bgm_strm: AudioStream = _load_stream_safe(bp_str)
		if bgm_strm != null:
			_bgm_streams[bgm_k] = bgm_strm
			_loaded_bgm_streams += 1
		elif not (bp_str in _missing_paths):
			_missing_paths.append(bp_str)

	_is_setup = true
	_apply_bgm_volumes()


func _load_stream_safe(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = ResourceLoader.load(path)
	if res is AudioStream:
		return res as AudioStream
	return null


func prewarm_audio_streams() -> void:
	# Silently prime WASAPI + Ogg Vorbis decoders on Frame-0 so first combat art/chain hit never stutters.
	if not _is_setup or _headless_safe or _sfx_players.is_empty():
		return
	var ch: AudioStreamPlayer = _sfx_players[0]
	if ch == null or not is_instance_valid(ch) or not ch.is_inside_tree():
		return
	var prev_vol: float = ch.volume_db
	ch.volume_db = MUTE_DB
	for k: String in ["swing_light", "hit_light", "hit_heavy", "hit_crit", "limit_burst", "combo", "magic_wind", "heal", "battle_start"]:
		var list_v: Variant = _sfx_streams.get(k, [])
		if list_v is Array and not (list_v as Array).is_empty():
			var s0: AudioStream = (list_v as Array)[0] as AudioStream
			if s0 != null:
				ch.stream = s0
				ch.play()
				ch.stop()
	ch.stream = null
	ch.volume_db = prev_vol


func set_muted(muted: bool) -> void:
	if _muted == muted:
		return
	_muted = muted
	if not _is_setup:
		return
	if _muted:
		for sp: AudioStreamPlayer in _sfx_players:
			if sp != null and is_instance_valid(sp):
				sp.volume_db = MUTE_DB
				if not _headless_safe and sp.playing:
					sp.stop()
		for bp: AudioStreamPlayer in _bgm_players:
			if bp != null and is_instance_valid(bp):
				bp.volume_db = MUTE_DB
	else:
		_apply_bgm_volumes()
		if not _headless_safe and not _bgm_state.is_empty() and _bgm_active_idx < _bgm_players.size():
			var ap: AudioStreamPlayer = _bgm_players[_bgm_active_idx]
			if ap != null and is_instance_valid(ap) and ap.is_inside_tree() and ap.stream != null and not ap.playing:
				ap.play()


func is_muted() -> bool:
	return _muted


func toggle_mute() -> bool:
	set_muted(not _muted)
	return _muted


func play_sfx(event_key: String, pitch_jitter: float = 0.06, vol_db: float = 0.0) -> bool:
	if not _is_setup:
		setup(DisplayServer.get_name().to_lower() == "headless")

	var key: String = event_key.strip_edges().to_lower()
	if key.is_empty() or not _sfx_streams.has(key):
		return false

	var now_ms: int = Time.get_ticks_msec()
	if _last_play_msec.has(key):
		var elapsed_ms: int = now_ms - int(_last_play_msec[key])
		if elapsed_ms >= 0 and elapsed_ms < SFX_THROTTLE_MSEC:
			_throttled_count += 1
			return false

	if _muted:
		return false

	var list_v: Variant = _sfx_streams[key]
	if not (list_v is Array):
		return false
	var streams: Array = list_v as Array
	if streams.is_empty():
		return false

	var v_idx: int = int(_variant_cursors.get(key, 0)) % streams.size()
	_variant_cursors[key] = (v_idx + 1) % streams.size()
	var stream: AudioStream = streams[v_idx] as AudioStream
	if stream == null:
		return false

	var pitch: float = 1.0
	if pitch_jitter > 0.0001:
		var jitter_clamped: float = clampf(pitch_jitter, 0.0, 0.25)
		var lo: float = maxf(0.5, 1.0 - jitter_clamped)
		var hi: float = minf(1.5, 1.0 + jitter_clamped * (7.0 / 6.0))
		pitch = _rng.randf_range(lo, hi)

	_last_play_msec[key] = now_ms
	_play_count += 1
	_last_sfx_key = key
	_sfx_counts_by_key[key] = int(_sfx_counts_by_key.get(key, 0)) + 1

	var ch: AudioStreamPlayer = _pick_sfx_channel()
	if ch != null and is_instance_valid(ch):
		ch.stream = stream
		ch.pitch_scale = pitch
		ch.volume_db = clampf(SFX_BASE_DB + vol_db, -40.0, 6.0)
		if not _headless_safe and ch.is_inside_tree():
			ch.play()

	return true


func _pick_sfx_channel() -> AudioStreamPlayer:
	if _sfx_players.is_empty():
		return null
	if not _headless_safe:
		for sp: AudioStreamPlayer in _sfx_players:
			if sp != null and is_instance_valid(sp) and not sp.playing:
				return sp
	var chosen: AudioStreamPlayer = _sfx_players[_sfx_cursor % _sfx_players.size()]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	return chosen


func set_bgm_state(state_name: String) -> void:
	if not _is_setup:
		setup(DisplayServer.get_name().to_lower() == "headless")

	var st: String = state_name.strip_edges().to_lower()
	if st == "none" or st == "silent":
		st = ""

	if st == _bgm_state:
		return

	if st.is_empty():
		_bgm_state = ""
		_bgm_blend = 0.0
		_apply_bgm_volumes()
		return

	if not _bgm_streams.has(st):
		return
	var next_stream: AudioStream = _bgm_streams[st] as AudioStream
	if next_stream == null:
		return

	var prev_active: int = _bgm_active_idx
	_bgm_fading_idx = prev_active
	_bgm_active_idx = 1 - prev_active
	_bgm_state = st
	_bgm_switch_count += 1
	_bgm_blend = 0.0

	if _bgm_active_idx < _bgm_players.size():
		var ap: AudioStreamPlayer = _bgm_players[_bgm_active_idx]
		if ap != null and is_instance_valid(ap):
			ap.stream = next_stream
			ap.volume_db = MUTE_DB
			if not _headless_safe and not _muted and ap.is_inside_tree():
				ap.play()
	_apply_bgm_volumes()


func step(dt: float) -> void:
	if not _is_setup or _bgm_players.size() < 2:
		return
	var safe_dt: float = clampf(dt, 0.0, 0.25)
	if _bgm_blend < 1.0:
		_bgm_blend = minf(1.0, _bgm_blend + safe_dt / maxf(0.05, BGM_FADE_SEC))
	_apply_bgm_volumes()

	if _headless_safe or _muted:
		return

	var ap: AudioStreamPlayer = _bgm_players[_bgm_active_idx]
	var fp: AudioStreamPlayer = _bgm_players[_bgm_fading_idx]
	if _bgm_blend >= 1.0:
		if fp != null and is_instance_valid(fp) and fp.playing:
			fp.stop()
		if _bgm_state.is_empty() and ap != null and is_instance_valid(ap) and ap.playing:
			ap.stop()

	# Loop guard for BGM tracks (other than one-shot victory fanfare)
	if not _bgm_state.is_empty() and _bgm_state != "victory":
		if ap != null and is_instance_valid(ap) and ap.is_inside_tree() and ap.stream != null and not ap.playing:
			ap.play()


func _apply_bgm_volumes() -> void:
	if _bgm_players.size() < 2:
		return
	var ap: AudioStreamPlayer = _bgm_players[_bgm_active_idx]
	var fp: AudioStreamPlayer = _bgm_players[_bgm_fading_idx]
	if ap == null or fp == null or not is_instance_valid(ap) or not is_instance_valid(fp):
		return

	if _muted:
		ap.volume_db = MUTE_DB
		fp.volume_db = MUTE_DB
		return

	if _bgm_state.is_empty():
		var out_g: float = cos(_bgm_blend * PI * 0.5)
		var fade_db: float = clampf(linear_to_db(maxf(0.0001, out_g)) + BGM_TARGET_DB, MUTE_DB, 0.0)
		ap.volume_db = fade_db
		fp.volume_db = fade_db
		return

	var in_gain: float = sin(_bgm_blend * PI * 0.5)
	var out_gain: float = cos(_bgm_blend * PI * 0.5)
	ap.volume_db = clampf(linear_to_db(maxf(0.0001, in_gain)) + BGM_TARGET_DB, MUTE_DB, 0.0)
	fp.volume_db = clampf(linear_to_db(maxf(0.0001, out_gain)) + BGM_TARGET_DB, MUTE_DB, 0.0)


func get_audio_metrics() -> Dictionary:
	var loaded_keys: int = 0
	for k_v: Variant in _sfx_streams.keys():
		var arr_v: Variant = _sfx_streams[k_v]
		if arr_v is Array and not (arr_v as Array).is_empty():
			loaded_keys += 1
	return {
		"setup_done": _is_setup,
		"headless_safe": _headless_safe,
		"muted": _muted,
		"sfx_pool_size": _sfx_players.size(),
		"bgm_pool_size": _bgm_players.size(),
		"sfx_keys_loaded": loaded_keys,
		"loaded_sfx_count": loaded_keys,
		"sfx_keys_expected": SFX_PATHS.size(),
		"sfx_streams_loaded": _loaded_sfx_streams,
		"sfx_streams_expected": _expected_sfx_streams,
		"bgm_states_loaded": _loaded_bgm_streams,
		"bgm_states_expected": _expected_bgm_streams,
		"missing_paths": _missing_paths.duplicate(),
		"play_count": _play_count,
		"throttled_count": _throttled_count,
		"last_sfx_key": _last_sfx_key,
		"sfx_counts_by_key": _sfx_counts_by_key.duplicate(),
		"bgm_state": _bgm_state,
		"active_bgm": _bgm_state,
		"bgm_switch_count": _bgm_switch_count,
		"bgm_blend": snappedf(_bgm_blend, 0.01),
	}
