shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Round 38 Smooth Foreground Foliage Corridor-Fade Shader
// - Full visual superset of r29_foliage_3d.gdshader (sharp-bilinear pixel_aa_uv, anisotropic mipmaps,
//   soft radial canopy normals, gentle wind sway, zero shimmer).
// - Adds a smooth GPU camera-to-player corridor fade (`occ_fade_active`, `occ_cam_pos`, `occ_focus_pos`)
//   that works seamlessly across BOTH individual tree meshes AND R33 MultiMeshInstance3D foliage batches:
//   gently thins/opens pine & oak canopies directly between camera and hero so solid full-color heroes
//   shine clearly right through lush framing leaves without triggering blue occlusion silhouettes.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool alpha_cutout = true;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.45;
uniform float normal_strength : hint_range(0.0, 0.50) = 0.46;
uniform float roughness_base : hint_range(0.48, 1.0) = 0.86;
uniform float wind_sway : hint_range(0.0, 0.25) = 0.010;
uniform float wind_speed : hint_range(0.2, 4.0) = 0.85;
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.36;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.14;
uniform float vertex_ao_mix : hint_range(0.0, 1.0) = 0.68;
uniform bool ignore_vertex_color = false;
uniform bool tile_leaf_heart = false;
uniform bool hang_sway = false;

uniform bool occ_fade_active = false;
uniform vec3 occ_cam_pos = vec3(0.0, 0.0, 0.0);
uniform vec3 occ_focus_pos = vec3(0.0, 0.0, 0.0);
uniform float occ_radius_m : hint_range(0.5, 6.0) = 2.65;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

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

float _bayer4(vec2 frag_xy) {
	int x = int(mod(floor(frag_xy.x), 4.0));
	int y = int(mod(floor(frag_xy.y), 4.0));
	int idx = y * 4 + x;
	const float m[16] = float[16](
		0.03125, 0.53125, 0.15625, 0.65625,
		0.78125, 0.28125, 0.90625, 0.40625,
		0.21875, 0.71875, 0.09375, 0.59375,
		0.96875, 0.46875, 0.84375, 0.34375
	);
	return m[idx];
}

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

	if (wind_sway > 0.0001) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float h_w = hang_sway
			? smoothstep(0.25, 3.0, abs(min(VERTEX.y, 0.0)))
			: smoothstep(0.22, 2.6, max(VERTEX.y, 0.0));
		float r_w = hang_sway ? 1.0 : clamp(length(VERTEX.xz) * 0.50 + 0.30, 0.25, 1.15);
		float phase = wp.x * 0.46 + wp.z * 0.35 + VERTEX.y * 0.62;
		float g1 = sin(TIME * wind_speed + phase) * 0.66;
		float g2 = cos(TIME * (wind_speed * 1.73) - wp.z * 0.82 + wp.x * 0.58) * 0.34;
		float flutter = sin(TIME * 3.35 + VERTEX.x * 4.1 + VERTEX.z * 3.7) * 0.02;
		float disp = (g1 + g2 + flutter) * wind_sway * h_w * r_w;
		VERTEX.x += disp;
		VERTEX.z += disp * 0.58;
		VERTEX.y += abs(disp) * 0.10;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float corridor_fade = 0.0;
	if (occ_fade_active) {
		vec3 ab = occ_focus_pos - occ_cam_pos;
		float ab_len_sq = dot(ab, ab);
		if (ab_len_sq > 2.25) {
			float t = dot(v_world_pos - occ_cam_pos, ab) / ab_len_sq;
			if (t > 0.04 && t < 0.94) {
				vec3 closest = occ_cam_pos + ab * t;
				float d_perp = length(v_world_pos - closest);
				if (d_perp < occ_radius_m) {
					float radial = smoothstep(occ_radius_m, occ_radius_m * 0.28, d_perp);
					float end_taper = smoothstep(0.04, 0.14, t) * smoothstep(0.94, 0.80, t);
					corridor_fade = radial * end_taper;
					// Smooth feathered peek window: core opens cleanly so solid heroes shine through with zero blue silhouette,
					// outer canopy ring feathers delicately with ordered screen-space dissolve.
					float b = _bayer4(FRAGCOORD.xy);
					if (b < corridor_fade * 0.96) {
						discard;
					}
				}
			}
		}
	}

	vec3 radial_view_n = normalize((VIEW_MATRIX * vec4(normalize(v_world_normal), 0.0)).xyz);
	NORMAL = radial_view_n;

	vec2 uv = UV * uv_scale;
	if (tile_leaf_heart) {
		vec2 tri = abs(fract(uv * 0.5) * 2.0 - 1.0);
		uv = vec2(0.30) + tri * 0.40;
	}

	vec2 tsize = max(vec2(textureSize(albedo_tex, 0)), vec2(1.0));
	vec2 aa_uv = pixel_aa_uv(uv, tsize);
	vec2 duv_x = dFdx(uv);
	vec2 duv_y = dFdy(uv);

	vec4 tex = textureGrad(albedo_tex, aa_uv, duv_x, duv_y);

	vec3 v_ao = ignore_vertex_color
		? vec3(1.0)
		: mix(vec3(1.0), clamp(COLOR.rgb, vec3(0.68), vec3(1.06)), vertex_ao_mix);
	vec3 col = tex.rgb * tint.rgb * v_ao;

	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float nrm_fade = 1.0 - smoothstep(12.0, 48.0, cam_dist);
	float eff_alpha = clamp(tex.a + 0.10 * smoothstep(16.0, 56.0, cam_dist) * step(0.08, tex.a), 0.0, 1.0);

	ALBEDO = col;
	ALPHA = alpha_cutout ? eff_alpha : 1.0;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutout ? mix(alpha_scissor, 0.72, corridor_fade * 0.55) : 0.0;

	NORMAL_MAP = textureGrad(normal_tex, aa_uv, duv_x, duv_y).rgb;
	float base_nrm = clamp(normal_strength, 0.0, 0.50) * mix(0.25, 1.0, nrm_fade);
	NORMAL_MAP_DEPTH = FRONT_FACING ? base_nrm : (base_nrm * 0.45);

	float r_tex = textureGrad(rough_tex, aa_uv, duv_x, duv_y).r;
	ROUGHNESS = clamp(r_tex * (roughness_base / 0.84), 0.48, 0.98);
	METALLIC = 0.0;
	SPECULAR = 0.06;

	RIM = rim_strength;
	RIM_TINT = 0.72;
	BACKLIGHT = col * vec3(1.02, 1.08, 0.72) * backlight_strength;
}
