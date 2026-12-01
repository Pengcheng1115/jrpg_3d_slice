shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Round 28 Stylized HD-2D True-3D Foliage & Bark Spatial Shader
// - Crisp nearest pixel art up close + anisotropic mipmapping to eliminate distance shimmer
// - Blended radial canopy normals passed via world-space varying so double-sided leaf cards
//   never invert normals or show flat card-intersection seams
// - Gentle height-weighted 3D wind flutter & warm golden-green subsurface backlight

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_nearest_mipmap_anisotropic, repeat_enable;

uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool alpha_cutout = true;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.45;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.72;
uniform float roughness_base : hint_range(0.2, 1.0) = 0.84;
uniform float wind_sway : hint_range(0.0, 0.25) = 0.052;
uniform float wind_speed : hint_range(0.2, 4.0) = 1.65;
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.38;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.14;
uniform float vertex_ao_mix : hint_range(0.0, 1.0) = 0.68;
uniform bool ignore_vertex_color = false;
uniform bool tile_leaf_heart = false;
uniform bool hang_sway = false;

varying vec3 v_world_normal;

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

	if (wind_sway > 0.0001) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float h_w = hang_sway
			? smoothstep(0.25, 3.0, abs(min(VERTEX.y, 0.0)))
			: smoothstep(0.22, 2.6, max(VERTEX.y, 0.0));
		float r_w = hang_sway ? 1.0 : clamp(length(VERTEX.xz) * 0.50 + 0.30, 0.25, 1.15);
		float phase = wp.x * 0.46 + wp.z * 0.35 + VERTEX.y * 0.62;
		float g1 = sin(TIME * wind_speed + phase) * 0.66;
		float g2 = cos(TIME * (wind_speed * 1.73) - wp.z * 0.82 + wp.x * 0.58) * 0.34;
		float flutter = sin(TIME * 3.35 + VERTEX.x * 4.1 + VERTEX.z * 3.7) * 0.15;
		float disp = (g1 + g2 + flutter) * wind_sway * h_w * r_w;
		VERTEX.x += disp;
		VERTEX.z += disp * 0.58;
		VERTEX.y += abs(disp) * 0.10;
	}
}

void fragment() {
	// Keep blended radial outward canopy normal consistent on both sides of crossed cards
	vec3 radial_view_n = normalize((VIEW_MATRIX * vec4(normalize(v_world_normal), 0.0)).xyz);
	NORMAL = radial_view_n;

	vec2 uv = UV * uv_scale;
	if (tile_leaf_heart) {
		// Mirror-tile smoothly inside the dense opaque leaf heart [0.30..0.70] for continuous vine meshes
		vec2 tri = abs(fract(uv * 0.5) * 2.0 - 1.0);
		uv = vec2(0.30) + tri * 0.40;
	}
	vec4 tex = texture(albedo_tex, uv);

	vec3 v_ao = ignore_vertex_color
		? vec3(1.0)
		: mix(vec3(1.0), clamp(COLOR.rgb, vec3(0.68), vec3(1.06)), vertex_ao_mix);
	vec3 col = tex.rgb * tint.rgb * v_ao;

	ALBEDO = col;
	ALPHA = alpha_cutout ? tex.a : 1.0;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutout ? alpha_scissor : 0.0;

	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = FRONT_FACING ? normal_strength : (normal_strength * 0.45);

	float r_tex = texture(rough_tex, uv).r;
	ROUGHNESS = clamp(r_tex * (roughness_base / 0.84), 0.35, 0.98);
	METALLIC = 0.0;
	SPECULAR = 0.08;

	RIM = rim_strength;
	RIM_TINT = 0.72;
	BACKLIGHT = col * vec3(1.02, 1.08, 0.72) * backlight_strength;
}
