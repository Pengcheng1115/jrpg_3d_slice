extends Node3D
class_name R28HD2DLightingRig

## Round 28 Grand Capital 5.5x 360-Degree Horizon, Chiaroscuro Golden-Hour Lighting Rig & Post-Grade.
## - Preserves verified R27 lighting, shadow-toe post-grade, sleek silver-ivory gulls, and wheat sway shader.
## - Integrates Blender 5.2.1 mountain_alpine_a/b/c.glb (20 overlapped 360-deg peaks at radius 365-520m,
##   1.5x-2.2x scale) + 8 coastal_island_a/b.glb headlands shaded via r28_mountain_alpine.gdshader.
## - Expands ExtendedValleyFloor (3000x3000) & 4 OuterSea_* planes out to +-1450m shaded via
##   r28_water_horizon.gdshader (matching Tier 0 [-200..320, -150..323] flush and melting smoothly into mist).
## - Pushes West terraced wheat hills & swaying wheat field cleanly out to X in [-255, -175].
## - Tunes far clip (1650m), directional shadow max distance (225m), and fog (135..620m, density 0.24).

const R27Mats := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")

const SKY_SHADER_PATH := "res://shaders/round20_stage3/golden_hour_sky_s3.gdshader"
const POST_GRADE_SHADER_PATH := "res://shaders/round28_expanded_city/r28_hd2d_post_grade.gdshader"
const WHEAT_SWAY_SHADER := preload("res://shaders/round28_expanded_city/r28_wheat_sway.gdshader")
const ALPINE_MOUNTAIN_SHADER_PATH := "res://shaders/round28_expanded_city/r28_mountain_alpine.gdshader"
const HORIZON_WATER_SHADER_PATH := "res://shaders/round28_expanded_city/r28_water_horizon.gdshader"
const R28_MESH_DIR := "res://assets/round28_expanded_city/meshes"

const SUN_RAY_DIR := Vector3(0.62, -0.34, -0.71)

var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var bounce_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var env: Environment = null
var sky_mat: ShaderMaterial = null
var hero_cam: Camera3D = null

var _golden_sky: Sky = null
var _last_sky_cam_fwd: Vector3 = Vector3.ZERO

var _post_layer: CanvasLayer = null
var _post_rect: ColorRect = null
var _post_mat: ShaderMaterial = null
var _tilt_shift_enabled: bool = true
var _indoor_blend: float = 0.0

var _dust_mmi: MultiMeshInstance3D = null
var _dust_data: Array[Dictionary] = []
var _petal_mmi: MultiMeshInstance3D = null
var _petal_data: Array[Dictionary] = []
var _bird_mmi: MultiMeshInstance3D = null
var _bird_data: Array[Dictionary] = []
var _wheat_mmi: MultiMeshInstance3D = null
var _wheat_mat: ShaderMaterial = null
var _sea_mats: Array[ShaderMaterial] = []
var _godray_mats: Array[ShaderMaterial] = []
var _anim_time: float = 0.0

var _backdrop_root: Node3D = null


func setup_rig(p_cam: Camera3D = null, mats: Object = null) -> void:
	if mats != null and mats.get("r28_enhanced_mode") != null:
		mats.set("r28_enhanced_mode", true)
	if p_cam != null:
		hero_cam = p_cam
	elif get_parent() != null:
		hero_cam = get_parent().get_node_or_null("HeroCamera") as Camera3D
	if hero_cam == null:
		hero_cam = Camera3D.new()
		hero_cam.name = "HeroCamera"
		add_child(hero_cam)

	hero_cam.far = 1650.0
	hero_cam.near = 0.35

	_ensure_lights_and_env()
	_configure_golden_hour_lighting()
	_ensure_post_layer()
	_build_horizon_backdrop(mats)
	_build_dust_and_petals()

	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_4X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = false
		vp.positional_shadow_atlas_size = 4096
		vp.positional_shadow_atlas_16_bits = true
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 1.0


func _ensure_lights_and_env() -> void:
	sun_light = get_node_or_null("GoldenSunKey") as DirectionalLight3D
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "GoldenSunKey"
		add_child(sun_light)

	fill_light = get_node_or_null("CoolSkyFill") as DirectionalLight3D
	if fill_light == null:
		fill_light = DirectionalLight3D.new()
		fill_light.name = "CoolSkyFill"
		add_child(fill_light)

	bounce_light = get_node_or_null("WarmPlazaBounce") as DirectionalLight3D
	if bounce_light == null:
		bounce_light = DirectionalLight3D.new()
		bounce_light.name = "WarmPlazaBounce"
		add_child(bounce_light)

	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	env = Environment.new()
	world_env.environment = env


func _configure_golden_hour_lighting() -> void:
	var sun_dir := SUN_RAY_DIR.normalized()
	sun_light.look_at_from_position(Vector3.ZERO, sun_dir, Vector3.UP)
	sun_light.light_color = Color("#FFE2B8")
	sun_light.light_energy = 1.44
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 225.0
	sun_light.directional_shadow_blend_splits = false
	sun_light.shadow_opacity = 0.66
	sun_light.shadow_bias = 0.030
	sun_light.shadow_normal_bias = 1.15
	sun_light.shadow_blur = 1.25

	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.48, -0.58, 0.66).normalized(), Vector3.UP)
	fill_light.light_color = Color("#74A4E0")
	fill_light.light_energy = 0.60
	fill_light.shadow_enabled = false

	bounce_light.look_at_from_position(Vector3.ZERO, Vector3(-0.35, 0.62, 0.70).normalized(), Vector3.UP)
	bounce_light.light_color = Color("#F2CE9A")
	bounce_light.light_energy = 0.18
	bounce_light.shadow_enabled = false

	_configure_golden_sky(env)

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#7A9CC8")
	env.ambient_light_sky_contribution = 0.60
	env.ambient_light_energy = 0.86

	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#9CBCD4")
	env.fog_light_energy = 0.94
	env.fog_sun_scatter = 0.42
	env.fog_depth_begin = 135.0
	env.fog_depth_end = 620.0
	env.fog_density = 0.24
	env.fog_height = 6.0
	env.fog_height_density = 0.015
	env.fog_sky_affect = 0.12

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.tonemap_white = 4.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.00
	env.adjustment_saturation = 1.02
	env.adjustment_brightness = 1.00

	env.ssao_enabled = true
	env.ssao_intensity = 0.72
	env.ssao_radius = 0.62
	env.ssao_power = 1.05
	env.ssao_detail = 0.22
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.94

	env.glow_enabled = true
	env.glow_hdr_threshold = 1.32
	env.glow_intensity = 0.18
	env.glow_bloom = 0.035
	env.glow_hdr_scale = 1.15


func _configure_golden_sky(target_env: Environment) -> void:
	if _golden_sky == null:
		var sh := ResourceLoader.load(SKY_SHADER_PATH) as Shader
		_golden_sky = Sky.new()
		var cam_fwd := Vector3(0.0, 0.0, -1.0)
		if sh != null:
			sky_mat = ShaderMaterial.new()
			sky_mat.shader = sh
			sky_mat.set_shader_parameter("sky_zenith_color", Color("#0E5EA6"))
			sky_mat.set_shader_parameter("sky_mid_color", Color("#4498CE"))
			sky_mat.set_shader_parameter("sky_horizon_color", Color("#A4CCE0"))
			sky_mat.set_shader_parameter("sky_sun_glow_color", Color("#FFE0A8"))
			sky_mat.set_shader_parameter("cloud_lit_color", Color("#FFF3DE"))
			sky_mat.set_shader_parameter("cloud_shadow_color", Color("#7094B8"))
			sky_mat.set_shader_parameter("sun_dir_world", SUN_RAY_DIR.normalized())
			sky_mat.set_shader_parameter("cam_forward_xz", cam_fwd)
			_golden_sky.sky_material = sky_mat
		else:
			var pmat := ProceduralSkyMaterial.new()
			pmat.sky_top_color = Color("#1365AD")
			pmat.sky_horizon_color = Color("#9CC8E0")
			pmat.ground_bottom_color = Color("#2C4558")
			pmat.ground_horizon_color = Color("#94B8CC")
			_golden_sky.sky_material = pmat
	target_env.background_mode = Environment.BG_SKY
	target_env.sky = _golden_sky
	target_env.sky_custom_fov = 0.0
	target_env.sky_rotation = Vector3.ZERO


func _ensure_post_layer() -> void:
	if _post_layer != null:
		return
	_post_layer = CanvasLayer.new()
	_post_layer.name = "R28HD2DPostLayer"
	_post_layer.layer = 5
	add_child(_post_layer)

	_post_rect = ColorRect.new()
	_post_rect.name = "HD2DPostGrade"
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sh := ResourceLoader.load(POST_GRADE_SHADER_PATH) as Shader
	if sh != null:
		_post_mat = ShaderMaterial.new()
		_post_mat.shader = sh
		_post_rect.material = _post_mat
	else:
		_post_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_post_layer.add_child(_post_rect)
	_update_post_uniforms()


func _update_post_uniforms() -> void:
	if _post_mat == null:
		return
	_post_mat.set_shader_parameter("tilt_shift_enabled", 1.0 if _tilt_shift_enabled else 0.0)
	_post_mat.set_shader_parameter("grade_enabled", 1.0)
	_post_mat.set_shader_parameter("vignette_outdoor", 0.055)
	_post_mat.set_shader_parameter("vignette_indoor", 0.075)
	_post_mat.set_shader_parameter("indoor_blend", _indoor_blend)


func set_tilt_shift_enabled(enabled: bool) -> void:
	_tilt_shift_enabled = enabled
	_update_post_uniforms()


func is_tilt_shift_enabled() -> bool:
	return _tilt_shift_enabled


func toggle_tilt_shift() -> bool:
	_tilt_shift_enabled = not _tilt_shift_enabled
	_update_post_uniforms()
	return _tilt_shift_enabled


func set_indoor_blend(b: float) -> void:
	var clamped := clampf(b, 0.0, 1.0)
	if absf(clamped - _indoor_blend) < 0.015 and clamped > 0.01 and clamped < 0.99:
		return
	_indoor_blend = clamped
	if env != null:
		env.tonemap_exposure = lerpf(0.94, 0.98, _indoor_blend)
	_update_post_uniforms()


func sync_sky_camera_dir(cam_pos: Vector3, tgt_pos: Vector3) -> void:
	if sky_mat == null:
		return
	var cam_fwd := Vector3(tgt_pos.x - cam_pos.x, 0.0, tgt_pos.z - cam_pos.z)
	if cam_fwd.length_squared() > 0.001:
		var fn := cam_fwd.normalized()
		if _last_sky_cam_fwd == Vector3.ZERO or fn.dot(_last_sky_cam_fwd) < 0.996:
			_last_sky_cam_fwd = fn
			sky_mat.set_shader_parameter("cam_forward_xz", fn)


func apply_hero_camera(pos: Vector3, tgt: Vector3, fov_deg: float = 48.0, preset_label: String = "custom") -> Dictionary:
	if hero_cam == null:
		return {}
	hero_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	hero_cam.fov = fov_deg
	hero_cam.near = 0.35
	hero_cam.far = 1650.0
	hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
	hero_cam.current = true
	sync_sky_camera_dir(pos, tgt)
	return {
		"preset": preset_label,
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"target": [snappedf(tgt.x, 0.01), snappedf(tgt.y, 0.01), snappedf(tgt.z, 0.01)],
		"fov_deg": fov_deg,
	}


# ---------------------------------------------------------------------------
# 360-Degree Expanded Alpine Ring, Coastal Islands, Wheat Hills, Birds & Godrays
# ---------------------------------------------------------------------------
func _first_mesh_aabb(node: Node3D) -> AABB:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			return (cur as MeshInstance3D).mesh.get_aabb()
		for ch in cur.get_children():
			stack.append(ch)
	return AABB(Vector3(-1.0, 0.0, -1.0), Vector3(2.0, 2.0, 2.0))


func _make_alpine_mountain_mat(
	mats: R27Mats,
	fog_start: float,
	fog_end: float,
	max_fog: float,
	forest_max_y: float = 32.0,
	snow_min_y: float = 56.0
) -> Material:
	var sh := ResourceLoader.load(ALPINE_MOUNTAIN_SHADER_PATH) as Shader
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("sun_dir_world", SUN_RAY_DIR.normalized())
		sm.set_shader_parameter("fog_start_dist", fog_start)
		sm.set_shader_parameter("fog_end_dist", fog_end)
		sm.set_shader_parameter("max_horizon_fog", max_fog)
		sm.set_shader_parameter("forest_max_y", forest_max_y)
		sm.set_shader_parameter("snow_min_y", snow_min_y)
		return sm
	return mats.get_triplanar_cliff_mat(0.58, Color("#637D96"), Color("#58756C"), 0.8, 0.28, Color("#6E8AA8"), 0.08, 1.0)


func _make_horizon_water_mat(mats: R27Mats) -> ShaderMaterial:
	var sh := ResourceLoader.load(HORIZON_WATER_SHADER_PATH) as Shader
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("sun_dir_world", SUN_RAY_DIR.normalized())
		sm.set_shader_parameter("pixel_density", 16.0)
		sm.set_shader_parameter("flow_dir", Vector2(0.0, 1.0))
		sm.set_shader_parameter("flow_speed", 0.85)
		sm.set_shader_parameter("foam_depth", 0.36)
		sm.set_shader_parameter("water_alpha", 0.96)
		sm.set_shader_parameter("mist_start_radius", 380.0)
		sm.set_shader_parameter("mist_end_radius", 1150.0)
		return sm
	return mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 16.0, 0.0, 0.96)


func _build_sculpted_mountain_fallback(width_x: float, height_y: float, depth_z: float, seed_val: int, mat: Material) -> ArrayMesh:
	var cols := 18
	var rows := 16
	var hw := width_x * 0.5
	var hd := depth_z * 0.5
	var grid: Array = []

	for rz in range(rows + 1):
		var vz := float(rz) / float(rows)
		var nz := vz * 2.0 - 1.0
		var row_arr: Array[Vector3] = []
		for cx in range(cols + 1):
			var vx := float(cx) / float(cols)
			var nx := vx * 2.0 - 1.0
			var ridge_spine := exp(-pow((nz + 0.10 * sin(nx * 2.6 + float(seed_val) * 0.3)) * 1.48, 2.0))
			var twin_peaks := 0.82 + 0.28 * cos(nx * 3.1 + float(seed_val) * 0.5)
			var edge_falloff := maxf(0.0, 1.0 - pow(absf(nx), 2.1)) * maxf(0.0, 1.0 - pow(absf(nz), 2.3))
			var crag := 0.14 * sin(nx * 6.8 + nz * 4.5 + float(seed_val)) + 0.09 * cos(nx * 11.2 - nz * 7.4)
			var py := height_y * clampf(ridge_spine * twin_peaks * edge_falloff + crag * edge_falloff, 0.0, 1.08)
			if rz == 0 or rz == rows or cx == 0 or cx == cols:
				py = 0.0
			row_arr.append(Vector3(nx * hw, py, nz * hd))
		grid.append(row_arr)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rz in range(rows):
		for cx in range(cols):
			var p00 := grid[rz][cx] as Vector3
			var p10 := grid[rz][cx + 1] as Vector3
			var p01 := grid[rz + 1][cx] as Vector3
			var p11 := grid[rz + 1][cx + 1] as Vector3

			var n0 := (p10 - p00).cross(p01 - p00).normalized()
			if n0.y < 0.0:
				n0 = -n0
			st.set_normal(n0)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(float(cx) / cols, float(rz) / rows))
			st.add_vertex(p00)
			st.set_uv(Vector2(float(cx + 1) / cols, float(rz) / rows))
			st.add_vertex(p10)
			st.set_uv(Vector2(float(cx) / cols, float(rz + 1) / rows))
			st.add_vertex(p01)

			var n1 := (p11 - p10).cross(p01 - p10).normalized()
			if n1.y < 0.0:
				n1 = -n1
			st.set_normal(n1)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(float(cx + 1) / cols, float(rz) / rows))
			st.add_vertex(p10)
			st.set_uv(Vector2(float(cx + 1) / cols, float(rz + 1) / rows))
			st.add_vertex(p11)
			st.set_uv(Vector2(float(cx) / cols, float(rz + 1) / rows))
			st.add_vertex(p01)

	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_sculpted_wheat_hill_fallback(width_x: float, height_y: float, depth_z: float, mat: Material) -> ArrayMesh:
	var cols := 16
	var rows := 14
	var hw := width_x * 0.5
	var hd := depth_z * 0.5
	var grid: Array = []

	for rz in range(rows + 1):
		var vz := float(rz) / float(rows)
		var nz := vz * 2.0 - 1.0
		var row_arr: Array[Vector3] = []
		for cx in range(cols + 1):
			var vx := float(cx) / float(cols)
			var nx := vx * 2.0 - 1.0
			var mound := maxf(0.0, 1.0 - pow(nx * 0.92, 2.0)) * maxf(0.0, 1.0 - pow(nz * 0.92, 2.0))
			var raw_h := pow(mound, 0.72)
			var terraced_h := floorf(raw_h * 5.0 + 0.15) / 5.0 * 0.55 + raw_h * 0.45
			var ripple := 0.05 * sin(nx * 5.2 + nz * 4.4)
			var py := height_y * clampf(terraced_h + ripple * mound, 0.0, 1.0)
			if rz == 0 or rz == rows or cx == 0 or cx == cols:
				py = 0.0
			row_arr.append(Vector3(nx * hw, py, nz * hd))
		grid.append(row_arr)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rz in range(rows):
		for cx in range(cols):
			var p00 := grid[rz][cx] as Vector3
			var p10 := grid[rz][cx + 1] as Vector3
			var p01 := grid[rz + 1][cx] as Vector3
			var p11 := grid[rz + 1][cx + 1] as Vector3

			var n0 := (p10 - p00).cross(p01 - p00).normalized()
			if n0.y < 0.0:
				n0 = -n0
			st.set_normal(n0)
			st.set_uv(Vector2(float(cx) / cols, float(rz) / rows))
			st.add_vertex(p00)
			st.set_uv(Vector2(float(cx + 1) / cols, float(rz) / rows))
			st.add_vertex(p10)
			st.set_uv(Vector2(float(cx) / cols, float(rz + 1) / rows))
			st.add_vertex(p01)

			var n1 := (p11 - p10).cross(p01 - p10).normalized()
			if n1.y < 0.0:
				n1 = -n1
			st.set_normal(n1)
			st.set_uv(Vector2(float(cx + 1) / cols, float(rz) / rows))
			st.add_vertex(p10)
			st.set_uv(Vector2(float(cx + 1) / cols, float(rz + 1) / rows))
			st.add_vertex(p11)
			st.set_uv(Vector2(float(cx) / cols, float(rz + 1) / rows))
			st.add_vertex(p01)

	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _spawn_sculpted_terrain_piece(
	mats: R27Mats,
	parent: Node3D,
	pname: String,
	glb_file: String,
	pos: Vector3,
	target_size: Vector3,
	yaw_deg: float,
	mat: Material,
	fallback_kind: String,
	seed_val: int,
	uniform_scale_mode: bool = false
) -> Node3D:
	if mats.has_r27_glb(glb_file):
		var probe := mats.load_r27_glb_scene(glb_file)
		if probe != null:
			var aabb := _first_mesh_aabb(probe)
			probe.free()
			if aabb.size.y >= 1.5 and aabb.size.x >= 1.0 and aabb.size.z >= 1.0:
				var sv := (
					target_size
					if uniform_scale_mode
					else Vector3(target_size.x / aabb.size.x, target_size.y / aabb.size.y, target_size.z / aabb.size.z)
				)
				var glb_n := mats.add_r27_glb_instance(
					parent, pname, glb_file, pos, sv, yaw_deg,
					{"_all": mat}, false, false
				)
				return glb_n

	var fallback_sz := (
		Vector3(110.0 * target_size.x, 82.0 * target_size.y, 85.0 * target_size.z)
		if uniform_scale_mode
		else target_size
	)
	var mi := MeshInstance3D.new()
	mi.name = pname
	if fallback_kind == "wheat":
		mi.mesh = _build_sculpted_wheat_hill_fallback(fallback_sz.x, fallback_sz.y, fallback_sz.z, mat)
	else:
		mi.mesh = _build_sculpted_mountain_fallback(fallback_sz.x, fallback_sz.y, fallback_sz.z, seed_val, mat)
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats.mark_no_batch(mi)
	return mi


func _sample_node_surface_y(root: Node3D, world_x: float, world_z: float) -> float:
	if root == null or not is_instance_valid(root):
		return -1000.0
	var best_y := -1000.0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var mi := cur as MeshInstance3D
			var xf := Transform3D.IDENTITY
			var n: Node = mi
			while n != null and n != root.get_parent():
				if n is Node3D:
					xf = (n as Node3D).transform * xf
				n = n.get_parent()
			for si in range(mi.mesh.get_surface_count()):
				var arr := mi.mesh.surface_get_arrays(si)
				if arr.is_empty():
					continue
				var verts_v: Variant = arr[Mesh.ARRAY_VERTEX]
				if not (verts_v is PackedVector3Array):
					continue
				var verts := verts_v as PackedVector3Array
				var idxs_v: Variant = arr[Mesh.ARRAY_INDEX]
				var idxs := idxs_v as PackedInt32Array if idxs_v is PackedInt32Array else PackedInt32Array()
				var tri_cnt := (idxs.size() / 3) if idxs.size() >= 3 else (verts.size() / 3)
				for ti in range(tri_cnt):
					var i0 := idxs[ti * 3] if idxs.size() >= 3 else ti * 3
					var i1 := idxs[ti * 3 + 1] if idxs.size() >= 3 else ti * 3 + 1
					var i2 := idxs[ti * 3 + 2] if idxs.size() >= 3 else ti * 3 + 2
					var a := xf * verts[i0]
					var b := xf * verts[i1]
					var c := xf * verts[i2]
					var hit_v: Variant = Geometry3D.ray_intersects_triangle(
						Vector3(world_x, 120.0, world_z), Vector3.DOWN, a, b, c
					)
					if hit_v is Vector3:
						var hy := (hit_v as Vector3).y
						if hy > best_y:
							best_y = hy
	return best_y


func _build_horizon_backdrop(mats_obj: Object) -> void:
	if _backdrop_root != null and is_instance_valid(_backdrop_root):
		return
	var mats: R27Mats = (mats_obj as R27Mats) if (mats_obj is R27Mats) else R27Mats.new()

	_backdrop_root = Node3D.new()
	_backdrop_root.name = "Horizon360Backdrop"
	add_child(_backdrop_root)

	# 1. Deep underwater seabed strictly below outer ocean & riverbeds (-5.5m < water -0.55m), covering +-1500m
	var vf := MeshInstance3D.new()
	vf.name = "ExtendedValleyFloor"
	var vf_mesh := PlaneMesh.new()
	vf_mesh.size = Vector2(3000.0, 3000.0)
	vf.mesh = vf_mesh
	vf.material_override = mats.get_world_mat("water_stone_moss", Vector2(260.0, 260.0), Color("#1A2F36"), false, false)
	vf.position = Vector3(0.0, -5.5, 0.0)
	vf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vf.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_backdrop_root.add_child(vf)
	mats.mark_no_batch(vf)

	# 1b. Seamless Outer Horizon Sea flush outside Tier 0 [-200..320, -150..323] out to +-1450m
	_sea_mats.clear()
	var outer_sea_panels := [
		["OuterSea_South", Vector3(   0.0, -0.55,  886.5), Vector2(2900.0, 1127.0)],
		["OuterSea_North", Vector3(   0.0, -0.55, -800.0), Vector2(2900.0, 1300.0)],
		["OuterSea_West",  Vector3(-825.0, -0.55,   86.5), Vector2(1250.0,  473.0)],
		["OuterSea_East",  Vector3( 885.0, -0.55,   86.5), Vector2(1130.0,  473.0)],
	]
	for osp in outer_sea_panels:
		var oa := osp as Array
		var sp_mi := MeshInstance3D.new()
		sp_mi.name = str(oa[0])
		var sp_pm := PlaneMesh.new()
		sp_pm.size = oa[2] as Vector2
		sp_mi.mesh = sp_pm
		var smat := _make_horizon_water_mat(mats)
		_sea_mats.append(smat)
		sp_mi.material_override = smat
		sp_mi.position = oa[1] as Vector3
		sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_backdrop_root.add_child(sp_mi)
		mats.mark_no_batch(sp_mi)

	# 2. West Canyon Terraced Golden Wheat Hillsides pushed west to X in [-255, -175]
	var wheat_hill_mat := mats.get_triplanar_cliff_mat(
		0.45, Color("#88725C"), Color("#BC9E4A"), 0.4, 0.06, Color("#9CBCD4"), 0.16, 0.0
	)
	var wheat_hills: Array[Node3D] = []
	var wh_specs := [
		["WestWheatHill_South", Vector3(-214.0, -0.8, 36.0),  Vector3(62.0, 17.0, 50.0),  12.0],
		["WestWheatHill_North", Vector3(-216.0,  1.2, -14.0), Vector3(66.0, 21.0, 56.0),  -8.0],
		["WestWheatHill_Back",  Vector3(-242.0,  2.8,  12.0), Vector3(66.0, 25.0, 66.0),   4.0],
	]
	for ws in wh_specs:
		var wsa := ws as Array
		var hn := _spawn_sculpted_terrain_piece(
			mats, _backdrop_root, str(wsa[0]), "wheat_hill_slope.glb",
			wsa[1] as Vector3, wsa[2] as Vector3, float(wsa[3]), wheat_hill_mat, "wheat", 811, false
		)
		wheat_hills.append(hn)

	# 3. 20-Peak 360-Degree Overlapped Alpine Mountain Horizon Ring (radius 365m-520m, 1.5x-2.2x scale!)
	var mtn_near_mat := _make_alpine_mountain_mat(mats, 240.0, 640.0, 0.46, 34.0, 58.0)
	var mtn_mid_mat := _make_alpine_mountain_mat(mats, 250.0, 660.0, 0.62, 34.0, 60.0)
	var mtn_far_mat := _make_alpine_mountain_mat(mats, 260.0, 720.0, 0.72, 36.0, 64.0)

	var alpine_a := R28_MESH_DIR.path_join("mountain_alpine_a.glb")
	var alpine_b := R28_MESH_DIR.path_join("mountain_alpine_b.glb")
	var alpine_c := R28_MESH_DIR.path_join("mountain_alpine_c.glb")

	var ridge_specs := [
		# Northern & Citadel Majesty Range (Z in [-515, -365])
		[alpine_a, Vector3(   0.0, -4.0, -505.0), Vector3(2.20, 2.20, 2.05),   6.0, mtn_far_mat],
		[alpine_b, Vector3(-118.0, -4.0, -468.0), Vector3(2.05, 2.05, 1.90), -18.0, mtn_far_mat],
		[alpine_c, Vector3( 122.0, -4.0, -462.0), Vector3(2.02, 2.00, 1.88),  16.0, mtn_far_mat],
		[alpine_a, Vector3(-232.0, -4.0, -395.0), Vector3(1.92, 1.85, 1.78), -32.0, mtn_mid_mat],
		[alpine_b, Vector3( 236.0, -4.0, -392.0), Vector3(1.90, 1.82, 1.76),  28.0, mtn_mid_mat],
		[alpine_c, Vector3( -58.0, -3.5, -398.0), Vector3(1.75, 1.68, 1.65),  12.0, mtn_near_mat],
		[alpine_a, Vector3(  64.0, -3.5, -395.0), Vector3(1.76, 1.66, 1.65), -14.0, mtn_near_mat],
		# West Alpine Flank (X in [-455, -365])
		[alpine_b, Vector3(-345.0, -3.5, -265.0), Vector3(1.86, 1.78, 1.72),  48.0, mtn_mid_mat],
		[alpine_c, Vector3(-392.0, -3.5, -138.0), Vector3(1.82, 1.72, 1.70),  76.0, mtn_near_mat],
		[alpine_a, Vector3(-405.0, -3.5,   -8.0), Vector3(1.78, 1.65, 1.68),  92.0, mtn_near_mat],
		[alpine_b, Vector3(-396.0, -3.5,  132.0), Vector3(1.76, 1.58, 1.66), 110.0, mtn_mid_mat],
		[alpine_c, Vector3(-335.0, -4.0,  265.0), Vector3(1.80, 1.54, 1.68), 132.0, mtn_far_mat],
		# East Alpine Flank (X in [+365, +455])
		[alpine_c, Vector3( 345.0, -3.5, -262.0), Vector3(1.85, 1.76, 1.72), -46.0, mtn_mid_mat],
		[alpine_a, Vector3( 394.0, -3.5, -132.0), Vector3(1.80, 1.70, 1.68), -78.0, mtn_near_mat],
		[alpine_b, Vector3( 406.0, -3.5,    6.0), Vector3(1.76, 1.62, 1.66), -94.0, mtn_near_mat],
		[alpine_c, Vector3( 394.0, -3.5,  140.0), Vector3(1.75, 1.56, 1.64), -114.0, mtn_mid_mat],
		[alpine_a, Vector3( 332.0, -4.0,  270.0), Vector3(1.82, 1.52, 1.68), -134.0, mtn_far_mat],
		# Southern Far Coastal Sea-Gate Horizon Range (radius 435-495m, frames golden sunset gulf cleanly)
		[alpine_b, Vector3(-205.0, -4.5,  395.0), Vector3(1.84, 1.52, 1.70), 152.0, mtn_far_mat],
		[alpine_c, Vector3(   4.0, -4.5,  465.0), Vector3(2.05, 1.58, 1.80), 178.0, mtn_far_mat],
		[alpine_a, Vector3( 212.0, -4.5,  392.0), Vector3(1.86, 1.54, 1.72), -150.0, mtn_far_mat],
	]
	for ri in range(ridge_specs.size()):
		var rs := ridge_specs[ri] as Array
		_spawn_sculpted_terrain_piece(
			mats, _backdrop_root, "MountainPeak360_%d" % ri, str(rs[0]),
			rs[1] as Vector3, rs[2] as Vector3, float(rs[3]), rs[4] as Material,
			"mountain", 1200 + ri * 37, true
		)

	# 3b. 8 Coastal Rocky Headlands & Sea Islands bridging city-horizon bays (coastal_island_a/b.glb)
	var island_a := R28_MESH_DIR.path_join("coastal_island_a.glb")
	var island_b := R28_MESH_DIR.path_join("coastal_island_b.glb")
	var island_mat := _make_alpine_mountain_mat(mats, 195.0, 560.0, 0.42, 24.0, 48.0)
	var island_specs := [
		[island_a, Vector3(-242.0, -1.2,  215.0), Vector3(1.38, 1.25, 1.32),  22.0],
		[island_b, Vector3(-165.0, -1.2,  288.0), Vector3(1.22, 1.10, 1.18), -34.0],
		[island_a, Vector3( -12.0, -1.2,  318.0), Vector3(1.34, 1.16, 1.24),  10.0],
		[island_b, Vector3( 168.0, -1.2,  285.0), Vector3(1.26, 1.14, 1.20),  46.0],
		[island_a, Vector3( 268.0, -1.2,  208.0), Vector3(1.42, 1.28, 1.36), -28.0],
		[island_b, Vector3( 292.0, -1.2,   62.0), Vector3(1.28, 1.18, 1.22),  68.0],
		[island_a, Vector3( 272.0, -1.2, -108.0), Vector3(1.32, 1.20, 1.26), -72.0],
		[island_b, Vector3(-286.0, -1.2,  112.0), Vector3(1.30, 1.22, 1.26),  82.0],
	]
	for isi in range(island_specs.size()):
		var isa := island_specs[isi] as Array
		_spawn_sculpted_terrain_piece(
			mats, _backdrop_root, "CoastalIsland_%d" % isi, str(isa[0]),
			isa[1] as Vector3, isa[2] as Vector3, float(isa[3]), island_mat,
			"mountain", 2400 + isi * 41, true
		)

	# 4. West Hillside Golden Swaying Wheat Field (X in [-255, -175])
	_build_west_wheat_field(wheat_hills)

	# 5. Circling Canyon & Coastal Gulls (28 birds across 5 tiers & outer bays)
	_build_circling_birds()

	# 6. Eleven Dramatic Canyon & Citadel Volumetric God-Ray Shafts
	_build_canyon_godrays(mats)


func _build_west_wheat_field(wheat_hills: Array[Node3D]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 28042

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := [
		[0.0, 0.44, 0.78],
		[deg_to_rad(60.0), 0.40, 0.72],
		[deg_to_rad(120.0), 0.42, 0.75],
	]
	for b in blades:
		var ba := b as Array
		var ang := float(ba[0])
		var hw := float(ba[1])
		var h := float(ba[2])
		var dx := cos(ang) * hw
		var dz := sin(ang) * hw
		var n := Vector3(-sin(ang), 0.45, cos(ang)).normalized()
		var p0 := Vector3(-dx, 0.0, -dz)
		var p1 := Vector3(dx, 0.0, dz)
		var p2 := Vector3(dx * 0.65, h, dz * 0.65)
		var p3 := Vector3(-dx * 0.65, h, -dz * 0.65)
		st.set_normal(n)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(p2)

		st.set_normal(n)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(p2)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p3)

	var wheat_mesh := st.commit()
	_wheat_mat = ShaderMaterial.new()
	_wheat_mat.shader = WHEAT_SWAY_SHADER
	_wheat_mat.set_shader_parameter("u_wind_freq", 2.1)
	_wheat_mat.set_shader_parameter("u_tip_color", Color(0.66, 0.41, 0.085))
	if wheat_mesh != null and wheat_mesh.get_surface_count() > 0:
		wheat_mesh.surface_set_material(0, _wheat_mat)

	var transforms: Array[Transform3D] = []
	for _i in range(620):
		var wx := rng.randf_range(-255.0, -175.0)
		var wz := rng.randf_range(-44.0, 62.0)
		var best_y := -1000.0
		for hn in wheat_hills:
			var hy := _sample_node_surface_y(hn, wx, wz)
			if hy > best_y:
				best_y = hy
		if best_y < 1.0:
			continue
		var yaw := rng.randf_range(0.0, TAU)
		var sc := rng.randf_range(0.84, 1.28)
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.84, 1.14), sc))
		transforms.append(Transform3D(b, Vector3(wx, best_y - 0.06, wz)))

	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	mm.mesh = wheat_mesh
	for idx in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	_wheat_mmi = MultiMeshInstance3D.new()
	_wheat_mmi.name = "WestGoldenWheatField"
	_wheat_mmi.multimesh = mm
	_wheat_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wheat_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_wheat_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_backdrop_root.add_child(_wheat_mmi)


func _build_circling_birds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_pts := [
		[Vector3( 0.00,  0.00, -0.22), Vector3( 0.00,  0.02,  0.14), Vector3(-0.32,  0.10,  0.03)],
		[Vector3(-0.32,  0.10,  0.03), Vector3( 0.00,  0.02,  0.10), Vector3(-0.62,  0.04,  0.18)],
		[Vector3( 0.00,  0.00, -0.22), Vector3( 0.32,  0.10,  0.03), Vector3( 0.00,  0.02,  0.14)],
		[Vector3( 0.32,  0.10,  0.03), Vector3( 0.62,  0.04,  0.18), Vector3( 0.00,  0.02,  0.10)],
	]
	for tri in b_pts:
		var t := tri as Array
		st.set_normal(Vector3(0.0, 0.88, 0.16).normalized())
		st.add_vertex(t[0] as Vector3)
		st.add_vertex(t[1] as Vector3)
		st.add_vertex(t[2] as Vector3)

	var bird_mesh := st.commit()
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#BCC8D8")
	bmat.roughness = 0.65
	bmat.metallic_specular = 0.25
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if bird_mesh != null and bird_mesh.get_surface_count() > 0:
		bird_mesh.surface_set_material(0, bmat)

	var bird_count := 28
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = bird_count
	mm.mesh = bird_mesh

	_bird_mmi = MultiMeshInstance3D.new()
	_bird_mmi.name = "CanyonSoaringBirds"
	_bird_mmi.multimesh = mm
	_bird_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bird_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_bird_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_backdrop_root.add_child(_bird_mmi)

	var rng := RandomNumberGenerator.new()
	rng.seed = 28180
	_bird_data.clear()
	for i in range(bird_count):
		var center := Vector3(0.0, 78.0, -98.0)
		if i >= 8 and i < 14:
			center = Vector3(-106.0, 44.0, 16.0)
		elif i >= 14 and i < 19:
			center = Vector3(-126.0, 28.0, 88.0)
		elif i >= 19 and i < 24:
			center = Vector3(104.0, 42.0, -16.0)
		elif i >= 24:
			center = Vector3(124.0, 28.0, 96.0)
		_bird_data.append({
			"center": center + Vector3(rng.randf_range(-12.0, 12.0), rng.randf_range(-5.0, 9.0), rng.randf_range(-12.0, 12.0)),
			"rx": rng.randf_range(20.0, 42.0),
			"rz": rng.randf_range(16.0, 32.0),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.18, 0.34) * (1.0 if (i % 2 == 0) else -1.0),
			"scale": rng.randf_range(0.48, 0.70),
			"bob_amp": rng.randf_range(0.8, 2.2),
		})


func _build_canyon_godrays(mats: R27Mats) -> void:
	var ray_dir := SUN_RAY_DIR.normalized()
	_godray_mats.clear()
	var beams := [
		["GodRay_BridgeGorge",      Vector3( -76.0, 40.0,  48.0), 44.0, 3.2, 8.5, 0.16],
		["GodRay_WestAcademy",      Vector3(-110.0, 50.0, -14.0), 38.0, 3.0, 8.0, 0.15],
		["GodRay_WestValley",       Vector3(-130.0, 32.0,  88.0), 36.0, 2.8, 7.6, 0.15],
		["GodRay_HarborWaterwheel", Vector3( -42.0, 26.0,  76.0), 34.0, 2.6, 7.2, 0.16],
		["GodRay_EastLighthouse",   Vector3(  74.0, 30.0,  94.0), 36.0, 2.8, 7.4, 0.15],
		["GodRay_EastCustomsPort",  Vector3( 122.0, 32.0,  96.0), 38.0, 3.0, 8.0, 0.14],
		["GodRay_ArcadeMarket",     Vector3( -20.0, 44.0,  24.0), 30.0, 2.5, 6.4, 0.15],
		["GodRay_FountainPlaza",    Vector3( -22.0, 48.0,   4.0), 32.0, 2.8, 7.5, 0.15],
		["GodRay_EastAmphitheater", Vector3( 104.0, 48.0, -16.0), 36.0, 3.0, 8.0, 0.14],
		["GodRay_WindmillSummit",   Vector3( -28.0, 78.0, -64.0), 42.0, 3.6, 9.5, 0.16],
		["GodRay_RoyalCitadel",     Vector3( -12.0, 84.0,-116.0), 46.0, 3.8,10.2, 0.16],
	]
	for bd in beams:
		var ba := bd as Array
		var mi := mats.add_godray_beam(
			_backdrop_root, str(ba[0]), ba[1] as Vector3,
			float(ba[2]), float(ba[3]), float(ba[4]), ray_dir, float(ba[5])
		)
		if mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)


# ---------------------------------------------------------------------------
# Floating Golden Dust Motes & Windbell Petals Across Expanded 5 Vertical Tiers
# ---------------------------------------------------------------------------
func _build_dust_and_petals() -> void:
	if _dust_mmi != null and is_instance_valid(_dust_mmi):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 28028

	var tier_boxes := [
		[Vector3(-150.0, 1.0, 48.0),   Vector3(150.0, 10.0, 138.0)],
		[Vector3(-152.0, 13.0, 18.0),  Vector3(138.0, 21.5, 50.0)],
		[Vector3(-140.0, 25.0, -48.0), Vector3(140.0, 34.5, 22.0)],
		[Vector3(-108.0, 35.0, -110.0),Vector3(110.0, 56.0, -44.0)],
		[Vector3(-34.0, 54.5, -142.0), Vector3(34.0, 68.0, -112.0)],
	]

	var dust_count := 320
	var dust_mm := MultiMesh.new()
	dust_mm.transform_format = MultiMesh.TRANSFORM_3D
	dust_mm.instance_count = dust_count
	var dust_mesh := BoxMesh.new()
	dust_mesh.size = Vector3(0.028, 0.028, 0.028)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color("#FFE296", 0.78)
	dust_mat.emission_enabled = true
	dust_mat.emission = Color("#FFCA5C")
	dust_mat.emission_energy_multiplier = 1.25
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mesh.material = dust_mat
	dust_mm.mesh = dust_mesh

	_dust_mmi = MultiMeshInstance3D.new()
	_dust_mmi.name = "GoldenDustMotes"
	_dust_mmi.multimesh = dust_mm
	_dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_dust_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dust_mmi)

	_dust_data.clear()
	for i in range(dust_count):
		var tb := tier_boxes[i % tier_boxes.size()] as Array
		var bmin := tb[0] as Vector3
		var bmax := tb[1] as Vector3
		var p := Vector3(
			rng.randf_range(bmin.x, bmax.x),
			rng.randf_range(bmin.y, bmax.y),
			rng.randf_range(bmin.z, bmax.z)
		)
		_dust_data.append({
			"base": p,
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.45, 0.95),
			"amp": rng.randf_range(0.24, 0.55),
			"scale": rng.randf_range(0.70, 1.20),
		})

	var petal_count := 110
	var petal_mm := MultiMesh.new()
	petal_mm.transform_format = MultiMesh.TRANSFORM_3D
	petal_mm.instance_count = petal_count
	var petal_mesh := QuadMesh.new()
	petal_mesh.size = Vector2(0.055, 0.036)
	var petal_mat := StandardMaterial3D.new()
	petal_mat.albedo_color = Color("#FFE4CA", 0.78)
	petal_mat.emission_enabled = true
	petal_mat.emission = Color("#FFCA9E")
	petal_mat.emission_energy_multiplier = 0.25
	petal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	petal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	petal_mesh.material = petal_mat
	petal_mm.mesh = petal_mesh

	_petal_mmi = MultiMeshInstance3D.new()
	_petal_mmi.name = "WindbellPetals"
	_petal_mmi.multimesh = petal_mm
	_petal_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petal_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_petal_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_petal_mmi)

	_petal_data.clear()
	for j in range(petal_count):
		var tb := tier_boxes[j % tier_boxes.size()] as Array
		var bmin := tb[0] as Vector3
		var bmax := tb[1] as Vector3
		var pp := Vector3(
			rng.randf_range(bmin.x, bmax.x),
			rng.randf_range(bmin.y + 1.0, bmax.y + 1.5),
			rng.randf_range(bmin.z, bmax.z)
		)
		_petal_data.append({
			"pos": pp,
			"min_y": bmin.y,
			"max_y": bmax.y + 1.5,
			"min_x": bmin.x,
			"max_x": bmax.x,
			"phase": rng.randf_range(0.0, TAU),
			"vx": rng.randf_range(0.35, 0.85),
			"vy": rng.randf_range(-0.42, -0.20),
			"vz": rng.randf_range(-0.25, 0.25),
		})

	_step_particles(0.0)


func _process(dt: float) -> void:
	_step_particles(dt)


func step_particles(dt: float) -> void:
	_step_particles(dt)


func _step_particles(dt: float) -> void:
	_anim_time += dt
	if _wheat_mat != null:
		_wheat_mat.set_shader_parameter("u_anim_time", _anim_time)
	for sm in _sea_mats:
		if sm != null:
			sm.set_shader_parameter("u_anim_time", _anim_time)
	for gm in _godray_mats:
		if gm != null:
			gm.set_shader_parameter("u_anim_time", _anim_time)

	if _dust_mmi != null and _dust_mmi.multimesh != null:
		var mm := _dust_mmi.multimesh
		for i in range(_dust_data.size()):
			var d := _dust_data[i]
			var b: Vector3 = d["base"] as Vector3
			var ph := float(d["phase"])
			var sp := float(d["speed"])
			var amp := float(d["amp"])
			var sc := float(d["scale"])
			var pos := b + Vector3(
				sin(_anim_time * sp + ph) * amp,
				cos(_anim_time * sp * 0.85 + ph * 1.3) * (amp * 0.55),
				cos(_anim_time * sp * 0.70 + ph) * amp
			)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), pos))

	if _petal_mmi != null and _petal_mmi.multimesh != null:
		var pm := _petal_mmi.multimesh
		for j in range(_petal_data.size()):
			var pd := _petal_data[j]
			var pos: Vector3 = pd["pos"] as Vector3
			var ph := float(pd["phase"])
			pos.x += (float(pd["vx"]) + sin(_anim_time * 1.4 + ph) * 0.35) * dt
			pos.y += float(pd["vy"]) * dt
			pos.z += (float(pd["vz"]) + cos(_anim_time * 1.1 + ph) * 0.25) * dt
			if pos.y < float(pd["min_y"]):
				pos.y = float(pd["max_y"])
			if pos.x > float(pd["max_x"]):
				pos.x = float(pd["min_x"])
			pd["pos"] = pos
			var rot_b := Basis.from_euler(Vector3(
				_anim_time * 1.8 + ph,
				_anim_time * 1.2 + ph * 0.7,
				sin(_anim_time * 2.1 + ph) * 0.8
			))
			pm.set_instance_transform(j, Transform3D(rot_b, pos))

	if _bird_mmi != null and _bird_mmi.multimesh != null:
		var bm := _bird_mmi.multimesh
		for k in range(_bird_data.size()):
			var bd := _bird_data[k]
			var ctr := bd["center"] as Vector3
			var rx := float(bd["rx"])
			var rz := float(bd["rz"])
			var ph := float(bd["phase"])
			var sp := float(bd["speed"])
			var ang := ph + _anim_time * sp
			var pos := Vector3(
				ctr.x + cos(ang) * rx,
				ctr.y + sin(_anim_time * 0.75 + ph) * float(bd["bob_amp"]),
				ctr.z + sin(ang) * rz
			)
			var vel := Vector3(-sin(ang) * rx * sp, 0.0, cos(ang) * rz * sp)
			var yaw := atan2(-vel.x, -vel.z)
			var bank := 0.24 * signf(sp)
			var flap := 0.72 + 0.36 * sin(_anim_time * 7.5 + ph * 2.0)
			var sc := float(bd["scale"])
			var b := Basis.from_euler(Vector3(0.0, yaw, bank)).scaled(Vector3(sc, sc * flap, sc))
			bm.set_instance_transform(k, Transform3D(b, pos))


func get_lighting_summary() -> Dictionary:
	return {
		"sun_energy": sun_light.light_energy if sun_light != null else 0.0,
		"shadow_mode": "SHADOW_PARALLEL_4_SPLITS",
		"shadow_max_distance": sun_light.directional_shadow_max_distance if sun_light != null else 0.0,
		"msaa": "MSAA_4X",
		"screen_space_aa": "DISABLED",
		"taa": false,
		"tilt_shift_enabled": _tilt_shift_enabled,
		"indoor_blend": snappedf(_indoor_blend, 0.01),
		"glow_hdr_threshold": env.glow_hdr_threshold if env != null else 0.0,
		"glow_intensity": env.glow_intensity if env != null else 0.0,
		"fog_depth_begin": env.fog_depth_begin if env != null else 0.0,
		"fog_depth_end": env.fog_depth_end if env != null else 0.0,
		"fog_density": env.fog_density if env != null else 0.0,
		"fog_height": env.fog_height if env != null else 0.0,
		"wheat_instances": _wheat_mmi.multimesh.instance_count if (_wheat_mmi != null and _wheat_mmi.multimesh != null) else 0,
		"bird_instances": _bird_mmi.multimesh.instance_count if (_bird_mmi != null and _bird_mmi.multimesh != null) else 0,
		"godray_count": _godray_mats.size(),
	}
