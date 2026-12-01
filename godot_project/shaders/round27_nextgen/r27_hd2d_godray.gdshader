shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Round 27 Next-Gen Volumetric Golden-Hour God-Ray Shaft Shader
// - Soft top/bottom/edge/Fresnel falloff so shafts never look like hard geometric cones
// - Gentle golden dust shimmer driven by u_anim_time

uniform vec3 ray_color : source_color = vec3(1.000, 0.792, 0.471); // #FFCA78
uniform float intensity : hint_range(0.0, 1.0) = 0.16;
uniform float dust_shimmer : hint_range(0.0, 1.0) = 0.28;
uniform float u_anim_time = -1.0;

float anim_t() {
	return (u_anim_time >= 0.0) ? u_anim_time : TIME;
}

void fragment() {
	float t = anim_t();

	// Vertical fade: soft onset near top source, long dreamy dissipation toward valley
	float fade_top = smoothstep(0.0, 0.18, UV.y);
	float fade_bot = pow(1.0 - smoothstep(0.20, 1.0, UV.y), 1.35);

	// Grazing-angle Fresnel fade: dissolves cylinder & cross-plane edges smoothly from any camera
	float view_align = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres_soft = pow(clamp(view_align, 0.0, 1.0), 1.65);

	// Gentle dust shimmer streaks inside the shaft
	float rib = 0.5 + 0.5 * sin(UV.x * 25.1327 + t * 0.45);
	float mote = 0.5 + 0.5 * sin(UV.y * 14.0 - t * 0.65 + UV.x * 12.566);
	float shimmer = mix(1.0, 0.76 + 0.42 * rib * mote, dust_shimmer);

	float alpha = clamp(fade_top * fade_bot * fres_soft * shimmer * intensity, 0.0, 1.0);
	ALBEDO = ray_color;
	ALPHA = alpha;
}
