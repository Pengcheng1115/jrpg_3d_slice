extends R34OutskirtsMonsterManager
class_name R35OutskirtsMonsterManager

## Round 35 Calibrated North Outskirts Ecology & Seamless Combat Bridge.
## - Calibrated 3D monster-to-human proportions (party Aren/Lina/Mia = 1.62m, Baron = 1.70m):
##     * mon_slime:       0.85m (down from 1.15m)
##     * mon_wolf:        1.05m (down from 1.42m)
##     * mon_skeleton:    1.64m (humanoid match to 1.62m Aren)
##     * mon_ruin_knight: 2.05m (NEW 10th field monster `ruin_knight_boss_1`, Lv.9 Unique Elite)
## - Live Seamless Combat Bridge (`r35_live_combat_bridge = true`):
##     * Suppresses R34 placeholder dialog/toast on encounter trigger
##     * Pauses patrol AI on engaged `active_combat_ids` while letting `R35CombatEngine`
##       drive the exact in-world monster node via `set_monster_combat_pose`
##     * Tracks defeated monsters + respawn timers cleanly (`mark_monster_defeated`, `restore_all_monsters`)

const R35_CHARS_DIR: String = "res://assets/round35_xc_systems/sprites/chars"

const R35_ALERT_RADIUS_BY_KIND: Dictionary = {
	"mon_slime": 4.9,
	"mon_wolf": 5.5,
	"mon_skeleton": 5.6,
	"mon_ruin_knight": 6.2,
}
const R35_ALERT_DURATION_SEC: float = 0.90
const R35_LEASH_RADIUS_M: float = 9.5
const R35_PROXIMITY_ENCOUNTER_DIST_M: float = 1.35
const R35_POST_COMBAT_GRACE_SEC: float = 6.0
const R35_DEFAULT_RESPAWN_SEC: float = 120.0

const R35_SPECIES_CONFIG: Dictionary = {
	"mon_slime": {
		"name_zh": "草原绿芽史莱姆",
		"title_zh": "北郊初阶魔物",
		"is_unique": false,
		"target_height_m": 0.85,
		"fallback_px_h": 47,
		"shadow_radius": 0.38,
		"alert_radius": 4.9,
		"patrol_speed": 1.25,
		"chase_speed": 2.0,
		"return_speed": 1.95,
		"idle_min": 0.9,
		"idle_max": 1.6,
		"lore": "吸收晨风草原露水成长的半透明史莱姆，头顶嫩芽遇敌时会剧烈摇晃并弹跳冲撞。",
	},
	"mon_wolf": {
		"name_zh": "晨风灰鬃野狼",
		"title_zh": "翠溪林地巡猎者",
		"is_unique": false,
		"target_height_m": 1.05,
		"fallback_px_h": 47,
		"shadow_radius": 0.48,
		"alert_radius": 5.5,
		"patrol_speed": 1.85,
		"chase_speed": 2.6,
		"return_speed": 2.35,
		"idle_min": 0.8,
		"idle_max": 1.3,
		"lore": "活跃在翠溪松林两岸的灰鬃群狼，嗅觉敏锐，常与同伴在林间巡哨扑袭落单旅人。",
	},
	"mon_skeleton": {
		"name_zh": "古遗迹哨兵骷髅",
		"title_zh": "石环旧卫士",
		"is_unique": false,
		"target_height_m": 1.64,
		"fallback_px_h": 69,
		"shadow_radius": 0.46,
		"alert_radius": 5.6,
		"patrol_speed": 1.50,
		"chase_speed": 2.3,
		"return_speed": 2.15,
		"idle_min": 0.9,
		"idle_max": 1.5,
		"lore": "受古代风蚀符文石碑魔力牵引的残破卫士，披着石青旧袍持剑盾在石环间日夜巡行。",
	},
	"mon_ruin_knight": {
		"name_zh": "古碑疾风骑士 · 阿尔瓦",
		"title_zh": "冠名精英",
		"is_unique": true,
		"target_height_m": 2.05,
		"fallback_px_h": 93,
		"shadow_radius": 0.62,
		"alert_radius": 6.2,
		"patrol_speed": 1.65,
		"chase_speed": 2.6,
		"return_speed": 2.25,
		"idle_min": 0.9,
		"idle_max": 1.5,
		"lore": "盘踞在北郊古遗迹北环的冠名风蚀骑士，身披青铜符文重甲、手持裂空大剑守望古代石碑。",
	},
}

const R35_EXTRA_SPAWNS: Array[Dictionary] = [
	{
		"id": "ruin_knight_boss_1",
		"kind": "mon_ruin_knight",
		"level": 9,
		"is_unique": true,
		"zone_zh": "古遗迹北环坛",
		"home_y": 12.0,
		"waypoints": [
			Vector3(0.0, 12.0, -264.0),
			Vector3(-4.8, 12.0, -262.0),
			Vector3(4.8, 12.0, -262.0),
		],
	},
]

var r35_live_combat_bridge: bool = true
var active_combat_ids: Array[String] = []
var _r35_all_monsters: Array[Dictionary] = []
var _r35_tex_cache: Dictionary = {}
var _post_combat_grace_sec: float = 0.0


func setup(
	actors_root: Node3D,
	mats: R34Materials,
	player_ctrl: Node,
	outskirts_builder: Node,
	ui_hud: Node
) -> void:
	active_combat_ids.clear()
	_r35_all_monsters.clear()
	_post_combat_grace_sec = 0.0
	super.setup(actors_root, mats, player_ctrl, outskirts_builder, ui_hud)
	if _actors_root == null:
		return

	var base_idx: int = MONSTER_SPAWNS.size()
	for ei: int in range(R35_EXTRA_SPAWNS.size()):
		_spawn_monster(R35_EXTRA_SPAWNS[ei], base_idx + ei)

	_r35_all_monsters = _monsters.duplicate()


func _resolve_monster_texture(kind: String) -> Texture2D:
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_mat: Texture2D = _mats.call("get_char_sheet_texture", kind) as Texture2D
		if t_mat != null and not t_mat.has_mipmaps():
			return t_mat

	if _r35_tex_cache.has(kind):
		return _r35_tex_cache[kind] as Texture2D

	var res_35: String = R35_CHARS_DIR.path_join(kind + "_sheet.png")
	var abs_35: String = ProjectSettings.globalize_path(res_35)
	if FileAccess.file_exists(abs_35):
		var img: Image = Image.load_from_file(abs_35)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.has_mipmaps():
				img.clear_mipmaps()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			var tex35: ImageTexture = ImageTexture.create_from_image(img)
			_r35_tex_cache[kind] = tex35
			return tex35
	elif ResourceLoader.exists(res_35):
		var r35: Resource = ResourceLoader.load(res_35)
		if r35 is Texture2D:
			var tr35: Texture2D = r35 as Texture2D
			if not tr35.has_mipmaps():
				_r35_tex_cache[kind] = tr35
				return tr35
			var src_img: Image = tr35.get_image()
			if src_img != null and not src_img.is_empty():
				var clean: Image = src_img.duplicate() as Image
				clean.clear_mipmaps()
				var tex_clean: ImageTexture = ImageTexture.create_from_image(clean)
				_r35_tex_cache[kind] = tex_clean
				return tex_clean

	return super._resolve_monster_texture(kind)


func _spawn_monster(spec: Dictionary, idx: int) -> void:
	var mid: String = str(spec.get("id", "monster_%d" % idx))
	var kind: String = str(spec.get("kind", "mon_slime"))
	var level: int = int(spec.get("level", 2))
	var zone_zh: String = str(spec.get("zone_zh", "晨风北郊"))
	var home_y: float = float(spec.get("home_y", 9.0))
	var scfg: Dictionary = R35_SPECIES_CONFIG.get(kind, R35_SPECIES_CONFIG["mon_slime"]) as Dictionary
	var name_zh: String = str(scfg.get("name_zh", "北郊魔物"))
	var title_zh: String = str(scfg.get("title_zh", ""))
	var is_unique: bool = bool(spec.get("is_unique", scfg.get("is_unique", false)))
	var target_h: float = float(scfg.get("target_height_m", 1.05))
	var fallback_px_h: int = int(scfg.get("fallback_px_h", 47))
	var shadow_radius: float = float(scfg.get("shadow_radius", 0.44))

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
	var base_mat: ShaderMaterial = _resolve_base_sprite_mat(tex)
	var span: Dictionary = _measure_cell_visual_span(tex, fallback_px_h)
	var px_h: int = int(span.get("px_h", fallback_px_h))
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.013, 0.034)
	var visual_h: float = float(px_h) * px_size_m

	var actor: R25HD2DSpriteActor = R25HD2DSpriteActor.new()
	actor.name = "Actor_%s" % mid
	actor.setup_character(kind, tex, base_mat, {
		"cols": 6,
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
		(pbadge as Label3D).position.y = visual_h + (0.42 if is_unique else 0.22)

	var crown_badge: Label3D = null
	if is_unique:
		crown_badge = Label3D.new()
		crown_badge.name = "CrownBadge"
		crown_badge.text = "[冠名精英] Lv.%d" % level
		crown_badge.font_size = 24
		crown_badge.pixel_size = 0.011
		crown_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		crown_badge.modulate = Color("#FFE37A")
		crown_badge.outline_modulate = Color("#2B1A06")
		crown_badge.outline_size = 10
		crown_badge.render_priority = 4
		crown_badge.outline_render_priority = 3
		crown_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crown_badge.no_depth_test = false
		if _badge_font != null:
			crown_badge.font = _badge_font
		crown_badge.position = Vector3(0.0, visual_h + 0.16, 0.0)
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
	status_badge.position = Vector3(0.0, visual_h + (0.50 if is_unique else 0.32), 0.0)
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
		"badge_lbl": status_badge,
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
		"chase_speed": float(scfg.get("chase_speed", 2.3)),
		"return_speed": float(scfg.get("return_speed", 2.1)),
		"alert_radius": float(scfg.get("alert_radius", R35_ALERT_RADIUS_BY_KIND.get(kind, 5.2))),
		"idle_min": float(scfg.get("idle_min", 0.8)),
		"idle_max": float(scfg.get("idle_max", 1.5)),
		"rng_seed": idx * 97 + 13,
		"defeated": false,
		"respawn_timer": 0.0,
		"in_combat": false,
		"tint": Color.WHITE,
	}
	_monsters.append(entry)
	_monster_by_id[mid] = entry


func _apply_actor_tint(m: Dictionary, tint: Color) -> void:
	var prev_tint: Color = m.get("tint", Color.WHITE) as Color
	if prev_tint.is_equal_approx(tint):
		return
	m["tint"] = tint
	var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
	if actor == null or not is_instance_valid(actor):
		return
	var mat_v: Variant = actor.get("_mat")
	if mat_v is ShaderMaterial:
		(mat_v as ShaderMaterial).set_shader_parameter("tint", tint)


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

	var use_physics: bool = (player_pos.z <= PHYSICS_ACTIVE_MIN_Z)
	var player_in_danger_zone: bool = (player_pos.z <= SAFE_CAMP_MAX_Z)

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
		var alert_radius: float = float(m.get("alert_radius", R35_ALERT_RADIUS_BY_KIND.get(str(m.get("kind", "")), 5.2)))

		m["state_timer"] = float(m["state_timer"]) + step_dt
		var st: String = str(m["state"])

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


func has_monster(id: String) -> bool:
	return _monster_by_id.has(id)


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
			var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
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
				m["recoil_elapsed"] = RECOIL_DURATION_SEC
				_apply_actor_tint(m, Color.WHITE)


func clear_combat_engaged_monsters() -> void:
	_post_combat_grace_sec = R35_POST_COMBAT_GRACE_SEC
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

	var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
	if actor != null and is_instance_valid(actor):
		actor.set_facing_dir(fdir)
		actor.set_motion_state(anim_mode, Vector3.ZERO)
		actor.set_interact_highlight(false)

	_apply_actor_tint(m, tint)


func mark_monster_defeated(id: String, respawn_sec: float = R35_DEFAULT_RESPAWN_SEC) -> void:
	_post_combat_grace_sec = R35_POST_COMBAT_GRACE_SEC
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
	var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
	if actor != null and is_instance_valid(actor):
		actor.set_interact_highlight(false)


func restore_all_monsters() -> void:
	active_combat_ids.clear()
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
		var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
		if actor != null and is_instance_valid(actor):
			actor.set_motion_state("idle", Vector3.ZERO)
			actor.set_interact_highlight(false)
		_apply_actor_tint(m, Color.WHITE)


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
	_apply_actor_tint(m, Color.WHITE)
	var root: Node3D = m.get("root", null) as Node3D
	if root != null and is_instance_valid(root):
		root.visible = true
	super.set_monster_showcase_state(monster_id, pos, alert_on, face_dir)
	var badge: Label3D = m.get("badge", null) as Label3D
	var visual_h: float = float(m.get("visual_h", 1.3))
	if badge != null and is_instance_valid(badge) and bool(m.get("is_unique", false)):
		badge.position = Vector3(0.0, visual_h + 0.50, 0.0)


func trigger_outskirts_encounter(monster_id: String, reason: String = "interact") -> Dictionary:
	if not r35_live_combat_bridge:
		return super.trigger_outskirts_encounter(monster_id, reason)

	if not _monster_by_id.has(monster_id):
		return {
			"ok": false,
			"monster_id": monster_id,
			"reason": reason,
			"battle_hook_ready": true,
			"error": "monster_not_found",
		}

	var m: Dictionary = _monster_by_id[monster_id] as Dictionary
	if bool(m.get("defeated", false)) or bool(m.get("in_combat", false)):
		return {
			"ok": false,
			"monster_id": monster_id,
			"reason": reason,
			"battle_hook_ready": true,
			"error": "monster_unavailable",
		}

	_encounter_count += 1
	var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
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


func get_calibrated_heights() -> Dictionary:
	var targets: Dictionary = {
		"mon_slime": float((R35_SPECIES_CONFIG["mon_slime"] as Dictionary)["target_height_m"]),
		"mon_wolf": float((R35_SPECIES_CONFIG["mon_wolf"] as Dictionary)["target_height_m"]),
		"mon_skeleton": float((R35_SPECIES_CONFIG["mon_skeleton"] as Dictionary)["target_height_m"]),
		"mon_ruin_knight": float((R35_SPECIES_CONFIG["mon_ruin_knight"] as Dictionary)["target_height_m"]),
	}
	var measured_by_id: Dictionary = {}
	var measured_sum: Dictionary = {}
	var measured_cnt: Dictionary = {}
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

	return {
		"mon_slime": float(targets["mon_slime"]),
		"mon_wolf": float(targets["mon_wolf"]),
		"mon_skeleton": float(targets["mon_skeleton"]),
		"mon_ruin_knight": float(targets["mon_ruin_knight"]),
		"species_target_heights_m": targets,
		"measured_by_species": measured_by_species,
		"measured_by_id": measured_by_id,
	}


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


func get_monster_diagnostics() -> Dictionary:
	var d: Dictionary = super.get_monster_diagnostics()
	var defeated_cnt: int = 0
	var unique_cnt: int = 0
	for m: Dictionary in _r35_all_monsters:
		if bool(m.get("defeated", false)):
			defeated_cnt += 1
		if bool(m.get("is_unique", false)):
			unique_cnt += 1
	d["r35_live_combat_bridge"] = r35_live_combat_bridge
	d["active_combat_ids"] = active_combat_ids.duplicate()
	d["defeated_count"] = defeated_cnt
	d["unique_count"] = unique_cnt
	d["post_combat_grace_sec"] = snappedf(_post_combat_grace_sec, 0.01)
	d["calibrated_heights"] = get_calibrated_heights()
	return d
