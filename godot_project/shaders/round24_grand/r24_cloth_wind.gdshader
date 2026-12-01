shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Round 24 Cloth Wind Flutter Shader
// cloth_mode:
//   0 = Clothesline garments / banners (anchored at top UV.y <= 0.06 or local_y >= anchor_top_y)
//   1 = Plaza & alley festive pennant ropes (dark brown cord locked, bright pennants ripple)
//   2 = RetainingWallFacades vertical hanging banners (strictly masks Z < -32.8 & Y in [30.2, 32.36])
//   3 = Market stall awning rims (strictly locks posts/counters <= 2.05m; gently ripples outer canopy > 2.05m)

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform bool has_albedo_tex = false;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_vertex_color = true;

uniform int cloth_mode = 0;
uniform float u_anim_time = -1.0;
uniform float flutter_amp : hint_range(0.0, 0.25) = 0.065;
uniform float flutter_freq : hint_range(0.5, 8.0) = 3.2;
uniform float anchor_top_y = -999.0;
uniform float cloth_height = 0.72;
uniform float stall_min_y = 2.05;
uniform float stall_floor_y = 0.0;

varying vec3 v_world_pos;
varying float v_cloth_mask;

float anim_t() {
	return (u_anim_time >= 0.0) ? u_anim_time : TIME;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 43.21);
	return fract(p.x * p.y);
}

void vertex() {
	float t = anim_t();
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = 0.62 + 0.38 * sin(t * 0.85 + dot(world_pos.xz, vec2(0.09, 0.07)));

	float mask = 0.0;
	if (cloth_mode == 0) {
		// Clothesline garments / hanging flags: pin top edge cleanly to rope (via UV.y or anchor_top_y)
		float drop = (anchor_top_y < -500.0)
			? clamp(UV.y, 0.0, 1.25)
			: clamp((anchor_top_y - VERTEX.y) / max(cloth_height, 0.08), 0.0, 1.25);
		mask = smoothstep(0.03, 0.22, drop) * drop;
	} else if (cloth_mode == 1) {
		// Pennant ropes: dark brown rope cord (#4A3422 -> max linear <= 0.08) stays 100% locked;
		// bright colored triangular pennant flags ripple smoothly!
		float max_c = max(COLOR.r, max(COLOR.g, COLOR.b));
		mask = smoothstep(0.11, 0.22, max_c);
	} else if (cloth_mode == 2) {
		// RetainingWallFacades vertical banners only (Z < -32.8, Y in [30.2, 32.36], saturated banner cloth)
		float max_c = max(COLOR.r, max(COLOR.g, COLOR.b));
		float min_c = min(COLOR.r, min(COLOR.g, COLOR.b));
		float chroma = max_c - min_c;
		float is_green = step(max(COLOR.r, COLOR.b) * 1.12, COLOR.g);
		float in_zone = step(world_pos.z, -32.80) * step(30.20, world_pos.y) * step(world_pos.y, 32.36);
		float h_drop = clamp((32.38 - world_pos.y) / 1.95, 0.0, 1.0);
		mask = in_zone * smoothstep(0.16, 0.28, chroma) * (1.0 - is_green) * h_drop;
	} else {
		// Market stall awning overhangs: counters and wooden posts below stall_min_y stay 100% solid
		float local_h = (stall_floor_y > 0.01) ? (world_pos.y - stall_floor_y) : VERTEX.y;
		float above_posts = smoothstep(stall_min_y, stall_min_y + 0.18, local_h);
		float rad = length(VERTEX.xz);
		float outer_rim = (stall_floor_y > 0.01) ? 1.0 : smoothstep(0.55, 1.35, rad);
		// Keep roof ridge apex steady while eave skirts ripple cleanly
		float not_apex = (stall_floor_y > 0.01) ? 1.0 : (1.0 - smoothstep(2.65, 3.05, local_h));
		mask = above_posts * outer_rim * (0.35 + 0.65 * not_apex);
	}

	v_cloth_mask = clamp(mask, 0.0, 1.2);
	if (v_cloth_mask > 0.002) {
		float phase = world_pos.x * 2.1 + world_pos.z * 1.7 + world_pos.y * 1.4;
		float w1 = sin(t * flutter_freq + phase);
		float w2 = cos(t * (flutter_freq * 1.78) - world_pos.x * 3.4 + world_pos.y * 2.3) * 0.42;
		float wave = (w1 + w2) * gust * flutter_amp * v_cloth_mask;
		float billow = sin(t * (flutter_freq * 0.72) + world_pos.x * 0.9) * gust * flutter_amp * 0.55 * v_cloth_mask;

		vec3 w_delta = vec3(billow * 0.65 + wave * 0.48, wave * 0.16, wave * 0.85 + billow * 0.45);
		if (cloth_mode == 3) {
			// Gentle vertical eave hem ripple on awnings
			w_delta = vec3(wave * 0.35, sin(t * flutter_freq + phase) * gust * flutter_amp * 0.45 * v_cloth_mask, wave * 0.35);
		}
		VERTEX += mat3(inverse(MODEL_MATRIX)) * w_delta;
	}

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 tex_col = has_albedo_tex ? texture(albedo_texture, UV).rgb : vec3(1.0);
	vec3 vc = use_vertex_color ? COLOR.rgb : vec3(1.0);
	vec3 col = tex_col * albedo_color.rgb * vc;

	// Subtle woven linen texture on cloth surfaces
	vec2 q = floor(v_world_pos.xz / 0.04 + 0.001);
	float weave = (mod(q.x + q.y + floor(v_world_pos.y / 0.04), 2.0) - 0.5) * 0.045 * clamp(v_cloth_mask, 0.0, 1.0);
	col *= (1.0 + weave);

	ALBEDO = clamp(col, vec3(0.015), vec3(0.96));
	ROUGHNESS = mix(0.88, 0.95, clamp(v_cloth_mask, 0.0, 1.0));
	METALLIC = 0.0;
	SPECULAR = mix(0.15, 0.08, clamp(v_cloth_mask, 0.0, 1.0));
}
