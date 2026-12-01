shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Round 25 HD-2D Pixel World Double-Sided Variant (cull_disabled)
// Used for cloth awnings, hanging pennants, banners, and thin foliage cutouts.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_nearest, repeat_enable;

uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 2.5) = 0.9;
uniform bool alpha_cutout = false;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.82, 0.48);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.24;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.28;
uniform float wind_sway : hint_range(0.0, 0.25) = 0.0;

void vertex() {
	if (wind_sway > 0.0001) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float pin = clamp(UV.y, 0.0, 1.0);
		float gust = sin(TIME * 2.6 + wp.x * 0.75 + wp.z * 0.55) * 0.65
			+ cos(TIME * 4.3 + wp.x * 1.4 - wp.z * 0.9) * 0.35;
		VERTEX.x += gust * wind_sway * pin;
		VERTEX.z += gust * wind_sway * 0.55 * pin;
	}
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 uv = UV * uv_scale;
	vec4 tex = texture(albedo_tex, uv) * tint;

	ALBEDO = tex.rgb;
	ALPHA = alpha_cutout ? tex.a : 1.0;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;

	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;

	ROUGHNESS = clamp(texture(rough_tex, uv).r, 0.20, 0.98);
	METALLIC = 0.0;
	SPECULAR = 0.24;

	RIM = rim_strength;
	RIM_TINT = 0.65;
	BACKLIGHT = tex.rgb * shadow_warmth * 0.32;
	EMISSION = tex.rgb * emissive_color * emissive_strength;
}
