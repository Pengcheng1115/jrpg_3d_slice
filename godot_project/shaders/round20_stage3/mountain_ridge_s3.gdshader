shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Stage 3 Stylized Stepped-Voxel Alpine Mountain Ridge Shader
// Replaces plastic smooth cones with crisp terraced alpine rock strata, subtle spruce-canopy
// stipple near the lower slopes, and cool aerial perspective haze matching C2_03_square.png.

uniform vec3 valley_haze_color : source_color = vec3(0.451, 0.643, 0.690); // #73A4B0
uniform float strata_scale = 1.25;

varying vec3 v_world_pos;
varying vec3 v_world_n;
varying vec3 v_vert_col;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_vert_col = COLOR.rgb;
}

void fragment() {
	// Quantized rock strata & stylized painterly facets (NO brick wall lines!)
	vec3 q = floor(v_world_pos / strata_scale);
	float cell_n = hash31(q);
	float band_y = floor(v_world_pos.y / 1.8 + sin(v_world_pos.x * 0.08 + v_world_pos.z * 0.08) * 0.7);
	float strata_v = (hash21(vec2(band_y, floor(v_world_pos.x * 0.14))) - 0.5) * 0.14;

	// Subtle conifer slope grain on lower elevations (Y < 38m)
	float lower_mask = 1.0 - smoothstep(26.0, 44.0, v_world_pos.y);
	float tree_grain = (hash21(floor(v_world_pos.xz / 1.4)) - 0.5) * 0.16 * lower_mask;

	vec3 col = v_vert_col * (0.94 + cell_n * 0.12 + strata_v + tree_grain);

	// Crisp ridge crease accent where slope changes sharply
	float steep = 1.0 - clamp(v_world_n.y, 0.0, 1.0);
	col *= mix(1.06, 0.88, steep * 0.65);

	// Soft cool-teal atmospheric mist pooling toward the lower valley
	float low_mist = 1.0 - smoothstep(18.0, 36.0, v_world_pos.y);
	col = mix(col, valley_haze_color, low_mist * 0.30);

	ALBEDO = clamp(col, vec3(0.02), vec3(0.90));
	ROUGHNESS = 0.96;
	SPECULAR = 0.04;
	METALLIC = 0.0;
}
