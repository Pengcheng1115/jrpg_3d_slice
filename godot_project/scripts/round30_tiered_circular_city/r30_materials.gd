extends R29Materials
class_name R30Materials

## Round 30 Mip-0 Razor-Sharp Character Pipeline & Smooth-Pixel World Material Library.
## - CRITICAL FIX: Overrides `_load_texture_robust` so mipmaps are ONLY forced for
##   world/foliage/prop paths (`not ("/sprites/chars/" in res_path)`), NEVER on
##   character sheets!
## - Overrides `get_char_sheet_texture` to load from `R28_CHARS_DIR` (falling back
##   to R26 -> R25) with `want_mipmaps = false`, stripping mipmaps if any existed.
## - Overrides `make_sprite_shader_mat` so multi-frame sprites use `r30_hd2d_sprite.gdshader`
##   (`textureLod(..., 0.0)`), keeping Smooth-Pixel AA anti-shimmer for all 1x1 props,
##   world textures, and foliage.
## - Overrides `add_annulus_sector` so circular terraces & plaza sectors always use planar XZ
##   UVs on top/bottom surfaces (eliminating radial wedge stretching).

const SHADER_R30_SPRITE: String = "res://shaders/round30_tiered_circular_city/r30_hd2d_sprite.gdshader"


func _load_texture_robust(
	res_path: String,
	fallback: Texture2D = null,
	want_mipmaps: bool = false
) -> Texture2D:
	_ensure_fallbacks()
	var is_char_sheet: bool = "/sprites/chars/" in res_path
	if not is_char_sheet:
		# World, foliage, and prop surfaces rely on Smooth-Pixel AA mipmaps to eliminate shimmer.
		return super._load_texture_robust(res_path, fallback, true)

	# Character sheets must NEVER generate or retain mipmaps so faces stay crisp at all distances.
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


func get_char_sheet_texture(char_key: String) -> Texture2D:
	_ensure_fallbacks()
	var fn: String = char_key + "_sheet.png"
	var p28: String = R28_CHARS_DIR.path_join(fn)
	if _res_exists_on_disk(p28):
		return _load_texture_robust(p28, _fallback_white, false)
	var p_fallback: String = _resolve_asset_path(R26_CHARS_DIR, R25_CHARS_DIR, fn)
	return _load_texture_robust(p_fallback, _fallback_white, false)


func _is_sprite_shader_path(sh_path: String) -> bool:
	if sh_path == SHADER_R30_SPRITE:
		return true
	return super._is_sprite_shader_path(sh_path)


func make_sprite_shader_mat(
	tex: Texture2D,
	hframes: int = 6,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	if hframes == 1 and vframes == 1:
		return super.make_sprite_shader_mat(tex, hframes, vframes, emissive)

	var sh: Shader = _get_shader(SHADER_R30_SPRITE)
	if sh == null:
		sh = _get_shader(SHADER_R28_SPRITE)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("sprite_tex", tex if tex != null else _fallback_white)
	mat.set_shader_parameter("hframes", maxi(1, hframes))
	mat.set_shader_parameter("vframes", maxi(1, vframes))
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
	# Enforce planar XZ top/bottom tiling so wide circular decks & rings never stretch radially.
	var _ignored_uv_radial: bool = uv_radial
	return super.add_annulus_sector(
		parent,
		node_name,
		center_y,
		r_inner,
		r_outer,
		thickness,
		ang0_deg,
		ang1_deg,
		segs,
		tex_key,
		tile_m,
		tint,
		add_col,
		col_layer,
		false
	)
