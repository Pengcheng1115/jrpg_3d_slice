extends Node

signal bgm_changed(track_key: String, meta: Dictionary)
signal bus_volume_changed(bus_name: String, linear_val: float)
signal ambient_mode_changed(mode: String)

const AUDIO_SETTINGS_OVERLAY_SCRIPT := "res://scripts/ui/audio_settings_overlay.gd"
const FONT_REGULAR_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_MEDIUM_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"

const BUS_NAMES := ["Master", "BGM", "SFX", "Ambient"]

const BGM_CATALOG := {
	"title": {
		"path": "res://assets/audio/bgm_round6/bgm_title.wav",
		"loop": true,
		"base_db": -3.5,
		"title": "A Tale of Wind",
		"author": "Jonathan Shaw (InspectorJ)",
		"license_spdx": "CC-BY-3.0",
		"license_display": "CC-BY 3.0",
		"source_url": "https://opengameart.org/content/a-tale-of-wind-and-water-rpg-orchestral-essentials-peace-music",
		"attribution": '"A Tale of Wind" Composed by Jonathan Shaw (www.jshaw.co.uk)',
	},
	"town": {
		"path": "res://assets/audio/bgm_round6/bgm_town.wav",
		"loop": true,
		"base_db": -4.0,
		"title": "Town Theme RPG",
		"author": "cynicmusic",
		"license_spdx": "CC0-1.0",
		"license_display": "CC0",
		"source_url": "https://opengameart.org/content/town-theme-rpg",
		"attribution": "Town Theme RPG by cynicmusic (CC0)",
	},
	"field": {
		"path": "res://assets/audio/bgm_round6/bgm_field.wav",
		"loop": true,
		"base_db": -4.0,
		"title": "Woodland Fantasy",
		"author": "Matthew Pablo",
		"license_spdx": "CC-BY-3.0",
		"license_display": "CC-BY 3.0",
		"source_url": "https://opengameart.org/content/woodland-fantasy",
		"attribution": '"Woodland Fantasy" by Matthew Pablo (https://opengameart.org/content/woodland-fantasy)',
	},
	"battle_normal": {
		"path": "res://assets/audio/bgm_round6/bgm_battle_normal.wav",
		"loop": true,
		"base_db": -3.5,
		"title": "A Fight in the Fields",
		"author": "Jonathan Shaw (InspectorJ)",
		"license_spdx": "CC-BY-3.0",
		"license_display": "CC-BY 3.0",
		"source_url": "https://opengameart.org/content/a-fight-in-the-fields-rpg-orchestral-essentials-combat-music",
		"attribution": '"A Fight in the Fields" Composed by Jonathan Shaw (www.jshaw.co.uk)',
	},
	"battle_boss": {
		"path": "res://assets/audio/bgm_round6/bgm_battle_boss.wav",
		"loop": true,
		"base_db": -3.5,
		"title": "Colossal Boss Battle Theme (Blackmoor Colossus)",
		"author": "Matthew Pablo",
		"license_spdx": "CC-BY-3.0",
		"license_display": "CC-BY 3.0",
		"source_url": "https://opengameart.org/content/colossal-boss-battle-theme",
		"attribution": '"Colossal Boss Battle Theme" by Matthew Pablo (https://opengameart.org/content/colossal-boss-battle-theme)',
	},
	"victory": {
		"path": "res://assets/audio/bgm_round6/bgm_victory.wav",
		"loop": false,
		"base_db": -2.5,
		"title": "Lively Meadow (Victory Fanfare)",
		"author": "Matthew Pablo",
		"license_spdx": "CC-BY-3.0",
		"license_display": "CC-BY 3.0",
		"source_url": "https://opengameart.org/content/lively-meadow-victory-fanfare-and-song",
		"attribution": '"Lively Meadow (Victory Fanfare)" by Matthew Pablo',
	},
	"game_over": {
		"path": "res://assets/audio/bgm_round6/bgm_game_over.wav",
		"loop": false,
		"base_db": -3.0,
		"title": "Game Over Theme (No Hope)",
		"author": "Cleyton Kauffman",
		"license_spdx": "CC0-1.0",
		"license_display": "CC0",
		"source_url": "https://opengameart.org/content/game-over-theme",
		"attribution": "Music by Cleyton Kauffman (CC0)",
	},
}

const AMBIENT_CATALOG := {
	"fountain_water": {
		"path": "res://assets/audio/ambient_round6/amb_fountain_water.wav",
		"base_db": -4.0,
		"title": "Water Loop 02 (100 CC0 SFX #2)",
		"author": "rubberduck",
		"license_spdx": "CC0-1.0",
		"source_url": "https://opengameart.org/content/100-cc0-sfx-2",
	},
	"town_birds": {
		"path": "res://assets/audio/ambient_round6/amb_town_birds.wav",
		"base_db": -9.5,
		"title": "Ambient Bird Sounds",
		"author": "isaiah658",
		"license_spdx": "CC0-1.0",
		"source_url": "https://opengameart.org/content/ambient-bird-sounds",
	},
	"town_wind": {
		"path": "res://assets/audio/ambient_round6/amb_town_wind.wav",
		"base_db": -12.0,
		"title": "Wind 1",
		"author": "Luke.RUSTLTD",
		"license_spdx": "CC0-1.0",
		"source_url": "https://opengameart.org/content/wind1",
	},
	"field_wind": {
		"path": "res://assets/audio/ambient_round6/amb_field_wind.wav",
		"base_db": -10.5,
		"title": "Park Ambiences - Wind",
		"author": "Thimras",
		"license_spdx": "CC0-1.0",
		"source_url": "https://opengameart.org/content/park-ambiences",
	},
	"field_grass": {
		"path": "res://assets/audio/ambient_round6/amb_field_grass.wav",
		"base_db": -13.0,
		"title": "Moving Leaves Stereo",
		"author": "HaelDB",
		"license_spdx": "CC0-1.0",
		"source_url": "https://opengameart.org/content/random-sounds-samples",
	},
}

const SFX_CATALOG := {
	# Original 6 Round 5 SFX (preserved untouched)
	"cursor_move": {"path": "res://assets/audio/ui_round5/sfx_cursor_move.ogg", "db": -3.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Interface Sounds", "url": "https://kenney.nl/assets/interface-sounds"},
	"confirm": {"path": "res://assets/audio/ui_round5/sfx_confirm.ogg", "db": -2.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Interface Sounds", "url": "https://kenney.nl/assets/interface-sounds"},
	"cancel": {"path": "res://assets/audio/ui_round5/sfx_cancel.ogg", "db": -2.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Interface Sounds", "url": "https://kenney.nl/assets/interface-sounds"},
	"invalid": {"path": "res://assets/audio/ui_round5/sfx_invalid.ogg", "db": -2.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Interface Sounds", "url": "https://kenney.nl/assets/interface-sounds"},
	"skill_scroll": {"path": "res://assets/audio/ui_round5/sfx_skill_scroll.ogg", "db": -1.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Interface Sounds", "url": "https://kenney.nl/assets/interface-sounds"},
	"limit_burst": {"path": "res://assets/audio/ui_round5/sfx_limit_burst.ogg", "db": 0.0, "author": "rubberduck", "license_spdx": "CC0-1.0", "pack": "80 CC0 RPG SFX", "url": "https://opengameart.org/content/80-cc0-rpg-sfx"},
	# Menu
	"menu_open": {"path": "res://assets/audio/sfx_round6/sfx_menu_open.ogg", "db": -2.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney RPG Audio", "url": "https://kenney.nl/assets/rpg-audio"},
	# Battle
	"battle_transition": {"path": "res://assets/audio/sfx_round6/sfx_battle_transition.ogg", "db": 0.0, "author": "rubberduck", "license_spdx": "CC0-1.0", "pack": "80 CC0 RPG SFX", "url": "https://opengameart.org/content/80-cc0-rpg-sfx"},
	"turn_ready": {"path": "res://assets/audio/sfx_round6/sfx_turn_ready.ogg", "db": -3.5, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Interface Sounds", "url": "https://kenney.nl/assets/interface-sounds"},
	"swing_sword_1": {"path": "res://assets/audio/sfx_round6/sfx_swing_sword_1.wav", "db": -1.5, "author": "artisticdude", "license_spdx": "CC0-1.0", "pack": "RPG Sound Pack", "url": "https://opengameart.org/content/rpg-sound-pack"},
	"swing_sword_2": {"path": "res://assets/audio/sfx_round6/sfx_swing_sword_2.wav", "db": -1.5, "author": "artisticdude", "license_spdx": "CC0-1.0", "pack": "RPG Sound Pack", "url": "https://opengameart.org/content/rpg-sound-pack"},
	"swing_heavy": {"path": "res://assets/audio/sfx_round6/sfx_swing_heavy.wav", "db": -0.5, "author": "artisticdude", "license_spdx": "CC0-1.0", "pack": "RPG Sound Pack", "url": "https://opengameart.org/content/rpg-sound-pack"},
	"swing_staff": {"path": "res://assets/audio/sfx_round6/sfx_swing_staff.ogg", "db": -2.0, "author": "rubberduck", "license_spdx": "CC0-1.0", "pack": "100 CC0 SFX #2", "url": "https://opengameart.org/content/100-cc0-sfx-2"},
	"hit_slash": {"path": "res://assets/audio/sfx_round6/sfx_hit_slash.ogg", "db": 0.0, "author": "rubberduck", "license_spdx": "CC0-1.0", "pack": "80 CC0 RPG SFX", "url": "https://opengameart.org/content/80-cc0-rpg-sfx"},
	"hit_heavy": {"path": "res://assets/audio/sfx_round6/sfx_hit_heavy.ogg", "db": 0.5, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Impact Sounds", "url": "https://kenney.nl/assets/impact-sounds"},
	"hit_enemy": {"path": "res://assets/audio/sfx_round6/sfx_hit_enemy.ogg", "db": -0.5, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Impact Sounds", "url": "https://kenney.nl/assets/impact-sounds"},
	"hit_crit": {"path": "res://assets/audio/sfx_round6/sfx_hit_crit.ogg", "db": 1.0, "author": "rubberduck", "license_spdx": "CC0-1.0", "pack": "80 CC0 RPG SFX", "url": "https://opengameart.org/content/80-cc0-rpg-sfx"},
	"miss_whoosh": {"path": "res://assets/audio/sfx_round6/sfx_miss_whoosh.ogg", "db": -2.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney RPG Audio", "url": "https://kenney.nl/assets/rpg-audio"},
	"defend_guard": {"path": "res://assets/audio/sfx_round6/sfx_defend_guard.wav", "db": -1.5, "author": "artisticdude", "license_spdx": "CC0-1.0", "pack": "RPG Sound Pack", "url": "https://opengameart.org/content/rpg-sound-pack"},
	"block_clink": {"path": "res://assets/audio/sfx_round6/sfx_block_clink.ogg", "db": -1.0, "author": "rubberduck", "license_spdx": "CC0-1.0", "pack": "80 CC0 RPG SFX", "url": "https://opengameart.org/content/80-cc0-rpg-sfx"},
	"item_use": {"path": "res://assets/audio/sfx_round6/sfx_item_use.wav", "db": -1.5, "author": "artisticdude", "license_spdx": "CC0-1.0", "pack": "RPG Sound Pack", "url": "https://opengameart.org/content/rpg-sound-pack"},
	"monster_slime_atk": {"path": "res://assets/audio/sfx_round6/sfx_monster_slime_atk.ogg", "db": -1.0, "author": "rubberduck", "license_spdx": "CC0-1.0", "pack": "80 CC0 RPG SFX", "url": "https://opengameart.org/content/80-cc0-rpg-sfx"},
	"monster_die": {"path": "res://assets/audio/sfx_round6/sfx_monster_die.ogg", "db": 0.0, "author": "rubberduck", "license_spdx": "CC0-1.0", "pack": "80 CC0 RPG SFX", "url": "https://opengameart.org/content/80-cc0-rpg-sfx"},
	"level_up": {"path": "res://assets/audio/sfx_round6/sfx_level_up.ogg", "db": -1.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Music Jingles", "url": "https://kenney.nl/assets/music-jingles"},
	"cast_charge": {"path": "res://assets/audio/sfx_round6/sfx_cast_charge.wav", "db": -1.5, "author": "artisticdude", "license_spdx": "CC0-1.0", "pack": "RPG Sound Pack", "url": "https://opengameart.org/content/rpg-sound-pack"},
	"magic_wind": {"path": "res://assets/audio/sfx_round6/sfx_magic_wind.wav", "db": 0.0, "author": "ViRiX (David McKee)", "license_spdx": "CC-BY-3.0", "pack": "Magic SFX Sample", "url": "https://opengameart.org/content/magic-sfx-sample"},
	"magic_fire": {"path": "res://assets/audio/sfx_round6/sfx_magic_fire.wav", "db": 0.0, "author": "ViRiX (David McKee)", "license_spdx": "CC-BY-3.0", "pack": "Magic SFX Sample", "url": "https://opengameart.org/content/magic-sfx-sample"},
	"magic_ice": {"path": "res://assets/audio/sfx_round6/sfx_magic_ice.wav", "db": 0.0, "author": "ViRiX (David McKee)", "license_spdx": "CC-BY-3.0", "pack": "Magic SFX Sample", "url": "https://opengameart.org/content/magic-sfx-sample"},
	"magic_lightning": {"path": "res://assets/audio/sfx_round6/sfx_magic_lightning.wav", "db": 0.5, "author": "Jerimee", "license_spdx": "CC-BY-3.0", "pack": "Thunder", "url": "https://opengameart.org/content/thunder"},
	"magic_light": {"path": "res://assets/audio/sfx_round6/sfx_magic_light.wav", "db": 0.0, "author": "Little Robot Sound Factory", "license_spdx": "CC-BY-3.0", "pack": "Fantasy Sound Effects Library", "url": "https://opengameart.org/content/fantasy-sound-effects-library"},
	"heal_chime": {"path": "res://assets/audio/sfx_round6/sfx_heal_chime.wav", "db": -1.0, "author": "qubodup", "license_spdx": "CC-BY-3.0", "pack": "Replenish Life Force Sound", "url": "https://opengameart.org/content/replenish-life-force-sound"},
	# Town
	"footstep_stone_1": {"path": "res://assets/audio/sfx_round6/sfx_footstep_stone_1.ogg", "db": -5.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Impact Sounds", "url": "https://kenney.nl/assets/impact-sounds"},
	"footstep_stone_2": {"path": "res://assets/audio/sfx_round6/sfx_footstep_stone_2.ogg", "db": -5.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Impact Sounds", "url": "https://kenney.nl/assets/impact-sounds"},
	"footstep_wood": {"path": "res://assets/audio/sfx_round6/sfx_footstep_wood.ogg", "db": -4.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Impact Sounds", "url": "https://kenney.nl/assets/impact-sounds"},
	"door_open": {"path": "res://assets/audio/sfx_round6/sfx_door_open.ogg", "db": -2.5, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney RPG Audio", "url": "https://kenney.nl/assets/rpg-audio"},
	"dialogue_pop": {"path": "res://assets/audio/sfx_round6/sfx_dialogue_pop.ogg", "db": -4.0, "author": "Kenney", "license_spdx": "CC0-1.0", "pack": "Kenney Interface Sounds", "url": "https://kenney.nl/assets/interface-sounds"},
}

const SFX_POOL_SIZE := 12

var _bgm_streams: Dictionary = {}
var _amb_streams: Dictionary = {}
var _sfx_streams: Dictionary = {}

var _deck_a: AudioStreamPlayer = null
var _deck_b: AudioStreamPlayer = null
var _active_deck: AudioStreamPlayer = null
var _outgoing_deck: AudioStreamPlayer = null
var _current_bgm_key: String = ""
var _saved_bgm_positions: Dictionary = {}

var _bgm_fade_active: bool = false
var _bgm_fade_elapsed: float = 0.0
var _bgm_fade_duration: float = 0.85
var _bgm_in_base_db: float = -3.5
var _bgm_out_base_db: float = -3.5
var _bgm_in_start_gain: float = 0.0
var _bgm_out_start_gain: float = 1.0
var _bgm_stopping: bool = false

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_rr_idx: int = 0
var _sfx_play_counts: Dictionary = {}
var _warned_missing_sfx: Dictionary = {}

var _amb_players: Dictionary = {} # key -> AudioStreamPlayer
var _amb_gains: Dictionary = {}   # key -> float 0..1
var _amb_targets: Dictionary = {} # key -> float 0..1
var _amb_fade_speed: float = 1.25
var _current_ambient_mode: String = "none"
var _spatial_sources: Array[AudioStreamPlayer3D] = []

var _last_usec: int = 0

var _record_wav_path: String = ""
var _record_effect: AudioEffectRecord = null
var _record_saved: bool = false

var _toast_layer: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null
var _owned_overlay: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_usec = Time.get_ticks_usec()
	_ensure_buses()
	_build_players()
	_preload_streams()
	_setup_cmdline_recording()
	_build_ccby_toast()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if not _record_wav_path.is_empty() and not _record_saved:
			save_master_recording(_record_wav_path)


func _exit_tree() -> void:
	if not _record_wav_path.is_empty() and not _record_saved:
		save_master_recording(_record_wav_path)
	if _record_effect != null:
		for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
			if AudioServer.get_bus_effect(0, i) == _record_effect:
				AudioServer.remove_bus_effect(0, i)
		_record_effect = null
	_bgm_streams.clear()
	_amb_streams.clear()
	_sfx_streams.clear()


func _ensure_buses() -> void:
	for i in range(BUS_NAMES.size()):
		var bname: String = BUS_NAMES[i]
		var idx := AudioServer.get_bus_index(bname)
		if idx == -1:
			AudioServer.add_bus()
			idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bname)
			if bname != "Master":
				AudioServer.set_bus_send(idx, &"Master")


func _build_players() -> void:
	_deck_a = AudioStreamPlayer.new()
	_deck_a.name = "BGMDeckA"
	_deck_a.bus = &"BGM"
	_deck_a.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_deck_a)

	_deck_b = AudioStreamPlayer.new()
	_deck_b.name = "BGMDeckB"
	_deck_b.bus = &"BGM"
	_deck_b.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_deck_b)

	_active_deck = _deck_a
	_outgoing_deck = _deck_b

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPlayer_%d" % i
		p.bus = &"SFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_players.append(p)

	for akey in ["town_birds", "town_wind", "field_wind", "field_grass"]:
		var ap := AudioStreamPlayer.new()
		ap.name = "Ambient_%s" % akey
		ap.bus = &"Ambient"
		ap.volume_db = -80.0
		ap.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(ap)
		_amb_players[akey] = ap
		_amb_gains[akey] = 0.0
		_amb_targets[akey] = 0.0


func _preload_streams() -> void:
	for k in BGM_CATALOG.keys():
		var info: Dictionary = BGM_CATALOG[k]
		var path: String = info["path"]
		if ResourceLoader.exists(path):
			var st := ResourceLoader.load(path) as AudioStream
			if st != null:
				_enforce_stream_loop(st, bool(info["loop"]))
				_bgm_streams[k] = st

	for k in AMBIENT_CATALOG.keys():
		var info: Dictionary = AMBIENT_CATALOG[k]
		var path: String = info["path"]
		if ResourceLoader.exists(path):
			var st := ResourceLoader.load(path) as AudioStream
			if st != null:
				_enforce_stream_loop(st, true)
				_amb_streams[k] = st
				if _amb_players.has(k):
					(_amb_players[k] as AudioStreamPlayer).stream = st

	for k in SFX_CATALOG.keys():
		var info: Dictionary = SFX_CATALOG[k]
		var path: String = info["path"]
		if ResourceLoader.exists(path):
			var st := ResourceLoader.load(path) as AudioStream
			if st != null:
				_enforce_stream_loop(st, false)
				_sfx_streams[k] = st


func _enforce_stream_loop(st: AudioStream, should_loop: bool) -> void:
	if st is AudioStreamWAV:
		var wav := st as AudioStreamWAV
		if should_loop:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			if wav.loop_end <= 0 and wav.mix_rate > 0:
				wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	elif st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = should_loop
	elif st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = should_loop


func _setup_cmdline_recording() -> void:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for i in range(all_args.size()):
		var arg := all_args[i]
		if arg.begins_with("--record-master-wav="):
			_record_wav_path = arg.substr("--record-master-wav=".length()).strip_edges()
		elif arg == "--record-master-wav" and i + 1 < all_args.size():
			_record_wav_path = all_args[i + 1].strip_edges()

	if not _record_wav_path.is_empty():
		start_master_recording()


func start_master_recording() -> void:
	if _record_effect == null:
		_record_effect = AudioEffectRecord.new()
		_record_effect.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(0, _record_effect)
	_record_saved = false
	_record_effect.set_recording_active(true)
	print("[AudioManager] Master AudioEffectRecord started -> ", _record_wav_path)


func save_master_recording(out_path: String = "") -> String:
	var target := out_path if not out_path.is_empty() else _record_wav_path
	if target.is_empty() or _record_effect == null:
		return ""
	if _record_effect.is_recording_active():
		_record_effect.set_recording_active(false)
	var rec := _record_effect.get_recording()
	if rec == null:
		push_warning("[AudioManager] Master recording stream is null.")
		return ""
	var abs_target := ProjectSettings.globalize_path(target) if target.begins_with("res://") else target
	DirAccess.make_dir_recursive_absolute(abs_target.get_base_dir())
	var err := rec.save_to_wav(abs_target)
	if err != OK:
		push_error("[AudioManager] Failed saving master WAV to %s (err=%d)" % [abs_target, err])
		return ""
	_record_saved = true
	print("[AudioManager] Saved Master WAV recording: ", abs_target, " (len=%.2fs)" % rec.get_length())
	return abs_target


func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_dt := clampf(float(now_usec - _last_usec) * 1e-6, 0.0, 0.1)
	_last_usec = now_usec

	if _bgm_fade_active:
		_bgm_fade_elapsed += real_dt
		var t := clampf(_bgm_fade_elapsed / maxf(0.01, _bgm_fade_duration), 0.0, 1.0)
		if _bgm_stopping:
			var g_a := lerpf(_bgm_in_start_gain, 0.0, t)
			var g_b := lerpf(_bgm_out_start_gain, 0.0, t)
			_set_deck_gain(_active_deck, g_a, _bgm_in_base_db)
			_set_deck_gain(_outgoing_deck, g_b, _bgm_out_base_db)
			if t >= 1.0:
				_active_deck.stop()
				_outgoing_deck.stop()
				_bgm_fade_active = false
				_bgm_stopping = false
				_current_bgm_key = ""
		else:
			# Equal-power sin/cos crossfade
			var in_gain := sin(t * PI * 0.5)
			var out_gain := _bgm_out_start_gain * cos(t * PI * 0.5)
			_set_deck_gain(_active_deck, in_gain, _bgm_in_base_db)
			_set_deck_gain(_outgoing_deck, out_gain, _bgm_out_base_db)
			if t >= 1.0:
				_outgoing_deck.stop()
				_bgm_fade_active = false

	for akey in _amb_players.keys():
		var p := _amb_players[akey] as AudioStreamPlayer
		var cur_g := float(_amb_gains.get(akey, 0.0))
		var tgt_g := float(_amb_targets.get(akey, 0.0))
		if not is_equal_approx(cur_g, tgt_g):
			var next_g := move_toward(cur_g, tgt_g, _amb_fade_speed * real_dt)
			_amb_gains[akey] = next_g
			var base_db := float((AMBIENT_CATALOG[akey] as Dictionary).get("base_db", -10.0))
			if next_g <= 0.001:
				p.volume_db = -80.0
				if p.playing:
					p.stop()
			else:
				if not p.playing and p.stream != null:
					p.play()
				p.volume_db = base_db + linear_to_db(sin(next_g * PI * 0.5))


func _set_deck_gain(deck: AudioStreamPlayer, linear_gain: float, base_db: float) -> void:
	if deck == null:
		return
	if linear_gain <= 0.0005:
		deck.volume_db = -80.0
	else:
		deck.volume_db = clampf(base_db + linear_to_db(linear_gain), -80.0, 6.0)


func play_bgm(track_key: String, crossfade_sec: float = 0.85, resume_saved: bool = false) -> void:
	if not BGM_CATALOG.has(track_key):
		push_warning("[AudioManager] Unknown BGM track_key: " + track_key)
		return
	var meta: Dictionary = BGM_CATALOG[track_key]
	var should_loop := bool(meta["loop"])
	var base_db := float(meta.get("base_db", -3.5))

	# Save current town playback position when leaving town
	if _current_bgm_key == "town" and track_key != "town" and _active_deck != null and _active_deck.playing:
		_saved_bgm_positions["town"] = _active_deck.get_playback_position()

	# Avoid restarting identical looping track unnecessarily
	if track_key == _current_bgm_key and not _bgm_stopping and _active_deck != null and _active_deck.playing:
		if should_loop:
			return

	var stream := _bgm_streams.get(track_key, null) as AudioStream
	if stream == null and ResourceLoader.exists(meta["path"]):
		stream = ResourceLoader.load(meta["path"]) as AudioStream
		if stream != null:
			_bgm_streams[track_key] = stream
	if stream == null:
		push_warning("[AudioManager] Could not load BGM stream: " + str(meta["path"]))
		return

	_enforce_stream_loop(stream, should_loop)

	var prev_deck := _active_deck
	var next_deck := _deck_b if _active_deck == _deck_a else _deck_a
	var prev_base_db := float((BGM_CATALOG.get(_current_bgm_key, {}) as Dictionary).get("base_db", -3.5))

	var prev_gain := 0.0
	if prev_deck != null and prev_deck.playing:
		prev_gain = clampf(db_to_linear(prev_deck.volume_db - prev_base_db), 0.0, 1.0)

	_active_deck = next_deck
	_outgoing_deck = prev_deck
	_current_bgm_key = track_key
	_bgm_in_base_db = base_db
	_bgm_out_base_db = prev_base_db
	_bgm_out_start_gain = prev_gain
	_bgm_stopping = false

	var seek_pos := 0.0
	if resume_saved and _saved_bgm_positions.has(track_key):
		var len_s := maxf(0.1, stream.get_length())
		seek_pos = fmod(maxf(0.0, float(_saved_bgm_positions[track_key])), len_s)

	next_deck.stream = stream
	var dur := maxf(0.0, crossfade_sec)
	if dur <= 0.02 or prev_gain <= 0.001:
		if prev_deck != null and prev_deck.playing:
			prev_deck.stop()
		_set_deck_gain(next_deck, 1.0, base_db)
		next_deck.play(seek_pos)
		_bgm_fade_active = false
	else:
		_set_deck_gain(next_deck, 0.0001, base_db)
		next_deck.play(seek_pos)
		_bgm_fade_elapsed = 0.0
		_bgm_fade_duration = dur
		_bgm_fade_active = true

	bgm_changed.emit(track_key, meta)
	if str(meta.get("license_spdx", "")).begins_with("CC-BY"):
		_show_ccby_toast(str(meta["title"]), str(meta["author"]), str(meta["license_display"]))


func stop_bgm(fade_sec: float = 0.5) -> void:
	if _current_bgm_key == "town" and _active_deck != null and _active_deck.playing:
		_saved_bgm_positions["town"] = _active_deck.get_playback_position()
	var dur := maxf(0.0, fade_sec)
	if dur <= 0.02:
		if _active_deck != null:
			_active_deck.stop()
		if _outgoing_deck != null:
			_outgoing_deck.stop()
		_bgm_fade_active = false
		_bgm_stopping = false
		_current_bgm_key = ""
		return
	var in_base := float((BGM_CATALOG.get(_current_bgm_key, {}) as Dictionary).get("base_db", -3.5))
	_bgm_in_base_db = in_base
	_bgm_in_start_gain = clampf(db_to_linear(_active_deck.volume_db - in_base), 0.0, 1.0) if (_active_deck != null and _active_deck.playing) else 0.0
	_bgm_out_start_gain = clampf(db_to_linear(_outgoing_deck.volume_db - _bgm_out_base_db), 0.0, 1.0) if (_outgoing_deck != null and _outgoing_deck.playing) else 0.0
	_bgm_fade_elapsed = 0.0
	_bgm_fade_duration = dur
	_bgm_stopping = true
	_bgm_fade_active = true


func get_current_bgm_key() -> String:
	return _current_bgm_key


func play_sfx(sfx_key: String, pitch_jitter: float = 0.03, volume_db_offset: float = 0.0) -> void:
	if not SFX_CATALOG.has(sfx_key):
		if not _warned_missing_sfx.has(sfx_key):
			_warned_missing_sfx[sfx_key] = true
			push_warning("[AudioManager] Unknown sfx_key: " + sfx_key)
		return
	var info: Dictionary = SFX_CATALOG[sfx_key]
	var st := _sfx_streams.get(sfx_key, null) as AudioStream
	if st == null and ResourceLoader.exists(info["path"]):
		st = ResourceLoader.load(info["path"]) as AudioStream
		if st != null:
			_enforce_stream_loop(st, false)
			_sfx_streams[sfx_key] = st
	if st == null or _sfx_players.is_empty():
		return

	var chosen: AudioStreamPlayer = null
	for i in range(_sfx_players.size()):
		var idx := (_sfx_rr_idx + i) % _sfx_players.size()
		var cand := _sfx_players[idx]
		if not cand.playing:
			chosen = cand
			_sfx_rr_idx = (idx + 1) % _sfx_players.size()
			break
	if chosen == null:
		chosen = _sfx_players[_sfx_rr_idx % _sfx_players.size()]
		_sfx_rr_idx = (_sfx_rr_idx + 1) % _sfx_players.size()

	chosen.stream = st
	chosen.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	chosen.volume_db = float(info.get("db", 0.0)) + volume_db_offset
	chosen.play()
	_sfx_play_counts[sfx_key] = int(_sfx_play_counts.get(sfx_key, 0)) + 1


func set_ambient_mode(mode: String, crossfade_sec: float = 0.8) -> void:
	var norm_mode := mode.strip_edges().to_lower()
	if not (norm_mode in ["town", "field", "none"]):
		norm_mode = "none"
	_current_ambient_mode = norm_mode
	_amb_fade_speed = 1.0 / maxf(0.05, crossfade_sec)

	match norm_mode:
		"town":
			_amb_targets["town_birds"] = 1.0
			_amb_targets["town_wind"] = 1.0
			_amb_targets["field_wind"] = 0.0
			_amb_targets["field_grass"] = 0.0
		"field":
			_amb_targets["town_birds"] = 0.0
			_amb_targets["town_wind"] = 0.0
			_amb_targets["field_wind"] = 1.0
			_amb_targets["field_grass"] = 1.0
		_:
			for k in _amb_targets.keys():
				_amb_targets[k] = 0.0

	for sp in _spatial_sources:
		if is_instance_valid(sp):
			if norm_mode == "town":
				if not sp.playing:
					sp.play()
			else:
				if sp.playing:
					sp.stop()

	ambient_mode_changed.emit(norm_mode)


func attach_town_spatial_sources(fountain_node: Node3D, trough_pos: Vector3) -> void:
	# Clean stale sources
	var alive: Array[AudioStreamPlayer3D] = []
	for sp in _spatial_sources:
		if is_instance_valid(sp):
			sp.queue_free()
	_spatial_sources = alive

	var water_stream := _amb_streams.get("fountain_water", null) as AudioStream
	if water_stream == null:
		return
	_enforce_stream_loop(water_stream, true)

	if fountain_node != null and is_instance_valid(fountain_node):
		var sp_fountain := AudioStreamPlayer3D.new()
		sp_fountain.name = "SpatialFountainWater"
		sp_fountain.bus = &"Ambient"
		sp_fountain.stream = water_stream
		sp_fountain.unit_size = 3.2
		sp_fountain.max_distance = 22.0
		sp_fountain.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		sp_fountain.volume_db = -3.0
		sp_fountain.position = Vector3(0.0, 1.0, 0.0)
		fountain_node.add_child(sp_fountain)
		sp_fountain.play()
		_spatial_sources.append(sp_fountain)

		var parent_root := fountain_node.get_parent()
		if parent_root != null and is_instance_valid(parent_root):
			var sp_trough := AudioStreamPlayer3D.new()
			sp_trough.name = "SpatialTroughWater"
			sp_trough.bus = &"Ambient"
			sp_trough.stream = water_stream
			sp_trough.unit_size = 1.8
			sp_trough.max_distance = 13.5
			sp_trough.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			sp_trough.volume_db = -7.0
			sp_trough.position = trough_pos
			parent_root.add_child(sp_trough)
			sp_trough.play()
			_spatial_sources.append(sp_trough)


func set_bus_volume_linear(bus_name: String, linear_val: float) -> void:
	_ensure_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(linear_val, 0.0, 1.5)
	if clamped <= 0.0005:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))
	bus_volume_changed.emit(bus_name, clamped)


func get_bus_volume_linear(bus_name: String) -> float:
	_ensure_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return 1.0
	if AudioServer.is_bus_mute(idx):
		return 0.0
	var db := AudioServer.get_bus_volume_db(idx)
	if db <= -79.5:
		return 0.0
	return db_to_linear(db)


func get_audio_diagnostics() -> Dictionary:
	var bus_state: Dictionary = {}
	for bname in BUS_NAMES:
		var idx := AudioServer.get_bus_index(bname)
		bus_state[bname] = {
			"index": idx,
			"linear": get_bus_volume_linear(bname),
			"db": AudioServer.get_bus_volume_db(idx) if idx != -1 else 0.0,
			"muted": AudioServer.is_bus_mute(idx) if idx != -1 else false,
		}
	var valid_spatial := 0
	for sp in _spatial_sources:
		if is_instance_valid(sp):
			valid_spatial += 1
	var total_sfx := 0
	for k in _sfx_play_counts.keys():
		total_sfx += int(_sfx_play_counts[k])
	return {
		"current_bgm_key": _current_bgm_key,
		"bgm_playing": _active_deck != null and _active_deck.playing,
		"bgm_playback_pos": _active_deck.get_playback_position() if (_active_deck != null and _active_deck.playing) else 0.0,
		"saved_bgm_positions": _saved_bgm_positions.duplicate(),
		"ambient_mode": _current_ambient_mode,
		"spatial_sources_active": valid_spatial,
		"bgm_loaded_count": _bgm_streams.size(),
		"sfx_loaded_count": _sfx_streams.size(),
		"ambient_loaded_count": _amb_streams.size(),
		"total_sfx_played": total_sfx,
		"sfx_play_counts": _sfx_play_counts.duplicate(),
		"buses": bus_state,
		"cc_by_credits_count": get_cc_by_credits().size(),
		"recording_active": _record_effect != null and _record_effect.is_recording_active(),
	}


func get_cc_by_credits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in BGM_CATALOG.keys():
		var m: Dictionary = BGM_CATALOG[k]
		if str(m.get("license_spdx", "")).begins_with("CC-BY"):
			out.append({
				"category": "BGM",
				"key": k,
				"title": m["title"],
				"author": m["author"],
				"license": m["license_display"],
				"source_url": m["source_url"],
				"attribution": m["attribution"],
			})
	for k in SFX_CATALOG.keys():
		var s: Dictionary = SFX_CATALOG[k]
		if str(s.get("license_spdx", "")).begins_with("CC-BY"):
			out.append({
				"category": "SFX",
				"key": k,
				"title": s["pack"],
				"author": s["author"],
				"license": "CC-BY 3.0",
				"source_url": s["url"],
				"attribution": "%s by %s (CC-BY 3.0)" % [s["pack"], s["author"]],
			})
	return out


func get_all_audio_credits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in ["title", "town", "field", "battle_normal", "battle_boss", "victory", "game_over"]:
		var m: Dictionary = BGM_CATALOG[k]
		out.append({
			"category": "BGM",
			"key": k,
			"title": m["title"],
			"author": m["author"],
			"license": m["license_display"],
			"source_url": m["source_url"],
			"loop": m["loop"],
		})
	for k in ["fountain_water", "town_birds", "town_wind", "field_wind", "field_grass"]:
		var a: Dictionary = AMBIENT_CATALOG[k]
		out.append({
			"category": "Ambient",
			"key": k,
			"title": a["title"],
			"author": a["author"],
			"license": "CC0",
			"source_url": a["source_url"],
			"loop": true,
		})
	for k in SFX_CATALOG.keys():
		var s: Dictionary = SFX_CATALOG[k]
		out.append({
			"category": "SFX",
			"key": k,
			"title": s["pack"],
			"author": s["author"],
			"license": "CC0" if str(s["license_spdx"]).begins_with("CC0") else "CC-BY 3.0",
			"source_url": s["url"],
			"loop": false,
		})
	return out


func _build_ccby_toast() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "CCBYToastLayer"
	_toast_layer.layer = 38
	add_child(_toast_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(root)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "CCBYToastPanel"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 1.0
	_toast_panel.anchor_right = 1.0
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -500.0
	_toast_panel.offset_right = -24.0
	_toast_panel.offset_top = 20.0
	_toast_panel.offset_bottom = 66.0
	_toast_panel.modulate.a = 0.0
	_toast_panel.visible = false

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.141, 0.114, 0.102, 0.90) # Morningwind dark walnut
	sb.border_color = Color("#E5AE3C")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_toast_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_color", Color("#FFF3D6"))
	_toast_label.add_theme_font_size_override("font_size", 17)
	if ResourceLoader.exists(FONT_REGULAR_PATH):
		var f := ResourceLoader.load(FONT_REGULAR_PATH) as Font
		if f != null:
			_toast_label.add_theme_font_override("font", f)
	_toast_panel.add_child(_toast_label)


func _show_ccby_toast(title_str: String, author_str: String, lic_str: String) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	if DisplayServer.get_name() == "headless":
		return
	_toast_label.text = "♪ %s — %s (%s)" % [title_str, author_str, lic_str]
	var min_w := clampf(_toast_label.get_minimum_size().x + 36.0, 260.0, 620.0)
	_toast_panel.offset_left = -(min_w + 24.0)
	_toast_panel.offset_right = -24.0
	_toast_panel.visible = true
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.set_ignore_time_scale(true)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_SINE)
	_toast_tween.tween_interval(3.4)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE)
	_toast_tween.tween_callback(func():
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
	)


func _get_or_create_audio_overlay() -> Node:
	var existing := get_tree().get_nodes_in_group("windbell_audio_overlay")
	for n in existing:
		if is_instance_valid(n):
			return n
	if _owned_overlay != null and is_instance_valid(_owned_overlay):
		return _owned_overlay
	if ResourceLoader.exists(AUDIO_SETTINGS_OVERLAY_SCRIPT):
		var scr := ResourceLoader.load(AUDIO_SETTINGS_OVERLAY_SCRIPT) as Script
		if scr != null:
			var inst: Variant = scr.new()
			if inst is Node:
				_owned_overlay = inst as Node
				_owned_overlay.name = "AudioSettingsOverlay"
				add_child(_owned_overlay)
				return _owned_overlay
	return null


func _input(event: InputEvent) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_M or kev.keycode == KEY_F10:
			var ov := _get_or_create_audio_overlay()
			if ov != null and ov.has_method("toggle_panel"):
				ov.call("toggle_panel")
				get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_ESCAPE:
			var existing := get_tree().get_nodes_in_group("windbell_audio_overlay")
			for ov in existing:
				if is_instance_valid(ov) and ov.has_method("is_open") and bool(ov.call("is_open")):
					ov.call("close_panel")
					get_viewport().set_input_as_handled()
					return
