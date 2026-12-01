extends R35OutskirtsMonsterManager
class_name R36OutskirtsMonsterManager

## Round 36 Outskirts Monster Manager:
## - Upgrades all spawned field & boss monsters to R36BattleSpriteActor (8-col warm HD-2D sheets)
##   using R36Materials (`get_char_sheet_texture` + `get_battle_sprite_mat`) with safe fallbacks.
## - Exposes combat action, hit-flash, and charge-aura hooks for R36CombatEngine.
## - Elevates and cleanly fades crown/status labels during Chain Attack cinema so labels
##   never clash with telegraph warnings, Cut-in banners, or oversized damage popups.

const R36_CHARS_DIR: String = "res://assets/round36_battle_cinema/sprites/chars"
const R36_BATTLE_ACTOR_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_battle_sprite_actor.gd"
const R36_BATTLE_SPRITE_SHADER_PATH: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader"

var _r36_tex_cache: Dictionary = {}
var _r36_actor_script_loaded: bool = false
var _r36_actor_script: GDScript = null
var _r36_battle_shader_loaded: bool = false
var _r36_battle_shader: Shader = null
var _cinema_badge_hidden: bool = false


func setup(
	actors_root: Node3D,
	mats: R34Materials,
	player_ctrl: Node,
	outskirts_builder: Node,
	ui_hud: Node
) -> void:
	_cinema_badge_hidden = false
	super.setup(actors_root, mats, player_ctrl, outskirts_builder, ui_hud)


func _ensure_r36_actor_script() -> GDScript:
	if not _r36_actor_script_loaded:
		_r36_actor_script_loaded = true
		if ResourceLoader.exists(R36_BATTLE_ACTOR_SCRIPT_PATH):
			_r36_actor_script = ResourceLoader.load(R36_BATTLE_ACTOR_SCRIPT_PATH) as GDScript
	return _r36_actor_script


func _make_r36_monster_actor() -> R25HD2DSpriteActor:
	var scr: GDScript = _ensure_r36_actor_script()
	if scr != null:
		var inst: Variant = scr.new()
		if inst is R25HD2DSpriteActor:
			return inst as R25HD2DSpriteActor
	return R25HD2DSpriteActor.new()


func _resolve_monster_texture(kind: String) -> Texture2D:
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_mat: Variant = _mats.call("get_char_sheet_texture", kind)
		if t_mat is Texture2D:
			var t2d: Texture2D = t_mat as Texture2D
			if not t2d.has_mipmaps():
				return t2d

	if _r36_tex_cache.has(kind):
		return _r36_tex_cache[kind] as Texture2D

	var res_36: String = R36_CHARS_DIR.path_join(kind + "_sheet.png")
	var abs_36: String = ProjectSettings.globalize_path(res_36)
	if FileAccess.file_exists(abs_36):
		var img: Image = Image.load_from_file(abs_36)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.has_mipmaps():
				img.clear_mipmaps()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			var tex36: ImageTexture = ImageTexture.create_from_image(img)
			tex36.set_meta("r36_tex_path", res_36)
			_r36_tex_cache[kind] = tex36
			return tex36
	elif ResourceLoader.exists(res_36):
		var r36: Resource = ResourceLoader.load(res_36)
		if r36 is Texture2D:
			var tr36: Texture2D = r36 as Texture2D
			if not tr36.has_mipmaps():
				_r36_tex_cache[kind] = tr36
				return tr36
			var src_img: Image = tr36.get_image()
			if src_img != null and not src_img.is_empty():
				var clean: Image = src_img.duplicate() as Image
				clean.clear_mipmaps()
				var tex_clean: ImageTexture = ImageTexture.create_from_image(clean)
				tex_clean.set_meta("r36_tex_path", res_36)
				_r36_tex_cache[kind] = tex_clean
				return tex_clean

	return super._resolve_monster_texture(kind)


func _resolve_r36_battle_mat(tex: Texture2D) -> ShaderMaterial:
	if _mats != null and _mats.has_method("get_battle_sprite_mat"):
		var m_v: Variant = _mats.call("get_battle_sprite_mat", tex)
		if m_v is ShaderMaterial:
			return m_v as ShaderMaterial

	if not _r36_battle_shader_loaded:
		_r36_battle_shader_loaded = true
		if ResourceLoader.exists(R36_BATTLE_SPRITE_SHADER_PATH):
			_r36_battle_shader = ResourceLoader.load(R36_BATTLE_SPRITE_SHADER_PATH) as Shader
	if _r36_battle_shader != null:
		var sm: ShaderMaterial = ShaderMaterial.new()
		sm.shader = _r36_battle_shader
		if tex != null:
			sm.set_shader_parameter("sprite_tex", tex)
		return sm

	return _resolve_base_sprite_mat(tex)


func _spawn_monster(spec: Dictionary, idx: int) -> void:
	super._spawn_monster(spec, idx)
	if _monsters.is_empty():
		return
	var m: Dictionary = _monsters[_monsters.size() - 1]
	var root: Node3D = m.get("root", null) as Node3D
	if root == null or not is_instance_valid(root):
		return

	var kind: String = str(m.get("kind", "mon_slime"))
	var is_unique: bool = bool(m.get("is_unique", false))
	var scfg: Dictionary = R35_SPECIES_CONFIG.get(kind, R35_SPECIES_CONFIG["mon_slime"]) as Dictionary
	var target_h: float = float(scfg.get("target_height_m", 1.05))
	var fallback_px_h: int = int(scfg.get("fallback_px_h", 47))
	var shadow_radius: float = float(scfg.get("shadow_radius", 0.44))

	var tex: Texture2D = _resolve_monster_texture(kind)
	var base_mat: ShaderMaterial = _resolve_r36_battle_mat(tex)
	var span: Dictionary = _measure_cell_visual_span(tex, fallback_px_h)
	var px_h: int = int(span.get("px_h", fallback_px_h))
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.013, 0.034)
	var visual_h: float = float(px_h) * px_size_m
	var cols_cnt: int = 8 if (tex != null and tex.get_width() >= 700) else 6

	var old_actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
	var prev_facing: Vector3 = m.get("facing", Vector3(0.0, 0.0, 1.0)) as Vector3
	if old_actor != null and is_instance_valid(old_actor):
		prev_facing = old_actor.facing_dir
		root.remove_child(old_actor)
		old_actor.queue_free()

	var actor: R25HD2DSpriteActor = _make_r36_monster_actor()
	actor.name = "Actor_%s" % str(m.get("id", "mon"))
	actor.setup_character(kind, tex, base_mat, {
		"cols": cols_cnt,
		"rows": 4,
		"cell_px": Vector2i(96, 96),
		"foot_anchor_y_px": float(span.get("foot_y", 94.0)),
		"world_pixel_size_m": px_size_m,
		"shadow_radius": shadow_radius,
		"auto_ground_foot": true,
		"enable_prompt_badge": true,
		"billboard_y": true,
	})
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", visual_h)
	actor.set_facing_dir(prev_facing)
	actor.set_motion_state("idle", Vector3.ZERO)
	root.add_child(actor)

	m["actor"] = actor
	m["visual_h"] = visual_h

	var pbadge: Variant = actor.get("_prompt_badge")
	if pbadge is Label3D and is_instance_valid(pbadge as Label3D):
		(pbadge as Label3D).position.y = visual_h + (0.64 if is_unique else 0.34)

	var crown_badge: Label3D = m.get("crown_badge", null) as Label3D
	if crown_badge != null and is_instance_valid(crown_badge):
		crown_badge.font_size = 22
		crown_badge.position = Vector3(0.0, visual_h + 0.38, 0.0)
		crown_badge.modulate = Color("#FFE37A")
		crown_badge.outline_size = 9

	var status_badge: Label3D = m.get("status_badge", null) as Label3D
	if status_badge != null and is_instance_valid(status_badge):
		status_badge.position = Vector3(0.0, visual_h + (0.74 if is_unique else 0.42), 0.0)


func get_monster_actor(mid: String) -> R25HD2DSpriteActor:
	if not _monster_by_id.has(mid):
		return null
	var m: Dictionary = _monster_by_id[mid] as Dictionary
	var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
	return actor if (actor != null and is_instance_valid(actor)) else null


func play_monster_combat_action(
	mid: String,
	action_type: String,
	toward_dir: Vector3 = Vector3.ZERO,
	duration: float = 0.42
) -> void:
	var actor: R25HD2DSpriteActor = get_monster_actor(mid)
	if actor == null:
		return
	if actor.has_method("play_combat_action"):
		actor.call("play_combat_action", action_type, toward_dir, duration)
	elif toward_dir.length_squared() > 0.001:
		actor.set_facing_dir(toward_dir)
		actor.trigger_speech_bounce()


func trigger_monster_hit_flash(
	mid: String,
	col: Color = Color(1.0, 0.94, 0.78),
	duration: float = 0.16
) -> void:
	var actor: R25HD2DSpriteActor = get_monster_actor(mid)
	if actor == null:
		return
	if actor.has_method("trigger_hit_flash"):
		actor.call("trigger_hit_flash", col, duration)


func set_monster_charge_aura(
	mid: String,
	active: bool,
	col: Color = Color(0.32, 0.95, 1.0),
	intensity: float = 0.85
) -> void:
	var actor: R25HD2DSpriteActor = get_monster_actor(mid)
	if actor == null:
		return
	if actor.has_method("set_charge_aura"):
		actor.call("set_charge_aura", active, col, intensity)


func set_cinema_badge_fade(cinema_active: bool) -> void:
	_cinema_badge_hidden = cinema_active
	for m: Dictionary in _r35_all_monsters:
		_sync_r36_badge_state(m)


func set_all_badges_visible(vis: bool) -> void:
	for m: Dictionary in _r35_all_monsters:
		for bk: String in ["crown_badge", "status_badge"]:
			var b: Label3D = m.get(bk, null) as Label3D
			if b != null and is_instance_valid(b):
				b.visible = vis
		var act: Variant = m.get("actor", null)
		if act is Object and is_instance_valid(act as Object):
			var pb: Variant = (act as Object).get("_prompt_badge")
			if pb is Label3D and is_instance_valid(pb as Label3D):
				(pb as Label3D).visible = vis
	if vis:
		for m2: Dictionary in _r35_all_monsters:
			_sync_r36_badge_state(m2)


func set_combat_engaged_monsters(ids: Array[String]) -> void:
	super.set_combat_engaged_monsters(ids)
	for m: Dictionary in _r35_all_monsters:
		_sync_r36_badge_state(m)
		if not bool(m.get("in_combat", false)):
			var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
			if actor != null and is_instance_valid(actor) and actor.has_method("set_charge_aura"):
				actor.call("set_charge_aura", false, Color.WHITE, 0.0)


func clear_combat_engaged_monsters() -> void:
	_cinema_badge_hidden = false
	super.clear_combat_engaged_monsters()


func _sync_r36_badge_state(m: Dictionary) -> void:
	var visual_h: float = float(m.get("visual_h", 1.5))
	var in_cmb: bool = bool(m.get("in_combat", false))
	var crown_badge: Label3D = m.get("crown_badge", null) as Label3D
	if crown_badge != null and is_instance_valid(crown_badge):
		crown_badge.position.y = visual_h + (0.32 if in_cmb else 0.25)
		if _cinema_badge_hidden and in_cmb:
			crown_badge.visible = false
			crown_badge.modulate.a = 0.0
		elif in_cmb:
			crown_badge.visible = true
			crown_badge.modulate = Color(1.0, 0.89, 0.48, 0.72)
		else:
			crown_badge.visible = true
			crown_badge.modulate = Color(1.0, 0.89, 0.48, 1.0)
	var status_badge: Label3D = m.get("status_badge", null) as Label3D
	if status_badge != null and is_instance_valid(status_badge) and _cinema_badge_hidden:
		status_badge.visible = false
