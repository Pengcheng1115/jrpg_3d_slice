shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, ambient_light_disabled, skip_vertex_transform;

// Terrain3D Compatible 4-Layer Stylized JRPG Terrain Shader
// Layers: Grass Meadow, Sunlit Dirt Trail, Cobblestone/Gravel, Wildflower Meadow
// Features dual-frequency noise & rotated UV anti-tiling + matching two-step cel shading.

#define MAX_REGIONS 1024

group_uniforms private;
uniform vec3 _target_pos = vec3(0.f);
uniform float _mesh_size = 48.f;
uniform uint _background_mode = 1u;
uniform uint _mouse_layer = 0x80000000u;
uniform float _vertex_spacing = 0.5;
uniform float _vertex_density = 2.0;
uniform float _subdiv = 1.0;
uniform float _region_size = 256.0;
uniform float _region_texel_size = 0.00390625;
uniform int _region_map_size = 32;
uniform int _region_map[1024];
uniform vec2 _region_locations[MAX_REGIONS];
uniform float _texture_uv_scale_array[32];
uniform vec4 _texture_color_array[32];
uniform highp sampler2DArray _height_maps : repeat_disable;
uniform highp sampler2DArray _control_maps : repeat_disable;
uniform highp sampler2DArray _texture_array_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms;

group_uniforms jrpg_terrain;
uniform int scene_mode = 0; // 0 = Morningwind Town, 1 = Grassland Battle
uniform float ground_level = 0.0;
uniform float world_span = 256.0; // Splat map spans [-128..+128]

uniform sampler2D splat_map : filter_linear, repeat_disable; // R=dirt, G=stone, B=flower, remainder=grass
uniform sampler2D tex_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_stone : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_flower : source_color, filter_linear_mipmap, repeat_enable;

uniform float shadow_min_brightness : hint_range(0.4, 0.85) = 0.56;
uniform vec4 shadow_tint : source_color = vec4(0.4314, 0.3843, 0.4706, 1.0); // #6E6278
uniform float shadow_tint_mix : hint_range(0.0, 0.5) = 0.22;
group_uniforms;

varying vec3 v_vertex;
varying vec3 v_normal;

ivec3 get_index_coord(const vec2 uv) {
	vec2 r_uv = round(uv);
	ivec2 pos = ivec2(floor(r_uv * _region_texel_size)) + (_region_map_size / 2);
	int bounds = int(uint(pos.x | pos.y) < uint(_region_map_size));
	int map_val = _region_map[pos.y * _region_map_size + pos.x];
	int raw_index = map_val - 1;
	int is_region = bounds * int(raw_index >= 0) * int(raw_index < MAX_REGIONS);
	int is_dummy = bounds * int(map_val < 0);
	int layer_index = is_region * raw_index
	               + is_dummy * (map_val - 1)
	               - (1 - is_region - is_dummy);
	return ivec3(ivec2(mod(r_uv, _region_size)), layer_index);
}

float interpolated_height(vec2 pos) {
	const vec2 offsets = vec2(0.0, 1.0);
	vec2 index_id = floor(pos);
	ivec3 i0 = get_index_coord(index_id + offsets.xy);
	ivec3 i1 = get_index_coord(index_id + offsets.yy);
	ivec3 i2 = get_index_coord(index_id + offsets.yx);
	ivec3 i3 = get_index_coord(index_id + offsets.xx);
	float h0 = i0.z >= 0 ? texelFetch(_height_maps, i0, 0).r : ground_level;
	float h1 = i1.z >= 0 ? texelFetch(_height_maps, i1, 0).r : ground_level;
	float h2 = i2.z >= 0 ? texelFetch(_height_maps, i2, 0).r : ground_level;
	float h3 = i3.z >= 0 ? texelFetch(_height_maps, i3, 0).r : ground_level;
	vec2 f = fract(pos);
	vec2 i = 1.0 - f;
	return h0 * (i.x * f.y) + h1 * (f.x * f.y) + h2 * (f.x * i.y) + h3 * (i.x * i.y);
}

void vertex() {
	v_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float scale = MODEL_MATRIX[0][0];
	float inv_scale = 1.0 / scale;
	float max_xz = max(abs(v_vertex.x - _target_pos.x), abs(v_vertex.z - _target_pos.z));
	float vertex_lerp = smoothstep(0.0, 1.0, (max_xz * inv_scale - _mesh_size - 4.0) / (_mesh_size - 4.0));
	vec2 vertex_fract = fract(VERTEX.xz * 0.5) * 2.0;
	vec2 shift = (scale < _vertex_spacing / _subdiv + 1e-6) ?
		mix(vertex_fract, vec2(vertex_fract.x, -vertex_fract.y),
			round(fract(round(mod(v_vertex.z * inv_scale, 4.0)) *
			round(mod(v_vertex.x * inv_scale, 4.0)) * 0.25))) :
		vertex_fract * round((fract(v_vertex.xz * 0.25 * inv_scale) - 0.5) * 4.0);
	vec2 start_pos = v_vertex.xz * _vertex_density;
	vec2 end_pos = (v_vertex.xz - shift * scale) * _vertex_density;
	v_vertex.xz -= shift * scale * vertex_lerp;

	UV = v_vertex.xz * _vertex_density;
	UV2 = fma(UV, vec2(_region_texel_size), vec2(0.5 * _region_texel_size));

	float h, u, v;
	if (scale < _vertex_spacing) {
		h = interpolated_height(UV);
		u = interpolated_height(UV + vec2(1.0, 0.0));
		v = interpolated_height(UV + vec2(0.0, 1.0));
	} else {
		ivec3 ca = get_index_coord(start_pos);
		ivec3 cb = get_index_coord(end_pos);
		ivec3 cua = get_index_coord(start_pos + vec2(1.0, 0.0));
		ivec3 cub = get_index_coord(end_pos + vec2(1.0, 0.0));
		ivec3 cva = get_index_coord(start_pos + vec2(0.0, 1.0));
		ivec3 cvb = get_index_coord(end_pos + vec2(0.0, 1.0));
		float ha = ca.z >= 0 ? texelFetch(_height_maps, ca, 0).r : ground_level;
		float hb = cb.z >= 0 ? texelFetch(_height_maps, cb, 0).r : ground_level;
		float ua = cua.z >= 0 ? texelFetch(_height_maps, cua, 0).r : ground_level;
		float ub = cub.z >= 0 ? texelFetch(_height_maps, cub, 0).r : ground_level;
		float va = cva.z >= 0 ? texelFetch(_height_maps, cva, 0).r : ground_level;
		float vb = cvb.z >= 0 ? texelFetch(_height_maps, cvb, 0).r : ground_level;
		h = mix(ha, hb, vertex_lerp);
		u = mix(ua, ub, vertex_lerp);
		v = mix(va, vb, vertex_lerp);
	}
	v_vertex.y = h;
	v_normal = normalize(vec3(h - u, _vertex_spacing, h - v));

	VERTEX = (VIEW_MATRIX * vec4(v_vertex, 1.0)).xyz;
	vec3 w_tangent = normalize(cross(v_normal, vec3(0.0, 0.0, 1.0)));
	vec3 w_binormal = normalize(cross(v_normal, w_tangent));
	NORMAL = normalize((VIEW_MATRIX * vec4(v_normal, 0.0)).xyz);
	BINORMAL = normalize((VIEW_MATRIX * vec4(w_binormal, 0.0)).xyz);
	TANGENT = normalize((VIEW_MATRIX * vec4(w_tangent, 0.0)).xyz);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

vec3 sample_detiled(sampler2D tex, vec2 p, float scale, float n_macro) {
	vec2 uv_a = p * scale;
	vec2 uv_b = vec2(p.x * 0.8660 - p.y * 0.5, p.x * 0.5 + p.y * 0.8660) * (scale * 0.63);
	return mix(texture(tex, uv_a).rgb, texture(tex, uv_b).rgb, n_macro * 0.52);
}

void fragment() {
	vec2 uv = UV;
	vec2 p = v_vertex.xz;

	// Dual-frequency noise to break up tiling across hills and lawns
	float n_macro = value_noise(p * 0.075);
	float n_mid = value_noise(p * 0.24 + vec2(11.3, 7.1));
	float n_fine = value_noise(p * 0.85);
	float edge_jitter = (n_mid - 0.5) * 0.55 + (n_fine - 0.5) * 0.18;

	// Sample 4 stylized texture layers with rotated anti-tiling
	vec3 grass_c = sample_detiled(tex_grass, p, 0.24, n_macro);
	vec3 dirt_c = sample_detiled(tex_dirt, p, 0.30, n_mid);
	vec3 stone_c = texture(tex_stone, p * 0.28).rgb;
	vec3 flower_c = sample_detiled(tex_flower, p, 0.28, n_macro);

	// Triplanar-style subtle slope detail on steeper hills (organic earth/mossy grass, never brick tiles!)
	float slope = 1.0 - clamp(v_normal.y, 0.0, 1.0);
	float slope_rock = smoothstep(0.16, 0.40, slope + (n_mid - 0.5) * 0.08);
	vec3 earth_side = mix(dirt_c * 0.88, grass_c * 0.82, 0.55);

	// Read precomputed splat weights (R=dirt, G=stone, B=flower)
	vec2 splat_uv = clamp((p + vec2(world_span * 0.5)) / world_span, vec2(0.002), vec2(0.998));
	vec4 sp = texture(splat_map, splat_uv);

	float w_dirt = clamp(sp.r + edge_jitter * 0.25 * step(0.08, sp.r), 0.0, 1.0);
	float w_stone = (scene_mode == 0) ? sp.g : 0.0;
	float w_gravel_battle = (scene_mode == 1) ? sp.g : 0.0;
	float w_flower = clamp(sp.b + (n_macro - 0.45) * 0.35, 0.0, 1.0) * (1.0 - max(w_dirt, max(w_stone, w_gravel_battle)));

	// Analytical plaza & avenue crisp stone border refinement in Town mode
	if (scene_mode == 0) {
		float plaza_r = length(vec2(p.x / 14.0, p.y / 13.0));
		float plaza_mask = 1.0 - smoothstep(0.985, 1.005, plaza_r);
		float plaza_ring = (1.0 - smoothstep(0.985, 1.005, plaza_r)) * smoothstep(0.925, 0.945, plaza_r);
		float d_s_ave = sd_segment(p, vec2(0.0, 11.0), vec2(0.0, 44.0));
		float s_ave = 1.0 - smoothstep(2.95, 3.15, d_s_ave);
		float d_n_ave = sd_segment(p, vec2(0.0, -34.0), vec2(0.0, -11.0));
		float n_ave = 1.0 - smoothstep(2.95, 3.15, d_n_ave);

		w_stone = max(w_stone, max(plaza_mask, max(s_ave, n_ave)));
		stone_c = mix(stone_c, vec3(0.716, 0.604, 0.434), plaza_ring * 0.78);
	}

	// Shared macro variation on grass & flower layers (synchronized with MultiMesh grass roots)
	float macro_shade = mix(0.91, 1.08, n_macro);
	vec3 meadow_col = mix(grass_c, flower_c, w_flower * 0.85) * macro_shade;
	meadow_col = mix(meadow_col, earth_side, slope_rock * 0.48);

	// Natural gravel/pebble trail edge in Battle mode (no brick grid)
	vec3 gravel_earth = mix(dirt_c * 0.80, vec3(0.54, 0.51, 0.44), 0.45) * mix(0.92, 1.06, n_fine);
	vec3 col = mix(meadow_col, dirt_c * mix(0.94, 1.05, n_mid), w_dirt);
	col = mix(col, gravel_earth, w_gravel_battle * 0.75);
	col = mix(col, stone_c, clamp(w_stone, 0.0, 1.0));

	ALBEDO = col;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	SPECULAR = 0.04;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float toon_lit = smoothstep(0.02, 0.14, ndotl) * ATTENUATION;
	vec3 light_col = (LIGHT_COLOR / PI) * 1.26;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 dark_shade = mix(vec3(1.0), shadow_tint.rgb * 2.45, shadow_tint_mix) * shadow_min_brightness;
		vec3 shade = mix(dark_shade, light_col, toon_lit);
		DIFFUSE_LIGHT += ALBEDO * shade;
	} else {
		DIFFUSE_LIGHT += ALBEDO * smoothstep(0.0, 0.25, ndotl) * ATTENUATION * light_col * 0.45;
	}
}
