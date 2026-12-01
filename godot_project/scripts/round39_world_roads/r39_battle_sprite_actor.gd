extends R38BattleSpriteActor
class_name R39BattleSpriteActor

## Round 39 2.5D Normal-Relief, Embossed Thickness Backing & Grounded Elliptical Shadow Actor.
## - Binds `res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader` on `SpriteQuad`.
## - Builds 2 lightweight 2.5D embossed thickness backing quads (`ReliefBackA` at -0.026m / 0.74
##   shade and `ReliefBackB` at -0.052m / 0.58 shade; cast_shadow=OFF, gi_mode=DISABLED),
##   kept in lockstep with `SpriteQuad` & `SilhouetteQuad` every frame.
## - Upgrades `ContactShadowDisc` with a sharper-center soft-falloff elliptical grounded shadow
##   and slope-aligned `update_ground_shadow_snap(floor_y_offset, floor_normal)`.
## - Tracks `cam_distance_m` for close-up outline softening & shadow lift (< 14m).

const R39_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"

const RELIEF_BACK_SPECS: Array[Dictionary] = [
	{"name": "ReliefBackA", "offset": -0.026, "shade": 0.74},
	{"name": "ReliefBackB", "offset": -0.052, "shade": 0.58},
]

const R39_DEFAULT_NORMAL_RELIEF: float = 0.58
const R39_DEFAULT_NEAR_SOFTEN: float = 0.42

static var _r39_sprite_shader: Shader = null
static var _r39_shadow_tex: Texture2D = null
static var _r39_shadow_mat: StandardMaterial3D = null

var _relief_back_meshes: Array[MeshInstance3D] = []
var _relief_back_mats: Array[ShaderMaterial] = []
var _relief_depth_enabled: bool = true

var _cam_distance_m: float = 20.0
var _normal_relief_strength: float = R39_DEFAULT_NORMAL_RELIEF
var _near_outline_soften: float = R39_DEFAULT_NEAR_SOFTEN

var _ground_shadow_y_offset: float = 0.018
var _ground_shadow_normal: Vector3 = Vector3.UP
var _last_hop_offset_y: float = 0.0


static func _get_r39_sprite_shader() -> Shader:
	if _r39_sprite_shader == null:
		var loaded: Resource = ResourceLoader.load(R39_SPRITE_SHADER_PATH)
		if loaded is Shader:
			_r39_sprite_shader = loaded as Shader
	return _r39_sprite_shader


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
			var r2: float = dx * dx + dy * dy
			var r: float = sqrt(r2)
			var core: float = clampf(1.0 - smoothstep(0.04, 0.92, r), 0.0, 1.0)
			var soft: float = pow(core, 1.48) * 0.84 + exp(-r2 * 5.6) * 0.16
			img.set_pixel(x, y, Color(0.06, 0.038, 0.024, clampf(soft * 0.72, 0.0, 0.72)))
	_r39_shadow_tex = ImageTexture.create_from_image(img)
	_r39_shadow_mat = StandardMaterial3D.new()
	_r39_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_r39_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_r39_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_r39_shadow_mat.albedo_texture = _r39_shadow_tex
	_r39_shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_r39_shadow_mat.no_depth_test = false
	_r39_shadow_mat.render_priority = 1


func setup_character(
	key: String,
	tex: Texture2D,
	base_mat: ShaderMaterial,
	opts: Dictionary = {}
) -> void:
	var preserved_emissive: float = 0.0
	var preserved_tint: Color = Color.WHITE
	if base_mat != null:
		var ev: Variant = base_mat.get_shader_parameter("emissive_strength")
		if ev is float or ev is int:
			preserved_emissive = float(ev)
		var tv: Variant = base_mat.get_shader_parameter("tint")
		if tv is Color:
			preserved_tint = tv as Color

	# Parent _rebuild_visuals frees all children; clear cached references first.
	_relief_back_meshes.clear()
	_relief_back_mats.clear()
	_ground_shadow_y_offset = 0.018
	_ground_shadow_normal = Vector3.UP
	_last_hop_offset_y = 0.0

	var sh_r39: Shader = _get_r39_sprite_shader()
	var mat_in: ShaderMaterial = base_mat
	if mat_in == null:
		mat_in = ShaderMaterial.new()
		if sh_r39 != null:
			mat_in.shader = sh_r39

	super.setup_character(key, tex, mat_in, opts)

	if _mat != null and sh_r39 != null:
		if _mat.shader != sh_r39:
			_mat.shader = sh_r39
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
		_mat.set_shader_parameter("ambient_lift", 0.0)
		_mat.set_shader_parameter("tint", preserved_tint)
		_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
		_mat.set_shader_parameter("hit_shake_x", _cur_hit_shake_x)
		_mat.set_shader_parameter("normal_relief_strength", _normal_relief_strength)
		_mat.set_shader_parameter("cam_distance_m", _cam_distance_m)
		_mat.set_shader_parameter("near_outline_soften", _near_outline_soften)
		_mat.set_shader_parameter("layer_depth_offset", 0.0)
		_mat.set_shader_parameter("relief_shade_mult", 1.0)

	_rebuild_relief_back_quads(tex, preserved_emissive, preserved_tint)
	apply_r39_contact_shadow()
	_sync_r36_shader_uniforms()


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
		bmat.set_shader_parameter("layer_depth_offset", float(spec["offset"]))
		bmat.set_shader_parameter("relief_shade_mult", float(spec["shade"]))

		var bmesh: MeshInstance3D = MeshInstance3D.new()
		bmesh.name = str(spec["name"])
		bmesh.mesh = _sprite_mesh.mesh
		bmesh.material_override = bmat
		bmesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bmesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		bmesh.position = _sprite_mesh.position
		bmesh.transparency = _sprite_mesh.transparency
		bmesh.visible = _relief_depth_enabled and (sh_r39 != null) and _sprite_mesh.visible

		add_child(bmesh)
		_relief_back_meshes.append(bmesh)
		_relief_back_mats.append(bmat)


func apply_r36_contact_shadow() -> void:
	apply_r39_contact_shadow()


func apply_r39_contact_shadow() -> void:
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
	_apply_ground_shadow_transform()


func set_camera_distance_m(dist_m: float) -> void:
	var clamped: float = clampf(dist_m, 1.0, 80.0)
	if absf(clamped - _cam_distance_m) < 0.001:
		return
	_cam_distance_m = clamped
	if _mat != null:
		_mat.set_shader_parameter("cam_distance_m", _cam_distance_m)
	for bmat: ShaderMaterial in _relief_back_mats:
		if bmat != null:
			bmat.set_shader_parameter("cam_distance_m", _cam_distance_m)


func set_relief_depth_enabled(enabled: bool) -> void:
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


func update_ground_shadow_snap(floor_y_offset: float, floor_normal: Vector3) -> void:
	var safe_off: float = clampf(floor_y_offset, -0.32, 0.25)
	if absf(safe_off) < 0.014:
		safe_off = 0.016
	var safe_n: Vector3 = floor_normal
	if safe_n.length_squared() < 0.0001 or safe_n.y < 0.35:
		safe_n = Vector3.UP
	else:
		safe_n = safe_n.normalized()

	_ground_shadow_y_offset = safe_off
	_ground_shadow_normal = safe_n
	_apply_ground_shadow_transform()


func _apply_ground_shadow_transform() -> void:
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

	_shadow_disc.transform = Transform3D(
		slope_basis.scaled(shadow_scale),
		Vector3(_visual_offset.x, _ground_shadow_y_offset, _visual_offset.z)
	)


func set_tilt_back_rad(rad: float) -> void:
	super.set_tilt_back_rad(rad)
	for bmat: ShaderMaterial in _relief_back_mats:
		if bmat != null:
			bmat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)


func set_alpha_fade(alpha: float) -> void:
	super.set_alpha_fade(alpha)
	var a: float = clampf(alpha, 0.0, 1.0)
	for bm: MeshInstance3D in _relief_back_meshes:
		if bm != null and is_instance_valid(bm):
			bm.transparency = 1.0 - a
	_refresh_relief_visibility()


func _process(dt: float) -> void:
	super._process(dt)
	if _shadow_disc != null and is_instance_valid(_shadow_disc) and _shadow_disc.material_override != _r39_shadow_mat:
		apply_r39_contact_shadow()


func _apply_action_visuals(hop_offset_y: float) -> void:
	_last_hop_offset_y = hop_offset_y
	super._apply_action_visuals(hop_offset_y)
	if _sprite_mesh != null and is_instance_valid(_sprite_mesh):
		for bm: MeshInstance3D in _relief_back_meshes:
			if bm != null and is_instance_valid(bm):
				bm.position = _sprite_mesh.position
	_apply_ground_shadow_transform()


func _sync_r36_shader_uniforms() -> void:
	super._sync_r36_shader_uniforms()
	var safe_lean: float = clampf(_cur_lean, -R38_MAX_LEAN, R38_MAX_LEAN)
	var safe_squash: float = clampf(_cur_squash, R38_MIN_SQUASH, R38_MAX_SQUASH)
	var safe_shake: float = clampf(_cur_hit_shake_x, -0.35, 0.35)

	if _mat != null:
		_mat.set_shader_parameter("normal_relief_strength", _normal_relief_strength)
		_mat.set_shader_parameter("cam_distance_m", _cam_distance_m)
		_mat.set_shader_parameter("near_outline_soften", _near_outline_soften)
		_mat.set_shader_parameter("layer_depth_offset", 0.0)
		_mat.set_shader_parameter("relief_shade_mult", 1.0)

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
		bmat.set_shader_parameter("layer_depth_offset", float(spec["offset"]))
		bmat.set_shader_parameter("relief_shade_mult", float(spec["shade"]))

	if _sprite_mesh != null and is_instance_valid(_sprite_mesh):
		for bm: MeshInstance3D in _relief_back_meshes:
			if bm != null and is_instance_valid(bm):
				bm.position = _sprite_mesh.position
	_refresh_relief_visibility()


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
