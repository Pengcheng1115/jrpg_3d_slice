extends RefCounted
class_name MaterialStylizer

const TOON_SHADER_PATH := "res://shaders/jrpg_toon.gdshader"
const OUTLINE_SHADER_PATH := "res://shaders/jrpg_outline.gdshader"
const ANIM_LIB_PATH := "res://assets/models/chars/humanoid_anim_library.glb"
const R6_HERO_ANIMS_PATH := "res://assets/anims_round6/r6_hero_exclusive_anims.glb"
const R6_HERO_ANIM_NAMES := [
	"aren_attack", "aren_skill", "aren_victory",
	"baron_attack", "baron_skill", "baron_victory",
	"lina_attack", "lina_skill", "lina_victory",
]

static var _toon_shader: Shader = null
static var _outline_shader: Shader = null
static var _shared_anim_lib: AnimationLibrary = null
static var _r6_hero_anim_cache: Dictionary = {}
static var _contact_shadow_tex: ImageTexture = null


static func _ensure_shaders() -> void:
	if _toon_shader == null:
		_toon_shader = load(TOON_SHADER_PATH) as Shader
	if _outline_shader == null:
		_outline_shader = load(OUTLINE_SHADER_PATH) as Shader


## Recursively converts all MeshInstance3D surfaces under root into unified JRPG cel-shading
## while preserving each model's embedded albedo texture and adding inverted-hull outlines.
## preset: "character" | "monster" | "building" | "town_bg" | "prop" | "foliage" | "ground" | "stone_floor"
## tone_profile: "default" | "ai" | "quaternius" | "tinytreats"
static func stylize_node(root: Node, preset: String = "character", add_outline: bool = true, tone_profile: String = "default") -> void:
	if root == null:
		return
	_ensure_shaders()

	var outline_width := 0.0032
	var use_vc_normals := false
	var use_three_band := false
	var rim_power := 4.5
	var rim_intensity := 0.20
	var is_char_preset := false
	match preset:
		"building":
			outline_width = 0.010
			use_vc_normals = false
		"town_bg":
			outline_width = 0.008
			use_vc_normals = false
			use_three_band = false
			rim_power = 4.5
			rim_intensity = 0.14
			is_char_preset = false
		"prop":
			outline_width = 0.007
			use_vc_normals = false
		"foliage":
			outline_width = 0.005
			use_vc_normals = false
		"ground", "stone_floor":
			outline_width = 0.0
			add_outline = false
			use_three_band = false
			rim_intensity = 0.06
			is_char_preset = false
		_:
			# Characters & monsters use 0.0032m thin ink outline + 3-band toon + upgraded rim light
			outline_width = 0.0032
			use_vc_normals = false
			use_three_band = true
			rim_power = 3.3
			rim_intensity = 0.36
			is_char_preset = true

	var sat := 1.02
	var val := 1.00
	var shadow_min := 0.58 if is_char_preset else 0.56
	match tone_profile:
		"ai":
			# Slightly soften high contrast and lift dark baked shadows on AI models
			sat = 0.94
			val = 1.06
			shadow_min = 0.60
		"quaternius":
			sat = 1.04
			val = 1.03
			shadow_min = 0.58
		"tinytreats":
			sat = 1.00
			val = 1.00
			shadow_min = 0.58 if is_char_preset else 0.56
		_:
			sat = 1.02
			val = 1.00
			shadow_min = 0.58 if is_char_preset else 0.56

	var root_atlas_meta := root.has_meta("face_atlas_4x1") and bool(root.get_meta("face_atlas_4x1"))
	_stylize_recursive(root, outline_width, use_vc_normals, add_outline, sat, val, shadow_min, use_three_band, rim_power, rim_intensity, is_char_preset, root_atlas_meta)


static func _detect_row3_4tile_face_uv(mesh: Mesh, surface_idx: int) -> bool:
	var arrays := mesh.surface_get_arrays(surface_idx)
	if arrays.size() <= Mesh.ARRAY_TEX_UV:
		return false
	var uvs = arrays[Mesh.ARRAY_TEX_UV]
	if not (uvs is PackedVector2Array):
		return false
	var in_tile0 := 0
	var in_tile1 := 0
	for uv in (uvs as PackedVector2Array):
		if uv.y > 0.752:
			if uv.x >= 0.0 and uv.x < 0.25:
				in_tile0 += 1
			elif uv.x >= 0.25 and uv.x < 0.50:
				in_tile1 += 1
	return in_tile0 > 0 and in_tile1 == 0


static func _stylize_recursive(node: Node, outline_width: float, use_vc_normals: bool, add_outline: bool, sat: float, val: float, shadow_min: float, use_three_band: bool, rim_power: float, rim_intensity: float, is_char_preset: bool, root_atlas_meta: bool) -> void:
	if node is MeshInstance3D and node.name != "ContactShadowDisc":
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh != null:
			var node_lower := mi.name.to_lower()
			var is_water_node := (node_lower == "water") or ("fountain_water" in node_lower) or ("pond" in node_lower) or ("water_surface" in node_lower)
			var is_glow_node := ("lantern" in node_lower) or ("bulb" in node_lower) or ("flame" in node_lower) or ("lampglass" in node_lower) or ("torch" in node_lower and "fire" in node_lower)
			var node_atlas_meta := root_atlas_meta or (mi.has_meta("face_atlas_4x1") and bool(mi.get_meta("face_atlas_4x1")))

			for s_idx in range(mesh.get_surface_count()):
				var orig_mat: Material = mi.get_active_material(s_idx)
				if orig_mat == null:
					orig_mat = mesh.surface_get_material(s_idx)

				var mat_name_lower := orig_mat.resource_name.to_lower() if orig_mat != null else ""
				var is_water := is_water_node or (mat_name_lower == "water") or ("water_mat" in mat_name_lower) or ("fountainwater" in mat_name_lower)
				var is_glow := is_glow_node or ("glow" in mat_name_lower) or ("emission" in mat_name_lower)

				var tex: Texture2D = null
				var col := Color.WHITE
				var rough := 0.90
				var em_col := Color.BLACK
				var em_energy := 0.0
				var uv_scl := Vector2.ONE
				var alpha_cut := 0.0

				if orig_mat is BaseMaterial3D:
					var bm := orig_mat as BaseMaterial3D
					tex = bm.albedo_texture
					col = bm.albedo_color
					rough = clamp(bm.roughness, 0.86, 0.98)
					uv_scl = Vector2(bm.uv1_scale.x, bm.uv1_scale.y)
					if bm.emission_enabled and bm.emission_energy_multiplier > 0.01:
						em_col = bm.emission
						em_energy = bm.emission_energy_multiplier
					if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and col.a < 0.95:
						is_water = true
					elif bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
						alpha_cut = bm.alpha_scissor_threshold

				if is_water:
					var water_mat := StandardMaterial3D.new()
					water_mat.albedo_texture = tex
					water_mat.albedo_color = Color(0.357, 0.753, 0.745, 0.82) if tex == null else Color(col.r, col.g, col.b, 0.84)
					water_mat.roughness = 0.25
					water_mat.metallic = 0.0
					water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					water_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mi.set_surface_override_material(s_idx, water_mat)
					continue

				if is_glow and em_energy <= 0.01:
					em_col = Color("#E5AE3C")
					em_energy = 1.15

				var toon_mat := ShaderMaterial.new()
				toon_mat.shader = _toon_shader
				if tex != null:
					toon_mat.set_shader_parameter("albedo_tex", tex)
				toon_mat.set_shader_parameter("albedo_color", col)
				toon_mat.set_shader_parameter("roughness_val", rough)
				toon_mat.set_shader_parameter("specular_val", 0.10)
				toon_mat.set_shader_parameter("sat_adjust", sat)
				toon_mat.set_shader_parameter("val_adjust", val)
				toon_mat.set_shader_parameter("alpha_scissor", alpha_cut)
				toon_mat.set_shader_parameter("use_three_band", use_three_band)
				toon_mat.set_shader_parameter("shadow_min_brightness", shadow_min)
				toon_mat.set_shader_parameter("shadow_tint", Color("#6E6278"))
				toon_mat.set_shader_parameter("rim_power", rim_power)
				toon_mat.set_shader_parameter("rim_intensity", rim_intensity)
				toon_mat.set_shader_parameter("rim_color", Color("#FFF3DC"))
				toon_mat.set_shader_parameter("emission_color", em_col)
				toon_mat.set_shader_parameter("emission_energy", em_energy)
				toon_mat.set_shader_parameter("uv_scale", uv_scl)

				var has_4tile_atlas := is_char_preset and (node_atlas_meta or _detect_row3_4tile_face_uv(mesh, s_idx))
				toon_mat.set_shader_parameter("enable_face_atlas", has_4tile_atlas)
				toon_mat.set_shader_parameter("face_expr_index", 0)

				if add_outline and outline_width > 0.0005 and alpha_cut <= 0.01:
					var has_color_attr := false
					if use_vc_normals:
						var arrays := mesh.surface_get_arrays(s_idx)
						if arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] != null:
							has_color_attr = true

					var outline_mat := ShaderMaterial.new()
					outline_mat.shader = _outline_shader
					outline_mat.set_shader_parameter("outline_color", Color(0.1647, 0.1176, 0.1059, 1.0)) # #2A1E1B
					outline_mat.set_shader_parameter("outline_width", outline_width)
					outline_mat.set_shader_parameter("use_vertex_color_normals", use_vc_normals and has_color_attr)
					toon_mat.next_pass = outline_mat

				mi.set_surface_override_material(s_idx, toon_mat)

	for child in node.get_children():
		_stylize_recursive(child, outline_width, use_vc_normals, add_outline, sat, val, shadow_min, use_three_band, rim_power, rim_intensity, is_char_preset, root_atlas_meta)


## Enables or disables Row 3 4-tile facial expression UV atlas shifting on all ShaderMaterials under root.
static func enable_face_atlas(root: Node, enabled: bool) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var mat := mi.get_surface_override_material(i)
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter("enable_face_atlas", enabled)
	for child in root.get_children():
		enable_face_atlas(child, enabled)


## Sets the active facial expression tile index (0..3) across all ShaderMaterials under root.
static func set_face_expression(root: Node, expr_idx: int) -> void:
	if root == null:
		return
	var clamped_idx := clampi(expr_idx, 0, 3)
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var mat := mi.get_surface_override_material(i)
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter("face_expr_index", clamped_idx)
	for child in root.get_children():
		set_face_expression(child, clamped_idx)


## Pulses hit flash across all stylized materials on a character/enemy model.
static func set_hit_flash(root: Node, amount: float) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var mat := mi.get_surface_override_material(i)
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter("hit_flash", amount)
	for child in root.get_children():
		set_hit_flash(child, amount)


## Drives death dissolve erosion (0.0 = solid, 1.0 = completely dissolved) on both toon & outline passes.
static func set_dissolve(root: Node, amount: float, edge_color: Color = Color("#FF9E2C")) -> void:
	if root == null:
		return
	var clamped_amt := clampf(amount, 0.0, 1.0)
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var cur_mat: Material = mi.get_surface_override_material(i)
			while cur_mat != null:
				if cur_mat is ShaderMaterial:
					var sm := cur_mat as ShaderMaterial
					sm.set_shader_parameter("dissolve_amount", clamped_amt)
					sm.set_shader_parameter("dissolve_edge_color", edge_color)
				cur_mat = cur_mat.next_pass
	for child in root.get_children():
		set_dissolve(child, clamped_amt, edge_color)


## Highlights or restores 3D selection outline across all MeshInstance3D surfaces under root.
static func set_target_highlight(root: Node, enabled: bool, highlight_color: Color = Color("#FFE484"), width: float = 0.012) -> void:
	if root == null:
		return
	_ensure_shaders()
	const DEFAULT_OUTLINE_COLOR := Color(0.1647, 0.1176, 0.1059, 1.0) # #2A1E1B
	const DEFAULT_OUTLINE_WIDTH := 0.0032

	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		var surf_count := mi.get_surface_override_material_count()
		if surf_count == 0 and mi.mesh != null:
			surf_count = mi.mesh.get_surface_count()
		for s_idx in range(surf_count):
			var mat: Material = mi.get_surface_override_material(s_idx)
			if mat == null:
				if not enabled:
					continue
				var active_mat: Material = mi.get_active_material(s_idx)
				if active_mat == null:
					continue
				mat = active_mat.duplicate()
				mat.set_meta(&"_temp_highlight_override", true)
				mi.set_surface_override_material(s_idx, mat)

			if enabled:
				var outline_mat: ShaderMaterial = null
				var prev_pass: Material = null
				var cur_pass: Material = mat.next_pass
				while cur_pass != null:
					if cur_pass is ShaderMaterial and (cur_pass as ShaderMaterial).shader == _outline_shader:
						outline_mat = cur_pass as ShaderMaterial
						break
					prev_pass = cur_pass
					cur_pass = cur_pass.next_pass

				if outline_mat == null:
					outline_mat = ShaderMaterial.new()
					outline_mat.shader = _outline_shader
					outline_mat.set_shader_parameter("use_vertex_color_normals", false)
					outline_mat.set_shader_parameter("depth_bias", 0.014)
					outline_mat.set_meta(&"_temp_highlight_next_pass", true)
					if prev_pass != null:
						prev_pass.next_pass = outline_mat
					else:
						mat.next_pass = outline_mat

				outline_mat.set_shader_parameter("outline_color", highlight_color)
				outline_mat.set_shader_parameter("outline_width", width)
				if mat is ShaderMaterial and (mat as ShaderMaterial).shader == _toon_shader:
					var tm := mat as ShaderMaterial
					if not tm.has_meta(&"_orig_rim_intensity"):
						tm.set_meta(&"_orig_rim_intensity", tm.get_shader_parameter("rim_intensity"))
					if not tm.has_meta(&"_orig_rim_color"):
						tm.set_meta(&"_orig_rim_color", tm.get_shader_parameter("rim_color"))
					tm.set_shader_parameter("rim_intensity", 0.58)
					tm.set_shader_parameter("rim_color", highlight_color)
			else:
				if mat is ShaderMaterial and (mat as ShaderMaterial).shader == _toon_shader:
					var tm := mat as ShaderMaterial
					if tm.has_meta(&"_orig_rim_intensity"):
						tm.set_shader_parameter("rim_intensity", tm.get_meta(&"_orig_rim_intensity"))
						tm.remove_meta(&"_orig_rim_intensity")
					if tm.has_meta(&"_orig_rim_color"):
						tm.set_shader_parameter("rim_color", tm.get_meta(&"_orig_rim_color"))
						tm.remove_meta(&"_orig_rim_color")
				if mat.has_meta(&"_temp_highlight_override"):
					mi.set_surface_override_material(s_idx, null)
					continue
				var prev_pass: Material = null
				var cur_pass: Material = mat.next_pass
				while cur_pass != null:
					var next_after := cur_pass.next_pass
					if cur_pass.has_meta(&"_temp_highlight_next_pass"):
						if prev_pass != null:
							prev_pass.next_pass = next_after
						else:
							mat.next_pass = next_after
						cur_pass = next_after
						continue
					if cur_pass is ShaderMaterial and (cur_pass as ShaderMaterial).shader == _outline_shader:
						var sm := cur_pass as ShaderMaterial
						sm.set_shader_parameter("outline_color", DEFAULT_OUTLINE_COLOR)
						sm.set_shader_parameter("outline_width", DEFAULT_OUTLINE_WIDTH)
					prev_pass = cur_pass
					cur_pass = next_after

	for child in root.get_children():
		set_target_highlight(child, enabled, highlight_color, width)


## Finds the first AnimationPlayer anywhere under a loaded .glb node.
static func find_animation_player(root: Node) -> AnimationPlayer:
	if root == null:
		return null
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := find_animation_player(child)
		if found != null:
			return found
	return null


## Configures loop modes on standard clips (supports both lowercase aliases and KayKit clip names).
static func setup_character_animations(root: Node, is_humanoid: bool = true) -> AnimationPlayer:
	var ap := find_animation_player(root)
	if ap == null:
		return null

	# Only attach legacy Round 1 shared anim library if no idle clip exists at all
	if is_humanoid and resolve_anim_name(ap, "idle").is_empty() and ResourceLoader.exists(ANIM_LIB_PATH):
		_attach_shared_humanoid_library(ap)

	# Mount Round 6 hero-exclusive animations into "r6" AnimationLibrary with rewritten bone path prefix
	if is_humanoid and ResourceLoader.exists(R6_HERO_ANIMS_PATH):
		_attach_r6_hero_exclusive_library(ap)

	var loop_keywords := ["idle", "walk", "walking", "run", "running"]
	for anim_key in ap.get_animation_list():
		var anim := ap.get_animation(anim_key)
		if anim == null:
			continue
		if anim_key.begins_with("r6/"):
			anim.loop_mode = Animation.LOOP_NONE
			continue
		var short_name := anim_key.get_slice("/", anim_key.get_slice_count("/") - 1).to_lower()
		var should_loop := false
		for kw in loop_keywords:
			if short_name == kw or short_name.begins_with(kw + "_"):
				should_loop = true
				break
		if "pose" in short_name or "sit_" in short_name or "lie_" in short_name or "death" in short_name or "victory" in short_name:
			should_loop = false
		anim.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE
	return ap


static func _attach_r6_hero_exclusive_library(ap: AnimationPlayer) -> void:
	if _r6_hero_anim_cache.is_empty() and ResourceLoader.exists(R6_HERO_ANIMS_PATH):
		var packed := ResourceLoader.load(R6_HERO_ANIMS_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			var src_ap := find_animation_player(inst)
			if src_ap != null:
				for anim_key in src_ap.get_animation_list():
					var short_name := anim_key.get_slice("/", anim_key.get_slice_count("/") - 1)
					if (short_name in R6_HERO_ANIM_NAMES) or short_name.begins_with("aren_") or short_name.begins_with("baron_") or short_name.begins_with("lina_"):
						var src_anim := src_ap.get_animation(anim_key)
						if src_anim != null:
							_r6_hero_anim_cache[short_name] = src_anim.duplicate()
			inst.free()

	if _r6_hero_anim_cache.is_empty():
		return

	var target_prefix := _detect_bone_path_prefix(ap)
	var sk := _find_skeleton_for_prefix(ap, target_prefix)
	# Only mount onto compatible 41-bone Rig_Medium skeletons (which use lowercase "hips")
	if sk != null and sk.find_bone("hips") < 0:
		return

	var r6_lib := AnimationLibrary.new()
	for anim_name in _r6_hero_anim_cache.keys():
		var cached_anim := _r6_hero_anim_cache[anim_name] as Animation
		if cached_anim == null:
			continue
		var dup := cached_anim.duplicate() as Animation
		dup.loop_mode = Animation.LOOP_NONE
		for t_idx in range(dup.get_track_count() - 1, -1, -1):
			var orig_path := str(dup.track_get_path(t_idx))
			var colon_idx := orig_path.find(":")
			if colon_idx >= 0:
				var sub_path := orig_path.substr(colon_idx + 1)
				var ttype := dup.track_get_type(t_idx)
				if sk != null and (ttype == Animation.TYPE_POSITION_3D or ttype == Animation.TYPE_ROTATION_3D or ttype == Animation.TYPE_SCALE_3D):
					if sk.find_bone(sub_path) < 0:
						dup.remove_track(t_idx)
						continue
				dup.track_set_path(t_idx, NodePath(target_prefix + sub_path))
		r6_lib.add_animation(anim_name, dup)

	if ap.has_animation_library("r6"):
		ap.remove_animation_library("r6")
	ap.add_animation_library("r6", r6_lib)


static func _detect_bone_path_prefix(ap: AnimationPlayer) -> String:
	var inspect_order: Array[String] = []
	for cand in ["idle", "Idle", "Idle_A"]:
		if ap.has_animation(cand):
			inspect_order.append(cand)
	for anim_key in ap.get_animation_list():
		if not (anim_key in inspect_order) and not anim_key.begins_with("r6/"):
			inspect_order.append(anim_key)

	for anim_key in inspect_order:
		var anim := ap.get_animation(anim_key)
		if anim == null:
			continue
		for t_idx in range(anim.get_track_count()):
			var p_str := str(anim.track_get_path(t_idx))
			var colon_idx := p_str.find(":")
			if colon_idx > 0:
				var node_part := p_str.substr(0, colon_idx)
				if "Skeleton3D" in node_part:
					return node_part + ":"
		for t_idx in range(anim.get_track_count()):
			var p_str := str(anim.track_get_path(t_idx))
			var colon_idx := p_str.find(":")
			if colon_idx > 0:
				return p_str.substr(0, colon_idx) + ":"

	var ap_root := ap.get_node_or_null(ap.root_node)
	if ap_root != null:
		var sk := _find_first_skeleton(ap_root)
		if sk != null:
			return str(ap_root.get_path_to(sk)) + ":"
	return "Rig/Skeleton3D:"


static func _find_skeleton_for_prefix(ap: AnimationPlayer, prefix: String) -> Skeleton3D:
	var ap_root := ap.get_node_or_null(ap.root_node)
	if ap_root == null:
		return null
	var node_rel := prefix.trim_suffix(":")
	if not node_rel.is_empty():
		var n := ap_root.get_node_or_null(node_rel)
		if n is Skeleton3D:
			return n as Skeleton3D
	return _find_first_skeleton(ap_root)


static func _find_first_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch in node.get_children():
		var found := _find_first_skeleton(ch)
		if found != null:
			return found
	return null


static func _attach_shared_humanoid_library(ap: AnimationPlayer) -> void:
	if _shared_anim_lib == null and ResourceLoader.exists(ANIM_LIB_PATH):
		var lib_scene := ResourceLoader.load(ANIM_LIB_PATH) as PackedScene
		if lib_scene != null:
			var inst := lib_scene.instantiate()
			var lib_ap := find_animation_player(inst)
			if lib_ap != null:
				var new_lib := AnimationLibrary.new()
				for anim_name in lib_ap.get_animation_list():
					var short_name := anim_name.get_slice("/", anim_name.get_slice_count("/") - 1)
					new_lib.add_animation(short_name, lib_ap.get_animation(anim_name).duplicate())
				_shared_anim_lib = new_lib
			inst.free()
	if _shared_anim_lib != null and not ap.has_animation_library("shared"):
		ap.add_animation_library("shared", _shared_anim_lib)


## Resolves animation names cleanly across lowercase aliases, R6 library clips, and native KayKit / AI clip names.
static func resolve_anim_name(ap: AnimationPlayer, target: String) -> String:
	if ap == null or target.is_empty():
		return ""
	if ap.has_animation(target):
		return target
	if not ("/" in target) and ap.has_animation("r6/" + target):
		return "r6/" + target

	var target_tail := target.get_slice("/", target.get_slice_count("/") - 1)
	var candidates: Array[String] = []
	match target_tail.to_lower():
		"idle":
			candidates = ["idle", "Idle", "Idle_A", "Idle_B", "Idle_Combat", "Standing_Idle"]
		"walk":
			candidates = ["walk", "Walking_A", "Walking_B", "Walk", "Walking_C"]
		"run":
			candidates = ["run", "Running_A", "Running_B", "Run", "walk", "Walking_A"]
		"attack":
			candidates = ["attack", "1H_Melee_Attack_Chop", "1H_Melee_Attack_Slice_Diagonal", "2H_Melee_Attack_Chop", "Unarmed_Melee_Attack_Punch_A", "Attack"]
		"cast":
			candidates = ["cast", "Spellcast_Shoot", "Spellcast_Long", "Spellcast_Raise", "Spellcasting", "attack", "1H_Melee_Attack_Chop"]
		"hit":
			candidates = ["hit", "Hit_A", "Hit_B", "Damage", "TakeDamage"]
		"death":
			candidates = ["death", "Death_A", "Death_B", "Death_C_Skeletons", "Death"]
		_:
			candidates = [target_tail]

	var available := ap.get_animation_list()
	for cand in candidates:
		if ap.has_animation(cand):
			return cand
		if ap.has_animation("r6/" + cand):
			return "r6/" + cand
		var cand_low: String = cand.to_lower()
		# First pass: exact tail match across all libraries
		for full_name in available:
			var tail := full_name.get_slice("/", full_name.get_slice_count("/") - 1).to_lower()
			if tail == cand_low:
				return full_name
		# Second pass: suffix match excluding r6/ hero-exclusive clips so "attack" never picks "r6/aren_attack"
		for full_name in available:
			if full_name.begins_with("r6/"):
				continue
			var tail := full_name.get_slice("/", full_name.get_slice_count("/") - 1).to_lower()
			if tail.ends_with("_" + cand_low):
				return full_name
	return ""


static func play_anim(ap: AnimationPlayer, target: String, blend: float = 0.12, force_restart: bool = false) -> float:
	if ap == null:
		return 0.0
	var resolved := resolve_anim_name(ap, target)
	if resolved.is_empty():
		return 0.0
	if not force_restart and ap.current_animation == resolved and ap.is_playing():
		return ap.current_animation_length
	ap.play(resolved, blend)
	var anim := ap.get_animation(resolved)
	return anim.length if anim != null else 0.6


static func _get_contact_shadow_texture() -> ImageTexture:
	if _contact_shadow_tex != null:
		return _contact_shadow_tex
	const TEX_SIZE := 64
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var base_col := Color("#3E3248")
	var half := float(TEX_SIZE) * 0.5
	var norm_r := half - 1.0
	for py in range(TEX_SIZE):
		var dy := (float(py) + 0.5 - half) / norm_r
		for px in range(TEX_SIZE):
			var dx := (float(px) + 0.5 - half) / norm_r
			var r := sqrt(dx * dx + dy * dy)
			var alpha := 1.0 - smoothstep(0.18, 1.0, r)
			img.set_pixel(px, py, Color(base_col.r, base_col.g, base_col.b, clampf(alpha, 0.0, 1.0)))
	img.generate_mipmaps()
	_contact_shadow_tex = ImageTexture.create_from_image(img)
	return _contact_shadow_tex


## Attaches a soft grounded lavender-umbral contact shadow disc beneath actor_root.
static func attach_contact_shadow_disc(actor_root: Node3D, radius: float = 0.44, opacity: float = 0.36) -> MeshInstance3D:
	if actor_root == null:
		return null
	var existing := actor_root.get_node_or_null("ContactShadowDisc")
	if existing != null:
		actor_root.remove_child(existing)
		existing.queue_free()

	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.0, radius * 2.0)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.no_depth_test = false
	mat.albedo_color = Color(1.0, 1.0, 1.0, clampf(opacity, 0.0, 1.0))
	mat.albedo_texture = _get_contact_shadow_texture()

	var disc := MeshInstance3D.new()
	disc.name = "ContactShadowDisc"
	disc.mesh = plane
	disc.material_override = mat
	disc.position = Vector3(0.0, 0.022, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.layers = 3
	actor_root.add_child(disc)
	return disc
