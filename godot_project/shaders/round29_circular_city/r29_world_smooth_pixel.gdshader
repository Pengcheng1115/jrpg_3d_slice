shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Round 29 Smooth-Pixel Anti-Aliased World Spatial Shader (Strictly Opaque Early-Z)
// - filter_linear_mipmap_anisotropic + derivative-aware sharp-bilinear pixel_aa_uv
// - Crisp pixel art up close, 100% shimmer-free at mid/far angles & distances
// - Distance-attenuated normal strength (<= 0.50), low specular (<= 0.14), matte roughness (>= 0.48)
// - World-space 2-octave macro weathering breakup (0.91..1.08)
// - Strictly opaque (NO ALPHA assignment!)

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 0.50) = 0.48;
uniform float specular_strength : hint_range(0.0, 0.14) = 0.12;
uniform float roughness_min : hint_range(0.48, 0.98) = 0.48;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.86, 0.56);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.11;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float r29_hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float r29_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = r29_hash31(i);
	float n100 = r29_hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = r29_hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = r29_hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = r29_hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = r29_hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = r29_hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = r29_hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

vec2 pixel_aa_uv(vec2 uv, vec2 tex_size) {
	vec2 px = uv * tex_size;
	vec2 fw = max(fwidth(px), vec2(0.0001));
	vec2 i = floor(px);
	vec2 f = fract(px);
	vec2 half_w = 0.5 * clamp(fw, vec2(0.001), vec2(1.0));
	vec2 f_aa = clamp(f / (2.0 * half_w), vec2(0.0), vec2(0.5))
		+ clamp((f - (1.0 - half_w)) / (2.0 * half_w), vec2(0.0), vec2(0.5));
	return (i + f_aa) / tex_size;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec2 tsize = max(vec2(textureSize(albedo_tex, 0)), vec2(1.0));
	vec2 aa_uv = pixel_aa_uv(uv, tsize);
	vec2 duv_x = dFdx(uv);
	vec2 duv_y = dFdy(uv);

	vec4 tex = textureGrad(albedo_tex, aa_uv, duv_x, duv_y) * tint * COLOR;
	float mn = r29_noise3(v_world_pos * 0.14) * 0.65 + r29_noise3(v_world_pos * 0.37 + vec3(5.3, 2.1, 9.7)) * 0.35;
	tex.rgb *= mix(0.91, 1.08, mn);
	tex.rgb *= mix(0.88, 1.0, clamp(fade_alpha, 0.0, 1.0));

	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float nrm_fade = 1.0 - smoothstep(14.0, 52.0, cam_dist);

	ALBEDO = tex.rgb;
	NORMAL_MAP = textureGrad(normal_tex, aa_uv, duv_x, duv_y).rgb;
	NORMAL_MAP_DEPTH = clamp(normal_strength, 0.0, 0.50) * mix(0.28, 1.0, nrm_fade);

	float r_sample = textureGrad(rough_tex, aa_uv, duv_x, duv_y).r;
	ROUGHNESS = clamp(r_sample, clamp(roughness_min, 0.48, 0.98), 0.98);
	METALLIC = 0.0;
	SPECULAR = clamp(specular_strength, 0.0, 0.14) * mix(0.55, 1.0, nrm_fade);

	float sun_face = smoothstep(
		0.32, 0.88,
		clamp(dot(normalize(v_world_normal), normalize(-vec3(0.62, -0.34, -0.71))) * 0.5 + 0.5, 0.0, 1.0)
	);
	RIM = rim_strength * sun_face;
	RIM_TINT = 0.68;
	BACKLIGHT = tex.rgb * shadow_warmth;

	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.2);
	vec3 warm_rim_add = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * sun_face * 0.06);
	EMISSION = tex.rgb * emissive_color * emissive_strength + warm_rim_add;
}
