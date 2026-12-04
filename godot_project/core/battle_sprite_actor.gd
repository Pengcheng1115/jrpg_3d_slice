extends Node3D
class_name BattleSpriteActor

## Unified HD-2D 2.5D Battle & Town Sprite Actor (flattened from R25 -> R36 -> R38 -> R39 -> R40).
## - Supports 128x128 8-column combat sheets, 6-column NPC sheets, and 4x2 pigeon sheets.
## - Binds `r39_hd2d_sprite.gdshader` on `SpriteQuad`, 2 embossed thickness backing quads
##   (`ReliefBackA`, `ReliefBackB`), occluded rim `SilhouetteQuad`, and slope-aligned `ContactShadowDisc`.
## - Drives combat actions (`slash`, `heavy_slash`, `cast`, `shoot`, `taunt`, `guard`, `parry`,
##   `charge`, `dodge`, `hit_recoil`), ink-preserving hit-flash, hit-shake, overhead tilt attenuation,
##   and zero-alloc dirty-checked shader uniforms + 6 Hz distant idle LOD.

const ROW_DOWN: int = 0
const ROW_UP: int = 1
const ROW_RIGHT: int = 2
const ROW_LEFT: int = 3

const WALK_FRAMES: Array[int] = [2, 3, 4, 5]

const R36_SPRITE_SHADER_PATH: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader"
const R38_SPRITE_SHADER_PATH: String = "res://shaders/round38_polish/r38_hd2d_sprite.gdshader"
const R38_SILHOUETTE_SHADER_PATH: String = "res://shaders/round38_polish/r38_occluded_silhouette.gdshader"
const R39_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"
const R41_SPRITE_SHADER_PATH: String = "res://shaders/round41/r41_hd2d_sprite.gdshader"
const R41_CONTACT_AO_TEX_PATH: String = "res://assets/round41/textures/contact_shadow_ao.png"

const GHOST_POOL_MAX: int = 3
const GHOST_LIFETIME_SEC: float = 0.28

const R38_MAX_LEAN: float = 0.03
const R38_MIN_SQUASH: float = 0.97
const R38_MAX_SQUASH: float = 1.03

const RELIEF_BACK_SPECS: Array[Dictionary] = [
	{"name": "ReliefBackA", "offset": -0.026, "shade": 0.74},
	{"name": "ReliefBackB", "offset": -0.052, "shade": 0.58},
]

const R39_DEFAULT_NORMAL_RELIEF: float = 0.58
const R39_DEFAULT_NEAR_SOFTEN: float = 0.42

var char_key: String = "aren"
var facing_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var motion_state: String = "idle"
var vertical_vel: float = 0.0
var horizontal_speed: float = 0.0
var is_pigeon_mode: bool = false

var _cols: int = 6
var _rows: int = 4
var _cell_px: Vector2i = Vector2i(96, 96)
var _foot_anchor_y_px: float = 92.0
var _pixel_size_m: float = 0.0225
var _base_mesh_y: float = 0.99

var _sprite_mesh: MeshInstance3D = null
var _shadow_disc: MeshInstance3D = null
var _contact_decal: Decal = null
var _contact_decal_base_d: float = 0.96
var _prompt_badge: Label3D = null
var _mat: ShaderMaterial = null

var _anim_timer: float = 0.0
var _walk_cycle_phase: float = 0.0
var _walk_idx: int = 0
var _idle_idx: int = 0
var _dir_hold_timer: float = 0.0
var _cur_row: int = ROW_DOWN
var _cur_col: int = 0
var _cur_flip_h: bool = false

var _interact_highlighted: bool = false
var _badge_bob_t: float = 0.0
var _speech_bounce_t: float = 0.0
var _pigeon_flap_mode: bool = false

var _shadow_radius_cfg: float = 0.44
var _base_shadow_w: float = 1.04
var _base_shadow_d: float = 0.68

var _action_active: bool = false
var _action_type: String = "none"
var _action_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _action_duration: float = 0.42
var _action_elapsed: float = 0.0
var _action_ghosts_spawned: int = 0
var _action_want_ghosts: bool = false
var _action_ghost_color: Color = Color(0.45, 0.92, 1.0, 1.0)

var _cur_lean: float = 0.0
var _cur_squash: float = 1.0
var _visual_offset: Vector3 = Vector3.ZERO
var _action_rim_strength: float = 0.0
var _action_rim_color: Color = Color(1.0, 0.88, 0.48)

var _hit_flash_timer: float = 0.0
var _hit_flash_duration: float = 0.16
var _hit_flash_color: Color = Color(1.0, 0.96, 0.84)
var _cur_hit_flash: float = 0.0
var _ambient_lift: float = 0.085
var _outline_unify_mode: int = 2
var _foot_ao_strength: float = 0.30

var _charge_aura_active: bool = false
var _charge_aura_color: Color = Color(0.32, 0.95, 1.0)
var _charge_aura_intensity: float = 0.85
var _aura_pulse_clock: float = 0.0
var _cur_aura_strength: float = 0.0
var _cur_aura_color: Color = Color(0.32, 0.95, 1.0)

var _ghost_pool: Array[Dictionary] = []
var _ghost_cursor: int = 0
var _saved_pos_for_ghost: Vector3 = Vector3.ZERO

var _silhouette_mesh: MeshInstance3D = null
var _silhouette_mat: ShaderMaterial = null
var _silhouette_enabled: bool = true
var _silhouette_suppressed: bool = false
var _silhouette_fill_color: Color = Color(0.32, 0.84, 1.0, 0.38)
var _silhouette_rim_color: Color = Color(1.0, 0.90, 0.52, 0.88)

var _tilt_back_rad: float = 0.0
var _billboard_y_cfg: bool = true

var _hit_shake_amp: float = 0.0
var _hit_shake_duration: float = 0.16
var _hit_shake_timer: float = 0.0
var _hit_shake_clock: float = 0.0
var _cur_hit_shake_x: float = 0.0

var _relief_back_meshes: Array[MeshInstance3D] = []
var _relief_back_mats: Array[ShaderMaterial] = []
var _relief_depth_enabled: bool = true

var _cam_distance_m: float = 20.0
var _normal_relief_strength: float = R39_DEFAULT_NORMAL_RELIEF
var _near_outline_soften: float = R39_DEFAULT_NEAR_SOFTEN

var _ground_shadow_y_offset: float = 0.032
var _ground_shadow_normal: Vector3 = Vector3.UP
var _last_hop_offset_y: float = 0.0

var _r40_is_hero: bool = false
var _r40_idle_accum: float = 0.0
var _r40_shadow_inited: bool = false

var _r40_sync_inited: bool = false
var _r40_sync_row: int = -1
var _r40_sync_col: int = -1
var _r40_sync_flip: bool = false
var _r40_sync_cols: int = -1
var _r40_sync_tilt_q: int = -999999
var _r40_sync_shake_q: int = -999999
var _r40_sync_lean_q: int = -999999
var _r40_sync_squash_q: int = -999999
var _r40_sync_dist_q: int = -999999
var _r40_sync_flash_q: int = -999999
var _r40_sync_aura_q: int = -999999
var _r40_sync_relief: bool = true
var _r40_sync_sil_vis: int = -1
var _r40_sync_outline_mode: int = -1

static var _shared_shadow_tex: Texture2D = null
static var _shared_shadow_mat: StandardMaterial3D = null
static var _r36_battle_shader: Shader = null
static var _r36_shadow_tex: Texture2D = null
static var _r36_shadow_mat: StandardMaterial3D = null
static var _r38_sprite_shader: Shader = null
static var _r38_silhouette_shader: Shader = null
static var _r39_sprite_shader: Shader = null
static var _r41_sprite_shader: Shader = null
static var _r41_contact_ao_tex: Texture2D = null
static var _r39_shadow_tex: Texture2D = null
static var _r39_shadow_mat: StandardMaterial3D = null


static func _get_r36_sprite_shader() -> Shader:
	if _r36_battle_shader == null and ResourceLoader.exists(R36_SPRITE_SHADER_PATH):
		var loaded: Resource = ResourceLoader.load(R36_SPRITE_SHADER_PATH)
		if loaded is Shader:
			_r36_battle_shader = loaded as Shader
	return _r36_battle_shader


static func _get_r38_sprite_shader() -> Shader:
	if _r38_sprite_shader == null and ResourceLoader.exists(R38_SPRITE_SHADER_PATH):
		var loaded: Resource = ResourceLoader.load(R38_SPRITE_SHADER_PATH)
		if loaded is Shader:
			_r38_sprite_shader = loaded as Shader
	return _r38_sprite_shader


static func _get_r38_silhouette_shader() -> Shader:
	if _r38_silhouette_shader == null and ResourceLoader.exists(R38_SILHOUETTE_SHADER_PATH):
		var loaded: Resource = ResourceLoader.load(R38_SILHOUETTE_SHADER_PATH)
		if loaded is Shader:
			_r38_silhouette_shader = loaded as Shader
	return _r38_silhouette_shader


static func _get_r41_sprite_shader() -> Shader:
	if _r41_sprite_shader == null and ResourceLoader.exists(R41_SPRITE_SHADER_PATH):
		var loaded: Resource = ResourceLoader.load(R41_SPRITE_SHADER_PATH)
		if loaded is Shader:
			_r41_sprite_shader = loaded as Shader
	return _r41_sprite_shader


static func _get_r39_sprite_shader() -> Shader:
	var sh_r41: Shader = _get_r41_sprite_shader()
	if sh_r41 != null:
		return sh_r41
	if _r39_sprite_shader == null and ResourceLoader.exists(R39_SPRITE_SHADER_PATH):
		var loaded: Resource = ResourceLoader.load(R39_SPRITE_SHADER_PATH)
		if loaded is Shader:
			_r39_sprite_shader = loaded as Shader
	return _r39_sprite_shader


static func _get_r41_contact_ao_tex() -> Texture2D:
	if _r41_contact_ao_tex != null:
		return _r41_contact_ao_tex
	var abs_p: String = ProjectSettings.globalize_path(R41_CONTACT_AO_TEX_PATH)
	if FileAccess.file_exists(abs_p):
		var file_img: Image = Image.load_from_file(abs_p)
		if file_img != null and not file_img.is_empty():
			if file_img.is_compressed():
				file_img.decompress()
			if file_img.has_mipmaps():
				file_img.clear_mipmaps()
			if file_img.get_format() != Image.FORMAT_RGBA8:
				file_img.convert(Image.FORMAT_RGBA8)
			_r41_contact_ao_tex = ImageTexture.create_from_image(file_img)
			return _r41_contact_ao_tex
	if ResourceLoader.exists(R41_CONTACT_AO_TEX_PATH):
		var loaded: Resource = ResourceLoader.load(R41_CONTACT_AO_TEX_PATH)
		if loaded is Texture2D:
			_r41_contact_ao_tex = loaded as Texture2D
			return _r41_contact_ao_tex
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r2: float = dx * dx + dy * dy
			var r: float = sqrt(r2)
			var core: float = clampf(1.0 - smoothstep(0.06, 0.94, r), 0.0, 1.0)
			var soft: float = pow(core, 1.45) * 0.82 + exp(-r2 * 5.2) * 0.18
			img.set_pixel(x, y, Color(0.039, 0.055, 0.094, clampf(soft * 0.86, 0.0, 0.86)))
	_r41_contact_ao_tex = ImageTexture.create_from_image(img)
	return _r41_contact_ao_tex


static func _ensure_shared_shadow_resources() -> void:
	if _shared_shadow_mat != null:
		return
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.18, 0.96, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.12, 0.07, 0.04, a * 0.48))
	_shared_shadow_tex = ImageTexture.create_from_image(img)
	_shared_shadow_mat = StandardMaterial3D.new()
	_shared_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shared_shadow_mat.albedo_texture = _shared_shadow_tex
	_shared_shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_shared_shadow_mat.no_depth_test = false


static func _ensure_r36_shadow_resources() -> void:
	if _r36_shadow_mat != null:
		return
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var core: float = clampf(1.0 - smoothstep(0.08, 0.88, r), 0.0, 1.0)
			var soft: float = pow(core, 1.30)
			img.set_pixel(x, y, Color(0.075, 0.045, 0.028, soft * 0.68))
	_r36_shadow_tex = ImageTexture.create_from_image(img)
	_r36_shadow_mat = StandardMaterial3D.new()
	_r36_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_r36_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_r36_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_r36_shadow_mat.albedo_texture = _r36_shadow_tex
	_r36_shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_r36_shadow_mat.no_depth_test = false
	_r36_shadow_mat.render_priority = 1


static func _ensure_r39_shadow_resources() -> void:
	if _r39_shadow_mat != null:
		return
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var core: float = clampf(1.0 - smoothstep(0.18, 0.96, r), 0.0, 1.0)
			var soft: float = pow(core, 1.35)
			img.set_pixel(x, y, Color(0.05, 0.07, 0.14, clampf(soft * 0.82, 0.0, 0.82)))
	_r39_shadow_tex = ImageTexture.create_from_image(img)
	_r39_shadow_mat = StandardMaterial3D.new()
	_r39_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_r39_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_r39_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_r39_shadow_mat.albedo_texture = _r39_shadow_tex
	_r39_shadow_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.84)
	_r39_shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_r39_shadow_mat.no_depth_test = false
	_r39_shadow_mat.render_priority = 2


func _compute_contact_shadow_dims() -> Dictionary:
	var sr: float = clampf(_shadow_radius_cfg, 0.14, 2.0)
	var disc_w: float
	var disc_d: float
	if is_pigeon_mode or sr < 0.35:
		disc_w = clampf(sr * 3.30, 0.56, 0.78)
		disc_d = clampf(sr * 2.48, 0.44, 0.62)
	elif sr >= 1.2:
		var boss_sc: float = clampf(sr / 1.80, 0.82, 1.15)
		disc_w = 3.80 * boss_sc
		disc_d = 2.80 * boss_sc
	elif _r40_is_hero:
		var hero_sc: float = clampf(sr / 0.46, 0.90, 1.25)
		disc_w = 1.32 * hero_sc
		disc_d = 0.96 * hero_sc
	else:
		var npc_sc: float = clampf(sr / 0.44, 0.85, 2.20)
		disc_w = 1.20 * npc_sc
		disc_d = 0.88 * npc_sc
	var sun_sc: float = clampf(sr, 0.35, 1.8)
	return {
		"disc_w": disc_w,
		"disc_d": disc_d,
		"decal_d": clampf(sr * (3.1 if is_pigeon_mode else 2.6), 0.64, 4.6),
		"sun_off_x": 0.14 * sun_sc,
		"sun_off_z": -0.16 * sun_sc,
	}


func invalidate_r40_sync() -> void:
	_r40_sync_inited = false


func setup_character(
	key: String,
	tex: Texture2D,
	base_mat: ShaderMaterial,
	opts: Dictionary = {}
) -> void:
	var clean_k: String = key.strip_edges().to_lower()
	if opts.has("r40_is_hero"):
		_r40_is_hero = bool(opts.get("r40_is_hero", false))
	elif bool(opts.get("r40_force_npc", false)):
		_r40_is_hero = false
	else:
		_r40_is_hero = clean_k in ["aren", "baron", "lina", "mia"]
	_r40_idle_accum = 0.0
	_r40_shadow_inited = false
	_r40_sync_inited = false

	var preserved_emissive: float = 0.0
	var preserved_tint: Color = Color.WHITE
	if base_mat != null:
		var ev: Variant = base_mat.get_shader_parameter("emissive_strength")
		if ev is float or ev is int:
			preserved_emissive = float(ev)
		var tv: Variant = base_mat.get_shader_parameter("tint")
		if tv is Color:
			preserved_tint = tv as Color

	_relief_back_meshes.clear()
	_relief_back_mats.clear()
	_ground_shadow_y_offset = 0.032
	_ground_shadow_normal = Vector3.UP
	_last_hop_offset_y = 0.0

	var opts2: Dictionary = opts.duplicate(true)
	var rows: int = maxi(1, int(opts2.get("rows", 4)))
	_billboard_y_cfg = bool(opts2.get("billboard_y", true))

	if not opts2.has("cell_px") and tex != null and tex.get_height() >= rows * 48:
		var cell_h: int = maxi(48, int(round(float(tex.get_height()) / float(rows))))
		opts2["cell_px"] = Vector2i(cell_h, cell_h)
		if not opts2.has("foot_anchor_y_px"):
			opts2["foot_anchor_y_px"] = float(cell_h - 4)
		if not opts2.has("cols") and tex.get_width() >= cell_h:
			opts2["cols"] = maxi(1, int(round(float(tex.get_width()) / float(cell_h))))

	var cell_px_v: Vector2i = opts2.get("cell_px", Vector2i(96, 96)) as Vector2i
	var resolved_cols: int = int(opts2.get("cols", 6))
	if tex != null and tex.get_width() >= 700:
		resolved_cols = maxi(8, int(round(float(tex.get_width()) / float(maxi(1, cell_px_v.x)))))
	opts2["cols"] = resolved_cols

	var sh_r39: Shader = _get_r39_sprite_shader()
	var sh_r38: Shader = _get_r38_sprite_shader()
	var sh_r36: Shader = _get_r36_sprite_shader()
	var mat_in: ShaderMaterial = base_mat
	if mat_in == null:
		mat_in = ShaderMaterial.new()
		if sh_r39 != null:
			mat_in.shader = sh_r39
		elif sh_r38 != null:
			mat_in.shader = sh_r38
		elif sh_r36 != null:
			mat_in.shader = sh_r36

	_silhouette_mesh = null
	_silhouette_mat = null
	_hit_shake_amp = 0.0
	_hit_shake_timer = 0.0
	_hit_shake_clock = 0.0
	_cur_hit_shake_x = 0.0

	_shadow_radius_cfg = clampf(float(opts2.get("shadow_radius", 0.44)), 0.14, 2.0)
	var sdims: Dictionary = _compute_contact_shadow_dims()
	_base_shadow_w = float(sdims["disc_w"])
	_base_shadow_d = float(sdims["disc_d"])
	_contact_decal_base_d = float(sdims["decal_d"])

	_ghost_pool.clear()
	_action_active = false
	_action_type = "none"
	_cur_lean = 0.0
	_cur_squash = 1.0
	_visual_offset = Vector3.ZERO
	_hit_flash_timer = 0.0
	_cur_hit_flash = 0.0
	_charge_aura_active = false
	_action_rim_strength = 0.0

	char_key = key
	is_pigeon_mode = false
	_cols = int(opts2.get("cols", 6))
	_rows = int(opts2.get("rows", 4))
	_cell_px = opts2.get("cell_px", Vector2i(96, 96)) as Vector2i
	_foot_anchor_y_px = float(opts2.get("foot_anchor_y_px", 92.0))
	_pixel_size_m = float(opts2.get("world_pixel_size_m", 0.0225))
	var shadow_radius: float = float(opts2.get("shadow_radius", 0.42))
	var seed_phase: float = float(abs(key.hash()) % 1000) / 1000.0
	_anim_timer = seed_phase * 0.55
	_idle_idx = int(seed_phase * 2.0) % 2
	_rebuild_visuals(tex, mat_in, shadow_radius, opts2)

	# Disable self-shadowing on SpriteQuad so directional light never casts a horizontal shadow stripe across faces.
	if _sprite_mesh != null and is_instance_valid(_sprite_mesh):
		_sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sprite_mesh.layers = 2

	var target_sh: Shader = sh_r39 if sh_r39 != null else (sh_r38 if sh_r38 != null else sh_r36)
	var clean_k_lift: String = key.strip_edges().to_lower()
	var is_monster_key: bool = clean_k_lift.begins_with("mon_")
	var default_lift: float = 0.045 if is_monster_key else (0.105 if clean_k_lift in ["kai", "vera", "lorne", "inspector"] else 0.085)
	_ambient_lift = clampf(float(opts2.get("ambient_lift", default_lift)), 0.0, 0.4)
	if _mat != null and target_sh != null:
		if _mat.shader != target_sh:
			_mat.shader = target_sh
		if tex != null:
			_mat.set_shader_parameter("sprite_tex", tex)
		_mat.set_shader_parameter("hframes", _cols)
		_mat.set_shader_parameter("vframes", _rows)
		_mat.set_shader_parameter("frame_col", _cur_col)
		_mat.set_shader_parameter("frame_row", _cur_row)
		_mat.set_shader_parameter("flip_h", false)
		_mat.set_shader_parameter("billboard_y", _billboard_y_cfg)
		_mat.set_shader_parameter("alpha_scissor", 0.5)
		_mat.set_shader_parameter("emissive_strength", preserved_emissive)
		_mat.set_shader_parameter("backlight_wrap", 0.10)
		_mat.set_shader_parameter("rim_strength", 0.10)
		_mat.set_shader_parameter("ambient_lift", _ambient_lift)
		_mat.set_shader_parameter("tint", preserved_tint)
		_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
		_mat.set_shader_parameter("hit_shake_x", _cur_hit_shake_x)
		_mat.set_shader_parameter("hit_flash", 0.0)
		_mat.set_shader_parameter("hit_flash_amount", 0.0)
		_mat.set_shader_parameter("hit_flash_color", _hit_flash_color)
		_mat.set_shader_parameter("foot_ao_strength", _foot_ao_strength)
		_mat.set_shader_parameter("outline_unify_mode", _outline_unify_mode)
		_mat.set_shader_parameter("normal_relief_strength", _normal_relief_strength)
		_mat.set_shader_parameter("cam_distance_m", _cam_distance_m)
		_mat.set_shader_parameter("near_outline_soften", _near_outline_soften)
		_mat.set_shader_parameter("layer_depth_offset", 0.0)
		_mat.set_shader_parameter("relief_shade_mult", 1.0)

	_rebuild_silhouette_quad(tex)
	_rebuild_relief_back_quads(tex, preserved_emissive, preserved_tint)
	apply_r39_contact_shadow()
	_sync_r36_shader_uniforms()


func setup_pigeon(
	key: String,
	tex: Texture2D,
	base_mat: ShaderMaterial,
	opts: Dictionary = {}
) -> void:
	char_key = key
	is_pigeon_mode = true
	_cols = int(opts.get("cols", 4))
	_rows = int(opts.get("rows", 2))
	_cell_px = opts.get("cell_px", Vector2i(48, 48)) as Vector2i
	_foot_anchor_y_px = float(opts.get("foot_anchor_y_px", 45.0))
	_pixel_size_m = float(opts.get("world_pixel_size_m", 0.0115))
	var shadow_radius := float(opts.get("shadow_radius", 0.19))
	_anim_timer = (float(abs(key.hash()) % 1000) / 1000.0) * 0.4
	_rebuild_visuals(tex, base_mat, shadow_radius, opts)


func _rebuild_visuals(
	tex: Texture2D,
	base_mat: ShaderMaterial,
	shadow_radius: float,
	opts: Dictionary
) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	var quad_w := float(_cell_px.x) * _pixel_size_m
	var quad_h := float(_cell_px.y) * _pixel_size_m
	if tex != null and bool(opts.get("auto_ground_foot", true)):
		var img := tex.get_image()
		if img != null and not img.is_empty():
			var cw := mini(_cell_px.x, img.get_width())
			var ch := mini(_cell_px.y, img.get_height())
			var found_y := -1
			for py in range(ch - 1, -1, -1):
				for px in range(cw):
					if img.get_pixel(px, py).a > 0.5:
						found_y = py + 1
						break
				if found_y >= 0:
					break
			if found_y >= 16:
				_foot_anchor_y_px = float(found_y)
	var foot_margin_px := maxf(0.0, float(_cell_px.y) - _foot_anchor_y_px)
	_base_mesh_y = quad_h * 0.5 - foot_margin_px * _pixel_size_m

	_mat = base_mat.duplicate() as ShaderMaterial
	if tex != null:
		_mat.set_shader_parameter("sprite_tex", tex)
	_mat.set_shader_parameter("hframes", _cols)
	_mat.set_shader_parameter("vframes", _rows)
	_mat.set_shader_parameter("frame_col", 0)
	_mat.set_shader_parameter("frame_row", 0)
	_mat.set_shader_parameter("flip_h", false)
	_mat.set_shader_parameter("billboard_y", bool(opts.get("billboard_y", true)))
	_mat.set_shader_parameter("outline_unify_mode", _outline_unify_mode)
	_mat.set_shader_parameter("foot_ao_strength", _foot_ao_strength)

	var qm := QuadMesh.new()
	qm.size = Vector2(quad_w, quad_h)

	_shadow_radius_cfg = clampf(shadow_radius, 0.14, 2.0)
	var sdims: Dictionary = _compute_contact_shadow_dims()
	_base_shadow_w = float(sdims["disc_w"])
	_base_shadow_d = float(sdims["disc_d"])
	_contact_decal_base_d = float(sdims["decal_d"])

	_sprite_mesh = MeshInstance3D.new()
	_sprite_mesh.name = "SpriteQuad"
	_sprite_mesh.mesh = qm
	_sprite_mesh.material_override = _mat
	_sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sprite_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_sprite_mesh.layers = 2
	_sprite_mesh.position = Vector3(0.0, _base_mesh_y, 0.0)
	add_child(_sprite_mesh)

	_ensure_r39_shadow_resources()
	var pm := PlaneMesh.new()
	pm.size = Vector2(_base_shadow_w, _base_shadow_d)
	_shadow_disc = MeshInstance3D.new()
	_shadow_disc.name = "ContactShadowDisc"
	_shadow_disc.mesh = pm
	_shadow_disc.material_override = _r39_shadow_mat
	_shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_disc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_shadow_disc.layers = 2
	_shadow_disc.visible = true
	_shadow_disc.position = Vector3(float(sdims["sun_off_x"]), 0.032, float(sdims["sun_off_z"]))
	add_child(_shadow_disc)

	_contact_decal = Decal.new()
	_contact_decal.name = "ContactShadowDecal"
	_contact_decal.texture_albedo = _get_r41_contact_ao_tex()
	_contact_decal.modulate = Color(1.0, 1.0, 1.0, 0.95)
	_contact_decal.albedo_mix = 0.95
	_contact_decal.size = Vector3(_contact_decal_base_d, 1.45, _contact_decal_base_d)
	_contact_decal.lower_fade = 0.45
	_contact_decal.upper_fade = 0.35
	_contact_decal.distance_fade_enabled = true
	_contact_decal.distance_fade_begin = 42.0
	_contact_decal.distance_fade_length = 14.0
	_contact_decal.cull_mask = 1
	_contact_decal.position = Vector3(float(sdims["sun_off_x"]) * 0.6, 0.12, float(sdims["sun_off_z"]) * 0.6)
	add_child(_contact_decal)
	_ground_shadow_y_offset = 0.032
	if is_pigeon_mode:
		_apply_ground_shadow_transform()

	if not is_pigeon_mode and bool(opts.get("enable_prompt_badge", true)):
		_prompt_badge = Label3D.new()
		_prompt_badge.name = "PromptBadge"
		_prompt_badge.text = "[E]"
		_prompt_badge.font_size = 24
		_prompt_badge.pixel_size = 0.0105
		_prompt_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_prompt_badge.modulate = Color("#FFE69A")
		_prompt_badge.outline_modulate = Color("#24150B")
		_prompt_badge.outline_size = 8
		_prompt_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prompt_badge.position = Vector3(0.0, quad_h * 0.88 + 0.16, 0.0)
		_prompt_badge.visible = false
		add_child(_prompt_badge)


func _rebuild_silhouette_quad(tex: Texture2D) -> void:
	if _sprite_mesh == null or not is_instance_valid(_sprite_mesh):
		return
	var sil_sh: Shader = _get_r38_silhouette_shader()
	_silhouette_mat = ShaderMaterial.new()
	if sil_sh != null:
		_silhouette_mat.shader = sil_sh
	_silhouette_mat.render_priority = 4
	if tex != null:
		_silhouette_mat.set_shader_parameter("sprite_tex", tex)
	elif _mat != null:
		var st_v: Variant = _mat.get_shader_parameter("sprite_tex")
		if st_v is Texture2D:
			_silhouette_mat.set_shader_parameter("sprite_tex", st_v as Texture2D)
	_silhouette_mat.set_shader_parameter("hframes", _cols)
	_silhouette_mat.set_shader_parameter("vframes", _rows)
	_silhouette_mat.set_shader_parameter("frame_col", _cur_col)
	_silhouette_mat.set_shader_parameter("frame_row", _cur_row)
	_silhouette_mat.set_shader_parameter("flip_h", false)
	_silhouette_mat.set_shader_parameter("billboard_y", _billboard_y_cfg)
	_silhouette_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
	_silhouette_mat.set_shader_parameter("hit_shake_x", _cur_hit_shake_x)
	_silhouette_mat.set_shader_parameter("action_lean", clampf(_cur_lean, -R38_MAX_LEAN, R38_MAX_LEAN))
	_silhouette_mat.set_shader_parameter("action_squash", clampf(_cur_squash, R38_MIN_SQUASH, R38_MAX_SQUASH))
	_silhouette_mat.set_shader_parameter("alpha_scissor", 0.5)
	_silhouette_mat.set_shader_parameter("fill_color", _silhouette_fill_color)
	_silhouette_mat.set_shader_parameter("rim_color", _silhouette_rim_color)
	_silhouette_mat.set_shader_parameter("depth_bias_m", 1.25)

	_silhouette_mesh = MeshInstance3D.new()
	_silhouette_mesh.name = "SilhouetteQuad"
	_silhouette_mesh.mesh = _sprite_mesh.mesh
	_silhouette_mesh.material_override = _silhouette_mat
	_silhouette_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_silhouette_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_silhouette_mesh.layers = 2
	_silhouette_mesh.position = _sprite_mesh.position
	_silhouette_mesh.visible = _silhouette_enabled and not _silhouette_suppressed and (sil_sh != null)
	add_child(_silhouette_mesh)


func _rebuild_relief_back_quads(tex: Texture2D, emissive_val: float, tint_val: Color) -> void:
	if _sprite_mesh == null or not is_instance_valid(_sprite_mesh):
		return
	var sh_r39: Shader = _get_r39_sprite_shader()
	var resolved_tex: Texture2D = tex
	if resolved_tex == null and _mat != null:
		var st_v: Variant = _mat.get_shader_parameter("sprite_tex")
		if st_v is Texture2D:
			resolved_tex = st_v as Texture2D

	for spec: Dictionary in RELIEF_BACK_SPECS:
		var bmat: ShaderMaterial = ShaderMaterial.new()
		if sh_r39 != null:
			bmat.shader = sh_r39
		if resolved_tex != null:
			bmat.set_shader_parameter("sprite_tex", resolved_tex)
		bmat.set_shader_parameter("hframes", _cols)
		bmat.set_shader_parameter("vframes", _rows)
		bmat.set_shader_parameter("frame_col", _cur_col)
		bmat.set_shader_parameter("frame_row", _cur_row)
		bmat.set_shader_parameter("flip_h", false)
		bmat.set_shader_parameter("billboard_y", _billboard_y_cfg)
		bmat.set_shader_parameter("alpha_scissor", 0.5)
		bmat.set_shader_parameter("emissive_strength", emissive_val)
		bmat.set_shader_parameter("backlight_wrap", 0.08)
		bmat.set_shader_parameter("rim_strength", 0.0)
		bmat.set_shader_parameter("ambient_lift", 0.0)
		bmat.set_shader_parameter("tint", tint_val)
		bmat.set_shader_parameter("normal_relief_strength", 0.0)
		bmat.set_shader_parameter("cam_distance_m", _cam_distance_m)
		bmat.set_shader_parameter("near_outline_soften", 0.0)
		bmat.set_shader_parameter("foot_ao_strength", 0.0)
		bmat.set_shader_parameter("outline_unify_mode", _outline_unify_mode)
		bmat.set_shader_parameter("layer_depth_offset", float(spec["offset"]))
		bmat.set_shader_parameter("relief_shade_mult", float(spec["shade"]))

		var bmesh: MeshInstance3D = MeshInstance3D.new()
		bmesh.name = str(spec["name"])
		bmesh.mesh = _sprite_mesh.mesh
		bmesh.material_override = bmat
		bmesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bmesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		bmesh.layers = 2
		bmesh.position = _sprite_mesh.position
		bmesh.transparency = _sprite_mesh.transparency
		bmesh.visible = _relief_depth_enabled and (sh_r39 != null) and _sprite_mesh.visible

		add_child(bmesh)
		_relief_back_meshes.append(bmesh)
		_relief_back_mats.append(bmat)


func apply_r36_contact_shadow() -> void:
	apply_r39_contact_shadow()


func apply_r39_contact_shadow() -> void:
	var sdims: Dictionary = _compute_contact_shadow_dims()
	_base_shadow_w = float(sdims["disc_w"])
	_base_shadow_d = float(sdims["disc_d"])
	_contact_decal_base_d = float(sdims["decal_d"])
	if _contact_decal != null and is_instance_valid(_contact_decal):
		_contact_decal.texture_albedo = _get_r41_contact_ao_tex()
		_contact_decal.modulate = Color(1.0, 1.0, 1.0, 0.95)
		_contact_decal.albedo_mix = 0.95
		_contact_decal.distance_fade_enabled = true
		_contact_decal.distance_fade_begin = 42.0
		_contact_decal.distance_fade_length = 14.0
		_contact_decal.cull_mask = 1
		_contact_decal.size = Vector3(_contact_decal_base_d, 1.45, _contact_decal_base_d)
	if _shadow_disc == null or not is_instance_valid(_shadow_disc):
		return
	_ensure_r39_shadow_resources()
	if _shadow_disc.mesh is PlaneMesh:
		var pm: PlaneMesh = _shadow_disc.mesh as PlaneMesh
		if absf(pm.size.x - _base_shadow_w) > 0.01 or absf(pm.size.y - _base_shadow_d) > 0.01:
			var new_pm: PlaneMesh = PlaneMesh.new()
			new_pm.size = Vector2(_base_shadow_w, _base_shadow_d)
			_shadow_disc.mesh = new_pm
	if _shadow_disc.material_override != _r39_shadow_mat:
		_shadow_disc.material_override = _r39_shadow_mat
	_shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_disc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_shadow_disc.layers = 2
	_shadow_disc.visible = _sprite_mesh == null or (_sprite_mesh.visible and _sprite_mesh.transparency < 0.95)
	_r40_shadow_inited = false
	_apply_ground_shadow_transform()


func set_facing_dir(dir: Vector3) -> void:
	var h := Vector3(dir.x, 0.0, dir.z)
	if h.length_squared() > 0.0001:
		facing_dir = h.normalized()


func set_facing_yaw_deg(yaw_deg: float) -> void:
	var r := deg_to_rad(yaw_deg)
	facing_dir = Vector3(sin(r), 0.0, cos(r)).normalized()


func set_motion_state(state_name: String, vel: Vector3 = Vector3.ZERO) -> void:
	var clean := state_name.strip_edges().to_lower()
	if clean == "run":
		clean = "sprint"
	var was_moving := (motion_state == "walk" or motion_state == "sprint")
	var now_moving := (clean == "walk" or clean == "sprint")
	if clean != motion_state:
		motion_state = clean
		if now_moving and not was_moving:
			_walk_cycle_phase = 0.0
			_walk_idx = 0
		elif not now_moving and was_moving:
			_anim_timer = 0.0
	vertical_vel = vel.y
	horizontal_speed = Vector2(vel.x, vel.z).length()


func set_pigeon_flapping(flap: bool) -> void:
	_pigeon_flap_mode = flap


func set_interact_highlight(active: bool) -> void:
	_interact_highlighted = active
	if _prompt_badge != null:
		_prompt_badge.visible = active


func trigger_speech_bounce() -> void:
	_speech_bounce_t = 0.28


func set_camera_distance_m(dist_m: float) -> void:
	var clamped: float = clampf(dist_m, 1.0, 80.0)
	if _r40_sync_inited and absf(clamped - _cam_distance_m) < 0.05:
		return
	_cam_distance_m = clamped
	if _mat != null:
		_mat.set_shader_parameter("cam_distance_m", _cam_distance_m)
	if _relief_depth_enabled:
		for bmat: ShaderMaterial in _relief_back_mats:
			if bmat != null:
				bmat.set_shader_parameter("cam_distance_m", _cam_distance_m)
	_r40_sync_dist_q = roundi(_cam_distance_m * 10.0)


func set_tilt_back_rad(rad: float) -> void:
	var clamped: float = clampf(rad, 0.0, 0.45)
	if _r40_sync_inited and absf(clamped - _tilt_back_rad) < 0.0005:
		return
	_tilt_back_rad = clamped
	if _mat != null:
		_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
	if _silhouette_enabled and _silhouette_mat != null and _silhouette_mesh != null and is_instance_valid(_silhouette_mesh) and _silhouette_mesh.visible:
		_silhouette_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
	if _relief_depth_enabled:
		for bmat: ShaderMaterial in _relief_back_mats:
			if bmat != null:
				bmat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
	_r40_sync_tilt_q = roundi(_tilt_back_rad * 1000.0)


func get_tilt_back_rad() -> float:
	return _tilt_back_rad


func trigger_hit_shake(amplitude_m: float = 0.11, duration: float = 0.16) -> void:
	_hit_shake_amp = clampf(amplitude_m, 0.0, 0.35)
	_hit_shake_duration = maxf(0.04, duration)
	_hit_shake_timer = _hit_shake_duration
	_hit_shake_clock = 0.025
	_cur_hit_shake_x = sin(_hit_shake_clock * 58.0) * _hit_shake_amp
	_sync_r36_shader_uniforms()


func set_silhouette_config(enabled: bool, fill_col: Color, rim_col: Color) -> void:
	if (
		_r40_sync_inited
		and enabled == _silhouette_enabled
		and fill_col == _silhouette_fill_color
		and rim_col == _silhouette_rim_color
	):
		return
	_r40_sync_inited = false
	_silhouette_enabled = enabled
	_silhouette_fill_color = fill_col
	_silhouette_rim_color = rim_col
	if _silhouette_mat != null:
		_silhouette_mat.set_shader_parameter("fill_color", _silhouette_fill_color)
		_silhouette_mat.set_shader_parameter("rim_color", _silhouette_rim_color)
	if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh):
		var alpha_ok: bool = (_sprite_mesh == null) or (_sprite_mesh.visible and _sprite_mesh.transparency < 0.95)
		_silhouette_mesh.visible = _silhouette_enabled and not _silhouette_suppressed and alpha_ok and (_silhouette_mat != null and _silhouette_mat.shader != null)


func set_silhouette_suppressed(suppressed: bool) -> void:
	if suppressed and _silhouette_mesh != null and is_instance_valid(_silhouette_mesh) and _silhouette_mesh.visible:
		_silhouette_mesh.visible = false
	if _silhouette_suppressed == suppressed and _r40_sync_inited:
		return
	_silhouette_suppressed = suppressed
	_r40_sync_inited = false
	if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh):
		if suppressed:
			_silhouette_mesh.visible = false
		else:
			var alpha_ok: bool = (_sprite_mesh == null) or (_sprite_mesh.visible and _sprite_mesh.transparency < 0.95)
			_silhouette_mesh.visible = _silhouette_enabled and alpha_ok and (_silhouette_mat != null and _silhouette_mat.shader != null)


func set_relief_depth_enabled(enabled: bool) -> void:
	if _r40_sync_inited and enabled == _relief_depth_enabled:
		return
	_r40_sync_inited = false
	_relief_depth_enabled = enabled
	_refresh_relief_visibility()


func is_relief_depth_enabled() -> bool:
	return _relief_depth_enabled


func _refresh_relief_visibility() -> void:
	var sprite_ok: bool = (
		_sprite_mesh != null
		and is_instance_valid(_sprite_mesh)
		and _sprite_mesh.visible
		and _sprite_mesh.transparency < 0.95
	)
	for i: int in range(_relief_back_meshes.size()):
		var bm: MeshInstance3D = _relief_back_meshes[i]
		if bm != null and is_instance_valid(bm):
			var bmat: ShaderMaterial = _relief_back_mats[i] if i < _relief_back_mats.size() else null
			var show_b: bool = _relief_depth_enabled and sprite_ok and (bmat != null and bmat.shader != null)
			if bm.visible != show_b:
				bm.visible = show_b


func play_combat_action(action_type: String, toward_dir: Vector3 = Vector3.ZERO, duration: float = 0.42) -> void:
	var act: String = action_type.strip_edges().to_lower()
	var dir_xz: Vector3 = Vector3(toward_dir.x, 0.0, toward_dir.z)
	if dir_xz.length_squared() > 0.0001:
		dir_xz = dir_xz.normalized()
		if act != "hit_recoil":
			set_facing_dir(dir_xz)
	else:
		dir_xz = Vector3(facing_dir.x, 0.0, facing_dir.z)
		if dir_xz.length_squared() < 0.0001:
			dir_xz = Vector3(0.0, 0.0, 1.0)
		else:
			dir_xz = dir_xz.normalized()

	_action_active = true
	_action_type = act
	_action_dir = dir_xz
	_action_duration = maxf(0.12, duration)
	_action_elapsed = 0.0
	_action_ghosts_spawned = 0
	_action_want_ghosts = false
	for g: Dictionary in _ghost_pool:
		if bool(g.get("active", false)):
			g["active"] = false
			var gm: MeshInstance3D = g.get("mesh", null) as MeshInstance3D
			if gm != null and is_instance_valid(gm):
				gm.visible = false

	_update_camera_relative_row(0.016)
	_evaluate_action_pose(0.0)
	_apply_action_visuals(0.0)
	if act == "hit_recoil":
		trigger_hit_shake(0.11, 0.16)


func play_attack(dir_world: Vector3 = Vector3.ZERO, duration: float = 0.75, act_kind: String = "shoot") -> void:
	play_combat_action(act_kind, dir_world, duration)


func trigger_hit_flash(col: Color = Color(1.0, 0.96, 0.84), duration: float = 0.16) -> void:
	_hit_flash_color = col
	_hit_flash_duration = maxf(0.05, duration)
	_hit_flash_timer = _hit_flash_duration
	_cur_hit_flash = 0.44
	_r40_sync_inited = false
	_sync_r36_shader_uniforms()


func set_ambient_lift(lift: float) -> void:
	_ambient_lift = clampf(lift, 0.0, 0.4)
	if _mat != null:
		_mat.set_shader_parameter("ambient_lift", _ambient_lift)


func set_outline_unify_mode(mode: int) -> void:
	var clamped: int = clampi(mode, 0, 2)
	if _r40_sync_inited and clamped == _outline_unify_mode:
		return
	_outline_unify_mode = clamped
	_r40_sync_inited = false
	_sync_r36_shader_uniforms()


func set_charge_aura(active: bool, col: Color = Color(0.32, 0.95, 1.0), intensity: float = 0.85) -> void:
	_charge_aura_active = active
	_charge_aura_color = col
	_charge_aura_intensity = clampf(intensity, 0.0, 2.5)
	if not active:
		_aura_pulse_clock = 0.0
	_refresh_combined_aura()
	_sync_r36_shader_uniforms()


func get_combat_action_state() -> Dictionary:
	var active_ghosts: int = 0
	for g: Dictionary in _ghost_pool:
		if bool(g.get("active", false)):
			active_ghosts += 1
	return {
		"char_key": char_key,
		"cols": _cols,
		"rows": _rows,
		"action_type": _action_type if _action_active else "none",
		"action_active": _action_active,
		"action_progress": clampf(_action_elapsed / maxf(0.001, _action_duration), 0.0, 1.0) if _action_active else 0.0,
		"frame_col": _cur_col,
		"frame_row": _cur_row,
		"action_lean": _cur_lean,
		"action_squash": _cur_squash,
		"visual_offset": _visual_offset,
		"hit_flash": _cur_hit_flash,
		"charge_aura_active": _charge_aura_active,
		"aura_rim_strength": _cur_aura_strength,
		"active_ghosts": active_ghosts,
	}


func set_alpha_fade(alpha: float) -> void:
	_r40_sync_inited = false
	var a: float = clampf(alpha, 0.0, 1.0)
	if _sprite_mesh != null:
		_sprite_mesh.transparency = 1.0 - a
	if _shadow_disc != null:
		_shadow_disc.transparency = 1.0 - a
		_shadow_disc.visible = a > 0.02
	if _contact_decal != null and is_instance_valid(_contact_decal):
		_contact_decal.modulate = Color(1.0, 1.0, 1.0, 0.95 * a)
		_contact_decal.albedo_mix = 0.95 * a
		_contact_decal.visible = a > 0.02
	if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh):
		_silhouette_mesh.transparency = 1.0 - a
		_silhouette_mesh.visible = _silhouette_enabled and not _silhouette_suppressed and a > 0.05 and (_silhouette_mat != null and _silhouette_mat.shader != null)
	for bm: MeshInstance3D in _relief_back_meshes:
		if bm != null and is_instance_valid(bm):
			bm.transparency = 1.0 - a
	_refresh_relief_visibility()


func update_ground_shadow_snap(floor_y_offset: float, floor_normal: Vector3) -> void:
	_r40_shadow_inited = false
	var safe_off: float = clampf(floor_y_offset, -0.32, 0.25)
	if safe_off >= -0.015 and safe_off < 0.032:
		safe_off = 0.032
	var safe_n: Vector3 = floor_normal
	if safe_n.length_squared() < 0.0001 or safe_n.y < 0.35:
		safe_n = Vector3.UP
	else:
		safe_n = safe_n.normalized()

	_ground_shadow_y_offset = safe_off
	_ground_shadow_normal = safe_n
	_apply_ground_shadow_transform()


func _apply_ground_shadow_transform() -> void:
	if (
		_r40_shadow_inited
		and not _r40_is_hero
		and motion_state == "idle"
		and not _action_active
		and absf(_last_hop_offset_y) < 0.002
		and _visual_offset.length_squared() < 0.0001
	):
		return
	if _shadow_disc == null or not is_instance_valid(_shadow_disc):
		return

	var local_n: Vector3 = _ground_shadow_normal
	if is_inside_tree():
		var inv_b: Basis = global_transform.basis.inverse()
		var xformed: Vector3 = inv_b * _ground_shadow_normal
		if xformed.length_squared() > 0.0001:
			local_n = xformed.normalized()
	if local_n.y < 0.35:
		local_n = Vector3.UP

	var cam_dir_xz: Vector3 = Vector3(0.0, 0.0, 1.0)
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam != null:
		var cb: Basis = cam.global_transform.basis
		var to_cam: Vector3 = Vector3(cb.z.x, 0.0, cb.z.z)
		if to_cam.length_squared() > 0.0001:
			var yaw_r: float = atan2(to_cam.x, to_cam.z)
			cam_dir_xz = Vector3(sin(yaw_r), 0.0, cos(yaw_r))

	var fwd_proj: Vector3 = cam_dir_xz - local_n * cam_dir_xz.dot(local_n)
	if fwd_proj.length_squared() < 0.0001:
		fwd_proj = Vector3(1.0, 0.0, 0.0) - local_n * local_n.x
	var bz: Vector3 = fwd_proj.normalized()
	var bx: Vector3 = local_n.cross(bz).normalized()
	bz = bx.cross(local_n).normalized()
	var slope_basis: Basis = Basis(bx, local_n, bz)

	var hop_shrink: float = clampf(_last_hop_offset_y * 1.15, 0.0, 0.20)
	var squash_w: float = clampf(1.0 / sqrt(maxf(0.7, _cur_squash)), 0.85, 1.18)
	var lunge_ext: float = clampf(_visual_offset.length() * 0.22, 0.0, 0.16)
	var shadow_scale: Vector3 = Vector3(
		maxf(0.65, squash_w + lunge_ext - hop_shrink),
		1.0,
		maxf(0.65, 1.0 - hop_shrink * 0.85)
	)

	var sdims: Dictionary = _compute_contact_shadow_dims()
	var disc_y: float = maxf(_ground_shadow_y_offset, 0.032) if _ground_shadow_y_offset >= -0.02 else (_ground_shadow_y_offset + 0.018)
	var off_x: float = float(sdims["sun_off_x"])
	var off_z: float = float(sdims["sun_off_z"])
	_shadow_disc.transform = Transform3D(
		slope_basis.scaled(shadow_scale),
		Vector3(_visual_offset.x + off_x, disc_y, _visual_offset.z + off_z)
	)
	_shadow_disc.visible = _shadow_disc.transparency < 0.98
	if _contact_decal != null and is_instance_valid(_contact_decal):
		var dec_scale_xz: float = clampf((shadow_scale.x + shadow_scale.z) * 0.5, 0.65, 1.25)
		var dec_d: float = clampf(_contact_decal_base_d * dec_scale_xz, 0.55, 4.8)
		_contact_decal.size = Vector3(dec_d, 1.45, dec_d)
		_contact_decal.position = Vector3(_visual_offset.x + off_x * 0.6, 0.12, _visual_offset.z + off_z * 0.6)
	if is_inside_tree() and vp != null and cam != null:
		_r40_shadow_inited = true


func get_current_frame_info() -> Dictionary:
	return {
		"char_key": char_key,
		"row": _cur_row,
		"col": _cur_col,
		"flip_h": _cur_flip_h,
		"state": motion_state,
	}


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if (
		not _r40_is_hero
		and not is_pigeon_mode
		and motion_state == "idle"
		and not _action_active
		and not _charge_aura_active
		and _cam_distance_m > 26.0
		and _speech_bounce_t <= 0.0
		and _hit_shake_timer <= 0.0
		and _hit_flash_timer <= 0.0
	):
		_r40_idle_accum += dt
		if _r40_idle_accum < 0.16:
			return
		var batched_dt: float = minf(_r40_idle_accum, 0.16)
		_r40_idle_accum = 0.0
		_process_active(batched_dt)
		return
	_r40_idle_accum = 0.0
	_process_active(dt)


func _process_active(dt: float) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	if _hit_shake_timer > 0.0:
		_hit_shake_timer = maxf(0.0, _hit_shake_timer - step_dt)
		_hit_shake_clock += step_dt
		var decay: float = clampf(_hit_shake_timer / maxf(0.01, _hit_shake_duration), 0.0, 1.0)
		_cur_hit_shake_x = sin(_hit_shake_clock * 58.0) * _hit_shake_amp * decay
	else:
		_cur_hit_shake_x = 0.0

	if _mat == null or _sprite_mesh == null:
		return
	if is_pigeon_mode:
		_update_pigeon_frame(step_dt)
		return

	if _shadow_disc != null and is_instance_valid(_shadow_disc) and _shadow_disc.material_override != _r39_shadow_mat:
		apply_r39_contact_shadow()

	_update_camera_relative_row(step_dt)

	var hop_offset_y: float = 0.0
	if _action_active:
		_action_elapsed += step_dt
		if _action_elapsed >= _action_duration:
			_reset_action_to_rest()
			hop_offset_y = _update_char_anim(step_dt)
		else:
			var t: float = clampf(_action_elapsed / maxf(0.001, _action_duration), 0.0, 1.0)
			hop_offset_y = _evaluate_action_pose(t)
			if _action_want_ghosts and _action_ghosts_spawned < 2 and t >= 0.30:
				_spawn_afterimage_ghost()
				_action_ghosts_spawned = 2
	else:
		_cur_lean = 0.0
		_cur_squash = 1.0
		_visual_offset = Vector3.ZERO
		_action_rim_strength = 0.0
		hop_offset_y = _update_char_anim(step_dt)

	if _speech_bounce_t > 0.0:
		_speech_bounce_t = maxf(0.0, _speech_bounce_t - step_dt)
		var bt: float = 1.0 - (_speech_bounce_t / 0.28)
		hop_offset_y += sin(bt * PI) * 0.075

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - step_dt)
		var ft: float = _hit_flash_timer / maxf(0.01, _hit_flash_duration)
		_cur_hit_flash = 0.44 * pow(clampf(ft, 0.0, 1.0), 0.72)
	else:
		_cur_hit_flash = 0.0

	if _charge_aura_active:
		_aura_pulse_clock += step_dt
	_refresh_combined_aura()

	_apply_action_visuals(hop_offset_y)
	_step_afterimage_ghosts(step_dt)

	if _prompt_badge != null and _interact_highlighted:
		_badge_bob_t += step_dt
		var quad_h: float = float(_cell_px.y) * _pixel_size_m
		_prompt_badge.position.y = quad_h * 0.88 + 0.16 + sin(_badge_bob_t * 4.5) * 0.035

	_sync_r36_shader_uniforms()


func _update_camera_relative_row(step_dt: float = 0.016) -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return
	var cb := cam.global_transform.basis
	var cam_fwd := Vector3(-cb.z.x, 0.0, -cb.z.z)
	if cam_fwd.length_squared() < 0.0001:
		cam_fwd = Vector3(0.0, 0.0, -1.0)
	else:
		cam_fwd = cam_fwd.normalized()
	var cam_right := Vector3(cb.x.x, 0.0, cb.x.z)
	if cam_right.length_squared() < 0.0001:
		cam_right = Vector3(1.0, 0.0, 0.0)
	else:
		cam_right = cam_right.normalized()

	var fdir := facing_dir
	if fdir.length_squared() < 0.0001:
		fdir = Vector3(0.0, 0.0, 1.0)
	else:
		fdir = fdir.normalized()

	var dot_fwd := fdir.dot(cam_fwd)
	var dot_right := fdir.dot(cam_right)
	var af := absf(dot_fwd)
	var ar := absf(dot_right)

	var was_fb := (_cur_row == ROW_DOWN or _cur_row == ROW_UP)
	var pick_fb := (af >= ar - 0.16) if was_fb else (af > ar + 0.16)
	if _action_active and _action_type == "shoot" and ar >= 0.42:
		pick_fb = false
	var want_row := (ROW_UP if dot_fwd > 0.0 else ROW_DOWN) if pick_fb else (ROW_RIGHT if dot_right >= 0.0 else ROW_LEFT)

	if _dir_hold_timer > 0.0:
		_dir_hold_timer = maxf(0.0, _dir_hold_timer - step_dt)
	if want_row != _cur_row:
		var clear_margin := absf(af - ar) > 0.35 or ((want_row == ROW_UP and _cur_row == ROW_DOWN) or (want_row == ROW_DOWN and _cur_row == ROW_UP) or (want_row == ROW_LEFT and _cur_row == ROW_RIGHT) or (want_row == ROW_RIGHT and _cur_row == ROW_LEFT))
		if clear_margin or _dir_hold_timer <= 0.0:
			_cur_row = want_row
			_dir_hold_timer = 0.09


func _update_char_anim(step_dt: float) -> float:
	if motion_state == "jump":
		_cur_col = 2 if vertical_vel >= 0.0 else 4
		return 0.0

	if motion_state == "walk" or motion_state == "sprint":
		var eff_spd := horizontal_speed if horizontal_speed > 0.35 else (9.0 if motion_state == "sprint" else 5.8)
		var meters_per_cycle := 2.90 if motion_state == "sprint" else 2.45
		var cycles_per_sec := clampf(eff_spd / meters_per_cycle, 1.35, 3.25)
		_walk_cycle_phase = fposmod(_walk_cycle_phase + step_dt * cycles_per_sec, 1.0)
		_walk_idx = int(floor(_walk_cycle_phase * 4.0)) % WALK_FRAMES.size()
		_cur_col = WALK_FRAMES[_walk_idx]
		var hop_amp := 0.022 if motion_state == "sprint" else 0.015
		var hop := pow(maxf(0.0, sin(_walk_cycle_phase * TAU * 2.0 - PI * 0.5) * 0.5 + 0.5), 1.35) * hop_amp
		return hop

	_anim_timer += step_dt
	while _anim_timer >= 0.58:
		_anim_timer -= 0.58
		_idle_idx = 1 - _idle_idx
	_cur_col = _idle_idx
	return 0.0


func _update_pigeon_frame(step_dt: float) -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam != null:
		var cb := cam.global_transform.basis
		var cam_right := Vector3(cb.x.x, 0.0, cb.x.z).normalized()
		_cur_flip_h = facing_dir.dot(cam_right) < 0.0

	var dur := 0.11 if _pigeon_flap_mode else 0.34
	_anim_timer += step_dt
	while _anim_timer >= dur:
		_anim_timer -= dur
		_cur_col = (_cur_col + 1) % maxi(1, _cols)
	_cur_row = 1 if (_pigeon_flap_mode and _rows > 1) else 0

	var hop := absf(sin(_anim_timer / dur * PI)) * (0.04 if _pigeon_flap_mode else 0.01)
	_sprite_mesh.position.y = _base_mesh_y + hop
	_mat.set_shader_parameter("frame_row", _cur_row)
	_mat.set_shader_parameter("frame_col", _cur_col)
	_mat.set_shader_parameter("flip_h", _cur_flip_h)


func _reset_action_to_rest() -> void:
	_action_active = false
	_action_type = "none"
	_action_elapsed = 0.0
	_cur_lean = 0.0
	_cur_squash = 1.0
	_visual_offset = Vector3.ZERO
	_action_rim_strength = 0.0


func _compute_screen_lean_sign(dir_world: Vector3) -> float:
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return 1.0 if dir_world.x >= 0.0 else -1.0
	var cb: Basis = cam.global_transform.basis
	var cam_right: Vector3 = Vector3(cb.x.x, 0.0, cb.x.z)
	if cam_right.length_squared() < 0.0001:
		cam_right = Vector3(1.0, 0.0, 0.0)
	else:
		cam_right = cam_right.normalized()
	var d: float = dir_world.dot(cam_right)
	if absf(d) > 0.12:
		return 1.0 if d > 0.0 else -1.0
	return 1.0


func _evaluate_action_pose(t: float) -> float:
	var col_atk: int = mini(6, maxi(0, _cols - 1))
	var col_grd: int = mini(7, maxi(0, _cols - 1))
	var lean_sign: float = _compute_screen_lean_sign(_action_dir)
	var hop_y: float = 0.0
	_action_rim_strength = 0.0

	match _action_type:
		"slash", "heavy_slash":
			var is_h: bool = (_action_type == "heavy_slash")
			_cur_col = col_atk if t < 0.84 else (2 if _cols >= 3 else 0)
			var wind_end: float = 0.22 if is_h else 0.18
			var peak_t: float = 0.50 if is_h else 0.45
			var lunge_m: float = 0.62 if is_h else 0.40
			var pull_m: float = 0.18 if is_h else 0.11
			var lean_peak: float = (0.36 if is_h else 0.25) * lean_sign

			var lunge_dist: float = 0.0
			if t < wind_end:
				var wt: float = t / wind_end
				var ease_w: float = sin(wt * PI * 0.5)
				lunge_dist = -pull_m * ease_w
				_cur_lean = -0.18 * lean_sign * ease_w
				_cur_squash = lerpf(1.0, 0.86 if is_h else 0.91, ease_w)
			elif t < peak_t:
				var st: float = (t - wind_end) / maxf(0.01, peak_t - wind_end)
				var snap: float = 1.0 - pow(1.0 - st, 3.0)
				lunge_dist = lerpf(-pull_m, lunge_m, snap)
				_cur_lean = lerpf(-0.18 * lean_sign, lean_peak, snap)
				_cur_squash = lerpf(0.88, 1.18 if is_h else 1.11, sin(st * PI * 0.65))
				hop_y = sin(st * PI) * (0.09 if is_h else 0.05)
				if is_h:
					_action_rim_strength = 0.85 * (1.0 - st * 0.3)
					_action_rim_color = Color(0.45, 0.92, 1.0)
			else:
				var rt: float = (t - peak_t) / maxf(0.01, 1.0 - peak_t)
				var ease_r: float = 1.0 - pow(1.0 - rt, 2.0)
				lunge_dist = lerpf(lunge_m, 0.0, ease_r)
				_cur_lean = lerpf(lean_peak, 0.0, ease_r)
				var squash_bounce: float = sin(rt * PI) * (0.08 if is_h else 0.05)
				_cur_squash = lerpf(1.08, 1.0, ease_r) - squash_bounce
				if is_h:
					_action_rim_strength = 0.55 * (1.0 - rt)
					_action_rim_color = Color(0.45, 0.92, 1.0)

			_visual_offset = _action_dir * lunge_dist

		"cast":
			_cur_col = col_atk
			var rise: float = sin(t * PI)
			_cur_squash = 1.0 + 0.19 * sin(minf(t * 1.4, 1.0) * PI) - 0.05 * maxf(0.0, (t - 0.6) / 0.4)
			_cur_lean = 0.08 * lean_sign * sin(t * PI)
			_visual_offset = Vector3.ZERO
			hop_y = 0.075 * rise
			_action_rim_strength = 1.15 * sin(t * PI)
			_action_rim_color = Color(0.42, 0.98, 0.92)

		"shoot":
			_cur_col = col_atk
			if t < 0.38:
				var dt_s: float = t / 0.38
				_cur_lean = -0.16 * lean_sign * sin(dt_s * PI * 0.5)
				_cur_squash = lerpf(1.0, 0.92, dt_s)
				_visual_offset = -_action_dir * (0.12 * dt_s)
			elif t < 0.65:
				var ft_s: float = (t - 0.38) / 0.27
				_cur_lean = lerpf(-0.16 * lean_sign, 0.12 * lean_sign, ft_s)
				_cur_squash = lerpf(0.92, 1.12, sin(ft_s * PI))
				_visual_offset = -_action_dir * lerpf(0.12, 0.04, ft_s)
			else:
				var rt_s: float = (t - 0.65) / 0.35
				_cur_lean = lerpf(0.12 * lean_sign, 0.0, rt_s)
				_cur_squash = lerpf(1.04, 1.0, rt_s)
				_visual_offset = -_action_dir * lerpf(0.04, 0.0, rt_s)
			_action_rim_strength = 0.72 * (1.0 - t)
			_action_rim_color = Color(0.46, 0.98, 0.74)

		"taunt":
			_cur_col = col_atk
			var th: float = sin(t * PI)
			_cur_squash = lerpf(0.88, 1.16, sin(minf(t * 1.5, 1.0) * PI))
			_cur_lean = 0.16 * lean_sign * th
			_visual_offset = _action_dir * (0.24 * th)
			hop_y = 0.05 * th
			_action_rim_strength = 1.25 * (1.0 - t * 0.7)
			_action_rim_color = Color(1.0, 0.78, 0.26)

		"guard":
			_cur_col = col_grd
			var brace: float = 1.0 - pow(1.0 - minf(t * 2.5, 1.0), 2.0)
			var tail_r: float = clampf((t - 0.72) / 0.28, 0.0, 1.0)
			_cur_squash = lerpf(lerpf(1.0, 0.87, brace), 1.0, tail_r)
			_cur_lean = lerpf(0.10 * lean_sign * brace, 0.0, tail_r)
			_visual_offset = _action_dir * lerpf(0.12 * brace, 0.0, tail_r)
			_action_rim_strength = 1.15 * (1.0 - tail_r)
			_action_rim_color = Color(0.88, 0.92, 1.0)

		"parry":
			_cur_col = col_grd
			var snap_p: float = 1.0 - pow(1.0 - minf(t / 0.26, 1.0), 3.0)
			var rec_p: float = clampf((t - 0.48) / 0.52, 0.0, 1.0)
			_visual_offset = _action_dir * lerpf(0.36 * snap_p, 0.0, rec_p)
			_cur_lean = lean_sign * lerpf(0.24 * snap_p, 0.0, rec_p)
			_cur_squash = lerpf(1.14, 0.92, minf(t / 0.35, 1.0)) if t < 0.5 else lerpf(0.92, 1.0, (t - 0.5) * 2.0)
			hop_y = 0.06 * sin(minf(t * 2.0, 1.0) * PI)
			_action_rim_strength = 1.95 * (1.0 - t * 0.85)
			_action_rim_color = Color(1.0, 0.88, 0.38)

		"charge":
			_cur_col = col_atk
			var tension: float = sin(t * TAU * 3.0) * 0.035
			var ramp_out: float = clampf((t - 0.82) / 0.18, 0.0, 1.0)
			_cur_squash = lerpf(0.85 + tension, 1.0, ramp_out)
			_cur_lean = lerpf(-0.14 * lean_sign, 0.0, ramp_out)
			_visual_offset = -_action_dir * lerpf(0.12, 0.0, ramp_out)
			_action_rim_strength = lerpf(1.45 + 0.45 * sin(t * TAU * 4.0), 0.0, ramp_out)
			_action_rim_color = Color(0.32, 0.95, 1.0)

		"dodge":
			_cur_col = col_grd if _cols >= 8 else mini(4, _cols - 1)
			var dash_p: float = sin(t * PI)
			_visual_offset = _action_dir * (0.58 * dash_p)
			_cur_lean = 0.30 * lean_sign * dash_p
			_cur_squash = lerpf(1.0, 1.12, dash_p)
			hop_y = 0.11 * dash_p
			_action_rim_strength = 0.95 * (1.0 - t)
			_action_rim_color = Color(0.38, 0.96, 0.86)

		"hit_recoil":
			_cur_col = col_grd
			var hit_peak: float = sin(minf(t / 0.32, 1.0) * PI * 0.5)
			var rec_h: float = clampf((t - 0.28) / 0.72, 0.0, 1.0)
			var damp: float = 1.0 - rec_h * rec_h
			_visual_offset = -_action_dir * (0.30 * hit_peak * damp)
			_cur_lean = -0.30 * lean_sign * hit_peak * damp
			_cur_squash = lerpf(1.0, 0.80, hit_peak * damp)
			hop_y = 0.035 * sin(minf(t * 2.2, 1.0) * PI) * damp

		_:
			_cur_col = col_atk
			var pulse_o: float = sin(t * PI)
			_visual_offset = _action_dir * (0.28 * pulse_o)
			_cur_lean = 0.18 * lean_sign * pulse_o
			_cur_squash = 1.0 + 0.10 * pulse_o

	# Tightly bound lean & squash so heroes/monsters stay crisp without stretching.
	_cur_lean = clampf(_cur_lean * 0.12, -R38_MAX_LEAN, R38_MAX_LEAN)
	_cur_squash = clampf(1.0 + (_cur_squash - 1.0) * 0.18, R38_MIN_SQUASH, R38_MAX_SQUASH)
	return hop_y


func _apply_action_visuals(hop_offset_y: float) -> void:
	_last_hop_offset_y = hop_offset_y
	if _sprite_mesh != null and is_instance_valid(_sprite_mesh):
		_sprite_mesh.position = Vector3(
			_visual_offset.x,
			_base_mesh_y + hop_offset_y + _visual_offset.y,
			_visual_offset.z
		)
		if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh):
			_silhouette_mesh.position = _sprite_mesh.position
		for bm: MeshInstance3D in _relief_back_meshes:
			if bm != null and is_instance_valid(bm):
				bm.position = _sprite_mesh.position
	_apply_ground_shadow_transform()


func _refresh_combined_aura() -> void:
	var charge_rim: float = 0.0
	if _charge_aura_active:
		var pulse: float = 0.78 + 0.22 * sin(_aura_pulse_clock * 7.5)
		charge_rim = _charge_aura_intensity * pulse
	if _action_rim_strength >= charge_rim and _action_rim_strength > 0.001:
		_cur_aura_strength = _action_rim_strength
		_cur_aura_color = _action_rim_color
	else:
		_cur_aura_strength = charge_rim
		_cur_aura_color = _charge_aura_color


func _sync_r36_shader_uniforms() -> void:
	var sprite_ok: bool = (
		_sprite_mesh != null
		and is_instance_valid(_sprite_mesh)
		and _sprite_mesh.visible
		and _sprite_mesh.transparency < 0.95
	)
	var relief_vis: bool = _relief_depth_enabled and sprite_ok
	var sil_vis: bool = (
		_silhouette_enabled
		and not _silhouette_suppressed
		and sprite_ok
		and _silhouette_mat != null
		and _silhouette_mat.shader != null
	)
	var sil_vis_i: int = 1 if sil_vis else 0

	var safe_lean: float = clampf(_cur_lean, -R38_MAX_LEAN, R38_MAX_LEAN)
	var safe_squash: float = clampf(_cur_squash, R38_MIN_SQUASH, R38_MAX_SQUASH)
	var safe_shake: float = clampf(_cur_hit_shake_x, -0.35, 0.35)
	_cur_lean = safe_lean
	_cur_squash = safe_squash

	var eff_aura: float = 0.0 if _r40_is_hero else clampf(_cur_aura_strength, 0.0, 0.65)
	if not _r40_is_hero and (char_key in ["aren", "baron", "lina", "mia"]):
		eff_aura = 0.0

	var tilt_q: int = roundi(_tilt_back_rad * 1000.0)
	var shake_q: int = roundi(safe_shake * 1000.0)
	var lean_q: int = roundi(safe_lean * 1000.0)
	var squash_q: int = roundi(safe_squash * 1000.0)
	var dist_q: int = roundi(_cam_distance_m * 10.0)
	var safe_flash: float = clampf(_cur_hit_flash, 0.0, 0.44)
	var flash_q: int = roundi(safe_flash * 1000.0)
	var aura_q: int = roundi(eff_aura * 1000.0)

	if (
		_r40_sync_inited
		and _cur_row == _r40_sync_row
		and _cur_col == _r40_sync_col
		and _cur_flip_h == _r40_sync_flip
		and _cols == _r40_sync_cols
		and tilt_q == _r40_sync_tilt_q
		and shake_q == _r40_sync_shake_q
		and lean_q == _r40_sync_lean_q
		and squash_q == _r40_sync_squash_q
		and dist_q == _r40_sync_dist_q
		and flash_q == _r40_sync_flash_q
		and aura_q == _r40_sync_aura_q
		and relief_vis == _r40_sync_relief
		and sil_vis_i == _r40_sync_sil_vis
		and _outline_unify_mode == _r40_sync_outline_mode
	):
		return

	_r40_sync_inited = true
	_r40_sync_row = _cur_row
	_r40_sync_col = _cur_col
	_r40_sync_flip = _cur_flip_h
	_r40_sync_cols = _cols
	_r40_sync_tilt_q = tilt_q
	_r40_sync_shake_q = shake_q
	_r40_sync_lean_q = lean_q
	_r40_sync_squash_q = squash_q
	_r40_sync_dist_q = dist_q
	_r40_sync_flash_q = flash_q
	_r40_sync_aura_q = aura_q
	_r40_sync_relief = relief_vis
	_r40_sync_sil_vis = sil_vis_i
	_r40_sync_outline_mode = _outline_unify_mode

	if _mat != null:
		_mat.set_shader_parameter("frame_row", _cur_row)
		_mat.set_shader_parameter("frame_col", _cur_col)
		_mat.set_shader_parameter("flip_h", false)
		_mat.set_shader_parameter("ambient_lift", _ambient_lift)
		_mat.set_shader_parameter("hit_flash", safe_flash)
		_mat.set_shader_parameter("hit_flash_amount", safe_flash)
		_mat.set_shader_parameter("hit_flash_color", _hit_flash_color)
		_mat.set_shader_parameter("foot_ao_strength", _foot_ao_strength)
		_mat.set_shader_parameter("outline_unify_mode", _outline_unify_mode)
		_mat.set_shader_parameter("action_lean", safe_lean)
		_mat.set_shader_parameter("action_squash", safe_squash)
		_mat.set_shader_parameter("aura_rim_strength", eff_aura)
		_mat.set_shader_parameter("aura_rim_color", _cur_aura_color)
		_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
		_mat.set_shader_parameter("hit_shake_x", safe_shake)
		_mat.set_shader_parameter("normal_relief_strength", _normal_relief_strength)
		_mat.set_shader_parameter("cam_distance_m", _cam_distance_m)
		_mat.set_shader_parameter("near_outline_soften", _near_outline_soften)
		_mat.set_shader_parameter("layer_depth_offset", 0.0)
		_mat.set_shader_parameter("relief_shade_mult", 1.0)

	if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh):
		if _silhouette_mesh.visible != sil_vis:
			_silhouette_mesh.visible = sil_vis
		if sil_vis and _silhouette_mat != null:
			if _sprite_mesh != null and is_instance_valid(_sprite_mesh):
				_silhouette_mesh.position = _sprite_mesh.position
			_silhouette_mat.set_shader_parameter("hframes", _cols)
			_silhouette_mat.set_shader_parameter("vframes", _rows)
			_silhouette_mat.set_shader_parameter("frame_row", _cur_row)
			_silhouette_mat.set_shader_parameter("frame_col", _cur_col)
			_silhouette_mat.set_shader_parameter("flip_h", false)
			_silhouette_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
			_silhouette_mat.set_shader_parameter("hit_shake_x", safe_shake)
			_silhouette_mat.set_shader_parameter("action_lean", safe_lean)
			_silhouette_mat.set_shader_parameter("action_squash", safe_squash)

	_refresh_relief_visibility()
	if not relief_vis:
		return

	for i: int in range(_relief_back_mats.size()):
		var bmat: ShaderMaterial = _relief_back_mats[i]
		if bmat == null:
			continue
		var spec: Dictionary = RELIEF_BACK_SPECS[i]
		bmat.set_shader_parameter("hframes", _cols)
		bmat.set_shader_parameter("vframes", _rows)
		bmat.set_shader_parameter("frame_row", _cur_row)
		bmat.set_shader_parameter("frame_col", _cur_col)
		bmat.set_shader_parameter("flip_h", false)
		bmat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
		bmat.set_shader_parameter("hit_shake_x", safe_shake)
		bmat.set_shader_parameter("action_lean", safe_lean)
		bmat.set_shader_parameter("action_squash", safe_squash)
		bmat.set_shader_parameter("cam_distance_m", _cam_distance_m)
		bmat.set_shader_parameter("foot_ao_strength", 0.0)
		bmat.set_shader_parameter("outline_unify_mode", _outline_unify_mode)
		bmat.set_shader_parameter("layer_depth_offset", float(spec["offset"]))
		bmat.set_shader_parameter("relief_shade_mult", float(spec["shade"]))

	if _sprite_mesh != null and is_instance_valid(_sprite_mesh):
		for bm: MeshInstance3D in _relief_back_meshes:
			if bm != null and is_instance_valid(bm):
				bm.position = _sprite_mesh.position


func _ensure_ghost_pool() -> void:
	if not _ghost_pool.is_empty() or _sprite_mesh == null or _mat == null:
		return
	for i: int in range(GHOST_POOL_MAX):
		var gm: MeshInstance3D = MeshInstance3D.new()
		gm.name = "AfterimageGhost_%d" % i
		gm.mesh = _sprite_mesh.mesh
		var gmat: ShaderMaterial = _mat.duplicate() as ShaderMaterial
		gmat.set_shader_parameter("emissive_strength", 0.42)
		gmat.set_shader_parameter("hit_flash", 0.0)
		gmat.set_shader_parameter("aura_rim_strength", 0.65)
		gm.material_override = gmat
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gm.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		gm.layers = 2
		gm.visible = false
		gm.top_level = true
		add_child(gm)
		_ghost_pool.append({
			"mesh": gm,
			"mat": gmat,
			"age": 0.0,
			"duration": GHOST_LIFETIME_SEC,
			"active": false,
		})


func _spawn_afterimage_ghost() -> void:
	if _sprite_mesh == null:
		return
	_ensure_ghost_pool()
	if _ghost_pool.is_empty():
		return
	var slot: Dictionary = _ghost_pool[_ghost_cursor]
	_ghost_cursor = (_ghost_cursor + 1) % _ghost_pool.size()
	var gm: MeshInstance3D = slot["mesh"] as MeshInstance3D
	var gmat: ShaderMaterial = slot["mat"] as ShaderMaterial
	gm.mesh = _sprite_mesh.mesh
	if is_inside_tree() and _sprite_mesh.is_inside_tree():
		gm.top_level = true
		gm.global_position = _sprite_mesh.global_position
		gm.scale = _sprite_mesh.global_transform.basis.get_scale()
	else:
		gm.top_level = false
		gm.position = _sprite_mesh.position
		gm.scale = _sprite_mesh.scale
	gm.transparency = 0.78
	gm.visible = true

	gmat.set_shader_parameter("sprite_tex", _mat.get_shader_parameter("sprite_tex"))
	gmat.set_shader_parameter("hframes", _cols)
	gmat.set_shader_parameter("vframes", _rows)
	gmat.set_shader_parameter("frame_row", _cur_row)
	gmat.set_shader_parameter("frame_col", _cur_col)
	gmat.set_shader_parameter("action_lean", clampf(_cur_lean, -0.58, 0.58))
	gmat.set_shader_parameter("action_squash", clampf(_cur_squash, 0.70, 1.35))
	gmat.set_shader_parameter("tint", _action_ghost_color)
	gmat.set_shader_parameter("aura_rim_color", _action_ghost_color)
	gmat.set_shader_parameter("aura_rim_strength", 0.80)

	slot["age"] = 0.0
	slot["duration"] = GHOST_LIFETIME_SEC
	slot["active"] = true


func _step_afterimage_ghosts(dt: float) -> void:
	for slot: Dictionary in _ghost_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		var gm: MeshInstance3D = slot["mesh"] as MeshInstance3D
		if age >= dur or gm == null or not is_instance_valid(gm):
			slot["active"] = false
			if gm != null and is_instance_valid(gm):
				gm.visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		gm.transparency = lerpf(0.78, 0.98, t * t)


func get_r38_actor_diagnostics() -> Dictionary:
	var q_size: Vector2 = Vector2.ZERO
	if _sprite_mesh != null and is_instance_valid(_sprite_mesh) and _sprite_mesh.mesh is QuadMesh:
		q_size = (_sprite_mesh.mesh as QuadMesh).size
	return {
		"char_key": char_key,
		"cols": _cols,
		"rows": _rows,
		"cell_px": _cell_px,
		"pixel_size_m": snappedf(_pixel_size_m, 0.0001),
		"quad_size_m": q_size,
		"tilt_back_rad": snappedf(_tilt_back_rad, 0.0001),
		"tilt_back_deg": snappedf(rad_to_deg(_tilt_back_rad), 0.01),
		"hit_shake_x": snappedf(_cur_hit_shake_x, 0.0001),
		"action_lean": snappedf(_cur_lean, 0.0001),
		"action_squash": snappedf(_cur_squash, 0.0001),
		"silhouette_enabled": _silhouette_enabled,
		"silhouette_mesh_valid": _silhouette_mesh != null and is_instance_valid(_silhouette_mesh),
		"silhouette_visible": _silhouette_mesh != null and is_instance_valid(_silhouette_mesh) and _silhouette_mesh.visible,
		"sprite_shader_ok": _mat != null and _mat.shader == _get_r38_sprite_shader(),
		"silhouette_shader_ok": _silhouette_mat != null and _silhouette_mat.shader == _get_r38_silhouette_shader(),
		"fill_color": _silhouette_fill_color,
		"rim_color": _silhouette_rim_color,
	}


func get_r39_actor_diagnostics() -> Dictionary:
	var d: Dictionary = get_r38_actor_diagnostics()
	var back_a_ok: bool = _relief_back_meshes.size() >= 1 and is_instance_valid(_relief_back_meshes[0])
	var back_b_ok: bool = _relief_back_meshes.size() >= 2 and is_instance_valid(_relief_back_meshes[1])
	d["r39_sprite_shader_ok"] = _mat != null and _mat.shader == _get_r39_sprite_shader()
	d["relief_depth_enabled"] = _relief_depth_enabled
	d["relief_back_count"] = _relief_back_meshes.size()
	d["relief_back_a_valid"] = back_a_ok
	d["relief_back_b_valid"] = back_b_ok
	d["cam_distance_m"] = snappedf(_cam_distance_m, 0.01)
	d["normal_relief_strength"] = snappedf(_normal_relief_strength, 0.01)
	d["near_outline_soften"] = snappedf(_near_outline_soften, 0.01)
	d["ground_shadow_y_offset"] = snappedf(_ground_shadow_y_offset, 0.001)
	d["ground_shadow_normal"] = _ground_shadow_normal
	d["r39_shadow_mat_ok"] = _shadow_disc != null and is_instance_valid(_shadow_disc) and _shadow_disc.material_override == _r39_shadow_mat
	return d


func get_r40_actor_diagnostics() -> Dictionary:
	var d: Dictionary = get_r39_actor_diagnostics()
	d["r40_is_hero"] = _r40_is_hero
	d["r40_sync_inited"] = _r40_sync_inited
	d["r40_shadow_inited"] = _r40_shadow_inited
	d["r41_sprite_shader_ok"] = _mat != null and _mat.shader == _get_r41_sprite_shader()
	d["r41_decal_shadow_ok"] = _contact_decal != null and is_instance_valid(_contact_decal) and _contact_decal.texture_albedo != null and _contact_decal.cull_mask == 1
	d["r41_sprite_layer_ok"] = _sprite_mesh != null and is_instance_valid(_sprite_mesh) and _sprite_mesh.layers == 2
	d["outline_unify_mode"] = _outline_unify_mode
	return d
