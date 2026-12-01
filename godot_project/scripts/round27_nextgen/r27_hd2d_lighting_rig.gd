extends Node3D
class_name R27HD2DLightingRig

## Round 27 Next-Gen HD-2D Golden-Hour Chiaroscuro Lighting Rig, Post-Grade & 360 Horizon.
## - Preserves razor-sharp pixel art: SCREEN_SPACE_AA_DISABLED, MSAA_4X, use_taa = false.
## - Dramatic golden-hour side-backlight SUN_RAY_DIR = (0.62, -0.34, -0.71), energy 2.18,
##   4-split shadows 185m, twilight fill #3D68A8, velvety dark shadows, deeper SSAO & Bloom.
## - Depth + canyon height fog + indoor chiaroscuro blend for Tavern/Guild Hall.
## - 360-degree sculpted mountain horizon & West terraced golden wheat hills (ZERO cube mountains!),
##   350+ MultiMesh swaying wheat blades, 18 circling canyon birds, 6 volumetric god-ray shafts,
##   plus floating golden dust motes and windbell petals across all 4 vertical tiers.

const R27Mats := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")

const SKY_SHADER_PATH := "res://shaders/round20_stage3/golden_hour_sky_s3.gdshader"
const POST_GRADE_SHADER_PATH := "res://shaders/round27_nextgen/r27_hd2d_post_grade.gdshader"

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
	if p_cam != null:
		hero_cam = p_cam
	elif get_parent() != null:
		hero_cam = get_parent().get_node_or_null("HeroCamera") as Camera3D
	if hero_cam == null:
		hero_cam = Camera3D.new()
		hero_cam.name = "HeroCamera"
		add_child(hero_cam)

	hero_cam.near = 0.2
	hero_cam.far = 780.0
	hero_cam.current = true

	var vp := get_viewport()
	if vp != null:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.msaa_3d = Viewport.MSAA_4X
		vp.use_taa = false
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 40.0, 220.0)

	_ensure_lights_and_env()
	_configure_golden_hour_lighting()
	_ensure_post_layer()
	_build_dust_and_petals()
	_build_horizon_backdrop(mats)


func _ensure_lights_and_env() -> void:
	sun_light = get_node_or_null("SunLight") as DirectionalLight3D
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "SunLight"
		add_child(sun_light)

	fill_light = get_node_or_null("SkyFillLight") as DirectionalLight3D
	if fill_light == null:
		fill_light = DirectionalLight3D.new()
		fill_light.name = "SkyFillLight"
		add_child(fill_light)

	bounce_light = get_node_or_null("GroundBounceLight") as DirectionalLight3D
	if bounce_light == null:
		bounce_light = DirectionalLight3D.new()
		bounce_light.name = "GroundBounceLight"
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
	sun_light.light_color = Color("#FFBE6E")
	sun_light.light_energy = 2.08
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 172.0
	sun_light.directional_shadow_blend_splits = false
	sun_light.shadow_opacity = 0.86
	sun_light.shadow_bias = 0.028
	sun_light.shadow_normal_bias = 1.15
	sun_light.shadow_blur = 1.05

	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.48, -0.58, 0.66).normalized(), Vector3.UP)
	fill_light.light_color = Color("#4D7AC4")
	fill_light.light_energy = 0.54
	fill_light.shadow_enabled = false

	bounce_light.look_at_from_position(Vector3.ZERO, Vector3(-0.35, 0.62, 0.70).normalized(), Vector3.UP)
	bounce_light.light_color = Color("#F0B268")
	bounce_light.light_energy = 0.26
	bounce_light.shadow_enabled = false

	_configure_golden_sky(env)

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#5476B2")
	env.ambient_light_sky_contribution = 0.54
	env.ambient_light_energy = 0.78

	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#9CBCD4")
	env.fog_light_energy = 0.94
	env.fog_sun_scatter = 0.42
	env.fog_depth_begin = 68.0
	env.fog_depth_end = 265.0
	env.fog_density = 0.26
	env.fog_height = 6.0
	env.fog_height_density = 0.015
	env.fog_sky_affect = 0.12

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 2.5
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.03
	env.adjustment_brightness = 1.00

	env.ssao_enabled = true
	env.ssao_intensity = 1.48
	env.ssao_radius = 0.78
	env.ssao_power = 1.32
	env.ssao_detail = 0.28
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.94

	env.glow_enabled = true
	env.glow_hdr_threshold = 1.08
	env.glow_intensity = 0.28
	env.glow_bloom = 0.06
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
			sky_mat.set_shader_parameter("sky_aqua_horizon", Color("#B6DCE0"))
			sky_mat.set_shader_parameter("sky_peach_mist", Color("#F5D6AA"))
			sky_mat.set_shader_parameter("ground_color", Color("#26464D"))
			sky_mat.set_shader_parameter("cloud_lit_color", Color("#FFF3D8"))
			sky_mat.set_shader_parameter("cloud_mid_color", Color("#ECCFA8"))
			sky_mat.set_shader_parameter("cloud_shadow_color", Color("#7890B2"))
			sky_mat.set_shader_parameter("cloud_coverage", 0.58)
			sky_mat.set_shader_parameter("cloud_drift_speed", 0.003)
			sky_mat.set_shader_parameter("sunbeam_strength", 0.20)
			sky_mat.set_shader_parameter("sunbeam_source_dir", -SUN_RAY_DIR.normalized())
			sky_mat.set_shader_parameter("cam_forward_xz", cam_fwd)
			_last_sky_cam_fwd = cam_fwd
			_golden_sky.sky_material = sky_mat
		else:
			var psky := ProceduralSkyMaterial.new()
			psky.sky_top_color = Color("#0E5EA6")
			psky.sky_horizon_color = Color("#B6DCE0")
			psky.ground_bottom_color = Color("#26464D")
			psky.ground_horizon_color = Color("#F5D6AA")
			_golden_sky.sky_material = psky
		_golden_sky.radiance_size = Sky.RADIANCE_SIZE_32
		_golden_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	target_env.background_mode = Environment.BG_SKY
	target_env.sky = _golden_sky


func _ensure_post_layer() -> void:
	if _post_layer != null and is_instance_valid(_post_layer):
		return
	_post_layer = get_node_or_null("R27PostLayer") as CanvasLayer
	if _post_layer == null:
		_post_layer = CanvasLayer.new()
		_post_layer.name = "R27PostLayer"
		_post_layer.layer = 0
		add_child(_post_layer)

	_post_rect = _post_layer.get_node_or_null("PostGradeRect") as ColorRect
	if _post_rect == null:
		_post_rect = ColorRect.new()
		_post_rect.name = "PostGradeRect"
		_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_post_rect.color = Color.WHITE
		_post_layer.add_child(_post_rect)

	var sh := ResourceLoader.load(POST_GRADE_SHADER_PATH) as Shader
	if sh != null:
		_post_mat = ShaderMaterial.new()
		_post_mat.shader = sh
		_post_rect.material = _post_mat
	_update_post_uniforms()


func _update_post_uniforms() -> void:
	if _post_mat == null:
		return
	_post_mat.set_shader_parameter("tilt_shift_enabled", 1.0 if _tilt_shift_enabled else 0.0)
	_post_mat.set_shader_parameter("grade_enabled", 1.0)
	_post_mat.set_shader_parameter("indoor_blend", clampf(_indoor_blend, 0.0, 1.0))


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
	_indoor_blend = clampf(b, 0.0, 1.0)
	_update_post_uniforms()
	if sun_light != null:
		sun_light.light_energy = lerpf(2.08, 1.32, _indoor_blend)
	if env != null:
		env.ambient_light_energy = lerpf(0.78, 0.48, _indoor_blend)
		env.tonemap_exposure = lerpf(0.96, 1.02, _indoor_blend)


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
	hero_cam.near = 0.2
	hero_cam.far = 780.0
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
# 360-Degree Sculpted Horizon, Terraced Golden Wheat, Canyon Birds & Godrays
# ---------------------------------------------------------------------------
func _first_mesh_aabb(node: Node3D) -> AABB:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			return (cur as MeshInstance3D).mesh.get_aabb()
		for ch in cur.get_children():
			stack.append(ch)
	return AABB()


func _build_sculpted_mountain_fallback(width_x: float, height_y: float, depth_z: float, seed_val: int, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 14
	var rows := 12
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var grid: Array = []
	var ao_grid: Array = []
	for rz in range(rows + 1):
		var row_pts: Array[Vector3] = []
		var row_ao: Array[float] = []
		var vz := (float(rz) / float(rows)) - 0.5
		for cx in range(cols + 1):
			var ux := (float(cx) / float(cols)) - 0.5
			var radial := maxf(absf(ux) * 2.0, absf(vz) * 2.0)
			var ridge1 := maxf(0.0, 1.0 - sqrt((ux * 2.1) * (ux * 2.1) + (vz * 2.2) * (vz * 2.2)))
			var ridge2 := maxf(0.0, 1.0 - sqrt(((ux - 0.22) * 2.6) * ((ux - 0.22) * 2.6) + ((vz + 0.12) * 2.5) * ((vz + 0.12) * 2.5))) * 0.72
			var ridge3 := maxf(0.0, 1.0 - sqrt(((ux + 0.24) * 2.7) * ((ux + 0.24) * 2.7) + ((vz - 0.10) * 2.4) * ((vz - 0.10) * 2.4))) * 0.65
			var base_h := maxf(ridge1, maxf(ridge2, ridge3))
			var crag := 1.0 + sin(ux * 19.0 + float(seed_val)) * 0.12 + cos(vz * 17.0 - float(seed_val)) * 0.10
			var h := clampf(pow(base_h, 1.15) * crag, 0.0, 1.08) * height_y
			if radial >= 0.96:
				h = 0.0
			var jx := rng.randf_range(-0.02, 0.02) * width_x if radial < 0.92 else 0.0
			var jz := rng.randf_range(-0.02, 0.02) * depth_z if radial < 0.92 else 0.0
			row_pts.append(Vector3(ux * width_x + jx, h, vz * depth_z + jz))
			row_ao.append(lerpf(0.52, 1.0, clampf(h / maxf(1.0, height_y), 0.0, 1.0)))
		grid.append(row_pts)
		ao_grid.append(row_ao)

	for rz in range(rows):
		for cx in range(cols):
			var p00 := (grid[rz] as Array)[cx] as Vector3
			var p10 := (grid[rz] as Array)[cx + 1] as Vector3
			var p01 := (grid[rz + 1] as Array)[cx] as Vector3
			var p11 := (grid[rz + 1] as Array)[cx + 1] as Vector3
			var c00 := float((ao_grid[rz] as Array)[cx])
			var c10 := float((ao_grid[rz] as Array)[cx + 1])
			var c01 := float((ao_grid[rz + 1] as Array)[cx])
			var c11 := float((ao_grid[rz + 1] as Array)[cx + 1])

			var n1 := (p01 - p00).cross(p10 - p00).normalized()
			if n1.y < 0.0:
				n1 = -n1
			st.set_normal(n1)
			st.set_color(Color(c00, c00, c00, 1.0))
			st.add_vertex(p00)
			st.set_color(Color(c10, c10, c10, 1.0))
			st.add_vertex(p10)
			st.set_color(Color(c01, c01, c01, 1.0))
			st.add_vertex(p01)

			var n2 := (p11 - p10).cross(p01 - p10).normalized()
			if n2.y < 0.0:
				n2 = -n2
			st.set_normal(n2)
			st.set_color(Color(c10, c10, c10, 1.0))
			st.add_vertex(p10)
			st.set_color(Color(c11, c11, c11, 1.0))
			st.add_vertex(p11)
			st.set_color(Color(c01, c01, c01, 1.0))
			st.add_vertex(p01)

	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_sculpted_wheat_hill_fallback(width_x: float, height_y: float, depth_z: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 14
	var rows := 10
	var grid: Array = []
	var ao_grid: Array = []
	for rz in range(rows + 1):
		var row_pts: Array[Vector3] = []
		var row_ao: Array[float] = []
		var vz := (float(rz) / float(rows)) - 0.5
		for cx in range(cols + 1):
			var ux := (float(cx) / float(cols)) - 0.5
			# Slopes upward toward West (-X), forming 3 curved agricultural terrace benches
			var west_t: float = clampf((0.5 - ux) * 1.05 - absf(vz) * 0.25, 0.0, 1.0)
			var raw_step: float = west_t * 3.0
			var step_i: float = floorf(raw_step)
			var step_f: float = raw_step - step_i
			var stepped: float = (step_i + smoothstep(0.0, 0.28, step_f)) / 3.0
			var skirt: float = 1.0 - smoothstep(0.36, 0.50, absf(vz))
			var h: float = stepped * height_y * skirt
			if ux >= 0.48 or absf(vz) >= 0.49:
				h = 0.0
			row_pts.append(Vector3(ux * width_x, h, vz * depth_z))
			row_ao.append(lerpf(0.65, 1.0, clampf(h / maxf(1.0, height_y), 0.0, 1.0)))
		grid.append(row_pts)
		ao_grid.append(row_ao)

	for rz in range(rows):
		for cx in range(cols):
			var p00 := (grid[rz] as Array)[cx] as Vector3
			var p10 := (grid[rz] as Array)[cx + 1] as Vector3
			var p01 := (grid[rz + 1] as Array)[cx] as Vector3
			var p11 := (grid[rz + 1] as Array)[cx + 1] as Vector3
			var c00 := float((ao_grid[rz] as Array)[cx])
			var c10 := float((ao_grid[rz] as Array)[cx + 1])
			var c01 := float((ao_grid[rz + 1] as Array)[cx])
			var c11 := float((ao_grid[rz + 1] as Array)[cx + 1])
			var n1 := (p01 - p00).cross(p10 - p00).normalized()
			if n1.y < 0.0:
				n1 = -n1
			st.set_normal(n1)
			st.set_color(Color(c00, c00, c00, 1.0))
			st.add_vertex(p00)
			st.set_color(Color(c10, c10, c10, 1.0))
			st.add_vertex(p10)
			st.set_color(Color(c01, c01, c01, 1.0))
			st.add_vertex(p01)
			var n2 := (p11 - p10).cross(p01 - p10).normalized()
			if n2.y < 0.0:
				n2 = -n2
			st.set_normal(n2)
			st.set_color(Color(c10, c10, c10, 1.0))
			st.add_vertex(p10)
			st.set_color(Color(c11, c11, c11, 1.0))
			st.add_vertex(p11)
			st.set_color(Color(c01, c01, c01, 1.0))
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
	seed_val: int
) -> Node3D:
	if mats.has_r27_glb(glb_file):
		var probe := mats.load_r27_glb_scene(glb_file)
		if probe != null:
			var aabb := _first_mesh_aabb(probe)
			probe.free()
			if aabb.size.y >= 1.5 and aabb.size.x >= 1.0 and aabb.size.z >= 1.0:
				var sv := Vector3(
					target_size.x / aabb.size.x,
					target_size.y / aabb.size.y,
					target_size.z / aabb.size.z
				)
				return mats.add_r27_glb_instance(
					parent, pname, glb_file, pos, sv, yaw_deg,
					{"_all": mat}, false, false
				)

	var mi := MeshInstance3D.new()
	mi.name = pname
	if fallback_kind == "wheat":
		mi.mesh = _build_sculpted_wheat_hill_fallback(target_size.x, target_size.y, target_size.z, mat)
	else:
		mi.mesh = _build_sculpted_mountain_fallback(target_size.x, target_size.y, target_size.z, seed_val, mat)
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats.mark_no_batch(mi)
	return mi


func _sample_node_surface_y(root: Node3D, world_x: float, world_z: float) -> float:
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

	# 1. Deep underwater seabed strictly below outer ocean & riverbeds (-5.5m < water -0.55m)
	var vf := MeshInstance3D.new()
	vf.name = "ExtendedValleyFloor"
	var vf_mesh := PlaneMesh.new()
	vf_mesh.size = Vector2(1280.0, 1280.0)
	vf.mesh = vf_mesh
	vf.material_override = mats.get_world_mat("water_stone_moss", Vector2(128.0, 128.0), Color("#1A2F36"), false, false)
	vf.position = Vector3(0.0, -5.5, 0.0)
	vf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vf.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_backdrop_root.add_child(vf)
	mats.mark_no_batch(vf)

	# 1b. Seamless Outer Horizon Emerald Sea surrounding Tier 0 rivers ([-200..320, -150..323]) at exact Y = -0.55
	_sea_mats.clear()
	var outer_sea_panels := [
		["OuterSea_South", Vector3(   0.0, -0.55,  391.5), Vector2(920.0, 137.0)],
		["OuterSea_North", Vector3(   0.0, -0.55, -305.0), Vector2(920.0, 310.0)],
		["OuterSea_West",  Vector3(-330.0, -0.55,   86.5), Vector2(260.0, 473.0)],
		["OuterSea_East",  Vector3( 390.0, -0.55,   86.5), Vector2(140.0, 473.0)],
	]
	for osp in outer_sea_panels:
		var oa := osp as Array
		var sp_mi := MeshInstance3D.new()
		sp_mi.name = str(oa[0])
		var sp_pm := PlaneMesh.new()
		sp_pm.size = oa[2] as Vector2
		sp_mi.mesh = sp_pm
		var smat := mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 16.0, 0.0, 0.96)
		_sea_mats.append(smat)
		sp_mi.material_override = smat
		sp_mi.position = oa[1] as Vector3
		sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_backdrop_root.add_child(sp_mi)
		mats.mark_no_batch(sp_mi)

	# 2. West Canyon Terraced Golden Wheat Hillsides (sculpted organic benches, zero cubes!)
	var wheat_hill_mat := mats.get_triplanar_cliff_mat(
		0.45, Color("#88725C"), Color("#BC9E4A"), 0.4, 0.06, Color("#9CBCD4"), 0.16, 0.0
	)
	var wheat_hills: Array[Node3D] = []
	var wh_specs := [
		["WestWheatHill_South", Vector3(-124.0, -0.8, 12.0),  Vector3(46.0, 14.0, 34.0),  10.0],
		["WestWheatHill_North", Vector3(-130.0,  1.2, -16.0), Vector3(52.0, 17.5, 38.0), -8.0],
		["WestWheatHill_Back",  Vector3(-158.0,  2.5, -4.0),  Vector3(54.0, 21.0, 44.0),  4.0],
	]
	for ws in wh_specs:
		var wsa := ws as Array
		var hn := _spawn_sculpted_terrain_piece(
			mats, _backdrop_root, str(wsa[0]), "wheat_hill_slope.glb",
			wsa[1] as Vector3, wsa[2] as Vector3, float(wsa[3]), wheat_hill_mat, "wheat", 811
		)
		wheat_hills.append(hn)

	# 3. 360-Degree Sculpted Misty Mountain Horizon Ring (organic procedural ridged alpine rock, ZERO bricks!)
	var mtn_near_mat := mats.get_triplanar_cliff_mat(
		0.56, Color("#7D736A"), Color("#6B7D56"), 0.8, 0.14, Color("#6E8AA8"), 0.10, 1.0
	)
	var mtn_mid_mat := mats.get_triplanar_cliff_mat(
		0.58, Color("#637D96"), Color("#58756C"), 0.8, 0.28, Color("#6E8AA8"), 0.08, 1.0
	)
	var mtn_far_mat := mats.get_triplanar_cliff_mat(
		0.60, Color("#56728C"), Color("#516C68"), 0.8, 0.42, Color("#6E8AA8"), 0.07, 1.0
	)

	var ridge_specs := [
		["mountain_ridge_c.glb", Vector3(  74.0, -2.0,  -12.0), Vector3( 62.0,  42.0,  66.0), -18.0, mtn_near_mat],
		["mountain_peak_b.glb",  Vector3(  68.0, -2.0,  -62.0), Vector3( 66.0,  52.0,  58.0),  12.0, mtn_near_mat],
		["mountain_peak_a.glb",  Vector3( -72.0, -2.0,  -78.0), Vector3( 72.0,  54.0,  58.0), -14.0, mtn_near_mat],
		["mountain_ridge_c.glb", Vector3(   4.0, -2.5, -148.0), Vector3(135.0,  72.0,  72.0),   4.0, mtn_mid_mat],
		["mountain_peak_a.glb",  Vector3(-195.0, -3.5, -135.0), Vector3(130.0,  78.0,  96.0),  22.0, mtn_far_mat],
		["mountain_peak_b.glb",  Vector3(-118.0, -3.5, -225.0), Vector3(145.0,  94.0, 102.0), -14.0, mtn_far_mat],
		["mountain_ridge_c.glb", Vector3( -12.0, -3.5, -262.0), Vector3(175.0, 105.0, 108.0),   6.0, mtn_far_mat],
		["mountain_peak_a.glb",  Vector3( 112.0, -3.5, -228.0), Vector3(150.0,  92.0, 100.0),  26.0, mtn_far_mat],
		["mountain_peak_b.glb",  Vector3( 202.0, -3.5, -142.0), Vector3(138.0,  80.0,  98.0), -18.0, mtn_far_mat],
		["mountain_ridge_c.glb", Vector3( 228.0, -3.5,  -12.0), Vector3(135.0,  68.0, 105.0),  82.0, mtn_far_mat],
		["mountain_peak_b.glb",  Vector3( 195.0, -3.5,  140.0), Vector3(145.0,  62.0,  98.0),  18.0, mtn_far_mat],
		["mountain_ridge_c.glb", Vector3(  48.0, -3.5,  242.0), Vector3(175.0,  58.0,  96.0),  -6.0, mtn_far_mat],
		["mountain_peak_a.glb",  Vector3(-112.0, -3.5,  228.0), Vector3(165.0,  62.0,  98.0),  15.0, mtn_far_mat],
		["mountain_ridge_c.glb", Vector3(-228.0, -3.5,   52.0), Vector3(140.0,  66.0, 105.0),  96.0, mtn_far_mat],
	]
	for ri in range(ridge_specs.size()):
		var rs := ridge_specs[ri] as Array
		_spawn_sculpted_terrain_piece(
			mats, _backdrop_root, "MountainPeak360_%d" % ri, str(rs[0]),
			rs[1] as Vector3, rs[2] as Vector3, float(rs[3]), rs[4] as Material,
			"mountain", 1200 + ri * 37
		)

	# 4. West Hillside Golden Swaying Wheat Field (420 crossed golden wheat blades)
	_build_west_wheat_field(wheat_hills)

	# 5. Circling Canyon Birds (18 silhouettes gliding over gorge & +46m Windmill like S6)
	_build_circling_birds()

	# 6. Six Dramatic Canyon Volumetric God-Ray Shafts (add_godray_beam)
	_build_canyon_godrays(mats)


func _build_west_wheat_field(wheat_hills: Array[Node3D]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 27042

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
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform float u_anim_time = -1.0;
void vertex() {
	float t = (u_anim_time >= 0.0) ? u_anim_time : TIME;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float top_w = 1.0 - UV.y;
	float gust = sin(t * 2.1 + wp.x * 0.24 + wp.z * 0.18) * 0.16 + cos(t * 3.4 - wp.x * 0.45) * 0.07;
	VERTEX.x += gust * top_w;
	VERTEX.z += gust * 0.45 * top_w;
}
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float tip = 1.0 - UV.y;
	float stalk = step(0.18, fract(UV.x * 4.0));
	// Linear-space golden ochre (#B98B32 .. #D8AE4E) -> zero HDR white speckles
	vec3 root_col = vec3(0.20, 0.12, 0.025);
	vec3 mid_col = vec3(0.46, 0.27, 0.045);
	vec3 tip_col = vec3(0.66, 0.41, 0.085);
	vec3 col = mix(root_col, mid_col, smoothstep(0.0, 0.45, tip));
	col = mix(col, tip_col, smoothstep(0.45, 0.95, tip)) * mix(0.80, 1.00, stalk);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.04;
	BACKLIGHT = col * 0.14;
}
"""
	_wheat_mat = ShaderMaterial.new()
	_wheat_mat.shader = sh
	if wheat_mesh != null and wheat_mesh.get_surface_count() > 0:
		wheat_mesh.surface_set_material(0, _wheat_mat)

	var transforms: Array[Transform3D] = []
	for _i in range(440):
		var wx := rng.randf_range(-162.0, -104.0)
		var wz := rng.randf_range(-34.0, 26.0)
		var best_y := -1000.0
		for hn in wheat_hills:
			var hy := _sample_node_surface_y(hn, wx, wz)
			if hy > best_y:
				best_y = hy
		if best_y < 1.0:
			continue
		var yaw := rng.randf_range(0.0, TAU)
		var sc := rng.randf_range(0.82, 1.24)
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.82, 1.12), sc))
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
	# Sleek swept V-wing gull silhouette (~0.55x scale vs old black triangles)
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

	var bird_count := 18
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
	rng.seed = 27180
	_bird_data.clear()
	for i in range(bird_count):
		var over_windmill := (i < 10)
		var center := Vector3(0.0, 68.0, -82.0) if over_windmill else Vector3(-42.0, 38.0, 20.0)
		_bird_data.append({
			"center": center + Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(-6.0, 9.0), rng.randf_range(-8.0, 8.0)),
			"rx": rng.randf_range(16.0, 34.0),
			"rz": rng.randf_range(12.0, 26.0),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.18, 0.34) * (1.0 if (i % 2 == 0) else -1.0),
			"scale": rng.randf_range(0.48, 0.68),
			"bob_amp": rng.randf_range(0.8, 2.2),
		})


func _build_canyon_godrays(mats: R27Mats) -> void:
	var ray_dir := SUN_RAY_DIR.normalized()
	_godray_mats.clear()
	var beams := [
		["GodRay_BridgeGorge",      Vector3(-72.0, 40.0,  48.0), 44.0, 3.2, 8.5, 0.16],
		["GodRay_HarborWaterwheel", Vector3(-42.0, 26.0,  76.0), 34.0, 2.6, 7.2, 0.17],
		["GodRay_WaterfallPlunge",  Vector3( 16.0, 30.0,  74.0), 34.0, 2.4, 6.8, 0.14],
		["GodRay_ArcadeMarket",     Vector3(-20.0, 44.0,  24.0), 30.0, 2.5, 6.4, 0.15],
		["GodRay_FountainPlaza",    Vector3(-22.0, 48.0,   4.0), 32.0, 2.8, 7.5, 0.15],
		["GodRay_WindmillSummit",   Vector3(-26.0, 78.0, -62.0), 42.0, 3.6, 9.5, 0.17],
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
# Floating Golden Dust Motes & Windbell Petals Across All 4 Vertical Tiers
# ---------------------------------------------------------------------------
func _build_dust_and_petals() -> void:
	if _dust_mmi != null and is_instance_valid(_dust_mmi):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 27027

	var tier_boxes := [
		[Vector3(-36.0, 1.0, 48.0),  Vector3(36.0, 8.5, 76.0)],
		[Vector3(-54.0, 13.0, 22.0), Vector3(36.0, 21.0, 46.0)],
		[Vector3(-28.0, 25.0, -38.0),Vector3(28.0, 34.0, 20.0)],
		[Vector3(-18.0, 35.0, -88.0),Vector3(30.0, 56.0, -46.0)],
	]

	var dust_count := 200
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

	var petal_count := 68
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
		"fog_density": env.fog_density if env != null else 0.0,
		"fog_height": env.fog_height if env != null else 0.0,
		"wheat_instances": _wheat_mmi.multimesh.instance_count if (_wheat_mmi != null and _wheat_mmi.multimesh != null) else 0,
		"bird_instances": _bird_mmi.multimesh.instance_count if (_bird_mmi != null and _bird_mmi.multimesh != null) else 0,
		"godray_count": _godray_mats.size(),
	}
