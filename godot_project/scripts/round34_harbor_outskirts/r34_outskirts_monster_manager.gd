extends Node
class_name R34OutskirtsMonsterManager

## Round 34 North Outskirts Patrolling Field Monster Ecology Manager.
## - Spawns 9 patrolling HD-2D field monsters across 4 North Outskirts zones
##   (strictly north of the safe bridgehead caravan camp, z <= -184m):
##     * Group 1: 3x Lv.2 草原绿芽史莱姆 (mon_slime) on West Wheat Verge & Tier 1
##     * Group 2: 2x Lv.4 晨风灰鬃野狼 (mon_wolf) in East Birch-Pine Brook Woods
##     * Group 3: 2x Lv.3 草原绿芽史莱姆 (mon_slime) on NW High Terrace & Ruin Trail
##     * Group 4: 2x Lv.6 古遗迹哨兵骷髅 (mon_skeleton) around Ancient Rune Obelisk
## - Uses R25HD2DSpriteActor with Mip-0 sheets (`mats.get_char_sheet_texture`)
##   and grounded contact shadows; zero solid colliders (never blocks/traps player).
## - Implements patrol -> alert (!) -> chase -> return (?) -> cooldown state machine
##   with terrace/cliff height lock, brook avoidance, solid obstacle steering,
##   proximity encounter, and standard `trigger_outskirts_encounter` combat hook.

signal encounter_triggered(info: Dictionary)

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32

const SAFE_CAMP_MAX_Z: float = -178.0
const ALERT_RADIUS_M: float = 8.5
const LEASH_RADIUS_M: float = 13.5
const ALERT_DURATION_SEC: float = 0.45
const RETURN_QUESTION_SEC: float = 1.0
const RETURN_GRACE_SEC: float = 0.75
const COOLDOWN_SEC: float = 4.5
const RECOIL_DIST_M: float = 1.8
const RECOIL_DURATION_SEC: float = 0.45
const PROXIMITY_ENCOUNTER_DIST_M: float = 1.55
const MAX_TERRACE_DELTA_M: float = 1.2
const BROOK_FLOOR_MIN_Y: float = 8.35
const PHYSICS_ACTIVE_MIN_Z: float = -75.0

const R34_CHARS_DIR: String = "res://assets/round34_harbor_outskirts/sprites/chars"
const SHADER_R30_SPRITE: String = "res://shaders/round30_tiered_circular_city/r30_hd2d_sprite.gdshader"
const FONT_BADGE_PATH: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"

const SPECIES_CONFIG: Dictionary = {
	"mon_slime": {
		"name_zh": "草原绿芽史莱姆",
		"target_height_m": 1.15,
		"fallback_px_h": 48,
		"shadow_radius": 0.44,
		"patrol_speed": 1.25,
		"chase_speed": 2.65,
		"return_speed": 1.95,
		"idle_min": 0.9,
		"idle_max": 1.6,
		"lore": "吸收晨风草原露水成长的半透明史莱姆，头顶嫩芽遇敌时会剧烈摇晃并弹跳冲撞。",
	},
	"mon_wolf": {
		"name_zh": "晨风灰鬃野狼",
		"target_height_m": 1.42,
		"fallback_px_h": 58,
		"shadow_radius": 0.54,
		"patrol_speed": 1.85,
		"chase_speed": 3.35,
		"return_speed": 2.35,
		"idle_min": 0.8,
		"idle_max": 1.3,
		"lore": "活跃在翠溪松林两岸的灰鬃群狼，嗅觉敏锐，常与同伴在林间巡哨扑袭落单旅人。",
	},
	"mon_skeleton": {
		"name_zh": "古遗迹哨兵骷髅",
		"target_height_m": 1.72,
		"fallback_px_h": 76,
		"shadow_radius": 0.48,
		"patrol_speed": 1.50,
		"chase_speed": 2.95,
		"return_speed": 2.15,
		"idle_min": 0.9,
		"idle_max": 1.5,
		"lore": "受古代风蚀符文石碑魔力牵引的残破卫士，披着石青旧袍持剑盾在石环间日夜巡行。",
	},
}

const MONSTER_SPAWNS: Array[Dictionary] = [
	# Group 1 — 麦田南坡史莱姆群 (3x mon_slime, Lv.2)
	{
		"id": "slime_west_1",
		"kind": "mon_slime",
		"level": 2,
		"zone_zh": "麦田南坡缘地",
		"home_y": 9.0,
		"waypoints": [
			Vector3(-33.5, 9.0, -184.5),
			Vector3(-29.0, 9.0, -193.0),
			Vector3(-33.0, 9.0, -188.0),
		],
	},
	{
		"id": "slime_west_2",
		"kind": "mon_slime",
		"level": 2,
		"zone_zh": "西坡一层麦田",
		"home_y": 10.8,
		"waypoints": [
			Vector3(-44.0, 10.8, -194.0),
			Vector3(-51.0, 10.8, -189.0),
			Vector3(-46.0, 10.8, -199.0),
		],
	},
	{
		"id": "slime_west_3",
		"kind": "mon_slime",
		"level": 2,
		"zone_zh": "西坡外缘麦阶",
		"home_y": 10.8,
		"waypoints": [
			Vector3(-68.0, 10.8, -192.0),
			Vector3(-74.0, 10.8, -200.0),
			Vector3(-66.0, 10.8, -201.0),
		],
	},
	# Group 2 — 溪谷松林灰狼双哨 (2x mon_wolf, Lv.4)
	{
		"id": "wolf_east_1",
		"kind": "mon_wolf",
		"level": 4,
		"zone_zh": "翠溪西岸松林",
		"home_y": 9.0,
		"waypoints": [
			Vector3(36.0, 9.0, -188.0),
			Vector3(42.0, 9.0, -202.0),
			Vector3(34.0, 9.0, -206.0),
		],
	},
	{
		"id": "wolf_east_2",
		"kind": "mon_wolf",
		"level": 4,
		"zone_zh": "翠溪东岸松林",
		"home_y": 9.0,
		"waypoints": [
			Vector3(64.0, 9.0, -204.0),
			Vector3(72.0, 9.0, -214.0),
			Vector3(63.0, 9.0, -222.0),
		],
	},
	# Group 3 — 西北高台史莱姆领队 (2x mon_slime, Lv.3)
	{
		"id": "slime_terrace_1",
		"kind": "mon_slime",
		"level": 3,
		"zone_zh": "西北二层麦田",
		"home_y": 12.2,
		"waypoints": [
			Vector3(-60.0, 12.2, -228.0),
			Vector3(-70.0, 12.2, -234.0),
			Vector3(-62.0, 12.2, -238.0),
		],
	},
	{
		"id": "slime_terrace_2",
		"kind": "mon_slime",
		"level": 3,
		"zone_zh": "北郊遗迹前道",
		"home_y": 9.0,
		"waypoints": [
			Vector3(-22.0, 9.0, -210.0),
			Vector3(-14.0, 9.0, -217.0),
			Vector3(-24.0, 9.0, -220.0),
		],
	},
	# Group 4 — 古遗迹石环哨兵骷髅 (2x mon_skeleton, Lv.6)
	{
		"id": "skeleton_ruin_1",
		"kind": "mon_skeleton",
		"level": 6,
		"zone_zh": "古遗迹西侧石环",
		"home_y": 12.0,
		"waypoints": [
			Vector3(-13.0, 12.0, -248.0),
			Vector3(-16.0, 12.0, -258.0),
			Vector3(-10.0, 12.0, -262.0),
		],
	},
	{
		"id": "skeleton_ruin_2",
		"kind": "mon_skeleton",
		"level": 6,
		"zone_zh": "古遗迹东侧石环",
		"home_y": 12.0,
		"waypoints": [
			Vector3(13.0, 12.0, -248.0),
			Vector3(16.0, 12.0, -258.0),
			Vector3(10.0, 12.0, -262.0),
		],
	},
]

var _actors_root: Node3D = null
var _mats: R34Materials = null
var _player_ctrl: Node = null
var _outskirts_builder: Node = null
var _ui_hud: Node = null

var _monsters: Array[Dictionary] = []
var _monster_by_id: Dictionary = {}
var _alert_count: int = 0
var _encounter_count: int = 0
var _physics_synced: bool = false
var _last_player_pos: Vector3 = Vector3(0.0, 9.0, 0.0)

var _badge_font: Font = null
var _fallback_tex_cache: Dictionary = {}
var _fallback_shader_mat: ShaderMaterial = null

var _ray_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _shape_q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _probe_sphere: SphereShape3D = SphereShape3D.new()


func _init() -> void:
	_probe_sphere.radius = 0.34
	_shape_q.shape = _probe_sphere
	_shape_q.collision_mask = LAYER_SOLID | LAYER_GUARDRAIL
	_shape_q.collide_with_areas = false
	_shape_q.collide_with_bodies = true
	_ray_q.collision_mask = LAYER_WALKABLE
	_ray_q.collide_with_areas = false
	_ray_q.collide_with_bodies = true
	_ray_q.hit_from_inside = false


func setup(
	actors_root: Node3D,
	mats: R34Materials,
	player_ctrl: Node,
	outskirts_builder: Node,
	ui_hud: Node
) -> void:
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

	for si: int in range(MONSTER_SPAWNS.size()):
		var spec: Dictionary = MONSTER_SPAWNS[si]
		_spawn_monster(spec, si)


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
	if ResourceLoader.exists(FONT_BADGE_PATH):
		_badge_font = ResourceLoader.load(FONT_BADGE_PATH) as Font
	if _badge_font == null:
		var abs_p: String = ProjectSettings.globalize_path(FONT_BADGE_PATH)
		if FileAccess.file_exists(abs_p):
			var ff: FontFile = FontFile.new()
			if ff.load_dynamic_font(abs_p) == OK:
				_badge_font = ff


func _resolve_monster_texture(kind: String) -> Texture2D:
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t: Texture2D = _mats.call("get_char_sheet_texture", kind) as Texture2D
		if t != null and not t.has_mipmaps():
			return t

	if _fallback_tex_cache.has(kind):
		return _fallback_tex_cache[kind] as Texture2D

	var res_path: String = R34_CHARS_DIR.path_join(kind + "_sheet.png")
	var tex: Texture2D = null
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
			tex = ImageTexture.create_from_image(img)
	elif ResourceLoader.exists(res_path):
		var r: Resource = ResourceLoader.load(res_path)
		if r is Texture2D:
			var tr: Texture2D = r as Texture2D
			if not tr.has_mipmaps():
				tex = tr
			else:
				var src_img: Image = tr.get_image()
				if src_img != null and not src_img.is_empty():
					var clean: Image = src_img.duplicate() as Image
					if clean.has_mipmaps():
						clean.clear_mipmaps()
					tex = ImageTexture.create_from_image(clean)
	if tex != null:
		_fallback_tex_cache[kind] = tex
	return tex


func _resolve_base_sprite_mat(tex: Texture2D) -> ShaderMaterial:
	if _mats != null and _mats.has_method("make_sprite_shader_mat"):
		var m: ShaderMaterial = _mats.call("make_sprite_shader_mat", tex, 6, 4, 0.0) as ShaderMaterial
		if m != null:
			return m

	if _fallback_shader_mat == null:
		var sh: Shader = ResourceLoader.load(SHADER_R30_SPRITE) as Shader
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


func _measure_cell_visual_span(tex: Texture2D, fallback_px_h: int) -> Dictionary:
	var px_h: int = fallback_px_h
	var foot_y: float = 93.0
	if tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			var cw: int = mini(96, img.get_width())
			var ch: int = mini(96, img.get_height())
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
	return {"px_h": px_h, "foot_y": foot_y}


func _spawn_monster(spec: Dictionary, idx: int) -> void:
	var mid: String = str(spec.get("id", "monster_%d" % idx))
	var kind: String = str(spec.get("kind", "mon_slime"))
	var level: int = int(spec.get("level", 2))
	var zone_zh: String = str(spec.get("zone_zh", "晨风北郊"))
	var home_y: float = float(spec.get("home_y", 9.0))
	var scfg: Dictionary = SPECIES_CONFIG.get(kind, SPECIES_CONFIG["mon_slime"]) as Dictionary
	var name_zh: String = str(scfg.get("name_zh", "北郊魔物"))
	var target_h: float = float(scfg.get("target_height_m", 1.25))
	var fallback_px_h: int = int(scfg.get("fallback_px_h", 56))
	var shadow_radius: float = float(scfg.get("shadow_radius", 0.46))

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
		"foot_anchor_y_px": float(span.get("foot_y", 93.0)),
		"world_pixel_size_m": px_size_m,
		"shadow_radius": shadow_radius,
		"auto_ground_foot": true,
		"enable_prompt_badge": true,
		"billboard_y": true,
	})
	root.add_child(actor)

	var pbadge: Variant = actor.get("_prompt_badge")
	if pbadge is Label3D and is_instance_valid(pbadge as Label3D):
		(pbadge as Label3D).position.y = visual_h + 0.22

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
	status_badge.position = Vector3(0.0, visual_h + 0.32, 0.0)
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
		"level": level,
		"zone_zh": zone_zh,
		"lore": str(scfg.get("lore", "")),
		"root": root,
		"node": root,
		"actor": actor,
		"badge": status_badge,
		"badge_lbl": status_badge,
		"visual_h": visual_h,
		"waypoints": wps,
		"wp_idx": 1 % wps.size(),
		"home_centroid": centroid,
		"home_y": actual_home_y,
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
		"chase_speed": float(scfg.get("chase_speed", 2.9)),
		"return_speed": float(scfg.get("return_speed", 2.1)),
		"idle_min": float(scfg.get("idle_min", 0.8)),
		"idle_max": float(scfg.get("idle_max", 1.5)),
		"rng_seed": idx * 97 + 13,
	}
	_monsters.append(entry)
	_monster_by_id[mid] = entry


func _sample_analytic_ground_y(wx: float, wz: float, fallback_y: float) -> float:
	if _outskirts_builder != null and _outskirts_builder.has_method("sample_ground_y"):
		var y_v: Variant = _outskirts_builder.call("sample_ground_y", wx, wz)
		if y_v is float or y_v is int:
			var sy: float = float(y_v)
			if is_finite(sy):
				return sy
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


func _sync_waypoints_with_physics() -> void:
	if _actors_root == null or not _actors_root.is_inside_tree():
		return
	var world: World3D = _actors_root.get_world_3d()
	if world == null or world.direct_space_state == null:
		return
	for m: Dictionary in _monsters:
		var home_y: float = float(m["home_y"])
		var wps: Array[Vector3] = m["waypoints"] as Array[Vector3]
		var sum_p: Vector3 = Vector3.ZERO
		for wi: int in range(wps.size()):
			var wp: Vector3 = wps[wi]
			var wy: float = _resolve_ground_y(wp.x, wp.z, home_y, true)
			if absf(wy - home_y) <= MAX_TERRACE_DELTA_M and wy >= BROOK_FLOOR_MIN_Y:
				wps[wi] = Vector3(wp.x, wy, wp.z)
			sum_p += wps[wi]
		if not wps.is_empty():
			var c: Vector3 = sum_p / float(wps.size())
			c.y = _resolve_ground_y(c.x, c.z, home_y, true)
			m["home_centroid"] = c
			m["home_y"] = wps[0].y
		var cur_p: Vector3 = m["pos"] as Vector3
		var cy: float = _resolve_ground_y(cur_p.x, cur_p.z, float(m["home_y"]), true)
		if absf(cy - float(m["home_y"])) <= MAX_TERRACE_DELTA_M:
			cur_p.y = cy
			m["pos"] = cur_p
			var rn: Node3D = m["root"] as Node3D
			if rn != null and is_instance_valid(rn):
				rn.position = cur_p
	_physics_synced = true


func _is_step_valid(m: Dictionary, cand_x: float, cand_z: float, use_physics: bool) -> Dictionary:
	if cand_x < -85.5 or cand_x > 85.5 or cand_z > -155.5 or cand_z < -286.0:
		return {"ok": false}
	var home_y: float = float(m["home_y"])
	var cand_y: float = _resolve_ground_y(cand_x, cand_z, home_y, use_physics)
	if absf(cand_y - home_y) > MAX_TERRACE_DELTA_M:
		return {"ok": false}
	if cand_y < BROOK_FLOOR_MIN_Y:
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
	for other: Dictionary in _monsters:
		if str(other["id"]) == mid:
			continue
		var op: Vector3 = other["pos"] as Vector3
		var d2: float = Vector2(cpos.x - op.x, cpos.z - op.z).length()
		if d2 < 0.95 and absf(cpos.y - op.y) < 1.2:
			return {"ok": false}
	return {"ok": true, "pos": cpos}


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


func _set_monster_state(m: Dictionary, new_state: String) -> void:
	var old_state: String = str(m["state"])
	if old_state == new_state:
		return
	m["state"] = new_state
	m["state_timer"] = 0.0
	m["blocked_timer"] = 0.0
	m["chase_blocked_timer"] = 0.0

	var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
	var badge: Label3D = m.get("badge", null) as Label3D
	var visual_h: float = float(m.get("visual_h", 1.3))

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
			badge.position = Vector3(0.0, visual_h + 0.32, 0.0)
			badge.scale = Vector3.ONE * 1.32
			badge.visible = true
	elif new_state == "chase":
		if actor != null:
			actor.set_interact_highlight(false)
		if badge != null:
			badge.text = "!"
			badge.modulate = Color("#FF4A22")
			badge.outline_modulate = Color("#240C06")
			badge.scale = Vector3.ONE
			badge.visible = true
	elif new_state == "return":
		m["question_timer"] = RETURN_QUESTION_SEC
		m["return_grace_timer"] = RETURN_GRACE_SEC
		if actor != null:
			actor.set_interact_highlight(false)
		if badge != null:
			badge.text = "?"
			badge.modulate = Color("#FFD65A")
			badge.outline_modulate = Color("#2A1806")
			badge.position = Vector3(0.0, visual_h + 0.30, 0.0)
			badge.scale = Vector3.ONE
			badge.visible = true
	elif new_state == "cooldown":
		if badge != null:
			badge.visible = false
	elif new_state == "patrol":
		m["idle_pause_timer"] = 0.35
		if badge != null:
			badge.visible = false


func _update_badge_anim(m: Dictionary, elapsed: float) -> void:
	var badge: Label3D = m.get("badge", null) as Label3D
	if badge == null or not is_instance_valid(badge):
		return
	var st: String = str(m["state"])
	var visual_h: float = float(m.get("visual_h", 1.3))
	if st == "alert":
		var t: float = clampf(float(m["state_timer"]) / ALERT_DURATION_SEC, 0.0, 1.0)
		var pop: float = sin(t * PI)
		badge.visible = true
		badge.position.y = visual_h + 0.32 + pop * 0.22
		badge.scale = Vector3.ONE * (1.0 + 0.42 * pop)
	elif st == "chase":
		badge.visible = true
		badge.position.y = visual_h + 0.32 + sin(elapsed * 8.0) * 0.04
		badge.scale = Vector3.ONE * (1.0 + 0.08 * sin(elapsed * 10.0))
	elif st == "return" and float(m["question_timer"]) > 0.0:
		badge.visible = true
		badge.position.y = visual_h + 0.30 + sin(elapsed * 5.0) * 0.05
		badge.scale = Vector3.ONE
	else:
		badge.visible = false


func step(dt: float, elapsed: float, player_pos: Vector3, modal_busy: bool) -> void:
	_last_player_pos = player_pos
	var step_dt: float = clampf(dt, 0.0, 0.08)
	if step_dt <= 0.0:
		return

	if not _physics_synced:
		_sync_waypoints_with_physics()

	var use_physics: bool = (player_pos.z <= PHYSICS_ACTIVE_MIN_Z)
	var player_in_danger_zone: bool = (player_pos.z <= SAFE_CAMP_MAX_Z)

	for m: Dictionary in _monsters:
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
			if not player_in_danger_zone or dist_home_xz > LEASH_RADIUS_M:
				_set_monster_state(m, "return")
			elif float(m["state_timer"]) >= ALERT_DURATION_SEC and not modal_busy:
				_set_monster_state(m, "chase")

		elif st == "chase":
			if modal_busy:
				if actor != null:
					actor.set_motion_state("idle", Vector3.ZERO)
			elif not player_in_danger_zone or dist_home_xz > LEASH_RADIUS_M or dist_player_xz > LEASH_RADIUS_M + 1.5:
				_set_monster_state(m, "return")
			elif dist_player_xz <= PROXIMITY_ENCOUNTER_DIST_M and dist_player_dy <= 1.5:
				trigger_outskirts_encounter(str(m["id"]), "proximity")
			else:
				var next_from_home: float = Vector2(player_pos.x - centroid.x, player_pos.z - centroid.z).length()
				if next_from_home > LEASH_RADIUS_M + 2.5 and dist_home_xz > LEASH_RADIUS_M - 0.5:
					_set_monster_state(m, "return")
				else:
					var mv: Dictionary = _try_move_monster(m, to_player_xz, float(m["chase_speed"]), step_dt, use_physics)
					if bool(mv.get("moved", false)):
						m["chase_blocked_timer"] = 0.0
						var np: Vector3 = mv["pos"] as Vector3
						var ndir: Vector3 = mv["dir"] as Vector3
						# Prevent overshooting past player center
						var post_home_d: float = Vector2(np.x - centroid.x, np.z - centroid.z).length()
						if post_home_d <= LEASH_RADIUS_M + 0.35:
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
				not modal_busy
				and player_in_danger_zone
				and float(m["return_grace_timer"]) <= 0.0
				and dist_player_xz <= ALERT_RADIUS_M
				and dist_player_dy <= 2.4
				and dist_home_xz <= LEASH_RADIUS_M - 1.0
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
			# Default: "patrol"
			if (
				not modal_busy
				and player_in_danger_zone
				and dist_player_xz <= ALERT_RADIUS_M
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

	_update_interact_highlights(player_pos, modal_busy)


func _update_interact_highlights(player_pos: Vector3, modal_busy: bool) -> void:
	var best_id: String = ""
	if not modal_busy:
		var nearest: Dictionary = find_nearest_interactable_monster(player_pos, 3.2)
		best_id = str(nearest.get("id", ""))
	for m: Dictionary in _monsters:
		var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
		if actor == null:
			continue
		var st: String = str(m["state"])
		var show_e: bool = (str(m["id"]) == best_id) and (st in ["patrol", "cooldown"])
		actor.set_interact_highlight(show_e)


func find_nearest_interactable_monster(player_pos: Vector3, max_dist: float = 3.2) -> Dictionary:
	var best_m: Dictionary = {}
	var best_d: float = max_dist
	for m: Dictionary in _monsters:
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
		"label": "[E] 侦察/遭遇 %s (Lv.%d)" % [name_zh, lv],
		"data": {
			"id": mid,
			"name_zh": name_zh,
			"kind": str(best_m["kind"]),
			"level": lv,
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
		if root.is_inside_tree():
			root.global_position = use_pos
	var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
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
		badge.position = Vector3(0.0, visual_h + 0.32, 0.0)
		badge.scale = Vector3.ONE
		badge.visible = alert_on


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
	var distances: Array[float] = [RECOIL_DIST_M, 1.25, 0.75]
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
	var player_pos: Vector3 = _last_player_pos
	if _player_ctrl != null and is_instance_valid(_player_ctrl):
		var pb: Variant = _player_ctrl.get("player_body")
		if pb is Node3D and is_instance_valid(pb as Node3D):
			player_pos = (pb as Node3D).global_position

	var cur_pos: Vector3 = m["pos"] as Vector3
	var recoil_target: Vector3 = _compute_recoil_target(m, player_pos)
	m["recoil_from"] = cur_pos
	m["recoil_to"] = recoil_target
	m["recoil_elapsed"] = 0.0
	_set_monster_state(m, "cooldown")
	var actor: R25HD2DSpriteActor = m.get("actor", null) as R25HD2DSpriteActor
	if actor != null:
		actor.trigger_speech_bounce()

	_encounter_count += 1

	var name_zh: String = str(m["name_zh"])
	var kind: String = str(m["kind"])
	var level: int = int(m["level"])
	var zone_zh: String = str(m["zone_zh"])
	var lore: String = str(m["lore"])

	var info: Dictionary = {
		"ok": true,
		"monster_id": monster_id,
		"name_zh": name_zh,
		"kind": kind,
		"level": level,
		"zone_zh": zone_zh,
		"lore": lore,
		"reason": reason,
		"encounter_count": _encounter_count,
		"pos": cur_pos,
		"battle_hook_ready": true,
	}
	encounter_triggered.emit(info)

	if _ui_hud != null and is_instance_valid(_ui_hud):
		# Explicit [E] scout/interact opens the rich JRPG encounter dialogue cleanly without toast overlap;
		# proximity collisions use non-blocking toast only so running past monsters never freezes WASD travel.
		if reason == "proximity":
			var toast_msg: String = "遭遇【%s】(Lv.%d · %s)！野外遭遇战接入口已就绪，魔物暂退观察中" % [name_zh, level, zone_zh]
			if _ui_hud.has_method("show_toast"):
				_ui_hud.call("show_toast", toast_msg, 3.4)
		else:
			var speaker_title: String = "%s · Lv.%d" % [name_zh, level]
			var body_txt: String = "【出没区域】%s\n%s\n（野外遭遇战接入口已就绪，后续可直接切入回合制战斗；魔物暂退观察中。）" % [zone_zh, lore]
			if _ui_hud.has_method("show_resident_dialogue"):
				_ui_hud.call("show_resident_dialogue", kind, speaker_title, body_txt, 4.0)
			elif _ui_hud.has_method("show_dialogue"):
				_ui_hud.call("show_dialogue", speaker_title, kind, 0, body_txt, "按 [E / 空格] 关闭")

	return info


func get_monster_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in _monsters:
		var st: String = str(m["state"])
		out.append({
			"id": str(m["id"]),
			"name_zh": str(m["name_zh"]),
			"kind": str(m["kind"]),
			"level": int(m["level"]),
			"pos": m["pos"],
			"state": st,
			"alerted": (st == "alert" or st == "chase"),
		})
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
	}
