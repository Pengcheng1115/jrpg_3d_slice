shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, ambient_light_disabled, skip_vertex_transform;

// Round 7 Option B FF9-Style Painted Battle Terrain Shader (Terrain3D compatible)
// Uses 3 AI-painted seamless hand-painted textures (grass, wildflower, dirt trail)
// with dual-angle anti-tiling and backdrop palette color harmony.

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

group_uniforms ff9_painted_terrain;
uniform float ground_level = 0.0;
uniform float world_span = 256.0;
uniform sampler2D splat_map : filter_linear, repeat_disable;
uniform sampler2D tex_painted_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_painted_flower : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_painted_dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_uv_scale = 0.40;
uniform float dirt_uv_scale = 0.38;
uniform float shadow_min_brightness : hint_range(0.4, 0.85) = 0.58;
uniform vec4 shadow_tint : source_color = vec4(0.4157, 0.3529, 0.5098, 1.0);
uniform float shadow_tint_mix : hint_range(0.0, 0.5) = 0.26;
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
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Fast zero-loop 2-angle macro-noise detiling using hardware mipmapped texture()
vec3 sample_detiled_fast(sampler2D tex, vec2 p, float scale, float n_blend) {
	vec2 uv1 = p * scale;
	vec2 uv2 = mat2(vec2(0.60, -0.80), vec2(0.80, 0.60)) * (p * (scale * 0.93)) + vec2(0.37, 0.71);
	vec3 c1 = texture(tex, uv1).rgb;
	vec3 c2 = texture(tex, uv2).rgb;
	return mix(c1, c2, smoothstep(0.36, 0.64, n_blend));
}

void fragment() {
	vec2 p = v_vertex.xz;
	float n_macro = value_noise(p * 0.085);
	float n_mid = value_noise(p * 0.26 + vec2(11.3, 7.1));
	float n_fine = value_noise(p * 0.90);
	float edge_jitter = (n_mid - 0.5) * 0.58 + (n_fine - 0.5) * 0.16;

	vec2 splat_uv = clamp((p + vec2(world_span * 0.5)) / world_span, vec2(0.002), vec2(0.998));
	vec4 sp = texture(splat_map, splat_uv);

	float slope = 1.0 - clamp(v_normal.y, 0.0, 1.0);
	float hill_smooth = clamp(max(smoothstep(0.13, 0.34, slope), smoothstep(8.2, 14.8, length(p * vec2(0.75, 0.65)))), 0.0, 1.0);

	float w_dirt = clamp(sp.r + edge_jitter * 0.24 * step(0.08, sp.r), 0.0, 1.0);
	float w_gravel = sp.g;
	float w_flower = clamp(sp.b + (n_macro - 0.42) * 0.30, 0.0, 1.0) * (1.0 - max(w_dirt, w_gravel)) * (1.0 - hill_smooth);

	vec3 grass_c = sample_detiled_fast(tex_painted_grass, p, tile_uv_scale, n_macro);
	vec3 flower_c = w_flower > 0.015 ? sample_detiled_fast(tex_painted_flower, p, tile_uv_scale * 1.12, n_mid) : grass_c;
	vec3 dirt_c = (w_dirt > 0.015 || hill_smooth > 0.02) ? sample_detiled_fast(tex_painted_dirt, p, dirt_uv_scale, n_mid) : grass_c;

	// Soft painterly sunbeam & flank shade matching grassland_panorama_bg hills
	float flank_shade = mix(1.06, 0.88, smoothstep(3.5, 11.5, abs(p.x)));
	float sun_corridor = 1.0 + (1.0 - smoothstep(0.0, 7.5, abs(p.x - 0.6))) * 0.08;
	float macro_shade = mix(0.92, 1.08, n_macro) * flank_shade * sun_corridor;

	vec3 meadow = mix(grass_c, flower_c, w_flower * 0.82) * macro_shade;
	vec3 hill_velvet = mix(vec3(0.24, 0.31, 0.14), vec3(0.49, 0.57, 0.22), clamp(n_macro * 0.8 + 0.15, 0.0, 1.0));
	meadow = mix(meadow, mix(hill_velvet, dirt_c * 0.62, 0.14), hill_smooth * 0.72);

	vec3 trail_col = mix(dirt_c * mix(0.94, 1.06, n_mid), grass_c * 0.84, w_gravel * 0.28);
	vec3 col = mix(meadow, trail_col, w_dirt);

	ALBEDO = col;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	SPECULAR = 0.03;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float toon_lit = smoothstep(0.02, 0.16, ndotl) * ATTENUATION;
	vec3 light_col = (LIGHT_COLOR / PI) * 1.24;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 dark_shade = mix(vec3(1.0), shadow_tint.rgb * 2.45, shadow_tint_mix) * shadow_min_brightness;
		DIFFUSE_LIGHT += ALBEDO * mix(dark_shade, light_col, toon_lit);
	} else {
		DIFFUSE_LIGHT += ALBEDO * smoothstep(0.0, 0.25, ndotl) * ATTENUATION * light_col * 0.45;
	}
}
