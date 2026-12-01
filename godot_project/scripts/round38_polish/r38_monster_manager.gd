extends R37HighlandsMonsterManager
class_name R38MonsterManager

## Round 38 Monster Manager (North Outskirts + Emerald Highlands + Phase 3 South Bay Archipelago):
## - Preserves all 17 North Outskirts & Emerald Highlands patrols (`z = -155..-456m`).
## - Spawns 9 new South Bay Archipelago sea patrols (`z = +158..+308m`, 26 total world monsters):
##     * 3x mon_coral_crab      (1.05m, Lv.9, Lv.10, Lv.11)
##     * 3x mon_tide_jelly      (1.38m, Lv.10, Lv.11, Lv.12)
##     * 2x mon_reef_siren      (1.72m, Lv.12, Lv.13)
##     * 1x mon_tide_leviathan  (2.55m, Lv.15 Unique Boss at Zone S4 Deep-Reef Tidal Sanctum)
## - All 26 monsters use `R38BattleSpriteActor` (zero combat shear/stretch warping, crisp
##   horizontal hit-shake, unified overhead `tilt_back_rad`, Boss-only occlusion silhouette).
## - Supports South Bay low-elevation beaches (`Y >= 0.15m`) via `set_south_bay_builder()`.

const R38_BATTLE_ACTOR_SCRIPT_PATH: String = "res://scripts/round38_polish/r38_battle_sprite_actor.gd"
const R38_BATTLE_SPRITE_SHADER_PATH: String = "res://shaders/round38_polish/r38_hd2d_sprite.gdshader"
const R38_SOUTH_CHARS_DIR: String = "res://assets/round38_south_bay/sprites/chars"

const R38_SOUTH_MIN_Z_BOUND: float = 158.0
const R38_SOUTH_MAX_Z_BOUND: float = 308.0
const R38_SOUTH_FLOOR_MIN_Y: float = 0.15

const R38_SOUTH_SPECIES_CONFIG: Dictionary = {
	"mon_coral_crab": {
		"name_zh": "珊瑚巨螯蟹",
		"title_zh": "白沙浅滩甲壳兽",
		"is_unique": false,
		"target_height_m": 1.05,
		"fallback_px_h": 58,
		"shadow_radius": 0.54,
		"alert_radius": 5.8,
		"patrol_speed": 1.55,
		"chase_speed": 2.75,
		"return_speed": 2.15,
		"idle_min": 0.8,
		"idle_max": 1.4,
		"lore": "甲壳共生赤色珊瑚枝的南湾巨螯蟹，盘踞于白沙沉船浅滩与礁石低台，重螯极具防御力。",
	},
	"mon_tide_jelly": {
		"name_zh": "潮汐星水母",
		"title_zh": "南湾荧光海灵",
		"is_unique": false,
		"target_height_m": 1.38,
		"fallback_px_h": 70,
		"shadow_radius": 0.48,
		"alert_radius": 6.2,
		"patrol_speed": 1.85,
		"chase_speed": 2.95,
		"return_speed": 2.35,
		"idle_min": 0.6,
		"idle_max": 1.2,
		"lore": "伞冠缀有金星、拖曳荧光触须的潮汐海灵，借海风悬浮巡游并释放星电脉冲。",
	},
	"mon_reef_siren": {
		"name_zh": "深礁海妖精",
		"title_zh": "珊瑚礁崖戟卫",
		"is_unique": false,
		"target_height_m": 1.72,
		"fallback_px_h": 78,
		"shadow_radius": 0.52,
		"alert_radius": 6.6,
		"patrol_speed": 2.05,
		"chase_speed": 3.15,
		"return_speed": 2.50,
		"idle_min": 0.6,
		"idle_max": 1.2,
		"lore": "手持珍珠珊瑚三叉戟的深礁守卫妖精，身法轻灵，擅长唤起碧涛浪刃击退入侵者。",
	},
	"mon_tide_leviathan": {
		"name_zh": "深渊潮汐巨兽·阿奎拉",
		"title_zh": "深礁圣殿霸主",
		"is_unique": true,
		"target_height_m": 3.15,
		"fallback_px_h": 88,
		"shadow_radius": 1.05,
		"alert_radius": 7.6,
		"patrol_speed": 1.45,
		"chase_speed": 2.45,
		"return_speed": 2.10,
		"idle_min": 0.9,
		"idle_max": 1.6,
		"lore": "镇守南湾最南端「深礁潮汐圣殿环」的 Lv.15 海域霸主，披挂珊瑚海甲、挥舞黄金海锚长戟。",
	},
}

const R38_SOUTH_BAY_SPAWNS: Array[Dictionary] = [
	# 3x mon_coral_crab (Lv.9, Lv.10, Lv.11)
	{
		"id": "crab_shipwreck_1",
		"kind": "mon_coral_crab",
		"level": 9,
		"is_unique": false,
		"zone_zh": "白沙沉船浅滩",
		"home_y": 0.85,
		"waypoints": [
			Vector3(14.0, 0.85, 200.0),
			Vector3(22.0, 0.85, 198.0),
			Vector3(18.0, 0.85, 206.0),
		],
	},
	{
		"id": "crab_west_cove_1",
		"kind": "mon_coral_crab",
		"level": 10,
		"is_unique": false,
		"zone_zh": "白沙湾西浅滩",
		"home_y": 0.85,
		"waypoints": [
			Vector3(-26.0, 0.85, 188.0),
			Vector3(-32.0, 0.85, 194.0),
			Vector3(-22.0, 0.85, 196.0),
		],
	},
	{
		"id": "crab_reef_lower_1",
		"kind": "mon_coral_crab",
		"level": 11,
		"is_unique": false,
		"zone_zh": "珊瑚礁崖下层",
		"home_y": 4.80,
		"waypoints": [
			Vector3(52.0, 4.80, 206.0),
			Vector3(60.0, 4.80, 204.0),
			Vector3(56.0, 4.80, 212.0),
		],
	},
	# 3x mon_tide_jelly (Lv.10, Lv.11, Lv.12)
	{
		"id": "jelly_south_shoal_1",
		"kind": "mon_tide_jelly",
		"level": 10,
		"is_unique": false,
		"zone_zh": "潮汐沙洲南岸",
		"home_y": 0.85,
		"waypoints": [
			Vector3(-14.0, 0.85, 206.0),
			Vector3(-20.0, 0.85, 210.0),
			Vector3(-12.0, 0.85, 212.0),
		],
	},
	{
		"id": "jelly_village_1",
		"kind": "mon_tide_jelly",
		"level": 11,
		"is_unique": false,
		"zone_zh": "翠屿渔村海畔",
		"home_y": 3.60,
		"waypoints": [
			Vector3(-60.0, 3.60, 216.0),
			Vector3(-66.0, 3.60, 218.0),
			Vector3(-56.0, 3.60, 224.0),
		],
	},
	{
		"id": "jelly_reef_mid_1",
		"kind": "mon_tide_jelly",
		"level": 12,
		"is_unique": false,
		"zone_zh": "灯塔礁崖中台",
		"home_y": 8.40,
		"waypoints": [
			Vector3(74.0, 8.40, 220.0),
			Vector3(80.0, 8.40, 224.0),
			Vector3(72.0, 8.40, 228.0),
		],
	},
	# 2x mon_reef_siren (Lv.12, Lv.13)
	{
		"id": "siren_west_path_1",
		"kind": "mon_reef_siren",
		"level": 12,
		"is_unique": false,
		"zone_zh": "圣殿西潮道",
		"home_y": 2.40,
		"waypoints": [
			Vector3(-18.0, 2.40, 266.0),
			Vector3(-22.0, 2.40, 272.0),
			Vector3(-14.0, 2.40, 272.0),
		],
	},
	{
		"id": "siren_east_path_1",
		"kind": "mon_reef_siren",
		"level": 13,
		"is_unique": false,
		"zone_zh": "圣殿东潮道",
		"home_y": 2.40,
		"waypoints": [
			Vector3(18.0, 2.40, 266.0),
			Vector3(22.0, 2.40, 272.0),
			Vector3(14.0, 2.40, 272.0),
		],
	},
	# 1x Lv.15 Unique Boss mon_tide_leviathan at Zone S4 Deep-Reef Tidal Sanctum
	{
		"id": "tide_leviathan_boss_1",
		"kind": "mon_tide_leviathan",
		"level": 15,
		"is_unique": true,
		"zone_zh": "深礁潮汐圣殿环",
		"home_y": 2.40,
		"waypoints": [
			Vector3(0.0, 2.40, 284.0),
			Vector3(-5.0, 2.40, 281.0),
			Vector3(5.0, 2.40, 281.0),
			Vector3(0.0, 2.40, 289.0),
		],
	},
]

var _r38_actor_script_loaded: bool = false
var _r38_actor_script: GDScript = null
var _r38_sprite_shader_loaded: bool = false
var _r38_sprite_shader: Shader = null
var _south_bay_builder: Node = null
var _r38_tex_cache: Dictionary = {}


func set_south_bay_builder(sb_builder: Node) -> void:
	_south_bay_builder = sb_builder


func setup(
	actors_root: Node3D,
	mats: R34Materials,
	player_ctrl: Node,
	outskirts_builder: Node,
	ui_hud: Node
) -> void:
	super.setup(actors_root, mats, player_ctrl, outskirts_builder, ui_hud)
	if _actors_root != null:
		var base_idx: int = MONSTER_SPAWNS.size() + R35_EXTRA_SPAWNS.size() + R37_HIGHLANDS_SPAWNS.size()
		for si: int in range(R38_SOUTH_BAY_SPAWNS.size()):
			_spawn_monster(R38_SOUTH_BAY_SPAWNS[si], base_idx + si)
		_r35_all_monsters = _monsters.duplicate()
	_register_all_monsters_with_player_ctrl()


func _ensure_r38_actor_script() -> GDScript:
	if not _r38_actor_script_loaded:
		_r38_actor_script_loaded = true
		if ResourceLoader.exists(R38_BATTLE_ACTOR_SCRIPT_PATH):
			_r38_actor_script = ResourceLoader.load(R38_BATTLE_ACTOR_SCRIPT_PATH) as GDScript
	return _r38_actor_script


func _make_r36_monster_actor() -> R25HD2DSpriteActor:
	var scr: GDScript = _ensure_r38_actor_script()
	if scr != null:
		var inst: Variant = scr.new()
		if inst is R25HD2DSpriteActor:
			return inst as R25HD2DSpriteActor
	return super._make_r36_monster_actor()


func _resolve_r36_battle_mat(tex: Texture2D) -> ShaderMaterial:
	if _mats != null and _mats.has_method("get_battle_sprite_mat"):
		var m_v: Variant = _mats.call("get_battle_sprite_mat", tex)
		if m_v is ShaderMaterial:
			return m_v as ShaderMaterial
	if not _r38_sprite_shader_loaded:
		_r38_sprite_shader_loaded = true
		if ResourceLoader.exists(R38_BATTLE_SPRITE_SHADER_PATH):
			_r38_sprite_shader = ResourceLoader.load(R38_BATTLE_SPRITE_SHADER_PATH) as Shader
	if _r38_sprite_shader != null:
		var sm: ShaderMaterial = ShaderMaterial.new()
		sm.shader = _r38_sprite_shader
		if tex != null:
			sm.set_shader_parameter("sprite_tex", tex)
		return sm
	return super._resolve_r36_battle_mat(tex)


func _get_species_config(kind: String) -> Dictionary:
	if R38_SOUTH_SPECIES_CONFIG.has(kind):
		return R38_SOUTH_SPECIES_CONFIG[kind] as Dictionary
	return super._get_species_config(kind)


func _resolve_monster_texture(kind: String) -> Texture2D:
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_mat: Variant = _mats.call("get_char_sheet_texture", kind)
		if t_mat is Texture2D:
			var t2d: Texture2D = t_mat as Texture2D
			if not t2d.has_mipmaps():
				return t2d

	if _r38_tex_cache.has(kind):
		return _r38_tex_cache[kind] as Texture2D

	var res_38: String = R38_SOUTH_CHARS_DIR.path_join(kind + "_sheet.png")
	var abs_38: String = ProjectSettings.globalize_path(res_38)
	if FileAccess.file_exists(abs_38):
		var img: Image = Image.load_from_file(abs_38)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.has_mipmaps():
				img.clear_mipmaps()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			var tex38: ImageTexture = ImageTexture.create_from_image(img)
			tex38.set_meta("r38_tex_path", res_38)
			_r38_tex_cache[kind] = tex38
			return tex38

	return super._resolve_monster_texture(kind)


func _sample_analytic_ground_y(wx: float, wz: float, fallback_y: float) -> float:
	if wz > 115.0 and _south_bay_builder != null and _south_bay_builder.has_method("sample_ground_y"):
		var y_v: Variant = _south_bay_builder.call("sample_ground_y", wx, wz)
		if y_v is float or y_v is int:
			var sy: float = float(y_v)
			if is_finite(sy):
				return sy
	return super._sample_analytic_ground_y(wx, wz, fallback_y)


func _spawn_monster(spec: Dictionary, idx: int) -> void:
	var kind: String = str(spec.get("kind", "mon_slime"))
	if not R38_SOUTH_SPECIES_CONFIG.has(kind):
		super._spawn_monster(spec, idx)
		return

	var mid: String = str(spec.get("id", "r38_south_monster_%d" % idx))
	var level: int = int(spec.get("level", 9))
	var zone_zh: String = str(spec.get("zone_zh", "南湾群岛"))
	var home_y: float = float(spec.get("home_y", 0.85))
	var scfg: Dictionary = _get_species_config(kind)
	var name_zh: String = str(scfg.get("name_zh", "南湾海怪"))
	var title_zh: String = str(scfg.get("title_zh", ""))
	var is_unique: bool = bool(spec.get("is_unique", scfg.get("is_unique", false)))
	var target_h: float = float(scfg.get("target_height_m", 1.35))
	var fallback_px_h: int = int(scfg.get("fallback_px_h", 70))
	var shadow_radius: float = float(scfg.get("shadow_radius", 0.52))

	var raw_wps: Array = spec.get("waypoints", []) as Array
	var wps: Array[Vector3] = []
	var centroid: Vector3 = Vector3.ZERO
	for wp_v: Variant in raw_wps:
		if wp_v is Vector3:
			var wp: Vector3 = wp_v as Vector3
			var wy: float = _sample_analytic_ground_y(wp.x, wp.z, home_y)
			var snapped: Vector3 = Vector3(wp.x, wy, wp.z)
			wps.append(snapped)
			centroid += snapped
	if wps.is_empty():
		var fb: Vector3 = Vector3(0.0, home_y, 200.0)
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
	var base_mat: ShaderMaterial = _resolve_r36_battle_mat(tex)
	var span: Dictionary = _measure_cell_visual_span(tex, fallback_px_h)
	var px_h: int = int(span.get("px_h", fallback_px_h))
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.013, 0.046)
	var visual_h: float = float(px_h) * px_size_m
	var cols_cnt: int = 8 if (tex == null or tex.get_width() >= 700) else 6
	var foot_anchor: float = float(span.get("foot_y", 93.0))
	if kind == "mon_tide_jelly":
		foot_anchor = 92.0

	var actor: R25HD2DSpriteActor = _make_r36_monster_actor()
	actor.name = "Actor_%s" % mid
	actor.setup_character(kind, tex, base_mat, {
		"cols": cols_cnt,
		"rows": 4,
		"cell_px": Vector2i(96, 96),
		"foot_anchor_y_px": foot_anchor,
		"world_pixel_size_m": px_size_m,
		"shadow_radius": shadow_radius,
		"auto_ground_foot": true,
		"enable_prompt_badge": true,
		"billboard_y": true,
	})
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", visual_h)
	root.add_child(actor)

	var pbadge: Variant = actor.get("_prompt_badge")
	if pbadge is Label3D and is_instance_valid(pbadge as Label3D):
		(pbadge as Label3D).position.y = visual_h + (0.64 if is_unique else 0.34)

	var crown_badge: Label3D = null
	if is_unique:
		crown_badge = Label3D.new()
		crown_badge.name = "CrownBadge"
		crown_badge.text = "[海域霸主] Lv.%d" % level
		crown_badge.font_size = 22
		crown_badge.pixel_size = 0.011
		crown_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		crown_badge.modulate = Color("#FFE37A")
		crown_badge.outline_modulate = Color("#122638")
		crown_badge.outline_size = 9
		crown_badge.render_priority = 4
		crown_badge.outline_render_priority = 3
		crown_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crown_badge.no_depth_test = false
		if _badge_font != null:
			crown_badge.font = _badge_font
		crown_badge.position = Vector3(0.0, visual_h + 0.38, 0.0)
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
	status_badge.position = Vector3(0.0, visual_h + (0.74 if is_unique else 0.42), 0.0)
	status_badge.visible = false
	root.add_child(status_badge)

	var init_dir: Vector3 = (wps[1] - wps[0]) if wps.size() > 1 else Vector3(0.0, 0.0, -1.0)
	init_dir.y = 0.0
	if init_dir.length_squared() < 0.001:
		init_dir = Vector3(0.0, 0.0, -1.0)
	else:
		init_dir = init_dir.normalized()
	actor.set_facing_dir(init_dir)
	actor.set_motion_state("idle", Vector3.ZERO)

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
		"patrol_speed": float(scfg.get("patrol_speed", 1.75)),
		"chase_speed": float(scfg.get("chase_speed", 2.85)),
		"return_speed": float(scfg.get("return_speed", 2.25)),
		"alert_radius": float(scfg.get("alert_radius", 6.0)),
		"idle_min": float(scfg.get("idle_min", 0.7)),
		"idle_max": float(scfg.get("idle_max", 1.3)),
		"rng_seed": idx * 97 + 19,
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
		var min_floor: float = R38_SOUTH_FLOOR_MIN_Y if is_south else BROOK_FLOOR_MIN_Y
		var sum_p: Vector3 = Vector3.ZERO
		for wi: int in range(wps.size()):
			var wp: Vector3 = wps[wi]
			var wy: float = _resolve_ground_y(wp.x, wp.z, home_y, true)
			if absf(wy - home_y) <= MAX_TERRACE_DELTA_M and wy >= min_floor:
				wps[wi] = Vector3(wp.x, wy, wp.z)
			sum_p += wps[wi]
		if not wps.is_empty():
			var c: Vector3 = sum_p / float(wps.size())
			c.y = _resolve_ground_y(c.x, c.z, home_y, true)
			m["home_centroid"] = c
			m["home_y"] = wps[0].y
		var cur_p: Vector3 = m["pos"] as Vector3
		var cy: float = _resolve_ground_y(cur_p.x, cur_p.z, float(m["home_y"]), true)
		if absf(cy - float(m["home_y"])) <= MAX_TERRACE_DELTA_M and cy >= min_floor:
			cur_p.y = cy
			m["pos"] = cur_p
			var rn: Node3D = m["root"] as Node3D
			if rn != null and is_instance_valid(rn):
				rn.position = cur_p
	_physics_synced = true


func _is_step_valid(m: Dictionary, cand_x: float, cand_z: float, use_physics: bool) -> Dictionary:
	var hc: Vector3 = m.get("home_centroid", Vector3.ZERO) as Vector3
	if hc.z > 120.0:
		if cand_x < -91.0 or cand_x > 91.0 or cand_z < R38_SOUTH_MIN_Z_BOUND or cand_z > R38_SOUTH_MAX_Z_BOUND:
			return {"ok": false}
		var home_y: float = float(m["home_y"])
		var cand_y: float = _resolve_ground_y(cand_x, cand_z, home_y, use_physics)
		if absf(cand_y - home_y) > MAX_TERRACE_DELTA_M:
			return {"ok": false}
		if cand_y < R38_SOUTH_FLOOR_MIN_Y:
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
	return super._is_step_valid(m, cand_x, cand_z, use_physics)


func _register_all_monsters_with_player_ctrl() -> void:
	for m: Dictionary in _r35_all_monsters:
		var actor: Node = m.get("actor", null) as Node
		if actor == null or not is_instance_valid(actor):
			continue
		if actor.has_method("set_silhouette_config"):
			var is_u: bool = bool(m.get("is_unique", false))
			var fill_c: Color = Color(0.98, 0.34, 0.24, 0.28)
			var rim_c: Color = Color(1.0, 0.64, 0.38, 0.82)
			# Only Unique Bosses need behind-wall silhouette; regular field monsters stay 100% clean-inked
			actor.call("set_silhouette_config", is_u, fill_c, rim_c)
		if _player_ctrl != null and _player_ctrl.has_method("register_external_tilt_actor"):
			_player_ctrl.call("register_external_tilt_actor", actor)


func trigger_monster_hit_shake(mid: String, amplitude_m: float = 0.11, duration: float = 0.16) -> void:
	var actor: R25HD2DSpriteActor = get_monster_actor(mid)
	if actor != null and actor.has_method("trigger_hit_shake"):
		actor.call("trigger_hit_shake", amplitude_m, duration)


func reset_monster_after_escape(mid: String = "") -> void:
	_post_combat_grace_sec = maxf(_post_combat_grace_sec, R35_POST_COMBAT_GRACE_SEC)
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
		m["return_grace_timer"] = R35_POST_COMBAT_GRACE_SEC
		m["question_timer"] = 1.6
		_apply_actor_tint(m, Color.WHITE)
		var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
		if actor != null and is_instance_valid(actor):
			actor.set_motion_state("walk" if str(m["state"]) == "return" else "idle", Vector3.ZERO)
			actor.set_interact_highlight(false)
			if actor.has_method("set_charge_aura"):
				actor.call("set_charge_aura", false)
		var crown: Label3D = m.get("crown_badge", null) as Label3D
		if crown != null and is_instance_valid(crown):
			crown.visible = bool(m.get("is_unique", false))
		var badge: Label3D = m.get("badge", null) as Label3D
		if badge != null and is_instance_valid(badge):
			badge.visible = false


func get_calibrated_heights() -> Dictionary:
	var out: Dictionary = super.get_calibrated_heights()
	var targets: Dictionary = (out.get("species_target_heights_m", {}) as Dictionary).duplicate(true)
	var measured_by_species: Dictionary = (out.get("measured_by_species", {}) as Dictionary).duplicate(true)
	var measured_sum: Dictionary = {}
	var measured_cnt: Dictionary = {}

	for sp: String in R38_SOUTH_SPECIES_CONFIG.keys():
		var th: float = float((R38_SOUTH_SPECIES_CONFIG[sp] as Dictionary)["target_height_m"])
		targets[sp] = th
		out[sp] = th
		measured_sum[sp] = 0.0
		measured_cnt[sp] = 0

	for m: Dictionary in _r35_all_monsters:
		var kind: String = str(m["kind"])
		if R38_SOUTH_SPECIES_CONFIG.has(kind):
			var vh: float = float(m.get("visual_h", 0.0))
			measured_sum[kind] = float(measured_sum[kind]) + vh
			measured_cnt[kind] = int(measured_cnt[kind]) + 1

	for sp2: String in R38_SOUTH_SPECIES_CONFIG.keys():
		var cnt: int = int(measured_cnt[sp2])
		measured_by_species[sp2] = snappedf(float(measured_sum[sp2]) / float(cnt), 0.001) if cnt > 0 else float(targets[sp2])

	out["species_target_heights_m"] = targets
	out["measured_by_species"] = measured_by_species
	return out


func get_monster_diagnostics() -> Dictionary:
	var d: Dictionary = super.get_monster_diagnostics()
	var sb_cnt: int = 0
	for m: Dictionary in _r35_all_monsters:
		if R38_SOUTH_SPECIES_CONFIG.has(str(m.get("kind", ""))):
			sb_cnt += 1
	d["south_bay_monster_count"] = sb_cnt
	d["total_monster_count"] = _r35_all_monsters.size()
	d["calibrated_heights"] = get_calibrated_heights()
	return d
