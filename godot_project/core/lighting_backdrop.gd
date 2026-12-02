extends RefCounted

## Core Horizon Backdrop Builder (continental plains, south-only ocean, sculpted hills/peaks/islands,
## circling gulls, volumetric god-rays, and tier dust/petals).
## Owned by `LightingRig` (`res://core/lighting_rig.gd`); omits `class_name` to prevent cyclic preloads.

const SKY_RAY_DIR: Vector3 = Vector3(0.62, -0.34, -0.71)
const WHEAT_SWAY_SHADER: Shader = preload("res://shaders/round28_expanded_city/r28_wheat_sway.gdshader")
const ALPINE_MOUNTAIN_SHADER_PATH: String = "res://shaders/round28_expanded_city/r28_mountain_alpine.gdshader"
const HORIZON_WATER_SHADER_PATH: String = "res://shaders/round28_expanded_city/r28_water_horizon.gdshader"
const R28_MESH_DIR: String = "res://assets/round28_expanded_city/meshes"
const R40_WEST_CLEARANCE_MAX_X: float = -385.0

var _rig: Node3D = null
var _r41_alpine_mtn_shader: Shader = null
var _r41_hill_shader: Shader = null


func _init(rig: Node3D = null) -> void:
	_rig = rig


func _ensure_r41_alpine_mtn_shader() -> Shader:
	if _r41_alpine_mtn_shader != null:
		return _r41_alpine_mtn_shader
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec3 pine_shadow_color : source_color = vec3(0.080, 0.165, 0.105);
uniform vec3 pine_forest_color : source_color = vec3(0.175, 0.305, 0.155);
uniform vec3 olive_ridge_color : source_color = vec3(0.325, 0.415, 0.205);

uniform vec3 cliff_shadow_color : source_color = vec3(0.185, 0.235, 0.325);
uniform vec3 limestone_mid_color : source_color = vec3(0.515, 0.460, 0.390);
uniform vec3 limestone_sun_color : source_color = vec3(0.735, 0.640, 0.495);
uniform vec3 snow_crest_color : source_color = vec3(0.895, 0.905, 0.920);

uniform vec3 horizon_cool_mist : source_color = vec3(0.550, 0.720, 0.855);
uniform vec3 horizon_warm_mist : source_color = vec3(0.865, 0.795, 0.675);

uniform float forest_max_y : hint_range(12.0, 48.0) = 32.0;
uniform float snow_min_y : hint_range(36.0, 80.0) = 56.0;
uniform float fog_start_dist : hint_range(120.0, 500.0) = 240.0;
uniform float fog_end_dist : hint_range(350.0, 1200.0) = 680.0;
uniform float max_horizon_fog : hint_range(0.0, 0.92) = 0.55;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.82;
uniform vec3 sun_dir_world = vec3(0.62, -0.34, -0.71);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_vert_col;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 37.91);
	return fract(p.x * p.y);
}

vec3 noise2g(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	float k1 = b - a;
	float k2 = c - a;
	float k3 = a - b - c + d;
	return vec3(
		a + k1 * u.x + k2 * u.y + k3 * u.x * u.y,
		du.x * (k1 + k3 * u.y),
		du.y * (k2 + k3 * u.x)
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_vert_col = COLOR;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 sun_to_sky = normalize(-sun_dir_world);

	// Multi-scale domain-warped limestone strata, shadowed ridge crags & erosion gullies
	vec3 g_macro = noise2g(v_world_pos.xz * 0.022 + vec2(v_world_pos.y * 0.010, -v_world_pos.y * 0.008));
	vec2 warp_xz = v_world_pos.xz + vec2(g_macro.y, g_macro.z) * 16.0;
	vec3 g_mid = noise2g(vec2(warp_xz.x * 0.058 + warp_xz.y * 0.032, v_world_pos.y * 0.044) + vec2(7.3, 19.1));
	vec3 g_fine = noise2g(vec2(warp_xz.x - warp_xz.y, v_world_pos.y * 0.72) * 0.145 + vec2(3.1, 11.7));
	vec3 g_crag = noise2g(vec2(warp_xz.x * 0.24 + v_world_pos.y * 0.14, warp_xz.y * 0.22 - v_world_pos.y * 0.11));

	float ridge1 = 1.0 - abs(g_macro.x * 2.0 - 1.0);
	float ridge2 = 1.0 - abs(g_mid.x * 2.0 - 1.0);
	float ridge3 = 1.0 - abs(g_fine.x * 2.0 - 1.0);
	float crag = ridge1 * 0.36 + ridge2 * 0.34 + ridge3 * 0.20 + (1.0 - abs(g_crag.x * 2.0 - 1.0)) * 0.10;

	// Tilted sedimentary limestone strata beds (sharp weathered rock ribs without flat horizontal stripes)
	float strata_coord = v_world_pos.y * 0.20 + (v_world_pos.x * 0.052 - v_world_pos.z * 0.042) + (g_macro.x - 0.5) * 3.6 + (g_mid.x - 0.5) * 1.4;
	float strata = clamp(0.5 + 0.34 * sin(strata_coord * 2.2) + 0.16 * sin(strata_coord * 5.4 + g_fine.x * 2.2), 0.0, 1.0);
	float strata_ledge = smoothstep(0.42, 0.86, strata);

	// Crisp sculpted rock normal perturbation giving peaks real chiseled limestone relief
	vec3 rock_n_pert = vec3(
		(g_macro.y * 0.52 + g_mid.y * 0.54 + g_fine.y * 0.42 + g_crag.y * 0.26),
		(crag - 0.5) * 0.54 + (strata - 0.5) * 0.34,
		(g_macro.z * 0.52 + g_mid.z * 0.54 + g_fine.z * 0.42 + g_crag.z * 0.26)
	) * 0.72;
	vec3 world_n = normalize(mix(wn, normalize(wn + rock_n_pert), 0.86));

	float sun_lit = smoothstep(0.10, 0.90, clamp(dot(world_n, sun_to_sky) * 0.5 + 0.5, 0.0, 1.0));
	float rock_t = clamp(crag * 0.48 + strata_ledge * 0.28 + g_fine.x * 0.14 + g_crag.x * 0.10, 0.0, 1.0);
	vec3 rock_col = mix(cliff_shadow_color, limestone_mid_color, smoothstep(0.16, 0.62, rock_t));
	rock_col = mix(rock_col, limestone_sun_color, smoothstep(0.44, 0.90, rock_t * 0.54 + sun_lit * 0.46));
	// Deep shadowed ridge crags & erosion ravines
	float gully_shadow = smoothstep(0.62, 0.14, ridge2 * 0.64 + ridge3 * 0.36) * (1.0 - abs(wn.y) * 0.68) * (0.50 + 0.50 * g_mid.x);
	float lee_shadow = smoothstep(0.45, 0.05, sun_lit) * 0.24;
	rock_col *= mix(1.0, 0.56, clamp(gully_shadow * 0.82 + lee_shadow, 0.0, 1.0));

	// Warm olive-pine foothill texture variation mottled by rocky limestone spurs
	float forest_alt = 1.0 - smoothstep(forest_max_y - 10.0 + g_macro.x * 8.5, forest_max_y + 7.5 + g_mid.x * 6.5, v_world_pos.y);
	float forest_slope = smoothstep(0.28, 0.60, wn.y + (g_mid.x - 0.5) * 0.36);
	float forest_mask = clamp(forest_alt * forest_slope, 0.0, 1.0);
	vec3 pine_col = mix(pine_shadow_color, pine_forest_color, smoothstep(0.18, 0.76, g_mid.x * 0.50 + g_fine.x * 0.50));
	pine_col = mix(pine_col, olive_ridge_color, smoothstep(0.44, 0.86, sun_lit * 0.48 + g_macro.x * 0.34 + g_crag.x * 0.18) * 0.78);
	vec3 col = mix(rock_col, pine_col, forest_mask);

	// Natural snow-ridge transitions on high sheltered ledges & windward couloirs (rock ribs stay bold!)
	float snow_alt = smoothstep(snow_min_y + 4.0 + g_mid.x * 7.5, snow_min_y + 28.0 + g_macro.x * 8.0, v_world_pos.y);
	float snow_shelf = smoothstep(0.56, 0.84, wn.y + (strata - 0.5) * 0.26 + (ridge1 - 0.5) * 0.22);
	float couloir = smoothstep(0.68, 0.94, ridge2 * 0.6 + ridge3 * 0.4) * smoothstep(snow_min_y + 2.0, snow_min_y + 18.0, v_world_pos.y);
	float snow_mask = clamp(max(snow_alt * snow_shelf, couloir * 0.42), 0.0, 0.58);
	vec3 snow_lit_col = mix(vec3(0.68, 0.76, 0.84), snow_crest_color, sun_lit);
	col = mix(col, snow_lit_col, snow_mask);

	// Honor baked vertex crevice AO softly without mud
	col *= mix(vec3(1.0), v_vert_col.rgb, ao_strength * 0.82);

	// Restrained aerial haze so world fog softens depth without turning peaks into pale grey cones
	vec3 view_from_cam = v_world_pos - CAMERA_POSITION_WORLD;
	float cam_dist = length(view_from_cam);
	vec3 view_dir_xz = normalize(vec3(view_from_cam.x, 0.0, view_from_cam.z) + vec3(0.0001));
	float sun_align = clamp(dot(view_dir_xz, normalize(vec3(sun_to_sky.x, 0.0, sun_to_sky.z) + vec3(0.0001))) * 0.5 + 0.5, 0.0, 1.0);
	float dist_fog = smoothstep(fog_start_dist, fog_end_dist, cam_dist);
	float base_veil = (1.0 - smoothstep(0.0, 18.0, v_world_pos.y)) * smoothstep(260.0, 520.0, cam_dist);
	float fog_mix = clamp(max(dist_fog * max_horizon_fog * 0.18, base_veil * 0.16), 0.0, 0.20);

	vec3 mist_col = mix(horizon_cool_mist, horizon_warm_mist, pow(sun_align, 1.35) * 0.68 + base_veil * 0.12);
	col = mix(col, mist_col, fog_mix);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.78, snow_mask * (1.0 - fog_mix));
	METALLIC = 0.0;
	SPECULAR = mix(0.14, 0.05, fog_mix);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(world_n, wn, forest_mask * 0.30), 0.0)).xyz);
	RIM = 0.10 * smoothstep(0.35, 0.88, sun_lit) * (1.0 - fog_mix * 0.5);
	RIM_TINT = 0.55;
	EMISSION = mist_col * (fog_mix * 0.025);
}
"""
	_r41_alpine_mtn_shader = sh
	return _r41_alpine_mtn_shader


func _ensure_r41_hill_shader() -> Shader:
	if _r41_hill_shader != null:
		return _r41_hill_shader
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_deep_color : source_color = vec3(0.185, 0.320, 0.145);
uniform vec3 grass_sun_color : source_color = vec3(0.365, 0.505, 0.215);
uniform vec3 wheat_sun_color : source_color = vec3(0.680, 0.555, 0.245);
uniform vec3 rock_color : source_color = vec3(0.510, 0.465, 0.395);
uniform vec3 rock_shadow_color : source_color = vec3(0.315, 0.330, 0.345);
uniform vec3 mist_color : source_color = vec3(0.660, 0.780, 0.840);
uniform float is_wheat = 0.0;
uniform float mist_amount : hint_range(0.0, 0.5) = 0.16;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 37.91);
	return fract(p.x * p.y);
}

vec3 noise2g(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	float k1 = b - a;
	float k2 = c - a;
	float k3 = a - b - c + d;
	return vec3(
		a + k1 * u.x + k2 * u.y + k3 * u.x * u.y,
		du.x * (k1 + k3 * u.y),
		du.y * (k2 + k3 * u.x)
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 gm = noise2g(v_world_pos.xz * 0.020);
	vec3 gd = noise2g(v_world_pos.xz * 0.072 + vec2(11.3, 5.7));
	vec3 gf = noise2g(v_world_pos.xz * 0.175 + vec2(3.9, 17.4));
	vec3 g_micro = noise2g(v_world_pos.xz * 0.42 + vec2(19.1, 2.7));
	float ridge = 1.0 - abs(gm.x * 2.0 - 1.0);

	// Mottled Mediterranean olive-pine woods, sun-dappled meadows & limestone outcrops (zero flat plastic green or faceted hills)
	float copse_patch = smoothstep(0.34, 0.78, gm.x * 0.52 + gd.x * 0.48);
	float meadow_var = clamp(gd.x * 0.46 + gf.x * 0.30 + g_micro.x * 0.14 + ridge * 0.10, 0.0, 1.0);
	vec3 lit_turf = mix(grass_sun_color, wheat_sun_color, clamp(is_wheat * 0.82 + smoothstep(0.48, 0.90, gm.x * 0.65 + gd.x * 0.35) * 0.34, 0.0, 1.0));
	vec3 deep_olive = mix(grass_deep_color, vec3(0.115, 0.230, 0.115), smoothstep(0.40, 0.88, gf.x * 0.6 + g_micro.x * 0.4));
	vec3 turf_col = mix(deep_olive, lit_turf, meadow_var);
	turf_col = mix(turf_col, deep_olive * 0.88, copse_patch * 0.60 * (1.0 - is_wheat * 0.55));

	// Limestone rock outcrops on steeper slopes & weathered hill spurs
	float rock_mask = clamp(smoothstep(0.92, 0.58, wn.y + (gm.x - 0.5) * 0.26 + (gd.x - 0.5) * 0.14), 0.0, 0.92);
	float strata_r = smoothstep(0.18, 0.82, gd.x * 0.45 + ridge * 0.25 + gf.x * 0.20 + g_micro.x * 0.10);
	vec3 stone_col = mix(rock_shadow_color, rock_color, strata_r);
	vec3 col = mix(turf_col, stone_col, rock_mask);

	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float dist_haze = smoothstep(200.0, 580.0, cam_dist) * mist_amount;
	col = mix(col, mist_color, dist_haze);

	vec3 n_pert = vec3(
		gm.y * 0.22 + gd.y * 0.34 + gf.y * 0.24 + g_micro.y * 0.14,
		(gd.x - 0.5) * 0.24 + (g_micro.x - 0.5) * 0.12,
		gm.z * 0.22 + gd.z * 0.34 + gf.z * 0.24 + g_micro.z * 0.14
	);
	vec3 world_n = normalize(wn + n_pert * mix(0.48, 0.68, rock_mask));

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.86, rock_mask);
	METALLIC = 0.0;
	SPECULAR = 0.08;
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
}
"""
	_r41_hill_shader = sh
	return _r41_hill_shader


func _make_mediterranean_hill_mat(is_wheat: bool, mist_amt: float = 0.16) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _ensure_r41_hill_shader()
	sm.set_shader_parameter("is_wheat", 1.0 if is_wheat else 0.0)
	sm.set_shader_parameter("mist_amount", mist_amt)
	return sm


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
	_mats: Materials,
	fog_start: float,
	fog_end: float,
	max_fog: float,
	forest_max_y: float = 32.0,
	snow_min_y: float = 56.0
) -> Material:
	var sh := _ensure_r41_alpine_mtn_shader()
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("sun_dir_world", SKY_RAY_DIR.normalized())
	sm.set_shader_parameter("fog_start_dist", fog_start)
	sm.set_shader_parameter("fog_end_dist", fog_end)
	sm.set_shader_parameter("max_horizon_fog", max_fog)
	sm.set_shader_parameter("forest_max_y", forest_max_y)
	sm.set_shader_parameter("snow_min_y", snow_min_y)
	return sm


func _make_horizon_water_mat(mats: Materials) -> ShaderMaterial:
	var sh := ResourceLoader.load(HORIZON_WATER_SHADER_PATH) as Shader
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("sun_dir_world", SKY_RAY_DIR.normalized())
		sm.set_shader_parameter("pixel_density", 16.0)
		sm.set_shader_parameter("flow_dir", Vector2(0.0, 1.0))
		sm.set_shader_parameter("flow_speed", 0.85)
		sm.set_shader_parameter("foam_depth", 0.36)
		sm.set_shader_parameter("water_alpha", 0.96)
		sm.set_shader_parameter("mist_start_radius", 380.0)
		sm.set_shader_parameter("mist_end_radius", 1150.0)
		return sm
	return mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 16.0, 0.0, 0.96)


func _build_smooth_grid_mesh(grid: Array, cols: int, rows: int, mat: Material, with_color: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := cols + 1
	for rz in range(rows + 1):
		for cx in range(cols + 1):
			st.set_smooth_group(0)
			if with_color:
				st.set_color(Color.WHITE)
			st.set_uv(Vector2(float(cx) / float(cols), float(rz) / float(rows)))
			st.add_vertex(grid[rz][cx] as Vector3)
	for rz in range(rows):
		for cx in range(cols):
			var i00 := rz * stride + cx
			var i10 := i00 + 1
			var i01 := (rz + 1) * stride + cx
			var i11 := i01 + 1
			st.add_index(i00); st.add_index(i10); st.add_index(i01)
			st.add_index(i10); st.add_index(i11); st.add_index(i01)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_sculpted_mountain_fallback(width_x: float, height_y: float, depth_z: float, seed_val: int, mat: Material) -> ArrayMesh:
	var cols := 28
	var rows := 24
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

	return _build_smooth_grid_mesh(grid, cols, rows, mat, true)


func _build_sculpted_wheat_hill_fallback(width_x: float, height_y: float, depth_z: float, mat: Material) -> ArrayMesh:
	var cols := 28
	var rows := 24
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

	return _build_smooth_grid_mesh(grid, cols, rows, mat, false)


func _spawn_sculpted_terrain_piece(
	mats: Materials,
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

func _continental_coast_z(x: float) -> float:
	var ax: float = absf(x)
	if ax <= 138.0:
		return ax * 0.56 - 12.0
	return clampf(65.28 + pow((ax - 138.0) / 220.0, 1.32) * 140.0, 65.28, 350.0)


func _build_south_only_sea_mesh(mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_sea: float = -0.70
	var rings: Array[float] = [155.00, 240.0, 480.0, 920.0, 1620.0]
	var ang_segs: int = 44
	var ang0_deg: float = 12.0
	var ang1_deg: float = 168.0

	for ri: int in range(rings.size() - 1):
		var r0: float = rings[ri]
		var r1: float = rings[ri + 1]
		for si: int in range(ang_segs):
			var a0: float = deg_to_rad(lerpf(ang0_deg, ang1_deg, float(si) / float(ang_segs)))
			var a1: float = deg_to_rad(lerpf(ang0_deg, ang1_deg, float(si + 1) / float(ang_segs)))
			var mid_a: float = (a0 + a1) * 0.5
			var mid_r: float = (r0 + r1) * 0.5
			var mid_x: float = cos(mid_a) * mid_r
			var mid_z: float = sin(mid_a) * mid_r
			if mid_z < 48.0:
				continue
			if mid_r < 160.2 and (rad_to_deg(mid_a) < 32.0 or rad_to_deg(mid_a) > 148.0):
				continue
			if mid_z < _continental_coast_z(mid_x) - 6.0:
				continue
			var p00: Vector3 = Vector3(cos(a0) * r0, y_sea, sin(a0) * r0)
			var p10: Vector3 = Vector3(cos(a0) * r1, y_sea, sin(a0) * r1)
			var p11: Vector3 = Vector3(cos(a1) * r1, y_sea, sin(a1) * r1)
			var p01: Vector3 = Vector3(cos(a1) * r0, y_sea, sin(a1) * r0)
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p00.x * 0.02, p00.z * 0.02)); st.add_vertex(p00)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p10.x * 0.02, p10.z * 0.02)); st.add_vertex(p10)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p11.x * 0.02, p11.z * 0.02)); st.add_vertex(p11)
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p00.x * 0.02, p00.z * 0.02)); st.add_vertex(p00)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p11.x * 0.02, p11.z * 0.02)); st.add_vertex(p11)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p01.x * 0.02, p01.z * 0.02)); st.add_vertex(p01)

	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _continental_y(x: float, z: float) -> float:
	var r: float = sqrt(x * x + z * z)
	var undul: float = sin(x * 0.0085 + z * 0.0065) * 2.8 + cos(x * 0.0055 - z * 0.0105) * 2.1
	var outer_hill: float = clampf((r - 280.0) / 800.0, 0.0, 1.0) * 18.0 + pow(clampf((r - 450.0) / 1000.0, 0.0, 1.0), 1.35) * 16.0
	var north_lift: float = (1.0 - smoothstep(-470.0, -170.0, z)) * (25.58 - 8.62)

	var clear_town: float = smoothstep(162.0, 215.0, r)
	var ew_out: float = maxf(0.0, maxf(absf(z) - 44.0, absf(x) - 368.0))
	var clear_ew: float = smoothstep(0.0, 52.0, ew_out)
	var ngate_out: float = maxf(0.0, maxf(absf(x) - 32.0, maxf(-646.0 - z, z - (-458.0))))
	var clear_ngate: float = smoothstep(0.0, 52.0, ngate_out)

	var hill_amt: float = maxf(0.0, outer_hill + undul * 0.70 + 2.4) * clear_town * clear_ew * clear_ngate
	var y: float = 8.62 + north_lift + hill_amt

	# Strictly keep continental ground beneath R34 East Brook (7.20m) & R37 Highlands LakeBed (9.80m)
	if absf(x) < 126.0 and z > -464.0 and z < -140.0:
		var t_x: float = smoothstep(92.0, 126.0, absf(x))
		var ceiling_y: float = 5.80 if z > -294.0 else lerpf(7.60, 25.58, 1.0 - smoothstep(-464.0, -445.0, z))
		y = lerpf(minf(y, ceiling_y), y, t_x)

	var cz: float = _continental_coast_z(x)
	if z > cz - 18.0:
		var t_coast: float = smoothstep(cz - 18.0, cz + 4.0, z)
		y = lerpf(y, -2.45, t_coast)
	return y


func _is_bay_or_city_cell(x0: float, x1: float, z0: float, z1: float) -> bool:
	var corners: Array[Vector2] = [
		Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1),
	]
	var all_in_city: bool = true
	var all_in_sea: bool = true
	for c: Vector2 in corners:
		if c.length() >= 146.0:
			all_in_city = false
		if c.y <= _continental_coast_z(c.x) + 12.0:
			all_in_sea = false
	return all_in_city or all_in_sea


func _build_continental_plains_mesh(mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step: float = 20.0
	var min_x: float = -1640.0
	var max_x: float = 1640.0
	var min_z: float = -1640.0
	var max_z: float = 380.0
	var nx: int = int(round((max_x - min_x) / step))
	var nz: int = int(round((max_z - min_z) / step))
	var vert_map: Dictionary = {}
	var next_vi: int = 0

	for ix: int in range(nx):
		var x0: float = min_x + float(ix) * step
		var x1: float = x0 + step
		for iz: int in range(nz):
			var z0: float = min_z + float(iz) * step
			var z1: float = z0 + step
			var cx: float = (x0 + x1) * 0.5
			var cz: float = (z0 + z1) * 0.5
			if sqrt(cx * cx + cz * cz) > 1650.0:
				continue
			if _is_bay_or_city_cell(x0, x1, z0, z1):
				continue

			var corners: Array[Vector2i] = [
				Vector2i(ix, iz),
				Vector2i(ix + 1, iz),
				Vector2i(ix + 1, iz + 1),
				Vector2i(ix, iz + 1),
			]
			var idx4: Array[int] = [0, 0, 0, 0]
			for ci: int in range(4):
				var cv: Vector2i = corners[ci]
				var vkey: int = cv.x + cv.y * 4096
				if vert_map.has(vkey):
					idx4[ci] = int(vert_map[vkey])
				else:
					var wx: float = min_x + float(cv.x) * step
					var wz: float = min_z + float(cv.y) * step
					var wp: Vector3 = Vector3(wx, _continental_y(wx, wz), wz)
					st.set_smooth_group(0)
					st.set_color(Color.WHITE)
					st.set_uv(Vector2(wx * 0.025, wz * 0.025))
					st.add_vertex(wp)
					vert_map[vkey] = next_vi
					idx4[ci] = next_vi
					next_vi += 1

			st.add_index(idx4[0]); st.add_index(idx4[1]); st.add_index(idx4[2])
			st.add_index(idx4[0]); st.add_index(idx4[2]); st.add_index(idx4[3])

	st.generate_normals()
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh

func build_horizon_backdrop(mats_obj: Object) -> void:
	if _rig._backdrop_root != null and is_instance_valid(_rig._backdrop_root):
		return
	var mats: Materials = (mats_obj as Materials) if (mats_obj is Materials) else Materials.new()

	_rig._backdrop_root = Node3D.new()
	_rig._backdrop_root.name = "Horizon360Backdrop"
	_rig.add_child(_rig._backdrop_root)

	# 1. Deep ocean seabed at Y = -4.00m (strictly 0.20m below terrain seabed -3.80m -> zero Z-fight)
	var vf: MeshInstance3D = MeshInstance3D.new()
	vf.name = "ExtendedOceanSeabed"
	var vf_mesh: PlaneMesh = PlaneMesh.new()
	vf_mesh.size = Vector2(3200.0, 3200.0)
	vf.mesh = vf_mesh
	vf.material_override = mats.get_world_mat("water_stone_moss", Vector2(280.0, 280.0), Color("#1A2F36"), false, false)
	vf.position = Vector3(0.0, -4.00, 0.0)
	vf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vf.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_rig._backdrop_root.add_child(vf)
	mats.mark_no_batch(vf)

	# 1b. South-only ocean sheet (z >= +48.0m) + ENW continental plains backdrop (zero redundant 360-deg sea ring)
	_rig._sea_mats.clear()
	var smat: ShaderMaterial = _make_horizon_water_mat(mats)
	smat.set_shader_parameter("mist_start_radius", 520.0)
	smat.set_shader_parameter("mist_end_radius", 1520.0)
	_rig._sea_mats.append(smat)

	var south_sea: MeshInstance3D = MeshInstance3D.new()
	south_sea.name = "OuterSea_HorizonSouthOnly"
	south_sea.mesh = _build_south_only_sea_mesh(smat)
	south_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	south_sea.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_rig._backdrop_root.add_child(south_sea)
	mats.mark_no_batch(south_sea)
	_rig._r39_south_only_sea_built = true

	var plains_mat: Material = _make_mediterranean_hill_mat(false, 0.18)
	var plains_mi: MeshInstance3D = MeshInstance3D.new()
	plains_mi.name = "ContinentalPlains_ENW_Backdrop"
	plains_mi.mesh = _build_continental_plains_mesh(plains_mat)
	plains_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plains_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_rig._backdrop_root.add_child(plains_mi)
	mats.mark_no_batch(plains_mi)
	_rig._r39_continental_plains_built = true

	# 2. Outer Rolling Green & Golden-Wheat Countryside Hills strictly OUTSIDE r >= 124m
	#    Center radii r = 172..226m with max half-diagonal ~37..46m keep all vertices >= 128m.
	var green_hill_mat: Material = _make_mediterranean_hill_mat(false, 0.14)
	var wheat_hill_mat: Material = _make_mediterranean_hill_mat(true, 0.14)

	var outer_hills: Array[Node3D] = []
	var wheat_hills: Array[Node3D] = []
	var hill_specs: Array = [
		# [ang_deg, radius_m, base_y, width_x, height_y, depth_z, yaw_deg, is_wheat]
		[162.0, 172.0, -1.6, 56.0, 19.0, 44.0,  18.0, true],
		[188.0, 180.0, -1.6, 62.0, 22.0, 48.0, -10.0, true],
		[214.0, 192.0, -1.6, 68.0, 26.0, 52.0,  32.0, false],
		[242.0, 200.0, -1.6, 72.0, 28.0, 54.0, -18.0, false],
		[270.0, 206.0, -1.6, 76.0, 30.0, 56.0,   4.0, false],
		[298.0, 198.0, -1.6, 70.0, 27.0, 54.0,  22.0, false],
		[326.0, 188.0, -1.6, 66.0, 24.0, 50.0, -28.0, true],
		[352.0, 178.0, -1.6, 60.0, 21.0, 48.0,  14.0, true],
		[378.0, 172.0, -1.6, 56.0, 18.0, 44.0, -20.0, false],
		[202.0, 226.0, -1.8, 82.0, 33.0, 66.0,  16.0, false],
		[338.0, 226.0, -1.8, 82.0, 32.0, 66.0, -16.0, false],
	]
	for hi: int in range(hill_specs.size()):
		var hs: Array = hill_specs[hi] as Array
		var ang: float = deg_to_rad(float(hs[0]))
		var rr: float = float(hs[1])
		var pos: Vector3 = Vector3(cos(ang) * rr, float(hs[2]), sin(ang) * rr)
		var sz: Vector3 = Vector3(float(hs[3]), float(hs[4]), float(hs[5]))
		var is_w: bool = bool(hs[7])
		var hmat: Material = wheat_hill_mat if is_w else green_hill_mat
		var glb: String = "wheat_hill_slope.glb" if is_w else "green_hill_slope.glb"
		var hn: Node3D = _spawn_sculpted_terrain_piece(
			mats, _rig._backdrop_root, "OuterRollingHill_%d" % hi, glb,
			pos, sz, float(hs[6]), hmat, "wheat" if is_w else "mountain", 1010 + hi * 23, false
		)
		outer_hills.append(hn)
		if is_w:
			wheat_hills.append(hn)

	# 3. 20-Peak 360-Degree Alpine Mountain Ring at r = 320..480m
	var mtn_near_mat: Material = _make_alpine_mountain_mat(mats, 240.0, 640.0, 0.44, 34.0, 58.0)
	var mtn_mid_mat: Material = _make_alpine_mountain_mat(mats, 250.0, 680.0, 0.58, 36.0, 62.0)
	var mtn_far_mat: Material = _make_alpine_mountain_mat(mats, 265.0, 740.0, 0.68, 38.0, 66.0)

	var alpine_meshes: Array[String] = [
		R28_MESH_DIR.path_join("mountain_alpine_a.glb"),
		R28_MESH_DIR.path_join("mountain_alpine_b.glb"),
		R28_MESH_DIR.path_join("mountain_alpine_c.glb"),
	]
	for ri: int in range(20):
		var ang_deg: float = -90.0 + float(ri) * (360.0 / 20.0)
		var ang: float = deg_to_rad(ang_deg)
		var is_north: bool = absf(sin(ang) + 1.0) < 0.72 and sin(ang) < 0.0
		var is_south_gate: bool = sin(ang) > 0.55
		var rr: float = 442.0 if is_south_gate else (396.0 + float(ri % 3) * 32.0 if is_north else 334.0 + float(ri % 3) * 38.0)
		rr = clampf(rr, 320.0, 480.0)
		var sc_base: float = 1.98 if is_north else (1.58 if is_south_gate else 1.74)
		var sc_y: float = sc_base * (1.02 if not is_south_gate else 0.80)
		var m_mat: Material = mtn_far_mat if rr > 410.0 else (mtn_mid_mat if rr > 360.0 else mtn_near_mat)
		var pos: Vector3 = Vector3(cos(ang) * rr, -2.2, sin(ang) * rr)
		var yaw: float = -ang_deg + 90.0 + float((ri % 3) - 1) * 14.0
		_spawn_sculpted_terrain_piece(
			mats, _rig._backdrop_root, "MountainPeak360_%d" % ri, alpine_meshes[ri % 3],
			pos, Vector3(sc_base, sc_y, sc_base * 0.94), yaw, m_mat,
			"mountain", 1600 + ri * 31, true
		)

	# 3b. 6 Southern Coastal Sea-Gate Rocky Headland Islands (r = 210..290m)
	var island_a: String = R28_MESH_DIR.path_join("coastal_island_a.glb")
	var island_b: String = R28_MESH_DIR.path_join("coastal_island_b.glb")
	var island_mat: Material = _make_alpine_mountain_mat(mats, 200.0, 560.0, 0.40, 24.0, 48.0)
	var island_angles: Array[float] = [36.0, 60.0, 84.0, 106.0, 128.0, 146.0]
	var island_radii: Array[float] = [216.0, 256.0, 286.0, 272.0, 242.0, 214.0]
	for isi: int in range(island_angles.size()):
		var ang: float = deg_to_rad(island_angles[isi])
		var rr: float = island_radii[isi]
		var pos: Vector3 = Vector3(cos(ang) * rr, -1.2, sin(ang) * rr)
		var sc: float = 1.18 + float(isi % 3) * 0.14
		_spawn_sculpted_terrain_piece(
			mats, _rig._backdrop_root, "CoastalIsland_%d" % isi, island_a if (isi % 2 == 0) else island_b,
			pos, Vector3(sc, sc * 0.92, sc * 0.96), -island_angles[isi] + 18.0, island_mat,
			"mountain", 2700 + isi * 37, true
		)

	# 4. Swaying Golden Wheat Blades on Outer Wheat Hills (strictly r >= 142m)
	_build_outer_wheat_field(wheat_hills)

	# 5. Circling Gulls above +28..+42m across the 4-tier Mountain Capital
	_build_circling_birds()

	# 6. Golden-Hour Volumetric God-Ray Shafts around Tiered Capital Landmarks
	_build_godrays(mats)
	_apply_horizon_clearances()


func _build_outer_wheat_field(wheat_hills: Array[Node3D]) -> void:
	if wheat_hills.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 30042

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades: Array = [
		[0.0, 0.44, 0.78],
		[deg_to_rad(60.0), 0.40, 0.72],
		[deg_to_rad(120.0), 0.42, 0.75],
	]
	for b_v: Variant in blades:
		var ba: Array = b_v as Array
		var ang: float = float(ba[0])
		var hw: float = float(ba[1])
		var h: float = float(ba[2])
		var dx: float = cos(ang) * hw
		var dz: float = sin(ang) * hw
		var n: Vector3 = Vector3(-sin(ang), 0.45, cos(ang)).normalized()
		st.set_normal(n)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(Vector3(dx, 0.0, dz))
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(Vector3(dx * 0.65, h, dz * 0.65))
		st.set_normal(n)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(Vector3(dx * 0.65, h, dz * 0.65))
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(Vector3(-dx * 0.65, h, -dz * 0.65))

	var wheat_mesh: ArrayMesh = st.commit()
	_rig._wheat_mat = ShaderMaterial.new()
	_rig._wheat_mat.shader = WHEAT_SWAY_SHADER
	_rig._wheat_mat.set_shader_parameter("u_wind_freq", 2.1)
	_rig._wheat_mat.set_shader_parameter("u_tip_color", Color(0.66, 0.41, 0.085))
	if wheat_mesh != null and wheat_mesh.get_surface_count() > 0:
		wheat_mesh.surface_set_material(0, _rig._wheat_mat)

	var transforms: Array[Transform3D] = []
	var hill_angles: Array[float] = [162.0, 188.0, 326.0, 352.0]
	for idx_i: int in range(440):
		var ha: float = deg_to_rad(hill_angles[idx_i % hill_angles.size()] + rng.randf_range(-11.0, 11.0))
		var hr: float = rng.randf_range(142.0, 206.0)
		var wx: float = cos(ha) * hr
		var wz: float = sin(ha) * hr
		var best_y: float = -1000.0
		for hn: Node3D in wheat_hills:
			var hy: float = _sample_node_surface_y(hn, wx, wz)
			if hy > best_y:
				best_y = hy
		if best_y < 0.20:
			continue
		var yaw: float = rng.randf_range(0.0, TAU)
		var sc: float = rng.randf_range(0.86, 1.28)
		var bs: Basis = Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc))
		transforms.append(Transform3D(bs, Vector3(wx, best_y - 0.05, wz)))

	if transforms.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	mm.mesh = wheat_mesh
	for idx: int in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	_rig._wheat_mmi = MultiMeshInstance3D.new()
	_rig._wheat_mmi.name = "R30OuterWheatField"
	_rig._wheat_mmi.multimesh = mm
	_rig._wheat_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig._wheat_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_rig._wheat_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rig._backdrop_root.add_child(_rig._wheat_mmi)


func _build_circling_birds() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_pts: Array = [
		[Vector3( 0.00,  0.00, -0.22), Vector3( 0.00,  0.02,  0.14), Vector3(-0.32,  0.10,  0.03)],
		[Vector3(-0.32,  0.10,  0.03), Vector3( 0.00,  0.02,  0.10), Vector3(-0.62,  0.04,  0.18)],
		[Vector3( 0.00,  0.00, -0.22), Vector3( 0.32,  0.10,  0.03), Vector3( 0.00,  0.02,  0.14)],
		[Vector3( 0.32,  0.10,  0.03), Vector3( 0.62,  0.04,  0.18), Vector3( 0.00,  0.02,  0.10)],
	]
	for tri_v: Variant in b_pts:
		var t: Array = tri_v as Array
		st.set_normal(Vector3(0.0, 0.88, 0.16).normalized())
		st.add_vertex(t[0] as Vector3)
		st.add_vertex(t[1] as Vector3)
		st.add_vertex(t[2] as Vector3)

	var bird_mesh: ArrayMesh = st.commit()
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.albedo_color = Color("#BCC8D8")
	bmat.roughness = 0.65
	bmat.metallic_specular = 0.25
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if bird_mesh != null and bird_mesh.get_surface_count() > 0:
		bird_mesh.surface_set_material(0, bmat)

	var bird_count: int = 30
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = bird_count
	mm.mesh = bird_mesh

	_rig._bird_mmi = MultiMeshInstance3D.new()
	_rig._bird_mmi.name = "TieredCapitalSoaringBirds"
	_rig._bird_mmi.multimesh = mm
	_rig._bird_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig._bird_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_rig._bird_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rig._backdrop_root.add_child(_rig._bird_mmi)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 30180
	_rig._bird_data.clear()
	var centers: Array[Vector3] = [
		Vector3(0.0, 35.0, 38.0),
		Vector3(10.0, 40.0, -10.0),
		Vector3(-56.0, 32.0, 22.0),
		Vector3(58.0, 33.0, -8.0),
		Vector3(0.0, 30.0, 96.0),
	]
	for i: int in range(bird_count):
		var c: Vector3 = centers[i % centers.size()]
		var off_y: float = rng.randf_range(-2.0, 2.5)
		var bird_y: float = clampf(c.y + off_y, 28.0, 42.0)
		_rig._bird_data.append({
			"center": Vector3(c.x + rng.randf_range(-8.0, 8.0), bird_y, c.z + rng.randf_range(-8.0, 8.0)),
			"rx": rng.randf_range(18.0, 36.0),
			"rz": rng.randf_range(15.0, 30.0),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.20, 0.36) * (1.0 if (i % 2 == 0) else -1.0),
			"scale": rng.randf_range(0.46, 0.68),
			"bob_amp": rng.randf_range(0.6, 1.4),
		})


func _build_godrays(mats: Materials) -> void:
	var ray_dir: Vector3 = SKY_RAY_DIR.normalized()
	_rig._godray_mats.clear()
	_rig._r41_sunbeam_nodes.clear()
	var beams: Array = [
		["GodRay_CentralFountain",    Vector3( -10.0, 36.0,   46.0), 30.0, 2.4, 6.8, 0.13, true],
		["GodRay_CrownCathedral",     Vector3( -12.0, 44.0,  -10.0), 32.0, 2.6, 7.2, 0.12, false],
		["GodRay_ColossalWindmill",   Vector3(  20.0, 46.0,  -16.0), 34.0, 2.8, 7.6, 0.12, false],
		["GodRay_WaterfallCascade",   Vector3( -68.0, 26.0,   62.0), 32.0, 2.6, 7.2, 0.12, false],
		["GodRay_HarborWaterwheel",   Vector3(  46.0, 24.0,   86.0), 30.0, 2.4, 6.6, 0.11, false],
		["GodRay_HarborLighthouse",   Vector3( -52.0, 24.0,   84.0), 30.0, 2.4, 6.6, 0.11, false],
		["GodRay_UpperGuildHall",     Vector3(  42.0, 34.0,   16.0), 28.0, 2.4, 6.4, 0.11, false],
		["R41Sunbeam_TownPlaza",      Vector3(   8.0, 32.0,   52.0), 28.0, 2.4, 6.4, 0.13, true],
		["R41Sunbeam_NorthOutskirts", Vector3( -10.0, 29.0, -156.0), 32.0, 2.8, 7.6, 0.14, true],
		["R41Sunbeam_WestOldMill",    Vector3(-278.0, 28.0,   -2.0), 30.0, 2.8, 7.2, 0.15, true],
	]
	for bd_v: Variant in beams:
		var ba: Array = bd_v as Array
		var is_r41: bool = bool(ba[6])
		var sh_p: String = Materials.SHADER_R41_SUNBEAM if is_r41 else Materials.SHADER_GODRAY
		var mi: MeshInstance3D = mats.add_godray_beam(
			_rig._backdrop_root, str(ba[0]), ba[1] as Vector3,
			float(ba[2]), float(ba[3]), float(ba[4]), ray_dir, float(ba[5]), sh_p, 125.0
		)
		if mi.material_override is ShaderMaterial:
			_rig._godray_mats.append(mi.material_override as ShaderMaterial)
		if is_r41:
			_rig._r41_sunbeam_nodes.append(mi)


func build_dust_and_petals() -> void:
	if _rig._dust_mmi != null and is_instance_valid(_rig._dust_mmi):
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 30030

	var tier_boxes: Array = [
		[Vector3(-25.0, 24.8, -25.0), Vector3(25.0, 31.5, 25.0)],
		[Vector3(-54.0, 18.6, -54.0), Vector3(54.0, 25.0, 58.0)],
		[Vector3(-86.0,  9.6, -84.0), Vector3(86.0, 16.5, 86.0)],
		[Vector3(-74.0,  0.8,  44.0), Vector3(74.0,  7.5, 108.0)],
	]

	var dust_count: int = 96
	var dust_mm: MultiMesh = MultiMesh.new()
	dust_mm.transform_format = MultiMesh.TRANSFORM_3D
	dust_mm.instance_count = dust_count
	var dust_mesh: BoxMesh = BoxMesh.new()
	dust_mesh.size = Vector3(0.028, 0.028, 0.028)
	var dust_mat: StandardMaterial3D = StandardMaterial3D.new()
	dust_mat.albedo_color = Color("#FFE296", 0.42)
	dust_mat.emission_enabled = true
	dust_mat.emission = Color("#FFCA5C")
	dust_mat.emission_energy_multiplier = 0.45
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mesh.material = dust_mat
	dust_mm.mesh = dust_mesh

	_rig._dust_mmi = MultiMeshInstance3D.new()
	_rig._dust_mmi.name = "R30GoldenDustMotes"
	_rig._dust_mmi.multimesh = dust_mm
	_rig._dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig._dust_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_rig._dust_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rig.add_child(_rig._dust_mmi)

	_rig._dust_data.clear()
	for i: int in range(dust_count):
		var tb: Array = tier_boxes[i % tier_boxes.size()] as Array
		var bmin: Vector3 = tb[0] as Vector3
		var bmax: Vector3 = tb[1] as Vector3
		var p: Vector3 = Vector3(
			rng.randf_range(bmin.x, bmax.x),
			rng.randf_range(bmin.y, bmax.y),
			rng.randf_range(bmin.z, bmax.z)
		)
		_rig._dust_data.append({
			"base": p,
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.42, 0.88),
			"amp": rng.randf_range(0.22, 0.48),
			"scale": rng.randf_range(0.70, 1.15),
		})

	var petal_count: int = 36
	var petal_mm: MultiMesh = MultiMesh.new()
	petal_mm.transform_format = MultiMesh.TRANSFORM_3D
	petal_mm.instance_count = petal_count
	var petal_mesh: QuadMesh = QuadMesh.new()
	petal_mesh.size = Vector2(0.036, 0.024)
	var petal_mat: StandardMaterial3D = StandardMaterial3D.new()
	petal_mat.albedo_color = Color("#FFE4CA", 0.40)
	petal_mat.emission_enabled = true
	petal_mat.emission = Color("#FFCA9E")
	petal_mat.emission_energy_multiplier = 0.08
	petal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	petal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	petal_mesh.material = petal_mat
	petal_mm.mesh = petal_mesh

	_rig._petal_mmi = MultiMeshInstance3D.new()
	_rig._petal_mmi.name = "R30WindbellPetals"
	_rig._petal_mmi.multimesh = petal_mm
	_rig._petal_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig._petal_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_rig._petal_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rig.add_child(_rig._petal_mmi)

	_rig._petal_data.clear()
	for j: int in range(petal_count):
		var tb: Array = tier_boxes[j % tier_boxes.size()] as Array
		var bmin: Vector3 = tb[0] as Vector3
		var bmax: Vector3 = tb[1] as Vector3
		var pp: Vector3 = Vector3(
			rng.randf_range(bmin.x, bmax.x),
			rng.randf_range(bmin.y + 1.0, bmax.y + 1.5),
			rng.randf_range(bmin.z, bmax.z)
		)
		_rig._petal_data.append({
			"pos": pp,
			"min_y": bmin.y,
			"max_y": bmax.y + 1.5,
			"min_x": bmin.x,
			"max_x": bmax.x,
			"phase": rng.randf_range(0.0, TAU),
			"vx": rng.randf_range(0.32, 0.78),
			"vy": rng.randf_range(-0.40, -0.18),
			"vz": rng.randf_range(-0.22, 0.22),
		})

	_rig._step_particles(0.0)

func _reposition_southern_sea_backdrop() -> void:
	if _rig._backdrop_root == null or not is_instance_valid(_rig._backdrop_root):
		return
	_rig._r38_repositioned_south_islands = 0
	_rig._r38_repositioned_south_peaks = 0
	for ch: Node in _rig._backdrop_root.get_children():
		if not (ch is Node3D):
			continue
		var hn: Node3D = ch as Node3D
		var nm: String = String(ch.name)
		var p: Vector3 = hn.position
		if nm.begins_with("CoastalIsland_"):
			if p.z > 100.0 and absf(p.x) < 225.0:
				var idir: Vector2 = Vector2(p.x, p.z)
				if idir.length_squared() < 0.0001:
					idir = Vector2(0.0, 1.0)
				else:
					idir = idir.normalized()
				var target_r: float = 495.0 if absf(p.x) < 90.0 else (465.0 + float(_rig._r38_repositioned_south_islands % 3) * 20.0)
				var nx: float = idir.x * target_r
				var nz: float = idir.y * target_r
				if absf(nx) < 175.0 and nz < 430.0:
					nz = 430.0 + float(_rig._r38_repositioned_south_islands % 3) * 18.0
				hn.position = Vector3(nx, p.y, nz)
				_rig._r38_repositioned_south_islands += 1
		elif nm.begins_with("MountainPeak360_"):
			if p.z > 110.0 and absf(p.x) < 310.0:
				var pdir: Vector2 = Vector2(p.x, p.z)
				if pdir.length_squared() < 0.0001:
					pdir = Vector2(0.0, 1.0)
				else:
					pdir = pdir.normalized()
				var pk_r: float = 720.0 if absf(p.x) < 100.0 else (685.0 + float(_rig._r38_repositioned_south_peaks % 3) * 20.0)
				var pnx: float = pdir.x * pk_r
				var pnz: float = pdir.y * pk_r
				if absf(pnx) < 230.0 and pnz < 580.0:
					pnz = 580.0 + float(_rig._r38_repositioned_south_peaks % 3) * 22.0
				hn.position = Vector3(pnx, p.y, pnz)
				_rig._r38_repositioned_south_peaks += 1

func _apply_horizon_clearances() -> void:
	_reposition_outer_hills()
	_reposition_southern_sea_backdrop()
	_filter_outer_wheat_instances()


func _reposition_outer_hills() -> void:
	if _rig._backdrop_root == null or not is_instance_valid(_rig._backdrop_root):
		return
	_rig._r37_repositioned_north_hills = 0
	_rig._r37_repositioned_north_peaks = 0
	_rig._r39_pushed_east_hills = 0
	_rig._r39_pushed_west_hills = 0
	_rig._r39_pushed_north_hills = 0
	_rig._r40_pushed_west_hills = 0
	_rig._r40_closest_west_hill_x = -9999.0

	for ch: Node in _rig._backdrop_root.get_children():
		if not (ch is Node3D):
			continue
		var hn: Node3D = ch as Node3D
		var nm: String = String(ch.name)
		var is_hill: bool = nm.begins_with("OuterRollingHill_")
		var is_peak: bool = nm.begins_with("MountainPeak360_")
		if not is_hill and not is_peak:
			continue
		var p: Vector3 = hn.position

		# Pass 1: R37 Emerald Valley & Cloudcliff Highlands northern push
		if is_hill and p.z < -95.0 and absf(p.x) < 250.0:
			var dir_xz: Vector2 = Vector2(p.x, p.z)
			dir_xz = Vector2(0.0, -1.0) if dir_xz.length_squared() < 0.0001 else dir_xz.normalized()
			var target_r: float = 595.0 if absf(p.x) < 60.0 else (570.0 + float(_rig._r37_repositioned_north_hills % 3) * 16.0)
			var nx: float = dir_xz.x * target_r
			var nz: float = dir_xz.y * target_r
			if absf(nx) < 175.0 and nz > -540.0:
				nz = -540.0 - float(_rig._r37_repositioned_north_hills % 4) * 10.0
			p = Vector3(nx, maxf(p.y, 1.5), nz)
			_rig._r37_repositioned_north_hills += 1
		elif is_peak and p.z < -80.0 and absf(p.x) < 285.0:
			var pk_dir: Vector2 = Vector2(p.x, p.z)
			pk_dir = Vector2(0.0, -1.0) if pk_dir.length_squared() < 0.0001 else pk_dir.normalized()
			var pk_r: float = 735.0 if absf(p.x) < 90.0 else (710.0 + float(_rig._r37_repositioned_north_peaks % 3) * 18.0)
			var pnx: float = pk_dir.x * pk_r
			var pnz: float = pk_dir.y * pk_r
			if absf(pnx) < 245.0 and pnz > -625.0:
				pnz = -625.0 - float(_rig._r37_repositioned_north_peaks % 3) * 18.0
			p = Vector3(pnx, p.y, pnz)
			_rig._r37_repositioned_north_peaks += 1

		if p.z > 135.0 and absf(p.x) < 280.0:
			hn.position = p
			continue

		# Pass 2: R39 North World Gate, East Road & West Road corridor push
		var changed: bool = false
		if p.z < -80.0 and absf(p.x) < 280.0 and p.z > -690.0:
			var n_dir: Vector2 = Vector2(p.x, p.z).normalized()
			if n_dir.length_squared() < 0.0001:
				n_dir = Vector2(0.0, -1.0)
			var n_r: float = 805.0 if is_peak else 715.0
			p.x = n_dir.x * n_r
			p.z = minf(-692.0 - float(_rig._r39_pushed_north_hills % 3) * 18.0, n_dir.y * n_r)
			_rig._r39_pushed_north_hills += 1
			changed = true

		if p.x > 65.0 and p.z > -200.0 and p.z < 120.0 and p.x < 395.0:
			var min_ex: float = 470.0 if is_peak else 390.0
			p.x = min_ex + float(_rig._r39_pushed_east_hills % 3) * 18.0
			_rig._r39_pushed_east_hills += 1
			changed = true

		if p.x < -65.0 and p.z > -200.0 and p.z < 120.0 and p.x > -395.0:
			var min_wx: float = -470.0 if is_peak else -390.0
			p.x = min_wx - float(_rig._r39_pushed_west_hills % 3) * 18.0
			_rig._r39_pushed_west_hills += 1
			changed = true

		if changed or p.z <= 120.0:
			p.y = maxf(p.y, _continental_y(p.x, p.z) - 2.4)

		# Pass 3: R40 West Old Windmill ruins clearance (x < -385)
		if not (p.z > 140.0 and absf(p.x) < 310.0):
			if p.x < -65.0 and p.z > -220.0 and p.z < 140.0:
				var min_w2: float = -485.0 if is_peak else -418.0
				if p.x > min_w2 or p.x > R40_WEST_CLEARANCE_MAX_X:
					p.x = min_w2 - float(_rig._r40_pushed_west_hills % 4) * 18.0
					p.y = maxf(p.y, _continental_y(p.x, p.z) - 2.4)
					_rig._r40_pushed_west_hills += 1
				if p.x > _rig._r40_closest_west_hill_x:
					_rig._r40_closest_west_hill_x = p.x

		hn.position = p


func _filter_outer_wheat_instances() -> void:
	_rig._r37_filtered_outer_wheat_count = 0
	_rig._filtered_outer_wheat_count = 0
	_rig._r39_filtered_wheat_count = 0
	_rig._r40_filtered_mill_wheat = 0
	if _rig._wheat_mmi == null or not is_instance_valid(_rig._wheat_mmi):
		return
	var old_mm: MultiMesh = _rig._wheat_mmi.multimesh
	if old_mm == null or old_mm.instance_count <= 0:
		return

	var kept: Array[Transform3D] = []
	for i: int in range(old_mm.instance_count):
		var xf: Transform3D = old_mm.get_instance_transform(i)
		var o: Vector3 = xf.origin
		var r_xz: float = Vector2(o.x, o.z).length()
		if o.z >= -472.0 and o.z <= -140.0 and absf(o.x) < 120.0:
			_rig._r37_filtered_outer_wheat_count += 1
			_rig._filtered_outer_wheat_count += 1
			continue
		var drop_road: bool = false
		if r_xz >= 88.0 and r_xz <= 165.0 and o.z <= 86.0:
			drop_road = true
		elif o.x >= 88.0 and o.x <= 362.0 and absf(o.z) <= 44.0:
			drop_road = true
		elif o.x <= -88.0 and o.x >= -362.0 and absf(o.z) <= 44.0:
			drop_road = true
		elif absf(o.x) <= 34.0 and o.z >= -646.0 and o.z <= -450.0:
			drop_road = true
		if drop_road:
			_rig._r39_filtered_wheat_count += 1
			continue
		if o.x <= -238.0 and o.x >= -365.0 and absf(o.z) <= 48.0:
			_rig._r40_filtered_mill_wheat += 1
			continue
		kept.append(xf)

	var total_dropped: int = _rig._r37_filtered_outer_wheat_count + _rig._r39_filtered_wheat_count + _rig._r40_filtered_mill_wheat
	if total_dropped == 0:
		return
	if kept.is_empty():
		_rig._wheat_mmi.visible = false
		return

	var new_mm: MultiMesh = MultiMesh.new()
	new_mm.transform_format = MultiMesh.TRANSFORM_3D
	new_mm.instance_count = kept.size()
	new_mm.mesh = old_mm.mesh
	for idx: int in range(kept.size()):
		new_mm.set_instance_transform(idx, kept[idx])
	_rig._wheat_mmi.multimesh = new_mm
