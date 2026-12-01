extends Node3D
class_name R24LivingWorldManager

## Round 24 Living World Dynamics & Material Lookdev Orchestrator
## Manages:
##   1) Non-destructive shader upgrades across Windbell Town:
##      - Foliage wind sway (`r24_foliage_wind.gdshader`) for Route B & procedural flora
##      - Cloth flutter (`r24_cloth_wind.gdshader`) for pennants, wall banners & market stall rims
##      - Route B micro-surface detail (`r24_route_b_voxel_detail.gdshader`) with instant Before/After toggle
##   2) 4 NEW Scenic Village Clotheslines (`>= 3.2m` clear overhead, grounded timber posts)
##   3) Batched MultiMeshInstance3D Waterfall Mist & Splash System at `(22.0, 0.2, 14.8)`
##   4) Batched MultiMeshInstance3D Chimney Smoke from 4 chimneys (Tavern, House 04, Bakery, Harbor Mill)
##   5) 10 Articulated Plaza Pigeons around `+24m` Octagonal Fountain (grounded, pecking, walking, flutter hops)
##   6) 14 Articulated Distant Gliding Birds over West Canyon, Harbor & Giant Windmill (`Y in [26m, 48m]`)
##   7) Animated Fountain Water Jet, 8 Parabolic Arcs, Rim Droplets & Water-Surface Pulse Rings

const H := preload("res://scripts/round24_grand/r24_layout_helpers.gd")

const SHADER_FOLIAGE_WIND := "res://shaders/round24_grand/r24_foliage_wind.gdshader"
const SHADER_CLOTH_WIND := "res://shaders/round24_grand/r24_cloth_wind.gdshader"
const SHADER_VOXEL_DETAIL := "res://shaders/round24_grand/r24_route_b_voxel_detail.gdshader"

const HOLLOW_SPEC_R24_RES := "res://data/round24/hollow_geometry_spec_r24.json"
const HOLLOW_SPEC_R24_REL := "deliverables/round24/hollow_geometry_spec_r24.json"
const HOLLOW_SPEC_R23_RES := "res://data/round23/hollow_geometry_spec.json"

const WIND_DIR_XZ := Vector2(0.82, 0.57)

var _town_root: Node3D = null
var _effects_root: Node3D = null
var _spec: Dictionary = {}
var _sup: H.SupportRegistry = null
var _hollow_spec: Dictionary = {}

var _anim_time: float = 0.0
var _material_detail_enabled: bool = true

# Cached ShaderMaterials for uniform stepping & toggling
var _detail_materials: Array[ShaderMaterial] = []
var _time_materials: Array[ShaderMaterial] = []
var _mat_cache: Dictionary = {}

# Shader upgrade telemetry
var _upgraded_counts: Dictionary = {
	"foliage_props": 0,
	"foliage_world": 0,
	"cloth_pennants": 0,
	"cloth_banners": 0,
	"cloth_stalls": 0,
	"route_b_detail": 0,
}

# Batched MultiMesh effect instances & state tables
var _wf_mist_mmi: MultiMeshInstance3D = null
var _wf_mist_data: Array[Dictionary] = []
var _wf_splash_mmi: MultiMeshInstance3D = null
var _wf_splash_data: Array[Dictionary] = []
var _wf_plunge_pos: Vector3 = Vector3(22.0, -0.25, 14.8)

var _smoke_mmi: MultiMeshInstance3D = null
var _smoke_puffs: Array[Dictionary] = []
var _chimney_tops: Array[Vector3] = []

var _pigeon_body_mmi: MultiMeshInstance3D = null
var _pigeon_wing_l_mmi: MultiMeshInstance3D = null
var _pigeon_wing_r_mmi: MultiMeshInstance3D = null
var _pigeons: Array[Dictionary] = []

var _bird_body_mmi: MultiMeshInstance3D = null
var _bird_wing_l_mmi: MultiMeshInstance3D = null
var _bird_wing_r_mmi: MultiMeshInstance3D = null
var _gliding_birds: Array[Dictionary] = []

var _fountain_jet_mmi: MultiMeshInstance3D = null
var _fountain_ring_mmi: MultiMeshInstance3D = null
var _fountain_center: Vector3 = Vector3(0.0, 24.0, -4.0)
var _fountain_beads: Array[Dictionary] = []
var _fountain_rings: Array[Dictionary] = []

var _clothesline_positions: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("r24_living_world_manager")


func build(
	town_root: Node3D,
	spec: Dictionary,
	support_reg: H.SupportRegistry,
	hollow_spec: Dictionary = {}
) -> void:
	_clear_existing()
	_town_root = town_root
	_spec = spec
	_sup = support_reg
	_hollow_spec = hollow_spec if not hollow_spec.is_empty() else _load_best_hollow_spec()
	_anim_time = 0.0

	_effects_root = Node3D.new()
	_effects_root.name = "R24LivingWorldEffects"
	add_child(_effects_root)

	_upgrade_town_materials(_town_root)
	_build_clotheslines()
	_build_waterfall_effects()
	_build_chimney_smoke()
	_build_plaza_pigeons()
	_build_distant_birds()
	_build_fountain_water_jet()

	set_material_detail_enabled(_material_detail_enabled)
	update(0.0, Vector3.ZERO)


func update(dt: float, player_pos: Vector3 = Vector3.ZERO) -> void:
	var step_dt := clampf(dt, 0.0, 0.1)
	if step_dt > 0.0:
		_anim_time += step_dt
		for sm in _time_materials:
			if sm != null and is_instance_valid(sm):
				sm.set_shader_parameter("u_anim_time", _anim_time)

	_update_waterfall_effects(step_dt)
	_update_chimney_smoke(step_dt)
	_update_plaza_pigeons(step_dt, player_pos)
	_update_distant_birds(step_dt)
	_update_fountain_water_jet(step_dt)


func set_material_detail_enabled(enabled: bool) -> void:
	_material_detail_enabled = enabled
	var s := 1.0 if enabled else 0.0
	for sm in _detail_materials:
		if sm != null and is_instance_valid(sm):
			sm.set_shader_parameter("detail_strength", s)


func is_material_detail_enabled() -> bool:
	return _material_detail_enabled


func set_world_visible(vis: bool) -> void:
	visible = vis
	if _effects_root != null and is_instance_valid(_effects_root):
		_effects_root.visible = vis


func get_living_world_summary() -> Dictionary:
	return {
		"anim_time": snappedf(_anim_time, 0.01),
		"material_detail_enabled": _material_detail_enabled,
		"upgraded_counts": _upgraded_counts.duplicate(true),
		"chimney_count": _chimney_tops.size(),
		"chimneys_world": _chimney_tops.duplicate(),
		"clotheslines_count": _clothesline_positions.size(),
		"plaza_pigeons_count": _pigeons.size(),
		"distant_birds_count": _gliding_birds.size(),
		"waterfall_plunge_pos": _wf_plunge_pos,
		"fountain_center": _fountain_center,
		"added_draw_calls_est": 11,
	}


func _clear_existing() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_effects_root = null
	_detail_materials.clear()
	_time_materials.clear()
	_mat_cache.clear()
	for k in _upgraded_counts.keys():
		_upgraded_counts[k] = 0
	_wf_mist_mmi = null
	_wf_mist_data.clear()
	_wf_splash_mmi = null
	_wf_splash_data.clear()
	_smoke_mmi = null
	_smoke_puffs.clear()
	_chimney_tops.clear()
	_pigeon_body_mmi = null
	_pigeon_wing_l_mmi = null
	_pigeon_wing_r_mmi = null
	_pigeons.clear()
	_bird_body_mmi = null
	_bird_wing_l_mmi = null
	_bird_wing_r_mmi = null
	_gliding_birds.clear()
	_fountain_jet_mmi = null
	_fountain_ring_mmi = null
	_fountain_beads.clear()
	_fountain_rings.clear()
	_clothesline_positions.clear()


func _load_best_hollow_spec() -> Dictionary:
	for p in [
		HOLLOW_SPEC_R24_RES,
		ProjectSettings.globalize_path("res://").path_join("..").path_join(HOLLOW_SPEC_R24_REL).simplify_path(),
		HOLLOW_SPEC_R23_RES,
	]:
		if FileAccess.file_exists(p):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
			if parsed is Dictionary:
				return parsed as Dictionary
	return {}


# ---------------------------------------------------------------------------
# 1. Non-Destructive Material & Shader Upgrades across Windbell Town
# ---------------------------------------------------------------------------
func _upgrade_town_materials(root: Node3D) -> void:
	if root == null or not is_instance_valid(root):
		return
	var foliage_sh := load(SHADER_FOLIAGE_WIND) as Shader
	var cloth_sh := load(SHADER_CLOTH_WIND) as Shader
	var detail_sh := load(SHADER_VOXEL_DETAIL) as Shader

	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur == self or cur == _effects_root:
			continue
		var cname := str(cur.name)
		if cname in ["R21PlayableActorsAndUI", "HorizonBackdrop360", "R24LivingWorldEffects", "R24LivingWorldManager"]:
			continue

		if cur is CPUParticles3D and cname == "R21WaterfallSpray":
			var cpu := cur as CPUParticles3D
			cpu.emitting = false
			cpu.visible = false
			continue

		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var mat := _get_mi_primary_material(mi)
			if mat is ShaderMaterial and (("Water" in cname) or ("Waterfall" in cname)):
				_register_time_mat(mat as ShaderMaterial)
			elif mi.mesh != null and mi.skin == null and mi.skeleton == NodePath(""):
				_classify_and_upgrade_geometry(mi, mi.mesh, cname, _collect_ancestor_names(mi, root), foliage_sh, cloth_sh, detail_sh)
		elif cur is MultiMeshInstance3D:
			var mmi := cur as MultiMeshInstance3D
			if mmi.multimesh != null and mmi.multimesh.mesh != null:
				_classify_and_upgrade_geometry(mmi, mmi.multimesh.mesh, cname, _collect_ancestor_names(mmi, root), foliage_sh, cloth_sh, detail_sh)

		for ch in cur.get_children():
			stack.append(ch)


func _collect_ancestor_names(node: Node, stop_at: Node) -> String:
	var parts: PackedStringArray = []
	var walk: Node = node.get_parent()
	while walk != null and walk != stop_at:
		parts.append(str(walk.name))
		walk = walk.get_parent()
	return "|".join(parts)


func _get_mi_primary_material(mi: MeshInstance3D) -> Material:
	if mi.material_override != null:
		return mi.material_override
	if mi.mesh != null and mi.mesh.get_surface_count() > 0:
		var ov := mi.get_surface_override_material(0)
		return ov if ov != null else mi.mesh.surface_get_material(0)
	return null


func _is_excluded_geom(cname: String, ancestors: String, mat: Material) -> bool:
	var combined := cname + "|" + ancestors
	for skip_tok in ["Flame", "Halo", "Core", "Glow", "Ember", "Spark", "Glass", "WindowPane", "Water", "Waterfall", "Mist", "ContactShadow", "NPC_", "Hero", "Companion", "FountainWater", "Horizon"]:
		if skip_tok in combined:
			return true
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return true
		if bm.emission_enabled and bm.emission_energy_multiplier > 0.5:
			return true
	return false


func _classify_and_upgrade_geometry(
	geom: GeometryInstance3D,
	mesh: Mesh,
	cname: String,
	ancestors: String,
	foliage_sh: Shader,
	cloth_sh: Shader,
	detail_sh: Shader
) -> void:
	var surf_cnt := mesh.get_surface_count()
	if surf_cnt <= 0:
		return
	var mesh_name := str(mesh.resource_name)
	var aabb := mesh.get_aabb()
	var combined := cname + "|" + ancestors + "|" + mesh_name

	for si in range(surf_cnt):
		var src_mat := _get_surface_mat(geom, mesh, si)
		if src_mat == null or _is_excluded_geom(cname, ancestors, src_mat):
			continue
		if src_mat is ShaderMaterial:
			var sm_ex := src_mat as ShaderMaterial
			if sm_ex.shader == foliage_sh or sm_ex.shader == cloth_sh or sm_ex.shader == detail_sh:
				continue

		# 1. Cloth targets (Plaza pennants, RetainingWall banners, Market stall awnings)
		if cloth_sh != null:
			if "Pennant_Plaza" in combined or "FestiveRope_Alley" in combined or "PlazaFestivePennants" in ancestors:
				var cm := _make_cloth_mat(cloth_sh, src_mat, mesh, si, 1, 0.055, 3.1, 0.0)
				_assign_surface_mat(geom, mesh, si, cm)
				_upgraded_counts["cloth_pennants"] += 1
				continue
			if cname == "R22RetainingWallFacadesMesh":
				var bm := _make_cloth_mat(cloth_sh, src_mat, mesh, si, 2, 0.068, 2.7, 0.0)
				_assign_surface_mat(geom, mesh, si, bm)
				_upgraded_counts["cloth_banners"] += 1
				continue
			if (("Stall_" in combined) and not ("_Counter" in cname)) or ("AwningStall_" in cname):
				var floor_y := 0.25 if ("AwningStall_harbor" in cname) else (24.0 if ("AwningStall_" in cname) else 0.0)
				var sm_st := _make_cloth_mat(cloth_sh, src_mat, mesh, si, 3, 0.032, 2.8, floor_y)
				_assign_surface_mat(geom, mesh, si, sm_st)
				_upgraded_counts["cloth_stalls"] += 1
				continue

		# 2. Procedural & Route B Foliage Wind Sway
		if foliage_sh != null:
			if cname in ["R21UpperGrassAndWheatMesh", "R21MidCliffMossShrubsMesh"]:
				var fw := _make_foliage_mat(foliage_sh, src_mat, mesh, si, 0.0, 1.0, 0.02, 1.6, true, 0.16)
				_assign_surface_mat(geom, mesh, si, fw)
				_upgraded_counts["foliage_world"] += 1
				continue
			var f_cfg := _match_route_b_foliage_cfg(combined, aabb)
			if not f_cfg.is_empty():
				var fm := _make_foliage_mat(
					foliage_sh,
					src_mat,
					mesh,
					si,
					float(f_cfg["base_y"]),
					float(f_cfg["href"]),
					float(f_cfg["amp"]),
					float(f_cfg["freq"]),
					false,
					float(f_cfg["tint"])
				)
				_assign_surface_mat(geom, mesh, si, fm)
				_upgraded_counts["foliage_props"] += 1
				continue

		# 3. Task 4: Route B Textured Voxel Building & Prop Micro-Detail
		if detail_sh != null and src_mat is StandardMaterial3D:
			var std := src_mat as StandardMaterial3D
			if std.albedo_texture != null:
				var dm := _make_detail_mat(detail_sh, std, mesh, si)
				_assign_surface_mat(geom, mesh, si, dm)
				_upgraded_counts["route_b_detail"] += 1


func _match_route_b_foliage_cfg(combined: String, aabb: AABB) -> Dictionary:
	var sz := aabb.size
	if ("oak_tree_vox" in combined) or ("R21Oak_" in combined) or (absf(sz.x - 2.68) < 0.15 and absf(sz.y - 4.20) < 0.25):
		return {"key": "oak", "base_y": 1.15, "href": 3.00, "amp": 0.088, "freq": 1.45, "tint": 0.14}
	if ("pine_tree_vox" in combined) or ("Pine" in combined) or (absf(sz.x - 2.40) < 0.15 and absf(sz.y - 4.40) < 0.25):
		return {"key": "pine", "base_y": 0.38, "href": 3.80, "amp": 0.075, "freq": 1.50, "tint": 0.12}
	if ("wheat_field_vox" in combined) or ("Wheat" in combined) or (absf(sz.x - 2.40) < 0.15 and absf(sz.y - 0.72) < 0.15):
		return {"key": "wheat", "base_y": 0.04, "href": 0.68, "amp": 0.095, "freq": 2.05, "tint": 0.20}
	if ("grass_patch_vox" in combined) or ("GrassPatch" in combined) or (absf(sz.x - 0.52) < 0.12 and absf(sz.y - 0.40) < 0.12):
		return {"key": "grass", "base_y": 0.03, "href": 0.37, "amp": 0.075, "freq": 2.15, "tint": 0.16}
	if ("barrel_flowers_vox" in combined) or ("FlowerBarrel" in combined) or ("MidFlower" in combined) or (absf(sz.x - 1.32) < 0.12 and absf(sz.y - 0.88) < 0.12 and absf(sz.z - 0.72) < 0.12):
		return {"key": "barrel_flower", "base_y": 0.52, "href": 0.36, "amp": 0.036, "freq": 1.95, "tint": 0.10}
	if ("flowerbed" in combined.to_lower()) or (absf(sz.x - 2.08) < 0.15 and absf(sz.y - 1.00) < 0.15 and absf(sz.z - 1.76) < 0.15):
		return {"key": "stone_flowerbed", "base_y": 0.56, "href": 0.44, "amp": 0.034, "freq": 1.90, "tint": 0.10}
	return {}


func _get_surface_mat(geom: GeometryInstance3D, mesh: Mesh, si: int) -> Material:
	if geom.material_override != null:
		return geom.material_override
	if geom is MeshInstance3D:
		var ov := (geom as MeshInstance3D).get_surface_override_material(si)
		if ov != null:
			return ov
	return mesh.surface_get_material(si)


func _assign_surface_mat(geom: GeometryInstance3D, mesh: Mesh, si: int, mat: Material) -> void:
	if geom.material_override != null and si == 0 and mesh.get_surface_count() == 1:
		geom.material_override = mat
	elif geom is MeshInstance3D:
		(geom as MeshInstance3D).set_surface_override_material(si, mat)
	elif geom is MultiMeshInstance3D:
		mesh.surface_set_material(si, mat)


func _mesh_has_vertex_colors(mesh: Mesh, si: int) -> bool:
	var arrays := mesh.surface_get_arrays(si)
	return arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] != null


func _copy_std_params(sm: ShaderMaterial, src: Material, mesh: Mesh, si: int) -> void:
	var has_vc := _mesh_has_vertex_colors(mesh, si)
	if src is StandardMaterial3D:
		var std := src as StandardMaterial3D
		if std.albedo_texture != null:
			sm.set_shader_parameter("has_albedo_tex", true)
			sm.set_shader_parameter("albedo_texture", std.albedo_texture)
		else:
			sm.set_shader_parameter("has_albedo_tex", false)
		sm.set_shader_parameter("albedo_color", std.albedo_color)
		sm.set_shader_parameter("use_vertex_color", std.vertex_color_use_as_albedo and has_vc)
	else:
		sm.set_shader_parameter("has_albedo_tex", false)
		sm.set_shader_parameter("albedo_color", Color.WHITE)
		sm.set_shader_parameter("use_vertex_color", has_vc)


func _make_foliage_mat(
	sh: Shader,
	src: Material,
	mesh: Mesh,
	si: int,
	base_y: float,
	href: float,
	amp: float,
	freq: float,
	world_space: bool,
	gust_tint: float
) -> ShaderMaterial:
	var has_vc := _mesh_has_vertex_colors(mesh, si)
	var ckey := "fol|%d|%s|%.2f|%.2f|%.3f|%s" % [src.get_rid().get_id(), str(has_vc), base_y, href, amp, str(world_space)]
	if _mat_cache.has(ckey):
		return _mat_cache[ckey] as ShaderMaterial
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_copy_std_params(sm, src, mesh, si)
	sm.set_shader_parameter("sway_base_y", base_y)
	sm.set_shader_parameter("sway_height_ref", href)
	sm.set_shader_parameter("sway_amp_xz", amp)
	sm.set_shader_parameter("sway_amp_y", amp * 0.20)
	sm.set_shader_parameter("sway_freq", freq)
	sm.set_shader_parameter("world_space_foliage", world_space)
	sm.set_shader_parameter("gust_wave_tint", gust_tint)
	sm.set_shader_parameter("u_anim_time", -1.0)
	_mat_cache[ckey] = sm
	_register_time_mat(sm)
	return sm


func _make_cloth_mat(
	sh: Shader,
	src: Material,
	mesh: Mesh,
	si: int,
	mode: int,
	amp: float,
	freq: float,
	stall_floor_y: float
) -> ShaderMaterial:
	var has_vc := _mesh_has_vertex_colors(mesh, si)
	var ckey := "cl|%d|%s|%d|%.3f|%.2f" % [src.get_rid().get_id(), str(has_vc), mode, amp, stall_floor_y]
	if _mat_cache.has(ckey):
		return _mat_cache[ckey] as ShaderMaterial
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_copy_std_params(sm, src, mesh, si)
	sm.set_shader_parameter("cloth_mode", mode)
	sm.set_shader_parameter("flutter_amp", amp)
	sm.set_shader_parameter("flutter_freq", freq)
	sm.set_shader_parameter("stall_min_y", 2.05)
	sm.set_shader_parameter("stall_floor_y", stall_floor_y)
	sm.set_shader_parameter("anchor_top_y", -999.0)
	sm.set_shader_parameter("u_anim_time", -1.0)
	_mat_cache[ckey] = sm
	_register_time_mat(sm)
	return sm


func _make_detail_mat(sh: Shader, std: StandardMaterial3D, mesh: Mesh, si: int) -> ShaderMaterial:
	var has_vc := _mesh_has_vertex_colors(mesh, si)
	var ckey := "dt|%d|%s" % [std.get_rid().get_id(), str(has_vc)]
	if _mat_cache.has(ckey):
		return _mat_cache[ckey] as ShaderMaterial
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_copy_std_params(sm, std, mesh, si)
	sm.set_shader_parameter("detail_strength", 1.0 if _material_detail_enabled else 0.0)
	sm.set_shader_parameter("base_roughness", std.roughness)
	sm.set_shader_parameter("base_metallic", std.metallic)
	sm.set_shader_parameter("base_specular", std.metallic_specular)
	_mat_cache[ckey] = sm
	_detail_materials.append(sm)
	return sm


func _register_time_mat(sm: ShaderMaterial) -> void:
	if sm != null and not _time_materials.has(sm):
		_time_materials.append(sm)


# ---------------------------------------------------------------------------
# 2. 4 NEW Village Clotheslines (>= 3.2m clear overhead, grounded timber posts)
# ---------------------------------------------------------------------------
func _build_clotheslines() -> void:
	var line_specs: Array[Dictionary] = [
		{"id": "EastAlley_24m",      "p0": Vector3(18.6, 24.0, -5.6),  "p1": Vector3(22.6, 24.0, -5.0),  "clear_h": 4.10},
		{"id": "SouthPlazaRim_24m",  "p0": Vector3(4.2, 24.0, 11.4),   "p1": Vector3(9.2, 24.0, 11.4),   "clear_h": 4.05},
		{"id": "EastWing_12m",       "p0": Vector3(37.5, 12.5, 13.6),  "p1": Vector3(41.8, 12.5, 15.2),  "clear_h": 4.10},
		{"id": "ChapelTerrace_34m",  "p0": Vector3(34.5, 34.0, -37.0), "p1": Vector3(39.8, 34.0, -35.8), "clear_h": 4.15},
	]
	var garment_pal: Array[Color] = [
		Color("#F2EAE0"), Color("#D85240"), Color("#4B86BD"), Color("#EAB948"),
		Color("#5E9E68"), Color("#E68A8E"), Color("#EFE4CE"), Color("#3C74A2"),
	]

	var st_poles := H.begin_st()
	var st_cloth := H.begin_st()

	for li in range(line_specs.size()):
		var ls := line_specs[li]
		var b0 := _ground_on_sup(ls["p0"] as Vector3)
		var b1 := _ground_on_sup(ls["p1"] as Vector3)
		var clear_h := float(ls["clear_h"])
		var r0 := b0 + Vector3(0.0, clear_h, 0.0)
		var r1 := b1 + Vector3(0.0, clear_h, 0.0)
		_clothesline_positions.append({"id": str(ls["id"]), "r0": r0, "r1": r1, "clearance_m": clear_h})

		# Grounded timber posts & stone base collars
		for bp in [b0, b1]:
			H._add_box(st_poles, Vector3(0.32, 0.20, 0.32), bp + Vector3(0.0, 0.08, 0.0), 0.0, Color("#9C8F7C"))
			H._add_box(st_poles, Vector3(0.14, clear_h + 0.18, 0.14), bp + Vector3(0.0, (clear_h + 0.14) * 0.5, 0.0), 0.0, Color("#5A3B22"))
			H._add_box(st_poles, Vector3(0.20, 0.08, 0.20), bp + Vector3(0.0, clear_h + 0.16, 0.0), 0.0, Color("#D8A642"))

		# Catenary rope (sag <= 0.16m so lowest garment hem stays >= 3.35m clear overhead!)
		var sag_max := 0.16
		var cord_segs := 8
		for ci in range(cord_segs):
			var t0 := float(ci) / float(cord_segs)
			var t1 := float(ci + 1) / float(cord_segs)
			var q0 := r0.lerp(r1, t0) - Vector3(0.0, sin(t0 * PI) * sag_max, 0.0)
			var q1 := r0.lerp(r1, t1) - Vector3(0.0, sin(t1 * PI) * sag_max, 0.0)
			var d := q1 - q0
			var yaw_c := rad_to_deg(atan2(-d.z, d.x))
			var pitch_c := rad_to_deg(atan2(d.y, maxf(0.01, Vector2(d.x, d.z).length())))
			var basis_c := Basis(Vector3.UP, deg_to_rad(yaw_c)) * Basis(Vector3.FORWARD, deg_to_rad(-pitch_c))
			H._add_box_basis(st_poles, Vector3(d.length() + 0.02, 0.035, 0.035), (q0 + q1) * 0.5, basis_c, Color("#563D28"))

		# 4 Fluttering linen garments per line (shirts with sleeves, aprons, towels)
		var span_xz := r1 - r0
		var line_yaw := rad_to_deg(atan2(-span_xz.z, span_xz.x))
		var line_basis := Basis(Vector3.UP, deg_to_rad(line_yaw))
		for gi in range(4):
			var gt := lerpf(0.18, 0.82, float(gi) / 3.0)
			var gp := r0.lerp(r1, gt) - Vector3(0.0, sin(gt * PI) * sag_max, 0.0)
			# Wooden clothespins on rope
			for pin_x in [-0.12, 0.12]:
				H._add_box_basis(st_poles, Vector3(0.04, 0.09, 0.06), gp + line_basis * Vector3(pin_x, 0.02, 0.0), line_basis, Color("#8C5D36"))

			var gcol := garment_pal[(li * 3 + gi) % garment_pal.size()]
			var kind := (li + gi) % 3
			if kind == 0:
				# Linen shirt with sleeves
				_add_cloth_box(st_cloth, gp, line_basis, Vector3(0.0, -0.26, 0.0), Vector3(0.46, 0.52, 0.05), 0.0, 1.0, gcol)
				_add_cloth_box(st_cloth, gp, line_basis, Vector3(-0.30, -0.10, 0.0), Vector3(0.16, 0.20, 0.05), 0.0, 0.45, gcol)
				_add_cloth_box(st_cloth, gp, line_basis, Vector3(0.30, -0.10, 0.0), Vector3(0.16, 0.20, 0.05), 0.0, 0.45, gcol)
			elif kind == 1:
				# Apron / skirt with cream pocket stripe
				_add_cloth_box(st_cloth, gp, line_basis, Vector3(0.0, -0.30, 0.0), Vector3(0.42, 0.60, 0.05), 0.0, 1.0, gcol)
				_add_cloth_box(st_cloth, gp, line_basis, Vector3(0.0, -0.44, 0.03), Vector3(0.24, 0.16, 0.02), 0.55, 0.85, Color("#F4ECE0"))
			else:
				# Bath towel / scarf
				_add_cloth_box(st_cloth, gp, line_basis, Vector3(0.0, -0.28, 0.0), Vector3(0.34, 0.56, 0.045), 0.0, 1.0, gcol)

	H.commit_st(st_poles, "R24ClotheslinePolesAndRopes", _effects_root, H.VoxelTownBuilderScript.get_shared_procedural_vc_material(), GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var cloth_sh := load(SHADER_CLOTH_WIND) as Shader
	var cloth_mat: Material = null
	if cloth_sh != null:
		var csm := ShaderMaterial.new()
		csm.shader = cloth_sh
		csm.set_shader_parameter("has_albedo_tex", false)
		csm.set_shader_parameter("albedo_color", Color.WHITE)
		csm.set_shader_parameter("use_vertex_color", true)
		csm.set_shader_parameter("cloth_mode", 0)
		csm.set_shader_parameter("anchor_top_y", -999.0)
		csm.set_shader_parameter("flutter_amp", 0.085)
		csm.set_shader_parameter("flutter_freq", 3.4)
		csm.set_shader_parameter("u_anim_time", -1.0)
		_register_time_mat(csm)
		cloth_mat = csm
	else:
		cloth_mat = H.VoxelTownBuilderScript.get_shared_procedural_vc_material()
	H.commit_st(st_cloth, "R24ClotheslineGarments", _effects_root, cloth_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_DYNAMIC)


func _add_cloth_box(
	st: SurfaceTool,
	rope_pt: Vector3,
	basis: Basis,
	local_center: Vector3,
	sz: Vector3,
	uv_y_top: float,
	uv_y_bot: float,
	col: Color
) -> void:
	const CORNERS := [
		Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5),
		Vector3(0.5,  0.5, -0.5),  Vector3(-0.5,  0.5, -0.5),
		Vector3(-0.5, -0.5,  0.5), Vector3(0.5, -0.5,  0.5),
		Vector3(0.5,  0.5,  0.5),  Vector3(-0.5,  0.5,  0.5),
	]
	const QUADS := [
		[5, 6, 2, 1, Vector3(1, 0, 0)],
		[0, 3, 7, 4, Vector3(-1, 0, 0)],
		[3, 2, 6, 7, Vector3(0, 1, 0)],
		[4, 5, 1, 0, Vector3(0, -1, 0)],
		[4, 7, 6, 5, Vector3(0, 0, 1)],
		[0, 1, 2, 3, Vector3(0, 0, -1)],
	]
	var lin_col := col.srgb_to_linear()
	var xf := Transform3D(basis, rope_pt + basis * local_center)
	for q_v in QUADS:
		var q := q_v as Array
		var nrm: Vector3 = (basis * (q[4] as Vector3)).normalized()
		var pts: Array[Vector3] = []
		var uvs: Array[Vector2] = []
		for ci_k in range(4):
			var c_local := (CORNERS[int(q[ci_k])] as Vector3)
			pts.append(xf * (c_local * sz))
			var vy := uv_y_top if c_local.y > 0.0 else uv_y_bot
			uvs.append(Vector2(c_local.x + 0.5, vy))
		st.set_color(lin_col)
		st.set_normal(nrm)
		st.set_uv(uvs[0]); st.add_vertex(pts[0])
		st.set_uv(uvs[1]); st.add_vertex(pts[1])
		st.set_uv(uvs[2]); st.add_vertex(pts[2])
		st.set_uv(uvs[0]); st.add_vertex(pts[0])
		st.set_uv(uvs[2]); st.add_vertex(pts[2])
		st.set_uv(uvs[3]); st.add_vertex(pts[3])


func _ground_on_sup(p: Vector3) -> Vector3:
	if _sup == null:
		return p
	var q := _sup.query_top_y(p.x, p.z, p.y + 0.5, false)
	if bool(q["hit"]):
		return Vector3(p.x, float(q["y"]), p.z)
	return p


# ---------------------------------------------------------------------------
# 3. Waterfall Mist & Splash System (2 batched MultiMeshInstance3D draw calls)
# ---------------------------------------------------------------------------
func _build_waterfall_effects() -> void:
	var wf: Dictionary = (_spec.get("landmarks", {}) as Dictionary).get("waterfall", {}) as Dictionary
	_wf_plunge_pos = Vector3(
		float(wf.get("x", 22.0)),
		float(wf.get("plunge_y", -0.25)),
		float(wf.get("plunge_z", 14.8))
	)

	var mist_mat := StandardMaterial3D.new()
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.albedo_color = Color("#FAFEFF")
	mist_mat.vertex_color_use_as_albedo = true
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.no_depth_test = false

	var mist_sphere := SphereMesh.new()
	mist_sphere.radius = 0.5
	mist_sphere.height = 1.0
	mist_sphere.radial_segments = 8
	mist_sphere.rings = 4
	_wf_mist_mmi = _create_batched_mmi("R24WaterfallMistPuffs", mist_sphere, mist_mat, 28)
	for i in range(28):
		var ang := float(i) / 28.0 * TAU * 2.3
		var rad := 0.35 + fmod(float(i) * 0.31, 0.85)
		_wf_mist_data.append({
			"phase": float(i) / 28.0,
			"ang": ang,
			"rad": rad,
			"drift": Vector2(cos(ang) * 0.28, sin(ang) * 0.32 + 0.25),
			"spin": (float(i % 5) - 2.0) * 0.30,
			"base_r": lerpf(0.38, 0.62, fmod(float(i) * 0.37, 1.0)),
		})

	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color("#F5FEFF")
	drop_mat.vertex_color_use_as_albedo = true
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.roughness = 0.45
	drop_mat.emission_enabled = true
	drop_mat.emission = Color("#E8FBFF")
	drop_mat.emission_energy_multiplier = 0.35

	var drop_box := BoxMesh.new()
	drop_box.size = Vector3(0.18, 0.22, 0.18)
	_wf_splash_mmi = _create_batched_mmi("R24WaterfallSplashDroplets", drop_box, drop_mat, 36)
	for j in range(36):
		var sang := (float(j) / 36.0) * TAU + float(j % 3) * 0.25
		_wf_splash_data.append({
			"phase": float(j) / 36.0,
			"dir": Vector2(cos(sang) * 0.85 - 0.18, sin(sang) * 0.65 + 0.35),
			"speed": 1.15 + fmod(float(j) * 0.23, 1.15),
			"vy": 3.4 + fmod(float(j) * 0.41, 2.2),
			"start_x": (fmod(float(j) * 0.37, 1.0) - 0.5) * 2.3 - 0.45,
		})


func _update_waterfall_effects(_dt: float) -> void:
	if _wf_mist_mmi != null and _wf_mist_mmi.multimesh != null:
		var mm := _wf_mist_mmi.multimesh
		# Shift plunge mist origin west & forward into open plunge pool so mist clears East cliff wall >= 1.2m
		var mist_origin := _wf_plunge_pos + Vector3(-0.75, 0.0, 0.95)
		for i in range(_wf_mist_data.size()):
			var d := _wf_mist_data[i]
			var u := fmod(_anim_time * 0.42 + float(d["phase"]), 1.0)
			var ang := float(d["ang"]) + _anim_time * 0.20
			var rad := float(d["rad"]) + u * 0.42
			var drift := d["drift"] as Vector2
			var raw_x := mist_origin.x + cos(ang) * rad + drift.x * u
			var clamped_x := clampf(raw_x, _wf_plunge_pos.x - 2.35, _wf_plunge_pos.x + 1.05)
			var pos := Vector3(
				clamped_x,
				mist_origin.y + 0.22 + u * 2.55,
				mist_origin.z + sin(ang) * (rad * 0.72) + drift.y * u
			)
			var base_r := float(d.get("base_r", 0.48))
			var sphere_r := clampf(lerpf(base_r, minf(0.85, base_r * 1.45), sin(u * PI * 0.78)), 0.38, 0.85)
			var dia := sphere_r * 2.0
			var b := Basis(Vector3.UP, _anim_time * float(d["spin"]) + float(i)).scaled(Vector3(dia * 1.10, dia * 0.86, dia * 1.06))
			mm.set_instance_transform(i, Transform3D(b, pos))
			var alpha := sin(u * PI) * 0.34
			var col := Color(0.98, 0.99, 1.0, alpha).lerp(Color(1.0, 0.96, 0.88, alpha), u * 0.35)
			mm.set_instance_color(i, col)

	if _wf_splash_mmi != null and _wf_splash_mmi.multimesh != null:
		var smm := _wf_splash_mmi.multimesh
		for j in range(_wf_splash_data.size()):
			var d := _wf_splash_data[j]
			var u := fmod(_anim_time * 1.18 + float(d["phase"]), 1.0)
			var dir2 := d["dir"] as Vector2
			var spd := float(d["speed"])
			var vy := float(d["vy"])
			var t_sec := u * 0.92
			var py := vy * t_sec - 4.9 * t_sec * t_sec
			if py < 0.0:
				# Crisp bounce off plunge water surface
				py = absf(py) * 0.45
			var pos := _wf_plunge_pos + Vector3(
				float(d["start_x"]) + dir2.x * spd * t_sec,
				0.22 + py,
				dir2.y * spd * t_sec + 0.3
			)
			var sc := lerpf(1.05, 0.45, u)
			var b := Basis(Vector3.UP, float(j) * 0.7).scaled(Vector3.ONE * sc)
			smm.set_instance_transform(j, Transform3D(b, pos))
			smm.set_instance_color(j, Color(0.96, 0.99, 1.0, sin(u * PI) * 0.88))


# ---------------------------------------------------------------------------
# 4. Chimney Smoke (1 batched MultiMeshInstance3D across 4 chimneys)
# ---------------------------------------------------------------------------
func _build_chimney_smoke() -> void:
	_chimney_tops = _resolve_chimney_positions()

	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color("#F5EFE6")
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.roughness = 0.95
	smoke_mat.emission_enabled = true
	smoke_mat.emission = Color("#FCECD6")
	smoke_mat.emission_energy_multiplier = 0.14

	var puff_mesh := BoxMesh.new()
	puff_mesh.size = Vector3.ONE
	var puffs_per := 12
	var total := _chimney_tops.size() * puffs_per
	_smoke_mmi = _create_batched_mmi("R24ChimneySmokePuffs", puff_mesh, smoke_mat, total)
	for ci in range(_chimney_tops.size()):
		for pi in range(puffs_per):
			_smoke_puffs.append({
				"chimney_idx": ci,
				"phase": float(pi) / float(puffs_per) + float(ci) * 0.19,
				"swirl": (float(pi % 4) - 1.5) * 0.42,
			})


func _resolve_chimney_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var bmap := _hollow_spec.get("buildings", {}) as Dictionary

	# 1. Grand Tavern chimney (auto-read from hollow_geometry_spec_r24.json with fallback near (-11.4, 33.8, -21.8))
	var tav_pos := Vector3(-11.4, 33.8, -21.8)
	var tav_entry: Dictionary = {}
	if bmap.has("b_grand_tavern_r24"):
		tav_entry = bmap["b_grand_tavern_r24"] as Dictionary
	elif bmap.has("b_house_02_r23"):
		tav_entry = bmap["b_house_02_r23"] as Dictionary
	if not tav_entry.is_empty():
		var wp_d := tav_entry.get("world_pose", {}) as Dictionary
		var wpos := Vector3(float(wp_d.get("x", -11.4)), float(wp_d.get("y", 24.0)), float(wp_d.get("z", -21.8)))
		var yaw_d := float(wp_d.get("yaw_deg", 48.0))
		if tav_entry.has("chimney_top_world") and tav_entry["chimney_top_world"] is Array:
			var ca := tav_entry["chimney_top_world"] as Array
			if ca.size() >= 3:
				tav_pos = Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
		elif tav_entry.has("chimney_top_local") and tav_entry["chimney_top_local"] is Array:
			var cl := tav_entry["chimney_top_local"] as Array
			if cl.size() >= 3:
				tav_pos = wpos + Basis(Vector3.UP, deg_to_rad(yaw_d)) * Vector3(float(cl[0]), float(cl[1]), float(cl[2]))
		else:
			var scene_tav := _find_roof_chimney_top_from_scene("plaza_house_02")
			if scene_tav != Vector3.ZERO:
				tav_pos = scene_tav
			else:
				var omax := tav_entry.get("aabb_max_local", [4.4, 9.8, 3.9]) as Array
				tav_pos = wpos + Vector3(0.0, float(omax[1]), 0.0)
	else:
		var scene_tav_fb := _find_roof_chimney_top_from_scene("plaza_house_02")
		if scene_tav_fb != Vector3.ZERO:
			tav_pos = scene_tav_fb
	out.append(tav_pos + Vector3(0.0, 0.18, 0.0))

	# 2. House 04 chimney ((23.8, 31.8, -11.6) + local offset from b_house_04_r23/roof.glb)
	var h4_pos := Vector3(23.8, 24.0, -11.6)
	var h4_yaw := -82.0
	if bmap.has("b_house_04_r23"):
		var h4_d := bmap["b_house_04_r23"] as Dictionary
		var wp4 := h4_d.get("world_pose", {}) as Dictionary
		h4_pos = Vector3(float(wp4.get("x", 23.8)), float(wp4.get("y", 24.0)), float(wp4.get("z", -11.6)))
		h4_yaw = float(wp4.get("yaw_deg", -82.0))
		if h4_d.has("chimney_top_local") and h4_d["chimney_top_local"] is Array:
			var cl4 := h4_d["chimney_top_local"] as Array
			out.append(h4_pos + Basis(Vector3.UP, deg_to_rad(h4_yaw)) * Vector3(float(cl4[0]), float(cl4[1]), float(cl4[2])) + Vector3(0.0, 0.18, 0.0))
		else:
			out.append(h4_pos + Basis(Vector3.UP, deg_to_rad(h4_yaw)) * Vector3(1.46, 7.92, -1.27))
	else:
		out.append(h4_pos + Basis(Vector3.UP, deg_to_rad(h4_yaw)) * Vector3(1.46, 7.92, -1.27))

	# 3. Bakery plaza_house_01 chimney (auto-reads spec pose so relocation syncs seamlessly)
	var bld_list := _spec.get("buildings", []) as Array
	var h1_found := false
	var hm_found := false
	for bv in bld_list:
		var b := bv as Dictionary
		var bid := str(b.get("id", ""))
		if bid == "plaza_house_01":
			var p1 := Vector3(float(b.get("x", -13.0)), float(b.get("y", 24.0)), float(b.get("z", -25.0)))
			var y1 := float(b.get("yaw_deg", 18.0))
			out.append(p1 + Basis(Vector3.UP, deg_to_rad(y1)) * Vector3(1.51, 6.32, -1.75))
			h1_found = true
		elif bid == "harbor_mill":
			var pm := Vector3(float(b.get("x", -38.5)), float(b.get("y", 0.25)), float(b.get("z", 19.5)))
			var ym := float(b.get("yaw_deg", 0.0))
			out.append(pm + Basis(Vector3.UP, deg_to_rad(ym)) * Vector3(0.42, 7.72, -2.24))
			hm_found = true
	if not h1_found:
		out.append(Vector3(-13.0, 24.0, -25.0) + Basis(Vector3.UP, deg_to_rad(18.0)) * Vector3(1.51, 6.32, -1.75))
	if not hm_found:
		out.append(Vector3(-38.08, 7.97, 17.26))
	return out


func _find_roof_chimney_top_from_scene(bid: String) -> Vector3:
	if _town_root == null or not is_instance_valid(_town_root):
		return Vector3.ZERO
	var stack: Array[Node] = [_town_root]
	var bld_root: Node3D = null
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and (bid in str(cur.name)):
			bld_root = cur as Node3D
			break
		for ch in cur.get_children():
			stack.append(ch)
	if bld_root == null:
		return Vector3.ZERO
	var best_y := -9999.0
	var sum_x := 0.0
	var sum_z := 0.0
	var cnt := 0
	var mstack: Array[Node] = [bld_root]
	while not mstack.is_empty():
		var n: Node = mstack.pop_back()
		if n is MeshInstance3D and ("roof" in str(n.name).to_lower()):
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_surface_count() > 0:
				for si in range(mi.mesh.get_surface_count()):
					var arr := mi.mesh.surface_get_arrays(si)
					if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
						var verts := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
						for v in verts:
							var wv := mi.global_transform * v if mi.is_inside_tree() else bld_root.transform * v
							if wv.y > best_y:
								best_y = wv.y
								sum_x = wv.x
								sum_z = wv.z
								cnt = 1
							elif absf(wv.y - best_y) <= 0.12:
								sum_x += wv.x
								sum_z += wv.z
								cnt += 1
		for ch in n.get_children():
			mstack.append(ch)
	if cnt > 0 and best_y > -9000.0:
		return Vector3(sum_x / float(cnt), best_y, sum_z / float(cnt))
	return Vector3.ZERO


func _update_chimney_smoke(_dt: float) -> void:
	if _smoke_mmi == null or _smoke_mmi.multimesh == null:
		return
	var mm := _smoke_mmi.multimesh
	for i in range(_smoke_puffs.size()):
		var p := _smoke_puffs[i]
		var base := _chimney_tops[int(p["chimney_idx"])]
		var u := fmod(_anim_time * 0.24 + float(p["phase"]), 1.0)
		var swirl := float(p["swirl"])
		var pos := base + Vector3(
			WIND_DIR_XZ.x * u * 3.8 + sin(u * 5.0 + swirl * 3.0) * 0.32 * u,
			u * 6.2,
			WIND_DIR_XZ.y * u * 3.8 + cos(u * 4.5 + swirl * 2.0) * 0.28 * u
		)
		var sc := lerpf(0.24, 0.92, pow(u, 0.72))
		var rot := Basis(Vector3.UP, _anim_time * 0.45 + float(i)).rotated(Vector3.RIGHT, _anim_time * 0.30 + swirl).scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(rot, pos))
		var alpha := sin(u * PI) * 0.62 * (1.0 - u * 0.35)
		var col := Color(0.98, 0.95, 0.90, alpha).lerp(Color(0.84, 0.84, 0.88, alpha), u * 0.7)
		mm.set_instance_color(i, col)


# ---------------------------------------------------------------------------
# 5. Plaza Pigeons (10 chunky voxel birds around +24m Fountain, 3 draw calls)
# ---------------------------------------------------------------------------
func _build_plaza_pigeons() -> void:
	var ft: Dictionary = (_spec.get("landmarks", {}) as Dictionary).get("fountain", {}) as Dictionary
	_fountain_center = Vector3(float(ft.get("x", 0.0)), float(ft.get("y", 24.0)), float(ft.get("z", -4.0)))

	var pigeon_meshes := _create_voxel_bird_meshes(0.04, false)
	var bird_mat := _create_bird_vc_mat()
	var spots: Array[Vector3] = [
		Vector3(-3.6, 24.0, -3.2), Vector3(-2.4, 24.0, -7.8), Vector3(3.4, 24.0, -6.5),
		Vector3(3.8, 24.0, -1.6), Vector3(-1.2, 24.0, 0.4), Vector3(1.8, 24.0, -8.4),
		Vector3(-6.2, 24.0, -5.2), Vector3(6.4, 24.0, -4.8), Vector3(-4.2, 24.0, 1.8),
		Vector3(4.8, 24.0, 1.2),
	]
	_pigeon_body_mmi = _create_batched_mmi("R24PigeonBodies", pigeon_meshes["body"] as Mesh, bird_mat, spots.size())
	_pigeon_wing_l_mmi = _create_batched_mmi("R24PigeonWingsL", pigeon_meshes["wing_l"] as Mesh, bird_mat, spots.size())
	_pigeon_wing_r_mmi = _create_batched_mmi("R24PigeonWingsR", pigeon_meshes["wing_r"] as Mesh, bird_mat, spots.size())

	for i in range(spots.size()):
		var home := _ground_on_sup(spots[i])
		var yaw := fmod(float(i) * 67.0, 360.0)
		_pigeons.append({
			"home": home,
			"pos": home,
			"target": home + Vector3(cos(float(i)), 0.0, sin(float(i))) * 1.4,
			"yaw": deg_to_rad(yaw),
			"state": "peck" if i % 2 == 0 else "walk",
			"timer": 0.6 + float(i) * 0.45,
			"phase": float(i) * 1.13,
			"hop_from": home,
			"hop_to": home,
			"hop_t": 0.0,
		})


func _update_plaza_pigeons(dt: float, player_pos: Vector3) -> void:
	if _pigeon_body_mmi == null or _pigeons.is_empty():
		return
	var mb := _pigeon_body_mmi.multimesh
	var ml := _pigeon_wing_l_mmi.multimesh
	var mr := _pigeon_wing_r_mmi.multimesh

	for i in range(_pigeons.size()):
		var pg := _pigeons[i]
		var pos := pg["pos"] as Vector3
		var home := pg["home"] as Vector3
		var st := str(pg["state"])
		var timer := float(pg["timer"]) - dt
		var phase := float(pg["phase"])
		var yaw := float(pg["yaw"])
		var pitch := 0.0
		var wing_flap := 0.0

		# Gently flutter hop aside if Aren walks very close
		if player_pos != Vector3.ZERO and st != "hop" and absf(player_pos.y - pos.y) < 1.8 and pos.distance_to(player_pos) < 1.85:
			var away := (pos - player_pos)
			away.y = 0.0
			if away.length_squared() < 0.01:
				away = Vector3(1.0, 0.0, 0.0)
			var dest := home + away.normalized() * 1.55
			dest = _ground_on_sup(dest)
			st = "hop"
			pg["hop_from"] = pos
			pg["hop_to"] = dest
			pg["hop_t"] = 0.0
			timer = 0.52

		if st == "hop":
			var ht := clampf(float(pg["hop_t"]) + dt / 0.52, 0.0, 1.0)
			pg["hop_t"] = ht
			var h0 := pg["hop_from"] as Vector3
			var h1 := pg["hop_to"] as Vector3
			pos = h0.lerp(h1, ht)
			pos.y += sin(ht * PI) * 0.58
			var dir := h1 - h0
			if Vector2(dir.x, dir.z).length_squared() > 0.001:
				yaw = lerp_angle(yaw, atan2(dir.x, dir.z), clampf(dt * 14.0, 0.0, 1.0))
			wing_flap = sin((_anim_time + phase) * 28.0) * 0.85
			pitch = -0.18 * cos(ht * PI)
			if ht >= 1.0:
				pos = _ground_on_sup(h1)
				st = "peck"
				timer = 1.8 + fmod(phase, 1.4)
		elif st == "walk":
			var tgt := pg["target"] as Vector3
			var diff := tgt - pos
			diff.y = 0.0
			if diff.length() < 0.15 or timer <= 0.0:
				st = "peck"
				timer = 1.6 + fmod(phase * 1.7, 2.0)
			else:
				var dir_n := diff.normalized()
				pos += dir_n * (0.68 * dt)
				pos = _ground_on_sup(pos)
				yaw = lerp_angle(yaw, atan2(dir_n.x, dir_n.z), clampf(dt * 8.0, 0.0, 1.0))
				pitch = sin((_anim_time + phase) * 11.0) * 0.12
		else:
			# Pecking & bobbing
			var peck_wave := maxf(0.0, sin((_anim_time + phase) * 6.5))
			pitch = pow(peck_wave, 3.0) * 0.56
			if timer <= 0.0:
				var seed_a := _anim_time * 1.7 + phase * 3.1
				if int(round(seed_a * 10.0)) % 5 == 0:
					var hop_off := Vector3(cos(seed_a), 0.0, sin(seed_a)) * 1.45
					var h_tgt := _ground_on_sup(home + hop_off)
					if h_tgt.distance_to(_fountain_center) > 3.1:
						st = "hop"
						pg["hop_from"] = pos
						pg["hop_to"] = h_tgt
						pg["hop_t"] = 0.0
						timer = 0.52
					else:
						st = "walk"
						pg["target"] = home + Vector3(-hop_off.x, 0.0, -hop_off.z) * 0.7
						timer = 2.0
				else:
					var w_tgt := _ground_on_sup(home + Vector3(cos(seed_a) * 1.5, 0.0, sin(seed_a) * 1.5))
					if w_tgt.distance_to(_fountain_center) < 3.0:
						w_tgt = home
					st = "walk"
					pg["target"] = w_tgt
					timer = 2.2

		pg["pos"] = pos
		pg["state"] = st
		pg["timer"] = timer
		pg["yaw"] = yaw

		var b_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		var xf_body := Transform3D(b_basis, pos)
		mb.set_instance_transform(i, xf_body)
		mb.set_instance_color(i, Color.WHITE)

		var wl_pos := xf_body * Vector3(-0.08, 0.13, 0.01)
		var wr_pos := xf_body * Vector3(0.08, 0.13, 0.01)
		ml.set_instance_transform(i, Transform3D(b_basis * Basis(Vector3.FORWARD, -wing_flap), wl_pos))
		mr.set_instance_transform(i, Transform3D(b_basis * Basis(Vector3.FORWARD, wing_flap), wr_pos))
		ml.set_instance_color(i, Color.WHITE)
		mr.set_instance_color(i, Color.WHITE)


# ---------------------------------------------------------------------------
# 6. Distant Gliding Birds (14 birds over West Canyon, Harbor & Windmill, 3 draw calls)
# ---------------------------------------------------------------------------
func _build_distant_birds() -> void:
	var gull_meshes := _create_voxel_bird_meshes(0.06, true)
	var bird_mat := _create_bird_vc_mat()

	var thermal_centers: Array[Array] = [
		# [center, radius_x, radius_z, speed, figure_8]
		[Vector3(-46.0, 29.0, 2.0),  18.0, 12.0, 0.34, true],
		[Vector3(-34.0, 35.0, -8.0), 15.0, 11.0, 0.30, false],
		[Vector3(14.0,  28.5, 19.0), 14.0, 10.0, 0.36, true],
		[Vector3(-4.0,  43.0, -34.0),19.0, 14.0, 0.28, false],
	]
	var bird_count := 14
	_bird_body_mmi = _create_batched_mmi("R24GlidingBirdBodies", gull_meshes["body"] as Mesh, bird_mat, bird_count)
	_bird_wing_l_mmi = _create_batched_mmi("R24GlidingBirdWingsL", gull_meshes["wing_l"] as Mesh, bird_mat, bird_count)
	_bird_wing_r_mmi = _create_batched_mmi("R24GlidingBirdWingsR", gull_meshes["wing_r"] as Mesh, bird_mat, bird_count)

	for i in range(bird_count):
		var tc := thermal_centers[i % thermal_centers.size()]
		_gliding_birds.append({
			"center": (tc[0] as Vector3) + Vector3(0.0, float(i % 4) * 2.2 - 2.0, 0.0),
			"rx": float(tc[1]) + float(i % 3) * 2.8,
			"rz": float(tc[2]) + float(i % 3) * 2.0,
			"speed": float(tc[3]) * (0.9 + fmod(float(i) * 0.17, 0.25)) * (-1.0 if i % 2 == 1 else 1.0),
			"fig8": bool(tc[4]),
			"phase": float(i) / float(bird_count) * TAU,
		})


func _update_distant_birds(_dt: float) -> void:
	if _bird_body_mmi == null or _gliding_birds.is_empty():
		return
	var mb := _bird_body_mmi.multimesh
	var ml := _bird_wing_l_mmi.multimesh
	var mr := _bird_wing_r_mmi.multimesh

	for i in range(_gliding_birds.size()):
		var b := _gliding_birds[i]
		var ctr := b["center"] as Vector3
		var rx := float(b["rx"])
		var rz := float(b["rz"])
		var spd := float(b["speed"])
		var ph := float(b["phase"])
		var is_f8 := bool(b["fig8"])

		var th := _anim_time * spd + ph
		var th2 := th + 0.04 * signf(spd)
		var p0 := _eval_bird_orbit(ctr, rx, rz, th, is_f8, ph)
		var p1 := _eval_bird_orbit(ctr, rx, rz, th2, is_f8, ph)
		var dir := (p1 - p0).normalized()
		var yaw := atan2(dir.x, dir.z)
		var pitch := clampf(-asin(clampf(dir.y, -0.5, 0.5)), -0.35, 0.35)
		var bank := sin(th * 2.0 if is_f8 else th) * 0.26 * signf(spd)

		# Alternate 4s gliding & 2.5s rhythmic flapping
		var cycle := fmod(_anim_time + ph * 1.4, 6.5)
		var flap_env := smoothstep(4.0, 4.4, cycle) * (1.0 - smoothstep(6.0, 6.5, cycle))
		var wing_ang := lerpf(0.08 * sin(_anim_time * 1.6 + ph), sin((_anim_time + ph) * 14.0) * 0.58, flap_env)

		var xf_body := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, bank), p0)
		mb.set_instance_transform(i, xf_body)
		mb.set_instance_color(i, Color.WHITE)

		var wl_pos := xf_body * Vector3(-0.08, 0.04, 0.02)
		var wr_pos := xf_body * Vector3(0.08, 0.04, 0.02)
		ml.set_instance_transform(i, Transform3D(xf_body.basis * Basis(Vector3.FORWARD, -wing_ang), wl_pos))
		mr.set_instance_transform(i, Transform3D(xf_body.basis * Basis(Vector3.FORWARD, wing_ang), wr_pos))
		ml.set_instance_color(i, Color.WHITE)
		mr.set_instance_color(i, Color.WHITE)


func _eval_bird_orbit(ctr: Vector3, rx: float, rz: float, th: float, fig8: bool, ph: float) -> Vector3:
	if fig8:
		return ctr + Vector3(sin(th) * rx, sin(th * 2.0 + ph) * 1.6, sin(th * 2.0) * rz * 0.65)
	return ctr + Vector3(cos(th) * rx, sin(th * 1.5 + ph) * 1.8, sin(th) * rz)


func _create_voxel_bird_meshes(vox: float, is_gull: bool) -> Dictionary:
	var st_b := H.begin_st()
	var st_wl := H.begin_st()
	var st_wr := H.begin_st()

	if not is_gull:
		# Chunky stylized voxel pigeon (~0.28m long, ~0.22m tall)
		var col_chest := Color("#E8E5DD")
		var col_back := Color("#9AA3B0")
		var col_head := Color("#748094")
		var col_tail := Color("#4A5260")
		var col_beak := Color("#E88A38")
		H._add_box(st_b, Vector3(vox * 3.2, vox * 2.6, vox * 4.4), Vector3(0.0, vox * 2.4, 0.0), 0.0, col_chest)
		H._add_box(st_b, Vector3(vox * 2.8, vox * 1.4, vox * 3.6), Vector3(0.0, vox * 3.3, -vox * 0.4), 0.0, col_back)
		H._add_box(st_b, Vector3(vox * 2.2, vox * 2.2, vox * 2.2), Vector3(0.0, vox * 4.2, vox * 1.8), 0.0, col_head)
		H._add_box(st_b, Vector3(vox * 0.9, vox * 0.7, vox * 1.2), Vector3(0.0, vox * 4.1, vox * 3.3), 0.0, col_beak)
		H._add_box(st_b, Vector3(vox * 2.4, vox * 0.8, vox * 2.4), Vector3(0.0, vox * 2.4, -vox * 3.0), 0.0, col_tail)
		for lx in [-vox * 0.8, vox * 0.8]:
			H._add_box(st_b, Vector3(vox * 0.6, vox * 1.3, vox * 0.6), Vector3(lx, vox * 0.65, 0.0), 0.0, col_beak)
		# Left & Right wings (origin at shoulder joint)
		H._add_box(st_wl, Vector3(vox * 4.2, vox * 0.6, vox * 2.8), Vector3(-vox * 2.0, 0.0, -vox * 0.4), 0.0, col_back)
		H._add_box(st_wl, Vector3(vox * 1.8, vox * 0.5, vox * 2.4), Vector3(-vox * 4.4, 0.0, -vox * 0.6), 0.0, col_tail)
		H._add_box(st_wr, Vector3(vox * 4.2, vox * 0.6, vox * 2.8), Vector3(vox * 2.0, 0.0, -vox * 0.4), 0.0, col_back)
		H._add_box(st_wr, Vector3(vox * 1.8, vox * 0.5, vox * 2.4), Vector3(vox * 4.4, 0.0, -vox * 0.6), 0.0, col_tail)
	else:
		# Graceful distant gull/swallow (~0.95m wingspan)
		var col_body := Color("#F4F0E6")
		var col_tip := Color("#4B5B72")
		H._add_box(st_b, Vector3(vox * 2.4, vox * 2.0, vox * 6.8), Vector3(0.0, 0.0, 0.0), 0.0, col_body)
		H._add_box(st_b, Vector3(vox * 1.6, vox * 1.4, vox * 2.2), Vector3(0.0, vox * 0.4, vox * 4.2), 0.0, col_body)
		H._add_box(st_b, Vector3(vox * 3.0, vox * 0.6, vox * 2.4), Vector3(0.0, 0.0, -vox * 4.2), 0.0, col_tip)
		H._add_box(st_wl, Vector3(vox * 5.2, vox * 0.55, vox * 2.6), Vector3(-vox * 2.6, 0.0, 0.0), 0.0, col_body)
		H._add_box(st_wl, Vector3(vox * 3.6, vox * 0.48, vox * 2.0), Vector3(-vox * 6.8, 0.0, -vox * 0.5), 0.0, col_tip)
		H._add_box(st_wr, Vector3(vox * 5.2, vox * 0.55, vox * 2.6), Vector3(vox * 2.6, 0.0, 0.0), 0.0, col_body)
		H._add_box(st_wr, Vector3(vox * 3.6, vox * 0.48, vox * 2.0), Vector3(vox * 6.8, 0.0, -vox * 0.5), 0.0, col_tip)

	return {
		"body": st_b.commit(),
		"wing_l": st_wl.commit(),
		"wing_r": st_wr.commit(),
	}


func _create_bird_vc_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = false
	m.roughness = 0.85
	m.metallic_specular = 0.14
	return m


# ---------------------------------------------------------------------------
# 7. Fountain Water Jet, 8 Parabolic Arcs & Pulsing Water Rings (+24m)
# ---------------------------------------------------------------------------
func _build_fountain_water_jet() -> void:
	var ft: Dictionary = (_spec.get("landmarks", {}) as Dictionary).get("fountain", {}) as Dictionary
	_fountain_center = Vector3(float(ft.get("x", 0.0)), float(ft.get("y", 24.0)), float(ft.get("z", -4.0)))

	var jet_mat := StandardMaterial3D.new()
	jet_mat.albedo_color = Color("#DDFBFF")
	jet_mat.vertex_color_use_as_albedo = true
	jet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jet_mat.roughness = 0.22
	jet_mat.emission_enabled = true
	jet_mat.emission = Color("#A8F2FA")
	jet_mat.emission_energy_multiplier = 0.32

	var drop_box := BoxMesh.new()
	drop_box.size = Vector3.ONE
	# 16 central plume beads + 48 parabolic arc beads (8 arcs x 6) + 16 rim splashes = 80
	_fountain_jet_mmi = _create_batched_mmi("R24FountainWaterJets", drop_box, jet_mat, 80)

	for i in range(16):
		_fountain_beads.append({"kind": "plume", "phase": float(i) / 16.0, "ang": float(i) * 1.7})
	for ai in range(8):
		var a := float(ai) / 8.0 * TAU
		for bi in range(6):
			_fountain_beads.append({"kind": "arc", "ang": a, "phase": float(bi) / 6.0 + float(ai) * 0.11})
	for si in range(16):
		var sa := float(si) / 16.0 * TAU
		_fountain_beads.append({"kind": "rim_splash", "ang": sa, "phase": float(si) / 16.0})

	# Pulsing water-surface rings (ring torus-box approximation via clean octagonal ring mesh)
	var ring_st := H.begin_st()
	var segs := 16
	for ri in range(segs):
		var a0 := float(ri) / float(segs) * TAU
		var a1 := float(ri + 1) / float(segs) * TAU
		var am := (a0 + a1) * 0.5
		var p0 := Vector3(cos(a0), 0.0, sin(a0))
		var p1 := Vector3(cos(a1), 0.0, sin(a1))
		var seg_l := p0.distance_to(p1) + 0.02
		var yaw_r := rad_to_deg(atan2(-(p1.z - p0.z), p1.x - p0.x))
		H._add_box_local(ring_st, Vector3(seg_l, 0.04, 0.07), Vector3(cos(am), 0.0, sin(am)), yaw_r, Color.WHITE)
	var ring_mesh := ring_st.commit()

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color("#E6FCFF")
	ring_mat.vertex_color_use_as_albedo = true
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.roughness = 0.25
	ring_mat.emission_enabled = true
	ring_mat.emission = Color("#BCF6FC")
	ring_mat.emission_energy_multiplier = 0.28

	_fountain_ring_mmi = _create_batched_mmi("R24FountainPulseRings", ring_mesh, ring_mat, 4)
	for k in range(4):
		_fountain_rings.append({
			"y": _fountain_center.y + (2.40 if k == 3 else 0.49),
			"r_min": 0.24 if k == 3 else 0.72,
			"r_max": 0.62 if k == 3 else 1.72,
			"phase": float(k) / 3.0 if k < 3 else 0.3,
		})


func _update_fountain_water_jet(_dt: float) -> void:
	if _fountain_jet_mmi != null and _fountain_jet_mmi.multimesh != null:
		var mm := _fountain_jet_mmi.multimesh
		for i in range(_fountain_beads.size()):
			var b := _fountain_beads[i]
			var kind := str(b["kind"])
			var ph := float(b["phase"])
			var ang := float(b["ang"])
			var pos := _fountain_center
			var sc := Vector3(0.14, 0.18, 0.14)
			var col := Color(0.84, 0.98, 1.0, 0.85)

			if kind == "plume":
				var u := fmod(_anim_time * 1.45 + ph, 1.0)
				var h := 1.15 * sin(u * PI * 0.82)
				var spread := u * 0.26
				pos = _fountain_center + Vector3(cos(ang) * spread, 2.74 + h, sin(ang) * spread)
				sc = Vector3(0.14, 0.24, 0.14) * lerpf(1.1, 0.6, u)
				col = Color(0.92, 0.99, 1.0, sin(u * PI) * 0.90)
			elif kind == "arc":
				var u := fmod(_anim_time * 1.25 + ph, 1.0)
				var r := lerpf(0.38, 1.46, u)
				var y_arc := lerpf(2.38, 0.46, u * u) + sin(u * PI) * 0.34
				pos = _fountain_center + Vector3(cos(ang) * r, y_arc, sin(ang) * r)
				sc = Vector3(0.12, 0.16, 0.12)
				col = Color(0.76, 0.96, 1.0, 0.88)
			else:
				var u := fmod(_anim_time * 1.65 + ph, 1.0)
				var r := 1.42 + u * 0.26
				var y_sp := 0.48 + sin(u * PI) * 0.30
				pos = _fountain_center + Vector3(cos(ang) * r, y_sp, sin(ang) * r)
				sc = Vector3.ONE * lerpf(0.14, 0.07, u)
				col = Color(0.96, 0.99, 1.0, sin(u * PI) * 0.85)

			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, ang).scaled(sc), pos))
			mm.set_instance_color(i, col)

	if _fountain_ring_mmi != null and _fountain_ring_mmi.multimesh != null:
		var rmm := _fountain_ring_mmi.multimesh
		for k in range(_fountain_rings.size()):
			var rg := _fountain_rings[k]
			var u := fmod(_anim_time * 0.85 + float(rg["phase"]), 1.0)
			var r := lerpf(float(rg["r_min"]), float(rg["r_max"]), u)
			var pos := Vector3(_fountain_center.x, float(rg["y"]), _fountain_center.z)
			rmm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(r, 1.0, r)), pos))
			rmm.set_instance_color(k, Color(0.90, 0.99, 1.0, (1.0 - u) * 0.62))


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _create_batched_mmi(
	node_name: String,
	mesh: Mesh,
	mat: Material,
	count: int
) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_effects_root.add_child(mmi)
	return mmi
