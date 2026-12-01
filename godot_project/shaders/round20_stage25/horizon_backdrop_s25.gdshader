shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;

// Stage 2.5 Curved Distant Horizon Panorama Curtain
// Maps `s25_horizon_panorama.png` onto a distant cylindrical arc (R ~ 185m) behind the 3D canyon & town.
// Softly feathers top sky and lateral edges into the golden_hour_sky_s25 dome (zero hard edges!),
// blends golden twilight mist along the horizon band, and deepens the lower 20% into cool slate-blue
// canyon haze so the light bottom fade of the 2D painting never peeks beneath the 7-arch viaduct.

uniform sampler2D panorama_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 horizon_mist_color : source_color = vec3(0.933, 0.824, 0.635); // #EED2A2
uniform vec3 canyon_depth_color : source_color = vec3(0.180, 0.310, 0.435); // Deep misty gorge slate-blue
uniform float mist_blend : hint_range(0.0, 0.55) = 0.18;
uniform float exposure_boost : hint_range(0.7, 1.4) = 1.06;

void fragment() {
	vec4 tex = texture(panorama_tex, UV);
	vec3 col = tex.rgb * exposure_boost;

	// Blend soft warm golden twilight mist around the horizon valley band (V ~ 0.44..0.60)
	float horizon_band = exp(-pow((UV.y - 0.50) / 0.11, 2.0));
	col = mix(col, horizon_mist_color, horizon_band * mist_blend);

	// Replace the light cream fade in the bottom 18% of the panorama with deep misty canyon blue-slate
	// so looking through the 7 viaduct arches shows atmospheric canyon depth, never pale cream!
	float bottom_canyon = smoothstep(0.74, 0.96, UV.y);
	col = mix(col, canyon_depth_color, bottom_canyon * 0.86);

	// Smoothly feather lateral edges and top sky edge so there are ZERO hard rectangular borders
	float side_fade = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.92, 1.0, UV.x));
	float top_fade = smoothstep(0.02, 0.24, UV.y);
	float alpha = side_fade * top_fade * tex.a;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
