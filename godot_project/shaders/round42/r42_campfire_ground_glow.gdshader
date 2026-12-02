shader_type spatial;
render_mode cull_back, depth_draw_never, blend_add, unshaded;

// Wave 3 Unshaded Additive Radial Daylight Campfire Illumination Pool
// - Casts unmistakable warm amber-orange firelight across surrounding dirt, hearth stones, and sit logs
//   even under bright Mediterranean daylight.

uniform vec3 ember_core : source_color = vec3(1.00, 0.50, 0.14);
uniform vec3 warm_halo : source_color = vec3(0.96, 0.32, 0.05);
uniform float intensity : hint_range(0.2, 2.5) = 1.05;

void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r = clamp(length(d), 0.0, 1.0);
	float ang = atan(d.y, d.x);

	float flicker = 0.92 + 0.08 * sin(TIME * 7.4 + sin(ang * 3.0) * 0.6);
	float core_w = pow(1.0 - smoothstep(0.0, 0.48, r), 1.35);
	float halo_w = pow(1.0 - smoothstep(0.0, 0.98, r), 1.85);

	vec3 col = mix(warm_halo, ember_core, core_w) * flicker * intensity;
	ALBEDO = col * (halo_w * 0.72 + core_w * 0.35);
	ALPHA = clamp((halo_w * 0.72 + core_w * 0.28) * flicker, 0.0, 0.95);
}
