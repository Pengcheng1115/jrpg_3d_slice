extends R36PlayerController
class_name R38PlayerController

## Round 38 Heroic Sprite Proportion, Foot-Anchored Overhead Tilt, Anti-Distortion & Occlusion Controller.
## - Searches `res://assets/round38_heroes/sprites/chars` FIRST (1024x512 128px-cell sheets)
##   and dynamically measures cell span from `tex.get_height() / 4`.
## - Spawns all party heroes as `R38BattleSpriteActor` with calibrated heights
##   (`aren: 1.70m`, `baron: 1.82m`, `lina: 1.60m`, `mia: 1.56m`) and role-tinted occluded silhouettes.
## - Replaces legacy vertical sprite stretching with ZERO-stretch (`scale = Vector3.ONE`) foot-anchored
##   `tilt_back_rad` synced to leader, companions, and registered external actors (NPCs / monsters).
## - Clamps overhead exterior & interior `pitch_min = -56.0 deg`, and smoothly bounds combat overhead
##   pitch inside `[-44.0, -24.0]`.
## - Adds smooth outdoor Fine Foreground Occluder Soft-Fade (`transparency -> 0.58` via `move_toward`)
##   strictly for trees, canopies, lamps, posts, banners, signs & awnings (NEVER main buildings/towers).
## - Preserves 100% of R33-R36 camera smoothness, PHYSICS_INTERPOLATION_MODE_OFF on pivot/camera,
##   non-forced 3D combat camera, and IME-immune physical keycodes.

const R38_CHARS_DIR: String = "res://assets/round38_heroes/sprites/chars"
const R38_ACTOR_SCRIPT_PATH: String = "res://scripts/round38_polish/r38_battle_sprite_actor.gd"
const R38_SPRITE_SHADER_PATH: String = "res://shaders/round38_polish/r38_hd2d_sprite.gdshader"
const R38_FOLIAGE_FADE_SHADER_PATH: String = "res://shaders/round38_polish/r38_foliage_fade.gdshader"

const R38_SPRITE_SEARCH_DIRS: Array[String] = [
	"res://assets/round38_heroes/sprites/chars",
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
}

const R38_LEADER_SIL_FILL: Color = Color(0.24, 0.78, 0.96, 0.34)
const R38_LEADER_SIL_RIM: Color = Color(1.0, 0.90, 0.48, 0.92)
const R38_COMP_SIL_FILL: Color = Color(0.26, 0.64, 0.96, 0.28)
const R38_COMP_SIL_RIM: Color = Color(0.68, 0.90, 1.0, 0.82)

const R38_OVERHEAD_EXT_PITCH_MIN: float = -56.0
const R38_OVERHEAD_INT_PITCH_MIN: float = -56.0
const R38_COMBAT_OVERHEAD_PITCH_MIN: float = -44.0
const R38_COMBAT_OVERHEAD_PITCH_MAX: float = -24.0

const R38_FINE_OCC_TARGET_TR: float = 0.64
const R38_FINE_OCC_FADE_IN_SPEED: float = 3.6
const R38_FINE_OCC_FADE_OUT_SPEED: float = 2.8
const R38_FINE_OCC_SCAN_INTERVAL: float = 0.052

const R38_FINE_OCC_INCLUDE_KEYS: Array[String] = [
	"tree", "canopy", "crown", "foliage", "leaf", "leaves", "oak", "pine", "cypress",
	"trunk", "branch", "bush", "shrub", "hedge",
	"lamp", "lantern", "streetlamp", "lamppost", "lightpost", "post", "pole",
	"banner", "pennant", "flag", "bunting", "garland",
	"sign", "signboard", "awning", "pergola", "trellis", "umbrella",
]

const R38_FINE_OCC_EXEMPT_SOLID_KEYS: Array[String] = [
	"lantern", "lamp", "banner", "pennant", "flag", "sign", "awning", "canopy", "pergola",
]

const R38_FINE_OCC_EXCLUDE_KEYS: Array[String] = [
	"wall", "tower", "building", "house", "facade", "roof", "gable", "floor", "ceiling",
	"foundation", "terrain", "cliff", "bridge", "stair", "ramp", "plaza", "cobble", "road",
	"pier", "dock", "water", "ocean", "lake", "megabatch", "worldbatch", "cutaway",
	"interior", "spritequad", "silhouettequad", "contactshadow", "prebind", "cathedral",
	"windmill", "bazaar", "tavern", "guild", "bakery", "library", "inn", "keep", "citadel",
	"gatehouse", "buttress", "altar", "monolith", "statue",
]

var _r38_sprite_shader_loaded: bool = false
var _r38_sprite_shader: Shader = null
var _r38_tex_cache: Dictionary = {}

var _cur_sprite_tilt_rad: float = 0.0
var _external_tilt_actors: Array[Node] = []

var _fine_occluders: Array[Dictionary] = []
var _fine_occluder_ids: Dictionary = {}
var _active_faded_occluders: Array[Dictionary] = []
var _r38_foliage_fade_mats: Array[ShaderMaterial] = []
var _r38_foliage_fade_shader: Shader = null
var _fine_occ_scan_accum: float = 0.0
var _fine_occ_hit_count: int = 0
var _fine_occ_active_faded_count: int = 0
var _fine_occ_max_tr: float = 0.0
var _fine_occ_peak_step: float = 0.0
var showcase_freeze_companions: bool = false


func _clamp_r38_overhead_mode_cfg() -> void:
	if not _mode_cfg.has("overhead"):
		return
	var oh: Dictionary = _mode_cfg["overhead"] as Dictionary
	if oh.has("exterior") and oh["exterior"] is Dictionary:
		var ext: Dictionary = oh["exterior"] as Dictionary
		ext["pitch_min"] = maxf(float(ext.get("pitch_min", R38_OVERHEAD_EXT_PITCH_MIN)), R38_OVERHEAD_EXT_PITCH_MIN)
		ext["pitch"] = clampf(float(ext.get("pitch", -45.0)), float(ext["pitch_min"]), float(ext.get("pitch_max", -16.0)))
		oh["exterior"] = ext
	if oh.has("interior") and oh["interior"] is Dictionary:
		var intr: Dictionary = oh["interior"] as Dictionary
		intr["pitch_min"] = maxf(float(intr.get("pitch_min", R38_OVERHEAD_INT_PITCH_MIN)), R38_OVERHEAD_INT_PITCH_MIN)
		intr["pitch"] = clampf(float(intr.get("pitch", -40.0)), float(intr["pitch_min"]), float(intr.get("pitch_max", -20.0)))
		oh["interior"] = intr
	_mode_cfg["overhead"] = oh


func _ensure_default_mode_cfg() -> void:
	super._ensure_default_mode_cfg()
	_clamp_r38_overhead_mode_cfg()


func _parse_contract(contract: Dictionary) -> void:
	super._parse_contract(contract)
	_clamp_r38_overhead_mode_cfg()
	_reset_mode_user_states()


func _spawn_party() -> void:
	super._spawn_party()
	if _camera_pivot != null:
		_camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if player_cam != null:
		player_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_apply_party_silhouette_configs()
	_apply_overhead_sprite_scale(_effective_pitch, _sprite_comp_blend)


func sync_active_party_visuals(leader_id: String, companion_ids: Array[String]) -> void:
	super.sync_active_party_visuals(leader_id, companion_ids)
	_apply_party_silhouette_configs()
	_apply_overhead_sprite_scale(_effective_pitch, _sprite_comp_blend)


func _apply_party_silhouette_configs() -> void:
	if aren_actor != null and is_instance_valid(aren_actor) and aren_actor.has_method("set_silhouette_config"):
		aren_actor.call("set_silhouette_config", true, R38_LEADER_SIL_FILL, R38_LEADER_SIL_RIM)
	for comp: Dictionary in companions:
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ca != null and is_instance_valid(ca) and ca.has_method("set_silhouette_config"):
			ca.call("set_silhouette_config", true, R38_COMP_SIL_FILL, R38_COMP_SIL_RIM)


func _ensure_r38_sprite_shader() -> Shader:
	if not _r38_sprite_shader_loaded:
		_r38_sprite_shader_loaded = true
		if ResourceLoader.exists(R38_SPRITE_SHADER_PATH):
			_r38_sprite_shader = ResourceLoader.load(R38_SPRITE_SHADER_PATH) as Shader
	return _r38_sprite_shader


func _make_sprite_actor(char_key: String, enable_badge: bool) -> R25HD2DSpriteActor:
	var actor: R38BattleSpriteActor = R38BattleSpriteActor.new()
	actor.name = "Actor_%s" % char_key
	_configure_party_sprite_actor(actor, char_key, enable_badge)
	return actor


func _resolve_char_sheet_tex(char_key: String) -> Texture2D:
	var clean_k: String = char_key.strip_edges().to_lower()
	if _r38_tex_cache.has(clean_k):
		return _r38_tex_cache[clean_k] as Texture2D

	# Strictly prioritize R38 hero sheets on disk FIRST even if an older Materials class is injected
	var fn: String = clean_k + "_sheet.png"
	var p38: String = R38_CHARS_DIR.path_join(fn)
	var abs_p38: String = ProjectSettings.globalize_path(p38)
	if FileAccess.file_exists(abs_p38):
		var img38: Image = Image.load_from_file(abs_p38)
		if img38 != null and not img38.is_empty():
			if img38.is_compressed():
				img38.decompress()
			if img38.has_mipmaps():
				img38.clear_mipmaps()
			if img38.get_format() != Image.FORMAT_RGBA8:
				img38.convert(Image.FORMAT_RGBA8)
			var itex38: ImageTexture = ImageTexture.create_from_image(img38)
			itex38.set_meta("r38_tex_path", p38)
			_r38_tex_cache[clean_k] = itex38
			return itex38

	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_v: Variant = _mats.call("get_char_sheet_texture", clean_k)
		if t_v is Texture2D:
			var t2d: Texture2D = t_v as Texture2D
			_r38_tex_cache[clean_k] = t2d
			return t2d

	for dir_p: String in R38_SPRITE_SEARCH_DIRS:
		var res_p: String = dir_p.path_join(fn)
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
				_r38_tex_cache[clean_k] = itex
				return itex
		elif ResourceLoader.exists(res_p):
			var loaded: Resource = ResourceLoader.load(res_p)
			if loaded is Texture2D:
				var tex_l: Texture2D = loaded as Texture2D
				_r38_tex_cache[clean_k] = tex_l
				return tex_l

	return super._resolve_char_sheet_tex(clean_k)


func _get_hero_target_height_m(char_key: String) -> float:
	var clean_k: String = char_key.strip_edges().to_lower()
	return float(R38_HERO_TARGET_HEIGHTS_M.get(clean_k, 1.62))


func get_calibrated_party_heights() -> Dictionary:
	var d: Dictionary = super.get_calibrated_party_heights()
	d["targets_m"] = R38_HERO_TARGET_HEIGHTS_M.duplicate()
	return d


func _measure_char_sheet_span(tex: Texture2D, fallback_px_h: int = 81) -> Dictionary:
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


func _configure_party_sprite_actor(actor: R25HD2DSpriteActor, char_key: String, enable_badge: bool) -> void:
	var clean_k: String = char_key.strip_edges().to_lower()
	var tex: Texture2D = _resolve_char_sheet_tex(clean_k)
	var span: Dictionary = _measure_char_sheet_span(tex, 108 if clean_k == "baron" else 102)
	var cell_h: int = int(span.get("cell_h", 96))
	var px_h: int = int(span.get("px_h", 81))
	var foot_y: float = float(span.get("foot_y", float(cell_h - 2)))
	var cols: int = 6
	if tex != null and cell_h > 0 and tex.get_width() >= cell_h:
		cols = maxi(1, int(round(float(tex.get_width()) / float(cell_h))))
	elif tex != null and tex.get_width() >= 700:
		cols = 8

	var sh_r38: Shader = _ensure_r38_sprite_shader()
	var mat: ShaderMaterial = null
	if _mats != null and _mats.has_method("get_battle_sprite_mat"):
		var bm_v: Variant = _mats.call("get_battle_sprite_mat", tex, cols, 4, 0.0)
		if bm_v is ShaderMaterial:
			mat = bm_v as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
	if sh_r38 != null and mat.shader != sh_r38:
		mat.shader = sh_r38
	if tex != null:
		mat.set_shader_parameter("sprite_tex", tex)

	var target_h: float = _get_hero_target_height_m(clean_k)
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.008, 0.032)
	var shadow_r: float = 0.48 if clean_k == "baron" else (0.43 if clean_k == "aren" else 0.40)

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
	actor.scale = Vector3.ONE
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", float(px_h) * px_size_m)
	actor.set_meta("cell_px_h", cell_h)

	if actor.has_method("set_tilt_back_rad"):
		actor.call("set_tilt_back_rad", _cur_sprite_tilt_rad)
	if actor.has_method("set_silhouette_config"):
		var is_leader: bool = (actor == aren_actor) or (aren_actor == null and clean_k == _active_leader_id)
		if is_leader:
			actor.call("set_silhouette_config", true, R38_LEADER_SIL_FILL, R38_LEADER_SIL_RIM)
		else:
			actor.call("set_silhouette_config", true, R38_COMP_SIL_FILL, R38_COMP_SIL_RIM)


func register_external_tilt_actor(actor: Node) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	if not _external_tilt_actors.has(actor):
		_external_tilt_actors.append(actor)
	if actor.has_method("set_tilt_back_rad"):
		actor.call("set_tilt_back_rad", _cur_sprite_tilt_rad)


func unregister_external_tilt_actor(actor: Node) -> void:
	if actor == null:
		return
	_external_tilt_actors.erase(actor)


func get_current_sprite_tilt_rad() -> float:
	return _cur_sprite_tilt_rad


func _apply_overhead_sprite_scale(pitch_deg: float, sprite_blend: float) -> void:
	# ZERO vertical stretch distortion: keep all party sprite nodes strictly at Vector3.ONE
	# and compensate overhead foreshortening cleanly via foot-anchored shader tilt_back_rad.
	var b: float = clampf(sprite_blend, 0.0, 1.0)
	var tilt_rad: float = deg_to_rad(clampf((absf(pitch_deg) - 18.0) * 0.52, 0.0, 22.0)) * (1.0 - b)
	_cur_sprite_tilt_rad = tilt_rad

	if aren_actor != null and is_instance_valid(aren_actor):
		aren_actor.scale = Vector3.ONE
		if aren_actor.has_method("set_tilt_back_rad"):
			aren_actor.call("set_tilt_back_rad", tilt_rad)

	for comp: Dictionary in companions:
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ca != null and is_instance_valid(ca):
			ca.scale = Vector3.ONE
			if ca.has_method("set_tilt_back_rad"):
				ca.call("set_tilt_back_rad", tilt_rad)

	if not _external_tilt_actors.is_empty():
		var pruned: Array[Node] = []
		for ext_n: Node in _external_tilt_actors:
			if ext_n != null and is_instance_valid(ext_n):
				pruned.append(ext_n)
				if ext_n.has_method("set_tilt_back_rad"):
					ext_n.call("set_tilt_back_rad", tilt_rad)
		if pruned.size() != _external_tilt_actors.size():
			_external_tilt_actors = pruned


func _compute_overhead_safe_pitch_deg(
	focus: Vector3,
	yaw_deg: float,
	user_pitch_deg: float,
	dist: float
) -> float:
	var safe_p: float = super._compute_overhead_safe_pitch_deg(focus, yaw_deg, user_pitch_deg, dist)
	if _combat_camera_active and _camera_mode == "overhead" and not _cinema_cam_active:
		return clampf(safe_p, R38_COMBAT_OVERHEAD_PITCH_MIN, R38_COMBAT_OVERHEAD_PITCH_MAX)
	var floor_min: float = R38_OVERHEAD_INT_PITCH_MIN if _is_interior_space() else R38_OVERHEAD_EXT_PITCH_MIN
	return maxf(safe_p, floor_min)


func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	if _camera_mode == "overhead":
		if _combat_camera_active and not _cinema_cam_active:
			_cam_pitch_deg = clampf(_cam_pitch_deg, R38_COMBAT_OVERHEAD_PITCH_MIN, R38_COMBAT_OVERHEAD_PITCH_MAX)
		else:
			var floor_min: float = R38_OVERHEAD_INT_PITCH_MIN if _is_interior_space() else R38_OVERHEAD_EXT_PITCH_MIN
			if _cam_pitch_deg < floor_min:
				_cam_pitch_deg = floor_min


func _step_companions(dt: float) -> void:
	if showcase_freeze_companions:
		return
	super._step_companions(dt)


func _update_camera_transform(dt: float, force_raw: bool = false) -> void:
	if _camera_mode == "overhead":
		if _combat_camera_active and not _cinema_cam_active:
			_cam_pitch_deg = clampf(_cam_pitch_deg, R38_COMBAT_OVERHEAD_PITCH_MIN, R38_COMBAT_OVERHEAD_PITCH_MAX)
		else:
			var floor_min: float = R38_OVERHEAD_INT_PITCH_MIN if _is_interior_space() else R38_OVERHEAD_EXT_PITCH_MIN
			if _cam_pitch_deg < floor_min:
				_cam_pitch_deg = floor_min

	# When fleeing far (>15m) from a boss/enemy to disengage, keep combat focus close to the player
	# so the hero is never pushed off the bottom edge behind the [F]/[Space] combat HUD buttons.
	var saved_target_pos: Vector3 = _combat_target_world_pos
	var clamped_combat_target: bool = false
	if _combat_camera_active and _has_combat_target_pos and not _cinema_cam_active and player_body != null and is_instance_valid(player_body):
		var b_pos: Vector3 = _get_n3d_pos(player_body)
		var to_e: Vector3 = _combat_target_world_pos - b_pos
		var d_xz: float = Vector2(to_e.x, to_e.z).length()
		if d_xz > 15.0:
			var dir_xz: Vector2 = Vector2(to_e.x, to_e.z) / d_xz
			_combat_target_world_pos = Vector3(b_pos.x + dir_xz.x * 7.5, b_pos.y + clampf(to_e.y, -1.5, 2.0), b_pos.z + dir_xz.y * 7.5)
			clamped_combat_target = true

	super._update_camera_transform(dt, force_raw)
	if clamped_combat_target:
		_combat_target_world_pos = saved_target_pos
	_step_fine_foreground_occluders(dt, force_raw)
	_sync_r38_foliage_corridor_uniforms()


func _is_qualifying_fine_occluder(mi: MeshInstance3D) -> bool:
	if mi == null or not is_instance_valid(mi) or mi.mesh == null:
		return false
	if bool(mi.get_meta("r38_solid_occluder", false)):
		return false
	if bool(mi.get_meta("r38_fine_occluder", false)):
		return true

	var own_l: String = mi.name.to_lower()
	var par: Node = mi.get_parent()
	var par_l: String = par.name.to_lower() if par != null else ""

	# Never fade sprites, silhouettes, shadows, or mega-batched world chunks
	if own_l in ["spritequad", "silhouettequad", "contactshadowdisc"]:
		return false
	if "megabatch" in own_l or "worldbatch" in own_l or "cutaway" in own_l:
		return false

	var matched_include: bool = false
	for inc_k: String in R38_FINE_OCC_INCLUDE_KEYS:
		if inc_k in own_l or inc_k in par_l:
			matched_include = true
			break
	if not matched_include:
		return false

	# Reject main building walls/towers/roofs/terrain unless node itself is explicitly a lantern/banner/sign/awning/canopy
	var own_exempt: bool = false
	for ex_k: String in R38_FINE_OCC_EXEMPT_SOLID_KEYS:
		if ex_k in own_l:
			own_exempt = true
			break
	if not own_exempt:
		for exc_k: String in R38_FINE_OCC_EXCLUDE_KEYS:
			if exc_k in own_l:
				return false

	# Geometric AABB safety guard: never fade massive structural meshes or terrain chunks
	var local_aabb: AABB = mi.mesh.get_aabb()
	var xform: Transform3D = mi.global_transform if mi.is_inside_tree() else mi.transform
	var world_aabb: AABB = xform * local_aabb
	var sz: Vector3 = world_aabb.size
	var max_horiz: float = maxf(sz.x, sz.z)
	var max_dim: float = maxf(max_horiz, sz.y)
	if max_dim < 0.25 or max_horiz > 12.0 or sz.y > 14.0:
		return false
	return true


func register_fine_occluders_under(root: Node) -> int:
	if root == null or not is_instance_valid(root):
		return 0
	var added: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur == null or not is_instance_valid(cur):
			continue
		# Skip actors subtree so party/NPC/monster meshes are never treated as foreground occluders
		if cur.name == "ActorsRoot" or cur is R25HD2DSpriteActor:
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
		if not (cur is MeshInstance3D):
			continue
		var mi: MeshInstance3D = cur as MeshInstance3D
		var iid: int = mi.get_instance_id()
		if _fine_occluder_ids.has(iid):
			continue
		if not _is_qualifying_fine_occluder(mi):
			continue
		var in_tree: bool = mi.is_inside_tree()
		var xform: Transform3D = mi.global_transform if in_tree else mi.transform
		var world_aabb: AABB = xform * mi.mesh.get_aabb()
		var center: Vector3 = world_aabb.get_center()
		var radius: float = world_aabb.size.length() * 0.5
		_fine_occluder_ids[iid] = true
		_fine_occluders.append({
			"node": mi,
			"aabb": world_aabb,
			"center": center,
			"radius": radius,
			"aabb_ready": in_tree,
			"hit": false,
			"cur_tr": mi.transparency,
			"orig_tr": mi.transparency,
			"orig_mat_ov": mi.material_override,
			"fade_mat": null,
			"using_fade_mat": false,
		})
		added += 1
	_upgrade_foliage_multimeshes_under(root)
	return added


func _upgrade_foliage_multimeshes_under(root: Node) -> int:
	if root == null or not is_instance_valid(root):
		return 0
	if _r38_foliage_fade_shader == null and ResourceLoader.exists(R38_FOLIAGE_FADE_SHADER_PATH):
		_r38_foliage_fade_shader = ResourceLoader.load(R38_FOLIAGE_FADE_SHADER_PATH) as Shader
	if _r38_foliage_fade_shader == null:
		return 0
	var upgraded: int = 0
	var seen_rids: Dictionary = {}
	for existing_m: ShaderMaterial in _r38_foliage_fade_mats:
		if existing_m != null:
			seen_rids[existing_m.get_rid().get_id()] = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur == null or not is_instance_valid(cur):
			continue
		if cur.name == "ActorsRoot":
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MultiMeshInstance3D:
			var mmi: MultiMeshInstance3D = cur as MultiMeshInstance3D
			var mm: MultiMesh = mmi.multimesh
			if mm == null or mm.mesh == null:
				continue
			var m_ov: Material = mmi.material_override
			if m_ov is ShaderMaterial:
				var shm_ov: ShaderMaterial = m_ov as ShaderMaterial
				if shm_ov.shader != null and ("r29_foliage_3d" in shm_ov.shader.resource_path or "r28_foliage_3d" in shm_ov.shader.resource_path or "r38_foliage_fade" in shm_ov.shader.resource_path):
					shm_ov.shader = _r38_foliage_fade_shader
					var rid0: int = shm_ov.get_rid().get_id()
					if not seen_rids.has(rid0):
						seen_rids[rid0] = true
						_r38_foliage_fade_mats.append(shm_ov)
						upgraded += 1
			for si: int in range(mm.mesh.get_surface_count()):
				var sm: Material = mm.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var shm: ShaderMaterial = sm as ShaderMaterial
					if shm.shader != null and ("r29_foliage_3d" in shm.shader.resource_path or "r28_foliage_3d" in shm.shader.resource_path or "r38_foliage_fade" in shm.shader.resource_path):
						shm.shader = _r38_foliage_fade_shader
						var rid1: int = shm.get_rid().get_id()
						if not seen_rids.has(rid1):
							seen_rids[rid1] = true
							_r38_foliage_fade_mats.append(shm)
							upgraded += 1
		elif cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh == null:
				continue
			for si2: int in range(mi.mesh.get_surface_count()):
				var sm2: Material = mi.get_surface_override_material(si2)
				if sm2 == null:
					sm2 = mi.mesh.surface_get_material(si2)
				if sm2 is ShaderMaterial:
					var shm2: ShaderMaterial = sm2 as ShaderMaterial
					if shm2.shader != null and ("r29_foliage_3d" in shm2.shader.resource_path or "r28_foliage_3d" in shm2.shader.resource_path):
						shm2.shader = _r38_foliage_fade_shader
						var rid2: int = shm2.get_rid().get_id()
						if not seen_rids.has(rid2):
							seen_rids[rid2] = true
							_r38_foliage_fade_mats.append(shm2)
							upgraded += 1
	return upgraded


func _sync_r38_foliage_corridor_uniforms() -> void:
	if _r38_foliage_fade_mats.is_empty():
		return
	var active: bool = (
		_camera_mode == "overhead"
		and not _is_interior_space()
		and not _cinema_cam_active
		and player_body != null
		and is_instance_valid(player_body)
		and player_cam != null
		and is_instance_valid(player_cam)
	)
	var cam_p: Vector3 = _get_n3d_pos(player_cam) if active else Vector3.ZERO
	var foc_p: Vector3 = (_get_n3d_pos(player_body) + Vector3(0.0, 1.05, 0.0)) if active else Vector3.ZERO
	for fm: ShaderMaterial in _r38_foliage_fade_mats:
		if fm == null:
			continue
		fm.set_shader_parameter(&"occ_fade_active", active)
		if active:
			fm.set_shader_parameter(&"occ_cam_pos", cam_p)
			fm.set_shader_parameter(&"occ_focus_pos", foc_p)
			fm.set_shader_parameter(&"occ_radius_m", 2.75)


func _ensure_fine_fade_material(entry: Dictionary, mi: MeshInstance3D) -> StandardMaterial3D:
	var cached: Variant = entry.get("fade_mat", null)
	if cached is StandardMaterial3D:
		return cached as StandardMaterial3D
	var src_mat: Material = entry.get("orig_mat_ov", null) as Material
	if src_mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		src_mat = mi.get_surface_override_material(0)
		if src_mat == null:
			src_mat = mi.mesh.surface_get_material(0)
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.roughness = 0.84
	fm.metallic = 0.0
	var base_col: Color = Color(0.74, 0.86, 0.68, 1.0)
	if src_mat is ShaderMaterial:
		var shm: ShaderMaterial = src_mat as ShaderMaterial
		var atex: Variant = shm.get_shader_parameter(&"albedo_tex")
		if atex is Texture2D:
			fm.albedo_texture = atex as Texture2D
		var tcol: Variant = shm.get_shader_parameter(&"tint")
		if tcol is Color:
			base_col = tcol as Color
		var ign_vc: Variant = shm.get_shader_parameter(&"ignore_vertex_color")
		fm.vertex_color_use_as_albedo = not bool(ign_vc) if (ign_vc is bool) else true
	elif src_mat is StandardMaterial3D:
		var sm: StandardMaterial3D = src_mat as StandardMaterial3D
		fm.albedo_texture = sm.albedo_texture
		base_col = sm.albedo_color
		fm.vertex_color_use_as_albedo = sm.vertex_color_use_as_albedo
	fm.albedo_color = Color(base_col.r, base_col.g, base_col.b, 1.0)
	entry["fade_base_col"] = base_col
	entry["fade_mat"] = fm
	return fm


func _apply_fine_occluder_visual_tr(entry: Dictionary, mi: MeshInstance3D, tr: float) -> void:
	var orig_tr: float = float(entry.get("orig_tr", 0.0))
	mi.transparency = tr
	if tr > orig_tr + 0.015:
		var fm: StandardMaterial3D = _ensure_fine_fade_material(entry, mi)
		var bc: Color = entry.get("fade_base_col", Color.WHITE) as Color
		fm.albedo_color = Color(bc.r, bc.g, bc.b, clampf(1.0 - tr, 0.24, 1.0))
		if not bool(entry.get("using_fade_mat", false)):
			mi.material_override = fm
			entry["using_fade_mat"] = true
	else:
		if bool(entry.get("using_fade_mat", false)):
			mi.material_override = entry.get("orig_mat_ov", null) as Material
			entry["using_fade_mat"] = false


func _step_fine_foreground_occluders(dt: float, force_raw: bool = false) -> void:
	if _fine_occluders.is_empty():
		_fine_occ_hit_count = 0
		_fine_occ_active_faded_count = 0
		_fine_occ_max_tr = 0.0
		return

	var step_dt: float = clampf(dt, 0.0, 0.1)
	var allow_fade: bool = (
		_camera_mode == "overhead"
		and not _is_interior_space()
		and not _cinema_cam_active
		and player_body != null
		and is_instance_valid(player_body)
		and player_cam != null
		and is_instance_valid(player_cam)
	)

	var do_scan: bool = true
	if not force_raw and _fine_occluders.size() > 160:
		_fine_occ_scan_accum += step_dt
		if _fine_occ_scan_accum < R38_FINE_OCC_SCAN_INTERVAL:
			do_scan = false
		else:
			_fine_occ_scan_accum = 0.0
	else:
		_fine_occ_scan_accum = 0.0

	var seg_start: Vector3 = Vector3.ZERO
	var seg_end: Vector3 = Vector3.ZERO
	var seg_dir: Vector3 = Vector3.FORWARD
	var seg_len: float = 0.0
	var seg_mid_x: float = 0.0
	var seg_mid_z: float = 0.0
	var seg_reach: float = 0.0
	if allow_fade:
		var body_origin: Vector3 = _get_n3d_pos(player_body)
		var player_focus: Vector3 = body_origin + Vector3(0.0, 1.05, 0.0)
		seg_start = _get_n3d_pos(player_cam)
		var ab: Vector3 = player_focus - seg_start
		seg_len = ab.length()
		if seg_len >= 1.5:
			seg_dir = ab / seg_len
			# Stop segment slightly in front of the character so props behind the player never fade
			seg_end = player_focus - seg_dir * 0.45
			seg_mid_x = (seg_start.x + seg_end.x) * 0.5
			seg_mid_z = (seg_start.z + seg_end.z) * 0.5
			seg_reach = seg_len * 0.5 + 14.0
		else:
			allow_fade = false

	# Fast path on non-scan frames: only interpolate currently faded/active occluders (typically 0..3 instead of 400+!)
	if not do_scan and not force_raw:
		if _active_faded_occluders.is_empty():
			return
		var still_active: Array[Dictionary] = []
		var faded_fast: int = 0
		var max_tr_fast: float = 0.0
		var hit_fast: int = 0
		for entry_f: Dictionary in _active_faded_occluders:
			var mi_f: MeshInstance3D = entry_f.get("node", null) as MeshInstance3D
			if mi_f == null or not is_instance_valid(mi_f):
				continue
			var hit_f: bool = bool(entry_f.get("hit", false)) and allow_fade
			if hit_f:
				hit_fast += 1
			var orig_f: float = float(entry_f.get("orig_tr", 0.0))
			var cur_f: float = float(entry_f.get("cur_tr", orig_f))
			var tgt_f: float = maxf(orig_f, R38_FINE_OCC_TARGET_TR) if hit_f else orig_f
			var next_f: float = cur_f
			if absf(tgt_f - cur_f) > 0.0001:
				var rate_f: float = R38_FINE_OCC_FADE_IN_SPEED if tgt_f > cur_f else R38_FINE_OCC_FADE_OUT_SPEED
				next_f = move_toward(cur_f, tgt_f, rate_f * step_dt)
				_fine_occ_peak_step = maxf(_fine_occ_peak_step, absf(next_f - cur_f))
				entry_f["cur_tr"] = next_f
				_apply_fine_occluder_visual_tr(entry_f, mi_f, next_f)
			if next_f > orig_f + 0.01:
				faded_fast += 1
			if next_f > max_tr_fast:
				max_tr_fast = next_f
			if hit_f or absf(next_f - orig_f) > 0.001:
				still_active.append(entry_f)
		_active_faded_occluders = still_active
		_fine_occ_hit_count = hit_fast
		_fine_occ_active_faded_count = faded_fast
		_fine_occ_max_tr = max_tr_fast
		return

	var hit_cnt: int = 0
	var faded_cnt: int = 0
	var max_tr: float = 0.0
	var needs_prune: bool = false
	var next_active: Array[Dictionary] = []

	for entry: Dictionary in _fine_occluders:
		var mi: MeshInstance3D = entry.get("node", null) as MeshInstance3D
		if mi == null or not is_instance_valid(mi):
			needs_prune = true
			continue

		if not bool(entry.get("aabb_ready", false)) and mi.is_inside_tree() and mi.mesh != null:
			var refreshed: AABB = mi.global_transform * mi.mesh.get_aabb()
			entry["aabb"] = refreshed
			entry["center"] = refreshed.get_center()
			entry["radius"] = refreshed.size.length() * 0.5
			entry["aabb_ready"] = true

		var orig_tr: float = float(entry.get("orig_tr", 0.0))
		var cur_tr: float = float(entry.get("cur_tr", orig_tr))
		var is_hit: bool = false
		if allow_fade and mi.visible:
			var center: Vector3 = entry["center"] as Vector3
			# Cheap scalar XZ range reject skips >96% of distant world props immediately
			if absf(center.x - seg_mid_x) <= seg_reach and absf(center.z - seg_mid_z) <= seg_reach:
				var radius: float = float(entry["radius"])
				var to_c: Vector3 = center - seg_start
				var proj: float = to_c.dot(seg_dir)
				var usable_len: float = maxf(0.1, seg_len - 0.45)
				if proj >= -radius and proj <= usable_len + radius:
					var clamped_t: float = clampf(proj, 0.0, usable_len)
					var closest_pt: Vector3 = seg_start + seg_dir * clamped_t
					var pad_r: float = radius + 0.65
					if closest_pt.distance_squared_to(center) <= pad_r * pad_r:
						var occ_aabb: AABB = (entry["aabb"] as AABB).grow(0.52)
						if occ_aabb.has_point(seg_start):
							is_hit = true
						else:
							var seg_hit: Variant = occ_aabb.intersects_segment(seg_start, seg_end)
							is_hit = (seg_hit != null)
		entry["hit"] = is_hit

		var hit_now: bool = is_hit and allow_fade
		if hit_now:
			hit_cnt += 1

		var target_tr: float = maxf(orig_tr, R38_FINE_OCC_TARGET_TR) if hit_now else orig_tr
		var next_tr: float = cur_tr
		if force_raw:
			next_tr = target_tr
		elif absf(target_tr - cur_tr) > 0.0001:
			var rate: float = R38_FINE_OCC_FADE_IN_SPEED if target_tr > cur_tr else R38_FINE_OCC_FADE_OUT_SPEED
			next_tr = move_toward(cur_tr, target_tr, rate * step_dt)
			_fine_occ_peak_step = maxf(_fine_occ_peak_step, absf(next_tr - cur_tr))

		if absf(next_tr - cur_tr) > 0.0001 or (force_raw and (absf(mi.transparency - next_tr) > 0.0001 or (next_tr > orig_tr + 0.015 and not bool(entry.get("using_fade_mat", false))))):
			entry["cur_tr"] = next_tr
			_apply_fine_occluder_visual_tr(entry, mi, next_tr)

		if next_tr > orig_tr + 0.01:
			faded_cnt += 1
		if next_tr > max_tr:
			max_tr = next_tr
		if hit_now or absf(next_tr - orig_tr) > 0.001:
			next_active.append(entry)

	_active_faded_occluders = next_active

	if needs_prune:
		var kept: Array[Dictionary] = []
		_fine_occluder_ids.clear()
		for e: Dictionary in _fine_occluders:
			var n: MeshInstance3D = e.get("node", null) as MeshInstance3D
			if n != null and is_instance_valid(n):
				kept.append(e)
				_fine_occluder_ids[n.get_instance_id()] = true
		_fine_occluders = kept

	_fine_occ_hit_count = hit_cnt
	_fine_occ_active_faded_count = faded_cnt
	_fine_occ_max_tr = max_tr


func get_current_tilt_back_rad() -> float:
	return get_current_sprite_tilt_rad()


func get_r38_camera_occlusion_metrics() -> Dictionary:
	var ext_oh: Dictionary = ((_mode_cfg.get("overhead", {}) as Dictionary).get("exterior", {}) as Dictionary)
	var int_oh: Dictionary = ((_mode_cfg.get("overhead", {}) as Dictionary).get("interior", {}) as Dictionary)
	var leader_scale: Vector3 = aren_actor.scale if (aren_actor != null and is_instance_valid(aren_actor)) else Vector3.ONE
	var cam_interp_off: bool = (
		(_camera_pivot == null or _camera_pivot.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
		and (player_cam == null or player_cam.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
	)
	return {
		"mode": _camera_mode,
		"in_interior": _is_interior_space(),
		"combat_active": _combat_camera_active,
		"cinema_active": _cinema_cam_active,
		"effective_pitch_deg": snappedf(_effective_pitch, 0.01),
		"overhead_ext_pitch_min_deg": float(ext_oh.get("pitch_min", R38_OVERHEAD_EXT_PITCH_MIN)),
		"overhead_int_pitch_min_deg": float(int_oh.get("pitch_min", R38_OVERHEAD_INT_PITCH_MIN)),
		"combat_overhead_pitch_range_deg": [R38_COMBAT_OVERHEAD_PITCH_MIN, R38_COMBAT_OVERHEAD_PITCH_MAX],
		"sprite_tilt_back_rad": snappedf(_cur_sprite_tilt_rad, 0.0001),
		"sprite_tilt_back_deg": snappedf(rad_to_deg(_cur_sprite_tilt_rad), 0.01),
		"leader_actor_scale": leader_scale,
		"external_tilt_actors_count": _external_tilt_actors.size(),
		"fine_occluders_registered": _fine_occluders.size(),
		"fine_occluders_hit": _fine_occ_hit_count,
		"fine_occluders_active_faded": _fine_occ_active_faded_count,
		"fine_occluders_max_transparency": snappedf(_fine_occ_max_tr, 0.001),
		"fine_occluders_peak_step": snappedf(_fine_occ_peak_step, 0.001),
		"camera_physics_interp_off": cam_interp_off,
	}
