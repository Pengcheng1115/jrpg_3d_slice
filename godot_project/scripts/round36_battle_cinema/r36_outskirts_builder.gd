extends R34OutskirtsBuilder
class_name R36OutskirtsBuilder

## Round 36 Outskirts Battlefield Terrain, Ruins Boss Arena & Skyline Architect.
## - Preserves 100% of R34 gameplay geometry, walkability, bridge, brook, chests,
##   audit items, NPC/shop anchors, and ZERO Z-fighting invariants.
## - Upgrades North Outskirts surfaces to the 6 R36 1K CC0 PBR textures:
##     * Meadow slabs -> r36_outskirts_meadow_grass
##     * Highway & bridge -> r36_outskirts_cobble_road
##     * Ruins courtyard/apron/stairs -> r36_ruins_flagstone_weathered
##     * Ruins columns/arches/obelisk -> r36_ruins_carved_stone
##     * Coastal & North Pass cliffs -> r36_outskirts_cliff_rock
##     * Dirt trails & edge skirts -> r36_outskirts_dirt_edge
## - Breaks flat lawns & straight road/plaza borders with beveled dirt/gravel shoulder
##   skirts, scattered edge cobbles, dense 3D grass/clover/wildflower MultiMeshes,
##   meadow knoll stone outcrops, and weathered timber milestones.
## - Upgrades Zone 4 Ancient Ruins into an epic Boss Arena: sculpted 8-sided diamond
##   Obelisk crystal + rotating bronze-gold astrolabe halo + orbiting rune shards,
##   4 stone braziers with flickering warm OmniLight3Ds, fallen column drums, carved
##   stone floor inlays, non-coplanar raised moss patches, and ancient wind-banners.
## - Frames the northern skyline with rocky ridge outcrops & swaying cypress/pines.

const R36_SKIRT_SLOPE_DY: float = 0.075
const R36_PATCH_TOP_OFF: float = 0.022
const R36_PATCH_BOT_OFF: float = -0.055

var _astrolabe_outer: MeshInstance3D = null
var _astrolabe_inner: MeshInstance3D = null
var _rune_shards: Array[Dictionary] = []

var _clover_tuft_count: int = 0
var _ruin_brazier_count: int = 0
var _ruin_moss_count: int = 0
var _fallen_column_count: int = 0
var _road_edge_skirt_count: int = 0
var _r36_pbr_upgraded_count: int = 0


func _clear_state() -> void:
	super._clear_state()
	_astrolabe_outer = null
	_astrolabe_inner = null
	_rune_shards.clear()
	_clover_tuft_count = 0
	_ruin_brazier_count = 0
	_ruin_moss_count = 0
	_fallen_column_count = 0
	_road_edge_skirt_count = 0
	_r36_pbr_upgraded_count = 0


func build_all() -> void:
	super.build_all()
	if _root == null or _mats == null:
		return
	_upgrade_r34_outskirts_materials()
	_upgrade_r36_highway_lantern_lights()
	_build_r36_road_and_plaza_edge_transitions()
	_upgrade_r36_zone4_boss_arena()
	_build_r36_northern_skyline_framing()


func step_animations(dt: float, elapsed: float = 0.0) -> void:
	super.step_animations(dt, elapsed)
	var step_dt: float = clampf(dt, 0.0, 0.1)
	if _obelisk_crystal != null and is_instance_valid(_obelisk_crystal):
		_obelisk_crystal.position.y = 5.28 + sin(_anim_t * 2.1) * 0.08
	if _astrolabe_outer != null and is_instance_valid(_astrolabe_outer):
		_astrolabe_outer.rotation_degrees.y = wrapf(_astrolabe_outer.rotation_degrees.y - 26.0 * step_dt, 0.0, 360.0)
		_astrolabe_outer.rotation_degrees.x = 26.0 + sin(_anim_t * 1.1) * 6.0
		_astrolabe_outer.rotation_degrees.z = 18.0
	if _astrolabe_inner != null and is_instance_valid(_astrolabe_inner):
		_astrolabe_inner.rotation_degrees.y = wrapf(_astrolabe_inner.rotation_degrees.y + 44.0 * step_dt, 0.0, 360.0)
		_astrolabe_inner.rotation_degrees.x = -28.0
		_astrolabe_inner.rotation_degrees.z = -22.0 + cos(_anim_t * 1.4) * 7.0
	for sd: Dictionary in _rune_shards:
		var node_v: Variant = sd.get("node", null)
		if node_v == null or not is_instance_valid(node_v):
			continue
		var shard: MeshInstance3D = node_v as MeshInstance3D
		var ang: float = float(sd["phase"]) + _anim_t * float(sd["speed"])
		var r: float = float(sd["radius"])
		var base_y: float = float(sd["base_y"])
		shard.position = Vector3(cos(ang) * r, base_y + sin(_anim_t * 2.4 + float(sd["phase"])) * 0.10, sin(ang) * r)
		shard.rotation_degrees.y = wrapf(rad_to_deg(-ang) + 45.0, 0.0, 360.0)


func get_outskirts_stats() -> Dictionary:
	var stats: Dictionary = super.get_outskirts_stats()
	stats["clover_tufts"] = _clover_tuft_count
	stats["ruin_braziers"] = _ruin_brazier_count
	stats["ruin_moss_patches"] = _ruin_moss_count
	stats["fallen_column_drums"] = _fallen_column_count
	stats["road_edge_skirts"] = _road_edge_skirt_count
	stats["r36_pbr_upgraded_meshes"] = _r36_pbr_upgraded_count
	return stats


# ---------------------------------------------------------------------------
# 1. Upgrade Existing R34 Ground, Road, Ruins & Cliff Surfaces to R36 1K CC0 PBR
# ---------------------------------------------------------------------------
func _upgrade_r34_outskirts_materials() -> void:
	_r36_pbr_upgraded_count = 0
	var stack: Array[Node] = [_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if not (cur is MeshInstance3D) or (cur is MultiMeshInstance3D):
			continue
		var mi: MeshInstance3D = cur as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() <= 0:
			continue
		var nm: String = String(mi.name)
		if nm == "ObeliskFloatingCrystal" or "RuneBand" in nm or "Lantern_" in nm or "Water" in nm or "Cascade" in nm or "Flame" in nm:
			continue

		var orig_mat: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
		if not (orig_mat is ShaderMaterial):
			continue
		var sm: ShaderMaterial = orig_mat as ShaderMaterial
		var meta_k: String = str(sm.get_meta(R27HD2DMaterials.META_MAT_KEY, ""))
		var parts: PackedStringArray = meta_k.split("|")
		if parts.size() < 2:
			continue
		var orig_tex: String = parts[1]
		var rel_path: String = String(_root.get_path_to(mi))
		var target_tex: String = _resolve_r36_upgrade_tex_key(orig_tex, nm, rel_path)
		if target_tex.is_empty():
			continue

		var uv_v: Variant = sm.get_shader_parameter("uv_scale")
		var uv_sc: Vector2 = (uv_v as Vector2) if (uv_v is Vector2) else Vector2.ONE
		var tint_v: Variant = sm.get_shader_parameter("tint")
		var tint_c: Color = (tint_v as Color) if (tint_v is Color) else Color.WHITE
		var ac: bool = bool(sm.get_shader_parameter("alpha_cutout")) if sm.get_shader_parameter("alpha_cutout") != null else false
		var em_s: float = float(sm.get_shader_parameter("emissive_strength")) if sm.get_shader_parameter("emissive_strength") != null else 0.0
		var em_v: Variant = sm.get_shader_parameter("emissive_color")
		var em_c: Color = (em_v as Color) if (em_v is Color) else Color(1.0, 0.86, 0.56)

		mi.material_override = _mats.get_world_mat(target_tex, uv_sc, tint_c, ac, false, em_s, em_c)
		if target_tex == "r36_outskirts_meadow_grass" and ("_Ground" in nm) and not ("EastWestBank" in nm or "EastEastBank" in nm):
			_remap_slab_mesh_world_uv(mi, 4.4)
		_r36_pbr_upgraded_count += 1


func _remap_slab_mesh_world_uv(mi: MeshInstance3D, tile_m: float) -> void:
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() <= 0:
		return
	var arr: Array = mi.mesh.surface_get_arrays(0)
	if arr.size() <= Mesh.ARRAY_TEX_UV:
		return
	var verts_v: Variant = arr[Mesh.ARRAY_VERTEX]
	var norms_v: Variant = arr[Mesh.ARRAY_NORMAL]
	var uvs_v: Variant = arr[Mesh.ARRAY_TEX_UV]
	if not (verts_v is PackedVector3Array) or not (norms_v is PackedVector3Array) or not (uvs_v is PackedVector2Array):
		return
	var verts: PackedVector3Array = verts_v as PackedVector3Array
	var norms: PackedVector3Array = norms_v as PackedVector3Array
	var uvs: PackedVector2Array = (uvs_v as PackedVector2Array).duplicate()
	var rel_xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = mi
	while cur != null and cur != _root:
		if cur is Node3D:
			rel_xf = (cur as Node3D).transform * rel_xf
		cur = cur.get_parent()
	var safe_tile: float = maxf(0.5, tile_m)
	for vi: int in range(verts.size()):
		var wp: Vector3 = rel_xf * verts[vi]
		var wn: Vector3 = rel_xf.basis * norms[vi]
		if absf(wn.y) >= 0.72:
			uvs[vi] = Vector2(wp.x / safe_tile, wp.z / safe_tile)
		elif absf(wn.x) >= 0.72:
			uvs[vi] = Vector2(wp.z / safe_tile, -wp.y / safe_tile)
		else:
			uvs[vi] = Vector2(wp.x / safe_tile, -wp.y / safe_tile)
	var new_arr: Array = arr.duplicate()
	new_arr[Mesh.ARRAY_TEX_UV] = uvs
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arr)
	var orig_mat: Material = mi.mesh.surface_get_material(0)
	if orig_mat != null:
		am.surface_set_material(0, orig_mat)
	mi.mesh = am


func _upgrade_r36_highway_lantern_lights() -> void:
	var mainland: Node = _root.get_node_or_null("Outskirts_MainlandGround")
	if mainland == null:
		return
	var lamp_specs: Array[Array] = [
		["OutskirtsLamp_SW", 0.4],
		["OutskirtsLamp_ME", 2.1],
		["OutskirtsLamp_NW", 2.7],
		["OutskirtsLamp_NE", 3.2],
	]
	for ls: Array in lamp_specs:
		var lamp: Node3D = mainland.get_node_or_null(str(ls[0])) as Node3D
		if lamp == null or lamp.get_node_or_null("LampLight") != null:
			continue
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "LampLight"
		ol.position = Vector3(0.0, 2.66, 0.34)
		ol.light_color = Color("#FFD288")
		ol.light_energy = 1.4
		ol.omni_range = 6.5
		ol.omni_attenuation = 1.25
		ol.shadow_enabled = false
		lamp.add_child(ol)
		_register_light(ol, true, 0.08, float(ls[1]))


func _resolve_r36_upgrade_tex_key(orig_tex: String, node_name: String, rel_path: String) -> String:
	match orig_tex:
		"grass_terrace_wheat":
			return "r36_outskirts_meadow_grass"
		"dirt_path_moss":
			return "r36_outskirts_dirt_edge"
		"cobble_street":
			return "r36_outskirts_cobble_road"
		"plaza_flagstone":
			return "r36_ruins_flagstone_weathered"
		"cliff_rock_strata":
			return "r36_outskirts_cliff_rock"
		"curb_stone", "stone_foundation":
			if "Zone4_NorthAncientRuins" in rel_path or "Bridgehead" in node_name:
				return "r36_ruins_carved_stone"
			if "PassStoneWing" in node_name or "PassButtressPier" in node_name:
				return "r36_outskirts_cliff_rock"
			if "PassBoundaryPillar" in node_name:
				return "r36_ruins_carved_stone"
			return ""
	return ""


# ---------------------------------------------------------------------------
# 2. Override 3D Outskirts Grass + Wildflowers + Add 3D Clover & Curb Tufts
# ---------------------------------------------------------------------------
func _is_outskirts_grass_excluded(x: float, z: float) -> bool:
	# Keep cobble road center clear, while allowing grass tufts right up against curbs & gravel skirts!
	if absf(x) <= 3.45 and z >= -223.90:
		return true
	if absf(x) <= 12.15 and z >= -236.10 and z <= -223.70:
		return true
	if x >= 11.0 and x <= 27.5 and z >= -183.0 and z <= -163.0:
		return true
	if x >= -24.5 and x <= -11.5 and z >= -178.0 and z <= -163.5:
		return true
	if absf(x - _brook_cx(z)) < 2.95 and z >= -247.0:
		return true
	if x >= 44.0 and x <= 66.0 and z >= -165.0 and z <= -149.5:
		return true
	if x >= 44.0 and x <= 60.0 and z >= -199.0 and z <= -193.0:
		return true
	if x >= -38.5 and x <= -26.5 and z >= -204.0 and z <= -196.0:
		return true
	if absf(x) <= 24.15 and z >= -268.20 and z <= -235.80:
		return true
	return false


func _build_outskirts_grass_multimesh(parent: Node3D) -> void:
	var tr_cfg: Dictionary = _contract.get("terrain_relief", {}) as Dictionary
	var base_tufts: int = clampi(int(tr_cfg.get("outskirts_grass_tufts", 2800)) + 800, 3200, 3800)
	var target_flowers: int = int(round(float(base_tufts) * 0.22))
	var target_grass: int = base_tufts - target_flowers
	var target_clovers: int = 580

	var zones: Array[Dictionary] = [
		{"x0":  4.3, "x1": 46.5, "z0": -234.0, "z1": -155.0, "y": BASE_Y, "w": 0.31},
		{"x0": 56.2, "x1": 85.0, "z0": -244.0, "z1": -165.0, "y": BASE_Y, "w": 0.23},
		{"x0": -35.5, "x1": -4.3, "z0": -222.5, "z1": -155.0, "y": BASE_Y, "w": 0.23},
		{"x0": -83.0, "x1": -36.5, "z0": -280.0, "z1": -250.5, "y": 12.60, "w": 0.09},
		{"x0": -33.0, "x1": -24.4, "z0": -274.5, "z1": -237.0, "y": RUINS_Y, "w": 0.05},
		{"x0":  24.4, "x1":  33.0, "z0": -274.5, "z1": -237.0, "y": RUINS_Y, "w": 0.05},
		{"x0": -23.0, "x1":  23.0, "z0": -274.8, "z1": -268.6, "y": RUINS_Y, "w": 0.04},
	]

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 360922
	var flower_palette: Array[Color] = [
		Color(0.99, 0.84, 0.24, 1.0),
		Color(0.98, 0.78, 0.20, 1.0),
		Color(0.98, 0.95, 0.84, 1.0),
		Color(0.48, 0.76, 0.98, 1.0),
	]

	var grass_xfs: Array[Transform3D] = []
	var grass_customs: Array[Color] = []
	var flower_xfs: Array[Transform3D] = []
	var flower_customs: Array[Color] = []
	var clover_xfs: Array[Transform3D] = []
	var clover_customs: Array[Color] = []

	for z_d in zones:
		var qg: int = int(round(float(target_grass) * float(z_d["w"])))
		var qf: int = int(round(float(target_flowers) * float(z_d["w"])))
		var qc: int = int(round(float(target_clovers) * float(z_d["w"])))
		_scatter_tufts_in_rect(rng, z_d, qg, grass_xfs, grass_customs, 0.92, 1.28, 0.88, 1.24, Color.BLACK, false)
		_scatter_tufts_in_rect(rng, z_d, qf, flower_xfs, flower_customs, 0.92, 1.24, 0.88, 1.20, flower_palette[0], true, flower_palette)
		_scatter_tufts_in_rect(rng, z_d, qc, clover_xfs, clover_customs, 0.95, 1.35, 0.78, 1.05, Color.BLACK, false)

	# Extra dense border tufts (2,350+ inside existing MultiMeshes, 0 extra draw calls)
	# with 0.25..0.40m inward bleed onto the highway & apron cobble shoulders + outcrop shrub clusters
	for _ei in range(2350):
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var ex: float
		var ez: float
		var py: float = BASE_Y
		var is_inward_bleed: bool = false
		if rng.randf() < 0.80:
			ez = rng.randf_range(-223.4, -154.6)
			if rng.randf() < 0.42:
				ex = side * rng.randf_range(2.84, 3.28)
				py = BASE_Y + 0.024
				is_inward_bleed = true
			else:
				ex = side * rng.randf_range(3.56, 5.20)
		else:
			ez = rng.randf_range(-235.7, -224.0)
			if rng.randf() < 0.36:
				ex = side * rng.randf_range(11.62, 11.98)
				py = BASE_Y + 0.024
				is_inward_bleed = true
			else:
				ex = side * rng.randf_range(12.06, 14.30)
		if not is_inward_bleed and _is_outskirts_grass_excluded(ex, ez):
			continue
		if absf(ex - _brook_cx(ez)) < 2.95 and ez >= -247.0:
			continue
		var bg: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-10.0, 10.0)))
		var sy_edge: float = rng.randf_range(0.62, 0.94) if is_inward_bleed else rng.randf_range(0.84, 1.20)
		bg = bg.scaled(Vector3(rng.randf_range(0.86, 1.22), sy_edge, rng.randf_range(0.86, 1.22)))
		if rng.randf() < 0.24:
			clover_xfs.append(Transform3D(bg, Vector3(ex, py, ez)))
			clover_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
		elif rng.randf() < 0.22:
			var fc: Color = flower_palette[rng.randi() % flower_palette.size()]
			flower_xfs.append(Transform3D(bg, Vector3(ex, py, ez)))
			flower_customs.append(Color(fc.r, fc.g, fc.b, rng.randf()))
		else:
			grass_xfs.append(Transform3D(bg, Vector3(ex, py, ez)))
			grass_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))

	# Lush shrub/wildflower clusters hugging the 4 MeadowOutcrop boulder groups (0 extra draw calls)
	var shrub_anchors: Array[Vector2] = [
		Vector2(-10.5, -190.5), Vector2(-28.5, -206.0),
		Vector2( 10.5, -203.0), Vector2( 28.0, -184.5),
	]
	for sa: Vector2 in shrub_anchors:
		for _si: int in range(28):
			var ang_s: float = rng.randf_range(0.0, TAU)
			var rad_s: float = rng.randf_range(0.95, 2.05)
			var sx: float = sa.x + cos(ang_s) * rad_s
			var sz: float = sa.y + sin(ang_s) * rad_s
			if _is_outskirts_grass_excluded(sx, sz):
				continue
			var bs: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-10.0, 10.0)))
			bs = bs.scaled(Vector3(rng.randf_range(0.95, 1.35), rng.randf_range(0.95, 1.42), rng.randf_range(0.95, 1.35)))
			if rng.randf() < 0.25:
				var fc2: Color = flower_palette[rng.randi() % flower_palette.size()]
				flower_xfs.append(Transform3D(bs, Vector3(sx, BASE_Y, sz)))
				flower_customs.append(Color(fc2.r, fc2.g, fc2.b, rng.randf()))
			elif rng.randf() < 0.22:
				clover_xfs.append(Transform3D(bs, Vector3(sx, BASE_Y, sz)))
				clover_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
			else:
				grass_xfs.append(Transform3D(bs, Vector3(sx, BASE_Y, sz)))
				grass_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))

	var g_mesh: ArrayMesh = _build_r36_grass_tuft_mesh()
	var f_mesh: ArrayMesh = _build_wildflower_tuft_mesh()
	var c_mesh: ArrayMesh = _build_r36_clover_cluster_mesh()
	var g_mat: Material = _mats.get_outskirts_grass_blades_3d_mat(false) if _mats.has_method("get_outskirts_grass_blades_3d_mat") else _mats.get_grass_blades_3d_mat(false)
	var f_mat: Material = _mats.get_outskirts_grass_blades_3d_mat(true) if _mats.has_method("get_outskirts_grass_blades_3d_mat") else _mats.get_grass_blades_3d_mat(true)

	_spawn_chunked_multimeshes(parent, "R34_OutskirtsGrass3D_MMI", g_mesh, g_mat, grass_xfs, grass_customs, 52.0, 54.0)
	_spawn_chunked_multimeshes(parent, "R34_OutskirtsFlowers3D_MMI", f_mesh, f_mat, flower_xfs, flower_customs, 52.0, 54.0)
	_spawn_chunked_multimeshes(parent, "R36_OutskirtsClover3D_MMI", c_mesh, g_mat, clover_xfs, clover_customs, 52.0, 54.0)
	_grass_tuft_count = grass_xfs.size()
	_flower_tuft_count = flower_xfs.size()
	_clover_tuft_count = clover_xfs.size()


func _scatter_tufts_in_rect(
	rng: RandomNumberGenerator,
	z_d: Dictionary,
	quota: int,
	xfs: Array[Transform3D],
	customs: Array[Color],
	sxz_min: float,
	sxz_max: float,
	sy_min: float,
	sy_max: float,
	_def_col: Color,
	use_palette: bool,
	palette: Array[Color] = []
) -> void:
	var placed: int = 0
	var tries: int = 0
	var x0: float = float(z_d["x0"])
	var x1: float = float(z_d["x1"])
	var z0: float = float(z_d["z0"])
	var z1: float = float(z_d["z1"])
	var py: float = float(z_d["y"])
	while placed < quota and tries < quota * 6:
		tries += 1
		var px: float = rng.randf_range(x0, x1)
		var pz: float = rng.randf_range(z0, z1)
		if _is_outskirts_grass_excluded(px, pz):
			continue
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-8.0, 8.0)))
		var sxz: float = rng.randf_range(sxz_min, sxz_max)
		var sy: float = rng.randf_range(sy_min, sy_max)
		b = b.scaled(Vector3(sxz, sy, sxz))
		xfs.append(Transform3D(b, Vector3(px, py, pz)))
		if use_palette and not palette.is_empty():
			var fc: Color = palette[rng.randi() % palette.size()]
			customs.append(Color(fc.r, fc.g, fc.b, rng.randf()))
		else:
			customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
		placed += 1


func _build_r36_grass_tuft_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_angles: Array[float] = [0.0, 72.0, 144.0, 216.0, 288.0]
	var blade_leans: Array[float] = [0.15, 0.17, 0.13, 0.16, 0.14]
	var blade_heights: Array[float] = [0.42, 0.36, 0.45, 0.34, 0.40]
	var base_half_w: float = 0.098
	var t_steps: Array[float] = [0.0, 0.48, 1.0]
	for bi: int in range(5):
		var a_rad: float = deg_to_rad(blade_angles[bi])
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		for si: int in range(2):
			var t0: float = t_steps[si]
			var t1: float = t_steps[si + 1]
			var w0: float = base_half_w * (1.0 - t0 * 0.78)
			var w1: float = 0.0 if si == 1 else base_half_w * (1.0 - t1 * 0.78)
			var c0: Vector3 = Vector3(dx * (0.036 + blade_leans[bi] * t0 * t0), lerpf(-0.015, blade_heights[bi], t0), dz * (0.036 + blade_leans[bi] * t0 * t0))
			var c1: Vector3 = Vector3(dx * (0.036 + blade_leans[bi] * t1 * t1), lerpf(-0.015, blade_heights[bi], t1), dz * (0.036 + blade_leans[bi] * t1 * t1))
			var nrm: Vector3 = Vector3(dx * 0.24, 0.95, dz * 0.24).normalized()
			var l0: Vector3 = c0 - Vector3(tx * w0, 0.0, tz * w0)
			var r0: Vector3 = c0 + Vector3(tx * w0, 0.0, tz * w0)
			var col0: Color = Color(t0, t0, t0, 1.0)
			var col1: Color = Color(t1, t1, t1, 1.0)
			if si == 1:
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.5, t1)); st.add_vertex(c1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
			else:
				var l1: Vector3 = c1 - Vector3(tx * w1, 0.0, tz * w1)
				var r1: Vector3 = c1 + Vector3(tx * w1, 0.0, tz * w1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.0, t1)); st.add_vertex(l1)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
	return st.commit()


func _build_r36_clover_cluster_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li: int in range(5):
		var a_rad: float = deg_to_rad(float(li) * 72.0 + 14.0)
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var nrm: Vector3 = Vector3(dx * 0.25, 0.96, dz * 0.25).normalized()
		var h_leaf: float = 0.095 + float(li % 2) * 0.035
		var p_base: Vector3 = Vector3(dx * 0.015, -0.01, dz * 0.015)
		var p_l: Vector3 = Vector3(dx * 0.11 - tx * 0.075, h_leaf, dz * 0.11 - tz * 0.075)
		var p_r: Vector3 = Vector3(dx * 0.11 + tx * 0.075, h_leaf, dz * 0.11 + tz * 0.075)
		var p_tip: Vector3 = Vector3(dx * 0.20, h_leaf * 1.15, dz * 0.20)
		st.set_normal(nrm); st.set_color(Color(0.05, 0.05, 0.05, 1.0)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.62, 0.62, 0.62, 1.0)); st.set_uv(Vector2(0.0, 0.6)); st.add_vertex(p_l)
		st.set_normal(nrm); st.set_color(Color(0.92, 0.92, 0.92, 1.0)); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0.05, 0.05, 0.05, 1.0)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.92, 0.92, 0.92, 1.0)); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0.62, 0.62, 0.62, 1.0)); st.set_uv(Vector2(1.0, 0.6)); st.add_vertex(p_r)
	return st.commit()


# ---------------------------------------------------------------------------
# 3. Road & Plaza Gravel Edge Transitions, Pebbles, Meadow Outcrops & Milestones
# ---------------------------------------------------------------------------
func _build_chamfered_patch_mesh(
	poly_xz: Array[Vector2],
	y_bot: float,
	y_top: float,
	bevel_expand_m: float,
	tile_m: float,
	mat: Material
) -> ArrayMesh:
	# Builds a closed chamfered polygonal pad: flat top at `y_top`, beveled skirt sloping
	# outward by `bevel_expand_m` down to `y_bot` (>= 14 deg slope so NEVER coplanar with floor).
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = poly_xz.size()
	if n < 3:
		return st.commit()

	var ctr: Vector2 = Vector2.ZERO
	for v: Vector2 in poly_xz:
		ctr += v
	ctr /= float(n)

	# Ensure clockwise winding when viewed from +Y so top faces & side skirts face outward.
	var signed_y: float = 0.0
	for i: int in range(n):
		var a: Vector2 = poly_xz[i] - ctr
		var b: Vector2 = poly_xz[(i + 1) % n] - ctr
		signed_y += b.y * a.x - b.x * a.y
	var ordered: Array[Vector2] = poly_xz.duplicate()
	if signed_y < 0.0:
		ordered.reverse()

	var top_pts: Array[Vector3] = []
	var bot_pts: Array[Vector3] = []
	for v: Vector2 in ordered:
		var dir: Vector2 = (v - ctr)
		var dir_n: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2(1.0, 0.0)
		var v_out: Vector2 = v + dir_n * bevel_expand_m
		top_pts.append(Vector3(v.x, y_top, v.y))
		bot_pts.append(Vector3(v_out.x, y_bot, v_out.y))

	var top_ctr: Vector3 = Vector3(ctr.x, y_top, ctr.y)
	var safe_tile: float = maxf(0.5, tile_m)
	var uv_top := func(p: Vector3) -> Vector2:
		return Vector2(p.x / safe_tile, p.z / safe_tile)

	for i: int in range(n):
		var j: int = (i + 1) % n
		# Top fan (+Y outward normal in Godot CW front-face convention)
		st.set_normal(Vector3.UP)
		st.set_uv(uv_top.call(top_ctr))
		st.add_vertex(top_ctr)
		st.set_uv(uv_top.call(top_pts[i]))
		st.add_vertex(top_pts[i])
		st.set_uv(uv_top.call(top_pts[j]))
		st.add_vertex(top_pts[j])

		# Beveled side skirt (clockwise from outside looking inward: p1 -> p0 -> p3 -> p2)
		var p0: Vector3 = top_pts[i]
		var p1: Vector3 = top_pts[j]
		var p2: Vector3 = bot_pts[j]
		var p3: Vector3 = bot_pts[i]
		var sn: Vector3 = (p3 - p1).cross(p0 - p1)
		if sn.length_squared() > 1e-8:
			sn = sn.normalized()
			_mats._emit_quad_uv(st, p1, p0, p3, p2, sn, uv_top.call(p1), uv_top.call(p0), uv_top.call(p3), uv_top.call(p2))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_continuous_road_edge_mesh(
	x_in: float,
	sgn: float,
	z_start: float,
	z_end: float,
	steps: int,
	base_w: float,
	amp_w: float,
	freq: float,
	y_bot: float,
	y_top: float,
	bevel_out: float,
	tile_m: float,
	mat: Material
) -> ArrayMesh:
	# Builds ONE seamless welded undulating shoulder skirt along Z so adjacent segments never
	# intersect or Z-fight, with soft vertex-color blend into lush green meadow grass.
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var safe_tile: float = maxf(0.5, tile_m)
	var uv_p := func(p: Vector3) -> Vector2:
		return Vector2(p.x / safe_tile, p.z / safe_tile)
	var c_in: Color = Color(0.92, 0.94, 0.84, 1.0)
	var c_out: Color = Color(0.62, 0.82, 0.48, 1.0)

	for i: int in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var z0: float = lerpf(z_start, z_end, t0)
		var z1: float = lerpf(z_start, z_end, t1)
		var w0: float = maxf(0.28, base_w + amp_w * sin(z0 * freq + sgn * 1.1) + (amp_w * 0.42) * cos(z0 * freq * 1.85 + 0.7))
		var w1: float = maxf(0.28, base_w + amp_w * sin(z1 * freq + sgn * 1.1) + (amp_w * 0.42) * cos(z1 * freq * 1.85 + 0.7))
		var xo0: float = x_in + sgn * w0
		var xo1: float = x_in + sgn * w1
		var xb0: float = xo0 + sgn * bevel_out
		var xb1: float = xo1 + sgn * bevel_out

		var ti0: Vector3 = Vector3(x_in, y_top, z0)
		var ti1: Vector3 = Vector3(x_in, y_top, z1)
		var to0: Vector3 = Vector3(xo0, y_top, z0)
		var to1: Vector3 = Vector3(xo1, y_top, z1)
		var tb0: Vector3 = Vector3(xb0, y_bot, z0)
		var tb1: Vector3 = Vector3(xb1, y_bot, z1)
		var tib0: Vector3 = Vector3(x_in - sgn * 0.04, y_bot, z0)
		var tib1: Vector3 = Vector3(x_in - sgn * 0.04, y_bot, z1)

		if sgn < 0.0:
			_emit_col_quad_uv(st, to1, ti1, ti0, to0, Vector3.UP, uv_p.call(to1), uv_p.call(ti1), uv_p.call(ti0), uv_p.call(to0), c_out, c_in, c_in, c_out)
			var sn_out: Vector3 = (tb0 - to1).cross(to0 - to1).normalized()
			_emit_col_quad_uv(st, to1, to0, tb0, tb1, sn_out, uv_p.call(to1), uv_p.call(to0), uv_p.call(tb0), uv_p.call(tb1), c_out, c_out, c_out, c_out)
			var sn_in: Vector3 = (tib1 - ti0).cross(ti1 - ti0).normalized()
			_emit_col_quad_uv(st, ti0, ti1, tib1, tib0, sn_in, uv_p.call(ti0), uv_p.call(ti1), uv_p.call(tib1), uv_p.call(tib0), c_in, c_in, c_in, c_in)
		else:
			_emit_col_quad_uv(st, ti1, to1, to0, ti0, Vector3.UP, uv_p.call(ti1), uv_p.call(to1), uv_p.call(to0), uv_p.call(ti0), c_in, c_out, c_out, c_in)
			var sn_out2: Vector3 = (tb1 - to0).cross(to1 - to0).normalized()
			_emit_col_quad_uv(st, to0, to1, tb1, tb0, sn_out2, uv_p.call(to0), uv_p.call(to1), uv_p.call(tb1), uv_p.call(tb0), c_out, c_out, c_out, c_out)
			var sn_in2: Vector3 = (tib0 - ti1).cross(ti0 - ti1).normalized()
			_emit_col_quad_uv(st, ti1, ti0, tib0, tib1, sn_in2, uv_p.call(ti1), uv_p.call(ti0), uv_p.call(tib0), uv_p.call(tib1), c_in, c_in, c_in, c_in)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _emit_col_quad_uv(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	nrm: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2,
	c0: Color, c1: Color, c2: Color, c3: Color
) -> void:
	st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(p0)
	st.set_normal(nrm); st.set_color(c1); st.set_uv(uv1); st.add_vertex(p1)
	st.set_normal(nrm); st.set_color(c2); st.set_uv(uv2); st.add_vertex(p2)
	st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(p0)
	st.set_normal(nrm); st.set_color(c2); st.set_uv(uv2); st.add_vertex(p2)
	st.set_normal(nrm); st.set_color(c3); st.set_uv(uv3); st.add_vertex(p3)


func _build_chamfered_annulus_ring_mesh(
	center_xz: Vector2,
	r_in: float,
	r_out: float,
	y_bot: float,
	y_top: float,
	bevel_m: float,
	segs: int,
	tile_m: float,
	mat: Material
) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var safe_tile: float = maxf(0.5, tile_m)
	var uv_p := func(p: Vector3) -> Vector2:
		return Vector2(p.x / safe_tile, p.z / safe_tile)

	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU + deg_to_rad(22.5)
		var a1: float = float(i + 1) / float(segs) * TAU + deg_to_rad(22.5)
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var it0: Vector3 = Vector3(center_xz.x + d0.x * r_in, y_top, center_xz.y + d0.y * r_in)
		var it1: Vector3 = Vector3(center_xz.x + d1.x * r_in, y_top, center_xz.y + d1.y * r_in)
		var ot0: Vector3 = Vector3(center_xz.x + d0.x * r_out, y_top, center_xz.y + d0.y * r_out)
		var ot1: Vector3 = Vector3(center_xz.x + d1.x * r_out, y_top, center_xz.y + d1.y * r_out)
		var ib0: Vector3 = Vector3(center_xz.x + d0.x * (r_in - bevel_m), y_bot, center_xz.y + d0.y * (r_in - bevel_m))
		var ib1: Vector3 = Vector3(center_xz.x + d1.x * (r_in - bevel_m), y_bot, center_xz.y + d1.y * (r_in - bevel_m))
		var ob0: Vector3 = Vector3(center_xz.x + d0.x * (r_out + bevel_m), y_bot, center_xz.y + d0.y * (r_out + bevel_m))
		var ob1: Vector3 = Vector3(center_xz.x + d1.x * (r_out + bevel_m), y_bot, center_xz.y + d1.y * (r_out + bevel_m))

		_mats._emit_quad_uv(st, it0, ot0, ot1, it1, Vector3.UP, uv_p.call(it0), uv_p.call(ot0), uv_p.call(ot1), uv_p.call(it1))
		var sn_out: Vector3 = (ob0 - ot1).cross(ot0 - ot1).normalized()
		_mats._emit_quad_uv(st, ot1, ot0, ob0, ob1, sn_out, uv_p.call(ot1), uv_p.call(ot0), uv_p.call(ob0), uv_p.call(ob1))
		var sn_in: Vector3 = (ib1 - it0).cross(it1 - it0).normalized()
		_mats._emit_quad_uv(st, it0, it1, ib1, ib0, sn_in, uv_p.call(it0), uv_p.call(it1), uv_p.call(ib1), uv_p.call(ib0))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_r36_road_and_plaza_edge_transitions() -> void:
	var g: Node3D = _make_group("R36_RoadAndMeadowDressing")
	var dirt_mat: ShaderMaterial = _mats.get_world_mat("r36_outskirts_dirt_edge", Vector2.ONE, Color(0.90, 0.94, 0.80), false, false)

	# 1. Seamless continuous undulating mossy-earth shoulder skirts along highway & ruins apron (0 Z-fighting!)
	_road_edge_skirt_count = 0
	for sgn: float in [-1.0, 1.0]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "R36_RoadEdgeSlab_%s" % ("W" if sgn < 0.0 else "E")
		mi.mesh = _build_continuous_road_edge_mesh(
			sgn * 3.24, sgn, -154.5, -223.4, 44, 1.08, 0.92, 0.34,
			BASE_Y - R36_SKIRT_SLOPE_DY, BASE_Y + 0.020, 0.32, 3.8, dirt_mat
		)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		g.add_child(mi)
		_mats.mark_no_batch(mi)
		_road_edge_skirt_count += 12

	# Ruins Foot Apron Plaza soft borders
	for sgn_a: float in [-1.0, 1.0]:
		var ami: MeshInstance3D = MeshInstance3D.new()
		ami.name = "R36_ApronEdgeSlab_%s" % ("W" if sgn_a < 0.0 else "E")
		ami.mesh = _build_continuous_road_edge_mesh(
			sgn_a * 12.04, sgn_a, -224.2, -235.6, 12, 1.12, 0.88, 0.42,
			BASE_Y - R36_SKIRT_SLOPE_DY, BASE_Y + 0.020, 0.34, 3.8, dirt_mat
		)
		ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ami.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		g.add_child(ami)
		_mats.mark_no_batch(ami)
		_road_edge_skirt_count += 3

	# 2. MultiMesh weathered border cobbles & gravel stones hugging road/apron/boulder edges
	_build_r36_edge_pebbles_multimesh(g)

	# 2b. Recessed grass-seam under-slabs (-0.070m below ground, world-space UVs) filling R34's 0.04m slab gaps
	_build_r36_seam_fillers(g)

	# 3. Layered mossy stone boulder clusters (strictly outside patrol & combat lanes)
	var tri_outcrop: ShaderMaterial = _mats.get_triplanar_cliff_mat(
		0.64, Color(0.84, 0.86, 0.88), Color(0.56, 0.76, 0.42),
		BASE_Y + 0.15, 0.0, Color(0.45, 0.58, 0.72), 0.32
	)
	var outcrop_specs: Array[Array] = [
		["R36_MeadowOutcrop_SW", Vector3(-10.5, BASE_Y - 0.06, -190.5), Vector3(0.48, 0.44, 0.44), 24.0, false, Vector3(0.82, 0.0, 0.42)],
		["R36_MeadowOutcrop_NW", Vector3(-28.5, BASE_Y - 0.06, -206.0), Vector3(0.54, 0.48, 0.48), -38.0, true, Vector3(-0.92, 0.0, 0.52)],
		["R36_MeadowOutcrop_SE", Vector3( 10.5, BASE_Y - 0.06, -203.0), Vector3(0.46, 0.42, 0.42), 16.0, false, Vector3(-0.78, 0.0, -0.44)],
		["R36_MeadowOutcrop_NE", Vector3( 28.0, BASE_Y - 0.06, -184.5), Vector3(0.52, 0.46, 0.46), -52.0, true, Vector3(0.86, 0.0, -0.48)],
	]
	for oc: Array in outcrop_specs:
		var oc_name: String = str(oc[0])
		var oc_pos: Vector3 = oc[1] as Vector3
		var oc_sc: Vector3 = oc[2] as Vector3
		var oc_yaw: float = float(oc[3])
		_add_outskirts_boulder(
			g, oc_name, oc_pos, oc_sc, oc_yaw, bool(oc[4]), BASE_Y + 0.15, BASE_Y
		)
		var sub_off: Vector3 = oc[5] as Vector3
		var sub_pos: Vector3 = Vector3(oc_pos.x + sub_off.x, BASE_Y - 0.08, oc_pos.z + sub_off.z)
		var sub_inst: Node3D = _mats.add_r27_glb_instance(
			g, oc_name + "_Shoulder", "river_boulder_a.glb",
			sub_pos, oc_sc * Vector3(0.58, 0.50, 0.56), oc_yaw + 46.0, {"_all": tri_outcrop}, true, true
		)
		sub_inst.rotation_degrees = Vector3(12.0, oc_yaw + 46.0, -14.0)
		_mats.add_world_collider_box(
			g, oc_name + "_Shoulder_Col",
			Vector3(sub_pos.x, BASE_Y + 0.24, sub_pos.z),
			Vector3(0.75, 0.55, 0.75), oc_yaw + 46.0, LAYER_SOLID, true
		)

	# 4. Weathered timber milestones framing the wolf/slime encounter roads
	var milestone_specs: Array[Array] = [
		["R36_MeadowMilestone_SlimeW", Vector3(-6.2, BASE_Y, -184.5), 18.0],
		["R36_MeadowMilestone_WolfE", Vector3(6.2, BASE_Y, -212.5), -22.0],
		["R36_MeadowMilestone_RuinApproach", Vector3(-13.8, BASE_Y, -226.5), 32.0],
	]
	for ms: Array in milestone_specs:
		var mname: String = str(ms[0])
		var mpos: Vector3 = ms[1] as Vector3
		var myaw: float = float(ms[2])
		var mn: Node3D = Node3D.new()
		mn.name = mname
		mn.position = mpos
		mn.rotation_degrees.y = myaw
		g.add_child(mn)
		_mats.add_solid_prop_box(mn, "StoneFoot", Vector3(0.0, 0.14, 0.0), Vector3(0.46, 0.32, 0.46), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
		_mats.add_solid_prop_box(mn, "TimberShaft", Vector3(0.0, 0.68, 0.0), Vector3(0.26, 0.92, 0.26), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(mn, "CapPlate", Vector3(0.0, 1.18, 0.0), Vector3(0.34, 0.14, 0.34), Vector3.ZERO, "r36_ruins_carved_stone", 1.4, Color(0.98, 0.95, 0.88), LAYER_SOLID, true)
		_record_audit(mname.to_lower(), "prop", mpos, Vector3(0.48, 1.25, 0.48), BASE_Y, mn)


func _build_r36_seam_fillers(parent: Node3D) -> void:
	# Recessed grass & ruins under-slabs (`y_top = ground_y - 0.025m`, >0.015m below top slabs,
	# `col_layer = 0`) filling the 0.04m construction seams between adjacent R34 terrain slabs.
	var seam_specs: Array[Array] = [
		["R36_SeamFillSlab_W1", -36.80, -3.26, -184.04, -183.92, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_W2", -36.80, -12.06, -223.88, -223.76, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW1", 3.26, 47.60, -163.58, -163.46, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE1", 64.56, 87.90, -163.58, -163.46, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW2a", 3.26, 11.40, -166.08, -165.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW2b", 17.60, 47.60, -166.08, -165.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE2a", 52.40, 78.20, -166.08, -165.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE2b", 83.80, 87.90, -166.08, -165.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW3a", 3.26, 17.40, -173.08, -172.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW3b", 23.60, 30.20, -173.08, -172.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW3c", 36.80, 48.20, -173.08, -172.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE3", 57.20, 87.90, -173.08, -172.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW4a", 3.26, 20.40, -180.08, -179.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW4b", 26.60, 47.20, -180.08, -179.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE4", 54.40, 87.90, -180.08, -179.96, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW5", 3.26, 49.60, -184.04, -183.92, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE5", 54.40, 87.90, -184.04, -183.92, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW6", 12.10, 49.60, -223.88, -223.76, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE6", 57.20, 79.80, -223.88, -223.76, BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_RN", -22.20, 22.20, -268.08, -267.96, RUINS_Y, "r36_outskirts_meadow_grass", Color(0.96, 1.00, 0.92)],
		["R36_SeamFillSlab_RW", -24.08, -23.96, -263.50, -243.50, RUINS_Y, "r36_outskirts_meadow_grass", Color(0.96, 1.00, 0.92)],
		["R36_SeamFillSlab_RE",  23.96,  24.08, -263.50, -243.50, RUINS_Y, "r36_outskirts_meadow_grass", Color(0.96, 1.00, 0.92)],
	]
	for sp: Array in seam_specs:
		var y_top: float = float(sp[5]) - 0.025
		var y_bot: float = float(sp[5]) - 0.14
		var mi: MeshInstance3D = _add_grounded_box(
			parent, str(sp[0]),
			float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]),
			y_bot, y_top, str(sp[6]), 4.4, sp[7] as Color, 0
		)
		_remap_slab_mesh_world_uv(mi, 4.4)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_r36_edge_pebbles_multimesh(parent: Node3D) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 360441
	var pebble_mat: ShaderMaterial = _mats.get_world_mat("r36_outskirts_cliff_rock", Vector2(0.8, 0.8), Color(0.92, 0.92, 0.89), false, false)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [
		Vector3(-0.14, -0.02, -0.10), Vector3(0.14, -0.02, -0.11),
		Vector3(0.15, -0.02, 0.11), Vector3(-0.13, -0.02, 0.12),
		Vector3(-0.09, 0.06, -0.06), Vector3(0.09, 0.065, -0.07),
		Vector3(0.10, 0.06, 0.07), Vector3(-0.08, 0.055, 0.08),
	]
	var quads: Array[Array] = [
		[4, 5, 6, 7],
		[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7],
	]
	for q: Array in quads:
		var p0: Vector3 = pts[int(q[0])]
		var p1: Vector3 = pts[int(q[1])]
		var p2: Vector3 = pts[int(q[2])]
		var p3: Vector3 = pts[int(q[3])]
		var nrm: Vector3 = (p2 - p0).cross(p1 - p0).normalized()
		_mats._emit_quad_uv(st, p0, p1, p2, p3, nrm, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	st.generate_tangents()
	var pmesh: ArrayMesh = st.commit()
	if pmesh != null and pmesh.get_surface_count() > 0:
		pmesh.surface_set_material(0, pebble_mat)

	var xfs: Array[Transform3D] = []
	for _pi: int in range(320):
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var px: float
		var pz: float
		if rng.randf() < 0.72:
			px = side * rng.randf_range(3.38, 4.35)
			pz = rng.randf_range(-223.2, -154.8)
		else:
			px = side * rng.randf_range(12.10, 13.45)
			pz = rng.randf_range(-235.6, -224.2)
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-6.0, 6.0)))
		b = b.scaled(Vector3(rng.randf_range(0.75, 1.65), rng.randf_range(0.65, 1.35), rng.randf_range(0.75, 1.55)))
		xfs.append(Transform3D(b, Vector3(px, BASE_Y + 0.012, pz)))

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xfs.size()
	mm.mesh = pmesh
	for i: int in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "R36_EdgePebbles_MMI"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.visibility_range_end = 56.0
	mmi.visibility_range_end_margin = 4.0
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(mmi)
	_mats.mark_no_batch(mmi)


# ---------------------------------------------------------------------------
# 4. Zone 4 Ancient Ruins Courtyard Boss Arena Upgrade
# ---------------------------------------------------------------------------
func _build_faceted_diamond_crystal_mesh(radius_m: float, half_h: float, mat: Material) -> ArrayMesh:
	# Sculpted 8-sided faceted diamond bipyramid with beveled central girdle (crisp per-face normals!)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 8
	var girdle_y: float = half_h * 0.24
	var top_tip: Vector3 = Vector3(0.0, half_h, 0.0)
	var bot_tip: Vector3 = Vector3(0.0, -half_h * 1.15, 0.0)

	for i: int in range(sides):
		var a0: float = float(i) / float(sides) * TAU
		var a1: float = float(i + 1) / float(sides) * TAU
		var u0: float = float(i) / float(sides)
		var u1: float = float(i + 1) / float(sides)
		var r_g0: Vector3 = Vector3(cos(a0) * radius_m, girdle_y, sin(a0) * radius_m)
		var r_g1: Vector3 = Vector3(cos(a1) * radius_m, girdle_y, sin(a1) * radius_m)
		var r_b0: Vector3 = Vector3(cos(a0) * radius_m * 0.90, -girdle_y * 0.55, sin(a0) * radius_m * 0.90)
		var r_b1: Vector3 = Vector3(cos(a1) * radius_m * 0.90, -girdle_y * 0.55, sin(a1) * radius_m * 0.90)

		# Upper crown facet (outward normal & CW front-face winding)
		var nu: Vector3 = (r_g1 - top_tip).cross(r_g0 - top_tip).normalized()
		st.set_normal(nu); st.set_uv(Vector2((u0 + u1) * 0.5, 0.0)); st.add_vertex(top_tip)
		st.set_normal(nu); st.set_uv(Vector2(u0, 0.35)); st.add_vertex(r_g0)
		st.set_normal(nu); st.set_uv(Vector2(u1, 0.35)); st.add_vertex(r_g1)

		# Girdle bevel quad
		var ng: Vector3 = (r_b0 - r_g1).cross(r_g0 - r_g1).normalized()
		_mats._emit_quad_uv(st, r_g1, r_g0, r_b0, r_b1, ng, Vector2(u1, 0.35), Vector2(u0, 0.35), Vector2(u0, 0.58), Vector2(u1, 0.58))

		# Lower tapered crystal facet
		var nl: Vector3 = (r_b0 - bot_tip).cross(r_b1 - bot_tip).normalized()
		st.set_normal(nl); st.set_uv(Vector2((u0 + u1) * 0.5, 1.0)); st.add_vertex(bot_tip)
		st.set_normal(nl); st.set_uv(Vector2(u1, 0.58)); st.add_vertex(r_b1)
		st.set_normal(nl); st.set_uv(Vector2(u0, 0.58)); st.add_vertex(r_b0)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_astrolabe_ring_mesh(r_in: float, r_out: float, half_t: float, segs: int, mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var i0t: Vector3 = d0 * r_in + Vector3(0.0, half_t, 0.0)
		var i1t: Vector3 = d1 * r_in + Vector3(0.0, half_t, 0.0)
		var o0t: Vector3 = d0 * r_out + Vector3(0.0, half_t, 0.0)
		var o1t: Vector3 = d1 * r_out + Vector3(0.0, half_t, 0.0)
		var i0b: Vector3 = d0 * r_in - Vector3(0.0, half_t, 0.0)
		var i1b: Vector3 = d1 * r_in - Vector3(0.0, half_t, 0.0)
		var o0b: Vector3 = d0 * r_out - Vector3(0.0, half_t, 0.0)
		var o1b: Vector3 = d1 * r_out - Vector3(0.0, half_t, 0.0)
		var u0: float = float(i) / float(segs) * 4.0
		var u1: float = float(i + 1) / float(segs) * 4.0

		_mats._emit_quad_uv(st, i0t, o0t, o1t, i1t, Vector3.UP, Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0))
		_mats._emit_quad_uv(st, o0b, i0b, i1b, o1b, Vector3.DOWN, Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0))
		var n_out: Vector3 = ((d0 + d1) * 0.5).normalized()
		_mats._emit_quad_uv(st, o1b, o1t, o0t, o0b, n_out, Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1), Vector2(u0, 0))
		_mats._emit_quad_uv(st, i0b, i0t, i1t, i1b, -n_out, Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _make_obelisk_crystal_mat() -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_col : source_color = vec3(0.24, 0.88, 0.98);
uniform vec3 core_col : source_color = vec3(0.84, 0.99, 1.00);
uniform vec3 rim_col : source_color = vec3(1.00, 0.88, 0.46);

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.2);
	float pulse = 0.88 + 0.14 * sin(TIME * 2.6 + UV.y * 6.283);
	vec3 col = mix(core_col, base_col, fres * 0.72) + rim_col * (fres * 0.36);
	ALBEDO = col;
	ROUGHNESS = 0.12;
	METALLIC = 0.08;
	SPECULAR = 0.65;
	EMISSION = col * (1.55 * pulse + fres * 0.85);
}
"""
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	return mat


func _emit_frustum_tier(
	st: SurfaceTool,
	r_bot: float,
	r_top: float,
	y_bot: float,
	y_top: float,
	segs: int,
	tile_m: float,
	cap_top: bool,
	cap_bot: bool
) -> void:
	var safe_tile: float = maxf(0.5, tile_m)
	var ctr_top: Vector3 = Vector3(0.0, y_top, 0.0)
	var ctr_bot: Vector3 = Vector3(0.0, y_bot, 0.0)
	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU + deg_to_rad(22.5)
		var a1: float = float(i + 1) / float(segs) * TAU + deg_to_rad(22.5)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var b0: Vector3 = d0 * r_bot + Vector3(0.0, y_bot, 0.0)
		var b1: Vector3 = d1 * r_bot + Vector3(0.0, y_bot, 0.0)
		var t0: Vector3 = d0 * r_top + Vector3(0.0, y_top, 0.0)
		var t1: Vector3 = d1 * r_top + Vector3(0.0, y_top, 0.0)
		var u0: float = float(i) / float(segs) * 2.0
		var u1: float = float(i + 1) / float(segs) * 2.0
		var vb: float = y_bot / safe_tile
		var vt: float = y_top / safe_tile
		var sn_out: Vector3 = (t0 - b1).cross(t1 - b1).normalized()
		_mats._emit_quad_uv(st, b1, t1, t0, b0, sn_out, Vector2(u1, vb), Vector2(u1, vt), Vector2(u0, vt), Vector2(u0, vb))
		if cap_top:
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(ctr_top)
			st.set_uv(Vector2(t0.x / safe_tile, t0.z / safe_tile)); st.add_vertex(t0)
			st.set_uv(Vector2(t1.x / safe_tile, t1.z / safe_tile)); st.add_vertex(t1)
		if cap_bot:
			st.set_normal(Vector3.DOWN); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(ctr_bot)
			st.set_uv(Vector2(b1.x / safe_tile, b1.z / safe_tile)); st.add_vertex(b1)
			st.set_uv(Vector2(b0.x / safe_tile, b0.z / safe_tile)); st.add_vertex(b0)


func _build_sculpted_octagonal_brazier_mesh(mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# ~1.25x heroic octagonal stone plinth -> waisted octagonal stem -> flared tapered stone bowl
	_emit_frustum_tier(st, 0.70, 0.55, 0.00, 0.30, 8, 1.8, true, true)
	_emit_frustum_tier(st, 0.42, 0.30, 0.28, 0.62, 8, 1.8, false, false)
	_emit_frustum_tier(st, 0.30, 0.38, 0.62, 0.92, 8, 1.8, false, false)
	_emit_frustum_tier(st, 0.35, 0.78, 0.90, 1.40, 8, 1.8, true, true)
	_emit_frustum_tier(st, 0.80, 0.72, 1.32, 1.48, 8, 1.8, true, true)
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_crossed_tapered_flame_quads_mesh(mat: Material) -> ArrayMesh:
	# 2 crossed tapered flame quads (+45 / -45 deg around Y), ~1.15m tall heroic flame tongues
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[Array] = [
		[-0.03, 0.36, 0.00],
		[ 0.32, 0.34, 0.28],
		[ 0.72, 0.24, 0.64],
		[ 1.15, 0.07, 1.00],
	]
	for a_deg: float in [45.0, -45.0]:
		var rad: float = deg_to_rad(a_deg)
		var rx: float = cos(rad)
		var rz: float = sin(rad)
		var nrm: Vector3 = Vector3(-rz, 0.18, rx).normalized()
		for ri: int in range(rows.size() - 1):
			var y0: float = float(rows[ri][0])
			var w0: float = float(rows[ri][1])
			var v0: float = float(rows[ri][2])
			var y1: float = float(rows[ri + 1][0])
			var w1: float = float(rows[ri + 1][1])
			var v1: float = float(rows[ri + 1][2])
			var p_bl: Vector3 = Vector3(-rx * w0, y0, -rz * w0)
			var p_br: Vector3 = Vector3( rx * w0, y0,  rz * w0)
			var p_tl: Vector3 = Vector3(-rx * w1, y1, -rz * w1)
			var p_tr: Vector3 = Vector3( rx * w1, y1,  rz * w1)
			_mats._emit_quad_uv(
				st, p_tl, p_tr, p_br, p_bl, nrm,
				Vector2(0.0, v1), Vector2(1.0, v1), Vector2(1.0, v0), Vector2(0.0, v0)
			)
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _make_r36_brazier_nova_flame_mat() -> ShaderMaterial:
	var sh: Shader = ResourceLoader.load("res://shaders/round36_battle_cinema/r36_vfx_energy_nova.gdshader") as Shader
	if sh == null:
		var abs_p: String = ProjectSettings.globalize_path("res://shaders/round36_battle_cinema/r36_vfx_energy_nova.gdshader")
		if FileAccess.file_exists(abs_p):
			var code: String = FileAccess.get_file_as_string(abs_p)
			if not code.is_empty():
				sh = Shader.new()
				sh.code = code
	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("elem_style", 1)
	mat.set_shader_parameter("base_color", Color(1.0, 0.40, 0.06, 1.0))
	mat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.58, 1.0))
	mat.set_shader_parameter("progress", 0.25)
	mat.set_shader_parameter("intensity", 2.25)
	mat.set_shader_parameter("swirl_speed", 3.4)
	mat.set_shader_parameter("twist_amount", 1.55)
	mat.set_shader_parameter("fresnel_power", 1.10)
	mat.set_shader_parameter("opacity", 0.96)
	mat.set_shader_parameter("edge_softness", 0.16)
	mat.set_shader_parameter("u_edge_softness", 0.22)
	mat.set_shader_parameter("shield_grid", 0.0)
	return mat


func _upgrade_r36_zone4_boss_arena() -> void:
	var z4: Node3D = _root.get_node_or_null("Zone4_NorthAncientRuins") as Node3D
	if z4 == null:
		return

	# A. Upgrade ObeliskFloatingCrystal -> faceted 8-sided diamond crystal + dual intersecting antique-gold astrolabe rings
	var ob: Node3D = z4.get_node_or_null("AncientRuneObelisk") as Node3D
	if ob != null:
		var rune_cyan_stone: ShaderMaterial = _mats.get_world_mat(
			"r36_ruins_carved_stone", Vector2(1.2, 0.4), Color(0.72, 0.86, 0.88), false, false, 0.28, Color(0.28, 0.86, 0.96)
		)
		var rune_gold_stone: ShaderMaterial = _mats.get_world_mat(
			"r36_ruins_carved_stone", Vector2(1.2, 0.4), Color(0.92, 0.84, 0.66), false, false, 0.28, Color(0.96, 0.78, 0.34)
		)
		for ob_ch: Node in ob.get_children():
			if ob_ch is MeshInstance3D and String(ob_ch.name).begins_with("RuneBand_"):
				var rmi_b: MeshInstance3D = ob_ch as MeshInstance3D
				var is_top_band: bool = "3.65" in String(rmi_b.name)
				rmi_b.material_override = rune_gold_stone if is_top_band else rune_cyan_stone
				rmi_b.scale = Vector3(0.96, 0.72, 0.96)

		var crystal_mat: ShaderMaterial = _make_obelisk_crystal_mat()
		var bronze_mat: ShaderMaterial = _mats.get_world_mat(
			"r36_ruins_carved_stone", Vector2.ONE, Color(1.28, 0.98, 0.40), false, false, 0.48, Color(0.95, 0.76, 0.28)
		)
		if _obelisk_crystal != null and is_instance_valid(_obelisk_crystal):
			_obelisk_crystal.material_override = null
			_obelisk_crystal.mesh = _build_faceted_diamond_crystal_mesh(0.35, 0.54, crystal_mat)
			_obelisk_crystal.position = Vector3(0.0, 5.28, 0.0)
			_obelisk_crystal.rotation_degrees = Vector3.ZERO
			_obelisk_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_obelisk_crystal.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

		_astrolabe_outer = MeshInstance3D.new()
		_astrolabe_outer.name = "ObeliskAstrolabeGlow_Outer"
		_astrolabe_outer.mesh = _build_astrolabe_ring_mesh(0.95, 1.09, 0.044, 28, bronze_mat)
		_astrolabe_outer.position = Vector3(0.0, 5.28, 0.0)
		_astrolabe_outer.rotation_degrees = Vector3(26.0, 0.0, 18.0)
		_astrolabe_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_astrolabe_outer.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ob.add_child(_astrolabe_outer)
		_mats.mark_no_batch(_astrolabe_outer)

		_astrolabe_inner = MeshInstance3D.new()
		_astrolabe_inner.name = "ObeliskAstrolabeGlow_Inner"
		_astrolabe_inner.mesh = _build_astrolabe_ring_mesh(0.68, 0.80, 0.036, 24, bronze_mat)
		_astrolabe_inner.position = Vector3(0.0, 5.28, 0.0)
		_astrolabe_inner.rotation_degrees = Vector3(-28.0, 55.0, -22.0)
		_astrolabe_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_astrolabe_inner.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ob.add_child(_astrolabe_inner)
		_mats.mark_no_batch(_astrolabe_inner)

		var shard_mesh: ArrayMesh = _build_faceted_diamond_crystal_mesh(0.09, 0.19, crystal_mat)
		for si: int in range(4):
			var ph: float = float(si) * (TAU * 0.25)
			var sh_mi: MeshInstance3D = MeshInstance3D.new()
			sh_mi.name = "ObeliskRuneShardGlow_%d" % si
			sh_mi.mesh = shard_mesh
			sh_mi.position = Vector3(cos(ph) * 1.28, 5.26, sin(ph) * 1.28)
			sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sh_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			ob.add_child(sh_mi)
			_mats.mark_no_batch(sh_mi)
			_rune_shards.append({"node": sh_mi, "phase": ph, "speed": 1.15, "radius": 1.28, "base_y": 5.26})

	# B. 4 Scaled 1.25x Tapered Octagonal Stone Braziers framing courtyard corners (1.15m crossed flame quads)
	var brazier_coords: Array[Vector3] = [
		Vector3(-13.5, RUINS_Y, -246.0),
		Vector3( 13.5, RUINS_Y, -246.0),
		Vector3(-13.5, RUINS_Y, -261.0),
		Vector3( 13.5, RUINS_Y, -261.0),
	]
	var brazier_stone_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.92, 0.90, 0.86), false, false)
	var brazier_stone_mesh: ArrayMesh = _build_sculpted_octagonal_brazier_mesh(brazier_stone_mat)
	var ember_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(1.52, 0.54, 0.14), false, false, 2.25, Color(1.0, 0.40, 0.08))
	var flame_shader_mat: ShaderMaterial = _make_r36_brazier_nova_flame_mat()
	var flame_mesh: ArrayMesh = _build_crossed_tapered_flame_quads_mesh(flame_shader_mat)
	var ember_poly: Array[Vector2] = []
	for ei: int in range(8):
		var ea: float = float(ei) / 8.0 * TAU
		ember_poly.append(Vector2(cos(ea) * 0.45, sin(ea) * 0.45))
	var ember_mesh: ArrayMesh = _build_chamfered_patch_mesh(ember_poly, -0.02, 0.10, 0.12, 0.8, ember_mat)

	_ruin_brazier_count = 0
	for bi: int in range(brazier_coords.size()):
		var bp: Vector3 = brazier_coords[bi]
		var br: Node3D = Node3D.new()
		br.name = "R36_RuinsBrazier_%d" % bi
		br.position = bp
		z4.add_child(br)
		var b_stone: MeshInstance3D = MeshInstance3D.new()
		b_stone.name = "BrazierStonePedestal_%d" % bi
		b_stone.mesh = brazier_stone_mesh
		b_stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		b_stone.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		br.add_child(b_stone)
		_mats._register_mesh_for_batch(b_stone, true)
		_mats.add_world_collider_box(br, "Brazier_Col", Vector3(0.0, 0.75, 0.0), Vector3(1.34, 1.50, 1.34), 0.0, LAYER_SOLID, true)

		var emb: MeshInstance3D = MeshInstance3D.new()
		emb.name = "BrazierEmberGlow_%d" % bi
		emb.mesh = ember_mesh
		emb.position = Vector3(0.0, 1.40, 0.0)
		emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		br.add_child(emb)
		_mats.mark_no_batch(emb)

		var fl: MeshInstance3D = MeshInstance3D.new()
		fl.name = "BrazierFlame_%d" % bi
		fl.mesh = flame_mesh
		fl.position = Vector3(0.0, 1.38, 0.0)
		fl.rotation_degrees.y = 45.0 * float(bi)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		br.add_child(fl)
		_mats.mark_no_batch(fl)
		_flame_plumes.append({"node": fl, "base_pos": fl.position, "phase": float(bi) * 1.35})

		var bol: OmniLight3D = OmniLight3D.new()
		bol.name = "BrazierLight_%d" % bi
		bol.position = Vector3(0.0, 2.25, 0.0)
		bol.light_color = Color("#FFA244")
		bol.light_energy = 2.45
		bol.omni_range = 12.0
		bol.omni_attenuation = 1.25
		bol.shadow_enabled = false
		br.add_child(bol)
		_register_light(bol, true, 0.14, float(bi) * 1.4)
		_record_audit("ruin_brazier_%d" % bi, "prop", bp, Vector3(1.34, 1.55, 1.34), RUINS_Y, br)
		_ruin_brazier_count += 1

	# C. 4 Broken Fallen Column Drums strictly outside patrol/combat lanes
	var drum_specs: Array[Array] = [
		[Vector3(-19.2, RUINS_Y, -249.8), 26.0],
		[Vector3( 19.0, RUINS_Y, -255.2), -34.0],
		[Vector3(-17.8, RUINS_Y, -264.5), 62.0],
		[Vector3( 17.8, RUINS_Y, -264.5), -58.0],
	]
	_fallen_column_count = 0
	for di: int in range(drum_specs.size()):
		var ds: Array = drum_specs[di]
		var dp: Vector3 = ds[0] as Vector3
		var dyaw: float = float(ds[1])
		var fn_node: Node3D = Node3D.new()
		fn_node.name = "R36_FallenColumnDrum_%d" % di
		fn_node.position = dp
		fn_node.rotation_degrees.y = dyaw
		z4.add_child(fn_node)
		_mats.add_solid_prop_box(fn_node, "DrumBody", Vector3(0.0, 0.34, 0.0), Vector3(1.56, 0.72, 0.78), Vector3(0.0, 0.0, 4.0), "r36_ruins_carved_stone", 2.0, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)
		_mats.add_solid_prop_box(fn_node, "DrumChip", Vector3(0.98, 0.27, 0.16), Vector3(0.52, 0.54, 0.56), Vector3(6.0, 22.0, -8.0), "r36_ruins_carved_stone", 1.8, Color(0.88, 0.87, 0.83), LAYER_SOLID, true)
		_record_audit("ruin_fallen_drum_%d" % di, "prop", dp, Vector3(1.80, 0.75, 0.90), RUINS_Y, fn_node)
		_fallen_column_count += 1

	# D. Carved Stone Floor Inlays & Obelisk Sun-Ring (disjoint XZ from ObeliskDais1 & +0.022m above RUINS_Y!)
	var inlay_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.95, 0.93, 0.88), false, false)
	var rmi: MeshInstance3D = MeshInstance3D.new()
	rmi.name = "R36_RuinsInlaySlab_Ring"
	rmi.mesh = _build_chamfered_annulus_ring_mesh(
		Vector2(0.0, -254.0), 2.65, 3.55,
		RUINS_Y + R36_PATCH_BOT_OFF, RUINS_Y + R36_PATCH_TOP_OFF, 0.14, 8, 2.8, inlay_mat
	)
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	z4.add_child(rmi)
	_mats._register_mesh_for_batch(rmi, true)

	for sgn_i: float in [-1.0, 1.0]:
		var ipoly: Array[Vector2] = [Vector2(sgn_i * 4.7, -236.4), Vector2(sgn_i * 3.85, -236.4), Vector2(sgn_i * 3.85, -249.6), Vector2(sgn_i * 4.7, -249.6)]
		if sgn_i > 0.0:
			ipoly = [Vector2(sgn_i * 3.85, -236.4), Vector2(sgn_i * 4.7, -236.4), Vector2(sgn_i * 4.7, -249.6), Vector2(sgn_i * 3.85, -249.6)]
		var imi: MeshInstance3D = MeshInstance3D.new()
		imi.name = "R36_RuinsInlaySlab_Avenue_%d" % int(sgn_i + 2.0)
		imi.mesh = _build_chamfered_patch_mesh(ipoly, RUINS_Y + R36_PATCH_BOT_OFF, RUINS_Y + R36_PATCH_TOP_OFF, 0.14, 3.0, inlay_mat)
		imi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		imi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		z4.add_child(imi)
		_mats._register_mesh_for_batch(imi, true)

	# Flat green floor patches under columns & braziers cleanly removed per visual audit (#18)
	_ruin_moss_count = 0

	# F. 6 Tattered Ancient Wind-Banners framing the Boss arena perimeter
	var banner_spots: Array[Array] = [
		[Vector3(-18.2, RUINS_Y, -240.0), 25.0, "teal_festival"],
		[Vector3( 18.2, RUINS_Y, -240.0), -25.0, "teal_festival"],
		[Vector3(-18.2, RUINS_Y, -266.8), 15.0, "crimson_guild"],
		[Vector3( 18.2, RUINS_Y, -266.8), -15.0, "crimson_guild"],
		[Vector3( -8.2, RUINS_Y, -242.6), 0.0, "teal_festival"],
		[Vector3(  8.2, RUINS_Y, -242.6), 0.0, "teal_festival"],
	]
	for bni: int in range(banner_spots.size()):
		var bsp: Array = banner_spots[bni]
		var bp_pos: Vector3 = bsp[0] as Vector3
		var byaw: float = float(bsp[1])
		var btex: String = str(bsp[2])
		var bpost: Node3D = Node3D.new()
		bpost.name = "R36_RuinBannerPost_%d" % bni
		bpost.position = bp_pos
		bpost.rotation_degrees.y = byaw
		z4.add_child(bpost)
		_mats.add_solid_cylinder(bpost, "BannerPole", Vector3(0.0, 0.0, 0.0), 0.09, 3.90, "timber_beam_dark", 8, 2.0, Color(0.88, 0.85, 0.80), LAYER_SOLID, true)
		_mats.add_solid_prop_box(bpost, "BannerArm", Vector3(0.0, 3.74, 0.15), Vector3(0.12, 0.10, 0.32), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
		var c0: int = bpost.get_child_count()
		R30Kit.add_pennant_banner(bpost, _mats, "RuinBanner_%d" % bni, Vector3(0.0, 1.72, 0.30), 0.78, 1.92, 0.0, btex, true)
		for ci: int in range(c0, bpost.get_child_count()):
			_rename_child_meshes_prefix(bpost.get_child(ci), "Banner_")
		_record_audit("ruin_banner_post_%d" % bni, "prop", bp_pos, Vector3(0.45, 3.85, 0.45), RUINS_Y, bpost)


# ---------------------------------------------------------------------------
# 5. Northern Skyline Framing: Sculpted Rocky Ridge Outcrops & Cypress/Pines
# ---------------------------------------------------------------------------
func _build_r36_northern_skyline_framing() -> void:
	var g: Node3D = _make_group("R36_NorthSkylineFraming")

	var ridge_rocks: Array[Array] = [
		["R36_NorthRidgeRock_W1", Vector3(-44.0, 12.60 - 0.15, -283.5), Vector3(1.55, 1.45, 1.40), 18.0, true, 12.60],
		["R36_NorthRidgeRock_W2", Vector3(-60.0, 12.60 - 0.15, -284.5), Vector3(1.85, 1.70, 1.55), -26.0, false, 12.60],
		["R36_NorthRidgeRock_W3", Vector3(-76.0, 12.60 - 0.15, -281.5), Vector3(1.70, 1.55, 1.50), 34.0, true, 12.60],
		["R36_NorthRidgeRock_W4", Vector3(-83.0, 12.60 - 0.15, -264.0), Vector3(1.40, 1.30, 1.60), -12.0, false, 12.60],
		["R36_NorthRidgeRock_E1", Vector3( 44.0, 11.60 - 0.15, -283.5), Vector3(1.55, 1.40, 1.40), -18.0, true, 11.60],
		["R36_NorthRidgeRock_E2", Vector3( 60.0, 11.60 - 0.15, -284.5), Vector3(1.85, 1.65, 1.55), 24.0, false, 11.60],
		["R36_NorthRidgeRock_E3", Vector3( 76.0, 11.60 - 0.15, -281.5), Vector3(1.70, 1.50, 1.50), -34.0, true, 11.60],
		["R36_NorthRidgeRock_E4", Vector3( 83.0, 11.60 - 0.15, -264.0), Vector3(1.40, 1.25, 1.60), 14.0, false, 11.60],
	]
	for rr: Array in ridge_rocks:
		var fy: float = float(rr[5])
		_add_outskirts_boulder(
			g, str(rr[0]), rr[1] as Vector3, rr[2] as Vector3,
			float(rr[3]), bool(rr[4]), fy + 0.35, fy
		)

	var skyline_trees: Array[Array] = [
		["cypress",      Vector3(-37.5, 12.60, -281.0), 1.32,  14.0, Color(0.90, 0.97, 0.91)],
		["pine_tall",    Vector3(-52.0, 12.60, -279.0), 1.36, -32.0, Color(0.92, 0.98, 0.92)],
		["pine_cluster", Vector3(-68.5, 12.60, -279.5), 1.28,  52.0, Color(0.94, 0.99, 0.92)],
		["cypress",      Vector3(-81.5, 12.60, -272.0), 1.30, -18.0, Color(0.90, 0.97, 0.91)],
		["cypress",      Vector3( 37.5, 11.60, -281.0), 1.32, -14.0, Color(0.90, 0.97, 0.91)],
		["pine_tall",    Vector3( 52.0, 11.60, -279.0), 1.36,  32.0, Color(0.92, 0.98, 0.92)],
		["pine_cluster", Vector3( 68.5, 11.60, -279.5), 1.28, -52.0, Color(0.94, 0.99, 0.92)],
		["cypress",      Vector3( 81.5, 11.60, -272.0), 1.30,  18.0, Color(0.90, 0.97, 0.91)],
		["cypress",      Vector3(-31.5, PASS_Y, -281.0), 1.26,  24.0, Color(0.91, 0.97, 0.92)],
		["cypress",      Vector3( 31.5, PASS_Y, -281.0), 1.26, -24.0, Color(0.91, 0.97, 0.92)],
	]
	for sti: int in range(skyline_trees.size()):
		var st_d: Array = skyline_trees[sti]
		var kind: String = str(st_d[0])
		var tp: Vector3 = st_d[1] as Vector3
		var sc: float = float(st_d[2])
		var yaw: float = float(st_d[3])
		var tint: Color = st_d[4] as Color
		var tn: Node3D
		if kind == "pine_tall":
			tn = R28Trees.add_3d_pine_tall(g, _mats, "R36_SkylineTree_%d" % sti, tp, sc, yaw, tint)
		elif kind == "pine_cluster":
			tn = R28Trees.add_3d_pine_cluster(g, _mats, "R36_SkylineTree_%d" % sti, tp, sc, yaw, tint)
		else:
			tn = R28Trees.add_3d_cypress(g, _mats, "R36_SkylineTree_%d" % sti, tp, sc, yaw, tint)
		_upgrade_foliage_to_r29_low_sway(tn)
		_record_audit("r36_skyline_tree_%d" % sti, "tree", tp, Vector3(1.2, 5.2, 1.2), tp.y, tn)
	_tree_count += skyline_trees.size()
