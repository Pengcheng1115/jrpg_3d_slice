shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;

// Stage 3 Distant Horizon Panorama Curtain (loads s3_horizon_panorama.png)
// Renders the custom-painted tall right & left blue-teal alpine mountains, deep V-valley notch,
// and hand-painted golden-rimmed cumulus clouds without clipping peaks or outer margins.

uniform sampler2D panorama_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 horizon_mist_color : source_color = vec3(0.910, 0.835, 0.700);
uniform vec3 canyon_depth_color : source_color = vec3(0.118, 0.227, 0.322); // #1E3A52
uniform vec3 distant_valley_tint : source_color = vec3(0.375, 0.570, 0.610);
uniform float mist_blend : hint_range(0.0, 0.55) = 0.08;
uniform float exposure_boost : hint_range(0.7, 1.4) = 0.98;

void fragment() {
	vec4 tex = texture(panorama_tex, UV);
	vec3 col = tex.rgb * exposure_boost;

	// Very subtle cool atmospheric unification in the central distant notch without washing out side peaks
	float center_mask = exp(-pow((UV.x - 0.46) / 0.18, 2.0));
	float valley_ridge = smoothstep(0.45, 0.56, UV.y) * (1.0 - smoothstep(0.58, 0.72, UV.y));
	col = mix(col, mix(col, distant_valley_tint, 0.22), valley_ridge * center_mask);

	// Gentle twilight glow right along the distant V-valley horizon
	float horizon_band = exp(-pow((UV.y - 0.50) / 0.09, 2.0));
	col = mix(col, horizon_mist_color, horizon_band * mist_blend * center_mask);

	// Deepen bottom edge below UV.y = 0.70 into canyon abyss slate-blue behind bridge base
	float bottom_canyon = smoothstep(0.68, 0.92, UV.y);
	col = mix(col, canyon_depth_color, bottom_canyon * 0.90);

	// Minimal edge feather (outer 2% / top 3% / bottom 8%) so tall mountains & clouds are unclipped
	float side_fade = smoothstep(0.0, 0.02, UV.x) * (1.0 - smoothstep(0.98, 1.0, UV.x));
	float top_fade = smoothstep(0.0, 0.035, UV.y);
	float bot_fade = 1.0 - smoothstep(0.90, 0.99, UV.y);
	float alpha = side_fade * top_fade * bot_fade * tex.a;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
