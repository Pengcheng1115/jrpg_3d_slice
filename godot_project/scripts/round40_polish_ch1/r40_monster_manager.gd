extends R38MonsterManager
class_name R40MonsterManager

## Round 40 Chapter 1 Monster Manager (East Trade Road + West Forest + D1 Old Windmill Clearing):
## - Preserves all 26 existing monsters (10 North Outskirts + 7 Highlands + 9 South Bay = 26).
## - Adds 10 new Chapter 1 patrols (36 total world monsters):
##     * 4x mon_road_bandit      (1.74m, Lv.7, Lv.8, Lv.8, Lv.9 along East Royal Trade Road)
##     * 1x mon_road_bandit_boss (1.92m, Lv.11 Crown Elite at (+206, 9.0, -10.0))
##     * 4x mon_moss_stalker     (1.58m, Lv.8, Lv.9, Lv.9, Lv.10 along West Forest & Old Mill)
##     * 1x mon_siphon_golem     (2.48m, Lv.12 Chapter 1 Boss at (-304.0, 9.028, 0.0))
## - All 10 Chapter 1 monsters load Mip-0 8x4 sheets from `res://assets/round40_polish_ch1/sprites/monsters/`
##   and render via `R39BattleSpriteActor` + `r39_hd2d_sprite.gdshader` (2.5D relief + grounded shadow).
## - Activates danger-zone aggro & physics across East Road, West Forest, D1 Old Windmill, South Bay,
##   and North Outskirts/Highlands, and supports `set_ch1_world_builder(builder)`.

const R40_CH1_MONSTERS_DIR: String = "res://assets/round40_polish_ch1/sprites/monsters"
const R40_ACTOR_SCRIPT_PATH: String = "res://scripts/round40_polish_ch1/r40_battle_sprite_actor.gd"
const R39_ACTOR_SCRIPT_FALLBACK_PATH: String = "res://scripts/round39_world_roads/r39_battle_sprite_actor.gd"
const R40_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"

const R40_CH1_SPECIES_CONFIG: Dictionary = {
	"mon_road_bandit": {
		"name_zh": "赤铁劫道贼",
		"title_zh": "东境商道匪徒",
		"sheet_key": "mon_road_bandit",
		"is_unique": false,
		"target_height_m": 1.74,
		"fallback_px_h": 74,
		"shadow_radius": 0.50,
		"alert_radius": 6.4,
		"patrol_speed": 1.95,
		"chase_speed": 3.05,
		"return_speed": 2.35,
		"idle_min": 0.6,
		"idle_max": 1.2,
		"lore": "活跃于东境皇家商道的赤铁团劫匪，披挂红铁肩甲并挥舞双弯刀，对过往商队强征断路税。",
	},
	"mon_road_bandit_boss": {
		"name_zh": "赤铁劫道队长·格雷",
		"title_zh": "东境商道头目",
		"sheet_key": "mon_road_bandit",
		"is_unique": true,
		"target_height_m": 1.92,
		"fallback_px_h": 74,
		"shadow_radius": 0.58,
		"alert_radius": 7.0,
		"patrol_speed": 1.75,
		"chase_speed": 2.95,
		"return_speed": 2.30,
		"idle_min": 0.8,
		"idle_max": 1.4,
		"lore": "封锁东境通世关前商道的赤铁小队头目·格雷，以双刀迅猛连斩压制行旅并护送违禁风晶箱。",
	},
	"mon_moss_stalker": {
		"name_zh": "苔皮林潜行兽",
		"title_zh": "西境古林伏击者",
		"sheet_key": "mon_moss_stalker",
		"is_unique": false,
		"target_height_m": 1.58,
		"fallback_px_h": 68,
		"shadow_radius": 0.52,
		"alert_radius": 6.6,
		"patrol_speed": 2.05,
		"chase_speed": 3.15,
		"return_speed": 2.45,
		"idle_min": 0.6,
		"idle_max": 1.1,
		"lore": "隐匿在西境翡翠林道与古磨坊遗迹之间的苔衣兽类，借树荫与残垣石爪高速突袭闯入者。",
	},
	"mon_siphon_golem": {
		"name_zh": "失控汲风魔像·零号试作",
		"title_zh": "第一章古磨坊首领",
		"sheet_key": "mon_siphon_golem",
		"is_unique": true,
		"target_height_m": 2.48,
		"fallback_px_h": 88,
		"shadow_radius": 0.92,
		"alert_radius": 7.6,
		"patrol_speed": 1.40,
		"chase_speed": 2.45,
		"return_speed": 2.05,
		"idle_min": 0.9,
		"idle_max": 1.6,
		"lore": "盘踞在 D1 西境古磨坊风脉石阵中央的古代风像，被帝国私设的黄铜汲风管路过载而陷入暴走。",
	},
}

const R40_CH1_SPAWNS: Array[Dictionary] = [
	# 5 East Royal Trade Road monsters (x = +126..+214)
	{
		"id": "bandit_east_1",
		"kind": "mon_road_bandit",
		"level": 7,
		"is_unique": false,
		"zone_zh": "东境商道前段",
		"home_y": 9.025,
		"waypoints": [
			Vector3(126.0, 9.025, -2.5),
			Vector3(135.0, 9.025, 2.5),
			Vector3(128.0, 9.025, 3.0),
		],
	},
	{
		"id": "bandit_east_2",
		"kind": "mon_road_bandit",
		"level": 8,
		"is_unique": false,
		"zone_zh": "东境凉亭南坪",
		"home_y": 9.0,
		"waypoints": [
			Vector3(152.0, 9.0, 10.0),
			Vector3(158.0, 9.0, 14.5),
			Vector3(150.0, 9.0, 15.5),
		],
	},
	{
		"id": "bandit_east_3",
		"kind": "mon_road_bandit",
		"level": 8,
		"is_unique": false,
		"zone_zh": "东境果园北坪",
		"home_y": 9.0,
		"waypoints": [
			Vector3(179.0, 9.0, -11.5),
			Vector3(187.0, 9.0, -14.5),
			Vector3(185.0, 9.0, -9.5),
		],
	},
	{
		"id": "bandit_east_4",
		"kind": "mon_road_bandit",
		"level": 9,
		"is_unique": false,
		"zone_zh": "东境关道后段",
		"home_y": 9.025,
		"waypoints": [
			Vector3(192.0, 9.025, -2.5),
			Vector3(199.0, 9.025, 2.5),
			Vector3(195.0, 9.025, 3.2),
		],
	},
	{
		"id": "bandit_boss_east_1",
		"kind": "mon_road_bandit_boss",
		"level": 11,
		"is_unique": true,
		"zone_zh": "东境通世关前坪",
		"home_y": 9.0,
		"waypoints": [
			Vector3(206.0, 9.0, -10.0),
			Vector3(212.0, 9.025, -2.5),
			Vector3(208.0, 9.025, 3.0),
			Vector3(214.0, 9.0, -10.0),
		],
	},
	# 5 West Emerald Forest & D1 Old Windmill Clearing monsters (x = -124..-308.5)
	{
		"id": "stalker_west_1",
		"kind": "mon_moss_stalker",
		"level": 8,
		"is_unique": false,
		"zone_zh": "西境翡翠林道东段",
		"home_y": 9.025,
		"waypoints": [
			Vector3(-132.0, 9.025, 0.0),
			Vector3(-124.0, 9.025, 3.0),
			Vector3(-136.0, 9.025, -3.0),
		],
	},
	{
		"id": "stalker_west_2",
		"kind": "mon_moss_stalker",
		"level": 9,
		"is_unique": false,
		"zone_zh": "西境伐木林道中段",
		"home_y": 9.025,
		"waypoints": [
			Vector3(-164.0, 9.025, -2.5),
			Vector3(-172.0, 9.025, 2.5),
			Vector3(-160.0, 9.025, 3.0),
		],
	},
	{
		"id": "stalker_west_3",
		"kind": "mon_moss_stalker",
		"level": 9,
		"is_unique": false,
		"zone_zh": "西境巡林关前道",
		"home_y": 9.025,
		"waypoints": [
			Vector3(-206.0, 9.025, -2.0),
			Vector3(-214.0, 9.025, 2.5),
			Vector3(-202.0, 9.025, 2.8),
		],
	},
	{
		"id": "stalker_mill_4",
		"kind": "mon_moss_stalker",
		"level": 10,
		"is_unique": false,
		"zone_zh": "D1 古磨坊引道",
		"home_y": 9.025,
		"waypoints": [
			Vector3(-268.0, 9.025, -2.5),
			Vector3(-276.0, 9.025, 2.5),
			Vector3(-264.0, 9.025, 2.8),
		],
	},
	{
		"id": "siphon_golem_boss_1",
		"kind": "mon_siphon_golem",
		"level": 12,
		"is_unique": true,
		"zone_zh": "D1 西境古磨坊风脉遗迹",
		"home_y": 9.028,
		"waypoints": [
			Vector3(-304.0, 9.028, 0.0),
			Vector3(-308.5, 9.028, -4.0),
			Vector3(-299.5, 9.028, -4.0),
			Vector3(-304.0, 9.028, 4.5),
		],
	},
]

var _r40_actor_script_loaded: bool = false
var _r40_actor_script: GDScript = null
var _r40_sprite_shader_loaded: bool = false
var _r40_sprite_shader: Shader = null
var _ch1_world_builder: Node = null
var _r40_tex_cache: Dictionary = {}


func set_ch1_world_builder(builder: Node) -> void:
	_ch1_world_builder = builder
	for m: Dictionary in _r35_all_monsters:
		if not R40_CH1_SPECIES_CONFIG.has(str(m.get("kind", ""))):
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
	mats: R34Materials,
	player_ctrl: Node,
	outskirts_builder: Node,
	ui_hud: Node
) -> void:
	super.setup(actors_root, mats, player_ctrl, outskirts_builder, ui_hud)
	if _actors_root != null:
		var base_idx: int = _monsters.size()
		for ci: int in range(R40_CH1_SPAWNS.size()):
			_spawn_monster(R40_CH1_SPAWNS[ci], base_idx + ci)
		_r35_all_monsters = _monsters.duplicate()
	_configure_all_monster_perf_lod()
	_register_all_monsters_with_player_ctrl()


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


func _ensure_r40_actor_script() -> GDScript:
	if not _r40_actor_script_loaded:
		_r40_actor_script_loaded = true
		if ResourceLoader.exists(R40_ACTOR_SCRIPT_PATH):
			_r40_actor_script = ResourceLoader.load(R40_ACTOR_SCRIPT_PATH) as GDScript
		if _r40_actor_script == null and ResourceLoader.exists(R39_ACTOR_SCRIPT_FALLBACK_PATH):
			_r40_actor_script = ResourceLoader.load(R39_ACTOR_SCRIPT_FALLBACK_PATH) as GDScript
	return _r40_actor_script


func _make_r36_monster_actor() -> R25HD2DSpriteActor:
	var scr: GDScript = _ensure_r40_actor_script()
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
	if not _r40_sprite_shader_loaded:
		_r40_sprite_shader_loaded = true
		if ResourceLoader.exists(R40_SPRITE_SHADER_PATH):
			_r40_sprite_shader = ResourceLoader.load(R40_SPRITE_SHADER_PATH) as Shader
	if _r40_sprite_shader != null:
		var sm: ShaderMaterial = ShaderMaterial.new()
		sm.shader = _r40_sprite_shader
		if tex != null:
			sm.set_shader_parameter("sprite_tex", tex)
		return sm
	return super._resolve_r36_battle_mat(tex)


func _get_species_config(kind: String) -> Dictionary:
	if R40_CH1_SPECIES_CONFIG.has(kind):
		return R40_CH1_SPECIES_CONFIG[kind] as Dictionary
	return super._get_species_config(kind)


func _resolve_monster_texture(kind: String) -> Texture2D:
	var sheet_key: String = kind
	if R40_CH1_SPECIES_CONFIG.has(kind):
		sheet_key = str((R40_CH1_SPECIES_CONFIG[kind] as Dictionary).get("sheet_key", kind))

	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_mat: Variant = _mats.call("get_char_sheet_texture", sheet_key)
		if t_mat is Texture2D:
			var t2d: Texture2D = t_mat as Texture2D
			if not t2d.has_mipmaps():
				return t2d

	if _r40_tex_cache.has(sheet_key):
		return _r40_tex_cache[sheet_key] as Texture2D

	if R40_CH1_SPECIES_CONFIG.has(kind):
		var res_40: String = R40_CH1_MONSTERS_DIR.path_join(sheet_key + "_sheet.png")
		var abs_40: String = ProjectSettings.globalize_path(res_40)
		if FileAccess.file_exists(abs_40):
			var img: Image = Image.load_from_file(abs_40)
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				if img.has_mipmaps():
					img.clear_mipmaps()
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				var tex40: ImageTexture = ImageTexture.create_from_image(img)
				tex40.set_meta("r40_tex_path", res_40)
				_r40_tex_cache[sheet_key] = tex40
				return tex40

	return super._resolve_monster_texture(sheet_key)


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
	return super._sample_analytic_ground_y(wx, wz, fallback_y)


func _spawn_monster(spec: Dictionary, idx: int) -> void:
	var kind: String = str(spec.get("kind", "mon_slime"))
	if not R40_CH1_SPECIES_CONFIG.has(kind):
		super._spawn_monster(spec, idx)
		return

	var mid: String = str(spec.get("id", "r40_ch1_monster_%d" % idx))
	var level: int = int(spec.get("level", 8))
	var zone_zh: String = str(spec.get("zone_zh", "西境翡翠林道"))
	var home_y: float = float(spec.get("home_y", 9.0))
	var scfg: Dictionary = _get_species_config(kind)
	var name_zh: String = str(scfg.get("name_zh", "荒野魔物"))
	var title_zh: String = str(scfg.get("title_zh", ""))
	var is_unique: bool = bool(spec.get("is_unique", scfg.get("is_unique", false)))
	var target_h: float = float(scfg.get("target_height_m", 1.70))
	var fallback_px_h: int = int(scfg.get("fallback_px_h", 74))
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
		var fb: Vector3 = Vector3(130.0, home_y, 0.0)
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
	var foot_anchor: float = float(span.get("foot_y", 92.0))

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
	_apply_monster_perf_flags(actor)
	root.add_child(actor)

	var pbadge: Variant = actor.get("_prompt_badge")
	if pbadge is Label3D and is_instance_valid(pbadge as Label3D):
		(pbadge as Label3D).position.y = visual_h + (0.64 if is_unique else 0.34)

	var crown_badge: Label3D = null
	if is_unique:
		crown_badge = Label3D.new()
		crown_badge.name = "CrownBadge"
		crown_badge.text = ("%s Lv.%d" % ["[第一章首领]" if kind == "mon_siphon_golem" else "[冠名精英]", level])
		crown_badge.font_size = 22
		crown_badge.pixel_size = 0.011
		crown_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		crown_badge.modulate = Color("#FFE37A")
		crown_badge.outline_modulate = Color("#241508")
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

	var init_dir: Vector3 = (wps[1] - wps[0]) if wps.size() > 1 else Vector3(1.0, 0.0, 0.0)
	init_dir.y = 0.0
	if init_dir.length_squared() < 0.001:
		init_dir = Vector3(1.0, 0.0, 0.0)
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
		"patrol_speed": float(scfg.get("patrol_speed", 1.85)),
		"chase_speed": float(scfg.get("chase_speed", 2.95)),
		"return_speed": float(scfg.get("return_speed", 2.30)),
		"alert_radius": float(scfg.get("alert_radius", 6.4)),
		"idle_min": float(scfg.get("idle_min", 0.6)),
		"idle_max": float(scfg.get("idle_max", 1.2)),
		"rng_seed": idx * 97 + 23,
		"defeated": false,
		"respawn_timer": 0.0,
		"in_combat": false,
		"tint": Color.WHITE,
	}
	_monsters.append(entry)
	_monster_by_id[mid] = entry


func _is_player_in_danger_zone(player_pos: Vector3) -> bool:
	if player_pos.z <= SAFE_CAMP_MAX_Z:
		return true
	if player_pos.z >= 158.0:
		return true
	if player_pos.x >= 112.0 and absf(player_pos.z) <= 44.0:
		return true
	if player_pos.x <= -112.0 and absf(player_pos.z) <= 46.0:
		return true
	return false


func _should_use_physics(player_pos: Vector3) -> bool:
	if player_pos.z <= PHYSICS_ACTIVE_MIN_Z:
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
		var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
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
		var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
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
			if rel < RECOIL_DURATION_SEC:
				rel = minf(RECOIL_DURATION_SEC, rel + step_dt)
				m["recoil_elapsed"] = rel
				var r_from: Vector3 = m["recoil_from"] as Vector3
				var r_to: Vector3 = m["recoil_to"] as Vector3
				var alpha: float = 1.0 - pow(1.0 - (rel / RECOIL_DURATION_SEC), 2.0)
				var next_p: Vector3 = r_from.lerp(r_to, alpha)
				next_p.y = _resolve_ground_y(next_p.x, next_p.z, float(m["home_y"]), use_physics)
				m["pos"] = next_p
				root.position = next_p
				if actor != null:
					var rdir: Vector3 = r_to - r_from
					rdir.y = 0.0
					if rdir.length_squared() > 0.0001:
						actor.set_facing_dir(rdir.normalized())
					actor.set_motion_state("walk", (r_to - r_from) / RECOIL_DURATION_SEC)
			else:
				if actor != null:
					if dist_player_xz < 6.0 and to_player_xz.length_squared() > 0.001:
						actor.set_facing_dir(Vector3(to_player_xz.x, 0.0, to_player_xz.y))
					actor.set_motion_state("idle", Vector3.ZERO)
			if float(m["state_timer"]) >= COOLDOWN_SEC:
				_set_monster_state(m, "return" if dist_home_xz > 3.5 else "patrol")
				m["question_timer"] = 0.0

		elif st == "alert":
			if actor != null and to_player_xz.length_squared() > 0.001:
				var fdir: Vector3 = Vector3(to_player_xz.x, 0.0, to_player_xz.y).normalized()
				m["facing"] = fdir
				actor.set_facing_dir(fdir)
				actor.set_motion_state("idle", Vector3.ZERO)
			if grace_active or not player_in_danger_zone or dist_home_xz > R35_LEASH_RADIUS_M or dist_player_xz > alert_radius + 1.6:
				_set_monster_state(m, "return")
			elif float(m["state_timer"]) >= R35_ALERT_DURATION_SEC and not effective_modal_busy:
				_set_monster_state(m, "chase")

		elif st == "chase":
			if effective_modal_busy:
				if actor != null:
					actor.set_motion_state("idle", Vector3.ZERO)
			elif grace_active or not player_in_danger_zone or dist_home_xz > R35_LEASH_RADIUS_M or dist_player_xz > R35_LEASH_RADIUS_M + 1.2:
				_set_monster_state(m, "return")
			elif dist_player_xz <= R35_PROXIMITY_ENCOUNTER_DIST_M and dist_player_dy <= 1.5:
				trigger_outskirts_encounter(str(m["id"]), "proximity")
			else:
				var next_from_home: float = Vector2(player_pos.x - centroid.x, player_pos.z - centroid.z).length()
				if next_from_home > R35_LEASH_RADIUS_M + 2.0 and dist_home_xz > R35_LEASH_RADIUS_M - 0.5:
					_set_monster_state(m, "return")
				else:
					var mv: Dictionary = _try_move_monster(m, to_player_xz, float(m["chase_speed"]), step_dt, use_physics)
					if bool(mv.get("moved", false)):
						m["chase_blocked_timer"] = 0.0
						var np: Vector3 = mv["pos"] as Vector3
						var ndir: Vector3 = mv["dir"] as Vector3
						var post_home_d: float = Vector2(np.x - centroid.x, np.z - centroid.z).length()
						if post_home_d <= R35_LEASH_RADIUS_M + 0.35:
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
				and dist_home_xz <= R35_LEASH_RADIUS_M - 1.0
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
		var home_y: float = float(m["home_y"])
		var cand_y: float = _resolve_ground_y(cand_x, cand_z, home_y, use_physics)
		if absf(cand_y - home_y) > MAX_TERRACE_DELTA_M or cand_y < BROOK_FLOOR_MIN_Y:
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


func get_calibrated_heights() -> Dictionary:
	var out: Dictionary = super.get_calibrated_heights()
	var targets: Dictionary = (out.get("species_target_heights_m", {}) as Dictionary).duplicate(true)
	var measured_by_species: Dictionary = (out.get("measured_by_species", {}) as Dictionary).duplicate(true)
	var measured_sum: Dictionary = {}
	var measured_cnt: Dictionary = {}

	for sp: String in R40_CH1_SPECIES_CONFIG.keys():
		var th: float = float((R40_CH1_SPECIES_CONFIG[sp] as Dictionary)["target_height_m"])
		targets[sp] = th
		out[sp] = th
		measured_sum[sp] = 0.0
		measured_cnt[sp] = 0

	for m: Dictionary in _r35_all_monsters:
		var kind: String = str(m["kind"])
		if R40_CH1_SPECIES_CONFIG.has(kind):
			var vh: float = float(m.get("visual_h", 0.0))
			measured_sum[kind] = float(measured_sum[kind]) + vh
			measured_cnt[kind] = int(measured_cnt[kind]) + 1

	for sp2: String in R40_CH1_SPECIES_CONFIG.keys():
		var cnt: int = int(measured_cnt[sp2])
		measured_by_species[sp2] = snappedf(float(measured_sum[sp2]) / float(cnt), 0.001) if cnt > 0 else float(targets[sp2])

	out["species_target_heights_m"] = targets
	out["measured_by_species"] = measured_by_species
	return out


func get_monster_diagnostics() -> Dictionary:
	var d: Dictionary = super.get_monster_diagnostics()
	var ch1_cnt: int = 0
	var east_cnt: int = 0
	var west_cnt: int = 0
	for m: Dictionary in _r35_all_monsters:
		if R40_CH1_SPECIES_CONFIG.has(str(m.get("kind", ""))):
			ch1_cnt += 1
			var hc: Vector3 = m.get("home_centroid", Vector3.ZERO) as Vector3
			if hc.x > 0.0:
				east_cnt += 1
			else:
				west_cnt += 1
	d["ch1_monster_count"] = ch1_cnt
	d["east_road_monster_count"] = east_cnt
	d["west_mill_monster_count"] = west_cnt
	d["total_monster_count"] = _r35_all_monsters.size()
	d["calibrated_heights"] = get_calibrated_heights()
	return d
