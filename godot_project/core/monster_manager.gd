extends Node
class_name MonsterManager

## Unified World Field Monster Ecology & Live Combat Bridge (flattened from R34 -> R40).
## - Spawns all 36 patrolling HD-2D field & boss monsters across:
##     * 10x North Outskirts (slimes, wolves, skeletons, Lv.9 Unique Ruin Knight)
##     * 7x Emerald Highlands (boars, wind hawks, Lv.13 Unique Cliff Golem)
##     * 9x South Bay Archipelago (coral crabs, tide jellies, reef sirens, Lv.15 Tide Leviathan)
##     * 10x Chapter 1 East Trade Road & West Forest / Old Mill (bandits, boss, stalkers, Siphon Golem)
## - Uses `BattleSpriteActor` bound to `r39_hd2d_sprite.gdshader` with zero solid colliders.
## - Runs patrol -> alert (!) -> chase -> return (?) -> cooldown AI and live combat pose bridge.

signal encounter_triggered(info: Dictionary)

const Spawns := preload("res://core/monster_spawns.gd")
const COMBAT_BADGE_SUPPRESS_RADIUS_M: float = 32.0
const FAR_BADGE_HIDE_DIST_M: float = 26.0

var r35_live_combat_bridge: bool = true
var active_combat_ids: Array[String] = []

var _actors_root: Node3D = null
var _mats: Materials = null
var _player_ctrl: Node = null
var _outskirts_builder: Node = null
var _south_bay_builder: Node = null
var _ch1_world_builder: Node = null
var _ui_hud: Node = null

var _monsters: Array[Dictionary] = []
var _r35_all_monsters: Array[Dictionary] = []
var _monster_by_id: Dictionary = {}
var _alert_count: int = 0
var _encounter_count: int = 0
var _physics_synced: bool = false
var _last_player_pos: Vector3 = Vector3(0.0, 9.0, 0.0)
var _post_combat_grace_sec: float = 0.0
var _cinema_badge_hidden: bool = false

var _badge_font: Font = null
var _tex_cache: Dictionary = {}
var _sprite_shader_loaded: bool = false
var _sprite_shader: Shader = null
var _fallback_shader_mat: ShaderMaterial = null

var _ray_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _shape_q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _probe_sphere: SphereShape3D = SphereShape3D.new()


func _init() -> void:
	_probe_sphere.radius = 0.34
	_shape_q.shape = _probe_sphere
	_shape_q.collision_mask = Spawns.LAYER_SOLID | Spawns.LAYER_GUARDRAIL
	_shape_q.collide_with_areas = false
	_shape_q.collide_with_bodies = true
	_ray_q.collision_mask = Spawns.LAYER_WALKABLE
	_ray_q.collide_with_areas = false
	_ray_q.collide_with_bodies = true
	_ray_q.hit_from_inside = false


func set_south_bay_builder(sb_builder: Node) -> void:
	_south_bay_builder = sb_builder


func set_ch1_world_builder(builder: Node) -> void:
	_ch1_world_builder = builder
	for m: Dictionary in _r35_all_monsters:
		if not Spawns.R40_CH1_SPECIES_CONFIG.has(str(m.get("kind", ""))):
			continue
		var wps: Array[Vector3] = m.get("waypoints", []) as Array[Vector3]
		var sum_p: Vector3 = Vector3.ZERO
		for wi: int in range(wps.size()):
			var wp: Vector3 = wps[wi]
			var wy: float = _sample_analytic_ground_y(wp.x, wp.z, float(m.get("home_y", 9.0)))
			wps[wi] = Vector3(wp.x, wy, wp.z)
			sum_p += wps[wi]
		if not wps.is_empty():
			var c: Vector3 = sum_p / float(wps.size())
			c.y = _sample_analytic_ground_y(c.x, c.z, float(m.get("home_y", 9.0)))
			m["home_centroid"] = c
			m["home_y"] = wps[0].y
			m["home_spawn_pos"] = wps[0]
			m["pos"] = wps[0]
			var rn: Node3D = m.get("root", null) as Node3D
			if rn != null and is_instance_valid(rn):
				rn.position = wps[0]


func setup(
	actors_root: Node3D,
	mats: Materials,
	player_ctrl: Node,
	outskirts_builder: Node,
	ui_hud: Node
) -> void:
	active_combat_ids.clear()
	_r35_all_monsters.clear()
	_post_combat_grace_sec = 0.0
	_cinema_badge_hidden = false
	_clear_monsters()

	_actors_root = actors_root
	_mats = mats
	_player_ctrl = player_ctrl
	_outskirts_builder = outskirts_builder
	_ui_hud = ui_hud
	_alert_count = 0
	_encounter_count = 0
	_physics_synced = false

	if _actors_root == null:
		return

	_ensure_badge_font()

	var all_specs: Array[Dictionary] = Spawns.get_all_spawn_specs()
	for si: int in range(all_specs.size()):
		_spawn_monster(all_specs[si], si)

	_r35_all_monsters = _monsters.duplicate()
	_configure_all_monster_perf_lod()
	_register_all_monsters_with_player_ctrl()


func _clear_monsters() -> void:
	for m: Dictionary in _monsters:
		var rn: Variant = m.get("root", null)
		if rn is Node3D and is_instance_valid(rn as Node3D):
			var n: Node3D = rn as Node3D
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
	_monsters.clear()
	_monster_by_id.clear()


func _ensure_badge_font() -> void:
	if _badge_font != null:
		return
	if ResourceLoader.exists(Spawns.FONT_BADGE_PATH):
		_badge_font = ResourceLoader.load(Spawns.FONT_BADGE_PATH) as Font
	if _badge_font == null:
		var abs_p: String = ProjectSettings.globalize_path(Spawns.FONT_BADGE_PATH)
		if FileAccess.file_exists(abs_p):
			var ff: FontFile = FontFile.new()
			if ff.load_dynamic_font(abs_p) == OK:
				_badge_font = ff


func _apply_monster_perf_flags(actor_n: Node) -> void:
	if actor_n == null or not is_instance_valid(actor_n):
		return
	if actor_n.has_method("set_silhouette_config"):
		actor_n.call("set_silhouette_config", false, Color.TRANSPARENT, Color.TRANSPARENT)
	if actor_n.has_method("set_relief_depth_enabled"):
		actor_n.call("set_relief_depth_enabled", false)


func _configure_all_monster_perf_lod() -> void:
	for m_v: Dictionary in _r35_all_monsters:
		var actor_v: Variant = m_v.get("actor", null)
		if actor_v is Node:
			_apply_monster_perf_flags(actor_v as Node)


func _register_all_monsters_with_player_ctrl() -> void:
	for m: Dictionary in _r35_all_monsters:
		var actor: Node = m.get("actor", null) as Node
		if actor == null or not is_instance_valid(actor):
			continue
		if actor.has_method("set_silhouette_config"):
			var is_u: bool = bool(m.get("is_unique", false))
			var fill_c: Color = Color(0.98, 0.34, 0.24, 0.28)
			var rim_c: Color = Color(1.0, 0.64, 0.38, 0.82)
			actor.call("set_silhouette_config", is_u, fill_c, rim_c)
		if _player_ctrl != null and _player_ctrl.has_method("register_external_tilt_actor"):
			_player_ctrl.call("register_external_tilt_actor", actor)


func _get_species_config(kind: String) -> Dictionary:
	return Spawns.get_species_config(kind)


func _load_mip0_tex_from_dir(dir_path: String, sheet_key: String) -> Texture2D:
	var res_path: String = dir_path.path_join(sheet_key + "_sheet.png")
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.has_mipmaps():
				img.clear_mipmaps()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			var itex: ImageTexture = ImageTexture.create_from_image(img)
			itex.set_meta("tex_path", res_path)
			return itex
	elif ResourceLoader.exists(res_path):
		var r: Resource = ResourceLoader.load(res_path)
		if r is Texture2D:
			var tr: Texture2D = r as Texture2D
			if not tr.has_mipmaps():
				return tr
			var src_img: Image = tr.get_image()
			if src_img != null and not src_img.is_empty():
				var clean: Image = src_img.duplicate() as Image
				clean.clear_mipmaps()
				var tex_clean: ImageTexture = ImageTexture.create_from_image(clean)
				tex_clean.set_meta("tex_path", res_path)
				return tex_clean
	return null


func _resolve_monster_texture(kind: String) -> Texture2D:
	var sheet_key: String = kind
	if Spawns.R40_CH1_SPECIES_CONFIG.has(kind):
		sheet_key = str((Spawns.R40_CH1_SPECIES_CONFIG[kind] as Dictionary).get("sheet_key", kind))

	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_mat: Variant = _mats.call("get_char_sheet_texture", sheet_key)
		if t_mat is Texture2D:
			var t2d: Texture2D = t_mat as Texture2D
			if not t2d.has_mipmaps():
				return t2d

	if _tex_cache.has(sheet_key):
		return _tex_cache[sheet_key] as Texture2D

	var search_dirs: Array[String] = []
	if Spawns.R40_CH1_SPECIES_CONFIG.has(kind):
		search_dirs.append(Spawns.R41_MONSTERS_DIR)
		search_dirs.append(Spawns.R40_CH1_MONSTERS_DIR)
	search_dirs.append(Spawns.R38_SOUTH_CHARS_DIR)
	search_dirs.append(Spawns.R37_CHARS_DIR)
	search_dirs.append(Spawns.R36_CHARS_DIR)
	search_dirs.append(Spawns.R35_CHARS_DIR)
	search_dirs.append(Spawns.R34_CHARS_DIR)

	for dir_p: String in search_dirs:
		var tex: Texture2D = _load_mip0_tex_from_dir(dir_p, sheet_key)
		if tex != null:
			_tex_cache[sheet_key] = tex
			return tex
	return null


func _resolve_battle_mat(tex: Texture2D) -> ShaderMaterial:
	if _mats != null and _mats.has_method("get_battle_sprite_mat"):
		var m_v: Variant = _mats.call("get_battle_sprite_mat", tex)
		if m_v is ShaderMaterial:
			return m_v as ShaderMaterial

	if not _sprite_shader_loaded:
		_sprite_shader_loaded = true
		for sh_path: String in [
			Spawns.R40_SPRITE_SHADER_PATH,
			Spawns.R39_SPRITE_SHADER_PATH,
			Spawns.R38_BATTLE_SPRITE_SHADER_PATH,
			Spawns.R36_BATTLE_SPRITE_SHADER_PATH,
		]:
			if ResourceLoader.exists(sh_path):
				_sprite_shader = ResourceLoader.load(sh_path) as Shader
				if _sprite_shader != null:
					break
	if _sprite_shader != null:
		var sm: ShaderMaterial = ShaderMaterial.new()
		sm.shader = _sprite_shader
		if tex != null:
			sm.set_shader_parameter("sprite_tex", tex)
		return sm

	if _mats != null and _mats.has_method("make_sprite_shader_mat"):
		var m: ShaderMaterial = _mats.call("make_sprite_shader_mat", tex, 6, 4, 0.0) as ShaderMaterial
		if m != null:
			return m

	if _fallback_shader_mat == null:
		var sh: Shader = ResourceLoader.load(Spawns.SHADER_R30_SPRITE) as Shader
		_fallback_shader_mat = ShaderMaterial.new()
		if sh != null:
			_fallback_shader_mat.shader = sh
		_fallback_shader_mat.set_shader_parameter("hframes", 6)
		_fallback_shader_mat.set_shader_parameter("vframes", 4)
		_fallback_shader_mat.set_shader_parameter("billboard_y", true)
		_fallback_shader_mat.set_shader_parameter("alpha_scissor", 0.5)
		_fallback_shader_mat.set_shader_parameter("backlight_wrap", 0.10)
		_fallback_shader_mat.set_shader_parameter("rim_strength", 0.10)
		_fallback_shader_mat.set_shader_parameter("ambient_lift", 0.0)
	return _fallback_shader_mat


func _sample_analytic_ground_y(wx: float, wz: float, fallback_y: float) -> float:
	if wx <= -241.5 and absf(wz) <= 48.0:
		if _ch1_world_builder != null and _ch1_world_builder.has_method("sample_ground_y"):
			var y_v: Variant = _ch1_world_builder.call("sample_ground_y", wx, wz)
			if y_v is float or y_v is int:
				var sy: float = float(y_v)
				if is_finite(sy):
					return sy
		if Vector2(wx + 304.0, wz).length() <= 18.08:
			return 9.028
		if wx >= -287.0 and absf(wz) <= 5.52:
			return 9.025
		if wx >= -336.15 and absf(wz) <= 44.15:
			return 9.0
	if wx >= 91.5 and wx <= 245.0 and absf(wz) <= 38.0:
		return 9.025 if absf(wz) <= 6.0 else 9.0
	if wx <= -91.5 and wx >= -242.05 and absf(wz) <= 38.0:
		return 9.025 if absf(wz) <= 6.0 else 9.0
	if wz > 115.0 and _south_bay_builder != null and _south_bay_builder.has_method("sample_ground_y"):
		var y_v2: Variant = _south_bay_builder.call("sample_ground_y", wx, wz)
		if y_v2 is float or y_v2 is int:
			var sy2: float = float(y_v2)
			if is_finite(sy2):
				return sy2
	if _outskirts_builder != null and _outskirts_builder.has_method("sample_ground_y"):
		var y_v3: Variant = _outskirts_builder.call("sample_ground_y", wx, wz)
		if y_v3 is float or y_v3 is int:
			var sy3: float = float(y_v3)
			if is_finite(sy3):
				return sy3
	return fallback_y


func _resolve_ground_y(wx: float, wz: float, ref_y: float, use_physics: bool) -> float:
	var sy: float = _sample_analytic_ground_y(wx, wz, ref_y)
	if not use_physics or _actors_root == null or not _actors_root.is_inside_tree():
		return sy
	var world: World3D = _actors_root.get_world_3d()
	if world == null or world.direct_space_state == null:
		return sy
	_ray_q.from = Vector3(wx, sy + 1.15, wz)
	_ray_q.to = Vector3(wx, sy - 1.25, wz)
	_ray_q.exclude = []
	var hit: Dictionary = world.direct_space_state.intersect_ray(_ray_q)
	if not hit.is_empty():
		var hy: float = float((hit["position"] as Vector3).y)
		if absf(hy - sy) <= 0.45:
			return hy
	return sy


func _spawn_monster(spec: Dictionary, idx: int) -> void:
	var kind: String = str(spec.get("kind", "mon_slime"))
	var is_r40: bool = Spawns.R40_CH1_SPECIES_CONFIG.has(kind)
	var is_r38: bool = Spawns.R38_SOUTH_SPECIES_CONFIG.has(kind)
	var is_r37: bool = Spawns.R37_SPECIES_CONFIG.has(kind)

	var mid: String = str(spec.get("id", "monster_%d" % idx))
	var level: int = int(spec.get("level", 2))
	var zone_zh: String = str(spec.get("zone_zh", "晨风北郊"))
	var home_y: float = float(spec.get("home_y", 9.0))
	var scfg: Dictionary = _get_species_config(kind)
	var name_zh: String = str(scfg.get("name_zh", "北郊魔物"))
	var title_zh: String = str(scfg.get("title_zh", ""))
	var is_unique: bool = bool(spec.get("is_unique", scfg.get("is_unique", false)))
	var target_h: float = float(scfg.get("target_height_m", 1.25))
	var fallback_px_h: int = int(scfg.get("fallback_px_h", 56))
	var shadow_radius: float = float(scfg.get("shadow_radius", 0.46))
	if kind == "mon_siphon_golem":
		shadow_radius = maxf(shadow_radius, 1.85)

	var raw_wps: Array = spec.get("waypoints", []) as Array
	var wps: Array[Vector3] = []
	var centroid: Vector3 = Vector3.ZERO
	if mid == "bandit_east_3":
		raw_wps = [
			Vector3(176.5, 9.025, -3.2),
			Vector3(184.0, 9.025, -4.2),
			Vector3(181.0, 9.025, -1.8),
		]
	for wp_v: Variant in raw_wps:
		if wp_v is Vector3:
			var wp: Vector3 = wp_v as Vector3
			var wy: float = _sample_analytic_ground_y(wp.x, wp.z, home_y)
			var snapped: Vector3 = Vector3(wp.x, wy, wp.z)
			wps.append(snapped)
			centroid += snapped
	if wps.is_empty():
		var fb: Vector3 = Vector3(0.0, home_y, -195.0)
		wps.append(fb)
		centroid = fb
	else:
		centroid /= float(wps.size())

	var spawn_pos: Vector3 = wps[0]
	var actual_home_y: float = _sample_analytic_ground_y(centroid.x, centroid.z, home_y)
	centroid.y = actual_home_y

	var root: Node3D = Node3D.new()
	root.name = "Monster_%s" % mid
	root.position = spawn_pos
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_actors_root.add_child(root)

	var tex: Texture2D = _resolve_monster_texture(kind)
	var base_mat: ShaderMaterial = _resolve_battle_mat(tex)
	var span: Dictionary = Spawns.measure_cell_visual_span(tex, fallback_px_h)
	var px_h: int = int(span.get("px_h", fallback_px_h))
	var cell_w: int = int(span.get("cell_w", 96))
	var cell_h: int = int(span.get("cell_h", 96))
	var max_px_size: float = 0.068 if (is_r38 or is_r40) else (0.036 if is_r37 else 0.034)
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.013, max_px_size)
	var visual_h: float = float(px_h) * px_size_m
	var default_cols: int = (8 if (tex == null or tex.get_width() >= 700) else 6) if (is_r37 or is_r38 or is_r40) else (8 if (tex != null and tex.get_width() >= 700) else 6)
	var cols_cnt: int = int(span.get("cols", default_cols)) if tex != null else default_cols
	var foot_anchor: float = float(span.get("foot_y", float(cell_h) * (92.0 / 96.0 if is_r40 else (93.0 / 96.0 if is_r38 else 94.0 / 96.0))))
	if is_r38 and kind == "mon_tide_jelly":
		foot_anchor = 92.0

	var actor: BattleSpriteActor = BattleSpriteActor.new()
	actor.name = "Actor_%s" % mid
	actor.setup_character(kind, tex, base_mat, {
		"cols": cols_cnt,
		"rows": 4,
		"cell_px": Vector2i(cell_w, cell_h),
		"foot_anchor_y_px": foot_anchor,
		"world_pixel_size_m": px_size_m,
		"shadow_radius": shadow_radius,
		"auto_ground_foot": true,
		"enable_prompt_badge": true,
		"billboard_y": true,
	})
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", visual_h)
	actor.apply_r39_contact_shadow()
	if is_r40:
		_apply_monster_perf_flags(actor)
	root.add_child(actor)

	var pbadge: Variant = actor.get("_prompt_badge")
	if pbadge is Label3D and is_instance_valid(pbadge as Label3D):
		(pbadge as Label3D).position.y = visual_h + (0.68 if is_unique else 0.34)

	var crown_badge: Label3D = null
	if is_unique:
		crown_badge = Label3D.new()
		crown_badge.name = "CrownBadge"
		if is_r40:
			crown_badge.text = ("%s Lv.%d" % ["[第一章首领]" if kind == "mon_siphon_golem" else "[冠名精英]", level])
		elif is_r38:
			crown_badge.text = "[海域霸主] Lv.%d" % level
		else:
			crown_badge.text = "[冠名精英] Lv.%d" % level
		crown_badge.font_size = 22
		crown_badge.pixel_size = 0.011
		crown_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		crown_badge.modulate = Color("#FFE37A")
		crown_badge.outline_modulate = Color(0.05, 0.06, 0.10, 0.96)
		crown_badge.outline_size = 10
		crown_badge.render_priority = 4
		crown_badge.outline_render_priority = 3
		crown_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crown_badge.no_depth_test = false
		if _badge_font != null:
			crown_badge.font = _badge_font
		crown_badge.position = Vector3(0.0, visual_h + 0.34, 0.0)
		crown_badge.visible = true
		root.add_child(crown_badge)

	var status_badge: Label3D = Label3D.new()
	status_badge.name = "StatusBadge"
	status_badge.text = "!"
	status_badge.font_size = 40
	status_badge.pixel_size = 0.0135
	status_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	status_badge.modulate = Color("#FF4A22")
	status_badge.outline_modulate = Color("#240C06")
	status_badge.outline_size = 12
	status_badge.render_priority = 4
	status_badge.outline_render_priority = 3
	status_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	status_badge.no_depth_test = false
	if _badge_font != null:
		status_badge.font = _badge_font
	status_badge.position = Vector3(0.0, visual_h + (0.88 if is_unique else 0.42), 0.0)
	status_badge.visible = false
	root.add_child(status_badge)

	if kind == "mon_siphon_golem":
		_attach_boss_wind_aura_ring(root, shadow_radius)

	var fb_dir: Vector3 = Vector3(1.0, 0.0, 0.0) if is_r40 else (Vector3(0.0, 0.0, -1.0) if is_r38 else Vector3(0.0, 0.0, 1.0))
	var init_dir: Vector3 = (wps[1] - wps[0]) if wps.size() > 1 else fb_dir
	init_dir.y = 0.0
	if init_dir.length_squared() < 0.001:
		init_dir = fb_dir
	else:
		init_dir = init_dir.normalized()
	actor.set_facing_dir(init_dir)
	actor.set_motion_state("idle", Vector3.ZERO)

	var seed_off: int = 23 if is_r40 else (19 if is_r38 else 13)
	var entry: Dictionary = {
		"id": mid,
		"kind": kind,
		"name_zh": name_zh,
		"title_zh": title_zh,
		"is_unique": is_unique,
		"level": level,
		"zone_zh": zone_zh,
		"lore": str(scfg.get("lore", "")),
		"root": root,
		"node": root,
		"actor": actor,
		"badge": status_badge,
		"badge_node": status_badge,
		"badge_lbl": status_badge,
		"status_badge": status_badge,
		"crown_badge": crown_badge,
		"visual_h": visual_h,
		"target_h_m": target_h,
		"waypoints": wps,
		"wp_idx": 1 % wps.size(),
		"home_centroid": centroid,
		"home_y": actual_home_y,
		"home_spawn_pos": spawn_pos,
		"pos": spawn_pos,
		"facing": init_dir,
		"state": "patrol",
		"state_timer": 0.0,
		"idle_pause_timer": 0.25 + 0.20 * float(idx % 3),
		"question_timer": 0.0,
		"return_grace_timer": 0.0,
		"blocked_timer": 0.0,
		"chase_blocked_timer": 0.0,
		"recoil_from": spawn_pos,
		"recoil_to": spawn_pos,
		"recoil_elapsed": 0.0,
		"patrol_speed": float(scfg.get("patrol_speed", 1.5)),
		"chase_speed": float(scfg.get("chase_speed", 2.6)),
		"return_speed": float(scfg.get("return_speed", 2.1)),
		"alert_radius": float(scfg.get("alert_radius", Spawns.R35_ALERT_RADIUS_BY_KIND.get(kind, 5.2))),
		"idle_min": float(scfg.get("idle_min", 0.8)),
		"idle_max": float(scfg.get("idle_max", 1.4)),
		"rng_seed": idx * 97 + seed_off,
		"defeated": false,
		"respawn_timer": 0.0,
		"in_combat": false,
		"tint": Color.WHITE,
	}
	_monsters.append(entry)
	_monster_by_id[mid] = entry


func _sync_waypoints_with_physics() -> void:
	if _actors_root == null or not _actors_root.is_inside_tree():
		return
	var world: World3D = _actors_root.get_world_3d()
	if world == null or world.direct_space_state == null:
		return
	for m: Dictionary in _monsters:
		var home_y: float = float(m["home_y"])
		var wps: Array[Vector3] = m["waypoints"] as Array[Vector3]
		var is_south: bool = (not wps.is_empty() and wps[0].z > 120.0)
		var min_floor: float = Spawns.R38_SOUTH_FLOOR_MIN_Y if is_south else Spawns.BROOK_FLOOR_MIN_Y
		var sum_p: Vector3 = Vector3.ZERO
		for wi: int in range(wps.size()):
			var wp: Vector3 = wps[wi]
			var wy: float = _resolve_ground_y(wp.x, wp.z, home_y, true)
			if absf(wy - home_y) <= Spawns.MAX_TERRACE_DELTA_M and wy >= min_floor:
				wps[wi] = Vector3(wp.x, wy, wp.z)
			sum_p += wps[wi]
		if not wps.is_empty():
			var c: Vector3 = sum_p / float(wps.size())
			c.y = _resolve_ground_y(c.x, c.z, home_y, true)
			m["home_centroid"] = c
			m["home_y"] = wps[0].y
		var cur_p: Vector3 = m["pos"] as Vector3
		var cy: float = _resolve_ground_y(cur_p.x, cur_p.z, float(m["home_y"]), true)
		if absf(cy - float(m["home_y"])) <= Spawns.MAX_TERRACE_DELTA_M and cy >= min_floor:
			cur_p.y = cy
			m["pos"] = cur_p
			var rn: Node3D = m["root"] as Node3D
			if rn != null and is_instance_valid(rn):
				rn.position = cur_p
	_physics_synced = true


func _check_step_physics_and_crowding(m: Dictionary, cand_x: float, cand_z: float, min_floor_y: float, use_physics: bool) -> Dictionary:
	var home_y: float = float(m["home_y"])
	var cand_y: float = _resolve_ground_y(cand_x, cand_z, home_y, use_physics)
	if absf(cand_y - home_y) > Spawns.MAX_TERRACE_DELTA_M or cand_y < min_floor_y:
		return {"ok": false}
	var cpos: Vector3 = Vector3(cand_x, cand_y, cand_z)
	if use_physics and _actors_root != null and _actors_root.is_inside_tree():
		var world: World3D = _actors_root.get_world_3d()
		if world != null and world.direct_space_state != null:
			_shape_q.transform = Transform3D(Basis.IDENTITY, cpos + Vector3(0.0, 0.62, 0.0))
			_shape_q.exclude = []
			if not world.direct_space_state.intersect_shape(_shape_q, 1).is_empty():
				return {"ok": false}
	var mid: String = str(m["id"])
	for other: Dictionary in _r35_all_monsters:
		if str(other.get("id", "")) == mid or bool(other.get("defeated", false)):
			continue
		var op: Vector3 = other["pos"] as Vector3
		var d2: float = Vector2(cpos.x - op.x, cpos.z - op.z).length()
		if d2 < 0.95 and absf(cpos.y - op.y) < 1.2:
			return {"ok": false}
	return {"ok": true, "pos": cpos}


func _is_step_valid(m: Dictionary, cand_x: float, cand_z: float, use_physics: bool) -> Dictionary:
	var hc: Vector3 = m.get("home_centroid", Vector3.ZERO) as Vector3
	var is_east_ch1: bool = (hc.x >= 95.0 and absf(hc.z) <= 44.0)
	var is_west_ch1: bool = (hc.x <= -95.0 and absf(hc.z) <= 46.0)
	if is_east_ch1 or is_west_ch1:
		if is_east_ch1:
			if cand_x < 104.0 or cand_x > 236.0 or absf(cand_z) > 34.0:
				return {"ok": false}
		else:
			var max_abs_z: float = 40.0 if cand_x < -242.0 else 34.0
			if cand_x < -333.0 or cand_x > -104.0 or absf(cand_z) > max_abs_z:
				return {"ok": false}
		return _check_step_physics_and_crowding(m, cand_x, cand_z, Spawns.BROOK_FLOOR_MIN_Y, use_physics)

	if hc.z > 120.0:
		if cand_x < -91.0 or cand_x > 91.0 or cand_z < Spawns.R38_SOUTH_MIN_Z_BOUND or cand_z > Spawns.R38_SOUTH_MAX_Z_BOUND:
			return {"ok": false}
		return _check_step_physics_and_crowding(m, cand_x, cand_z, Spawns.R38_SOUTH_FLOOR_MIN_Y, use_physics)

	if cand_x < -86.5 or cand_x > 86.5 or cand_z > -155.5 or cand_z < Spawns.R37_MIN_Z_BOUND:
		return {"ok": false}
	var chk: Dictionary = _check_step_physics_and_crowding(m, cand_x, cand_z, Spawns.BROOK_FLOOR_MIN_Y, use_physics)
	if not bool(chk.get("ok", false)):
		return chk
	var cpos: Vector3 = chk["pos"] as Vector3
	if cand_x >= 27.5 and cand_x <= 78.5 and cand_z >= -394.5 and cand_z <= -339.5 and cpos.y < 12.1:
		return {"ok": false}
	return chk


func _try_move_monster(m: Dictionary, desired_dir_xz: Vector2, speed: float, step_dt: float, use_physics: bool) -> Dictionary:
	if desired_dir_xz.length_squared() < 0.0001 or speed <= 0.0:
		return {"moved": false, "pos": m["pos"]}
	var base_dir: Vector2 = desired_dir_xz.normalized()
	var cur_pos: Vector3 = m["pos"] as Vector3
	var dist_step: float = speed * step_dt
	var angles: Array[float] = [0.0, 0.66, -0.66, 1.31, -1.31]
	for ang: float in angles:
		var cand_dir: Vector2 = base_dir.rotated(ang)
		var nx: float = cur_pos.x + cand_dir.x * dist_step
		var nz: float = cur_pos.z + cand_dir.y * dist_step
		var chk: Dictionary = _is_step_valid(m, nx, nz, use_physics)
		if bool(chk.get("ok", false)):
			var np: Vector3 = chk["pos"] as Vector3
			var dir3: Vector3 = Vector3(cand_dir.x, 0.0, cand_dir.y).normalized()
			return {"moved": true, "pos": np, "dir": dir3}
	return {"moved": false, "pos": cur_pos}


func _apply_actor_tint(m: Dictionary, tint: Color) -> void:
	var prev_tint: Color = m.get("tint", Color.WHITE) as Color
	if prev_tint.is_equal_approx(tint):
		return
	m["tint"] = tint
	var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
	if actor == null or not is_instance_valid(actor):
		return
	var mat_v: Variant = actor.get("_mat")
	if mat_v is ShaderMaterial:
		(mat_v as ShaderMaterial).set_shader_parameter("tint", tint)


func _set_monster_state(m: Dictionary, new_state: String) -> void:
	var old_state: String = str(m["state"])
	if old_state == new_state:
		return
	m["state"] = new_state
	m["state_timer"] = 0.0
	m["blocked_timer"] = 0.0
	m["chase_blocked_timer"] = 0.0

	var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
	var badge: Label3D = m.get("badge", null) as Label3D
	var visual_h: float = float(m.get("visual_h", 1.3))

	var suppressed: bool = _is_monster_combat_suppressed(m) or _is_monster_far_hidden(m)
	var is_uniq: bool = bool(m.get("is_unique", false))
	var uniq_off: float = 0.56 if is_uniq else 0.0
	if new_state == "alert":
		_alert_count += 1
		if actor != null:
			actor.set_interact_highlight(false)
			actor.trigger_speech_bounce()
			actor.set_motion_state("idle", Vector3.ZERO)
		if badge != null:
			badge.text = "!"
			badge.modulate = Color("#FF4A22")
			badge.outline_modulate = Color("#240C06")
			badge.position = Vector3(0.0, visual_h + (0.88 if is_uniq else 0.32), 0.0)
			badge.scale = Vector3.ONE * 1.32
			badge.visible = not suppressed
	elif new_state == "chase":
		if actor != null:
			actor.set_interact_highlight(false)
		if badge != null:
			badge.text = "!"
			badge.modulate = Color("#FF4A22")
			badge.outline_modulate = Color("#240C06")
			badge.position = Vector3(0.0, visual_h + 0.32 + uniq_off, 0.0)
			badge.scale = Vector3.ONE
			badge.visible = not suppressed
	elif new_state == "return":
		m["question_timer"] = Spawns.RETURN_QUESTION_SEC
		m["return_grace_timer"] = Spawns.RETURN_GRACE_SEC
		if actor != null:
			actor.set_interact_highlight(false)
		if badge != null:
			badge.text = "?"
			badge.modulate = Color("#FFD65A")
			badge.outline_modulate = Color("#2A1806")
			badge.position = Vector3(0.0, visual_h + (0.88 if is_uniq else 0.30), 0.0)
			badge.scale = Vector3.ONE
			badge.visible = not suppressed
	elif new_state == "cooldown":
		if badge != null:
			badge.visible = false
	elif new_state == "patrol":
		m["idle_pause_timer"] = 0.35
		if badge != null:
			badge.visible = false


func _update_badge_anim(m: Dictionary, elapsed: float) -> void:
	_sync_badge_state(m)
	var badge: Label3D = m.get("badge", null) as Label3D
	if badge == null or not is_instance_valid(badge):
		return
	if _is_monster_combat_suppressed(m) or _is_monster_far_hidden(m):
		badge.visible = false
		return
	var st: String = str(m["state"])
	var visual_h: float = float(m.get("visual_h", 1.3))
	var uniq_off: float = 0.56 if bool(m.get("is_unique", false)) else 0.0
	if st == "alert":
		var t: float = clampf(float(m["state_timer"]) / Spawns.ALERT_DURATION_SEC, 0.0, 1.0)
		var pop: float = sin(t * PI)
		badge.visible = true
		badge.position.y = visual_h + 0.32 + uniq_off + pop * 0.22
		badge.scale = Vector3.ONE * (1.0 + 0.42 * pop)
	elif st == "chase":
		badge.visible = true
		badge.position.y = visual_h + 0.32 + uniq_off + sin(elapsed * 8.0) * 0.04
		badge.scale = Vector3.ONE * (1.0 + 0.08 * sin(elapsed * 10.0))
	elif st == "return" and float(m["question_timer"]) > 0.0:
		badge.visible = true
		badge.position.y = visual_h + 0.30 + uniq_off + sin(elapsed * 5.0) * 0.05
		badge.scale = Vector3.ONE
	else:
		badge.visible = false


func _is_player_in_danger_zone(player_pos: Vector3) -> bool:
	if player_pos.z <= Spawns.SAFE_CAMP_MAX_Z:
		return true
	if player_pos.z >= 158.0:
		return true
	if player_pos.x >= 112.0 and absf(player_pos.z) <= 44.0:
		return true
	if player_pos.x <= -112.0 and absf(player_pos.z) <= 46.0:
		return true
	return false


func _should_use_physics(player_pos: Vector3) -> bool:
	if player_pos.z <= Spawns.PHYSICS_ACTIVE_MIN_Z:
		return true
	if player_pos.z >= 115.0:
		return true
	if absf(player_pos.x) >= 92.0 and absf(player_pos.z) <= 48.0:
		return true
	return false


func step(dt: float, elapsed: float, player_pos: Vector3, modal_busy: bool) -> void:
	if _r35_all_monsters.is_empty() and not _monsters.is_empty():
		_r35_all_monsters = _monsters.duplicate()

	_last_player_pos = player_pos
	var step_dt: float = clampf(dt, 0.0, 0.08)
	if step_dt <= 0.0:
		return

	if not _physics_synced:
		_monsters = _r35_all_monsters
		_sync_waypoints_with_physics()

	var use_physics: bool = _should_use_physics(player_pos)
	var player_in_danger_zone: bool = _is_player_in_danger_zone(player_pos)

	var active_patrol_list: Array[Dictionary] = []
	for m: Dictionary in _r35_all_monsters:
		var mid: String = str(m["id"])
		var root: Node3D = m.get("root", null) as Node3D
		var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
		if bool(m.get("defeated", false)):
			var rt: float = float(m.get("respawn_timer", 0.0)) - step_dt
			m["respawn_timer"] = maxf(0.0, rt)
			if rt <= 0.0:
				var sp: Vector3 = m.get("home_spawn_pos", m["pos"]) as Vector3
				sp.y = _resolve_ground_y(sp.x, sp.z, float(m["home_y"]), use_physics)
				m["defeated"] = false
				m["in_combat"] = false
				m["state"] = "patrol"
				m["state_timer"] = 0.0
				m["pos"] = sp
				if root != null and is_instance_valid(root):
					root.position = sp
					root.visible = true
				if actor != null and is_instance_valid(actor):
					actor.set_motion_state("idle", Vector3.ZERO)
					actor.set_interact_highlight(false)
				_apply_actor_tint(m, Color.WHITE)
				active_patrol_list.append(m)
			else:
				if root != null and is_instance_valid(root) and root.visible:
					root.visible = false
			continue

		if bool(m.get("in_combat", false)) or (mid in active_combat_ids):
			continue

		active_patrol_list.append(m)

	var any_in_combat: bool = not active_combat_ids.is_empty()
	var effective_modal_busy: bool = modal_busy or any_in_combat
	if not effective_modal_busy and _post_combat_grace_sec > 0.0:
		_post_combat_grace_sec = maxf(0.0, _post_combat_grace_sec - step_dt)
	var grace_active: bool = (_post_combat_grace_sec > 0.0)

	_monsters = active_patrol_list
	for m: Dictionary in active_patrol_list:
		var root: Node3D = m.get("root", null) as Node3D
		var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
		if root == null or not is_instance_valid(root):
			continue

		var mpos: Vector3 = m["pos"] as Vector3
		var centroid: Vector3 = m["home_centroid"] as Vector3
		var to_player_xz: Vector2 = Vector2(player_pos.x - mpos.x, player_pos.z - mpos.z)
		var dist_player_xz: float = to_player_xz.length()
		var dist_player_dy: float = absf(player_pos.y - mpos.y)
		var dist_home_xz: float = Vector2(mpos.x - centroid.x, mpos.z - centroid.z).length()
		var alert_radius: float = float(m.get("alert_radius", 6.2))

		m["state_timer"] = float(m["state_timer"]) + step_dt
		var st: String = str(m["state"])

		var should_vis: bool = dist_player_xz <= 135.0
		if root.visible != should_vis:
			root.visible = should_vis
		if dist_player_xz > 95.0 and st == "patrol":
			continue

		if st == "cooldown":
			var rel: float = float(m["recoil_elapsed"])
			if rel < Spawns.RECOIL_DURATION_SEC:
				rel = minf(Spawns.RECOIL_DURATION_SEC, rel + step_dt)
				m["recoil_elapsed"] = rel
				var r_from: Vector3 = m["recoil_from"] as Vector3
				var r_to: Vector3 = m["recoil_to"] as Vector3
				var alpha: float = 1.0 - pow(1.0 - (rel / Spawns.RECOIL_DURATION_SEC), 2.0)
				var next_p: Vector3 = r_from.lerp(r_to, alpha)
				next_p.y = _resolve_ground_y(next_p.x, next_p.z, float(m["home_y"]), use_physics)
				m["pos"] = next_p
				root.position = next_p
				if actor != null:
					var rdir: Vector3 = r_to - r_from
					rdir.y = 0.0
					if rdir.length_squared() > 0.0001:
						actor.set_facing_dir(rdir.normalized())
					actor.set_motion_state("walk", (r_to - r_from) / Spawns.RECOIL_DURATION_SEC)
			else:
				if actor != null:
					if dist_player_xz < 6.0 and to_player_xz.length_squared() > 0.001:
						actor.set_facing_dir(Vector3(to_player_xz.x, 0.0, to_player_xz.y))
					actor.set_motion_state("idle", Vector3.ZERO)
			if float(m["state_timer"]) >= Spawns.COOLDOWN_SEC:
				_set_monster_state(m, "return" if dist_home_xz > 3.5 else "patrol")
				m["question_timer"] = 0.0

		elif st == "alert":
			if actor != null and to_player_xz.length_squared() > 0.001:
				var fdir: Vector3 = Vector3(to_player_xz.x, 0.0, to_player_xz.y).normalized()
				m["facing"] = fdir
				actor.set_facing_dir(fdir)
				actor.set_motion_state("idle", Vector3.ZERO)
			if grace_active or not player_in_danger_zone or dist_home_xz > Spawns.R35_LEASH_RADIUS_M or dist_player_xz > alert_radius + 1.6:
				_set_monster_state(m, "return")
			elif float(m["state_timer"]) >= Spawns.R35_ALERT_DURATION_SEC and not effective_modal_busy:
				_set_monster_state(m, "chase")

		elif st == "chase":
			if effective_modal_busy:
				if actor != null:
					actor.set_motion_state("idle", Vector3.ZERO)
			elif grace_active or not player_in_danger_zone or dist_home_xz > Spawns.R35_LEASH_RADIUS_M or dist_player_xz > Spawns.R35_LEASH_RADIUS_M + 1.2:
				_set_monster_state(m, "return")
			elif dist_player_xz <= Spawns.R35_PROXIMITY_ENCOUNTER_DIST_M and dist_player_dy <= 1.5:
				trigger_outskirts_encounter(str(m["id"]), "proximity")
			else:
				var next_from_home: float = Vector2(player_pos.x - centroid.x, player_pos.z - centroid.z).length()
				if next_from_home > Spawns.R35_LEASH_RADIUS_M + 2.0 and dist_home_xz > Spawns.R35_LEASH_RADIUS_M - 0.5:
					_set_monster_state(m, "return")
				else:
					var mv: Dictionary = _try_move_monster(m, to_player_xz, float(m["chase_speed"]), step_dt, use_physics)
					if bool(mv.get("moved", false)):
						m["chase_blocked_timer"] = 0.0
						var np: Vector3 = mv["pos"] as Vector3
						var ndir: Vector3 = mv["dir"] as Vector3
						var post_home_d: float = Vector2(np.x - centroid.x, np.z - centroid.z).length()
						if post_home_d <= Spawns.R35_LEASH_RADIUS_M + 0.35:
							m["pos"] = np
							m["facing"] = ndir
							root.position = np
							if actor != null:
								actor.set_facing_dir(ndir)
								actor.set_motion_state("sprint", ndir * float(m["chase_speed"]))
						else:
							_set_monster_state(m, "return")
					else:
						m["chase_blocked_timer"] = float(m["chase_blocked_timer"]) + step_dt
						if actor != null and to_player_xz.length_squared() > 0.001:
							actor.set_facing_dir(Vector3(to_player_xz.x, 0.0, to_player_xz.y))
							actor.set_motion_state("idle", Vector3.ZERO)
						if float(m["chase_blocked_timer"]) >= 1.6:
							_set_monster_state(m, "return")

		elif st == "return":
			if float(m["question_timer"]) > 0.0:
				m["question_timer"] = maxf(0.0, float(m["question_timer"]) - step_dt)
			if float(m["return_grace_timer"]) > 0.0:
				m["return_grace_timer"] = maxf(0.0, float(m["return_grace_timer"]) - step_dt)

			if (
				not effective_modal_busy
				and not grace_active
				and player_in_danger_zone
				and float(m["return_grace_timer"]) <= 0.0
				and dist_player_xz <= alert_radius
				and dist_player_dy <= 2.4
				and dist_home_xz <= Spawns.R35_LEASH_RADIUS_M - 1.0
			):
				_set_monster_state(m, "alert")
			else:
				var wps: Array[Vector3] = m["waypoints"] as Array[Vector3]
				var wp_i: int = int(m["wp_idx"]) % wps.size()
				var tgt: Vector3 = wps[wp_i]
				var to_wp: Vector2 = Vector2(tgt.x - mpos.x, tgt.z - mpos.z)
				if to_wp.length() <= 0.48:
					_set_monster_state(m, "patrol")
					if actor != null:
						actor.set_motion_state("idle", Vector3.ZERO)
				else:
					var mv_r: Dictionary = _try_move_monster(m, to_wp, float(m["return_speed"]), step_dt, use_physics)
					if bool(mv_r.get("moved", false)):
						m["blocked_timer"] = 0.0
						var np_r: Vector3 = mv_r["pos"] as Vector3
						var nd_r: Vector3 = mv_r["dir"] as Vector3
						m["pos"] = np_r
						m["facing"] = nd_r
						root.position = np_r
						if actor != null:
							actor.set_facing_dir(nd_r)
							actor.set_motion_state("walk", nd_r * float(m["return_speed"]))
					else:
						m["blocked_timer"] = float(m["blocked_timer"]) + step_dt
						if actor != null:
							actor.set_motion_state("idle", Vector3.ZERO)
						if float(m["blocked_timer"]) >= 1.5:
							m["wp_idx"] = (wp_i + 1) % wps.size()
							m["blocked_timer"] = 0.0
							if dist_home_xz <= 6.0:
								_set_monster_state(m, "patrol")

		else:
			if (
				not effective_modal_busy
				and not grace_active
				and player_in_danger_zone
				and dist_player_xz <= alert_radius
				and dist_player_dy <= 2.4
			):
				_set_monster_state(m, "alert")
			else:
				var pause_t: float = float(m["idle_pause_timer"])
				if pause_t > 0.0:
					m["idle_pause_timer"] = maxf(0.0, pause_t - step_dt)
					if actor != null:
						actor.set_motion_state("idle", Vector3.ZERO)
				else:
					var wps_p: Array[Vector3] = m["waypoints"] as Array[Vector3]
					var wpi: int = int(m["wp_idx"]) % wps_p.size()
					var wp_t: Vector3 = wps_p[wpi]
					var diff_p: Vector2 = Vector2(wp_t.x - mpos.x, wp_t.z - mpos.z)
					if diff_p.length() <= 0.42:
						m["wp_idx"] = (wpi + 1) % wps_p.size()
						var seed_i: int = int(m["rng_seed"]) + wpi * 31
						var frac: float = fposmod(sin(float(seed_i) * 12.9898) * 43758.5453, 1.0)
						m["idle_pause_timer"] = lerpf(float(m["idle_min"]), float(m["idle_max"]), frac)
						if actor != null:
							actor.set_motion_state("idle", Vector3.ZERO)
					else:
						var mv_p: Dictionary = _try_move_monster(m, diff_p, float(m["patrol_speed"]), step_dt, use_physics)
						if bool(mv_p.get("moved", false)):
							m["blocked_timer"] = 0.0
							var np_p: Vector3 = mv_p["pos"] as Vector3
							var nd_p: Vector3 = mv_p["dir"] as Vector3
							m["pos"] = np_p
							m["facing"] = nd_p
							root.position = np_p
							if actor != null:
								actor.set_facing_dir(nd_p)
								actor.set_motion_state("walk", nd_p * float(m["patrol_speed"]))
						else:
							m["blocked_timer"] = float(m["blocked_timer"]) + step_dt
							if actor != null:
								actor.set_motion_state("idle", Vector3.ZERO)
							if float(m["blocked_timer"]) >= 0.75:
								m["wp_idx"] = (wpi + 1) % wps_p.size()
								m["blocked_timer"] = 0.0
								m["idle_pause_timer"] = 0.6

		_update_badge_anim(m, elapsed)

	_update_interact_highlights(player_pos, effective_modal_busy)
	_monsters = _r35_all_monsters


func _update_interact_highlights(player_pos: Vector3, modal_busy: bool) -> void:
	var combat_busy: bool = modal_busy or not active_combat_ids.is_empty()
	var best_id: String = ""
	if not combat_busy:
		var nearest: Dictionary = find_nearest_interactable_monster(player_pos, 3.2)
		best_id = str(nearest.get("id", ""))
	for m: Dictionary in _monsters:
		var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
		if actor == null:
			continue
		var st: String = str(m["state"])
		var show_e: bool = (not combat_busy) and (str(m["id"]) == best_id) and (st in ["patrol", "cooldown"]) and not _is_monster_combat_suppressed(m)
		actor.set_interact_highlight(show_e)


func has_monster(id: String) -> bool:
	return _monster_by_id.has(id)


func get_monster_actor(mid: String) -> BattleSpriteActor:
	if not _monster_by_id.has(mid):
		return null
	var m: Dictionary = _monster_by_id[mid] as Dictionary
	var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
	return actor if (actor != null and is_instance_valid(actor)) else null


func play_monster_combat_action(
	mid: String,
	action_type: String,
	toward_dir: Vector3 = Vector3.ZERO,
	duration: float = 0.42
) -> void:
	var actor: BattleSpriteActor = get_monster_actor(mid)
	if actor == null:
		return
	actor.play_combat_action(action_type, toward_dir, duration)


func trigger_monster_hit_flash(
	mid: String,
	col: Color = Color(1.0, 0.94, 0.78),
	duration: float = 0.16
) -> void:
	var actor: BattleSpriteActor = get_monster_actor(mid)
	if actor != null:
		var use_col: Color = col.lerp(Color(1.0, 0.97, 0.86), 0.55) if (mid.begins_with("siphon_golem") or mid.contains("boss")) else col
		var use_dur: float = maxf(duration, 0.28) if (mid.begins_with("siphon_golem") or mid.contains("boss")) else duration
		actor.trigger_hit_flash(use_col, use_dur)


func trigger_monster_hit_shake(mid: String, amplitude_m: float = 0.11, duration: float = 0.16) -> void:
	var actor: BattleSpriteActor = get_monster_actor(mid)
	if actor != null:
		actor.trigger_hit_shake(amplitude_m, duration)


func set_monster_charge_aura(
	mid: String,
	active: bool,
	col: Color = Color(0.32, 0.95, 1.0),
	intensity: float = 0.85
) -> void:
	var actor: BattleSpriteActor = get_monster_actor(mid)
	if actor != null:
		actor.set_charge_aura(active, col, intensity)


func _is_monster_combat_suppressed(m: Dictionary) -> bool:
	if bool(m.get("in_combat", false)) or _cinema_badge_hidden:
		return true
	if active_combat_ids.is_empty():
		return false
	var mpos: Vector3 = m.get("pos", Vector3.ZERO) as Vector3
	var m_root: Node3D = m.get("root", null) as Node3D
	if m_root != null and is_instance_valid(m_root):
		mpos = m_root.global_position if m_root.is_inside_tree() else m_root.position
	for cid: String in active_combat_ids:
		var cm: Dictionary = _monster_by_id.get(cid, {}) as Dictionary
		if cm.is_empty():
			continue
		var cpos: Vector3 = cm.get("pos", Vector3.ZERO) as Vector3
		var c_root: Node3D = cm.get("root", null) as Node3D
		if c_root != null and is_instance_valid(c_root):
			cpos = c_root.global_position if c_root.is_inside_tree() else c_root.position
		if Vector2(mpos.x - cpos.x, mpos.z - cpos.z).length() <= COMBAT_BADGE_SUPPRESS_RADIUS_M:
			return true
	return false


func _get_live_player_pos() -> Vector3:
	if _player_ctrl != null and is_instance_valid(_player_ctrl):
		var pb: Variant = _player_ctrl.get("player_body")
		if pb is Node3D and is_instance_valid(pb as Node3D):
			var p3: Node3D = pb as Node3D
			return p3.global_position if p3.is_inside_tree() else p3.position
	return _last_player_pos


func _is_monster_far_hidden(m: Dictionary) -> bool:
	var ppos: Vector3 = _get_live_player_pos()
	var mpos: Vector3 = m.get("pos", Vector3.ZERO) as Vector3
	var m_root: Node3D = m.get("root", null) as Node3D
	if m_root != null and is_instance_valid(m_root):
		mpos = m_root.global_position if m_root.is_inside_tree() else m_root.position
	return Vector2(mpos.x - ppos.x, mpos.z - ppos.z).length() > FAR_BADGE_HIDE_DIST_M


func _sync_all_badge_states() -> void:
	for m: Dictionary in _r35_all_monsters:
		_sync_badge_state(m)


func _sync_badge_state(m: Dictionary) -> void:
	var visual_h: float = float(m.get("visual_h", 1.5))
	var in_cmb: bool = bool(m.get("in_combat", false))
	var suppressed: bool = _is_monster_combat_suppressed(m) or _is_monster_far_hidden(m)
	var crown_badge: Label3D = m.get("crown_badge", null) as Label3D
	if crown_badge != null and is_instance_valid(crown_badge):
		crown_badge.position.y = visual_h + (0.38 if in_cmb else 0.34)
		crown_badge.outline_size = 10
		crown_badge.outline_modulate = Color(0.05, 0.06, 0.10, 0.96)
		if suppressed:
			crown_badge.visible = false
			crown_badge.modulate.a = 0.0
		else:
			crown_badge.visible = bool(m.get("is_unique", false))
			crown_badge.modulate = Color(1.0, 0.89, 0.48, 1.0)
	var status_badge: Label3D = m.get("status_badge", m.get("badge", null)) as Label3D
	if status_badge != null and is_instance_valid(status_badge) and suppressed:
		status_badge.visible = false
	if suppressed:
		var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
		if actor != null and is_instance_valid(actor):
			actor.set_interact_highlight(false)


func set_cinema_badge_fade(cinema_active: bool) -> void:
	_cinema_badge_hidden = cinema_active
	_sync_all_badge_states()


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
		_sync_all_badge_states()


func set_combat_engaged_monsters(ids: Array[String]) -> void:
	active_combat_ids.clear()
	for id_s: String in ids:
		var cid: String = id_s.strip_edges()
		if not cid.is_empty() and not (cid in active_combat_ids):
			active_combat_ids.append(cid)

	for m: Dictionary in _r35_all_monsters:
		var mid: String = str(m["id"])
		var engaged: bool = mid in active_combat_ids
		if engaged:
			m["in_combat"] = true
			m["defeated"] = false
			m["state"] = "combat"
			var root: Node3D = m.get("root", null) as Node3D
			if root != null and is_instance_valid(root):
				root.visible = true
			var badge: Label3D = m.get("badge", null) as Label3D
			if badge != null and is_instance_valid(badge):
				badge.visible = false
			var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
			if actor != null and is_instance_valid(actor):
				actor.set_interact_highlight(false)
			_apply_actor_tint(m, Color.WHITE)
		elif bool(m.get("in_combat", false)):
			m["in_combat"] = false
			if not bool(m.get("defeated", false)):
				m["state"] = "cooldown"
				m["state_timer"] = 0.0
				m["recoil_from"] = m["pos"]
				m["recoil_to"] = m["pos"]
				m["recoil_elapsed"] = Spawns.RECOIL_DURATION_SEC
				_apply_actor_tint(m, Color.WHITE)

		if not bool(m.get("in_combat", false)):
			var act2: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
			if act2 != null and is_instance_valid(act2):
				act2.set_charge_aura(false, Color.WHITE, 0.0)
	_sync_all_badge_states()


func clear_combat_engaged_monsters() -> void:
	_cinema_badge_hidden = false
	_post_combat_grace_sec = Spawns.R35_POST_COMBAT_GRACE_SEC
	set_combat_engaged_monsters([])


func get_post_combat_grace_remaining() -> float:
	return _post_combat_grace_sec


func set_monster_combat_pose(
	id: String,
	world_pos: Vector3,
	facing_vec: Vector3,
	anim_mode: String,
	tint: Color = Color.WHITE
) -> void:
	if not _monster_by_id.has(id):
		return
	var m: Dictionary = _monster_by_id[id] as Dictionary
	if not (id in active_combat_ids):
		active_combat_ids.append(id)
	m["in_combat"] = true
	m["defeated"] = false
	m["state"] = "combat"
	m["pos"] = world_pos

	var fdir: Vector3 = Vector3(facing_vec.x, 0.0, facing_vec.z)
	if fdir.length_squared() < 0.0001:
		fdir = Vector3(0.0, 0.0, 1.0)
	else:
		fdir = fdir.normalized()
	m["facing"] = fdir

	var root: Node3D = m.get("root", null) as Node3D
	if root != null and is_instance_valid(root):
		root.visible = true
		if root.is_inside_tree():
			root.global_position = world_pos
		else:
			root.position = world_pos

	var badge: Label3D = m.get("badge", null) as Label3D
	if badge != null and is_instance_valid(badge):
		badge.visible = false

	var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
	if actor != null and is_instance_valid(actor):
		actor.set_facing_dir(fdir)
		actor.set_motion_state(anim_mode, Vector3.ZERO)
		actor.set_interact_highlight(false)

	_apply_actor_tint(m, tint)
	_sync_all_badge_states()


func mark_monster_defeated(id: String, respawn_sec: float = Spawns.R35_DEFAULT_RESPAWN_SEC) -> void:
	_post_combat_grace_sec = Spawns.R35_POST_COMBAT_GRACE_SEC
	if not _monster_by_id.has(id):
		return
	active_combat_ids.erase(id)
	var m: Dictionary = _monster_by_id[id] as Dictionary
	m["in_combat"] = false
	m["defeated"] = true
	m["respawn_timer"] = maxf(1.0, respawn_sec)
	m["state"] = "cooldown"
	_apply_actor_tint(m, Color.WHITE)

	var root: Node3D = m.get("root", null) as Node3D
	if root != null and is_instance_valid(root):
		root.visible = false
	var badge: Label3D = m.get("badge", null) as Label3D
	if badge != null and is_instance_valid(badge):
		badge.visible = false
	var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
	if actor != null and is_instance_valid(actor):
		actor.set_interact_highlight(false)
	_sync_all_badge_states()


func restore_all_monsters() -> void:
	active_combat_ids.clear()
	_cinema_badge_hidden = false
	_post_combat_grace_sec = 0.0
	for m: Dictionary in _r35_all_monsters:
		m["in_combat"] = false
		m["defeated"] = false
		m["respawn_timer"] = 0.0
		m["state"] = "patrol"
		m["state_timer"] = 0.0
		var sp: Vector3 = m.get("home_spawn_pos", m["pos"]) as Vector3
		m["pos"] = sp
		var root: Node3D = m.get("root", null) as Node3D
		if root != null and is_instance_valid(root):
			root.position = sp
			root.visible = true
		var badge: Label3D = m.get("badge", null) as Label3D
		if badge != null and is_instance_valid(badge):
			badge.visible = false
		var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
		if actor != null and is_instance_valid(actor):
			actor.set_motion_state("idle", Vector3.ZERO)
			actor.set_interact_highlight(false)
		_apply_actor_tint(m, Color.WHITE)
	_sync_all_badge_states()


func reset_monster_after_escape(mid: String = "") -> void:
	_cinema_badge_hidden = false
	_post_combat_grace_sec = maxf(_post_combat_grace_sec, Spawns.R35_POST_COMBAT_GRACE_SEC)
	var reset_ids: Array[String] = active_combat_ids.duplicate()
	if not mid.is_empty() and not (mid in reset_ids):
		reset_ids.append(mid)
	active_combat_ids.clear()

	for rid: String in reset_ids:
		if not _monster_by_id.has(rid):
			continue
		var m: Dictionary = _monster_by_id[rid] as Dictionary
		m["in_combat"] = false
		if bool(m.get("defeated", false)):
			continue
		var home_sp: Vector3 = m.get("home_spawn_pos", m.get("home_centroid", m["pos"])) as Vector3
		var cur_p: Vector3 = m["pos"] as Vector3
		var dist_home: float = Vector2(cur_p.x - home_sp.x, cur_p.z - home_sp.z).length()
		if dist_home > 14.0:
			m["pos"] = home_sp
			var root: Node3D = m.get("root", null) as Node3D
			if root != null and is_instance_valid(root):
				root.position = home_sp
				root.visible = true
			m["state"] = "patrol"
		else:
			m["state"] = "return"
		m["state_timer"] = 0.0
		m["return_grace_timer"] = Spawns.R35_POST_COMBAT_GRACE_SEC
		m["question_timer"] = 1.6
		_apply_actor_tint(m, Color.WHITE)
		var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
		if actor != null and is_instance_valid(actor):
			actor.set_motion_state("walk" if str(m["state"]) == "return" else "idle", Vector3.ZERO)
			actor.set_interact_highlight(false)
			actor.set_charge_aura(false)
		var badge: Label3D = m.get("badge", null) as Label3D
		if badge != null and is_instance_valid(badge):
			badge.visible = false
	_sync_all_badge_states()


func get_monster_node_pos(id: String) -> Vector3:
	if not _monster_by_id.has(id):
		return Vector3.ZERO
	var m: Dictionary = _monster_by_id[id] as Dictionary
	var root: Node3D = m.get("root", null) as Node3D
	if root != null and is_instance_valid(root):
		return root.global_position if root.is_inside_tree() else root.position
	return m.get("pos", Vector3.ZERO) as Vector3


func resolve_combat_ground_y(wx: float, wz: float, ref_y: float) -> float:
	var use_physics: bool = (_actors_root != null and _actors_root.is_inside_tree())
	return _resolve_ground_y(wx, wz, ref_y, use_physics)


func get_nearby_lockable_monster(player_pos: Vector3, max_dist: float = 14.0) -> Dictionary:
	var best_m: Dictionary = {}
	var best_d: float = max_dist
	for m: Dictionary in _r35_all_monsters:
		if bool(m.get("defeated", false)) or bool(m.get("in_combat", false)):
			continue
		var rn: Node3D = m.get("root", null) as Node3D
		if rn == null or not is_instance_valid(rn) or not rn.visible:
			continue
		var mpos: Vector3 = m["pos"] as Vector3
		if absf(player_pos.y - mpos.y) > 4.0:
			continue
		var d: float = Vector2(player_pos.x - mpos.x, player_pos.z - mpos.z).length()
		if d <= best_d:
			best_d = d
			best_m = m
	if best_m.is_empty():
		return {}
	return {
		"id": str(best_m["id"]),
		"monster_id": str(best_m["id"]),
		"kind": str(best_m["kind"]),
		"species_id": str(best_m["kind"]),
		"name_zh": str(best_m["name_zh"]),
		"title_zh": str(best_m.get("title_zh", "")),
		"level": int(best_m["level"]),
		"is_unique": bool(best_m.get("is_unique", false)),
		"zone_zh": str(best_m["zone_zh"]),
		"pos": best_m["pos"] as Vector3,
		"dist": best_d,
	}


func find_nearest_interactable_monster(player_pos: Vector3, max_dist: float = 3.2) -> Dictionary:
	var best_m: Dictionary = {}
	var best_d: float = max_dist
	for m: Dictionary in _r35_all_monsters:
		if bool(m.get("defeated", false)) or bool(m.get("in_combat", false)):
			continue
		var rn: Node3D = m.get("root", null) as Node3D
		if rn == null or not is_instance_valid(rn) or not rn.visible:
			continue
		var mpos: Vector3 = m["pos"] as Vector3
		if absf(player_pos.y - mpos.y) > 1.85:
			continue
		var d: float = Vector2(player_pos.x - mpos.x, player_pos.z - mpos.z).length()
		if d <= best_d:
			best_d = d
			best_m = m
	if best_m.is_empty():
		return {}
	var mid: String = str(best_m["id"])
	var name_zh: String = str(best_m["name_zh"])
	var lv: int = int(best_m["level"])
	return {
		"kind": "monster",
		"id": mid,
		"name_zh": name_zh,
		"level": lv,
		"label": "[E] 侦察/开战 %s (Lv.%d)" % [name_zh, lv],
		"data": {
			"id": mid,
			"name_zh": name_zh,
			"title_zh": str(best_m.get("title_zh", "")),
			"kind": str(best_m["kind"]),
			"level": lv,
			"is_unique": bool(best_m.get("is_unique", false)),
			"zone_zh": str(best_m["zone_zh"]),
			"state": str(best_m["state"]),
			"pos": best_m["pos"],
			"dist": best_d,
		},
	}


func set_monster_showcase_state(
	monster_id: String,
	pos: Vector3,
	alert_on: bool = false,
	face_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
) -> void:
	if not _monster_by_id.has(monster_id):
		return
	var m: Dictionary = _monster_by_id[monster_id] as Dictionary
	m["defeated"] = false
	m["in_combat"] = false
	active_combat_ids.erase(monster_id)
	_sync_all_badge_states()
	_apply_actor_tint(m, Color.WHITE)

	var snapped_y: float = _resolve_ground_y(pos.x, pos.z, pos.y, false)
	var use_pos: Vector3 = Vector3(pos.x, snapped_y, pos.z)
	m["pos"] = use_pos
	m["state"] = "alert" if alert_on else "patrol"
	m["state_timer"] = 0.22 if alert_on else 0.0
	var fdir: Vector3 = Vector3(face_dir.x, 0.0, face_dir.z)
	if fdir.length_squared() < 0.0001:
		fdir = Vector3(0.0, 0.0, 1.0)
	else:
		fdir = fdir.normalized()
	m["facing"] = fdir

	var root: Node3D = m.get("root", null) as Node3D
	if root != null and is_instance_valid(root):
		root.position = use_pos
		root.visible = true
		if root.is_inside_tree():
			root.global_position = use_pos
	var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
	if actor != null:
		actor.set_facing_dir(fdir)
		actor.set_motion_state("idle", Vector3.ZERO)
		actor.set_interact_highlight(false)
	var badge: Label3D = m.get("badge", null) as Label3D
	var visual_h: float = float(m.get("visual_h", 1.3))
	if badge != null and is_instance_valid(badge):
		badge.text = "!" if alert_on else ""
		badge.modulate = Color("#FF4A22")
		badge.outline_modulate = Color("#240C06")
		badge.position = Vector3(0.0, visual_h + (0.50 if bool(m.get("is_unique", false)) else 0.32), 0.0)
		badge.scale = Vector3.ONE
		badge.visible = alert_on


func _attach_boss_wind_aura_ring(root: Node3D, shadow_radius: float) -> void:
	var outer_r: float = clampf(shadow_radius * 1.12, 1.35, 2.15)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "BossWindAuraRing"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = maxf(0.65, outer_r - 0.16)
	torus.outer_radius = outer_r
	torus.rings = 28
	torus.ring_segments = 10
	ring.mesh = torus
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(0.72, 0.52, 0.20, 0.34)
	mat.emission_enabled = true
	mat.emission = Color(0.78, 0.56, 0.22)
	mat.emission_energy_multiplier = 0.65
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ring.position = Vector3(0.0, 0.042, 0.0)
	ring.scale = Vector3(1.0, 0.16, 1.0)
	root.add_child(ring)


func _compute_recoil_target(m: Dictionary, player_pos: Vector3) -> Vector3:
	var cur_pos: Vector3 = m["pos"] as Vector3
	var away_xz: Vector2 = Vector2(cur_pos.x - player_pos.x, cur_pos.z - player_pos.z)
	if away_xz.length_squared() < 0.01:
		var cen: Vector3 = m["home_centroid"] as Vector3
		away_xz = Vector2(cen.x - cur_pos.x, cen.z - cur_pos.z)
	if away_xz.length_squared() < 0.01:
		away_xz = Vector2(0.0, -1.0)
	away_xz = away_xz.normalized()

	var use_physics: bool = (_actors_root != null and _actors_root.is_inside_tree())
	var distances: Array[float] = [Spawns.RECOIL_DIST_M, 1.25, 0.75]
	var angles: Array[float] = [0.0, 0.55, -0.55, 1.15, -1.15]
	for dist_try: float in distances:
		for ang: float in angles:
			var dvec: Vector2 = away_xz.rotated(ang)
			var tx: float = cur_pos.x + dvec.x * dist_try
			var tz: float = cur_pos.z + dvec.y * dist_try
			var chk: Dictionary = _is_step_valid(m, tx, tz, use_physics)
			if bool(chk.get("ok", false)):
				return chk["pos"] as Vector3
	return cur_pos


func trigger_outskirts_encounter(monster_id: String, reason: String = "interact") -> Dictionary:
	if not _monster_by_id.has(monster_id):
		return {
			"ok": false,
			"monster_id": monster_id,
			"reason": reason,
			"battle_hook_ready": true,
			"error": "monster_not_found",
		}

	var m: Dictionary = _monster_by_id[monster_id] as Dictionary
	if not r35_live_combat_bridge:
		var player_pos: Vector3 = _last_player_pos
		if _player_ctrl != null and is_instance_valid(_player_ctrl):
			var pb: Variant = _player_ctrl.get("player_body")
			if pb is Node3D and is_instance_valid(pb as Node3D):
				player_pos = (pb as Node3D).global_position
		var cur_pos: Vector3 = m["pos"] as Vector3
		m["recoil_from"] = cur_pos
		m["recoil_to"] = _compute_recoil_target(m, player_pos)
		m["recoil_elapsed"] = 0.0
		_set_monster_state(m, "cooldown")
		var actor_f: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
		if actor_f != null:
			actor_f.trigger_speech_bounce()
		_encounter_count += 1
		var info_legacy: Dictionary = {
			"ok": true,
			"monster_id": monster_id,
			"name_zh": str(m["name_zh"]),
			"kind": str(m["kind"]),
			"level": int(m["level"]),
			"zone_zh": str(m["zone_zh"]),
			"lore": str(m["lore"]),
			"reason": reason,
			"encounter_count": _encounter_count,
			"pos": cur_pos,
			"battle_hook_ready": true,
		}
		encounter_triggered.emit(info_legacy)
		return info_legacy

	if bool(m.get("defeated", false)) or bool(m.get("in_combat", false)):
		return {
			"ok": false,
			"monster_id": monster_id,
			"reason": reason,
			"battle_hook_ready": true,
			"error": "monster_unavailable",
		}

	_encounter_count += 1
	var actor: BattleSpriteActor = m.get("actor", null) as BattleSpriteActor
	if actor != null and is_instance_valid(actor):
		actor.set_interact_highlight(false)
		actor.trigger_speech_bounce()
	var badge: Label3D = m.get("badge", null) as Label3D
	if badge != null and is_instance_valid(badge):
		badge.visible = false

	var info: Dictionary = {
		"ok": true,
		"monster_id": monster_id,
		"name_zh": str(m["name_zh"]),
		"title_zh": str(m.get("title_zh", "")),
		"kind": str(m["kind"]),
		"species_id": str(m["kind"]),
		"level": int(m["level"]),
		"is_unique": bool(m.get("is_unique", false)),
		"zone_zh": str(m["zone_zh"]),
		"lore": str(m["lore"]),
		"reason": reason,
		"encounter_count": _encounter_count,
		"pos": m["pos"] as Vector3,
		"battle_hook_ready": true,
		"r35_live_combat_bridge": true,
	}
	encounter_triggered.emit(info)
	return info


func get_monster_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in _r35_all_monsters:
		if bool(m.get("defeated", false)):
			continue
		var st: String = str(m["state"])
		out.append({
			"id": str(m["id"]),
			"name_zh": str(m["name_zh"]),
			"kind": str(m["kind"]),
			"level": int(m["level"]),
			"is_unique": bool(m.get("is_unique", false)),
			"pos": m["pos"],
			"state": st,
			"alerted": (st == "alert" or st == "chase" or st == "combat"),
		})
	return out


func get_calibrated_heights() -> Dictionary:
	var targets: Dictionary = {}
	var out: Dictionary = {}
	var measured_by_id: Dictionary = {}
	var measured_sum: Dictionary = {}
	var measured_cnt: Dictionary = {}

	for cfg_dict: Dictionary in Spawns.get_all_species_dicts():
		for sp: String in cfg_dict.keys():
			var th: float = float((cfg_dict[sp] as Dictionary)["target_height_m"])
			targets[sp] = th
			out[sp] = th

	for m: Dictionary in _r35_all_monsters:
		var mid: String = str(m["id"])
		var kind: String = str(m["kind"])
		var vh: float = float(m.get("visual_h", 0.0))
		measured_by_id[mid] = snappedf(vh, 0.001)
		measured_sum[kind] = float(measured_sum.get(kind, 0.0)) + vh
		measured_cnt[kind] = int(measured_cnt.get(kind, 0)) + 1

	var measured_by_species: Dictionary = {}
	for k: String in targets.keys():
		var cnt: int = int(measured_cnt.get(k, 0))
		measured_by_species[k] = snappedf(float(measured_sum.get(k, 0.0)) / float(cnt), 0.001) if cnt > 0 else float(targets[k])

	out["species_target_heights_m"] = targets
	out["measured_by_species"] = measured_by_species
	out["measured_by_id"] = measured_by_id
	return out


func get_monster_diagnostics() -> Dictionary:
	var kind_counts: Dictionary = {}
	var active_states: Dictionary = {}
	var state_counts: Dictionary = {
		"patrol": 0,
		"alert": 0,
		"chase": 0,
		"return": 0,
		"cooldown": 0,
	}
	var positions: Dictionary = {}
	var heights_m: Dictionary = {}
	var active_alerts: int = 0

	for m: Dictionary in _monsters:
		var mid: String = str(m["id"])
		var kind: String = str(m["kind"])
		var st: String = str(m["state"])
		var p: Vector3 = m["pos"] as Vector3
		kind_counts[kind] = int(kind_counts.get(kind, 0)) + 1
		active_states[mid] = st
		state_counts[st] = int(state_counts.get(st, 0)) + 1
		if st == "alert" or st == "chase":
			active_alerts += 1
		positions[mid] = [
			snappedf(p.x, 0.01),
			snappedf(p.y, 0.01),
			snappedf(p.z, 0.01),
		]
		heights_m[mid] = snappedf(float(m.get("visual_h", 0.0)), 0.01)

	var defeated_cnt: int = 0
	var unique_cnt: int = 0
	var hl_cnt: int = 0
	var sb_cnt: int = 0
	var ch1_cnt: int = 0
	var east_cnt: int = 0
	var west_cnt: int = 0
	for m2: Dictionary in _r35_all_monsters:
		if bool(m2.get("defeated", false)):
			defeated_cnt += 1
		if bool(m2.get("is_unique", false)):
			unique_cnt += 1
		var k2: String = str(m2.get("kind", ""))
		if Spawns.R37_SPECIES_CONFIG.has(k2):
			hl_cnt += 1
		if Spawns.R38_SOUTH_SPECIES_CONFIG.has(k2):
			sb_cnt += 1
		if Spawns.R40_CH1_SPECIES_CONFIG.has(k2):
			ch1_cnt += 1
			var hc: Vector3 = m2.get("home_centroid", Vector3.ZERO) as Vector3
			if hc.x > 0.0:
				east_cnt += 1
			else:
				west_cnt += 1

	return {
		"total_monsters": _monsters.size(),
		"kinds": kind_counts,
		"alert_count": _alert_count,
		"active_alert_count": active_alerts,
		"encounter_count": _encounter_count,
		"active_states": active_states,
		"state_counts": state_counts,
		"positions": positions,
		"species_heights_m": heights_m,
		"solid_colliders": 0,
		"r35_live_combat_bridge": r35_live_combat_bridge,
		"active_combat_ids": active_combat_ids.duplicate(),
		"defeated_count": defeated_cnt,
		"unique_count": unique_cnt,
		"post_combat_grace_sec": snappedf(_post_combat_grace_sec, 0.01),
		"highlands_monster_count": hl_cnt,
		"south_bay_monster_count": sb_cnt,
		"ch1_monster_count": ch1_cnt,
		"east_road_monster_count": east_cnt,
		"west_mill_monster_count": west_cnt,
		"total_monster_count": _r35_all_monsters.size(),
		"calibrated_heights": get_calibrated_heights(),
	}
