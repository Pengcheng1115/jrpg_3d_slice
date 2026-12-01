shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Round 25 HD-2D Crisp Pixel-Quantized Water Shader
// Used for Windbell Fountain basin & jets, street drainage rills, and distant canyon river.

uniform vec3 deep_color : source_color = vec3(0.10, 0.40, 0.50);
uniform vec3 mid_color : source_color = vec3(0.18, 0.66, 0.74);
uniform vec3 shallow_color : source_color = vec3(0.46, 0.89, 0.93);
uniform vec3 foam_color : source_color = vec3(0.95, 0.99, 1.00);
uniform vec3 sun_glint_color : source_color = vec3(1.00, 0.90, 0.64);

uniform float pixel_density : hint_range(4.0, 64.0) = 24.0;
uniform bool world_space_pixels = true;
uniform bool radial_mode = false;
uniform vec2 flow_dir = vec2(0.0, 1.0);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.85;
uniform float foam_edge_width : hint_range(0.0, 0.35) = 0.09;
uniform float water_alpha : hint_range(0.4, 1.0) = 0.90;
uniform float u_anim_time = -1.0;

varying vec3 v_world_pos;

float anim_t() {
	return (u_anim_time >= 0.0) ? u_anim_time : TIME;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 37.91);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = anim_t() * flow_speed;
	vec2 base_coord = world_space_pixels ? v_world_pos.xz : (UV * 4.0);
	vec2 q_coord = floor(base_coord * pixel_density) / pixel_density;

	float ripple = 0.0;
	float edge_foam = 0.0;
	vec2 n_grad = vec2(0.0);

	if (radial_mode) {
		vec2 d_uv = (floor(UV * pixel_density) / pixel_density) - vec2(0.5);
		float r = length(d_uv) * 2.0;
		float n_r = noise2(q_coord * 1.9 + vec2(t * 0.4, -t * 0.5));
		float ring = 0.5 + 0.5 * sin(r * 16.0 - t * 4.2 + n_r * 2.6);
		ripple = ring * 0.65 + n_r * 0.35;
		float center_splash = 1.0 - smoothstep(0.10, 0.28, r);
		float rim_foam = smoothstep(1.0 - foam_edge_width, 0.98, r);
		edge_foam = clamp(max(center_splash * 0.82, rim_foam * 0.85), 0.0, 1.0);
		n_grad = normalize(d_uv + vec2(0.0001)) * cos(r * 16.0 - t * 4.2) * 0.16;
	} else {
		vec2 fdir = normalize(flow_dir + vec2(0.0001));
		vec2 p1 = q_coord * 1.4 - fdir * t * 1.1;
		vec2 p2 = q_coord * 2.7 + vec2(-fdir.y, fdir.x) * t * 0.45 - fdir * t * 0.7;
		float n1 = noise2(p1);
		float n2 = noise2(p2);
		ripple = n1 * 0.6 + n2 * 0.4;
		float edge_dist = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		float rim = 1.0 - smoothstep(0.0, max(0.005, foam_edge_width), edge_dist);
		float streak = step(0.76, n1 * 0.55 + n2 * 0.45);
		edge_foam = clamp(max(rim * (0.6 + 0.4 * n2), streak * 0.35), 0.0, 1.0);
		n_grad = vec2(n1 - 0.5, n2 - 0.5) * 0.22;
	}

	// 3 quantized pixel bands for authentic HD-2D water aesthetic
	vec3 col = deep_color;
	if (ripple > 0.46) {
		col = mid_color;
	}
	if (ripple > 0.68) {
		col = shallow_color;
	}

	// Crisp pixelated golden sun glints
	float glint_cell = hash21(floor(q_coord * pixel_density * 0.55) + floor(vec2(t * 3.0, -t * 2.2)));
	float glint_mask = step(0.955, glint_cell) * step(0.56, ripple);
	col = mix(col, sun_glint_color, glint_mask * 0.85);

	// Crisp white pixel foam crests
	float foam_step = step(0.52, edge_foam);
	col = mix(col, foam_color, foam_step * 0.90);

	ALBEDO = col;
	ALPHA = clamp(water_alpha + foam_step * 0.10, 0.0, 1.0);
	ROUGHNESS = mix(0.16, 0.55, foam_step);
	METALLIC = 0.04;
	SPECULAR = 0.52;
	EMISSION = sun_glint_color * (glint_mask * 0.35) + foam_color * (foam_step * 0.06);

	vec3 wn = normalize(vec3(n_grad.x, 1.0, n_grad.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
