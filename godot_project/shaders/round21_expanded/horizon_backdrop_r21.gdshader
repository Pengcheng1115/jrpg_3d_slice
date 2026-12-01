shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;

// Round 21 360-degree Distant Horizon Panorama Curtain (seamless mirrored UV without side_fade gaps)

uniform sampler2D panorama_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 horizon_mist_color : source_color = vec3(0.910, 0.835, 0.700);
uniform vec3 canyon_depth_color : source_color = vec3(0.118, 0.227, 0.322); // #1E3A52
uniform vec3 distant_valley_tint : source_color = vec3(0.375, 0.570, 0.610);
uniform float mist_blend : hint_range(0.0, 0.55) = 0.07;
uniform float exposure_boost : hint_range(0.7, 1.4) = 0.98;

void fragment() {
	// Mirror UV.x cleanly across 0..1->1..0 so 360 cylinder has zero seam
	float ux = fract(UV.x * 2.0);
	float mx = (mod(floor(UV.x * 2.0), 2.0) > 0.5) ? (1.0 - ux) : ux;
	vec4 tex = texture(panorama_tex, vec2(clamp(mx, 0.005, 0.995), UV.y));
	vec3 col = tex.rgb * exposure_boost;

	float center_mask = exp(-pow((mx - 0.46) / 0.20, 2.0));
	float valley_ridge = smoothstep(0.45, 0.56, UV.y) * (1.0 - smoothstep(0.58, 0.72, UV.y));
	col = mix(col, mix(col, distant_valley_tint, 0.22), valley_ridge * center_mask);

	float horizon_band = exp(-pow((UV.y - 0.50) / 0.09, 2.0));
	col = mix(col, horizon_mist_color, horizon_band * mist_blend * center_mask);

	float bottom_canyon = smoothstep(0.68, 0.92, UV.y);
	col = mix(col, canyon_depth_color, bottom_canyon * 0.90);

	float top_fade = smoothstep(0.0, 0.04, UV.y);
	float bot_fade = 1.0 - smoothstep(0.90, 0.99, UV.y);
	float alpha = top_fade * bot_fade * tex.a;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
