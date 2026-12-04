extends RefCounted

## Party Sprite Visuals, Overhead Tilt LOD, Breadcrumb Formation & Companion AI Helpers for PlayerController.
## Pure static helpers operating on `host` (PlayerController) with zero circular preloads.

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_NPC: int = 4
const LAYER_PLAYER: int = 8
const LAYER_COMPANION: int = 16
const LAYER_GUARDRAIL: int = 32
const CHAR_HEIGHT_M: float = 1.62
const TRAIL_STEP_M: float = 0.14
const COMP_ARC_DISTS: Array[float] = [1.35, 2.55]
const ELEV_DECK_HALF_M: float = 1.80
const R30_CAM_FAR: float = 1350.0
const R32_CAM_NEAR_EXT_OVERHEAD: float = 0.38
const R33_PLAYER_COLLISION_MASK: int = LAYER_WALKABLE | LAYER_SOLID | LAYER_NPC | LAYER_GUARDRAIL
const R39_SAFE_LAND_MIN_Y: float = -0.25
const R39_SAFE_HIST_STEP_M: float = 0.55
const R39_SAFE_HIST_MAX: int = 48
const R39_RESCUE_MIN_DIST_M: float = 1.8
const R39_RESCUE_MAX_DIST_M: float = 3.5

const R32_WALK_SPEED: float = 4.8
const R32_SPRINT_SPEED: float = 11.4
const R32_JUMP_SPEED: float = 7.75
const R32_GRAVITY: float = 24.0

const R33_COMP_OTHER_SEP_M: float = 0.65
const R33_COMP_SPREAD_TRIGGER_M: float = 0.64
const R33_COMP_SPREAD_TARGET_M: float = 0.95
const R33_COMP_REPEL_AREN_M: float = 0.78
const R33_COMP_REPEL_PEER_M: float = 0.68

const R38_CHARS_DIR: String = "res://assets/round38_heroes/sprites/chars"
const R43_CHARS_DIR: String = "res://assets/round43/sprites/chars"
const R43_FALLBACK_CHAR_PATH: String = "res://assets/round40_polish_ch1/sprites/chars/guard_rain_sheet.png"
const R43_STORY_CHAR_KEYS: Array[String] = ["kai", "vera", "lorne", "inspector"]
const R43_GUEST_KAI_ARC_M: float = 3.55
const R43_GUEST_KAI_META_KEY: String = "_r43_guest_follower_state"
const R41_SPRITE_SHADER_PATH: String = "res://shaders/round41/r41_hd2d_sprite.gdshader"
const R39_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"
const R38_SPRITE_SHADER_PATH: String = "res://shaders/round38_polish/r38_hd2d_sprite.gdshader"
const R36_BATTLE_SPRITE_SHADER_PATH: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader"

const R38_SPRITE_SEARCH_DIRS: Array[String] = [
	"res://assets/round43/sprites/chars",
	"res://assets/round38_heroes/sprites/chars",
	"res://assets/round40_polish_ch1/sprites/chars",
	"res://assets/round37_emerald_highlands/sprites/chars",
	"res://assets/round36_battle_cinema/sprites/chars",
	"res://assets/round35_xc_systems/sprites/chars",
	"res://assets/round34_harbor_outskirts/sprites/chars",
	"res://assets/round32_seamless_xc2/sprites/chars",
	"res://assets/round28_city_textures/sprites/chars",
	"res://assets/round26_hd2d_full/sprites/chars",
	"res://assets/round25_hd2d_xc2/sprites/chars",
]

const R38_HERO_TARGET_HEIGHTS_M: Dictionary = {
	"aren": 1.70,
	"baron": 1.82,
	"lina": 1.60,
	"mia": 1.56,
	"kai": 1.72,
	"vera": 1.68,
	"lorne": 1.76,
	"inspector": 1.72,
}

const R38_LEADER_SIL_FILL: Color = Color(0.24, 0.78, 0.96, 0.34)
const R38_LEADER_SIL_RIM: Color = Color(1.0, 0.90, 0.48, 0.92)
const R38_COMP_SIL_FILL: Color = Color(0.26, 0.64, 0.96, 0.28)
const R38_COMP_SIL_RIM: Color = Color(0.68, 0.90, 1.0, 0.82)

const R39_COMP_STAIR_MIN_SEP_M: float = 0.92
const R39_TILT_CLOSE_DIST_M: float = 9.5
const R39_TILT_FAR_DIST_M: float = 16.0
const R39_CLOSE_MAX_TILT_RAD: float = 0.048

const R40_EXT_RELIEF_DIST_SQ: float = 12.5 * 12.5
const R40_EXT_SYNC_DIST_SQ: float = 55.0 * 55.0
const R40_EXT_NEAR_EVERY_FRAME_SQ: float = 18.0 * 18.0
const R40_EXT_TELEPORT_FLUSH_SQ: float = 25.0


static func _load_mip0_rgba8_tex(res_p: String) -> Texture2D:
	var abs_p: String = ProjectSettings.globalize_path(res_p)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.has_mipmaps():
				img.clear_mipmaps()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			var itex: ImageTexture = ImageTexture.create_from_image(img)
			itex.set_meta("r38_tex_path", res_p)
			return itex
	elif ResourceLoader.exists(res_p):
		var loaded: Resource = ResourceLoader.load(res_p)
		if loaded is Texture2D:
			return loaded as Texture2D
	return null


static func resolve_char_sheet_tex(host: Node, char_key: String) -> Texture2D:
	var clean_k: String = char_key.strip_edges().to_lower()
	if host != null and host._r38_tex_cache.has(clean_k):
		return host._r38_tex_cache[clean_k] as Texture2D

	var fn: String = clean_k + "_sheet.png"
	if clean_k in R43_STORY_CHAR_KEYS:
		var t43: Texture2D = _load_mip0_rgba8_tex(R43_CHARS_DIR.path_join(fn))
		if t43 == null:
			t43 = _load_mip0_rgba8_tex(R43_FALLBACK_CHAR_PATH)
		if t43 != null:
			if host != null:
				host._r38_tex_cache[clean_k] = t43
			return t43

	var p38: String = R38_CHARS_DIR.path_join(fn)
	var t38: Texture2D = _load_mip0_rgba8_tex(p38)
	if t38 != null:
		if host != null:
			host._r38_tex_cache[clean_k] = t38
		return t38

	if host != null and host._mats != null and host._mats.has_method("get_char_sheet_texture"):
		var t_v: Variant = host._mats.call("get_char_sheet_texture", clean_k)
		if t_v is Texture2D:
			var t2d: Texture2D = t_v as Texture2D
			host._r38_tex_cache[clean_k] = t2d
			return t2d

	for dir_p: String in R38_SPRITE_SEARCH_DIRS:
		var loaded_d: Texture2D = _load_mip0_rgba8_tex(dir_p.path_join(fn))
		if loaded_d != null:
			if host != null:
				host._r38_tex_cache[clean_k] = loaded_d
			return loaded_d

	return null


static func get_hero_target_height_m(char_key: String) -> float:
	var clean_k: String = char_key.strip_edges().to_lower()
	return float(R38_HERO_TARGET_HEIGHTS_M.get(clean_k, 1.62))


static func measure_char_sheet_span(tex: Texture2D, fallback_px_h: int = 81) -> Dictionary:
	var cell_h: int = 96
	var px_h: int = fallback_px_h
	var foot_y: float = 94.0
	if tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			if img.get_height() >= 192:
				cell_h = maxi(48, int(round(float(img.get_height()) / 4.0)))
			else:
				cell_h = mini(96, maxi(16, img.get_height()))
			foot_y = float(cell_h - 2)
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
	return {"px_h": px_h, "foot_y": foot_y, "cell_h": cell_h}


static func _ensure_r39_sprite_shader(host: Node) -> Shader:
	if not host._r39_sprite_shader_loaded:
		host._r39_sprite_shader_loaded = true
		if ResourceLoader.exists(R41_SPRITE_SHADER_PATH):
			host._r39_sprite_shader = ResourceLoader.load(R41_SPRITE_SHADER_PATH) as Shader
		if host._r39_sprite_shader == null and ResourceLoader.exists(R39_SPRITE_SHADER_PATH):
			host._r39_sprite_shader = ResourceLoader.load(R39_SPRITE_SHADER_PATH) as Shader
	if host._r39_sprite_shader != null:
		return host._r39_sprite_shader
	if not host._r38_sprite_shader_loaded:
		host._r38_sprite_shader_loaded = true
		if ResourceLoader.exists(R38_SPRITE_SHADER_PATH):
			host._r38_sprite_shader = ResourceLoader.load(R38_SPRITE_SHADER_PATH) as Shader
	return host._r38_sprite_shader


static func configure_party_sprite_actor(host: Node, actor: BattleSpriteActor, char_key: String, enable_badge: bool) -> void:
	var clean_k: String = char_key.strip_edges().to_lower()
	var tex: Texture2D = resolve_char_sheet_tex(host, clean_k)
	var span: Dictionary = measure_char_sheet_span(tex, 108 if clean_k == "baron" else 102)
	var cell_h: int = int(span.get("cell_h", 96))
	var px_h: int = int(span.get("px_h", 81))
	var foot_y: float = float(span.get("foot_y", float(cell_h - 2)))
	var cols: int = 6
	if tex != null and cell_h > 0 and tex.get_width() >= cell_h:
		cols = maxi(1, int(round(float(tex.get_width()) / float(cell_h))))
	elif tex != null and tex.get_width() >= 700:
		cols = 8

	var sh_r39: Shader = _ensure_r39_sprite_shader(host)
	var mat: ShaderMaterial = null
	if host._mats != null and host._mats.has_method("get_battle_sprite_mat"):
		var bm_v: Variant = host._mats.call("get_battle_sprite_mat", tex, cols, 4, 0.0)
		if bm_v is ShaderMaterial:
			mat = bm_v as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
	if sh_r39 != null and mat.shader != sh_r39:
		mat.shader = sh_r39
	if tex != null:
		mat.set_shader_parameter("sprite_tex", tex)

	var target_h: float = get_hero_target_height_m(clean_k)
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.008, 0.032)
	var shadow_r: float = 0.50 if clean_k == "baron" else (0.46 if clean_k == "aren" else 0.43)

	actor.setup_character(clean_k, tex, mat, {
		"cols": cols,
		"rows": 4,
		"cell_px": Vector2i(cell_h, cell_h),
		"foot_anchor_y_px": foot_y,
		"world_pixel_size_m": px_size_m,
		"shadow_radius": shadow_r,
		"auto_ground_foot": true,
		"enable_prompt_badge": enable_badge,
	})
	if int(actor.get("_cols")) != cols:
		actor.set("_cols", cols)
		var amat_v: Variant = actor.get("_mat")
		if amat_v is ShaderMaterial:
			(amat_v as ShaderMaterial).set_shader_parameter("hframes", cols)
		var smat_v: Variant = actor.get("_silhouette_mat")
		if smat_v is ShaderMaterial:
			(smat_v as ShaderMaterial).set_shader_parameter("hframes", cols)
		var bmats_v: Variant = actor.get("_relief_back_mats")
		if bmats_v is Array:
			for bmat_v: Variant in (bmats_v as Array):
				if bmat_v is ShaderMaterial:
					(bmat_v as ShaderMaterial).set_shader_parameter("hframes", cols)
		actor.invalidate_r40_sync()
		if actor.has_method("_sync_r36_shader_uniforms"):
			actor.call("_sync_r36_shader_uniforms")
	actor.apply_r39_contact_shadow()
	if sh_r39 != null:
		var mat_v: Variant = actor.get("_mat")
		if mat_v is ShaderMaterial and (mat_v as ShaderMaterial).shader != sh_r39:
			(mat_v as ShaderMaterial).shader = sh_r39
	actor.set_outline_unify_mode(2)

	actor.scale = Vector3.ONE
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", float(px_h) * px_size_m)
	actor.set_meta("cell_px_h", cell_h)

	sync_actor_tilt_and_dist(actor, host._cur_sprite_tilt_rad, get_effective_cam_dist_m(host))
	var is_leader: bool = (actor == host.aren_actor) or (host.aren_actor == null and clean_k == host._active_leader_id)
	if is_leader:
		actor.set_silhouette_config(true, R38_LEADER_SIL_FILL, R38_LEADER_SIL_RIM)
	else:
		actor.set_silhouette_config(true, R38_COMP_SIL_FILL, R38_COMP_SIL_RIM)
	if bool(host.get_meta("_r43_sil_suppressed_bool", false)):
		actor.set_silhouette_suppressed(true)


static func make_sprite_actor(host: Node, char_key: String, enable_badge: bool) -> BattleSpriteActor:
	var actor: BattleSpriteActor = BattleSpriteActor.new()
	actor.name = "Actor_%s" % char_key
	configure_party_sprite_actor(host, actor, char_key, enable_badge)
	return actor


static func swap_sprite_actor_identity(host: Node, actor: BattleSpriteActor, char_key: String) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	var prev_facing: Vector3 = actor.facing_dir
	var prev_state: String = actor.motion_state
	var prev_scale: Vector3 = actor.scale

	configure_party_sprite_actor(host, actor, char_key, false)
	actor.set_facing_dir(prev_facing)
	actor.set_motion_state(prev_state, Vector3.ZERO)
	actor.scale = prev_scale


static func apply_party_silhouette_configs(host: Node) -> void:
	var sup: bool = bool(host.get_meta("_r43_sil_suppressed_bool", false))
	if host.aren_actor != null and is_instance_valid(host.aren_actor):
		host.aren_actor.set_silhouette_config(true, R38_LEADER_SIL_FILL, R38_LEADER_SIL_RIM)
		host.aren_actor.set_silhouette_suppressed(sup)
	for comp: Dictionary in host.companions:
		var ca: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if ca != null and is_instance_valid(ca):
			ca.set_silhouette_config(true, R38_COMP_SIL_FILL, R38_COMP_SIL_RIM)
			ca.set_silhouette_suppressed(sup)


static func set_party_silhouette_suppressed(host: Node, suppressed: bool, force: bool = false) -> void:
	if host == null or not is_instance_valid(host):
		return
	var want_i: int = 1 if suppressed else 0
	if not force and int(host.get_meta("_r43_sil_suppressed_state", -1)) == want_i:
		return
	host.set_meta("_r43_sil_suppressed_state", want_i)
	host.set_meta("_r43_sil_suppressed_bool", suppressed)
	if host.aren_actor != null and is_instance_valid(host.aren_actor):
		host.aren_actor.set_silhouette_suppressed(suppressed)
	for comp: Dictionary in host.companions:
		var ca: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if ca != null and is_instance_valid(ca):
			ca.set_silhouette_suppressed(suppressed)
	var guest_st: Dictionary = host.get_meta(R43_GUEST_KAI_META_KEY, {}) as Dictionary
	var g_actor: BattleSpriteActor = guest_st.get("actor", null) as BattleSpriteActor
	if g_actor != null and is_instance_valid(g_actor):
		g_actor.set_silhouette_suppressed(suppressed)


static func sync_active_party_visuals(host: Node, leader_id: String, companion_ids: Array[String]) -> void:
	var clean_leader: String = leader_id.strip_edges().to_lower()
	if clean_leader.is_empty():
		clean_leader = "aren"
	host._active_leader_id = clean_leader
	host._active_companion_ids.clear()
	for cid_raw: String in companion_ids:
		var cid: String = cid_raw.strip_edges().to_lower()
		if not cid.is_empty():
			host._active_companion_ids.append(cid)

	if host.player_body != null and is_instance_valid(host.player_body):
		host.player_body.set_meta("hero_id", clean_leader)
	if host.aren_actor != null and is_instance_valid(host.aren_actor):
		if host.aren_actor.char_key != clean_leader:
			swap_sprite_actor_identity(host, host.aren_actor, clean_leader)

	for ci: int in range(host.companions.size()):
		var comp: Dictionary = host.companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if ci < host._active_companion_ids.size():
			var c_id: String = host._active_companion_ids[ci]
			comp["key"] = c_id
			if cb != null and is_instance_valid(cb):
				cb.visible = true
				cb.set_meta("hero_id", c_id)
			if cactor != null and is_instance_valid(cactor):
				if cactor.char_key != c_id:
					swap_sprite_actor_identity(host, cactor, c_id)
		else:
			if cb != null and is_instance_valid(cb):
				cb.visible = false

	apply_party_silhouette_configs(host)
	apply_overhead_sprite_scale(host, host._effective_pitch, host._sprite_comp_blend)
	sync_all_party_ground_shadows(host)


static func get_calibrated_party_heights(host: Node) -> Dictionary:
	var leader_h: float = 1.62
	if host.aren_actor != null and is_instance_valid(host.aren_actor):
		leader_h = float(host.aren_actor.get_meta("visual_h_m", get_hero_target_height_m(host.aren_actor.char_key)))
	var comp_h: Dictionary = {}
	for comp: Dictionary in host.companions:
		var ca: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if ca != null and is_instance_valid(ca):
			comp_h[ca.char_key] = snappedf(float(ca.get_meta("visual_h_m", get_hero_target_height_m(ca.char_key))), 0.001)
	return {
		"targets_m": R38_HERO_TARGET_HEIGHTS_M.duplicate(),
		"leader_id": host._active_leader_id,
		"leader_height_m": snappedf(leader_h, 0.001),
		"companion_heights_m": comp_h,
	}


static func get_party_actor_by_hero_id(host: Node, hero_id: String) -> BattleSpriteActor:
	var clean: String = hero_id.strip_edges().to_lower()
	if host.aren_actor != null and is_instance_valid(host.aren_actor) and host.aren_actor.char_key == clean:
		return host.aren_actor
	for comp: Dictionary in host.companions:
		var ca: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if ca != null and is_instance_valid(ca) and ca.char_key == clean:
			return ca
	return null


static func get_effective_cam_dist_m(host: Node) -> float:
	if host._effective_dist > 0.5:
		return clampf(host._effective_dist, 1.0, 80.0)
	return clampf(host._cam_dist, 1.0, 80.0)


static func sync_actor_tilt_and_dist(actor: Node, tilt_rad: float, dist_m: float) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	if actor is Node3D:
		(actor as Node3D).scale = Vector3.ONE
	if actor.has_method("set_tilt_back_rad"):
		actor.call("set_tilt_back_rad", tilt_rad)
	if actor.has_method("set_camera_distance_m"):
		actor.call("set_camera_distance_m", dist_m)


static func apply_overhead_sprite_scale(host: Node, pitch_deg: float, sprite_blend: float) -> void:
	var b: float = clampf(sprite_blend, 0.0, 1.0)
	var base_tilt_rad: float = deg_to_rad(clampf((absf(pitch_deg) - 18.0) * 0.52, 0.0, 22.0)) * (1.0 - b)
	var dist_m: float = get_effective_cam_dist_m(host)
	var dist_t: float = clampf(
		(dist_m - R39_TILT_CLOSE_DIST_M) / maxf(0.1, R39_TILT_FAR_DIST_M - R39_TILT_CLOSE_DIST_M),
		0.0,
		1.0
	)
	var smooth_t: float = dist_t * dist_t * (3.0 - 2.0 * dist_t)
	var tilt_atten: float = lerpf(0.12, 1.0, smooth_t)
	var close_cap: float = lerpf(R39_CLOSE_MAX_TILT_RAD, 0.45, smooth_t)
	var tilt_rad: float = minf(base_tilt_rad * tilt_atten, close_cap)
	host._cur_sprite_tilt_rad = tilt_rad

	if host.aren_actor != null and is_instance_valid(host.aren_actor):
		sync_actor_tilt_and_dist(host.aren_actor, tilt_rad, dist_m)
		if not host.aren_actor.is_relief_depth_enabled():
			host.aren_actor.set_relief_depth_enabled(true)

	for comp: Dictionary in host.companions:
		var ca: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if ca != null and is_instance_valid(ca):
			sync_actor_tilt_and_dist(ca, tilt_rad, dist_m)
			if not ca.is_relief_depth_enabled():
				ca.set_relief_depth_enabled(true)

	var guest_st: Dictionary = host.get_meta(R43_GUEST_KAI_META_KEY, {}) as Dictionary
	var g_actor: BattleSpriteActor = guest_st.get("actor", null) as BattleSpriteActor
	if g_actor != null and is_instance_valid(g_actor):
		sync_actor_tilt_and_dist(g_actor, tilt_rad, dist_m)
		if not g_actor.is_relief_depth_enabled():
			g_actor.set_relief_depth_enabled(true)

	if host._external_tilt_actors.is_empty():
		return

	var ref_pos: Vector3 = Vector3.ZERO
	if host.player_body != null and is_instance_valid(host.player_body) and host.player_body.is_inside_tree():
		ref_pos = host.player_body.global_position
	elif host.player_cam != null and is_instance_valid(host.player_cam) and host.player_cam.is_inside_tree():
		ref_pos = host.player_cam.global_position

	host._r40_ext_lod_tick += 1
	var flush_all: bool = host._r40_ext_force_sync or (ref_pos.distance_squared_to(host._r40_last_ext_sync_pos) >= R40_EXT_TELEPORT_FLUSH_SQ)
	var do_periodic: bool = ((host._r40_ext_lod_tick % 6) == 0)
	host._r40_ext_force_sync = false
	if flush_all or do_periodic:
		host._r40_last_ext_sync_pos = ref_pos

	var pruned: Array[Node] = []
	for ext_v: Variant in host._external_tilt_actors:
		if not is_instance_valid(ext_v) or not (ext_v is Node):
			continue
		var ext_n: Node = ext_v as Node
		pruned.append(ext_n)
		var ext_n3: Node3D = ext_n as Node3D
		var in_tree: bool = ext_n3 != null and ext_n3.is_inside_tree()
		var is_vis: bool = ext_n3.is_visible_in_tree() if in_tree else (ext_n3 != null and ext_n3.visible)
		var d2: float = ref_pos.distance_squared_to(ext_n3.global_position) if in_tree else 0.0

		var want_relief: bool = is_vis and (d2 <= R40_EXT_RELIEF_DIST_SQ)
		var iid: int = ext_n.get_instance_id()
		if not host._r40_ext_relief_cache.has(iid) or bool(host._r40_ext_relief_cache[iid]) != want_relief:
			host._r40_ext_relief_cache[iid] = want_relief
			if ext_n.has_method("set_relief_depth_enabled"):
				ext_n.call("set_relief_depth_enabled", want_relief)

		if not is_vis or d2 > R40_EXT_SYNC_DIST_SQ:
			continue
		if flush_all or do_periodic or d2 <= R40_EXT_NEAR_EVERY_FRAME_SQ:
			sync_actor_tilt_and_dist(ext_n, tilt_rad, dist_m)

	if pruned.size() != host._external_tilt_actors.size():
		host._external_tilt_actors = pruned


static func collect_party_rids(host: Node) -> Array[RID]:
	var rids: Array[RID] = []
	if host.player_body != null and is_instance_valid(host.player_body):
		rids.append(host.player_body.get_rid())
	for comp: Dictionary in host.companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb):
			rids.append(cb.get_rid())
	return rids


static func update_actor_ground_shadow(host: Node, body: CharacterBody3D, actor: Node) -> void:
	if body == null or not is_instance_valid(body) or actor == null or not is_instance_valid(actor):
		return
	if not actor.has_method("update_ground_shadow_snap"):
		return
	if not body.is_inside_tree():
		actor.call("update_ground_shadow_snap", 0.015, Vector3.UP)
		return
	var bpos: Vector3 = body.global_position
	var res: Dictionary = host._probe_r39_floor_ray(
		bpos.x,
		bpos.z,
		bpos.y + 0.48,
		bpos.y - 1.25,
		LAYER_WALKABLE | LAYER_SOLID,
		collect_party_rids(host)
	)
	if bool(res.get("hit", false)):
		var floor_y: float = float(res["y"])
		var floor_n: Vector3 = res["normal"] as Vector3
		var y_off: float = clampf((floor_y - bpos.y) + 0.015, -0.32, 0.25)
		actor.call("update_ground_shadow_snap", y_off, floor_n)
	else:
		actor.call("update_ground_shadow_snap", 0.015, Vector3.UP)


static func sync_all_party_ground_shadows(host: Node) -> void:
	update_actor_ground_shadow(host, host.player_body, host.aren_actor)
	for comp: Dictionary in host.companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var ca: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if cb != null and is_instance_valid(cb) and cb.visible and ca != null:
			update_actor_ground_shadow(host, cb, ca)
	var guest_st: Dictionary = host.get_meta(R43_GUEST_KAI_META_KEY, {}) as Dictionary
	var g_node: Node3D = guest_st.get("node", null) as Node3D
	var g_actor: BattleSpriteActor = guest_st.get("actor", null) as BattleSpriteActor
	if g_node != null and is_instance_valid(g_node) and g_node.visible and g_actor != null and is_instance_valid(g_actor):
		var floor_hit: Dictionary = probe_r39_floor_ray(
			host, g_node.global_position.x, g_node.global_position.z,
			g_node.global_position.y + 0.55, g_node.global_position.y - 1.5,
			LAYER_WALKABLE | LAYER_SOLID
		)
		var g_off: float = 0.032
		var g_nrm: Vector3 = Vector3.UP
		if bool(floor_hit.get("hit", false)):
			g_off = clampf(float(floor_hit["y"]) - g_node.global_position.y + 0.032, -0.35, 0.35)
			g_nrm = floor_hit.get("normal", Vector3.UP) as Vector3
		g_actor.update_ground_shadow_snap(g_off, g_nrm)


static func set_guest_exploration_follower_active(host: Node, active: bool, guest_id: String = "kai") -> void:
	if host == null or not is_instance_valid(host):
		return
	var clean_id: String = guest_id.strip_edges().to_lower()
	if clean_id.is_empty():
		clean_id = "kai"
	var st: Dictionary = host.get_meta(R43_GUEST_KAI_META_KEY, {}) as Dictionary
	var g_node: Node3D = st.get("node", null) as Node3D
	var g_actor: BattleSpriteActor = st.get("actor", null) as BattleSpriteActor
	if st.has("enabled") and bool(st["enabled"]) == active and str(st.get("guest_id", "")) == clean_id:
		if not active:
			if g_node == null or not is_instance_valid(g_node) or not g_node.visible:
				return
		elif g_node != null and is_instance_valid(g_node) and g_node.visible:
			return
	var was_enabled: bool = bool(st.get("enabled", false))
	st["enabled"] = active
	st["guest_id"] = clean_id
	if active:
		var actors_root_v: Variant = host.get("_actors_root")
		var parent_root: Node3D = actors_root_v as Node3D if (actors_root_v is Node3D and is_instance_valid(actors_root_v)) else (host as Node3D)
		if (g_node == null or not is_instance_valid(g_node)) and parent_root != null:
			g_node = Node3D.new()
			g_node.name = "GuestFollower_%s" % clean_id
			parent_root.add_child(g_node)
			g_actor = make_sprite_actor(host, clean_id, false)
			g_actor.set_silhouette_config(true, R38_COMP_SIL_FILL, R38_COMP_SIL_RIM)
			g_actor.set_silhouette_suppressed(bool(host.get_meta("_r43_sil_suppressed_bool", false)))
			g_node.add_child(g_actor)
			st["node"] = g_node
			st["actor"] = g_actor
			st["facing_yaw"] = float(host.get("_last_facing_yaw_deg"))
			st["settled"] = true
			was_enabled = false
		if g_node != null and is_instance_valid(g_node):
			g_node.visible = true
			if not was_enabled and host.player_body != null and is_instance_valid(host.player_body):
				host.set_meta(R43_GUEST_KAI_META_KEY, st)
				_place_guest_follower_behind_party(host, host.player_body.global_position, float(host.get("_last_facing_yaw_deg")))
	else:
		if g_node != null and is_instance_valid(g_node):
			g_node.visible = false
	host.set_meta(R43_GUEST_KAI_META_KEY, st)


static func is_guest_exploration_follower_active(host: Node) -> bool:
	if host == null or not is_instance_valid(host):
		return false
	var st: Dictionary = host.get_meta(R43_GUEST_KAI_META_KEY, {}) as Dictionary
	if not bool(st.get("enabled", false)):
		return false
	var g_node: Node3D = st.get("node", null) as Node3D
	return g_node != null and is_instance_valid(g_node) and g_node.visible


static func _place_guest_follower_behind_party(host: Node, anchor_pos: Vector3, facing_yaw_deg: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	var st: Dictionary = host.get_meta(R43_GUEST_KAI_META_KEY, {}) as Dictionary
	if not bool(st.get("enabled", false)):
		return
	var g_node: Node3D = st.get("node", null) as Node3D
	var g_actor: BattleSpriteActor = st.get("actor", null) as BattleSpriteActor
	if g_node == null or not is_instance_valid(g_node):
		return

	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(facing_yaw_deg)), 0.0, cos(deg_to_rad(facing_yaw_deg))).normalized()
	var chosen: Vector3 = anchor_pos - p_fwd * 2.35 + Vector3(p_fwd.z, 0.0, -p_fwd.x) * 0.65
	for cand_deg: float in [158.0, -158.0, 180.0, 125.0, -125.0, 90.0, -90.0]:
		var dir3: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(cand_deg))
		var wx: float = anchor_pos.x + dir3.x * 2.45
		var wz: float = anchor_pos.z + dir3.z * 2.45
		var cg: Dictionary = host._probe_ground(wx, wz, anchor_pos.y)
		if bool(cg.get("hit", false)) and absf(float(cg["y"]) - anchor_pos.y) <= 1.1:
			chosen = Vector3(wx, float(cg["y"]), wz)
			break
	if g_node.is_inside_tree():
		g_node.global_position = chosen
	else:
		g_node.position = chosen
	st["facing_yaw"] = facing_yaw_deg
	st["settled"] = true
	st["last_pos"] = chosen
	if g_actor != null and is_instance_valid(g_actor):
		g_actor.set_facing_yaw_deg(facing_yaw_deg)
		g_actor.set_motion_state("idle", Vector3.ZERO)
	host.set_meta(R43_GUEST_KAI_META_KEY, st)


static func _step_guest_exploration_follower(host: Node, dt: float) -> void:
	if host == null or not is_instance_valid(host) or host.player_body == null:
		return
	var st: Dictionary = host.get_meta(R43_GUEST_KAI_META_KEY, {}) as Dictionary
	if not bool(st.get("enabled", false)):
		return
	var g_node: Node3D = st.get("node", null) as Node3D
	var g_actor: BattleSpriteActor = st.get("actor", null) as BattleSpriteActor
	if g_node == null or not is_instance_valid(g_node) or not g_node.visible:
		return

	var ppos: Vector3 = host.player_body.global_position
	var cur_pos: Vector3 = g_node.global_position if g_node.is_inside_tree() else g_node.position
	var d_xz: float = Vector2(ppos.x - cur_pos.x, ppos.z - cur_pos.z).length()
	if absf(ppos.y - cur_pos.y) > 4.2 or d_xz > 13.0:
		_place_guest_follower_behind_party(host, ppos, float(host.get("_last_facing_yaw_deg")))
		return

	var sample: Dictionary = sample_trail_at_arc_dist(host, R43_GUEST_KAI_ARC_M)
	var slot_pos: Vector3 = sample.get("pos", ppos) as Vector3
	var slot_tang: Vector3 = sample.get("tangent", Vector3(0.0, 0.0, -1.0)) as Vector3
	var path_right: Vector3 = Vector3(-slot_tang.z, 0.0, slot_tang.x)
	var target: Vector3 = slot_pos + path_right * 0.58

	var peer_pts: Array[Vector3] = [ppos]
	for comp: Dictionary in host.companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb) and cb.visible:
			peer_pts.append(cb.global_position)
	for pp: Vector3 in peer_pts:
		var sep_v := Vector2(target.x - pp.x, target.z - pp.z)
		var sep_d: float = sep_v.length()
		if sep_d < 0.96 and absf(target.y - pp.y) < 1.2:
			var push_dir: Vector2 = sep_v / sep_d if sep_d > 0.02 else Vector2(path_right.x, path_right.z).normalized()
			target.x = pp.x + push_dir.x * 1.04
			target.z = pp.z + push_dir.y * 1.04

	var fg: Dictionary = probe_r39_floor_ray(
		host, target.x, target.z, ppos.y + 1.8, ppos.y - 2.4,
		LAYER_WALKABLE | LAYER_SOLID
	)
	if bool(fg.get("hit", false)) and absf(float(fg["y"]) - ppos.y) <= 2.4:
		target.y = float(fg["y"])

	var diff_xz := Vector2(target.x - cur_pos.x, target.z - cur_pos.z)
	var dist_to_tgt: float = diff_xz.length()
	if dist_to_tgt < 0.14 and absf(target.y - cur_pos.y) < 0.25:
		if g_actor != null and is_instance_valid(g_actor):
			g_actor.set_motion_state("idle", Vector3.ZERO)
		return

	var max_spd: float = host._r32_sprint_speed * 1.08
	var move_spd: float = clampf(dist_to_tgt * 5.0, 1.5, max_spd)
	var step_h: Vector2 = (diff_xz / maxf(0.001, dist_to_tgt)) * minf(dist_to_tgt, move_spd * dt)
	var next_pos: Vector3 = Vector3(
		cur_pos.x + step_h.x,
		lerpf(cur_pos.y, target.y, minf(1.0, dt * 14.0)),
		cur_pos.z + step_h.y
	)
	var cg_step: Dictionary = probe_r39_floor_ray(
		host, next_pos.x, next_pos.z, ppos.y + 1.8, ppos.y - 2.4,
		LAYER_WALKABLE | LAYER_SOLID
	)
	if bool(cg_step.get("hit", false)) and absf(float(cg_step["y"]) - ppos.y) <= 2.4:
		next_pos.y = float(cg_step["y"])

	var vel: Vector3 = (next_pos - cur_pos) / maxf(dt, 0.001)
	if g_node.is_inside_tree():
		g_node.global_position = next_pos
	else:
		g_node.position = next_pos
	st["last_pos"] = next_pos

	var hspd: float = Vector2(vel.x, vel.z).length()
	if g_actor != null and is_instance_valid(g_actor):
		if hspd > 0.45:
			var target_yaw: float = rad_to_deg(atan2(vel.x, vel.z))
			var smooth_yaw: float = host._lerp_angle_deg(float(st.get("facing_yaw", target_yaw)), target_yaw, minf(1.0, dt * 12.0))
			st["facing_yaw"] = smooth_yaw
			g_actor.set_facing_yaw_deg(smooth_yaw)
		if hspd > host._r32_walk_speed + 0.9:
			g_actor.set_motion_state("sprint", vel)
		elif hspd > 0.35:
			g_actor.set_motion_state("walk", vel)
		else:
			g_actor.set_motion_state("idle", Vector3.ZERO)
	host.set_meta(R43_GUEST_KAI_META_KEY, st)


static func seed_trail_behind(host: Node, anchor: Vector3, facing_yaw_deg: float, clamp_box_xz: Rect2 = Rect2()) -> void:
	host._breadcrumbs.clear()
	var fwd: Vector3 = Vector3(sin(deg_to_rad(facing_yaw_deg)), 0.0, cos(deg_to_rad(facing_yaw_deg))).normalized()
	host._breadcrumbs.append(anchor)
	var use_clamp: bool = (clamp_box_xz.size.x > 0.1 and clamp_box_xz.size.y > 0.1)
	for i: int in range(1, 26):
		var d: float = float(i) * TRAIL_STEP_M
		var raw_p: Vector3 = anchor - fwd * d
		if use_clamp:
			raw_p.x = clampf(raw_p.x, clamp_box_xz.position.x, clamp_box_xz.end.x)
			raw_p.z = clampf(raw_p.z, clamp_box_xz.position.y, clamp_box_xz.end.y)
			raw_p.y = anchor.y
		else:
			var g: Dictionary = host._probe_ground(raw_p.x, raw_p.z, anchor.y)
			if bool(g["hit"]) and absf(float(g["y"]) - anchor.y) < 1.2:
				raw_p.y = float(g["y"])
			else:
				raw_p.y = anchor.y
		host._breadcrumbs.append(raw_p)


static func sample_trail_at_arc_dist(host: Node, target_arc_m: float) -> Dictionary:
	if host._breadcrumbs.is_empty():
		var p: Vector3 = host.player_body.global_position if host.player_body != null else Vector3.ZERO
		return {"pos": p, "tangent": Vector3(0.0, 0.0, -1.0)}
	var accum: float = 0.0
	for i: int in range(host._breadcrumbs.size() - 1):
		var a: Vector3 = host._breadcrumbs[i]
		var b: Vector3 = host._breadcrumbs[i + 1]
		var seg: Vector3 = b - a
		var slen: float = seg.length()
		if slen < 0.0001:
			continue
		if accum + slen >= target_arc_m:
			var t: float = clampf((target_arc_m - accum) / slen, 0.0, 1.0)
			var pos: Vector3 = a.lerp(b, t)
			var tang: Vector3 = a - b
			tang.y = 0.0
			tang = tang.normalized() if tang.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
			return {"pos": pos, "tangent": tang}
		accum += slen
	var last_p: Vector3 = host._breadcrumbs[host._breadcrumbs.size() - 1]
	var prev_p: Vector3 = host._breadcrumbs[maxi(0, host._breadcrumbs.size() - 2)]
	var t_end: Vector3 = prev_p - last_p
	t_end.y = 0.0
	t_end = t_end.normalized() if t_end.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	return {"pos": last_p, "tangent": t_end}


static func place_party_triangle_formation(host: Node, anchor_pos: Vector3, facing_yaw_deg: float) -> void:
	if host.companions.is_empty():
		return
	var ag: Dictionary = host._probe_ground(anchor_pos.x, anchor_pos.z, anchor_pos.y)
	var anchor: Vector3 = Vector3(anchor_pos.x, float(ag["y"]), anchor_pos.z) if (bool(ag.get("hit", false)) and absf(float(ag["y"]) - anchor_pos.y) <= 1.85) else anchor_pos
	var cam_pos: Vector3 = host._compute_ideal_cam_pos(anchor, host._cam_dist)
	var cam_xz: Vector2 = Vector2(cam_pos.x, cam_pos.z)
	var anchor_xz: Vector2 = Vector2(anchor.x, anchor.z)
	var seg: Vector2 = anchor_xz - cam_xz
	var seg_len: float = seg.length()
	var view_dir: Vector2 = (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
	var cam_right: Vector2 = Vector2(-view_dir.y, view_dir.x)

	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(facing_yaw_deg)), 0.0, cos(deg_to_rad(facing_yaw_deg))).normalized()
	var placed: Array[Vector3] = []
	var radii: Array[float] = [1.20, 1.45, 0.98, 1.75, 2.05]
	var angle_offsets: Array[float] = [0.0, 18.0, -18.0, 36.0, -36.0, 60.0, -60.0, 90.0, -90.0, 125.0, -125.0, 160.0, -160.0]

	for ci: int in range(host.companions.size()):
		var comp: Dictionary = host.companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if cb == null:
			continue

		var side_sign: float = -1.0 if (ci % 2 == 0) else 1.0
		var pref_deg: float = 132.0 if (ci % 2 == 0) else -132.0
		var chosen: Vector3 = Vector3.ZERO
		var fallback_clear: Vector3 = Vector3.ZERO
		var has_clear_fallback: bool = false
		var found: bool = false

		for r: float in radii:
			for d_ang: float in angle_offsets:
				var dir3: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(pref_deg + side_sign * d_ang))
				var wx: float = anchor.x + dir3.x * r
				var wz: float = anchor.z + dir3.z * r
				var cg: Dictionary = host._probe_ground(wx, wz, anchor.y)
				if not bool(cg.get("hit", false)) or absf(float(cg["y"]) - anchor.y) > 0.85:
					continue
				var cand: Vector3 = Vector3(wx, float(cg["y"]), wz)
				if Vector2(cand.x - anchor.x, cand.z - anchor.z).length() < 0.78:
					continue
				var too_close: bool = false
				for p_prev: Vector3 in placed:
					if Vector2(cand.x - p_prev.x, cand.z - p_prev.z).length() < 0.75:
						too_close = true
						break
				if too_close or not host._is_capsule_clear(cb, cand):
					continue
				if not has_clear_fallback:
					fallback_clear = cand
					has_clear_fallback = true
				var cor: Dictionary = host._eval_cam_corridor(Vector2(cand.x, cand.z), cam_xz, anchor_xz, view_dir, cam_right, seg_len)
				if bool(cor.get("blocking", false)):
					continue
				chosen = cand
				found = true
				break
			if found:
				break

		if not found:
			if has_clear_fallback:
				chosen = fallback_clear
			else:
				var fdir: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(pref_deg))
				chosen = anchor + Vector3(fdir.x * 1.15, 0.0, fdir.z * 1.15)
				var fg: Dictionary = host._probe_ground(chosen.x, chosen.z, anchor.y)
				if bool(fg.get("hit", false)) and absf(float(fg["y"]) - anchor.y) < 1.2:
					chosen.y = float(fg["y"])
				if not host._is_capsule_clear(cb, chosen):
					chosen = anchor - p_fwd * 0.95

		cb.velocity = Vector3.ZERO
		cb.global_position = chosen
		cb.reset_physics_interpolation()
		comp["facing_yaw"] = facing_yaw_deg
		comp["stuck_ticks"] = 0
		comp["settled"] = true
		comp["settle_anchor"] = anchor
		comp["last_pos"] = chosen
		comp["still_ticks"] = 0
		if cactor != null:
			cactor.set_facing_yaw_deg(facing_yaw_deg)
			cactor.set_motion_state("idle", Vector3.ZERO)
		placed.append(chosen)

	if compute_live_companion_min_sep_m(host) < host._r33_comp_min_sep:
		reposition_companions_clear(host, anchor_pos, 0.85)
	_place_guest_follower_behind_party(host, anchor, facing_yaw_deg)


static func is_spot_spaced_from_party(
	host: Node,
	cb: CharacterBody3D,
	cand: Vector3,
	ppos: Vector3,
	min_player_sep: float,
	min_peer_sep: float
) -> bool:
	if absf(cand.y - ppos.y) < 1.2:
		if Vector2(cand.x - ppos.x, cand.z - ppos.z).length() < min_player_sep:
			return false
	for other: Dictionary in host.companions:
		var ocb: CharacterBody3D = other.get("body", null) as CharacterBody3D
		if ocb == null or ocb == cb or not ocb.visible:
			continue
		var opos: Vector3 = ocb.global_position
		if absf(cand.y - opos.y) < 1.2:
			if Vector2(cand.x - opos.x, cand.z - opos.z).length() < min_peer_sep:
				return false
	return true


static func find_companion_catchup_spot(host: Node, cb: CharacterBody3D, ppos: Vector3, arc_dist: float) -> Vector3:
	var sample: Dictionary = sample_trail_at_arc_dist(host, arc_dist)
	var sp: Vector3 = sample.get("pos", ppos) as Vector3
	if absf(sp.y - ppos.y) <= 0.95:
		var sg: Dictionary = host._probe_ground(sp.x, sp.z, ppos.y)
		if bool(sg.get("hit", false)) and absf(float(sg["y"]) - ppos.y) <= 0.95:
			var sc: Vector3 = Vector3(sp.x, float(sg["y"]), sp.z)
			if host._is_capsule_clear(cb, sc) and is_spot_spaced_from_party(host, cb, sc, ppos, host._r33_comp_min_sep, R33_COMP_OTHER_SEP_M):
				return sc

	for crumb: Vector3 in host._breadcrumbs:
		if absf(crumb.y - ppos.y) <= 0.95 and host._is_capsule_clear(cb, crumb) and is_spot_spaced_from_party(host, cb, crumb, ppos, host._r33_comp_min_sep, R33_COMP_OTHER_SEP_M):
			return crumb

	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(host._last_facing_yaw_deg)), 0.0, cos(deg_to_rad(host._last_facing_yaw_deg))).normalized()
	var rings: Array[float] = [0.95, 1.35, 1.75, 2.20]
	var angles_12: Array[float] = [150.0, -150.0, 180.0, 120.0, -120.0, 90.0, -90.0, 60.0, -60.0, 30.0, -30.0, 0.0]

	for r: float in rings:
		for ang: float in angles_12:
			var dir: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(ang))
			var wx: float = ppos.x + dir.x * r
			var wz: float = ppos.z + dir.z * r
			var g: Dictionary = host._probe_ground(wx, wz, ppos.y)
			if bool(g.get("hit", false)) and absf(float(g["y"]) - ppos.y) <= 0.95:
				var cand: Vector3 = Vector3(wx, float(g["y"]), wz)
				if host._is_capsule_clear(cb, cand) and is_spot_spaced_from_party(host, cb, cand, ppos, host._r33_comp_min_sep, R33_COMP_OTHER_SEP_M):
					return cand

	for r: float in rings:
		for ang: float in angles_12:
			var dir: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(ang))
			var wx: float = ppos.x + dir.x * r
			var wz: float = ppos.z + dir.z * r
			var g: Dictionary = host._probe_ground(wx, wz, ppos.y)
			if bool(g.get("hit", false)) and absf(float(g["y"]) - ppos.y) <= 0.95:
				var cand: Vector3 = Vector3(wx, float(g["y"]), wz)
				if host._is_capsule_clear(cb, cand) and is_spot_spaced_from_party(host, cb, cand, ppos, host._r33_comp_min_sep, 0.0):
					return cand

	return ppos


static func find_companion_spread_slot(host: Node, cb: CharacterBody3D, ci: int, ppos: Vector3, min_p_sep: float = 0.85) -> Dictionary:
	var cpos: Vector3 = cb.global_position
	var away2: Vector2 = Vector2(cpos.x - ppos.x, cpos.z - ppos.z)
	var has_away: bool = away2.length_squared() > 0.0025
	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(host._last_facing_yaw_deg)), 0.0, cos(deg_to_rad(host._last_facing_yaw_deg))).normalized()
	var sgn: float = -1.0 if (ci % 2 == 0) else 1.0
	var base_angles: Array[float] = [135.0, 105.0, 165.0, -135.0, -105.0, 75.0, -75.0, 180.0, 45.0, -45.0, 15.0, -15.0]
	var best_pos: Vector3 = ppos
	var best_score: float = -1e9
	var found: bool = false

	for r: float in [R33_COMP_SPREAD_TARGET_M, 1.25, 1.55]:
		for ba: float in base_angles:
			var ang: float = ba * sgn
			var dir: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(ang))
			var wx: float = ppos.x + dir.x * r
			var wz: float = ppos.z + dir.z * r
			var g: Dictionary = host._probe_ground(wx, wz, ppos.y)
			if not bool(g.get("hit", false)):
				continue
			var gy: float = float(g["y"])
			if absf(gy - ppos.y) > 0.55:
				continue
			var cand: Vector3 = Vector3(wx, gy, wz)
			if host._is_capsule_clear(cb, cand) and is_spot_spaced_from_party(host, cb, cand, ppos, min_p_sep, R33_COMP_OTHER_SEP_M):
				var align_sc: float = Vector2(dir.x, dir.z).dot(away2.normalized()) * 2.0 if has_away else 0.0
				var rear_sc: float = -dir.dot(p_fwd) * 0.4
				var ring_sc: float = -r * 0.5
				var sc: float = align_sc + rear_sc + ring_sc
				if sc > best_score:
					best_score = sc
					best_pos = cand
					found = true
		if found:
			return {"found": true, "pos": best_pos}
	return {"found": false, "pos": ppos}


static func reposition_companions_clear(host: Node, anchor: Vector3, min_p_sep: float) -> void:
	for ci: int in range(host.companions.size()):
		var comp: Dictionary = host.companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if cb == null or not cb.visible:
			continue
		var sp_res: Dictionary = find_companion_spread_slot(host, cb, ci, anchor, min_p_sep)
		var dest: Vector3 = (sp_res["pos"] as Vector3) if bool(sp_res.get("found", false)) else find_companion_catchup_spot(host, cb, anchor, float(COMP_ARC_DISTS[ci % COMP_ARC_DISTS.size()]))
		cb.velocity = Vector3.ZERO
		cb.global_position = dest
		cb.reset_physics_interpolation()
		comp["vert_lag_t"] = 0.0
		comp["settled"] = true
		comp["settle_anchor"] = anchor
		comp["last_pos"] = dest
		comp["still_ticks"] = 0
		if cactor != null:
			cactor.set_motion_state("idle", Vector3.ZERO)


static func min_peer_xz_dist(host: Node, cb: CharacterBody3D, cpos: Vector3) -> Dictionary:
	var min_d: float = 999.0
	var nearest_xz: Vector2 = Vector2.ZERO
	var c_xz: Vector2 = Vector2(cpos.x, cpos.z)
	for other: Dictionary in host.companions:
		var ocb: CharacterBody3D = other.get("body", null) as CharacterBody3D
		if ocb == null or ocb == cb or not ocb.visible:
			continue
		var opos: Vector3 = ocb.global_position
		if absf(cpos.y - opos.y) < 0.75:
			var d: float = c_xz.distance_to(Vector2(opos.x, opos.z))
			if d < min_d:
				min_d = d
				nearest_xz = Vector2(opos.x, opos.z)
	return {"dist": min_d, "peer_xz": nearest_xz}


static func step_companions(host: Node, dt: float) -> void:
	update_actor_ground_shadow(host, host.player_body, host.aren_actor)
	if host.showcase_freeze_companions:
		sync_all_party_ground_shadows(host)
		return

	host._r33_comp_min_sep = maxf(host._r33_comp_min_sep, R39_COMP_STAIR_MIN_SEP_M)

	if host._combat_companion_override and host.player_body != null:
		_step_companions_combat_override(host, dt)
	elif not host._breadcrumbs.is_empty() and host.player_body != null:
		_step_companions_exploration(host, dt)
		enforce_companion_stair_snap_and_sep(host, dt)
		_step_guest_exploration_follower(host, dt)

	sync_all_party_ground_shadows(host)


static func _step_companions_combat_override(host: Node, dt: float) -> void:
	var guest_st: Dictionary = host.get_meta(R43_GUEST_KAI_META_KEY, {}) as Dictionary
	var g_node: Node3D = guest_st.get("node", null) as Node3D
	if g_node != null and is_instance_valid(g_node) and g_node.visible:
		g_node.visible = false
	var ppos: Vector3 = host._get_n3d_pos(host.player_body)
	for ci: int in range(host.companions.size()):
		var comp: Dictionary = host.companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if cb == null or not cb.visible:
			continue

		var cpos: Vector3 = host._get_n3d_pos(cb)
		if absf(ppos.y - cpos.y) > 5.0 or Vector2(ppos.x - cpos.x, ppos.z - cpos.z).length() > 26.0:
			var catch_pos: Vector3 = find_companion_catchup_spot(host, cb, ppos, float(COMP_ARC_DISTS[ci % COMP_ARC_DISTS.size()]))
			cb.velocity = Vector3.ZERO
			host._set_n3d_pos(cb, catch_pos)
			cb.reset_physics_interpolation()
			continue

		var cmd: Dictionary = host._companion_combat_targets[ci] if ci < host._companion_combat_targets.size() else {}
		var ttl: float = float(cmd.get("ttl", 0.0))
		if ttl <= 0.0:
			cb.velocity.x = 0.0
			cb.velocity.z = 0.0
			cb.velocity.y = 0.0 if cb.is_on_floor() else (cb.velocity.y - host._r32_gravity * dt)
			cb.floor_stop_on_slope = true
			if not cb.is_on_floor():
				cb.move_and_slide()
			if cactor != null:
				cactor.set_motion_state("idle", Vector3.ZERO)
			continue

		cmd["ttl"] = ttl - dt
		var tgt: Vector3 = cmd.get("target_pos", cpos) as Vector3
		var max_spd: float = float(cmd.get("max_speed", 5.8))
		var face_pos: Vector3 = cmd.get("face_pos", tgt) as Vector3
		var diff_xz: Vector2 = Vector2(tgt.x - cpos.x, tgt.z - cpos.z)
		var dist: float = diff_xz.length()

		if dist > 0.22:
			var dir_xz: Vector2 = diff_xz / dist
			var want_spd: float = minf(max_spd, dist * 5.2)
			var k: float = minf(1.0, dt * 14.0)
			cb.velocity.x = lerpf(cb.velocity.x, dir_xz.x * want_spd, k)
			cb.velocity.z = lerpf(cb.velocity.z, dir_xz.y * want_spd, k)
			cb.floor_stop_on_slope = false
		else:
			cb.velocity.x = lerpf(cb.velocity.x, 0.0, minf(1.0, dt * 18.0))
			cb.velocity.z = lerpf(cb.velocity.z, 0.0, minf(1.0, dt * 18.0))
			cb.floor_stop_on_slope = true

		if cb.is_on_floor():
			cb.velocity.y = 0.0
		else:
			cb.velocity.y -= host._r32_gravity * dt

		var before_c: Vector3 = host._get_n3d_pos(cb)
		host._move_body_with_step_up(cb, dt)
		var after_c: Vector3 = host._get_n3d_pos(cb)

		var actual_v: Vector3 = Vector3(
			(after_c.x - before_c.x) / maxf(dt, 0.001),
			cb.velocity.y,
			(after_c.z - before_c.z) / maxf(dt, 0.001)
		)
		var hspd: float = Vector2(actual_v.x, actual_v.z).length()
		if cactor != null:
			var f_xz: Vector2 = Vector2(face_pos.x - after_c.x, face_pos.z - after_c.z)
			if hspd > 0.65:
				var move_yaw: float = rad_to_deg(atan2(actual_v.x, actual_v.z))
				cactor.set_facing_yaw_deg(move_yaw)
			elif f_xz.length_squared() > 0.01:
				var face_yaw: float = rad_to_deg(atan2(f_xz.x, f_xz.y))
				cactor.set_facing_yaw_deg(face_yaw)
			if not cb.is_on_floor():
				cactor.set_motion_state("jump", actual_v)
			elif hspd > host._r32_walk_speed + 0.9:
				cactor.set_motion_state("sprint", actual_v)
			elif hspd > 0.35:
				cactor.set_motion_state("walk", actual_v)
			else:
				cactor.set_motion_state("idle", Vector3.ZERO)


static func _step_companions_exploration(host: Node, dt: float) -> void:
	var ppos: Vector3 = host.player_body.global_position
	var player_xz: Vector2 = Vector2(ppos.x, ppos.z)
	var player_vel_xz: Vector2 = Vector2(host.player_body.velocity.x, host.player_body.velocity.z)
	var player_hspd: float = player_vel_xz.length()
	var player_moving: bool = player_hspd > 0.35
	var player_slow_or_stopped: bool = player_hspd < 1.35
	var p_fwd_xz: Vector2 = player_vel_xz.normalized() if player_hspd > 0.2 else Vector2(sin(deg_to_rad(host._last_facing_yaw_deg)), cos(deg_to_rad(host._last_facing_yaw_deg))).normalized()

	for ci: int in range(host.companions.size()):
		var comp: Dictionary = host.companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if cb == null or not cb.visible:
			continue

		var cpos: Vector3 = cb.global_position
		var c_xz: Vector2 = Vector2(cpos.x, cpos.z)
		var dy_abs: float = absf(ppos.y - cpos.y)
		var d_xz: float = c_xz.distance_to(player_xz)
		var peer_info: Dictionary = min_peer_xz_dist(host, cb, cpos)
		var d_peer: float = float(peer_info["dist"])
		var arc_dist: float = float(COMP_ARC_DISTS[ci % COMP_ARC_DISTS.size()])

		var vert_lag_t: float = (float(comp.get("vert_lag_t", 0.0)) + dt) if dy_abs > 1.30 else 0.0
		comp["vert_lag_t"] = vert_lag_t

		var need_catchup: bool = (
			dy_abs > 4.2
			or d_xz > 13.0
			or (dy_abs > 1.30 and host.player_body.is_on_floor() and (vert_lag_t >= 0.55 or int(comp.get("still_ticks", 0)) >= 14))
			or not host._is_capsule_clear(cb, cpos)
		)
		if need_catchup:
			var catch_pos: Vector3 = find_companion_catchup_spot(host, cb, ppos, arc_dist)
			cb.velocity = Vector3.ZERO
			cb.global_position = catch_pos
			cb.reset_physics_interpolation()
			comp["vert_lag_t"] = 0.0
			comp["settled"] = not player_moving
			comp["settle_anchor"] = ppos
			comp["last_pos"] = catch_pos
			comp["still_ticks"] = 0
			if cactor != null:
				cactor.set_motion_state("idle", Vector3.ZERO)
			continue

		var too_close_to_aren: bool = (d_xz < R33_COMP_SPREAD_TRIGGER_M and dy_abs < 0.60)
		var too_close_to_peer: bool = (d_peer < R33_COMP_REPEL_PEER_M)
		if too_close_to_aren or too_close_to_peer or (d_xz < R33_COMP_REPEL_AREN_M and dy_abs < 0.60):
			comp["settled"] = false

		var settled: bool = bool(comp.get("settled", false))
		var settle_anchor: Vector3 = comp.get("settle_anchor", ppos) as Vector3
		if settled:
			var aren_moved: float = Vector2(ppos.x - settle_anchor.x, ppos.z - settle_anchor.z).length() + absf(ppos.y - settle_anchor.y)
			if aren_moved < 0.45 and dy_abs < 0.55:
				cb.velocity.x = 0.0
				cb.velocity.z = 0.0
				cb.floor_stop_on_slope = true
				if cb.is_on_floor():
					cb.velocity.y = 0.0
				else:
					cb.velocity.y -= host._r32_gravity * dt
					cb.move_and_slide()
				if cactor != null:
					cactor.set_motion_state("idle", Vector3.ZERO)
				continue
			else:
				comp["settled"] = false
				comp["still_ticks"] = 0

		var sample: Dictionary = sample_trail_at_arc_dist(host, arc_dist)
		var slot_pos: Vector3 = sample.get("pos", ppos) as Vector3
		var slot_tang: Vector3 = sample.get("tangent", Vector3(0.0, 0.0, -1.0)) as Vector3
		var on_stairs: bool = absf(ppos.y - cpos.y) > 0.28 or absf(slot_pos.y - ppos.y) > 0.28
		var target: Vector3 = slot_pos

		if (too_close_to_aren or too_close_to_peer) and player_slow_or_stopped:
			var sp_res: Dictionary = find_companion_spread_slot(host, cb, ci, ppos, 0.88)
			if bool(sp_res.get("found", false)):
				target = sp_res["pos"] as Vector3
			else:
				var away_xz: Vector2 = c_xz - player_xz
				var away_dir: Vector3 = Vector3(away_xz.x, 0.0, away_xz.y).normalized() if away_xz.length_squared() > 0.0001 else Vector3(-slot_tang.z if (ci % 2 == 0) else slot_tang.z, 0.0, slot_tang.x if (ci % 2 == 0) else -slot_tang.x).normalized()
				target = ppos + away_dir * R33_COMP_SPREAD_TARGET_M
		elif not on_stairs:
			var path_right: Vector3 = Vector3(-slot_tang.z, 0.0, slot_tang.x)
			var side: float = -0.36 if (ci % 2 == 0) else 0.36
			var nudged: Vector3 = slot_pos + path_right * side
			if host._is_capsule_clear(cb, nudged):
				target = nudged
			if player_slow_or_stopped and (Vector2(target.x - ppos.x, target.z - ppos.z).length() < host._r33_comp_min_sep or too_close_to_peer):
				var sp2: Dictionary = find_companion_spread_slot(host, cb, ci, ppos, 0.85)
				if bool(sp2.get("found", false)):
					target = sp2["pos"] as Vector3

		var repel_xz: Vector2 = Vector2.ZERO
		if dy_abs < 0.75 and d_xz < R33_COMP_REPEL_AREN_M:
			var away_p: Vector2 = (c_xz - player_xz).normalized() if d_xz > 0.03 else Vector2(-p_fwd_xz.y, p_fwd_xz.x) * (-1.0 if ci % 2 == 0 else 1.0)
			var side_p: Vector2 = Vector2(-p_fwd_xz.y, p_fwd_xz.x) * (-1.0 if ci % 2 == 0 else 1.0)
			var heading_into: float = maxf(0.0, -away_p.dot(p_fwd_xz))
			var dodge_dir: Vector2 = (away_p * (0.65 - 0.25 * heading_into) + side_p * (0.45 + 0.75 * heading_into)).normalized()
			var str_p: float = clampf((R33_COMP_REPEL_AREN_M - d_xz) / R33_COMP_REPEL_AREN_M, 0.2, 1.0)
			repel_xz += dodge_dir * (5.2 * str_p)

		if d_peer < R33_COMP_REPEL_PEER_M:
			var peer_xz: Vector2 = peer_info["peer_xz"] as Vector2
			var away_peer: Vector2 = (c_xz - peer_xz).normalized() if d_peer > 0.03 else Vector2(-p_fwd_xz.y, p_fwd_xz.x) * (-1.0 if ci % 2 == 0 else 1.0)
			var str_c: float = clampf((R33_COMP_REPEL_PEER_M - d_peer) / R33_COMP_REPEL_PEER_M, 0.2, 1.0)
			repel_xz += away_peer * (4.6 * str_c)

		var diff_xz: Vector2 = Vector2(target.x - cpos.x, target.z - cpos.z)
		var dist: float = diff_xz.length()
		var arrive_r: float = 0.20 if not player_moving else 0.14

		var prev_p: Vector3 = comp.get("last_pos", cpos) as Vector3
		var step_moved: float = Vector2(cpos.x - prev_p.x, cpos.z - prev_p.z).length()
		comp["last_pos"] = cpos

		var sep_safe: bool = (d_xz >= host._r33_comp_min_sep or dy_abs >= 0.75) and (d_peer >= R33_COMP_OTHER_SEP_M)
		if dist <= arrive_r and sep_safe and repel_xz.length_squared() < 0.01:
			cb.velocity.x = lerpf(cb.velocity.x, 0.0, minf(1.0, dt * 18.0))
			cb.velocity.z = lerpf(cb.velocity.z, 0.0, minf(1.0, dt * 18.0))
			if not player_moving and absf(target.y - cpos.y) <= 0.45:
				cb.velocity.x = 0.0
				cb.velocity.z = 0.0
				cb.floor_stop_on_slope = true
				comp["settled"] = true
				comp["settle_anchor"] = ppos
				comp["still_ticks"] = 0
				if cactor != null:
					cactor.set_motion_state("idle", Vector3.ZERO)
				continue
		else:
			var dir: Vector3 = Vector3(diff_xz.x, 0.0, diff_xz.y).normalized() if dist > 0.001 else Vector3.ZERO
			var max_spd: float = (host._r32_sprint_speed * 1.12) if (dist > 3.2 or on_stairs) else (host._r32_sprint_speed * 1.02)
			var spd: float = clampf(dist * 4.8, 1.4, max_spd) if dist > 0.05 else 0.0
			if (too_close_to_aren or too_close_to_peer) and player_slow_or_stopped:
				spd = clampf(dist * 5.2, 1.8, 4.4)
			elif not player_moving and dist < 0.8:
				spd = minf(spd, dist * 4.2)
			var trail_weight: float = 1.0
			if repel_xz.length_squared() > 0.04:
				var min_local_sep: float = minf(d_xz if dy_abs < 0.75 else 999.0, d_peer)
				trail_weight = clampf((min_local_sep - 0.48) / 0.28, 0.15, 1.0)
			var want_vx: float = dir.x * spd * trail_weight + repel_xz.x
			var want_vz: float = dir.z * spd * trail_weight + repel_xz.y
			var want_v2: Vector2 = Vector2(want_vx, want_vz)
			if want_v2.length() > max_spd:
				want_v2 = want_v2.normalized() * max_spd
			var k: float = minf(1.0, dt * (22.0 if repel_xz.length_squared() > 0.04 else 16.0))
			cb.velocity.x = lerpf(cb.velocity.x, want_v2.x, k)
			cb.velocity.z = lerpf(cb.velocity.z, want_v2.y, k)

			if step_moved < 0.008 and dist > arrive_r:
				comp["still_ticks"] = int(comp.get("still_ticks", 0)) + 1
				if not player_moving and sep_safe and int(comp["still_ticks"]) >= 18 and d_xz <= 3.6 and dy_abs <= 0.8:
					cb.velocity.x = 0.0
					cb.velocity.z = 0.0
					comp["settled"] = true
					comp["settle_anchor"] = ppos
					comp["still_ticks"] = 0
					if cactor != null:
						cactor.set_motion_state("idle", Vector3.ZERO)
					continue
				elif int(comp["still_ticks"]) >= 50 and (dist > 4.5 or dy_abs > 1.0):
					var unstuck_pos: Vector3 = find_companion_catchup_spot(host, cb, ppos, arc_dist)
					cb.velocity = Vector3.ZERO
					cb.global_position = unstuck_pos
					cb.reset_physics_interpolation()
					comp["still_ticks"] = 0
					continue
			else:
				comp["still_ticks"] = 0

		cb.floor_stop_on_slope = (Vector2(cb.velocity.x, cb.velocity.z).length_squared() < 0.002)
		if cb.is_on_floor():
			var ledge_dy: float = target.y - cpos.y
			if ledge_dy > 0.30 and ledge_dy <= 1.32 and dist < 2.4:
				cb.velocity.y = host._r32_jump_speed * 0.95
			else:
				cb.velocity.y = 0.0
		else:
			cb.velocity.y -= host._r32_gravity * dt

		var c_before: Vector3 = cb.global_position
		host._move_body_with_step_up(cb, dt)

		var actual_vel: Vector3 = Vector3(
			(cb.global_position.x - c_before.x) / maxf(dt, 0.001),
			cb.velocity.y,
			(cb.global_position.z - c_before.z) / maxf(dt, 0.001)
		)
		var hspd: float = Vector2(actual_vel.x, actual_vel.z).length()
		if cactor != null:
			if hspd > 0.55:
				var target_yaw: float = rad_to_deg(atan2(actual_vel.x, actual_vel.z))
				var smooth_yaw: float = host._lerp_angle_deg(float(comp.get("facing_yaw", target_yaw)), target_yaw, minf(1.0, dt * 12.0))
				comp["facing_yaw"] = smooth_yaw
				cactor.set_facing_yaw_deg(smooth_yaw)
			if not cb.is_on_floor():
				cactor.set_motion_state("jump", actual_vel)
			elif hspd > host._r32_walk_speed + 0.9:
				cactor.set_motion_state("sprint", actual_vel)
			elif hspd > 0.40:
				cactor.set_motion_state("walk", actual_vel)
			else:
				cactor.set_motion_state("idle", Vector3.ZERO)


static func enforce_companion_stair_snap_and_sep(host: Node, dt: float) -> void:
	if host.player_body == null or not host.player_body.is_inside_tree():
		return
	var ppos: Vector3 = host.player_body.global_position
	var party_rids: Array[RID] = collect_party_rids(host)
	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(host._last_facing_yaw_deg)), 0.0, cos(deg_to_rad(host._last_facing_yaw_deg))).normalized()

	var placed_peers: Array[Vector3] = []
	for ci: int in range(host.companions.size()):
		var comp: Dictionary = host.companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb == null or not is_instance_valid(cb) or not cb.visible:
			continue

		var cpos: Vector3 = cb.global_position
		var push_xz: Vector2 = Vector2.ZERO

		if absf(cpos.y - ppos.y) < 1.35:
			var d_p: float = Vector2(cpos.x - ppos.x, cpos.z - ppos.z).length()
			if d_p < R39_COMP_STAIR_MIN_SEP_M:
				var away_p: Vector2 = Vector2(cpos.x - ppos.x, cpos.z - ppos.z)
				if away_p.length_squared() < 0.0009:
					var side_s: float = -1.0 if (ci % 2 == 0) else 1.0
					away_p = Vector2(-p_fwd.x + p_fwd.z * side_s * 0.45, -p_fwd.z - p_fwd.x * side_s * 0.45)
				push_xz += away_p.normalized() * (R39_COMP_STAIR_MIN_SEP_M - d_p + 0.04)

		for opos: Vector3 in placed_peers:
			if absf(cpos.y - opos.y) < 1.35:
				var d_o: float = Vector2(cpos.x - opos.x, cpos.z - opos.z).length()
				if d_o < R39_COMP_STAIR_MIN_SEP_M:
					var away_o: Vector2 = Vector2(cpos.x - opos.x, cpos.z - opos.z)
					if away_o.length_squared() < 0.0009:
						var side_o: float = 1.0 if (ci % 2 == 0) else -1.0
						away_o = Vector2(-p_fwd.z * side_o, p_fwd.x * side_o)
					push_xz += away_o.normalized() * (R39_COMP_STAIR_MIN_SEP_M - d_o + 0.04)

		if push_xz.length_squared() > 0.0001:
			var step_cap: float = minf(push_xz.length(), maxf(0.18, 3.4 * dt))
			var dir_xz: Vector2 = push_xz.normalized()
			var cand_dirs: Array[Vector2] = [
				dir_xz,
				Vector2(-p_fwd.x, -p_fwd.z).normalized(),
				dir_xz.rotated(0.65),
				dir_xz.rotated(-0.65),
			]
			for cdir: Vector2 in cand_dirs:
				var test_xz: Vector3 = Vector3(cpos.x + cdir.x * step_cap, cpos.y, cpos.z + cdir.y * step_cap)
				var f_hit: Dictionary = host._probe_r39_floor_ray(
					test_xz.x,
					test_xz.z,
					cpos.y + 0.55,
					cpos.y - 0.65,
					LAYER_WALKABLE | LAYER_SOLID,
					party_rids
				)
				if not bool(f_hit.get("hit", false)):
					continue
				var fy: float = float(f_hit["y"])
				var fn: Vector3 = f_hit["normal"] as Vector3
				if fn.y < 0.55 or absf(fy - cpos.y) > 0.45:
					continue
				var dest: Vector3 = Vector3(test_xz.x, fy, test_xz.z)
				if host._is_capsule_clear_solid(cb, dest):
					cb.global_position = dest
					cb.reset_physics_interpolation()
					comp["last_pos"] = dest
					cpos = dest
					break

		if cb.velocity.y <= 0.35:
			var s_hit: Dictionary = host._probe_r39_floor_ray(
				cpos.x,
				cpos.z,
				cpos.y + 0.55,
				cpos.y - 0.75,
				LAYER_WALKABLE | LAYER_SOLID,
				party_rids
			)
			if bool(s_hit.get("hit", false)):
				var step_y: float = float(s_hit["y"])
				var step_n: Vector3 = s_hit["normal"] as Vector3
				var dy: float = step_y - cpos.y
				if step_n.y >= 0.55 and absf(dy) <= 0.42 and absf(dy) > 0.002:
					var snapped_p: Vector3 = Vector3(cpos.x, step_y, cpos.z)
					if dy <= 0.002 or host._is_capsule_clear_solid(cb, snapped_p):
						cb.global_position.y = step_y
						cb.velocity.y = 0.0
						cb.reset_physics_interpolation()
						cpos.y = step_y

		placed_peers.append(cpos)


static func compute_live_companion_min_sep_m(host: Node) -> float:
	if host.player_body == null:
		return 0.0
	var ppos: Vector3 = host.player_body.global_position
	var vis_bodies: Array[CharacterBody3D] = []
	for comp: Dictionary in host.companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb != null and cb.visible:
			vis_bodies.append(cb)
	if vis_bodies.is_empty():
		return 0.0

	var min_sep: float = 999.0
	for cb: CharacterBody3D in vis_bodies:
		var cp: Vector3 = cb.global_position
		var d: float = Vector2(cp.x - ppos.x, cp.z - ppos.z).length() if absf(cp.y - ppos.y) < 1.2 else cp.distance_to(ppos)
		min_sep = minf(min_sep, d)
	for i: int in range(vis_bodies.size()):
		for j: int in range(i + 1, vis_bodies.size()):
			var pa: Vector3 = vis_bodies[i].global_position
			var pb: Vector3 = vis_bodies[j].global_position
			var d_cc: float = Vector2(pa.x - pb.x, pa.z - pb.z).length() if absf(pa.y - pb.y) < 1.2 else pa.distance_to(pb)
			min_sep = minf(min_sep, d_cc)
	return snappedf(min_sep, 0.001)


static func recheck_formation_after_physics_sync(host: Node) -> void:
	if host.player_body == null or not host.player_body.is_inside_tree():
		return
	var ppos: Vector3 = host.player_body.global_position
	for c: Dictionary in host.companions:
		var cb: CharacterBody3D = c["body"] as CharacterBody3D
		var g: Dictionary = host._probe_ground(cb.global_position.x, cb.global_position.z, ppos.y)
		if bool(g["hit"]) and absf(float(g["y"]) - ppos.y) < 1.2:
			cb.global_position.y = float(g["y"])
			cb.reset_physics_interpolation()


static func steer_companion_to(host: Node, comp_slot: int, target_pos: Vector3, max_speed: float, face_pos: Vector3, dt: float) -> void:
	if comp_slot < 0 or comp_slot >= host.companions.size():
		return
	while host._companion_combat_targets.size() <= comp_slot:
		host._companion_combat_targets.append({})
	host._companion_combat_targets[comp_slot] = {
		"target_pos": target_pos,
		"max_speed": max_speed,
		"face_pos": face_pos,
		"ttl": maxf(0.18, dt * 3.0),
	}


static func swap_live_leader_with_companion_slot(host: Node, comp_slot: int, new_leader_id: String, new_companion_ids: Array[String]) -> void:
	if host.player_body != null and is_instance_valid(host.player_body) and comp_slot >= 0 and comp_slot < host.companions.size():
		var cb: CharacterBody3D = host.companions[comp_slot].get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb):
			var old_leader_pos: Vector3 = host._get_n3d_pos(host.player_body)
			var old_comp_pos: Vector3 = host._get_n3d_pos(cb)
			host.player_body.velocity = Vector3.ZERO
			cb.velocity = Vector3.ZERO
			host._set_n3d_pos(host.player_body, old_comp_pos)
			host._set_n3d_pos(cb, old_leader_pos)
			host.player_body.reset_physics_interpolation()
			cb.reset_physics_interpolation()
			seed_trail_behind(host, old_comp_pos, host._last_facing_yaw_deg)
	sync_active_party_visuals(host, new_leader_id, new_companion_ids)


static func spawn_party(host: Node) -> void:
	var spawn_pos: Vector3 = host._default_spawn.get("pos", Vector3(2.8, 18.0, 44.5)) as Vector3
	var spawn_yaw: float = float(host._default_spawn.get("yaw", 180.0))
	var spawn_cam_yaw: float = float(host._default_spawn.get("cam_yaw", 0.0))

	host.player_body = CharacterBody3D.new()
	host.player_body.name = "PlayerAren"
	host.player_body.collision_layer = LAYER_PLAYER
	host.player_body.collision_mask = R33_PLAYER_COLLISION_MASK
	host._configure_body(host.player_body)
	host.player_body.position = spawn_pos
	host._actors_root.add_child(host.player_body)

	var pcol := CollisionShape3D.new()
	var pcap := CapsuleShape3D.new()
	pcap.radius = 0.30
	pcap.height = CHAR_HEIGHT_M
	pcol.shape = pcap
	pcol.position = Vector3(0.0, CHAR_HEIGHT_M * 0.5, 0.0)
	host.player_body.add_child(pcol)

	host.aren_actor = make_sprite_actor(host, "aren", false)
	host.aren_actor.set_facing_yaw_deg(spawn_yaw)
	host.player_body.add_child(host.aren_actor)

	# Permanent Gate G2 Strict Compliance: PHYSICS_INTERPOLATION_MODE_OFF on pivot & camera
	host._camera_pivot = Node3D.new()
	host._camera_pivot.name = "PlayerCameraPivot"
	host._camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	host._actors_root.add_child(host._camera_pivot)

	host.player_cam = Camera3D.new()
	host.player_cam.name = "PlayerHD2DCamera"
	host.player_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	host.player_cam.fov = host._r30_ext_fov
	host.player_cam.near = R32_CAM_NEAR_EXT_OVERHEAD
	host.player_cam.far = R30_CAM_FAR
	host._camera_pivot.add_child(host.player_cam)

	for comp_key: String in ["lina", "mia"]:
		var cbody := CharacterBody3D.new()
		cbody.name = "Companion_%s" % comp_key
		cbody.collision_layer = LAYER_COMPANION
		cbody.collision_mask = LAYER_WALKABLE | LAYER_SOLID | LAYER_GUARDRAIL
		host._configure_body(cbody)
		cbody.position = spawn_pos + Vector3(1.45, 0.0, 1.45)
		host._actors_root.add_child(cbody)

		var ccol := CollisionShape3D.new()
		var ccap := CapsuleShape3D.new()
		ccap.radius = 0.25
		ccap.height = CHAR_HEIGHT_M
		ccol.shape = ccap
		ccol.position = Vector3(0.0, CHAR_HEIGHT_M * 0.5, 0.0)
		cbody.add_child(ccol)

		var cactor: BattleSpriteActor = make_sprite_actor(host, comp_key, false)
		cactor.set_facing_yaw_deg(spawn_yaw)
		cbody.add_child(cactor)

		host.companions.append({
			"key": comp_key,
			"body": cbody,
			"actor": cactor,
			"facing_yaw": spawn_yaw,
			"stuck_ticks": 0,
			"settled": true,
			"settle_anchor": spawn_pos,
			"last_pos": spawn_pos,
			"still_ticks": 0,
		})

	host._in_isolated_hall = false
	host._isolated_hall_id = ""
	host._isolated_floor_label = ""
	host._in_interior = false
	host._interior_building_id = ""
	host._interior_floor_idx = -1
	host._interior_room_title = ""
	host._interior_blend_raw = 0.0
	host._interior_blend = 0.0
	host._cam_pan_offset = Vector3.ZERO
	host._pan_y_offset = 0.0
	host._pan_recentering = false
	host._coyote_timer = 0.0
	host._jump_buffer_timer = 0.0
	host._prev_jump_down = false
	host._stuck_move_timer = 0.0
	host._auto_3d_engaged = false
	host._auto_3d_prev_mode = "overhead"
	host._auto_3d_transitioning = false
	host._indoor_align_active = false
	host._room_center_world = Vector3.ZERO
	host._has_room_center = false
	host._room_center_offset = Vector3.ZERO
	host._safe_pos_history.clear()
	host._disp_ring.clear()
	host._sim_time_sec = 0.0
	host._watchdog_slide_cooldown = 0.0
	host._npc_yield_timer = 0.0
	host._npc_yield_active_timer = 0.0
	host._npc_yield_suppressed = false
	host._diag_watchdog_slides = 0
	host._diag_auto_recoveries = 0
	host._diag_manual_unstucks = 0
	host._diag_npc_yields = 0

	host._enforce_player_safety_props()
	host._active_leader_id = "aren"
	host._active_companion_ids.assign(["lina", "mia"])
	host._camera_mode = host._default_camera_mode
	host._reset_mode_user_states()
	host._load_slot_user_state_into_targets()
	host._sprite_comp_blend = 0.0 if host._camera_mode == "overhead" else 1.0

	host.teleport_clean_with_party(spawn_pos, spawn_yaw, spawn_cam_yaw, true)
	host._sync_camera_dof_and_tilt_shift()
	host._sync_hud_camera_badge()
	host._sync_hud_auto_3d_badge()
	apply_party_silhouette_configs(host)
	apply_overhead_sprite_scale(host, host._effective_pitch, host._sprite_comp_blend)
	host._cur_tilt_back_rad = host._cur_sprite_tilt_rad
	host._r33_comp_min_sep = maxf(host._r33_comp_min_sep, R39_COMP_STAIR_MIN_SEP_M)
	record_r39_safe_land_if_valid(host, true)
	sync_all_party_ground_shadows(host)


static func reset_actor_interpolation(host: Node) -> void:
	if host.player_body != null:
		host.player_body.reset_physics_interpolation()
	for c in host.companions:
		var cb := c.get("body", null) as CharacterBody3D
		if cb != null:
			cb.reset_physics_interpolation()
	if host._camera_pivot != null:
		host._camera_pivot.reset_physics_interpolation()
	if host.player_cam != null:
		host.player_cam.reset_physics_interpolation()


static func step_elevator_riding(host: Node, dt: float) -> bool:
	if host._elevator_builder == null or not is_instance_valid(host._elevator_builder) or not host._elevator_builder.has_method("get_elevator_state"):
		host._riding_elevator = false
		return false

	var es := host._elevator_builder.call("get_elevator_state") as Dictionary
	if es.is_empty():
		host._riding_elevator = false
		return false

	var car_center := es.get("platform_pos", es.get("car_center", Vector3(host._elev_shaft_center.x, float(es.get("platform_y", es.get("car_y", 0.0))), host._elev_shaft_center.y))) as Vector3
	var car_y := float(es.get("platform_y", es.get("car_y", car_center.y)))
	var elev_moving := bool(es.get("moving", es.get("is_moving", false)))
	var ppos: Vector3 = host.player_body.global_position
	var on_car_xz := absf(ppos.x - car_center.x) <= (ELEV_DECK_HALF_M + 0.35) and absf(ppos.z - car_center.z) <= (ELEV_DECK_HALF_M + 0.35)
	var near_car_y := absf(ppos.y - car_y) <= 1.35 or absf(ppos.y - host._last_elev_y) <= 1.35

	if elev_moving and (host._riding_elevator or (on_car_xz and near_car_y)):
		var just_started: bool = not host._riding_elevator
		host._riding_elevator = true
		host._last_elev_y = car_y

		host.player_body.velocity = Vector3.ZERO
		host.player_body.global_position = Vector3(
			clampf(ppos.x, car_center.x - 1.15, car_center.x + 0.85),
			car_y,
			clampf(ppos.z, car_center.z - 0.85, car_center.z + 1.15)
		)
		if host.aren_actor != null:
			host.aren_actor.set_motion_state("idle", Vector3.ZERO)

		var ride_slots: Array[Vector2] = [
			Vector2(car_center.x - 0.80, car_center.z - 0.55),
			Vector2(car_center.x - 0.75, car_center.z + 0.75),
		]
		for ci in range(host.companions.size()):
			var comp: Dictionary = host.companions[ci]
			var cb := comp["body"] as CharacterBody3D
			var cactor := comp["actor"] as BattleSpriteActor
			if cb == null:
				continue
			var slot_xz: Vector2 = ride_slots[ci % ride_slots.size()]
			var cur_xz := Vector2(cb.global_position.x, cb.global_position.z)
			if just_started:
				var blended_xz := cur_xz.move_toward(slot_xz, 3.0)
				cb.global_position = Vector3(blended_xz.x, car_y, blended_xz.y)
			else:
				var next_xz := cur_xz.move_toward(slot_xz, 4.2 * dt)
				cb.global_position = Vector3(next_xz.x, car_y, next_xz.y)
			cb.velocity = Vector3.ZERO
			comp["settled"] = true
			comp["settle_anchor"] = host.player_body.global_position
			comp["last_pos"] = cb.global_position
			comp["still_ticks"] = 0
			if cactor != null:
				cactor.set_motion_state("idle", Vector3.ZERO)

		host._breadcrumbs.clear()
		host._breadcrumbs.append(host.player_body.global_position)
		return true

	if host._riding_elevator and not elev_moving:
		host._riding_elevator = false
		host._last_elev_y = car_y
		host.player_body.velocity = Vector3.ZERO
		host.player_body.global_position.y = car_y
		var deck_rect := Rect2(car_center.x - 1.25, car_center.z - 1.25, 2.50, 2.50)
		seed_trail_behind(host, host.player_body.global_position, host._last_facing_yaw_deg, deck_rect)
		for comp in host.companions:
			var cb := comp["body"] as CharacterBody3D
			if cb != null:
				cb.velocity = Vector3.ZERO
				cb.global_position.y = car_y
				comp["settled"] = true
				comp["settle_anchor"] = host.player_body.global_position
				comp["last_pos"] = cb.global_position
		return false

	host._last_elev_y = car_y
	return false


static func probe_r39_floor_ray(
	host: Node,
	wx: float,
	wz: float,
	from_y: float,
	to_y: float,
	mask: int,
	exclude_rids: Array[RID] = []
) -> Dictionary:
	if host.player_body == null or not host.player_body.is_inside_tree():
		return {"hit": false, "y": from_y, "normal": Vector3.UP}
	var world: World3D = host.player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return {"hit": false, "y": from_y, "normal": Vector3.UP}
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(wx, from_y, wz),
		Vector3(wx, to_y, wz),
		mask,
		exclude_rids
	)
	rq.collide_with_areas = false
	rq.collide_with_bodies = true
	rq.hit_from_inside = false
	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return {"hit": false, "y": from_y, "normal": Vector3.UP}
	var hp: Vector3 = hit.get("position", Vector3(wx, from_y, wz)) as Vector3
	var hn: Vector3 = hit.get("normal", Vector3.UP) as Vector3
	return {"hit": true, "y": hp.y, "normal": hn}


static func has_r39_walkable_floor_underfoot(host: Node, foot_pos: Vector3) -> bool:
	if host.player_body == null:
		return false
	var res: Dictionary = probe_r39_floor_ray(
		host, foot_pos.x, foot_pos.z, foot_pos.y + 0.35, foot_pos.y - 0.45,
		LAYER_WALKABLE, [host.player_body.get_rid()]
	)
	if not bool(res.get("hit", false)):
		return false
	var gy: float = float(res["y"])
	var gn: Vector3 = res["normal"] as Vector3
	return gy > R39_SAFE_LAND_MIN_Y and gn.y >= 0.65


static func is_r39_safe_land_spot(host: Node, cand: Vector3) -> bool:
	if cand.y <= R39_SAFE_LAND_MIN_Y:
		return false
	if not has_r39_walkable_floor_underfoot(host, cand):
		return false
	return host._is_capsule_clear_solid(host.player_body, cand)


static func record_r39_safe_land_if_valid(host: Node, force: bool = false) -> void:
	if host.player_body == null or not host.player_body.is_inside_tree() or host._in_isolated_hall:
		return
	var ppos: Vector3 = host.player_body.global_position
	if ppos.y <= R39_SAFE_LAND_MIN_Y:
		return
	if not force:
		if not host.player_body.is_on_floor():
			return
		if not host._r39_safe_land_history.is_empty() and ppos.distance_to(host._r39_safe_land_history[0]) < R39_SAFE_HIST_STEP_M:
			return
	if not is_r39_safe_land_spot(host, ppos):
		return
	host._r39_safe_land_history.push_front(ppos)
	if host._r39_safe_land_history.size() > R39_SAFE_HIST_MAX:
		host._r39_safe_land_history.pop_back()
	host._r39_last_valid_safe_pos = ppos


static func probe_rings_for_safe_shore(
	host: Node,
	from_pos: Vector3,
	rings: Array[float],
	scan_top_y: float
) -> Dictionary:
	var best_pt: Vector3 = Vector3.ZERO
	var best_score: float = 1e9
	var found: bool = false
	for r: float in rings:
		for ai: int in range(16):
			var ang: float = float(ai) * (TAU / 16.0)
			var wx: float = from_pos.x + cos(ang) * r
			var wz: float = from_pos.z + sin(ang) * r
			var res: Dictionary = probe_r39_floor_ray(
				host, wx, wz, scan_top_y, R39_SAFE_LAND_MIN_Y,
				LAYER_WALKABLE, [host.player_body.get_rid()]
			)
			if not bool(res.get("hit", false)):
				continue
			var gy: float = float(res["y"])
			var gn: Vector3 = res["normal"] as Vector3
			if gy <= R39_SAFE_LAND_MIN_Y or gn.y < 0.65:
				continue
			var cand: Vector3 = Vector3(wx, gy, wz)
			if not host._is_capsule_clear_solid(host.player_body, cand):
				continue
			if not host._is_los_clear_solid(from_pos, cand):
				continue
			var score: float = absf(r - 2.4) + absf(gy - maxf(0.0, host._r39_last_valid_safe_pos.y)) * 0.15
			if score < best_score:
				best_score = score
				best_pt = cand
				found = true
		if found:
			return {"found": true, "pos": best_pt}
	return {"found": false, "pos": best_pt}


static func find_r39_rescue_shore_pos(host: Node, from_pos: Vector3) -> Vector3:
	for use_xz: bool in [false, true]:
		for cand: Vector3 in host._r39_safe_land_history:
			var d: float = Vector2(cand.x - from_pos.x, cand.z - from_pos.z).length() if use_xz else cand.distance_to(from_pos)
			if d < R39_RESCUE_MIN_DIST_M or d > R39_RESCUE_MAX_DIST_M:
				continue
			if not host._is_los_clear_solid(from_pos, cand):
				continue
			if is_r39_safe_land_spot(host, cand):
				return cand

	var near_top_y: float = clampf(maxf(from_pos.y + 3.2, 2.8), 2.5, 14.0)
	var shore_near: Dictionary = probe_rings_for_safe_shore(host, from_pos, [1.8, 2.3, 2.9, 3.5], near_top_y)
	if bool(shore_near.get("found", false)):
		return shore_near["pos"] as Vector3

	for cand2: Vector3 in host._r39_safe_land_history:
		if is_r39_safe_land_spot(host, cand2):
			return cand2

	var wide_rings: Array[float] = [4.2, 5.5, 7.5, 10.0, 14.0]
	var wide_low: Dictionary = probe_rings_for_safe_shore(host, from_pos, wide_rings, near_top_y)
	if bool(wide_low.get("found", false)):
		return wide_low["pos"] as Vector3
	var wide_high: Dictionary = probe_rings_for_safe_shore(
		host, from_pos, [1.8, 2.5, 3.5, 5.5, 8.5, 12.0],
		maxf(host._r39_last_valid_safe_pos.y + 4.0, 28.0)
	)
	if bool(wide_high.get("found", false)):
		return wide_high["pos"] as Vector3

	return host._r39_last_valid_safe_pos


static func trigger_r39_local_safe_rescue(host: Node) -> void:
	if host.player_body == null or not host.player_body.is_inside_tree():
		return
	var from_pos: Vector3 = host.player_body.global_position
	var to_pos: Vector3 = find_r39_rescue_shore_pos(host, from_pos)

	host.player_body.velocity = Vector3.ZERO
	host._combat_dodge_vel = Vector3.ZERO
	host._coyote_timer = 0.0
	host._jump_buffer_timer = 0.0
	host._stuck_move_timer = 0.0
	host._r41_stuck_anchor_pos = to_pos
	host._r41_stuck_anchor_timer = 0.0
	host._r41_escape_slide_dir = Vector3.ZERO
	host._r41_escape_slide_timer = 0.0
	host._r41_render_frame_start_pos = to_pos
	host._r41_render_frame_start_valid = true
	host._r41_phys_step_start_pos = to_pos
	host._r41_phys_step_start_valid = true
	host._disp_ring.clear()

	host.player_body.global_position = to_pos
	host.player_body.reset_physics_interpolation()
	if host.aren_actor != null and is_instance_valid(host.aren_actor):
		host.aren_actor.set_motion_state("idle", Vector3.ZERO)

	var target_pivot_y: float = to_pos.y + host._get_active_pivot_y(host._cam_pitch_deg)
	if absf(target_pivot_y - host._cam_smooth_y) > 4.0:
		host._cam_smooth_y = target_pivot_y

	seed_trail_behind(host, to_pos, host._last_facing_yaw_deg)
	reposition_companions_clear(host, to_pos, R39_COMP_STAIR_MIN_SEP_M)
	sync_all_party_ground_shadows(host)

	host._r39_local_rescue_count += 1
	host.r39_local_rescue_triggered.emit(from_pos, to_pos)

	if host._r39_rescue_toast_cooldown <= 0.0 and host._ui_hud != null and is_instance_valid(host._ui_hud) and host._ui_hud.has_method("show_toast"):
		host._ui_hud.call("show_toast", "水深危险，已安全返回附近岸边", 2.6)
		host._r39_rescue_toast_cooldown = 1.2


static func get_companion_world_pos(host: Node, comp_slot: int) -> Vector3:
	if comp_slot < 0 or comp_slot >= host.companions.size():
		return Vector3.ZERO
	var cb: CharacterBody3D = host.companions[comp_slot].get("body", null) as CharacterBody3D
	if cb != null and is_instance_valid(cb):
		return host._get_n3d_pos(cb)
	return Vector3.ZERO


static func get_party_positions(host: Node) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if host.player_body != null:
		pts.append(host.player_body.global_position)
	for c in host.companions:
		var cb := c.get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb) and cb.visible:
			pts.append(cb.global_position)
	return pts


static func get_party_diagnostics(host: Node) -> Dictionary:
	var min_pair := 999.0
	var any_corridor := false
	var actors: Array[CharacterBody3D] = []
	if host.player_body != null:
		actors.append(host.player_body)
	for c in host.companions:
		var cb := c.get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb) and cb.visible:
			actors.append(cb)
	for i in range(actors.size()):
		for j in range(i + 1, actors.size()):
			var a := actors[i].global_position
			var b := actors[j].global_position
			var hd := Vector2(a.x - b.x, a.z - b.z).length()
			min_pair = minf(min_pair, hd)
	if host.player_body != null and host.player_cam != null:
		var ppos: Vector3 = host.player_body.global_position
		var cam_xz := Vector2(host.player_cam.global_position.x, host.player_cam.global_position.z)
		var player_xz := Vector2(ppos.x, ppos.z)
		var seg := player_xz - cam_xz
		var seg_len := seg.length()
		var view_dir := (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
		var cam_right := Vector2(-view_dir.y, view_dir.x)
		for c in host.companions:
			var cb := c.get("body", null) as CharacterBody3D
			if cb == null or not cb.visible:
				continue
			var cor: Dictionary = host._eval_cam_corridor(Vector2(cb.global_position.x, cb.global_position.z), cam_xz, player_xz, view_dir, cam_right, seg_len) as Dictionary
			if bool(cor.get("true_blocking", false)):
				any_corridor = true
				break
	return {
		"min_pair_horiz_dist_m": snappedf(min_pair, 0.001),
		"any_in_cam_corridor": any_corridor,
	}


static func register_external_tilt_actor(host: Node, actor: Node) -> void:
	host._r40_ext_force_sync = true
	if actor == null or not is_instance_valid(actor):
		return
	if not host._external_tilt_actors.has(actor):
		host._external_tilt_actors.append(actor)
	if actor.has_method("set_tilt_back_rad"):
		actor.call("set_tilt_back_rad", host._cur_sprite_tilt_rad)
	sync_actor_tilt_and_dist(actor, host._cur_sprite_tilt_rad, get_effective_cam_dist_m(host))


static func get_r39_physics_diagnostics(host: Node) -> Dictionary:
	var relief_cnt: int = 0
	var seen_ids: Dictionary = {}
	var candidates: Array[Node] = []
	if host.aren_actor != null and is_instance_valid(host.aren_actor):
		candidates.append(host.aren_actor)
	for comp: Dictionary in host.companions:
		var ca: BattleSpriteActor = comp.get("actor", null) as BattleSpriteActor
		if ca != null and is_instance_valid(ca):
			candidates.append(ca)
	for ext_v: Variant in host._external_tilt_actors:
		if is_instance_valid(ext_v) and (ext_v is Node):
			candidates.append(ext_v as Node)
	for node_a: Node in candidates:
		var iid: int = node_a.get_instance_id()
		if seen_ids.has(iid):
			continue
		seen_ids[iid] = true
		if node_a.has_method("is_relief_depth_enabled") and bool(node_a.call("is_relief_depth_enabled")):
			relief_cnt += 1

	return {
		"local_rescue_count": host._r39_local_rescue_count,
		"center_fall_teleports": host._r39_center_fall_teleports,
		"relief_actors_count": relief_cnt,
		"cam_dist_m": snappedf(get_effective_cam_dist_m(host), 0.01),
		"cur_tilt_deg": snappedf(rad_to_deg(host._cur_sprite_tilt_rad), 0.01),
		"world_bounds": host.get_world_bounds(),
		"safe_land_history_size": host._r39_safe_land_history.size(),
		"companion_min_sep_m": compute_live_companion_min_sep_m(host),
	}
