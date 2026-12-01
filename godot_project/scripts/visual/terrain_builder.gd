extends RefCounted
class_name TerrainBuilder

const TERRAIN_SHADER_PATH := "res://shaders/jrpg_terrain_4layer.gdshader"
const VERTEX_SPACING := 0.5
const REGION_SIZE := 256
const MAP_SPAN := 256.0
const SPLAT_RES := 512 # 0.5m per pixel over [-128..+128]

static var _cached_textures: Dictionary = {}


## Builds a Terrain3D node powered by Terrain3D v1.1.0 + 4-layer toon cel shader.
## Returns { "terrain": Node3D, "splat_tex": ImageTexture, "textures": Dictionary }
static func build_terrain(parent: Node3D, scene_mode: int, target_cam: Camera3D, building_pads: Array[Dictionary] = []) -> Dictionary:
	var textures := _ensure_textures()
	var splat_tex := _build_splat_texture(scene_mode, building_pads)
	var height_img := _build_height_image(scene_mode, building_pads)

	var t3d: Node3D = null
	if ClassDB.class_exists("Terrain3D"):
		t3d = ClassDB.instantiate("Terrain3D") as Node3D
		t3d.name = "Terrain3DWorld"
		t3d.set("free_editor_textures", false)
		t3d.set("region_size", REGION_SIZE)
		t3d.set("vertex_spacing", VERTEX_SPACING)
		t3d.set("mesh_lods", 5)
		t3d.set("mesh_size", 48)
		t3d.set("collision_mode", 3) # FullGame
		t3d.set("cast_shadows", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if target_cam != null:
			t3d.set("clipmap_target", target_cam)
			t3d.set("collision_target", target_cam)

		var tmat: Resource = ClassDB.instantiate("Terrain3DMaterial") as Resource
		var sh := ResourceLoader.load(TERRAIN_SHADER_PATH) as Shader
		tmat.set("shader_override", sh)
		tmat.set("shader_override_enabled", true)
		t3d.set("material", tmat)

		var tassets := _create_terrain_assets(textures)
		t3d.set("assets", tassets)
		parent.add_child(t3d)

		# Apply shader parameters via Terrain3DMaterial.set_shader_param after node enters tree
		tmat.call("set_shader_param", &"scene_mode", scene_mode)
		tmat.call("set_shader_param", &"ground_level", 0.0)
		tmat.call("set_shader_param", &"world_span", MAP_SPAN)
		tmat.call("set_shader_param", &"splat_map", splat_tex)
		tmat.call("set_shader_param", &"tex_grass", textures["grass"])
		tmat.call("set_shader_param", &"tex_dirt", textures["dirt"])
		tmat.call("set_shader_param", &"tex_stone", textures["stone"])
		tmat.call("set_shader_param", &"tex_flower", textures["flower"])
		tmat.call("update", 0)

		var data: Object = t3d.get("data")
		if data != null:
			data.call("import_images", [height_img, null, null], Vector3(-128.0, 0.0, -128.0), 0.0, 1.0)
			data.call("update_maps", 0, true, false)

		var col_obj: Object = t3d.get("collision")
		if col_obj != null:
			col_obj.call("build")

		return {
			"terrain": t3d,
			"splat_tex": splat_tex,
			"textures": textures,
			"using_terrain3d": true,
		}

	# Fallback only if GDExtension unavailable (never expected on Windows 4.7.2)
	push_warning("[TerrainBuilder] Terrain3D class unavailable; falling back to subdivided mesh")
	return {"terrain": null, "splat_tex": splat_tex, "textures": textures, "using_terrain3d": false}


static func _create_terrain_assets(textures: Dictionary) -> Resource:
	var tassets := ClassDB.instantiate("Terrain3DAssets") as Resource
	if tassets == null:
		return null
	var specs := [
		{"id": 0, "name": "MeadowGrass", "tex": textures["grass"], "uv": 0.24},
		{"id": 1, "name": "SunlitDirt", "tex": textures["dirt"], "uv": 0.30},
		{"id": 2, "name": "CobbleStone", "tex": textures["stone"], "uv": 0.28},
		{"id": 3, "name": "WildflowerMeadow", "tex": textures["flower"], "uv": 0.28},
	]
	for sp in specs:
		var ta := ClassDB.instantiate("Terrain3DTextureAsset") as Resource
		if ta != null:
			ta.set("id", sp["id"])
			ta.set("name", sp["name"])
			ta.set("albedo_texture", sp["tex"])
			ta.set("uv_scale", sp["uv"])
			tassets.call("set_texture_asset", sp["id"], ta)
	return tassets


## Analytical world height function used identically for Terrain3D generation & prop placement.
static func get_height_at(x: float, z: float, scene_mode: int, building_pads: Array[Dictionary] = []) -> float:
	if scene_mode == 0:
		# Town: flat central plaza, north/south avenues, terrace zone, and building pads
		var plaza_r := Vector2(x / 15.5, z / 14.5).length()
		var flat_mask := 1.0 - _smoothstep(0.95, 1.45, plaza_r)

		# South & North cobblestone corridors
		if absf(x) < 6.5 and z > -36.0 and z < 42.0:
			var ave_w := 1.0 - _smoothstep(3.8, 7.5, absf(x))
			flat_mask = maxf(flat_mask, ave_w)

		# Northeast terrace pad [9..33] x [-30..-6] with smooth outer hill transition
		if x > 6.5 and x < 44.0 and z > -42.0 and z < -4.0:
			var tx := _smoothstep(6.5, 10.5, x) * (1.0 - _smoothstep(32.5, 44.0, x))
			var tz := _smoothstep(-42.0, -29.0, z) * (1.0 - _smoothstep(-7.5, -4.0, z))
			flat_mask = maxf(flat_mask, tx * tz)

		# Building pads flat for zero clipping/floating
		for pad in building_pads:
			var pp: Vector3 = pad.get("pos", Vector3.ZERO)
			var pr: float = float(pad.get("pad_radius", 7.2))
			var d := Vector2(x - pp.x, z - pp.z).length()
			flat_mask = maxf(flat_mask, 1.0 - _smoothstep(pr * 0.72, pr * 1.25, d))

		# Keep 02_grass_closeup spot (-7.5, 17.5) gently grounded (~0.08m) so camera offset stays aligned
		var d_gc := Vector2(x + 7.5, z - 17.5).length()
		var gc_flatten := 1.0 - _smoothstep(1.8, 5.5, d_gc)
		flat_mask = maxf(flat_mask, gc_flatten * 0.85)

		# Keep playable 84m x 78m town floor gentle so buildings & NE terrace never sit inside crater pits,
		# then smoothly roll into lush hills OUTSIDE the town wall & perimeter (r > 36m, z < -37m)
		var town_core_mask := 1.0 - _smoothstep(30.0, 44.0, Vector2(x * 0.92, z).length())
		flat_mask = maxf(flat_mask, town_core_mask)
		# Keep North Wall corridor level along [-30..+30] at z in [-36..-31]
		if absf(x) < 30.0 and z > -37.5 and z < -28.0:
			var wall_f := (1.0 - _smoothstep(24.0, 32.0, absf(x))) * (1.0 - _smoothstep(-32.0, -37.5, z))
			flat_mask = maxf(flat_mask, wall_f)

		# Organic rolling hills rising outside town perimeter & behind North Gate
		var dist_center := Vector2(x * 0.88, z * 0.92).length()
		var hill_env := _smoothstep(32.0, 62.0, dist_center)
		var outer_ridge := _smoothstep(42.0, 88.0, dist_center)
		var north_backdrop := _smoothstep(-37.0, -76.0, z) * 7.2
		var wave_a := sin(x * 0.052 + 0.4) * cos(z * 0.050 - 0.3) * 0.5 + 0.5
		var wave_b := sin(x * 0.11 - z * 0.085) * 0.5 + 0.5
		var raw_h := (wave_a * 4.6 + wave_b * 1.55) * hill_env + outer_ridge * 5.2 + north_backdrop
		# Gentle micro meadow undulation in outer playable lawns
		var micro := (sin(x * 0.20) * cos(z * 0.18) * 0.5 + 0.5) * 0.22 * _smoothstep(14.5, 24.0, dist_center)
		return raw_h * (1.0 - flat_mask) + micro * (1.0 - maxf(flat_mask * 0.85, 0.0))

	# Scene Mode 1: Independent Rolling Grassland Battle Arena (broad gentle foreground, rolling hills behind)
	var battle_r := Vector2(x / 10.5, z / 6.5).length()
	var arena_flat := 1.0 - _smoothstep(0.95, 1.85, battle_r)
	var cam_corridor := (1.0 - _smoothstep(10.0, 20.0, absf(x))) * (1.0 - _smoothstep(5.0, 16.0, absf(z - 4.0)))
	arena_flat = maxf(arena_flat, cam_corridor * 0.96)

	var dist_b := Vector2(x * 0.65, (z + 10.0) * 0.88).length()
	var env_mid := _smoothstep(12.0, 34.0, dist_b)
	var env_far := _smoothstep(26.0, 74.0, dist_b)
	var north_rise := _smoothstep(-8.0, -54.0, z) * 6.5
	var flank_rise := _smoothstep(18.5, 56.0, absf(x)) * 2.8
	var w1 := sin(x * 0.062 + 0.8) * cos(z * 0.058 - 0.5) * 0.5 + 0.5
	var w2 := sin(x * 0.12 - z * 0.09) * 0.5 + 0.5
	var hill_h := (w1 * 3.2 + w2 * 1.1) * env_mid + north_rise + flank_rise + env_far * 3.0
	return hill_h * (1.0 - arena_flat)


## Returns true where MultiMesh grass tufts may be placed cleanly (never inside stone plaza, paths, or buildings).
static func is_grass_allowed(x: float, z: float, scene_mode: int, exclusions: Array[Dictionary] = []) -> bool:
	if scene_mode == 0:
		# Exclude central cobblestone plaza
		if Vector2(x / 14.3, z / 13.3).length() <= 1.0:
			return false
		# Exclude south & north cobblestone avenues + north dirt road
		if absf(x) < 3.55 and z >= -55.0 and z <= 45.0:
			return false
		# Exclude Northeast Terrace stone deck
		if x >= 9.4 and x <= 32.2 and z >= -29.4 and z <= -6.4:
			return false
		# Exclude North stone wall strip
		if absf(z + 33.8) < 1.5 and absf(x) < 30.0:
			return false
		# Exclude side dirt lanes
		var lanes := [
			[Vector2(-10.5, 6.0), Vector2(-17.5, 11.5)],
			[Vector2(-10.5, -5.5), Vector2(-16.0, -13.5)],
			[Vector2(-12.5, 0.0), Vector2(-25.0, -1.5)],
			[Vector2(10.5, 6.5), Vector2(15.5, 11.5)],
			[Vector2(10.5, -5.5), Vector2(14.5, -7.0)],
		]
		for ln in lanes:
			if _dist_to_segment(Vector2(x, z), ln[0], ln[1]) < 2.65:
				return false
	else:
		# Battle scene: keep narrow center dirt trail clear of tall tufts so trail reads clearly
		var road_z := -0.4 + sin(x * 0.16) * 0.95
		if absf(z - road_z) < 1.25 and absf(x) < 26.0:
			return false

	# Exclude buildings, trees, rocks, fountain, NPCs
	for ex in exclusions:
		var ep: Vector2 = ex.get("pos2", Vector2.ZERO)
		var er: float = float(ex.get("radius", 1.2))
		if Vector2(x - ep.x, z - ep.y).length() < er:
			return false
	return true


static func _build_height_image(scene_mode: int, building_pads: Array[Dictionary]) -> Image:
	var img := Image.create(SPLAT_RES, SPLAT_RES, false, Image.FORMAT_RF)
	for py in range(SPLAT_RES):
		var wz := (float(py) - 256.0) * VERTEX_SPACING
		for px in range(SPLAT_RES):
			var wx := (float(px) - 256.0) * VERTEX_SPACING
			var h := get_height_at(wx, wz, scene_mode, building_pads)
			img.set_pixel(px, py, Color(h, 0.0, 0.0, 1.0))
	return img


static func _build_splat_texture(scene_mode: int, _building_pads: Array[Dictionary]) -> ImageTexture:
	var img := Image.create(SPLAT_RES, SPLAT_RES, false, Image.FORMAT_RGBA8)
	for py in range(SPLAT_RES):
		var wz := (float(py) - 256.0) * VERTEX_SPACING
		for px in range(SPLAT_RES):
			var wx := (float(px) - 256.0) * VERTEX_SPACING
			var r_dirt := 0.0
			var g_stone := 0.0
			var b_flower := 0.0

			if scene_mode == 0:
				var p := Vector2(wx, wz)
				var plaza_r := Vector2(wx / 14.0, wz / 13.0).length()
				var plaza_m := 1.0 - _smoothstep(0.97, 1.02, plaza_r)
				var s_ave := 1.0 - _smoothstep(2.9, 3.3, _dist_to_segment(p, Vector2(0.0, 11.0), Vector2(0.0, 44.0)))
				var n_ave := 1.0 - _smoothstep(2.9, 3.3, _dist_to_segment(p, Vector2(0.0, -34.0), Vector2(0.0, -11.0)))
				g_stone = clampf(maxf(plaza_m, maxf(s_ave, n_ave)), 0.0, 1.0)

				var n_dirt := 1.0 - _smoothstep(2.6, 3.3, _dist_to_segment(p, Vector2(0.0, -68.0), Vector2(0.0, -33.0)))
				var d_lane := minf(
					minf(_dist_to_segment(p, Vector2(-10.5, 6.0), Vector2(-17.5, 11.5)), _dist_to_segment(p, Vector2(-10.5, -5.5), Vector2(-16.0, -13.5))),
					minf(_dist_to_segment(p, Vector2(-12.5, 0.0), Vector2(-25.0, -1.5)), minf(_dist_to_segment(p, Vector2(10.5, 6.5), Vector2(15.5, 11.5)), _dist_to_segment(p, Vector2(10.5, -5.5), Vector2(14.5, -7.0))))
				)
				var side_dirt := 1.0 - _smoothstep(2.1, 2.8, d_lane)
				r_dirt = clampf(maxf(n_dirt, side_dirt), 0.0, 1.0) * (1.0 - g_stone)

				var fl_wave := sin(wx * 0.14 + 0.6) * cos(wz * 0.13 - 0.4) * 0.5 + 0.5
				var out_town := _smoothstep(15.0, 26.0, Vector2(wx, wz).length())
				b_flower = clampf(_smoothstep(0.45, 0.78, fl_wave) * out_town, 0.0, 1.0) * (1.0 - maxf(r_dirt, g_stone))
			else:
				# Battle grassland: meandering dirt battle trail + gravelly shoulder + rich wildflower meadows
				var road_z := -0.4 + sin(wx * 0.16) * 0.95
				var d_road := absf(wz - road_z)
				var road_fade := 1.0 - _smoothstep(16.0, 32.0, absf(wx))
				r_dirt = (1.0 - _smoothstep(1.15, 2.25, d_road)) * road_fade
				# Subtle gravel/stone patches along trail shoulders & battle edge
				var shoulder := _smoothstep(1.3, 1.85, d_road) * (1.0 - _smoothstep(2.1, 2.85, d_road))
				var patch_n := sin(wx * 0.42 + wz * 0.37) * 0.5 + 0.5
				g_stone = clampf(shoulder * _smoothstep(0.45, 0.72, patch_n) * road_fade * 0.75, 0.0, 1.0)

				var fl_wave := sin(wx * 0.17 - 0.5) * cos(wz * 0.15 + 0.8) * 0.5 + 0.5
				b_flower = clampf(_smoothstep(0.38, 0.76, fl_wave), 0.0, 1.0) * (1.0 - clampf(r_dirt + g_stone, 0.0, 1.0))

			img.set_pixel(px, py, Color(r_dirt, g_stone, b_flower, 1.0))
	return ImageTexture.create_from_image(img)


static func _ensure_textures() -> Dictionary:
	if not _cached_textures.is_empty():
		return _cached_textures

	_cached_textures = {
		"grass": _gen_grass_tex(),
		"dirt": _gen_dirt_tex(),
		"stone": _gen_stone_tex(),
		"flower": _gen_flower_tex(),
	}
	return _cached_textures


static func _gen_grass_tex() -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	var base := Color("#6AB04B")
	var dark := Color("#5B9C40")
	var light := Color("#7DC15B")
	var blade_col := Color("#88CA65")

	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var n1 := _periodic_noise(u, v, 6)
			var n2 := _periodic_noise(u + 0.37, v + 0.61, 14)
			var n3 := _periodic_noise(u + 0.19, v + 0.83, 28)
			var col := base.lerp(dark, n1 * 0.34).lerp(light, n2 * 0.30)
			if n3 > 0.68:
				col = col.lerp(blade_col, (n3 - 0.68) * 1.4)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _gen_dirt_tex() -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	var base := Color("#C29B6B")
	var dark := Color("#AB8458")
	var light := Color("#D1AE82")
	var pebble := Color("#9A8B78")

	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var n1 := _periodic_noise(u, v, 5)
			var n2 := _periodic_noise(u + 0.42, v + 0.17, 16)
			var n3 := _periodic_noise(u + 0.71, v + 0.53, 32)
			var col := base.lerp(dark, n1 * 0.32).lerp(light, n2 * 0.24)
			if n3 > 0.78:
				col = col.lerp(pebble, 0.45)
			elif n3 < 0.20:
				col = col.lerp(dark, 0.25)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _periodic_noise(u: float, v: float, freq: int) -> float:
	var fu := fposmod(u, 1.0) * float(freq)
	var fv := fposmod(v, 1.0) * float(freq)
	var ix := int(floorf(fu)) % freq
	var iy := int(floorf(fv)) % freq
	var ix1 := (ix + 1) % freq
	var iy1 := (iy + 1) % freq
	var tx: float = fu - floorf(fu)
	var ty: float = fv - floorf(fv)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := _hash_px(ix, iy)
	var b := _hash_px(ix1, iy)
	var c := _hash_px(ix, iy1)
	var d := _hash_px(ix1, iy1)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


static func _gen_stone_tex() -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	var tones := [Color("#BFB6A8"), Color("#B4AA9B"), Color("#C9C1B3"), Color("#AEA496")]
	var mortar := Color("#8B8072")
	var rows := 8
	var cols := 8
	var rh := sz / rows
	var cw := sz / cols
	for y in range(sz):
		var r := y / rh
		var offset := (cw / 2) if (r % 2 == 1) else 0
		var in_y := y % rh
		for x in range(sz):
			var lx := (x + offset) % sz
			var c := lx / cw
			var in_x := lx % cw
			var edge_dist := mini(mini(in_x, cw - in_x), mini(in_y, rh - in_y))
			if edge_dist < 3:
				img.set_pixel(x, y, mortar)
			else:
				var idx := (r * 13 + c * 7) % tones.size()
				var grain := (_hash_px(x, y) - 0.5) * 0.06
				var col: Color = tones[idx]
				col = Color(clampf(col.r + grain, 0.0, 1.0), clampf(col.g + grain, 0.0, 1.0), clampf(col.b + grain, 0.0, 1.0))
				if edge_dist < 6:
					col = col.lerp(mortar, 0.22)
				img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _gen_flower_tex() -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	var base := Color("#74B852")
	var alt := Color("#65A646")
	var blossom_cols := [
		Color("#F5DA6B"), # Buttercup yellow
		Color("#FFF7E4"), # Daisy cream
		Color("#8ACCEE"), # Sky periwinkle
		Color("#EA8370"), # Warm coral
	]

	for y in range(sz):
		for x in range(sz):
			var u := float(x) / float(sz)
			var v := float(y) / float(sz)
			var n1 := sin(u * TAU * 4.0) * cos(v * TAU * 4.0) * 0.5 + 0.5
			var col := base.lerp(alt, n1 * 0.35)
			img.set_pixel(x, y, col)

	# Paint crisp stylized blossom clusters on seamless grid
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261118
	for _i in range(210):
		var cx := rng.randi_range(6, sz - 7)
		var cy := rng.randi_range(6, sz - 7)
		var bcol: Color = blossom_cols[rng.randi() % blossom_cols.size()]
		var rad := rng.randi_range(2, 4)
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if dx * dx + dy * dy <= rad * rad:
					var px := (cx + dx + sz) % sz
					var py := (cy + dy + sz) % sz
					var center_mix := 1.0 if (dx * dx + dy * dy > 1) else 0.7
					img.set_pixel(px, py, bcol.lerp(Color("#F6C042"), 1.0 - center_mix))

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _hash_px(x: int, y: int) -> float:
	var h := ((x * 73856093) ^ (y * 19349663)) & 1023
	return float(h) / 1023.0


static func _smoothstep(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var pa := p - a
	var ba := b - a
	var h := clampf(pa.dot(ba) / maxf(ba.length_squared(), 0.0001), 0.0, 1.0)
	return (pa - ba * h).length()
