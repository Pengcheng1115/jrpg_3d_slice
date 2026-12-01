extends R35UITheme
class_name R38UITheme

## Round 38 Unified Hero Portrait Theme (Bright Sunlit B+):
## - Resolves playable hero portraits (`aren`, `baron`, `lina`, `mia`) FIRST from
##   `res://assets/round38_heroes/portraits/<hero_id>_0.png`, cached cleanly as
##   mipmap-enabled `ImageTexture` / `Texture2D` for crisp linear downscaling with
##   zero aliasing or distortion across HUD cards, menus, Chain Attack, and dialogue.
## - Transparently falls back to `super.resolve_portrait(hero_id)` for all NPCs
##   (e.g. `morris`, `kai`) and monster portraits (`mon_*`).

const R38_PORTRAITS_DIR: String = "res://assets/round38_heroes/portraits"
const R38_HERO_IDS: Array[String] = ["aren", "baron", "lina", "mia"]

static var _r38_portrait_cache: Dictionary = {}


static func _normalize_r38_hero_id(hero_id: String) -> String:
	var clean_id: String = hero_id.strip_edges().to_lower()
	for suffix: String in ["_0", "_1", "_2", "_3"]:
		if clean_id.ends_with(suffix):
			clean_id = clean_id.substr(0, clean_id.length() - suffix.length())
			break
	if clean_id.is_empty():
		clean_id = "aren"
	return clean_id


static func is_r38_hero_portrait(hero_id: String) -> bool:
	return R38_HERO_IDS.has(_normalize_r38_hero_id(hero_id))


static func clear_r38_portrait_cache() -> void:
	_r38_portrait_cache.clear()


static func _load_r38_portrait_tex(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if not img.has_mipmaps():
				img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		var res2: Resource = ResourceLoader.load(res_path)
		if res2 is Texture2D:
			return res2 as Texture2D
	return null


func resolve_portrait(hero_id: String) -> Texture2D:
	var clean_id: String = _normalize_r38_hero_id(hero_id)
	if R38_HERO_IDS.has(clean_id):
		if _r38_portrait_cache.has(clean_id):
			return _r38_portrait_cache[clean_id] as Texture2D
		var r38_path: String = R38_PORTRAITS_DIR.path_join(clean_id + "_0.png")
		var tex: Texture2D = _load_r38_portrait_tex(r38_path)
		if tex != null:
			_r38_portrait_cache[clean_id] = tex
			return tex
	return super.resolve_portrait(hero_id)


func resolve_portrait_variant(hero_id: String, expr_idx: int = 0) -> Texture2D:
	var clean_id: String = _normalize_r38_hero_id(hero_id)
	var clamped_expr: int = maxi(0, expr_idx)
	if R38_HERO_IDS.has(clean_id):
		var cache_key: String = "%s_%d" % [clean_id, clamped_expr]
		if _r38_portrait_cache.has(cache_key):
			return _r38_portrait_cache[cache_key] as Texture2D
		if clamped_expr > 0:
			var var_path: String = R38_PORTRAITS_DIR.path_join("%s_%d.png" % [clean_id, clamped_expr])
			var var_tex: Texture2D = _load_r38_portrait_tex(var_path)
			if var_tex != null:
				_r38_portrait_cache[cache_key] = var_tex
				return var_tex
		var base_tex: Texture2D = resolve_portrait(clean_id)
		if base_tex != null:
			_r38_portrait_cache[cache_key] = base_tex
		return base_tex

	if clamped_expr > 0:
		var npc_var_path: String = PORTRAITS_DIR.path_join("%s_%d.png" % [clean_id, clamped_expr])
		var npc_tex: Texture2D = _load_tex_safe(npc_var_path)
		if npc_tex != null:
			return npc_tex
	return super.resolve_portrait(hero_id)
