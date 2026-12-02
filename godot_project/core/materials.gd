extends RefCounted
class_name Materials

## Core Unified HD-2D Materials Library (flattened R27..R40).
## - Loads 128px Mip-0 NPC/monster sprite sheets (R40 -> R38 -> R37 -> R36 -> R35 -> R34 -> R32 -> R30 -> R28 -> R26 -> R25)
## - Provides craft parallax stone / stochastic meadow world shaders & foliage/grass/wheat/water/glass materials
## - Delegates GLB instancing, spatial mega-batching (128px + 1K Texture2DArray), and geometry primitives to `materials_batcher.gd`.

const BatcherScript = preload("res://core/materials_batcher.gd")

const CONTRACT_PATH: String = "res://data/round26/r26_city_contract.json"

const R27_TEXTURES_DIR: String = "res://assets/round27_nextgen/textures"
const R27_MESHES_DIR: String = "res://assets/round27_nextgen/meshes"
const R26_TEXTURES_DIR: String = "res://assets/round26_hd2d_full/textures"
const R26_CHARS_DIR: String = "res://assets/round26_hd2d_full/sprites/chars"
const R26_PROPS_DIR: String = "res://assets/round26_hd2d_full/sprites/props"
const R25_TEXTURES_DIR: String = "res://assets/round25_hd2d_xc2/textures"
const R25_CHARS_DIR: String = "res://assets/round25_hd2d_xc2/sprites/chars"
const R25_PROPS_DIR: String = "res://assets/round25_hd2d_xc2/sprites/props"
const R28_CHARS_DIR: String = "res://assets/round28_expanded_city/sprites/chars"
const R32_CHARS_DIR: String = "res://assets/round32_seamless_xc2/sprites/chars"
const R34_CHARS_DIR: String = "res://assets/round34_harbor_outskirts/sprites/chars"
const R35_CHARS_DIR: String = "res://assets/round35_xc_systems/sprites/chars"
const R36_CHARS_DIR: String = "res://assets/round36_battle_cinema/sprites/chars"
const R36_TEX_DIR: String = "res://assets/round36_battle_cinema/textures"
const R37_CHARS_DIR: String = "res://assets/round37_emerald_highlands/sprites/chars"
const R38_CHARS_DIR: String = "res://assets/round38_heroes/sprites/chars"
const R38_SOUTH_CHARS_DIR: String = "res://assets/round38_south_bay/sprites/chars"
const R40_CHARS_DIR: String = "res://assets/round40_polish_ch1/sprites/chars"
const R40_MONSTERS_DIR: String = "res://assets/round40_polish_ch1/sprites/monsters"
const R41_MONSTERS_DIR: String = "res://assets/round41/sprites/monsters"

const SHADER_WORLD_CULL_BACK: String = "res://shaders/round25_hd2d_xc2/r25_hd2d_pixel_world.gdshader"
const SHADER_WORLD_DOUBLE: String = "res://shaders/round25_hd2d_xc2/r25_hd2d_pixel_world_double.gdshader"
const SHADER_SPRITE: String = "res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader"
const SHADER_R28_SPRITE: String = "res://shaders/round28_expanded_city/r28_hd2d_sprite.gdshader"
const SHADER_R29_FOLIAGE: String = "res://shaders/round29_circular_city/r29_foliage_3d.gdshader"
const SHADER_R30_SPRITE: String = "res://shaders/round30_tiered_circular_city/r30_hd2d_sprite.gdshader"
const SHADER_R34_WHEAT_BLADES: String = "res://shaders/round34_harbor_outskirts/r34_wheat_blades_3d.gdshader"
const SHADER_R36_BATTLE_SPRITE: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader"
const SHADER_R38_SPRITE: String = "res://shaders/round38_polish/r38_hd2d_sprite.gdshader"
const SHADER_R38_OCCLUDED_SILHOUETTE: String = "res://shaders/round38_polish/r38_occluded_silhouette.gdshader"
const SHADER_R39_SPRITE: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"

const SHADER_TRIPLANAR_CLIFF: String = "res://shaders/round27_nextgen/r27_hd2d_cliff_triplanar.gdshader"
const SHADER_WATER_EMERALD: String = "res://shaders/round27_nextgen/r27_hd2d_water_emerald.gdshader"
const SHADER_R28_WATER_EMERALD: String = "res://shaders/round28_expanded_city/r28_water_emerald.gdshader"
const SHADER_WATERFALL: String = "res://shaders/round27_nextgen/r27_hd2d_waterfall.gdshader"
const SHADER_GODRAY: String = "res://shaders/round27_nextgen/r27_hd2d_godray.gdshader"
const SHADER_R41_SUNBEAM: String = "res://shaders/round41/r41_sunbeam_shaft.gdshader"

const PRELOAD_R38_SPRITE_SHADER: Shader = preload("res://shaders/round38_polish/r38_hd2d_sprite.gdshader")
const PRELOAD_R38_SILHOUETTE_SHADER: Shader = preload("res://shaders/round38_polish/r38_occluded_silhouette.gdshader")
const PRELOAD_R39_SPRITE_SHADER: Shader = preload("res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader")

const META_BATCH_MESH: StringName = &"_r27_batch_mesh"
const META_BATCH_COL: StringName = &"_r27_batch_col"
const META_NO_BATCH: StringName = &"_r27_no_batch"
const META_MAT_KEY: StringName = &"_r27_mat_key"
const META_TEX_PATH: StringName = &"_r27_tex_path"

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const WORLD_ARR_SIZE: int = 128
const PROP_ARR_SIZE: int = 144

const R36_OUTSKIRTS_TEXTURE_KEYS: Array[String] = [
	"r36_outskirts_meadow_grass",
	"r36_outskirts_dirt_edge",
	"r36_outskirts_cobble_road",
	"r36_ruins_flagstone_weathered",
	"r36_ruins_carved_stone",
	"r36_outskirts_cliff_rock",
]

const R36_TEX_FALLBACKS: Dictionary = {
	"r36_outskirts_meadow_grass": "grass_terrace_wheat",
	"r36_outskirts_dirt_edge": "dirt_path_moss",
	"r36_outskirts_cobble_road": "cobble_street",
	"r36_ruins_flagstone_weathered": "plaza_flagstone",
	"r36_ruins_carved_stone": "stone_foundation",
	"r36_outskirts_cliff_rock": "cliff_rock_strata",
}

const R36_STONE_PARALLAX_KEYS: Dictionary = {
	"r36_outskirts_cobble_road": 0.036,
	"r36_ruins_flagstone_weathered": 0.030,
	"r36_ruins_carved_stone": 0.034,
	"r36_outskirts_cliff_rock": 0.034,
}

const R40_NPC_KEYS: Array[String] = [
	"morris",
	"mia",
	"hawk",
	"marta",
	"owen",
	"clara",
	"guard_rain",
	"harold",
	"bard",
	"merchant",
	"patron_a",
	"patron_b",
	"villager_f",
]


const _PIXEL_AA_GLSL := """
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
"""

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



var r28_enhanced_mode: bool = true

var _batcher: RefCounted = null

var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _sprite_mat_cache: Dictionary = {}
var _shader_cache: Dictionary = {}
var _clear_glass_mats: Dictionary = {}
var _stained_glass_mats: Dictionary = {}

var _fallback_white: Texture2D = null
var _fallback_normal: Texture2D = null
var _fallback_rough: Texture2D = null
var _glass_mat: StandardMaterial3D = null

var _world_single_cb_shader: Shader = null
var _world_single_db_shader: Shader = null
var _world_cutout_cb_shader: Shader = null
var _world_cutout_db_shader: Shader = null
var _smooth_prop_single_shader: Shader = null
var _foliage_shader: Shader = null
var _r41_water_shader: Shader = null
var _single_shaders_enhanced: bool = false
var _batch_shaders_enhanced: bool = false
var _prop_shaders_enhanced: bool = false
var _r33_single_shaders_ready: bool = false
var _r33_batch_shaders_ready: bool = false
var _r33_loaded_base_keys: Dictionary = {}
var _r36_loaded_base_keys: Dictionary = {}
var _grass_blades_mat: ShaderMaterial = null
var _wildflowers_mat: ShaderMaterial = null
var _cutcap_dark_mat: ShaderMaterial = null
var _wheat_blades_mat: ShaderMaterial = null
var _r36_grass_blades_mat: ShaderMaterial = null
var _r36_wildflowers_mat: ShaderMaterial = null
var _r37_flower_mats: Dictionary = {}


func _init() -> void:
	r28_enhanced_mode = true
	_batcher = BatcherScript.new(self)


func _ensure_batcher() -> RefCounted:
	if _batcher == null:
		_batcher = BatcherScript.new(self)
	return _batcher


func _get_shader(path: String) -> Shader:
	if _shader_cache.has(path):
		return _shader_cache[path] as Shader
	var sh := ResourceLoader.load(path) as Shader
	if sh == null:
		var abs_p := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var code := FileAccess.get_file_as_string(abs_p)
			if not code.is_empty():
				sh = Shader.new()
				sh.code = code
	if sh != null:
		_shader_cache[path] = sh
	return sh


func _ensure_fallbacks() -> void:
	if _fallback_white != null:
		return
	_fallback_white = _make_solid_tex(Color(0.76, 0.70, 0.60, 1.0))
	_fallback_normal = _make_solid_tex(Color(0.5, 0.5, 1.0, 1.0))
	_fallback_rough = _make_solid_tex(Color(0.84, 0.84, 0.84, 1.0))
	_fallback_white.set_meta(META_TEX_PATH, "fallback_white")
	_fallback_normal.set_meta(META_TEX_PATH, "fallback_normal")
	_fallback_rough.set_meta(META_TEX_PATH, "fallback_rough")


func _make_solid_tex(col: Color) -> Texture2D:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return ImageTexture.create_from_image(img)


func _res_exists_on_disk(res_path: String) -> bool:
	if FileAccess.file_exists(res_path):
		return true
	var abs_p := ProjectSettings.globalize_path(res_path)
	return FileAccess.file_exists(abs_p)



func _resolve_asset_path(r26_dir: String, r25_dir: String, filename: String) -> String:
	var p26 := r26_dir.path_join(filename)
	if _res_exists_on_disk(p26):
		return p26
	var p25 := r25_dir.path_join(filename)
	if _res_exists_on_disk(p25):
		return p25
	return p26


func _load_texture_robust_impl(res_path: String, fallback: Texture2D = null, want_mipmaps: bool = false) -> Texture2D:
	_ensure_fallbacks()
	var cache_k := (res_path + "|mip") if want_mipmaps else res_path
	if _tex_cache.has(cache_k):
		return _tex_cache[cache_k] as Texture2D

	var tex: Texture2D = null
	if want_mipmaps:
		var img: Image = null
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			img = Image.load_from_file(abs_path)
		if (img == null or img.is_empty()) and ResourceLoader.exists(res_path):
			var r_tex := ResourceLoader.load(res_path) as Texture2D
			if r_tex != null:
				img = r_tex.get_image()
				if img != null:
					img = img.duplicate() as Image
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			if not img.has_mipmaps():
				img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)

	if tex == null and FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			tex = res as Texture2D

	if tex == null:
		var abs_path2 := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path2):
			var img2 := Image.load_from_file(abs_path2)
			if img2 != null and not img2.is_empty():
				if want_mipmaps:
					if img2.get_format() != Image.FORMAT_RGBA8:
						img2.convert(Image.FORMAT_RGBA8)
					if not img2.has_mipmaps():
						img2.generate_mipmaps()
				tex = ImageTexture.create_from_image(img2)

	if tex == null and ResourceLoader.exists(res_path):
		var res2 := ResourceLoader.load(res_path)
		if res2 is Texture2D:
			tex = res2 as Texture2D

	if tex == null:
		tex = fallback if fallback != null else _fallback_white

	if tex != null and not tex.has_meta(META_TEX_PATH):
		tex.set_meta(META_TEX_PATH, res_path)
	_tex_cache[cache_k] = tex
	return tex

func _strip_world_tex_suffix(filename: String) -> Array[String]:
	var stem: String = filename.trim_suffix(".png")
	var suffix: String = ".png"
	if stem.ends_with("_normal"):
		stem = stem.trim_suffix("_normal")
		suffix = "_normal.png"
	elif stem.ends_with("_rough"):
		stem = stem.trim_suffix("_rough")
		suffix = "_rough.png"
	return [stem, suffix]


func _resolve_world_tex_path(filename: String) -> String:
	var parts: Array[String] = _strip_world_tex_suffix(filename)
	var base_k: String = parts[0]
	var suffix: String = parts[1]

	var p36: String = R36_TEX_DIR.path_join(filename)
	if _res_exists_on_disk(p36):
		_r36_loaded_base_keys[base_k] = true
		return p36

	var lookup_name: String = filename
	if R36_TEX_FALLBACKS.has(base_k):
		var fb_key: String = str(R36_TEX_FALLBACKS[base_k])
		lookup_name = fb_key + suffix

	var p33: String = R33_TEX_DIR.path_join(lookup_name)
	if _res_exists_on_disk(p33):
		var bk33: String = lookup_name.trim_suffix(".png").trim_suffix("_normal").trim_suffix("_rough")
		_r33_loaded_base_keys[bk33] = true
		return p33

	var p27: String = R27_TEXTURES_DIR.path_join(lookup_name)
	if _res_exists_on_disk(p27):
		return p27
	var p26: String = R26_TEXTURES_DIR.path_join(lookup_name)
	if _res_exists_on_disk(p26):
		return p26
	var p25: String = R25_TEXTURES_DIR.path_join(lookup_name)
	if _res_exists_on_disk(p25):
		return p25
	return p27


func _load_texture_robust(
	res_path: String,
	fallback: Texture2D = null,
	_want_mipmaps: bool = false
) -> Texture2D:
	_ensure_fallbacks()
	var is_char_sheet: bool = "/sprites/chars/" in res_path or "/sprites/monsters/" in res_path
	if not is_char_sheet:
		return _load_texture_robust_impl(res_path, fallback, true)

	var cache_k: String = res_path + "|nomip"
	if _tex_cache.has(cache_k):
		return _tex_cache[cache_k] as Texture2D

	var tex: Texture2D = null
	if FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res_imp: Resource = ResourceLoader.load(res_path)
		if res_imp is Texture2D:
			var t_imp: Texture2D = res_imp as Texture2D
			if not t_imp.has_mipmaps():
				tex = t_imp

	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				if img.has_mipmaps():
					img.clear_mipmaps()
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				tex = ImageTexture.create_from_image(img)

	if tex == null and ResourceLoader.exists(res_path):
		var res_raw: Resource = ResourceLoader.load(res_path)
		if res_raw is Texture2D:
			var t_raw: Texture2D = res_raw as Texture2D
			if not t_raw.has_mipmaps():
				tex = t_raw
			else:
				var src_img: Image = t_raw.get_image()
				if src_img != null and not src_img.is_empty():
					var clean_img: Image = src_img.duplicate() as Image
					if clean_img.is_compressed():
						clean_img.decompress()
					if clean_img.has_mipmaps():
						clean_img.clear_mipmaps()
					if clean_img.get_format() != Image.FORMAT_RGBA8:
						clean_img.convert(Image.FORMAT_RGBA8)
					tex = ImageTexture.create_from_image(clean_img)

	if tex == null:
		tex = fallback if fallback != null else _fallback_white

	if tex != null and not tex.has_meta(META_TEX_PATH):
		tex.set_meta(META_TEX_PATH, res_path)
	_tex_cache[cache_k] = tex
	return tex


func _canonical_mat_key(mat: Material) -> String:
	if mat == null:
		return "null"
	_ensure_batcher()
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var sh_path := sm.shader.resource_path if sm.shader != null else "noshader"
		if _is_sprite_shader_path(sh_path):
			var stex := sm.get_shader_parameter("sprite_tex") as Texture2D
			var stp := str(stex.get_meta(META_TEX_PATH, stex.resource_path)) if stex != null else "none"
			var em: float = _batcher._sp_float(sm, "emissive_strength", 0.0)
			var bb: bool = _batcher._sp_bool(sm, "billboard_y", true)
			var hf: int = _batcher._sp_int(sm, "hframes", 1)
			var vf: int = _batcher._sp_int(sm, "vframes", 1)
			var fc: int = _batcher._sp_int(sm, "frame_col", 0)
			var fr: int = _batcher._sp_int(sm, "frame_row", 0)
			var fh: bool = _batcher._sp_bool(sm, "flip_h", false)
			var tn_v: Variant = sm.get_shader_parameter("tint")
			var tn: Color = tn_v as Color if tn_v is Color else Color.WHITE
			return "SPR|%s|%s|%.2f|%s|%d,%d,%d,%d|%s|%s" % [
				sh_path, stp, em, str(bb), hf, vf, fc, fr, str(fh), tn.to_html(true)
			]
		if mat.has_meta(META_MAT_KEY):
			return str(mat.get_meta(META_MAT_KEY))
		var atex := sm.get_shader_parameter("albedo_tex") as Texture2D
		var atp := str(atex.get_meta(META_TEX_PATH, atex.resource_path)) if atex != null else "none"
		var uvs: Variant = sm.get_shader_parameter("uv_scale")
		var uv_v: Vector2 = uvs as Vector2 if uvs is Vector2 else Vector2.ONE
		var tint_v: Variant = sm.get_shader_parameter("tint")
		var tint_c: Color = tint_v as Color if tint_v is Color else Color.WHITE
		var ac: bool = _batcher._sp_bool(sm, "alpha_cutout", false)
		var em_s: float = _batcher._sp_float(sm, "emissive_strength", 0.0)
		var em_v: Variant = sm.get_shader_parameter("emissive_color")
		var em_c: Color = em_v as Color if em_v is Color else Color(1.0, 0.82, 0.48)
		return "WLD|%s|%s|%.3f,%.3f|%s|%s|%.3f|%s" % [
			sh_path, atp, uv_v.x, uv_v.y, tint_c.to_html(true), str(ac), em_s, em_c.to_html(false)
		]
	if mat.has_meta(META_MAT_KEY):
		return str(mat.get_meta(META_MAT_KEY))
	return "MAT_%d" % mat.get_instance_id()


func _srgb_to_linear_channel(v: float) -> float:
	if v <= 0.04045:
		return v / 12.92
	return pow((v + 0.055) / 1.055, 2.4)


func _srgb_to_linear_color(c: Color) -> Color:
	return Color(
		_srgb_to_linear_channel(c.r),
		_srgb_to_linear_channel(c.g),
		_srgb_to_linear_channel(c.b),
		c.a
	)


func _tex_to_rgba8_image(tex: Texture2D, target_w: int, target_h: int, fit_resize: bool) -> Image:
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		var empty_img := Image.create(target_w, target_h, false, Image.FORMAT_RGBA8)
		empty_img.fill(Color(0.76, 0.70, 0.60, 1.0 if fit_resize else 0.0))
		empty_img.generate_mipmaps()
		return empty_img
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.has_mipmaps():
		img.clear_mipmaps()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if fit_resize:
		if img.get_width() != target_w or img.get_height() != target_h:
			img.resize(target_w, target_h, Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps()
		return img

	var canvas := Image.create(target_w, target_h, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cw := mini(img.get_width(), target_w)
	var ch := mini(img.get_height(), target_h)
	canvas.blit_rect(img, Rect2i(0, 0, cw, ch), Vector2i(0, 0))
	if cw < target_w and cw > 0:
		for py in range(ch):
			var c_edge := canvas.get_pixel(cw - 1, py)
			canvas.set_pixel(cw, py, Color(c_edge.r, c_edge.g, c_edge.b, 0.0))
	if ch < target_h and ch > 0:
		for px in range(cw):
			var c_edge := canvas.get_pixel(px, ch - 1)
			canvas.set_pixel(px, ch, Color(c_edge.r, c_edge.g, c_edge.b, 0.0))
	canvas.generate_mipmaps()
	return canvas


func _ensure_smooth_prop_single_shader() -> Shader:
	if _smooth_prop_single_shader != null:
		return _smooth_prop_single_shader
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2D sprite_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int hframes = 1;
uniform int vframes = 1;
uniform int frame_col = 0;
uniform int frame_row = 0;
uniform bool flip_h = false;
uniform bool billboard_y = true;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform float backlight_wrap : hint_range(0.0, 1.0) = 0.10;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.10;
uniform float ambient_lift : hint_range(0.0, 0.4) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
%s
void vertex() {
	if (billboard_y) {
		vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
		vec3 obj_pos = MODEL_MATRIX[3].xyz;
		vec3 to_cam = cam_pos - obj_pos;
		to_cam.y = 0.0;
		to_cam = (dot(to_cam, to_cam) < 0.0001) ? vec3(0.0, 0.0, 1.0) : normalize(to_cam);
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 right = normalize(cross(up, to_cam));
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);
		mat4 bb_model = mat4(vec4(right * sx, 0.0), vec4(up * sy, 0.0), vec4(to_cam * sz, 0.0), vec4(obj_pos, 1.0));
		mat4 bb_rot = mat4(vec4(right, 0.0), vec4(up, 0.0), vec4(to_cam, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
		MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX * bb_rot);
		NORMAL = normalize(vec3(0.0, 0.52, 0.854));
	}
}
void fragment() {
	if (!billboard_y && !FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 cell_uv = UV;
	if (flip_h) {
		cell_uv.x = 1.0 - cell_uv.x;
	}
	vec2 tsize = max(vec2(textureSize(sprite_tex, 0)), vec2(1.0));
	vec2 inset = vec2(0.12) / tsize;
	vec2 clamped_uv = clamp(cell_uv, inset, vec2(1.0) - inset);
	vec2 aa_uv = clamp(pixel_aa_uv(clamped_uv, tsize), inset, vec2(1.0) - inset);
	vec4 tex = textureGrad(sprite_tex, aa_uv, dFdx(clamped_uv), dFdy(clamped_uv)) * tint;
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.06;
	BACKLIGHT = tex.rgb * backlight_wrap;
	RIM = rim_strength;
	RIM_TINT = 0.55;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.2);
	vec3 warm_rim = tex.rgb * vec3(1.04, 0.93, 0.76) * (fres * rim_strength * 0.08);
	EMISSION = tex.rgb * (emissive_strength + ambient_lift) + warm_rim;
}
""" % [_PIXEL_AA_GLSL]
	_smooth_prop_single_shader = sh
	return sh


func _is_world_cb_shader(sh: Shader) -> bool:
	if sh == null:
		return false
	return sh == _world_single_cb_shader or sh.resource_path == SHADER_R33_WORLD_RELIEF or sh.resource_path == SHADER_WORLD_CULL_BACK


func _is_world_db_shader(sh: Shader) -> bool:
	if sh == null:
		return false
	return sh == _world_single_db_shader or sh.resource_path == SHADER_WORLD_DOUBLE


func _is_sprite_shader_path(sh_path: String) -> bool:
	return sh_path in [
		SHADER_R39_SPRITE, SHADER_R38_SPRITE, SHADER_R36_BATTLE_SPRITE,
		SHADER_R30_SPRITE, SHADER_R28_SPRITE, SHADER_SPRITE,
	]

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
	_ensure_batcher()
	_ensure_single_world_shaders()
	_batcher._ensure_batch_world_shaders()
	var cb_mat: ShaderMaterial = _batcher.get("_batch_world_cull_back_mat") as ShaderMaterial
	var parallax_ok: bool = (
		_world_single_cb_shader != null
		and cb_mat != null
		and cb_mat.shader != null
	)
	var grass_ok: bool = parallax_ok and (_get_shader(SHADER_R33_GRASS_BLADES) != null)
	return {
		"relief_textures_loaded": _r33_loaded_base_keys.size(),
		"parallax_enabled": parallax_ok,
		"grass_stochastic_enabled": grass_ok,
	}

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

	var sh: Shader = (_world_cutout_db_shader if double_sided else _world_cutout_cb_shader) if alpha_cutout else (_world_single_db_shader if double_sided else _world_single_cb_shader)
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
	var is_r36_stone: bool = R36_STONE_PARALLAX_KEYS.has(clean_key)
	var is_r33_stone: bool = R33_STONE_PARALLAX_KEYS.has(clean_key)
	var nrm_s: float = 0.80 if (is_r36_stone or is_r33_stone) else (0.52 if double_sided else 0.58)
	var p_depth: float = float(R36_STONE_PARALLAX_KEYS.get(clean_key, R33_STONE_PARALLAX_KEYS.get(clean_key, 0.028)))
	mat.set_shader_parameter("normal_strength", nrm_s)
	mat.set_shader_parameter("parallax_depth", p_depth)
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
	var is_r36_stone: bool = R36_STONE_PARALLAX_KEYS.has(clean_key)
	var is_r33_stone: bool = R33_STONE_PARALLAX_KEYS.has(clean_key)
	var nrm_s: float = 0.80 if (is_r36_stone or is_r33_stone) else (0.50 if double_sided else 0.56)
	var p_depth: float = float(R36_STONE_PARALLAX_KEYS.get(clean_key, R33_STONE_PARALLAX_KEYS.get(clean_key, 0.028)))
	mat.set_shader_parameter("normal_strength", nrm_s)
	mat.set_shader_parameter("parallax_depth", p_depth)
	mat.set_shader_parameter("specular_strength", 0.10 if double_sided else 0.12)
	mat.set_shader_parameter("roughness_min", 0.48)
	mat.set_shader_parameter("shadow_warmth", 0.11)
	mat.set_shader_parameter("emissive_strength", emissive)
	mat.set_shader_parameter("fade_alpha", 1.0)
	mat.set_meta(META_MAT_KEY, "R33CUT_%s_%s" % [clean_key, str(double_sided)])
	return mat

func get_triplanar_cliff_mat(
	top_grass: float = 0.60,
	rock_tint: Color = Color.WHITE,
	grass_tint: Color = Color(0.74, 0.88, 0.56),
	wet_y: float = 1.6,
	distance_haze_mix: float = 0.0,
	distance_haze_color: Color = Color(0.45, 0.58, 0.72),
	triplanar_scale: float = 0.17,
	macro_mountain_mode: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	var ckey := "TRI|%.2f|%s|%s|%.2f|%.2f|%s|%.3f|%.1f" % [
		top_grass, rock_tint.to_html(true), grass_tint.to_html(true),
		wet_y, distance_haze_mix, distance_haze_color.to_html(false), triplanar_scale, macro_mountain_mode
	]
	if _mat_cache.has(ckey):
		return _mat_cache[ckey] as ShaderMaterial

	var sh := _get_shader(SHADER_TRIPLANAR_CLIFF)
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	mat.set_shader_parameter("cliff_albedo", _load_texture_robust(_resolve_world_tex_path("cliff_rock_strata.png"), _fallback_white))
	mat.set_shader_parameter("cliff_normal", _load_texture_robust(_resolve_world_tex_path("cliff_rock_strata_normal.png"), _fallback_normal))
	mat.set_shader_parameter("cliff_rough", _load_texture_robust(_resolve_world_tex_path("cliff_rock_strata_rough.png"), _fallback_rough))
	mat.set_shader_parameter("grass_albedo", _load_texture_robust(_resolve_world_tex_path("grass_terrace_wheat.png"), _fallback_white))
	mat.set_shader_parameter("grass_normal", _load_texture_robust(_resolve_world_tex_path("grass_terrace_wheat_normal.png"), _fallback_normal))
	mat.set_shader_parameter("grass_rough", _load_texture_robust(_resolve_world_tex_path("grass_terrace_wheat_rough.png"), _fallback_rough))

	mat.set_shader_parameter("triplanar_scale", triplanar_scale)
	mat.set_shader_parameter("top_grass_threshold", top_grass)
	mat.set_shader_parameter("rock_tint", rock_tint)
	mat.set_shader_parameter("grass_tint", grass_tint)
	mat.set_shader_parameter("wet_waterline_y", wet_y)
	mat.set_shader_parameter("distance_haze_mix", distance_haze_mix)
	mat.set_shader_parameter("distance_haze_color", Vector3(distance_haze_color.r, distance_haze_color.g, distance_haze_color.b))
	mat.set_shader_parameter("macro_mountain_mode", macro_mountain_mode)
	mat.set_meta(META_MAT_KEY, ckey)
	_mat_cache[ckey] = mat
	return mat


func _ensure_r41_water_shader() -> Shader:
	if _r41_water_shader != null:
		return _r41_water_shader
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

uniform vec3 shallow_color : source_color = vec3(0.072, 0.265, 0.345);
uniform vec3 mid_color : source_color = vec3(0.050, 0.215, 0.315);
uniform vec3 deep_color : source_color = vec3(0.025, 0.118, 0.215);
uniform vec3 fountain_rim_color : source_color = vec3(0.145, 0.505, 0.575);
uniform vec3 foam_color : source_color = vec3(0.84, 0.91, 0.93);
uniform vec3 sun_glint_color : source_color = vec3(1.000, 0.900, 0.640);
uniform vec3 sky_reflect_color : source_color = vec3(0.42, 0.64, 0.76);

uniform float pixel_density : hint_range(4.0, 64.0) = 32.0;
uniform bool world_space_pixels = true;
uniform bool radial_mode = false;
uniform vec2 flow_dir = vec2(0.0, 1.0);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.85;
uniform float foam_depth : hint_range(0.01, 1.5) = 0.03;
uniform float foam_boost : hint_range(0.0, 1.0) = 0.0;
uniform float foam_edge_width : hint_range(0.0, 0.35) = 0.02;
uniform float water_alpha : hint_range(0.4, 1.0) = 0.96;
uniform vec3 sun_dir_world = vec3(0.62, -0.34, -0.71);
uniform float u_anim_time = -1.0;

varying vec3 v_world_pos;

float anim_t() {
	return (u_anim_time >= 0.0) ? u_anim_time : TIME;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 37.91);
	return fract(p.x * p.y);
}

vec3 noise2g(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	float k1 = b - a;
	float k2 = c - a;
	float k3 = a - b - c + d;
	return vec3(
		a + k1 * u.x + k2 * u.y + k3 * u.x * u.y,
		du.x * (k1 + k3 * u.y),
		du.y * (k2 + k3 * u.x)
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = anim_t() * flow_speed;
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec2 base_coord = world_space_pixels ? v_world_pos.xz : (UV * 4.2);

	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	float water_depth = 3.2;
	if (raw_depth > 0.00001) {
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
		vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view_p.xyz /= max(abs(view_p.w), 0.0001) * sign(view_p.w);
		vec3 world_bed = (INV_VIEW_MATRIX * vec4(view_p.xyz, 1.0)).xyz;
		water_depth = clamp(v_world_pos.y - world_bed.y, 0.0, 20.0);
	}

	float ripple = 0.0;
	float edge_foam = 0.0;
	vec2 n_grad = vec2(0.0);
	vec2 fdir = normalize(flow_dir + vec2(0.0001));
	vec2 perp = vec2(-fdir.y, fdir.x);
	float fine_fade = 1.0 - smoothstep(24.0, 95.0, cam_dist);

	float radial_r = 0.5;
	float radial_caustic = 0.0;
	if (radial_mode) {
		vec2 d_uv = UV - vec2(0.5);
		float r = length(d_uv) * 2.0;
		radial_r = clamp(r, 0.0, 1.0);
		vec2 r_dir = normalize(d_uv + vec2(0.0001));
		vec3 n_r1 = noise2g(base_coord * 4.2 + vec2(t * 0.45, -t * 0.55));
		vec3 n_r2 = noise2g(base_coord * 11.8 - vec2(t * 0.72, t * 0.42));
		float phase = r * 30.0 - t * 4.5 + n_r1.x * 2.4;
		float ring = 0.5 + 0.5 * sin(phase);
		float caustic_net = smoothstep(0.56, 0.92, n_r1.x * 0.52 + n_r2.x * 0.48);
		float ring_spark = smoothstep(0.68, 0.98, ring) * (0.45 + 0.55 * n_r2.x);
		radial_caustic = clamp(caustic_net * 0.65 + ring_spark * 0.55, 0.0, 1.0);
		ripple = ring * 0.52 + n_r1.x * 0.24 + n_r2.x * 0.24;
		float center_splash = (1.0 - smoothstep(0.05, 0.18, r)) * (0.50 + 0.50 * n_r2.x);
		float rim_foam = smoothstep(1.0 - max(foam_edge_width, 0.01), 0.996, r) * (0.34 + 0.44 * n_r2.x);
		edge_foam = clamp(max(center_splash * 0.50, rim_foam * 0.28), 0.0, 0.55);
		n_grad = r_dir * cos(phase) * 0.165 + n_r1.yz * 0.075 + n_r2.yz * (0.072 * fine_fade);
		fdir = vec2(0.0, 1.0);
	} else {
		vec3 g1 = noise2g(base_coord * 2.8 - fdir * t * 1.05);
		vec3 g2 = noise2g(base_coord * 6.4 + perp * t * 0.62 - fdir * t * 0.78);
		vec3 g3 = noise2g(base_coord * 13.6 - perp * t * 0.48 - fdir * t * 1.25);
		ripple = g1.x * 0.48 + g2.x * 0.34 + g3.x * 0.18;

		float eff_foam_d = clamp(foam_depth, 0.01, 0.04);
		float depth_rim = 1.0 - smoothstep(0.005, eff_foam_d, water_depth);
		float foam_lace = smoothstep(0.55, 0.88, g2.x * 0.55 + g3.x * 0.45);
		edge_foam = clamp(depth_rim * foam_lace * 0.18 * foam_boost, 0.0, 0.15);
		n_grad = (g1.yz * 0.055 + g2.yz * 0.060 + g3.yz * (0.050 * fine_fade));
	}

	vec3 col;
	float wave_crest = smoothstep(0.46, 0.82, ripple);
	if (radial_mode) {
		float rad_t = clamp(radial_r + (ripple - 0.5) * 0.18, 0.0, 1.0);
		vec3 f_deep = vec3(0.06, 0.20, 0.28);
		vec3 f_mid = vec3(0.14, 0.33, 0.41);
		vec3 f_shallow = vec3(0.22, 0.44, 0.50);
		col = mix(f_deep, f_mid, smoothstep(0.08, 0.54, rad_t));
		col = mix(col, f_shallow, smoothstep(0.48, 0.96, rad_t));
		col *= mix(0.86, 1.18, wave_crest);
		col += vec3(0.96, 0.94, 0.80) * (radial_caustic * mix(0.32, 0.16, radial_r));
	} else {
		float depth_t = clamp((water_depth + (ripple - 0.5) * 0.24) / 2.2, 0.0, 1.0);
		col = mix(shallow_color, mid_color, smoothstep(0.0, 0.38, depth_t));
		col = mix(col, deep_color, smoothstep(0.36, 0.92, depth_t));
		col *= mix(0.94, 1.14, wave_crest);
	}

	vec3 wn = normalize(vec3(n_grad.x, 1.0, n_grad.y));
	vec3 view_n = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	NORMAL = view_n;

	float fres = pow(max(0.0001, 1.0 - clamp(dot(view_n, VIEW), 0.0, 1.0)), 3.4);
	vec3 refl_col = mix(sky_reflect_color, sun_glint_color, radial_mode ? 0.34 : 0.28);
	float fres_amt = radial_mode ? clamp(fres * 0.64, 0.0, 0.68) : clamp(fres * 0.38, 0.0, 0.42);
	col = mix(col, refl_col, fres_amt);

	vec3 sun_to_surface = normalize(sun_dir_world);
	vec3 view_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 half_w = normalize(-sun_to_surface + view_world);
	float spec_pow = radial_mode ? 36.0 : 48.0;
	float spec_streak = pow(max(dot(wn, half_w), 0.0), spec_pow);
	float spec_core = smoothstep(radial_mode ? 0.06 : 0.16, radial_mode ? 0.46 : 0.62, spec_streak);
	float glint_dist_fade = 1.0 - smoothstep(32.0, 90.0, cam_dist);
	float glint_mask = clamp(spec_core * wave_crest * glint_dist_fade, 0.0, 1.0);
	col = mix(col, sun_glint_color, glint_mask * (radial_mode ? 0.74 : 0.54));

	float foam_step = smoothstep(0.32, 0.76, edge_foam);
	col = mix(col, foam_color, foam_step * (radial_mode ? 0.56 : 0.24));

	float shallow_fade = smoothstep(0.01, 0.48, water_depth);
	ALBEDO = col;
	ALPHA = radial_mode ? clamp(mix(0.88, 0.72, smoothstep(0.18, 0.95, radial_r)), 0.68, 0.94) : clamp(mix(water_alpha * 0.96, water_alpha, shallow_fade), 0.0, 1.0);
	ROUGHNESS = mix(radial_mode ? 0.06 : 0.14, 0.44, foam_step);
	METALLIC = 0.02;
	SPECULAR = radial_mode ? 0.72 : 0.46;
	EMISSION = radial_mode
		? clamp(sun_glint_color * (glint_mask * 0.060 + radial_caustic * 0.036), vec3(0.0), vec3(0.095))
		: clamp(sun_glint_color * (glint_mask * 0.024), vec3(0.0), vec3(0.03));
}
"""
	_r41_water_shader = sh
	return _r41_water_shader


func get_emerald_water_mat(
	radial_mode: bool = false,
	flow_dir: Vector2 = Vector2(0.0, 1.0),
	px_density: float = 32.0,
	foam_w: float = 0.02,
	alpha: float = 0.96
) -> ShaderMaterial:
	var sh := _ensure_r41_water_shader()
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("radial_mode", radial_mode)
	mat.set_shader_parameter("flow_dir", flow_dir)
	mat.set_shader_parameter("pixel_density", maxf(24.0, px_density))
	mat.set_shader_parameter("foam_edge_width", minf(foam_w, 0.03))
	mat.set_shader_parameter("foam_depth", 0.03)
	mat.set_shader_parameter("foam_boost", 0.0)
	mat.set_shader_parameter("world_space_pixels", not radial_mode)
	mat.set_shader_parameter("water_alpha", alpha)
	return mat


func get_waterfall_mat(flow_speed: float = 1.45) -> ShaderMaterial:
	var sh := _get_shader(SHADER_WATERFALL)
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("flow_speed", flow_speed)
	return mat


func add_godray_beam(
	parent: Node3D,
	bname: String,
	top_pos: Vector3,
	length_m: float,
	radius_top: float,
	radius_bot: float,
	ray_dir: Vector3,
	intensity: float = 0.16,
	shader_path: String = SHADER_GODRAY,
	vis_range_end: float = 135.0
) -> MeshInstance3D:
	var dir := ray_dir.normalized() if ray_dir.length_squared() > 0.0001 else Vector3(0.62, -0.34, -0.71).normalized()
	var safe_len := maxf(1.0, length_m)
	var r_top := maxf(0.15, radius_top)
	var r_bot := maxf(0.25, radius_bot)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 16
	var rings := 6
	for ri in range(rings):
		var v0 := float(ri) / float(rings)
		var v1 := float(ri + 1) / float(rings)
		var y0 := -v0 * safe_len
		var y1 := -v1 * safe_len
		var rad0 := lerpf(r_top, r_bot, v0)
		var rad1 := lerpf(r_top, r_bot, v1)
		for si in range(segs):
			var u0 := float(si) / float(segs)
			var u1 := float(si + 1) / float(segs)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var p00 := Vector3(d0.x * rad0, y0, d0.z * rad0)
			var p10 := Vector3(d1.x * rad0, y0, d1.z * rad0)
			var p01 := Vector3(d0.x * rad1, y1, d0.z * rad1)
			var p11 := Vector3(d1.x * rad1, y1, d1.z * rad1)
			var n0 := d0
			var n1 := d1
			st.set_normal(n0)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(n1)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_normal(n1)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_normal(n0)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(n1)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_normal(n0)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	var sh := _get_shader(shader_path)
	if sh == null:
		sh = _get_shader(SHADER_GODRAY)
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("intensity", intensity)
	if shader_path == SHADER_R41_SUNBEAM:
		mat.set_shader_parameter("ray_color", Vector3(1.00, 0.89, 0.66))
		mat.set_shader_parameter("dust_shimmer", 0.24)
		mat.set_shader_parameter("far_fade_start", 52.0)
		mat.set_shader_parameter("far_fade_end", 120.0)

	var mi := MeshInstance3D.new()
	mi.name = bname
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if vis_range_end > 0.0:
		mi.visibility_range_end = vis_range_end
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

	# Orient local -Y along ray_dir (so local +Y == -dir)
	var up_axis := -dir
	var ref := Vector3.RIGHT if absf(up_axis.dot(Vector3.RIGHT)) < 0.90 else Vector3.FORWARD
	var x_axis := ref.cross(up_axis).normalized()
	var z_axis := x_axis.cross(up_axis).normalized()
	mi.transform = Transform3D(Basis(x_axis, up_axis, z_axis), top_pos)

	parent.add_child(mi)
	mark_no_batch(mi)
	return mi

func get_water_mat(
	radial_mode: bool = false,
	flow_dir: Vector2 = Vector2(0.0, 1.0),
	pixel_density: float = 20.0,
	foam_edge_width: float = 0.08,
	_world_space_pixels: bool = true,
	water_alpha: float = 0.94
) -> ShaderMaterial:
	return get_emerald_water_mat(radial_mode, flow_dir, pixel_density, foam_edge_width, water_alpha)


func get_glass_mat(tint: Color = Color(0.76, 0.88, 0.92, 0.24)) -> StandardMaterial3D:
	if _glass_mat != null and tint.is_equal_approx(_glass_mat.albedo_color):
		return _glass_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.12
	m.metallic_specular = 0.65
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if _glass_mat == null:
		_glass_mat = m
	return m



func get_foliage_mat(
	albedo_tex: Texture2D,
	normal_tex: Texture2D = null,
	rough_tex: Texture2D = null,
	tint: Color = Color.WHITE,
	alpha_cutout: bool = true,
	wind_sway: float = 0.010
) -> ShaderMaterial:
	_ensure_fallbacks()
	if _foliage_shader == null:
		_foliage_shader = _get_shader(SHADER_R29_FOLIAGE)
	var mat := ShaderMaterial.new()
	if _foliage_shader != null:
		mat.shader = _foliage_shader
	mat.set_shader_parameter("albedo_tex", albedo_tex if albedo_tex != null else _fallback_white)
	mat.set_shader_parameter("normal_tex", normal_tex if normal_tex != null else _fallback_normal)
	mat.set_shader_parameter("rough_tex", rough_tex if rough_tex != null else _fallback_rough)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("alpha_cutout", alpha_cutout)
	mat.set_shader_parameter("normal_strength", 0.46)
	mat.set_shader_parameter("roughness_base", 0.86)
	mat.set_shader_parameter("wind_sway", wind_sway)
	return mat


# ---------------------------------------------------------------------------
# Round 29 Circular Town & Rotated Solid-Collision Geometry Helpers
# Angle convention: ang_deg = 0 (+X), 90 (+Z South), -90 (-Z North), 180 (-X West)
# x = r * cos(rad), z = r * sin(rad)

func get_clear_window_glass_mat(tint: Color = Color(0.84, 0.93, 1.0, 0.14)) -> StandardMaterial3D:
	var eff_tint: Color = Color(tint.r, tint.g, tint.b, clampf(tint.a, 0.06, 0.16))
	var key: String = eff_tint.to_html(true)
	if _clear_glass_mats.has(key):
		return _clear_glass_mats[key] as StandardMaterial3D

	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = eff_tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.roughness = 0.08
	m.metallic = 0.0
	m.metallic_specular = 0.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.set_meta(META_MAT_KEY, "R32_CLEAR_GLASS_" + key)
	_clear_glass_mats[key] = m
	return m


func get_stained_glass_mat(tint: Color = Color(0.42, 0.68, 0.96, 0.28)) -> StandardMaterial3D:
	var eff_a: float = 0.28 if tint.a >= 0.99 else clampf(tint.a, 0.16, 0.34)
	var eff_tint: Color = Color(tint.r, tint.g, tint.b, eff_a)
	var key: String = eff_tint.to_html(true)
	if _stained_glass_mats.has(key):
		return _stained_glass_mats[key] as StandardMaterial3D

	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = eff_tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.roughness = 0.14
	m.metallic = 0.0
	m.metallic_specular = 0.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.emission_enabled = false
	m.set_meta(META_MAT_KEY, "R32_STAINED_GLASS_" + key)
	_stained_glass_mats[key] = m
	return m

func get_wheat_blades_3d_mat() -> ShaderMaterial:
	if _wheat_blades_mat != null:
		return _wheat_blades_mat
	_ensure_fallbacks()
	var sh: Shader = _get_shader(SHADER_R34_WHEAT_BLADES)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("root_color", Color(0.46, 0.30, 0.09))
	mat.set_shader_parameter("mid_color", Color(0.78, 0.54, 0.14))
	mat.set_shader_parameter("tip_color", Color(0.96, 0.80, 0.30))
	mat.set_shader_parameter("stalk_height_m", 0.80)
	mat.set_shader_parameter("wind_strength", 0.14)
	mat.set_shader_parameter("wind_speed", 2.10)
	mat.set_shader_parameter("fade_start", 36.0)
	mat.set_shader_parameter("fade_end", 62.0)
	mat.set_meta(META_MAT_KEY, "R34_WHEAT_BLADES_3D")
	_wheat_blades_mat = mat
	return mat

func get_outskirts_grass_blades_3d_mat(is_flower: bool = false) -> ShaderMaterial:
	if is_flower and _r36_wildflowers_mat != null:
		return _r36_wildflowers_mat
	if not is_flower and _r36_grass_blades_mat != null:
		return _r36_grass_blades_mat

	_ensure_fallbacks()
	var sh: Shader = _get_shader(SHADER_R33_GRASS_BLADES)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	var grass_p: String = _resolve_world_tex_path("r36_outskirts_meadow_grass.png")
	var grass_tex: Texture2D = _load_texture_robust(grass_p, _fallback_white, true)
	mat.set_shader_parameter("is_flower_mode", is_flower)
	mat.set_shader_parameter("ground_grass_tex", grass_tex)
	mat.set_shader_parameter("ground_tile_m", 4.4)
	mat.set_shader_parameter("tip_tint", Color(0.56, 0.72, 0.25))
	mat.set_shader_parameter("wind_strength", 0.068 if is_flower else 0.090)
	mat.set_shader_parameter("wind_speed", 1.75 if is_flower else 1.90)
	mat.set_shader_parameter("fade_start", 34.0)
	mat.set_shader_parameter("fade_end", 54.0)
	mat.set_meta(META_MAT_KEY, "R36_OUTSKIRTS_FLOWERS_3D" if is_flower else "R36_OUTSKIRTS_GRASS_3D")

	if is_flower:
		_r36_wildflowers_mat = mat
	else:
		_r36_grass_blades_mat = mat
	return mat


func get_r36_material_info() -> Dictionary:
	var pbr_on_disk: int = 0
	for k: String in R36_OUTSKIRTS_TEXTURE_KEYS:
		if _res_exists_on_disk(R36_TEX_DIR.path_join(k + ".png")):
			pbr_on_disk += 1
	var battle_sh: Shader = _get_shader(SHADER_R36_BATTLE_SPRITE)
	return {
		"r36_pbr_on_disk": pbr_on_disk,
		"r36_pbr_loaded": _r36_loaded_base_keys.size(),
		"r36_battle_sprite_shader_ok": battle_sh != null,
	}

func get_highlands_flower_blades_3d_mat(color_variant: String = "amber") -> ShaderMaterial:
	var key: String = color_variant.strip_edges().to_lower()
	if key == "blue":
		key = "sky"
	elif key != "sky" and key != "meadow":
		key = "amber"

	if _r37_flower_mats.has(key):
		return _r37_flower_mats[key] as ShaderMaterial

	_ensure_fallbacks()
	var sh: Shader = _get_shader(SHADER_R33_GRASS_BLADES)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	var grass_p: String = _resolve_world_tex_path("r36_outskirts_meadow_grass.png")
	var grass_tex: Texture2D = _load_texture_robust(grass_p, _fallback_white, true)
	var is_flower: bool = (key != "meadow")

	mat.set_shader_parameter("is_flower_mode", is_flower)
	mat.set_shader_parameter("ground_grass_tex", grass_tex)
	mat.set_shader_parameter("ground_tile_m", 4.4)
	if key == "sky":
		mat.set_shader_parameter("tip_tint", Color(0.44, 0.76, 0.98))
		mat.set_shader_parameter("wind_strength", 0.074)
		mat.set_shader_parameter("wind_speed", 1.72)
	elif key == "meadow":
		mat.set_shader_parameter("tip_tint", Color(0.42, 0.74, 0.28))
		mat.set_shader_parameter("wind_strength", 0.090)
		mat.set_shader_parameter("wind_speed", 1.88)
	else:
		mat.set_shader_parameter("tip_tint", Color(0.98, 0.80, 0.24))
		mat.set_shader_parameter("wind_strength", 0.074)
		mat.set_shader_parameter("wind_speed", 1.72)

	mat.set_shader_parameter("fade_start", 68.0)
	mat.set_shader_parameter("fade_end", 104.0)
	mat.set_meta(META_MAT_KEY, "R37_HIGHLANDS_%s_3D" % key.to_upper())
	_r37_flower_mats[key] = mat
	return mat


func get_highlands_bronze_mat(dark_patina: bool = false) -> ShaderMaterial:
	_ensure_fallbacks()
	var col: Color = Color(0.36, 0.31, 0.24) if dark_patina else Color(0.62, 0.49, 0.29)
	return get_world_mat("r36_ruins_carved_stone", Vector2.ONE, col, false, false, 0.0, Color.BLACK)

func _load_mip0_sheet_cached(res_path: String) -> Texture2D:
	var cache_key: String = res_path + "|nomip"
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key] as Texture2D

	var abs_p: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.has_mipmaps():
				img.clear_mipmaps()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			var clean_tex: ImageTexture = ImageTexture.create_from_image(img)
			clean_tex.set_meta(META_TEX_PATH, res_path)
			_tex_cache[cache_key] = clean_tex
			return clean_tex

	if _res_exists_on_disk(res_path):
		var tex: Texture2D = _load_texture_robust(res_path, _fallback_white, false)
		if tex != null:
			var rimg: Image = tex.get_image()
			if rimg != null and not rimg.is_empty():
				if rimg.is_compressed():
					rimg.decompress()
				if rimg.has_mipmaps():
					rimg.clear_mipmaps()
				if rimg.get_format() != Image.FORMAT_RGBA8:
					rimg.convert(Image.FORMAT_RGBA8)
				var clean_rtex: ImageTexture = ImageTexture.create_from_image(rimg)
				clean_rtex.set_meta(META_TEX_PATH, res_path)
				_tex_cache[cache_key] = clean_rtex
				return clean_rtex
			if not tex.has_mipmaps():
				_tex_cache[cache_key] = tex
				return tex
	return null


func get_char_sheet_texture(char_key: String) -> Texture2D:
	_ensure_fallbacks()
	var clean_k: String = char_key.strip_edges().to_lower()
	if not clean_k.is_empty():
		var fn: String = clean_k + "_sheet.png"
		var search_dirs: Array[String] = [
			R41_MONSTERS_DIR,
			R40_CHARS_DIR,
			R40_MONSTERS_DIR,
			R38_CHARS_DIR,
			R38_SOUTH_CHARS_DIR,
			R37_CHARS_DIR,
			R36_CHARS_DIR,
			R35_CHARS_DIR,
			R34_CHARS_DIR,
			R32_CHARS_DIR,
			R28_CHARS_DIR,
		]
		for d: String in search_dirs:
			var p: String = d.path_join(fn)
			var loaded: Texture2D = _load_mip0_sheet_cached(p)
			if loaded != null:
				return loaded
		var p_fb: String = _resolve_asset_path(R26_CHARS_DIR, R25_CHARS_DIR, fn)
		return _load_texture_robust(p_fb, _fallback_white, false)
	var raw_fn: String = char_key + "_sheet.png"
	var p_raw: String = _resolve_asset_path(R26_CHARS_DIR, R25_CHARS_DIR, raw_fn)
	return _load_texture_robust(p_raw, _fallback_white, false)


func get_prop_texture(prop_key: String) -> Texture2D:
	var p := _resolve_asset_path(R26_PROPS_DIR, R25_PROPS_DIR, prop_key + ".png")
	return _load_texture_robust(p, _fallback_white, true)


func _get_cached_prop_sprite_mat(prop_key: String, billboard_y: bool, emissive: float) -> ShaderMaterial:
	var t := get_prop_texture(prop_key)
	var ckey := "%s|%s|%.3f" % [prop_key, str(billboard_y), emissive]
	if _sprite_mat_cache.has(ckey):
		return _sprite_mat_cache[ckey] as ShaderMaterial
	var m := make_sprite_shader_mat(t, 1, 1, emissive)
	m.set_shader_parameter("billboard_y", billboard_y)
	m.set_meta(META_MAT_KEY, "SPR_" + ckey)
	_sprite_mat_cache[ckey] = m
	return m


func _detect_sheet_hframes(tex: Texture2D, hframes: int, vframes: int) -> int:
	if hframes > 0:
		return hframes
	if tex == null:
		return 6
	var vf: int = maxi(1, vframes)
	var th: int = tex.get_height()
	var tw: int = tex.get_width()
	if th >= vf * 48 and tw >= 48:
		var cell_h: int = maxi(48, int(round(float(th) / float(vf))))
		return maxi(1, int(round(float(tw) / float(cell_h))))
	return 8 if tw >= 700 else 6


func make_sprite_shader_mat(
	tex: Texture2D,
	hframes: int = 6,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	if hframes == 1 and vframes == 1:
		var mat := ShaderMaterial.new()
		mat.shader = _ensure_smooth_prop_single_shader()
		mat.set_shader_parameter("sprite_tex", tex if tex != null else _fallback_white)
		mat.set_shader_parameter("hframes", 1)
		mat.set_shader_parameter("vframes", 1)
		mat.set_shader_parameter("frame_col", 0)
		mat.set_shader_parameter("frame_row", 0)
		mat.set_shader_parameter("flip_h", false)
		mat.set_shader_parameter("billboard_y", true)
		mat.set_shader_parameter("alpha_scissor", 0.5)
		mat.set_shader_parameter("emissive_strength", emissive)
		mat.set_shader_parameter("backlight_wrap", 0.10)
		mat.set_shader_parameter("rim_strength", 0.10)
		mat.set_shader_parameter("ambient_lift", 0.0)
		return mat

	var vf: int = maxi(1, vframes)
	var eff_hf: int = hframes
	if tex != null and tex.get_height() >= vf * 48 and tex.get_width() >= 48:
		var auto_hf: int = _detect_sheet_hframes(tex, -1, vf)
		if eff_hf <= 0 or (eff_hf == 6 and auto_hf != 6):
			eff_hf = auto_hf
	return get_battle_sprite_mat(tex, eff_hf, vf, emissive)


func get_battle_sprite_mat(
	tex: Texture2D,
	hframes: int = -1,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	var use_tex: Texture2D = tex if tex != null else _fallback_white
	var vf: int = maxi(1, vframes)
	var det_hf: int = _detect_sheet_hframes(use_tex, hframes, vf)

	var sh: Shader = PRELOAD_R39_SPRITE_SHADER
	if sh == null:
		sh = _get_shader(SHADER_R39_SPRITE)
	var using_r39: bool = (sh != null)
	if sh == null:
		sh = PRELOAD_R38_SPRITE_SHADER
	if sh == null:
		sh = _get_shader(SHADER_R38_SPRITE)
	var using_r38: bool = (sh != null)
	if sh == null:
		sh = _get_shader(SHADER_R36_BATTLE_SPRITE)
	if sh == null:
		sh = _get_shader(SHADER_R30_SPRITE)
	if sh == null:
		sh = _get_shader(SHADER_R28_SPRITE)

	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("sprite_tex", use_tex)
	mat.set_shader_parameter("hframes", maxi(1, det_hf))
	mat.set_shader_parameter("vframes", vf)
	mat.set_shader_parameter("frame_col", 0)
	mat.set_shader_parameter("frame_row", 0)
	mat.set_shader_parameter("flip_h", false)
	mat.set_shader_parameter("billboard_y", true)
	mat.set_shader_parameter("alpha_scissor", 0.5)
	mat.set_shader_parameter("emissive_strength", emissive)
	mat.set_shader_parameter("backlight_wrap", 0.10)
	mat.set_shader_parameter("rim_strength", 0.10)
	mat.set_shader_parameter("ambient_lift", 0.0)
	mat.set_shader_parameter("tint", Color.WHITE)
	mat.set_shader_parameter("hit_flash", 0.0)
	mat.set_shader_parameter("hit_flash_color", Color(1.0, 0.94, 0.78))
	mat.set_shader_parameter("action_lean", 0.0)
	mat.set_shader_parameter("action_squash", 1.0)
	mat.set_shader_parameter("aura_rim_strength", 0.0)
	mat.set_shader_parameter("aura_rim_color", Color(0.32, 0.95, 1.0))
	if using_r38:
		mat.set_shader_parameter("tilt_back_rad", 0.0)
		mat.set_shader_parameter("hit_shake_x", 0.0)
	if using_r39:
		mat.set_shader_parameter("normal_relief_strength", 0.58)
		mat.set_shader_parameter("cam_distance_m", 20.0)
		mat.set_shader_parameter("near_outline_soften", 0.42)
		mat.set_shader_parameter("layer_depth_offset", 0.0)
		mat.set_shader_parameter("relief_shade_mult", 1.0)
	return mat


func get_occluded_silhouette_mat(
	tex: Texture2D,
	hframes: int = -1,
	vframes: int = 4,
	fill_col: Color = Color(0.32, 0.84, 1.0, 0.38),
	rim_col: Color = Color(1.0, 0.90, 0.52, 0.88)
) -> ShaderMaterial:
	_ensure_fallbacks()
	var use_tex: Texture2D = tex if tex != null else _fallback_white
	var vf: int = maxi(1, vframes)
	var det_hf: int = _detect_sheet_hframes(use_tex, hframes, vf)

	var sh: Shader = PRELOAD_R38_SILHOUETTE_SHADER
	if sh == null:
		sh = _get_shader(SHADER_R38_OCCLUDED_SILHOUETTE)

	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.render_priority = 4
	mat.set_shader_parameter("sprite_tex", use_tex)
	mat.set_shader_parameter("hframes", maxi(1, det_hf))
	mat.set_shader_parameter("vframes", vf)
	mat.set_shader_parameter("frame_col", 0)
	mat.set_shader_parameter("frame_row", 0)
	mat.set_shader_parameter("flip_h", false)
	mat.set_shader_parameter("billboard_y", true)
	mat.set_shader_parameter("tilt_back_rad", 0.0)
	mat.set_shader_parameter("hit_shake_x", 0.0)
	mat.set_shader_parameter("action_lean", 0.0)
	mat.set_shader_parameter("action_squash", 1.0)
	mat.set_shader_parameter("alpha_scissor", 0.5)
	mat.set_shader_parameter("fill_color", fill_col)
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("depth_bias_m", 0.30)
	return mat


func get_r38_material_info() -> Dictionary:
	var r38_heroes_on_disk: int = 0
	for hk: String in ["aren", "baron", "lina", "mia"]:
		var abs_p: String = ProjectSettings.globalize_path(R38_CHARS_DIR.path_join(hk + "_sheet.png"))
		if FileAccess.file_exists(abs_p):
			r38_heroes_on_disk += 1
	return {
		"r38_hero_sheets_on_disk": r38_heroes_on_disk,
		"r38_sprite_shader_ok": PRELOAD_R38_SPRITE_SHADER != null,
		"r38_silhouette_shader_ok": PRELOAD_R38_SILHOUETTE_SHADER != null,
	}

func get_r39_material_info() -> Dictionary:
	var info: Dictionary = get_r38_material_info()
	info["r39_sprite_shader_ok"] = (PRELOAD_R39_SPRITE_SHADER != null) or (_get_shader(SHADER_R39_SPRITE) != null)
	info["r39_sprite_shader_path"] = SHADER_R39_SPRITE
	return info

func get_r40_material_info() -> Dictionary:
	var info: Dictionary = get_r39_material_info()
	var npc_on_disk: int = 0
	var npc_mip0_ok: int = 0
	var npc_128_ok: int = 0
	for nk: String in R40_NPC_KEYS:
		var abs_p: String = ProjectSettings.globalize_path(R40_CHARS_DIR.path_join(nk + "_sheet.png"))
		if FileAccess.file_exists(abs_p):
			npc_on_disk += 1
			var t: Texture2D = get_char_sheet_texture(nk)
			if t != null:
				if not t.has_mipmaps():
					npc_mip0_ok += 1
				if t.get_height() == 512:
					npc_128_ok += 1
	info["r40_npc_sheets_on_disk"] = npc_on_disk
	info["r40_npc_sheets_mip0_ok"] = npc_mip0_ok
	info["r40_npc_sheets_128px_ok"] = npc_128_ok
	info["r40_sprite_shader_path"] = SHADER_R39_SPRITE
	return info


# ---------------------------------------------------------------------------
# Batcher, GLB Instancer & Geometry Primitive Delegations
# ---------------------------------------------------------------------------
func has_r27_glb(mesh_filename: String) -> bool:
	return _ensure_batcher().has_r27_glb(mesh_filename)

func load_r27_glb_scene(mesh_filename: String) -> Node3D:
	return _ensure_batcher().load_r27_glb_scene(mesh_filename)

func add_r27_glb_instance(
	parent: Node3D,
	node_name: String,
	mesh_filename: String,
	pos: Vector3,
	scale_v: Vector3,
	yaw_deg: float,
	material_overrides: Dictionary = {},
	cast_shadow: bool = true,
	static_batch: bool = false
) -> Node3D:
	return _ensure_batcher().add_r27_glb_instance(parent, node_name, mesh_filename, pos, scale_v, yaw_deg, material_overrides, cast_shadow, static_batch)

func begin_batch(root_parent: Node3D, chunk_size_m: float = 40.0) -> void:
	_ensure_batcher().begin_batch(root_parent, chunk_size_m)

func mark_no_batch(node: Node) -> void:
	_ensure_batcher().mark_no_batch(node)

func set_node_cast_shadow(node: GeometryInstance3D, enabled: bool) -> void:
	_ensure_batcher().set_node_cast_shadow(node, enabled)

func get_last_batch_stats() -> Dictionary:
	return _ensure_batcher().get_last_batch_stats()

func flush_batch() -> Dictionary:
	return _ensure_batcher().flush_batch()

func consolidate_rigid_group(group_root: Node3D, skip_subtrees: Array = [], allow_dynamic_children: bool = false) -> Dictionary:
	return _ensure_batcher().consolidate_rigid_group(group_root, skip_subtrees, allow_dynamic_children)


func consolidate_mesh_list(group_root: Node3D, collected: Array[MeshInstance3D], out_prefix: String = "", min_bucket_items: int = 1) -> Dictionary:
	return _ensure_batcher().consolidate_mesh_list(group_root, collected, out_prefix, min_bucket_items)

func _build_uv_box_mesh(size: Vector3, u_tile_m: float, v_tile_m: float, mat: Material) -> ArrayMesh:
	return _ensure_batcher()._build_uv_box_mesh(size, u_tile_m, v_tile_m, mat)

func make_box_mesh(
	size: Vector3,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE
) -> ArrayMesh:
	return _ensure_batcher().make_box_mesh(size, tex_key, tile_m, tint)

func _make_panel_box_mesh(
	size: Vector3,
	tex_key: String,
	face_u_span: float,
	face_v_span: float,
	tint: Color,
	emissive: float
) -> ArrayMesh:
	return _ensure_batcher()._make_panel_box_mesh(size, tex_key, face_u_span, face_v_span, tint, emissive)

func _emit_quad_uv(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	nrm: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2
) -> void:
	_ensure_batcher()._emit_quad_uv(st, p0, p1, p2, p3, nrm, uv0, uv1, uv2, uv3)

func _emit_tri_uv(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3,
	nrm: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2
) -> void:
	_ensure_batcher()._emit_tri_uv(st, p0, p1, p2, nrm, uv0, uv1, uv2)

func _register_mesh_for_batch(mi: MeshInstance3D, static_batch: bool) -> void:
	_ensure_batcher()._register_mesh_for_batch(mi, static_batch)

func _register_collider_for_batch(sb: StaticBody3D, static_batch: bool) -> void:
	_ensure_batcher()._register_collider_for_batch(sb, static_batch)

func add_textured_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_collider: bool = true,
	col_layer: int = 2,
	static_batch: bool = true
) -> MeshInstance3D:
	return _ensure_batcher().add_textured_box(parent, node_name, pos, size, tex_key, tile_m, tint, add_collider, col_layer, static_batch)

func add_rotated_textured_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	yaw_deg: float,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_collider: bool = true,
	col_layer: int = 2,
	double_sided: bool = false,
	static_batch: bool = true
) -> MeshInstance3D:
	return _ensure_batcher().add_rotated_textured_box(parent, node_name, pos, size, yaw_deg, tex_key, tile_m, tint, add_collider, col_layer, double_sided, static_batch)

func add_panel_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	tex_key: String,
	face_u_span: float,
	face_v_span: float,
	tint: Color = Color.WHITE,
	emissive: float = 0.0,
	add_collider: bool = false,
	col_layer: int = 2,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> MeshInstance3D:
	return _ensure_batcher().add_panel_box(parent, node_name, pos, size, tex_key, face_u_span, face_v_span, tint, emissive, add_collider, col_layer, yaw_deg, static_batch)

func add_box_collider(
	parent: Node3D,
	size: Vector3,
	col_layer: int = 2,
	body_name: String = "ColBody"
) -> StaticBody3D:
	return _ensure_batcher().add_box_collider(parent, size, col_layer, body_name)

func add_world_collider_box(
	parent: Node3D,
	body_name: String,
	pos: Vector3,
	size: Vector3,
	yaw_deg: float = 0.0,
	col_layer: int = 2,
	static_batch: bool = true
) -> StaticBody3D:
	return _ensure_batcher().add_world_collider_box(parent, body_name, pos, size, yaw_deg, col_layer, static_batch)

func add_prop_cutout(
	parent: Node3D,
	node_name: String,
	prop_key: String,
	pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float = 0.0,
	billboard_y: bool = false,
	emissive: float = 0.0,
	static_batch: bool = true
) -> MeshInstance3D:
	return _ensure_batcher().add_prop_cutout(parent, node_name, prop_key, pos, width_m, height_m, yaw_deg, billboard_y, emissive, static_batch)

func add_sloped_roof(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	width_x: float,
	depth_z: float,
	ridge_h: float,
	yaw_deg: float = 0.0,
	tex_key: String = "roof_terracotta",
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	ridge_along_x: bool = true,
	add_collider: bool = false,
	gable_tex_key: String = "plaster_timber_cream",
	static_batch: bool = true
) -> MeshInstance3D:
	return _ensure_batcher().add_sloped_roof(parent, node_name, pos, width_x, depth_z, ridge_h, yaw_deg, tex_key, tile_m, tint, ridge_along_x, add_collider, gable_tex_key, static_batch)

func add_cylinder_pillar(
	parent: Node3D,
	node_name: String,
	base_pos: Vector3,
	radius: float,
	height: float,
	tex_key: String = "timber_beam_dark",
	segments: int = 10,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_collider: bool = true,
	col_layer: int = 2,
	static_batch: bool = true
) -> MeshInstance3D:
	return _ensure_batcher().add_cylinder_pillar(parent, node_name, base_pos, radius, height, tex_key, segments, tile_m, tint, add_collider, col_layer, static_batch)

func add_arch_opening(
	parent: Node3D,
	node_name: String,
	center_base: Vector3,
	open_w: float,
	open_h: float,
	wall_thick: float,
	yaw_deg: float = 0.0,
	tex_key: String = "stone_foundation",
	trim_tex_key: String = "timber_beam_dark",
	tile_m: float = 4.0,
	add_collider: bool = true,
	static_batch: bool = true
) -> Node3D:
	return _ensure_batcher().add_arch_opening(parent, node_name, center_base, open_w, open_h, wall_thick, yaw_deg, tex_key, trim_tex_key, tile_m, add_collider, static_batch)

func add_stair_flight(
	parent: Node3D,
	node_name: String,
	start_pos: Vector3,
	end_pos: Vector3,
	width_m: float,
	step_count: int = 12,
	tread_tex: String = "plaza_flagstone",
	riser_tex: String = "stone_foundation",
	tile_m: float = 4.0,
	add_ramp_collider: bool = true,
	static_batch: bool = true
) -> Node3D:
	return _ensure_batcher().add_stair_flight(parent, node_name, start_pos, end_pos, width_m, step_count, tread_tex, riser_tex, tile_m, add_ramp_collider, static_batch)

func add_annulus_sector(
	parent: Node3D,
	node_name: String,
	center_y: float,
	r_inner: float,
	r_outer: float,
	thickness: float,
	ang0_deg: float,
	ang1_deg: float,
	segs: int,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_col: bool = true,
	col_layer: int = LAYER_WALKABLE,
	uv_radial: bool = false
) -> MeshInstance3D:
	return _ensure_batcher().add_annulus_sector(parent, node_name, center_y, r_inner, r_outer, thickness, ang0_deg, ang1_deg, segs, tex_key, tile_m, tint, add_col, col_layer, uv_radial)

func add_curved_wall(
	parent: Node3D,
	node_name: String,
	base_y: float,
	radius: float,
	wall_thickness: float,
	height: float,
	ang0_deg: float,
	ang1_deg: float,
	segs: int,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_col: bool = true,
	col_layer: int = LAYER_SOLID,
	with_cap: bool = true,
	cap_tex: String = "curb_stone"
) -> Node3D:
	return _ensure_batcher().add_curved_wall(parent, node_name, base_y, radius, wall_thickness, height, ang0_deg, ang1_deg, segs, tex_key, tile_m, tint, add_col, col_layer, with_cap, cap_tex)

func add_solid_prop_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	rot_deg: Vector3,
	tex_key: String,
	tile_m: float = 2.5,
	tint: Color = Color.WHITE,
	col_layer: int = LAYER_SOLID,
	static_batch: bool = true
) -> MeshInstance3D:
	return _ensure_batcher().add_solid_prop_box(parent, node_name, pos, size, rot_deg, tex_key, tile_m, tint, col_layer, static_batch)

func add_solid_cylinder(
	parent: Node3D,
	node_name: String,
	base_pos: Vector3,
	radius: float,
	height: float,
	tex_key: String,
	segs: int = 10,
	tile_m: float = 2.5,
	tint: Color = Color.WHITE,
	col_layer: int = LAYER_SOLID,
	static_batch: bool = true
) -> MeshInstance3D:
	return _ensure_batcher().add_solid_cylinder(parent, node_name, base_pos, radius, height, tex_key, segs, tile_m, tint, col_layer, static_batch)


func get_material_info() -> Dictionary:
	return get_r40_material_info()
