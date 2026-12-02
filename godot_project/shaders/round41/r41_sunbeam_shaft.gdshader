shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Round 41 Lightweight Sunlit Mediterranean Volumetric God-Ray Shaft Shader
// - Ultra-cheap additive arithmetic (zero extra texture reads) for smooth RTX 3060 frame times.
// - Smooth view-angle Fresnel edge softening + camera near/far distance attenuation.

uniform vec3 ray_color : source_color = vec3(1.00, 0.88, 0.64);
uniform float intensity : hint_range(0.0, 0.8) = 0.14;
uniform float dust_shimmer : hint_range(0.0, 1.0) = 0.24;
uniform float near_fade_start : hint_range(0.5, 12.0) = 2.5;
uniform float near_fade_end : hint_range(2.0, 24.0) = 7.5;
uniform float far_fade_start : hint_range(20.0, 160.0) = 48.0;
uniform float far_fade_end : hint_range(35.0, 240.0) = 110.0;
uniform float u_anim_time = -1.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = (u_anim_time >= 0.0) ? u_anim_time : TIME;

	// Vertical dissipation from canopy/window crown to sunlit ground
	float fade_top = smoothstep(0.0, 0.18, UV.y);
	float fade_bot = pow(1.0 - smoothstep(0.24, 1.0, UV.y), 1.4);

	// Grazing-angle view fade eliminates harsh cone/card silhouettes
	float view_align = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres_soft = pow(clamp(view_align, 0.0, 1.0), 1.85);

	// Distance fade so shafts never pop in/out or blind the camera up close
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float near_fade = smoothstep(near_fade_start, max(near_fade_end, near_fade_start + 0.5), cam_dist);
	float far_fade = 1.0 - smoothstep(far_fade_start, max(far_fade_end, far_fade_start + 1.0), cam_dist);

	// Gentle sunlit dust mote shimmer streaks
	float rib = 0.5 + 0.5 * sin(UV.x * 25.1327 + t * 0.42);
	float mote = 0.5 + 0.5 * sin(UV.y * 12.566 - t * 0.58 + UV.x * 18.8495);
	float shimmer = mix(1.0, 0.78 + 0.36 * rib * mote, dust_shimmer);

	float alpha = clamp(fade_top * fade_bot * fres_soft * near_fade * far_fade * shimmer * intensity, 0.0, 1.0);
	ALBEDO = ray_color;
	ALPHA = alpha;
}
