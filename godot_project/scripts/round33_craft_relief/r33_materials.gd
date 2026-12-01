extends R32Materials
class_name R33Materials

## Round 33 Architectural Relief, Height Parallax, Stochastic Meadow & 3D Grass Material Library.
## - Prioritizes Round 33 de-striped grass & height/AO-packed masonry textures in `R33_TEX_DIR`,
##   falling back cleanly to R27 -> R26 -> R25 for all other world textures.
## - Upgrades BOTH single-mesh (`r33_world_relief.gdshader`) AND mega-batched Texture2DArray
##   world shaders (`R33_MEGA_WORLD_CB` / `R33_MEGA_WORLD_DB`) to detect `rough.a` via mip 5:
##     * A=200 (0.66..0.88): 2-step steep parallax (early-out >= 26m or grazing view_ts.z <= 0.25,
##       smooth 14..26m fade), rough.b cavity AO (0.68..1.04), 0.80 normal depth (32..64m fade),
##       and sunlit stone bevel rim.
##     * A=128 (0.38..0.62): Dual-scale ~37-deg rotated stochastic grass albedo blend (early-out >= 32m,
##       smooth 20..32m fade) + macro sunlit/moss meadow patch variation (0.84..1.14).
##     * A=255 (> 0.90): Legacy smooth-pixel shading (normal up to 0.58, fade 28..58m).
## - Provides `get_grass_blades_3d_mat(is_flower)` (`r33_grass_blades_3d.gdshader`) and
##   `get_cutcap_dark_mat()` (deep charcoal-timber architectural cutaway section cap).

const R33_TEX_DIR: String = "res://assets/round33_craft_relief/textures"
const SHADER_R33_WORLD_RELIEF: String = "res://shaders/round33_craft_relief/r33_world_relief.gdshader"
const SHADER_R33_GRASS_BLADES: String = "res://shaders/round33_craft_relief/r33_grass_blades_3d.gdshader"

const R33_STONE_PARALLAX_KEYS: Dictionary = {
	"cobble_street": 0.036,
	"plaza_flagstone": 0.026,
	"stone_foundation": 0.032,
	"curb_stone": 0.032,
	"hearth_brick_stone": 0.032,
}

const _R33_NOISE2_GLSL := """
float r33_hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float r33_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(r33_hash21(i), r33_hash21(i + vec2(1.0, 0.0)), f.x),
		mix(r33_hash21(i + vec2(0.0, 1.0)), r33_hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}
"""

const _R33_PIXEL_AA_GRAD_GLSL := """
vec2 pixel_aa_uv_grad(vec2 uv_in, vec2 tex_size, vec2 duv_x, vec2 duv_y) {
	vec2 px = uv_in * tex_size;
	vec2 fw = max((abs(duv_x) + abs(duv_y)) * tex_size, vec2(0.0001));
	vec2 i = floor(px);
	vec2 f = fract(px);
	vec2 half_w = 0.5 * clamp(fw, vec2(0.001), vec2(1.0));
	vec2 f_aa = clamp(f / (2.0 * half_w), vec2(0.0), vec2(0.5))
		+ clamp((f - (1.0 - half_w)) / (2.0 * half_w), vec2(0.0), vec2(0.5));
	return (i + f_aa) / tex_size;
}
"""

var _r33_loaded_base_keys: Dictionary = {}
var _r33_single_shaders_ready: bool = false
var _r33_batch_shaders_ready: bool = false
var _cutcap_dark_mat: ShaderMaterial = null
var _grass_blades_mat: ShaderMaterial = null
var _wildflowers_mat: ShaderMaterial = null


func _resolve_world_tex_path(filename: String) -> String:
	var p33: String = R33_TEX_DIR.path_join(filename)
	if _res_exists_on_disk(p33):
		var base_k: String = filename.trim_suffix(".png").trim_suffix("_normal").trim_suffix("_rough")
		_r33_loaded_base_keys[base_k] = true
		return p33
	return super._resolve_world_tex_path(filename)


func _is_world_cb_shader(sh: Shader) -> bool:
	if sh == null:
		return false
	if sh == _world_single_cb_shader or sh.resource_path == SHADER_R33_WORLD_RELIEF:
		return true
	return super._is_world_cb_shader(sh)


func _build_r33_world_shader_code(
	is_array: bool,
	cull_mode: String,
	nrm_s: String,
	spec_s: String,
	flip_s: String,
	has_sway: bool,
	alpha_cut: bool,
	radd_s: String
) -> String:
	var sampler_decl: String
	var tsize_expr: String
	var base_uv_expr: String
	var flag_sample: String
	var sample_rough_at: String
	var sample_albedo_at: String
	var sample_normal_at: String
	var color_mul: String
	var fade_u: String
	var fade_mul: String
	var em_expr: String
	var vert_uv2: String
	var varying_uv2: String

	if is_array:
		sampler_decl = """uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_arr : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;"""
		varying_uv2 = "varying float v_layer;\nvarying float v_emissive;"
		vert_uv2 = "\n\tv_layer = UV2.x;\n\tv_emissive = UV2.y;"
		tsize_expr = "max(vec2(textureSize(albedo_arr, 0).xy), vec2(1.0))"
		base_uv_expr = "UV"
		flag_sample = "textureLod(rough_arr, vec3(uv, round(v_layer)), 5.0).a"
		sample_rough_at = "textureGrad(rough_arr, vec3(%s, round(v_layer)), %s, %s)"
		sample_albedo_at = "textureGrad(albedo_arr, vec3(%s, round(v_layer)), %s, %s)"
		sample_normal_at = "textureGrad(normal_arr, vec3(%s, round(v_layer)), %s, %s)"
		color_mul = "COLOR"
		fade_u = ""
		fade_mul = ""
		em_expr = "tex.rgb * emissive_color * v_emissive + warm_rim_add"
	else:
		sampler_decl = """uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);"""
		varying_uv2 = ""
		vert_uv2 = ""
		tsize_expr = "max(vec2(textureSize(albedo_tex, 0)), vec2(1.0))"
		base_uv_expr = "UV * uv_scale"
		flag_sample = "textureLod(rough_tex, uv, 5.0).a"
		sample_rough_at = "textureGrad(rough_tex, %s, %s, %s)"
		sample_albedo_at = "textureGrad(albedo_tex, %s, %s, %s)"
		sample_normal_at = "textureGrad(normal_tex, %s, %s, %s)"
		color_mul = "tint * COLOR"
		fade_u = "uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;\nuniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;\nuniform float roughness_min : hint_range(0.48, 0.98) = 0.48;"
		fade_mul = "\n\ttex.rgb *= mix(0.88, 1.0, clamp(fade_alpha, 0.0, 1.0));"
		em_expr = "tex.rgb * emissive_color * emissive_strength + warm_rim_add"

	var r_min_expr: String = "0.48" if is_array else "clamp(roughness_min, 0.48, 0.98)"
	var sway_u: String = "uniform float wind_sway : hint_range(0.0, 0.25) = 0.0;" if has_sway else ""
	var sway_v: String = """
	if (wind_sway > 0.0001) {
		float pin = clamp(UV.y, 0.0, 1.0);
		float gust = sin(TIME * 2.6 + v_world_pos.x * 0.75 + v_world_pos.z * 0.55) * 0.65
			+ cos(TIME * 4.3 + v_world_pos.x * 1.4 - v_world_pos.z * 0.9) * 0.35;
		VERTEX.x += gust * wind_sway * pin;
		VERTEX.z += gust * wind_sway * 0.55 * pin;
	}""" if has_sway else ""

	var cut_u: String = "uniform bool alpha_cutout = true;\nuniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;" if alpha_cut else ""
	var cut_frag: String = "\n\tALPHA = alpha_cutout ? tex.a : 1.0;\n\tALPHA_SCISSOR_THRESHOLD = alpha_scissor;" if alpha_cut else ""

	var h_cur_s: String = sample_rough_at % ["cur_uv", "duv_x", "duv_y"]
	var alb_st_s: String = sample_albedo_at % ["aa_uv", "duv_x", "duv_y"]
	var nrm_st_s: String = sample_normal_at % ["aa_uv", "duv_x", "duv_y"]
	var rgh_st_s: String = sample_rough_at % ["aa_uv", "duv_x", "duv_y"]

	var alb_ga_s: String = sample_albedo_at % ["aa_uv_a", "duv_x", "duv_y"]
	var alb_gb_s: String = sample_albedo_at % ["aa_uv_b", "duv_bx", "duv_by"]
	var nrm_ga_s: String = sample_normal_at % ["aa_uv_a", "duv_x", "duv_y"]
	var rgh_ga_s: String = sample_rough_at % ["aa_uv_a", "duv_x", "duv_y"]

	return """shader_type spatial;
render_mode %s, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
%s
uniform float normal_strength : hint_range(0.0, 1.20) = %s;
uniform float specular_strength : hint_range(0.0, 0.14) = %s;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.86, 0.56);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.11;
uniform float parallax_depth : hint_range(0.0, 0.08) = 0.030;
%s
%s
%s
%s
varying vec3 v_world_pos;
varying vec3 v_world_normal;
%s
%s
void vertex() {%s
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);%s
}
void fragment() {
	%s
	vec2 uv = %s;
	vec2 tsize = %s;
	vec2 duv_x = dFdx(uv);
	vec2 duv_y = dFdy(uv);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float r_flag = %s;
	bool is_stone_relief = (r_flag >= 0.66 && r_flag <= 0.88);
	bool is_grass_stochastic = (r_flag >= 0.38 && r_flag <= 0.62);
	float sun_face = smoothstep(0.32, 0.88, clamp(dot(normalize(v_world_normal), normalize(-vec3(0.62, -0.34, -0.71))) * 0.5 + 0.5, 0.0, 1.0));
	vec2 wp2 = v_world_pos.xz + vec2(v_world_pos.y * 0.43, v_world_pos.y * 0.71);
	vec4 tex;
	vec3 nrm_rgb;
	float eff_nrm_depth;
	float eff_rough;
	float eff_spec;
	vec3 bevel_rim_add = vec3(0.0);
	if (is_stone_relief) {
		vec2 uv_eff = uv;
		if (cam_dist < 26.0) {
			vec3 n_vs = normalize(NORMAL);
			vec3 t_fb = normalize(cross(n_vs, abs(n_vs.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
			vec3 t_vs = length(TANGENT) > 0.001 ? normalize(TANGENT) : t_fb;
			vec3 b_vs = length(BINORMAL) > 0.001 ? normalize(BINORMAL) : normalize(cross(n_vs, t_vs));
			vec3 view_ts = vec3(dot(VIEW, t_vs), dot(VIEW, b_vs), dot(VIEW, n_vs));
			if (view_ts.z > 0.25) {
				float p_fade = 1.0 - smoothstep(14.0, 26.0, cam_dist);
				float p_scale = parallax_depth * p_fade * smoothstep(0.25, 0.48, view_ts.z);
				if (p_scale > 0.0006) {
					vec2 p_dir = clamp(view_ts.xy / max(view_ts.z, 0.34), vec2(-1.3), vec2(1.3)) * p_scale;
					float layer_depth = 0.50;
					float cur_layer = 0.0;
					float prev_d = 1.0;
					vec2 delta_uv = p_dir * layer_depth;
					vec2 cur_uv = uv;
					float d_cur = 1.0 - %s.g;
					for (int si = 0; si < 2; si++) {
						if (cur_layer < d_cur) {
							prev_d = d_cur - cur_layer;
							cur_uv -= delta_uv;
							cur_layer += layer_depth;
							d_cur = 1.0 - %s.g;
						}
					}
					float after_d = d_cur - cur_layer;
					float denom_d = prev_d - after_d;
					float interp_w = (after_d < 0.0 && denom_d > 0.0001) ? clamp(-after_d / denom_d, 0.0, 1.0) : 0.0;
					vec2 final_uv = mix(cur_uv, cur_uv + delta_uv, interp_w);
					vec2 max_off = vec2(max(parallax_depth, 0.028) * 1.35);
					uv_eff = uv + clamp(final_uv - uv, -max_off, max_off);
				}
			}
		}
		vec2 aa_uv = pixel_aa_uv_grad(uv_eff, tsize, duv_x, duv_y);
		tex = %s * %s;
		nrm_rgb = %s.rgb;
		vec4 r_sample = %s;
		float mn = r33_noise2(wp2 * 0.16);
		tex.rgb *= mix(0.92, 1.07, mn);
		tex.rgb *= mix(0.68, 1.04, smoothstep(0.37, 0.96, r_sample.b));
		float nrm_fade_stone = 1.0 - smoothstep(32.0, 64.0, cam_dist);
		eff_nrm_depth = clamp(max(normal_strength, 0.80), 0.0, 0.86) * mix(0.32, 1.0, nrm_fade_stone);
		eff_rough = clamp(r_sample.r, %s, 0.98);
		eff_spec = clamp(specular_strength, 0.0, 0.14) * mix(0.55, 1.0, nrm_fade_stone);
		if (cam_dist < 48.0) {
			float top_rim = smoothstep(0.64, 0.92, r_sample.g) * sun_face * nrm_fade_stone;
			bevel_rim_add = tex.rgb * vec3(0.08, 0.065, 0.045) * top_rim;
		}
	} else if (is_grass_stochastic) {
		vec2 aa_uv_a = pixel_aa_uv_grad(uv, tsize, duv_x, duv_y);
		vec4 tex_a = %s;
		nrm_rgb = %s.rgb;
		eff_rough = clamp(%s.r, 0.76, 0.98);
		float stoch_fade = 1.0 - smoothstep(20.0, 32.0, cam_dist);
		if (cam_dist < 32.0 && stoch_fade > 0.01) {
			float c37 = 0.7986355;
			float s37 = 0.6018150;
			vec2 uv_rot = vec2(uv.x * c37 - uv.y * s37, uv.x * s37 + uv.y * c37) * 0.61 + vec2(0.37, 0.71);
			vec2 duv_bx = vec2(duv_x.x * c37 - duv_x.y * s37, duv_x.x * s37 + duv_x.y * c37) * 0.61;
			vec2 duv_by = vec2(duv_y.x * c37 - duv_y.y * s37, duv_y.x * s37 + duv_y.y * c37) * 0.61;
			vec2 aa_uv_b = pixel_aa_uv_grad(uv_rot, tsize, duv_bx, duv_by);
			float stoch_w = smoothstep(0.22, 0.78, r33_noise2(v_world_pos.xz * 0.22 + vec2(1.7, 4.3))) * stoch_fade;
			vec4 tex_b = %s;
			tex = mix(tex_a, tex_b, stoch_w) * %s;
		} else {
			tex = tex_a * %s;
		}
		float meadow_n = r33_noise2(v_world_pos.xz * 0.085) * 0.68 + r33_noise2(v_world_pos.xz * 0.22 + vec2(7.1, 13.3)) * 0.32;
		tex.rgb *= mix(vec3(0.84, 0.90, 0.81), vec3(1.14, 1.12, 0.97), smoothstep(0.18, 0.84, meadow_n));
		float nrm_fade_g = 1.0 - smoothstep(22.0, 48.0, cam_dist);
		eff_nrm_depth = 0.42 * mix(0.25, 1.0, nrm_fade_g);
		eff_spec = clamp(specular_strength * 0.55, 0.0, 0.08) * mix(0.45, 1.0, nrm_fade_g);
	} else {
		vec2 aa_uv = pixel_aa_uv_grad(uv, tsize, duv_x, duv_y);
		tex = %s * %s;
		float mn = r33_noise2(wp2 * 0.16);
		tex.rgb *= mix(0.92, 1.08, mn);
		nrm_rgb = %s.rgb;
		float nrm_fade_leg = 1.0 - smoothstep(28.0, 58.0, cam_dist);
		eff_nrm_depth = clamp(normal_strength, 0.0, 0.58) * mix(0.28, 1.0, nrm_fade_leg);
		eff_rough = clamp(%s.r, %s, 0.98);
		eff_spec = clamp(specular_strength, 0.0, 0.14) * mix(0.55, 1.0, nrm_fade_leg);
	}%s
	ALBEDO = tex.rgb + bevel_rim_add;%s
	NORMAL_MAP = nrm_rgb;
	NORMAL_MAP_DEPTH = eff_nrm_depth;
	ROUGHNESS = eff_rough;
	METALLIC = 0.0;
	SPECULAR = eff_spec;
	RIM = rim_strength * sun_face;
	RIM_TINT = 0.68;
	BACKLIGHT = tex.rgb * shadow_warmth;
	float ndv_inv = max(0.0, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	float fres = ndv_inv * ndv_inv * ndv_inv;
	vec3 warm_rim_add = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * sun_face * %s);
	EMISSION = %s;
}
""" % [
		cull_mode, sampler_decl, nrm_s, spec_s,
		fade_u, sway_u, cut_u, varying_uv2,
		_R33_NOISE2_GLSL, _R33_PIXEL_AA_GRAD_GLSL,
		vert_uv2, sway_v, flip_s,
		base_uv_expr, tsize_expr, flag_sample,
		h_cur_s, h_cur_s,
		alb_st_s, color_mul, nrm_st_s, rgh_st_s, r_min_expr,
		alb_ga_s, nrm_ga_s, rgh_ga_s,
		alb_gb_s, color_mul, color_mul,
		alb_st_s, color_mul, nrm_st_s, rgh_st_s, r_min_expr,
		fade_mul, cut_frag, radd_s, em_expr,
	]


func _ensure_single_world_shaders() -> void:
	if _world_single_cb_shader != null and _world_single_db_shader != null and _r33_single_shaders_ready:
		return
	_single_shaders_enhanced = true
	_r33_single_shaders_ready = true

	_world_single_cb_shader = _get_shader(SHADER_R33_WORLD_RELIEF)
	if _world_single_cb_shader == null:
		_world_single_cb_shader = Shader.new()
		_world_single_cb_shader.code = _build_r33_world_shader_code(
			false, "cull_back", "0.58", "0.12", "", false, false, "0.06"
		)

	_world_single_db_shader = Shader.new()
	_world_single_db_shader.code = _build_r33_world_shader_code(
		false, "cull_disabled", "0.52", "0.10", "if (!FRONT_FACING) { NORMAL = -NORMAL; }", true, false, "0.02"
	)

	_world_cutout_cb_shader = Shader.new()
	_world_cutout_cb_shader.code = _build_r33_world_shader_code(
		false, "cull_back", "0.58", "0.12", "", false, true, "0.06"
	)

	_world_cutout_db_shader = Shader.new()
	_world_cutout_db_shader.code = _build_r33_world_shader_code(
		false, "cull_disabled", "0.52", "0.10", "if (!FRONT_FACING) { NORMAL = -NORMAL; }", true, true, "0.02"
	)


func _ensure_batch_world_shaders() -> void:
	if _batch_world_cull_back_mat != null and _r33_batch_shaders_ready:
		return
	_batch_shaders_enhanced = true
	_r33_batch_shaders_ready = true

	var sh_cb: Shader = Shader.new()
	sh_cb.code = _build_r33_world_shader_code(
		true, "cull_back", "0.58", "0.12", "", false, false, "0.06"
	)
	_batch_world_cull_back_mat = ShaderMaterial.new()
	_batch_world_cull_back_mat.shader = sh_cb
	_batch_world_cull_back_mat.set_shader_parameter("parallax_depth", 0.030)
	_batch_world_cull_back_mat.set_meta(META_MAT_KEY, "R33_MEGA_WORLD_CB")

	var sh_db: Shader = Shader.new()
	sh_db.code = _build_r33_world_shader_code(
		true, "cull_disabled", "0.52", "0.10", "if (!FRONT_FACING) { NORMAL = -NORMAL; }", false, false, "0.02"
	)
	_batch_world_double_mat = ShaderMaterial.new()
	_batch_world_double_mat.shader = sh_db
	_batch_world_double_mat.set_shader_parameter("parallax_depth", 0.028)
	_batch_world_double_mat.set_meta(META_MAT_KEY, "R33_MEGA_WORLD_DB")


func get_world_mat(
	tex_key: String,
	uv_scale: Vector2 = Vector2.ONE,
	tint: Color = Color.WHITE,
	alpha_cutout: bool = false,
	double_sided: bool = false,
	emissive: float = 0.0,
	emissive_color: Color = Color(1.0, 0.86, 0.56)
) -> ShaderMaterial:
	_ensure_fallbacks()
	_ensure_single_world_shaders()
	var clean_key: String = tex_key.trim_suffix(".png")
	var cache_key: String = "R33|%s|%.3f,%.3f|%s|%s|%s|%.3f|%s" % [
		clean_key, uv_scale.x, uv_scale.y, tint.to_html(true),
		str(alpha_cutout), str(double_sided), emissive, emissive_color.to_html(false)
	]
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as ShaderMaterial

	var sh: Shader
	if alpha_cutout:
		sh = _world_cutout_db_shader if double_sided else _world_cutout_cb_shader
	else:
		sh = _world_single_db_shader if double_sided else _world_single_cb_shader

	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	var base_p: String = _resolve_world_tex_path(clean_key + ".png")
	var nrm_p: String = _resolve_world_tex_path(clean_key + "_normal.png")
	var rgh_p: String = _resolve_world_tex_path(clean_key + "_rough.png")

	mat.set_shader_parameter("albedo_tex", _load_texture_robust(base_p, _fallback_white, true))
	mat.set_shader_parameter("normal_tex", _load_texture_robust(nrm_p, _fallback_normal, true))
	mat.set_shader_parameter("rough_tex", _load_texture_robust(rgh_p, _fallback_rough, true))
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("tint", tint)
	if alpha_cutout:
		mat.set_shader_parameter("alpha_cutout", true)
	var is_stone: bool = R33_STONE_PARALLAX_KEYS.has(clean_key)
	var nrm_s: float = 0.80 if is_stone else (0.52 if double_sided else 0.58)
	mat.set_shader_parameter("normal_strength", nrm_s)
	mat.set_shader_parameter("parallax_depth", float(R33_STONE_PARALLAX_KEYS.get(clean_key, 0.028)))
	mat.set_shader_parameter("specular_strength", 0.10 if double_sided else 0.12)
	mat.set_shader_parameter("roughness_min", 0.48)
	mat.set_shader_parameter("shadow_warmth", 0.11)
	mat.set_shader_parameter("emissive_strength", emissive)
	mat.set_shader_parameter("emissive_color", emissive_color)
	mat.set_shader_parameter("fade_alpha", 1.0)
	mat.set_meta(META_MAT_KEY, cache_key)
	_mat_cache[cache_key] = mat
	return mat


func get_cutaway_world_mat(
	tex_key: String,
	uv_scale: Vector2 = Vector2.ONE,
	tint: Color = Color.WHITE,
	double_sided: bool = false,
	emissive: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	_ensure_single_world_shaders()
	var clean_key: String = tex_key.trim_suffix(".png")
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _world_single_db_shader if double_sided else _world_single_cb_shader
	var base_p: String = _resolve_world_tex_path(clean_key + ".png")
	var nrm_p: String = _resolve_world_tex_path(clean_key + "_normal.png")
	var rgh_p: String = _resolve_world_tex_path(clean_key + "_rough.png")
	mat.set_shader_parameter("albedo_tex", _load_texture_robust(base_p, _fallback_white, true))
	mat.set_shader_parameter("normal_tex", _load_texture_robust(nrm_p, _fallback_normal, true))
	mat.set_shader_parameter("rough_tex", _load_texture_robust(rgh_p, _fallback_rough, true))
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("tint", tint)
	var is_stone: bool = R33_STONE_PARALLAX_KEYS.has(clean_key)
	mat.set_shader_parameter("normal_strength", 0.80 if is_stone else (0.50 if double_sided else 0.56))
	mat.set_shader_parameter("parallax_depth", float(R33_STONE_PARALLAX_KEYS.get(clean_key, 0.028)))
	mat.set_shader_parameter("specular_strength", 0.10 if double_sided else 0.12)
	mat.set_shader_parameter("roughness_min", 0.48)
	mat.set_shader_parameter("shadow_warmth", 0.11)
	mat.set_shader_parameter("emissive_strength", emissive)
	mat.set_shader_parameter("fade_alpha", 1.0)
	mat.set_meta(META_MAT_KEY, "R33CUT_%s_%s" % [clean_key, str(double_sided)])
	return mat


func get_grass_blades_3d_mat(is_flower: bool = false) -> ShaderMaterial:
	if is_flower and _wildflowers_mat != null:
		return _wildflowers_mat
	if not is_flower and _grass_blades_mat != null:
		return _grass_blades_mat

	_ensure_fallbacks()
	var sh: Shader = _get_shader(SHADER_R33_GRASS_BLADES)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	var grass_p: String = _resolve_world_tex_path("grass_terrace_wheat.png")
	var grass_tex: Texture2D = _load_texture_robust(grass_p, _fallback_white, true)
	mat.set_shader_parameter("is_flower_mode", is_flower)
	mat.set_shader_parameter("ground_grass_tex", grass_tex)
	mat.set_shader_parameter("ground_tile_m", 4.2)
	mat.set_shader_parameter("tip_tint", Color(0.54, 0.70, 0.26))
	mat.set_shader_parameter("wind_strength", 0.065 if is_flower else 0.085)
	mat.set_shader_parameter("wind_speed", 1.75 if is_flower else 1.85)
	mat.set_shader_parameter("fade_start", 30.0)
	mat.set_shader_parameter("fade_end", 48.0)
	mat.set_meta(META_MAT_KEY, "R33_WILDFLOWERS_3D" if is_flower else "R33_GRASS_BLADES_3D")

	if is_flower:
		_wildflowers_mat = mat
	else:
		_grass_blades_mat = mat
	return mat


func get_cutcap_dark_mat() -> ShaderMaterial:
	if _cutcap_dark_mat != null:
		return _cutcap_dark_mat
	_ensure_fallbacks()
	_ensure_single_world_shaders()

	var mat: ShaderMaterial = ShaderMaterial.new()
	if _world_single_cb_shader != null:
		mat.shader = _world_single_cb_shader
	var base_p: String = _resolve_world_tex_path("timber_beam_dark.png")
	var nrm_p: String = _resolve_world_tex_path("timber_beam_dark_normal.png")
	var rgh_p: String = _resolve_world_tex_path("timber_beam_dark_rough.png")
	mat.set_shader_parameter("albedo_tex", _load_texture_robust(base_p, _fallback_white, true))
	mat.set_shader_parameter("normal_tex", _load_texture_robust(nrm_p, _fallback_normal, true))
	mat.set_shader_parameter("rough_tex", _load_texture_robust(rgh_p, _fallback_rough, true))
	mat.set_shader_parameter("uv_scale", Vector2.ONE)
	mat.set_shader_parameter("tint", Color(0.22, 0.21, 0.22, 1.0))
	mat.set_shader_parameter("normal_strength", 0.26)
	mat.set_shader_parameter("parallax_depth", 0.0)
	mat.set_shader_parameter("specular_strength", 0.05)
	mat.set_shader_parameter("roughness_min", 0.78)
	mat.set_shader_parameter("rim_strength", 0.08)
	mat.set_shader_parameter("shadow_warmth", 0.08)
	mat.set_shader_parameter("emissive_strength", 0.0)
	mat.set_shader_parameter("fade_alpha", 1.0)
	mat.set_meta(META_MAT_KEY, "R33_CUTCAP_DARK")
	_cutcap_dark_mat = mat
	return mat


func get_r33_shader_info() -> Dictionary:
	_ensure_single_world_shaders()
	_ensure_batch_world_shaders()
	var parallax_ok: bool = (
		_world_single_cb_shader != null
		and _batch_world_cull_back_mat != null
		and _batch_world_cull_back_mat.shader != null
	)
	var grass_ok: bool = parallax_ok and (_get_shader(SHADER_R33_GRASS_BLADES) != null)
	return {
		"relief_textures_loaded": _r33_loaded_base_keys.size(),
		"parallax_enabled": parallax_ok,
		"grass_stochastic_enabled": grass_ok,
	}
