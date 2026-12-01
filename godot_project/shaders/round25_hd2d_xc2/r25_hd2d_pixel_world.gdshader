shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Round 25 HD-2D Pixel World Spatial Shader (cull_back)
// Strict filter_nearest (zero mipmap blur) with normal-mapped pixel relief,
// optional alpha scissor cutout, and subtle golden-hour rim/shadow warmth.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_nearest, repeat_enable;

uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 2.5) = 1.0;
uniform bool alpha_cutout = false;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.82, 0.48);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.18;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 tex = texture(albedo_tex, uv) * tint;

	ALBEDO = tex.rgb;
	ALPHA = alpha_cutout ? tex.a : 1.0;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;

	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;

	ROUGHNESS = clamp(texture(rough_tex, uv).r, 0.15, 0.98);
	METALLIC = 0.0;
	SPECULAR = 0.34;

	// Subtle golden-hour edge rim & warm shadow wrap without washing shadows
	RIM = rim_strength;
	RIM_TINT = 0.68;
	BACKLIGHT = tex.rgb * shadow_warmth * 0.22;

	// Crisp grazing highlight + optional emissive lantern/window glow
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	vec3 warm_rim_add = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * 0.06);
	EMISSION = tex.rgb * emissive_color * emissive_strength + warm_rim_add;
}
