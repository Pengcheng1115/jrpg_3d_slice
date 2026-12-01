shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D palette_tex : source_color, filter_nearest;
uniform float lantern_glow : hint_range(0.0, 8.0) = 1.8;

void fragment() {
	vec3 pal = texture(palette_tex, UV).rgb;
	vec3 base = pal * COLOR.rgb;
	// Isolate warm yellow-gold lantern glass panes from palette_v5 (#DEA04B / #D7A94A)
	float is_pane = smoothstep(0.14, 0.28, pal.r - pal.b) * step(0.32, pal.r) * step(0.24, pal.g);
	ALBEDO = base;
	EMISSION = mix(vec3(0.0), vec3(1.0, 0.72, 0.30) * lantern_glow, is_pane);
	ROUGHNESS = mix(0.84, 0.24, is_pane);
	SPECULAR = mix(0.15, 0.28, is_pane);
}
