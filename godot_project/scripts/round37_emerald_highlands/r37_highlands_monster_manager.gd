extends R36OutskirtsMonsterManager
class_name R37HighlandsMonsterManager

## Round 37 Windchime Emerald Valley & Cloudcliff Highlands Monster Manager.
## - Preserves all 10 North Outskirts monsters (`mon_slime`, `mon_wolf`, `mon_skeleton`, `mon_ruin_knight`).
## - Adds 7 new Highland patrol monsters across Zones 6..9 (`z = -290..-455`) using `R36BattleSpriteActor`:
##     * 3x mon_boar (`target_height_m: 1.18m`, Lv.8, Lv.9, Lv.10)
##     * 3x mon_wind_hawk (`target_height_m: 1.32m`, Lv.9, Lv.10, Lv.11)
##     * 1x mon_cliff_golem (`target_height_m: 2.45m`, Lv.13 Unique Boss guarding +26m Altar)
## - Expands walkable patrol bounds cleanly to `z >= -456.0` with Emerald Lake water avoidance.

const R37_CHARS_DIR: String = "res://assets/round37_emerald_highlands/sprites/chars"
const R37_MIN_Z_BOUND: float = -456.0

const R37_SPECIES_CONFIG: Dictionary = {
	"mon_boar": {
		"name_zh": "翠谷棘背岩猪",
		"title_zh": "风蚀高地猛兽",
		"is_unique": false,
		"target_height_m": 1.18,
		"fallback_px_h": 56,
		"shadow_radius": 0.50,
		"alert_radius": 5.8,
		"patrol_speed": 1.65,
		"chase_speed": 2.85,
		"return_speed": 2.25,
		"idle_min": 0.8,
		"idle_max": 1.4,
		"lore": "栖息在风蚀双峡与琥珀花海梯田的重甲岩猪，背脊生满青岩尖棘，受惊后会发出裂地冲锋。",
	},
	"mon_wind_hawk": {
		"name_zh": "风铃岚羽隼",
		"title_zh": "翠瀑云岭掠空者",
		"is_unique": false,
		"target_height_m": 1.32,
		"fallback_px_h": 60,
		"shadow_radius": 0.46,
		"alert_radius": 6.4,
		"patrol_speed": 2.05,
		"chase_speed": 3.10,
		"return_speed": 2.45,
		"idle_min": 0.6,
		"idle_max": 1.2,
		"lore": "常年盘旋于翡翠溪瀑与古风车丘上空的翠金翼猛禽，振翅可卷起高速风铃气刃。",
	},
	"mon_cliff_golem": {
		"name_zh": "古钟风神魔像·赛菲尔",
		"title_zh": "云崖风神守卫",
		"is_unique": true,
		"target_height_m": 2.45,
		"fallback_px_h": 93,
		"shadow_radius": 0.78,
		"alert_radius": 7.2,
		"patrol_speed": 1.40,
		"chase_speed": 2.35,
		"return_speed": 2.00,
		"idle_min": 1.0,
		"idle_max": 1.7,
		"lore": "镇守 +26m 云崖风神古祭坛的太古巨像，胸腹嵌有鸣钟核心，举手投足皆带山岳崩裂之势。",
	},
}

const R37_HIGHLANDS_SPAWNS: Array[Dictionary] = [
	# 3x mon_boar (Lv.8, Lv.9, Lv.10)
	{
		"id": "boar_gate_1",
		"kind": "mon_boar",
		"level": 8,
		"is_unique": false,
		"zone_zh": "风蚀石门东坡",
		"home_y": 14.0,
		"waypoints": [
			Vector3(9.5, 14.0, -316.0),
			Vector3(15.0, 14.0, -320.0),
			Vector3(9.5, 14.0, -324.5),
		],
	},
	{
		"id": "boar_terrace1_1",
		"kind": "mon_boar",
		"level": 9,
		"is_unique": false,
		"zone_zh": "琥珀花海一层",
		"home_y": 14.0,
		"waypoints": [
			Vector3(-24.5, 14.0, -354.5),
			Vector3(-17.5, 14.0, -352.0),
			Vector3(-23.5, 14.0, -361.5),
		],
	},
	{
		"id": "boar_terrace2_1",
		"kind": "mon_boar",
		"level": 10,
		"is_unique": false,
		"zone_zh": "琥珀花海二层",
		"home_y": 17.5,
		"waypoints": [
			Vector3(-46.5, 17.5, -342.0),
			Vector3(-35.5, 17.5, -344.5),
			Vector3(-52.5, 17.5, -348.0),
		],
	},
	# 3x mon_wind_hawk (Lv.9, Lv.10, Lv.11)
	{
		"id": "hawk_lake_west_1",
		"kind": "mon_wind_hawk",
		"level": 9,
		"is_unique": false,
		"zone_zh": "翡翠池西岸",
		"home_y": 14.0,
		"waypoints": [
			Vector3(14.2, 14.0, -351.0),
			Vector3(16.0, 14.0, -356.5),
			Vector3(13.5, 14.0, -356.0),
		],
	},
	{
		"id": "hawk_pavilion_shore_1",
		"kind": "mon_wind_hawk",
		"level": 10,
		"is_unique": false,
		"zone_zh": "翡翠飞瀑北岸",
		"home_y": 14.0,
		"waypoints": [
			Vector3(46.0, 14.0, -397.5),
			Vector3(53.0, 14.0, -399.0),
			Vector3(44.5, 14.0, -401.5),
		],
	},
	{
		"id": "hawk_windmill_ridge_1",
		"kind": "mon_wind_hawk",
		"level": 11,
		"is_unique": false,
		"zone_zh": "古风车岭高坡",
		"home_y": 17.5,
		"waypoints": [
			Vector3(-35.5, 17.5, -393.0),
			Vector3(-42.5, 17.5, -396.5),
			Vector3(-35.0, 17.5, -399.0),
		],
	},
	# 1x Lv.13 Unique Boss mon_cliff_golem at +26m Cloudcliff Windbell Altar
	{
		"id": "cliff_golem_boss_1",
		"kind": "mon_cliff_golem",
		"level": 13,
		"is_unique": true,
		"zone_zh": "云崖风神古祭坛",
		"home_y": 26.0,
		"waypoints": [
			Vector3(0.0, 26.0, -430.0),
			Vector3(-4.5, 26.0, -427.0),
			Vector3(4.5, 26.0, -427.0),
			Vector3(0.0, 26.0, -434.5),
		],
	},
]

var _r37_tex_cache: Dictionary = {}


func setup(
	actors_root: Node3D,
	mats: R34Materials,
	player_ctrl: Node,
	outskirts_builder: Node,
	ui_hud: Node
) -> void:
	super.setup(actors_root, mats, player_ctrl, outskirts_builder, ui_hud)
	if _actors_root == null:
		return

	var base_idx: int = MONSTER_SPAWNS.size() + R35_EXTRA_SPAWNS.size()
	for hi: int in range(R37_HIGHLANDS_SPAWNS.size()):
		_spawn_monster(R37_HIGHLANDS_SPAWNS[hi], base_idx + hi)

	_r35_all_monsters = _monsters.duplicate()


func _get_species_config(kind: String) -> Dictionary:
	if R37_SPECIES_CONFIG.has(kind):
		return R37_SPECIES_CONFIG[kind] as Dictionary
	return R35_SPECIES_CONFIG.get(kind, R35_SPECIES_CONFIG["mon_slime"]) as Dictionary


func _resolve_monster_texture(kind: String) -> Texture2D:
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_mat: Variant = _mats.call("get_char_sheet_texture", kind)
		if t_mat is Texture2D:
			var t2d: Texture2D = t_mat as Texture2D
			if not t2d.has_mipmaps():
				return t2d

	if _r37_tex_cache.has(kind):
		return _r37_tex_cache[kind] as Texture2D

	var res_37: String = R37_CHARS_DIR.path_join(kind + "_sheet.png")
	var abs_37: String = ProjectSettings.globalize_path(res_37)
	if FileAccess.file_exists(abs_37):
		var img: Image = Image.load_from_file(abs_37)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.has_mipmaps():
				img.clear_mipmaps()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			var tex37: ImageTexture = ImageTexture.create_from_image(img)
			tex37.set_meta("r37_tex_path", res_37)
			_r37_tex_cache[kind] = tex37
			return tex37
	elif ResourceLoader.exists(res_37):
		var r37: Resource = ResourceLoader.load(res_37)
		if r37 is Texture2D:
			var tr37: Texture2D = r37 as Texture2D
			if not tr37.has_mipmaps():
				_r37_tex_cache[kind] = tr37
				return tr37
			var src_img: Image = tr37.get_image()
			if src_img != null and not src_img.is_empty():
				var clean: Image = src_img.duplicate() as Image
				clean.clear_mipmaps()
				var tex_clean: ImageTexture = ImageTexture.create_from_image(clean)
				tex_clean.set_meta("r37_tex_path", res_37)
				_r37_tex_cache[kind] = tex_clean
				return tex_clean

	return super._resolve_monster_texture(kind)


func _spawn_monster(spec: Dictionary, idx: int) -> void:
	var kind: String = str(spec.get("kind", "mon_slime"))
	if not R37_SPECIES_CONFIG.has(kind):
		super._spawn_monster(spec, idx)
		return

	var mid: String = str(spec.get("id", "r37_monster_%d" % idx))
	var level: int = int(spec.get("level", 8))
	var zone_zh: String = str(spec.get("zone_zh", "风鸣翠谷"))
	var home_y: float = float(spec.get("home_y", 14.0))
	var scfg: Dictionary = _get_species_config(kind)
	var name_zh: String = str(scfg.get("name_zh", "高地魔物"))
	var title_zh: String = str(scfg.get("title_zh", ""))
	var is_unique: bool = bool(spec.get("is_unique", scfg.get("is_unique", false)))
	var target_h: float = float(scfg.get("target_height_m", 1.25))
	var fallback_px_h: int = int(scfg.get("fallback_px_h", 58))
	var shadow_radius: float = float(scfg.get("shadow_radius", 0.50))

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
		var fb: Vector3 = Vector3(0.0, home_y, -315.0)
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
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.013, 0.036)
	var visual_h: float = float(px_h) * px_size_m
	var cols_cnt: int = 8 if (tex == null or tex.get_width() >= 700) else 6

	var actor: R25HD2DSpriteActor = _make_r36_monster_actor()
	actor.name = "Actor_%s" % mid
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
	root.add_child(actor)

	var pbadge: Variant = actor.get("_prompt_badge")
	if pbadge is Label3D and is_instance_valid(pbadge as Label3D):
		(pbadge as Label3D).position.y = visual_h + (0.64 if is_unique else 0.34)

	var crown_badge: Label3D = null
	if is_unique:
		crown_badge = Label3D.new()
		crown_badge.name = "CrownBadge"
		crown_badge.text = "[冠名精英] Lv.%d" % level
		crown_badge.font_size = 22
		crown_badge.pixel_size = 0.011
		crown_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		crown_badge.modulate = Color("#FFE37A")
		crown_badge.outline_modulate = Color("#2B1A06")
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

	var init_dir: Vector3 = (wps[1] - wps[0]) if wps.size() > 1 else Vector3(0.0, 0.0, 1.0)
	init_dir.y = 0.0
	if init_dir.length_squared() < 0.001:
		init_dir = Vector3(0.0, 0.0, 1.0)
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
		"patrol_speed": float(scfg.get("patrol_speed", 1.65)),
		"chase_speed": float(scfg.get("chase_speed", 2.85)),
		"return_speed": float(scfg.get("return_speed", 2.25)),
		"alert_radius": float(scfg.get("alert_radius", 5.8)),
		"idle_min": float(scfg.get("idle_min", 0.8)),
		"idle_max": float(scfg.get("idle_max", 1.4)),
		"rng_seed": idx * 97 + 13,
		"defeated": false,
		"respawn_timer": 0.0,
		"in_combat": false,
		"tint": Color.WHITE,
	}
	_monsters.append(entry)
	_monster_by_id[mid] = entry


func _is_step_valid(m: Dictionary, cand_x: float, cand_z: float, use_physics: bool) -> Dictionary:
	if cand_x < -86.5 or cand_x > 86.5 or cand_z > -155.5 or cand_z < R37_MIN_Z_BOUND:
		return {"ok": false}
	var home_y: float = float(m["home_y"])
	var cand_y: float = _resolve_ground_y(cand_x, cand_z, home_y, use_physics)
	if absf(cand_y - home_y) > MAX_TERRACE_DELTA_M:
		return {"ok": false}
	if cand_y < BROOK_FLOOR_MIN_Y:
		return {"ok": false}
	# Keep Zone 7 patrols clear of Emerald Alpine Pool water (H_WATER_Y = 11.40m)
	if cand_x >= 27.5 and cand_x <= 78.5 and cand_z >= -394.5 and cand_z <= -339.5 and cand_y < 12.1:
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


func get_calibrated_heights() -> Dictionary:
	var out: Dictionary = super.get_calibrated_heights()
	var targets: Dictionary = (out.get("species_target_heights_m", {}) as Dictionary).duplicate(true)
	var measured_by_species: Dictionary = (out.get("measured_by_species", {}) as Dictionary).duplicate(true)
	var measured_sum: Dictionary = {}
	var measured_cnt: Dictionary = {}

	for sp: String in R37_SPECIES_CONFIG.keys():
		var th: float = float((R37_SPECIES_CONFIG[sp] as Dictionary)["target_height_m"])
		targets[sp] = th
		out[sp] = th
		measured_sum[sp] = 0.0
		measured_cnt[sp] = 0

	for m: Dictionary in _r35_all_monsters:
		var kind: String = str(m["kind"])
		if R37_SPECIES_CONFIG.has(kind):
			var vh: float = float(m.get("visual_h", 0.0))
			measured_sum[kind] = float(measured_sum[kind]) + vh
			measured_cnt[kind] = int(measured_cnt[kind]) + 1

	for sp2: String in R37_SPECIES_CONFIG.keys():
		var cnt: int = int(measured_cnt[sp2])
		measured_by_species[sp2] = snappedf(float(measured_sum[sp2]) / float(cnt), 0.001) if cnt > 0 else float(targets[sp2])

	out["species_target_heights_m"] = targets
	out["measured_by_species"] = measured_by_species
	return out


func get_monster_diagnostics() -> Dictionary:
	var d: Dictionary = super.get_monster_diagnostics()
	var hl_cnt: int = 0
	for m: Dictionary in _r35_all_monsters:
		if R37_SPECIES_CONFIG.has(str(m.get("kind", ""))):
			hl_cnt += 1
	d["highlands_monster_count"] = hl_cnt
	d["total_monster_count"] = _r35_all_monsters.size()
	d["calibrated_heights"] = get_calibrated_heights()
	return d
